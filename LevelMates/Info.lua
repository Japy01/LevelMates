-- Info.lua: the !info whisper (spec 2026-12-08, block 4): a guildmate whispers an officer "!info" (or another of the
-- officer's words) and gets one line back with what applies now: the DKP balance, EP/GP/PR, the SK places, the SR+
-- bonus of this round's counted reserves, or "no points recorded".
-- The one reply the addon sends without a click (tests/policy.test.mjs explains the exception): each officer turns it
-- on for themselves (per character and guild, never a board record), it is off by default, and it only ever answers
-- the guildmate who asked, by whisper, at most once a person every 30 s and 20 times a minute in all, never in a boss
-- fight (the reply waits for the fight's end). A whisper reaches one officer only, so two officers never both answer the
-- same question: no shared "who answers" is needed. Nothing goes on the addon channel.
-- The bench's "!suplente" (spec 2026-12-08, block 5; Standby.lua) is heard here too and its reply goes out from this
-- same queue, with the same pace and limits: an officer's own setting as well, off by default, its one marked whisper
-- (the policy test allows only these two).
local _, ns = ...
local I = {}
ns.Info = I
local L, R = ns.L, ns.Roster
I.WORDS = { "!info", "!dkp", "!ep", "!sk" }
I.PER, I.WINDOW, I.MAX = 30, 60, 20   -- a person's wait (s); the window (s) and the replies in it
I.HOLD = 120   -- a question waiting (a fight, the minute's 20, a chat lockdown) is dropped after this long
I.PACE = 1.5   -- seconds between two replies at least: a fight's end never sends a burst
I.AFTER = 3    -- seconds after a fight before the waiting replies go (the chat may stay locked a moment)

local function officer() return R.IAmOfficer() or R.IsOfficer(ns.Me()) end

------------------------------------------------------------------ the setting
-- On for the guild it was turned on in (its key), as the guild notice is: changing guild never carries it over.
function I.On()
	local k = ns.GuildKey()
	return ns.char ~= nil and k ~= "?" and ns.char.infoReply == k
end
function I.SetOn(on) if ns.char then ns.char.infoReply = on and ns.GuildKey() or nil end end
-- The words it listens for: the officer's (ns.char.infoWords), else the defaults. Lowercase, at most 8, each 2-20
-- letters starting with a sign ("!", "?", "."), so an everyday word never asks; no spaces or commas. Returns the words
-- and those refused.
local function parse(text)
	local out, bad, seen = {}, {}, {}
	for w in tostring(text or ""):lower():gmatch("[^%s,;]+") do
		if #w < 2 or #w > 20 or not w:find("^%p") or w:find("[%c|]") then bad[#bad + 1] = w
		elseif not seen[w] and #out < 8 then seen[w] = true; out[#out + 1] = w end
	end
	return out, bad
end
I.ParseWords = parse   -- the bench's words follow the same rule (Standby.lua)
function I.Words()
	local mine = parse(ns.char and ns.char.infoWords)
	return #mine > 0 and mine or I.WORDS
end
function I.WordsText() return table.concat(I.Words(), " ") end
-- Empty: back to the defaults. Words that do not start with a sign are refused and said; nothing usable left: the words
-- stay as they were. Returns whether anything was saved.
function I.SetWords(text)
	if not ns.char then return false end
	local words, bad = parse(text)
	if #bad > 0 then ns.Say(L.INFO_WORDS_BAD, table.concat(bad, " ")) end
	if #words == 0 and #bad > 0 then return false end
	ns.char.infoWords = #words > 0 and table.concat(words, " ") or nil
	return true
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
local last, recent = {}, {}   -- when each person last got a reply (by key: the name, or the bench's name and answer); the moments of the replies in the window
local waiting = {}            -- replies waiting for a fight's end (or a lockdown): { name, kind, what, at }, in the order asked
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
-- What a waiting reply counts under for the once-every-30-s rule: !info's, the person; the bench's, the person and the
-- answer (a change of mind is told). nil: its setting is off now, nothing goes.
local function keyOf(w)
	if w.kind == "bench" then
		local SB = ns.Standby
		if not SB.On() then return nil end
		return "bench:" .. w.name .. ":" .. SB.ReplyState(w.name, w.what)
	end
	if not I.On() then return nil end
	return w.name
end
-- The reply, when the limits allow: false and why ("off": its setting went off, "person": the same answer under 30 s
-- ago, "busy": 20 this minute, "chat": the game refused it, a chat lockdown).
local function reply(w)
	local key = keyOf(w)
	if not key then return false, "off" end
	if last[key] and GetTime() - last[key] < I.PER then return false, "person" end
	prune()
	if #recent >= I.MAX then return false, "busy" end
	local sent
	if w.kind == "bench" then
		local text = ns.Standby.ReplyText(w.name, w.what)
		-- policy: !suplente opt-in reply (an officer's own setting, off by default; a whisper to the guildmate who asked)
		sent = ns.SendChat(text, "WHISPER", nil, w.name)
	else
		local text = I.Text(w.name)
		-- policy: !info opt-in reply (an officer's own setting, off by default; a whisper to the guildmate who asked)
		sent = ns.SendChat(text, "WHISPER", nil, w.name)
	end
	if not sent then return false, "chat" end
	last[key] = GetTime()
	recent[#recent + 1] = GetTime()
	return true
end
-- One waiting reply a person and kind: asked again, the bench's keeps the latest request.
local function wait(name, kind, what)
	for _, w in ipairs(waiting) do if w.name == name and w.kind == kind then w.what = what; return end end
	waiting[#waiting + 1] = { name = name, kind = kind, what = what, at = GetTime() }
end
-- The questions go out one at a time, I.PACE apart, in the order asked: one at once when nothing went for a while, the
-- rest from a timer. Over the minute's 20 they wait for room; a lockdown, a moment; a person answered meanwhile is not
-- answered twice; a question older than I.HOLD is dropped. Nothing goes in a boss fight (its end starts them again).
local nextAt, pending = 0, false
local function later(seconds)
	if pending then return end
	pending = true
	C_Timer.After(math.max(0.05, seconds), function() pending = false; I.Flush() end)
end
function I.Flush()
	if I.InFight() or not officer() then return end
	while #waiting > 0 and GetTime() - waiting[1].at >= I.HOLD do table.remove(waiting, 1) end
	if #waiting == 0 then return end
	if GetTime() < nextAt then later(nextAt - GetTime()); return end
	local ok, why = reply(waiting[1])
	if ok or why == "person" or why == "off" then table.remove(waiting, 1); if ok then nextAt = GetTime() + I.PACE end
	elseif why == "busy" then later(I.WINDOW - (GetTime() - recent[1])); return
	else later(10); return end   -- the chat refused it: a moment later
	if #waiting > 0 then later(math.max(0, nextAt - GetTime())) end
end
-- A whisper heard: off, not an officer, not one of the words, myself, a stranger: nothing. The bench's words first
-- (when that setting is on): the list changes at once, the reply waits its turn.
function I.Heard(text, sender)
	text, sender = ns.Plain(text), ns.Plain(sender)   -- a secret (an encounter's lockdown) cannot be read: nothing
	if type(text) ~= "string" or type(sender) ~= "string" then return end
	if not officer() then return end
	local SB = ns.Standby
	local bench = SB and SB.On() and SB.Asks(text)
	if not bench and not (I.On() and I.Asks(text)) then return end
	local name = ns.ShortName(sender)
	if name == ns.Me() or not R.IsGuildmate(name) then return end
	if bench then SB.Heard(bench, name); wait(name, "bench", bench) else wait(name, "info") end
	I.Flush()
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "CHAT_MSG_WHISPER", "ENCOUNTER_START", "ENCOUNTER_END", "PLAYER_ENTERING_WORLD" }) do ev:RegisterEvent(e) end
ev:SetScript("OnEvent", function(_, event, ...)
	if not ns.db then return end
	if event == "CHAT_MSG_WHISPER" then I.Heard(...)
	elseif event == "ENCOUNTER_START" then inFight = true
	elseif event == "ENCOUNTER_END" or event == "PLAYER_ENTERING_WORLD" then
		inFight = false
		if #waiting > 0 then later(I.AFTER) end
	end
end)

-- /lm info [on|off|palabras <words>]: the setting from chat (officers).
ns.Slash("info", function(rest)
	if not officer() then ns.Chat(L.LOOT_NOT_OFFICER); return end
	local cmd, args = strtrim(tostring(rest or "")):match("^(%S*)%s*(.-)$")
	cmd = (cmd or ""):lower()
	if cmd == "on" or cmd == "si" or cmd == "sí" then I.SetOn(true)
	elseif cmd == "off" or cmd == "no" then I.SetOn(false)
	elseif cmd == "palabras" or cmd == "words" then I.SetWords(args) end   -- a word without a sign is refused, and said
	ns.Chat(I.On() and L.INFO_STATE_ON or L.INFO_STATE_OFF, I.WordsText())
end)
