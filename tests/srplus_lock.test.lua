-- SR+'s lock and who counts as a reserver (spec 2026-12-07-levelmates-srplus-design, decision 2): the history at the
-- lock is written only for those in the group (a lock away from a group writes none); the lock's time is shared (llk,
-- the earliest an officer knows: a copy with an earlier time replaces a later one, never the other way); SR+ counts
-- only reserves within the person's limit and made by the lock, and an officer who locks late goes by the shared
-- time. A reserve after the lock still shows as a reserve but gets no SR+ priority, no "Roll (+N)", no bonus in the
-- Reserves view and none in the tooltip
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4, Sara = 4, Pedro = 4 }; STUB.iAmOfficer = true
for _, n in ipairs({ "Sara", "Pedro" }) do STUB.guildMembers[n] = true end
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SP, LT, LS, LW, LC, LR, EP, S, B, C, L, R = ns.SrPlus, ns.Loot, ns.LootSession, ns.LootWindow, ns.LootCard, ns.LootRaid, ns.Epgp, ns.Sync, ns.Board, ns.Comm, ns.L, ns.Roster
R.InvalidateGuildRoster()
STUB.items[9001] = "|cffa335ee|Hitem:9001::::::::60:::::::|h[Casco]|h|r"; STUB.itemInfo[9001] = { q = 4, il = 66, loc = "INVTYPE_HEAD" }
local grouped = false
IsInGroup = function() return grouped end; IsInRaid = function() return false end
for i, n in ipairs({ "Mario", "Ana", "Sara" }) do STUB.units["party" .. i] = { name = n } end
local function lr(name, item) STUB.Receive("LVLM2", C.Encode("lr", STUB.Rec{ id = "v" .. ns.NameKey(name) .. item, i = item, v = GetServerTime() }), "GUILD", name .. "-Testrealm") end
local function names(t) return table.concat(t, ",") end
assert(LR.SetRules({ mode = "roll" }) and SP.SetRules({ on = true, bonus = 10, per = "round" }))

