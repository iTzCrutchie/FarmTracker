-- #region | Locals
local _, ns = ...

local mod = ns:RegisterModule("Tracker", {})
ns.Tracker = mod

local BASE_FONT_SIZE = 11
local BASE_WIDTH     = 276
local BROKER_PAUSED_TEXT = "|cffffaa00|||r 00:00 | 0c/hr"
local BROKER_DISABLED_TEXT = "|cff888888Disabled|r"

local state
local lootSeq = 0

local OPENABLE_CONTAINERS = {
    [5523]  = true, [5524]  = true, [7973]  = true, [15874] = true,
    [24476] = true, [36781] = true, [45909] = true, [52340] = true,
}

local debugMode        = false
local uiFrame          = nil
local ldbObj
local activeBrokerTooltip, activeBrokerOwner
local brokerLockoutText, lockoutTextSecond
local hookedBrokerTooltips = setmetatable({}, { __mode = "k" })
local postMenu         = nil
local pendingItems     = {}
local wasInDungeon     = false
local autoPausedReason = nil
local lastXP           = 0
local lastXPMax        = 0
local lastLevel        = 0
local cachedFreeBagSlots = 0
local cachedMaxLevel   = false
local pricedAHSource, pricedVendorMode, pricedDisenchantMode, pricedBlacklist
-- #endregion | Locals

-- #region | Functions
local function CreateDefaultSessionState()
    return {
        isRunning      = false,
        isShown        = false,
        sessionTime    = 0,
        runTime        = 0,
        lastRunTime    = nil,
        fastestRunTime = nil,
        runCount       = 1,
        completedRuns  = 0,
        rawCopper      = 0,
        vendorCopper   = 0,
        ahCopper       = 0,
        sessionXP      = 0,
        lastSaveTime   = nil,
        lootLog        = {},
        sessionIgnored = {},
        runTimestamps  = {},
    }
end

state = CreateDefaultSessionState()

local function DebugPrint(msg)
    if debugMode then
        ns:Print("|cffffaa00[TrackerDebug]|r " .. tostring(msg))
    end
end

local function GetCharSessionTable()
    FarmTrackerDB.charSessions = FarmTrackerDB.charSessions or {}
    local key = ns.Utils.GetCharacterKey()
    if type(FarmTrackerDB.charSessions[key]) ~= "table" then
        FarmTrackerDB.charSessions[key] = CreateDefaultSessionState()
    end
    return FarmTrackerDB.charSessions[key]
end

local function ResetCurrentCharSessionState()
    local fresh = CreateDefaultSessionState()
    fresh.lastSaveTime = GetTime()
    fresh.pinnedFarmName = state.pinnedFarmName
    fresh.pinnedFarmID = state.pinnedFarmID
    -- Clear legacy counters when present in a saved session.
    if state.repairCopper ~= nil then fresh.repairCopper = 0 end
    if state.mobsKilled ~= nil then fresh.mobsKilled = 0 end
    local charDB = GetCharSessionTable()
    for k in pairs(charDB) do
        charDB[k] = nil
    end
    for k, v in pairs(fresh) do
        charDB[k] = v
    end
    state = charDB
    lockoutTextSecond = nil
end

function mod:GetState()
    return state
end

local function InitSavedState()
    local saved = GetCharSessionTable()
    local defaults = CreateDefaultSessionState()

    for k, defaultVal in pairs(defaults) do
        if saved[k] == nil then
            saved[k] = (type(defaultVal) == "table") and {} or defaultVal
        end
    end

    if type(saved.lootLog) ~= "table" then saved.lootLog = {} end
    if type(saved.sessionIgnored) ~= "table" then saved.sessionIgnored = {} end
    if type(saved.runTimestamps) ~= "table" then saved.runTimestamps = {} end

    state = saved
    for _, entry in pairs(state.lootLog) do
        lootSeq = math.max(lootSeq, tonumber(entry.lastLootSeq) or 0)
    end

    if state.isRunning and state.lastSaveTime then
        local delta = GetTime() - state.lastSaveTime
        if delta > 0 and delta < 300 then
            state.sessionTime = state.sessionTime + delta
            if ns.db.timerDungeonMode ~= false then
                state.runTime = state.runTime + delta
            end
        end
    end
    state.lastSaveTime = GetTime()
end

local function IsDungeonMode()
    if ns.db.timerDungeonMode == nil then ns.db.timerDungeonMode = true end
    return ns.db.timerDungeonMode
end

local function RepriceLootEntry(entry, itemID)
    local previous = entry.ahUnit or 0
    local unitBest, srcTag, _, unitDE = ns.Pricing.GetEffectiveItemValue(
        itemID, entry.link, entry.vendorUnit or 0, entry.isBoP, false)
    entry.ahUnit = unitBest
    entry.deUnit = unitDE
    entry.valTag = srcTag
    return unitBest, unitBest - previous
end

local function RecalculateLootTotals()
    local Pricing     = ns.Pricing
    local totalVendor = 0
    local totalAH     = 0

    for key, entry in pairs(state.lootLog) do
        local itemID = entry.itemID or tonumber(key)
        if not Pricing.IsItemBlocked(itemID or key, state.sessionIgnored) then
            local unitBest    = RepriceLootEntry(entry, itemID)
            local count      = entry.count or 1
            totalVendor      = totalVendor + (entry.vendorUnit or 0) * count
            totalAH          = totalAH + (unitBest * count)
        end
    end

    state.vendorCopper = totalVendor
    state.ahCopper     = totalAH
    pricedAHSource = ns.db.ahPriceSource
    pricedVendorMode = Pricing.IsVendorOnlyMode()
    pricedDisenchantMode = not pricedVendorMode and Pricing.ShouldUseDisenchantValue()
    pricedBlacklist = ns.db.globalBlacklist
end

local function GetNextLockoutSlotRemaining(now)
    now = now or time()
    local cutoff = now - 3600
    local timestamps = state.runTimestamps
    local count = 0
    local oldest
    for index, timestamp in ipairs(timestamps) do
        if timestamp > cutoff then
            count = count + 1
            if not oldest or timestamp < oldest then oldest = timestamp end
            if count ~= index then timestamps[count] = timestamp end
        end
    end
    for index = #timestamps, count + 1, -1 do
        timestamps[index] = nil
    end
    return count, oldest and math.max(0, 3600 - (now - oldest)) or 0
end

local function StartNextRun()
    if not IsDungeonMode() then return end
    if state.runTime > 3 then
        state.lastRunTime = state.runTime
        if not state.fastestRunTime or state.runTime < state.fastestRunTime then
            state.fastestRunTime = state.runTime
        end
        state.completedRuns = state.completedRuns + 1
        state.runCount      = state.runCount + 1
        table.insert(state.runTimestamps, time())
        lockoutTextSecond = nil
    end
    state.runTime = 0
end

local function ApplyTheme()
    local Utils = ns.Utils
    Utils.ApplyBackdropTheme(uiFrame, false, true, { bottomBar = 36 })
    Utils.ApplyBackdropTheme(uiFrame and uiFrame.lootToggleBtn, true, true)
    Utils.ApplyBackdropTheme(postMenu, true, false)
    if uiFrame and uiFrame.goalBar then
        uiFrame.goalBar:SetStatusBarTexture(Utils.GetSelectedBarTexturePath())
    end
    if ns.LootWindow then ns.LootWindow:ApplyTheme() end
end

local function ApplyLockState()
    if not uiFrame then return end
    local locked    = (ns.db.timerLocked == true)
    local clickThru = locked and (ns.db.compactMode == true) and (ns.db.compactClickThru == true)

    uiFrame:EnableMouse(not clickThru)

    if uiFrame.resizeBtn then
        if locked then uiFrame.resizeBtn:Hide() else uiFrame.resizeBtn:Show() end
    end

    if uiFrame.lockBtn then
        if locked then
            uiFrame.lockBtn:SetNormalTexture("Interface\\Buttons\\LockButton-Locked-Up")
            uiFrame.lockBtn:SetPushedTexture("Interface\\Buttons\\LockButton-Locked-Down")
        else
            uiFrame.lockBtn:SetNormalTexture("Interface\\Buttons\\LockButton-Unlocked-Up")
            uiFrame.lockBtn:SetPushedTexture("Interface\\Buttons\\LockButton-Unlocked-Down")
        end
    end
end

local function ApplyFontSize()
    if not uiFrame then return end

    local fontSize = ns.Utils.Clamp(tonumber(ns.db.timerFontSize) or BASE_FONT_SIZE, 6, 72)
    local scalePct = ns.Utils.Clamp(tonumber(ns.db.timerWindowScale) or 100, 30, 300)

    local fontPath = ns.Utils.GetSelectedFontPath()

    uiFrame.title:SetFont(fontPath, fontSize + 2, "OUTLINE")
    uiFrame.sessionTimerText:SetFont(fontPath, fontSize + 5, "OUTLINE")
    uiFrame.runTimerText:SetFont(fontPath, fontSize + 5, "OUTLINE")
    uiFrame.sessionLabel:SetFont(fontPath, fontSize, "")
    uiFrame.runLabel:SetFont(fontPath, fontSize, "")
    uiFrame.valModeLbl:SetFont(fontPath, fontSize, "")
    if uiFrame.compactText then uiFrame.compactText:SetFont(fontPath, fontSize + 1, "OUTLINE") end
    uiFrame.benchmark.benchLabel:SetFont(fontPath, fontSize, "")
    uiFrame.benchmark.benchVal:SetFont(fontPath, fontSize, "")
    if uiFrame.goalBar and uiFrame.goalBar.text then
        uiFrame.goalBar.text:SetFont(fontPath, math.max(8, fontSize - 1), "OUTLINE")
    end

    for _, row in ipairs(uiFrame.allStatRows) do
        row.lbl:SetFont(fontPath, fontSize, "")
        row.val:SetFont(fontPath, fontSize, "")
    end

    if ns.LootWindow then ns.LootWindow:ApplyFont(fontPath) end

    local requiredWidth = math.max(BASE_WIDTH, math.floor(BASE_WIDTH * (fontSize / BASE_FONT_SIZE) + 0.5))
    uiFrame:SetWidth(requiredWidth)
    if uiFrame.div1 then uiFrame.div1:SetWidth(requiredWidth - 20) end
    if uiFrame.div2 then uiFrame.div2:SetWidth(requiredWidth - 20) end
    if uiFrame.div3 then uiFrame.div3:SetWidth(requiredWidth - 20) end
    if uiFrame.goalBar then uiFrame.goalBar:SetWidth(requiredWidth - 24) end

    local newScale = scalePct / 100
    local oldScale = uiFrame:GetScale() or 1
    if math.abs(newScale - oldScale) > 0.001 then
        local left = uiFrame:GetLeft()
        local top  = uiFrame:GetTop()
        uiFrame:SetScale(newScale)
        if left and top then
            local screenLeft = left * oldScale
            local screenTop  = top * oldScale
            uiFrame:ClearAllPoints()
            uiFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", screenLeft / newScale, screenTop / newScale)
            ns.db.timerPos = {
                point = "TOPLEFT",
                x     = screenLeft / newScale,
                y     = screenTop / newScale,
            }
        end
    end
