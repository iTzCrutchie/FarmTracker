-- #region | Locals
local _, ns = ...

local Pricing = ns:RegisterModule("Pricing", {})
ns.Pricing = Pricing

-- Ascending upper item-level limits and material item IDs.
local RARE_SHARDS = {
    { 25, 10978 },
    { 30, 11084 },
    { 35, 11138 },
    { 40, 11139 },
    { 45, 11177 },
    { 50, 11178 },
    { 55, 14343 },
    { 65, 14344 },
}

-- Upper item level, dust ID and average yield, essence ID and average yield, shard ID.
local UNCOMMON_MATERIALS = {
    { 15, 10940, 1.5, 10938, 1.5 },
    { 20, 10940, 2.5, 10939, 1.5, 10978 },
    { 25, 10940, 5,   10998, 1.5, 10978 },
    { 30, 11083, 1.5, 11082, 1.5, 11084 },
    { 35, 11083, 3.5, 11134, 1.5, 11138 },
    { 40, 11137, 1.5, 11135, 1.5, 11139 },
    { 45, 11137, 3.5, 11174, 1.5, 11177 },
    { 50, 11176, 1.5, 11175, 1.5, 11178 },
    { 55, 11176, 3.5, 16202, 1.5, 14343 },
    { 60, 16204, 1.5, 16203, 1.5, 14344 },
    { 65, 16204, 3.5, 16203, 2.5, 14344 },
}
-- #endregion | Locals

-- #region | Functions
function Pricing.HasTSM()
    return (_G.TSM_API and _G.TSM_API.GetCustomPriceValue) ~= nil
end

function Pricing.HasAuctionator()
    return (_G.Auctionator and _G.Auctionator.API and _G.Auctionator.API.v1) ~= nil
end

function Pricing.HasBootyBayBroker()
    local api = _G.BootyBayBrokerAPI
    return api ~= nil and type(api.GetItemPrice) == "function"
end

function Pricing.HasAnyAHAddon()
    return Pricing.HasTSM() or Pricing.HasAuctionator() or Pricing.HasBootyBayBroker()
end

function Pricing.IsVendorOnlyMode()
    if not Pricing.HasAnyAHAddon() or (ns.db and ns.db.ahPriceSource == "VENDOR") then
        return true
    end
    return ns.db and ns.db.timerVendorOnly == true
end

function Pricing.IsItemBlocked(itemID, sessionIgnored)
    if not itemID then return false end
    local key = tostring(itemID)
    if sessionIgnored and sessionIgnored[key] then return true end
    if ns.db and ns.db.globalBlacklist and ns.db.globalBlacklist[key] then return true end
    return false
end

local function QueryTSM(priceKey, tsmItemString)
    local api = _G.TSM_API
    local getPrice = api and api.GetCustomPriceValue
    if not (tsmItemString and getPrice) then return 0 end
    local ok, val = pcall(getPrice, priceKey, tsmItemString)
    if ok and type(val) == "number" and val > 0 then
        return val
    end
    return 0
end

local function QueryAuctionator(itemID, cleanLink)
    local auctionator = _G.Auctionator
    local api = auctionator and auctionator.API and auctionator.API.v1
    if not api then return 0 end
    if itemID and api.GetAuctionPriceByItemID then
        local ok, val = pcall(api.GetAuctionPriceByItemID, "FarmTracker", itemID)
        if ok and type(val) == "number" and val > 0 then return val end
    end
    if cleanLink and api.GetAuctionPriceByItemLink then
        local ok, val = pcall(api.GetAuctionPriceByItemLink, "FarmTracker", cleanLink)
        if ok and type(val) == "number" and val > 0 then return val end
    end
    return 0
end

local function QueryBootyBayBroker(itemID, cleanLink)
    if not Pricing.HasBootyBayBroker() or not (cleanLink or itemID) then return 0 end
    local api = _G.BootyBayBrokerAPI
    if type(api.PricesReady) == "function" then
        local ok, ready = pcall(api.PricesReady)
        if not ok or not ready then return 0 end
    end
    local ok, value = pcall(api.GetItemPrice, cleanLink or itemID)
    if ok and type(value) == "number" and value > 0 then return value end
    if cleanLink and itemID then
        ok, value = pcall(api.GetItemPrice, itemID)
        if ok and type(value) == "number" and value > 0 then return value end
    end
    return 0
end

