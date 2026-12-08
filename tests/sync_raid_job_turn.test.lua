-- An inside catch-up is not held back by an older guild catch-up (review I3): the guild one's whispers wait in my queue
-- for the exit, so its slice is always full; the inside one counts only what can go inside. The next catch-up is
-- chosen among those that can go now, so the inside one fills its own slice at once instead of one record a second.
STUB.Fire("ADDON_LOADED", "LevelMates")
STUB.Fire("PLAYER_ENTERING_WORLD", true, false)
local _, ns = ...
local C, S = ns.Comm, ns.Sync
STUB.guildRoles = { Tester = 2, Mario = 4, Ana = 4 }; STUB.memberInfo = { Ana = { presence = 1 }, Mario = { presence = 1 } }
ns.Roster.InvalidateGuildRoster()
STUB.iAmOfficer = true
STUB.Advance(2)
for i = 1, 60 do assert(ns.Loot.Post("Pj" .. i, 1, "adj", "x")) end
STUB.Advance(30)   -- my own copies went to the guild
-- Mario asks me for the ledger (a guild catch-up starts), and I go into an instance before it is done
STUB.Receive("LVLM2", C.Encode("hw", { t = "lk" }), "WHISPER", "Mario-Testrealm")
STUB.Advance(0.2)
STUB.inInstance = true
IsInGroup = function() return true end; IsInRaid = function() return true end
STUB.groupSize = 2; STUB.units.raid1 = { name = "Tester" }; STUB.units.raid2 = { name = "Ana" }
STUB.Fire("ZONE_CHANGED_NEW_AREA")
STUB.Advance(2)
assert(C.Backlog() >= S.SLICE and C.Backlog(true) == 0, "the guild catch-up's whispers wait for the exit: " .. C.Backlog())
-- Ana asks inside: her catch-up fills its own slice at once
local before = 0
for _, s in ipairs(STUB.sent) do if s.chatType == "WHISPER" and s.target == "Ana" then before = before + 1 end end
S.GroupCatchup("Ana", function() return true end)
local sent = 0
for _, s in ipairs(STUB.sent) do if s.chatType == "WHISPER" and s.target == "Ana" then sent = sent + 1 end end
local moved = C.Backlog(true) + sent - before
assert(moved >= 15, "the inside catch-up went ahead, not one record at a time: " .. moved)
print("ok")
