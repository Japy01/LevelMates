# SR+ Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Give LevelMates (Forever Guild) SR+, the soft reserve with a bonus for constancy: each time someone reserves the same item and does not get it, their roll for it gets a bonus. Every rule is an officer's setting with a default (on or off, the bonus per time, its cap, what counts as a time — a week from EPGP's reset or a round of reserves — and what a time without reserving it does — loses the bonus or keeps it). Officers' clients write the reserve history while a round is open; the bonus is worked out from synced records, never stored; the reserver's card says "Roll (+20)"; the master's window lists the reservers first by roll + bonus with the numbers; the Reserves view, the item's tooltip and the rules' summary show it.

**Architecture:** A new file `LevelMates/SrPlus.lua` (namespace `ns.SrPlus`, local `SP`) owns two new board records — `lsr` (the settings, id `rules`) and `lrh` (one entry per person, item and period: `n`, `i`, `pd`; id `"h" .. S.OwnerRecordId(name .. ":" .. item .. ":" .. pd)`, any officer may write the same entry again) — plus the rules, the summary sentences, the period of a reserve, the officers' history writer, the bonus, the master's order and the tooltip line. Nothing is added to `lru`, `lrx`, `lro`, `lr`, `lrl`, `la`, `lk`, `ls` or `lb` (older clients refuse a whole record or message with an unknown field or value), and there is no new `ls.m` value: whether SR+ decides an item is derived on each client from records (`lsr` on, a roll or council session, someone reserved the item); the reserver's answer is the existing `lb` with `r = "roll"`, `v` and `m = 100`. `LootSession.lua` keeps the first roll on an item SR+ decides; `LootCard.lua` shows "Roll (+N)"; `LootWindow.lua` orders by roll + bonus; `LootRaid.lua` adds the summary sentences; `Board.lua` gets the Rules page's SR+ column and the Reserves view's bonus column; `Loot.lua` stops a second "open round" from starting a new round.

**Tech Stack:** Lua 5.1 (WoW Forever client), tests with fengari via `tools/run-lua-test.mjs` and `tools/wow-stub.lua`, network tests with `tools/lua-net.mjs`. Spec: `docs/superpowers/specs/2026-12-07-levelmates-srplus-design.md`. Model plan: `docs/superpowers/plans/2026-12-07-levelmates-dkp-variantes.md`.

Every snippet below was applied, task by task, to a scratch copy of branch `feat/srplus` at `0f32166` (a `git worktree`), one commit per task, and every test in this plan passed there, together with the existing loot, board, EPGP and DKP tests; the full `npm test` gave 469 `ok` lines and exit 0 (459 before: the 9 new tests and `SrPlus.lua`'s syntax line). The "replace" blocks quote the files as they are at `0f32166` plus the earlier tasks, each matching exactly once; applying the blocks in order reproduces the tested commits byte for byte (checked by script).

---

## Conventions for every task

- Run one Lua test: `node tools/run-lua-test.mjs LevelMates tests/<name>.test.lua` (from the repo root `/home/diego/proyectos/LevelMates`). Success prints `ok tests/<name>.test.lua`; a failure prints `LUA ERROR in tests/<name>.test.lua: …` and exits 1.
- Run one network test: `node tests/<name>.net.mjs`. Syntax of every file: `node tools/check-lua.mjs LevelMates | grep -v '^ok'` (no output: all fine).
- The full suite (`npm test`) takes about 12 minutes; run it only in Task 10. Between tasks, run the new test plus the loot tests: `for t in tests/loot_*.test.lua tests/board_loot.test.lua tests/epgp_*.test.lua tests/dkp_*.test.lua tests/srplus_*.test.lua; do node tools/run-lua-test.mjs LevelMates $t || break; done` (every line `ok …`).
- Comments in code are English, in the house style: plain sentences, what and why, no "we". User-facing strings go in `LevelMates/Locales/enUS.lua` **and** `LevelMates/Locales/esES.lua` (same `%s`/`%d` marks; never a `|`; no lone `%`). New strings are appended at the end of each file, under the comment line `-- SR+ (spec 2026-12-07, block 3)` (`bloque 3` in the Spanish file) added in Task 2; every later task appends below the previous one's lines.
- "Append to the end of a file" means: after the file's last line, keeping the blank line the block starts with where it shows one. "Replace" blocks quote the file as it is after the previous tasks; each matches exactly once.
- Officers in tests: `STUB.guildRoles = { Tester = 2, … }` (rank 2 or lower is an officer) plus `STUB.iAmOfficer = true`; `Tester` is "me". A member: `STUB.guildRoles.Tester = 4; STUB.iAmOfficer = false; R.InvalidateGuildRoster()`. Answers in a session are heard only from guildmates: a test with more names adds them to `STUB.guildMembers`.
- Commit after each task with the message given, ending with the line `Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>`. Stay on branch `feat/srplus`.

## Compatibility rules (learned in EPGP and the DKP variants; every task keeps them)

1. No new field or enum value in any existing record or message (`lru`, `lrx`, `lro`, `lr`, `lrl`, `la`, `lk`, `ls`, `lb`…): the settings are the new record `lsr`, the history the new record `lrh`. No new `ls.m` value: a session that SR+ decides is an ordinary `roll` or `council` session; each client derives SR+ from its records (`SP.Applies(mode, item)`), and the reserver's answer is the `lb` roll that already exists (`r = "roll"`, `v`, `m = 100`).
2. Record data fields never use `id`, `v`, `e` or `o` (they travel beside the data): `lsr` uses `on`, `bp`, `cap`, `per`, `miss`; `lrh` uses `n`, `i`, `pd`.
3. `lrh` entries two officers may write with the same id converge only with a `may` letting any officer replace them, and only with a copy of the same entry: its third argument (the incoming fields) must carry the same `n`, `i` and `pd`. Its `accept` also checks that the id is the one its data makes, so a wrong id cannot be planted under someone's entry.
4. Deterministic ids: `SP.HistoryId(name, item, pd)` = `"h" .. S.OwnerRecordId(name .. ":" .. item .. ":" .. pd)`, 17 characters (record ids are `C.V.word(24)`). `pd` is a `C.V.word(16)`: `"w" .. weekStart` or `"r" .. roundOpening` (11 characters).
5. `ns.Say` and `string.format`: the new strings have no lone `%`, both languages carry the same marks and no `|` (Task 8 checks every `SRP_` key).
6. A test that receives a record whose id already exists here relies on `STUB.Rec`'s growing `v` (now + its sequence, below the 300 s future limit); no test here moves the server clock (the network test's skew is on Ben only, two seconds).
7. The stub does not fire `OnTextChanged` on `SetText`; the Rules page reads its boxes at Save, so the test sets them with `SetText` and clicks Save. Menus are picked with `STUB.MenuEntry(label).cb()`.
8. Real rolls go through the existing machinery: `LS.StartRoll(item, 100)` and the game's roll line (`CHAT_MSG_SYSTEM`, the per-item pending queue); the first roll on an item SR+ decides is kept by card and master (`firstRoll`); a second click never rolls again; the bonus that counts is the master's.
9. The officers' history writer does not spam: an entry is written only when missing, only while a round is open and SR+ is active, only by officers (members never), at most one check a couple of seconds after the loot records change, and not while a catch-up of `lrh` is still arriving.

## Decisions taken where the spec leaves room

- **Which modes.** SR+ goes with the **roll** and **council** modes only ("SR+ con DKP o EPGP a la vez" is out of scope): `SP.Active()` (on, and the rules' mode is roll or council) gates the history writer, the Reserves column, the tooltip and the summary; `SP.Applies(mode, item)` (on, the session's mode is roll or council, and someone reserved the item) gates the card and the master's window. In a DKP, fixed-price DKP or EPGP session reserves show as before. The Rules page shows the SR+ column to officers when roll or council is chosen (where the EPGP and DKP columns go in their modes).
- **The period** (`pd`, a word): with `week`, `"w" .. EP.WeekStart(t)` where `t` is the reserve's own revision (the same on every client; a reserve made just before the reset counts in its own week); with `round`, `"r" .. lro.v`, the open round's revision: when it was opened, the same on every client because the record carries it, and new with every round. So that a round keeps its identity all night, `LT.OpenReserves` no longer rewrites an open round (it returns true). Only entries of the kind the rules use now count: switching between week and round starts from that kind's entries (the others stay, and count again if switched back).
- **The current period** does not count: a week that started less than 7 days ago (the same week `EP.WeekStart()` gives, and still one week if the reset day changes), or the open round; with no round open every round is past.
- **"After the last live award":** a period counts only if it began after the award's `at` (`la.at`): the week or round in which the item was won never counts again. A cancelled (`x`) or corrected (`c`) award does not count; the correction's new award is the receiver's.
- **The streak with `lose`:** the periods of the rules' kind with any `lrh` (there was a raid with reserves), past and after the last award, newest first; it counts while the person reserved the item in each, and stops at the first one they did not. A period with no entry at all is not in that list, so it never breaks the streak.
- **Reserves past the per-person limit write no history** (they are shown and not blocked, as before): otherwise anyone could reserve every item every week and build a bonus on all of them, which the spec's "un jugador no puede inflarse el bonus" rules out. A reserve that stops being over the limit (an earlier one taken back) is written at the next check.
- **The SR+ roll is `/roll 100`:** the card's "Roll (+N)" rolls it; a reserver's roll of another range (an older card in a roll session) counts as no SR+ roll, as rolls of a smaller range always rank lower. Reservers see only "Roll (+N)" and Pass; after a pass, "Roll (+N)" sends the kept roll again, never a new one.
- **The master's order:** reservers with a 100 roll by roll + bonus (a tie by the higher roll, then the name), shown "63 + 20 = 83"; reservers without such a roll by name, shown with their answer and "+20 SR+"; everyone else as the mode ranks them (`LS.RankOf`); passes last, reservers who passed among them. A council member's relayed window orders the same way from their own records.
- **Settings:** bonus per time 1–100 (10), cap 0–500 (50; 0 is no cap), `week`/`round` (`week`), `lose`/`keep` (`lose`). `SP.SetRules` writes nothing when nothing changed, so saving the council's or the roll's rules does not create `lsr`. With SR+ off the Rules column shows only its switch; the reset day (EPGP's `lre.wd`, as DKP's column does) only with weeks.
- **The Rules column** starts at y = -56 in the right column: the council's five answer chips reach x = 526 at y = -26, past the column's x = 470.
- **Reused strings:** On/Off (`DKP_ON`, `DKP_OFF`), "Reset day" (`EPGP_L_DAY`) and the weekdays (`EPGP_DAY_n`), the card's "Sent: …" (`LC_SENT`), "rolling…" (`LC_ROLLING`) and "rolls %d (1-%d)" (`LS_ROLL_OF`).
- **`lrh` lives a year** with `relayMax = 5000` (a year of reserves; like `lk`), so whoever joins late works out the same bonus.
- **CHANGELOG** is English only in this repository; README gets both languages.

## File map

