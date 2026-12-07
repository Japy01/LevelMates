-- The DKP decay's balance at the reset counts the earlier weeks' decay entries even when they were written after this
-- reset (spec 2026-12-07, decision 4): last week's decay applied (or completed) late belongs to last week, so this
-- week's cut starts from the balance after it, not before it. Those entries are known by their operation id (the ldd
-- mark of an earlier week, and the person); any other entry written after the reset still does not count
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Mario = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local DR, LT, LR, EP, R = ns.DkpRules, ns.Loot, ns.LootRaid, ns.Epgp, ns.Roster
R.InvalidateGuildRoster()
local function bal(name) return (LT.Balance(name)) end
assert(LR.SetRules({ mode = "dkp" }) and DR.SetRules({ decay = 10 }))
-- two weeks ago: Mario 100, Luis 50
STUB.serverSkew = -14 * 86400
LT.Post("Mario", 100, "adj", "inicio"); LT.Post("Luis", 50, "adj", "inicio")
STUB.serverSkew = 0
local week = EP.WeekStart()
local last = week - 604800
-- this week, after the reset: last week's decay is applied only now (late), and Mario earns 40
local id, n = DR.ApplyDecay(last)
assert(id == "d" .. last and n == 2 and bal("Mario") == 90 and bal("Luis") == 45, "last week's decay, late: " .. bal("Mario") .. "/" .. bal("Luis"))
LT.Post("Mario", 40, "boss", "Lucifron")
-- this week's: from 90 and 45 (after last week's decay), not from 100 and 50; Mario's 40 after the reset is not cut
local pending = DR.DecayPending(week)
assert(#pending == 2 and pending[1].name == "Luis" and pending[1].cut == 4 and pending[2].name == "Mario" and pending[2].cut == 9,
	"cut from the balances after last week's decay: " .. (pending[1] and pending[1].cut or "-") .. "/" .. (pending[2] and pending[2].cut or "-"))
id, n = DR.ApplyDecay()
assert(id == "d" .. week and n == 2 and bal("Mario") == 121 and bal("Luis") == 41, "applied: " .. bal("Mario") .. "/" .. bal("Luis"))
print("ok")
