-- A fixed DKP price decided by a roll (spec 2026-12-07, decision 2; final review fixes 1 and 2): the roll a click
-- starts belongs to the item clicked, even when the card re-orders its rows on the answer; each item waits for its
-- own roll (two quick answers do not share one); my first roll on an item is mine for the session (Main again or
-- Off-spec reuses it, no new /roll), and the master keeps each name's first roll on each item whatever comes later
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local DR, LT, LW, LS, LC, LR, C, R = ns.DkpRules, ns.Loot, ns.LootWindow, ns.LootSession, ns.LootCard, ns.LootRaid, ns.Comm, ns.Roster
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
STUB.items[9102] = "|cffa335ee|Hitem:9102::::::::60:::::::|h[Yelmo]|h|r"; STUB.itemInfo[9102] = { q = 4, il = 66, loc = "INVTYPE_HEAD" }
local function sentAfter(n, kind, chatType) local out = {}; for i = n + 1, #STUB.sent do local k, f = C.Decode(STUB.sent[i].msg); if k == kind and (not chatType or STUB.sent[i].chatType == chatType) then f._to = STUB.sent[i].target; out[#out + 1] = f end end; return out end
local function rowOf(item) for _, r in ipairs(LC.Rows()) do if r.item == item then return r end end end
local function click(item, key) local r = rowOf(item); r[key].scripts.OnClick(r[key]) end
local function roll(v) STUB.Fire("CHAT_MSG_SYSTEM", string.format(RANDOM_ROLL_RESULT, "Tester", v, 1, 100)) end
IsInGroup = function() return true end; IsInRaid = function() return false end
STUB.units.party1 = { name = "Ana" }; STUB.units.party2 = { name = "Mario" }

-- fix 1: Main on the first of two items; the answer moves that item down the card, the roll is still the first's
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna1", m = "dkpfix", i = "9101,9102", b = 1050, t = 0 }), "PARTY", "Ana-Testrealm")
assert(LC.Rows()[1].item == 9101 and LC.Rows()[2].item == 9102, "two items, the first on top")
local n = #STUB.sent
STUB.rolled = nil
LC.Rows()[1].main.scripts.OnClick(LC.Rows()[1].main)
assert(STUB.rolled and STUB.rolled[2] == 100, "/roll 100")
assert(LC.Rows()[1].item == 9102, "the answered item went down the card")
roll(77)
local lb = sentAfter(n, "lb", "WHISPER")
assert(#lb == 2 and lb[1].i == 9101 and lb[2].i == 9101 and lb[2].r == "main" and lb[2].v == 77 and lb[2].m == 100, "main and its roll for the first item only: " .. #lb .. " " .. tostring(lb[2] and lb[2].i))
assert(LS.offer.mine[9102] == nil, "the second item got nothing")

-- fix 2: Off-spec, or Main after a pass, reuses the first roll: no new /roll
n = #STUB.sent
STUB.rolled = nil
click(9101, "os")
lb = sentAfter(n, "lb", "WHISPER")
assert(STUB.rolled == nil and #lb == 1 and lb[1].i == 9101 and lb[1].r == "os" and lb[1].v == 77 and lb[1].m == 100, "off-spec with the first roll, no new roll")
click(9101, "pass"); click(9101, "main")
lb = sentAfter(n, "lb", "WHISPER")
assert(STUB.rolled == nil and lb[#lb].r == "main" and lb[#lb].v == 77 and lb[#lb].m == 100, "main again after a pass: the same roll")
-- two quick answers: each item waits for its own roll, in the order they were clicked
STUB.Receive("LVLM2", C.Encode("lc", { s = "sAna1" }), "PARTY", "Ana-Testrealm")
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna2", m = "dkpfix", i = "9101,9102", b = 1050, t = 0 }), "PARTY", "Ana-Testrealm")
n = #STUB.sent
click(9101, "main"); click(9102, "os")
assert(LS.RollPending(9101) and LS.RollPending(9102), "both rolls pending")
roll(40); roll(60)
lb = sentAfter(n, "lb", "WHISPER")
local got = {}
for _, f in ipairs(lb) do if f.m then got[f.i] = f.r .. f.v end end
assert(got[9101] == "main40" and got[9102] == "os60", "each its own roll: " .. tostring(got[9101]) .. " " .. tostring(got[9102]))
assert(not LS.RollPending(9101) and not LS.RollPending(9102), "nothing pending")
-- a change of mind before the roll line: one roll, and it goes with the last answer
STUB.Receive("LVLM2", C.Encode("lc", { s = "sAna2" }), "PARTY", "Ana-Testrealm")
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna3", m = "dkpfix", i = "9101", b = 1050, t = 0 }), "PARTY", "Ana-Testrealm")
n = #STUB.sent
STUB.rolled = nil
click(9101, "main")
STUB.rolled = nil
click(9101, "os")
assert(STUB.rolled == nil, "no second roll while the first is pending")
roll(12)
lb = sentAfter(n, "lb", "WHISPER")
assert(#lb == 3 and lb[3].r == "os" and lb[3].v == 12 and lb[3].m == 100, "the roll goes with off-spec")
STUB.Receive("LVLM2", C.Encode("lc", { s = "sAna3" }), "PARTY", "Ana-Testrealm")

-- the master's side: the first roll per name and item stays
LT.Post("Mario", 100, "adj", "inicio")
assert(LR.SetRules({ mode = "dkp" }) and DR.SetRules({ pricing = "fixed", winner = "roll", osPct = 50 }))
C_PartyInfo = { GetLootMethod = function() return 2 end }; Enum.LootMethod = { Master = 2 }
STUB.inInstance = true; STUB.groupSize = 3
GetNumLootItems = function() return 1 end
GetLootSlotLink = function() return STUB.items[9101] end
GetLootSlotInfo = function() return 134400, "x", 1, 0, 4 end
GetMasterLootCandidate = nil; GiveMasterLoot = nil
STUB.Fire("LOOT_OPENED")
local s = LS.session
assert(s and s.mode == "dkpfix", "a dkpfix session")
local function answer(r, v, m) STUB.Receive("LVLM2", C.Encode("lb", { s = s.id, i = 9101, r = r, v = v or 0, m = m }), "WHISPER", "Mario-Testrealm") end
local function mario() return LS.session.responses[9101]["Mario"] end
answer("main"); answer("main", 40, 100)
assert(mario().r == "main" and mario().v == 40 and mario().m == 100, "Mario's first roll")
answer("os", 95, 100)
assert(mario().r == "os" and mario().v == 40 and mario().m == 100, "off-spec now, the first roll kept: " .. tostring(mario().v))
answer("pass"); answer("main", 99, 100)
assert(mario().r == "main" and mario().v == 40, "pass and back: still the first roll")
answer("main")
assert(mario().v == 40 and mario().m == 100, "an answer without a roll keeps it too")
-- my own answers as the master: the same
click(9101, "main")
STUB.Fire("CHAT_MSG_SYSTEM", string.format(RANDOM_ROLL_RESULT, "Tester", 55, 1, 100))
assert(LS.session.responses[9101]["Tester"].v == 55, "my roll")
STUB.rolled = nil
click(9101, "os")
assert(STUB.rolled == nil and LS.session.responses[9101]["Tester"].r == "os" and LS.session.responses[9101]["Tester"].v == 55, "off-spec, my first roll")
print("ok")
