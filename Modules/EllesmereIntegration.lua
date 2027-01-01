-- #region | Locals
local _, ns = ...

local Utils = ns.Utils
local mod = ns:RegisterModule("EllesmereIntegration", {})
ns.EllesmereIntegration = mod

local PLUGIN_ID    = "FarmTracker"
local activeSkin   = nil
local skinTargets  = {} -- [frame] = { kind = "...", arg = ... }
local dropdownMenu = nil
local DROPDOWN_STYLE = {
    rowHeight = 22, maxHeight = 210, padding = 8,
    highlightAlpha = 0.12, selectionAlpha = 0.22,
    useAccentText = true,
}
-- #endregion | Locals

-- #region | Functions
local function HideDropdowns()
    if dropdownMenu then dropdownMenu:Hide() end
end

local function GetAccentRGB()
    if activeSkin and type(activeSkin.GetAccentColor) == "function" then
        local r, g, b = activeSkin.GetAccentColor()
        if r and g and b then return r, g, b end
    end
    return 0.96, 0.48, 0.16
end

local function GetEUIFont()
    if activeSkin and type(activeSkin.GetFont) == "function" then
        local path, flag = activeSkin.GetFont()
        if path and path ~= "" then return path, flag or "" end
    end
    return STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", ""
end

-- =============================================================================
-- Skinning Engine (Official EllesmereUI SKINNING_API)
-- =============================================================================
local function ApplyPrimitive(S, frame, entry)
    if not (S and frame and entry) then return end
    local kind = entry.kind
    local arg  = entry.arg

    if kind == "Shell" and S.Shell then
        S.Shell(frame, arg)
    elseif kind == "Panel" and S.Panel then
        S.Panel(frame, arg)
    elseif kind == "Button" and S.Button then
        S.Button(frame, arg)
    elseif kind == "CloseButton" and S.CloseButton then
        if frame.SetText then frame:SetText("") end
        S.CloseButton(frame)
    elseif kind == "Checkbox" and S.Checkbox then
        S.Checkbox(frame, arg)
    elseif kind == "EditBox" and S.EditBox then
        S.EditBox(frame, arg)
    elseif kind == "ScrollBar" and S.ScrollBar then
        S.ScrollBar(frame)
    elseif kind == "BarFill" and S.ApplyBarFill then
        S.ApplyBarFill(frame)
    end
end

function mod:IsSkinActive()
    if not activeSkin then return false end
    if type(activeSkin.IsEnabled) == "function" then
        return activeSkin.IsEnabled() == true
    end
    return true
end

function mod:GetSkin()
    return activeSkin
end

function mod:RegisterSkinTarget(frame, kind, arg)
    if not frame or not kind then return end
    local entry = { kind = kind, arg = arg }
    skinTargets[frame] = entry

    if self:IsSkinActive() then
        ApplyPrimitive(activeSkin, frame, entry)
    end
end

local function SkinAllRegisteredTargets(S)
    for frame, entry in pairs(skinTargets) do
        ApplyPrimitive(S, frame, entry)
    end

    local namedShells = {
        "FarmTrackerLootFrame",
        "FarmTrackerHistoryFrame",
        "FarmTrackerFarmFinderFrame",
    }
    for _, name in ipairs(namedShells) do
        local f = _G[name]
        if f and not skinTargets[f] then
            skinTargets[f] = { kind = "Shell" }
            ApplyPrimitive(S, f, skinTargets[f])
        end
    end

    local namedScrolls = {
        "FarmTrackerLootScroll",
        "FarmTrackerHistoryScroll",
        "FarmTrackerFarmFinderScroll",
    }
    for _, name in ipairs(namedScrolls) do
        local sb = _G[name .. "ScrollBar"]
        if sb and not skinTargets[sb] then
            skinTargets[sb] = { kind = "ScrollBar" }
            ApplyPrimitive(S, sb, skinTargets[sb])
        end
    end

    if ns.Tracker and ns.Tracker.RefreshSettings then
        ns.Tracker:RefreshSettings()
    end
end

-- =============================================================================
-- Refresh & Shared Dropdown Menu
-- =============================================================================
local function RefreshEUIPage(forceRebuild)
    if _G.EllesmereUI and _G.EllesmereUI.RefreshPage then
        _G.EllesmereUI:RefreshPage(forceRebuild and true or false)
    end
end

