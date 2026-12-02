-- "forbidden SetRaidTarget()" with only Report.lua:82 (our own event handler) in the stack: the game called it, but
-- its code ran tainted by us. Our lines say nothing then; the game's lines say which of its paths made the call
-- (a unit menu, a nameplate, a key binding), which is what tells where the taint came from. They are file and line
-- only (no names: the report may be pasted in public).
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
debugstack = function() return "Interface/AddOns/LevelMates/Report.lua:82: in function <Interface/AddOns/LevelMates/Report.lua:75>\n"
	.. "[C]: in function `SetRaidTarget'\n"
	.. "Interface/AddOns/Blizzard_UnitPopupShared/UnitPopupSharedButtonMixins.lua:1520: in function `OnClick'\n"
	.. "Interface/AddOns/Blizzard_Menu/MenuTemplates.lua:88: in function <...>\n"
	.. "Interface/AddOns/Blizzard_Menu/Menu.lua:301: in function `Pick'\n"
	.. "Interface/AddOns/Blizzard_Menu/Menu.lua:12: in function <...>\n" end
STUB.Fire("ADDON_ACTION_FORBIDDEN", "LevelMates", "SetRaidTarget()")
local text = ns.Report.Text()
assert(text:find("forbidden SetRaidTarget()", 1, true), text)
assert(text:find("Blizzard_UnitPopupShared/UnitPopupSharedButtonMixins.lua:1520", 1, true), "the game's path:\n" .. text)
assert(text:find("Blizzard_Menu/MenuTemplates.lua:88", 1, true), "the game's path:\n" .. text)
assert(not text:find("Menu.lua:12", 1, true), "only the first three of the game's lines:\n" .. text)
