-- Announcing a bounty: the poster in 3-4 guild chat lines, and the [LMB1 ...] line for the guild's Discord (tag first,
-- values without spaces or [ ] = |, 236 bytes at most, cl= on a claim); a refused or blocked line is said and opens in
-- "Copy for Discord", never sent again (spec 2026-12-01-levelmates-war-list-design, decision 8; docs/discord-tag.md)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local BT, WP, War, C, S, L = ns.Bounty, ns.WantedPoster, ns.War, ns.Comm, ns.Sync, ns.L
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
War.AddKiller("Malo Feo", { c = "ROGUE", g = "Los Rojos", k = 4 })
War.Seen("Malo Feo", "Bosque")
STUB.iAmOfficer = true
local id = BT.Post({ t = "p", n = "Malo Feo", go = 500, dk = 20, rp = "each", cap = 3, nt = "campea el cruce" })
local b = BT.Get(id)

-- guild chat: who, reward and terms, what we know, the note
local lines = WP.ChatLines(b)
assert(#lines == 4, "four lines: " .. #lines)
assert(lines[1] == "[" .. ns.TITLE .. "] " .. string.format(L.BTY_CHAT_HEAD, "Malo Feo <Los Rojos>"), lines[1])
assert(lines[2] == string.format(L.BTY_CHAT_REWARD, BT.RewardText(b), BT.TermsText(b), BT.UntilText(b)), lines[2])
assert(lines[3] == string.format(L.BTY_KILLS, 4) .. " · " .. string.format(L.BTY_SEEN, "Bosque"), lines[3])
assert(lines[4] == string.format(L.BTY_CHAT_NOTE, "campea el cruce", "Tester"), lines[4])
STUB.chats = {}
assert(WP.AnnounceBounty(id, "chat"), "said")
assert(#STUB.chats == 4 and STUB.chats[1].chatType == "GUILD" and STUB.chats[4].msg == lines[4], "four guild lines")
InChatMessagingLockdown = function() return true end
STUB.chats = {}
assert(WP.AnnounceBounty(id, "chat") == false and #STUB.chats == 0, "a lockdown: nothing, and said")
InChatMessagingLockdown = function() return false end

-- Discord: the tag first, clean values, at most 236 bytes
C_Discord = { IsEnabled = function() return true end }
local line = WP.DiscordLine("new", b)
local tag = line:match("^(%[LMB1 [^%]]*%])")
assert(tag, "the tag first: " .. line)
local kv = {}
for k, v in tag:sub(7, -2):gmatch("(%w+)=(%S+)") do kv[k] = v end
assert(kv.id == id and kv.ev == "new" and kv.t == "p" and kv.n == "Malo_Feo" and kv.g == "Los_Rojos" and kv.c == "ROGUE" and kv.go == "500" and kv.dk == "20"
	and kv.by == "Tester" and kv.rp == "each" and kv.ex == tostring(math.floor(b.e / 60)) and not kv.k and not kv.cl, "the new line's keys: " .. tag)
assert(#line <= 236 and line:find(string.format(L.BTY_DC_NEW, "Malo Feo", BT.RewardText(b), BT.TermsText(b), BT.UntilText(b)), 1, true), "and the text: " .. line)
STUB.chats = {}
assert(WP.AnnounceBounty(id, "discord") and STUB.chats[1].chatType == "GUILD_DISCORD" and STUB.chats[1].msg == line, "sent to the linked channel")
-- long names are cut, never past 236; nothing breaks the tag
local long = { id = "abcd1234", t = "p", n = "Nombreñññ Muy=Largo]De[Verdad|Que No Cabe En Nada", go = 100000, dk = 10000, rp = "each", cap = 20, by = "Oficial Con Un Nombre Larguisimo", e = GetServerTime() + 86400, v = GetServerTime() }
local d = { k = "Cazador Con Nombre Larguisimo Tambien", n = long.n, go = 100000, dk = 10000 }
local cid = "abcd1234." .. ns.NameKey("Cazador") .. ".1c0a3f"
for _, ev in ipairs({ "new", "claim", "end" }) do
	local l = WP.DiscordLine(ev, long, ev == "claim" and d or nil, ev == "claim" and cid or nil, "Luis")
	local t = l:match("^(%[LMB1 [^%]]*%])")
	assert(#l <= 236 and t, ev .. ": at most 236 bytes and the tag whole: " .. #l)
	for v in t:sub(7, -2):gmatch("=(%S+)") do assert(not v:find("[%[%]=|]") and #v <= 24, ev .. ": a clean value: " .. v) end
	if ev == "claim" then assert(t:find(" cl=" .. cid, 1, true) and t:find(" k=", 1, true), "a claim carries its claim id and hunter: " .. t) end
end

-- an accepted claim: one guild line, and ev=claim with cl= and k=
local c = id .. "." .. ns.NameKey("Mario") .. ".1c0a3f"
STUB.Receive("LVLM2", C.Encode("wc", STUB.Rec{ id = c, b = id, n = "Malo Feo", z = "Bosque", at = time() }), "GUILD", "Mario-Testrealm")
assert(BT.Accept(c))
STUB.chats = {}
assert(WP.AnnounceClaim(c, "chat") and STUB.chats[1].msg == "[" .. ns.TITLE .. "] " .. string.format(L.BTY_CHAT_CLAIM, "Mario", "Malo Feo", BT.RewardText(b)), "the claim in guild chat")
assert(WP.AnnounceClaim(c, "discord"))
local ct = STUB.chats[2].msg:match("^(%[LMB1 [^%]]*%])")
assert(ct:find(" ev=claim ", 1, true) and ct:find(" k=Mario ", 1, true) and ct:find(" cl=" .. c, 1, true) and ct:find(" by=Tester ", 1, true), "the claim's tag: " .. ct)

-- refused (not linked) or blocked: said, the copy box, never sent again
C_Discord = nil
STUB.chats = {}
assert(WP.AnnounceBounty(id, "discord") == false and #STUB.chats == 0 and ns.DiscordCopy.frame:IsShown() and ns.DiscordCopy.box:GetText() == line, "no Discord here: copy it")
ns.DiscordCopy.frame:Hide()
C_Discord = { IsEnabled = function() return true end }
STUB.blockChat = true
assert(WP.AnnounceBounty(id, "discord") == false and ns.DiscordCopy.frame:IsShown(), "blocked: copy it")
STUB.blockChat = nil
STUB.Advance(120)
assert(#STUB.chats == 0, "never retried on its own")
-- withdrawn with an end line, made before it goes
STUB.chats = {}
assert(WP.WithdrawToDiscord(id) and not BT.Get(id))
assert(STUB.chats[1].msg:find("^%[LMB1 id=" .. id .. " ev=end ") and STUB.chats[1].msg:find(string.format(L.BTY_DC_END, "Malo Feo"), 1, true), "ev=end: " .. STUB.chats[1].msg)
