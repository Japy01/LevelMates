-- "!suplente" by whisper (spec 2026-12-08-levelmates-standby-design, decision 1): an officer's own setting, per
-- character and guild, off by default; with it on, a guildmate who whispers one of the words (configurable, each
-- starting with a sign) goes on the officer's open raid's bench list and gets one whisper back ("On the bench of
-- [raid]"); "!nosuplente" (the word with "no" after the sign, or the officer's own words) takes them off; strangers,
-- myself, a member's client and another first word: nothing; the replies share !info's queue (1.5 s apart, once a
-- person every 30 s for the same answer, 20 a minute, never in a boss fight, two minutes at most)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 4, Mario = 4, Luis = 4, Paco = 4 }; STUB.iAmOfficer = true
STUB.guildMembers = { Tester = true, Ana = true, Mario = true, Luis = true, Paco = true }
for i = 1, 30 do STUB.guildMembers["Raider" .. i] = true end
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SB, I, LR, R, L = ns.Standby, ns.Info, ns.LootRaid, ns.Roster, ns.L
R.InvalidateGuildRoster()
local function whisper(text, from) STUB.Fire("CHAT_MSG_WHISPER", text, from .. "-Testrealm", "", "", from, "", 0, 0, "", 0, 1, "Player-1-0001") end
local function replies() return #STUB.chats end
local function last() return STUB.chats[#STUB.chats] end
local function said(key, raidName) return last().msg == string.format(L[key], ns.TITLE, raidName) end

-- a raid group of three, me leading; no raid open yet
STUB.groupSize = 3
IsInGroup = function() return true end; IsInRaid = function() return true end
UnitIsGroupLeader = function(unit) return unit == "player" end
STUB.units.raid1 = { name = "Tester" }; STUB.units.raid2 = { name = "Mario" }; STUB.units.raid3 = { name = "Luis" }

-- off by default: nothing heard, nothing listed
assert(not SB.On(), "off by default")
whisper("!suplente", "Ana")
assert(replies() == 0 and not SB.Has("Ana") and not LR.raid, "off: nothing")
-- on: in a raid group with no raid yet, the raid opens and Ana is listed; one whisper back
SB.SetOn(true)
assert(SB.On() and ns.char.benchReply == ns.GuildKey(), "on, for this guild")
whisper("!suplente", "Ana")
assert(LR.raid and SB.Has("Ana") and ns.char.lootRaid.bench.Ana.by == "whisper", "listed, by whisper")
assert(replies() == 1 and last().chatType == "WHISPER" and last().target == "Ana" and said("BENCH_REPLY_ON", LR.raid.name), "the reply: " .. tostring(last() and last().msg))
assert(#last().msg <= 255 and not last().msg:find("|", 1, true), "one plain line")
-- strangers, myself, another first word, someone in the group
whisper("!suplente", "Zed")
whisper("!suplente", "Tester")
whisper("hola !suplente", "Paco")
assert(replies() == 1 and not SB.Has("Zed") and not SB.Has("Paco"), "strangers, myself and other words: nothing")
STUB.Advance(2)
whisper("!SUPLENTE", "Mario")
assert(not SB.Has("Mario") and replies() == 2 and last().target == "Mario" and said("BENCH_REPLY_GROUP", LR.raid.name), "in the group: not listed, told so")
-- the same answer again within 30 s: no second reply (still listed)
STUB.Advance(2)
whisper("!suplente", "Ana")
assert(replies() == 2 and SB.Has("Ana"), "the same answer within 30 s: once")
-- off the list: a different answer, so it is said
STUB.Advance(2)
whisper("!nosuplente", "Ana")
assert(not SB.Has("Ana") and replies() == 3 and said("BENCH_REPLY_OFF", LR.raid.name), "taken off, told so")
-- the officer's words: each starts with a sign; leaving is the word with "no" after the sign unless set
STUB.printed = {}
SB.SetWords("!banca suplente")
assert(SB.WordsText() == "!banca" and SB.OffWordsText() == "!nobanca", "a plain word refused: " .. SB.WordsText() .. " / " .. SB.OffWordsText())
STUB.Advance(31)
whisper("!suplente", "Paco")
assert(not SB.Has("Paco"), "!suplente is no longer one")
whisper("!banca", "Paco")
assert(SB.Has("Paco"), "!banca is")
SB.SetOffWords("?fuera")
assert(SB.OffWordsText() == "?fuera", "own words to leave")
STUB.Advance(2)
whisper("?fuera", "Paco")
assert(not SB.Has("Paco"), "?fuera takes off")
SB.SetWords(""); SB.SetOffWords("")
assert(SB.WordsText() == "!suplente !bench" and SB.OffWordsText() == "!nosuplente !nobench", "empty: the defaults: " .. SB.WordsText() .. " / " .. SB.OffWordsText())
-- !info stays !info's: off, it says nothing even with !suplente on
STUB.Advance(31); local n = replies()
whisper("!info", "Paco")
assert(replies() == n, "!info off: no reply")

-- one queue with !info: two at once go 1.5 s apart
I.SetOn(true)
STUB.Advance(61); n = replies()
whisper("!suplente", "Raider1"); whisper("!info", "Raider2")
assert(replies() == n + 1 and last().target == "Raider1" and SB.Has("Raider1"), "the first at once")
STUB.Advance(1)
assert(replies() == n + 1, "not the second yet")
STUB.Advance(0.6)
assert(replies() == n + 2 and last().target == "Raider2", "the second 1.5 s later, from the same queue")
-- 20 a minute in all, across both
STUB.Advance(61); n = replies()
for i = 3, 14 do whisper("!suplente", "Raider" .. i) end
for i = 15, 27 do whisper("!info", "Raider" .. i) end
STUB.Advance(40)
assert(replies() == n + 20, "20 in the minute in all: " .. (replies() - n))
STUB.Advance(40)
assert(replies() == n + 25, "the other 5 after the minute: " .. (replies() - n))
assert(SB.Has("Raider14"), "listed at once, whatever the replies' wait")
STUB.Advance(61)
-- a boss fight: listed at once, the reply after the fight
n = replies()
STUB.Fire("ENCOUNTER_START", 663, "Lucifron", 9, 40)
whisper("!suplente", "Luis")   -- in the group: told so after the fight
whisper("!suplente", "Raider28")
assert(SB.Has("Raider28") and replies() == n, "listed; no reply in the fight")
STUB.Advance(20)
STUB.Fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 0)
STUB.Advance(I.AFTER + 0.1)
assert(replies() == n + 1 and last().target == "Luis", "after the fight: " .. (replies() - n))
STUB.Advance(1.5)
assert(replies() == n + 2 and last().target == "Raider28" and said("BENCH_REPLY_ON", LR.raid.name), "the next 1.5 s later")
-- a question older than two minutes is dropped
STUB.Advance(61); n = replies()
STUB.Fire("ENCOUNTER_START", 663, "Lucifron", 9, 40)
whisper("!suplente", "Raider29")
STUB.Advance(130)
STUB.Fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 0)
STUB.Advance(I.AFTER + 2)
assert(replies() == n and SB.Has("Raider29"), "dropped after two minutes (still listed)")
-- turned off while a reply waits: it is not sent
STUB.Advance(61); n = replies()
STUB.Fire("ENCOUNTER_START", 663, "Lucifron", 9, 40)
whisper("!nosuplente", "Raider29")
SB.SetOn(false)
STUB.Fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 0)
STUB.Advance(I.AFTER + 2)
assert(replies() == n and not SB.Has("Raider29"), "off before the reply: none")
SB.SetOn(true)
-- no raid and no raid group: not listed, told there is no raid
LR.Stop(); IsInRaid = function() return false end; STUB.groupSize = 0
STUB.Advance(61); n = replies()
whisper("!suplente", "Paco")
assert(not LR.raid and not SB.Has("Paco") and replies() == n + 1 and last().msg == string.format(L.BENCH_REPLY_NORAID, ns.TITLE), "no raid: " .. tostring(last().msg))
-- a member's client never listens
STUB.Advance(61)
STUB.iAmOfficer = false; STUB.guildRoles = { Ana = 2 }; R.InvalidateGuildRoster()
n = replies()
whisper("!suplente", "Paco")
assert(replies() == n, "not an officer: nothing")
STUB.iAmOfficer = true; STUB.guildRoles = { Tester = 2 }; R.InvalidateGuildRoster()
-- in a raid group I do not lead: my list would never pay, so nobody is added and the reply names the leader
IsInRaid = function() return true end; STUB.groupSize = 3
UnitIsGroupLeader = function(unit) return unit == "raid2" end
STUB.Advance(61); n = replies()
whisper("!suplente", "Paco")
assert(not SB.Has("Paco") and replies() == n + 1 and last().msg == string.format(L.BENCH_REPLY_NOTLEADER, ns.TITLE, "Mario"), "not the leader: " .. tostring(last().msg))
UnitIsGroupLeader = function() return false end   -- the leader cannot be read: the reply without a name
STUB.Advance(61); n = replies()
whisper("!suplente", "Paco")
assert(not SB.Has("Paco") and replies() == n + 1 and last().msg == string.format(L.BENCH_REPLY_NOTLEADER_ANY, ns.TITLE), "no leader known: " .. tostring(last().msg))
LR.Stop(); IsInRaid = function() return false end; STUB.groupSize = 0
-- /lm suplente
SlashCmdList.LEVELMATES("suplente off")
assert(not SB.On(), "/lm suplente off")
SlashCmdList.LEVELMATES("suplente on")
assert(SB.On(), "/lm suplente on")
SlashCmdList.LEVELMATES("suplente palabras !banca !b")
assert(SB.WordsText() == "!banca !b" and SB.OffWordsText() == "!nobanca !nob", "/lm suplente palabras")
SlashCmdList.LEVELMATES("suplente salir !me-voy")
assert(SB.OffWordsText() == "!me-voy", "/lm suplente salir")
print("ok")
