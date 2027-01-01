-- #region | Locals
local _, ns = ...

local mod = ns:RegisterModule("FarmFinder", {})

local CONTINENTS = {
    { key = "ALL",              label = "All Continents" },
    { key = "Eastern Kingdoms", label = "Eastern Kingdoms" },
    { key = "Kalimdor",         label = "Kalimdor" },
}

local CATEGORIES = {
    { key = "ALL",       label = "All" },
    { key = "CUSTOM",    label = "Custom" },
    { key = "Mining",    label = "Mining" },
    { key = "Herbalism", label = "Herb" },
    { key = "Skinning",  label = "Skin" },
    { key = "Cloth",     label = "Cloth" },
    { key = "Fishing",   label = "Fish" },
    { key = "Dungeon",   label = "Dungeon" },
    { key = "Mob Grind", label = "Grind" },
}

local SAVE_CATEGORIES = {
    { key = "Mining",    label = "Mining" },
    { key = "Herbalism", label = "Herb" },
    { key = "Skinning",  label = "Skin" },
    { key = "Cloth",     label = "Cloth" },
    { key = "Fishing",   label = "Fish" },
    { key = "Dungeon",   label = "Dungeon" },
    { key = "Mob Grind", label = "Grind" },
    { key = "Other",     label = "Other" },
}

local PROFESSION_CATEGORIES = {
    Mining = true, Herbalism = true, Skinning = true, Fishing = true, Enchanting = true,
    Tailoring = true, Leatherworking = true, Blacksmithing = true, Engineering = true, Alchemy = true,
}

local ZONE_CONTINENT = {
    -- Eastern Kingdoms
    ["alterac mountains"]    = "Eastern Kingdoms",
    ["arathi highlands"]     = "Eastern Kingdoms",
    ["badlands"]             = "Eastern Kingdoms",
    ["blasted lands"]        = "Eastern Kingdoms",
    ["burning steppes"]      = "Eastern Kingdoms",
    ["deadwind pass"]        = "Eastern Kingdoms",
    ["dun morogh"]           = "Eastern Kingdoms",
    ["duskwood"]             = "Eastern Kingdoms",
    ["eastern plaguelands"]  = "Eastern Kingdoms",
    ["elwynn forest"]        = "Eastern Kingdoms",
    ["hillsbrad foothills"]  = "Eastern Kingdoms",
    ["loch modan"]           = "Eastern Kingdoms",
    ["redridge mountains"]   = "Eastern Kingdoms",
    ["searing gorge"]        = "Eastern Kingdoms",
    ["silverpine forest"]    = "Eastern Kingdoms",
    ["stranglethorn vale"]   = "Eastern Kingdoms",
    ["swamp of sorrows"]     = "Eastern Kingdoms",
    ["the hinterlands"]      = "Eastern Kingdoms",
    ["tirisfal glades"]      = "Eastern Kingdoms",
    ["western plaguelands"]  = "Eastern Kingdoms",
    ["westfall"]             = "Eastern Kingdoms",
    ["wetlands"]             = "Eastern Kingdoms",
    ["the deadmines"]        = "Eastern Kingdoms",
    ["shadowfang keep"]      = "Eastern Kingdoms",
    ["the stockade"]         = "Eastern Kingdoms",
    ["gnomeregan"]           = "Eastern Kingdoms",
    ["scarlet monastery"]    = "Eastern Kingdoms",
    ["uldaman"]              = "Eastern Kingdoms",
    ["the temple of atal'hakkar"] = "Eastern Kingdoms",
    ["sunken temple"]        = "Eastern Kingdoms",
    ["blackrock depths"]     = "Eastern Kingdoms",
    ["blackrock spire"]      = "Eastern Kingdoms",
    ["stratholme"]           = "Eastern Kingdoms",
    ["scholomance"]          = "Eastern Kingdoms",

    -- Kalimdor
    ["ashenvale"]            = "Kalimdor",
    ["azshara"]              = "Kalimdor",
    ["darkshore"]            = "Kalimdor",
    ["desolace"]             = "Kalimdor",
    ["durotar"]              = "Kalimdor",
    ["dustwallow marsh"]     = "Kalimdor",
    ["felwood"]              = "Kalimdor",
    ["feralas"]              = "Kalimdor",
    ["moonglade"]            = "Kalimdor",
    ["mulgore"]              = "Kalimdor",
    ["silithus"]             = "Kalimdor",
    ["stonetalon mountains"] = "Kalimdor",
    ["tanaris"]              = "Kalimdor",
    ["teldrassil"]           = "Kalimdor",
    ["the barrens"]          = "Kalimdor",
    ["thousand needles"]     = "Kalimdor",
    ["un'goro crater"]       = "Kalimdor",
    ["winterspring"]         = "Kalimdor",
    ["ragefire chasm"]       = "Kalimdor",
    ["wailing caverns"]      = "Kalimdor",
    ["blackfathom deeps"]    = "Kalimdor",
    ["razorfen kraul"]       = "Kalimdor",
    ["razorfen downs"]       = "Kalimdor",
    ["zul'farrak"]           = "Kalimdor",
    ["maraudon"]             = "Kalimdor",
    ["dire maul"]            = "Kalimdor",
}

