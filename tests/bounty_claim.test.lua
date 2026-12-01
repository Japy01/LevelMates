-- "Claim bounty": an enemy with a bounty dies while they are my target and I was in combat in the 10 s before (only
-- UnitIsDead("target") and UnitAffectingCombat("player")); remembered for 15 minutes; one claim per kill; once: no
-- second claim while one waits or after it was paid; each head: the daily cap (spec 2026-12-01-levelmates-war-list-design, decision 7)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local BT, War, C, S, L = ns.Bounty, ns.War, ns.Comm, ns.Sync, ns.L
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function send(kind, f, by) STUB.Receive("LVLM2", C.Encode(kind, f), "GUILD", by .. "-Testrealm") end
War.AddKiller("Malo Feo", { c = "ROGUE", g = "Los Rojos" })
War.AddKiller("Otro Feo")
send("wb", STUB.Rec{ id = "b0000001", t = "p", n = "Malo Feo", go = 500, rp = "once", e = GetServerTime() + 7 * 86400 }, "Luis")
send("wb", STUB.Rec{ id = "b0000002", t = "p", n = "Otro Feo", dk = 10, rp = "each", cap = 2, e = GetServerTime() + 7 * 86400 }, "Luis")
local offered = {}
ns.On("LM_BOUNTY_KILL", function(kill, b) offered[#offered + 1] = kill.n .. "|" .. b.id end)
local function target(name, surname, dead) STUB.units.target = { name = name, surname = surname, player = true, guild = "Los Rojos", dead = dead }; STUB.Fire("PLAYER_TARGET_CHANGED") end

-- a fight: I target Malo, fight, he dies a second later
target("Malo", "Feo")
STUB.inCombat = true; STUB.Advance(1)
STUB.units.target.dead = true; STUB.inCombat = false
STUB.Advance(1)
assert(#offered == 1 and offered[1] == "Malo Feo|b0000001", "offered: " .. table.concat(offered, ","))
local kill = BT.KillFor("b0000001")
assert(kill and kill.n == "Malo Feo" and kill.z == "Mulgore", "remembered for the tab")
-- not in combat in the 10 s before: no offer
target("Otro", "Feo")
STUB.Advance(12)   -- I left combat 13 s ago
STUB.units.target.dead = true; STUB.Advance(1)
assert(#offered == 1, "out of combat for more than 10 s: not mine")
-- dead already when I targeted them: no offer
STUB.inCombat = true
target("Otro", "Feo", true); STUB.Advance(2)
assert(#offered == 1, "a corpse I targeted: not my kill")
-- another target before the death: no offer
target("Otro", "Feo"); STUB.Advance(1)
STUB.units.target = { name = "Bicho", player = false }; STUB.Fire("PLAYER_TARGET_CHANGED")
STUB.units.target = { name = "Otro", surname = "Feo", player = true, dead = true }; STUB.Advance(1)
assert(#offered == 1, "the watch ends with another target")
-- no bounty: nobody watched
target("Nadie", "Sin")
STUB.units.target.dead = true; STUB.Advance(1)
assert(#offered == 1, "no bounty, no offer")
STUB.inCombat = false

-- the claim: one record, in my name, once
local id = BT.Claim(kill)
assert(id == "b0000001." .. ns.NameKey("Tester") .. "." .. string.format("%x", math.floor(kill.at / 60) % 16777216), "the claim's id: " .. tostring(id))
local rec = S.Get("wc", id)
assert(rec and rec.o == "Tester" and rec.d.n == "Malo Feo" and rec.d.z == "Mulgore" and rec.d.at == kill.at and rec.d.b == "b0000001", "the record")
assert(select(2, BT.Claim(kill)) == "done" and not BT.KillFor("b0000001"), "one claim per kill")
-- once: a second kill while my claim waits, or after it was paid, is no claim
assert(BT.Blocked(BT.Get("b0000001"), "Tester", time()) == "waiting", "my claim waits")
send("wa", STUB.Rec{ id = id, s = "ok", k = "Tester", n = "Malo Feo", go = 500, pd = 0, at = kill.at }, "Luis")
assert(BT.Blocked(BT.Get("b0000001"), "Ana", time()) == "paid", "paid: nobody claims it again")
assert(BT.Blocked(nil, "Tester", time()) == "gone", "an ended bounty")
-- my own claim withdrawn while it waits (each head)
local k2 = BT.Killed({ n = "Otro Feo", b = "b0000002" })
local c2 = BT.Claim(k2)
assert(c2 and BT.Unclaim(c2) and not S.Get("wc", c2), "withdrawn while it waits")
-- each head: two a day at most (claims not rejected in the 24 h before the kill)
local a = BT.Claim(BT.Killed({ n = "Otro Feo", b = "b0000002" }))
STUB.Advance(61)
local b2 = BT.Claim(BT.Killed({ n = "Otro Feo", b = "b0000002" }))
assert(a and b2 and a ~= b2, "two heads")
STUB.Advance(61)
assert(BT.Killed({ n = "Otro Feo", b = "b0000002" }) == nil and BT.Blocked(BT.Get("b0000002"), "Tester", time()) == "cap", "a third the same day: no")
send("wa", STUB.Rec{ id = a, s = "no", k = "Tester", n = "Otro Feo", at = time() }, "Luis")
assert(BT.Blocked(BT.Get("b0000002"), "Tester", time()) == nil, "a rejected one does not count")
STUB.Advance(86400)
assert(BT.Blocked(BT.Get("b0000002"), "Tester", time()) == nil, "a new day")
-- 15 minutes to claim
local late = BT.Killed({ n = "Otro Feo", b = "b0000002" })
STUB.Advance(901)
assert(not BT.KillFor("b0000002") and select(2, BT.Claim(late)) == "late", "after 15 minutes, too late")
