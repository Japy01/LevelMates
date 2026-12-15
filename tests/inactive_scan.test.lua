-- A member's first sighting is dated by a fresh read of the guild roster, whatever else read it a moment before (the
-- roster list is cached a minute for the board's many redraws): someone added to the guild is dated the moment the scan
-- runs.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(1)
local I, R = ns.Inactive, ns.Roster
I.Scan()
-- something reads the roster (a redraw, an officer check), then a member joins and the scan runs at once
assert(R.GuildMembers() and R.IsGuildmate("Mario"))
STUB.guildMembers.Nuevo = true
I.Scan()
local who = ns.db.joined[ns.GuildKey()].who
assert(who.Nuevo and who.Nuevo.t == time() and not who.Nuevo.before, "dated now from a fresh read")
print("ok")
