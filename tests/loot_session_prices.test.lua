-- The master's prices travel with the session (0.12.1; a candidate's card showed "Off-spec (0 GP)" because each client
-- priced items with its own copy of the rules): right after ls (and again when items are added) the master sends lsp,
-- a kind of its own (older clients ignore it), with each item's main and off-spec cost in the session's mode (EPGP's
-- GP, a fixed DKP price). The card shows those numbers when they came, its own reckoning otherwise; only the master's
-- lsp counts.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local LS, LC, C, R, L, EP, DR = ns.LootSession, ns.LootCard, ns.Comm, ns.Roster, ns.L, ns.Epgp, ns.DkpRules
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
STUB.items[9102] = "|cffa335ee|Hitem:9102::::::::60:::::::|h[Yelmo]|h|r"; STUB.itemInfo[9102] = { q = 4, il = 66, loc = "INVTYPE_HEAD" }
IsInGroup = function() return true end; IsInRaid = function() return false end
STUB.groupSize = 3; STUB.units.party1 = { name = "Ana" }; STUB.units.party2 = { name = "Mario" }
local function rowOf(item) for _, r in ipairs(LC.Rows()) do if r.item == item then return r end end end
local function sentAfter(n, kind) local out = {}; for i = n + 1, #STUB.sent do local k, f = C.Decode(STUB.sent[i].msg); if k == kind then out[#out + 1] = f end end; return out end

-- my own rules differ from Ana's: off-spec pays nothing here
assert(EP.SetRules({ on = true, osPct = 0 }))
assert(EP.SetPrice(9101, 100) and EP.SetPrice(9102, 80))
assert(EP.CostFor(9101, "os") == 0, "my reckoning: 0 for off-spec")

-- Ana's session with her prices: the card shows hers
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna1", m = "epgp", i = "9101", t = 0 }), "PARTY", "Ana-Testrealm")
STUB.Receive("LVLM2", C.Encode("lsp", { s = "sAna1", p = "9101:120:60" }), "PARTY", "Ana-Testrealm")
local r = rowOf(9101)
assert(r.main.text == string.format(L.EPGP_BTN_MAIN, 120) and r.os.text == string.format(L.EPGP_BTN_OS, 60), "the master's prices: " .. tostring(r.main.text) .. " / " .. tostring(r.os.text))
-- someone else's lsp for her session is not taken
STUB.Receive("LVLM2", C.Encode("lsp", { s = "sAna1", p = "9101:1:1" }), "PARTY", "Mario-Testrealm")
r = rowOf(9101)
assert(r.os.text == string.format(L.EPGP_BTN_OS, 60), "only the master's prices")
-- an item added without prices (an older master, say): my own reckoning for it
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna1", m = "epgp", i = "9101,9102", t = 0 }), "PARTY", "Ana-Testrealm")
r = rowOf(9102)
assert(r.os.text == string.format(L.EPGP_BTN_OS, 0) and rowOf(9101).os.text == string.format(L.EPGP_BTN_OS, 60), "the added item falls back; the first keeps hers")
-- prices that came before the session itself are kept for it
STUB.Receive("LVLM2", C.Encode("lc", { s = "sAna1" }), "PARTY", "Ana-Testrealm")
STUB.Receive("LVLM2", C.Encode("lsp", { s = "sAna2", p = "9102:90:45" }), "PARTY", "Ana-Testrealm")
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna2", m = "dkpfix", i = "9102", b = 1050, t = 0 }), "PARTY", "Ana-Testrealm")
r = rowOf(9102)
assert(r.main.text == string.format(L.DKP_BTN_MAIN, 90) and r.os.text == string.format(L.DKP_BTN_OS, 45), "a fixed DKP price from the master: " .. tostring(r.os.text))
STUB.Receive("LVLM2", C.Encode("lc", { s = "sAna2" }), "PARTY", "Ana-Testrealm")

-- as the master: lsp follows ls, with my prices, and again when items are added
assert(ns.LootRaid.SetRules({ mode = "epgp" }))
assert(EP.SetRules({ osPct = 50 }))
local n = #STUB.sent
local id = LS.Open({ { id = 9101 } })
local ls, lsp = sentAfter(n, "ls"), sentAfter(n, "lsp")
assert(#ls == 1 and #lsp == 1 and lsp[1].s == id and lsp[1].p == "9101:100:50", "lsp after ls: " .. tostring(lsp[1] and lsp[1].p))
n = #STUB.sent
LS.Open({ { id = 9102 } })
lsp = sentAfter(n, "lsp")
assert(#lsp == 1 and lsp[1].p == "9101:100:50,9102:80:40", "again with the added item: " .. tostring(lsp[1] and lsp[1].p))
LS.Close()
-- a mode without prices (council) sends none
assert(ns.LootRaid.SetRules({ mode = "council" }))
n = #STUB.sent
LS.Open({ { id = 9101 } })
assert(#sentAfter(n, "lsp") == 0, "no prices in council")
LS.Close()
print("ok")
