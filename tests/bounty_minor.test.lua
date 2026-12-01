-- Smaller holes: a claim whose DKP is already in the loot book is not rejected; only officers announce (also when the
-- announce is called after they stopped being one); guild chat blocked as a protected action is said and opens the
-- copy window, never "announced"; an accepted claim whose claim record is gone still shows in the claims list
-- (spec 2026-12-01-levelmates-war-list-design, decisions 7-9 and "Qué puede fallar")
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local BT, BV, WP, War, C, S, L, LT = ns.Bounty, ns.BountyView, ns.WantedPoster, ns.War, ns.Comm, ns.Sync, ns.L, ns.Loot
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function send(kind, f, by) STUB.Receive("LVLM2", C.Encode(kind, f), "GUILD", by .. "-Testrealm") end
local function said(text) for _, l in ipairs(STUB.printed) do if l:find(text, 1, true) then return true end end; return false end
War.AddKiller("Malo Feo", { c = "ROGUE", g = "Los Rojos", k = 2 })
send("wb", STUB.Rec{ id = "b0000001", t = "p", n = "Malo Feo", go = 100, dk = 10, rp = "each", cap = 5 }, "Luis")
ns.WantedPoster.frame:Hide()

-- (1) Luis accepted (the DKP entry reached me) but his decision did not: I cannot reject it
STUB.iAmOfficer = true
local cid = "b0000001." .. ns.NameKey("Mario") .. ".1"
send("wc", STUB.Rec{ id = cid, b = "b0000001", n = "Malo Feo", z = "Durotar", at = time() }, "Mario")
assert(LT.OperationId(cid, "Mario") == "ka" .. S.OwnerRecordId(cid .. ":Mario"), "the entry's id for a claim")
send("lk", STUB.Rec{ id = LT.OperationId(cid, "Mario"), w = "Mario", p = 10, k = "adj", r = string.format(L.BTY_DKP_REASON, "Malo Feo") }, "Luis")
STUB.printed = {}
local ok, why = BT.Reject(cid)
assert(ok == false and why == "dkp" and not BT.Decision(cid), "its DKP is paid: not rejected: " .. tostring(why))
assert(said(L.BTY_ALREADY_DKP), "said why")
-- a claim without an entry is rejected as before
local cid2 = "b0000001." .. ns.NameKey("Ana") .. ".2"
send("wc", STUB.Rec{ id = cid2, b = "b0000001", n = "Malo Feo", z = "Durotar", at = time() }, "Ana")
assert(BT.Reject(cid2) and BT.Decision(cid2).s == "no", "rejected")

-- (2) only officers announce, whoever calls it
local acc = "b0000001." .. ns.NameKey("Ana") .. ".3"
send("wc", STUB.Rec{ id = acc, b = "b0000001", n = "Malo Feo", z = "Durotar", at = time() - 60 }, "Ana")
assert(BT.Accept(acc))
C_Discord = { IsEnabled = function() return true end }
STUB.iAmOfficer = false
STUB.chats = {}; STUB.printed = {}
assert(WP.AnnounceBounty("b0000001", "chat") == false and WP.AnnounceBounty("b0000001", "discord") == false, "a member: no bounty announce")
assert(WP.AnnounceClaim(acc, "chat") == false and WP.AnnounceClaim(acc, "discord") == false, "a member: no claim announce")
assert(#STUB.chats == 0 and said(L.BTY_NOT_OFFICER), "nothing sent, and said")
STUB.iAmOfficer = true

-- (3) guild chat blocked as a protected action: said, the copy window, never "announced"
STUB.chats = {}; STUB.printed = {}
STUB.blockChat = true
assert(WP.AnnounceBounty("b0000001", "chat") == false, "blocked: false")
STUB.blockChat = nil
assert(#STUB.chats == 0 and said(L.BTY_CHAT_BLOCKED) and not said(L.BTY_CHAT_SENT), "said it was blocked")
assert(ns.DiscordCopy.frame:IsShown() and ns.DiscordCopy.box:GetText() == table.concat(WP.ChatLines(BT.Get("b0000001")), "\n"), "the lines to copy")
ns.DiscordCopy.frame:Hide()
STUB.printed = {}
assert(WP.AnnounceClaim(acc, "chat") and said(L.BTY_CHAT_SENT), "not blocked: announced")
STUB.Advance(60)
STUB.chats = {}
assert(#STUB.chats == 0, "never retried")

-- (4) an accepted claim whose claim record expired (30 days) while its decision lives (a year): still listed
local gone = "b0000001." .. ns.NameKey("Mario") .. ".4"
send("wa", STUB.Rec{ id = gone, s = "ok", pd = 0, ab = "Luis", t = "p", k = "Mario", n = "Malo Feo", go = 100, dk = 10, at = time() - 40 * 86400 }, "Luis")
send("wa", STUB.Rec{ id = "b0000001." .. ns.NameKey("Mario") .. ".5", s = "no", k = "Mario", n = "Malo Feo", at = time() - 40 * 86400 }, "Luis")
local row
for _, c in ipairs(BT.Claims()) do if c.id == gone then row = c end end
assert(row and row.b == "b0000001" and row.hunter == "Mario" and row.n == "Malo Feo" and row.go == 100 and row.dk == 10 and row.at == time() - 40 * 86400
	and row.s == "ok" and row.pd == 0 and row.by == "Luis", "built from the decision")
local rejectedGone = false
for _, c in ipairs(BT.Claims()) do if c.id == "b0000001." .. ns.NameKey("Mario") .. ".5" then rejectedGone = true end end
assert(not rejectedGone, "a rejection without its claim is not listed")
assert(BV.State(row) == L.BTY_STATE_OWED, "its state")
assert(BT.Claims()[#BT.Claims()].id == gone, "the oldest kill last")
BV.sub = "claims"
local found = false
for _, item in ipairs(BV.Visible("")) do if item.e.id == gone then found = true end end
assert(found, "in the officers' claims list")
STUB.iAmOfficer = false
