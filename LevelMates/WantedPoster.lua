-- WantedPoster.lua: SE BUSCA / WANTED (spec 2026-12-01-levelmates-war-list-design, decision 8). The poster of a bounty
-- in 3-4 lines for guild chat, the [LMB1 ...] line for the guild's linked Discord channel (docs/discord-tag.md, second
-- format), and the parchment poster (class icon, name, guild, deaths to the guild, reward, the officer's note, last
-- seen) shown to everyone online when a bounty is posted. Chat and Discord go out only from an officer's click, and a
-- refused line is never sent again on its own.
local _, ns = ...
local WP = {}
ns.WantedPoster = WP
local L, BT, War = ns.L, ns.Bounty, ns.War
WP.MAX, WP.CHAT_MAX, WP.VALUE = 236, 250, 24   -- a Discord line; a guild chat line; a tag value (bytes)

-- What the war list knows of a bounty's target: { class, guild, kills, seenAt, seenZone } (a guild at war: its guild,
-- and the deaths its listed members caused).
function WP.Facts(b)
	local f = {}
	if b.t == "g" then
		f.guild = b.n
		local kills = 0
		for _, k in ipairs(War.Killers()) do if k.g and k.g:lower() == b.n:lower() then kills = kills + k.k end end
		f.kills = kills > 0 and kills or nil
		return f
	end
	local found = War.Find(b.n)
	local k = found and found.killer
	f.class, f.guild, f.kills = k and k.c, k and k.g, k and k.k
	f.seenAt, f.seenZone = War.LastSeen(b.n)
	return f
end
local function plain(s) return (tostring(s or ""):gsub("[%c|]", " ")) end

