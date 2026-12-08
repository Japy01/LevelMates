-- Epgp.lua: EPGP, the fourth way to share raid loot (spec 2026-12-06): effort points (EP) for showing up and
-- killing bosses, gear points (GP) for what one gets, priority PR = EP / (GP + base GP), and a weekly decay an
-- officer applies with a click. Its own book, apart from the DKP one (lk): DKP points never turn into EP.
-- Records, all board records synced by guild outside instances and held inside:
--   le:  an entry, append-only, written by officers: ep (+EP), gp (+GP for an item, with the answer main or os),
--        adj (±EP and/or ±GP), refund (the opposite of an entry, pointing to it, at its time), decay (x percent off
--        everyone's EP and GP; one a week, its id made from the week, so two officers write the same record).
--   lgp: an officer's price for one item, over the formula.
--   lgs: the formula's slot factors (id "slots"), officers only: one whole percent per slot group (200 is ×2).
--   lre: the EPGP rules: decay %, base GP, what an off-spec win pays (%), minimum EP, the reset weekday and hour
--        (UTC), and on, the mode itself (kept out of lru.md: older clients refuse a record with a value they do not
--        know). The reset is also DKP's decay week and SR+'s week.
-- Nothing here sends chat or whispers.
local _, ns = ...
local EP = {}
ns.Epgp = EP
local L, C, R, S, LT = ns.L, ns.Comm, ns.Roster, ns.Sync, ns.Loot
EP.LIFE = 365 * 86400

local function me() return ns.Me() end
local function officer(name) return R.IsOfficer(name) or (name == me() and R.IAmOfficer()) end
local cache, cacheGuild   -- everyone's EP and GP, replayed; dropped whenever an entry or a rule changes
local function changed() cache = nil; ns.Fire("LM_LOOT_CHANGED") end

S.Define("le", { class = "board", group = true, life = EP.LIFE, relayMax = 5000,
	fields = { w = C.V.text(48), k = C.V.oneOf("ep", "gp", "adj", "refund", "decay"), ep = C.V.int(-100000, 100000), gp = C.V.int(-100000, 100000),
		x = C.V.int(1, 100), at = C.V.int(0, 4000000000), r = C.V.text(80), i = C.V.int(1, 999999), g = C.V.word(24), f = C.V.word(24), s = C.V.oneOf("main", "os") },
	required = { "k", "r" },
	accept = function(f, owner)
		if not officer(owner) then return false end
		if f.k == "decay" then return f.x ~= nil and f.at ~= nil end
		return f.w ~= nil
	end,
	-- Ordinary entries stay their writer's; any officer's newer copy of a decay replaces another's, so two officers
	-- applying the same week's decay end with one copy on every client.
	may = function(rec, who) return rec.o == who or (rec.d ~= nil and rec.d.k == "decay" and officer(who)) end,
	onChange = changed })
S.Define("lgp", { class = "board", group = true, life = EP.LIFE, writerOwns = true, fields = { i = C.V.int(1, 999999), p = C.V.int(0, 100000) }, required = { "i", "p" },
	accept = function(f, owner) return officer(owner) end,
	may = function(rec, who) return officer(who) end,
	onChange = changed })
S.Define("lre", { class = "board", group = true, life = EP.LIFE, writerOwns = true,
	fields = { dc = C.V.int(0, 100), bg = C.V.int(1, 100000), os = C.V.int(0, 100), me = C.V.int(0, 100000), wd = C.V.int(1, 7), rh = C.V.int(0, 23), on = C.V.int(0, 1) },
	accept = function(f, owner) return R.IsOfficer(owner) end,
	may = function(rec, who) return officer(who) end,
	onChange = changed })
C.LONG_HOLD.le = true   -- like the DKP book: a raid night is longer than an hour
-- (the EP and GP fields are ep and gp, never e: a record travels flat beside its id, v and e, its expiry)

------------------------------------------------------------------ the rules
EP.RESET_HOUR = 7   -- the reset hour by default: EU's weekly reset, 07:00 UTC
-- The region presets of the Rules page: EU's reset (Wednesday 07:00 UTC) and US's (Tuesday 15:00 UTC).
EP.RESET_KEYS, EP.RESETS = { "eu", "us" }, { eu = { wd = 4, rh = 7 }, us = { wd = 3, rh = 15 } }
-- decay (% a week, 0: none), baseGP, osPct (what an off-spec win pays, % of the price), minEP (under it, behind
-- everyone over it), weekday (the reset: 1 Sunday … 7 Saturday; Wednesday, EU's), resetHour (UTC, 0-23; 7, EU's),
-- on (the mode is EPGP)
function EP.Rules()
	local rec = S.Get("lre", "rules")
	local d = rec and rec.d or {}
	return { decay = d.dc or 10, baseGP = d.bg or 100, osPct = d.os or 50, minEP = d.me or 0, weekday = d.wd or 4, resetHour = d.rh or EP.RESET_HOUR, on = d.on == 1 }
end
-- The preset (a key of EP.RESETS) a reset day and hour are, or nil (a custom reset).
function EP.ResetPreset(weekday, hour)
	for _, k in ipairs(EP.RESET_KEYS) do local p = EP.RESETS[k]; if p.wd == weekday and p.rh == hour then return k end end
end
local function clamp(v, lo, hi)
	v = tonumber(v)
	if not v then return nil end
	return math.max(lo, math.min(hi, math.floor(v)))
end
-- Officers only. Any of decay, baseGP, osPct, minEP, weekday, resetHour, on; the rest stays.
function EP.SetRules(r)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false end
	r = r or {}
	local cur = EP.Rules()
	cur.decay = clamp(r.decay, 0, 100) or cur.decay
	cur.baseGP = clamp(r.baseGP, 1, 100000) or cur.baseGP
	cur.osPct = clamp(r.osPct, 0, 100) or cur.osPct
	cur.minEP = clamp(r.minEP, 0, 100000) or cur.minEP
	cur.weekday = clamp(r.weekday, 1, 7) or cur.weekday
	cur.resetHour = clamp(r.resetHour, 0, 23) or cur.resetHour
	if r.on ~= nil then cur.on = (r.on == true or r.on == 1) end
	return S.Put("lre", "rules", { dc = cur.decay, bg = cur.baseGP, os = cur.osPct, me = cur.minEP, wd = cur.weekday, rh = cur.resetHour, on = cur.on and 1 or 0 }) and true or false
end

------------------------------------------------------------------ prices
-- The slot groups, by equip location; a location missing here (shirt, tabard, not worn) has no price. h2 two-hand,
-- h1 one-hand and main hand, big head/chest/robe/legs, mid shoulder/hands/waist/feet, trk trinket, sml
-- wrist/neck/back/finger, off off-hand and held, shd shield, rng ranged/thrown/relic.
EP.SLOT_GROUP = { INVTYPE_2HWEAPON = "h2", INVTYPE_WEAPON = "h1", INVTYPE_WEAPONMAINHAND = "h1",
	INVTYPE_HEAD = "big", INVTYPE_CHEST = "big", INVTYPE_ROBE = "big", INVTYPE_LEGS = "big",
	INVTYPE_SHOULDER = "mid", INVTYPE_HAND = "mid", INVTYPE_WAIST = "mid", INVTYPE_FEET = "mid", INVTYPE_TRINKET = "trk",
	INVTYPE_WRIST = "sml", INVTYPE_NECK = "sml", INVTYPE_CLOAK = "sml", INVTYPE_FINGER = "sml", INVTYPE_WEAPONOFFHAND = "off", INVTYPE_HOLDABLE = "off",
	INVTYPE_SHIELD = "shd", INVTYPE_RANGED = "rng", INVTYPE_RANGEDRIGHT = "rng", INVTYPE_THROWN = "rng", INVTYPE_RELIC = "rng" }
-- Each group's factor in whole percent (200 is ×2): the usual EPGP table (CEPGP's) by default, an officer's in lgs.
EP.SLOT_KEYS = { "h2", "h1", "big", "mid", "trk", "sml", "off", "shd", "rng" }
EP.SLOT_DEFAULT = { h2 = 200, h1 = 150, big = 100, mid = 75, trk = 75, sml = 50, off = 50, shd = 50, rng = 50 }
local slotFields = {}
for _, k in ipairs(EP.SLOT_KEYS) do slotFields[k] = C.V.int(0, 1000) end
S.Define("lgs", { class = "board", group = true, life = EP.LIFE, writerOwns = true, fields = slotFields,
	accept = function(f, owner) return officer(owner) end,
	may = function(rec, who) return officer(who) end,
	onChange = changed })
