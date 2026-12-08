-- Loot.lua: the raid loot's book, kept by everyone and written by officers (spec 2026-10-16, decisions 3 and 4).
-- Two kinds of record:
--   lk: an entry of the points ledger, append-only: who, ±points, kind (att attendance, boss, spend, adj adjustment,
--       refund), reason, maybe an item, a raid, and the entry it undoes. A balance is the sum of someone's entries.
--       Nothing is edited or deleted: a mistake gets an opposite entry that points to the original.
--   la: an award of an item to someone: the boss it came from (an encounter or a corpse, else unknown), how its
--       hand-over was proven (ml master loot from a click, trade, chat line, manual) and its state: aw awarded, rc
--       received, eq equipped, x cancelled, c corrected (replaced by a newer award that points back).
-- Both are board records synced by guild outside instances (the record layer holds them inside). Nothing here sends
-- chat or whispers.
local _, ns = ...
local LT = {}
ns.Loot = LT
local L, C, R, S = ns.L, ns.Comm, ns.Roster, ns.Sync
LT.LEDGER_LIFE, LT.AWARD_LIFE = 365 * 86400, 180 * 86400
LT.KINDS = { att = true, boss = true, spend = true, adj = true, refund = true }
LT.NEXT = { aw = { rc = true, eq = true, x = true, c = true }, rc = { eq = true, x = true, c = true }, eq = { c = true }, x = {}, c = {} }

local function me() return ns.Me() end
local function officer(name) return R.IsOfficer(name) or (name == me() and R.IAmOfficer()) end
-- Saved across reloads; also check retained records for migrated/reset counters and clock repeats.
-- Keep the historical wire format and stay within the 24-byte record/reference limit.
local function newId(prefix)
	local id
	repeat
		local seq = tonumber(ns.char.lootSeq)
		if not seq or seq < 0 or seq >= 2147483647 or seq ~= math.floor(seq) then seq = 0 end
		ns.char.lootSeq = seq + 1
		id = string.format("%s%s%x%x", prefix, ns.NameKey(me()):sub(1, 6), time() % 100000, ns.char.lootSeq)
	until not S.Store("lk")[id] and not S.Store("la")[id] and not S.Store("lp")[id] and not S.Store("le")[id]
	return id
end
LT.NewId = newId   -- the EPGP book (Epgp.lua) makes its ids the same way, from the same counter
local function changed() ns.Fire("LM_LOOT_CHANGED") end

S.Define("lk", { class = "board", group = true, life = LT.LEDGER_LIFE, relayMax = 5000,   -- a raid night is ~225 entries: whoever joins late still gets whole balances for many nights
	fields = { w = C.V.text(48), p = C.V.int(-100000, 100000), k = C.V.oneOf("att", "boss", "spend", "adj", "refund"), r = C.V.text(80),
		i = C.V.int(1, 999999), g = C.V.word(24), f = C.V.word(24) },
	required = { "w", "p", "k", "r" },
	accept = function(f, owner) return officer(owner) end,
	-- An operation's entry (ka + 16 hex: a boss, a zero-sum share, a DKP decay) has the same id for every officer: any
	-- officer's newer copy replaces another's, so two officers writing it end with one copy on every client. Only a
	-- copy of the same entry (f, the new data: the same person and kind), never someone else's points under that id.
	may = function(rec, who, f)
		local id = tostring(rec.id)
		return rec.o == who or (officer(who) and #id == 18 and id:sub(1, 2) == "ka" and rec.d ~= nil and rec.d.k ~= "spend" and rec.d.k ~= "refund"
			and f ~= nil and f.w == rec.d.w and f.k == rec.d.k)
	end,
	onChange = changed })
S.Define("la", { class = "board", group = true, life = LT.AWARD_LIFE, relayMax = 500,
	fields = { i = C.V.int(1, 999999), to = C.V.text(48), b = C.V.text(60), en = C.V.int(0, 100000), s = C.V.oneOf("aw", "rc", "eq", "x", "c"),
		pf = C.V.oneOf("ml", "trade", "chat", "manual"), c = C.V.int(0, 100000), g = C.V.word(24), f = C.V.word(24), k = C.V.word(24), at = C.V.int(0, 4000000000), r = C.V.text(80) },
	required = { "i", "to", "s" },
	accept = function(f, owner) return officer(owner) end,
	may = function(rec, who) return rec.o == who or officer(who) end,   -- any officer may move an award on
	onChange = changed })