local finderFrame     = nil
local finderRows      = {}
local importFrame     = nil
local saveFrame       = nil
local activeContinent = "ALL"
local activeFilter    = "ALL"
local sortBy          = "gph"   -- "zone", "category", "gph"
local sortAsc         = false
local refreshQueued   = false
local searchText = ""
local levelFilter = 1
local pinnedEstimate
local LEVEL_FILTERS = {
    { label = ns.L["All Levels"] },
    { label = ns.L["My Level (±5)"] },
    { label = "1–29", minLevel = 1, maxLevel = 29 },
    { label = "30–39", minLevel = 30, maxLevel = 39 },
    { label = "40–49", minLevel = 40, maxLevel = 49 },
    { label = "50–55", minLevel = 50, maxLevel = 55 },
    { label = "56–60", minLevel = 56, maxLevel = 60 },
}
-- #endregion | Locals

-- #region | Functions
local function GetFarmContinent(farm)
    if farm.continent and farm.continent ~= "" then
        return farm.continent
    end
    local z = string.lower(strtrim(farm.zone or ""))
    return ZONE_CONTINENT[z] or "Other"
end

local function EnsureFarmsDB()
    FarmTrackerDB.customFarms = FarmTrackerDB.customFarms or {}
    return FarmTrackerDB.customFarms
end

local function SanitizeField(str)
    str = tostring(str or "")
    return string.gsub(str, "[|\r\n]", " ")
end

-- Format: FT1:<name>|<zone>|<category>|<rawGphCopper>|<itemID:qty,itemID:qty>|<routeString>
local function ExportFarmString(farm)
    local itemParts = {}
    if type(farm.items) == "table" then
        for id, qty in pairs(farm.items) do
            if tonumber(id) and tonumber(qty) and tonumber(qty) > 0 then
                table.insert(itemParts, string.format("%d:%.2f", tonumber(id), tonumber(qty)))
            end
        end
    end
    table.sort(itemParts)

    return table.concat({
        "FT1:" .. SanitizeField(farm.name),
        SanitizeField(farm.zone),
        SanitizeField(farm.category or "Other"),
        tostring(farm.rawGphCopper or 0),
        table.concat(itemParts, ","),
        SanitizeField(farm.route or ""),
    }, "|")
end

local function ParseImportString(rawText)
    local text = strtrim(rawText or "")
    if string.sub(text, 1, 4) ~= "FT1:" then
        return nil, "String must start with 'FT1:'."
    end

    local body = string.sub(text, 5)
    local parts = {}
    local startIdx = 1
    while true do
        local sep = string.find(body, "|", startIdx, true)
        if sep then
            table.insert(parts, string.sub(body, startIdx, sep - 1))
            startIdx = sep + 1
        else
            table.insert(parts, string.sub(body, startIdx))
            break
        end
    end

    if #parts < 5 then
        return nil, "Invalid farm string format."
    end

    local items = {}
    if parts[5] and parts[5] ~= "" then
        for pair in string.gmatch(parts[5], "[^,]+") do
            local idStr, qtyStr = string.match(pair, "^(%d+):(%d+%.?%d*)$")
            local id, qty = tonumber(idStr), tonumber(qtyStr)
            if id and qty and qty > 0 then
                items[id] = qty
            end
        end
    end

    return {
        name         = (parts[1] ~= "" and parts[1]) or "Imported Farm",
        zone         = (parts[2] ~= "" and parts[2]) or "Unknown",
        category     = (parts[3] ~= "" and parts[3]) or "Other",
        rawGphCopper = tonumber(parts[4]) or 0,
        items        = items,
        route        = parts[6] or "",
    }
end

local function EvaluateFarmGPH(farm, auctionPrices, vendorPrices)
    local runsPerHr = tonumber(farm.runsPerHour) or 0
    local rawGph    = (tonumber(farm.rawGphCopper) or 0) + (tonumber(farm.rawPerRunCopper) or 0) * runsPerHr
    local totalGph  = rawGph
    local breakdown = {}

    local function AddItem(itemID, qty, chance, forceVendor)
        if not itemID or qty <= 0 then return end
        local prices = forceVendor and vendorPrices or auctionPrices
        local price = prices[itemID]
        if not price then
            local name, link, _, _, _, _, _, _, _, _, sellPrice, _, _, bindType = ns.Utils.SafeGetItemInfo(itemID)
            local unitValue, source = ns.Pricing.GetEffectiveItemValue(
                itemID, link, tonumber(sellPrice) or 0, bindType == 1, forceVendor)
            price = { label = link or name or ("Item #" .. itemID), unitValue = unitValue, source = source }
            prices[itemID] = price
        end
        local lineVal = price.unitValue * qty
        totalGph = totalGph + lineVal
        table.insert(breakdown, {
            label  = price.label,
            qty    = qty,
            val    = lineVal,
            chance = chance,
            srcTag = price.source,
        })
    end

    if type(farm.items) == "table" then
        for id, qtyPerHr in pairs(farm.items) do
            AddItem(tonumber(id), tonumber(qtyPerHr) or 0)
        end
    end
    if type(farm.weightedDrops) == "table" then
        for _, drop in ipairs(farm.weightedDrops) do
            local chance = tonumber(drop.chance) or 0
            local qty = tonumber(drop.qty) or 1
            AddItem(tonumber(drop.id), runsPerHr * chance * qty, chance, drop.vendorOnly)
        end
    end

    table.sort(breakdown, function(a, b) return a.val > b.val end)
    return totalGph, breakdown, rawGph
end

local function IsPinned(farm)
    local state = ns.Tracker:GetState()
    if farm.isBuiltIn then return state.pinnedFarmName == farm.name and not state.pinnedFarmID end
    return farm.benchmarkID ~= nil and state.pinnedFarmID == farm.benchmarkID
end

function mod:GetPinnedEstimate()
    return pinnedEstimate
end

