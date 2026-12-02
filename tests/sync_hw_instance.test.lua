-- Inside an instance I start no catch-up, also not one a guildmate asks me for directly (hw, "you hold a better copy"):
-- every other path already left catch-ups to guildmates outside, and whispers made inside wait there (held) up to an
-- hour, while the guildmate who asked gets the catch-up from nobody else, as my answer counted as given.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local S, C = ns.Sync, ns.Comm
STUB.memberInfo = { Mario = { presence = 1 }, Luis = { presence = 1 } }
ns.Roster.InvalidateGuildRoster()
local now = GetServerTime()
S.Store("qd")["ab12cd34"] = { t = "qd", id = "ab12cd34", o = "Mario", v = now - 60, e = now + 86400, d = { d = 5, at = math.floor(now / 60) + 600 } }
STUB.inInstance = true
STUB.Receive(C.PREFIX, C.Encode("hw", { t = "qd" }), "WHISPER", "Luis-Testrealm")
STUB.Advance(3)
assert((C.QueueKinds()[">qd"] or 0) == 0, "no catch-up queued inside an instance")
-- outside, the same request is answered
STUB.inInstance = false
STUB.Advance(15)
local first = #STUB.sent
STUB.Receive(C.PREFIX, C.Encode("hw", { t = "qd" }), "WHISPER", "Luis-Testrealm")
STUB.Advance(3)
local got = false
for i = first + 1, #STUB.sent do if STUB.sent[i].chatType == "WHISPER" and C.Decode(STUB.sent[i].msg) == "qd" then got = true end end
assert(got, "answered outside")
