-- Where SK is seen (spec 2026-12-08-levelmates-sk-info-design, SK 4): Guild > Loot has a "SK list" view (place, name,
-- last item won); with two lists a button picks which; officers move people up and down, to a place, add, remove and
-- reset the list (alphabetically, at random or as it stands), always after a confirmation; members only read it; the
-- list copies as text for Discord; an item's tooltip says "Your SK place: 7" while the mode is SK
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local K, B, LT, LR, S, L, R = ns.SuicideKings, ns.Board, ns.Loot, ns.LootRaid, ns.Sync, ns.L, ns.Roster
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
assert(LR.SetRules({ mode = "sk" }))
for _, n in ipairs({ "Ana", "Luis", "Mario", "Tester" }) do assert(K.Add(n)); STUB.Advance(1) end
assert(LT.Award(9101, "Ana", { sk = "main" })); STUB.Advance(1)
local function list() return table.concat(K.List(), ",") end
local function rows()
	local out = {}
	for _, r in ipairs(B.rows) do if r.button:IsShown() then out[#out + 1] = r end end
	return out
end

-- the view
B.Toggle(); B.ShowTab("loot")
local views = {}
for _, v in ipairs(B.LOOT_VIEWS) do views[v.value] = v.label end
assert(views.sk == L.BTN_LOOT_SK, "a view of its own")
B.lootViewButton.scripts.OnClick(B.lootViewButton); STUB.MenuEntry(L.BTN_LOOT_SK).cb()
assert(B.lootView == "sk", "picked from the menu")
local rs = rows()
assert(#rs == 4 and rs[1].name.text == "Luis" and rs[1].level.text == "#1" and rs[4].name.text == "Ana" and rs[4].level.text == "#4", "place and name: " .. tostring(rs[1].name.text))
assert(rs[4].zone.text:find("Mandoble", 1, true), "the last item Ana won: " .. tostring(rs[4].zone.text))
assert(B.headText[1].text == L.COL_NAME and B.headText[2].text == L.COL_SK_POS and B.headText[3].text == L.COL_SK_LAST, "the heads")
assert(B.lootViewButton:GetText() == string.format(L.BTN_VIEW_FMT, L.BTN_LOOT_SK), "the view's name on its button")
assert(B.lootSkButton:IsShown() and not B.lootSkListButton:IsShown(), "officers' actions; one list: no list switch")

-- up and down, after a confirmation
B.OpenLootMenu(rs[2].button.lootEntry)
STUB.MenuEntry(L.SK_MENU_UP).cb()
assert(list() == "Luis,Mario,Tester,Ana", "nothing before the confirmation")
STUB.PressPopup(1); STUB.Advance(1)
assert(list() == "Mario,Luis,Tester,Ana", "Mario up: " .. list())
B.OpenLootMenu(rows()[1].button.lootEntry)
STUB.MenuEntry(L.SK_MENU_DOWN).cb(); STUB.PressPopup(1); STUB.Advance(1)
assert(list() == "Luis,Mario,Tester,Ana", "Mario down: " .. list())
-- to a place
B.OpenLootMenu(rows()[4].button.lootEntry)
STUB.MenuEntry(L.SK_MENU_MOVE).cb()
STUB.lastDialog.EditBox:SetText("1"); STUB.PressPopup(1); STUB.Advance(1)
assert(list() == "Ana,Luis,Mario,Tester", "Ana to the top: " .. list())
-- remove, after a confirmation
B.OpenLootMenu(rows()[4].button.lootEntry)
STUB.MenuEntry(L.SK_MENU_REMOVE).cb(); STUB.PressPopup(2)
assert(list() == "Ana,Luis,Mario,Tester", "said no: still there")
B.OpenLootMenu(rows()[4].button.lootEntry)
STUB.MenuEntry(L.SK_MENU_REMOVE).cb(); STUB.PressPopup(1); STUB.Advance(1)
assert(list() == "Ana,Luis,Mario", "Tester out: " .. list())
-- add, by name
B.lootSkButton.scripts.OnClick(B.lootSkButton)
STUB.MenuEntry(L.SK_MENU_ADD).cb()
STUB.lastDialog.EditBox:SetText("Tester"); STUB.PressPopup(1); STUB.Advance(1)
assert(list() == "Ana,Luis,Mario,Tester", "Tester back at the bottom: " .. list())
-- reset alphabetically, after a confirmation
B.lootSkButton.scripts.OnClick(B.lootSkButton)
STUB.MenuEntry(L.SK_MENU_RESET_alpha).cb()
assert(list() == "Ana,Luis,Mario,Tester", "not yet")
assert(STUB.lastPopup == "LEVELMATES_CONFIRM", "asked first")
B.lootSkButton.scripts.OnClick(B.lootSkButton)
STUB.MenuEntry(L.SK_MENU_RESET_random).cb(); STUB.PressPopup(1); STUB.Advance(1)
assert(#K.List() == 4, "a seeded random order: " .. list())
B.lootSkButton.scripts.OnClick(B.lootSkButton)
STUB.MenuEntry(L.SK_MENU_RESET_alpha).cb(); STUB.PressPopup(1); STUB.Advance(1)
assert(list() == "Ana,Luis,Mario,Tester", "alphabetical: " .. list())
assert(STUB.MenuEntry(L.SK_MENU_RESET_current), "and as it stands")

-- two lists: a switch for everyone
assert(K.SetRules({ lists = "two" })); B.Refresh()
assert(B.lootSkListButton:IsShown() and B.lootSkListButton:GetText():find(L.SK_LIST_main, 1, true), "the list switch")
assert(K.Won("Ana", 9101, "aOs1", "os")); STUB.Advance(1); B.Refresh()
B.lootSkListButton.scripts.OnClick(B.lootSkListButton)
assert(B.SkList() == "os" and rows()[#rows()].name.text == "Ana", "the off-spec list, Ana last there")
assert(B.subtitle.text:find(L.SK_LIST_os, 1, true), "the subtitle names the list: " .. tostring(B.subtitle.text))

-- the copy for Discord, of the list shown
B.lootCopyButton.scripts.OnClick(B.lootCopyButton)
local copy = ns.DiscordCopy.box:GetText()
assert(copy == K.ListText("os") and copy:find(string.format(L.SK_COPY_LINE, 1, K.List("os")[1]), 1, true) and not copy:find("|", 1, true), "the text: " .. copy)
B.lootSkListButton.scripts.OnClick(B.lootSkListButton)
assert(B.SkList() == "main", "back to the main list")

-- the tooltip, only in SK
local function tip(item) GameTooltip.lines = {}; STUB.TooltipPost(Enum.TooltipDataType.Item, GameTooltip, { id = item }); return table.concat(GameTooltip.lines, "\n") end
assert(tip(9101):find(string.format(L.SK_TOOLTIP, string.format(L.SK_BOTH, tostring(K.Position("Tester", "main")), tostring(K.Position("Tester", "os")))), 1, true), "my places: " .. tip(9101))
assert(K.SetRules({ lists = "one" }))
assert(tip(9101):find(string.format(L.SK_TOOLTIP, "4"), 1, true), "one list: my place: " .. tip(9101))
assert(LR.SetRules({ mode = "council" }))
assert(not tip(9101):find(string.format(L.SK_TOOLTIP, "4"), 1, true), "not in another mode")
assert(LR.SetRules({ mode = "sk" }))

-- an item the client does not know yet: its name or "#id", never a raw "item:123" (review, item 9)
assert(K.Won("Luis", 9999, "aUnknown", "main")); STUB.Advance(1); B.Refresh()
local luis
for _, r in ipairs(rows()) do if r.name.text == "Luis" then luis = r end end
assert(luis and luis.zone.text == "#9999", "an unknown item: " .. tostring(luis and luis.zone.text))

-- members read, nothing more
STUB.iAmOfficer = false; STUB.guildRoles = { Ana = 2 }; R.InvalidateGuildRoster()
B.Refresh()
assert(not B.lootSkButton:IsShown() and #rows() == #K.List(), "members: the list, no actions")
B.OpenLootMenu(rows()[1].button.lootEntry)
assert(STUB.MenuEntry(L.SK_MENU_UP) == nil and STUB.MenuEntry(L.SK_MENU_REMOVE) == nil, "no moves for members")
print("ok")
