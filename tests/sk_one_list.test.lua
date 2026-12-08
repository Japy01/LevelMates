-- Someone on only one of two SK lists (review of block 4, item 3): a reset of one list can leave a name on the other
-- alone. A move for a name not on that list changes nothing (never sneaks them in); a win by someone on no list puts
-- them at the bottom of both lists first; adding (by hand or automatically) is refused only when the name is on both
-- lists, and the add fills whichever list lacks them. And (item 5): only wins, reset records and automatic entries may
-- be written again by another officer; an ordinary move stays its writer's.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Bea = 4, Ciro = 4, Dani = 4 }; STUB.iAmOfficer = true
STUB.guildMembers = { Tester = true, Ana = true, Bea = true, Ciro = true, Dani = true }
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local K, LR, S, C, R = ns.SuicideKings, ns.LootRaid, ns.Sync, ns.Comm, ns.Roster
R.InvalidateGuildRoster()
local function list(which) return table.concat(K.List(which), ",") end
assert(LR.SetRules({ mode = "sk" }) and K.SetRules({ lists = "two", auto = false }))
for _, n in ipairs({ "Bea", "Ciro", "Dani" }) do assert(K.Add(n)); STUB.Advance(1) end
-- Ana resets each list without one of them: Ciro is on the off-spec list only, Dani on the main one only
local t = GetServerTime()
S.Receive("lsk", STUB.Rec{ id = K.PartId("rAnaM", 1), k = "reset", l = "main", g = "rAnaM", q = 1, m = 1, s = "Bea,Dani", at = t }, "Ana")
S.Receive("lsk", STUB.Rec{ id = K.PartId("rAnaO", 1), k = "reset", l = "os", g = "rAnaO", q = 1, m = 1, s = "Bea,Ciro", at = t }, "Ana")
STUB.Advance(1)
assert(list("main") == "Bea,Dani" and list("os") == "Bea,Ciro", "one list each: " .. list("main") .. " / " .. list("os"))

-- a move for a name not on that list: nothing
STUB.Receive("LVLM2", C.Encode("lsk", STUB.Rec{ id = "sAna1", k = "move", n = "Ciro", l = "main", p = 1, at = GetServerTime() }), "GUILD", "Ana-Testrealm")
STUB.Advance(1)
assert(list("main") == "Bea,Dani", "Ciro did not sneak into the main list: " .. list("main"))
assert(not K.Move("Ciro", "main", 1), "nor by my own hand")

-- adding: refused only on both lists; the add fills the list that lacks them
assert(not K.Add("Bea"), "Bea is on both")
assert(K.Add("Dani")); STUB.Advance(1)
assert(list("os") == "Bea,Ciro,Dani" and list("main") == "Bea,Dani", "Dani into the off-spec list only: " .. list("os"))
-- automatically too
IsInGroup = function() return true end; IsInRaid = function() return true end
STUB.groupSize = 2; STUB.units.raid1 = { name = "Tester" }; STUB.units.raid2 = { name = "Ciro" }
assert(K.SetRules({ auto = true }))
assert(K.AutoAdd() == 2, "Ciro (main missing) and Tester (on none)")
STUB.Advance(1)
assert(K.Position("Ciro", "main") and K.Position("Ciro", "os") and K.Position("Tester", "main") and K.Position("Tester", "os"), "Ciro and Tester on both now: " .. list("main"))
assert(K.AutoAdd() == 0, "once")

-- a win by someone on no list: both lists, then the win
assert(K.Won("Zed", 9001, "aZed", "os")); STUB.Advance(1)
assert(K.List("main")[#K.List("main")] == "Zed" and K.List("os")[#K.List("os")] == "Zed", "Zed at the bottom of both: " .. list("main") .. " / " .. list("os"))

-- an ordinary move is its writer's: another officer's copy under its id is refused
local id = K.Move("Bea", "main", 2); STUB.Advance(1)
assert(id, "my move")
local mine = S.Get("lsk", id)
STUB.Receive("LVLM2", C.Encode("lsk", STUB.Rec{ id = id, k = "move", n = "Bea", l = "main", p = 4, at = mine.d.at }), "GUILD", "Ana-Testrealm")
assert(S.Get("lsk", id).v == mine.v and S.Get("lsk", id).d.p == 2, "my move stays mine")
-- a reset record is shared: the same record from another officer replaces mine
local g = K.Reset("current"); STUB.Advance(1)
local part = S.Get("lsk", K.PartId(g, 1))
STUB.Receive("LVLM2", C.Encode("lsk", STUB.Rec{ id = K.PartId(g, 1), k = "reset", l = "main", g = g, q = 1, m = 1, s = part.d.s, at = part.d.at }), "GUILD", "Ana-Testrealm")
assert(S.Get("lsk", K.PartId(g, 1)).v > part.v, "the same reset record, any officer's copy")
print("ok")