local function ShowDropdownMenu(anchorBtn, items, selectedKey, onSelect, opts)
    opts = opts or {}
    if dropdownMenu and dropdownMenu:IsShown() and dropdownMenu.ownerBtn == anchorBtn then
        dropdownMenu:Hide()
        return
    end

    if not dropdownMenu then
        local m = CreateFrame("Frame", "FarmTrackerEUIDropdown", UIParent, "BackdropTemplate")
        m:SetFrameStrata("FULLSCREEN_DIALOG")
        m:SetClampedToScreen(true)
        m:SetBackdrop({
            bgFile   = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            edgeSize = 1,
        })
        m:SetBackdropColor(0.08, 0.08, 0.10, 0.98)
        m:SetBackdropBorderColor(0.28, 0.28, 0.34, 1)

        local sf = CreateFrame("ScrollFrame", "FarmTrackerEUIDropdownScroll", m, "UIPanelScrollFrameTemplate")
        sf:SetPoint("TOPLEFT", 4, -4)
        sf:SetPoint("BOTTOMRIGHT", -22, 4)
        if sf.ScrollBar then ns.Utils.SkinScrollBar(sf.ScrollBar) end

        local sc = CreateFrame("Frame", nil, sf)
        sc:SetHeight(1)
        sf:SetScrollChild(sc)
        m.scrollFrame = sf
        m.scrollChild = sc
        m.rows = {}
        m:Hide()
        dropdownMenu = m
    end

    local ar, ag, ab = GetAccentRGB()
    DROPDOWN_STYLE.font = GetEUIFont()
    DROPDOWN_STYLE.red, DROPDOWN_STYLE.green, DROPDOWN_STYLE.blue = ar, ag, ab
    Utils.ShowSettingsDropdown(dropdownMenu, anchorBtn, items, selectedKey, onSelect, opts, DROPDOWN_STYLE)
end

