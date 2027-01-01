-- #region | Locals
local _, ns = ...

local Utils = {}
ns.Utils = Utils

local copyPopup = nil
local reloadPopup = nil
local knownProfessions

local PROFESSION_NAMES = {
    [186] = "Mining",
    [182] = "Herbalism",
    [393] = "Skinning",
    [356] = "Fishing",
    [333] = "Enchanting",
    [197] = "Tailoring",
    [165] = "Leatherworking",
    [164] = "Blacksmithing",
    [202] = "Engineering",
    [171] = "Alchemy",
    [185] = "Cooking",
    [129] = "First Aid",
}

local BUILTIN_FONTS = {
    ["Friz Quadrata TT"] = "Fonts\\FRIZQT__.TTF",
    ["Arial Narrow"] = "Fonts\\ARIALN.TTF",
    ["Morpheus"] = "Fonts\\MORPHEUS.TTF",
    ["Skurri"] = "Fonts\\skurri.ttf",
}

local BUILTIN_BAR_TEXTURES = {
    ["Blizzard"] = "Interface\\TargetingFrame\\UI-StatusBar",
    ["Blizzard Raid"] = "Interface\\RaidFrame\\Raid-Bar-Hp-Fill",
    ["Blizzard Skill"] = "Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar",
    ["Flat (Solid)"] = "Interface\\Buttons\\WHITE8x8",
}
Utils.AH_SOURCES = {
    { key = "AUTO",        label = ns.L["Auto (TSM / Auc / BBB)"] },
    { key = "BBB",         label = "BootyBayBroker" },
    { key = "TSM_MIN",     label = "TSM: Min Buyout" },
    { key = "TSM_MARKET",  label = "TSM: Market" },
    { key = "TSM_HIST",    label = "TSM: Historical" },
    { key = "AUCTIONATOR", label = "Auctionator" },
    { key = "VENDOR",      label = "Vendor Only" },
}

Utils.DE_MODES = {
    { key = "AUTO",   label = "Auto (If Enchanter)" },
    { key = "ALWAYS", label = "Always Use Best DE" },
    { key = "OFF",    label = "Off" },
}

