-- The Rules page shows only the rows the chosen mode uses (0.12.1): the council's answers and who votes only in
-- council, the minimum bid only in DKP with a sealed bid, reserves per person only in roll and council (where
-- reserves and SR+ count); members see none of them. The summary likewise leaves out what does not apply. The
-- reserves label is short enough to sit before its box in both languages.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2 }
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local B, LR, L, R = ns.Board, ns.LootRaid, ns.L, ns.Roster
R.InvalidateGuildRoster()
STUB.iAmOfficer = true
B.Toggle(); B.ShowTab("loot")
B.lootRulesButton.scripts.OnClick(B.lootRulesButton)
local P = B.lootRules
assert(P.rsLabel and P.votersLabel and P.minBidLabel and P.reservesLabel, "the rows' labels are kept")
local function pickMode(m) P.mode.scripts.OnClick(P.mode); STUB.MenuEntry(L["LC_MODE_" .. m]).cb() end
local function rows()
	local chips = true
	for _, chip in pairs(P.rs) do chips = chips and chip:IsShown() end
	return { responses = P.rsLabel:IsShown() and chips, voters = P.votersLabel:IsShown() and P.voters:IsShown(),
		minBid = P.minBidLabel:IsShown() and P.minBid:IsShown(), reserves = P.reservesLabel:IsShown() and P.reserves:IsShown(),
		anyResponse = P.rsLabel:IsShown() or P.rs.bis:IsShown(), anyVoters = P.votersLabel:IsShown() or P.voters:IsShown(),
		anyMinBid = P.minBidLabel:IsShown() or P.minBid:IsShown(), anyReserves = P.reservesLabel:IsShown() or P.reserves:IsShown() }
end
pickMode("council")
local s = rows()
assert(s.responses and s.voters and s.reserves and not s.anyMinBid, "council: answers, who votes, reserves; no minimum bid")
pickMode("roll")
s = rows()
assert(s.reserves and not s.anyResponse and not s.anyVoters and not s.anyMinBid, "roll: reserves only")
pickMode("dkp")
P.dk.pricing.scripts.OnClick(P.dk.pricing); STUB.MenuEntry(L.DKP_PRICING_bid).cb()
s = rows()
assert(s.minBid and not s.anyReserves and not s.anyResponse and not s.anyVoters, "DKP with a sealed bid: the minimum bid only")
P.dk.pricing.scripts.OnClick(P.dk.pricing); STUB.MenuEntry(L.DKP_PRICING_fixed).cb()
s = rows()
assert(not s.anyMinBid and not s.anyReserves, "DKP at a fixed price: no minimum bid")
for _, m in ipairs({ "epgp", "sk" }) do
	pickMode(m)
	s = rows()
	assert(not s.anyResponse and not s.anyVoters and not s.anyMinBid and not s.anyReserves, m .. ": none of the four")
end
-- the rows that apply stay where they are (the generic rows still show)
assert(P.boss:IsShown() and P.quality:IsShown() and P.timer:IsShown() and P.scope:IsShown() and P.save:IsShown(), "the common rows stay")
-- a member: nothing to edit
pickMode("council")
STUB.iAmOfficer = false; STUB.guildRoles = { Ana = 2 }; R.InvalidateGuildRoster()
B.Refresh()
s = rows()
assert(not s.anyResponse and not s.anyVoters and not s.anyMinBid and not s.anyReserves, "members see none of them")
STUB.iAmOfficer = true; STUB.guildRoles = { Tester = 2, Ana = 2 }; R.InvalidateGuildRoster()

-- the summary: reserves only in roll and council, who votes only in council, the minimum bid only with a sealed bid
local reserves = string.format(L.LOOT_RULE_RESERVES, 2)
local minBid = string.format(L.LOOT_RULE_MINBID, 1)
assert(LR.SetRules({ mode = "council", reserves = 2, minBid = 1 }))
local text = LR.RulesSummary()
assert(text:find(reserves, 1, true) and text:find(L.LOOT_RULE_VOTERS_officers, 1, true) and not text:find(minBid, 1, true), "council: " .. text)
assert(LR.SetRules({ mode = "roll" }))
text = LR.RulesSummary()
assert(text:find(reserves, 1, true) and not text:find(L.LOOT_RULE_VOTERS_officers, 1, true) and not text:find(minBid, 1, true), "roll: " .. text)
assert(LR.SetRules({ mode = "dkp" }))
text = LR.RulesSummary()
assert(not text:find(reserves, 1, true) and text:find(minBid, 1, true), "DKP: " .. text)
for _, m in ipairs({ "epgp", "sk" }) do
	assert(LR.SetRules({ mode = m }))
	text = LR.RulesSummary()
	assert(not text:find(reserves, 1, true) and not text:find(minBid, 1, true) and not text:find(L.LOOT_RULE_VOTERS_officers, 1, true), m .. ": " .. text)
end

-- the reserves label fits in the 100 px before its box (x 220 to 320): short in both languages
for _, t in ipairs({ rawget(L, "LOOT_RULE_L_RESERVES"), ns.LocaleES.LOOT_RULE_L_RESERVES }) do
	assert(type(t) == "string" and #t <= 14, "a short label: " .. tostring(t))
end
assert(ns.LocaleES.LOOT_RULE_L_RESERVES == "Reservas máx." and rawget(L, "LOOT_RULE_L_RESERVES") == "Max reserves", "the chosen words")
print("ok")
