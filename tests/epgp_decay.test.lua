-- The weekly decay (spec 2026-12-06, decision 5): an officer's click writes one decay a week (its id from the
-- week, so two officers write the same record); it multiplies everyone's EP and GP at its place in the order;
-- weeks start on the rules' weekday at 07:00 UTC; the reminder asks officers in EPGP once a session while the
-- week's decay is missing, with Apply, Later and "Not this week" (silences this client for that week)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local EP, LR, C, R, S, L = ns.Epgp, ns.LootRaid, ns.Comm, ns.Roster, ns.Sync, ns.L
R.InvalidateGuildRoster()
local function near(a, b) return math.abs(a - b) < 1e-9 end
local function decays() local n = 0; for _, rec in ipairs(S.List("le")) do if rec.d.k == "decay" then n = n + 1 end end; return n end

-- weeks: Wednesday 15/10/2025 07:00 UTC starts one; with Tuesday as the reset day, Tuesday 14/10 07:00 does
assert(EP.Week(1760511600) == EP.Week(1760511600 - 1) + 1, "Wednesday 07:00 starts a week")
assert(EP.Week(1760511600 + 6 * 86400) == EP.Week(1760511600), "the same week until the next Wednesday")
EP.SetRules({ weekday = 3 })
assert(EP.Week(1760425200) == EP.Week(1760425200 - 1) + 1, "Tuesday 07:00 with Tuesday as the reset day")
EP.SetRules({ weekday = 4 })

-- a decay: 10% off EP and GP of everyone so far
EP.Post("Mario", 100, 0, "ep", "a"); EP.Post("Mario", 0, 50, "gp", "b")
local id = EP.ApplyDecay()
assert(id and id == EP.OperationId("decay:" .. EP.Week(), "*"), "applied, its id from the week")
local ep, gp = EP.Of("Mario")
assert(near(ep, 90) and near(gp, 45), "10% off both: " .. ep .. "/" .. gp)
local ok, why = EP.ApplyDecay()
assert(not ok and why == "done" and decays() == 1, "once a week")
-- an entry after the decay counts whole
STUB.Advance(2)   -- a later second: entries of the same second order by id
EP.Post("Mario", 10, 0, "ep", "c")
assert(near(select(1, EP.Of("Mario")), 100), "90 + 10")
local led = EP.Ledger("Mario")
assert(led[2].k == "decay" and led[2].x == 10 and near(led[2].ep, 90) and near(led[2].gp, 45), "the decay in Mario's entries, with what was left")
assert(EP.DecayOf(EP.Week()) and EP.DecayOf(EP.Week()).o == ns.Me(), "who applied it")

-- next week, Ana's decay arrives first: mine is then "done", still one that week
STUB.serverSkew = 7 * 86400
local week = EP.Week()
STUB.Receive("LVLM2", C.Encode("le", STUB.Rec{ id = EP.OperationId("decay:" .. week, "*"), k = "decay", x = 10, r = "Ana", e = GetServerTime() + 60 * 86400 }), "GUILD", "Ana-Testrealm")
ok, why = EP.ApplyDecay()
assert(not ok and why == "done" and decays() == 2, "Ana's counts for the week")
assert(near(select(1, EP.Of("Mario")), 90), "100 less 10%")
-- 0% means no decay
EP.SetRules({ decay = 0 })
STUB.serverSkew = 14 * 86400
ok, why = EP.ApplyDecay()
assert(not ok and why == "off", "a 0% decay is off")
EP.SetRules({ decay = 10 })

-- the reminder: only in EPGP
assert(not EP.DecayDue(), "not in EPGP: no reminder")
assert(LR.SetRules({ mode = "epgp" }))
assert(EP.DecayDue(), "EPGP, this week's decay missing: due")
STUB.lastPopup = nil
assert(EP.CheckDecay() and STUB.lastPopup == "LEVELMATES_EPGP_DECAY", "asked")
assert(not EP.CheckDecay(), "once a session for a week")
STUB.PressPopup(2)   -- later: nothing written, asked again next session
assert(EP.DecayDue() and decays() == 2, "later: still due")
assert(EP.DecayDue() and decays() == 2, "later: still due")
EP.asked = nil   -- a new session
assert(EP.CheckDecay())
STUB.PressPopup(3)   -- not this week
assert(not EP.DecayDue() and decays() == 2, "silenced for this week on this client")
STUB.serverSkew = 21 * 86400
assert(EP.DecayDue() and EP.CheckDecay(), "the week after: asked again")
STUB.PressPopup(1)   -- apply
assert(not EP.DecayDue() and decays() == 3 and EP.DecayOf(EP.Week()), "applied from the reminder")
-- members are never asked and cannot apply
STUB.serverSkew = 28 * 86400
STUB.guildRoles.Tester = 4; STUB.iAmOfficer = false; R.InvalidateGuildRoster()
assert(not EP.DecayDue() and not EP.ApplyDecay(), "a member: no reminder, no decay")
print("ok")
