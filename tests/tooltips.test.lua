-- Every button of the book says what it does on hover (audit 2026-10-18)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2 }
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local B, L, GC = ns.Board, ns.L, ns.GuildChat
STUB.iAmOfficer = true
B.Toggle()
local function tipped(b, what)
	assert(b and b.scripts.OnEnter, "no tooltip on " .. what)
	GameTooltip.lines = {}
	b.scripts.OnEnter(b)
	assert(#GameTooltip.lines >= 2 and GameTooltip.lines[2] ~= "", "an empty tooltip on " .. what)
	b.scripts.OnLeave(b)
end
for _, key in ipairs({ "discordButton", "helpButton",
	"journalClear", "journalFilterButton", "journalAchButton", "togetherButton", "questsButton", "questFilterButton", "questPostButton", "memberViewButton", "memberFilterButton",
	"classShare", "classAsk", "feedCemetery", "recruitViewButton", "officerRanksButton", "recruitDaysButton", "recruitEvery", "recruitPost", "goalNew", "myGoal", "wishAdd", "giftAdd", "groupsButton", "catalogButton", "scaleUp", "scaleDown" }) do
	tipped(B[key], key)
end
GC.Open()
tipped(GC.chipAll, "chip all"); tipped(GC.chipOfficer, "chip officers")
print("ok")