Utils.ALERT_SOUNDS = {
    { key = "COIN",      label = "Loot Coins",     id = (SOUNDKIT and SOUNDKIT.LOOT_WINDOW_COIN_SOUND) or 120 },
    { key = "PING",      label = "Map Ping",       id = (SOUNDKIT and SOUNDKIT.MAP_PING) or 3175 },
    { key = "WHISPER",   label = "Whisper Chime",  id = (SOUNDKIT and SOUNDKIT.TELL_MESSAGE) or 3081 },
    { key = "READY",     label = "Ready Check",    id = (SOUNDKIT and SOUNDKIT.READY_CHECK) or 8960 },
    { key = "RAID_WARNING", label = "Raid Warning",   id = (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959 },
    { key = "LEVEL_UP",     label = "Level Up",       id = (SOUNDKIT and SOUNDKIT.LEVELUP) or 888 },
    { key = "QUEST_DONE",   label = "Quest Complete", id = (SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_COMPLETE) or 878 },
    { key = "BELL",         label = "Auction Bell",   id = (SOUNDKIT and SOUNDKIT.AUCTION_WINDOW_OPEN) or 5274 },
    { key = "NONE",         label = "Silent (Flash Only)",         id = nil },
}
-- #endregion | Locals

-- #region | Functions
function Utils.GetCharacterKey()
    return UnitName("player") or "Unknown"
end

local function ReadKnownProfessions()
    local known = {}
    if _G.GetProfessions and _G.GetProfessionInfo then
        local indices = { _G.GetProfessions() }
        for _, index in pairs(indices) do
            local _, _, rank, _, _, _, skillLine = _G.GetProfessionInfo(index)
            local name = PROFESSION_NAMES[skillLine]
            if name and rank and rank > 0 then
                known[name] = rank
            end
        end
        if next(known) then return known end
    end

    if _G.GetNumSkillLines and _G.GetSkillLineInfo then
        local names = {}
        local tradeSkillUI = _G.C_TradeSkillUI
        local getDisplayName = tradeSkillUI and tradeSkillUI.GetTradeSkillDisplayName
        for skillLine, canonical in pairs(PROFESSION_NAMES) do
            names[canonical] = canonical
            local localized = getDisplayName and getDisplayName(skillLine)
            if localized then names[localized] = canonical end
        end

        for index = 1, _G.GetNumSkillLines() do
            local name, isHeader, _, rank = _G.GetSkillLineInfo(index)
            local canonical = names[name]
            if canonical and not isHeader and rank and rank > 0 then
                known[canonical] = rank
            end
        end
    end
    return known
end

-- Treat the returned lookup as read-only.
function Utils.GetKnownProfessions()
    if not knownProfessions then
        knownProfessions = ReadKnownProfessions()
    end
    return knownProfessions
end

function Utils.HasProfession(profName)
    return Utils.GetKnownProfessions()[profName] ~= nil
end

function Utils.SafeGetItemInfo(item)
    if _G.C_Item and _G.C_Item.GetItemInfo then
        return _G.C_Item.GetItemInfo(item)
    elseif _G.GetItemInfo then
        return _G.GetItemInfo(item)
    end
    return nil
end

function Utils.FormatMoneyUI(copper)
    copper = math.floor(copper or 0)
    local isNeg = copper < 0
    local absC  = math.abs(copper)
    local g = math.floor(absC / 10000)
    local s = math.floor((absC % 10000) / 100)
    local c = absC % 100
    local sign = isNeg and "|cffff4444-|r" or ""

    if g > 0 then
        return string.format("%s|cffffd700%dg|r |cffc7c7cf%ds|r", sign, g, s)
    elseif s > 0 then
        return string.format("%s|cffc7c7cf%ds|r |cffeda55f%dc|r", sign, s, c)
    else
        return string.format("%s|cffeda55f%dc|r", sign, c)
    end
end

function Utils.FormatMoneyPlain(copper)
    copper = math.floor(copper or 0)
    local isNeg = copper < 0
    local absC  = math.abs(copper)
    local g = math.floor(absC / 10000)
    local s = math.floor((absC % 10000) / 100)
    local c = absC % 100
    local sign = isNeg and "-" or ""

    if g > 0 then
        return string.format("%s%dg %ds", sign, g, s)
    elseif s > 0 then
        return string.format("%s%ds %dc", sign, s, c)
    else
        return string.format("%s%dc", sign, c)
    end
end

function Utils.FormatTime(sec)
    if not sec then return "--:--" end
    sec = math.floor(sec)
    local hrs  = math.floor(sec / 3600)
    local mins = math.floor((sec % 3600) / 60)
    local secs = sec % 60
    if hrs > 0 then
        return string.format("%02d:%02d:%02d", hrs, mins, secs)
    else
        return string.format("%02d:%02d", mins, secs)
    end
end

function Utils.FormatDuration(sec)
    sec = math.floor(sec or 0)
    local hrs  = math.floor(sec / 3600)
    local mins = math.floor((sec % 3600) / 60)
    local secs = sec % 60
    if hrs > 0 then
        return string.format("%dh %02dm", hrs, mins)
    else
        return string.format("%dm %02ds", mins, secs)
    end
end

function Utils.FormatTTL(sec)
    if not sec or sec <= 0 then return "--:--" end
    sec = math.floor(sec)
    local hrs  = math.floor(sec / 3600)
    local mins = math.floor((sec % 3600) / 60)
    local secs = sec % 60
    if hrs >= 100 then
        return ">99h"
    elseif hrs > 0 then
        return string.format("%dh %02dm", hrs, mins)
    elseif mins > 0 then
        return string.format("%dm %02ds", mins, secs)
    else
        return string.format("%ds", secs)
    end
end

function Utils.FormatXP(xp)
    xp = math.floor(xp or 0)
    if xp >= 1000000 then
        return string.format("%.2fM", xp / 1000000)
    elseif xp >= 1000 then
        return string.format("%.1fk", xp / 1000)
    end
    return tostring(xp)
end

function Utils.IsMaxLevel(level)
    return (tonumber(level) or UnitLevel("player") or 60) >= 60
end

function Utils.GetFreeBagSlots()
    local getFreeSlots = (_G.C_Container and _G.C_Container.GetContainerNumFreeSlots)
        or _G.GetContainerNumFreeSlots
    if not getFreeSlots then return 0 end

    local totalFree = 0
    for bag = 0, 4 do
        local free, bagType = getFreeSlots(bag)
        if free and (bagType == nil or bagType == 0) then
            totalFree = totalFree + free
        end
    end
    return totalFree
end

function Utils.Clamp(value, minValue, maxValue)
    if value < minValue then return minValue end
    if value > maxValue then return maxValue end
    return value
end

function Utils.GetAddonMetadata(addonName, key)
    local getMetadata = (_G.C_AddOns and _G.C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
    if getMetadata then return getMetadata(addonName, key) end
end

function Utils.SetItemTooltip(owner, itemID, itemLink)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    if itemLink then
        GameTooltip:SetHyperlink(itemLink)
    elseif GameTooltip.SetItemByID then
        GameTooltip:SetItemByID(itemID)
    else
        GameTooltip:SetHyperlink("item:" .. itemID)
    end
end

function Utils.AnchorListRow(row, parent, index, height)
    local y = -(index - 1) * height
    row:SetHeight(height)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, y)
    row:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, y)
