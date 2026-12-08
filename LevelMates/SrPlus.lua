-- SrPlus.lua: SR+, the soft reserve with a bonus for constancy (spec 2026-12-07, block 3): each time someone reserves
-- the same item and does not get it, their roll for it gets a bonus. Every rule is an officer's setting with a
-- default: on or off, the bonus per time, its cap, what counts as a time (a week from EPGP's reset, or a round of
-- reserves), what breaks the count (switching to another item, a raid without it, or nothing) and how many absences
-- in a row it allows, whether rolling spends it, and how a tie on the total goes. The bonus is worked out from synced
-- records, never stored, so every client with the same records says the same number.
-- Records, board records synced by guild outside instances and held inside:
--   lsr: the settings (id "rules"), officers only.
--   lrh: someone's reserve of an item in a period, as it stood at the round's lock: n (the name), i (the item; 0: in
--        the group then, nothing reserved), pd (the period: "w" .. a week's start, or "r" .. the round's opening), rd
--        (the round's opening: a week may hold several rounds, and only a person's first one counts). Written by
--        officers' clients once a round (only when missing); its id comes from the name, the item, the period and,
--        in a week, the round, and any officer may write the same one again, so two officers end with one copy. It
--        lives as long as an award (180 days), so a bonus never outlives the award that reset it.
--   llk: the round's lock (decision 2): at (when it locked, the earliest time an officer's client knows) and r (the
--        round's opening, which the id comes from). Written by the first officer's client that locks the round; any
--        officer may replace it only with an earlier time, so every copy ends on the earliest lock.
--   lsu, lsw: a roll with the bonus, a win (below).
-- Nothing is added to lr, lrl, lro, la or the session's messages (older clients would refuse them whole): older
-- clients see the reserves as before and roll without a bonus. Nothing here sends chat or whispers.
local _, ns = ...
local SP = {}
ns.SrPlus = SP
local L, C, R, S, LT = ns.L, ns.Comm, ns.Roster, ns.Sync, ns.Loot
SP.LIFE = 365 * 86400

local function me() return ns.Me() end
local function officer(name) return R.IsOfficer(name) or (name == me() and R.IAmOfficer()) end
local function changed() ns.Fire("LM_LOOT_CHANGED") end

SP.HISTORY_LIFE = LT.AWARD_LIFE
SP.PERIODS, SP.MISSES, SP.TIES = { "week", "round" }, { "switch", "lose", "keep" }, { "reroll", "bonus" }
local function oneOf(list, v) for _, x in ipairs(list) do if x == v then return v end end end
-- (on, bp the bonus per time, cap, per, miss, gr the absences allowed, sp spent by rolling, tie: never e, v, id or o,
-- which travel beside the data)
S.Define("lsr", { class = "board", group = true, life = SP.LIFE, writerOwns = true,
	fields = { on = C.V.int(0, 1), bp = C.V.int(1, 100), cap = C.V.int(0, 500), per = C.V.oneOf("week", "round"), miss = C.V.oneOf("switch", "lose", "keep"),
		gr = C.V.int(0, 20), sp = C.V.int(0, 1), tie = C.V.oneOf("reroll", "bonus") },
	accept = function(f, owner) return R.IsOfficer(owner) end,
	may = function(rec, who) return officer(who) end,
	onChange = changed })
-- A history entry's id: from the name, the item and the period, the same on every client (h + 16 hex).
-- rd, the round, only for a week (a round's period is its round already).
function SP.HistoryId(name, item, pd, rd)
	local key = tostring(name) .. ":" .. string.format("%d", tonumber(item) or 0) .. ":" .. tostring(pd)
	if rd and tostring(pd):sub(1, 1) == "w" then key = key .. ":" .. string.format("%d", tonumber(rd) or 0) end
	return "h" .. S.OwnerRecordId(key)
end
S.Define("lrh", { class = "board", group = true, life = SP.HISTORY_LIFE, relayMax = 5000,   -- half a year of raids: whoever joins late still works out the same bonus
	fields = { n = C.V.text(48), i = C.V.int(0, 999999), pd = C.V.word(16), rd = C.V.int(0, 4000000000) }, required = { "n", "i", "pd" },
	accept = function(f, owner) return officer(owner) and f.id == SP.HistoryId(f.n, f.i, f.pd, f.rd) end,
	-- any officer's newer copy replaces another's: only a copy of the same entry (f, the new data: the same name,
	-- item and period), so two officers writing it end with one copy on every client
	may = function(rec, who, f)
		return rec.o == who or (officer(who) and f ~= nil and rec.d ~= nil and f.n == rec.d.n and tonumber(f.i) == rec.d.i and f.pd == rec.d.pd and tonumber(f.rd) == rec.d.rd)
	end,
	onChange = changed })

-- The lock's id: from the round's opening (k + 16 hex), the same on every client.
function SP.LockId(round) return "k" .. S.OwnerRecordId("r" .. string.format("%d", tonumber(round) or 0)) end
-- An officer's client keeps the earliest lock it hears of: a copy with an earlier time but an older revision would
-- be refused by the newer-wins rule, so its time is written again here (a newer revision), and every client then
-- takes it. Called from llk's accept, before the record layer compares revisions.
local function heardLock(f)
	if not officer(me()) then return end
	local rec = S.Get("llk", f.id)
	if rec and rec.d.at > f.at and rec.v >= f.v then S.Put("llk", f.id, { at = f.at, r = f.r }) end
end
S.Define("llk", { class = "board", group = true, life = LT.RESERVE_LIFE, relayMax = 20,
	fields = { at = C.V.int(0, 4000000000), r = C.V.int(0, 4000000000) }, required = { "at", "r" },
	accept = function(f, owner)
		if not (officer(owner) and f.id == SP.LockId(f.r)) then return false end
		heardLock(f)
		return true
	end,
	-- only the same round's lock, at the same time or earlier: the copies converge on the earliest lock
	may = function(rec, who, f) return officer(who) and f ~= nil and rec.d ~= nil and tonumber(f.r) == rec.d.r and tonumber(f.at) <= rec.d.at end,
	onChange = changed })

------------------------------------------------------------------ the rules
-- on, bonus (per time, 1-100), cap (0: none, up to 500), per ("week" or "round"), miss ("switch", "lose" or "keep"),
-- grace (absences in a row allowed, 0-20), spend (rolling with it spends it), tie ("reroll" or "bonus")
function SP.Rules()
	local rec = S.Get("lsr", "rules")
	local d = rec and rec.d or {}
	return { on = d.on == 1, bonus = d.bp or 10, cap = d.cap or 50, per = d.per or "week", miss = d.miss or "switch", grace = d.gr or 3, spend = d.sp == 1,
		tie = d.tie or "reroll" }
end
local function clamp(v, lo, hi)
	v = tonumber(v)
	if not v then return nil end
	return math.max(lo, math.min(hi, math.floor(v)))
end
-- Officers only. Any of the eight; an unknown value keeps what was there. Nothing changed: nothing written (true).
function SP.SetRules(r)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false end
	r = r or {}
	local old, cur = SP.Rules(), SP.Rules()
	if r.on ~= nil then cur.on = (r.on == true or r.on == 1) end
	cur.bonus = clamp(r.bonus, 1, 100) or cur.bonus
	cur.cap = clamp(r.cap, 0, 500) or cur.cap
	cur.per = oneOf(SP.PERIODS, r.per) or cur.per
	cur.miss = oneOf(SP.MISSES, r.miss) or cur.miss
	cur.grace = clamp(r.grace, 0, 20) or cur.grace
	if r.spend ~= nil then cur.spend = (r.spend == true or r.spend == 1) end
	cur.tie = oneOf(SP.TIES, r.tie) or cur.tie
	local same = true
	for k, v in pairs(cur) do if old[k] ~= v then same = false end end
	if same then return true end
	return S.Put("lsr", "rules", { on = cur.on and 1 or 0, bp = cur.bonus, cap = cur.cap, per = cur.per, miss = cur.miss, gr = cur.grace, sp = cur.spend and 1 or 0,
		tie = cur.tie }) and true or false
end
-- SR+ is with a roll or the council, never with DKP or EPGP (out of the spec's scope): on, in one of those modes.
local function srMode(mode) return mode == "council" or mode == "roll" end
function SP.Active() return SP.Rules().on and srMode(ns.LootRaid.Rules().mode) end
-- Does SR+ decide this item in a session of this mode: on, a roll or council session, and someone reserved it.
function SP.Applies(mode, item)
	return SP.Rules().on and srMode(mode) and #SP.Reservers(item) > 0
end

------------------------------------------------------------------ words
-- SR+ in sentences, for the rules' summary: the bonus and its cap, what a time is, what breaks the count and the
-- absences allowed, spending, a tie; "" when off.
function SP.RulesText()
	local r = SP.Rules()
	if not r.on then return "" end
	local out = { r.cap > 0 and string.format(L.SRP_RULE_ON, r.bonus, r.cap) or string.format(L.SRP_RULE_ON_NOCAP, r.bonus) }
	out[2] = r.per == "round" and L.SRP_RULE_round or string.format(L.SRP_RULE_week, ns.Epgp.ResetText())
	out[3] = L["SRP_RULE_" .. r.miss]
	if r.miss ~= "keep" then out[#out + 1] = r.grace > 0 and string.format(L.SRP_RULE_GRACE, r.grace) or L.SRP_RULE_NOGRACE end
	if r.spend then out[#out + 1] = L.SRP_RULE_SPEND end
	out[#out + 1] = L["SRP_RULE_TIE_" .. r.tie]
	return table.concat(out, "\n")
end

------------------------------------------------------------------ who counts as a reserver
-- When the open round locked (decision 2): the earliest of the shared lock (llk) and the moment this client saw it
-- lock (a member's client cannot write llk; an officer's may not have it yet inside an instance); nil while the round
-- is open and unlocked, or without a round.
function SP.LockAt()
	local round = S.Get("lro", "round")
	if not (round and round.d.on == 1) then return nil end
	local rec = S.Get("llk", SP.LockId(round.v))
	local at = rec and rec.d.r == round.v and rec.d.at or nil
	local seen = ns.char and ns.char.srSeen
	if seen and seen.r == round.v and (not at or seen.at < at) then at = seen.at end
	return at
end
-- Does a reserve (LT.Reserves' { name, i, t, over }) count for SR+: within its person's limit and made by the lock
-- (every reserve counts until the round locks). at: the lock (default: the open round's). A later reserve still shows
-- as a reserve, with no SR+ priority and no bonus.
function SP.Counts(r, at)
	if at == nil then at = SP.LockAt() end
	return not r.over and (not at or (r.t or 0) <= at)
end
-- Who SR+ counts as reserving item, by name: what the window, the card, the spending and the history go by.
function SP.Reservers(item)
	item = tonumber(item)
	local at, names = SP.LockAt(), {}
	for _, r in ipairs(LT.Reserves()) do if r.i == item and SP.Counts(r, at) then names[#names + 1] = r.name end end
	table.sort(names)
	return names
end
-- Did name reserve item this round (counted or not), and does it count.
function SP.ReserveOf(name, item)
	item = tonumber(item)
	for _, r in ipairs(LT.Reserves()) do if r.name == name and r.i == item then return true, SP.Counts(r) end end
	return false, false
end

------------------------------------------------------------------ the history, at the round's lock
-- The open round's period, as the rules count it now: "w" .. the start of the week it opened in (EPGP's reset,
-- EP.WeekStart), or "r" .. its opening (the round record's revision: the same on every client, new with every round);
-- nil without an open round.
function SP.Period()
	local rec = S.Get("lro", "round")
	if not (rec and rec.d.on == 1) then return nil end
	if SP.Rules().per == "round" then return "r" .. rec.v end
	return "w" .. ns.Epgp.WeekStart(rec.v)
end
-- The round's lock (decision 2): the first loot session opened while it is open (mine as the master, or one I hear
-- in the group), or an officer closing it, whichever comes first. Every client notes when it saw it (SP.LockAt); an
-- officer's client also shares it (llk, the earliest it knows: an officer who joins after the first loot and has the
-- lock goes by its time, not now) and writes the round's history, once: for each member of my group, each reserve
-- that counts (SP.Counts: within the limit, made by the lock), or item 0 with none (there, nothing reserved). Nobody
-- outside my group gets an entry, and a lock outside a group (a close away from the raid) writes none. Reserving and
-- taking back before it write nothing, and nothing more is written for that round after it. Each entry only when
-- missing (several officers write the same ids). Returns how many were written, or false.
function SP.Lock()
	if not (SP.Active() and LT.ReservesOpen()) then return false end
	local c = ns.char or {}
	local round = S.Get("lro", "round").v
	if not (c.srSeen and c.srSeen.r == round) then c.srSeen = { r = round, at = GetServerTime() } end
	if not officer(me()) or c.srLocked == round then return false end
	c.srLocked = round
	local at = SP.LockAt()
	local lock = S.Get("llk", SP.LockId(round))
	if not lock or at < lock.d.at then S.Put("llk", SP.LockId(round), { at = at, r = round }) end
	local ok, grouped = pcall(IsInGroup)
	if not (ok and ns.Plain(grouped)) then return 0 end
	local pd = SP.Period()
	local n, has, here = 0, {}, {}
	local function put(name, item)
		local id = SP.HistoryId(name, item, pd, round)
		if not S.Get("lrh", id) and S.Put("lrh", id, { n = name, i = item, pd = pd, rd = round }) then n = n + 1 end
	end
	for _, name in ipairs(ns.LootRaid.GroupNames()) do here[name] = true end
	for _, r in ipairs(LT.Reserves()) do
		if here[r.name] and SP.Counts(r, at) then put(r.name, r.i); has[r.name] = true end
	end
	for name in pairs(here) do if not has[name] then put(name, 0) end end
	return n
end

------------------------------------------------------------------ rolls with the bonus
-- lsu: someone rolled with their bonus for an item in a session (decision 3, spend): n, i, s (the session's id), at
-- (when). Written by the master's client when the item is given, for each reserver who rolled 100; its id comes from
-- the name, the item and the session (u + 16 hex), any officer may write the same one again; officers only; it lives
-- as long as an award. Written whatever the rules say, so turning spending on later counts the rolls already made.
function SP.UseId(name, item, session) return "u" .. S.OwnerRecordId(tostring(name) .. ":" .. string.format("%d", tonumber(item) or 0) .. ":" .. tostring(session)) end
S.Define("lsu", { class = "board", group = true, life = SP.HISTORY_LIFE, relayMax = 2000,
	fields = { n = C.V.text(48), i = C.V.int(1, 999999), s = C.V.word(16), at = C.V.int(0, 4000000000) }, required = { "n", "i", "s", "at" },
	accept = function(f, owner) return officer(owner) and f.id == SP.UseId(f.n, f.i, f.s) end,
	may = function(rec, who, f)
		return rec.o == who or (officer(who) and f ~= nil and rec.d ~= nil and f.n == rec.d.n and tonumber(f.i) == rec.d.i and f.s == rec.d.s)
	end,
	onChange = changed })
-- Officers: name rolled with the bonus for item in session; once (only when missing).
function SP.Spend(name, item, session)
	if not officer(me()) then return false end
	local id = SP.UseId(name, item, session)
	if S.Get("lsu", id) then return true end
	return S.Put("lsu", id, { n = name, i = tonumber(item), s = session, at = GetServerTime() }) and true or false
end

------------------------------------------------------------------ wins
-- lsw: name won item by an award (decision 3): n, i, a (the award's id), at (when), x (1: the award was cancelled
-- or corrected, so it resets nothing). An award (la) is relayed to newcomers only among the newest 500, so the reset
-- has its own record, kept as long as the history. Written by an officer's client at LT.Award to someone with SR+
-- history for the item or who reserved it (it counts), whatever the rules say; its id comes from the name, the item
-- and the award (w + 16 hex), any officer may write the same one again. Cancelling or correcting the award writes it
-- again with x = 1 (even on a client that lacked it), and a copy without x never undoes that.
function SP.WonId(name, item, award) return "w" .. S.OwnerRecordId(tostring(name) .. ":" .. string.format("%d", tonumber(item) or 0) .. ":" .. tostring(award)) end
S.Define("lsw", { class = "board", group = true, life = SP.HISTORY_LIFE, relayMax = 2000,
	fields = { n = C.V.text(48), i = C.V.int(1, 999999), a = C.V.word(24), at = C.V.int(0, 4000000000), x = C.V.int(0, 1) }, required = { "n", "i", "a", "at" },
	accept = function(f, owner) return officer(owner) and f.id == SP.WonId(f.n, f.i, f.a) end,
	may = function(rec, who, f)
		if f ~= nil and rec.d ~= nil and rec.d.x == 1 and tonumber(f.x) ~= 1 then return false end   -- withdrawn stays withdrawn
		return rec.o == who or (officer(who) and f ~= nil and rec.d ~= nil and f.n == rec.d.n and tonumber(f.i) == rec.d.i and f.a == rec.d.a)
	end,
	onChange = changed })
-- Could an award of item to name reset an SR+ bonus: any history of theirs for it, or a reserve of it that counts.
local function eligible(name, item)
	for _, rec in ipairs(S.List("lrh")) do if rec.d.n == name and rec.d.i == item then return true end end
	local _, counts = SP.ReserveOf(name, item)
	return counts
end
-- Officers, from LT.Award: the award (id) of item to name, once (only when missing).
function SP.Won(name, item, award)
	item = tonumber(item)
	if not (officer(me()) and name and item and award and eligible(name, item)) then return false end
	local id = SP.WonId(name, item, award)
	if S.Get("lsw", id) then return true end
	return S.Put("lsw", id, { n = name, i = item, a = award, at = GetServerTime() }) and true or false
end
-- Officers, from LT.Cancel and LT.Correct: that award no longer resets the bonus. at: the award's moment.
function SP.Unwon(name, item, award, at)
	item = tonumber(item)
	if not (officer(me()) and name and item and award) then return false end
	local id = SP.WonId(name, item, award)
	local rec = S.Get("lsw", id)
	if not rec and not eligible(name, item) then return false end
	if rec and rec.d.x == 1 then return true end
	return S.Put("lsw", id, { n = name, i = item, a = award, at = rec and rec.d.at or at or GetServerTime(), x = 1 }) and true or false
end

------------------------------------------------------------------ the bonus
-- The bonus is asked for often (every reserve row, every candidate, every tooltip): what it is worked out from is
-- read once and kept, and each answer too, until a loot record changes (LM_LOOT_CHANGED, heard before anyone else
-- reads), the guild changes, or a minute passes (weeks and the history's life move with the clock).
local cache = {}
local function fresh()
	local key = tostring(ns.GuildKey()) .. ":" .. math.floor(GetServerTime() / 60)
	if cache.key ~= key then cache = { key = key, index = {}, bonus = {} } end
	return cache
end
ns.OnFirst("LM_LOOT_CHANGED", function() cache = {} end)
-- When each person last got each item: the latest of their live awards (la neither cancelled nor corrected) and their
-- wins (lsw not withdrawn, whose award, when here, is still live); and when they last rolled with the bonus for it:
-- { award = { [name\0item] = at }, use = { … } }.
local function lasts()
	local c = fresh()
	if c.lasts then return c.lasts end
	local award, use = {}, {}
	local function note(t, key, at) if at > (t[key] or -1) then t[key] = at end end
	for _, rec in ipairs(S.List("la")) do
		local d = rec.d
		if d.s ~= "x" and d.s ~= "c" then note(award, tostring(d.to) .. "\0" .. d.i, d.at or 0) end
	end
	for _, rec in ipairs(S.List("lsw")) do
		local d = rec.d
		local la = S.Get("la", d.a)
		if d.x ~= 1 and not (la and (la.d.s == "x" or la.d.s == "c")) then note(award, d.n .. "\0" .. d.i, d.at) end
	end
	for _, rec in ipairs(S.List("lsu")) do note(use, rec.d.n .. "\0" .. rec.d.i, rec.d.at) end
	c.lasts = { award = award, use = use }
	return c.lasts
end
-- The history of one kind ("w" or "r") as it counts now: every past period with any entry (a raid), newest first,
-- and each person's entries; in a week, only those of the first round the person was locked in.
local function history(kind, open, now)
	local c = fresh()
	local key = kind .. ":" .. tostring(open)
	if c.index[key] then return c.index[key] end
	local periods, seen, byName, first = {}, {}, {}, {}
	local list = S.List("lrh")
	if kind == "w" then
		for _, rec in ipairs(list) do
			local d = rec.d
			local k = d.n .. "\0" .. d.pd
			if first[k] == nil or (d.rd or 0) < first[k] then first[k] = d.rd or 0 end
		end
	end
	for _, rec in ipairs(list) do
		local d = rec.d
		local t = d.pd:sub(1, 1) == kind and tonumber(d.pd:sub(2))
		if t and d.pd ~= open and (kind == "r" or t + 604800 <= now) then
			if not seen[t] then seen[t] = true; periods[#periods + 1] = t end
			if kind == "r" or (d.rd or 0) == first[d.n .. "\0" .. d.pd] then
				byName[d.n] = byName[d.n] or {}
				table.insert(byName[d.n], { t = t, i = d.i })
			end
		end
	end
	table.sort(periods, function(a, b) return a > b end)
	c.index[key] = { periods = periods, byName = byName }
	return c.index[key]
end
-- name's bonus for item, worked out from the history (decision 3). The periods that count: of the rules' kind, past (a
-- week that started a week ago or more; every round but the open one), younger than an award's life, begun after name
-- last got item and, when rolling spends it, after name last rolled with it. Of those with any entry (a raid), newest
-- first: keep counts every one with item; switch counts them until one where name reserved another item instead;
-- lose until one where name was there (any entry, item 0 too) without item; with switch and lose, more than grace
-- periods in a row with no entry of name's (away) also end it. In a week with several rounds, only name's entries of
-- the first round they were locked in count (one set of items per person per week; an entry without a round counts
-- as the first). Bonus per time × times, up to the cap (0: none). The same on every client with the same records. r:
-- the rules (default: the saved ones).
function SP.Bonus(name, item, r)
	r = r or SP.Rules()
	item = tonumber(item)
	if not (r.on and name and item) then return 0 end
	local c = fresh()
	local memo = table.concat({ name, item, r.bonus, r.cap, r.per, r.miss, r.grace, tostring(r.spend) }, "\0")
	if c.bonus[memo] then return c.bonus[memo] end
	local kind = r.per == "round" and "r" or "w"
	local now, open = GetServerTime(), kind == "r" and SP.Period() or nil
	local last, key = lasts(), name .. "\0" .. item
	local since = math.max(last.award[key] or -1, now - SP.HISTORY_LIFE)
	if r.spend then since = math.max(since, last.use[key] or -1) end
	local h = history(kind, open, now)
	local mine, other, there = {}, {}, {}
	for _, e in ipairs(h.byName[name] or {}) do
		if e.t > since then
			there[e.t] = true
			if e.i == item then mine[e.t] = true elseif e.i ~= 0 then other[e.t] = true end
		end
	end
	local times = 0
	if r.miss == "keep" then
		for _ in pairs(mine) do times = times + 1 end
	else
		local away = 0
		for _, t in ipairs(h.periods) do
			if t <= since then break end
			if mine[t] then times = times + 1; away = 0
			elseif there[t] then
				if r.miss == "lose" or other[t] then break end
				away = 0
			else
				away = away + 1
				if away > r.grace then break end
			end
		end
	end
	local bonus = r.bonus * times
	if r.cap > 0 then bonus = math.min(r.cap, bonus) end
	c.bonus[memo] = bonus
	return bonus
end

------------------------------------------------------------------ the master's order
-- The master's list for an item SR+ decides (decision 4): those who reserved it and rolled /roll 100 first: the rolls
-- the master saw before those it did not, then by roll + bonus, most first; a tie on the total goes, with tie
-- "bonus", to the higher bonus, then the higher roll; with "reroll" the tied roll again in chat: ties (the session's
-- tie record, LootSession.NoteTie: { round, tb = { [name] = { roll of round 1, of round 2… } } }) orders them by those
-- rolls, round by round; while one of them lacks a round's roll, or their rolls are equal too, they stay marked (no
-- winner is picked; the master still gives with a click), listed by roll; then the name. Then those who reserved it
-- without such a roll, by name; then everyone else as the session's mode ranks them (LootSession.RankOf); passes last.
-- Sorts list ({ name }) in place and gives a reserver's entry srplus = { roll, bonus, total, ok, tied, tb }: the bonus
-- worked out here, by the master, whatever a card showed. Returns the info and the names tied at the top (or nil).
-- The tie-break rolls, round by round: -1, 0 or 1 when a is ahead, undecided (a round's roll missing on either side,
-- or all equal) or behind.
local function decided(a, b)
	for k = 1, math.max(#a, #b) do
		local p, q = a[k], b[k]
		if not (p and q) then return 0 end
		if p ~= q then return p > q and -1 or 1 end
	end
	return 0
end
-- For sorting only: a missing roll counts as below any (a total order, which the undecided above is not).
local function before(a, b)
	for k = 1, math.max(#a, #b) do
		local p, q = a[k] or -1, b[k] or -1
		if p ~= q then return p > q end
	end
	return false
end
function SP.Order(list, answerOf, item, ties)
	local LS = ns.LootSession
	local reserved = {}
	for _, n in ipairs(SP.Reservers(item)) do reserved[n] = true end
	local byBonus = SP.Rules().tie == "bonus"
	local info = {}
	for _, c in ipairs(list) do
		local a = answerOf(c.name)
		local rank, v = LS.RankOf(a)
		local x = { rank = rank, v = v, group = 3 }
		if a and a.r == "pass" then x.group = 4
		elseif reserved[c.name] then
			x.roll = a and a.r == "roll" and (a.m or 100) == 100 and (a.v or 0) or nil
			x.group, x.bonus = x.roll and 1 or 2, SP.Bonus(c.name, item)
			x.total, x.ok = x.roll and x.roll + x.bonus, a and a.ok ~= false
			x.tb = not byBonus and x.roll and ties and ties.tb and ties.tb[c.name] or nil
		end
		info[c.name] = x
		c.srplus = x.bonus and x or nil
	end
	local none = {}
	table.sort(list, function(a, b)
		local x, y = info[a.name], info[b.name]
		if x.group ~= y.group then return x.group < y.group end
		if x.group == 1 then
			if x.ok ~= y.ok then return x.ok end
			if x.total ~= y.total then return x.total > y.total end
			if byBonus and x.bonus ~= y.bonus then return x.bonus > y.bonus end
			if not byBonus and (x.tb or y.tb) then
				local p, q = x.tb or none, y.tb or none
				if before(p, q) then return true elseif before(q, p) then return false end
			end
			if x.roll ~= y.roll then return x.roll > y.roll end
		elseif x.group == 3 then
			if x.rank ~= y.rank then return x.rank < y.rank end
			if x.v ~= y.v then return x.v > y.v end
		end
		return a.name < b.name
	end)
	local top, tied = list[1] and info[list[1].name], nil
	if not byBonus and top and top.group == 1 then
		-- the top's equals on the total that its tie-break rolls have not beaten
		local names = {}
		for _, c in ipairs(list) do
			local x = info[c.name]
			if x.group == 1 and x.ok == top.ok and x.total == top.total and (x == top or decided(top.tb or none, x.tb or none) ~= -1) then names[#names + 1] = c.name end
		end
		if #names > 1 then
			tied = names
			for _, n in ipairs(names) do info[n].tied = true end
		end
	end
	return info, tied
end
-- What the master's window says of a reserver: "63 + 20 = 83" with a roll ("63?" when the master did not see it,
-- "tie-break: 55" with the tied's rolls in chat, and "tie" while tied at the top), else the answer's words and
-- "+20 SR+".
function SP.Words(x, words)
	if x.roll then
		local text = string.format(L.SRP_TOTAL, tostring(x.roll) .. (x.ok and "" or "?"), x.bonus, x.total)
		if x.tb and #x.tb > 0 then text = text .. " · " .. string.format(L.SRP_TIEBREAK, table.concat(x.tb, ", ")) end
		return x.tied and (text .. " · " .. L.SRP_TIED) or text
	end
	local plus = string.format(L.SRP_PLUS, x.bonus)
	return (words and words ~= "") and (words .. " · " .. plus) or plus
end
-- When item is given in session s (decision 3, spend; LootSession.Awarded, from a click or the master loot's
-- hand-over): each reserver of item that counts who answered with a /roll 100 has rolled with their bonus (lsu),
-- verified or not (an unverified roll still took its chance). Needs an officer's client: the master's, which a session
-- always is (the master's window opens only for officers). Returns how many were written.
function SP.SpendRolls(item, s)
	item = tonumber(item)
	if not (s and item and SP.Applies(s.mode, item)) then return 0 end
	local n = 0
	for _, name in ipairs(SP.Reservers(item)) do
		local a = s.responses[item] and s.responses[item][name]
		if a and a.r == "roll" and (a.m or 100) == 100 and SP.Spend(name, item, s.id) then n = n + 1 end
	end
	return n
end

------------------------------------------------------------------ the item's tooltip
-- Anywhere in the game, while SR+ is active: "Your SR+ bonus: +20" on an item I have a bonus for; not on one I
-- reserved this round past the lock or the limit (it adds nothing tonight).
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
		if not ns.db or (tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip) or type(data) ~= "table" or not data.id or not SP.Active() then return end
		local reserved, counts = SP.ReserveOf(me(), data.id)
		if reserved and not counts then return end
		local bonus = SP.Bonus(me(), data.id)
		if bonus > 0 then tooltip:AddLine(string.format(L.SRP_TOOLTIP, bonus), 0.4, 1, 0.4) end
	end)
end
