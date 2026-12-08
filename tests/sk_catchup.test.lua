-- A catch-up of the SK book (review of block 4, item 11): hundreds of moves arrive one by one; each only drops the
-- replayed lists (read again lazily, so a read always sees every move here), and the loot views hear one change for a
-- burst (LM_LOOT_CHANGED once within half a second) instead of one per record. A live move is heard at once.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local K, S, R = ns.SuicideKings, ns.Sync, ns.Roster
R.InvalidateGuildRoster()
local fires = 0
ns.On("LM_LOOT_CHANGED", function() fires = fires + 1 end)
local t = GetServerTime()
for i = 1, 50 do S.Receive("lsk", STUB.Rec{ id = string.format("sAnaCu%02d", i), k = "add", n = string.format("Raider%02d", i), at = t - 100 + i }, "Ana", true) end
assert(#K.List() == 50, "every move read at once: " .. #K.List())
assert(fires == 0, "no change heard yet: " .. fires)
STUB.Advance(0.6)
assert(fires == 1, "one change for the burst: " .. fires)
S.Receive("lsk", STUB.Rec{ id = "sAnaLive", k = "move", n = "Raider50", l = "main", p = 1, at = t }, "Ana")
assert(fires == 2 and K.List()[1] == "Raider50", "a live move at once")
print("ok")
