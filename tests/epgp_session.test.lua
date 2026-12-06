-- The live session in EPGP (spec 2026-12-06, decision 2 and Pantallas): the session announces epgp; candidates
-- see "Principal (N GP)", "Secundario (N GP)" and "Pasa"; the master's window puts main first by PR, then
-- off-spec by PR, the silent, passes last; shows PR; the cost comes from each answer and a typed one stays; Give
-- needs no DKP balance and charges GP with the answer
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local EP, LT, LW, LS, LC, LR, C, L, R, S = ns.Epgp, ns.Loot, ns.LootWindow, ns.LootSession, ns.LootCard, ns.LootRaid, ns.Comm, ns.L, ns.Roster, ns.Sync
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
STUB.items[9102] = "|cffa335ee|Hitem:9102::::::::60:::::::|h[Casco]|h|r"; STUB.itemInfo[9102] = { q = 4, il = 66, loc = "INVTYPE_HEAD" }
local function sentAfter(n, kind, chatType) local out = {}; for i = n + 1, #STUB.sent do local k, f = C.Decode(STUB.sent[i].msg); if k == kind and (not chatType or STUB.sent[i].chatType == chatType) then f._to = STUB.sent[i].target; out[#out + 1] = f end end; return out end
local function shown() local out = {}; for _, r in ipairs(LW.rows) do if r:IsShown() then out[#out + 1] = r end end; return out end
C_PartyInfo = { GetLootMethod = function() return 2 end }; Enum.LootMethod = { Master = 2 }
STUB.inInstance = true; STUB.groupSize = 3
IsInGroup = function() return true end; IsInRaid = function() return false end
STUB.units.party1 = { name = "Mario" }; STUB.units.party2 = { name = "Luis" }
local corpse = { 9101, 9102 }
GetNumLootItems = function() return #corpse end
GetLootSlotLink = function(i) return STUB.items[corpse[i]] end
GetLootSlotInfo = function() return 134400, "x", 1, 0, 4 end
GetMasterLootCandidate = nil; GiveMasterLoot = nil   -- no master loot list here: Give records the award by hand
EP.Post("Mario", 100, 0, "ep", "inicio")           -- PR 1.00
EP.Post("Luis", 100, 50, "adj", "inicio")          -- PR 0.67
assert(LR.SetRules({ mode = "epgp" }))

-- the master's side
local n = #STUB.sent
STUB.Fire("LOOT_OPENED")
local sid = LS.session.id
local ls = sentAfter(n, "ls", "PARTY")
assert(LS.session.mode == "epgp" and #ls >= 1 and ls[#ls].m == "epgp", "an EPGP session announced")
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9101, r = "os" }), "WHISPER", "Mario-Testrealm")
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9101, r = "main" }), "WHISPER", "Luis-Testrealm")
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9102, r = "main" }), "WHISPER", "Mario-Testrealm")
LW.Select(1)
local rows = shown()
assert(rows[1].candidate.name == "Luis" and rows[2].candidate.name == "Mario" and rows[3].candidate.name == "Tester", "main first even with a lower PR, then off-spec, then the silent: " .. rows[1].candidate.name)
assert(rows[1].points.text == "0.67" and rows[2].points.text == "1.00" and LW.head.text == L.LW_HEAD_EPGP, "PR shown: " .. tostring(rows[1].points.text))
assert(rows[1].cost:GetText() == "56" and rows[2].cost:GetText() == "28", "the cost from each answer")
assert(rows[2].resp.text == L.EPGP_R_os and rows[1].resp.text == L.EPGP_R_main, "the answers in EPGP words: " .. tostring(rows[2].resp.text))
-- Give to Luis: the award and its GP
assert(LW.Give(rows[1]), "given")
local _, gp = EP.Of("Luis")
assert(gp == 106 and LT.Balance("Luis") == 0, "56 GP charged in the EPGP book: " .. gp)
local a = LT.History()[1]
assert(a.to == "Luis" and a.c == 56 and EP.IsEntry(a.k) and S.Get("le", a.k).d.s == "main" and S.Get("le", a.k).d.i == 9101, "the award and its entry")
-- the helmet: the master types a cost; a refresh keeps it; Give charges it
rows = shown()
assert(rows[1].candidate.name == "Mario" and rows[1].cost:GetText() == "28", "the helmet, Mario's main")
rows[1].cost:SetText("10"); rows[1].cost.scripts.OnTextChanged(rows[1].cost, true)
LW.Refresh()
assert(shown()[1].cost:GetText() == "10", "a typed cost stays")
-- Luis answers main on the helmet and Mario changes to off-spec: Mario moves to row 2 and the 10 goes with him
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9102, r = "main" }), "WHISPER", "Luis-Testrealm")
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9102, r = "os" }), "WHISPER", "Mario-Testrealm")
rows = shown()
assert(rows[1].candidate.name == "Luis" and rows[2].candidate.name == "Mario", "Mario moved to row 2: " .. rows[1].candidate.name)
assert(rows[2].cost:GetText() == "10" and rows[1].cost:GetText() == "28", "10 stays on Mario, the auto cost on Luis: " .. rows[1].cost:GetText())
assert(LW.Give(shown()[2]) and select(2, EP.Of("Mario")) == 10, "10 GP charged")
LS.Close(); STUB.Fire("LOOT_CLOSED")

-- the candidate's side
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna1", m = "epgp", i = "9101", t = 0 }), "PARTY", "Ana-Testrealm")
local card = LC.Rows()[1]
assert(card.main:IsShown() and card.os:IsShown() and card.pass:IsShown() and not card.bid:IsShown() and not card.minor:IsShown() and not card.bis:IsShown() and not card.tm:IsShown(), "principal, secundario, pasa")
assert(card.main:GetText() == string.format(L.EPGP_BTN_MAIN, 56) and card.os:GetText() == string.format(L.EPGP_BTN_OS, 28), "the prices on the buttons: " .. tostring(card.main:GetText()))
assert(LC.from.text:find(L.LC_MODE_epgp, 1, true), "the card says EPGP")
n = #STUB.sent
card.os.scripts.OnClick(card.os)
local lb = sentAfter(n, "lb", "WHISPER")
assert(#lb == 1 and lb[1].r == "os" and lb[1]._to == "Ana", "off-spec whispered")
assert(LC.Rows()[1].status.text:find(L.EPGP_R_os, 1, true), "the card says secundario: " .. tostring(LC.Rows()[1].status.text))
STUB.Receive("LVLM2", C.Encode("lc", { s = "sAna1" }), "PARTY", "Ana-Testrealm")
-- back to council: the buttons are the council's again
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna2", m = "council", i = "9101", t = 0 }), "PARTY", "Ana-Testrealm")
card = LC.Rows()[1]
assert(card.main:GetText() == L.LC_MAIN and card.os:GetText() == L.LC_OS, "council words restored")
print("ok")
