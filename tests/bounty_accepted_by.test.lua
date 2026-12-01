-- Who accepted a claim survives "marked paid": the decision keeps ab (who accepted) and the bounty's kind t (and g, the
-- guild of a guild bounty), so the self-approved mark, the claims list, the gold owed and the Discord claim line say
-- the officer who accepted, not the one who handed the gold over, and a guild bounty that ended still says t=g and
-- the guild (spec 2026-12-01-levelmates-war-list-design, decisions 7-9; plan, Huecos 7)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local BT, BV, WP, War, C, S, L = ns.Bounty, ns.BountyView, ns.WantedPoster, ns.War, ns.Comm, ns.Sync, ns.L
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function send(kind, f, by) STUB.Receive("LVLM2", C.Encode(kind, f), "GUILD", by .. "-Testrealm") end
local function claimOf(id) for _, c in ipairs(BT.Claims()) do if c.id == id then return c end end end
War.AddKiller("Otro Feo")
send("wb", STUB.Rec{ id = "b0000009", t = "p", n = "Otro Feo", go = 300, rp = "each", cap = 3 }, "Luis")

-- my own accept keeps who accepted and the bounty's kind
STUB.iAmOfficer = true
local cid = "b0000009." .. ns.NameKey("Mario") .. ".1"
send("wc", STUB.Rec{ id = cid, b = "b0000009", n = "Otro Feo", z = "D", at = time() }, "Mario")
assert(BT.Accept(cid))
local d = BT.Decision(cid)
assert(d.ab == "Tester" and d.t == "p" and not d.g, "the decision says who accepted and the kind: " .. tostring(d.ab) .. " " .. tostring(d.t))

-- Luis accepts his own claim; I mark it paid: still self-approved, and accepted by Luis
local own = "b0000009." .. ns.NameKey("Luis") .. ".2"
send("wc", STUB.Rec{ id = own, b = "b0000009", n = "Otro Feo", z = "D", at = time() }, "Luis")
send("wa", STUB.Rec{ id = own, s = "ok", pd = 0, ab = "Luis", t = "p", k = "Luis", n = "Otro Feo", go = 300, at = time() }, "Luis")
assert(BV.State(claimOf(own)) == L.BTY_STATE_OWED .. L.BTY_SELF, "self-approved before")
assert(BT.MarkPaid(own) and select(2, BT.Decision(own)).o == "Tester" and BT.Decision(own).ab == "Luis", "marked paid: the payer owns it, ab stays")
local c = claimOf(own)
assert(c.by == "Luis" and BV.State(c) == L.BTY_STATE_OK .. L.BTY_SELF, "still self-approved after another officer marks it paid: " .. BV.State(c) .. " by " .. tostring(c.by))
local line = WP.DiscordLine("claim", BT.Get("b0000009"), BT.Decision(own), own, c.by)
assert(line:find(" by=Luis ", 1, true), "the claim line says who accepted: " .. line)
STUB.chats = {}; C_Discord = { IsEnabled = function() return true end }
assert(WP.AnnounceClaim(own, "discord") and STUB.chats[1].msg:find(" by=Luis ", 1, true), "announced: by= who accepted: " .. STUB.chats[1].msg)

-- I accept Luis's other claim; Luis (the hunter) marks it paid himself: not self-approved
local other = "b0000009." .. ns.NameKey("Luis") .. ".3"
send("wc", STUB.Rec{ id = other, b = "b0000009", n = "Otro Feo", z = "D", at = time() }, "Luis")
assert(BT.Accept(other))
local od = BT.Decision(other)
assert(#BT.Owed() == 2, "two owed")
for _, o in ipairs(BT.Owed()) do if o.id == other then assert(o.by == "Tester", "owed: accepted by me") end end
send("wa", STUB.Rec{ id = other, s = "ok", pd = 1, ab = od.ab, t = od.t, lk = od.lk, k = "Luis", n = "Otro Feo", go = 300, at = od.at }, "Luis")
c = claimOf(other)
assert(select(2, BT.Decision(other)).o == "Luis" and c.by == "Tester" and BV.State(c) == L.BTY_STATE_OK, "the hunter marked his own paid: no mark: " .. BV.State(c))

-- a guild bounty that ended with its claim, announced by another officer: t=g and the guild
War.Declare("Los Rojos")
send("wb", STUB.Rec{ id = "b000000a", t = "g", n = "Los Rojos", dk = 5, rp = "once" }, "Luis")
local gc = "b000000a." .. ns.NameKey("Mario") .. ".4"
send("wc", STUB.Rec{ id = gc, b = "b000000a", n = "Rojo Cualquiera", z = "D", at = time() }, "Mario")
send("wa", STUB.Rec{ id = gc, s = "ok", ab = "Luis", t = "g", g = "Los Rojos", k = "Mario", n = "Rojo Cualquiera", dk = 5, at = time() }, "Luis")
send("x", { t = "wb", id = "b000000a", v = GetServerTime() + 200, e = GetServerTime() + 86400 }, "Luis")
assert(not BT.Get("b000000a") and not BT.Kept("b000000a"), "the bounty ended elsewhere")
STUB.chats = {}
assert(WP.AnnounceClaim(gc, "discord"))
local tag = STUB.chats[1].msg:match("^(%[LMB1 [^%]]*%])")
assert(tag:find(" t=g ", 1, true) and tag:find(" n=Los_Rojos ", 1, true) and tag:find(" by=Luis ", 1, true) and tag:find(" k=Mario ", 1, true), "an ended guild bounty: " .. tag)
-- my own accept of a guild bounty keeps its guild
send("wb", STUB.Rec{ id = "b000000b", t = "g", n = "Los Rojos", dk = 5, rp = "each", cap = 5 }, "Luis")
local gc2 = "b000000b." .. ns.NameKey("Mario") .. ".5"
send("wc", STUB.Rec{ id = gc2, b = "b000000b", n = "Rojo Cualquiera", z = "D", at = time() }, "Mario")
assert(BT.Accept(gc2) and BT.Decision(gc2).t == "g" and BT.Decision(gc2).g == "Los Rojos", "a guild bounty's decision keeps the guild")
-- a rejection keeps the kind too, and no one accepted it
local rj = "b0000009." .. ns.NameKey("Mario") .. ".6"
send("wc", STUB.Rec{ id = rj, b = "b0000009", n = "Otro Feo", z = "D", at = time() }, "Mario")
assert(BT.Reject(rj) and BT.Decision(rj).t == "p" and not BT.Decision(rj).ab and claimOf(rj).by == "Tester", "a rejection: who decided")
STUB.iAmOfficer = false
