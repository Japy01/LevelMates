-- Characters with a surname (review of block 4, item 4): on Forever UnitName gives "Name", "Surname" (the surname where
-- the realm would go) and the guild knows "Name Surname". The raid group's names and the master loot candidates join
-- them, so SK's automatic entry, the present list of a win and the win itself use the full name the roster has.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, ["Gigas Caramba"] = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.guildMembers = { Tester = true, ["Gigas Caramba"] = true, Luis = true }
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local K, LT, LW, LS, LR, C, R = ns.SuicideKings, ns.Loot, ns.LootWindow, ns.LootSession, ns.LootRaid, ns.Comm, ns.Roster
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
IsInGroup = function() return true end; IsInRaid = function() return true end
STUB.inInstance = true; STUB.groupSize = 3
STUB.units.raid1 = { name = "Tester" }; STUB.units.raid2 = { name = "Gigas", surname = "Caramba" }; STUB.units.raid3 = { name = "Luis" }

-- the group, with the surname
local names = table.concat(LR.GroupNames(), ",")
assert(names:find("Gigas Caramba", 1, true), "the full name in the group: " .. names)
-- automatic entry: the roster's name
assert(LR.SetRules({ mode = "sk" }) and K.SetRules({ drop = "present" }))
assert(K.AutoAdd() == 3 and K.Position("Gigas Caramba") and K.Position("Gigas") == nil, "added by the full name: " .. table.concat(K.List(), ","))
STUB.Advance(1)
-- a win while he is present: the present list has the full name
assert(K.Won("Luis", 9101, "aSur1", "main")); STUB.Advance(1)
local win = K.WinOf("aSur1")
assert(win.d.s:find("Gigas Caramba", 1, true), "present by the full name: " .. win.d.s)

-- the master loot candidates: the game's list says "Gigas"; the window and the award say "Gigas Caramba"
C_PartyInfo = { GetLootMethod = function() return 2 end }; Enum.LootMethod = { Master = 2 }
local corpse = { 9101 }
GetNumLootItems = function() return #corpse end
GetLootSlotLink = function(i) return STUB.items[corpse[i]] end
GetLootSlotInfo = function() return 134400, "x", 1, 0, 4 end
local candidates = { "Tester", "Gigas", "Luis" }
GetMasterLootCandidate = function(slot, index) return candidates[index] end
GiveMasterLoot = function() end
STUB.Fire("LOOT_OPENED")
local sid = LS.session.id
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9101, r = "main" }), "WHISPER", "Gigas Caramba")
LW.Select(1)
local row
for _, r in ipairs(LW.rows) do if r:IsShown() and r.candidate.name == "Gigas Caramba" then row = r end end
assert(row and row.candidate.index == 2, "the candidate by the full name, the game's index kept")
assert(LW.Give(row), "master loot from the click")
STUB.Fire("LOOT_SLOT_CLEARED", 1); STUB.Fire("LOOT_CLOSED")
local a = LT.History()[1]
assert(a.to == "Gigas Caramba" and K.WinOf(a.id) and K.WinOf(a.id).d.n == "Gigas Caramba", "the award and the win by the full name: " .. tostring(a.to))
print("ok")
