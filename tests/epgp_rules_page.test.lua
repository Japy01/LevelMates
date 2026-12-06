-- The Rules page in EPGP (spec 2026-12-06, decision 8 and Pantallas): the mode picker offers EPGP; with it, officers
-- see the EPGP column (decay %, base GP, off-spec %, minimum EP, reset day), "Apply decay now" with this week's
-- state, and the special prices (add with an item and its GP, remove); Save writes both; members read the summary
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local B, LR, EP, L, R = ns.Board, ns.LootRaid, ns.Epgp, ns.L, ns.Roster
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
B.Toggle(); B.ShowTab("loot")
B.lootRulesButton.scripts.OnClick(B.lootRulesButton)
local P = B.lootRules
assert(P.ep and P.ep.decay and P.ep.base and P.ep.os and P.ep.minEP and P.ep.day and P.ep.decayNow and P.ep.addPrice and #P.ep.priceRows == 5, "the EPGP controls")
assert(not P.ep.decay:IsShown(), "hidden outside EPGP")
-- choose EPGP: the column shows
P.mode.scripts.OnClick(P.mode); STUB.MenuEntry(L.LC_MODE_epgp).cb()
assert(P.ep.decay:IsShown() and not P.ep.decayNow:IsShown() and P.ep.decay:GetText() == "10" and P.ep.base:GetText() == "100" and P.ep.day:GetText() == L.EPGP_DAY_4, "shown with the rules: " .. tostring(P.ep.decay:GetText()))
P.ep.decay:SetText("15"); P.ep.base:SetText("80"); P.ep.os:SetText("40"); P.ep.minEP:SetText("25")
P.ep.day.scripts.OnClick(P.ep.day); STUB.MenuEntry(L.EPGP_DAY_3).cb()
P.save.scripts.OnClick(P.save)
local r = EP.Rules()
assert(LR.Rules().mode == "epgp" and r.decay == 15 and r.baseGP == 80 and r.osPct == 40 and r.minEP == 25 and r.weekday == 3, "saved")
assert(P.summary.text:find(string.format(L.EPGP_RULE_TEXT, 15, L.EPGP_DAY_3, 80, 40), 1, true), "the summary: " .. tostring(P.summary.text))
-- the decay button and its state
assert(P.ep.decayNow:IsShown() and P.ep.decayState:IsShown(), "shown once the mode is saved")
assert(P.ep.decayState.text == L.EPGP_DECAY_STATE_DUE, "due this week")
P.ep.decayNow.scripts.OnClick(P.ep.decayNow)
assert(EP.DecayOf(EP.WeekStart()) and P.ep.decayState.text:find(ns.Me(), 1, true), "applied, by me: " .. tostring(P.ep.decayState.text))
-- special prices: add, listed with the formula's, remove
P.ep.addPrice.scripts.OnClick(P.ep.addPrice)
assert(STUB.lastPopup == "LEVELMATES_EPGP_PRICE", "the price box")
STUB.lastDialog.EditBox:SetText(STUB.items[9101] .. " 120"); STUB.PressPopup(1)
assert(EP.SpecialPrice(9101) == 120, "added")
B.RefreshLootRules()
assert(P.ep.priceRows[1].text.text:find("120", 1, true) and P.ep.priceRows[1].text.text:find("56", 1, true) and P.ep.priceRows[1].remove:IsShown() and not P.ep.priceRows[2].remove:IsShown(), "listed: " .. tostring(P.ep.priceRows[1].text.text))
assert(B.ParseEpgpPrice("9101 75") == 9101 and select(2, B.ParseEpgpPrice("9101 75")) == 75 and B.ParseEpgpPrice(STUB.items[9101]) == nil, "the price line")
assert(B.ParseEpgpPrice(STUB.items[9101] .. " -50") == nil and B.ParseEpgpPrice(STUB.items[9101] .. " 12.5") == nil and B.ParseEpgpPrice("9101 -5") == nil and B.ParseEpgpPrice("9101 1.5") == nil, "negative and fractional prices refused")
P.ep.priceRows[1].remove.scripts.OnClick(P.ep.priceRows[1].remove)
assert(EP.SpecialPrice(9101) == nil, "removed")
-- members: only the summary
STUB.iAmOfficer = false; STUB.guildRoles = { Ana = 2 }; R.InvalidateGuildRoster()
B.Refresh()
assert(not P.ep.decay:IsShown() and not P.ep.decayNow:IsShown() and P.summary:IsShown(), "members read the rules")
print("ok")
