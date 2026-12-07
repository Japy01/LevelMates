-- Zero-sum undone (spec 2026-12-07, decision 3; final review fixes 3 and 4): a share whose receiver already spent
-- it cannot be taken back (balances never go below 0): one clear message names them, and a later refund of the
-- spend tries those again without refunding twice what came back; a correction of a shared award away from the
-- group shares among the old receivers and the old winner (but the new winner), so no points vanish
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local DR, LT, LR, R, S, L = ns.DkpRules, ns.Loot, ns.LootRaid, ns.Roster, ns.Sync, ns.L
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"
STUB.groupSize = 4
IsInGroup = function() return true end; IsInRaid = function() return false end
STUB.units.party1 = { name = "Mario" }; STUB.units.party2 = { name = "Luis" }; STUB.units.party3 = { name = "Ana" }
local function bal(name) return (LT.Balance(name)) end
local function total() local t = 0; for _, s in ipairs(LT.Standings()) do t = t + s.total end; return t end
local function saidSince(n, pattern) local out = {}; for i = n + 1, #STUB.printed do if STUB.printed[i]:find(pattern, 1, true) then out[#out + 1] = STUB.printed[i] end end; return out end
local function lowSaid(n) local k = 0; for i = n + 1, #STUB.printed do if STUB.printed[i]:find(string.format(L.LOOT_LOW, "", 0):sub(1, 12), 1, true) then k = k + 1 end end; return k end
assert(LR.SetRules({ mode = "dkp" }) and DR.SetRules({ zeroSum = true, zeroWho = "others" }))
LT.Post("Mario", 100, "adj", "inicio"); LT.Post("Luis", 100, "adj", "inicio")

-- fix 3: Mario's 30 shared, 10 each; Ana spends hers, then the award is cancelled
local aw = LT.Award(9101, "Mario", { cost = 30, proof = "manual" })
local spend = S.Get("la", aw).d.k
assert(bal("Ana") == 10 and bal("Luis") == 110 and bal("Tester") == 10, "shared: 10 each")
LT.Post("Ana", -10, "spend", "Anillo")
local n = #STUB.printed
assert(LT.Cancel(aw, "error"))
assert(bal("Mario") == 100 and bal("Luis") == 100 and bal("Tester") == 0 and bal("Ana") == 0, "Mario's cost back, Luis's and mine taken back, Ana's not")
local msg = string.format(L.DKP_ZS_UNDO_LOW, 1, "Ana")
assert(#saidSince(n, msg) == 1 and lowSaid(n) == 0, "one clear message, no low-balance line per share: " .. table.concat(STUB.printed, " / ", n + 1))
-- UndoShares says who could not be taken back
local failed, undone = DR.UndoShares(spend, "otra vez")
assert(#failed == 1 and failed[1] == "Ana" and undone == 0, "Ana still owes hers")
-- Ana has points again: a second refund of the spend takes her share back, and only hers
LT.Post("Ana", 15, "adj", "premio")
n = #STUB.printed
local ok, why = LT.Refund(spend, "reintento")
assert(not ok and why == "done", "the spend itself is not refunded twice")
assert(bal("Mario") == 100 and bal("Luis") == 100 and bal("Tester") == 0 and bal("Ana") == 5, "Ana's share back, nothing else moved: " .. bal("Ana") .. "/" .. bal("Luis"))
assert(#saidSince(n, string.format(L.DKP_ZS_UNDO_LOW, 1, "")) == 0, "nothing left to say")
LT.Refund(spend, "otra")
assert(bal("Ana") == 5 and bal("Luis") == 100 and bal("Tester") == 0, "a third time: nothing")

-- fix 4: Mario's 30 shared in the raid, corrected to Luis after it (no group): the total does not move
LT.Post("Ana", -5, "spend", "Botas")
local aw2 = LT.Award(9101, "Mario", { cost = 30, proof = "manual" })
assert(bal("Mario") == 70 and bal("Ana") == 10 and bal("Luis") == 110 and bal("Tester") == 10, "shared again")
local before = total()
IsInGroup = function() return false end
local aw3 = LT.Correct(aw2, "Luis", "era de Luis")
assert(aw3, "corrected")
assert(total() == before, "no points vanish: " .. total() .. " vs " .. before)
assert(bal("Mario") == 110 and bal("Luis") == 70 and bal("Ana") == 10 and bal("Tester") == 10, "Mario 70 + 30 + 10; Luis 110 - 30 - 10; Ana and I keep 10: " .. bal("Mario") .. "/" .. bal("Luis") .. "/" .. bal("Ana") .. "/" .. bal("Tester"))
local new = S.Get("la", aw3).d.k
assert(#DR.Shares(new) == 3 and not S.Get("lk", DR.ShareId(new, "Luis")), "the new winner gets no share")
print("ok")
