-- #region | Locals
local _, ns = ...

local mod = ns:RegisterModule("History", {})

local MAX_HISTORY = 50
local histFrame   = nil
local histRows    = {}
local byZone = false
-- #endregion | Locals

-- #region | Functions
local function EnsureHistoryDB()
    FarmTrackerDB.history = FarmTrackerDB.history or {}
    return FarmTrackerDB.history
end

function mod:SaveSession(entry)
    if not entry then return end
    local list = EnsureHistoryDB()
    table.insert(list, 1, entry)
    while #list > MAX_HISTORY do
        table.remove(list)
    end
    if histFrame and histFrame:IsShown() then
        self:RefreshList()
    end
end

local function GroupSessionsByZone(list)
    local groups, byName = {}, {}
    for _, entry in ipairs(list) do
        local zone = entry.zone or ns.L["Unknown"]
        local group = byName[zone]
        if not group then
            group = {
                zone = zone, sessionCount = 0, duration = 0, rawCopper = 0, vendorCopper = 0,
                ahCopper = 0, netCopper = 0, runs = 0, sessionXP = 0, items = {},
            }
            byName[zone] = group
            groups[#groups + 1] = group
        end
        local duration = tonumber(entry.duration) or 0
        local net = tonumber(entry.netCopper) or 0
        local gph = tonumber(entry.gphCopper) or (duration > 0 and net * 3600 / duration or 0)
        group.sessionCount = group.sessionCount + 1
        group.duration = group.duration + duration
        group.netCopper = group.netCopper + net
        group.bestGph = math.max(group.bestGph or gph, gph)
        group.rawCopper = group.rawCopper + (tonumber(entry.rawCopper) or 0)
        group.vendorCopper = group.vendorCopper + (tonumber(entry.vendorCopper) or 0)
        group.ahCopper = group.ahCopper + (tonumber(entry.ahCopper) or 0)
        group.runs = group.runs + (tonumber(entry.runs) or 0)
        group.sessionXP = group.sessionXP + (tonumber(entry.sessionXP) or 0)
        group.dungeonMode = group.dungeonMode or entry.dungeonMode
        if type(entry.items) == "table" then
            for id, count in pairs(entry.items) do
                local itemID, quantity = tonumber(id), tonumber(count)
                if itemID and quantity and quantity > 0 then
                    group.items[itemID] = (group.items[itemID] or 0) + quantity
                end
            end
        end
    end
    for _, group in ipairs(groups) do
        group.gphCopper = group.duration > 0 and group.netCopper * 3600 / group.duration or 0
    end
    table.sort(groups, function(a, b) return a.zone:lower() < b.zone:lower() end)
    return groups
end

function mod:RefreshList()
    if not histFrame then return end
    local Utils = ns.Utils
    Utils.ApplyBackdropTheme(histFrame, false, false)

    local list = EnsureHistoryDB()
    if byZone then list = GroupSessionsByZone(list) end
    histFrame.colZone:SetText(byZone and ns.L["Zone"] or ns.L["Date & Zone"])
    histFrame.colNet:SetText(byZone and ns.L["Best Net/Hr"] or ns.L["Net Profit"])
    histFrame.colGph:SetText(byZone and ns.L["Avg Net/Hr"] or ns.L["Net / Hr"])
    histFrame.sessionsBtn:SetEnabled(byZone)
    histFrame.zonesBtn:SetEnabled(not byZone)
    if #list == 0 then
        histFrame.emptyText:Show()
    else
        histFrame.emptyText:Hide()
    end

    local rowHeight = 24
    for i, entry in ipairs(list) do
        local row = histRows[i]
        if not row then
            row = CreateFrame("Button", nil, histFrame.scrollChild)
            Utils.AnchorListRow(row, histFrame.scrollChild, i, rowHeight)
            row.listIndex = i

            local bg = row:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.04 or 0.0)

            local hl = row:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(0.2, 0.5, 0.8, 0.25)

            local delBtn = CreateFrame("Button", nil, row)
            delBtn:SetSize(16, 16)
            delBtn:SetPoint("RIGHT", -2, 0)
            delBtn:SetNormalFontObject("GameFontHighlightSmall")
            delBtn:SetText("|cffff5555x|r")
            delBtn:SetScript("OnClick", function(self)
                table.remove(EnsureHistoryDB(), self:GetParent().listIndex)
                mod:RefreshList()
            end)
            row.delBtn = delBtn

            local saveBtn = CreateFrame("Button", nil, row)
            saveBtn:SetSize(16, 16)
            saveBtn:SetPoint("RIGHT", delBtn, "LEFT", -2, 0)
            saveBtn:SetNormalFontObject("GameFontHighlightSmall")
            saveBtn:SetText("|cff00ff00+|r")
            saveBtn:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(byZone and ns.L["Save all sessions in this zone as an averaged farm"]
                    or ns.L["Save this session as a Farm Finder spot"], 0.2, 1, 0.2)
                GameTooltip:Show()
            end)
            saveBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
            saveBtn:SetScript("OnClick", function(self)
                local finder = ns.Modules.FarmFinder
                if finder then finder:PromptSaveFromHistory(self:GetParent().entryData) end
            end)
            row.saveBtn = saveBtn

            local gphTxt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            gphTxt:SetPoint("RIGHT", saveBtn, "LEFT", -6, 0)
            gphTxt:SetWidth(86)
            gphTxt:SetJustifyH("RIGHT")
            row.gphTxt = gphTxt

            local netTxt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            netTxt:SetPoint("RIGHT", gphTxt, "LEFT", -6, 0)
            netTxt:SetWidth(72)
            netTxt:SetJustifyH("RIGHT")
            row.netTxt = netTxt

            local durTxt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            durTxt:SetPoint("RIGHT", netTxt, "LEFT", -6, 0)
            durTxt:SetWidth(50)
            durTxt:SetJustifyH("RIGHT")
            row.durTxt = durTxt

            local zoneTxt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            zoneTxt:SetPoint("LEFT", 4, 0)
            zoneTxt:SetPoint("RIGHT", durTxt, "LEFT", -6, 0)
            zoneTxt:SetJustifyH("LEFT")
            zoneTxt:SetWordWrap(false)
            row.zoneTxt = zoneTxt

            row:SetScript("OnEnter", function(self)
                local e = self.entryData
                if not e then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                local zone = e.zone or ns.L["Unknown"]
                if e.dateStr then zone = zone .. "  |cffaaaaaa(" .. e.dateStr .. ")|r" end
                GameTooltip:AddLine("|cff00ccff" .. zone .. "|r", 1, 1, 1)
                if e.sessionCount then
                    GameTooltip:AddDoubleLine(ns.L["Sessions"], tostring(e.sessionCount))
                    GameTooltip:AddDoubleLine(ns.L["Best Net/Hr"], Utils.FormatMoneyUI(e.bestGph) .. "/hr")
                end
                if e.charName and e.charName ~= "" then
                    GameTooltip:AddDoubleLine("Character:", e.charName, 0.7, 0.7, 0.7, 1, 1, 1)
                end
                GameTooltip:AddDoubleLine("Duration:", Utils.FormatDuration(e.duration), 0.7, 0.7, 0.7, 1, 1, 1)
                if not e.sessionCount then
                    GameTooltip:AddDoubleLine("GPH Mode:", (e.modeTag or "AH") .. " + Raw", 0.7, 0.7, 0.7, 0.4, 0.85, 1)
                end
                GameTooltip:AddLine(" ")
                GameTooltip:AddDoubleLine("Raw Looted Coin:", Utils.FormatMoneyUI(e.rawCopper), 0.7, 0.7, 0.7, 1, 1, 1)
                GameTooltip:AddDoubleLine("Items (Vendor):", Utils.FormatMoneyUI(e.vendorCopper), 0.7, 0.7, 0.7, 1, 1, 1)
                GameTooltip:AddDoubleLine("Items (AH / Est):", Utils.FormatMoneyUI(e.ahCopper), 0.7, 0.7, 0.7, 1, 1, 1)
                GameTooltip:AddDoubleLine("|cffffd700Net Profit:|r", Utils.FormatMoneyUI(e.netCopper), 1, 0.85, 0, 1, 1, 1)
                GameTooltip:AddDoubleLine("|cff00ccffNet Gold / Hr:|r", Utils.FormatMoneyUI(e.gphCopper) .. "/hr", 0, 0.8, 1, 1, 1, 1)

                if e.dungeonMode or (e.runs or 0) > 0 or (e.sessionXP or 0) > 0 then
                    GameTooltip:AddLine(" ")
                    if e.dungeonMode or (e.runs or 0) > 0 then
                        GameTooltip:AddDoubleLine("Completed Runs:", tostring(e.runs or 0), 0.7, 0.7, 0.7, 1, 1, 1)
                    end
                    if (e.sessionXP or 0) > 0 then
                        GameTooltip:AddDoubleLine("Session XP:", "|cffc080ff" .. Utils.FormatXP(e.sessionXP) .. "|r", 0.7, 0.7, 0.7, 1, 1, 1)
                    end
                end
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine("|cffaaaaaaClick row to copy summary  |  Click |cff00ff00+|cffaaaaaa to save as Farm|r")
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function() GameTooltip:Hide() end)

            row:SetScript("OnClick", function(self)
                local e = self.entryData
                if not e then return end
                local runStr = (e.runs or 0) > 0 and (" // Runs: " .. e.runs) or ""
                local text = string.format(
                    "[Farm Tracker] %s (%s) - Time: %s%s // Net (%s+Raw): %s (%s/hr) // Raw: %s // Vendor: %s // AH/Est: %s",
                    e.zone or "Unknown",
                    e.dateStr or "",
                    Utils.FormatDuration(e.duration),
                    runStr,
                    e.modeTag or "AH",
                    Utils.FormatMoneyPlain(e.netCopper),
                    Utils.FormatMoneyPlain(e.gphCopper),
                    Utils.FormatMoneyPlain(e.rawCopper),
                    Utils.FormatMoneyPlain(e.vendorCopper),
                    Utils.FormatMoneyPlain(e.ahCopper)
                )
                Utils.ShowCopyPopup(text, "|cff00ccffCopy Session Summary|r")
            end)

            histRows[i] = row
        end

        row.entryData = entry

        local datePrefix = entry.dateStr and ("|cffaaaaaa" .. entry.dateStr .. "|r  ") or ""
        local zone = entry.zone or "Unknown"
        if entry.sessionCount then zone = string.format(ns.L["%s (%d sessions)"], zone, entry.sessionCount) end
        row.zoneTxt:SetText(datePrefix .. zone)
        row.durTxt:SetText("|cffcccccc" .. Utils.FormatDuration(entry.duration) .. "|r")
        row.netTxt:SetText(Utils.FormatMoneyUI(entry.bestGph or entry.netCopper) .. (byZone and "/hr" or ""))
        row.gphTxt:SetText(Utils.FormatMoneyUI(entry.gphCopper) .. "/hr")
        row.delBtn:SetShown(not byZone)

        row:Show()
    end

    for i = #list + 1, #histRows do
        histRows[i].entryData = nil
        histRows[i]:Hide()
    end

    histFrame.scrollChild:SetHeight(math.max(#list * rowHeight, 1))
end

local function CreateHistoryUI()
    if histFrame then return histFrame end

    local f = CreateFrame("Frame", "FarmTrackerHistoryFrame", UIParent, "BackdropTemplate")
    tinsert(UISpecialFrames, "FarmTrackerHistoryFrame")
    f:SetSize(510, 340)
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
    title:SetText("|cff00ccffFarm Tracker|r Session History")

    local closeBtn = CreateFrame("Button", nil, f)
    closeBtn:SetSize(20, 20)
    closeBtn:SetPoint("TOPRIGHT", -8, -8)
    closeBtn:SetNormalFontObject("GameFontNormal")
    closeBtn:SetText("|cffff5555X|r")
    closeBtn:SetScript("OnClick", function() f:Hide() end)

    local zonesBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    zonesBtn:SetSize(66, 19)
    zonesBtn:SetPoint("RIGHT", closeBtn, "LEFT", -8, 0)
    zonesBtn:SetText(ns.L["By Zone"])
    zonesBtn:SetScript("OnClick", function()
        byZone = true
        mod:RefreshList()
    end)
    f.zonesBtn = zonesBtn
    local sessionsBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    sessionsBtn:SetSize(66, 19)
    sessionsBtn:SetPoint("RIGHT", zonesBtn, "LEFT", -4, 0)
    sessionsBtn:SetText(ns.L["Sessions"])
    sessionsBtn:SetScript("OnClick", function()
        byZone = false
        mod:RefreshList()
    end)
    f.sessionsBtn = sessionsBtn

    local div1 = f:CreateTexture(nil, "ARTWORK")
    div1:SetColorTexture(0.25, 0.25, 0.3, 0.8)
    div1:SetSize(482, 1)
    div1:SetPoint("TOP", 0, -34)

    -- Column Headers
    local colZone = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    colZone:SetPoint("TOPLEFT", 14, -40)
    colZone:SetText("|cffaaaaaaDate & Zone|r")
    f.colZone = colZone

    local colGph = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    colGph:SetPoint("TOPRIGHT", -72, -40)
    colGph:SetWidth(86)
    colGph:SetJustifyH("RIGHT")
    colGph:SetText("|cffaaaaaaNet / Hr|r")
    f.colGph = colGph

    local colNet = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    colNet:SetPoint("RIGHT", colGph, "LEFT", -6, 0)
    colNet:SetWidth(72)
    colNet:SetJustifyH("RIGHT")
    colNet:SetText("|cffaaaaaaNet Profit|r")
    f.colNet = colNet

    local colDur = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    colDur:SetPoint("RIGHT", colNet, "LEFT", -6, 0)
    colDur:SetWidth(50)
    colDur:SetJustifyH("RIGHT")
    colDur:SetText("|cffaaaaaaTime|r")

    local div2 = f:CreateTexture(nil, "ARTWORK")
    div2:SetColorTexture(0.25, 0.25, 0.3, 0.8)
    div2:SetSize(482, 1)
    div2:SetPoint("TOP", 0, -56)

    local scrollFrame = CreateFrame("ScrollFrame", "FarmTrackerHistoryScroll", f, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", 10, -60)
    scrollFrame:SetPoint("BOTTOMRIGHT", -32, 42)

    local scrollChild = CreateFrame("Frame", nil, scrollFrame)
    scrollChild:SetWidth(462)
    scrollChild:SetHeight(1)
    scrollFrame:SetScrollChild(scrollChild)

    f.scrollFrame = scrollFrame
    f.scrollChild = scrollChild

    local emptyText = f:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    emptyText:SetPoint("CENTER", 0, 0)
    emptyText:SetText("No saved sessions yet. Click Reset after a farm run to log it.")
    f.emptyText = emptyText

    local clearBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    clearBtn:SetSize(96, 22)
    clearBtn:SetPoint("BOTTOMLEFT", 14, 12)
    clearBtn:SetText("|cffff6666Clear All|r")
    clearBtn:SetScript("OnClick", function()
        wipe(EnsureHistoryDB())
        mod:RefreshList()
    end)

    local doneBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    doneBtn:SetSize(96, 22)
    doneBtn:SetPoint("BOTTOMRIGHT", -14, 12)
    doneBtn:SetText("Close")
    doneBtn:SetScript("OnClick", function() f:Hide() end)

    f:Hide()
    histFrame = f
    ns.Utils.ApplyBackdropTheme(f, false, false)
    return f
end

function mod:RefreshTheme()
    if histFrame then
        ns.Utils.ApplyBackdropTheme(histFrame, false, false)
    end
end

function mod:ToggleUI()

    if not (ns.db and ns.db.farmTimer) then
        ns:Print(ns.Colors.red .. "Farm Tracker is disabled. Enable it in /ft config." .. ns.Colors.reset)
        return
    end

    local f = CreateHistoryUI()
    if f:IsShown() then
        f:Hide()
    else
        self:RefreshList()
        f:Show()
        f:Raise()
    end
end
-- #endregion | Functions

-- #region | Commands
ns:RegisterSlashCommand("history", function() mod:ToggleUI() end, ns.L["Open Session History."], { "hist", "log" })
-- #endregion | Commands
