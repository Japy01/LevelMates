-- A record of mine the server refused outright (an error a retry does not fix) is not lost for the session: it stays
-- pending and goes again with the next heartbeat. The refusal fired neither "sent" nor "dropped", so the record
-- stayed marked as queued, and the heartbeat never sent it again. The queued mark is also set before the send, so a
-- drop inside the send itself (it may go out, or fail, at once) is not overwritten after it.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local S, C = ns.Sync, ns.Comm
ns.db.settings.transport = "guild"   -- no fallback to the hidden channel: the refusal stands
S.Define("tbad", { class = "board", life = 3600, fields = { n = C.V.text(40) }, required = { "n" } })
local real, refuse = C_ChatInfo.SendAddonMessage, true
C_ChatInfo.SendAddonMessage = function(prefix, msg, chatType, target)
	if refuse and C.Decode(msg) == "tbad" then return 9 end   -- GeneralError
	return real(prefix, msg, chatType, target)
end
local function sent()
	local n = 0
	for _, s in ipairs(STUB.sent) do if C.Decode(s.msg) == "tbad" then n = n + 1 end end
	return n
end
S.Put("tbad", "a1", { n = "Minas 21:00" })
STUB.Advance(2)
assert(sent() == 0 and S.Get("tbad", "a1").pending, "refused, still pending")
refuse = false
ns.Fire("LM_HB_SENT")
STUB.Advance(2)
assert(sent() == 1, "the next heartbeat sent it again: " .. sent())
assert(not S.Get("tbad", "a1").pending, "and it is out")
