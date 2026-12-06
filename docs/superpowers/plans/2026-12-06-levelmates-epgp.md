# EPGP Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add EPGP as a fourth raid-loot mode in LevelMates (Forever Guild): an EP/GP book of its own, GP prices by formula with officer overrides, PR = EP ÷ (GP + base GP), a weekly decay an officer applies from a reminder, and the live session, master's window, standings and rules page working in EPGP.

**Architecture:** A new file `LevelMates/Epgp.lua` (namespace `ns.Epgp`, local `EP`) owns three board records — `le` (the EPGP ledger, append-only, officers only), `lgp` (special prices) and `lre` (EPGP rules, including the mode switch `on`) — plus pricing, the replayed balances (sorted by server time and id, decay multiplies everyone), the decay and its reminder, the tooltip line and the Discord text. Existing loot files are wired to it: `LootRaid.lua` reports `mode = "epgp"` from `lre.on` (never writing `epgp` into `lru.md`, which older clients would refuse whole) and routes automatic boss/attendance points to EP; `Loot.lua` charges an award's cost as GP and refunds from whichever book charged it; `LootSession.lua`, `LootCard.lua` and `LootWindow.lua` handle the `epgp` session; `Board.lua` shows EP/GP/PR and the EPGP section of the Rules page.

**Tech Stack:** Lua 5.1 (WoW Forever client, Interface 16001), tests with fengari via `tools/run-lua-test.mjs` and `tools/wow-stub.lua`, network tests with `tools/lua-net.mjs`. Spec: `docs/superpowers/specs/2026-12-06-levelmates-epgp-design.md`.

---

## Conventions for every task

- Run one Lua test: `node tools/run-lua-test.mjs LevelMates tests/<name>.test.lua` (from the repo root `/home/diego/proyectos/LevelMates`). Success prints `ok tests/<name>.test.lua`; a failure prints `LUA ERROR in tests/<name>.test.lua: …` and exits 1.
- Run one network test: `node tests/<name>.net.mjs`.
- The full suite (`npm test`) takes more than 10 minutes; run it only in Task 12. Between tasks, run the new test plus the existing loot tests: `for t in tests/loot_*.test.lua tests/board_loot.test.lua tests/epgp_*.test.lua; do node tools/run-lua-test.mjs LevelMates $t || break; done`.
- Comments in code are English, in the house style: plain sentences, what and why, no "we". User-facing strings go in `LevelMates/Locales/enUS.lua` **and** `LevelMates/Locales/esES.lua` (both files; same `%s`/`%d` marks; never a `|` character). New strings are appended at the end of each file, under a comment line `-- EPGP (spec 2026-12-06)` added in Task 1.
- Officers in tests: `STUB.guildRoles = { Tester = 2, … }` (rank 2 or lower is an officer) plus `STUB.iAmOfficer = true`; `Tester` is "me". A member: `STUB.guildRoles.Tester = 4; STUB.iAmOfficer = false; R.InvalidateGuildRoster()`.
- Commit after each task with the message given, ending with the line `Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>`. Work on branch `feat/epgp`.

## File map

| File | Change |
|---|---|
| `tools/wow-stub.lua` | `C_Item.GetItemInfo` also returns quality, item level and equip location when a test sets `STUB.itemInfo[id]` |
| `LevelMates/Epgp.lua` | **new**: records `le`, `lgp`, `lre`; rules; prices; ledger replay; decay and reminder; tooltip; Discord text |
| `LevelMates/LevelMates.toc` | `Epgp.lua` right after `Loot.lua` |
| `LevelMates/Loot.lua` | `LT.NewId` exposed (and aware of `le`); `LT.Award` charges GP in EPGP; `LT.RefundAny`; `Cancel`/`Correct` use it |
| `LevelMates/LootRaid.lua` | `Rules().mode` / `baseMode`, `SetRules` mode switch, summary, `/lm botinmodo epgp`, automatic points to EP, cost carries the answer |
| `LevelMates/LootSession.lua` | `ls` accepts `epgp`; EPGP ranking; words for main/off-spec in EPGP |
| `LevelMates/LootCard.lua` | EPGP buttons "Principal (N GP)", "Secundario (N GP)", "Pasa" |
| `LevelMates/LootWindow.lua` | EPGP order, PR column, cost prefilled from the answer, Give without a DKP balance |
| `LevelMates/Board.lua` | Standings and ledger in EP/GP/PR; officer EP/GP entries; copy text; history says GP; Rules page EPGP section |
| `LevelMates/Locales/enUS.lua`, `esES.lua` | new strings |
| `tests/epgp_*.test.lua`, `tests/epgp_sync.net.mjs` | **new** tests |
| `README.md`, `CHANGELOG.md` | user docs |

---

### Task 1: Stub item info, Epgp.lua with its records and rules, the mode switch

**Files:**
- Modify: `tools/wow-stub.lua:442-446`
- Create: `LevelMates/Epgp.lua`
- Modify: `LevelMates/LevelMates.toc` (after line 84, `Loot.lua`)
- Modify: `LevelMates/Loot.lua:21-32` (newId)
- Modify: `LevelMates/LootRaid.lua:45-72` (Rules, SetRules)
- Modify: `LevelMates/Locales/enUS.lua`, `LevelMates/Locales/esES.lua` (append)
- Test: `tests/epgp_rules.test.lua`

- [ ] **Step 1: Write the failing test**

Create `tests/epgp_rules.test.lua`:

```lua
-- EPGP rules (spec 2026-12-06-levelmates-epgp-design, decision 8 and Registros): defaults, officers only, clamped;
-- the mode lives in lre (on), never in lru.md, which older clients would refuse whole; switching back restores
-- the previous mode
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local EP, LR, S, R, C = ns.Epgp, ns.LootRaid, ns.Sync, ns.Roster, ns.Comm
R.InvalidateGuildRoster()
local r = EP.Rules()
assert(r.decay == 10 and r.baseGP == 100 and r.osPct == 50 and r.minEP == 0 and r.weekday == 4 and r.on == false, "defaults")
assert(EP.SetRules({ decay = 15, baseGP = 50, osPct = 40, minEP = 20, weekday = 3 }), "saved")
r = EP.Rules()
assert(r.decay == 15 and r.baseGP == 50 and r.osPct == 40 and r.minEP == 20 and r.weekday == 3, "read back")
assert(EP.SetRules({ decay = 300, baseGP = 0 }) and EP.Rules().decay == 100 and EP.Rules().baseGP == 1, "clamped")
-- the mode: in lre; lru keeps the one before
assert(LR.SetRules({ mode = "dkp" }) and LR.Rules().mode == "dkp" and LR.Rules().baseMode == "dkp", "dkp first")
assert(LR.SetRules({ mode = "epgp" }), "to epgp")
local md = S.Get("lru", "rules").d.md
assert(LR.Rules().mode == "epgp" and EP.Rules().on and md == "dkp", "epgp on, lru still says dkp: " .. tostring(md))
assert(LR.SetRules({ boss = 7 }) and LR.Rules().mode == "epgp" and S.Get("lru", "rules").d.md == "dkp", "other rules saved in EPGP keep lru's mode")
assert(LR.SetRules({ mode = "council" }) and LR.Rules().mode == "council" and not EP.Rules().on, "off again, to council")
-- a member cannot; a stranger's record is refused
STUB.guildRoles.Tester = 4; STUB.iAmOfficer = false; R.InvalidateGuildRoster()
assert(not EP.SetRules({ decay = 5 }) and EP.Rules().decay == 100, "a member cannot")
STUB.Receive("LVLM2", C.Encode("lre", STUB.Rec{ id = "rules", dc = 1, bg = 1, os = 1, me = 0, wd = 1, on = 1 }), "GUILD", "Mario-Testrealm")
assert(EP.Rules().decay == 100 and not EP.Rules().on, "Mario is no officer")
STUB.Receive("LVLM2", C.Encode("lre", STUB.Rec{ id = "rules", dc = 20, bg = 100, os = 50, me = 0, wd = 4, on = 1 }), "GUILD", "Ana-Testrealm")
assert(EP.Rules().decay == 20 and LR.Rules().mode == "epgp", "Ana's is taken")
-- the stub now gives quality, level and slot when a test sets them
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
local _, _, q, il, _, _, _, _, loc = ns.ItemInfo(9101)
assert(q == 4 and il == 66 and loc == "INVTYPE_2HWEAPON" and ns.Loot.SlotOf(9101) == 16, "the stub's item info")
print("ok")
```

- [ ] **Step 2: Run test to verify it fails**

Run: `node tools/run-lua-test.mjs LevelMates tests/epgp_rules.test.lua`
Expected: FAIL with `LUA ERROR in tests/epgp_rules.test.lua: … attempt to index … 'Epgp'` (or a nil value).

- [ ] **Step 3: Extend the stub**

In `tools/wow-stub.lua`, replace:

```lua
STUB.items, STUB.itemLoads = {}, {}
-- the client has only C_Item.GetItemInfo (the old global GetItemInfo is gone on Forever)
C_Item = C_Item or {}
function C_Item.GetItemInfo(x)
	local id = tonumber(x) or tonumber(tostring(x):match("item:(%d+)") or "")
	local link = id and STUB.items[id]
	if link then return link:match("%[(.-)%]"), link end
end
```

with:

```lua
STUB.items, STUB.itemLoads, STUB.itemInfo = {}, {}, {}
-- the client has only C_Item.GetItemInfo (the old global GetItemInfo is gone on Forever). STUB.itemInfo[id] =
-- { q = quality, il = item level, loc = "INVTYPE_…" } adds the 3rd, 4th and 9th returns; without it they are nil
-- (the client has not loaded them yet).
C_Item = C_Item or {}
function C_Item.GetItemInfo(x)
	local id = tonumber(x) or tonumber(tostring(x):match("item:(%d+)") or "")
	local link = id and STUB.items[id]
	if not link then return end
	local info = STUB.itemInfo[id]
	if info then return link:match("%[(.-)%]"), link, info.q, info.il, nil, nil, nil, nil, info.loc end
	return link:match("%[(.-)%]"), link
end
```

- [ ] **Step 4: Expose the loot id maker and make it aware of `le`**

In `LevelMates/Loot.lua`, replace:

```lua
	until not S.Store("lk")[id] and not S.Store("la")[id] and not S.Store("lp")[id]
	return id
end
```

with:

```lua
	until not S.Store("lk")[id] and not S.Store("la")[id] and not S.Store("lp")[id] and not S.Store("le")[id]
	return id
end
LT.NewId = newId   -- the EPGP book (Epgp.lua) makes its ids the same way, from the same counter
```

- [ ] **Step 5: Create `LevelMates/Epgp.lua`**

```lua
-- Epgp.lua: EPGP, the fourth way to share raid loot (spec 2026-12-06): effort points (EP) for showing up and
-- killing bosses, gear points (GP) for what one gets, priority PR = EP / (GP + base GP), and a weekly decay an
-- officer applies with a click. Its own book, apart from the DKP one (lk): DKP points never turn into EP.
-- Records, all board records synced by guild outside instances and held inside:
--   le:  an entry, append-only, written by officers: ep (+EP), gp (+GP for an item, with the answer main or os),
--        adj (±EP and/or ±GP), refund (the opposite of an entry, pointing to it), decay (x percent off everyone's
--        EP and GP; one a week, its id made from the week, so two officers write the same record).
--   lgp: an officer's price for one item, over the formula.
--   lre: the EPGP rules: decay %, base GP, what an off-spec win pays (%), minimum EP, the reset weekday, and on,
--        the mode itself (kept out of lru.md: older clients refuse a record with a value they do not know).
-- Nothing here sends chat or whispers.
local _, ns = ...
local EP = {}
ns.Epgp = EP
local L, C, R, S, LT = ns.L, ns.Comm, ns.Roster, ns.Sync, ns.Loot
EP.LIFE = 365 * 86400

local function me() return ns.Me() end
local function officer(name) return R.IsOfficer(name) or (name == me() and R.IAmOfficer()) end
local cache   -- everyone's EP and GP, replayed; dropped whenever an entry or a rule changes
local function changed() cache = nil; ns.Fire("LM_LOOT_CHANGED") end

S.Define("le", { class = "board", life = EP.LIFE, relayMax = 5000,
	fields = { w = C.V.text(48), k = C.V.oneOf("ep", "gp", "adj", "refund", "decay"), ep = C.V.int(-100000, 100000), gp = C.V.int(-100000, 100000),
		x = C.V.int(1, 100), r = C.V.text(80), i = C.V.int(1, 999999), g = C.V.word(24), f = C.V.word(24), s = C.V.oneOf("main", "os") },
	required = { "k", "r" },
	accept = function(f, owner)
		if not officer(owner) then return false end
		if f.k == "decay" then return f.x ~= nil end
		return f.w ~= nil
	end,
	onChange = changed })
S.Define("lgp", { class = "board", life = EP.LIFE, writerOwns = true, fields = { i = C.V.int(1, 999999), p = C.V.int(0, 100000) }, required = { "i", "p" },
	accept = function(f, owner) return officer(owner) end,
	may = function(rec, who) return officer(who) end,
	onChange = changed })
S.Define("lre", { class = "board", life = EP.LIFE, writerOwns = true,
	fields = { dc = C.V.int(0, 100), bg = C.V.int(1, 100000), os = C.V.int(0, 100), me = C.V.int(0, 100000), wd = C.V.int(1, 7), on = C.V.int(0, 1) },
	accept = function(f, owner) return R.IsOfficer(owner) end,
	may = function(rec, who) return R.IsOfficer(who) or officer(who) end,
	onChange = changed })
C.LONG_HOLD.le = true   -- like the DKP book: a raid night is longer than an hour
-- (the EP and GP fields are ep and gp, never e: a record travels flat beside its id, v and e, its expiry)

------------------------------------------------------------------ the rules
-- decay (% a week, 0: none), baseGP, osPct (what an off-spec win pays, % of the price), minEP (under it, behind
-- everyone over it), weekday (the reset: 1 Sunday … 7 Saturday; Wednesday, EU's), on (the mode is EPGP)
function EP.Rules()
	local rec = S.Get("lre", "rules")
	local d = rec and rec.d or {}
	return { decay = d.dc or 10, baseGP = d.bg or 100, osPct = d.os or 50, minEP = d.me or 0, weekday = d.wd or 4, on = d.on == 1 }
end
local function clamp(v, lo, hi)
	v = tonumber(v)
	if not v then return nil end
	return math.max(lo, math.min(hi, math.floor(v)))
end
-- Officers only. Any of decay, baseGP, osPct, minEP, weekday, on; the rest stays.
function EP.SetRules(r)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false end
	r = r or {}
	local cur = EP.Rules()
	cur.decay = clamp(r.decay, 0, 100) or cur.decay
	cur.baseGP = clamp(r.baseGP, 1, 100000) or cur.baseGP
	cur.osPct = clamp(r.osPct, 0, 100) or cur.osPct
	cur.minEP = clamp(r.minEP, 0, 100000) or cur.minEP
	cur.weekday = clamp(r.weekday, 1, 7) or cur.weekday
	if r.on ~= nil then cur.on = r.on and true or false end
	return S.Put("lre", "rules", { dc = cur.decay, bg = cur.baseGP, os = cur.osPct, me = cur.minEP, wd = cur.weekday, on = cur.on and 1 or 0 }) and true or false
end
```

- [ ] **Step 6: Add the file to the TOC**

In `LevelMates/LevelMates.toc`, after the line `Loot.lua`, add the line:

```
Epgp.lua
```

- [ ] **Step 7: Wire the mode in `LevelMates/LootRaid.lua`**

Replace the body of `LR.Rules`:

```lua
	return { boss = d.bp or 0, att = d.ap or 0, quality = d.mq or 3, minBid = d.mb or 1, reserves = d.rl or 2, mode = d.md or "council",
		timer = x.tm or 0, scope = x.sc or "guild", responses = responseSet(x.rs), voters = x.vr or "officers" }
```

with:

```lua
	local epgp = ns.Epgp and ns.Epgp.Rules().on
	-- mode: what the session asks; baseMode: lru's own, which EPGP leaves in place for older clients and for later
	return { boss = d.bp or 0, att = d.ap or 0, quality = d.mq or 3, minBid = d.mb or 1, reserves = d.rl or 2, mode = epgp and "epgp" or (d.md or "council"),
		baseMode = d.md or "council", timer = x.tm or 0, scope = x.sc or "guild", responses = responseSet(x.rs), voters = x.vr or "officers" }
```

In `LR.SetRules`, replace:

```lua
	local cur = LR.Rules()
	local extra = false
	for k, v in pairs(r or {}) do
		if k == "mode" then if v == "council" or v == "dkp" or v == "roll" then cur.mode = v end
```

with:

```lua
	local cur = LR.Rules()
	cur.mode = cur.baseMode   -- lru never holds "epgp" (older clients would refuse the record): EPGP is lre's on
	local extra, epgp = false, nil
	for k, v in pairs(r or {}) do
		if k == "mode" then
			if v == "council" or v == "dkp" or v == "roll" then cur.mode = v; epgp = false
			elseif v == "epgp" then epgp = true end
```

and replace:

```lua
	local ok = S.Put("lru", "rules", { bp = cur.boss, ap = cur.att, mq = cur.quality, mb = cur.minBid, rl = cur.reserves, md = cur.mode }) and true or false
```

with:

```lua
	local ok = S.Put("lru", "rules", { bp = cur.boss, ap = cur.att, mq = cur.quality, mb = cur.minBid, rl = cur.reserves, md = cur.mode }) and true or false
	if epgp ~= nil and epgp ~= ns.Epgp.Rules().on then ok = ns.Epgp.SetRules({ on = epgp }) and ok end
```

