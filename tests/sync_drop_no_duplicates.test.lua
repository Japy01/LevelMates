-- A full queue drops its oldest normal item. That used to forget every record of mine waiting in the queue, so the
-- next heartbeat queued them all again while the first copies still waited: a busy queue filled itself with copies
-- of my own records (each drop, each heartbeat). Only what was really dropped is sent again, once.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local S, C = ns.Sync, ns.Comm
S.Define("tdup", { class = "board", life = 3600, fields = { n = C.V.text(40) }, required = { "n" } })
local function copies() return C.QueueKinds().tdup or 0 end
local function filler(n) for i = 1, n do C.Send("rr", { n = "Raro" .. i, z = 1412, x = 1, y = 1 }, nil, { hold = true }) end end
-- inside a dungeon everything waits (held)
STUB.inInstance = true
filler(10)
S.Put("tdup", "mine1", { n = "Minas 21:00" })
assert(copies() == 1, "queued once: " .. copies())
-- something else overflows the queue: three older items are dropped, not my record
filler(C.MAX_QUEUE - 11 + 3)
assert(copies() == 1 and C.stats.dropped >= 3, "my record still waits")
for _ = 1, 5 do ns.Fire("LM_HB_SENT") end
assert(copies() == 1, "a drop of something else queued my record again: " .. copies() .. " copies")
-- now my record itself is dropped: the next heartbeat queues it again, once
filler(C.MAX_QUEUE)
assert(copies() == 0, "dropped")
for _ = 1, 3 do ns.Fire("LM_HB_SENT") end
assert(copies() == 1, "sent again once: " .. copies())
