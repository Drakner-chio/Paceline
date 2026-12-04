local ADDON, ns = ...

local L

-- Redraws whatever is visible and tells the group.
function ns.Refresh()
    ns.Widget.Render()
    if ns.UI.IsShown() then ns.UI.Render() end
    if ns.Group then ns.Group.Publish() end
end

-- One tick a second: clock, guide check, display.
local ticker = CreateFrame("Frame")
local acc = 0
local function onUpdate(_, elapsed)
    acc = acc + (elapsed or 0)
    if acc < 1 then return end
    acc = 0
    ns.Tracker.Tick()
    ns.Refresh()
end

local function onTrackerChange(what, data)
    if what == "split" or what == "run" or what == "finished" then
        if ns.Group then ns.Group.Publish(true) end
    elseif what == "pause" then
        if ns.Group then ns.Group.Publish(true) end
        ns.Refresh()
    elseif what == "level" and ns.Opt("announceSplits") then
        local run = ns.Tracker.Run()
        local times = run and ns.Splits.LevelTimes(run)
        local lastLevel = times and times[#times]
        if lastLevel then ns.Print(string.format(L.LEVEL_LINE, lastLevel.level, ns.FormatTime(lastLevel.time))) end
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then return end
        self:UnregisterEvent("ADDON_LOADED")
        ns.InitDB()
        L = ns.L
        ns.Tracker.OnChange(onTrackerChange)
        if ns.Group then ns.Group.Init() end
        ns.UpdateMinimapButton()
        ns.Options.Register()
        for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "PLAYER_FLAGS_CHANGED" }) do
            self:RegisterEvent(e)
        end
        return
    end
    if event == "PLAYER_ENTERING_WORLD" then
        if not ns.started then
            ns.Tracker.Init()
            ns.started = true
            ticker:SetScript("OnUpdate", onUpdate)
        end
        -- skins are loaded by now: take their look
        ns.UI.Restyle()
        return
    end
    if event == "PLAYER_XP_UPDATE" or event == "PLAYER_LEVEL_UP" then
        if ns.started then ns.Tracker.OnXP() end
        return
    end
    if event == "PLAYER_FLAGS_CHANGED" then ns.Refresh() end
end)

-- for bug reports: Paceline and the addons it works with
function ns.PrintVersion()
    local parts = { "Paceline " .. ns.version }
    for _, a in ipairs({ { "RXPGuides", "RestedXP" }, { "Syncline", "Syncline" }, { "Sideline", "Sideline" } }) do
        parts[#parts + 1] = a[2] .. " " .. (ns.AddonVersion(a[1]) or ("|cff9aa0aa" .. L.NOT_LOADED .. "|r"))
    end
    ns.Print(table.concat(parts, " · "))
end

SLASH_PACELINE1 = "/paceline"
SLASH_PACELINE2 = "/pcl"
SlashCmdList["PACELINE"] = function(msg)
    msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if not ns.db then return end
    local cmd = msg:match("^(%S+)")
    cmd = cmd and cmd:lower()
    if not cmd then
        ns.UI.Toggle()
    elseif cmd == "timer" or cmd == "widget" then
        ns.Widget.Toggle()
    elseif cmd == "pause" or cmd == "weiter" or cmd == "resume" then
        ns.Tracker.TogglePause()
    elseif cmd == "new" or cmd == "neu" then
        ns.UI.Show("live")
    elseif cmd == "import" then
        ns.UI.Show("runs")
        ns.UI.OpenImport()
    elseif cmd == "runs" then
        ns.UI.Show("runs")
    elseif cmd == "group" or cmd == "gruppe" then
        ns.UI.Show("group")
    elseif cmd == "minimap" then
        ns.db.minimapButton = not ns.db.minimapButton
        ns.UpdateMinimapButton()
    elseif cmd == "options" or cmd == "optionen" or cmd == "settings" or cmd == "einstellungen" then
        ns.Options.Open()
    elseif cmd == "look" then
        ns.db.look = ns.db.look == "own" and "auto" or "own"
        ns.db.ownLook = ns.db.look == "own"
        ns.UI.Restyle()
    elseif cmd == "version" or cmd == "ver" or cmd == "v" then
        ns.PrintVersion()
    else
        ns.Print(L.HELP)
    end
end
