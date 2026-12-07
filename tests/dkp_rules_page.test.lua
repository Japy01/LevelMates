-- The Rules page in DKP (spec 2026-12-07, Pantallas): with DKP chosen officers see the DKP column where EPGP's
-- goes (never both): how items go; who wins and the off-spec percent at a fixed price; zero-sum and between whom;
-- the weekly decay and the reset day (EPGP's, written there); Save writes them; "Apply decay now" and its state
-- follow the saved mode; members read the summary
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local B, LR, EP, DR, LT, L, R = ns.Board, ns.LootRaid, ns.Epgp, ns.DkpRules, ns.Loot, ns.L, ns.Roster
R.InvalidateGuildRoster()
STUB.serverSkew = -7 * 86400; LT.Post("Ana", 50, "adj", "inicio"); STUB.serverSkew = 0   -- last week: cut at this week's reset
B.Toggle(); B.ShowTab("loot")
B.lootRulesButton.scripts.OnClick(B.lootRulesButton)
local P = B.lootRules
assert(P.dk and P.dk.pricing and P.dk.winner and P.dk.os and P.dk.zs and P.dk.zw and P.dk.decay and P.dk.day and P.dk.decayNow and P.dk.decayState, "the DKP controls")
assert(not P.dk.pricing:IsShown(), "hidden outside DKP")
-- choose DKP: the column, with the rules; EPGP's stays hidden
P.mode.scripts.OnClick(P.mode); STUB.MenuEntry(L.LC_MODE_dkp).cb()
assert(P.dk.pricing:IsShown() and P.dk.pricing:GetText() == L.DKP_PRICING_bid and P.dk.decay:IsShown() and P.dk.decay:GetText() == "0" and P.dk.day:GetText() == L.EPGP_DAY_4, "shown with the rules")
assert(not P.dk.winner:IsShown() and not P.dk.os:IsShown() and not P.dk.zw:IsShown() and P.dk.zs:GetText() == L.DKP_OFF, "a sealed bid, zero-sum off: who wins and between whom hidden")
assert(not P.dk.decayNow:IsShown() and not P.ep.decay:IsShown(), "decay button waits for the saved mode; no EPGP column")
-- a fixed price: who wins and the off-spec percent show
P.dk.pricing.scripts.OnClick(P.dk.pricing); STUB.MenuEntry(L.DKP_PRICING_fixed).cb()
assert(P.dk.winner:IsShown() and P.dk.os:IsShown() and P.dk.os:GetText() == "50" and P.dk.winner:GetText() == L.DKP_WINNER_balance, "fixed: who wins, off-spec")
P.dk.winner.scripts.OnClick(P.dk.winner); STUB.MenuEntry(L.DKP_WINNER_roll).cb()
P.dk.os:SetText("30")
-- zero-sum on: between whom shows
P.dk.zs.scripts.OnClick(P.dk.zs)
assert(P.dk.zs.checked and P.dk.zs:GetText() == L.DKP_ON and P.dk.zw:IsShown() and P.dk.zw:GetText() == L.DKP_ZW_others, "zero-sum on")
P.dk.zw.scripts.OnClick(P.dk.zw); STUB.MenuEntry(L.DKP_ZW_askers).cb()
P.dk.decay:SetText("10")
P.dk.reset.scripts.OnClick(P.dk.reset); STUB.MenuEntry(L.EPGP_RESET_us).cb()
assert(P.dk.day:GetText() == L.EPGP_DAY_3 and P.dk.hour:GetText() == "15", "the US preset: Tuesday 15:00")
-- EPGP chosen for a moment: its column instead; back to DKP keeps the draft
P.mode.scripts.OnClick(P.mode); STUB.MenuEntry(L.LC_MODE_epgp).cb()
assert(P.ep.decay:IsShown() and not P.dk.pricing:IsShown(), "EPGP's column instead")
P.mode.scripts.OnClick(P.mode); STUB.MenuEntry(L.LC_MODE_dkp).cb()
assert(P.dk.pricing:GetText() == L.DKP_PRICING_fixed and P.dk.winner:GetText() == L.DKP_WINNER_roll and P.dk.zw:GetText() == L.DKP_ZW_askers, "the draft kept")
P.save.scripts.OnClick(P.save)
local r = DR.Rules()
assert(LR.Rules().mode == "dkp" and r.pricing == "fixed" and r.winner == "roll" and r.osPct == 30 and r.zeroSum and r.zeroWho == "askers" and r.decay == 10, "saved")
assert(EP.Rules().weekday == 3 and EP.Rules().resetHour == 15 and not EP.Rules().on, "the reset written in EPGP's rules, EPGP still off")
assert(P.summary.text:find(string.format(L.DKP_RULE_FIXED, L.DKP_WIN_roll, 30), 1, true) and P.summary.text:find(L.DKP_RULE_ZS_askers, 1, true)
	and P.summary.text:find(string.format(L.DKP_RULE_DECAY, 10, string.format(L.EPGP_RESET_AT, L.EPGP_DAY_3, "15:00")), 1, true), "the summary: " .. tostring(P.summary.text))
-- the decay button and its state, now that DKP is saved
assert(P.dk.decayNow:IsShown() and P.dk.decayState:IsShown() and P.dk.decayState.text == L.EPGP_DECAY_STATE_DUE, "due this week")
P.dk.decayNow.scripts.OnClick(P.dk.decayNow)
assert(DR.DecayOf(EP.WeekStart()) and LT.Balance("Ana") == 45 and P.dk.decayState.text:find(ns.Me(), 1, true), "applied, by me: " .. tostring(P.dk.decayState.text))
-- members: only the summary
STUB.iAmOfficer = false; STUB.guildRoles = { Ana = 2 }; R.InvalidateGuildRoster()
B.Refresh()
assert(not P.dk.pricing:IsShown() and not P.dk.decayNow:IsShown() and P.summary:IsShown(), "members read the rules")
print("ok")
