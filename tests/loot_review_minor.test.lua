-- 0.12.1 review, minor points: a raid warning only from someone who may send one (else the raid's chat); a line waits
-- while an encounter is still going on and goes after it by itself; a GP charge and its award a moment apart make one
-- notice; the card asks the client whether I can use an item once per item and session, and hides the compare
-- tooltips before showing them again; Save does not overwrite another officer's announce choice with a stale draft;
-- early prices are kept per sender and only the session master's count.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Mario = 2, Ana = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local LA, LS, LC, C, R, L = ns.LootAnnounce, ns.LootSession, ns.LootCard, ns.Comm, ns.Roster, ns.L
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Faja cristalizada]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_WAIST" }
IsInGroup = function() return true end; IsInRaid = function() return true end
STUB.groupSize = 3
for i, n in ipairs({ "Tester", "Mario", "Ana" }) do STUB.units["raid" .. i] = { name = n } end
local lead, assist = false, false
UnitIsGroupLeader = function(u) return u == "player" and lead end
UnitIsGroupAssistant = function(u) return u == "player" and assist end
local function chats(from) local out = {}; for i = from + 1, #STUB.chats do out[#out + 1] = STUB.chats[i] end; return out end

-- a raid warning from a master looter without lead or assist: the raid's chat
assert(LA.SetChannel("rw"))
local n = #STUB.chats
LA.Say("m1", "uno")
STUB.Advance(1)
assert(#chats(n) == 1 and chats(n)[1].chatType == "RAID", "no lead nor assist: RAID")
assist = true
LA.Say("m2", "dos")
STUB.Advance(2)
assert(chats(n)[2].chatType == "RAID_WARNING", "an assistant: a raid warning")
assist = false
-- an encounter still going on when the line is due: it waits, and goes after it without another event
IsEncounterInProgress = function() return true end
n = #STUB.chats
LA.Say("m3", "tres")
STUB.Advance(6)
assert(#chats(n) == 0, "not while the encounter goes on")
IsEncounterInProgress = function() return false end
STUB.Advance(6)
assert(#chats(n) == 1, "after it, by itself")

-- a GP charge and its award a moment apart: one notice, the item once (either order)
local function notices() local k = 0; for _, l in ipairs(STUB.printed) do if l:find(ns.TITLE, 1, true) then k = k + 1 end end; return k end
local function lastNotice() for i = #STUB.printed, 1, -1 do if STUB.printed[i]:find(ns.TITLE, 1, true) then return STUB.printed[i] end end end
local p0 = notices()
STUB.Receive("LVLM2", C.Encode("la", STUB.Rec({ i = 9101, to = "Tester", s = "aw", c = 56 })), "GUILD", "Mario-Testrealm")
STUB.Advance(2)
STUB.Receive("LVLM2", C.Encode("le", STUB.Rec({ w = "Tester", k = "gp", gp = 56, r = "Faja cristalizada", i = 9101 })), "GUILD", "Mario-Testrealm")
STUB.Advance(4)
assert(notices() == p0 + 1 and lastNotice():find("+56 GP", 1, true) and not lastNotice():find(string.format(L.PN_ITEM, ""), 1, true), "award first, charge 2 s later: one line: " .. tostring(lastNotice()))
p0 = notices()
STUB.Receive("LVLM2", C.Encode("le", STUB.Rec({ w = "Tester", k = "gp", gp = 30, r = "Faja cristalizada", i = 9101 })), "GUILD", "Mario-Testrealm")
STUB.Advance(2)
STUB.Receive("LVLM2", C.Encode("la", STUB.Rec({ i = 9101, to = "Tester", s = "aw", c = 30 })), "GUILD", "Mario-Testrealm")
STUB.Advance(4)
assert(notices() == p0 + 1, "charge first, award 2 s later: no second line")

-- the card: the client is asked once per item and session; the compare tooltips hidden before shown again
local asked = 0
C_TooltipInfo = { GetHyperlink = function() asked = asked + 1; return { lines = { { leftText = "x" } } } end }
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna1", m = "council", i = "9101", t = 0 }), "PARTY", "Ana-Testrealm")
LC.Refresh(); LC.Refresh(); LC.Refresh()
assert(asked == 1, "asked once for the session: " .. asked)
local shop = LC.tip.shoppingTooltips[1]
shop:Show()
local hid = false
local old = shop.Hide
shop.Hide = function(self) hid = true; return old(self) end
LC.ShowTip()
assert(hid, "the compare tooltips are hidden before showing again")
STUB.Receive("LVLM2", C.Encode("lc", { s = "sAna1" }), "PARTY", "Ana-Testrealm")
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna2", m = "council", i = "9101", t = 0 }), "PARTY", "Ana-Testrealm")
assert(asked == 2, "a new session asks again")
STUB.Receive("LVLM2", C.Encode("lc", { s = "sAna2" }), "PARTY", "Ana-Testrealm")

-- early prices per sender: only the session master's count once ls comes
STUB.Receive("LVLM2", C.Encode("lsp", { s = "sAna3", p = "9101:120:60" }), "PARTY", "Ana-Testrealm")
STUB.Receive("LVLM2", C.Encode("lsp", { s = "sAna3", p = "9101:1:1" }), "PARTY", "Mario-Testrealm")
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna3", m = "epgp", i = "9101", t = 0 }), "PARTY", "Ana-Testrealm")
assert(LS.PriceOf(9101, "os") == 60, "the master's early prices, not another's sent after: " .. tostring(LS.PriceOf(9101, "os")))
STUB.Receive("LVLM2", C.Encode("lc", { s = "sAna3" }), "PARTY", "Ana-Testrealm")

-- Save keeps another officer's announce choice when mine was not touched
assert(LA.SetChannel("raid"))
local B = ns.Board
B.Toggle(); B.ShowTab("loot")
B.lootRulesButton.scripts.OnClick(B.lootRulesButton)
STUB.Receive("LVLM2", C.Encode("lan", STUB.Rec({ id = "rules", c = "guild" })), "GUILD", "Mario-Testrealm")
assert(LA.Channel() == "guild", "Mario chose the guild meanwhile")
B.lootRules.save.scripts.OnClick(B.lootRules.save)
assert(LA.Channel() == "guild", "my Save, without touching it, keeps his")
print("ok")
