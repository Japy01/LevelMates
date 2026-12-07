-- The Rules page's SR+ column (spec 2026-12-07-levelmates-srplus-design, decision 1): with a roll or the council
-- chosen, officers see it where EPGP's and DKP's go (never with them): on or off; with it on, the bonus per time, the
-- cap, what a time is (with the reset, EPGP's, when a week), what breaks the count (three ways) and the absences
-- allowed (not when nothing breaks it), whether rolling spends it, a tie on the total; Save writes them; members read
-- the summary
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local B, LR, EP, SP, S, L, R = ns.Board, ns.LootRaid, ns.Epgp, ns.SrPlus, ns.Sync, ns.L, ns.Roster
R.InvalidateGuildRoster()
B.Toggle(); B.ShowTab("loot")
B.lootRulesButton.scripts.OnClick(B.lootRulesButton)
local P = B.lootRules
assert(P.sr and P.sr.on and P.sr.bonus and P.sr.cap and P.sr.per and P.sr.day and P.sr.miss and P.sr.grace and P.sr.spend and P.sr.tie, "the SR+ controls")
-- the council (the default mode): the column, off; nothing else of it
assert(P.sr.on:IsShown() and P.sr.on:GetText() == L.DKP_OFF and not P.sr.bonus:IsShown() and not P.sr.per:IsShown() and not P.sr.miss:IsShown()
	and not P.sr.grace:IsShown() and not P.sr.spend:IsShown() and not P.sr.tie:IsShown(), "off: only the switch")
assert(not P.dk.pricing:IsShown() and not P.ep.decay:IsShown(), "no DKP or EPGP column")
-- saving the council's rules as they are writes no SR+ record
P.save.scripts.OnClick(P.save)
assert(S.Get("lsr", "rules") == nil, "nothing changed: no lsr")
-- on: the rest, with the defaults; the reset with a week
P.sr.on.scripts.OnClick(P.sr.on)
assert(P.sr.on.checked and P.sr.on:GetText() == L.DKP_ON and P.sr.bonus:GetText() == "10" and P.sr.cap:GetText() == "50", "on: the numbers")
assert(P.sr.per:IsShown() and P.sr.per:GetText() == L.SRP_PER_week and P.sr.day:IsShown() and P.sr.day:GetText() == L.EPGP_DAY_4 and P.sr.miss:GetText() == L.SRP_MISS_switch, "a week from Wednesday, a switch loses it")
assert(P.sr.grace:IsShown() and P.sr.grace:GetText() == "3" and P.sr.spend:IsShown() and P.sr.spend:GetText() == L.DKP_OFF and P.sr.tie:GetText() == L.SRP_TIE_reroll, "3 absences, not spent, a tie rolls again")
-- a round: no reset
P.sr.per.scripts.OnClick(P.sr.per); STUB.MenuEntry(L.SRP_PER_round).cb()
assert(P.sr.per:GetText() == L.SRP_PER_round and not P.sr.day:IsShown() and not P.sr.hour:IsShown() and not P.sr.reset:IsShown(), "a round: no reset")
-- kept whatever happens: no absences to count
P.sr.miss.scripts.OnClick(P.sr.miss); STUB.MenuEntry(L.SRP_MISS_keep).cb()
assert(P.sr.miss:GetText() == L.SRP_MISS_keep and not P.sr.grace:IsShown(), "keep: no absences box")
P.sr.bonus:SetText("15"); P.sr.cap:SetText("0")
P.sr.spend.scripts.OnClick(P.sr.spend)
P.sr.tie.scripts.OnClick(P.sr.tie); STUB.MenuEntry(L.SRP_TIE_bonus).cb()
assert(P.sr.spend.checked and P.sr.spend:GetText() == L.DKP_ON and P.sr.tie:GetText() == L.SRP_TIE_bonus, "spent, the higher bonus")
-- a roll: the same column, the draft kept; DKP: DKP's instead
P.mode.scripts.OnClick(P.mode); STUB.MenuEntry(L.LC_MODE_dkp).cb()
assert(P.dk.pricing:IsShown() and not P.sr.on:IsShown() and not P.sr.per:IsShown() and not P.sr.tie:IsShown(), "DKP's column instead")
P.mode.scripts.OnClick(P.mode); STUB.MenuEntry(L.LC_MODE_roll).cb()
assert(P.sr.on:IsShown() and P.sr.per:GetText() == L.SRP_PER_round and P.sr.miss:GetText() == L.SRP_MISS_keep and P.sr.tie:GetText() == L.SRP_TIE_bonus, "a roll: the draft kept")
P.save.scripts.OnClick(P.save)
local r = SP.Rules()
assert(LR.Rules().mode == "roll" and r.on and r.bonus == 15 and r.cap == 0 and r.per == "round" and r.miss == "keep" and r.grace == 3 and r.spend and r.tie == "bonus", "saved")
assert(P.summary.text:find(string.format(L.SRP_RULE_ON_NOCAP, 15), 1, true) and P.summary.text:find(L.SRP_RULE_round, 1, true)
	and P.summary.text:find(L.SRP_RULE_SPEND, 1, true) and P.summary.text:find(L.SRP_RULE_TIE_bonus, 1, true), "the summary: " .. tostring(P.summary.text))
-- a raid without it loses it, one absence allowed
P.sr.miss.scripts.OnClick(P.sr.miss); STUB.MenuEntry(L.SRP_MISS_lose).cb()
assert(P.sr.grace:IsShown(), "lose: the absences box again")
P.sr.grace:SetText("1")
P.save.scripts.OnClick(P.save)
assert(SP.Rules().miss == "lose" and SP.Rules().grace == 1 and P.summary.text:find(string.format(L.SRP_RULE_GRACE, 1), 1, true), "lose, 1 absence")
-- back to a week on Tuesday: the day is EPGP's, written there
P.sr.per.scripts.OnClick(P.sr.per); STUB.MenuEntry(L.SRP_PER_week).cb()
assert(P.sr.reset:IsShown() and P.sr.hour:IsShown() and P.sr.hour:GetText() == "7", "a week: the reset, 07:00")
P.sr.day.scripts.OnClick(P.sr.day); STUB.MenuEntry(L.EPGP_DAY_3).cb()
P.save.scripts.OnClick(P.save)
assert(SP.Rules().per == "week" and EP.Rules().weekday == 3 and EP.Rules().resetHour == 7 and not EP.Rules().on, "the reset day in EPGP's rules, EPGP still off")
assert(P.summary.text:find(string.format(L.SRP_RULE_week, L.EPGP_DAY_3), 1, true), "Tuesday in the summary")
-- the US preset: Tuesday at 15:00, said in the summary
P.sr.reset.scripts.OnClick(P.sr.reset); STUB.MenuEntry(L.EPGP_RESET_us).cb()
P.save.scripts.OnClick(P.save)
assert(EP.Rules().weekday == 3 and EP.Rules().resetHour == 15, "US saved from SR+'s column")
assert(P.summary.text:find(string.format(L.SRP_RULE_week, string.format(L.EPGP_RESET_AT, L.EPGP_DAY_3, "15:00")), 1, true), "the hour in the summary: " .. tostring(P.summary.text))
-- off again: kept as they were
P.sr.on.scripts.OnClick(P.sr.on); P.save.scripts.OnClick(P.save)
assert(not SP.Rules().on and SP.Rules().bonus == 15 and SP.Rules().spend and not P.sr.bonus:IsShown() and not P.sr.spend:IsShown(), "off, the settings kept")
-- members: only the summary
P.sr.on.scripts.OnClick(P.sr.on); P.save.scripts.OnClick(P.save)
STUB.iAmOfficer = false; STUB.guildRoles = { Ana = 2 }; R.InvalidateGuildRoster()
B.Refresh()
assert(not P.sr.on:IsShown() and not P.sr.bonus:IsShown() and not P.sr.tie:IsShown() and P.summary:IsShown() and P.summary.text:find(string.format(L.SRP_RULE_ON_NOCAP, 15), 1, true), "members read the rules")
print("ok")
