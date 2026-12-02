-- Builds are relayed by officers only. A member who holds guildmates' builds (heard from them or from an officer)
-- cannot hand them on: they must not claim the answer (a claim makes the officers step back), but they hand over
-- their own build, which nobody else may (0.11.0 claimed the answer and sent only their own build; the first fix
-- sent nothing at all). An officer claims and answers.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local S, C = ns.Sync, ns.Comm
STUB.memberInfo = { Mario = { presence = 1 }, Luis = { presence = 1 } }
STUB.guildRoles = { Luis = 2 }   -- Luis is an officer; I am not
ns.Roster.InvalidateGuildRoster()
local now = GetServerTime()
local ana, mine = S.OwnerRecordId("Ana"), S.OwnerRecordId("Tester")
S.Store("tbr")[ana] = { t = "tbr", id = ana, o = "Ana", v = now - 60, e = now + 86400, d = { c = "MAGE", s = 1, l = 60, p = "1001:9" } }
S.Store("tbr")[mine] = { t = "tbr", id = mine, o = "Tester", v = now - 30, e = now + 86400, d = { c = "PRIEST", s = 1, l = 60, p = "1001:9" } }
local function claims(t, from)
	for i = from + 1, #STUB.sent do local k, f = C.Decode(STUB.sent[i].msg); if k == "hc" and f.t == t then return true end end
	return false
end
local function whispered(id, from)
	for i = from + 1, #STUB.sent do
		local k, f = C.Decode(STUB.sent[i].msg)
		if k == "tbr" and STUB.sent[i].chatType == "WHISPER" and f.id == id then return true end
	end
	return false
end
local first = #STUB.sent
STUB.Receive(C.PREFIX, C.Encode("hi", { s = "fe:0:0" }), "GUILD", "Mario-Testrealm")   -- Mario holds no builds
STUB.Advance(10)
assert(not claims("tbr", first), "a member claimed answering builds they may not relay")
assert(whispered(mine, first), "a member hands over their own build")
assert(not whispered(ana, first), "but not a guildmate's")
-- an officer in my place answers
STUB.iAmOfficer = true; STUB.guildRoles.Tester = 2; ns.Roster.InvalidateGuildRoster()
first = #STUB.sent
STUB.Advance(31)
STUB.Receive(C.PREFIX, C.Encode("hi", { s = "fe:0:0" }), "GUILD", "Mario-Testrealm")
STUB.Advance(10)
assert(claims("tbr", first), "an officer answers")
assert(whispered(ana, first), "with the guildmates' builds")
