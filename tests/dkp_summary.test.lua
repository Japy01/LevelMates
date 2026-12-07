-- The rules' summary in DKP says the variants in sentences (spec 2026-12-07, Pantallas): a sealed bid with its
-- minimum, or a fixed price from the EPGP table with who wins and the off-spec percent; zero-sum and between whom;
-- the weekly decay with EPGP's reset day; nothing of it outside DKP
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local DR, LR, EP, R, L = ns.DkpRules, ns.LootRaid, ns.Epgp, ns.Roster, ns.L
R.InvalidateGuildRoster()
assert(LR.SetRules({ mode = "dkp", minBid = 5 }))
local text = LR.RulesSummary()
assert(text:find(string.format(L.LOOT_RULE_MINBID, 5), 1, true) and not text:find(L.DKP_RULE_ZS_others, 1, true), "a sealed bid, as before: " .. text)
assert(DR.SetRules({ pricing = "fixed", winner = "balance", osPct = 50, zeroSum = true, zeroWho = "others", decay = 10 }))
text = LR.RulesSummary()
assert(text:find(string.format(L.LOOT_RULE_MODE, L.LC_MODE_dkp), 1, true), "the mode: " .. text)
assert(text:find(string.format(L.DKP_RULE_FIXED, L.DKP_WIN_balance, 50), 1, true) and not text:find(string.format(L.LOOT_RULE_MINBID, 5), 1, true), "a fixed price, no minimum bid: " .. text)
assert(text:find(L.DKP_RULE_ZS_others, 1, true) and text:find(string.format(L.DKP_RULE_DECAY, 10, L.EPGP_DAY_4), 1, true), "zero-sum and the decay: " .. text)
assert(DR.SetRules({ winner = "roll", osPct = 25, zeroWho = "askers" }) and EP.SetRules({ weekday = 3 }))
text = LR.RulesSummary()
assert(text:find(string.format(L.DKP_RULE_FIXED, L.DKP_WIN_roll, 25), 1, true) and text:find(L.DKP_RULE_ZS_askers, 1, true) and text:find(string.format(L.DKP_RULE_DECAY, 10, L.EPGP_DAY_3), 1, true), "roll, askers, Tuesday: " .. text)
assert(DR.SetRules({ winner = "master", zeroWho = "all", zeroSum = true }))
text = LR.RulesSummary()
assert(text:find(string.format(L.DKP_RULE_FIXED, L.DKP_WIN_master, 25), 1, true) and text:find(L.DKP_RULE_ZS_all, 1, true), "the master, everyone: " .. text)
assert(DR.SetRules({ zeroSum = false, decay = 0 }))
text = LR.RulesSummary()
assert(not text:find(L.DKP_RULE_ZS_all, 1, true) and not text:find(string.format(L.DKP_RULE_DECAY, 10, L.EPGP_DAY_3), 1, true), "both off: " .. text)
-- in another mode the DKP settings are not said
DR.SetRules({ zeroSum = true, decay = 10 })
assert(LR.SetRules({ mode = "council" }))
text = LR.RulesSummary()
assert(not text:find(L.DKP_RULE_ZS_all, 1, true) and not text:find(string.format(L.DKP_RULE_FIXED, L.DKP_WIN_master, 25), 1, true), "council: " .. text)
print("ok")
