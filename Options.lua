local _, ns = ...

-- Minimap button, the minimap's addon menu (compartment) and a page in the
-- game's settings (Esc → Options → AddOns → Paceline).
local O = {}
ns.Options = O

-- left: window · right: split timer · shift-left: pause
function ns.HandleClick(which)
    if which == "RightButton" then
        ns.Widget.Toggle()
    elseif which == "LeftButton" and ns.IsTrue(ns.Call(_G.IsShiftKeyDown)) then
        ns.Tracker.TogglePause()
        ns.Refresh()
    else
        ns.UI.Toggle()
    end
end

local function ButtonTooltip(owner)
    local L, T = ns.L, ns.Theme
    T.ShowTip(owner, { "Paceline", L.MINIMAP_TIP })
end

-- the minimap's addon menu (TOC: AddonCompartmentFunc)
function Paceline_OnCompartmentClick(_, which) ns.HandleClick(which) end
function Paceline_OnCompartmentEnter(_, owner) ButtonTooltip(owner) end
function Paceline_OnCompartmentLeave() ns.Theme.HideTip() end

---------------------------------------------------------------------------
-- Minimap button: drag it round the minimap
---------------------------------------------------------------------------
local button

local function Position()
    local minimap = _G.Minimap
    local angle = math.rad(ns.db.minimapAngle or 200)
    local radius = (minimap:GetWidth() / 2) + 10
    button:ClearAllPoints()
    button:SetPoint("CENTER", minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function BuildButton()
    local minimap = _G.Minimap
    if button or not minimap then return end
    -- a global name like Syncline's, so minimap button collectors (EllesmereUI,
    -- MinimapButtonBag, SexyMap, ...) can find and gather it
    local b = CreateFrame("Button", "PacelineMinimapButton", minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local icon = b:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(20, 20)
    icon:SetTexture(ns.Theme.LOGO)
    icon:SetPoint("TOPLEFT", 6, -5)
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetPoint("TOPLEFT")
    b:SetScript("OnClick", function(_, which) ns.HandleClick(which) end)
    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = minimap:GetCenter()
            local px, py = GetCursorPosition()
            local scale = minimap:GetEffectiveScale()
            ns.db.minimapAngle = math.deg(math.atan2(py / scale - my, px / scale - mx))
            Position()
        end)
    end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    b:SetScript("OnEnter", ButtonTooltip)
    b:SetScript("OnLeave", function() ns.Theme.HideTip() end)
    button = b
    Position()
end

function ns.UpdateMinimapButton()
    if not ns.db then return end
    if ns.db.minimapButton and not button then BuildButton() end
    if button then button:SetShown(ns.db.minimapButton and true or false) end
end
function O.MinimapButton() return button end

---------------------------------------------------------------------------
-- Settings page
---------------------------------------------------------------------------
-- a switch: name, help line, on/off button in the look
local function Switch(parent, y, label, help, key, after)
    local T, C = ns.Theme, ns.Theme.C
    local L = ns.L
    local name = T.Text(parent, label, 13)
    name:SetPoint("TOPLEFT", 16, y)
    local note = T.Text(parent, help, 11, C.muted)
    note:SetPoint("TOPLEFT", 16, y - 17)
    note:SetWidth(470)
    local b = T.FlatButton(parent, "", 64, 22)
    b:SetPoint("TOPLEFT", 500, y + 2)
    local function refresh()
        local on = ns.db[key] and true or false
        b:SetText(on and L.ON or L.OFF)
        b:SetPrimary(on)
    end
    b:SetScript("OnClick", function()
        ns.db[key] = not ns.db[key]
        refresh()
        if after then after() end
    end)
    b.Refresh = refresh
    refresh()
    return b
end

function O.Build(panel)
    local T, C, L = ns.Theme, ns.Theme.C, ns.L
    T.Apply()
    local logo = panel:CreateTexture(nil, "ARTWORK")
    logo:SetSize(40, 40)
    logo:SetPoint("TOPLEFT", 16, -12)
    logo:SetTexture(T.LOGO)
    local title = T.Text(panel, "|cff" .. T.ACCENT_HEX .. "Paceline|r  |cff9aa0aa" .. ns.version .. "|r", 20)
    title:SetPoint("LEFT", logo, "RIGHT", 10, 0)
    local note = T.Text(panel, L.SETTINGS_NOTE, 13, C.muted)
    note:SetPoint("TOPLEFT", 16, -64)
    note:SetWidth(560)
    note:SetWordWrap(true)

    local open = T.FlatButton(panel, L.OPEN_WINDOW, 150, 24)
    open:SetPrimary(true)
    open:SetPoint("TOPLEFT", 16, -100)
    open:SetScript("OnClick", function()
        if _G.SettingsPanel and _G.HideUIPanel then _G.HideUIPanel(_G.SettingsPanel) end
        ns.UI.Show()
    end)

    local switches = {}
    local y = -144
    local function add(label, help, key, after)
        switches[#switches + 1] = Switch(panel, y, label, help, key, after)
        y = y - 46
    end
    add(L.OPT_MINIMAP, L.OPT_MINIMAP_HELP, "minimapButton", ns.UpdateMinimapButton)
    add(L.OPT_WIDGET, L.OPT_WIDGET_HELP, "widget", ns.Widget.Update)
    add(L.OPT_LOCK, L.OPT_LOCK_HELP, "widgetLocked", ns.Widget.Update)
    add(L.OPT_AFK, L.OPT_AFK_HELP, "pauseAfk")
    add(L.OPT_ANNOUNCE, L.OPT_ANNOUNCE_HELP, "announceSplits")
    add(L.OPT_SHARE, L.OPT_SHARE_HELP, "share")
    add(L.OPT_OWNLOOK, L.OPT_OWNLOOK_HELP, "ownLook", function()
        ns.db.look = ns.db.ownLook and "own" or "auto"
        ns.UI.Restyle()
    end)
    O.switches = switches
end

function O.Register()
    local settings = _G.Settings
    if not (settings and settings.RegisterCanvasLayoutCategory and settings.RegisterAddOnCategory) then return end
    local panel = CreateFrame("Frame")
    local built = false
    panel:SetScript("OnShow", function(self)
        if not built then built = true; O.Build(self) end
        for _, s in ipairs(O.switches or {}) do s.Refresh() end
    end)
    local ok, category = pcall(settings.RegisterCanvasLayoutCategory, panel, "Paceline")
    if ok and category then
        pcall(settings.RegisterAddOnCategory, category)
        O.category = category
    end
end

function O.Open()
    local settings = _G.Settings
    if O.category and settings and settings.OpenToCategory then
        local id = O.category.GetID and O.category:GetID() or O.category.ID
        ns.Call(settings.OpenToCategory, id)
    end
end
