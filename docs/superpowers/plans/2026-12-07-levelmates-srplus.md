# SR+ Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Revision (2026-12-07, after comparing with Gargul/softres.it and CLM):** Tasks 1-3 are done on `feat/srplus` (`1e55b9a`, `0d11157`, `8275afc`); Tasks 4-13 replace the old Tasks 4-10. New: verified rolls for every roll the master's window ranks; the history written once, at the round's lock; what breaks the count (`switch`, the new default, `lose`, `keep`) with absences allowed (`grace`); spending the bonus by rolling (`spend`, with the new record `lsu`); a tie on the total (`reroll` or `bonus`); the history lives as long as an award (180 days). `lsr`, `lrh` and `lsu` are not released yet, so their fields change here.

**Goal:** Give LevelMates (Forever Guild) SR+, the soft reserve with a bonus for constancy: each time someone reserves the same item and does not get it, their roll for it gets a bonus. Every rule is an officer's setting with a default: on or off, the bonus per time, its cap, what counts as a time (a week from EPGP's reset or a round of reserves), what breaks the count (switching to another item, a raid without it, or nothing) and how many absences in a row it allows, whether rolling spends it, and how a tie on the total goes. Officers' clients write the history at the round's lock (the first loot of the night, or its close) from the reserves standing then; the bonus is worked out from synced records, never stored; the reserver's card says "Roll (+20)"; the master's window lists the reservers first by roll + bonus with the numbers, the rolls it saw before those it did not. The master's client verifies every roll answer against the game's own roll lines, in every mode.

**Architecture:** `LevelMates/SrPlus.lua` (namespace `ns.SrPlus`, local `SP`; Tasks 1-3) owns `lsr` (the settings, id `rules`) and `lrh` (one entry per person, item and period: `n`, `i` — 0 for "there, nothing reserved" — and `pd`; id `"h" .. S.OwnerRecordId(name .. ":" .. item .. ":" .. pd)`); this plan adds three settings to `lsr` (`gr`, `sp`, `tie`) and a third value to `miss`, gives `lrh` an award's life, and adds `lsu` (a roll with the bonus: `n`, `i`, `s` the session, `at`; id `"u" .. S.OwnerRecordId(name .. ":" .. item .. ":" .. session)`), the lock (`SP.Lock`), the bonus, the master's order and words, the spending at Give and the tooltip line. Nothing is added to any released record or message (`lru`, `lrx`, `lro`, `lr`, `lrl`, `la`, `lk`, `ls`, `lb`…), and there is no new `ls.m` value: whether SR+ decides an item is derived on each client from records (`lsr` on, a roll or council session, someone reserved the item); the reserver's answer is the existing `lb` roll (`r = "roll"`, `v`, `m = 100`). **Verified rolls** live in `LootSession.lua` on the master's client only: it keeps the game's roll lines it sees (`RANDOM_ROLL_RESULT` on `CHAT_MSG_SYSTEM`, until now parsed only for my own roll) and marks each roll answer `ok` (true or false) in its session; `LS.RankOf`, `LS.WordsOf`, `DkpRules.Order` and `SP.Order` use it. `Loot.lua` locks the round when an officer closes it and keeps an open round as it is; `LootSession.lua` locks it at the first session (the master's, and one heard by an officer); `LootCard.lua` shows "Roll (+N)"; `LootWindow.lua` orders, marks and records the spending; `Board.lua` gets the new Rules-page controls and the Reserves view's bonus column.

**Tech Stack:** Lua 5.1 (WoW Forever client), tests with fengari via `tools/run-lua-test.mjs` and `tools/wow-stub.lua`, network tests with `tools/lua-net.mjs`. Spec: `docs/superpowers/specs/2026-12-07-levelmates-srplus-design.md` (revised with this plan). Model plan: `docs/superpowers/plans/2026-12-07-levelmates-dkp-variantes.md`.

Every snippet below was applied, task by task, to a scratch copy of branch `feat/srplus` at `7e700c3` (a `git worktree`), one commit per task. Each task's test failed with the message quoted, checked on its parent commit, and then passed, together with the existing loot, board, EPGP and DKP tests. The full `npm test` gave exit 0 and 473 `ok` lines (466 at `7e700c3`, plus the 7 new tests). The "replace" blocks quote the files at `7e700c3` plus the earlier tasks, each matching exactly once. A script checked that applying the blocks in order reproduces the tested commits byte for byte.

---

## Conventions for every task

- Run one Lua test: `node tools/run-lua-test.mjs LevelMates tests/<name>.test.lua` (from the repo root `/home/diego/proyectos/LevelMates`). Success prints `ok tests/<name>.test.lua`; a failure prints `LUA ERROR in tests/<name>.test.lua: …` and exits 1.
- Run one network test: `node tests/<name>.net.mjs`. Syntax of every file: `node tools/check-lua.mjs LevelMates | grep -v '^ok'` (no output: all fine).
- The full suite (`npm test`) takes 12-30 minutes; run it only in Task 13. Between tasks, run the task's tests plus the loot tests: `for t in tests/loot_*.test.lua tests/board_loot.test.lua tests/epgp_*.test.lua tests/dkp_*.test.lua tests/srplus_*.test.lua; do node tools/run-lua-test.mjs LevelMates $t || break; done` (every line `ok …`).
- Comments in code are English, in the house style: plain sentences, what and why, no "we". User-facing strings go in `LevelMates/Locales/enUS.lua` **and** `LevelMates/Locales/esES.lua` (same `%s`/`%d` marks; never a `|`; no lone `%`). New strings are appended at the end of each file (below the SR+ block Tasks 2-3 started); a string Tasks 2-3 added and this plan changes is a "replace" block.
- "Append to the end of a file" means after its last line, keeping the blank line the block starts with where it shows one. "Replace" blocks quote the file as it is at `7e700c3` plus the earlier tasks of this plan; each matches exactly once. "Replace the whole file" gives a test's new content in full.
- Officers in tests: `STUB.guildRoles = { Tester = 2, … }` (rank 2 or lower is an officer) plus `STUB.iAmOfficer = true`; `Tester` is "me". A member: `STUB.guildRoles.Tester = 4; STUB.iAmOfficer = false; R.InvalidateGuildRoster()`. Answers in a session are heard only from guildmates: a test with more names adds them to `STUB.guildMembers`. A game roll line: `STUB.Fire("CHAT_MSG_SYSTEM", string.format(RANDOM_ROLL_RESULT, name, v, 1, range))`.
- Commit after each task with the message given, ending with the line `Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>`. Stay on branch `feat/srplus`.

## Compatibility rules (learned in EPGP and the DKP variants; every task keeps them)

1. No new field or enum value in any **released** record or message (`lru`, `lrx`, `lro`, `lr`, `lrl`, `la`, `lk`, `ls`, `lb`, `lq`…). `lsr` and `lrh` (Tasks 1-3) are not released, so Task 4 changes them: `lsr` gains `gr`, `sp`, `tie` and `miss = "switch"`; `lrh` takes item 0 and an award's life. `lsu` is new. No new `ls.m` value: an SR+ session is an ordinary `roll` or `council` session, and each client derives SR+ from its records (`SP.Applies(mode, item)`). Verified rolls change no message: the flag `ok` lives only in the master's own session (saved locally) and the council relay (`lq`) is as before.
2. Record data fields never use `id`, `v`, `e` or `o` (they travel beside the data): `lsr` uses `on`, `bp`, `cap`, `per`, `miss`, `gr`, `sp`, `tie`; `lrh` `n`, `i`, `pd`; `lsu` `n`, `i`, `s`, `at`.
3. Records two officers may write with the same id (`lrh`, `lsu`) converge only with a `may` letting any officer replace them, and only with a copy of the same entry: its third argument (the incoming fields) must carry the same `n`, `i` and `pd` (`s` for `lsu`). Their `accept` also checks that the id is the one the data makes.
4. Deterministic ids: `SP.HistoryId(name, item, pd)` and `SP.UseId(name, item, session)`, 17 characters each (record ids are `C.V.word(24)`); `pd` is `"w" .. weekStart` or `"r" .. roundOpening`, a session id is `"s" ..` hex: both `C.V.word(16)`.
5. `ns.Say` and `string.format`: the new strings have no lone `%`, both languages carry the same marks and no `|` (Task 11 checks every `SRP_` key and the two verified-roll strings).
6. A test that receives a record whose id already exists here relies on `STUB.Rec`'s growing `v`; a test that moves the clock far (Task 7 lets a round expire: 8 h) only checks what is still live; the network test's skew is on Ben only, two seconds.
7. The stub does not fire `OnTextChanged` on `SetText`; the Rules page reads its boxes at Save, so a test sets them with `SetText` and clicks Save. Menus are picked with `STUB.MenuEntry(label).cb()`.
8. Real rolls go through the existing machinery: `LS.StartRoll(item, 100)`, the per-item pending queue and the game's roll line; the first roll on an item SR+ decides is kept by card and master (`firstRoll`); a second click never rolls again; the bonus and the verification that count are the master's.
9. The history writer does not spam: it runs once a round per officer client (at the lock), writes an entry only when missing, only while SR+ is active, only on officers' clients (members never).

## Decisions taken where the spec leaves room

