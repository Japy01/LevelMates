-- Officers decide claims: accepted gold is owed until marked paid (the addon moves no gold); a "once" bounty ends when paid; the daily cap; rejected;
-- the hunter hears it once and the wall says the head (spec 2026-12-01-levelmates-war-list-design, decisions 7 and 9)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local BT, War, C, S, L = ns.Bounty, ns.War, ns.Comm, ns.Sync, ns.L
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function send(kind, f, by) STUB.Receive("LVLM2", C.Encode(kind, f), "GUILD", by .. "-Testrealm") end
local function claim(bounty, hunter, enemy, at)
	local id = bounty .. "." .. ns.NameKey(hunter) .. "." .. string.format("%x", math.floor(at / 60) % 16777216)
	send("wc", STUB.Rec{ id = id, b = bounty, n = enemy, z = "Durotar", at = at }, hunter)
	return id
end
War.AddKiller("Malo Feo"); War.AddKiller("Otro Feo")
STUB.iAmOfficer = true
local once = BT.Post({ t = "p", n = "Malo Feo", go = 500 })
local each = BT.Post({ t = "p", n = "Otro Feo", go = 10, rp = "each", cap = 1 })
STUB.iAmOfficer = false
local c1 = claim(once, "Mario", "Malo Feo", time())
assert(BT.Accept(c1) == false, "a member cannot accept")
STUB.iAmOfficer = true

-- accepted: 500 gold owed, the "once" bounty ends
assert(BT.Accept(c1) == true, "accepted")
local d = BT.Decision(c1)
assert(d.s == "ok" and d.k == "Mario" and d.n == "Malo Feo" and d.go == 500 and not d.dk and d.pd == 0 and not d.lk, "the decision keeps what is owed")
assert(not BT.Get(once), "a once bounty ends when paid")
assert(select(2, BT.Accept(c1)) == "done" and #BT.Owed() == 1, "accepted again: nothing twice")
S.Put("wa", c1, { s = "no", k = "Mario", n = "Malo Feo", at = time() })   -- another officer rejected meanwhile (the last word wins)...
STUB.Advance(1)
assert(BT.Accept(c1) == false and #BT.Owed() == 0, "...and accepting again cannot pay twice: the bounty is over")
S.Put("wa", c1, d)
-- gold owed until an officer marks it paid
local owed = BT.Owed()
assert(#owed == 1 and owed[1].k == "Mario" and owed[1].go == 500 and owed[1].by == "Tester", "gold owed to Mario")
assert(BT.MarkPaid(c1) and BT.Decision(c1).pd == 1 and #BT.Owed() == 0, "marked paid")
assert(BT.MarkPaid(c1) == false, "once")
-- each head, one a day: the second the same day is refused, a rejected one is fine
local c2 = claim(each, "Ana", "Otro Feo", time())
STUB.Advance(120)
local c3 = claim(each, "Ana", "Otro Feo", time())
assert(BT.Accept(c2) and BT.Get(each), "each head: the bounty stays")
assert(select(2, BT.Accept(c3)) == "cap" and not BT.Decision(c3), "a second head the same day: over the cap")
assert(BT.Reject(c3) and BT.Decision(c3).s == "no", "rejected")
assert(select(2, BT.Reject(c2)) == "done" and BT.Decision(c2).s == "ok", "an accepted claim is not rejected")
assert(#BT.Owed() == 1 and BT.Owed()[1].k == "Ana" and BT.Owed()[1].go == 10, "one head owed to Ana")
-- a claim of a bounty that is gone can only be rejected
local c4 = claim(once, "Luis", "Malo Feo", time())
assert(select(2, BT.Accept(c4)) == "gone", "the bounty is over")

-- the hunters: accepted heads this week and in all
send("wa", STUB.Rec{ id = each .. "." .. ns.NameKey("Ana") .. ".1", s = "ok", k = "Ana", n = "Otro Feo", dk = 10, at = BT.WeekStart() - 3600 }, "Luis")
local h = BT.Hunters()
assert(#h == 2 and h[1].name == "Ana" and h[1].total == 2 and h[1].week == 1 and h[2].name == "Mario" and h[2].total == 1 and h[2].week == 1, "Ana 1 this week, 2 in all; Mario 1")
local t = date("*t", BT.WeekStart())
assert(t.wday == 2 and t.hour == 0 and t.min == 0, "the week starts on Monday")

-- my own claim decided: said once, and an accepted head goes on the wall
STUB.iAmOfficer = false
local mine = each .. "." .. ns.NameKey("Tester") .. ".2"
S.Put("wc", mine, { b = each, n = "Otro Feo", z = "Mulgore", at = time() })
local function said()
	local n = 0
	for _, l in ipairs(STUB.printed) do if l:find(string.format(L.BTY_YOURS_OK, "Otro Feo", string.format(L.BTY_DKP, 10)), 1, true) then n = n + 1 end end
	return n
end
send("wa", STUB.Rec{ id = mine, s = "ok", k = "Tester", n = "Otro Feo", dk = 10, at = time() }, "Luis")
send("wa", STUB.Rec{ id = mine, s = "ok", k = "Tester", n = "Otro Feo", dk = 10, at = time() }, "Luis")   -- again (another officer, a catch-up)
assert(said() == 1, "said once: " .. said())
local wall = ns.Feed.List()[1]
assert(wall.k == "bhd" and wall.who == "Tester" and wall.b == "Otro Feo", "the wall: my head")

-- an older client's bounty still says its DKP: accepted, the officer is told to note them by hand, only the gold is owed
STUB.iAmOfficer = true
local owedBefore = #BT.Owed()
War.AddKiller("Viejo Feo")
send("wb", STUB.Rec{ id = "0ld00001", t = "p", n = "Viejo Feo", go = 5, dk = 25, rp = "once" }, "Luis")
assert(BT.Get("0ld00001") and BT.RewardText(BT.Get("0ld00001")):find(string.format(L.BTY_DKP, 25), 1, true), "its DKP shows")
local c0 = claim("0ld00001", "Mario", "Viejo Feo", time())
STUB.printed = {}
assert(BT.Accept(c0) == true and BT.Decision(c0).dk == 25 and not BT.Decision(c0).lk and #BT.Owed() == owedBefore + 1, "accepted, no entry anywhere")
local told = false
for _, l in ipairs(STUB.printed) do if l:find(string.format(L.BTY_DKP_BY_HAND, 25, "Mario"), 1, true) then told = true end end
assert(told, "told to note the DKP by hand")
STUB.iAmOfficer = false
