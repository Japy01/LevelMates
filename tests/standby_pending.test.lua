-- Automatic points waiting to be written (a raid leader who is not an officer delegates them; spec 2026-12-08, block 5
-- review) are given up after 7 days by the server's clock, every kind alike (dka, dke, dkb), with a notice to the leader
-- naming what was lost; until then they keep waiting. An entry saved before this rule gets its clock when first seen.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 4, Ben = 2, Mario = 4, Ana = 4 }; STUB.iAmOfficer = false
STUB.guildMembers = { Tester = true, Ben = true, Mario = true, Ana = true }
STUB.memberInfo = { Ana = { presence = 1 } }
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SB, LR, R, L = ns.Standby, ns.LootRaid, ns.Roster, ns.L
R.InvalidateGuildRoster()
-- a raid I lead, no officer anywhere online to take the request
STUB.groupSize = 2
IsInGroup = function() return true end; IsInRaid = function() return true end
UnitIsGroupLeader = function(unit) return unit == "player" end
STUB.units.raid1 = { name = "Tester" }; STUB.units.raid2 = { name = "Mario" }
STUB.serverSkew = 0
-- the officers' rules reached me (written by Ben)
local C = ns.Comm
STUB.Receive("LVLM2", C.Encode("lru", STUB.Rec{ id = "rules", bp = 10, ap = 5, md = "dkp" }), "GUILD", "Ben-Testrealm")
assert(LR.Rules().boss == 10, "the rules: " .. LR.Rules().boss)
assert(SB.Add("Ana"))
STUB.inInstance = true; STUB.instanceName = "Molten Core"
STUB.Fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)
STUB.inInstance = false
local p = ns.char.lootAutomaticAwards
local rid = ns.char.lootRaid.id
assert(p[rid .. ":boss:1"] and p[rid .. ":boss:1:bench"], "both wait")
assert(p[rid .. ":boss:1"].at == GetServerTime(), "stamped by the server's clock")
-- an entry saved before the rule: no clock yet
p["old:boss:1"] = { guild = ns.GuildKey(), raid = "old", boss = 1, names = { "Mario" }, points = 10, kind = "boss", reason = "Viejo" }
ns.Fire("LM_ANNOUNCED")
assert(p["old:boss:1"].at == GetServerTime(), "an old entry gets its clock now")
-- six days on: still waiting
STUB.serverSkew = 6 * 86400
ns.Fire("LM_ANNOUNCED")
assert(p[rid .. ":boss:1"] and p[rid .. ":boss:1:bench"], "six days: still waiting")
-- past seven days: given up, each said once
STUB.printed = {}
STUB.serverSkew = 7 * 86400 + 1
ns.Fire("LM_ANNOUNCED")
assert(next(p) == nil, "all given up")
local said = {}
for _, line in ipairs(STUB.printed) do said[#said + 1] = line end
local text = table.concat(said, "\n")
assert(text:find(string.format(L.LOOT_AWARD_EXPIRED, "Lucifron"), 1, true), "the present ones: " .. text)
assert(text:find(string.format(L.LOOT_AWARD_EXPIRED, string.format(L.BENCH_REASON, "Lucifron")), 1, true), "the bench")
assert(text:find(string.format(L.LOOT_AWARD_EXPIRED, "Viejo"), 1, true), "the old one")
print("ok")
