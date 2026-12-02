-- A peer whose send queue is backed up must not claim a catch-up answer: the claim makes every other peer step back
-- for 30 s, and the answer (normal-lane whispers at the back of a full queue) is dropped before it goes out, so a
-- guildmate logging in never got the group its creator had made while the creator's queue was full. Busy, I neither
-- claim nor offer; a peer with room answers.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local S, C = ns.Sync, ns.Comm
STUB.memberInfo = { Mario = { presence = 1 }, Luis = { presence = 1 } }
ns.Roster.InvalidateGuildRoster()
local now = GetServerTime()
S.Store("qd")["ab12cd34"] = { t = "qd", id = "ab12cd34", o = "Mario", v = now - 60, e = now + 86400, d = { d = 5, at = math.floor(now / 60) + 600 } }
-- the server keeps refusing: 150 messages wait
STUB.lockdown = true
for i = 1, 150 do C.Send("rr", { n = "Raro" .. i, z = 1412, x = 1, y = 1 }) end
assert(C.stats.queued >= 150, "backed up: " .. C.stats.queued)
local first = #STUB.sent
STUB.Receive(C.PREFIX, C.Encode("hi", { s = "fe:0:0" }), "GUILD", "Luis-Testrealm")   -- Luis has no group
STUB.Advance(10)
-- the queue drains: nothing of what went was a claim, an offer or the answer (counted on what really went out)
STUB.lockdown = false
STUB.Advance(400)
assert(C.stats.queued < 10, "drained: " .. C.stats.queued)
for i = first + 1, #STUB.sent do
	local k, f = C.Decode(STUB.sent[i].msg)
	assert(not (k == "hc" and f.t == "qd") and k ~= "hd" and not (k == "qd" and STUB.sent[i].chatType == "WHISPER"), "a busy queue claimed, offered or answered: " .. tostring(k))
end
-- with room, I answer again
first = #STUB.sent
STUB.Advance(31)
STUB.Receive(C.PREFIX, C.Encode("hi", { s = "fe:0:0" }), "GUILD", "Luis-Testrealm")
STUB.Advance(15)
local claimed, answered = false, false
for i = first + 1, #STUB.sent do
	local k, f = C.Decode(STUB.sent[i].msg)
	if k == "hc" and f.t == "qd" then claimed = true end
	if k == "qd" and STUB.sent[i].chatType == "WHISPER" then answered = true end
end
assert(claimed and answered, "with room I claim and answer")