end

function Utils.ShowSettingsDropdown(menu, anchor, items, selectedKey, onSelect, opts, style)
    local width = math.max(170, math.floor((anchor:GetWidth() or 170) + 0.5))
    local rowHeight = style.rowHeight + (opts.isTexture and 2 or 0)
    local contentHeight = #items * rowHeight
    menu.ownerBtn = anchor
    menu.onSelect = onSelect
    menu:SetSize(width, math.min(style.maxHeight, contentHeight + style.padding))
    menu.scrollChild:SetWidth(width - 28)

    for index, item in ipairs(items) do
        local row = menu.rows[index]
        if not row then
            row = CreateFrame("Button", nil, menu.scrollChild)
            row.bg = row:CreateTexture(nil, "BACKGROUND")
            row.bg:SetPoint("TOPLEFT", 2, -2)
            row.bg:SetPoint("BOTTOMRIGHT", -2, 2)

            local highlight = row:CreateTexture(nil, "HIGHLIGHT")
            highlight:SetAllPoints()
            highlight:SetColorTexture(0.2, 0.5, 0.8, style.highlightAlpha)

            row.txt = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.txt:SetPoint("LEFT", 6, 0)
            row.txt:SetPoint("RIGHT", -6, 0)
            row.txt:SetJustifyH("LEFT")
            row.txt:SetWordWrap(false)
            row:SetScript("OnClick", function(self)
                local selectItem = menu.onSelect
                local selectedItem = self.item
                menu.onSelect = nil
                menu:Hide()
                if selectItem then selectItem(selectedItem) end
            end)
            menu.rows[index] = row
        end

        row.item = item
        row:ClearAllPoints()
        Utils.AnchorListRow(row, menu.scrollChild, index, rowHeight)
        local selected = item.key == selectedKey
        local r, g, b = style.red, style.green, style.blue
        if opts.isTexture and item.path then
            row.bg:SetTexture(item.path)
            row.bg:SetVertexColor(style.previewRed or r, style.previewGreen or g, style.previewBlue or b,
                selected and 0.65 or 0.35)
            row.bg:Show()
        elseif selected then
            row.bg:SetColorTexture(r, g, b, style.selectionAlpha)
            row.bg:Show()
        else
            row.bg:Hide()
        end

        if opts.isFont and item.path then
            local ok = row.txt:SetFont(item.path, 11, "")
            row.txt:SetText(item.label)
            if not ok or (row.txt:GetStringWidth() or 0) == 0 then
                row.txt:SetFont(style.font, 11, "")
                row.txt:SetText(item.label)
            end
        else
            row.txt:SetFont(style.font, 11, "")
            local label = selected and not style.useAccentText and ("|cff00ccff" .. item.label .. "|r") or item.label
            row.txt:SetText(label)
        end
        if style.useAccentText then
            if selected then row.txt:SetTextColor(r, g, b) else row.txt:SetTextColor(0.92, 0.92, 0.92) end
        end
        row:Show()
    end

    for index = #items + 1, #menu.rows do
        menu.rows[index].item = nil
        menu.rows[index]:Hide()
    end
    menu.scrollChild:SetHeight(math.max(contentHeight, 1))
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    menu:Show()
end

