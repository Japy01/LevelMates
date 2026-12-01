-- BountyView.lua: Guild > War > Bounties (spec 2026-12-01-levelmates-war-list-design, decisions 7-10). Four lists
-- under one view: the active bounties, the claims (officers decide them; a member sees their own), the gold owed and
-- the hunters. WarView hands its rows, headers, clicks and tooltips here while its view is "bounties".
local _, ns = ...
local BV = {}
ns.BountyView = BV
local L, BT, War, WP = ns.L, ns.Bounty, ns.War, ns.WantedPoster
BV.sub = "active"   -- "active" | "claims" | "owed" | "hunters"
BV.SUBS = { "active", "claims", "owed", "hunters" }
local SUB_LABEL = { active = "BTY_SUB_ACTIVE", claims = "BTY_SUB_CLAIMS", owed = "BTY_SUB_OWED", hunters = "BTY_SUB_HUNTERS" }
local I = "Interface\\Icons\\"
BV.ICONS = { claim = I .. "INV_Misc_Bone_HumanSkull_01", owed = I .. "INV_Misc_Coin_01", hunter = I .. "Ability_Hunter_SniperShot" }
function BV.SubLabel(sub) return L[SUB_LABEL[sub or BV.sub]] end

local function found(q, ...)
	if q == "" then return true end
	for i = 1, select("#", ...) do
		local v = select(i, ...)
		if type(v) == "string" and v:lower():find(q, 1, true) then return true end
	end
	return false