end

local function ApplyLayoutMode()
    if not uiFrame then return end
    lockoutTextSecond = nil

    local compact     = (ns.db.compactMode == true)
    local dungeonMode = IsDungeonMode()
    local maxLvl      = cachedMaxLevel
    local fontSize    = tonumber(ns.db.timerFontSize) or BASE_FONT_SIZE
    local showBenchmark = state.pinnedFarmName ~= nil
    uiFrame.benchmark:SetShown(showBenchmark)
    uiFrame.benchmark:ClearAllPoints()
    uiFrame.benchmark:SetHeight(math.max(16, fontSize + 5))

    uiFrame.dungeonCheck:SetChecked(dungeonMode)
    if uiFrame.compactBtn then
        uiFrame.compactBtn:SetText(compact and "|cff00ff00+|r" or "|cff00ccff-|r")
    end

    if compact then
        uiFrame.dungeonCheck:Hide()
        uiFrame.dungeonCheckLbl:Hide()
        uiFrame.lootToggleBtn:Hide()
        uiFrame.sessionLabel:Hide()
        uiFrame.sessionTimerText:Hide()
        uiFrame.vDiv:Hide()
        uiFrame.runLabel:Hide()
        uiFrame.runTimerText:Hide()
        uiFrame.lapBtn:Hide()
        uiFrame.div2:Hide()
        uiFrame.div3:Hide()
        uiFrame.valModeLbl:Hide()
        uiFrame.valModeBtn:Hide()
        uiFrame.goalBar:Hide()
        uiFrame.startBtn:Hide()
        uiFrame.resetBtn:Hide()
        uiFrame.postBtn:Hide()
        for _, row in ipairs(uiFrame.allStatRows) do
            row.lbl:Hide()
            row.val:Hide()
        end

        uiFrame.compactText:Show()
        uiFrame.benchmark:SetPoint("TOPLEFT", 12, -(fontSize + 37))
        uiFrame.benchmark:SetPoint("TOPRIGHT", -12, -(fontSize + 37))
        uiFrame:SetHeight(math.max(52, fontSize + 38) + (showBenchmark and fontSize + 10 or 0))
        return
    end

    uiFrame.compactText:Hide()
    uiFrame.dungeonCheck:Show()
    uiFrame.dungeonCheckLbl:Show()
    uiFrame.lootToggleBtn:Show()
    uiFrame.sessionLabel:Show()
    uiFrame.sessionTimerText:Show()
    uiFrame.div2:Show()
    uiFrame.div3:Show()
    uiFrame.valModeLbl:Show()
    uiFrame.valModeBtn:Show()
    uiFrame.startBtn:Show()
    uiFrame.resetBtn:Show()
    uiFrame.postBtn:Show()

    local rowStep = math.max(16, fontSize + 5)
    local y = 0

    if dungeonMode then
        uiFrame.sessionLabel:ClearAllPoints()
        uiFrame.sessionLabel:SetPoint("TOP", -62, -32)
        uiFrame.sessionTimerText:ClearAllPoints()
        uiFrame.sessionTimerText:SetPoint("TOP", -62, -46)

        uiFrame.vDiv:Show()
        uiFrame.runLabel:Show()
        uiFrame.runTimerText:Show()
        uiFrame.lapBtn:Show()
        y = -88
    else
        uiFrame.sessionLabel:ClearAllPoints()
        uiFrame.sessionLabel:SetPoint("TOP", 0, -32)
        uiFrame.sessionTimerText:ClearAllPoints()
        uiFrame.sessionTimerText:SetPoint("TOP", 0, -46)

        uiFrame.vDiv:Hide()
        uiFrame.runLabel:Hide()
        uiFrame.runTimerText:Hide()
        uiFrame.lapBtn:Hide()
        y = -72
    end

    uiFrame.div2:ClearAllPoints()
    uiFrame.div2:SetPoint("TOP", 0, y)
    y = y - 8

    local function PlaceRow(row, visible)
        if visible then
            row.lbl:ClearAllPoints()
            row.lbl:SetPoint("TOPLEFT", 12, y)
            row.val:ClearAllPoints()
            row.val:SetPoint("TOPRIGHT", -12, y)
            row.lbl:Show()
            row.val:Show()
            y = y - rowStep
        else
            row.lbl:Hide()
            row.val:Hide()
        end
    end

    PlaceRow(uiFrame.rows.totalRuns, dungeonMode and ns.db.showTotalRuns ~= false)
    PlaceRow(uiFrame.rows.rph,       dungeonMode and ns.db.showRunsPerHour ~= false)
    PlaceRow(uiFrame.rows.lastRun,   dungeonMode)
    PlaceRow(uiFrame.rows.fastRun,   dungeonMode and ns.db.showFastestRun ~= false)
    PlaceRow(uiFrame.rows.lockout,   dungeonMode and ns.db.showLockoutWarning ~= false)

    PlaceRow(uiFrame.rows.raw,    true)
    PlaceRow(uiFrame.rows.vendor, true)
    PlaceRow(uiFrame.rows.ah,     ns.Pricing.HasAnyAHAddon())

    y = y - 2
    uiFrame.div3:ClearAllPoints()
    uiFrame.div3:SetPoint("TOP", 0, y)
    y = y - 8

    uiFrame.valModeLbl:ClearAllPoints()
    uiFrame.valModeLbl:SetPoint("TOPLEFT", 12, y - 2)
    uiFrame.valModeBtn:ClearAllPoints()
    uiFrame.valModeBtn:SetPoint("TOPRIGHT", -12, y + 1)
    y = y - 22

    PlaceRow(uiFrame.rows.total, ns.db.showTotalGold ~= false)
    PlaceRow(uiFrame.rows.gph,   true)
    if showBenchmark then
        uiFrame.benchmark:SetPoint("TOPLEFT", 12, y)
        uiFrame.benchmark:SetPoint("TOPRIGHT", -12, y)
        y = y - rowStep
    end
    PlaceRow(uiFrame.rows.xph,   (not maxLvl) and ns.db.showXpPerHour ~= false)
    PlaceRow(uiFrame.rows.ttl,   (not maxLvl) and ns.db.showTimeToLevel ~= false)
    PlaceRow(uiFrame.rows.bags,  ns.db.showBagSpace ~= false)

    if ns.db.showGoalBar then
        y = y - 4
        uiFrame.goalBar:ClearAllPoints()
        uiFrame.goalBar:SetPoint("TOP", 0, y)
        uiFrame.goalBar:Show()
        y = y - 20
    else
        uiFrame.goalBar:Hide()
    end

    local totalHeight = math.abs(y) + 40
    uiFrame:SetHeight(totalHeight)
    if ns.LootWindow then ns.LootWindow:SetHeight(totalHeight) end
end

local function FormatHourlyLockout(now)
    local runs, remaining = GetNextLockoutSlotRemaining(now)
    if runs < 4 then return "|cff00ff00Safe (" .. runs .. "/5)|r" end
    local status = runs >= 5 and "|cffff3333LOCKOUT! (5/5" or "|cffffaa00Warning (4/5"
    return string.format("%s - Next: %02d:%02d)|r", status, math.floor(remaining / 60), remaining % 60)
end

local function GetBenchmarkComparison(gphCopper)
    local finder = ns.Modules.FarmFinder
    local estimate = finder and finder:GetPinnedEstimate()
    if not estimate or estimate <= 0 then return end
    local difference = 100 * (gphCopper / estimate - 1)
    local color = difference >= 0 and "|cff00ff00" or "|cffffaa00"
    return estimate, difference, color
end

local function FormatBenchmark(gphCopper)
    local name = state.pinnedFarmName
    if not name then return end
    local estimate, difference, color = GetBenchmarkComparison(gphCopper)
    if not estimate then return string.format(ns.L["vs %s: no estimate"], name) end
    return string.format(ns.L["vs %s: %s%+.0f%%|r (est %s/hr)"], name, color, difference,
        ns.Utils.FormatMoneyUI(estimate))
end

local function GetSessionValue(useVendor)
    local itemTotal = useVendor and (state.vendorCopper or 0) or (state.ahCopper or 0)
    local netCopper = (state.rawCopper or 0) + itemTotal
    local gphCopper = state.sessionTime >= 1 and netCopper / (state.sessionTime / 3600) or 0
    return itemTotal, netCopper, gphCopper
end

