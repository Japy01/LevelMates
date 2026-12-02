-- War.lua: the war list (spec 2026-12-01-levelmates-war-list-design, phase 1). Three lists: my own (this account
-- only, never sent), the guild's killers (wk: one record per enemy and per victim; each victim writes their own, the
-- victim or an officer removes it) and the guilds at war (wg: only the guild master and officers). Lookups by name,
-- and what the game says of another player: "Name Surname" (as ns.Me does for me), their guild and class. Every game
-- value goes through ns.Plain: a secret or a failure is "I don't know", never a match.
local _, ns = ...
local War = {}
ns.War = War
local L, C, R, S = ns.L, ns.Comm, ns.Roster, ns.Sync
War.NAME, War.NOTE, War.ZONE = 48, 100, 40

local function me() return ns.Me() end

-- Text for a record: plain, one line, no codes, at most max bytes; nil when nothing is left.
function War.Clean(text, max)
	text = ns.Plain(text)
	if type(text) ~= "string" then return nil end
	text = strtrim(ns.CutUtf8(strtrim((text:gsub("[%c|]", " "))), max))
	if text == "" then return nil end
	return text
end
-- A player's name: cleaned, and "Name-MyRealm" without my realm (the game adds it in some places).
function War.CleanName(name)
	name = War.Clean(name, War.NAME)
	if name and name:find("-", 1, true) then
		local ok, short = pcall(ns.ShortName, name)
		short = ok and War.Clean(short, War.NAME) or nil
		if short then name = short end
	end
	return name
end
-- A class file ("ROGUE") fit for a record, or nil.
function War.ClassWord(c)
	c = ns.Plain(c)
	if type(c) == "string" and #c <= 16 and c:match("^[%u_]+$") then return c end
	return nil
end
function War.UnitIsPlayer(unit)
	local ok, yes = pcall(UnitIsPlayer, unit)
	return ok and ns.Plain(yes) and true or false
end
-- Another player's name as the guild would write it: "Name Surname" on Forever (the surname comes where the realm
-- would). nil when hidden or unknown.
function War.UnitName(unit)
	local ok, name, second = pcall(UnitName, unit)
	if not ok then return nil end
	name, second = ns.Plain(name), ns.Plain(second)
	if type(name) ~= "string" or name == "" or name == UNKNOWNOBJECT or name == UNKNOWN then return nil end
	if type(second) ~= "string" then second = nil end
	return War.CleanName(ns.JoinName(name, second))
end
-- Another player's guild (the addon never asked it of anyone but "player" before this list: so protected), or nil.
function War.UnitGuild(unit)
	local ok, guild = pcall(GetGuildInfo, unit)
	if not ok then return nil end
	return War.Clean(guild, War.NAME)
end
function War.UnitClass(unit)
	local ok, _, file = pcall(UnitClass, unit)
	return ok and War.ClassWord(file) or nil
end
-- Where I am, for a record or a sighting: the zone's name, else the map's, else "?".
function War.Zone()
	local ok, zone = pcall(GetRealZoneText)
	zone = ok and War.Clean(zone, War.ZONE) or nil
	if zone then return zone end
	local okMap, map = pcall(C_Map.GetBestMapForUnit, "player")
	map = okMap and ns.Plain(map) or nil
	local okInfo, info = false, nil
	if map and C_Map.GetMapInfo then okInfo, info = pcall(C_Map.GetMapInfo, map) end
	info = okInfo and ns.Plain(info) or nil
	local okName, name = pcall(function() return type(info) == "table" and info.name or nil end)
	return War.Clean(okName and name or nil, War.ZONE) or "?"
end

------------------------------------------------------------------ the lists
War.KILLER_LIFE, War.GUILD_LIFE = 90 * 86400, 180 * 86400   -- from the record's last change
War.MAX_KILLERS, War.MAX_GUILDS = 300, 50
local function officer(name) return R.IsOfficer(name) or (name == me() and R.IAmOfficer()) end
War.Officer = officer
function War.CanDeclare() return officer(me()) end
-- A killer record's id: the enemy's key, a dot, the victim's key (17 characters).
function War.KillerId(enemy, victim) return ns.NameKey(enemy) .. "." .. ns.NameKey(victim) end
local function idEnemy(id) return type(id) == "string" and id:match("^(%x+)%.%x+$") or nil end
local function idVictim(id) return type(id) == "string" and id:match("^%x+%.(%x+)$") or nil end
local function mineId(id) return idVictim(id) == ns.NameKey(me()) end

