-- A fixed DKP price in the live session (spec 2026-12-07, decision 2 and Pantallas), the "most points" rule: the
-- session goes out as dkpfix with the rule and the off-spec percent in b; the master's window orders main who can
-- pay (most points first), main who cannot (grey), off-spec who can, off-spec who cannot, the silent, passes, ties
-- by name; the cost comes from each answer and can be changed; Give spends DKP and refuses who cannot pay; an
-- unknown price must be typed (0 gives it free); the card shows "Main (56 DKP)", "Off-spec (28 DKP)" and Pass
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4, Sara = 4, Pedro = 4, Bea = 4, Luz = 4 }; STUB.iAmOfficer = true
for _, n in ipairs({ "Sara", "Pedro", "Bea", "Luz" }) do STUB.guildMembers[n] = true end
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local DR, LT, LW, LS, LC, LR, C, L, R, S = ns.DkpRules, ns.Loot, ns.LootWindow, ns.LootSession, ns.LootCard, ns.LootRaid, ns.Comm, ns.L, ns.Roster, ns.Sync
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
STUB.items[9103] = "|cffa335ee|Hitem:9103::::::::60:::::::|h[Misterio]|h|r"   -- no item info: no known price
local function sentAfter(n, kind, chatType) local out = {}; for i = n + 1, #STUB.sent do local k, f = C.Decode(STUB.sent[i].msg); if k == kind and (not chatType or STUB.sent[i].chatType == chatType) then f._to = STUB.sent[i].target; out[#out + 1] = f end end; return out end
local function shown() local out = {}; for _, r in ipairs(LW.rows) do if r:IsShown() then out[#out + 1] = r end end; return out end
local function names(rows) local t = {}; for _, r in ipairs(rows) do t[#t + 1] = r.candidate.name end; return table.concat(t, ",") end
C_PartyInfo = { GetLootMethod = function() return 2 end }; Enum.LootMethod = { Master = 2 }
STUB.inInstance = true; STUB.groupSize = 8
IsInGroup = function() return true end; IsInRaid = function() return false end
local party = { "Mario", "Ana", "Luis", "Sara", "Pedro", "Bea", "Luz" }
for i, n in ipairs(party) do STUB.units["party" .. i] = { name = n } end
local corpse = { 9101, 9103 }
GetNumLootItems = function() return #corpse end
GetLootSlotLink = function(i) return STUB.items[corpse[i]] end
GetLootSlotInfo = function() return 134400, "x", 1, 0, 4 end
GetMasterLootCandidate = nil; GiveMasterLoot = nil   -- no master loot list here: Give records the award by hand
for name, p in pairs({ Mario = 100, Ana = 60, Luis = 30, Sara = 40, Pedro = 40, Bea = 10, Luz = 20 }) do LT.Post(name, p, "adj", "inicio") end
assert(LR.SetRules({ mode = "dkp" }) and DR.SetRules({ pricing = "fixed", winner = "balance", osPct = 50 }))

-- the master's side
local n = #STUB.sent
STUB.Fire("LOOT_OPENED")
local sid = LS.session.id
local ls = sentAfter(n, "ls", "PARTY")
assert(LS.session.mode == "dkpfix" and #ls >= 1 and ls[#ls].m == "dkpfix" and ls[#ls].b == 50 and LS.session.winner == "balance" and LS.session.osPct == 50, "a dkpfix session announced, b = 50")
local function answer(name, item, r) STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = item, r = r }), "WHISPER", name .. "-Testrealm") end
answer("Mario", 9101, "main"); answer("Ana", 9101, "main"); answer("Luis", 9101, "main")
answer("Sara", 9101, "os"); answer("Pedro", 9101, "os"); answer("Bea", 9101, "os"); answer("Luz", 9101, "pass")
answer("Mario", 9103, "main")
LW.Select(1)
local rows = shown()
assert(names(rows) == "Mario,Ana,Luis,Pedro,Sara,Bea,Tester,Luz", "the order: " .. names(rows))
assert(not rows[1].cantPay and not rows[2].cantPay and rows[3].cantPay and not rows[4].cantPay and rows[6].cantPay and not rows[7].cantPay, "who cannot pay is marked (grey)")
assert(rows[1].cost:GetText() == "56" and rows[3].cost:GetText() == "56" and rows[4].cost:GetText() == "28" and rows[6].cost:GetText() == "28", "the cost from each answer")
assert(rows[1].resp.text == L.EPGP_R_main and rows[4].resp.text == L.EPGP_R_os, "the answers' words: " .. tostring(rows[4].resp.text))
assert(LW.head.text == L.LW_HEAD and tostring(rows[1].points.text) == "100", "points, as in DKP")
-- who cannot pay cannot get it; the master changes Mario's cost and gives it
assert(LW.Give(rows[3]) == false and LT.Balance("Luis") == 30, "Luis cannot pay 56")
rows[1].cost:SetText("50"); rows[1].cost.scripts.OnTextChanged(rows[1].cost, true)
LW.Refresh()
assert(shown()[1].cost:GetText() == "50", "a typed cost stays")
assert(LW.Give(shown()[1]), "given")
local a = LT.History()[1]
assert(a.to == "Mario" and a.c == 50 and LT.Balance("Mario") == 50 and S.Get("lk", a.k).d.k == "spend" and S.Get("lk", a.k).d.p == -50, "50 DKP spent")
-- an unknown price: refused while the box is empty; a typed 0 gives it free
rows = shown()
assert(rows[1].candidate.name == "Mario" and rows[1].cost:GetText() == "", "Mario, no price")
assert(LW.Give(rows[1]) == false and LT.History()[1].i == 9101, "refused while empty")
rows[1].cost:SetText("0"); rows[1].cost.scripts.OnTextChanged(rows[1].cost, true)
assert(LW.Give(shown()[1]) and LT.History()[1].i == 9103 and LT.History()[1].c == 0 and LT.History()[1].k == nil and LT.Balance("Mario") == 50, "given free")
LS.Close(); STUB.Fire("LOOT_CLOSED")

