-- The bench list (spec 2026-12-08-levelmates-standby-design, decision 1): it belongs to the open raid
-- (ns.char.lootRaid.bench) on the leader's or officer's client; an officer adds by name (the guild's spelling, a unique
-- start of a name completes it), removes and clears; nobody is in the group and on the list at once (joining the group
-- takes a name off by itself, and a name in the group cannot be added); closing the raid clears it; full names
-- ("Name Surname") throughout; strangers, members and a full list are refused
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4, ["Pepe Grillo"] = 4, Paco = 4 }; STUB.iAmOfficer = true
STUB.guildMembers = { Tester = true, Ana = true, Mario = true, Luis = true, ["Pepe Grillo"] = true, Paco = true }
for i = 1, 45 do STUB.guildMembers["Raider" .. i] = true end
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SB, LR, R, L = ns.Standby, ns.LootRaid, ns.Roster, ns.L
R.InvalidateGuildRoster()
local function names() local out = {}; for _, b in ipairs(SB.List()) do out[#out + 1] = b.name end; return table.concat(out, ",") end

-- a raid group of three, me leading
STUB.groupSize = 3
IsInGroup = function() return true end; IsInRaid = function() return true end
UnitIsGroupLeader = function(unit) return unit == "player" end
STUB.units.raid1 = { name = "Tester" }; STUB.units.raid2 = { name = "Mario" }; STUB.units.raid3 = { name = "Luis" }

-- no raid open: an add by hand opens it (as /lm banda does); the list lives with it
assert(not LR.raid, "no raid yet")
assert(SB.Add("Ana") == "Ana", "added")
assert(LR.raid and ns.char.lootRaid.bench and ns.char.lootRaid.bench.Ana, "the raid opened; the list lives in it")
assert(ns.char.lootRaid.bench.Ana.since and ns.char.lootRaid.bench.Ana.by == "hand", "since when, and how")
-- the guild's spelling; a unique start of a name completes it; full names (a surname) kept whole
assert(SB.Add("pepe") == "Pepe Grillo", "a unique start completes: Pepe Grillo")
assert(SB.Add("ANA") == "Ana", "any case: the same name, once")
assert(names() == "Ana,Pepe Grillo" or names() == "Pepe Grillo,Ana", "two on the list: " .. names())
-- refused: a stranger, an ambiguous start, someone in the group, nothing
local ok, why = SB.Add("Zed")
assert(not ok and why == "name", "a stranger: " .. tostring(why))
ok, why = SB.Add("Raider")
assert(not ok and why == "name", "ambiguous: " .. tostring(why))
ok, why = SB.Add("Mario")
assert(not ok and why == "group", "in the group: " .. tostring(why))
assert(not SB.Add(""), "nothing typed")
-- remove one, then clear
assert(SB.Remove("Ana") and not SB.Has("Ana"), "removed")
assert(not SB.Remove("Ana"), "not there twice")
assert(SB.Add("Ana") and SB.Add("Paco"))
assert(SB.Clear() == 3 and names() == "", "cleared: " .. names())
-- joining the group takes a name off the list by itself
assert(SB.Add("Ana") and SB.Add("Paco"))
STUB.groupSize = 4; STUB.units.raid4 = { name = "Paco" }
STUB.Fire("GROUP_ROSTER_UPDATE")
assert(not SB.Has("Paco") and SB.Has("Ana"), "Paco joined: off the list; Ana stays")
-- a full name in the group: the unit gives the surname where the realm would go
assert(SB.Add("Pepe Grillo"))
STUB.groupSize = 5; STUB.units.raid5 = { name = "Pepe", surname = "Grillo" }
STUB.Fire("GROUP_ROSTER_UPDATE")
assert(not SB.Has("Pepe Grillo"), "Pepe Grillo joined: off the list")
STUB.groupSize = 3; STUB.units.raid4 = nil; STUB.units.raid5 = nil
-- at most 40 on the list
SB.Clear()
for i = 1, 40 do assert(SB.Add("Raider" .. i), "Raider" .. i) end
ok, why = SB.Add("Raider41")
assert(not ok and why == "full", "a full list: " .. tostring(why))
SB.Clear()
-- closing the raid clears the list
assert(SB.Add("Ana"))
LR.Stop()
assert(not LR.raid and #SB.List() == 0, "closed: no list")
-- a member who does not lead edits nothing
STUB.iAmOfficer = false; STUB.guildRoles = { Ana = 2 }; R.InvalidateGuildRoster()
UnitIsGroupLeader = function() return false end
LR.Start()
ok, why = SB.Add("Paco")
assert(not ok and why == "officer", "a member: " .. tostring(why))
LR.Stop()
-- a raid leader who is not an officer holds the raid that pays: they keep its list
UnitIsGroupLeader = function(unit) return unit == "player" end
assert(SB.Add("Paco") == "Paco" and SB.CanEdit(), "the raid's leader keeps the list")
LR.Stop()
print("ok")
