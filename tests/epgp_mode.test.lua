-- EPGP as a mode (spec 2026-12-06): the rules' summary says it in sentences; /lm botinmodo epgp; the raid
-- leader's automatic boss and attendance points go to EP, not DKP (decision: the same points the rules give);
-- an item's tooltip says its GP in EPGP; the standings as text for Discord
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Mario = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local EP, LT, LR, R, L = ns.Epgp, ns.Loot, ns.LootRaid, ns.Roster, ns.L
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
-- the slash command
SlashCmdList.LEVELMATES("botinmodo epgp")
assert(LR.Rules().mode == "epgp", "/lm botinmodo epgp")
assert(LR.SetRules({ boss = 10, att = 5 }), "10 a boss, 5 attendance")
local text = LR.RulesSummary()
assert(text:find(string.format(L.LOOT_RULE_MODE, L.LC_MODE_epgp), 1, true) and text:find(string.format(L.EPGP_RULE_TEXT, 10, L.EPGP_DAY_4, 100, 50), 1, true), "the summary: " .. text)
EP.SetRules({ decay = 0, minEP = 30 })
text = LR.RulesSummary()
assert(text:find(string.format(L.EPGP_RULE_NODECAY, 100, 50), 1, true) and text:find(string.format(L.EPGP_RULE_MINEP, 30), 1, true), "no decay, a minimum: " .. text)
EP.SetRules({ decay = 10, minEP = 0 })
-- a boss kill as raid leader inside: EP, no DKP; closing the raid: attendance EP
STUB.inInstance = true; STUB.instanceName = "Núcleo de Magma"; STUB.groupSize = 3
IsInGroup = function() return true end; IsInRaid = function() return true end
UnitIsGroupLeader = function(unit) return unit == "player" end
STUB.units.raid1 = { name = "Tester" }; STUB.units.raid2 = { name = "Mario" }; STUB.units.raid3 = { name = "Luis" }
STUB.Fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)
assert(select(1, EP.Of("Mario")) == 10 and select(1, EP.Of("Luis")) == 10 and LT.Balance("Mario") == 0, "boss EP, no DKP: " .. select(1, EP.Of("Mario")))
assert(EP.Ledger("Mario")[1].k == "ep" and EP.Ledger("Mario")[1].r == "Lucifron", "the entry names the boss")
LR.Stop()
assert(select(1, EP.Of("Mario")) == 15 and LT.Balance("Mario") == 0, "attendance EP on closing")
-- the tooltip, only in EPGP
GameTooltip.lines = {}
STUB.TooltipPost(Enum.TooltipDataType.Item, GameTooltip, { id = 9101 })
assert(table.concat(GameTooltip.lines, "\n"):find(string.format(L.EPGP_TOOLTIP, 56, 28), 1, true), "the tooltip says the GP: " .. table.concat(GameTooltip.lines, " | "))
LR.SetRules({ mode = "dkp" })
GameTooltip.lines = {}
STUB.TooltipPost(Enum.TooltipDataType.Item, GameTooltip, { id = 9101 })
assert(not table.concat(GameTooltip.lines, "\n"):find("GP", 1, true), "not in DKP")
-- Discord text
local copy = EP.StandingsText()
assert(copy:find(string.format(L.EPGP_COPY_LINE, "Mario", "15.0", "0.0", "0.15"), 1, true) and not copy:find("|", 1, true), "the text: " .. copy)
print("ok")
