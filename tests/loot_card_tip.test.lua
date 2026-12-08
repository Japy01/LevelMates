-- The loot card shows the item's description (0.12.1, asked: "aquí necesitamos la descripción del objeto"): a tooltip
-- of its own (not GameTooltip, so hovering elsewhere leaves it), beside the card (its TOPRIGHT to the card's TOPLEFT,
-- 95%), with the compare tooltips where the client has them, for the first item still to answer; a click on another
-- row's item switches it; hidden when the card hides or shrinks. A personal option (on by default) turns it off: then
-- the description shows on hover only, as before. Each row also says the item's level and slot and, in red, when I
-- cannot use it; a line under the title says my points in the session's mode (PR, DKP balance, SK place).
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local LS, LC, C, R, L, EP = ns.LootSession, ns.LootCard, ns.Comm, ns.Roster, ns.L, ns.Epgp
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
STUB.items[9102] = "|cffa335ee|Hitem:9102::::::::60:::::::|h[Yelmo]|h|r"; STUB.itemInfo[9102] = { q = 4, il = 70, loc = "INVTYPE_HEAD" }
INVTYPE_HEAD = "Head"; INVTYPE_2HWEAPON = "Two-Hand"
-- the client says the helm is not for me (its tooltip has a red line)
C_TooltipInfo = { GetHyperlink = function(link)
	local red = tostring(link):find("item:9102", 1, true) ~= nil
	return { lines = { { leftText = "Yelmo" }, { leftText = red and "Plate" or "Two-Hand", leftColor = red and { r = 1, g = 0.125, b = 0.125 } or { r = 1, g = 1, b = 1 } } } }
end }
local compared = 0
GameTooltip_ShowCompareItem = function(tip) if tip == LC.tip then compared = compared + 1 end end
IsInGroup = function() return true end; IsInRaid = function() return false end
STUB.groupSize = 3; STUB.units.party1 = { name = "Ana" }; STUB.units.party2 = { name = "Mario" }
local function rowOf(item) for _, r in ipairs(LC.Rows()) do if r.item == item then return r end end end
assert(ns.db.settings.lootCardTip == true, "on by default")

-- an EPGP session from Ana: the tooltip beside the card, for the first item
assert(EP.SetRules({ on = true }))
assert(EP.Post("Tester", 100, 0, "ep", "Lucifron") and EP.Post("Tester", 0, 40, "gp", "Casco"))
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna1", m = "epgp", i = "9101,9102", t = 0 }), "PARTY", "Ana-Testrealm")
local tip = LC.tip
assert(tip and tip ~= GameTooltip and tip:IsShown(), "a tooltip of its own, shown")
assert(tip.link == STUB.items[9101], "for the first item: " .. tostring(tip.link))
assert(tip.point and tip.point[1] == "TOPRIGHT" and tip.point[2] == LC.frame and tip.point[3] == "TOPLEFT", "beside the card, on its left")
assert(tip:GetScale() == 0.95, "95%")
assert(tip.shoppingTooltips and #tip.shoppingTooltips == 2 and compared >= 1, "the compare tooltips")
-- hovering elsewhere (GameTooltip hides) leaves it
GameTooltip:Hide()
assert(tip:IsShown(), "GameTooltip hiding does not hide it")
-- answered: the next item still to answer
local r1 = rowOf(9101)
r1.main.scripts.OnClick(r1.main)
assert(tip.link == STUB.items[9102] and tip:IsShown(), "the next item to answer")
-- a click on another row's item switches it
local r = rowOf(9101)
r.link.scripts.OnClick(r.link)
assert(tip.link == STUB.items[9101], "clicked: that item")
-- shrunk: hidden; back: shown; the card hidden: hidden
LC.minButton.scripts.OnClick(LC.minButton)
assert(not tip:IsShown(), "hidden while the card is shrunk")
LC.minButton.scripts.OnClick(LC.minButton)
assert(tip:IsShown(), "back with the card")
LC.frame:Hide()
assert(not tip:IsShown(), "hidden with the card")
LC.Open()
assert(tip:IsShown(), "shown again when the card opens")

-- each row: the item's level and slot, and in red when the client says I cannot use it
local helm, sword = rowOf(9102), rowOf(9101)
assert(helm.worn.text:find(string.format(L.LC_ITEM_LEVEL, 70), 1, true) and helm.worn.text:find("Head", 1, true), "level and slot: " .. helm.worn.text)
assert(helm.worn.text:find(L.LC_UNUSABLE, 1, true), "not usable, said")
assert(sword.worn.text:find(string.format(L.LC_ITEM_LEVEL, 66), 1, true) and sword.worn.text:find("Two-Hand", 1, true) and not sword.worn.text:find(L.LC_UNUSABLE, 1, true), "usable: " .. sword.worn.text)
assert(not L.LC_UNUSABLE:find("|", 1, true) and not L.LC_ITEM_LEVEL:find("|", 1, true), "the colour is put in at runtime")
-- asked once per item and session: kept while the session lasts
local saved = C_TooltipInfo
C_TooltipInfo = nil
LC.Refresh()
assert(rowOf(9102).worn.text:find(L.LC_UNUSABLE, 1, true), "kept for the session")

-- my points in the session's mode, on one line under the title
local ep, gp, pr = EP.Of("Tester")
assert(LC.mine:IsShown() and LC.mine.text == string.format(L.LC_MY_EPGP, EP.FmtPR(pr), EP.Fmt(ep), EP.Fmt(gp)), "my PR in EPGP: " .. tostring(LC.mine.text))
STUB.Receive("LVLM2", C.Encode("lc", { s = "sAna1" }), "PARTY", "Ana-Testrealm")
assert(not tip:IsShown(), "the session closed: the card and its tooltip go")
assert(ns.Loot.Post("Tester", 25, "adj", "inicio"))
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna2", m = "dkp", i = "9101", b = 1, t = 0 }), "PARTY", "Ana-Testrealm")
assert(LC.mine.text == string.format(L.LC_MY_DKP, 25), "my DKP balance: " .. tostring(LC.mine.text))
STUB.Receive("LVLM2", C.Encode("lc", { s = "sAna2" }), "PARTY", "Ana-Testrealm")
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna3", m = "roll", i = "9102", t = 0 }), "PARTY", "Ana-Testrealm")
assert(not LC.mine:IsShown(), "a roll: no points line")
assert(not rowOf(9102).worn.text:find(L.LC_UNUSABLE, 1, true), "a client that cannot tell (a new session): nothing said")
C_TooltipInfo = saved
STUB.Receive("LVLM2", C.Encode("lc", { s = "sAna3" }), "PARTY", "Ana-Testrealm")

-- the option off: no tooltip of its own; hovering the item shows the game's, as before
ns.db.settings.lootCardTip = false
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna4", m = "council", i = "9101", t = 0 }), "PARTY", "Ana-Testrealm")
assert(not tip:IsShown(), "off: not shown")
local row = rowOf(9101)
row.link.scripts.OnEnter(row.link)
assert(GameTooltip.link == STUB.items[9101] and not GameTooltip.hidden, "on hover, the game's tooltip")
-- the option's switch is on the Options page, with the shipped default
local found
for _, s in ipairs(ns.Settings.AllSettings()) do if s.key == "lootCardTip" then found = s end end
assert(found and found.default == true and found.name == L.OPT_LOOT_TIP, "a switch on the Options page")
print("ok")
