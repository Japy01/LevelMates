-- What the bench earns (spec 2026-12-08-levelmates-standby-design, decisions 2 and 3): with each boss killed and at the
-- raid's close, at once with the present ones and in the same book (chosen at the kill): the rule's percent of the boss
-- and attendance points, rounded down, 0 writing nothing; the book EPGP only or EPGP and DKP; online in the guild at the
-- kill when the rule asks; each entry with its own operation id (the present one's plus ":bench"), so retries never
-- repeat it; someone who comes in from the bench is paid as present from that boss on, as bench before, never both; SK
-- and SR+ never see the bench; the reason says "Bench · boss" / "Bench · attendance raid"
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Mario = 4, Luis = 4, Ana = 4, Paco = 4, Pepe = 4 }; STUB.iAmOfficer = true
STUB.guildMembers = { Tester = true, Mario = true, Luis = true, Ana = true, Paco = true, Pepe = true }
STUB.memberInfo = { Ana = { presence = 1 }, Pepe = { presence = 1 } }   -- online; Paco is offline
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SB, LR, LT, EP, K, S, R, L = ns.Standby, ns.LootRaid, ns.Loot, ns.Epgp, ns.SuicideKings, ns.Sync, ns.Roster, ns.L
R.InvalidateGuildRoster()
local function benchEntries(name)
	local out = {}
	for _, e in ipairs(LT.Ledger(name)) do if SB.IsBenchReason(e.r) then out[#out + 1] = e end end
	return out
end

-- a raid group inside Molten Core, me leading; DKP, 10 a boss, 5 the attendance
assert(LR.SetRules({ mode = "dkp", boss = 10, att = 5 }))
STUB.inInstance = true; STUB.instanceName = "Núcleo de Magma"; STUB.groupSize = 3
IsInGroup = function() return true end; IsInRaid = function() return true end
UnitIsGroupLeader = function(unit) return unit == "player" end
STUB.units.raid1 = { name = "Tester" }; STUB.units.raid2 = { name = "Mario" }; STUB.units.raid3 = { name = "Luis" }
local r = LR.Start()
-- the defaults: on, 100 %, EPGP and DKP, online
local d = SB.Rules()
assert(d.on and d.boss == 100 and d.att == 100 and d.ledger == "both" and d.online, "the defaults")
assert(SB.Add("Ana") and SB.Add("Paco") and SB.Add("Pepe"))

-- boss 1: the online bench gets the boss's points in DKP, its own id; offline Paco nothing
STUB.Fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)
assert(LT.Balance("Mario") == 10, "present: 10")
assert(LT.Balance("Ana") == 10 and LT.Balance("Pepe") == 10, "online bench: 10 (100 %): " .. LT.Balance("Ana"))
assert(LT.Balance("Paco") == 0, "offline: nothing")
local e = benchEntries("Ana")[1]
assert(e and e.k == "boss" and e.r == string.format(L.BENCH_REASON, "Lucifron") and e.g == r.id, "the reason: " .. tostring(e and e.r))
assert(e.id == LT.OperationId(r.id .. ":boss:1:bench", "Ana"), "its own operation id")
assert(S.Get("lk", LT.OperationId(r.id .. ":boss:1", "Mario")), "the present one's id unchanged")
assert(next(ns.char.lootAutomaticAwards or {}) == nil, "nothing left to retry")

