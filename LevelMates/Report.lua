-- Report.lua: /lm informe opens a box with what is needed to understand a problem (versions, guild, messages,
-- guildmates seen, points, changed options, LevelMates' last errors), to copy and paste to whoever helps. Nothing is
-- sent anywhere.
local _, ns = ...
local RP = {}
ns.Report = RP
local L = ns.L
RP.KEEP = 5
local errors = {}

-- LevelMates' own errors, caught where they start (ns.Fire runs every listener under xpcall): the game's error
-- handler is left alone, so no addon code runs inside it.
function ns.OnError(msg)
	if issecretvalue and issecretvalue(msg) then return end
	errors[#errors + 1] = (date and date("%H:%M") or "") .. " " .. tostring(msg)
	while #errors > RP.KEEP do table.remove(errors, 1) end
end

-- "kind=n kind=n …": the 8 biggest counts, then the name.
function RP.TopKinds(counts)
	local list = {}
	for k, n in pairs(counts or {}) do list[#list + 1] = { k = k, n = n } end
	if #list == 0 then return "-" end
	table.sort(list, function(a, b) if a.n ~= b.n then return a.n > b.n end; return a.k < b.k end)
	local out = {}
	for i = 1, math.min(8, #list) do out[i] = list[i].k .. "=" .. list[i].n end
	return table.concat(out, " ")
end

function RP.Text()
	local lines = {}
	local function add(fmt, ...) lines[#lines + 1] = string.format(fmt, ...) end
	local build, number = GetBuildInfo()
	add(ns.TITLE .. " %s · WoW %s (%s) · %s", tostring(ns.VERSION), tostring(build), tostring(number), GetLocale())
	add("%s: %s", L.REPORT_GUILD, IsInGuild() and (ns.GuildKey()) or "-")
	local s = ns.Comm.stats
	add("%s: %s · %d/%d/%d (%s) · %d %s", L.REPORT_MESSAGES, ns.Comm.ActiveTransport(), s.sent, s.received, s.bad, L.REPORT_SRB, s.queued, L.REPORT_QUEUED)
	-- how many guildmates and which versions they run (no names: the report may be pasted in public)
	local versions, count = {}, 0
	for _, name in ipairs(ns.Roster.List()) do
		local v = tostring(ns.Roster.mates[name].version or "?")
		versions[v] = (versions[v] or 0) + 1
		count = count + 1
	end
	local parts = {}
	for v, k in pairs(versions) do parts[#parts + 1] = v .. " ×" .. k end
	table.sort(parts)
	add("%s (%d): %s", L.REPORT_MATES, count, #parts > 0 and table.concat(parts, ", ") or "-")
	add("%s: %d %s, %d %s, %d %s, %d %s", L.REPORT_QUEUE, s.queued, L.REPORT_QUEUED, s.held or 0, L.REPORT_HELD, s.dropped or 0, L.REPORT_DROPPED, s.retries or 0, L.REPORT_RETRIES)
	-- what fills the queue, by kind (">kind" = a whisper: catch-up answers and offers), the biggest first
	add("%s: %s", L.REPORT_QUEUE_KINDS, RP.TopKinds(ns.Comm.QueueKinds()))
	add("%s: %s", L.REPORT_DROPPED_KINDS, RP.TopKinds(ns.Comm.droppedKinds))
	add("%s: %s", L.REPORT_SENT_KINDS, RP.TopKinds(ns.Comm.sentKinds))
	local recs = {}
	for _, t in ipairs(ns.Sync.Types()) do recs[#recs + 1] = t .. "=" .. #ns.Sync.List(t) end
	add("%s: %s", L.REPORT_RECORDS, #recs > 0 and table.concat(recs, " ") or "-")
	local old = 0
	for _ in pairs(ns.Roster.legacy or {}) do old = old + 1 end
	add("%s: %d", L.REPORT_OLD, old)   -- guildmates still on 0.3.x (a count: no names in a report)
	local p = ns.Points.Mine()
	add("%s: %d · %s %d", L.REPORT_POINTS, p.t, L.REPORT_GUILD_TOTAL, ns.Points.GuildTotal())
	local changed = {}
	for k, v in pairs(ns.db.settings) do
		if ns.DEFAULTS[k] ~= nil and ns.DEFAULTS[k] ~= v then changed[#changed + 1] = k .. "=" .. tostring(v) end
	end
	table.sort(changed)
	add("%s: %s", L.REPORT_OPTIONS, #changed > 0 and table.concat(changed, ", ") or "-")
	add("%s: %s", L.REPORT_PROBE, (ns.RaidProbe and ns.RaidProbe.Line()) or "-")
	local g, lr = ns.Gear.Mine(), ns.Gear.lastRead
	add("%s: %d/17 · %s", L.REPORT_GEAR, g and g.filled or 0, lr and string.format("%s %s%d/%d/%d", date("%H:%M", lr.t), L.REPORT_GEAR_SEEN, lr.seen, lr.secret, lr.parsed) .. (lr.kept and " " .. L.REPORT_GEAR_KEPT or "") or "-")
	add("%s:", L.REPORT_BLOCKED)
	local blocked = ns.db.blocked or {}
	if #blocked == 0 then add("  -") else
		for _, b in ipairs(blocked) do
			add("  %s %s %s (%s%s)", date("%d/%m %H:%M", b.t), b.e == "ADDON_ACTION_FORBIDDEN" and "forbidden" or "blocked", tostring(b.f), tostring(b.v), b.c and ", combat" or "")
			if b.s and b.s ~= "" then add("    %s", b.s) end
			if b.g then add("    %s: %s", L.REPORT_BLOCKED_GAME, b.g) end
		end
	end
	add("%s:", L.REPORT_ERRORS)
	if #errors == 0 then add("  -") else for _, e in ipairs(errors) do add("  %s", e) end end
	return table.concat(lines, "\n")
end

-- The game blocked one of our actions ("LevelMates has been blocked from an action"): which one, kept across reloads
-- (the last few) for the report; the chat says once a session where to find it.
RP.KEEP_BLOCKED = 5
local toldBlocked
local blockedEv = CreateFrame("Frame")
blockedEv:RegisterEvent("ADDON_ACTION_BLOCKED"); blockedEv:RegisterEvent("ADDON_ACTION_FORBIDDEN")
blockedEv:SetScript("OnEvent", function(_, event, addon, fn)
	if addon ~= "LevelMates" or not ns.db then return end
	if issecretvalue and issecretvalue(fn) then fn = "?" end
	ns.db.blocked = ns.db.blocked or {}
	local list = ns.db.blocked
	-- the event fires inside the call itself: the stack shows which of our lines made it. Only our lines, the first few.
	-- When none of our lines made the call (only this handler), the game's code made it while tainted by ours: then the
	-- first three of the game's lines ("Blizzard_X/File.lua:n") say which of its paths it was (a unit menu, a nameplate,
	-- a key binding), which tells where the taint came from.
	local where, game, ours = {}, {}, false
	local ok, stack = pcall(debugstack, 2, 12, 0)
	if ok and type(stack) == "string" then
		for line in stack:gmatch("[^\n]+") do
			local file, num = line:match("AddOns[/\\]LevelMates[/\\](.-%.lua):(%d+)")
			if file then
				if #where < 4 then where[#where + 1] = file .. ":" .. num end
				if file ~= "Report.lua" then ours = true end
			else
				local folder, other, n = line:match("AddOns[/\\]([%w_%-]+)[/\\].-([%w_%-]+%.lua):(%d+)")
				if folder and #game < 3 then game[#game + 1] = folder .. "/" .. other .. ":" .. n end
			end
		end
	end
	list[#list + 1] = { e = event, f = tostring(fn or "?"), t = time(), v = tostring(ns.VERSION), c = InCombatLockdown and InCombatLockdown() or nil, s = table.concat(where, " < "),
		g = not ours and #game > 0 and table.concat(game, " < ") or nil }
	while #list > RP.KEEP_BLOCKED do table.remove(list, 1) end
	if not toldBlocked then   -- said a moment later: printing inside the blocked call itself would taint the chat frame
		toldBlocked = true
		local what = tostring(fn or "?")
		C_Timer.After(0, function() ns.Chat(L.BLOCKED_TOLD, what) end)
	end
end)

ns.Slash("informe", function() ns.DiscordCopy.OpenText(RP.Text()) end)
ns.Slash("report", function() ns.DiscordCopy.OpenText(RP.Text()) end)
