-- A type whose summary covers only what a catch-up hands over (digest = "relayed", at most relayMax records) ranks
-- the live records ahead of the tombstones: cancelled things newer than a live one must not push it out of the
-- window, or a late login never gets it while the summaries say they match.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local S, C = ns.Sync, ns.Comm
STUB.memberInfo = { Mario = { presence = 1 } }
ns.Roster.InvalidateGuildRoster()
S.Define("trel", { class = "board", life = 86400, relayMax = 3, digest = "relayed", fields = { n = C.V.text(40) }, required = { "n" } })
local s, now = S.Store("trel"), GetServerTime()
s.live1 = { t = "trel", id = "live1", o = "Ana", v = now - 5000, e = now + 3600, d = { n = "old but live" } }
for i = 1, 3 do local id = "dead" .. i; s[id] = { t = "trel", id = id, o = "Ana", v = now - 100 + i, e = now + 3600, dead = true } end
-- the summary covers the live one and the two newest tombstones
local n = S.Digest("trel")
assert(n == 3, "window of 3: " .. n)
local first = #STUB.sent
STUB.Receive(C.PREFIX, C.Encode("hi", { s = "fe:0:0" }), "GUILD", "Mario-Testrealm")   -- Mario holds none
STUB.Advance(20)
local live, dead = false, 0
for i = first + 1, #STUB.sent do
	local k, f = C.Decode(STUB.sent[i].msg)
	if STUB.sent[i].chatType == "WHISPER" and k == "trel" and f.id == "live1" then live = true end
	if STUB.sent[i].chatType == "WHISPER" and k == "x" and f.t == "trel" then dead = dead + 1 end
end
assert(live, "the live record was handed over")
assert(dead == 2, "and the two newest tombstones, no more: " .. dead)