| File | Change |
|---|---|
| `LevelMates/SrPlus.lua` | **new**: records `lsr`, `lrh`; rules, `Active`, `Applies`; summary text; period; the officers' history writer; the bonus; the master's order and words; the tooltip line |
| `LevelMates/LevelMates.toc` | `SrPlus.lua` right after `DkpRules.lua` |
| `LevelMates/Loot.lua` | `LT.OpenReserves` leaves an open round as it is |
| `LevelMates/LootRaid.lua` | the summary's SR+ sentences with a roll or the council |
| `LevelMates/LootSession.lua` | `firstRoll` also keeps the first roll on an item SR+ decides |
| `LevelMates/LootCard.lua` | "Roll (+N)" for a reserver, once; the total on the line |
| `LevelMates/LootWindow.lua` | SR+ order and "63 + 20 = 83" |
| `LevelMates/Board.lua` | the Rules page's SR+ column and its Save; the Reserves view's bonus column and its head |
| `LevelMates/Locales/enUS.lua`, `esES.lua` | new strings |
| `tests/srplus_*.test.lua`, `tests/srplus_sync.net.mjs` | **new** tests |
| `README.md`, `CHANGELOG.md` | user docs, the mixed-versions caveat |

---

### Task 1: SrPlus.lua — its records, the settings, where SR+ applies

**Files:**
- Create: `LevelMates/SrPlus.lua`
- Modify: `LevelMates/LevelMates.toc` (after the line `DkpRules.lua`)
- Test: `tests/srplus_rules.test.lua`

- [ ] **Step 1: Write the failing test**

Create `tests/srplus_rules.test.lua`:

```lua
-- SR+ (spec 2026-12-07-levelmates-srplus-design, decision 1 and Registros): the settings live in lsr (never in lru or
-- lro, which older clients would refuse whole), defaults, officers only, clamped, unknown values kept, nothing
-- written when nothing changed; SR+ goes with a roll or the council, never with DKP or EPGP; it decides an item only
-- when someone reserved it; the history's ids
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SP, LR, LT, S, R, C = ns.SrPlus, ns.LootRaid, ns.Loot, ns.Sync, ns.Roster, ns.Comm
R.InvalidateGuildRoster()
local r = SP.Rules()
assert(not r.on and r.bonus == 10 and r.cap == 50 and r.per == "week" and r.miss == "lose", "defaults")
local n = #STUB.sent
assert(SP.SetRules({ on = false, bonus = 10 }) and S.Get("lsr", "rules") == nil and #STUB.sent == n, "nothing changed: nothing written")
assert(SP.SetRules({ on = true, bonus = 20, cap = 0, per = "round", miss = "keep" }), "saved")
r = SP.Rules()
assert(r.on and r.bonus == 20 and r.cap == 0 and r.per == "round" and r.miss == "keep", "read back")
assert(SP.SetRules({ bonus = 500, cap = 900, per = "month", miss = "halve" }), "odd values")
r = SP.Rules()
assert(r.bonus == 100 and r.cap == 500 and r.per == "round" and r.miss == "keep", "numbers clamped, unknown values kept")
assert(SP.SetRules({ bonus = 0, cap = -3 }) and SP.Rules().bonus == 1 and SP.Rules().cap == 0, "the bonus is at least 1, the cap at least 0")
local d = S.Get("lsr", "rules").d
assert(d.on == 1 and d.bp == 1 and d.cap == 0 and d.per == "round" and d.miss == "keep", "the record's fields")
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
-- the history's ids: the same from the same three, within a record id's 24 characters
local id = SP.HistoryId("Mario", 9101, "w1760000000")
assert(id == SP.HistoryId("Mario", "9101", "w1760000000") and id:match("^h%x+$") and #id == 17, "deterministic: " .. id)
assert(id ~= SP.HistoryId("Mario", 9101, "r1760000000") and id ~= SP.HistoryId("Ana", 9101, "w1760000000"), "the period's kind and the name count")
-- a member cannot; a stranger's record is refused, an officer's taken
STUB.guildRoles.Tester = 4; STUB.iAmOfficer = false; R.InvalidateGuildRoster()
assert(not SP.SetRules({ on = true }) and not SP.Rules().on, "a member cannot")
local soon = GetServerTime() + 100
STUB.Receive("LVLM2", C.Encode("lsr", STUB.Rec{ id = "rules", on = 1, bp = 5, cap = 5, per = "week", miss = "lose", v = soon }), "GUILD", "Mario-Testrealm")
assert(not SP.Rules().on and SP.Rules().bonus == 1, "Mario is no officer")
STUB.Receive("LVLM2", C.Encode("lsr", STUB.Rec{ id = "rules", on = 1, bp = 15, cap = 45, per = "week", miss = "lose", v = soon + 1 }), "GUILD", "Ana-Testrealm")
r = SP.Rules()
assert(r.on and r.bonus == 15 and r.cap == 45 and r.per == "week" and r.miss == "lose", "Ana's is taken")
print("ok")
```

- [ ] **Step 2: Run test to verify it fails**

Run: `node tools/run-lua-test.mjs LevelMates tests/srplus_rules.test.lua`
Expected: FAIL with `LUA ERROR in tests/srplus_rules.test.lua: tests/srplus_rules.test.lua:11: attempt to index a nil value (local 'SP')`.

The file is the base the later tasks append to; `SP.Applies` takes `tonumber(item)` because the card and the window pass item numbers and a council relay may pass strings.

- [ ] **Step 3: Create `LevelMates/SrPlus.lua`**

```lua
-- SrPlus.lua: SR+, the soft reserve with a bonus for constancy (spec 2026-12-07, block 3): each time someone reserves
-- the same item and does not get it, their roll for it gets a bonus. Every rule is an officer's setting with a
-- default: on or off, the bonus per time, its cap, what counts as a time (a week from EPGP's reset, or a round of
-- reserves) and what missing a time does (loses the bonus or keeps it). The bonus is worked out from synced records,
-- never stored, so every client with the same records says the same number.
-- Records, board records synced by guild outside instances and held inside:
--   lsr: the settings (id "rules"), officers only.
--   lrh: someone reserved an item in a period: n (the name), i (the item), pd (the period: "w" .. a week's start, or
--        "r" .. the round's opening). Written by officers' clients while a round is open, once (only when missing);
--        its id comes from the three, and any officer may write the same one again, so two officers end with one copy.
-- Nothing is added to lr, lrl, lro, la or the session's messages (older clients would refuse them whole): older
-- clients see the reserves as before and roll without a bonus. Nothing here sends chat or whispers.
local _, ns = ...
local SP = {}
ns.SrPlus = SP
local L, C, R, S, LT = ns.L, ns.Comm, ns.Roster, ns.Sync, ns.Loot
SP.LIFE = 365 * 86400

local function me() return ns.Me() end
local function officer(name) return R.IsOfficer(name) or (name == me() and R.IAmOfficer()) end
local function changed() ns.Fire("LM_LOOT_CHANGED") end

SP.PERIODS, SP.MISSES = { "week", "round" }, { "lose", "keep" }
local function oneOf(list, v) for _, x in ipairs(list) do if x == v then return v end end end
-- (on, bp the bonus per time, cap, per, miss: never e, v, id or o, which travel beside the data)
S.Define("lsr", { class = "board", life = SP.LIFE, writerOwns = true,
	fields = { on = C.V.int(0, 1), bp = C.V.int(1, 100), cap = C.V.int(0, 500), per = C.V.oneOf("week", "round"), miss = C.V.oneOf("lose", "keep") },
	accept = function(f, owner) return R.IsOfficer(owner) end,
	may = function(rec, who) return officer(who) end,
	onChange = changed })
-- A history entry's id: from the name, the item and the period, the same on every client (h + 16 hex).
function SP.HistoryId(name, item, pd) return "h" .. S.OwnerRecordId(tostring(name) .. ":" .. string.format("%d", tonumber(item) or 0) .. ":" .. tostring(pd)) end
S.Define("lrh", { class = "board", life = SP.LIFE, relayMax = 5000,   -- a year of reserves: whoever joins late still works out the same bonus
	fields = { n = C.V.text(48), i = C.V.int(1, 999999), pd = C.V.word(16) }, required = { "n", "i", "pd" },
	accept = function(f, owner) return officer(owner) and f.id == SP.HistoryId(f.n, f.i, f.pd) end,
	-- any officer's newer copy replaces another's: only a copy of the same entry (f, the new data: the same name,
	-- item and period), so two officers writing it end with one copy on every client
	may = function(rec, who, f)
		return rec.o == who or (officer(who) and f ~= nil and rec.d ~= nil and f.n == rec.d.n and tonumber(f.i) == rec.d.i and f.pd == rec.d.pd)
	end,
	onChange = changed })

------------------------------------------------------------------ the rules
-- on, bonus (per time, 1-100), cap (0: none, up to 500), per ("week" or "round"), miss ("lose" or "keep")
function SP.Rules()
	local rec = S.Get("lsr", "rules")
	local d = rec and rec.d or {}
	return { on = d.on == 1, bonus = d.bp or 10, cap = d.cap or 50, per = d.per or "week", miss = d.miss or "lose" }
end
local function clamp(v, lo, hi)
	v = tonumber(v)
	if not v then return nil end
	return math.max(lo, math.min(hi, math.floor(v)))
end
-- Officers only. Any of the five; an unknown value keeps what was there. Nothing changed: nothing written (true).
function SP.SetRules(r)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false end
	r = r or {}
	local old, cur = SP.Rules(), SP.Rules()
	if r.on ~= nil then cur.on = (r.on == true or r.on == 1) end
	cur.bonus = clamp(r.bonus, 1, 100) or cur.bonus
	cur.cap = clamp(r.cap, 0, 500) or cur.cap
	cur.per = oneOf(SP.PERIODS, r.per) or cur.per
	cur.miss = oneOf(SP.MISSES, r.miss) or cur.miss
	if cur.on == old.on and cur.bonus == old.bonus and cur.cap == old.cap and cur.per == old.per and cur.miss == old.miss then return true end
	return S.Put("lsr", "rules", { on = cur.on and 1 or 0, bp = cur.bonus, cap = cur.cap, per = cur.per, miss = cur.miss }) and true or false
end
-- SR+ is with a roll or the council, never with DKP or EPGP (out of the spec's scope): on, in one of those modes.
local function srMode(mode) return mode == "council" or mode == "roll" end
function SP.Active() return SP.Rules().on and srMode(ns.LootRaid.Rules().mode) end
-- Does SR+ decide this item in a session of this mode: on, a roll or council session, and someone reserved it.
function SP.Applies(mode, item)
	return SP.Rules().on and srMode(mode) and #LT.ReservedBy(tonumber(item)) > 0
end
```

- [ ] **Step 4: Add the file to the TOC**

In `LevelMates/LevelMates.toc`, right after the line `DkpRules.lua`, add the line:

```
SrPlus.lua
```

- [ ] **Step 5: Run the tests**

Run: `node tools/run-lua-test.mjs LevelMates tests/srplus_rules.test.lua`
Expected: `ok tests/srplus_rules.test.lua`.
Then `node tools/check-lua.mjs LevelMates | grep -v '^ok'` (no output) and the loot tests (Conventions): every line `ok …`.

- [ ] **Step 6: Commit**

