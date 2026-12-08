-- The raid leader's chat announcements (0.12.1): an officer setting on the Rules page, "Announce" = raid (the default)
-- / raid warning / guild / no, in a record of its own (lan: the 0.12.0 records stay as released). The raid leader's
-- client says each boss's points (with the bench's) and the attendance; the master looter's client each item given
-- (with its cost and answer; SK: down the list). Never during a boss fight (after its end), at least 1.5 s apart, once
-- per event; nothing with "No".
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Mario = 4, Ana = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local LR, LS, LA, R, L, C, S = ns.LootRaid, ns.LootSession, ns.LootAnnounce, ns.Roster, ns.L, ns.Comm, ns.Sync
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Faja cristalizada]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_WAIST" }
local function chats(from) local out = {}; for i = (from or 0) + 1, #STUB.chats do out[#out + 1] = STUB.chats[i] end; return out end

-- the default: the raid; said in the summary
assert(LA.Channel() == "raid", "raid by default")
assert(LR.RulesSummary():find(string.format(L.LOOT_RULE_ANNOUNCE, L.LOOT_ANNOUNCE_raid), 1, true), "the summary says it")
for _, k in ipairs({ "AN_BOSS", "AN_ATT", "AN_SUBS", "AN_AWARD", "AN_AWARD_FREE", "AN_AWARD_SK", "LOOT_RULE_ANNOUNCE" }) do
	assert(not rawget(L, k):find("|", 1, true) and not ns.LocaleES[k]:find("|", 1, true), "no | in " .. k)
end

-- a raid inside, led by me (an officer), EPGP, the bench on with Luis outside
STUB.inInstance = true; STUB.instanceName = "Núcleo de Magma"; STUB.groupSize = 3
IsInGroup = function() return true end; IsInRaid = function() return true end
UnitIsGroupLeader = function(unit) return unit == "player" end
STUB.units.raid1 = { name = "Tester" }; STUB.units.raid2 = { name = "Mario" }; STUB.units.raid3 = { name = "Ana" }
assert(LR.SetRules({ mode = "epgp", boss = 10, att = 5 }))
assert(ns.Standby.SetRules({ on = true, online = false }))
LR.Start()
assert(ns.Standby.Add("Luis"))
local n = #STUB.chats
STUB.Fire("ENCOUNTER_START", 663, "Lucifron", 9, 40)
STUB.Fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)
STUB.Fire("ENCOUNTER_START", 664, "Magmadar", 9, 40)   -- the next pull before the line went: it waits for that fight too
STUB.Advance(5)
assert(#chats(n) == 0, "nothing during a boss fight")
STUB.Fire("ENCOUNTER_END", 664, "Magmadar", 9, 40, 0)   -- a wipe: no points, no line
STUB.Advance(5)
local got = chats(n)
assert(#got == 1 and got[1].chatType == "RAID", "one line to the raid after the fight: " .. #got)
assert(got[1].msg == string.format(L.AN_BOSS, ns.TITLE, "Lucifron", 10, "EP", 3, string.format(L.AN_SUBS, 10, 1)), "the boss line: " .. got[1].msg)

-- an item given from my session: who, the link, the cost and the answer; once
LS.Open({ { id = 9101 } })
LS.session.responses[9101] = { Mario = { r = "main" } }
n = #STUB.chats
LS.Awarded(9101, "Mario", 56)
LS.Awarded(9101, "Mario", 56)
STUB.Advance(5)
got = chats(n)
assert(#got == 1 and got[1].msg == string.format(L.AN_AWARD, ns.TITLE, "Mario", STUB.items[9101], 56, "GP", LS.Word("main", "epgp")), "the award line, once: " .. tostring(got[1] and got[1].msg))
LS.Close()

-- two lines at once: 1.5 s apart
n = #STUB.chats
LA.Say("t1", "uno"); LA.Say("t2", "dos")
STUB.Advance(0.5)
assert(#chats(n) == 1, "the first at once")
STUB.Advance(1.5)
assert(#chats(n) == 2, "the second 1.5 s later")

-- SK and free awards; the guild and the raid warning; nothing with "No"
assert(LA.SetChannel("guild"))
assert(LR.SetRules({ mode = "sk" }))
LS.Open({ { id = 9101 } })
n = #STUB.chats
LS.Awarded(9101, "Ana", 0)
STUB.Advance(3)
got = chats(n)
assert(#got == 1 and got[1].chatType == "GUILD" and got[1].msg == string.format(L.AN_AWARD_SK, ns.TITLE, "Ana", STUB.items[9101]), "SK, to the guild: " .. tostring(got[1] and got[1].msg))
LS.Close()
assert(LA.SetChannel("rw"))
assert(LR.SetRules({ mode = "roll" }))
LS.Open({ { id = 9101 } })
n = #STUB.chats
LS.Awarded(9101, "Mario", 0)
STUB.Advance(3)
got = chats(n)
assert(#got == 1 and got[1].chatType == "RAID_WARNING" and got[1].msg == string.format(L.AN_AWARD_FREE, ns.TITLE, "Mario", STUB.items[9101]), "a roll, as a raid warning")
LS.Close()
assert(LA.SetChannel("off"))
assert(LR.RulesSummary():find(L.LOOT_RULE_ANNOUNCE_OFF, 1, true), "the summary: nothing announced")
n = #STUB.chats
LS.Open({ { id = 9101 } })
LS.Awarded(9101, "Ana", 0)
LA.Say("t3", "tres")
STUB.Advance(3)
assert(#chats(n) == 0, "No: nothing")
LS.Close()
-- the attendance at the close, back on the raid
assert(LA.SetChannel("raid"))
assert(LR.SetRules({ mode = "dkp" }))
n = #STUB.chats
LR.Stop()
STUB.Advance(3)
got = chats(n)
assert(#got == 1 and got[1].msg == string.format(L.AN_ATT, ns.TITLE, "Núcleo de Magma", 5, "DKP", 3, string.format(L.AN_SUBS, 5, 1)), "the attendance line: " .. tostring(got[1] and got[1].msg))

-- a member cannot change it; a stranger's record is refused; an officer's is taken
STUB.iAmOfficer = false; STUB.guildRoles = { Mario = 2, Ana = 4, Luis = 4 }; R.InvalidateGuildRoster()
assert(not LA.SetChannel("off") and LA.Channel() == "raid", "members do not set it")
STUB.Receive("LVLM2", C.Encode("lan", STUB.Rec{ id = "rules", c = "off" }), "GUILD", "Ana-Testrealm")
assert(LA.Channel() == "raid", "a member's record is refused")
STUB.Receive("LVLM2", C.Encode("lan", STUB.Rec{ id = "rules", c = "guild" }), "GUILD", "Mario-Testrealm")
assert(LA.Channel() == "guild", "an officer's is taken")
assert(S.Spec("lan").group, "a loot record: it goes to the raid inside too")

-- the Rules page: the control, saved with the rest
STUB.iAmOfficer = true; STUB.guildRoles = { Tester = 2, Mario = 2, Ana = 4, Luis = 4 }; R.InvalidateGuildRoster()
local B = ns.Board
B.Toggle(); B.ShowTab("loot")
B.lootRulesButton.scripts.OnClick(B.lootRulesButton)
local P = B.lootRules
assert(P.announce and P.announce:IsShown() and P.announceLabel:IsShown(), "the control, for officers")
P.announce.scripts.OnClick(P.announce); STUB.MenuEntry(L.LOOT_ANNOUNCE_off).cb()
P.save.scripts.OnClick(P.save)
assert(LA.Channel() == "off", "saved")
print("ok")
