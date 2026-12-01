local _, ns = ...

local Utils = {}
ns.Utils = Utils

local copyPopup = nil
local reloadPopup = nil

function Utils.GetCharacterKey()
    return UnitName("player") or "Unknown"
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

function Utils.IsMaxLevel()
    return (UnitLevel("player") or 60) >= 60
end

function Utils.GetFreeBagSlots()
    local totalFree = 0
    for bag = 0, 4 do
        local free, bagType
        if _G.C_Container and _G.C_Container.GetContainerNumFreeSlots then
            free, bagType = _G.C_Container.GetContainerNumFreeSlots(bag)
        elseif _G.GetContainerNumFreeSlots then
            free, bagType = _G.GetContainerNumFreeSlots(bag)
        end
        if free and (bagType == nil or bagType == 0) then
            totalFree = totalFree + free
        end
    end
    return totalFree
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

function Utils.GetAvailableFonts()
    local fonts = {}
    local seen  = {}

    local function AddFont(name, path)
        if name and path and not seen[name] then
            seen[name] = true
            table.insert(fonts, { name = name, path = path })
        end
    end

    AddFont("Friz Quadrata TT", "Fonts\\FRIZQT__.TTF")
    AddFont("Arial Narrow",     "Fonts\\ARIALN.TTF")
    AddFont("Morpheus",         "Fonts\\MORPHEUS.TTF")
    AddFont("Skurri",           "Fonts\\skurri.ttf")

    local lsm = _G.LibStub and _G.LibStub("LibSharedMedia-3.0", true)
    if lsm and lsm.List and lsm.Fetch then
        for _, name in ipairs(lsm:List("font")) do
            local path = lsm:Fetch("font", name, true)
            if path then
                AddFont(name, path)
            end
        end
    end

    table.sort(fonts, function(a, b)
        return a.name:lower() < b.name:lower()
    end)

    return fonts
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
    for _, fInfo in ipairs(Utils.GetAvailableFonts()) do
        if fInfo.name == selected then
            return fInfo.path
        end
    end
    return STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
end

function Utils.GetAvailableBarTextures()
    local textures = {}
    local seen = {}

    local function AddTex(name, path)
        if name and path and not seen[name] then
            seen[name] = true
            table.insert(textures, { name = name, path = path })
        end
    end

    AddTex("Blizzard",       "Interface\\TargetingFrame\\UI-StatusBar")
    AddTex("Blizzard Raid",  "Interface\\RaidFrame\\Raid-Bar-Hp-Fill")
    AddTex("Blizzard Skill", "Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar")
    AddTex("Flat (Solid)",   "Interface\\Buttons\\WHITE8x8")

    local lsm = _G.LibStub and _G.LibStub("LibSharedMedia-3.0", true)
    if lsm and lsm.List and lsm.Fetch then
        for _, name in ipairs(lsm:List("statusbar")) do
            local path = lsm:Fetch("statusbar", name, true)
            if path then
                AddTex(name, path)
            end
        end
    end

    if _G.EllesmereUI and type(_G.EllesmereUI.BAR_TEXTURE_FILES) == "table" then
        local names = _G.EllesmereUI.BAR_TEXTURE_NAMES or {}
        for key, path in pairs(_G.EllesmereUI.BAR_TEXTURE_FILES) do
            local label = names[key] or tostring(key)
            AddTex(label, path)
        end
    end

    table.sort(textures, function(a, b)
        return a.name:lower() < b.name:lower()
    end)

    return textures
end

function Utils.GetSelectedBarTexturePath()
    local target = ns.db and ns.db.goalBarTexture or "Blizzard"
    for _, info in ipairs(Utils.GetAvailableBarTextures()) do
        if info.name == target then
            return info.path
        end
    end
    return "Interface\\TargetingFrame\\UI-StatusBar"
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
        frame:SetBackdropColor(1, 1, 1, alpha or 0.95)
        frame:SetBackdropBorderColor(0.85, 0.75, 0.55, 1)
    else
        frame:SetBackdrop({
            bgFile   = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            tile     = false,
            edgeSize = 1,
        })
        frame:SetBackdropColor(0.06, 0.06, 0.08, alpha or 0.92)
        frame:SetBackdropBorderColor(0.22, 0.22, 0.28, 1)
    end
end

-- =============================================================================
-- Alert Sounds
-- =============================================================================
Utils.AlertSounds = {
    { key = "COIN",      label = "Loot Coins",     id = (SOUNDKIT and SOUNDKIT.LOOT_WINDOW_COIN_SOUND) or 120 },
    { key = "PING",      label = "Map Ping",       id = (SOUNDKIT and SOUNDKIT.MAP_PING) or 3175 },
    { key = "WHISPER",   label = "Whisper Chime",  id = (SOUNDKIT and SOUNDKIT.TELL_MESSAGE) or 3081 },
    { key = "READY",     label = "Ready Check",    id = (SOUNDKIT and SOUNDKIT.READY_CHECK) or 8960 },
    { key = "RAID_WARNING", label = "Raid Warning",   id = (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959 },
    { key = "LEVEL_UP",     label = "Level Up",       id = (SOUNDKIT and SOUNDKIT.LEVELUP) or 888 },
    { key = "QUEST_DONE",   label = "Quest Complete", id = (SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_COMPLETE) or 878 },
    { key = "BELL",         label = "Auction Bell",   id = (SOUNDKIT and SOUNDKIT.AUCTION_WINDOW_OPEN) or 5274 },
    { key = "NONE",         label = "Silent",         id = nil },
}

function Utils.PlayDropAlertSound()
    if ns.db and ns.db.dropAlertMuted then return end

    local soundKey = (ns.db and ns.db.dropAlertSound) or "RAID_WARNING"
    if soundKey == "NONE" then return end

    local soundID = (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959
    for _, s in ipairs(Utils.AlertSounds) do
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
end