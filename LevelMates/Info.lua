-- Info.lua: the !info whisper (spec 2026-12-08, block 4): a guildmate whispers an officer "!info" (or another of the
-- officer's words) and gets one line back with what applies now: the DKP balance, EP/GP/PR, the SK places, the SR+
-- bonus of this round's counted reserves, or "no points recorded".
-- The one reply the addon sends without a click (tests/policy.test.mjs explains the exception): each officer turns it
-- on for themselves (per character and guild, never a board record), it is off by default, and it only ever answers
-- the guildmate who asked, by whisper, at most once a person every 30 s and 20 times a minute in all, never in a boss
-- fight (the reply waits for the fight's end). A whisper reaches one officer only, so two officers never both answer the
-- same question: no shared "who answers" is needed. Nothing goes on the addon channel.
local _, ns = ...
local I = {}
ns.Info = I
local L, R = ns.L, ns.Roster
I.WORDS = { "!info", "!dkp", "!ep", "!sk" }
I.PER, I.WINDOW, I.MAX = 30, 60, 20   -- a person's wait (s); the window (s) and the replies in it
I.HOLD = 600   -- a reply waiting for a fight's end (or a chat lockdown) is dropped after this long
I.AFTER = 3    -- seconds after a fight before the waiting replies go (the chat may stay locked a moment)

local function officer() return R.IAmOfficer() or R.IsOfficer(ns.Me()) end

------------------------------------------------------------------ the setting
-- On for the guild it was turned on in (its key), as the guild notice is: changing guild never carries it over.
function I.On()
	local k = ns.GuildKey()
	return ns.char ~= nil and k ~= "?" and ns.char.infoReply == k
end
function I.SetOn(on) if ns.char then ns.char.infoReply = on and ns.GuildKey() or nil end end
-- The words it listens for: the officer's (ns.char.infoWords), else the defaults. Lowercase, at most 8, each 1-20
-- letters, no spaces or commas.
local function parse(text)
	local out, seen = {}, {}
	for w in tostring(text or ""):lower():gmatch("[^%s,;]+") do
		if #w <= 20 and not w:find("[%c|]") and not seen[w] and #out < 8 then seen[w] = true; out[#out + 1] = w end
	end
	return out
end
function I.Words()
	local mine = parse(ns.char and ns.char.infoWords)
	return #mine > 0 and mine or I.WORDS
end
function I.WordsText() return table.concat(I.Words(), " ") end
-- Empty (or nothing usable): back to the defaults.
function I.SetWords(text)
	if not ns.char then return end
	local words = parse(text)
	ns.char.infoWords = #words > 0 and table.concat(words, " ") or nil
end
-- Does a whisper ask: its first word is one of the words (any case; more words after it are fine).
function I.Asks(text)
	local first = tostring(text or ""):match("^%s*(%S+)")
	if not first then return false end
	first = first:lower()
	for _, w in ipairs(I.Words()) do if w == first then return true end end
	return false
end

------------------------------------------------------------------ the answer
-- What applies to name now, in parts: by the mode (DKP's balance, EPGP's numbers, SK's places), plus SR+'s bonus while
-- it is active; nothing recorded: the one "no points" line.
function I.Text(name)
	local LT, LR, EP, K, SP = ns.Loot, ns.LootRaid, ns.Epgp, ns.SuicideKings, ns.SrPlus
	local mode, parts = LR.Rules().mode, {}
	if mode == "dkp" then
		local total, earned, spent = LT.Balance(name)
		if earned > 0 or spent > 0 then parts[#parts + 1] = string.format(L.INFO_DKP, total) end
	elseif mode == "epgp" then
		local ep, gp, pr = EP.Of(name)
		if ep > 0 or gp > 0 then parts[#parts + 1] = string.format(L.INFO_EPGP, EP.Fmt(ep), EP.Fmt(gp), EP.FmtPR(pr)) end
	elseif mode == "sk" then
		local mine = K.MineText(name)
		if mine then parts[#parts + 1] = string.format(L.INFO_SK, mine) end
	end
	if SP.Active() then
		local items, at = {}, SP.LockAt()
		for _, r in ipairs(LT.Reserves()) do
			if r.name == name and SP.Counts(r, at) then items[#items + 1] = (ns.ItemInfo(r.i) or ("#" .. r.i)) .. " +" .. SP.Bonus(name, r.i) end
		end
		if #items > 0 then parts[#parts + 1] = string.format(L.INFO_SR, table.concat(items, ", ")) end
	end
	if #parts == 0 then parts[1] = L.INFO_NOTHING end
	return ns.CutUtf8(string.format(L.INFO_REPLY, ns.TITLE, table.concat(parts, " · ")), 255)
end

------------------------------------------------------------------ the limits and the fight
local last, recent = {}, {}   -- when each person last got a reply; the moments of the replies in the window
local waiting = {}            -- replies waiting for a fight's end (or a lockdown): { name, at }, in the order asked
local inFight = false
-- In a boss fight: between the game's encounter start and end (or while the game says one runs).
function I.InFight()
	if inFight then return true end
	local ok, busy = pcall(function() return IsEncounterInProgress and IsEncounterInProgress() end)
	return ok and ns.Plain(busy) == true
end
local function prune()
	local keep = {}
	for _, t in ipairs(recent) do if GetTime() - t < I.WINDOW then keep[#keep + 1] = t end end
	recent = keep
end
-- The reply, when the limits allow: false and why ("person": answered under 30 s ago, "busy": 20 this minute,
-- "chat": the game refused it, a chat lockdown).
local function reply(name)
	if last[name] and GetTime() - last[name] < I.PER then return false, "person" end
	prune()
	if #recent >= I.MAX then return false, "busy" end
	local text = I.Text(name)
	-- policy: !info opt-in reply (an officer's own setting, off by default; a whisper to the guildmate who asked)
	if not ns.SendChat(text, "WHISPER", nil, name) then return false, "chat" end
	last[name] = GetTime()
	recent[#recent + 1] = GetTime()
	return true
end
local function wait(name)
	for _, w in ipairs(waiting) do if w.name == name then return end end
	waiting[#waiting + 1] = { name = name, at = GetTime() }
end
-- The replies that waited: each goes when the limits allow; those over the minute's 20 or refused by a lockdown wait
-- on (a minute, up to I.HOLD); a person answered meanwhile is not answered twice.
local flushing = false
function I.Flush()
	if I.InFight() or not (I.On() and officer()) then return end
	local keep = {}
	for _, w in ipairs(waiting) do
		if GetTime() - w.at < I.HOLD then
			local ok, why = reply(w.name)
			if not ok and why ~= "person" then keep[#keep + 1] = w end
		end
	end
	waiting = keep
	if #waiting > 0 and not flushing then
		flushing = true
		C_Timer.After(I.WINDOW, function() flushing = false; I.Flush() end)
	end
end
-- A whisper heard: off, not an officer, not one of the words, myself, a stranger: nothing.
function I.Heard(text, sender)
	text, sender = ns.Plain(text), ns.Plain(sender)   -- a secret (an encounter's lockdown) cannot be read: nothing
	if type(text) ~= "string" or type(sender) ~= "string" then return end
	if not (I.On() and officer() and I.Asks(text)) then return end
	local name = ns.ShortName(sender)
	if name == ns.Me() or not R.IsGuildmate(name) then return end
	if I.InFight() then wait(name); return end
	local ok, why = reply(name)
	if not ok and (why == "busy" or why == "chat") then wait(name); I.Flush() end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "CHAT_MSG_WHISPER", "ENCOUNTER_START", "ENCOUNTER_END", "PLAYER_ENTERING_WORLD" }) do ev:RegisterEvent(e) end
ev:SetScript("OnEvent", function(_, event, ...)
	if not ns.db then return end
	if event == "CHAT_MSG_WHISPER" then I.Heard(...)
	elseif event == "ENCOUNTER_START" then inFight = true
	elseif event == "ENCOUNTER_END" or event == "PLAYER_ENTERING_WORLD" then
		inFight = false
		if #waiting > 0 then C_Timer.After(I.AFTER, I.Flush) end
	end
end)

-- /lm info [on|off|palabras <words>]: the setting from chat (officers).
ns.Slash("info", function(rest)
	if not officer() then ns.Chat(L.LOOT_NOT_OFFICER); return end
	local cmd, args = strtrim(tostring(rest or "")):match("^(%S*)%s*(.-)$")
	cmd = (cmd or ""):lower()
	if cmd == "on" or cmd == "si" or cmd == "sí" then I.SetOn(true)
	elseif cmd == "off" or cmd == "no" then I.SetOn(false)
	elseif cmd == "palabras" or cmd == "words" then I.SetWords(args) end
	ns.Chat(I.On() and L.INFO_STATE_ON or L.INFO_STATE_OFF, I.WordsText())
end)
