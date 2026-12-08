-- Sync.lua: shared records. Each is { t = type, id, o = owner, v = rev (server time of the owner's change), e = expiry,
-- dead = tombstone, d = data, pending = not out yet }. Board types are kept by everyone and relayed to whoever logs in
-- later; personal types come only from their owner. A newer rev wins; a tombstone keeps a record from coming back
-- until it expires. Spec 2026-10-12-levelmates-sync-v2-design (3).
local _, ns = ...
local S = {}
ns.Sync = S
local C, R = ns.Comm, ns.Roster
local types = {}
S.FUTURE = 300
S.BATCH = 20     -- records a catch-up hands over per type   -- a rev further ahead than this is a broken clock, not news
S.BUSY = 100     -- messages waiting in my queue from which I leave catch-up answers to guildmates with room
S.QUIET = 5      -- seconds since a catch-up last brought me a record of a type, below which it is still arriving
S.SETTLE = 120   -- seconds since a catch-up last brought me a record I lacked, below which I am still catching up
local inQueue = setmetatable({}, { __mode = "k" })   -- records queued but not out yet (never saved)

local function now() return GetServerTime() end
local function me() return ns.Me() end
local function store(t)
	ns.db.sync = ns.db.sync or {}
	local g = ns.GuildKey()
	ns.db.sync[g] = ns.db.sync[g] or {}
	ns.db.sync[g][t] = ns.db.sync[g][t] or {}
	return ns.db.sync[g][t]
end
S.Store = store

function S.OwnerRecordId(owner)
	local a, b = 5381, 7
	for i = 1, #owner do
		local byte = owner:byte(i)
		a = (a * 33 + byte) % 2147483647
		b = (b * 131 + byte) % 2147483629
	end
	return string.format("%08x%08x", a, b)
end

-- A loot record's change is also told to whoever listens (LootNotice: my points and items), with the record.
local function fire(spec, rec, old, how)
	if spec.onChange then spec.onChange(rec, old, how) end
	if spec.group and how ~= "expired" then ns.Fire("LM_LOOT_RECORD", rec, old, how) end
end

-- On the wire a record is a message of its own type: its data fields plus id, o (only when the owner is not the
-- sender), v and e. A tombstone is kind "x" with the type in t.
local function wire(rec, target)
	local f = { id = rec.id, v = rec.v, e = rec.e }
	if rec.o ~= me() or target then f.o = rec.o end
	for k, v in pairs(rec.d or {}) do f[k] = v end
	return f
end
-- A loot record of mine (spec.group) written inside an instance also goes to my group at once (0.12.1): the game
-- closes the guild channel there (11), so the guild copy waits for the exit, while the raid channel is open. Once per
-- record (a /reload inside forgets it: what is still pending waits for the exit, as before). Receivers take it as any
-- live record (Comm lets only these kinds in from a guildmate in the group; S.Receive's checks are the same); the guild
-- copy later is then known and ignored.
local groupSent = setmetatable({}, { __mode = "k" })
local function toGroup(rec, spec)
	if not spec.group or groupSent[rec] or rec.o ~= me() or not C.GroupOpen() then return end
	groupSent[rec] = true
	if rec.dead then C.Send("x", { t = rec.t, id = rec.id, v = rec.v, e = rec.e }, "normal", { group = true })
	else C.SendBig(rec.t, wire(rec), "normal", nil, { group = true }) end
end
-- onDrop (a catch-up whisper only): told if the queue drops it. raid: a catch-up whisper that may go inside an
-- instance (S.GroupCatchup).
local function send(rec, target, onDrop, raid)
	local spec = types[rec.t]
	if spec.relayFrom and not spec.relayFrom(rec.o, me()) then return false end
	local mine = rec.o == me() and not target
	local opts = mine and { hold = true, onSent = function() inQueue[rec] = nil; rec.pending = nil end, onDrop = function() inQueue[rec] = nil end }
		or { hold = not raid or nil, raid = raid, syncType = target and rec.t, onDrop = target and onDrop or nil }
	-- Marked queued before the send: it may go out (onSent) or be dropped (onDrop) inside it, and a mark set after
	-- would stick, so the record would never go again that session.
	if mine then inQueue[rec] = true end
	local ok
	if rec.dead then
		local f = { t = rec.t, id = rec.id, v = rec.v, e = rec.e }
		if rec.o ~= me() or target then f.o = rec.o end
		if target then ok = C.Whisper("x", f, target, "normal", opts) else ok = C.Send("x", f, spec.lane, opts) end
	else
		ok = C.SendBig(rec.t, wire(rec, target), target and "normal" or spec.lane, target, opts)   -- catch-up never ahead of help
	end
	if not ok and mine then inQueue[rec] = nil end
	if mine then toGroup(rec, spec) end
	return ok
end
S.Send = send

-- spec: { class = "board"|"personal", life = seconds, fields = { name = check }, required = { names },
--         lane = "urgent"|"normal", may = function(rec, who, fields) -> may who change it (default: its owner;
--               fields: the new data when known, a write or a received record, nil for a removal),
--         max = live records kept, onChange = function(rec, old, how) how = "mine"|"live"|"catchup"|"expired",
--         relayKeep = function(rec) -> hand it to newcomers, relayMax = n newest at most,
--         idOwner = function(id, owner) -> may this owner hold this id (ids made from a name),
--         accept = function(fields, owner) -> is this owner allowed to say this (checked on receive),
--         canAnswer = function(to) -> optional permission gate before claiming a catch-up response,
--         writerTieBreak = true: resolve same-revision shared edits by author; include author in digest,
--         relayFrom = function(owner, sender) -> optional trusted relay gate for records AND tombstones,
--         digest = "relayed": the hello summary covers what a catch-up hands over (see S.Digest; the default is the
--                  0.11.0 summary, which old clients still send),
--         writerOwns = true: the last writer becomes the owner (shared notes: whoever may edit),
--         group = true: a loot record: inside an instance mine also go to my group at once (see toGroup) }
function S.Define(t, spec)
	spec.class = spec.class or "board"
	spec.may = spec.may or function(rec, who) return rec.o == who end
	types[t] = spec
	local schema = { id = C.V.word(24), o = C.V.text(48), v = C.V.int(0, 4000000000), e = C.V.int(0, 4000000000) }
	for k, fn in pairs(spec.fields or {}) do schema[k] = fn end
	C.SCHEMA[t] = schema
	local req = { "id", "v", "e" }
	for _, k in ipairs(spec.required or {}) do req[#req + 1] = k end
	C.REQUIRED[t] = req
	if spec.group then C.GROUP_KINDS[t] = true end
	C.OnMessage(t, function(f, name, _, channel) S.Receive(t, f, name, channel == "WHISPER", channel) end)
end

-- Mine: stored at once, sent (held inside an instance), pending until it really went. data._exp: an earlier end
-- than the type's life (a meetup ends after its hour). data.sim: a /lm sim sample, never sent.
function S.Put(t, id, data, owner)
	local spec = types[t]
	local s = store(t)
	local old = s[id]
	if old and not old.dead and not spec.may(old, me(), data) then return false end
	local exp = math.min(now() + spec.life, data._exp or (now() + spec.life))
	data._exp = nil
	local rec = { t = t, id = id, o = owner or me(), v = math.max(now(), (old and old.v or 0) + 1), e = exp, d = data }
	if old and old.dead and old.o ~= rec.o and not spec.may(old, me(), data) then return false end
	s[id] = rec
	if not data.sim then rec.pending = true; send(rec) end
	fire(spec, rec, old, "mine")
	return true
end

function S.Remove(t, id)
	local spec = types[t]
	local s = store(t)
	local old = s[id]
	if not old or old.dead or not spec.may(old, me()) then return false end
	local rec = { t = t, id = id, o = spec.removerOwns and me() or old.o, v = math.max(now(), old.v + 1), e = old.e, dead = true }
	s[id] = rec
	if not (old.d and old.d.sim) then rec.pending = true; send(rec) end
	fire(spec, rec, old, "mine")
	return true
end

local function trusted(name) return R.IsGuildmate(name) or R.mates[name] ~= nil end

-- When a catch-up (a whisper) last brought me a record or tombstone of each type, kept or not, and the gap before it;
-- and when one last changed my copy. While one is still arriving I do not ask a second guildmate for the same type
-- (the "hd" handler below); while one is still changing my copy I do not answer for that type (answer()).
local arrived = {}   -- [type] = { at = GetTime(), gap = seconds since the one before (0: none in the last minute), changed }
local function note(t)
	local at, last = GetTime(), arrived[t]
	arrived[t] = { at = at, gap = (last and at - last.at < 60) and at - last.at or 0, changed = last and last.changed }
end
local function changed(t) if arrived[t] then arrived[t].changed = GetTime() end end
-- Recent: less than S.QUIET seconds ago, or less than three of the gaps between them (a sender whose queue drains at
-- the server's pace hands a long catch-up over a record every few seconds, shared with its other catch-ups).
local function recent(t, when)
	local a = arrived[t]
	return a ~= nil and when ~= nil and GetTime() - when < math.max(S.QUIET, 3 * a.gap)
end
local function arriving(t) return recent(t, arrived[t] and arrived[t].at) end
-- Still catching up: a catch-up brought me a record I lacked less than S.SETTLE seconds ago. A fixed wait, not the
-- gaps above: a long catch-up from a queue shared with others (and drained at the server's pace) can pause for a
-- minute, and in that pause I answered every hello with my half copy.
local function catchingUp(t) local a = arrived[t]; return a ~= nil and a.changed ~= nil and GetTime() - a.changed < S.SETTLE end
-- Is my copy of a type still incomplete: a catch-up of it arriving, or one that brought me records I lacked less than
-- S.SETTLE seconds ago (the DKP decay waits for it: it cuts the balances as they are here).
function S.CatchingUp(t) return catchingUp(t) or arriving(t) end
-- channel: what it came over; on the group's (RAID/PARTY) only the sender's own records count: a real group copy is
-- always its writer's (toGroup leaves o out), and a relay there would let any guildmate in the raid pass someone
-- else's word off.
local function groupChannel(channel) return channel == "RAID" or channel == "PARTY" end
function S.Receive(t, f, sender, catchup, channel)
	local spec = types[t]
	if not spec then return end
	if groupChannel(channel) and f.o and f.o ~= sender then return end
	if catchup then note(t) end
	local owner = f.o or sender
	if owner ~= sender and spec.class == "personal" then return end   -- personal state only from its owner
	if owner ~= sender and spec.writerOwns and not catchup then return end   -- someone else's word, live: only its writer says it
	if owner == me() then return end
	if not trusted(owner) or not trusted(sender) then return end
	if spec.relayFrom and not spec.relayFrom(owner, sender) then return end
	if f.v > now() + S.FUTURE or f.e < now() then return end
	if spec.idOwner and not spec.idOwner(f.id, owner) then return end   -- an id made from someone else's name
	if spec.accept and not spec.accept(f, owner) then return end
	local s = store(t)
	local old = s[f.id]
	if old and old.o ~= owner and not spec.may(old, owner, f) then return end   -- an id belongs to its owner
	if old and old.v >= f.v then
		if not (spec.writerTieBreak and old.v == f.v and not old.dead and owner > old.o) then return end
	end
	local d = {}
	for k, v in pairs(f) do if k ~= "id" and k ~= "o" and k ~= "v" and k ~= "e" then d[k] = v end end
	if spec.max and not (old and not old.dead) then
		local n = 0
		for _, r in pairs(s) do if not r.dead and r.e >= now() then n = n + 1 end end
		if n >= spec.max then return end
	end
	local rec = { t = t, id = f.id, o = (spec.writerOwns and owner) or (old and old.o or owner), v = f.v, e = math.min(f.e, now() + spec.life + S.FUTURE), d = d }   -- never longer than the type lives
	s[f.id] = rec
	if catchup then changed(t) end
	fire(spec, rec, old and not old.dead and old or nil, catchup and "catchup" or "live")
end

C.SCHEMA.x = { t = C.V.word(12), id = C.V.word(24), o = C.V.text(48), v = C.V.int(0, 4000000000), e = C.V.int(0, 4000000000) }
C.REQUIRED.x = { "t", "id", "v", "e" }
C.OnMessage("x", function(f, sender, _, channel)
	local spec = types[f.t]
	if not spec then return end
	if groupChannel(channel) and f.o and f.o ~= sender then return end   -- only the sender's own, as for records
	if channel == "WHISPER" then note(f.t) end
	local owner = f.o or sender
	if owner ~= sender and spec.class == "personal" then return end
	if owner == me() or not trusted(owner) or not trusted(sender) then return end
	if spec.relayFrom and not spec.relayFrom(owner, sender) then return end
	if f.v > now() + S.FUTURE or f.e < now() then return end
	if spec.idOwner and not spec.idOwner(f.id, owner) then return end
	local s = store(f.t)
	local old = s[f.id]
	if old and old.v >= f.v then
		if not (spec.writerTieBreak and old.v == f.v and not old.dead) then return end
	end
	if old and not spec.may(old, owner) then return end
	s[f.id] = { t = f.t, id = f.id, o = (spec.removerOwns and owner) or (old and old.o or owner), v = f.v, e = math.min(f.e, now() + spec.life + S.FUTURE), dead = true }
	if channel == "WHISPER" then changed(f.t) end
	if old and not old.dead then fire(spec, s[f.id], old, "live") end
end)

-- Live records (no tombstones, not expired), oldest change first.
function S.Get(t, id)
	local r = store(t)[id]
	if r and not r.dead and r.e >= now() then return r end
end
function S.List(t, keep)
	local out = {}
	for _, r in pairs(store(t)) do if not r.dead and r.e >= now() and (not keep or keep(r)) then out[#out + 1] = r end end
	table.sort(out, function(a, b) if a.v ~= b.v then return a.v < b.v end; return a.id < b.id end)
	return out
end
-- What a catch-up hands on: live records and tombstones, no samples, what the type keeps for newcomers.
local function kept(spec, r)
	return r.e >= now() and not (r.d and r.d.sim) and (r.dead or not spec.relayKeep or spec.relayKeep(r))
end
local function relayable(spec, r)
	return kept(spec, r) and (not spec.relayFrom or spec.relayFrom(r.o, me()))
end
local function newestFirst(a, b) if a.v ~= b.v then return a.v > b.v end; return a.id > b.id end
-- The live ahead of the tombstones, each newest first: a window of the newest records must not let cancelled things
-- push out one still live.
local function liveFirst(a, b) if (a.dead or false) ~= (b.dead or false) then return not a.dead end; return newestFirst(a, b) end
-- digest = "relayed": what a catch-up of this type can hand over, the same for every holder, live first, at most
-- relayMax. Both the summary and the catch-up (batch) use it, so after one catch-up they match.
-- The summary is worked out on every hello (mine and each guildmate's) and its sum does not depend on the order: a set
-- no longer than the window is the whole window and is sorted only when the order matters (ordered: a catch-up).
local function window(spec, t, ordered)
	local list = {}
	for _, r in pairs(store(t)) do if kept(spec, r) then list[#list + 1] = r end end
	local max = spec.relayMax or S.BATCH
	if #list > max then
		table.sort(list, liveFirst)
		for i = #list, max + 1, -1 do list[i] = nil end
	elseif ordered then
		table.sort(list, liveFirst)
	end
	return list
end
-- A type's summary: count and a sum of its records. Mix each revision with its record identity before summing.
-- Summing the revisions separately would hide differences when revisions swap between IDs.
-- Which records it covers (two definitions, so a guildmate still on 0.11.0 or older keeps matching):
--  * by default, as 0.11.0: every record I could relay. Unchanged, so old and new clients still agree on these types.
--  * digest = "relayed" (opted in per type): the window above. For the types whose old summary could never match
--    between two guildmates holding the same: the wall (fe) hands over its 40 newest but the summary counted every
--    entry of the last two days, and the types only officers relay (builds, bounties…) were counted only as far as I
--    may relay them, so a member and an officer holding the same builds differed on every hello and the officer
--    re-whispered them all every time. A client on 0.11.0 still sends the old summary for these types until it
--    updates; an old officer and a new member agree (both count every record, while there are no more than relayMax).
--    What lies past the window (bounty decisions older than the newest 500, say) is neither summed nor handed over,
--    so a catch-up does not repair it: the same completeness as 0.11.0 (which handed over the same newest records),
--    for far less traffic.
local function each(spec, t, fn)
	if spec.digest == "relayed" then
		for _, r in ipairs(window(spec, t)) do fn(r) end
	else
		for _, r in pairs(store(t)) do if relayable(spec, r) then fn(r) end end
	end
end
local function mix(spec, sum, r)
	local author = 0
	if spec.writerTieBreak then for i = 1, #r.o do author = (author * 31 + r.o:byte(i)) % 1000003 end end
	local id = 0
	for i = 1, #r.id do id = (id * 31 + r.id:byte(i)) % 1000003 end
	local factor = 1 + (id * 31 + author) % 1000003
	local revision = r.v * 2.0 + (r.dead and 1 or 0)
	return (sum + revision * factor + id + author) % 2147483647
end
function S.Digest(t)
	local spec, n, sum = types[t], 0, 0
	each(spec, t, function(r) n = n + 1; sum = mix(spec, sum, r) end)
	return n, sum
end
-- A type only some may relay (builds: officers): whoever holds records they may not hand on cannot fix every gap, so
-- they do not claim the answer (their claim would make the others step back for nothing); they still hand over their
-- own records (own() below).
local function mayAnswer(t)
	local spec = types[t]
	if not spec.relayFrom then return true end
	for _, r in pairs(store(t)) do if kept(spec, r) and not spec.relayFrom(r.o, me()) then return false end end
	return true
end
function S.Types(class)
	local out = {}
	for t, spec in pairs(types) do if not class or spec.class == class then out[#out + 1] = t end end
	table.sort(out)
	return out
end
function S.Spec(t) return types[t] end

------------------------------------------------------------------ catch-up
-- At login I say hello with a digest of every board type. Whoever holds something different waits 1-6 s; the first
-- to finish claims the answer on GUILD (hc) and whispers me that type's records and tombstones, newest first; the
-- Other eligible peers can advertise a digest. After the first batch, the newcomer may request one more copy.
S.stats = { answered = 0 }
C.SCHEMA.hc = { to = C.V.text(48), t = C.V.word(12) }; C.REQUIRED.hc = { "to", "t" }
C.SCHEMA.hw = { t = C.V.word(12) }; C.REQUIRED.hw = { "t" }
C.SCHEMA.hd = { t = C.V.word(12), n = C.V.int(1, 100000), s = C.V.int(0, 2147483646) }
C.REQUIRED.hd = { "t", "n", "s" }
local recovery

-- Each partial hello covers only its listed types. Send all pages in the
-- same recovery round so a stale record can be repaired on the first hello.
local function digestPages()
 local parts, nonempty, start = {}, {}, {}
 for _, t in ipairs(S.Types("board")) do
  local n, sum = S.Digest(t)
  start[t] = string.format("%d:%d", n, sum)   -- whole numbers: a float sum reads "123.0" on Lua 5.3
  local digest = t .. ":" .. start[t]
  parts[#parts + 1] = digest
  if n > 0 then nonempty[#nonempty + 1] = digest end
 end
 -- In a complete hello, an omitted type already means no local records.
 local full = table.concat(nonempty, ",")
 if #full <= 200 then return { full } end
 local pages, page = {}, "~"
 for _, part in ipairs(parts) do
  if #page + 1 + #part > 200 then
   pages[#pages + 1] = page
   page = "~"
  end
  page = page .. "," .. part
 end
 pages[#pages + 1] = page
 return pages
end
local nextRecovery = {}
function S.Hello()
	nextRecovery[ns.GuildKey()] = GetTime() + 600 + math.random(0, 120)
	local sent = false
	local pages = digestPages()
 for _, page in ipairs(pages) do
  if C.Send("hi", { s = page }, "urgent") then sent = true end
 end
	if sent then recovery = { guild = ns.GuildKey(), at = GetTime(), types = {} } end
	return sent
end

-- Recover after login as well: a player with a useful copy may connect later.
-- Limit announcements and skip them when no addon peer is visible.
ns.On("LM_HB_SENT", function()
	local guild = ns.GuildKey()
	if guild == "?" or (IsInInstance and IsInInstance()) then return end
	local at = GetTime()
	if at < (nextRecovery[guild] or 0) then return end
	nextRecovery[guild] = at + 600 + math.random(0, 120)
	for peer in pairs(R.mates) do
		if peer ~= me() and R.IsGuildmate(peer) then
			S.Hello()
			break
		end
	end
end)

local claimed = {}   -- [requester .. ":" .. type] = when someone claimed answering it
-- A catch-up goes in slices. Queued whole, one answer could be thousands of whispers (the loot ledger hands over up
-- to 5000) into a queue of C.MAX_QUEUE: the overflow was dropped, other things with it, the newcomer never caught up
-- and the next hello did it all again. Now a catch-up keeps at most S.SLICE messages waiting in my queue and adds
-- more as it drains (checked every second), newest first, so what does not get through is the oldest; it stops when
-- the peer goes away (offline, not a guildmate, another guild) or when nothing at all could go for 10 minutes (my
-- queue held: inside an instance, under a lockdown).
-- Which catch-up goes next: those of an urgent type (runs, joins, line-ups) first, one after the other in the order
-- they were asked (a line-up is only accepted once its run is known); the others take turns, one record each, as the
-- queue drains. They used to go one after the other too, and a catch-up waiting its turn counted that time as "no
-- progress": behind a long one (900 ledger entries take a quarter of an hour at the server's pace) every later type
-- (war, bounties, notes, recipes…), and every later guildmate's, waited 10 minutes and was then dropped unsent.
S.SLICE = 20
S.RECLAIM = 60   -- a catch-up that handed over a record less than this ago is still going (see the "hi" handler)
local jobs = {}   -- { t, to, ids (newest first), guild, at = when it last handed a record to my queue, turn, own, key }
local moved = 0   -- when any catch-up last handed a record to my queue
local turns = 0
local stepping = false
-- Holding records I may not relay (builds of others, as a member; others' bounty claims, as a hunter), I cannot answer
-- for the whole type, so I do not claim it (a claim makes those who can step back). But only I may hand over what is
-- mine: an officer who logs in after my claims were made, or who missed my build, gets them from nobody else. So I
-- whisper my own records, without a claim (own() below).
-- With nobody online who may answer for the whole type (no officer), the summaries of two halves of the guild that
-- heard different claims never match, and every hello made each hunter of the other half whisper all its own claims
-- again (hunters x claims x hellos, for nothing). So I remember, per guildmate and type, which of my own records I
-- handed over (a summary of them) and hand them over again only when they changed, when the hand-over did not get
-- through (a whisper dropped, the catch-up stopped before the end), or when I have not heard that guildmate ask for
-- 20 minutes (S.OWN_FORGET: a new session; while online a guildmate says hello every 10-12 minutes).
S.OWN_FORGET = 1200
local ownSent = {}   -- [requester .. ":" .. type] = { sig = summary of my own records handed over, seen = when last asked }
local function jobFor(to, t)
	for _, job in ipairs(jobs) do if job.to == to and job.t == t then return job end end
end
-- can(job): whether that catch-up can hand my queue a record now (see step()).
local function nextJob(can)
	local best
	for _, job in ipairs(jobs) do
		if job.ids[1] and (not can or can(job)) then
			if types[job.t].lane == "urgent" then return job end
			if not best or job.turn < best.turn then best = job end
		end
	end
	return best
end
-- Stale: no progress for 10 minutes while no other catch-up made any either (a catch-up waiting its turn is not stuck).
local function over(job)
	return job.guild ~= ns.GuildKey() or not R.IsGuildmate(job.to) or not C.TargetAvailable(job.to)
		or GetTime() - math.max(job.at, moved) > 600
end
local function step()
	for i = #jobs, 1, -1 do
		local job = jobs[i]
		if not job.ids[1] or over(job) then
			table.remove(jobs, i)
			if job.ids[1] and job.key then ownSent[job.key] = nil end   -- my own records did not all go: again next time
		end
	end
	local limit = math.min(S.SLICE, C.MAX_QUEUE - S.BUSY)
	-- A catch-up inside an instance (raid) counts only what can go there, the others everything waiting (the guild
	-- copies held for the exit never move): the next one is chosen among those with room, so a guild catch-up whose
	-- whispers wait for the exit never holds back an inside one.
	local function can(job) return (job.raid and C.Backlog(true) or C.Backlog()) < limit end
	while true do
		local job = nextJob(can)
		if not job then break end
		turns = turns + 1
		job.turn = turns
		local r = store(job.t)[table.remove(job.ids, 1)]   -- as it is now: it may have changed since
		if r and relayable(types[job.t], r) and r.o ~= job.to and send(r, job.to, job.onDrop, job.raid) then
			job.at = GetTime(); moved = job.at
		end
	end
	for i = #jobs, 1, -1 do if not jobs[i].ids[1] then table.remove(jobs, i) end end
	if jobs[1] and not stepping then
		stepping = true
		C_Timer.After(1, function() stepping = false; step() end)
	end
end
-- key: my own records (own()), remembered in ownSent. raid: whispers that may go inside an instance (S.GroupCatchup).
local function startJob(t, to, list, key, raid)
	if #list == 0 then return false end
	local ids = {}
	for i, r in ipairs(list) do ids[i] = r.id end
	local job = { t = t, to = to, ids = ids, guild = ns.GuildKey(), at = GetTime(), turn = 0, own = key ~= nil, key = key, raid = raid }
	if key then
		local mark = ownSent[key]
		job.onDrop = function() if ownSent[key] == mark then ownSent[key] = nil end end   -- did not get through: again next time
	end
	jobs[#jobs + 1] = job
	step()
	return true
end
local function busyWith(to, t) return C.HasPendingSync(to, t) or jobFor(to, t) ~= nil end
local function batch(t, to)
	if not C.TargetAvailable(to) or busyWith(to, t) then return end
	local spec = types[t]
	local list = {}
	if spec.digest == "relayed" then   -- exactly the summary's window (what I may relay of it), so the summaries then match
		for _, r in ipairs(window(spec, t, true)) do if relayable(spec, r) and r.o ~= to then list[#list + 1] = r end end
	else
		for _, r in pairs(store(t)) do
			if relayable(spec, r) and r.o ~= to then list[#list + 1] = r end   -- not what the asker made: they have it
		end
		table.sort(list, newestFirst)
		for i = #list, (spec.relayMax or S.BATCH) + 1, -1 do list[i] = nil end   -- the newest relayMax
		-- the live ones first (as the window does): a run still to come must not wait behind the ~200 cancelled since
		table.sort(list, liveFirst)
	end
	return startJob(t, to, list)
end
-- Inside an instance a guildmate in my group who reloaded or came in asks the group for the loot records it lacks
-- (LootRaid.lua: the leader answers). I whisper them my copies of the group types' records that keep(r) picks,
-- newest first, in slices as any catch-up, by whispers that go inside. How many records are on their way.
function S.GroupCatchup(to, keep)
	local n = 0
	for _, t in ipairs(S.Types("board")) do
		local spec = types[t]
		if spec.group and not busyWith(to, t) then
			local list = {}
			for _, r in pairs(store(t)) do if relayable(spec, r) and r.o ~= to and keep(r) then list[#list + 1] = r end end
			table.sort(list, liveFirst)
			for i = #list, (spec.relayMax or S.BATCH) + 1, -1 do list[i] = nil end
			if startJob(t, to, list, nil, true) then n = n + #list end
		end
	end
	return n
end
-- How many guildmates an inside catch-up of mine is still handing records to.
function S.RaidCatchups()
	local seen, n = {}, 0
	for _, job in ipairs(jobs) do if job.raid and job.ids[1] and not seen[job.to] then seen[job.to] = true; n = n + 1 end end
	return n
end
function S.RaidCatchupFor(to) for _, job in ipairs(jobs) do if job.raid and job.ids[1] and job.to == to then return true end end; return false end
-- Two of us may claim in the same instant: the claimer waits 1.5 s and, if someone else claimed meanwhile, only the
-- one whose name sorts first sends.
local rivals = {}   -- [key] = the lowest other name that claimed it while mine was pending
local offers = {}
local function offer(t, to, key)
	local n, sum = S.Digest(t)
	local previous = offers[key]
	if previous and previous.n == n and previous.sum == sum and GetTime() - previous.at < 30 then return end
	if n > 0 and C.Whisper("hd", { t = t, n = n, s = sum }, to, "normal") then
		offers[key] = { at = GetTime(), n = n, sum = sum }
	end
end
local function own(t, to)
	local key = to .. ":" .. t
	if not C.TargetAvailable(to) or busyWith(to, t) then return end
	local spec, list = types[t], {}
	for _, r in pairs(store(t)) do if r.o == me() and kept(spec, r) then list[#list + 1] = r end end
	table.sort(list, newestFirst)
	for i = #list, (spec.relayMax or S.BATCH) + 1, -1 do list[i] = nil end
	local sum = 0
	for _, r in ipairs(list) do sum = mix(spec, sum, r) end
	local sig = #list .. ":" .. sum
	local last = ownSent[key]
	if last and last.sig == sig and GetTime() - last.seen < S.OWN_FORGET then last.seen = GetTime(); return end
	ownSent[key] = { sig = sig, seen = GetTime() }   -- before the job: a drop inside its first step forgets it again
	if not startJob(t, to, list, key) then ownSent[key] = nil end
end
local function answer(t, to)
	if types[t].canAnswer and not types[t].canAnswer(to) then return end
	if IsInInstance and IsInInstance() then return end   -- my claim could not go out there: others answer
	if not mayAnswer(t) then own(t, to); return end
	-- Still catching up on this type myself (a catch-up of it is still bringing me records I lacked): my copy is not
	-- whole yet and differs from everyone's, so I would hand my partial copy to each guildmate who says hello
	-- meanwhile (a late officer handed her half ledger to all four who said hello). Others answer.
	if catchingUp(t) then return end
	-- Backed up, my answer would wait at the back of the queue and be dropped from it, while my claim made the others
	-- step back: a guildmate logging in never got a group made while its creator's queue was full. Others answer.
	if C.Backlog() >= S.BUSY then return end
	local key = to .. ":" .. t
	if claimed[key] and GetTime() - claimed[key] < 30 then offer(t, to, key); return end
	claimed[key] = GetTime()
	rivals[key] = nil
	C.Send("hc", { to = to, t = t }, "urgent")
	local guild = ns.GuildKey()
	C_Timer.After(1.5, function()
		local rival = rivals[key]
		rivals[key] = nil
		if guild ~= ns.GuildKey() or not R.IsGuildmate(to) or
			(types[t].canAnswer and not types[t].canAnswer(to)) then return end
		if rival and rival < me() then offer(t, to, key); return end
		S.stats.answered = S.stats.answered + 1
		batch(t, to)
	end)
end
C.OnMessage("hi", function(f, name)
	local theirs = {}
 local partial = f.s:sub(1, 1) == "~"
	for part in f.s:gmatch("[^,]+") do
		local t, n, sum = part:match("^([%w_]+):(%d+):(%d+)$")
		if t then theirs[t] = n .. ":" .. sum end
	end
	local differ = {}
	for _, t in ipairs(S.Types("board")) do
		local n, sum = S.Digest(t)
		if n > 0 and (not partial or theirs[t]) and theirs[t] ~= string.format("%d:%d", n, sum) then differ[#differ + 1] = t end
	end

	if #differ == 0 then return end
	-- A catch-up I am still handing them (it goes in slices, minutes for a long one): I claim it again at once, so
	-- the others step back instead of starting the same catch-up a second time; mine goes on. Only while it really
	-- goes on: my own records (own(), handed over without a claim) are never claimed for, as that made the guildmates
	-- who can answer for the whole type step back and nobody handed over the rest; and a catch-up that has not handed
	-- over a record for S.RECLAIM seconds while no other catch-up did either (my queue is stuck; one waiting its turn
	-- behind the others is still going) is dropped and left to the others.
	local later = {}
	for _, t in ipairs(differ) do
		local job = jobFor(name, t)
		if not job then
			later[#later + 1] = t
		elseif job.own then   -- my own records on their way: nothing to claim, nothing to start (own() would find it busy)
		elseif GetTime() - math.max(job.at, moved) < S.RECLAIM then
			claimed[name .. ":" .. t] = GetTime()
			C.Send("hc", { to = name, t = t }, "urgent")
		else
			for i = #jobs, 1, -1 do if jobs[i] == job then table.remove(jobs, i) end end
		end
	end
	if #later == 0 then return end
	-- one wait for the whole hello, then the types in name order (a run's line-up never before the run)
	local guild = ns.GuildKey()
	C_Timer.After(1 + math.random() * 5, function()
		if guild ~= ns.GuildKey() or not R.IsGuildmate(name) then return end
		for _, t in ipairs(later) do answer(t, name) end
	end)
end)
-- An officer asks every guildmate online to say hello (hq, a kind of its own; older clients ignore it): each compares
-- summaries as at login, and whoever lacks the rules or points gets them by the usual catch-up (Rules page, "Resend
-- rules and points"). Once every S.ASK_GAP from each officer, and a guildmate answers at most once in that time, a few
-- seconds later (not all at once), never inside an instance.
S.ASK_GAP = 300
C.SCHEMA.hq = {}; C.REQUIRED.hq = {}
local askedHellos, heardAsk = -math.huge, -math.huge
function S.AskHellos()
	if not R.IAmOfficer() then return false, 0 end
	local wait = S.ASK_GAP - (GetTime() - askedHellos)
	if wait > 0 then return false, wait end
	if not C.Send("hq", {}, "normal") then return false, 0 end
	askedHellos = GetTime()
	S.Hello()   -- mine too: whatever I lack comes to me as well
	return true
end
C.OnMessage("hq", function(_, name, _, channel)
	if channel == "WHISPER" or not R.IsOfficer(name) or (IsInInstance and IsInInstance()) then return end
	if GetTime() - heardAsk < S.ASK_GAP then return end
	heardAsk = GetTime()
	local guild = ns.GuildKey()
	C_Timer.After(1 + math.random() * 9, function() if guild == ns.GuildKey() then S.Hello() end end)
end)
local asked = {}
local claimedForMe = {}   -- [type] = { at, name }: the last claim to hand me a catch-up of it (the lowest name of a burst)
C.OnMessage("hc", function(f, name)
	local key = f.to .. ":" .. f.t
	if claimed[key] and GetTime() - claimed[key] < 2 then   -- I claimed it too, just now: the lower name sends
		if not rivals[key] or name < rivals[key] then rivals[key] = name end
	end
	claimed[key] = GetTime()
	-- Two of us handing the same catch-up: claims race when the server lets few messages through (mine and theirs
	-- each waited longer than the 1.5 s above in our queues), and both catch-ups went on, now that a catch-up no longer
	-- waits behind the others (each ledger entry went to the newcomer from every claimer). The lower name keeps it, as
	-- above; mine stops (what I already queued still goes).
	local job = jobFor(f.to, f.t)
	if job and not job.own and name < me() then
		for i = #jobs, 1, -1 do if jobs[i] == job then table.remove(jobs, i) end end
	end
	local spec = types[f.t]
	if f.to ~= me() or not spec or spec.class ~= "board" or not R.IsGuildmate(name) then return end
	-- Several may claim it at once (see above): the lowest name keeps it, so that is the one asked again below.
	local c = claimedForMe[f.t]
	if not c or GetTime() - c.at >= 30 or name < c.name then claimedForMe[f.t] = { at = GetTime(), name = name } end
	local guild = ns.GuildKey()
	local retryKey = guild .. ":" .. f.t
	if asked[retryKey] and GetTime() - asked[retryKey] < 30 then return end
	asked[retryKey] = GetTime()
	-- A same-size update changes the digest too. Retry only if no progress was made (nothing of it arrived either: a
	-- catch-up of records I already hold does not move my summary).
	local t0 = GetTime()
	local n0, sum0 = S.Digest(f.t)
	C_Timer.After(12, function()
		local claimer = claimedForMe[f.t] and claimedForMe[f.t].name or name
		if guild ~= ns.GuildKey() or not R.IsGuildmate(claimer) then return end
		if arrived[f.t] and arrived[f.t].at >= t0 then return end
		local n, sum = S.Digest(f.t)
		if n == n0 and sum == sum0 then C.Whisper("hw", { t = f.t }, claimer, "urgent") end
	end)
end)
C.OnMessage("hd", function(f, name, _, channel)
	local spec = types[f.t]
	local round = recovery
	if channel ~= "WHISPER" or not spec or spec.class ~= "board" or not R.IsGuildmate(name)
		or not round or round.guild ~= ns.GuildKey() or GetTime() - round.at > 15 then return end
	local state = round.types[f.t]
	if not state then
		state = { offers = {} }
		round.types[f.t] = state
		C_Timer.After(12, function()
			if round ~= recovery or round.guild ~= ns.GuildKey() then return end
			local n, sum = S.Digest(f.t)
			-- A guildmate claimed this type for me and its catch-up is still to come or still arriving (arriving()
			-- above): a long one goes in slices, from a queue the server may drain slowly, and asking a second
			-- guildmate would only start the same catch-up again (if the claimer never sends, the "hc" handler asks it
			-- again; what it lacks, the next hello repairs). Once it has arrived and stopped, I ask the best offer.
			-- Skipping whenever my summary had moved since my hello meant that any partial answer (one tombstone from
			-- a guildmate not caught up herself) kept me from asking the best offer, and a run or a note I lacked
			-- waited 10-12 minutes for the next hello.
			local claim, a = claimedForMe[f.t], arrived[f.t]
			if claim and GetTime() - claim.at < 60 and (not a or a.at < claim.at or arriving(f.t)) then return end
			local best, count
			for peer, advertised in pairs(state.offers) do
				if (advertised.n ~= n or advertised.s ~= sum) and
					(not best or advertised.n > count or (advertised.n == count and peer < best)) then
					best, count = peer, advertised.n
				end
			end
			if best then C.Whisper("hw", { t = f.t }, best, "normal") end
		end)
	end
	state.offers[name] = { n = f.n, s = f.s }
end)
local answeredRetry = {}
C.OnMessage("hw", function(f, name, _, channel)
	local spec = types[f.t]
	local key = name .. ":" .. f.t
	if channel ~= "WHISPER" or not spec or spec.class ~= "board" or not R.IsGuildmate(name)
		or (spec.canAnswer and not spec.canAnswer(name)) or not mayAnswer(f.t) or C.Backlog() >= S.BUSY
		or (IsInInstance and IsInInstance())   -- as every other path: no catch-up started inside an instance
		or catchingUp(f.t)   -- still catching up on it myself (see answer())
		or (answeredRetry[key] and GetTime() - answeredRetry[key] < 10) then return end

	if batch(f.t, name) then answeredRetry[key] = GetTime() end
end)

-- Expired records and tombstones go once a minute (never while a list is being read).
ns.Every("sync-prune", 60, function()
	for t, spec in pairs(types) do
		local s = store(t)
		for id, r in pairs(s) do
			if r.e < now() then s[id] = nil; if not r.dead then fire(spec, r, r, "expired") end end
		end
	end
end)
-- The queue dropped a record of mine (held too long, over its cap: its onDrop above) or stopped: it is not queued
-- any more; still pending, it goes with the next heartbeat. Only that one: forgetting every queued record on any
-- drop queued them all again with the next heartbeat while the first copies still waited, and a full queue kept
-- filling itself with copies.
ns.On("LM_COMM_STOPPED", function() for r in pairs(inQueue) do inQueue[r] = nil end end)
-- What did not go out (not ready, or lost with a /reload while held) goes with the next heartbeat.
ns.On("LM_HB_SENT", function()
	for t in pairs(types) do
		for _, r in pairs(store(t)) do
			if r.pending and r.o == me() and not inQueue[r] then send(r) end
		end
	end
end)

------------------------------------------------------------------ personal state
-- My whole-state messages (my partner flag, my wishes, my build…): sent on change, kept pending while they cannot
-- go (not ready, refused inside an instance, dropped from the queue) and sent with the next heartbeat, and resent
-- to newcomers once per burst of hellos. One helper for what each module used to copy.
-- build() returns the fields (or a list of field tables, or nil for "nothing to send"); opts.enabled() gates it;
-- opts.save names a flag in the character's saved data that keeps a pending state across a /reload; opts.worth()
-- says whether there is anything to tell newcomers and announces (an empty list is not resent).
function S.Personal(kind, build, opts)
	opts = opts or {}
	local P = {}
	local function setPending(v)
		P.pending = v
		if opts.save and ns.char then ns.char[opts.save] = v or nil end
	end
	local function isPending() return P.pending or (opts.save and ns.char and ns.char[opts.save]) or false end
	local function enabled() return not opts.enabled or opts.enabled() end
	local lastSent = -math.huge   -- when it last went out (big states skip hellos for a while)
	local function go(prio)
		if not enabled() then setPending(false); return false end
		local fields = build()
		if not fields then setPending(false); return true end
		local list = fields[1] and fields or { fields }
		local ok = C.IsReady()
		for _, f in ipairs(list) do ok = ok and C.SendBig(kind, f, prio) end
		setPending(not ok)
		if ok then lastSent = GetTime() end
		return ok
	end
	local function worth() return not opts.worth or opts.worth() end
	P.Mark = go
	P.IsPending = isPending
	ns.On("LM_HB_SENT", function() if isPending() then go() end end)
	ns.On("LM_COMM_DROPPED", function(k, target) if k == kind and not target then setPending(true) end end)   -- a whisper: not my whole state to GUILD
	ns.On("LM_ANNOUNCED", function() if (isPending() or worth()) and GetTime() - lastSent >= 1 then go() end end)   -- not twice in the same breath
	ns.On("LM_HELLO_ANSWERED", function()   -- the roster already jitters and coalesces hellos
		if not worth() then return end
		if opts.helloGap and GetTime() - lastSent < opts.helloGap then return end   -- big states: not for every login
		go()
	end)
	return P
end