-- =============================================================================
-- 2-Column EUI-Style Grid Builder (Rounded Pill Toggles + Circular Sliders)
-- =============================================================================
local function CreateGridBuilder(parent, startY, isPrebuild)
    local W = _G.EllesmereUI.Widgets
    local y = startY
    local col = 0 -- 0 = left, 1 = right
    local ROW_H = 38
    local ROW_GAP = 2
    local euiFont = GetEUIFont()

    local G = {}

    function G:FlushRow()
        if col == 1 then
            col = 0
            y = y - (ROW_H + ROW_GAP)
        end
    end

    function G:Section(title)
        self:FlushRow()
        local _, h = W:SectionHeader(parent, title, y)
        y = y - h
    end

    local function NextCell(fullWidth)
        if fullWidth then
            G:FlushRow()
            local cellY = y
            y = y - (ROW_H + ROW_GAP)
            if isPrebuild then return nil end

            local f = CreateFrame("Frame", nil, parent)
            f:SetHeight(ROW_H)
            f:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, cellY)
            f:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -12, cellY)
            local bg = f:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            bg:SetColorTexture(1, 1, 1, 0.03)
            return f
        end

        local curCol = col
        local cellY  = y
        if curCol == 0 then
            col = 1
        else
            col = 0
            y = y - (ROW_H + ROW_GAP)
        end

        if isPrebuild then return nil end

        local f = CreateFrame("Frame", nil, parent)
        f:SetHeight(ROW_H)
        if curCol == 0 then
            f:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, cellY)
            f:SetPoint("TOPRIGHT", parent, "TOP", -4, cellY)
        else
            f:SetPoint("TOPLEFT", parent, "TOP", 4, cellY)
            f:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -12, cellY)
        end

        local bg = f:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(1, 1, 1, 0.03)
        return f
    end

    local function AddCellLabel(cell, text, disabled)
        local lbl = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        lbl:SetFont(euiFont, 12, "")
        lbl:SetPoint("LEFT", 12, 0)
        lbl:SetJustifyH("LEFT")
        lbl:SetText(text)
        if disabled then
            lbl:SetTextColor(0.45, 0.45, 0.48)
        else
            lbl:SetTextColor(0.92, 0.92, 0.92)
        end
        return lbl
    end

    function G:Toggle(label, getter, setter, disabled)
        local cell = NextCell(false)
        if not cell then return end
        AddCellLabel(cell, label, disabled)

        local pill = CreateFrame("Button", nil, cell)
        pill:SetSize(38, 18)
        pill:SetPoint("RIGHT", -12, 0)

        local function MakeCircle(parentFrame, size, layer, sublevel)
            local tex = parentFrame:CreateTexture(nil, layer, nil, sublevel or 0)
            tex:SetSize(size, size)
            tex:SetTexture("Interface\\Buttons\\WHITE8x8")
            local mask = parentFrame:CreateMaskTexture()
            mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            mask:SetAllPoints(tex)
            tex:AddMaskTexture(mask)
            return tex
        end

        local leftCap = MakeCircle(pill, 18, "BACKGROUND", 0)
        leftCap:SetPoint("LEFT", 0, 0)

        local rightCap = MakeCircle(pill, 18, "BACKGROUND", 0)
        rightCap:SetPoint("RIGHT", 0, 0)

        local midBar = pill:CreateTexture(nil, "BACKGROUND", nil, 0)
        midBar:SetPoint("TOPLEFT", pill, "TOPLEFT", 9, 0)
        midBar:SetPoint("BOTTOMRIGHT", pill, "BOTTOMRIGHT", -9, 0)
        midBar:SetTexture("Interface\\Buttons\\WHITE8x8")

        local knob = MakeCircle(pill, 14, "OVERLAY", 2)
        knob:SetVertexColor(1, 1, 1, disabled and 0.55 or 1)

        local function Paint()
            local on = getter() == true
            local ar, ag, ab = GetAccentRGB()
            local r, g, b, a
            if on then
                r, g, b, a = ar, ag, ab, (disabled and 0.35 or 1)
            else
                r, g, b, a = 0.25, 0.25, 0.28, (disabled and 0.35 or 1)
            end

            leftCap:SetVertexColor(r, g, b, a)
            rightCap:SetVertexColor(r, g, b, a)
            midBar:SetVertexColor(r, g, b, a)

            knob:ClearAllPoints()
            if on then
                knob:SetPoint("RIGHT", -2, 0)
            else
                knob:SetPoint("LEFT", 2, 0)
            end
        end

        Paint()
        if not disabled then
            pill:SetScript("OnClick", function()
                setter(not getter())
                Paint()
            end)
        end
    end

    function G:Dropdown(label, getText, onOpen, disabled)
        local cell = NextCell(false)
        if not cell then return end
        AddCellLabel(cell, label, disabled)

        local btn = CreateFrame("Button", nil, cell, "BackdropTemplate")
        btn:SetSize(166, 24)
        btn:SetPoint("RIGHT", -12, 0)
        btn:SetBackdrop({
            bgFile   = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            edgeSize = 1,
        })
        btn:SetBackdropColor(0.06, 0.06, 0.08, 0.95)
        btn:SetBackdropBorderColor(0.28, 0.28, 0.34, 1)

        local txt = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        txt:SetFont(euiFont, 11, "")
        txt:SetPoint("LEFT", 8, 0)
        txt:SetPoint("RIGHT", -20, 0)
        txt:SetJustifyH("LEFT")
        txt:SetWordWrap(false)
        txt:SetText(getText())
        if disabled then
            txt:SetTextColor(0.45, 0.45, 0.48)
        else
            txt:SetTextColor(0.92, 0.92, 0.92)
        end

        local arrow = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        arrow:SetFont(euiFont, 10, "")
        arrow:SetPoint("RIGHT", -7, 0)
        arrow:SetText("v")
        arrow:SetTextColor(0.65, 0.65, 0.70)

        btn.SetDisplayText = function(_, t) txt:SetText(t) end

        if not disabled then
            btn:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(0.48, 0.48, 0.56, 1) end)
            btn:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(0.28, 0.28, 0.34, 1) end)
            btn:SetScript("OnClick", function(self) onOpen(self) end)
        end
    end

    function G:EditBox(label, getValue, onCommit, boxWidth)
        local cell = NextCell(false)
        if not cell then return end
        AddCellLabel(cell, label, false)

        local box = CreateFrame("EditBox", nil, cell, "BackdropTemplate")
        box:SetSize(boxWidth or 88, 24)
        box:SetPoint("RIGHT", -12, 0)
        box:SetAutoFocus(false)
        box:SetJustifyH("CENTER")
        box:SetFont(euiFont, 11, "")
        box:SetTextColor(0.95, 0.95, 0.95)
        box:SetBackdrop({
            bgFile   = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            edgeSize = 1,
        })
        box:SetBackdropColor(0.05, 0.05, 0.07, 0.95)
        box:SetBackdropBorderColor(0.28, 0.28, 0.34, 1)
        box:SetText(tostring(getValue() or ""))

        local function Commit(self)
            local updated = onCommit(self:GetText())
            if updated ~= nil then
                self:SetText(tostring(updated))
            end
        end

        box:SetScript("OnEnterPressed", function(self) Commit(self); self:ClearFocus() end)
        box:SetScript("OnEscapePressed", function(self) self:SetText(tostring(getValue() or "")); self:ClearFocus() end)
        box:SetScript("OnEditFocusLost", Commit)
    end

    function G:Slider(label, minVal, maxVal, step, getValue, onChange, formatFn)
        local cell = NextCell(false)
        if not cell then return end
        AddCellLabel(cell, label, false)

        local ar, ag, ab = GetAccentRGB()

        local valBox = CreateFrame("Frame", nil, cell, "BackdropTemplate")
        valBox:SetSize(44, 22)
        valBox:SetPoint("RIGHT", -12, 0)
        valBox:SetBackdrop({
            bgFile   = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            edgeSize = 1,
        })
        valBox:SetBackdropColor(0.05, 0.05, 0.07, 0.95)
        valBox:SetBackdropBorderColor(0.28, 0.28, 0.34, 1)

        local valTxt = valBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        valTxt:SetFont(euiFont, 11, "")
        valTxt:SetPoint("CENTER", 0, 0)

        local slider = CreateFrame("Slider", nil, cell)
        slider:SetSize(112, 16)
        slider:SetPoint("RIGHT", valBox, "LEFT", -10, 0)
        slider:SetOrientation("HORIZONTAL")
        slider:SetMinMaxValues(minVal, maxVal)
        slider:SetValueStep(step)
        slider:SetObeyStepOnDrag(true)

        local track = slider:CreateTexture(nil, "BACKGROUND")
        track:SetHeight(4)
        track:SetPoint("LEFT", 0, 0)
        track:SetPoint("RIGHT", 0, 0)
        track:SetColorTexture(0.22, 0.22, 0.26, 1)

        local fill = slider:CreateTexture(nil, "ARTWORK")
        fill:SetHeight(4)
        fill:SetPoint("LEFT", track, "LEFT", 0, 0)
        fill:SetColorTexture(ar, ag, ab, 1)

        local hitThumb = slider:CreateTexture(nil, "OVERLAY")
        hitThumb:SetSize(14, 14)
        hitThumb:SetColorTexture(0, 0, 0, 0)
        slider:SetThumbTexture(hitThumb)

        local circleThumb = slider:CreateTexture(nil, "OVERLAY", nil, 2)
        circleThumb:SetSize(14, 14)
        circleThumb:SetPoint("CENTER", hitThumb, "CENTER", 0, 0)
        circleThumb:SetTexture("Interface\\Buttons\\WHITE8x8")
        circleThumb:SetVertexColor(ar, ag, ab, 1)

        local thumbMask = slider:CreateMaskTexture()
        thumbMask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        thumbMask:SetAllPoints(circleThumb)
        circleThumb:AddMaskTexture(thumbMask)

        local function UpdateVisual(v)
            local pct = (v - minVal) / math.max(maxVal - minVal, 0.0001)
            fill:SetWidth(math.max(1, 112 * pct))
            valTxt:SetText(formatFn and formatFn(v) or tostring(v))
        end

        local cur = getValue()
        slider:SetValue(cur)
        UpdateVisual(cur)

        slider:SetScript("OnValueChanged", function(_, val)
            UpdateVisual(val)
            onChange(val)
        end)
    end

    function G:ColorSwatch(label, getColor, onPick, disabled)
        local cell = NextCell(false)
        if not cell then return end
        AddCellLabel(cell, label, disabled)

        local swatch = CreateFrame("Button", nil, cell, "BackdropTemplate")
        swatch:SetSize(24, 24)
        swatch:SetPoint("RIGHT", -12, 0)
        swatch:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
        swatch:SetBackdropBorderColor(0.55, 0.55, 0.60, disabled and 0.4 or 1)

        local tex = swatch:CreateTexture(nil, "ARTWORK")
        tex:SetPoint("TOPLEFT", 1, -1)
        tex:SetPoint("BOTTOMRIGHT", -1, 1)
        local c = getColor() or { r = 0.0, g = 0.72, b = 0.95 }
        tex:SetColorTexture(c.r or 0.0, c.g or 0.72, c.b or 0.95, disabled and 0.35 or 1)

        if not disabled then
            swatch:SetScript("OnClick", function() onPick(tex) end)
        end
    end

    function G:ActionButton(label, btnText, onClick)
        local cell = NextCell(false)
        if not cell then return end
        AddCellLabel(cell, label, false)

        local btn = CreateFrame("Button", nil, cell, "UIPanelButtonTemplate")
        btn:SetSize(120, 24)
        btn:SetPoint("RIGHT", -12, 0)
        btn:SetNormalFontObject("GameFontHighlightSmall")
        btn:SetText(btnText)
        btn:SetScript("OnClick", onClick)
        ns.Utils.SkinButton(btn)
    end

    function G:CustomFullRow(height, buildFn)
        self:FlushRow()
        local rowY = y
        y = y - (height + ROW_GAP)
        if isPrebuild then return end
        local f = CreateFrame("Frame", nil, parent)
        f:SetHeight(height)
        f:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, rowY)
        f:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -12, rowY)
        buildFn(f)
    end

    function G:GetHeight()
        self:FlushRow()
        return math.abs(y) + 18
    end

    return G