function mod:RefreshPinnedEstimate()
    local estimate
    if ns.Tracker:GetState().pinnedFarmName then
        for _, farm in ipairs(ns.BuiltInFarms) do
            if IsPinned(farm) then estimate = EvaluateFarmGPH(farm, {}, {}); break end
        end
        if not estimate then
            for _, farm in ipairs(EnsureFarmsDB()) do
                if IsPinned(farm) then estimate = EvaluateFarmGPH(farm, {}, {}); break end
            end
        end
    end
    if pinnedEstimate ~= estimate then
        pinnedEstimate = estimate
        ns.Tracker:RefreshBenchmark()
    end
end

function mod:UnpinFarm()
    local state = ns.Tracker:GetState()
    state.pinnedFarmName, state.pinnedFarmID = nil, nil
    pinnedEstimate = nil
    ns.Tracker:RefreshBenchmark()
    self:RefreshPrices()
end

local function TogglePinnedFarm(data)
    local farm = data.farm
    if IsPinned(farm) then mod:UnpinFarm(); return end
    if not farm.isBuiltIn and not farm.benchmarkID then
        local db = ns.db
        db.nextFarmBenchmarkID = (db.nextFarmBenchmarkID or 0) + 1
        farm.benchmarkID = db.nextFarmBenchmarkID
    end
    local state = ns.Tracker:GetState()
    state.pinnedFarmName = farm.name
    state.pinnedFarmID = farm.benchmarkID
    pinnedEstimate = data.gph
    ns.Tracker:RefreshBenchmark()
    mod:RefreshList()
end

local function GetFarmLevels(farm)
    local low, high = tonumber(farm.minLevel), tonumber(farm.maxLevel)
    if not low and not high then
        low, high = (farm.name or ""):lower():gsub("–", "-"):match("%(lv%s+(%d+)%s*%-%s*(%d+)%)")
        low, high = tonumber(low), tonumber(high)
    end
    if low and high then return math.min(low, high), math.max(low, high) end
    return low or high, high or low
end

local function UpdateSortHeaderLabels()
    if not finderFrame or not finderFrame.sortHeaders then return end
    local arrow = sortAsc and " ^" or " v"

    for key, btn in pairs(finderFrame.sortHeaders) do
        if key == sortBy then
            btn.txt:SetText("|cff00ccff" .. btn.baseLabel .. arrow .. "|r")
        else
            btn.txt:SetText("|cffaaaaaa" .. btn.baseLabel .. "|r")
        end
    end
end

