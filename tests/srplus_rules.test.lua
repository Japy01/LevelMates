-- SR+ (spec 2026-12-07-levelmates-srplus-design, decision 1 and Registros): the settings live in lsr (never in lru or
-- lro, which older clients would refuse whole), defaults, officers only, clamped, unknown values kept, nothing
-- written when nothing changed; SR+ goes with a roll or the council, never with DKP or EPGP; it decides an item only
-- when someone reserved it; the history's ids, and its life: an award's (180 days)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SP, LR, LT, S, R, C = ns.SrPlus, ns.LootRaid, ns.Loot, ns.Sync, ns.Roster, ns.Comm
R.InvalidateGuildRoster()
local r = SP.Rules()
assert(not r.on and r.bonus == 10 and r.cap == 50 and r.per == "week" and r.miss == "switch" and r.grace == 3 and not r.spend and r.tie == "reroll", "defaults")
local n = #STUB.sent
assert(SP.SetRules({ on = false, bonus = 10, grace = 3, tie = "reroll" }) and S.Get("lsr", "rules") == nil and #STUB.sent == n, "nothing changed: nothing written")
assert(SP.SetRules({ on = true, bonus = 20, cap = 0, per = "round", miss = "keep", grace = 0, spend = true, tie = "bonus" }), "saved")
r = SP.Rules()
assert(r.on and r.bonus == 20 and r.cap == 0 and r.per == "round" and r.miss == "keep" and r.grace == 0 and r.spend and r.tie == "bonus", "read back")
assert(SP.SetRules({ bonus = 500, cap = 900, grace = 99, per = "month", miss = "halve", tie = "coin" }), "odd values")
r = SP.Rules()
assert(r.bonus == 100 and r.cap == 500 and r.grace == 20 and r.per == "round" and r.miss == "keep" and r.tie == "bonus", "numbers clamped, unknown values kept")
assert(SP.SetRules({ bonus = 0, cap = -3, grace = -1, miss = "lose", spend = false }) and SP.Rules().bonus == 1 and SP.Rules().cap == 0 and SP.Rules().grace == 0, "the bonus is at least 1, the cap and the absences at least 0")
assert(SP.SetRules({ miss = "switch" }) and SP.Rules().miss == "switch" and not SP.Rules().spend, "the three ways, spending off")
local d = S.Get("lsr", "rules").d
assert(d.on == 1 and d.bp == 1 and d.cap == 0 and d.per == "round" and d.miss == "switch" and d.gr == 0 and d.sp == 0 and d.tie == "bonus", "the record's fields")
assert(S.Get("lru", "rules") == nil and S.Get("lrx", "rules") == nil, "lru and lrx untouched")
-- with a roll or the council; never with DKP or EPGP
assert(SP.SetRules({ on = true }) and LR.Rules().mode == "council" and SP.Active(), "council: active")
assert(LR.SetRules({ mode = "roll" }) and SP.Active(), "roll: active")
assert(LR.SetRules({ mode = "dkp" }) and not SP.Active(), "DKP: not")
assert(LR.SetRules({ mode = "epgp" }) and not SP.Active(), "EPGP: not")
assert(LR.SetRules({ mode = "roll" }))
-- it decides an item only when someone reserved it, in a roll or council session
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"
assert(LT.OpenReserves() and LT.Reserve(9101), "reserved")
assert(SP.Applies("roll", 9101) and SP.Applies("council", 9101) and not SP.Applies("dkp", 9101) and not SP.Applies("dkpfix", 9101) and not SP.Applies("epgp", 9101), "the modes")
assert(not SP.Applies("roll", 9102), "nobody reserved it: the usual mode")
assert(SP.SetRules({ on = false }) and not SP.Applies("roll", 9101) and not SP.Active(), "off")
-- the history's ids: the same from the same three, within a record id's 24 characters; item 0 is "there, nothing
-- reserved"; it lives as long as an award
local id = SP.HistoryId("Mario", 9101, "w1760000000")
assert(id == SP.HistoryId("Mario", "9101", "w1760000000") and id:match("^h%x+$") and #id == 17, "deterministic: " .. id)
assert(id ~= SP.HistoryId("Mario", 9101, "r1760000000") and id ~= SP.HistoryId("Ana", 9101, "w1760000000") and id ~= SP.HistoryId("Mario", 0, "w1760000000"), "the period's kind, the name and the item count")
assert(SP.HISTORY_LIFE == LT.AWARD_LIFE, "an award's life")
assert(S.Put("lrh", SP.HistoryId("Mario", 0, "w1760000000"), { n = "Mario", i = 0, pd = "w1760000000" }), "item 0 is valid")
assert(S.Get("lrh", SP.HistoryId("Mario", 0, "w1760000000")).e <= GetServerTime() + LT.AWARD_LIFE, "it expires with awards")
-- a member cannot; a stranger's record is refused, an officer's taken
STUB.guildRoles.Tester = 4; STUB.iAmOfficer = false; R.InvalidateGuildRoster()
assert(not SP.SetRules({ on = true }) and not SP.Rules().on, "a member cannot")
local soon = GetServerTime() + 100
STUB.Receive("LVLM2", C.Encode("lsr", STUB.Rec{ id = "rules", on = 1, bp = 5, cap = 5, per = "week", miss = "lose", gr = 1, sp = 1, tie = "reroll", v = soon }), "GUILD", "Mario-Testrealm")
assert(not SP.Rules().on and SP.Rules().bonus == 1, "Mario is no officer")
STUB.Receive("LVLM2", C.Encode("lsr", STUB.Rec{ id = "rules", on = 1, bp = 15, cap = 45, per = "week", miss = "lose", gr = 2, sp = 1, tie = "reroll", v = soon + 1 }), "GUILD", "Ana-Testrealm")
r = SP.Rules()
assert(r.on and r.bonus == 15 and r.cap == 45 and r.per == "week" and r.miss == "lose" and r.grace == 2 and r.spend and r.tie == "reroll", "Ana's is taken")
print("ok")
