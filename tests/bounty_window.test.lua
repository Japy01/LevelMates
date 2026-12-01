-- Each head with a daily cap: the cap counts the hunter's claims whose kill is within 24 h of the kill being judged,
-- before or after it, when claiming and when accepting; accepting today's kill first does not make an older one fail
-- (spec 2026-12-01-levelmates-war-list-design, decision 7; plan, Huecos 4)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local BT, War, C = ns.Bounty, ns.War, ns.Comm
STUB.guildMembers.Ben, STUB.guildMembers.Cris = true, true
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function send(kind, f, by) STUB.Receive("LVLM2", C.Encode(kind, f), "GUILD", by .. "-Testrealm") end
local function claim(bounty, hunter, enemy, at)
	local id = bounty .. "." .. ns.NameKey(hunter) .. "." .. string.format("%x", math.floor(at / 60) % 16777216)
	send("wc", STUB.Rec{ id = id, b = bounty, n = enemy, z = "Durotar", at = at, e = GetServerTime() + 20 * 86400 }, hunter)
	return id
end
War.AddKiller("Otro Feo")
STUB.iAmOfficer = true
local each = BT.Post({ t = "p", n = "Otro Feo", dk = 10, rp = "each", cap = 1, ex = 28 * 86400 })
local t0 = time()

-- accepting: today's kill first, then one from three days ago: both (a different day)
local old = claim(each, "Ana", "Otro Feo", t0 - 3 * 86400)
local new = claim(each, "Ana", "Otro Feo", t0)
assert(BT.Accept(new) == true, "today's kill")
assert(BT.Accept(old) == true, "a kill three days before is another day: " .. tostring(select(2, BT.Accept(old))))
-- two kills two hours apart, cap 1: the second over the cap, whichever is accepted first
local a = claim(each, "Ben", "Otro Feo", t0 - 2 * 3600)
local b = claim(each, "Ben", "Otro Feo", t0)
assert(BT.Accept(b) == true and select(2, BT.Accept(a)) == "cap", "two hours apart: over the cap")
local c1 = claim(each, "Cris", "Otro Feo", t0 - 2 * 3600)
local c2 = claim(each, "Cris", "Otro Feo", t0)
assert(BT.Accept(c1) == true and select(2, BT.Accept(c2)) == "cap", "the other order too")
STUB.iAmOfficer = false

-- claiming: a later kill claimed first counts for an earlier one the same day
send("wb", STUB.Rec{ id = "b0000003", t = "p", n = "Otro Feo", dk = 5, rp = "each", cap = 1, e = GetServerTime() + 7 * 86400 }, "Luis")
local first = BT.Killed({ n = "Otro Feo", b = "b0000003" })
STUB.Advance(120)
local second = BT.Killed({ n = "Otro Feo", b = "b0000003" })
assert(first and second, "two kills, nothing claimed yet")
assert(BT.Claim(second), "the later kill claimed")
assert(select(2, BT.Claim(first)) == "cap", "the earlier one, two minutes before: over the cap")
-- a claim three days after a kill does not count for it
assert(BT.Blocked(BT.Get("b0000003"), "Tester", time() - 3 * 86400) == nil, "three days before: another day")
assert(BT.Blocked(BT.Get("b0000003"), "Tester", time() - 3600) == "cap", "an hour before: the same day")
