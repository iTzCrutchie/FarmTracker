-- #region | Locals
local _, ns = ...
-- #endregion | Locals

-- #region | Functions
-- Approximate character levels for the farming area.
ns:RegisterBuiltInFarm({
    minLevel = 10, maxLevel = 25,
    name = "Linen Cloth", zone = "The Barrens", category = "Cloth", rawGphCopper = 0,
    items = { [2589] = 344, [2592] = 24 },
})

ns:RegisterBuiltInFarm({
    minLevel = 20, maxLevel = 30,
    name = "Wool Cloth", zone = "Hillsbrad Foothills", category = "Cloth", rawGphCopper = 0,
    items = { [2592] = 152, [2589] = 96, [4306] = 28 },
})

ns:RegisterBuiltInFarm({
    minLevel = 30, maxLevel = 40,
    name = "Silk Cloth", zone = "Alterac Mountains", category = "Cloth", rawGphCopper = 0,
    items = { [4306] = 212, [2592] = 4, [4338] = 5 },
})

ns:RegisterBuiltInFarm({
    minLevel = 40, maxLevel = 50,
    name = "Mageweave Cloth", zone = "Tanaris", category = "Cloth", rawGphCopper = 0,
    items = { [4338] = 84, [4306] = 32 },
})

ns:RegisterBuiltInFarm({
    minLevel = 50, maxLevel = 58,
    name = "Runecloth", zone = "Western Plaguelands", category = "Cloth", rawGphCopper = 0,
    items = { [14047] = 76, [7972] = 12 },
})

ns:RegisterBuiltInFarm({
    minLevel = 48, maxLevel = 55,
    name = "Felcloth", zone = "Felwood", category = "Cloth", rawGphCopper = 0,
    items = { [14256] = 12, [4338] = 72, [14047] = 28 },
})
-- #endregion | Functions
