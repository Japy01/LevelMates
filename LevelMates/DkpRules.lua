-- DkpRules.lua: the DKP mode's own settings (spec 2026-12-07), each one an officer's choice with a default: how
-- items go (a sealed bid, as before, or a fixed price from the EPGP price table), who wins at a fixed price (the most
-- points, a roll among those who can pay, or the master), what an off-spec win pays, zero-sum (what the winner pays
-- is shared among others, and between whom) and a weekly decay. The DKP book stays lk: the zero-sum shares and the
-- decay are ordinary adj entries there, so older clients sum the same balances.
-- Records, board records synced by guild outside instances and held inside:
--   lrd: the settings (id "rules"), officers only.
--   ldd: a week's decay done (id "d" .. the week's start), written before its entries; any officer may write it
--        again, so two officers applying the same week end with one copy everywhere.
-- Nothing here sends chat or whispers.
local _, ns = ...
local DR = {}
ns.DkpRules = DR
local L, C, R, S, LT = ns.L, ns.Comm, ns.Roster, ns.Sync, ns.Loot
DR.LIFE = 365 * 86400

local function me() return ns.Me() end
local function officer(name) return R.IsOfficer(name) or (name == me() and R.IAmOfficer()) end
local function changed() ns.Fire("LM_LOOT_CHANGED") end

DR.PRICINGS, DR.WINNERS, DR.ZERO_WHO = { "bid", "fixed" }, { "balance", "roll", "master" }, { "others", "all", "askers" }
local function oneOf(list, v) for _, x in ipairs(list) do if x == v then return v end end end
S.Define("lrd", { class = "board", life = DR.LIFE, writerOwns = true,
	fields = { pr = C.V.oneOf("bid", "fixed"), fw = C.V.oneOf("balance", "roll", "master"), os = C.V.int(0, 100), zs = C.V.int(0, 1),
		zw = C.V.oneOf("others", "all", "askers"), dc = C.V.int(0, 100) },
	accept = function(f, owner) return R.IsOfficer(owner) end,
	may = function(rec, who) return officer(who) end,
	onChange = changed })
-- (at, the week's start, and x, the percent: never e, v, id or o, which travel beside the data)
S.Define("ldd", { class = "board", life = DR.LIFE, fields = { at = C.V.int(0, 4000000000), x = C.V.int(1, 100) }, required = { "at", "x" },
	accept = function(f, owner) return officer(owner) end,
	may = function(rec, who) return officer(who) end,
	onChange = changed })

------------------------------------------------------------------ the rules
-- pricing ("bid" or "fixed"), winner at a fixed price ("balance", "roll", "master"), osPct (what an off-spec win
-- pays at a fixed price, % of the price; apart from EPGP's), zeroSum, zeroWho ("others", "all", "askers"), decay
-- (% a week, 0: none)
function DR.Rules()
	local rec = S.Get("lrd", "rules")
	local d = rec and rec.d or {}
	return { pricing = d.pr or "bid", winner = d.fw or "balance", osPct = d.os or 50, zeroSum = d.zs == 1, zeroWho = d.zw or "others", decay = d.dc or 0 }
end
local function clamp(v, lo, hi)
	v = tonumber(v)
	if not v then return nil end
	return math.max(lo, math.min(hi, math.floor(v)))
end
-- Officers only. Any of the six; an unknown value keeps what was there.
function DR.SetRules(r)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false end
	r = r or {}
	local cur = DR.Rules()
	cur.pricing = oneOf(DR.PRICINGS, r.pricing) or cur.pricing
	cur.winner = oneOf(DR.WINNERS, r.winner) or cur.winner
	cur.osPct = clamp(r.osPct, 0, 100) or cur.osPct
	if r.zeroSum ~= nil then cur.zeroSum = (r.zeroSum == true or r.zeroSum == 1) end
	cur.zeroWho = oneOf(DR.ZERO_WHO, r.zeroWho) or cur.zeroWho
	cur.decay = clamp(r.decay, 0, 100) or cur.decay
	return S.Put("lrd", "rules", { pr = cur.pricing, fw = cur.winner, os = cur.osPct, zs = cur.zeroSum and 1 or 0, zw = cur.zeroWho, dc = cur.decay }) and true or false
end
-- The live session's mode for the rules' mode: DKP at a fixed price is "dkpfix" (an older client refuses that
-- session whole and sees no card), the rest as they are.
function DR.SessionMode(mode)
	mode = mode or ns.LootRaid.Rules().mode
	if mode == "dkp" and DR.Rules().pricing == "fixed" then return "dkpfix" end
	return mode
end
-- A dkpfix session carries the winner rule and the off-spec percent in ls.b (a bid minimum means nothing at a fixed
-- price): winner index × 1000 + percent, so every card shows the master's prices and rolls when the rule says so.
local WINNER_CODE = { balance = 0, roll = 1, master = 2 }
function DR.PackSession()
	local r = DR.Rules()
	return WINNER_CODE[r.winner] * 1000 + r.osPct
end
function DR.UnpackSession(b)
	b = tonumber(b)
	if not b then return "balance", 50 end
	return DR.WINNERS[math.floor(b / 1000) + 1] or "balance", math.max(0, math.min(100, b % 1000))
end
-- A fixed price's cost by the answer: the EPGP table's price (formula or special price) for main, osPct of it
-- (default: the rules') for off-spec, rounded; nil without a price (it is typed, never guessed).
function DR.CostFor(item, response, osPct)
	local p = ns.Epgp.Price(item)
	if not p then return nil end
	if response == "os" then return math.floor(p * (osPct or DR.Rules().osPct) / 100 + 0.5) end
	return p
end

------------------------------------------------------------------ words
-- The DKP settings in sentences, for the rules' summary: how items go, zero-sum, the decay.
function DR.RulesText(minBid)
	local r = DR.Rules()
	local out = {}
	if r.pricing == "fixed" then out[1] = string.format(L.DKP_RULE_FIXED, L["DKP_WIN_" .. r.winner], r.osPct)
	else out[1] = string.format(L.LOOT_RULE_MINBID, minBid or ns.LootRaid.Rules().minBid) end
	if r.zeroSum then out[#out + 1] = L["DKP_RULE_ZS_" .. r.zeroWho] end
	if r.decay > 0 then out[#out + 1] = string.format(L.DKP_RULE_DECAY, r.decay, L["EPGP_DAY_" .. ns.Epgp.Rules().weekday]) end
	return table.concat(out, "\n")
end
