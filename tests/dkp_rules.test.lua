-- DKP variants (spec 2026-12-07-levelmates-dkp-variantes-design, decision 1 and Registros): the settings live in
-- lrd (never in lru, which older clients would refuse whole), defaults, officers only, clamped, unknown values kept;
-- the live session's mode (dkpfix at a fixed price) and what it carries in ls.b; a fixed price from the EPGP table
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local DR, LR, S, R, C = ns.DkpRules, ns.LootRaid, ns.Sync, ns.Roster, ns.Comm
R.InvalidateGuildRoster()
local r = DR.Rules()
assert(r.pricing == "bid" and r.winner == "balance" and r.osPct == 50 and r.zeroSum == false and r.zeroWho == "others" and r.decay == 0, "defaults")
assert(DR.SetRules({ pricing = "fixed", winner = "roll", osPct = 30, zeroSum = true, zeroWho = "askers", decay = 10 }), "saved")
r = DR.Rules()
assert(r.pricing == "fixed" and r.winner == "roll" and r.osPct == 30 and r.zeroSum and r.zeroWho == "askers" and r.decay == 10, "read back")
assert(DR.SetRules({ pricing = "auction", winner = "council", zeroWho = "nobody", osPct = 300, decay = -5 }), "odd values")
r = DR.Rules()
assert(r.pricing == "fixed" and r.winner == "roll" and r.zeroWho == "askers" and r.osPct == 100 and r.decay == 0, "unknown values kept, numbers clamped")
assert(DR.SetRules({ zeroSum = false }) and not DR.Rules().zeroSum and DR.SetRules({ zeroSum = 1 }) and DR.Rules().zeroSum, "zero-sum on and off")
local d = S.Get("lrd", "rules").d
assert(d.pr == "fixed" and d.fw == "roll" and d.os == 100 and d.zs == 1 and d.zw == "askers" and d.dc == 0, "the record's fields")
assert(S.Get("lru", "rules") == nil, "lru untouched")
-- the session's mode and what ls.b carries
assert(LR.SetRules({ mode = "dkp" }) and DR.SessionMode() == "dkpfix", "DKP at a fixed price: dkpfix")
DR.SetRules({ osPct = 30 })
assert(DR.PackSession() == 1030, "roll and 30%: " .. DR.PackSession())
local w, os = DR.UnpackSession(1030)
assert(w == "roll" and os == 30, "unpacked")
w, os = DR.UnpackSession(2100); assert(w == "master" and os == 100, "master, 100%")
w, os = DR.UnpackSession(0); assert(w == "balance" and os == 0, "balance, 0%")
w, os = DR.UnpackSession(nil); assert(w == "balance" and os == 50, "nothing: the defaults")
DR.SetRules({ pricing = "bid" })
assert(DR.SessionMode() == "dkp" and DR.SessionMode("council") == "council" and DR.SessionMode("epgp") == "epgp", "a bid stays dkp; other modes as they are")
DR.SetRules({ pricing = "fixed" })
assert(LR.SetRules({ mode = "epgp" }) and DR.SessionMode() == "epgp", "EPGP is never dkpfix")
-- a fixed price: the EPGP table's, the DKP percent for off-spec (apart from EPGP's)
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
STUB.items[9106] = "|cffa335ee|Hitem:9106::::::::60:::::::|h[Sin datos]|h|r"
assert(ns.Epgp.SetRules({ osPct = 80 }))
assert(DR.CostFor(9101, "main") == 56 and DR.CostFor(9101, "os") == 17 and DR.CostFor(9101, "os", 50) == 28, "56, 30% is 17, 50% is 28: " .. tostring(DR.CostFor(9101, "os")))
assert(DR.CostFor(9106, "main") == nil and DR.CostFor(nil, "main") == nil, "no price: nil")
assert(ns.Epgp.SetPrice(9106, 40) and DR.CostFor(9106, "main") == 40, "a special price counts")
-- a member cannot; a stranger's record is refused, an officer's taken
STUB.guildRoles.Tester = 4; STUB.iAmOfficer = false; R.InvalidateGuildRoster()
assert(not DR.SetRules({ decay = 5 }) and DR.Rules().decay == 0, "a member cannot")
local soon = GetServerTime() + 100
STUB.Receive("LVLM2", C.Encode("lrd", STUB.Rec{ id = "rules", pr = "bid", fw = "master", os = 10, zs = 0, zw = "all", dc = 50, v = soon }), "GUILD", "Mario-Testrealm")
assert(DR.Rules().decay == 0 and DR.Rules().winner == "roll", "Mario is no officer")
STUB.Receive("LVLM2", C.Encode("lrd", STUB.Rec{ id = "rules", pr = "bid", fw = "master", os = 10, zs = 0, zw = "all", dc = 20, v = soon + 1 }), "GUILD", "Ana-Testrealm")
r = DR.Rules()
assert(r.pricing == "bid" and r.winner == "master" and r.osPct == 10 and not r.zeroSum and r.zeroWho == "all" and r.decay == 20, "Ana's is taken")
print("ok")
