-- The Rules page's SK column (spec 2026-12-08-levelmates-sk-info-design, SK 2): with SK chosen, officers see it where
-- EPGP's, DKP's and SR+'s go (never with them): one list or two, where the winner drops, where newcomers enter,
-- automatic entry; Save writes them and turns SK on (and EPGP off); members read the summary
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local B, LR, EP, K, S, L, R = ns.Board, ns.LootRaid, ns.Epgp, ns.SuicideKings, ns.Sync, ns.L, ns.Roster
R.InvalidateGuildRoster()
B.Toggle(); B.ShowTab("loot")
B.lootRulesButton.scripts.OnClick(B.lootRulesButton)
local P = B.lootRules
assert(P.sk and P.sk.lists and P.sk.drop and P.sk.newcomers and P.sk.auto, "the SK controls")
-- the council (the default mode): no SK column
assert(not P.sk.lists:IsShown() and not P.sk.auto:IsShown(), "council: no SK column")
-- EPGP saved first, then SK chosen: SK's column alone, with the defaults
assert(LR.SetRules({ mode = "epgp" })); P.draft.loaded = nil; B.Refresh()
P.mode.scripts.OnClick(P.mode); STUB.MenuEntry(L.LC_MODE_sk).cb()
assert(P.sk.lists:IsShown() and not P.ep.decay:IsShown() and not P.dk.pricing:IsShown() and not P.sr.on:IsShown(), "SK's column alone")
assert(P.sk.lists:GetText() == L.SK_LISTS_one and P.sk.drop:GetText() == L.SK_DROP_all and P.sk.newcomers:GetText() == L.SK_NEW_bottom
	and P.sk.auto.checked and P.sk.auto:GetText() == L.DKP_ON, "the defaults: " .. tostring(P.sk.lists:GetText()))
-- every choice
P.sk.lists.scripts.OnClick(P.sk.lists); STUB.MenuEntry(L.SK_LISTS_two).cb()
P.sk.drop.scripts.OnClick(P.sk.drop); STUB.MenuEntry(L.SK_DROP_present).cb()
P.sk.newcomers.scripts.OnClick(P.sk.newcomers); STUB.MenuEntry(L.SK_NEW_random).cb()
P.sk.auto.scripts.OnClick(P.sk.auto)
assert(P.sk.lists:GetText() == L.SK_LISTS_two and P.sk.drop:GetText() == L.SK_DROP_present and P.sk.newcomers:GetText() == L.SK_NEW_random and P.sk.auto:GetText() == L.DKP_OFF, "chosen")
assert(not K.Rules().on, "nothing saved before Save")
P.save.scripts.OnClick(P.save)
local r = K.Rules()
assert(LR.Rules().mode == "sk" and r.on and r.lists == "two" and r.drop == "present" and r.newcomers == "random" and not r.auto and not EP.Rules().on, "saved, EPGP off")
assert(S.Get("lru", "rules").d.md ~= "sk", "lru keeps a released value")
assert(P.summary.text:find(L.SK_RULE_LISTS_two, 1, true) and P.summary.text:find(L.SK_RULE_DROP_present, 1, true) and P.summary.text:find(L.SK_RULE_NOAUTO, 1, true), "the summary: " .. tostring(P.summary.text))
-- DKP: DKP's column instead; the draft kept
P.mode.scripts.OnClick(P.mode); STUB.MenuEntry(L.LC_MODE_dkp).cb()
assert(P.dk.pricing:IsShown() and not P.sk.lists:IsShown(), "DKP's column instead")
P.mode.scripts.OnClick(P.mode); STUB.MenuEntry(L.LC_MODE_sk).cb()
assert(P.sk.lists:GetText() == L.SK_LISTS_two, "the draft kept")
-- saving another mode turns SK off and keeps its settings
P.mode.scripts.OnClick(P.mode); STUB.MenuEntry(L.LC_MODE_roll).cb()
P.save.scripts.OnClick(P.save)
assert(LR.Rules().mode == "roll" and not K.Rules().on and K.Rules().lists == "two", "off, the settings kept")
-- members: only the summary
assert(LR.SetRules({ mode = "sk" }))
STUB.iAmOfficer = false; STUB.guildRoles = { Ana = 2 }; R.InvalidateGuildRoster()
P.draft.loaded = nil; B.Refresh()
assert(not P.sk.lists:IsShown() and not P.sk.auto:IsShown() and P.summary:IsShown() and P.summary.text:find(L.SK_RULE_LISTS_two, 1, true), "members read the rules")
print("ok")
