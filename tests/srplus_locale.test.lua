-- Every SR+ string, and the verified rolls' two, in English and in Spanish, with the same %s/%d, no | and no lone %
-- (spec 2026-12-07-levelmates-srplus-design, Pruebas: "Textos: en los dos idiomas")
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
local KEYS = { "SRP_RULE_ON", "SRP_RULE_ON_NOCAP", "SRP_RULE_week", "SRP_RULE_round", "SRP_RULE_switch", "SRP_RULE_lose", "SRP_RULE_keep",
	"SRP_RULE_GRACE", "SRP_RULE_NOGRACE", "SRP_RULE_SPEND", "SRP_RULE_TIE_reroll", "SRP_RULE_TIE_bonus", "SRP_RULES_HEAD", "SRP_L_ON", "SRP_L_BONUS",
	"SRP_L_CAP", "SRP_L_PER", "SRP_L_MISS", "SRP_L_GRACE", "SRP_L_SPEND", "SRP_L_TIE", "SRP_PER_week", "SRP_PER_round", "SRP_MISS_switch",
	"SRP_MISS_lose", "SRP_MISS_keep", "SRP_TIE_reroll", "SRP_TIE_bonus", "SRP_BTN_ROLL", "SRP_TOTAL", "SRP_PLUS", "SRP_TIED", "SRP_TIE_NOTE", "SRP_TIEBREAK",
	"TIP_SRP_ROLL", "SRP_COL", "SRP_TOOLTIP", "LS_ROLL_UNSEEN", "LW_ROLL_UNSEEN_TIP", "LW_ROLLS_N", "LW_ROLL_MULTI_TIP" }
local function marks(s) local out = {}; for m in tostring(s):gmatch("%%[sd]") do out[#out + 1] = m end; return table.concat(out) end
for _, k in ipairs(KEYS) do
	local en, es = rawget(ns.L, k), ns.LocaleES[k]
	assert(type(en) == "string" and en ~= "", "English lacks " .. k)
	assert(type(es) == "string" and es ~= "", "Spanish lacks " .. k)
	assert(marks(en) == marks(es), "the same %s/%d in both: " .. k)
	assert(not en:find("|", 1, true) and not es:find("|", 1, true), "no |: " .. k)
	assert(not en:gsub("%%[sd%%]", ""):find("%", 1, true) and not es:gsub("%%[sd%%]", ""):find("%", 1, true), "no lone %: " .. k)
end
-- every SRP_ key either language has is in the list (a string added later is checked too)
local listed = {}
for _, k in ipairs(KEYS) do listed[k] = true end
for k in pairs(ns.LocaleES) do if k:find("^SRP_") or k:find("^TIP_SRP_") then assert(listed[k], "not in the list: " .. k) end end
for k in pairs(ns.L) do if type(k) == "string" and (k:find("^SRP_") or k:find("^TIP_SRP_")) then assert(listed[k], "not in the list: " .. k) end end
-- the reset day or hour changed: the warning says SR+'s weeks move too
assert(rawget(ns.L, "EPGP_DAY_CHANGED"):find("SR+", 1, true) and ns.LocaleES.EPGP_DAY_CHANGED:find("SR+", 1, true), "the reset warning names SR+")
print("ok")
