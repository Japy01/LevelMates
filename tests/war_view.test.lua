-- Guild > War: a sub-section before Recruit (the eleven still fit in the book), its own columns and empty texts, the
-- guild's killers summed with their victims, "My list", the guilds at war, the buttons each view shows, pages
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local B, War, WV, C, L = ns.Board, ns.War, ns.WarView, ns.Comm, ns.L
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function rows() local out = {}; for _, r in ipairs(B.rows) do if r.button:IsShown() and r.button.warEntry then out[#out + 1] = r end end; return out end
local function wk(by, enemy, k) STUB.Receive("LVLM2", C.Encode("wk", STUB.Rec{ id = War.KillerId(enemy, by), n = enemy, k = k, w = by, z = "Durotar" }), "GUILD", by .. "-Testrealm") end

B.Toggle()
local at
for i, key in ipairs(B.GUILD_KEYS) do if key == "war" then at = i end end
assert(at and B.GUILD_KEYS[at + 1] == "recruit" and B.subs.war and B.subs.war.text == L.TAB_WAR, "Guild > War, before Recruit")
local width = 2 * B.MARGIN
for i, key in ipairs(B.GUILD_KEYS) do width = width + B.subs[key]:GetWidth() + (i > 1 and 4 or 0) end
assert(width <= B.frame:GetWidth(), "the eleven sub-sections fit: " .. width)
B.ShowTab("war")
assert(B.tab == "war" and ns.char.guildSub == "war" and B.heading.text == L.HEAD_WAR and B.frame.empty.text == L.WAR_KILLERS_EMPTY, "empty at first")
assert(B.headText[2].text == L.WAR_COL_KILLS and B.headText[4].text == L.WAR_COL_SEEN_WHERE, "its own columns")
assert(WV.viewButton:IsShown() and WV.mineButton:IsShown() and WV.addButton:IsShown() and WV.addButton.text == L.WAR_ADD, "view, My list, Add killer")

-- the guild's killers: summed, with their victims and the note; where and when last seen
War.AddKiller("Malo Feo", { c = "ROGUE", g = "Los Rojos", nt = "campea el cruce", kill = true })
wk("Mario", "Malo Feo", 2)
War.Seen("Malo Feo", "Bosque")
STUB.Advance(1)
local r = rows()
assert(#r == 1 and r[1].name.text == "Malo Feo" and r[1].level.text == "3" and r[1].button.warEntry.kind == "killer", "the killer's row")
assert(r[1].zone.text:find("<Los Rojos>", 1, true) and r[1].zone.text:find(string.format(L.WAR_BY, "Mario, Tester"), 1, true) and r[1].zone.text:find("campea el cruce", 1, true), "guild, victims, note: " .. r[1].zone.text)
assert(r[1].group.text == "Bosque" and r[1].xph.text == L.J_DUR_LT, "where and when last seen")
-- the search
B.search = "nadie"; B.Refresh()
assert(#rows() == 0 and B.frame.empty.text == L.EMPTY_FILTERED, "a search that finds nothing")
B.search = "rojos"; B.Refresh()
assert(#rows() == 1, "a search by guild")
B.search = ""; B.Refresh()

-- My list
WV.mineButton.scripts.OnClick(WV.mineButton)
assert(WV.mine and B.frame.empty.text == L.WAR_MINE_EMPTY and WV.mineButton.text == L.WAR_GUILD_LIST and B.headText[4].text == "", "my list, empty")
War.AddPersonal("Pesado", { nt = "me ganquea" })
STUB.Advance(1)
r = rows()
assert(#r == 1 and r[1].name.text == "Pesado" and r[1].level.text == "1" and r[1].zone.text == "me ganquea" and r[1].button.warEntry.kind == "personal", "my list's row")
WV.mineButton.scripts.OnClick(WV.mineButton)
assert(not WV.mine and #rows() == 1 and rows()[1].name.text == "Malo Feo", "back to the guild's")

-- guilds at war: a member sees them, no Declare; an officer declares
WV.viewButton.scripts.OnClick(WV.viewButton)
STUB.MenuEntry(L.WAR_VIEW_GUILDS).cb()
assert(WV.view == "guilds" and B.frame.empty.text == L.WAR_GUILDS_EMPTY and B.headText[1].text == L.WAR_COL_GUILD, "the guilds view")
assert(not WV.mineButton:IsShown() and not WV.addButton:IsShown() and WV.viewButton.text == string.format(L.BTN_VIEW_FMT, L.WAR_VIEW_GUILDS), "a member: no Declare, no My list")
STUB.Receive("LVLM2", C.Encode("wg", STUB.Rec{ id = ns.NameKey("Los Rojos"), n = "Los Rojos", nt = "nos atacan" }), "GUILD", "Luis-Testrealm")
STUB.Advance(1)
r = rows()
assert(#r == 1 and r[1].name.text == "Los Rojos" and r[1].zone.text == "nos atacan" and r[1].group.text == "Luis" and r[1].button.warEntry.kind == "guild", "the guild at war's row")
STUB.iAmOfficer = true; B.Refresh()
assert(WV.addButton:IsShown() and WV.addButton.text == L.WAR_DECLARE, "an officer: Declare war")
STUB.iAmOfficer = false
WV.view = "killers"; B.Refresh()

-- more than a page: the pager
for i = 1, 21 do wk("Ana", "Enemigo " .. i, 1) end
STUB.Advance(1)
assert(#rows() == B.ROWS and B.journalNext:IsShown() and B.journalPageText.text == string.format(L.J_PAGE, 1, 2), "two pages")
B.TurnPage(1)
assert(#rows() == 2, "the rest on page two")
-- every other tab still draws
for _, k in ipairs(B.CONTENT_KEYS) do B.ShowTab(k) end
assert(not WV.viewButton:IsShown(), "the war buttons only on the war tab")
