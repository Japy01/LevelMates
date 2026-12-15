-- Two guildmates claimed the same catch-up at once (each claim waited in a queue the server drains slowly, longer
-- than the 1.5 s a claimer waits for a rival) and both handed it over: a newcomer got the 300 ledger entries from
-- each of four claimers, once a catch-up no longer waited behind the others. Hearing a claim from a lower name for a
-- catch-up I am handing over, I stop mine (what is already queued still goes); a higher name's claim changes nothing.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local S, C = ns.Sync, ns.Comm
-- a type of the test's own, as big as the loot ledger was (gone in 0.13): thousands of records, also over the group
S.Define("lk", { class = "board", group = true, life = 365 * 86400, relayMax = 5000,
	fields = { w = C.V.text(48), p = C.V.int(-100000, 100000), k = C.V.oneOf("att", "adj"), r = C.V.text(80) }, required = { "w", "p", "k" } })
STUB.memberInfo = { Mario = { presence = 1 }, Luis = { presence = 1 }, Ana = { presence = 1 }, Zoe = { presence = 1 } }
STUB.guildMembers.Zoe = true
STUB.guildRoles = { Tester = 1, Ana = 1 }
ns.Roster.InvalidateGuildRoster()
local now = GetServerTime()
local lk = S.Store("lk")
for i = 1, 120 do local id = string.format("lk%06d", i)
	lk[id] = { t = "lk", id = id, o = ns.Me(), v = now - 100000 + i, e = now + 86400 * 100, d = { w = "Ben", p = 10, k = "att", r = "raid" } } end
local function sent(to)
	local n = 0
	for _, s in ipairs(STUB.sent) do if s.chatType == "WHISPER" and s.target == to and C.Decode(s.msg) == "lk" then n = n + 1 end end
	return n
end
-- Luis logs in: I claim and start handing over the ledger
STUB.Receive(C.PREFIX, C.Encode("hi", { s = "lk:0:0" }), "GUILD", "Luis-Testrealm")
STUB.Advance(10)
assert(sent("Luis") > 0, "the catch-up started")
-- Zoe's claim for the same arrives late: Zoe sorts after me, mine goes on
STUB.Receive(C.PREFIX, C.Encode("hc", { to = "Luis", t = "lk" }), "GUILD", "Zoe-Testrealm")
local a = sent("Luis")
STUB.Advance(10)
assert(sent("Luis") > a, "a higher name's claim does not stop mine")
-- Ana's arrives: Ana sorts before me, mine stops once what is queued went
STUB.Receive(C.PREFIX, C.Encode("hc", { to = "Luis", t = "lk" }), "GUILD", "Ana-Testrealm")
STUB.Advance(30)
local b = sent("Luis")
STUB.Advance(60)
assert(sent("Luis") == b, "after a lower name's claim I hand over nothing more: " .. (sent("Luis") - b))
assert(b < 120, "and I did not hand over the whole ledger: " .. b)