-- The paper doll slot an item goes in, from its equip location (nil when it is not worn).
local INV_SLOT = { INVTYPE_HEAD = 1, INVTYPE_NECK = 2, INVTYPE_SHOULDER = 3, INVTYPE_BODY = 4, INVTYPE_CHEST = 5, INVTYPE_ROBE = 5, INVTYPE_WAIST = 6,
	INVTYPE_LEGS = 7, INVTYPE_FEET = 8, INVTYPE_WRIST = 9, INVTYPE_HAND = 10, INVTYPE_FINGER = 11, INVTYPE_TRINKET = 13, INVTYPE_CLOAK = 15,
	INVTYPE_WEAPON = 16, INVTYPE_2HWEAPON = 16, INVTYPE_WEAPONMAINHAND = 16, INVTYPE_SHIELD = 17, INVTYPE_WEAPONOFFHAND = 17, INVTYPE_HOLDABLE = 17,
	INVTYPE_RANGED = 18, INVTYPE_RANGEDRIGHT = 18, INVTYPE_THROWN = 18, INVTYPE_RELIC = 18, INVTYPE_TABARD = 19 }
function LT.SlotOf(item)
	local invType = select(9, ns.ItemInfo(item))
	return invType and INV_SLOT[invType]
end

------------------------------------------------------------------ soft reserves
-- One round a night, opened by an officer (lro, eight hours); a reserve (lr) is one item in one's own name (its id
-- is made from the name: nobody reserves for another). Over the limit is shown, never blocked.
LT.RESERVE_LIFE = 8 * 3600
S.Define("lro", { class = "board", group = true, life = LT.RESERVE_LIFE, writerOwns = true, fields = { on = C.V.int(0, 1) }, required = { "on" },
	accept = function(f, owner) return officer(owner) end,
	may = function(rec, who) return officer(who) end,
	onChange = changed })
local function reserveId(name, item) return "v" .. ns.NameKey(name) .. tostring(item) end
S.Define("lr", { class = "board", group = true, life = LT.RESERVE_LIFE, fields = { i = C.V.int(1, 999999), b = C.V.text(60) }, required = { "i" },
	idOwner = function(id, owner) return id:sub(2, 9) == ns.NameKey(owner) end,
	onChange = changed })
-- An officer's list for the round ("Name: item, item" per line): one record per person, officer-written, beside
-- what each one reserved for themselves.
S.Define("lrl", { class = "board", group = true, life = LT.RESERVE_LIFE, writerOwns = true, fields = { n = C.V.text(48), i = C.V.idlist(80) }, required = { "n", "i" },
	accept = function(f, owner) return officer(owner) end,
	may = function(rec, who) return officer(who) end,
	onChange = changed })
