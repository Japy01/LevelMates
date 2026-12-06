-- EPGP prices (spec 2026-12-06, decision 4): GP = 4.83 × 2^(level/26 + quality − 4) × slot weight, rounded;
-- no price for a shirt or tabard or an item the client has not loaded (never invented); an officer's price wins;
-- an off-spec win pays the rules' percent
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Mario = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local EP, R = ns.Epgp, ns.Roster
R.InvalidateGuildRoster()
local function item(id, q, il, loc)
	STUB.items[id] = "|cffa335ee|Hitem:" .. id .. "::::::::60:::::::|h[Objeto " .. id .. "]|h|r"
	STUB.itemInfo[id] = { q = q, il = il, loc = loc }
end
item(9101, 4, 66, "INVTYPE_2HWEAPON"); item(9102, 4, 66, "INVTYPE_HEAD"); item(9103, 4, 66, "INVTYPE_FINGER")
item(9104, 3, 63, "INVTYPE_HEAD"); item(9105, 4, 66, "INVTYPE_TABARD")
STUB.items[9106] = "|cffa335ee|Hitem:9106::::::::60:::::::|h[Sin datos]|h|r"   -- its level not loaded yet
assert(EP.FormulaPrice(9101) == 56 and EP.FormulaPrice(9102) == 28 and EP.FormulaPrice(9103) == 14 and EP.FormulaPrice(9104) == 13,
	"the formula: " .. tostring(EP.FormulaPrice(9101)) .. "/" .. tostring(EP.FormulaPrice(9102)) .. "/" .. tostring(EP.FormulaPrice(9103)) .. "/" .. tostring(EP.FormulaPrice(9104)))
assert(EP.FormulaPrice(9105) == nil and EP.FormulaPrice(9106) == nil and EP.Price(9106) == nil and EP.Price(99999) == nil, "no price: a tabard, an unloaded item, an unknown one")
assert(EP.CostFor(9101, "main") == 56 and EP.CostFor(9101, "os") == 28 and EP.CostFor(9106, "main") == nil, "off-spec pays half by default")
assert(EP.SetRules({ osPct = 30 }) and EP.CostFor(9101, "os") == 17, "the rules' percent, rounded: " .. tostring(EP.CostFor(9101, "os")))
-- an officer's price wins over the formula; removed, the formula is back
assert(EP.SetPrice(9101, 120) and EP.Price(9101) == 120 and EP.SpecialPrice(9101) == 120 and EP.FormulaPrice(9101) == 56, "special price")
assert(EP.SetPrice(9106, 40) and EP.Price(9106) == 40, "a price for an unloaded item too")
local list = EP.SpecialPrices()
assert(#list == 2 and list[1].i == 9101 and list[1].p == 120 and list[2].i == 9106 and list[2].p == 40, "the list, by item")
assert(EP.ClearPrice(9101) and EP.Price(9101) == 56 and #EP.SpecialPrices() == 1, "removed")
assert(not EP.SetPrice(9101, -5) and not EP.SetPrice(nil, 5) and not EP.SetPrice(9101, "x"), "bad prices refused")
STUB.guildRoles.Tester = 4; STUB.iAmOfficer = false; R.InvalidateGuildRoster()
assert(not EP.SetPrice(9102, 99) and EP.Price(9102) == 28, "a member cannot")
print("ok")
