-- #region | Locals
local _, ns = ...

local eventFrame = CreateFrame("Frame")
-- #endregion | Locals

-- #region | Functions
function ns:RegisterSlashCommand(cmd, handler, description, aliases)
    local command = { name = cmd, handler = handler, description = description, aliases = aliases }
    self.SlashCommands[cmd] = command
    if aliases then
        for _, alias in ipairs(aliases) do
            self.SlashCommands[alias] = command
        end
    end
end

local function PrintHelp()
    local commands = {}
    for name, entry in pairs(ns.SlashCommands) do
        if name == entry.name then
            commands[#commands + 1] = name
        end
    end
    table.sort(commands)
    ns:Print(ns.L["Commands:"])
    for _, name in ipairs(commands) do
        local entry = ns.SlashCommands[name]
        local label = name == "timer" and "/ft or /ft timer" or "/ft " .. name
        local aliases = entry.aliases and " (" .. table.concat(entry.aliases, ", ") .. ")" or ""
        DEFAULT_CHAT_FRAME:AddMessage("  |cffffff00" .. label .. "|r - " .. entry.description .. aliases)
    end
end
-- #endregion | Functions

-- #region | Events
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_LOGOUT")

eventFrame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ns.ADDON_NAME then
        FarmTrackerDB = FarmTrackerDB or {}
        for k, v in pairs(ns.Defaults) do
            if FarmTrackerDB[k] == nil then
                FarmTrackerDB[k] = v
            end
        end
        ns.db = FarmTrackerDB

    elseif event == "PLAYER_LOGIN" then
        if ns.Profiles and ns.Profiles.OnInit then
            ns.Profiles:OnInit()
        end

        local hasErrors = false
        for name, module in pairs(ns.Modules) do
            if name ~= "Profiles" and module.OnInit then
                local ok, err = pcall(module.OnInit, module)
                if not ok then
                    hasErrors = true
                    ns:Print(ns.Colors.red .. "Error loading module [" .. name .. "]: " .. tostring(err) .. ns.Colors.reset)
                end
            end
        end

        if not hasErrors then
            ns:Print(ns.Colors.green .. "Loaded successfully. Type /ft help for commands." .. ns.Colors.reset)
        else
            ns:Print(ns.Colors.red .. "Loaded with errors." .. ns.Colors.reset)
        end

    elseif event == "PLAYER_LOGOUT" then
        if ns.Profiles and ns.Profiles.SyncCurrentProfileFromDB then
            ns.Profiles.SyncCurrentProfileFromDB()
        end
    end
end)
-- #endregion | Events

-- #region | Commands
SLASH_FARMTRACKER1 = "/ft"
SLASH_FARMTRACKER2 = "/farmtracker"

SlashCmdList["FARMTRACKER"] = function(msg)
    local cmd, rest = strtrim(msg or ""):match("^(%S*)%s*(.*)$")
    cmd = cmd:lower()
    if cmd == "" then cmd = "timer" end
    local command = ns.SlashCommands[cmd]
    if cmd == "help" or not command then
        PrintHelp()
        return
    end
    command.handler(rest)
end
-- #endregion | Commands