-- "Name: item, item" lines (links or numbers) into records; how many people were listed.
function LT.SetReserveList(text)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return 0 end
	local n = 0
	for line in tostring(text or ""):gmatch("[^\r\n]+") do
		local name, rest = line:match("^%s*([^:]-)%s*:%s*(.-)%s*$")
		if name and name ~= "" then
			local ids, seen = {}, {}
			for piece in rest:gmatch("[^,]+") do
				local id = ns.Wishlist.ItemId(piece) or tonumber(strtrim(piece))
				if id and id >= 1 and id <= 999999 and not seen[id] then seen[id] = true; ids[#ids + 1] = tostring(math.floor(id)) end
			end
			name = ns.ShortName(strtrim(name))
			if #ids > 0 and S.Put("lrl", "l" .. ns.NameKey(name), { n = name, i = table.concat(ids, ",") }) then n = n + 1 end
		end
	end
	return n
end
function LT.ReservesOpen()
	local rec = S.Get("lro", "round")
	return rec ~= nil and rec.d.on == 1
end
function LT.OpenReserves()
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false end
	if LT.ReservesOpen() then return true end   -- one round at a time: SR+ (SrPlus.lua) knows a round by its opening
	return S.Put("lro", "round", { on = 1 }) and true or false
end
function LT.CloseReserves()
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false end
	if not LT.ReservesOpen() then return false end
	if ns.SrPlus then ns.SrPlus.Lock() end   -- a round closed before any loot is locked now (SR+'s history)
	return S.Remove("lro", "round") and true or false
end
-- Everyone's live reserves while the round is open: { name, i, t }, by name then item.
-- Everyone's reserves (their own and the officer's list), in name order; the same item by two or more is
-- "disputed", and whatever goes past the per-person limit (oldest first) is "over": seen by all, stopped by none.
function LT.Reserves()
	local out = {}
	if not LT.ReservesOpen() then return out end
	local seen = {}
	for _, rec in ipairs(S.List("lr")) do seen[rec.o .. "/" .. rec.d.i] = true; out[#out + 1] = { name = rec.o, i = rec.d.i, b = rec.d.b, t = rec.v } end
	for _, rec in ipairs(S.List("lrl")) do
		for id in tostring(rec.d.i or ""):gmatch("%d+") do
			local item = tonumber(id)
			if not seen[rec.d.n .. "/" .. item] then seen[rec.d.n .. "/" .. item] = true; out[#out + 1] = { name = rec.d.n, i = item, t = rec.v, listed = true } end
		end
	end
	local limit = ns.LootRaid and ns.LootRaid.Rules().reserves or 2
	local byItem, byName = {}, {}
	for _, r in ipairs(out) do byItem[r.i] = (byItem[r.i] or 0) + 1; byName[r.name] = byName[r.name] or {}; table.insert(byName[r.name], r) end
	for _, list in pairs(byName) do
		table.sort(list, function(a, b) return (a.t or 0) < (b.t or 0) end)
		for k, r in ipairs(list) do r.over = k > limit end
	end
	for _, r in ipairs(out) do r.disputed = byItem[r.i] > 1 end
	table.sort(out, function(a, b) if a.name ~= b.name then return a.name < b.name end; return a.i < b.i end)
	return out
end
function LT.ReservedBy(item)
	local names = {}
	for _, r in ipairs(LT.Reserves()) do if r.i == item then names[#names + 1] = r.name end end
	table.sort(names)
	return names
end
-- Mine, oldest first, those past the limit marked over.
function LT.MyReserves()
	local out = {}
	for _, r in ipairs(LT.Reserves()) do if r.name == me() then out[#out + 1] = r end end
	table.sort(out, function(a, b) return a.t < b.t end)
	local limit = ns.LootRaid and ns.LootRaid.Rules().reserves or 2
	for k, r in ipairs(out) do r.over = k > limit end
	return out
end
-- From a click: one item of mine. Refused without a round, or twice the same item.
function LT.Reserve(item, boss)
	item = tonumber(item)
	if not item then return false end
	if not LT.ReservesOpen() then ns.Say(L.LOOT_NO_ROUND); return false end
	if S.Get("lr", reserveId(me(), item)) then return false end
	return S.Put("lr", reserveId(me(), item), { i = item, b = boss }) and true or false
end
function LT.Unreserve(item)
	item = tonumber(item)
	return item ~= nil and S.Remove("lr", reserveId(me(), item)) and true or false
end

------------------------------------------------------------------ the ledger
-- total, earned, spent of someone
function LT.Balance(name)
	local total, earned, spent = 0, 0, 0
	for _, rec in ipairs(S.List("lk")) do
		local d = rec.d
		if d.w == name then
			total = total + d.p
			if d.p > 0 then earned = earned + d.p else spent = spent - d.p end
		end
	end
	return total, earned, spent
end
-- everyone with an entry: { name, total, earned, spent, last }, highest first
function LT.Standings()
	local by, out = {}, {}
	for _, rec in ipairs(S.List("lk")) do
		local d = rec.d
		local e = by[d.w]
		if not e then e = { name = d.w, total = 0, earned = 0, spent = 0, last = 0 }; by[d.w] = e; out[#out + 1] = e end
		e.total = e.total + d.p
		if d.p > 0 then e.earned = e.earned + d.p else e.spent = e.spent - d.p end
		e.last = math.max(e.last, rec.v or 0)
	end
	table.sort(out, function(a, b) if a.total ~= b.total then return a.total > b.total end; return a.name < b.name end)
	return out
end
-- someone's entries, newest first: the data plus id, by (the author) and v (when)
function LT.Ledger(name)
	local out = {}
	for _, rec in ipairs(S.List("lk")) do
		if rec.d.w == name then
			local e = {}
			for k, v in pairs(rec.d) do e[k] = v end
			e.id, e.by, e.v = rec.id, rec.o, rec.v
			out[#out + 1] = e
		end
	end
	table.sort(out, function(a, b) if a.v ~= b.v then return a.v > b.v end; return a.id > b.id end)
	return out
end
-- The id of the one entry an operation (a boss kill, a bounty's claim) writes for someone: the same on every client.
function LT.OperationId(operation, who) return "ka" .. S.OwnerRecordId(operation .. ":" .. who) end
-- An entry (a click of an officer). opts: item, raid, ref. Nobody goes below zero. Returns the entry's id, or
-- false and why ("officer", "bad", "low").
function LT.Post(who, points, kind, reason, opts)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false, "officer" end
	points = tonumber(points)
	reason = strtrim(tostring(reason or ""))
	if not (who and who ~= "" and points and points == math.floor(points) and points ~= 0 and LT.KINDS[kind] and reason ~= "") then return false, "bad" end
	if points < 0 and LT.Balance(who) + points < 0 then ns.Say(L.LOOT_LOW, who, LT.Balance(who)); return false, "low" end
	opts = opts or {}
	local id
	if opts.operation then
		if kind ~= "att" and kind ~= "boss" and kind ~= "adj" then return false, "bad" end   -- adj: a bounty's DKP, once per claim
		id = LT.OperationId(opts.operation, who)
		local existing = S.Store("lk")[id]
		if existing then
			local d = existing.d
			if d and d.w == who and d.k == kind and d.p == points and d.g == opts.raid then return id end
			return false, "conflict"
		end
	else
		id = newId("k")
	end
	if not S.Put("lk", id, { w = who, p = points, k = kind, r = reason, i = opts.item, g = opts.raid, f = opts.ref }) then return false, "bad" end
	return id
end
-- The same entry for several people (everyone present at a boss).
function LT.PostAll(names, points, kind, reason, opts)
	local n = 0
	for _, name in ipairs(names or {}) do if LT.Post(name, points, kind, reason, opts) then n = n + 1 end end
	return n
end
-- An opposite entry that points to the original; once per entry. A spend's zero-sum shares are taken back with it
-- (spec 2026-12-07); those whose receiver spent them are named in one line, and refunding the spend again (its own
-- refund is "done") tries them again, each share still refunded once.
function LT.Refund(entryId, reason)
	local rec = S.Get("lk", entryId)
	if not rec then return false, "bad" end
	local id, why
	for _, r in ipairs(S.List("lk")) do if r.d.f == entryId then id, why = false, "done"; break end end
	if why ~= "done" then id, why = LT.Post(rec.d.w, -rec.d.p, "refund", reason or L.LOOT_REFUND, { item = rec.d.i, raid = rec.d.g, ref = entryId }) end
	if (id or why == "done") and rec.d.k == "spend" and ns.DkpRules and officer(me()) then
		local failed = ns.DkpRules.UndoShares(entryId, reason)
		if #failed > 0 then ns.Say(L.DKP_ZS_UNDO_LOW, #failed, table.concat(failed, ", ")) end
	end
	return id, why
end

-- The standings as plain text (for Discord): one line each.
-- The awards of one raid (tonight's), newest last, as lines for Discord: "item: who (cost)".
function LT.NightText(raidId)
	local lines = { string.format(L.LOOT_NIGHT_TITLE, date("%d/%m/%Y")) }
	local list = {}
	for _, a in ipairs(LT.History()) do if (not raidId or a.g == raidId) and a.s ~= "x" and a.s ~= "c" then list[#list + 1] = a end end
	for i = #list, 1, -1 do
		local a = list[i]
		local unit = a.k and a.k:sub(1, 1) == "e" and L.EPGP_GP or L.LOOT_PTS   -- an EPGP entry costs GP, not points
		lines[#lines + 1] = string.format("%s: %s%s%s", ns.ItemInfo(a.i) or ("#" .. a.i), a.to, (a.c or 0) > 0 and (" (" .. a.c .. " " .. unit .. ")") or "", a.b and (" · " .. a.b) or "")
	end
	if #lines == 1 then lines[2] = L.LOOT_HISTORY_EMPTY end
	local bench = ns.Standby and ns.Standby.NightLine(raidId)   -- who was paid as bench (spec 2026-12-08, block 5)
	if bench then lines[#lines + 1] = bench end
	return table.concat(lines, "\n")
end
-- The raid tonight's text is about: the open one, else the most recent award's.
function LT.LastRaidId()
	if ns.LootRaid and ns.LootRaid.raid then return ns.LootRaid.raid.id end
	for _, a in ipairs(LT.History()) do if a.g then return a.g end end
	return nil
end
-- Who got an item last (a live award), and when.
function LT.LastAwardOf(itemId)
	for _, a in ipairs(LT.History()) do if a.i == itemId and a.s ~= "x" and a.s ~= "c" then return a end end
	return nil
end
-- Item tooltips anywhere in the game: who got it last.
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
		if not ns.db or (tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip) or type(data) ~= "table" or not data.id then return end
		local a = LT.LastAwardOf(data.id)
		if a then tooltip:AddLine(string.format(L.LOOT_TOOLTIP_LAST, a.to, a.at and ns.Journal.Short(math.max(0, GetServerTime() - a.at)) or "?"), 1, 0.82, 0) end
	end)
end
function LT.StandingsText()
	local lines = { string.format(L.LOOT_COPY_TITLE, date("%d/%m/%Y")) }
	for _, s in ipairs(LT.Standings()) do lines[#lines + 1] = string.format("%s: %d (%s)", s.name, s.total, string.format(L.LOOT_EARNED_SPENT, s.earned, s.spent)) end
	if #lines == 1 then lines[2] = L.LOOT_EMPTY end
	return table.concat(lines, "\n")
end

------------------------------------------------------------------ awards
local function award(id) local rec = S.Get("la", id); return rec and rec.d, rec end
local function put(id, d) return S.Put("la", id, d) end
-- An item to someone (a click of the master looter or an officer). opts: boss, enc, proof, cost, raid, reason,
-- response (main or os, EPGP), ledger ("dkp" or "ep"; by default the mode's: EPGP charges GP), zeroSum and askers
-- (DKP, spec 2026-12-07: nil, the rules' mode decides; true, the session was DKP; "always", a correction of a
-- shared award; false, never; askers, those who asked in the session; zeroFallback, who shares when nobody else is
-- present, see DkpRules.Recipients), sk (SK, spec 2026-12-08: the list the win goes in, "main" or "os") and skFrom
-- (a correction: the corrected win's { at, s }). A DKP cost is a spend entry first: too
-- expensive, nothing happens; with zero-sum on it is then shared out. An EPGP cost is a GP entry: no balance needed.
function LT.Award(itemId, to, opts)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false, "officer" end
	opts = opts or {}
	itemId = tonumber(itemId)
	if not (itemId and to and to ~= "") then return false, "bad" end
	local ledger = opts.ledger or (ns.LootRaid and ns.LootRaid.Rules().mode == "epgp" and "ep") or "dkp"
	local entry
	if (opts.cost or 0) > 0 then
		local name = ns.ItemInfo(itemId) or ("#" .. itemId)
		if ledger == "ep" then
			entry = ns.Epgp.Post(to, 0, opts.cost, "gp", name, { item = itemId, raid = opts.raid, response = opts.response })
			if not entry then return false, "bad" end
		else
			entry = LT.Post(to, -opts.cost, "spend", name, { item = itemId, raid = opts.raid })
			if not entry then return false, "low" end
		end
	end
	local id = newId("a")
	if not put(id, { i = itemId, to = to, b = opts.boss, en = opts.enc, s = "aw", pf = opts.proof or "manual", c = opts.cost or 0, g = opts.raid, f = opts.ref, k = entry, at = time() }) then return false, "bad" end
	if ns.SrPlus then ns.SrPlus.Won(to, itemId, id) end   -- SR+: the win resets the bonus, apart from la's relay window
	if opts.sk and ns.SuicideKings then ns.SuicideKings.Won(to, itemId, id, opts.sk, opts.skFrom) end   -- SK: a win on the list
	if entry and ledger ~= "ep" and ns.DkpRules then
		local zs = opts.zeroSum
		if zs == nil then zs = ns.LootRaid and ns.LootRaid.Rules().mode == "dkp" end
		if zs then ns.DkpRules.ZeroSum(entry, { always = zs == "always", askers = opts.askers, fallback = opts.zeroFallback }) end
	end
	return id
end
-- An award's cost back, from whichever book charged it (an lk entry, or an le one in EPGP).
function LT.RefundAny(entryId, reason)
	if S.Get("lk", entryId) then return LT.Refund(entryId, reason) end
	if ns.Epgp and ns.Epgp.IsEntry(entryId) then return ns.Epgp.Refund(entryId, reason) end
	return false, "bad"
end
local function move(id, state, extra)
	local d = award(id)
	if not d or not LT.NEXT[d.s][state] then return false end
	local n = {}
	for k, v in pairs(d) do n[k] = v end
	n.s = state
	for k, v in pairs(extra or {}) do n[k] = v end
	return put(id, n)
end
function LT.Confirm(id, proof) return move(id, "rc", { pf = proof }) end
function LT.Equipped(id) return move(id, "eq") end
-- Cancelled: the cost comes back.
function LT.Cancel(id, reason)
	local d = award(id)
	if not d or not move(id, "x", { r = reason }) then return false end
	if d.k then LT.RefundAny(d.k, reason) end
	if ns.SrPlus then ns.SrPlus.Unwon(d.to, d.i, id, d.at) end
	if ns.SuicideKings and not d.k then ns.SuicideKings.Unwon(d.to, d.i, id, d.at) end   -- SK: the winner back (an award with a cost is never SK's)
	return true
end
-- Corrected: the old one marked, a new award to someone else that points back; the cost moves with it, in the
-- book that charged it (a correction in DKP mode of an EPGP award still moves GP).
function LT.Correct(id, newTo, reason)
	local d = award(id)
	if not d or not LT.NEXT[d.s].c then return false end
	-- The book comes from the entry id (EPGP entries are made with prefix "e", DKP ones "k"): known even if the entry has not synced here.
	local ledger = d.k and (d.k:sub(1, 1) == "e" and "ep" or "dkp") or nil
	local shared = ledger == "dkp" and ns.DkpRules and ns.DkpRules.HasShares(d.k)   -- shared before: shared again, to the new winner's others
	-- Away from the raid nobody is present: the old receivers and the old winner share it then, or the points vanish.
	local fallback
	if shared then
		fallback = { d.to }
		for _, rec in ipairs(ns.DkpRules.Shares(d.k)) do fallback[#fallback + 1] = rec.d.w end
	end
	-- SK: the win moves to the new winner, at the corrected one's moment and with who was present then
	local win = ns.SuicideKings and ns.SuicideKings.WinOf(id)
	local n = LT.Award(d.i, newTo, { boss = d.b, enc = d.en, proof = "manual", cost = d.c, raid = d.g, ref = id, reason = reason, ledger = ledger,
		zeroSum = shared and "always" or false, zeroFallback = fallback, sk = win and win.d.l, skFrom = win and { at = win.d.at, s = win.d.s or "" } })
	if not n then return false end
	move(id, "c", { r = reason })
	if d.k then LT.RefundAny(d.k, reason) end
	if ns.SrPlus then ns.SrPlus.Unwon(d.to, d.i, id, d.at) end
	if ns.SuicideKings and not d.k then ns.SuicideKings.Unwon(d.to, d.i, id, d.at) end
	return n
end
-- Live awards, newest first: the data plus id and by.
function LT.History(search)
	local q, out = strtrim(tostring(search or "")):lower(), {}
	for _, rec in ipairs(S.List("la")) do
		local e = {}
		for k, v in pairs(rec.d) do e[k] = v end
		e.id, e.by = rec.id, rec.o
		local name = ns.ItemInfo(e.i)
		if q == "" or (e.to or ""):lower():find(q, 1, true) or (name and name:lower():find(q, 1, true)) or (e.b and e.b:lower():find(q, 1, true)) then out[#out + 1] = e end
	end
	table.sort(out, function(a, b) if (a.at or 0) ~= (b.at or 0) then return (a.at or 0) > (b.at or 0) end; return a.id > b.id end)
	return out
end
-- +1: items received (or equipped) of epic quality or better, counted per person (an item whose quality the client
-- does not know yet does not count).
LT.PLUS_ONE_QUALITY = 4
-- an item's quality: what the client says, else read off its link's colour (the client may not have the item yet)
local QUALITY_OF_COLOUR = { ["9d9d9d"] = 0, ffffff = 1, ["1eff00"] = 2, ["0070dd"] = 3, a335ee = 4, ff8000 = 5, e6cc80 = 6 }
local function quality(id)
	local _, link, q = ns.ItemInfo(id)
	if q then return q end
	local hex = link and tostring(link):match("^|c%x%x(%x%x%x%x%x%x)")
	return hex and QUALITY_OF_COLOUR[hex:lower()]
end
-- Officer adjustments to someone's +1 (a main change, a mistake), with a reason: their own record kind.
S.Define("lp", { class = "board", group = true, life = LT.AWARD_LIFE, fields = { w = C.V.text(48), p = C.V.int(-100, 100), r = C.V.text(80) }, required = { "w", "p" },
	accept = function(f, owner) return officer(owner) end,
	onChange = changed })
function LT.AdjustPlusOne(name, points, reason)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false end
	points = tonumber(points)
	if not points or points == 0 or not name or name == "" then return false end
	return S.Put("lp", newId("p"), { w = name, p = math.floor(points), r = strtrim(tostring(reason or "")):sub(1, 80) }) and true or false
end
-- A player's family for the +1: themselves and their alts (what they shared, or mine when it is me).
local function family(name)
	local names, seen = { name }, { [name] = true }
	local function addAll(list) for _, n in ipairs(list or {}) do local who = type(n) == "table" and n.name or n; if who and not seen[who] then seen[who] = true; names[#names + 1] = who end end end
	if ns.Alts then
		if name == me() then addAll(ns.Alts.MyAlts()) else addAll(ns.Alts.Of(name)) end
		for _, other in ipairs(ns.Roster.List()) do   -- someone who lists this name as their alt: the main
			for _, alt in ipairs(ns.Alts.Of(other)) do if alt == name and not seen[other] then seen[other] = true; names[#names + 1] = other; addAll(ns.Alts.Of(other)) end end
		end
		for _, alt in ipairs(ns.Alts.MyAlts()) do if alt.name == name and not seen[me()] then seen[me()] = true; names[#names + 1] = me(); addAll(ns.Alts.MyAlts()) end end
	end
	return names
end
function LT.PlusOne(name)
	local n = 0
	local mine = {}
	for _, who in ipairs(family(name)) do mine[who] = true end
	for _, rec in ipairs(S.List("la")) do
		local d = rec.d
		if mine[d.to] and (d.s == "rc" or d.s == "eq") then
			local q = quality(d.i)
			if q and q >= LT.PLUS_ONE_QUALITY then n = n + 1 end
		end
	end
	for _, rec in ipairs(S.List("lp")) do if mine[rec.d.w] then n = n + (rec.d.p or 0) end end
	return n
end
-- "Equipped": an award delivered to someone whose shared gear now carries the item (an officer's client moves it).
ns.On("LM_GEAR_CHANGED", function(name)
	if not name or not officer(me()) or not ns.Gear then return end
	local g = ns.Gear.Of(name)
	if not (g and g.slots) then return end
	local worn = {}
	for _, s in pairs(g.slots) do if s.id then worn[s.id] = true end end
	for _, a in ipairs(LT.History()) do if a.s == "rc" and a.to == name and worn[a.i] then LT.Equipped(a.id) end end
end)
