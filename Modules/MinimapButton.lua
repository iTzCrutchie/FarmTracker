-- #region | Locals
local _, ns = ...

local mod = ns:RegisterModule("MinimapButton", {})
ns.MinimapButton = mod
local button = nil

local MINIMAP_SHAPES = {
    ["ROUND"]                 = { true,  true,  true,  true  },
    ["SQUARE"]                = { false, false, false, false },
    ["CORNER-TOPLEFT"]        = { false, false, false, true  },
    ["CORNER-TOPRIGHT"]       = { false, false, true,  false },
    ["CORNER-BOTTOMLEFT"]     = { false, true,  false, false },
    ["CORNER-BOTTOMRIGHT"]    = { true,  false, false, false },
    ["SIDE-LEFT"]             = { false, true,  false, true  },
    ["SIDE-RIGHT"]            = { true,  false, true,  false },
    ["SIDE-TOP"]              = { false, false, true,  true  },
    ["SIDE-BOTTOM"]           = { true,  true,  false, false },
    ["TRICORNER-TOPLEFT"]     = { false, true,  true,  true  },
    ["TRICORNER-TOPRIGHT"]    = { true,  false, true,  true  },
    ["TRICORNER-BOTTOMLEFT"]  = { true,  true,  false, true  },
    ["TRICORNER-BOTTOMRIGHT"] = { true,  true,  true,  false },
}
-- #endregion | Locals

-- #region | Functions
local function GetAddonIconPath()
    local tocIcon = ns.Utils.GetAddonMetadata(ns.ADDON_NAME, "IconTexture")
    if tocIcon and tocIcon ~= "" then
        return tocIcon
    end
    return "Interface\\AddOns\\" .. ns.ADDON_NAME .. "\\Media\\icon"
end

local function UpdatePosition(angle)
    if not button then return end
    local rad = math.rad(angle or 220)
    local cos, sin = math.cos(rad), math.sin(rad)

    -- Dynamically match the minimap's live size (same +5px rim offset as LibDBIcon-1.0)
    local radiusOffset = 5
    local w = (Minimap:GetWidth() / 2) + radiusOffset
    local h = (Minimap:GetHeight() / 2) + radiusOffset

    local shape = (_G.GetMinimapShape and _G.GetMinimapShape()) or "ROUND"
    local quadTable = MINIMAP_SHAPES[shape] or MINIMAP_SHAPES["ROUND"]

    local q = 1
    if cos < 0 then q = q + 1 end
    if sin > 0 then q = q + 2 end

    local x, y
    if quadTable[q] then
        x = cos * w
        y = sin * h
    else
        local diagW = math.sqrt(2 * (w ^ 2)) - 10
        local diagH = math.sqrt(2 * (h ^ 2)) - 10
        x = math.max(-w, math.min(cos * diagW, w))
        y = math.max(-h, math.min(sin * diagH, h))
    end

    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

function mod:Refresh()
    if not button then return end
    if ns.db.farmTimer and ns.db.timerMinimap then
        button:Show()
        UpdatePosition(ns.db.timerMinimapAngle)
    else
        button:Hide()
    end
end
-- #endregion | Functions

-- #region | Events
function mod:OnInit()
    if not ns.db.farmTimer then return end

    local btn = CreateFrame("Button", "FarmTrackerMinimapButton", Minimap)
    btn:SetSize(31, 31)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local overlay = btn:CreateTexture(nil, "OVERLAY")
    overlay:SetSize(53, 53)
    overlay:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    overlay:SetPoint("TOPLEFT")

    local icon = btn:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(21, 21)
    icon:SetPoint("CENTER", 0, 1)
    icon:SetTexture(GetAddonIconPath())
    icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)

    local mask = btn:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)

    btn:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            cx, cy = cx / scale, cy / scale
            local angle = math.deg(math.atan2(cy - my, cx - mx))
            ns.db.timerMinimapAngle = angle
            UpdatePosition(angle)
        end)
    end)

    btn:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)

    btn:SetScript("OnClick", function(_, mouseBtn)
        if mouseBtn == "LeftButton" then
            local trackerMod = ns.Modules["Tracker"]
            if trackerMod and trackerMod.ToggleUI then
                trackerMod:ToggleUI()
            end
        elseif mouseBtn == "RightButton" then
            local optMod = ns.Modules["Options"]
            if optMod and optMod.ToggleUI then
                optMod:ToggleUI()
            end
        end
    end)

    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("|cff00ccffFarm|r Tracker", 1, 1, 1)
        GameTooltip:AddLine("|cff00ff00Left-Click:|r Toggle Farm Tracker", 0.9, 0.9, 0.9)
        GameTooltip:AddLine("|cffffff00Right-Click:|r Open Settings", 0.9, 0.9, 0.9)
        GameTooltip:AddLine("|cffaaaaaaDrag:|r Move Icon", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)

    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    Minimap:HookScript("OnSizeChanged", function()
        if button and button:IsShown() then
            UpdatePosition(ns.db.timerMinimapAngle)
        end
    end)

    button = btn
    self:Refresh()
end
-- #endregion | Events
