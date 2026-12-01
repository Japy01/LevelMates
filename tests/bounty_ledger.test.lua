-- A bounty's DKP: an adjustment in the loot book with the claim's id as its operation, written once whoever posts it
-- again (spec 2026-12-01-levelmates-war-list-design, decision 7)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local LT = ns.Loot
STUB.iAmOfficer = true
local id = LT.Post("Mario", 20, "adj", "Bounty: Malo Feo", { operation = "1a2b3c4d.0a1b2c3d.1c0a3f" })
assert(id, "an adjustment with an operation")
assert(LT.Post("Mario", 20, "adj", "Bounty: Malo Feo", { operation = "1a2b3c4d.0a1b2c3d.1c0a3f" }) == id, "the same operation: the same entry")
assert(LT.Balance("Mario") == 20 and #LT.Ledger("Mario") == 1, "counted once")
local other = LT.Post("Mario", 20, "adj", "Bounty: Malo Feo", { operation = "1a2b3c4d.0a1b2c3d.1c0a40" })
assert(other and other ~= id and LT.Balance("Mario") == 40, "another claim, another entry")
assert(LT.Post("Mario", 5, "spend", "x", { operation = "o" }) == false, "other kinds still take no operation")
