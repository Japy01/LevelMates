-- EPGP slot weights (spec 2026-12-06, decision 4): officers edit the factor of each slot group (lgs, id "slots",
-- whole percent: 200 is ×2); the defaults are the usual table, so default prices do not change; a changed factor
-- changes the formula's price of that group only; members cannot write them and a member's record is refused; the
-- Rules page's EPGP column opens a small editor; the summary has a line only when a factor differs from its default
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local EP, LR, B, S, R, C, L = ns.Epgp, ns.LootRaid, ns.Board, ns.Sync, ns.Roster, ns.Comm, ns.L
R.InvalidateGuildRoster()
local function item(id, q, il, loc)
	STUB.items[id] = "|cffa335ee|Hitem:" .. id .. "::::::::60:::::::|h[Objeto " .. id .. "]|h|r"
	STUB.itemInfo[id] = { q = q, il = il, loc = loc }
end
item(9101, 4, 66, "INVTYPE_2HWEAPON"); item(9102, 4, 66, "INVTYPE_HEAD"); item(9103, 4, 66, "INVTYPE_FINGER")
item(9104, 3, 63, "INVTYPE_HEAD"); item(9107, 4, 66, "INVTYPE_RANGED"); item(9108, 4, 66, "INVTYPE_THROWN")
item(9109, 4, 66, "INVTYPE_WEAPONMAINHAND"); item(9110, 4, 66, "INVTYPE_SHIELD"); item(9111, 4, 66, "INVTYPE_TABARD")

-- the defaults: the usual table, the prices as before
local w = EP.SlotWeights()
assert(w.h2 == 200 and w.h1 == 150 and w.big == 100 and w.mid == 75 and w.trk == 75 and w.sml == 50 and w.off == 50 and w.shd == 50 and w.rng == 50, "the defaults")
assert(#EP.SLOT_KEYS == 9 and EP.SLOT_GROUP.INVTYPE_ROBE == "big" and EP.SLOT_GROUP.INVTYPE_RELIC == "rng" and EP.SLOT_GROUP.INVTYPE_HOLDABLE == "off" and EP.SLOT_GROUP.INVTYPE_TABARD == nil, "the groups")
assert(EP.FormulaPrice(9101) == 56 and EP.FormulaPrice(9102) == 28 and EP.FormulaPrice(9103) == 14 and EP.FormulaPrice(9104) == 13, "default prices unchanged")
assert(EP.FormulaPrice(9107) == 14 and EP.FormulaPrice(9109) == 42 and EP.FormulaPrice(9110) == 14 and EP.FormulaPrice(9111) == nil, "ranged, main hand, shield; no tabard")
assert(not EP.SlotsText(), "no summary line at the defaults")

-- an officer changes the ranged factor: ranged and thrown items cost more, nothing else moves
assert(EP.SetSlotWeights({ rng = 100 }), "saved")
local rec = S.Get("lgs", "slots")
assert(rec and rec.d.rng == 100 and rec.d.h2 == 200 and rec.o == ns.Me(), "lgs: every group, mine")
assert(EP.FormulaPrice(9107) == 28 and EP.FormulaPrice(9108) == 28 and EP.Price(9107) == 28, "a ranged item at x1: " .. tostring(EP.FormulaPrice(9107)))
assert(EP.FormulaPrice(9101) == 56 and EP.FormulaPrice(9103) == 14 and EP.FormulaPrice(9110) == 14, "the others as before")
assert(EP.SetSlotWeights({ h2 = 5000, trk = -3, big = "x" }) and EP.SlotWeights().h2 == 1000 and EP.SlotWeights().trk == 0 and EP.SlotWeights().big == 100, "clamped to 0-1000; not a number keeps it")
assert(EP.SetSlotWeights({ h2 = 200, trk = 75 }))
assert(EP.SlotsText() and EP.SlotsText():find(L.EPGP_SLOT_rng, 1, true) and EP.SlotsText():find("100", 1, true) and not EP.SlotsText():find(L.EPGP_SLOT_h2, 1, true), "the summary names the changed group: " .. tostring(EP.SlotsText()))

-- the Rules page: "Slot factors…" in the EPGP column opens the editor with the saved factors; Save writes them
B.Toggle(); B.ShowTab("loot")
B.lootRulesButton.scripts.OnClick(B.lootRulesButton)
local P = B.lootRules
P.mode.scripts.OnClick(P.mode); STUB.MenuEntry(L.LC_MODE_epgp).cb()
assert(P.ep.slots and P.ep.slots:IsShown() and P.ep.slots:GetText() == L.EPGP_SLOTS_BTN, "the button in the EPGP column")
P.ep.slots.scripts.OnClick(P.ep.slots)
local E = B.epgpSlots
assert(E and E.frame:IsShown() and E.boxes.rng:GetText() == "100" and E.boxes.h2:GetText() == "200", "the editor, with the factors")
E.boxes.rng:SetText("75"); E.boxes.shd:SetText("60")
E.save.scripts.OnClick(E.save)
assert(EP.SlotWeights().rng == 75 and EP.SlotWeights().shd == 60 and EP.SlotWeights().h1 == 150 and not E.frame:IsShown(), "saved from the editor")
P.save.scripts.OnClick(P.save)
assert(P.summary.text:find(EP.SlotsText(), 1, true), "the summary's slot line: " .. tostring(P.summary.text))
assert(ns.DkpRules.SetRules({ pricing = "fixed" }) and ns.DkpRules.RulesText():find(EP.SlotsText(), 1, true), "DKP at a fixed price uses the same table: its summary says so too")
assert(ns.DkpRules.SetRules({ pricing = "bid" }) and not ns.DkpRules.RulesText():find(EP.SlotsText(), 1, true), "a sealed bid: no slot line")
-- the defaults button refills the boxes; nothing is written until Save
P.ep.slots.scripts.OnClick(P.ep.slots)
E.defaults.scripts.OnClick(E.defaults)
assert(E.boxes.rng:GetText() == "50" and EP.SlotWeights().rng == 75, "defaults in the boxes only")
E.save.scripts.OnClick(E.save)
assert(EP.SlotWeights().rng == 50 and not EP.SlotsText(), "back to the defaults: no summary line")

-- members cannot write them, and a member's record is refused; an officer's is taken
STUB.guildRoles.Tester = 4; STUB.iAmOfficer = false; R.InvalidateGuildRoster()
assert(not EP.SetSlotWeights({ rng = 200 }) and EP.SlotWeights().rng == 50, "a member cannot")
STUB.Receive("LVLM2", C.Encode("lgs", STUB.Rec{ id = "slots", v = GetServerTime() + 60, h2 = 200, h1 = 150, big = 100, mid = 75, trk = 75, sml = 50, off = 50, shd = 50, rng = 300 }), "GUILD", "Mario-Testrealm")
assert(EP.SlotWeights().rng == 50, "Mario is no officer")
STUB.Receive("LVLM2", C.Encode("lgs", STUB.Rec{ id = "slots", v = GetServerTime() + 90, h2 = 200, h1 = 150, big = 100, mid = 75, trk = 75, sml = 50, off = 50, shd = 50, rng = 150 }), "GUILD", "Ana-Testrealm")
assert(EP.SlotWeights().rng == 150 and EP.FormulaPrice(9107) == 42, "Ana's is taken: " .. tostring(EP.FormulaPrice(9107)))
B.Refresh()
assert(not P.ep.slots:IsShown(), "members: no editor button")
print("ok")
