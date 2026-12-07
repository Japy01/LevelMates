-- The weekly DKP decay (spec 2026-12-07, decision 4): an officer's click writes the week's mark (ldd) and then one
-- adj entry per person with points at the reset, -floor(balance × % / 100), none when that is 0; once a week (the mark, then
-- ids made from the week and the person, so a second officer collides); any officer's copy of the mark replaces
-- another's; the reminder (Apply, Later, Not this week) asks officers in DKP outside instances once a session for
-- a week, never in EPGP, never in the first minutes after login nor while the ledger is catching up; members cannot
-- apply it
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local DR, LT, LR, EP, R, S, C, L = ns.DkpRules, ns.Loot, ns.LootRaid, ns.Epgp, ns.Roster, ns.Sync, ns.Comm, ns.L
R.InvalidateGuildRoster()
local function bal(name) return (LT.Balance(name)) end
local function decayEntries(start, name) local n = 0; for _, rec in ipairs(S.List("lk")) do if rec.d.w == name and rec.id == LT.OperationId("dkpdecay:" .. start, name) then n = n + 1 end end; return n end
STUB.serverSkew = -7 * 86400   -- last week: the decay cuts the balances at this week's reset
LT.Post("Mario", 100, "adj", "inicio"); LT.Post("Luis", 55, "adj", "inicio"); LT.Post("Ana", 9, "adj", "inicio")
LT.Post("Pedro", 20, "adj", "inicio"); LT.Post("Pedro", -20, "spend", "Casco")
STUB.serverSkew = 0
assert(LR.SetRules({ mode = "dkp" }))
local ok, why = DR.ApplyDecay()
assert(not ok and why == "off", "0% by default: off")
assert(DR.SetRules({ decay = 10 }))
local week = EP.WeekStart()
local id, n = DR.ApplyDecay()
assert(id == "d" .. week and n == 2, "the mark and two entries: " .. tostring(id) .. " " .. tostring(n))
assert(bal("Mario") == 90 and bal("Luis") == 50 and bal("Ana") == 9 and bal("Pedro") == 0, "10 and 5 off; 0.9 rounds to nothing; 0 stays: " .. bal("Luis") .. "/" .. bal("Ana"))
local e = S.Get("lk", LT.OperationId("dkpdecay:" .. week, "Mario"))
assert(e and e.d.k == "adj" and e.d.p == -10 and e.d.r == string.format(L.DKP_DECAY_REASON, 10), "Mario's entry")
local mark = DR.DecayOf(week)
assert(mark and mark.d.at == week and mark.d.x == 10 and mark.o == ns.Me(), "the week's mark")
ok, why = DR.ApplyDecay()
assert(not ok and why == "done" and bal("Mario") == 90, "once a week")

-- next week: Ana's entry for Mario arrived before her mark; my click writes the mark and leaves Mario's be (records
-- received while the clock is moved carry an expiry far enough ahead: STUB.Rec's is a day)
STUB.serverSkew = 7 * 86400
local week2 = EP.WeekStart()
assert(week2 == week + 604800, "the next week")
STUB.Receive("LVLM2", C.Encode("lk", STUB.Rec{ id = LT.OperationId("dkpdecay:" .. week2, "Mario"), w = "Mario", p = -9, k = "adj", r = string.format(L.DKP_DECAY_REASON, 10), e = GetServerTime() + 60 * 86400 }), "GUILD", "Ana-Testrealm")
assert(bal("Mario") == 81, "Ana's entry for Mario")
id, n = DR.ApplyDecay()
assert(id == "d" .. week2 and n == 1 and bal("Mario") == 81 and bal("Luis") == 45 and decayEntries(week2, "Mario") == 1, "Mario keeps Ana's single entry, Luis gets mine: " .. tostring(n) .. " " .. bal("Mario"))
-- Ana's newer copy of the mark replaces mine; a member's mark is refused
local newer = GetServerTime() + 100
STUB.Receive("LVLM2", C.Encode("ldd", STUB.Rec{ id = "d" .. week2, at = week2, x = 10, v = newer, e = GetServerTime() + 60 * 86400 }), "GUILD", "Ana-Testrealm")
assert(DR.DecayOf(week2).v == newer, "Ana's copy taken: " .. tostring(DR.DecayOf(week2).v))
local week3 = week2 + 604800
STUB.Receive("LVLM2", C.Encode("ldd", STUB.Rec{ id = "d" .. week3, at = week3, x = 10 }), "GUILD", "Mario-Testrealm")
assert(not DR.DecayOf(week3), "Mario is no officer")

-- the reminder: DKP only, a decay above 0, outside instances
STUB.serverSkew = 14 * 86400
assert(EP.WeekStart() == week3, "the third week")
-- not right after login (the first five minutes) nor while a catch-up of the ledger is still arriving: a decay on a
-- half ledger would cut the wrong balances (final review fix 5)
local due, why = DR.DecayDue()
assert(not due and why == "settling", "just logged in: not yet")
DR.loginAt = GetTime() - 400
assert(DR.DecayDue(), "five minutes on: due")
STUB.Receive("LVLM2", C.Encode("lk", STUB.Rec{ id = "kAnaLate1", w = "Pedro", p = 1, k = "adj", r = "tarde", e = GetServerTime() + 60 * 86400 }), "WHISPER", "Ana-Testrealm")
assert(S.CatchingUp("lk") and not DR.DecayDue(), "a catch-up of the ledger arriving: not yet")
STUB.Advance(130)
assert(not S.CatchingUp("lk") and DR.DecayDue(), "settled: due")
DR.SetRules({ decay = 0 })
assert(not DR.DecayDue(), "0%: no reminder")
DR.SetRules({ decay = 10 })
assert(LR.SetRules({ mode = "epgp" }))
assert(not DR.DecayDue(), "EPGP: no DKP reminder")
assert(LR.SetRules({ mode = "dkp" }))
assert(DR.DecayDue() and not EP.DecayDue(), "DKP: the DKP reminder, not EPGP's")
STUB.inInstance = true
assert(not DR.DecayDue(), "inside an instance: no reminder")
STUB.inInstance = nil
STUB.lastPopup = nil
assert(DR.CheckDecay() and STUB.lastPopup == "LEVELMATES_DKP_DECAY", "asked")
assert(not DR.CheckDecay(), "once a session for a week")
STUB.PressPopup(2)   -- later: nothing written, asked again next session
assert(DR.DecayDue() and not DR.DecayOf(week3), "later: still due")
DR.asked = nil   -- a new session
assert(DR.CheckDecay())
STUB.PressPopup(3)   -- not this week
assert(not DR.DecayDue() and not DR.DecayOf(week3), "silenced for this week on this client")
STUB.serverSkew = 21 * 86400
local week4 = EP.WeekStart()
assert(DR.DecayDue() and DR.CheckDecay(), "the week after: asked again")
STUB.PressPopup(1)   -- apply
assert(not DR.DecayDue() and DR.DecayOf(week4) and bal("Mario") == 73 and bal("Luis") == 41, "applied from the reminder: " .. bal("Mario") .. "/" .. bal("Luis"))
-- members are never asked and cannot apply
STUB.serverSkew = 28 * 86400
STUB.guildRoles.Tester = 4; STUB.iAmOfficer = false; R.InvalidateGuildRoster()
assert(not DR.DecayDue() and not DR.ApplyDecay() and bal("Mario") == 73, "a member: no reminder, no decay")
print("ok")
