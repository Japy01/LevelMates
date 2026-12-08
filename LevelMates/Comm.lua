-- Comm.lua: wire format and transport. Format: "2<US>kind<US>k=v;k=v", US = \031, on its own prefix (protocol v2:
-- a clean cut from 0.3.x, whose prefix is only listened to for telling them to update).
local _, ns = ...
local L = ns.L
local C = {}
ns.Comm = C
C.VERSION = "2"
C.PREFIX = "LVLM2"
C.LEGACY_PREFIX = "LVLM"
C.MAX_BYTES = 240
local US = "\031"

local function esc(s)
	return (tostring(s):gsub("[%%;=%c]", function(ch) return string.format("%%%02X", ch:byte()) end))
end
local function unesc(s)
	return (s:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
end

local NUMERIC = {} -- set of numeric validators, so Decode coerces by schema type
local CANON = "^%-?%d+%.?%d*$"
local function canon(v)
	if type(v) == "string" and not v:match(CANON) then return nil end
	return tonumber(v)
end
local function num(min, max)
	local f = function(v) v = canon(v); return v ~= nil and v >= min and v <= max end
	NUMERIC[f] = true
	return f
end
local function int(min, max)
	local f = function(v) v = canon(v); return v ~= nil and v == math.floor(v) and v >= min and v <= max end
	NUMERIC[f] = true
	return f
end
local function text(max) return function(v) return type(v) == "string" and #v >= 1 and #v <= max and not v:find("[%c|]") end end
local function word(max) return function(v) return type(v) == "string" and v:match("^[%w_%.%-]+$") ~= nil and #v <= max end end
local function idlist(max) return function(v) if type(v) == "number" then v = tostring(v) end; return type(v) == "string" and #v <= max and v:match("^%d+[,%d]*$") ~= nil end end
local function chunkIndex(max) return function(v) return type(v) == "string" and #v <= max and v:match("^%d+/%d+$") ~= nil end end   -- "index/total"

-- roles: any non-empty subset of T (tank), H (healer), D (damage), each at most once
local function roles(v)
	if type(v) ~= "string" or #v < 1 or #v > 3 or not v:match("^[THD]+$") then return false end
	local seen = {}
	for ch in v:gmatch(".") do if seen[ch] then return false end; seen[ch] = true end
	return true
end

-- one of a closed set of words
-- slots per role as text: "T2H3D5" or "A40"
local function caps(v) return type(v) == "string" and #v >= 2 and #v <= 16 and v:match("^[THDA%d]+$") ~= nil end

local function oneOf(...)
	local set = {}
	for _, w in ipairs({ ... }) do set[w] = true end
	return function(v) return type(v) == "string" and set[v] == true end
end
-- Item ids "12,345,…": 1 to max ids, each 1-999999.
local function itemids(max)
	return function(v)
		if type(v) == "number" then v = tostring(v) end
		if type(v) ~= "string" or not v:match("^%d+$") and not v:match("^%d+[%d,]*%d$") or v:find(",,", 1, true) then return false end
		local n = 0
		for id in v:gmatch("%d+") do
			n = n + 1
			local x = tonumber(id)
			if x < 1 or x > 999999 then return false end
		end
		return n >= 1 and n <= max
	end
end
-- Professions "171:120:150,182:95": 1-6 entries of skill id (1-999), rank (1-450) and optionally the max rank (1-450).
local function profs(v)
	if type(v) ~= "string" or v == "" or v:find(",,", 1, true) or v:sub(-1) == "," then return false end
	local n = 0
	for pair in v:gmatch("[^,]+") do
		local id, rank, max = pair:match("^(%d+):(%d+):?(%d*)$")
		if not id then return false end
		id, rank, max = tonumber(id), tonumber(rank), tonumber(max)
		if id < 1 or id > 999 or rank < 1 or rank > 450 or (max and (max < 1 or max > 450)) then return false end
		n = n + 1
	end
	return n <= 6
end

-- Talent points per branch "1001:9,1002:0": 1-8 group:points pairs.
local function branchPoints(v)
	if type(v) ~= "string" or v == "" or #v > 80 then return false end
	local n = 0
	for pair in (v .. ","):gmatch("([^,]*),") do
		if not pair:match("^%d+:%d+$") then return false end
		n = n + 1
	end
	return n <= 8
end
-- A talent build code as the game exports it (base64 letters).
local function buildCode(v) return type(v) == "string" and #v >= 1 and #v <= 150 and v:match("^[%w%+/=]+$") ~= nil end

-- A macro body: up to 255 characters, lines allowed, no other control characters and no "|" codes.
local function macroBody(v) return type(v) == "string" and #v >= 1 and #v <= 255 and not v:find("|", 1, true) and not v:gsub("\n", ""):find("%c") end

-- Priced offers "2589:15000,765:1": 1-10 entries of item id (1-999999) and price in copper (1-99999999).
local function saleList(v)
	if type(v) ~= "string" or v == "" or v:find(",,", 1, true) or v:sub(-1) == "," then return false end
	local n = 0
	for pair in v:gmatch("[^,]+") do
		local id, price = pair:match("^(%d+):(%d+)$")
		if not id then return false end
		id, price = tonumber(id), tonumber(price)
		if id < 1 or id > 999999 or price < 1 or price > 99999999 then return false end
		n = n + 1
	end
	return n <= 10
end

-- Quest objectives "6/10,1/1": up to 60 characters of have/need pairs.
local function objectives(v) return type(v) == "string" and #v <= 60 and v:match("^%d+/%d+[%d/,]*$") ~= nil and not v:find(",,", 1, true) and v:sub(-1) ~= "," end

-- field validators; required fields are listed in REQUIRED
C.SCHEMA = {
	hb   = { l = int(1, 100), z = int(0, 100000), g = int(0, 1), s = int(0, 1), x = num(0, 100), y = num(0, 100), r = int(0, 999999), c = word(16), v = word(20) },
	q    = { i = chunkIndex(7), ids = idlist(240) },
	help = { t = text(60), z = int(0, 100000), x = num(0, 100), y = num(0, 100), id = word(8) },
	helpok = { id = word(8) },
	helpgo = { id = word(8) },
	lfg  = { d = int(1, 399), r = roles, n = text(40), id = word(8), m = int(1, 20), lr = oneOf("T", "H", "D", "A"), x = int(2, 40), c = caps, t = text(60), dc = int(0, 2) },
	lfgx = { id = word(8) },
	pal  = { p = int(0, 1) },
	rx   = { p = int(-1, 200) },
	go   = { id = word(8), ty = oneOf("lvl", "dun", "cnt"), a = int(1, 100000), w = oneOf("lvl", "qst", "dun"), s = int(0, 100000), e = int(0, 100000) },
	gx   = { id = word(8) },
	gd   = { id = word(8) },
	gc   = { id = word(8), n = int(0, 10000) },
	gp   = { l = int(0, 60), e = int(0, 100000) },
	wl   = { ids = itemids(10) },
	wp   = { p = text(120) },
	pf   = { p = profs },
	lfj  = { id = word(8), r = oneOf("T", "H", "D", "A"), w = int(0, 4000000000) },
	lfjx = { id = word(8) },
	qd   = { id = word(8), d = int(1, 399), at = int(0, 100000000), n = text(40), x = int(2, 40), c = caps, t = text(60) },
	qj   = { id = word(8), r = oneOf("T", "H", "D", "A") },
	rt   = { i = int(1, 3), x = text(200), v = int(0, 4000000000) },
	rc   = { t = int(0, 4000000000) },
	gi   = { t = int(0, 4000000000) },
	gin  = { t = int(0, 4000000000), by = text(48), m = int(30, 240) },
	grq  = {},
	rcz  = { t = int(0, 4000000000), k = word(16), by = text(48), m = int(5, 60) },
	gv   = { ids = itemids(10) },
	gr   = { i = int(1, 999999), to = text(24) },
	gro  = { i = int(1, 999999), by = text(24) },
	qo   = { i = int(1, 999999), o = objectives },
	rr   = { n = text(40), z = int(1, 100000), x = num(0, 100), y = num(0, 100) },
	tb   = { c = word(16), s = int(0, 100000), l = int(1, 100), p = branchPoints, b = buildCode },
	mc   = { n = text(16), x = macroBody },
	mcx  = { n = text(16) },
	xp   = { p = int(0, 100), l = int(1, 100) },
	al   = { n = text(120) },
	sl   = { p = saleList },
	pt   = { t = int(0, 100000000), w = int(0, 100000), l = int(0, 100000), d = int(0, 100000), h = int(0, 100000), q = int(0, 100000) },
	ac   = { ids = idlist(120) },
	bye  = {},
	hi   = { s = function(v) return type(v) == "string" and #v <= 200 and not v:find("[%c|]") end },
}
C.REQUIRED = { hb = { "l", "z" }, q = { "i", "ids" }, help = { "t", "z", "x", "y", "id" }, helpok = { "id" }, helpgo = { "id" }, lfg = { "d", "id", "m" }, lfgx = { "id" }, pal = { "p" }, rx = { "p" }, go = { "id", "ty", "a", "s", "e" }, gx = { "id" }, gd = { "id" }, gc = { "id", "n" }, gp = { "l", "e" }, wl = {}, wp = {}, pf = {}, lfj = { "id", "r" }, lfjx = { "id" }, rr = { "n", "z", "x", "y" }, qo = { "i", "o" }, gv = {}, gr = { "i", "to" }, rt = { "i", "v" }, rc = { "t" }, gi = { "t" }, gin = { "t", "by", "m" }, grq = {}, rcz = { "t", "k", "by", "m" }, gro = { "i", "by" }, qd = { "id", "d", "at" }, qj = { "id", "r" }, tb = {}, mc = { "n", "x" }, mcx = { "n" }, xp = { "p", "l" }, al = {}, sl = {}, pt = {}, ac = {}, bye = {}, hi = { "s" } }

local REQUIRED = C.REQUIRED
-- the field checks, for the record layer's types
C.V = { text = text, word = word, int = int, num = num, idlist = idlist, itemids = itemids, oneOf = oneOf, roles = roles, saleList = saleList, caps = caps }

function C.Validate(kind, fields)
	local schema = C.SCHEMA[kind]
	if not schema or type(fields) ~= "table" then return false, "kind" end
	for _, k in ipairs(REQUIRED[kind]) do if fields[k] == nil then return false, "missing " .. k end end
	for k, v in pairs(fields) do
		local check = schema[k]
		if not check then return false, "unknown " .. k end
		if not check(v) then return false, "bad " .. k end
	end
	return true
end

function C.Encode(kind, fields)
	local ok, why = C.Validate(kind, fields)
	if not ok then return nil, why end
	local parts, keys = {}, {}
	for k in pairs(fields) do keys[#keys + 1] = k end
	table.sort(keys)
	for _, k in ipairs(keys) do parts[#parts + 1] = k .. "=" .. esc(fields[k]) end
	local s = C.VERSION .. US .. kind .. US .. table.concat(parts, ";")
	if #s > C.MAX_BYTES then return nil, "too long" end
	return s
end

function C.Decode(s)
	if type(s) ~= "string" or #s > C.MAX_BYTES then return nil, "size" end
	local ver, kind, body = s:match("^([^\31]+)\31([^\31]+)\31(.*)$")
	if ver ~= C.VERSION then return nil, "version" end
	if body:find("%c") then return nil, "control" end
	local fields = {}
	if body ~= "" then
		for pair in (body .. ";"):gmatch("([^;]*);") do
			local k, v = pair:match("^([%w_]+)=(.*)$")
			if not k then return nil, "pair" end
			fields[k] = unesc(v)
		end
	end
	local schema = C.SCHEMA[kind]
	if schema then
		for k, v in pairs(fields) do
			if NUMERIC[schema[k]] and v:match(CANON) then fields[k] = tonumber(v) end
		end
	end
	local ok, why = C.Validate(kind, fields)
	if not ok then return nil, why end
	return kind, fields
end

------------------------------------------------------------------ transport
local handlers = {}
C.stats = { sent = 0, received = 0, bad = 0, queued = 0, lockdownSkips = 0, retries = 0, dropped = 0, held = 0 }
local queue = {}            -- { text, kind, lane = "urgent"|"normal", target, heldAt, of = the kind a blob chunk carries }
-- For /lm informe: what waits, what went and what was dropped, by kind since login. A whisper (a catch-up answer, a
-- digest offer) counts as ">kind"; a blob chunk as the kind it carries, so the report names the state, not "bl".
C.sentKinds, C.droppedKinds = {}, {}
local function label(item) return (item.target and ">" or item.group and "@" or "") .. (item.of or item.kind) end
-- A dropped item (already out of the queue): counted, its sender told (opts.onDrop) so it can send that one again,
-- and LM_COMM_DROPPED with the kind it carries (a blob chunk: the blob's kind, so whole-state senders notice) and, for
-- a whisper, its target. A blob is useless without any one of its chunks: its sender is told once, and sweep() takes
-- the other chunks out. The whole-state senders (my build, my recipe book…) re-mark themselves pending only for a
-- dropped GUILD message: a dropped whisper (a recipe refresh to a guildmate who logged off) is not a reason to send my
-- whole state to the guild.
local function drop(item)
	C.stats.dropped = C.stats.dropped + 1
	local k = label(item); C.droppedKinds[k] = (C.droppedKinds[k] or 0) + 1
	local blob = item.blob
	if blob then
		if blob.dropped then return end
		blob.dropped = true
	end
	if item.onDrop then item.onDrop() end
	if not item.group then ns.Fire("LM_COMM_DROPPED", item.of or item.kind, item.target) end   -- a group copy: the guild one still goes
end
-- The chunks still queued of a blob one of whose chunks was dropped.
local function sweep()
	for i = #queue, 1, -1 do
		local item = queue[i]
		if item.blob and item.blob.dropped then table.remove(queue, i); drop(item) end
	end
end
-- How many messages wait (whatever their lane): a backed-up sender leaves optional work to others.
-- raid: only what may go inside an instance (group copies, whispers that go inside).
function C.Backlog(raid)
	if not raid then return #queue end
	local n = 0
	for _, item in ipairs(queue) do if item.raid then n = n + 1 end end
	return n
end
function C.QueueKinds()
	local counts = {}
	for _, item in ipairs(queue) do local k = label(item); counts[k] = (counts[k] or 0) + 1 end
	return counts
end
C.MAX_QUEUE, C.HOLD_URGENT, C.HOLD_NORMAL, C.HOLD_LONG, C.HOLD_RAID = 300, 600, 3600, 4 * 3600, 600
C.LONG_HOLD = { lk = true, la = true }   -- the loot book: a raid night is longer than an hour
-- Kinds that go ahead of everything else: help and groups are about now.
C.URGENT = { help = true, helpok = true, helpgo = true, lfg = true, lfgx = true, lfj = true, lfjx = true }
local allowance, lastTick = 10, 0   -- per-prefix: 10 burst, +1/s
-- What another sender on the same prefix spent (the live loot session's own queue): the server counts it too.
function C.Spend(n) allowance = math.max(0, allowance - (n or 1)) end
-- The tokens the raid channel's copies and inside catch-ups leave for the live loot session (it answers bids now).
C.RAID_SPARE = 4
local active = "none"
local channelId
local ticker

local function channelName()
	local g = GetGuildInfo("player")
	if not g then return nil end
	local h = 5381
	for i = 1, #g do h = (h * 33 + g:byte(i)) % 4294967296 end
	return "LM" .. string.format("%04x%04x", math.floor(h / 65536), h % 65536)   -- two halves: safe on 5.1 doubles and 32-bit ints
end

local function pickTransport()
	local want = ns.db.settings.transport
	if want == "channel" then return "channel" end
	return "guild"   -- "guild" and "auto" start on GUILD; auto falls back on a failed send
end

local lastJoin = -math.huge
local function ensureChannel()
	local name = channelName()
	if not name then return nil end
	local id = GetChannelName(name)
	if (not id or id == 0) and GetTime() - lastJoin >= 5 then   -- joining is a server round-trip: ask, then poll on later pumps
		JoinTemporaryChannel(name); lastJoin = GetTime(); id = GetChannelName(name)
		if ns.db and not ns.db.channelNoticed then ns.db.channelNoticed = true; ns.Chat(L.COMM_CHANNEL_NOTICE, name) end   -- once per account: what that channel is
	end
	channelId = (id and id > 0) and id or nil
	return channelId
end

-- My group's channel: RAID, PARTY, or nil outside a group.
local function groupChannel()
	if IsInRaid and IsInRaid() == true then return "RAID" end
	if IsInGroup and IsInGroup() == true then return "PARTY" end
end
C.GroupChannel = groupChannel
local function rawSend(text, target, group)
	if target then return C_ChatInfo.SendAddonMessage(C.PREFIX, text, "WHISPER", target) end
	if group then
		local channel = groupChannel()
		if not channel then return 5 end   -- not in a group (any more)
		return C_ChatInfo.SendAddonMessage(C.PREFIX, text, channel)
	end
	if active == "channel" then
		local id = channelId or ensureChannel()
		if not id then return 7 end
		return C_ChatInfo.SendAddonMessage(C.PREFIX, text, "CHANNEL", id)
	end
	return C_ChatInfo.SendAddonMessage(C.PREFIX, text, "GUILD")
end

-- Inside an instance only help requests go out (spec 4.3). What was sent with { hold = true } waits there until I
-- leave (urgent things 10 minutes, the rest an hour), and its onSent says when it really went (the record layer
-- keeps its own pending mark until then, so a /reload inside loses nothing). Everything else is refused or dropped
-- inside, as before: those senders keep a pending mark with the character and resend after the next heartbeat.
local INSTANCE_OK = { help = true, helpok = true }
local function inInstance() return IsInInstance and IsInInstance() == true end
-- Inside, the group channel and whispers pass (measured 2026-10-16): what is sent with { raid = true } goes there
-- (opts.group: to my group, over RAID/PARTY; else a whisper). Never during a fight: a boss fight drops addon
-- messages silently, so they wait for its end (and a lockdown's 11 keeps them, as for the rest). Held ten minutes at
-- most. A group copy is only for inside: out of the instance (or out of the group) it is dropped, as the guild copy
-- reaches everyone then.
local function fighting()
	if (InCombatLockdown and InCombatLockdown() == true) or (UnitAffectingCombat and UnitAffectingCombat("player") == true) then return true end
	local ok, busy = pcall(function() return IsEncounterInProgress and IsEncounterInProgress() end)   -- a boss fight, dead or alive
	return ok and ns.Plain(busy) == true
end
-- Can a group copy go now: inside an instance, in a group, the transport on.
function C.GroupOpen() return active ~= "none" and inInstance() and groupChannel() ~= nil end

-- A missing recipient is asynchronous on Forever: SendAddonMessage may return 0.
local unavailable, recentlyHeard = {}, {}
local function targetKey(name) return ns.ShortName(name):lower() end
function C.CancelTarget(target)
 local key = targetKey(target)
 unavailable[key] = GetTime() + 120
 recentlyHeard[key] = nil
 for i = #queue, 1, -1 do
  if queue[i].target and targetKey(queue[i].target) == key then drop(table.remove(queue, i)) end
 end
 sweep()
 C.stats.queued = #queue
 local held = 0
 for _, item in ipairs(queue) do if item.heldAt then held = held + 1 end end
 C.stats.held = held
end
-- Read the live queue so sent, cancelled and evicted packets stop counting.
function C.HasPendingSync(target, syncType)
 local key = targetKey(target)
 for _, item in ipairs(queue) do
  if item.syncType == syncType and item.target and targetKey(item.target) == key then
   return true
  end
 end
 return false
end
function C.TargetAvailable(target)
 local key = targetKey(target)
 if unavailable[key] and unavailable[key] > GetTime() then return false end
 unavailable[key] = nil
 if recentlyHeard[key] and GetTime() - recentlyHeard[key] < 120 then return true end
 local R = ns.Roster
 for _, member in ipairs(R and R.GuildMembers and R.GuildMembers() or {}) do
  if targetKey(member.name) == key then return member.online ~= false end
 end
 return true -- missing/unreadable roster is unknown, not proof of disconnection
end
function C.TargetSystemMessage(message)
 message = ns.Plain(message)
 if type(message) ~= "string" then return end
 local fmt = ns.Plain(ERR_CHAT_PLAYER_NOT_FOUND_S)
 if type(fmt) ~= "string" then return end
 local before, after = fmt:match("^(.-)%%s(.*)$")
 if not before then return end
 local function escape(x) return (x:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1")) end
 local target = message:match("^" .. escape(before) .. "(.+)" .. escape(after) .. "$")
 if target then C.CancelTarget(target) end
end

local function pump()
	local now = GetTime()
	allowance = math.min(10, allowance + (now - lastTick))
	lastTick = now
	if #queue == 0 then return end
	-- held too long (inside an instance, or under a lockdown): gone; whole-state senders re-mark pending
	for i = #queue, 1, -1 do
		local item = queue[i]
		if item.heldAt and now - item.heldAt > (item.raid and C.HOLD_RAID or C.LONG_HOLD[item.kind] and C.HOLD_LONG or item.lane == "urgent" and C.HOLD_URGENT or C.HOLD_NORMAL) then
			table.remove(queue, i); drop(item)
		elseif item.group and not (inInstance() and groupChannel()) then   -- out of the instance or the group: the guild copy does it
			table.remove(queue, i); drop(item)
		end
	end
	sweep()
 local offline, checked = {}, {}
 for _, item in ipairs(queue) do
  if item.target and not checked[item.target] then
   checked[item.target] = true
   if not C.TargetAvailable(item.target) then offline[item.target] = true end
  end
 end
 for target in pairs(offline) do C.CancelTarget(target) end
	local inside = inInstance()
	if inside then   -- entering an instance: what cannot wait is dropped (its sender re-marks it pending)
		for j = #queue, 1, -1 do
			local item = queue[j]
			if not INSTANCE_OK[item.kind] and not item.hold and not item.raid then
				table.remove(queue, j); drop(item)
			end
		end
		sweep()
	end
	-- No pre-check of the restriction flags: on Forever they read true outside combat while sends still work
	-- (spike). SendAddonMessage returns 11 under a real lockdown and the loop below keeps the queue.
	local i = 1
	local fight = fighting()
	local LS = ns.LootSession
	local sessionWaits = LS and LS.Busy and LS.Busy()
	while i <= #queue and allowance >= 1 do
		local item = queue[i]
		if (item.raid and fight) or (inside and not INSTANCE_OK[item.kind] and not item.raid) then
			item.heldAt = item.heldAt or now
			i = i + 1
		elseif item.raid and (allowance < C.RAID_SPARE or sessionWaits) then   -- the live session first: these wait a moment
			i = i + 1
		else
		table.remove(queue, i)
		local r = (not item.canSend or item.canSend()) and rawSend(item.text, item.target, item.group) or -1
		if r == 0 then
			C.stats.sent = C.stats.sent + 1; allowance = allowance - 1
			local k = label(item); C.sentKinds[k] = (C.sentKinds[k] or 0) + 1
			if item.onSent then item.onSent() end
		elseif r == 11 then   -- lockdown: keep everything, try again later
			item.heldAt = item.heldAt or now
			table.insert(queue, i, item); C.stats.lockdownSkips = C.stats.lockdownSkips + 1; break
		elseif r == 3 or r == 8 or r == 7 then   -- throttled, or the hidden channel is not joined yet: retry on a later pump
			table.insert(queue, i, item); C.stats.retries = C.stats.retries + 1; break
		elseif not item.target and not item.group and ns.db.settings.transport == "auto" and active == "guild" then
			ns.Log("GUILD send failed (%s); switching to hidden channel", tostring(r))
			active = "channel"; ensureChannel(); table.insert(queue, i, item); ns.Fire("LM_COMM_READY", active); break
		else
			-- invalid prefix/message/type, or the whisper target is gone: nothing a retry fixes. Out of the queue all the
			-- same: its sender is told (onDrop, LM_COMM_DROPPED) as for any drop, or a record of mine stayed marked as
			-- queued and never went again that session. Counted once, as dropped (and under its kind in /lm informe's
			-- "dropped by kind"): stats.bad counts the malformed messages I receive, and counting it there as well
			-- showed one refusal twice in the report.
			drop(item)
			if item.blob then sweep(); break end   -- its other chunks left the queue: the indexes moved, go on next pump
		end
		end
	end
	local held = 0
	for _, item in ipairs(queue) do if item.heldAt then held = held + 1 end end
	C.stats.queued, C.stats.held = #queue, held
end
C.Pump = pump

local LATEST_ONLY = { wl = true, gp = true, pf = true, gv = true, tb = true, xp = true, al = true, sl = true, pt = true, ac = true }
-- Into the queue: urgent after the last urgent item, normal at the end; over the cap the oldest normal item goes.
local function enqueue(item)
	if item.lane == "urgent" then
		local at = 1
		for i = 1, #queue do if queue[i].lane == "urgent" then at = i + 1 end end
		table.insert(queue, at, item)
	else
		queue[#queue + 1] = item
	end
	while #queue > C.MAX_QUEUE do
		local at = #queue
		for i = 1, #queue do if queue[i].lane ~= "urgent" then at = i; break end end
		drop(table.remove(queue, at))
		sweep()
	end
	C.stats.queued = #queue
end
local function laneOf(kind, prio)
	if prio == "now" or prio == "urgent" or (prio == nil and C.URGENT[kind]) then return "urgent" end
	return "normal"
end
-- A whisper to a guildmate (the catch-up answers): the bare name, no realm; spaces in the name stay.
function C.Whisper(kind, fields, target, prio, opts)
	if active == "none" or not IsInGuild() or not target then return false end
	if inInstance() and not (opts and (opts.hold or opts.raid)) then return false end
	local text, why = C.Encode(kind, fields)
	if not text then ns.Log("encode %s failed: %s", kind, tostring(why)); return false end
 if not C.TargetAvailable(target) then return false end
	local bare = ns.ShortName(target):match("^([^%-]+)") or target
	enqueue({ text = text, kind = kind, lane = laneOf(kind, prio), target = opts and opts.fullTarget or bare, syncType = opts and opts.syncType, canSend = opts and opts.canSend, hold = opts and opts.hold, raid = opts and opts.raid, onSent = opts and opts.onSent, onDrop = opts and opts.onDrop, of = opts and opts.of, blob = opts and opts.blob })
	pump()
	return true
end
-- opts: { hold = true } to wait inside an instance instead of being refused; onSent = fn when it really went;
-- onDrop = fn when the queue dropped it (over its cap, held too long, its whisper target gone).
-- { group = true }: to my group (RAID/PARTY) instead of the guild, only inside an instance (see C.GroupOpen).
function C.Send(kind, fields, prio, opts)
	if active == "none" or not IsInGuild() then return false end
	local group = opts and opts.group or nil
	if group and not C.GroupOpen() then return false end
	if not group and inInstance() and not INSTANCE_OK[kind] and not (opts and opts.hold) then return false end
	local text, why = C.Encode(kind, fields)
	if not text then ns.Log("encode %s failed: %s", kind, tostring(why)); return false end
	local item = { text = text, kind = kind, lane = laneOf(kind, prio), hold = opts and opts.hold, group = group, raid = group or (opts and opts.raid) or nil, onSent = opts and opts.onSent, onDrop = opts and opts.onDrop, of = opts and opts.of, blob = opts and opts.blob }
	if group then enqueue(item); pump(); return true end
	if kind == "hb" then   -- only the newest heartbeat waits, in the queued one's place: what followed it stays after it
		local at
		for i = 1, #queue do if queue[i].kind == "hb" then at = at or i end end
		if at then
			for i = #queue, at + 1, -1 do if queue[i].kind == "hb" then table.remove(queue, i) end end
			item.heldAt = queue[at].heldAt
			queue[at] = item
			C.stats.queued = #queue
			pump()
			return true
		end
	end
	if LATEST_ONLY[kind] then   -- each one carries the whole state: an older copy still waiting would overwrite it
		for i = #queue, 1, -1 do if queue[i].kind == kind and not queue[i].target and not queue[i].group then table.remove(queue, i) end end
	end
	enqueue(item)
	pump()
	return true
end

function C.OnMessage(kind, fn) handlers[kind] = handlers[kind] or {}; table.insert(handlers[kind], fn) end

-- My own echo comes back on GUILD/CHANNEL. Forever spells the sender "Name Realm" as well as "Name-Realm", so
-- compare on letters and digits only, against both "Name" and "NameRealm".
local function norm(s) return (tostring(s):lower():gsub("[^%w]", "")) end
local meKeys = {}
local function isMe(sender, name)
	return meKeys[norm(sender)] or meKeys[norm(name)] or false
end
-- What may come over my group's channel (RAID/PARTY): the kinds listed here (the loot records, which the record layer
-- marks, and their tombstones), blob chunks carrying one of them, and nothing else. The live loot session hears its
-- own kinds on that channel by itself (LootSession.lua).
C.GROUP_KINDS = {}
local function groupKind(kind, fields)
	if kind == "bl" then return true end
	if kind == "x" then return C.GROUP_KINDS[fields.t] == true end
	return C.GROUP_KINDS[kind] == true
end
local function isGroupChannel(channel) return channel == "PARTY" or channel == "RAID" end
-- Is this guildmate in my group now (by the short name, as the group's names are read).
local function inMyGroup(name)
	local LR = ns.LootRaid
	if not (LR and LR.GroupNames) then return false end
	for _, n in ipairs(LR.GroupNames()) do if n == name then return true end end
	return false
end
local function deliver(kind, fields, name, sender, channel)
	if isGroupChannel(channel) and not groupKind(kind, fields) then C.stats.bad = C.stats.bad + 1; return end
	C.stats.received = C.stats.received + 1
	for _, fn in ipairs(handlers[kind] or {}) do fn(fields, name, sender, channel) end
end

------------------------------------------------------------------ blobs
-- A message too big for one goes as chunks of kind "bl": k = blob id, i = "index/total", p = up to 150 chars of the
-- inner message ("kind~k=v;k=v", escaped as any field). Reassembled in any order, duplicates ignored, and an
-- incomplete blob is dropped after 30 s. No acknowledgements: whatever is lost goes again on the next occasion.
C.SCHEMA.bl = { k = word(8), i = chunkIndex(7), p = function(v) return type(v) == "string" and #v >= 1 and #v <= 150 end }
C.REQUIRED.bl = { "k", "i", "p" }
C.BLOB_PART, C.BLOB_WAIT = 150, 30
local blobSeq = 0
local function innerText(kind, fields)
	local ok, why = C.Validate(kind, fields)
	if not ok then return nil, why end
	local keys, parts = {}, {}
	for k in pairs(fields) do keys[#keys + 1] = k end
	table.sort(keys)
	for _, k in ipairs(keys) do parts[#parts + 1] = k .. "=" .. esc(fields[k]) end
	return kind .. "~" .. table.concat(parts, ";")
end
-- One message when it fits, else chunks; same prio, target (a whisper) and opts as C.Send / C.Whisper. The
-- opts.onSent of a blob fires when its last chunk went.
function C.SendBig(kind, fields, prio, target, opts)
	if C.Encode(kind, fields) then
		if target then return C.Whisper(kind, fields, target, prio, opts) end
		return C.Send(kind, fields, prio, opts)
	end
	local inner, why = innerText(kind, fields)
	if not inner then ns.Log("blob %s: %s", kind, tostring(why)); return false end
	local total = math.ceil(#inner / C.BLOB_PART)
	if total > 99 then return false end
	blobSeq = (blobSeq + 1) % 10000
	local id = string.format("%04x%04d", math.floor(GetTime()) % 65536, blobSeq)
	local parts = {}
	for i = 1, total do
		parts[i] = { k = id, i = i .. "/" .. total, p = inner:sub((i - 1) * C.BLOB_PART + 1, i * C.BLOB_PART) }
		if not C.Encode("bl", parts[i]) then return false end   -- escaping made a chunk too long: nothing rather than half
	end
	-- The chunks share one blob: one dropped takes the others out of the queue, its sender is told once, and the last
	-- chunk's onSent does not fire when an earlier chunk was dropped (the blob never arrives whole).
	local ok, blob = true, {}
	local onSent = opts and opts.onSent and function() if not blob.dropped then opts.onSent() end end
	for i = 1, total do
		local o = opts and { hold = opts.hold, group = opts.group, raid = opts.raid, onSent = i == total and onSent or nil, fullTarget = opts.fullTarget, syncType = opts.syncType, canSend = opts.canSend, onDrop = opts.onDrop, of = kind, blob = blob }
			or { of = kind, blob = blob }
		if target then ok = C.Whisper("bl", parts[i], target, prio, o) and ok else ok = C.Send("bl", parts[i], prio, o) and ok end
	end
	return ok
end
local buffers = {}   -- [name .. ":" .. id] = { total, parts, have, at }
local function onChunk(f, name, sender, channel)
	local idx, total = f.i:match("^(%d+)/(%d+)$")
	idx, total = tonumber(idx), tonumber(total)
	if not idx or idx < 1 or idx > total then return end
	local key = name .. ":" .. f.k
	local b = buffers[key]
	if b and (b.total ~= total or GetTime() - b.at > C.BLOB_WAIT) then b = nil end
	if not b then b = { total = total, parts = {}, have = 0, at = GetTime() }; buffers[key] = b end
	if b.parts[idx] then return end
	b.parts[idx] = f.p; b.have = b.have + 1
	if b.have < b.total then return end
	buffers[key] = nil
	local kind, body = table.concat(b.parts):match("^([%w_]+)~(.*)$")
	if not kind or kind == "bl" then C.stats.bad = C.stats.bad + 1; return end
	local fields = {}
	for pair in (body .. ";"):gmatch("([^;]*);") do
		if pair ~= "" then
			local k, v = pair:match("^([%w_]+)=(.*)$")
			if not k then C.stats.bad = C.stats.bad + 1; return end
			fields[k] = unesc(v)
		end
	end
	local schema = C.SCHEMA[kind]
	if schema then for k, v in pairs(fields) do if NUMERIC[schema[k]] and v:match(CANON) then fields[k] = tonumber(v) end end end
	if not C.Validate(kind, fields) then C.stats.bad = C.stats.bad + 1; return end
	deliver(kind, fields, name, sender, channel)
end
handlers.bl = { onChunk }
ns.Every("blobs", 10, function() for k, b in pairs(buffers) do if GetTime() - b.at > C.BLOB_WAIT then buffers[k] = nil end end end)

-- 0.3.x clients: not data any more (clean cut). Mark them, and give them one old-style heartbeat with my version
-- every 5 minutes, so their own "a newer LevelMates exists" notice tells them to update.
local lastLegacyHb = -math.huge
local function onLegacy(channel, sender)
	if channel ~= "GUILD" then return end
	local name = ns.ShortName(sender)
	if isMe(sender, name) then return end
	C.stats.legacy = (C.stats.legacy or 0) + 1
	ns.Fire("LM_LEGACY_SEEN", name)
	if GetTime() - lastLegacyHb < 300 then return end
	lastLegacyHb = GetTime()
	local _, class = UnitClass("player")
	local old = "v1" .. US .. "hb" .. US .. "c=" .. esc(class or "WARRIOR") .. ";l=" .. (UnitLevel("player") or 1)
		.. ";v=" .. esc(ns.VERSION) .. ";z=" .. (C_Map.GetBestMapForUnit("player") or 0)
	C_ChatInfo.SendAddonMessage(C.LEGACY_PREFIX, old, "GUILD")
end
C.waiting = {}   -- whispers that arrived before the guild list (see below)
local function onAddonMessage(prefix, text, channel, sender)
	if prefix == C.LEGACY_PREFIX then
		if not (issecretvalue and issecretvalue(sender)) then onLegacy(channel, sender) end
		return
	end
	if prefix ~= C.PREFIX then return end
	if issecretvalue and (issecretvalue(text) or issecretvalue(sender)) then return end
	local group = isGroupChannel(channel)
	if channel ~= "GUILD" and channel ~= "CHANNEL" and channel ~= "WHISPER" and not group then return end
	if channel == "CHANNEL" and active ~= "channel" then return end
	local name = ns.ShortName(sender)
	if isMe(sender, name) then return end
	-- The group's channel carries the live loot session too (its own listener): only what is listed for it here,
	-- quietly, and only from a guildmate in my group (checked below, with the rest).
	if group then
		local k, f = C.Decode(text)
		if not k or not groupKind(k, f) or active == "none" then return end
	end
	-- GUILD reaches members only; the hidden channel and whispers are open to anyone: guildmates only there. Before
	-- the guild list has loaded (login), nobody can be checked: keep it, ask for the list, and look again when it comes.
	if channel ~= "GUILD" and ns.Roster and ns.Roster.IsGuildmate and not ns.Roster.IsGuildmate(name) then
		if ns.Roster.RosterLoaded and not ns.Roster.RosterLoaded() and #C.waiting < 200 then
			C.waiting[#C.waiting + 1] = { prefix, text, channel, sender }
			if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
			return
		end
		C.stats.bad = C.stats.bad + 1; return
	end
	local kind, fields = C.Decode(text)
	if not kind then C.stats.bad = C.stats.bad + 1; return end
	if group and not inMyGroup(name) then C.stats.bad = C.stats.bad + 1; return end
 if kind == "bye" then
  C.CancelTarget(name)
 else
  local key = targetKey(name)
  unavailable[key] = nil
  recentlyHeard[key] = GetTime()
 end
	deliver(kind, fields, name, sender, channel)
end

ns.On("LM_GUILD_ROSTER", function()
 recentlyHeard = {}
	if #C.waiting == 0 or not ns.Roster.RosterLoaded() then return end
	local list = C.waiting
	C.waiting = {}
	for _, m in ipairs(list) do onAddonMessage(m[1], m[2], m[3], m[4]) end
end)

-- Feed a message into the receive path as if it had arrived (used by /lm sim). Sends nothing.
function C.Inject(text, sender) onAddonMessage(C.PREFIX, text, "GUILD", sender) end

local frame
function C.Start()
	local myName, myRealm = ns.Me(), GetRealmName()
	meKeys = { [norm(myName)] = true, [norm(myName .. (myRealm or ""))] = true }
	C_ChatInfo.RegisterAddonMessagePrefix(C.PREFIX)
	C_ChatInfo.RegisterAddonMessagePrefix(C.LEGACY_PREFIX)
	active = pickTransport()
	if active == "channel" then ensureChannel() end
	if not frame then
		frame = CreateFrame("Frame")
		frame:SetScript("OnEvent", function(_, event, ...)
			if event == "CHAT_MSG_ADDON" then onAddonMessage(...)
   elseif event == "CHAT_MSG_SYSTEM" then C.TargetSystemMessage(...)
			else C_Timer.After(2, pump) end   -- out of an instance or a fight: what waited goes now
		end)
	end
	frame:RegisterEvent("CHAT_MSG_ADDON")
 frame:RegisterEvent("CHAT_MSG_SYSTEM")
	frame:RegisterEvent("ZONE_CHANGED_NEW_AREA"); frame:RegisterEvent("PLAYER_REGEN_ENABLED"); frame:RegisterEvent("PLAYER_ENTERING_WORLD")
	lastTick = GetTime()
	ns.Every("comm", 0.2, pump)   -- on the addon's one ticker; an empty queue returns at once
	ns.Fire("LM_COMM_READY", active)
end
-- Send now, bypassing the queue: only for goodbyes (logout, sharing off) when no later pump will run.
-- Same gates as C.Send; returns true when the client accepted it.
function C.SendImmediate(kind, fields)
	if active == "none" or not IsInGuild() then return false end
	if inInstance() and not INSTANCE_OK[kind] then return false end
	local text = C.Encode(kind, fields)
	if not text then return false end
	return rawSend(text) == 0
end

function C.Stop()
	if active ~= "none" then ns.Fire("LM_COMM_STOPPING") end   -- last chance to withdraw things while we can still send
	ns.Cancel("comm")
	if frame then frame:UnregisterAllEvents() end
	queue = {}; active = "none"; channelId = nil
	ns.Fire("LM_COMM_STOPPED")
end
function C.ActiveTransport() return active end
function C.IsReady() return active ~= "none" end

ns.On("LM_LOADED", function() if ns.db.settings.share then C.Start() end end)
ns.On("LM_LOGOUT", function()
	if C.IsReady() and not inInstance() then
		ns.Fire("LM_BEFORE_BYE")   -- modules withdraw what they announced (group finder ad) before the goodbye
		rawSend(C.Encode("bye", {}))
	end
end)
