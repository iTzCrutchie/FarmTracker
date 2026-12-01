local _, ns = ...

local mod = ns:RegisterModule("Options", {})

local optFrame     = nil
local scrollChild  = nil
local controls     = {}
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

local function NotifyRefresh()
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

local function ShowDropdown(anchorBtn, items, selectedKey, onSelect, opts)
    opts = opts or {}
    if dropdownMenu and dropdownMenu:IsShown() and dropdownMenu.ownerBtn == anchorBtn then
        dropdownMenu:Hide()
        return
    end

    if not dropdownMenu then
        local m = CreateFrame("Frame", "FarmTrackerStandaloneDropdown", UIParent, "BackdropTemplate")
        m:SetFrameStrata("FULLSCREEN_DIALOG")
        m:SetClampedToScreen(true)
        ns.Utils.ApplyBackdropTheme(m, true, false)

        local sf = CreateFrame("ScrollFrame", "FarmTrackerStandaloneDropdownScroll", m, "UIPanelScrollFrameTemplate")
        sf:SetPoint("TOPLEFT", 5, -5)
        sf:SetPoint("BOTTOMRIGHT", -22, 5)

        local sc = CreateFrame("Frame", nil, sf)
        sc:SetHeight(1)
        sf:SetScrollChild(sc)
        m.scrollChild = sc
        m.rows = {}
        m:Hide()
        dropdownMenu = m
    end

    ns.Utils.ApplyBackdropTheme(dropdownMenu, true, false)
    local width = math.max(170, math.floor((anchorBtn:GetWidth() or 170) + 0.5))
    local rowH  = opts.isTexture and 22 or 20
    local visH  = math.min(190, (#items * rowH) + 10)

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
            hl:SetColorTexture(0.2, 0.5, 0.8, 0.25)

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
            rb.bg:SetVertexColor(0.25, 0.55, 0.85, isSelected and 0.65 or 0.35)
            rb.bg:Show()
        elseif isSelected then
            rb.bg:SetColorTexture(0.0, 0.55, 0.85, 0.25)
            rb.bg:Show()
        else
            rb.bg:Hide()
        end

        if opts.isFont and item.path then
            local ok = rb.txt:SetFont(item.path, 11, "")
            rb.txt:SetText(item.label)
            if not ok or (rb.txt:GetStringWidth() or 0) == 0 then
                rb.txt:SetFont("Fonts\\FRIZQT__.TTF", 11, "")
                rb.txt:SetText(item.label)
            end
        else
            rb.txt:SetFont("Fonts\\FRIZQT__.TTF", 11, "")
            rb.txt:SetText(isSelected and ("|cff00ccff" .. item.label .. "|r") or item.label)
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

local function OpenGoalColorPicker()
    local c = ns.db.goalBarColor or { r = 0.0, g = 0.72, b = 0.95 }
    local prevR, prevG, prevB = c.r or 0.0, c.g or 0.72, c.b or 0.95

    local function ApplyColor(r, g, b)
        ns.db.goalBarColor = { r = r, g = g, b = b }
        if controls.goalColorSwatch then
            controls.goalColorSwatch.tex:SetColorTexture(r, g, b, 1)
        end
        NotifyRefresh()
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

local function RefreshProfileBar()
    if not optFrame or not optFrame.profileBar then return end
    local bar = optFrame.profileBar
    local activeName = (ns.Profiles and ns.Profiles.GetActiveProfileName()) or "Default"
    local charKey = ns.Utils.GetCharacterKey()

    bar.charTxt:SetText("|cffaaaaaaCharacter:|r |cffffffff" .. charKey .. "|r")
    bar.selectBtn:SetText("|cff00ccff" .. activeName .. "|r")

    if bar.delBtn then
        if activeName == "Default" then bar.delBtn:Disable() else bar.delBtn:Enable() end
    end
end

local function RefreshBlocklistUI()
    local container = controls.blkContainer
    if not container then return end

    local bl = ns.db.globalBlacklist or {}
    local items = {}

    for k, v in pairs(bl) do
        if v then
            local id = tonumber(k)
            if id then
                local name, link, _, _, _, _, _, _, _, icon = ns.Utils.SafeGetItemInfo(id)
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

    if controls.blkHeader then
        controls.blkHeader:SetText(string.format("|cff00ccffGlobal Blocklist|r |cffaaaaaa(%d items)|r", #items))
    end

    container.rows = container.rows or {}
    local rowH = 22

    if #items == 0 then
        for _, r in ipairs(container.rows) do r:Hide() end
        container.emptyTxt:Show()
        container:SetHeight(28)
        if scrollChild and controls.blkBaseY then
            scrollChild:SetHeight(math.abs(controls.blkBaseY) + 46)
        end
        return
    end

    container.emptyTxt:Hide()

    for i, info in ipairs(items) do
        local row = container.rows[i]
        if not row then
            row = CreateFrame("Frame", nil, container)
            row:SetHeight(rowH)

            local bg = row:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.04 or 0.0)

            local icon = row:CreateTexture(nil, "ARTWORK")
            icon:SetSize(16, 16)
            icon:SetPoint("LEFT", 6, 0)
            icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            row.icon = icon

            local txt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            txt:SetPoint("LEFT", icon, "RIGHT", 6, 0)
            txt:SetPoint("RIGHT", -28, 0)
            txt:SetJustifyH("LEFT")
            txt:SetWordWrap(false)
            row.txt = txt

            local delBtn = CreateFrame("Button", nil, row)
            delBtn:SetSize(18, 18)
            delBtn:SetPoint("RIGHT", -4, 0)
            delBtn:SetNormalFontObject("GameFontNormal")
            delBtn:SetText("|cffff5555X|r")
            row.delBtn = delBtn

            row:EnableMouse(true)
            row:SetScript("OnEnter", function(self)
                if not self.itemID then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                if self.itemLink then GameTooltip:SetHyperlink(self.itemLink) else GameTooltip:SetItemByID(self.itemID) end
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function() GameTooltip:Hide() end)

            container.rows[i] = row
        end

        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 2, -4 - ((i - 1) * rowH))
        row:SetPoint("TOPRIGHT", -2, -4 - ((i - 1) * rowH))
        row.itemID   = info.id
        row.itemLink = info.link
        row.icon:SetTexture(info.icon or 134400)
        row.txt:SetText(info.link or info.name)

        row.delBtn:SetScript("OnClick", function()
            if ns.db.globalBlacklist then
                ns.db.globalBlacklist[info.key] = nil
                ns.db.globalBlacklist[info.id] = nil
                ns.db.globalBlacklist[tostring(info.id)] = nil
            end
            if ns.Tracker and ns.Tracker.OnLootBlacklistChanged then
                ns.Tracker:OnLootBlacklistChanged()
            end
            NotifyRefresh()
            RefreshBlocklistUI()
        end)
        row:Show()
    end

    for i = #items + 1, #container.rows do
        container.rows[i]:Hide()
    end

    local boxH = (#items * rowH) + 8
    container:SetHeight(boxH)
    if scrollChild and controls.blkBaseY then
        scrollChild:SetHeight(math.abs(controls.blkBaseY) + boxH + 20)
    end
end

local function CreateOptionsUI()
    if optFrame then return optFrame end

    local f = CreateFrame("Frame", "FarmTrackerOptionsFrame", UIParent, "BackdropTemplate")
    tinsert(UISpecialFrames, "FarmTrackerOptionsFrame")
    f:SetSize(520, 520)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true)
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetScript("OnHide", HideDropdowns)

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 14, -12)
    title:SetText("|cff00ccffFarm Tracker|r Settings")

    local closeBtn = CreateFrame("Button", nil, f)
    closeBtn:SetSize(20, 20)
    closeBtn:SetPoint("TOPRIGHT", -8, -8)
    closeBtn:SetNormalFontObject("GameFontNormal")
    closeBtn:SetText("|cffff5555X|r")
    closeBtn:SetScript("OnClick", function()
        HideDropdowns()
        f:Hide()
    end)

    -- Profile Bar
    local pBar = CreateFrame("Frame", nil, f, "BackdropTemplate")
    pBar:SetPoint("TOPLEFT", 12, -34)
    pBar:SetPoint("TOPRIGHT", -12, -34)
    pBar:SetHeight(64)
    pBar:SetBackdrop({
        bgFile   = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    pBar:SetBackdropColor(0.08, 0.08, 0.11, 0.85)
    pBar:SetBackdropBorderColor(0.25, 0.25, 0.32, 1)
    f.profileBar = pBar

    local charTxt = pBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    charTxt:SetPoint("TOPLEFT", 8, -7)
    pBar.charTxt = charTxt

    local profLbl = pBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    profLbl:SetPoint("TOPLEFT", 8, -24)
    profLbl:SetText("Profile:")

    local selectBtn = CreateFrame("Button", nil, pBar, "UIPanelButtonTemplate")
    selectBtn:SetSize(180, 20)
    selectBtn:SetPoint("LEFT", profLbl, "RIGHT", 6, 0)
    selectBtn:SetNormalFontObject("GameFontHighlightSmall")
    selectBtn:SetScript("OnClick", function(self)
        local names = (ns.Profiles and ns.Profiles.GetProfileNames()) or { "Default" }
        local items = {}
        for _, n in ipairs(names) do table.insert(items, { key = n, label = n }) end
        ShowDropdown(self, items, ns.Profiles.GetActiveProfileName(), function(sel)
            ns.Profiles.ApplyProfile(sel.key)
            ns.Profiles.NotifyAllUI()
        end)
    end)
    pBar.selectBtn = selectBtn

    local delBtn = CreateFrame("Button", nil, pBar, "UIPanelButtonTemplate")
    delBtn:SetSize(84, 20)
    delBtn:SetPoint("TOPRIGHT", -8, -22)
    delBtn:SetNormalFontObject("GameFontHighlightSmall")
    delBtn:SetText("|cffff6666Delete|r")
    delBtn:SetScript("OnClick", function()
        local cur = ns.Profiles and ns.Profiles.GetActiveProfileName()
        local ok, err = ns.Profiles.DeleteProfile(cur)
        if not ok then
            ns:Print(ns.Colors.red .. tostring(err) .. ns.Colors.reset)
            return
        end
        ns:Print("Deleted profile |cffffaa00" .. tostring(cur) .. "|r; reverted to Default.")
        ns.Profiles.NotifyAllUI()
    end)
    pBar.delBtn = delBtn

    local newBox = CreateFrame("EditBox", "FarmTrackerNewProfileBox", pBar, "InputBoxTemplate")
    newBox:SetSize(240, 18)
    newBox:SetPoint("TOPLEFT", 12, -44)
    newBox:SetAutoFocus(false)
    newBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    pBar.newBox = newBox

    local createBtn = CreateFrame("Button", nil, pBar, "UIPanelButtonTemplate")
    createBtn:SetSize(116, 20)
    createBtn:SetPoint("LEFT", newBox, "RIGHT", 8, 0)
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
    end)
    pBar.createBtn = createBtn

    -- Single Scrollable 2-Column Content Frame
    local sf = CreateFrame("ScrollFrame", "FarmTrackerOptMainScroll", f, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", 12, -104)
    sf:SetPoint("BOTTOMRIGHT", -32, 42)

    local sc = CreateFrame("Frame", nil, sf)
    sc:SetWidth(468)
    sc:SetHeight(760)
    sf:SetScrollChild(sc)
    scrollChild = sc

    local col1X = 4
    local col2X = 238
    local y = -6

    local function AddHeader(text)
        local h = sc:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        h:SetPoint("TOPLEFT", col1X, y)
        h:SetText("|cff00ccff" .. text .. "|r")
        local div = sc:CreateTexture(nil, "ARTWORK")
        div:SetColorTexture(0.25, 0.25, 0.32, 0.8)
        div:SetSize(458, 1)
        div:SetPoint("TOPLEFT", col1X, y - 14)
        y = y - 22
    end

    controls.checks = {}
    local function AddCheckbox(key, label, x, rowY, onToggle)
        local cb = CreateFrame("CheckButton", nil, sc, "UICheckButtonTemplate")
        cb:SetSize(22, 22)
        cb:SetPoint("TOPLEFT", x, rowY)
        local txt = sc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        txt:SetPoint("LEFT", cb, "RIGHT", 4, 0)
        txt:SetText(label)
        cb:SetScript("OnClick", function(self)
            ns.db[key] = self:GetChecked() and true or false
            NotifyRefresh()
            if onToggle then onToggle(ns.db[key]) end
        end)
        controls.checks[key] = cb
        return cb
    end

    -- 1. APPEARANCE & FONT
    AddHeader("Appearance & Font")

    local darkBtn = CreateFrame("Button", nil, sc, "UIPanelButtonTemplate")
    darkBtn:SetSize(110, 20)
    darkBtn:SetPoint("TOPLEFT", col1X, y)
    darkBtn:SetNormalFontObject("GameFontHighlightSmall")
    darkBtn:SetScript("OnClick", function() ns.db.timerTheme = "dark"; NotifyRefresh(); mod:RefreshUI() end)
    controls.darkBtn = darkBtn

    local classicBtn = CreateFrame("Button", nil, sc, "UIPanelButtonTemplate")
    classicBtn:SetSize(110, 20)
    classicBtn:SetPoint("LEFT", darkBtn, "RIGHT", 6, 0)
    classicBtn:SetNormalFontObject("GameFontHighlightSmall")
    classicBtn:SetScript("OnClick", function() ns.db.timerTheme = "classic"; NotifyRefresh(); mod:RefreshUI() end)
    controls.classicBtn = classicBtn

    local fontBtn = CreateFrame("Button", nil, sc, "UIPanelButtonTemplate")
    fontBtn:SetSize(220, 20)
    fontBtn:SetPoint("TOPLEFT", col2X, y)
    fontBtn:SetNormalFontObject("GameFontHighlightSmall")
    fontBtn:SetScript("OnClick", function(self)
        local items = {}
        for _, fInfo in ipairs(ns.Utils.GetAvailableFonts()) do
            table.insert(items, { key = fInfo.name, label = fInfo.name, path = fInfo.path })
        end
        ShowDropdown(self, items, ns.db.timerFont, function(sel)
            ns.db.timerFont = sel.key
            self:SetText(sel.label)
            NotifyRefresh()
        end, { isFont = true })
    end)
    controls.fontBtn = fontBtn
    y = y - 34

    local alphaSlider = CreateFrame("Slider", "FarmTrackerBgAlphaSlider", sc, "OptionsSliderTemplate")
    alphaSlider:SetSize(218, 16)
    alphaSlider:SetPoint("TOPLEFT", col1X + 4, y - 4)
    alphaSlider:SetMinMaxValues(0.10, 1.00)
    alphaSlider:SetValueStep(0.05)
    alphaSlider:SetObeyStepOnDrag(true)
    alphaSlider:SetScript("OnValueChanged", function(self, val)
        val = math.floor((val * 20) + 0.5) / 20
        ns.db.timerBgAlpha = val
        if _G[self:GetName() .. "Text"] then
            _G[self:GetName() .. "Text"]:SetText(string.format("Opacity: %d%%", math.floor(val * 100 + 0.5)))
        end
        NotifyRefresh()
    end)
    if _G[alphaSlider:GetName() .. "Low"] then _G[alphaSlider:GetName() .. "Low"]:SetText("10%") end
    if _G[alphaSlider:GetName() .. "High"] then _G[alphaSlider:GetName() .. "High"]:SetText("100%") end
    controls.alphaSlider = alphaSlider

    local fsLbl = sc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fsLbl:SetPoint("TOPLEFT", col2X, y - 4)
    fsLbl:SetText("Font px:")

    local fSizeBox = CreateFrame("EditBox", "FarmTrackerFontSizeBox", sc, "InputBoxTemplate")
    fSizeBox:SetSize(46, 20)
    fSizeBox:SetPoint("LEFT", fsLbl, "RIGHT", 6, 0)
    fSizeBox:SetAutoFocus(false)
    fSizeBox:SetJustifyH("CENTER")
    local function CommitFS(self)
        local val = tonumber(strtrim(self:GetText() or ""))
        if not val then self:SetText(tostring(ns.db.timerFontSize or 11)); return end
        val = math.floor(val + 0.5)
        if val < 6 then val = 6 elseif val > 72 then val = 72 end
        ns.db.timerFontSize = val
        self:SetText(tostring(val))
        NotifyRefresh()
    end
    fSizeBox:SetScript("OnEnterPressed", function(self) CommitFS(self); self:ClearFocus() end)
    fSizeBox:SetScript("OnEscapePressed", function(self) self:SetText(tostring(ns.db.timerFontSize or 11)); self:ClearFocus() end)
    fSizeBox:SetScript("OnEditFocusLost", CommitFS)
    controls.fSizeBox = fSizeBox

    local wsLbl = sc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    wsLbl:SetPoint("LEFT", fSizeBox, "RIGHT", 10, 0)
    wsLbl:SetText("Scale %:")

    local wScaleBox = CreateFrame("EditBox", "FarmTrackerWindowScaleBox", sc, "InputBoxTemplate")
    wScaleBox:SetSize(48, 20)
    wScaleBox:SetPoint("LEFT", wsLbl, "RIGHT", 6, 0)
    wScaleBox:SetAutoFocus(false)
    wScaleBox:SetJustifyH("CENTER")
    local function CommitWS(self)
        local val = tonumber(string.gsub(strtrim(self:GetText() or ""), "%%", ""))
        if not val then self:SetText(tostring(ns.db.timerWindowScale or 100)); return end
        val = math.floor(val + 0.5)
        if val < 30 then val = 30 elseif val > 300 then val = 300 end
        ns.db.timerWindowScale = val
        self:SetText(tostring(val))
        NotifyRefresh()
    end
    wScaleBox:SetScript("OnEnterPressed", function(self) CommitWS(self); self:ClearFocus() end)
    wScaleBox:SetScript("OnEscapePressed", function(self) self:SetText(tostring(ns.db.timerWindowScale or 100)); self:ClearFocus() end)
    wScaleBox:SetScript("OnEditFocusLost", CommitWS)
    controls.wScaleBox = wScaleBox
    y = y - 36

    -- 2. WINDOW, GENERAL & TRACKER ROWS
    AddHeader("Window, General & Tracker Rows")
    AddCheckbox("farmTimer", "Enable Farm Tracker", col1X, y, function()
        ns.Utils.ShowReloadPopup("Enabling or disabling Farm Tracker requires a UI reload to apply.")
    end)
    AddCheckbox("showTotalGold", "Net Session Profit", col2X, y); y = y - 22
    AddCheckbox("timerMinimap", "Show Minimap Button", col1X, y, function()
        ns.Utils.ShowReloadPopup("Toggling the Minimap Button requires a UI reload to apply.")
    end)
    AddCheckbox("showXpPerHour",      "Session XP / Hr",           col2X, y); y = y - 22
    AddCheckbox("timerLocked",        "Lock Window & Size",        col1X, y)
    AddCheckbox("showTimeToLevel",    "Time to Level",             col2X, y); y = y - 22
    AddCheckbox("compactMode",        "Compact Mode",              col1X, y)
    AddCheckbox("showTotalRuns",      "Total Runs (Dungeon)",      col2X, y); y = y - 22
    AddCheckbox("compactClickThru",   "Click-Through (Compact)",   col1X, y)
    AddCheckbox("showRunsPerHour",    "Runs / Hour (Dungeon)",     col2X, y); y = y - 22
    AddCheckbox("showBagSpace",       "Show Free Bag Slots",       col1X, y)
    AddCheckbox("showFastestRun",     "Fastest Run (Dungeon)",     col2X, y); y = y - 22
    AddCheckbox("showLockoutWarning", "Hourly Lockout (5/hr)",     col2X, y); y = y - 28

    -- 3. SESSION GOLD GOAL BAR
    AddHeader("Session Gold Goal Bar")
    AddCheckbox("showGoalBar", "Show Session Gold Goal Bar", col1X, y)

    local goalAmtLbl = sc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    goalAmtLbl:SetPoint("TOPLEFT", col2X, y - 5)
    goalAmtLbl:SetText("Goal (e.g. 100g):")

    local goalBox = CreateFrame("EditBox", "FarmTrackerGoalAmountBox", sc, "InputBoxTemplate")
    goalBox:SetSize(84, 20)
    goalBox:SetPoint("LEFT", goalAmtLbl, "RIGHT", 8, 0)
    goalBox:SetAutoFocus(false)
    goalBox:SetJustifyH("CENTER")
    local function CommitGoal(self)
        ns.db.sessionGoalCopper = ParseGoldInput(self:GetText(), ns.db.sessionGoalCopper)
        self:SetText(FormatGoldInput(ns.db.sessionGoalCopper))
        NotifyRefresh()
    end
    goalBox:SetScript("OnEnterPressed", function(self) CommitGoal(self); self:ClearFocus() end)
    goalBox:SetScript("OnEscapePressed", function(self) self:SetText(FormatGoldInput(ns.db.sessionGoalCopper)); self:ClearFocus() end)
    goalBox:SetScript("OnEditFocusLost", CommitGoal)
    controls.goalBox = goalBox
    y = y - 26

    local compBtn = CreateFrame("Button", nil, sc, "UIPanelButtonTemplate")
    compBtn:SetSize(166, 20)
    compBtn:SetPoint("TOPLEFT", col1X, y)
    compBtn:SetNormalFontObject("GameFontHighlightSmall")
    compBtn:SetScript("OnClick", function()
        ns.db.goalBarColorMode = (ns.db.goalBarColorMode == "completion") and "solid" or "completion"
        mod:RefreshUI()
        NotifyRefresh()
    end)
    controls.compBtn = compBtn

    local swatch = CreateFrame("Button", nil, sc, "BackdropTemplate")
    swatch:SetSize(22, 20)
    swatch:SetPoint("LEFT", compBtn, "RIGHT", 8, 0)
    swatch:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    swatch:SetBackdropBorderColor(0.8, 0.8, 0.8, 1)
    local swTex = swatch:CreateTexture(nil, "ARTWORK")
    swTex:SetPoint("TOPLEFT", 1, -1)
    swTex:SetPoint("BOTTOMRIGHT", -1, 1)
    swatch.tex = swTex
    swatch:SetScript("OnClick", OpenGoalColorPicker)
    controls.goalColorSwatch = swatch

    local texBtn = CreateFrame("Button", nil, sc, "UIPanelButtonTemplate")
    texBtn:SetSize(220, 20)
    texBtn:SetPoint("TOPLEFT", col2X, y)
    texBtn:SetNormalFontObject("GameFontHighlightSmall")
    texBtn:SetScript("OnClick", function(self)
        local items = {}
        for _, tInfo in ipairs(ns.Utils.GetAvailableBarTextures()) do
            table.insert(items, { key = tInfo.name, label = tInfo.name, path = tInfo.path })
        end
        ShowDropdown(self, items, ns.db.goalBarTexture, function(sel)
            ns.db.goalBarTexture = sel.key
            self:SetText("Texture: " .. sel.label)
            NotifyRefresh()
        end, { isTexture = true })
    end)
    controls.texBtn = texBtn
    y = y - 30

    -- 4. LOOT, AH & ALERTS
    AddHeader("Loot, AH & Drop Alerts")

    local ahBtn = CreateFrame("Button", nil, sc, "UIPanelButtonTemplate")
    ahBtn:SetSize(218, 20)
    ahBtn:SetPoint("TOPLEFT", col1X, y)
    ahBtn:SetNormalFontObject("GameFontHighlightSmall")
    ahBtn:SetScript("OnClick", function(self)
        ShowDropdown(self, AH_SOURCES, ns.db.ahPriceSource or "AUTO", function(sel)
            ns.db.ahPriceSource = sel.key
            self:SetText("AH: " .. sel.label)
            NotifyRefresh()
        end)
    end)
    controls.ahBtn = ahBtn

    local sndBtn = CreateFrame("Button", nil, sc, "UIPanelButtonTemplate")
    sndBtn:SetSize(220, 20)
    sndBtn:SetPoint("TOPLEFT", col2X, y)
    sndBtn:SetNormalFontObject("GameFontHighlightSmall")
    sndBtn:SetScript("OnClick", function(self)
        ShowDropdown(self, ALERT_SOUNDS, ns.db.dropAlertSound or "RAID_WARNING", function(sel)
            ns.db.dropAlertSound = sel.key
            self:SetText("Sound: " .. sel.label)
            NotifyRefresh()
            if ns.Utils.PlayDropAlertSound then ns.Utils.PlayDropAlertSound() end
        end)
    end)
    controls.sndBtn = sndBtn
    y = y - 26

    AddCheckbox("dropAlertEnabled", "Enable High-Value Drop Alerts", col1X, y)

    local threshLbl = sc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    threshLbl:SetPoint("TOPLEFT", col2X, y - 5)
    threshLbl:SetText("Threshold:")

    local threshBox = CreateFrame("EditBox", "FarmTrackerAlertThreshBox", sc, "InputBoxTemplate")
    threshBox:SetSize(68, 20)
    threshBox:SetPoint("LEFT", threshLbl, "RIGHT", 6, 0)
    threshBox:SetAutoFocus(false)
    threshBox:SetJustifyH("CENTER")
    local function CommitThresh(self)
        ns.db.dropAlertThreshold = ParseGoldInput(self:GetText(), ns.db.dropAlertThreshold)
        self:SetText(FormatGoldInput(ns.db.dropAlertThreshold))
        NotifyRefresh()
    end
    threshBox:SetScript("OnEnterPressed", function(self) CommitThresh(self); self:ClearFocus() end)
    threshBox:SetScript("OnEscapePressed", function(self) self:SetText(FormatGoldInput(ns.db.dropAlertThreshold)); self:ClearFocus() end)
    threshBox:SetScript("OnEditFocusLost", CommitThresh)
    controls.threshBox = threshBox

    local testBtn = CreateFrame("Button", nil, sc, "UIPanelButtonTemplate")
    testBtn:SetSize(74, 20)
    testBtn:SetPoint("LEFT", threshBox, "RIGHT", 6, 0)
    testBtn:SetNormalFontObject("GameFontHighlightSmall")
    testBtn:SetText("Test")
    testBtn:SetScript("OnClick", function()
        if ns.Tracker and ns.Tracker.TestDropAlert then ns.Tracker:TestDropAlert() end
    end)
    y = y - 30

    -- 5. AUTOMATION
    AddHeader("Automation")
    AddCheckbox("timerAutoStart",   "Auto-Start in Dungeon",      col1X, y)
    AddCheckbox("autoPauseAFK",     "Auto-Pause When AFK",        col2X, y); y = y - 22
    AddCheckbox("autoPauseCity",    "Auto-Pause in Cities",       col1X, y)
    AddCheckbox("autoResume",       "Auto-Resume After Pause",    col2X, y); y = y - 22
    AddCheckbox("autoResumeCombat", "Auto-Resume in Combat",      col1X, y); y = y - 28

    -- 6. GLOBAL BLOCKLIST
    local blkHeader = sc:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    blkHeader:SetPoint("TOPLEFT", col1X, y)
    blkHeader:SetText("|cff00ccffGlobal Blocklist|r |cffaaaaaa(0 items)|r")
    controls.blkHeader = blkHeader

    local clearBlkBtn = CreateFrame("Button", nil, sc, "UIPanelButtonTemplate")
    clearBlkBtn:SetSize(130, 18)
    clearBlkBtn:SetPoint("TOPRIGHT", -6, y + 2)
    clearBlkBtn:SetNormalFontObject("GameFontHighlightSmall")
    clearBlkBtn:SetText("|cffff6666Clear All|r")
    clearBlkBtn:SetScript("OnClick", function()
        ns.db.globalBlacklist = {}
        if ns.Tracker and ns.Tracker.OnLootBlacklistChanged then
            ns.Tracker:OnLootBlacklistChanged()
        end
        NotifyRefresh()
        RefreshBlocklistUI()
    end)
    y = y - 22
    controls.blkBaseY = y

    local blkContainer = CreateFrame("Frame", nil, sc, "BackdropTemplate")
    blkContainer:SetPoint("TOPLEFT", col1X, y)
    blkContainer:SetWidth(454)
    blkContainer:SetHeight(28)
    blkContainer:SetBackdrop({
        bgFile   = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    blkContainer:SetBackdropColor(0.06, 0.06, 0.09, 0.85)
    blkContainer:SetBackdropBorderColor(0.25, 0.25, 0.32, 1)

    local emptyTxt = blkContainer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    emptyTxt:SetPoint("CENTER", 0, 0)
    emptyTxt:SetText("|cff888888No globally blocked items.|r")
    blkContainer.emptyTxt = emptyTxt
    controls.blkContainer = blkContainer

    -- Bottom Buttons
    local reloadBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    reloadBtn:SetSize(96, 22)
    reloadBtn:SetPoint("BOTTOMLEFT", 14, 12)
    reloadBtn:SetText("/reload")
    reloadBtn:SetScript("OnClick", function() ReloadUI() end)

    local doneBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    doneBtn:SetSize(96, 22)
    doneBtn:SetPoint("BOTTOMRIGHT", -14, 12)
    doneBtn:SetText("Close")
    doneBtn:SetScript("OnClick", function()
        HideDropdowns()
        f:Hide()
    end)

    f:Hide()
    optFrame = f
    mod:RefreshUI()
    return f
end

function mod:SyncLockState()
    if controls.checks and controls.checks.timerLocked then
        controls.checks.timerLocked:SetChecked(ns.db.timerLocked == true)
    end
end

function mod:SyncFontSize(newPx)
    if controls.fSizeBox then controls.fSizeBox:SetText(tostring(newPx)) end
end

function mod:SyncWindowScale(newPct)
    if controls.wScaleBox then controls.wScaleBox:SetText(tostring(newPct)) end
end

function mod:SyncBlacklistCount()
    RefreshBlocklistUI()
end

function mod:RefreshUI()
    if not optFrame then return end
    ns.Utils.ApplyBackdropTheme(optFrame, false, false)
    RefreshProfileBar()

    local isClassic = (ns.db.timerTheme == "classic")
    controls.darkBtn:SetText((not isClassic) and "|cff00ccffDark Modern|r" or "Dark Modern")
    controls.classicBtn:SetText(isClassic and "|cff00ccffWoW Forever|r" or "WoW Forever")

    local alpha = tonumber(ns.db.timerBgAlpha) or 0.92
    controls.alphaSlider:SetValue(alpha)
    if _G[controls.alphaSlider:GetName() .. "Text"] then
        _G[controls.alphaSlider:GetName() .. "Text"]:SetText(string.format("Opacity: %d%%", math.floor(alpha * 100 + 0.5)))
    end

    if controls.fSizeBox then controls.fSizeBox:SetText(tostring(tonumber(ns.db.timerFontSize) or 11)) end
    if controls.wScaleBox then controls.wScaleBox:SetText(tostring(tonumber(ns.db.timerWindowScale) or 100)) end
    if controls.fontBtn then controls.fontBtn:SetText("Font: " .. (ns.db.timerFont or "Friz Quadrata TT")) end

    for key, cb in pairs(controls.checks or {}) do
        cb:SetChecked(ns.db[key] == true)
    end

    if controls.goalBox then controls.goalBox:SetText(FormatGoldInput(ns.db.sessionGoalCopper)) end
    local isComp = (ns.db.goalBarColorMode == "completion")
    if controls.compBtn then
        controls.compBtn:SetText(isComp and "|cff00ccffColor: By Completion|r" or "Color: Solid Fill")
    end
    if controls.goalColorSwatch then
        local c = ns.db.goalBarColor or { r = 0.0, g = 0.72, b = 0.95 }
        controls.goalColorSwatch.tex:SetColorTexture(c.r or 0.0, c.g or 0.72, c.b or 0.95, 1)
    end
    if controls.texBtn then controls.texBtn:SetText("Texture: " .. (ns.db.goalBarTexture or "Blizzard")) end

    if controls.ahBtn then
        controls.ahBtn:SetText("AH: " .. GetLabelForKey(AH_SOURCES, ns.db.ahPriceSource or "AUTO", "Auto"))
    end
    if controls.sndBtn then
        controls.sndBtn:SetText("Sound: " .. GetLabelForKey(ALERT_SOUNDS, ns.db.dropAlertSound or "RAID_WARNING", "Raid Warning"))
    end
    if controls.threshBox then controls.threshBox:SetText(FormatGoldInput(ns.db.dropAlertThreshold)) end

    RefreshBlocklistUI()
end

function mod:ToggleUI()
    if ns.EllesmereIntegration and ns.EllesmereIntegration:OpenConfig() then
        return
    end

    local f = CreateOptionsUI()
    if f:IsShown() then
        HideDropdowns()
        f:Hide()
    else
        self:RefreshUI()
        f:Show()
    end
end

function mod:OnInit()
    -- Created lazily on first open
end