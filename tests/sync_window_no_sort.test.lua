-- A type's summary is worked out on every hello (mine and every guildmate's): with no more records than its window
-- holds, the window is every record and needs no sorting (the sum does not depend on the order). Only a longer set is
-- sorted, to cut it to the newest.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local S, C = ns.Sync, ns.Comm
S.Define("twin", { class = "board", life = 86400, relayMax = 10, digest = "relayed", fields = { n = C.V.text(20) } })
local now = GetServerTime()
local s = S.Store("twin")
for i = 1, 8 do local id = "r" .. i; s[id] = { t = "twin", id = id, o = "Mario", v = now - i, e = now + 3600, d = { n = "x" } } end
local sorts, realSort = 0, table.sort
table.sort = function(...) sorts = sorts + 1; return realSort(...) end
local n1, sum1 = S.Digest("twin")
table.sort = realSort
assert(n1 == 8, "all eight")
assert(sorts == 0, "a set within its window is not sorted for its summary: " .. sorts .. " sorts")
-- over the window: sorted and cut, the same summary whatever the order
for i = 9, 14 do local id = "r" .. i; s[id] = { t = "twin", id = id, o = "Mario", v = now - i, e = now + 3600, d = { n = "x" } } end
local n2 = S.Digest("twin")
assert(n2 == 10, "cut to the window: " .. n2)
