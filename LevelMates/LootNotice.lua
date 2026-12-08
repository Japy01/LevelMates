-- LootNotice.lua: a personal notice when I receive points or items (0.12.1). On my own client, whatever the path (the
-- raid channel inside, the guild after, my own writing), a new loot record for me shows once: EP, GP and DKP entries
-- ("+10 EP · Lucifron", "+56 GP · [item]"; the bench's carry their mark in the reason), EPGP's weekly decay when I have
-- EP, an item given to me, an SK win. Records within a second make one line (a boss kill; a GP charge and its award:
-- the item once). Only records arriving live, written by me, or handed over by a catch-up within ten minutes of being
-- written (a login's catch-up of old nights says nothing). ns.Notice (chat, the screen when that option is on, the
-- tray) and a short sound when sounds are on. A personal option, on by default.
local _, ns = ...
local N = {}
ns.LootNotice = N
local L = ns.L
N.RECENT, N.GATHER = 600, 1

local function on() return ns.db ~= nil and ns.db.settings.lootNotices ~= false end
local function signed(v) return (v > 0 and "+" or "") .. tostring(v) end
local function linkOf(item) local _, link = ns.ItemInfo(item); return link or ("#" .. tostring(item)) end
-- "reason", or the item's link when the entry names one (a charge's reason is the item's bare name)
local function about(d) if d.i and (d.k == "gp" or d.k == "spend" or d.k == "refund") then return linkOf(d.i) end; return d.r or "" end

-- The line a record makes for me, and the item it is about; nil when it is not for me.
local function lineOf(rec)
	local d, me = rec.d or {}, ns.Me()
	if rec.t == "lk" then
		if d.w == me and (d.p or 0) ~= 0 then return signed(d.p) .. " DKP · " .. about(d), d.i end
	elseif rec.t == "le" then
		if d.k == "decay" then
			local ep = ns.Epgp.Of(me)
			if (ep or 0) > 0 and d.x then return string.format(L.PN_DECAY, d.x) end
		elseif d.w == me then
			local parts = {}
			if (d.ep or 0) ~= 0 then parts[#parts + 1] = signed(d.ep) .. " EP" end
			if (d.gp or 0) ~= 0 then parts[#parts + 1] = signed(d.gp) .. " GP" end
			if #parts > 0 then return table.concat(parts, " ") .. " · " .. about(d), d.i end
		end
	elseif rec.t == "la" then
		if d.to == me and d.s == "aw" and d.i then return string.format(L.PN_ITEM, linkOf(d.i)), d.i, true end
	elseif rec.t == "lsk" then
		if d.k == "win" and d.n == me and d.x ~= 1 and d.i then return string.format(L.PN_SK_WIN, linkOf(d.i)), d.i end
	end
end

local seen, batch, due = {}, {}, false
local function flush()
	due = false
	local list = batch
	batch = {}
	if not on() or #list == 0 then return end
	local charged = {}   -- items a points line already names: their award is not said again
	for _, x in ipairs(list) do if x.item and not x.award then charged[x.item] = true end end
	local lines = {}
	for _, x in ipairs(list) do if not (x.award and charged[x.item]) then lines[#lines + 1] = x.text end end
	if #lines == 0 then return end
	ns.Notice("%s", table.concat(lines, "; "))
	if ns.db.settings.sound and PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.LOOT_WINDOW_COIN_SOUND or SOUNDKIT.IG_QUEST_LOG_OPEN) end
end
function N.Heard(rec, old, how)
	if not on() or old or rec.dead or (rec.d and rec.d.sim) then return end   -- a new record only: a newer copy of one is not news
	if how ~= "mine" and how ~= "live" and not (how == "catchup" and GetServerTime() - (rec.v or 0) <= N.RECENT) then return end
	local key = rec.t .. ":" .. tostring(rec.id)
	if seen[key] then return end
	local text, item, award = lineOf(rec)
	if not text then return end
	seen[key] = true
	batch[#batch + 1] = { text = text, item = item, award = award }
	if not due then due = true; C_Timer.After(N.GATHER, flush) end
end
ns.On("LM_LOOT_RECORD", N.Heard)
