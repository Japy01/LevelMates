-- Verified rolls (spec 2026-12-07-levelmates-srplus-design, decision 7): the master's client keeps the game's roll
-- lines it sees while its session runs; for each name, item and range only the first line seen after the item was
-- offered counts (and no later than a minute after the first answer for it); a roll answer is verified only when its
-- number is that line's. A re-answer is checked against the same line and never moves the window, so rolling until a
-- better number comes, or answering first and rolling until the line matches, is not verified; more lines after it are
-- counted ("×3", with a tooltip). An unverified roll still shows, marked "63?" with a tooltip, and ranks after the
-- verified ones of its group: in a roll session and at a fixed DKP price decided by a roll. No message changes.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4, Sara = 4, Pedro = 4 }; STUB.iAmOfficer = true
for _, n in ipairs({ "Sara", "Pedro" }) do STUB.guildMembers[n] = true end
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local LT, LW, LS, LR, DR, C, L, R = ns.Loot, ns.LootWindow, ns.LootSession, ns.LootRaid, ns.DkpRules, ns.Comm, ns.L, ns.Roster
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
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
assert(LR.SetRules({ mode = "roll" }))
-- Pedro's line comes before the item is offered; Mario's comes before his answer; Luis says 99 with no line; Ana's
-- line is a /roll 50; Sara answers first and her line follows
line("Pedro", 55, 100)
STUB.Fire("LOOT_OPENED")
local sid = LS.session.id
local function answer(name, r, v, m, item) STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = item or 9101, r = r, v = v or 0, m = m }), "WHISPER", name .. "-Testrealm") end
STUB.Advance(70)
line("Mario", 63, 100); answer("Mario", "roll", 63, 100)
answer("Luis", "roll", 99, 100)
line("Ana", 40, 50); answer("Ana", "roll", 40, 100)
answer("Pedro", "roll", 55, 100)
answer("Sara", "roll", 70, 100); STUB.Advance(5); line("Sara", 70, 100)
LW.Select(1)
local rows = shown()
assert(names(rows) == "Sara,Mario,Luis,Pedro,Ana,Tester", "verified first, then the unverified by their numbers: " .. names(rows))
local s = LS.session.responses[9101]
assert(s.Mario.ok == true and s.Sara.ok == true and s.Luis.ok == false and s.Ana.ok == false and s.Pedro.ok == false, "verified: Mario and Sara")
assert(rows[2].resp.text == string.format(L.LS_ROLL_OF, 63, 100) and rows[3].resp.text == string.format(L.LS_ROLL_UNSEEN, 99, 100), "the mark: " .. tostring(rows[3].resp.text))
assert(rows[3].unseen and not rows[1].unseen, "marked rows")
GameTooltip.lines = {}
rows[3].respTip.scripts.OnEnter(rows[3].respTip)
assert(table.concat(GameTooltip.lines, " ") == L.LW_ROLL_UNSEEN_TIP, "the tooltip says why")
GameTooltip.lines = {}
rows[1].respTip.scripts.OnEnter(rows[1].respTip)
assert(#GameTooltip.lines == 0, "no tooltip on a verified roll")
-- a re-answer is checked against the same first line: the same 63 stays verified; Mario rolls again, 97, and answers
-- it: not verified, and his answer is marked as rolled twice
answer("Mario", "roll", 63, 100)
assert(LS.session.responses[9101].Mario.ok == true, "the same roll again: still his first line")
line("Mario", 97, 100); answer("Mario", "roll", 97, 100)
assert(LS.session.responses[9101].Mario.ok == false and LS.RollCount(9101, "Mario") == 2, "a second roll's number is not verified")
rows = shown()
local mario
for _, r in ipairs(rows) do if r.candidate.name == "Mario" then mario = r end end
assert(mario.resp.text == string.format(L.LS_ROLL_UNSEEN, 97, 100) .. " " .. string.format(L.LW_ROLLS_N, 2) and mario.multi, "marked ×2: " .. tostring(mario.resp.text))
GameTooltip.lines = {}
mario.respTip.scripts.OnEnter(mario.respTip)
assert(table.concat(GameTooltip.lines, " ") == L.LW_ROLL_UNSEEN_TIP .. " " .. L.LW_ROLL_MULTI_TIP, "the tooltip says both")
-- best of three: Luis rolls 20, 97 and 41, then answers 97: only the 20 counts
LS.session.responses[9101].Luis = nil
line("Luis", 20, 100); line("Luis", 97, 100); line("Luis", 41, 100)
answer("Luis", "roll", 97, 100)
assert(LS.session.responses[9101].Luis.ok == false and LS.RollCount(9101, "Luis") == 3, "the best of three is not verified")
-- a forged answer, then rolled until the line matches, re-answering on the way: the window is the first answer's
answer("Pedro", "roll", 100, 100)
STUB.Advance(50); answer("Pedro", "roll", 100, 100); STUB.Advance(50); line("Pedro", 100, 100)
assert(LS.session.responses[9101].Pedro.ok ~= true, "forged, then matched later: not verified")
answer("Pedro", "roll", 100, 100)
assert(LS.session.responses[9101].Pedro.ok ~= true, "nor by answering again after the line")
-- an item added later: a line seen before it was offered does not verify an answer for it
STUB.items[9102] = "|cffa335ee|Hitem:9102::::::::60:::::::|h[Capa]|h|r"; STUB.itemInfo[9102] = { q = 4, il = 66, loc = "INVTYPE_CLOAK" }
line("Sara", 33, 100)
assert(LS.Open({ { id = 9102 } }) == sid)
answer("Sara", "roll", 33, 100, 9102)
assert(LS.session.responses[9102].Sara.ok == false, "her line came before the cloak was offered")
line("Sara", 12, 100)
assert(LS.session.responses[9102].Sara.ok == false, "the first line after the offer is 12, not her 33")
-- one line, one item: Ana's line taken by the sword does not verify the cloak
line("Ana", 88, 100); answer("Ana", "roll", 88, 100)
assert(LS.session.responses[9101].Ana.ok == false, "the sword: her first answer of that range was long before this line")
answer("Ana", "roll", 88, 100, 9102)
assert(LS.session.responses[9102].Ana.ok == true, "88 came after the cloak was offered and no item took it yet")
LS.Close(); STUB.Fire("LOOT_CLOSED")

-- a fixed DKP price decided by a roll: both can pay; Ana's 90 was never seen, Mario's 40 was
for name, p in pairs({ Mario = 100, Ana = 100 }) do LT.Post(name, p, "adj", "inicio") end
assert(LR.SetRules({ mode = "dkp" }) and DR.SetRules({ pricing = "fixed", winner = "roll", osPct = 50 }))
STUB.Fire("LOOT_OPENED")
sid = LS.session.id
answer("Mario", "main"); answer("Ana", "main")
line("Mario", 40, 100); answer("Mario", "main", 40, 100)
answer("Ana", "main", 90, 100)
LW.Select(1)
rows = shown()
assert(names(rows):find("^Mario,Ana"), "the verified roll first: " .. names(rows))
assert(rows[2].resp.text == L.EPGP_R_main .. " · " .. string.format(L.LS_ROLL_UNSEEN, 90, 100), "marked beside the answer: " .. tostring(rows[2].resp.text))
print("ok")
