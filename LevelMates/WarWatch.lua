-- WarWatch.lua: someone from the war list near me (their nameplate, my target, the unit under the mouse). A skull over
-- a listed player's nameplate (crossed swords for a guild at war), a notice in the middle of the screen, the raid
-- warning and a chat line with the note: once per enemy every 5 minutes (again only after 5 minutes unseen), each part
-- with its switch in Options > Notices. Spec 2026-12-01-levelmates-war-list-design (decision 4).
local _, ns = ...
local WW = {}
ns.WarWatch = WW
local L, R, War = ns.L, ns.Roster, ns.War
WW.ALERT_GAP = 300
WW.SKULL = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"
WW.SWORDS = "Interface\\Icons\\Ability_DualWield"
local lastSeen = {}   -- [the list's name] = GetTime() when I last saw them

-- unit: what the lists say of that player, or nil (not a player, me, a guildmate, a hidden name: "I don't know").
function WW.Check(unit)
	if type(unit) ~= "string" or not War.UnitIsPlayer(unit) then return nil end
	local name = War.UnitName(unit)
	if not name or ns.Same(name, ns.Me()) or R.IsGuildmate(name) then return nil end
	local guild = War.UnitGuild(unit)
	if guild and guild == ns.GuildKey() then return nil end
	local match = War.Find(name, guild)
	if match then match.unit, match.g = unit, guild end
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

-- The notice's text and the list's note.
function WW.Describe(match)
	local text
	if match.kind == "wk" then text = string.format(L.WAR_ALERT_KILLER, match.n, match.killer.k, War.Victims(match.killer))
	elseif match.kind == "wg" then text = string.format(L.WAR_ALERT_GUILD, match.n, match.guild.n)
	else text = string.format(L.WAR_ALERT_MINE, match.n, match.personal.k) end
	local note = (match.killer and match.killer.nt) or (match.guild and match.guild.nt) or (match.personal and match.personal.nt)
	return text, note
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
	War.Seen(match.n, War.Zone())
	if fresh then WW.Alert(match) end
	return fresh
end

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

local ev = CreateFrame("Frame")
ev:RegisterEvent("NAME_PLATE_UNIT_ADDED"); ev:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
ev:RegisterEvent("PLAYER_TARGET_CHANGED"); ev:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
ev:SetScript("OnEvent", function(_, event, unit)
	if not ns.db then return end
	if event == "NAME_PLATE_UNIT_REMOVED" then WW.Mark(unit, nil)
	elseif event == "NAME_PLATE_UNIT_ADDED" then WW.Seen(unit)
	elseif event == "PLAYER_TARGET_CHANGED" then WW.Seen("target")
	else WW.Seen("mouseover") end
end)