War.dirty = true
local function changed() War.dirty = true; ns.Fire("LM_WAR_CHANGED") end
S.Define("wk", { class = "board", life = War.KILLER_LIFE, max = War.MAX_KILLERS, relayMax = War.MAX_KILLERS, writerOwns = true, removerOwns = true, digest = "relayed",   -- officers relay: see S.Digest
	fields = { n = C.V.text(War.NAME), c = C.V.word(16), g = C.V.text(War.NAME), k = C.V.int(1, 999), w = C.V.text(War.NAME), z = C.V.text(War.ZONE), nt = C.V.text(War.NOTE) },
	required = { "n", "k", "w", "z" },
	-- only the victim the id names writes it, and the id names the enemy it carries; the victim or an officer removes it
	idOwner = function(id, owner) return idVictim(id) == ns.NameKey(owner) or officer(owner) end,
	accept = function(f, owner) return f.id == War.KillerId(f.n, owner) end,
	may = function(rec, who) return idVictim(rec.id) == ns.NameKey(who) or officer(who) end,
	-- relayed (a catch-up) or removed in someone else's name: only by an officer
	relayFrom = function(owner, sender) return owner == sender or officer(sender) end,
	onChange = changed })
S.Define("wg", { class = "board", life = War.GUILD_LIFE, max = War.MAX_GUILDS, relayMax = War.MAX_GUILDS, writerOwns = true, removerOwns = true, digest = "relayed",
	fields = { n = C.V.text(War.NAME), nt = C.V.text(War.NOTE) }, required = { "n" },
	idOwner = function(_, owner) return officer(owner) end,
	accept = function(f, owner) return officer(owner) and f.id == ns.NameKey(f.n) end,
	may = function(_, who) return officer(who) end,
	relayFrom = function(owner, sender) return owner == sender or officer(sender) end,
	canAnswer = function() return officer(ns.Me()) end,
	onChange = changed })
ns.On("LM_WORLD", function() War.dirty = true end)   -- maybe another guild: another store

local function personal() ns.db.warPersonal = ns.db.warPersonal or {}; return ns.db.warPersonal end

-- The lists as the views and lookups want them, rebuilt after a change. "Name" and "Name Surname" are one player when
-- one of the two has no surname (a death recap may give only the name).
local function firstWord(name) return name:match("^(%S+)") or name end
-- One player? The same name (any case), or the same first word when one of the two has no surname: the rule of the
-- lookups below.
function War.SameName(a, b)
	a, b = War.CleanName(a), War.CleanName(b)
	if not (a and b) then return false end
	a, b = a:lower(), b:lower()
	if a == b then return true end
	return firstWord(a) == firstWord(b) and (not a:find(" ", 1, true) or not b:find(" ", 1, true))
end
local function addTo(byName, byFirst, e)
	local low = e.n:lower()
	byName[low] = byName[low] or e
	local f = firstWord(low)
	byFirst[f] = byFirst[f] or {}
	table.insert(byFirst[f], e)
