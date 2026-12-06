-- Fixes of the final review: the session's mode (not the rules') picks the book; an unknown price must be typed; typed costs stay with the item
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local EP, LT, LW, LS, LC, LR, C, L, R, S = ns.Epgp, ns.Loot, ns.LootWindow, ns.LootSession, ns.LootCard, ns.LootRaid, ns.Comm, ns.L, ns.Roster, ns.Sync
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
STUB.items[9102] = "|cffa335ee|Hitem:9102::::::::60:::::::|h[Casco]|h|r"; STUB.itemInfo[9102] = { q = 4, il = 66, loc = "INVTYPE_HEAD" }
local function sentAfter(n, kind, chatType) local out = {}; for i = n + 1, #STUB.sent do local k, f = C.Decode(STUB.sent[i].msg); if k == kind and (not chatType or STUB.sent[i].chatType == chatType) then f._to = STUB.sent[i].target; out[#out + 1] = f end end; return out end
local function shown() local out = {}; for _, r in ipairs(LW.rows) do if r:IsShown() then out[#out + 1] = r end end; return out end
C_PartyInfo = { GetLootMethod = function() return 2 end }; Enum.LootMethod = { Master = 2 }
STUB.inInstance = true; STUB.groupSize = 3
IsInGroup = function() return true end; IsInRaid = function() return false end
STUB.units.party1 = { name = "Mario" }; STUB.units.party2 = { name = "Luis" }
STUB.items[9103] = "|cffa335ee|Hitem:9103::::::::60:::::::|h[Misterio]|h|r"   -- no itemInfo: no known price
local corpse = { 9101, 9103 }
GetNumLootItems = function() return #corpse end
GetLootSlotLink = function(i) return STUB.items[corpse[i]] end
GetLootSlotInfo = function() return 134400, "x", 1, 0, 4 end
GetMasterLootCandidate = nil; GiveMasterLoot = nil   -- no master loot list here: Give records the award by hand
EP.Post("Mario", 100, 0, "ep", "inicio")           -- PR 1.00
EP.Post("Luis", 100, 50, "adj", "inicio")          -- PR 0.67
assert(LR.SetRules({ mode = "epgp" }))


STUB.Fire("LOOT_OPENED")
local sid = LS.session.id
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9101, r = "main" }), "WHISPER", "Luis-Testrealm")
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9103, r = "main" }), "WHISPER", "Mario-Testrealm")
-- the rules change to DKP mid-session: the session still charges GP
assert(LR.SetRules({ mode = "dkp" }))
LT.Post("Luis", 500, "att", "dkp")
local dkp0 = LT.Balance("Luis")
LW.Select(1)
local rows = shown()
assert(rows[1].candidate.name == "Luis", "Luis first")
assert(LW.Give(rows[1]), "given")
local _, gp = EP.Of("Luis")
assert(gp == 106 and LT.Balance("Luis") == dkp0, "GP charged, no DKP spent: " .. gp .. " / " .. LT.Balance("Luis"))
assert(EP.IsEntry(LT.History()[1].k), "the cost is an EPGP entry")
-- an item with no known price: refused while the box is empty; a typed 0 gives it free
LW.Select(1)
rows = shown()
assert(rows[1].candidate.name == "Mario" and rows[1].cost:GetText() == "", "Mario, no price")
local before = #S.List("le")
assert(LW.Give(rows[1]) == false and LT.History()[1].i == 9101, "refused while empty")
rows[1].cost:SetText("0"); rows[1].cost.scripts.OnTextChanged(rows[1].cost, true)
assert(LW.Give(shown()[1]) and LT.History()[1].i == 9103 and LT.History()[1].c == 0, "given free")
assert(#S.List("le") == before and LT.History()[1].k == nil, "no GP entry for it")
print("ok")
