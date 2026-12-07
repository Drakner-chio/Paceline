local _, ns = ...

-- The small split timer: guide, time in the guide, difference to the ghost,
-- run time and XP/h. Dragged with the left mouse button, its place kept.
local W = {}
ns.Widget = W

local frame, guideText, timeText, deltaText, infoText

local function build()
    local T, C = ns.Theme, ns.Theme.C
    T.Apply()
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(230, 66)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    T.Fill(f, "win")
    T.Border(f, "edge")
    local mark = f:CreateTexture(nil, "ARTWORK")
    mark:SetWidth(2)
    mark:SetPoint("TOPLEFT"); mark:SetPoint("BOTTOMLEFT")
    mark:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)
    f.mark = mark

    guideText = T.Text(f, "", 11, C.muted)
    guideText:SetPoint("TOPLEFT", 10, -7)
    guideText:SetPoint("TOPRIGHT", -10, -7)
    if guideText.SetWordWrap then guideText:SetWordWrap(false) end

    timeText = T.Text(f, "0:00", 20)
    timeText:SetPoint("TOPLEFT", 10, -22)
    deltaText = T.Text(f, "", 16)
    deltaText:SetPoint("TOPRIGHT", -10, -25)
    deltaText:SetJustifyH("RIGHT")

    infoText = T.Text(f, "", 10, C.muted)
    infoText:SetPoint("BOTTOMLEFT", 10, 6)
    infoText:SetPoint("BOTTOMRIGHT", -10, 6)

    f:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" and not ns.Opt("widgetLocked") then self:StartMoving() end
    end)
    f:SetScript("OnMouseUp", function(self, button)
        self:StopMovingOrSizing()
        local point, _, rel, x, y = self:GetPoint()
        ns.db.widgetPos = { point, rel, x, y }
        if button == "RightButton" and ns.UI then ns.UI.Toggle() end
    end)
    f:SetScript("OnEnter", function(self)
        local L = ns.L
        local _, kind = ns.Tracker.Ghost()
        local name = kind == "best" and L.GHOST_BEST or kind == "top" and L.GHOST_TOP or kind == "last" and L.GHOST_LAST or L.GHOST
        T.ShowTip(self, { "Paceline", string.format(L.GHOST_SET, name), L.MINIMAP_TIP })
    end)
    f:SetScript("OnLeave", function() T.HideTip() end)

    local p = ns.db.widgetPos
    if type(p) == "table" and p[1] then
        f:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0)
    else
        f:SetPoint("TOP", UIParent, "TOP", 0, -140)
    end
    frame = f
end

local function color(fs, c) fs:SetTextColor(c[1], c[2], c[3]) end

function W.Render()
    if not frame then return end
    local L, C = ns.L, ns.Theme.C
    local run = ns.Tracker.Run()
    local live = ns.Tracker.Live()
    local paused, why = ns.Tracker.Paused()
    frame.mark:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)
    if live then
        local label = tostring(live.label or "?")
        if live.step and live.total and live.total > 0 then
            label = label .. "  ·  " .. string.format(L.STEP, live.step, live.total)
        end
        guideText:SetText(label)
        timeText:SetText(ns.FormatTime(live.time))
        if live.cum then
            deltaText:SetText(ns.FormatDelta(live.cum))
            color(deltaText, live.cum <= 0 and C.good or C.bad)
        else
            deltaText:SetText("")
        end
    else
        local st = ns.RXP.State()
        guideText:SetText(not ns.RXP.Get() and L.NO_RXP or (st and st.detour) and L.DETOUR or L.NO_GUIDE)
        timeText:SetText(ns.FormatTime(run and run.time or 0))
        deltaText:SetText("")
    end
    local info = L.RUN_TIME .. " " .. ns.FormatTime(run and run.time or 0)
    local xph = run and ns.Splits.XPPerHour(run.xp, run.time)
    if xph then info = info .. "  ·  " .. ns.FormatNumber(xph) .. " " .. L.XPH end
    if paused then
        info = info .. "  ·  |cff" .. ns.Theme.Hex(C.warn) ..
            (why == "afk" and L.PAUSED_AFK or why == "finished" and L.FINISHED or L.PAUSED) .. "|r"
    end
    infoText:SetText(info)
end

function W.Update()
    local want = ns.Opt("widget") and true or false
    if want and not frame then build() end
    if frame then
        frame:SetShown(want)
        frame:EnableMouse(not ns.Opt("widgetLocked"))
        if want then W.Render() end
    end
end

function W.Toggle()
    ns.db.widget = not ns.db.widget
    W.Update()
end