local function UpdateBenchmarkRow(row, gphCopper)
    local name = state.pinnedFarmName
    if row.farmName ~= name then
        row.farmName = name
        row.benchLabel:SetText(string.format(ns.L["vs %s:"], name))
    end

    local estimate, difference, color = GetBenchmarkComparison(gphCopper)
    local percent = difference and math.floor(math.abs(difference) + 0.5)
    if row.estimate == estimate and row.percent == percent and row.deltaColor == color then return end
    row.estimate, row.percent, row.deltaColor = estimate, percent, color
    if estimate then
        local sign = difference < 0 and "-" or "+"
        row.benchVal:SetText(string.format(ns.L["%s%s%d%%|r (est %s/hr)"], color, sign, percent,
            ns.Utils.FormatMoneyUI(estimate)))
    else
        row.benchVal:SetText(ns.L["no estimate"])
    end
end

local function ShowBenchmarkTooltip(row)
    local name = state.pinnedFarmName
    if not name then return end
    local _, _, gphCopper = GetSessionValue(ns.Pricing.IsVendorOnlyMode())
    local estimate, difference, color = GetBenchmarkComparison(gphCopper)
    local money = ns.Utils.FormatMoneyUI

    GameTooltip:SetOwner(row, "ANCHOR_TOP")
    GameTooltip:SetText(name, 1, 1, 1, 1, true)
    GameTooltip:AddDoubleLine(ns.L["Your GPH"], money(gphCopper) .. "/hr")
    GameTooltip:AddDoubleLine(ns.L["Estimated GPH"], estimate and (money(estimate) .. "/hr") or ns.L["no estimate"])
    if difference then
        GameTooltip:AddDoubleLine(ns.L["Difference"], string.format("%s%+.0f%%|r", color, difference))
    end
    GameTooltip:AddLine(ns.L["Right-Click to unpin"], 0.65, 0.65, 0.65)
    GameTooltip:Show()
end

local function HideBenchmarkTooltip(row)
    if GameTooltip:GetOwner() == row then GameTooltip:Hide() end
end

local function GetRunsPerHour()
    return state.sessionTime >= 1 and (state.completedRuns or 0) / (state.sessionTime / 3600) or 0
end

local function UpdateBrokerText(sessionText, gphText)
    if not ldbObj then return end
    local status = state.isRunning and "|cff00ff00*|r " or "|cffffaa00|||r "
    ldbObj.text = status .. sessionText .. " | " .. gphText
end

