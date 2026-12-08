-- Standby.lua: points for the bench (spec 2026-12-08-levelmates-standby-design, block 5). A bench player waits outside
-- the raid, online and ready to come in; with the rules on, each boss killed and the raid's close pay them a percent of
-- the boss and attendance points, in the same book the present ones get (chosen at the kill), each entry with its own
-- operation id (the present one's plus ":bench"), so a retry never repeats it and someone who comes in later is paid
-- as present from that boss on and as bench before it, never both for one boss (LootRaid.lua writes them).
-- The list belongs to the open raid (ns.char.lootRaid.bench) on the client that keeps the raid (the leader's or an
-- officer's): it goes when the raid closes, and whoever joins the group leaves it by themselves. An officer (or the
-- raid's leader) adds by name, removes and clears from Guild > Loot > Bench; a guildmate may also whisper "!suplente"
-- to an officer who turned that on (their own setting, off by default): Info.lua hears the whisper and sends the one
-- line back through its paced queue, so this file never sends chat (tests/policy.test.mjs holds it to that).
-- Record, a board record synced by guild outside instances and held inside:
--   lsb: the bench rules (id "rules"), officers only: on, % of the boss points, % of the attendance points, the book
--        (ep: EPGP only; both: EPGP and DKP), whether a bench name must be online in the guild at the kill.
local _, ns = ...
local SB = {}
ns.Standby = SB
local L, C, R, S = ns.L, ns.Comm, ns.Roster, ns.Sync
SB.LIFE = 365 * 86400
SB.MAX = 40                      -- names on the list at most (as many as a raid's recipients in a dka)
SB.LEDGERS = { "ep", "both" }
-- The reason's mark in either language: whichever officer wrote it, the views and the night's copy know a bench entry.
SB.MARKS = { "Suplente · ", "Bench · " }

local function me() return ns.Me() end
local function officer() return R.IAmOfficer() or R.IsOfficer(me()) end
local function changed() ns.Fire("LM_BENCH") end

S.Define("lsb", { class = "board", group = true, life = SB.LIFE, writerOwns = true,
	fields = { on = C.V.int(0, 1), bp = C.V.int(0, 100), ap = C.V.int(0, 100), lg = C.V.oneOf("ep", "both"), ol = C.V.int(0, 1) },
	accept = function(f, owner) return R.IsOfficer(owner) end,
	may = function(rec, who) return R.IsOfficer(who) or (who == me() and officer()) end,
	onChange = function() ns.Fire("LM_LOOT_CHANGED") end })

------------------------------------------------------------------ the rules
-- on (yes), boss and att (the percent of each, 100), ledger ("ep" or "both"; both), online (yes)
function SB.Rules()
	local rec = S.Get("lsb", "rules")
	local d = rec and rec.d or {}
	return { on = d.on ~= 0, boss = d.bp or 100, att = d.ap or 100, ledger = d.lg or "both", online = d.ol ~= 0 }
end
local function clamp(v, lo, hi)
	v = tonumber(v)
	if not v then return nil end
	return math.max(lo, math.min(hi, math.floor(v)))
end
-- Officers only; any of the five, an unknown value keeps what was there.
function SB.SetRules(r)
	if not officer() then ns.Say(L.LOOT_NOT_OFFICER); return false end
	r = r or {}
	local cur = SB.Rules()
	if r.on ~= nil then cur.on = r.on == true or r.on == 1 end
	cur.boss = clamp(r.boss, 0, 100) or cur.boss
	cur.att = clamp(r.att, 0, 100) or cur.att
	if r.ledger == "ep" or r.ledger == "both" then cur.ledger = r.ledger end
	if r.online ~= nil then cur.online = r.online == true or r.online == 1 end
	return S.Put("lsb", "rules", { on = cur.on and 1 or 0, bp = cur.boss, ap = cur.att, lg = cur.ledger, ol = cur.online and 1 or 0 }) and true or false
end
-- The book a kill in this mode pays the bench in: "ep" in EPGP, "dkp" in DKP when the rule says both, else nil (off,
-- another mode, or DKP with "EPGP only"). SK and SR+ never involve the bench.
function SB.LedgerFor(mode)
	local r = SB.Rules()
	if not r.on then return nil end
	if mode == "epgp" then return "ep" end
	if mode == "dkp" and r.ledger == "both" then return "dkp" end
	return nil
end
-- May a delegated bench entry be posted in this book (the receiving officer's own rules)?
function SB.Allows(ledger)
	local r = SB.Rules()
	return r.on and (ledger == "ep" or (ledger == "dkp" and r.ledger == "both"))
end
-- The bench's points for the rule's (kind "boss" or "att"): the percent, rounded down; 0 means no entry.
function SB.Points(kind, base)
	local r = SB.Rules()
	local pct = kind == "att" and r.att or r.boss
	return math.floor((tonumber(base) or 0) * pct / 100)
end
-- The rules in a sentence, for the summary (EPGP and DKP).
function SB.RulesText(mode)
	local r = SB.Rules()
	if not r.on then return L.BENCH_RULE_OFF end
	if mode == "dkp" and r.ledger == "ep" then return L.BENCH_RULE_NOT_DKP end
	local book, online = L["BENCH_RULE_LEDGER_" .. r.ledger], r.online and L.BENCH_RULE_ONLINE or L.BENCH_RULE_ANY
	if r.boss == r.att then return string.format(L.BENCH_RULE_SAME, r.boss, book, online) end
	return string.format(L.BENCH_RULE_SPLIT, r.boss, r.att, book, online)
end

------------------------------------------------------------------ the list
local function raid() return ns.char and ns.char.lootRaid end
local function list(create)
	local r = raid()
	if not r then return nil end
	if create and not r.bench then r.bench = {} end
	return r.bench
end
-- Who may change the list: an officer, or the raid's leader (whose client pays the raid).
function SB.CanEdit() return officer() or ns.LootRaid.IsRaidLeader() end
-- Is the name in my group now (me included, always)?
function SB.InGroup(name)
	for _, n in ipairs(ns.LootRaid.GroupNames()) do if n == name then return true end end
	return false
end
-- A typed name as the guild spells it: the same name in any case, else the one guildmate whose name starts so; nil
-- when nobody (or more than one) matches.
function SB.Resolve(text)
	local typed = strtrim(tostring(text or ""))
	if typed == "" or #typed > 48 or typed:find("[%c|,]") then return nil end
	typed = ns.ShortName(typed)
	if R.IsGuildmate(typed) then return typed end
	local low, found, many = typed:lower(), nil, false
	for _, m in ipairs(R.GuildMembers() or {}) do
		local n = tostring(m.name):lower()
		if n == low then return m.name end
		if n:sub(1, #low) == low then if found then many = true else found = m.name end end
	end
	if many then return nil end
	return found
end
function SB.Has(name) local b = list(); return b ~= nil and b[name] ~= nil end
function SB.Count() local n = 0; for _ in pairs(list() or {}) do n = n + 1 end; return n end
-- Put someone on the list: opts.how ("hand" or "whisper"), opts.open (no raid yet: open it, as /lm banda does).
-- Returns the name, or false and why: "officer", "name", "group", "raid", "full".
function SB.Add(text, opts)
	opts = opts or {}
	if not SB.CanEdit() then return false, "officer" end
	local name = SB.Resolve(text)
	if not name then return false, "name" end
	if SB.InGroup(name) then return false, "group" end
	if not raid() then
		if opts.open == false then return false, "raid" end
		ns.LootRaid.Start()
	end
	local b = list(true)
	if b[name] then return name end
	if SB.Count() >= SB.MAX then return false, "full" end
	b[name] = { since = time(), by = opts.how or "hand" }
	changed()
	return name
end
function SB.Remove(name)
	local b = list()
	if not (b and b[name]) then return false end
	b[name] = nil
	changed()
	return true
end
-- Everyone off the list; how many were on it.
function SB.Clear()
	local b = list()
	if not b then return 0 end
	local n = 0
	for name in pairs(b) do b[name] = nil; n = n + 1 end
	if n > 0 then changed() end
	return n
end
-- Whoever is in the group leaves the list (the group changed, a kill).
function SB.Prune()
	local b = list()
	if not b or next(b) == nil then return end
	local any = false
	for _, n in ipairs(ns.LootRaid.GroupNames()) do if b[n] then b[n] = nil; any = true end end
	if any then changed() end
end
-- Online now: heard by the addon lately, or online on the guild list. A list the game will not give (empty, a secret)
-- proves nobody offline: online, as the comm layer treats it.
function SB.Online(name)
	if R.mates[name] then return true end
	local members = R.GuildMembers()
	if not members then return true end
	for _, m in ipairs(members) do if m.name == name then return m.online == true end end
	return false
end
-- Who is paid as bench for an operation: on the list (the raid's, or the one given: a raid just closed), not paid as
-- present for it (present: a set), not in the group, still a guildmate, and online when the rule asks. Sorted. With the
-- guild list unreadable, the names stand as they were checked when added.
function SB.PayNames(present, bench)
	if not bench then SB.Prune(); bench = list() end
	local out, rules = {}, SB.Rules()
	local readable = R.GuildMembers() ~= nil
	for name in pairs(bench or {}) do
		if not (present and present[name]) and not SB.InGroup(name) and (not readable or R.IsGuildmate(name)) and (not rules.online or SB.Online(name)) then out[#out + 1] = name end
	end
	table.sort(out)
	return out
end

------------------------------------------------------------------ what the bench earned
function SB.IsBenchReason(r)
	if type(r) ~= "string" then return false end
	local mine = tostring(L.BENCH_REASON or ""):match("^(.-)%%s")
	if mine and mine ~= "" and r:sub(1, #mine) == mine then return true end
	for _, m in ipairs(SB.MARKS) do if r:sub(1, #m) == m then return true end end
	return false
end
-- Every bench entry of the books, read once per change (the view redraws often): by raid, by name { dkp, ep, first }
-- (first: the earliest entry's time), and the raid of the newest bench entry. Dropped when a book changes.
local book, bookGuild
local function readBook()
	if book and bookGuild == ns.GuildKey() then return book end
	book, bookGuild = { raids = {}, last = nil, lastAt = -1 }, ns.GuildKey()
	local function add(raidId, name, dkp, ep, t)
		local byName = book.raids[raidId] or {}
		book.raids[raidId] = byName
		local e = byName[name] or { dkp = 0, ep = 0 }
		e.dkp, e.ep = e.dkp + dkp, e.ep + ep
		e.first = math.min(e.first or t or 0, t or 0)
		byName[name] = e
		if (t or 0) > book.lastAt then book.last, book.lastAt = raidId, t or 0 end
	end
	for _, rec in ipairs(S.List("lk")) do
		local d = rec.d
		if d.g and d.w and SB.IsBenchReason(d.r) then add(d.g, d.w, d.p or 0, 0, rec.v) end
	end
	for _, rec in ipairs(S.List("le")) do
		local d = rec.d
		if d.g and d.w and SB.IsBenchReason(d.r) then add(d.g, d.w, 0, d.ep or 0, rec.v) end
	end
	return book
end
ns.On("LM_LOOT_CHANGED", function() book = nil end)
-- The bench entries of a raid: by name, { dkp, ep, first }. A copy.
function SB.Earnings(raidId)
	local out = {}
	for name, e in pairs(raidId and readBook().raids[raidId] or {}) do out[name] = { dkp = e.dkp, ep = e.ep, first = e.first } end
	return out
end
-- "+20", "+20 EP", "+20 · +20 EP", or "".
function SB.EarnedText(e)
	if not e then return "" end
	local parts = {}
	if (e.dkp or 0) ~= 0 then parts[#parts + 1] = string.format("%+d", e.dkp) end
	if (e.ep or 0) ~= 0 then parts[#parts + 1] = string.format("%+d EP", e.ep) end
	return table.concat(parts, " · ")
end
-- The rows the Bench view shows: the open raid's list where this client keeps one ({ name, since, by, dkp, ep },
-- live = true); else who was paid as bench in the last raid with bench entries (read only). Returns rows, live, raid id.
function SB.Rows()
	local r = raid()
	local rows = {}
	if r then
		local earned = SB.Earnings(r.id)
		for name, b in pairs(r.bench or {}) do
			local e = earned[name] or {}
			rows[#rows + 1] = { name = name, since = b.since, by = b.by, dkp = e.dkp or 0, ep = e.ep or 0, live = true }
		end
		table.sort(rows, function(a, b) if (a.since or 0) ~= (b.since or 0) then return (a.since or 0) < (b.since or 0) end; return a.name < b.name end)
		return rows, true, r.id
	end
	local lastId = readBook().last
	for name, e in pairs(SB.Earnings(lastId)) do rows[#rows + 1] = { name = name, since = e.first, dkp = e.dkp, ep = e.ep } end
	table.sort(rows, function(a, b) return a.name < b.name end)
	return rows, false, lastId
end
-- The open raid's list on this client (empty without one): { name, since, by, dkp, ep }, the earliest first.
function SB.List()
	if not raid() then return {} end
	return (SB.Rows())
end
-- The night's bench in one line ("Bench: Ana +20, Luis +10 EP"), or nil when nobody was paid as bench.
function SB.NightLine(raidId)
	local names, earned = {}, SB.Earnings(raidId)
	for name in pairs(earned) do names[#names + 1] = name end
	if #names == 0 then return nil end
	table.sort(names)
	for i, name in ipairs(names) do names[i] = name .. " " .. SB.EarnedText(earned[name]) end
	return string.format(L.BENCH_NIGHT, table.concat(names, ", "))
end
-- The list as text for Discord.
function SB.Text()
	local rows, live = SB.Rows()
	local r = raid()
	local lines = { string.format(L.BENCH_COPY_TITLE, r and r.name or "?", date("%d/%m/%Y")) }
	if not live then lines[1] = string.format(L.BENCH_COPY_TITLE_LAST, date("%d/%m/%Y")) end
	for _, row in ipairs(rows) do
		local earned = SB.EarnedText(row)
		lines[#lines + 1] = string.format(L.BENCH_COPY_LINE, row.name, row.since and date("%H:%M", row.since) or "?", earned ~= "" and earned or "0")
	end
	if #rows == 0 then lines[2] = L.BENCH_EMPTY end
	return table.concat(lines, "\n")
end

------------------------------------------------------------------ "!suplente" by whisper
-- The officer's own setting (per character and guild, never a board record), off by default; Info.lua hears the
-- whisper (SB.Asks, SB.Heard) and sends the reply from its paced queue (SB.ReplyState, SB.ReplyText).
SB.WORDS = { "!suplente", "!bench" }
function SB.On()
	local k = ns.GuildKey()
	return ns.char ~= nil and k ~= "?" and ns.char.benchReply == k
end
function SB.SetOn(on) if ns.char then ns.char.benchReply = on and ns.GuildKey() or nil end end
local function parse(text) return ns.Info.ParseWords(text) end
-- The words that put someone on the list: the officer's (ns.char.benchWords), else the defaults.
function SB.Words()
	local mine = parse(ns.char and ns.char.benchWords)
	return #mine > 0 and mine or SB.WORDS
end
-- The words that take someone off: the officer's (ns.char.benchOffWords), else each word with "no" after its sign
-- ("!suplente" -> "!nosuplente").
function SB.OffWords()
	local mine = parse(ns.char and ns.char.benchOffWords)
	if #mine > 0 then return mine end
	local out = {}
	for _, w in ipairs(SB.Words()) do out[#out + 1] = w:sub(1, 1) .. "no" .. w:sub(2) end
	return out
end
function SB.WordsText() return table.concat(SB.Words(), " ") end
function SB.OffWordsText() return table.concat(SB.OffWords(), " ") end
-- Empty: the defaults. A word without a sign is refused and said; nothing usable left: as they were.
local function setWords(field, text)
	if not ns.char then return false end
	local words, bad = parse(text)
	if #bad > 0 then ns.Say(L.INFO_WORDS_BAD, table.concat(bad, " ")) end
	if #words == 0 and #bad > 0 then return false end
	ns.char[field] = #words > 0 and table.concat(words, " ") or nil
	return true
end
function SB.SetWords(text) return setWords("benchWords", text) end
function SB.SetOffWords(text) return setWords("benchOffWords", text) end
-- What a whisper asks: "add", "remove" or nil (its first word, any case).
function SB.Asks(text)
	local first = tostring(text or ""):match("^%s*(%S+)")
	if not first then return nil end
	first = first:lower()
	for _, w in ipairs(SB.OffWords()) do if w == first then return "remove" end end
	for _, w in ipairs(SB.Words()) do if w == first then return "add" end end
	return nil
end
-- In a raid group someone else leads: my list would never pay (the leader's client writes the points).
local function inRaid() local ok, v = pcall(IsInRaid); return ok and ns.Plain(v) == true end
function SB.NotLeading() return inRaid() and not ns.LootRaid.IsRaidLeader() end
-- A guildmate asked (Info.lua checked the setting, that I am an officer, and that they are a guildmate): done at once,
-- whatever the reply waits for. A raid opens for it only while I am in a raid group; in a raid I do not lead nobody is
-- added (the reply says whose list counts). Leaving always works.
function SB.Heard(what, name)
	if what == "remove" then SB.Remove(name); return end
	if SB.NotLeading() then return end
	SB.Add(name, { how = "whisper", open = inRaid() })
end
-- What the reply says now: "on", "group", "full", "off" or "noraid" (the reply counts once a person every 30 s for
-- the same answer, so a change of mind is always told).
function SB.ReplyState(name, what)
	if what == "add" and not SB.Has(name) and SB.NotLeading() then return "notleader" end
	local r = raid()
	if not r then return "noraid" end
	if SB.Has(name) then return "on" end
	if SB.InGroup(name) then return "group" end
	if what == "add" and SB.Count() >= SB.MAX then return "full" end
	return "off"
end
function SB.ReplyText(name, what)
	local state, r = SB.ReplyState(name, what), raid()
	local text
	if state == "notleader" then
		local leader = ns.LootRaid.LeaderName()
		text = leader and string.format(L.BENCH_REPLY_NOTLEADER, ns.TITLE, leader) or string.format(L.BENCH_REPLY_NOTLEADER_ANY, ns.TITLE)
	else text = string.format(L["BENCH_REPLY_" .. state:upper()], ns.TITLE, r and r.name or "?") end
	return ns.CutUtf8(text, 255)
end

-- /lm suplente [on|off|palabras <words>|salir <words>]: the whisper setting from chat (officers).
ns.Slash("suplente", function(rest)
	if not officer() then ns.Chat(L.LOOT_NOT_OFFICER); return end
	local cmd, args = strtrim(tostring(rest or "")):match("^(%S*)%s*(.-)$")
	cmd = (cmd or ""):lower()
	if cmd == "on" or cmd == "si" or cmd == "sí" then SB.SetOn(true)
	elseif cmd == "off" or cmd == "no" then SB.SetOn(false)
	elseif cmd == "palabras" or cmd == "words" then SB.SetWords(args)
	elseif cmd == "salir" or cmd == "leave" then SB.SetOffWords(args) end
	ns.Chat(SB.On() and L.BENCH_STATE_ON or L.BENCH_STATE_OFF, SB.WordsText(), SB.OffWordsText())
end)

------------------------------------------------------------------ events
local ev = CreateFrame("Frame")
ev:RegisterEvent("GROUP_ROSTER_UPDATE")
ev:SetScript("OnEvent", function()
	if not ns.db then return end
	SB.Prune()
end)
