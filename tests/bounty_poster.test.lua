-- The wanted poster: a parchment window with the class icon, name, guild, deaths to the guild, reward, the officer's
-- note and last seen; it shows by itself to everyone online when a bounty is posted (not with "Show wanted posters"
-- off, not for bounties met at login), always for the officer who posts; officers get the announce buttons; it
-- follows its bounty (spec 2026-12-01-levelmates-war-list-design, decision 8)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local BT, WP, War, C, L = ns.Bounty, ns.WantedPoster, ns.War, ns.Comm, ns.L
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function send(kind, f, by, channel) STUB.Receive("LVLM2", C.Encode(kind, f), channel or "GUILD", by .. "-Testrealm") end
War.AddKiller("Malo Feo", { c = "ROGUE", g = "Los Rojos", k = 4 })
War.Seen("Malo Feo", "Bosque")
STUB.Advance(120)

-- an officer posts: everyone online gets the poster
send("wb", STUB.Rec{ id = "b0000001", t = "p", n = "Malo Feo", go = 500, dk = 20, rp = "once", nt = "campea el cruce" }, "Luis")
local f = WP.frame
assert(f and f:IsShown() and WP.id == "b0000001", "the poster shows by itself")
assert(f.title.text == L.BTY_WANTED and f.name.text == "Malo Feo" and f.guild.text == "<Los Rojos>" and f.kills.text == string.format(L.BTY_KILLS, 4), "who: " .. tostring(f.name.text))
assert(f.icon.texture == "Interface/TargetingFrame/UI-Classes-Circles" and f.icon:IsShown(), "the class icon")
assert(f.reward.text == string.format(L.BTY_REWARD, string.format(L.BTY_GOLD, 500) .. " + " .. string.format(L.BTY_DKP, 20)), "the reward: " .. f.reward.text)
assert(f.note.text == "\"campea el cruce\"" and f.seen.text == string.format(L.BTY_SEEN_AGO, "Bosque", string.format(L.J_DUR_M, 2)) and f.by.text == string.format(L.BTY_POSTED_BY, "Luis"), "note, last seen, who posted: " .. f.seen.text)
assert(f.page.colorTexture[1] == ns.Skin.THEMES.parchment.page[1] and f.title.lmKeep and f.title.color[1] == WP.RED[1], "parchment and ink whatever the theme")
assert(not f.chat:IsShown() and not f.discord:IsShown(), "a member: no announce buttons")
-- a guild at war: crossed swords, "any member of"
f:Hide()
send("wb", STUB.Rec{ id = "b0000002", t = "g", n = "Los Rojos", dk = 5, rp = "once" }, "Luis")
assert(f:IsShown() and f.name.text == string.format(L.BTY_ANY_OF, "Los Rojos") and f.icon.texture == WP.SWORDS and f.guild.text == "" and f.kills.text == string.format(L.BTY_KILLS, 4), "a guild's poster")
-- switched off: no poster by itself; still opened from the tab
f:Hide()
ns.db.settings.warPoster = false
send("wb", STUB.Rec{ id = "b0000003", t = "p", n = "Otro Malo", go = 5, rp = "once" }, "Luis")
assert(not f:IsShown(), "off: nothing pops up")
assert(WP.Show("b0000003") and f:IsShown() and f.name.text == "Otro Malo" and f.icon.texture == WP.SKULL, "opened by hand; a skull without a class")
ns.db.settings.warPoster = true
f:Hide()
-- a catch-up at login is no news
send("wb", STUB.Rec{ id = "b0000004", t = "p", n = "Viejo Malo", go = 5, rp = "once", o = "Luis" }, "Luis", "WHISPER")
assert(BT.Get("b0000004") and not f:IsShown(), "a bounty met at login is not shown by itself")
-- the officer who posts sees it with the buttons, even switched off
ns.db.settings.warPoster = false
STUB.iAmOfficer = true
War.AddKiller("Nuevo Malo")
local id = BT.Post({ t = "p", n = "Nuevo Malo", go = 100 })
assert(f:IsShown() and WP.id == id and f.chat:IsShown() and f.discord:IsShown(), "mine: the poster with the announce buttons")
STUB.chats = {}
f.chat.scripts.OnClick(f.chat)
assert(#STUB.chats >= 3 and STUB.chats[1].chatType == "GUILD", "the chat button says it")
-- it follows its bounty: withdrawn, it closes
BT.Withdraw(id)
assert(not f:IsShown(), "withdrawn: closed")
assert(WP.Show(id) == false, "an ended bounty has no poster")
