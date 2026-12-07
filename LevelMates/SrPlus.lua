-- SrPlus.lua: SR+, the soft reserve with a bonus for constancy (spec 2026-12-07, block 3): each time someone reserves
-- the same item and does not get it, their roll for it gets a bonus. Every rule is an officer's setting with a
-- default: on or off, the bonus per time, its cap, what counts as a time (a week from EPGP's reset, or a round of
-- reserves) and what missing a time does (loses the bonus or keeps it). The bonus is worked out from synced records,
-- never stored, so every client with the same records says the same number.
-- Records, board records synced by guild outside instances and held inside:
--   lsr: the settings (id "rules"), officers only.
--   lrh: someone reserved an item in a period: n (the name), i (the item), pd (the period: "w" .. a week's start, or
--        "r" .. the round's opening). Written by officers' clients while a round is open, once (only when missing);
--        its id comes from the three, and any officer may write the same one again, so two officers end with one copy.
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

SP.PERIODS, SP.MISSES = { "week", "round" }, { "lose", "keep" }
local function oneOf(list, v) for _, x in ipairs(list) do if x == v then return v end end end
-- (on, bp the bonus per time, cap, per, miss: never e, v, id or o, which travel beside the data)
S.Define("lsr", { class = "board", life = SP.LIFE, writerOwns = true,
	fields = { on = C.V.int(0, 1), bp = C.V.int(1, 100), cap = C.V.int(0, 500), per = C.V.oneOf("week", "round"), miss = C.V.oneOf("lose", "keep") },
	accept = function(f, owner) return R.IsOfficer(owner) end,
	may = function(rec, who) return officer(who) end,
	onChange = changed })
-- A history entry's id: from the name, the item and the period, the same on every client (h + 16 hex).
function SP.HistoryId(name, item, pd) return "h" .. S.OwnerRecordId(tostring(name) .. ":" .. string.format("%d", tonumber(item) or 0) .. ":" .. tostring(pd)) end
S.Define("lrh", { class = "board", life = SP.LIFE, relayMax = 5000,   -- a year of reserves: whoever joins late still works out the same bonus
	fields = { n = C.V.text(48), i = C.V.int(1, 999999), pd = C.V.word(16) }, required = { "n", "i", "pd" },
	accept = function(f, owner) return officer(owner) and f.id == SP.HistoryId(f.n, f.i, f.pd) end,
	-- any officer's newer copy replaces another's: only a copy of the same entry (f, the new data: the same name,
	-- item and period), so two officers writing it end with one copy on every client
	may = function(rec, who, f)
		return rec.o == who or (officer(who) and f ~= nil and rec.d ~= nil and f.n == rec.d.n and tonumber(f.i) == rec.d.i and f.pd == rec.d.pd)
	end,
	onChange = changed })

------------------------------------------------------------------ the rules
-- on, bonus (per time, 1-100), cap (0: none, up to 500), per ("week" or "round"), miss ("lose" or "keep")
function SP.Rules()
	local rec = S.Get("lsr", "rules")
	local d = rec and rec.d or {}
	return { on = d.on == 1, bonus = d.bp or 10, cap = d.cap or 50, per = d.per or "week", miss = d.miss or "lose" }
end
local function clamp(v, lo, hi)
	v = tonumber(v)
	if not v then return nil end
	return math.max(lo, math.min(hi, math.floor(v)))
end
-- Officers only. Any of the five; an unknown value keeps what was there. Nothing changed: nothing written (true).
function SP.SetRules(r)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false end
	r = r or {}
	local old, cur = SP.Rules(), SP.Rules()
	if r.on ~= nil then cur.on = (r.on == true or r.on == 1) end
	cur.bonus = clamp(r.bonus, 1, 100) or cur.bonus
	cur.cap = clamp(r.cap, 0, 500) or cur.cap
	cur.per = oneOf(SP.PERIODS, r.per) or cur.per
	cur.miss = oneOf(SP.MISSES, r.miss) or cur.miss
	if cur.on == old.on and cur.bonus == old.bonus and cur.cap == old.cap and cur.per == old.per and cur.miss == old.miss then return true end
	return S.Put("lsr", "rules", { on = cur.on and 1 or 0, bp = cur.bonus, cap = cur.cap, per = cur.per, miss = cur.miss }) and true or false
end
-- SR+ is with a roll or the council, never with DKP or EPGP (out of the spec's scope): on, in one of those modes.
local function srMode(mode) return mode == "council" or mode == "roll" end
function SP.Active() return SP.Rules().on and srMode(ns.LootRaid.Rules().mode) end
-- Does SR+ decide this item in a session of this mode: on, a roll or council session, and someone reserved it.
function SP.Applies(mode, item)
	return SP.Rules().on and srMode(mode) and #LT.ReservedBy(tonumber(item)) > 0
end

------------------------------------------------------------------ words
-- SR+ in sentences, for the rules' summary: the bonus and its cap, what a time is, what missing one does; "" when off.
function SP.RulesText()
	local r = SP.Rules()
	if not r.on then return "" end
	local out = { r.cap > 0 and string.format(L.SRP_RULE_ON, r.bonus, r.cap) or string.format(L.SRP_RULE_ON_NOCAP, r.bonus) }
	out[2] = r.per == "round" and L.SRP_RULE_round or string.format(L.SRP_RULE_week, L["EPGP_DAY_" .. ns.Epgp.Rules().weekday])
	out[3] = L["SRP_RULE_" .. r.miss]
	return table.concat(out, "\n")
end