local function AddBrokerLootFeed(tooltip, useVendor)
    local Utils = ns.Utils
    local minQuality = tonumber(ns.db.lootMinQuality) or 0
    -- The live loot window stores its picker selection under this older key.
    minQuality = math.max(minQuality, tonumber(ns.db.timerLootMinQual) or 0)
    local loot = {}
    for key, entry in pairs(state.lootLog) do
        local itemID = entry.itemID or tonumber(key)
        if not ns.Pricing.IsItemBlocked(itemID or key, state.sessionIgnored) then
            local quality = entry.quality
            if quality == nil and itemID then
                local _, _, itemQuality = Utils.SafeGetItemInfo(itemID)
                quality = itemQuality
            end
            if (quality or 1) >= minQuality then
                local unitValue = (useVendor and (entry.vendorUnit or 0)) or (entry.ahUnit or 0)
                local count = entry.count or 1
                loot[#loot + 1] = {
                    entry = entry, count = count, value = unitValue * count, key = key,
                    lastLooted = tonumber(entry.lastLooted) or 0,
                    lastLootSeq = tonumber(entry.lastLootSeq) or 0,
                }
            end
        end
    end

    local expanded = IsShiftKeyDown()
    local limit = expanded and 30 or 5
    tooltip:AddLine(" ")
    tooltip:AddLine(expanded and ("Live Loot Feed (Full - " .. #loot .. ")") or "Live Loot Feed (Latest 5)", 1, 0.82, 0)
    if #loot == 0 then
        tooltip:AddLine(next(state.lootLog) and "No items match the loot filter." or "No items looted yet.")
        return
    end

    table.sort(loot, function(a, b)
        if a.lastLooted ~= b.lastLooted then return a.lastLooted > b.lastLooted end
        if a.lastLootSeq ~= b.lastLootSeq then return a.lastLootSeq > b.lastLootSeq end
        if a.value ~= b.value then return a.value > b.value end
        return (a.entry.name or "") < (b.entry.name or "")
    end)
    for i = 1, math.min(#loot, limit) do
        local row = loot[i]
        local entry = row.entry
        local label = entry.link or entry.name or ("Item #" .. row.key)
        local deTag = not useVendor and entry.valTag == "DE" and " |cffc080ff[DE]|r" or ""
        tooltip:AddDoubleLine(
            string.format("|T%s:14:14:0:0:64:64:4:60:4:60|t %s x%d%s", entry.icon or 134400, label, row.count, deTag),
            Utils.FormatMoneyUI(row.value))
    end
    if #loot > limit then
        local hint = expanded and "check main Tracker Loot Window" or "Hold Shift for full list or open Tracker"
        tooltip:AddLine(string.format("|cffaaaaaa...and %d more items (%s)|r", #loot - limit, hint))
    end
end

local function PopulateBrokerTooltip(tooltip)
    local Utils = ns.Utils
    local useVendor = ns.Pricing.IsVendorOnlyMode()
    local itemTotal, netCopper, gphCopper = GetSessionValue(useVendor)
    local status = state.isRunning and "|cff00ff00Running|r" or "|cffffaa00Paused|r"
    if not ns.db.farmTimer then status = BROKER_DISABLED_TEXT end
    tooltip:AddDoubleLine("FarmTracker:", status, 0, 0.8, 1, 1, 1, 1)
    tooltip:AddLine(" ")
    tooltip:AddLine("Session Summary", 0, 0.8, 1)
    tooltip:AddDoubleLine("Session Time", Utils.FormatTime(state.sessionTime), 1, 1, 1, 1, 1, 1)
    tooltip:AddDoubleLine("Raw Coin", Utils.FormatMoneyUI(state.rawCopper), 1, 1, 1, 1, 1, 1)
    tooltip:AddDoubleLine(useVendor and "Items Value (Vendor)" or "Items Value (AH/DE)", Utils.FormatMoneyUI(itemTotal), 1, 1, 1, 1, 1, 1)
    tooltip:AddDoubleLine("Net Profit", Utils.FormatMoneyUI(netCopper), 1, 1, 1, 1, 1, 1)
    tooltip:AddDoubleLine("Gold/Hr", Utils.FormatMoneyUI(gphCopper) .. "/hr", 1, 1, 1, 1, 1, 1)
    local benchmark = FormatBenchmark(gphCopper)
    if benchmark then tooltip:AddLine(benchmark, 1, 1, 1) end

    local lockoutLine
    if IsDungeonMode() then
        tooltip:AddLine(" ")
        tooltip:AddLine("Dungeon Stats", 0, 0.8, 1)
        tooltip:AddDoubleLine(string.format("Current Run (#%d):", state.runCount), Utils.FormatTime(state.runTime), 1, 1, 1, 1, 1, 1)
        tooltip:AddDoubleLine("Total Runs:", tostring(state.completedRuns), 1, 1, 1, 1, 1, 1)
        tooltip:AddDoubleLine("Runs / Hr:", string.format("%.1f/hr", GetRunsPerHour()), 1, 1, 1, 1, 1, 1)
        tooltip:AddDoubleLine("Fastest Run:", Utils.FormatTime(state.fastestRunTime), 1, 1, 1, 1, 1, 1)
        tooltip:AddDoubleLine("Hourly Lockout:", FormatHourlyLockout(), 1, 1, 1, 1, 1, 1)
        local name = tooltip.GetName and tooltip:GetName()
        if name and tooltip.NumLines then
            lockoutLine = _G[name .. "TextRight" .. tooltip:NumLines()]
        end
    end

    AddBrokerLootFeed(tooltip, useVendor)
    tooltip:AddLine(" ")
    tooltip:AddDoubleLine("Left-Click:", "Toggle Tracker Window", 0, 0.8, 1, 0.85, 0.85, 0.85)
    tooltip:AddDoubleLine("Shift + Left-Click:", "Start / Pause Timer", 0, 0.8, 1, 0.85, 0.85, 0.85)
    tooltip:AddDoubleLine("Ctrl + Left-Click:", "Toggle Dungeon Mode", 0, 0.8, 1, 0.85, 0.85, 0.85)
    tooltip:AddDoubleLine("Alt + Left-Click:", "Reset Session", 0, 0.8, 1, 0.85, 0.85, 0.85)
    tooltip:AddDoubleLine("Right-Click:", "Open Settings", 0, 0.8, 1, 0.85, 0.85, 0.85)
    tooltip:AddDoubleLine("Ctrl + Right-Click:", "Open Farm Finder", 0, 0.8, 1, 0.85, 0.85, 0.85)
    tooltip:AddDoubleLine("Shift + Right-Click:", "Open Session History", 0, 0.8, 1, 0.85, 0.85, 0.85)
    return lockoutLine
end

local function ClearActiveBrokerTooltip(tooltip)
    if activeBrokerTooltip == tooltip then
        activeBrokerTooltip, activeBrokerOwner, brokerLockoutText = nil, nil, nil
    end
end

local function ShowBrokerTooltip(tooltip)
    local lockoutLine = PopulateBrokerTooltip(tooltip)

    -- Static tooltip adapters can still render the feed when first hovered.
    activeBrokerTooltip, activeBrokerOwner, brokerLockoutText = nil, nil, nil
    local owner = tooltip.GetOwner and tooltip:GetOwner()
    if not (owner and tooltip.IsShown and tooltip.ClearLines and tooltip.Show) then return end
    activeBrokerTooltip, activeBrokerOwner, brokerLockoutText = tooltip, owner, lockoutLine
    if tooltip.HookScript and not hookedBrokerTooltips[tooltip] then
        tooltip:HookScript("OnHide", ClearActiveBrokerTooltip)
        hookedBrokerTooltips[tooltip] = true
    end
end

local function RefreshBrokerTooltip(key, owner)
    if key and key ~= "LSHIFT" and key ~= "RSHIFT" then return end
    local tooltip = activeBrokerTooltip
    if not tooltip then return end
    if not tooltip:IsShown() or tooltip:GetOwner() ~= activeBrokerOwner then
        ClearActiveBrokerTooltip(tooltip)
        return
    end
    if owner and owner ~= activeBrokerOwner then return end

    tooltip:ClearLines()
    brokerLockoutText = PopulateBrokerTooltip(tooltip)
    tooltip:Show()
end

local function UpdateLockoutCountdown()
    local row = uiFrame and uiFrame:IsShown() and uiFrame.rows.lockout.val
    if row and not row:IsShown() then row = nil end
    if not row and not brokerLockoutText then return end
    local now = time()
    if now == lockoutTextSecond then return end
    lockoutTextSecond = now
    local label = FormatHourlyLockout(now)
    if row then row:SetText(label) end
    if brokerLockoutText and activeBrokerTooltip:IsShown()
        and activeBrokerTooltip:GetOwner() == activeBrokerOwner then
        brokerLockoutText:SetText(label)
    end
end

local function UpdateDisplay()
    local shown = uiFrame and uiFrame:IsShown()
    if not shown and not ldbObj then return end
    if not ns.db.farmTimer then
        if ldbObj then ldbObj.text = BROKER_DISABLED_TEXT end
        return
    end
    local Utils     = ns.Utils
    local Pricing   = ns.Pricing
    local useVendor = Pricing.IsVendorOnlyMode()
    local _, netCopper, gphCopper = GetSessionValue(useVendor)
    local sessionText = Utils.FormatTime(state.sessionTime)
    local gphText = Utils.FormatMoneyUI(gphCopper) .. "/hr"
    UpdateBrokerText(sessionText, gphText)
    UpdateLockoutCountdown()
    if not shown then return end

    local xph       = 0

    if state.sessionTime >= 1 then
        local sessionHours = state.sessionTime / 3600
        xph       = (state.sessionXP or 0) / sessionHours
    end

    uiFrame.sessionTimerText:SetText(sessionText)
    uiFrame.runTimerText:SetText(Utils.FormatTime(state.runTime))
    uiFrame.runLabel:SetText(string.format("|cff00ccffRun #%d|r", state.runCount))

    uiFrame.rows.totalRuns.val:SetText(tostring(state.completedRuns))
    uiFrame.rows.rph.val:SetText(string.format("%.1f/hr", GetRunsPerHour()))
    uiFrame.rows.lastRun.val:SetText(Utils.FormatTime(state.lastRunTime))
    uiFrame.rows.fastRun.val:SetText(state.fastestRunTime and ("|cff00ff00" .. Utils.FormatTime(state.fastestRunTime) .. "|r") or "--:--")

    uiFrame.rows.raw.val:SetText(Utils.FormatMoneyUI(state.rawCopper))
    uiFrame.rows.vendor.val:SetText(Utils.FormatMoneyUI(state.vendorCopper))
    uiFrame.rows.ah.val:SetText(Utils.FormatMoneyUI(state.ahCopper))

    if not Pricing.HasAnyAHAddon() then
        uiFrame.valModeBtn:SetText("|cffaaaaaaVendor + Raw|r")
    elseif useVendor then
        uiFrame.valModeBtn:SetText("|cffffd700Vendor + Raw|r")
    else
        uiFrame.valModeBtn:SetText("|cff00ccffAH + Raw|r")
    end

    uiFrame.rows.total.val:SetText(Utils.FormatMoneyUI(netCopper))
    uiFrame.rows.gph.val:SetText(gphText)
    if state.pinnedFarmName then UpdateBenchmarkRow(uiFrame.benchmark, gphCopper) end
    uiFrame.rows.xph.val:SetText("|cffc080ff" .. Utils.FormatXP(xph) .. "/hr|r")

    if xph > 0 and not cachedMaxLevel then
        local remXP = lastXPMax - lastXP
        local ttlSec = (remXP / xph) * 3600
        uiFrame.rows.ttl.val:SetText("|cffc080ff" .. Utils.FormatTTL(ttlSec) .. "|r")
    else
        uiFrame.rows.ttl.val:SetText("|cffaaaaaa--:--|r")
    end

    local freeSlots = cachedFreeBagSlots
    if freeSlots == 0 then
        uiFrame.rows.bags.val:SetText("|cffff33330 (FULL!)|r")
    elseif freeSlots <= 5 then
        uiFrame.rows.bags.val:SetText("|cffff8800" .. freeSlots .. " Free|r")
    else
        uiFrame.rows.bags.val:SetText("|cff00ff00" .. freeSlots .. " Free|r")
    end

    local goalCopper = tonumber(ns.db.sessionGoalCopper) or 1000000
    if goalCopper > 0 then
        local pct = math.max(0, (netCopper / goalCopper) * 100)
        uiFrame.goalBar:SetValue(math.min(pct, 100))

        if ns.db.goalBarColorMode == "completion" then
            if pct < 25 then
                uiFrame.goalBar:SetStatusBarColor(0.90, 0.20, 0.20, 0.95)
            elseif pct < 50 then
                uiFrame.goalBar:SetStatusBarColor(0.95, 0.55, 0.15, 0.95)
            elseif pct < 75 then
                uiFrame.goalBar:SetStatusBarColor(0.95, 0.85, 0.15, 0.95)
            else
                uiFrame.goalBar:SetStatusBarColor(0.15, 0.85, 0.25, 0.95)
            end
        else
            local c = ns.db.goalBarColor or ns.Defaults.goalBarColor
            uiFrame.goalBar:SetStatusBarColor(c.r or 0.0, c.g or 0.72, c.b or 0.95, 0.95)
        end

        uiFrame.goalBar.text:SetText(string.format("Goal: %s / %s (%.0f%%)", Utils.FormatMoneyPlain(math.max(0, netCopper)), Utils.FormatMoneyPlain(goalCopper), pct))
    else
        uiFrame.goalBar:SetValue(0)
        uiFrame.goalBar.text:SetText("Goal: Not Set")
    end

    local statusDot = state.isRunning and "|cff00ff00*|r " or "|cffffaa00|| |r"
    uiFrame.compactText:SetText(statusDot .. sessionText .. "  |cff555555/|r  " .. gphText)

    if state.isRunning then
        uiFrame.startBtn:SetText("|cffffaa00Pause|r")
    else
        uiFrame.startBtn:SetText("|cff00ff00Start|r")
    end
end

local function ProcessLootedItem(itemID, count, retryIfUncached)
    if not itemID or OPENABLE_CONTAINERS[itemID] then return end

    local Utils   = ns.Utils
    local Pricing = ns.Pricing
    local itemName, cleanLink, itemQuality, _, _, _, _, _, _, itemTexture, sellPrice, _, _, bindType = Utils.SafeGetItemInfo(itemID)

    if not itemName and retryIfUncached then
        DebugPrint("Item uncached, queuing ID: " .. tostring(itemID))
        pendingItems[itemID] = (pendingItems[itemID] or 0) + count
        return
    end

    sellPrice = tonumber(sellPrice) or 0
    local isBoP = (bindType == 1)

    local unitBest, srcTag, _, unitDE = Pricing.GetEffectiveItemValue(itemID, cleanLink, sellPrice, isBoP, false)
    local itemVendorTotal = sellPrice * count
    local itemAHTotal     = unitBest * count

    local key = tostring(itemID)
    local entry = state.lootLog[key]
    local vendorChange, valueChange = itemVendorTotal, itemAHTotal
    if entry then
        local previousCount = entry.count or 0
        vendorChange = vendorChange + (sellPrice - (entry.vendorUnit or 0)) * previousCount
        valueChange = valueChange + (unitBest - (entry.ahUnit or 0)) * previousCount
        entry.count      = previousCount + count
        entry.vendorUnit = sellPrice
        entry.ahUnit     = unitBest
        entry.deUnit     = unitDE
        entry.valTag     = srcTag
        entry.isBoP      = isBoP
        entry.quality    = itemQuality or entry.quality or 1
        if cleanLink then entry.link = cleanLink end
        if itemTexture then entry.icon = itemTexture end
    else
        entry = {
            itemID     = itemID,
            name       = itemName or ("Item #" .. key),
            link       = cleanLink,
            icon       = itemTexture,
            quality    = itemQuality or 1,
            count      = count,
            vendorUnit = sellPrice,
            ahUnit     = unitBest,
            deUnit     = unitDE,
            valTag     = srcTag,
            isBoP      = isBoP,
        }
        state.lootLog[key] = entry
    end
    lootSeq = lootSeq + 1
    entry.lastLooted = time()
    entry.lastLootSeq = lootSeq

    if not Pricing.IsItemBlocked(itemID, state.sessionIgnored) then
        state.vendorCopper = state.vendorCopper + vendorChange
        state.ahCopper     = state.ahCopper + valueChange

        if ns.db.dropAlertEnabled then
            local threshold = tonumber(ns.db.dropAlertThreshold) or 20000
            local dropVal   = Pricing.IsVendorOnlyMode() and itemVendorTotal or itemAHTotal
            if dropVal >= threshold then
                if ns.LootWindow then
                    ns.LootWindow:ShowDropAlert(cleanLink, itemName, itemTexture, dropVal, count)
                end
                local label = cleanLink or itemName or ("Item #" .. key)
                if count > 1 then label = label .. " x" .. count end
                ns:Print("|cffffd700High-Value Drop:|r " .. label .. " (" .. Utils.FormatMoneyUI(dropVal) .. ")")
            end
        end
    end

    UpdateDisplay()
    if ns.LootWindow then ns.LootWindow:UpdateList() end
end

local function SaveCurrentSessionToHistory()
    if (state.sessionTime or 0) < 10 then return end
    local histMod = ns.Modules["History"]
    if not (histMod and histMod.SaveSession) then return end

    local useVendor    = ns.Pricing.IsVendorOnlyMode()
    local itemTotal    = useVendor and (state.vendorCopper or 0) or (state.ahCopper or 0)
    local netCopper    = (state.rawCopper or 0) + itemTotal
    local sessionHours = state.sessionTime / 3600
    local gphCopper    = (sessionHours > 0) and (netCopper / sessionHours) or 0

    local itemCounts = {}
    for _, entry in pairs(state.lootLog) do
        if entry.itemID and (entry.count or 0) > 0 and not ns.Pricing.IsItemBlocked(entry.itemID, state.sessionIgnored) then
            itemCounts[entry.itemID] = (itemCounts[entry.itemID] or 0) + entry.count
        end
    end

    histMod:SaveSession({
        timestamp    = time(),
        dateStr      = date("%m/%d %H:%M"),
        zone         = GetRealZoneText() or "Unknown",
        charName     = ns.Utils.GetCharacterKey(),
        duration     = state.sessionTime,
        dungeonMode  = IsDungeonMode(),
        runs         = state.completedRuns or 0,
        rawCopper    = state.rawCopper or 0,
        vendorCopper = state.vendorCopper or 0,
        ahCopper     = state.ahCopper or 0,
        netCopper    = netCopper,
        gphCopper    = gphCopper,
        modeTag      = useVendor and "Vendor" or "AH",
        sessionXP    = state.sessionXP or 0,
        items        = itemCounts,
    })
end

local function BuildSummaryText()
    local Utils        = ns.Utils
    local useVendor    = ns.Pricing.IsVendorOnlyMode()
    local itemTotal    = useVendor and (state.vendorCopper or 0) or (state.ahCopper or 0)
    local modeTag      = useVendor and "Vendor" or "AH"
    local netCopper    = (state.rawCopper or 0) + itemTotal
    local sessionHours = ((state.sessionTime or 0) >= 1) and ((state.sessionTime or 0) / 3600) or 0
    local gphCopper    = (sessionHours > 0) and (netCopper / sessionHours) or 0
    local rph          = (sessionHours > 0) and ((state.completedRuns or 0) / sessionHours) or 0
    local zoneName     = GetRealZoneText() or "Farm Run"

    local runInfo = ""
    if IsDungeonMode() then
        local lastStr = state.lastRunTime and (", Last: " .. Utils.FormatTime(state.lastRunTime)) or ""
        local fastStr = state.fastestRunTime and (", Best: " .. Utils.FormatTime(state.fastestRunTime)) or ""
        runInfo = string.format(" [Runs: %d (%.1f/hr)%s%s]", state.completedRuns or 0, rph, lastStr, fastStr)
    end

    return string.format(
        "[Farm Tracker] %s - Session: %s%s // Net (%s+Raw): %s (%s/hr) // Raw: %s // Vendor: %s // AH/Est: %s",
        tostring(zoneName),
        tostring(Utils.FormatTime(state.sessionTime or 0)),
        tostring(runInfo),
        tostring(modeTag),
        tostring(Utils.FormatMoneyPlain(netCopper)),
        tostring(Utils.FormatMoneyPlain(gphCopper)),
        tostring(Utils.FormatMoneyPlain(state.rawCopper or 0)),
        tostring(Utils.FormatMoneyPlain(state.vendorCopper or 0)),
        tostring(Utils.FormatMoneyPlain(state.ahCopper or 0))
    )
end

local function SendSummaryToChannel(chatType)
    if chatType == "PARTY" and not IsInGroup() then
        ns:Print(ns.Colors.red .. "You are not currently in a party." .. ns.Colors.reset)
        return
    end
    if chatType == "GUILD" and not IsInGuild() then
        ns:Print(ns.Colors.red .. "You are not currently in a guild." .. ns.Colors.reset)
        return
    end

    local prefix = "/s "
    if chatType == "PARTY" then
        prefix = "/p "
    elseif chatType == "GUILD" then
        prefix = "/g "
    end

    local fullText = prefix .. BuildSummaryText()

    if ChatFrame_OpenChat then
        ChatFrame_OpenChat(fullText)
    elseif ChatEdit_ChooseBoxForSend and ChatEdit_ActivateChat then
        local editBox = ChatEdit_ChooseBoxForSend()
        ChatEdit_ActivateChat(editBox)
        editBox:SetText(fullText)
    else
        ns.Utils.ShowCopyPopup(BuildSummaryText(), "|cff00ccffCopy Summary|r")
    end
end

local function TogglePostMenu(anchorBtn)
    if not postMenu then
        local m = CreateFrame("Frame", "FarmTrackerPostMenu", UIParent, "BackdropTemplate")
        m:SetSize(134, 145)
        m:SetFrameStrata("DIALOG")
        m:SetToplevel(true)
        m:SetClampedToScreen(true)
        ns.Utils.ApplyBackdropTheme(m, true, false)

        local header = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        header:SetPoint("TOP", 0, -7)
        header:SetText("|cff00ccffPost Summary To:|r")

        local function MakeChannelBtn(label, yOffset, onClick)
            local b = CreateFrame("Button", nil, m, "UIPanelButtonTemplate")
            b:SetSize(114, 20)
            b:SetPoint("TOP", 0, yOffset)
            b:SetText(label)
            b:SetScript("OnClick", function()
                m:Hide()
                if onClick then onClick() end
            end)
            ns.Utils.SkinButton(b)
            return b
        end

        MakeChannelBtn("Say (/s)", -24, function() SendSummaryToChannel("SAY") end)
        MakeChannelBtn("|cffaaaaffParty (/p)|r", -47, function() SendSummaryToChannel("PARTY") end)
        MakeChannelBtn("|cff40ff40Guild (/g)|r", -70, function() SendSummaryToChannel("GUILD") end)
        MakeChannelBtn("|cffffd700Copy (Ctrl+C)|r", -93, function()
            ns.Utils.ShowCopyPopup(BuildSummaryText(), "|cff00ccffCopy Live Summary|r")
        end)
        MakeChannelBtn("|cffff6666Cancel|r", -118, nil)

        m:Hide()
        postMenu = m
    end

    if postMenu:IsShown() then
        postMenu:Hide()
    else
        ns.Utils.ApplyBackdropTheme(postMenu, true, false)
        postMenu:ClearAllPoints()
        postMenu:SetPoint("TOP", anchorBtn, "BOTTOM", 0, -4)
        postMenu:Show()
        postMenu:Raise()
    end
end

local function CreateTimerUI()
    if uiFrame then return uiFrame end

    local Utils = ns.Utils
    local f = CreateFrame("Frame", "FarmTrackerFrame", UIParent, "BackdropTemplate")
    f:SetSize(BASE_WIDTH, 340)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true)

    local pos = ns.db.timerPos or { point = "CENTER", x = 0, y = 120 }
    if pos.point == "TOPLEFT" then
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos.x, pos.y)
    else
        f:SetPoint(pos.point, UIParent, pos.point, pos.x, pos.y)
    end

    f:SetScript("OnDragStart", function(self)
        if not ns.db.timerLocked then self:StartMoving() end
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local left, top = self:GetLeft(), self:GetTop()
        if left and top then
            ns.db.timerPos = { point = "TOPLEFT", x = left, y = top }
        else
            local point, _, _, x, y = self:GetPoint()
            ns.db.timerPos = { point = point, x = x, y = y }
        end
    end)

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 10, -8)
    title:SetText("|cff00ccffFarm|r Tracker")
    f.title = title

    local closeBtn = CreateFrame("Button", nil, f)
    closeBtn:SetSize(18, 18)
    closeBtn:SetPoint("TOPRIGHT", -6, -6)
    closeBtn:SetNormalFontObject("GameFontNormal")
    closeBtn:SetText("|cffff5555X|r")
    closeBtn:SetScript("OnClick", function()
        state.isShown = false
        if postMenu then postMenu:Hide() end
        if ns.LootWindow then ns.LootWindow:HideMenus() end
        f:Hide()
    end)
    Utils.SkinCloseButton(closeBtn)

    local optBtn = CreateFrame("Button", nil, f)
    optBtn:SetSize(16, 16)
    optBtn:SetPoint("RIGHT", closeBtn, "LEFT", -2, 0)
    optBtn:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
    optBtn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    optBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Open Settings", 1, 1, 1)
        GameTooltip:Show()
    end)
    optBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    optBtn:SetScript("OnClick", function()
        local optMod = ns.Modules["Options"]
        if optMod and optMod.ToggleUI then optMod:ToggleUI() end
    end)

    local histBtn = CreateFrame("Button", nil, f)
    histBtn:SetSize(16, 16)
    histBtn:SetPoint("RIGHT", optBtn, "LEFT", -3, 0)
    histBtn:SetNormalTexture("Interface\\Buttons\\UI-GuildButton-PublicNote-Up")
    histBtn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    histBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Session History Log", 1, 1, 1)
        GameTooltip:Show()
    end)
    histBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    histBtn:SetScript("OnClick", function()
        local histMod = ns.Modules["History"]
        if histMod and histMod.ToggleUI then histMod:ToggleUI() end
    end)

    local ffBtn = CreateFrame("Button", nil, f)
    ffBtn:SetSize(16, 16)
    ffBtn:SetPoint("RIGHT", histBtn, "LEFT", -3, 0)
    ffBtn:SetNormalTexture("Interface\\Icons\\INV_Misc_Map_01")
    ffBtn:GetNormalTexture():SetTexCoord(0.08, 0.92, 0.08, 0.92)
    ffBtn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    ffBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Open Farm Finder (/ft farms)", 1, 1, 1)
        GameTooltip:Show()
    end)
    ffBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    ffBtn:SetScript("OnClick", function()
        local ffMod = ns.Modules["FarmFinder"]
        if ffMod and ffMod.ToggleUI then ffMod:ToggleUI() end
    end)

    local lockBtn = CreateFrame("Button", nil, f)
    lockBtn:SetSize(18, 18)
    lockBtn:SetPoint("RIGHT", ffBtn, "LEFT", -2, 0)
    lockBtn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    lockBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(ns.db.timerLocked and "Unlock Window (Position & Size)" or "Lock Window (Position & Size)", 1, 1, 1)
        GameTooltip:Show()
    end)
    lockBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    lockBtn:SetScript("OnClick", function()
        ns.db.timerLocked = not ns.db.timerLocked
        ApplyLockState()
        local optMod = ns.Modules["Options"]
        if optMod and optMod.SyncLockState then optMod:SyncLockState() end
    end)
    f.lockBtn = lockBtn

    local compactBtn = CreateFrame("Button", nil, f)
    compactBtn:SetSize(16, 16)
    compactBtn:SetPoint("RIGHT", lockBtn, "LEFT", -2, 0)
    compactBtn:SetNormalFontObject("GameFontNormal")
    compactBtn:SetText("|cff00ccff-|r")
    compactBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(ns.db.compactMode and "Expand Full Tracker" or "Switch to Compact Mode", 1, 1, 1)
        GameTooltip:Show()
    end)
    compactBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    compactBtn:SetScript("OnClick", function()
        ns.db.compactMode = not ns.db.compactMode
        ApplyLayoutMode()
        ApplyLockState()
        UpdateDisplay()
        if ns.LootWindow then ns.LootWindow:UpdateVisibility(f) end
    end)
    f.compactBtn = compactBtn

    local dungeonCheck = CreateFrame("CheckButton", "FarmTrackerDungeonCheck", f, "UICheckButtonTemplate")
    dungeonCheck:SetSize(18, 18)
    dungeonCheck:SetPoint("RIGHT", compactBtn, "LEFT", -34, 0)
    dungeonCheck:SetScript("OnClick", function(self)
        ns.db.timerDungeonMode = self:GetChecked() and true or false
        ApplyLayoutMode()
        UpdateDisplay()
    end)
    Utils.SkinCheckbox(dungeonCheck)

    local dungeonCheckLbl = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    dungeonCheckLbl:SetPoint("LEFT", dungeonCheck, "RIGHT", -1, 0)
    dungeonCheckLbl:SetText("|cffccccccDung|r")
    f.dungeonCheck    = dungeonCheck
    f.dungeonCheckLbl = dungeonCheckLbl

    local lootToggleBtn = CreateFrame("Button", "FarmTrackerLootToggle", f, "BackdropTemplate")
    lootToggleBtn:SetSize(18, 48)
    lootToggleBtn:SetPoint("TOPLEFT", f, "TOPRIGHT", -1, -24)
    lootToggleBtn:SetNormalFontObject("GameFontNormal")
    lootToggleBtn:SetText(">")
    lootToggleBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(ns.db.timerLootOpen and "Hide Loot Window" or "Show Loot Window", 1, 1, 1)
        GameTooltip:Show()
    end)
    lootToggleBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    lootToggleBtn:SetScript("OnClick", function()
        ns.db.timerLootOpen = not ns.db.timerLootOpen
        if ns.LootWindow then ns.LootWindow:UpdateVisibility(f) end
    end)
    f.lootToggleBtn = lootToggleBtn

    if ns.LootWindow then ns.LootWindow:Create(f, lootToggleBtn) end

    local div1 = f:CreateTexture(nil, "ARTWORK")
    div1:SetColorTexture(0.25, 0.25, 0.3, 0.8)
    div1:SetSize(256, 1)
    div1:SetPoint("TOP", 0, -26)
    f.div1 = div1

    local compactText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    compactText:SetPoint("TOP", 0, -32)
    compactText:SetText("00:00  |  0c/hr")
    compactText:Hide()
    f.compactText = compactText

    local benchmark = CreateFrame("Button", nil, f)
    benchmark:RegisterForClicks("RightButtonUp")
    local benchVal = benchmark:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    benchVal:SetPoint("RIGHT", benchmark, "RIGHT")
    benchVal:SetJustifyH("RIGHT")
    benchVal:SetWordWrap(false)
    benchVal:SetText(ns.L["no estimate"])
    benchmark.benchVal = benchVal

    local benchLabel = benchmark:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    benchLabel:SetPoint("LEFT", benchmark, "LEFT")
    benchLabel:SetPoint("RIGHT", benchVal, "LEFT", -6, 0)
    benchLabel:SetJustifyH("LEFT")
    benchLabel:SetWordWrap(false)
    benchmark.benchLabel = benchLabel

    benchmark:SetScript("OnEnter", ShowBenchmarkTooltip)
    benchmark:SetScript("OnLeave", HideBenchmarkTooltip)
    benchmark:SetScript("OnHide", HideBenchmarkTooltip)
    benchmark:SetScript("OnClick", function()
        local finder = ns.Modules.FarmFinder
        if finder then finder:UnpinFarm() end
    end)
    f.benchmark = benchmark

    local sessionLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sessionLabel:SetText("|cffaaaaaaSession Total|r")
    f.sessionLabel = sessionLabel

    local sessionTimerText = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    sessionTimerText:SetText("00:00")
    f.sessionTimerText = sessionTimerText

    local vDiv = f:CreateTexture(nil, "ARTWORK")
    vDiv:SetColorTexture(0.25, 0.25, 0.3, 0.8)
    vDiv:SetSize(1, 36)
    vDiv:SetPoint("TOP", 0, -32)
    f.vDiv = vDiv

    local runLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    runLabel:SetPoint("TOP", 62, -32)
    runLabel:SetText("|cff00ccffRun #1|r")
    f.runLabel = runLabel

    local runTimerText = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    runTimerText:SetPoint("TOP", 62, -46)
    runTimerText:SetText("00:00")
    f.runTimerText = runTimerText

    local lapBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    lapBtn:SetSize(64, 16)
    lapBtn:SetPoint("TOP", 62, -67)
    lapBtn:SetNormalFontObject("GameFontHighlightSmall")
    lapBtn:SetText("New Run")
    lapBtn:SetScript("OnClick", function()
        StartNextRun()
        UpdateDisplay()
    end)
    Utils.SkinButton(lapBtn)
    f.lapBtn = lapBtn

    local div2 = f:CreateTexture(nil, "ARTWORK")
    div2:SetColorTexture(0.25, 0.25, 0.3, 0.8)
    div2:SetSize(256, 1)
    f.div2 = div2

    f.rows = {}
    f.allStatRows = {}
    local function CreateStatRow(key, label, defaultVal)
        local lbl = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lbl:SetText(label)
        local val = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        val:SetText(defaultVal or "0c")
        local row = { lbl = lbl, val = val }
        f.rows[key] = row
        table.insert(f.allStatRows, row)
        return row
    end

    CreateStatRow("totalRuns", "|cffaaaaaaTotal Runs:|r", "0")
    CreateStatRow("rph",       "|cffaaaaaaRuns / Hour:|r", "0.0/hr")
    CreateStatRow("lastRun",   "|cffaaaaaaLast Run Clear:|r", "--:--")
    CreateStatRow("fastRun",   "|cffaaaaaaFastest Run:|r", "--:--")
    CreateStatRow("lockout",   "|cffaaaaaaHourly Lockout:|r", "|cff00ff00Safe (0/5)|r")
    CreateStatRow("raw",       "|cffaaaaaaRaw Looted Coin:|r", "0c")
    CreateStatRow("vendor",    "|cffaaaaaaItems (Vendor):|r", "0c")
    CreateStatRow("ah",        "|cffaaaaaaItems (AH / Est):|r", "0c")
    CreateStatRow("total",     "|cffffd700Net Session Profit:|r", "0c")
    CreateStatRow("gph",       "|cff00ccffNet Gold / Hr:|r", "0c/hr")
    CreateStatRow("xph",       "|cffc080ffSession XP / Hr:|r", "0/hr")
    CreateStatRow("ttl",       "|cffc080ffTime to Level:|r", "--:--")
    CreateStatRow("bags",      "|cffaaaaaaFree Bag Slots:|r", "0 Free")

    local div3 = f:CreateTexture(nil, "ARTWORK")
    div3:SetColorTexture(0.25, 0.25, 0.3, 0.8)
    div3:SetSize(256, 1)
    f.div3 = div3

    local valModeLbl = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    valModeLbl:SetText("|cffaaaaaaGPH Source:|r")
    f.valModeLbl = valModeLbl

    local valModeBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    valModeBtn:SetSize(98, 18)
    valModeBtn:SetNormalFontObject("GameFontHighlightSmall")
    valModeBtn:SetText("|cff00ccffAH + Raw|r")
    valModeBtn:SetScript("OnClick", function()
        if not ns.Pricing.HasAnyAHAddon() then
            ns:Print("Install TradeSkillMaster, Auctionator, or BootyBayBroker to enable AH valuation. Using Vendor + Raw.")
            return
        end
        ns.db.timerVendorOnly = not ns.db.timerVendorOnly
        RecalculateLootTotals()
        local finder = ns.Modules.FarmFinder
        if finder then finder:RefreshPrices() end
        UpdateDisplay()
        if ns.LootWindow then ns.LootWindow:UpdateList() end
    end)
    Utils.SkinButton(valModeBtn)
    f.valModeBtn = valModeBtn

    local goalBar = CreateFrame("StatusBar", nil, f)
    goalBar:SetSize(252, 16)
    goalBar:SetStatusBarTexture(Utils.GetSelectedBarTexturePath())
    goalBar:SetMinMaxValues(0, 100)
    goalBar:SetValue(0)
    goalBar:SetStatusBarColor(0.0, 0.72, 0.95, 0.95)

    local goalBg = goalBar:CreateTexture(nil, "BACKGROUND")
    goalBg:SetAllPoints()
    goalBg:SetColorTexture(0.12, 0.12, 0.16, 0.9)

    local goalText = goalBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    goalText:SetPoint("CENTER", 0, 0)
    goalText:SetText("Goal: 0c / 100g (0%)")
    goalBar.text = goalText
    f.goalBar = goalBar

    local function CreateActionButton(text, width, xOffset, onClick)
        local btn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        btn:SetSize(width, 22)
        btn:SetPoint("BOTTOMLEFT", xOffset, 10)
        btn:SetText(text)
        btn:SetScript("OnClick", onClick)
        Utils.SkinButton(btn)
        return btn
    end

    f.startBtn = CreateActionButton("|cff00ff00Start|r", 80, 10, function()
        mod:ToggleStartPause()
    end)

    f.resetBtn = CreateActionButton("Reset", 80, 98, function()
        mod:ResetSession()
    end)

    f.postBtn = CreateActionButton("|cff00ccffPost|r", 80, 186, function(self)
        TogglePostMenu(self)
    end)

    local resizeBtn = CreateFrame("Button", nil, f)
    resizeBtn:SetSize(14, 14)
    resizeBtn:SetPoint("BOTTOMRIGHT", -2, 2)
    resizeBtn:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    resizeBtn:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    resizeBtn:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    f.resizeBtn = resizeBtn

    resizeBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Drag to scale window", 1, 1, 1)
        GameTooltip:Show()
    end)
    resizeBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    resizeBtn:SetScript("OnMouseDown", function(self, btn)
        if btn ~= "LeftButton" or ns.db.timerLocked then return end
        local startScale = f:GetScale() or 1
        local screenLeft = (f:GetLeft() or 0) * startScale
        local baseW      = f:GetWidth() or BASE_WIDTH
        local uiScale    = UIParent:GetEffectiveScale()

        self:SetScript("OnUpdate", function()
            local cx = GetCursorPosition() / uiScale
            local desiredWidth = cx - screenLeft
            local newPct = math.floor(((desiredWidth / baseW) * 100) + 0.5)
            if newPct < 30 then newPct = 30 elseif newPct > 300 then newPct = 300 end

            if newPct ~= ns.db.timerWindowScale then
                ns.db.timerWindowScale = newPct
                ApplyFontSize()
                local optMod = ns.Modules["Options"]
                if optMod and optMod.SyncWindowScale then optMod:SyncWindowScale(newPct) end
            end
        end)
    end)
    resizeBtn:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)

    uiFrame = f
    cachedFreeBagSlots = Utils.GetFreeBagSlots()
    cachedMaxLevel = Utils.IsMaxLevel()
    ApplyTheme()
    ApplyLayoutMode()
    ApplyFontSize()
    ApplyLockState()

    if state.isShown then
        f:Show()
        f:Raise()
        UpdateDisplay()
    else
        f:Hide()
    end

    if ns.LootWindow then ns.LootWindow:UpdateVisibility(f) end
    return f
