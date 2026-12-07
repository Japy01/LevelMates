-- The council sees the master's marks (spec 2026-12-07-levelmates-srplus-design, decisions 4 and 7): beside lq, the
-- master relays to each council member a new kind, lqv, with the names whose roll answer is not verified, the rolls
-- counted ("×2") and an SR+ tie's tie-breaks; the council's window then shows the same marks and the same order as the
-- master's. Marks that go away are cleared; lqv from anyone but the session's master is ignored
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4, Pedro = 4 }; STUB.iAmOfficer = true
STUB.guildMembers.Pedro = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SP, LT, LW, LS, LR, EP, S, C, L, R = ns.SrPlus, ns.Loot, ns.LootWindow, ns.LootSession, ns.LootRaid, ns.Epgp, ns.Sync, ns.Comm, ns.L, ns.Roster
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
local function shown() local out = {}; for _, r in ipairs(LW.rows) do if r:IsShown() then out[#out + 1] = r end end; return out end
local function view() local t = {}; for _, r in ipairs(shown()) do t[#t + 1] = r.candidate.name .. "=" .. r.resp.text .. (r.unseen and "!" or "") .. (r.multi and "*" or "") end; return table.concat(t, "|") end
local function line(name, v) STUB.Fire("CHAT_MSG_SYSTEM", string.format(RANDOM_ROLL_RESULT, name, v, 1, 100)) end
local function sentAfter(n, kind) local out = {}; for i = n + 1, #STUB.sent do local k, f = C.Decode(STUB.sent[i].msg); if k == kind then f._to = STUB.sent[i].target; out[#out + 1] = f end end; return out end
C_PartyInfo = { GetLootMethod = function() return 2 end }; Enum.LootMethod = { Master = 2 }
STUB.inInstance = true; STUB.groupSize = 5
IsInGroup = function() return true end; IsInRaid = function() return false end
for i, n in ipairs({ "Mario", "Ana", "Luis", "Pedro" }) do STUB.units["party" .. i] = { name = n } end
GetNumLootItems = function() return 1 end
GetLootSlotLink = function() return STUB.items[9101] end
GetLootSlotInfo = function() return 134400, "x", 1, 0, 4 end
GetMasterLootCandidate = nil; GiveMasterLoot = nil
-- a council session with SR+: Mario (+20), Pedro (+10) and Luis (+0) reserved the sword; Ana is on the council
assert(LR.SetRules({ mode = "council" }) and SP.SetRules({ on = true, bonus = 10, cap = 50, per = "week", tie = "reroll" }) and LT.OpenReserves())
local W = EP.WeekStart()
local function put(name, k) local pd = "w" .. (W - k * 604800); assert(S.Put("lrh", SP.HistoryId(name, 9101, pd), { n = name, i = 9101, pd = pd })) end
put("Mario", 1); put("Mario", 2); put("Pedro", 1)
for _, n in ipairs({ "Mario", "Luis", "Pedro" }) do STUB.Receive("LVLM2", C.Encode("lr", STUB.Rec{ id = "v" .. ns.NameKey(n) .. "9101", i = 9101, v = GetServerTime() }), "GUILD", n .. "-Testrealm") end
STUB.Advance(5)
STUB.Fire("LOOT_OPENED")
local sid = LS.session.id
local function answer(name, v) STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9101, r = "roll", v = v, m = 100 }), "WHISPER", name .. "-Testrealm") end
-- Mario 63 and Pedro 73, both verified: tied at 83; Luis rolls 10 then 20 and answers 20 (not verified, ×2); then
-- Pedro's tie-break, 40
line("Mario", 63); answer("Mario", 63)
line("Pedro", 73); answer("Pedro", 73)
line("Luis", 10); line("Luis", 20); answer("Luis", 20)
line("Pedro", 40)
local n = #STUB.sent
STUB.Advance(LS.RELAY_WAIT + 1)
local lqv = sentAfter(n, "lqv")
assert(#lqv == 1 and lqv[1]._to == "Ana" and lqv[1].s == sid and lqv[1].i == 9101, "the marks to Ana")
assert(lqv[1].u == "Luis:0:2:;Pedro:1:1:40", "who is marked: " .. tostring(lqv[1].u))
local lq = sentAfter(n, "lq")
assert(#lq == 1 and lq[1].u == nil, "lq as released")
LW.Select(1)
local master = view()
local head = "Pedro=" .. string.format(L.SRP_TOTAL, "73", 10, 83) .. " · " .. string.format(L.SRP_TIEBREAK, "40") .. " · " .. L.SRP_TIED .. "|Mario="
assert(master:sub(1, #head) == head
	and master:find("Luis=" .. string.format(L.SRP_TOTAL, "20?", 0, 20) .. " " .. string.format(L.LW_ROLLS_N, 2) .. "!*", 1, true), master)

-- the same on the council's side: Ana's session relayed to me, with her marks
LS.Close(); STUB.Fire("LOOT_CLOSED")
local raw = {}
for _, f in ipairs(lq) do raw.r = f.r; raw.v = f.v end
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna1", m = "council", i = "9101", b = 1, t = 0 }), "PARTY", "Ana-Testrealm")
STUB.Receive("LVLM2", C.Encode("lq", { s = "sAna1", i = 9101, r = raw.r, v = raw.v }), "WHISPER", "Ana-Testrealm")
STUB.Receive("LVLM2", C.Encode("lqv", { s = "sAna1", i = 9101, u = lqv[1].u }), "WHISPER", "Ana-Testrealm")
assert(LS.council and LW.mode == "council", "the council's window")
LW.Select(1)
local council = view()
assert(council == master, "the same marks and order:\n" .. council .. "\n" .. master)
-- someone else's lqv is ignored; an empty one from Ana clears the marks
STUB.Receive("LVLM2", C.Encode("lqv", { s = "sAna1", i = 9101 }), "WHISPER", "Mario-Testrealm")
assert(view() == master, "only the master's marks")
STUB.Receive("LVLM2", C.Encode("lqv", { s = "sAna1", i = 9101 }), "WHISPER", "Ana-Testrealm")
local rows = shown()
for _, r in ipairs(rows) do assert(not r.unseen and not r.multi, "cleared: " .. r.candidate.name) end
STUB.Receive("LVLM2", C.Encode("lc", { s = "sAna1" }), "PARTY", "Ana-Testrealm")
print("ok")
