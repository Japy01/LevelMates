-- What the game says of another player, made safe for the war list: "Name Surname", guild and class; secrets and
-- failing calls are nil, never an error
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(1)
local War = ns.War
-- text for records
assert(War.Clean("a|b\nc", 100) == "a b c" and War.Clean("   ", 10) == nil and War.Clean(nil, 10) == nil, "one plain line")
assert(#War.Clean(string.rep("é", 80), 100) <= 100, "cut on a whole character")
assert(War.CleanName("Malo-" .. GetRealmName()) == "Malo" and War.CleanName("Malo Feo") == "Malo Feo", "my realm is cut")
assert(War.ClassWord("ROGUE") == "ROGUE" and War.ClassWord("rogue") == nil and War.ClassWord("RO|GUE") == nil, "a class file")
assert(War.Zone() == "Mulgore", "where I am")
-- another player
STUB.units.target = { name = "Malo", surname = "Feo", player = true, guild = "Los Rojos", classFile = "ROGUE" }
assert(War.UnitIsPlayer("target") and War.UnitName("target") == "Malo Feo", "Name Surname: " .. tostring(War.UnitName("target")))
assert(War.UnitGuild("target") == "Los Rojos" and War.UnitClass("target") == "ROGUE", "guild and class")
STUB.units.target = { name = "Solo", surname = GetRealmName(), player = true }
assert(War.UnitName("target") == "Solo" and War.UnitGuild("target") == nil, "a realm is no surname; no guild")
STUB.units.target = { name = "Lobo" }
assert(not War.UnitIsPlayer("target"), "not a player")
-- secrets and failing calls
issecretvalue = function(v) return v == "Secreto" end
STUB.units.target = { name = "Secreto", player = true, guild = "Secreto" }
assert(War.UnitName("target") == nil and War.UnitGuild("target") == nil, "secrets are nil")
issecretvalue = nil
local realGuild = GetGuildInfo
GetGuildInfo = function() error("protected") end
assert(War.UnitGuild("target") == nil, "a failing call is nil")
GetGuildInfo = realGuild
STUB.units.target = nil
-- the old API's 1 is a player too; a map lookup that fails is "?", never an error
STUB.units.target = { name = "Uno", player = 1 }
assert(War.UnitIsPlayer("target") == true, "1 is a player")
STUB.units.target = nil
local realZone, realInfo = STUB.player.zone, C_Map.GetMapInfo
STUB.player.zone = nil
assert(War.Zone() == "Map 1412", "no zone text: the map's name")
C_Map.GetMapInfo = function() error("protected") end
assert(War.Zone() == "?", "a failing map lookup: ?")
STUB.player.zone, C_Map.GetMapInfo = realZone, realInfo
