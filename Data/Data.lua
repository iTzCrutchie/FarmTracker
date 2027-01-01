-- #region | Locals
local _, ns = ...

ns.BuiltInFarms = {}
-- #endregion | Locals

-- #region | Functions
function ns:RegisterBuiltInFarm(farm)
    farm.isBuiltIn = true
    table.insert(self.BuiltInFarms, farm)
end
-- #endregion | Functions
