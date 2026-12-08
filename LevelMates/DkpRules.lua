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
S.Define("lrd", { class = "board", group = true, life = DR.LIFE, writerOwns = true,
	fields = { pr = C.V.oneOf("bid", "fixed"), fw = C.V.oneOf("balance", "roll", "master"), os = C.V.int(0, 100), zs = C.V.int(0, 1),
		zw = C.V.oneOf("others", "all", "askers"), dc = C.V.int(0, 100) },
	accept = function(f, owner) return R.IsOfficer(owner) end,
	may = function(rec, who) return officer(who) end,
	onChange = changed })
-- (at, the week's start, and x, the percent: never e, v, id or o, which travel beside the data)
S.Define("ldd", { class = "board", group = true, life = DR.LIFE, fields = { at = C.V.int(0, 4000000000), x = C.V.int(1, 100) }, required = { "at", "x" },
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
	if r.pricing == "fixed" then
		out[1] = string.format(L.DKP_RULE_FIXED, L["DKP_WIN_" .. r.winner], r.osPct)
		out[#out + 1] = ns.Epgp.SlotsText()   -- the price table's slot factors, when an officer changed them
	else out[1] = string.format(L.LOOT_RULE_MINBID, minBid or ns.LootRaid.Rules().minBid) end
	if r.zeroSum then out[#out + 1] = L["DKP_RULE_ZS_" .. r.zeroWho] end
	if r.decay > 0 then out[#out + 1] = string.format(L.DKP_RULE_DECAY, r.decay, ns.Epgp.ResetText()) end
	return table.concat(out, "\n")
end

------------------------------------------------------------------ zero-sum
-- Who is here: my group, me first; nobody outside a group (an award typed away from the raid shares nothing).
local function present()
	local ok, grouped = pcall(IsInGroup)
	if not (ok and ns.Plain(grouped)) then return {} end
	return ns.LootRaid.GroupNames()
end
-- Those who asked for an item in a session (any answer but pass), by name: for the askers' option.
function DR.Askers(byName)
	local out = {}
	for name, r in pairs(byName or {}) do if r.r ~= "pass" then out[#out + 1] = name end end
	table.sort(out)
	return out
end
-- Who gets a share of what the winner paid, by name: others (the group but the winner), all (the winner too),
-- askers (those who asked and did not win; without a session's answers, as others). fallback: the names to share
-- among when nobody else is present (a correction away from the raid: the old shares' receivers and the old winner).
function DR.Recipients(winner, who, askers, fallback)
	who = who or DR.Rules().zeroWho
	local list = (who == "askers" and askers) or present()
	if fallback and list ~= askers then
		local someone = false
		for _, name in ipairs(list) do if name ~= me() then someone = true; break end end
		if not someone then list = fallback end
	end
	local out, seen = {}, {}
	for _, name in ipairs(list) do
		if not seen[name] and (who == "all" or name ~= winner) then seen[name] = true; out[#out + 1] = name end
	end
	table.sort(out)
	return out
end
-- A cost split among names: the whole part each, the rest one by one to the first by name, so the shares add up to
-- the cost exactly. { { name, points } }, by name, shares of 0 left out.
function DR.Split(cost, names)
	local out, sorted = {}, {}
	for i, name in ipairs(names or {}) do sorted[i] = name end
	local n = #sorted
	cost = math.floor(tonumber(cost) or 0)
	if n == 0 or cost <= 0 then return out end
	table.sort(sorted)
	local each, rest = math.floor(cost / n), cost % n
	for i, name in ipairs(sorted) do
		local p = each + (i <= rest and 1 or 0)
		if p > 0 then out[#out + 1] = { name = name, points = p } end
	end
	return out
end
-- A share's id: from the spend and the person, the same on every try.
function DR.ShareId(spendId, name) return LT.OperationId("zs:" .. spendId, name) end
-- After a DKP spend (an award's cost): the cost shared out as adj entries, found again by their ids (they carry no
-- f: an older client's refund check would take a share pointing to the spend for its refund). opts: always (a
-- correction of a shared award: shared whatever the rule says now), who (default: the rules'), askers (a session's,
-- see DR.Askers), fallback (see DR.Recipients). Returns how many shares are written (a retry finds them written and
-- adds none).
function DR.ZeroSum(spendId, opts)
	opts = opts or {}
	if not (opts.always or DR.Rules().zeroSum) then return 0 end
	local rec = S.Get("lk", spendId)
	if not (rec and rec.d.k == "spend" and rec.d.p < 0) then return 0 end
	local d = rec.d
	local reason = ns.CutUtf8(string.format(L.DKP_ZS_REASON, d.r), 80)
	local n = 0
	for _, s in ipairs(DR.Split(-d.p, DR.Recipients(d.w, opts.who, opts.askers, opts.fallback))) do
		if LT.Post(s.name, s.points, "adj", reason, { item = d.i, raid = d.g, operation = "zs:" .. spendId }) then n = n + 1 end
	end
	return n
end
-- A spend's shares (live entries): the share id of the spend and each person in the book, looked up once a person.
function DR.Shares(spendId)
	local out = {}
	if not spendId then return out end
	local seen = {}
	for _, rec in ipairs(S.List("lk")) do
		local w = rec.d.w
		if w and not seen[w] then
			seen[w] = true
			local share = S.Get("lk", DR.ShareId(spendId, w))
			if share and share.d.w == w and share.d.k ~= "refund" then out[#out + 1] = share end
		end
	end
	table.sort(out, function(a, b) return a.d.w < b.d.w end)
	return out
end
function DR.HasShares(spendId) return #DR.Shares(spendId) > 0 end
-- Each share taken back with a refund, once (the refund points to the share: LT.Refund's own check). A share whose
-- receiver has spent it cannot be taken back (balances never go below 0): returns those names, by name, and how many
-- came back; the caller says it once, and a later refund of the spend tries those again.
function DR.UndoShares(spendId, reason)
	local failed, n = {}, 0
	for _, rec in ipairs(DR.Shares(spendId)) do
		local back = false
		for _, r in ipairs(S.List("lk")) do if r.d.f == rec.id then back = true; break end end
		if not back then
			-- checked here, not left to LT.Post: its low-balance line per share would bury the one message
			if LT.Balance(rec.d.w) < rec.d.p then failed[#failed + 1] = rec.d.w
			elseif LT.Refund(rec.id, reason) then n = n + 1
			else failed[#failed + 1] = rec.d.w end
		end
	end
	return failed, n
end

------------------------------------------------------------------ the weekly decay
-- One a week, at EPGP's reset (lre.wd and lre.rh, EP.WeekStart): each person with points above 0 at the reset gets an
-- adj entry of -floor(balance at the reset × percent / 100) (none when that is 0). The balance at the reset is the
-- sum of their entries written before it (v < the week's start): points earned after the reset are not cut, however
-- late the click. An earlier week's decay entry belongs to that week even when it was written after this reset (its
-- decay applied or completed late): it counts, known by its id (an earlier week's mark, ldd, and the person), so the
-- cut starts from the balance after it. Entries, not a multiplier as in EPGP, so older clients see the same balances.
-- The week's mark (ldd) is written first; each entry's id comes from the week and the person, so a second click writes
-- only the entries still missing (a click that stopped half-way is completed) and two officers end with one entry per
-- person.
local function markId(start) return "d" .. tostring(start) end
-- The mark of the week that started at start, or nil.
function DR.DecayOf(start) return S.Get("ldd", markId(start)) end
-- Who the decay of the week that started at start still owes an entry: { { name, cut } }, by name. cut is pct (default:
-- the week's mark's, else the rules') of the balance at the reset, floored, and never more than the balance now (a
-- balance never goes below 0); those whose entry for the week is there are left out.
function DR.DecayPending(start, pct)
	local mark = DR.DecayOf(start)
	pct = pct or (mark and mark.d.x) or DR.Rules().decay
	local earlier = {}   -- the weeks before this one with a decay mark
	for _, m in ipairs(S.List("ldd")) do if m.d.at < start then earlier[#earlier + 1] = m.d.at end end
	local function earlierDecay(rec)
		if rec.d.k ~= "adj" or rec.d.p >= 0 then return false end
		for _, w in ipairs(earlier) do if rec.id == LT.OperationId("dkpdecay:" .. w, rec.d.w) then return true end end
		return false
	end
	local at, now = {}, {}
	for _, rec in ipairs(S.List("lk")) do
		local d = rec.d
		now[d.w] = (now[d.w] or 0) + d.p
		if (rec.v or 0) < start or earlierDecay(rec) then at[d.w] = (at[d.w] or 0) + d.p end
	end
	local out, store = {}, S.Store("lk")
	for name, total in pairs(at) do
		local cut = math.min(math.floor(total * pct / 100), now[name] or 0)
		if cut > 0 and not store[LT.OperationId("dkpdecay:" .. start, name)] then out[#out + 1] = { name = name, cut = cut } end
	end
	table.sort(out, function(a, b) return a.name < b.name end)
	return out
end
-- The decay of the week that started at start (default: this week's), an officer's click: the mark when missing, then
-- every entry still missing (at the mark's percent when the mark was there). Returns the mark's id and how many
-- entries were written, or false and why ("officer", "off", "done": the mark and every entry are there, "bad").
function DR.ApplyDecay(start)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false, "officer" end
	local pct = DR.Rules().decay
	if pct <= 0 then return false, "off" end
	start = tonumber(start) or ns.Epgp.WeekStart()
	local id = markId(start)
	local mark = S.Get("ldd", id)
	if mark then pct = mark.d.x
	elseif not S.Put("ldd", id, { at = start, x = pct }) then return false, "bad" end
	local pending = DR.DecayPending(start, pct)
	if mark and #pending == 0 then return false, "done" end
	local reason = string.format(L.DKP_DECAY_REASON, pct)
	local n = 0
	for _, s in ipairs(pending) do
		if LT.Post(s.name, -s.cut, "adj", reason, { operation = "dkpdecay:" .. start }) then n = n + 1 end
	end
	return id, n
end
-- The decay cuts the balances at the reset as this client holds them: never on a ledger still arriving. Not in the
-- first DR.SETTLE seconds after login (a catch-up may not have started yet) nor while a catch-up of lk is arriving.
-- DR.loginAt: set at the first LM_WORLD of this session (a test moves it back).
DR.SETTLE = 300
DR.loginAt = nil
-- Is the reminder due: an officer outside instances, in DKP, a decay above 0, this week's mark missing (a week marked
-- with entries missing is completed from the Rules page), not silenced here for it, the ledger settled. Returns true
-- and the week's start, or false ("settling" when only the ledger is missing).
function DR.DecayDue()
	if not (DR.Rules().decay > 0 and ns.LootRaid.Rules().mode == "dkp" and officer(me())) then return false end
	local ok, inside = pcall(IsInInstance)
	if ok and ns.Plain(inside) then return false end
	local start = ns.Epgp.WeekStart()
	if DR.DecayOf(start) or (ns.char and ns.char.dkpSkip == start) then return false end
	if not DR.loginAt or GetTime() - DR.loginAt < DR.SETTLE or S.CatchingUp("lk") then return false, "settling" end
	return true, start
end
-- The reminder, once a session for a week: Apply, Later (asked again next session), Not this week. While the ledger
-- settles it looks again a minute later (one wait at a time).
DR.asked = nil
local waiting = false
function DR.CheckDecay()
	local due, start = DR.DecayDue()
	if not due and start == "settling" and not waiting then
		waiting = true
		C_Timer.After(60, function() waiting = false; DR.CheckDecay() end)
	end
	if not due or DR.asked == start then return false end
	DR.asked = start
	StaticPopupDialogs["LEVELMATES_DKP_DECAY"] = StaticPopupDialogs["LEVELMATES_DKP_DECAY"] or {
		text = L.DKP_DECAY_ASK, button1 = L.EPGP_DECAY_APPLY, button2 = L.EPGP_DECAY_LATER, button3 = L.EPGP_DECAY_SKIP,
		timeout = 0, whileDead = true, hideOnEscape = true,
		OnAccept = function(_, data) if DR.ApplyDecay(data) then ns.Say(L.EPGP_DECAY_DONE, DR.Rules().decay) end end,
		OnCancel = function() end,
		OnAlt = function(_, data) if ns.char then ns.char.dkpSkip = data end end,
	}
	StaticPopup_Show("LEVELMATES_DKP_DECAY", tostring(DR.Rules().decay), nil, start)
	return true
end
ns.On("LM_WORLD", function()
	DR.loginAt = DR.loginAt or GetTime()
	ns.Every("dkpDecay", 3600, DR.CheckDecay)   -- a reset passing while playing
	C_Timer.After(10, DR.CheckDecay)
end)

------------------------------------------------------------------ the fixed price's order
-- The master's list at a fixed price (decision 2): main who can pay, main who cannot, off-spec who can, off-spec
-- who cannot, the silent, passes. Within each group: balance (most first) with "balance", the roll (highest first,
-- no roll last) with "roll", only the name with "master"; ties by name. An unknown price counts as payable (it is
-- typed at Give). Sorts list ({ name }) in place and marks each entry's cantPay; returns { [name] = { group, cost } }.
function DR.Group(answer, cost, balance)
	local r = answer and answer.r
	if r == "main" or r == "os" then return (r == "main" and 1 or 3) + ((cost == nil or balance >= cost) and 0 or 1) end
	if r == "pass" then return 6 end
	return 5
end
function DR.Order(list, answerOf, item, winner, osPct)
	local info = {}
	for _, c in ipairs(list) do
		local a = answerOf(c.name)
		local cost = DR.CostFor(item, a and a.r == "os" and "os" or "main", osPct)
		local balance = LT.Balance(c.name)
		local group = DR.Group(a, cost, balance)
		-- a roll the master did not see (ok false) after every seen one
		info[c.name] = { group = group, cost = cost, balance = balance, roll = (a and a.m and a.v) and (a.v + (a.ok == false and 0 or 1000)) or -1 }
		c.cantPay = group == 2 or group == 4
	end
	table.sort(list, function(x, y)
		local a, b = info[x.name], info[y.name]
		if a.group ~= b.group then return a.group < b.group end
		if winner == "roll" then if a.roll ~= b.roll then return a.roll > b.roll end
		elseif winner ~= "master" then if a.balance ~= b.balance then return a.balance > b.balance end end
		return x.name < y.name
	end)
	return info
end
