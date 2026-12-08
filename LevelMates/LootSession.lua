-- LootSession.lua: a live loot session over the group channel (spec 2026-10-16, decision 5; measured the same day:
-- inside an instance PARTY/RAID and WHISPER addon messages pass, only GUILD is blocked). The master looter's client
-- announces the corpse's items and the mode (ls); each candidate answers by whisper (lb: main, minor, bis, pass, a
-- sealed bid, a roll); the master's window shows the answers; the award (lw) and the close (lc) go to the group.
-- Messages are sent as they come; the server's "lockdown" answer (11) holds them and tries again every 30 s for
-- ten minutes (a boss fight drops them silently: loot comes after). Only guildmates are heard. Nothing is chat.
local _, ns = ...
local LS = {}
ns.LootSession = LS
local L, C, R = ns.L, ns.Comm, ns.Roster
LS.RETRY, LS.HOLD = 30, 600
-- The server's allowance per prefix is shared with the comm queue (the raid channel's record copies, 0.12.1): a send
-- refused as throttled (3, 8) goes again after LS.RETRY_THROTTLE, not after a lockdown's LS.RETRY.
LS.RETRY_THROTTLE = 1
LS.MODES = { council = true, dkp = true, roll = true, epgp = true, dkpfix = true, sk = true }

-- m = "epgp" (spec 2026-12-06), m = "dkpfix" (DKP at a fixed price, spec 2026-12-07; b then carries the winner rule
-- and the off-spec percent, DkpRules.PackSession) and m = "sk" (Suicide Kings, spec 2026-12-08): an older client
-- refuses the whole message and sees no card, so in those modes the raid needs this version
C.SCHEMA.ls = { s = C.V.word(16), m = C.V.oneOf("council", "dkp", "roll", "epgp", "dkpfix", "sk"), i = C.V.idlist(80), b = C.V.int(0, 100000), t = C.V.int(0, 600) }; C.REQUIRED.ls = { "s", "m", "i" }
C.SCHEMA.lb = { s = C.V.word(16), i = C.V.int(1, 999999), r = C.V.oneOf("bis", "main", "minor", "os", "tm", "pass", "bid", "roll"), v = C.V.int(0, 100000), n = C.V.text(60), m = C.V.int(0, 100) }; C.REQUIRED.lb = { "s", "i", "r" }
-- the council: a vote to the master (lv), and the master's relay of an item's answers and tally to the council (lq)
C.SCHEMA.lv = { s = C.V.word(16), i = C.V.int(1, 999999), to = C.V.text(48) }; C.REQUIRED.lv = { "s", "i", "to" }
C.SCHEMA.lq = { s = C.V.word(16), i = C.V.int(1, 999999), r = C.V.text(240), v = C.V.text(120) }; C.REQUIRED.lq = { "s", "i" }
-- beside lq (a kind of its own: older clients ignore it, and lq stays as released), the master's marks on an item's
-- roll answers (spec 2026-12-07, block 3): u = "name:ok:rolls:tie-breaks;…" (ok 0 not verified, 1 verified; rolls,
-- the roll lines counted; tie-breaks, an SR+ tie's rolls joined by "/"), so the council sees the master's marks and
-- order
C.SCHEMA.lqv = { s = C.V.word(16), i = C.V.int(1, 999999), u = C.V.text(240) }; C.REQUIRED.lqv = { "s", "i" }
LS.KEEP = 4 * 3600   -- a session or an offer saved for a reload lives this long
C.SCHEMA.lw = { s = C.V.word(16), i = C.V.int(1, 999999), to = C.V.text(48), c = C.V.int(0, 100000) }; C.REQUIRED.lw = { "s", "i", "to" }
C.SCHEMA.lc = { s = C.V.word(16) }; C.REQUIRED.lc = { "s" }
-- the master's answer to a bid: accepted (ok 1) or refused with why; "outbid" rides on an accepted bid later
C.SCHEMA.ld = { s = C.V.word(16), i = C.V.int(1, 999999), ok = C.V.int(0, 1), y = C.V.oneOf("min", "balance", "late", "outbid") }; C.REQUIRED.ld = { "s", "i", "ok" }

-- The master's prices (0.12.1), right after ls and again when items are added: p = "item:main:os,…", each item's
-- cost for main and for off-spec in the session's mode (EPGP's GP, a fixed DKP price), so every card shows the
-- master's numbers, not its own copy of the rules (a candidate whose rules said off-spec pays 0% saw "(0 GP)"). A kind
-- of its own: older clients ignore it and price on their own, as before.
C.SCHEMA.lsp = { s = C.V.word(16), p = C.V.text(240) }; C.REQUIRED.lsp = { "s", "p" }

local function me() return ns.Me() end
local function groupChannel() if IsInRaid and IsInRaid() then return "RAID" elseif IsInGroup and IsInGroup() then return "PARTY" end end

