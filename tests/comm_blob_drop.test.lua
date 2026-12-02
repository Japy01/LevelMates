-- A message sent in chunks (a blob) is useless without any one of them. When one chunk is dropped from the queue, the
-- rest go with it, its sender is told once, and the last chunk's "sent" cannot clear a pending mark: a record of
-- mine must go again whole. The drop names the kind the blob carries, so whole-state senders (S.Personal: wishes,
-- builds, macros) mark themselves pending again; it used to say "bl" and they never noticed.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local S, C = ns.Sync, ns.Comm
local function filler(n) for i = 1, n do C.Send("rr", { n = "Raro" .. i, z = 1412, x = 1, y = 1 }, nil, { hold = true }) end end
local long = string.rep("abcdefghij", 40)   -- 400 characters: three chunks
C.SCHEMA.tbig = { g = function(v) return type(v) == "string" and #v <= 400 end }; C.REQUIRED.tbig = { "g" }
assert(not C.Encode("tbig", { g = long }), "too long for one message")

-- 1. a blob sent directly: one chunk dropped, the others leave the queue, onDrop once, onSent never
STUB.inInstance = true   -- everything waits (held)
local drops, sentCb = 0, false
assert(C.SendBig("tbig", { g = long }, "normal", nil, { hold = true, onDrop = function() drops = drops + 1 end, onSent = function() sentCb = true end }))
assert((C.QueueKinds().tbig or 0) == 3, "three chunks wait: " .. tostring(C.QueueKinds().tbig))
filler(C.MAX_QUEUE - 3 + 1)   -- one over the cap: the oldest normal item (the first chunk) goes
assert(not C.QueueKinds().tbig, "the other chunks left the queue with it: " .. tostring(C.QueueKinds().tbig))
assert(drops == 1, "told once: " .. drops)
STUB.inInstance = false
STUB.Fire("ZONE_CHANGED_NEW_AREA"); STUB.Advance(400)
assert(not sentCb, "a blob with a dropped chunk was never sent")

-- 2. a record of mine in chunks: dropped, it stays pending and goes again whole (with a later heartbeat)
S.Define("tbigr", { class = "board", life = 3600, fields = { g = C.SCHEMA.tbig.g }, required = { "g" } })
STUB.inInstance = true
S.Put("tbigr", "r1", { g = long })
filler(C.MAX_QUEUE - 3 + 1)
assert(not C.QueueKinds().tbigr and S.Get("tbigr", "r1").pending, "its chunks left the queue; still pending")
local first = #STUB.sent
STUB.inInstance = false
STUB.Fire("ZONE_CHANGED_NEW_AREA"); STUB.Advance(400)
local chunks, whole = {}, false   -- [blob id] = { ["1/3"] = true, ... }: only this record goes in chunks here
for i = first + 1, #STUB.sent do
	local k, f = C.Decode(STUB.sent[i].msg)
	if k == "bl" then chunks[f.k] = chunks[f.k] or {}; chunks[f.k][f.i] = true end
end
for _, got in pairs(chunks) do if got["1/3"] and got["2/3"] and got["3/3"] then whole = true end end
assert(whole and not S.Get("tbigr", "r1").pending, "sent again whole")

-- 3. a whole state in chunks (S.Personal): dropped, it is pending again
local P = S.Personal("tbig", function() return { g = long } end)
STUB.lockdown = true   -- the server says "wait": everything stays queued
assert(P.Mark() and not P.IsPending(), "queued")
filler(C.MAX_QUEUE)
assert(P.IsPending(), "a dropped chunk of my state marks it pending again")
