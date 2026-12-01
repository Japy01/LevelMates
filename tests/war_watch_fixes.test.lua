-- The war notices' finer points: my own notice counts as the guild's line (no echo right after); at most 3 victims
-- named, "+N" for the rest; a guild at war's member goes out with the nameplate's name, never my list's spelling; a
-- plate that goes renews "last seen"; where an enemy was seen is kept on a fresh notice or a new zone, under the list's
-- name, and pruned (90 days, 500 at most)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local War, WW, C, L = ns.War, ns.WarWatch, ns.Comm, ns.L
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
WW.SEND_WAIT = 0   -- tests/war_flood.test.lua has the wait
local function said(from, text) for i = from + 1, #STUB.printed do if STUB.printed[i]:find(text, 1, true) then return STUB.printed[i] end end end
local function last(kind) for i = #STUB.sent, 1, -1 do local k, f = C.Decode(STUB.sent[i].msg); if k == kind then return f end end end
local function ws(by, f) STUB.Receive("LVLM2", C.Encode("ws", f), "GUILD", by .. "-Testrealm") end
local function wk(by, enemy, k) STUB.Receive("LVLM2", C.Encode("wk", STUB.Rec{ id = War.KillerId(enemy, by), n = enemy, k = k, w = by, z = "Durotar" }), "GUILD", by .. "-Testrealm") end
War.AddKiller("Malo Feo")
STUB.Receive("LVLM2", C.Encode("wg", STUB.Rec{ id = ns.NameKey("Los Rojos"), n = "Los Rojos" }), "GUILD", "Luis-Testrealm")
STUB.Advance(1)

-- my own notice, then a guildmate's sighting of the same enemy: no second line
STUB.units.nameplate1 = { name = "Malo", surname = "Feo", player = true }
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
local p = #STUB.printed
ws("Mario", { n = "Malo Feo", z = "Bosque" })
assert(not said(p, "Bosque"), "my own notice counts: no guild line right after")

-- at most 3 victims named
wk("Ana", "Muchos Muertos", 5); wk("Luis", "Muchos Muertos", 4); wk("Mario", "Muchos Muertos", 3)
War.AddKiller("Muchos Muertos")
local m = War.Find("Muchos Muertos")
local text = WW.Describe(m)
assert(text == string.format(L.WAR_ALERT_KILLER, "Muchos Muertos", 13, "Ana, Luis, Mario +1"), "3 names and +1: " .. text)
assert(WW.Who(m) == string.format(L.WAR_WHO_KILLER, "Ana, Luis, Mario +1"), "the sighting line too: " .. WW.Who(m))
assert(War.Victims(m.killer) == "Ana, Luis, Mario, Tester", "the list's own text keeps them all")

-- a guild at war's member I keep as "Rojo" on my list: the sighting says the nameplate's name
War.AddPersonal("Rojo")
STUB.units.nameplate2 = { name = "Rojo", surname = "Cualquiera", player = true, guild = "Los Rojos" }
local n = #STUB.sent
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate2"); STUB.Advance(0)
local f = last("ws")
assert(#STUB.sent > n and f.n == "Rojo Cualquiera" and f.g == "Los Rojos", "the nameplate's name: " .. tostring(f and f.n))

-- a plate that goes renews "last seen": back 200 s later is not a new notice
War.AddKiller("Renueva Ya")
STUB.units.nameplate3 = { name = "Renueva", surname = "Ya", player = true }
local sounds = #STUB.sounds
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
assert(#STUB.sounds == sounds + 1, "the notice")
STUB.Advance(200); STUB.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate3")
STUB.Advance(200); STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
assert(#STUB.sounds == sounds + 1, "seen until 200 s ago: no new notice")
STUB.Advance(301); STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
assert(#STUB.sounds == sounds + 2, "unseen 5 minutes: again")

-- where seen: on a fresh notice or a new zone only
local at0 = War.LastSeen("Renueva Ya")
STUB.Advance(100); STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
assert(War.LastSeen("Renueva Ya") == at0, "the same zone, no new notice: kept as it was")
STUB.player.zone = "Durotar"
STUB.Advance(10); STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
local at1, zone1 = War.LastSeen("Renueva Ya")
assert(at1 == at0 + 110 and zone1 == "Durotar", "a new zone: kept")
STUB.player.zone = "Mulgore"
-- under the list's name, whatever the spelling it came with
ws("Mario", { n = "renueva ya", z = "Tirisfal" })
assert(select(2, War.LastSeen("Renueva Ya")) == "Tirisfal", "a guildmate's sighting under the list's spelling")

-- pruned: older than 90 days, and 500 at most (the oldest go)
ns.db.warSeen = {}
local now = time()
for i = 1, 510 do ns.db.warSeen["k" .. i] = { at = now - i, z = "X" } end
ns.db.warSeen.old = { at = now - 91 * 86400, z = "X" }
War.PruneSeen()
local left = 0
for _ in pairs(ns.db.warSeen) do left = left + 1 end
assert(left == 500 and not ns.db.warSeen.old and ns.db.warSeen.k1 and not ns.db.warSeen.k510, "500 newest kept: " .. left)