- [ ] **Step 8: Add the first strings**

Append to `LevelMates/Locales/enUS.lua`:

```lua
-- EPGP (spec 2026-12-06)
L.LC_MODE_epgp = "EPGP"
```

Append to `LevelMates/Locales/esES.lua`:

```lua
-- EPGP (spec 2026-12-06)
L.LC_MODE_epgp = "EPGP"
```

- [ ] **Step 9: Run the test and the loot tests**

Run: `node tools/run-lua-test.mjs LevelMates tests/epgp_rules.test.lua`
Expected: `ok tests/epgp_rules.test.lua`
Run: `for t in tests/loot_*.test.lua tests/board_loot.test.lua; do node tools/run-lua-test.mjs LevelMates $t || break; done`
Expected: every line `ok …`, no `LUA ERROR`.
Run: `node tools/check-lua.mjs LevelMates`
Expected: no syntax errors reported, exit 0.

- [ ] **Step 10: Commit**

```bash
git add tools/wow-stub.lua LevelMates/Epgp.lua LevelMates/LevelMates.toc LevelMates/Loot.lua LevelMates/LootRaid.lua LevelMates/Locales/enUS.lua LevelMates/Locales/esES.lua tests/epgp_rules.test.lua
git commit -m "feat(epgp): its records and rules; the mode lives in lre, lru keeps the previous one"
```

---

### Task 2: GP prices — formula, special prices, off-spec cost

**Files:**
- Modify: `LevelMates/Epgp.lua` (append)
- Test: `tests/epgp_price.test.lua`

- [ ] **Step 1: Write the failing test**

Create `tests/epgp_price.test.lua`:

```lua
-- EPGP prices (spec 2026-12-06, decision 4): GP = 4.83 × 2^(level/26 + quality − 4) × slot weight, rounded;
-- no price for a shirt or tabard or an item the client has not loaded (never invented); an officer's price wins;
-- an off-spec win pays the rules' percent
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Mario = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local EP, R = ns.Epgp, ns.Roster
R.InvalidateGuildRoster()
local function item(id, q, il, loc)
	STUB.items[id] = "|cffa335ee|Hitem:" .. id .. "::::::::60:::::::|h[Objeto " .. id .. "]|h|r"
	STUB.itemInfo[id] = { q = q, il = il, loc = loc }
end
item(9101, 4, 66, "INVTYPE_2HWEAPON"); item(9102, 4, 66, "INVTYPE_HEAD"); item(9103, 4, 66, "INVTYPE_FINGER")
item(9104, 3, 63, "INVTYPE_HEAD"); item(9105, 4, 66, "INVTYPE_TABARD")
STUB.items[9106] = "|cffa335ee|Hitem:9106::::::::60:::::::|h[Sin datos]|h|r"   -- its level not loaded yet
assert(EP.FormulaPrice(9101) == 56 and EP.FormulaPrice(9102) == 28 and EP.FormulaPrice(9103) == 14 and EP.FormulaPrice(9104) == 13,
	"the formula: " .. tostring(EP.FormulaPrice(9101)) .. "/" .. tostring(EP.FormulaPrice(9102)) .. "/" .. tostring(EP.FormulaPrice(9103)) .. "/" .. tostring(EP.FormulaPrice(9104)))
assert(EP.FormulaPrice(9105) == nil and EP.FormulaPrice(9106) == nil and EP.Price(9106) == nil and EP.Price(99999) == nil, "no price: a tabard, an unloaded item, an unknown one")
assert(EP.CostFor(9101, "main") == 56 and EP.CostFor(9101, "os") == 28 and EP.CostFor(9106, "main") == nil, "off-spec pays half by default")
assert(EP.SetRules({ osPct = 30 }) and EP.CostFor(9101, "os") == 17, "the rules' percent, rounded: " .. tostring(EP.CostFor(9101, "os")))
-- an officer's price wins over the formula; removed, the formula is back
assert(EP.SetPrice(9101, 120) and EP.Price(9101) == 120 and EP.SpecialPrice(9101) == 120 and EP.FormulaPrice(9101) == 56, "special price")
assert(EP.SetPrice(9106, 40) and EP.Price(9106) == 40, "a price for an unloaded item too")
local list = EP.SpecialPrices()
assert(#list == 2 and list[1].i == 9101 and list[1].p == 120 and list[2].i == 9106 and list[2].p == 40, "the list, by item")
assert(EP.ClearPrice(9101) and EP.Price(9101) == 56 and #EP.SpecialPrices() == 1, "removed")
assert(not EP.SetPrice(9101, -5) and not EP.SetPrice(nil, 5) and not EP.SetPrice(9101, "x"), "bad prices refused")
STUB.guildRoles.Tester = 4; STUB.iAmOfficer = false; R.InvalidateGuildRoster()
assert(not EP.SetPrice(9102, 99) and EP.Price(9102) == 28, "a member cannot")
print("ok")
```

- [ ] **Step 2: Run test to verify it fails**

Run: `node tools/run-lua-test.mjs LevelMates tests/epgp_price.test.lua`
Expected: FAIL with `attempt to call field 'FormulaPrice' (a nil value)`.

- [ ] **Step 3: Implement — append to `LevelMates/Epgp.lua`**

```lua

------------------------------------------------------------------ prices
-- The usual EPGP slot weights, by equip location; a location missing here (shirt, tabard, not worn) has no price.
EP.SLOT_WEIGHT = { INVTYPE_2HWEAPON = 2, INVTYPE_WEAPON = 1.5, INVTYPE_WEAPONMAINHAND = 1.5,
	INVTYPE_HEAD = 1, INVTYPE_CHEST = 1, INVTYPE_ROBE = 1, INVTYPE_LEGS = 1,
	INVTYPE_SHOULDER = 0.75, INVTYPE_HAND = 0.75, INVTYPE_WAIST = 0.75, INVTYPE_FEET = 0.75, INVTYPE_TRINKET = 0.75,
	INVTYPE_WRIST = 0.5, INVTYPE_NECK = 0.5, INVTYPE_CLOAK = 0.5, INVTYPE_FINGER = 0.5, INVTYPE_WEAPONOFFHAND = 0.5, INVTYPE_HOLDABLE = 0.5,
	INVTYPE_SHIELD = 0.5, INVTYPE_RANGED = 0.5, INVTYPE_RANGEDRIGHT = 0.5, INVTYPE_THROWN = 0.5, INVTYPE_RELIC = 0.5 }
EP.SCALE = 4.83
-- GP = 4.83 × 2^(level/26 + quality − 4) × slot weight, rounded; nil while the client does not know the item's
-- quality, level or slot (an unknown price is never made up).
function EP.FormulaPrice(item)
	local ok, _, _, quality, level, _, _, _, _, equipLoc = pcall(ns.ItemInfo, item)
	if not ok then return nil end
	quality, level, equipLoc = tonumber(ns.Plain(quality)), tonumber(ns.Plain(level)), ns.Plain(equipLoc)
	local w = equipLoc and EP.SLOT_WEIGHT[equipLoc]
	if not (w and quality and level) then return nil end
	return math.floor(EP.SCALE * 2 ^ (level / 26 + quality - 4) * w + 0.5)
end
local function priceId(item) return "g" .. tostring(item) end
function EP.SpecialPrice(item)
	local rec = S.Get("lgp", priceId(item))
	return rec and rec.d.p
end
-- An item's price: an officer's, else the formula's, else nil.
function EP.Price(item)
	item = tonumber(item)
	if not item then return nil end
	return EP.SpecialPrice(item) or EP.FormulaPrice(item)
end
-- What a win costs by its answer: the price for main, the rules' percent of it for off-spec; nil without a price.
function EP.CostFor(item, response)
	local p = EP.Price(item)
	if not p then return nil end
	if response == "os" then return math.floor(p * EP.Rules().osPct / 100 + 0.5) end
	return p
end
-- Officers set and remove special prices (whole GP, 0 or more).
function EP.SetPrice(item, gp)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false end
	item, gp = tonumber(item), tonumber(gp)
	if not (item and gp and gp >= 0) then return false end
	return S.Put("lgp", priceId(item), { i = item, p = math.floor(gp) }) and true or false
end
function EP.ClearPrice(item)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false end
	return S.Remove("lgp", priceId(item)) and true or false
end
-- Every special price: { i, p }, by item.
function EP.SpecialPrices()
	local out = {}
	for _, rec in ipairs(S.List("lgp")) do out[#out + 1] = { i = rec.d.i, p = rec.d.p } end
	table.sort(out, function(a, b) return a.i < b.i end)
	return out
end
```

- [ ] **Step 4: Run test to verify it passes**

Run: `node tools/run-lua-test.mjs LevelMates tests/epgp_price.test.lua`
Expected: `ok tests/epgp_price.test.lua`

- [ ] **Step 5: Commit**

```bash
git add LevelMates/Epgp.lua tests/epgp_price.test.lua
git commit -m "feat(epgp): GP prices by formula, officers' special prices, off-spec cost"
```

---

### Task 3: The EPGP ledger — entries, replay, PR, standings, refunds

**Files:**
- Modify: `LevelMates/Epgp.lua` (append)
- Test: `tests/epgp_ledger.test.lua`

- [ ] **Step 1: Write the failing test**

Create `tests/epgp_ledger.test.lua`:

```lua
-- The EPGP book (spec 2026-12-06, decisions 1, 3, 6, 7): entries written by officers only, EP and GP summed per
-- person and never below zero, PR = EP / (GP + base GP), standings by PR with those under the minimum EP last and
-- ties to more EP, a person's entries with what was left after each, refunds once, one entry per operation;
-- the DKP book is untouched
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local EP, LT, C, R, S = ns.Epgp, ns.Loot, ns.Comm, ns.Roster, ns.Sync
R.InvalidateGuildRoster()
local function near(a, b) return math.abs(a - b) < 1e-9 end
local function names(st) local t = {}; for _, s in ipairs(st) do t[#t + 1] = s.name end; return table.concat(t, ",") end

assert(EP.Post("Mario", 100, 0, "ep", "Lucifron") and EP.Post("Luis", 50, 0, "ep", "Lucifron"), "EP")
assert(EP.Post("Mario", 0, 28, "gp", "Casco", { item = 9102, response = "main" }), "GP")
local ep, gp, pr = EP.Of("Mario")
assert(ep == 100 and gp == 28 and near(pr, 100 / 128), "Mario: EP 100, GP 28, PR 100/128")
ep, gp, pr = EP.Of("Luis")
assert(ep == 50 and gp == 0 and near(pr, 0.5), "Luis: PR 50/100")
assert(select(3, EP.Of("Nadie")) == 0, "nobody: 0")
assert(LT.Balance("Mario") == 0, "the DKP book is untouched")
-- bad entries
assert(not EP.Post("Mario", 0, 0, "adj", "nada") and not EP.Post("Mario", 5, 0, "weird", "x") and not EP.Post("Mario", 5, 0, "ep", "")
	and not EP.Post("Mario", 1.5, 0, "ep", "x") and not EP.Post("", 5, 0, "ep", "x"), "refused")
-- never below zero
assert(EP.Post("Luis", -80, 0, "adj", "error") and select(1, EP.Of("Luis")) == 0, "floored at 0")
-- standings by PR; the minimum EP puts those under it last; ties go to more EP
EP.Post("Ana", 300, 400, "adj", "inicio")   -- PR 300/500 = 0.6
EP.Post("Pedro", 90, 0, "ep", "x")          -- PR 0.9
assert(names(EP.Standings()) == "Pedro,Mario,Ana,Luis", "by PR: " .. names(EP.Standings()))
assert(EP.SetRules({ minEP = 95 }) and names(EP.Standings()) == "Mario,Ana,Pedro,Luis", "Pedro under 95 EP goes behind: " .. names(EP.Standings()))
EP.SetRules({ minEP = 0 })
EP.Post("Sara", 45, 0, "ep", "x"); EP.Post("Tomas", 90, 100, "adj", "x")   -- both PR 0.45
local st = EP.Standings()
local si, ti
for i, s in ipairs(st) do if s.name == "Sara" then si = i elseif s.name == "Tomas" then ti = i end end
assert(ti and si and ti < si, "a PR tie: more EP first")
-- a person's entries, newest first, with what was left after each
local led = EP.Ledger("Mario")
assert(#led == 2 and led[1].k == "gp" and led[1].p == 28 and led[1].i == 9102 and led[1].s == "main" and led[1].ep == 100 and led[1].gp == 28 and led[2].k == "ep" and led[2].gp == 0, "Mario's entries")
-- a refund: the opposite entry, once; a refund is not refunded
local gid = EP.Post("Mario", 0, 10, "gp", "Anillo")
assert(select(2, EP.Of("Mario")) == 38, "charged 10")
local rid = EP.Refund(gid, "no era suyo")
assert(rid and select(2, EP.Of("Mario")) == 28 and S.Get("le", rid).d.f == gid and S.Get("le", rid).d.k == "refund", "refunded")
assert(not EP.Refund(gid, "otra vez") and not EP.Refund(rid, "x"), "not twice, not a refund")
assert(EP.IsEntry(gid) and not EP.IsEntry("nope") and not EP.IsEntry(nil), "IsEntry")
-- one entry per operation and person: the same call twice writes once; a different figure conflicts
local a1 = EP.Post("Sara", 10, 0, "ep", "Jefe", { operation = "r1:boss:1", raid = "r1" })
local a2 = EP.Post("Sara", 10, 0, "ep", "Jefe", { operation = "r1:boss:1", raid = "r1" })
assert(a1 and a1 == a2 and select(1, EP.Of("Sara")) == 55, "once per operation")
local ok, why = EP.Post("Sara", 99, 0, "ep", "Jefe", { operation = "r1:boss:1", raid = "r1" })
assert(not ok and why == "conflict", "a different figure for the same operation")
-- the wire: an officer's entry counts, a member's does not; a decay without its percent is refused
STUB.Receive("LVLM2", C.Encode("le", STUB.Rec{ id = "eAna1", w = "Luis", k = "ep", ep = 7, r = "bonus" }), "GUILD", "Ana-Testrealm")
STUB.Receive("LVLM2", C.Encode("le", STUB.Rec{ id = "eMar1", w = "Luis", k = "ep", ep = 70, r = "hack" }), "GUILD", "Mario-Testrealm")
STUB.Receive("LVLM2", C.Encode("le", STUB.Rec{ id = "eAna2", k = "decay", r = "sin porcentaje" }), "GUILD", "Ana-Testrealm")
assert(select(1, EP.Of("Luis")) == 7 and not S.Get("le", "eAna2"), "Ana's counted, Mario's and the bad decay not: " .. select(1, EP.Of("Luis")))
-- members cannot write
STUB.guildRoles.Tester = 4; STUB.iAmOfficer = false; R.InvalidateGuildRoster()
assert(not EP.Post("Mario", 5, 0, "adj", "x") and not EP.Refund(gid, "x"), "a member cannot")
print("ok")
```

- [ ] **Step 2: Run test to verify it fails**

Run: `node tools/run-lua-test.mjs LevelMates tests/epgp_ledger.test.lua`
Expected: FAIL with `attempt to call field 'Post' (a nil value)`.

- [ ] **Step 3: Implement — append to `LevelMates/Epgp.lua`**

