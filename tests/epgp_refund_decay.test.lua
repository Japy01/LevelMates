-- An EPGP refund after a decay (spec 2026-12-06, decisions 6 and 7): a refund carries at, the original entry's time
-- (its v), and the replay puts it right there, after the original and before any later decay, so later decays
-- apply to the net (0) and the refund never takes back more than is left; ties are deterministic: a refund goes
-- right after its original even among entries of the same second; an older refund without at sits at its own time
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local EP, C, R, S = ns.Epgp, ns.Comm, ns.Roster, ns.Sync
R.InvalidateGuildRoster()
local function near(a, b) return math.abs(a - b) < 1e-9 end

-- Mario: +100 EP and +40 EP last week, +50 GP; this week's 10% decay
STUB.serverSkew = -7 * 86400
local big = EP.Post("Mario", 100, 0, "ep", "Lucifron")
STUB.Advance(1)
EP.Post("Mario", 40, 0, "ep", "Magmadar")
local gp = EP.Post("Mario", 0, 50, "gp", "Casco")
STUB.serverSkew = 0
assert(EP.ApplyDecay(), "this week's decay")
local ep, g = EP.Of("Mario")
assert(near(ep, 126) and near(g, 45), "140 and 50 less 10%: " .. ep .. "/" .. g)
-- the +100 was a mistake: the refund sits at the +100's time, so the decay applies to 40 only
local rid = EP.Refund(big, "error")
assert(rid and S.Get("le", rid).d.at == S.Get("le", big).v and S.Get("le", rid).d.f == big, "the refund carries the original's time")
ep = EP.Of("Mario")
assert(near(ep, 36), "40 less 10%, not 126 - 100: " .. ep)
-- the GP too: the refund of the +50 GP leaves 0, not 45 - 50 floored
EP.Refund(gp, "error")
assert(near(select(2, EP.Of("Mario")), 0), "GP back to 0")
-- a later entry still counts whole
STUB.Advance(2)
EP.Post("Mario", 10, 0, "ep", "puntual")
assert(near(select(1, EP.Of("Mario")), 46), "36 + 10: " .. select(1, EP.Of("Mario")))
-- the ledger keeps the refund next to its original, with what was left after it
local led, at = EP.Ledger("Mario"), {}
for i, e in ipairs(led) do at[e.id] = i end
assert(at[rid] == at[big] - 1 and near(led[at[rid]].ep, 0), "the refund right after the +100, EP 0 after it")

-- the case of the question: +100 EP, a decay the next week, the refund: EP 0 (not -10 floored), a later entry whole
local luis = EP.Post("Luis", 100, 0, "ep", "Onyxia")   -- this week, after its decay
STUB.serverSkew = 7 * 86400
assert(EP.ApplyDecay(), "next week's decay")
assert(near(select(1, EP.Of("Luis")), 90), "100 less 10%")
assert(EP.Refund(luis, "error") and near(select(1, EP.Of("Luis")), 0), "refunded: 0")
STUB.Advance(1)
EP.Post("Luis", 25, 0, "ep", "Ragnaros")
assert(near(select(1, EP.Of("Luis")), 25), "a later entry counts whole: " .. select(1, EP.Of("Luis")))

-- ties: three entries of the same second (by id: a refund "ea1", an adj "em1", its original "ez1"); by id alone the
-- refund would come first and be floored away; it goes right after its original, and every client says 0
local t = GetServerTime() + 100
local function recv(f) STUB.Receive("LVLM2", C.Encode("le", STUB.Rec(f)), "GUILD", "Ana-Testrealm") end
recv({ id = "ez1", w = "Sara", k = "ep", ep = 100, r = "a", v = t, e = t + 86400 })
recv({ id = "em1", w = "Sara", k = "adj", ep = -100, r = "b", v = t, e = t + 86400 })
recv({ id = "ea1", w = "Sara", k = "refund", ep = -100, r = "c", f = "ez1", at = t, v = t + 50, e = t + 86400 })
assert(near(select(1, EP.Of("Sara")), 0), "the refund after its original: " .. select(1, EP.Of("Sara")))
-- an older refund without at stays at its own time: after a decay it takes back the whole amount (floored)
local t2 = GetServerTime() + 200
recv({ id = "eo1", w = "Pedro", k = "ep", ep = 100, r = "a", v = t2, e = t2 + 86400 })
recv({ id = "eo2", w = "Pedro", k = "refund", ep = -100, r = "b", f = "eo1", v = t2 + 10, e = t2 + 86400 })
assert(near(select(1, EP.Of("Pedro")), 0), "a plain refund still works")
print("ok")