end
-- The rows of the list shown, searched: { kind = "bounty" | "claim" | "owed" | "hunter", e = its entry }.
function BV.Visible(search)
	local q, out, boss = (search or ""):lower(), {}, BT.CanPost()
	if BV.sub == "active" then
		for _, b in ipairs(BT.List()) do if found(q, b.n, b.nt, b.by) then out[#out + 1] = { kind = "bounty", e = b } end end
	elseif BV.sub == "claims" then   -- waiting first, then the decided ones; a member sees their own
		local waiting, decided = {}, {}
		for _, c in ipairs(BT.Claims()) do
			if (boss or c.hunter == ns.Me()) and found(q, c.hunter, c.n, c.z) then table.insert(c.s and decided or waiting, { kind = "claim", e = c }) end
		end
		for _, x in ipairs(decided) do waiting[#waiting + 1] = x end
		out = waiting
	elseif BV.sub == "owed" then
		for _, o in ipairs(BT.Owed()) do if found(q, o.k, o.n, o.by) then out[#out + 1] = { kind = "owed", e = o } end end
	else
		for _, h in ipairs(BT.Hunters()) do if found(q, h.name) then out[#out + 1] = { kind = "hunter", e = h } end end
	end
	return out
end
function BV.Headers()
	if BV.sub == "claims" then return { L.BTY_COL_HUNTER, "", L.BTY_COL_KILL, L.BTY_COL_STATE, L.BTY_COL_WHEN } end
	if BV.sub == "owed" then return { L.BTY_COL_HUNTER, "", L.BTY_COL_OWED, L.BTY_COL_ACCEPTED_BY, L.BTY_COL_WHEN } end
	if BV.sub == "hunters" then return { L.BTY_COL_HUNTER, L.BTY_COL_WEEK, "", L.BTY_COL_TOTAL, "" } end
	return { L.BTY_COL_TARGET, L.WAR_COL_KILLS, L.BTY_COL_REWARD, L.BTY_COL_BY, L.BTY_COL_UNTIL }
end
function BV.EmptyText()
	if (ns.Board.search or "") ~= "" then return L.EMPTY_FILTERED end
	if BV.sub == "claims" then return L.BTY_CLAIMS_EMPTY end
	if BV.sub == "owed" then return L.BTY_OWED_EMPTY end
	if BV.sub == "hunters" then return L.BTY_HUNTERS_EMPTY end
	return BT.CanPost() and L.BTY_EMPTY_OFFICER or L.BTY_EMPTY
end

local function joined(...)
	local out = {}
	for i = 1, select("#", ...) do local v = select(i, ...); if type(v) == "string" and v ~= "" then out[#out + 1] = v end end
	return table.concat(out, " · ")
end
local function setIcon(r, tex, trim)
	r.icon:SetTexture(tex)
	if trim then r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) else r.icon:SetTexCoord(0, 1, 0, 1) end
	r.icon:SetDesaturated(false); r.icon:Show()
end
function BV.State(c)
	if c.s == "ok" then   -- an officer who accepted their own claim: said so (display only)
		local text = (c.go or 0) > 0 and c.pd ~= 1 and L.BTY_STATE_OWED or L.BTY_STATE_OK
		if c.by and c.hunter and ns.Same(c.by, c.hunter) then text = text .. L.BTY_SELF end
		return text
	end
	if c.s == "no" then return L.BTY_STATE_NO end
	return L.BTY_STATE_WAITING
end
-- The page's rows, on Board's row widgets (icon, name, level, zone, group, xph).
function BV.Fill(rows, list)
	local B = ns.Board
	for i, r in ipairs(rows) do
		B.ClearRow(r)
		local item = list[i]
		r.button.warEntry = item
		if item then
			local e = item.e
			for _, col in ipairs({ r.name, r.level, r.zone, r.group, r.xph }) do col:SetTextColor(ns.Skin.Ink(1, 1, 1)) end
			if item.kind == "bounty" then
				local facts = WP.Facts(e)
				if e.t == "g" then setIcon(r, WP.SWORDS, true)
				else
					if facts.class then B.SetClassIcon(r.icon, facts.class); r.icon:SetDesaturated(false) end
					if not facts.class or not r.icon:IsShown() then setIcon(r, WP.SKULL, false) end
				end
				r.name:SetText(e.t == "g" and ("<" .. e.n .. ">") or e.n); r.name:SetTextColor(1, 0.35, 0.3)
				r.level:SetText(facts.kills and string.format("%d", facts.kills) or "")
				r.zone:SetText(joined(BT.RewardText(e), BT.TermsText(e), e.nt))
				r.group:SetText(e.by or "")
				r.xph:SetText(BT.NoDate(e) and L.BTY_NO_DATE_SHORT or date("%d/%m", e.e))
			elseif item.kind == "claim" then
				setIcon(r, BV.ICONS.claim, true)
				r.name:SetText(e.hunter)
				r.zone:SetText(joined(e.n, e.z))
				r.group:SetText(BV.State(e))
				r.xph:SetText(ns.Journal.Short(math.max(0, time() - e.at)))
			elseif item.kind == "owed" then
				setIcon(r, BV.ICONS.owed, true)
				r.name:SetText(e.k)
				r.zone:SetText(string.format(L.BTY_OWED_ROW, string.format(L.BTY_GOLD, e.go), e.n))
				r.group:SetText(e.by or "")
				r.xph:SetText(date("%d/%m", e.at))
			else
				setIcon(r, BV.ICONS.hunter, true)
				r.name:SetText(e.name)
				r.level:SetText(string.format("%d", e.week))
				r.group:SetText(string.format("%d", e.total))
			end
			r.button:Show(); B.RowBg(r, i, false)
		end
	end
end

-- A row's tooltip.
function BV.Tooltip(owner, item)
	local e = item.e
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	if item.kind == "bounty" then
		GameTooltip:AddLine(e.n, 1, 0.82, 0)
		GameTooltip:AddLine(string.format(L.BTY_REWARD, BT.RewardText(e)), 1, 1, 1)
		GameTooltip:AddLine(BT.TermsText(e) .. " · " .. BT.UntilText(e), 1, 1, 1)
		if e.nt then GameTooltip:AddLine(e.nt, 1, 1, 1, true) end
		GameTooltip:AddLine(string.format(L.BTY_POSTED_BY, e.by), 0.8, 0.8, 0.8)
	elseif item.kind == "claim" then
		GameTooltip:AddLine(e.hunter, 1, 0.82, 0)
		GameTooltip:AddLine(joined(e.n, e.z, date("%d/%m %H:%M", e.at)), 1, 1, 1)
		GameTooltip:AddLine(BV.State(e) .. (e.by and (" · " .. e.by) or ""), 0.8, 0.8, 0.8)
	elseif item.kind == "owed" then
		GameTooltip:AddLine(e.k, 1, 0.82, 0)
		GameTooltip:AddLine(string.format(L.BTY_OWED_ROW, string.format(L.BTY_GOLD, e.go), e.n), 1, 1, 1)
	else
		GameTooltip:AddLine(e.name, 1, 0.82, 0)
		GameTooltip:AddLine(string.format(L.BTY_TT_HUNTER, e.week, e.total), 1, 1, 1)
	end
	GameTooltip:Show()
end

-- After an officer accepts: say it in guild chat (first button) or in Discord (third), from the click.
function BV.AskAnnounce(claimId)
	local d = BT.Decision(claimId)
	if not d then return end
	StaticPopupDialogs.LEVELMATES_BOUNTY_ANNOUNCE = StaticPopupDialogs.LEVELMATES_BOUNTY_ANNOUNCE or {
		text = L.BTY_ANNOUNCE_ASK, button1 = L.BTY_TO_CHAT, button2 = L.WAR_NO, button3 = L.BTY_TO_DISCORD, timeout = 0, whileDead = true, hideOnEscape = true,
		OnAccept = function(_, id) WP.AnnounceClaim(id, "chat") end,
		OnAlt = function(_, id) WP.AnnounceClaim(id, "discord") end,
	}
	StaticPopup_Show("LEVELMATES_BOUNTY_ANNOUNCE", d.k, BT.RewardText(d), claimId)
end
-- An officer withdraws a bounty: just that (first button), or also says it in Discord (third).
function BV.AskWithdraw(b)
	StaticPopupDialogs.LEVELMATES_BOUNTY_WITHDRAW = StaticPopupDialogs.LEVELMATES_BOUNTY_WITHDRAW or {
		text = L.BTY_WITHDRAW_ASK, button1 = L.BTY_WITHDRAW, button2 = CANCEL, button3 = L.BTY_WITHDRAW_DISCORD, timeout = 0, whileDead = true, hideOnEscape = true,
		OnAccept = function(_, id) if BT.Withdraw(id) then ns.Say(L.BTY_WITHDRAWN) end end,
		OnAlt = function(_, id) if WP.WithdrawToDiscord(id) then ns.Say(L.BTY_WITHDRAWN) end end,
	}
	StaticPopup_Show("LEVELMATES_BOUNTY_WITHDRAW", b.n, nil, b.id)
end
-- A row's click: what can be done with it (each entry from a click).
function BV.Click(item, owner)
	local e, boss = item.e, BT.CanPost()
	if item.kind == "hunter" then return end
	if (item.kind == "owed" and not boss) or (item.kind == "claim" and (e.s == "no" or (not boss and (e.s or e.hunter ~= ns.Me())))) then return end   -- nothing to do: no empty menu
	MenuUtil.CreateContextMenu(owner, function(_, root)
		if item.kind == "bounty" then
			root:CreateTitle(e.n)
			root:CreateButton(L.BTY_MENU_POSTER, function() WP.Show(e.id) end)
			local kill = BT.KillFor(e.id)
			if kill then root:CreateButton(string.format(L.BTY_MENU_CLAIM, kill.n), function() BT.Claim(kill) end) end
			if boss then
				root:CreateButton(L.BTY_TO_CHAT, function() WP.AnnounceBounty(e.id, "chat") end)
				root:CreateButton(L.BTY_TO_DISCORD, function() WP.AnnounceBounty(e.id, "discord") end)
				root:CreateButton(L.BTY_WITHDRAW, function() BV.AskWithdraw(e) end)
			end
		elseif item.kind == "claim" then
			root:CreateTitle(e.hunter .. " · " .. e.n)
			if boss and not e.s then
				root:CreateButton(L.BTY_ACCEPT, function() if BT.Accept(e.id) then BV.AskAnnounce(e.id) end end)
				root:CreateButton(L.BTY_REJECT, function() if BT.Reject(e.id) then ns.Say(L.BTY_REJECTED, e.hunter) end end)
			elseif boss and e.s == "ok" then
				root:CreateButton(L.BTY_TO_CHAT, function() WP.AnnounceClaim(e.id, "chat") end)
				root:CreateButton(L.BTY_TO_DISCORD, function() WP.AnnounceClaim(e.id, "discord") end)
			end
			if not e.s and e.hunter == ns.Me() then root:CreateButton(L.BTY_UNCLAIM, function() BT.Unclaim(e.id) end) end
		else
			root:CreateTitle(e.k)
			root:CreateButton(string.format(L.BTY_MENU_PAID, string.format(L.BTY_GOLD, e.go)), function() if BT.MarkPaid(e.id) then ns.Say(L.BTY_PAID, e.k) end end)
		end
	end)
end
-- The view's own picker (on WarView's "My list" button): which of the four lists.
function BV.PickSub(owner)
	local options = {}
	for _, sub in ipairs(BV.SUBS) do options[#options + 1] = { value = sub, label = BV.SubLabel(sub) } end
	ns.Widgets.PickMenu(owner, L.BTN_SHOW_TITLE, options, BV.sub, function(v) BV.sub = v; ns.Board.warPage = 1; ns.Board.Refresh() end)
end

------------------------------------------------------------------ the claim box
-- My target, with a bounty, died while I was fighting (Bounty.lua): "Claim bounty" or "Not now" (then from the tab,
-- for 15 minutes).
function BV.AskClaim(kill, b)
	if type(kill) ~= "table" or type(b) ~= "table" then return end
	StaticPopupDialogs.LEVELMATES_BOUNTY_CLAIM = StaticPopupDialogs.LEVELMATES_BOUNTY_CLAIM or {
		text = L.BTY_CLAIM_ASK, button1 = L.BTY_CLAIM, button2 = L.BTY_LATER, timeout = 0, whileDead = true, hideOnEscape = true,
		OnAccept = function(_, data) BT.Claim(data) end,
	}
	StaticPopup_Show("LEVELMATES_BOUNTY_CLAIM", kill.n, BT.RewardText(b), kill)
end
ns.On("LM_BOUNTY_KILL", BV.AskClaim)
------------------------------------------------------------------ the bounty form
-- Officers: "Put a price on their head". The target (a guild killer or a guild at war, written in when it comes from
-- their row), gold and DKP, once or each head (with the daily cap), when it ends and a note.
BV.EXPIRY_LABELS = { [86400] = "BTY_EX_1D", [3 * 86400] = "BTY_EX_3D", [7 * 86400] = "BTY_EX_1W", [14 * 86400] = "BTY_EX_2W", [28 * 86400] = "BTY_EX_4W", [0] = "BTY_EX_NONE" }
local form
local function box(f, label, x, y, w, max)
	local fs = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	fs:SetPoint("TOPLEFT", x, y); fs:SetText(label)
	local eb = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
	eb:SetSize(w, 22); eb:SetPoint("TOPLEFT", x + 4, y - 16); eb:SetAutoFocus(false); eb:SetMaxLetters(max)
	eb.label = fs
	return eb
end
local function picker(f, label, x, y, w)
	local fs = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	fs:SetPoint("TOPLEFT", x, y); fs:SetText(label)
	local b = ns.Skin.Button(f)
	b:SetSize(w, 22); b:SetPoint("TOPLEFT", x, y - 16)
	return b
end
function BV.FormRefresh()
	form.kind:SetText(form.t == "g" and L.BTY_KIND_GUILD or L.BTY_KIND_PLAYER)
	form.repeats:SetText(form.rp == "each" and L.BTY_RP_EACH or L.BTY_RP_ONCE)
	form.cap:SetShown(form.rp == "each"); form.cap.label:SetShown(form.rp == "each")
	form.expiry:SetText(L[BV.EXPIRY_LABELS[form.ex]])
end
local function buildForm()
	local f = ns.Skin.Window("LevelMatesBountyForm", UIParent)
	form = f
	f:SetSize(360, 300); f:SetFrameStrata("DIALOG")
	ns.Skin.Remember(f, "bountyForm", "CENTER", 0, 80)
	tinsert(UISpecialFrames, "LevelMatesBountyForm")
	if f.TitleText then f.TitleText:SetText(L.BTY_FORM_TITLE) end
	f.kind = picker(f, L.BTY_FORM_KIND, 16, -32, 110)
	f.kind:SetScript("OnClick", function(self)
		ns.Widgets.PickMenu(self, L.BTY_FORM_KIND, { { value = "p", label = L.BTY_KIND_PLAYER }, { value = "g", label = L.BTY_KIND_GUILD } }, f.t,
			function(v) f.t = v; BV.FormRefresh() end)
	end)
	f.name = box(f, L.BTY_FORM_NAME, 136, -32, 200, War.NAME)
	f.gold = box(f, L.BTY_FORM_GOLD, 16, -80, 90, 6)
	f.dkp = box(f, L.BTY_FORM_DKP, 126, -80, 70, 5)
	f.repeats = picker(f, L.BTY_FORM_REPEAT, 16, -128, 150)
	f.repeats:SetScript("OnClick", function(self)
		ns.Widgets.PickMenu(self, L.BTY_FORM_REPEAT, { { value = "once", label = L.BTY_RP_ONCE }, { value = "each", label = L.BTY_RP_EACH } }, f.rp,
			function(v) f.rp = v; BV.FormRefresh() end)
	end)
	f.cap = box(f, L.BTY_FORM_CAP, 186, -128, 50, 2)
	f.expiry = picker(f, L.BTY_FORM_EXPIRY, 16, -176, 150)
	f.expiry:SetScript("OnClick", function(self)
		local options = {}
		for _, ex in ipairs(BT.EXPIRY) do options[#options + 1] = { value = ex, label = L[BV.EXPIRY_LABELS[ex]] } end
		ns.Widgets.PickMenu(self, L.BTY_FORM_EXPIRY, options, f.ex, function(v) f.ex = v; BV.FormRefresh() end)
	end)
	f.note = box(f, L.BTY_FORM_NOTE, 16, -224, 320, War.NOTE)
	local post = ns.Skin.Button(f)
	post:SetSize(120, 22); post:SetPoint("BOTTOM", -66, 12); post:SetText(L.BTY_POST)
	post:SetScript("OnClick", function() BV.PostFromForm() end)
	f.post = post
	local cancel = ns.Skin.Button(f)
	cancel:SetSize(120, 22); cancel:SetPoint("BOTTOM", 66, 12); cancel:SetText(CANCEL)
	cancel:SetScript("OnClick", function() f:Hide() end)
	f:Hide()
end
-- The form, empty or with a target: { t = "p" | "g", n }.
function BV.AskPost(target)
	if not BT.CanPost() then ns.Say(L.BTY_NOT_OFFICER); return end
	if not form then buildForm() end
	target = target or {}
	form.t, form.rp, form.ex = target.t == "g" and "g" or "p", "once", BT.EXPIRY_DEFAULT
	form.name:SetText(target.n or ""); form.gold:SetText(""); form.dkp:SetText(""); form.cap:SetText(tostring(BT.CAP)); form.note:SetText("")
	BV.FormRefresh()
	form:Show()
end
-- The form's "Post": the bounty goes out (its poster opens) and the form closes; a refusal says why and stays.
function BV.PostFromForm()
	local id = BT.Post({ t = form.t, n = form.name:GetText(), go = form.gold:GetText(), dk = form.dkp:GetText(), rp = form.rp,
		cap = form.cap:GetText(), ex = form.ex, nt = form.note:GetText() })
	if id then form:Hide() end
	return id
end
