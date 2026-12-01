-- WarView.lua: Guild > War (spec 2026-12-01-levelmates-war-list-design, decision 10). Three views: the guild's killers
-- (with "My list" for my own), the guilds at war and the bounties (BountyView.lua draws that one). Board.lua draws the
-- rows through WV.Visible, WV.Headers, WV.Fill and WV.EmptyText, builds WV's buttons (WV.Build) and shows them from its
-- RefreshTabs (WV.RefreshButtons).
local _, ns = ...
local WV = {}
ns.WarView = WV
local L, War = ns.L, ns.War
WV.view, WV.mine = "killers", false   -- "killers" | "guilds" | "bounties"; my own list in place of the guild's killers
WV.SKULL_ICON = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"
WV.GUILD_ICON = "Interface\\Icons\\Ability_DualWield"
WV.LAST_KILLER = 600   -- /lm guerra apuntar with no name takes my last killer only within 10 minutes of that death

local function found(q, ...)
	if q == "" then return true end
	for i = 1, select("#", ...) do
		local v = select(i, ...)
		if type(v) == "string" and v:lower():find(q, 1, true) then return true end
	end
	return false
end
-- The current view's rows, searched: { kind = "killer" | "personal" | "guild", e = the list's entry }.
function WV.Visible(search)
	if WV.view == "bounties" then return ns.BountyView.Visible(search) end
	local q, out = (search or ""):lower(), {}
	if WV.view == "guilds" then
		for _, g in ipairs(War.Guilds()) do if found(q, g.n, g.nt, g.by) then out[#out + 1] = { kind = "guild", e = g } end end
	elseif WV.mine then
		for _, p in ipairs(War.Personal()) do if found(q, p.n, p.g, p.nt) then out[#out + 1] = { kind = "personal", e = p } end end
	else
		for _, k in ipairs(War.Killers()) do if found(q, k.n, k.g, k.nt, War.Victims(k)) then out[#out + 1] = { kind = "killer", e = k } end end
	end
	return out
end
function WV.Headers()
	if WV.view == "bounties" then return ns.BountyView.Headers() end
	if WV.view == "guilds" then return { L.WAR_COL_GUILD, "", L.COL_NOTE, L.WAR_COL_BY, L.WAR_COL_SINCE } end
	if WV.mine then return { L.COL_NAME, L.WAR_COL_KILLS, L.WAR_COL_DETAILS, "", L.WAR_COL_SINCE } end
	return { L.COL_NAME, L.WAR_COL_KILLS, L.WAR_COL_DETAILS, L.WAR_COL_SEEN_WHERE, L.WAR_COL_SEEN }
end
function WV.EmptyText()
	if WV.view == "bounties" then return ns.BountyView.EmptyText() end
	if (ns.Board.search or "") ~= "" then return L.EMPTY_FILTERED end
	if WV.view == "guilds" then return L.WAR_GUILDS_EMPTY end
	return WV.mine and L.WAR_MINE_EMPTY or L.WAR_KILLERS_EMPTY
end

local function joined(...)   -- the parts that say something, " · " between them
	local out = {}
	for i = 1, select("#", ...) do local v = select(i, ...); if type(v) == "string" and v ~= "" then out[#out + 1] = v end end
	return table.concat(out, " · ")
end
local function guildTag(g) return g and ("<" .. g .. ">") or nil end
-- "Bounty: 500 gold" on a killer's or a guild's row, when there is one.
local function bounty(b) return b and string.format(L.BTY_ROW, ns.Bounty.RewardText(b)) or nil end
local function setIcon(r, tex, trim)
	r.icon:SetTexture(tex)
	if trim then r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) else r.icon:SetTexCoord(0, 1, 0, 1) end
	r.icon:SetDesaturated(false); r.icon:Show()
end
-- The page's rows, on Board's row widgets (icon, name, level, zone, group, xph).
function WV.Fill(rows, list)
	if WV.view == "bounties" then return ns.BountyView.Fill(rows, list) end
	local B = ns.Board
	for i, r in ipairs(rows) do
		B.ClearRow(r)
		local item = list[i]
		r.button.warEntry = item
		if item then
			local e = item.e
			for _, col in ipairs({ r.name, r.level, r.zone, r.group, r.xph }) do col:SetTextColor(ns.Skin.Ink(1, 1, 1)) end
			if item.kind == "guild" then
				setIcon(r, WV.GUILD_ICON, true)
				r.name:SetText(e.n); r.name:SetTextColor(1, 0.35, 0.3)
				r.zone:SetText(joined(bounty(ns.Bounty.For(nil, e.n)), e.nt))
				r.group:SetText(e.by or "")
				r.xph:SetText(date("%d/%m/%Y", e.v))
			else
				if e.c then B.SetClassIcon(r.icon, e.c); r.icon:SetDesaturated(false) end
				if not e.c or not r.icon:IsShown() then setIcon(r, WV.SKULL_ICON, false) end   -- no class, or one the client has no icon for
				r.name:SetText(e.n)
				if e.c then r.name:SetTextColor(B.ClassColor(e.c)) end
				r.level:SetText(string.format("%d", e.k)); r.level:SetTextColor(1, 0.35, 0.3)
				if item.kind == "killer" then
					r.zone:SetText(joined(bounty(ns.Bounty.For(e.n, e.g)), guildTag(e.g), string.format(L.WAR_BY, War.Victims(e)), e.nt))
					local at, zone = War.LastSeen(e.n)
					r.group:SetText(zone or e.z or "")
					r.xph:SetText(at and ns.Journal.Short(math.max(0, time() - at)) or date("%d/%m", e.v))
				else
					r.zone:SetText(joined(guildTag(e.g), e.nt))
					r.xph:SetText(e.at and date("%d/%m/%Y", e.at) or "")
				end
			end
			r.button:Show(); B.RowBg(r, i, false)
		end
	end
end

-- The tab's buttons, on the book's bottom strip: the view (right), "My list" (left of it), add / declare (left).
function WV.Build(f)
	local W = ns.Widgets
	local view = ns.Skin.Button(f)
	view:SetSize(170, 20); view:SetPoint("BOTTOMRIGHT", -12, 3)
	view:SetScript("OnClick", function(self)
		W.PickMenu(self, L.BTN_VIEW_TITLE, { { value = "killers", label = L.WAR_VIEW_KILLERS }, { value = "guilds", label = L.WAR_VIEW_GUILDS }, { value = "bounties", label = L.BTY_VIEW } }, WV.view,
			function(v) WV.view = v; ns.Board.warPage = 1; ns.Board.Refresh() end)
	end)
	local mine = ns.Skin.Button(f)
	mine:SetSize(130, 20); mine:SetPoint("RIGHT", view, "LEFT", -6, 0)
	mine:SetScript("OnClick", function(self)
		if WV.view == "bounties" then ns.BountyView.PickSub(self); return end   -- there: which of its lists
		WV.mine = not WV.mine; ns.Board.warPage = 1; ns.Board.Refresh()
	end)
	local add = ns.Skin.Button(f)
	add:SetSize(140, 20); add:SetPoint("BOTTOMLEFT", 12, 3)
	add:SetScript("OnClick", function()
		if WV.view == "bounties" then ns.BountyView.AskPost() elseif WV.view == "guilds" then WV.AskDeclare() else WV.AskAdd() end
	end)
	view:Hide(); mine:Hide(); add:Hide()
	WV.viewButton, WV.mineButton, WV.addButton = view, mine, add
end
function WV.RefreshButtons(shown)
	if not WV.viewButton then return end
	local guilds, bounties = WV.view == "guilds", WV.view == "bounties"
	WV.viewButton:SetShown(shown)
	WV.viewButton:SetText(string.format(L.BTN_VIEW_FMT, bounties and L.BTY_VIEW or guilds and L.WAR_VIEW_GUILDS or L.WAR_VIEW_KILLERS))
	WV.mineButton:SetShown(shown and not guilds)
	WV.mineButton:SetText(bounties and string.format(L.BTN_SHOW_FMT, ns.BountyView.SubLabel()) or WV.mine and L.WAR_GUILD_LIST or L.WAR_MY_LIST)
	WV.addButton:SetShown(shown and ((not guilds and not bounties) or War.CanDeclare()))
	WV.addButton:SetText(bounties and L.BTY_POST_NEW or guilds and L.WAR_DECLARE or L.WAR_ADD)
end

-- A row's tooltip: each victim's deaths, the guild, the whole note.
function WV.Tooltip(owner, item)
	if WV.view == "bounties" then return ns.BountyView.Tooltip(owner, item) end
	local e = item.e
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:AddLine(e.n, 1, 0.82, 0)
	for _, b in ipairs(item.kind == "killer" and e.by or {}) do GameTooltip:AddLine(string.format(L.WAR_TT_VICTIM, b.name, b.k), 1, 1, 1) end
	if e.g then GameTooltip:AddLine(guildTag(e.g), 0.8, 0.8, 0.8) end
	if e.nt then GameTooltip:AddLine(e.nt, 1, 1, 1, true) end
	GameTooltip:Show()
end

-- A row's click: what can be done with it (each entry from a click).
function WV.Click(item, owner)
	if WV.view == "bounties" then return ns.BountyView.Click(item, owner) end
	local e = item.e
	local b = item.kind == "guild" and ns.Bounty.For(nil, e.n) or (item.kind == "killer" and ns.Bounty.For(e.n, e.g)) or nil
	if item.kind == "guild" and not War.CanDeclare() and not b then return end   -- a member can do nothing with a war: no empty menu
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:CreateTitle(e.n)
		if b then root:CreateButton(L.BTY_MENU_POSTER, function() ns.WantedPoster.Show(b.id) end) end
		if not b and War.CanDeclare() and item.kind ~= "personal" then   -- officers: a bounty on a killer or a guild at war
			root:CreateButton(L.BTY_MENU_POST, function() ns.BountyView.AskPost({ t = item.kind == "guild" and "g" or "p", n = e.n }) end)
		end
		if item.kind == "killer" then
			root:CreateButton(L.WAR_MENU_TO_MINE, function() if War.AddPersonal(e.n, { c = e.c, g = e.g, nt = e.nt }) then ns.Say(L.WAR_ADDED_MINE, e.n) end end)
			if War.MayRemove(e) then   -- an officer's takes every victim's record, and says so
				root:CreateButton(War.CanDeclare() and L.WAR_MENU_REMOVE_ALL or L.WAR_MENU_REMOVE, function() ns.Say(L.WAR_REMOVED, e.n, War.RemoveKiller(e.n)) end)
			end
		elseif item.kind == "personal" then
			root:CreateButton(L.WAR_MENU_TO_GUILD, function() if War.AddKiller(e.n, { c = e.c, g = e.g, nt = e.nt, k = e.k }) then ns.Say(L.WAR_ADDED_GUILD, e.n) end end)
			root:CreateButton(L.WAR_MENU_REMOVE_MINE, function() if War.RemovePersonal(e.n) then ns.Say(L.WAR_REMOVED_MINE, e.n) end end)
		elseif War.CanDeclare() then
			root:CreateButton(L.WAR_MENU_RETIRE, function() if War.Retire(e.n) then ns.Say(L.WAR_RETIRED, e.n) end end)
		end
	end)
end

-- "Name, note": the text before the first comma, and what follows it (raw: each caller cleans its own way).
function WV.SplitNote(text)
	text = tostring(text or "")
	local name, note = text:match("^([^,]*),(.*)$")
	return name or text, note
end
local function boxText(dialog)
	local eb = dialog and (dialog.GetEditBox and dialog:GetEditBox() or dialog.EditBox)
	return eb and eb:GetText() or ""
end
-- Longer than a record keeps (War.Clean cuts it): said once the record is written.
local function long(text, max) text = strtrim(tostring(text or "")); return #text > max end
local function sayCut(cut) if cut then ns.Say(L.WAR_CUT) end end
-- The boxes: Enter does what the first button does and closes; Esc closes.
local function onEnter(accept) return function(self) local dialog = self:GetParent(); accept(dialog); dialog:Hide() end end
local function onEscape(self) self:GetParent():Hide() end
-- My target, when it is a player who could be an enemy: { n, c, g }, or nil.
function WV.Target()
	if not War.UnitIsPlayer("target") then return nil end
	local name = War.UnitName("target")
	if not name or ns.Same(name, ns.Me()) or ns.Roster.IsGuildmate(name) then return nil end
	return { n = name, c = War.UnitClass("target"), g = War.UnitGuild("target") }
end

-- "Add killer": a name and a note, to my list (first button) or the guild's (third), my target written in already
-- (its class and guild come along while the name is still its name).
local function addFromBox(dialog, guild)
	local raw, note = WV.SplitNote(boxText(dialog))
	local name, info, t = War.CleanName(raw), { nt = note }, WV.addTarget
	if t and War.SameName(name, t.n) then name, info.c, info.g = t.n, t.c, t.g end
	local ok
	if guild then
		ok = War.AddKiller(name, info)
		if ok then ns.Say(L.WAR_ADDED_GUILD, name) end
	else
		ok = War.AddPersonal(name, info)
		if ok then ns.Say(L.WAR_ADDED_MINE, name) end
	end
	if ok then sayCut(long(raw, War.NAME) or long(note, War.NOTE)) end
end
function WV.AskAdd()
	StaticPopupDialogs.LEVELMATES_WAR_ADD = StaticPopupDialogs.LEVELMATES_WAR_ADD or {
		text = L.WAR_ADD_PROMPT, button1 = L.WAR_TO_MINE, button2 = CANCEL, button3 = L.WAR_TO_GUILD,
		hasEditBox = true, maxLetters = War.NAME + War.NOTE + 2, maxBytes = War.NAME + War.NOTE + 3, timeout = 0, whileDead = true, hideOnEscape = true,
		OnAccept = function(self) addFromBox(self, false) end,
		OnAlt = function(self) addFromBox(self, true) end,
		EditBoxOnEnterPressed = onEnter(function(dialog) addFromBox(dialog, false) end),
		EditBoxOnEscapePressed = onEscape,
	}
	WV.addTarget = WV.Target()
	local dialog = StaticPopup_Show("LEVELMATES_WAR_ADD")
	local eb = dialog and (dialog.GetEditBox and dialog:GetEditBox() or dialog.EditBox)
	if eb and WV.addTarget then eb:SetText(WV.addTarget.n) end
end

-- "Declare war" (officers): a guild and a note.
function WV.DeclareFromBox(dialog)
	local name, note = WV.SplitNote(boxText(dialog))
	if War.Declare(name, note) then
		ns.Say(L.WAR_DECLARED, War.Clean(name, War.NAME))
		sayCut(long(name, War.NAME) or long(note, War.NOTE))
	end
end
function WV.AskDeclare()
	if not War.CanDeclare() then ns.Say(L.WAR_NOT_OFFICER); return end
	StaticPopupDialogs.LEVELMATES_WAR_DECLARE = StaticPopupDialogs.LEVELMATES_WAR_DECLARE or {
		text = L.WAR_DECLARE_PROMPT, button1 = L.WAR_DECLARE, button2 = CANCEL,
		hasEditBox = true, maxLetters = War.NAME + War.NOTE + 2, maxBytes = War.NAME + War.NOTE + 3, timeout = 0, whileDead = true, hideOnEscape = true,
		OnAccept = function(self) WV.DeclareFromBox(self) end,
		EditBoxOnEnterPressed = onEnter(function(dialog) WV.DeclareFromBox(dialog) end),
		EditBoxOnEscapePressed = onEscape,
	}
	StaticPopup_Show("LEVELMATES_WAR_DECLARE")
end

-- After a death to a player (WarDeath): "X killed you. Where do you add them?" My list, No, the guild's list, with an
-- optional note. Either list counts this death.
local function addFromDeath(dialog, guild)
	local k = dialog and dialog.data or WV.pendingDeath
	if not k then return end
	local note = boxText(dialog)
	local info = { c = k.c, g = k.g, nt = note, kill = true }
	local ok
	if guild then
		ok = War.AddKiller(k.n, info)
		if ok then ns.Say(L.WAR_ADDED_GUILD, k.n) end
	else
		ok = War.AddPersonal(k.n, info)
		if ok then ns.Say(L.WAR_ADDED_MINE, k.n) end
	end
	if ok then sayCut(long(note, War.NOTE)) end
end
function WV.AskDeath(killer)
	if type(killer) ~= "table" or not killer.n then return end
	StaticPopupDialogs.LEVELMATES_WAR_DEATH = StaticPopupDialogs.LEVELMATES_WAR_DEATH or {
		text = L.WAR_DEATH_ASK, button1 = L.WAR_TO_MINE, button2 = L.WAR_NO, button3 = L.WAR_TO_GUILD,
		hasEditBox = true, maxLetters = War.NOTE, maxBytes = War.NOTE + 1, timeout = 0, whileDead = true, hideOnEscape = true,
		OnAccept = function(self) addFromDeath(self, false) end,
		OnAlt = function(self) addFromDeath(self, true) end,
		OnCancel = function() WV.pendingDeath = nil end,   -- No: nothing
		OnHide = function() WV.pendingDeath = nil end,     -- closed, whichever way
		EditBoxOnEnterPressed = onEnter(function(dialog) addFromDeath(dialog, false) end),
		EditBoxOnEscapePressed = onEscape,
	}
	local dialog = StaticPopup_Show("LEVELMATES_WAR_DEATH", killer.n, nil, killer)
	WV.pendingDeath = killer   -- after the show: a box replaced by this one clears it on hiding
	if dialog then dialog.data = killer end
end
ns.On("LM_WAR_KILLED_BY", WV.AskDeath)

-- A change in the lists (or a sighting) redraws the tab while it is open, once per half second at most.
ns.OnRedraw("war", function() local B = ns.Board; return B.frame ~= nil and B.frame:IsShown() and B.tab == "war" end, function() ns.Board.Refresh() end)
ns.On("LM_WAR_CHANGED", function() ns.Dirty("war") end)
ns.On("LM_BOUNTY_CHANGED", function() ns.Dirty("war") end)
-- /lm guerra: the tab; /lm guerra apuntar [hermandad] [name][, note]: that name, else my target, else my last killer,
-- to my list (to the guild's with "hermandad"); /lm guerra quitar <name>. English: /lm war, add [guild], remove.
function WV.Slash(rest)
	local verb, args = strtrim(rest or ""):match("^(%S*)%s*(.-)$")
	verb = (verb or ""):lower()
	if verb == "" then ns.Board.ShowTab("war"); return end
	if verb == "apuntar" or verb == "add" then
		local first, more = args:match("^(%S+)%s*(.-)$")
		local guild = first ~= nil and (first:lower() == "hermandad" or first:lower() == "guild")
		if guild then args = more end
		local raw, note = WV.SplitNote(args)
		local info = { nt = note }
		local name, t = War.CleanName(raw), WV.Target()
		if name and t and War.SameName(name, t.n) then name, info.c, info.g = t.n, t.c, t.g   -- typed my target's name
		elseif not name then
			if t then name, info.c, info.g = t.n, t.c, t.g else name = ns.WarDeath.Last(WV.LAST_KILLER) end
		end
		if not name then WV.AskAdd(); return end   -- nobody to add: the box asks a name
		if guild then
			if War.AddKiller(name, info) then ns.Say(L.WAR_ADDED_GUILD, name) end
		elseif War.AddPersonal(name, info) then ns.Say(L.WAR_ADDED_MINE, name) end
		return
	end
	if verb == "quitar" or verb == "remove" then
		local name = War.CleanName(args)
		if not name then ns.Say(L.WAR_CMD_USAGE); return end
		local names = War.Matches(name)   -- a first name only when it names one player
		if #names > 1 then ns.Say(L.WAR_WHICH, name, table.concat(names, ", ")); return end
		if #names == 0 then ns.Say(L.WAR_NOT_FOUND, name); return end
		name = names[1]
		local mine = War.RemovePersonal(name)
		local n = War.RemoveKiller(name) + (mine and 1 or 0)
		if n > 0 then ns.Say(L.WAR_REMOVED, name, n) else ns.Say(L.WAR_NOT_FOUND, name) end
		return
	end
	ns.Say(L.WAR_CMD_USAGE)
end
ns.Slash("guerra", WV.Slash); ns.Slash("war", WV.Slash)