```bash
git add LevelMates/LevelMates.toc LevelMates/SrPlus.lua tests/srplus_rules.test.lua
git commit -m "feat(srplus): the SR+ settings in lsr, the history record lrh, and where SR+ applies: a roll or the council

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

---

### Task 2: The rules' summary says SR+

**Files:**
- Modify: `LevelMates/SrPlus.lua` (append)
- Modify: `LevelMates/LootRaid.lua` (`LR.RulesSummary`)
- Modify: `LevelMates/Locales/enUS.lua`, `LevelMates/Locales/esES.lua` (append)
- Test: `tests/srplus_summary.test.lua`

- [ ] **Step 1: Write the failing test**

Create `tests/srplus_summary.test.lua`:

```lua
-- The rules' summary says SR+ in sentences (spec 2026-12-07-levelmates-srplus-design, decision 5): the bonus per time
-- and its cap (or none), what a time is (a week from EPGP's reset day, or a round), what missing a time does; nothing
-- of it when off, nor in DKP or EPGP (SR+ goes with a roll or the council)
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
	and text:find(L.SRP_RULE_lose, 1, true), "the defaults: +10 up to +50, a week from Wednesday, missing loses it: " .. text)
assert(SP.SetRules({ bonus = 25, cap = 0, per = "round", miss = "keep" }))
text = LR.RulesSummary()
assert(text:find(string.format(L.SRP_RULE_ON_NOCAP, 25), 1, true) and text:find(L.SRP_RULE_round, 1, true) and text:find(L.SRP_RULE_keep, 1, true)
	and not text:find(L.SRP_RULE_lose, 1, true), "+25, no cap, a round, kept: " .. text)
assert(SP.SetRules({ per = "week" }) and EP.SetRules({ weekday = 3 }))
assert(LR.RulesSummary():find(string.format(L.SRP_RULE_week, L.EPGP_DAY_3), 1, true), "EPGP's reset day: Tuesday")
assert(LR.SetRules({ mode = "council" }) and LR.RulesSummary():find(string.format(L.SRP_RULE_ON_NOCAP, 25), 1, true), "the council too")
assert(LR.SetRules({ mode = "dkp" }) and not LR.RulesSummary():find("SR+", 1, true), "DKP: not said")
assert(LR.SetRules({ mode = "epgp" }) and not LR.RulesSummary():find("SR+", 1, true), "EPGP: not said")
assert(LR.SetRules({ mode = "roll" }) and SP.SetRules({ on = false }) and not LR.RulesSummary():find("SR+", 1, true), "off again")
print("ok")
```

- [ ] **Step 2: Run test to verify it fails**

Run: `node tools/run-lua-test.mjs LevelMates tests/srplus_summary.test.lua`
Expected: FAIL with `LUA ERROR in tests/srplus_summary.test.lua: tests/srplus_summary.test.lua:15: the defaults: +10 up to +50, a week from Wednesday, missing loses it: Loot is handed out by rolls. …`.

- [ ] **Step 3: Append to the end of `LevelMates/SrPlus.lua`** (after a blank line)

```lua
------------------------------------------------------------------ words
-- SR+ in sentences, for the rules' summary: the bonus and its cap, what a time is, what missing one does; "" when off.
function SP.RulesText()
	local r = SP.Rules()
	if not r.on then return "" end
	local out = { r.cap > 0 and string.format(L.SRP_RULE_ON, r.bonus, r.cap) or string.format(L.SRP_RULE_ON_NOCAP, r.bonus) }
	out[2] = r.per == "round" and L.SRP_RULE_round or string.format(L.SRP_RULE_week, L["EPGP_DAY_" .. ns.Epgp.Rules().weekday])
	out[3] = L["SRP_RULE_" .. r.miss]
	return table.concat(out, "\n")
