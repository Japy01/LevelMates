-- SR+'s history (spec 2026-12-07-levelmates-srplus-design, decision 2): written at the round's lock (the first loot
-- session while it is open, mine or one heard by an officer in the group, or an officer closing it), once a round per
-- officer client: each live reserve within the person's limit, and item 0 for whoever is in the group with none.
-- Reserving and taking back before the lock writes nothing, after it nothing more; no lock, no history. A week is
-- the week the round opened in, a round its opening; members never write it and their copies are refused; another
-- officer's newer copy of the same entry replaces it, anything else under that id is refused
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4, Sara = 4 }; STUB.iAmOfficer = true
STUB.guildMembers.Sara = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SP, LT, LS, LR, EP, S, C, R = ns.SrPlus, ns.Loot, ns.LootSession, ns.LootRaid, ns.Epgp, ns.Sync, ns.Comm, ns.Roster
R.InvalidateGuildRoster()
STUB.groupSize = 5; IsInGroup = function() return true end; IsInRaid = function() return false end
for i, n in ipairs({ "Mario", "Ana", "Luis", "Sara" }) do STUB.units["party" .. i] = { name = n } end
local function sentKind(kind) local n = 0; for _, m in ipairs(STUB.sent) do if C.Decode(m.msg) == kind then n = n + 1 end end; return n end
-- a reserve made now (STUB.Rec's revisions run a little ahead; a reserve after the lock would not count)
local function lr(name, item) STUB.Receive("LVLM2", C.Encode("lr", STUB.Rec{ id = "v" .. ns.NameKey(name) .. item, i = item, v = GetServerTime() }), "GUILD", name .. "-Testrealm") end
local pd, rd
local function has(name, item, p) return S.Get("lrh", SP.HistoryId(name, item, p or pd, rd)) ~= nil end
assert(LR.SetRules({ mode = "roll" }) and SP.SetRules({ on = true }) and LT.OpenReserves())
local round = S.Get("lro", "round")
pd, rd = "w" .. EP.WeekStart(round.v), round.v   -- a week's entries carry their round too
assert(SP.Period() == pd, "this round's period: the week it opened in")
assert(LT.OpenReserves() and S.Get("lro", "round").v == round.v, "open already: the same round")
-- before the lock: reserves come and go, nothing is written
lr("Mario", 9001); lr("Mario", 9002); lr("Mario", 9003)
assert(LT.SetReserveList("Luis: 9002, 9003") == 1 and LT.Reserve(9004) and LT.Unreserve(9004))
STUB.Advance(10)
assert(#S.List("lrh") == 0 and sentKind("lrh") == 0, "nothing before the lock")
-- the lock: my first loot session
assert(LS.Open({ { id = 9001 } }))
assert(has("Mario", 9001) and has("Mario", 9002) and not has("Mario", 9003), "Mario's two; the third is over the limit")
assert(has("Luis", 9002) and has("Luis", 9003), "the officer's list")
assert(not has("Tester", 9004) and has("Tester", 0) and has("Ana", 0) and has("Sara", 0) and not has("Mario", 0), "taken back before the lock; in the group with none: item 0")
local rec = S.Get("lrh", SP.HistoryId("Mario", 9001, pd, rd))
assert(rec.d.n == "Mario" and rec.d.i == 9001 and rec.d.pd == pd and rec.d.rd == rd and rec.o == "Tester", "its fields")
local n = sentKind("lrh")
assert(n == 7, "seven entries sent: " .. n)
-- after the lock: nothing more this round; taking back keeps it
lr("Mario", 9005); LS.Close(); assert(LS.Open({ { id = 9005 } }))
assert(not has("Mario", 9005) and sentKind("lrh") == n and SP.Lock() == false, "locked: nothing more")
LS.Close()
STUB.Receive("LVLM2", C.Encode("x", STUB.Rec{ t = "lr", id = "v" .. ns.NameKey("Mario") .. "9001" }), "GUILD", "Mario-Testrealm")
assert(#LT.ReservedBy(9001) == 0 and has("Mario", 9001), "taken back after the lock: kept")
assert(LT.CloseReserves())
-- rounds: a round that closes without loot is locked by the officer closing it
assert(SP.SetRules({ per = "round" })); STUB.Advance(5)
assert(LT.OpenReserves())
pd = "r" .. S.Get("lro", "round").v
lr("Sara", 9006)
assert(LT.CloseReserves() and has("Sara", 9006) and has("Mario", 9002), "closed: locked then; the round's opening is its period")
-- a session heard from another master locks it too
STUB.Advance(5); assert(LT.OpenReserves())
pd = "r" .. S.Get("lro", "round").v
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna1", m = "roll", i = "9006", b = 1, t = 0 }), "PARTY", "Ana-Testrealm")
assert(has("Sara", 9006) and has("Mario", 9002), "Ana's session locked it here")
STUB.Receive("LVLM2", C.Encode("lc", { s = "sAna1" }), "PARTY", "Ana-Testrealm")
assert(LT.CloseReserves())
-- no lock, no history: a round that expires unlooted
STUB.Advance(5); assert(LT.OpenReserves())
local quiet = "r" .. S.Get("lro", "round").v
STUB.Advance(LT.RESERVE_LIFE + 60)
assert(not LT.ReservesOpen() and not has("Sara", 9006, quiet), "expired without a lock: nothing")
-- SR+ off: no lock writes
assert(SP.SetRules({ on = false }) and LT.OpenReserves())
pd = "r" .. S.Get("lro", "round").v
lr("Sara", 9007)
assert(LS.Open({ { id = 9007 } }) and not has("Sara", 9007), "off: nothing")
LS.Close(); assert(LT.CloseReserves() and SP.SetRules({ on = true }))
-- a member never writes, and a member's entry is refused
STUB.Advance(5); assert(LT.OpenReserves())
pd = "r" .. S.Get("lro", "round").v
lr("Sara", 9007)
STUB.guildRoles.Tester = 4; STUB.iAmOfficer = false; R.InvalidateGuildRoster()
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna2", m = "roll", i = "9007", b = 1, t = 0 }), "PARTY", "Ana-Testrealm")
assert(not has("Sara", 9007) and SP.Lock() == false, "a member writes nothing")
STUB.Receive("LVLM2", C.Encode("lrh", STUB.Rec{ id = SP.HistoryId("Luis", 9007, pd), n = "Luis", i = 9007, pd = pd }), "GUILD", "Mario-Testrealm")
assert(not has("Luis", 9007), "Mario is no officer")
-- another officer's copy: the same entry, newer, replaces it; other data under that id, or an id that is not its
-- data's, is refused; item 0 is taken
local f = STUB.Rec{ id = SP.HistoryId("Luis", 9007, pd), n = "Luis", i = 9007, pd = pd }
STUB.Receive("LVLM2", C.Encode("lrh", f), "GUILD", "Ana-Testrealm")
local id = SP.HistoryId("Luis", 9007, pd)
assert(S.Get("lrh", id).v == f.v, "Ana's entry is taken")
local g = STUB.Rec{ id = id, n = "Luis", i = 9007, pd = pd }
STUB.Receive("LVLM2", C.Encode("lrh", g), "GUILD", "Ana-Testrealm")
assert(S.Get("lrh", id).v == g.v, "her newer copy replaces it")
STUB.Receive("LVLM2", C.Encode("lrh", STUB.Rec{ id = id, n = "Mario", i = 9007, pd = pd }), "GUILD", "Ana-Testrealm")
assert(S.Get("lrh", id).v == g.v and S.Get("lrh", id).d.n == "Luis", "not someone else's under that id")
STUB.Receive("LVLM2", C.Encode("lrh", STUB.Rec{ id = "h0123456789abcdef", n = "Luis", i = 9008, pd = pd }), "GUILD", "Ana-Testrealm")
assert(S.Get("lrh", "h0123456789abcdef") == nil, "an id that is not its data's")
STUB.Receive("LVLM2", C.Encode("lrh", STUB.Rec{ id = SP.HistoryId("Sara", 0, pd), n = "Sara", i = 0, pd = pd }), "GUILD", "Ana-Testrealm")
assert(has("Sara", 0), "item 0: there, nothing reserved")
print("ok")
