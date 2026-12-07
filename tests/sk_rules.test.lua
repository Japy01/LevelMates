-- SK as a mode (spec 2026-12-08-levelmates-sk-info-design, SK 2 and 3): the switch lives in SK's own settings (lsko),
-- never in lru.md, which keeps its released values for older clients; EPGP and SK are never both the mode (choosing
-- one turns the other off; crossed choices: the newer record wins); /lm botinmodo sk; the summary says the SK rules;
-- automatic entry: an officer's client adds the guildmates of the raid group who are on no list, once, with an id two
-- officers share, again after a removal, never with the setting off
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Bea = 4, Ciro = 4 }; STUB.iAmOfficer = true
STUB.guildMembers = { Tester = true, Ana = true, Bea = true, Ciro = true }
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local K, LR, EP, S, C, L, R = ns.SuicideKings, ns.LootRaid, ns.Epgp, ns.Sync, ns.Comm, ns.L, ns.Roster
R.InvalidateGuildRoster()

-- the slash command: SK on, lru untouched
SlashCmdList.LEVELMATES("botinmodo sk")
assert(LR.Rules().mode == "sk" and K.Rules().on and K.On(), "/lm botinmodo sk")
assert(S.Get("lru", "rules").d.md == "council" and LR.Rules().baseMode == "council", "lru keeps a value older clients know")
-- EPGP turns SK off, SK turns EPGP off, a plain mode turns both off
assert(LR.SetRules({ mode = "epgp" }) and LR.Rules().mode == "epgp" and not K.Rules().on and EP.Rules().on, "EPGP: SK off")
assert(LR.SetRules({ mode = "sk" }) and LR.Rules().mode == "sk" and K.Rules().on and not EP.Rules().on, "SK: EPGP off")
assert(LR.SetRules({ mode = "roll" }) and LR.Rules().mode == "roll" and not K.Rules().on and not EP.Rules().on, "a roll: neither")
-- crossed: an older client (or an officer at the same moment) turned EPGP on while SK was on: the newer record wins
assert(LR.SetRules({ mode = "sk" }))
STUB.Advance(5)
STUB.Receive("LVLM2", C.Encode("lre", STUB.Rec{ id = "rules", dc = 10, bg = 100, os = 50, me = 0, wd = 4, rh = 7, on = 1 }), "GUILD", "Ana-Testrealm")
assert(EP.Rules().on and K.Rules().on and LR.Rules().mode == "epgp", "both on: EPGP's record is newer")
STUB.Advance(5)
assert(K.SetRules({ on = false }) and K.SetRules({ on = true }))
assert(LR.Rules().mode == "sk", "both on: SK's record is newer now")
assert(LR.SetRules({ mode = "sk" }) and not EP.Rules().on, "choosing SK again turns EPGP off")
-- the summary
assert(K.SetRules({ lists = "two", drop = "present", newcomers = "random", auto = false }))
local text = LR.RulesSummary()
assert(text:find(string.format(L.LOOT_RULE_MODE, L.LC_MODE_sk), 1, true) and text:find(L.SK_RULE_LISTS_two, 1, true) and text:find(L.SK_RULE_DROP_present, 1, true)
	and text:find(L.SK_RULE_NEW_random, 1, true) and text:find(L.SK_RULE_NOAUTO, 1, true), "the summary: " .. text)
assert(K.SetRules({ lists = "one", drop = "all", newcomers = "bottom", auto = true }))
text = LR.RulesSummary()
assert(text:find(L.SK_RULE_LISTS_one, 1, true) and text:find(L.SK_RULE_DROP_all, 1, true) and text:find(L.SK_RULE_NEW_bottom, 1, true) and text:find(L.SK_RULE_AUTO, 1, true), "defaults: " .. text)

-- automatic entry: the raid group, guildmates only
IsInGroup = function() return true end; IsInRaid = function() return true end
STUB.groupSize = 4
STUB.units.raid1 = { name = "Tester" }; STUB.units.raid2 = { name = "Bea" }; STUB.units.raid3 = { name = "Zed" }; STUB.units.raid4 = { name = "Ciro" }
assert(K.Add("Ciro")); STUB.Advance(1)
LR.Start()   -- the raid opens: LM_LOOT_RAID
-- (several at the same moment: in their ids' order, the same on every client)
assert(#K.List() == 3 and K.Position("Ciro") == 1 and K.Position("Tester") and K.Position("Bea") and K.Position("Zed") == nil, "the guildmates entered, a stranger did not: " .. table.concat(K.List(), ","))
local order = table.concat(K.List(), ",")
assert(S.Get("lsk", K.AutoId("Bea", nil)) and S.Get("lsk", K.AutoId("Bea", nil)).d.k == "add", "an id another officer shares")
assert(K.AutoAdd() == 0, "once")
-- another officer's copy of the same entry: one record
local mine = S.Get("lsk", K.AutoId("Bea", nil))
STUB.Receive("LVLM2", C.Encode("lsk", STUB.Rec{ id = K.AutoId("Bea", nil), k = "add", n = "Bea", at = mine.d.at }), "GUILD", "Ana-Testrealm")
assert(S.Get("lsk", K.AutoId("Bea", nil)).o == "Ana" or S.Get("lsk", K.AutoId("Bea", nil)).o == "Tester", "one copy")
assert(table.concat(K.List(), ",") == order, "still once on the list")
-- removed and seen again: in again, a new id
STUB.Advance(1); assert(K.Remove("Bea")); STUB.Advance(1)
assert(K.Position("Bea") == nil)
assert(K.AutoAdd() == 1 and K.Position("Bea") == 3, "back after a removal")
-- the setting off: nobody enters
STUB.Advance(1); assert(K.Remove("Bea")); STUB.Advance(1)
assert(K.SetRules({ auto = false }) and K.AutoAdd() == 0 and K.Position("Bea") == nil, "off: nobody enters")
-- not in SK: nobody enters
assert(K.SetRules({ auto = true }) and LR.SetRules({ mode = "council" }) and K.AutoAdd() == 0, "not the mode: nobody enters")
-- members never write
assert(LR.SetRules({ mode = "sk" }))
STUB.iAmOfficer = false; STUB.guildRoles.Tester = 4; R.InvalidateGuildRoster()
assert(K.AutoAdd() == 0 and not K.Add("Bea") and not K.SetRules({ lists = "two" }), "members write nothing")
print("ok")