function Pricing.GetItemAHValue(itemID, cleanLink, vendorUnitPrice, isBoP)
    local vendor = vendorUnitPrice or 0
    if isBoP or not Pricing.HasAnyAHAddon() then
        return vendor
    end

    local source = (ns.db and ns.db.ahPriceSource) or "AUTO"
    if source == "VENDOR" then
        return vendor
    elseif source == "AUCTIONATOR" then
        return math.max(vendor, QueryAuctionator(itemID, cleanLink))
    elseif source == "BBB" then
        return math.max(vendor, QueryBootyBayBroker(itemID, cleanLink))
    end

    local ahUnit = 0
    local tsmItemString = itemID and ("i:" .. itemID) or nil

    if source == "TSM_MIN" then
        ahUnit = QueryTSM("DBMinBuyout", tsmItemString)
    elseif source == "TSM_MARKET" then
        ahUnit = QueryTSM("DBMarket", tsmItemString)
    elseif source == "TSM_HIST" then
        ahUnit = QueryTSM("DBHistorical", tsmItemString)
    else
        ahUnit = QueryTSM("DBMinBuyout", tsmItemString)
        if ahUnit == 0 then ahUnit = QueryTSM("DBMarket", tsmItemString) end
        if ahUnit == 0 then ahUnit = QueryAuctionator(itemID, cleanLink) end
        if ahUnit == 0 then ahUnit = QueryBootyBayBroker(itemID, cleanLink) end
    end

    if ahUnit < vendor then ahUnit = vendor end
    return ahUnit
end

function Pricing.ShouldUseDisenchantValue()
    local mode = (ns.db and ns.db.deValueMode) or "AUTO"
    if mode == "OFF" then return false end
    if mode == "ALWAYS" then return true end
    return ns.Utils.HasProfession("Enchanting")
end

function Pricing.GetItemDisenchantValue(itemID)
    if not itemID then return 0 end
    local _, _, quality, itemLevel, _, _, _, _, equipLoc, _, _, classID = ns.Utils.SafeGetItemInfo(itemID)
    if (quality ~= 2 and quality ~= 3 and quality ~= 4)
        or (classID ~= 2 and classID ~= 4)
        or not equipLoc or equipLoc == "" or equipLoc == "INVTYPE_BAG" then
        return 0
    end

    local destroy = QueryTSM("Destroy", "i:" .. itemID)
    if destroy > 0 then return destroy end

    if quality == 4 then
        return Pricing.GetItemAHValue(20725)
    end
    if not itemLevel then return 0 end

    if quality == 3 then
        if itemLevel < 11 then return 0 end
        for _, bracket in ipairs(RARE_SHARDS) do
            if itemLevel <= bracket[1] then
                return Pricing.GetItemAHValue(bracket[2])
            end
        end
    elseif itemLevel >= 5 then
        local dustChance = classID == 4 and 0.75 or 0.20
        local essenceChance = classID == 4 and 0.20 or 0.75
        for _, bracket in ipairs(UNCOMMON_MATERIALS) do
            local maxLevel, dustID, dustQty, essenceID, essenceQty, shardID = unpack(bracket)
            if itemLevel <= maxLevel then
                local dust = Pricing.GetItemAHValue(dustID) * dustQty * dustChance
                local essence = Pricing.GetItemAHValue(essenceID) * essenceQty * essenceChance
                local shard = shardID and Pricing.GetItemAHValue(shardID) * 0.05 or 0
                return dust + essence + shard
            end
        end
    end
    return 0
end

function Pricing.GetEffectiveItemValue(itemID, itemLink, vendorUnit, isBoP, forceVendor)
    local useVendor = Pricing.IsVendorOnlyMode()
    local vendorBaseline = useVendor or forceVendor or isBoP
    local ahUnit = vendorBaseline and (vendorUnit or 0) or Pricing.GetItemAHValue(itemID, itemLink, vendorUnit, isBoP)
    local deUnit = 0
    if not useVendor and Pricing.ShouldUseDisenchantValue() then
        deUnit = Pricing.GetItemDisenchantValue(itemID)
    end
    if deUnit > ahUnit then
        return deUnit, "DE", ahUnit, deUnit
    end
    return ahUnit, vendorBaseline and "VENDOR" or "AH", ahUnit, deUnit
end

local function RefreshBrokerPrices()
    local source = ns.db and ns.db.ahPriceSource
    if source ~= "AUTO" and source ~= "BBB" then return end
    local finder = ns.Modules.FarmFinder
    if finder then finder:RefreshPrices() end
    if ns.Tracker then ns.Tracker:RefreshSettings(true) end
end
-- #endregion | Functions

-- #region | Events
function Pricing:OnInit()
    local api = _G.BootyBayBrokerAPI
    if api and type(api.RegisterForPriceUpdate) == "function" then
        pcall(api.RegisterForPriceUpdate, ns.ADDON_NAME, RefreshBrokerPrices)
    end
end
-- #endregion | Events
