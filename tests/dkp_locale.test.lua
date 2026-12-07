-- Every DKP variants string in English and in Spanish, with the same %s/%d, and no | (they go to chat)
-- (spec 2026-12-07-levelmates-dkp-variantes-design)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
local KEYS = { "LC_MODE_dkpfix", "DKP_RULE_FIXED", "DKP_WIN_balance", "DKP_WIN_roll", "DKP_WIN_master", "DKP_RULE_ZS_others", "DKP_RULE_ZS_all",
	"DKP_RULE_ZS_askers", "DKP_RULE_DECAY", "DKP_ZS_REASON", "DKP_DECAY_REASON", "DKP_DECAY_ASK", "DKP_BTN_MAIN", "DKP_BTN_OS", "DKP_COST_NEEDED",
	"DKP_RULES_HEAD", "DKP_L_PRICING", "DKP_L_WINNER", "DKP_L_ZS", "DKP_L_ZW", "DKP_PRICING_bid", "DKP_PRICING_fixed", "DKP_WINNER_balance",
	"DKP_WINNER_roll", "DKP_WINNER_master", "DKP_ZW_others", "DKP_ZW_all", "DKP_ZW_askers", "DKP_ON", "DKP_OFF", "DKP_ZS_UNDO_LOW", "DKP_DECAY_STATE_PART" }
local function marks(s) local out = {}; for m in tostring(s):gmatch("%%[sd]") do out[#out + 1] = m end; return table.concat(out) end
for _, k in ipairs(KEYS) do
	local en, es = rawget(ns.L, k), ns.LocaleES[k]
	assert(type(en) == "string" and en ~= "", "English lacks " .. k)
	assert(type(es) == "string" and es ~= "", "Spanish lacks " .. k)
	assert(marks(en) == marks(es), "the same %s/%d in both: " .. k)
	assert(not en:find("|", 1, true) and not es:find("|", 1, true), "no |: " .. k)
	assert(not en:gsub("%%[sd%%]", ""):find("%", 1, true) and not es:gsub("%%[sd%%]", ""):find("%", 1, true), "no lone %: " .. k)
end
print("ok")
