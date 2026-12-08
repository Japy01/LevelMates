-- SuicideKings.lua: Suicide Kings (SK), a fifth way to share raid loot (spec 2026-12-08, block 4): an ordered list of
-- the raiders; whoever answers for an item and stands highest on the list gets it and drops to the bottom. Every rule
-- is an officer's setting with a default: one list or two (main and off-spec, each with its own order), the winner drops
-- to the bottom of the whole list or only past those present (the absent keep their place), newcomers enter at the
-- bottom or at a seeded random place, and whoever is seen in a raid and is not on the list enters by themselves.
-- Records, board records synced by guild outside instances and held inside:
--   lsko: the settings (id "rules"), officers only, and on, the mode itself (kept out of lru.md as EPGP's lre.on is:
--         older clients refuse a record with a value they do not know). EPGP and SK are never both the mode: choosing
--         one turns the other off, and should two officers' choices cross, the newer record wins (LootRaid.Rules).
--   lsk:  a move of the list, append-only, written by officers, kept a year: add (someone enters: both lists, at the
--         bottom or, r = 1, at a place seeded from the name, the list and the move's id), del (someone leaves both
--         lists), move (to place p in list l), win (n won item i by award a: to the bottom of list l, or, with s the
--         names present then, only past them; x = 1 when the award was cancelled or corrected) and reset (list l in the
--         order s, which travels in m records numbered q of a group g when it does not fit in one). Every client
--         replays them in the same order (at, the move's time, then its id), so no version of the list overwrites
--         another. A win's id comes from its award and a reset part's from its group and number, so any officer may
--         write the same one again; a withdrawn win stays withdrawn (an officer's client that hears a withdrawal older
--         than the win it holds writes it again, newer).
-- Data fields are never named id, v, e or o (they travel beside the data). Nothing here sends chat or whispers.
local _, ns = ...
local K = {}
ns.SuicideKings = K
local L, C, R, S = ns.L, ns.Comm, ns.Roster, ns.Sync
K.LIFE = 365 * 86400
K.PART = 400        -- letters of names a reset record carries
K.PRESENT_MAX = 1000   -- letters of names present a win carries (a full raid of long names fits)
K.LISTS, K.DROPS, K.NEWCOMERS = { "one", "two" }, { "all", "present" }, { "bottom", "random" }
K.RESETS = { "alpha", "random", "current" }

local function me() return ns.Me() end
local function officer(name) return R.IsOfficer(name) or (name == me() and R.IAmOfficer()) end
local function oneOf(list, v) for _, x in ipairs(list) do if x == v then return v end end end
local cache, cacheGuild   -- the lists, replayed; dropped whenever a move or a setting changes
local function changed() cache = nil; ns.Fire("LM_LOOT_CHANGED") end
-- A move arrived or was written: the lists are replayed on the next read. Another officer's automatic snapshot heard
-- live (its group starts with y) is told to the officers once.
K.BURST = 0.5   -- seconds a catch-up's changes are gathered into one
local burst = false
local function onMove(rec, _, how)
	if how == "live" and rec and rec.d and rec.d.k == "reset" and rec.d.q == 1 and tostring(rec.d.g):sub(1, 1) == "y" and officer(me()) then
		ns.Notice(L.SK_SNAPSHOT_HEARD, rec.o or "?")
	end
	if how == "catchup" then   -- a catch-up's burst: the lists drop now (read lazily), the views hear it once
		cache = nil
		if not burst then burst = true; C_Timer.After(K.BURST, function() burst = false; changed() end) end
		return
	end
	changed()
end
function K.Invalidate() cache = nil end

S.Define("lsko", { class = "board", group = true, life = K.LIFE, writerOwns = true,
	fields = { on = C.V.int(0, 1), ls = C.V.oneOf("one", "two"), dr = C.V.oneOf("all", "present"), nw = C.V.oneOf("bottom", "random"), au = C.V.int(0, 1) },
	accept = function(f, owner) return R.IsOfficer(owner) end,
	may = function(rec, who) return officer(who) end,
	onChange = changed })

-- The deterministic ids: a win from its award, a reset record from its group and number, an automatic entry from the
-- name and the move that last took them off the list (so someone removed and seen again enters again).
function K.WinId(award) return "w" .. S.OwnerRecordId("skwin:" .. tostring(award)) end
function K.PartId(group, q) return "p" .. S.OwnerRecordId(tostring(group) .. ":" .. string.format("%d", tonumber(q) or 0)) end
function K.AutoId(name, gen) return "n" .. S.OwnerRecordId("skadd:" .. tostring(name) .. ":" .. tostring(gen or "0")) end
local KINDS_NEED = { add = { "n" }, del = { "n" }, move = { "n", "l", "p" }, win = { "n", "l", "a" }, reset = { "l", "g", "q", "m" } }
local function shaped(f)
	for _, k in ipairs(KINDS_NEED[f.k] or {}) do if f[k] == nil then return false end end
	if f.k == "win" then return f.id == nil or f.id == K.WinId(f.a) end
	if f.k == "reset" then return (f.id == nil or f.id == K.PartId(f.g, f.q)) and tonumber(f.q) <= tonumber(f.m) end
	return true
end
-- A withdrawal older than the live win this client holds (two officers' clocks, or a cancel written before the win
-- arrived) would be refused by the newer-wins rule: an officer's client writes the withdrawal again (a newer revision),
-- and every client then takes it. Called from lsk's accept, before the record layer compares revisions.
local function heardWithdrawn(f)
	if f.k ~= "win" or tonumber(f.x) ~= 1 or not officer(me()) then return end
	local rec = S.Get("lsk", f.id)
	if rec and rec.d.k == "win" and rec.d.x ~= 1 and rec.v >= f.v then K.Unwon(rec.d.n, rec.d.i, rec.d.a) end
end
S.Define("lsk", { class = "board", group = true, life = K.LIFE, relayMax = 5000,   -- a year of raid nights: whoever joins late replays the same list
	fields = { k = C.V.oneOf("add", "del", "move", "win", "reset"), n = C.V.text(48), l = C.V.oneOf("main", "os"), at = C.V.int(0, 4000000000), r = C.V.int(0, 1),
		p = C.V.int(1, 1000), a = C.V.word(24), i = C.V.int(1, 999999), x = C.V.int(0, 1), g = C.V.word(24), q = C.V.int(1, 99), m = C.V.int(1, 99),
		s = C.V.text(K.PRESENT_MAX) },
	required = { "k", "at" },
	accept = function(f, owner)
		if not (officer(owner) and shaped(f)) then return false end
		heardWithdrawn(f)
		return true
	end,
	-- ordinary moves stay their writer's; any officer may write the same win, reset record or automatic entry again (f,
	-- the new data: the same kind, name, award, group and number), so two officers end with one copy on every client;
	-- a withdrawn win stays withdrawn
	may = function(rec, who, f)
		if f ~= nil and rec.d ~= nil and rec.d.k == "win" and rec.d.x == 1 and tonumber(f.x) ~= 1 then return false end
		if rec.o == who then return true end
		if not (officer(who) and f ~= nil and rec.d ~= nil and f.k == rec.d.k and f.n == rec.d.n and f.a == rec.d.a and f.g == rec.d.g and tonumber(f.q) == rec.d.q) then return false end
		local d, id = rec.d, tostring(rec.id)
		return (d.k == "win" and id == K.WinId(d.a)) or (d.k == "reset" and id == K.PartId(d.g, d.q)) or (d.k == "add" and #id == 17 and id:sub(1, 1) == "n")
	end,
	onChange = onMove })
C.LONG_HOLD.lsk = true   -- like the loot book: a raid night is longer than an hour

------------------------------------------------------------------ the rules
-- on (the mode is SK), lists ("one" or "two"), drop ("all" or "present"), newcomers ("bottom" or "random"), auto (whoever
-- is seen in a raid enters the list by themselves)
function K.Rules()
	local rec = S.Get("lsko", "rules")
	local d = rec and rec.d or {}
	return { on = d.on == 1, lists = d.ls or "one", drop = d.dr or "all", newcomers = d.nw or "bottom", auto = d.au ~= 0 }
end
-- Officers only. Any of the five; an unknown value keeps what was there. Nothing changed: nothing written (true).
function K.SetRules(r)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false end
	r = r or {}
	local old, cur = K.Rules(), K.Rules()
	if r.on ~= nil then cur.on = (r.on == true or r.on == 1) end
	cur.lists = oneOf(K.LISTS, r.lists) or cur.lists
	cur.drop = oneOf(K.DROPS, r.drop) or cur.drop
	cur.newcomers = oneOf(K.NEWCOMERS, r.newcomers) or cur.newcomers
	if r.auto ~= nil then cur.auto = (r.auto == true or r.auto == 1) end
	local same = true
	for k, v in pairs(cur) do if old[k] ~= v then same = false end end
	if same then return true end
	return S.Put("lsko", "rules", { on = cur.on and 1 or 0, ls = cur.lists, dr = cur.drop, nw = cur.newcomers, au = cur.auto and 1 or 0 }) and true or false
end
-- Is SK the loot mode now (LootRaid decides between it and EPGP).
function K.On() return ns.LootRaid.Rules().mode == "sk" end

------------------------------------------------------------------ the replay
-- A number from a text, the same on every client: the first half of the record id hash.
local function hash(s) return tonumber(S.OwnerRecordId(s):sub(1, 7), 16) end
-- The seeded place of a newcomer in a list of n names: 1 … n + 1, from the name, the list and the add's id.
function K.Slot(name, which, id, n) return hash(tostring(name) .. ":" .. tostring(which) .. ":" .. tostring(id)) % ((n or 0) + 1) + 1 end
local function find(list, name) for i, n in ipairs(list) do if n == name then return i end end end
local function remove(list, name) local i = find(list, name); if i then table.remove(list, i) end; return i end
local function split(s)
	local out, seen = {}, {}
	for name in tostring(s or ""):gmatch("[^,]+") do if not seen[name] then seen[name] = true; out[#out + 1] = name end end
	return out
end
-- The winner drops only past those present (present: a set; the winner counts as present): the present keep the
-- places they hold among themselves, the winner takes the last of them, those below the winner move up one present
-- place; the absent never move.
local function dropPresent(list, winner, present)
	local slots, names, at = {}, {}, nil
	for i, n in ipairs(list) do
		if n == winner or present[n] then slots[#slots + 1] = i; if n == winner then at = #slots end end
	end
	for k, i in ipairs(slots) do if k ~= at then names[#names + 1] = list[i] end end
	names[#names + 1] = winner
	for k, i in ipairs(slots) do list[i] = names[k] end
end
local function before(a, b)
	local ta, tb = a.d.at or 0, b.d.at or 0
	if ta ~= tb then return ta < tb end
	return a.id < b.id
end
-- Every move, oldest first (at, then id): the same order on every client. Returns { main, os, last = { [name] = { i,
-- at } }, gen = { [name] = the id of the move that last took them off } }.
local function replay()
	local moves, groups = {}, {}
	for _, rec in ipairs(S.List("lsk")) do
		moves[#moves + 1] = rec
		local d = rec.d
		if d.k == "reset" then
			local g = groups[d.g]
			if not g then g = { m = d.m, parts = {}, have = 0 }; groups[d.g] = g end
			if not g.parts[d.q] then g.parts[d.q] = d.s or ""; g.have = g.have + 1 end
		end
	end
	table.sort(moves, before)
	local lists, last, gen, done = { main = {}, os = {} }, {}, {}, {}
	local base, firstAdd, newest = {}, nil, nil   -- each list's newest complete reset, the oldest add, the newest move
	for _, rec in ipairs(moves) do
		local d = rec.d
		newest = math.max(newest or d.at, d.at)
		if d.k == "add" then
			firstAdd = math.min(firstAdd or d.at, d.at)
			for _, which in ipairs({ "main", "os" }) do
				local list = lists[which]
				if not find(list, d.n) then table.insert(list, d.r == 1 and K.Slot(d.n, which, rec.id, #list) or #list + 1, d.n) end
			end
		elseif d.k == "del" then
			local was = false
			for _, which in ipairs({ "main", "os" }) do if remove(lists[which], d.n) then was = true end end
			if was then gen[d.n] = rec.id end
		elseif d.k == "move" then
			local list = lists[d.l]
			if remove(list, d.n) then table.insert(list, math.max(1, math.min(#list + 1, d.p)), d.n) end   -- never sneaks someone in
		elseif d.k == "win" and d.x ~= 1 then
			local list = lists[d.l]
			if not find(list, d.n) then   -- someone not on it: in, at the bottom of every list that lacks them
				for _, which in ipairs({ "main", "os" }) do if not find(lists[which], d.n) then table.insert(lists[which], d.n) end end
			elseif d.s then
				local present = {}
				for _, n in ipairs(split(d.s)) do present[n] = true end
				dropPresent(list, d.n, present)
			else remove(list, d.n); list[#list + 1] = d.n end
			if d.i and (not last[d.n] or d.at >= last[d.n].at) then last[d.n] = { i = d.i, at = d.at } end
		elseif d.k == "reset" and not done[d.g] then
			local g = groups[d.g]
			if g and g.have >= g.m then   -- every record of the group is here; else it waits
				done[d.g] = true
				local names = {}
				for q = 1, g.m do for _, n in ipairs(split(g.parts[q])) do names[#names + 1] = n end end
				local fresh, kept = {}, {}
				for _, n in ipairs(names) do if not kept[n] then kept[n] = true; fresh[#fresh + 1] = n end end
				for _, n in ipairs(lists[d.l]) do if not kept[n] then gen[n] = d.g end end
				lists[d.l] = fresh
				base[d.l] = d.at
			end
		end
	end
	return { main = lists.main, os = lists.os, last = last, gen = gen, base = { main = base.main or firstAdd, os = base.os or firstAdd }, newest = newest }
end
local function all()
	if not cache or cacheGuild ~= ns.GuildKey() then cache, cacheGuild = replay(), ns.GuildKey() end
	return cache
end
-- A list as it stands: "main" (default) or "os"; with one list, "os" is the main one. A copy.
function K.List(which)
	if which ~= "os" or K.Rules().lists ~= "two" then which = "main" end
	local out = {}
	for i, n in ipairs(all()[which]) do out[i] = n end
	return out
end
-- The list an answer goes by: off-spec with two lists, else the main one.
function K.ListFor(response) return (response == "os" and K.Rules().lists == "two") and "os" or "main" end
-- Someone's place in a list (nil: not on it).
function K.Position(name, which)
	if which ~= "os" or K.Rules().lists ~= "two" then which = "main" end
	return find(all()[which], name)
end
-- The last item someone won by SK ({ i, at }) or nil.
function K.LastWin(name) return all().last[name] end

------------------------------------------------------------------ writing moves
-- Ids for ordinary moves: s, my name's key, the time and a counter, padded so that my own moves of the same second sort
-- in the order I made them.
local function newId()
	local c = ns.char
	local seq = (tonumber(c.skSeq) or 0) % 16777216 + 1
	c.skSeq = seq
	return string.format("s%s%08x%06x", ns.NameKey(me()):sub(1, 6), GetServerTime() % 4294967296, seq)
end
local function put(id, data)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false end
	data.at = data.at or GetServerTime()
	if not S.Put("lsk", id, data) then return false end
	return id
end
local function clean(name) name = strtrim(tostring(name or "")); return name ~= "" and #name <= 48 and not name:find("[,%c|]") and ns.ShortName(name) or nil end
-- On both lists (someone on one only, after a reset of the other, may be added: the add fills the list that lacks them).
local function onBoth(state, name) return find(state.main, name) ~= nil and find(state.os, name) ~= nil end
-- Someone enters both lists, where the rules say. Returns the move's id, or false.
function K.Add(name)
	name = clean(name)
	if not name or onBoth(all(), name) then return false end
	return put(newId(), { k = "add", n = name, r = K.Rules().newcomers == "random" and 1 or nil })
end
-- Someone leaves both lists.
function K.Remove(name)
	if not (name and (find(all().main, name) or find(all().os, name))) then return false end
	return put(newId(), { k = "del", n = name })
end
-- Someone to place pos of a list ("main" by default, the off-spec list with two lists).
function K.Move(name, which, pos)
	which = (which == "os" and K.Rules().lists == "two") and "os" or "main"
	local list = all()[which]
	local at = find(list, name)
	pos = tonumber(pos)
	if not (at and pos) then return false end
	pos = math.max(1, math.min(#list, math.floor(pos)))
	if pos == at then return false end
	return put(newId(), { k = "move", n = name, l = which, p = pos })
end
function K.Up(name, which) local at = K.Position(name, which); return at ~= nil and at > 1 and K.Move(name, which, at - 1) end
function K.Down(name, which) local at = K.Position(name, which); return at ~= nil and at < #K.List(which) and K.Move(name, which, at + 1) end
-- Names into reset records: each at most K.PART letters, whole names, in order.
function K.Parts(names)
	local parts, cur = {}, ""
	for _, n in ipairs(names) do
		if cur ~= "" and #cur + 1 + #n > K.PART then parts[#parts + 1] = cur; cur = "" end
		cur = cur == "" and n or (cur .. "," .. n)
	end
	if cur ~= "" or #parts == 0 then parts[#parts + 1] = cur end
	return parts
end
-- A list's order as reset records of group g at moment at.
local function writeOrder(which, names, g, at)
	local parts = K.Parts(names)
	for q, s in ipairs(parts) do
		if not put(K.PartId(g, q), { k = "reset", l = which, g = g, q = q, m = #parts, s = s ~= "" and s or nil, at = at }) then return false end
	end
	return true
end
-- Each list in use back to an order of everyone on them: "alpha" (by name), "random" (seeded from the reset's group,
-- the same everywhere) or "current" (as it stands: a book a year long starts afresh from here). Returns the group, or
-- false.
function K.Reset(how)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false end
	if not oneOf(K.RESETS, how) then return false end
	if S.CatchingUp("lsk") then ns.Say(L.SK_RESET_WAIT); return false end   -- the list is still arriving: reset what is not here yet
	local lists = K.Rules().lists == "two" and { "main", "os" } or { "main" }
	local everyone, seen = {}, {}
	for _, which in ipairs(lists) do for _, n in ipairs(all()[which]) do if not seen[n] then seen[n] = true; everyone[#everyone + 1] = n end end end
	local at = GetServerTime()
	local first
	for _, which in ipairs(lists) do
		local g = newId()
		first = first or g
		local names = {}
		if how == "current" then names = K.List(which)
		else
			for i, n in ipairs(everyone) do names[i] = n end
			if how == "alpha" then table.sort(names)
			else
				local key = {}
				for _, n in ipairs(names) do key[n] = hash(n .. ":" .. g) end
				table.sort(names, function(a, b) if key[a] ~= key[b] then return key[a] < key[b] end; return a < b end)
			end
		end
		if not writeOrder(which, names, g, at) then return false end
	end
	return first
end
-- Names joined by commas, cut at a whole name to fit max letters.
local function joined(names, max)
	local out = ""
	for _, n in ipairs(names) do
		local nxt = out == "" and n or (out .. "," .. n)
		if #nxt > max then break end
		out = nxt
	end
	return out
end
-- Officers, from LT.Award: name won item by award, in list which ("main" or "os"). With the rule "present", the win
-- carries who is in my group now (outside a group nobody is known present: to the bottom of all). opts: at and s (a
-- correction: the corrected win's moment and its present). Once (only when missing).
function K.Won(name, item, award, which, opts)
	if not (officer(me()) and name and award) then return false end
	which = which == "os" and "os" or "main"
	opts = opts or {}
	local id = K.WinId(award)
	if S.Get("lsk", id) then return true end
	local s = opts.s
	if s == nil and not opts.at and K.Rules().drop == "present" then
		local ok, grouped = pcall(IsInGroup)
		if ok and ns.Plain(grouped) then s = joined(ns.LootRaid.GroupNames(), K.PRESENT_MAX) end
	end
	return put(id, { k = "win", n = name, l = which, a = award, i = tonumber(item), s = s ~= "" and s or nil, at = opts.at }) and true or false
end
-- The live SK win of an award (its record), or nil.
function K.WinOf(award)
	local rec = award and S.Get("lsk", K.WinId(award))
	if rec and rec.d.x ~= 1 then return rec end
end
-- Officers, from LT.Cancel and LT.Correct: that award's win no longer moves anyone (the same record, withdrawn: the
-- replay skips it, so the winner is back where the other moves put them). Written even on a client that lacks the win
-- while the mode is SK (it may still be on its way).
function K.Unwon(name, item, award, at)
	if not (officer(me()) and name and award) then return false end
	local id = K.WinId(award)
	local rec = S.Get("lsk", id)
	if rec and rec.d.x == 1 then return true end
	if not rec and not K.On() then return false end
	local d = rec and rec.d or {}
	return put(id, { k = "win", n = name, l = d.l or "main", a = award, i = tonumber(item) or d.i, s = d.s, at = d.at or tonumber(at) or GetServerTime(), x = 1 }) and true or false
end

------------------------------------------------------------------ the yearly snapshot
-- Moves live a year, adds and resets too: a list whose order rests on moves older than that would lose its long-standing
-- members when they expire. So an officer's client writes a reset of both lists as they stand once the newest complete
-- reset of either (or, without one, the oldest add) is K.SNAPSHOT_AGE old: well before anything expires. Its group comes
-- from the due date and the list, so two officers with the same records write the same records (and the second finds
-- them written); it sits right after the newest move (the order it carries already holds every move). Checked K.SETTLE
-- after entering the world and once a day; never while a catch-up of the list is arriving. Officers get a notice.
K.SNAPSHOT_AGE, K.SETTLE = 300 * 86400, 300
function K.SnapshotGroup(day, which) return "y" .. S.OwnerRecordId("sksnap:" .. string.format("%d", day) .. ":" .. which) end
-- Is it due: an officer, someone on a list, the older base over the age. Returns true and the due day.
function K.SnapshotDue()
	local state = all()
	if #state.main == 0 and #state.os == 0 then return false end   -- no SK list (most guilds): nothing to ask, the roster unread
	if not officer(me()) then return false end
	local b = math.min(state.base.main or math.huge, state.base.os or math.huge)
	if b == math.huge or GetServerTime() - b < K.SNAPSHOT_AGE then return false end
	return true, math.floor((b + K.SNAPSHOT_AGE) / 86400)
end
function K.CheckSnapshot()
	if S.CatchingUp("lsk") then return false end
	local due, day = K.SnapshotDue()
	if not due or S.Get("lsk", K.PartId(K.SnapshotGroup(day, "main"), 1)) then return false end
	local state = all()
	local at = (state.newest or GetServerTime()) + 1
	for _, which in ipairs({ "main", "os" }) do
		local names = {}
		for i, n in ipairs(state[which]) do names[i] = n end
		if not writeOrder(which, names, K.SnapshotGroup(day, which), at) then return false end
	end
	ns.Notice(L.SK_SNAPSHOT_DONE)
	return true
end
ns.On("LM_WORLD", function()
	C_Timer.After(K.SETTLE, function() if ns.db then K.CheckSnapshot() end end)
	ns.Every("skSnapshot", 86400, function() if ns.db then K.CheckSnapshot() end end)
end)

------------------------------------------------------------------ automatic entry
-- An officer's client, in SK with automatic entry on: each guildmate in my raid group who is on no list enters at the
-- bottom (or the seeded place), once: the move's id comes from the name and the move that last took them off, so two
-- officers write the same one. Returns how many were added.
function K.AutoAdd()
	local r = K.Rules()
	if not (r.auto and K.On() and officer(me())) then return 0 end
	local ok, grouped = pcall(IsInGroup)
	if not (ok and ns.Plain(grouped)) then return 0 end
	local state, n = all(), 0
	for _, name in ipairs(ns.LootRaid.GroupNames()) do
		if (name == me() or R.IsGuildmate(name)) and not onBoth(state, name) then
			local id = K.AutoId(name, state.gen[name])
			if not S.Get("lsk", id) and put(id, { k = "add", n = name, r = r.newcomers == "random" and 1 or nil }) then n = n + 1 end
		end
	end
	return n
end
ns.On("LM_LOOT_RAID", function() K.AutoAdd() end)   -- a raid opened, a boss killed

------------------------------------------------------------------ the master's order
-- The master's list in SK (decision 3): main by their place on the main list, off-spec by their place on the off-spec
-- list (or the one list), then the silent, then passes; within each, those on the list first by place, then the rest
-- by name. Sorts list ({ name }) in place and gives each entry sk = { pos, which }.
local GROUP = { main = 1, os = 2, pass = 4 }
function K.Order(list, answerOf)
	local info = {}
	for _, c in ipairs(list) do
		local a = answerOf(c.name)
		local group = a and GROUP[a.r] or 3
		local which = K.ListFor(a and a.r)
		local pos = K.Position(c.name, which)
		info[c.name] = { group = group, pos = pos or 100000 }
		c.sk = { pos = pos, which = which }
	end
	table.sort(list, function(x, y)
		local a, b = info[x.name], info[y.name]
		if a.group ~= b.group then return a.group < b.group end
		if a.pos ~= b.pos then return a.pos < b.pos end
		return x.name < y.name
	end)
	return info
end

------------------------------------------------------------------ words
-- The SK rules in sentences, for the rules' summary.
function K.RulesText()
	local r = K.Rules()
	return table.concat({ L["SK_RULE_LISTS_" .. r.lists], L["SK_RULE_DROP_" .. r.drop], L["SK_RULE_NEW_" .. r.newcomers], r.auto and L.SK_RULE_AUTO or L.SK_RULE_NOAUTO }, "\n")
end
-- A list as plain text for Discord: one line each, with the last item won.
function K.ListText(which)
	local two = K.Rules().lists == "two"
	which = (which == "os" and two) and "os" or "main"
	local lines = { string.format(L.SK_COPY_TITLE, two and L["SK_LIST_" .. which] or L.SK_LIST_one, date("%d/%m/%Y")) }
	for i, n in ipairs(K.List(which)) do
		local w = K.LastWin(n)
		lines[#lines + 1] = string.format(L.SK_COPY_LINE, i, n) .. (w and (" · " .. (ns.ItemInfo(w.i) or ("#" .. w.i))) or "")
	end
	if #lines == 1 then lines[2] = L.SK_EMPTY end
	return table.concat(lines, "\n")
end
-- My place in words for a tooltip or a card: "7", or "main 7 · off-spec 3" with two lists; nil when on no list.
function K.MineText(name)
	name = name or me()
	local main = K.Position(name, "main")
	if K.Rules().lists ~= "two" then return main and tostring(main) or nil end
	local os = K.Position(name, "os")
	if not (main or os) then return nil end
	return string.format(L.SK_BOTH, main and tostring(main) or "-", os and tostring(os) or "-")
end

------------------------------------------------------------------ the item's tooltip
-- Anywhere in the game, in SK: "Your SK place: 7" on an item the rules record (lowest quality up).
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
		if not ns.db or (tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip) or type(data) ~= "table" or not data.id or not K.On() then return end
		local quality = ns.Plain(select(3, ns.ItemInfo(data.id)))
		if not quality or quality < ns.LootRaid.Rules().quality then return end
		local mine = K.MineText()
		if mine then tooltip:AddLine(string.format(L.SK_TOOLTIP, mine), 1, 0.82, 0) end
	end)
end