------------------------------------------------------------------ guild chat
-- The poster as guild chat lines: who, the reward and its terms, what the guild knows of them, the note and who posted.
function WP.ChatLines(b)
	local f = WP.Facts(b)
	local head = b.t == "g" and string.format(L.BTY_CHAT_HEAD_GUILD, b.n) or string.format(L.BTY_CHAT_HEAD, b.n .. (f.guild and (" <" .. f.guild .. ">") or ""))
	local lines = { "[" .. ns.TITLE .. "] " .. head, string.format(L.BTY_CHAT_REWARD, BT.RewardText(b), BT.TermsText(b), BT.UntilText(b)) }
	local facts = {}
	if f.kills then facts[#facts + 1] = string.format(L.BTY_KILLS, f.kills) end
	if f.seenZone then facts[#facts + 1] = string.format(L.BTY_SEEN, f.seenZone) end
	if #facts > 0 then lines[#lines + 1] = table.concat(facts, " · ") end
	lines[#lines + 1] = b.nt and string.format(L.BTY_CHAT_NOTE, b.nt, b.by) or string.format(L.BTY_CHAT_BY, b.by)
	for i, line in ipairs(lines) do lines[i] = ns.CutUtf8(plain(line), WP.CHAT_MAX) end
	return lines
end
-- An accepted claim (its decision's data) as a guild chat line.
function WP.ClaimLines(d)
	return { ns.CutUtf8(plain("[" .. ns.TITLE .. "] " .. string.format(L.BTY_CHAT_CLAIM, d.k, d.n, BT.RewardText(d))), WP.CHAT_MAX) }
end
local sending, refused = false, false   -- a line going out, and the game blocked it (ADDON_ACTION_BLOCKED)
-- One line said, or false: refused (a lockdown) or blocked as a protected action. policy: click paths only (called
-- only by WP.SayGuild and WP.SendDiscord, below).
local function say(line, kind)
	sending, refused = true, false
	local ok = ns.SendChat(line, kind) and not refused
	sending = false
	return ok, refused
end
-- policy: click paths only (the poster's buttons, the tab's menus and the accept box). Line by line; the first one
-- refused stops the rest, and says so; blocked by the game, the lines open in the copy window to paste by hand.
function WP.SayGuild(lines)
	for i, line in ipairs(lines) do
		local ok, blocked = say(line, "GUILD")
		if blocked then
			ns.Say(L.BTY_CHAT_BLOCKED)
			ns.DiscordCopy.OpenText(table.concat(lines, "\n"), L.BTY_CHAT_TITLE, L.BTY_CHAT_COPY)
			return false
		end
		if not ok then ns.Say(i == 1 and L.BTY_CHAT_FAILED or L.BTY_CHAT_CUT); return false end
	end
	ns.Say(L.BTY_CHAT_SENT)
	return true
end

------------------------------------------------------------------ Discord
-- A tag value: no spaces ("_"), no "[", "]", "=" or "|", at most max bytes (24 by default).
local function val(v, max) return ns.CutUtf8((tostring(v or ""):gsub("%s", "_"):gsub("[%]%[=|]", "")), max or WP.VALUE) end
-- "[LMB1 id=... ev=new|claim|end ...]". b: the bounty (or what was kept of it); for a claim, d = its decision's data,
-- claimId its id (cl=, so the bot can ignore one announced twice) and by = the officer who accepted.
function WP.Tag(ev, b, d, claimId, by)
	local f = WP.Facts(b)
	local parts = { "LMB1", "id=" .. val(b.id, 8), "ev=" .. ev, "t=" .. b.t, "n=" .. val(b.n) }
	if b.t == "p" and f.guild then parts[#parts + 1] = "g=" .. val(f.guild) end
	if f.class then parts[#parts + 1] = "c=" .. val(f.class, 16) end
	local go, dk = math.floor(tonumber((d or b).go) or 0), math.floor(tonumber((d or b).dk) or 0)
	if go > 0 then parts[#parts + 1] = "go=" .. go end
	if dk > 0 then parts[#parts + 1] = "dk=" .. dk end
	parts[#parts + 1] = "by=" .. val(by or (ev == "new" and b.by) or ns.Me())
	if ev == "claim" and d then parts[#parts + 1] = "k=" .. val(d.k); parts[#parts + 1] = "cl=" .. val(claimId) end
	if b.rp then parts[#parts + 1] = "rp=" .. b.rp end
	if ev == "new" and b.e then parts[#parts + 1] = "ex=" .. math.floor(b.e / 60) end
	return "[" .. table.concat(parts, " ") .. "]"
end
-- The whole line: the tag first, then text for people (what gets cut); at most 236 bytes.
function WP.DiscordLine(ev, b, d, claimId, by)
	local tag = WP.Tag(ev, b, d, claimId, by)
	local text
	if ev == "new" then text = string.format(L.BTY_DC_NEW, b.n, BT.RewardText(b), BT.TermsText(b), BT.UntilText(b))
	elseif ev == "claim" then text = string.format(L.BTY_CHAT_CLAIM, d.k, d.n, BT.RewardText(d))
	else text = string.format(L.BTY_DC_END, b.n) end
	text = plain("[" .. ns.TITLE .. "] " .. text)
	local line = tag .. " " .. ns.CutUtf8(text, math.max(0, WP.MAX - #tag - 1))
	if #line > WP.MAX then line = ns.CutUtf8(line, WP.MAX) end
	return line
end
-- policy: click paths only (the poster's buttons, the tab's menus, the accept and withdraw boxes). Not linked, refused
-- or blocked: said, and the line opens in "Copy for Discord"; never sent again on its own.
function WP.SendDiscord(line)
	local ok = ns.Discord.Available()
	if ok then ok = say(line, "GUILD_DISCORD") end
	if not ok then
		ns.Say(L.BTY_DC_FAILED)
		ns.DiscordCopy.OpenText(line, L.BTY_DC_TITLE, L.BTY_DC_COPY)
		return false
	end
	ns.Say(L.BTY_DC_SENT)
	return true
end
local blocked = CreateFrame("Frame")
blocked:RegisterEvent("ADDON_ACTION_BLOCKED")
blocked:SetScript("OnEvent", function(_, _, addon) if addon == "LevelMates" and sending then refused = true end end)

-- The buttons' work, officers only (a button or a box may outlive the rank). where = "chat" | "discord".
local function boss() if BT.CanPost() then return true end; ns.Say(L.BTY_NOT_OFFICER); return false end
function WP.AnnounceBounty(id, where)
	if not boss() then return false end
	local b = BT.Get(id)
	if not b then ns.Say(L.BTY_GONE); return false end
	if where == "discord" then return WP.SendDiscord(WP.DiscordLine("new", b)) end
	return WP.SayGuild(WP.ChatLines(b))
end
function WP.AnnounceClaim(claimId, where)
	if not boss() then return false end
	local d, r = BT.Decision(claimId)
	if not d or d.s ~= "ok" then return false end
	if where ~= "discord" then return WP.SayGuild(WP.ClaimLines(d)) end
	-- a "once" bounty ended with its claim: what this session kept of it, else what the decision says (its kind, and
	-- the guild of a guild bounty); by = the officer who accepted, whoever marked it paid
	local b = BT.Kept(BT.IdBounty(claimId)) or { id = BT.IdBounty(claimId), t = d.t == "g" and d.g and "g" or "p", n = d.t == "g" and d.g or d.n }
	return WP.SendDiscord(WP.DiscordLine("claim", b, d, claimId, BT.DecidedBy(claimId) or r.o))
end
-- An officer's withdrawal, said in Discord (ev=end) from the withdraw box's button: the line is made before it goes.
function WP.WithdrawToDiscord(id)
	local b = BT.Get(id)
	if not b then return false end
	local line = WP.DiscordLine("end", b)
	if not BT.Withdraw(id) then return false end
	return WP.SendDiscord(line)
end
------------------------------------------------------------------ the poster
-- A parchment window whatever the book's theme: dark ink, a red title, the target's class icon (crossed swords for a
-- guild at war, a skull when the class is unknown). Officers get the two announce buttons.
WP.W, WP.H = 300, 420
WP.INK, WP.RED = { 0.22, 0.13, 0.05 }, { 0.50, 0.08, 0.04 }
WP.SKULL, WP.SWORDS = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8", "Interface\\Icons\\Ability_DualWield"
local function text(f, font, y, size, color)
	local fs = f:CreateFontString(nil, "OVERLAY", font)
	fs:SetPoint("TOP", 0, y); fs:SetWidth(size); fs:SetJustifyH("CENTER"); fs:SetWordWrap(true)
	fs:SetTextColor((color or WP.INK)[1], (color or WP.INK)[2], (color or WP.INK)[3])
	fs.lmKeep = true   -- the book's ink pass leaves the poster's ink alone
	return fs
end
local function build()
	local SK = ns.Skin
	local f = SK.Window("LevelMatesWantedPoster", UIParent)
	WP.frame = f
	f:SetSize(WP.W, WP.H); f:SetFrameStrata("DIALOG")
	SK.Remember(f, "wantedPoster", "CENTER", -260, 40)
	tinsert(UISpecialFrames, "LevelMatesWantedPoster")
	if f.page then
		local paper = SK.THEMES.parchment.page
		f.page:SetColorTexture(paper[1], paper[2], paper[3], paper[4])
		if SK.HasAtlas(SK.PAGE) then f.page:SetAtlas(SK.PAGE) end
	end
	f.title = text(f, "GameFontNormalHuge", -30, WP.W - 24, WP.RED)
	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetSize(64, 64); f.icon:SetPoint("TOP", 0, -62)
	f.name = text(f, "GameFontNormalLarge", -134, WP.W - 24)
	f.guild = text(f, "GameFontHighlight", -158, WP.W - 24)
	f.kills = text(f, "GameFontHighlight", -180, WP.W - 24)
	f.reward = text(f, "GameFontNormalLarge", -210, WP.W - 24, WP.RED)
	f.terms = text(f, "GameFontHighlightSmall", -236, WP.W - 24)
	f.note = text(f, "GameFontHighlight", -262, WP.W - 40)
	f.seen = text(f, "GameFontHighlightSmall", -318, WP.W - 24)
	f.by = text(f, "GameFontHighlightSmall", -338, WP.W - 24)
	local function button(label, x, fn)
		local b = SK.Button(f)
		b:SetSize(130, 22); b:SetPoint("BOTTOM", x, 14); b:SetText(label)
		b:SetScript("OnClick", fn)
		return b
	end
	f.chat = button(L.BTY_TO_CHAT, -68, function() WP.AnnounceBounty(WP.id, "chat") end)
	f.discord = button(L.BTY_TO_DISCORD, 68, function() WP.AnnounceBounty(WP.id, "discord") end)
	f:Hide()
end
-- The poster's texts for a bounty, in order (also what the tests read).
function WP.Fill(b)
	local f, facts = WP.frame, WP.Facts(b)
	if f.TitleText then f.TitleText:SetText(L.BTY_POSTER) end
	f.title:SetText(L.BTY_WANTED)
	if b.t == "g" then
		f.icon:SetTexture(WP.SWORDS); f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	else
		f.icon:SetTexture(WP.SKULL); f.icon:SetTexCoord(0, 1, 0, 1)
		if facts.class then ns.Board.SetClassIcon(f.icon, facts.class) end
	end
	f.icon:Show()
	f.name:SetText(b.t == "g" and string.format(L.BTY_ANY_OF, b.n) or b.n)
	f.guild:SetText(b.t == "p" and facts.guild and ("<" .. facts.guild .. ">") or "")
	f.kills:SetText(facts.kills and string.format(L.BTY_KILLS, facts.kills) or "")
	f.reward:SetText(string.format(L.BTY_REWARD, BT.RewardText(b)))
	f.terms:SetText(BT.TermsText(b) .. " · " .. BT.UntilText(b))
	f.note:SetText(b.nt and ("\"" .. b.nt .. "\"") or "")
	f.seen:SetText(facts.seenAt and string.format(L.BTY_SEEN_AGO, facts.seenZone or "?", ns.Journal.Short(math.max(0, time() - facts.seenAt))) or "")
	f.by:SetText(string.format(L.BTY_POSTED_BY, b.by))
	local boss = BT.CanPost()
	f.chat:SetShown(boss); f.discord:SetShown(boss)
end
-- Opened from the tab, or by itself when a bounty is posted. False when the bounty is gone.
function WP.Show(id)
	local b = BT.Get(id)
	if not b then return false end
	if not WP.frame then build() end
	WP.id = id
	WP.Fill(b)
	WP.frame:Show()
	return true
end
-- A new bounty: the poster for everyone online ("Show wanted posters" in Options > Notices), and always for the officer
-- who posted it (its announce buttons are there). A bounty met at login is not shown by itself.
ns.On("LM_BOUNTY_NEW", function(id, how) if how == "mine" or ns.db.settings.warPoster then WP.Show(id) end end)
-- The poster shown follows its bounty (withdrawn: it closes).
ns.On("LM_BOUNTY_CHANGED", function()
	if not (WP.frame and WP.frame:IsShown()) then return end
	local b = BT.Get(WP.id)
	if b then WP.Fill(b) else WP.frame:Hide() end
end)
