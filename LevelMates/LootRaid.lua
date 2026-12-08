-- LootRaid.lua: capture in a raid, on an officer's client (spec 2026-10-16, decisions 2, 4, 8). A raid opens itself
-- at the first boss kill (or by /lm banda) and remembers who was there; each kill posts the boss points to everyone
-- present; master loot given from a click becomes an award delivered with strong proof, with the boss just killed
-- (an encounter is remembered five minutes: loot comes after it ends); a completed trade or the loot chat line
-- delivers a pending award; closing the raid posts the attendance. The rules (points, the quality recorded) are one
-- board record the officers write. Everything written here is a board record: inside the instance it waits for the
-- exit (the comm layer holds the loot book four hours). Nothing is sent to chat.
local _, ns = ...
local LR = {}
ns.LootRaid = LR
local L, C, R, S, LT = ns.L, ns.Comm, ns.Roster, ns.Sync, ns.Loot
LR.BOSS_MEMORY, LR.DUPLICATE_WINDOW = 300, 3600

local function me() return ns.Me() end
local function officer() return R.IAmOfficer() or R.IsOfficer(me()) end
local function inside() return IsInInstance and ns.Plain(IsInInstance()) == true end
local function itemOf(link) return link and tonumber(tostring(link):match("item:(%d+)")) end

------------------------------------------------------------------ the rules
S.Define("lru", { class = "board", group = true, life = 365 * 86400, writerOwns = true,
	fields = { bp = C.V.int(0, 1000), ap = C.V.int(0, 1000), mq = C.V.int(0, 6), mb = C.V.int(0, 100000), rl = C.V.int(0, 10), md = C.V.oneOf("council", "dkp", "roll") },
	accept = function(f, owner) return R.IsOfficer(owner) end,
	may = function(rec, who) return R.IsOfficer(who) or (who == me() and officer()) end,
	onChange = function() ns.Fire("LM_LOOT_CHANGED") end })
-- The extra rules (lote 1, 2026-10-18) in a record of their own, so clients that predate them keep the base rules:
-- the bid timer in seconds (0: none), who may answer (the guild only, or the whole raid), which council answers
-- are on (a comma list of bis, main, minor; pass is always there).
S.Define("lrx", { class = "board", group = true, life = 365 * 86400, writerOwns = true,
	fields = { tm = C.V.int(0, 600), sc = C.V.oneOf("guild", "raid"), rs = C.V.text(40), vr = C.V.oneOf("officers", "master", "all") },
	accept = function(f, owner) return R.IsOfficer(owner) end,
	may = function(rec, who) return R.IsOfficer(who) or (who == me() and officer()) end,
	onChange = function() ns.Fire("LM_LOOT_CHANGED") end })
LR.TIMERS, LR.RESPONSES, LR.QUALITIES = { 0, 60, 120, 180 }, { "bis", "main", "minor", "os", "tm" }, { 2, 3, 4 }
LR.VOTERS = { "officers", "master", "all" }
local IS_RESPONSE = { bis = true, main = true, minor = true, os = true, tm = true }
local function responseSet(text)
	local set, any = {}, false
	for word in tostring(text or ""):gmatch("%a+") do if IS_RESPONSE[word] then set[word] = true; any = true end end
	if not any then set = { bis = true, main = true, minor = true } end
	return set
end
-- boss and attendance points, the lowest quality recorded (3 blue), the minimum bid, reserves per person, the mode;
-- plus the extra: timer (s), scope, responses (a set)
function LR.Rules()
	local rec = S.Get("lru", "rules")
	local d = rec and rec.d or {}
	local x = S.Get("lrx", "rules")
	x = x and x.d or {}
	local epgp = ns.Epgp and ns.Epgp.Rules().on
	local sk = ns.SuicideKings and ns.SuicideKings.Rules().on
	if epgp and sk then   -- never both (spec 2026-12-08): two officers' choices crossed, the newer record wins (EPGP on a tie)
		local e, k = S.Get("lre", "rules"), S.Get("lsko", "rules")
		if (k and k.v or 0) > (e and e.v or 0) then epgp = false else sk = false end
	end
	-- mode: what the session asks; baseMode: lru's own, which EPGP and SK leave in place for older clients and for later
	return { boss = d.bp or 0, att = d.ap or 0, quality = d.mq or 3, minBid = d.mb or 1, reserves = d.rl or 2, mode = epgp and "epgp" or sk and "sk" or (d.md or "council"),
		baseMode = d.md or "council", timer = x.tm or 0, scope = x.sc or "guild", responses = responseSet(x.rs), voters = x.vr or "officers" }
