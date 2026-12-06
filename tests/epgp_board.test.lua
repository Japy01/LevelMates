-- Guild > Loot in EPGP (spec 2026-12-06, Pantallas): standings with EP · GP · PR by PR; someone's entries with the
-- decay and what was left; officers post EP or GP ("+10 ep bonus"), to one or to the whole group, and undo an
-- entry; the copy for Discord says EP, GP and PR; the history says GP for an EPGP award
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local B, EP, LT, LR, L, R = ns.Board, ns.Epgp, ns.Loot, ns.LootRaid, ns.L, ns.Roster
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"
local entries
MenuUtil.CreateContextMenu = function(owner, fn)
	entries = {}
	local root = { CreateTitle = function() end, CreateRadio = function(_, text, isSel, setSel, data) entries[#entries + 1] = { text = text, cb = function() setSel(data) end } end, CreateButton = function(_, text, cb) entries[#entries + 1] = { text = text, cb = cb } end }
	fn(owner, root)
end
local function pick(text) for _, e in ipairs(entries or {}) do if e.text == text then return e end end end
local function shownRows() local out = {}; for _, r in ipairs(B.rows) do if r.button:IsShown() then out[#out + 1] = r end end; return out end
assert(LR.SetRules({ mode = "epgp" }))
-- written the week before: a decay does not touch entries after its reset
STUB.serverSkew = -7 * 86400
EP.Post("Mario", 100, 0, "ep", "Lucifron"); EP.Post("Luis", 100, 0, "ep", "Lucifron")
LT.Award(9101, "Mario", { cost = 56, proof = "manual", response = "main" })
STUB.serverSkew = 0
B.Toggle(); B.ShowTab("loot")
local rows = shownRows()
assert(#rows == 2 and rows[1].name.text == "Luis" and rows[1].level.text == "1.00" and rows[2].name.text == "Mario" and rows[2].level.text == "0.64", "by PR: " .. tostring(rows[1].name.text) .. " " .. tostring(rows[2].level.text))
assert(rows[2].zone.text == string.format(L.EPGP_EP_GP, "100.0", "56.0"), "EP and GP: " .. tostring(rows[2].zone.text))
assert(B.headText[2].text == L.COL_PR and B.headText[3].text == L.COL_EP_GP, "headers")
-- an officer's entry on Luis
rows[1].button.scripts.OnClick(rows[1].button, "LeftButton")
assert(pick(L.EPGP_MENU_ADD) and pick(L.EPGP_MENU_ADD_ALL), "the officer's menu")
pick(L.EPGP_MENU_ADD).cb()
assert(STUB.lastPopup == "LEVELMATES_EPGP_ENTRY", "the entry box")
STUB.lastDialog.EditBox:SetText("+10 ep puntual"); STUB.PressPopup(1)
assert(select(1, EP.Of("Luis")) == 110, "+10 EP")
assert(B.ParseEpgpEntry("-28 GP error") == 0 and select(2, B.ParseEpgpEntry("-28 GP error")) == -28 and select(3, B.ParseEpgpEntry("-28 GP error")) == "error", "GP parsed")
assert(B.ParseEpgpEntry("10 puntos") == nil and B.ParseEpgpEntry("+0 ep x") == nil and B.ParseEpgpEntry("5 ep") == nil, "bad lines refused")
-- to everyone in the group
STUB.groupSize = 2; IsInGroup = function() return true end; STUB.units.party1 = { name = "Mario" }
assert(B.PostEpgpAll(5, 0, "bonus") == 2 and select(1, EP.Of("Mario")) == 105 and select(1, EP.Of("Tester")) == 5, "everyone present")
-- someone's entries: newest first, with what was left
EP.ApplyDecay()
B.lootView, B.lootPerson = "ledger", "Mario"; B.lootPage = 1; B.Refresh()
rows = shownRows()
-- the decay sorts at its week's start: the +5 of this week comes after it and is not decayed
assert(rows[1].level.text == "+5 EP", "this week's entry on top: " .. tostring(rows[1].level.text))
assert(rows[2].level.text == "-10%" and rows[2].group.text == L.EPGP_KIND_decay, "the decay: " .. tostring(rows[2].level.text))
assert(rows[3].level.text == "+56 GP" and rows[3].zone.text:find(string.format(L.EPGP_AFTER, "100.0", "56.0"), 1, true), "entries: " .. tostring(rows[3].zone.text))
assert(B.subtitle.text:find("Mario", 1, true) and B.subtitle.text:find("95.0", 1, true), "whose, with EP after the decay: " .. tostring(B.subtitle.text))
-- undo an entry
assert(rows[1].level.text == "+5 EP")
rows[1].button.scripts.OnClick(rows[1].button, "LeftButton")
assert(pick(L.LOOT_MENU_REFUND), "undo offered")
pick(L.LOOT_MENU_REFUND).cb(); StaticPopupDialogs.LEVELMATES_CONFIRM.OnAccept(STUB.lastDialog)
assert(math.abs(select(1, EP.Of("Mario")) - 90) < 1e-9, "the +5 undone after the decay: 95 - 5")
rows = shownRows()
local decayRow
for _, r in ipairs(rows) do if r.level.text == "-10%" then decayRow = r end end
decayRow.button.scripts.OnClick(decayRow.button, "LeftButton")
assert(not pick(L.LOOT_MENU_REFUND), "a decay is not undone")
-- copy for Discord
B.lootView = "standings"; B.Refresh()
local copied
ns.DiscordCopy.OpenText = function(t) copied = t end
B.lootCopyButton.scripts.OnClick(B.lootCopyButton)
assert(copied == EP.StandingsText(), "the EPGP text")
-- the history says GP
B.lootView = "history"; B.Refresh()
rows = shownRows()
assert(rows[1].zone.text:find("56 " .. L.EPGP_GP, 1, true), "GP in the history: " .. tostring(rows[1].zone.text))
-- members: no entry menu
STUB.guildRoles.Tester = 4; STUB.iAmOfficer = false; R.InvalidateGuildRoster()
B.lootView = "standings"; B.Refresh()
rows = shownRows()
rows[1].button.scripts.OnClick(rows[1].button, "LeftButton")
assert(not pick(L.EPGP_MENU_ADD) and pick(L.LOOT_MENU_LEDGER), "members only look")
print("ok")
