-- WarDeath.lua: who killed me. The only piece of the addon that reads the death recap (C_DeathRecap): once, half a
-- second after PLAYER_DEAD, never in a battleground or an arena, never during a fight and never for anything else.
-- It is the one written exception to "nothing from combat" (spec 2026-12-01-levelmates-war-list-design; README,
-- Privacy; tests/policy.test.mjs allows the call only in this file). The killer is the player closest to the death
-- within its last 20 seconds; an empty, hidden or repeated recap is no killer. A killer already on the guild's list
-- counts one more death at once while "My deaths on the wall" is on (off: a chat line here, my own list counts it);
-- anyone else is offered to the lists (WarView asks).
local _, ns = ...
local WD = {}
ns.WarDeath = WD
local L, R, War = ns.L, ns.Roster, ns.War
WD.DELAY, WD.WINDOW = 0.5, 20
WD.SKIP = { pvp = true, arena = true }   -- instance kinds whose deaths are the game's own fights
local lastId   -- the recap read last: a later death that left none still finds this one

local function inBattleground()
	local ok, _, kind = pcall(IsInInstance)
	return ok and WD.SKIP[ns.Plain(kind) or ""] == true
end

-- Why no recap was read, in the debug log once per reason (the client may lack the API, or keep no recap).
local told = {}
local function tell(why) if not told[why] then told[why] = true; ns.Log("war list: no death recap (%s)", why) end end
-- The newest recap (the largest id: the client may list them newest first): its id and its events (a list, maybe
-- empty), or nil.
local function latest()
	if not (C_DeathRecap and C_DeathRecap.GetRecapIDs and C_DeathRecap.GetRecapEvents) then tell("no C_DeathRecap"); return nil end
	local ok, ids = pcall(C_DeathRecap.GetRecapIDs)
	local id
	for _, v in ipairs(ok and ns.List(ids) or {}) do
		v = ns.Plain(v)
		if type(v) == "number" and (not id or v > id) then id = v end
	end
	if not id then tell("no recap ids"); return nil end
	local okEvents, events = pcall(C_DeathRecap.GetRecapEvents, id)
	events = okEvents and ns.List(events) or {}
	if #events == 0 then tell("empty recap") end
	return id, events
end

local function playerGuid(guid) guid = ns.Plain(guid); return type(guid) == "string" and guid:find("^Player%-") ~= nil end
-- A recap's killer: { n } of the player whose event is the closest to the death (the newest event of the recap) and at
-- most 20 s before it; nil when there is none. The fields are the ones Blizzard's death recap reads (sourceName,
-- sourceGUID, timestamp): checked in the game (spec, in-game test 1).
function WD.KillerOf(events)
	local death
	for _, e in ipairs(events or {}) do
		local t = type(e) == "table" and ns.Plain(e.timestamp) or nil
		if type(t) == "number" and (not death or t > death) then death = t end
	end
	if not death then return nil end
	local name, at
	for _, e in ipairs(events) do
		if type(e) == "table" then
			local t, who = ns.Plain(e.timestamp), War.CleanName(e.sourceName)
			if type(t) == "number" and who and death - t <= WD.WINDOW and playerGuid(e.sourceGUID) and (not at or t > at) then name, at = who, t end
		end
	end
	return name and { n = name } or nil
end

-- A guildmate (a duel gone wrong)? Their name, or the first name of one when either has no surname.
function WD.IsMate(name)
	if R.IsGuildmate(name) then return true end
	local ok, members = pcall(R.GuildMembers)
	for _, m in ipairs(ok and members or {}) do if War.SameName(m.name, name) then return true end end
	return false
end

-- The last killer read, for /lm guerra apuntar with no name and no target; with within, only if that death was at
-- most that many seconds ago.
function WD.Last(within)
	local l = WD.last
	if not l then return nil end
	if within and not (l.at and GetTime() - l.at <= within) then return nil end
	return l.n
end

function WD.OnDead()
	if not ns.db or inBattleground() then return end
	local ok, id, events = pcall(latest)
	if not ok or not id or id == lastId then return end   -- nothing to read, or an earlier death's recap
	lastId = id
	local okKiller, killer = pcall(WD.KillerOf, events)
	if not okKiller or not killer or War.SameName(killer.n, ns.Me()) or WD.IsMate(killer.n) then return end
	local target = War.UnitName("target")
	if War.SameName(target, killer.n) then   -- my target is the killer: their full name, class and guild
		killer.n, killer.c, killer.g = target, War.UnitClass("target"), War.UnitGuild("target")
	end
	WD.last = { n = killer.n, at = GetTime() }
	local found = War.Find(killer.n)
	if found and found.killer then   -- already on the guild's list: no question
		if ns.db.settings.shareDeaths then   -- one more death for the guild, only while my deaths are shared
			War.AddKiller(found.killer.n, { kill = true, c = killer.c, g = killer.g })
			local now = War.Find(found.killer.n)
			if now and now.killer then ns.Chat(L.WAR_DEATH_AGAIN, now.killer.n, now.killer.k) end
		else   -- here only: a chat line, and my own list counts it when they are on it
			if found.personal then War.AddPersonal(found.personal.n, { kill = true }) end
			ns.Chat(L.WAR_DEATH_AGAIN_MINE, found.killer.n)
		end
		return
	end
	if ns.db.settings.warAsk then ns.Fire("LM_WAR_KILLED_BY", killer) end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_DEAD")
ev:SetScript("OnEvent", function() C_Timer.After(WD.DELAY, WD.OnDead) end)
