-- The bench at a kill when the guild list cannot be read (empty, or the game hands it as a secret): the names were
-- checked as guildmates when they were added, and an unreadable list proves nobody offline (as the comm layer treats
-- it), so the bench is paid as usual; a readable list still drops a name that left the guild or is offline.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Mario = 4, Ana = 4, Paco = 4 }; STUB.iAmOfficer = true
STUB.guildMembers = { Tester = true, Mario = true, Ana = true, Paco = true }
STUB.memberInfo = { Ana = { presence = 1 }, Paco = { presence = 1 } }
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SB, LR, LT, R = ns.Standby, ns.LootRaid, ns.Loot, ns.Roster
R.InvalidateGuildRoster()
assert(LR.SetRules({ mode = "dkp", boss = 10, att = 5 }))
STUB.inInstance = true; STUB.instanceName = "Molten Core"; STUB.groupSize = 2
IsInGroup = function() return true end; IsInRaid = function() return true end
UnitIsGroupLeader = function(unit) return unit == "player" end
STUB.units.raid1 = { name = "Tester" }; STUB.units.raid2 = { name = "Mario" }
assert(SB.Add("Ana") and SB.Add("Paco"))
-- the list cannot be read at the kill
local realMembers = C_Club.GetClubMembers
C_Club.GetClubMembers = function() return {} end
R.InvalidateGuildRoster()
assert(R.GuildMembers() == nil, "unreadable")
assert(#SB.PayNames({}) == 2, "both still paid: " .. #SB.PayNames({}))
-- readable again: Paco left the guild, Ana went offline
C_Club.GetClubMembers = realMembers
STUB.guildMembers.Paco = nil; STUB.memberInfo.Ana = nil
R.InvalidateGuildRoster()
assert(#SB.PayNames({}) == 0, "a readable list drops both")
STUB.memberInfo.Ana = { presence = 1 }; R.InvalidateGuildRoster()
assert(table.concat(SB.PayNames({}), ",") == "Ana", "Ana online again")
print("ok")
