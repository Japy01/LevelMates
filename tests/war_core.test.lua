-- The war list's switches have their defaults (all on but guildmates' sightings on screen), and another player's
-- "Name Surname" is put together as mine is
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
local want = { warSkull = true, warScreen = true, warSound = true, warChat = true, warSightScreen = false, warAsk = true }
for k, v in pairs(want) do assert(ns.DEFAULTS[k] == v and ns.db.settings[k] == v, k .. " defaults to " .. tostring(v)) end
assert(ns.JoinName("Malo", "Feo") == "Malo Feo", "a surname")
assert(ns.JoinName("Malo", nil) == "Malo" and ns.JoinName("Malo", "") == "Malo", "no surname")
assert(ns.JoinName("Malo", GetRealmName()) == "Malo", "a realm is no surname")
assert(ns.Me() == "Tester", "me, as before")
