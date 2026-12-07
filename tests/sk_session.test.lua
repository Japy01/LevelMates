-- The live session in SK (spec 2026-12-08-levelmates-sk-info-design, SK 3): the session announces m = "sk" (a value
-- older clients refuse, as epgp and dkpfix); the card shows Principal, Secundario and Pasa with my place; the master's
-- window lists main by their place on the main list, off-spec by theirs on the off-spec list (or the one list), the
-- silent, passes last, with the place where the points go and no cost; Give writes a win in the answer's list (by hand
-- or by master loot), no points; cancelling puts the winner back; a correction moves the win to the new winner at the
-- original's moment
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local K, LT, LW, LS, LC, LR, C, L, R, S = ns.SuicideKings, ns.Loot, ns.LootWindow, ns.LootSession, ns.LootCard, ns.LootRaid, ns.Comm, ns.L, ns.Roster, ns.Sync
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
STUB.items[9102] = "|cffa335ee|Hitem:9102::::::::60:::::::|h[Casco]|h|r"; STUB.itemInfo[9102] = { q = 4, il = 66, loc = "INVTYPE_HEAD" }
local function sentAfter(n, kind, chatType) local out = {}; for i = n + 1, #STUB.sent do local k, f = C.Decode(STUB.sent[i].msg); if k == kind and (not chatType or STUB.sent[i].chatType == chatType) then f._to = STUB.sent[i].target; out[#out + 1] = f end end; return out end
local function shown() local out = {}; for _, r in ipairs(LW.rows) do if r:IsShown() then out[#out + 1] = r end end; return out end
local function list(which) return table.concat(K.List(which), ",") end
C_PartyInfo = { GetLootMethod = function() return 2 end }; Enum.LootMethod = { Master = 2 }
STUB.inInstance = true; STUB.groupSize = 3
IsInGroup = function() return true end; IsInRaid = function() return false end
STUB.units.party1 = { name = "Mario" }; STUB.units.party2 = { name = "Luis" }
local corpse = { 9101, 9102 }
GetNumLootItems = function() return #corpse end
GetLootSlotLink = function(i) return STUB.items[corpse[i]] end
GetLootSlotInfo = function() return 134400, "x", 1, 0, 4 end
GetMasterLootCandidate = nil; GiveMasterLoot = nil   -- no master loot list here: Give records the award by hand
assert(LR.SetRules({ mode = "sk" }) and K.SetRules({ auto = false }))
assert(K.Add("Luis")); STUB.Advance(1); assert(K.Add("Mario")); STUB.Advance(1); assert(K.Add("Tester")); STUB.Advance(1)
LT.Post("Mario", 50, "adj", "inicio")

-- an older client's schema had no sk: this one has
assert(C.Validate("ls", { s = "s1", m = "sk", i = "9101" }), "ls.m = sk")
-- the master's side
local n = #STUB.sent
STUB.Fire("LOOT_OPENED")
local sid = LS.session.id
local ls = sentAfter(n, "ls", "PARTY")
assert(LS.session.mode == "sk" and #ls >= 1 and ls[#ls].m == "sk", "an SK session announced")
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9101, r = "os" }), "WHISPER", "Luis-Testrealm")
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9101, r = "main" }), "WHISPER", "Mario-Testrealm")
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9102, r = "main" }), "WHISPER", "Mario-Testrealm")
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9102, r = "main" }), "WHISPER", "Luis-Testrealm")
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9102, r = "pass" }), "WHISPER", "Tester-Testrealm")
LW.Select(1)
local rows = shown()
assert(rows[1].candidate.name == "Mario" and rows[2].candidate.name == "Luis" and rows[3].candidate.name == "Tester", "main first even when lower on the list, then off-spec, then the silent: " .. rows[1].candidate.name)
assert(rows[1].points.text == "#2" and rows[2].points.text == "#1" and LW.head.text == L.LW_HEAD_SK, "the places: " .. tostring(rows[1].points.text))
assert(not rows[1].cost:IsShown() and rows[1].give:IsShown(), "no cost in SK")
assert(rows[1].resp.text == L.EPGP_R_main and rows[2].resp.text == L.EPGP_R_os, "principal, secundario: " .. tostring(rows[1].resp.text))
-- the helmet: both main, the list decides; my pass is last
LW.Select(2)
rows = shown()
assert(rows[1].candidate.name == "Luis" and rows[2].candidate.name == "Mario" and rows[3].candidate.name == "Tester", "by the list: " .. rows[1].candidate.name)
-- Give the sword to Mario: a win in the main list, no points spent
LW.Select(1)
assert(LW.Give(shown()[1]), "given")
local a = LT.History()[1]
assert(a.to == "Mario" and (a.c or 0) == 0 and a.k == nil and LT.Balance("Mario") == 50, "no points")
local win = K.WinOf(a.id)
assert(win and win.d.n == "Mario" and win.d.l == "main" and win.d.i == 9101, "the win in the answer's list")
assert(list() == "Luis,Tester,Mario" and K.LastWin("Mario").i == 9101, "Mario to the bottom: " .. list())
-- cancelled: Mario back where he was
assert(LT.Cancel(a.id, "error")); STUB.Advance(1)
assert(list() == "Luis,Mario,Tester" and K.WinOf(a.id) == nil, "back: " .. list())
-- given again and corrected to Luis: the win moves to Luis, at the original's moment
assert(LT.Award(9101, "Mario", { sk = "main" })); STUB.Advance(1)
local again = LT.History()[1]
assert(list() == "Luis,Tester,Mario", "Mario down again: " .. list())
local before = K.WinOf(again.id).d.at
STUB.Advance(5)
local fixed = LT.Correct(again.id, "Luis", "error")
assert(fixed and K.WinOf(again.id) == nil and K.WinOf(fixed) and K.WinOf(fixed).d.n == "Luis" and K.WinOf(fixed).d.at == before, "the win moved, at the same moment")
assert(list() == "Mario,Tester,Luis", "Mario back, Luis down: " .. list())
LS.Close(); STUB.Fire("LOOT_CLOSED")

