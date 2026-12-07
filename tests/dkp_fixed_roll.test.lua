-- A fixed DKP price decided by a roll or by the master (spec 2026-12-07, decision 2): with "roll" a click on Main or
-- Off-spec sends the answer and rolls /roll 100, whose number follows as the same answer with v and m = 100; the
-- master's window keeps the groups (who can pay first) and orders each by the roll, highest first, no roll last;
-- with "master" each group goes by name; the answers show their roll
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4, Sara = 4, Pedro = 4 }; STUB.iAmOfficer = true
for _, n in ipairs({ "Sara", "Pedro" }) do STUB.guildMembers[n] = true end
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local DR, LT, LW, LS, LC, LR, C, L, R = ns.DkpRules, ns.Loot, ns.LootWindow, ns.LootSession, ns.LootCard, ns.LootRaid, ns.Comm, ns.L, ns.Roster
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
local function sentAfter(n, kind, chatType) local out = {}; for i = n + 1, #STUB.sent do local k, f = C.Decode(STUB.sent[i].msg); if k == kind and (not chatType or STUB.sent[i].chatType == chatType) then f._to = STUB.sent[i].target; out[#out + 1] = f end end; return out end
local function shown() local out = {}; for _, r in ipairs(LW.rows) do if r:IsShown() then out[#out + 1] = r end end; return out end
local function names(rows) local t = {}; for _, r in ipairs(rows) do t[#t + 1] = r.candidate.name end; return table.concat(t, ",") end
C_PartyInfo = { GetLootMethod = function() return 2 end }; Enum.LootMethod = { Master = 2 }
STUB.inInstance = true; STUB.groupSize = 6
IsInGroup = function() return true end; IsInRaid = function() return false end
for i, n in ipairs({ "Mario", "Ana", "Luis", "Sara", "Pedro" }) do STUB.units["party" .. i] = { name = n } end
GetNumLootItems = function() return 1 end
GetLootSlotLink = function() return STUB.items[9101] end
GetLootSlotInfo = function() return 134400, "x", 1, 0, 4 end
GetMasterLootCandidate = nil; GiveMasterLoot = nil
for name, p in pairs({ Mario = 100, Ana = 60, Luis = 30, Sara = 40, Pedro = 40 }) do LT.Post(name, p, "adj", "inicio") end
assert(LR.SetRules({ mode = "dkp" }) and DR.SetRules({ pricing = "fixed", winner = "roll", osPct = 50 }))

-- the master's side, roll: Ana 90 and Mario 40 can pay; Luis rolled 99 but has 30; off-spec Pedro rolled 10, Sara has no roll yet
local n = #STUB.sent
STUB.Fire("LOOT_OPENED")
local sid = LS.session.id
local ls = sentAfter(n, "ls", "PARTY")
assert(ls[#ls].m == "dkpfix" and ls[#ls].b == 1050 and LS.session.winner == "roll", "roll and 50% in b: " .. tostring(ls[#ls].b))
local function answer(name, r, v) STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9101, r = r, v = v or 0, m = v and 100 or nil }), "WHISPER", name .. "-Testrealm") end
-- the master saw their roll lines (verified rolls, spec 2026-12-07 block 3)
for name, v in pairs({ Mario = 40, Ana = 90, Luis = 99, Pedro = 10 }) do STUB.Fire("CHAT_MSG_SYSTEM", string.format(RANDOM_ROLL_RESULT, name, v, 1, 100)) end
answer("Mario", "main", 40); answer("Ana", "main", 90); answer("Luis", "main", 99); answer("Pedro", "os", 10); answer("Sara", "os")
LW.Select(1)
local rows = shown()
assert(names(rows) == "Ana,Mario,Luis,Pedro,Sara,Tester", "by the roll within each group: " .. names(rows))
assert(rows[1].resp.text == L.EPGP_R_main .. " · " .. string.format(L.LS_ROLL_OF, 90, 100) and rows[5].resp.text == L.EPGP_R_os, "the roll beside the answer: " .. tostring(rows[1].resp.text))
assert(rows[3].cantPay and not rows[1].cantPay and rows[1].cost:GetText() == "56" and rows[4].cost:GetText() == "28", "Luis cannot pay; the costs")
assert(LW.Give(rows[1]) and LT.Balance("Ana") == 4, "Ana gets it for 56")
LS.Close(); STUB.Fire("LOOT_CLOSED")

-- the master decides: the groups stay, each by name
assert(DR.SetRules({ winner = "master" }))
n = #STUB.sent
STUB.Fire("LOOT_OPENED")
sid = LS.session.id
ls = sentAfter(n, "ls", "PARTY")
assert(ls[#ls].b == 2050 and LS.session.winner == "master", "master in b")
answer("Mario", "main"); answer("Ana", "main"); answer("Luis", "main"); answer("Sara", "os"); answer("Pedro", "os")
LW.Select(1)
rows = shown()
assert(names(rows) == "Mario,Ana,Luis,Pedro,Sara,Tester", "Ana has 4 now and joins Luis among those who cannot pay; by name within each group: " .. names(rows))
assert(not rows[1].cantPay and rows[2].cantPay and rows[3].cantPay and not rows[4].cantPay, "Ana and Luis in grey")
LS.Close(); STUB.Fire("LOOT_CLOSED")

-- the candidate's side: with "roll", the click answers and rolls; the number follows
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna1", m = "dkpfix", i = "9101", b = 1050, t = 0 }), "PARTY", "Ana-Testrealm")
local card = LC.Rows()[1]
n = #STUB.sent
STUB.rolled = nil
card.main.scripts.OnClick(card.main)
local lb = sentAfter(n, "lb", "WHISPER")
assert(#lb == 1 and lb[1].r == "main" and lb[1].m == nil and STUB.rolled and STUB.rolled[1] == 1 and STUB.rolled[2] == 100, "main sent at once, and /roll 100")
STUB.Fire("CHAT_MSG_SYSTEM", string.format(RANDOM_ROLL_RESULT, "Tester", 77, 1, 100))
lb = sentAfter(n, "lb", "WHISPER")
assert(#lb == 2 and lb[2].r == "main" and lb[2].v == 77 and lb[2].m == 100 and lb[2]._to == "Ana", "then main with the roll")
assert(LC.Rows()[1].status.text:find(string.format(L.LS_ROLL_OF, 77, 100), 1, true), "the card says the roll: " .. tostring(LC.Rows()[1].status.text))
STUB.Receive("LVLM2", C.Encode("lc", { s = "sAna1" }), "PARTY", "Ana-Testrealm")
-- with "master" no roll
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna2", m = "dkpfix", i = "9101", b = 2050, t = 0 }), "PARTY", "Ana-Testrealm")
card = LC.Rows()[1]
STUB.rolled = nil
n = #STUB.sent
card.main.scripts.OnClick(card.main)
assert(#sentAfter(n, "lb", "WHISPER") == 1 and STUB.rolled == nil, "the master decides: no roll")
print("ok")
