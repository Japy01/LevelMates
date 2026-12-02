-- /lm informe says what fills the send queue: what waits, what was dropped and what went, by kind since login (a
-- whisper as ">kind", a blob chunk as the kind it carries), and how often the server said "wait" (retries).
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local C, L = ns.Comm, ns.L
STUB.memberInfo = { Mario = { presence = 1 } }   -- online: whispers to him are queued
ns.Roster.InvalidateGuildRoster()
-- inside an instance: held, so they stay in the queue
STUB.inInstance = true
for i = 1, 3 do C.Whisper("hw", { t = "fe" }, "Mario", "normal", { hold = true }) end
C.SendBig("hi", { s = "fe:1:2" }, "urgent", nil, { hold = true })
-- a blob: a long gear state (over one message), held too
C.SendBig("eq", { g = string.rep("12345:", 60):sub(1, 359) }, "normal", nil, { hold = true })
local q = C.QueueKinds()
assert(q[">hw"] == 3 and q.hi == 1, "whispers apart from broadcasts")
assert(q.eq and q.eq >= 2 and not q.bl, "blob chunks counted as what they carry: " .. tostring(q.eq))
-- over the cap: dropped, counted by kind
for i = 1, C.MAX_QUEUE + 5 do C.Send("rr", { n = "Raro" .. i, z = 1412, x = 1, y = 1 }, nil, { hold = true }) end
assert((C.droppedKinds[">hw"] or 0) == 3, "the oldest normal items went: " .. tostring(C.droppedKinds[">hw"]))
STUB.inInstance = false
STUB.Fire("ZONE_CHANGED_NEW_AREA"); STUB.Advance(2)
local text = ns.Report.Text()
assert(text:find(L.REPORT_QUEUE_KINDS, 1, true), "queue by kind:\n" .. text)
assert(text:find(L.REPORT_DROPPED_KINDS .. ": rr=", 1, true) or text:find(L.REPORT_DROPPED_KINDS .. ":.-rr=%d"), "drops by kind, the biggest first:\n" .. text)
assert(text:find(">hw=3", 1, true), "whispers dropped:\n" .. text)
assert(text:find(L.REPORT_SENT_KINDS, 1, true) and text:find("hi=%d"), "what went, by kind:\n" .. text)
assert(text:find(L.REPORT_RETRIES, 1, true), "server retries:\n" .. text)
