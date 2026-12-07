-- SR+ in the live session (spec 2026-12-07-levelmates-srplus-design, decisions 4 and 7): the master's window puts
-- those who reserved the item first, by their /roll 100 plus the bonus the master works out ("63 + 20 = 83"), the
-- rolls it saw before those it did not ("95?"); a tie on the total is marked "roll again" (tie reroll) or goes to the
-- higher bonus (tie bonus); then reservers without such a roll, then the rest as the mode says, passes last; a second
-- roll keeps the first (and is marked); Give writes who rolled with the bonus (lsu), which spends it when the rules say so; the card
-- shows a reserver "Roll (+20)", rolls once and says the total; an item nobody reserved, and a DKP session, go as always
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4, Sara = 4, Pedro = 4 }; STUB.iAmOfficer = true
for _, n in ipairs({ "Sara", "Pedro" }) do STUB.guildMembers[n] = true end
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SP, LT, LW, LS, LC, LR, EP, S, C, L, R = ns.SrPlus, ns.Loot, ns.LootWindow, ns.LootSession, ns.LootCard, ns.LootRaid, ns.Epgp, ns.Sync, ns.Comm, ns.L, ns.Roster
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
STUB.items[9102] = "|cffa335ee|Hitem:9102::::::::60:::::::|h[Capa]|h|r"; STUB.itemInfo[9102] = { q = 4, il = 66, loc = "INVTYPE_CLOAK" }
local function sentAfter(n, kind, chatType) local out = {}; for i = n + 1, #STUB.sent do local k, f = C.Decode(STUB.sent[i].msg); if k == kind and (not chatType or STUB.sent[i].chatType == chatType) then f._to = STUB.sent[i].target; out[#out + 1] = f end end; return out end
local function shown() local out = {}; for _, r in ipairs(LW.rows) do if r:IsShown() then out[#out + 1] = r end end; return out end
local function names(rows) local t = {}; for _, r in ipairs(rows) do t[#t + 1] = r.candidate.name end; return table.concat(t, ",") end
local function line(name, v, hi) STUB.Fire("CHAT_MSG_SYSTEM", string.format(RANDOM_ROLL_RESULT, name, v, 1, hi)) end
C_PartyInfo = { GetLootMethod = function() return 2 end }; Enum.LootMethod = { Master = 2 }
STUB.inInstance = true; STUB.groupSize = 6
IsInGroup = function() return true end; IsInRaid = function() return false end
for i, n in ipairs({ "Mario", "Ana", "Luis", "Sara", "Pedro" }) do STUB.units["party" .. i] = { name = n } end
GetNumLootItems = function() return 1 end
GetLootSlotLink = function() return STUB.items[9101] end
GetLootSlotInfo = function() return 134400, "x", 1, 0, 4 end
GetMasterLootCandidate = nil; GiveMasterLoot = nil
-- a roll session with SR+; Mario, Luis, Sara, Pedro and I reserved the sword tonight; the history: Mario and I one
-- and two weeks ago (+20), Pedro last week only (+10), Luis and Sara never (+0)
assert(LR.SetRules({ mode = "roll" }) and SP.SetRules({ on = true, bonus = 10, cap = 50, per = "week" }) and LT.OpenReserves())
local W = EP.WeekStart()
local function put(name, k) local pd = "w" .. (W - k * 604800); assert(S.Put("lrh", SP.HistoryId(name, 9101, pd), { n = name, i = 9101, pd = pd })) end
put("Mario", 1); put("Mario", 2); put("Tester", 1); put("Tester", 2); put("Pedro", 1)
for _, n in ipairs({ "Mario", "Luis", "Sara", "Pedro" }) do STUB.Receive("LVLM2", C.Encode("lr", STUB.Rec{ id = "v" .. ns.NameKey(n) .. "9101", i = 9101, v = GetServerTime() }), "GUILD", n .. "-Testrealm") end
assert(LT.Reserve(9101))
assert(SP.Bonus("Mario", 9101) == 20 and SP.Bonus("Pedro", 9101) == 10 and SP.Bonus("Luis", 9101) == 0 and SP.Bonus("Tester", 9101) == 20, "the bonuses")

-- the master's side: Mario 63 and Pedro 73 tie at 83, both seen; Luis says 95 but no line came; Sara rolled 50 (not
-- an SR+ roll); I said nothing; Ana (no reserve) rolled 95
STUB.Fire("LOOT_OPENED")
local sid = LS.session.id
assert(LS.session.mode == "roll", "a roll session, as before: " .. tostring(LS.session.mode))
local function answer(name, r, v, m) STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9101, r = r, v = v or 0, m = m }), "WHISPER", name .. "-Testrealm") end
line("Mario", 63, 100); line("Pedro", 73, 100); line("Sara", 45, 50); line("Ana", 95, 100)
answer("Mario", "roll", 63, 100); answer("Pedro", "roll", 73, 100); answer("Luis", "roll", 95, 100); answer("Sara", "roll", 45, 50); answer("Ana", "roll", 95, 100)
LW.Select(1)
local rows = shown()
assert(names(rows) == "Pedro,Mario,Luis,Sara,Tester,Ana", "reservers by roll + bonus, the seen ones first; then reservers without a 100 roll; then the rest: " .. names(rows))
assert(rows[1].resp.text == string.format(L.SRP_TOTAL, "73", 10, 83) .. " · " .. L.SRP_TIED and rows[2].resp.text == string.format(L.SRP_TOTAL, "63", 20, 83) .. " · " .. L.SRP_TIED, "the numbers, the tie marked: " .. tostring(rows[1].resp.text))
assert(rows[1].candidate.srplus.tied and rows[2].candidate.srplus.tied and not rows[3].candidate.srplus.tied, "Pedro and Mario tied")
assert(LW.voteNote:IsShown() and LW.voteNote.text == string.format(L.SRP_TIE_NOTE, "Pedro, Mario"), "roll again: " .. tostring(LW.voteNote.text))
assert(rows[3].resp.text == string.format(L.SRP_TOTAL, "95?", 0, 95) and rows[3].unseen, "Luis's 95 was not seen: after them")
assert(rows[4].resp.text == string.format(L.LS_ROLL_OF, 45, 50) .. " · " .. string.format(L.SRP_PLUS, 0) and rows[5].resp.text == string.format(L.SRP_PLUS, 20), "no SR+ roll: the bonus beside: " .. tostring(rows[5].resp.text))
assert(rows[6].resp.text == string.format(L.LS_ROLL_OF, 95, 100) and rows[6].candidate.srplus == nil, "Ana as the mode says")
-- a tie to the higher bonus: Mario, no note
assert(SP.SetRules({ tie = "bonus" }))
rows = shown()
assert(names(rows):find("^Mario,Pedro,") and not rows[1].candidate.srplus.tied and not LW.voteNote:IsShown(), "the higher bonus first: " .. names(rows))
-- a second roll keeps the first; a pass goes last
line("Mario", 99, 100); answer("Mario", "roll", 99, 100); answer("Luis", "pass")
rows = shown()
assert(names(rows) == "Mario,Pedro,Sara,Tester,Ana,Luis" and rows[1].resp.text == string.format(L.SRP_TOTAL, "63", 20, 83) .. " " .. string.format(L.LW_ROLLS_N, 2), "Mario keeps 63, marked as rolled twice; Luis passed: " .. names(rows))
-- Mario gets it: his bonus starts again; Give writes who rolled with theirs (the seen 100 rolls of reservers)
assert(LW.Give(rows[1]) and SP.Bonus("Mario", 9101) == 0 and SP.Bonus("Pedro", 9101) == 10, "given to Mario")
assert(S.Get("lsu", SP.UseId("Mario", 9101, sid)) and S.Get("lsu", SP.UseId("Pedro", 9101, sid)), "Mario and Pedro rolled with their bonus")
assert(not S.Get("lsu", SP.UseId("Sara", 9101, sid)) and not S.Get("lsu", SP.UseId("Luis", 9101, sid)) and not S.Get("lsu", SP.UseId("Tester", 9101, sid)), "Sara (a 50), Luis (passed) and I (silent) did not")
assert(SP.SetRules({ spend = true }) and SP.Bonus("Pedro", 9101) == 0 and SP.Bonus("Tester", 9101) == 20, "spent: Pedro's is gone, mine stays")
assert(SP.SetRules({ spend = false, tie = "reroll" }))
LS.Close(); STUB.Fire("LOOT_CLOSED")
-- in DKP SR+ does not decide
assert(LR.SetRules({ mode = "dkp" }))
STUB.Fire("LOOT_OPENED")
LW.Select(1)
for _, r in ipairs(shown()) do assert(r.candidate.srplus == nil, "DKP: no SR+ for " .. r.candidate.name) end
LS.Close(); STUB.Fire("LOOT_CLOSED")
assert(LR.SetRules({ mode = "roll" }))

