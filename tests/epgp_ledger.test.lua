-- The EPGP book (spec 2026-12-06, decisions 1, 3, 6, 7): entries written by officers only, EP and GP summed per
-- person and never below zero, PR = EP / (GP + base GP), standings by PR with those under the minimum EP last and
-- ties to more EP, a person's entries with what was left after each, refunds once, one entry per operation;
-- the DKP book is untouched
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local EP, LT, C, R, S = ns.Epgp, ns.Loot, ns.Comm, ns.Roster, ns.Sync
R.InvalidateGuildRoster()
local function near(a, b) return math.abs(a - b) < 1e-9 end
local function names(st) local t = {}; for _, s in ipairs(st) do t[#t + 1] = s.name end; return table.concat(t, ",") end

assert(EP.Post("Mario", 100, 0, "ep", "Lucifron") and EP.Post("Luis", 50, 0, "ep", "Lucifron"), "EP")
assert(EP.Post("Mario", 0, 28, "gp", "Casco", { item = 9102, response = "main" }), "GP")
local ep, gp, pr = EP.Of("Mario")
assert(ep == 100 and gp == 28 and near(pr, 100 / 128), "Mario: EP 100, GP 28, PR 100/128")
ep, gp, pr = EP.Of("Luis")
assert(ep == 50 and gp == 0 and near(pr, 0.5), "Luis: PR 50/100")
assert(select(3, EP.Of("Nadie")) == 0, "nobody: 0")
assert(LT.Balance("Mario") == 0, "the DKP book is untouched")
-- bad entries
assert(not EP.Post("Mario", 0, 0, "adj", "nada") and not EP.Post("Mario", 5, 0, "weird", "x") and not EP.Post("Mario", 5, 0, "ep", "")
	and not EP.Post("Mario", 1.5, 0, "ep", "x") and not EP.Post("", 5, 0, "ep", "x"), "refused")
-- never below zero
assert(EP.Post("Luis", -80, 0, "adj", "error") and select(1, EP.Of("Luis")) == 0, "floored at 0")
-- standings by PR; the minimum EP puts those under it last; ties go to more EP
EP.Post("Ana", 300, 400, "adj", "inicio")   -- PR 300/500 = 0.6
EP.Post("Pedro", 90, 0, "ep", "x")          -- PR 0.9
assert(names(EP.Standings()) == "Pedro,Mario,Ana,Luis", "by PR: " .. names(EP.Standings()))
assert(EP.SetRules({ minEP = 95 }) and names(EP.Standings()) == "Mario,Ana,Pedro,Luis", "Pedro under 95 EP goes behind: " .. names(EP.Standings()))
EP.SetRules({ minEP = 0 })
EP.Post("Sara", 45, 0, "ep", "x"); EP.Post("Tomas", 90, 100, "adj", "x")   -- both PR 0.45
local st = EP.Standings()
local si, ti
for i, s in ipairs(st) do if s.name == "Sara" then si = i elseif s.name == "Tomas" then ti = i end end
assert(ti and si and ti < si, "a PR tie: more EP first")
-- a person's entries, newest first, with what was left after each
local led = EP.Ledger("Mario")
assert(#led == 2 and led[1].k == "gp" and led[1].p == 28 and led[1].i == 9102 and led[1].s == "main" and led[1].ep == 100 and led[1].gp == 28 and led[2].k == "ep" and led[2].gp == 0, "Mario's entries")
-- a refund: the opposite entry, once; a refund is not refunded
local gid = EP.Post("Mario", 0, 10, "gp", "Anillo")
assert(select(2, EP.Of("Mario")) == 38, "charged 10")
local rid = EP.Refund(gid, "no era suyo")
assert(rid and select(2, EP.Of("Mario")) == 28 and S.Get("le", rid).d.f == gid and S.Get("le", rid).d.k == "refund", "refunded")
assert(not EP.Refund(gid, "otra vez") and not EP.Refund(rid, "x"), "not twice, not a refund")
assert(rid == EP.OperationId("refund:" .. gid, "Mario"), "the refund id is the same for every officer")
assert(EP.IsEntry(gid) and not EP.IsEntry("nope") and not EP.IsEntry(nil), "IsEntry")
-- one entry per operation and person: the same call twice writes once; a different figure conflicts
local a1 = EP.Post("Sara", 10, 0, "ep", "Jefe", { operation = "r1:boss:1", raid = "r1" })
local a2 = EP.Post("Sara", 10, 0, "ep", "Jefe", { operation = "r1:boss:1", raid = "r1" })
assert(a1 and a1 == a2 and select(1, EP.Of("Sara")) == 55, "once per operation")
local ok, why = EP.Post("Sara", 99, 0, "ep", "Jefe", { operation = "r1:boss:1", raid = "r1" })
assert(not ok and why == "conflict", "a different figure for the same operation")
-- the wire: an officer's entry counts, a member's does not; a decay without its percent is refused
STUB.Receive("LVLM2", C.Encode("le", STUB.Rec{ id = "eAna1", w = "Luis", k = "ep", ep = 7, r = "bonus" }), "GUILD", "Ana-Testrealm")
STUB.Receive("LVLM2", C.Encode("le", STUB.Rec{ id = "eMar1", w = "Luis", k = "ep", ep = 70, r = "hack" }), "GUILD", "Mario-Testrealm")
STUB.Receive("LVLM2", C.Encode("le", STUB.Rec{ id = "eAna2", k = "decay", r = "sin porcentaje" }), "GUILD", "Ana-Testrealm")
assert(select(1, EP.Of("Luis")) == 7 and not S.Get("le", "eAna2"), "Ana's counted, Mario's and the bad decay not: " .. select(1, EP.Of("Luis")))
-- members cannot write
STUB.guildRoles.Tester = 4; STUB.iAmOfficer = false; R.InvalidateGuildRoster()
assert(not EP.Post("Mario", 5, 0, "adj", "x") and not EP.Refund(gid, "x"), "a member cannot")
print("ok")
