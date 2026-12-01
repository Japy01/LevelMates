-- WarWatch.lua: someone from the war list near me (their nameplate, my target, the unit under the mouse). A skull over
-- a listed player's nameplate (crossed swords for a guild at war), a notice in the middle of the screen, the raid
-- warning and a chat line with the note: once per enemy every 5 minutes (again only after 5 minutes unseen), each part
-- with its switch in Options > Notices. Spec 2026-12-01-levelmates-war-list-design (decision 4).
local _, ns = ...
local WW = {}
ns.WarWatch = WW
local L, C, R, War = ns.L, ns.Comm, ns.Roster, ns.War
WW.ALERT_GAP = 300
WW.SKULL = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"
WW.SWORDS = "Interface\\Icons\\Ability_DualWield"
WW.MAX_NAMES = 3      -- victims named in a notice or a sighting line, "+N" for the rest
WW.FORGET = 3600      -- what the timers below remember goes after an hour
local lastSeen, seenZone = {}, {}   -- [the list's name] = GetTime() when I last saw them; the zone I last kept for them
-- Sightings (below): [the name the guild knows] = GetTime() I sent one, heard one, showed one (mine counts as shown).
local sentAt, heardAt, shownAt = {}, {}, {}

-- unit: what the lists say of that player, or nil (not a player, me, a guildmate, a hidden name: "I don't know").
function WW.Check(unit)
	if type(unit) ~= "string" or not War.UnitIsPlayer(unit) then return nil end
	local name = War.UnitName(unit)
	if not name or ns.Same(name, ns.Me()) or R.IsGuildmate(name) then return nil end
	local guild = War.UnitGuild(unit)
	if guild and guild == ns.GuildKey() then return nil end
	local match = War.Find(name, guild)
	-- sent: the name the guild knows, the guild's spelling of a killer or the nameplate's (never my own list's)
	if match then match.unit, match.g, match.sent = unit, guild, match.killer and match.killer.n or name end
	return match
end

-- The mark over a nameplate: a skull, crossed swords for a guild at war, or none. A protected plate (some zones) is
-- left alone and the notice goes on without it; plates of people off the lists are never touched.
function WW.Mark(unit, match)
	if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return false end
	return pcall(function()
		local plate = C_NamePlate.GetNamePlateForUnit(unit)
		if not plate then return end
		local show = match ~= nil and ns.db.settings.warSkull
		if not plate.lmWar then
			if not show then return end
			plate.lmWar = plate:CreateTexture(nil, "OVERLAY")
			plate.lmWar:SetSize(22, 22)
			plate.lmWar:SetPoint("BOTTOM", plate, "TOP", 0, 2)
		end
		if show and match.kind == "wg" then
			plate.lmWar:SetTexture(WW.SWORDS); plate.lmWar:SetTexCoord(0.08, 0.92, 0.08, 0.92); plate.lmWar:Show()
		elseif show then
			plate.lmWar:SetTexture(WW.SKULL); plate.lmWar:SetTexCoord(0, 1, 0, 1); plate.lmWar:Show()
		else
			plate.lmWar:Hide()
		end
	end) == true
end

-- A notice or a sighting of an enemy with a bounty says the reward (looked up here: nothing about it goes in ws).
function WW.WithBounty(text, name, guild)
	local b = ns.Bounty and ns.Bounty.For(name, guild)
	if not b then return text end
	return text .. " · " .. string.format(L.BTY_ROW, ns.Bounty.RewardText(b))
end
-- The notice's text and the list's note.
function WW.Describe(match)
	local text
	if match.kind == "wk" then text = string.format(L.WAR_ALERT_KILLER, match.n, match.killer.k, War.Victims(match.killer, WW.MAX_NAMES))
	elseif match.kind == "wg" then text = string.format(L.WAR_ALERT_GUILD, match.n, match.guild.n)
	else text = string.format(L.WAR_ALERT_MINE, match.n, match.personal.k) end
	local note = (match.killer and match.killer.nt) or (match.guild and match.guild.nt) or (match.personal and match.personal.nt)
	return WW.WithBounty(text, match.n, match.g or (match.killer and match.killer.g)), note
end
function WW.Alert(match)
	local st = ns.db.settings
	local text, note = WW.Describe(match)
	if st.warScreen and UIErrorsFrame then UIErrorsFrame:AddMessage(text, 1, 0.25, 0.2) end
	if st.warSound and st.sound and PlaySound then pcall(PlaySound, SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959) end
	if st.warChat then ns.Chat("%s", note and (text .. " — " .. note) or text) end
end

-- Every nameplate that appears, my new target, the unit under the mouse. True when it was a notice.
function WW.Seen(unit)
	local match = WW.Check(unit)
	if unit:find("^nameplate") then WW.Mark(unit, match) end
	if not match then return false end
	local now, key = GetTime(), match.n
	local fresh = not lastSeen[key] or now - lastSeen[key] >= WW.ALERT_GAP
	lastSeen[key] = now
	local zone = War.Zone()
	if fresh or seenZone[key] ~= zone then seenZone[key] = zone; War.Seen(match.n, zone) end   -- not on every mouse-over
	if fresh then
		WW.Alert(match)
		if match.sent then shownAt[match.sent] = now end   -- a guildmate's line right after would say it again
	end
	if match.shared then WW.Send(match) end   -- the guild's lists only: my own list is never told
	return fresh
end

------------------------------------------------------------------ sightings
-- ws: "Fulano seen in <zone>" to the guild, for the guild's lists only, never from inside an instance (the guild
-- channel refuses it there). At most one per enemy every 5 minutes from me, none when a guildmate told it in the last
-- 2; a guildmate's is shown once per enemy every 5 minutes, with a [Waypoint] link as the rares' (Rares.lua opens it).
-- No floods (25 enemies seen by 8 guildmates at once): each waits 0-3 s and is dropped if a guildmate tells it
-- meanwhile; at most 5 of mine every 30 s; a guild at war's members not listed themselves, once per guild and zone
-- every 5 minutes (mine or a guildmate's).
WW.SEND_GAP, WW.HEARD_GAP, WW.SHOW_GAP = 300, 120, 300
WW.SEND_WAIT, WW.CAP, WW.CAP_WINDOW, WW.GUILD_ZONE_GAP = 3, 5, 30, 300
local waiting, recent, guildZoneAt = {}, {}, {}   -- [enemy] = a send waits; GetTime() of my last sends; [guild|zone] = when told
C.SCHEMA.ws = { n = C.V.text(War.NAME), z = C.V.text(War.ZONE), x = C.V.int(0, 1000), y = C.V.int(0, 1000), m = C.V.int(1, 100000), g = C.V.text(War.NAME) }
C.REQUIRED.ws = { "n", "z" }

-- My map and position in thousandths, only while I share my position; nil otherwise.
local function position()
	if not ns.db.settings.sharePos then return nil end
	local ok, mapId = pcall(C_Map.GetBestMapForUnit, "player")
	mapId = ok and ns.Plain(mapId) or nil
	if type(mapId) ~= "number" or mapId < 1 or mapId > 100000 then return nil end
	local okPos, pos = pcall(C_Map.GetPlayerMapPosition, mapId, "player")
	if not okPos or not pos then return nil end
	local okXY, x, y = pcall(function() return pos:GetXY() end)
	x, y = okXY and ns.Plain(x) or nil, okXY and ns.Plain(y) or nil
	if type(x) ~= "number" or type(y) ~= "number" or x < 0 or x > 1 or y < 0 or y > 1 then return nil end
	return mapId, math.floor(x * 1000 + 0.5), math.floor(y * 1000 + 0.5)
end

local function inInstance() local ok, yes = pcall(IsInInstance); return ok and ns.Plain(yes) == true end
-- Sends of mine in the last 30 s (older ones forgotten).
local function recentSends(now)
	for i = #recent, 1, -1 do if now - recent[i] >= WW.CAP_WINDOW then table.remove(recent, i) end end
	return #recent
end
-- A guild at war's member who is not listed themselves: their guild and zone, as a key.
local function guildZone(match, zone)
	if match.killer or not match.guild then return nil end
	return match.guild.n:lower() .. "|" .. tostring(zone):lower()
end
local function quiet(key, now)   -- nothing of mine lately, and nobody told it
	if sentAt[key] and now - sentAt[key] < WW.SEND_GAP then return false end
	if heardAt[key] and now - heardAt[key] < WW.HEARD_GAP then return false end   -- the guild heard it already
	return true
end
-- True when a sighting is on its way (it goes after the wait, unless a guildmate tells it first).
function WW.Send(match)
	if inInstance() then return false end
	local now, key = GetTime(), match.sent or match.n
	if waiting[key] or not quiet(key, now) or recentSends(now) >= WW.CAP then return false end
	local gz = guildZone(match, War.Zone())
	if gz and (waiting[gz] or (guildZoneAt[gz] and now - guildZoneAt[gz] < WW.GUILD_ZONE_GAP)) then return false end
	waiting[key] = true
	if gz then waiting[gz] = true end
	local name, guild = key, match.g
	C_Timer.After(math.random() * WW.SEND_WAIT, function()
		waiting[key] = nil
		if gz then waiting[gz] = nil end
		local at = GetTime()
		if inInstance() or not quiet(key, at) or recentSends(at) >= WW.CAP then return end
		local zone = War.Zone()
		local gzNow = guildZone(match, zone)
		if gzNow and guildZoneAt[gzNow] and at - guildZoneAt[gzNow] < WW.GUILD_ZONE_GAP then return end
		local f = { n = name, z = zone, g = guild }
		local mapId, x, y = position()
		if mapId then f.m, f.x, f.y = mapId, x, y end
		if C.Send("ws", f) then
			sentAt[key] = at
			recent[#recent + 1] = at
			if gzNow then guildZoneAt[gzNow] = at end
		end
	end)
	return true
end

-- "killer of Ana, Mario" or "Los Rojos, at war".
function WW.Who(match)
	if match.killer then return string.format(L.WAR_WHO_KILLER, War.Victims(match.killer, WW.MAX_NAMES)) end
	return string.format(L.WAR_WHO_GUILD, match.guild.n)
end

C.OnMessage("ws", function(f, sender)
	if not R.IsGuildmate(sender) then return end
	local match = War.Find(f.n, f.g)
	if not (match and match.shared) then return end
	local now, key = GetTime(), match.killer and match.killer.n or War.CleanName(f.n)   -- the name the guild knows
	heardAt[key] = now
	local gz = guildZone(match, f.z)
	if gz then guildZoneAt[gz] = now end
	War.Seen(match.n, f.z)
	if shownAt[key] and now - shownAt[key] < WW.SHOW_GAP then return end
	shownAt[key] = now
	local st = ns.db.settings
	local text = WW.WithBounty(string.format(L.WAR_SIGHTED, key, WW.Who(match), f.z, sender), key, f.g)
	if st.warChat then
		local link = f.m and f.x and f.y and ns.Rares.Link(f.m, f.x / 10, f.y / 10) or nil
		ns.Chat("%s", link and (text .. " " .. link) or text)
	end
	if st.warSightScreen and UIErrorsFrame then UIErrorsFrame:AddMessage(text, 1, 0.25, 0.2) end
end)

-- The lists changed: the marks on the plates now shown follow (no notice: the list changed, nobody new is near).
function WW.Remark()
	if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
	local ok, plates = pcall(C_NamePlate.GetNamePlates)
	for _, plate in ipairs(ok and ns.List(plates) or {}) do
		local okUnit, unit = pcall(function() return plate.namePlateUnitToken end)
		unit = okUnit and ns.Plain(unit) or nil
		if type(unit) == "string" then WW.Mark(unit, WW.Check(unit)) end
	end
end
local remarkDue = false
ns.On("LM_WAR_CHANGED", function()   -- a burst of records (a catch-up) remarks once
	if remarkDue then return end
	remarkDue = true
	C_Timer.After(0.5, function() remarkDue = false; WW.Remark() end)
end)

-- What the timers remember, forgotten after an hour (a long session meets many names).
function WW.Forget()
	local old = GetTime() - WW.FORGET
	for _, t in ipairs({ lastSeen, sentAt, heardAt, shownAt, guildZoneAt }) do
		for k, at in pairs(t) do if at < old then t[k] = nil end end
	end
	for k in pairs(seenZone) do if not lastSeen[k] then seenZone[k] = nil end end
	for i = #recent, 1, -1 do if recent[i] < old then table.remove(recent, i) end end
end
ns.Every("warWatchForget", 600, WW.Forget)

local ev = CreateFrame("Frame")
ev:RegisterEvent("NAME_PLATE_UNIT_ADDED"); ev:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
ev:RegisterEvent("PLAYER_TARGET_CHANGED"); ev:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
ev:SetScript("OnEvent", function(_, event, unit)
	if not ns.db then return end
	if event == "NAME_PLATE_UNIT_REMOVED" then   -- a listed player leaves sight now: "unseen" counts from here
		local match = WW.Check(unit)
		if match then lastSeen[match.n] = GetTime() end
		WW.Mark(unit, nil)
	elseif event == "NAME_PLATE_UNIT_ADDED" then WW.Seen(unit)
	elseif event == "PLAYER_TARGET_CHANGED" then WW.Seen("target")
	else WW.Seen("mouseover") end
end)