end

function mod:OnLootBlacklistChanged()
    RecalculateLootTotals()
    UpdateDisplay()
    if ns.LootWindow then ns.LootWindow:UpdateList() end
    local optMod = ns.Modules["Options"]
    if optMod and optMod.SyncBlacklistCount then optMod:SyncBlacklistCount() end
    if ns.EllesmereIntegration and ns.EllesmereIntegration.InvalidateConfigCache then
        ns.EllesmereIntegration:InvalidateConfigCache()
    end
end

function mod:RefreshBenchmark()
    if uiFrame then ApplyLayoutMode() end
    UpdateDisplay()
    RefreshBrokerTooltip()
end

local function CheckEnabled()
    if not (ns.db and ns.db.farmTimer) then
        ns:Print(ns.Colors.red .. "Farm Tracker is disabled. Enable it in /ft config." .. ns.Colors.reset)
        return false
    end
    return true
end

function mod:ResetSession()
    if not CheckEnabled() then return false end

    SaveCurrentSessionToHistory()
    autoPausedReason = nil
    ResetCurrentCharSessionState()
    wipe(pendingItems)
    if postMenu then postMenu:Hide() end
    if ns.LootWindow then
        ns.LootWindow:HideMenus()
        ns.LootWindow:UpdateList()
    end
    UpdateDisplay()
    RefreshBrokerTooltip()
    return true
