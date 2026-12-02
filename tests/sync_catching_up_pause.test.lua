-- A guildmate still catching up on a type does not answer others' hellos for it with its half copy, also when the
-- catch-up pauses: one from a queue shared with other catch-ups and drained at the server's pace can bring a record
-- and then nothing for over a minute. "Still catching up" read the gaps between records, and a gap over a minute
-- counted as none, so in such a pause a late officer answered every hello with her half ledger. Now it is a fixed
-- wait: two minutes (S.SETTLE) after the last record that catch-up brought me that I lacked.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local S, C = ns.Sync, ns.Comm
STUB.memberInfo = { Mario = { presence = 1 }, Luis = { presence = 1 }, Ana = { presence = 1 } }
ns.Roster.InvalidateGuildRoster()
S.Define("tcu", { class = "board", life = 86400, fields = { n = C.V.text(20) }, required = { "n" } })
local now = GetServerTime()
local s = S.Store("tcu")
for i = 1, 10 do local id = "old" .. i; s[id] = { t = "tcu", id = id, o = "Mario", v = now - 1000 + i, e = now + 3600, d = { n = "x" } } end
local function arrive(id) STUB.Receive(C.PREFIX, C.Encode("tcu", { id = id, o = "Mario", v = GetServerTime() - 10, e = GetServerTime() + 3600, n = "y" }), "WHISPER", "Ana-Testrealm") end
-- Ana's catch-up brings me a record I lacked, then another after a pause of 70 s
arrive("new1"); STUB.Advance(70); arrive("new2")
assert(S.Get("tcu", "new2"), "kept")
STUB.Advance(10)
local first = #STUB.sent
STUB.Receive(C.PREFIX, C.Encode("hi", { s = "tcu:0:0" }), "GUILD", "Luis-Testrealm")
STUB.Advance(10)
for i = first + 1, #STUB.sent do
	local k, f = C.Decode(STUB.sent[i].msg)
	assert(not (k == "hc" and f.t == "tcu") and not (k == "tcu" and STUB.sent[i].chatType == "WHISPER"), "still catching up: I did not answer for it")
end
-- two minutes after the last record I lacked, I answer again
STUB.Advance(120)
first = #STUB.sent
STUB.Receive(C.PREFIX, C.Encode("hi", { s = "tcu:0:0" }), "GUILD", "Luis-Testrealm")
STUB.Advance(10)
local claimed = false
for i = first + 1, #STUB.sent do local k, f = C.Decode(STUB.sent[i].msg); if k == "hc" and f.t == "tcu" then claimed = true end end
assert(claimed, "settled: I answer")
