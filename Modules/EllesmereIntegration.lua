local _, ns = ...

local mod = ns:RegisterModule("EllesmereIntegration", {})
ns.EllesmereIntegration = mod

local PLUGIN_ID    = "FarmTracker"
local activeSkin   = nil
local skinTargets  = {} -- [frame] = { kind = "...", arg = ... }
local dropdownMenu = nil

local AH_SOURCES = {
    { key = "AUTO",        label = "Auto (TSM / Auc)" },
    { key = "TSM_MIN",     label = "TSM: Min Buyout" },
    { key = "TSM_MARKET",  label = "TSM: Market" },
    { key = "TSM_HIST",    label = "TSM: Historical" },
    { key = "AUCTIONATOR", label = "Auctionator" },
    { key = "VENDOR",      label = "Vendor Only" },
}

local ALERT_SOUNDS = {
    { key = "COIN",      label = "Loot Coins" },
    { key = "PING",      label = "Map Ping" },
    { key = "WHISPER",   label = "Whisper Chime" },
    { key = "READY",     label = "Ready Check" },
    { key = "RAID_WARNING", label = "Raid Warning" },
    { key = "LEVEL_UP",     label = "Level Up" },
    { key = "QUEST_DONE",   label = "Quest Complete" },
    { key = "BELL",         label = "Auction Bell" },
    { key = "NONE",         label = "Silent (Flash Only)" },
}

-- =============================================================================
-- Gold & Label Helpers
-- =============================================================================
local function FormatGoldInput(copper)
    copper = math.floor(copper or 0)
    if copper <= 0 then return "0g" end
    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = copper % 100
    local parts = {}
    if g > 0 then table.insert(parts, g .. "g") end
    if s > 0 then table.insert(parts, s .. "s") end
    if c > 0 then table.insert(parts, c .. "c") end
    return table.concat(parts, " ")
end

local function ParseGoldInput(text, fallback)
    if not text then return fallback or 0 end
    local clean = string.lower(strtrim(text))
    if clean == "" or clean == "0" or clean == "0c" or clean == "0g" then return 0 end

    local g = tonumber(string.match(clean, "(%d+%.?%d*)%s*g")) or 0
    local s = tonumber(string.match(clean, "(%d+)%s*s")) or 0
    local c = tonumber(string.match(clean, "(%d+)%s*c")) or 0

    if g > 0 or s > 0 or c > 0 then
        return math.floor((g * 10000) + (s * 100) + c + 0.5)
    end

    local plain = tonumber(clean)
    if plain and plain >= 0 then
        return math.floor((plain * 10000) + 0.5)
    end
    return fallback or 0
end

local function GetLabelForKey(list, key, fallback)
    for _, item in ipairs(list) do
        if item.key == key then return item.label end
    end
    return fallback or tostring(key)
end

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
local function RefreshAddon()
    if _G.EllesmereUI and _G.EllesmereUI.IsSearchPrebuild and _G.EllesmereUI.IsSearchPrebuild() then
        return
    end
    if ns.Profiles and ns.Profiles.SyncCurrentProfileFromDB then
        ns.Profiles.SyncCurrentProfileFromDB()
    end
    if ns.Tracker and ns.Tracker.RefreshSettings then
        ns.Tracker:RefreshSettings()
    end
    if ns.MinimapButton and ns.MinimapButton.Refresh then
        ns.MinimapButton:Refresh()
    end
    local histMod = ns.Modules["History"]
    if histMod and histMod.RefreshTheme then
        histMod:RefreshTheme()
    end
    local ffMod = ns.Modules["FarmFinder"]
    if ffMod then
        if ffMod.RefreshTheme then ffMod:RefreshTheme() end
        if ffMod.RefreshList then ffMod:RefreshList() end
    end
end

local function RefreshEUIPage(forceRebuild)
    if _G.EllesmereUI and _G.EllesmereUI.RefreshPage then
        _G.EllesmereUI:RefreshPage(forceRebuild and true or false)
    end
end

