-- The group catch-up's request and answer, hardened (review I1, I2): lgq carries the newest rules revision the asker
-- holds (r) as well as its newest loot change (t), and the leader whispers rules records only newer than r: ten
-- guildmates up to date zoning in cost nothing. At most three inside catch-ups run at once; the others wait their turn.
-- The group copies and the request wait out a boss encounter (IsEncounterInProgress, even out of combat); a request
-- that could not go during a long one is asked again after it.
STUB.Fire("ADDON_LOADED", "LevelMates")
STUB.Fire("PLAYER_ENTERING_WORLD", true, false)
local _, ns = ...
local C, S, LR = ns.Comm, ns.Sync, ns.LootRaid
local mates = { "Tester", "Mario", "Ana", "Luis", "Pepe", "Rosa", "Juan", "Eva", "Teo", "Lola", "Paco", "Bea" }
STUB.guildMembers = {}
STUB.guildRoles = { Tester = 2 }
for _, n in ipairs(mates) do STUB.guildMembers[n] = true end
ns.Roster.InvalidateGuildRoster()
STUB.iAmOfficer = true
STUB.Advance(2)
IsInGroup = function() return true end
IsInRaid = function() return true end
STUB.groupSize = #mates
for i, n in ipairs(mates) do STUB.units["raid" .. i] = { name = n } end
local leader = "Tester"
UnitIsGroupLeader = function(u) return (u == "player" and leader == "Tester") or (STUB.units[u] and STUB.units[u].name == leader) or false end
assert(LR.SetRules({ boss = 10, att = 5 }))
STUB.Advance(1)
local function whispers() local n = 0; for _, s in ipairs(STUB.sent) do if s.chatType == "WHISPER" then n = n + 1 end end; return n end
local function newest(rules)
	local t = 0
	for _, k in ipairs(S.Types("board")) do
		if S.Spec(k).group and (rules == nil or (LR.RULE_TYPES[k] == true) == rules) then for _, r in pairs(S.Store(k)) do t = math.max(t, r.v) end end
	end
	return t
end
assert(LR.RULE_TYPES.lan, "the announce setting is a rules record too")

-- zone-in with the raid open by hand, before any kill: ten askers up to date get nothing
STUB.inInstance = true
STUB.Fire("ZONE_CHANGED_NEW_AREA")
LR.Start()
STUB.Advance(1)
local w0 = whispers()
for i = 2, 11 do STUB.Receive("LVLM2", C.Encode("lgq", { t = newest(), r = newest(true) }), "RAID", mates[i] .. "-Testrealm") end
STUB.Advance(20)
assert(whispers() == w0, "up to date: no whispers (" .. (whispers() - w0) .. ")")

-- the rules changed since: each asker gets the changed rules only, three at a time
local r0 = newest(true)
for i = 1, 40 do assert(ns.Loot.Post("Pj" .. i, 1, "adj", "x", { raid = ns.char.lootRaid.id })) end   -- they hold these
STUB.Advance(61)
assert(LR.SetRules({ boss = 12 }))
STUB.Advance(1)
local t1 = newest()
w0 = whispers()
for i = 2, 7 do STUB.Receive("LVLM2", C.Encode("lgq", { t = t1, r = r0 }), "RAID", mates[i] .. "-Testrealm") end
STUB.Advance(0.5)
assert(S.RaidCatchups() <= 3, "at most three at once: " .. S.RaidCatchups())
STUB.Advance(60)
local got = whispers() - w0
assert(got == 6, "each of the six got the one changed rules record, in turns: " .. got)

-- the request: held during an encounter (out of combat too), sent after it
leader = "Mario"
STUB.Advance(61)
local function asks() local n = 0; for _, s in ipairs(STUB.sent) do if s.chatType == "RAID" and C.Decode(s.msg) == "lgq" then n = n + 1 end end; return n end
local a0 = asks()
IsEncounterInProgress = function() return true end
assert(LR.AskGroup(), "queued")
STUB.Advance(5)
assert(asks() == a0, "not during the encounter")
assert(ns.Loot.Post("Ana", 3, "adj", "en el combate"))
STUB.Advance(5)
local raidLk = 0
for _, s in ipairs(STUB.sent) do if s.chatType == "RAID" and C.Decode(s.msg) == "lk" then raidLk = raidLk + 1 end end
IsEncounterInProgress = function() return false end
STUB.Advance(2)
assert(asks() == a0 + 1, "sent after it")
local raidLk2 = 0
for _, s in ipairs(STUB.sent) do if s.chatType == "RAID" and C.Decode(s.msg) == "lk" then raidLk2 = raidLk2 + 1 end end
assert(raidLk2 == raidLk + 1, "the group copy waited for the encounter's end too")
-- a long encounter drops the held request (ten minutes): asked again when it ends
STUB.Advance(61)
IsEncounterInProgress = function() return true end
assert(LR.AskGroup())
STUB.Advance(C.HOLD_RAID + 5)
assert(asks() == a0 + 1, "dropped after ten minutes held")
IsEncounterInProgress = function() return false end
STUB.Fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 0)
STUB.Advance(LR.ASK_WAIT + 2)
assert(asks() == a0 + 2, "asked again after the encounter")
print("ok")
