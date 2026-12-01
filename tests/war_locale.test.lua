-- Every war list string in English and in Spanish, with the same %s/%d, and /lm guerra in the command list
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
local KEYS = { "TAB_WAR", "HEAD_WAR", "SUB_WAR", "SEARCH_WAR", "WAR_COL_KILLS", "WAR_COL_DETAILS", "WAR_COL_SEEN_WHERE", "WAR_COL_SEEN",
	"WAR_COL_GUILD", "WAR_COL_BY", "WAR_COL_SINCE", "WAR_VIEW_KILLERS", "WAR_VIEW_GUILDS", "WAR_MY_LIST", "WAR_GUILD_LIST", "WAR_ADD", "WAR_DECLARE",
	"WAR_KILLERS_EMPTY", "WAR_MINE_EMPTY", "WAR_GUILDS_EMPTY", "WAR_BY", "WAR_TT_VICTIM", "WAR_MENU_TO_MINE", "WAR_MENU_TO_GUILD", "WAR_MENU_REMOVE",
	"WAR_MENU_REMOVE_MINE", "WAR_MENU_REMOVE_ALL", "WAR_CUT", "WAR_MENU_RETIRE", "WAR_ADD_PROMPT", "WAR_DECLARE_PROMPT", "WAR_TO_MINE", "WAR_TO_GUILD", "WAR_NO", "WAR_DEATH_ASK",
	"WAR_DEATH_AGAIN", "WAR_DEATH_AGAIN_MINE", "WAR_ADDED_MINE", "WAR_ADDED_GUILD", "WAR_REMOVED", "WAR_REMOVED_MINE", "WAR_DECLARED", "WAR_RETIRED", "WAR_NOT_FOUND", "WAR_WHICH",
	"WAR_BAD_NAME", "WAR_IS_MATE", "WAR_NOT_OFFICER", "WAR_OWN_GUILD", "WAR_CMD_USAGE", "WAR_ALERT_KILLER", "WAR_ALERT_GUILD", "WAR_ALERT_MINE",
	"WAR_SIGHTED", "WAR_WHO_KILLER", "WAR_WHO_GUILD", "OPT_NOTICE_WAR", "OPT_WAR_SKULL", "OPT_WAR_SKULL_TT", "OPT_WAR_SCREEN", "OPT_WAR_SCREEN_TT",
	"OPT_WAR_SOUND", "OPT_WAR_SOUND_TT", "OPT_WAR_CHAT", "OPT_WAR_CHAT_TT", "OPT_WAR_SIGHT_SCREEN", "OPT_WAR_SIGHT_SCREEN_TT", "OPT_WAR_ASK", "OPT_WAR_ASK_TT" }
local function marks(s) local out = {}; for m in tostring(s):gmatch("%%[sd]") do out[#out + 1] = m end; return table.concat(out) end
for _, k in ipairs(KEYS) do
	local en, es = rawget(ns.L, k), ns.LocaleES[k]
	assert(type(en) == "string" and en ~= "", "English lacks " .. k)
	assert(type(es) == "string" and es ~= "", "Spanish lacks " .. k)
	assert(marks(en) == marks(es), "the same %s/%d in both: " .. k)
end
local function listed(list, cmd) for _, c in ipairs(list) do if c[1] == cmd then return true end end; return false end
assert(listed(ns.L.CMD_LIST, "war") and listed(ns.LocaleES.CMD_LIST, "guerra"), "the command in /lm help")
