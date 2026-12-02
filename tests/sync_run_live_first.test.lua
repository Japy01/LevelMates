-- A catch-up of runs hands over the live runs first: runs are handed over with their tombstones (up to 200), newest
-- first, so a run made days ago and still to come waited behind every run cancelled since (one whisper each, at the
-- pace the queue drains). The tombstones still go, after the live ones.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local S, C = ns.Sync, ns.Comm
STUB.memberInfo = { Mario = { presence = 1 }, Luis = { presence = 1 } }
ns.Roster.InvalidateGuildRoster()
local now = GetServerTime()
local qd = S.Store("qd")
qd["c0ffee01"] = { t = "qd", id = "c0ffee01", o = "Mario", v = now - 3 * 86400, e = now + 4 * 86400, d = { d = 5, at = math.floor(now / 60) + 2 * 1440 } }
for i = 1, 30 do local id = string.format("dead%04d", i)
	qd[id] = { t = "qd", id = id, o = "Mario", v = now - 86400 + i * 60, e = now + 6 * 86400, dead = true } end
local first = #STUB.sent
STUB.Receive(C.PREFIX, C.Encode("hi", { s = "qd:0:0" }), "GUILD", "Luis-Testrealm")
STUB.Advance(60)
local order = {}
for i = first + 1, #STUB.sent do
	local s = STUB.sent[i]
	if s.chatType == "WHISPER" then
		local k, f = C.Decode(s.msg)
		if k == "qd" then order[#order + 1] = "run" elseif k == "x" and f.t == "qd" then order[#order + 1] = "x" end
	end
end
assert(#order == 31, "the run and its 30 tombstones went: " .. #order)
assert(order[1] == "run", "the live run went first, not after " .. (#order > 0 and "the tombstones" or "nothing"))
