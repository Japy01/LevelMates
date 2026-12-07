-- SR+ by weeks with several rounds in a week (spec 2026-12-07-levelmates-srplus-design, decision 3): each entry
-- carries its round (rd, also in its id, so two rounds of a week write separate entries), and for each person only the
-- entries of the first round they were locked in that week count: one set of items per person per week
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Cris = 4, Ana = 4 }; STUB.iAmOfficer = true
STUB.guildMembers.Cris = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SP, LT, LS, LR, EP, S, C, R = ns.SrPlus, ns.Loot, ns.LootSession, ns.LootRaid, ns.Epgp, ns.Sync, ns.Comm, ns.Roster
R.InvalidateGuildRoster()
assert(LR.SetRules({ mode = "roll" }) and SP.SetRules({ on = true, bonus = 10, cap = 50, per = "week", miss = "switch" }))
local W = EP.WeekStart()
local function put(name, item, k, rd)
	local pd = "w" .. (W - k * 604800)
	assert(S.Put("lrh", SP.HistoryId(name, item, pd, rd), { n = name, i = item, pd = pd, rd = rd }))
end
-- last week two rounds: in the first (rd A) Cris reserved the sword (9101); in the second (rd B) the axe (9102), and
-- Ana, there only in the second, the axe; two weeks ago Cris reserved the axe (one round)
local A, B = W - 604800 + 3600, W - 604800 + 90000
put("Cris", 9101, 1, A); put("Cris", 9102, 1, B); put("Ana", 9102, 1, B)
put("Cris", 9102, 2, W - 2 * 604800 + 3600)
assert(SP.Bonus("Cris", 9101) == 10, "the sword: last week's first round counts: " .. SP.Bonus("Cris", 9101))
assert(SP.Bonus("Cris", 9102) == 0, "the axe: the second round does not count, and last week he reserved the sword instead (switch): " .. SP.Bonus("Cris", 9102))
assert(SP.Bonus("Ana", 9102) == 10, "Ana's first round that week was the second one")
assert(SP.SetRules({ miss = "keep" }) and SP.Bonus("Cris", 9102) == 10, "keep: only two weeks ago counts for the axe")
assert(SP.SetRules({ miss = "switch" }))
-- the ids: the same person, item and week in two rounds are two entries
assert(SP.HistoryId("Cris", 9101, "w100", A) ~= SP.HistoryId("Cris", 9101, "w100", B), "a week's round is in the id")
assert(SP.HistoryId("Cris", 9101, "r100", A) == SP.HistoryId("Cris", 9101, "r100", B), "not in a round's (the round is the period)")
-- the lock writes the round; another officer's copy with another round under that id is refused
STUB.groupSize = 2; IsInGroup = function() return true end; STUB.units.party1 = { name = "Cris" }
assert(LT.OpenReserves())
local round = S.Get("lro", "round").v
local pd = SP.Period()
assert(LT.Reserve(9101) and LS.Open({ { id = 9101 } }))
local id = SP.HistoryId("Tester", 9101, pd, round)
assert(S.Get("lrh", id) and S.Get("lrh", id).d.rd == round, "the entry carries its round")
STUB.guildRoles.Ana = 2; R.InvalidateGuildRoster()
STUB.Receive("LVLM2", C.Encode("lrh", STUB.Rec{ id = id, n = "Tester", i = 9101, pd = pd, rd = round + 5 }), "GUILD", "Ana-Testrealm")
assert(S.Get("lrh", id).d.rd == round, "another round under that id: refused")
local f = STUB.Rec{ id = id, n = "Tester", i = 9101, pd = pd, rd = round }
STUB.Receive("LVLM2", C.Encode("lrh", f), "GUILD", "Ana-Testrealm")
assert(S.Get("lrh", id).v == f.v, "the same entry: her newer copy is taken")
print("ok")
