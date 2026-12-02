-- /lm informe: a message the server refused outright is counted once, as dropped (and under its kind in "dropped by
-- kind"), not also as rejected: "rejected" counts the malformed messages I received, and the refusal was counted in
-- both, so the report showed it twice.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local C = ns.Comm
ns.db.settings.transport = "guild"   -- no fallback to the hidden channel: the refusal stands
local real = C_ChatInfo.SendAddonMessage
C_ChatInfo.SendAddonMessage = function(prefix, msg, chatType, target)
	if C.Decode(msg) == "rr" then return 9 end   -- GeneralError
	return real(prefix, msg, chatType, target)
end
local bad, dropped, byKind = C.stats.bad, C.stats.dropped, C.droppedKinds.rr or 0
C.Send("rr", { n = "Raro", z = 1412, x = 1, y = 1 })
STUB.Advance(2)
assert(C.stats.dropped == dropped + 1, "counted as dropped: " .. (C.stats.dropped - dropped))
assert((C.droppedKinds.rr or 0) == byKind + 1, "under its kind")
assert(C.stats.bad == bad, "not also as rejected: " .. (C.stats.bad - bad))
