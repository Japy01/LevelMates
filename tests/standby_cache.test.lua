-- What the bench earned is read from the books once per change (the view redraws often; without an open raid it scanned
-- both books twice a redraw): a second read with nothing new scans nothing; a new entry is seen at once.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SB, LT, S, L, R = ns.Standby, ns.Loot, ns.Sync, ns.L, ns.Roster
R.InvalidateGuildRoster()
assert(LT.Post("Ana", 10, "boss", string.format(L.BENCH_REASON, "Lucifron"), { raid = "r1" }))
local scans = 0
local realList = S.List
S.List = function(kind, ...) if kind == "lk" or kind == "le" then scans = scans + 1 end; return realList(kind, ...) end
local rows, live = SB.Rows()
assert(not live and #rows == 1 and rows[1].name == "Ana" and rows[1].dkp == 10, "the last raid's bench")
local first = scans
assert(first > 0, "read once")
SB.Rows(); SB.Rows()
assert(scans == first, "nothing new: nothing scanned again: " .. (scans - first))
assert(LT.Post("Ana", 5, "att", string.format(L.BENCH_ATT_REASON, "MC", "08/12"), { raid = "r1" }))
rows = SB.Rows()
assert(rows[1].dkp == 15 and scans > first, "a new entry: seen at once")
S.List = realList
print("ok")
