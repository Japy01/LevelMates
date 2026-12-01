STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local War, C = ns.War, ns.Comm
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function last(kind) for i = #STUB.sent, 1, -1 do local k, f = C.Decode(STUB.sent[i].msg); if k == kind then return f end end end
local function wk(by, enemy, k, extra)
	local rec = { id = War.KillerId(enemy, by), n = enemy, k = k, w = by, z = "Durotar" }
	for key, v in pairs(extra or {}) do rec[key] = v end
	STUB.Receive("LVLM2", C.Encode("wk", STUB.Rec(rec)), "GUILD", by .. "-Testrealm")
end
local function wg(by, name, note) STUB.Receive("LVLM2", C.Encode("wg", STUB.Rec{ id = ns.NameKey(name), n = name, nt = note }), "GUILD", by .. "-Testrealm") end
local function x(by, t, id, ahead) STUB.Receive("LVLM2", C.Encode("x", { t = t, id = id, v = GetServerTime() + ahead, e = GetServerTime() + 86400 }), "GUILD", by .. "-Testrealm") end

-- ids and the wire
assert(War.KillerId("Malo Feo", "Tester") == ns.NameKey("Malo Feo") .. "." .. ns.NameKey("Tester") and #War.KillerId("Malo Feo", "Tester") == 17, "enemy key . victim key")
assert(C.Validate("wk", STUB.Rec{ n = "Malo Feo", k = 2, w = "Tester", z = "Mulgore", nt = "nota" }), "wk format")
assert(not C.Validate("wk", STUB.Rec{ n = "Malo Feo", k = 0, w = "Tester", z = "Mulgore" }), "one death at least")
assert(C.Validate("wg", STUB.Rec{ n = "Los Rojos", nt = "nos atacan" }), "wg format")

-- my own record: anyone writes theirs
assert(War.AddKiller("Malo Feo", { c = "ROGUE", g = "Los Rojos", nt = "campea el cruce", kill = true }))
local f = last("wk")
assert(f and f.id == War.KillerId("Malo Feo", "Tester") and f.n == "Malo Feo" and f.k == 1 and f.w == "Tester" and f.z == "Mulgore"
	and f.c == "ROGUE" and f.g == "Los Rojos" and f.nt == "campea el cruce", "my record, sent")
assert(War.AddKiller("Malo Feo", { kill = true }) and last("wk").k == 2, "one more death")
assert(War.AddKiller("Malo Feo", {}) and last("wk").k == 2 and last("wk").nt == "campea el cruce", "by hand again: same count, the note kept")
assert(not War.AddKiller("Mario") and not War.AddKiller(ns.Me()) and not War.AddKiller("  "), "no guildmate, no me, no blank")

-- everyone's records, summed
wk("Mario", "Malo Feo", 3)
wk("Ana", "Otro Tipo", 1, { nt = "mago" })
local list = War.Killers()
assert(#list == 2 and list[1].n == "Malo Feo" and list[1].k == 5 and War.Victims(list[1]) == "Mario, Tester" and list[1].mine, "summed, most deaths first")
assert(list[2].n == "Otro Tipo" and list[2].nt == "mago" and not list[2].mine, "someone else's")
-- forged: another victim's id, or an id made from another name
STUB.Receive("LVLM2", C.Encode("wk", STUB.Rec{ id = War.KillerId("Malo Feo", "Ana"), n = "Malo Feo", k = 9, w = "Ana", z = "x" }), "GUILD", "Mario-Testrealm")
STUB.Receive("LVLM2", C.Encode("wk", STUB.Rec{ id = War.KillerId("Malo Feo", "Mario"), n = "Inocente", k = 9, w = "Mario", z = "x" }), "GUILD", "Mario-Testrealm")
assert(War.Killers()[1].k == 5 and not War.Find("Inocente"), "nobody writes another victim's record or renames one")

-- lookups
local m = War.Find("Malo Feo")
assert(m and m.kind == "wk" and m.shared and m.killer.k == 5 and m.n == "Malo Feo", "found")
assert(War.Find("malo feo") and War.Find("Malo") and War.Find("Malo").n == "Malo Feo", "any case; the name without its surname")
assert(not War.Find("Malo Bueno"), "another surname is another player")
issecretvalue = function(v) return v == "Secreto" end
assert(War.Find("Secreto") == nil and War.CleanName("Secreto") == nil, "a secret is no name")
issecretvalue = nil

-- guilds at war: officers only
wg("Mario", "Los Rojos", "no")
assert(#War.Guilds() == 0, "a member cannot declare war")
wg("Luis", "Los Rojos", "nos atacan")
assert(#War.Guilds() == 1 and War.Guilds()[1].n == "Los Rojos" and War.Guilds()[1].by == "Luis" and War.Guilds()[1].nt == "nos atacan", "an officer can")
local g = War.Find("Cualquiera", "los rojos")
assert(g and g.kind == "wg" and g.shared and g.guild.n == "Los Rojos" and g.n == "Cualquiera", "any member of a guild at war")
assert(War.Find("Malo Feo", "Los Rojos").kind == "wk", "a known killer stays a killer")
x("Mario", "wg", ns.NameKey("Los Rojos"), 50)
assert(#War.Guilds() == 1, "a member cannot end a war")
assert(not War.Declare("Los Azules"), "not an officer: refused at home too")
STUB.iAmOfficer = true
assert(War.Declare("Los Azules", "por si acaso") and last("wg").n == "Los Azules" and last("wg").id == ns.NameKey("Los Azules"), "an officer declares")
assert(not War.Declare(GetGuildInfo("player")), "never on my own guild")
assert(War.Retire("los azules") and not War.Find("X", "Los Azules"), "and ends it")
STUB.iAmOfficer = false

-- removing: the victim's own; an officer, anyone's
x("Ana", "wk", War.KillerId("Malo Feo", "Mario"), 60)
assert(War.Find("Malo Feo").killer.k == 5, "Ana cannot remove Mario's record")
x("Luis", "wk", War.KillerId("Malo Feo", "Mario"), 60)
assert(War.Find("Malo Feo").killer.k == 2, "an officer can")
assert(War.RemoveKiller("Otro Tipo") == 0, "not mine, not an officer: nothing")
assert(War.RemoveKiller("Malo Feo") == 1 and not War.Find("Malo Feo") and last("x").t == "wk", "mine")
wk("Mario", "Malo Feo", 1, { v = GetServerTime() + 120 })
assert(War.Find("Malo Feo").killer.k == 1 and War.Find("Malo Feo").killer.by[1].name == "Mario", "the victim adds it again after an officer removed it")
STUB.iAmOfficer = true
assert(War.RemoveKiller("Otro Tipo") == 1 and not War.Find("Otro Tipo"), "an officer removes anyone's")
STUB.iAmOfficer = false

-- my own list: kept for the account, never sent
local sent = #STUB.sent
assert(War.AddPersonal("Pesado", { nt = "me ganquea", kill = true }) and War.Find("Pesado").kind == "personal" and not War.Find("Pesado").shared, "my list")
assert(War.AddPersonal("pesado", { kill = true }) and War.Personal()[1].k == 2 and War.Personal()[1].n == "Pesado" and War.Personal()[1].nt == "me ganquea", "one more, one spelling")
assert(#STUB.sent == sent, "never sent")
assert(ns.db.warPersonal[ns.NameKey("Pesado")].n == "Pesado", "kept for the account")
assert(War.RemovePersonal("Pesado") and not War.Find("Pesado") and not War.RemovePersonal("Pesado"), "removed")
-- last seen, here only
War.Seen("Malo Feo", "Bosque")
local at, zone = War.LastSeen("Malo Feo")
assert(at == time() and zone == "Bosque" and War.LastSeen("Nadie") == nil, "where and when")

-- the lists are the guild's: built while the game still hides my guild (first login), they are built again once it
-- is known, with no record changing
War.AddKiller("Sigue Aqui")
local guildName = STUB.player.guild
STUB.player.guild = nil
War.dirty = true
assert(War.Find("Sigue Aqui") == nil, "guild unknown: an empty list")
STUB.player.guild = guildName
assert(War.Find("Sigue Aqui") and War.Find("Sigue Aqui").killer, "guild known: built again for it")