-- Every group's factor: { [group] = percent }.
function EP.SlotWeights()
	local rec = S.Get("lgs", "slots")
	local d = rec and rec.d or {}
	local out = {}
	for _, k in ipairs(EP.SLOT_KEYS) do out[k] = d[k] or EP.SLOT_DEFAULT[k] end
	return out
end
-- Officers only. Any groups' factors (whole percent, 0-1000); the rest stays. Writes every group.
function EP.SetSlotWeights(w)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false end
	w = w or {}
	local cur = EP.SlotWeights()
	for _, k in ipairs(EP.SLOT_KEYS) do cur[k] = clamp(w[k], 0, 1000) or cur[k] end
	return S.Put("lgs", "slots", cur) and true or false
end
EP.SCALE = 4.83
-- GP = 4.83 × 2^(level/26 + quality − 4) × slot factor, rounded; nil while the client does not know the item's
-- quality, level or slot (an unknown price is never made up).
function EP.FormulaPrice(item)
	local ok, _, _, quality, level, _, _, _, _, equipLoc = pcall(ns.ItemInfo, item)
	if not ok then return nil end
	quality, level, equipLoc = tonumber(ns.Plain(quality)), tonumber(ns.Plain(level)), ns.Plain(equipLoc)
	local group = equipLoc and EP.SLOT_GROUP[equipLoc]
	if not (group and quality and level) then return nil end
	return math.floor(EP.SCALE * 2 ^ (level / 26 + quality - 4) * (EP.SlotWeights()[group] / 100) + 0.5)
