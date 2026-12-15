-- Officers.lua: the guild's own list of ranks that count as officers in the addon (lof), beside the game's officer
-- permissions (Roster.lua, R.OfficerBy). For a guild whose officers' rank the game does not mark (or a client that
-- cannot read the rank flags), the list makes them officers for every client alike. Edited by officers (anyone the rule
-- already recognises), its author and date shown; the guild master always counts whatever the list says, and a change
-- that would leave nobody but the guild master as an officer is refused (nobody could edit it again but them).
local _, ns = ...
local R, S, C, L = ns.Roster, ns.Sync, ns.Comm, ns.L

-- Heard from someone else, the list may make officers of writers whose records I refused before it came (a catch-up
-- goes type by type): one hello a little later asks for them again. The list goes ahead of the other types (urgent).
local helloDue = false
local function helloSoon()
	if helloDue then return end
	helloDue = true
	C_Timer.After(25, function() helloDue = false; if not (IsInInstance and IsInInstance()) then S.Hello() end end)
end
S.Define("lof", { class = "board", life = 365 * 86400, writerOwns = true, lane = "urgent",
	fields = { r = C.V.idlist(60) },   -- rank orders "3,5" (1 = the guild master); none: only the game's permissions
	accept = function(f, owner) return R.IsOfficer(owner) end,
	may = function(rec, who) return R.IsOfficer(who) end,
	onChange = function(_, _, how)
		R.InvalidateGuildRoster()
		if how == "live" or how == "catchup" then helloSoon() end
		ns.Fire("LM_OFFICERS_CHANGED")
	end })
-- Before it expires (a year), an officer's client saves the same list again: less than 30 days left, outside an
-- instance, not while it is still arriving. Whoever does it shows as its last author.
local RESAVE = 30 * 86400
ns.On("LM_HB_SENT", function()
	local rec = S.Get("lof", "ranks")
	if not rec or rec.e - GetServerTime() >= RESAVE or (IsInInstance and IsInInstance()) or S.CatchingUp("lof") or not R.IAmOfficer() then return end
	S.Put("lof", "ranks", { r = rec.d.r })
end)

local parsed = { v = nil, set = {} }
local function listSet()
	local rec = S.Get("lof", "ranks")
	local v = rec and rec.v or 0
	if parsed.v ~= v then
		parsed = { v = v, set = {} }
		for n in tostring(rec and rec.d.r or ""):gmatch("%d+") do parsed.set[tonumber(n)] = true end
	end
	return parsed.set
end
function R.RankListed(order) return listSet()[order] == true end
-- The ranks in the list, in order.
function R.OfficerRanks()
	local out = {}
	for order in pairs(listSet()) do out[#out + 1] = order end
	table.sort(out)
	return out
end
-- The guild's rank names by order (the game's, else the roster's).
function R.RankNames()
	local names = {}
	local okN, n = pcall(function() return GuildControlGetNumRanks and GuildControlGetNumRanks() end)
	n = okN and ns.Plain(n) or nil
	for i = 1, (type(n) == "number" and n or 0) do
		local ok, name = pcall(GuildControlGetRankName, i)
		name = ok and ns.Plain(name) or nil
		if type(name) == "string" and name ~= "" then names[i] = name end
	end
	for _, m in ipairs(R.GuildMembers() or {}) do if m.order and m.rankName and not names[m.order] then names[m.order] = m.rankName end end
	return names
end
-- Set the list (rank orders). Officers only; refused when nobody but the guild master would count as an officer.
function R.SetOfficerRanks(orders)
	if not R.IAmOfficer() then ns.Say(L.OFFICERS_NOT_OFFICER); return false end
	local set, list = {}, {}
	for _, o in ipairs(orders or {}) do
		o = tonumber(o)
		if o and o >= 2 and o <= 20 and o == math.floor(o) and not set[o] then set[o] = true; list[#list + 1] = o end
	end
	table.sort(list)
	local function listed(order) return set[order] == true end
	local anyone = false
	for name, info in pairs(R.GuildEntries()) do
		if info.role ~= 1 and R.OfficerBy(name == ns.Me() and R.SelfInfo() or info, listed) then anyone = true; break end
	end
	if not anyone then ns.Say(L.OFFICERS_LOCKOUT); return false end
	return S.Put("lof", "ranks", { r = #list > 0 and table.concat(list, ",") or nil }) and true or false
end
-- "Maestro, Oficial, Veterano": the ranks that count, by the game's permissions or the list.
function R.OfficersText()
	local names, out = R.RankNames(), {}
	local top = 0
	for i in pairs(names) do if i > top then top = i end end
	for i = 1, top do
		if names[i] and (i == 1 or R.RankHasOfficerFlags(i) or R.RankListed(i)) then out[#out + 1] = names[i] end
	end
	return table.concat(out, ", ")
end
-- "Changed by X on dd/mm/yyyy", or "" when the list was never set.
function R.OfficersChangedText()
	local rec = S.Get("lof", "ranks")
	if not rec then return "" end
	return string.format(L.OFFICERS_CHANGED, rec.o, date("%d/%m/%Y", rec.v))
end