```lua

------------------------------------------------------------------ the book
-- Replay every entry, oldest first (by server time, then id: the same order on every client): ep, gp, adj and
-- refund add to their person, a decay multiplies everyone's EP and GP by (1 − x%); nothing goes below zero.
-- Returns { [name] = { ep, gp, last } } and, when who is given, that person's entries with what was left after each.
local function replay(who)
	local by, trail = {}, who and {} or nil
	for _, rec in ipairs(S.List("le")) do
		local d = rec.d
		if d.k == "decay" then
			local f = 1 - (d.x or 0) / 100
			for _, e in pairs(by) do e.ep, e.gp = e.ep * f, e.gp * f end
			local mine = trail and by[who]
			if mine then trail[#trail + 1] = { id = rec.id, k = "decay", x = d.x, r = d.r, by = rec.o, v = rec.v, ep = mine.ep, gp = mine.gp } end
		elseif d.w then
			local e = by[d.w]
			if not e then e = { ep = 0, gp = 0, last = 0 }; by[d.w] = e end
			e.ep, e.gp = math.max(0, e.ep + (d.ep or 0)), math.max(0, e.gp + (d.gp or 0))
			e.last = math.max(e.last, rec.v or 0)
			if trail and d.w == who then
				trail[#trail + 1] = { id = rec.id, k = d.k, e = d.ep, p = d.gp, r = d.r, i = d.i, f = d.f, s = d.s, by = rec.o, v = rec.v, ep = e.ep, gp = e.gp }
			end
		end
	end
	return by, trail
end
local function all()
	if not cache then cache = replay() end
	return cache
end
function EP.PR(ep, gp) return ep / (gp + EP.Rules().baseGP) end
-- Someone's EP, GP and PR (0, 0, 0 for nobody).
function EP.Of(name)
	local e = all()[name]
	local ep, gp = e and e.ep or 0, e and e.gp or 0
	return ep, gp, EP.PR(ep, gp)
end
-- The order of a list of { name, ep, gp, pr }: those at or over the minimum EP first, then PR, then EP, then name.
function EP.Before(a, b)
	local min = EP.Rules().minEP
	local ma, mb = a.ep >= min, b.ep >= min
	if ma ~= mb then return ma end
	if a.pr ~= b.pr then return a.pr > b.pr end
	if a.ep ~= b.ep then return a.ep > b.ep end
	return a.name < b.name
end
-- Everyone with an entry: { name, ep, gp, pr, last }, in EP.Before's order.
function EP.Standings()
	local out = {}
	for name, e in pairs(all()) do out[#out + 1] = { name = name, ep = e.ep, gp = e.gp, pr = EP.PR(e.ep, e.gp), last = e.last } end
	table.sort(out, EP.Before)
	return out
end
-- Someone's entries (decays included), newest first, each with ep and gp: what was left after it.
function EP.Ledger(name)
	local _, trail = replay(name)
	local out = {}
	for i = #trail, 1, -1 do out[#out + 1] = trail[i] end
	return out
end
function EP.Fmt(v) return string.format("%.1f", v or 0) end
function EP.FmtPR(v) return string.format("%.2f", v or 0) end
-- The id of the one entry an operation (a boss kill, an attendance) writes for someone: the same on every client.
function EP.OperationId(operation, who) return "ke" .. S.OwnerRecordId(operation .. ":" .. who) end
EP.KINDS = { ep = true, gp = true, adj = true, refund = true }
-- An entry (an officer's click): whole ep and gp, not both 0, and a reason. opts: item, raid, ref (the entry it
-- undoes), response (main or os), operation (ep only: one entry per operation and person). Returns the id, or
-- false and why ("officer", "bad", "conflict").
function EP.Post(who, ep, gp, kind, reason, opts)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false, "officer" end
	ep, gp = tonumber(ep) or 0, tonumber(gp) or 0
	reason = strtrim(tostring(reason or ""))
	if not (who and who ~= "" and EP.KINDS[kind] and ep == math.floor(ep) and gp == math.floor(gp) and (ep ~= 0 or gp ~= 0) and reason ~= "") then return false, "bad" end
	opts = opts or {}
	local id
	if opts.operation then
		if kind ~= "ep" then return false, "bad" end
		id = EP.OperationId(opts.operation, who)
		local existing = S.Store("le")[id]
		if existing then
			local d = existing.d
			if d and d.w == who and d.k == kind and d.ep == ep and d.g == opts.raid then return id end
			return false, "conflict"
		end
	else
		id = LT.NewId("e")
	end
	local data = { w = who, k = kind, ep = ep ~= 0 and ep or nil, gp = gp ~= 0 and gp or nil, r = reason, i = opts.item, g = opts.raid, f = opts.ref, s = opts.response }
	if not S.Put("le", id, data) then return false, "bad" end
	return id
end
-- The same entry for several people (everyone present at a boss). Returns how many were written.
function EP.PostAll(names, ep, gp, kind, reason, opts)
	local n = 0
	for _, name in ipairs(names or {}) do if EP.Post(name, ep, gp, kind, reason, opts) then n = n + 1 end end
	return n
end
-- An opposite entry that points to the original; once per entry; never of a refund or a decay.
function EP.Refund(entryId, reason)
	local rec = S.Get("le", entryId)
	if not rec or not rec.d.w or rec.d.k == "refund" then return false, "bad" end
	for _, r in ipairs(S.List("le")) do if r.d.f == entryId then return false, "done" end end
	return EP.Post(rec.d.w, -(rec.d.ep or 0), -(rec.d.gp or 0), "refund", reason or L.LOOT_REFUND, { item = rec.d.i, raid = rec.d.g, ref = entryId })
end
-- Is this id an entry of the EPGP book (an award's cost may be one, or a DKP entry)?
function EP.IsEntry(id) return id ~= nil and S.Get("le", id) ~= nil end
```

- [ ] **Step 4: Run test to verify it passes**

Run: `node tools/run-lua-test.mjs LevelMates tests/epgp_ledger.test.lua`
Expected: `ok tests/epgp_ledger.test.lua`

- [ ] **Step 5: Commit**

```bash
git add LevelMates/Epgp.lua tests/epgp_ledger.test.lua
git commit -m "feat(epgp): the book: entries, replayed EP and GP, PR, standings, refunds"
```

---

### Task 4: The weekly decay and its reminder

**Files:**
- Modify: `LevelMates/Epgp.lua` (append)
- Modify: `LevelMates/Locales/enUS.lua`, `esES.lua` (append)
- Test: `tests/epgp_decay.test.lua`

- [ ] **Step 1: Write the failing test**

Create `tests/epgp_decay.test.lua`:

```lua
-- The weekly decay (spec 2026-12-06, decision 5): an officer's click writes one decay a week (its id from the
-- week, so two officers write the same record); it multiplies everyone's EP and GP at its place in the order;
-- weeks start on the rules' weekday at 07:00 UTC; the reminder asks officers in EPGP once a session while the
-- week's decay is missing, with Apply, Later and "Not this week" (silences this client for that week)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local EP, LR, C, R, S, L = ns.Epgp, ns.LootRaid, ns.Comm, ns.Roster, ns.Sync, ns.L
R.InvalidateGuildRoster()
local function near(a, b) return math.abs(a - b) < 1e-9 end
local function decays() local n = 0; for _, rec in ipairs(S.List("le")) do if rec.d.k == "decay" then n = n + 1 end end; return n end

-- weeks: Wednesday 15/10/2025 07:00 UTC starts one; with Tuesday as the reset day, Tuesday 14/10 07:00 does
assert(EP.Week(1760511600) == EP.Week(1760511600 - 1) + 1, "Wednesday 07:00 starts a week")
assert(EP.Week(1760511600 + 6 * 86400) == EP.Week(1760511600), "the same week until the next Wednesday")
EP.SetRules({ weekday = 3 })
assert(EP.Week(1760425200) == EP.Week(1760425200 - 1) + 1, "Tuesday 07:00 with Tuesday as the reset day")
EP.SetRules({ weekday = 4 })

-- a decay: 10% off EP and GP of everyone so far
EP.Post("Mario", 100, 0, "ep", "a"); EP.Post("Mario", 0, 50, "gp", "b")
local id = EP.ApplyDecay()
assert(id and id == EP.OperationId("decay:" .. EP.Week(), "*"), "applied, its id from the week")
local ep, gp = EP.Of("Mario")
assert(near(ep, 90) and near(gp, 45), "10% off both: " .. ep .. "/" .. gp)
local ok, why = EP.ApplyDecay()
assert(not ok and why == "done" and decays() == 1, "once a week")
-- an entry after the decay counts whole
EP.Post("Mario", 10, 0, "ep", "c")
assert(near(select(1, EP.Of("Mario")), 100), "90 + 10")
local led = EP.Ledger("Mario")
assert(led[2].k == "decay" and led[2].x == 10 and near(led[2].ep, 90) and near(led[2].gp, 45), "the decay in Mario's entries, with what was left")
assert(EP.DecayOf(EP.Week()) and EP.DecayOf(EP.Week()).o == ns.Me(), "who applied it")

-- next week, Ana's decay arrives first: mine is then "done", still one that week
STUB.serverSkew = 7 * 86400
local week = EP.Week()
STUB.Receive("LVLM2", C.Encode("le", STUB.Rec{ id = EP.OperationId("decay:" .. week, "*"), k = "decay", x = 10, r = "Ana" }), "GUILD", "Ana-Testrealm")
ok, why = EP.ApplyDecay()
assert(not ok and why == "done" and decays() == 2, "Ana's counts for the week")
assert(near(select(1, EP.Of("Mario")), 90), "100 less 10%")
-- 0% means no decay
EP.SetRules({ decay = 0 })
STUB.serverSkew = 14 * 86400
ok, why = EP.ApplyDecay()
assert(not ok and why == "off", "a 0% decay is off")
EP.SetRules({ decay = 10 })

-- the reminder: only in EPGP
assert(not EP.DecayDue(), "not in EPGP: no reminder")
assert(LR.SetRules({ mode = "epgp" }))
assert(EP.DecayDue(), "EPGP, this week's decay missing: due")
STUB.lastPopup = nil
assert(EP.CheckDecay() and STUB.lastPopup == "LEVELMATES_EPGP_DECAY", "asked")
assert(not EP.CheckDecay(), "once a session for a week")
STUB.PressPopup(2)   -- later: nothing written, asked again next session
assert(EP.DecayDue() and decays() == 2, "later: still due")
EP.asked = nil   -- a new session
assert(EP.CheckDecay())
STUB.PressPopup(3)   -- not this week
assert(not EP.DecayDue() and decays() == 2, "silenced for this week on this client")
STUB.serverSkew = 21 * 86400
assert(EP.DecayDue() and EP.CheckDecay(), "the week after: asked again")
STUB.PressPopup(1)   -- apply
assert(not EP.DecayDue() and decays() == 3 and EP.DecayOf(EP.Week()), "applied from the reminder")
-- members are never asked and cannot apply
STUB.serverSkew = 28 * 86400
STUB.guildRoles.Tester = 4; STUB.iAmOfficer = false; R.InvalidateGuildRoster()
assert(not EP.DecayDue() and not EP.ApplyDecay(), "a member: no reminder, no decay")
print("ok")
```

- [ ] **Step 2: Run test to verify it fails**

Run: `node tools/run-lua-test.mjs LevelMates tests/epgp_decay.test.lua`
Expected: FAIL with `attempt to call field 'Week' (a nil value)`.

- [ ] **Step 3: Implement — append to `LevelMates/Epgp.lua`**

```lua

------------------------------------------------------------------ the decay
EP.RESET_HOUR = 7   -- EU's weekly reset, UTC
-- The week a moment falls in: weeks start on the rules' weekday at 07:00 UTC. The epoch (1/1/1970) was a
-- Thursday, weekday 5 (1 Sunday … 7 Saturday).
function EP.Week(t)
	t = t or GetServerTime()
	local start = ((EP.Rules().weekday - 5) % 7) * 86400 + EP.RESET_HOUR * 3600
	return math.floor((t - start) / 604800)
end
local function decayId(week) return EP.OperationId("decay:" .. week, "*") end
-- The decay record of a week, or nil.
function EP.DecayOf(week) return S.Get("le", decayId(week)) end
-- This week's decay (an officer's click). Returns the id, or false and why ("officer", "off", "done", "bad").
function EP.ApplyDecay()
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false, "officer" end
	local rules = EP.Rules()
	if rules.decay <= 0 then return false, "off" end
	local id = decayId(EP.Week())
	if S.Store("le")[id] then return false, "done" end
	if not S.Put("le", id, { k = "decay", x = rules.decay, r = string.format(L.EPGP_DECAY_REASON, rules.decay) }) then return false, "bad" end
	return id
end
-- Is the reminder due: an officer, in EPGP, a decay above 0, nobody applied this week's, not silenced here for it.
-- Returns true and the week.
function EP.DecayDue()
	local rules = EP.Rules()
	if not (rules.on and rules.decay > 0 and officer(me())) then return false end
	local week = EP.Week()
	if S.Store("le")[decayId(week)] or (ns.char and ns.char.epgpSkip == week) then return false end
	return true, week
end
-- The reminder, once a session for a week: Apply, Later (asked again next session), Not this week.
EP.asked = nil
function EP.CheckDecay()
	local due, week = EP.DecayDue()
	if not due or EP.asked == week then return false end
	EP.asked = week
	StaticPopupDialogs["LEVELMATES_EPGP_DECAY"] = StaticPopupDialogs["LEVELMATES_EPGP_DECAY"] or {
		text = L.EPGP_DECAY_ASK, button1 = L.EPGP_DECAY_APPLY, button2 = L.EPGP_DECAY_LATER, button3 = L.EPGP_DECAY_SKIP,
		timeout = 0, whileDead = true, hideOnEscape = true,
		OnAccept = function() if EP.ApplyDecay() then ns.Say(L.EPGP_DECAY_DONE, EP.Rules().decay) end end,
		OnCancel = function() end,
		OnAlt = function(_, data) if ns.char then ns.char.epgpSkip = data end end,
	}
	StaticPopup_Show("LEVELMATES_EPGP_DECAY", tostring(EP.Rules().decay), nil, week)
	return true
end
ns.On("LM_WORLD", function()
	ns.Every("epgpDecay", 3600, EP.CheckDecay)   -- a reset passing while playing
	C_Timer.After(10, EP.CheckDecay)
end)
```

- [ ] **Step 4: Add the strings**

Append to `LevelMates/Locales/enUS.lua`:

```lua
L.EPGP_DECAY_REASON = "Weekly decay of %d%%"
L.EPGP_DECAY_ASK = "This week's EPGP decay (%s%%) has not been applied. Apply it now?"
L.EPGP_DECAY_APPLY = "Apply"; L.EPGP_DECAY_LATER = "Later"; L.EPGP_DECAY_SKIP = "Not this week"
L.EPGP_DECAY_DONE = "Decay of %d%% applied."
```

Append to `LevelMates/Locales/esES.lua`:

```lua
L.EPGP_DECAY_REASON = "Bajada semanal del %d%%"
L.EPGP_DECAY_ASK = "La bajada semanal de EPGP (%s%%) de esta semana está sin aplicar. ¿La aplicas ahora?"
L.EPGP_DECAY_APPLY = "Aplicar"; L.EPGP_DECAY_LATER = "Más tarde"; L.EPGP_DECAY_SKIP = "Esta semana no"
L.EPGP_DECAY_DONE = "Bajada del %d%% aplicada."
```

- [ ] **Step 5: Run the tests**

Run: `node tools/run-lua-test.mjs LevelMates tests/epgp_decay.test.lua`
Expected: `ok tests/epgp_decay.test.lua`
Run: `for t in tests/epgp_*.test.lua; do node tools/run-lua-test.mjs LevelMates $t || break; done`
Expected: four `ok` lines.

- [ ] **Step 6: Commit**

```bash
git add LevelMates/Epgp.lua LevelMates/Locales/enUS.lua LevelMates/Locales/esES.lua tests/epgp_decay.test.lua
git commit -m "feat(epgp): the weekly decay, one a week, and the officers' reminder"
```

---

### Task 5: Summary, `/lm botinmodo epgp`, automatic EP, tooltip, Discord text

**Files:**
- Modify: `LevelMates/LootRaid.lua` (RulesSummary, awardOnce/retryAwards/applyDelegation, `botinmodo`)
- Modify: `LevelMates/Epgp.lua` (append)
- Modify: `LevelMates/Locales/enUS.lua`, `esES.lua` (append; replace `LOOT_MODE_HELP`)
- Test: `tests/epgp_mode.test.lua`

- [ ] **Step 1: Write the failing test**

Create `tests/epgp_mode.test.lua`:

```lua
-- EPGP as a mode (spec 2026-12-06): the rules' summary says it in sentences; /lm botinmodo epgp; the raid
-- leader's automatic boss and attendance points go to EP, not DKP (decision: the same points the rules give);
-- an item's tooltip says its GP in EPGP; the standings as text for Discord
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Mario = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local EP, LT, LR, R, L = ns.Epgp, ns.Loot, ns.LootRaid, ns.Roster, ns.L
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
-- the slash command
SlashCmdList.LEVELMATES("botinmodo epgp")
assert(LR.Rules().mode == "epgp", "/lm botinmodo epgp")
assert(LR.SetRules({ boss = 10, att = 5 }), "10 a boss, 5 attendance")
local text = LR.RulesSummary()
assert(text:find(string.format(L.LOOT_RULE_MODE, L.LC_MODE_epgp), 1, true) and text:find(string.format(L.EPGP_RULE_TEXT, 10, L.EPGP_DAY_4, 100, 50), 1, true), "the summary: " .. text)
EP.SetRules({ decay = 0, minEP = 30 })
text = LR.RulesSummary()
assert(text:find(string.format(L.EPGP_RULE_NODECAY, 100, 50), 1, true) and text:find(string.format(L.EPGP_RULE_MINEP, 30), 1, true), "no decay, a minimum: " .. text)
EP.SetRules({ decay = 10, minEP = 0 })
-- a boss kill as raid leader inside: EP, no DKP; closing the raid: attendance EP
STUB.inInstance = true; STUB.instanceName = "Núcleo de Magma"; STUB.groupSize = 3
IsInGroup = function() return true end; IsInRaid = function() return true end
UnitIsGroupLeader = function(unit) return unit == "player" end
STUB.units.raid1 = { name = "Tester" }; STUB.units.raid2 = { name = "Mario" }; STUB.units.raid3 = { name = "Luis" }
STUB.Fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)
assert(select(1, EP.Of("Mario")) == 10 and select(1, EP.Of("Luis")) == 10 and LT.Balance("Mario") == 0, "boss EP, no DKP: " .. select(1, EP.Of("Mario")))
assert(EP.Ledger("Mario")[1].k == "ep" and EP.Ledger("Mario")[1].r == "Lucifron", "the entry names the boss")
LR.Stop()
assert(select(1, EP.Of("Mario")) == 15 and LT.Balance("Mario") == 0, "attendance EP on closing")
-- the tooltip, only in EPGP
GameTooltip.lines = {}
STUB.TooltipPost(Enum.TooltipDataType.Item, GameTooltip, { id = 9101 })
assert(table.concat(GameTooltip.lines, "\n"):find(string.format(L.EPGP_TOOLTIP, 56, 28), 1, true), "the tooltip says the GP: " .. table.concat(GameTooltip.lines, " | "))
LR.SetRules({ mode = "dkp" })
GameTooltip.lines = {}
STUB.TooltipPost(Enum.TooltipDataType.Item, GameTooltip, { id = 9101 })
assert(not table.concat(GameTooltip.lines, "\n"):find("GP", 1, true), "not in DKP")
-- Discord text
local copy = EP.StandingsText()
assert(copy:find(string.format(L.EPGP_COPY_LINE, "Mario", "15.0", "0.0", "0.15"), 1, true) and not copy:find("|", 1, true), "the text: " .. copy)
print("ok")
```

