-- Builds are relayed by officers only. A member who holds guildmates' builds (heard from them or from an officer)
-- now has them in the hello summary, but cannot hand them on: they must not claim the answer (a claim makes the
-- officers step back), so an officer answers.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local S, C = ns.Sync, ns.Comm
STUB.memberInfo = { Mario = { presence = 1 }, Luis = { presence = 1 } }
STUB.guildRoles = { Luis = 2 }   -- Luis is an officer; I am not
ns.Roster.InvalidateGuildRoster()
local now = GetServerTime()
local id = S.OwnerRecordId("Ana")
S.Store("tbr")[id] = { t = "tbr", id = id, o = "Ana", v = now - 60, e = now + 86400, d = { c = "MAGE", s = 1, l = 60, p = "1001:9" } }
local function claims(t, from)
	for i = from + 1, #STUB.sent do local k, f = C.Decode(STUB.sent[i].msg); if k == "hc" and f.t == t then return true end end
	return false
end
local first = #STUB.sent
STUB.Receive(C.PREFIX, C.Encode("hi", { s = "fe:0:0" }), "GUILD", "Mario-Testrealm")   -- Mario holds no builds
STUB.Advance(10)
assert(not claims("tbr", first), "a member claimed answering builds they may not relay")
-- an officer in my place answers
STUB.iAmOfficer = true; STUB.guildRoles.Tester = 2; ns.Roster.InvalidateGuildRoster()
first = #STUB.sent
STUB.Advance(31)
STUB.Receive(C.PREFIX, C.Encode("hi", { s = "fe:0:0" }), "GUILD", "Mario-Testrealm")
STUB.Advance(10)
assert(claims("tbr", first), "an officer answers")
