-- A personal notice when I receive points or items (0.12.1): on my own client, a points record for me (EP, GP, DKP,
-- the bench's, a refund, a decay), an item given to me or an SK win shows once (ns.Notice: chat, the screen when that
-- option is on, the tray) with a short sound; records in the same second make one line (a GP charge and its award, one
-- line); never for a catch-up of old records (only those written in the last ten minutes, or arriving live); a
-- personal option, on by default.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 4, Mario = 2, Ana = 4 }
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local C, R, L = ns.Comm, ns.Roster, ns.L
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Faja cristalizada]|h|r"
assert(ns.db.settings.lootNotices == true, "on by default")
local function notices()
	local out = {}
	for _, line in ipairs(STUB.printed) do if line:find(ns.TITLE, 1, true) then out[#out + 1] = line end end
	return out
end
local function newNotices(from) local all, out = notices(), {}; for i = from + 1, #all do out[#out + 1] = all[i] end; return out end
local function rec(f) return STUB.Rec(f) end
local function hear(kind, f, channel) STUB.Receive("LVLM2", C.Encode(kind, rec(f)), channel or "GUILD", "Mario-Testrealm") end

-- a DKP entry for me, live: one notice, a sound
local n, sounds = #notices(), #STUB.sounds
hear("lk", { w = "Tester", p = 10, k = "boss", r = "Lucifron" })
assert(#newNotices(n) == 0, "gathered for a second first")
STUB.Advance(1.5)
local got = newNotices(n)
assert(#got == 1 and got[1]:find("+10 DKP · Lucifron", 1, true), "the notice: " .. tostring(got[1]))
assert(#STUB.sounds == sounds + 1, "a short sound")
-- the same entry again (a newer copy): not twice
n = #notices()
STUB.Receive("LVLM2", C.Encode("lk", { id = "r1", w = "Tester", p = 10, k = "boss", r = "Lucifron", v = GetServerTime() + 50, e = GetServerTime() + 86400 }), "GUILD", "Mario-Testrealm")
STUB.Advance(1.5)
assert(#newNotices(n) == 0, "once per record")
-- someone else's points: nothing
hear("lk", { w = "Ana", p = 10, k = "boss", r = "Lucifron" })
STUB.Advance(1.5)
assert(#newNotices(n) == 0, "not mine")

-- a GP charge and its award in the same second: one line, the item named once; EP in it too
n = #notices()
hear("le", { w = "Tester", k = "gp", gp = 56, r = "Faja cristalizada", i = 9101 }, "RAID")   -- the raid channel inside (not from a group member: dropped)
hear("le", { w = "Tester", k = "gp", gp = 56, r = "Faja cristalizada", i = 9101 })
hear("la", { i = 9101, to = "Tester", s = "aw", c = 56 })
hear("le", { w = "Tester", k = "ep", ep = 10, r = "Suplente · Lucifron" })
STUB.Advance(1.5)
got = newNotices(n)
assert(#got == 1, "one line for the second: " .. #got)
assert(got[1]:find("+56 GP · " .. STUB.items[9101], 1, true) and got[1]:find("+10 EP · Suplente · Lucifron", 1, true), "both, the bench's mark kept: " .. got[1])
assert(not got[1]:find(string.format(L.PN_ITEM, ""), 1, true), "the award is not said again beside its charge")
-- an item given with no points (a roll): said, once its charge would have come (a few seconds)
STUB.Advance(3)
n = #notices()
hear("la", { i = 9101, to = "Tester", s = "aw", c = 0 })
STUB.Advance(1.5)
assert(#newNotices(n) == 0, "waits a moment for a charge")
STUB.Advance(2)
got = newNotices(n)
assert(#got == 1 and got[1]:find(string.format(L.PN_ITEM, STUB.items[9101]), 1, true), "the item: " .. tostring(got[1]))

-- a catch-up whisper of old records: nothing; of one written minutes ago: said
n = #notices()
STUB.Receive("LVLM2", C.Encode("lk", rec({ w = "Tester", p = 5, k = "att", r = "Viejo", v = GetServerTime() - 3600 })), "WHISPER", "Mario-Testrealm")
STUB.Advance(1.5)
assert(#newNotices(n) == 0, "an old record handed over at login: nothing")
STUB.Receive("LVLM2", C.Encode("lk", rec({ w = "Tester", p = 7, k = "att", r = "Reciente", v = GetServerTime() - 120 })), "WHISPER", "Mario-Testrealm")
STUB.Advance(1.5)
got = newNotices(n)
assert(#got == 1 and got[1]:find("+7 DKP · Reciente", 1, true), "a recent one, said: " .. tostring(got[1]))
-- a spend: the minus sign
n = #notices()
hear("lk", { w = "Tester", p = -30, k = "spend", r = "Faja cristalizada", i = 9101 })
STUB.Advance(1.5)
got = newNotices(n)
assert(#got == 1 and got[1]:find("-30 DKP · " .. STUB.items[9101], 1, true), "a spend: " .. tostring(got[1]))

-- EPGP's weekly decay, when I have EP
n = #notices()
hear("le", { k = "decay", x = 10, at = GetServerTime() - 10, r = "decay" })
STUB.Advance(1.5)
got = newNotices(n)
assert(#got == 1 and got[1]:find(string.format(L.PN_DECAY, 10), 1, true), "the decay: " .. tostring(got[1]))
-- an SK win
n = #notices()
hear("lsk", { id = ns.SuicideKings.WinId("aTester1"), k = "win", n = "Tester", l = "main", a = "aTester1", i = 9101, at = GetServerTime() })
STUB.Advance(1.5)
got = newNotices(n)
assert(#got == 1 and got[1]:find(string.format(L.PN_SK_WIN, STUB.items[9101]), 1, true), "the SK win: " .. tostring(got[1]))

-- the option off: nothing
ns.db.settings.lootNotices = false
n, sounds = #notices(), #STUB.sounds
hear("lk", { w = "Tester", p = 10, k = "boss", r = "Garr" })
STUB.Advance(1.5)
assert(#newNotices(n) == 0 and #STUB.sounds == sounds, "off: no notice, no sound")
local found
for _, s in ipairs(ns.Settings.AllSettings()) do if s.key == "lootNotices" then found = s end end
assert(found and found.default == true and found.name == L.OPT_LOOT_NOTICES, "its switch on the Options page")
print("ok")
