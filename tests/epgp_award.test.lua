-- Awards in EPGP (spec 2026-12-06, decision 7): an award's cost is a GP entry (no balance needed), the award
-- points to it; a correction moves the GP to the new receiver in EPGP even if the mode changed since; a cancel
-- gives it back; in DKP awards still spend DKP
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local EP, LT, LR, R, S = ns.Epgp, ns.Loot, ns.LootRaid, ns.Roster, ns.Sync
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"
assert(LR.SetRules({ mode = "epgp" }))
local aw = LT.Award(9101, "Luis", { cost = 56, proof = "manual", response = "main", raid = "r1" })
assert(aw and select(2, EP.Of("Luis")) == 56 and LT.Balance("Luis") == 0, "56 GP, no DKP")
local h = LT.History()[1]
assert(h.c == 56 and EP.IsEntry(h.k), "the award points to its GP entry")
local d = S.Get("le", h.k).d
assert(d.k == "gp" and d.gp == 56 and d.i == 9101 and d.s == "main" and d.g == "r1" and d.r == "Mandoble", "the entry: item, answer, raid, the item's name")
local nt = ns.Loot.NightText("r1")
assert(nt:find("56 " .. ns.L.EPGP_GP, 1, true) and not nt:find(ns.L.LOOT_PTS, 1, true), "night text says GP: " .. nt)
-- no cost: no entry
local free = LT.Award(9101, "Mario", { proof = "manual" })
assert(free and not LT.History()[1].k and select(2, EP.Of("Mario")) == 0, "free: nothing charged")
-- a correction after switching to DKP still moves GP, not DKP
assert(LR.SetRules({ mode = "dkp" }))
local aw2 = LT.Correct(aw, "Mario", "era de Mario")
assert(aw2 and select(2, EP.Of("Luis")) == 0 and select(2, EP.Of("Mario")) == 56 and LT.Balance("Mario") == 0, "GP moved to Mario: " .. select(2, EP.Of("Mario")))
-- a cancel gives it back
assert(LT.Cancel(aw2, "nadie") and select(2, EP.Of("Mario")) == 0, "cancelled, GP back")
-- DKP awards spend DKP, as before
LT.Post("Ana", 20, "adj", "inicio")
local aw3 = LT.Award(9101, "Ana", { cost = 5, proof = "manual" })
assert(aw3 and LT.Balance("Ana") == 15 and select(2, EP.Of("Ana")) == 0, "DKP spend")
assert(LT.Cancel(aw3, "x") and LT.Balance("Ana") == 20, "DKP refund")
-- the book comes from the entry id: an EPGP entry that has not synced here still corrects in EPGP
assert(LR.SetRules({ mode = "epgp" }))
local aw4 = LT.Award(9101, "Luis", { cost = 56, proof = "manual" })
local k4 = LT.History()[1].k
assert(k4:sub(1, 1) == "e")
LT.Post("Mario", 100, "adj", "inicio")
local dkpBefore = LT.Balance("Mario")
local gpBefore = select(2, EP.Of("Mario"))
ns.Sync.Store("le")[k4] = nil
assert(LR.SetRules({ mode = "dkp" }))
local aw5 = LT.Correct(aw4, "Mario", "era de Mario")
assert(aw5 and select(2, EP.Of("Mario")) == gpBefore + 56 and LT.Balance("Mario") == dkpBefore, "unsynced entry: GP, no DKP")
print("ok")
