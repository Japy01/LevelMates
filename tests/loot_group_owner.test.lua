-- The group channel carries only the sender's own records (review I4): a real group copy is always its writer's (the
-- wire leaves o out), so a record or tombstone over RAID/PARTY naming another owner is dropped, whoever sends it. A
-- guildmate in my raid who is not an officer cannot pass an officer's points off over the raid channel (nor make a
-- notice show); the same relay by a catch-up whisper is still the record layer's ordinary relay.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 4, Mario = 2, Ana = 4 }
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local C, S = ns.Comm, ns.Sync
ns.Roster.InvalidateGuildRoster()
IsInGroup = function() return true end; IsInRaid = function() return true end
STUB.groupSize = 3
for i, n in ipairs({ "Tester", "Mario", "Ana" }) do STUB.units["raid" .. i] = { name = n } end
STUB.inInstance = true
STUB.Advance(1)
local printed = #STUB.printed
-- Ana (no officer) sends "Mario's" entry for herself over the raid channel: dropped
STUB.Receive("LVLM2", C.Encode("lk", STUB.Rec({ id = "kfake1", o = "Mario", w = "Tester", p = 500, k = "adj", r = "regalo" })), "RAID", "Ana-Testrealm")
assert(ns.Loot.Balance("Tester") == 0, "another owner's record over the raid channel is dropped")
STUB.Advance(2)
for i = printed + 1, #STUB.printed do assert(not STUB.printed[i]:find("+500", 1, true), "and no notice shows") end
-- nor a tombstone of someone else's record
STUB.Receive("LVLM2", C.Encode("lk", STUB.Rec({ id = "kreal1", w = "Tester", p = 10, k = "boss", r = "Lucifron" })), "RAID", "Mario-Testrealm")
assert(ns.Loot.Balance("Tester") == 10, "Mario's own copy is taken")
STUB.Receive("LVLM2", C.Encode("x", STUB.Rec({ t = "lk", id = "kreal1", o = "Mario" })), "RAID", "Ana-Testrealm")
assert(ns.Loot.Balance("Tester") == 10, "a tombstone in another owner's name over the raid channel is dropped")
-- the ordinary relay (a catch-up whisper) still works
STUB.Receive("LVLM2", C.Encode("lk", STUB.Rec({ id = "kreal2", o = "Mario", w = "Tester", p = 5, k = "att", r = "Asistencia" })), "WHISPER", "Ana-Testrealm")
assert(ns.Loot.Balance("Tester") == 15, "relayed by a whisper, as any catch-up")
print("ok")