-- the card: Ana hands out the sword (which I reserved) and a cloak (nobody did)
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna1", m = "roll", i = "9101,9102", b = 1, t = 0 }), "PARTY", "Ana-Testrealm")
local function row(item) for _, r in ipairs(LC.Rows()) do if r.item == item then return r end end end
local sword, cloak = row(9101), row(9102)
assert(sword.srRoll:IsShown() and sword.srRoll:GetText() == string.format(L.SRP_BTN_ROLL, 20) and not sword.roll100:IsShown() and sword.pass:IsShown(), "Roll (+20) and Pass")
assert(cloak.roll100:IsShown() and cloak.roll50:IsShown() and not cloak.srRoll:IsShown(), "the cloak as always")
local n = #STUB.sent
STUB.rolled = nil
sword.srRoll.scripts.OnClick(sword.srRoll)
assert(STUB.rolled and STUB.rolled[1] == 1 and STUB.rolled[2] == 100 and #sentAfter(n, "lb", "WHISPER") == 0, "/roll 100; the answer waits for the number")
sword = row(9101)
assert(not sword.srRoll:IsShown() and sword.status.text == L.LC_ROLLING, "rolling: no second click")
line("Tester", 77, 100)
local lb = sentAfter(n, "lb", "WHISPER")
assert(#lb == 1 and lb[1].r == "roll" and lb[1].v == 77 and lb[1].m == 100 and lb[1]._to == "Ana", "the roll to Ana")
sword = row(9101)
assert(sword.status.text == string.format(L.LC_SENT, string.format(L.SRP_TOTAL, "77", 20, 97)) and not sword.srRoll:IsShown(), "the card says the total: " .. tostring(sword.status.text))
-- once: a click again does not roll; after a pass, the same roll goes again
STUB.rolled = nil
sword.srRoll.scripts.OnClick(sword.srRoll)
sword.pass.scripts.OnClick(sword.pass)
sword = row(9101)
assert(sword.srRoll:IsShown(), "passed: the button is back")
n = #STUB.sent
sword.srRoll.scripts.OnClick(sword.srRoll)
lb = sentAfter(n, "lb", "WHISPER")
assert(STUB.rolled == nil and #lb == 1 and lb[1].r == "roll" and lb[1].v == 77, "the same 77, no new roll")
STUB.Receive("LVLM2", C.Encode("lc", { s = "sAna1" }), "PARTY", "Ana-Testrealm")
-- the council: a reserver rolls too
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna2", m = "council", i = "9101", b = 1, t = 0 }), "PARTY", "Ana-Testrealm")
sword = row(9101)
assert(sword.srRoll:IsShown() and not sword.main:IsShown() and not sword.bis:IsShown(), "council: Roll (+20) and Pass")
STUB.Receive("LVLM2", C.Encode("lc", { s = "sAna2" }), "PARTY", "Ana-Testrealm")
-- SR+ off: as before
assert(SP.SetRules({ on = false }))
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna3", m = "roll", i = "9101", b = 1, t = 0 }), "PARTY", "Ana-Testrealm")
sword = row(9101)
assert(not sword.srRoll:IsShown() and sword.roll100:IsShown(), "off: the roll buttons")
print("ok")
