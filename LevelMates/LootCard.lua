-- LootCard.lua: my answer to a live loot session (LootSession): one line per item on the corpse with what I wear in
-- that slot, and the buttons of the mode: council (BiS, main, minor, pass), dkp (a bid and pass), roll (roll and
-- pass; the roll itself is the game's own /roll from this click). What I answered stays written on the line, and
-- who got the item when the master gives it. Nothing is sent but my answer, by whisper, from a click.
local _, ns = ...
local LC = {}
ns.LootCard = LC
local L, LS, LT, SK = ns.L, ns.LootSession, ns.Loot, ns.Skin
LC.MAX = 6
local ROW_H = 50

local function build()
	local f = SK.Window("LevelMatesLootCard", UIParent)
	f:SetSize(460, 80); f:SetFrameStrata("DIALOG")
	SK.Remember(f, "lootCard", "CENTER", 0, 120)
	if UISpecialFrames then table.insert(UISpecialFrames, "LevelMatesLootCard") end
	if f.TitleText then f.TitleText:SetText(L.LC_TITLE) end
	LC.frame = f
	LC.from = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); LC.from:SetPoint("TOPLEFT", 12, -26)
	-- my points in the session's mode (EPGP's PR, the DKP balance, my SK place), one line under it
	LC.mine = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); LC.mine:SetPoint("TOPLEFT", 12, -40); LC.mine:Hide()
	f:HookScript("OnHide", function() if LC.tip then LC.tip:Hide() end end)   -- the description goes with the card
	-- shrink to the title line (the items stay, out of the way of the fight) and back
	LC.minButton = SK.Button(f)
	LC.minButton:SetSize(22, 20); LC.minButton:SetText("-")
	if f.CloseButton then LC.minButton:SetPoint("RIGHT", f.CloseButton, "LEFT", -2, 0) else LC.minButton:SetPoint("TOPRIGHT", -30, -4) end
	if LC.minButton.SetFrameLevel then LC.minButton:SetFrameLevel(((f.CloseButton and f.CloseButton.GetFrameLevel and f.CloseButton:GetFrameLevel()) or f:GetFrameLevel()) + 1) end
	LC.minButton:SetScript("OnClick", function() LC.minimized = not LC.minimized; LC.Refresh() end)
	-- pass on everything not answered yet (a click: the whispers go from it)
	LC.passRest = SK.Button(f)
	LC.passRest:SetSize(100, 20); LC.passRest:SetPoint("RIGHT", LC.minButton, "LEFT", -4, 0); LC.passRest:SetText(L.LC_PASS_REST)
	if LC.passRest.SetFrameLevel then LC.passRest:SetFrameLevel(LC.minButton:GetFrameLevel()) end
	LC.passRest:SetScript("OnClick", function() LS.PassRest(); LC.Refresh() end)
	SK.Tip(LC.passRest, L.TIP_LC_PASS_REST); SK.Tip(LC.minButton, L.TIP_LC_SHRINK, L.LC_TITLE)
	LC.rows = {}
	for i = 1, LC.MAX do
		local r = CreateFrame("Frame", nil, f)
		r:SetSize(436, ROW_H); r:SetPoint("TOPLEFT", 12, -42 - (i - 1) * (ROW_H + 4))
		r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints(); r.bg:SetColorTexture(1, 1, 1, 0.05)
		r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(28, 28); r.icon:SetPoint("TOPLEFT", 4, -4); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		r.link = CreateFrame("Button", nil, r)
		r.link:SetSize(260, 16); r.link:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 6, 0)
		r.link.text = r.link:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.link.text:SetAllPoints(); r.link.text:SetJustifyH("LEFT"); r.link.text:SetWordWrap(false)
		-- hover: the game's tooltip, unless the card's own already shows the description; click: the card's shows this one
		r.link:SetScript("OnEnter", function(self) if GameTooltip and r.itemLink and not LC.TipOn() then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetHyperlink(r.itemLink); GameTooltip:Show() end end)   -- the row's link (it was read off the button, which never had one)
		r.link:SetScript("OnLeave", function() if GameTooltip and not LC.TipOn() then GameTooltip:Hide() end end)
		r.link:SetScript("OnClick", function() if r.item then LC.tipItem = r.item; LC.ShowTip() end end)
		-- under the item, below the buttons: unusable (red), its level and slot, what I wear there, who reserved it
		r.worn = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.worn:SetPoint("TOPLEFT", r.link, "BOTTOMLEFT", 0, -2); r.worn:SetWidth(390); r.worn:SetJustifyH("LEFT"); r.worn:SetWordWrap(false)
		r.status = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); r.status:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 6, -14); r.status:SetWidth(300); r.status:SetJustifyH("LEFT")
		-- the buttons, right: made for every mode, shown by the mode
		local function btn(text, w) local b = SK.Button(r); b:SetSize(w, 18); b:SetText(text); b:Hide(); return b end
		r.bis, r.main, r.minor = btn(L.LC_BIS, 40), btn(L.LC_MAIN, 64), btn(L.LC_MINOR, 70)
		r.os, r.tm = btn(L.LC_OS, 60), btn(L.LC_TM, 60)
		r.pass = btn(L.LC_PASS, 50)
		r.pass:SetPoint("TOPRIGHT", -4, -4)
		r.tm:SetPoint("RIGHT", r.pass, "LEFT", -4, 0); r.os:SetPoint("RIGHT", r.tm, "LEFT", -4, 0)
		r.minor:SetPoint("RIGHT", r.os, "LEFT", -4, 0); r.main:SetPoint("RIGHT", r.minor, "LEFT", -4, 0); r.bis:SetPoint("RIGHT", r.main, "LEFT", -4, 0)
		r.os:SetScript("OnClick", function() LC.Answer(r, "os") end)
		r.tm:SetScript("OnClick", function() LC.Answer(r, "tm") end)
		r.bidBox = CreateFrame("EditBox", nil, r, "InputBoxTemplate")
		r.bidBox:SetSize(44, 18); r.bidBox:SetAutoFocus(false); r.bidBox:SetMaxLetters(5); r.bidBox:Hide()
		if r.bidBox.SetNumeric then r.bidBox:SetNumeric(true) end
		r.bid = btn(L.LC_BID, 54); r.bid:SetPoint("RIGHT", r.pass, "LEFT", -4, 0); r.bidBox:SetPoint("RIGHT", r.bid, "LEFT", -4, 0)
		r.withdraw = btn(L.LC_WITHDRAW, 90); r.withdraw:SetPoint("RIGHT", r.pass, "LEFT", -4, 0)
		r.withdraw:SetScript("OnClick", function() if r.item then LS.Withdraw(r.item) end end)
		r.roll25 = btn(string.format(L.LC_ROLL_N, 25), 56); r.roll25:SetPoint("RIGHT", r.pass, "LEFT", -4, 0)
		r.roll50 = btn(string.format(L.LC_ROLL_N, 50), 56); r.roll50:SetPoint("RIGHT", r.roll25, "LEFT", -4, 0)
		r.roll100 = btn(string.format(L.LC_ROLL_N, 100), 60); r.roll100:SetPoint("RIGHT", r.roll50, "LEFT", -4, 0)
		r.bis:SetScript("OnClick", function() LC.Answer(r, "bis") end)
		r.main:SetScript("OnClick", function() LC.Answer(r, "main") end)
		r.minor:SetScript("OnClick", function() LC.Answer(r, "minor") end)
		r.pass:SetScript("OnClick", function() LC.Answer(r, "pass") end)
		r.bid:SetScript("OnClick", function() LC.Answer(r, "bid", tonumber(r.bidBox:GetText())) end)
		r.roll100:SetScript("OnClick", function() if r.item then LS.StartRoll(r.item, 100) end end)
		r.srRoll = btn(string.format(L.SRP_BTN_ROLL, 0), 90); r.srRoll:SetPoint("RIGHT", r.pass, "LEFT", -4, 0)
		r.srRoll:SetScript("OnClick", function() LC.SrRoll(r) end)
		r.roll50:SetScript("OnClick", function() if r.item then LS.StartRoll(r.item, 50) end end)
		r.roll25:SetScript("OnClick", function() if r.item then LS.StartRoll(r.item, 25) end end)
		for key, tip in pairs({ bis = "TIP_LC_BIS", main = "TIP_LC_MAIN", minor = "TIP_LC_MINOR", os = "TIP_LC_OS", tm = "TIP_LC_TM", pass = "TIP_LC_PASS", bid = "TIP_LC_BID", roll100 = "TIP_LC_ROLL", roll50 = "TIP_LC_ROLL", roll25 = "TIP_LC_ROLL", withdraw = "TIP_LC_WITHDRAW", srRoll = "TIP_SRP_ROLL" }) do SK.Tip(r[key], L[tip]) end
		r:Hide()
		LC.rows[i] = r
	end