end

local function OnBrokerClick(owner, button)
    local shift = IsShiftKeyDown()
    if button == "RightButton" then
        if IsControlKeyDown() then
            local finder = ns.Modules.FarmFinder
            if finder and finder.ToggleUI then finder:ToggleUI() end
        elseif shift then
            if not CheckEnabled() then return end
            local history = ns.Modules.History
            if history and history.ToggleUI then history:ToggleUI() end
        elseif not IsAltKeyDown() then
            local options = ns.Modules.Options
            if options and options.ToggleUI then options:ToggleUI() end
        end
        return
    end
    if button ~= "LeftButton" or not CheckEnabled() then return end

    if shift then
        mod:ToggleStartPause()
    elseif IsControlKeyDown() then
        ns.db.timerDungeonMode = not IsDungeonMode()
        ApplyLayoutMode()
        UpdateDisplay()
        RefreshBrokerTooltip(nil, owner)
    elseif IsAltKeyDown() then
            if mod:ResetSession() then ns:Print("Session reset.") end
    else
        mod:ToggleUI()
    end
end

local function RegisterBroker()
    local ldb = _G.LibStub and _G.LibStub("LibDataBroker-1.1", true)
    if not ldb then return end

    local icon = ns.Utils.GetAddonMetadata(ns.AddonName, "IconTexture")
    ldbObj = ldb:NewDataObject("FarmTracker", {
        type = "data source",
        label = "Farm Tracker",
        icon = icon and icon ~= "" and icon or "Interface\\Icons\\INV_Misc_Coin_01",
        text = ns.db.farmTimer and BROKER_PAUSED_TEXT or BROKER_DISABLED_TEXT,
        OnClick = OnBrokerClick,
        OnTooltipShow = ShowBrokerTooltip,
    })
