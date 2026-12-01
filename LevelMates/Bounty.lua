-- Bounty.lua: bounties on the war list (spec 2026-12-01-levelmates-war-list-design, phase 2, decisions 6, 7 and 9).
-- Three records: wb a bounty (officers only: on a guild killer or a guild at war; gold and/or DKP; once or each head,
-- with a daily cap per hunter; an explicit expiry), wc a claim (the hunter's own, one per kill) and wa an officer's
-- decision on a claim (accepted or rejected, gold paid, the DKP entry). The addon never moves gold: accepted gold is
-- "owed" until an officer marks it paid by hand; accepted DKP goes to the loot book once (LT.Post with the claim's id
-- as its operation).
local _, ns = ...
local BT = {}
ns.Bounty = BT
local L, C, R, S, War = ns.L, ns.Comm, ns.Roster, ns.Sync, ns.War
BT.GOLD_MAX, BT.DKP_MAX, BT.CAP_MAX, BT.CAP = 100000, 10000, 20, 3
BT.DAY, BT.WEEK, BT.YEAR = 86400, 7 * 86400, 365 * 86400
BT.EXPIRY = { 86400, 3 * 86400, 7 * 86400, 14 * 86400, 28 * 86400, 0 }   -- the form's choices; 0 = no date (a year at most)
BT.EXPIRY_DEFAULT = 7 * 86400
BT.CLAIM_LIFE, BT.DECISION_LIFE = 30 * 86400, 365 * 86400
BT.MAX, BT.MAX_CLAIMS, BT.MAX_DECISIONS = 50, 300, 500

local function me() return ns.Me() end
local officer = War.Officer
function BT.CanPost() return officer(me()) end
local function changed() ns.Fire("LM_BOUNTY_CHANGED") end
local function relayFrom(owner, sender) return owner == sender or officer(sender) end   -- someone else's: only an officer relays it
local function amount(v) v = tonumber(v); return v and math.floor(v) or 0 end

-- A claim's id: the bounty's id, the hunter's key and the kill's minute in hex, "1a2b3c4d.0a1b2c3d.1c0a3f" (24 at
-- most: the minute is taken modulo 16^6, only to tell two kills apart).
local function idBounty(id) return type(id) == "string" and id:match("^(%w+)%.%x+%.%x+$") or nil end
local function idHunter(id) return type(id) == "string" and id:match("^%w+%.(%x+)%.%x+$") or nil end
BT.IdBounty, BT.IdHunter = idBounty, idHunter

S.Define("wb", { class = "board", life = BT.YEAR, max = BT.MAX, relayMax = BT.MAX, writerOwns = true, removerOwns = true,
	fields = { t = C.V.oneOf("p", "g"), n = C.V.text(War.NAME), go = C.V.int(0, BT.GOLD_MAX), dk = C.V.int(0, BT.DKP_MAX),
		rp = C.V.oneOf("once", "each"), cap = C.V.int(1, BT.CAP_MAX), nt = C.V.text(War.NOTE) },
	required = { "t", "n", "rp" },
	idOwner = function(_, owner) return officer(owner) end,
	accept = function(f, owner) return officer(owner) and amount(f.go) + amount(f.dk) > 0 end,
	may = function(_, who) return officer(who) end,
	relayFrom = relayFrom,
	canAnswer = function() return officer(ns.Me()) end,
	onChange = function(rec, old, how)
		changed()
		if not rec.dead and not old and (how == "live" or how == "mine") then ns.Fire("LM_BOUNTY_NEW", rec.id, how) end
	end })
S.Define("wc", { class = "board", life = BT.CLAIM_LIFE, max = BT.MAX_CLAIMS, relayMax = BT.MAX_CLAIMS,
	fields = { b = C.V.word(8), n = C.V.text(War.NAME), z = C.V.text(War.ZONE), at = C.V.int(0, 4000000000) },
	required = { "b", "n", "z", "at" },
	idOwner = function(id, owner) return idHunter(id) == ns.NameKey(owner) end,   -- only the hunter the id names
	accept = function(f, owner) return idBounty(f.id) == f.b and idHunter(f.id) == ns.NameKey(owner) end,
	relayFrom = relayFrom,
	onChange = function(rec, old, how)
		changed()
		if how == "live" and not rec.dead and not old and officer(me()) then ns.NoticeAt("war", L.BTY_NEW_CLAIM, rec.o, rec.d.n) end
	end })
S.Define("wa", { class = "board", life = BT.DECISION_LIFE, max = BT.MAX_DECISIONS, relayMax = BT.MAX_DECISIONS, writerOwns = true,
	fields = { s = C.V.oneOf("ok", "no"), pd = C.V.int(0, 1), lk = C.V.word(24), k = C.V.text(48), n = C.V.text(War.NAME),
		go = C.V.int(0, BT.GOLD_MAX), dk = C.V.int(0, BT.DKP_MAX), at = C.V.int(0, 4000000000) },
	required = { "s", "k", "n", "at" },
	idOwner = function(_, owner) return officer(owner) end,
	accept = function(f, owner) return officer(owner) and idHunter(f.id) == ns.NameKey(f.k) end,   -- k: the hunter the id names
	may = function(_, who) return officer(who) end,
	relayFrom = relayFrom,
	canAnswer = function() return officer(ns.Me()) end,
	onChange = function(rec, _, how) changed(); if BT.OnDecision then BT.OnDecision(rec, how) end end })

------------------------------------------------------------------ bounties
-- A bounty as the views want it: { id, t = "p" | "g", n, go, dk, rp = "once" | "each", cap, nt, by, v, e }.
local function entry(r)
	local d = r.d
	return { id = r.id, t = d.t, n = d.n, go = amount(d.go), dk = amount(d.dk), rp = d.rp, cap = amount(d.cap) > 0 and amount(d.cap) or BT.CAP, nt = d.nt, by = r.o, v = r.v, e = r.e }
end
function BT.Get(id) local r = id and S.Get("wb", id); return r and entry(r) or nil end
-- Bounties that ended in this session (withdrawn, or a "once" paid), for the lines that announce their end.
local ended = {}
function BT.Kept(id) return id and (BT.Get(id) or ended[id]) or nil end
-- The live bounties, newest first.
function BT.List()
	local out = {}
	for _, r in ipairs(S.List("wb")) do out[#out + 1] = entry(r) end
	table.sort(out, function(a, b) if a.v ~= b.v then return a.v > b.v end; return a.id < b.id end)
	return out
end
-- The bounty on a player, else on their guild (the guild the game says, else the one the war list keeps), or nil.
function BT.For(name, guild)
	name, guild = War.CleanName(name), War.Clean(guild, War.NAME)
	if name and not guild then
		local found = War.Find(name)
		guild = found and found.killer and found.killer.g or nil
	end
	local byGuild
	for _, b in ipairs(BT.List()) do
		if b.t == "p" and name and War.SameName(b.n, name) then return b end
		if b.t == "g" and guild and b.n:lower() == guild:lower() then byGuild = byGuild or b end
	end
	return byGuild
end
-- "500 gold + 20 DKP": what a bounty (or an accepted claim) pays, as plain text (chat and Discord too).
function BT.RewardText(x)
	local parts, go, dk = {}, amount(x and x.go), amount(x and x.dk)
	if go > 0 then parts[#parts + 1] = string.format(L.BTY_GOLD, go) end
	if dk > 0 then parts[#parts + 1] = string.format(L.BTY_DKP, dk) end
	return table.concat(parts, " + ")
end
-- "once" or "each head (3 a day at most)".
function BT.TermsText(b) return b.rp == "each" and string.format(L.BTY_EACH, b.cap) or L.BTY_ONCE end
-- "until 08/12", or "no end date" (a bounty with no date lives a year).
function BT.NoDate(b) return b.e - b.v > 300 * 86400 end
function BT.UntilText(b) return BT.NoDate(b) and L.BTY_NO_DATE or string.format(L.BTY_UNTIL, date("%d/%m", b.e)) end

-- A whole amount from a box: nil when it is not one; "" counts 0.
local function whole(v, max)
	if v == nil or strtrim(tostring(v)) == "" then return 0 end
	v = tonumber(strtrim(tostring(v)))
	if not v or v < 0 or v > max or v ~= math.floor(v) then return nil end
	return v
end
local function newId()
	local id
	repeat id = string.format("%08x", math.random(0, 2147483646)) until not S.Store("wb")[id]
	return id
end
-- From an officer's click: a bounty. info = { t = "p" (a guild killer) | "g" (a guild at war), n, go, dk, rp = "once" |
-- "each", cap (each: a day, per hunter), ex = seconds until it ends (0: no date), nt }. Its id, or false and why
-- ("officer", "name", "listed", "amount", "taken").
function BT.Post(info)
	if not officer(me()) then ns.Say(L.BTY_NOT_OFFICER); return false, "officer" end
	info = info or {}
	local t, n = info.t == "g" and "g" or "p", nil
	if t == "p" then
		n = War.CleanName(info.n)
		if not n then ns.Say(L.WAR_BAD_NAME); return false, "name" end
		local found = War.Find(n)
		if not (found and found.killer) then ns.Say(L.BTY_NOT_LISTED, n); return false, "listed" end
		n = found.killer.n   -- the list's spelling
	else
		n = War.Clean(info.n, War.NAME)
		if not n then ns.Say(L.WAR_BAD_NAME); return false, "name" end
		local atWar
		for _, g in ipairs(War.Guilds()) do if g.n:lower() == n:lower() then atWar = g.n end end
		if not atWar then ns.Say(L.BTY_NOT_AT_WAR, n); return false, "listed" end
		n = atWar
	end
	local go, dk = whole(info.go, BT.GOLD_MAX), whole(info.dk, BT.DKP_MAX)
	if not go or not dk or go + dk <= 0 then ns.Say(L.BTY_BAD_AMOUNT, BT.GOLD_MAX, BT.DKP_MAX); return false, "amount" end
	for _, b in ipairs(BT.List()) do
		if b.t == t and b.n:lower() == n:lower() then ns.Say(L.BTY_TAKEN, n); return false, "taken" end
	end
	local rp = info.rp == "each" and "each" or "once"
	local cap = rp == "each" and math.min(BT.CAP_MAX, math.max(1, math.floor(tonumber(info.cap) or BT.CAP))) or nil
	local ex = tonumber(info.ex) or BT.EXPIRY_DEFAULT
	ex = ex <= 0 and BT.YEAR or math.min(28 * 86400, math.max(86400, ex))
	local id = newId()
	if not S.Put("wb", id, { t = t, n = n, go = go > 0 and go or nil, dk = dk > 0 and dk or nil, rp = rp, cap = cap,
		nt = War.Clean(info.nt, War.NOTE), _exp = GetServerTime() + ex }) then return false, "bad" end
	ns.Feed.Share("bty", 0, ns.CutUtf8(t == "g" and ("<" .. n .. ">") or n, 60))
	return id
end
-- From an officer's click: the bounty ends now.
function BT.Withdraw(id)
	if not officer(me()) then ns.Say(L.BTY_NOT_OFFICER); return false end
	local b = BT.Get(id)
	if not b or not S.Remove("wb", id) then return false end
	ended[id] = b
	return true
end
