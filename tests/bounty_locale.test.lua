-- Every bounty string in English and in Spanish, with the same %s/%d (spec 2026-12-01-levelmates-war-list-design, phase 2)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
local KEYS = { "BTY_VIEW", "BTY_SUB_ACTIVE", "BTY_SUB_CLAIMS", "BTY_SUB_OWED", "BTY_SUB_HUNTERS", "BTY_COL_TARGET", "BTY_COL_REWARD", "BTY_COL_BY",
	"BTY_COL_UNTIL", "BTY_COL_HUNTER", "BTY_COL_KILL", "BTY_COL_STATE", "BTY_COL_WHEN", "BTY_COL_OWED", "BTY_COL_ACCEPTED_BY", "BTY_COL_WEEK",
	"BTY_COL_TOTAL", "BTY_EMPTY", "BTY_EMPTY_OFFICER", "BTY_CLAIMS_EMPTY", "BTY_OWED_EMPTY", "BTY_HUNTERS_EMPTY", "BTY_GOLD", "BTY_DKP", "BTY_ONCE",
	"BTY_EACH", "BTY_UNTIL", "BTY_NO_DATE", "BTY_NO_DATE_SHORT", "BTY_ROW", "BTY_REWARD", "BTY_KILLS", "BTY_SEEN", "BTY_SEEN_AGO", "BTY_POSTED_BY",
	"BTY_ANY_OF", "BTY_POSTER", "BTY_WANTED", "BTY_TO_CHAT", "BTY_TO_DISCORD", "BTY_MENU_POSTER", "BTY_MENU_POST", "BTY_MENU_CLAIM", "BTY_MENU_PAID",
	"BTY_POST_NEW", "BTY_POST", "BTY_ACCEPT", "BTY_REJECT", "BTY_UNCLAIM", "BTY_WITHDRAW", "BTY_WITHDRAW_DISCORD", "BTY_WITHDRAW_ASK", "BTY_WITHDRAWN",
	"BTY_REJECTED", "BTY_PAID", "BTY_STATE_WAITING", "BTY_STATE_OK", "BTY_STATE_OWED", "BTY_STATE_NO", "BTY_OWED_ROW", "BTY_TT_HUNTER", "BTY_FORM_TITLE",
	"BTY_FORM_KIND", "BTY_KIND_PLAYER", "BTY_KIND_GUILD", "BTY_FORM_NAME", "BTY_FORM_GOLD", "BTY_FORM_DKP", "BTY_FORM_REPEAT", "BTY_RP_ONCE", "BTY_RP_EACH",
	"BTY_FORM_CAP", "BTY_FORM_EXPIRY", "BTY_FORM_NOTE", "BTY_EX_1D", "BTY_EX_3D", "BTY_EX_1W", "BTY_EX_2W", "BTY_EX_4W", "BTY_EX_NONE", "BTY_NOT_OFFICER",
	"BTY_NOT_LISTED", "BTY_NOT_AT_WAR", "BTY_BAD_AMOUNT", "BTY_TAKEN", "BTY_GONE", "BTY_ALREADY_OK", "BTY_BLOCKED_GONE", "BTY_BLOCKED_PAID",
	"BTY_BLOCKED_WAITING", "BTY_BLOCKED_CAP", "BTY_CLAIMS_FULL", "BTY_CLAIM_ASK", "BTY_CLAIM", "BTY_LATER", "BTY_CLAIMED", "BTY_CLAIM_LATE", "BTY_NEW_CLAIM", "BTY_YOURS_OK",
	"BTY_YOURS_NO", "BTY_DKP_REASON", "BTY_ANNOUNCE_ASK", "BTY_CHAT_HEAD", "BTY_CHAT_HEAD_GUILD", "BTY_CHAT_REWARD", "BTY_CHAT_NOTE", "BTY_CHAT_BY",
	"BTY_CHAT_CLAIM", "BTY_CHAT_BLOCKED", "BTY_CHAT_TITLE", "BTY_CHAT_COPY", "BTY_ALREADY_DKP", "BTY_CHAT_SENT", "BTY_CHAT_FAILED", "BTY_CHAT_CUT", "BTY_DC_NEW", "BTY_DC_END", "BTY_DC_SENT", "BTY_DC_FAILED", "BTY_DC_TITLE",
	"BTY_DC_COPY", "FEED_BTY", "FEED_BHD", "OPT_WAR_POSTER", "OPT_WAR_POSTER_TT" }
local function marks(s) local out = {}; for m in tostring(s):gmatch("%%[sd]") do out[#out + 1] = m end; return table.concat(out) end
for _, k in ipairs(KEYS) do
	local en, es = rawget(ns.L, k), ns.LocaleES[k]
	assert(type(en) == "string" and en ~= "", "English lacks " .. k)
	assert(type(es) == "string" and es ~= "", "Spanish lacks " .. k)
	assert(marks(en) == marks(es), "the same %s/%d in both: " .. k)
	assert(not en:find("|", 1, true) and not es:find("|", 1, true), "no | (they go to chat and Discord): " .. k)
end