end
function LR.SetRules(r)
	if not officer() then ns.Say(L.LOOT_NOT_OFFICER); return false end
	local cur = LR.Rules()
	cur.mode = cur.baseMode   -- lru never holds "epgp" nor "sk" (older clients would refuse the record): they are lre's on and lsko's
	local extra, epgp, sk = false, nil, nil
	for k, v in pairs(r or {}) do
		if k == "mode" then
			if v == "council" or v == "dkp" or v == "roll" then cur.mode = v; epgp = false; sk = false
			elseif v == "epgp" then epgp = true; sk = false
			elseif v == "sk" then sk = true; epgp = false end   -- choosing one turns the other off
		elseif k == "scope" then if v == "guild" or v == "raid" then cur.scope = v; extra = true end
		elseif k == "voters" then if v == "officers" or v == "master" or v == "all" then cur.voters = v; extra = true end
		elseif k == "responses" and type(v) == "table" then cur.responses = responseSet(table.concat((function() local t = {}; for _, w in ipairs(LR.RESPONSES) do if v[w] then t[#t + 1] = w end end; return t end)(), ",")); extra = true
		elseif k == "timer" and tonumber(v) then cur.timer = math.max(0, math.min(600, math.floor(tonumber(v)))); extra = true
		elseif cur[k] ~= nil and tonumber(v) then cur[k] = math.floor(tonumber(v)) end
	end
	local ok = S.Put("lru", "rules", { bp = cur.boss, ap = cur.att, mq = cur.quality, mb = cur.minBid, rl = cur.reserves, md = cur.mode }) and true or false
	if epgp ~= nil and epgp ~= ns.Epgp.Rules().on then ok = ns.Epgp.SetRules({ on = epgp }) and ok end
	if sk ~= nil and sk ~= ns.SuicideKings.Rules().on then ok = ns.SuicideKings.SetRules({ on = sk }) and ok end
	if extra then
		local list = {}
		for _, w in ipairs(LR.RESPONSES) do if cur.responses[w] then list[#list + 1] = w end end
		ok = S.Put("lrx", "rules", { tm = cur.timer, sc = cur.scope, rs = table.concat(list, ","), vr = cur.voters }) and ok
	end
	return ok
end
-- The guild's rules records here (any of them), and the newest one: whose and when. Without any, the defaults show
-- and the page says the rules have not arrived (a silent default DKP page hid that).
local RULES_RECORDS = { "lru", "lrx", "lre", "lrd", "lsko", "lsr", "lsb", "lan", "lgs" }
function LR.RulesBy()
	local best
	for _, t in ipairs(RULES_RECORDS) do
		for _, rec in ipairs(S.List(t)) do if not best or rec.v > best.v then best = rec end end
	end
	return best
end
function LR.HasRules() return LR.RulesBy() ~= nil end
-- Without any: officers are asked to save them, members told the defaults show (or the rules are on their way).
function LR.NoRulesText() return officer() and L.LOOT_RULES_SAVE or L.LOOT_RULES_NONE end
-- The rules in sentences, for the page and for whoever asks.
function LR.RulesSummary()
	local r = LR.Rules()
	local by = LR.RulesBy()
	local out = { by and string.format(L.LOOT_RULES_BY, by.o, date("%d/%m/%Y", by.v)) or LR.NoRulesText() }
	out[#out + 1] = string.format(L.LOOT_RULE_MODE, L["LC_MODE_" .. r.mode] or r.mode)
	if r.mode == "council" then
		local names = {}
		for _, w in ipairs(LR.RESPONSES) do if r.responses[w] then names[#names + 1] = L["LS_R_" .. w] end end
		out[#out + 1] = string.format(L.LOOT_RULE_RESPONSES, table.concat(names, ", "))
		out[#out + 1] = L["LOOT_RULE_VOTERS_" .. r.voters] or ""
	elseif r.mode == "dkp" then out[#out + 1] = ns.DkpRules.RulesText(r.minBid)   -- a bid or a fixed price, zero-sum, the decay
	elseif r.mode == "epgp" then out[#out + 1] = ns.Epgp.RulesText()
	elseif r.mode == "sk" then out[#out + 1] = ns.SuicideKings.RulesText() end
	out[#out + 1] = string.format(L.LOOT_RULE_POINTS, r.boss, r.att)
	out[#out + 1] = string.format(L.LOOT_RULE_QUALITY, L["LOOT_QUALITY_" .. r.quality] or tostring(r.quality))
	out[#out + 1] = r.timer > 0 and string.format(L.LOOT_RULE_TIMER, r.timer) or L.LOOT_RULE_NO_TIMER
	out[#out + 1] = r.scope == "raid" and L.LOOT_RULE_SCOPE_RAID or L.LOOT_RULE_SCOPE_GUILD
	if r.mode == "council" or r.mode == "roll" then out[#out + 1] = string.format(L.LOOT_RULE_RESERVES, r.reserves) end   -- reserves count there (SR+)
	if (r.mode == "epgp" or r.mode == "dkp") and ns.Standby then out[#out + 1] = ns.Standby.RulesText(r.mode) end   -- the bench (spec 2026-12-08, block 5)
	if ns.LootAnnounce then out[#out + 1] = ns.LootAnnounce.RulesText() end   -- the leader's chat lines (0.12.1)
	out[#out + 1] = string.format(L.LOOT_RULE_OFFICERS, R.OfficersText())   -- who counts as an officer (Officers.lua)
	local changed = R.OfficersChangedText()
	if changed ~= "" then out[#out + 1] = changed end
	if r.mode == "council" or r.mode == "roll" then   -- SR+ (spec 2026-12-07, block 3) goes with these two modes
		local sr = ns.SrPlus.RulesText()
		if sr ~= "" then out[#out + 1] = sr end
	end
	return table.concat(out, "\n")
end

------------------------------------------------------------------ the raid
-- A group unit's name as the guild writes it: on Forever UnitName gives the surname where the realm would go, joined
-- back ("Name Surname", as ns.Me and the war list do). nil when hidden.
local function unitName(unit)
	local ok, name, second = pcall(UnitName, unit)
	if not ok then return nil end
	name, second = ns.Plain(name), ns.Plain(second)
	if type(name) ~= "string" or name == "" then return nil end
	return ns.JoinName(name, type(second) == "string" and second or nil)
end
-- Everyone in my group, me first, by their short names.
local function groupNames()
	local out, seen = {}, {}
	local function add(name)
		name = ns.Plain(name)
		if type(name) == "string" and name ~= "" then
			name = ns.ShortName(name)
			if not seen[name] then seen[name] = true; out[#out + 1] = name end
		end
	end
	add(me())
	local n = ns.Plain(GetNumGroupMembers and GetNumGroupMembers()) or 0
	local prefix = (IsInRaid and IsInRaid()) and "raid" or "party"
	for i = 1, n do add(unitName(prefix .. i)) end
	return out
end
-- A name the game gave without its surname (the master loot candidates): the group member it is, with the surname;
-- else as it came.
local function fullName(name)
	name = ns.ShortName(name)
	local n = ns.Plain(GetNumGroupMembers and GetNumGroupMembers()) or 0
	local prefix = (IsInRaid and IsInRaid()) and "raid" or "party"
	for i = 1, n do
		local ok, first = pcall(UnitName, prefix .. i)
		if ok and ns.Plain(first) == name then return ns.ShortName(unitName(prefix .. i) or name) end
	end
	return name
end
-- Observe encounters on every officer's client for loot history, but only the
-- native raid leader may write automated points. An unreadable API grants no authority.
local function isRaidLeader(unit)
	local okRaid, inRaid = pcall(IsInRaid)
	if not okRaid or ns.Plain(inRaid) ~= true then return false end
	local okLeader, leader = pcall(UnitIsGroupLeader, unit)
	return okLeader and ns.Plain(leader) == true
end

-- The open raid lives with the character (a /reload inside loses nothing).
local function raid() return ns.char.lootRaid end
LR.raid = nil
local function sync() LR.raid = ns.char.lootRaid end
function LR.Start()
	if raid() then sync(); return raid() end
	local okI, name = pcall(GetInstanceInfo)
	ns.char.lootRaid = { id = string.format("r%x%x", time() % 10000000, math.random(0, 255)), name = okI and ns.Plain(name) or "?", started = time(), bosses = {}, present = {} }
	for _, n in ipairs(groupNames()) do ns.char.lootRaid.present[n] = true end
	sync()
	ns.Fire("LM_LOOT_RAID")
	return raid()
end
-- Retain the original batch until all recipients have a ledger entry.
-- The raid unit of a name: by the full name ("Name Surname", as the group's names are written since block 4); else, for
-- a name without a surname (an addon message's sender, an older client's request), by the first name alone.
local function raidUnit(name)
	if type(name) ~= "string" then return nil end
	local n = ns.Plain(GetNumGroupMembers and GetNumGroupMembers()) or 0
	local byFirst
	for i = 1, n do
		local unit = "raid" .. i
		local full = unitName(unit)
		if full and ns.ShortName(full) == name then return unit end
		local ok, first = pcall(UnitName, unit)
		first = ok and ns.Plain(first) or nil
		if not byFirst and type(first) == "string" and ns.ShortName(first) == name then byFirst = unit end
	end
	if not name:find(" ", 1, true) then return byFirst end
end
-- A name in a request: at most 48 bytes, no control character or |, and at most one space between two words (a
-- surname); the same check for the present ones and the bench.
local function validName(name)
	if #name > 48 or name:find("[%c|]") then return false end
	return name:match("^[^%s]+$") ~= nil or name:match("^[^%s]+ [^%s]+$") ~= nil
end
-- Is this name in a request the sender's own (the sender may come without the surname the group's names carry)?
local function isSender(name, sender) return name == sender or name:match("^(%S+) ") == sender end
local function validRecipients(value)
	return type(value) == "string" and #value > 0 and #value <= 1960 and not value:find("[%c|]")
end
C.SCHEMA.dka = { g = C.V.word(24), b = C.V.int(0, 10000), p = C.V.int(1, 100000),
	r = C.V.text(80), n = validRecipients }
C.REQUIRED.dka = { "g", "b", "p", "r", "n" }
-- The same request for an EPGP kill. Older clients ignore dke and never ack, so the rotation reaches an officer who can post EP.
C.SCHEMA.dke = C.SCHEMA.dka
C.REQUIRED.dke = C.REQUIRED.dka
C.SCHEMA.dkk = { g = C.V.word(24), b = C.V.int(0, 10000) }
C.REQUIRED.dkk = { "g", "b" }
-- The bench's entries of a kill (spec 2026-12-08, block 5): dka's shape plus the book (l, "ep" or "dkp"), since dka and
-- dke are released; the names are the bench, never the group. Older clients ignore dkb and never ack, so the rotation
-- reaches an officer who can post them; the ack is dkbk (dkk would clear the present ones' request).
C.SCHEMA.dkb = { g = C.V.word(24), b = C.V.int(0, 10000), p = C.V.int(1, 100000), r = C.V.text(80), n = validRecipients, l = C.V.oneOf("ep", "dkp") }
C.REQUIRED.dkb = { "g", "b", "p", "r", "n", "l" }
C.SCHEMA.dkbk = C.SCHEMA.dkk
C.REQUIRED.dkbk = C.REQUIRED.dkk

-- An operation's id: the raid and the boss (0: the attendance); the bench's, the same plus ":bench".
local function operationId(raidId, boss, bench)
	return raidId .. (boss == 0 and ":att" or (":boss:" .. boss)) .. (bench and ":bench" or "")
end
LR.OperationId = operationId
local function delegate(award)
	if inside() then return end
	if award.nextAttempt and GetServerTime() < award.nextAttempt then return end
	local candidates = {}
	for _, member in ipairs(groupNames()) do
		if isRaidLeader("player") and member ~= ns.Me() and R.IsOfficer(member) and R.mates[member] then
			candidates[#candidates + 1] = member
		end
	end
	table.sort(candidates)
	if #candidates == 0 then
		for member in pairs(R.mates) do
			if member ~= ns.Me() and not raidUnit(member) and R.IsOfficer(member) then candidates[#candidates + 1] = member end
		end
		table.sort(candidates)
	end
	if #candidates == 0 then return end
	local index = (award.attempt or 0) % #candidates + 1
	local peer = candidates[index]
	award.attempt, award.nextAttempt = (award.attempt or 0) + 1, GetServerTime() + 30
	award.sentTo = award.sentTo or {}
	local fields = { g = award.raid, b = award.boss, p = award.points, r = award.reason, n = table.concat(award.names, ",") }
	local kind = award.ledger == "ep" and "dke" or "dka"
	if award.bench then kind, fields.l = "dkb", award.ledger == "ep" and "ep" or "dkp" end
	if C.SendBig(kind, fields, "normal", peer, { hold = true }) then
		award.sentTo[peer] = true
	end
end

local REVIEW_LIFE = 86400
local function reviews()
	ns.char.lootAwardReviews = ns.char.lootAwardReviews or {}
	local byGuild = ns.char.lootAwardReviews
	local guild = ns.GuildKey()
	byGuild[guild] = byGuild[guild] or {}
	local inbox = byGuild[guild]
	local cutoff = GetServerTime() - REVIEW_LIFE
	for key, award in pairs(inbox) do if award.at < cutoff then inbox[key] = nil end end
	return inbox
end

-- The points a delegated request must carry, by my own rules: the boss's or the attendance's; the bench's percent of
-- them (nil when my rules give the bench nothing in that book).
local function expected(kind, ledger, bench)
	local points = LR.Rules()[kind]
	if not bench then return points end
	local SB = ns.Standby
	if not SB.Allows(ledger) then return nil end
	return SB.Points(kind, points)
end
local function applyDelegation(f, sender, names, ledger, bench)
	local kind = f.b == 0 and "att" or "boss"
	if f.p ~= expected(kind, ledger, bench) then return false end
	local operation = operationId(f.g, f.b, bench)
	local posted
	if ledger == "ep" then posted = ns.Epgp.PostAll(names, f.p, 0, "ep", f.r, { raid = f.g, operation = operation })
	else posted = LT.PostAll(names, f.p, kind, f.r, { raid = f.g, operation = operation }) end
	if posted ~= #names then return false end
	C.Whisper(bench and "dkbk" or "dkk", { g = f.g, b = f.b }, sender, "normal", { hold = true })
	return true
end

-- bench: the names are the bench (guildmates, never the sender), not the group. The leader chose the names at the kill;
-- the request often arrives later (out of the instance), when someone on the bench may have swapped in or a present one
-- left: the group as it is now refuses no name. A present name is someone in my raid or a guildmate; a bench name, a
-- guildmate (the bench's ids end in ":bench", so they never meet a present one's).
local function onDelegated(f, sender, channel, ledger, bench)
	if channel ~= "WHISPER" or not officer() or not R.IsGuildmate(sender) then return end
	local unit = raidUnit(sender)
	if unit and not isRaidLeader(unit) then return end
	local kind = f.b == 0 and "att" or "boss"
	if f.p ~= expected(kind, ledger, bench) then return end
	local names, seen = {}, {}
	for name in f.n:gmatch("[^,]+") do
		if seen[name] or not validName(name) then return end   -- a name may keep its surname (one space)
		if bench then
			if not R.IsGuildmate(name) then return end
		elseif unit and kind == "boss" and not raidUnit(name) and not R.IsGuildmate(name) then return end
		seen[name] = true
		names[#names + 1] = name
	end
	if #names == 0 or #names > 40 then return end
	local senderListed = false
	for _, name in ipairs(names) do if isSender(name, sender) then senderListed = true end end
	if (bench and senderListed) or (not bench and not senderListed) then return end   -- the leader is present: among the present ones, never on the bench
	local ack = bench and "dkbk" or "dkk"
	if unit then applyDelegation(f, sender, names, ledger, bench); return end

	-- Outside the raid, the guild roster cannot prove that the sender is its leader.
	local inbox = reviews()
	local key = S.OwnerRecordId(sender .. ":" .. ledger .. ":" .. operationId(f.g, f.b, bench))
	local existing = inbox[key]
	if existing then
		if existing.approved then C.Whisper(ack, { g = f.g, b = f.b }, sender, "normal", { hold = true }) end
		return
	end
	local count = 0
	for _ in pairs(inbox) do count = count + 1 end
	if count >= 40 then return end
	inbox[key] = { sender = sender, fields = f, names = names, ledger = ledger, bench = bench or nil, at = GetServerTime() }
	ns.Say(L.DKP_REVIEW_NEW, sender)
end
C.OnMessage("dka", function(f, sender, _, channel) onDelegated(f, sender, channel, "dkp") end)
C.OnMessage("dke", function(f, sender, _, channel) onDelegated(f, sender, channel, "ep") end)
C.OnMessage("dkb", function(f, sender, _, channel) onDelegated(f, sender, channel, f.l, true) end)

ns.Slash("dkpreview", function(args)
	if not officer() then return end
	local inbox = reviews()
	local action, key = (args or ""):match("^(%S+)%s+(%S+)$")
	local award = key and inbox[key]
	if action == "approve" or action == "reject" then
		if not award then ns.Say(L.DKP_REVIEW_MISSING); return end
		if action == "reject" then award.rejected = true; return end
		if award.rejected or not R.IsGuildmate(award.sender) or not applyDelegation(award.fields, award.sender, award.names, award.ledger or "dkp", award.bench) then
			ns.Say(L.DKP_REVIEW_MISSING)
			return
		end
		award.approved = true
		return
	end
	for id, entry in pairs(inbox) do
		if not entry.rejected and not entry.approved then
			ns.Say(L.DKP_REVIEW_ENTRY, id, entry.sender, entry.fields.p, entry.fields.r, table.concat(entry.names, ", "))
		end
	end
	ns.Say(L.DKP_REVIEW_HELP)
end)

local function onAck(f, sender, channel, bench)
	if channel ~= "WHISPER" or not R.IsOfficer(sender) then return end
	local pending = ns.char.lootAutomaticAwards
	local key = operationId(f.g, f.b, bench)
	local award = pending and pending[key]
	if award and award.guild == ns.GuildKey() and award.sentTo and award.sentTo[sender] then
		pending[key] = nil
	end
end
C.OnMessage("dkk", function(f, sender, _, channel) onAck(f, sender, channel, false) end)
C.OnMessage("dkbk", function(f, sender, _, channel) onAck(f, sender, channel, true) end)

-- A request nobody took for this long (all officers on an older version, or none ever reachable) is given up, with a
-- notice to the leader naming it: it would otherwise rotate whispers for ever. By the server's clock.
LR.PENDING_LIFE = 7 * 86400
local function retryAwards()
	local pending = ns.char.lootAutomaticAwards
	local guild = ns.GuildKey()
	local now = GetServerTime()
	for operation, award in pairs(pending or {}) do
		award.at = award.at or now   -- saved before this rule: its clock starts now
		if now - award.at > LR.PENDING_LIFE then
			pending[operation] = nil
			if award.guild == guild then ns.Notice(L.LOOT_AWARD_EXPIRED, award.reason or operation) end
		elseif award.guild == guild then
			if officer() then
				local posted
				if award.ledger == "ep" then   -- decided at the kill: a mode changed later does not move it
					posted = ns.Epgp.PostAll(award.names, award.points, 0, "ep", award.reason, { raid = award.raid, operation = operation })
				else
					posted = LT.PostAll(award.names, award.points, award.kind, award.reason, { raid = award.raid, operation = operation })
				end
				if posted == #award.names then pending[operation] = nil end
			elseif award.boss then
				delegate(award)
			end
		end
	end
end

-- ledger: "ep" or nil (DKP); bench: the bench's entries of the operation (their own id, sent as dkb).
local function awardOnce(raidId, boss, names, points, kind, reason, ledger, bench)
	local operation = operationId(raidId, boss, bench)
	ns.char.lootAutomaticAwards = ns.char.lootAutomaticAwards or {}
	local pending = ns.char.lootAutomaticAwards
	pending[operation] = pending[operation] or {
		guild = ns.GuildKey(), raid = raidId, boss = boss, names = names, points = points, kind = kind, reason = reason,
		ledger = ledger, bench = bench or nil, at = GetServerTime(),
	}
	retryAwards()
end
-- The bench's share of an operation (spec 2026-12-08, block 5): in the book the kill's mode pays the bench in, the
-- rule's percent (0: nothing), to the bench names not paid as present (present: a set), online when the rule asks.
-- bench: the list (a raid just closed has none in the character's state any more).
local function awardBench(raidId, boss, present, kind, reason, bench)
	local SB = ns.Standby
	local ledger = SB.LedgerFor(LR.Rules().mode)
	if not ledger then return end
	local points = SB.Points(kind, LR.Rules()[kind])
	if points <= 0 then return end
	local names = SB.PayNames(present, bench)
	if #names == 0 then return end
	awardOnce(raidId, boss, names, points, kind, ns.CutUtf8(reason, 80), ledger == "ep" and "ep" or nil, true)
	return points, #names   -- for the announcement
end
ns.On("LM_HB_SENT", retryAwards)
ns.On("LM_ANNOUNCED", retryAwards)

-- Closing: the attendance to everyone seen, then the raid is gone.
function LR.Stop()
	local r = raid()
	if not r then return false end
	ns.char.lootRaid = nil; sync()
	local rules = LR.Rules()
	if rules.att > 0 and isRaidLeader("player") then
		local names = {}
		for n in pairs(r.present) do names[#names + 1] = n end
		table.sort(names)
		awardOnce(r.id, 0, names, rules.att, "att", string.format(L.LOOT_ATT_REASON, r.name or "?", date("%d/%m", r.started or time())), rules.mode == "epgp" and "ep" or nil)
		local bp, bn = awardBench(r.id, 0, r.present, "att", string.format(L.BENCH_ATT_REASON, r.name or "?", date("%d/%m", r.started or time())), r.bench or {})
		if ns.LootAnnounce then ns.LootAnnounce.Attendance(operationId(r.id, 0), r.name or "?", rules.att, #names, rules.mode, bp, bn) end
	end
	ns.Fire("LM_LOOT_RAID")
	return true
end

------------------------------------------------------------------ a boss kill
local lastBoss
local function onEncounterEnd(id, name, _, _, success)
	id, name, success = ns.Plain(id), ns.Plain(name), ns.Plain(success)
	if success ~= 1 or (not officer() and not isRaidLeader("player")) or not inside() then return end
	local r = LR.Start()
	if #r.bosses == 0 then   -- a raid opened outside (by hand, or a bench name added early) takes the instance's name
		local okI, instance = pcall(GetInstanceInfo)
		instance = okI and ns.Plain(instance) or nil
		if type(instance) == "string" and instance ~= "" then r.name = instance end
	end
	local names = groupNames()
	local present = {}
	for _, n in ipairs(names) do r.present[n] = true; present[n] = true end
	r.bosses[#r.bosses + 1] = { id = id, name = name, t = time(), n = #names }
	lastBoss = { id = id, name = name, t = GetTime() }
	local rules = LR.Rules()
	if rules.boss > 0 and isRaidLeader("player") then
		local reason = tostring(name or id or "?")
		awardOnce(r.id, #r.bosses, names, rules.boss, "boss", reason, rules.mode == "epgp" and "ep" or nil)
		local bp, bn = awardBench(r.id, #r.bosses, present, "boss", string.format(L.BENCH_REASON, reason))
		if ns.LootAnnounce then ns.LootAnnounce.Boss(operationId(r.id, #r.bosses), reason, rules.boss, #names, rules.mode, bp, bn) end   -- after the fight
	end
	ns.Fire("LM_LOOT_RAID")
end
local function bossNow()
	if lastBoss and GetTime() - lastBoss.t < LR.BOSS_MEMORY then return lastBoss end
end
function LR.BossNow() return bossNow() end
function LR.GroupNames() return groupNames() end
function LR.IsRaidLeader() return isRaidLeader("player") end
-- The raid's leader by name ("Name Surname"), or nil when no raid unit says it leads.
function LR.LeaderName()
	local n = ns.Plain(GetNumGroupMembers and GetNumGroupMembers()) or 0
	for i = 1, n do
		if isRaidLeader("raid" .. i) then return unitName("raid" .. i) end
	end
end
function LR.FullName(name) return fullName(name) end
-- The cost the master looter's window set for a slot before giving it (LootWindow): the award carries it.
-- share: { zeroSum, askers } from the session, for zero-sum (spec 2026-12-07); sk: the SK list the win goes in
-- (spec 2026-12-08).
local nextCost, nextResponse, nextLedger, nextShare, nextSk = {}, {}, {}, {}, {}
function LR.NextCost(slot, cost, response, ledger, share, sk) nextCost[slot] = cost; nextResponse[slot] = response; nextLedger[slot] = ledger; nextShare[slot] = share; nextSk[slot] = sk end

------------------------------------------------------------------ master loot
local slots, given, recorded, hooked = {}, {}, {}, false
local function hookGive()   -- GiveMasterLoot runs from the game's own click; its arguments say who got which slot
	if hooked or not GiveMasterLoot or not hooksecurefunc then return end
	hooked = true
	hooksecurefunc("GiveMasterLoot", function(slot, index)
		local ok, name = pcall(GetMasterLootCandidate, slot, index)
		name = ok and ns.Plain(name) or nil
		given[ns.Plain(slot) or 0] = type(name) == "string" and fullName(name) or nil   -- with the surname, as the roster has it
	end)
end
local function readSlots()
	slots = {}
	local n = ns.Plain(GetNumLootItems and GetNumLootItems()) or 0
	for i = 1, n do
		local okL, link = pcall(GetLootSlotLink, i)
		local okQ, _, _, _, _, quality = pcall(GetLootSlotInfo, i)
		local okG, guid = pcall(function() return GetLootSourceInfo and (GetLootSourceInfo(i)) end)
		guid = okG and ns.Plain(guid) or nil
		slots[i] = { id = okL and itemOf(ns.Plain(link)), quality = okQ and ns.Plain(quality) or 0, guid = guid,
			npc = guid and tostring(guid):match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)") }
	end
end
local function onSlotCleared(slot)
	slot = ns.Plain(slot)
	local s, to = slot and slots[slot], slot and given[slot]
	if slot then given[slot] = nil end
	if not (s and s.id and to and officer()) then return end
	if (s.quality or 0) < LR.Rules().quality then return end
	local key = tostring(s.guid or "?") .. ":" .. slot .. ":" .. s.id   -- the same corpse opened again is not a new drop
	if recorded[key] and GetTime() - recorded[key] < LR.DUPLICATE_WINDOW then return end
	recorded[key] = GetTime()
	local boss = bossNow()
	local r = raid()
	local cost, response, ledger, share, sk = nextCost[slot], nextResponse[slot], nextLedger[slot], nextShare[slot], nextSk[slot]
	nextCost[slot], nextResponse[slot], nextLedger[slot], nextShare[slot], nextSk[slot] = nil, nil, nil, nil, nil
	local id = LT.Award(s.id, ns.ShortName(to), { boss = boss and boss.name, enc = boss and boss.id, proof = "ml", cost = cost, raid = r and r.id, response = response, ledger = ledger,
		zeroSum = share and share.zeroSum, askers = share and share.askers, sk = sk })
	if id then LT.Confirm(id, "ml"); if ns.LootSession then ns.LootSession.Awarded(s.id, ns.ShortName(to), cost) end end
end

------------------------------------------------------------------ a trade, the chat line
local trade
local function pendingTo(name, itemId)
	for _, a in ipairs(LT.History()) do
		if a.s == "aw" and a.i == itemId and ns.Same(a.to, name) then return a.id end
	end
end
local function onTradeAccept(player, target)
	if not trade or ns.Plain(player) ~= 1 or ns.Plain(target) ~= 1 or not officer() then return end
	local partner = trade.partner and ns.ShortName(trade.partner)
	if not partner then return end
	for i = 1, 6 do
		local okL, link = pcall(function() return GetTradePlayerItemLink and GetTradePlayerItemLink(i) end)
		local id = okL and itemOf(ns.Plain(link))
		local aw = id and pendingTo(partner, id)
		if aw then LT.Confirm(aw, "trade") end
	end
end
-- The game's own loot line as a pattern ("%s receives loot: %s."); Forever's line has no trailing period.
local function patternOf(tpl)
	local p = tostring(tpl):gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
	p = p:gsub("%%s", "(.-)"):gsub("%%d", "(%%d+)")
	p = p:gsub("%%%.$", "%%.?")
	return "^" .. p .. "$"
end
local function onChatLoot(text, sender, ...)
	local guid = select(10, ...)
	if issecretvalue and (issecretvalue(text) or issecretvalue(sender) or issecretvalue(guid)) then return end
	if type(text) ~= "string" or not officer() then return end
	local name, link
	local templates = {}   -- the one with a count first: the other would swallow it; a missing one leaves no hole
	for _, tpl in ipairs({ "LOOT_ITEM_MULTIPLE", "LOOT_ITEM" }) do if type(_G[tpl]) == "string" then templates[#templates + 1] = _G[tpl] end end
	for _, tpl in ipairs(templates) do
		name, link = text:match(patternOf(tpl))
		if name then break end
	end
	local id = itemOf(link)
	if not (name and id) then return end
	local aw = pendingTo(ns.ShortName(name), id)
	if aw then LT.Confirm(aw, "chat") end
end

------------------------------------------------------------------ the hand-over reminder
-- An award still "awarded" to someone else whose item sits in my bags: said once a session (a notice), so it is not
-- forgotten in a bag. Checked a moment after the bags change.
local reminded, bagCheck = {}, nil
local function bagsHave()
	local have = {}
	if not (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemInfo) then return have end
	for bag = 0, 4 do
		for slot = 1, ns.Plain(C_Container.GetContainerNumSlots(bag)) or 0 do
			local info = ns.Plain(C_Container.GetContainerItemInfo(bag, slot))
			local id = type(info) == "table" and ns.Plain(info.itemID)
			if id then have[id] = true end
		end
	end
	return have
end
-- Awards still to deliver, with whether the item sits in my bags (and where).
function LR.Pending()
	local out, have = {}, {}
	if C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemInfo then
		for bag = 0, 4 do
			for slot = 1, ns.Plain(C_Container.GetContainerNumSlots(bag)) or 0 do
				local info = ns.Plain(C_Container.GetContainerItemInfo(bag, slot))
				local id = type(info) == "table" and ns.Plain(info.itemID)
				if id and not have[id] then have[id] = { bag = bag, slot = slot } end
			end
		end
	end
	for _, a in ipairs(LT.History()) do
		if a.s == "aw" then out[#out + 1] = { id = a.id, i = a.i, to = a.to, inBags = have[a.i] ~= nil, bag = have[a.i] and have[a.i].bag, slot = have[a.i] and have[a.i].slot } end
	end
	return out
end
-- The trade window opened with someone I owe an item: the item goes from my bag into the trade (the game may
-- refuse it on Forever; then the notice already said what to hand over).
function LR.FillTrade(partner)
	if not partner or not (C_Container and C_Container.PickupContainerItem and ClickTradeButton) then return 0 end
	local n = 0
	for _, p in ipairs(LR.Pending()) do
		if p.inBags and ns.Same(p.to, partner) and n < 6 then
			n = n + 1
			local slot = n
			C_Timer.After(0.3 * n, function() pcall(C_Container.PickupContainerItem, p.bag, p.slot); pcall(ClickTradeButton, slot) end)
		end
	end
	return n
end
function LR.CheckHandover()
	local have
	for _, a in ipairs(LT.History()) do
		if a.s == "aw" and a.to ~= me() and not reminded[a.id] then
			have = have or bagsHave()
			if have[a.i] then reminded[a.id] = true; ns.Notice(L.LOOT_HANDOVER, ns.Recipes.Link(a.i), a.to) end
		end
	end
end
local function handoverSoon()
	bagCheck = GetTime() + 1
	C_Timer.After(1.05, function() if bagCheck and GetTime() >= bagCheck then bagCheck = nil; LR.CheckHandover() end end)
end

------------------------------------------------------------------ catch-up inside the raid (0.12.1)
-- The loot records written inside go to the group at once (Sync.lua, toGroup); whoever reloads or comes in while the
-- raid is inside missed some, and their hello cannot go out there (the guild channel is closed). So, inside and in a
-- group, a client asks its group (lgq, a kind of its own: older clients ignore it) a few seconds after entering the
-- world or joining the group, with the newest change it holds of the loot types (t) and of the rules records (r), by
-- the server's clock; the group's leader, with tonight's raid open, whispers back the raid's records changed since a
-- minute before t (never before the raid began) and the rules records newer than r. Once a minute per asker, at most
-- LR.CATCHUPS at once (the others wait their turn, two minutes at most); an asker up to date gets nothing, so ten
-- guildmates zoning in, or running back after a wipe, cost no whispers. The request waits out a boss encounter like
-- every group copy; one dropped after waiting too long is asked again when the encounter ends.
C.SCHEMA.lgq = { t = C.V.int(0, 4000000000), r = C.V.int(0, 4000000000) }; C.REQUIRED.lgq = {}
C.GROUP_KINDS.lgq = true
LR.ASK_WAIT, LR.ASK_GAP, LR.ASK_MARGIN, LR.CATCHUPS, LR.QUEUE_WAIT = 5, 60, 60, 3, 120
LR.RULE_TYPES = { lru = true, lrx = true, lre = true, lrd = true, lsko = true, lsr = true, lsb = true, lro = true, lgs = true, lan = true }
local function leadsGroup() local ok, v = pcall(UnitIsGroupLeader, "player"); return ok and ns.Plain(v) == true end
-- The newest change I hold of the loot types (rules: only the rules records; false: all but them; nil: all). 0: none.
local function newestLoot(rules)
	local t = 0
	for _, kind in ipairs(S.Types("board")) do
		if S.Spec(kind).group and (rules == nil or (LR.RULE_TYPES[kind] == true) == rules) then
			for _, r in pairs(S.Store(kind)) do if r.v > t then t = r.v end end
		end
	end
	return t
end
local askedAt, asking, askAgain = -math.huge, false, false
function LR.AskGroup()
	if asking or not C.GroupOpen() or leadsGroup() or GetTime() - askedAt < LR.ASK_GAP then return false end
	asking = true
	local ok = C.Send("lgq", { t = newestLoot(), r = newestLoot(true) }, "normal", { group = true,
		onSent = function() asking, askAgain, askedAt = false, false, GetTime() end,   -- the minute counts from when it went
		onDrop = function() asking, askAgain = false, true end })   -- held too long (a long encounter): again after it
	if not ok then asking = false end
	return ok
end
local answeredAt, queued = {}, {}
local function answer(name, f)
	local r = raid()
	if not r then return end
	answeredAt[name] = GetTime()
	local began = (r.started or 0) - S.FUTURE   -- the raid's start is my clock's, a record's revision the server's
	local since = math.max(began, (f.t or 0) - LR.ASK_MARGIN)
	local rules = f.r or 0
	S.GroupCatchup(name, function(rec)
		if LR.RULE_TYPES[rec.t] then return rec.v > rules end
		return rec.v >= since
	end)
end
-- The askers waiting for a free catch-up, in turn, every few seconds.
local turning = false
local function nextTurn()
	turning = false
	local keep = {}
	for _, q in ipairs(queued) do
		if GetTime() - q.at <= LR.QUEUE_WAIT and C.GroupOpen() and leadsGroup() then
			if S.RaidCatchups() < LR.CATCHUPS then answer(q.name, q.f) else keep[#keep + 1] = q end
		end
	end
	queued = keep
	if #queued > 0 and not turning then turning = true; C_Timer.After(3, nextTurn) end
end
C.OnMessage("lgq", function(f, name, _, channel)
	if (channel ~= "RAID" and channel ~= "PARTY") or not C.GroupOpen() or not leadsGroup() or not raid() then return end
	if GetTime() - (answeredAt[name] or -math.huge) < LR.ASK_GAP or S.RaidCatchupFor(name) then return end
	for _, q in ipairs(queued) do if q.name == name then q.f = f; return end end
	if S.RaidCatchups() < LR.CATCHUPS then answer(name, f); return end
	queued[#queued + 1] = { name = name, f = f, at = GetTime() }
	if not turning then turning = true; C_Timer.After(3, nextTurn) end
end)
local function askSoon() C_Timer.After(LR.ASK_WAIT, LR.AskGroup) end
ns.On("LM_WORLD", askSoon)
LR.AskAgainAfterFight = function() if askAgain then askAgain = false; askSoon() end end
local grouped = false

------------------------------------------------------------------ events, commands
local ev = CreateFrame("Frame")
for _, e in ipairs({ "ENCOUNTER_END", "LOOT_OPENED", "LOOT_SLOT_CLEARED", "LOOT_CLOSED", "TRADE_SHOW", "TRADE_ACCEPT_UPDATE", "TRADE_CLOSED", "CHAT_MSG_LOOT", "GROUP_ROSTER_UPDATE", "BAG_UPDATE_DELAYED" }) do ev:RegisterEvent(e) end
ev:SetScript("OnEvent", function(_, event, ...)
	if not ns.db then return end
	if event == "ENCOUNTER_END" then onEncounterEnd(...); LR.AskAgainAfterFight()
	elseif event == "LOOT_OPENED" then hookGive(); readSlots()
	elseif event == "LOOT_SLOT_CLEARED" then onSlotCleared(...)
	elseif event == "LOOT_CLOSED" then slots = {}
	elseif event == "TRADE_SHOW" then trade = { partner = ns.Plain(UnitName("NPC")) }; if officer() and trade.partner then LR.FillTrade(ns.ShortName(trade.partner)) end
	elseif event == "TRADE_ACCEPT_UPDATE" then onTradeAccept(...)
	elseif event == "TRADE_CLOSED" then trade = nil
	elseif event == "CHAT_MSG_LOOT" then onChatLoot(...)
	elseif event == "BAG_UPDATE_DELAYED" then handoverSoon()
	elseif event == "GROUP_ROSTER_UPDATE" then   -- the group dissolved outside: the raid is over
		local size = ns.Plain(GetNumGroupMembers and GetNumGroupMembers()) or 0
		if raid() and not inside() and size == 0 then LR.Stop() end
		if size > 0 and not grouped and inside() then askSoon() end   -- I joined a group inside: ask it what I lack
		grouped = size > 0
	end
end)
ns.On("LM_LOADED", sync)
-- /lm banda: open or close the raid by hand (the attendance goes on closing). Officers, and the raid's leader (whose
-- client pays the raid, delegating to an officer when they are not one).
ns.Slash("banda", function()
	if not officer() and not isRaidLeader("player") then ns.Chat(L.LOOT_NOT_OFFICER); return end
	if raid() then LR.Stop(); ns.Chat(L.LOOT_RAID_STOPPED) else LR.Start(); ns.Chat(L.LOOT_RAID_STARTED, raid().name) end
end)
-- /lm botinmodo council|dkp|roll|epgp|sk: how the live session asks.
ns.Slash("botinmodo", function(rest)
	local m = strtrim(tostring(rest or "")):lower()
	if m ~= "council" and m ~= "dkp" and m ~= "roll" and m ~= "epgp" and m ~= "sk" then ns.Chat(L.LOOT_MODE_HELP, LR.Rules().mode); return end
	if LR.SetRules({ mode = m }) then ns.Chat(L.LOOT_MODE_SET, m) end
end)
-- /lm botinreglas <jefe> <asistencia> [calidad]: the points.
ns.Slash("botinreglas", function(rest)
	local b, a, q = tostring(rest or ""):match("^%s*(%d+)%s+(%d+)%s*(%d*)")
	if not b then ns.Chat(L.LOOT_RULES_HELP, LR.Rules().boss, LR.Rules().att, LR.Rules().quality); return end
	if LR.SetRules({ boss = b, att = a, quality = q ~= "" and q or nil }) then ns.Chat(L.LOOT_RULES_SET, LR.Rules().boss, LR.Rules().att, LR.Rules().quality) end
end)
