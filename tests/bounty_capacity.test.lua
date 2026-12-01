-- How many claims and decisions are kept: one hunter has at most 60 live claims (refused when claiming, with a
-- message, and dropped on receive), so one member cannot fill the store; the guild keeps up to 1000 claims and 5000
-- decisions; a catch-up still hands over a bounded number (spec 2026-12-01-levelmates-war-list-design, Datos)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local BT, War, C, S, L = ns.Bounty, ns.War, ns.Comm, ns.Sync, ns.L
local hunters = {}
for i = 1, 14 do hunters[i] = "Cazador" .. string.char(96 + i); STUB.guildMembers[hunters[i]] = true end
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function send(kind, f, by) STUB.Receive("LVLM2", C.Encode(kind, f), "GUILD", by .. "-Testrealm") end
local function claim(hunter, n)
	local id = "b0000001." .. ns.NameKey(hunter) .. "." .. string.format("%x", n)
	send("wc", STUB.Rec{ id = id, b = "b0000001", n = "Otro Feo", z = "Durotar", at = time() - n, v = GetServerTime() }, hunter)   -- not ahead of the clock however many
	return id
end
local function live(hunter) local n = 0; for _, r in ipairs(S.List("wc")) do if r.o == hunter then n = n + 1 end end; return n end
War.AddKiller("Otro Feo")
send("wb", STUB.Rec{ id = "b0000001", t = "p", n = "Otro Feo", dk = 1, rp = "each", cap = 20, e = GetServerTime() + 7 * 86400 }, "Luis")

assert(BT.HUNTER_CLAIMS == 60 and (S.Spec("wc").max or math.huge) >= 1000 and (S.Spec("wa").max or math.huge) >= 5000, "the limits")
assert(S.Spec("wc").relayMax and S.Spec("wc").relayMax <= 300 and S.Spec("wa").relayMax and S.Spec("wa").relayMax <= 500, "a catch-up stays bounded")
-- one member floods claims: the 61st is dropped; another hunter still counts
for n = 1, 61 do claim("Mario", n) end
assert(live("Mario") == 60, "60 live claims per hunter: " .. live("Mario"))
assert(S.Get("wc", claim("Ana", 1)), "another hunter's claim still counts")
local again = "b0000001." .. ns.NameKey("Mario") .. ".1"
send("wc", STUB.Rec{ id = again, b = "b0000001", n = "Otro Feo", z = "Orgrimmar", at = time() - 1, v = GetServerTime() + 1 }, "Mario")
assert(S.Get("wc", again).d.z == "Orgrimmar", "a newer copy of one of his 60 is not a 61st")
-- the guild keeps more than the old 300: 14 hunters with 60 each
for _, h in ipairs(hunters) do for n = 1, 60 do claim(h, n) end end
assert(#S.List("wc") == 60 + 1 + 14 * 60, "every hunter's 60: " .. #S.List("wc"))

-- my 61st live claim: refused here, with a message
for n = 1, 60 do S.Put("wc", "b0000001." .. ns.NameKey("Tester") .. "." .. string.format("%x", n), { b = "b0000001", n = "Otro Feo", z = "Mulgore", at = time() - 3 * 86400 }) end
local kill = BT.Killed({ n = "Otro Feo", b = "b0000001" })
assert(kill, "a kill")
STUB.printed = {}
local id, why = BT.Claim(kill)
assert(id == false and why == "full" and not kill.claimed, "refused: " .. tostring(why))
local said = false
for _, l in ipairs(STUB.printed) do if l:find(string.format(L.BTY_CLAIMS_FULL, BT.HUNTER_CLAIMS), 1, true) then said = true end end
assert(said, "said why")
-- one withdrawn: room for it
assert(BT.Unclaim("b0000001." .. ns.NameKey("Tester") .. ".1"))
assert(BT.Claim(kill), "a withdrawn claim makes room")
