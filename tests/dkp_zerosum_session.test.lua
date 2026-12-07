-- Zero-sum through the live session (spec 2026-12-07, decision 3; lesson: the session decides): a sealed-bid award
-- given by hand shares the winning bid among the others present; at a fixed price given by master loot, "askers"
-- shares it among those who answered main or off-spec in the session and did not win; a cancel takes it back; a
-- council session does not share even after the rules switch to DKP
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local DR, LT, LW, LS, LR, C, R, S = ns.DkpRules, ns.Loot, ns.LootWindow, ns.LootSession, ns.LootRaid, ns.Comm, ns.Roster, ns.Sync
R.InvalidateGuildRoster()
STUB.items[9001] = "|cffa335ee|Hitem:9001::::::::60:::::::|h[Objeto 9001]|h|r"
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
local function shown() local out = {}; for _, r in ipairs(LW.rows) do if r:IsShown() then out[#out + 1] = r end end; return out end
local function bal(name) return (LT.Balance(name)) end
C_PartyInfo = { GetLootMethod = function() return 2 end }; Enum.LootMethod = { Master = 2 }
STUB.inInstance = true; STUB.groupSize = 4
IsInGroup = function() return true end; IsInRaid = function() return false end
STUB.units.party1 = { name = "Mario" }; STUB.units.party2 = { name = "Luis" }; STUB.units.party3 = { name = "Ana" }
local corpse = { 9001 }
GetNumLootItems = function() return #corpse end
GetLootSlotLink = function(i) return STUB.items[corpse[i]] end
GetLootSlotInfo = function() return 134400, "x", 1, 0, 4 end
GetMasterLootCandidate = nil; GiveMasterLoot = nil
LT.Post("Mario", 100, "adj", "inicio"); LT.Post("Luis", 50, "adj", "inicio")
assert(LR.SetRules({ mode = "dkp" }) and DR.SetRules({ pricing = "bid", zeroSum = true, zeroWho = "others" }))

-- a sealed bid: Mario's 30 to Ana, Luis and Tester, 10 each
STUB.Fire("LOOT_OPENED")
local sid = LS.session.id
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9001, r = "bid", v = 30 }), "WHISPER", "Mario-Testrealm")
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9001, r = "pass" }), "WHISPER", "Luis-Testrealm")
LW.Select(1)
local row = shown()[1]
assert(row.candidate.name == "Mario", "Mario's bid first")
row.cost:SetText("30"); row.cost.scripts.OnTextChanged(row.cost, true)
assert(LW.Give(row), "given")
assert(bal("Mario") == 70 and bal("Ana") == 10 and bal("Luis") == 60 and bal("Tester") == 10, "the bid shared among the others: " .. bal("Mario") .. "/" .. bal("Ana") .. "/" .. bal("Luis") .. "/" .. bal("Tester"))
LS.Close(); STUB.Fire("LOOT_CLOSED")

-- a fixed price by master loot, among those who asked: Mario main and Ana off-spec asked, Luis passed; Mario wins, Ana gets the 56
assert(DR.SetRules({ pricing = "fixed", winner = "balance", zeroWho = "askers" }))
corpse = { 9101 }
local candidates = { "Tester", "Mario", "Luis", "Ana" }
GetMasterLootCandidate = function(slot, index) return candidates[index] end
GiveMasterLoot = function() end
STUB.Fire("LOOT_OPENED")
sid = LS.session.id
assert(LS.session.mode == "dkpfix", "a fixed price")
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9101, r = "main" }), "WHISPER", "Mario-Testrealm")
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9101, r = "os" }), "WHISPER", "Ana-Testrealm")
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9101, r = "pass" }), "WHISPER", "Luis-Testrealm")
LW.Select(1)
row = shown()[1]
assert(row.candidate.name == "Mario" and row.cost:GetText() == "56", "Mario, 56")
assert(LW.Give(row), "master loot from the click")
STUB.Fire("LOOT_SLOT_CLEARED", 1); STUB.Fire("LOOT_CLOSED")
local a = LT.History()[1]
assert(a.to == "Mario" and a.c == 56 and a.pf == "ml", "the award from the hand-over")
assert(bal("Mario") == 14 and bal("Ana") == 66 and bal("Luis") == 60 and bal("Tester") == 10, "the 56 to Ana alone: " .. bal("Mario") .. "/" .. bal("Ana") .. "/" .. bal("Luis"))
assert(#DR.Shares(a.k) == 1 and DR.Shares(a.k)[1].d.w == "Ana", "one share")
-- a cancel takes it back
assert(LT.Cancel(a.id, "error"))
assert(bal("Mario") == 70 and bal("Ana") == 10, "back: " .. bal("Mario") .. "/" .. bal("Ana"))
LS.Close()

-- a council session does not share, even after the rules switch to DKP mid-session
assert(LR.SetRules({ mode = "council" }))
GetMasterLootCandidate = nil; GiveMasterLoot = nil
corpse = { 9001 }
STUB.Fire("LOOT_OPENED")
sid = LS.session.id
assert(LS.session.mode == "council", "council")
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9001, r = "main" }), "WHISPER", "Mario-Testrealm")
assert(LR.SetRules({ mode = "dkp" }))
LW.Select(1)
row = shown()[1]
row.cost:SetText("6"); row.cost.scripts.OnTextChanged(row.cost, true)
assert(row.candidate.name == "Mario" and LW.Give(row), "given with a typed cost")
assert(bal("Mario") == 64 and bal("Ana") == 10 and bal("Luis") == 60 and #DR.Shares(LT.History()[1].k) == 0, "charged, not shared")
print("ok")
