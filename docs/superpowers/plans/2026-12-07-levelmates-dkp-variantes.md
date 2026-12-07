# DKP Variants Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Give the DKP mode of LevelMates (Forever Guild) every option of the spec, each an officer's setting with a default: how items go (sealed bid as today, or a fixed price from the EPGP price table), who wins at a fixed price (most points, a roll among those who can pay, or the master), what an off-spec win pays, zero-sum (what the winner pays shared among the others present, everyone present, or those who asked), and a weekly decay applied as one entry per person from a reminder.

**Architecture:** A new file `LevelMates/DkpRules.lua` (namespace `ns.DkpRules`, local `DR`) owns two new board records — `lrd` (the DKP settings, id `rules`) and `ldd` (a week's decay mark, id `"d" .. weekStart`, any officer may rewrite it) — plus the rules, the live session's mode (`dkpfix` at a fixed price) and what that session carries in `ls.b`, fixed prices (`EP.Price` and the DKP off-spec percent), the master's order at a fixed price, the zero-sum split and its undo, the DKP decay and its reminder, and the summary sentences. Nothing is added to `lru`, `lrx`, `lk`, `la` or `lb` (older clients refuse a whole record or message with an unknown field or value): zero-sum shares and decay entries are ordinary `lk` entries of kind `adj` with deterministic ids. `Loot.lua` shares an award's DKP cost and takes the shares back with any refund of the spend; `LootSession.lua`, `LootCard.lua` and `LootWindow.lua` run the `dkpfix` session (priced buttons, the three winner rules, a roll riding on the answer, who cannot pay in grey, the cost prefilled, an unknown price typed); `LootRaid.lua` says the variants in the summary and carries the session's zero-sum data through master loot; `Board.lua` shows a DKP column on the Rules page where the EPGP column sits.

**Tech Stack:** Lua 5.1 (WoW Forever client), tests with fengari via `tools/run-lua-test.mjs` and `tools/wow-stub.lua`, network tests with `tools/lua-net.mjs`. Spec: `docs/superpowers/specs/2026-12-07-levelmates-dkp-variantes-design.md`. Model plan: `docs/superpowers/plans/2026-12-06-levelmates-epgp.md`.

Every snippet below was applied to a scratch copy of branch `feat/dkp-variantes` at `d908044` and every test in this plan passed there, together with the existing loot, EPGP, bounty and board tests and the loot network tests: the full `npm test` gave 457 `ok` lines and exit 0; the "replace" blocks quote the files as they are on that commit.

---

## Conventions for every task

- Run one Lua test: `node tools/run-lua-test.mjs LevelMates tests/<name>.test.lua` (from the repo root `/home/diego/proyectos/LevelMates`). Success prints `ok tests/<name>.test.lua`; a failure prints `LUA ERROR in tests/<name>.test.lua: …` and exits 1.
- Run one network test: `node tests/<name>.net.mjs`. Syntax of every file: `node tools/check-lua.mjs LevelMates`.
- The full suite (`npm test`) takes about 12 minutes; run it only in Task 10. Between tasks, run the new test plus the loot tests: `for t in tests/loot_*.test.lua tests/board_loot.test.lua tests/epgp_*.test.lua tests/dkp_*.test.lua; do node tools/run-lua-test.mjs LevelMates $t || break; done` (every line `ok …`).
- Comments in code are English, in the house style: plain sentences, what and why, no "we". User-facing strings go in `LevelMates/Locales/enUS.lua` **and** `LevelMates/Locales/esES.lua` (same `%s`/`%d` marks; never a `|`; no lone `%` in a string given to `ns.Say` or `string.format`). New strings are appended at the end of each file, under the comment line `-- DKP variants (spec 2026-12-07)` added in Task 2.
- Officers in tests: `STUB.guildRoles = { Tester = 2, … }` (rank 2 or lower is an officer) plus `STUB.iAmOfficer = true`; `Tester` is "me". A member: `STUB.guildRoles.Tester = 4; STUB.iAmOfficer = false; R.InvalidateGuildRoster()`. Answers in a session are heard only from guildmates: a test with more names adds them to `STUB.guildMembers`.
- Commit after each task with the message given, ending with the line `Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>`. Stay on branch `feat/dkp-variantes`.

## Compatibility rules (learned in EPGP; every task keeps them)

1. No new field or enum value in `lru`, `lrx`, `lk`, `la`, `lb`: the settings are the new record `lrd`, the weekly mark the new record `ldd`. The only extended enum is `ls.m` (`dkpfix`): an older client drops that session message and shows no card (documented in Task 10).
2. Record data fields never use `e`, `v`, `id` or `o` (they travel beside the data): `ldd` uses `at` and `x`.
3. A test that receives a record whose id already exists here gives it an explicit `v` (at most now + 300); a test that moves the server clock gives received records an explicit `e`.
4. `ns.Say` formats: its strings have no lone `%`, both languages carry the same marks and no `|`.
5. Records two officers may write with the same id converge only with a `may` letting any officer replace them: `ldd` has one, and `lk` gets one for operation ids (`ka` + 16 hex: boss points, zero-sum shares, decay entries), so two officers' copies of a share or a decay entry end as one copy everywhere (Task 3; a local rule, nothing changes on the wire).
6. Deterministic ids: a zero-sum share is `LT.OperationId("zs:" .. spendId, name)`, a decay entry `LT.OperationId("dkpdecay:" .. weekStart, name)`. `LT.Post`'s `operation` option already allows kind `adj`: no change there.
7. Where a session exists its mode decides (the book, and whether zero-sum applies), and zero-sum's `askers` are the session's answers to that item.
8. The test stub does not fire `OnTextChanged` on `SetText`: tests call `box.scripts.OnTextChanged(box, true)`. `STUB.PressPopup(1|2|3)` presses Apply / Later / Not this week.

## Decisions taken where the spec leaves room

- **`ls.b` in `dkpfix`** carries the winner rule and the off-spec percent (`winnerIndex × 1000 + percent`, `DR.PackSession`/`DR.UnpackSession`): a minimum bid means nothing at a fixed price, and so every card (even a raid member outside the guild, without `lrd`) shows the master's prices and rolls only when the rule is "roll". The master's session keeps `winner` and `osPct` from the moment it opened.
- **Roll on the answer:** a click on Main/Off-spec sends the answer at once and rolls `/roll 100`; the game's roll line sends the same answer again with `v` and `m = 100`. If the roll line never comes, the answer still counts (as "no roll", last of its group).
- **Who can pay:** balance ≥ the cost of their answer (main price, or off-spec percent). An unknown price counts as payable (it must be typed at Give).
- **Zero-sum applies** when an award charges the DKP book and the mode is DKP: the session's mode (`dkp` or `dkpfix`) when the award comes from the session, else the rules' mode. A typed cost in a council or roll session is not shared. EPGP never shares.
- **Present** is the master's group (`LR.GroupNames()`); outside a group nobody is present and nothing is shared (a hand-typed award away from the raid). **Askers** are those who gave any answer but pass in the session (in a sealed-bid session, the bidders), minus the winner; without the session's answers (a correction, an award from the history), "askers" falls back to "others".
- **A correction** of a shared award shares again (whatever the rule says now), among the new winner's others; an award that was not shared is not shared by its correction.
- **Shares carry no `f`** (the spec gives them `f` = the spend's id; left out on purpose, see below). A share is found by its id: `DR.Shares(spendId)` takes every live `lk` entry (not a refund) whose id is `LT.OperationId("zs:" .. spendId, its w)`; its reason ("Suma cero · [objeto]") says what it is. Nothing points to the spend, so `LT.Refund`'s once-per-entry check (any entry whose `f` is the spend) is unchanged and an officer on an older version can still cancel a shared award (he refunds the cost; the shares stay, to be taken back by hand or by a newer officer's refund of them).
- **Undo:** any refund of a spend takes its shares back (a cancel, a correction, and the ledger's own "Refund" on a spend entry); each share's refund points to the share (`f` = the share's id), so it is refunded once. A share whose receiver already spent the points cannot be taken back (balances never go below 0: `LOOT_LOW` is said and the officer fixes it by hand).
- **"Apply decay now"** does not check the mode itself (as EPGP's); the Rules page shows it only when the saved mode is DKP, and the reminder asks only in DKP. Generic words (Apply, Later, Not this week, the decay's state lines, "Off-spec pays (%)", "Weekly decay (%)", "Reset day", "Apply decay now", the weekdays) reuse the EPGP strings.
- **The DKP column** shows "Who wins" and "Off-spec pays (%)" only at a fixed price (as the spec says) and "Shared among" only with zero-sum on; hidden values are kept and saved as they are.
- **CHANGELOG** is English only in this repository; README gets both languages.

## File map

| File | Change |
|---|---|
| `LevelMates/DkpRules.lua` | **new**: records `lrd`, `ldd`; rules; session mode and `ls.b`; fixed price; summary text; zero-sum (split, post, shares, undo); weekly decay and reminder; the fixed price's order |
| `LevelMates/LevelMates.toc` | `DkpRules.lua` right after `Epgp.lua` |
| `LevelMates/Loot.lua` | `lk` `may` for operation ids; `LT.Refund` takes a spend's shares back; `LT.Award` shares a DKP cost; `LT.Correct` re-shares a shared award |
| `LevelMates/LootRaid.lua` | the DKP summary line from `DR.RulesText`; `LR.NextCost` and `onSlotCleared` carry the session's zero-sum data |
| `LevelMates/LootSession.lua` | `ls.m` accepts `dkpfix`; `LS.Open` opens `dkpfix` with `b` packed; words; the roll riding on an answer |
| `LevelMates/LootCard.lua` | `dkpfix` buttons "Principal (56 DKP)", "Secundario (28 DKP)", "Pasa"; roll on the answer with "roll" |
| `LevelMates/LootWindow.lua` | `dkpfix` order, grey for who cannot pay, cost prefilled, unknown price typed; zero-sum data on Give |
| `LevelMates/Board.lua` | the Rules page's DKP column; Save writes `lrd` and the reset day |
| `LevelMates/Locales/enUS.lua`, `esES.lua` | new strings |
| `tests/dkp_*.test.lua`, `tests/dkp_sync.net.mjs` | **new** tests |
| `README.md`, `CHANGELOG.md` | user docs, the mixed-versions caveat |

---

### Task 1: DkpRules.lua — its records, the settings, the session mode, the fixed price

**Files:**
- Create: `LevelMates/DkpRules.lua`
- Modify: `LevelMates/LevelMates.toc` (after the line `Epgp.lua`)
- Test: `tests/dkp_rules.test.lua`

- [ ] **Step 1: Write the failing test**

Create `tests/dkp_rules.test.lua`:

```lua
-- DKP variants (spec 2026-12-07-levelmates-dkp-variantes-design, decision 1 and Registros): the settings live in
-- lrd (never in lru, which older clients would refuse whole), defaults, officers only, clamped, unknown values kept;
-- the live session's mode (dkpfix at a fixed price) and what it carries in ls.b; a fixed price from the EPGP table
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local DR, LR, S, R, C = ns.DkpRules, ns.LootRaid, ns.Sync, ns.Roster, ns.Comm
R.InvalidateGuildRoster()
local r = DR.Rules()
assert(r.pricing == "bid" and r.winner == "balance" and r.osPct == 50 and r.zeroSum == false and r.zeroWho == "others" and r.decay == 0, "defaults")
assert(DR.SetRules({ pricing = "fixed", winner = "roll", osPct = 30, zeroSum = true, zeroWho = "askers", decay = 10 }), "saved")
r = DR.Rules()
assert(r.pricing == "fixed" and r.winner == "roll" and r.osPct == 30 and r.zeroSum and r.zeroWho == "askers" and r.decay == 10, "read back")
assert(DR.SetRules({ pricing = "auction", winner = "council", zeroWho = "nobody", osPct = 300, decay = -5 }), "odd values")
r = DR.Rules()
assert(r.pricing == "fixed" and r.winner == "roll" and r.zeroWho == "askers" and r.osPct == 100 and r.decay == 0, "unknown values kept, numbers clamped")
assert(DR.SetRules({ zeroSum = false }) and not DR.Rules().zeroSum and DR.SetRules({ zeroSum = 1 }) and DR.Rules().zeroSum, "zero-sum on and off")
local d = S.Get("lrd", "rules").d
assert(d.pr == "fixed" and d.fw == "roll" and d.os == 100 and d.zs == 1 and d.zw == "askers" and d.dc == 0, "the record's fields")
assert(S.Get("lru", "rules") == nil, "lru untouched")
-- the session's mode and what ls.b carries
assert(LR.SetRules({ mode = "dkp" }) and DR.SessionMode() == "dkpfix", "DKP at a fixed price: dkpfix")
DR.SetRules({ osPct = 30 })
assert(DR.PackSession() == 1030, "roll and 30%: " .. DR.PackSession())
local w, os = DR.UnpackSession(1030)
assert(w == "roll" and os == 30, "unpacked")
w, os = DR.UnpackSession(2100); assert(w == "master" and os == 100, "master, 100%")
w, os = DR.UnpackSession(0); assert(w == "balance" and os == 0, "balance, 0%")
w, os = DR.UnpackSession(nil); assert(w == "balance" and os == 50, "nothing: the defaults")
DR.SetRules({ pricing = "bid" })
assert(DR.SessionMode() == "dkp" and DR.SessionMode("council") == "council" and DR.SessionMode("epgp") == "epgp", "a bid stays dkp; other modes as they are")
DR.SetRules({ pricing = "fixed" })
assert(LR.SetRules({ mode = "epgp" }) and DR.SessionMode() == "epgp", "EPGP is never dkpfix")
-- a fixed price: the EPGP table's, the DKP percent for off-spec (apart from EPGP's)
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
STUB.items[9106] = "|cffa335ee|Hitem:9106::::::::60:::::::|h[Sin datos]|h|r"
assert(ns.Epgp.SetRules({ osPct = 80 }))
assert(DR.CostFor(9101, "main") == 56 and DR.CostFor(9101, "os") == 17 and DR.CostFor(9101, "os", 50) == 28, "56, 30% is 17, 50% is 28: " .. tostring(DR.CostFor(9101, "os")))
assert(DR.CostFor(9106, "main") == nil and DR.CostFor(nil, "main") == nil, "no price: nil")
assert(ns.Epgp.SetPrice(9106, 40) and DR.CostFor(9106, "main") == 40, "a special price counts")
-- a member cannot; a stranger's record is refused, an officer's taken
STUB.guildRoles.Tester = 4; STUB.iAmOfficer = false; R.InvalidateGuildRoster()
assert(not DR.SetRules({ decay = 5 }) and DR.Rules().decay == 0, "a member cannot")
local soon = GetServerTime() + 100
STUB.Receive("LVLM2", C.Encode("lrd", STUB.Rec{ id = "rules", pr = "bid", fw = "master", os = 10, zs = 0, zw = "all", dc = 50, v = soon }), "GUILD", "Mario-Testrealm")
assert(DR.Rules().decay == 0 and DR.Rules().winner == "roll", "Mario is no officer")
STUB.Receive("LVLM2", C.Encode("lrd", STUB.Rec{ id = "rules", pr = "bid", fw = "master", os = 10, zs = 0, zw = "all", dc = 20, v = soon + 1 }), "GUILD", "Ana-Testrealm")
r = DR.Rules()
assert(r.pricing == "bid" and r.winner == "master" and r.osPct == 10 and not r.zeroSum and r.zeroWho == "all" and r.decay == 20, "Ana's is taken")
print("ok")
```

- [ ] **Step 2: Run test to verify it fails**

Run: `node tools/run-lua-test.mjs LevelMates tests/dkp_rules.test.lua`
Expected: FAIL with `LUA ERROR in tests/dkp_rules.test.lua: tests/dkp_rules.test.lua:10: attempt to index a nil value (local 'DR')`.

- [ ] **Step 3: Create `LevelMates/DkpRules.lua`**

```lua
-- DkpRules.lua: the DKP mode's own settings (spec 2026-12-07), each one an officer's choice with a default: how
-- items go (a sealed bid, as before, or a fixed price from the EPGP price table), who wins at a fixed price (the most
-- points, a roll among those who can pay, or the master), what an off-spec win pays, zero-sum (what the winner pays
-- is shared among others, and between whom) and a weekly decay. The DKP book stays lk: the zero-sum shares and the
-- decay are ordinary adj entries there, so older clients sum the same balances.
-- Records, board records synced by guild outside instances and held inside:
--   lrd: the settings (id "rules"), officers only.
--   ldd: a week's decay done (id "d" .. the week's start), written before its entries; any officer may write it
--        again, so two officers applying the same week end with one copy everywhere.
-- Nothing here sends chat or whispers.
local _, ns = ...
local DR = {}
ns.DkpRules = DR
local L, C, R, S, LT = ns.L, ns.Comm, ns.Roster, ns.Sync, ns.Loot
DR.LIFE = 365 * 86400

local function me() return ns.Me() end
local function officer(name) return R.IsOfficer(name) or (name == me() and R.IAmOfficer()) end
local function changed() ns.Fire("LM_LOOT_CHANGED") end

DR.PRICINGS, DR.WINNERS, DR.ZERO_WHO = { "bid", "fixed" }, { "balance", "roll", "master" }, { "others", "all", "askers" }
local function oneOf(list, v) for _, x in ipairs(list) do if x == v then return v end end end
S.Define("lrd", { class = "board", life = DR.LIFE, writerOwns = true,
	fields = { pr = C.V.oneOf("bid", "fixed"), fw = C.V.oneOf("balance", "roll", "master"), os = C.V.int(0, 100), zs = C.V.int(0, 1),
		zw = C.V.oneOf("others", "all", "askers"), dc = C.V.int(0, 100) },
	accept = function(f, owner) return R.IsOfficer(owner) end,
	may = function(rec, who) return officer(who) end,
	onChange = changed })
-- (at, the week's start, and x, the percent: never e, v, id or o, which travel beside the data)
S.Define("ldd", { class = "board", life = DR.LIFE, fields = { at = C.V.int(0, 4000000000), x = C.V.int(1, 100) }, required = { "at", "x" },
	accept = function(f, owner) return officer(owner) end,
	may = function(rec, who) return officer(who) end,
	onChange = changed })

------------------------------------------------------------------ the rules
-- pricing ("bid" or "fixed"), winner at a fixed price ("balance", "roll", "master"), osPct (what an off-spec win
-- pays at a fixed price, % of the price; apart from EPGP's), zeroSum, zeroWho ("others", "all", "askers"), decay
-- (% a week, 0: none)
function DR.Rules()
	local rec = S.Get("lrd", "rules")
	local d = rec and rec.d or {}
	return { pricing = d.pr or "bid", winner = d.fw or "balance", osPct = d.os or 50, zeroSum = d.zs == 1, zeroWho = d.zw or "others", decay = d.dc or 0 }
end
local function clamp(v, lo, hi)
	v = tonumber(v)
	if not v then return nil end
	return math.max(lo, math.min(hi, math.floor(v)))
end
-- Officers only. Any of the six; an unknown value keeps what was there.
function DR.SetRules(r)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false end
	r = r or {}
	local cur = DR.Rules()
	cur.pricing = oneOf(DR.PRICINGS, r.pricing) or cur.pricing
	cur.winner = oneOf(DR.WINNERS, r.winner) or cur.winner
	cur.osPct = clamp(r.osPct, 0, 100) or cur.osPct
	if r.zeroSum ~= nil then cur.zeroSum = (r.zeroSum == true or r.zeroSum == 1) end
	cur.zeroWho = oneOf(DR.ZERO_WHO, r.zeroWho) or cur.zeroWho
	cur.decay = clamp(r.decay, 0, 100) or cur.decay
	return S.Put("lrd", "rules", { pr = cur.pricing, fw = cur.winner, os = cur.osPct, zs = cur.zeroSum and 1 or 0, zw = cur.zeroWho, dc = cur.decay }) and true or false
end
-- The live session's mode for the rules' mode: DKP at a fixed price is "dkpfix" (an older client refuses that
-- session whole and sees no card), the rest as they are.
function DR.SessionMode(mode)
	mode = mode or ns.LootRaid.Rules().mode
	if mode == "dkp" and DR.Rules().pricing == "fixed" then return "dkpfix" end
	return mode
end
-- A dkpfix session carries the winner rule and the off-spec percent in ls.b (a bid minimum means nothing at a fixed
-- price): winner index × 1000 + percent, so every card shows the master's prices and rolls when the rule says so.
local WINNER_CODE = { balance = 0, roll = 1, master = 2 }
function DR.PackSession()
	local r = DR.Rules()
	return WINNER_CODE[r.winner] * 1000 + r.osPct
end
function DR.UnpackSession(b)
	b = tonumber(b)
	if not b then return "balance", 50 end
	return DR.WINNERS[math.floor(b / 1000) + 1] or "balance", math.max(0, math.min(100, b % 1000))
end
-- A fixed price's cost by the answer: the EPGP table's price (formula or special price) for main, osPct of it
-- (default: the rules') for off-spec, rounded; nil without a price (it is typed, never guessed).
function DR.CostFor(item, response, osPct)
	local p = ns.Epgp.Price(item)
	if not p then return nil end
	if response == "os" then return math.floor(p * (osPct or DR.Rules().osPct) / 100 + 0.5) end
	return p
end
```

- [ ] **Step 4: Add the file to the TOC**

In `LevelMates/LevelMates.toc`, after the line `Epgp.lua`, add the line:

```
DkpRules.lua
```

- [ ] **Step 5: Run the tests**

Run: `node tools/run-lua-test.mjs LevelMates tests/dkp_rules.test.lua`
Expected: `ok tests/dkp_rules.test.lua`
Run: `node tools/check-lua.mjs LevelMates`
Expected: no syntax errors reported, exit 0.

- [ ] **Step 6: Commit**

```bash
git add LevelMates/DkpRules.lua LevelMates/LevelMates.toc tests/dkp_rules.test.lua
git commit -m "feat(dkp): the DKP settings in lrd, the week mark ldd, dkpfix sessions and fixed prices

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

---

### Task 2: The rules' summary says the variants

**Files:**
- Modify: `LevelMates/DkpRules.lua` (append)
- Modify: `LevelMates/LootRaid.lua` (`LR.RulesSummary`)
- Modify: `LevelMates/Locales/enUS.lua`, `LevelMates/Locales/esES.lua` (append)
- Test: `tests/dkp_summary.test.lua`

- [ ] **Step 1: Write the failing test**

Create `tests/dkp_summary.test.lua`:

```lua
-- The rules' summary in DKP says the variants in sentences (spec 2026-12-07, Pantallas): a sealed bid with its
-- minimum, or a fixed price from the EPGP table with who wins and the off-spec percent; zero-sum and between whom;
-- the weekly decay with EPGP's reset day; nothing of it outside DKP
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local DR, LR, EP, R, L = ns.DkpRules, ns.LootRaid, ns.Epgp, ns.Roster, ns.L
R.InvalidateGuildRoster()
assert(LR.SetRules({ mode = "dkp", minBid = 5 }))
local text = LR.RulesSummary()
assert(text:find(string.format(L.LOOT_RULE_MINBID, 5), 1, true) and not text:find(L.DKP_RULE_ZS_others, 1, true), "a sealed bid, as before: " .. text)
assert(DR.SetRules({ pricing = "fixed", winner = "balance", osPct = 50, zeroSum = true, zeroWho = "others", decay = 10 }))
text = LR.RulesSummary()
assert(text:find(string.format(L.LOOT_RULE_MODE, L.LC_MODE_dkp), 1, true), "the mode: " .. text)
assert(text:find(string.format(L.DKP_RULE_FIXED, L.DKP_WIN_balance, 50), 1, true) and not text:find(string.format(L.LOOT_RULE_MINBID, 5), 1, true), "a fixed price, no minimum bid: " .. text)
assert(text:find(L.DKP_RULE_ZS_others, 1, true) and text:find(string.format(L.DKP_RULE_DECAY, 10, L.EPGP_DAY_4), 1, true), "zero-sum and the decay: " .. text)
assert(DR.SetRules({ winner = "roll", osPct = 25, zeroWho = "askers" }) and EP.SetRules({ weekday = 3 }))
text = LR.RulesSummary()
assert(text:find(string.format(L.DKP_RULE_FIXED, L.DKP_WIN_roll, 25), 1, true) and text:find(L.DKP_RULE_ZS_askers, 1, true) and text:find(string.format(L.DKP_RULE_DECAY, 10, L.EPGP_DAY_3), 1, true), "roll, askers, Tuesday: " .. text)
assert(DR.SetRules({ winner = "master", zeroWho = "all", zeroSum = true }))
text = LR.RulesSummary()
assert(text:find(string.format(L.DKP_RULE_FIXED, L.DKP_WIN_master, 25), 1, true) and text:find(L.DKP_RULE_ZS_all, 1, true), "the master, everyone: " .. text)
assert(DR.SetRules({ zeroSum = false, decay = 0 }))
text = LR.RulesSummary()
assert(not text:find(L.DKP_RULE_ZS_all, 1, true) and not text:find(string.format(L.DKP_RULE_DECAY, 10, L.EPGP_DAY_3), 1, true), "both off: " .. text)
-- in another mode the DKP settings are not said
DR.SetRules({ zeroSum = true, decay = 10 })
assert(LR.SetRules({ mode = "council" }))
text = LR.RulesSummary()
assert(not text:find(L.DKP_RULE_ZS_all, 1, true) and not text:find(string.format(L.DKP_RULE_FIXED, L.DKP_WIN_master, 25), 1, true), "council: " .. text)
print("ok")
```

- [ ] **Step 2: Run test to verify it fails**

Run: `node tools/run-lua-test.mjs LevelMates tests/dkp_summary.test.lua`
Expected: FAIL with `tests/dkp_summary.test.lua:16: a fixed price, no minimum bid: Loot is handed out by DKP.` followed by the old summary (the minimum bid line still there).

- [ ] **Step 3: Append to `LevelMates/DkpRules.lua`**

```lua

------------------------------------------------------------------ words
-- The DKP settings in sentences, for the rules' summary: how items go, zero-sum, the decay.
function DR.RulesText(minBid)
	local r = DR.Rules()
	local out = {}
	if r.pricing == "fixed" then out[1] = string.format(L.DKP_RULE_FIXED, L["DKP_WIN_" .. r.winner], r.osPct)
	else out[1] = string.format(L.LOOT_RULE_MINBID, minBid or ns.LootRaid.Rules().minBid) end
	if r.zeroSum then out[#out + 1] = L["DKP_RULE_ZS_" .. r.zeroWho] end
	if r.decay > 0 then out[#out + 1] = string.format(L.DKP_RULE_DECAY, r.decay, L["EPGP_DAY_" .. ns.Epgp.Rules().weekday]) end
	return table.concat(out, "\n")
end
```

- [ ] **Step 4: The summary in `LevelMates/LootRaid.lua`**

In `LR.RulesSummary`, replace:

```lua
		for _, w in ipairs(LR.RESPONSES) do if r.responses[w] then names[#names + 1] = L["LS_R_" .. w] end end
		out[#out + 1] = string.format(L.LOOT_RULE_RESPONSES, table.concat(names, ", "))
		out[#out + 1] = L["LOOT_RULE_VOTERS_" .. r.voters] or ""
	elseif r.mode == "dkp" then out[#out + 1] = string.format(L.LOOT_RULE_MINBID, r.minBid)
	elseif r.mode == "epgp" then out[#out + 1] = ns.Epgp.RulesText() end
	out[#out + 1] = string.format(L.LOOT_RULE_POINTS, r.boss, r.att)
	out[#out + 1] = string.format(L.LOOT_RULE_QUALITY, L["LOOT_QUALITY_" .. r.quality] or tostring(r.quality))
```

with:

```lua
		for _, w in ipairs(LR.RESPONSES) do if r.responses[w] then names[#names + 1] = L["LS_R_" .. w] end end
		out[#out + 1] = string.format(L.LOOT_RULE_RESPONSES, table.concat(names, ", "))
		out[#out + 1] = L["LOOT_RULE_VOTERS_" .. r.voters] or ""
	elseif r.mode == "dkp" then out[#out + 1] = ns.DkpRules.RulesText(r.minBid)   -- a bid or a fixed price, zero-sum, the decay
	elseif r.mode == "epgp" then out[#out + 1] = ns.Epgp.RulesText() end
	out[#out + 1] = string.format(L.LOOT_RULE_POINTS, r.boss, r.att)
	out[#out + 1] = string.format(L.LOOT_RULE_QUALITY, L["LOOT_QUALITY_" .. r.quality] or tostring(r.quality))
```

- [ ] **Step 5: Add the strings**

Append to `LevelMates/Locales/enUS.lua`:

```lua

-- DKP variants (spec 2026-12-07)
L.DKP_RULE_FIXED = "DKP at a fixed price (the EPGP price table): %s; an off-spec win pays %d%%."
L.DKP_WIN_balance = "the one with the most points wins"; L.DKP_WIN_roll = "a roll among those who can pay decides"; L.DKP_WIN_master = "the master chooses"
L.DKP_RULE_ZS_others = "Zero-sum: what the winner pays is shared among the others present."
L.DKP_RULE_ZS_all = "Zero-sum: what the winner pays is shared among everyone present, the winner too."
L.DKP_RULE_ZS_askers = "Zero-sum: what the winner pays is shared among those who asked for the item and did not get it."
L.DKP_RULE_DECAY = "DKP decay: -%d%% every %s."
```

Append to `LevelMates/Locales/esES.lua`:

```lua

-- DKP variants (spec 2026-12-07)
L.DKP_RULE_FIXED = "DKP a precio fijo (tabla de precios de EPGP): %s; el secundario paga el %d%%."
L.DKP_WIN_balance = "gana quien tiene más saldo"; L.DKP_WIN_roll = "decide una tirada entre los que pueden pagar"; L.DKP_WIN_master = "decide el maestro"
L.DKP_RULE_ZS_others = "Suma cero: lo que paga el ganador se reparte entre los demás presentes."
L.DKP_RULE_ZS_all = "Suma cero: lo que paga el ganador se reparte entre todos los presentes, ganador incluido."
L.DKP_RULE_ZS_askers = "Suma cero: lo que paga el ganador se reparte entre los que pidieron el objeto y no se lo llevaron."
L.DKP_RULE_DECAY = "Bajada de DKP: -%d%% cada %s."
```

- [ ] **Step 6: Run the tests**

Run: `node tools/run-lua-test.mjs LevelMates tests/dkp_summary.test.lua`
Expected: `ok tests/dkp_summary.test.lua`
Run: `for t in tests/loot_raid.test.lua tests/loot_rules_page.test.lua tests/epgp_mode.test.lua tests/dkp_rules.test.lua; do node tools/run-lua-test.mjs LevelMates $t || break; done`
Expected: four `ok` lines.

- [ ] **Step 7: Commit**

```bash
git add LevelMates/DkpRules.lua LevelMates/LootRaid.lua LevelMates/Locales/enUS.lua LevelMates/Locales/esES.lua tests/dkp_summary.test.lua
git commit -m "feat(dkp): the rules' summary says the DKP variants in sentences

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

---

### Task 3: Zero-sum — the split, the shares, their undo

**Files:**
- Modify: `LevelMates/DkpRules.lua` (append)
- Modify: `LevelMates/Loot.lua` (`lk` definition, `LT.Refund`, `LT.Award`, `LT.Correct`)
- Modify: `LevelMates/Locales/enUS.lua`, `esES.lua` (append)
- Test: `tests/dkp_zerosum.test.lua`

- [ ] **Step 1: Write the failing test**

Create `tests/dkp_zerosum.test.lua`:

```lua
-- Zero-sum in DKP (spec 2026-12-07, decision 3): an award with a DKP cost shares the cost out as adj entries whose
-- ids come from the spend and the person (no f: nothing points to the spend, so an older officer can still refund
-- it): the whole part each and the rest one by one by name, so it adds up exactly; among the others
-- present, everyone present or those who asked; nobody to share with, nothing shared; a retry writes nothing twice;
-- a cancel or a correction takes the shares back; never in EPGP, with the rule off or outside DKP; two officers'
-- copies of a share converge
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local DR, LT, LR, EP, R, S, C, L = ns.DkpRules, ns.Loot, ns.LootRaid, ns.Epgp, ns.Roster, ns.Sync, ns.Comm, ns.L
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"
STUB.groupSize = 4
IsInGroup = function() return true end; IsInRaid = function() return false end
STUB.units.party1 = { name = "Mario" }; STUB.units.party2 = { name = "Luis" }; STUB.units.party3 = { name = "Ana" }
local function bal(name) return (LT.Balance(name)) end
local function shares(spend) return #DR.Shares(spend) end
local function spendOf(aw) return S.Get("la", aw).d.k end
assert(LR.SetRules({ mode = "dkp" }) and DR.SetRules({ zeroSum = true, zeroWho = "others" }))
LT.Post("Mario", 100, "adj", "inicio"); LT.Post("Luis", 50, "adj", "inicio")
-- the split itself
local sp = DR.Split(10, { "Tester", "Luis", "Ana" })
assert(#sp == 3 and sp[1].name == "Ana" and sp[1].points == 4 and sp[2].name == "Luis" and sp[2].points == 3 and sp[3].name == "Tester" and sp[3].points == 3, "10 among 3: 4, 3, 3, the rest to the first by name")
sp = DR.Split(2, { "Tester", "Luis", "Ana" })
assert(#sp == 2 and sp[1].name == "Ana" and sp[2].name == "Luis", "2 among 3: two shares of 1, no share of 0")
assert(#DR.Split(10, {}) == 0 and #DR.Split(0, { "Ana" }) == 0, "nobody, or nothing to share")

-- others: 10 from Mario to Ana 4, Luis 3, Tester 3
local aw = LT.Award(9101, "Mario", { cost = 10, proof = "manual" })
local spend = spendOf(aw)
assert(aw and bal("Mario") == 90 and bal("Ana") == 4 and bal("Luis") == 53 and bal("Tester") == 3, "shared among the others: " .. bal("Ana") .. "/" .. bal("Luis") .. "/" .. bal("Tester"))
local share = S.Get("lk", DR.ShareId(spend, "Ana"))
assert(share and share.id == LT.OperationId("zs:" .. spend, "Ana") and share.d.k == "adj" and share.d.p == 4 and share.d.f == nil and share.d.i == 9101 and share.d.r == string.format(L.DKP_ZS_REASON, "Mandoble"), "a share: adj, its id from the spend, no f, its reason")
for _, rec in ipairs(S.List("lk")) do assert(rec.d.f ~= spend, "nothing points to the spend: an older officer's refund check finds it unrefunded") end
assert(DR.HasShares(spend) and #DR.Shares(spend) == 3, "three shares")
-- a retry writes nothing twice
local before = #S.List("lk")
assert(DR.ZeroSum(spend) == 3 and #S.List("lk") == before and bal("Ana") == 4, "a retry finds them written")
-- a cancel: the spend back and every share taken back, once
assert(LT.Cancel(aw, "error"))
assert(bal("Mario") == 100 and bal("Ana") == 0 and bal("Luis") == 50 and bal("Tester") == 0, "all back: " .. bal("Mario") .. "/" .. bal("Ana") .. "/" .. bal("Luis") .. "/" .. bal("Tester"))
assert(DR.UndoShares(spend, "otra vez") == 0 and select(2, LT.Refund(spend, "otra vez")) == "done", "not twice")

-- all: 9 among the four, Mario too: Ana 3, Luis 2, Mario 2, Tester 2
DR.SetRules({ zeroWho = "all" })
local aw2 = LT.Award(9101, "Mario", { cost = 9, proof = "manual" })
assert(bal("Mario") == 93 and bal("Ana") == 3 and bal("Luis") == 52 and bal("Tester") == 2, "everyone, the winner too: " .. bal("Mario"))
-- a correction to Luis: the cost moves, the old shares go, new ones (still everyone) come
local aw3 = LT.Correct(aw2, "Luis", "era de Luis")
assert(aw3 and DR.HasShares(spendOf(aw3)), "corrected, shared again")
assert(bal("Mario") == 102 and bal("Luis") == 43 and bal("Ana") == 3 and bal("Tester") == 2, "Mario 100 + 2, Luis 50 - 9 + 2: " .. bal("Mario") .. "/" .. bal("Luis") .. "/" .. bal("Ana") .. "/" .. bal("Tester"))
LT.Cancel(aw3, "fin")
assert(bal("Mario") == 100 and bal("Luis") == 50 and bal("Ana") == 0 and bal("Tester") == 0, "cancelled: as at the start")

-- askers: those who asked and did not win; without the session's answers, as others
DR.SetRules({ zeroWho = "askers" })
LT.Award(9101, "Mario", { cost = 7, proof = "manual", askers = { "Ana", "Luis", "Mario" } })
assert(bal("Mario") == 93 and bal("Ana") == 4 and bal("Luis") == 53 and bal("Tester") == 0, "7 to Ana 4, Luis 3, not the winner nor Tester")
LT.Award(9101, "Mario", { cost = 5, proof = "manual" })
assert(bal("Mario") == 88 and bal("Ana") == 6 and bal("Luis") == 55 and bal("Tester") == 1, "no session: the others, 2, 2, 1: " .. bal("Ana") .. "/" .. bal("Luis") .. "/" .. bal("Tester"))
-- nobody to share with: only the winner asked; out of a group
local awn = LT.Award(9101, "Mario", { cost = 3, proof = "manual", askers = { "Mario" } })
assert(bal("Mario") == 85 and shares(spendOf(awn)) == 0, "only the winner asked: nothing shared")
DR.SetRules({ zeroWho = "others" })
IsInGroup = function() return false end
awn = LT.Award(9101, "Mario", { cost = 2, proof = "manual" })
assert(bal("Mario") == 83 and shares(spendOf(awn)) == 0, "no group: nothing shared")
IsInGroup = function() return true end
-- never in EPGP, with the rule off, or outside DKP
assert(LR.SetRules({ mode = "epgp" }))
local awe = LT.Award(9101, "Luis", { cost = 20, proof = "manual" })
assert(EP.IsEntry(S.Get("la", awe).d.k) and bal("Ana") == 6 and select(2, EP.Of("Luis")) == 20, "EPGP: GP, nothing shared")
assert(LR.SetRules({ mode = "council" }))
local awc = LT.Award(9101, "Mario", { cost = 1, proof = "manual" })
assert(bal("Mario") == 82 and shares(spendOf(awc)) == 0, "council: a typed cost is not shared")
assert(LR.SetRules({ mode = "dkp" }) and DR.SetRules({ zeroSum = false }))
local awo = LT.Award(9101, "Mario", { cost = 4, proof = "manual" })
assert(bal("Mario") == 78 and shares(spendOf(awo)) == 0, "rule off: nothing shared")
-- two officers' copies of a share converge: Ana's newer copy replaces mine; a plain entry stays its writer's
DR.SetRules({ zeroSum = true })
local awt = LT.Award(9101, "Mario", { cost = 3, proof = "manual" })
local st = spendOf(awt)
local sid = DR.ShareId(st, "Luis")
local newer = GetServerTime() + 100
STUB.Receive("LVLM2", C.Encode("lk", STUB.Rec{ id = sid, w = "Luis", p = 1, k = "adj", r = S.Get("lk", sid).d.r, i = 9101, v = newer }), "GUILD", "Ana-Testrealm")
assert(S.Get("lk", sid).v == newer and bal("Luis") == 56, "Ana's newer copy of the share replaced mine: " .. bal("Luis"))
STUB.Receive("LVLM2", C.Encode("lk", STUB.Rec{ id = st, w = "Mario", p = -300, k = "spend", r = "x", v = newer + 1 }), "GUILD", "Ana-Testrealm")
assert(S.Get("lk", st).d.p == -3, "a spend is not replaced by another officer")
print("ok")
```

The figures: Mario has 100 and Luis 50; the group is Tester, Mario, Luis, Ana. 10 among Ana, Luis, Tester is 3 each and 1 left, which goes to Ana (first by name): 4, 3, 3. 9 among all four is 2 each and 1 left to Ana: 3, 2, 2, 2. The correction moves the 9 to Luis (52 − 9 = 43 ≥ 0) and shares it again among all four (Mario gets 2 back); after the old spend and the old shares go back, Mario is 100 + 2 and Luis 50 − 9 + 2. With askers Ana, Luis, Mario and winner Mario, 7 goes to Ana 4 and Luis 3. 5 among the others is 1 each and 2 left: Ana 2, Luis 2, Tester 1.

- [ ] **Step 2: Run test to verify it fails**

Run: `node tools/run-lua-test.mjs LevelMates tests/dkp_zerosum.test.lua`
Expected: FAIL with `tests/dkp_zerosum.test.lua:23: attempt to call a nil value (field 'Split')`.

- [ ] **Step 3: Append to `LevelMates/DkpRules.lua`**

```lua

------------------------------------------------------------------ zero-sum
-- Who is here: my group, me first; nobody outside a group (an award typed away from the raid shares nothing).
local function present()
	local ok, grouped = pcall(IsInGroup)
	if not (ok and ns.Plain(grouped)) then return {} end
	return ns.LootRaid.GroupNames()
end
-- Those who asked for an item in a session (any answer but pass), by name: for the askers' option.
function DR.Askers(byName)
	local out = {}
	for name, r in pairs(byName or {}) do if r.r ~= "pass" then out[#out + 1] = name end end
	table.sort(out)
	return out
end
-- Who gets a share of what the winner paid, by name: others (the group but the winner), all (the winner too),
-- askers (those who asked and did not win; without a session's answers, as others).
function DR.Recipients(winner, who, askers)
	who = who or DR.Rules().zeroWho
	local list = (who == "askers" and askers) or present()
	local out, seen = {}, {}
	for _, name in ipairs(list) do
		if not seen[name] and (who == "all" or name ~= winner) then seen[name] = true; out[#out + 1] = name end
	end
	table.sort(out)
	return out
end
-- A cost split among names: the whole part each, the rest one by one to the first by name, so the shares add up to
-- the cost exactly. { { name, points } }, by name, shares of 0 left out.
function DR.Split(cost, names)
	local out, sorted = {}, {}
	for i, name in ipairs(names or {}) do sorted[i] = name end
	local n = #sorted
	cost = math.floor(tonumber(cost) or 0)
	if n == 0 or cost <= 0 then return out end
	table.sort(sorted)
	local each, rest = math.floor(cost / n), cost % n
	for i, name in ipairs(sorted) do
		local p = each + (i <= rest and 1 or 0)
		if p > 0 then out[#out + 1] = { name = name, points = p } end
	end
	return out
end
-- A share's id: from the spend and the person, the same on every try.
function DR.ShareId(spendId, name) return LT.OperationId("zs:" .. spendId, name) end
-- After a DKP spend (an award's cost): the cost shared out as adj entries, found again by their ids (they carry no
-- f: an older client's refund check would take a share pointing to the spend for its refund). opts: always (a
-- correction of a shared award: shared whatever the rule says now), who (default: the rules'), askers (a session's,
-- see DR.Askers). Returns how many shares are written (a retry finds them written and adds none).
function DR.ZeroSum(spendId, opts)
	opts = opts or {}
	if not (opts.always or DR.Rules().zeroSum) then return 0 end
	local rec = S.Get("lk", spendId)
	if not (rec and rec.d.k == "spend" and rec.d.p < 0) then return 0 end
	local d = rec.d
	local reason = ns.CutUtf8(string.format(L.DKP_ZS_REASON, d.r), 80)
	local n = 0
	for _, s in ipairs(DR.Split(-d.p, DR.Recipients(d.w, opts.who, opts.askers))) do
		if LT.Post(s.name, s.points, "adj", reason, { item = d.i, raid = d.g, operation = "zs:" .. spendId }) then n = n + 1 end
	end
	return n
end
-- A spend's shares (live entries): those whose id is the share id of the spend and their person.
function DR.Shares(spendId)
	local out = {}
	for _, rec in ipairs(S.List("lk")) do
		local d = rec.d
		if spendId and d.w and d.k ~= "refund" and rec.id == DR.ShareId(spendId, d.w) then out[#out + 1] = rec end
	end
	return out
end
function DR.HasShares(spendId) return #DR.Shares(spendId) > 0 end
-- Each share taken back with a refund, once (the refund points to the share: LT.Refund's own check). Returns how many.
function DR.UndoShares(spendId, reason)
	local n = 0
	for _, rec in ipairs(DR.Shares(spendId)) do if LT.Refund(rec.id, reason) then n = n + 1 end end
	return n
end
```

- [ ] **Step 4: Wire `LevelMates/Loot.lua`**

In the `lk` definition (an operation's entry may be replaced by any officer's newer copy), replace:

```lua
		i = C.V.int(1, 999999), g = C.V.word(24), f = C.V.word(24) },
	required = { "w", "p", "k", "r" },
	accept = function(f, owner) return officer(owner) end,
	onChange = changed })
S.Define("la", { class = "board", life = LT.AWARD_LIFE, relayMax = 500,
	fields = { i = C.V.int(1, 999999), to = C.V.text(48), b = C.V.text(60), en = C.V.int(0, 100000), s = C.V.oneOf("aw", "rc", "eq", "x", "c"),
```

with:

```lua
		i = C.V.int(1, 999999), g = C.V.word(24), f = C.V.word(24) },
	required = { "w", "p", "k", "r" },
	accept = function(f, owner) return officer(owner) end,
	-- An operation's entry (ka + 16 hex: a boss, a zero-sum share, a DKP decay) has the same id for every officer: any
	-- officer's newer copy replaces another's, so two officers writing it end with one copy on every client.
	may = function(rec, who)
		local id = tostring(rec.id)
		return rec.o == who or (officer(who) and #id == 18 and id:sub(1, 2) == "ka" and rec.d ~= nil and rec.d.k ~= "spend" and rec.d.k ~= "refund")
	end,
	onChange = changed })
S.Define("la", { class = "board", life = LT.AWARD_LIFE, relayMax = 500,
	fields = { i = C.V.int(1, 999999), to = C.V.text(48), b = C.V.text(60), en = C.V.int(0, 100000), s = C.V.oneOf("aw", "rc", "eq", "x", "c"),
```

Replace `LT.Refund` (its check unchanged; a spend's shares go back with it):

```lua
	for _, name in ipairs(names or {}) do if LT.Post(name, points, kind, reason, opts) then n = n + 1 end end
	return n
end
-- An opposite entry that points to the original; once per entry.
function LT.Refund(entryId, reason)
	local rec = S.Get("lk", entryId)
	if not rec then return false, "bad" end
	for _, r in ipairs(S.List("lk")) do if r.d.f == entryId then return false, "done" end end
	return LT.Post(rec.d.w, -rec.d.p, "refund", reason or L.LOOT_REFUND, { item = rec.d.i, raid = rec.d.g, ref = entryId })
end

-- The standings as plain text (for Discord): one line each.
```

with:

```lua
	for _, name in ipairs(names or {}) do if LT.Post(name, points, kind, reason, opts) then n = n + 1 end end
	return n
end
-- An opposite entry that points to the original; once per entry. A spend's zero-sum shares are taken back with it
-- (spec 2026-12-07).
function LT.Refund(entryId, reason)
	local rec = S.Get("lk", entryId)
	if not rec then return false, "bad" end
	for _, r in ipairs(S.List("lk")) do if r.d.f == entryId then return false, "done" end end
	local id, why = LT.Post(rec.d.w, -rec.d.p, "refund", reason or L.LOOT_REFUND, { item = rec.d.i, raid = rec.d.g, ref = entryId })
	if id and rec.d.k == "spend" and ns.DkpRules then ns.DkpRules.UndoShares(entryId, reason) end
	return id, why
end

-- The standings as plain text (for Discord): one line each.
```

Above `LT.Award`, replace the comment:

```lua
local function award(id) local rec = S.Get("la", id); return rec and rec.d, rec end
local function put(id, d) return S.Put("la", id, d) end
-- An item to someone (a click of the master looter or an officer). opts: boss, enc, proof, cost, raid, reason,
-- response (main or os, EPGP), ledger ("dkp" or "ep"; by default the mode's: EPGP charges GP). A DKP cost is a
-- spend entry first: too expensive, nothing happens. An EPGP cost is a GP entry: no balance needed.
function LT.Award(itemId, to, opts)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false, "officer" end
	opts = opts or {}
```

with:

```lua
local function award(id) local rec = S.Get("la", id); return rec and rec.d, rec end
local function put(id, d) return S.Put("la", id, d) end
-- An item to someone (a click of the master looter or an officer). opts: boss, enc, proof, cost, raid, reason,
-- response (main or os, EPGP), ledger ("dkp" or "ep"; by default the mode's: EPGP charges GP), zeroSum and askers
-- (DKP, spec 2026-12-07: nil, the rules' mode decides; true, the session was DKP; "always", a correction of a
-- shared award; false, never; askers, those who asked in the session). A DKP cost is a spend entry first: too
-- expensive, nothing happens; with zero-sum on it is then shared out. An EPGP cost is a GP entry: no balance needed.
function LT.Award(itemId, to, opts)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false, "officer" end
	opts = opts or {}
```

At the end of `LT.Award`, replace:

```lua
	end
	local id = newId("a")
	if not put(id, { i = itemId, to = to, b = opts.boss, en = opts.enc, s = "aw", pf = opts.proof or "manual", c = opts.cost or 0, g = opts.raid, f = opts.ref, k = entry, at = time() }) then return false, "bad" end
	return id
end
-- An award's cost back, from whichever book charged it (an lk entry, or an le one in EPGP).
```

with:

```lua
	end
	local id = newId("a")
	if not put(id, { i = itemId, to = to, b = opts.boss, en = opts.enc, s = "aw", pf = opts.proof or "manual", c = opts.cost or 0, g = opts.raid, f = opts.ref, k = entry, at = time() }) then return false, "bad" end
	if entry and ledger ~= "ep" and ns.DkpRules then
		local zs = opts.zeroSum
		if zs == nil then zs = ns.LootRaid and ns.LootRaid.Rules().mode == "dkp" end
		if zs then ns.DkpRules.ZeroSum(entry, { always = zs == "always", askers = opts.askers }) end
	end
	return id
end
-- An award's cost back, from whichever book charged it (an lk entry, or an le one in EPGP).
```

In `LT.Correct`, replace:

```lua
	if not d or not LT.NEXT[d.s].c then return false end
	-- The book comes from the entry id (EPGP entries are made with prefix "e", DKP ones "k"): known even if the entry has not synced here.
	local ledger = d.k and (d.k:sub(1, 1) == "e" and "ep" or "dkp") or nil
	local n = LT.Award(d.i, newTo, { boss = d.b, enc = d.en, proof = "manual", cost = d.c, raid = d.g, ref = id, reason = reason, ledger = ledger })
	if not n then return false end
	move(id, "c", { r = reason })
	if d.k then LT.RefundAny(d.k, reason) end
```

with:

```lua
	if not d or not LT.NEXT[d.s].c then return false end
	-- The book comes from the entry id (EPGP entries are made with prefix "e", DKP ones "k"): known even if the entry has not synced here.
	local ledger = d.k and (d.k:sub(1, 1) == "e" and "ep" or "dkp") or nil
	local shared = ledger == "dkp" and ns.DkpRules and ns.DkpRules.HasShares(d.k)   -- shared before: shared again, to the new winner's others
	local n = LT.Award(d.i, newTo, { boss = d.b, enc = d.en, proof = "manual", cost = d.c, raid = d.g, ref = id, reason = reason, ledger = ledger, zeroSum = shared and "always" or false })
	if not n then return false end
	move(id, "c", { r = reason })
	if d.k then LT.RefundAny(d.k, reason) end
```

- [ ] **Step 5: Add the string**

Append to `LevelMates/Locales/enUS.lua`:

```lua
L.DKP_ZS_REASON = "Zero-sum · %s"
```

Append to `LevelMates/Locales/esES.lua`:

```lua
L.DKP_ZS_REASON = "Suma cero · %s"
```

- [ ] **Step 6: Run the tests**

Run: `node tools/run-lua-test.mjs LevelMates tests/dkp_zerosum.test.lua`
Expected: `ok tests/dkp_zerosum.test.lua`
Run: `for t in tests/loot_*.test.lua tests/board_loot.test.lua tests/epgp_*.test.lua tests/bounty_*.test.lua tests/dkp_*.test.lua; do node tools/run-lua-test.mjs LevelMates $t || break; done`
Expected: every line `ok …` (DKP awards, refunds, EPGP and bounties unchanged).
Run: `node tests/dkp_failover.net.mjs && node tests/loot_reload_ids.net.mjs && node tests/epgp_sync.net.mjs`
Expected: three `ok` lines.

- [ ] **Step 7: Commit**

```bash
git add LevelMates/DkpRules.lua LevelMates/Loot.lua LevelMates/Locales/enUS.lua LevelMates/Locales/esES.lua tests/dkp_zerosum.test.lua
git commit -m "feat(dkp): zero-sum: an award's DKP cost shared among the others, everyone or the askers; undone with its refund

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

---

### Task 4: The weekly DKP decay and its reminder

**Files:**
- Modify: `LevelMates/DkpRules.lua` (append)
- Modify: `LevelMates/Locales/enUS.lua`, `esES.lua` (append)
- Test: `tests/dkp_decay.test.lua`

- [ ] **Step 1: Write the failing test**

Create `tests/dkp_decay.test.lua`:

```lua
-- The weekly DKP decay (spec 2026-12-07, decision 4): an officer's click writes the week's mark (ldd) and then one
-- adj entry per person with points, -floor(balance × % / 100), none when that is 0; once a week (the mark, then
-- ids made from the week and the person, so a second officer collides); any officer's copy of the mark replaces
-- another's; the reminder (Apply, Later, Not this week) asks officers in DKP outside instances once a session for
-- a week, never in EPGP; members cannot apply it
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local DR, LT, LR, EP, R, S, C, L = ns.DkpRules, ns.Loot, ns.LootRaid, ns.Epgp, ns.Roster, ns.Sync, ns.Comm, ns.L
R.InvalidateGuildRoster()
local function bal(name) return (LT.Balance(name)) end
local function decayEntries(start, name) local n = 0; for _, rec in ipairs(S.List("lk")) do if rec.d.w == name and rec.id == LT.OperationId("dkpdecay:" .. start, name) then n = n + 1 end end; return n end
LT.Post("Mario", 100, "adj", "inicio"); LT.Post("Luis", 55, "adj", "inicio"); LT.Post("Ana", 9, "adj", "inicio")
LT.Post("Pedro", 20, "adj", "inicio"); LT.Post("Pedro", -20, "spend", "Casco")
assert(LR.SetRules({ mode = "dkp" }))
local ok, why = DR.ApplyDecay()
assert(not ok and why == "off", "0% by default: off")
assert(DR.SetRules({ decay = 10 }))
local week = EP.WeekStart()
local id, n = DR.ApplyDecay()
assert(id == "d" .. week and n == 2, "the mark and two entries: " .. tostring(id) .. " " .. tostring(n))
assert(bal("Mario") == 90 and bal("Luis") == 50 and bal("Ana") == 9 and bal("Pedro") == 0, "10 and 5 off; 0.9 rounds to nothing; 0 stays: " .. bal("Luis") .. "/" .. bal("Ana"))
local e = S.Get("lk", LT.OperationId("dkpdecay:" .. week, "Mario"))
assert(e and e.d.k == "adj" and e.d.p == -10 and e.d.r == string.format(L.DKP_DECAY_REASON, 10), "Mario's entry")
local mark = DR.DecayOf(week)
assert(mark and mark.d.at == week and mark.d.x == 10 and mark.o == ns.Me(), "the week's mark")
ok, why = DR.ApplyDecay()
assert(not ok and why == "done" and bal("Mario") == 90, "once a week")

-- next week: Ana's entry for Mario arrived before her mark; my click writes the mark and collides on Mario (records
-- received while the clock is moved carry an expiry far enough ahead: STUB.Rec's is a day)
STUB.serverSkew = 7 * 86400
local week2 = EP.WeekStart()
assert(week2 == week + 604800, "the next week")
STUB.Receive("LVLM2", C.Encode("lk", STUB.Rec{ id = LT.OperationId("dkpdecay:" .. week2, "Mario"), w = "Mario", p = -9, k = "adj", r = string.format(L.DKP_DECAY_REASON, 10), e = GetServerTime() + 60 * 86400 }), "GUILD", "Ana-Testrealm")
assert(bal("Mario") == 81, "Ana's entry for Mario")
id, n = DR.ApplyDecay()
assert(id == "d" .. week2 and n == 1 and bal("Mario") == 81 and bal("Luis") == 45 and decayEntries(week2, "Mario") == 1, "Mario keeps Ana's single entry, Luis gets mine: " .. tostring(n) .. " " .. bal("Mario"))
-- Ana's newer copy of the mark replaces mine; a member's mark is refused
local newer = GetServerTime() + 100
STUB.Receive("LVLM2", C.Encode("ldd", STUB.Rec{ id = "d" .. week2, at = week2, x = 10, v = newer, e = GetServerTime() + 60 * 86400 }), "GUILD", "Ana-Testrealm")
assert(DR.DecayOf(week2).v == newer, "Ana's copy taken: " .. tostring(DR.DecayOf(week2).v))
local week3 = week2 + 604800
STUB.Receive("LVLM2", C.Encode("ldd", STUB.Rec{ id = "d" .. week3, at = week3, x = 10 }), "GUILD", "Mario-Testrealm")
assert(not DR.DecayOf(week3), "Mario is no officer")

-- the reminder: DKP only, a decay above 0, outside instances
STUB.serverSkew = 14 * 86400
assert(EP.WeekStart() == week3, "the third week")
DR.SetRules({ decay = 0 })
assert(not DR.DecayDue(), "0%: no reminder")
DR.SetRules({ decay = 10 })
assert(LR.SetRules({ mode = "epgp" }))
assert(not DR.DecayDue(), "EPGP: no DKP reminder")
assert(LR.SetRules({ mode = "dkp" }))
assert(DR.DecayDue() and not EP.DecayDue(), "DKP: the DKP reminder, not EPGP's")
STUB.inInstance = true
assert(not DR.DecayDue(), "inside an instance: no reminder")
STUB.inInstance = nil
STUB.lastPopup = nil
assert(DR.CheckDecay() and STUB.lastPopup == "LEVELMATES_DKP_DECAY", "asked")
assert(not DR.CheckDecay(), "once a session for a week")
STUB.PressPopup(2)   -- later: nothing written, asked again next session
assert(DR.DecayDue() and not DR.DecayOf(week3), "later: still due")
DR.asked = nil   -- a new session
assert(DR.CheckDecay())
STUB.PressPopup(3)   -- not this week
assert(not DR.DecayDue() and not DR.DecayOf(week3), "silenced for this week on this client")
STUB.serverSkew = 21 * 86400
local week4 = EP.WeekStart()
assert(DR.DecayDue() and DR.CheckDecay(), "the week after: asked again")
STUB.PressPopup(1)   -- apply
assert(not DR.DecayDue() and DR.DecayOf(week4) and bal("Mario") == 73 and bal("Luis") == 41, "applied from the reminder: " .. bal("Mario") .. "/" .. bal("Luis"))
-- members are never asked and cannot apply
STUB.serverSkew = 28 * 86400
STUB.guildRoles.Tester = 4; STUB.iAmOfficer = false; R.InvalidateGuildRoster()
assert(not DR.DecayDue() and not DR.ApplyDecay() and bal("Mario") == 73, "a member: no reminder, no decay")
print("ok")
```

The figures: 10 % of Mario's 100 is 10, of Luis's 55 is 5 (5.5 floored), of Ana's 9 is 0 (no entry), Pedro has 0 (no entry). The next week Ana's entry for Mario (−9) is already here, so mine for Mario (−8, from 81) collides and is not written; Luis 50 → 45. In the fourth week Mario 81 → 73 and Luis 45 → 41. Ana's entry carries an explicit expiry: `STUB.Rec`'s default (one day) would expire it once the clock moves three weeks, and Mario would read 90.

- [ ] **Step 2: Run test to verify it fails**

Run: `node tools/run-lua-test.mjs LevelMates tests/dkp_decay.test.lua`
Expected: FAIL with `tests/dkp_decay.test.lua:17: attempt to call a nil value (field 'ApplyDecay')`.

- [ ] **Step 3: Append to `LevelMates/DkpRules.lua`**

```lua

------------------------------------------------------------------ the weekly decay
-- One a week, on EPGP's reset day (lre.wd, EP.WeekStart): each person with points above 0 gets an adj entry of
-- -floor(balance × percent / 100) (none when that is 0). Entries, not a multiplier as in EPGP, so older clients
-- see the same balances. The week's mark (ldd) is written first; each entry's id comes from the week and the
-- person, so a second officer's click finds the mark ("done") or collides ("conflict") and writes nothing.
local function markId(start) return "d" .. tostring(start) end
-- The mark of the week that started at start, or nil.
function DR.DecayOf(start) return S.Get("ldd", markId(start)) end
-- The decay of the week that started at start (default: this week's), an officer's click. Returns the mark's id and
-- how many entries were written, or false and why ("officer", "off", "done", "bad").
function DR.ApplyDecay(start)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false, "officer" end
	local pct = DR.Rules().decay
	if pct <= 0 then return false, "off" end
	start = tonumber(start) or ns.Epgp.WeekStart()
	local id = markId(start)
	if S.Get("ldd", id) then return false, "done" end
	if not S.Put("ldd", id, { at = start, x = pct }) then return false, "bad" end
	local reason = string.format(L.DKP_DECAY_REASON, pct)
	local n = 0
	for _, s in ipairs(LT.Standings()) do
		local cut = math.floor(s.total * pct / 100)
		if cut > 0 and LT.Post(s.name, -cut, "adj", reason, { operation = "dkpdecay:" .. start }) then n = n + 1 end
	end
	return id, n
end
-- Is the reminder due: an officer outside instances, in DKP, a decay above 0, nobody applied this week's, not
-- silenced here for it. Returns true and the week's start.
function DR.DecayDue()
	if not (DR.Rules().decay > 0 and ns.LootRaid.Rules().mode == "dkp" and officer(me())) then return false end
	local ok, inside = pcall(IsInInstance)
	if ok and ns.Plain(inside) then return false end
	local start = ns.Epgp.WeekStart()
	if DR.DecayOf(start) or (ns.char and ns.char.dkpSkip == start) then return false end
	return true, start
end
-- The reminder, once a session for a week: Apply, Later (asked again next session), Not this week.
DR.asked = nil
function DR.CheckDecay()
	local due, start = DR.DecayDue()
	if not due or DR.asked == start then return false end
	DR.asked = start
	StaticPopupDialogs["LEVELMATES_DKP_DECAY"] = StaticPopupDialogs["LEVELMATES_DKP_DECAY"] or {
		text = L.DKP_DECAY_ASK, button1 = L.EPGP_DECAY_APPLY, button2 = L.EPGP_DECAY_LATER, button3 = L.EPGP_DECAY_SKIP,
		timeout = 0, whileDead = true, hideOnEscape = true,
		OnAccept = function(_, data) if DR.ApplyDecay(data) then ns.Say(L.EPGP_DECAY_DONE, DR.Rules().decay) end end,
		OnCancel = function() end,
		OnAlt = function(_, data) if ns.char then ns.char.dkpSkip = data end end,
	}
	StaticPopup_Show("LEVELMATES_DKP_DECAY", tostring(DR.Rules().decay), nil, start)
	return true
end
ns.On("LM_WORLD", function()
	ns.Every("dkpDecay", 3600, DR.CheckDecay)   -- a reset passing while playing
	C_Timer.After(10, DR.CheckDecay)
end)
```

- [ ] **Step 4: Add the strings**

Append to `LevelMates/Locales/enUS.lua`:

```lua
L.DKP_DECAY_REASON = "Weekly decay of %d%%"
L.DKP_DECAY_ASK = "This week's DKP decay (%s%%) has not been applied. Apply it now?"
```

Append to `LevelMates/Locales/esES.lua`:

```lua
L.DKP_DECAY_REASON = "Bajada semanal del %d%%"
L.DKP_DECAY_ASK = "La bajada semanal de DKP (%s%%) de esta semana está sin aplicar. ¿La aplicas ahora?"
```

- [ ] **Step 5: Run the tests**

Run: `node tools/run-lua-test.mjs LevelMates tests/dkp_decay.test.lua`
Expected: `ok tests/dkp_decay.test.lua`
Run: `for t in tests/epgp_decay.test.lua tests/epgp_rules_page.test.lua tests/dkp_*.test.lua; do node tools/run-lua-test.mjs LevelMates $t || break; done`
Expected: every line `ok …`.

- [ ] **Step 6: Commit**

```bash
git add LevelMates/DkpRules.lua LevelMates/Locales/enUS.lua LevelMates/Locales/esES.lua tests/dkp_decay.test.lua
git commit -m "feat(dkp): the weekly DKP decay as one entry per person, once a week, and the officers' reminder

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

---

### Task 5: The live session at a fixed price — card, master's window, Give

**Files:**
- Modify: `LevelMates/DkpRules.lua` (append)
- Modify: `LevelMates/LootSession.lua` (`LS.MODES`, schema `ls`, `LS.Open`, `LS.Word`, `LS.WordsOf`, `LS.StartRoll`, the roll line)
- Modify: `LevelMates/LootCard.lua` (`LC.Answer`, `LC.Refresh`)
- Modify: `LevelMates/LootWindow.lua` (`LW.Refresh`, `LW.Give`)
- Modify: `LevelMates/Locales/enUS.lua`, `esES.lua` (append)
- Test: `tests/dkp_fixed_session.test.lua`, `tests/dkp_fixed_roll.test.lua`

- [ ] **Step 1: Write the failing tests**

Create `tests/dkp_fixed_session.test.lua` (the "most points" rule):

```lua
-- A fixed DKP price in the live session (spec 2026-12-07, decision 2 and Pantallas), the "most points" rule: the
-- session goes out as dkpfix with the rule and the off-spec percent in b; the master's window orders main who can
-- pay (most points first), main who cannot (grey), off-spec who can, off-spec who cannot, the silent, passes, ties
-- by name; the cost comes from each answer and can be changed; Give spends DKP and refuses who cannot pay; an
-- unknown price must be typed (0 gives it free); the card shows "Main (56 DKP)", "Off-spec (28 DKP)" and Pass
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4, Sara = 4, Pedro = 4, Bea = 4, Luz = 4 }; STUB.iAmOfficer = true
for _, n in ipairs({ "Sara", "Pedro", "Bea", "Luz" }) do STUB.guildMembers[n] = true end
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local DR, LT, LW, LS, LC, LR, C, L, R, S = ns.DkpRules, ns.Loot, ns.LootWindow, ns.LootSession, ns.LootCard, ns.LootRaid, ns.Comm, ns.L, ns.Roster, ns.Sync
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
STUB.items[9103] = "|cffa335ee|Hitem:9103::::::::60:::::::|h[Misterio]|h|r"   -- no item info: no known price
local function sentAfter(n, kind, chatType) local out = {}; for i = n + 1, #STUB.sent do local k, f = C.Decode(STUB.sent[i].msg); if k == kind and (not chatType or STUB.sent[i].chatType == chatType) then f._to = STUB.sent[i].target; out[#out + 1] = f end end; return out end
local function shown() local out = {}; for _, r in ipairs(LW.rows) do if r:IsShown() then out[#out + 1] = r end end; return out end
local function names(rows) local t = {}; for _, r in ipairs(rows) do t[#t + 1] = r.candidate.name end; return table.concat(t, ",") end
C_PartyInfo = { GetLootMethod = function() return 2 end }; Enum.LootMethod = { Master = 2 }
STUB.inInstance = true; STUB.groupSize = 8
IsInGroup = function() return true end; IsInRaid = function() return false end
local party = { "Mario", "Ana", "Luis", "Sara", "Pedro", "Bea", "Luz" }
for i, n in ipairs(party) do STUB.units["party" .. i] = { name = n } end
local corpse = { 9101, 9103 }
GetNumLootItems = function() return #corpse end
GetLootSlotLink = function(i) return STUB.items[corpse[i]] end
GetLootSlotInfo = function() return 134400, "x", 1, 0, 4 end
GetMasterLootCandidate = nil; GiveMasterLoot = nil   -- no master loot list here: Give records the award by hand
for name, p in pairs({ Mario = 100, Ana = 60, Luis = 30, Sara = 40, Pedro = 40, Bea = 10, Luz = 20 }) do LT.Post(name, p, "adj", "inicio") end
assert(LR.SetRules({ mode = "dkp" }) and DR.SetRules({ pricing = "fixed", winner = "balance", osPct = 50 }))

-- the master's side
local n = #STUB.sent
STUB.Fire("LOOT_OPENED")
local sid = LS.session.id
local ls = sentAfter(n, "ls", "PARTY")
assert(LS.session.mode == "dkpfix" and #ls >= 1 and ls[#ls].m == "dkpfix" and ls[#ls].b == 50 and LS.session.winner == "balance" and LS.session.osPct == 50, "a dkpfix session announced, b = 50")
local function answer(name, item, r) STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = item, r = r }), "WHISPER", name .. "-Testrealm") end
answer("Mario", 9101, "main"); answer("Ana", 9101, "main"); answer("Luis", 9101, "main")
answer("Sara", 9101, "os"); answer("Pedro", 9101, "os"); answer("Bea", 9101, "os"); answer("Luz", 9101, "pass")
answer("Mario", 9103, "main")
LW.Select(1)
local rows = shown()
assert(names(rows) == "Mario,Ana,Luis,Pedro,Sara,Bea,Tester,Luz", "the order: " .. names(rows))
assert(not rows[1].cantPay and not rows[2].cantPay and rows[3].cantPay and not rows[4].cantPay and rows[6].cantPay and not rows[7].cantPay, "who cannot pay is marked (grey)")
assert(rows[1].cost:GetText() == "56" and rows[3].cost:GetText() == "56" and rows[4].cost:GetText() == "28" and rows[6].cost:GetText() == "28", "the cost from each answer")
assert(rows[1].resp.text == L.EPGP_R_main and rows[4].resp.text == L.EPGP_R_os, "the answers' words: " .. tostring(rows[4].resp.text))
assert(LW.head.text == L.LW_HEAD and tostring(rows[1].points.text) == "100", "points, as in DKP")
-- who cannot pay cannot get it; the master changes Mario's cost and gives it
assert(LW.Give(rows[3]) == false and LT.Balance("Luis") == 30, "Luis cannot pay 56")
rows[1].cost:SetText("50"); rows[1].cost.scripts.OnTextChanged(rows[1].cost, true)
LW.Refresh()
assert(shown()[1].cost:GetText() == "50", "a typed cost stays")
assert(LW.Give(shown()[1]), "given")
local a = LT.History()[1]
assert(a.to == "Mario" and a.c == 50 and LT.Balance("Mario") == 50 and S.Get("lk", a.k).d.k == "spend" and S.Get("lk", a.k).d.p == -50, "50 DKP spent")
-- an unknown price: refused while the box is empty; a typed 0 gives it free
rows = shown()
assert(rows[1].candidate.name == "Mario" and rows[1].cost:GetText() == "", "Mario, no price")
assert(LW.Give(rows[1]) == false and LT.History()[1].i == 9101, "refused while empty")
rows[1].cost:SetText("0"); rows[1].cost.scripts.OnTextChanged(rows[1].cost, true)
assert(LW.Give(shown()[1]) and LT.History()[1].i == 9103 and LT.History()[1].c == 0 and LT.History()[1].k == nil and LT.Balance("Mario") == 50, "given free")
LS.Close(); STUB.Fire("LOOT_CLOSED")

-- a sealed bid is still the sealed bid
assert(DR.SetRules({ pricing = "bid" }))
corpse = { 9101 }
STUB.Fire("LOOT_OPENED")
assert(LS.session.mode == "dkp" and LS.session.winner == nil, "pricing bid: a dkp session")
LS.Close(); STUB.Fire("LOOT_CLOSED")

-- the candidate's side
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna1", m = "dkpfix", i = "9101", b = 50, t = 0 }), "PARTY", "Ana-Testrealm")
local card = LC.Rows()[1]
assert(card.main:IsShown() and card.os:IsShown() and card.pass:IsShown() and not card.bid:IsShown() and not card.bidBox:IsShown() and not card.minor:IsShown() and not card.roll100:IsShown(), "main, off-spec, pass")
assert(card.main:GetText() == string.format(L.DKP_BTN_MAIN, 56) and card.os:GetText() == string.format(L.DKP_BTN_OS, 28), "the prices: " .. tostring(card.main:GetText()))
assert(LC.from.text:find(L.LC_MODE_dkpfix, 1, true), "the card says the mode: " .. tostring(LC.from.text))
n = #STUB.sent
STUB.rolled = nil
card.os.scripts.OnClick(card.os)
local lb = sentAfter(n, "lb", "WHISPER")
assert(#lb == 1 and lb[1].r == "os" and lb[1]._to == "Ana" and STUB.rolled == nil, "off-spec whispered, no roll with the most points")
assert(LC.Rows()[1].status.text:find(L.EPGP_R_os, 1, true), "the card says off-spec: " .. tostring(LC.Rows()[1].status.text))
STUB.Receive("LVLM2", C.Encode("lc", { s = "sAna1" }), "PARTY", "Ana-Testrealm")
-- the master's percent, not mine: 30% makes the off-spec button 17
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna2", m = "dkpfix", i = "9101", b = 30, t = 0 }), "PARTY", "Ana-Testrealm")
assert(LC.Rows()[1].os:GetText() == string.format(L.DKP_BTN_OS, 17), "the session's percent: " .. tostring(LC.Rows()[1].os:GetText()))
print("ok")
```

The order: Mario (main, 100 ≥ 56) and Ana (main, 60 ≥ 56) by balance; Luis (main, 30 < 56); Pedro and Sara (off-spec, 40 ≥ 28, the same balance: by name); Bea (off-spec, 10 < 28); Tester (silent); Luz (pass).

Create `tests/dkp_fixed_roll.test.lua` (the "roll" and "master" rules):

```lua
-- A fixed DKP price decided by a roll or by the master (spec 2026-12-07, decision 2): with "roll" a click on Main or
-- Off-spec sends the answer and rolls /roll 100, whose number follows as the same answer with v and m = 100; the
-- master's window keeps the groups (who can pay first) and orders each by the roll, highest first, no roll last;
-- with "master" each group goes by name; the answers show their roll
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4, Sara = 4, Pedro = 4 }; STUB.iAmOfficer = true
for _, n in ipairs({ "Sara", "Pedro" }) do STUB.guildMembers[n] = true end
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local DR, LT, LW, LS, LC, LR, C, L, R = ns.DkpRules, ns.Loot, ns.LootWindow, ns.LootSession, ns.LootCard, ns.LootRaid, ns.Comm, ns.L, ns.Roster
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
local function sentAfter(n, kind, chatType) local out = {}; for i = n + 1, #STUB.sent do local k, f = C.Decode(STUB.sent[i].msg); if k == kind and (not chatType or STUB.sent[i].chatType == chatType) then f._to = STUB.sent[i].target; out[#out + 1] = f end end; return out end
local function shown() local out = {}; for _, r in ipairs(LW.rows) do if r:IsShown() then out[#out + 1] = r end end; return out end
local function names(rows) local t = {}; for _, r in ipairs(rows) do t[#t + 1] = r.candidate.name end; return table.concat(t, ",") end
C_PartyInfo = { GetLootMethod = function() return 2 end }; Enum.LootMethod = { Master = 2 }
STUB.inInstance = true; STUB.groupSize = 6
IsInGroup = function() return true end; IsInRaid = function() return false end
for i, n in ipairs({ "Mario", "Ana", "Luis", "Sara", "Pedro" }) do STUB.units["party" .. i] = { name = n } end
GetNumLootItems = function() return 1 end
GetLootSlotLink = function() return STUB.items[9101] end
GetLootSlotInfo = function() return 134400, "x", 1, 0, 4 end
GetMasterLootCandidate = nil; GiveMasterLoot = nil
for name, p in pairs({ Mario = 100, Ana = 60, Luis = 30, Sara = 40, Pedro = 40 }) do LT.Post(name, p, "adj", "inicio") end
assert(LR.SetRules({ mode = "dkp" }) and DR.SetRules({ pricing = "fixed", winner = "roll", osPct = 50 }))

-- the master's side, roll: Ana 90 and Mario 40 can pay; Luis rolled 99 but has 30; off-spec Pedro rolled 10, Sara has no roll yet
local n = #STUB.sent
STUB.Fire("LOOT_OPENED")
local sid = LS.session.id
local ls = sentAfter(n, "ls", "PARTY")
assert(ls[#ls].m == "dkpfix" and ls[#ls].b == 1050 and LS.session.winner == "roll", "roll and 50% in b: " .. tostring(ls[#ls].b))
local function answer(name, r, v) STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9101, r = r, v = v or 0, m = v and 100 or nil }), "WHISPER", name .. "-Testrealm") end
answer("Mario", "main", 40); answer("Ana", "main", 90); answer("Luis", "main", 99); answer("Pedro", "os", 10); answer("Sara", "os")
LW.Select(1)
local rows = shown()
assert(names(rows) == "Ana,Mario,Luis,Pedro,Sara,Tester", "by the roll within each group: " .. names(rows))
assert(rows[1].resp.text == L.EPGP_R_main .. " · " .. string.format(L.LS_ROLL_OF, 90, 100) and rows[5].resp.text == L.EPGP_R_os, "the roll beside the answer: " .. tostring(rows[1].resp.text))
assert(rows[3].cantPay and not rows[1].cantPay and rows[1].cost:GetText() == "56" and rows[4].cost:GetText() == "28", "Luis cannot pay; the costs")
assert(LW.Give(rows[1]) and LT.Balance("Ana") == 4, "Ana gets it for 56")
LS.Close(); STUB.Fire("LOOT_CLOSED")

-- the master decides: the groups stay, each by name
assert(DR.SetRules({ winner = "master" }))
n = #STUB.sent
STUB.Fire("LOOT_OPENED")
sid = LS.session.id
ls = sentAfter(n, "ls", "PARTY")
assert(ls[#ls].b == 2050 and LS.session.winner == "master", "master in b")
answer("Mario", "main"); answer("Ana", "main"); answer("Luis", "main"); answer("Sara", "os"); answer("Pedro", "os")
LW.Select(1)
rows = shown()
assert(names(rows) == "Mario,Ana,Luis,Pedro,Sara,Tester", "Ana has 4 now and joins Luis among those who cannot pay; by name within each group: " .. names(rows))
assert(not rows[1].cantPay and rows[2].cantPay and rows[3].cantPay and not rows[4].cantPay, "Ana and Luis in grey")
LS.Close(); STUB.Fire("LOOT_CLOSED")

-- the candidate's side: with "roll", the click answers and rolls; the number follows
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna1", m = "dkpfix", i = "9101", b = 1050, t = 0 }), "PARTY", "Ana-Testrealm")
local card = LC.Rows()[1]
n = #STUB.sent
STUB.rolled = nil
card.main.scripts.OnClick(card.main)
local lb = sentAfter(n, "lb", "WHISPER")
assert(#lb == 1 and lb[1].r == "main" and lb[1].m == nil and STUB.rolled and STUB.rolled[1] == 1 and STUB.rolled[2] == 100, "main sent at once, and /roll 100")
STUB.Fire("CHAT_MSG_SYSTEM", string.format(RANDOM_ROLL_RESULT, "Tester", 77, 1, 100))
lb = sentAfter(n, "lb", "WHISPER")
assert(#lb == 2 and lb[2].r == "main" and lb[2].v == 77 and lb[2].m == 100 and lb[2]._to == "Ana", "then main with the roll")
assert(LC.Rows()[1].status.text:find(string.format(L.LS_ROLL_OF, 77, 100), 1, true), "the card says the roll: " .. tostring(LC.Rows()[1].status.text))
STUB.Receive("LVLM2", C.Encode("lc", { s = "sAna1" }), "PARTY", "Ana-Testrealm")
-- with "master" no roll
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna2", m = "dkpfix", i = "9101", b = 2050, t = 0 }), "PARTY", "Ana-Testrealm")
card = LC.Rows()[1]
STUB.rolled = nil
n = #STUB.sent
card.main.scripts.OnClick(card.main)
assert(#sentAfter(n, "lb", "WHISPER") == 1 and STUB.rolled == nil, "the master decides: no roll")
print("ok")
```

The order with "roll": Ana (90) before Mario (40), both able to pay 56 (with "most points" Mario would be first); Luis rolled 99 but has 30; Pedro (10) before Sara (no roll). With "master", after Ana paid 56 (60 → 4): Mario can pay; Ana (4) and Luis (30) cannot, by name (by balance Luis would come first); Pedro, Sara.

- [ ] **Step 2: Run the tests to verify they fail**

Run: `node tools/run-lua-test.mjs LevelMates tests/dkp_fixed_session.test.lua`
Expected: FAIL with `tests/dkp_fixed_session.test.lua:36: a dkpfix session announced, b = 50`.
Run: `node tools/run-lua-test.mjs LevelMates tests/dkp_fixed_roll.test.lua`
Expected: FAIL with `tests/dkp_fixed_roll.test.lua:32: roll and 50% in b: 1` (a sealed-bid session with the minimum bid 1).

- [ ] **Step 3: The order — append to `LevelMates/DkpRules.lua`**

```lua

------------------------------------------------------------------ the fixed price's order
-- The master's list at a fixed price (decision 2): main who can pay, main who cannot, off-spec who can, off-spec
-- who cannot, the silent, passes. Within each group: balance (most first) with "balance", the roll (highest first,
-- no roll last) with "roll", only the name with "master"; ties by name. An unknown price counts as payable (it is
-- typed at Give). Sorts list ({ name }) in place and marks each entry's cantPay; returns { [name] = { group, cost } }.
function DR.Group(answer, cost, balance)
	local r = answer and answer.r
	if r == "main" or r == "os" then return (r == "main" and 1 or 3) + ((cost == nil or balance >= cost) and 0 or 1) end
	if r == "pass" then return 6 end
	return 5
end
function DR.Order(list, answerOf, item, winner, osPct)
	local info = {}
	for _, c in ipairs(list) do
		local a = answerOf(c.name)
		local cost = DR.CostFor(item, a and a.r == "os" and "os" or "main", osPct)
		local balance = LT.Balance(c.name)
		local group = DR.Group(a, cost, balance)
		info[c.name] = { group = group, cost = cost, balance = balance, roll = (a and a.m and a.v) or -1 }
		c.cantPay = group == 2 or group == 4
	end
	table.sort(list, function(x, y)
		local a, b = info[x.name], info[y.name]
		if a.group ~= b.group then return a.group < b.group end
		if winner == "roll" then if a.roll ~= b.roll then return a.roll > b.roll end
		elseif winner ~= "master" then if a.balance ~= b.balance then return a.balance > b.balance end end
		return x.name < y.name
	end)
	return info
end
```

- [ ] **Step 4: The session in `LevelMates/LootSession.lua`**

Replace the modes and the `ls` schema:

```lua
ns.LootSession = LS
local L, C, R = ns.L, ns.Comm, ns.Roster
LS.RETRY, LS.HOLD = 30, 600
LS.MODES = { council = true, dkp = true, roll = true, epgp = true }

-- m = "epgp" (spec 2026-12-06): an older client refuses the whole message and sees no card, so in EPGP the raid
-- needs this version
C.SCHEMA.ls = { s = C.V.word(16), m = C.V.oneOf("council", "dkp", "roll", "epgp"), i = C.V.idlist(80), b = C.V.int(0, 100000), t = C.V.int(0, 600) }; C.REQUIRED.ls = { "s", "m", "i" }
C.SCHEMA.lb = { s = C.V.word(16), i = C.V.int(1, 999999), r = C.V.oneOf("bis", "main", "minor", "os", "tm", "pass", "bid", "roll"), v = C.V.int(0, 100000), n = C.V.text(60), m = C.V.int(0, 100) }; C.REQUIRED.lb = { "s", "i", "r" }
-- the council: a vote to the master (lv), and the master's relay of an item's answers and tally to the council (lq)
C.SCHEMA.lv = { s = C.V.word(16), i = C.V.int(1, 999999), to = C.V.text(48) }; C.REQUIRED.lv = { "s", "i", "to" }
```

with:

```lua
ns.LootSession = LS
local L, C, R = ns.L, ns.Comm, ns.Roster
LS.RETRY, LS.HOLD = 30, 600
LS.MODES = { council = true, dkp = true, roll = true, epgp = true, dkpfix = true }

-- m = "epgp" (spec 2026-12-06) and m = "dkpfix" (DKP at a fixed price, spec 2026-12-07; b then carries the winner
-- rule and the off-spec percent, DkpRules.PackSession): an older client refuses the whole message and sees no card,
-- so in those modes the raid needs this version
C.SCHEMA.ls = { s = C.V.word(16), m = C.V.oneOf("council", "dkp", "roll", "epgp", "dkpfix"), i = C.V.idlist(80), b = C.V.int(0, 100000), t = C.V.int(0, 600) }; C.REQUIRED.ls = { "s", "m", "i" }
C.SCHEMA.lb = { s = C.V.word(16), i = C.V.int(1, 999999), r = C.V.oneOf("bis", "main", "minor", "os", "tm", "pass", "bid", "roll"), v = C.V.int(0, 100000), n = C.V.text(60), m = C.V.int(0, 100) }; C.REQUIRED.lb = { "s", "i", "r" }
-- the council: a vote to the master (lv), and the master's relay of an item's answers and tally to the council (lq)
C.SCHEMA.lv = { s = C.V.word(16), i = C.V.int(1, 999999), to = C.V.text(48) }; C.REQUIRED.lv = { "s", "i", "to" }
```

In `LS.Open`, replace:

```lua
	local rules = ns.LootRaid.Rules()
	local s = LS.session
	if not s then
		s = { id = string.format("s%x%x", time() % 1000000, math.random(0, 4095)), mode = rules.mode, minBid = rules.minBid, items = {}, responses = {}, openedAt = nowS() }
		LS.session = s
	end
	local have = {}
```

with:

```lua
	local rules = ns.LootRaid.Rules()
	local s = LS.session
	if not s then
		local mode, b = ns.DkpRules.SessionMode(rules.mode), rules.minBid
		if mode == "dkpfix" then b = ns.DkpRules.PackSession() end   -- a fixed price: b says who wins and what off-spec pays
		s = { id = string.format("s%x%x", time() % 1000000, math.random(0, 4095)), mode = mode, minBid = b, items = {}, responses = {}, openedAt = nowS() }
		if mode == "dkpfix" then s.winner, s.osPct = ns.DkpRules.UnpackSession(b) end   -- kept for the session: a rule changed later does not move it
		LS.session = s
	end
	local have = {}
```

Replace the start of `LS.Word`:

```lua
	local s = LS.session
	return LS.RankOf(s and s.responses[item] and s.responses[item][name])
end
-- An answer's word: in EPGP, main and off-spec are "principal" and "secundario".
function LS.Word(r, mode)
	if mode == "epgp" and (r == "main" or r == "os") then return L["EPGP_R_" .. r] end
	return L["LS_R_" .. r] or r
end
-- EPGP's rank of an answer: main, off-spec, the silent, passes last (PR decides within each: LootWindow).
```

with:

```lua
	local s = LS.session
	return LS.RankOf(s and s.responses[item] and s.responses[item][name])
end
-- An answer's word: in EPGP and at a fixed DKP price, main and off-spec are "principal" and "secundario".
function LS.Word(r, mode)
	if (mode == "epgp" or mode == "dkpfix") and (r == "main" or r == "os") then return L["EPGP_R_" .. r] end
	return L["LS_R_" .. r] or r
end
-- EPGP's rank of an answer: main, off-spec, the silent, passes last (PR decides within each: LootWindow).
```

At the end of `LS.WordsOf`, replace:

```lua
	if r.r == "bid" then text = string.format(L.LS_BID_OF, r.v or 0)
	elseif r.r == "roll" then text = string.format(L.LS_ROLL_OF, r.v or 0, r.m or 100)
	else text = LS.Word(r.r, mode) end
	if r.n and r.n ~= "" then text = text .. " · " .. r.n end
	return text
end
```

with:

```lua
	if r.r == "bid" then text = string.format(L.LS_BID_OF, r.v or 0)
	elseif r.r == "roll" then text = string.format(L.LS_ROLL_OF, r.v or 0, r.m or 100)
	else text = LS.Word(r.r, mode) end
	if mode == "dkpfix" and r.m and r.r ~= "roll" then text = text .. " · " .. string.format(L.LS_ROLL_OF, r.v or 0, r.m) end   -- the roll that rode on the answer
	if r.n and r.n ~= "" then text = text .. " · " .. r.n end
	return text
end
```

Replace the start of `LS.StartRoll`:

```lua
	rollPattern = "^" .. escaped:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)") .. "$"
	return rollPattern
end
function LS.StartRoll(item, max)
	if not LS.offer then return false end
	pendingRoll = { item = item, max = max, at = GetTime() }
	if RandomRoll then pcall(RandomRoll, 1, max) end
	ns.Fire("LM_LOOT_SESSION")
	return true
```

with:

```lua
	rollPattern = "^" .. escaped:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)") .. "$"
	return rollPattern
end
-- response: the answer the roll rides on (a fixed DKP price decided by a roll: main or os, spec 2026-12-07); without
-- it the answer is the roll itself.
function LS.StartRoll(item, max, response)
	if not LS.offer then return false end
	pendingRoll = { item = item, max = max, at = GetTime(), response = response }
	if RandomRoll then pcall(RandomRoll, 1, max) end
	ns.Fire("LM_LOOT_SESSION")
	return true
```

In the roll line's handler, replace:

```lua
	if not who or ns.ShortName(who) ~= me() or tonumber(hi) ~= pendingRoll.max then return end
	local p = pendingRoll
	pendingRoll = nil
	LS.Answer(p.item, "roll", tonumber(v), nil, tonumber(hi))
end)

------------------------------------------------------------------ hearing the group
```

with:

```lua
	if not who or ns.ShortName(who) ~= me() or tonumber(hi) ~= pendingRoll.max then return end
	local p = pendingRoll
	pendingRoll = nil
	LS.Answer(p.item, p.response or "roll", tonumber(v), nil, tonumber(hi))
end)

------------------------------------------------------------------ hearing the group
```

- [ ] **Step 5: The card in `LevelMates/LootCard.lua`**

In `LC.Answer`, replace:

```lua
function LC.Answer(r, kind, v)
	if not r.item then return end
	local ok, why = LS.Answer(r.item, kind, v)
	if ok then LC.Refresh()
	elseif why == "min" then r.status:SetText(string.format(L.LS_MIN_BID, LS.offer and LS.offer.minBid or 0)) end   -- said on the line too
end
```

with:

```lua
function LC.Answer(r, kind, v)
	if not r.item then return end
	local ok, why = LS.Answer(r.item, kind, v)
	local o = LS.offer
	if ok and o and o.mode == "dkpfix" and (kind == "main" or kind == "os") and ns.DkpRules.UnpackSession(o.minBid) == "roll" then
		LS.StartRoll(r.item, 100, kind)   -- a roll decides: the game's /roll 100, and its number goes after the answer
	end
	if ok then LC.Refresh()
	elseif why == "min" then r.status:SetText(string.format(L.LS_MIN_BID, LS.offer and LS.offer.minBid or 0)) end   -- said on the line too
end
```

In `LC.Refresh`, the line of a sent answer: replace:

```lua
				elseif mine.ack and mine.ack.ok == 1 then words = words .. " · " .. L.LS_ACK_OK end
				r.status:SetText(string.format(L.LC_SENT, words))
			elseif mine then
				r.status:SetText(string.format(L.LC_SENT, mine.r == "roll" and string.format(L.LS_ROLL_OF, mine.v or 0, mine.m or 100) or LS.Word(mine.r, o.mode)))
			elseif LS.RollPending(item) then
				r.status:SetText(L.LC_ROLLING)
			else
```

with:

```lua
				elseif mine.ack and mine.ack.ok == 1 then words = words .. " · " .. L.LS_ACK_OK end
				r.status:SetText(string.format(L.LC_SENT, words))
			elseif mine then
				r.status:SetText(string.format(L.LC_SENT, mine.r == "roll" and string.format(L.LS_ROLL_OF, mine.v or 0, mine.m or 100) or (o.mode == "dkpfix" and LS.WordsOf(mine, o.mode)) or LS.Word(mine.r, o.mode)))
			elseif LS.RollPending(item) then
				r.status:SetText(L.LC_ROLLING)
			else
```

In `LC.Refresh`, after the EPGP buttons: replace:

```lua
					local main, os = ns.Epgp.CostFor(item, "main"), ns.Epgp.CostFor(item, "os")
					r.main:SetText(main and string.format(L.EPGP_BTN_MAIN, main) or L.EPGP_R_main); r.main:SetWidth(118); r.main:Show()
					r.os:SetText(os and string.format(L.EPGP_BTN_OS, os) or L.EPGP_R_os); r.os:SetWidth(118); r.os:Show()
				else if rs.bis then r.bis:Show() end; if rs.main then r.main:Show() end; if rs.minor then r.minor:Show() end; if rs.os then r.os:Show() end; if rs.tm then r.tm:Show() end end
			end
			-- the answer buttons sit right of each other, only the ones on: re-anchor the chain
```

with:

```lua
					local main, os = ns.Epgp.CostFor(item, "main"), ns.Epgp.CostFor(item, "os")
					r.main:SetText(main and string.format(L.EPGP_BTN_MAIN, main) or L.EPGP_R_main); r.main:SetWidth(118); r.main:Show()
					r.os:SetText(os and string.format(L.EPGP_BTN_OS, os) or L.EPGP_R_os); r.os:SetWidth(118); r.os:Show()
				elseif o.mode == "dkpfix" then   -- a fixed DKP price: the same, in DKP, with the master's off-spec percent
					local _, pct = ns.DkpRules.UnpackSession(o.minBid)
					local main, os = ns.DkpRules.CostFor(item, "main", pct), ns.DkpRules.CostFor(item, "os", pct)
					r.main:SetText(main and string.format(L.DKP_BTN_MAIN, main) or L.EPGP_R_main); r.main:SetWidth(118); r.main:Show()
					r.os:SetText(os and string.format(L.DKP_BTN_OS, os) or L.EPGP_R_os); r.os:SetWidth(118); r.os:Show()
				else if rs.bis then r.bis:Show() end; if rs.main then r.main:Show() end; if rs.minor then r.minor:Show() end; if rs.os then r.os:Show() end; if rs.tm then r.tm:Show() end end
			end
			-- the answer buttons sit right of each other, only the ones on: re-anchor the chain
```

- [ ] **Step 6: The master's window in `LevelMates/LootWindow.lua`**

In `LW.Refresh`, replace:

```lua
	elseif it then list = candidates(it.slot) end
	local answerOf = function(name) if council then return it and council.answers[it.id] and council.answers[it.id][name] end; local s = LS.session; return s and it and s.responses[it.id] and s.responses[it.id][name] end
	local epgp = LS.session and LS.session.mode == "epgp"
	LW.head:SetText(epgp and L.LW_HEAD_EPGP or L.LW_HEAD)
	if it and epgp then   -- EPGP: main, off-spec, the silent, passes; PR within each (under the minimum EP last)
		local EP = ns.Epgp
```

with:

```lua
	elseif it then list = candidates(it.slot) end
	local answerOf = function(name) if council then return it and council.answers[it.id] and council.answers[it.id][name] end; local s = LS.session; return s and it and s.responses[it.id] and s.responses[it.id][name] end
	local epgp = LS.session and LS.session.mode == "epgp"
	local fixed = LS.session and LS.session.mode == "dkpfix"
	LW.head:SetText(epgp and L.LW_HEAD_EPGP or L.LW_HEAD)
	if it and epgp then   -- EPGP: main, off-spec, the silent, passes; PR within each (under the minimum EP last)
		local EP = ns.Epgp
```

Still in `LW.Refresh`, the sort: replace:

```lua
			if ra ~= rb then return ra < rb end
			return EP.Before(book[a.name], book[b.name], min)
		end)
	elseif it and (LS.session or council) then   -- answered first, by what they said; the silent next; passes last
		table.sort(list, function(a, b)
			local ra, va = LS.RankOf(answerOf(a.name))
```

with:

```lua
			if ra ~= rb then return ra < rb end
			return EP.Before(book[a.name], book[b.name], min)
		end)
	elseif it and fixed then   -- a fixed DKP price: main, off-spec (who can pay first in each), the silent, passes
		ns.DkpRules.Order(list, answerOf, it.id, LS.session.winner, LS.session.osPct)
	elseif it and (LS.session or council) then   -- answered first, by what they said; the silent next; passes last
		table.sort(list, function(a, b)
			local ra, va = LS.RankOf(answerOf(a.name))
```

In the rows loop, the name's colour: replace:

```lua
			r.name:SetText(c.name)
			local col = RAID_CLASS_COLORS and R.mates[c.name] and RAID_CLASS_COLORS[R.mates[c.name].class or ""]
			if col then r.name:SetTextColor(SK.Ink(col.r, col.g, col.b)) else r.name:SetTextColor(SK.Ink(1, 1, 1)) end   -- in ink: the page is parchment
			r.points:SetText(epgp and ns.Epgp.FmtPR(select(3, ns.Epgp.Of(c.name))) or LT.Balance(c.name))
			r.plus:SetText(LT.PlusOne(c.name))
			local prio = wanted[c.name] and ns.Wishlist.PriorityOf(c.name, it.id)
```

with:

```lua
			r.name:SetText(c.name)
			local col = RAID_CLASS_COLORS and R.mates[c.name] and RAID_CLASS_COLORS[R.mates[c.name].class or ""]
			if col then r.name:SetTextColor(SK.Ink(col.r, col.g, col.b)) else r.name:SetTextColor(SK.Ink(1, 1, 1)) end   -- in ink: the page is parchment
			r.cantPay = fixed and c.cantPay or nil
			if r.cantPay then r.name:SetTextColor(0.5, 0.5, 0.5) end   -- grey: the price is more than their points
			r.points:SetText(epgp and ns.Epgp.FmtPR(select(3, ns.Epgp.Of(c.name))) or LT.Balance(c.name))
			r.plus:SetText(LT.PlusOne(c.name))
			local prio = wanted[c.name] and ns.Wishlist.PriorityOf(c.name, it.id)
```

In the rows loop, the cost: replace:

```lua
			r.worn:SetText(il and tostring(il) or "")
			local answer = answerOf(c.name)
			r.resp:SetText(LS.WordsOf(answer, LS.session and LS.session.mode))
			if epgp then   -- the cost of this answer, unless the master typed another for this candidate
				local want = ns.Epgp.CostFor(it.id, answer and answer.r == "os" and "os" or "main")
				r.cost:SetText((it.typed and it.typed[c.name]) or (want and tostring(want) or "")); r.epgpCost = true
			elseif r.epgpCost then r.cost:SetText(""); r.epgpCost = nil end   -- a later DKP session must not charge it
			local votes = count[c.name] or 0
```

with:

```lua
			r.worn:SetText(il and tostring(il) or "")
			local answer = answerOf(c.name)
			r.resp:SetText(LS.WordsOf(answer, LS.session and LS.session.mode))
			if epgp or fixed then   -- the cost of this answer, unless the master typed another for this candidate
				local response = answer and answer.r == "os" and "os" or "main"
				local want = epgp and ns.Epgp.CostFor(it.id, response) or ns.DkpRules.CostFor(it.id, response, LS.session.osPct)
				r.cost:SetText((it.typed and it.typed[c.name]) or (want and tostring(want) or "")); r.epgpCost = true
			elseif r.epgpCost then r.cost:SetText(""); r.epgpCost = nil end   -- a later DKP session must not charge it
			local votes = count[c.name] or 0
```

In `LW.Give`, replace:

```lua
	local LS = ns.LootSession
	local epgp = LS.session and LS.session.mode == "epgp"
	if epgp and (text == nil or text == "") then ns.Say(L.EPGP_COST_NEEDED); return false end   -- an unknown price is typed, not guessed (0 gives it free)
	local ledger = LS.session and (LS.session.mode == "epgp" and "ep" or "dkp") or nil   -- the book follows the session's mode, not today's rules
	local answer = LS.session and LS.session.responses[it.id] and LS.session.responses[it.id][c.name]
	local response = epgp and (answer and answer.r == "os" and "os" or "main") or nil
```

with:

```lua
	local LS = ns.LootSession
	local epgp = LS.session and LS.session.mode == "epgp"
	if epgp and (text == nil or text == "") then ns.Say(L.EPGP_COST_NEEDED); return false end   -- an unknown price is typed, not guessed (0 gives it free)
	if LS.session and LS.session.mode == "dkpfix" and (text == nil or text == "") then ns.Say(L.DKP_COST_NEEDED); return false end   -- the same at a fixed DKP price
	local ledger = LS.session and (LS.session.mode == "epgp" and "ep" or "dkp") or nil   -- the book follows the session's mode, not today's rules
	local answer = LS.session and LS.session.responses[it.id] and LS.session.responses[it.id][c.name]
	local response = epgp and (answer and answer.r == "os" and "os" or "main") or nil
```

- [ ] **Step 7: Add the strings**

Append to `LevelMates/Locales/enUS.lua`:

```lua
L.LC_MODE_dkpfix = "DKP, fixed price"
L.DKP_BTN_MAIN = "Main (%d DKP)"; L.DKP_BTN_OS = "Off-spec (%d DKP)"
L.DKP_COST_NEEDED = "This item has no known price yet: type its cost in DKP (0 to give it free)."
```

Append to `LevelMates/Locales/esES.lua`:

```lua
L.LC_MODE_dkpfix = "DKP a precio fijo"
L.DKP_BTN_MAIN = "Principal (%d DKP)"; L.DKP_BTN_OS = "Secundario (%d DKP)"
L.DKP_COST_NEEDED = "Este objeto aún no tiene precio conocido: escribe su coste en DKP (0 para darlo gratis)."
```

- [ ] **Step 8: Run the tests**

Run: `node tools/run-lua-test.mjs LevelMates tests/dkp_fixed_session.test.lua && node tools/run-lua-test.mjs LevelMates tests/dkp_fixed_roll.test.lua`
Expected: `ok tests/dkp_fixed_session.test.lua` and `ok tests/dkp_fixed_roll.test.lua`
Run: `for t in tests/loot_*.test.lua tests/board_loot.test.lua tests/epgp_*.test.lua tests/dkp_*.test.lua; do node tools/run-lua-test.mjs LevelMates $t || break; done`
Expected: every line `ok …` (council, DKP bids, rolls and EPGP sessions unchanged).

- [ ] **Step 9: Commit**

```bash
git add LevelMates/DkpRules.lua LevelMates/LootSession.lua LevelMates/LootCard.lua LevelMates/LootWindow.lua LevelMates/Locales/enUS.lua LevelMates/Locales/esES.lua tests/dkp_fixed_session.test.lua tests/dkp_fixed_roll.test.lua
git commit -m "feat(dkp): fixed-price sessions (dkpfix): priced buttons, three winner rules, a roll on the answer, who cannot pay in grey

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

---

### Task 6: Zero-sum through the live session

**Files:**
- Modify: `LevelMates/LootWindow.lua` (`LW.Give`)
- Modify: `LevelMates/LootRaid.lua` (`LR.NextCost`, `onSlotCleared`)
- Test: `tests/dkp_zerosum_session.test.lua`

- [ ] **Step 1: Write the failing test**

Create `tests/dkp_zerosum_session.test.lua`:

```lua
-- Zero-sum through the live session (spec 2026-12-07, decision 3; lesson: the session decides): a sealed-bid award
-- given by hand shares the winning bid among the others present; at a fixed price given by master loot, "askers"
-- shares it among those who answered main or off-spec in the session and did not win; a cancel takes it back; a
-- council session does not share even after the rules switch to DKP
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local DR, LT, LW, LS, LR, C, R, S = ns.DkpRules, ns.Loot, ns.LootWindow, ns.LootSession, ns.LootRaid, ns.Comm, ns.Roster, ns.Sync
R.InvalidateGuildRoster()
STUB.items[9001] = "|cffa335ee|Hitem:9001::::::::60:::::::|h[Objeto 9001]|h|r"
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
local function shown() local out = {}; for _, r in ipairs(LW.rows) do if r:IsShown() then out[#out + 1] = r end end; return out end
local function bal(name) return (LT.Balance(name)) end
C_PartyInfo = { GetLootMethod = function() return 2 end }; Enum.LootMethod = { Master = 2 }
STUB.inInstance = true; STUB.groupSize = 4
IsInGroup = function() return true end; IsInRaid = function() return false end
STUB.units.party1 = { name = "Mario" }; STUB.units.party2 = { name = "Luis" }; STUB.units.party3 = { name = "Ana" }
local corpse = { 9001 }
GetNumLootItems = function() return #corpse end
GetLootSlotLink = function(i) return STUB.items[corpse[i]] end
GetLootSlotInfo = function() return 134400, "x", 1, 0, 4 end
GetMasterLootCandidate = nil; GiveMasterLoot = nil
LT.Post("Mario", 100, "adj", "inicio"); LT.Post("Luis", 50, "adj", "inicio")
assert(LR.SetRules({ mode = "dkp" }) and DR.SetRules({ pricing = "bid", zeroSum = true, zeroWho = "others" }))

-- a sealed bid: Mario's 30 to Ana, Luis and Tester, 10 each
STUB.Fire("LOOT_OPENED")
local sid = LS.session.id
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9001, r = "bid", v = 30 }), "WHISPER", "Mario-Testrealm")
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9001, r = "pass" }), "WHISPER", "Luis-Testrealm")
LW.Select(1)
local row = shown()[1]
assert(row.candidate.name == "Mario", "Mario's bid first")
row.cost:SetText("30"); row.cost.scripts.OnTextChanged(row.cost, true)
assert(LW.Give(row), "given")
assert(bal("Mario") == 70 and bal("Ana") == 10 and bal("Luis") == 60 and bal("Tester") == 10, "the bid shared among the others: " .. bal("Mario") .. "/" .. bal("Ana") .. "/" .. bal("Luis") .. "/" .. bal("Tester"))
LS.Close(); STUB.Fire("LOOT_CLOSED")

-- a fixed price by master loot, among those who asked: Mario main and Ana off-spec asked, Luis passed; Mario wins, Ana gets the 56
assert(DR.SetRules({ pricing = "fixed", winner = "balance", zeroWho = "askers" }))
corpse = { 9101 }
local candidates = { "Tester", "Mario", "Luis", "Ana" }
GetMasterLootCandidate = function(slot, index) return candidates[index] end
GiveMasterLoot = function() end
STUB.Fire("LOOT_OPENED")
sid = LS.session.id
assert(LS.session.mode == "dkpfix", "a fixed price")
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9101, r = "main" }), "WHISPER", "Mario-Testrealm")
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9101, r = "os" }), "WHISPER", "Ana-Testrealm")
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9101, r = "pass" }), "WHISPER", "Luis-Testrealm")
LW.Select(1)
row = shown()[1]
assert(row.candidate.name == "Mario" and row.cost:GetText() == "56", "Mario, 56")
assert(LW.Give(row), "master loot from the click")
STUB.Fire("LOOT_SLOT_CLEARED", 1); STUB.Fire("LOOT_CLOSED")
local a = LT.History()[1]
assert(a.to == "Mario" and a.c == 56 and a.pf == "ml", "the award from the hand-over")
assert(bal("Mario") == 14 and bal("Ana") == 66 and bal("Luis") == 60 and bal("Tester") == 10, "the 56 to Ana alone: " .. bal("Mario") .. "/" .. bal("Ana") .. "/" .. bal("Luis"))
assert(#DR.Shares(a.k) == 1 and DR.Shares(a.k)[1].d.w == "Ana", "one share")
-- a cancel takes it back
assert(LT.Cancel(a.id, "error"))
assert(bal("Mario") == 70 and bal("Ana") == 10, "back: " .. bal("Mario") .. "/" .. bal("Ana"))
LS.Close()

-- a council session does not share, even after the rules switch to DKP mid-session
assert(LR.SetRules({ mode = "council" }))
GetMasterLootCandidate = nil; GiveMasterLoot = nil
corpse = { 9001 }
STUB.Fire("LOOT_OPENED")
sid = LS.session.id
assert(LS.session.mode == "council", "council")
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9001, r = "main" }), "WHISPER", "Mario-Testrealm")
assert(LR.SetRules({ mode = "dkp" }))
LW.Select(1)
row = shown()[1]
row.cost:SetText("6"); row.cost.scripts.OnTextChanged(row.cost, true)
assert(row.candidate.name == "Mario" and LW.Give(row), "given with a typed cost")
assert(bal("Mario") == 64 and bal("Ana") == 10 and bal("Luis") == 60 and #DR.Shares(LT.History()[1].k) == 0, "charged, not shared")
print("ok")
```

The figures: Mario's bid of 30 gives 10 to each of Ana, Luis and Tester (Mario 70, Luis 60). At the fixed price Mario (70 ≥ 56) wins; Mario (main) and Ana (off-spec) asked, Luis passed, so the 56 go to Ana alone (10 → 66, Mario 14). The cancel brings back 70 and 10. The council award charges 6 (70 → 64) and shares nothing.

- [ ] **Step 2: Run test to verify it fails**

Run: `node tools/run-lua-test.mjs LevelMates tests/dkp_zerosum_session.test.lua`
Expected: FAIL with `tests/dkp_zerosum_session.test.lua:59: the 56 to Ana alone: 14/29/79` (master loot loses the session's answers, so "askers" falls back to the others: 19, 19 and 18).

- [ ] **Step 3: Give passes the session's zero-sum data — `LevelMates/LootWindow.lua`**

In `LW.Give`, replace:

```lua
	local ledger = LS.session and (LS.session.mode == "epgp" and "ep" or "dkp") or nil   -- the book follows the session's mode, not today's rules
	local answer = LS.session and LS.session.responses[it.id] and LS.session.responses[it.id][c.name]
	local response = epgp and (answer and answer.r == "os" and "os" or "main") or nil
	if not epgp and cost > 0 and LT.Balance(c.name) < cost then ns.Say(L.LOOT_LOW, c.name, LT.Balance(c.name)); return false end   -- GP needs no balance
	if GiveMasterLoot and c.index then
		LR.NextCost(it.slot, cost, response, ledger)
		local ok = pcall(GiveMasterLoot, it.slot, c.index)
		if not ok then LR.NextCost(it.slot, nil, nil, nil); ns.Say(L.LW_GIVE_FAILED); return false end
		return true
	end
	local boss = LR.BossNow()
	local raid = LR.raid
	local id = LT.Award(it.id, c.name, { cost = cost, boss = boss and boss.name, enc = boss and boss.id, proof = "manual", raid = raid and raid.id, response = response, ledger = ledger })
	if id then
		if ns.LootSession then ns.LootSession.Awarded(it.id, c.name, cost) end
		for k, x in ipairs(LW.items) do if x == it then table.remove(LW.items, k); break end end
```

with:

```lua
	local ledger = LS.session and (LS.session.mode == "epgp" and "ep" or "dkp") or nil   -- the book follows the session's mode, not today's rules
	local answer = LS.session and LS.session.responses[it.id] and LS.session.responses[it.id][c.name]
	local response = epgp and (answer and answer.r == "os" and "os" or "main") or nil
	-- zero-sum (spec 2026-12-07): the session's mode says whether this is DKP, its answers who asked for the item
	local share = LS.session and { zeroSum = LS.session.mode == "dkp" or LS.session.mode == "dkpfix", askers = ns.DkpRules.Askers(LS.session.responses[it.id]) } or nil
	if not epgp and cost > 0 and LT.Balance(c.name) < cost then ns.Say(L.LOOT_LOW, c.name, LT.Balance(c.name)); return false end   -- GP needs no balance
	if GiveMasterLoot and c.index then
		LR.NextCost(it.slot, cost, response, ledger, share)
		local ok = pcall(GiveMasterLoot, it.slot, c.index)
		if not ok then LR.NextCost(it.slot, nil, nil, nil, nil); ns.Say(L.LW_GIVE_FAILED); return false end
		return true
	end
	local boss = LR.BossNow()
	local raid = LR.raid
	local id = LT.Award(it.id, c.name, { cost = cost, boss = boss and boss.name, enc = boss and boss.id, proof = "manual", raid = raid and raid.id, response = response, ledger = ledger,
		zeroSum = share and share.zeroSum, askers = share and share.askers })
	if id then
		if ns.LootSession then ns.LootSession.Awarded(it.id, c.name, cost) end
		for k, x in ipairs(LW.items) do if x == it then table.remove(LW.items, k); break end end
```

- [ ] **Step 4: Master loot carries it — `LevelMates/LootRaid.lua`**

Replace `LR.NextCost`:

```lua
function LR.BossNow() return bossNow() end
function LR.GroupNames() return groupNames() end
-- The cost the master looter's window set for a slot before giving it (LootWindow): the award carries it.
local nextCost, nextResponse, nextLedger = {}, {}, {}
function LR.NextCost(slot, cost, response, ledger) nextCost[slot] = cost; nextResponse[slot] = response; nextLedger[slot] = ledger end

------------------------------------------------------------------ master loot
local slots, given, recorded, hooked = {}, {}, {}, false
```

with:

```lua
function LR.BossNow() return bossNow() end
function LR.GroupNames() return groupNames() end
-- The cost the master looter's window set for a slot before giving it (LootWindow): the award carries it.
-- share: { zeroSum, askers } from the session, for zero-sum (spec 2026-12-07).
local nextCost, nextResponse, nextLedger, nextShare = {}, {}, {}, {}
function LR.NextCost(slot, cost, response, ledger, share) nextCost[slot] = cost; nextResponse[slot] = response; nextLedger[slot] = ledger; nextShare[slot] = share end

------------------------------------------------------------------ master loot
local slots, given, recorded, hooked = {}, {}, {}, false
```

In `onSlotCleared`, replace:

```lua
	recorded[key] = GetTime()
	local boss = bossNow()
	local r = raid()
	local cost, response, ledger = nextCost[slot], nextResponse[slot], nextLedger[slot]; nextCost[slot], nextResponse[slot], nextLedger[slot] = nil, nil, nil
	local id = LT.Award(s.id, ns.ShortName(to), { boss = boss and boss.name, enc = boss and boss.id, proof = "ml", cost = cost, raid = r and r.id, response = response, ledger = ledger })
	if id then LT.Confirm(id, "ml"); if ns.LootSession then ns.LootSession.Awarded(s.id, ns.ShortName(to), cost) end end
end
```

with:

```lua
	recorded[key] = GetTime()
	local boss = bossNow()
	local r = raid()
	local cost, response, ledger, share = nextCost[slot], nextResponse[slot], nextLedger[slot], nextShare[slot]
	nextCost[slot], nextResponse[slot], nextLedger[slot], nextShare[slot] = nil, nil, nil, nil
	local id = LT.Award(s.id, ns.ShortName(to), { boss = boss and boss.name, enc = boss and boss.id, proof = "ml", cost = cost, raid = r and r.id, response = response, ledger = ledger,
		zeroSum = share and share.zeroSum, askers = share and share.askers })
	if id then LT.Confirm(id, "ml"); if ns.LootSession then ns.LootSession.Awarded(s.id, ns.ShortName(to), cost) end end
end
```

- [ ] **Step 5: Run the tests**

Run: `node tools/run-lua-test.mjs LevelMates tests/dkp_zerosum_session.test.lua`
Expected: `ok tests/dkp_zerosum_session.test.lua`
Run: `for t in tests/loot_*.test.lua tests/board_loot.test.lua tests/epgp_*.test.lua tests/dkp_*.test.lua; do node tools/run-lua-test.mjs LevelMates $t || break; done`
Expected: every line `ok …`.

- [ ] **Step 6: Commit**

```bash
git add LevelMates/LootWindow.lua LevelMates/LootRaid.lua tests/dkp_zerosum_session.test.lua
git commit -m "feat(dkp): zero-sum through the live session: its mode decides, its answers are the askers, master loot keeps them

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

---

### Task 7: The Rules page — the DKP column

**Files:**
- Modify: `LevelMates/Board.lua` (the Rules page's build block, `B.RefreshDkpRules` (new), `B.RefreshLootRules`)
- Modify: `LevelMates/Locales/enUS.lua`, `esES.lua` (append)
- Test: `tests/dkp_rules_page.test.lua`

- [ ] **Step 1: Write the failing test**

Create `tests/dkp_rules_page.test.lua`:

```lua
-- The Rules page in DKP (spec 2026-12-07, Pantallas): with DKP chosen officers see the DKP column where EPGP's
-- goes (never both): how items go; who wins and the off-spec percent at a fixed price; zero-sum and between whom;
-- the weekly decay and the reset day (EPGP's, written there); Save writes them; "Apply decay now" and its state
-- follow the saved mode; members read the summary
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local B, LR, EP, DR, LT, L, R = ns.Board, ns.LootRaid, ns.Epgp, ns.DkpRules, ns.Loot, ns.L, ns.Roster
R.InvalidateGuildRoster()
LT.Post("Ana", 50, "adj", "inicio")
B.Toggle(); B.ShowTab("loot")
B.lootRulesButton.scripts.OnClick(B.lootRulesButton)
local P = B.lootRules
assert(P.dk and P.dk.pricing and P.dk.winner and P.dk.os and P.dk.zs and P.dk.zw and P.dk.decay and P.dk.day and P.dk.decayNow and P.dk.decayState, "the DKP controls")
assert(not P.dk.pricing:IsShown(), "hidden outside DKP")
-- choose DKP: the column, with the rules; EPGP's stays hidden
P.mode.scripts.OnClick(P.mode); STUB.MenuEntry(L.LC_MODE_dkp).cb()
assert(P.dk.pricing:IsShown() and P.dk.pricing:GetText() == L.DKP_PRICING_bid and P.dk.decay:IsShown() and P.dk.decay:GetText() == "0" and P.dk.day:GetText() == L.EPGP_DAY_4, "shown with the rules")
assert(not P.dk.winner:IsShown() and not P.dk.os:IsShown() and not P.dk.zw:IsShown() and P.dk.zs:GetText() == L.DKP_OFF, "a sealed bid, zero-sum off: who wins and between whom hidden")
assert(not P.dk.decayNow:IsShown() and not P.ep.decay:IsShown(), "decay button waits for the saved mode; no EPGP column")
-- a fixed price: who wins and the off-spec percent show
P.dk.pricing.scripts.OnClick(P.dk.pricing); STUB.MenuEntry(L.DKP_PRICING_fixed).cb()
assert(P.dk.winner:IsShown() and P.dk.os:IsShown() and P.dk.os:GetText() == "50" and P.dk.winner:GetText() == L.DKP_WINNER_balance, "fixed: who wins, off-spec")
P.dk.winner.scripts.OnClick(P.dk.winner); STUB.MenuEntry(L.DKP_WINNER_roll).cb()
P.dk.os:SetText("30")
-- zero-sum on: between whom shows
P.dk.zs.scripts.OnClick(P.dk.zs)
assert(P.dk.zs.checked and P.dk.zs:GetText() == L.DKP_ON and P.dk.zw:IsShown() and P.dk.zw:GetText() == L.DKP_ZW_others, "zero-sum on")
P.dk.zw.scripts.OnClick(P.dk.zw); STUB.MenuEntry(L.DKP_ZW_askers).cb()
P.dk.decay:SetText("10")
P.dk.day.scripts.OnClick(P.dk.day); STUB.MenuEntry(L.EPGP_DAY_3).cb()
-- EPGP chosen for a moment: its column instead; back to DKP keeps the draft
P.mode.scripts.OnClick(P.mode); STUB.MenuEntry(L.LC_MODE_epgp).cb()
assert(P.ep.decay:IsShown() and not P.dk.pricing:IsShown(), "EPGP's column instead")
P.mode.scripts.OnClick(P.mode); STUB.MenuEntry(L.LC_MODE_dkp).cb()
assert(P.dk.pricing:GetText() == L.DKP_PRICING_fixed and P.dk.winner:GetText() == L.DKP_WINNER_roll and P.dk.zw:GetText() == L.DKP_ZW_askers, "the draft kept")
P.save.scripts.OnClick(P.save)
local r = DR.Rules()
assert(LR.Rules().mode == "dkp" and r.pricing == "fixed" and r.winner == "roll" and r.osPct == 30 and r.zeroSum and r.zeroWho == "askers" and r.decay == 10, "saved")
assert(EP.Rules().weekday == 3 and not EP.Rules().on, "the reset day written in EPGP's rules, EPGP still off")
assert(P.summary.text:find(string.format(L.DKP_RULE_FIXED, L.DKP_WIN_roll, 30), 1, true) and P.summary.text:find(L.DKP_RULE_ZS_askers, 1, true)
	and P.summary.text:find(string.format(L.DKP_RULE_DECAY, 10, L.EPGP_DAY_3), 1, true), "the summary: " .. tostring(P.summary.text))
-- the decay button and its state, now that DKP is saved
assert(P.dk.decayNow:IsShown() and P.dk.decayState:IsShown() and P.dk.decayState.text == L.EPGP_DECAY_STATE_DUE, "due this week")
P.dk.decayNow.scripts.OnClick(P.dk.decayNow)
assert(DR.DecayOf(EP.WeekStart()) and LT.Balance("Ana") == 45 and P.dk.decayState.text:find(ns.Me(), 1, true), "applied, by me: " .. tostring(P.dk.decayState.text))
-- members: only the summary
STUB.iAmOfficer = false; STUB.guildRoles = { Ana = 2 }; R.InvalidateGuildRoster()
B.Refresh()
assert(not P.dk.pricing:IsShown() and not P.dk.decayNow:IsShown() and P.summary:IsShown(), "members read the rules")
print("ok")
```

- [ ] **Step 2: Run test to verify it fails**

Run: `node tools/run-lua-test.mjs LevelMates tests/dkp_rules_page.test.lua`
Expected: FAIL with `tests/dkp_rules_page.test.lua:15: the DKP controls`.

- [ ] **Step 3: Build the column and save it — `LevelMates/Board.lua`**

In the Save button's click, replace:

```lua
				local before = ns.Epgp.Rules().weekday
				ns.Epgp.SetRules({ decay = tonumber(P.ep.decay:GetText()), baseGP = tonumber(P.ep.base:GetText()), osPct = tonumber(P.ep.os:GetText()), minEP = tonumber(P.ep.minEP:GetText()), weekday = P.draft.weekday, on = true })
				dayChanged = before ~= ns.Epgp.Rules().weekday   -- the weeks move: one more decay may fit this week
			end
			ns.LootRaid.SetRules({ mode = P.draft.mode, quality = P.draft.quality, timer = P.draft.timer, scope = P.draft.scope, responses = P.draft.responses, voters = P.draft.voters,
				boss = tonumber(P.boss:GetText()), att = tonumber(P.att:GetText()), minBid = tonumber(P.minBid:GetText()), reserves = tonumber(P.reserves:GetText()) })
```

with:

```lua
				local before = ns.Epgp.Rules().weekday
				ns.Epgp.SetRules({ decay = tonumber(P.ep.decay:GetText()), baseGP = tonumber(P.ep.base:GetText()), osPct = tonumber(P.ep.os:GetText()), minEP = tonumber(P.ep.minEP:GetText()), weekday = P.draft.weekday, on = true })
				dayChanged = before ~= ns.Epgp.Rules().weekday   -- the weeks move: one more decay may fit this week
			elseif P.draft.mode == "dkp" then   -- DKP's settings (spec 2026-12-07); the reset day is EPGP's too
				local before = ns.Epgp.Rules().weekday
				ns.DkpRules.SetRules({ pricing = P.draft.pricing, winner = P.draft.winner, osPct = tonumber(P.dk.os:GetText()), zeroSum = P.draft.zeroSum, zeroWho = P.draft.zeroWho, decay = tonumber(P.dk.decay:GetText()) })
				if P.draft.weekday ~= before then ns.Epgp.SetRules({ weekday = P.draft.weekday }) end
				dayChanged = before ~= ns.Epgp.Rules().weekday
			end
			ns.LootRaid.SetRules({ mode = P.draft.mode, quality = P.draft.quality, timer = P.draft.timer, scope = P.draft.scope, responses = P.draft.responses, voters = P.draft.voters,
				boss = tonumber(P.boss:GetText()), att = tonumber(P.att:GetText()), minBid = tonumber(P.minBid:GetText()), reserves = tonumber(P.reserves:GetText()) })
```

At the end of the EPGP column's build (still inside the `do … end` block of the Rules page), replace:

```lua
			row.remove:SetHeight(16)
			P.ep.priceRows[i] = row
		end
	end

	-- Recruit tab (officers): three templates, which one, the channel, a preview, the status and Publish.
```

with:

```lua
			row.remove:SetHeight(16)
			P.ep.priceRows[i] = row
		end
		-- DKP (spec 2026-12-07): its column in the same place, shown to officers when the mode is DKP
		P.dk = { labels = {}, controls = {} }
		local function dkLabel(text, y, font)
			local fs = rp:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall"); fs:SetPoint("TOPLEFT", EPX, y); fs:SetText(text); fs:SetJustifyH("LEFT")
			table.insert(P.dk.labels, fs); return fs
		end
		local function dkBox(y, letters)
			local e = CreateFrame("EditBox", nil, rp, "InputBoxTemplate"); e:SetSize(60, 20); e:SetPoint("TOPLEFT", EPB, y); e:SetAutoFocus(false); e:SetMaxLetters(letters)
			if e.SetNumeric then e:SetNumeric(true) end
			e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
			table.insert(P.dk.controls, e); return e
		end
		local function dkButton(w, x, y, text, fn)
			local b = ns.Skin.Button(rp); b:SetSize(w, 20); b:SetPoint("TOPLEFT", x, y); b:SetText(text); b:SetScript("OnClick", fn)
			table.insert(P.dk.controls, b); return b
		end
		local function dkPick(y, title, prefix, values, field)   -- a picker writing P.draft[field]; its options say L[prefix .. value]
			return dkButton(110, EPB, y, "", function(self)
				local options = {}
				for _, v in ipairs(values) do options[#options + 1] = { value = v, label = L[prefix .. v] } end
				W.PickMenu(self, title, options, P.draft[field], function(v) P.draft[field] = v; B.RefreshLootRules() end)
			end)
		end
		local DR = ns.DkpRules
		dkLabel(L.DKP_RULES_HEAD, -4, "GameFontNormal")
		dkLabel(L.DKP_L_PRICING, -30); P.dk.pricing = dkPick(-26, L.DKP_L_PRICING, "DKP_PRICING_", DR.PRICINGS, "pricing")
		P.dk.winnerLabel = dkLabel(L.DKP_L_WINNER, -56); P.dk.winner = dkPick(-52, L.DKP_L_WINNER, "DKP_WINNER_", DR.WINNERS, "winner")
		P.dk.osLabel = dkLabel(L.EPGP_L_OS, -82); P.dk.os = dkBox(-78, 3)
		dkLabel(L.DKP_L_ZS, -108)
		P.dk.zs = W.Chip(rp, ""); P.dk.zs:SetPoint("TOPLEFT", EPB, -104); P.dk.zs:SetWidth(60)
		P.dk.zs:SetScript("OnClick", function() P.draft.zeroSum = not P.draft.zeroSum; B.RefreshLootRules() end)
		table.insert(P.dk.controls, P.dk.zs)
		P.dk.zwLabel = dkLabel(L.DKP_L_ZW, -134); P.dk.zw = dkPick(-130, L.DKP_L_ZW, "DKP_ZW_", DR.ZERO_WHO, "zeroWho")
		dkLabel(L.EPGP_L_DECAY, -160); P.dk.decay = dkBox(-156, 3)
		dkLabel(L.EPGP_L_DAY, -186); P.dk.day = dkPick(-182, L.EPGP_L_DAY, "EPGP_DAY_", { 1, 2, 3, 4, 5, 6, 7 }, "weekday")
		P.dk.decayNow = dkButton(170, EPX, -212, L.EPGP_DECAY_NOW, function()
			local ok, why = ns.DkpRules.ApplyDecay()
			if ok then ns.Say(L.EPGP_DECAY_DONE, ns.DkpRules.Rules().decay) elseif why ~= "officer" then ns.Say(L["EPGP_DECAY_NO_" .. tostring(why)] or L.EPGP_DECAY_NO_bad) end
			B.Refresh()
		end)
		P.dk.decayState = dkLabel("", -240)
	end

	-- Recruit tab (officers): three templates, which one, the channel, a preview, the status and Publish.
```

Above `B.RefreshLootRules`, add `B.RefreshDkpRules`: replace:

```lua
	if key then B[key] = (B[key] or 1) + step; B.Refresh() end
end

-- The rules page: the controls from the record (a draft keeps what was chosen until Save), the summary for all.
function B.RefreshLootRules()
	local P, LR = B.lootRules, ns.LootRaid
```

with:

```lua
	if key then B[key] = (B[key] or 1) + step; B.Refresh() end
end

-- The Rules page's DKP column (spec 2026-12-07): the draft's choices; who wins and the off-spec percent only at a
-- fixed price, between whom only with zero-sum on; the decay's button and state follow the saved mode and rules.
function B.RefreshDkpRules(P, d, r, er)
	local DR = ns.DkpRules
	local dr = DR.Rules()
	P.dk.pricing:SetText(L["DKP_PRICING_" .. d.pricing])
	P.dk.winner:SetText(L["DKP_WINNER_" .. d.winner])
	P.dk.zs:SetChecked(d.zeroSum); P.dk.zs:SetText(d.zeroSum and L.DKP_ON or L.DKP_OFF)
	P.dk.zw:SetText(L["DKP_ZW_" .. d.zeroWho])
	P.dk.day:SetText(L["EPGP_DAY_" .. (d.weekday or er.weekday)])
	local fixed = d.pricing == "fixed"
	P.dk.winnerLabel:SetShown(fixed); P.dk.winner:SetShown(fixed); P.dk.osLabel:SetShown(fixed); P.dk.os:SetShown(fixed)
	P.dk.zwLabel:SetShown(d.zeroSum); P.dk.zw:SetShown(d.zeroSum)
	local saved = r.mode == "dkp"
	local dec = DR.DecayOf(ns.Epgp.WeekStart())
	P.dk.decayNow:SetShown(saved); P.dk.decayState:SetShown(saved)
	P.dk.decayState:SetText(dec and string.format(L.EPGP_DECAY_STATE_DONE, dec.o or "?", date("%d/%m %H:%M", dec.v or 0)) or dr.decay > 0 and L.EPGP_DECAY_STATE_DUE or L.EPGP_DECAY_STATE_OFF)
	P.dk.decayNow:SetEnabled(saved and not dec and dr.decay > 0)
end
-- The rules page: the controls from the record (a draft keeps what was chosen until Save), the summary for all.
function B.RefreshLootRules()
	local P, LR = B.lootRules, ns.LootRaid
```

In `B.RefreshLootRules`, where the draft is loaded, replace:

```lua
		P.draft = { loaded = true, mode = r.mode, quality = r.quality, timer = r.timer, scope = r.scope, voters = r.voters, weekday = er.weekday, responses = { bis = r.responses.bis, main = r.responses.main, minor = r.responses.minor, os = r.responses.os, tm = r.responses.tm } }
		P.boss:SetText(tostring(r.boss)); P.att:SetText(tostring(r.att)); P.minBid:SetText(tostring(r.minBid)); P.reserves:SetText(tostring(r.reserves))
		P.ep.decay:SetText(tostring(er.decay)); P.ep.base:SetText(tostring(er.baseGP)); P.ep.os:SetText(tostring(er.osPct)); P.ep.minEP:SetText(tostring(er.minEP))
	end
	local d = P.draft
	P.mode:SetText(L["LC_MODE_" .. d.mode] or d.mode)
```

with:

```lua
		P.draft = { loaded = true, mode = r.mode, quality = r.quality, timer = r.timer, scope = r.scope, voters = r.voters, weekday = er.weekday, responses = { bis = r.responses.bis, main = r.responses.main, minor = r.responses.minor, os = r.responses.os, tm = r.responses.tm } }
		P.boss:SetText(tostring(r.boss)); P.att:SetText(tostring(r.att)); P.minBid:SetText(tostring(r.minBid)); P.reserves:SetText(tostring(r.reserves))
		P.ep.decay:SetText(tostring(er.decay)); P.ep.base:SetText(tostring(er.baseGP)); P.ep.os:SetText(tostring(er.osPct)); P.ep.minEP:SetText(tostring(er.minEP))
		local dr = ns.DkpRules.Rules()
		P.draft.pricing, P.draft.winner, P.draft.zeroSum, P.draft.zeroWho = dr.pricing, dr.winner, dr.zeroSum, dr.zeroWho
		P.dk.os:SetText(tostring(dr.osPct)); P.dk.decay:SetText(tostring(dr.decay))
	end
	local d = P.draft
	P.mode:SetText(L["LC_MODE_" .. d.mode] or d.mode)
```

In `B.RefreshLootRules`, the columns: replace:

```lua
	P.summary:SetText(LR.RulesSummary())
	if officer then P.summaryHead:ClearAllPoints(); P.summaryHead:SetPoint("TOPLEFT", 4, -250); P.summary:ClearAllPoints(); P.summary:SetPoint("TOPLEFT", 4, -270)
	else P.summaryHead:ClearAllPoints(); P.summaryHead:SetPoint("TOPLEFT", 4, -4); P.summary:ClearAllPoints(); P.summary:SetPoint("TOPLEFT", 4, -24) end
	-- EPGP's column: officers, mode EPGP; the summary keeps to the left column beside it
	local showEp = officer and d.mode == "epgp"
	for _, fs in ipairs(P.ep.labels) do fs:SetShown(showEp) end
	for _, c in ipairs(P.ep.controls) do c:SetShown(showEp) end
	P.summary:SetWidth(showEp and 440 or (B.WIDTH - 2 * B.MARGIN - 8))
	if not showEp then return end
	P.ep.day:SetText(L["EPGP_DAY_" .. (d.weekday or er.weekday)])
	local dec = EP.DecayOf(EP.WeekStart())
```

with:

```lua
	P.summary:SetText(LR.RulesSummary())
	if officer then P.summaryHead:ClearAllPoints(); P.summaryHead:SetPoint("TOPLEFT", 4, -250); P.summary:ClearAllPoints(); P.summary:SetPoint("TOPLEFT", 4, -270)
	else P.summaryHead:ClearAllPoints(); P.summaryHead:SetPoint("TOPLEFT", 4, -4); P.summary:ClearAllPoints(); P.summary:SetPoint("TOPLEFT", 4, -24) end
	-- EPGP's column and DKP's, in the same place: officers, the mode chosen, never both; the summary keeps to the
	-- left column beside them
	local showEp, showDk = officer and d.mode == "epgp", officer and d.mode == "dkp"
	for _, fs in ipairs(P.ep.labels) do fs:SetShown(showEp) end
	for _, c in ipairs(P.ep.controls) do c:SetShown(showEp) end
	for _, fs in ipairs(P.dk.labels) do fs:SetShown(showDk) end
	for _, c in ipairs(P.dk.controls) do c:SetShown(showDk) end
	P.summary:SetWidth((showEp or showDk) and 440 or (B.WIDTH - 2 * B.MARGIN - 8))
	if showDk then B.RefreshDkpRules(P, d, r, er) end
	if not showEp then return end
	P.ep.day:SetText(L["EPGP_DAY_" .. (d.weekday or er.weekday)])
	local dec = EP.DecayOf(EP.WeekStart())
```

Layout: the DKP column uses the EPGP column's `EPX` (470, labels and the decay button) and `EPB` (640, the controls); rows at y −4 (head), −30, −56, −82, −108, −134, −160, −186, −212 (decay button) and −240 (its state), all above the summary at −270 in the left column. `L.EPGP_L_OS`, `L.EPGP_L_DECAY` and `L.EPGP_L_DAY` contain `(%)` or no marks and are only given to `SetText`, never to `ns.Say` or `string.format`.

- [ ] **Step 4: Add the strings**

Append to `LevelMates/Locales/enUS.lua`:

```lua
L.DKP_RULES_HEAD = "DKP"; L.DKP_L_PRICING = "How items go"; L.DKP_L_WINNER = "Who wins"; L.DKP_L_ZS = "Zero-sum"; L.DKP_L_ZW = "Shared among"
L.DKP_PRICING_bid = "Sealed bid"; L.DKP_PRICING_fixed = "Fixed price"
L.DKP_WINNER_balance = "Most points"; L.DKP_WINNER_roll = "A roll"; L.DKP_WINNER_master = "The master"
L.DKP_ZW_others = "The others"; L.DKP_ZW_all = "Everyone"; L.DKP_ZW_askers = "Who asked"
L.DKP_ON = "On"; L.DKP_OFF = "Off"
```

Append to `LevelMates/Locales/esES.lua`:

```lua
L.DKP_RULES_HEAD = "DKP"; L.DKP_L_PRICING = "Cómo se reparte"; L.DKP_L_WINNER = "Quién gana"; L.DKP_L_ZS = "Suma cero"; L.DKP_L_ZW = "Entre quién"
L.DKP_PRICING_bid = "Puja secreta"; L.DKP_PRICING_fixed = "Precio fijo"
L.DKP_WINNER_balance = "Más saldo"; L.DKP_WINNER_roll = "Tirada"; L.DKP_WINNER_master = "El maestro"
L.DKP_ZW_others = "Los demás"; L.DKP_ZW_all = "Todos"; L.DKP_ZW_askers = "Los que lo pidieron"
L.DKP_ON = "Sí"; L.DKP_OFF = "No"
```

- [ ] **Step 5: Run the tests**

Run: `node tools/run-lua-test.mjs LevelMates tests/dkp_rules_page.test.lua`
Expected: `ok tests/dkp_rules_page.test.lua`
Run: `for t in tests/loot_rules_page.test.lua tests/epgp_rules_page.test.lua tests/board_*.test.lua tests/dkp_*.test.lua; do node tools/run-lua-test.mjs LevelMates $t || break; done`
Expected: every line `ok …`.

- [ ] **Step 6: Commit**

```bash
git add LevelMates/Board.lua LevelMates/Locales/enUS.lua LevelMates/Locales/esES.lua tests/dkp_rules_page.test.lua
git commit -m "feat(dkp): the Rules page's DKP column: every setting, the reset day, decay now and its state

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

---

### Task 8: Every DKP variants string in both languages

**Files:**
- Test: `tests/dkp_locale.test.lua`

- [ ] **Step 1: Write the test**

Create `tests/dkp_locale.test.lua`:

```lua
-- Every DKP variants string in English and in Spanish, with the same %s/%d, and no | (they go to chat)
-- (spec 2026-12-07-levelmates-dkp-variantes-design)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
local KEYS = { "LC_MODE_dkpfix", "DKP_RULE_FIXED", "DKP_WIN_balance", "DKP_WIN_roll", "DKP_WIN_master", "DKP_RULE_ZS_others", "DKP_RULE_ZS_all",
	"DKP_RULE_ZS_askers", "DKP_RULE_DECAY", "DKP_ZS_REASON", "DKP_DECAY_REASON", "DKP_DECAY_ASK", "DKP_BTN_MAIN", "DKP_BTN_OS", "DKP_COST_NEEDED",
	"DKP_RULES_HEAD", "DKP_L_PRICING", "DKP_L_WINNER", "DKP_L_ZS", "DKP_L_ZW", "DKP_PRICING_bid", "DKP_PRICING_fixed", "DKP_WINNER_balance",
	"DKP_WINNER_roll", "DKP_WINNER_master", "DKP_ZW_others", "DKP_ZW_all", "DKP_ZW_askers", "DKP_ON", "DKP_OFF" }
local function marks(s) local out = {}; for m in tostring(s):gmatch("%%[sd]") do out[#out + 1] = m end; return table.concat(out) end
for _, k in ipairs(KEYS) do
	local en, es = rawget(ns.L, k), ns.LocaleES[k]
	assert(type(en) == "string" and en ~= "", "English lacks " .. k)
	assert(type(es) == "string" and es ~= "", "Spanish lacks " .. k)
	assert(marks(en) == marks(es), "the same %s/%d in both: " .. k)
	assert(not en:find("|", 1, true) and not es:find("|", 1, true), "no |: " .. k)
	assert(not en:gsub("%%[sd%%]", ""):find("%", 1, true) and not es:gsub("%%[sd%%]", ""):find("%", 1, true), "no lone %: " .. k)
end
print("ok")
```

(The reused EPGP strings are already covered by `tests/epgp_locale.test.lua`.)

- [ ] **Step 2: Run it**

Run: `node tools/run-lua-test.mjs LevelMates tests/dkp_locale.test.lua`
Expected: `ok tests/dkp_locale.test.lua`. If a key is reported missing, add it to the locale file that lacks it, with the text given in the task that introduced it, and run again.

- [ ] **Step 3: Commit**

```bash
git add tests/dkp_locale.test.lua LevelMates/Locales/enUS.lua LevelMates/Locales/esES.lua
git commit -m "test(dkp): every DKP variants string in both languages

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

---

### Task 9: Two officers and a late member over the wire

**Files:**
- Test: `tests/dkp_sync.net.mjs`

- [ ] **Step 1: Write the test**

Create `tests/dkp_sync.net.mjs`:

```js
// tests/dkp_sync.net.mjs: the DKP variants over the guild (spec 2026-12-07): an officer's settings and a zero-sum
// award reach everyone; both officers applying the same week's decay before hearing each other (Ben's clock two
// seconds ahead) end with one mark and one entry per person on both; whoever logs in later gets the same balances
import { Net } from '../tools/lua-net.mjs';
const net = new Net(['Ana', 'Ben', 'Cris']);
const fail = (what, got) => { console.error(what, got); process.exit(1); };
for (const n of ['Ana', 'Ben', 'Cris']) net.run(n, 'STUB.guildRoles = { Ana = 1, Ben = 2, Cris = 4 }; local _, ns = ...; ns.Roster.InvalidateGuildRoster()');
net.run('Ana', 'STUB.iAmOfficer = true'); net.run('Ben', 'STUB.iAmOfficer = true');
net.leave('Cris'); net.advance(5);
// Ana: DKP with zero-sum among the others and a 10% decay; Cris has 100 and gets an item for 30 in a group of three
net.run('Ana', `local _, ns = ...
ns.LootRaid.SetRules({ mode = "dkp" }); ns.DkpRules.SetRules({ zeroSum = true, zeroWho = "others", decay = 10 })
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"
IsInGroup = function() return true end; STUB.groupSize = 3; STUB.units.party1 = { name = "Ben" }; STUB.units.party2 = { name = "Cris" }
ns.Loot.Post("Cris", 100, "adj", "inicio")
ns.Loot.Award(9101, "Cris", { cost = 30, proof = "manual" })`);
net.advance(5);
const balances = 'local _, ns = ...; local LT = ns.Loot; return LT.Balance("Ana") .. "|" .. LT.Balance("Ben") .. "|" .. LT.Balance("Cris")';
let got = net.run('Ben', 'local _, ns = ...; local r = ns.DkpRules.Rules(); return tostring(r.zeroSum) .. "|" .. r.decay .. "|" .. ns.LootRaid.Rules().mode');
if (got !== 'true|10|dkp') fail('Ben has the settings:', got);
got = net.run('Ben', balances);
if (got !== '15|15|70') fail('Ben sees the shares:', got);
// both apply this week's decay before hearing each other; Ben's clock is two seconds ahead, so his copies are newer
net.run('Ana', 'local _, ns = ...; ns.DkpRules.ApplyDecay()');
net.run('Ben', 'local _, ns = ...; STUB.serverSkew = 2; ns.DkpRules.ApplyDecay()');
net.advance(5);
const view = `local _, ns = ...
local week = ns.Epgp.WeekStart()
local marks, entries, vs = 0, 0, {}
for _, r in ipairs(ns.Sync.List("ldd")) do marks = marks + 1; vs[#vs + 1] = r.v end
for _, name in ipairs({ "Ana", "Ben", "Cris" }) do
	local r = ns.Sync.Get("lk", ns.Loot.OperationId("dkpdecay:" .. week, name))
	if r then entries = entries + 1; vs[#vs + 1] = r.v end
end
local LT = ns.Loot
return marks .. "|" .. entries .. "|" .. LT.Balance("Ana") .. "|" .. LT.Balance("Ben") .. "|" .. LT.Balance("Cris") .. "|" .. table.concat(vs, ",")`;
const a = net.run('Ana', view), b = net.run('Ben', view);
if (a !== b || !a.startsWith('1|3|14|14|63|')) fail('one mark, one entry each, the same copies on both:', a + ' / ' + b);
// Cris logs in later and gets the same
net.join('Cris');
net.run('Cris', 'local _, ns = ...; ns.Roster.Announce()');
net.advance(20);
got = net.run('Cris', view);
if (got !== a) fail('Cris catches up:', got + ' vs ' + a);
console.log('ok tests/dkp_sync.net.mjs');
```

The figures: Cris pays 30 from 100 (70); Ana and Ben get 15 each. The decay takes 10 % of 15 (1, floored) from Ana and Ben and 7 from Cris: 14, 14, 63. The last field lists the `v` of the mark and of the three entries: on both officers they must be the same, Ben's (his clock is 2 s ahead, so his copies are newer and replace Ana's). Without the `lk` `may` of Task 3 the entries keep different `v` on each client and the test fails.

- [ ] **Step 2: Run it**

Run: `node tests/dkp_sync.net.mjs`
Expected: `ok tests/dkp_sync.net.mjs`.
If the copies differ (`… / …` with different `v` lists): check the `may` of `lk` (Task 3) and of `ldd` (Task 1). If Cris's balances differ: print `ns.Sync.List("lk")` ids and `v` on both clients and compare.

- [ ] **Step 3: Commit**

```bash
git add tests/dkp_sync.net.mjs
git commit -m "test(dkp): zero-sum and one decay a week converge for two officers and a late member

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

---

### Task 10: Docs and the whole suite

**Files:**
- Modify: `CHANGELOG.md` (`## Unreleased`, after the EPGP entry)
- Modify: `README.md` (English part after the paragraph that starts `**EPGP** (Guild > Loot > Rules`, Spanish part after the one that starts `**EPGP** (Hermandad > Botín > Reglas`)

- [ ] **Step 1: CHANGELOG**

Under `## Unreleased` in `CHANGELOG.md`, right after the line that starts `- **EPGP** (Guild > Loot > Rules, mode EPGP)`, add:

```markdown
- **DKP variants** (Guild > Loot > Rules, mode DKP): every option is an officer's setting with a default. How items go: a sealed bid as before, or a fixed price from the EPGP price table (formula and special prices), where the winner is the one with the most points, a roll among those who can pay (the card rolls /roll 100 with the answer) or the master's choice, and an off-spec win pays a percent of its own. The card shows "Main (56 DKP)" and "Off-spec (28 DKP)"; the master's window puts main who can pay first, those who cannot in grey, then off-spec, and fills in the cost (an unknown price is typed; 0 gives it free). Zero-sum: what the winner pays is shared among the others present, everyone present, or those who asked and did not win, as ordinary adjustments; cancelling or correcting the award takes them back. Weekly decay: a percent of every positive balance as one entry per person, applied by an officer from a reminder on EPGP's reset day, once a week. Mixed versions: at a fixed price everyone in the raid needs this version (older versions do not see the loot card); older versions add the zero-sum shares and the decay into the same balances, and an officer on an older version who cancels a shared award gives back its cost but not the shares (cancel it from this version, or undo the shares by hand).
```

- [ ] **Step 2: README**

In the English part of `README.md`, after the paragraph that starts `**EPGP** (Guild > Loot > Rules, choose EPGP)`, add:

```markdown
**DKP variants** (Guild > Loot > Rules, choose DKP; officers): how items go (a sealed bid, or a fixed price from the EPGP price table, won by the most points, a roll among those who can pay, or the master; off-spec pays a percent), zero-sum (what the winner pays is shared among the others present, everyone present, or those who asked and did not get it; undone with the award) and a weekly decay (a percent of every positive balance, one adjustment per person, applied by an officer from a reminder on EPGP's reset day). Every option has a default: a sealed bid, no zero-sum, no decay. Mixed versions: at a fixed price the whole raid needs this version (older versions do not see the loot card); older versions show the right balances, but an officer on an older version who cancels a shared award gives back its cost and not the shares (cancel it from this version).
```

In the Spanish part, after the paragraph that starts `**EPGP** (Hermandad > Botín > Reglas, elige EPGP)`, add:

```markdown
**Variantes de DKP** (Hermandad > Botín > Reglas, elige DKP; oficiales): cómo se reparte (puja secreta, o precio fijo con la tabla de precios de EPGP, que gana quien tiene más saldo, una tirada entre los que pueden pagar o el maestro; el secundario paga un porcentaje), suma cero (lo que paga el ganador se reparte entre los demás presentes, todos los presentes o los que lo pidieron y no se lo llevaron; se deshace con la asignación) y bajada semanal (un porcentaje de cada saldo positivo, un ajuste por persona, que aplica un oficial desde un aviso el día de reinicio de EPGP). Cada opción tiene un valor por defecto: puja secreta, sin suma cero, sin bajada. Versiones mezcladas: a precio fijo toda la banda necesita esta versión (las anteriores no ven la tarjeta de reparto); las versiones anteriores ven bien los saldos, pero un oficial con una versión anterior que cancela una asignación repartida devuelve el coste y no las partes (cancélala desde esta versión).
```

- [ ] **Step 3: Run the whole suite**

Run (about 12 minutes): `npm test > /tmp/dkp-suite.log 2>&1; echo "exit $?"; grep -v '^ok' /tmp/dkp-suite.log | head -40`
Expected: `exit 0`, and the grep shows only the npm header lines (`> test`, `> node tests/run-all.mjs`) and blank lines: no `LUA ERROR`, no failed assertion, no policy failure. If anything fails, fix it before going on, and run the failing test alone with `node tools/run-lua-test.mjs LevelMates tests/<name>.test.lua`.

- [ ] **Step 4: Commit**

```bash
git add README.md CHANGELOG.md
git commit -m "docs(dkp): changelog and readme, with the mixed-versions caveat

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

- [ ] **Step 5: Report**

Report to the user: the tests that pass (counts from the suite log), that the DKP variants have **not** been tried in the game client yet, and the in-game checklist from the spec's *Pruebas* section (a raid at a fixed price with zero-sum: one main and one off-spec award, one that cannot pay shown in grey, a cancel; then that week's decay from the reminder). Do not merge or push without the user's word.
