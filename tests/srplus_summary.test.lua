-- The rules' summary says SR+ in sentences (spec 2026-12-07-levelmates-srplus-design, decision 5): the bonus per time
-- and its cap (or none), what a time is (a week from EPGP's reset day, or a round), what missing a time does; nothing
-- of it when off, nor in DKP or EPGP (SR+ goes with a roll or the council)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SP, LR, EP, R, L = ns.SrPlus, ns.LootRaid, ns.Epgp, ns.Roster, ns.L
R.InvalidateGuildRoster()
assert(LR.SetRules({ mode = "roll", reserves = 2 }))
local text = LR.RulesSummary()
assert(text:find(string.format(L.LOOT_RULE_RESERVES, 2), 1, true) and not text:find("SR+", 1, true), "off: the reserves as before: " .. text)
assert(SP.SetRules({ on = true }))
text = LR.RulesSummary()
assert(text:find(string.format(L.SRP_RULE_ON, 10, 50), 1, true) and text:find(string.format(L.SRP_RULE_week, L.EPGP_DAY_4), 1, true)
	and text:find(L.SRP_RULE_lose, 1, true), "the defaults: +10 up to +50, a week from Wednesday, missing loses it: " .. text)
assert(SP.SetRules({ bonus = 25, cap = 0, per = "round", miss = "keep" }))
text = LR.RulesSummary()
assert(text:find(string.format(L.SRP_RULE_ON_NOCAP, 25), 1, true) and text:find(L.SRP_RULE_round, 1, true) and text:find(L.SRP_RULE_keep, 1, true)
	and not text:find(L.SRP_RULE_lose, 1, true), "+25, no cap, a round, kept: " .. text)
assert(SP.SetRules({ per = "week" }) and EP.SetRules({ weekday = 3 }))
assert(LR.RulesSummary():find(string.format(L.SRP_RULE_week, L.EPGP_DAY_3), 1, true), "EPGP's reset day: Tuesday")
assert(LR.SetRules({ mode = "council" }) and LR.RulesSummary():find(string.format(L.SRP_RULE_ON_NOCAP, 25), 1, true), "the council too")
assert(LR.SetRules({ mode = "dkp" }) and not LR.RulesSummary():find("SR+", 1, true), "DKP: not said")
assert(LR.SetRules({ mode = "epgp" }) and not LR.RulesSummary():find("SR+", 1, true), "EPGP: not said")
assert(LR.SetRules({ mode = "roll" }) and SP.SetRules({ on = false }) and not LR.RulesSummary():find("SR+", 1, true), "off again")
print("ok")