end
local function priceId(item) return "g" .. tostring(item) end
function EP.SpecialPrice(item)
	local rec = S.Get("lgp", priceId(item))
	return rec and rec.d.p
end
-- An item's price: an officer's, else the formula's, else nil.
function EP.Price(item)
	item = tonumber(item)
	if not item then return nil end
	return EP.SpecialPrice(item) or EP.FormulaPrice(item)
end
-- What a win costs by its answer: the price for main, the rules' percent of it for off-spec; nil without a price.
function EP.CostFor(item, response)
	local p = EP.Price(item)
	if not p then return nil end
	if response == "os" then return math.floor(p * EP.Rules().osPct / 100 + 0.5) end
	return p
end
-- Officers set and remove special prices (whole GP, 0 or more).
function EP.SetPrice(item, gp)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false end
	item, gp = tonumber(item), tonumber(gp)
	if not (item and gp and gp >= 0 and gp <= 100000) then return false end
	return S.Put("lgp", priceId(item), { i = item, p = math.floor(gp) }) and true or false
end
function EP.ClearPrice(item)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false end
	return S.Remove("lgp", priceId(item)) and true or false
end
-- Every special price: { i, p }, by item.
function EP.SpecialPrices()
	local out = {}
	for _, rec in ipairs(S.List("lgp")) do out[#out + 1] = { i = rec.d.i, p = rec.d.p } end
	table.sort(out, function(a, b) return a.i < b.i end)
	return out
end

------------------------------------------------------------------ the book
-- An entry's place in the replay: its time (at when it has one, else v), then the entry it goes with (a refund with
-- at goes with its original, f; any other entry with itself) and after it, then its own id. A total order, the same
-- on every client.
local function sortKey(rec)
	local d = rec.d
	if d.k == "refund" and d.at and d.f then return d.at, d.f, 1 end
	return d.at or rec.v or 0, rec.id, 0
end
local function before(a, b)
	local ka, ga, sa = sortKey(a)
	local kb, gb, sb = sortKey(b)
	if ka ~= kb then return ka < kb end
	if ga ~= gb then return ga < gb end
	if sa ~= sb then return sa < sb end
	return a.id < b.id