-- a sealed bid is still the sealed bid
assert(DR.SetRules({ pricing = "bid" }))
corpse = { 9101 }
STUB.Fire("LOOT_OPENED")
assert(LS.session.mode == "dkp" and LS.session.winner == nil, "pricing bid: a dkp session")
LS.Close(); STUB.Fire("LOOT_CLOSED")

-- the candidate's side
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna1", m = "dkpfix", i = "9101", b = 50, t = 0 }), "PARTY", "Ana-Testrealm")
local card = LC.Rows()[1]
assert(card.main:IsShown() and card.os:IsShown() and card.pass:IsShown() and not card.bid:IsShown() and not card.bidBox:IsShown() and not card.minor:IsShown() and not card.roll100:IsShown(), "main, off-spec, pass")
assert(card.main:GetText() == string.format(L.DKP_BTN_MAIN, 56) and card.os:GetText() == string.format(L.DKP_BTN_OS, 28), "the prices: " .. tostring(card.main:GetText()))
assert(LC.from.text:find(L.LC_MODE_dkpfix, 1, true), "the card says the mode: " .. tostring(LC.from.text))
n = #STUB.sent
STUB.rolled = nil
card.os.scripts.OnClick(card.os)
local lb = sentAfter(n, "lb", "WHISPER")
assert(#lb == 1 and lb[1].r == "os" and lb[1]._to == "Ana" and STUB.rolled == nil, "off-spec whispered, no roll with the most points")
assert(LC.Rows()[1].status.text:find(L.EPGP_R_os, 1, true), "the card says off-spec: " .. tostring(LC.Rows()[1].status.text))
STUB.Receive("LVLM2", C.Encode("lc", { s = "sAna1" }), "PARTY", "Ana-Testrealm")
-- the master's percent, not mine: 30% makes the off-spec button 17
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna2", m = "dkpfix", i = "9101", b = 30, t = 0 }), "PARTY", "Ana-Testrealm")
assert(LC.Rows()[1].os:GetText() == string.format(L.DKP_BTN_OS, 17), "the session's percent: " .. tostring(LC.Rows()[1].os:GetText()))
print("ok")
