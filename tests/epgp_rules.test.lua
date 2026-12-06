-- EPGP rules (spec 2026-12-06-levelmates-epgp-design, decision 8 and Registros): defaults, officers only, clamped;
-- the mode lives in lre (on), never in lru.md, which older clients would refuse whole; switching back restores
-- the previous mode
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local EP, LR, S, R, C = ns.Epgp, ns.LootRaid, ns.Sync, ns.Roster, ns.Comm
R.InvalidateGuildRoster()
local r = EP.Rules()
assert(r.decay == 10 and r.baseGP == 100 and r.osPct == 50 and r.minEP == 0 and r.weekday == 4 and r.on == false, "defaults")
assert(EP.SetRules({ decay = 15, baseGP = 50, osPct = 40, minEP = 20, weekday = 3 }), "saved")
r = EP.Rules()
assert(r.decay == 15 and r.baseGP == 50 and r.osPct == 40 and r.minEP == 20 and r.weekday == 3, "read back")
assert(EP.SetRules({ decay = 300, baseGP = 0 }) and EP.Rules().decay == 100 and EP.Rules().baseGP == 1, "clamped")
assert(EP.SetRules({ on = 0 }) and not EP.Rules().on, "on = 0 is off")
-- the mode: in lre; lru keeps the one before
assert(LR.SetRules({ mode = "dkp" }) and LR.Rules().mode == "dkp" and LR.Rules().baseMode == "dkp", "dkp first")
assert(LR.SetRules({ mode = "epgp" }), "to epgp")
local md = S.Get("lru", "rules").d.md
assert(LR.Rules().mode == "epgp" and EP.Rules().on and md == "dkp", "epgp on, lru still says dkp: " .. tostring(md))
assert(LR.SetRules({ boss = 7 }) and LR.Rules().mode == "epgp" and S.Get("lru", "rules").d.md == "dkp", "other rules saved in EPGP keep lru's mode")
assert(LR.SetRules({ mode = "council" }) and LR.Rules().mode == "council" and not EP.Rules().on, "off again, to council")
-- a member cannot; a stranger's record is refused
STUB.guildRoles.Tester = 4; STUB.iAmOfficer = false; R.InvalidateGuildRoster()
assert(not EP.SetRules({ decay = 5 }) and EP.Rules().decay == 100, "a member cannot")
STUB.Receive("LVLM2", C.Encode("lre", STUB.Rec{ v = GetServerTime() + 60, id = "rules", dc = 1, bg = 1, os = 1, me = 0, wd = 1, on = 1 }), "GUILD", "Mario-Testrealm")
assert(EP.Rules().decay == 100 and not EP.Rules().on, "Mario is no officer")
STUB.Receive("LVLM2", C.Encode("lre", STUB.Rec{ v = GetServerTime() + 60, id = "rules", dc = 20, bg = 100, os = 50, me = 0, wd = 4, on = 1 }), "GUILD", "Ana-Testrealm")
assert(EP.Rules().decay == 20 and LR.Rules().mode == "epgp", "Ana's is taken")
-- the stub now gives quality, level and slot when a test sets them
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
local _, _, q, il, _, _, _, _, loc = ns.ItemInfo(9101)
assert(q == 4 and il == 66 and loc == "INVTYPE_2HWEAPON" and ns.Loot.SlotOf(9101) == 16, "the stub's item info")
print("ok")
