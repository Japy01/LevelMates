-- The DKP decay at the reset moment, and completable (spec 2026-12-07, decision 4): each person's cut comes from their
-- balance at the week's reset (entries written before it), not from the balance at the click, so points earned after
-- the reset are not cut; never more than the balance now (balances never go below 0); a week whose mark exists but
-- whose entries are only partly written is completed by another click, without duplicates, and only then is "done";
-- the Rules page says so and lets the officer complete it
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4, Pedro = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local DR, LT, LR, EP, R, S, C, L, B = ns.DkpRules, ns.Loot, ns.LootRaid, ns.Epgp, ns.Roster, ns.Sync, ns.Comm, ns.L, ns.Board
R.InvalidateGuildRoster()
local function bal(name) return (LT.Balance(name)) end
local function entries(start, name) local n = 0; for _, rec in ipairs(S.List("lk")) do if rec.id == LT.OperationId("dkpdecay:" .. start, name) then n = n + 1 end end; return n end
assert(LR.SetRules({ mode = "dkp" }) and DR.SetRules({ decay = 10 }))

-- last week: Mario 100, Luis 60, Pedro 20; this week, after the reset: Mario +50, Pedro spends his 20
STUB.serverSkew = -7 * 86400
LT.Post("Mario", 100, "adj", "inicio"); LT.Post("Luis", 60, "adj", "inicio"); LT.Post("Pedro", 20, "adj", "inicio")
STUB.serverSkew = 0
LT.Post("Mario", 50, "boss", "Lucifron"); LT.Post("Pedro", -20, "spend", "Casco")
local week = EP.WeekStart()
local pending = DR.DecayPending(week)
assert(#pending == 2 and pending[1].name == "Luis" and pending[1].cut == 6 and pending[2].name == "Mario" and pending[2].cut == 10, "owed at the reset: Luis 6, Mario 10; Pedro has nothing left now")
local id, n = DR.ApplyDecay()
assert(id == "d" .. week and n == 2, "the mark and two entries: " .. tostring(id) .. " " .. tostring(n))
assert(bal("Mario") == 140 and bal("Luis") == 54 and bal("Pedro") == 0, "10% of what each had at the reset, not of what Mario earned after it: " .. bal("Mario"))
local ok, why = DR.ApplyDecay()
assert(not ok and why == "done" and #DR.DecayPending(week) == 0, "every entry there: done")

-- next week: Ana's mark arrived with only her entry for Mario (her client stopped half-way); my click completes it
STUB.serverSkew = 7 * 86400
local week2 = EP.WeekStart()
local far = GetServerTime() + 60 * 86400
STUB.Receive("LVLM2", C.Encode("ldd", STUB.Rec{ id = "d" .. week2, at = week2, x = 10, e = far }), "GUILD", "Ana-Testrealm")
STUB.Receive("LVLM2", C.Encode("lk", STUB.Rec{ id = LT.OperationId("dkpdecay:" .. week2, "Mario"), w = "Mario", p = -14, k = "adj", r = string.format(L.DKP_DECAY_REASON, 10), e = far }), "GUILD", "Ana-Testrealm")
assert(DR.DecayOf(week2) and bal("Mario") == 126 and #DR.DecayPending(week2) == 1 and DR.DecayPending(week2)[1].name == "Luis", "half applied: Luis still owed")
assert(not DR.DecayDue(), "the mark is there: no reminder")
-- the Rules page: applied, with entries missing, and the button lets me complete it
B.Toggle(); B.ShowTab("loot")
B.lootRulesButton.scripts.OnClick(B.lootRulesButton)
local P = B.lootRules
assert(P.dk.decayNow:IsShown() and P.dk.decayNow:IsEnabled() and P.dk.decayState.text == string.format(L.DKP_DECAY_STATE_PART, "Ana", date("%d/%m %H:%M", DR.DecayOf(week2).v), 1), "half applied: " .. tostring(P.dk.decayState.text))
P.dk.decayNow.scripts.OnClick(P.dk.decayNow)
assert(entries(week2, "Mario") == 1 and entries(week2, "Luis") == 1 and bal("Mario") == 126 and bal("Luis") == 49, "Luis's written, Mario's kept: " .. bal("Luis"))
assert(DR.DecayOf(week2).o == "Ana", "the mark stays Ana's")
assert(not P.dk.decayNow:IsEnabled() and P.dk.decayState.text:find("Ana", 1, true), "complete: applied, the button off")
ok, why = DR.ApplyDecay()
assert(not ok and why == "done" and bal("Luis") == 49, "a third click: done, nothing more")

-- the mark's percent decides a completed week, whatever the rules say now
STUB.serverSkew = 14 * 86400
local week3 = EP.WeekStart()
STUB.Receive("LVLM2", C.Encode("ldd", STUB.Rec{ id = "d" .. week3, at = week3, x = 50, e = GetServerTime() + 60 * 86400 }), "GUILD", "Ana-Testrealm")
id, n = DR.ApplyDecay()
assert(id == "d" .. week3 and n == 2 and bal("Mario") == 63 and bal("Luis") == 25, "half of each, the mark's 50%: " .. bal("Mario") .. "/" .. bal("Luis"))
print("ok")