function mod:RefreshList(themeApplied)
    if not finderFrame then return end
    local Utils = ns.Utils
    if not themeApplied then Utils.ApplyBackdropTheme(finderFrame, false, false) end
    UpdateSortHeaderLabels()

    local knownOnly = ns.db.finderKnownProfsOnly == true
    finderFrame.knownProfsCB:SetChecked(knownOnly)
    local knownProfs = knownOnly and Utils.GetKnownProfessions()
    local customFarms = EnsureFarmsDB()
    local scored      = {}
    local auctionPrices, vendorPrices = {}, {}
    local bracket = LEVEL_FILTERS[levelFilter]
    local minLevel, maxLevel = bracket.minLevel, bracket.maxLevel
    if levelFilter == 2 then
        local playerLevel = UnitLevel("player") or 1
        minLevel, maxLevel = playerLevel - 5, playerLevel + 5
    end

    local function AddFarms(list, isCustom)
        if type(list) ~= "table" then return end
        for idx, farm in ipairs(list) do
            local catMatch = false
            if activeFilter == "ALL" then
                catMatch = true
            elseif activeFilter == "CUSTOM" then
                catMatch = isCustom
            else
                catMatch = (farm.category == activeFilter)
            end

            local contMatch = (activeContinent == "ALL") or (GetFarmContinent(farm) == activeContinent)
            local profMatch = not knownOnly or not PROFESSION_CATEGORIES[farm.category] or knownProfs[farm.category]

            local low, high = GetFarmLevels(farm)
            local levelMatch = not minLevel or (low and low <= maxLevel and high >= minLevel)
            local searchMatch = searchText == "" or (farm.name or ""):lower():find(searchText, 1, true)
                or (farm.zone or ""):lower():find(searchText, 1, true)
                or (farm.category or "Other"):lower():find(searchText, 1, true)
            if catMatch and contMatch and profMatch and levelMatch and searchMatch then
                local gph, breakdown, rawGph = EvaluateFarmGPH(farm, auctionPrices, vendorPrices)
                table.insert(scored, {
                    index     = idx,
                    isCustom  = isCustom,
                    farm      = farm,
                    gph       = gph,
                    breakdown = breakdown,
                    rawGph    = rawGph,
                })
            end
        end
    end

    AddFarms(ns.BuiltInFarms, false)
    AddFarms(customFarms, true)

    table.sort(scored, function(a, b)
        if sortBy == "zone" then
            local za = string.lower(a.farm.zone or "")
            local zb = string.lower(b.farm.zone or "")
            if za ~= zb then
                if sortAsc then return za < zb else return za > zb end
            end
            return string.lower(a.farm.name or "") < string.lower(b.farm.name or "")
        elseif sortBy == "category" then
            local ca = string.lower(a.farm.category or "")
            local cb = string.lower(b.farm.category or "")
            if ca ~= cb then
                if sortAsc then return ca < cb else return ca > cb end
            end
            if a.gph ~= b.gph then return a.gph > b.gph end
            return string.lower(a.farm.name or "") < string.lower(b.farm.name or "")
        else
            if a.gph ~= b.gph then
                if sortAsc then return a.gph < b.gph else return a.gph > b.gph end
            end
            return string.lower(a.farm.name or "") < string.lower(b.farm.name or "")
        end
    end)

    if #scored == 0 then
        if activeFilter == "CUSTOM" then
            finderFrame.emptyText:SetText("No custom farms yet. Click '+' in Session History or Import a farm string.")
        else
            finderFrame.emptyText:SetText("No farms match the current filters.")
        end
        finderFrame.emptyText:SetText(ns.L["No farms match the current filters."])
        finderFrame.emptyText:Show()
    else
        finderFrame.emptyText:Hide()
    end

    local rowHeight = 24
    for i, data in ipairs(scored) do
        local row = finderRows[i]
        if not row then
            row = CreateFrame("Button", nil, finderFrame.scrollChild)
            Utils.AnchorListRow(row, finderFrame.scrollChild, i, rowHeight)

            local bg = row:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.04 or 0.0)
            row.bg = bg

            local hl = row:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(0.2, 0.5, 0.8, 0.25)

            local delBtn = CreateFrame("Button", nil, row)
            delBtn:SetSize(16, 16)
            delBtn:SetPoint("RIGHT", -2, 0)
            delBtn:SetNormalFontObject("GameFontHighlightSmall")
            delBtn:SetText("|cffff5555x|r")
            delBtn:SetScript("OnClick", function(self)
                local data = self:GetParent().scoredData
                table.remove(EnsureFarmsDB(), data.index)
                if IsPinned(data.farm) then mod:UnpinFarm() else mod:RefreshList() end
            end)
            row.delBtn = delBtn

            local expBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
            expBtn:SetSize(44, 18)
            expBtn:SetPoint("RIGHT", delBtn, "LEFT", -4, 0)
            expBtn:SetNormalFontObject("GameFontHighlightSmall")
            expBtn:SetText("Share")
            expBtn:SetScript("OnClick", function(self)
                local farm = self:GetParent().scoredData.farm
                Utils.ShowCopyPopup(ExportFarmString(farm), "|cff00ccffExport Farm String|r")
            end)
            row.expBtn = expBtn

            local routeBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
            routeBtn:SetSize(44, 18)
            routeBtn:SetPoint("RIGHT", expBtn, "LEFT", -4, 0)
            routeBtn:SetNormalFontObject("GameFontHighlightSmall")
            routeBtn:SetText("|cff00ff00Route|r")
            routeBtn:SetScript("OnClick", function(self)
                local farm = self:GetParent().scoredData.farm
                Utils.ShowCopyPopup(farm.route, "|cff00ff00Copy Routes String (RoutesImportExport)|r")
            end)
            row.routeBtn = routeBtn

            local pinBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
            pinBtn:SetSize(48, 18)
            pinBtn:SetPoint("RIGHT", routeBtn, "LEFT", -4, 0)
            pinBtn:SetNormalFontObject("GameFontHighlightSmall")
            pinBtn:SetScript("OnClick", function(self) TogglePinnedFarm(self:GetParent().scoredData) end)
            row.pinBtn = pinBtn

            local gphTxt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            gphTxt:SetPoint("RIGHT", pinBtn, "LEFT", -8, 0)
            gphTxt:SetWidth(92)
            gphTxt:SetJustifyH("RIGHT")
            row.gphTxt = gphTxt

            local catTxt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            catTxt:SetPoint("RIGHT", gphTxt, "LEFT", -6, 0)
            catTxt:SetWidth(68)
            catTxt:SetJustifyH("RIGHT")
            row.catTxt = catTxt

            local nameTxt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            nameTxt:SetPoint("LEFT", 4, 0)
            nameTxt:SetPoint("RIGHT", catTxt, "LEFT", -6, 0)
            nameTxt:SetJustifyH("LEFT")
            nameTxt:SetWordWrap(false)
            row.nameTxt = nameTxt

            row:SetScript("OnEnter", function(self)
                local d = self.scoredData
                if not d then return end
                local fm = d.farm
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                local tag = d.isCustom and " |cff00ff00[Custom]|r" or ""
                GameTooltip:AddLine(string.format("|cff00ccff%s|r  |cffaaaaaa(%s)|r%s", fm.name or "Farm", fm.zone or "Unknown", tag), 1, 1, 1)
                GameTooltip:AddDoubleLine("Continent:", GetFarmContinent(fm), 0.7, 0.7, 0.7, 1, 1, 1)
                GameTooltip:AddDoubleLine("Category:", fm.category or "Other", 0.7, 0.7, 0.7, 1, 1, 1)
                local low, high = GetFarmLevels(fm)
                if low then GameTooltip:AddDoubleLine(ns.L["Levels"], low .. "–" .. high) end
                GameTooltip:AddDoubleLine("|cff00ccffLive Est. Gold / Hr:|r", Utils.FormatMoneyUI(d.gph) .. "/hr", 0, 0.8, 1, 1, 1, 1)
                GameTooltip:AddLine(" ")
                local runsPerHr = tonumber(fm.runsPerHour) or 0
                if runsPerHr > 0 then
                    GameTooltip:AddLine(string.format("Assumed Pace: %.1f runs / hr", runsPerHr), 0.7, 0.7, 0.7)
                end
                if d.rawGph > 0 then
                    GameTooltip:AddDoubleLine("Raw / Trash Coin / Hr:", Utils.FormatMoneyUI(d.rawGph), 0.7, 0.7, 0.7, 1, 1, 1)
                end
                for idxB, b in ipairs(d.breakdown) do
                    if idxB <= 12 then
                        local qtyText = b.chance and string.format("(%.0f%%/run -> %.2f/hr)", b.chance * 100, b.qty)
                            or string.format("x%.1f/hr", b.qty)
                        local sourceTag = b.srcTag == "DE" and " |cffc080ff[DE]|r" or ""
                        GameTooltip:AddDoubleLine(
                            string.format("%s |cffaaaaaa%s|r%s", b.label, qtyText, sourceTag),
                            Utils.FormatMoneyUI(b.val),
                            1, 1, 1, 1, 1, 1
                        )
                    end
                end
                if #d.breakdown > 12 then
                    GameTooltip:AddLine(string.format("|cffaaaaaa...and %d more items|r", #d.breakdown - 12))
                end
                if fm.route and fm.route ~= "" then
                    GameTooltip:AddLine(" ")
                    GameTooltip:AddLine("|cff00ff00Routes string attached|r — click |cffffffffRoute|r to copy for RoutesImportExport.")
                end
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function() GameTooltip:Hide() end)

            finderRows[i] = row
        end

        local fm = data.farm
        row.scoredData = data
        local pinned = IsPinned(fm)
        if pinned then row.bg:SetColorTexture(0.1, 0.55, 0.4, 0.35)
        else row.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.04 or 0.0) end
        row.pinBtn:SetText(pinned and ns.L["Unpin"] or ns.L["Pin"])

        local prefix = data.isCustom and "|cff00ff00*|r " or ""
        row.nameTxt:SetText(string.format("%s%s |cffaaaaaa(%s)|r", prefix, fm.name or "Farm", fm.zone or ""))
        row.catTxt:SetText("|cffcccccc" .. (fm.category or "Other") .. "|r")
        row.gphTxt:SetText(Utils.FormatMoneyUI(data.gph) .. "/hr")

        if fm.route and fm.route ~= "" then
            row.routeBtn:Show()
        else
            row.routeBtn:Hide()
        end

        if data.isCustom then
            row.expBtn:Show()
            row.delBtn:Show()
        else
            row.expBtn:Hide()
            row.delBtn:Hide()
        end

        row:Show()
    end

    for i = #scored + 1, #finderRows do
        finderRows[i].scoredData = nil
        finderRows[i]:Hide()
    end

    finderFrame.scrollChild:SetHeight(math.max(#scored * rowHeight, 1))
end

local function ShowImportModal()
    if not importFrame then
        local im = CreateFrame("Frame", "FarmTrackerImportFrame", UIParent, "BackdropTemplate")
        tinsert(UISpecialFrames, "FarmTrackerImportFrame")
        im:SetSize(440, 148)
        im:SetPoint("CENTER")
        im:SetFrameStrata("FULLSCREEN_DIALOG")
        im:SetToplevel(true)
        im:SetMovable(true)
        im:EnableMouse(true)
        im:RegisterForDrag("LeftButton")
        im:SetClampedToScreen(true)
        im:SetScript("OnDragStart", im.StartMoving)
        im:SetScript("OnDragStop", im.StopMovingOrSizing)

        local title = im:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOPLEFT", 12, -10)
        title:SetText("|cff00ccffImport Farm String|r  |cffaaaaaa(Paste FT1:... string)|r")

        local ebBg = CreateFrame("Frame", nil, im, "BackdropTemplate")
        ebBg:SetPoint("TOPLEFT", 12, -30)
        ebBg:SetPoint("BOTTOMRIGHT", -12, 42)
        ebBg:SetBackdrop({
            bgFile   = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            tile     = false,
            edgeSize = 1,
        })
        ebBg:SetBackdropColor(0, 0, 0, 0.5)
        ebBg:SetBackdropBorderColor(0.3, 0.3, 0.35, 1)

        local eb = CreateFrame("EditBox", nil, ebBg)
        eb:SetPoint("TOPLEFT", 6, -6)
        eb:SetPoint("BOTTOMRIGHT", -6, 6)
        eb:SetMultiLine(true)
        eb:SetFontObject("GameFontHighlightSmall")
        eb:SetAutoFocus(false)
        eb:SetScript("OnEscapePressed", function() im:Hide() end)
        im.editBox = eb

        local okBtn = CreateFrame("Button", nil, im, "UIPanelButtonTemplate")
        okBtn:SetSize(96, 22)
        okBtn:SetPoint("BOTTOMLEFT", 12, 12)
        okBtn:SetText("|cff00ff00Import|r")
        okBtn:SetScript("OnClick", function()
            local farm, err = ParseImportString(im.editBox:GetText())
            if not farm then
                ns:Print(ns.Colors.red .. tostring(err) .. ns.Colors.reset)
                return
            end
            table.insert(EnsureFarmsDB(), farm)
            im:Hide()
            ns:Print("Imported farm: |cff00ccff" .. farm.name .. "|r.")
            mod:RefreshList()
        end)

        local cancelBtn = CreateFrame("Button", nil, im, "UIPanelButtonTemplate")
        cancelBtn:SetSize(96, 22)
        cancelBtn:SetPoint("BOTTOMRIGHT", -12, 12)
        cancelBtn:SetText("Cancel")
        cancelBtn:SetScript("OnClick", function() im:Hide() end)

        im:Hide()
        importFrame = im
    end

    ns.Utils.ApplyBackdropTheme(importFrame, false, false)
    importFrame.editBox:SetText("")
    importFrame:Show()
    importFrame:Raise()
    importFrame.editBox:SetFocus()
end

function mod:PromptSaveFromHistory(entry)
    if not entry then return end

    if not saveFrame then
        local sf = CreateFrame("Frame", "FarmTrackerSaveFarmFrame", UIParent, "BackdropTemplate")
        tinsert(UISpecialFrames, "FarmTrackerSaveFarmFrame")
        sf:SetSize(370, 212)
        sf:SetPoint("CENTER")
        sf:SetFrameStrata("FULLSCREEN_DIALOG")
        sf:SetToplevel(true)
        sf:SetMovable(true)
        sf:EnableMouse(true)
        sf:RegisterForDrag("LeftButton")
        sf:SetClampedToScreen(true)
        sf:SetScript("OnDragStart", sf.StartMoving)
        sf:SetScript("OnDragStop", sf.StopMovingOrSizing)

        local title = sf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOPLEFT", 14, -12)
        title:SetText("|cff00ccffSave History Run as Farm|r")

        local nameLbl = sf:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nameLbl:SetPoint("TOPLEFT", 14, -38)
        nameLbl:SetText("Farm Name:")

        local nameBox = CreateFrame("EditBox", "FarmTrackerSaveFarmName", sf, "InputBoxTemplate")
        nameBox:SetSize(230, 20)
        nameBox:SetPoint("TOPRIGHT", -14, -34)
        nameBox:SetAutoFocus(false)
        sf.nameBox = nameBox

        local catLbl = sf:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        catLbl:SetPoint("TOPLEFT", 14, -66)
        catLbl:SetText("Category:")

        sf.catBtns = {}
        local function SelectCat(catKey)
            sf.selectedCat = catKey
            for _, b in ipairs(sf.catBtns) do
                if b.catKey == catKey then
                    b:SetText("|cff00ccff" .. b.catLabel .. "|r")
                else
                    b:SetText("|cffcccccc" .. b.catLabel .. "|r")
                end
            end
        end
        sf.SelectCat = SelectCat

        for i, cat in ipairs(SAVE_CATEGORIES) do
            local col    = (i - 1) % 4
            local rowIdx = math.floor((i - 1) / 4)
            local b = CreateFrame("Button", nil, sf, "UIPanelButtonTemplate")
            b:SetSize(60, 20)
            b:SetPoint("TOPLEFT", 104 + (col * 64), -62 - (rowIdx * 24))
            b:SetNormalFontObject("GameFontHighlightSmall")
            b.catKey   = cat.key
            b.catLabel = cat.label
            b:SetScript("OnClick", function() SelectCat(cat.key) end)
            table.insert(sf.catBtns, b)
        end

        local routeLbl = sf:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        routeLbl:SetPoint("TOPLEFT", 14, -120)
        routeLbl:SetText("Optional Routes String |cffaaaaaa(RoutesImportExport):|r")

        local routeBox = CreateFrame("EditBox", "FarmTrackerSaveFarmRoute", sf, "InputBoxTemplate")
        routeBox:SetSize(336, 20)
        routeBox:SetPoint("TOPLEFT", 18, -138)
        routeBox:SetAutoFocus(false)
        sf.routeBox = routeBox

        local yields = sf:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        yields:SetPoint("TOPLEFT", 14, -166)
        sf.yields = yields

        local saveBtn = CreateFrame("Button", nil, sf, "UIPanelButtonTemplate")
        saveBtn:SetSize(100, 22)
        saveBtn:SetPoint("BOTTOMLEFT", 14, 12)
        saveBtn:SetText("|cff00ff00Save Farm|r")
        sf.saveBtn = saveBtn

        local cancelBtn = CreateFrame("Button", nil, sf, "UIPanelButtonTemplate")
        cancelBtn:SetSize(100, 22)
        cancelBtn:SetPoint("BOTTOMRIGHT", -14, 12)
        cancelBtn:SetText("Cancel")
        cancelBtn:SetScript("OnClick", function() sf:Hide() end)

        sf:Hide()
        saveFrame = sf
    end

    ns.Utils.ApplyBackdropTheme(saveFrame, false, false)
    saveFrame.nameBox:SetText(entry.zone or "Custom Farm")
    saveFrame.routeBox:SetText("")
    saveFrame.SelectCat(entry.dungeonMode and "Dungeon" or "Mob Grind")

    local hours = math.max((entry.duration or 60) / 3600, 1 / 3600)
    local hourlyItems, itemTypes = {}, 0
    if type(entry.items) == "table" then
        for id, count in pairs(entry.items) do
            if tonumber(id) and (tonumber(count) or 0) > 0 then
                hourlyItems[tonumber(id)] = tonumber(count) / hours
                itemTypes = itemTypes + 1
            end
        end
    end
    local rawGph = (entry.rawCopper or 0) / hours
    saveFrame.yields:SetText(string.format(ns.L["Raw per hour: %s   |   Item types: %d"], ns.Utils.FormatMoneyUI(rawGph), itemTypes))

    saveFrame.saveBtn:SetScript("OnClick", function()
        local cleanName = strtrim(saveFrame.nameBox:GetText() or "")
        local farm = {
            name         = (cleanName ~= "" and cleanName) or (entry.zone or "Custom Farm"),
            zone         = entry.zone or "Unknown",
            category     = saveFrame.selectedCat or "Other",
            rawGphCopper = rawGph,
            items        = hourlyItems,
            route        = strtrim(saveFrame.routeBox:GetText() or ""),
        }

        table.insert(EnsureFarmsDB(), farm)
        saveFrame:Hide()
        ns:Print("Saved |cff00ccff" .. farm.name .. "|r to Farm Finder (" .. farm.category .. ").")
        if finderFrame and finderFrame:IsShown() then
            mod:RefreshList()
        end
    end)

    saveFrame:Show()
    saveFrame:Raise()
    saveFrame.nameBox:SetFocus()
    saveFrame.nameBox:HighlightText()
end

local function CreateFinderUI()
    if finderFrame then return finderFrame end

    local f = CreateFrame("Frame", "FarmTrackerFarmFinderFrame", UIParent, "BackdropTemplate")
    tinsert(UISpecialFrames, "FarmTrackerFarmFinderFrame")
    f:SetSize(652, 457)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true)
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 14, -12)
    title:SetText("|cff00ccffFarm|r Finder")

    local closeBtn = CreateFrame("Button", nil, f)
    closeBtn:SetSize(20, 20)
    closeBtn:SetPoint("TOPRIGHT", -8, -8)
    closeBtn:SetNormalFontObject("GameFontNormal")
    closeBtn:SetText("|cffff5555X|r")
    closeBtn:SetScript("OnClick", function() f:Hide() end)

    local div1 = f:CreateTexture(nil, "ARTWORK")
    div1:SetColorTexture(0.25, 0.25, 0.3, 0.8)
    div1:SetSize(572, 1)
    div1:SetPoint("TOP", 0, -34)

    -- Continent Filter Bar (Larger buttons above categories)
    f.contBtns = {}
    local function SetContinent(contKey, initializing)
        activeContinent = contKey
        for _, b in ipairs(f.contBtns) do
            if b.contKey == contKey then
                b:SetText("|cffffd700" .. b.contLabel .. "|r")
                b:Disable()
            else
                b:SetText("|cffcccccc" .. b.contLabel .. "|r")
                b:Enable()
            end
        end
        if not initializing then mod:RefreshList() end
    end

    for i, cont in ipairs(CONTINENTS) do
        local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        b:SetSize(186, 24)
        b:SetPoint("TOPLEFT", 14 + ((i - 1) * 193), -40)
        b:SetNormalFontObject("GameFontNormal")
        b:SetDisabledFontObject("GameFontNormal")
        b.contKey   = cont.key
        b.contLabel = cont.label
        b:SetScript("OnClick", function() SetContinent(cont.key) end)
        table.insert(f.contBtns, b)
    end

    -- Category Filter Buttons (9 tabs)
    f.filterBtns = {}
    local function SetFilter(catKey, initializing)
        activeFilter = catKey
        for _, b in ipairs(f.filterBtns) do
            if b.catKey == catKey then
                b:SetText("|cff00ccff" .. b.catLabel .. "|r")
                b:Disable()
            else
                b:SetText("|cffcccccc" .. b.catLabel .. "|r")
                b:Enable()
            end
        end
        if not initializing then mod:RefreshList() end
    end

    for i, cat in ipairs(CATEGORIES) do
        local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        b:SetSize(60, 20)
        b:SetPoint("TOPLEFT", 14 + ((i - 1) * 64), -70)
        b:SetNormalFontObject("GameFontHighlightSmall")
        b:SetDisabledFontObject("GameFontHighlightSmall")
        b.catKey   = cat.key
        b.catLabel = cat.label
        b:SetScript("OnClick", function() SetFilter(cat.key) end)
        table.insert(f.filterBtns, b)
    end

    local div2 = f:CreateTexture(nil, "ARTWORK")
    div2:SetColorTexture(0.25, 0.25, 0.3, 0.8)
    div2:SetSize(572, 1)
    div2:SetPoint("TOP", 0, -94)

    -- Sortable Column Headers
    f.sortHeaders = {}
    local function CreateSortHeader(key, label, width, justify, defaultAsc)
        local btn = CreateFrame("Button", nil, f)
        btn:SetSize(width, 18)
        btn.baseLabel = label

        local hl = btn:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(0.2, 0.5, 0.8, 0.2)

        local txt = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        txt:SetAllPoints()
        txt:SetJustifyH(justify)
        txt:SetText("|cffaaaaaa" .. label .. "|r")
        btn.txt = txt

        btn:SetScript("OnClick", function()
            if sortBy == key then
                sortAsc = not sortAsc
            else
                sortBy  = key
                sortAsc = defaultAsc
            end
            mod:RefreshList()
        end)

        f.sortHeaders[key] = btn
        return btn
    end

    local colGph = CreateSortHeader("gph", "Gold / Hr", 92, "RIGHT", false)
    colGph:SetPoint("TOPRIGHT", -206, -125)

    local colCat = CreateSortHeader("category", "Category", 68, "RIGHT", true)
    colCat:SetPoint("RIGHT", colGph, "LEFT", -6, 0)

    local colZone = CreateSortHeader("zone", "Farm / Zone", 260, "LEFT", true)
    colZone:SetPoint("TOPLEFT", 14, -125)

    local div3 = f:CreateTexture(nil, "ARTWORK")
    div3:SetColorTexture(0.25, 0.25, 0.3, 0.8)
    div3:SetSize(572, 1)
    div3:SetPoint("TOP", 0, -145)

    local search = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    search:SetSize(195, 20)
    search:SetPoint("TOPLEFT", 20, -99)
    search:SetAutoFocus(false)
    search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    search:SetScript("OnTextChanged", function(self)
        searchText = strtrim(self:GetText()):lower()
        mod:RefreshList()
    end)
    local clearSearch = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    clearSearch:SetSize(20, 20)
    clearSearch:SetPoint("LEFT", search, "RIGHT", 5, 0)
    clearSearch:SetText("x")
    clearSearch:SetScript("OnClick", function() search:SetText(""); search:ClearFocus() end)
    local searchLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    searchLabel:SetPoint("LEFT", clearSearch, "RIGHT", 8, 0)
    searchLabel:SetText(ns.L["Search Farms"])

    local levels = CreateFrame("Frame", "FarmTrackerFinderLevels", f, "UIDropDownMenuTemplate")
    levels:SetPoint("TOPRIGHT", -14, -94)
    UIDropDownMenu_SetWidth(levels, 125)
    UIDropDownMenu_Initialize(levels, function()
        for index, bracket in ipairs(LEVEL_FILTERS) do
            local info = UIDropDownMenu_CreateInfo()
            info.text, info.arg1, info.checked = bracket.label, index, index == levelFilter
            info.func = function(_, selected)
                levelFilter = selected
                UIDropDownMenu_SetText(levels, LEVEL_FILTERS[selected].label)
                mod:RefreshList()
            end
            UIDropDownMenu_AddButton(info)
        end
    end)
    UIDropDownMenu_SetText(levels, LEVEL_FILTERS[levelFilter].label)

    local scrollFrame = CreateFrame("ScrollFrame", "FarmTrackerFinderScroll", f, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", 10, -149)
    scrollFrame:SetPoint("BOTTOMRIGHT", -32, 42)

    local scrollChild = CreateFrame("Frame", nil, scrollFrame)
    scrollChild:SetWidth(604)
    scrollChild:SetHeight(1)
    scrollFrame:SetScrollChild(scrollChild)

    f.scrollFrame = scrollFrame
    f.scrollChild = scrollChild

    local emptyText = f:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    emptyText:SetPoint("CENTER", 0, -10)
    emptyText:SetText("No farms saved yet. Click '+' in Session History or Import a farm string.")
    f.emptyText = emptyText

    local importBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    importBtn:SetSize(104, 22)
    importBtn:SetPoint("BOTTOMLEFT", 14, 12)
    importBtn:SetText("|cff00ff00Import Farm|r")
    importBtn:SetScript("OnClick", ShowImportModal)

    local refreshBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    refreshBtn:SetSize(114, 22)
    refreshBtn:SetPoint("LEFT", importBtn, "RIGHT", 8, 0)
    refreshBtn:SetText("Refresh Prices")
    refreshBtn:SetScript("OnClick", function() mod:RefreshPrices() end)

    local knownProfsCB = CreateFrame("CheckButton", "FarmTrackerFinderKnownProfsCB", f, "UICheckButtonTemplate")
    knownProfsCB:SetSize(22, 22)
    knownProfsCB:SetPoint("LEFT", refreshBtn, "RIGHT", 10, 0)
    local knownProfsLabel = knownProfsCB:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    knownProfsLabel:SetPoint("LEFT", knownProfsCB, "RIGHT", 4, 0)
    knownProfsLabel:SetText("Known Profs Only")
    knownProfsCB:SetHitRectInsets(0, -(knownProfsLabel:GetStringWidth() + 4), 0, 0)
    knownProfsCB:SetScript("OnClick", function(self)
        ns.db.finderKnownProfsOnly = self:GetChecked() and true or false
        ns.Profiles.SyncCurrentProfileFromDB()
        mod:RefreshList()
    end)
    ns.Utils.SkinCheckbox(knownProfsCB)
    f.knownProfsCB = knownProfsCB

    local doneBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    doneBtn:SetSize(96, 22)
    doneBtn:SetPoint("BOTTOMRIGHT", -14, 12)
    doneBtn:SetText("Close")
    doneBtn:SetScript("OnClick", function() f:Hide() end)

    f:Hide()
    finderFrame = f
    ns.Utils.ApplyBackdropTheme(f, false, false)
    SetContinent("ALL", true)
    SetFilter("ALL", true)
    return f
end

function mod:RefreshTheme()
    if finderFrame then ns.Utils.ApplyBackdropTheme(finderFrame, false, false) end
    if importFrame then ns.Utils.ApplyBackdropTheme(importFrame, false, false) end
    if saveFrame then ns.Utils.ApplyBackdropTheme(saveFrame, false, false) end
end

function mod:RefreshPrices()
    self:RefreshPinnedEstimate()
    if finderFrame and finderFrame:IsShown() then self:RefreshList() end
end

function mod:ToggleUI()

    if not (ns.db and ns.db.farmTimer) then
        ns:Print(ns.Colors.red .. "Farm Tracker is disabled. Enable it in /ft config." .. ns.Colors.reset)
        return
    end
    
    local f = CreateFinderUI()
    if f:IsShown() then
        f:Hide()
    else
        self:RefreshPinnedEstimate()
        self:RefreshList()
        f:Show()
        f:Raise()
    end
end
-- #endregion | Functions

-- #region | Events
function mod:OnInit()
    local cacheFrame = CreateFrame("Frame")
    cacheFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    cacheFrame:RegisterEvent("PLAYER_LEVEL_UP")
    cacheFrame:SetScript("OnEvent", function(_, event, _, success)
        local shown = finderFrame and finderFrame:IsShown()
        if event == "PLAYER_LEVEL_UP" then
            if shown and levelFilter == 2 then mod:RefreshList() end
            return
        end
        if not success or (not shown and not ns.Tracker:GetState().pinnedFarmName) then return end
        if not refreshQueued then
            refreshQueued = true
            C_Timer.After(0.25, function()
                refreshQueued = false
                mod:RefreshPrices()
            end)
        end
    end)
end
-- #endregion | Events

-- #region | Commands
ns:RegisterSlashCommand("farms", function() mod:ToggleUI() end, ns.L["Open Farm Finder."], { "farm", "finder" })
-- #endregion | Commands