- [ ] **Step 2: Run test to verify it fails**

Run: `node tools/run-lua-test.mjs LevelMates tests/epgp_mode.test.lua`
Expected: FAIL (the summary assertion, or `botinmodo` refusing `epgp`).

- [ ] **Step 3: Rules text, tooltip and Discord text — append to `LevelMates/Epgp.lua`**

```lua

------------------------------------------------------------------ words
-- The EPGP rules in sentences, for the rules' summary.
function EP.RulesText()
	local r = EP.Rules()
	local out = { r.decay > 0 and string.format(L.EPGP_RULE_TEXT, r.decay, L["EPGP_DAY_" .. r.weekday], r.baseGP, r.osPct) or string.format(L.EPGP_RULE_NODECAY, r.baseGP, r.osPct) }
	if r.minEP > 0 then out[#out + 1] = string.format(L.EPGP_RULE_MINEP, r.minEP) end
	return table.concat(out, "\n")
end
-- The standings as plain text for Discord: one line each.
function EP.StandingsText()
	local lines = { string.format(L.EPGP_COPY_TITLE, date("%d/%m/%Y")) }
	for _, s in ipairs(EP.Standings()) do lines[#lines + 1] = string.format(L.EPGP_COPY_LINE, s.name, EP.Fmt(s.ep), EP.Fmt(s.gp), EP.FmtPR(s.pr)) end
	if #lines == 1 then lines[2] = L.LOOT_EMPTY end
	return table.concat(lines, "\n")
end
-- Item tooltips anywhere in the game, in EPGP: the item's GP and what an off-spec win pays.
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
		if not ns.db or (tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip) or type(data) ~= "table" or not data.id then return end
		if not EP.Rules().on then return end
		local p = EP.Price(data.id)
		if p then tooltip:AddLine(string.format(L.EPGP_TOOLTIP, p, EP.CostFor(data.id, "os")), 1, 0.82, 0) end
	end)
end
```

- [ ] **Step 4: The summary and the slash command in `LevelMates/LootRaid.lua`**

In `LR.RulesSummary`, replace:

```lua
	elseif r.mode == "dkp" then out[#out + 1] = string.format(L.LOOT_RULE_MINBID, r.minBid) end
```

with:

```lua
	elseif r.mode == "dkp" then out[#out + 1] = string.format(L.LOOT_RULE_MINBID, r.minBid)
	elseif r.mode == "epgp" then out[#out + 1] = ns.Epgp.RulesText() end
```

In the `botinmodo` slash command, replace:

```lua
	if m ~= "council" and m ~= "dkp" and m ~= "roll" then ns.Chat(L.LOOT_MODE_HELP, LR.Rules().mode); return end
```

with:

```lua
	if m ~= "council" and m ~= "dkp" and m ~= "roll" and m ~= "epgp" then ns.Chat(L.LOOT_MODE_HELP, LR.Rules().mode); return end
```

and the comment above it `-- /lm botinmodo council|dkp|roll: how the live session asks.` becomes `-- /lm botinmodo council|dkp|roll|epgp: how the live session asks.`

- [ ] **Step 5: Automatic points to EP in `LevelMates/LootRaid.lua`**

In `applyDelegation`, replace:

```lua
	if LT.PostAll(names, f.p, kind, f.r, { raid = f.g, operation = operation }) ~= #names then return false end
```

with:

```lua
	local posted
	if LR.Rules().mode == "epgp" then posted = ns.Epgp.PostAll(names, f.p, 0, "ep", f.r, { raid = f.g, operation = operation })
	else posted = LT.PostAll(names, f.p, kind, f.r, { raid = f.g, operation = operation }) end
	if posted ~= #names then return false end
```

In `retryAwards`, replace:

```lua
				local posted = LT.PostAll(award.names, award.points, award.kind, award.reason,
					{ raid = award.raid, operation = operation })
```

with:

```lua
				local posted
				if award.ledger == "ep" then   -- decided at the kill: a mode changed later does not move it
					posted = ns.Epgp.PostAll(award.names, award.points, 0, "ep", award.reason, { raid = award.raid, operation = operation })
				else
					posted = LT.PostAll(award.names, award.points, award.kind, award.reason, { raid = award.raid, operation = operation })
				end
```

In `awardOnce`, replace:

```lua
	pending[operation] = pending[operation] or {
		guild = ns.GuildKey(), raid = raidId, boss = boss, names = names, points = points, kind = kind, reason = reason,
	}
```

with:

```lua
	pending[operation] = pending[operation] or {
		guild = ns.GuildKey(), raid = raidId, boss = boss, names = names, points = points, kind = kind, reason = reason,
		ledger = LR.Rules().mode == "epgp" and "ep" or nil,
	}
```

- [ ] **Step 6: Add the strings**

In `LevelMates/Locales/enUS.lua`, replace the line `L.LOOT_MODE_HELP = "Hand-out mode: %s. Type /lm botinmodo council, dkp or roll."` with:

```lua
L.LOOT_MODE_HELP = "Hand-out mode: %s. Type /lm botinmodo council, dkp, roll or epgp."
```

and append:

```lua
L.EPGP_RULE_TEXT = "EPGP: -%d%% every %s, base GP %d, an off-spec win pays %d%%."
L.EPGP_RULE_NODECAY = "EPGP with no weekly decay, base GP %d, an off-spec win pays %d%%."
L.EPGP_RULE_MINEP = "Priority needs at least %d EP."
L.EPGP_DAY_1 = "Sunday"; L.EPGP_DAY_2 = "Monday"; L.EPGP_DAY_3 = "Tuesday"; L.EPGP_DAY_4 = "Wednesday"; L.EPGP_DAY_5 = "Thursday"; L.EPGP_DAY_6 = "Friday"; L.EPGP_DAY_7 = "Saturday"
L.EPGP_TOOLTIP = "EPGP: %d GP (off-spec %d)"
L.EPGP_COPY_TITLE = "Guild EPGP · %s"; L.EPGP_COPY_LINE = "%s: EP %s · GP %s · PR %s"
```

In `LevelMates/Locales/esES.lua`, replace the line `L.LOOT_MODE_HELP = "Modo de reparto: %s. Escribe /lm botinmodo council, dkp o roll."` with:

```lua
L.LOOT_MODE_HELP = "Modo de reparto: %s. Escribe /lm botinmodo council, dkp, roll o epgp."
```

and append:

```lua
L.EPGP_RULE_TEXT = "EPGP: -%d%% cada %s, GP base %d, el secundario paga el %d%%."
L.EPGP_RULE_NODECAY = "EPGP sin bajada semanal, GP base %d, el secundario paga el %d%%."
L.EPGP_RULE_MINEP = "Para tener prioridad hacen falta %d EP."
L.EPGP_DAY_1 = "domingo"; L.EPGP_DAY_2 = "lunes"; L.EPGP_DAY_3 = "martes"; L.EPGP_DAY_4 = "miércoles"; L.EPGP_DAY_5 = "jueves"; L.EPGP_DAY_6 = "viernes"; L.EPGP_DAY_7 = "sábado"
L.EPGP_TOOLTIP = "EPGP: %d GP (secundario %d)"
L.EPGP_COPY_TITLE = "EPGP de la hermandad · %s"; L.EPGP_COPY_LINE = "%s: EP %s · GP %s · PR %s"
```

- [ ] **Step 7: Run the tests**

Run: `node tools/run-lua-test.mjs LevelMates tests/epgp_mode.test.lua`
Expected: `ok tests/epgp_mode.test.lua`
Run: `for t in tests/loot_*.test.lua tests/epgp_*.test.lua; do node tools/run-lua-test.mjs LevelMates $t || break; done && node tests/dkp_failover.net.mjs`
Expected: every line `ok …`.

- [ ] **Step 8: Commit**

```bash
git add LevelMates/Epgp.lua LevelMates/LootRaid.lua LevelMates/Locales/enUS.lua LevelMates/Locales/esES.lua tests/epgp_mode.test.lua
git commit -m "feat(epgp): the mode's summary and command, boss and attendance EP, tooltip, Discord text"
```

---

### Task 6: Awards charge GP; cancels and corrections refund from the book that charged

**Files:**
- Modify: `LevelMates/Loot.lua` (`LT.Award`, `LT.Cancel`, `LT.Correct`, new `LT.RefundAny`)
- Test: `tests/epgp_award.test.lua`

- [ ] **Step 1: Write the failing test**

Create `tests/epgp_award.test.lua`:

```lua
-- Awards in EPGP (spec 2026-12-06, decision 7): an award's cost is a GP entry (no balance needed), the award
-- points to it; a correction moves the GP to the new receiver in EPGP even if the mode changed since; a cancel
-- gives it back; in DKP awards still spend DKP
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local EP, LT, LR, R, S = ns.Epgp, ns.Loot, ns.LootRaid, ns.Roster, ns.Sync
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"
assert(LR.SetRules({ mode = "epgp" }))
local aw = LT.Award(9101, "Luis", { cost = 56, proof = "manual", response = "main", raid = "r1" })
assert(aw and select(2, EP.Of("Luis")) == 56 and LT.Balance("Luis") == 0, "56 GP, no DKP")
local h = LT.History()[1]
assert(h.c == 56 and EP.IsEntry(h.k), "the award points to its GP entry")
local d = S.Get("le", h.k).d
assert(d.k == "gp" and d.gp == 56 and d.i == 9101 and d.s == "main" and d.g == "r1" and d.r == "Mandoble", "the entry: item, answer, raid, the item's name")
-- no cost: no entry
local free = LT.Award(9101, "Mario", { proof = "manual" })
assert(free and not LT.History()[1].k and select(2, EP.Of("Mario")) == 0, "free: nothing charged")
-- a correction after switching to DKP still moves GP, not DKP
assert(LR.SetRules({ mode = "dkp" }))
local aw2 = LT.Correct(aw, "Mario", "era de Mario")
assert(aw2 and select(2, EP.Of("Luis")) == 0 and select(2, EP.Of("Mario")) == 56 and LT.Balance("Mario") == 0, "GP moved to Mario: " .. select(2, EP.Of("Mario")))
-- a cancel gives it back
assert(LT.Cancel(aw2, "nadie") and select(2, EP.Of("Mario")) == 0, "cancelled, GP back")
-- DKP awards spend DKP, as before
LT.Post("Ana", 20, "adj", "inicio")
local aw3 = LT.Award(9101, "Ana", { cost = 5, proof = "manual" })
assert(aw3 and LT.Balance("Ana") == 15 and select(2, EP.Of("Ana")) == 0, "DKP spend")
assert(LT.Cancel(aw3, "x") and LT.Balance("Ana") == 20, "DKP refund")
print("ok")
```

- [ ] **Step 2: Run test to verify it fails**

Run: `node tools/run-lua-test.mjs LevelMates tests/epgp_award.test.lua`
Expected: FAIL at `"56 GP, no DKP"` (the cost went to the DKP book and was refused as too low).

- [ ] **Step 3: Implement in `LevelMates/Loot.lua`**

Replace the whole `LT.Award` function (from `-- An item to someone (a click of the master looter or an officer).` to its `end`) with:

```lua
-- An item to someone (a click of the master looter or an officer). opts: boss, enc, proof, cost, raid, reason,
-- response (main or os, EPGP), ledger ("dkp" or "ep"; by default the mode's: EPGP charges GP). A DKP cost is a
-- spend entry first: too expensive, nothing happens. An EPGP cost is a GP entry: no balance needed.
function LT.Award(itemId, to, opts)
	if not officer(me()) then ns.Say(L.LOOT_NOT_OFFICER); return false, "officer" end
	opts = opts or {}
	itemId = tonumber(itemId)
	if not (itemId and to and to ~= "") then return false, "bad" end
	local ledger = opts.ledger or (ns.LootRaid and ns.LootRaid.Rules().mode == "epgp" and "ep") or "dkp"
	local entry
	if (opts.cost or 0) > 0 then
		local name = ns.ItemInfo(itemId) or ("#" .. itemId)
		if ledger == "ep" then
			entry = ns.Epgp.Post(to, 0, opts.cost, "gp", name, { item = itemId, raid = opts.raid, response = opts.response })
			if not entry then return false, "bad" end
		else
			entry = LT.Post(to, -opts.cost, "spend", name, { item = itemId, raid = opts.raid })
			if not entry then return false, "low" end
		end
	end
	local id = newId("a")
	if not put(id, { i = itemId, to = to, b = opts.boss, en = opts.enc, s = "aw", pf = opts.proof or "manual", c = opts.cost or 0, g = opts.raid, f = opts.ref, k = entry, at = time() }) then return false, "bad" end
	return id
end
-- An award's cost back, from whichever book charged it (an lk entry, or an le one in EPGP).
function LT.RefundAny(entryId, reason)
	if S.Get("lk", entryId) then return LT.Refund(entryId, reason) end
	if ns.Epgp and ns.Epgp.IsEntry(entryId) then return ns.Epgp.Refund(entryId, reason) end
	return false, "bad"
end
```

Replace `LT.Cancel` and `LT.Correct` with:

```lua
-- Cancelled: the cost comes back.
function LT.Cancel(id, reason)
	local d = award(id)
	if not d or not move(id, "x", { r = reason }) then return false end
	if d.k then LT.RefundAny(d.k, reason) end
	return true
end
-- Corrected: the old one marked, a new award to someone else that points back; the cost moves with it, in the
-- book that charged it (a correction in DKP mode of an EPGP award still moves GP).
function LT.Correct(id, newTo, reason)
	local d = award(id)
	if not d or not LT.NEXT[d.s].c then return false end
	local ledger = d.k and (ns.Epgp and ns.Epgp.IsEntry(d.k) and "ep" or "dkp") or nil
	local n = LT.Award(d.i, newTo, { boss = d.b, enc = d.en, proof = "manual", cost = d.c, raid = d.g, ref = id, reason = reason, ledger = ledger })
	if not n then return false end
	move(id, "c", { r = reason })
	if d.k then LT.RefundAny(d.k, reason) end
	return n
end
```

- [ ] **Step 4: Run the tests**

Run: `node tools/run-lua-test.mjs LevelMates tests/epgp_award.test.lua`
Expected: `ok tests/epgp_award.test.lua`
Run: `for t in tests/loot_*.test.lua tests/board_loot.test.lua tests/bounty_*.test.lua; do node tools/run-lua-test.mjs LevelMates $t || break; done`
Expected: every line `ok …` (DKP awards, refunds and bounties unchanged).

- [ ] **Step 5: Commit**

```bash
git add LevelMates/Loot.lua tests/epgp_award.test.lua
git commit -m "feat(epgp): an award's cost is GP in EPGP; cancels and corrections refund from the book that charged"
```

---

### Task 7: The live session in EPGP — card, master's window, Give

**Files:**
- Modify: `LevelMates/LootSession.lua` (schema `ls`, `LS.MODES`, `LS.EpgpRankOf`, `LS.Word`, `LS.WordsOf`)
- Modify: `LevelMates/LootCard.lua` (`LC.Refresh`)
- Modify: `LevelMates/LootWindow.lua` (`LW.Refresh`, `LW.Give`)
- Modify: `LevelMates/LootRaid.lua` (`LR.NextCost`, `onSlotCleared`)
- Modify: `LevelMates/Locales/enUS.lua`, `esES.lua` (append)
- Test: `tests/epgp_session.test.lua`

- [ ] **Step 1: Write the failing test**

Create `tests/epgp_session.test.lua`:

