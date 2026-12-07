-- SrPlus.lua: SR+, the soft reserve with a bonus for constancy (spec 2026-12-07, block 3): each time someone reserves
-- the same item and does not get it, their roll for it gets a bonus. Every rule is an officer's setting with a
-- default: on or off, the bonus per time, its cap, what counts as a time (a week from EPGP's reset, or a round of
-- reserves), what breaks the count (switching to another item, a raid without it, or nothing) and how many absences
-- in a row it allows, whether rolling spends it, and how a tie on the total goes. The bonus is worked out from synced
-- records, never stored, so every client with the same records says the same number.
-- Records, board records synced by guild outside instances and held inside:
--   lsr: the settings (id "rules"), officers only.
--   lrh: someone's reserve of an item in a period, as it stood at the round's lock: n (the name), i (the item; 0: in
--        the group then, nothing reserved), pd (the period: "w" .. a week's start, or "r" .. the round's opening).
--        Written by officers' clients once a round (only when missing); its id comes from the three, and any officer
--        may write the same one again, so two officers end with one copy. It lives as long as an award (180 days),
--        so a bonus never outlives the award that reset it.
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
S.Define("lsr", { class = "board", life = SP.LIFE, writerOwns = true,
	fields = { on = C.V.int(0, 1), bp = C.V.int(1, 100), cap = C.V.int(0, 500), per = C.V.oneOf("week", "round"), miss = C.V.oneOf("switch", "lose", "keep"),
		gr = C.V.int(0, 20), sp = C.V.int(0, 1), tie = C.V.oneOf("reroll", "bonus") },
	accept = function(f, owner) return R.IsOfficer(owner) end,
	may = function(rec, who) return officer(who) end,
	onChange = changed })
-- A history entry's id: from the name, the item and the period, the same on every client (h + 16 hex).
function SP.HistoryId(name, item, pd) return "h" .. S.OwnerRecordId(tostring(name) .. ":" .. string.format("%d", tonumber(item) or 0) .. ":" .. tostring(pd)) end
S.Define("lrh", { class = "board", life = SP.HISTORY_LIFE, relayMax = 5000,   -- half a year of raids: whoever joins late still works out the same bonus
	fields = { n = C.V.text(48), i = C.V.int(0, 999999), pd = C.V.word(16) }, required = { "n", "i", "pd" },
	accept = function(f, owner) return officer(owner) and f.id == SP.HistoryId(f.n, f.i, f.pd) end,
	-- any officer's newer copy replaces another's: only a copy of the same entry (f, the new data: the same name,
	-- item and period), so two officers writing it end with one copy on every client
	may = function(rec, who, f)
		return rec.o == who or (officer(who) and f ~= nil and rec.d ~= nil and f.n == rec.d.n and tonumber(f.i) == rec.d.i and f.pd == rec.d.pd)
	end,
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
	return SP.Rules().on and srMode(mode) and #LT.ReservedBy(tonumber(item)) > 0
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
-- as an officer in the group), or an officer closing it, whichever comes first. Then an officer's client writes the
-- round's history, once: each live reserve within its person's limit, and item 0 for each member of my group with
-- none (there, nothing reserved). Reserving and taking back before it write nothing, and nothing more is written for
-- that round after it; a round without loot leaves no history. Each entry only when missing (several officers write
-- the same ids). Returns how many were written, or false.
function SP.Lock()
	if not (SP.Active() and officer(me()) and LT.ReservesOpen()) then return false end
	local c = ns.char or {}
	local round = S.Get("lro", "round").v
	if c.srLocked == round then return false end
	c.srLocked = round
	local pd = SP.Period()
	local n, has = 0, {}
	local function put(name, item)
		local id = SP.HistoryId(name, item, pd)
		if not S.Get("lrh", id) and S.Put("lrh", id, { n = name, i = item, pd = pd }) then n = n + 1 end
	end
	for _, r in ipairs(LT.Reserves()) do
		if not r.over then put(r.name, r.i); has[r.name] = true end
	end
	local ok, grouped = pcall(IsInGroup)
	if ok and ns.Plain(grouped) then
		for _, name in ipairs(ns.LootRaid.GroupNames()) do if not has[name] then put(name, 0) end end
	end
	return n
end
