-- An SR+ tie, rolled again (spec 2026-12-07-levelmates-srplus-design, decision 4): with tie "reroll" the reservers
-- tied at the top are marked, and each one's next /roll 100 line after the tie was marked is their tie-break roll
-- ("tie-break: 55"); the tied are ordered by it; while one of them has not rolled it, or it ties too (another round),
-- they stay marked, no winner picked. A line from before the tie, from someone not tied, or with tie "bonus" is no
-- tie-break (it counts as one more roll); the master's own answer lines are their items' own
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4, Pedro = 4 }; STUB.iAmOfficer = true
STUB.guildMembers.Pedro = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SP, LT, LW, LS, LR, EP, S, C, L, R = ns.SrPlus, ns.Loot, ns.LootWindow, ns.LootSession, ns.LootRaid, ns.Epgp, ns.Sync, ns.Comm, ns.L, ns.Roster
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
STUB.items[9102] = "|cffa335ee|Hitem:9102::::::::60:::::::|h[Capa]|h|r"; STUB.itemInfo[9102] = { q = 4, il = 66, loc = "INVTYPE_CLOAK" }
local function shown() local out = {}; for _, r in ipairs(LW.rows) do if r:IsShown() then out[#out + 1] = r end end; return out end
local function names(rows) local t = {}; for _, r in ipairs(rows) do t[#t + 1] = r.candidate.name end; return table.concat(t, ",") end
local function line(name, v, hi) STUB.Fire("CHAT_MSG_SYSTEM", string.format(RANDOM_ROLL_RESULT, name, v, 1, hi or 100)) end
C_PartyInfo = { GetLootMethod = function() return 2 end }; Enum.LootMethod = { Master = 2 }
STUB.inInstance = true; STUB.groupSize = 5
IsInGroup = function() return true end; IsInRaid = function() return false end
for i, n in ipairs({ "Mario", "Ana", "Luis", "Pedro" }) do STUB.units["party" .. i] = { name = n } end
GetNumLootItems = function() return 2 end
GetLootSlotLink = function(i) return STUB.items[9100 + i] end
GetLootSlotInfo = function() return 134400, "x", 1, 0, 4 end
GetMasterLootCandidate = nil; GiveMasterLoot = nil
assert(LR.SetRules({ mode = "roll" }) and SP.SetRules({ on = true, bonus = 10, cap = 50, per = "week", tie = "reroll" }) and LT.OpenReserves())
local W = EP.WeekStart()
local function put(name, k) local pd = "w" .. (W - k * 604800); assert(S.Put("lrh", SP.HistoryId(name, 9101, pd), { n = name, i = 9101, pd = pd })) end
put("Mario", 1); put("Mario", 2); put("Pedro", 1)
for _, n in ipairs({ "Mario", "Luis", "Pedro" }) do
	for _, item in ipairs({ 9101, 9102 }) do STUB.Receive("LVLM2", C.Encode("lr", STUB.Rec{ id = "v" .. ns.NameKey(n) .. item, i = item, v = GetServerTime() }), "GUILD", n .. "-Testrealm") end
end
STUB.Advance(5)
STUB.Fire("LOOT_OPENED")
local sid = LS.session.id
local function answer(name, v, item) STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = item or 9101, r = "roll", v = v, m = 100 }), "WHISPER", name .. "-Testrealm") end
-- Pedro 73 + 10, then he rolls again (12) before Mario answers; Mario 63 + 20: tied at 83; Luis 50
line("Pedro", 73); answer("Pedro", 73)
line("Pedro", 12)
line("Mario", 63); answer("Mario", 63)
line("Luis", 50); answer("Luis", 50)
LW.Select(1)
local rows = shown()
assert(names(rows):find("^Pedro,Mario,Luis") and rows[1].candidate.srplus.tied and rows[2].candidate.srplus.tied, "tied: " .. names(rows))
assert(LS.session.ties[9101] and LS.session.ties[9101].names.Pedro and LS.session.ties[9101].names.Mario, "the tie is marked")
assert(not LS.session.ties[9101].tb.Pedro, "Pedro's 12 came before the tie: no tie-break")
-- Pedro rolls his tie-break, 55: shown; still tied while Mario has not rolled (no winner yet)
line("Pedro", 55)
rows = shown()
assert(rows[1].candidate.name == "Pedro" and rows[1].resp.text:find(string.format(L.SRP_TIEBREAK, "55"), 1, true), "Pedro's tie-break: " .. tostring(rows[1].resp.text))
assert(rows[1].candidate.srplus.tied and rows[2].candidate.srplus.tied and LW.voteNote:IsShown(), "no automatic win before Mario rolls")
-- someone not tied rolls: no tie-break, one more roll
line("Luis", 99)
assert(not LS.session.ties[9101].tb.Luis and LS.RollCount(9101, "Luis") == 2, "Luis is not tied")
-- Mario rolls 70: he wins the tie, no mark, no note
line("Mario", 70)
rows = shown()
assert(names(rows):find("^Mario,Pedro,Luis") and not rows[1].candidate.srplus.tied and not rows[2].candidate.srplus.tied and not LW.voteNote:IsShown(), "Mario's 70 beats 55: " .. names(rows))
assert(rows[1].resp.text == string.format(L.SRP_TOTAL, "63", 20, 83) .. " · " .. string.format(L.SRP_TIEBREAK, "70"), "his words: " .. tostring(rows[1].resp.text))
assert(LS.RollCount(9101, "Mario") == 1 and LS.RollCount(9101, "Pedro") == 2, "tie-breaks are not extra rolls (Pedro's 12 is)")
-- a later roll of theirs is no new tie-break
line("Pedro", 100)
assert(#LS.session.ties[9101].tb.Pedro == 1 and shown()[1].candidate.name == "Mario", "settled")

-- the cloak, in a new session (in that one Pedro's extra 12 would be his first line for the cloak too): nobody has a
-- bonus; Mario 40 and Pedro 40 tie; their tie-breaks tie too (30, 30): another round; then 10 and 20: Pedro
LS.Close(); STUB.Fire("LOOT_CLOSED")
STUB.Fire("LOOT_OPENED")
sid = LS.session.id
line("Mario", 40); answer("Mario", 40, 9102)
line("Pedro", 40); answer("Pedro", 40, 9102)
LW.Select(2)
assert(shown()[1].candidate.srplus.tied and LS.session.ties[9102].round == 1, "tied on the cloak")
line("Mario", 30); line("Pedro", 30)
rows = shown()
assert(LS.session.ties[9102].round == 2 and rows[1].candidate.srplus.tied and rows[2].candidate.srplus.tied, "tied again: another round")
line("Mario", 10)
assert(shown()[1].candidate.srplus.tied, "Pedro has not rolled the second round")
line("Pedro", 20)
rows = shown()
assert(names(rows):find("^Pedro,Mario") and not rows[1].candidate.srplus.tied, "Pedro wins the second round: " .. names(rows))
assert(rows[1].resp.text:find(string.format(L.SRP_TIEBREAK, "30, 20"), 1, true), "both rounds shown: " .. tostring(rows[1].resp.text))
LS.Close(); STUB.Fire("LOOT_CLOSED")

-- tie "bonus": no tie-break is taken
assert(SP.SetRules({ tie = "bonus" }))
STUB.Fire("LOOT_OPENED")
sid = LS.session.id
line("Mario", 40); answer("Mario", 40, 9102)
line("Pedro", 40); answer("Pedro", 40, 9102)
line("Mario", 90)
assert(not (LS.session.ties and LS.session.ties[9102]) and LS.RollCount(9102, "Mario") == 2, "tie bonus: no tie, Mario's 90 is one more roll")
-- my own rolls as the master, one for each item from the card: each line is its item's, none counts twice
assert(LS.StartRoll(9101, 100)); line("Tester", 30)
assert(LS.StartRoll(9102, 100)); line("Tester", 60)
assert(LS.session.responses[9101].Tester.v == 30 and LS.session.responses[9102].Tester.v == 60, "my two answers")
assert(LS.RollCount(9101, "Tester") == 1 and LS.RollCount(9102, "Tester") == 1, "one roll each: " .. LS.RollCount(9101, "Tester") .. "/" .. LS.RollCount(9102, "Tester"))
LS.Close(); STUB.Fire("LOOT_CLOSED")
print("ok")
