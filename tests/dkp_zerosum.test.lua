-- Zero-sum in DKP (spec 2026-12-07, decision 3): an award with a DKP cost shares the cost out as adj entries whose
-- ids come from the spend and the person (no f: nothing points to the spend, so an older officer can still refund
-- it): the whole part each and the rest one by one by name, so it adds up exactly; among the others
-- present, everyone present or those who asked; nobody to share with, nothing shared; a retry writes nothing twice;
-- a cancel or a correction takes the shares back; never in EPGP, with the rule off or outside DKP; two officers'
-- copies of a share converge
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local DR, LT, LR, EP, R, S, C, L = ns.DkpRules, ns.Loot, ns.LootRaid, ns.Epgp, ns.Roster, ns.Sync, ns.Comm, ns.L
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"
STUB.groupSize = 4
IsInGroup = function() return true end; IsInRaid = function() return false end
STUB.units.party1 = { name = "Mario" }; STUB.units.party2 = { name = "Luis" }; STUB.units.party3 = { name = "Ana" }
local function bal(name) return (LT.Balance(name)) end
local function shares(spend) return #DR.Shares(spend) end
local function spendOf(aw) return S.Get("la", aw).d.k end
assert(LR.SetRules({ mode = "dkp" }) and DR.SetRules({ zeroSum = true, zeroWho = "others" }))
LT.Post("Mario", 100, "adj", "inicio"); LT.Post("Luis", 50, "adj", "inicio")
-- the split itself
local sp = DR.Split(10, { "Tester", "Luis", "Ana" })
assert(#sp == 3 and sp[1].name == "Ana" and sp[1].points == 4 and sp[2].name == "Luis" and sp[2].points == 3 and sp[3].name == "Tester" and sp[3].points == 3, "10 among 3: 4, 3, 3, the rest to the first by name")
sp = DR.Split(2, { "Tester", "Luis", "Ana" })
assert(#sp == 2 and sp[1].name == "Ana" and sp[2].name == "Luis", "2 among 3: two shares of 1, no share of 0")
assert(#DR.Split(10, {}) == 0 and #DR.Split(0, { "Ana" }) == 0, "nobody, or nothing to share")

-- others: 10 from Mario to Ana 4, Luis 3, Tester 3
local aw = LT.Award(9101, "Mario", { cost = 10, proof = "manual" })
local spend = spendOf(aw)
assert(aw and bal("Mario") == 90 and bal("Ana") == 4 and bal("Luis") == 53 and bal("Tester") == 3, "shared among the others: " .. bal("Ana") .. "/" .. bal("Luis") .. "/" .. bal("Tester"))
local share = S.Get("lk", DR.ShareId(spend, "Ana"))
assert(share and share.id == LT.OperationId("zs:" .. spend, "Ana") and share.d.k == "adj" and share.d.p == 4 and share.d.f == nil and share.d.i == 9101 and share.d.r == string.format(L.DKP_ZS_REASON, "Mandoble"), "a share: adj, its id from the spend, no f, its reason")
for _, rec in ipairs(S.List("lk")) do assert(rec.d.f ~= spend, "nothing points to the spend: an older officer's refund check finds it unrefunded") end
assert(DR.HasShares(spend) and #DR.Shares(spend) == 3, "three shares")
-- a retry writes nothing twice
local before = #S.List("lk")
assert(DR.ZeroSum(spend) == 3 and #S.List("lk") == before and bal("Ana") == 4, "a retry finds them written")
-- a cancel: the spend back and every share taken back, once
assert(LT.Cancel(aw, "error"))
assert(bal("Mario") == 100 and bal("Ana") == 0 and bal("Luis") == 50 and bal("Tester") == 0, "all back: " .. bal("Mario") .. "/" .. bal("Ana") .. "/" .. bal("Luis") .. "/" .. bal("Tester"))
assert(#DR.UndoShares(spend, "otra vez") == 0 and select(2, DR.UndoShares(spend, "otra vez")) == 0 and select(2, LT.Refund(spend, "otra vez")) == "done", "not twice")

-- all: 9 among the four, Mario too: Ana 3, Luis 2, Mario 2, Tester 2
DR.SetRules({ zeroWho = "all" })
local aw2 = LT.Award(9101, "Mario", { cost = 9, proof = "manual" })
assert(bal("Mario") == 93 and bal("Ana") == 3 and bal("Luis") == 52 and bal("Tester") == 2, "everyone, the winner too: " .. bal("Mario"))
-- a correction to Luis: the cost moves, the old shares go, new ones (still everyone) come
local aw3 = LT.Correct(aw2, "Luis", "era de Luis")
assert(aw3 and DR.HasShares(spendOf(aw3)), "corrected, shared again")
assert(bal("Mario") == 102 and bal("Luis") == 43 and bal("Ana") == 3 and bal("Tester") == 2, "Mario 100 + 2, Luis 50 - 9 + 2: " .. bal("Mario") .. "/" .. bal("Luis") .. "/" .. bal("Ana") .. "/" .. bal("Tester"))
LT.Cancel(aw3, "fin")
assert(bal("Mario") == 100 and bal("Luis") == 50 and bal("Ana") == 0 and bal("Tester") == 0, "cancelled: as at the start")

-- askers: those who asked and did not win; without the session's answers, as others
DR.SetRules({ zeroWho = "askers" })
LT.Award(9101, "Mario", { cost = 7, proof = "manual", askers = { "Ana", "Luis", "Mario" } })
assert(bal("Mario") == 93 and bal("Ana") == 4 and bal("Luis") == 53 and bal("Tester") == 0, "7 to Ana 4, Luis 3, not the winner nor Tester")
LT.Award(9101, "Mario", { cost = 5, proof = "manual" })
assert(bal("Mario") == 88 and bal("Ana") == 6 and bal("Luis") == 55 and bal("Tester") == 1, "no session: the others, 2, 2, 1: " .. bal("Ana") .. "/" .. bal("Luis") .. "/" .. bal("Tester"))
-- nobody to share with: only the winner asked; out of a group
local awn = LT.Award(9101, "Mario", { cost = 3, proof = "manual", askers = { "Mario" } })
assert(bal("Mario") == 85 and shares(spendOf(awn)) == 0, "only the winner asked: nothing shared")
DR.SetRules({ zeroWho = "others" })
IsInGroup = function() return false end
awn = LT.Award(9101, "Mario", { cost = 2, proof = "manual" })
assert(bal("Mario") == 83 and shares(spendOf(awn)) == 0, "no group: nothing shared")
IsInGroup = function() return true end
-- never in EPGP, with the rule off, or outside DKP
assert(LR.SetRules({ mode = "epgp" }))
local awe = LT.Award(9101, "Luis", { cost = 20, proof = "manual" })
assert(EP.IsEntry(S.Get("la", awe).d.k) and bal("Ana") == 6 and select(2, EP.Of("Luis")) == 20, "EPGP: GP, nothing shared")
assert(LR.SetRules({ mode = "council" }))
local awc = LT.Award(9101, "Mario", { cost = 1, proof = "manual" })
assert(bal("Mario") == 82 and shares(spendOf(awc)) == 0, "council: a typed cost is not shared")
assert(LR.SetRules({ mode = "dkp" }) and DR.SetRules({ zeroSum = false }))
local awo = LT.Award(9101, "Mario", { cost = 4, proof = "manual" })
assert(bal("Mario") == 78 and shares(spendOf(awo)) == 0, "rule off: nothing shared")
-- two officers' copies of a share converge: Ana's newer copy replaces mine; a plain entry stays its writer's
DR.SetRules({ zeroSum = true })
local awt = LT.Award(9101, "Mario", { cost = 3, proof = "manual" })
local st = spendOf(awt)
local sid = DR.ShareId(st, "Luis")
local newer = GetServerTime() + 100
STUB.Receive("LVLM2", C.Encode("lk", STUB.Rec{ id = sid, w = "Luis", p = 1, k = "adj", r = S.Get("lk", sid).d.r, i = 9101, v = newer }), "GUILD", "Ana-Testrealm")
assert(S.Get("lk", sid).v == newer and bal("Luis") == 56, "Ana's newer copy of the share replaced mine: " .. bal("Luis"))
-- only a copy of the same entry (the same person and kind): another officer cannot turn it into someone else's
STUB.Receive("LVLM2", C.Encode("lk", STUB.Rec{ id = sid, w = "Ana", p = 1, k = "adj", r = "x", v = newer + 2 }), "GUILD", "Ana-Testrealm")
STUB.Receive("LVLM2", C.Encode("lk", STUB.Rec{ id = sid, w = "Luis", p = 1, k = "att", r = "x", v = newer + 3 }), "GUILD", "Ana-Testrealm")
assert(S.Get("lk", sid).v == newer and S.Get("lk", sid).d.w == "Luis" and S.Get("lk", sid).d.k == "adj", "another person or kind under the same id: refused")
STUB.Receive("LVLM2", C.Encode("lk", STUB.Rec{ id = st, w = "Mario", p = -300, k = "spend", r = "x", v = newer + 1 }), "GUILD", "Ana-Testrealm")
assert(S.Get("lk", st).d.p == -3, "a spend is not replaced by another officer")
print("ok")
