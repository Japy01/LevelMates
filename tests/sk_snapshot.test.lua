-- The SK list outlives its book (review of block 4, item 1): moves expire after a year, adds and resets included, so a
-- list whose order rests on old moves would lose its long-standing members. An officer's client writes a "current order"
-- reset of both lists by itself once the newest complete reset (or, without one, the oldest add) is 300 days old:
-- checked a while after login and once a day, never while the list is still arriving from a catch-up, with ids from the
-- due date so two officers write the same records; the officers get a notice; once the old moves expire, nobody moves.
-- Also (item 6): an officer's reset waits while the list is still arriving.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local K, S, L, R = ns.SuicideKings, ns.Sync, ns.L, ns.Roster
R.InvalidateGuildRoster()
local DAY = 86400
local function list(which) return table.concat(K.List(which), ",") end
local function printed(text) for _, p in ipairs(STUB.printed) do if p:find(text, 1, true) then return true end end; return false end

-- Ana's book, 310 days old (its records expire in 55 days), and a recent move
local now = GetServerTime()
local old = now - 310 * DAY
for i, n in ipairs({ "Bea", "Ciro", "Dani", "Eva" }) do
	S.Receive("lsk", STUB.Rec{ id = "sAnaOld" .. i, k = "add", n = n, at = old + i, e = now + 55 * DAY }, "Ana")
end
S.Receive("lsk", STUB.Rec{ id = "sAnaNew1", k = "move", n = "Eva", l = "main", p = 1, at = now - 5 * DAY }, "Ana")
assert(list() == "Eva,Bea,Ciro,Dani", "the list: " .. list())
local due, day = K.SnapshotDue()
assert(due and day == math.floor((old + 1 + K.SNAPSHOT_AGE) / DAY), "due: the oldest add is over 300 days old")

-- still arriving from a catch-up: neither the automatic snapshot nor an officer's reset
S.Receive("lsk", STUB.Rec{ id = "sAnaNew2", k = "move", n = "Dani", l = "main", p = 2, at = now - 4 * DAY }, "Ana", true)
assert(S.CatchingUp("lsk") and list() == "Eva,Dani,Bea,Ciro", "a catch-up brought a move")
assert(not K.CheckSnapshot(), "no snapshot while the list arrives")
STUB.printed = {}
assert(not K.Reset("alpha") and printed(L.SK_RESET_WAIT), "an officer's reset waits too, and says so")
assert(list() == "Eva,Dani,Bea,Ciro", "nothing reset")

-- settled; the check after login writes it
STUB.Advance(S.SETTLE + 5)
assert(not S.CatchingUp("lsk"), "settled")
STUB.printed = {}
STUB.Fire("PLAYER_ENTERING_WORLD", false, true)
STUB.Advance(K.SETTLE + 5)
local g = K.SnapshotGroup(day, "main")
local part = S.Get("lsk", K.PartId(g, 1))
assert(part and part.d.k == "reset" and part.d.s == "Eva,Dani,Bea,Ciro", "the order as it stands, written by itself: " .. tostring(part and part.d.s))
assert(S.Get("lsk", K.PartId(K.SnapshotGroup(day, "os"), 1)), "both lists")
assert(part.d.at == now - 4 * DAY + 1, "it sits right after the newest move: " .. tostring(part.d.at))
assert(printed(L.SK_SNAPSHOT_DONE), "the officer is told")
assert(list() == "Eva,Dani,Bea,Ciro" and not K.SnapshotDue() and not K.CheckSnapshot(), "nobody moved, and done")
-- the other officer's copy of the same records: one group
S.Receive("lsk", STUB.Rec{ id = K.PartId(g, 1), k = "reset", l = "main", g = g, q = 1, m = 1, s = "Eva,Dani,Bea,Ciro", at = part.d.at, e = now + 365 * DAY }, "Ana")
local n = 0
for _, r in ipairs(S.List("lsk")) do if r.d.k == "reset" then n = n + 1 end end
assert(n == 2, "one record a list: " .. n)

-- the year passes: the old adds expire, the list stays
STUB.serverSkew = 60 * DAY   -- the server clock only: the timers of 60 days are not run
K.Invalidate()
assert(S.Get("lsk", "sAnaOld1") == nil and list() == "Eva,Dani,Bea,Ciro", "the old moves gone, the order kept: " .. list())
-- another officer's automatic snapshot heard live: a notice for the officers
STUB.printed = {}
local g2 = K.SnapshotGroup(day + 300, "main")
S.Receive("lsk", STUB.Rec{ id = K.PartId(g2, 1), k = "reset", l = "main", g = g2, q = 1, m = 1, s = "Eva,Dani,Bea,Ciro", at = GetServerTime() }, "Ana")
assert(printed(L.SK_SNAPSHOT_HEARD:gsub("%%s", "Ana")), "told who wrote it")
-- members never write it
STUB.iAmOfficer = false; STUB.guildRoles = { Ana = 2 }; R.InvalidateGuildRoster()
assert(not K.CheckSnapshot(), "members do not")
print("ok")
