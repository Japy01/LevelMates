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
assert(EP.WeekStart(1760511600) == 1760511600 and EP.WeekStart(1760511600 - 1) == 1760511600 - 604800, "Wednesday 07:00 starts a week")
assert(EP.WeekStart(1760511600 + 6 * 86400) == 1760511600, "the same week until the next Wednesday")
EP.SetRules({ weekday = 3 })
assert(EP.WeekStart(1760425200) == 1760425200 and EP.WeekStart(1760425200 - 1) == 1760425200 - 604800, "Tuesday 07:00 with Tuesday as the reset day")
EP.SetRules({ weekday = 4 })
-- the reset hour (lre.rh, 0-23 UTC, 07:00 by default): US's Tuesday 15:00 UTC starts its week at 15:00, so Tuesday
-- 07:00 is still the week before
assert(EP.Rules().resetHour == 7 and EP.RESET_HOUR == 7, "07:00 UTC by default")
EP.SetRules({ weekday = 3, resetHour = 15 })
assert(EP.Rules().resetHour == 15 and S.Get("lre", "rules").d.rh == 15 and EP.Rules().weekday == 3, "the hour kept in rh")
local tue15 = 1760425200 + 8 * 3600
assert(EP.WeekStart(tue15) == tue15 and EP.WeekStart(tue15 - 1) == tue15 - 604800 and EP.WeekStart(1760425200) == tue15 - 604800, "Tuesday 15:00 UTC starts the week")
assert(EP.RulesText():find(string.format(L.EPGP_RESET_AT, L.EPGP_DAY_3, "15:00"), 1, true), "the summary says the hour: " .. EP.RulesText())
EP.SetRules({ resetHour = 0 })
assert(EP.Rules().resetHour == 0 and EP.WeekStart(1760400000) == 1760400000, "midnight UTC")
EP.SetRules({ resetHour = 99 })
assert(EP.Rules().resetHour == 23, "kept within 0-23")
EP.SetRules({ weekday = 4, resetHour = 7 })
assert(not EP.RulesText():find("UTC", 1, true), "07:00: only the day")
assert(EP.ResetPreset(4, 7) == "eu" and EP.ResetPreset(3, 15) == "us" and EP.ResetPreset(3, 7) == nil, "the region presets")

-- a decay: 10% off EP and GP of everyone so far
STUB.serverSkew = -7 * 86400   -- written the week before: a decay does not touch entries after its reset
EP.Post("Mario", 100, 0, "ep", "a"); EP.Post("Mario", 0, 50, "gp", "b")
STUB.serverSkew = 0
local id = EP.ApplyDecay()
assert(id and id == EP.OperationId("decay:" .. EP.WeekStart(), "*"), "applied, its id from the week")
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
assert(EP.DecayOf(EP.WeekStart()) and EP.DecayOf(EP.WeekStart()).o == ns.Me(), "who applied it")

-- next week, Ana's decay arrives first: mine is then "done", still one that week
STUB.serverSkew = 7 * 86400
local week = EP.WeekStart()
STUB.Receive("LVLM2", C.Encode("le", STUB.Rec{ id = EP.OperationId("decay:" .. week, "*"), k = "decay", x = 10, at = week, r = "Ana", e = GetServerTime() + 60 * 86400 }), "GUILD", "Ana-Testrealm")
ok, why = EP.ApplyDecay()
assert(not ok and why == "done" and decays() == 2, "Ana's counts for the week")
assert(near(select(1, EP.Of("Mario")), 90), "100 less 10%")
-- two copies of one week's decay converge: Ana's newer copy replaces the one held, one decay, the same balances
local did = EP.OperationId("decay:" .. week, "*")
local newer = GetServerTime() + 60
STUB.Receive("LVLM2", C.Encode("le", STUB.Rec{ id = did, k = "decay", x = 10, at = week, r = "Ana", v = newer, e = GetServerTime() + 60 * 86400 }), "GUILD", "Ana-Testrealm")
assert(decays() == 2 and near(select(1, EP.Of("Mario")), 90) and S.Get("le", did).v == newer, "Ana's newer copy replaced it: " .. tostring(S.Get("le", did).v))
assert(not EP.Post("Mario", 100001, 0, "ep", "x"), "over the wire limit")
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
STUB.inInstance = true
assert(not EP.DecayDue(), "inside an instance: no reminder")
STUB.inInstance = nil
STUB.lastPopup = nil
assert(EP.CheckDecay() and STUB.lastPopup == "LEVELMATES_EPGP_DECAY", "asked")
assert(not EP.CheckDecay(), "once a session for a week")
STUB.PressPopup(2)   -- later: nothing written, asked again next session
assert(EP.DecayDue() and decays() == 2, "later: still due")
EP.asked = nil   -- a new session
assert(EP.CheckDecay())
STUB.PressPopup(3)   -- not this week
assert(not EP.DecayDue() and decays() == 2, "silenced for this week on this client")
STUB.serverSkew = 21 * 86400
assert(EP.DecayDue() and EP.CheckDecay(), "the week after: asked again")
STUB.PressPopup(1)   -- apply
assert(not EP.DecayDue() and decays() == 3 and EP.DecayOf(EP.WeekStart()), "applied from the reminder")
-- members are never asked and cannot apply
STUB.serverSkew = 28 * 86400
STUB.guildRoles.Tester = 4; STUB.iAmOfficer = false; R.InvalidateGuildRoster()
assert(not EP.DecayDue() and not EP.ApplyDecay(), "a member: no reminder, no decay")
print("ok")
