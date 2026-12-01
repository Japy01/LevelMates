-- Guild > War, by hand: a row's tooltip and menu (add to my list or the guild's, remove what is mine, officers remove
-- anyone's and end wars), "Add killer" (my target written in) and "Declare war" (officers)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local B, War, WV, C, L = ns.Board, ns.War, ns.WarView, ns.Comm, ns.L
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function row(name) for _, r in ipairs(B.rows) do if r.button:IsShown() and r.button.warEntry and r.name.text == name then return r end end end
local function click(name) local r = row(name); r.button.scripts.OnClick(r.button, "LeftButton") end
War.AddKiller("Malo Feo", { c = "ROGUE", g = "Los Rojos", nt = "campea el cruce", kill = true })
STUB.Receive("LVLM2", C.Encode("wk", STUB.Rec{ id = War.KillerId("Malo Feo", "Mario"), n = "Malo Feo", k = 2, w = "Mario", z = "Durotar" }), "GUILD", "Mario-Testrealm")
STUB.Receive("LVLM2", C.Encode("wk", STUB.Rec{ id = War.KillerId("Solo De Mario", "Mario"), n = "Solo De Mario", k = 1, w = "Mario", z = "Durotar" }), "GUILD", "Mario-Testrealm")
B.ShowTab("war")

-- the tooltip: each victim, the guild, the note
local r = row("Malo Feo")
r.button.scripts.OnEnter(r.button)
local tip = table.concat(GameTooltip.lines, "\n")
assert(tip:find("Mario: 2", 1, true) and tip:find("Tester: 1", 1, true) and tip:find("<Los Rojos>", 1, true) and tip:find("campea el cruce", 1, true), "the tooltip: " .. tip)
-- the menu: to my list; remove only what is mine, unless an officer
click("Malo Feo")
assert(STUB.lastMenu.title == "Malo Feo" and STUB.MenuEntry(L.WAR_MENU_TO_MINE) and STUB.MenuEntry(L.WAR_MENU_REMOVE), "mine: add to my list, remove")
STUB.MenuEntry(L.WAR_MENU_TO_MINE).cb()
assert(War.Find("Malo Feo").personal and War.Find("Malo Feo").personal.g == "Los Rojos", "copied to my list")
click("Solo De Mario")
assert(STUB.MenuEntry(L.WAR_MENU_TO_MINE) and not STUB.MenuEntry(L.WAR_MENU_REMOVE), "someone else's: no remove")
STUB.iAmOfficer = true
click("Solo De Mario")
assert(not STUB.MenuEntry(L.WAR_MENU_REMOVE) and STUB.MenuEntry(L.WAR_MENU_REMOVE_ALL), "an officer's Remove says it takes every victim's record")
STUB.MenuEntry(L.WAR_MENU_REMOVE_ALL).cb()
STUB.iAmOfficer = false
STUB.Advance(1)
assert(not War.Find("Solo De Mario") and not row("Solo De Mario"), "an officer removes anyone's")
click("Malo Feo")
STUB.MenuEntry(L.WAR_MENU_REMOVE).cb()
STUB.Advance(1)
assert(War.Find("Malo Feo").killer.k == 2 and not War.Find("Malo Feo").killer.mine, "mine removed, Mario's stays")

-- my list's menu: to the guild's list (with my deaths), remove
WV.mineButton.scripts.OnClick(WV.mineButton)
War.AddPersonal("Pesado", { nt = "me ganquea", kill = true }); War.AddPersonal("Pesado", { kill = true })
STUB.Advance(1)
click("Pesado")
STUB.MenuEntry(L.WAR_MENU_TO_GUILD).cb()
local m = War.Find("Pesado")
assert(m.killer and m.killer.k == 2 and m.killer.nt == "me ganquea", "to the guild's list with my deaths and note")
click("Pesado")
STUB.MenuEntry(L.WAR_MENU_REMOVE_MINE).cb()
assert(not War.Find("Pesado").personal and War.Find("Pesado").killer, "off my list, still on the guild's")
WV.mineButton.scripts.OnClick(WV.mineButton)