```lua
-- The live session in EPGP (spec 2026-12-06, decision 2 and Pantallas): the session announces epgp; candidates
-- see "Principal (N GP)", "Secundario (N GP)" and "Pasa"; the master's window puts main first by PR, then
-- off-spec by PR, the silent, passes last; shows PR; the cost comes from each answer and a typed one stays; Give
-- needs no DKP balance and charges GP with the answer
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local EP, LT, LW, LS, LC, LR, C, L, R, S = ns.Epgp, ns.Loot, ns.LootWindow, ns.LootSession, ns.LootCard, ns.LootRaid, ns.Comm, ns.L, ns.Roster, ns.Sync
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
STUB.items[9102] = "|cffa335ee|Hitem:9102::::::::60:::::::|h[Casco]|h|r"; STUB.itemInfo[9102] = { q = 4, il = 66, loc = "INVTYPE_HEAD" }
local function sentAfter(n, kind, chatType) local out = {}; for i = n + 1, #STUB.sent do local k, f = C.Decode(STUB.sent[i].msg); if k == kind and (not chatType or STUB.sent[i].chatType == chatType) then f._to = STUB.sent[i].target; out[#out + 1] = f end end; return out end
local function shown() local out = {}; for _, r in ipairs(LW.rows) do if r:IsShown() then out[#out + 1] = r end end; return out end
C_PartyInfo = { GetLootMethod = function() return 2 end }; Enum.LootMethod = { Master = 2 }
STUB.inInstance = true; STUB.groupSize = 3
IsInGroup = function() return true end; IsInRaid = function() return false end
STUB.units.party1 = { name = "Mario" }; STUB.units.party2 = { name = "Luis" }
local corpse = { 9101, 9102 }
GetNumLootItems = function() return #corpse end
GetLootSlotLink = function(i) return STUB.items[corpse[i]] end
GetLootSlotInfo = function() return 134400, "x", 1, 0, 4 end
GetMasterLootCandidate = nil; GiveMasterLoot = nil   -- no master loot list here: Give records the award by hand
EP.Post("Mario", 100, 0, "ep", "inicio")           -- PR 1.00
EP.Post("Luis", 100, 50, "adj", "inicio")          -- PR 0.67
assert(LR.SetRules({ mode = "epgp" }))

-- the master's side
local n = #STUB.sent
STUB.Fire("LOOT_OPENED")
local sid = LS.session.id
local ls = sentAfter(n, "ls", "PARTY")
assert(LS.session.mode == "epgp" and #ls >= 1 and ls[#ls].m == "epgp", "an EPGP session announced")
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9101, r = "os" }), "WHISPER", "Mario-Testrealm")
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9101, r = "main" }), "WHISPER", "Luis-Testrealm")
STUB.Receive("LVLM2", C.Encode("lb", { s = sid, i = 9102, r = "main" }), "WHISPER", "Mario-Testrealm")
LW.Select(1)
local rows = shown()
assert(rows[1].candidate.name == "Luis" and rows[2].candidate.name == "Mario" and rows[3].candidate.name == "Tester", "main first even with a lower PR, then off-spec, then the silent: " .. rows[1].candidate.name)
assert(rows[1].points.text == "0.67" and rows[2].points.text == "1.00" and LW.head.text == L.LW_HEAD_EPGP, "PR shown: " .. tostring(rows[1].points.text))
assert(rows[1].cost:GetText() == "56" and rows[2].cost:GetText() == "28", "the cost from each answer")
assert(rows[2].resp.text == L.EPGP_R_os and rows[1].resp.text == L.EPGP_R_main, "the answers in EPGP words: " .. tostring(rows[2].resp.text))
-- Give to Luis: the award and its GP
assert(LW.Give(rows[1]), "given")
local _, gp = EP.Of("Luis")
assert(gp == 106 and LT.Balance("Luis") == 0, "56 GP charged in the EPGP book: " .. gp)
local a = LT.History()[1]
assert(a.to == "Luis" and a.c == 56 and EP.IsEntry(a.k) and S.Get("le", a.k).d.s == "main" and S.Get("le", a.k).d.i == 9101, "the award and its entry")
-- the helmet: the master types a cost; a refresh keeps it; Give charges it
rows = shown()
assert(rows[1].candidate.name == "Mario" and rows[1].cost:GetText() == "28", "the helmet, Mario's main")
rows[1].cost:SetText("10")
LW.Refresh()
assert(shown()[1].cost:GetText() == "10", "a typed cost stays")
assert(LW.Give(shown()[1]) and select(2, EP.Of("Mario")) == 10, "10 GP charged")
LS.Close(); STUB.Fire("LOOT_CLOSED")

-- the candidate's side
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna1", m = "epgp", i = "9101", t = 0 }), "PARTY", "Ana-Testrealm")
local card = LC.Rows()[1]
assert(card.main:IsShown() and card.os:IsShown() and card.pass:IsShown() and not card.bid:IsShown() and not card.minor:IsShown() and not card.bis:IsShown() and not card.tm:IsShown(), "principal, secundario, pasa")
assert(card.main:GetText() == string.format(L.EPGP_BTN_MAIN, 56) and card.os:GetText() == string.format(L.EPGP_BTN_OS, 28), "the prices on the buttons: " .. tostring(card.main:GetText()))
assert(LC.from.text:find(L.LC_MODE_epgp, 1, true), "the card says EPGP")
n = #STUB.sent
card.os.scripts.OnClick(card.os)
local lb = sentAfter(n, "lb", "WHISPER")
assert(#lb == 1 and lb[1].r == "os" and lb[1]._to == "Ana", "off-spec whispered")
assert(LC.Rows()[1].status.text:find(L.EPGP_R_os, 1, true), "the card says secundario: " .. tostring(LC.Rows()[1].status.text))
STUB.Receive("LVLM2", C.Encode("lc", { s = "sAna1" }), "PARTY", "Ana-Testrealm")
-- back to council: the buttons are the council's again
STUB.Receive("LVLM2", C.Encode("ls", { s = "sAna2", m = "council", i = "9101", t = 0 }), "PARTY", "Ana-Testrealm")
card = LC.Rows()[1]
assert(card.main:GetText() == L.LC_MAIN and card.os:GetText() == L.LC_OS, "council words restored")
print("ok")
```

- [ ] **Step 2: Run test to verify it fails**

Run: `node tools/run-lua-test.mjs LevelMates tests/epgp_session.test.lua`
Expected: FAIL at `"an EPGP session announced"` (the `ls` schema refuses `epgp`, nothing is sent).

- [ ] **Step 3: Session protocol and words in `LevelMates/LootSession.lua`**

Replace:

```lua
LS.MODES = { council = true, dkp = true, roll = true }

C.SCHEMA.ls = { s = C.V.word(16), m = C.V.oneOf("council", "dkp", "roll"), i = C.V.idlist(80), b = C.V.int(0, 100000), t = C.V.int(0, 600) }; C.REQUIRED.ls = { "s", "m", "i" }
```

with:

```lua
LS.MODES = { council = true, dkp = true, roll = true, epgp = true }

-- m = "epgp" (spec 2026-12-06): an older client refuses the whole message and sees no card, so in EPGP the raid
-- needs this version
C.SCHEMA.ls = { s = C.V.word(16), m = C.V.oneOf("council", "dkp", "roll", "epgp"), i = C.V.idlist(80), b = C.V.int(0, 100000), t = C.V.int(0, 600) }; C.REQUIRED.ls = { "s", "m", "i" }
```

Replace the function `LS.WordsOf`:

```lua
function LS.WordsOf(r)
	if not r then return "" end
	local text
	if r.r == "bid" then text = string.format(L.LS_BID_OF, r.v or 0)
	elseif r.r == "roll" then text = string.format(L.LS_ROLL_OF, r.v or 0, r.m or 100)
	else text = L["LS_R_" .. r.r] or r.r end
```

with:

```lua
-- An answer's word: in EPGP, main and off-spec are "principal" and "secundario".
function LS.Word(r, mode)
	if mode == "epgp" and (r == "main" or r == "os") then return L["EPGP_R_" .. r] end
	return L["LS_R_" .. r] or r
end
-- EPGP's rank of an answer: main, off-spec, the silent, passes last (PR decides within each: LootWindow).
local EPGP_RANK = { main = 1, os = 2, pass = 9 }
function LS.EpgpRankOf(r)
	if not r then return LS.SILENT_RANK end
	return EPGP_RANK[r.r] or LS.SILENT_RANK
end
function LS.WordsOf(r, mode)
	if not r then return "" end
	local text
	if r.r == "bid" then text = string.format(L.LS_BID_OF, r.v or 0)
	elseif r.r == "roll" then text = string.format(L.LS_ROLL_OF, r.v or 0, r.m or 100)
	else text = LS.Word(r.r, mode) end
```

(`LS.EpgpRankOf` uses `LS.SILENT_RANK`, defined just above `LS.RankOf`; keep the new functions below that line.)

- [ ] **Step 4: The card in `LevelMates/LootCard.lua`**

In `LC.Refresh`, replace:

```lua
			for _, b in ipairs({ r.bis, r.main, r.minor, r.os, r.tm, r.pass, r.bid, r.roll100, r.roll50, r.roll25, r.withdraw }) do b:Hide() end
```

with:

```lua
			for _, b in ipairs({ r.bis, r.main, r.minor, r.os, r.tm, r.pass, r.bid, r.roll100, r.roll50, r.roll25, r.withdraw }) do b:Hide() end
			r.main:SetText(L.LC_MAIN); r.main:SetWidth(64); r.os:SetText(L.LC_OS); r.os:SetWidth(60)   -- EPGP puts prices on them
```

Replace:

```lua
			elseif mine then
				r.status:SetText(string.format(L.LC_SENT, mine.r == "roll" and string.format(L.LS_ROLL_OF, mine.v or 0, mine.m or 100) or L["LS_R_" .. mine.r] or mine.r))
```

with:

```lua
			elseif mine then
				r.status:SetText(string.format(L.LC_SENT, mine.r == "roll" and string.format(L.LS_ROLL_OF, mine.v or 0, mine.m or 100) or LS.Word(mine.r, o.mode)))
```

