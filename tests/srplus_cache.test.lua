-- SR+'s bonus is kept (as Epgp.lua keeps its standings): asked again, the history is not read again; a change of a
-- loot record (an entry, an award, a win), of the guild, or a minute passing works it out again, and a view that
-- refreshes on the change already sees the new number
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Cris = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SP, LT, LR, EP, S, C, R = ns.SrPlus, ns.Loot, ns.LootRaid, ns.Epgp, ns.Sync, ns.Comm, ns.Roster
R.InvalidateGuildRoster()
assert(LR.SetRules({ mode = "roll" }) and SP.SetRules({ on = true, bonus = 10, cap = 50, per = "week" }))
local W = EP.WeekStart()
local function put(name, item, k) local pd = "w" .. (W - k * 604800); assert(S.Put("lrh", SP.HistoryId(name, item, pd), { n = name, i = item, pd = pd })) end
put("Cris", 9101, 1)
-- count the reads of the history
local reads, list = 0, S.List
S.List = function(t, ...) if t == "lrh" then reads = reads + 1 end; return list(t, ...) end
assert(SP.Bonus("Cris", 9101) == 10 and SP.Bonus("Cris", 9101) == 10 and SP.Bonus("Cris", 9102) == 0 and SP.Bonus("Tester", 9101) == 0, "the bonuses")
assert(reads == 1, "the history read once: " .. reads)
-- a new entry: worked out again, and a listener of the change sees it
local seen
ns.On("LM_LOOT_CHANGED", function() seen = SP.Bonus("Cris", 9101) end)
put("Cris", 9101, 2)
assert(seen == 20 and SP.Bonus("Cris", 9101) == 20 and reads == 2, "after a new entry: " .. tostring(seen) .. " " .. reads)
-- an award: the reset
local a = LT.Award(9101, "Cris", { proof = "manual" })
assert(SP.Bonus("Cris", 9101) == 0, "reset by the award")
assert(LT.Cancel(a, "error") and SP.Bonus("Cris", 9101) == 20, "and back when cancelled")
-- a minute later it is read again (the weeks move with the clock)
local before = reads
SP.Bonus("Cris", 9101); assert(reads == before, "kept")
STUB.Advance(61)
SP.Bonus("Cris", 9101); assert(reads == before + 1, "a minute later: read again")
-- another guild: nothing of this one
local key = ns.GuildKey
ns.GuildKey = function() return "Other Guild" end
assert(SP.Bonus("Cris", 9101) == 0, "another guild's records")
ns.GuildKey = key
assert(SP.Bonus("Cris", 9101) == 20, "back")
S.List = list
print("ok")
