-- Forged relays and tombstones: a member cannot pass someone else's war record off as relayed (a catch-up whisper
-- with another owner) nor end a war or remove another victim's record with a tombstone naming someone else; an
-- officer still relays and removes, and a member still relays their own
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local War, C = ns.War, ns.Comm
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function send(kind, f, channel, by) STUB.Receive("LVLM2", C.Encode(kind, f), channel, by .. "-Testrealm") end
local function x(by, channel, t, id, owner) send("x", { t = t, id = id, o = owner, v = GetServerTime() + 100 + STUB.recSeq, e = GetServerTime() + 86400 }, channel, by) end

-- wg: a member whispers a war "relayed" from an officer: refused
send("wg", STUB.Rec{ id = ns.NameKey("Los Falsos"), n = "Los Falsos", o = "Luis" }, "WHISPER", "Mario")
assert(#War.Guilds() == 0, "a member cannot relay a war in an officer's name")
-- an officer's war, live; a member's tombstone in the officer's name does not end it
send("wg", STUB.Rec{ id = ns.NameKey("Los Rojos"), n = "Los Rojos" }, "GUILD", "Luis")
assert(#War.Guilds() == 1, "the officer's war")
x("Mario", "GUILD", "wg", ns.NameKey("Los Rojos"), "Luis")
assert(#War.Guilds() == 1, "a member cannot end a war in an officer's name")
x("Mario", "WHISPER", "wg", ns.NameKey("Los Rojos"), "Luis")
assert(#War.Guilds() == 1, "nor by whisper")

-- wk: a member whispers another victim's record: refused
send("wk", STUB.Rec{ id = War.KillerId("Malo Feo", "Ana"), n = "Malo Feo", k = 9, w = "Ana", z = "Durotar", o = "Ana" }, "WHISPER", "Mario")
assert(not War.Find("Malo Feo"), "a member cannot relay another victim's record")
-- Ana's own record, live; a member's tombstone in her name does not remove it
send("wk", STUB.Rec{ id = War.KillerId("Malo Feo", "Ana"), n = "Malo Feo", k = 2, w = "Ana", z = "Durotar" }, "GUILD", "Ana")
assert(War.Find("Malo Feo") and War.Find("Malo Feo").killer.k == 2, "Ana's record")
x("Mario", "GUILD", "wk", War.KillerId("Malo Feo", "Ana"), "Ana")
assert(War.Find("Malo Feo") and War.Find("Malo Feo").killer.k == 2, "a member cannot remove another victim's record in her name")

-- a member relays their own record (owner = sender) by whisper
send("wk", STUB.Rec{ id = War.KillerId("Otro Tipo", "Mario"), n = "Otro Tipo", k = 1, w = "Mario", z = "Durotar", o = "Mario" }, "WHISPER", "Mario")
assert(War.Find("Otro Tipo"), "my own record, relayed by me")
-- an officer relays a member's record and an officer's war, and removes them
send("wk", STUB.Rec{ id = War.KillerId("Tercero", "Ana"), n = "Tercero", k = 1, w = "Ana", z = "Durotar", o = "Ana" }, "WHISPER", "Luis")
assert(War.Find("Tercero") and War.Find("Tercero").killer.by[1].name == "Ana", "an officer relays a member's record")
x("Luis", "WHISPER", "wk", War.KillerId("Tercero", "Ana"), "Ana")
assert(not War.Find("Tercero"), "an officer relays its removal")
x("Luis", "GUILD", "wg", ns.NameKey("Los Rojos"), "Luis")
assert(#War.Guilds() == 0, "an officer ends a war")

-- a war's catch-up is answered by officers only
local spec = ns.Sync.Spec("wg")
assert(spec.canAnswer and not spec.canAnswer("Ana"), "a member does not answer the guilds at war")
STUB.iAmOfficer = true
assert(spec.canAnswer("Ana"), "an officer does")
STUB.iAmOfficer = false