local function OpenGoalColorPicker(swatchTex)
    local c = ns.db.goalBarColor or { r = 0.0, g = 0.72, b = 0.95 }
    local prevR, prevG, prevB = c.r or 0.0, c.g or 0.72, c.b or 0.95

    local function ApplyColor(r, g, b)
        ns.db.goalBarColor = { r = r, g = g, b = b }
        if swatchTex then swatchTex:SetColorTexture(r, g, b, 1) end
        RefreshAddon()
    end

    if ColorPickerFrame and ColorPickerFrame.SetupColorPickerAndShow then
        ColorPickerFrame:SetupColorPickerAndShow({
            r = prevR,
            g = prevG,
            b = prevB,
            hasOpacity = false,
            swatchFunc = function()
                local r, g, b = ColorPickerFrame:GetColorRGB()
                ApplyColor(r, g, b)
            end,
            cancelFunc = function()
                ApplyColor(prevR, prevG, prevB)
            end,
        })
    elseif ColorPickerFrame then
        ColorPickerFrame.hasOpacity = false
        ColorPickerFrame.previousValues = { prevR, prevG, prevB }
        ColorPickerFrame.func = function()
            local r, g, b = ColorPickerFrame:GetColorRGB()
            ApplyColor(r, g, b)
        end
        ColorPickerFrame.cancelFunc = function(prev)
            if prev then ApplyColor(prev[1], prev[2], prev[3]) end
        end
        ColorPickerFrame:SetColorRGB(prevR, prevG, prevB)
        ColorPickerFrame:Hide()
        ColorPickerFrame:Show()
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

    local width = math.max(170, math.floor((anchorBtn:GetWidth() or 170) + 0.5))
    local rowH  = opts.isTexture and 24 or 22
    local visH  = math.min(210, (#items * rowH) + 8)
    local ar, ag, ab = GetAccentRGB()
    local euiFont = GetEUIFont()

    dropdownMenu.ownerBtn = anchorBtn
    dropdownMenu:SetSize(width, visH)
    dropdownMenu.scrollChild:SetWidth(width - 28)

    for i, item in ipairs(items) do
        local rb = dropdownMenu.rows[i]
        if not rb then
            rb = CreateFrame("Button", nil, dropdownMenu.scrollChild)
            local bg = rb:CreateTexture(nil, "BACKGROUND")
            bg:SetPoint("TOPLEFT", 2, -2)
            bg:SetPoint("BOTTOMRIGHT", -2, 2)
            rb.bg = bg

            local hl = rb:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 1, 1, 0.12)

            local txt = rb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            txt:SetPoint("LEFT", 6, 0)
            txt:SetPoint("RIGHT", -6, 0)
            txt:SetJustifyH("LEFT")
            txt:SetWordWrap(false)
            rb.txt = txt

            dropdownMenu.rows[i] = rb
        end

        rb:SetHeight(rowH)
        rb:ClearAllPoints()
        rb:SetPoint("TOPLEFT", 0, -((i - 1) * rowH))
        rb:SetPoint("TOPRIGHT", 0, -((i - 1) * rowH))

        local isSelected = (item.key == selectedKey)
        if opts.isTexture and item.path then
            rb.bg:SetTexture(item.path)
            rb.bg:SetVertexColor(ar, ag, ab, isSelected and 0.65 or 0.35)
            rb.bg:Show()
        elseif isSelected then
            rb.bg:SetColorTexture(ar, ag, ab, 0.22)
            rb.bg:Show()
        else
            rb.bg:Hide()
        end

        if opts.isFont and item.path then
            local ok = rb.txt:SetFont(item.path, 11, "")
            rb.txt:SetText(item.label)
            if not ok or (rb.txt:GetStringWidth() or 0) == 0 then
                rb.txt:SetFont(euiFont, 11, "")
                rb.txt:SetText(item.label)
            end
        else
            rb.txt:SetFont(euiFont, 11, "")
            rb.txt:SetText(item.label)
        end

        if isSelected then
            rb.txt:SetTextColor(ar, ag, ab)
        else
            rb.txt:SetTextColor(0.92, 0.92, 0.92)
        end

        rb:SetScript("OnClick", function()
            dropdownMenu:Hide()
            if onSelect then onSelect(item) end
        end)
        rb:Show()
    end

    for i = #items + 1, #dropdownMenu.rows do
        dropdownMenu.rows[i]:Hide()
    end

    dropdownMenu.scrollChild:SetHeight(math.max(#items * rowH, 1))
    dropdownMenu:ClearAllPoints()
    dropdownMenu:SetPoint("TOPLEFT", anchorBtn, "BOTTOMLEFT", 0, -2)
    dropdownMenu:Show()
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
    local Utils = ns.Utils
    local G = CreateGridBuilder(parent, yOffset, isPrebuild)

    -- =========================================================================
    -- PAGE 1: SETTINGS (All Categories Combined in 2-Column EUI Grid)
    -- =========================================================================
    if pageName == "Settings" then

        G:Toggle("Enable Farm Tracker (requires /reload)",
            function() return ns.db.farmTimer == true end,
            function(v)
                ns.db.farmTimer = v
                RefreshAddon()
                Utils.ShowReloadPopup("Enabling or disabling Farm Tracker requires a UI reload to apply.")
            end)

        -- 1. APPEARANCE & FONT
        G:Section("APPEARANCE & FONT")

        G:Toggle("Use EllesmereUI Global Font",
            function() return ns.db.useEUIGlobalFont ~= false end,
            function(v)
                ns.db.useEUIGlobalFont = v
                RefreshAddon()
                RefreshEUIPage(true)
            end)

        local useGlobalFont = (ns.db.useEUIGlobalFont ~= false)
        G:Dropdown("Individual Font Family",
            function() return useGlobalFont and "EUI Global Font" or (ns.db.timerFont or "Friz Quadrata TT") end,
            function(btn)
                local items = {}
                for _, fInfo in ipairs(Utils.GetAvailableFonts()) do
                    table.insert(items, { key = fInfo.name, label = fInfo.name, path = fInfo.path })
                end
                ShowDropdownMenu(btn, items, ns.db.timerFont, function(sel)
                    ns.db.timerFont = sel.key
                    btn:SetDisplayText(sel.label)
                    RefreshAddon()
                end, { isFont = true })
            end,
            useGlobalFont)

        G:EditBox("Font Size (px)",
            function() return tonumber(ns.db.timerFontSize) or 11 end,
            function(txt)
                local val = tonumber(strtrim(txt or ""))
                if not val then return ns.db.timerFontSize or 11 end
                val = math.floor(val + 0.5)
                if val < 6 then val = 6 elseif val > 72 then val = 72 end
                ns.db.timerFontSize = val
                RefreshAddon()
                return val
            end, 68)

        G:EditBox("Window Scale (%)",
            function() return tonumber(ns.db.timerWindowScale) or 100 end,
            function(txt)
                local val = tonumber(string.gsub(strtrim(txt or ""), "%%", ""))
                if not val then return ns.db.timerWindowScale or 100 end
                val = math.floor(val + 0.5)
                if val < 30 then val = 30 elseif val > 300 then val = 300 end
                ns.db.timerWindowScale = val
                RefreshAddon()
                return val
            end, 68)

        -- Only show fallback theme & opacity when EUI third-party skinning is turned off
        if not mod:IsSkinActive() then
            G:Slider("Background Opacity", 0.10, 1.00, 0.05,
                function() return tonumber(ns.db.timerBgAlpha) or 0.92 end,
                function(val)
                    val = math.floor((val * 20) + 0.5) / 20
                    ns.db.timerBgAlpha = val
                    RefreshAddon()
                end,
                function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end)

            G:Toggle("Use Blizzard Classic Frame Style",
                function() return ns.db.timerTheme == "classic" end,
                function(v)
                    ns.db.timerTheme = v and "classic" or "dark"
                    RefreshAddon()
                end)
        end

        -- 2. WINDOW & GENERAL
        G:Section("WINDOW & GENERAL")
        G:Toggle("Show Minimap Button (requires /reload)",
            function() return ns.db.timerMinimap == true end,
            function(v)
                ns.db.timerMinimap = v
                RefreshAddon()
                Utils.ShowReloadPopup("Toggling the Minimap Button requires a UI reload to apply.")
            end)
        G:Toggle("Lock Window Position & Size",
            function() return ns.db.timerLocked == true end,
            function(v) ns.db.timerLocked = v; RefreshAddon() end)
        G:Toggle("Compact Mode",
            function() return ns.db.compactMode == true end,
            function(v) ns.db.compactMode = v; RefreshAddon() end)
        G:Toggle("Click-Through When Compact",
            function() return ns.db.compactClickThru == true end,
            function(v) ns.db.compactClickThru = v; RefreshAddon() end)

        -- 3. TRACKER ROWS
        G:Section("TRACKER ROWS")
        G:Toggle("Net Session Profit",
            function() return ns.db.showTotalGold == true end,
            function(v) ns.db.showTotalGold = v; RefreshAddon() end)
        G:Toggle("Session XP / Hr",
            function() return ns.db.showXpPerHour == true end,
            function(v) ns.db.showXpPerHour = v; RefreshAddon() end)
        G:Toggle("Time to Level",
            function() return ns.db.showTimeToLevel == true end,
            function(v) ns.db.showTimeToLevel = v; RefreshAddon() end)
        G:Toggle("Show Free Bag Slots",
            function() return ns.db.showBagSpace == true end,
            function(v) ns.db.showBagSpace = v; RefreshAddon() end)

        -- Dungeon Rows
        G:Section("DUNGEON ROWS")
        G:Toggle("Total Runs",
            function() return ns.db.showTotalRuns == true end,
            function(v) ns.db.showTotalRuns = v; RefreshAddon() end)
        G:Toggle("Runs / Hour",
            function() return ns.db.showRunsPerHour == true end,
            function(v) ns.db.showRunsPerHour = v; RefreshAddon() end)
        G:Toggle("Fastest Run",
            function() return ns.db.showFastestRun == true end,
            function(v) ns.db.showFastestRun = v; RefreshAddon() end)
        G:Toggle("Hourly Lockout Warning",
            function() return ns.db.showLockoutWarning == true end,
            function(v) ns.db.showLockoutWarning = v; RefreshAddon() end)

        -- 4. SESSION GOLD GOAL BAR
        G:Section("SESSION GOLD GOAL BAR")
        G:Toggle("Show Session Gold Goal Bar",
            function() return ns.db.showGoalBar == true end,
            function(v) ns.db.showGoalBar = v; RefreshAddon() end)

        G:EditBox("Session Gold Goal (e.g. 100g)",
            function() return FormatGoldInput(ns.db.sessionGoalCopper) end,
            function(txt)
                ns.db.sessionGoalCopper = ParseGoldInput(txt, ns.db.sessionGoalCopper)
                RefreshAddon()
                return FormatGoldInput(ns.db.sessionGoalCopper)
            end, 96)

        local useEUIBar = (ns.db.useEUIGlobalBar ~= false) and mod:IsSkinActive()
        G:Toggle("Use EUI Global Bar Style",
            function() return ns.db.useEUIGlobalBar ~= false end,
            function(v)
                ns.db.useEUIGlobalBar = v
                RefreshAddon()
                RefreshEUIPage(true)
            end,
            not mod:IsSkinActive())

        G:Toggle("Color by Completion",
            function() return ns.db.goalBarColorMode == "completion" end,
            function(v)
                ns.db.goalBarColorMode = v and "completion" or "solid"
                RefreshAddon()
            end)

        G:ColorSwatch("Solid Bar Color",
            function() return ns.db.goalBarColor end,
            function(tex) OpenGoalColorPicker(tex) end,
            useEUIBar)

        G:Dropdown("Bar Texture",
            function() return useEUIBar and "EUI Global Bar" or (ns.db.goalBarTexture or "Blizzard") end,
            function(btn)
                local items = {}
                for _, tInfo in ipairs(Utils.GetAvailableBarTextures()) do
                    table.insert(items, { key = tInfo.name, label = tInfo.name, path = tInfo.path })
                end
                ShowDropdownMenu(btn, items, ns.db.goalBarTexture, function(sel)
                    ns.db.goalBarTexture = sel.key
                    btn:SetDisplayText(sel.label)
                    RefreshAddon()
                end, { isTexture = true })
            end,
            useEUIBar)

        -- 5. LOOT, AH & ALERTS
        G:Section("LOOT, AH & ALERTS")
        G:Dropdown("AH Price Source",
            function() return GetLabelForKey(AH_SOURCES, ns.db.ahPriceSource or "AUTO", "Auto (TSM / Auc)") end,
            function(btn)
                ShowDropdownMenu(btn, AH_SOURCES, ns.db.ahPriceSource or "AUTO", function(sel)
                    ns.db.ahPriceSource = sel.key
                    btn:SetDisplayText(sel.label)
                    RefreshAddon()
                end)
            end)

        G:Toggle("Enable High-Value Drop Alerts",
            function() return ns.db.dropAlertEnabled == true end,
            function(v) ns.db.dropAlertEnabled = v; RefreshAddon() end)

        G:EditBox("Drop Alert Threshold",
            function() return FormatGoldInput(ns.db.dropAlertThreshold) end,
            function(txt)
                ns.db.dropAlertThreshold = ParseGoldInput(txt, ns.db.dropAlertThreshold)
                RefreshAddon()
                return FormatGoldInput(ns.db.dropAlertThreshold)
            end, 96)

        G:Dropdown("Alert Sound",
            function() return GetLabelForKey(ALERT_SOUNDS, ns.db.dropAlertSound or "COIN", "Coins") end,
            function(btn)
                ShowDropdownMenu(btn, ALERT_SOUNDS, ns.db.dropAlertSound or "COIN", function(sel)
                    ns.db.dropAlertSound = sel.key
                    btn:SetDisplayText(sel.label)
                    RefreshAddon()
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
        G:Toggle("Auto-Start in Dungeon",
            function() return ns.db.timerAutoStart == true end,
            function(v) ns.db.timerAutoStart = v; RefreshAddon() end)
        G:Toggle("Auto-Pause When AFK",
            function() return ns.db.autoPauseAFK == true end,
            function(v) ns.db.autoPauseAFK = v; RefreshAddon() end)
        G:Toggle("Auto-Pause in Cities / Rested",
            function() return ns.db.autoPauseCity == true end,
            function(v) ns.db.autoPauseCity = v; RefreshAddon() end)
        G:Toggle("Auto-Resume After Pause",
            function() return ns.db.autoResume == true end,
            function(v) ns.db.autoResume = v; RefreshAddon() end)
        G:Toggle("Auto-Resume in Combat",
            function() return ns.db.autoResumeCombat == true end,
            function(v) ns.db.autoResumeCombat = v; RefreshAddon() end)

        -- 7. GLOBAL BLOCKLIST
        local bl = ns.db.globalBlacklist or {}
        local items = {}
        for k, v in pairs(bl) do
            if v then
                local id = tonumber(k)
                if id then
                    local name, link, _, _, _, _, _, _, _, icon = Utils.SafeGetItemInfo(id)
                    table.insert(items, {
                        key  = k,
                        id   = id,
                        name = name or ("Item #" .. id),
                        link = link,
                        icon = icon,
                    })
                end
            end
        end
        table.sort(items, function(a, b) return string.lower(a.name) < string.lower(b.name) end)

        G:Section(string.format("GLOBAL BLOCKLIST (%d ITEMS)", #items))
        G:ActionButton("Remove All Blocked Items", "|cffff6666Clear Blocklist|r", function()
            ns.db.globalBlacklist = {}
            if ns.Tracker and ns.Tracker.OnLootBlacklistChanged then
                ns.Tracker:OnLootBlacklistChanged()
            end
            RefreshAddon()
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
                    if ns.db.globalBlacklist then
                        ns.db.globalBlacklist[info.key] = nil
                        ns.db.globalBlacklist[info.id] = nil
                        ns.db.globalBlacklist[tostring(info.id)] = nil
                    end
                    if ns.Tracker and ns.Tracker.OnLootBlacklistChanged then
                        ns.Tracker:OnLootBlacklistChanged()
                    end
                    RefreshAddon()
                    RefreshEUIPage(true)
                end)

                row:EnableMouse(true)
                row:SetScript("OnEnter", function(self)
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    if info.link then GameTooltip:SetHyperlink(info.link) else GameTooltip:SetItemByID(info.id) end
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
                ns.Profiles.NotifyAllUI()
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
                ns.Profiles.NotifyAllUI()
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
                        ns.Profiles.NotifyAllUI()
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
                        RefreshAddon()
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
                    RefreshAddon()
                    mod:InvalidateConfigCache()
                end)
            end
        end)
    end
end