------------------------------------------------------------------ sending, with the lockdown held
local queue = {}
local function push(text, channel, target)
	if #queue >= 50 then table.remove(queue, 1) end
	queue[#queue + 1] = { text = text, channel = channel, target = target, at = GetTime() }
end
local function trySend(item)
	local ok, code = pcall(C_ChatInfo.SendAddonMessage, C.PREFIX, item.text, item.channel, item.target)
	code = ok and ns.Plain(code) or -1
	return code
end
local retryAt
local function pump()
	retryAt = nil
	local keep, wait, throttled = {}, nil, false
	for _, item in ipairs(queue) do
		if GetTime() - item.at > LS.HOLD then   -- too old to matter
		elseif throttled then keep[#keep + 1] = item   -- the allowance is spent: the rest wait their turn, in order
		else
			local code = trySend(item)
			if code == 0 then if C.Spend then C.Spend(1) end   -- the comm queue counts it against the same allowance
			elseif code == 3 or code == 8 then keep[#keep + 1] = item; throttled = true; wait = LS.RETRY_THROTTLE
			elseif code == 11 then keep[#keep + 1] = item; wait = wait or LS.RETRY
			end
		end
	end
	queue = keep
	if #queue > 0 then
		local delay = wait or LS.RETRY
		retryAt = GetTime() + delay
		C_Timer.After(delay, function() if retryAt and GetTime() >= retryAt then pump() end end)
	end
end
-- Messages of the session still waiting to go: the comm queue leaves the allowance to them meanwhile.
function LS.Busy() return #queue > 0 end
-- To the group (no target) or to one person. False when there is no group to speak to.
local function send(kind, fields, target)
	local text = C.Encode(kind, fields)
	if not text then return false end
	local channel = target and "WHISPER" or groupChannel()
	if not channel then return false end
	push(text, channel, target and (ns.ShortName(target):match("^([^%-]+)") or target) or nil)
	pump()
	return true
end
LS.Send = send

------------------------------------------------------------------ the master's side
LS.session = nil
local function nowS() return GetServerTime() end
local function saveSession() if ns.char then ns.char.lootSession = LS.session end end
local function saveOffer() if ns.char then ns.char.lootOffer = LS.offer end end
-- Open a session for these items ({ id, link }) in the rules' mode, or add them to the one running (the same id,
-- announced again with every item; the time limit restarts). Announced to the group; the master's own card opens
-- too, so the master answers for their own drops.
function LS.Open(items)
	if not groupChannel() or not items or #items == 0 then return false end
	ns.SrPlus.Lock()   -- the first loot of a round of reserves locks it (SR+'s history)
	local rules = ns.LootRaid.Rules()
	if rules.mode == "sk" then ns.SuicideKings.AutoAdd() end   -- whoever is here and on no list enters before the order is read
	local s = LS.session
	if not s then
		local mode, b = ns.DkpRules.SessionMode(rules.mode), rules.minBid
		if mode == "dkpfix" then b = ns.DkpRules.PackSession() end   -- a fixed price: b says who wins and what off-spec pays
		s = { id = string.format("s%x%x", time() % 1000000, math.random(0, 4095)), mode = mode, minBid = b, items = {}, responses = {}, openedAt = nowS() }
		if mode == "dkpfix" then s.winner, s.osPct = ns.DkpRules.UnpackSession(b) end   -- kept for the session: a rule changed later does not move it
		LS.session = s
	end
	local have = {}
	for _, id in ipairs(s.items) do have[id] = true end
	s.offered = s.offered or {}
	for _, it in ipairs(items) do
		local id = tostring(it.id)
		if not have[id] then s.items[#s.items + 1] = id; have[id] = true; s.offered[tonumber(id)] = s.seq or 0 end   -- the roll lines that count come after this
	end
	s.deadline = (rules.timer or 0) > 0 and (nowS() + rules.timer) or nil
	send("ls", { s = s.id, m = s.mode, i = table.concat(s.items, ","), b = s.minBid, t = rules.timer or 0 })
	LS.SendPrices(s)
	LS.OfferFrom(s.id, me(), s.mode, s.minBid, s.items, rules.timer)
	saveSession()
	ns.Fire("LM_LOOT_SESSION")
	return s.id
end
-- My session's prices, by item ({ main, os }), in its mode; nil in a mode without prices. Kept in the session: what
-- the candidates were told is what the window charges by default.
local function pricesOf(s)
	if s.mode ~= "epgp" and s.mode ~= "dkpfix" then return nil end
	s.prices = s.prices or {}
	for _, id in ipairs(s.items) do
		local item = tonumber(id)
		if item and not s.prices[item] then
			local main, os
			if s.mode == "epgp" then main, os = ns.Epgp.CostFor(item, "main"), ns.Epgp.CostFor(item, "os")
			else main, os = ns.DkpRules.CostFor(item, "main", s.osPct), ns.DkpRules.CostFor(item, "os", s.osPct) end
			if main then s.prices[item] = { main = main, os = os or 0 } end
		end
	end
	return s.prices
end
-- lsp to the group: every priced item of the session, as many messages as it takes.
function LS.SendPrices(s)
	local prices = pricesOf(s)
	if not prices then return end
	local parts = {}
	for _, id in ipairs(s.items) do
		local p = prices[tonumber(id)]
		if p then parts[#parts + 1] = string.format("%d:%d:%d", tonumber(id), p.main, p.os) end
	end
	local chunk = ""
	for _, part in ipairs(parts) do
		if #chunk + #part + 1 > 200 then send("lsp", { s = s.id, p = chunk }); chunk = "" end
		chunk = chunk == "" and part or (chunk .. "," .. part)
	end
	if chunk ~= "" then send("lsp", { s = s.id, p = chunk }) end
end
-- Prices heard for a session (the master's lsp), by session id: kept apart from the offer, so ones that come first
-- are not lost; at most a few sessions.
local heardPrices, heardOrder = {}, {}   -- [session id] = { [sender] = { [item] = { main, os } } }
local function notePrices(id, text, from)
	local bySender = heardPrices[id]
	if not bySender then
		bySender = {}; heardPrices[id] = bySender; heardOrder[#heardOrder + 1] = id
		if #heardOrder > 5 then heardPrices[table.remove(heardOrder, 1)] = nil end
	end
	local t = bySender[from] or {}
	bySender[from] = t
	for item, main, os in tostring(text):gmatch("(%d+):(%d+):(%d+)") do t[tonumber(item)] = { main = tonumber(main), os = tonumber(os) } end
end
local function heardFrom(id, from) return heardPrices[id] and heardPrices[id][from] end
-- The master's price of an item in the session on my screen: main or os, or nil (no price came: reckon it here).
function LS.PriceOf(item, response)
	local o = LS.offer
	if not o then return nil end
	local heard = heardFrom(o.id, o.from)
	local p = (o.prices and o.prices[item]) or (heard and heard[item])
	if not p then return nil end
	return response == "os" and p.os or p.main
end
-- A bid, judged by the master: at least the minimum, and within the bidder's balance minus what they already bid
-- on the session's other items (a bid stands until withdrawn). Returns true, or false and why.
function LS.JudgeBid(name, item, v)
	local s = LS.session
	if not s then return false, "late" end
	v = tonumber(v) or 0
	if v < (s.minBid or 0) then return false, "min" end
	local committed = 0
	for other, byName in pairs(s.responses) do
		local r = byName[name]
		if other ~= item and r and r.r == "bid" then committed = committed + (r.v or 0) end
	end
	if ns.Loot.Balance(name) - committed < v then return false, "balance" end
	return true
end
-- A bid taken: whoever stood higher than the rest and is now below hears "outbid" (never the figure).
local function tellOutbid(item, winner)
	local s = LS.session
	local byName = s and s.responses[item]
	if not byName then return end
	local top = byName[winner] and byName[winner].v or 0
	for name, r in pairs(byName) do
		if name ~= winner and r.r == "bid" and (r.v or 0) < top and not r.told then
			r.told = true
			if name == me() then if LS.offer and LS.offer.mine[item] then LS.offer.mine[item].ack = { ok = 1, y = "outbid" } end
			else send("ld", { s = s.id, i = item, ok = 1, y = "outbid" }, name) end
		end
	end
end
-- Seconds left to answer (the master's session), nil without a limit.
function LS.Left() local s = LS.session; if not (s and s.deadline) then return nil end; return s.deadline - nowS() end
-- Back from a reload: the session and the offer saved in this character, while they are fresh.
function LS.Restore()
	local c = ns.char
	if not c then return end
	if c.lootSession and (nowS() - (c.lootSession.openedAt or 0)) < LS.KEEP then LS.session = c.lootSession else c.lootSession = nil end
	if c.lootOffer and (nowS() - (c.lootOffer.at or 0)) < LS.KEEP then LS.offer = c.lootOffer else c.lootOffer = nil end
	if LS.session or LS.offer then ns.Fire("LM_LOOT_SESSION") end
end
ns.On("LM_WORLD", function() LS.Restore() end)
-- How a candidate's answer ranks for the window: BiS, main, minor, bids (high first), rolls (high first), the
-- silent, passes last. Returns the rank and the number (bid or roll) for ties.
local RANK = { bis = 1, main = 2, minor = 3, os = 4, tm = 5, bid = 6, roll = 7, pass = 9 }
LS.SILENT_RANK = 8
-- An answer record's rank and tie number (rolls: the range first, 100 beats 50, then the number).
-- A roll the master did not see (ok false, spec 2026-12-07, block 3) ranks after every seen one.
function LS.RankOf(r)
	if not r then return LS.SILENT_RANK, 0 end
	if r.r == "roll" then return RANK.roll, (r.ok == false and 0 or 1000000) + (r.m or 100) * 1000 + (r.v or 0) end
	return RANK[r.r] or LS.SILENT_RANK, r.v or 0
end
function LS.Rank(item, name)
	local s = LS.session
	return LS.RankOf(s and s.responses[item] and s.responses[item][name])
end
-- An answer's word: in EPGP, at a fixed DKP price and in SK, main and off-spec are "principal" and "secundario".
function LS.Word(r, mode)
	if (mode == "epgp" or mode == "dkpfix" or mode == "sk") and (r == "main" or r == "os") then return L["EPGP_R_" .. r] end
	return L["LS_R_" .. r] or r
end
-- EPGP's rank of an answer: main, off-spec, the silent, passes last (PR decides within each: LootWindow).
local EPGP_RANK = { main = 1, os = 2, pass = 9 }
function LS.EpgpRankOf(r)
	if not r then return LS.SILENT_RANK end
	return EPGP_RANK[r.r] or LS.SILENT_RANK
end
-- An answer's words from its record (the window, the master's or the council's).
-- A roll the master did not see is marked: "rolls 63? (1-100)".
function LS.WordsOf(r, mode)
	if not r then return "" end
	local text
	local roll = r.ok == false and L.LS_ROLL_UNSEEN or L.LS_ROLL_OF
	if r.r == "bid" then text = string.format(L.LS_BID_OF, r.v or 0)
	elseif r.r == "roll" then text = string.format(roll, r.v or 0, r.m or 100)
	else text = LS.Word(r.r, mode) end
	if mode == "dkpfix" and r.m and r.r ~= "roll" then text = text .. " · " .. string.format(roll, r.v or 0, r.m) end   -- the roll that rode on the answer
	if r.n and r.n ~= "" then text = text .. " · " .. r.n end
	return text
end

------------------------------------------------------------------ the council
-- Who may vote on a session (the rules): the officers in the group, the master alone, or everyone.
function LS.MayVote(name, master)
	local who = ns.LootRaid.Rules().voters
	if who == "all" then return true end
	if who == "master" then return name == master end
	return R.IsOfficer(name)
end
-- The council members in my group, other than me, who hear the relay.
function LS.CouncilNames()
	local out = {}
	for _, n in ipairs(ns.LootRaid.GroupNames()) do if n ~= me() and LS.MayVote(n, me()) then out[#out + 1] = n end end
	return out
end
-- The tally of an item's votes: { [candidate] = count }, the leaders, and whether the top is tied.
local function tally(votes)
	local count, top = {}, 0
	for _, to in pairs(votes or {}) do count[to] = (count[to] or 0) + 1; if count[to] > top then top = count[to] end end
	local leaders = {}
	for name, c in pairs(count) do if c == top and top > 0 then leaders[#leaders + 1] = name end end
	table.sort(leaders)
	return count, leaders, #leaders > 1
end
function LS.Votes(item)
	local s = LS.session
	return tally(s and s.votes and s.votes[item])
end
-- The master's relay of an item: the answers and the tally, a moment after they change, to each council member.
local relayDue = {}
local function flushRelay()
	local s = LS.session
	if not s then relayDue = {}; return end
	local council = LS.CouncilNames()
	for item in pairs(relayDue) do
		if #council > 0 then
			local parts = {}
			for name, r in pairs(s.responses[item] or {}) do parts[#parts + 1] = string.format("%s:%s:%d:%d", name, r.r, r.v or 0, r.m or 0) end
			table.sort(parts)
			local count = tally(s.votes and s.votes[item])
			local vparts = {}
			for name, c in pairs(count) do vparts[#vparts + 1] = name .. ":" .. c end
			table.sort(vparts)
			local r = table.concat(parts, ";"):sub(1, 240)
			local v = table.concat(vparts, ";"):sub(1, 120)
			local u = LS.Marks(item)
			s.marked = s.marked or {}
			for _, n in ipairs(council) do
				send("lq", { s = s.id, i = item, r = r ~= "" and r or nil, v = v ~= "" and v or nil }, n)
				if u ~= "" or s.marked[item] then send("lqv", { s = s.id, i = item, u = u ~= "" and u or nil }, n) end   -- also to clear old marks
			end
			s.marked[item] = u ~= "" or nil
		end
	end
	relayDue = {}
end
-- The marks of an item's roll answers for lqv, by name: those not verified, rolled more than once or with an SR+
-- tie-break; "" without any.
function LS.Marks(item)
	local s = LS.session
	if not s then return "" end
	local t = s.ties and s.ties[item]
	local parts = {}
	for name, r in pairs(s.responses[item] or {}) do
		local rolls = LS.RollCount(item, name)
		local tb = t and t.tb[name] or {}
		if r.m and (r.ok == false or rolls > 1 or #tb > 0) then parts[#parts + 1] = string.format("%s:%d:%d:%s", name, r.ok == false and 0 or 1, rolls, table.concat(tb, "/")) end
	end
	table.sort(parts)
	return table.concat(parts, ";"):sub(1, 240)
end
-- The council's side: an item's relayed answers with the master's marks on them (ok, x the rolls counted) and the
-- tie-breaks where SR+'s order looks for them.
local function applyMarks(c, item)
	local marks = c.marks and c.marks[item] or {}
	local tb = {}
	for name, a in pairs(c.answers[item] or {}) do
		local m = marks[name]
		if m then a.ok, a.x = m.ok, m.x else a.ok, a.x = nil, nil end
		if m and #m.tb > 0 then tb[name] = m.tb end
	end
	c.ties = c.ties or {}
	c.ties[item] = { tb = tb }
end
LS.RELAY_WAIT = 2
local function scheduleRelay(item)
	local first = next(relayDue) == nil
	relayDue[item] = true
	if first then C_Timer.After(LS.RELAY_WAIT, flushRelay) end
end
-- A vote on the master's session (mine, from the window's click; a council member's, from their whisper).
function LS.Vote(voter, item, to)
	local s = LS.session
	if not s or not LS.MayVote(voter, me()) then return false end
	s.votes = s.votes or {}
	s.votes[item] = s.votes[item] or {}
	s.votes[item][voter] = to
	saveSession(); scheduleRelay(item)
	ns.Fire("LM_LOOT_SESSION")
	return true
end
-- The council's side: the master's session as relayed to me: { id, from, items, answers = { [item] = { [name] = r } }, votes = { [item] = { [name] = count } }, mine = { [item] = to } }
LS.council = nil
function LS.CouncilVote(item, to)
	local c = LS.council
	if not c then return false end
	c.mine[item] = to
	send("lv", { s = c.id, i = item, to = to }, c.from)
	ns.Fire("LM_LOOT_SESSION")
	return true
end
-- How many of the names answered for the item.
function LS.Answered(item, names)
	local s, n = LS.session, 0
	local got = s and s.responses[item]
	if got then for _, name in ipairs(names) do if got[name] then n = n + 1 end end end
	return n
end
-- Seconds since the session opened, or nil.
function LS.Elapsed() return LS.session and LS.session.openedAt and math.max(0, nowS() - LS.session.openedAt) or nil end
-- An answer's words for the window: "main · para tanquear", "puja 25", "tira 100".
function LS.ResponseText(item, name)
	local s = LS.session
	local r = s and s.responses[item] and s.responses[item][name]
	if not r then return "" end
	local text
	if r.r == "bid" then text = string.format(L.LS_BID_OF, r.v or 0)
	elseif r.r == "roll" then text = string.format(L.LS_ROLL_OF, r.v or 0, r.m or 100)
	else text = L["LS_R_" .. r.r] or r.r end
	if r.n and r.n ~= "" then text = text .. " · " .. r.n end
	return text
end
-- An item given in my session (a manual award or the master loot's hand-over): SR+ records who rolled with their
-- bonus for it, and the group hears who got it.
function LS.Awarded(item, to, cost)
	if not LS.session then return end
	ns.SrPlus.SpendRolls(item, LS.session)
	send("lw", { s = LS.session.id, i = item, to = to, c = cost or 0 })
	local s = LS.session
	local answer = s.responses[item] and s.responses[item][to]
	if ns.LootAnnounce then ns.LootAnnounce.Award(s.id .. ":" .. tostring(item) .. ":" .. tostring(to), to, item, cost, s.mode, answer and answer.r) end   -- the chat line (0.12.1)
end
function LS.Close()
	if not LS.session then return end
	local id = LS.session.id
	LS.session = nil; saveSession()
	if LS.offer and LS.offer.id == id then LS.offer = nil; saveOffer() end
	send("lc", { s = id })
	ns.Fire("LM_LOOT_SESSION")
end

------------------------------------------------------------------ an SR+ tie, rolled again
-- With SR+'s tie "reroll" (spec 2026-12-07, block 3), the reservers tied at the top of an item roll again in chat: the
-- master's session marks the tie (s.ties[item] = { names, round, q = the line count then, tb = { [name] = rolls } })
-- and each tied player's next /roll 100 line seen after it is their tie-break roll for that round (sawRoll); SR+'s
-- order goes by them. Tied again on those rolls: another round among them. Someone new tied at the top: they roll
-- too. The record stays when the tie is settled (the order needs its rolls).
local function set(names) local t = {}; for _, n in ipairs(names) do t[n] = true end; return t end
function LS.NoteTie(item)
	local s = LS.session
	if not (s and ns.SrPlus.Rules().tie == "reroll" and ns.SrPlus.Applies(s.mode, item)) then return end
	local byName = s.responses[item] or {}
	local list = {}
	for name in pairs(byName) do list[#list + 1] = { name = name } end
	s.ties = s.ties or {}
	local t = s.ties[item]
	local _, tied = ns.SrPlus.Order(list, function(n) return byName[n] end, item, t)
	if not tied then return end
	if not t then s.ties[item] = { names = set(tied), round = 1, q = s.seq or 0, tb = {} }; return end
	local inside, rolled = true, true
	for _, n in ipairs(tied) do
		if not t.names[n] then inside = false end
		if #(t.tb[n] or {}) < t.round then rolled = false end
	end
	if inside and rolled then t.names, t.round, t.q = set(tied), t.round + 1, s.seq or 0   -- equal again: another round
	elseif not inside then for _, n in ipairs(tied) do t.names[n] = true end end
end
-- A line of name (number v, range hi, its number q) after an item's tie was marked: their tie-break roll for the
-- round, once a round (a /roll 100). Returns the item, or nil.
local function tieBreak(s, name, v, hi, q)
	if hi ~= 100 or not s.ties or ns.SrPlus.Rules().tie ~= "reroll" then return nil end
	local items = {}
	for item in pairs(s.ties) do items[#items + 1] = item end
	table.sort(items)
	for _, item in ipairs(items) do
		local t = s.ties[item]
		local rolls = t.tb[name] or {}
		if t.names[name] and q > t.q and #rolls < t.round then
			rolls[#rolls + 1] = v
			t.tb[name] = rolls
			LS.NoteTie(item)
			return item
		end
	end
end

------------------------------------------------------------------ verified rolls
-- The master's client keeps the game's roll lines of others it sees while its session runs (spec 2026-12-07, block
-- 3): name, number, range and when, numbered in the order seen (s.seq), the last LS.LINES_MAX per name. For each
-- name, item and range only one line counts: the first one seen after the item was offered (opened or added) that no
-- other item took, and no later than LS.SEEN seconds after the first answer of that range for the item (a later
-- answer, a re-answer, never moves that window). The answer is verified (ok) when its number is that line's; a
-- re-answer is checked against the same line, so rolling again until a better number comes is not verified. An
-- answer with no line yet waits for it (unverified until then). More lines of the same range after it are counted
-- (LS.RollCount) and shown. Unverified answers still count, marked and ranked after the verified ones. Nothing goes on
-- the wire.
LS.SEEN, LS.LINES_MAX = 60, 30
local function claimOf(s, item, name, m)
	s.claims = s.claims or {}
	s.claims[item] = s.claims[item] or {}
	local key = name .. ":" .. m
	local c = s.claims[item][key]
	if not c then c = { at = GetTime() }; s.claims[item][key] = c end
	return c
end
local function lineOf(s, name, q)
	for _, x in ipairs(s.lines and s.lines[name] or {}) do if x.q == q then return x end end
end
-- Is name's roll answer (v, range m) for item that of the line that counts. The line is taken for the item the
-- first time it is found.
local function verify(s, item, name, v, m)
	local c = claimOf(s, item, name, m)
	if c.q then local x = lineOf(s, name, c.q); return x ~= nil and x.v == v end
	local from = s.offered and s.offered[item] or 0
	for _, x in ipairs(s.lines and s.lines[name] or {}) do
		if x.m == m and x.q > from and not x.it and not x.tb and x.at <= c.at + LS.SEEN then x.it = item; c.q = x.q; return x.v == v end
	end
	return false
end
-- How many roll lines of the range name answered with came after item was offered, not taken by another item (nor
-- as a tie-break): above 1, they rolled again. 0 without a roll answer.
function LS.RollCount(item, name)
	local s = LS.session
	local r = s and s.responses[item] and s.responses[item][name]
	if not (r and r.m) then return 0 end
	local from, n = s.offered and s.offered[item] or 0, 0
	for _, x in ipairs(s.lines and s.lines[name] or {}) do
		if x.m == r.m and x.q > from and (x.it == nil or x.it == item) and not x.tb then n = n + 1 end
	end
	return n
end

-- At a fixed DKP price decided by a roll, and for a roll on an item SR+ decides (spec 2026-12-07, block 3), someone's
-- first roll on an item is theirs for the session: a later answer (main and off-spec, a roll again, or a pass and
-- back) keeps it, so nobody rolls again for a better number. holder is the master's session or my offer; verify (the
-- master's) says whether a roll answer's line was seen. Returns the number, range and verified flag the answer
-- carries (the kept roll's, once there is one).
local function firstRoll(holder, item, who, r, v, m, verify)
	local keep = (holder.mode == "dkpfix" and (r == "main" or r == "os")) or (r == "roll" and ns.SrPlus.Applies(holder.mode, item))
	local first = keep and holder.rolls and holder.rolls[item] and holder.rolls[item][who]
	if first then return first.v, first.m, first.ok end
	local ok
	if m and verify then ok = verify() end
	if keep and m then
		holder.rolls = holder.rolls or {}
		holder.rolls[item] = holder.rolls[item] or {}
		holder.rolls[item][who] = { v = tonumber(v) or 0, m = m, ok = ok }
	end
	return v, m, ok
end

------------------------------------------------------------------ the candidate's side
LS.offer = nil   -- the session on my screen: { id, from, mode, minBid, items = { id… }, mine = { [item] = answer }, given = { [item] = name }, deadline, at }
-- A session offered to me (or my own, as the master): new, or the same one with more items (answers kept).
function LS.OfferFrom(id, from, mode, minBid, itemIds, timer)
	local items = {}
	for _, v in ipairs(itemIds or {}) do local n = tonumber(v); if n then items[#items + 1] = n end end
	if #items == 0 then return end
	local o = LS.offer
	if o and o.id == id then
		local have = {}
		for _, i in ipairs(o.items) do have[i] = true end
		for _, i in ipairs(items) do if not have[i] then o.items[#o.items + 1] = i end end
		o.mode, o.minBid = mode, minBid
	else
		o = { id = id, from = from, mode = mode, minBid = minBid, items = items, mine = {}, given = {}, at = nowS() }
		LS.offer = o
	end
	o.deadline = (tonumber(timer) or 0) > 0 and (nowS() + tonumber(timer)) or nil
	local s = LS.session
	if from == me() and s and s.id == id and s.prices then o.prices = s.prices
	elseif heardFrom(id, from) then o.prices = o.prices or {}; for item, p in pairs(heardFrom(id, from)) do o.prices[item] = p end end   -- the master's only
	saveOffer()
	ns.Fire("LM_LOOT_SESSION")
end
local function onSession(f, from)
	ns.SrPlus.Lock()   -- an officer in the group locks the round too, should the master's client not write it
	local ids = {}
	for id in tostring(f.i):gmatch("%d+") do ids[#ids + 1] = id end
	LS.OfferFrom(f.s, from, f.m, tonumber(f.b) or 0, ids, f.t)
	if f.m == "council" and LS.MayVote(me(), from) then   -- on the council: the master's window, read-only, to vote
		local c = LS.council
		if not (c and c.id == f.s) then c = { id = f.s, from = from, items = {}, answers = {}, votes = {}, mine = {} }; LS.council = c end
		local have = {}
		for _, i in ipairs(c.items) do have[i] = true end
		for _, i in ipairs(ids) do local n = tonumber(i); if n and not have[n] then c.items[#c.items + 1] = n end end
		ns.Fire("LM_LOOT_COUNCIL")
	end
end
-- Seconds left to answer the offer on my screen, nil without a limit.
function LS.OfferLeft() local o = LS.offer; if not (o and o.deadline) then return nil end; return o.deadline - nowS() end
-- My answer: r and, for a bid or a roll, the number (and the roll's range). Whispered to the master; the master's
-- own answer goes straight into the session. The minimum bid is kept.
function LS.Answer(item, r, v, note, max)
	local o = LS.offer
	if not o then return false end
	if r == "bid" then
		v = tonumber(v) or 0
		if v < (o.minBid or 0) then ns.Say(L.LS_MIN_BID, o.minBid or 0); return false, "min" end
	end
	v, max = firstRoll(o, item, me(), r, v, max)
	o.mine[item] = { r = r, v = v, n = note, m = max }
	local s = LS.session
	if o.from == me() and s and s.id == o.id then
		if r == "bid" then
			local ok, why = LS.JudgeBid(me(), item, v)
			o.mine[item].ack = { ok = ok and 1 or 0, y = why }
			if not ok then saveOffer(); ns.Fire("LM_LOOT_SESSION"); return false, why end
		end
		local sv, sm, sok = firstRoll(s, item, me(), r, v, max, function() return true end)   -- my own roll: its line is on my screen
		s.responses[item] = s.responses[item] or {}
		s.responses[item][me()] = { r = r, v = sv or 0, n = note, m = sm, t = GetTime(), ok = sok }
		if r == "bid" then tellOutbid(item, me()) end
		LS.NoteTie(item)
		saveSession(); scheduleRelay(item)
	else
		send("lb", { s = o.id, i = item, r = r, v = v or 0, n = note and note ~= "" and note:sub(1, 60) or nil, m = max }, o.from)
	end
	saveOffer()
	ns.Fire("LM_LOOT_SESSION")
	return true
end
-- Take back my bid on an item: a pass goes in its place, and the points are free again for other items.
function LS.Withdraw(item) return LS.Answer(item, "pass") end
-- Pass on every item I have not answered yet.
function LS.PassRest()
	local o = LS.offer
	if not o then return 0 end
	local n = 0
	for _, item in ipairs(o.items) do if not o.mine[item] and not o.given[item] then LS.Answer(item, "pass"); n = n + 1 end end
	return n
end

------------------------------------------------------------------ real rolls
-- The roll is the game's own (/roll from the click); the number comes back on the game's own line and goes to
-- the master with its range (100, 50 or 25), so a 100 roll beats a 50 roll whatever the numbers.
-- Each roll waits for its own line, in the order they were asked (two quick answers on two items each get theirs):
-- a line goes to the oldest pending roll of its range. Pending for 30 s.
local pendingRolls, rollPattern = {}, nil
local function rollPatternOf()
	if rollPattern then return rollPattern end
	local fmt = RANDOM_ROLL_RESULT or "%s rolls %d (%d-%d)"
	local escaped = fmt:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", function(c) return "%" .. c end)
	rollPattern = "^" .. escaped:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)") .. "$"
	return rollPattern
end
local function freshRolls()
	local keep = {}
	for _, p in ipairs(pendingRolls) do if GetTime() - p.at <= 30 then keep[#keep + 1] = p end end
	pendingRolls = keep
end
-- response: the answer the roll rides on (a fixed DKP price decided by a roll: main or os, spec 2026-12-07); without
-- it the answer is the roll itself.
function LS.StartRoll(item, max, response)
	if not LS.offer then return false end
	freshRolls()
	pendingRolls[#pendingRolls + 1] = { item = item, max = max, at = GetTime(), response = response, offer = LS.offer.id }
	if RandomRoll then pcall(RandomRoll, 1, max) end
	ns.Fire("LM_LOOT_SESSION")
	return true
end
function LS.RollPending(item)
	for _, p in ipairs(pendingRolls) do if p.item == item and GetTime() - p.at < 30 then return true end end
	return false
end
-- Have I rolled for this item in the session on my screen (or is my roll on its way)? A fixed DKP price keeps the
-- first roll, so the card does not roll again.
function LS.HasRolled(item)
	local o = LS.offer
	return (o and o.rolls and o.rolls[item] and o.rolls[item][me()]) ~= nil or LS.RollPending(item)
end
local sys = CreateFrame("Frame")
sys:RegisterEvent("CHAT_MSG_SYSTEM")
-- The master's side: a roll line, while my session runs. Kept, numbered; the oldest answer of that name and range
-- still waiting for its line (within LS.SEEN of its first answer, the line after the item's offer) takes it, else it
-- may be a tie-break. mine: the item my own roll answers (my line is my answer's, taken by it at once).
local function sawRoll(name, v, lo, hi, mine)
	local s = LS.session
	if not s or lo ~= 1 then return end
	s.seq = (s.seq or 0) + 1
	s.lines = s.lines or {}
	s.lines[name] = s.lines[name] or {}
	local list = s.lines[name]
	local x = { v = v, m = hi, q = s.seq, at = GetTime(), it = mine }
	list[#list + 1] = x
	if #list > LS.LINES_MAX then table.remove(list, 1) end
	if mine then saveSession(); return end
	local best, bestItem
	for item, byKey in pairs(s.claims or {}) do
		local c = byKey[name .. ":" .. hi]
		if c and not c.q and GetTime() - c.at <= LS.SEEN and x.q > (s.offered and s.offered[item] or 0) and (not best or c.at < best.at) then best, bestItem = c, item end
	end
	if best then
		x.it, best.q = bestItem, x.q
		local r = s.responses[bestItem] and s.responses[bestItem][name]
		if r and r.m == hi then r.ok = r.v == v end
		local kept = s.rolls and s.rolls[bestItem] and s.rolls[bestItem][name]
		if kept and kept.m == hi then kept.ok = kept.v == v end
		LS.NoteTie(bestItem); scheduleRelay(bestItem)
	else
		x.tb = tieBreak(s, name, v, hi, x.q)
		if x.tb then scheduleRelay(x.tb) end
		for item, byName in pairs(s.responses) do if byName[name] and byName[name].m == hi then scheduleRelay(item) end end   -- one more roll to mark
	end
	saveSession(); ns.Fire("LM_LOOT_SESSION")   -- a verified answer, a tie-break, or one more roll to count
end
sys:SetScript("OnEvent", function(_, _, text)
	freshRolls()
	text = ns.Plain(text)
	if type(text) ~= "string" then return end
	local who, v, lo, hi = text:match(rollPatternOf())
	if who and ns.ShortName(who) ~= me() then sawRoll(ns.ShortName(who), tonumber(v), tonumber(lo), tonumber(hi)); return end
	if not who then return end
	local p
	for k, x in ipairs(pendingRolls) do if x.max == tonumber(hi) then p = table.remove(pendingRolls, k); break end end
	-- mine as the master: my answer's line (my answers verify themselves), else counted and maybe a tie-break
	sawRoll(me(), tonumber(v), tonumber(lo), tonumber(hi), p and p.item or nil)
	local o = LS.offer
	if not p or not (o and o.id == p.offer) then return end
	if not p.response then LS.Answer(p.item, "roll", tonumber(v), nil, tonumber(hi)); return end
	-- a roll riding on an answer goes with the answer standing now (a change of mind before the line came); after
	-- a pass it is only kept, for a later main or off-spec
	local cur = o.mine[p.item]
	local r = cur and (cur.r == "main" or cur.r == "os") and cur.r
	if r then LS.Answer(p.item, r, tonumber(v), cur.n, tonumber(hi))
	else firstRoll(o, p.item, me(), "main", tonumber(v), tonumber(hi)); saveOffer(); ns.Fire("LM_LOOT_SESSION") end
end)

------------------------------------------------------------------ hearing the group
local ev = CreateFrame("Frame")
ev:RegisterEvent("CHAT_MSG_ADDON")
ev:SetScript("OnEvent", function(_, _, prefix, text, channel, sender)
	if prefix ~= C.PREFIX or not ns.db then return end
	if issecretvalue and (issecretvalue(text) or issecretvalue(channel) or issecretvalue(sender)) then return end
	if channel ~= "PARTY" and channel ~= "RAID" and channel ~= "WHISPER" then return end
	local kind, f = C.Decode(text)
	if not kind or (kind ~= "ls" and kind ~= "lb" and kind ~= "lw" and kind ~= "lc" and kind ~= "ld" and kind ~= "lv" and kind ~= "lq" and kind ~= "lqv" and kind ~= "lsp") then return end
	local name = ns.ShortName(sender)
	if name == me() then return end
	local inGroup = false
	for _, g in ipairs(ns.LootRaid.GroupNames()) do if g == name then inGroup = true; break end end
	if not R.IsGuildmate(name) and not (inGroup and ns.LootRaid.Rules().scope == "raid") then return end   -- the rules may let the whole raid in
	if kind == "lb" then   -- an answer to my session
		local s = LS.session
		if not s or f.s ~= s.id then return end
		if s.deadline and nowS() > s.deadline + 3 then
			if f.r == "bid" then send("ld", { s = s.id, i = f.i, ok = 0, y = "late" }, name) end
			return   -- late: not counted (the rules said so)
		end
		if f.r == "bid" then
			local ok, why = LS.JudgeBid(name, f.i, f.v)
			if not ok then send("ld", { s = s.id, i = f.i, ok = 0, y = why }, name); return end
		end
		local fv, fm = tonumber(f.v) or 0, tonumber(f.m)
		local v, m, ok = firstRoll(s, f.i, name, f.r, fv, fm, function() return verify(s, f.i, name, fv, fm) end)
		s.responses[f.i] = s.responses[f.i] or {}
		s.responses[f.i][name] = { r = f.r, v = v, n = f.n, m = m, t = GetTime(), ok = ok }
		if f.r == "bid" then send("ld", { s = s.id, i = f.i, ok = 1 }, name); tellOutbid(f.i, name) end
		LS.NoteTie(f.i)
		saveSession(); scheduleRelay(f.i)
		ns.Fire("LM_LOOT_SESSION")
	elseif kind == "lv" then   -- a council member's vote on my session
		local s = LS.session
		if s and f.s == s.id then LS.Vote(name, f.i, ns.ShortName(f.to)) end
	elseif kind == "lq" then   -- the master's relay: the answers and the tally of an item
		local c = LS.council
		if c and f.s == c.id then
			local answers, votes = {}, {}
			for who, r, v, m in tostring(f.r or ""):gmatch("([^:;]+):([^:;]+):([^:;]+):([^:;]+)") do answers[who] = { r = r, v = tonumber(v) or 0, m = tonumber(m) or 0 } end
			for who, cnt in tostring(f.v or ""):gmatch("([^:;]+):(%d+)") do votes[who] = tonumber(cnt) end
			c.answers[f.i], c.votes[f.i] = answers, votes
			applyMarks(c, f.i)
			ns.Fire("LM_LOOT_SESSION")
		end
	elseif kind == "lqv" then   -- the master's marks on those answers
		local c = LS.council
		if c and f.s == c.id and name == c.from then
			local marks = {}
			for who, ok, x, tb in tostring(f.u or ""):gmatch("([^:;]+):(%d):(%d+):([%d/]*)") do
				local rolls = {}
				for n in tb:gmatch("%d+") do rolls[#rolls + 1] = tonumber(n) end
				marks[who] = { ok = ok == "1", x = tonumber(x), tb = rolls }
			end
			c.marks = c.marks or {}
			c.marks[f.i] = marks
			applyMarks(c, f.i)
			ns.Fire("LM_LOOT_SESSION")
		end
	elseif kind == "ld" then   -- the master's word on my bid
		local o = LS.offer
		if o and f.s == o.id and o.mine[f.i] then o.mine[f.i].ack = { ok = tonumber(f.ok) or 0, y = f.y }; saveOffer(); ns.Fire("LM_LOOT_SESSION") end
	elseif kind == "ls" then onSession(f, name)
	elseif kind == "lsp" then   -- the master's prices: only from whoever runs that session (when its ls came first)
		local o = LS.offer
		if o and o.id == f.s and o.from ~= name then return end
		notePrices(f.s, f.p, name)
		if o and o.id == f.s then o.prices = o.prices or {}; for item, p in pairs(heardFrom(f.s, name)) do o.prices[item] = p end; saveOffer(); ns.Fire("LM_LOOT_SESSION") end
	elseif kind == "lw" then
		local o = LS.offer
		if o and f.s == o.id then o.given[f.i] = f.to; saveOffer(); ns.Fire("LM_LOOT_SESSION") end
	elseif kind == "lc" then
		local o = LS.offer
		if o and f.s == o.id then LS.offer = nil; saveOffer(); ns.Fire("LM_LOOT_SESSION") end
		if LS.council and LS.council.id == f.s then LS.council = nil; ns.Fire("LM_LOOT_COUNCIL") end
	end
end)
