-- Where the bench is seen (spec 2026-12-08-levelmates-standby-design, decision 5): Guild > Loot has a "Bench" view of
-- the open raid's list (name, what each earned tonight, since when, how); officers add by name, take off and empty it,
-- each after a confirmation; members only read it (from the book: who was paid as bench in the last raid); its copy
-- for Discord; the night's copy and the raid export mark bench entries; the Rules page has the bench's section (on,
-- percent of a boss, percent of attendance, book, online) in EPGP and DKP only, clear of the other columns, and the
-- personal !suplente switch under !info's; the summary says it in a sentence
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Mario = 4, Luis = 4, Ana = 4, Paco = 4 }; STUB.iAmOfficer = true
STUB.guildMembers = { Tester = true, Mario = true, Luis = true, Ana = true, Paco = true }
STUB.memberInfo = { Ana = { presence = 1 }, Paco = { presence = 1 } }
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SB, B, LR, LT, EP, R, L = ns.Standby, ns.Board, ns.LootRaid, ns.Loot, ns.Epgp, ns.Roster, ns.L
R.InvalidateGuildRoster()
local function rows()
	local out = {}
	for _, r in ipairs(B.rows) do if r.button:IsShown() then out[#out + 1] = r end end
	return out
end

------------------------------------------------------------------ the summary
assert(LR.SetRules({ mode = "dkp", boss = 10, att = 5 }))
local text = LR.RulesSummary()
assert(text:find(string.format(L.BENCH_RULE_SAME, 100, L.BENCH_RULE_LEDGER_both, L.BENCH_RULE_ONLINE), 1, true), "DKP, the defaults: " .. text)
assert(SB.SetRules({ boss = 50, att = 25, online = false }))
text = LR.RulesSummary()
assert(text:find(string.format(L.BENCH_RULE_SPLIT, 50, 25, L.BENCH_RULE_LEDGER_both, L.BENCH_RULE_ANY), 1, true), "split, online or not: " .. text)
assert(SB.SetRules({ ledger = "ep" }))
assert(LR.RulesSummary():find(L.BENCH_RULE_NOT_DKP, 1, true), "EPGP only in a DKP raid: nothing")
assert(LR.SetRules({ mode = "epgp" }))
assert(LR.RulesSummary():find(string.format(L.BENCH_RULE_SPLIT, 50, 25, L.BENCH_RULE_LEDGER_ep, L.BENCH_RULE_ANY), 1, true), "EPGP: " .. LR.RulesSummary())
assert(SB.SetRules({ on = false }))
assert(LR.RulesSummary():find(L.BENCH_RULE_OFF, 1, true), "off")
assert(LR.SetRules({ mode = "council" }))
text = LR.RulesSummary()
assert(not text:find(L.BENCH_RULE_OFF, 1, true) and not text:find(L.BENCH_RULE_LEDGER_ep, 1, true), "council: nothing of the bench")
assert(SB.SetRules({ on = true, boss = 100, att = 100, ledger = "both", online = true }))

------------------------------------------------------------------ the Rules page
B.Toggle(); B.ShowTab("loot")
B.lootRulesButton.scripts.OnClick(B.lootRulesButton)
local P = B.lootRules
assert(P.sb and P.sb.on and P.sb.boss and P.sb.att and P.sb.ledger and P.sb.online, "the bench's controls")
assert(not P.sb.on:IsShown() and not P.sb.boss:IsShown(), "council: no bench section")
-- clear of the other columns: right of x 470, below EPGP's price rows (down to y -322); the switch under !info's
for _, x in ipairs(P.sb.all) do
	local pt = x.point
	assert(pt and pt[1] == "TOPLEFT" and pt[2] >= 470 and pt[3] <= -326, "the bench section's place: " .. tostring(pt and pt[2]) .. "," .. tostring(pt and pt[3]))
end
-- the panel holds the whole section (its lowest row ends near y -420)
assert(B.lootRulesPanel:GetHeight() >= 430, "the panel's height: " .. tostring(B.lootRulesPanel:GetHeight()))
-- the labels fit before their controls (small font, about 5.5 px a character): the switch's 136 px like !info's, the
-- percents' 110 px (left) and 120 px (right)
local function chars(t) local n = 0; for _ in tostring(t):gmatch("[^\128-\191]") do n = n + 1 end; return n end
for _, loc in ipairs({ ns.LocaleES, setmetatable({}, { __index = function(_, k) return rawget(L, k) end }) }) do
	assert(chars(loc.BENCH_L_WHISPER) <= chars(loc.INFO_L_ON), "the switch's label: " .. loc.BENCH_L_WHISPER)
	assert(chars(loc.BENCH_L_BOSS) <= 18 and chars(loc.BENCH_L_ON) <= 18 and chars(loc.BENCH_L_LEDGER) <= 18, "left labels: " .. loc.BENCH_L_BOSS)
	assert(chars(loc.BENCH_L_ATT) <= 20 and chars(loc.BENCH_L_ONLINE) <= 20, "right labels: " .. loc.BENCH_L_ATT)
end
assert(P.bench.point[2] == 270 and P.bench.point[3] == -242 and P.benchWords.point[2] == 334 and P.benchWords.point[3] == -242 and P.benchLabel.point[2] == 134, "under !info's row")
-- DKP: shown with the defaults
P.mode.scripts.OnClick(P.mode); STUB.MenuEntry(L.LC_MODE_dkp).cb()
assert(P.sb.on:IsShown() and P.sb.boss:IsShown() and P.sb.ledger:IsShown() and P.sb.online:IsShown() and P.dk.pricing:IsShown(), "DKP: shown, beside DKP's column")
assert(P.sb.on.checked and P.sb.on:GetText() == L.DKP_ON and P.sb.boss:GetText() == "100" and P.sb.att:GetText() == "100"
	and P.sb.ledger:GetText() == L.BENCH_LEDGER_both and P.sb.online.checked, "the defaults")
-- every choice, written on Save
P.sb.boss:SetText("60"); P.sb.att:SetText("30")
P.sb.ledger.scripts.OnClick(P.sb.ledger); STUB.MenuEntry(L.BENCH_LEDGER_ep).cb()
P.sb.online.scripts.OnClick(P.sb.online)
assert(P.sb.ledger:GetText() == L.BENCH_LEDGER_ep and P.sb.online:GetText() == L.DKP_OFF, "chosen")
assert(SB.Rules().boss == 100, "nothing saved before Save")
P.save.scripts.OnClick(P.save)
local r = SB.Rules()
assert(r.on and r.boss == 60 and r.att == 30 and r.ledger == "ep" and not r.online, "saved: " .. r.boss .. " " .. r.ledger)
-- off hides the details
P.sb.on.scripts.OnClick(P.sb.on)
assert(not P.sb.boss:IsShown() and not P.sb.ledger:IsShown() and P.sb.on:IsShown(), "off: only the switch")
P.save.scripts.OnClick(P.save)
assert(not SB.Rules().on, "off saved")
P.sb.on.scripts.OnClick(P.sb.on); P.save.scripts.OnClick(P.save)
assert(SB.Rules().on, "on again")
-- EPGP: shown; SK and a roll: not
P.mode.scripts.OnClick(P.mode); STUB.MenuEntry(L.LC_MODE_epgp).cb()
assert(P.sb.on:IsShown() and P.ep.decay:IsShown(), "EPGP: shown")
P.mode.scripts.OnClick(P.mode); STUB.MenuEntry(L.LC_MODE_sk).cb()
assert(not P.sb.on:IsShown(), "SK: not")
P.mode.scripts.OnClick(P.mode); STUB.MenuEntry(L.LC_MODE_roll).cb()
assert(not P.sb.on:IsShown(), "a roll: not")
P.mode.scripts.OnClick(P.mode); STUB.MenuEntry(L.LC_MODE_dkp).cb()
-- the !suplente switch and words: the officer's own, saved at once
assert(P.bench:IsShown() and not P.bench.checked and P.bench:GetText() == L.DKP_OFF and P.benchWords:GetText() == "!suplente !bench", "off by default, the words")
P.bench.scripts.OnClick(P.bench)
assert(SB.On() and P.bench:GetText() == L.DKP_ON, "on from the page")
P.benchWords:SetText("!banca"); P.benchWords.scripts.OnEnterPressed(P.benchWords)
assert(SB.WordsText() == "!banca" and SB.OffWordsText() == "!nobanca", "the words from the page")
P.benchWords:SetText(""); P.benchWords.scripts.OnEnterPressed(P.benchWords)
assert(SB.WordsText() == "!suplente !bench", "empty: the defaults")
-- the summary moves below the two rows for officers
assert(P.summaryHead.point[3] <= -270, "the summary below the switches: " .. tostring(P.summaryHead.point[3]))
assert(SB.SetRules({ boss = 100, att = 100, ledger = "both", online = true }))
P.draft.loaded = nil

------------------------------------------------------------------ the view
STUB.inInstance = true; STUB.instanceName = "Núcleo de Magma"; STUB.groupSize = 3
IsInGroup = function() return true end; IsInRaid = function() return true end
UnitIsGroupLeader = function(unit) return unit == "player" end
STUB.units.raid1 = { name = "Tester" }; STUB.units.raid2 = { name = "Mario" }; STUB.units.raid3 = { name = "Luis" }
local views = {}
for _, v in ipairs(B.LOOT_VIEWS) do views[v.value] = v.label end
assert(views.bench == L.BTN_LOOT_BENCH, "a view of its own")
B.lootViewButton.scripts.OnClick(B.lootViewButton); STUB.MenuEntry(L.BTN_LOOT_BENCH).cb()
assert(B.lootView == "bench" and B.lootViewButton:GetText() == string.format(L.BTN_VIEW_FMT, L.BTN_LOOT_BENCH), "picked")
assert(#rows() == 0 and B.lootBenchButton:IsShown(), "empty; the officers' button")
-- add by name from the button, the popup's name box (a start of a name is enough)
B.lootBenchButton.scripts.OnClick(B.lootBenchButton)
STUB.MenuEntry(L.BENCH_MENU_ADD).cb()
STUB.lastDialog.EditBox:SetText("an"); STUB.PressPopup(1); STUB.Advance(1)
assert(SB.Has("Ana") and LR.raid, "Ana added (and the raid opened)")
B.lootBenchButton.scripts.OnClick(B.lootBenchButton)
STUB.MenuEntry(L.BENCH_MENU_ADD).cb()
STUB.lastDialog.EditBox:SetText("Paco"); STUB.PressPopup(1); STUB.Advance(1)
B.Refresh()
local rs = rows()
assert(#rs == 2 and rs[1].name.text == "Ana" and rs[2].name.text == "Paco", "the list, earliest first: " .. tostring(rs[1] and rs[1].name.text))
assert(rs[1].group.text == L.BENCH_BY_hand and rs[1].zone.text:find(date("%H:%M", ns.char.lootRaid.bench.Ana.since), 1, true), "how and since when")
assert(B.headText[1].text == L.COL_NAME and B.headText[2].text == L.COL_BENCH_EARNED and B.headText[3].text == L.COL_BENCH_SINCE and B.headText[4].text == L.COL_BENCH_HOW, "the heads")
assert(B.subtitle.text == string.format(L.SUB_LOOT_BENCH, "Núcleo de Magma") or B.subtitle.text == string.format(L.SUB_LOOT_BENCH, LR.raid.name), "the subtitle: " .. tostring(B.subtitle.text))
-- a kill: what each earned tonight
STUB.Fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)
B.Refresh(); rs = rows()
assert(rs[1].level.text == "+10" and rs[2].level.text == "+10", "earned tonight: " .. tostring(rs[1].level.text))
-- take off, after a confirmation
B.OpenLootMenu(rs[2].button.lootEntry)
STUB.MenuEntry(L.BENCH_MENU_REMOVE).cb(); STUB.PressPopup(2)
assert(SB.Has("Paco"), "said no: still there")
B.OpenLootMenu(rs[2].button.lootEntry)
STUB.MenuEntry(L.BENCH_MENU_REMOVE).cb(); STUB.PressPopup(1); STUB.Advance(1)
assert(not SB.Has("Paco"), "Paco off")
-- the copy for Discord: the list with what each earned
local opened
local realOpen = ns.DiscordCopy.OpenText
ns.DiscordCopy.OpenText = function(t) opened = t end
B.Refresh()
B.lootCopyButton.scripts.OnClick(B.lootCopyButton)
assert(opened and opened:find(string.format(L.BENCH_COPY_LINE, "Ana", date("%H:%M", ns.char.lootRaid.bench.Ana.since), "+10"), 1, true), "the copy: " .. tostring(opened))
-- empty it, after a confirmation
assert(SB.Add("Paco"))
B.lootBenchButton.scripts.OnClick(B.lootBenchButton)
STUB.MenuEntry(L.BENCH_MENU_CLEAR).cb()
assert(SB.Count() == 2 and STUB.lastPopup == "LEVELMATES_CONFIRM", "asked first")
STUB.PressPopup(1); STUB.Advance(1)
assert(SB.Count() == 0, "emptied")
assert(SB.Add("Ana"))
-- the night's copy and the export mark the bench
local raidId = LR.raid.id
local night = LT.NightText(raidId)
assert(night:find(string.format(L.BENCH_NIGHT, "Ana +10"), 1, true), "the night's copy: " .. night)
local exported = ns.LootExport.Text(raidId)
assert(exported:find(string.format(L.BENCH_REASON, "Lucifron"), 1, true), "the export: the bench's reason")
local csv = ns.LootExport.CSV(raidId)
assert(csv:find(string.format(L.BENCH_REASON, "Lucifron"), 1, true), "the CSV too")
-- members read the list from the book, without the actions
STUB.iAmOfficer = false; STUB.guildRoles = { Ana = 2 }; R.InvalidateGuildRoster()
UnitIsGroupLeader = function() return false end
local saved = ns.char.lootRaid
ns.char.lootRaid = nil; LR.raid = nil   -- a member's client keeps no raid
B.Refresh(); rs = rows()
assert(not B.lootBenchButton:IsShown(), "members: no actions")
assert(#rs == 2 and rs[1].name.text == "Ana" and rs[1].level.text == "+10" and rs[2].name.text == "Paco", "who was paid as bench in the last raid")
assert(B.subtitle.text == L.SUB_LOOT_BENCH_LAST, "said where it comes from")
B.OpenLootMenu(rs[1].button.lootEntry)
assert(not STUB.MenuEntry(L.BENCH_MENU_REMOVE), "members: no taking off")
B.lootCopyButton.scripts.OnClick(B.lootCopyButton)
assert(opened:find(string.format(L.BENCH_COPY_TITLE_LAST, date("%d/%m/%Y")), 1, true), "the copy of the last raid")
ns.char.lootRaid = saved; LR.raid = saved
ns.DiscordCopy.OpenText = realOpen
print("ok")
