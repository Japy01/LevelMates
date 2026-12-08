-- A member's first sighting is dated by a fresh read of the guild roster, whatever else read it a moment before (the
-- roster list is cached a minute for the board's many redraws): someone added to the guild is dated the moment the scan
-- runs. And the SK yearly snapshot's daily check, on a client with no SK list, reads nothing of the roster (it ran at
-- the same second as a test's day-long wait and left the scan a stale list: block 4's regression in inactive.test.lua).
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(1)
local I, R, K = ns.Inactive, ns.Roster, ns.SuicideKings
I.Scan()
-- something reads the roster (a redraw, an officer check), then a member joins and the scan runs at once
assert(R.GuildMembers() and R.IsGuildmate("Mario"))
STUB.guildMembers.Nuevo = true
I.Scan()
local who = ns.db.joined[ns.GuildKey()].who
assert(who.Nuevo and who.Nuevo.t == time() and not who.Nuevo.before, "dated now from a fresh read")
-- the snapshot's check with no SK list: no roster read
local reads = 0
local real, realSelf = C_Club.GetClubMembers, C_Club.GetMemberInfoForSelf
C_Club.GetClubMembers = function(...) reads = reads + 1; return real(...) end
C_Club.GetMemberInfoForSelf = function(...) reads = reads + 1; return realSelf(...) end   -- the officer check reads my own entry
R.InvalidateGuildRoster()
assert(K.CheckSnapshot() == false and reads == 0, "no SK list: nothing read: " .. reads)
-- with a list it still asks whether I am an officer (and reads the roster for that)
assert(K.Add("Mario"))
R.InvalidateGuildRoster(); reads = 0
K.CheckSnapshot()
assert(reads > 0, "a list: the officer check runs")
C_Club.GetClubMembers, C_Club.GetMemberInfoForSelf = real, realSelf
print("ok")