-- two lists, by master loot: an off-spec win moves only the off-spec list
assert(K.SetRules({ lists = "two" }))
local main0, os0 = list("main"), list("os")
corpse = { 9102 }
local candidates = { "Tester", "Mario", "Luis" }
GetMasterLootCandidate = function(slot, index) return candidates[index] end
GiveMasterLoot = function() end
STUB.Fire("LOOT_OPENED")
sid = LS.session.id
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9102, r = "os" }), "WHISPER", "Luis-Testrealm")
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9102, r = "os" }), "WHISPER", "Mario-Testrealm")
LW.Select(1)
rows = shown()
assert(rows[1].candidate.name == os0:match("^[^,]+") or rows[1].candidate.name == "Luis" or rows[1].candidate.name == "Mario", "off-spec by the off-spec list")
local first = K.Position("Luis", "os") < K.Position("Mario", "os") and "Luis" or "Mario"
assert(rows[1].candidate.name == first, "the higher on the off-spec list first: " .. rows[1].candidate.name)
assert(LW.Give(rows[1]), "master loot from the click")
STUB.Fire("LOOT_SLOT_CLEARED", 1); STUB.Fire("LOOT_CLOSED")
a = LT.History()[1]
assert(a.to == first and a.pf == "ml" and K.WinOf(a.id) and K.WinOf(a.id).d.l == "os", "the hand-over's award, an off-spec win")
assert(list("main") == main0 and list("os") ~= os0 and K.List("os")[3] == first, "only the off-spec list moved: " .. list("os"))
LS.Close()
GetMasterLootCandidate = nil; GiveMasterLoot = nil

-- an award with a cost (a DKP one) is never SK's: cancelling it writes no withdrawal
local paid = LT.Award(9102, "Mario", { cost = 10, ledger = "dkp" })
assert(paid and LT.Cancel(paid, "error") and S.Get("lsk", K.WinId(paid)) == nil and LT.Balance("Mario") == 50, "no SK record for a paid award")

-- the candidate's side: principal, secundario, pasa, with my place
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna1", m = "sk", i = "9101", t = 0 }), "PARTY", "Ana-Testrealm")
local card = LC.Rows()[1]
assert(card.main:IsShown() and card.os:IsShown() and card.pass:IsShown() and not card.bid:IsShown() and not card.minor:IsShown() and not card.bis:IsShown(), "principal, secundario, pasa")
assert(card.main:GetText() == string.format(L.SK_BTN_MAIN, K.Position("Tester", "main")) and card.os:GetText() == string.format(L.SK_BTN_OS, K.Position("Tester", "os")), "my places on the buttons: " .. tostring(card.main:GetText()))
assert(LC.from.text:find(L.LC_MODE_sk, 1, true), "the card says SK")
n = #STUB.sent
card.os.scripts.OnClick(card.os)
local lb = sentAfter(n, "lb", "WHISPER")
assert(#lb == 1 and lb[1].r == "os" and lb[1]._to == "Ana", "off-spec whispered")
assert(LC.Rows()[1].status.text:find(L.EPGP_R_os, 1, true), "the card says secundario")
STUB.Receive("LVLM2", C.Encode("lc", { s = "sAna1" }), "PARTY", "Ana-Testrealm")
print("ok")