-- "Add killer": my target written in, to the guild's list (third button) or mine (first)
STUB.units.target = { name = "Otro", surname = "Tipo", player = true, classFile = "MAGE", guild = "Los Azules" }
WV.addButton.scripts.OnClick(WV.addButton)
assert(STUB.lastPopup == "LEVELMATES_WAR_ADD" and STUB.lastDialog.EditBox:GetText() == "Otro Tipo", "my target written in")
STUB.lastDialog.EditBox:SetText("Otro Tipo, mago de hielo")
StaticPopupDialogs.LEVELMATES_WAR_ADD.OnAlt(STUB.lastDialog)
m = War.Find("Otro Tipo")
assert(m.killer and m.killer.nt == "mago de hielo" and m.killer.c == "MAGE" and m.killer.g == "Los Azules", "to the guild's list, with class and guild")
StaticPopupDialogs.LEVELMATES_WAR_ADD.OnAccept(STUB.lastDialog)
assert(War.Find("Otro Tipo").personal, "and to mine")
STUB.units.target = nil
WV.addButton.scripts.OnClick(WV.addButton)
assert(STUB.lastDialog.EditBox:GetText() == nil, "no target, nothing written in")
STUB.lastDialog.EditBox:SetText("Mario, broma")
StaticPopupDialogs.LEVELMATES_WAR_ADD.OnAccept(STUB.lastDialog)
assert(not War.Find("Mario"), "a guildmate is refused")

-- Enter in the box adds to my list and closes; Esc closes; a name or a note too long is cut and said
WV.addButton.scripts.OnClick(WV.addButton)
STUB.lastDialog.EditBox:SetText("Con Enter, nota")
StaticPopupDialogs.LEVELMATES_WAR_ADD.EditBoxOnEnterPressed(STUB.lastDialog.EditBox)
assert(War.Find("Con Enter") and War.Find("Con Enter").personal and not STUB.lastDialog:IsShown(), "Enter: to my list, closed")
WV.addButton.scripts.OnClick(WV.addButton)
StaticPopupDialogs.LEVELMATES_WAR_ADD.EditBoxOnEscapePressed(STUB.lastDialog.EditBox)
assert(not STUB.lastDialog:IsShown(), "Esc closes")
WV.addButton.scripts.OnClick(WV.addButton)
STUB.lastDialog.EditBox:SetText("Nombre Largo" .. string.rep("o", 60) .. ", corta")
local printed = #STUB.printed
B.frame:Hide()
StaticPopupDialogs.LEVELMATES_WAR_ADD.OnAccept(STUB.lastDialog)
local cutSaid = false
for i = printed + 1, #STUB.printed do if STUB.printed[i]:find(L.WAR_CUT, 1, true) then cutSaid = true end end
assert(cutSaid, "too long: said it was cut")
B.ShowTab("war")
-- an unknown class word: the skull
STUB.Receive("LVLM2", C.Encode("wk", STUB.Rec{ id = War.KillerId("Clase Rara", "Mario"), n = "Clase Rara", c = "WIZARD", k = 1, w = "Mario", z = "Durotar" }), "GUILD", "Mario-Testrealm")
STUB.Advance(1)
r = row("Clase Rara")
assert(r and r.icon.texture == WV.SKULL_ICON and r.icon:IsShown(), "an unknown class: the skull")

-- "Declare war" and the guild's menu: officers only
WV.view = "guilds"; B.Refresh()
WV.AskDeclare()
assert(STUB.lastPopup ~= "LEVELMATES_WAR_DECLARE", "a member cannot")
STUB.iAmOfficer = true; B.Refresh()
WV.addButton.scripts.OnClick(WV.addButton)
assert(STUB.lastPopup == "LEVELMATES_WAR_DECLARE", "an officer gets the box")
STUB.lastDialog.EditBox:SetText("Los Rojos, nos atacan en el cruce")
StaticPopupDialogs.LEVELMATES_WAR_DECLARE.OnAccept(STUB.lastDialog)
STUB.Advance(1)
r = row("Los Rojos")
assert(r and r.zone.text == "nos atacan en el cruce" and r.group.text == "Tester", "declared")
STUB.iAmOfficer = false
STUB.lastMenu = nil
click("Los Rojos")
assert(STUB.lastMenu == nil, "a member's click on a guild at war: no menu")
STUB.iAmOfficer = true
click("Los Rojos")
STUB.MenuEntry(L.WAR_MENU_RETIRE).cb()
assert(#War.Guilds() == 0, "an officer ends it")
STUB.iAmOfficer = false