end
function LC.Rows()
	local out = {}
	for _, r in ipairs(LC.rows or {}) do if r:IsShown() then out[#out + 1] = r end end
	return out
end

function LC.Answer(r, kind, v)
	-- the item now: the answer refreshes the card, answered items move down, and r may then hold another one
	local item = r.item
	if not item then return end
	local ok, why = LS.Answer(item, kind, v)
	local o = LS.offer
	if ok and o and o.mode == "dkpfix" and (kind == "main" or kind == "os") and ns.DkpRules.UnpackSession(o.minBid) == "roll"
		and not LS.HasRolled(item) then
		LS.StartRoll(item, 100, kind)   -- a roll decides: the game's /roll 100 (once an item), its number goes after the answer
	end
	if ok then LC.Refresh()
	elseif why == "min" then r.status:SetText(string.format(L.LS_MIN_BID, LS.offer and LS.offer.minBid or 0)) end   -- said on the line too
end

-- SR+ (spec 2026-12-07, block 3): my roll for an item I reserved, the game's /roll 100; once an item: rolled before
-- (and passed since), the same roll goes again, never a new one.
function LC.SrRoll(r)
	local item, o = r.item, LS.offer
	if not (item and o) then return end
	local kept = o.rolls and o.rolls[item] and o.rolls[item][ns.Me()]
	if kept then LS.Answer(item, "roll", kept.v, nil, kept.m)
	elseif not LS.RollPending(item) then LS.StartRoll(item, 100) end
	LC.Refresh()
end

------------------------------------------------------------------ the item's description (0.12.1)
-- A tooltip of the card's own (hovering elsewhere hides GameTooltip, not this one), beside the card on its left, at
-- 95%, with the two compare tooltips where the client has them; for the item clicked last, else the first still to
-- answer. A personal option (on by default); off, the description shows on hover only, as before.
function LC.TipOn() return ns.db ~= nil and ns.db.settings.lootCardTip ~= false end
local function tipFrame()
	if LC.tip then return LC.tip end
	local ok, t = pcall(CreateFrame, "GameTooltip", "LevelMatesLootCardTip", UIParent, "GameTooltipTemplate")
	if not ok or not t then return nil end
	t:SetScale(0.95)
	if t.SetFrameStrata then t:SetFrameStrata("DIALOG") end
	pcall(function()   -- the compare tooltips: the client's own templates, when it has them
		t.shoppingTooltips = { CreateFrame("GameTooltip", "LevelMatesLootCardTipShop1", t, "ShoppingTooltipTemplate"), CreateFrame("GameTooltip", "LevelMatesLootCardTipShop2", t, "ShoppingTooltipTemplate") }
	end)
	LC.tip = t
	return t
end
local function hideTip() if LC.tip then LC.tip:Hide(); for _, s in ipairs(LC.tip.shoppingTooltips or {}) do s:Hide() end end end
function LC.ShowTip()
	local o, f = LS.offer, LC.frame
	if not (o and f and f:IsShown() and not LC.minimized and LC.TipOn()) then hideTip(); return end
	local item
	for _, r in ipairs(LC.Rows()) do if r.item == LC.tipItem then item = r.item end end   -- the one clicked, while on the card
	if not item then
		LC.tipItem = nil
		for _, r in ipairs(LC.Rows()) do if not item and not o.given[r.item] and not o.mine[r.item] then item = r.item end end
	end
	if not item then hideTip(); return end
	local t = tipFrame()
	if not t then return end
	for _, s in ipairs(t.shoppingTooltips or {}) do s:Hide() end   -- the last item's comparison goes before the new one
	local _, link = ns.ItemInfo(item)
	t:SetOwner(f, "ANCHOR_NONE"); t:ClearAllPoints(); t:SetPoint("TOPRIGHT", f, "TOPLEFT", -4, 0)
	t:SetHyperlink(link or ("item:" .. item))
	t:Show()
	if t.shoppingTooltips and GameTooltip_ShowCompareItem then pcall(GameTooltip_ShowCompareItem, t) end
end
-- Can I use the item: false when the client's tooltip has a red line (a class, a level, armour I cannot wear); nil
-- when it cannot tell (nothing said).
local function isRed(c) return type(c) == "table" and (tonumber(c.r) or 0) > 0.9 and (tonumber(c.g) or 1) < 0.25 and (tonumber(c.b) or 1) < 0.25 end
local usable = { session = nil }   -- [item] = true/false, for the session on my screen (asked once per item)
local function readUsable(item)
	if not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then return nil end
	local _, link = ns.ItemInfo(item)
	local ok, data = pcall(C_TooltipInfo.GetHyperlink, link or ("item:" .. item))
	data = ok and ns.Plain(data) or nil
	if type(data) ~= "table" or type(data.lines) ~= "table" then return nil end
	for i, line in ipairs(data.lines) do
		if i > 1 and type(line) == "table" and (isRed(line.leftColor) or isRed(line.rightColor)) then return false end   -- line 1 is the name
	end
	return true
end
function LC.Usable(item)
	local o = LS.offer
	local id = o and o.id
	if usable.session ~= id then usable = { session = id } end
	if usable[item] == nil then
		local v = readUsable(item)
		if v == nil then return nil end   -- unknown now (not loaded): asked again next time
		usable[item] = v
	end
	return usable[item]
end
-- "level 66 · Head": the item's level and slot (the game's own name for it), what the client knows of them.
local function itemLine(item)
	local _, _, _, level, _, _, _, _, equipLoc = ns.ItemInfo(item)
	local parts = {}
	level = tonumber(ns.Plain(level))
	if level and level > 0 then parts[#parts + 1] = string.format(L.LC_ITEM_LEVEL, level) end
	local slot = type(equipLoc) == "string" and equipLoc ~= "" and _G[equipLoc]
	if type(slot) == "string" and slot ~= "" then parts[#parts + 1] = slot end
	return table.concat(parts, " · ")
end
-- My points in the session's mode, one line; nil in a mode without points (council, a roll).
local function mineText(mode)
	local me = ns.Me()
	if mode == "epgp" then
		local EP = ns.Epgp
		local ep, gp, pr = EP.Of(me)
		return string.format(L.LC_MY_EPGP, EP.FmtPR(pr), EP.Fmt(ep), EP.Fmt(gp))
	elseif mode == "dkp" or mode == "dkpfix" then
		return string.format(L.LC_MY_DKP, (LT.Balance(me)))
	elseif mode == "sk" then
		local K = ns.SuicideKings
		local function place(n) return n and ("#" .. n) or L.LC_MY_NONE end
		if K.Rules().lists == "two" then return string.format(L.LC_MY_SK_TWO, place(K.Position(me, "main")), place(K.Position(me, "os"))) end
		return string.format(L.LC_MY_SK, place(K.Position(me, "main")))
	end
end

local function wornText(item)
	local slot = LT.SlotOf(item)
	local g = slot and ns.Gear.Mine()
	local s = g and g.slots and g.slots[slot]
	if not slot then return "" end
	return s and s.il and string.format(L.LC_WORN, s.il) or L.LC_WORN_NONE
end
-- The first line: who hands out, the mode, how many items, and the time left when there is a limit.
function LC.UpdateClock()
	local o = LS.offer
	if not (o and LC.from) then return end
	local text = string.format(L.LC_FROM, o.from, L["LC_MODE_" .. o.mode] or o.mode) .. " · " .. string.format(L.LC_ITEMS_N, #o.items)
	local left = LS.OfferLeft()
	if left then text = text .. " · " .. (left > 0 and string.format(L.LC_LEFT, string.format("%d:%02d", math.floor(left / 60), math.floor(left % 60))) or L.LC_LIMIT_OVER) end
	LC.from:SetText(text)
end
-- The items on the card: the ones still to answer first, then the rest; at most LC.MAX rows (more wait their turn).
local function answered(o, item)
	local m = o.mine[item]
	if o.given[item] then return true end
	if not m then return false end
	return not (m.r == "bid" and m.ack and m.ack.ok == 0)   -- a refused bid is still to answer
end
local function ordered(o)
	local out = {}
	for _, item in ipairs(o.items) do if not answered(o, item) then out[#out + 1] = item end end
	for _, item in ipairs(o.items) do if answered(o, item) then out[#out + 1] = item end end
	return out
end
function LC.Refresh()
	local o = LS.offer
	if not o then if LC.frame then LC.frame:Hide() end; ns.Cancel("lootCardClock"); return end
	if not LC.frame then build() end
	local f = LC.frame
	LC.UpdateClock()
	LC.minButton:SetText(LC.minimized and "+" or "-")
	local list = ordered(o)
	local open = 0
	for _, item in ipairs(o.items) do if not answered(o, item) then open = open + 1 end end
	LC.passRest:SetShown(open > 1 and not LC.minimized)
	local n = LC.minimized and 0 or math.min(#list, LC.MAX)
	local mine = not LC.minimized and mineText(o.mode)
	LC.mine:SetText(mine or ""); LC.mine:SetShown(mine ~= nil and mine ~= false)
	local top = mine and 56 or 42   -- the rows start under the points line when there is one
	f:SetSize(460, top + 8 + n * (ROW_H + 4))
	local rs = ns.LootRaid and ns.LootRaid.Rules().responses or { bis = true, main = true, minor = true }
	for i, r in ipairs(LC.rows) do
		local item = list[i]
		if item and i <= LC.MAX and not LC.minimized then
			r.item = item
			r:ClearAllPoints(); r:SetPoint("TOPLEFT", 12, -top - (i - 1) * (ROW_H + 4))
			local name, link = ns.ItemInfo(item)
			r.itemLink = link
			r.icon:SetTexture((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(item)) or 134400)
			r.link.text:SetText(link or name or ("#" .. item))
			local reservers = LT.ReservedBy(item)
			local parts = {}
			if LC.Usable(item) == false then parts[#parts + 1] = "|cffff3030" .. L.LC_UNUSABLE .. "|r" end
			local about = itemLine(item)
			if about ~= "" then parts[#parts + 1] = about end
			local worn = wornText(item)
			if worn ~= "" then parts[#parts + 1] = worn end
			if #reservers > 0 then parts[#parts + 1] = string.format(L.LC_RESERVED_BY, table.concat(reservers, ", ")) end
			r.worn:SetText(table.concat(parts, " · "))
			-- SR+: an item I reserved by the lock and within my limit, in a roll or council session, is my roll with the
			-- bonus I see (the master's counts); a later reserve rolls as everyone does
			local srMine = false
			for _, n in ipairs(ns.SrPlus.Reservers(item)) do if n == ns.Me() then srMine = ns.SrPlus.Applies(o.mode, item) end end
			local bonus = srMine and ns.SrPlus.Bonus(ns.Me(), item) or 0
			for _, b in ipairs({ r.bis, r.main, r.minor, r.os, r.tm, r.pass, r.bid, r.roll100, r.roll50, r.roll25, r.withdraw, r.srRoll }) do b:Hide() end
			r.main:SetText(L.LC_MAIN); r.main:SetWidth(64); r.os:SetText(L.LC_OS); r.os:SetWidth(60)   -- EPGP puts prices on them
			r.bidBox:Hide()
			local given, mine = o.given[item], o.mine[item]
			local refused = mine and mine.r == "bid" and mine.ack and mine.ack.ok == 0
			if given then
				r.status:SetText(string.format(L.LC_GIVEN, given))
			elseif refused then
				r.status:SetText(string.format(L.LC_REFUSED, L["LS_ACK_" .. (mine.ack.y or "late")] or mine.ack.y or "?"))
			elseif mine and mine.r == "bid" then
				local words = string.format(L.LS_BID_OF, mine.v or 0)
				if mine.ack and mine.ack.y == "outbid" then words = words .. " · " .. L.LS_ACK_outbid
				elseif mine.ack and mine.ack.ok == 1 then words = words .. " · " .. L.LS_ACK_OK end
				r.status:SetText(string.format(L.LC_SENT, words))
			elseif mine and srMine and mine.r == "roll" then
				r.status:SetText(string.format(L.LC_SENT, string.format(L.SRP_TOTAL, tostring(mine.v or 0), bonus, (mine.v or 0) + bonus)))
			elseif mine then
				r.status:SetText(string.format(L.LC_SENT, mine.r == "roll" and string.format(L.LS_ROLL_OF, mine.v or 0, mine.m or 100) or (o.mode == "dkpfix" and LS.WordsOf(mine, o.mode)) or LS.Word(mine.r, o.mode)))
			elseif LS.RollPending(item) then
				r.status:SetText(L.LC_ROLLING)
			else
				r.status:SetText("")
			end
			if not given and mine and mine.r == "bid" and not refused then
				r.withdraw:Show()   -- a standing bid: take it back (a pass goes in its place)
			elseif not given then
				r.pass:Show()
				if srMine then   -- a reserver rolls, once: Roll (+20) until the roll is on its way
					if not (mine and mine.r == "roll") and not LS.RollPending(item) then r.srRoll:SetText(string.format(L.SRP_BTN_ROLL, bonus)); r.srRoll:Show() end
				elseif o.mode == "dkp" then r.bidBox:Show(); r.bid:Show()
				elseif o.mode == "roll" then r.roll100:Show(); r.roll50:Show(); r.roll25:Show()
				elseif o.mode == "epgp" then   -- main and off-spec with what each costs (no price: the plain word)
					local main, os = LS.PriceOf(item, "main") or ns.Epgp.CostFor(item, "main"), LS.PriceOf(item, "os") or ns.Epgp.CostFor(item, "os")   -- the master's, else mine
					r.main:SetText(main and string.format(L.EPGP_BTN_MAIN, main) or L.EPGP_R_main); r.main:SetWidth(118); r.main:Show()
					r.os:SetText(os and string.format(L.EPGP_BTN_OS, os) or L.EPGP_R_os); r.os:SetWidth(118); r.os:Show()
				elseif o.mode == "sk" then   -- SK (spec 2026-12-08): main and off-spec, each with my place on its list
					local K = ns.SuicideKings
					local main, os = K.Position(ns.Me(), "main"), K.Position(ns.Me(), "os")
					r.main:SetText(main and string.format(L.SK_BTN_MAIN, main) or L.SK_BTN_MAIN_NONE); r.main:SetWidth(118); r.main:Show()
					r.os:SetText(os and string.format(L.SK_BTN_OS, os) or L.SK_BTN_OS_NONE); r.os:SetWidth(118); r.os:Show()
				elseif o.mode == "dkpfix" then   -- a fixed DKP price: the same, in DKP, with the master's off-spec percent
					local _, pct = ns.DkpRules.UnpackSession(o.minBid)
					local main, os = LS.PriceOf(item, "main") or ns.DkpRules.CostFor(item, "main", pct), LS.PriceOf(item, "os") or ns.DkpRules.CostFor(item, "os", pct)
					r.main:SetText(main and string.format(L.DKP_BTN_MAIN, main) or L.EPGP_R_main); r.main:SetWidth(118); r.main:Show()
					r.os:SetText(os and string.format(L.DKP_BTN_OS, os) or L.EPGP_R_os); r.os:SetWidth(118); r.os:Show()
				else if rs.bis then r.bis:Show() end; if rs.main then r.main:Show() end; if rs.minor then r.minor:Show() end; if rs.os then r.os:Show() end; if rs.tm then r.tm:Show() end end
			end
			-- the answer buttons sit right of each other, only the ones on: re-anchor the chain
			local chain, prev = { r.tm, r.os, r.minor, r.main, r.bis }, r.pass
			for _, b in ipairs(chain) do if b:IsShown() then b:ClearAllPoints(); b:SetPoint("RIGHT", prev, "LEFT", -4, 0); prev = b end end
			r:Show()
		else
			r.item = nil
			r:Hide()
		end
	end
	f:Show()
	LC.ShowTip()
	if o.deadline then ns.Every("lootCardClock", 1, function() if LC.frame and LC.frame:IsShown() and LS.offer then LC.UpdateClock() else ns.Cancel("lootCardClock") end end) end
end
-- Back on screen (after Escape, or from the Loot tab), while the session lasts.
function LC.Open()
	if not LS.offer then ns.Say(L.LC_NONE); return false end
	LC.minimized = false
	LC.Refresh()
	return true
end
ns.Slash("tarjeta", LC.Open); ns.Slash("lootcard", LC.Open)
ns.On("LM_LOOT_SESSION", function() LC.Refresh() end)