function Utils.RemoveBlacklistItem(key, itemID)
    local blacklist = ns.db.globalBlacklist
    if not blacklist then return end
    blacklist[key] = nil
    blacklist[itemID] = nil
    blacklist[tostring(itemID)] = nil
end

function Utils.NotifySettingsChanged(profileApplied, repriceFarms)
    local eui = _G.EllesmereUI
    if eui and eui.IsSearchPrebuild and eui.IsSearchPrebuild() then return end

    if not profileApplied then
        ns.Profiles.SyncCurrentProfileFromDB()
    end

    if ns.Tracker then ns.Tracker:RefreshSettings(profileApplied or repriceFarms) end
    if ns.MinimapButton then ns.MinimapButton:Refresh() end

    local history = ns.Modules.History
    if history then
        if profileApplied then history:RefreshList() else history:RefreshTheme() end
    end
    local finder = ns.Modules.FarmFinder
    if finder then
        finder:RefreshTheme()
        if profileApplied or repriceFarms then finder:RefreshPrices() end
    end

    if profileApplied then
        local options = ns.Modules.Options
        if options then options:RefreshUI() end
        if ns.EllesmereIntegration then ns.EllesmereIntegration:InvalidateConfigCache() end
    end
end

function Utils.ParseLootedCoin(msg)
    if not msg then return 0 end
    if not (string.find(msg, "You loot", 1, true) or string.find(msg, "Your share of the loot", 1, true)) then
        return 0
    end

    local gold   = tonumber(string.match(msg, "(%d+)%s+Gold")) or 0
    local silver = tonumber(string.match(msg, "(%d+)%s+Silver")) or 0
    local copper = tonumber(string.match(msg, "(%d+)%s+Copper")) or 0

    return (gold * 10000) + (silver * 100) + copper
end

local function GetSharedMedia()
    return _G.LibStub and _G.LibStub("LibSharedMedia-3.0", true)
end

