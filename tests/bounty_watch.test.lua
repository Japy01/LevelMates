-- A notice or a guildmate's sighting of an enemy with a bounty says the reward; the sighting message (ws) stays as it
-- was, the receiver looks the bounty up itself (spec 2026-12-01-levelmates-war-list-design, decision 4 and phase 2)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local War, C, L = ns.War, ns.Comm, ns.L
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function send(kind, f, by) STUB.Receive("LVLM2", C.Encode(kind, f), "GUILD", by .. "-Testrealm") end
local function last(text) for i = #STUB.printed, 1, -1 do if STUB.printed[i]:find(text, 1, true) then return STUB.printed[i] end end end
War.AddKiller("Malo Feo")
send("wg", STUB.Rec{ id = ns.NameKey("Los Rojos"), n = "Los Rojos" }, "Luis")
send("wb", STUB.Rec{ id = "b0000001", t = "p", n = "Malo Feo", go = 500, dk = 20, rp = "once" }, "Luis")
send("wb", STUB.Rec{ id = "b0000002", t = "g", n = "Los Rojos", go = 50, rp = "each", cap = 3 }, "Luis")
local reward = string.format(L.BTY_ROW, string.format(L.BTY_GOLD, 500) .. " + " .. string.format(L.BTY_DKP, 20))
-- my own notice
STUB.units.target = { name = "Malo", surname = "Feo", player = true }
STUB.Fire("PLAYER_TARGET_CHANGED")
local line = last("Malo Feo")
assert(line and line:find(reward, 1, true), "the notice says the reward: " .. tostring(line))
assert(UIErrorsFrame.messages[#UIErrorsFrame.messages]:find(reward, 1, true), "on screen too")
-- a member of the guild at war, not listed: the guild's bounty
STUB.units.mouseover = { name = "Otro", surname = "Rojo", player = true, guild = "Los Rojos" }
STUB.Fire("UPDATE_MOUSEOVER_UNIT")
line = last("Otro Rojo")
assert(line and line:find(string.format(L.BTY_ROW, string.format(L.BTY_GOLD, 50)), 1, true), "the guild's bounty: " .. tostring(line))
-- a guildmate's sighting (after 5 minutes: mine counted as shown): the same ws as before, the reward added here
STUB.Advance(301)
send("ws", { n = "Malo Feo", z = "Bosque" }, "Mario")
line = last("Bosque")
assert(line and line:find("Mario", 1, true) and line:find(reward, 1, true), "a sighting says the reward: " .. tostring(line))
assert(C.SCHEMA.ws.go == nil and C.SCHEMA.ws.b == nil, "nothing added to ws")
-- no bounty: the lines as they were
War.AddKiller("Sin Precio")
STUB.units.target = { name = "Sin", surname = "Precio", player = true }
STUB.Fire("PLAYER_TARGET_CHANGED")
line = last("Sin Precio")
assert(line and not line:find(string.format(L.BTY_ROW, ""), 1, true), "no bounty, no reward: " .. tostring(line))
