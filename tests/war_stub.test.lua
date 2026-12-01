-- The stub knows what the war list reads: other players' surnames, guilds and classes, nameplates, the death recap
-- and the kind of instance (spec 2026-12-01-levelmates-war-list-design)
STUB.units.target = { name = "Malo", surname = "Feo", player = true, guild = "Los Rojos", classFile = "ROGUE" }
local name, second = UnitName("target")
assert(name == "Malo" and second == "Feo", "a surname as the second value")
assert(GetGuildInfo("target") == "Los Rojos" and GetGuildInfo("player") == STUB.player.guild, "a unit's own guild")
assert(select(2, UnitClass("target")) == "ROGUE" and select(2, UnitClass("player")) == "WARRIOR", "a unit's class")
STUB.units.mouseover = { name = "Sin", player = true }
assert(GetGuildInfo("mouseover") == nil and select(2, UnitName("mouseover")) == nil, "no guild, no surname")
-- nameplates: one frame per token, kept while the unit is there
STUB.units.nameplate1 = { name = "Malo", player = true }
local plate = C_NamePlate.GetNamePlateForUnit("nameplate1")
assert(plate and plate == C_NamePlate.GetNamePlateForUnit("nameplate1") and plate.namePlateUnitToken == "nameplate1", "a plate per token")
assert(C_NamePlate.GetNamePlateForUnit("nameplate9") == nil, "no unit, no plate")
local listed = 0
for _, p in ipairs(C_NamePlate.GetNamePlates()) do if p == plate then listed = listed + 1 end end
assert(listed == 1, "listed")
-- the death recap
assert(#C_DeathRecap.GetRecapIDs() == 0, "none yet")
STUB.recaps[1] = { id = 7, events = { { sourceName = "Malo", sourceGUID = "Player-1-A", timestamp = 10 } } }
assert(C_DeathRecap.GetRecapIDs()[1] == 7 and C_DeathRecap.GetRecapEvents(7)[1].sourceName == "Malo" and C_DeathRecap.GetRecapEvents(8) == nil, "recaps by id")
-- the kind of instance
assert(select(2, IsInInstance()) == "none")
STUB.inInstance, STUB.instanceType = true, "pvp"
assert(IsInInstance() == true and select(2, IsInInstance()) == "pvp" and select(2, GetInstanceInfo()) == "pvp", "a battleground")
STUB.instanceType = nil
assert(select(2, IsInInstance()) == "party", "a dungeon, as before")
STUB.inInstance = nil
