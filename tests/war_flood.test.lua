-- Sightings never flood the guild channel: each waits 0-3 s and is dropped when a guildmate tells it meanwhile; at
-- most 5 of mine every 30 s; members of a guild at war (not listed themselves) go once per guild and zone every 5
-- minutes
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local War, C = ns.War, ns.Comm
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function count(kind, from) local n = 0; for i = (from or 0) + 1, #STUB.sent do if (C.Decode(STUB.sent[i].msg)) == kind then n = n + 1 end end; return n end
local function ws(by, f) STUB.Receive("LVLM2", C.Encode("ws", f), "GUILD", by .. "-Testrealm") end
for i = 1, 25 do
	STUB.Receive("LVLM2", C.Encode("wk", STUB.Rec{ id = War.KillerId("Enemigo N" .. i, "Mario"), n = "Enemigo N" .. i, k = 1, w = "Mario", z = "Durotar" }), "GUILD", "Mario-Testrealm")
end
STUB.Receive("LVLM2", C.Encode("wg", STUB.Rec{ id = ns.NameKey("Los Rojos"), n = "Los Rojos" }), "GUILD", "Luis-Testrealm")
STUB.Advance(5)

-- a guildmate's sighting during my wait: mine does not go
STUB.units.nameplate1 = { name = "Enemigo", surname = "N1", player = true }
local n = #STUB.sent
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
assert(count("ws", n) == 0, "not at once: a wait first")
ws("Ana", { n = "Enemigo N1", z = "Mulgore" })
STUB.Advance(4)
assert(count("ws", n) == 0, "a guildmate told it during my wait: mine is dropped")
-- with nobody telling it, mine goes within 3 s
STUB.units.nameplate2 = { name = "Enemigo", surname = "N2", player = true }
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
STUB.Advance(3.1)
assert(count("ws", n) == 1, "mine goes after the wait")
STUB.Advance(60)

-- 25 listed enemies at once: at most 5 sightings in 30 s
n = #STUB.sent
for i = 3, 25 do STUB.units["nameplate" .. i] = { name = "Enemigo", surname = "N" .. i, player = true }; STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. i) end
STUB.Advance(30)
assert(count("ws", n) <= 5 and count("ws", n) >= 1, "at most 5 every 30 s: " .. count("ws", n))
STUB.Advance(60)

-- 10 members of a guild at war in one zone: one sighting
n = #STUB.sent
for i = 1, 10 do STUB.units["nameplate" .. (40 + i)] = { name = "Rojo", surname = "R" .. i, player = true, guild = "Los Rojos" }; STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. (40 + i)) end
STUB.Advance(30)
assert(count("ws", n) == 1, "one per guild and zone: " .. count("ws", n))
-- another zone: one more; the same zone again within 5 minutes: none
STUB.player.zone = "Durotar"
STUB.units.nameplate51 = { name = "Rojo", surname = "R11", player = true, guild = "Los Rojos" }
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate51")
STUB.Advance(4)
assert(count("ws", n) == 2, "another zone")
STUB.player.zone = "Mulgore"
STUB.units.nameplate52 = { name = "Rojo", surname = "R12", player = true, guild = "Los Rojos" }
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate52")
STUB.Advance(4)
assert(count("ws", n) == 2, "the same zone within 5 minutes: none")
-- a guildmate's sighting of the guild in my zone counts too
STUB.Advance(301)
ws("Ana", { n = "Rojo Otro", z = "Mulgore", g = "Los Rojos" })
STUB.units.nameplate53 = { name = "Rojo", surname = "R13", player = true, guild = "Los Rojos" }
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate53")
STUB.Advance(4)
assert(count("ws", n) == 2, "the guild heard of that guild here already")
