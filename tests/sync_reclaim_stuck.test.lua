-- A catch-up still going to a guildmate who says hello again is claimed again at once (hc), so the others step back
-- instead of starting the same one a second time. Only while it really goes: one that has not handed over a record
-- for a minute while no other catch-up did either (my queue is stuck) is dropped and left to the others; claiming it
-- kept them back while nothing went.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local S, C = ns.Sync, ns.Comm
-- a type of the test's own, as big as the loot ledger was (gone in 0.13): thousands of records, also over the group
S.Define("lk", { class = "board", group = true, life = 365 * 86400, relayMax = 5000,
	fields = { w = C.V.text(48), p = C.V.int(-100000, 100000), k = C.V.oneOf("att", "adj"), r = C.V.text(80) }, required = { "w", "p", "k" } })
STUB.memberInfo = { Mario = { presence = 1 }, Luis = { presence = 1 } }
STUB.guildRoles = { Tester = 1 }
ns.Roster.InvalidateGuildRoster()
local now = GetServerTime()
local function claims() return C.QueueKinds()["hc"] or 0 end
local lk = S.Store("lk")
for i = 1, 60 do local id = string.format("lk%06d", i)
	lk[id] = { t = "lk", id = id, o = ns.Me(), v = now - 100000 + i, e = now + 86400 * 100, d = { w = "Ben", p = 10, k = "att", r = "raid" } } end
STUB.lockdown = true   -- the queue is stuck
STUB.Receive(C.PREFIX, C.Encode("hi", { s = "lk:0:0" }), "GUILD", "Luis-Testrealm")
STUB.Advance(10)
assert((C.QueueKinds()[">lk"] or 0) > 0, "the ledger catch-up started")
local before = claims()
assert(before >= 1, "claimed: " .. before)
STUB.Advance(90)   -- nothing goes for a minute and a half
STUB.Receive(C.PREFIX, C.Encode("hi", { s = "lk:0:0" }), "GUILD", "Luis-Testrealm")
STUB.Advance(10)
assert(claims() == before, "a stuck catch-up is not claimed again: " .. claims() .. " claims queued, " .. before .. " before")
