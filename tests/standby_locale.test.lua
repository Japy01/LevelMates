-- Every bench string in English and in Spanish, with the same %s/%d, no | and no lone % (ns.Say runs string.format)
-- (spec 2026-12-08-levelmates-standby-design, Pruebas: "Textos: en los dos idiomas"); every BENCH_ string either
-- language has is in the list, so a string added later is checked too; both reasons start with a mark the views know
-- (whichever language the officer who wrote them used), and a whisper's reply fits in one message
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
local KEYS = { "BENCH_REASON", "BENCH_ATT_REASON", "BENCH_RULE_OFF", "BENCH_RULE_NOT_DKP", "BENCH_RULE_SAME", "BENCH_RULE_SPLIT", "BENCH_RULE_LEDGER_ep", "BENCH_RULE_LEDGER_both",
	"BENCH_RULE_ONLINE", "BENCH_RULE_ANY", "BENCH_NIGHT", "BENCH_COPY_TITLE", "BENCH_COPY_TITLE_LAST", "BENCH_COPY_LINE", "BENCH_EMPTY", "BENCH_NO_RAID",
	"BTN_LOOT_BENCH", "BTN_BENCH_ACTIONS", "TIP_BENCH_ACTIONS", "COL_BENCH_EARNED", "COL_BENCH_SINCE", "COL_BENCH_HOW", "BENCH_SINCE", "BENCH_BY_hand", "BENCH_BY_whisper",
	"SUB_LOOT_BENCH", "SUB_LOOT_BENCH_LAST", "SUB_LOOT_BENCH_NOT_LEADER", "BENCH_MENU_ADD", "BENCH_MENU_CLEAR", "BENCH_MENU_REMOVE", "BENCH_CLEAR_CONFIRM", "BENCH_REMOVE_CONFIRM",
	"BENCH_ADD_PROMPT", "BENCH_ADDED", "BENCH_CLEARED", "BENCH_ADD_BAD_name", "BENCH_ADD_BAD_group", "BENCH_ADD_BAD_full", "BENCH_ADD_BAD_officer", "BENCH_ADD_BAD_raid",
	"BENCH_RULES_HEAD", "BENCH_L_ON", "BENCH_L_ONLINE", "BENCH_L_BOSS", "BENCH_L_ATT", "BENCH_L_LEDGER", "BENCH_LEDGER_ep", "BENCH_LEDGER_both", "TIP_BENCH_RULES", "TIP_BENCH_ONLINE",
	"BENCH_L_WHISPER", "TIP_BENCH_WHISPER", "TIP_BENCH_WORDS", "BENCH_STATE_ON", "BENCH_STATE_OFF",
	"BENCH_REPLY_ON", "BENCH_REPLY_OFF", "BENCH_REPLY_GROUP", "BENCH_REPLY_NORAID", "BENCH_REPLY_FULL", "BENCH_REPLY_NOTLEADER", "BENCH_REPLY_NOTLEADER_ANY", "LOOT_AWARD_EXPIRED" }
local function marks(s) local out = {}; for m in tostring(s):gmatch("%%[sd]") do out[#out + 1] = m end; return table.concat(out) end
for _, k in ipairs(KEYS) do
	local en, es = rawget(ns.L, k), ns.LocaleES[k]
	assert(type(en) == "string" and en ~= "", "English lacks " .. k)
	assert(type(es) == "string" and es ~= "", "Spanish lacks " .. k)
	assert(marks(en) == marks(es), "the same %s/%d in both: " .. k)
	assert(not en:find("|", 1, true) and not es:find("|", 1, true), "no |: " .. k)
	assert(not en:gsub("%%[sd%%]", ""):find("%", 1, true) and not es:gsub("%%[sd%%]", ""):find("%", 1, true), "no lone %: " .. k)
	assert(pcall(string.format, en, "x", "y", "z", "w") or pcall(string.format, en, 1, 2, "z", "w") or pcall(string.format, en, 1, "y"), "formats: " .. k)
end
local listed = {}
for _, k in ipairs(KEYS) do listed[k] = true end
local function ours(k) return type(k) == "string" and (k:find("BENCH") ~= nil) end
for k in pairs(ns.LocaleES) do if ours(k) then assert(listed[k], "not in the list: " .. k) end end
for k in pairs(ns.L) do if ours(k) then assert(listed[k], "not in the list: " .. k) end end
-- each language's reasons carry a mark the views and the night's copy recognise, whoever wrote them
local SB = ns.Standby
for _, loc in ipairs({ rawget(ns.L, "BENCH_REASON"), ns.LocaleES.BENCH_REASON, rawget(ns.L, "BENCH_ATT_REASON"), ns.LocaleES.BENCH_ATT_REASON }) do
	local any = false
	for _, m in ipairs(SB.MARKS) do if loc:sub(1, #m) == m then any = true end end
	assert(any, "a known mark: " .. loc)
end
assert(ns.LocaleES.BENCH_REASON:find("^Suplente · ") and ns.LocaleES.BENCH_ATT_REASON:find("^Suplente · asistencia "), "«Suplente · [jefe]», «Suplente · asistencia [banda]»")
-- the spec's sentence, word for word in Spanish
assert(string.format(ns.LocaleES.BENCH_RULE_SAME, 100, ns.LocaleES.BENCH_RULE_LEDGER_both, ns.LocaleES.BENCH_RULE_ONLINE)
	== "Los suplentes cobran el 100 % de los puntos por jefe y de asistencia, en EPGP y DKP, si están conectados.", "the summary's sentence")
assert(string.format(ns.LocaleES.BENCH_REPLY_ON, "Forever Guild", "Núcleo de Magma") == "[Forever Guild] Apuntado como suplente de Núcleo de Magma.", "the reply")
assert(string.format(ns.LocaleES.BENCH_REPLY_NOTLEADER, "Forever Guild", "Mario") == "[Forever Guild] Solo cuenta la lista del líder de la banda: pídeselo a Mario.", "the reply to an officer who does not lead")
-- a reply fits in one whisper with a long raid name
for _, k in ipairs({ "BENCH_REPLY_ON", "BENCH_REPLY_OFF", "BENCH_REPLY_GROUP", "BENCH_REPLY_NORAID", "BENCH_REPLY_FULL", "BENCH_REPLY_NOTLEADER", "BENCH_REPLY_NOTLEADER_ANY" }) do
	for _, t in ipairs({ rawget(ns.L, k), ns.LocaleES[k] }) do assert(#string.format(t, "Forever Guild", string.rep("x", 60)) < 200, "short: " .. k) end
end
print("ok")
