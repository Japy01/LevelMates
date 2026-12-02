-- A catch-up still going to a guildmate who says hello again is claimed again at once (hc), so the others step back
-- instead of starting the same one a second time. Not my own records: as a member holding others' bounty claims I
-- cannot answer for the whole type, so I hand over only my own, without a claim; claiming them again on the next
-- hello made the guildmates who can answer (officers) step back, and nobody handed over the rest.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local S, C = ns.Sync, ns.Comm
STUB.memberInfo = { Mario = { presence = 1 }, Luis = { presence = 1 }, Ana = { presence = 1 } }
STUB.guildRoles = { Ana = 1 }
ns.Roster.InvalidateGuildRoster()
local now = GetServerTime()
local function claims() return C.QueueKinds()["hc"] or 0 end
-- my own bounty claims (60) and one of Mario's, which I, a member, may not hand on
local wc = S.Store("wc")
local function claim(h, i)
	local id = "b0b0b0b0." .. ns.NameKey(h) .. "." .. string.format("%x", 1000 + i)
	wc[id] = { t = "wc", id = id, o = h, v = now - 600 + i, e = now + 86400 * 20, d = { b = "b0b0b0b0", n = "Enemy", z = "Zone", at = now - 600 } }
end
for i = 1, 60 do claim(ns.Me(), i) end
claim("Mario", 1)
STUB.lockdown = true   -- nothing leaves: the hand-over stays under way
STUB.Receive(C.PREFIX, C.Encode("hi", { s = "wc:0:0" }), "GUILD", "Ana-Testrealm")
STUB.Advance(8)
assert((C.QueueKinds()[">wc"] or 0) > 0, "my own claims are on their way to Ana")
assert(claims() == 0, "own records go without a claim: " .. claims())
STUB.Receive(C.PREFIX, C.Encode("hi", { s = "wc:0:0" }), "GUILD", "Ana-Testrealm")
STUB.Advance(8)
assert(claims() == 0, "Ana's next hello: my own records are not claimed for: " .. claims())
