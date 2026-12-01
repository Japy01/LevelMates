-- Sightings: someone from the guild's lists I see goes to the guild (ws) at most once per enemy every 5 minutes, never
-- from inside an instance, never from my own list, not when a guildmate said it in the last 2 minutes; a guildmate's
-- is a chat line with a waypoint, once per enemy every 5 minutes, on screen only when asked
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local War, C, L = ns.War, ns.Comm, ns.L
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function last(kind) for i = #STUB.sent, 1, -1 do local k, f = C.Decode(STUB.sent[i].msg); if k == kind then return f end end end
local function count(kind, from) local n = 0; for i = (from or 0) + 1, #STUB.sent do if (C.Decode(STUB.sent[i].msg)) == kind then n = n + 1 end end; return n end
local function said(from, text) for i = from + 1, #STUB.printed do if STUB.printed[i]:find(text, 1, true) then return STUB.printed[i] end end end
-- no wait before a sighting here (tests/war_flood.test.lua has the wait): each goes as soon as the clock moves
ns.WarWatch.SEND_WAIT = 0
local function fire(...) STUB.Fire(...); STUB.Advance(0) end
local function ws(by, f) STUB.Receive("LVLM2", C.Encode("ws", f), "GUILD", by .. "-Testrealm") end
assert(C.Validate("ws", { n = "Malo Feo", z = "Mulgore", x = 425, y = 610, m = 1412, g = "Los Rojos" }) and C.Validate("ws", { n = "Malo Feo", z = "Mulgore" }), "ws format")
assert(not C.Validate("ws", { n = "Malo Feo" }) and not C.Validate("ws", { n = "Malo Feo", z = "Mulgore", x = 1001 }), "zone required, thousandths")
War.AddKiller("Malo Feo", { nt = "campea el cruce" })
STUB.Receive("LVLM2", C.Encode("wg", STUB.Rec{ id = ns.NameKey("Los Rojos"), n = "Los Rojos" }), "GUILD", "Luis-Testrealm")
War.AddPersonal("Pesado")
STUB.Advance(1)

-- seen by me: one sighting, my zone and position
STUB.pos = { 0.425, 0.61 }
STUB.units.nameplate1 = { name = "Malo", surname = "Feo", player = true }
local n = #STUB.sent
fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
local f = last("ws")
assert(count("ws", n) == 1 and f.n == "Malo Feo" and f.z == "Mulgore" and f.m == 1412 and f.x == 425 and f.y == 610 and f.g == nil, "the sighting")
n = #STUB.sent
STUB.units.target = STUB.units.nameplate1; fire("PLAYER_TARGET_CHANGED"); STUB.Advance(299); fire("PLAYER_TARGET_CHANGED")
assert(count("ws", n) == 0, "not again within 5 minutes")
STUB.Advance(2); fire("PLAYER_TARGET_CHANGED")
assert(count("ws", n) == 1, "again after 5 minutes")
-- a guild at war's member: with the guild; my own list, instances: never
n = #STUB.sent
STUB.units.nameplate2 = { name = "Rojo", surname = "Cualquiera", player = true, guild = "Los Rojos" }
fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
assert(count("ws", n) == 1 and last("ws").n == "Rojo Cualquiera" and last("ws").g == "Los Rojos", "a guild at war, with its guild")
n = #STUB.sent
STUB.units.nameplate3 = { name = "Pesado", player = true }
fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
assert(count("ws", n) == 0, "my own list never goes out")
STUB.Advance(301); STUB.inInstance = true
fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
STUB.inInstance = false
assert(count("ws", n) == 0, "never from inside an instance")
-- not sharing my position: the zone only
STUB.Advance(1); ns.db.settings.sharePos = false
fire("PLAYER_TARGET_CHANGED")
f = last("ws")
assert(count("ws", n) == 1 and f.z == "Mulgore" and f.m == nil and f.x == nil and f.y == nil, "the zone only")
ns.db.settings.sharePos = true

-- a guildmate's sighting: a chat line with the waypoint, once in 5 minutes; off the screen unless asked (my own notice
-- counts as shown: 5 minutes after it)
STUB.Advance(301)
local p, screen = #STUB.printed, #UIErrorsFrame.messages
ws("Mario", { n = "Malo Feo", z = "Bosque de Argénteos", m = 1421, x = 300, y = 400 })
local line = said(p, "Bosque de Argénteos")
assert(line and line:find(string.format(L.WAR_SIGHTED, "Malo Feo", string.format(L.WAR_WHO_KILLER, "Tester"), "Bosque de Argénteos", "Mario"), 1, true)
	and line:find("|Haddon:LevelMates:way:1421:30.0:40.0|h", 1, true), "the line with its link")
assert(#UIErrorsFrame.messages == screen and select(1, War.LastSeen("Malo Feo")) == time(), "off the screen by default; last seen")
p = #STUB.printed
ws("Ana", { n = "Malo Feo", z = "Bosque de Argénteos" })
assert(not said(p, "Bosque de Argénteos"), "once in 5 minutes")
-- heard it: mine does not go for 2 minutes (my own notice still comes)
STUB.Advance(301)
n = #STUB.sent
ws("Ana", { n = "Malo Feo", z = "Durotar" })
fire("PLAYER_TARGET_CHANGED")
assert(count("ws", n) == 0, "the guild heard it already")
STUB.Advance(121); fire("PLAYER_TARGET_CHANGED")
assert(count("ws", n) == 1, "after 2 minutes, mine goes")
-- strangers, names off the guild's lists, my own list: nothing; a guild at war's member, by their guild
STUB.Advance(301); p = #STUB.printed
ws("Nadie", { n = "Malo Feo", z = "Tirisfal" })
ws("Mario", { n = "Inocente", z = "Tirisfal" })
ws("Mario", { n = "Pesado", z = "Tirisfal" })
assert(not said(p, "Tirisfal"), "guildmates only, the guild's lists only")
ws("Mario", { n = "Otro Rojo", z = "Tirisfal", g = "Los Rojos" })
assert(said(p, string.format(L.WAR_WHO_GUILD, "Los Rojos")), "a guild at war's member")
-- on screen when asked; nothing with the chat line off
ns.db.settings.warSightScreen = true; STUB.Advance(301)
ws("Mario", { n = "Malo Feo", z = "Tirisfal" })
assert(UIErrorsFrame.messages[#UIErrorsFrame.messages]:find("Malo Feo", 1, true), "on screen when asked")
ns.db.settings.warSightScreen, ns.db.settings.warChat = false, false
STUB.Advance(301); p = #STUB.printed
ws("Mario", { n = "Malo Feo", z = "Elwynn" })
assert(not said(p, "Elwynn"), "chat line off")
ns.db.settings.warChat = true