end
```

- [ ] **Step 4: In `LevelMates/LootRaid.lua`, replace**

```lua
	out[#out + 1] = string.format(L.LOOT_RULE_RESERVES, r.reserves)
	return table.concat(out, "\n")
```

with:

```lua
	out[#out + 1] = string.format(L.LOOT_RULE_RESERVES, r.reserves)
	if r.mode == "council" or r.mode == "roll" then   -- SR+ (spec 2026-12-07, block 3) goes with these two modes
		local sr = ns.SrPlus.RulesText()
		if sr ~= "" then out[#out + 1] = sr end
	end
	return table.concat(out, "\n")
```

- [ ] **Step 5: Append to the end of `LevelMates/Locales/enUS.lua`** (after a blank line)

```lua
-- SR+ (spec 2026-12-07, block 3)
L.SRP_RULE_ON = "SR+: each time you reserve an item and do not get it, your roll for it gets +%d more (up to +%d)."
L.SRP_RULE_ON_NOCAP = "SR+: each time you reserve an item and do not get it, your roll for it gets +%d more (no cap)."
L.SRP_RULE_week = "A time is a week, from the reset on %s."
L.SRP_RULE_round = "A time is a round of reserves."
L.SRP_RULE_lose = "A time you do not reserve it loses the bonus (a time nobody reserved anything does not count)."
L.SRP_RULE_keep = "A time you do not reserve it keeps the bonus."
```

- [ ] **Step 6: Append to the end of `LevelMates/Locales/esES.lua`** (after a blank line)

```lua
-- SR+ (spec 2026-12-07, bloque 3)
L.SRP_RULE_ON = "SR+: cada vez que reservas un objeto y no te lo dan, tu tirada por él suma +%d más (hasta +%d)."
L.SRP_RULE_ON_NOCAP = "SR+: cada vez que reservas un objeto y no te lo dan, tu tirada por él suma +%d más (sin tope)."
L.SRP_RULE_week = "Una vez es una semana, desde el reinicio de cada %s."
L.SRP_RULE_round = "Una vez es una ronda de reservas."
L.SRP_RULE_lose = "Si una vez no lo reservas, pierdes el bonus (una vez en que nadie reservó nada no cuenta)."
L.SRP_RULE_keep = "Si una vez no lo reservas, conservas el bonus."
```

- [ ] **Step 7: Run the tests**

Run: `node tools/run-lua-test.mjs LevelMates tests/srplus_summary.test.lua`
Expected: `ok tests/srplus_summary.test.lua`.
Then `node tools/check-lua.mjs LevelMates | grep -v '^ok'` (no output) and the loot tests (Conventions): every line `ok …`.

- [ ] **Step 8: Commit**

```bash
git add LevelMates/Locales/enUS.lua LevelMates/Locales/esES.lua LevelMates/LootRaid.lua LevelMates/SrPlus.lua tests/srplus_summary.test.lua
git commit -m "feat(srplus): the rules' summary says SR+ in sentences

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

---

### Task 3: The Rules page's SR+ column

**Files:**
- Modify: `LevelMates/Board.lua` (the rules panel's build, Save, `B.RefreshSrRules`, `B.RefreshLootRules`)
- Modify: `LevelMates/Locales/enUS.lua`, `LevelMates/Locales/esES.lua` (append)
- Test: `tests/srplus_rules_page.test.lua`

- [ ] **Step 1: Write the failing test**

Create `tests/srplus_rules_page.test.lua`:

```lua
-- The Rules page's SR+ column (spec 2026-12-07-levelmates-srplus-design, decision 1): with a roll or the council
-- chosen, officers see it where EPGP's and DKP's go (never with them): on or off; with it on, the bonus per time, the
-- cap, what a time is (with the reset day, EPGP's, when a week) and what missing a time does; Save writes them; members
-- read the summary
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local B, LR, EP, SP, S, L, R = ns.Board, ns.LootRaid, ns.Epgp, ns.SrPlus, ns.Sync, ns.L, ns.Roster
R.InvalidateGuildRoster()
B.Toggle(); B.ShowTab("loot")
B.lootRulesButton.scripts.OnClick(B.lootRulesButton)
local P = B.lootRules
assert(P.sr and P.sr.on and P.sr.bonus and P.sr.cap and P.sr.per and P.sr.day and P.sr.miss, "the SR+ controls")
-- the council (the default mode): the column, off; nothing else of it
assert(P.sr.on:IsShown() and P.sr.on:GetText() == L.DKP_OFF and not P.sr.bonus:IsShown() and not P.sr.per:IsShown() and not P.sr.miss:IsShown(), "off: only the switch")
assert(not P.dk.pricing:IsShown() and not P.ep.decay:IsShown(), "no DKP or EPGP column")
-- saving the council's rules as they are writes no SR+ record
P.save.scripts.OnClick(P.save)
assert(S.Get("lsr", "rules") == nil, "nothing changed: no lsr")
-- on: the rest, with the defaults; the reset day with a week
P.sr.on.scripts.OnClick(P.sr.on)
assert(P.sr.on.checked and P.sr.on:GetText() == L.DKP_ON and P.sr.bonus:GetText() == "10" and P.sr.cap:GetText() == "50", "on: the numbers")
assert(P.sr.per:IsShown() and P.sr.per:GetText() == L.SRP_PER_week and P.sr.day:IsShown() and P.sr.day:GetText() == L.EPGP_DAY_4 and P.sr.miss:GetText() == L.SRP_MISS_lose, "a week from Wednesday, missing loses it")
-- a round: no reset day
P.sr.per.scripts.OnClick(P.sr.per); STUB.MenuEntry(L.SRP_PER_round).cb()
assert(P.sr.per:GetText() == L.SRP_PER_round and not P.sr.day:IsShown(), "a round: no day")
P.sr.miss.scripts.OnClick(P.sr.miss); STUB.MenuEntry(L.SRP_MISS_keep).cb()
P.sr.bonus:SetText("15"); P.sr.cap:SetText("0")
-- a roll: the same column, the draft kept; DKP: DKP's instead
P.mode.scripts.OnClick(P.mode); STUB.MenuEntry(L.LC_MODE_dkp).cb()
assert(P.dk.pricing:IsShown() and not P.sr.on:IsShown() and not P.sr.per:IsShown(), "DKP's column instead")
P.mode.scripts.OnClick(P.mode); STUB.MenuEntry(L.LC_MODE_roll).cb()
assert(P.sr.on:IsShown() and P.sr.per:GetText() == L.SRP_PER_round and P.sr.miss:GetText() == L.SRP_MISS_keep, "a roll: the draft kept")
P.save.scripts.OnClick(P.save)
local r = SP.Rules()
assert(LR.Rules().mode == "roll" and r.on and r.bonus == 15 and r.cap == 0 and r.per == "round" and r.miss == "keep", "saved")
assert(P.summary.text:find(string.format(L.SRP_RULE_ON_NOCAP, 15), 1, true) and P.summary.text:find(L.SRP_RULE_round, 1, true), "the summary: " .. tostring(P.summary.text))
-- back to a week on Tuesday: the day is EPGP's, written there
P.sr.per.scripts.OnClick(P.sr.per); STUB.MenuEntry(L.SRP_PER_week).cb()
P.sr.day.scripts.OnClick(P.sr.day); STUB.MenuEntry(L.EPGP_DAY_3).cb()
P.save.scripts.OnClick(P.save)
assert(SP.Rules().per == "week" and EP.Rules().weekday == 3 and not EP.Rules().on, "the reset day in EPGP's rules, EPGP still off")
assert(P.summary.text:find(string.format(L.SRP_RULE_week, L.EPGP_DAY_3), 1, true), "Tuesday in the summary")
-- off again: kept as they were
P.sr.on.scripts.OnClick(P.sr.on); P.save.scripts.OnClick(P.save)
assert(not SP.Rules().on and SP.Rules().bonus == 15 and not P.sr.bonus:IsShown(), "off, the numbers kept")
-- members: only the summary
P.sr.on.scripts.OnClick(P.sr.on); P.save.scripts.OnClick(P.save)
STUB.iAmOfficer = false; STUB.guildRoles = { Ana = 2 }; R.InvalidateGuildRoster()
B.Refresh()
assert(not P.sr.on:IsShown() and not P.sr.bonus:IsShown() and P.summary:IsShown() and P.summary.text:find(string.format(L.SRP_RULE_ON_NOCAP, 15), 1, true), "members read the rules")
print("ok")
```

- [ ] **Step 2: Run test to verify it fails**

Run: `node tools/run-lua-test.mjs LevelMates tests/srplus_rules_page.test.lua`
Expected: FAIL with `LUA ERROR in tests/srplus_rules_page.test.lua: tests/srplus_rules_page.test.lua:14: the SR+ controls`.

- [ ] **Step 3: In `LevelMates/Board.lua`, replace**

```lua
				if P.draft.weekday ~= before then ns.Epgp.SetRules({ weekday = P.draft.weekday }) end
				dayChanged = before ~= ns.Epgp.Rules().weekday
			end
```

with:

```lua
				if P.draft.weekday ~= before then ns.Epgp.SetRules({ weekday = P.draft.weekday }) end
				dayChanged = before ~= ns.Epgp.Rules().weekday
			elseif P.draft.mode == "council" or P.draft.mode == "roll" then   -- SR+'s settings (spec 2026-12-07, block 3); a week starts on EPGP's reset day
				ns.SrPlus.SetRules({ on = P.draft.srOn, bonus = tonumber(P.sr.bonus:GetText()), cap = tonumber(P.sr.cap:GetText()), per = P.draft.srPer, miss = P.draft.srMiss })
				if P.draft.srOn and P.draft.srPer == "week" and P.draft.weekday ~= ns.Epgp.Rules().weekday then ns.Epgp.SetRules({ weekday = P.draft.weekday }) end
			end
```

- [ ] **Step 4: In `LevelMates/Board.lua`, replace**

```lua
		P.dk.decayState = dkLabel("", -240)
	end
```

with:

```lua
		P.dk.decayState = dkLabel("", -240)
		-- SR+ (spec 2026-12-07, block 3): its column in the same place, shown to officers with a roll or the council; it
		-- starts below the council's answer chips, which reach into it
		P.sr = { labels = {}, controls = {}, detail = {} }
		local function srLabel(text, y, font, detail)
			local fs = rp:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall"); fs:SetPoint("TOPLEFT", EPX, y); fs:SetText(text); fs:SetJustifyH("LEFT")
			table.insert(P.sr.labels, fs); if detail then table.insert(P.sr.detail, fs) end
			return fs
		end
		local function srBox(y, letters)
			local e = CreateFrame("EditBox", nil, rp, "InputBoxTemplate"); e:SetSize(60, 20); e:SetPoint("TOPLEFT", EPB, y); e:SetAutoFocus(false); e:SetMaxLetters(letters)
			if e.SetNumeric then e:SetNumeric(true) end
			e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
			table.insert(P.sr.controls, e); table.insert(P.sr.detail, e); return e
		end
		local function srPick(y, title, prefix, values, field)   -- a picker writing P.draft[field]; its options say L[prefix .. value]
			local b = ns.Skin.Button(rp); b:SetSize(110, 20); b:SetPoint("TOPLEFT", EPB, y)
			b:SetScript("OnClick", function(self)
				local options = {}
				for _, v in ipairs(values) do options[#options + 1] = { value = v, label = L[prefix .. v] } end
				W.PickMenu(self, title, options, P.draft[field], function(v) P.draft[field] = v; B.RefreshLootRules() end)
			end)
			table.insert(P.sr.controls, b); table.insert(P.sr.detail, b); return b
		end
		local SP = ns.SrPlus
		srLabel(L.SRP_RULES_HEAD, -56, "GameFontNormal")
		srLabel(L.SRP_L_ON, -82)
		P.sr.on = W.Chip(rp, ""); P.sr.on:SetPoint("TOPLEFT", EPB, -78); P.sr.on:SetWidth(60)
		P.sr.on:SetScript("OnClick", function() P.draft.srOn = not P.draft.srOn; B.RefreshLootRules() end)
		table.insert(P.sr.controls, P.sr.on)
		srLabel(L.SRP_L_BONUS, -108, nil, true); P.sr.bonus = srBox(-104, 3)
		srLabel(L.SRP_L_CAP, -134, nil, true); P.sr.cap = srBox(-130, 3)
		srLabel(L.SRP_L_PER, -160, nil, true); P.sr.per = srPick(-156, L.SRP_L_PER, "SRP_PER_", SP.PERIODS, "srPer")
		P.sr.dayLabel = srLabel(L.EPGP_L_DAY, -186, nil, true); P.sr.day = srPick(-182, L.EPGP_L_DAY, "EPGP_DAY_", { 1, 2, 3, 4, 5, 6, 7 }, "weekday")
		srLabel(L.SRP_L_MISS, -212, nil, true); P.sr.miss = srPick(-208, L.SRP_L_MISS, "SRP_MISS_", SP.MISSES, "srMiss")
	end
```

- [ ] **Step 5: In `LevelMates/Board.lua`, replace**

```lua
	P.dk.decayNow:SetEnabled(saved and not dec and dr.decay > 0)
end
```

with:

```lua
	P.dk.decayNow:SetEnabled(saved and not dec and dr.decay > 0)
end
-- The Rules page's SR+ column (spec 2026-12-07, block 3): the draft's choices; the rest only with SR+ on, the reset
-- day only when a time is a week.
function B.RefreshSrRules(P, d, er)
	P.sr.on:SetChecked(d.srOn); P.sr.on:SetText(d.srOn and L.DKP_ON or L.DKP_OFF)
	P.sr.per:SetText(L["SRP_PER_" .. d.srPer]); P.sr.miss:SetText(L["SRP_MISS_" .. d.srMiss])
	P.sr.day:SetText(L["EPGP_DAY_" .. (d.weekday or er.weekday)])
	for _, x in ipairs(P.sr.detail) do x:SetShown(d.srOn) end
	local week = d.srOn and d.srPer == "week"
	P.sr.dayLabel:SetShown(week); P.sr.day:SetShown(week)
end
```

- [ ] **Step 6: In `LevelMates/Board.lua`, replace**

```lua
		P.dk.os:SetText(tostring(dr.osPct)); P.dk.decay:SetText(tostring(dr.decay))
	end
```

with:

```lua
		P.dk.os:SetText(tostring(dr.osPct)); P.dk.decay:SetText(tostring(dr.decay))
		local sr = ns.SrPlus.Rules()
		P.draft.srOn, P.draft.srPer, P.draft.srMiss = sr.on, sr.per, sr.miss
		P.sr.bonus:SetText(tostring(sr.bonus)); P.sr.cap:SetText(tostring(sr.cap))
	end
```

- [ ] **Step 7: In `LevelMates/Board.lua`, replace**

```lua
	local showEp, showDk = officer and d.mode == "epgp", officer and d.mode == "dkp"
	for _, fs in ipairs(P.ep.labels) do fs:SetShown(showEp) end
	for _, c in ipairs(P.ep.controls) do c:SetShown(showEp) end
	for _, fs in ipairs(P.dk.labels) do fs:SetShown(showDk) end
	for _, c in ipairs(P.dk.controls) do c:SetShown(showDk) end
	P.summary:SetWidth((showEp or showDk) and 440 or (B.WIDTH - 2 * B.MARGIN - 8))
	if showDk then B.RefreshDkpRules(P, d, r, er) end
```

with:

```lua
	local showEp, showDk = officer and d.mode == "epgp", officer and d.mode == "dkp"
	local showSr = officer and (d.mode == "council" or d.mode == "roll")   -- SR+ goes with these two
	for _, fs in ipairs(P.ep.labels) do fs:SetShown(showEp) end
	for _, c in ipairs(P.ep.controls) do c:SetShown(showEp) end
	for _, fs in ipairs(P.dk.labels) do fs:SetShown(showDk) end
	for _, c in ipairs(P.dk.controls) do c:SetShown(showDk) end
	for _, fs in ipairs(P.sr.labels) do fs:SetShown(showSr) end
	for _, c in ipairs(P.sr.controls) do c:SetShown(showSr) end
	P.summary:SetWidth((showEp or showDk or showSr) and 440 or (B.WIDTH - 2 * B.MARGIN - 8))
	if showDk then B.RefreshDkpRules(P, d, r, er) end
	if showSr then B.RefreshSrRules(P, d, er) end
```

- [ ] **Step 8: Append to the end of `LevelMates/Locales/enUS.lua`**

```lua
L.SRP_RULES_HEAD = "SR+"; L.SRP_L_ON = "Bonus for reserving again"; L.SRP_L_BONUS = "Bonus per time"; L.SRP_L_CAP = "Cap (0: none)"; L.SRP_L_PER = "A time is"; L.SRP_L_MISS = "A time not reserved"
L.SRP_PER_week = "A week"; L.SRP_PER_round = "A round"; L.SRP_MISS_lose = "Loses it"; L.SRP_MISS_keep = "Keeps it"
```

- [ ] **Step 9: Append to the end of `LevelMates/Locales/esES.lua`**

```lua
L.SRP_RULES_HEAD = "SR+"; L.SRP_L_ON = "Bonus por repetir reserva"; L.SRP_L_BONUS = "Bonus por vez"; L.SRP_L_CAP = "Tope (0: sin tope)"; L.SRP_L_PER = "Una vez es"; L.SRP_L_MISS = "Una vez sin reservar"
L.SRP_PER_week = "Una semana"; L.SRP_PER_round = "Una ronda"; L.SRP_MISS_lose = "Lo pierde"; L.SRP_MISS_keep = "Lo conserva"
```

- [ ] **Step 10: Run the tests**

Run: `node tools/run-lua-test.mjs LevelMates tests/srplus_rules_page.test.lua`
Expected: `ok tests/srplus_rules_page.test.lua`.
Then `node tools/check-lua.mjs LevelMates | grep -v '^ok'` (no output) and the loot tests (Conventions): every line `ok …`.

- [ ] **Step 11: Commit**

```bash
git add LevelMates/Board.lua LevelMates/Locales/enUS.lua LevelMates/Locales/esES.lua tests/srplus_rules_page.test.lua
git commit -m "feat(srplus): the Rules page's SR+ column: on, bonus, cap, what a time is, the reset day, missing a time

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

---

### Task 4: The history: officers write it while a round is open

**Files:**
- Modify: `LevelMates/SrPlus.lua` (append)
- Modify: `LevelMates/Loot.lua` (`LT.OpenReserves`)
- Test: `tests/srplus_history.test.lua`

- [ ] **Step 1: Write the failing test**

Create `tests/srplus_history.test.lua`:

```lua
-- SR+'s history (spec 2026-12-07-levelmates-srplus-design, decision 2): while a round is open an officer's client
-- writes one lrh per reserve (their own, an officer's list; never one past the limit) and period, only when missing;
-- a week is EPGP's, a round its opening; members never write it and their copies are refused; another officer's newer
-- copy of the same entry replaces it, anything else under that id is refused; taking a reserve back keeps it
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SP, LT, LR, EP, S, C, R = ns.SrPlus, ns.Loot, ns.LootRaid, ns.Epgp, ns.Sync, ns.Comm, ns.Roster
R.InvalidateGuildRoster()
local function sentKind(kind) local n = 0; for _, m in ipairs(STUB.sent) do if C.Decode(m.msg) == kind then n = n + 1 end end; return n end
local function lr(name, item) STUB.Receive("LVLM2", C.Encode("lr", STUB.Rec{ id = "v" .. ns.NameKey(name) .. item, i = item }), "GUILD", name .. "-Testrealm") end
local week = "w" .. EP.WeekStart()
local function has(name, item, pd) return S.Get("lrh", SP.HistoryId(name, item, pd or week)) ~= nil end
assert(LR.SetRules({ mode = "roll" }) and LT.OpenReserves())
-- SR+ off: nothing written
lr("Mario", 9001); STUB.Advance(3)
assert(#S.List("lrh") == 0, "off: no history")
-- on: Mario's reserve, a moment later
assert(SP.SetRules({ on = true })); STUB.Advance(3)
assert(has("Mario", 9001), "Mario's reserve in this week")
local rec = S.Get("lrh", SP.HistoryId("Mario", 9001, week))
assert(rec.d.n == "Mario" and rec.d.i == 9001 and rec.d.pd == week and rec.o == "Tester", "its fields")
-- an officer's list, my own reserve
assert(LT.SetReserveList("Luis: 9002, 9003") == 1 and LT.Reserve(9004)); STUB.Advance(3)
assert(has("Luis", 9002) and has("Luis", 9003) and has("Tester", 9004), "the list and mine")
-- past the limit (2): Mario's third is not written
lr("Mario", 9002); lr("Mario", 9003); STUB.Advance(3)
assert(has("Mario", 9002) and not has("Mario", 9003), "the third is over the limit")
-- once: nothing more goes out while nothing changes
local n, v = sentKind("lrh"), rec.v
assert(n == 5, "five entries sent: " .. n)
ns.Fire("LM_LOOT_CHANGED"); STUB.Advance(10)
assert(SP.Record() == 0 and sentKind("lrh") == n and S.Get("lrh", SP.HistoryId("Mario", 9001, week)).v == v, "nothing written twice")
-- taking a reserve back keeps its history
assert(LT.Unreserve(9004)); STUB.Advance(3)
assert(has("Tester", 9004), "kept")
-- the round closed: nothing written
assert(LT.CloseReserves() and SP.Record() == 0, "no round: nothing")
-- rounds: the round's opening is the period; opening it again does not start another
assert(SP.SetRules({ per = "round" })); STUB.Advance(5)
assert(LT.OpenReserves())
local round = S.Get("lro", "round")
assert(LT.OpenReserves() and S.Get("lro", "round").v == round.v, "open already: the same round")
STUB.Advance(3)
local pd = "r" .. round.v
assert(SP.Period() == pd and has("Mario", 9001, pd) and has("Luis", 9002, pd), "this round's entries: " .. pd)
-- a member never writes, and a member's entry is refused
STUB.guildRoles.Tester = 4; STUB.iAmOfficer = false; R.InvalidateGuildRoster()
lr("Luis", 9005); STUB.Advance(3)
assert(not has("Luis", 9005, pd) and SP.Record() == 0, "a member writes nothing")
STUB.Receive("LVLM2", C.Encode("lrh", STUB.Rec{ id = SP.HistoryId("Luis", 9005, pd), n = "Luis", i = 9005, pd = pd }), "GUILD", "Mario-Testrealm")
assert(not has("Luis", 9005, pd), "Mario is no officer")
-- another officer's copy: the same entry, newer, replaces mine; other data under that id, or an id that is not its
-- data's, is refused
local id = SP.HistoryId("Luis", 9002, pd)
local f = STUB.Rec{ id = id, n = "Luis", i = 9002, pd = pd }
STUB.Receive("LVLM2", C.Encode("lrh", f), "GUILD", "Ana-Testrealm")
assert(S.Get("lrh", id).v == f.v, "Ana's newer copy replaces mine")
STUB.Receive("LVLM2", C.Encode("lrh", STUB.Rec{ id = id, n = "Mario", i = 9002, pd = pd }), "GUILD", "Ana-Testrealm")
assert(S.Get("lrh", id).v == f.v and S.Get("lrh", id).d.n == "Luis", "not someone else's under that id")
STUB.Receive("LVLM2", C.Encode("lrh", STUB.Rec{ id = "h0123456789abcdef", n = "Luis", i = 9006, pd = pd }), "GUILD", "Ana-Testrealm")
assert(S.Get("lrh", "h0123456789abcdef") == nil, "an id that is not its data's")
STUB.Receive("LVLM2", C.Encode("lrh", STUB.Rec{ id = SP.HistoryId("Luis", 9006, pd), n = "Luis", i = 9006, pd = pd }), "GUILD", "Ana-Testrealm")
assert(has("Luis", 9006, pd), "Ana's own entry is taken")
print("ok")
```

- [ ] **Step 2: Run test to verify it fails**

Run: `node tools/run-lua-test.mjs LevelMates tests/srplus_history.test.lua`
Expected: FAIL with `LUA ERROR in tests/srplus_history.test.lua: tests/srplus_history.test.lua:21: Mario's reserve in this week`.

The writer runs a moment (`SP.WAIT`, 2 s) after `LM_LOOT_CHANGED` (a reserve, a list, a round, the rules; its own `lrh` writes fire it too, and then find nothing missing) and after login. `S.CatchingUp("lrh")` holds it while a catch-up of the history is still arriving, so an officer who logs in during the round does not write entries already on their way.

- [ ] **Step 3: Append to the end of `LevelMates/SrPlus.lua`** (after a blank line)

```lua
------------------------------------------------------------------ the history
-- A period as the rules count it now, for a reserve made at server time t: "w" .. the start of its week (EPGP's reset,
-- EP.WeekStart), or "r" .. the open round's opening (its record's revision: the same on every client, new with every
-- round); nil in rounds when none is open.
function SP.Period(t)
	if SP.Rules().per == "round" then
		local rec = S.Get("lro", "round")
		return rec and rec.d.on == 1 and ("r" .. rec.v) or nil
	end
	return "w" .. ns.Epgp.WeekStart(t)
end
-- An officer's client writes what the open round's reserves add to the history: one lrh for each reserve (their own
-- or an officer's list; never one past the limit) whose entry is missing. Only officers, only while a round is open
-- and SR+ is active, never while a catch-up of lrh is still arriving (its entries may be on their way). Returns how
-- many were written.
function SP.Record()
	if not (SP.Active() and officer(me()) and LT.ReservesOpen()) or S.CatchingUp("lrh") then return 0 end
	local n = 0
	for _, r in ipairs(LT.Reserves()) do
		local pd = not r.over and SP.Period(r.t)
		if pd then
			local id = SP.HistoryId(r.name, r.i, pd)
			if not S.Get("lrh", id) and S.Put("lrh", id, { n = r.name, i = r.i, pd = pd }) then n = n + 1 end
		end
	end
	return n
end
-- A moment after the loot records change (a reserve, a list, a round, the rules), one check at a time; while a
-- catch-up of lrh arrives, again later.
SP.WAIT = 2
local due = false
local function recordSoon(wait)
	if due then return end
	due = true
	C_Timer.After(wait or SP.WAIT, function()
		due = false
		if S.CatchingUp("lrh") then recordSoon(30) else SP.Record() end
	end)
end
ns.On("LM_LOOT_CHANGED", function() recordSoon() end)
ns.On("LM_WORLD", function() recordSoon() end)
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

- [ ] **Step 5: Run the tests**

Run: `node tools/run-lua-test.mjs LevelMates tests/srplus_history.test.lua`
Expected: `ok tests/srplus_history.test.lua`.
Then `node tools/check-lua.mjs LevelMates | grep -v '^ok'` (no output) and the loot tests (Conventions): every line `ok …`.

- [ ] **Step 6: Commit**

```bash
git add LevelMates/Loot.lua LevelMates/SrPlus.lua tests/srplus_history.test.lua
git commit -m "feat(srplus): officers' clients write the reserve history (lrh) once, while a round is open

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

---

### Task 5: The bonus, worked out from the history

**Files:**
- Modify: `LevelMates/SrPlus.lua` (append)
- Test: `tests/srplus_bonus.test.lua`

- [ ] **Step 1: Write the failing test**

Create `tests/srplus_bonus.test.lua`:

```lua
-- SR+'s bonus (spec 2026-12-07-levelmates-srplus-design, decision 3): worked out from the history, never stored; only
-- past periods (this week, or the open round, does not count yet) of the rules' kind, after the person last got the
-- item (a live award; a cancelled or corrected one does not count); keep counts every time, lose only the last
-- streak, where a period without any reserve (no raid) does not break it; bonus per time × times, up to the cap
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local SP, LT, LR, EP, S, R = ns.SrPlus, ns.Loot, ns.LootRaid, ns.Epgp, ns.Sync, ns.Roster
R.InvalidateGuildRoster()
assert(LR.SetRules({ mode = "roll" }))
local W = EP.WeekStart()
local function wk(k) return "w" .. (W - k * 604800) end
local function put(name, item, pd) assert(S.Put("lrh", SP.HistoryId(name, item, pd), { n = name, i = item, pd = pd })) end
-- weeks: Cris reserved 9101 five, four and one weeks ago and this week; nobody reserved anything two and three weeks
-- ago; Luis reserved 9103 four and one weeks ago; Nora 9104 only this week
for _, k in ipairs({ 5, 4, 1, 0 }) do put("Cris", 9101, wk(k)) end
for _, k in ipairs({ 4, 1 }) do put("Luis", 9103, wk(k)) end
put("Nora", 9104, wk(0))
assert(SP.Bonus("Cris", 9101) == 0, "SR+ off: no bonus")
assert(SP.SetRules({ on = true, bonus = 10, cap = 50, per = "week", miss = "lose" }))
assert(SP.Bonus("Cris", 9101) == 30, "lose: one, four and five weeks ago, the weeks without a raid between do not break it: " .. SP.Bonus("Cris", 9101))
assert(SP.Bonus("Luis", 9103) == 20, "lose: Luis missed it five weeks ago, when there was a raid: " .. SP.Bonus("Luis", 9103))
assert(SP.Bonus("Nora", 9104) == 0 and SP.Bonus("Cris", 9103) == 0, "this week does not count yet; never reserved: 0")
-- Ana reserved something else two weeks ago: a raid Cris and Luis missed
put("Ana", 9102, wk(2))
assert(SP.Bonus("Cris", 9101) == 10 and SP.Bonus("Luis", 9103) == 10, "lose: only last week's streak")
assert(SP.SetRules({ miss = "keep" }))
assert(SP.Bonus("Cris", 9101) == 30 and SP.Bonus("Luis", 9103) == 20, "keep: every time, this week aside")
-- the cap: 3 × 20 = 60
assert(SP.SetRules({ bonus = 20 }) and SP.Bonus("Cris", 9101) == 50, "up to the cap")
assert(SP.SetRules({ cap = 0 }) and SP.Bonus("Cris", 9101) == 60, "cap 0: no cap")
assert(SP.SetRules({ cap = 45 }) and SP.Bonus("Cris", 9101) == 45, "cap 45")
assert(SP.SetRules({ bonus = 10, cap = 0 }))
-- an award three weeks ago: only the weeks after it; cancelled, it does not count
assert(S.Put("la", "atest1", { i = 9101, to = "Cris", s = "aw", pf = "manual", c = 0, at = W - 3 * 604800 + 3600 }))
assert(SP.Bonus("Cris", 9101) == 10, "after the award: last week only: " .. SP.Bonus("Cris", 9101))
assert(SP.Bonus("Luis", 9103) == 20, "someone else's award: nothing changes")
assert(LT.Cancel("atest1", "error") and SP.Bonus("Cris", 9101) == 30, "cancelled: as before")
-- corrected to Luis: Cris's award does not count, Luis's (now) leaves him nothing before it
assert(S.Put("la", "atest2", { i = 9103, to = "Cris", s = "aw", pf = "manual", c = 0, at = W - 3 * 604800 + 3600 }))
assert(LT.Correct("atest2", "Luis", "error"), "corrected")
assert(SP.Bonus("Cris", 9101) == 30 and SP.Bonus("Luis", 9103) == 0, "the corrected one does not count; Luis got 9103 now")
-- rounds: only round entries count; the open round does not count yet
put("Cris", 9101, "r" .. (W - 3 * 604800)); put("Cris", 9101, "r" .. (W - 2 * 604800))
assert(SP.SetRules({ per = "round" }) and LT.OpenReserves())
local open = "r" .. S.Get("lro", "round").v
put("Cris", 9101, open)
assert(SP.Period() == open and SP.Bonus("Cris", 9101) == 20, "keep: two past rounds, the open one aside, no weeks: " .. SP.Bonus("Cris", 9101))
assert(SP.SetRules({ miss = "lose" }) and SP.Bonus("Cris", 9101) == 20, "lose: two in a row")
put("Luis", 9103, "r" .. (W - 604800))
assert(SP.Bonus("Cris", 9101) == 0, "lose: the last round, with a raid, Cris missed")
assert(SP.SetRules({ miss = "keep" }))
assert(LT.CloseReserves() and SP.Bonus("Cris", 9101) == 30, "closed: that round is past and counts")
print("ok")
```

- [ ] **Step 2: Run test to verify it fails**

Run: `node tools/run-lua-test.mjs LevelMates tests/srplus_bonus.test.lua`
Expected: FAIL with `LUA ERROR in tests/srplus_bonus.test.lua: tests/srplus_bonus.test.lua:20: attempt to call a nil value (field 'Bonus')`.

The numbers in the test: weeks 5, 4 and 1 ago for Cris (2 and 3 had no reserves at all) give 3 times with `lose`; Luis (4 and 1 ago) misses week 5, when Cris reserved: 2. Ana's reserve two weeks ago makes that week a raid both missed: 1 each with `lose`, every time with `keep`. 3 × 20 = 60 capped at 50 or 45. The award's `at` is three weeks ago plus an hour: only last week is after it. In rounds the week entries do not count; the open round is not counted until it closes.

- [ ] **Step 3: Append to the end of `LevelMates/SrPlus.lua`** (after a blank line)

```lua
------------------------------------------------------------------ the bonus
-- When name last got item by a live award (neither cancelled nor corrected): its moment, or nil.
local function lastAward(name, item)
	local at
	for _, rec in ipairs(S.List("la")) do
		local d = rec.d
		if d.to == name and d.i == item and d.s ~= "x" and d.s ~= "c" and (d.at or 0) > (at or -1) then at = d.at or 0 end
	end
	return at
end
-- name's bonus for item, worked out from the history (decision 3): the periods of the rules' kind that are past (a
-- week that started a week ago or more; every round but the open one) and began after name last got item. keep: every
-- one of them name reserved item in; lose: the last streak, newest first, of the periods with any entry (a raid) in
-- which name reserved item (a period with no entry at all does not break it). Bonus per time × times, up to the cap
-- (0: none). The same on every client with the same records. r: the rules (default: the saved ones).
function SP.Bonus(name, item, r)
	r = r or SP.Rules()
	item = tonumber(item)
	if not (r.on and name and item) then return 0 end
	local kind = r.per == "round" and "r" or "w"
	local now, open = GetServerTime(), kind == "r" and SP.Period() or nil
	local since = lastAward(name, item) or -1
	local raid, mine, periods = {}, {}, {}
	for _, rec in ipairs(S.List("lrh")) do
		local d = rec.d
		local t = d.pd:sub(1, 1) == kind and tonumber(d.pd:sub(2))
		if t and t > since and d.pd ~= open and (kind == "r" or t + 604800 <= now) then
			if not raid[t] then raid[t] = true; periods[#periods + 1] = t end
			if d.n == name and d.i == item then mine[t] = true end
		end
	end
	local times = 0
	if r.miss == "keep" then
		for _ in pairs(mine) do times = times + 1 end
	else
		table.sort(periods, function(a, b) return a > b end)
		for _, t in ipairs(periods) do if mine[t] then times = times + 1 else break end end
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
git commit -m "feat(srplus): the bonus from the history: weeks or rounds, lose or keep, the cap, reset by a live award

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

---

### Task 6: The live session — "Roll (+N)" on the card, the master's order by roll + bonus

**Files:**
- Modify: `LevelMates/SrPlus.lua` (append)
- Modify: `LevelMates/LootSession.lua` (`firstRoll`)
- Modify: `LevelMates/LootWindow.lua` (`LW.Refresh`)
- Modify: `LevelMates/LootCard.lua` (build, `LC.SrRoll`, `LC.Refresh`)
- Modify: `LevelMates/Locales/enUS.lua`, `LevelMates/Locales/esES.lua` (append)
- Test: `tests/srplus_session.test.lua`

- [ ] **Step 1: Write the failing test**

Create `tests/srplus_session.test.lua`:

```lua
-- SR+ in the live session (spec 2026-12-07-levelmates-srplus-design, decision 4): the master's window puts those who
-- reserved the item first, by their /roll 100 plus the bonus the master works out ("63 + 20 = 83"; a tie by the
-- higher roll, then the name), then reservers without such a roll, then the rest as the mode says, passes last; a
-- second roll keeps the first; the card shows a reserver "Roll (+20)", rolls once and says the total; an item nobody
-- reserved, and a DKP session, go as always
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
C_PartyInfo = { GetLootMethod = function() return 2 end }; Enum.LootMethod = { Master = 2 }
STUB.inInstance = true; STUB.groupSize = 6
IsInGroup = function() return true end; IsInRaid = function() return false end
for i, n in ipairs({ "Mario", "Ana", "Luis", "Sara", "Pedro" }) do STUB.units["party" .. i] = { name = n } end
GetNumLootItems = function() return 1 end
GetLootSlotLink = function() return STUB.items[9101] end
GetLootSlotInfo = function() return 134400, "x", 1, 0, 4 end
GetMasterLootCandidate = nil; GiveMasterLoot = nil
-- a roll session with SR+; Mario, Luis, Sara, Pedro and I reserved the sword tonight; the history: Mario and I one
-- and two weeks ago (+20), Pedro last week only (+10: two weeks ago there was a raid), Luis and Sara never (+0)
assert(LR.SetRules({ mode = "roll" }) and SP.SetRules({ on = true, bonus = 10, cap = 50, per = "week", miss = "lose" }) and LT.OpenReserves())
local W = EP.WeekStart()
local function put(name, k) local pd = "w" .. (W - k * 604800); assert(S.Put("lrh", SP.HistoryId(name, 9101, pd), { n = name, i = 9101, pd = pd })) end
put("Mario", 1); put("Mario", 2); put("Tester", 1); put("Tester", 2); put("Pedro", 1)
for _, n in ipairs({ "Mario", "Luis", "Sara", "Pedro" }) do STUB.Receive("LVLM2", C.Encode("lr", STUB.Rec{ id = "v" .. ns.NameKey(n) .. "9101", i = 9101 }), "GUILD", n .. "-Testrealm") end
assert(LT.Reserve(9101))
assert(SP.Bonus("Mario", 9101) == 20 and SP.Bonus("Pedro", 9101) == 10 and SP.Bonus("Luis", 9101) == 0 and SP.Bonus("Tester", 9101) == 20, "the bonuses")

-- the master's side: Mario 63 and Pedro 73 tie at 83 (Pedro's roll is higher), Luis 80, Sara rolled 50 (not an SR+
-- roll), I said nothing, Ana (no reserve) rolled 95
STUB.Fire("LOOT_OPENED")
local sid = LS.session.id
assert(LS.session.mode == "roll", "a roll session, as before: " .. tostring(LS.session.mode))
local function answer(name, r, v, m) STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9101, r = r, v = v or 0, m = m }), "WHISPER", name .. "-Testrealm") end
answer("Mario", "roll", 63, 100); answer("Pedro", "roll", 73, 100); answer("Luis", "roll", 80, 100); answer("Sara", "roll", 45, 50); answer("Ana", "roll", 95, 100)
LW.Select(1)
local rows = shown()
assert(names(rows) == "Pedro,Mario,Luis,Sara,Tester,Ana", "reservers by roll + bonus, a tie by the roll; then reservers without a 100 roll; then the rest: " .. names(rows))
assert(rows[1].resp.text == string.format(L.SRP_TOTAL, 73, 10, 83) and rows[2].resp.text == string.format(L.SRP_TOTAL, 63, 20, 83) and rows[3].resp.text == string.format(L.SRP_TOTAL, 80, 0, 80), "the numbers: " .. tostring(rows[1].resp.text))
assert(rows[4].resp.text == string.format(L.LS_ROLL_OF, 45, 50) .. " · " .. string.format(L.SRP_PLUS, 0) and rows[5].resp.text == string.format(L.SRP_PLUS, 20), "no SR+ roll: the bonus beside: " .. tostring(rows[5].resp.text))
assert(rows[6].resp.text == string.format(L.LS_ROLL_OF, 95, 100) and rows[6].candidate.srplus == nil, "Ana as the mode says")
-- a second roll keeps the first; a pass goes last
answer("Mario", "roll", 99, 100); answer("Luis", "pass")
rows = shown()
assert(names(rows) == "Pedro,Mario,Sara,Tester,Ana,Luis" and rows[2].resp.text == string.format(L.SRP_TOTAL, 63, 20, 83), "Mario keeps 63; Luis passed: " .. names(rows))
-- Pedro gets it: his bonus starts again, Mario's stays
assert(LW.Give(rows[1]) and SP.Bonus("Pedro", 9101) == 0 and SP.Bonus("Mario", 9101) == 20, "given to Pedro")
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
STUB.Fire("CHAT_MSG_SYSTEM", string.format(RANDOM_ROLL_RESULT, "Tester", 77, 1, 100))
local lb = sentAfter(n, "lb", "WHISPER")
assert(#lb == 1 and lb[1].r == "roll" and lb[1].v == 77 and lb[1].m == 100 and lb[1]._to == "Ana", "the roll to Ana")
sword = row(9101)
assert(sword.status.text == string.format(L.LC_SENT, string.format(L.SRP_TOTAL, 77, 20, 97)) and not sword.srRoll:IsShown(), "the card says the total: " .. tostring(sword.status.text))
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

- [ ] **Step 2: Run test to verify it fails**

Run: `node tools/run-lua-test.mjs LevelMates tests/srplus_session.test.lua`
Expected: FAIL with `LUA ERROR in tests/srplus_session.test.lua: tests/srplus_session.test.lua:45: reservers by roll + bonus, a tie by the roll; then reservers without a 100 roll; then the rest: Ana,Luis,Pedro,Mario,Sara,Tester`.

The numbers in the test: Mario +20 (one and two weeks ago), Pedro +10 (last week; two weeks ago there was a raid without him), Luis and Sara +0. Mario 63 + 20 = 83 and Pedro 73 + 10 = 83 tie; Pedro's roll is higher. Sara's 45 is a /roll 50: a reserver without an SR+ roll, after Luis (80) and by name before Tester (silent, +20). Ana, who reserved nothing, rolled 95: after every reserver.

- [ ] **Step 3: Append to the end of `LevelMates/SrPlus.lua`** (after a blank line)

```lua
------------------------------------------------------------------ the master's order
-- The master's list for an item SR+ decides (decision 4): those who reserved it and rolled /roll 100 first, by roll +
-- bonus (most first; a tie by the higher roll, then the name); then those who reserved it without such a roll, by
-- name; then everyone else as the session's mode ranks them (LootSession.RankOf); passes last. Sorts list ({ name })
-- in place and gives a reserver's entry srplus = { roll, bonus, total }: the bonus worked out here, by the master,
-- whatever a card showed.
function SP.Order(list, answerOf, item)
	local LS = ns.LootSession
	local reserved = {}
	for _, n in ipairs(LT.ReservedBy(item)) do reserved[n] = true end
	local info = {}
	for _, c in ipairs(list) do
		local a = answerOf(c.name)
		local rank, v = LS.RankOf(a)
		local x = { rank = rank, v = v, group = 3 }
		if a and a.r == "pass" then x.group = 4
		elseif reserved[c.name] then
			x.roll = a and a.r == "roll" and (a.m or 100) == 100 and (a.v or 0) or nil
			x.group, x.bonus = x.roll and 1 or 2, SP.Bonus(c.name, item)
			x.total = x.roll and x.roll + x.bonus
		end
		info[c.name] = x
		c.srplus = x.bonus and x or nil
	end
	table.sort(list, function(a, b)
		local x, y = info[a.name], info[b.name]
		if x.group ~= y.group then return x.group < y.group end
		if x.group == 1 then
			if x.total ~= y.total then return x.total > y.total end
			if x.roll ~= y.roll then return x.roll > y.roll end
		elseif x.group == 3 then
			if x.rank ~= y.rank then return x.rank < y.rank end
			if x.v ~= y.v then return x.v > y.v end
		end
		return a.name < b.name
	end)
	return info
end
-- What the master's window says of a reserver: "63 + 20 = 83" with a roll, else the answer's words and "+20 SR+".
function SP.Words(x, words)
	if x.roll then return string.format(L.SRP_TOTAL, x.roll, x.bonus, x.total) end
	local plus = string.format(L.SRP_PLUS, x.bonus)
	return (words and words ~= "") and (words .. " · " .. plus) or plus
end
```

- [ ] **Step 4: In `LevelMates/LootSession.lua`, replace**

```lua
-- At a fixed DKP price decided by a roll, someone's first roll on an item is theirs for the session: a later answer
-- (main and off-spec, or a pass and back) keeps it, so nobody rolls again for a better number. holder is the
-- master's session or my offer; returns the number and range the answer carries.
local function firstRoll(holder, item, who, r, v, m)
	if holder.mode ~= "dkpfix" or (r ~= "main" and r ~= "os") then return v, m end
```

with:

```lua
-- At a fixed DKP price decided by a roll, and for a roll on an item SR+ decides (spec 2026-12-07, block 3), someone's
-- first roll on an item is theirs for the session: a later answer (main and off-spec, a roll again, or a pass and
-- back) keeps it, so nobody rolls again for a better number. holder is the master's session or my offer; returns the
-- number and range the answer carries.
local function firstRoll(holder, item, who, r, v, m)
	local keep = (holder.mode == "dkpfix" and (r == "main" or r == "os")) or (r == "roll" and ns.SrPlus.Applies(holder.mode, item))
	if not keep then return v, m end
```

- [ ] **Step 5: In `LevelMates/LootWindow.lua`, replace**

```lua
		ns.DkpRules.Order(list, answerOf, it.id, LS.session.winner, LS.session.osPct)
	elseif it and (LS.session or council) then
```

with:

```lua
		ns.DkpRules.Order(list, answerOf, it.id, LS.session.winner, LS.session.osPct)
	elseif it and (LS.session or council) and ns.SrPlus.Applies(LS.session and LS.session.mode or "council", it.id) then   -- SR+ (spec 2026-12-07, block 3): reservers first, by roll + bonus
		ns.SrPlus.Order(list, answerOf, it.id)
	elseif it and (LS.session or council) then
```

- [ ] **Step 6: In `LevelMates/LootWindow.lua`, replace**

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

- [ ] **Step 7: In `LevelMates/LootCard.lua`, replace**

```lua
		r.roll100:SetScript("OnClick", function() if r.item then LS.StartRoll(r.item, 100) end end)
```

with:

```lua
		r.roll100:SetScript("OnClick", function() if r.item then LS.StartRoll(r.item, 100) end end)
		r.srRoll = btn(string.format(L.SRP_BTN_ROLL, 0), 90); r.srRoll:SetPoint("RIGHT", r.pass, "LEFT", -4, 0)
		r.srRoll:SetScript("OnClick", function() LC.SrRoll(r) end)
```

- [ ] **Step 8: In `LevelMates/LootCard.lua`, replace**

```lua
withdraw = "TIP_LC_WITHDRAW" }) do
```

with:

```lua
withdraw = "TIP_LC_WITHDRAW", srRoll = "TIP_SRP_ROLL" }) do
```

- [ ] **Step 9: In `LevelMates/LootCard.lua`, replace**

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

- [ ] **Step 10: In `LevelMates/LootCard.lua`, replace**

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

- [ ] **Step 11: In `LevelMates/LootCard.lua`, replace**

```lua
				r.status:SetText(string.format(L.LC_SENT, words))
			elseif mine then
```

with:

```lua
				r.status:SetText(string.format(L.LC_SENT, words))
			elseif mine and srMine and mine.r == "roll" then
				r.status:SetText(string.format(L.LC_SENT, string.format(L.SRP_TOTAL, mine.v or 0, bonus, (mine.v or 0) + bonus)))
			elseif mine then
```

- [ ] **Step 12: In `LevelMates/LootCard.lua`, replace**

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

- [ ] **Step 13: Append to the end of `LevelMates/Locales/enUS.lua`**

```lua
L.SRP_BTN_ROLL = "Roll (+%d)"; L.SRP_TOTAL = "%d + %d = %d"; L.SRP_PLUS = "+%d SR+"
L.TIP_SRP_ROLL = "You reserved this item: your /roll 100, and the master adds your SR+ bonus. One roll: another click does not roll again."
```

- [ ] **Step 14: Append to the end of `LevelMates/Locales/esES.lua`**

```lua
L.SRP_BTN_ROLL = "Tirar (+%d)"; L.SRP_TOTAL = "%d + %d = %d"; L.SRP_PLUS = "+%d SR+"
L.TIP_SRP_ROLL = "Reservaste este objeto: tu /roll 100, y el maestro le suma tu bonus SR+. Una sola tirada: otro clic no vuelve a tirar."
```

- [ ] **Step 15: Run the tests**

Run: `node tools/run-lua-test.mjs LevelMates tests/srplus_session.test.lua`
Expected: `ok tests/srplus_session.test.lua`.
Then `node tools/check-lua.mjs LevelMates | grep -v '^ok'` (no output) and the loot tests (Conventions): every line `ok …`.

- [ ] **Step 16: Commit**

```bash
git add LevelMates/Locales/enUS.lua LevelMates/Locales/esES.lua LevelMates/LootCard.lua LevelMates/LootSession.lua LevelMates/LootWindow.lua LevelMates/SrPlus.lua tests/srplus_session.test.lua
git commit -m "feat(srplus): Roll (+N) on the card, once; the master's window by roll + bonus, with the numbers

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

---

### Task 7: The Reserves view's column and the item's tooltip

**Files:**
- Modify: `LevelMates/SrPlus.lua` (append)
- Modify: `LevelMates/Board.lua` (the Reserves view's heads and rows)
- Modify: `LevelMates/Locales/enUS.lua`, `LevelMates/Locales/esES.lua` (append)
- Test: `tests/srplus_views.test.lua`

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

- [ ] **Step 2: Run test to verify it fails**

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

### Task 8: Every SR+ string in both languages

**Files:**
- Test: `tests/srplus_locale.test.lua`

- [ ] **Step 1: Write the test**

Create `tests/srplus_locale.test.lua`:

```lua
-- Every SR+ string in English and in Spanish, with the same %s/%d, no | and no lone % (spec
-- 2026-12-07-levelmates-srplus-design, Pruebas: "Textos: en los dos idiomas")
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
local KEYS = { "SRP_RULE_ON", "SRP_RULE_ON_NOCAP", "SRP_RULE_week", "SRP_RULE_round", "SRP_RULE_lose", "SRP_RULE_keep", "SRP_RULES_HEAD", "SRP_L_ON",
	"SRP_L_BONUS", "SRP_L_CAP", "SRP_L_PER", "SRP_L_MISS", "SRP_PER_week", "SRP_PER_round", "SRP_MISS_lose", "SRP_MISS_keep", "SRP_BTN_ROLL",
	"SRP_TOTAL", "SRP_PLUS", "TIP_SRP_ROLL", "SRP_COL", "SRP_TOOLTIP" }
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
for _, t in ipairs({ ns.LocaleES }) do for k in pairs(t) do if k:find("^SRP_") or k:find("^TIP_SRP_") then assert(listed[k], "not in the list: " .. k) end end end
for k in pairs(ns.L) do if type(k) == "string" and (k:find("^SRP_") or k:find("^TIP_SRP_")) then assert(listed[k], "not in the list: " .. k) end end
print("ok")
```

- [ ] **Step 2: Run it**

Run: `node tools/run-lua-test.mjs LevelMates tests/srplus_locale.test.lua`
Expected: `ok tests/srplus_locale.test.lua`. If a key is reported missing, add it to the locale file that lacks it, with the text given in the task that introduced it, and run again; a key reported "not in the list" is an `SRP_` string added without being checked: add it to `KEYS`.

- [ ] **Step 3: Commit**

```bash
git add tests/srplus_locale.test.lua
git commit -m "test(srplus): every SR+ string in both languages

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

---

### Task 9: Two officers and a late member over the wire

**Files:**
- Test: `tests/srplus_sync.net.mjs`

- [ ] **Step 1: Write the test**

Create `tests/srplus_sync.net.mjs`:

```js
// tests/srplus_sync.net.mjs: SR+ over the guild (spec 2026-12-07-levelmates-srplus-design, Pruebas: "Red"): an
// officer's settings reach everyone; Cris reserves the same sword in two rounds and both officers write its history
// before hearing each other (Ben's clock two seconds ahead, so his copies are newer), ending with one copy of each
// entry, the same on both; in the third round both officers, Cris and Dan (who logs in later) work out the same bonus
import { Net } from '../tools/lua-net.mjs';
const net = new Net(['Ana', 'Ben', 'Cris', 'Dan']);
const fail = (what, got) => { console.error(what, got); process.exit(1); };
for (const n of ['Ana', 'Ben', 'Cris', 'Dan']) net.run(n, 'STUB.guildRoles = { Ana = 1, Ben = 2, Cris = 4, Dan = 4 }; local _, ns = ...; ns.Roster.InvalidateGuildRoster()');
net.run('Ana', 'STUB.iAmOfficer = true'); net.run('Ben', 'STUB.iAmOfficer = true; STUB.serverSkew = 2');
net.leave('Dan'); net.advance(5);
// Ana: a roll, SR+ on, +15 a round, no cap, missing a round loses it
net.run('Ana', `local _, ns = ...
assert(ns.LootRaid.SetRules({ mode = "roll" }) and ns.SrPlus.SetRules({ on = true, bonus = 15, cap = 0, per = "round", miss = "lose" }))`);
net.advance(5);
let got = net.run('Ben', 'local _, ns = ...; local r = ns.SrPlus.Rules(); return tostring(r.on) .. "|" .. r.bonus .. "|" .. r.cap .. "|" .. r.per .. "|" .. r.miss .. "|" .. ns.LootRaid.Rules().mode');
if (got !== 'true|15|0|round|lose|roll') fail('Ben has the settings:', got);
// two rounds: Cris reserves the sword, both officers write it down, Cris takes it back (it stays written), the round closes
for (let round = 1; round <= 2; round++) {
  net.run('Ana', 'local _, ns = ...; assert(ns.Loot.OpenReserves())');
  net.advance(5);
  net.run('Cris', 'local _, ns = ...; assert(ns.Loot.Reserve(9101), "Cris reserves")');
  net.advance(10);
  net.run('Cris', 'local _, ns = ...; assert(ns.Loot.Unreserve(9101))');
  net.advance(5);
  net.run('Ana', 'local _, ns = ...; assert(ns.Loot.CloseReserves())');
  net.advance(5);
}
// the third round: nobody has reserved yet
net.run('Ana', 'local _, ns = ...; assert(ns.Loot.OpenReserves())');
net.advance(5);
const view = `local _, ns = ...
local list = {}
for _, r in ipairs(ns.Sync.List("lrh")) do
	assert(r.d.n == "Cris" and r.d.i == 9101 and r.d.pd:sub(1, 1) == "r", "an entry of Cris's sword in a round")
	list[#list + 1] = r.id .. "@" .. r.v
end
table.sort(list)
return ns.SrPlus.Bonus("Cris", 9101) .. "|" .. #list .. "|" .. table.concat(list, ",")`;
const a = net.run('Ana', view), b = net.run('Ben', view);
if (a !== b || !a.startsWith('30|2|')) fail('two rounds, two entries, the same copies on both officers:', a + ' / ' + b);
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

Without the `may` of `lrh` (Task 1) the officers keep their own copies (different `v`) and the test fails with two different lists; checked on the scratch copy.

- [ ] **Step 2: Run it**

Run: `node tests/srplus_sync.net.mjs`
Expected: `ok tests/srplus_sync.net.mjs` (about 5 seconds).
If the two officers' lists differ (`… / …` with different `@v`): check the `may` and the `accept` of `lrh` (Task 1). If Dan's differs: print `ns.Sync.List("lrh")` on both and compare (the catch-up relays at most `relayMax`).

- [ ] **Step 3: Commit**

```bash
git add tests/srplus_sync.net.mjs
git commit -m "test(srplus): two officers and a late member work out the same bonus

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

---

### Task 10: Docs and the whole suite

**Files:**
- Modify: `CHANGELOG.md` (`## Unreleased`, after the DKP variants entry)
- Modify: `README.md` (English part after the paragraph that starts `**DKP variants** (Guild > Loot > Rules, choose DKP; officers)`, Spanish part after the one that starts `**Variantes de DKP** (Hermandad > Botín > Reglas, elige DKP; oficiales)`)

- [ ] **Step 1: `CHANGELOG.md`**

After the line that starts `- **DKP variants** (Guild > Loot > Rules, mode DKP)`, add:

```markdown
- **SR+** (Guild > Loot > Rules, mode roll or council): each time someone reserves the same item and does not get it, their roll for it gets a bonus. Every rule is an officer's setting with a default: on or off (off), the bonus per time (10, 1-100), its cap (50; 0 for none, up to 500), what counts as a time (a week from EPGP's reset day, or a round of reserves) and what a time without reserving it does (loses the bonus or keeps it; a time nobody reserved anything, with no raid, never breaks it). Officers' clients write the history down as they see the reserves while a round is open, once each; the bonus is worked out from it and starts again with a live award of the item. The reserver's card shows "Roll (+20)" (the game's /roll 100, once an item); the master's window puts the reservers first by roll + bonus ("63 + 20 = 83"; a tie goes to the higher roll), then everyone else as the mode says. The Reserves view shows each reserve's bonus and the item's tooltip yours. Not with DKP or EPGP. Mixed versions: older versions see the reserves as before and roll without the bonus; the bonus is the master's, so the master needs this version.
```

- [ ] **Step 2: `README.md`**

After the paragraph that starts `**DKP variants** (Guild > Loot > Rules, choose DKP; officers)`, add (as a paragraph of its own, a blank line before it):

```markdown
**SR+** (Guild > Loot > Rules, with a roll or the council; officers): a soft reserve with a bonus for constancy. Each time you reserve the same item and do not get it, your roll for it gets the bonus per time, up to a cap; a time is a week (from EPGP's reset day) or a round of reserves, and a time you do not reserve it loses the bonus or keeps it, as the officers choose (a time with no reserves at all, no raid, never counts against you). The defaults: off, +10 a time, up to +50, a week, missing loses it. Officers' clients keep the history (a year) as they see the reserves while a round is open; a live award of the item starts the count again (a cancelled one does not). When the item drops your card says "Roll (+20)" (the game's /roll 100, once); the master's window lists those who reserved it first, by roll + bonus ("63 + 20 = 83"), and the master gives it with a click. The Reserves view shows each reserve's bonus and the item's tooltip yours. Change the reset day between raids, not during one. Mixed versions: older versions see the reserves as before and roll without the bonus; the bonus counts only in a master's window with this version.
```

- [ ] **Step 3: `README.md`**

After the paragraph that starts `**Variantes de DKP** (Hermandad > Botín > Reglas, elige DKP; oficiales)`, add (as a paragraph of its own, a blank line before it):

```markdown
**SR+** (Hermandad > Botín > Reglas, con tirada o consejo; oficiales): reserva suave con bonus por constancia. Cada vez que reservas el mismo objeto y no te lo dan, tu tirada por él suma el bonus por vez, hasta un tope; una vez es una semana (desde el día de reinicio de EPGP) o una ronda de reservas, y una vez en que no lo reservas pierde el bonus o lo conserva, como elijan los oficiales (una vez sin ninguna reserva, sin banda, nunca cuenta en contra). Por defecto: apagado, +10 por vez, hasta +50, por semana, y si faltas lo pierdes. Los clientes de los oficiales guardan el historial (un año) al ver las reservas mientras hay ronda abierta; una asignación viva del objeto reinicia la cuenta (una cancelada no). Cuando cae el objeto tu tarjeta dice «Tirar (+20)» (el /roll 100 del juego, una vez); la ventana del maestro pone primero a quienes lo reservaron, por tirada más bonus («63 + 20 = 83»), y el maestro lo asigna con un clic. La vista de Reservas enseña el bonus de cada reserva y la tooltip del objeto el tuyo. Cambia el día de reinicio entre bandas, no durante una. Versiones mezcladas: las anteriores ven las reservas como siempre y tiran sin bonus; el bonus solo cuenta en la ventana de un maestro con esta versión.
```

- [ ] **Step 4: Run the whole suite**

Run (about 12 minutes): `npm test > /tmp/srplus-suite.log 2>&1; echo "exit $?"; grep -v '^ok' /tmp/srplus-suite.log | head -40`
Expected: `exit 0` and 469 `ok` lines (`grep -c '^ok' /tmp/srplus-suite.log`); the grep shows the npm header lines (`> test`, `> node tests/run-all.mjs`), blank lines and the counts some existing network tests print ("after 1100 s: Ben holds 900 of 900…", "min 4: Santo q=0…"): no `LUA ERROR`, no failed assertion, no policy failure. If anything fails, fix it before going on, and run the failing test alone.

- [ ] **Step 5: Commit**

```bash
git add CHANGELOG.md README.md
git commit -m "docs(srplus): changelog and readme, with the mixed-versions caveat

Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>"
```

- [ ] **Step 6: Report**

Report to the user: the tests that pass (counts from the suite log), that SR+ has **not** been tried in the game client yet, and the in-game checklist from the spec's *Pruebas* section (three weeks reserving the same item: the bonus grows by the bonus per time, shows on the card, in the Reserves view and in the tooltip, and starts again once the item is won). Do not merge or push without the user's word.

---

## Self-review against the spec

| Spec | Where |
|---|---|
| Decision 1: `lsr`, five settings with their ranges and defaults, on the Rules page | Task 1 (`SP.Rules`, `SP.SetRules`), Task 3 (column, Save) |
| Decision 2: officers write `lrh` for a player's reserve and an officer's list while a round is open; deterministic id; `may` for officers; week (`EP.WeekStart`) or round; 365 days; taking a reserve back keeps it | Task 1 (record, id, `may`, `accept`), Task 4 (writer, period, `OpenReserves`), Task 9 (two officers converge) |
| Decision 3: computed, not stored; since the last live award; current period excluded; keep and lose with the no-raid rule; cap; the same everywhere | Task 5, Task 9 |
| Decision 4: "Tirar (+20)" with the game's /roll 100; the master's window by roll + bonus with the numbers, ties by roll then name; nobody reserved: the usual mode; the master's bonus counts | Task 6 |
| Decision 5: the Reserves column, the tooltip, the summary in sentences | Task 7, Task 2 |
| Decision 6: older versions ignore `lsr`/`lrh` and roll without a bonus; documented | Compatibility rule 1, Task 10 |
| Registros: `lsr` fields `on`, `bp`, `cap`, `per`, `miss`; `lrh` fields `n`, `i`, `pd`; the answer as `lb` roll with no new field | Task 1, Task 6 |
| Fuera de alcance: softres.it import, class/role bonus, SR+ with DKP or EPGP | Not built; SR+ does not apply in DKP/EPGP sessions (Decisions) |
| Pruebas: rules, history, bonus (week/round, lose/keep, gap, cap, award and cancelled award, current period), card and window (Roll (+N), order, numbers, tie), views, texts, network | Tasks 1–9 |

Deliberate departures, each in *Decisions*: reserves past the per-person limit write no history; a reserver's roll of a range other than 100 is not an SR+ roll; SR+ applies only with a roll or the council.