end

-- =============================================================================
-- Options Plugin Engine (Official EllesmereUI PLUGINS_API)
-- =============================================================================
local function BuildPage(pageName, parent, yOffset)
    local isPrebuild = _G.EllesmereUI.IsSearchPrebuild and _G.EllesmereUI.IsSearchPrebuild()
    local G = CreateGridBuilder(parent, yOffset, isPrebuild)

    -- =========================================================================
    -- PAGE 1: SETTINGS (All Categories Combined in 2-Column EUI Grid)
    -- =========================================================================
    if pageName == "Settings" then

        G:Toggle("Enable Farm Tracker (requires /reload)",
            function() return ns.db.farmTimer == true end,
            function(v)
                ns.db.farmTimer = v
                Utils.NotifySettingsChanged()
                Utils.ShowReloadPopup("Enabling or disabling Farm Tracker requires a UI reload to apply.")
            end)

        -- 1. APPEARANCE & FONT
        G:Section("APPEARANCE & FONT")

        G:Toggle("Use EllesmereUI Global Font",
            function() return ns.db.useEUIGlobalFont ~= false end,
            function(v)
                ns.db.useEUIGlobalFont = v
                Utils.NotifySettingsChanged()
                RefreshEUIPage(true)
            end)

        local useGlobalFont = (ns.db.useEUIGlobalFont ~= false)
        G:Dropdown("Individual Font Family",
            function() return useGlobalFont and "EUI Global Font" or (ns.db.timerFont or "Friz Quadrata TT") end,
            function(btn)
                local items = Utils.GetAvailableFonts()
                ShowDropdownMenu(btn, items, ns.db.timerFont, function(sel)
                    ns.db.timerFont = sel.key
                    btn:SetDisplayText(sel.label)
                    Utils.NotifySettingsChanged()
                end, { isFont = true })
            end,
            useGlobalFont)

        G:EditBox("Font Size (px)",
            function() return tonumber(ns.db.timerFontSize) or 11 end,
            function(txt)
                local val = tonumber(strtrim(txt or ""))
                if not val then return ns.db.timerFontSize or 11 end
                val = Utils.Clamp(math.floor(val + 0.5), 6, 72)
                ns.db.timerFontSize = val
                Utils.NotifySettingsChanged()
                return val
            end, 68)

        G:EditBox("Window Scale (%)",
            function() return tonumber(ns.db.timerWindowScale) or 100 end,
            function(txt)
                local val = tonumber(string.gsub(strtrim(txt or ""), "%%", ""))
                if not val then return ns.db.timerWindowScale or 100 end
                val = Utils.Clamp(math.floor(val + 0.5), 30, 300)
                ns.db.timerWindowScale = val
                Utils.NotifySettingsChanged()
                return val
            end, 68)

        -- Only show fallback theme & opacity when EUI third-party skinning is turned off
        if not mod:IsSkinActive() then
            G:Slider("Background Opacity", 0.10, 1.00, 0.05,
                function() return tonumber(ns.db.timerBgAlpha) or 0.92 end,
                function(val)
                    val = math.floor((val * 20) + 0.5) / 20
                    ns.db.timerBgAlpha = val
                    Utils.NotifySettingsChanged()
                end,
                function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end)

            G:Toggle("Use Blizzard Classic Frame Style",
                function() return ns.db.timerTheme == "classic" end,
                function(v)
                    ns.db.timerTheme = v and "classic" or "dark"
                    Utils.NotifySettingsChanged()
                end)
        end

        -- 2. WINDOW & GENERAL
        G:Section("WINDOW & GENERAL")
        G:Toggle("Show Minimap Button (requires /reload)",
            function() return ns.db.timerMinimap == true end,
            function(v)
                ns.db.timerMinimap = v
                Utils.NotifySettingsChanged()
                Utils.ShowReloadPopup("Toggling the Minimap Button requires a UI reload to apply.")
            end)
        G:Toggle("Lock Window Position & Size",
            function() return ns.db.timerLocked == true end,
            function(v) ns.db.timerLocked = v; Utils.NotifySettingsChanged() end)
        G:Toggle("Compact Mode",
            function() return ns.db.compactMode == true end,
            function(v) ns.db.compactMode = v; Utils.NotifySettingsChanged() end)
        G:Toggle("Click-Through When Compact",
            function() return ns.db.compactClickThru == true end,
            function(v) ns.db.compactClickThru = v; Utils.NotifySettingsChanged() end)

        -- 3. TRACKER ROWS
        G:Section("TRACKER ROWS")
        G:Toggle("Net Session Profit",
            function() return ns.db.showTotalGold == true end,
            function(v) ns.db.showTotalGold = v; Utils.NotifySettingsChanged() end)
        G:Toggle("Session XP / Hr",
            function() return ns.db.showXpPerHour == true end,
            function(v) ns.db.showXpPerHour = v; Utils.NotifySettingsChanged() end)
        G:Toggle("Time to Level",
            function() return ns.db.showTimeToLevel == true end,
            function(v) ns.db.showTimeToLevel = v; Utils.NotifySettingsChanged() end)
        G:Toggle("Show Free Bag Slots",
            function() return ns.db.showBagSpace == true end,
            function(v) ns.db.showBagSpace = v; Utils.NotifySettingsChanged() end)

        -- Dungeon Rows
        G:Section("DUNGEON ROWS")
        G:Toggle("Total Runs",
            function() return ns.db.showTotalRuns == true end,
            function(v) ns.db.showTotalRuns = v; Utils.NotifySettingsChanged() end)
        G:Toggle("Runs / Hour",
            function() return ns.db.showRunsPerHour == true end,
            function(v) ns.db.showRunsPerHour = v; Utils.NotifySettingsChanged() end)
        G:Toggle("Fastest Run",
            function() return ns.db.showFastestRun == true end,
            function(v) ns.db.showFastestRun = v; Utils.NotifySettingsChanged() end)
        G:Toggle("Hourly Lockout Warning",
            function() return ns.db.showLockoutWarning == true end,
            function(v) ns.db.showLockoutWarning = v; Utils.NotifySettingsChanged() end)

        -- 4. SESSION GOLD GOAL BAR
        G:Section("SESSION GOLD GOAL BAR")
        G:Toggle("Show Session Gold Goal Bar",
            function() return ns.db.showGoalBar == true end,
            function(v) ns.db.showGoalBar = v; Utils.NotifySettingsChanged() end)

        G:EditBox("Session Gold Goal (e.g. 100g)",
            function() return Utils.FormatGoldInput(ns.db.sessionGoalCopper) end,
            function(txt)
                ns.db.sessionGoalCopper = Utils.ParseGoldInput(txt, ns.db.sessionGoalCopper)
                Utils.NotifySettingsChanged()
                return Utils.FormatGoldInput(ns.db.sessionGoalCopper)
            end, 96)

        local useEUIBar = (ns.db.useEUIGlobalBar ~= false) and mod:IsSkinActive()
        G:Toggle("Use EUI Global Bar Style",
            function() return ns.db.useEUIGlobalBar ~= false end,
            function(v)
                ns.db.useEUIGlobalBar = v
                Utils.NotifySettingsChanged()
                RefreshEUIPage(true)
            end,
            not mod:IsSkinActive())

        G:Toggle("Color by Completion",
            function() return ns.db.goalBarColorMode == "completion" end,
            function(v)
                ns.db.goalBarColorMode = v and "completion" or "solid"
                Utils.NotifySettingsChanged()
            end)

        G:ColorSwatch("Solid Bar Color",
            function() return ns.db.goalBarColor end,
            function(tex)
                Utils.OpenColorPicker(ns.db.goalBarColor, function(r, g, b)
                    ns.db.goalBarColor = { r = r, g = g, b = b }
                    tex:SetColorTexture(r, g, b, 1)
                    Utils.NotifySettingsChanged()
                end)
            end,
            useEUIBar)

        G:Dropdown("Bar Texture",
            function() return useEUIBar and "EUI Global Bar" or (ns.db.goalBarTexture or "Blizzard") end,
            function(btn)
                local items = Utils.GetAvailableBarTextures()
                ShowDropdownMenu(btn, items, ns.db.goalBarTexture, function(sel)
                    ns.db.goalBarTexture = sel.key
                    btn:SetDisplayText(sel.label)
                    Utils.NotifySettingsChanged()
                end, { isTexture = true })
            end,
            useEUIBar)

        -- 5. LOOT, AH & ALERTS
        G:Section("LOOT, AH & ALERTS")
        G:Dropdown("AH Price Source",
            function() return Utils.GetLabelForKey(Utils.AH_SOURCES, ns.db.ahPriceSource or "AUTO", Utils.AH_SOURCES[1].label) end,
            function(btn)
                ShowDropdownMenu(btn, Utils.AH_SOURCES, ns.db.ahPriceSource or "AUTO", function(sel)
                    ns.db.ahPriceSource = sel.key
                    btn:SetDisplayText(sel.label)
                    Utils.NotifySettingsChanged(false, true)
                end)
            end)

        G:Dropdown("Disenchant Value (BoP/BoE)",
            function() return Utils.GetLabelForKey(Utils.DE_MODES, ns.db.deValueMode or "AUTO", Utils.DE_MODES[1].label) end,
            function(btn)
                ShowDropdownMenu(btn, Utils.DE_MODES, ns.db.deValueMode or "AUTO", function(sel)
                    ns.db.deValueMode = sel.key
                    btn:SetDisplayText(sel.label)
                    Utils.NotifySettingsChanged(false, true)
                end)
            end)

        G:Toggle("Enable High-Value Drop Alerts",
            function() return ns.db.dropAlertEnabled == true end,
            function(v) ns.db.dropAlertEnabled = v; Utils.NotifySettingsChanged() end)

        G:EditBox("Drop Alert Threshold",
            function() return Utils.FormatGoldInput(ns.db.dropAlertThreshold) end,
            function(txt)
                ns.db.dropAlertThreshold = Utils.ParseGoldInput(txt, ns.db.dropAlertThreshold)
                Utils.NotifySettingsChanged()
                return Utils.FormatGoldInput(ns.db.dropAlertThreshold)
            end, 96)

        G:Dropdown("Alert Sound",
            function() return Utils.GetLabelForKey(Utils.ALERT_SOUNDS, ns.db.dropAlertSound or "COIN", "Coins") end,
            function(btn)
                ShowDropdownMenu(btn, Utils.ALERT_SOUNDS, ns.db.dropAlertSound or "COIN", function(sel)
                    ns.db.dropAlertSound = sel.key
                    btn:SetDisplayText(sel.label)
                    Utils.NotifySettingsChanged()
                    if Utils.PlayDropAlertSound then Utils.PlayDropAlertSound() end
                end)
            end)

        G:ActionButton("Preview Drop Alert", "Test Alert", function()
            if ns.Tracker and ns.Tracker.TestDropAlert then
                ns.Tracker:TestDropAlert()
            end
        end)

        -- 6. AUTOMATION
        G:Section("AUTOMATION")
        G:Toggle(ns.L["Auto-Switch Dungeon Mode"],
            function() return ns.db.autoSwitchDungeonMode == true end,
            function(v) ns.db.autoSwitchDungeonMode = v; Utils.NotifySettingsChanged() end)
        G:Toggle("Auto-Start in Dungeon",
            function() return ns.db.timerAutoStart == true end,
            function(v) ns.db.timerAutoStart = v; Utils.NotifySettingsChanged() end)
        G:Toggle("Auto-Pause When AFK",
            function() return ns.db.autoPauseAFK == true end,
            function(v) ns.db.autoPauseAFK = v; Utils.NotifySettingsChanged() end)
        G:Toggle("Auto-Pause in Cities / Rested",
            function() return ns.db.autoPauseCity == true end,
            function(v) ns.db.autoPauseCity = v; Utils.NotifySettingsChanged() end)
        G:Toggle("Auto-Resume After Pause",
            function() return ns.db.autoResume == true end,
            function(v) ns.db.autoResume = v; Utils.NotifySettingsChanged() end)
        G:Toggle("Auto-Resume in Combat",
            function() return ns.db.autoResumeCombat == true end,
            function(v) ns.db.autoResumeCombat = v; Utils.NotifySettingsChanged() end)

        -- 7. GLOBAL BLOCKLIST
        local items = Utils.GetSortedBlacklistItems()
        G:Section(string.format("GLOBAL BLOCKLIST (%d ITEMS)", #items))
        G:ActionButton("Remove All Blocked Items", "|cffff6666Clear Blocklist|r", function()
            ns.db.globalBlacklist = {}
            if ns.Tracker and ns.Tracker.OnLootBlacklistChanged then
                ns.Tracker:OnLootBlacklistChanged()
            end
            Utils.NotifySettingsChanged()
            RefreshEUIPage(true)
        end)

        local rowH = 24
        local boxH = (#items > 0) and ((#items * rowH) + 8) or 34
        G:CustomFullRow(boxH, function(holder)
            local blkBox = CreateFrame("Frame", nil, holder, "BackdropTemplate")
            blkBox:SetAllPoints()
            blkBox:SetBackdrop({
                bgFile   = "Interface\\Buttons\\WHITE8x8",
                edgeFile = "Interface\\Buttons\\WHITE8x8",
                edgeSize = 1,
            })
            blkBox:SetBackdropColor(0.05, 0.05, 0.07, 0.9)
            blkBox:SetBackdropBorderColor(0.24, 0.24, 0.30, 1)

            if #items == 0 then
                local empty = blkBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                empty:SetPoint("CENTER", 0, 0)
                empty:SetText("|cff888888No globally blocked items.|r")
                return
            end

            for i, info in ipairs(items) do
                local row = CreateFrame("Frame", nil, blkBox)
                row:SetHeight(rowH)
                row:SetPoint("TOPLEFT", 4, -4 - ((i - 1) * rowH))
                row:SetPoint("TOPRIGHT", -4, -4 - ((i - 1) * rowH))

                local icon = row:CreateTexture(nil, "ARTWORK")
                icon:SetSize(16, 16)
                icon:SetPoint("LEFT", 6, 0)
                icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                icon:SetTexture(info.icon or 134400)

                local txt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                txt:SetPoint("LEFT", icon, "RIGHT", 6, 0)
                txt:SetPoint("RIGHT", -30, 0)
                txt:SetJustifyH("LEFT")
                txt:SetWordWrap(false)
                txt:SetText(info.link or info.name)

                local delBtn = CreateFrame("Button", nil, row)
                delBtn:SetSize(20, 20)
                delBtn:SetPoint("RIGHT", -4, 0)
                delBtn:SetNormalFontObject("GameFontNormal")
                delBtn:SetText("|cffff5555X|r")
                delBtn:SetScript("OnClick", function()
                    Utils.RemoveBlacklistItem(info.key, info.id)
                    if ns.Tracker and ns.Tracker.OnLootBlacklistChanged then
                        ns.Tracker:OnLootBlacklistChanged()
                    end
                    Utils.NotifySettingsChanged()
                    RefreshEUIPage(true)
                end)

                row:EnableMouse(true)
                row:SetScript("OnEnter", function(self)
                    Utils.SetItemTooltip(self, info.id, info.link)
                    GameTooltip:Show()
                end)
                row:SetScript("OnLeave", function() GameTooltip:Hide() end)
            end
        end)

    -- =========================================================================
    -- PAGE 2: PROFILES
    -- =========================================================================
    elseif pageName == "Profiles" then
        local charKey    = Utils.GetCharacterKey()
        local activeName = (ns.Profiles and ns.Profiles.GetActiveProfileName()) or "Default"

        G:Section("MANAGE PROFILES (ACTIVE: " .. activeName .. ")")
        G:CustomFullRow(40, function(holder)
            local bg = holder:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            bg:SetColorTexture(1, 1, 1, 0.03)

            local newBox = CreateFrame("EditBox", nil, holder, "BackdropTemplate")
            newBox:SetSize(220, 24)
            newBox:SetPoint("LEFT", 12, 0)
            newBox:SetAutoFocus(false)
            newBox:SetFont(GetEUIFont(), 11, "")
            newBox:SetTextColor(0.95, 0.95, 0.95)
            newBox:SetBackdrop({
                bgFile   = "Interface\\Buttons\\WHITE8x8",
                edgeFile = "Interface\\Buttons\\WHITE8x8",
                edgeSize = 1,
            })
            newBox:SetBackdropColor(0.05, 0.05, 0.07, 0.95)
            newBox:SetBackdropBorderColor(0.28, 0.28, 0.34, 1)
            newBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

            local createBtn = CreateFrame("Button", nil, holder, "UIPanelButtonTemplate")
            createBtn:SetSize(116, 24)
            createBtn:SetPoint("LEFT", newBox, "RIGHT", 10, 0)
            createBtn:SetNormalFontObject("GameFontHighlightSmall")
            createBtn:SetText("|cff00ff00New Profile|r")
            createBtn:SetScript("OnClick", function()
                local created, err = ns.Profiles.CreateProfile(newBox:GetText(), true)
                if not created then
                    ns:Print(ns.Colors.red .. tostring(err) .. ns.Colors.reset)
                    return
                end
                newBox:SetText("")
                newBox:ClearFocus()
                ns:Print("Created & applied profile: |cff00ccff" .. created .. "|r.")
                Utils.NotifySettingsChanged(true)
                RefreshEUIPage(true)
            end)
            Utils.SkinButton(createBtn)

            local delBtn = CreateFrame("Button", nil, holder, "UIPanelButtonTemplate")
            delBtn:SetSize(116, 24)
            delBtn:SetPoint("RIGHT", -12, 0)
            delBtn:SetNormalFontObject("GameFontHighlightSmall")
            delBtn:SetText("|cffff6666Delete Active|r")
            if activeName == "Default" then delBtn:Disable() end
            delBtn:SetScript("OnClick", function()
                local cur = ns.Profiles and ns.Profiles.GetActiveProfileName()
                local ok, err = ns.Profiles.DeleteProfile(cur)
                if not ok then
                    ns:Print(ns.Colors.red .. tostring(err) .. ns.Colors.reset)
                    return
                end
                ns:Print("Deleted profile |cffffaa00" .. tostring(cur) .. "|r; reverted to Default.")
                Utils.NotifySettingsChanged(true)
                RefreshEUIPage(true)
            end)
            Utils.SkinButton(delBtn)
        end)

        G:Section("SELECT PROFILE FOR " .. charKey .. " (SESSIONS STAY PER-CHARACTER)")
        local names = (ns.Profiles and ns.Profiles.GetProfileNames()) or { "Default" }
        for _, profName in ipairs(names) do
            G:Toggle("Profile: " .. profName,
                function() return (ns.Profiles and ns.Profiles.GetActiveProfileName()) == profName end,
                function()
                    if ns.Profiles and ns.Profiles.ApplyProfile then
                        ns.Profiles.ApplyProfile(profName)
                        Utils.NotifySettingsChanged(true)
                        RefreshEUIPage(true)
                    end
                end)
        end
    end

    return G:GetHeight()
end

function mod:InvalidateConfigCache()
    local eui = _G.EllesmereUI
    if not (eui and eui.GetPluginModuleKey) then return end
    local key = eui.GetPluginModuleKey(PLUGIN_ID, "Settings")
    if not key then return end

    if eui.InvalidateModulePageCache then
        eui:InvalidateModulePageCache(key)
    end
    if eui.GetActiveModule and eui:GetActiveModule() == key and eui.RefreshPage then
        eui:RefreshPage(true)
    end
end

function mod:OpenConfig()
    if _G.EllesmereUI and type(_G.EllesmereUI.OpenPlugin) == "function" then
        if _G.EllesmereUI.IsPluginRegistered and _G.EllesmereUI.IsPluginRegistered(PLUGIN_ID) then
            return _G.EllesmereUI.OpenPlugin(PLUGIN_ID)
        end
    end
    return false
end
-- #endregion | Functions

-- #region | Events
function mod:OnInit()
    local eui = _G.EllesmereUI
    if not eui then return end

    if type(eui.RegisterPlugin) == "function" then
        eui.RegisterPlugin(PLUGIN_ID, {
            label   = "Farm Tracker",
            modules = {
                {
                    key         = "Settings",
                    title       = "Farm Tracker",
                    description = "Gold-per-hour, loot, and dungeon run tracker settings.",
                    pages       = { "Settings", "Profiles" },
                    buildPage   = BuildPage,
                    onModuleLeave = function()
                        HideDropdowns()
                    end,
                    onReset = function()
                        for k, v in pairs(ns.Defaults) do
                            ns.db[k] = (type(v) == "table") and CopyTable(v) or v
                        end
                        Utils.NotifySettingsChanged(false, true)
                        RefreshEUIPage(true)
                        ns:Print("Farm Tracker settings reset to defaults.")
                    end,
                },
            },
        })
    end

    if type(eui.RegisterSkin) == "function" then
        eui.RegisterSkin(PLUGIN_ID, function(S)
            activeSkin = S
            SkinAllRegisteredTargets(S)
            if S.OnLooksChanged then
                S.OnLooksChanged(function()
                    Utils.NotifySettingsChanged()
                    mod:InvalidateConfigCache()
                end)
            end
        end)
    end
end
-- #endregion | Events
