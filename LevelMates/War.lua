-- War.lua: the war list (spec 2026-12-01-levelmates-war-list-design, phase 1). Three lists: my own (this account
-- only, never sent), the guild's killers (wk: one record per enemy and per victim; each victim writes their own, the
-- victim or an officer removes it) and the guilds at war (wg: only the guild master and officers). Lookups by name,
-- and what the game says of another player: "Name Surname" (as ns.Me does for me), their guild and class. Every game
-- value goes through ns.Plain: a secret or a failure is "I don't know", never a match.
local _, ns = ...
local War = {}
ns.War = War
local L, C, R, S = ns.L, ns.Comm, ns.Roster, ns.Sync
War.NAME, War.NOTE, War.ZONE = 48, 100, 40

local function me() return ns.Me() end

-- Text for a record: plain, one line, no codes, at most max bytes; nil when nothing is left.
function War.Clean(text, max)
	text = ns.Plain(text)
	if type(text) ~= "string" then return nil end
	text = strtrim(ns.CutUtf8(strtrim((text:gsub("[%c|]", " "))), max))
	if text == "" then return nil end
	return text
end
-- A player's name: cleaned, and "Name-MyRealm" without my realm (the game adds it in some places).
function War.CleanName(name)
	name = War.Clean(name, War.NAME)
	if name and name:find("-", 1, true) then
		local ok, short = pcall(ns.ShortName, name)
		short = ok and War.Clean(short, War.NAME) or nil
		if short then name = short end
	end
	return name
end
-- A class file ("ROGUE") fit for a record, or nil.
function War.ClassWord(c)
	c = ns.Plain(c)
	if type(c) == "string" and #c <= 16 and c:match("^[%u_]+$") then return c end
	return nil
end
function War.UnitIsPlayer(unit)
	local ok, yes = pcall(UnitIsPlayer, unit)
	return ok and ns.Plain(yes) == true
end
-- Another player's name as the guild would write it: "Name Surname" on Forever (the surname comes where the realm
-- would). nil when hidden or unknown.
function War.UnitName(unit)
	local ok, name, second = pcall(UnitName, unit)
	if not ok then return nil end
	name, second = ns.Plain(name), ns.Plain(second)
	if type(name) ~= "string" or name == "" or name == UNKNOWNOBJECT or name == UNKNOWN then return nil end
	if type(second) ~= "string" then second = nil end
	return War.CleanName(ns.JoinName(name, second))
end
-- Another player's guild (the addon never asked it of anyone but "player" before this list: so protected), or nil.
function War.UnitGuild(unit)
	local ok, guild = pcall(GetGuildInfo, unit)
	if not ok then return nil end
	return War.Clean(guild, War.NAME)
end
function War.UnitClass(unit)
	local ok, _, file = pcall(UnitClass, unit)
	return ok and War.ClassWord(file) or nil
end
-- Where I am, for a record or a sighting: the zone's name, else the map's, else "?".
function War.Zone()
	local ok, zone = pcall(GetRealZoneText)
	zone = ok and War.Clean(zone, War.ZONE) or nil
	if zone then return zone end
	local okMap, map = pcall(C_Map.GetBestMapForUnit, "player")
	map = okMap and ns.Plain(map) or nil
	local info = map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
	return War.Clean(info and info.name, War.ZONE) or "?"
end