end
local function build()
	local x = { killers = {}, guilds = {}, personal = {}, kByName = {}, kByFirst = {}, gByName = {}, pByName = {}, pByFirst = {} }
	local byKey = {}
	for _, r in ipairs(S.List("wk")) do   -- oldest change first: the newest record's name, class, guild, zone and note win
		local key = idEnemy(r.id)
		if key then
			local e = byKey[key]
			if not e then e = { key = key, k = 0, by = {}, recs = {} }; byKey[key] = e; x.killers[#x.killers + 1] = e end
			local d = r.d
			local k = math.max(1, math.floor(tonumber(d.k) or 1))
			e.n, e.v = d.n, r.v
			e.c, e.g, e.z, e.nt = d.c or e.c, d.g or e.g, d.z or e.z, d.nt or e.nt
			e.k = e.k + k
			e.by[#e.by + 1] = { name = r.o, k = k }
			e.recs[#e.recs + 1] = r
			if mineId(r.id) then e.mine = r end
		end
	end
	table.sort(x.killers, function(a, b) if a.k ~= b.k then return a.k > b.k end; return a.n < b.n end)
	for _, e in ipairs(x.killers) do
		table.sort(e.by, function(a, b) if a.k ~= b.k then return a.k > b.k end; return a.name < b.name end)
		addTo(x.kByName, x.kByFirst, e)
	end
	for _, r in ipairs(S.List("wg")) do
		local g = { key = r.id, n = r.d.n, nt = r.d.nt, by = r.o, v = r.v }
		x.guilds[#x.guilds + 1] = g
		x.gByName[g.n:lower()] = g
	end
	table.sort(x.guilds, function(a, b) return a.n < b.n end)
	for key, p in pairs(personal()) do
		if type(p) == "table" and type(p.n) == "string" then
			local e = { key = key, n = p.n, c = p.c, g = p.g, nt = p.nt, k = math.max(1, math.floor(tonumber(p.k) or 1)), at = p.at, personal = true }
			x.personal[#x.personal + 1] = e
			addTo(x.pByName, x.pByFirst, e)
		end
	end
	table.sort(x.personal, function(a, b) if a.k ~= b.k then return a.k > b.k end; return a.n < b.n end)
	return x
end
local index
local function idx()   -- built for one guild's store: another guild key (or "?" at first login, then the real one) rebuilds
	local guild = ns.GuildKey()
	if War.dirty or not index or index.guild ~= guild then index = build(); index.guild = guild; War.dirty = false end
	return index
end
-- A list's entries a name may mean: the exact name (any case), else those with its first word ("Juan" for "Juan Perez",
-- "Juan Perez" for "Juan"), never another surname.
local function candidates(byName, byFirst, name)
	local low = name:lower()
	if byName[low] then return { byName[low] }, true end
	local spaced, out = low:find(" ", 1, true) ~= nil, {}
	for _, e in ipairs(byFirst[firstWord(low)] or {}) do
		if not spaced or not e.n:find(" ", 1, true) then out[#out + 1] = e end
	end
	return out, false
end
-- The one entry a name means, or nil (none, or a first name shared by several: "I don't know").
local function lookup(byName, byFirst, name)
	local list = candidates(byName, byFirst, name)
	if #list == 1 then return list[1] end
	return nil
end

-- What the lists say of a player (and of their guild, when known): nil, or { n = the list's spelling, kind = "wk" (a
-- guild killer) | "wg" (from a guild at war) | "personal" (only on my list), killer, guild, personal, shared = the
-- guild's lists know them (only then a sighting goes out) }. A known killer stays a killer whatever their guild.
function War.Find(name, guild)
	name = War.CleanName(name)
	if not name then return nil end
	local x = idx()
	local killer = lookup(x.kByName, x.kByFirst, name)
	guild = War.Clean(guild, War.NAME)
	local atWar = guild and x.gByName[guild:lower()] or nil
	local mine = lookup(x.pByName, x.pByFirst, name)
	if not (killer or atWar or mine) then return nil end
	return { n = (killer and killer.n) or (mine and mine.n) or name, kind = killer and "wk" or atWar and "wg" or "personal",
		killer = killer, guild = atWar, personal = mine, shared = (killer or atWar) ~= nil }
end
-- The list spellings a typed name may mean, on the guild's killers and my own list: the exact name (any case) when
-- listed, else every entry with its first word. One name: that player; several: ask which.
function War.Matches(name)
	name = War.CleanName(name)
	if not name then return {} end
	local x = idx()
	local k, kExact = candidates(x.kByName, x.kByFirst, name)
	local p, pExact = candidates(x.pByName, x.pByFirst, name)
	if kExact or pExact then return { (kExact and k[1] or p[1]).n } end
	local out, have = {}, {}
	for _, list in ipairs({ k, p }) do
		for _, e in ipairs(list) do
			local low = e.n:lower()
			if not have[low] then have[low] = true; out[#out + 1] = e.n end
		end
	end
	table.sort(out)
	return out
end
-- The guild's killers, most deaths first: { key, n, c, g, z, nt, k (all victims), v, by = { { name, k } }, recs, mine }.
function War.Killers() return idx().killers end
-- The guilds at war, by name: { key, n, nt, by (who declared), v }.
function War.Guilds() return idx().guilds end
-- My own list, most deaths first: { key, n, c, g, nt, k, at, personal = true }.
function War.Personal() return idx().personal end
-- "Ana, Mario": the victims, most deaths first; with max, that many names and "+N" for the rest.
function War.Victims(e, max)
	local out, by = {}, e and e.by or {}
	for i, b in ipairs(by) do
		if max and i > max then return table.concat(out, ", ") .. " +" .. (#by - max) end
		out[#out + 1] = b.name
	end
	return table.concat(out, ", ")
end
function War.MayRemove(e) return e ~= nil and (e.mine ~= nil or officer(me())) end

-- A name fit for the lists, or nil (and why, in chat): not me, not a guildmate.
local function enemyName(name)
	name = War.CleanName(name)
	if not name then ns.Say(L.WAR_BAD_NAME); return nil end
	if ns.Same(name, me()) or R.IsGuildmate(name) then ns.Say(L.WAR_IS_MATE, name); return nil end
	return name
end

-- My own record of a killer on the guild's list (from a click, a command or the death question). info = { c = class
-- file, g = guild, nt = note, kill = true: one more death, k = deaths for a new record }. A new record counts one at least.
function War.AddKiller(name, info)
	info = info or {}
	name = enemyName(name)
	if not name then return false end
	local found = War.Find(name)
	if found and found.killer then name = found.killer.n end   -- one spelling per enemy, so the guild's ids meet
	local id = War.KillerId(name, me())
	local old = S.Get("wk", id)
	local od = old and old.d or {}
	local k = tonumber(od.k)
	if not k then k = tonumber(info.k) or 1 elseif info.kill then k = k + 1 end
	return S.Put("wk", id, { n = name, k = math.min(999, math.max(1, math.floor(k))), w = me(),
		z = (info.kill or not old) and War.Zone() or od.z or War.Zone(),
		c = War.ClassWord(info.c) or od.c, g = War.Clean(info.g, War.NAME) or od.g, nt = War.Clean(info.nt, War.NOTE) or od.nt }) and true or false
end
-- My record of that killer; an officer removes every victim's. How many records went.
function War.RemoveKiller(name)
	local found = War.Find(name)
	local e = found and found.killer
	if not e then return 0 end
	local boss, n = officer(me()), 0
	for _, r in ipairs(e.recs) do
		if (boss or mineId(r.id)) and S.Remove("wk", r.id) then n = n + 1 end
	end
	return n
end

-- My own list: this account only, never sent. info as for AddKiller.
function War.AddPersonal(name, info)
	info = info or {}
	name = enemyName(name)
	if not name then return false end
	local found = War.Find(name)
	if found and found.personal then name = found.personal.n end
	local key = ns.NameKey(name)
	local p = personal()[key]
	if p then
		if info.kill then p.k = math.min(999, math.floor(tonumber(p.k) or 1) + 1) end
	else
		p = { n = name, k = math.min(999, math.max(1, math.floor(tonumber(info.k) or 1))), at = time() }
		personal()[key] = p
	end
	p.c = War.ClassWord(info.c) or p.c
	p.g = War.Clean(info.g, War.NAME) or p.g
	p.nt = War.Clean(info.nt, War.NOTE) or p.nt
	changed()
	return true
end
function War.RemovePersonal(name)
	local found = War.Find(name)
	local e = found and found.personal
	if not e then return false end
	personal()[e.key] = nil
	changed()
	return true
end

-- A guild at war: only the guild master and officers declare or end it (everyone who receives it checks again).
function War.Declare(name, note)
	if not officer(me()) then ns.Say(L.WAR_NOT_OFFICER); return false end
	name = War.Clean(name, War.NAME)
	if not name then ns.Say(L.WAR_BAD_NAME); return false end
	if name:lower() == ns.GuildKey():lower() then ns.Say(L.WAR_OWN_GUILD); return false end
	local old = idx().gByName[name:lower()]
	if old then name = old.n end
	return S.Put("wg", ns.NameKey(name), { n = name, nt = War.Clean(note, War.NOTE) or (old and old.nt) }) and true or false
end
function War.Retire(name)
	if not officer(me()) then ns.Say(L.WAR_NOT_OFFICER); return false end
	name = War.Clean(name, War.NAME)
	local g = name and idx().gByName[name:lower()]
	if not g then return false end
	return S.Remove("wg", g.key) and true or false
end

-- Where a listed enemy was last seen, by me or a guildmate (this account only; under the list's spelling; pruned once
-- an hour: 90 days, 500 names at most).
War.SEEN_MAX = 500
local function seen() ns.db.warSeen = ns.db.warSeen or {}; return ns.db.warSeen end
local function seenKey(name)
	local found = War.Find(name)
	name = found and found.n or War.CleanName(name)
	return name and ns.NameKey(name) or nil
end
function War.Seen(name, zone)
	local key = seenKey(name)
	if not key then return end
	seen()[key] = { at = time(), z = War.Clean(zone, War.ZONE) }
	ns.Dirty("war")
end
function War.LastSeen(name)
	local key = name and seenKey(name)
	local e = key and seen()[key]
	if type(e) == "table" then return e.at, e.z end
	return nil
end
function War.PruneSeen()
	local s, old, keep = seen(), time() - War.KILLER_LIFE, {}
	for key, e in pairs(s) do
		if type(e) ~= "table" or (tonumber(e.at) or 0) < old then s[key] = nil else keep[#keep + 1] = key end
	end
	if #keep <= War.SEEN_MAX then return end
	table.sort(keep, function(a, b) return s[a].at > s[b].at end)
	for i = War.SEEN_MAX + 1, #keep do s[keep[i]] = nil end
end
ns.Every("warSeen", 3600, War.PruneSeen)
