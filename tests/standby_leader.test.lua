-- A raid leader who is not an officer keeps the raid that pays (spec 2026-12-08, block 5 review): they can close it from
-- Guild > Loot (the raid button) or /lm banda, so the attendance (the present ones' and the bench's) goes out while
-- they still lead; a member who does not lead still cannot.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 4, Ben = 2, Mario = 4, Ana = 4 }; STUB.iAmOfficer = false
STUB.guildMembers = { Tester = true, Ben = true, Mario = true, Ana = true }
STUB.memberInfo = { Ana = { presence = 1 } }
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SB, LR, B, R, L, C = ns.Standby, ns.LootRaid, ns.Board, ns.Roster, ns.L, ns.Comm
R.InvalidateGuildRoster()
STUB.Receive("LVLM2", C.Encode("lru", STUB.Rec{ id = "rules", bp = 10, ap = 5, md = "dkp" }), "GUILD", "Ben-Testrealm")
STUB.groupSize = 2
IsInGroup = function() return true end; IsInRaid = function() return true end
local leading = true
UnitIsGroupLeader = function(unit) return unit == "player" and leading end
STUB.units.raid1 = { name = "Tester" }; STUB.units.raid2 = { name = "Mario" }
-- /lm banda opens it for the leader
SlashCmdList.LEVELMATES("banda")
assert(LR.raid, "the leader opened the raid")
assert(SB.Add("Ana"))
-- the raid button, beside it the copy button
B.Toggle(); B.ShowTab("loot")
assert(B.lootRaidButton:IsShown() and B.lootRaidButton:GetText() == L.BTN_LOOT_RAID_CLOSE, "the leader sees the raid button")
assert(not B.lootRulesButton:IsShown(), "not the rules (officers)")
assert(B.lootCopyButton.point[1] == "LEFT" and B.lootCopyButton.point[2] == B.lootRaidButton, "the copy button beside it")
-- closing it: the attendance waits to be delegated (present and bench), the list is gone
local rid = LR.raid.id
B.lootRaidButton.scripts.OnClick(B.lootRaidButton)
local p = ns.char.lootAutomaticAwards
assert(not LR.raid and p[rid .. ":att"] and p[rid .. ":att:bench"] and p[rid .. ":att:bench"].names[1] == "Ana", "closed: both attendances wait")
-- a member who does not lead: no button, /lm banda refused
leading = false
B.Refresh()
assert(not B.lootRaidButton:IsShown(), "not leading: no raid button")
SlashCmdList.LEVELMATES("banda")
assert(not LR.raid, "not leading: /lm banda refused")
print("ok")