end

function mod:RefreshSettings(forceReprice)
    if not ns.db.farmTimer and ldbObj then ldbObj.text = BROKER_DISABLED_TEXT end
    if not uiFrame then return end
    if not ns.db.farmTimer then
        state.isRunning = false
        state.isShown   = false
        if postMenu then postMenu:Hide() end
        if ns.LootWindow then
            ns.LootWindow:HideMenus()
            ns.LootWindow:UpdateVisibility(uiFrame)
        end
        uiFrame:Hide()
        return
    end
    local Pricing = ns.Pricing
    local useVendor = Pricing.IsVendorOnlyMode()
    local useDisenchant = not useVendor and Pricing.ShouldUseDisenchantValue()
    local reprice = forceReprice or pricedAHSource ~= ns.db.ahPriceSource or pricedVendorMode ~= useVendor
        or pricedDisenchantMode ~= useDisenchant or pricedBlacklist ~= ns.db.globalBlacklist
    if reprice then RecalculateLootTotals() end
    ApplyTheme()
    ApplyLayoutMode()
    ApplyFontSize()
    ApplyLockState()
    UpdateDisplay()
    if reprice and ns.LootWindow then ns.LootWindow:UpdateList() end
end

function mod:ToggleUI()
    if not CheckEnabled() then return end
    local f = CreateTimerUI()
    if f:IsShown() then
        state.isShown = false
        if postMenu then postMenu:Hide() end
        if ns.LootWindow then ns.LootWindow:HideMenus() end
        f:Hide()
        if ns.LootWindow then ns.LootWindow:UpdateVisibility(f) end
    else
        state.isShown = true
        ApplyLayoutMode()
        ApplyFontSize()
        ApplyLockState()
        f:Show()
        f:Raise()
        UpdateDisplay()
        if ns.LootWindow then ns.LootWindow:UpdateVisibility(f) end
    end
end

local function ApplyAutomaticMode(dungeonMode)
    if IsDungeonMode() == dungeonMode then return end
    ns.db.timerDungeonMode = dungeonMode
    ApplyLayoutMode()
    UpdateDisplay()
    RefreshBrokerTooltip()
end

local function CheckOpenWorldActivity()
    if ns.db.autoSwitchDungeonMode and state.lastDungeonExitTime
        and time() - state.lastDungeonExitTime > 180 and not IsInInstance() then
        state.lastDungeonExitTime, state.lastDungeonEntranceZone = nil, nil
        ApplyAutomaticMode(false)
    end
end

function mod:ToggleStartPause()
    if not CheckEnabled() then return end
    autoPausedReason = nil
    state.isRunning  = not state.isRunning
    if state.isRunning and state.sessionTime == 0 and ns.db.autoSwitchDungeonMode and not IsInInstance() then
        state.lastDungeonExitTime, state.lastDungeonEntranceZone = nil, nil
        ApplyAutomaticMode(false)
    end
    if state.isRunning then state.lastSaveTime = GetTime() end
    UpdateDisplay()
end

function mod:TriggerNewRun()
    if not CheckEnabled() then return end
    if IsDungeonMode() then
        StartNextRun()
        UpdateDisplay()
    end
end

function mod:ToggleCompact()
    if not CheckEnabled() then return end
    local f = CreateTimerUI()
    ns.db.compactMode = not ns.db.compactMode
    ApplyLayoutMode()
    ApplyLockState()
    UpdateDisplay()
    if ns.LootWindow then ns.LootWindow:UpdateVisibility(f) end
end

function mod:ToggleDebug()
    debugMode = not debugMode
    ns:Print("Tracker debug mode: " .. (debugMode and "|cff00ff00ON|r" or "|cffff3333OFF|r"))
end

function mod:TestDropAlert()
    if ns.LootWindow then
        ns.LootWindow:ShowDropAlert("|cffa335ee[Test Epic Drop]|r", "Test Epic Drop", 133784, 52500, 1)
    end
end