-- retries never repeat it: the same operation again, and a pending batch replayed
local pendingAgain = { guild = ns.GuildKey(), raid = r.id, boss = 1, names = { "Ana", "Pepe" }, points = 10, kind = "boss", reason = string.format(L.BENCH_REASON, "Lucifron"), bench = true }
ns.char.lootAutomaticAwards = { [r.id .. ":boss:1:bench"] = pendingAgain }
ns.Fire("LM_ANNOUNCED")
assert(LT.Balance("Ana") == 10 and #benchEntries("Ana") == 1 and next(ns.char.lootAutomaticAwards) == nil, "a retry: one entry")

-- require online off: Paco too; a percent rounded down: 55 % of 10 is 5
assert(SB.SetRules({ online = false, boss = 55 }))
STUB.Fire("ENCOUNTER_END", 664, "Magmadar", 9, 40, 1)
assert(LT.Balance("Paco") == 5 and LT.Balance("Ana") == 15, "55 % of 10, floored; offline counts now: " .. LT.Balance("Paco"))
-- 0 after the floor: no entry at all
assert(SB.SetRules({ boss = 5 }))
local n = #LT.Ledger("Ana")
STUB.Fire("ENCOUNTER_END", 665, "Gehennas", 9, 40, 1)
assert(#LT.Ledger("Ana") == n and LT.Balance("Mario") == 30, "5 % of 10 is 0: nothing written; the present still paid")

-- bench to present: Ana comes in for boss 4: paid as present, not as bench; before, as bench
assert(SB.SetRules({ boss = 100 }))
STUB.groupSize = 4; STUB.units.raid4 = { name = "Ana" }
STUB.Fire("GROUP_ROSTER_UPDATE")
assert(not SB.Has("Ana"), "in the group: off the list")
STUB.Fire("ENCOUNTER_END", 666, "Garr", 9, 40, 1)
assert(LT.Balance("Ana") == 25 and #benchEntries("Ana") == 2, "present for Garr, the earlier two as bench: " .. LT.Balance("Ana"))
assert(not S.Get("lk", LT.OperationId(r.id .. ":boss:4:bench", "Ana")) and S.Get("lk", LT.OperationId(r.id .. ":boss:4", "Ana")), "Garr: present only")
-- even if her name were still on the list at the kill, the group wins (never both for one boss)
ns.char.lootRaid.bench.Ana = { since = time(), by = "hand" }
STUB.Fire("ENCOUNTER_END", 667, "Shazzrah", 9, 40, 1)
assert(not S.Get("lk", LT.OperationId(r.id .. ":boss:5:bench", "Ana")) and LT.Balance("Ana") == 35, "Shazzrah: present only")

-- "EPGP only" with a DKP raid: the bench gets nothing
assert(SB.SetRules({ ledger = "ep" }))
local paco = LT.Balance("Paco")
STUB.Fire("ENCOUNTER_END", 668, "Golemagg", 9, 40, 1)
assert(LT.Balance("Paco") == paco, "EPGP only: nothing in DKP")
-- an EPGP raid: EP, in either setting
assert(LR.SetRules({ mode = "epgp" }))
STUB.Fire("ENCOUNTER_END", 669, "Sulfuron", 9, 40, 1)
assert((EP.Of("Paco")) == 10 and LT.Balance("Paco") == paco, "EPGP: EP for the bench: " .. tostring((EP.Of("Paco"))))
local found
for _, x in ipairs(EP.Ledger("Paco")) do if x.r == string.format(L.BENCH_REASON, "Sulfuron") then found = x end end
assert(found and found.id == EP.OperationId(r.id .. ":boss:7:bench", "Paco"), "EP entry with its own id")
assert(SB.SetRules({ ledger = "both" }))
-- off: nothing
assert(SB.SetRules({ on = false }))
STUB.Fire("ENCOUNTER_END", 670, "Majordomo", 9, 40, 1)
assert((EP.Of("Paco")) == 10, "off: nothing")
assert(SB.SetRules({ on = true }))

-- SK: the bench gets no points and never enters the list
assert(LR.SetRules({ mode = "sk" }))
STUB.Fire("ENCOUNTER_END", 671, "Ragnaros", 9, 40, 1)
for _, nm in ipairs(K.List()) do assert(nm ~= "Paco" and nm ~= "Pepe", "the bench is not on the SK list: " .. nm) end
assert((EP.Of("Paco")) == 10 and LT.Balance("Paco") == paco, "SK: nothing for the bench")

-- the close: attendance to the present, the attendance percent to the bench (Ana: present only), then the list goes
assert(LR.SetRules({ mode = "dkp" }) and SB.SetRules({ att = 50 }))
local before = { Ana = LT.Balance("Ana"), Paco = LT.Balance("Paco"), Pepe = LT.Balance("Pepe"), Mario = LT.Balance("Mario") }
LR.Stop()
assert(LT.Balance("Mario") == before.Mario + 5, "present attendance")
assert(LT.Balance("Paco") == before.Paco + 2 and LT.Balance("Pepe") == before.Pepe + 2, "50 % of 5, floored: 2")
assert(LT.Balance("Ana") == before.Ana + 5, "Ana: present attendance only")
local last
for _, x in ipairs(benchEntries("Paco")) do if x.k == "att" then last = x end end
assert(last.k == "att" and last.r == string.format(L.BENCH_ATT_REASON, "Núcleo de Magma", date("%d/%m", r.started)) and last.id == LT.OperationId(r.id .. ":att:bench", "Paco"), "the attendance's reason and id: " .. tostring(last.r))
assert(not ns.char.lootRaid and #SB.List() == 0, "closed: the list is gone")
print("ok")
