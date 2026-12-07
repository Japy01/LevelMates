-- SR+'s reset and spending (spec 2026-12-07-levelmates-srplus-design, decisions 3 and 4): an award of an item to
-- someone with SR+ history for it (or a reserve that counts) writes a win (lsw, its id from the person, the item and
-- the award), so the bonus resets even when the award is no longer among the newest 500 a newcomer gets; cancelling or
-- correcting the award withdraws the win (x = 1, also on a client that lacked it), and a copy without x never undoes
-- that; an award to someone without history writes nothing; members' wins are refused. Spending: when the item is
-- given, from Give or from the master loot's hand-over, each reserver who answered with a /roll 100 rolled with their
-- bonus (lsu), verified or not
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4, Cris = 4 }; STUB.iAmOfficer = true
STUB.guildMembers.Cris = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SP, LT, LS, LW, LR, EP, S, C, R = ns.SrPlus, ns.Loot, ns.LootSession, ns.LootWindow, ns.LootRaid, ns.Epgp, ns.Sync, ns.Comm, ns.Roster
R.InvalidateGuildRoster()
assert(LR.SetRules({ mode = "roll" }) and SP.SetRules({ on = true, bonus = 10, cap = 50, per = "week" }))
local W = EP.WeekStart()
local function put(name, item, k) local pd = "w" .. (W - k * 604800); assert(S.Put("lrh", SP.HistoryId(name, item, pd), { n = name, i = item, pd = pd })) end
put("Cris", 9101, 1); put("Cris", 9101, 2); put("Cris", 9102, 1)
assert(SP.Bonus("Cris", 9101) == 20)

