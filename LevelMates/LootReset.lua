-- LootReset.lua: an officer resets points to zero (0.12.1). The book (EPGP, DKP or both) is chosen on the Rules page,
-- then confirmed by typing the locale's word (BORRAR / DELETE); anything else cancels. Nothing new on the wire: ordinary
-- adjustment entries per person, so 0.12.0 clients replay the same. DKP: minus each non-zero balance (a plain sum, so
-- exactly 0). EPGP: minus each EP and GP rounded up (the replay floors each at 0 after every entry, so decimals left
-- by a decay end at exactly 0). Each entry's id comes from the reset's own (the click's server time and book): a retry
-- of the same reset writes nothing twice, and a second reset finds nothing left. The history stays. An entry written
-- elsewhere before the reset but heard after it is not undone by it.
local _, ns = ...
local RS = {}
ns.LootReset = RS
local L, R, LT, S = ns.L, ns.Roster, ns.Loot, ns.Sync
-- The reason in either language: how every client tells a reset entry (LootNotice says "your points were reset").
-- A reset entry: an adjustment with that reason and an operation's id (ka/ke and 16 hex digits, as every reset entry
-- has), so a hand-written adjustment with the same words is not one.
RS.REASONS = { ["Reinicio de puntos"] = true, ["Points reset"] = true }
function RS.IsReset(rec)
	local d, id = type(rec) == "table" and rec.d, type(rec) == "table" and tostring(rec.id or "")
	return type(d) == "table" and d.k == "adj" and RS.REASONS[d.r] == true and #id == 18 and id:match("^k[ae]%x+$") ~= nil
end
-- A reset of the book in the last day (mine or another officer's): the confirmation warns about it.
function RS.RecentReset(book)
	local since = GetServerTime() - 86400
	for _, t in ipairs(book == "dkp" and { "lk" } or book == "epgp" and { "le" } or { "lk", "le" }) do
		for _, rec in ipairs(S.List(t)) do if rec.v >= since and RS.IsReset(rec) then return true end end
	end
	return false
end

local function officer() return R.IAmOfficer() end
-- Reset a book ("epgp", "dkp" or "both"). resetId: the reset's own id (default: now and the book). Returns how many
-- people were reset, or false (not an officer, a bad book).
function RS.Reset(book, resetId)
	if not officer() then ns.Say(L.LOOT_NOT_OFFICER); return false end
	if book ~= "epgp" and book ~= "dkp" and book ~= "both" then return false end
	-- inside, my entries wait for the exit and another officer's do not reach me: two resets would both subtract
	if IsInInstance and IsInInstance() then ns.Say(L.RESET_INSIDE); return false end
	local op = "reset:" .. tostring(resetId or (GetServerTime() .. ":" .. book))
	local people, n = {}, 0
	if book == "dkp" or book == "both" then
		for _, e in ipairs(LT.Standings()) do
			if e.total > 0 and LT.Post(e.name, -e.total, "adj", L.RESET_REASON, { operation = op .. ":dkp" }) then people[e.name] = true end   -- never below 0
		end
	end
	if book == "epgp" or book == "both" then
		for _, e in ipairs(ns.Epgp.Standings()) do
			local ep, gp = math.ceil(e.ep - 1e-9), math.ceil(e.gp - 1e-9)
			if (ep > 0 or gp > 0) and ns.Epgp.Post(e.name, -ep, -gp, "adj", L.RESET_REASON, { operation = op .. ":ep" }) then people[e.name] = true end
		end
	end
	for _ in pairs(people) do n = n + 1 end
	ns.Notice(L.RESET_DONE, n)
	return n
end

-- From the Rules page: the book, then the word.
local function accept(dialog, book)
	local box = dialog.GetEditBox and dialog:GetEditBox() or dialog.EditBox
	local typed = box and box:GetText() or ""
	if strtrim(tostring(typed)):upper() ~= L.RESET_WORD:upper() then ns.Say(L.RESET_CANCELLED, L.RESET_WORD); return end
	RS.Reset(book)
	if ns.Board and ns.Board.Refresh then ns.Board.Refresh() end
end
StaticPopupDialogs = StaticPopupDialogs or {}
StaticPopupDialogs.LEVELMATES_RESET_POINTS = {
	text = "%s", button1 = OKAY, button2 = CANCEL, hasEditBox = true, timeout = 0, whileDead = true, hideOnEscape = true,
	OnAccept = function(dialog, book) accept(dialog, book) end,
	-- Enter in the box: the same as the button
	EditBoxOnEnterPressed = function(box, book)
		local dialog = box:GetParent()
		accept(dialog, book or dialog.data)
		dialog:Hide()
	end,
}
function RS.Confirm(book)
	if not officer() then ns.Say(L.LOOT_NOT_OFFICER); return end
	local text = string.format(L.RESET_CONFIRM, L["RESET_BOOK_" .. book], L.RESET_WORD)
	if RS.RecentReset(book) then text = text .. " " .. L.RESET_RECENT end   -- another reset of it in the last day
	StaticPopup_Show("LEVELMATES_RESET_POINTS", text, nil, book)
end
function RS.Menu(owner)
	if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:CreateTitle(L.RESET_MENU_TITLE)
		for _, book in ipairs({ "epgp", "dkp", "both" }) do root:CreateButton(L["RESET_BOOK_" .. book], function() RS.Confirm(book) end) end
	end)
end
