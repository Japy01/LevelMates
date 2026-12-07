-- The Suicide Kings list as a book of moves (spec 2026-12-08-levelmates-sk-info-design, SK 1 and 2): the settings
-- (one list or two, the winner drops to the bottom of all or only past those present, newcomers at the bottom or at a
-- seeded random place, automatic entry) with their defaults; every client replays add, del, move, win and reset in
-- the same order (the move's time, then its id), whatever order they arrived in; with two lists a win moves its own
-- list only; a cancelled win is skipped, so the winner is back where the replay puts them; a reset that travels in
-- several records waits for all of them; nobody but officers writes
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Bea = 4, Ciro = 4, Dani = 4, Eva = 4, Fede = 4, Gil = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local K, S, C, R = ns.SuicideKings, ns.Sync, ns.Comm, ns.Roster
R.InvalidateGuildRoster()
local function list(which) return table.concat(K.List(which), ",") end

-- the settings, by default: off, one list, the winner to the bottom of all, newcomers at the bottom, automatic entry
local r = K.Rules()
assert(not r.on and r.lists == "one" and r.drop == "all" and r.newcomers == "bottom" and r.auto == true, "the defaults")
assert(K.SetRules({ lists = "two", drop = "present", newcomers = "random", auto = false }), "officers set them")
r = K.Rules()
assert(r.lists == "two" and r.drop == "present" and r.newcomers == "random" and r.auto == false, "saved")
assert(K.SetRules({ lists = "three", drop = "nobody" }) and K.Rules().lists == "two" and K.Rules().drop == "present", "an unknown value keeps what was there")
assert(K.SetRules({ lists = "one", drop = "all", newcomers = "bottom", auto = true }))

-- adds at the bottom, in order; a second add of someone on the list changes nothing
for _, n in ipairs({ "Bea", "Ciro", "Dani", "Eva" }) do assert(K.Add(n), "add " .. n); STUB.Advance(1) end
assert(list() == "Bea,Ciro,Dani,Eva", "in the order they came: " .. list())
assert(not K.Add("Ciro"), "already on the list")
assert(K.Position("Dani") == 3 and K.Position("Nadie") == nil, "positions")
-- a move to a place; up and down
assert(K.Move("Eva", "main", 1)); STUB.Advance(1)
assert(list() == "Eva,Bea,Ciro,Dani", "Eva first: " .. list())
assert(K.Down("Eva")); STUB.Advance(1)
assert(K.Up("Dani")); STUB.Advance(1)
assert(list() == "Bea,Eva,Dani,Ciro", "down and up: " .. list())
assert(not K.Up("Bea") and not K.Down("Ciro"), "the top cannot go up, the bottom cannot go down")
-- a win, all of the list: to the bottom
assert(K.Won("Eva", 9001, "aw1", "main")); STUB.Advance(1)
assert(list() == "Bea,Dani,Ciro,Eva", "Eva to the bottom: " .. list())
assert(K.LastWin("Eva").i == 9001, "the last item she won")
-- out: del
assert(K.Remove("Dani")); STUB.Advance(1)
assert(list() == "Bea,Ciro,Eva" and K.Position("Dani") == nil, "Dani out: " .. list())

-- only past those present: the absent keep their place
assert(K.Add("Dani") and K.Add("Fede")); STUB.Advance(1)
assert(list() == "Bea,Ciro,Eva,Dani,Fede", "back at the bottom: " .. list())
assert(K.SetRules({ drop = "present" }))
IsInGroup = function() return true end; IsInRaid = function() return true end
STUB.groupSize = 4
STUB.units.raid1 = { name = "Tester" }; STUB.units.raid2 = { name = "Bea" }; STUB.units.raid3 = { name = "Eva" }; STUB.units.raid4 = { name = "Fede" }
assert(K.Won("Bea", 9002, "aw2", "main")); STUB.Advance(1)
-- present: Bea (1), Eva (3), Fede (5); Bea goes to Fede's slot, Eva and Fede move up into the slots of the present
assert(list() == "Eva,Ciro,Fede,Dani,Bea", "Ciro and Dani keep their places: " .. list())
local win = S.Get("lsk", K.WinId("aw2"))
assert(win and win.d.k == "win" and win.d.s and win.d.s:find("Fede", 1, true) and win.d.l == "main", "the win carries who was present")

-- a cancelled win: skipped in the replay, so Bea is back where she was
assert(K.Unwon("Bea", 9002, "aw2")); STUB.Advance(1)
assert(list() == "Bea,Ciro,Eva,Dani,Fede", "Bea back: " .. list())
assert(S.Get("lsk", K.WinId("aw2")).d.x == 1, "the same win, withdrawn")
-- a copy without the withdrawal never undoes it
local same = S.Get("lsk", K.WinId("aw2"))
STUB.Receive("LVLM2", C.Encode("lsk", STUB.Rec{ id = K.WinId("aw2"), k = "win", n = "Bea", l = "main", a = "aw2", i = 9002, at = same.d.at }), "GUILD", "Ana-Testrealm")
assert(S.Get("lsk", K.WinId("aw2")).d.x == 1 and list() == "Bea,Ciro,Eva,Dani,Fede", "withdrawn stays withdrawn")

-- another officer's moves, arriving in another order than they were made: the replay goes by their time
local t0 = GetServerTime()
STUB.Receive("LVLM2", C.Encode("lsk", STUB.Rec{ id = "sAna2", k = "move", n = "Fede", l = "main", p = 1, at = t0 + 20 }), "GUILD", "Ana-Testrealm")
STUB.Receive("LVLM2", C.Encode("lsk", STUB.Rec{ id = "sAna1", k = "move", n = "Dani", l = "main", p = 1, at = t0 + 10 }), "GUILD", "Ana-Testrealm")
assert(list() == "Fede,Dani,Bea,Ciro,Eva", "Dani first, then Fede over her: " .. list())
-- a member cannot write the list
STUB.Receive("LVLM2", C.Encode("lsk", STUB.Rec{ id = "sBea1", k = "move", n = "Bea", l = "main", p = 1, at = t0 + 30 }), "GUILD", "Bea-Testrealm")
assert(list() == "Fede,Dani,Bea,Ciro,Eva", "a member's move is refused")
STUB.Advance(40)

-- two lists: a win in the off-spec list moves only that one; the off-spec list starts from the adds
assert(K.SetRules({ lists = "two", drop = "all" }))
assert(list("os") == "Bea,Ciro,Eva,Dani,Fede", "the off-spec list: the adds in order, no moves: " .. list("os"))
assert(K.Won("Ciro", 9003, "aw3", "os")); STUB.Advance(1)
assert(list("os") == "Bea,Eva,Dani,Fede,Ciro" and list("main") == "Fede,Dani,Bea,Ciro,Eva", "only the off-spec list moved: " .. list("os") .. " / " .. list("main"))
assert(K.ListFor("os") == "os" and K.ListFor("main") == "main" and K.ListFor(nil) == "main", "the answer's list")
-- one list again: the off-spec answer goes by the main list
assert(K.SetRules({ lists = "one" }))
assert(K.ListFor("os") == "main" and list("os") == list("main"), "one list: off-spec reads the main one")

-- newcomers at a seeded random place: the same place on every replay, from the name, the list and the add's id
assert(K.SetRules({ newcomers = "random" }))
local id = K.Add("Gil"); STUB.Advance(1)
assert(id and S.Get("lsk", id).d.r == 1, "the add says random")
local want = K.Slot("Gil", "main", id, 5)
assert(K.Position("Gil") == want and want >= 1 and want <= 6, "Gil at the seeded place " .. want .. ": " .. list())
K.Invalidate()
assert(K.Position("Gil") == want, "the same place replayed again")
-- the rule later does not move him: the add carries it
assert(K.SetRules({ newcomers = "bottom" }) and K.Position("Gil") == want, "an earlier add keeps its random place")

-- a reset in alphabetical order, in several records; a random reset, seeded; the order as it is, kept
assert(K.SetRules({ lists = "one" }))
assert(K.Reset("alpha"), "reset alphabetically"); STUB.Advance(1)
assert(list() == "Bea,Ciro,Dani,Eva,Fede,Gil", "alphabetical: " .. list())
assert(K.Reset("random")); STUB.Advance(1)
local shuffled = list()
assert(shuffled ~= "" and #K.List() == 6, "random: everyone, in a seeded order: " .. shuffled)
K.Invalidate()
assert(list() == shuffled, "the same order replayed")
assert(K.Reset("current")); STUB.Advance(1)
assert(list() == shuffled, "as it is")
-- a long list travels in several records; an incomplete reset waits
local names = {}
for i = 1, 60 do names[i] = string.format("Raider%02d", i) end
local g = "rAna9"
local parts = K.Parts(names)
assert(#parts > 1, "60 names: more than one record")
local t1 = GetServerTime() + 5
for q = 1, #parts - 1 do
	S.Receive("lsk", STUB.Rec{ id = K.PartId(g, q), k = "reset", l = "main", g = g, q = q, m = #parts, s = parts[q], at = t1 }, "Ana")   -- too long for one message: a blob, reassembled
end
assert(list() == shuffled, "a reset with a record missing changes nothing yet")
S.Receive("lsk", STUB.Rec{ id = K.PartId(g, #parts), k = "reset", l = "main", g = g, q = #parts, m = #parts, s = parts[#parts], at = t1 }, "Ana")
assert(#K.List() == 60 and K.List()[1] == "Raider01" and K.List()[60] == "Raider60", "the whole order once every record is here: " .. #K.List())
print("ok")