local function CheckAutoStartDungeon()
    local inInstance, instanceType = IsInInstance()
    local isDungeon = inInstance and (instanceType == "party")

    if ns.db.autoSwitchDungeonMode then
        if isDungeon then
            state.lastDungeonExitTime, state.lastDungeonEntranceZone = nil, nil
            ApplyAutomaticMode(true)
        elseif not inInstance then
            local zone = GetRealZoneText()
            if wasInDungeon then
                state.lastDungeonExitTime = time()
                state.lastDungeonEntranceZone = zone
            elseif state.lastDungeonEntranceZone and zone and zone ~= state.lastDungeonEntranceZone
                and not IsResting() then
                state.lastDungeonExitTime, state.lastDungeonEntranceZone = nil, nil
                ApplyAutomaticMode(false)
            end
        end
    else
        state.lastDungeonExitTime, state.lastDungeonEntranceZone = nil, nil
    end

    if isDungeon and not wasInDungeon then
        if IsDungeonMode() and ns.db.timerAutoStart and not state.isRunning then
            autoPausedReason   = nil
            state.isRunning    = true
            state.lastSaveTime = GetTime()
            if uiFrame and not uiFrame:IsShown() then
                state.isShown = true
                uiFrame:Show()
                uiFrame:Raise()
                if ns.LootWindow then ns.LootWindow:UpdateVisibility(uiFrame) end
            end
            UpdateDisplay()
            ns:Print("Entered dungeon — Farm Tracker |cff00ff00auto-started|r.")
        end
    end

    wasInDungeon = isDungeon
end
-- #endregion | Functions

-- #region | Events
function mod:OnInit()
    RegisterBroker()
    if not ldbObj and not ns.db.farmTimer then return end

    -- Leave this unparented frame shown so the clocks also run with the tracker window closed.
    local tracker = CreateFrame("Frame")
    if ldbObj then tracker:RegisterEvent("MODIFIER_STATE_CHANGED") end
    if not ns.db.farmTimer then
        tracker:SetScript("OnEvent", function(_, _, key) RefreshBrokerTooltip(key) end)
        return
    end

    InitSavedState()
    local finder = ns.Modules.FarmFinder
    if finder then finder:RefreshPinnedEstimate() end
    lastXP    = UnitXP("player") or 0
    lastXPMax = UnitXPMax("player") or 0
    lastLevel = UnitLevel("player") or 1
    local frame = CreateTimerUI()
    if not frame:IsShown() then UpdateDisplay() end

    local accum = 0
    tracker:SetScript("OnUpdate", function(_, dt)
        if state.isRunning then
            state.sessionTime = state.sessionTime + dt
            if IsDungeonMode() then state.runTime = state.runTime + dt end
        elseif not brokerLockoutText and not (uiFrame:IsShown() and uiFrame.rows.lockout.val:IsShown()) then
            return
        end
        accum = accum + dt
        if accum < 0.2 then return end
        accum = 0
        if state.isRunning then
            state.lastSaveTime = GetTime()
            UpdateDisplay()
        else
            UpdateLockoutCountdown()
        end
    end)
    tracker:RegisterEvent("CHAT_MSG_MONEY")
    tracker:RegisterEvent("CHAT_MSG_LOOT")
    tracker:RegisterEvent("CHAT_MSG_SYSTEM")
    tracker:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    tracker:RegisterEvent("PLAYER_ENTERING_WORLD")
    tracker:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    tracker:RegisterEvent("PLAYER_UPDATE_RESTING")
    tracker:RegisterEvent("PLAYER_XP_UPDATE")
    tracker:RegisterEvent("PLAYER_LEVEL_UP")
    tracker:RegisterEvent("BAG_UPDATE_DELAYED")
    tracker:RegisterEvent("PLAYER_FLAGS_CHANGED")
    tracker:RegisterEvent("PLAYER_REGEN_DISABLED")
    tracker:RegisterEvent("PLAYER_LOGOUT")

    tracker:SetScript("OnEvent", function(_, event, arg1, arg2)
        if event == "MODIFIER_STATE_CHANGED" then
            RefreshBrokerTooltip(arg1)

        elseif event == "PLAYER_LOGOUT" then
            state.lastSaveTime = GetTime()

        elseif event == "PLAYER_ENTERING_WORLD" then
            cachedMaxLevel = ns.Utils.IsMaxLevel()
            mod:RefreshSettings(true)
            CheckAutoStartDungeon()

        elseif event == "ZONE_CHANGED_NEW_AREA" then
            CheckAutoStartDungeon()

        elseif event == "BAG_UPDATE_DELAYED" then
            cachedFreeBagSlots = ns.Utils.GetFreeBagSlots()
            UpdateDisplay()

        elseif event == "PLAYER_FLAGS_CHANGED" and arg1 == "player" then
            if state.isRunning and ns.db.autoPauseAFK and UnitIsAFK("player") then
                state.isRunning  = false
                autoPausedReason = "AFK"
                UpdateDisplay()
                ns:Print("Auto-paused timer (|cffffaa00AFK|r).")
            elseif not state.isRunning and autoPausedReason == "AFK" and ns.db.autoResume and not UnitIsAFK("player") then
                state.isRunning    = true
                state.lastSaveTime = GetTime()
                autoPausedReason   = nil
                UpdateDisplay()
                ns:Print("Auto-resumed timer (|cff00ff00AFK cleared|r).")
            end

        elseif event == "PLAYER_UPDATE_RESTING" then
            if not IsResting() and state.lastDungeonEntranceZone then CheckAutoStartDungeon() end
            if state.isRunning and ns.db.autoPauseCity and IsResting() then
                state.isRunning  = false
                autoPausedReason = "CITY"
                UpdateDisplay()
                ns:Print("Auto-paused timer (|cffffaa00Entered City / Rested Area|r).")
            elseif not state.isRunning and autoPausedReason == "CITY" and ns.db.autoResume and not IsResting() then
                state.isRunning    = true
                state.lastSaveTime = GetTime()
                autoPausedReason   = nil
                UpdateDisplay()
                ns:Print("Auto-resumed timer (|cff00ff00Left Rested Area|r).")
            end

        elseif event == "PLAYER_REGEN_DISABLED" then
            CheckOpenWorldActivity()
            if not state.isRunning and autoPausedReason and ns.db.autoResumeCombat then
                state.isRunning    = true
                state.lastSaveTime = GetTime()
                autoPausedReason   = nil
                UpdateDisplay()
                ns:Print("Auto-resumed timer (|cff00ff00Entered Combat|r).")
            end

        elseif event == "PLAYER_XP_UPDATE" then
            local curXP    = UnitXP("player") or 0
            local curXPMax = UnitXPMax("player") or 0
            local curLevel = UnitLevel("player") or lastLevel

            local gained = 0
            if state.isRunning and not ns.Utils.IsMaxLevel(curLevel) then
                if curLevel > lastLevel then
                    gained = (lastXPMax - lastXP) + curXP
                else
                    gained = curXP - lastXP
                end
            end

            lastXP    = curXP
            lastXPMax = curXPMax
            lastLevel = curLevel
            if gained > 0 then
                state.sessionXP = (state.sessionXP or 0) + gained
                UpdateDisplay()
            end

        elseif event == "PLAYER_LEVEL_UP" then
            cachedMaxLevel = ns.Utils.IsMaxLevel(arg1)
            ApplyLayoutMode()
            UpdateDisplay()

        elseif event == "CHAT_MSG_SYSTEM" and arg1 then
            if IsDungeonMode() and string.find(arg1, "has been reset.", 1, true) then
                StartNextRun()
                UpdateDisplay()
            end

        elseif event == "CHAT_MSG_MONEY" and arg1 then
            if debugMode then DebugPrint("CHAT_MSG_MONEY: " .. tostring(arg1)) end
            local copper = ns.Utils.ParseLootedCoin(arg1)
            if copper > 0 then
                CheckOpenWorldActivity()
                if not state.isRunning then return end
                state.rawCopper = state.rawCopper + copper
                UpdateDisplay()
            end

        elseif event == "GET_ITEM_INFO_RECEIVED" and arg1 and arg2 then
            local itemID = arg1
            local pendingCount = pendingItems[itemID]
            if pendingCount then
                pendingItems[itemID] = nil
                ProcessLootedItem(itemID, pendingCount, false)
            else
                local entry = state.lootLog[tostring(itemID)]
                if entry and not ns.Pricing.IsItemBlocked(itemID, state.sessionIgnored) then
                    local _, unitChange = RepriceLootEntry(entry, itemID)
                    state.ahCopper = state.ahCopper + unitChange * (entry.count or 1)
                    UpdateDisplay()
                    if ns.LootWindow then ns.LootWindow:UpdateList() end
                end
            end

        elseif event == "CHAT_MSG_LOOT" and arg1 then
            if debugMode then DebugPrint("CHAT_MSG_LOOT: " .. gsub(tostring(arg1), "|", "||")) end
            local lootMsg = arg1
            local isCraft = string.find(lootMsg, "You create:", 1, true)
            local isSelfLoot = string.find(lootMsg, "You receive loot:", 1, true)
                or string.find(lootMsg, "You receive item:", 1, true)
                or string.find(lootMsg, "You loot", 1, true)
            if not isSelfLoot and not isCraft then return end
            if isSelfLoot then CheckOpenWorldActivity() end
            if not state.isRunning then return end

            local itemID = tonumber(string.match(lootMsg, "|Hitem:(%d+)"))
            if not itemID then return end

            local count = tonumber(string.match(lootMsg, "|h|r%s*x(%d+)") or string.match(lootMsg, "|h%s*x(%d+)")) or 1
            ProcessLootedItem(itemID, count, true)
        end
    end)
end
-- #endregion | Events

-- #region | Commands
ns:RegisterSlashCommand("timer", function() mod:ToggleUI() end, ns.L["Toggle Farm Tracker window."], { "t" })
ns:RegisterSlashCommand("debug", function() mod:ToggleDebug() end, ns.L["Toggle loot/coin debug output."])
ns:RegisterSlashCommand("testalert", function() mod:TestDropAlert() end, ns.L["Preview high-value drop alert."])
-- #endregion | Commands