- **Which modes.** SR+ goes with the **roll** and **council** modes only (SR+ with DKP or EPGP is out of scope): `SP.Active()` (on, the rules' mode is roll or council) gates the lock, the Reserves column, the tooltip and the summary; `SP.Applies(mode, item)` (on, the session's mode is roll or council, someone reserved the item) gates the card, the master's window, the kept first roll and the spending at Give.
- **The lock** is the first of: `LS.Open` while the round is open (the master's client), hearing a session's `ls` as an officer (so the history is written even if the master's client is not an officer or drops), and an officer's `LT.CloseReserves`. Each officer client locks a round once (`ns.char.srLocked` = the round's revision, kept over a reload). It writes each live reserve within its person's limit, and item 0 for each member of the locker's group with none (outside a group, at a close away from the raid, nobody gets item 0). A round that expires without a session or a close writes nothing. `LT.OpenReserves` keeps an open round as it is (a round is known by its opening).
- **The period** is the round's: with `week`, `"w" .. EP.WeekStart(lro.v)` (the week the round opened in, the same on every client and for every officer, whatever the moment of each lock); with `round`, `"r" .. lro.v`.
- **The three ways** (`miss`): `switch` (default) — only a period where the person reserved another item and not this one breaks the count; `lose` — any period where the person was there (any entry of theirs, item 0 included) without this item breaks it; `keep` — nothing does. With `switch` and `lose`, a period with no entry of theirs at all is an absence, and more than `grace` (0-20, default 3) absences in a row break the count; a period with item 0 ends an absence run. The item-0 entries are what makes `lose` differ from `switch`: without a mark of who was there, "a raid without it" could not tell a present player from an absent one.
- **Spending** (`spend`, default off): the master's client writes `lsu` at Give, for every reserver whose `/roll 100` for the item in that session was verified (won or not), always (so turning `spend` on later counts the rolls already made); with `spend` on, only periods after the person's last `lsu` for the item count. A roll that was not verified does not spend the bonus (it could be typed).
- **Ties** (`tie`): `reroll` (default) marks the candidates tied at the top (same total, same verified state) with "tie" beside their numbers and a note under the list ("SR+ tie on the total: Pedro, Mario roll again (Give still works)"); they are listed by roll, then name, and the master gives by hand (their first roll stays kept by the session, so they roll again in chat). `bonus` sorts a tie by the higher bonus, then the higher roll; no note.
- **Verified rolls:** the master's client keeps the roll lines of others it sees for `LS.SEEN` = 60 s, the last `LS.SEEN_MAX` = 5 per name; a roll answer (`lb` with `m`) is verified when a kept line of that name has the same number and range (1-`m`), and the line is then used up; a line that arrives up to 60 s after its answer verifies it then. The master's own answers (from its own line) are verified. A roll rides on its kept first roll's flag (dkpfix, SR+). Unverified: `LS.RankOf` puts them after every verified roll (one rank), `DkpRules.Order` after every verified roll of the group, `SP.Order` after every verified SR+ roll; the window shows "rolls 63? (1-100)" or "63? + 20 = 83" with a tooltip on the answer. Council members' relayed windows show rolls unmarked (the relay carries no flag).
- **The history's life** is `LT.AWARD_LIFE` (180 days) for `lrh` and `lsu`; the bonus also ignores periods that began more than that long ago, so a bonus never outlives the award that reset it.
- **Unchanged from the first plan:** the current period does not count (a week that started less than 7 days ago, or the open round); a period counts only if it began after the last live award's `at`; reserves past the per-person limit write no history; the SR+ roll is `/roll 100` (another range is "no SR+ roll"); reservers see only "Roll (+N)" and Pass, and after a pass "Roll (+N)" sends the kept roll again; the order is reservers with a 100 roll, reservers without, everyone else as the mode ranks them, passes last.
- **Settings:** bonus per time 1-100 (10), cap 0-500 (50; 0 is none), `week`/`round` (`week`), `switch`/`lose`/`keep` (`switch`), absences 0-20 (3), spending (off), `reroll`/`bonus` (`reroll`). `SP.SetRules` writes nothing when nothing changed. On the Rules page the absences box shows only when something breaks the count; the new rows sit at y -234, -260 and -286 in the SR+ column.
- **Reused strings:** On/Off (`DKP_ON`, `DKP_OFF`), the reset row (EPGP's), the card's "Sent: …" (`LC_SENT`), "rolling…" (`LC_ROLLING`), "rolls %d (1-%d)" (`LS_ROLL_OF`).
- **CHANGELOG** is English only in this repository; README gets both languages.

## File map

| File | Change |
|---|---|
| `LevelMates/SrPlus.lua` | `lsr` with `miss` switch/lose/keep, `gr`, `sp`, `tie`; `lrh` with item 0 and an award's life; the summary's new sentences; `SP.Period` and `SP.Lock`; `lsu`, `SP.Spend`, `SP.Bonus`; `SP.Order`, `SP.Words`, `SP.SpendRolls`; the tooltip line |
| `LevelMates/Loot.lua` | `LT.OpenReserves` keeps an open round; `LT.CloseReserves` locks it first |
| `LevelMates/LootSession.lua` | verified rolls (seen lines, `ok`, `RankOf`, `WordsOf`); `firstRoll` keeps the flag, and the first roll on an item SR+ decides; `LS.Open` and a heard `ls` lock the round |
| `LevelMates/DkpRules.lua` | `DR.Order` puts unverified rolls after verified ones |
| `LevelMates/LootWindow.lua` | the "63?" tooltip; SR+ order, words and tie note; Give records the spending |
| `LevelMates/LootCard.lua` | "Roll (+N)" for a reserver, once; the total on the line |
| `LevelMates/Board.lua` | the Rules page's absences, spending and tie; the Reserves view's bonus column and its head |
| `LevelMates/Locales/enUS.lua`, `esES.lua` | changed and new strings |
| `tests/srplus_*.test.lua`, `tests/loot_verified_rolls.test.lua`, `tests/dkp_fixed_roll.test.lua`, `tests/srplus_sync.net.mjs` | new and updated tests |
| `README.md`, `CHANGELOG.md` | user docs: the lock, verified rolls, the mixed-versions caveat |

## Done: Tasks 1-3

- **Task 1** (`1e55b9a`): `LevelMates/SrPlus.lua` with `lsr`, `lrh`, `SP.Rules`, `SP.SetRules`, `SP.HistoryId`, `SP.Active`, `SP.Applies`; in the TOC after `DkpRules.lua`; `tests/srplus_rules.test.lua`.
- **Task 2** (`0d11157`): `SP.RulesText` and the summary's SR+ lines (`LR.RulesSummary`); `tests/srplus_summary.test.lua`.
- **Task 3** (`8275afc`, with the reset row of `fb3b45f`): the Rules page's SR+ column (`P.sr`, `B.RefreshSrRules`, Save); `tests/srplus_rules_page.test.lua`.

---

### Task 4: The new settings: what breaks the count, absences, spending, ties; the history's life

**Files:**
- Modify: `LevelMates/Locales/enUS.lua`
- Modify: `LevelMates/Locales/esES.lua`
- Modify: `LevelMates/SrPlus.lua`
- Test: `tests/srplus_rules.test.lua` (replaced)
- Modify: `tests/srplus_rules_page.test.lua`
- Test: `tests/srplus_summary.test.lua` (replaced)

- [ ] **Step 1: Write the failing test**

Replace the whole file `tests/srplus_rules.test.lua` with:

```lua
-- SR+ (spec 2026-12-07-levelmates-srplus-design, decision 1 and Registros): the settings live in lsr (never in lru or
-- lro, which older clients would refuse whole), defaults, officers only, clamped, unknown values kept, nothing
-- written when nothing changed; SR+ goes with a roll or the council, never with DKP or EPGP; it decides an item only
-- when someone reserved it; the history's ids, and its life: an award's (180 days)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SP, LR, LT, S, R, C = ns.SrPlus, ns.LootRaid, ns.Loot, ns.Sync, ns.Roster, ns.Comm
R.InvalidateGuildRoster()
local r = SP.Rules()
assert(not r.on and r.bonus == 10 and r.cap == 50 and r.per == "week" and r.miss == "switch" and r.grace == 3 and not r.spend and r.tie == "reroll", "defaults")
local n = #STUB.sent
assert(SP.SetRules({ on = false, bonus = 10, grace = 3, tie = "reroll" }) and S.Get("lsr", "rules") == nil and #STUB.sent == n, "nothing changed: nothing written")
assert(SP.SetRules({ on = true, bonus = 20, cap = 0, per = "round", miss = "keep", grace = 0, spend = true, tie = "bonus" }), "saved")
r = SP.Rules()
assert(r.on and r.bonus == 20 and r.cap == 0 and r.per == "round" and r.miss == "keep" and r.grace == 0 and r.spend and r.tie == "bonus", "read back")
assert(SP.SetRules({ bonus = 500, cap = 900, grace = 99, per = "month", miss = "halve", tie = "coin" }), "odd values")
r = SP.Rules()
assert(r.bonus == 100 and r.cap == 500 and r.grace == 20 and r.per == "round" and r.miss == "keep" and r.tie == "bonus", "numbers clamped, unknown values kept")
assert(SP.SetRules({ bonus = 0, cap = -3, grace = -1, miss = "lose", spend = false }) and SP.Rules().bonus == 1 and SP.Rules().cap == 0 and SP.Rules().grace == 0, "the bonus is at least 1, the cap and the absences at least 0")
assert(SP.SetRules({ miss = "switch" }) and SP.Rules().miss == "switch" and not SP.Rules().spend, "the three ways, spending off")
local d = S.Get("lsr", "rules").d
assert(d.on == 1 and d.bp == 1 and d.cap == 0 and d.per == "round" and d.miss == "switch" and d.gr == 0 and d.sp == 0 and d.tie == "bonus", "the record's fields")
assert(S.Get("lru", "rules") == nil and S.Get("lrx", "rules") == nil, "lru and lrx untouched")
-- with a roll or the council; never with DKP or EPGP
assert(SP.SetRules({ on = true }) and LR.Rules().mode == "council" and SP.Active(), "council: active")
assert(LR.SetRules({ mode = "roll" }) and SP.Active(), "roll: active")
assert(LR.SetRules({ mode = "dkp" }) and not SP.Active(), "DKP: not")
assert(LR.SetRules({ mode = "epgp" }) and not SP.Active(), "EPGP: not")
assert(LR.SetRules({ mode = "roll" }))
-- it decides an item only when someone reserved it, in a roll or council session
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"
assert(LT.OpenReserves() and LT.Reserve(9101), "reserved")
assert(SP.Applies("roll", 9101) and SP.Applies("council", 9101) and not SP.Applies("dkp", 9101) and not SP.Applies("dkpfix", 9101) and not SP.Applies("epgp", 9101), "the modes")
assert(not SP.Applies("roll", 9102), "nobody reserved it: the usual mode")
assert(SP.SetRules({ on = false }) and not SP.Applies("roll", 9101) and not SP.Active(), "off")
-- the history's ids: the same from the same three, within a record id's 24 characters; item 0 is "there, nothing
-- reserved"; it lives as long as an award
local id = SP.HistoryId("Mario", 9101, "w1760000000")
assert(id == SP.HistoryId("Mario", "9101", "w1760000000") and id:match("^h%x+$") and #id == 17, "deterministic: " .. id)
assert(id ~= SP.HistoryId("Mario", 9101, "r1760000000") and id ~= SP.HistoryId("Ana", 9101, "w1760000000") and id ~= SP.HistoryId("Mario", 0, "w1760000000"), "the period's kind, the name and the item count")
assert(SP.HISTORY_LIFE == LT.AWARD_LIFE, "an award's life")
assert(S.Put("lrh", SP.HistoryId("Mario", 0, "w1760000000"), { n = "Mario", i = 0, pd = "w1760000000" }), "item 0 is valid")
assert(S.Get("lrh", SP.HistoryId("Mario", 0, "w1760000000")).e <= GetServerTime() + LT.AWARD_LIFE, "it expires with awards")
-- a member cannot; a stranger's record is refused, an officer's taken
STUB.guildRoles.Tester = 4; STUB.iAmOfficer = false; R.InvalidateGuildRoster()
assert(not SP.SetRules({ on = true }) and not SP.Rules().on, "a member cannot")
local soon = GetServerTime() + 100
STUB.Receive("LVLM2", C.Encode("lsr", STUB.Rec{ id = "rules", on = 1, bp = 5, cap = 5, per = "week", miss = "lose", gr = 1, sp = 1, tie = "reroll", v = soon }), "GUILD", "Mario-Testrealm")
assert(not SP.Rules().on and SP.Rules().bonus == 1, "Mario is no officer")
STUB.Receive("LVLM2", C.Encode("lsr", STUB.Rec{ id = "rules", on = 1, bp = 15, cap = 45, per = "week", miss = "lose", gr = 2, sp = 1, tie = "reroll", v = soon + 1 }), "GUILD", "Ana-Testrealm")
r = SP.Rules()
assert(r.on and r.bonus == 15 and r.cap == 45 and r.per == "week" and r.miss == "lose" and r.grace == 2 and r.spend and r.tie == "reroll", "Ana's is taken")
print("ok")
```

- [ ] **Step 2: Write the failing test**

Replace the whole file `tests/srplus_summary.test.lua` with:

```lua
-- The rules' summary says SR+ in sentences (spec 2026-12-07-levelmates-srplus-design, decisions 1 and 5): the bonus
-- per time and its cap (or none), what a time is (a week from EPGP's reset, or a round), what breaks the count
-- (switching, a raid without it, nothing) and the absences allowed, whether rolling spends it, a tie on the total;
-- nothing of it when off, nor in DKP or EPGP (SR+ goes with a roll or the council)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SP, LR, EP, R, L = ns.SrPlus, ns.LootRaid, ns.Epgp, ns.Roster, ns.L
R.InvalidateGuildRoster()
assert(LR.SetRules({ mode = "roll", reserves = 2 }))
local text = LR.RulesSummary()
assert(text:find(string.format(L.LOOT_RULE_RESERVES, 2), 1, true) and not text:find("SR+", 1, true), "off: the reserves as before: " .. text)
assert(SP.SetRules({ on = true }))
text = LR.RulesSummary()
assert(text:find(string.format(L.SRP_RULE_ON, 10, 50), 1, true) and text:find(string.format(L.SRP_RULE_week, L.EPGP_DAY_4), 1, true)
	and text:find(L.SRP_RULE_switch, 1, true) and text:find(string.format(L.SRP_RULE_GRACE, 3), 1, true) and text:find(L.SRP_RULE_TIE_reroll, 1, true)
	and not text:find(L.SRP_RULE_SPEND, 1, true), "the defaults: +10 up to +50, a week from Wednesday, a switch loses it, 3 absences, a tie rolls again: " .. text)
assert(SP.SetRules({ miss = "lose", grace = 0, spend = true, tie = "bonus" }))
text = LR.RulesSummary()
assert(text:find(L.SRP_RULE_lose, 1, true) and text:find(L.SRP_RULE_NOGRACE, 1, true) and text:find(L.SRP_RULE_SPEND, 1, true) and text:find(L.SRP_RULE_TIE_bonus, 1, true)
	and not text:find(L.SRP_RULE_switch, 1, true), "a raid without it loses it, no absence, spent, the higher bonus: " .. text)
assert(SP.SetRules({ bonus = 25, cap = 0, per = "round", miss = "keep" }))
text = LR.RulesSummary()
assert(text:find(string.format(L.SRP_RULE_ON_NOCAP, 25), 1, true) and text:find(L.SRP_RULE_round, 1, true) and text:find(L.SRP_RULE_keep, 1, true)
	and not text:find(L.SRP_RULE_lose, 1, true) and not text:find(L.SRP_RULE_NOGRACE, 1, true), "+25, no cap, a round, kept (absences say nothing): " .. text)
assert(SP.SetRules({ per = "week" }) and EP.SetRules({ weekday = 3 }))
assert(LR.RulesSummary():find(string.format(L.SRP_RULE_week, L.EPGP_DAY_3), 1, true), "EPGP's reset day: Tuesday")
assert(LR.SetRules({ mode = "council" }) and LR.RulesSummary():find(string.format(L.SRP_RULE_ON_NOCAP, 25), 1, true), "the council too")
assert(LR.SetRules({ mode = "dkp" }) and not LR.RulesSummary():find("SR+", 1, true), "DKP: not said")
assert(LR.SetRules({ mode = "epgp" }) and not LR.RulesSummary():find("SR+", 1, true), "EPGP: not said")
assert(LR.SetRules({ mode = "roll" }) and SP.SetRules({ on = false }) and not LR.RulesSummary():find("SR+", 1, true), "off again")
print("ok")
```

- [ ] **Step 3: Run the tests to verify they fail**

Run: `node tools/run-lua-test.mjs LevelMates tests/srplus_rules.test.lua`
Expected: FAIL with `LUA ERROR in tests/srplus_rules.test.lua: tests/srplus_rules.test.lua:12: defaults`.
Run: `node tools/run-lua-test.mjs LevelMates tests/srplus_summary.test.lua`
Expected: FAIL with `LUA ERROR in tests/srplus_summary.test.lua: tests/srplus_summary.test.lua:16: the defaults: +10 up to +50, a week from Wednesday, a switch loses it, 3 absences, a tie rolls again: Loot is handed out by rolls. …`.

Tasks 1-3 left `miss` as lose/keep with "lose" by default; the existing Rules-page test checks that default, so this task changes its one line (Task 5 rewrites that test).

- [ ] **Step 4: In `LevelMates/SrPlus.lua`, replace**

```lua
-- default: on or off, the bonus per time, its cap, what counts as a time (a week from EPGP's reset, or a round of
-- reserves) and what missing a time does (loses the bonus or keeps it). The bonus is worked out from synced records,
-- never stored, so every client with the same records says the same number.
-- Records, board records synced by guild outside instances and held inside:
--   lsr: the settings (id "rules"), officers only.
--   lrh: someone reserved an item in a period: n (the name), i (the item), pd (the period: "w" .. a week's start, or
--        "r" .. the round's opening). Written by officers' clients while a round is open, once (only when missing);
--        its id comes from the three, and any officer may write the same one again, so two officers end with one copy.
```

with:

```lua
-- default: on or off, the bonus per time, its cap, what counts as a time (a week from EPGP's reset, or a round of
-- reserves), what breaks the count (switching to another item, a raid without it, or nothing) and how many absences
-- in a row it allows, whether rolling spends it, and how a tie on the total goes. The bonus is worked out from synced
-- records, never stored, so every client with the same records says the same number.
-- Records, board records synced by guild outside instances and held inside:
--   lsr: the settings (id "rules"), officers only.
--   lrh: someone's reserve of an item in a period, as it stood at the round's lock: n (the name), i (the item; 0: in
--        the group then, nothing reserved), pd (the period: "w" .. a week's start, or "r" .. the round's opening).
--        Written by officers' clients once a round (only when missing); its id comes from the three, and any officer
--        may write the same one again, so two officers end with one copy. It lives as long as an award (180 days),
--        so a bonus never outlives the award that reset it.
```

- [ ] **Step 5: In `LevelMates/SrPlus.lua`, replace**

```lua
SP.PERIODS, SP.MISSES = { "week", "round" }, { "lose", "keep" }
local function oneOf(list, v) for _, x in ipairs(list) do if x == v then return v end end end
-- (on, bp the bonus per time, cap, per, miss: never e, v, id or o, which travel beside the data)
S.Define("lsr", { class = "board", life = SP.LIFE, writerOwns = true,
	fields = { on = C.V.int(0, 1), bp = C.V.int(1, 100), cap = C.V.int(0, 500), per = C.V.oneOf("week", "round"), miss = C.V.oneOf("lose", "keep") },
```

with:

```lua
SP.HISTORY_LIFE = LT.AWARD_LIFE
SP.PERIODS, SP.MISSES, SP.TIES = { "week", "round" }, { "switch", "lose", "keep" }, { "reroll", "bonus" }
local function oneOf(list, v) for _, x in ipairs(list) do if x == v then return v end end end
-- (on, bp the bonus per time, cap, per, miss, gr the absences allowed, sp spent by rolling, tie: never e, v, id or o,
-- which travel beside the data)
S.Define("lsr", { class = "board", life = SP.LIFE, writerOwns = true,
	fields = { on = C.V.int(0, 1), bp = C.V.int(1, 100), cap = C.V.int(0, 500), per = C.V.oneOf("week", "round"), miss = C.V.oneOf("switch", "lose", "keep"),
		gr = C.V.int(0, 20), sp = C.V.int(0, 1), tie = C.V.oneOf("reroll", "bonus") },
```

- [ ] **Step 6: In `LevelMates/SrPlus.lua`, replace**

```lua
S.Define("lrh", { class = "board", life = SP.LIFE, relayMax = 5000,   -- a year of reserves: whoever joins late still works out the same bonus
	fields = { n = C.V.text(48), i = C.V.int(1, 999999), pd = C.V.word(16) }, required = { "n", "i", "pd" },
```

with:

```lua
S.Define("lrh", { class = "board", life = SP.HISTORY_LIFE, relayMax = 5000,   -- half a year of raids: whoever joins late still works out the same bonus
	fields = { n = C.V.text(48), i = C.V.int(0, 999999), pd = C.V.word(16) }, required = { "n", "i", "pd" },
```

- [ ] **Step 7: In `LevelMates/SrPlus.lua`, replace**

```lua
-- on, bonus (per time, 1-100), cap (0: none, up to 500), per ("week" or "round"), miss ("lose" or "keep")
function SP.Rules()
	local rec = S.Get("lsr", "rules")
	local d = rec and rec.d or {}
	return { on = d.on == 1, bonus = d.bp or 10, cap = d.cap or 50, per = d.per or "week", miss = d.miss or "lose" }
end
```

with:

```lua
-- on, bonus (per time, 1-100), cap (0: none, up to 500), per ("week" or "round"), miss ("switch", "lose" or "keep"),
-- grace (absences in a row allowed, 0-20), spend (rolling with it spends it), tie ("reroll" or "bonus")
function SP.Rules()
	local rec = S.Get("lsr", "rules")
	local d = rec and rec.d or {}
	return { on = d.on == 1, bonus = d.bp or 10, cap = d.cap or 50, per = d.per or "week", miss = d.miss or "switch", grace = d.gr or 3, spend = d.sp == 1,
		tie = d.tie or "reroll" }
end
```

- [ ] **Step 8: In `LevelMates/SrPlus.lua`, replace**

```lua
-- Officers only. Any of the five; an unknown value keeps what was there. Nothing changed: nothing written (true).
```

with:

```lua
-- Officers only. Any of the eight; an unknown value keeps what was there. Nothing changed: nothing written (true).
```

- [ ] **Step 9: In `LevelMates/SrPlus.lua`, replace**

```lua
	cur.miss = oneOf(SP.MISSES, r.miss) or cur.miss
	if cur.on == old.on and cur.bonus == old.bonus and cur.cap == old.cap and cur.per == old.per and cur.miss == old.miss then return true end
	return S.Put("lsr", "rules", { on = cur.on and 1 or 0, bp = cur.bonus, cap = cur.cap, per = cur.per, miss = cur.miss }) and true or false
```

with:

```lua
	cur.miss = oneOf(SP.MISSES, r.miss) or cur.miss
	cur.grace = clamp(r.grace, 0, 20) or cur.grace
	if r.spend ~= nil then cur.spend = (r.spend == true or r.spend == 1) end
	cur.tie = oneOf(SP.TIES, r.tie) or cur.tie
	local same = true
	for k, v in pairs(cur) do if old[k] ~= v then same = false end end
	if same then return true end
	return S.Put("lsr", "rules", { on = cur.on and 1 or 0, bp = cur.bonus, cap = cur.cap, per = cur.per, miss = cur.miss, gr = cur.grace, sp = cur.spend and 1 or 0,
		tie = cur.tie }) and true or false
```

- [ ] **Step 10: In `LevelMates/SrPlus.lua`, replace**

```lua
-- SR+ in sentences, for the rules' summary: the bonus and its cap, what a time is, what missing one does; "" when off.
```

with:

```lua
-- SR+ in sentences, for the rules' summary: the bonus and its cap, what a time is, what breaks the count and the
-- absences allowed, spending, a tie; "" when off.
```

- [ ] **Step 11: In `LevelMates/SrPlus.lua`, replace**

```lua
	out[3] = L["SRP_RULE_" .. r.miss]
	return table.concat(out, "\n")
```

with:

```lua
	out[3] = L["SRP_RULE_" .. r.miss]
	if r.miss ~= "keep" then out[#out + 1] = r.grace > 0 and string.format(L.SRP_RULE_GRACE, r.grace) or L.SRP_RULE_NOGRACE end
	if r.spend then out[#out + 1] = L.SRP_RULE_SPEND end
	out[#out + 1] = L["SRP_RULE_TIE_" .. r.tie]
	return table.concat(out, "\n")
```

- [ ] **Step 12: In `LevelMates/Locales/enUS.lua`, replace**

```lua
L.SRP_RULE_lose = "A time you do not reserve it loses the bonus (a time nobody reserved anything does not count)."
L.SRP_RULE_keep = "A time you do not reserve it keeps the bonus."
```

with:

```lua
L.SRP_RULE_switch = "Reserving another item instead of it loses the bonus; a time you reserve nothing does not."
L.SRP_RULE_lose = "A raid you are at without reserving it loses the bonus."
L.SRP_RULE_keep = "A time you do not reserve it keeps the bonus."
L.SRP_RULE_GRACE = "Up to %d times in a row away from the raids keep it; more lose it."
L.SRP_RULE_NOGRACE = "A time away from the raids loses it."
L.SRP_RULE_SPEND = "Rolling with the bonus spends it: the count starts again after each roll for the item, won or not."
L.SRP_RULE_TIE_reroll = "A tie on the total: those tied roll again."
L.SRP_RULE_TIE_bonus = "A tie on the total goes to the higher bonus, then the higher roll."
```

- [ ] **Step 13: In `LevelMates/Locales/esES.lua`, replace**

```lua
L.SRP_RULE_lose = "Si una vez no lo reservas, pierdes el bonus (una vez en que nadie reservó nada no cuenta)."
L.SRP_RULE_keep = "Si una vez no lo reservas, conservas el bonus."
```

with:

```lua
L.SRP_RULE_switch = "Si reservas otro objeto en su lugar, pierdes el bonus; una vez en que no reservas nada, no."
L.SRP_RULE_lose = "Si vas a una banda y no lo reservas, pierdes el bonus."
L.SRP_RULE_keep = "Si una vez no lo reservas, conservas el bonus."
L.SRP_RULE_GRACE = "Hasta %d veces seguidas sin ir a las bandas lo conservan; más, lo pierden."
L.SRP_RULE_NOGRACE = "Una vez sin ir a las bandas lo pierde."
L.SRP_RULE_SPEND = "Tirar con el bonus lo gasta: la cuenta vuelve a empezar tras cada tirada por el objeto, la ganes o no."
L.SRP_RULE_TIE_reroll = "Empate en el total: los empatados vuelven a tirar."
L.SRP_RULE_TIE_bonus = "Empate en el total: gana el bonus más alto, y luego la tirada más alta."
```

- [ ] **Step 14: In `LevelMates/Locales/enUS.lua`, replace**

```lua
L.SRP_PER_week = "A week"; L.SRP_PER_round = "A round"; L.SRP_MISS_lose = "Loses it"; L.SRP_MISS_keep = "Keeps it"
```

with:

```lua
L.SRP_PER_week = "A week"; L.SRP_PER_round = "A round"; L.SRP_MISS_switch = "Lost on a switch"; L.SRP_MISS_lose = "Loses it"; L.SRP_MISS_keep = "Keeps it"
```

- [ ] **Step 15: In `LevelMates/Locales/esES.lua`, replace**

```lua
L.SRP_PER_week = "Una semana"; L.SRP_PER_round = "Una ronda"; L.SRP_MISS_lose = "Lo pierde"; L.SRP_MISS_keep = "Lo conserva"
```

with:

```lua
L.SRP_PER_week = "Una semana"; L.SRP_PER_round = "Una ronda"; L.SRP_MISS_switch = "Lo pierde si cambia"; L.SRP_MISS_lose = "Lo pierde"; L.SRP_MISS_keep = "Lo conserva"
```

- [ ] **Step 16: In `tests/srplus_rules_page.test.lua`, replace**

```lua
and P.sr.miss:GetText() == L.SRP_MISS_lose, "a week from Wednesday, missing loses it")
```

with:

```lua
and P.sr.miss:GetText() == L.SRP_MISS_switch, "a week from Wednesday, a switch loses it")
```

- [ ] **Step 17: Run the tests**

Run: `node tools/run-lua-test.mjs LevelMates tests/srplus_rules.test.lua`
Expected: `ok tests/srplus_rules.test.lua`.
Run: `node tools/run-lua-test.mjs LevelMates tests/srplus_summary.test.lua`
Expected: `ok tests/srplus_summary.test.lua`.
Then `node tools/check-lua.mjs LevelMates | grep -v '^ok'` (no output) and the loot tests (Conventions): every line `ok …`.

- [ ] **Step 18: Commit**

```bash
git add LevelMates/Locales/enUS.lua LevelMates/Locales/esES.lua LevelMates/SrPlus.lua tests/srplus_rules.test.lua tests/srplus_rules_page.test.lua tests/srplus_summary.test.lua
git commit -m "feat(srplus): what breaks the count (switch, lose, keep), absences, spending and ties as settings; the history lives 180 days

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

---

### Task 5: The Rules page: absences, spending, the tie

**Files:**
- Modify: `LevelMates/Board.lua`
- Modify: `LevelMates/Locales/enUS.lua`
- Modify: `LevelMates/Locales/esES.lua`
- Test: `tests/srplus_rules_page.test.lua` (replaced)

- [ ] **Step 1: Write the failing test**

Replace the whole file `tests/srplus_rules_page.test.lua` with:

```lua
-- The Rules page's SR+ column (spec 2026-12-07-levelmates-srplus-design, decision 1): with a roll or the council
-- chosen, officers see it where EPGP's and DKP's go (never with them): on or off; with it on, the bonus per time, the
-- cap, what a time is (with the reset, EPGP's, when a week), what breaks the count (three ways) and the absences
-- allowed (not when nothing breaks it), whether rolling spends it, a tie on the total; Save writes them; members read
-- the summary
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local B, LR, EP, SP, S, L, R = ns.Board, ns.LootRaid, ns.Epgp, ns.SrPlus, ns.Sync, ns.L, ns.Roster
R.InvalidateGuildRoster()
B.Toggle(); B.ShowTab("loot")
B.lootRulesButton.scripts.OnClick(B.lootRulesButton)
local P = B.lootRules
assert(P.sr and P.sr.on and P.sr.bonus and P.sr.cap and P.sr.per and P.sr.day and P.sr.miss and P.sr.grace and P.sr.spend and P.sr.tie, "the SR+ controls")
-- the council (the default mode): the column, off; nothing else of it
assert(P.sr.on:IsShown() and P.sr.on:GetText() == L.DKP_OFF and not P.sr.bonus:IsShown() and not P.sr.per:IsShown() and not P.sr.miss:IsShown()
	and not P.sr.grace:IsShown() and not P.sr.spend:IsShown() and not P.sr.tie:IsShown(), "off: only the switch")
assert(not P.dk.pricing:IsShown() and not P.ep.decay:IsShown(), "no DKP or EPGP column")
-- saving the council's rules as they are writes no SR+ record
P.save.scripts.OnClick(P.save)
assert(S.Get("lsr", "rules") == nil, "nothing changed: no lsr")
-- on: the rest, with the defaults; the reset with a week
P.sr.on.scripts.OnClick(P.sr.on)
assert(P.sr.on.checked and P.sr.on:GetText() == L.DKP_ON and P.sr.bonus:GetText() == "10" and P.sr.cap:GetText() == "50", "on: the numbers")
assert(P.sr.per:IsShown() and P.sr.per:GetText() == L.SRP_PER_week and P.sr.day:IsShown() and P.sr.day:GetText() == L.EPGP_DAY_4 and P.sr.miss:GetText() == L.SRP_MISS_switch, "a week from Wednesday, a switch loses it")
assert(P.sr.grace:IsShown() and P.sr.grace:GetText() == "3" and P.sr.spend:IsShown() and P.sr.spend:GetText() == L.DKP_OFF and P.sr.tie:GetText() == L.SRP_TIE_reroll, "3 absences, not spent, a tie rolls again")
-- a round: no reset
P.sr.per.scripts.OnClick(P.sr.per); STUB.MenuEntry(L.SRP_PER_round).cb()
assert(P.sr.per:GetText() == L.SRP_PER_round and not P.sr.day:IsShown() and not P.sr.hour:IsShown() and not P.sr.reset:IsShown(), "a round: no reset")
-- kept whatever happens: no absences to count
P.sr.miss.scripts.OnClick(P.sr.miss); STUB.MenuEntry(L.SRP_MISS_keep).cb()
assert(P.sr.miss:GetText() == L.SRP_MISS_keep and not P.sr.grace:IsShown(), "keep: no absences box")
P.sr.bonus:SetText("15"); P.sr.cap:SetText("0")
P.sr.spend.scripts.OnClick(P.sr.spend)
P.sr.tie.scripts.OnClick(P.sr.tie); STUB.MenuEntry(L.SRP_TIE_bonus).cb()
assert(P.sr.spend.checked and P.sr.spend:GetText() == L.DKP_ON and P.sr.tie:GetText() == L.SRP_TIE_bonus, "spent, the higher bonus")
-- a roll: the same column, the draft kept; DKP: DKP's instead
P.mode.scripts.OnClick(P.mode); STUB.MenuEntry(L.LC_MODE_dkp).cb()
assert(P.dk.pricing:IsShown() and not P.sr.on:IsShown() and not P.sr.per:IsShown() and not P.sr.tie:IsShown(), "DKP's column instead")
P.mode.scripts.OnClick(P.mode); STUB.MenuEntry(L.LC_MODE_roll).cb()
assert(P.sr.on:IsShown() and P.sr.per:GetText() == L.SRP_PER_round and P.sr.miss:GetText() == L.SRP_MISS_keep and P.sr.tie:GetText() == L.SRP_TIE_bonus, "a roll: the draft kept")
P.save.scripts.OnClick(P.save)
local r = SP.Rules()
assert(LR.Rules().mode == "roll" and r.on and r.bonus == 15 and r.cap == 0 and r.per == "round" and r.miss == "keep" and r.grace == 3 and r.spend and r.tie == "bonus", "saved")
assert(P.summary.text:find(string.format(L.SRP_RULE_ON_NOCAP, 15), 1, true) and P.summary.text:find(L.SRP_RULE_round, 1, true)
	and P.summary.text:find(L.SRP_RULE_SPEND, 1, true) and P.summary.text:find(L.SRP_RULE_TIE_bonus, 1, true), "the summary: " .. tostring(P.summary.text))
-- a raid without it loses it, one absence allowed
P.sr.miss.scripts.OnClick(P.sr.miss); STUB.MenuEntry(L.SRP_MISS_lose).cb()
assert(P.sr.grace:IsShown(), "lose: the absences box again")
P.sr.grace:SetText("1")
P.save.scripts.OnClick(P.save)
assert(SP.Rules().miss == "lose" and SP.Rules().grace == 1 and P.summary.text:find(string.format(L.SRP_RULE_GRACE, 1), 1, true), "lose, 1 absence")
-- back to a week on Tuesday: the day is EPGP's, written there
P.sr.per.scripts.OnClick(P.sr.per); STUB.MenuEntry(L.SRP_PER_week).cb()
assert(P.sr.reset:IsShown() and P.sr.hour:IsShown() and P.sr.hour:GetText() == "7", "a week: the reset, 07:00")
P.sr.day.scripts.OnClick(P.sr.day); STUB.MenuEntry(L.EPGP_DAY_3).cb()
P.save.scripts.OnClick(P.save)
assert(SP.Rules().per == "week" and EP.Rules().weekday == 3 and EP.Rules().resetHour == 7 and not EP.Rules().on, "the reset day in EPGP's rules, EPGP still off")
assert(P.summary.text:find(string.format(L.SRP_RULE_week, L.EPGP_DAY_3), 1, true), "Tuesday in the summary")
-- the US preset: Tuesday at 15:00, said in the summary
P.sr.reset.scripts.OnClick(P.sr.reset); STUB.MenuEntry(L.EPGP_RESET_us).cb()
P.save.scripts.OnClick(P.save)
assert(EP.Rules().weekday == 3 and EP.Rules().resetHour == 15, "US saved from SR+'s column")
assert(P.summary.text:find(string.format(L.SRP_RULE_week, string.format(L.EPGP_RESET_AT, L.EPGP_DAY_3, "15:00")), 1, true), "the hour in the summary: " .. tostring(P.summary.text))
-- off again: kept as they were
P.sr.on.scripts.OnClick(P.sr.on); P.save.scripts.OnClick(P.save)
assert(not SP.Rules().on and SP.Rules().bonus == 15 and SP.Rules().spend and not P.sr.bonus:IsShown() and not P.sr.spend:IsShown(), "off, the settings kept")
-- members: only the summary
P.sr.on.scripts.OnClick(P.sr.on); P.save.scripts.OnClick(P.save)
STUB.iAmOfficer = false; STUB.guildRoles = { Ana = 2 }; R.InvalidateGuildRoster()
B.Refresh()
assert(not P.sr.on:IsShown() and not P.sr.bonus:IsShown() and not P.sr.tie:IsShown() and P.summary:IsShown() and P.summary.text:find(string.format(L.SRP_RULE_ON_NOCAP, 15), 1, true), "members read the rules")
print("ok")
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `node tools/run-lua-test.mjs LevelMates tests/srplus_rules_page.test.lua`
Expected: FAIL with `LUA ERROR in tests/srplus_rules_page.test.lua: tests/srplus_rules_page.test.lua:15: the SR+ controls`.

- [ ] **Step 3: In `LevelMates/Board.lua`, replace**

```lua
				ns.SrPlus.SetRules({ on = P.draft.srOn, bonus = tonumber(P.sr.bonus:GetText()), cap = tonumber(P.sr.cap:GetText()), per = P.draft.srPer, miss = P.draft.srMiss })
```

with:

```lua
				ns.SrPlus.SetRules({ on = P.draft.srOn, bonus = tonumber(P.sr.bonus:GetText()), cap = tonumber(P.sr.cap:GetText()), per = P.draft.srPer, miss = P.draft.srMiss,
					grace = tonumber(P.sr.grace:GetText()), spend = P.draft.srSpend, tie = P.draft.srTie })
```

- [ ] **Step 4: In `LevelMates/Board.lua`, replace**

```lua
		srLabel(L.SRP_L_MISS, -212, nil, true); P.sr.miss = srPick(-208, L.SRP_L_MISS, "SRP_MISS_", SP.MISSES, "srMiss")
```

with:

```lua
		srLabel(L.SRP_L_MISS, -212, nil, true); P.sr.miss = srPick(-208, L.SRP_L_MISS, "SRP_MISS_", SP.MISSES, "srMiss")
		P.sr.graceLabel = srLabel(L.SRP_L_GRACE, -238, nil, true); P.sr.grace = srBox(-234, 2)
		srLabel(L.SRP_L_SPEND, -264, nil, true)
		P.sr.spend = W.Chip(rp, ""); P.sr.spend:SetPoint("TOPLEFT", EPB, -260); P.sr.spend:SetWidth(60)
		P.sr.spend:SetScript("OnClick", function() P.draft.srSpend = not P.draft.srSpend; B.RefreshLootRules() end)
		table.insert(P.sr.controls, P.sr.spend); table.insert(P.sr.detail, P.sr.spend)
		srLabel(L.SRP_L_TIE, -290, nil, true); P.sr.tie = srPick(-286, L.SRP_L_TIE, "SRP_TIE_", SP.TIES, "srTie")
```

- [ ] **Step 5: In `LevelMates/Board.lua`, replace**

```lua
-- The Rules page's SR+ column (spec 2026-12-07, block 3): the draft's choices; the rest only with SR+ on, the reset
-- (day, hour, preset) only when a time is a week.
function B.RefreshSrRules(P, d, er)
	P.sr.on:SetChecked(d.srOn); P.sr.on:SetText(d.srOn and L.DKP_ON or L.DKP_OFF)
	P.sr.per:SetText(L["SRP_PER_" .. d.srPer]); P.sr.miss:SetText(L["SRP_MISS_" .. d.srMiss])
	B.RefreshResetRow(P.sr.resetRow, d, er)
	for _, x in ipairs(P.sr.detail) do x:SetShown(d.srOn) end
	local week = d.srOn and d.srPer == "week"
	for _, x in ipairs(P.sr.resetRow.all) do x:SetShown(week) end
end
```

with:

```lua
-- The Rules page's SR+ column (spec 2026-12-07, block 3): the draft's choices; the rest only with SR+ on, the reset
-- (day, hour, preset) only when a time is a week, the absences allowed only when something breaks the count.
function B.RefreshSrRules(P, d, er)
	P.sr.on:SetChecked(d.srOn); P.sr.on:SetText(d.srOn and L.DKP_ON or L.DKP_OFF)
	P.sr.per:SetText(L["SRP_PER_" .. d.srPer]); P.sr.miss:SetText(L["SRP_MISS_" .. d.srMiss])
	P.sr.spend:SetChecked(d.srSpend); P.sr.spend:SetText(d.srSpend and L.DKP_ON or L.DKP_OFF)
	P.sr.tie:SetText(L["SRP_TIE_" .. d.srTie])
	B.RefreshResetRow(P.sr.resetRow, d, er)
	for _, x in ipairs(P.sr.detail) do x:SetShown(d.srOn) end
	local week = d.srOn and d.srPer == "week"
	for _, x in ipairs(P.sr.resetRow.all) do x:SetShown(week) end
	local grace = d.srOn and d.srMiss ~= "keep"
	P.sr.graceLabel:SetShown(grace); P.sr.grace:SetShown(grace)
end
```

- [ ] **Step 6: In `LevelMates/Board.lua`, replace**

```lua
		P.draft.srOn, P.draft.srPer, P.draft.srMiss = sr.on, sr.per, sr.miss
		P.sr.bonus:SetText(tostring(sr.bonus)); P.sr.cap:SetText(tostring(sr.cap))
```

with:

```lua
		P.draft.srOn, P.draft.srPer, P.draft.srMiss, P.draft.srSpend, P.draft.srTie = sr.on, sr.per, sr.miss, sr.spend, sr.tie
		P.sr.bonus:SetText(tostring(sr.bonus)); P.sr.cap:SetText(tostring(sr.cap)); P.sr.grace:SetText(tostring(sr.grace))
```

- [ ] **Step 7: Append to the end of `LevelMates/Locales/enUS.lua`**

```lua
L.SRP_L_GRACE = "Absences in a row"; L.SRP_L_SPEND = "Spent by rolling"; L.SRP_L_TIE = "A tie on the total"; L.SRP_TIE_reroll = "Roll again"; L.SRP_TIE_bonus = "Higher bonus"
```

- [ ] **Step 8: Append to the end of `LevelMates/Locales/esES.lua`**

```lua
L.SRP_L_GRACE = "Ausencias seguidas"; L.SRP_L_SPEND = "Se gasta al tirar"; L.SRP_L_TIE = "Empate en el total"; L.SRP_TIE_reroll = "Volver a tirar"; L.SRP_TIE_bonus = "Más bonus"
```

- [ ] **Step 9: Run the tests**

Run: `node tools/run-lua-test.mjs LevelMates tests/srplus_rules_page.test.lua`
Expected: `ok tests/srplus_rules_page.test.lua`.
Then `node tools/check-lua.mjs LevelMates | grep -v '^ok'` (no output) and the loot tests (Conventions): every line `ok …`.

- [ ] **Step 10: Commit**

```bash
git add LevelMates/Board.lua LevelMates/Locales/enUS.lua LevelMates/Locales/esES.lua tests/srplus_rules_page.test.lua
git commit -m "feat(srplus): the Rules page's SR+ column gets the absences allowed, spending and the tie

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

---

### Task 6: Verified rolls: the master checks every roll answer against the game's roll lines

**Files:**
- Modify: `LevelMates/DkpRules.lua`
- Modify: `LevelMates/Locales/enUS.lua`
- Modify: `LevelMates/Locales/esES.lua`
- Modify: `LevelMates/LootSession.lua`
- Modify: `LevelMates/LootWindow.lua`
- Modify: `tests/dkp_fixed_roll.test.lua`
- Test: `tests/loot_verified_rolls.test.lua` (new)

- [ ] **Step 1: Write the failing test**

Create `tests/loot_verified_rolls.test.lua`:

```lua
-- Verified rolls (spec 2026-12-07-levelmates-srplus-design, decision 7): the master's client keeps the game's roll
-- lines it sees (name, number, range) for a minute; a roll answer counts as verified only when its line was seen with
-- the same number and range (before the answer, or up to a minute after it), one line for one answer. An unverified
-- roll still shows, marked "63?" with a tooltip, and ranks after the verified ones of its group: in a roll session and
-- at a fixed DKP price decided by a roll. No message changes.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4, Sara = 4, Pedro = 4 }; STUB.iAmOfficer = true
for _, n in ipairs({ "Sara", "Pedro" }) do STUB.guildMembers[n] = true end
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local LT, LW, LS, LR, DR, C, L, R = ns.Loot, ns.LootWindow, ns.LootSession, ns.LootRaid, ns.DkpRules, ns.Comm, ns.L, ns.Roster
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
local function shown() local out = {}; for _, r in ipairs(LW.rows) do if r:IsShown() then out[#out + 1] = r end end; return out end
local function names(rows) local t = {}; for _, r in ipairs(rows) do t[#t + 1] = r.candidate.name end; return table.concat(t, ",") end
local function line(name, v, hi) STUB.Fire("CHAT_MSG_SYSTEM", string.format(RANDOM_ROLL_RESULT, name, v, 1, hi)) end
C_PartyInfo = { GetLootMethod = function() return 2 end }; Enum.LootMethod = { Master = 2 }
STUB.inInstance = true; STUB.groupSize = 6
IsInGroup = function() return true end; IsInRaid = function() return false end
for i, n in ipairs({ "Mario", "Ana", "Luis", "Sara", "Pedro" }) do STUB.units["party" .. i] = { name = n } end
GetNumLootItems = function() return 1 end
GetLootSlotLink = function() return STUB.items[9101] end
GetLootSlotInfo = function() return 134400, "x", 1, 0, 4 end
GetMasterLootCandidate = nil; GiveMasterLoot = nil
assert(LR.SetRules({ mode = "roll" }))
STUB.Fire("LOOT_OPENED")
local sid = LS.session.id
local function answer(name, r, v, m) STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9101, r = r, v = v or 0, m = m }), "WHISPER", name .. "-Testrealm") end
-- Pedro's line is too old by the time he answers; Mario's comes before his answer; Luis says 99 with no line; Ana's
-- line is a /roll 50; Sara answers first and her line follows
line("Pedro", 55, 100)
STUB.Advance(70)
line("Mario", 63, 100); answer("Mario", "roll", 63, 100)
answer("Luis", "roll", 99, 100)
line("Ana", 40, 50); answer("Ana", "roll", 40, 100)
answer("Pedro", "roll", 55, 100)
answer("Sara", "roll", 70, 100); STUB.Advance(5); line("Sara", 70, 100)
LW.Select(1)
local rows = shown()
assert(names(rows) == "Sara,Mario,Luis,Pedro,Ana,Tester", "verified first, then the unverified by their numbers: " .. names(rows))
local s = LS.session.responses[9101]
assert(s.Mario.ok == true and s.Sara.ok == true and s.Luis.ok == false and s.Ana.ok == false and s.Pedro.ok == false, "verified: Mario and Sara")
assert(rows[2].resp.text == string.format(L.LS_ROLL_OF, 63, 100) and rows[3].resp.text == string.format(L.LS_ROLL_UNSEEN, 99, 100), "the mark: " .. tostring(rows[3].resp.text))
assert(rows[3].unseen and not rows[1].unseen, "marked rows")
GameTooltip.lines = {}
rows[3].respTip.scripts.OnEnter(rows[3].respTip)
assert(table.concat(GameTooltip.lines, " ") == L.LW_ROLL_UNSEEN_TIP, "the tooltip says why")
GameTooltip.lines = {}
rows[1].respTip.scripts.OnEnter(rows[1].respTip)
assert(#GameTooltip.lines == 0, "no tooltip on a verified roll")
-- one line, one answer: Mario's line is spent; the same number again is not verified by it
answer("Mario", "roll", 63, 100)
assert(LS.session.responses[9101].Mario.ok == false, "a line verifies one answer")
LS.Close(); STUB.Fire("LOOT_CLOSED")

-- a fixed DKP price decided by a roll: both can pay; Ana's 90 was never seen, Mario's 40 was
for name, p in pairs({ Mario = 100, Ana = 100 }) do LT.Post(name, p, "adj", "inicio") end
assert(LR.SetRules({ mode = "dkp" }) and DR.SetRules({ pricing = "fixed", winner = "roll", osPct = 50 }))
STUB.Fire("LOOT_OPENED")
sid = LS.session.id
answer("Mario", "main"); answer("Ana", "main")
line("Mario", 40, 100); answer("Mario", "main", 40, 100)
answer("Ana", "main", 90, 100)
LW.Select(1)
rows = shown()
assert(names(rows):find("^Mario,Ana"), "the verified roll first: " .. names(rows))
assert(rows[2].resp.text == L.EPGP_R_main .. " · " .. string.format(L.LS_ROLL_UNSEEN, 90, 100), "marked beside the answer: " .. tostring(rows[2].resp.text))
print("ok")
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `node tools/run-lua-test.mjs LevelMates tests/loot_verified_rolls.test.lua`
Expected: FAIL with `LUA ERROR in tests/loot_verified_rolls.test.lua: tests/loot_verified_rolls.test.lua:40: verified first, then the unverified by their numbers: Luis,Sara,Mario,Pedro,Ana,Tester`.

The DKP fixed-price test (`tests/dkp_fixed_roll.test.lua`) answered rolls without any roll line; now they would be marked "?", so it fires the lines first. In the new test: Pedro's line is 70 s older than his answer (expired), Mario's comes first, Luis has none, Ana's is a /roll 50, Sara's follows her answer by 5 s.

- [ ] **Step 3: In `LevelMates/LootSession.lua`, replace**

```lua
function LS.RankOf(r)
	if not r then return LS.SILENT_RANK, 0 end
	if r.r == "roll" then return RANK.roll, (r.m or 100) * 1000 + (r.v or 0) end
```

with:

```lua
-- A roll the master did not see (ok false, spec 2026-12-07, block 3) ranks after every seen one.
function LS.RankOf(r)
	if not r then return LS.SILENT_RANK, 0 end
	if r.r == "roll" then return RANK.roll, (r.ok == false and 0 or 1000000) + (r.m or 100) * 1000 + (r.v or 0) end
```

- [ ] **Step 4: In `LevelMates/LootSession.lua`, replace**

```lua
function LS.WordsOf(r, mode)
	if not r then return "" end
	local text
	if r.r == "bid" then text = string.format(L.LS_BID_OF, r.v or 0)
	elseif r.r == "roll" then text = string.format(L.LS_ROLL_OF, r.v or 0, r.m or 100)
	else text = LS.Word(r.r, mode) end
	if mode == "dkpfix" and r.m and r.r ~= "roll" then text = text .. " · " .. string.format(L.LS_ROLL_OF, r.v or 0, r.m) end   -- the roll that rode on the answer
```

with:

```lua
-- A roll the master did not see is marked: "rolls 63? (1-100)".
function LS.WordsOf(r, mode)
	if not r then return "" end
	local text
	local roll = r.ok == false and L.LS_ROLL_UNSEEN or L.LS_ROLL_OF
	if r.r == "bid" then text = string.format(L.LS_BID_OF, r.v or 0)
	elseif r.r == "roll" then text = string.format(roll, r.v or 0, r.m or 100)
	else text = LS.Word(r.r, mode) end
	if mode == "dkpfix" and r.m and r.r ~= "roll" then text = text .. " · " .. string.format(roll, r.v or 0, r.m) end   -- the roll that rode on the answer
```

- [ ] **Step 5: In `LevelMates/LootSession.lua`, replace**

```lua
-- At a fixed DKP price decided by a roll, someone's first roll on an item is theirs for the session: a later answer
-- (main and off-spec, or a pass and back) keeps it, so nobody rolls again for a better number. holder is the
-- master's session or my offer; returns the number and range the answer carries.
local function firstRoll(holder, item, who, r, v, m)
	if holder.mode ~= "dkpfix" or (r ~= "main" and r ~= "os") then return v, m end
	holder.rolls = holder.rolls or {}
	holder.rolls[item] = holder.rolls[item] or {}
	local first = holder.rolls[item][who]
	if first then return first.v, first.m end
	if m then holder.rolls[item][who] = { v = tonumber(v) or 0, m = m } end
	return v, m
end
```

with:

```lua
------------------------------------------------------------------ verified rolls
-- The master's client keeps the game's roll lines it sees (spec 2026-12-07, block 3): name, number and range, for
-- LS.SEEN seconds, the last LS.SEEN_MAX per name. A roll answer is verified (ok) when its line was seen with the same
-- number and range: before the answer, or up to LS.SEEN seconds after it; each line verifies one answer. Unverified
-- answers still count, marked and ranked after the verified ones. Nothing goes on the wire.
LS.SEEN, LS.SEEN_MAX = 60, 5
local seenRolls = {}   -- [name] = { { v, m, at } }, oldest first
local function freshSeen(name)
	local keep = {}
	for _, x in ipairs(seenRolls[name] or {}) do if GetTime() - x.at <= LS.SEEN then keep[#keep + 1] = x end end
	seenRolls[name] = keep
	return keep
end
-- A seen line of name with this number and range, taken (true) so it verifies nothing else.
local function takeSeen(name, v, m)
	local list = freshSeen(name)
	for k, x in ipairs(list) do if x.v == v and x.m == m then table.remove(list, k); return true end end
	return false
end

-- At a fixed DKP price decided by a roll, someone's first roll on an item is theirs for the session: a later answer
-- (main and off-spec, or a pass and back) keeps it, so nobody rolls again for a better number. holder is the
-- master's session or my offer; verify (the master's) says whether a roll answer's line was seen. Returns the number,
-- range and verified flag the answer carries (the kept roll's, once there is one).
local function firstRoll(holder, item, who, r, v, m, verify)
	local keep = holder.mode == "dkpfix" and (r == "main" or r == "os")
	local first = keep and holder.rolls and holder.rolls[item] and holder.rolls[item][who]
	if first then return first.v, first.m, first.ok end
	local ok
	if m and verify then ok = verify() end
	if keep and m then
		holder.rolls = holder.rolls or {}
		holder.rolls[item] = holder.rolls[item] or {}
		holder.rolls[item][who] = { v = tonumber(v) or 0, m = m, ok = ok }
	end
	return v, m, ok
end
```

- [ ] **Step 6: In `LevelMates/LootSession.lua`, replace**

```lua
		local sv, sm = firstRoll(s, item, me(), r, v, max)
		s.responses[item] = s.responses[item] or {}
		s.responses[item][me()] = { r = r, v = sv or 0, n = note, m = sm, t = GetTime() }
```

with:

```lua
		local sv, sm, sok = firstRoll(s, item, me(), r, v, max, function() return true end)   -- my own roll: its line is on my screen
		s.responses[item] = s.responses[item] or {}
		s.responses[item][me()] = { r = r, v = sv or 0, n = note, m = sm, t = GetTime(), ok = sok }
```

- [ ] **Step 7: In `LevelMates/LootSession.lua`, replace**

```lua
sys:SetScript("OnEvent", function(_, _, text)
	freshRolls()
	if not pendingRolls[1] then return end
	text = ns.Plain(text)
	if type(text) ~= "string" then return end
	local who, v, lo, hi = text:match(rollPatternOf())
	if not who or ns.ShortName(who) ~= me() then return end
```

with:

```lua
-- The master's side: someone else's line, while my session runs. An answer that came before its line, still
-- unverified and as recent, is verified by it; else the line waits for its answer.
local function sawRoll(name, v, lo, hi)
	local s = LS.session
	if not s or lo ~= 1 then return end
	for item, byName in pairs(s.responses) do
		local r = byName[name]
		if r and r.ok == false and r.v == v and r.m == hi and GetTime() - (r.t or 0) <= LS.SEEN then
			r.ok = true
			local kept = s.rolls and s.rolls[item] and s.rolls[item][name]
			if kept and kept.v == v and kept.m == hi then kept.ok = true end
			saveSession(); ns.Fire("LM_LOOT_SESSION")
			return
		end
	end
	local list = freshSeen(name)
	list[#list + 1] = { v = v, m = hi, at = GetTime() }
	if #list > LS.SEEN_MAX then table.remove(list, 1) end
end
sys:SetScript("OnEvent", function(_, _, text)
	freshRolls()
	text = ns.Plain(text)
	if type(text) ~= "string" then return end
	local who, v, lo, hi = text:match(rollPatternOf())
	if who and ns.ShortName(who) ~= me() then sawRoll(ns.ShortName(who), tonumber(v), tonumber(lo), tonumber(hi)); return end
	if not pendingRolls[1] then return end
	if not who then return end
```

- [ ] **Step 8: In `LevelMates/LootSession.lua`, replace**

```lua
		local v, m = firstRoll(s, f.i, name, f.r, tonumber(f.v) or 0, tonumber(f.m))
		s.responses[f.i] = s.responses[f.i] or {}
		s.responses[f.i][name] = { r = f.r, v = v, n = f.n, m = m, t = GetTime() }
```

with:

```lua
		local fv, fm = tonumber(f.v) or 0, tonumber(f.m)
		local v, m, ok = firstRoll(s, f.i, name, f.r, fv, fm, function() return takeSeen(name, fv, fm) end)
		s.responses[f.i] = s.responses[f.i] or {}
		s.responses[f.i][name] = { r = f.r, v = v, n = f.n, m = m, t = GetTime(), ok = ok }
```

- [ ] **Step 9: In `LevelMates/DkpRules.lua`, replace**

```lua
		info[c.name] = { group = group, cost = cost, balance = balance, roll = (a and a.m and a.v) or -1 }
```

with:

```lua
		-- a roll the master did not see (ok false) after every seen one
		info[c.name] = { group = group, cost = cost, balance = balance, roll = (a and a.m and a.v) and (a.v + (a.ok == false and 0 or 1000)) or -1 }
```

- [ ] **Step 10: In `LevelMates/LootWindow.lua`, replace**

```lua
		r.resp = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.resp:SetPoint("LEFT", 226, 0); r.resp:SetWidth(90); r.resp:SetJustifyH("LEFT"); r.resp:SetWordWrap(false)
```

with:

```lua
		r.resp = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.resp:SetPoint("LEFT", 226, 0); r.resp:SetWidth(90); r.resp:SetJustifyH("LEFT"); r.resp:SetWordWrap(false)
		-- over the answer: why a roll is marked "63?" (spec 2026-12-07, block 3)
		r.respTip = CreateFrame("Button", nil, r); r.respTip:SetAllPoints(r.resp)
		r.respTip:SetScript("OnEnter", function(self) if r.unseen and GameTooltip then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(L.LW_ROLL_UNSEEN_TIP); GameTooltip:Show() end end)
		r.respTip:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
```

- [ ] **Step 11: In `LevelMates/LootWindow.lua`, replace**

```lua
			local answer = answerOf(c.name)
			r.resp:SetText(LS.WordsOf(answer, LS.session and LS.session.mode))
```

with:

```lua
			local answer = answerOf(c.name)
			r.resp:SetText(LS.WordsOf(answer, LS.session and LS.session.mode))
			r.unseen = answer ~= nil and answer.m ~= nil and answer.ok == false
```

- [ ] **Step 12: Append to the end of `LevelMates/Locales/enUS.lua`**

```lua
L.LS_ROLL_UNSEEN = "rolls %d? (1-%d)"; L.LW_ROLL_UNSEEN_TIP = "Roll not seen by the master: no roll line with this number came from this player."
```

- [ ] **Step 13: Append to the end of `LevelMates/Locales/esES.lua`**

```lua
L.LS_ROLL_UNSEEN = "tira %d? (1-%d)"; L.LW_ROLL_UNSEEN_TIP = "Tirada no vista por el maestro: no le llegó ninguna línea de tirada con ese número de este jugador."
```

- [ ] **Step 14: In `tests/dkp_fixed_roll.test.lua`, replace**

```lua
answer("Mario", "main", 40); answer("Ana", "main", 90); answer("Luis", "main", 99); answer("Pedro", "os", 10); answer("Sara", "os")
```

with:

```lua
-- the master saw their roll lines (verified rolls, spec 2026-12-07 block 3)
for name, v in pairs({ Mario = 40, Ana = 90, Luis = 99, Pedro = 10 }) do STUB.Fire("CHAT_MSG_SYSTEM", string.format(RANDOM_ROLL_RESULT, name, v, 1, 100)) end
answer("Mario", "main", 40); answer("Ana", "main", 90); answer("Luis", "main", 99); answer("Pedro", "os", 10); answer("Sara", "os")
```

- [ ] **Step 15: Run the tests**

Run: `node tools/run-lua-test.mjs LevelMates tests/loot_verified_rolls.test.lua`
Expected: `ok tests/loot_verified_rolls.test.lua`.
Then `node tools/check-lua.mjs LevelMates | grep -v '^ok'` (no output) and the loot tests (Conventions): every line `ok …`.

- [ ] **Step 16: Commit**

```bash
git add LevelMates/DkpRules.lua LevelMates/Locales/enUS.lua LevelMates/Locales/esES.lua LevelMates/LootSession.lua LevelMates/LootWindow.lua tests/dkp_fixed_roll.test.lua tests/loot_verified_rolls.test.lua
git commit -m "feat(loot): verified rolls: the master's client checks every roll answer against the game's roll lines

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

---

### Task 7: The history, written once at the round's lock

**Files:**
- Modify: `LevelMates/Loot.lua`
- Modify: `LevelMates/LootSession.lua`
- Modify: `LevelMates/SrPlus.lua`
- Test: `tests/srplus_history.test.lua` (new)

- [ ] **Step 1: Write the failing test**

Create `tests/srplus_history.test.lua`:

```lua
-- SR+'s history (spec 2026-12-07-levelmates-srplus-design, decision 2): written at the round's lock (the first loot
-- session while it is open, mine or one heard by an officer in the group, or an officer closing it), once a round per
-- officer client: each live reserve within the person's limit, and item 0 for whoever is in the group with none.
-- Reserving and taking back before the lock writes nothing, after it nothing more; no lock, no history. A week is
-- the week the round opened in, a round its opening; members never write it and their copies are refused; another
-- officer's newer copy of the same entry replaces it, anything else under that id is refused
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4, Sara = 4 }; STUB.iAmOfficer = true
STUB.guildMembers.Sara = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SP, LT, LS, LR, EP, S, C, R = ns.SrPlus, ns.Loot, ns.LootSession, ns.LootRaid, ns.Epgp, ns.Sync, ns.Comm, ns.Roster
R.InvalidateGuildRoster()
STUB.groupSize = 5; IsInGroup = function() return true end; IsInRaid = function() return false end
for i, n in ipairs({ "Mario", "Ana", "Luis", "Sara" }) do STUB.units["party" .. i] = { name = n } end
local function sentKind(kind) local n = 0; for _, m in ipairs(STUB.sent) do if C.Decode(m.msg) == kind then n = n + 1 end end; return n end
local function lr(name, item) STUB.Receive("LVLM2", C.Encode("lr", STUB.Rec{ id = "v" .. ns.NameKey(name) .. item, i = item }), "GUILD", name .. "-Testrealm") end
local pd
local function has(name, item, p) return S.Get("lrh", SP.HistoryId(name, item, p or pd)) ~= nil end
assert(LR.SetRules({ mode = "roll" }) and SP.SetRules({ on = true }) and LT.OpenReserves())
local round = S.Get("lro", "round")
pd = "w" .. EP.WeekStart(round.v)
assert(SP.Period() == pd, "this round's period: the week it opened in")
assert(LT.OpenReserves() and S.Get("lro", "round").v == round.v, "open already: the same round")
-- before the lock: reserves come and go, nothing is written
lr("Mario", 9001); lr("Mario", 9002); lr("Mario", 9003)
assert(LT.SetReserveList("Luis: 9002, 9003") == 1 and LT.Reserve(9004) and LT.Unreserve(9004))
STUB.Advance(10)
assert(#S.List("lrh") == 0 and sentKind("lrh") == 0, "nothing before the lock")
-- the lock: my first loot session
assert(LS.Open({ { id = 9001 } }))
assert(has("Mario", 9001) and has("Mario", 9002) and not has("Mario", 9003), "Mario's two; the third is over the limit")
assert(has("Luis", 9002) and has("Luis", 9003), "the officer's list")
assert(not has("Tester", 9004) and has("Tester", 0) and has("Ana", 0) and has("Sara", 0) and not has("Mario", 0), "taken back before the lock; in the group with none: item 0")
local rec = S.Get("lrh", SP.HistoryId("Mario", 9001, pd))
assert(rec.d.n == "Mario" and rec.d.i == 9001 and rec.d.pd == pd and rec.o == "Tester", "its fields")
local n = sentKind("lrh")
assert(n == 7, "seven entries sent: " .. n)
-- after the lock: nothing more this round; taking back keeps it
lr("Mario", 9005); LS.Close(); assert(LS.Open({ { id = 9005 } }))
assert(not has("Mario", 9005) and sentKind("lrh") == n and SP.Lock() == false, "locked: nothing more")
LS.Close()
STUB.Receive("LVLM2", C.Encode("x", STUB.Rec{ t = "lr", id = "v" .. ns.NameKey("Mario") .. "9001" }), "GUILD", "Mario-Testrealm")
assert(#LT.ReservedBy(9001) == 0 and has("Mario", 9001), "taken back after the lock: kept")
assert(LT.CloseReserves())
-- rounds: a round that closes without loot is locked by the officer closing it
assert(SP.SetRules({ per = "round" })); STUB.Advance(5)
assert(LT.OpenReserves())
pd = "r" .. S.Get("lro", "round").v
lr("Sara", 9006)
assert(LT.CloseReserves() and has("Sara", 9006) and has("Mario", 9002), "closed: locked then; the round's opening is its period")
-- a session heard from another master locks it too
STUB.Advance(5); assert(LT.OpenReserves())
pd = "r" .. S.Get("lro", "round").v
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna1", m = "roll", i = "9006", b = 1, t = 0 }), "PARTY", "Ana-Testrealm")
assert(has("Sara", 9006) and has("Mario", 9002), "Ana's session locked it here")
STUB.Receive("LVLM2", C.Encode("lc", { s = "sAna1" }), "PARTY", "Ana-Testrealm")
assert(LT.CloseReserves())
-- no lock, no history: a round that expires unlooted
STUB.Advance(5); assert(LT.OpenReserves())
local quiet = "r" .. S.Get("lro", "round").v
STUB.Advance(LT.RESERVE_LIFE + 60)
assert(not LT.ReservesOpen() and not has("Sara", 9006, quiet), "expired without a lock: nothing")
-- SR+ off: no lock writes
assert(SP.SetRules({ on = false }) and LT.OpenReserves())
pd = "r" .. S.Get("lro", "round").v
lr("Sara", 9007)
assert(LS.Open({ { id = 9007 } }) and not has("Sara", 9007), "off: nothing")
LS.Close(); assert(LT.CloseReserves() and SP.SetRules({ on = true }))
-- a member never writes, and a member's entry is refused
STUB.Advance(5); assert(LT.OpenReserves())
pd = "r" .. S.Get("lro", "round").v
lr("Sara", 9007)
STUB.guildRoles.Tester = 4; STUB.iAmOfficer = false; R.InvalidateGuildRoster()
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna2", m = "roll", i = "9007", b = 1, t = 0 }), "PARTY", "Ana-Testrealm")
assert(not has("Sara", 9007) and SP.Lock() == false, "a member writes nothing")
STUB.Receive("LVLM2", C.Encode("lrh", STUB.Rec{ id = SP.HistoryId("Luis", 9007, pd), n = "Luis", i = 9007, pd = pd }), "GUILD", "Mario-Testrealm")
assert(not has("Luis", 9007), "Mario is no officer")
-- another officer's copy: the same entry, newer, replaces it; other data under that id, or an id that is not its
-- data's, is refused; item 0 is taken
local f = STUB.Rec{ id = SP.HistoryId("Luis", 9007, pd), n = "Luis", i = 9007, pd = pd }
STUB.Receive("LVLM2", C.Encode("lrh", f), "GUILD", "Ana-Testrealm")
local id = SP.HistoryId("Luis", 9007, pd)
assert(S.Get("lrh", id).v == f.v, "Ana's entry is taken")
local g = STUB.Rec{ id = id, n = "Luis", i = 9007, pd = pd }
STUB.Receive("LVLM2", C.Encode("lrh", g), "GUILD", "Ana-Testrealm")
assert(S.Get("lrh", id).v == g.v, "her newer copy replaces it")
STUB.Receive("LVLM2", C.Encode("lrh", STUB.Rec{ id = id, n = "Mario", i = 9007, pd = pd }), "GUILD", "Ana-Testrealm")
assert(S.Get("lrh", id).v == g.v and S.Get("lrh", id).d.n == "Luis", "not someone else's under that id")
STUB.Receive("LVLM2", C.Encode("lrh", STUB.Rec{ id = "h0123456789abcdef", n = "Luis", i = 9008, pd = pd }), "GUILD", "Ana-Testrealm")
assert(S.Get("lrh", "h0123456789abcdef") == nil, "an id that is not its data's")
STUB.Receive("LVLM2", C.Encode("lrh", STUB.Rec{ id = SP.HistoryId("Sara", 0, pd), n = "Sara", i = 0, pd = pd }), "GUILD", "Ana-Testrealm")
assert(has("Sara", 0), "item 0: there, nothing reserved")
print("ok")
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `node tools/run-lua-test.mjs LevelMates tests/srplus_history.test.lua`
Expected: FAIL with `LUA ERROR in tests/srplus_history.test.lua: tests/srplus_history.test.lua:23: attempt to call a nil value (field 'Period')`.

In the test: Mario's third reserve is past the limit (2); Luis's list and Sara's reserves are chosen so nobody else goes past it. `SP.Lock` returns `false` once the round is locked; the expired round needs `STUB.Advance(LT.RESERVE_LIFE + 60)` (about a second of test time).

- [ ] **Step 3: Append to the end of `LevelMates/SrPlus.lua`** (after a blank line)

```lua
------------------------------------------------------------------ the history, at the round's lock
-- The open round's period, as the rules count it now: "w" .. the start of the week it opened in (EPGP's reset,
-- EP.WeekStart), or "r" .. its opening (the round record's revision: the same on every client, new with every round);
-- nil without an open round.
function SP.Period()
	local rec = S.Get("lro", "round")
	if not (rec and rec.d.on == 1) then return nil end
	if SP.Rules().per == "round" then return "r" .. rec.v end
	return "w" .. ns.Epgp.WeekStart(rec.v)
end
-- The round's lock (decision 2): the first loot session opened while it is open (mine as the master, or one I hear
-- as an officer in the group), or an officer closing it, whichever comes first. Then an officer's client writes the
-- round's history, once: each live reserve within its person's limit, and item 0 for each member of my group with
-- none (there, nothing reserved). Reserving and taking back before it write nothing, and nothing more is written for
-- that round after it; a round without loot leaves no history. Each entry only when missing (several officers write
-- the same ids). Returns how many were written, or false.
function SP.Lock()
	if not (SP.Active() and officer(me()) and LT.ReservesOpen()) then return false end
	local c = ns.char or {}
	local round = S.Get("lro", "round").v
	if c.srLocked == round then return false end
	c.srLocked = round
	local pd = SP.Period()
	local n, has = 0, {}
	local function put(name, item)
		local id = SP.HistoryId(name, item, pd)
		if not S.Get("lrh", id) and S.Put("lrh", id, { n = name, i = item, pd = pd }) then n = n + 1 end
	end
	for _, r in ipairs(LT.Reserves()) do
		if not r.over then put(r.name, r.i); has[r.name] = true end
	end
	local ok, grouped = pcall(IsInGroup)
	if ok and ns.Plain(grouped) then
		for _, name in ipairs(ns.LootRaid.GroupNames()) do if not has[name] then put(name, 0) end end
	end
	return n
end
```

- [ ] **Step 4: In `LevelMates/Loot.lua`, replace**

```lua
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false end
	return S.Put("lro", "round", { on = 1 }) and true or false
```

with:

```lua
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false end
	if LT.ReservesOpen() then return true end   -- one round at a time: SR+ (SrPlus.lua) knows a round by its opening
	return S.Put("lro", "round", { on = 1 }) and true or false
```

- [ ] **Step 5: In `LevelMates/Loot.lua`, replace**

```lua
	if not LT.ReservesOpen() then return false end
	return S.Remove("lro", "round") and true or false
```

with:

```lua
	if not LT.ReservesOpen() then return false end
	if ns.SrPlus then ns.SrPlus.Lock() end   -- a round closed before any loot is locked now (SR+'s history)
	return S.Remove("lro", "round") and true or false
```

- [ ] **Step 6: In `LevelMates/LootSession.lua`, replace**

```lua
	if not groupChannel() or not items or #items == 0 then return false end
	local rules = ns.LootRaid.Rules()
```

with:

```lua
	if not groupChannel() or not items or #items == 0 then return false end
	ns.SrPlus.Lock()   -- the first loot of a round of reserves locks it (SR+'s history)
	local rules = ns.LootRaid.Rules()
```

- [ ] **Step 7: In `LevelMates/LootSession.lua`, replace**

```lua
local function onSession(f, from)
	local ids = {}
```

with:

```lua
local function onSession(f, from)
	ns.SrPlus.Lock()   -- an officer in the group locks the round too, should the master's client not write it
	local ids = {}
```

- [ ] **Step 8: Run the tests**

Run: `node tools/run-lua-test.mjs LevelMates tests/srplus_history.test.lua`
Expected: `ok tests/srplus_history.test.lua`.
Then `node tools/check-lua.mjs LevelMates | grep -v '^ok'` (no output) and the loot tests (Conventions): every line `ok …`.

- [ ] **Step 9: Commit**

```bash
git add LevelMates/Loot.lua LevelMates/LootSession.lua LevelMates/SrPlus.lua tests/srplus_history.test.lua
git commit -m "feat(srplus): the history is written once, at the round's lock: the first loot or the close

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

---

### Task 8: The bonus: switch, lose or keep, absences, spending

**Files:**
- Modify: `LevelMates/SrPlus.lua`
- Test: `tests/srplus_bonus.test.lua` (new)

- [ ] **Step 1: Write the failing test**

Create `tests/srplus_bonus.test.lua`:

```lua
-- SR+'s bonus (spec 2026-12-07-levelmates-srplus-design, decision 3): worked out from the history, never stored; only
-- past periods (this week, or the open round, does not count yet) of the rules' kind, younger than an award's life,
-- after the person last got the item (a live award; a cancelled one does not count) and, when rolling spends it,
-- after their last roll with it. keep counts every time; switch stops at a time they reserved another item instead;
-- lose stops at any time they were there without it; with both, more than `grace` times away in a row stop it. Bonus
-- per time × times, up to the cap
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Mario = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SP, LT, LR, EP, S, C, R = ns.SrPlus, ns.Loot, ns.LootRaid, ns.Epgp, ns.Sync, ns.Comm, ns.Roster
R.InvalidateGuildRoster()
assert(LR.SetRules({ mode = "roll" }))
local W = EP.WeekStart()
local function wk(k) return "w" .. (W - k * 604800) end
local function put(name, item, pd) assert(S.Put("lrh", SP.HistoryId(name, item, pd), { n = name, i = item, pd = pd })) end
-- Cris and the sword (9101), newest first: one week ago he reserved it; two weeks ago he was away (Ana raided); three
-- weeks ago he was there and reserved nothing; four weeks ago the sword; five weeks ago the axe (9103) instead; six
-- weeks ago the sword; this week the sword (not yet); 27 weeks ago the sword (older than an award's life)
for _, k in ipairs({ 1, 4, 6, 0, 27 }) do put("Cris", 9101, wk(k)) end
put("Cris", 0, wk(3)); put("Cris", 9103, wk(5)); put("Ana", 9102, wk(2))
-- Luis and the axe: one and six weeks ago, away the four weeks between; Nora only this week
put("Luis", 9103, wk(1)); put("Luis", 9103, wk(6)); put("Nora", 9104, wk(0))
assert(SP.Bonus("Cris", 9101) == 0, "SR+ off: no bonus")
assert(SP.SetRules({ on = true, bonus = 10, cap = 50, per = "week" }) and SP.Rules().miss == "switch" and SP.Rules().grace == 3)
assert(SP.Bonus("Cris", 9101) == 20, "switch: one and four weeks ago; away and there-with-nothing do not stop it, the axe does: " .. SP.Bonus("Cris", 9101))
assert(SP.Bonus("Luis", 9103) == 10, "switch: four times away in a row, more than 3: " .. SP.Bonus("Luis", 9103))
assert(SP.SetRules({ grace = 4 }) and SP.Bonus("Luis", 9103) == 20, "4 absences allowed: both times")
assert(SP.SetRules({ grace = 0 }) and SP.Bonus("Cris", 9101) == 10 and SP.Bonus("Luis", 9103) == 10, "no absence allowed: last week only")
assert(SP.SetRules({ grace = 3, miss = "lose" }) and SP.Bonus("Cris", 9101) == 10, "lose: three weeks ago he was there without it")
assert(SP.SetRules({ miss = "keep" }) and SP.Bonus("Cris", 9101) == 30, "keep: one, four and six weeks ago; this week and 27 weeks ago aside")
assert(SP.Bonus("Nora", 9104) == 0 and SP.Bonus("Cris", 9102) == 0, "this week does not count yet; never reserved: 0")
-- the cap: 3 × 20 = 60
assert(SP.SetRules({ bonus = 20 }) and SP.Bonus("Cris", 9101) == 50, "up to the cap")
assert(SP.SetRules({ cap = 0 }) and SP.Bonus("Cris", 9101) == 60, "cap 0: no cap")
assert(SP.SetRules({ bonus = 10 }))
-- an award three weeks ago: only the weeks after it; cancelled, it does not count
assert(S.Put("la", "atest1", { i = 9101, to = "Cris", s = "aw", pf = "manual", c = 0, at = W - 3 * 604800 + 3600 }))
assert(SP.Bonus("Cris", 9101) == 10, "after the award: last week only: " .. SP.Bonus("Cris", 9101))
assert(SP.Bonus("Luis", 9103) == 20, "someone else's award: nothing changes")
assert(LT.Cancel("atest1", "error") and SP.Bonus("Cris", 9101) == 30, "cancelled: as before")
-- spending: a roll with the bonus two weeks ago (lsu); it counts only while rolling spends it
local use = SP.UseId("Cris", 9101, "s1a2b")
assert(use:match("^u%x+$") and #use == 17 and use == SP.UseId("Cris", "9101", "s1a2b"), "deterministic: " .. use)
assert(S.Put("lsu", use, { n = "Cris", i = 9101, s = "s1a2b", at = W - 2 * 604800 + 3600 }))
assert(SP.Bonus("Cris", 9101) == 30, "not spent: as before")
assert(SP.SetRules({ spend = true }) and SP.Bonus("Cris", 9101) == 10, "spent two weeks ago: last week only")
assert(SP.Spend("Cris", 9101, "s9") and SP.Bonus("Cris", 9101) == 0 and SP.Spend("Cris", 9101, "s9"), "spent now: nothing; once")
assert(SP.SetRules({ spend = false }) and SP.Bonus("Cris", 9101) == 30)
-- a use from a member is refused; an officer's taken
STUB.Receive("LVLM2", C.Encode("lsu", STUB.Rec{ id = SP.UseId("Luis", 9103, "s77"), n = "Luis", i = 9103, s = "s77", at = W }), "GUILD", "Mario-Testrealm")
assert(S.Get("lsu", SP.UseId("Luis", 9103, "s77")) == nil, "Mario is no officer")
-- rounds: only round entries count; the open round does not count yet
put("Cris", 9101, "r" .. (W - 3 * 604800)); put("Cris", 9101, "r" .. (W - 2 * 604800))
assert(SP.SetRules({ per = "round" }) and LT.OpenReserves())
local open = SP.Period()
assert(open == "r" .. S.Get("lro", "round").v)
put("Cris", 9101, open)
assert(SP.Bonus("Cris", 9101) == 20, "keep: two past rounds, the open one aside, no weeks: " .. SP.Bonus("Cris", 9101))
assert(SP.SetRules({ miss = "switch" }) and SP.Bonus("Cris", 9101) == 20, "switch: two in a row")
put("Cris", 9105, "r" .. (W - 604800))
assert(SP.Bonus("Cris", 9101) == 0, "switch: the last round he reserved something else")
assert(SP.SetRules({ miss = "keep" }))
assert(LT.CloseReserves() and SP.Bonus("Cris", 9101) == 30, "closed: that round is past and counts")
print("ok")
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `node tools/run-lua-test.mjs LevelMates tests/srplus_bonus.test.lua`
Expected: FAIL with `LUA ERROR in tests/srplus_bonus.test.lua: tests/srplus_bonus.test.lua:24: attempt to call a nil value (field 'Bonus')`.

The numbers in the test, Cris and the sword, newest first: 1 week ago the sword; 2 away (Ana raided); 3 there with nothing (item 0); 4 the sword; 5 the axe; 6 the sword; this week and 27 weeks ago (past 180 days) do not count. `switch` (3 absences): 1, away, nothing, 4, then the axe stops it: 20. `lose`: week 3, there without it, stops it: 10. `keep`: weeks 1, 4, 6: 30. Luis (weeks 1 and 6, four absences between): 10 with 3 absences allowed, 20 with 4. The award three weeks ago plus an hour leaves weeks 2 and 1; the use (`lsu`) two weeks ago plus an hour leaves week 1.

- [ ] **Step 3: Append to the end of `LevelMates/SrPlus.lua`** (after a blank line)

```lua
------------------------------------------------------------------ rolls with the bonus
-- lsu: someone rolled with their bonus for an item in a session (decision 3, spend): n, i, s (the session's id), at
-- (when). Written by the master's client at Give for each reserver whose roll was verified; its id comes from the
-- name, the item and the session (u + 16 hex), any officer may write the same one again; officers only; it lives as
-- long as an award. Written whatever the rules say, so turning spending on later counts the rolls already made.
function SP.UseId(name, item, session) return "u" .. S.OwnerRecordId(tostring(name) .. ":" .. string.format("%d", tonumber(item) or 0) .. ":" .. tostring(session)) end
S.Define("lsu", { class = "board", life = SP.HISTORY_LIFE, relayMax = 2000,
	fields = { n = C.V.text(48), i = C.V.int(1, 999999), s = C.V.word(16), at = C.V.int(0, 4000000000) }, required = { "n", "i", "s", "at" },
	accept = function(f, owner) return officer(owner) and f.id == SP.UseId(f.n, f.i, f.s) end,
	may = function(rec, who, f)
		return rec.o == who or (officer(who) and f ~= nil and rec.d ~= nil and f.n == rec.d.n and tonumber(f.i) == rec.d.i and f.s == rec.d.s)
	end,
	onChange = changed })
-- Officers: name rolled with the bonus for item in session; once (only when missing).
function SP.Spend(name, item, session)
	if not officer(me()) then return false end
	local id = SP.UseId(name, item, session)
	if S.Get("lsu", id) then return true end
	return S.Put("lsu", id, { n = name, i = tonumber(item), s = session, at = GetServerTime() }) and true or false
end

------------------------------------------------------------------ the bonus
-- When name last got item by a live award (neither cancelled nor corrected), and last rolled with the bonus for it:
-- their moments, or nil.
local function lastAward(name, item)
	local at
	for _, rec in ipairs(S.List("la")) do
		local d = rec.d
		if d.to == name and d.i == item and d.s ~= "x" and d.s ~= "c" and (d.at or 0) > (at or -1) then at = d.at or 0 end
	end
	return at
end
local function lastUse(name, item)
	local at
	for _, rec in ipairs(S.List("lsu")) do if rec.d.n == name and rec.d.i == item and rec.d.at > (at or -1) then at = rec.d.at end end
	return at
end
-- name's bonus for item, worked out from the history (decision 3). The periods that count: of the rules' kind, past (a
-- week that started a week ago or more; every round but the open one), younger than an award's life, begun after name
-- last got item and, when rolling spends it, after name last rolled with it. Of those with any entry (a raid), newest
-- first: keep counts every one with item; switch counts them until one where name reserved another item instead;
-- lose until one where name was there (any entry, item 0 too) without item; with switch and lose, more than grace
-- periods in a row with no entry of name's (away) also end it. Bonus per time × times, up to the cap (0: none). The
-- same on every client with the same records. r: the rules (default: the saved ones).
function SP.Bonus(name, item, r)
	r = r or SP.Rules()
	item = tonumber(item)
	if not (r.on and name and item) then return 0 end
	local kind = r.per == "round" and "r" or "w"
	local now, open = GetServerTime(), kind == "r" and SP.Period() or nil
	local since = math.max(lastAward(name, item) or -1, now - SP.HISTORY_LIFE)
	if r.spend then since = math.max(since, lastUse(name, item) or -1) end
	local periods, raid, mine, other, there = {}, {}, {}, {}, {}
	for _, rec in ipairs(S.List("lrh")) do
		local d = rec.d
		local t = d.pd:sub(1, 1) == kind and tonumber(d.pd:sub(2))
		if t and t > since and d.pd ~= open and (kind == "r" or t + 604800 <= now) then
			if not raid[t] then raid[t] = true; periods[#periods + 1] = t end
			if d.n == name then
				there[t] = true
				if d.i == item then mine[t] = true elseif d.i ~= 0 then other[t] = true end
			end
		end
	end
	local times = 0
	if r.miss == "keep" then
		for _ in pairs(mine) do times = times + 1 end
	else
		table.sort(periods, function(a, b) return a > b end)
		local away = 0
		for _, t in ipairs(periods) do
			if mine[t] then times = times + 1; away = 0
			elseif there[t] then
				if r.miss == "lose" or other[t] then break end
				away = 0
			else
				away = away + 1
				if away > r.grace then break end
			end
		end
	end
	local bonus = r.bonus * times
	if r.cap > 0 then bonus = math.min(r.cap, bonus) end
	return bonus
end
```

- [ ] **Step 4: Run the tests**

Run: `node tools/run-lua-test.mjs LevelMates tests/srplus_bonus.test.lua`
Expected: `ok tests/srplus_bonus.test.lua`.
Then `node tools/check-lua.mjs LevelMates | grep -v '^ok'` (no output) and the loot tests (Conventions): every line `ok …`.

- [ ] **Step 5: Commit**

```bash
git add LevelMates/SrPlus.lua tests/srplus_bonus.test.lua
git commit -m "feat(srplus): the bonus from the history: switch, lose or keep, absences, spending, the cap, reset by a live award

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

---

### Task 9: The live session: "Roll (+N)", the master's order with seen rolls first and ties, Give records the spending

**Files:**
- Modify: `LevelMates/Locales/enUS.lua`
- Modify: `LevelMates/Locales/esES.lua`
- Modify: `LevelMates/LootCard.lua`
- Modify: `LevelMates/LootSession.lua`
- Modify: `LevelMates/LootWindow.lua`
- Modify: `LevelMates/SrPlus.lua`
- Test: `tests/srplus_session.test.lua` (new)

- [ ] **Step 1: Write the failing test**

Create `tests/srplus_session.test.lua`:

```lua
-- SR+ in the live session (spec 2026-12-07-levelmates-srplus-design, decisions 4 and 7): the master's window puts
-- those who reserved the item first, by their /roll 100 plus the bonus the master works out ("63 + 20 = 83"), the
-- rolls it saw before those it did not ("95?"); a tie on the total is marked "roll again" (tie reroll) or goes to the
-- higher bonus (tie bonus); then reservers without such a roll, then the rest as the mode says, passes last; a second
-- roll keeps the first; Give writes who rolled with the bonus (lsu), which spends it when the rules say so; the card
-- shows a reserver "Roll (+20)", rolls once and says the total; an item nobody reserved, and a DKP session, go as always
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4, Sara = 4, Pedro = 4 }; STUB.iAmOfficer = true
for _, n in ipairs({ "Sara", "Pedro" }) do STUB.guildMembers[n] = true end
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SP, LT, LW, LS, LC, LR, EP, S, C, L, R = ns.SrPlus, ns.Loot, ns.LootWindow, ns.LootSession, ns.LootCard, ns.LootRaid, ns.Epgp, ns.Sync, ns.Comm, ns.L, ns.Roster
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
STUB.items[9102] = "|cffa335ee|Hitem:9102::::::::60:::::::|h[Capa]|h|r"; STUB.itemInfo[9102] = { q = 4, il = 66, loc = "INVTYPE_CLOAK" }
local function sentAfter(n, kind, chatType) local out = {}; for i = n + 1, #STUB.sent do local k, f = C.Decode(STUB.sent[i].msg); if k == kind and (not chatType or STUB.sent[i].chatType == chatType) then f._to = STUB.sent[i].target; out[#out + 1] = f end end; return out end
local function shown() local out = {}; for _, r in ipairs(LW.rows) do if r:IsShown() then out[#out + 1] = r end end; return out end
local function names(rows) local t = {}; for _, r in ipairs(rows) do t[#t + 1] = r.candidate.name end; return table.concat(t, ",") end
local function line(name, v, hi) STUB.Fire("CHAT_MSG_SYSTEM", string.format(RANDOM_ROLL_RESULT, name, v, 1, hi)) end
C_PartyInfo = { GetLootMethod = function() return 2 end }; Enum.LootMethod = { Master = 2 }
STUB.inInstance = true; STUB.groupSize = 6
IsInGroup = function() return true end; IsInRaid = function() return false end
for i, n in ipairs({ "Mario", "Ana", "Luis", "Sara", "Pedro" }) do STUB.units["party" .. i] = { name = n } end
GetNumLootItems = function() return 1 end
GetLootSlotLink = function() return STUB.items[9101] end
GetLootSlotInfo = function() return 134400, "x", 1, 0, 4 end
GetMasterLootCandidate = nil; GiveMasterLoot = nil
-- a roll session with SR+; Mario, Luis, Sara, Pedro and I reserved the sword tonight; the history: Mario and I one
-- and two weeks ago (+20), Pedro last week only (+10), Luis and Sara never (+0)
assert(LR.SetRules({ mode = "roll" }) and SP.SetRules({ on = true, bonus = 10, cap = 50, per = "week" }) and LT.OpenReserves())
local W = EP.WeekStart()
local function put(name, k) local pd = "w" .. (W - k * 604800); assert(S.Put("lrh", SP.HistoryId(name, 9101, pd), { n = name, i = 9101, pd = pd })) end
put("Mario", 1); put("Mario", 2); put("Tester", 1); put("Tester", 2); put("Pedro", 1)
for _, n in ipairs({ "Mario", "Luis", "Sara", "Pedro" }) do STUB.Receive("LVLM2", C.Encode("lr", STUB.Rec{ id = "v" .. ns.NameKey(n) .. "9101", i = 9101 }), "GUILD", n .. "-Testrealm") end
assert(LT.Reserve(9101))
assert(SP.Bonus("Mario", 9101) == 20 and SP.Bonus("Pedro", 9101) == 10 and SP.Bonus("Luis", 9101) == 0 and SP.Bonus("Tester", 9101) == 20, "the bonuses")

-- the master's side: Mario 63 and Pedro 73 tie at 83, both seen; Luis says 95 but no line came; Sara rolled 50 (not
-- an SR+ roll); I said nothing; Ana (no reserve) rolled 95
STUB.Fire("LOOT_OPENED")
local sid = LS.session.id
assert(LS.session.mode == "roll", "a roll session, as before: " .. tostring(LS.session.mode))
local function answer(name, r, v, m) STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9101, r = r, v = v or 0, m = m }), "WHISPER", name .. "-Testrealm") end
line("Mario", 63, 100); line("Pedro", 73, 100); line("Sara", 45, 50); line("Ana", 95, 100)
answer("Mario", "roll", 63, 100); answer("Pedro", "roll", 73, 100); answer("Luis", "roll", 95, 100); answer("Sara", "roll", 45, 50); answer("Ana", "roll", 95, 100)
LW.Select(1)
local rows = shown()
assert(names(rows) == "Pedro,Mario,Luis,Sara,Tester,Ana", "reservers by roll + bonus, the seen ones first; then reservers without a 100 roll; then the rest: " .. names(rows))
assert(rows[1].resp.text == string.format(L.SRP_TOTAL, "73", 10, 83) .. " · " .. L.SRP_TIED and rows[2].resp.text == string.format(L.SRP_TOTAL, "63", 20, 83) .. " · " .. L.SRP_TIED, "the numbers, the tie marked: " .. tostring(rows[1].resp.text))
assert(rows[1].candidate.srplus.tied and rows[2].candidate.srplus.tied and not rows[3].candidate.srplus.tied, "Pedro and Mario tied")
assert(LW.voteNote:IsShown() and LW.voteNote.text == string.format(L.SRP_TIE_NOTE, "Pedro, Mario"), "roll again: " .. tostring(LW.voteNote.text))
assert(rows[3].resp.text == string.format(L.SRP_TOTAL, "95?", 0, 95) and rows[3].unseen, "Luis's 95 was not seen: after them")
assert(rows[4].resp.text == string.format(L.LS_ROLL_OF, 45, 50) .. " · " .. string.format(L.SRP_PLUS, 0) and rows[5].resp.text == string.format(L.SRP_PLUS, 20), "no SR+ roll: the bonus beside: " .. tostring(rows[5].resp.text))
assert(rows[6].resp.text == string.format(L.LS_ROLL_OF, 95, 100) and rows[6].candidate.srplus == nil, "Ana as the mode says")
-- a tie to the higher bonus: Mario, no note
assert(SP.SetRules({ tie = "bonus" }))
rows = shown()
assert(names(rows):find("^Mario,Pedro,") and not rows[1].candidate.srplus.tied and not LW.voteNote:IsShown(), "the higher bonus first: " .. names(rows))
-- a second roll keeps the first; a pass goes last
line("Mario", 99, 100); answer("Mario", "roll", 99, 100); answer("Luis", "pass")
rows = shown()
assert(names(rows) == "Mario,Pedro,Sara,Tester,Ana,Luis" and rows[1].resp.text == string.format(L.SRP_TOTAL, "63", 20, 83), "Mario keeps 63; Luis passed: " .. names(rows))
-- Mario gets it: his bonus starts again; Give writes who rolled with theirs (the seen 100 rolls of reservers)
assert(LW.Give(rows[1]) and SP.Bonus("Mario", 9101) == 0 and SP.Bonus("Pedro", 9101) == 10, "given to Mario")
assert(S.Get("lsu", SP.UseId("Mario", 9101, sid)) and S.Get("lsu", SP.UseId("Pedro", 9101, sid)), "Mario and Pedro rolled with their bonus")
assert(not S.Get("lsu", SP.UseId("Sara", 9101, sid)) and not S.Get("lsu", SP.UseId("Luis", 9101, sid)) and not S.Get("lsu", SP.UseId("Tester", 9101, sid)), "Sara (a 50), Luis (passed) and I (silent) did not")
assert(SP.SetRules({ spend = true }) and SP.Bonus("Pedro", 9101) == 0 and SP.Bonus("Tester", 9101) == 20, "spent: Pedro's is gone, mine stays")
assert(SP.SetRules({ spend = false, tie = "reroll" }))
LS.Close(); STUB.Fire("LOOT_CLOSED")
-- in DKP SR+ does not decide
assert(LR.SetRules({ mode = "dkp" }))
STUB.Fire("LOOT_OPENED")
LW.Select(1)
for _, r in ipairs(shown()) do assert(r.candidate.srplus == nil, "DKP: no SR+ for " .. r.candidate.name) end
LS.Close(); STUB.Fire("LOOT_CLOSED")
assert(LR.SetRules({ mode = "roll" }))

-- the card: Ana hands out the sword (which I reserved) and a cloak (nobody did)
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna1", m = "roll", i = "9101,9102", b = 1, t = 0 }), "PARTY", "Ana-Testrealm")
local function row(item) for _, r in ipairs(LC.Rows()) do if r.item == item then return r end end end
local sword, cloak = row(9101), row(9102)
assert(sword.srRoll:IsShown() and sword.srRoll:GetText() == string.format(L.SRP_BTN_ROLL, 20) and not sword.roll100:IsShown() and sword.pass:IsShown(), "Roll (+20) and Pass")
assert(cloak.roll100:IsShown() and cloak.roll50:IsShown() and not cloak.srRoll:IsShown(), "the cloak as always")
local n = #STUB.sent
STUB.rolled = nil
sword.srRoll.scripts.OnClick(sword.srRoll)
assert(STUB.rolled and STUB.rolled[1] == 1 and STUB.rolled[2] == 100 and #sentAfter(n, "lb", "WHISPER") == 0, "/roll 100; the answer waits for the number")
sword = row(9101)
assert(not sword.srRoll:IsShown() and sword.status.text == L.LC_ROLLING, "rolling: no second click")
line("Tester", 77, 100)
local lb = sentAfter(n, "lb", "WHISPER")
assert(#lb == 1 and lb[1].r == "roll" and lb[1].v == 77 and lb[1].m == 100 and lb[1]._to == "Ana", "the roll to Ana")
sword = row(9101)
assert(sword.status.text == string.format(L.LC_SENT, string.format(L.SRP_TOTAL, "77", 20, 97)) and not sword.srRoll:IsShown(), "the card says the total: " .. tostring(sword.status.text))
-- once: a click again does not roll; after a pass, the same roll goes again
STUB.rolled = nil
sword.srRoll.scripts.OnClick(sword.srRoll)
sword.pass.scripts.OnClick(sword.pass)
sword = row(9101)
assert(sword.srRoll:IsShown(), "passed: the button is back")
n = #STUB.sent
sword.srRoll.scripts.OnClick(sword.srRoll)
lb = sentAfter(n, "lb", "WHISPER")
assert(STUB.rolled == nil and #lb == 1 and lb[1].r == "roll" and lb[1].v == 77, "the same 77, no new roll")
STUB.Receive("LVLM2", C.Encode("lc", { s = "sAna1" }), "PARTY", "Ana-Testrealm")
-- the council: a reserver rolls too
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna2", m = "council", i = "9101", b = 1, t = 0 }), "PARTY", "Ana-Testrealm")
sword = row(9101)
assert(sword.srRoll:IsShown() and not sword.main:IsShown() and not sword.bis:IsShown(), "council: Roll (+20) and Pass")
STUB.Receive("LVLM2", C.Encode("lc", { s = "sAna2" }), "PARTY", "Ana-Testrealm")
-- SR+ off: as before
assert(SP.SetRules({ on = false }))
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna3", m = "roll", i = "9101", b = 1, t = 0 }), "PARTY", "Ana-Testrealm")
sword = row(9101)
assert(not sword.srRoll:IsShown() and sword.roll100:IsShown(), "off: the roll buttons")
print("ok")
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `node tools/run-lua-test.mjs LevelMates tests/srplus_session.test.lua`
Expected: FAIL with `LUA ERROR in tests/srplus_session.test.lua: tests/srplus_session.test.lua:48: reservers by roll + bonus, the seen ones first; then reservers without a 100 roll; then the rest: Ana,Pedro,Mario,Sara,Luis,Tester`.

The numbers in the test: Mario +20, Pedro +10 (last week; two weeks ago he was away, within the 3 absences), Luis and Sara +0. Mario 63 + 20 and Pedro 73 + 10 tie at 83, both seen: with `reroll` both marked, listed Pedro (higher roll) then Mario; with `bonus` Mario first. Luis says 95 with no line: "95? + 0 = 95", after them. At Give the seen 100 rolls of reservers (Mario, Pedro) are written to `lsu`; Sara rolled 50, Luis passed, I said nothing.

- [ ] **Step 3: Append to the end of `LevelMates/SrPlus.lua`** (after a blank line)

```lua
------------------------------------------------------------------ the master's order
-- The master's list for an item SR+ decides (decision 4): those who reserved it and rolled /roll 100 first: the rolls
-- the master saw before those it did not, then by roll + bonus, most first; a tie on the total goes, with tie
-- "bonus", to the higher bonus, then the higher roll; with "reroll" it is marked (the tied roll again: no winner is
-- picked, the master still gives with a click) and listed by roll; then the name. Then those who reserved it without
-- such a roll, by name; then everyone else as the session's mode ranks them (LootSession.RankOf); passes last. Sorts
-- list ({ name }) in place and gives a reserver's entry srplus = { roll, bonus, total, ok, tied }: the bonus worked
-- out here, by the master, whatever a card showed. Returns the info and the names tied at the top (or nil).
function SP.Order(list, answerOf, item)
	local LS = ns.LootSession
	local reserved = {}
	for _, n in ipairs(LT.ReservedBy(item)) do reserved[n] = true end
	local byBonus = SP.Rules().tie == "bonus"
	local info = {}
	for _, c in ipairs(list) do
		local a = answerOf(c.name)
		local rank, v = LS.RankOf(a)
		local x = { rank = rank, v = v, group = 3 }
		if a and a.r == "pass" then x.group = 4
		elseif reserved[c.name] then
			x.roll = a and a.r == "roll" and (a.m or 100) == 100 and (a.v or 0) or nil
			x.group, x.bonus = x.roll and 1 or 2, SP.Bonus(c.name, item)
			x.total, x.ok = x.roll and x.roll + x.bonus, a and a.ok ~= false
		end
		info[c.name] = x
		c.srplus = x.bonus and x or nil
	end
	table.sort(list, function(a, b)
		local x, y = info[a.name], info[b.name]
		if x.group ~= y.group then return x.group < y.group end
		if x.group == 1 then
			if x.ok ~= y.ok then return x.ok end
			if x.total ~= y.total then return x.total > y.total end
			if byBonus and x.bonus ~= y.bonus then return x.bonus > y.bonus end
			if x.roll ~= y.roll then return x.roll > y.roll end
		elseif x.group == 3 then
			if x.rank ~= y.rank then return x.rank < y.rank end
			if x.v ~= y.v then return x.v > y.v end
		end
		return a.name < b.name
	end)
	local top, tied = list[1] and info[list[1].name], nil
	if not byBonus and top and top.group == 1 then
		local names = {}
		for _, c in ipairs(list) do
			local x = info[c.name]
			if x.group == 1 and x.ok == top.ok and x.total == top.total then names[#names + 1] = c.name end
		end
		if #names > 1 then
			tied = names
			for _, n in ipairs(names) do info[n].tied = true end
		end
	end
	return info, tied
end
-- What the master's window says of a reserver: "63 + 20 = 83" with a roll ("63?" when the master did not see it, and
-- "tie" when tied at the top), else the answer's words and "+20 SR+".
function SP.Words(x, words)
	if x.roll then
		local text = string.format(L.SRP_TOTAL, tostring(x.roll) .. (x.ok and "" or "?"), x.bonus, x.total)
		return x.tied and (text .. " · " .. L.SRP_TIED) or text
	end
	local plus = string.format(L.SRP_PLUS, x.bonus)
	return (words and words ~= "") and (words .. " · " .. plus) or plus
end
-- At Give (decision 3, spend): each reserver of item whose /roll 100 in session s the master saw has rolled with their
-- bonus (lsu). Returns how many were written.
function SP.SpendRolls(item, s)
	if not (s and SP.Applies(s.mode, item)) then return 0 end
	local n = 0
	for _, name in ipairs(LT.ReservedBy(item)) do
		local a = s.responses[item] and s.responses[item][name]
		if a and a.r == "roll" and (a.m or 100) == 100 and a.ok and SP.Spend(name, item, s.id) then n = n + 1 end
	end
	return n
end
```

- [ ] **Step 4: In `LevelMates/LootSession.lua`, replace**

```lua
-- At a fixed DKP price decided by a roll, someone's first roll on an item is theirs for the session: a later answer
-- (main and off-spec, or a pass and back) keeps it, so nobody rolls again for a better number. holder is the
-- master's session or my offer; verify (the master's) says whether a roll answer's line was seen. Returns the number,
-- range and verified flag the answer carries (the kept roll's, once there is one).
local function firstRoll(holder, item, who, r, v, m, verify)
	local keep = holder.mode == "dkpfix" and (r == "main" or r == "os")
```

with:

```lua
-- At a fixed DKP price decided by a roll, and for a roll on an item SR+ decides (spec 2026-12-07, block 3), someone's
-- first roll on an item is theirs for the session: a later answer (main and off-spec, a roll again, or a pass and
-- back) keeps it, so nobody rolls again for a better number. holder is the master's session or my offer; verify (the
-- master's) says whether a roll answer's line was seen. Returns the number, range and verified flag the answer
-- carries (the kept roll's, once there is one).
local function firstRoll(holder, item, who, r, v, m, verify)
	local keep = (holder.mode == "dkpfix" and (r == "main" or r == "os")) or (r == "roll" and ns.SrPlus.Applies(holder.mode, item))
```

- [ ] **Step 5: In `LevelMates/LootWindow.lua`, replace**

```lua
	LW.head:SetText(epgp and L.LW_HEAD_EPGP or L.LW_HEAD)
```

with:

```lua
	LW.head:SetText(epgp and L.LW_HEAD_EPGP or L.LW_HEAD)
	local srTied   -- SR+: the names tied at the top, to roll again
```

- [ ] **Step 6: In `LevelMates/LootWindow.lua`, replace**

```lua
		ns.DkpRules.Order(list, answerOf, it.id, LS.session.winner, LS.session.osPct)
	elseif it and (LS.session or council) then
```

with:

```lua
		ns.DkpRules.Order(list, answerOf, it.id, LS.session.winner, LS.session.osPct)
	elseif it and (LS.session or council) and ns.SrPlus.Applies(LS.session and LS.session.mode or "council", it.id) then   -- SR+ (spec 2026-12-07, block 3): reservers first, by roll + bonus
		srTied = select(2, ns.SrPlus.Order(list, answerOf, it.id))
	elseif it and (LS.session or council) then
```

- [ ] **Step 7: In `LevelMates/LootWindow.lua`, replace**

```lua
	if LW.voteNote then LW.voteNote:SetText(tied and L.LW_TIE or ""); LW.voteNote:SetShown(tied) end
```

with:

```lua
	local note = tied and L.LW_TIE or srTied and string.format(L.SRP_TIE_NOTE, table.concat(srTied, ", ")) or ""
	if LW.voteNote then LW.voteNote:SetText(note); LW.voteNote:SetShown(note ~= "") end
```

- [ ] **Step 8: In `LevelMates/LootWindow.lua`, replace**

```lua
			local answer = answerOf(c.name)
			r.resp:SetText(LS.WordsOf(answer, LS.session and LS.session.mode))
```

with:

```lua
			local answer = answerOf(c.name)
			local words = LS.WordsOf(answer, LS.session and LS.session.mode)
			r.resp:SetText(c.srplus and ns.SrPlus.Words(c.srplus, words) or words)   -- a reserver: "63 + 20 = 83"
```

- [ ] **Step 9: In `LevelMates/LootWindow.lua`, replace**

```lua
	if not epgp and cost > 0 and LT.Balance(c.name) < cost then ns.Say(L.LOOT_LOW, c.name, LT.Balance(c.name)); return false end   -- GP needs no balance
	if GiveMasterLoot and c.index then
		LR.NextCost(it.slot, cost, response, ledger, share)
		local ok = pcall(GiveMasterLoot, it.slot, c.index)
		if not ok then LR.NextCost(it.slot, nil, nil, nil, nil); ns.Say(L.LW_GIVE_FAILED); return false end
		return true
	end
```

with:

```lua
	if not epgp and cost > 0 and LT.Balance(c.name) < cost then ns.Say(L.LOOT_LOW, c.name, LT.Balance(c.name)); return false end   -- GP needs no balance
	if GiveMasterLoot and c.index then
		LR.NextCost(it.slot, cost, response, ledger, share)
		local ok = pcall(GiveMasterLoot, it.slot, c.index)
		if not ok then LR.NextCost(it.slot, nil, nil, nil, nil); ns.Say(L.LW_GIVE_FAILED); return false end
		ns.SrPlus.SpendRolls(it.id, LS.session)   -- SR+: who rolled with their bonus for it
		return true
	end
```

- [ ] **Step 10: In `LevelMates/LootWindow.lua`, replace**

```lua
	if id then
		if ns.LootSession then ns.LootSession.Awarded(it.id, c.name, cost) end
```

with:

```lua
	if id then
		ns.SrPlus.SpendRolls(it.id, LS.session)   -- SR+: who rolled with their bonus for it
		if ns.LootSession then ns.LootSession.Awarded(it.id, c.name, cost) end
```

- [ ] **Step 11: In `LevelMates/LootCard.lua`, replace**

```lua
		r.roll100:SetScript("OnClick", function() if r.item then LS.StartRoll(r.item, 100) end end)
```

with:

```lua
		r.roll100:SetScript("OnClick", function() if r.item then LS.StartRoll(r.item, 100) end end)
		r.srRoll = btn(string.format(L.SRP_BTN_ROLL, 0), 90); r.srRoll:SetPoint("RIGHT", r.pass, "LEFT", -4, 0)
		r.srRoll:SetScript("OnClick", function() LC.SrRoll(r) end)
```

- [ ] **Step 12: In `LevelMates/LootCard.lua`, replace**

```lua
withdraw = "TIP_LC_WITHDRAW" }) do
```

with:

```lua
withdraw = "TIP_LC_WITHDRAW", srRoll = "TIP_SRP_ROLL" }) do
```

- [ ] **Step 13: In `LevelMates/LootCard.lua`, replace**

```lua
local function wornText(item)
```

with:

```lua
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

local function wornText(item)
```

- [ ] **Step 14: In `LevelMates/LootCard.lua`, replace**

```lua
			r.worn:SetText(wornText(item) .. (#reservers > 0 and (" · " .. string.format(L.LC_RESERVED_BY, table.concat(reservers, ", "))) or ""))
			for _, b in ipairs({ r.bis, r.main, r.minor, r.os, r.tm, r.pass, r.bid, r.roll100, r.roll50, r.roll25, r.withdraw }) do b:Hide() end
```

with:

```lua
			r.worn:SetText(wornText(item) .. (#reservers > 0 and (" · " .. string.format(L.LC_RESERVED_BY, table.concat(reservers, ", "))) or ""))
			-- SR+: an item I reserved, in a roll or council session, is my roll with the bonus I see (the master's counts)
			local srMine = false
			for _, n in ipairs(reservers) do if n == ns.Me() then srMine = ns.SrPlus.Applies(o.mode, item) end end
			local bonus = srMine and ns.SrPlus.Bonus(ns.Me(), item) or 0
			for _, b in ipairs({ r.bis, r.main, r.minor, r.os, r.tm, r.pass, r.bid, r.roll100, r.roll50, r.roll25, r.withdraw, r.srRoll }) do b:Hide() end
```

- [ ] **Step 15: In `LevelMates/LootCard.lua`, replace**

```lua
				r.status:SetText(string.format(L.LC_SENT, words))
			elseif mine then
```

with:

```lua
				r.status:SetText(string.format(L.LC_SENT, words))
			elseif mine and srMine and mine.r == "roll" then
				r.status:SetText(string.format(L.LC_SENT, string.format(L.SRP_TOTAL, tostring(mine.v or 0), bonus, (mine.v or 0) + bonus)))
			elseif mine then
```

- [ ] **Step 16: In `LevelMates/LootCard.lua`, replace**

```lua
				r.pass:Show()
				if o.mode == "dkp" then r.bidBox:Show(); r.bid:Show()
```

with:

```lua
				r.pass:Show()
				if srMine then   -- a reserver rolls, once: Roll (+20) until the roll is on its way
					if not (mine and mine.r == "roll") and not LS.RollPending(item) then r.srRoll:SetText(string.format(L.SRP_BTN_ROLL, bonus)); r.srRoll:Show() end
				elseif o.mode == "dkp" then r.bidBox:Show(); r.bid:Show()
```

- [ ] **Step 17: Append to the end of `LevelMates/Locales/enUS.lua`**

```lua
L.SRP_BTN_ROLL = "Roll (+%d)"; L.SRP_TOTAL = "%s + %d = %d"; L.SRP_PLUS = "+%d SR+"; L.SRP_TIED = "tie"
L.SRP_TIE_NOTE = "SR+ tie on the total: %s roll again (Give still works)."
L.TIP_SRP_ROLL = "You reserved this item: your /roll 100, and the master adds your SR+ bonus. One roll: another click does not roll again."
```

- [ ] **Step 18: Append to the end of `LevelMates/Locales/esES.lua`**

```lua
L.SRP_BTN_ROLL = "Tirar (+%d)"; L.SRP_TOTAL = "%s + %d = %d"; L.SRP_PLUS = "+%d SR+"; L.SRP_TIED = "empate"
L.SRP_TIE_NOTE = "Empate SR+ en el total: que vuelvan a tirar %s (Asignar sigue funcionando)."
L.TIP_SRP_ROLL = "Reservaste este objeto: tu /roll 100, y el maestro le suma tu bonus SR+. Una sola tirada: otro clic no vuelve a tirar."
```

- [ ] **Step 19: Run the tests**

Run: `node tools/run-lua-test.mjs LevelMates tests/srplus_session.test.lua`
Expected: `ok tests/srplus_session.test.lua`.
Then `node tools/check-lua.mjs LevelMates | grep -v '^ok'` (no output) and the loot tests (Conventions): every line `ok …`.

- [ ] **Step 20: Commit**

```bash
git add LevelMates/Locales/enUS.lua LevelMates/Locales/esES.lua LevelMates/LootCard.lua LevelMates/LootSession.lua LevelMates/LootWindow.lua LevelMates/SrPlus.lua tests/srplus_session.test.lua
git commit -m "feat(srplus): Roll (+N) on the card, once; the master's window by roll + bonus, seen rolls first, ties marked; Give records who rolled

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

---

### Task 10: The Reserves view's column and the item's tooltip

**Files:**
- Modify: `LevelMates/Board.lua`
- Modify: `LevelMates/Locales/enUS.lua`
- Modify: `LevelMates/Locales/esES.lua`
- Modify: `LevelMates/SrPlus.lua`
- Test: `tests/srplus_views.test.lua` (new)

- [ ] **Step 1: Write the failing test**

Create `tests/srplus_views.test.lua`:

```lua
-- SR+ where people look (spec 2026-12-07-levelmates-srplus-design, decision 5): the Reserves view has a column with
-- each reserve's bonus; an item's tooltip says "Your SR+ bonus: +10" when I have one for it; neither when SR+ is off
-- or the mode is DKP or EPGP
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Mario = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SP, LT, LR, EP, S, B, C, L, R = ns.SrPlus, ns.Loot, ns.LootRaid, ns.Epgp, ns.Sync, ns.Board, ns.Comm, ns.L, ns.Roster
R.InvalidateGuildRoster()
STUB.items[9001] = "|cffa335ee|Hitem:9001::::::::60:::::::|h[Casco]|h|r"
STUB.items[9002] = "|cffa335ee|Hitem:9002::::::::60:::::::|h[Guantes]|h|r"
STUB.items[9003] = "|cffa335ee|Hitem:9003::::::::60:::::::|h[Botas]|h|r"
assert(LR.SetRules({ mode = "roll" }) and SP.SetRules({ on = true, bonus = 10, cap = 50 }) and LT.OpenReserves())
local W = EP.WeekStart()
local function put(name, item, k) local pd = "w" .. (W - k * 604800); assert(S.Put("lrh", SP.HistoryId(name, item, pd), { n = name, i = item, pd = pd })) end
put("Mario", 9001, 1); put("Mario", 9001, 2); put("Tester", 9002, 1)
for _, x in ipairs({ { "Mario", 9001 }, { "Luis", 9003 } }) do STUB.Receive("LVLM2", C.Encode("lr", STUB.Rec{ id = "v" .. ns.NameKey(x[1]) .. x[2], i = x[2] }), "GUILD", x[1] .. "-Testrealm") end
assert(LT.Reserve(9002))
B.Toggle(); B.ShowTab("loot")
B.lootView = "reserves"; B.Refresh()
local function column()
	local out = {}
	for _, r in ipairs(B.rows) do if r.button:IsShown() then out[r.name.text] = r.level.text end end
	return out
end
local col = column()
assert(col.Mario == "+20" and col.Tester == "+10" and col.Luis == "", "the bonus column: " .. tostring(col.Mario) .. " " .. tostring(col.Tester) .. " " .. tostring(col.Luis))
assert(B.headText[2].text == L.SRP_COL, "its head")
-- the tooltip: mine only
local function tip(item) GameTooltip.lines = {}; STUB.TooltipPost(Enum.TooltipDataType.Item, GameTooltip, { id = item }); return table.concat(GameTooltip.lines, "\n") end
assert(tip(9002):find(string.format(L.SRP_TOOLTIP, 10), 1, true), "my bonus for the gloves: " .. tip(9002))
assert(not tip(9001):find(string.format(L.SRP_TOOLTIP, 20), 1, true) and not tip(9003):find("SR+", 1, true), "Mario's bonus is not mine; none for the boots")
-- DKP: neither
assert(LR.SetRules({ mode = "dkp" })); B.Refresh()
col = column()
assert(col.Mario == "" and col.Tester == "" and B.headText[2].text == "" and not tip(9002):find("SR+", 1, true), "DKP: no SR+")
-- off: neither
assert(LR.SetRules({ mode = "council" }) and SP.SetRules({ on = false })); B.Refresh()
col = column()
assert(col.Mario == "" and B.headText[2].text == "" and not tip(9002):find("SR+", 1, true), "off: no SR+")
print("ok")
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `node tools/run-lua-test.mjs LevelMates tests/srplus_views.test.lua`
Expected: FAIL with `LUA ERROR in tests/srplus_views.test.lua: tests/srplus_views.test.lua:27: the bonus column: …` (the column is empty).

- [ ] **Step 3: Append to the end of `LevelMates/SrPlus.lua`** (after a blank line)

```lua
------------------------------------------------------------------ the item's tooltip
-- Anywhere in the game, while SR+ is active: "Your SR+ bonus: +20" on an item I have a bonus for.
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
		if not ns.db or (tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip) or type(data) ~= "table" or not data.id or not SP.Active() then return end
		local bonus = SP.Bonus(me(), data.id)
		if bonus > 0 then tooltip:AddLine(string.format(L.SRP_TOOLTIP, bonus), 0.4, 1, 0.4) end
	end)
end
```

- [ ] **Step 4: In `LevelMates/Board.lua`, replace**

```lua
			B.headText[1]:SetText(L.COL_WHO); B.headText[2]:SetText(""); B.headText[3]:SetText(L.COL_ITEM); B.headText[4]:SetText(""); B.headText[5]:SetText(L.COL_WHEN)
```

with:

```lua
			B.headText[1]:SetText(L.COL_WHO); B.headText[2]:SetText(ns.SrPlus.Active() and L.SRP_COL or ""); B.headText[3]:SetText(L.COL_ITEM); B.headText[4]:SetText(""); B.headText[5]:SetText(L.COL_WHEN)
```

- [ ] **Step 5: In `LevelMates/Board.lua`, replace**

```lua
			r.name:SetText(v.name); r.name:SetTextColor(ClassColor(R.mates[v.name] and R.mates[v.name].class))
			r.level:SetText("")
```

with:

```lua
			r.name:SetText(v.name); r.name:SetTextColor(ClassColor(R.mates[v.name] and R.mates[v.name].class))
			local bonus = ns.SrPlus.Active() and ns.SrPlus.Bonus(v.name, v.i) or 0   -- SR+ (spec 2026-12-07, block 3): what this reserve adds to the roll
			r.level:SetText(bonus > 0 and ("+" .. bonus) or ""); r.level:SetTextColor(0.4, 1, 0.4)
```

- [ ] **Step 6: Append to the end of `LevelMates/Locales/enUS.lua`**

```lua
L.SRP_COL = "SR+"; L.SRP_TOOLTIP = "Your SR+ bonus: +%d"
```

- [ ] **Step 7: Append to the end of `LevelMates/Locales/esES.lua`**

```lua
L.SRP_COL = "SR+"; L.SRP_TOOLTIP = "Tu bonus SR+: +%d"
```

- [ ] **Step 8: Run the tests**

Run: `node tools/run-lua-test.mjs LevelMates tests/srplus_views.test.lua`
Expected: `ok tests/srplus_views.test.lua`.
Then `node tools/check-lua.mjs LevelMates | grep -v '^ok'` (no output) and the loot tests (Conventions): every line `ok …`.

- [ ] **Step 9: Commit**

```bash
git add LevelMates/Board.lua LevelMates/Locales/enUS.lua LevelMates/Locales/esES.lua LevelMates/SrPlus.lua tests/srplus_views.test.lua
git commit -m "feat(srplus): the bonus in the Reserves view and in the item's tooltip

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

---

### Task 11: Every SR+ string in both languages

**Files:**
- Test: `tests/srplus_locale.test.lua` (new)

- [ ] **Step 1: Write the test**

Create `tests/srplus_locale.test.lua`:

```lua
-- Every SR+ string, and the verified rolls' two, in English and in Spanish, with the same %s/%d, no | and no lone %
-- (spec 2026-12-07-levelmates-srplus-design, Pruebas: "Textos: en los dos idiomas")
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
local KEYS = { "SRP_RULE_ON", "SRP_RULE_ON_NOCAP", "SRP_RULE_week", "SRP_RULE_round", "SRP_RULE_switch", "SRP_RULE_lose", "SRP_RULE_keep",
	"SRP_RULE_GRACE", "SRP_RULE_NOGRACE", "SRP_RULE_SPEND", "SRP_RULE_TIE_reroll", "SRP_RULE_TIE_bonus", "SRP_RULES_HEAD", "SRP_L_ON", "SRP_L_BONUS",
	"SRP_L_CAP", "SRP_L_PER", "SRP_L_MISS", "SRP_L_GRACE", "SRP_L_SPEND", "SRP_L_TIE", "SRP_PER_week", "SRP_PER_round", "SRP_MISS_switch",
	"SRP_MISS_lose", "SRP_MISS_keep", "SRP_TIE_reroll", "SRP_TIE_bonus", "SRP_BTN_ROLL", "SRP_TOTAL", "SRP_PLUS", "SRP_TIED", "SRP_TIE_NOTE",
	"TIP_SRP_ROLL", "SRP_COL", "SRP_TOOLTIP", "LS_ROLL_UNSEEN", "LW_ROLL_UNSEEN_TIP" }
local function marks(s) local out = {}; for m in tostring(s):gmatch("%%[sd]") do out[#out + 1] = m end; return table.concat(out) end
for _, k in ipairs(KEYS) do
	local en, es = rawget(ns.L, k), ns.LocaleES[k]
	assert(type(en) == "string" and en ~= "", "English lacks " .. k)
	assert(type(es) == "string" and es ~= "", "Spanish lacks " .. k)
	assert(marks(en) == marks(es), "the same %s/%d in both: " .. k)
	assert(not en:find("|", 1, true) and not es:find("|", 1, true), "no |: " .. k)
	assert(not en:gsub("%%[sd%%]", ""):find("%", 1, true) and not es:gsub("%%[sd%%]", ""):find("%", 1, true), "no lone %: " .. k)
end
-- every SRP_ key either language has is in the list (a string added later is checked too)
local listed = {}
for _, k in ipairs(KEYS) do listed[k] = true end
for k in pairs(ns.LocaleES) do if k:find("^SRP_") or k:find("^TIP_SRP_") then assert(listed[k], "not in the list: " .. k) end end
for k in pairs(ns.L) do if type(k) == "string" and (k:find("^SRP_") or k:find("^TIP_SRP_")) then assert(listed[k], "not in the list: " .. k) end end
print("ok")
```

- [ ] **Step 2: Run it**

Run: `node tools/run-lua-test.mjs LevelMates tests/srplus_locale.test.lua`
Expected: `ok tests/srplus_locale.test.lua`. A key reported missing: add it to the locale file that lacks it, with the text of the task that introduced it. A key reported "not in the list": an `SRP_` string added without being checked; add it to `KEYS`.

- [ ] **Step 3: Commit**

```bash
git add tests/srplus_locale.test.lua
git commit -m "test(srplus): every SR+ string, and the verified rolls' two, in both languages

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

---

### Task 12: Two officers lock a round at once, a spent roll, a late member

**Files:**
- Test: `tests/srplus_sync.net.mjs` (new)

- [ ] **Step 1: Write the test**

Create `tests/srplus_sync.net.mjs`:

```js
// tests/srplus_sync.net.mjs: SR+ over the guild (spec 2026-12-07-levelmates-srplus-design, Pruebas: "Red"): an
// officer's settings (every option) reach everyone; in two rounds Cris reserves the sword, and what he reserved and
// took back before the lock is never written; both officers close the round at once, so both lock it and write its
// history before hearing each other (Ben's clock two seconds ahead, so his copies are newer), ending with one copy of
// each entry, the same on both; a roll with the bonus (lsu) written by the master after the first round spends it;
// in the third round both officers, Cris and Dan (who logs in later) work out the same bonus, spent and not
import { Net } from '../tools/lua-net.mjs';
const net = new Net(['Ana', 'Ben', 'Cris', 'Dan']);
const fail = (what, got) => { console.error(what, got); process.exit(1); };
for (const n of ['Ana', 'Ben', 'Cris', 'Dan']) net.run(n, 'STUB.guildRoles = { Ana = 1, Ben = 2, Cris = 4, Dan = 4 }; local _, ns = ...; ns.Roster.InvalidateGuildRoster()');
net.run('Ana', 'STUB.iAmOfficer = true'); net.run('Ben', 'STUB.iAmOfficer = true; STUB.serverSkew = 2');
net.leave('Dan'); net.advance(5);
// Ana: a roll, SR+ on, +15 a round, no cap, a switch loses it, 3 absences, rolling spends it, a tie to the higher bonus
net.run('Ana', `local _, ns = ...
assert(ns.LootRaid.SetRules({ mode = "roll" }) and ns.SrPlus.SetRules({ on = true, bonus = 15, cap = 0, per = "round", miss = "switch", grace = 3, spend = true, tie = "bonus" }))`);
net.advance(5);
let got = net.run('Ben', `local _, ns = ...; local r = ns.SrPlus.Rules()
return table.concat({ tostring(r.on), r.bonus, r.cap, r.per, r.miss, r.grace, tostring(r.spend), r.tie, ns.LootRaid.Rules().mode }, "|")`);
if (got !== 'true|15|0|round|switch|3|true|bonus|roll') fail('Ben has the settings:', got);
// two rounds: Cris reserves the axe and takes it back, then the sword; both officers close the round at once (the
// lock); Cris takes the sword back after it
for (let round = 1; round <= 2; round++) {
  net.run('Ana', 'local _, ns = ...; assert(ns.Loot.OpenReserves())');
  net.advance(5);
  net.run('Cris', 'local _, ns = ...; assert(ns.Loot.Reserve(9103) and ns.Loot.Unreserve(9103) and ns.Loot.Reserve(9101), "Cris reserves")');
  net.advance(10);
  got = net.run('Ben', 'local _, ns = ...; return #ns.Sync.List("lrh")');
  if (got !== (round - 1)) fail(`round ${round}: nothing written before the lock:`, got);
  net.run('Ana', 'local _, ns = ...; assert(ns.Loot.CloseReserves())');
  net.run('Ben', 'local _, ns = ...; assert(ns.Loot.CloseReserves())');
  net.advance(5);
  net.run('Cris', 'local _, ns = ...; assert(ns.Loot.Unreserve(9101))');
  net.advance(5);
  // after the first round the master gives the sword away and Cris had rolled with his bonus for it
  if (round === 1) { net.run('Ana', 'local _, ns = ...; assert(ns.SrPlus.Spend("Cris", 9101, "sNet1"))'); net.advance(5); }
}
// the third round: nobody has reserved yet
net.run('Ana', 'local _, ns = ...; assert(ns.Loot.OpenReserves())');
net.advance(5);
const view = `local _, ns = ...
local SP = ns.SrPlus
local list, uses = {}, {}
for _, r in ipairs(ns.Sync.List("lrh")) do
	assert(r.d.n == "Cris" and r.d.i == 9101 and r.d.pd:sub(1, 1) == "r", "only the sword, in a round")
	list[#list + 1] = r.id .. "@" .. r.v
end
for _, r in ipairs(ns.Sync.List("lsu")) do uses[#uses + 1] = r.id .. "@" .. r.v end
table.sort(list)
local r = SP.Rules(); r.spend = false
return SP.Bonus("Cris", 9101) .. "|" .. SP.Bonus("Cris", 9101, r) .. "|" .. #list .. "|" .. table.concat(list, ",") .. "|" .. table.concat(uses, ",")`;
const a = net.run('Ana', view), b = net.run('Ben', view);
if (a !== b || !a.startsWith('15|30|2|')) fail('spent after the first round: 15, else 30; two entries, the same copies on both officers:', a + ' / ' + b);
got = net.run('Cris', view);
if (got !== a) fail('Cris works out the same:', got + ' vs ' + a);
// Dan logs in later and gets the same
net.join('Dan');
net.run('Dan', 'local _, ns = ...; ns.Roster.Announce()');
net.advance(20);
got = net.run('Dan', view);
if (got !== a) fail('Dan catches up:', got + ' vs ' + a);
console.log('ok tests/srplus_sync.net.mjs');
```

Without the `may` of `lrh` the officers keep their own copies (different `v`) and the test fails with two different lists; checked on the scratch copy.

- [ ] **Step 2: Run it**

Run: `node tests/srplus_sync.net.mjs`
Expected: `ok tests/srplus_sync.net.mjs` (about 5 seconds).
If the two officers' lists differ (`… / …` with different `@v`): check the `may` and the `accept` of `lrh` (Task 4 keeps them from Task 1). If Dan's differs: print `ns.Sync.List("lrh")` and `ns.Sync.List("lsu")` on both and compare.

- [ ] **Step 3: Commit**

```bash
git add tests/srplus_sync.net.mjs
git commit -m "test(srplus): two officers lock the round at once, a spent roll and a late member: the same bonus

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

---

### Task 13: Docs and the whole suite

**Files:**
- Modify: `CHANGELOG.md`
- Modify: `README.md`

- [ ] **Step 1: `CHANGELOG.md`**

After the line that starts `- **DKP variants** (Guild > Loot > Rules, mode DKP)`, add:

```markdown
- **SR+** (Guild > Loot > Rules, mode roll or council): each time someone reserves the same item and does not get it, their roll for it gets a bonus. Every rule is an officer's setting with a default: on or off (off), the bonus per time (10, 1-100), its cap (50; 0 for none, up to 500), what counts as a time (a week from EPGP's reset, or a round of reserves), what breaks the count (by default only reserving another item instead; or any raid you are at without reserving it; or nothing), how many times away in a row it allows (3), whether rolling with the bonus spends it (off), and a tie on the total (those tied roll again, or the higher bonus wins). The history is written at the round's lock, the first loot of the night or the round's close, from the reserves standing then (within each person's limit): reserving and taking back before it count for nothing, and a round without loot leaves nothing. A live award of the item starts the count again; the history lives as long as an award (180 days). The reserver's card shows "Roll (+20)" (the game's /roll 100, once an item); the master's window puts the reservers first by roll + bonus ("63 + 20 = 83"). The Reserves view shows each reserve's bonus and the item's tooltip yours. Not with DKP or EPGP. **Verified rolls**: in every roll the master's window ranks (a roll session, SR+, a fixed DKP price decided by a roll), a roll whose game line the master's client did not see with that number and range is marked "63?" (with a tooltip) and ranks after the seen ones. Mixed versions: older versions see the reserves as before and roll without the bonus; the bonus and the verification are the master's, so the master needs this version.
```

- [ ] **Step 2: `README.md`**

After the paragraph that starts `**DKP variants** (Guild > Loot > Rules, choose DKP; officers)`, add (as a paragraph of its own, a blank line before it):

```markdown
**SR+** (Guild > Loot > Rules, with a roll or the council; officers): a soft reserve with a bonus for constancy. Each time you reserve the same item and do not get it, your roll for it gets the bonus per time, up to a cap. A time is a week (from EPGP's reset) or a round of reserves. What breaks the count is the officers' choice: reserving another item instead (the default), any raid you are at without reserving it, or nothing; and more than a number of times away in a row (3 by default) also breaks it. Optionally rolling with the bonus spends it (the count starts again after each roll for the item, won or not), and a tie on the total either makes those tied roll again or goes to the higher bonus. **Reserve before the first loot of the night**: the history is taken from the reserves standing at the round's lock, the first loot session (or the round's close); reserving or taking back before it counts for nothing, and later reserves do not count that night. A live award of the item starts the count again (a cancelled one does not); the history lives 180 days, as awards do. When the item drops your card says "Roll (+20)" (the game's /roll 100, once); the master's window lists those who reserved it first, by roll + bonus ("63 + 20 = 83"), and the master gives it with a click. The Reserves view shows each reserve's bonus and the item's tooltip yours. **Verified rolls** (every roll the master's window ranks): the master's client watches the game's roll lines; a roll it did not see with the same number and range is shown "63?" ("roll not seen by the master") and ranks after the seen ones, so a typed number does not win. Mixed versions: older versions see the reserves as before and roll without the bonus; the bonus and the verification count only in a master's window with this version.
```

- [ ] **Step 3: `README.md`**

After the paragraph that starts `**Variantes de DKP** (Hermandad > Botín > Reglas, elige DKP; oficiales)`, add (as a paragraph of its own, a blank line before it):

```markdown
**SR+** (Hermandad > Botín > Reglas, con tirada o consejo; oficiales): reserva suave con bonus por constancia. Cada vez que reservas el mismo objeto y no te lo dan, tu tirada por él suma el bonus por vez, hasta un tope. Una vez es una semana (desde el reinicio de EPGP) o una ronda de reservas. Lo que rompe la cuenta lo eligen los oficiales: reservar otro objeto en su lugar (por defecto), cualquier banda a la que vas sin reservarlo, o nada; y más de cierto número de ausencias seguidas (3 por defecto) también la rompe. Si se quiere, tirar con el bonus lo gasta (la cuenta vuelve a empezar tras cada tirada por el objeto, la ganes o no), y un empate en el total hace volver a tirar a los empatados o lo gana el bonus más alto. **Reserva antes del primer botín de la noche**: el historial sale de las reservas que hay al cierre de la ronda, con la primera sesión de botín (o al cerrar la ronda); reservar o quitar antes no cuenta, y lo que se reserve después no cuenta esa noche. Una asignación viva del objeto reinicia la cuenta (una cancelada no); el historial dura 180 días, como las asignaciones. Cuando cae el objeto tu tarjeta dice «Tirar (+20)» (el /roll 100 del juego, una vez); la ventana del maestro pone primero a quienes lo reservaron, por tirada más bonus («63 + 20 = 83»), y el maestro lo asigna con un clic. La vista de Reservas enseña el bonus de cada reserva y la tooltip del objeto el tuyo. **Tiradas verificadas** (toda tirada que ordena la ventana del maestro): el cliente del maestro mira las líneas de tirada del juego; una tirada que no vio con el mismo número y rango sale «63?» («tirada no vista por el maestro») y va detrás de las vistas, así que un número escrito a mano no gana. Versiones mezcladas: las anteriores ven las reservas como siempre y tiran sin bonus; el bonus y la verificación solo cuentan en la ventana de un maestro con esta versión.
```

- [ ] **Step 4: Run the whole suite**

Run (12-30 minutes): `npm test > /tmp/srplus-suite.log 2>&1; echo "exit $?"; grep -c '^ok' /tmp/srplus-suite.log; grep -v '^ok' /tmp/srplus-suite.log | head -40`
Expected: `exit 0` and 473 `ok` lines. The grep shows the npm header lines (`> test`, `> node tests/run-all.mjs`), blank lines and the counts some existing network tests print ("after 1100 s: Ben holds 900 of 900…", "min 4: Santo q=0…"). It shows no `LUA ERROR`, no failed assertion and no policy failure. If anything fails, fix it before going on, and run the failing test alone.

- [ ] **Step 5: Commit**

```bash
git add CHANGELOG.md README.md
git commit -m "docs(srplus): changelog and readme: the lock, verified rolls, every option, the mixed-versions caveat

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

- [ ] **Step 6: Report**

Report to the user: the tests that pass (counts from the suite log), that SR+ and verified rolls have **not** been tried in the game client yet, and the in-game checklist from the spec's *Pruebas* section (three weeks reserving the same item: the bonus grows, shows on the card, in the Reserves view and in the tooltip, and starts again once the item is won; a reserve made after the first loot does not count; a roll typed by hand shows "63?"). Do not merge or push without the user's word.

---

## Self-review against the spec

| Spec | Where |
|---|---|
| Decision 1: `lsr`, eight settings with their ranges and defaults, on the Rules page; roll and council only | Tasks 1-3 (done), Task 4 (new settings, summary), Task 5 (page) |
| Decision 2: the history at the lock (first session, a heard session, the close), once a round per officer client, within the limit, item 0 for who was there; nothing before or after; no lock, no history; deterministic ids and `may`; 180 days | Task 4 (life, item 0), Task 7, Task 12 (two officers lock at once) |
| Decision 3: computed, not stored; since the last live award and, with spending, the last roll; current and too-old periods excluded; switch, lose, keep, absences; cap; the same everywhere | Task 8, Task 12 |
| Decision 4: "Tirar (+20)" with the game's /roll 100, once; the master's window by roll + bonus with the numbers, seen rolls first; ties `reroll`/`bonus`; `lsu` at Give; nobody reserved: the usual mode | Task 9 |
| Decision 5: the Reserves column, the tooltip, the summary for every option | Task 10, Task 4 |
| Decision 6: older versions ignore `lsr`/`lrh`/`lsu`; the bonus and verification are the master's; documented | Compatibility rule 1, Task 13 |
| Decision 7: verified rolls for every roll the window ranks: seen lines kept a minute, same number and range, before or after the answer, one line one answer, "63?" with a tooltip, ranked after; no message changes | Task 6 (roll mode, fixed DKP), Task 9 (SR+) |
| Registros: `lsr`, `lrh`, `lsu` fields; the answer as `lb` roll with no new field | Tasks 4, 8, 9 |
| Pruebas | Tasks 4-12 |

Interpretations, each in *Decisions*: item-0 entries mark who was in the group at the lock, which is what lets `lose` (there without it) differ from `switch` (another item instead) and lets `grace` count real absences; only verified SR+ rolls are spent; a reroll tie is marked, never decided, and the tied players' new rolls are not taken by the session (their first stays kept), so the master gives by hand.