Replace this block (the chain loop sat before the buttons were shown, so it anchored the previous refresh's buttons; it now runs after them):

```lua
			-- the council buttons sit right of each other, only the ones on: re-anchor the chain
			local chain, prev = { r.tm, r.os, r.minor, r.main, r.bis }, r.pass
			for _, b in ipairs(chain) do if b:IsShown() then b:ClearAllPoints(); b:SetPoint("RIGHT", prev, "LEFT", -4, 0); prev = b end end
			if not given and mine and mine.r == "bid" and not refused then
				r.withdraw:Show()   -- a standing bid: take it back (a pass goes in its place)
			elseif not given then
				r.pass:Show()
				if o.mode == "dkp" then r.bidBox:Show(); r.bid:Show()
				elseif o.mode == "roll" then r.roll100:Show(); r.roll50:Show(); r.roll25:Show()
				else if rs.bis then r.bis:Show() end; if rs.main then r.main:Show() end; if rs.minor then r.minor:Show() end; if rs.os then r.os:Show() end; if rs.tm then r.tm:Show() end end
			end
```

with:

```lua
			if not given and mine and mine.r == "bid" and not refused then
				r.withdraw:Show()   -- a standing bid: take it back (a pass goes in its place)
			elseif not given then
				r.pass:Show()
				if o.mode == "dkp" then r.bidBox:Show(); r.bid:Show()
				elseif o.mode == "roll" then r.roll100:Show(); r.roll50:Show(); r.roll25:Show()
				elseif o.mode == "epgp" then   -- main and off-spec with what each costs (no price: the plain word)
					local main, os = ns.Epgp.CostFor(item, "main"), ns.Epgp.CostFor(item, "os")
					r.main:SetText(main and string.format(L.EPGP_BTN_MAIN, main) or L.EPGP_R_main); r.main:SetWidth(118); r.main:Show()
					r.os:SetText(os and string.format(L.EPGP_BTN_OS, os) or L.EPGP_R_os); r.os:SetWidth(118); r.os:Show()
				else if rs.bis then r.bis:Show() end; if rs.main then r.main:Show() end; if rs.minor then r.minor:Show() end; if rs.os then r.os:Show() end; if rs.tm then r.tm:Show() end end
			end
			-- the answer buttons sit right of each other, only the ones on: re-anchor the chain
			local chain, prev = { r.tm, r.os, r.minor, r.main, r.bis }, r.pass
			for _, b in ipairs(chain) do if b:IsShown() then b:ClearAllPoints(); b:SetPoint("RIGHT", prev, "LEFT", -4, 0); prev = b end end
```

- [ ] **Step 5: The cost carries the answer in `LevelMates/LootRaid.lua`**

Replace:

```lua
local nextCost = {}
function LR.NextCost(slot, cost) nextCost[slot] = cost end
```

with:

```lua
local nextCost, nextResponse = {}, {}
function LR.NextCost(slot, cost, response) nextCost[slot] = cost; nextResponse[slot] = response end
```

In `onSlotCleared`, replace:

```lua
	local cost = nextCost[slot]; nextCost[slot] = nil
	local id = LT.Award(s.id, ns.ShortName(to), { boss = boss and boss.name, enc = boss and boss.id, proof = "ml", cost = cost, raid = r and r.id })
```

with:

```lua
	local cost, response = nextCost[slot], nextResponse[slot]; nextCost[slot], nextResponse[slot] = nil, nil
	local id = LT.Award(s.id, ns.ShortName(to), { boss = boss and boss.name, enc = boss and boss.id, proof = "ml", cost = cost, raid = r and r.id, response = response })
```

- [ ] **Step 6: The master's window in `LevelMates/LootWindow.lua`**

In `LW.Refresh`, replace:

```lua
	if it and (LS.session or council) then   -- answered first, by what they said; the silent next; passes last
		table.sort(list, function(a, b)
			local ra, va = LS.RankOf(answerOf(a.name))
			local rb, vb = LS.RankOf(answerOf(b.name))
			if ra ~= rb then return ra < rb end
			if va ~= vb then return va > vb end
			return a.name < b.name
		end)
	end
```

with:

```lua
	local epgp = LS.session and LS.session.mode == "epgp"
	LW.head:SetText(epgp and L.LW_HEAD_EPGP or L.LW_HEAD)
	if it and epgp then   -- EPGP: main, off-spec, the silent, passes; PR within each (under the minimum EP last)
		local EP = ns.Epgp
		local function entry(name) local ep, gp, pr = EP.Of(name); return { name = name, ep = ep, gp = gp, pr = pr } end
		table.sort(list, function(a, b)
			local ra, rb = LS.EpgpRankOf(answerOf(a.name)), LS.EpgpRankOf(answerOf(b.name))
			if ra ~= rb then return ra < rb end
			return EP.Before(entry(a.name), entry(b.name))
		end)
	elseif it and (LS.session or council) then   -- answered first, by what they said; the silent next; passes last
		table.sort(list, function(a, b)
			local ra, va = LS.RankOf(answerOf(a.name))
			local rb, vb = LS.RankOf(answerOf(b.name))
			if ra ~= rb then return ra < rb end
			if va ~= vb then return va > vb end
			return a.name < b.name
		end)
	end
```

In the rows loop, replace:

```lua
			r.points:SetText(LT.Balance(c.name))
```

with:

```lua
			r.points:SetText(epgp and ns.Epgp.FmtPR(select(3, ns.Epgp.Of(c.name))) or LT.Balance(c.name))
```

and replace:

```lua
			r.resp:SetText(LS.WordsOf(answerOf(c.name)))
```

with:

```lua
			local answer = answerOf(c.name)
			r.resp:SetText(LS.WordsOf(answer, LS.session and LS.session.mode))
			if epgp then   -- the cost of this answer, unless the master typed another for this row
				local want = ns.Epgp.CostFor(it.id, answer and answer.r == "os" and "os" or "main")
				local text, key = want and tostring(want) or "", it.id .. ":" .. c.name
				if r.costKey ~= key or r.cost:GetText() == (r.autoCost or "") then r.cost:SetText(text) end
				r.costKey, r.autoCost = key, text
			end
```

Replace the start of `LW.Give`:

```lua
	local cost = tonumber(r.cost:GetText()) or 0
	if cost < 0 then cost = 0 end
	if cost > 0 and LT.Balance(c.name) < cost then ns.Say(L.LOOT_LOW, c.name, LT.Balance(c.name)); return false end
	if GiveMasterLoot and c.index then
		LR.NextCost(it.slot, cost)
```

with:

```lua
	local cost = tonumber(r.cost:GetText()) or 0
	if cost < 0 then cost = 0 end
	local LS = ns.LootSession
	local epgp = LS.session and LS.session.mode == "epgp"
	local answer = LS.session and LS.session.responses[it.id] and LS.session.responses[it.id][c.name]
	local response = epgp and (answer and answer.r == "os" and "os" or "main") or nil
	if not epgp and cost > 0 and LT.Balance(c.name) < cost then ns.Say(L.LOOT_LOW, c.name, LT.Balance(c.name)); return false end   -- GP needs no balance
	if GiveMasterLoot and c.index then
		LR.NextCost(it.slot, cost, response)
```

and replace, in the manual branch of `LW.Give`:

```lua
	local id = LT.Award(it.id, c.name, { cost = cost, boss = boss and boss.name, enc = boss and boss.id, proof = "manual", raid = raid and raid.id })
```

with:

```lua
	local id = LT.Award(it.id, c.name, { cost = cost, boss = boss and boss.name, enc = boss and boss.id, proof = "manual", raid = raid and raid.id, response = response })
```

- [ ] **Step 7: Add the strings**

Append to `LevelMates/Locales/enUS.lua`:

```lua
L.EPGP_R_main = "main"; L.EPGP_R_os = "off-spec"
L.EPGP_BTN_MAIN = "Main (%d GP)"; L.EPGP_BTN_OS = "Off-spec (%d GP)"
L.LW_HEAD_EPGP = "Candidate · PR · +1 · wish · wears · answer"
```

Append to `LevelMates/Locales/esES.lua`:

```lua
L.EPGP_R_main = "principal"; L.EPGP_R_os = "secundario"
L.EPGP_BTN_MAIN = "Principal (%d GP)"; L.EPGP_BTN_OS = "Secundario (%d GP)"
L.LW_HEAD_EPGP = "Candidato · PR · +1 · deseo · lleva · respuesta"
```

- [ ] **Step 8: Run the tests**

Run: `node tools/run-lua-test.mjs LevelMates tests/epgp_session.test.lua`
Expected: `ok tests/epgp_session.test.lua`
Run: `for t in tests/loot_*.test.lua tests/epgp_*.test.lua; do node tools/run-lua-test.mjs LevelMates $t || break; done`
Expected: every line `ok …` (the card's chain move must not break `loot_council`, `loot_live_polish`, `loot_window`).

- [ ] **Step 9: Commit**

```bash
git add LevelMates/LootSession.lua LevelMates/LootCard.lua LevelMates/LootWindow.lua LevelMates/LootRaid.lua LevelMates/Locales/enUS.lua LevelMates/Locales/esES.lua tests/epgp_session.test.lua
git commit -m "feat(epgp): the live session: priced buttons, PR order, cost from the answer, GP on Give"
```

---

### Task 8: Guild > Loot in EPGP — standings, entries, officer entries, copy, history

**Files:**
- Modify: `LevelMates/Board.lua` (headers ~line 1076, `LootVisible` ~2065, `FillLoot` ~2086, entry dialogs ~2129-2210, `OpenLootMenu` ~2247, copy button ~456, subtitle ~2687)
- Modify: `LevelMates/Locales/enUS.lua`, `esES.lua` (append)
- Test: `tests/epgp_board.test.lua`

- [ ] **Step 1: Write the failing test**

Create `tests/epgp_board.test.lua`:

```lua
-- Guild > Loot in EPGP (spec 2026-12-06, Pantallas): standings with EP · GP · PR by PR; someone's entries with the
-- decay and what was left; officers post EP or GP ("+10 ep bonus"), to one or to the whole group, and undo an
-- entry; the copy for Discord says EP, GP and PR; the history says GP for an EPGP award
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2, Mario = 4, Luis = 4 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local B, EP, LT, LR, L, R = ns.Board, ns.Epgp, ns.Loot, ns.LootRaid, ns.L, ns.Roster
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"
local entries
MenuUtil.CreateContextMenu = function(owner, fn)
	entries = {}
	local root = { CreateTitle = function() end, CreateRadio = function(_, text, isSel, setSel, data) entries[#entries + 1] = { text = text, cb = function() setSel(data) end } end, CreateButton = function(_, text, cb) entries[#entries + 1] = { text = text, cb = cb } end }
	fn(owner, root)
end
local function pick(text) for _, e in ipairs(entries or {}) do if e.text == text then return e end end end
local function shownRows() local out = {}; for _, r in ipairs(B.rows) do if r.button:IsShown() then out[#out + 1] = r end end; return out end
assert(LR.SetRules({ mode = "epgp" }))
EP.Post("Mario", 100, 0, "ep", "Lucifron"); EP.Post("Luis", 100, 0, "ep", "Lucifron")
LT.Award(9101, "Mario", { cost = 56, proof = "manual", response = "main" })
B.Toggle(); B.ShowTab("loot")
local rows = shownRows()
assert(#rows == 2 and rows[1].name.text == "Luis" and rows[1].level.text == "1.00" and rows[2].name.text == "Mario" and rows[2].level.text == "0.64", "by PR: " .. tostring(rows[1].name.text) .. " " .. tostring(rows[2].level.text))
assert(rows[2].zone.text == string.format(L.EPGP_EP_GP, "100.0", "56.0"), "EP and GP: " .. tostring(rows[2].zone.text))
assert(B.headText[2].text == L.COL_PR and B.headText[3].text == L.COL_EP_GP, "headers")
-- an officer's entry on Luis
rows[1].button.scripts.OnClick(rows[1].button, "LeftButton")
assert(pick(L.EPGP_MENU_ADD) and pick(L.EPGP_MENU_ADD_ALL), "the officer's menu")
pick(L.EPGP_MENU_ADD).cb()
assert(STUB.lastPopup == "LEVELMATES_EPGP_ENTRY", "the entry box")
STUB.lastDialog.EditBox:SetText("+10 ep puntual"); STUB.PressPopup(1)
assert(select(1, EP.Of("Luis")) == 110, "+10 EP")
assert(B.ParseEpgpEntry("-28 GP error") == 0 and select(2, B.ParseEpgpEntry("-28 GP error")) == -28 and select(3, B.ParseEpgpEntry("-28 GP error")) == "error", "GP parsed")
assert(B.ParseEpgpEntry("10 puntos") == nil and B.ParseEpgpEntry("+0 ep x") == nil and B.ParseEpgpEntry("5 ep") == nil, "bad lines refused")
-- to everyone in the group
STUB.groupSize = 2; IsInGroup = function() return true end; STUB.units.party1 = { name = "Mario" }
assert(B.PostEpgpAll(5, 0, "bonus") == 2 and select(1, EP.Of("Mario")) == 105 and select(1, EP.Of("Tester")) == 5, "everyone present")
-- someone's entries: newest first, with what was left
EP.ApplyDecay()
B.lootView, B.lootPerson = "ledger", "Mario"; B.lootPage = 1; B.Refresh()
rows = shownRows()
assert(rows[1].level.text == "-10%" and rows[1].group.text == L.EPGP_KIND_decay, "the decay on top: " .. tostring(rows[1].level.text))
assert(rows[2].level.text == "+5 EP" and rows[3].level.text == "+56 GP" and rows[3].zone.text:find(string.format(L.EPGP_AFTER, "100.0", "56.0"), 1, true), "entries: " .. tostring(rows[3].zone.text))
assert(B.subtitle.text:find("Mario", 1, true) and B.subtitle.text:find("94.5", 1, true), "whose, with EP after the decay: " .. tostring(B.subtitle.text))
-- undo an entry
rows[2].button.scripts.OnClick(rows[2].button, "LeftButton")
assert(pick(L.LOOT_MENU_REFUND), "undo offered")
pick(L.LOOT_MENU_REFUND).cb(); StaticPopupDialogs.LEVELMATES_CONFIRM.OnAccept(STUB.lastDialog)
assert(math.abs(select(1, EP.Of("Mario")) - 89.5) < 1e-9, "the +5 undone after the decay: 94.5 - 5")
rows = shownRows()
rows[1].button.scripts.OnClick(rows[1].button, "LeftButton")
assert(not pick(L.LOOT_MENU_REFUND), "a decay is not undone")
-- copy for Discord
B.lootView = "standings"; B.Refresh()
local copied
ns.DiscordCopy.OpenText = function(t) copied = t end
B.lootCopyButton.scripts.OnClick(B.lootCopyButton)
assert(copied == EP.StandingsText(), "the EPGP text")
-- the history says GP
B.lootView = "history"; B.Refresh()
rows = shownRows()
assert(rows[1].zone.text:find("56 " .. L.EPGP_GP, 1, true), "GP in the history: " .. tostring(rows[1].zone.text))
-- members: no entry menu
STUB.guildRoles.Tester = 4; STUB.iAmOfficer = false; R.InvalidateGuildRoster()
B.lootView = "standings"; B.Refresh()
rows = shownRows()
rows[1].button.scripts.OnClick(rows[1].button, "LeftButton")
assert(not pick(L.EPGP_MENU_ADD) and pick(L.LOOT_MENU_LEDGER), "members only look")
print("ok")
```

- [ ] **Step 2: Run test to verify it fails**

Run: `node tools/run-lua-test.mjs LevelMates tests/epgp_board.test.lua`
Expected: FAIL at `"by PR: …"` (the standings still list the DKP book).

- [ ] **Step 3: Headers — in `Board.lua`, the `if B.tab == "loot" then` header block**

Replace:

```lua
		elseif B.lootView == "ledger" then
			B.headText[1]:SetText(L.COL_WHEN); B.headText[2]:SetText(L.COL_POINTS); B.headText[3]:SetText(L.COL_REASON); B.headText[4]:SetText(L.COL_KIND); B.headText[5]:SetText(L.COL_BY)
		else
			B.headText[1]:SetText(L.COL_NAME); B.headText[2]:SetText(L.COL_POINTS); B.headText[3]:SetText(L.COL_EARNED_SPENT); B.headText[4]:SetText(""); B.headText[5]:SetText(L.COL_LAST)
		end
```

with:

```lua
		elseif B.lootView == "ledger" then
			B.headText[1]:SetText(L.COL_WHEN); B.headText[2]:SetText(B.LootEpgp() and L.COL_CHANGE or L.COL_POINTS); B.headText[3]:SetText(L.COL_REASON); B.headText[4]:SetText(L.COL_KIND); B.headText[5]:SetText(L.COL_BY)
		elseif B.LootEpgp() then
			B.headText[1]:SetText(L.COL_NAME); B.headText[2]:SetText(L.COL_PR); B.headText[3]:SetText(L.COL_EP_GP); B.headText[4]:SetText(""); B.headText[5]:SetText(L.COL_LAST)
		else
			B.headText[1]:SetText(L.COL_NAME); B.headText[2]:SetText(L.COL_POINTS); B.headText[3]:SetText(L.COL_EARNED_SPENT); B.headText[4]:SetText(""); B.headText[5]:SetText(L.COL_LAST)
		end
```

- [ ] **Step 4: The list — `LootVisible` and a mode helper**

Replace:

```lua
-- Guild > Loot: the standings, someone's entries, or the awards history (B.lootView).
local function LootVisible()
	local LT, out = ns.Loot, {}
	if B.lootView == "rules" then return out
	elseif B.lootView == "ledger" and B.lootPerson then
		for _, e in ipairs(LT.Ledger(B.lootPerson)) do out[#out + 1] = { entry = e } end
```

with:

```lua
-- Is Guild > Loot showing the EPGP book (the mode is EPGP)?
function B.LootEpgp() return ns.LootRaid.Rules().mode == "epgp" end
-- Guild > Loot: the standings, someone's entries, or the awards history (B.lootView); in EPGP, its own book.
local function LootVisible()
	local LT, out = ns.Loot, {}
	if B.lootView == "rules" then return out
	elseif B.lootView == "ledger" and B.lootPerson and B.LootEpgp() then
		for _, e in ipairs(ns.Epgp.Ledger(B.lootPerson)) do out[#out + 1] = { epentry = e } end
	elseif B.lootView == "ledger" and B.lootPerson then
		for _, e in ipairs(LT.Ledger(B.lootPerson)) do out[#out + 1] = { entry = e } end
```

and replace, at the end of `LootVisible`:

```lua
	else
		local q = (B.search or ""):lower()
		for _, s in ipairs(LT.Standings()) do if q == "" or s.name:lower():find(q, 1, true) then out[#out + 1] = { standing = s } end end
	end
```

with:

```lua
	else
		local q = (B.search or ""):lower()
		if B.LootEpgp() then
			for _, s in ipairs(ns.Epgp.Standings()) do if q == "" or s.name:lower():find(q, 1, true) then out[#out + 1] = { epgp = s } end end
		else
			for _, s in ipairs(LT.Standings()) do if q == "" or s.name:lower():find(q, 1, true) then out[#out + 1] = { standing = s } end end
		end
	end
```

- [ ] **Step 5: The rows — `FillLoot`**

In `FillLoot`, replace:

```lua
		elseif c and c.entry then
```

with:

```lua
		elseif c and c.epgp then
			local s, EP = c.epgp, ns.Epgp
			r.name:SetText(s.name); r.name:SetTextColor(ClassColor(R.mates[s.name] and R.mates[s.name].class))
			SetClassIcon(r.icon, R.mates[s.name] and R.mates[s.name].class)
			r.level:SetText(EP.FmtPR(s.pr)); r.level:SetTextColor(unpack(s.ep >= EP.Rules().minEP and { 1, 0.82, 0 } or { 0.6, 0.6, 0.6 }))   -- grey: under the minimum EP
			r.zone:SetText(string.format(L.EPGP_EP_GP, EP.Fmt(s.ep), EP.Fmt(s.gp))); r.zone:SetTextColor(0.8, 0.8, 0.8)
			r.group:SetText(""); r.xph:SetText(ago(s.last)); r.xph:SetTextColor(0.7, 0.7, 0.7)
			r.button:Show(); RowBg(r, i, false)
		elseif c and c.epentry then
			local e, EP = c.epentry, ns.Epgp
			r.name:SetText(ago(e.v)); r.name:SetTextColor(0.7, 0.7, 0.7)
			local change, up
			if e.k == "decay" then change, up = "-" .. e.x .. "%", false
			else
				local parts = {}
				if e.e then parts[#parts + 1] = (e.e > 0 and "+" or "") .. e.e .. " EP" end
				if e.p then parts[#parts + 1] = (e.p > 0 and "+" or "") .. e.p .. " GP" end
				change, up = table.concat(parts, " "), (e.e or 0) > 0 or (e.p or 0) < 0   -- green: good for the person
			end
			r.level:SetText(change); r.level:SetTextColor(unpack(up and { 0.4, 1, 0.4 } or { 1, 0.4, 0.4 }))
			r.zone:SetText((e.i and (ns.Recipes.Link(e.i) .. "  ·  ") or "") .. (e.r or "") .. string.format(L.EPGP_AFTER, EP.Fmt(e.ep), EP.Fmt(e.gp))); r.zone:SetTextColor(1, 1, 1)
			r.group:SetText(L["EPGP_KIND_" .. e.k] or e.k); r.group:SetTextColor(0.8, 0.8, 0.8)
			r.xph:SetText(e.by or ""); r.xph:SetTextColor(0.7, 0.7, 0.7)
			r.button:Show(); RowBg(r, i, false)
		elseif c and c.entry then
```

In the `c.award` branch, replace:

```lua
			r.zone:SetText(a.to .. (a.b and ("  ·  " .. a.b) or "") .. ((a.c or 0) > 0 and ("  ·  " .. a.c .. " " .. L.LOOT_PTS) or "")); r.zone:SetTextColor(0.9, 0.9, 0.9)
```

with:

```lua
			r.zone:SetText(a.to .. (a.b and ("  ·  " .. a.b) or "") .. ((a.c or 0) > 0 and ("  ·  " .. a.c .. " " .. (ns.Epgp.IsEntry(a.k) and L.EPGP_GP or L.LOOT_PTS)) or "")); r.zone:SetTextColor(0.9, 0.9, 0.9)
```

- [ ] **Step 6: Officer entries — after `B.AskLootEntryAll`'s `end` in `Board.lua`, add**

```lua
-- An officer's EPGP entry in one line: "+10 ep reason" or "-28 gp reason". Returns ep, gp, reason, or nil.
function B.ParseEpgpEntry(text)
	local n, axis, reason = strtrim(tostring(text or "")):match("^([%+%-]?%d+)%s*([EeGg][Pp])%s+(.+)$")
	n = tonumber(n)
	if not n or n == 0 or not reason or strtrim(reason) == "" then return nil end
	if axis:lower() == "ep" then return n, 0, strtrim(reason) end
	return 0, n, strtrim(reason)
end
local function epgpEntryDialog(which, prompt, post)
	StaticPopupDialogs[which] = StaticPopupDialogs[which] or {
		text = prompt, button1 = OKAY, button2 = CANCEL, hasEditBox = true, maxLetters = 90, timeout = 0, whileDead = true, hideOnEscape = true,
		OnAccept = function(self, data)
			local eb = self.GetEditBox and self:GetEditBox() or self.EditBox
			local ep, gp, reason = B.ParseEpgpEntry(eb and eb:GetText())
			if ep then post(data, ep, gp, reason) else ns.Say(L.EPGP_ADD_BAD) end
		end,
		EditBoxOnEnterPressed = function(self)
			local dialog = self:GetParent()
			local ep, gp, reason = B.ParseEpgpEntry(self:GetText())
			if ep then post(dialog.data, ep, gp, reason) else ns.Say(L.EPGP_ADD_BAD) end
			dialog:Hide()
		end,
	}
end
function B.AskEpgpEntry(name)
	epgpEntryDialog("LEVELMATES_EPGP_ENTRY", L.EPGP_ADD_PROMPT, function(who, ep, gp, reason) ns.Epgp.Post(who, ep, gp, "adj", reason) end)
	StaticPopup_Show("LEVELMATES_EPGP_ENTRY", name, nil, name)
end
-- The same EPGP entry to everyone of tonight's raid (or my group, without one).
function B.PostEpgpAll(ep, gp, reason)
	local names = {}
	local raid = ns.LootRaid.raid
	if raid and raid.present and next(raid.present) then for n in pairs(raid.present) do names[#names + 1] = n end
	else for _, n in ipairs(ns.LootRaid.GroupNames()) do names[#names + 1] = n end end
	table.sort(names)
	return ns.Epgp.PostAll(names, ep, gp, "adj", reason)
end
function B.AskEpgpEntryAll()
	epgpEntryDialog("LEVELMATES_EPGP_ENTRY_ALL", L.EPGP_ADD_ALL_PROMPT, function(_, ep, gp, reason) ns.Say(L.LOOT_ADD_ALL_DONE, B.PostEpgpAll(ep, gp, reason)) end)
	StaticPopup_Show("LEVELMATES_EPGP_ENTRY_ALL")
end
```

- [ ] **Step 7: The menu — in `B.OpenLootMenu`, replace**

```lua
		elseif c.entry then
```

with:

```lua
		elseif c.epgp then
			local name = c.epgp.name
			root:CreateTitle(name)
			root:CreateButton(L.LOOT_MENU_LEDGER, function() B.lootView, B.lootPerson, B.lootPage = "ledger", name, 1; B.Refresh() end)
			if officer then root:CreateButton(L.EPGP_MENU_ADD, function() B.AskEpgpEntry(name) end) end
			if officer then root:CreateButton(L.EPGP_MENU_ADD_ALL, function() B.AskEpgpEntryAll() end) end
			if officer then root:CreateButton(L.LOOT_MENU_PLUS, function() B.AskPlusOne(name) end) end
			if R.mates[name] or name == ns.Me() then root:CreateButton(L.MEMBER_CARD, function() ns.MateCard.Show(name) end) end
		elseif c.epentry then
			local e = c.epentry
			root:CreateTitle(e.r or "")
			if officer and e.k ~= "refund" and e.k ~= "decay" then
				root:CreateButton(L.LOOT_MENU_REFUND, function() ns.Confirm(string.format(L.EPGP_REFUND_CONFIRM, B.lootPerson or "?"), function() ns.Epgp.Refund(e.id, L.LOOT_REFUND) end) end)
			end
		elseif c.entry then
```

- [ ] **Step 8: Copy and subtitle**

Replace the copy button's click:

```lua
	lootCopy:SetScript("OnClick", function() ns.DiscordCopy.OpenText(B.lootView == "history" and ns.Loot.NightText(ns.Loot.LastRaidId()) or ns.Loot.StandingsText()) end)
```

with:

```lua
	lootCopy:SetScript("OnClick", function() ns.DiscordCopy.OpenText(B.lootView == "history" and ns.Loot.NightText(ns.Loot.LastRaidId()) or B.LootEpgp() and ns.Epgp.StandingsText() or ns.Loot.StandingsText()) end)
```

In the subtitle line (search `B.subtitle:SetText(B.lootView == "ledger" and string.format(L.SUB_LOOT_LEDGER`), replace the beginning:

```lua
		B.subtitle:SetText(B.lootView == "ledger" and string.format(L.SUB_LOOT_LEDGER, B.lootPerson or "?", ns.Loot.Balance(B.lootPerson or "")) or
```

with:

```lua
		B.subtitle:SetText(B.lootView == "ledger" and B.LootEpgp() and (function() local ep, gp, pr = ns.Epgp.Of(B.lootPerson or ""); return string.format(L.SUB_EPGP_LEDGER, B.lootPerson or "?", ns.Epgp.Fmt(ep), ns.Epgp.Fmt(gp), ns.Epgp.FmtPR(pr)) end)() or B.lootView == "ledger" and string.format(L.SUB_LOOT_LEDGER, B.lootPerson or "?", ns.Loot.Balance(B.lootPerson or "")) or
```

(the rest of the line stays as it is).

- [ ] **Step 9: Add the strings**

Append to `LevelMates/Locales/enUS.lua`:

```lua
L.COL_PR = "PR"; L.COL_EP_GP = "EP · GP"; L.COL_CHANGE = "Change"
L.EPGP_EP_GP = "EP %s · GP %s"; L.EPGP_AFTER = "  →  EP %s · GP %s"; L.EPGP_GP = "GP"
L.EPGP_KIND_ep = "EP"; L.EPGP_KIND_gp = "GP"; L.EPGP_KIND_adj = "adjustment"; L.EPGP_KIND_refund = "refund"; L.EPGP_KIND_decay = "decay"
L.SUB_EPGP_LEDGER = "%s: EP %s · GP %s · PR %s. Officers: right-click an entry to undo it."
L.EPGP_MENU_ADD = "EP/GP entry…"; L.EPGP_MENU_ADD_ALL = "EP/GP entry for the whole group…"
L.EPGP_ADD_PROMPT = "Entry for %s: amount, EP or GP, and a reason (+10 ep on time, -28 gp mistake)"
L.EPGP_ADD_ALL_PROMPT = "Entry for everyone in the raid: amount, EP or GP, and a reason (+10 ep on time)"
L.EPGP_ADD_BAD = "Type an amount, EP or GP, and a reason: +10 ep on time"
L.EPGP_REFUND_CONFIRM = "Undo this entry of %s? An opposite entry is written."
```

Append to `LevelMates/Locales/esES.lua`:

```lua
L.COL_PR = "PR"; L.COL_EP_GP = "EP · GP"; L.COL_CHANGE = "Cambio"
L.EPGP_EP_GP = "EP %s · GP %s"; L.EPGP_AFTER = "  →  EP %s · GP %s"; L.EPGP_GP = "GP"
L.EPGP_KIND_ep = "EP"; L.EPGP_KIND_gp = "GP"; L.EPGP_KIND_adj = "ajuste"; L.EPGP_KIND_refund = "devolución"; L.EPGP_KIND_decay = "bajada"
L.SUB_EPGP_LEDGER = "%s: EP %s · GP %s · PR %s. Oficiales: clic derecho en un apunte para deshacerlo."
L.EPGP_MENU_ADD = "Apunte EP/GP…"; L.EPGP_MENU_ADD_ALL = "Apunte EP/GP a todo el grupo…"
L.EPGP_ADD_PROMPT = "Apunte para %s: cantidad, EP o GP y motivo (+10 ep puntual, -28 gp error)"
L.EPGP_ADD_ALL_PROMPT = "Apunte para todos los de la banda: cantidad, EP o GP y motivo (+10 ep puntual)"
L.EPGP_ADD_BAD = "Escribe una cantidad, EP o GP, y un motivo: +10 ep puntual"
L.EPGP_REFUND_CONFIRM = "¿Deshacer este apunte de %s? Se escribe uno contrario."
```

- [ ] **Step 10: Run the tests**

Run: `node tools/run-lua-test.mjs LevelMates tests/epgp_board.test.lua`
Expected: `ok tests/epgp_board.test.lua`
Run: `for t in tests/board_*.test.lua tests/loot_*.test.lua tests/epgp_*.test.lua; do node tools/run-lua-test.mjs LevelMates $t || break; done`
Expected: every line `ok …`.

- [ ] **Step 11: Commit**

```bash
git add LevelMates/Board.lua LevelMates/Locales/enUS.lua LevelMates/Locales/esES.lua tests/epgp_board.test.lua
git commit -m "feat(epgp): Guild > Loot shows EP, GP and PR; officers post and undo EPGP entries"
```

---

### Task 9: The Rules page — the EPGP section

**Files:**
- Modify: `LevelMates/Board.lua` (rules panel build ~line 687-745; `B.RefreshLootRules` ~2487)
- Modify: `LevelMates/Locales/enUS.lua`, `esES.lua` (append)
- Test: `tests/epgp_rules_page.test.lua`

- [ ] **Step 1: Write the failing test**

Create `tests/epgp_rules_page.test.lua`:

```lua
-- The Rules page in EPGP (spec 2026-12-06, decision 8 and Pantallas): the mode picker offers EPGP; with it, officers
-- see the EPGP column (decay %, base GP, off-spec %, minimum EP, reset day), "Apply decay now" with this week's
-- state, and the special prices (add with an item and its GP, remove); Save writes both; members read the summary
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Ana = 2 }; STUB.iAmOfficer = true
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local B, LR, EP, L, R = ns.Board, ns.LootRaid, ns.Epgp, ns.L, ns.Roster
R.InvalidateGuildRoster()
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }
B.Toggle(); B.ShowTab("loot")
B.lootRulesButton.scripts.OnClick(B.lootRulesButton)
local P = B.lootRules
assert(P.ep and P.ep.decay and P.ep.base and P.ep.os and P.ep.minEP and P.ep.day and P.ep.decayNow and P.ep.addPrice and #P.ep.priceRows == 5, "the EPGP controls")
assert(not P.ep.decay:IsShown(), "hidden outside EPGP")
-- choose EPGP: the column shows
P.mode.scripts.OnClick(P.mode); STUB.MenuEntry(L.LC_MODE_epgp).cb()
assert(P.ep.decay:IsShown() and P.ep.decayNow:IsShown() and P.ep.decay:GetText() == "10" and P.ep.base:GetText() == "100" and P.ep.day:GetText() == L.EPGP_DAY_4, "shown with the rules: " .. tostring(P.ep.decay:GetText()))
P.ep.decay:SetText("15"); P.ep.base:SetText("80"); P.ep.os:SetText("40"); P.ep.minEP:SetText("25")
P.ep.day.scripts.OnClick(P.ep.day); STUB.MenuEntry(L.EPGP_DAY_3).cb()
P.save.scripts.OnClick(P.save)
local r = EP.Rules()
assert(LR.Rules().mode == "epgp" and r.decay == 15 and r.baseGP == 80 and r.osPct == 40 and r.minEP == 25 and r.weekday == 3, "saved")
assert(P.summary.text:find(string.format(L.EPGP_RULE_TEXT, 15, L.EPGP_DAY_3, 80, 40), 1, true), "the summary: " .. tostring(P.summary.text))
-- the decay button and its state
assert(P.ep.decayState.text == L.EPGP_DECAY_STATE_DUE, "due this week")
P.ep.decayNow.scripts.OnClick(P.ep.decayNow)
assert(EP.DecayOf(EP.WeekStart()) and P.ep.decayState.text:find(ns.Me(), 1, true), "applied, by me: " .. tostring(P.ep.decayState.text))
-- special prices: add, listed with the formula's, remove
P.ep.addPrice.scripts.OnClick(P.ep.addPrice)
assert(STUB.lastPopup == "LEVELMATES_EPGP_PRICE", "the price box")
STUB.lastDialog.EditBox:SetText(STUB.items[9101] .. " 120"); STUB.PressPopup(1)
assert(EP.SpecialPrice(9101) == 120, "added")
B.RefreshLootRules()
assert(P.ep.priceRows[1].text.text:find("120", 1, true) and P.ep.priceRows[1].text.text:find("56", 1, true) and P.ep.priceRows[1].remove:IsShown() and not P.ep.priceRows[2].remove:IsShown(), "listed: " .. tostring(P.ep.priceRows[1].text.text))
assert(B.ParseEpgpPrice("9101 75") == 9101 and select(2, B.ParseEpgpPrice("9101 75")) == 75 and B.ParseEpgpPrice(STUB.items[9101]) == nil, "the price line")
P.ep.priceRows[1].remove.scripts.OnClick(P.ep.priceRows[1].remove)
assert(EP.SpecialPrice(9101) == nil, "removed")
-- members: only the summary
STUB.iAmOfficer = false; STUB.guildRoles = { Ana = 2 }; R.InvalidateGuildRoster()
B.Refresh()
assert(not P.ep.decay:IsShown() and not P.ep.decayNow:IsShown() and P.summary:IsShown(), "members read the rules")
print("ok")
```

- [ ] **Step 2: Run test to verify it fails**

Run: `node tools/run-lua-test.mjs LevelMates tests/epgp_rules_page.test.lua`
Expected: FAIL at `"the EPGP controls"` (`P.ep` is nil).

- [ ] **Step 3: Build the section — in `Board.lua`, in the rules panel `do … end` block**

Replace the mode picker:

```lua
			W.PickMenu(self, L.LOOT_RULE_L_MODE, { { value = "council", label = L.LC_MODE_council }, { value = "dkp", label = L.LC_MODE_dkp }, { value = "roll", label = L.LC_MODE_roll } }, P.draft.mode, function(v) P.draft.mode = v; B.RefreshLootRules() end)
```

with:

```lua
			W.PickMenu(self, L.LOOT_RULE_L_MODE, { { value = "council", label = L.LC_MODE_council }, { value = "dkp", label = L.LC_MODE_dkp }, { value = "roll", label = L.LC_MODE_roll }, { value = "epgp", label = L.LC_MODE_epgp } }, P.draft.mode, function(v) P.draft.mode = v; B.RefreshLootRules() end)
```

Replace the Save button's click:

```lua
		P.save:SetScript("OnClick", function()
			ns.LootRaid.SetRules({ mode = P.draft.mode, quality = P.draft.quality, timer = P.draft.timer, scope = P.draft.scope, responses = P.draft.responses, voters = P.draft.voters,
				boss = tonumber(P.boss:GetText()), att = tonumber(P.att:GetText()), minBid = tonumber(P.minBid:GetText()), reserves = tonumber(P.reserves:GetText()) })
			P.draft.loaded = nil
```

with:

```lua
		P.save:SetScript("OnClick", function()
			if P.draft.mode == "epgp" then
				local before = ns.Epgp.Rules().weekday
				ns.Epgp.SetRules({ decay = tonumber(P.ep.decay:GetText()), baseGP = tonumber(P.ep.base:GetText()), osPct = tonumber(P.ep.os:GetText()), minEP = tonumber(P.ep.minEP:GetText()), weekday = P.draft.weekday })
				if before ~= ns.Epgp.Rules().weekday then ns.Say(L.EPGP_DAY_CHANGED) end   -- the weeks move: one more decay may fit this week
			end
			ns.LootRaid.SetRules({ mode = P.draft.mode, quality = P.draft.quality, timer = P.draft.timer, scope = P.draft.scope, responses = P.draft.responses, voters = P.draft.voters,
				boss = tonumber(P.boss:GetText()), att = tonumber(P.att:GetText()), minBid = tonumber(P.minBid:GetText()), reserves = tonumber(P.reserves:GetText()) })
			P.draft.loaded = nil
```

After the lines that create `P.summary` (ending with `if P.summary.SetSpacing then P.summary:SetSpacing(2) end`), still inside the `do … end` block, add:

```lua
		-- EPGP (spec 2026-12-06): its own column on the right, shown to officers when the mode is EPGP
		P.ep = { labels = {}, controls = {}, priceRows = {} }
		local EPX, EPB = 470, 640
		local function epLabel(text, y, font)
			local fs = rp:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall"); fs:SetPoint("TOPLEFT", EPX, y); fs:SetText(text); fs:SetJustifyH("LEFT")
			table.insert(P.ep.labels, fs); return fs
		end
		local function epBox(y, letters)
			local e = CreateFrame("EditBox", nil, rp, "InputBoxTemplate"); e:SetSize(60, 20); e:SetPoint("TOPLEFT", EPB, y); e:SetAutoFocus(false); e:SetMaxLetters(letters)
			if e.SetNumeric then e:SetNumeric(true) end
			e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
			table.insert(P.ep.controls, e); return e
		end
		local function epButton(w, x, y, text, fn)
			local b = ns.Skin.Button(rp); b:SetSize(w, 20); b:SetPoint("TOPLEFT", x, y); b:SetText(text); b:SetScript("OnClick", fn)
			table.insert(P.ep.controls, b); return b
		end
		epLabel(L.EPGP_RULES_HEAD, -4, "GameFontNormal")
		epLabel(L.EPGP_L_DECAY, -30); P.ep.decay = epBox(-26, 3)
		epLabel(L.EPGP_L_BASE, -56); P.ep.base = epBox(-52, 6)
		epLabel(L.EPGP_L_OS, -82); P.ep.os = epBox(-78, 3)
		epLabel(L.EPGP_L_MINEP, -108); P.ep.minEP = epBox(-104, 6)
		epLabel(L.EPGP_L_DAY, -134)
		P.ep.day = epButton(110, EPB, -130, "", function(self)
			local options = {}
			for d = 1, 7 do options[#options + 1] = { value = d, label = L["EPGP_DAY_" .. d] } end
			W.PickMenu(self, L.EPGP_L_DAY, options, P.draft.weekday, function(v) P.draft.weekday = v; B.RefreshLootRules() end)
		end)
		P.ep.decayNow = epButton(170, EPX, -160, L.EPGP_DECAY_NOW, function()
			local ok, why = ns.Epgp.ApplyDecay()
			if ok then ns.Say(L.EPGP_DECAY_DONE, ns.Epgp.Rules().decay) elseif why ~= "officer" then ns.Say(L["EPGP_DECAY_NO_" .. tostring(why)] or L.EPGP_DECAY_NO_bad) end
			B.Refresh()
		end)
		P.ep.decayState = epLabel("", -188)
		P.ep.pricesHead = epLabel("", -210, "GameFontNormal")
		P.ep.addPrice = epButton(90, EPX + 280, -206, L.EPGP_PRICE_ADD, function() B.AskEpgpPrice() end)
		for i = 1, 5 do
			local row = { text = epLabel("", -234 - (i - 1) * 18) }
			row.remove = epButton(60, EPX + 310, -230 - (i - 1) * 18, L.EPGP_PRICE_REMOVE, function() if row.item then ns.Epgp.ClearPrice(row.item); B.Refresh() end end)
			row.remove:SetHeight(16)
			P.ep.priceRows[i] = row
		end
```

- [ ] **Step 4: The price box — after `B.AskEpgpEntryAll` (Task 8), add**

```lua
-- The special price box: an item (shift-click or its number) and its GP. Returns the item and the GP, or nil.
function B.ParseEpgpPrice(text)
	text = tostring(text or "")
	local item = tonumber(text:match("item:(%d+)"))
	local gp = tonumber(text:match("(%d+)%s*$"))
	if not item then item, gp = text:match("^%s*(%d+)%s+(%d+)%s*$"); item, gp = tonumber(item), tonumber(gp) end
	if not (item and gp) then return nil end
	return item, gp
end
function B.AskEpgpPrice()
	local function save(text)
		local item, gp = B.ParseEpgpPrice(text)
		if item then ns.Epgp.SetPrice(item, gp); B.Refresh() else ns.Say(L.EPGP_PRICE_BAD) end
	end
	StaticPopupDialogs["LEVELMATES_EPGP_PRICE"] = StaticPopupDialogs["LEVELMATES_EPGP_PRICE"] or {
		text = L.EPGP_PRICE_PROMPT, button1 = OKAY, button2 = CANCEL, hasEditBox = true, maxLetters = 200, timeout = 0, whileDead = true, hideOnEscape = true,
		OnAccept = function(self) local eb = self.GetEditBox and self:GetEditBox() or self.EditBox; save(eb and eb:GetText()) end,
		EditBoxOnEnterPressed = function(self) save(self:GetText()); self:GetParent():Hide() end,
	}
	StaticPopup_Show("LEVELMATES_EPGP_PRICE")
end
```

- [ ] **Step 5: Refresh the section — in `B.RefreshLootRules`**

Replace:

```lua
	if not P.draft.loaded then
		P.draft = { loaded = true, mode = r.mode, quality = r.quality, timer = r.timer, scope = r.scope, voters = r.voters, responses = { bis = r.responses.bis, main = r.responses.main, minor = r.responses.minor, os = r.responses.os, tm = r.responses.tm } }
		P.boss:SetText(tostring(r.boss)); P.att:SetText(tostring(r.att)); P.minBid:SetText(tostring(r.minBid)); P.reserves:SetText(tostring(r.reserves))
	end
```

with:

```lua
	local EP = ns.Epgp
	local er = EP.Rules()
	if not P.draft.loaded then
		P.draft = { loaded = true, mode = r.mode, quality = r.quality, timer = r.timer, scope = r.scope, voters = r.voters, weekday = er.weekday, responses = { bis = r.responses.bis, main = r.responses.main, minor = r.responses.minor, os = r.responses.os, tm = r.responses.tm } }
		P.boss:SetText(tostring(r.boss)); P.att:SetText(tostring(r.att)); P.minBid:SetText(tostring(r.minBid)); P.reserves:SetText(tostring(r.reserves))
		P.ep.decay:SetText(tostring(er.decay)); P.ep.base:SetText(tostring(er.baseGP)); P.ep.os:SetText(tostring(er.osPct)); P.ep.minEP:SetText(tostring(er.minEP))
	end
```

Replace the end of `B.RefreshLootRules`:

```lua
	P.summary:SetText(LR.RulesSummary())
	if officer then P.summaryHead:ClearAllPoints(); P.summaryHead:SetPoint("TOPLEFT", 4, -250); P.summary:ClearAllPoints(); P.summary:SetPoint("TOPLEFT", 4, -270)
	else P.summaryHead:ClearAllPoints(); P.summaryHead:SetPoint("TOPLEFT", 4, -4); P.summary:ClearAllPoints(); P.summary:SetPoint("TOPLEFT", 4, -24) end
	P.summary:SetWidth(B.WIDTH - 2 * B.MARGIN - 8)
end
```

with:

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
	P.ep.decayState:SetText(dec and string.format(L.EPGP_DECAY_STATE_DONE, dec.o or "?", date("%d/%m %H:%M", dec.v or 0)) or er.decay > 0 and L.EPGP_DECAY_STATE_DUE or L.EPGP_DECAY_STATE_OFF)
	P.ep.decayNow:SetEnabled(not dec and er.decay > 0)
	local prices = EP.SpecialPrices()
	P.ep.pricesHead:SetText(string.format(L.EPGP_PRICES_HEAD, #prices))
	for i, row in ipairs(P.ep.priceRows) do
		local p = prices[i]
		row.item = p and p.i
		if p then
			local formula = EP.FormulaPrice(p.i)
			row.text:SetText(string.format(L.EPGP_PRICE_ROW, ns.Recipes.Link(p.i), p.p, formula and tostring(formula) or "?"))
		else row.text:SetText("") end
		row.text:SetShown(p ~= nil); row.remove:SetShown(p ~= nil)
	end
end
```

- [ ] **Step 6: Add the strings**

Append to `LevelMates/Locales/enUS.lua`:

```lua
L.EPGP_RULES_HEAD = "EPGP"; L.EPGP_L_DECAY = "Weekly decay (%)"; L.EPGP_L_BASE = "Base GP"; L.EPGP_L_OS = "Off-spec pays (%)"; L.EPGP_L_MINEP = "Minimum EP"; L.EPGP_L_DAY = "Reset day"
L.EPGP_DECAY_NOW = "Apply decay now"
L.EPGP_DECAY_STATE_DONE = "This week's decay: applied by %s (%s)."; L.EPGP_DECAY_STATE_DUE = "This week's decay: not applied yet."; L.EPGP_DECAY_STATE_OFF = "Weekly decay off (set to 0)."
L.EPGP_DECAY_NO_done = "This week's decay is already applied."; L.EPGP_DECAY_NO_off = "The weekly decay is off (set to 0)."; L.EPGP_DECAY_NO_bad = "The decay could not be written."
L.EPGP_DAY_CHANGED = "Reset day changed: the weeks moved, so check this week's decay before applying another."
L.EPGP_PRICES_HEAD = "Special prices (%d)"; L.EPGP_PRICE_ADD = "Add…"; L.EPGP_PRICE_REMOVE = "Remove"
L.EPGP_PRICE_ROW = "%s: %d GP (formula %s)"
L.EPGP_PRICE_PROMPT = "Shift-click the item and type its price in GP:"
L.EPGP_PRICE_BAD = "Put an item (shift-click or its number) and a number of GP."
```

Append to `LevelMates/Locales/esES.lua`:

```lua
L.EPGP_RULES_HEAD = "EPGP"; L.EPGP_L_DECAY = "Bajada semanal (%)"; L.EPGP_L_BASE = "GP base"; L.EPGP_L_OS = "Secundario paga (%)"; L.EPGP_L_MINEP = "EP mínimo"; L.EPGP_L_DAY = "Día de reinicio"
L.EPGP_DECAY_NOW = "Aplicar bajada ahora"
L.EPGP_DECAY_STATE_DONE = "Bajada de esta semana: aplicada por %s (%s)."; L.EPGP_DECAY_STATE_DUE = "Bajada de esta semana: sin aplicar."; L.EPGP_DECAY_STATE_OFF = "Bajada semanal desactivada (puesta a 0)."
L.EPGP_DECAY_NO_done = "La bajada de esta semana ya está aplicada."; L.EPGP_DECAY_NO_off = "La bajada semanal está desactivada (puesta a 0)."; L.EPGP_DECAY_NO_bad = "No se pudo apuntar la bajada."
L.EPGP_DAY_CHANGED = "Día de reinicio cambiado: las semanas se han movido; revisa la bajada de esta semana antes de aplicar otra."
L.EPGP_PRICES_HEAD = "Precios especiales (%d)"; L.EPGP_PRICE_ADD = "Añadir…"; L.EPGP_PRICE_REMOVE = "Quitar"
L.EPGP_PRICE_ROW = "%s: %d GP (fórmula %s)"
L.EPGP_PRICE_PROMPT = "Mayús+clic en el objeto y escribe su precio en GP:"
L.EPGP_PRICE_BAD = "Pon un objeto (mayús+clic o su número) y un número de GP."
```

Note: `L.EPGP_L_DECAY`, `L.EPGP_L_OS` contain `(%)`; they are labels set with `SetText`, never passed to `string.format` or `ns.Say` (which formats: a lone `%` there is a Lua error). Every string given to `ns.Say` either has no `%` or only `%d`/`%s`/`%%`. `L.EPGP_PRICE_ROW` holds an item link from `ns.Recipes.Link` at run time; the string itself has no `|`.

- [ ] **Step 7: Run the tests**

Run: `node tools/run-lua-test.mjs LevelMates tests/epgp_rules_page.test.lua`
Expected: `ok tests/epgp_rules_page.test.lua`
Run: `for t in tests/loot_rules_page.test.lua tests/board_*.test.lua tests/epgp_*.test.lua; do node tools/run-lua-test.mjs LevelMates $t || break; done`
Expected: every line `ok …`.

- [ ] **Step 8: Commit**

```bash
git add LevelMates/Board.lua LevelMates/Locales/enUS.lua LevelMates/Locales/esES.lua tests/epgp_rules_page.test.lua
git commit -m "feat(epgp): the Rules page's EPGP column: rules, decay now, special prices"
```

---

### Task 10: Every EPGP string in both languages

**Files:**
- Test: `tests/epgp_locale.test.lua`

- [ ] **Step 1: Write the test**

Create `tests/epgp_locale.test.lua`:

```lua
-- Every EPGP string in English and in Spanish, with the same %s/%d, and no | (they go to chat and Discord)
-- (spec 2026-12-06-levelmates-epgp-design)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
local KEYS = { "LC_MODE_epgp", "LOOT_MODE_HELP", "EPGP_DECAY_REASON", "EPGP_DECAY_ASK", "EPGP_DECAY_APPLY", "EPGP_DECAY_LATER", "EPGP_DECAY_SKIP",
	"EPGP_DECAY_DONE", "EPGP_RULE_TEXT", "EPGP_RULE_NODECAY", "EPGP_RULE_MINEP", "EPGP_DAY_1", "EPGP_DAY_2", "EPGP_DAY_3", "EPGP_DAY_4", "EPGP_DAY_5",
	"EPGP_DAY_6", "EPGP_DAY_7", "EPGP_TOOLTIP", "EPGP_COPY_TITLE", "EPGP_COPY_LINE", "EPGP_R_main", "EPGP_R_os", "EPGP_BTN_MAIN", "EPGP_BTN_OS",
	"LW_HEAD_EPGP", "COL_PR", "COL_EP_GP", "COL_CHANGE", "EPGP_EP_GP", "EPGP_AFTER", "EPGP_GP", "EPGP_KIND_ep", "EPGP_KIND_gp", "EPGP_KIND_adj",
	"EPGP_KIND_refund", "EPGP_KIND_decay", "SUB_EPGP_LEDGER", "EPGP_MENU_ADD", "EPGP_MENU_ADD_ALL", "EPGP_ADD_PROMPT", "EPGP_ADD_ALL_PROMPT",
	"EPGP_ADD_BAD", "EPGP_REFUND_CONFIRM", "EPGP_RULES_HEAD", "EPGP_L_DECAY", "EPGP_L_BASE", "EPGP_L_OS", "EPGP_L_MINEP", "EPGP_L_DAY",
	"EPGP_DECAY_NOW", "EPGP_DECAY_STATE_DONE", "EPGP_DECAY_STATE_DUE", "EPGP_DECAY_STATE_OFF", "EPGP_DECAY_NO_done", "EPGP_DECAY_NO_off",
	"EPGP_DECAY_NO_bad", "EPGP_DAY_CHANGED", "EPGP_PRICES_HEAD", "EPGP_PRICE_ADD", "EPGP_PRICE_REMOVE", "EPGP_PRICE_ROW", "EPGP_PRICE_PROMPT", "EPGP_PRICE_BAD" }
local function marks(s) local out = {}; for m in tostring(s):gmatch("%%[sd]") do out[#out + 1] = m end; return table.concat(out) end
for _, k in ipairs(KEYS) do
	local en, es = rawget(ns.L, k), ns.LocaleES[k]
	assert(type(en) == "string" and en ~= "", "English lacks " .. k)
	assert(type(es) == "string" and es ~= "", "Spanish lacks " .. k)
	assert(marks(en) == marks(es), "the same %s/%d in both: " .. k)
	assert(not en:find("|", 1, true) and not es:find("|", 1, true), "no |: " .. k)
end
print("ok")
```

- [ ] **Step 2: Run it**

Run: `node tools/run-lua-test.mjs LevelMates tests/epgp_locale.test.lua`
Expected: `ok tests/epgp_locale.test.lua`. If a key is reported missing, add it to the locale file that lacks it, with the text given in the task that introduced it, and run again.

- [ ] **Step 3: Commit**

```bash
git add tests/epgp_locale.test.lua LevelMates/Locales/enUS.lua LevelMates/Locales/esES.lua
git commit -m "test(epgp): every EPGP string in both languages"
```

---

### Task 11: Two officers and a member over the wire

**Files:**
- Test: `tests/epgp_sync.net.mjs`

- [ ] **Step 1: Write the test**

Create `tests/epgp_sync.net.mjs`:

```js
// tests/epgp_sync.net.mjs: the EPGP book over the guild (spec 2026-12-06): two officers' entries, rules and
// special prices reach everyone; both officers applying the same week's decay before hearing each other leave a
// single decay; whoever logs in later gets the same EP, GP and PR
import { Net } from '../tools/lua-net.mjs';
const net = new Net(['Ana', 'Ben', 'Cris']);
const fail = (what, got) => { console.error(what, got); process.exit(1); };
for (const n of ['Ana', 'Ben', 'Cris']) net.run(n, 'STUB.guildRoles = { Ana = 1, Ben = 2, Cris = 4 }; local _, ns = ...; ns.Roster.InvalidateGuildRoster()');
net.run('Ana', 'STUB.iAmOfficer = true'); net.run('Ben', 'STUB.iAmOfficer = true');
net.leave('Cris'); net.advance(5);
// Ana switches to EPGP and posts; Ben posts and sets a price
net.run('Ana', 'local _, ns = ...; ns.LootRaid.SetRules({ mode = "epgp" }); ns.Epgp.Post("Cris", 100, 0, "ep", "Lucifron"); ns.Epgp.Post("Ben", 50, 0, "ep", "Lucifron")');
net.advance(3);
net.run('Ben', 'local _, ns = ...; ns.Epgp.Post("Cris", 0, 30, "gp", "Casco", { item = 9102, response = "main" }); ns.Epgp.SetPrice(9101, 120)');
net.advance(3);
let got = net.run('Ana', 'local _, ns = ...; local ep, gp = ns.Epgp.Of("Cris"); return ns.LootRaid.Rules().mode .. "|" .. ep .. "|" .. gp .. "|" .. tostring(ns.Epgp.SpecialPrice(9101))');
if (got !== 'epgp|100|30|120') fail('Ana sees:', got);
// both apply this week's decay before hearing each other
net.run('Ana', 'local _, ns = ...; ns.Epgp.ApplyDecay()');
net.run('Ben', 'local _, ns = ...; ns.Epgp.ApplyDecay()');
net.advance(5);
const view = 'local _, ns = ...; local n = 0; for _, r in ipairs(ns.Sync.List("le")) do if r.d.k == "decay" then n = n + 1 end end; local ep, gp, pr = ns.Epgp.Of("Cris"); return n .. "|" .. string.format("%.1f|%.1f|%.4f", ep, gp, pr)';
const a = net.run('Ana', view), b = net.run('Ben', view);
if (a !== b || !a.startsWith('1|90.0|27.0|')) fail('one decay on both, the same balances:', a + ' / ' + b);
// Cris logs in later and gets the same
net.join('Cris');
net.run('Cris', 'local _, ns = ...; ns.Roster.Announce()');
net.advance(20);
got = net.run('Cris', view);
if (got !== a) fail('Cris catches up:', got + ' vs ' + a);
got = net.run('Cris', 'local _, ns = ...; return ns.LootRaid.Rules().mode .. "|" .. tostring(ns.Epgp.SpecialPrice(9101))');
if (got !== 'epgp|120') fail('Cris has the rules and prices:', got);
console.log('ok tests/epgp_sync.net.mjs');
```

- [ ] **Step 2: Run it**

Run: `node tests/epgp_sync.net.mjs`
Expected: `ok tests/epgp_sync.net.mjs`.
If the decay count is 2: the two officers' records did not share an id — check that `EP.ApplyDecay` uses `EP.OperationId("decay:" .. EP.WeekStart(), "*")` and that both clients compute the same week (same rules). If Cris's balances differ: print `ns.Sync.List("le")` ids and `v` on both clients and compare the order.

- [ ] **Step 3: Commit**

```bash
git add tests/epgp_sync.net.mjs
git commit -m "test(epgp): two officers and a late member converge on one book and one decay a week"
```

---

### Task 12: Docs and the whole suite

**Files:**
- Modify: `README.md` (English loot section near line 61 and Spanish near line 176)
- Modify: `CHANGELOG.md` (`## Unreleased`)

- [ ] **Step 1: CHANGELOG**

Under `## Unreleased` in `CHANGELOG.md`, add:

```markdown
- **EPGP** (Guild > Loot > Rules, mode EPGP): effort points (EP) from the same boss and attendance points as DKP, gear points (GP) for what each one gets, and priority PR = EP ÷ (GP + base GP). Its own book, apart from DKP. GP prices come from a formula (item level, quality, slot) and officers can set special prices; an off-spec win pays a percent. In the live session each candidate answers main, off-spec or pass with the price on the button; the master's window orders main by PR, then off-spec, and fills in the cost. A weekly decay (10% by default) is applied by an officer from a reminder on reset day, once a week. Standings show EP, GP and PR; officers post and undo EP/GP entries; tooltips show an item's GP. Everything is set from the Rules page. Officers and raiders need this version in EPGP: older clients do not see EPGP sessions.
```

- [ ] **Step 2: README**

In the English part of `README.md`, after the paragraph that starts `Raid loot/points reports:`, add:

```markdown
**EPGP** (Guild > Loot > Rules, choose EPGP): EP from boss and attendance points, GP for items (a formula by item level, quality and slot, or an officer's special price; off-spec pays a percent), priority PR = EP ÷ (GP + base GP). Officers apply the weekly decay from a reminder on reset day (Wednesday 07:00 UTC by default). The EPGP book is separate from DKP. In EPGP mode, officers and raiders need this version: older versions do not see the EPGP loot card.
```

In the Spanish part, after the paragraph that starts `Informes de botín y puntos:`, add:

```markdown
**EPGP** (Hermandad > Botín > Reglas, elige EPGP): EP por los puntos de jefe y asistencia, GP por los objetos (una fórmula por nivel de objeto, calidad y ranura, o el precio especial de un oficial; el secundario paga un porcentaje), prioridad PR = EP ÷ (GP + GP base). Los oficiales aplican la bajada semanal desde un aviso el día del reinicio (miércoles a las 07:00 UTC por defecto). El libro EPGP va aparte del DKP. En modo EPGP, oficiales y jugadores de la banda necesitan esta versión: las anteriores no ven la tarjeta de reparto EPGP.
```

- [ ] **Step 3: Run the whole suite**

Run (it takes more than 10 minutes): `npm test > /tmp/epgp-suite.log 2>&1; echo "exit $?"; grep -v '^ok' /tmp/epgp-suite.log | head -40`
Expected: `exit 0`, and the grep shows nothing but blank or summary lines (no `LUA ERROR`, no failed assertion, no policy failure). If anything fails, fix it before going on, and run the failing test alone with `node tools/run-lua-test.mjs LevelMates tests/<name>.test.lua`.

- [ ] **Step 4: Commit**

```bash
git add README.md CHANGELOG.md
git commit -m "docs(epgp): changelog and readme"
```

- [ ] **Step 5: Report**

Report to the user: the tests that pass (counts from the suite log), that EPGP has **not** been tried in the game client yet, and the in-game checklist from the spec's *Pruebas* section (a real raid with master loot in EPGP: boss and attendance EP, one main and one off-spec award, the week's decay). Do not merge or push without the user's word.
