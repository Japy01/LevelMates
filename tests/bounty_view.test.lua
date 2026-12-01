-- Guild > War > Bounties: the active bounties, the claims (officers decide; a member sees their own), the gold owed
-- and the hunters, picked on the view's second button; the rows' menus; the reward on killers' and guilds' rows; the
-- "Claim bounty" box after a kill (spec 2026-12-01-levelmates-war-list-design, decisions 7-10)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local B, BT, BV, WV, War, C, S, L = ns.Board, ns.Bounty, ns.BountyView, ns.WarView, ns.War, ns.Comm, ns.Sync, ns.L
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function send(kind, f, by) STUB.Receive("LVLM2", C.Encode(kind, f), "GUILD", by .. "-Testrealm") end
local function rows() local out = {}; for _, r in ipairs(B.rows) do if r.button:IsShown() and r.button.warEntry then out[#out + 1] = r end end; return out end
local function row(name) for _, r in ipairs(rows()) do if r.name.text == name then return r end end end
local function click(name) local r = row(name); r.button.scripts.OnClick(r.button, "LeftButton") end
War.AddKiller("Malo Feo", { c = "ROGUE", g = "Los Rojos", k = 3 })
send("wg", STUB.Rec{ id = ns.NameKey("Los Rojos"), n = "Los Rojos" }, "Luis")
send("wb", STUB.Rec{ id = "b0000001", t = "p", n = "Malo Feo", go = 500, dk = 20, rp = "once", nt = "campea" }, "Luis")
ns.WantedPoster.frame:Hide()
B.Toggle(); B.ShowTab("war")

-- the reward on the killer's row, and the poster from its menu
local r = row("Malo Feo")
assert(r.zone.text:find(string.format(L.BTY_ROW, string.format(L.BTY_GOLD, 500) .. " + " .. string.format(L.BTY_DKP, 20)), 1, true), "the killer's row says the bounty: " .. r.zone.text)
click("Malo Feo")
assert(STUB.MenuEntry(L.BTY_MENU_POSTER) and not STUB.MenuEntry(L.BTY_MENU_POST), "a member: the poster, no posting")
STUB.MenuEntry(L.BTY_MENU_POSTER).cb()
assert(ns.WantedPoster.frame:IsShown() and ns.WantedPoster.id == "b0000001", "the poster")
ns.WantedPoster.frame:Hide()

-- the view: Bounties, active first
WV.viewButton.scripts.OnClick(WV.viewButton)
STUB.MenuEntry(L.BTY_VIEW).cb()
assert(WV.view == "bounties" and B.headText[1].text == L.BTY_COL_TARGET and B.headText[3].text == L.BTY_COL_REWARD, "the bounties' columns")
assert(WV.viewButton.text == string.format(L.BTN_VIEW_FMT, L.BTY_VIEW) and WV.mineButton.text == string.format(L.BTN_SHOW_FMT, L.BTY_SUB_ACTIVE) and not WV.addButton:IsShown(), "a member: the list picker, no Post")
r = row("Malo Feo")
assert(r and r.level.text == "3" and r.zone.text:find("campea", 1, true) and r.zone.text:find(L.BTY_ONCE, 1, true) and r.group.text == "Luis", "the bounty's row")
-- a member's menu: the poster; a kill of mine in the last 15 minutes: claim it here
click("Malo Feo")
assert(STUB.MenuEntry(L.BTY_MENU_POSTER) and not STUB.MenuEntry(L.BTY_WITHDRAW) and not STUB.MenuEntry(string.format(L.BTY_MENU_CLAIM, "Malo Feo")), "no kill, no claim")
local kill = BT.Killed({ n = "Malo Feo", b = "b0000001" })
assert(STUB.lastPopup == "LEVELMATES_BOUNTY_CLAIM" and STUB.lastDialog.data == kill, "the kill's box")
STUB.PressPopup(2)   -- not now
click("Malo Feo")
STUB.MenuEntry(string.format(L.BTY_MENU_CLAIM, "Malo Feo")).cb()
assert(#BT.Claims() == 1 and BT.Claims()[1].hunter == "Tester" and BT.Claims()[1].at == kill.at and kill.claimed, "claimed from the tab")

-- the claims: a member sees their own and may withdraw it
WV.mineButton.scripts.OnClick(WV.mineButton)
STUB.MenuEntry(L.BTY_SUB_CLAIMS).cb()
assert(BV.sub == "claims" and B.headText[1].text == L.BTY_COL_HUNTER, "the claims")
send("wc", STUB.Rec{ id = "b0000001." .. ns.NameKey("Mario") .. ".1", b = "b0000001", n = "Malo Feo", z = "Durotar", at = time() - 60 }, "Mario")
assert(#rows() == 1 and row("Tester").group.text == L.BTY_STATE_WAITING and row("Tester").zone.text == "Malo Feo · Mulgore", "a member sees only their own")
click("Tester")
assert(STUB.MenuEntry(L.BTY_UNCLAIM) and not STUB.MenuEntry(L.BTY_ACCEPT), "mine: withdraw, not decide")
-- an officer sees all, accepts, and is offered to announce it
STUB.iAmOfficer = true; B.Refresh()
assert(#rows() == 2 and WV.addButton:IsShown() and WV.addButton.text == L.BTY_POST_NEW, "an officer: every claim, and Post bounty")
click("Mario")
STUB.MenuEntry(L.BTY_ACCEPT).cb()
local mario = "b0000001." .. ns.NameKey("Mario") .. ".1"
assert(BT.Decision(mario).s == "ok" and STUB.lastPopup == "LEVELMATES_BOUNTY_ANNOUNCE" and STUB.lastDialog.data == mario, "accepted, and the announce box")
STUB.chats = {}
STUB.PressPopup(1)
assert(STUB.chats[1] and STUB.chats[1].chatType == "GUILD", "announced in guild chat from the box")
B.Refresh()
assert(row("Mario").group.text == L.BTY_STATE_OWED and rows()[1].name.text == "Tester", "waiting first; Mario accepted, gold owed")
click("Tester")
STUB.MenuEntry(L.BTY_REJECT).cb()
B.Refresh()
assert(row("Tester").group.text == L.BTY_STATE_NO, "rejected")
STUB.lastMenu = nil
click("Tester")
assert(STUB.lastMenu == nil, "a rejected claim: nothing to do, no empty menu")

-- the gold owed: marked paid
WV.mineButton.scripts.OnClick(WV.mineButton)
STUB.MenuEntry(L.BTY_SUB_OWED).cb()
assert(#rows() == 1 and row("Mario").zone.text == string.format(L.BTY_OWED_ROW, string.format(L.BTY_GOLD, 500), "Malo Feo"), "500 gold owed to Mario")
click("Mario")
STUB.MenuEntry(string.format(L.BTY_MENU_PAID, string.format(L.BTY_GOLD, 500))).cb()
B.Refresh()
assert(#rows() == 0 and B.frame.empty.text == L.BTY_OWED_EMPTY, "paid")
-- the hunters
WV.mineButton.scripts.OnClick(WV.mineButton)
STUB.MenuEntry(L.BTY_SUB_HUNTERS).cb()
assert(#rows() == 1 and row("Mario").level.text == "1" and row("Mario").group.text == "1" and B.headText[2].text == L.BTY_COL_WEEK, "Mario: one this week, one in all")
-- the once bounty is over: the active list is empty
WV.mineButton.scripts.OnClick(WV.mineButton)
STUB.MenuEntry(L.BTY_SUB_ACTIVE).cb()
assert(#rows() == 0 and B.frame.empty.text == L.BTY_EMPTY_OFFICER, "paid once: no longer active")

-- an officer's bounty menu: announce, withdraw (and tell Discord)
send("wb", STUB.Rec{ id = "b0000002", t = "g", n = "Los Rojos", dk = 5, rp = "each", cap = 3 }, "Luis")
ns.WantedPoster.frame:Hide()
B.Refresh()
click("<Los Rojos>")
assert(STUB.MenuEntry(L.BTY_TO_CHAT) and STUB.MenuEntry(L.BTY_TO_DISCORD) and STUB.MenuEntry(L.BTY_WITHDRAW), "an officer's entries")
C_Discord = { IsEnabled = function() return true end }
STUB.MenuEntry(L.BTY_WITHDRAW).cb()
assert(STUB.lastPopup == "LEVELMATES_BOUNTY_WITHDRAW" and STUB.lastDialog.data == "b0000002", "asked first")
STUB.chats = {}
STUB.PressPopup(3)
assert(not BT.Get("b0000002") and STUB.chats[1].chatType == "GUILD_DISCORD" and STUB.chats[1].msg:find(" ev=end ", 1, true), "withdrawn and told to Discord")
-- the guilds view: the reward on the guild's row; an officer may put a price on a guild's head
WV.view = "guilds"; B.Refresh()
click("Los Rojos")
assert(STUB.MenuEntry(L.BTY_MENU_POST) and STUB.MenuEntry(L.WAR_MENU_RETIRE), "an officer: put a price, end the war")
-- every other tab still draws
for _, k in ipairs(B.CONTENT_KEYS) do B.ShowTab(k) end
STUB.iAmOfficer = false

-- an officer accepting their own claim: marked self-approved in the claims list (display only); another officer's is not
STUB.iAmOfficer = true
War.AddKiller("Otro Malo", { c = "MAGE", g = "Los Rojos", k = 1 })
send("wb", STUB.Rec{ id = "b0000007", t = "p", n = "Otro Malo", go = 10, rp = "each", cap = 5 }, "Luis")
ns.WantedPoster.frame:Hide()
local k2 = BT.Killed({ n = "Otro Malo", b = "b0000007" })
assert(BT.Claim(k2), "claimed")
local own
for _, c in ipairs(BT.Claims()) do if c.b == "b0000007" then own = c end end
assert(own and own.hunter == "Tester" and BT.Accept(own.id), "my own claim, accepted by me")
WV.view = "bounties"; BV.sub = "claims"; B.ShowTab("war")
local mine
for _, r in ipairs(rows()) do if r.zone.text:find("Otro Malo", 1, true) then mine = r end end
assert(mine and mine.group.text == L.BTY_STATE_OWED .. L.BTY_SELF, "self-approved: " .. tostring(mine and mine.group.text))
assert(L.BTY_SELF:find("self-approved", 1, true) or L.BTY_SELF:find("autoaprobada", 1, true), "the text")
assert(BV.State({ s = "ok", hunter = "Mario", by = "Luis", go = 0 }) == L.BTY_STATE_OK, "another officer's: no mark")
assert(BV.State({ s = "no", hunter = "Tester", by = "Tester" }) == L.BTY_STATE_NO, "a rejection is not marked")
STUB.iAmOfficer = false
