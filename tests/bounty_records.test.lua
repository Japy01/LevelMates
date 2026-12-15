-- Bounties (wb): only the guild master and officers post them, on a guild killer or a guild at war, with gold,
-- once or each head (a daily cap), an explicit expiry (none = a year); one per target; the wall says it; members
-- cannot post, relay or remove one, and claims (wc) and decisions (wa) keep to their owners (spec
-- 2026-12-01-levelmates-war-list-design, decision 6 and Datos)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local BT, War, C, S, L = ns.Bounty, ns.War, ns.Comm, ns.Sync, ns.L
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function send(kind, f, channel, by) STUB.Receive("LVLM2", C.Encode(kind, f), channel or "GUILD", by .. "-Testrealm") end
War.AddKiller("Malo Feo", { c = "ROGUE", g = "Los Rojos" })

-- a member cannot post
assert(BT.Post({ t = "p", n = "Malo Feo", go = 500 }) == false and not BT.CanPost(), "a member: no")
STUB.iAmOfficer = true
assert(select(2, BT.Post({ t = "p", n = "Nadie Conocido", go = 500 })) == "listed", "a player off the killers list: no")
assert(select(2, BT.Post({ t = "g", n = "Los Azules", go = 500 })) == "listed", "a guild not at war: no")
assert(select(2, BT.Post({ t = "p", n = "Malo Feo" })) == "amount", "nothing to pay: no")
assert(select(2, BT.Post({ t = "p", n = "Malo Feo", go = "mucho" })) == "amount", "not a number: no")
assert(select(2, BT.Post({ t = "p", n = "Malo Feo", go = 100001 })) == "amount", "over the cap: no")
assert(select(2, BT.Post({ t = "p", n = "Malo Feo", dk = 20 })) == "amount", "DKP only (the loot book is gone, 0.13): nothing to pay")
-- a killer, 500 gold, each head 2 a day, a week
local id = BT.Post({ t = "p", n = "malo feo", go = "500", dk = 20, rp = "each", cap = 2, ex = 7 * 86400, nt = "campea el cruce" })
assert(type(id) == "string" and #id == 8, "posted: an 8-character id")
local b = BT.Get(id)
assert(b.n == "Malo Feo" and b.go == 500 and b.dk == 0 and b.rp == "each" and b.cap == 2 and b.nt == "campea el cruce" and b.by == "Tester", "the list's spelling, the amounts and terms")
assert(b.e == GetServerTime() + 7 * 86400 and not BT.NoDate(b) and BT.UntilText(b) == string.format(L.BTY_UNTIL, date("%d/%m", b.e)), "an explicit expiry")
assert(BT.RewardText(b) == string.format(L.BTY_GOLD, 500) and BT.TermsText(b) == string.format(L.BTY_EACH, 2), "its texts")
assert(select(2, BT.Post({ t = "p", n = "Malo Feo", go = 1 })) == "taken", "one bounty per target")
assert(BT.For("Malo") and BT.For("Malo").id == id, "found by the first name too")
local wall = ns.Feed.List()[1]
assert(wall and wall.k == "bty" and wall.b == "Malo Feo" and wall.who == "Tester", "the wall says it")
-- a guild at war: no date (a year), once
STUB.Advance(1)
War.Declare("Los Rojos")
local gid = BT.Post({ t = "g", n = "los rojos", go = 50, ex = 0 })
local g = BT.Get(gid)
assert(g.t == "g" and g.n == "Los Rojos" and g.rp == "once" and g.go == 50 and BT.NoDate(g) and BT.UntilText(g) == L.BTY_NO_DATE, "a guild, once, no date")
assert(BT.For("Otro Rojo", "Los Rojos").id == gid and BT.For("Malo Feo", "Los Rojos").id == id, "a member of the guild; a player's own bounty first")
assert(#BT.List() == 2 and BT.List()[1].id == gid, "newest first")
-- withdrawn
assert(BT.Withdraw(gid) and not BT.Get(gid) and #BT.List() == 1, "an officer withdraws")
STUB.iAmOfficer = false
assert(BT.Withdraw(id) == false and BT.Get(id), "a member cannot")

-- received: an officer's bounty counts; a member's is refused, live or "relayed"; a member's tombstone in an
-- officer's name does not end it
send("wb", STUB.Rec{ id = "aaaa1111", t = "p", n = "Malo Feo", go = 10, rp = "once" }, "GUILD", "Mario")
assert(not BT.Get("aaaa1111"), "a member's bounty: refused")
send("wb", STUB.Rec{ id = "aaaa2222", t = "p", n = "Malo Feo", go = 10, rp = "once", o = "Luis" }, "WHISPER", "Mario")
assert(not BT.Get("aaaa2222"), "a member cannot relay an officer's bounty")
send("wb", STUB.Rec{ id = "aaaa3333", t = "p", n = "Malo Feo", rp = "once" }, "GUILD", "Luis")
assert(not BT.Get("aaaa3333"), "an officer's bounty paying nothing: refused")
send("wb", STUB.Rec{ id = "bbbb1111", t = "g", n = "Los Rojos", dk = 5, rp = "once" }, "GUILD", "Luis")
assert(BT.Get("bbbb1111") and BT.Get("bbbb1111").by == "Luis", "an officer's bounty")
send("x", { t = "wb", id = "bbbb1111", o = "Luis", v = GetServerTime() + 500, e = GetServerTime() + 86400 }, "GUILD", "Mario")
assert(BT.Get("bbbb1111"), "a member cannot withdraw it in the officer's name")
local spec = S.Spec("wb")
assert(spec.canAnswer and not spec.canAnswer("Ana") and S.Spec("wa").canAnswer and S.Spec("wa").relayFrom, "officers answer the catch-up of bounties and decisions")

-- claims: only the hunter the id names; decisions: officers only, and the hunter the id names
local cid = "bbbb1111." .. ns.NameKey("Mario") .. ".1c0a3f"
send("wc", STUB.Rec{ id = cid, b = "bbbb1111", n = "Otro Rojo", z = "Durotar", at = time() }, "GUILD", "Ana")
assert(not S.Get("wc", cid), "Ana cannot claim in Mario's name")
send("wc", STUB.Rec{ id = cid, b = "bbbb1111", n = "Otro Rojo", z = "Durotar", at = time(), o = "Mario" }, "WHISPER", "Ana")
assert(not S.Get("wc", cid), "nor relay Mario's claim")
send("wc", STUB.Rec{ id = cid, b = "cccc1111", n = "Otro Rojo", z = "Durotar", at = time() }, "GUILD", "Mario")
assert(not S.Get("wc", cid), "the id names its bounty")
send("wc", STUB.Rec{ id = cid, b = "bbbb1111", n = "Otro Rojo", z = "Durotar", at = time() }, "GUILD", "Mario")
assert(S.Get("wc", cid) and S.Get("wc", cid).o == "Mario", "Mario's own claim")
send("wa", STUB.Rec{ id = cid, s = "ok", k = "Mario", n = "Otro Rojo", at = time() }, "GUILD", "Ana")
assert(not S.Get("wa", cid), "a member cannot decide")
send("wa", STUB.Rec{ id = cid, s = "ok", k = "Ana", n = "Otro Rojo", at = time() }, "GUILD", "Luis")
assert(not S.Get("wa", cid), "a decision names the hunter of its claim")
send("wa", STUB.Rec{ id = cid, s = "no", k = "Mario", n = "Otro Rojo", at = time() }, "GUILD", "Luis")
assert(S.Get("wa", cid) and S.Get("wa", cid).d.s == "no", "an officer decides")
