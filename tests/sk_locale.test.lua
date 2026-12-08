-- Every SK and !info string in English and in Spanish, with the same %s/%d, no | and no lone % (spec
-- 2026-12-08-levelmates-sk-info-design, Pruebas: "Textos: en los dos idiomas"); every SK_, INFO_ string either language
-- has is in the list, so a string added later is checked too
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
local KEYS = { "LC_MODE_sk", "LW_HEAD_SK", "BTN_LOOT_SK", "COL_SK_POS", "COL_SK_LAST", "BTN_SK_ACTIONS", "SUB_LOOT_SK", "TIP_SK_ACTIONS", "TIP_SK_LIST",
	"SK_RULE_LISTS_one", "SK_RULE_LISTS_two", "SK_RULE_DROP_all", "SK_RULE_DROP_present", "SK_RULE_NEW_bottom", "SK_RULE_NEW_random", "SK_RULE_AUTO", "SK_RULE_NOAUTO",
	"SK_LIST_one", "SK_LIST_main", "SK_LIST_os", "SK_COPY_TITLE", "SK_COPY_LINE", "SK_EMPTY", "SK_BOTH", "SK_TOOLTIP",
	"SK_BTN_MAIN", "SK_BTN_OS", "SK_BTN_MAIN_NONE", "SK_BTN_OS_NONE",
	"SK_MENU_TITLE", "SK_MENU_UP", "SK_MENU_DOWN", "SK_MENU_MOVE", "SK_MENU_REMOVE", "SK_MENU_ADD", "SK_MENU_RESET_alpha", "SK_MENU_RESET_random", "SK_MENU_RESET_current",
	"SK_RESET_CONFIRM_alpha", "SK_RESET_CONFIRM_random", "SK_RESET_CONFIRM_current", "SK_RESET_DONE", "SK_MOVE_CONFIRM", "SK_REMOVE_CONFIRM",
	"SK_ADD_PROMPT", "SK_ADDED", "SK_ADD_BAD", "SK_MOVE_PROMPT", "SK_MOVE_BAD",
	"SK_RULES_HEAD", "SK_L_LISTS", "SK_L_DROP", "SK_L_NEW", "SK_L_AUTO", "SK_LISTS_one", "SK_LISTS_two", "SK_DROP_all", "SK_DROP_present", "SK_NEW_bottom", "SK_NEW_random",
	"SK_RULES_NOTE", "SK_RESET_WAIT", "SK_SNAPSHOT_DONE", "SK_SNAPSHOT_HEARD",
	"INFO_REPLY", "INFO_DKP", "INFO_EPGP", "INFO_SK", "INFO_SR", "INFO_NOTHING", "INFO_STATE_ON", "INFO_STATE_OFF", "INFO_L_ON", "INFO_WORDS_BAD", "TIP_INFO", "TIP_INFO_WORDS" }
local function marks(s) local out = {}; for m in tostring(s):gmatch("%%[sd]") do out[#out + 1] = m end; return table.concat(out) end
for _, k in ipairs(KEYS) do
	local en, es = rawget(ns.L, k), ns.LocaleES[k]
	assert(type(en) == "string" and en ~= "", "English lacks " .. k)
	assert(type(es) == "string" and es ~= "", "Spanish lacks " .. k)
	assert(marks(en) == marks(es), "the same %s/%d in both: " .. k)
	assert(not en:find("|", 1, true) and not es:find("|", 1, true), "no |: " .. k)
	assert(not en:gsub("%%[sd%%]", ""):find("%", 1, true) and not es:gsub("%%[sd%%]", ""):find("%", 1, true), "no lone %: " .. k)
end
local listed = {}
for _, k in ipairs(KEYS) do listed[k] = true end
local function ours(k) return type(k) == "string" and (k:find("^SK_") or k:find("^TIP_SK_") or k:find("^INFO_") or k:find("^TIP_INFO")) end
for k in pairs(ns.LocaleES) do if ours(k) then assert(listed[k], "not in the list: " .. k) end end
for k in pairs(ns.L) do if ours(k) then assert(listed[k], "not in the list: " .. k) end end
-- the mode's help names sk; a whisper's line fits in one message with room for the points
assert(rawget(ns.L, "LOOT_MODE_HELP"):find("sk", 1, true) and ns.LocaleES.LOOT_MODE_HELP:find("sk", 1, true), "/lm botinmodo sk is told")
assert(#ns.LocaleES.INFO_NOTHING < 120 and #rawget(ns.L, "INFO_NOTHING") < 120, "short")
print("ok")
