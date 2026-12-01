-- The question after a death to a player: "X killed you. Where do you add them?" My list, the guild's or No, with an
-- optional note; either list counts that death
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local War, L = ns.War, ns.L
local D = function() return StaticPopupDialogs.LEVELMATES_WAR_DEATH end
ns.Fire("LM_WAR_KILLED_BY", { n = "Asesino Nuevo", c = "MAGE", g = "Los Rojos" })
assert(STUB.lastPopup == "LEVELMATES_WAR_DEATH" and D().button1 == L.WAR_TO_MINE and D().button2 == L.WAR_NO and D().button3 == L.WAR_TO_GUILD and D().hasEditBox and D().whileDead, "asked, with a note box, while dead")
assert(STUB.lastDialog.data.n == "Asesino Nuevo", "the dialog knows whom")
STUB.lastDialog.EditBox:SetText("me pilló pescando")
D().OnAlt(STUB.lastDialog)
local m = War.Find("Asesino Nuevo")
assert(m and m.killer and m.killer.k == 1 and m.killer.nt == "me pilló pescando" and m.killer.c == "MAGE" and m.killer.g == "Los Rojos", "to the guild's list, one death")
ns.Fire("LM_WAR_KILLED_BY", { n = "Otro Asesino" })
D().OnAccept(STUB.lastDialog)
m = War.Find("Otro Asesino")
assert(m and m.personal and m.personal.k == 1 and not m.shared, "to my list, one death")
ns.Fire("LM_WAR_KILLED_BY", { n = "Otro Asesino" })
D().OnAccept(STUB.lastDialog)
assert(War.Find("Otro Asesino").personal.k == 2, "again: one more")
ns.Fire("LM_WAR_KILLED_BY", { n = "Nadie Importante" })
assert(not War.Find("Nadie Importante"), "No (or Esc): nothing")
