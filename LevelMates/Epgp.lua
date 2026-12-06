-- Epgp.lua: EPGP, the fourth way to share raid loot (spec 2026-12-06): effort points (EP) for showing up and
-- killing bosses, gear points (GP) for what one gets, priority PR = EP / (GP + base GP), and a weekly decay an
-- officer applies with a click. Its own book, apart from the DKP one (lk): DKP points never turn into EP.
-- Records, all board records synced by guild outside instances and held inside:
--   le:  an entry, append-only, written by officers: ep (+EP), gp (+GP for an item, with the answer main or os),
--        adj (±EP and/or ±GP), refund (the opposite of an entry, pointing to it), decay (x percent off everyone's
--        EP and GP; one a week, its id made from the week, so two officers write the same record).
--   lgp: an officer's price for one item, over the formula.
--   lre: the EPGP rules: decay %, base GP, what an off-spec win pays (%), minimum EP, the reset weekday, and on,
--        the mode itself (kept out of lru.md: older clients refuse a record with a value they do not know).
-- Nothing here sends chat or whispers.
local _, ns = ...
local EP = {}
ns.Epgp = EP
local L, C, R, S, LT = ns.L, ns.Comm, ns.Roster, ns.Sync, ns.Loot
EP.LIFE = 365 * 86400

local function me() return ns.Me() end
local function officer(name) return R.IsOfficer(name) or (name == me() and R.IAmOfficer()) end
local cache   -- everyone's EP and GP, replayed; dropped whenever an entry or a rule changes
local function changed() cache = nil; ns.Fire("LM_LOOT_CHANGED") end

S.Define("le", { class = "board", life = EP.LIFE, relayMax = 5000,
	fields = { w = C.V.text(48), k = C.V.oneOf("ep", "gp", "adj", "refund", "decay"), ep = C.V.int(-100000, 100000), gp = C.V.int(-100000, 100000),
		x = C.V.int(1, 100), r = C.V.text(80), i = C.V.int(1, 999999), g = C.V.word(24), f = C.V.word(24), s = C.V.oneOf("main", "os") },
	required = { "k", "r" },
	accept = function(f, owner)
		if not officer(owner) then return false end
		if f.k == "decay" then return f.x ~= nil end
		return f.w ~= nil
	end,
	onChange = changed })
S.Define("lgp", { class = "board", life = EP.LIFE, writerOwns = true, fields = { i = C.V.int(1, 999999), p = C.V.int(0, 100000) }, required = { "i", "p" },
	accept = function(f, owner) return officer(owner) end,
	may = function(rec, who) return officer(who) end,
	onChange = changed })
S.Define("lre", { class = "board", life = EP.LIFE, writerOwns = true,
	fields = { dc = C.V.int(0, 100), bg = C.V.int(1, 100000), os = C.V.int(0, 100), me = C.V.int(0, 100000), wd = C.V.int(1, 7), on = C.V.int(0, 1) },
	accept = function(f, owner) return R.IsOfficer(owner) end,
	may = function(rec, who) return officer(who) end,
	onChange = changed })
C.LONG_HOLD.le = true   -- like the DKP book: a raid night is longer than an hour
-- (the EP and GP fields are ep and gp, never e: a record travels flat beside its id, v and e, its expiry)

------------------------------------------------------------------ the rules
-- decay (% a week, 0: none), baseGP, osPct (what an off-spec win pays, % of the price), minEP (under it, behind
-- everyone over it), weekday (the reset: 1 Sunday … 7 Saturday; Wednesday, EU's), on (the mode is EPGP)
function EP.Rules()
	local rec = S.Get("lre", "rules")
	local d = rec and rec.d or {}
	return { decay = d.dc or 10, baseGP = d.bg or 100, osPct = d.os or 50, minEP = d.me or 0, weekday = d.wd or 4, on = d.on == 1 }
end
local function clamp(v, lo, hi)
	v = tonumber(v)
	if not v then return nil end
	return math.max(lo, math.min(hi, math.floor(v)))
end
-- Officers only. Any of decay, baseGP, osPct, minEP, weekday, on; the rest stays.
function EP.SetRules(r)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false end
	r = r or {}
	local cur = EP.Rules()
	cur.decay = clamp(r.decay, 0, 100) or cur.decay
	cur.baseGP = clamp(r.baseGP, 1, 100000) or cur.baseGP
	cur.osPct = clamp(r.osPct, 0, 100) or cur.osPct
	cur.minEP = clamp(r.minEP, 0, 100000) or cur.minEP
	cur.weekday = clamp(r.weekday, 1, 7) or cur.weekday
	if r.on ~= nil then cur.on = (r.on == true or r.on == 1) end
	return S.Put("lre", "rules", { dc = cur.decay, bg = cur.baseGP, os = cur.osPct, me = cur.minEP, wd = cur.weekday, on = cur.on and 1 or 0 }) and true or false
end

------------------------------------------------------------------ prices
-- The usual EPGP slot weights, by equip location; a location missing here (shirt, tabard, not worn) has no price.
EP.SLOT_WEIGHT = { INVTYPE_2HWEAPON = 2, INVTYPE_WEAPON = 1.5, INVTYPE_WEAPONMAINHAND = 1.5,
	INVTYPE_HEAD = 1, INVTYPE_CHEST = 1, INVTYPE_ROBE = 1, INVTYPE_LEGS = 1,
	INVTYPE_SHOULDER = 0.75, INVTYPE_HAND = 0.75, INVTYPE_WAIST = 0.75, INVTYPE_FEET = 0.75, INVTYPE_TRINKET = 0.75,
	INVTYPE_WRIST = 0.5, INVTYPE_NECK = 0.5, INVTYPE_CLOAK = 0.5, INVTYPE_FINGER = 0.5, INVTYPE_WEAPONOFFHAND = 0.5, INVTYPE_HOLDABLE = 0.5,
	INVTYPE_SHIELD = 0.5, INVTYPE_RANGED = 0.5, INVTYPE_RANGEDRIGHT = 0.5, INVTYPE_THROWN = 0.5, INVTYPE_RELIC = 0.5 }
EP.SCALE = 4.83
-- GP = 4.83 × 2^(level/26 + quality − 4) × slot weight, rounded; nil while the client does not know the item's
-- quality, level or slot (an unknown price is never made up).
function EP.FormulaPrice(item)
	local ok, _, _, quality, level, _, _, _, _, equipLoc = pcall(ns.ItemInfo, item)
	if not ok then return nil end
	quality, level, equipLoc = tonumber(ns.Plain(quality)), tonumber(ns.Plain(level)), ns.Plain(equipLoc)
	local w = equipLoc and EP.SLOT_WEIGHT[equipLoc]
	if not (w and quality and level) then return nil end
	return math.floor(EP.SCALE * 2 ^ (level / 26 + quality - 4) * w + 0.5)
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
	if not (item and gp and gp >= 0) then return false end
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
