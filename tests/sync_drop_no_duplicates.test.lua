-- A full queue drops its oldest normal item. That used to forget every record of mine waiting in the queue, so the
-- next heartbeat queued them all again while the first copies still waited: a busy queue filled itself with copies
-- of my own records (each drop, each heartbeat), and they all went out. Only what was really dropped is sent again,
-- once. Counted on what really goes out once the queue drains.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local S, C = ns.Sync, ns.Comm
S.Define("tdup", { class = "board", life = 3600, fields = { n = C.V.text(40) }, required = { "n" } })
local function filler(n) for i = 1, n do C.Send("rr", { n = "Raro" .. i, z = 1412, x = 1, y = 1 }, nil, { hold = true }) end end
local function sentOf(id, from)
	local n = 0
	for i = from + 1, #STUB.sent do local k, f = C.Decode(STUB.sent[i].msg); if k == "tdup" and f.id == id then n = n + 1 end end
	return n
end
local function drain() STUB.inInstance = false; STUB.Fire("ZONE_CHANGED_NEW_AREA"); STUB.Advance(400) end
-- inside a dungeon everything waits (held); the queue is full, my record 11th
STUB.inInstance = true
local first = #STUB.sent
filler(10)
S.Put("tdup", "mine1", { n = "Minas 21:00" })
filler(C.MAX_QUEUE - 11)
-- three times, something else overflows the queue (three older fillers dropped, not my record), then a heartbeat
for _ = 1, 3 do filler(3); ns.Fire("LM_HB_SENT") end
drain()
assert(sentOf("mine1", first) == 1, "a drop of something else queued my record again: sent " .. sentOf("mine1", first) .. " times")
-- now my record itself is dropped: the next heartbeats queue it again, once
STUB.inInstance = true
first = #STUB.sent
S.Put("tdup", "mine2", { n = "Minas 22:00" })
filler(C.MAX_QUEUE)
for _ = 1, 3 do ns.Fire("LM_HB_SENT") end
drain()
assert(sentOf("mine2", first) == 1, "sent again once: " .. sentOf("mine2", first))
