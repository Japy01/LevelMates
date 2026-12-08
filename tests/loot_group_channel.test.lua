-- Loot records over the group channel (0.12.1): what comes in on RAID/PARTY (only the loot kinds, their tombstones and
-- blobs carrying them, from a guildmate in my group), what goes out (only inside, never in a fight, dropped once out of
-- the instance: the guild copy does it then), and the leader's answer to a group catch-up request (lgq).
STUB.Fire("ADDON_LOADED", "LevelMates")
STUB.Fire("PLAYER_ENTERING_WORLD", true, false)
local _, ns = ...
local C, S = ns.Comm, ns.Sync
STUB.guildRoles = { Mario = 2, Ana = 4, Luis = 4, Tester = 4 }
ns.Roster.InvalidateGuildRoster()
STUB.Advance(2)
-- my raid: me, Mario (officer) and Ana; Luis is a guildmate outside it
IsInGroup = function() return true end
IsInRaid = function() return true end
STUB.groupSize = 3
for i, name in ipairs({ "Tester", "Mario", "Ana" }) do STUB.units["raid" .. i] = { name = name } end
local leader = "Mario"
UnitIsGroupLeader = function(u) return (u == "player" and leader == "Tester") or (STUB.units[u] and STUB.units[u].name == leader) or false end
STUB.inInstance = true
STUB.Advance(1)

local function rec(f) return STUB.Rec(f) end
local function raidSent(kind)
	local n = 0
	for _, s in ipairs(STUB.sent) do
		if s.chatType == "RAID" and (not kind or s.msg:find("\31" .. kind .. "\31", 1, true)) then n = n + 1 end
	end
	return n
end