-- a round closed away from a group: locked, nothing written
assert(LT.OpenReserves())
lr("Mario", 9001)
STUB.Advance(5)
assert(LT.CloseReserves() and #S.List("lrh") == 0, "a close outside a group writes no history")

-- in a group: Mario (in it) and Luis (not) reserve the helmet before the lock; Mario's third item is past the limit
STUB.Advance(5); assert(LT.OpenReserves())
local round = S.Get("lro", "round").v
local pd = "r" .. round
grouped = true; STUB.groupSize = 4
lr("Mario", 9001); lr("Luis", 9001); STUB.Advance(1); lr("Mario", 9002); STUB.Advance(1); lr("Mario", 9003)
assert(names(SP.Reservers(9001)) == "Luis,Mario" and SP.LockAt() == nil, "before the lock every reserve within the limit counts")
assert(names(SP.Reservers(9003)) == "", "past the limit: never")
STUB.Advance(5)
local lockAt = GetServerTime()
assert(LS.Open({ { id = 9001 } }))
assert(S.Get("lrh", SP.HistoryId("Mario", 9001, pd)) and not S.Get("lrh", SP.HistoryId("Luis", 9001, pd)), "only those in the group: Mario, not Luis")
assert(S.Get("lrh", SP.HistoryId("Sara", 0, pd)) and S.Get("lrh", SP.HistoryId("Ana", 0, pd)), "in the group with none: item 0")
local lock = S.Get("llk", SP.LockId(round))
assert(lock and lock.d.at == lockAt and lock.d.r == round and SP.LockAt() == lockAt, "the lock's time, shared")
assert(SP.LockId(round):match("^k%x+$") and #SP.LockId(round) == 17, "a deterministic id")
LS.Close()
-- after the lock: Sara reserves the helmet; it shows as a reserve, but SR+ does not count it
STUB.Advance(10)
lr("Sara", 9001)
assert(names(LT.ReservedBy(9001)) == "Luis,Mario,Sara" and names(SP.Reservers(9001)) == "Luis,Mario", "a reserve after the lock: shown, not counted")
-- and mine too: no Roll (+N) on my card, a plain roll; no tooltip line
assert(LT.Reserve(9001))
local past = "r" .. (round - 1000)
assert(S.Put("lrh", SP.HistoryId("Tester", 9001, past), { n = "Tester", i = 9001, pd = past }) and SP.Bonus("Tester", 9001) == 10)
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna1", m = "roll", i = "9001", b = 1, t = 0 }), "PARTY", "Ana-Testrealm")
local row
for _, r in ipairs(LC.Rows()) do if r.item == 9001 then row = r end end
assert(row and not row.srRoll:IsShown() and row.roll100:IsShown(), "my late reserve rolls as everyone does")
GameTooltip.lines = {}; STUB.TooltipPost(Enum.TooltipDataType.Item, GameTooltip, { id = 9001 })
assert(not table.concat(GameTooltip.lines, "\n"):find("SR+", 1, true), "no bonus line on a late reserve")
STUB.Receive("LVLM2", C.Encode("lc", { s = "sAna1" }), "PARTY", "Ana-Testrealm")
-- the Reserves view: Mario's bonus, nothing for Sara's or mine
assert(S.Put("lrh", SP.HistoryId("Sara", 9001, past), { n = "Sara", i = 9001, pd = past }) and S.Put("lrh", SP.HistoryId("Mario", 9001, past), { n = "Mario", i = 9001, pd = past }))
B.Toggle(); B.ShowTab("loot"); B.lootView = "reserves"; B.Refresh()
local col = {}
for _, r in ipairs(B.rows) do if r.button:IsShown() and r.zone.text:find("Casco", 1, true) then col[r.name.text] = r.level.text end end
assert(col.Mario == "+10" and col.Sara == "" and col.Tester == "", "the column: " .. tostring(col.Mario) .. "/" .. tostring(col.Sara) .. "/" .. tostring(col.Tester))
-- the master's window: Sara's 100 roll is an ordinary roll, after the reservers
C_PartyInfo = { GetLootMethod = function() return 2 end }; Enum.LootMethod = { Master = 2 }
GetNumLootItems = function() return 1 end
GetLootSlotLink = function() return STUB.items[9001] end
GetLootSlotInfo = function() return 134400, "x", 1, 0, 4 end
GetMasterLootCandidate = nil; GiveMasterLoot = nil
STUB.Fire("LOOT_OPENED")
local sid = LS.session.id
STUB.Fire("CHAT_MSG_SYSTEM", string.format(RANDOM_ROLL_RESULT, "Sara", 99, 1, 100))
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9001, r = "roll", v = 99, m = 100 }), "WHISPER", "Sara-Testrealm")
LW.Select(1)
local shown = {}
for _, r in ipairs(LW.rows) do if r:IsShown() then shown[#shown + 1] = r.candidate end end
assert(shown[1].name == "Mario" and shown[1].srplus, "the reserver first: " .. shown[1].name)
local sara
for _, c in ipairs(shown) do if c.name == "Sara" then sara = c end end
assert(sara and sara.srplus == nil, "Sara's late reserve: no SR+")
LS.Close(); STUB.Fire("LOOT_CLOSED")

-- the shared lock converges on the earliest: Ana's earlier time with an older revision is written again here
local id = SP.LockId(round)
local mine = S.Get("llk", id)
STUB.Receive("LVLM2", C.Encode("llk", STUB.Rec{ id = id, at = lockAt - 30, r = round, v = mine.v - 5 }), "GUILD", "Ana-Testrealm")
assert(S.Get("llk", id).d.at == lockAt - 30 and S.Get("llk", id).v > mine.v, "an earlier lock, written again with a newer revision")
local v = S.Get("llk", id).v
STUB.Receive("LVLM2", C.Encode("llk", STUB.Rec{ id = id, at = lockAt + 60, r = round, v = v + 10 }), "GUILD", "Ana-Testrealm")
assert(S.Get("llk", id).d.at == lockAt - 30, "a later one never replaces it")
STUB.Receive("LVLM2", C.Encode("llk", STUB.Rec{ id = id, at = lockAt - 90, r = round, v = v + 20 }), "GUILD", "Mario-Testrealm")
assert(S.Get("llk", id).d.at == lockAt - 30, "a member's is refused")
STUB.Receive("LVLM2", C.Encode("llk", STUB.Rec{ id = "k0123456789abcdef", at = 5, r = round }), "GUILD", "Ana-Testrealm")
assert(S.Get("llk", "k0123456789abcdef") == nil, "an id that is not its round's")
assert(LT.CloseReserves())

-- a late lock: Ana locked the round (her llk reached me) after her reserve and before Pedro's; I lock later, by her time
STUB.Advance(5); assert(LT.OpenReserves())
round = S.Get("lro", "round").v; pd = "r" .. round
STUB.units.party3 = { name = "Pedro" }
lr("Ana", 9004)
STUB.Advance(5)
local anaAt = GetServerTime()
STUB.Receive("LVLM2", C.Encode("llk", STUB.Rec{ id = SP.LockId(round), at = anaAt, r = round }), "GUILD", "Ana-Testrealm")
STUB.Advance(5)
lr("Pedro", 9004)
STUB.Advance(20)
assert(SP.LockAt() == anaAt and names(SP.Reservers(9004)) == "Ana", "the shared time decides, before I lock: " .. names(SP.Reservers(9004)))
assert(SP.Lock() and S.Get("lrh", SP.HistoryId("Ana", 9004, pd)) and not S.Get("lrh", SP.HistoryId("Pedro", 9004, pd)), "my late lock: by Ana's time, Pedro's reserve is not written")
assert(S.Get("lrh", SP.HistoryId("Pedro", 0, pd)), "Pedro was there, with nothing that counts")
assert(S.Get("llk", SP.LockId(round)).d.at == anaAt, "her time stays")
-- a member's client goes by when it saw the lock
assert(LT.CloseReserves())
STUB.Advance(5); assert(LT.OpenReserves())
STUB.guildRoles.Tester = 4; STUB.iAmOfficer = false; R.InvalidateGuildRoster()
lr("Ana", 9005)
STUB.Advance(5)
local seenAt = GetServerTime()
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna2", m = "roll", i = "9005", b = 1, t = 0 }), "PARTY", "Ana-Testrealm")
STUB.Advance(5); lr("Luis", 9005)
assert(SP.LockAt() == seenAt and names(SP.Reservers(9005)) == "Ana" and not S.Get("llk", SP.LockId(S.Get("lro", "round").v)), "a member: the moment it saw the session, nothing written")
print("ok")
