-- #region | Locals
local ADDON_NAME, ns = ...

ns.ADDON_NAME = ADDON_NAME
ns.AddonName = ADDON_NAME
ns.Modules = {}
ns.SlashCommands = {}
ns.L = setmetatable({}, { __index = function(_, key) return key end })

ns.Colors = {
    prefix = "|cff00ccff[FarmTracker]|r ",
    green  = "|cff00ff00",
    red    = "|cffff3333",
    yellow = "|cffffff00",
    cyan   = "|cff00ccff",
    white  = "|cffffffff",
    reset  = "|r",
}

ns.Defaults = {
    farmTimer          = false,
    timerDungeonMode   = true,
    timerVendorOnly    = false,
    timerLootOpen      = false,
    lootMinQuality     = 0,                 -- 0=All, 1=Common+, 2=Uncommon+, 3=Rare+, 4=Epic+, 5=Legendary+
    useEUIGlobalFont   = true,              -- Uses EllesmereUI's global font when EUI is installed
    timerTheme         = "forever",         -- "forever", "eui", "dark", or "classic"
    timerFont          = "Friz Quadrata TT",
    timerFontSize      = 11,                -- 6 - 72 px
    timerWindowScale   = 100,               -- 30 - 300 %
    timerBgAlpha       = 0.92,              -- 0.10 - 1.00 background opacity
    timerAutoStart     = true,
    timerLocked        = false,
    compactClickThru   = false,
    timerMinimap       = true,
    timerMinimapAngle  = 220,
    timerPos           = { point = "CENTER", x = 0, y = 120 },

    -- Pricing, Alerts & Blocklist
    ahPriceSource      = "AUTO",            -- AUTO, TSM_MIN, TSM_MARKET, TSM_HIST, AUCTIONATOR, VENDOR
    deValueMode        = "AUTO",            -- AUTO (Enchanting), ALWAYS, OFF
    finderKnownProfsOnly = false,
    dropAlertEnabled   = true,
    dropAlertMuted     = false,
    dropAlertSound     = "RAID_WARNING",    -- RAID_WARNING, LEVEL_UP, QUEST_DONE, BELL, NONE
    dropAlertThreshold = 20000,             -- 2g default
    globalBlacklist    = {},

    -- UI Element Toggles
    showTotalGold      = true,
    showXpPerHour      = true,
    showTimeToLevel    = true,
    showTotalRuns      = true,
    showRunsPerHour    = true,
    showFastestRun     = true,
    showLockoutWarning = true,
    showBagSpace       = true,
    compactMode        = false,

    -- Automation & Session Goal Bar
    autoSwitchDungeonMode = false,
    autoPauseAFK       = true,
    autoPauseCity      = true,
    autoResume         = true,
    autoResumeCombat   = false,
    showGoalBar        = true,
    sessionGoalCopper  = 1000000,           -- 100g default
    goalBarTexture     = "Blizzard",
    goalBarColorMode   = "solid",           -- "solid" or "completion"
    goalBarColor       = { r = 0.0, g = 0.72, b = 0.95 },
}
-- #endregion | Locals

-- #region | Functions
function ns:RegisterModule(name, tbl)
    self.Modules[name] = tbl
    return tbl
end

function ns:Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage(self.Colors.prefix .. tostring(msg))
end
-- #endregion | Functions
