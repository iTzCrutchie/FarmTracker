-- #region | Locals
local _, ns = ...
-- #endregion | Locals

-- #region | Functions
-- Approximate character levels for the farming area.
ns:RegisterBuiltInFarm({
    minLevel = 35, maxLevel = 45,
    name = "Elemental Earth (Rock Elementals)", zone = "Badlands", category = "Mob Grind",
    rawGphCopper = 15000,
    items = { [7067] = 16, [2838] = 28, [7912] = 12 },
})

ns:RegisterBuiltInFarm({
    minLevel = 53, maxLevel = 60,
    name = "Essence of Water (Plague Elementals)", zone = "Eastern Plaguelands", category = "Mob Grind",
    rawGphCopper = 20000,
    items = { [7080] = 3.5, [7070] = 6 },
})

ns:RegisterBuiltInFarm({
    minLevel = 48, maxLevel = 55,
    name = "Felcloth & Runecloth (Satyrs)", zone = "Felwood / Azshara", continent = "Kalimdor", category = "Mob Grind",
    rawGphCopper = 35000,
    items = { [14256] = 5, [14047] = 45, [20520] = 2.5 },
})

ns:RegisterBuiltInFarm({
    minLevel = 55, maxLevel = 60,
    name = "Essence of Air (Dust Stormers)", zone = "Silithus", category = "Mob Grind",
    rawGphCopper = 22000,
    items = { [7082] = 3.5, [7069] = 8 },
})
-- #endregion | Functions
