-- Every EPGP string in English and in Spanish, with the same %s/%d, and no | (they go to chat and Discord)
-- (spec 2026-12-06-levelmates-epgp-design)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
local KEYS = { "LC_MODE_epgp", "LOOT_MODE_HELP", "EPGP_DECAY_REASON", "EPGP_DECAY_ASK", "EPGP_DECAY_APPLY", "EPGP_DECAY_LATER", "EPGP_DECAY_SKIP",
	"EPGP_DECAY_DONE", "EPGP_RULE_TEXT", "EPGP_RULE_NODECAY", "EPGP_RULE_MINEP", "EPGP_DAY_1", "EPGP_DAY_2", "EPGP_DAY_3", "EPGP_DAY_4", "EPGP_DAY_5",
	"EPGP_DAY_6", "EPGP_DAY_7", "EPGP_TOOLTIP", "EPGP_COPY_TITLE", "EPGP_COPY_LINE", "EPGP_R_main", "EPGP_R_os", "EPGP_BTN_MAIN", "EPGP_BTN_OS",
	"LW_HEAD_EPGP", "COL_PR", "COL_EP_GP", "COL_CHANGE", "EPGP_EP_GP", "EPGP_AFTER", "EPGP_GP", "EPGP_COST_NEEDED", "EPGP_KIND_ep", "EPGP_KIND_gp", "EPGP_KIND_adj",
	"EPGP_KIND_refund", "EPGP_KIND_decay", "SUB_EPGP_LEDGER", "EPGP_MENU_ADD", "EPGP_MENU_ADD_ALL", "EPGP_ADD_PROMPT", "EPGP_ADD_ALL_PROMPT",
	"EPGP_ADD_BAD", "EPGP_REFUND_CONFIRM", "EPGP_RULES_HEAD", "EPGP_L_DECAY", "EPGP_L_BASE", "EPGP_L_OS", "EPGP_L_MINEP", "EPGP_L_DAY",
	"EPGP_DECAY_NOW", "EPGP_DECAY_STATE_DONE", "EPGP_DECAY_STATE_DUE", "EPGP_DECAY_STATE_OFF", "EPGP_DECAY_NO_done", "EPGP_DECAY_NO_off",
	"EPGP_DECAY_NO_bad", "EPGP_DAY_CHANGED", "EPGP_PRICES_HEAD", "EPGP_PRICE_ADD", "EPGP_PRICE_REMOVE", "EPGP_PRICE_ROW", "EPGP_PRICE_PROMPT", "EPGP_PRICE_BAD",
	"EPGP_L_RESET", "EPGP_L_HOUR", "EPGP_RESET_CUSTOM", "EPGP_RESET_eu", "EPGP_RESET_us", "EPGP_RESET_SHORT_eu", "EPGP_RESET_SHORT_us", "EPGP_RESET_AT",
	"EPGP_SLOTS_BTN", "EPGP_SLOTS_TITLE", "EPGP_SLOTS_HELP", "EPGP_SLOTS_DEFAULTS", "EPGP_SLOTS_SAVE", "EPGP_SLOTS_SAVED", "EPGP_SLOT_h2", "EPGP_SLOT_h1", "EPGP_SLOT_big",
	"EPGP_SLOT_mid", "EPGP_SLOT_trk", "EPGP_SLOT_sml", "EPGP_SLOT_off", "EPGP_SLOT_shd", "EPGP_SLOT_rng", "EPGP_SLOT_PART", "EPGP_RULE_SLOTS" }
local function marks(s) local out = {}; for m in tostring(s):gmatch("%%[sd]") do out[#out + 1] = m end; return table.concat(out) end
for _, k in ipairs(KEYS) do
	local en, es = rawget(ns.L, k), ns.LocaleES[k]
	assert(type(en) == "string" and en ~= "", "English lacks " .. k)
	assert(type(es) == "string" and es ~= "", "Spanish lacks " .. k)
	assert(marks(en) == marks(es), "the same %s/%d in both: " .. k)
	assert(not en:find("|", 1, true) and not es:find("|", 1, true), "no |: " .. k)
end
print("ok")
