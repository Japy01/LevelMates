-- SR+'s bonus (spec 2026-12-07-levelmates-srplus-design, decision 3): worked out from the history, never stored; only
-- past periods (this week, or the open round, does not count yet) of the rules' kind, younger than an award's life,
-- after the person last got the item (a live award; a cancelled one does not count) and, when rolling spends it,
-- after their last roll with it. keep counts every time; switch stops at a time they reserved another item instead;
-- lose stops at any time they were there without it; with both, more than `grace` times away in a row stop it. Bonus
-- per time × times, up to the cap
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Mario = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SP, LT, LR, EP, S, C, R = ns.SrPlus, ns.Loot, ns.LootRaid, ns.Epgp, ns.Sync, ns.Comm, ns.Roster
R.InvalidateGuildRoster()
assert(LR.SetRules({ mode = "roll" }))
local W = EP.WeekStart()
local function wk(k) return "w" .. (W - k * 604800) end
local function put(name, item, pd) assert(S.Put("lrh", SP.HistoryId(name, item, pd), { n = name, i = item, pd = pd })) end
-- Cris and the sword (9101), newest first: one week ago he reserved it; two weeks ago he was away (Ana raided); three
-- weeks ago he was there and reserved nothing; four weeks ago the sword; five weeks ago the axe (9103) instead; six
-- weeks ago the sword; this week the sword (not yet); 27 weeks ago the sword (older than an award's life)
for _, k in ipairs({ 1, 4, 6, 0, 27 }) do put("Cris", 9101, wk(k)) end
put("Cris", 0, wk(3)); put("Cris", 9103, wk(5)); put("Ana", 9102, wk(2))
-- Luis and the axe: one and six weeks ago, away the four weeks between; Nora only this week
put("Luis", 9103, wk(1)); put("Luis", 9103, wk(6)); put("Nora", 9104, wk(0))
assert(SP.Bonus("Cris", 9101) == 0, "SR+ off: no bonus")
assert(SP.SetRules({ on = true, bonus = 10, cap = 50, per = "week" }) and SP.Rules().miss == "switch" and SP.Rules().grace == 3)
assert(SP.Bonus("Cris", 9101) == 20, "switch: one and four weeks ago; away and there-with-nothing do not stop it, the axe does: " .. SP.Bonus("Cris", 9101))
assert(SP.Bonus("Luis", 9103) == 10, "switch: four times away in a row, more than 3: " .. SP.Bonus("Luis", 9103))
assert(SP.SetRules({ grace = 4 }) and SP.Bonus("Luis", 9103) == 20, "4 absences allowed: both times")
assert(SP.SetRules({ grace = 0 }) and SP.Bonus("Cris", 9101) == 10 and SP.Bonus("Luis", 9103) == 10, "no absence allowed: last week only")
assert(SP.SetRules({ grace = 3, miss = "lose" }) and SP.Bonus("Cris", 9101) == 10, "lose: three weeks ago he was there without it")
assert(SP.SetRules({ miss = "keep" }) and SP.Bonus("Cris", 9101) == 30, "keep: one, four and six weeks ago; this week and 27 weeks ago aside")
assert(SP.Bonus("Nora", 9104) == 0 and SP.Bonus("Cris", 9102) == 0, "this week does not count yet; never reserved: 0")
-- the cap: 3 × 20 = 60
assert(SP.SetRules({ bonus = 20 }) and SP.Bonus("Cris", 9101) == 50, "up to the cap")
assert(SP.SetRules({ cap = 0 }) and SP.Bonus("Cris", 9101) == 60, "cap 0: no cap")
assert(SP.SetRules({ bonus = 10 }))
-- an award three weeks ago: only the weeks after it; cancelled, it does not count
assert(S.Put("la", "atest1", { i = 9101, to = "Cris", s = "aw", pf = "manual", c = 0, at = W - 3 * 604800 + 3600 }))
assert(SP.Bonus("Cris", 9101) == 10, "after the award: last week only: " .. SP.Bonus("Cris", 9101))
assert(SP.Bonus("Luis", 9103) == 20, "someone else's award: nothing changes")
assert(LT.Cancel("atest1", "error") and SP.Bonus("Cris", 9101) == 30, "cancelled: as before")
-- spending: a roll with the bonus two weeks ago (lsu); it counts only while rolling spends it
local use = SP.UseId("Cris", 9101, "s1a2b")
assert(use:match("^u%x+$") and #use == 17 and use == SP.UseId("Cris", "9101", "s1a2b"), "deterministic: " .. use)
assert(S.Put("lsu", use, { n = "Cris", i = 9101, s = "s1a2b", at = W - 2 * 604800 + 3600 }))
assert(SP.Bonus("Cris", 9101) == 30, "not spent: as before")
assert(SP.SetRules({ spend = true }) and SP.Bonus("Cris", 9101) == 10, "spent two weeks ago: last week only")
assert(SP.Spend("Cris", 9101, "s9") and SP.Bonus("Cris", 9101) == 0 and SP.Spend("Cris", 9101, "s9"), "spent now: nothing; once")
assert(SP.SetRules({ spend = false }) and SP.Bonus("Cris", 9101) == 30)
-- a use from a member is refused; an officer's taken
STUB.Receive("LVLM2", C.Encode("lsu", STUB.Rec{ id = SP.UseId("Luis", 9103, "s77"), n = "Luis", i = 9103, s = "s77", at = W }), "GUILD", "Mario-Testrealm")
assert(S.Get("lsu", SP.UseId("Luis", 9103, "s77")) == nil, "Mario is no officer")
-- rounds: only round entries count; the open round does not count yet
put("Cris", 9101, "r" .. (W - 3 * 604800)); put("Cris", 9101, "r" .. (W - 2 * 604800))
assert(SP.SetRules({ per = "round" }) and LT.OpenReserves())
local open = SP.Period()
assert(open == "r" .. S.Get("lro", "round").v)
put("Cris", 9101, open)
assert(SP.Bonus("Cris", 9101) == 20, "keep: two past rounds, the open one aside, no weeks: " .. SP.Bonus("Cris", 9101))
assert(SP.SetRules({ miss = "switch" }) and SP.Bonus("Cris", 9101) == 20, "switch: two in a row")
put("Cris", 9105, "r" .. (W - 604800))
assert(SP.Bonus("Cris", 9101) == 0, "switch: the last round he reserved something else")
assert(SP.SetRules({ miss = "keep" }))
assert(LT.CloseReserves() and SP.Bonus("Cris", 9101) == 30, "closed: that round is past and counts")
print("ok")