-- in: an officer's ledger entry from a guildmate in my group is taken at once
STUB.Receive("LVLM2", C.Encode("lk", rec({ id = "kmario1", w = "Ana", p = 10, k = "boss", r = "Lucifron" })), "RAID", "Mario-Testrealm")
assert(ns.Loot.Balance("Ana") == 10, "a loot entry over the raid channel is applied")
-- from a guildmate who is not in my group: not taken
STUB.Receive("LVLM2", C.Encode("lk", rec({ id = "kluis1", w = "Ana", p = 5, k = "adj", r = "x" })), "RAID", "Luis-Testrealm")
assert(ns.Loot.Balance("Ana") == 10, "not from someone outside my group")
-- other kinds are not heard on the group channel (a heartbeat, a question)
local heard = false
C.OnMessage("hb", function() heard = true end)
STUB.Receive("LVLM2", C.Encode("hb", { l = 30, z = 1 }), "RAID", "Mario-Testrealm")
STUB.Receive("LVLM2", C.Encode("ask", rec({ x = "hola", c = "WARRIOR" })), "RAID", "Mario-Testrealm")
assert(not heard and #S.List("ask") == 0, "only loot kinds come in over the raid channel")
-- a tombstone of a loot type comes in (the round of reserves closed)
STUB.Receive("LVLM2", C.Encode("lro", rec({ id = "round", on = 1 })), "GUILD", "Mario-Testrealm")
assert(ns.Loot.ReservesOpen(), "the round is open")
STUB.Receive("LVLM2", C.Encode("x", rec({ t = "lro", id = "round" })), "RAID", "Mario-Testrealm")
assert(not ns.Loot.ReservesOpen(), "its tombstone over the raid channel closes it")
-- ...but not a tombstone of another type
STUB.Receive("LVLM2", C.Encode("ask", rec({ id = "q9", x = "hola", c = "WARRIOR" })), "GUILD", "Mario-Testrealm")
assert(#S.List("ask") == 1)
STUB.Receive("LVLM2", C.Encode("x", rec({ t = "ask", id = "q9" })), "RAID", "Mario-Testrealm")
assert(#S.List("ask") == 1, "a tombstone of a non-loot type is not heard on the raid channel")
-- a blob carrying a loot record comes in; one carrying another kind does not
local function blobOf(kind, fields)
	local keys, parts = {}, {}
	for k in pairs(fields) do keys[#keys + 1] = k end
	table.sort(keys)
	for _, k in ipairs(keys) do parts[#parts + 1] = k .. "=" .. tostring(fields[k]) end
	local inner = kind .. "~" .. table.concat(parts, ";")
	local out, total = {}, math.ceil(#inner / C.BLOB_PART)
	for i = 1, total do out[i] = C.Encode("bl", { k = "b" .. kind, i = i .. "/" .. total, p = inner:sub((i - 1) * C.BLOB_PART + 1, i * C.BLOB_PART) }) end
	return out
end
for _, m in ipairs(blobOf("lk", rec({ id = "kblob1", w = "Ana", p = 1, k = "adj", r = string.rep("r", 79) }))) do STUB.Receive("LVLM2", m, "RAID", "Mario-Testrealm") end
assert(ns.Loot.Balance("Ana") == 11, "a blob carrying a loot record is applied")
for _, m in ipairs(blobOf("ask", rec({ id = "qblob", x = string.rep("y", 150), c = "WARRIOR" }))) do STUB.Receive("LVLM2", m, "RAID", "Mario-Testrealm") end
assert(#S.List("ask") == 1, "a blob carrying another kind is not")

-- out: as an officer inside, my entry goes to the raid and its guild copy waits (an officer by the guild's rule: the
-- game's own flag alone does not make one)
STUB.iAmOfficer = true; STUB.guildRoles.Tester = 2; ns.Roster.InvalidateGuildRoster()
local before = raidSent("lk")
assert(ns.Loot.Post("Ana", 3, "adj", "a mano"))
STUB.Advance(1)
assert(raidSent("lk") == before + 1, "my loot entry went to the raid")
for _, s in ipairs(STUB.sent) do assert(s.chatType ~= "GUILD" or not s.msg:find("\31lk\31", 1, true), "its guild copy waits for the exit") end
-- a question inside: never to the raid
assert(S.Put("ask", "q2", { x = "hola", c = "WARRIOR" }))
STUB.Advance(1)
assert(raidSent("ask") == 0, "a non-loot record does not go to the raid")
-- in a fight the group copy waits; I leave the instance before it went: it is dropped, the guild copy goes once
STUB.inCombat = true
assert(ns.Loot.Post("Ana", 4, "adj", "en combate"))
STUB.Advance(2)
assert(raidSent("lk") == before + 1, "nothing during the fight")
STUB.inCombat = false
STUB.inInstance = false
STUB.Fire("ZONE_CHANGED_NEW_AREA")
STUB.Advance(10)
assert(raidSent("lk") == before + 1, "out of the instance: the group copy is dropped")
local guild = 0
for _, s in ipairs(STUB.sent) do if s.chatType == "GUILD" and s.msg:find("\31lk\31", 1, true) then guild = guild + 1 end end
assert(guild == 2, "both entries went to the guild once each (got " .. guild .. ")")
-- outside an instance nothing goes to the group at all
assert(ns.Loot.Post("Ana", 1, "adj", "fuera"))
STUB.Advance(2)
assert(raidSent("lk") == before + 1, "outside, the guild is enough")

-- the group catch-up: asked inside, after entering the world; not by the leader, at most once a minute
STUB.inInstance = true
STUB.Fire("ZONE_CHANGED_NEW_AREA")
STUB.Advance(61)   -- the login's own ask (inside, in the group) was less than a minute ago
local asked = raidSent("lgq")
STUB.Fire("PLAYER_ENTERING_WORLD", false, false)
STUB.Advance(6)
assert(raidSent("lgq") == asked + 1, "entering the world inside a group asks it")
STUB.Fire("PLAYER_ENTERING_WORLD", false, false)
STUB.Advance(6)
assert(raidSent("lgq") == asked + 1, "not twice in a minute")
-- joining a group inside asks too
STUB.Advance(60)
STUB.groupSize = 0
STUB.Fire("GROUP_ROSTER_UPDATE")
STUB.groupSize = 3
STUB.Fire("GROUP_ROSTER_UPDATE")
STUB.Advance(6)
assert(raidSent("lgq") == asked + 2, "joining a group inside asks it")

-- the leader's answer: tonight's records newer than what the asker holds, the rules only to someone with nothing
leader = "Tester"
assert(ns.LootRaid.SetRules({ boss = 10 }))
STUB.Advance(1)
ns.LootRaid.Start()
local raidId = ns.char.lootRaid.id
assert(ns.Loot.Post("Ana", 2, "boss", "Garr", { raid = raidId }))
STUB.Advance(5)
local function whispersTo(name)
	local n, kinds = 0, {}
	for _, s in ipairs(STUB.sent) do
		if s.chatType == "WHISPER" and s.target == name then
			n = n + 1
			local k = s.msg:match("^%d\31([%w_]+)\31")
			kinds[k] = (kinds[k] or 0) + 1
		end
	end
	return n, kinds
end
-- Ana holds what I hold: nothing newer, nothing goes
local newest = 0
for _, t in ipairs(S.Types("board")) do if S.Spec(t).group then for _, r in pairs(S.Store(t)) do newest = math.max(newest, r.v) end end end
local n0 = whispersTo("Ana")
STUB.Receive("LVLM2", C.Encode("lgq", { t = newest + 120, r = newest + 120 }), "RAID", "Ana-Testrealm")   -- and the rules (r)
STUB.Advance(5)
assert(whispersTo("Ana") == n0, "an asker holding everything gets nothing")
-- Luis is not in my group: no answer
STUB.Receive("LVLM2", C.Encode("lgq", { t = 0 }), "RAID", "Luis-Testrealm")
STUB.Advance(5)
assert(whispersTo("Luis") == 0, "nobody outside my group is answered")
-- Ana (a minute later) holding nothing (no t, no r): tonight's entries and the rules
STUB.Advance(60)
STUB.Receive("LVLM2", C.Encode("lgq", { t = 0 }), "RAID", "Ana-Testrealm")
STUB.Advance(10)
local n1, kinds = whispersTo("Ana")
assert(n1 > n0 and (kinds.lk or 0) >= 1 and (kinds.lru or 0) == 1, "a late joiner gets tonight's entries and the rules")
-- a member who is not the leader does not answer
leader = "Mario"
STUB.Advance(60)
local n2 = whispersTo("Ana")
STUB.Receive("LVLM2", C.Encode("lgq", { t = 0 }), "RAID", "Ana-Testrealm")
STUB.Advance(10)
assert(whispersTo("Ana") == n2, "only the group's leader answers")
