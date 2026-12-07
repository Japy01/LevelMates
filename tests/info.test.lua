-- The !info whisper (spec 2026-12-08-levelmates-sk-info-design, !info 5): an officer's own setting, per character and
-- off by default; with it on, a guildmate who whispers one of the words (configurable) gets one line back with what
-- applies now (DKP balance, EP/GP/PR, SK places, SR+ bonus for this round's counted reserves, or "no points"); never
-- strangers, never with it off, never from a member's client; one reply a person every 30 s and 20 a minute in all;
-- in a boss fight the reply waits for its end; the Rules page has the switch and the words for officers
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.guildMembers = { Tester = true, Ana = true, Mario = true, Luis = true }
for i = 1, 25 do STUB.guildMembers["Raider" .. i] = true end
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local I, K, LT, LR, EP, SP, S, C, B, L, R = ns.Info, ns.SuicideKings, ns.Loot, ns.LootRaid, ns.Epgp, ns.SrPlus, ns.Sync, ns.Comm, ns.Board, ns.L, ns.Roster
R.InvalidateGuildRoster()
STUB.items[9001] = "|cffa335ee|Hitem:9001::::::::60:::::::|h[Casco]|h|r"
local function whisper(text, from) STUB.Fire("CHAT_MSG_WHISPER", text, from .. "-Testrealm", "", "", from, "", 0, 0, "", 0, 1, "Player-1-0001") end
local function replies() return #STUB.chats end
local function last() return STUB.chats[#STUB.chats] end

-- off by default: nothing
assert(not I.On(), "off by default")
whisper("!info", "Mario")
assert(replies() == 0, "off: no reply")
-- on: a guildmate gets one line, a whisper back; in DKP with no points: "no points"
assert(LR.SetRules({ mode = "dkp" }))
I.SetOn(true)
assert(I.On() and ns.char.infoReply == ns.GuildKey(), "on, for this guild")
whisper("!info", "Mario")
assert(replies() == 1 and last().chatType == "WHISPER" and last().target == "Mario" and last().msg:find(L.INFO_NOTHING, 1, true), "nothing yet: " .. tostring(last() and last().msg))
-- a stranger, another word, my own whisper: nothing
whisper("!info", "Zed")
whisper("hola, ¿qué tal?", "Luis")
whisper("!info", "Tester")
assert(replies() == 1, "strangers, other words and myself: nothing")
-- DKP: the balance; the same person within 30 s: nothing; after: the reply
LT.Post("Luis", 50, "adj", "inicio")
whisper("!DKP", "Luis")
assert(replies() == 2 and last().target == "Luis" and last().msg:find(string.format(L.INFO_DKP, 50), 1, true), "the balance: " .. last().msg)
STUB.Advance(10); whisper("!dkp", "Luis")
assert(replies() == 2, "once every 30 s a person")
STUB.Advance(21); whisper("!dkp por favor", "Luis")
assert(replies() == 3, "after 30 s, again (words after the keyword are fine)")
assert(#last().msg <= 255 and not last().msg:find("|", 1, true), "one plain line")
-- EPGP: EP, GP, PR
assert(LR.SetRules({ mode = "epgp" }))
EP.Post("Ana", 100, 50, "adj", "inicio")
whisper("!ep", "Ana")
assert(last().target == "Ana" and last().msg:find(string.format(L.INFO_EPGP, "100.0", "50.0", "0.67"), 1, true), "EPGP: " .. last().msg)
-- SK: the place in each list
assert(LR.SetRules({ mode = "sk" }) and K.SetRules({ lists = "two" }))
assert(K.Add("Mario")); STUB.Advance(1); assert(K.Add("Luis")); STUB.Advance(1)
assert(K.Won("Mario", 9001, "aw1", "os")); STUB.Advance(31)
whisper("!sk", "Mario")
assert(last().target == "Mario" and last().msg:find(string.format(L.INFO_SK, string.format(L.SK_BOTH, "1", "2")), 1, true), "SK: " .. last().msg)
-- SR+: the bonus of this round's counted reserves, with a roll
assert(LR.SetRules({ mode = "roll" }) and SP.SetRules({ on = true, bonus = 10, cap = 50 }) and LT.OpenReserves())
local W = EP.WeekStart()
local pd = "w" .. (W - 604800)
assert(S.Put("lrh", SP.HistoryId("Luis", 9001, pd), { n = "Luis", i = 9001, pd = pd }))
STUB.Receive("LVLM2", C.Encode("lr", STUB.Rec{ id = "v" .. ns.NameKey("Luis") .. 9001, i = 9001 }), "GUILD", "Luis-Testrealm")
STUB.Advance(31)
whisper("!info", "Luis")
assert(last().target == "Luis" and last().msg:find(string.format(L.INFO_SR, "Casco +10"), 1, true), "SR+: " .. last().msg)

-- the words are the officer's: others no longer count
I.SetWords("!puntos, !p")
assert(I.WordsText() == "!puntos !p", "kept as typed, cleaned: " .. I.WordsText())
STUB.Advance(31); local n = replies()
whisper("!info", "Mario")
assert(replies() == n, "!info is no longer one")
whisper("!puntos", "Mario")
assert(replies() == n + 1, "!puntos is")
I.SetWords("")
assert(I.WordsText() == "!info !dkp !ep !sk", "empty: the defaults again")

-- 20 a minute in all
STUB.Advance(61); n = replies()
for i = 1, 25 do whisper("!info", "Raider" .. i) end
assert(replies() == n + 20, "20 a minute: " .. (replies() - n))
STUB.Advance(61)

-- a boss fight: the reply waits for its end
n = replies()
STUB.Fire("ENCOUNTER_START", 663, "Lucifron", 9, 40)
whisper("!info", "Ana")
assert(replies() == n, "not in a boss fight")
STUB.Advance(20)
STUB.Fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)
assert(replies() == n, "a moment after it (the chat may still be locked)")
STUB.Advance(5)
assert(replies() == n + 1 and last().target == "Ana", "after the fight")

-- a member's client never answers
STUB.Advance(31)
STUB.iAmOfficer = false; STUB.guildRoles = { Ana = 2 }; R.InvalidateGuildRoster()
n = replies()
whisper("!info", "Mario")
assert(replies() == n, "not an officer: nothing")
STUB.iAmOfficer = true; STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4 }; R.InvalidateGuildRoster()

-- the Rules page: the switch and the words, for officers, saved at once
B.Toggle(); B.ShowTab("loot")
B.lootRulesButton.scripts.OnClick(B.lootRulesButton)
local P = B.lootRules
assert(P.info:IsShown() and P.info.checked and P.info:GetText() == L.DKP_ON and P.infoWords:IsShown() and P.infoWords:GetText() == "!info !dkp !ep !sk", "on, the words")
P.info.scripts.OnClick(P.info)
assert(not I.On() and P.info:GetText() == L.DKP_OFF, "off from the page")
P.infoWords:SetText("!yo"); P.infoWords.scripts.OnEnterPressed(P.infoWords)
assert(I.WordsText() == "!yo", "the words from the page")
P.info.scripts.OnClick(P.info)
assert(I.On(), "on again")
-- /lm info
SlashCmdList.LEVELMATES("info off")
assert(not I.On(), "/lm info off")
SlashCmdList.LEVELMATES("info on")
assert(I.On(), "/lm info on")
SlashCmdList.LEVELMATES("info palabras !info !puntos")
assert(I.WordsText() == "!info !puntos", "/lm info palabras")
-- members: not on the page
STUB.iAmOfficer = false; STUB.guildRoles = { Ana = 2 }; R.InvalidateGuildRoster()
B.Refresh()
assert(not P.info:IsShown() and not P.infoWords:IsShown(), "members: no switch")
print("ok")