end
-- Replay every entry, oldest first (in sortKey's order): ep, gp, adj and refund add to their person, a decay
-- multiplies everyone's EP and GP by (1 − x%); nothing goes below zero.
-- Returns { [name] = { ep, gp, last } } and, when who is given, that person's entries with what was left after each.
local function replay(who)
	local by, trail = {}, who and {} or nil
	-- A decay sits at its week's reset (at), whichever officer's copy a client holds, so every client replays the same
	-- order; entries written after the reset are not decayed even if the click came later. A refund sits right after
	-- the entry it undoes (at, its time), so a later decay applies to what is left (0), never to the whole amount.
	local list = {}
	for i, rec in ipairs(S.List("le")) do list[i] = rec end
	table.sort(list, before)
	for _, rec in ipairs(list) do
		local d = rec.d
		if d.k == "decay" then
			local f = 1 - (d.x or 0) / 100
			for _, e in pairs(by) do e.ep, e.gp = e.ep * f, e.gp * f end
			local mine = trail and by[who]
			if mine then trail[#trail + 1] = { id = rec.id, k = "decay", x = d.x, r = d.r, by = rec.o, v = rec.v, ep = mine.ep, gp = mine.gp } end
		elseif d.w then
			local e = by[d.w]
			if not e then e = { ep = 0, gp = 0, last = 0 }; by[d.w] = e end
			e.ep, e.gp = math.max(0, e.ep + (d.ep or 0)), math.max(0, e.gp + (d.gp or 0))
			e.last = math.max(e.last, rec.v or 0)
			if trail and d.w == who then
				trail[#trail + 1] = { id = rec.id, k = d.k, e = d.ep, p = d.gp, r = d.r, i = d.i, f = d.f, s = d.s, by = rec.o, v = rec.v, ep = e.ep, gp = e.gp }
			end
		end
	end
	return by, trail
end
local function all()
	if not cache or cacheGuild ~= ns.GuildKey() then cache, cacheGuild = replay(), ns.GuildKey() end
	return cache
end
function EP.PR(ep, gp) return ep / (gp + EP.Rules().baseGP) end
-- Someone's EP, GP and PR (0, 0, 0 for nobody).
function EP.Of(name)
	local e = all()[name]
	local ep, gp = e and e.ep or 0, e and e.gp or 0
	return ep, gp, EP.PR(ep, gp)
end
-- The order of a list of { name, ep, gp, pr }: those at or over the minimum EP first, then PR, then EP, then name.
function EP.Before(a, b, min)
	min = min or EP.Rules().minEP
	local ma, mb = a.ep >= min, b.ep >= min
	if ma ~= mb then return ma end
	if a.pr ~= b.pr then return a.pr > b.pr end
	if a.ep ~= b.ep then return a.ep > b.ep end
	return a.name < b.name
end
-- Everyone with an entry: { name, ep, gp, pr, last }, in EP.Before's order.
function EP.Standings()
	local out = {}
	for name, e in pairs(all()) do out[#out + 1] = { name = name, ep = e.ep, gp = e.gp, pr = EP.PR(e.ep, e.gp), last = e.last } end
	local min = EP.Rules().minEP
	table.sort(out, function(a, b) return EP.Before(a, b, min) end)
	return out
end
-- Someone's entries (decays included), newest first, each with ep and gp: what was left after it.
function EP.Ledger(name)
	local _, trail = replay(name)
	local out = {}
	for i = #trail, 1, -1 do out[#out + 1] = trail[i] end
	return out
end
function EP.Fmt(v) return string.format("%.1f", v or 0) end
function EP.FmtPR(v) return string.format("%.2f", v or 0) end
-- The id of the one entry an operation (a boss kill, an attendance) writes for someone: the same on every client.
function EP.OperationId(operation, who) return "ke" .. S.OwnerRecordId(operation .. ":" .. who) end
EP.KINDS = { ep = true, gp = true, adj = true, refund = true }
-- An entry (an officer's click): whole ep and gp, not both 0, and a reason. opts: item, raid, ref (the entry it
-- undoes), at (a refund: the time of the entry it undoes), response (main or os), operation (ep and refund: one entry
-- per operation and person). Returns the id, or false and why ("officer", "bad", "conflict").
function EP.Post(who, ep, gp, kind, reason, opts)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false, "officer" end
	ep, gp = tonumber(ep) or 0, tonumber(gp) or 0
	reason = strtrim(tostring(reason or ""))
	if #reason > 80 then reason = (reason:sub(1, 80):gsub("[\192-\255][\128-\191]*$", "")) end   -- never half a UTF-8 character
	if not (who and math.abs(ep) <= 100000 and math.abs(gp) <= 100000 and who ~= "" and EP.KINDS[kind] and ep == math.floor(ep) and gp == math.floor(gp) and (ep ~= 0 or gp ~= 0) and reason ~= "") then return false, "bad" end
	opts = opts or {}
	local id
	if opts.operation then
		if kind ~= "ep" and kind ~= "refund" and kind ~= "adj" then return false, "bad" end   -- adj: a points reset (LootReset.lua)
		id = EP.OperationId(opts.operation, who)
		local existing = S.Store("le")[id]
		if existing then
			local d = existing.d
			if d and d.w == who and d.k == kind and (d.ep or 0) == ep and d.g == opts.raid and (kind == "ep" or (d.gp or 0) == gp) then return id end   -- a refund or a reset also compares its GP
			return false, "conflict"
		end
	else
		id = LT.NewId("e")
	end
	local data = { w = who, k = kind, ep = ep ~= 0 and ep or nil, gp = gp ~= 0 and gp or nil, r = reason, i = opts.item, g = opts.raid, f = opts.ref, s = opts.response,
		at = kind == "refund" and tonumber(opts.at) or nil }
	if not S.Put("le", id, data) then return false, "bad" end
	return id
end
-- The same entry for several people (everyone present at a boss). Returns how many were written.
function EP.PostAll(names, ep, gp, kind, reason, opts)
	local n = 0
	for _, name in ipairs(names or {}) do if EP.Post(name, ep, gp, kind, reason, opts) then n = n + 1 end end
	return n
end
-- An opposite entry that points to the original; once per entry; never of a refund or a decay. It carries the
-- original's time (at, its v): the replay puts it right after the original, so a decay since then applies to the
-- net and the refund takes back exactly what the entry gave (as CLM's ignore entries).
function EP.Refund(entryId, reason)
	local rec = S.Get("le", entryId)
	if not rec or not rec.d.w or rec.d.k == "refund" then return false, "bad" end
	for _, r in ipairs(S.List("le")) do if r.d.f == entryId then return false, "done" end end
	return EP.Post(rec.d.w, -(rec.d.ep or 0), -(rec.d.gp or 0), "refund", reason or L.LOOT_REFUND,
		{ item = rec.d.i, raid = rec.d.g, ref = entryId, at = rec.v, operation = "refund:" .. entryId })   -- the same id for every officer
end
-- Is this id an entry of the EPGP book (an award's cost may be one, or a DKP entry)?
function EP.IsEntry(id) return id ~= nil and S.Get("le", id) ~= nil end

------------------------------------------------------------------ the decay
-- The server time at which the week containing t started: weeks start on the rules' weekday at their reset hour
-- (UTC; 07:00 by default). The epoch (1/1/1970) was a Thursday, weekday 5 (1 Sunday … 7 Saturday).
function EP.WeekStart(t)
	t = t or GetServerTime()
	local r = EP.Rules()
	local start = ((r.weekday - 5) % 7) * 86400 + r.resetHour * 3600
	return start + math.floor((t - start) / 604800) * 604800
end
local function decayId(start) return EP.OperationId("decay:" .. start, "*") end
-- The decay record of the week that started at start, or nil.
function EP.DecayOf(start) return S.Get("le", decayId(start)) end
-- The decay of the week that started at start (default: this week's), an officer's click. Returns the id, or false
-- and why ("officer", "off", "done", "bad").
function EP.ApplyDecay(start)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false, "officer" end
	local rules = EP.Rules()
	if rules.decay <= 0 then return false, "off" end
	start = tonumber(start) or EP.WeekStart()
	local id = decayId(start)
	if S.Store("le")[id] then return false, "done" end
	if not S.Put("le", id, { k = "decay", x = rules.decay, at = start, r = string.format(L.EPGP_DECAY_REASON, rules.decay) }) then return false, "bad" end
	return id
end
-- Is the reminder due: an officer outside instances (records are held there, and boss EP is posted), in EPGP, a decay
-- above 0, nobody applied this week's, not silenced here for it. Returns true and the week's start.
function EP.DecayDue()
	local rules = EP.Rules()
	if not (ns.LootRaid.Rules().mode == "epgp" and rules.decay > 0 and officer(me())) then return false end   -- the mode, not lre.on alone (SK may hold it)
	local ok, inside = pcall(IsInInstance)
	if ok and ns.Plain(inside) then return false end
	local start = EP.WeekStart()
	if S.Store("le")[decayId(start)] or (ns.char and ns.char.epgpSkip == start) then return false end
	return true, start
end
-- The reminder, once a session for a week: Apply, Later (asked again next session), Not this week.
EP.asked = nil
function EP.CheckDecay()
	local due, start = EP.DecayDue()
	if not due or EP.asked == start then return false end
	EP.asked = start
	StaticPopupDialogs["LEVELMATES_EPGP_DECAY"] = StaticPopupDialogs["LEVELMATES_EPGP_DECAY"] or {
		text = L.EPGP_DECAY_ASK, button1 = L.EPGP_DECAY_APPLY, button2 = L.EPGP_DECAY_LATER, button3 = L.EPGP_DECAY_SKIP,
		timeout = 0, whileDead = true, hideOnEscape = true,
		OnAccept = function(_, data) if EP.ApplyDecay(data) then ns.Say(L.EPGP_DECAY_DONE, EP.Rules().decay) end end,
		OnCancel = function() end,
		OnAlt = function(_, data) if ns.char then ns.char.epgpSkip = data end end,
	}
	StaticPopup_Show("LEVELMATES_EPGP_DECAY", tostring(EP.Rules().decay), nil, start)
	return true
end
ns.On("LM_WORLD", function()
	ns.Every("epgpDecay", 3600, EP.CheckDecay)   -- a reset passing while playing
	C_Timer.After(10, EP.CheckDecay)
end)

------------------------------------------------------------------ words
-- The reset in words, for the summaries (EPGP's, DKP's decay, SR+'s week): the day, and its hour when not 07:00 UTC.
function EP.ResetText(r)
	r = r or EP.Rules()
	local day = L["EPGP_DAY_" .. r.weekday]
	if r.resetHour == EP.RESET_HOUR then return day end
	return string.format(L.EPGP_RESET_AT, day, string.format("%02d:00", r.resetHour))
end
-- The EPGP rules in sentences, for the rules' summary.
function EP.RulesText()
	local r = EP.Rules()
	local out = { r.decay > 0 and string.format(L.EPGP_RULE_TEXT, r.decay, EP.ResetText(r), r.baseGP, r.osPct) or string.format(L.EPGP_RULE_NODECAY, r.baseGP, r.osPct) }
	if r.minEP > 0 then out[#out + 1] = string.format(L.EPGP_RULE_MINEP, r.minEP) end
	local slots = EP.SlotsText()
	if slots then out[#out + 1] = slots end
	return table.concat(out, "\n")
end
-- The slot factors that differ from the defaults, in a sentence for the summaries; nil when none does.
function EP.SlotsText()
	local w, parts = EP.SlotWeights(), {}
	for _, k in ipairs(EP.SLOT_KEYS) do
		if w[k] ~= EP.SLOT_DEFAULT[k] then parts[#parts + 1] = string.format(L.EPGP_SLOT_PART, L["EPGP_SLOT_" .. k], w[k]) end
	end
	if #parts == 0 then return nil end
	return string.format(L.EPGP_RULE_SLOTS, table.concat(parts, "; "))
end
-- The standings as plain text for Discord: one line each.
function EP.StandingsText()
	local lines = { string.format(L.EPGP_COPY_TITLE, date("%d/%m/%Y")) }
	for _, s in ipairs(EP.Standings()) do lines[#lines + 1] = string.format(L.EPGP_COPY_LINE, s.name, EP.Fmt(s.ep), EP.Fmt(s.gp), EP.FmtPR(s.pr)) end
	if #lines == 1 then lines[2] = L.LOOT_EMPTY end
	return table.concat(lines, "\n")
end
-- Item tooltips anywhere in the game, in EPGP: the item's GP and what an off-spec win pays.
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
		if not ns.db or (tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip) or type(data) ~= "table" or not data.id then return end
		if ns.LootRaid.Rules().mode ~= "epgp" then return end
		local quality = select(3, ns.ItemInfo(data.id))
		quality = ns.Plain(quality)
		if not quality or quality < ns.LootRaid.Rules().quality then return end
		local p = EP.Price(data.id)
		if p then tooltip:AddLine(string.format(L.EPGP_TOOLTIP, p, math.floor(p * EP.Rules().osPct / 100 + 0.5)), 1, 0.82, 0) end
	end)
end