local function GetMediaList(builtins, mediaType, extraFiles, extraNames)
    local entries, seen = {}, {}
    local function Add(name, path)
        if path and not seen[name] then
            seen[name] = true
            entries[#entries + 1] = { name = name, key = name, label = name, path = path }
        end
    end

    for name, path in pairs(builtins) do Add(name, path) end
    local lsm = GetSharedMedia()
    if lsm and lsm.List and lsm.Fetch then
        for _, name in ipairs(lsm:List(mediaType)) do
            Add(name, lsm:Fetch(mediaType, name, true))
        end
    end
    if type(extraFiles) == "table" then
        for key, path in pairs(extraFiles) do
            Add((extraNames and extraNames[key]) or tostring(key), path)
        end
    end
    table.sort(entries, function(a, b) return a.label:lower() < b.label:lower() end)
    return entries
end

function Utils.GetAvailableFonts()
    return GetMediaList(BUILTIN_FONTS, "font")
end

function Utils.GetSelectedFontPath()
    if ns.db and ns.db.useEUIGlobalFont ~= false then
        if ns.EllesmereIntegration and ns.EllesmereIntegration.GetSkin then
            local S = ns.EllesmereIntegration:GetSkin()
            if S and type(S.GetFont) == "function" then
                local fontPath = S.GetFont()
                if fontPath and fontPath ~= "" then
                    return fontPath
                end
            end
        end
        if _G.EllesmereUI and type(_G.EllesmereUI.GetFontPath) == "function" then
            local ok, fontPath = pcall(_G.EllesmereUI.GetFontPath)
            if ok and fontPath and fontPath ~= "" then
                return fontPath
            end
        end
    end

    local selected = (ns.db and ns.db.timerFont) or "Friz Quadrata TT"
    local builtin = BUILTIN_FONTS[selected]
    if builtin then return builtin end
    local lsm = GetSharedMedia()
    local path = lsm and lsm.Fetch and lsm:Fetch("font", selected, true)
    return path or STANDARD_TEXT_FONT or BUILTIN_FONTS["Friz Quadrata TT"]
end

function Utils.GetAvailableBarTextures()
    local eui = _G.EllesmereUI
    return GetMediaList(BUILTIN_BAR_TEXTURES, "statusbar",
        eui and eui.BAR_TEXTURE_FILES, eui and eui.BAR_TEXTURE_NAMES)
end

function Utils.GetSelectedBarTexturePath()
    local selected = (ns.db and ns.db.goalBarTexture) or "Blizzard"
    local builtin = BUILTIN_BAR_TEXTURES[selected]
    if builtin then return builtin end
    local lsm = GetSharedMedia()
    local path = lsm and lsm.Fetch and lsm:Fetch("statusbar", selected, true)
    if path then return path end

    local eui = _G.EllesmereUI
    if eui and type(eui.BAR_TEXTURE_FILES) == "table" then
        local names = eui.BAR_TEXTURE_NAMES
        for key, file in pairs(eui.BAR_TEXTURE_FILES) do
            if ((names and names[key]) or tostring(key)) == selected and file then return file end
        end
    end
    return BUILTIN_BAR_TEXTURES.Blizzard
end

-- =============================================================================
-- EllesmereUI Conditional Skinning Helpers (No-op if EUI not installed/disabled)
-- =============================================================================
function Utils.SkinShell(frame, opts)
    if ns.EllesmereIntegration and ns.EllesmereIntegration.RegisterSkinTarget then
        ns.EllesmereIntegration:RegisterSkinTarget(frame, "Shell", opts)
    end
end

function Utils.SkinPanel(frame, opts)
    if ns.EllesmereIntegration and ns.EllesmereIntegration.RegisterSkinTarget then
        ns.EllesmereIntegration:RegisterSkinTarget(frame, "Panel", opts)
    end
end

function Utils.SkinButton(button, keepKeys)
    if ns.EllesmereIntegration and ns.EllesmereIntegration.RegisterSkinTarget then
        ns.EllesmereIntegration:RegisterSkinTarget(button, "Button", keepKeys)
    end
end

function Utils.SkinCloseButton(button)
    if ns.EllesmereIntegration and ns.EllesmereIntegration.RegisterSkinTarget then
        ns.EllesmereIntegration:RegisterSkinTarget(button, "CloseButton")
    end
end

function Utils.SkinCheckbox(checkbox, opts)
    if ns.EllesmereIntegration and ns.EllesmereIntegration.RegisterSkinTarget then
        ns.EllesmereIntegration:RegisterSkinTarget(checkbox, "Checkbox", opts)
    end
end

function Utils.SkinEditBox(editBox, opts)
    if ns.EllesmereIntegration and ns.EllesmereIntegration.RegisterSkinTarget then
        ns.EllesmereIntegration:RegisterSkinTarget(editBox, "EditBox", opts)
    end
end

function Utils.SkinScrollBar(scrollBar)
    if ns.EllesmereIntegration and ns.EllesmereIntegration.RegisterSkinTarget then
        ns.EllesmereIntegration:RegisterSkinTarget(scrollBar, "ScrollBar")
    end
end

function Utils.ApplyBackdropTheme(frame, isTab, useCustomAlpha, shellOpts)
    if not frame or not frame.SetBackdrop then return end

    -- 1. Sync automatically with EllesmereUI's global theme when EUI skinning is active
    if ns.EllesmereIntegration and ns.EllesmereIntegration:IsSkinActive() then
        if isTab then
            Utils.SkinPanel(frame, shellOpts)
        else
            Utils.SkinShell(frame, shellOpts)
        end
        return
    end

    -- 2. Standalone fallback (EUI not installed or third-party skinning turned off)
    local alpha = (useCustomAlpha and ns.db and tonumber(ns.db.timerBgAlpha)) or nil

    if ns.db and ns.db.timerTheme == "classic" then
        frame:SetBackdrop({
            bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile     = true,
            tileSize = 32,
            edgeSize = isTab and 12 or 16,
            insets   = { left = 4, right = 4, top = 4, bottom = 4 },
        })
        frame:SetBackdropColor(1, 1, 1, alpha or (useCustomAlpha and 0.95 or 0.98))
        frame:SetBackdropBorderColor(0.85, 0.75, 0.55, 1)
    else
        frame:SetBackdrop({
            bgFile   = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            tile     = false,
            edgeSize = 1,
        })
        frame:SetBackdropColor(0.06, 0.06, 0.08, alpha or (useCustomAlpha and 0.92 or 0.98))
        frame:SetBackdropBorderColor(0.22, 0.22, 0.28, 1)
    end
end

function Utils.FormatGoldInput(copper)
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

function Utils.ParseGoldInput(text, fallback)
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

function Utils.GetLabelForKey(list, key, fallback)
    for _, item in ipairs(list) do
        if item.key == key then return item.label end
    end
    return fallback or tostring(key)
end

function Utils.OpenColorPicker(initialColor, onApply)
    local defaults = ns.Defaults.goalBarColor
    local c = initialColor or defaults
    local prevR, prevG, prevB = c.r or defaults.r, c.g or defaults.g, c.b or defaults.b

    if ColorPickerFrame and ColorPickerFrame.SetupColorPickerAndShow then
        ColorPickerFrame:SetupColorPickerAndShow({
            r = prevR,
            g = prevG,
            b = prevB,
            hasOpacity = false,
            swatchFunc = function()
                local r, g, b = ColorPickerFrame:GetColorRGB()
                onApply(r, g, b)
            end,
            cancelFunc = function()
                onApply(prevR, prevG, prevB)
            end,
        })
    elseif ColorPickerFrame then
        ColorPickerFrame.hasOpacity = false
        ColorPickerFrame.previousValues = { prevR, prevG, prevB }
        ColorPickerFrame.func = function()
            local r, g, b = ColorPickerFrame:GetColorRGB()
            onApply(r, g, b)
        end
        ColorPickerFrame.cancelFunc = function(prev)
            if prev then onApply(prev[1], prev[2], prev[3]) end
        end
        ColorPickerFrame:SetColorRGB(prevR, prevG, prevB)
        ColorPickerFrame:Hide()
        ColorPickerFrame:Show()
    end
end

function Utils.GetSortedBlacklistItems()
    local items = {}
    local bl = ns.db and ns.db.globalBlacklist
    if not bl then return items end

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

    return items
end

function Utils.PlayDropAlertSound()
    if ns.db and ns.db.dropAlertMuted then return end

    local soundKey = (ns.db and ns.db.dropAlertSound) or "RAID_WARNING"
    if soundKey == "NONE" then return end

    local soundID = (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959
    for _, s in ipairs(Utils.ALERT_SOUNDS) do
        if s.key == soundKey then
            soundID = s.id
            break
        end
    end

    if soundID then
        pcall(PlaySound, soundID, "SFX")
    end
end

-- =============================================================================
-- Copy Popup (Ctrl+C)
-- =============================================================================
function Utils.ShowCopyPopup(text, titleText)
    if not copyPopup then
        local f = CreateFrame("Frame", "FarmTrackerCopyPopup", UIParent, "BackdropTemplate")
        tinsert(UISpecialFrames, "FarmTrackerCopyPopup")
        f:SetSize(440, 112)
        f:SetPoint("CENTER")
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:SetToplevel(true)
        f:SetMovable(true)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetClampedToScreen(true)
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)

        local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOPLEFT", 12, -10)
        f.title = title

        local closeBtn = CreateFrame("Button", nil, f)
        closeBtn:SetSize(18, 18)
        closeBtn:SetPoint("TOPRIGHT", -6, -6)
        closeBtn:SetNormalFontObject("GameFontNormal")
        closeBtn:SetText("|cffff5555X|r")
        closeBtn:SetScript("OnClick", function() f:Hide() end)
        Utils.SkinCloseButton(closeBtn)

        local eb = CreateFrame("EditBox", "FarmTrackerCopyEditBox", f, "InputBoxTemplate")
        eb:SetSize(404, 24)
        eb:SetPoint("TOP", 0, -38)
        eb:SetAutoFocus(true)
        eb:SetScript("OnEscapePressed", function() f:Hide() end)
        Utils.SkinEditBox(eb, { padInput = true })
        f.editBox = eb

        local hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        hint:SetPoint("BOTTOM", 0, 14)
        hint:SetText("|cffaaaaaaPress Ctrl+C to copy, then Esc to close.|r")

        copyPopup = f
    end

    Utils.ApplyBackdropTheme(copyPopup, false, false)
    copyPopup.title:SetText(titleText or "|cff00ccffCopy Text|r")
    copyPopup:Show()
    copyPopup:Raise()
    copyPopup.editBox:SetText(tostring(text or ""))
    copyPopup.editBox:SetFocus()
    copyPopup.editBox:HighlightText()
end

function Utils.ShowReloadPopup(message)
    if not reloadPopup then
        local f = CreateFrame("Frame", "FarmTrackerReloadPopup", UIParent, "BackdropTemplate")
        tinsert(UISpecialFrames, "FarmTrackerReloadPopup")
        f:SetSize(370, 148)
        f:SetPoint("CENTER")
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:SetToplevel(true)
        f:SetMovable(true)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetClampedToScreen(true)
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        f:SetBackdrop({
            bgFile   = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            tile     = false,
            edgeSize = 1,
        })
        f:SetBackdropColor(0.08, 0.08, 0.10, 0.98)
        f:SetBackdropBorderColor(0.26, 0.26, 0.30, 1)

        local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOP", 0, -18)
        title:SetText("Reload Required")
        title:SetTextColor(1, 1, 1)
        f.title = title

        local body = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        body:SetPoint("TOP", title, "BOTTOM", 0, -12)
        body:SetWidth(330)
        body:SetJustifyH("CENTER")
        body:SetTextColor(0.75, 0.75, 0.78)
        f.body = body

        local function MakeModalButton(label, xOffset, onClick)
            local btn = CreateFrame("Button", nil, f, "BackdropTemplate")
            btn:SetSize(134, 30)
            btn:SetPoint("BOTTOM", xOffset, 18)
            btn:SetBackdrop({
                bgFile   = "Interface\\Buttons\\WHITE8x8",
                edgeFile = "Interface\\Buttons\\WHITE8x8",
                tile     = false,
                edgeSize = 1,
            })
            btn:SetBackdropColor(0.11, 0.11, 0.14, 1)
            btn:SetBackdropBorderColor(0.35, 0.35, 0.40, 1)

            local txt = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            txt:SetPoint("CENTER", 0, 0)
            txt:SetText(label)
            btn.txt = txt

            btn:SetScript("OnEnter", function(self) self:SetBackdropColor(0.16, 0.16, 0.20, 1) end)
            btn:SetScript("OnLeave", function(self) self:SetBackdropColor(0.11, 0.11, 0.14, 1) end)
            btn:SetScript("OnClick", onClick)
            return btn
        end

        f.laterBtn = MakeModalButton("Later", -76, function()
            f:Hide()
        end)

        f.reloadBtn = MakeModalButton("Reload Now", 76, function()
            ReloadUI()
        end)

        reloadPopup = f
    end

    -- Sync font & accent color with EllesmereUI if active, else cyan accent
    local fontPath = Utils.GetSelectedFontPath()
    local ar, ag, ab = 0.0, 0.80, 1.0
    if ns.EllesmereIntegration and ns.EllesmereIntegration.GetSkin then
        local S = ns.EllesmereIntegration:GetSkin()
        if S and type(S.GetAccentColor) == "function" then
            local r, g, b = S.GetAccentColor()
            if r and g and b then ar, ag, ab = r, g, b end
        end
    end

    reloadPopup.title:SetFont(fontPath, 15, "")
    reloadPopup.body:SetFont(fontPath, 12, "")
    reloadPopup.laterBtn.txt:SetFont(fontPath, 12, "")
    reloadPopup.reloadBtn.txt:SetFont(fontPath, 12, "")

    reloadPopup.laterBtn.txt:SetTextColor(0.92, 0.92, 0.92)
    reloadPopup.reloadBtn:SetBackdropBorderColor(ar, ag, ab, 1)
    reloadPopup.reloadBtn.txt:SetTextColor(ar, ag, ab)

    reloadPopup.body:SetText(message or "This change requires a UI reload to apply.")
    reloadPopup:Show()
    reloadPopup:Raise()
end
-- #endregion | Functions

-- #region | Events
local professionEvents = CreateFrame("Frame")
professionEvents:RegisterEvent("PLAYER_ENTERING_WORLD")
professionEvents:RegisterEvent("CHAT_MSG_SKILL")
-- Some clients expose the legacy skill API without this event.
pcall(professionEvents.RegisterEvent, professionEvents, "SKILL_LINES_CHANGED")
professionEvents:SetScript("OnEvent", function()
    knownProfessions = nil
end)
-- #endregion | Events
