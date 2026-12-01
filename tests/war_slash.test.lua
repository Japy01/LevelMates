-- /lm guerra (and /lm war): the tab; apuntar [hermandad] [name][, note] with my target, a name or my last killer;
-- quitar <name>; anything else, the usage line
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local B, War, L = ns.Board, ns.War, ns.L
local function said(from, text) for i = from + 1, #STUB.printed do if STUB.printed[i]:find(text, 1, true) then return STUB.printed[i] end end end
local lm = SlashCmdList.LEVELMATES
lm("guerra")
assert(B.frame:IsShown() and B.tab == "war", "the tab")
B.frame:Hide()   -- what a command says goes to chat while the book is closed
lm("war")
assert(B.frame:IsShown() and B.tab == "war", "in English too")
B.frame:Hide()
-- my target, to my list
STUB.units.target = { name = "Objetivo", surname = "Malo", player = true, classFile = "HUNTER", guild = "Los Rojos" }
local p = #STUB.printed
lm("guerra apuntar")
local m = War.Find("Objetivo Malo")
assert(m and m.personal and m.personal.c == "HUNTER" and m.personal.g == "Los Rojos" and not m.shared, "my target, to my list")
assert(said(p, string.format(L.WAR_ADDED_MINE, "Objetivo Malo")), "said")
-- a name and a note, to the guild's list; an empty name: my target
lm("guerra apuntar hermandad Tercero, ladrón de menas")
assert(War.Find("Tercero").killer and War.Find("Tercero").killer.nt == "ladrón de menas", "a name and a note to the guild's")
lm("war add guild , campea")
assert(War.Find("Objetivo Malo").killer and War.Find("Objetivo Malo").killer.nt == "campea" and War.Find("Objetivo Malo").killer.c == "HUNTER", "no name: my target, to the guild's")
-- no target: my last killer; nothing at all: the usage line
STUB.units.target = nil
ns.WarDeath.last = { n = "Ultimo Asesino" }
lm("guerra apuntar")
assert(War.Find("Ultimo Asesino") and War.Find("Ultimo Asesino").personal, "my last killer")
ns.WarDeath.last = nil
p = #STUB.printed
lm("guerra apuntar")
assert(said(p, L.WAR_CMD_USAGE), "nothing to add: the usage")
-- quitar
p = #STUB.printed
lm("guerra quitar Tercero")
assert(not War.Find("Tercero") and said(p, string.format(L.WAR_REMOVED, "Tercero", 1)), "removed")
lm("guerra quitar objetivo malo")
assert(not War.Find("Objetivo Malo"), "from both lists, any case")
p = #STUB.printed
lm("guerra quitar Nadie")
assert(said(p, string.format(L.WAR_NOT_FOUND, "Nadie")), "not on the lists")
p = #STUB.printed
lm("guerra bailar")
assert(said(p, L.WAR_CMD_USAGE), "anything else: the usage")
-- quitar by first name: only when it names one player; with several, they are listed and nothing goes
War.AddPersonal("Juan Perez"); War.AddPersonal("Juan Garcia")
assert(War.Find("Juan") == nil, "a first name shared by two on a list: nobody")
War.AddKiller("Juan Garcia")
p = #STUB.printed
lm("guerra quitar juan")
local which = said(p, "Juan Perez")
assert(which and which:find("Juan Garcia", 1, true) and War.Find("Juan Perez") and War.Find("Juan Garcia"), "both listed, nothing removed")
p = #STUB.printed
lm("guerra quitar JUAN PEREZ")
assert(not War.Find("Juan Perez") and War.Find("Juan Garcia") and said(p, string.format(L.WAR_REMOVED, "Juan Perez", 1)), "the full name, any case: that one")
p = #STUB.printed
lm("guerra quitar juan")
assert(not War.Find("Juan Garcia") and said(p, string.format(L.WAR_REMOVED, "Juan Garcia", 2)), "the only Juan left: by first name, said with the list's spelling")