-- an award writes the win; the bonus resets
local a1 = LT.Award(9101, "Cris", { proof = "manual" })
local won = S.Get("lsw", SP.WonId("Cris", 9101, a1))
assert(won and won.d.n == "Cris" and won.d.i == 9101 and won.d.a == a1 and won.d.x == nil, "the win")
assert(SP.WonId("Cris", 9101, a1):match("^w%x+$") and #SP.WonId("Cris", 9101, a1) == 17, "a deterministic id")
assert(SP.Bonus("Cris", 9101) == 0, "reset")
-- the award gone from this client (past the 500 a newcomer gets): the win still resets it
S.Store("la")[a1] = nil
assert(SP.Bonus("Cris", 9101) == 0, "the win alone resets it")
-- an award to someone without history writes nothing
local a2 = LT.Award(9101, "Luis", { proof = "manual" })
assert(a2 and not S.Get("lsw", SP.WonId("Luis", 9101, a2)), "Luis had no history for it")
-- cancelled: withdrawn, the bonus is back
local a3 = LT.Award(9102, "Cris", { proof = "manual" })
assert(SP.Bonus("Cris", 9102) == 0 and LT.Cancel(a3, "error"))
assert(S.Get("lsw", SP.WonId("Cris", 9102, a3)).d.x == 1 and SP.Bonus("Cris", 9102) == 10, "cancelled: withdrawn")
-- corrected to Mario: Cris's win withdrawn
local a4 = LT.Award(9102, "Cris", { proof = "manual" })
assert(SP.Bonus("Cris", 9102) == 0 and LT.Correct(a4, "Mario", "wrong person"))
assert(S.Get("lsw", SP.WonId("Cris", 9102, a4)).d.x == 1 and SP.Bonus("Cris", 9102) == 10, "corrected: withdrawn")
-- a stale copy without x (another officer's, newer) does not undo the withdrawal
local id = SP.WonId("Cris", 9102, a4)
STUB.Receive("LVLM2", C.Encode("lsw", STUB.Rec{ id = id, n = "Cris", i = 9102, a = a4, at = GetServerTime() }), "GUILD", "Ana-Testrealm")
assert(S.Get("lsw", id).d.x == 1 and SP.Bonus("Cris", 9102) == 10, "withdrawn stays withdrawn")
-- a member's win is refused; an id that is not its data's too
STUB.Receive("LVLM2", C.Encode("lsw", STUB.Rec{ id = SP.WonId("Cris", 9102, "aX1"), n = "Cris", i = 9102, a = "aX1", at = GetServerTime() }), "GUILD", "Mario-Testrealm")
STUB.Receive("LVLM2", C.Encode("lsw", STUB.Rec{ id = "w0123456789abcdef", n = "Cris", i = 9102, a = "aX2", at = GetServerTime() }), "GUILD", "Ana-Testrealm")
assert(not S.Get("lsw", SP.WonId("Cris", 9102, "aX1")) and not S.Get("lsw", "w0123456789abcdef") and SP.Bonus("Cris", 9102) == 10, "refused")
-- an award Ana gave (her la reached me, her lsw not yet), cancelled here: the withdrawal is written anyway, and her
-- win arriving later does not count
STUB.Receive("LVLM2", C.Encode("la", STUB.Rec{ id = "aAna1", i = 9102, to = "Cris", s = "aw", pf = "manual", c = 0, at = GetServerTime() }), "GUILD", "Ana-Testrealm")
assert(SP.Bonus("Cris", 9102) == 0 and LT.Cancel("aAna1", "error"))
assert(S.Get("lsw", SP.WonId("Cris", 9102, "aAna1")).d.x == 1, "withdrawn without the win here")
STUB.Receive("LVLM2", C.Encode("lsw", STUB.Rec{ id = SP.WonId("Cris", 9102, "aAna1"), n = "Cris", i = 9102, a = "aAna1", at = GetServerTime() }), "GUILD", "Ana-Testrealm")
assert(SP.Bonus("Cris", 9102) == 10, "her late win does not count")

-- spending from the master loot's hand-over: Mario and Luis reserved the cloak (9103) and rolled 100, Luis's roll not
-- seen; Cris rolled 50
STUB.items[9103] = "|cffa335ee|Hitem:9103::::::::60:::::::|h[Capa]|h|r"; STUB.itemInfo[9103] = { q = 4, il = 66, loc = "INVTYPE_CLOAK" }
STUB.inInstance = true; STUB.groupSize = 4
IsInGroup = function() return true end; IsInRaid = function() return false end
for i, n in ipairs({ "Mario", "Luis", "Cris" }) do STUB.units["party" .. i] = { name = n } end
C_PartyInfo = { GetLootMethod = function() return 2 end }; Enum.LootMethod = { Master = 2 }
GetNumLootItems = function() return 1 end
GetLootSlotLink = function() return STUB.items[9103] end
GetLootSlotInfo = function() return 134400, "x", 1, 0, 4 end
local candidates = { "Tester", "Mario", "Luis", "Cris" }
GetMasterLootCandidate = function(slot, index) return candidates[index] end
GiveMasterLoot = function() end
assert(LT.OpenReserves())
for _, n in ipairs({ "Mario", "Luis", "Cris" }) do STUB.Receive("LVLM2", C.Encode("lr", STUB.Rec{ id = "v" .. ns.NameKey(n) .. "9103", i = 9103, v = GetServerTime() }), "GUILD", n .. "-Testrealm") end
STUB.Advance(5)
STUB.Fire("LOOT_OPENED")
local sid = LS.session.id
local function answer(name, v, m) STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9103, r = "roll", v = v, m = m }), "WHISPER", name .. "-Testrealm") end
STUB.Fire("CHAT_MSG_SYSTEM", string.format(RANDOM_ROLL_RESULT, "Mario", 71, 1, 100)); answer("Mario", 71, 100)
answer("Luis", 99, 100)
STUB.Fire("CHAT_MSG_SYSTEM", string.format(RANDOM_ROLL_RESULT, "Cris", 40, 1, 50)); answer("Cris", 40, 50)
assert(LS.session.responses[9103].Luis.ok == false, "Luis's roll not seen")
LW.Select(1)
local row
for _, r in ipairs(LW.rows) do if r:IsShown() and r.candidate.name == "Mario" then row = r end end
assert(LW.Give(row) and not S.Get("lsu", SP.UseId("Mario", 9103, sid)), "nothing spent before the hand-over")
STUB.Fire("LOOT_SLOT_CLEARED", 1)
assert(LT.History()[1].to == "Mario" and LT.History()[1].pf == "ml", "the award from the hand-over")
assert(S.Get("lsu", SP.UseId("Mario", 9103, sid)) and S.Get("lsu", SP.UseId("Luis", 9103, sid)), "Mario and Luis (unverified) rolled with their bonus")
assert(not S.Get("lsu", SP.UseId("Cris", 9103, sid)), "Cris rolled 50: not an SR+ roll")
assert(S.Get("lsw", SP.WonId("Mario", 9103, LT.History()[1].id)), "Mario's win, a reserver")
STUB.Fire("LOOT_CLOSED")
print("ok")
