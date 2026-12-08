-- LootAnnounce.lua: the raid's loot said in chat (0.12.1). An officer setting on the Rules page, "Announce": the raid
-- (the default), a raid warning, the guild, or no; in a record of its own (lan), as the 0.12.0 rule records stay as
-- released. The raid leader's client says each boss's points (and the bench's) and the attendance at the close, as it
-- decides them; the master looter's client each item given, with its cost and answer. Never during a boss fight (the
-- lines wait for its end), at least LA.PACE apart, once per event (by its operation, kept with the character); a line
-- the game refuses (a chat lockdown) is tried again a moment later, for LA.HOLD at most. Off with "No".
local _, ns = ...
local LA = {}
ns.LootAnnounce = LA
local L, C, R, S = ns.L, ns.Comm, ns.Roster, ns.Sync
LA.PACE, LA.AFTER, LA.HOLD, LA.KEEP = 1.5, 2, 600, 86400
LA.CHANNELS = { "raid", "rw", "guild", "off" }

local function me() return ns.Me() end
local function officer() return R.IAmOfficer() or R.IsOfficer(me()) end
S.Define("lan", { class = "board", group = true, life = 365 * 86400, writerOwns = true,
	fields = { c = C.V.oneOf("raid", "rw", "guild", "off") }, required = { "c" },
	accept = function(f, owner) return R.IsOfficer(owner) end,
	may = function(rec, who) return R.IsOfficer(who) or (who == me() and officer()) end,
	onChange = function() ns.Fire("LM_LOOT_CHANGED") end })
function LA.Channel()
	local rec = S.Get("lan", "rules")
	return rec and rec.d.c or "raid"
end
function LA.SetChannel(v)
	if not officer() then return false end
	local ok = false
	for _, c in ipairs(LA.CHANNELS) do if c == v then ok = true end end
	if not ok then return false end
	if v == LA.Channel() and S.Get("lan", "rules") then return true end
	return S.Put("lan", "rules", { c = v }) and true or false
end
-- The summary's sentence.
function LA.RulesText()
	local c = LA.Channel()
	if c == "off" then return L.LOOT_RULE_ANNOUNCE_OFF end
	return string.format(L.LOOT_RULE_ANNOUNCE, L["LOOT_ANNOUNCE_" .. c] or c)
end

------------------------------------------------------------------ the queue
local waiting, inFight, nextAt, pending = {}, false, 0, false
local function fighting()
	if inFight then return true end
	local ok, busy = pcall(function() return IsEncounterInProgress and IsEncounterInProgress() end)
	return ok and ns.Plain(busy) == true
end
-- The chat type now: the raid's (RAID, or PARTY in a party), a raid warning (in a raid, from its leader or an
-- assistant, who alone may send one; else the raid's chat), the guild.
local function mayWarn()
	local ok1, leader = pcall(UnitIsGroupLeader, "player")
	local ok2, assist = pcall(UnitIsGroupAssistant, "player")
	return (ok1 and ns.Plain(leader) == true) or (ok2 and ns.Plain(assist) == true)
end
local function chatType(c)
	local raid = IsInRaid and IsInRaid() == true
	local group = raid and "RAID" or (IsInGroup and IsInGroup() == true and "PARTY") or nil
	if c == "guild" then return IsInGuild() and "GUILD" or nil end
	if c == "rw" then return raid and mayWarn() and "RAID_WARNING" or group end
	if c == "raid" then return group end
end
local function done()
	ns.char.lootAnnounced = ns.char.lootAnnounced or {}
	local t, cut = ns.char.lootAnnounced, time() - LA.KEEP
	for k, at in pairs(t) do if at < cut then t[k] = nil end end
	return t
end
local function later(seconds)
	if pending then return end
	pending = true
	C_Timer.After(math.max(0.05, seconds), function() pending = false; LA.Flush() end)
end
function LA.Flush()
	if fighting() then later(5); return end   -- the fight's end starts them again (and a look every few seconds)
	while #waiting > 0 and GetTime() - waiting[1].at >= LA.HOLD do table.remove(waiting, 1) end
	if #waiting == 0 then return end
	if GetTime() < nextAt then later(nextAt - GetTime()); return end
	local c = LA.Channel()
	local kind = c ~= "off" and chatType(c)
	if not kind then wipe(waiting); return end   -- off now, or no group to speak to: nothing to say
	local w = waiting[1]
	-- policy: loot announce (officer setting): the raid leader's and master looter's own lines, never a whisper; "No" turns it off
	local sent = ns.SendChat(w.text, kind)
	if not sent then later(10); return end   -- refused (a chat lockdown): a moment later
	table.remove(waiting, 1)
	nextAt = GetTime() + LA.PACE
	if #waiting > 0 then later(LA.PACE) end
end
-- A line for an event (key: its operation), once: nothing when the setting is off.
function LA.Say(key, text)
	if LA.Channel() == "off" or not ns.char then return false end
	local t = done()
	if t[key] then return false end
	t[key] = time()
	waiting[#waiting + 1] = { text = text, at = GetTime() }
	LA.Flush()
	return true
end

------------------------------------------------------------------ the lines
local function unitOf(mode) return mode == "epgp" and "EP" or "DKP" end
local function benchPart(points, count) return (count or 0) > 0 and (points or 0) > 0 and string.format(L.AN_SUBS, points, count) or "" end
-- A boss's points (the leader's client): boss name, points, the present ones' count, the bench's points and count.
function LA.Boss(key, boss, points, count, mode, benchPoints, benchCount)
	return LA.Say(key, string.format(L.AN_BOSS, ns.TITLE, boss, points, unitOf(mode), count, benchPart(benchPoints, benchCount)))
end
function LA.Attendance(key, raidName, points, count, mode, benchPoints, benchCount)
	return LA.Say(key, string.format(L.AN_ATT, ns.TITLE, raidName, points, unitOf(mode), count, benchPart(benchPoints, benchCount)))
end
-- An item given in the master's session: SK moves the winner down; a cost in GP or DKP with the answer; else who got it.
function LA.Award(key, to, item, cost, mode, response)
	local _, link = ns.ItemInfo(item)
	link = link or ("#" .. tostring(item))
	local text
	if mode == "sk" then text = string.format(L.AN_AWARD_SK, ns.TITLE, to, link)
	elseif (cost or 0) > 0 and (mode == "epgp" or mode == "dkp" or mode == "dkpfix") then
		text = string.format(L.AN_AWARD, ns.TITLE, to, link, cost, mode == "epgp" and "GP" or "DKP", response and ns.LootSession.Word(response, mode) or "-")
	else text = string.format(L.AN_AWARD_FREE, ns.TITLE, to, link) end
	return LA.Say(key, text)
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "ENCOUNTER_START", "ENCOUNTER_END", "PLAYER_ENTERING_WORLD" }) do ev:RegisterEvent(e) end
ev:SetScript("OnEvent", function(_, event)
	if not ns.db then return end
	if event == "ENCOUNTER_START" then inFight = true
	else inFight = false; if #waiting > 0 then later(LA.AFTER) end end
end)
