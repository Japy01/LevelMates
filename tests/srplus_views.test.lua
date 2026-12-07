-- SR+ where people look (spec 2026-12-07-levelmates-srplus-design, decision 5): the Reserves view has a column with
-- each reserve's bonus; an item's tooltip says "Your SR+ bonus: +10" when I have one for it; neither when SR+ is off
-- or the mode is DKP or EPGP
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Mario = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SP, LT, LR, EP, S, B, C, L, R = ns.SrPlus, ns.Loot, ns.LootRaid, ns.Epgp, ns.Sync, ns.Board, ns.Comm, ns.L, ns.Roster
R.InvalidateGuildRoster()
STUB.items[9001] = "|cffa335ee|Hitem:9001::::::::60:::::::|h[Casco]|h|r"
STUB.items[9002] = "|cffa335ee|Hitem:9002::::::::60:::::::|h[Guantes]|h|r"
STUB.items[9003] = "|cffa335ee|Hitem:9003::::::::60:::::::|h[Botas]|h|r"
assert(LR.SetRules({ mode = "roll" }) and SP.SetRules({ on = true, bonus = 10, cap = 50 }) and LT.OpenReserves())
local W = EP.WeekStart()
local function put(name, item, k) local pd = "w" .. (W - k * 604800); assert(S.Put("lrh", SP.HistoryId(name, item, pd), { n = name, i = item, pd = pd })) end
put("Mario", 9001, 1); put("Mario", 9001, 2); put("Tester", 9002, 1)
for _, x in ipairs({ { "Mario", 9001 }, { "Luis", 9003 } }) do STUB.Receive("LVLM2", C.Encode("lr", STUB.Rec{ id = "v" .. ns.NameKey(x[1]) .. x[2], i = x[2] }), "GUILD", x[1] .. "-Testrealm") end
assert(LT.Reserve(9002))
B.Toggle(); B.ShowTab("loot")
B.lootView = "reserves"; B.Refresh()
local function column()
	local out = {}
	for _, r in ipairs(B.rows) do if r.button:IsShown() then out[r.name.text] = r.level.text end end
	return out
end
local col = column()
assert(col.Mario == "+20" and col.Tester == "+10" and col.Luis == "", "the bonus column: " .. tostring(col.Mario) .. " " .. tostring(col.Tester) .. " " .. tostring(col.Luis))
assert(B.headText[2].text == L.SRP_COL, "its head")
-- the tooltip: mine only
local function tip(item) GameTooltip.lines = {}; STUB.TooltipPost(Enum.TooltipDataType.Item, GameTooltip, { id = item }); return table.concat(GameTooltip.lines, "\n") end
assert(tip(9002):find(string.format(L.SRP_TOOLTIP, 10), 1, true), "my bonus for the gloves: " .. tip(9002))
assert(not tip(9001):find(string.format(L.SRP_TOOLTIP, 20), 1, true) and not tip(9003):find("SR+", 1, true), "Mario's bonus is not mine; none for the boots")
-- DKP: neither
assert(LR.SetRules({ mode = "dkp" })); B.Refresh()
col = column()
assert(col.Mario == "" and col.Tester == "" and B.headText[2].text == "" and not tip(9002):find("SR+", 1, true), "DKP: no SR+")
-- off: neither
assert(LR.SetRules({ mode = "council" }) and SP.SetRules({ on = false })); B.Refresh()
col = column()
assert(col.Mario == "" and B.headText[2].text == "" and not tip(9002):find("SR+", 1, true), "off: no SR+")
print("ok")
