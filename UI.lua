local _, ns = ...

-- The main window: Live (splits of the current run against the ghost),
-- Runs (all runs, pick a ghost, export/import), Group (Syncline).
local UI = {}
ns.UI = UI
UI.tab = "live"

local WIDTH, HEIGHT = 540, 470
local ROW_H = 20
local win, tabs, pages = nil, {}, {}

local function hex(c) return ns.Theme.Hex(c) end
local function colored(text, c) return "|cff" .. hex(c) .. text .. "|r" end

local function classColor(class)
    local colors = _G.RAID_CLASS_COLORS
    local c = colors and class and colors[class]
    if type(c) == "table" and c.colorStr then return "|c" .. c.colorStr end
    return "|cffffffff"
end

---------------------------------------------------------------------------
-- A scrolling list with fixed columns
-- cols: { { x, width, justify }, ... }; rows: { { cells = { ... }, onClick, selected, tip }, ... }
---------------------------------------------------------------------------
local function List(parent, cols, visible)
    local T, C = ns.Theme, ns.Theme.C
    local list = CreateFrame("Frame", nil, parent)
    list.rows, list.data, list.offset, list.visible = {}, {}, 0, visible
    for i = 1, visible do
        local r = CreateFrame("Button", nil, list)
        r:SetHeight(ROW_H)
        r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
        r:SetPoint("TOPRIGHT", 0, -(i - 1) * ROW_H)
        r.bg = T.Fill(r, "card")
        r.bg:SetAlpha(0)
        r.cells = {}
        for c, col in ipairs(cols) do
            local fs = T.Text(r, "", 12)
            fs:SetPoint("LEFT", col[1], 0)
            fs:SetWidth(col[2])
            fs:SetJustifyH(col[3] or "LEFT")
            if fs.SetWordWrap then fs:SetWordWrap(false) end
            r.cells[c] = fs
        end
        r:SetScript("OnClick", function(self) if self.item and self.item.onClick then self.item.onClick(self.item) end end)
        r:SetScript("OnEnter", function(self)
            if self.item and (self.item.onClick or self.item.tip) then self.bg:SetAlpha(1) end
            if self.item and self.item.tip then T.ShowTip(self, self.item.tip) end
        end)
        r:SetScript("OnLeave", function(self)
            self.bg:SetAlpha(self.item and self.item.selected and 1 or 0)
            T.HideTip()
        end)
        list.rows[i] = r
    end
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(self, delta)
        local max = math.max(0, #self.data - self.visible)
        self.offset = math.min(max, math.max(0, self.offset - delta * 3))
        self:Draw()
    end)
    function list:SetData(data, keepOffset)
        self.data = data or {}
        if not keepOffset then self.offset = 0 end
        self.offset = math.min(self.offset, math.max(0, #self.data - self.visible))
        self:Draw()
    end
    function list:Draw()
        for i, r in ipairs(self.rows) do
            local item = self.data[i + self.offset]
            r.item = item
            if item then
                for c, fs in ipairs(r.cells) do fs:SetText(item.cells[c] or "") end
                r.bg:SetAlpha(item.selected and 1 or 0)
                r:Show()
            else
                r:Hide()
            end
        end
    end
    return list
end

local function Header(parent, cols, labels)
    local T = ns.Theme
    local h = CreateFrame("Frame", nil, parent)
    h:SetHeight(16)
    for i, col in ipairs(cols) do
        local fs = T.Caption(h, labels[i] or "")
        fs:SetPoint("LEFT", col[1], 0)
        fs:SetWidth(col[2])
        fs:SetJustifyH(col[3] or "LEFT")
    end
    return h
end

---------------------------------------------------------------------------
-- Live
---------------------------------------------------------------------------
local LIVE_COLS = { { 10, 250, "LEFT" }, { 262, 80, "RIGHT" }, { 346, 80, "RIGHT" }, { 430, 80, "RIGHT" } }

local function ghostName()
    local L = ns.L
    local ghost, kind = ns.Tracker.Ghost()
    if kind == "best" or kind == "top" then
        return (ghost and #ghost.segs > 0) and (kind == "top" and L.GHOST_TOP or L.GHOST_BEST) or L.GHOST_NONE
    elseif kind == "last" then
        return ghost and string.format(L.GHOST_RUN, tostring(ghost.char), tostring(ghost.started or "")) or L.GHOST_NONE
    end
    return ghost and string.format(L.GHOST_RUN, tostring(ghost.char), tostring(ghost.started or "")) or L.GHOST_NONE
end

local function buildLive(page)
    local T, C, L = ns.Theme, ns.Theme.C, ns.L
    local card = T.Card(page)
    card:SetPoint("TOPLEFT", 12, -8)
    card:SetPoint("TOPRIGHT", -12, -8)
    card:SetHeight(84)
    page.guide = T.Text(card, "", 12, C.muted)
    page.guide:SetPoint("TOPLEFT", 12, -9)
    page.guide:SetWidth(330)
    if page.guide.SetWordWrap then page.guide:SetWordWrap(false) end
    page.time = T.Text(card, "0:00", 26)
    page.time:SetPoint("TOPLEFT", 12, -28)
    page.delta = T.Text(card, "", 22)
    page.delta:SetPoint("TOPRIGHT", -12, -32)
    page.delta:SetJustifyH("RIGHT")
    page.info = T.Text(card, "", 11, C.muted)
    page.info:SetPoint("BOTTOMLEFT", 12, 8)
    page.info:SetWidth(470)

    page.ghost = T.FlatButton(card, "", 170, 20)
    page.ghost:SetPoint("TOPRIGHT", -8, -6)
    page.ghost.tip = L.GHOST_TIP
    page.ghost:SetScript("OnClick", function()
        local mode = ns.Opt("ghost")
        ns.db.ghost = mode == "best" and "top" or mode == "top" and "last" or "best"
        UI.Render()
    end)

    local head = Header(page, LIVE_COLS, { L.COL_GUIDE, L.COL_TIME, L.COL_DIFF, L.COL_TOTAL })
    head:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 0, -8)
    head:SetPoint("TOPRIGHT", card, "BOTTOMRIGHT", 0, -8)
    page.list = List(page, LIVE_COLS, 12)
    page.list:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -2)
    page.list:SetPoint("TOPRIGHT", head, "BOTTOMRIGHT", 0, -2)
    page.list:SetHeight(12 * ROW_H)

    page.pause = T.FlatButton(page, L.PAUSE, 100, 24)
    page.pause:SetPoint("BOTTOMLEFT", 12, 10)
    page.pause:SetScript("OnClick", function() ns.Tracker.TogglePause(); UI.Render(); ns.Widget.Render() end)
    page.new = T.FlatButton(page, L.NEW_RUN, 170, 24)
    page.new:SetPoint("LEFT", page.pause, "RIGHT", 6, 0)
    page.new:SetScript("OnClick", function(self)
        if self.armed then
            self.armed = nil
            ns.Tracker.StartNew()
            ns.Print(L.NEW_RUN_DONE)
        else
            self.armed = true
        end
        UI.Render()
    end)
    page.widget = T.FlatButton(page, L.WIDGET, 90, 24)
    page.widget:SetPoint("BOTTOMRIGHT", -12, 10)
    page.widget.tip = L.WIDGET_TIP
    page.widget:SetScript("OnClick", function() ns.Widget.Toggle(); UI.Render() end)
end

local function renderLive(page)
    local L, C = ns.L, ns.Theme.C
    local run = ns.Tracker.Run()
    local live = ns.Tracker.Live()
    local paused, why = ns.Tracker.Paused()
    if live then
        local label = tostring(live.label or "?")
        if live.step and live.total and live.total > 0 then label = label .. "  ·  " .. string.format(L.STEP, live.step, live.total) end
        page.guide:SetText(label)
        page.time:SetText(ns.FormatTime(live.time))
        if live.cum then
            page.delta:SetText(ns.FormatDelta(live.cum))
            local c = live.cum <= 0 and C.good or C.bad
            page.delta:SetTextColor(c[1], c[2], c[3])
        else
            page.delta:SetText("")
        end
    else
        local st = ns.RXP.State()
        page.guide:SetText(not ns.RXP.Get() and L.NO_RXP or (st and st.detour) and L.DETOUR or L.NO_GUIDE)
        page.time:SetText(ns.FormatTime(run and run.time or 0))
        page.delta:SetText("")
    end
    local info = L.RUN_TIME .. " " .. ns.FormatTime(run and run.time or 0)
    local xph = run and ns.Splits.XPPerHour(run.xp, run.time)
    if xph then info = info .. "  ·  " .. ns.FormatNumber(xph) .. " " .. L.XPH end
    if live and live.xph then info = info .. "  ·  " .. L.SEGMENT .. " " .. ns.FormatNumber(live.xph) .. " " .. L.XPH end
    if paused then
        info = info .. "  ·  " .. colored(why == "afk" and L.PAUSED_AFK or why == "finished" and L.FINISHED or L.PAUSED, C.warn)
    end
    page.info:SetText(info)
    page.ghost:SetText(L.GHOST .. ": " .. ghostName())

    local items = {}
    if run then
        local rows = ns.Splits.Compare(run, (ns.Tracker.Ghost()))
        for _, r in ipairs(rows) do
            local diff, cum = "", ""
            if r.diff then diff = colored(ns.FormatDelta(r.diff), r.diff <= 0 and C.good or C.bad) end
            if r.cum then cum = colored(ns.FormatDelta(r.cum), r.cum <= 0 and C.good or C.bad) end
            if r.best then diff = colored(ns.FormatDelta(r.diff), C.warn) end
            local label = tostring(r.label or r.key)
            if r.open then label = colored("› ", C.accent) .. label end
            items[#items + 1] = {
                cells = { label, ns.FormatTime(r.time), diff, cum },
                tip = { tostring(r.label or r.key),
                    r.ghost and (L.GHOST .. ": " .. ns.FormatTime(r.ghost)) or L.GHOST_NONE,
                    (ns.FormatNumber(r.xp or 0) .. " EP") },
            }
        end
        local levels = ns.Splits.LevelTimes(run)
        if #levels > 0 then
            items[#items + 1] = { cells = { colored(ns.Theme.Upper(L.LEVELS), C.muted), "", "", "" } }
            for _, lv in ipairs(levels) do
                items[#items + 1] = { cells = { string.format("%d → %d", lv.level, lv.level + 1), ns.FormatTime(lv.time), "", "" } }
            end
        end
    end
    page.list:SetData(items, true)

    page.pause:SetText(ns.char.paused and L.RESUME or L.PAUSE)
    page.pause:SetPrimary(ns.char.paused and true or false)
    page.new:SetText(page.new.armed and L.NEW_RUN_CONFIRM or L.NEW_RUN)
    page.new:SetPrimary(page.new.armed and true or false)
    page.widget:SetPrimary(ns.Opt("widget") and true or false)
end

---------------------------------------------------------------------------
-- Runs
---------------------------------------------------------------------------
local RUN_COLS = { { 10, 190, "LEFT" }, { 204, 100, "LEFT" }, { 306, 80, "RIGHT" }, { 392, 120, "RIGHT" } }

local dialog
local function Dialog(title, text, hint, onOk)
    local T, C, L = ns.Theme, ns.Theme.C, ns.L
    if not dialog then
        dialog = T.Window(440, 130, "dialogPos", "DIALOG")
        dialog.hint = T.Text(dialog, "", 11, C.muted)
        dialog.hint:SetPoint("TOPLEFT", 12, -38)
        dialog.hint:SetWidth(416)
        dialog.box = T.Input(dialog, 416, 24)
        dialog.box:SetPoint("TOPLEFT", 12, -66)
        dialog.box:SetScript("OnEscapePressed", function() dialog:Hide() end)
        dialog.ok = T.FlatButton(dialog, L.OK, 90, 22)
        dialog.ok:SetPrimary(true)
        dialog.ok:SetPoint("BOTTOMRIGHT", -12, 10)
        dialog.ok:SetScript("OnClick", function()
            local fn = dialog.onOk
            if fn then fn(dialog.box:GetText()) else dialog:Hide() end
        end)
        dialog.box:SetScript("OnEnterPressed", function() dialog.ok:Click() end)
    end
    dialog:SetSubtitle(title)
    dialog.hint:SetText(hint)
    dialog.box:SetText(text or "")
    dialog.onOk = onOk
    dialog.ok:SetText(onOk and L.IMPORT or L.CLOSE)
    dialog:RestorePosition("CENTER", 0, 80)
    dialog:Show()
    dialog.box:SetFocus()
    if text and text ~= "" then dialog.box:HighlightText() end
end

local function buildRuns(page)
    local T, L = ns.Theme, ns.L
    local head = Header(page, RUN_COLS, { "", "", L.RUN_TIME, "" })
    head:SetPoint("TOPLEFT", 12, -10)
    head:SetPoint("TOPRIGHT", -12, -10)
    page.list = List(page, RUN_COLS, 17)
    page.list:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -2)
    page.list:SetPoint("TOPRIGHT", head, "BOTTOMRIGHT", 0, -2)
    page.list:SetHeight(17 * ROW_H)

    page.race = T.FlatButton(page, L.AS_GHOST, 120, 24)
    page.race:SetPoint("BOTTOMLEFT", 12, 10)
    page.race:SetScript("OnClick", function()
        if page.selected and page.selected ~= ns.char.run then
            ns.db.ghost = page.selected
            UI.Render()
        end
    end)
    page.export = T.FlatButton(page, L.EXPORT, 80, 24)
    page.export:SetPoint("LEFT", page.race, "RIGHT", 6, 0)
    page.export:SetScript("OnClick", function()
        local run = page.selected and ns.db.runs[page.selected]
        if run then Dialog(L.EXPORT, ns.Share.Export(run), L.EXPORT_HINT) end
    end)
    page.share = T.FlatButton(page, L.UNSHARE, 90, 24)
    page.share:SetPoint("LEFT", page.export, "RIGHT", 6, 0)
    page.share.tip = L.SHARE_TIP
    page.share:SetScript("OnClick", function()
        local run = page.selected and ns.db.runs[page.selected]
        if run and not run.imported then
            ns.Tracker.SetPrivate(run.id, not run.private)
            UI.Render()
        end
    end)
    page.delete = T.FlatButton(page, L.DELETE, 100, 24)
    page.delete:SetPoint("LEFT", page.share, "RIGHT", 6, 0)
    page.delete:SetScript("OnClick", function(self)
        local id = page.selected
        if not id then return end
        if id == ns.char.run then ns.Print(L.CANT_DELETE_CURRENT); return end
        if self.armed == id then
            self.armed = nil
            ns.Tracker.Delete(id)
            page.selected = nil
        else
            self.armed = id
        end
        UI.Render()
    end)
    page.import = T.FlatButton(page, L.IMPORT, 80, 24)
    page.import:SetPoint("BOTTOMRIGHT", -12, 10)
    page.import:SetScript("OnClick", function() UI.OpenImport() end)
end

function UI.OpenImport()
    local L = ns.L
    Dialog(L.IMPORT, "", L.IMPORT_HINT, function(text)
        local run = ns.Share.Import(text)
        if not run then ns.Print(L.IMPORT_BAD); return end
        ns.Tracker.AddImported(run)
        ns.Print(string.format(L.IMPORT_OK, tostring(run.char)))
        dialog:Hide()
        if win and win:IsShown() then UI.Render() end
    end)
end

local function renderRuns(page)
    local L, C = ns.L, ns.Theme.C
    local items = {}
    local ghostId = ns.Opt("ghost")
    for _, run in ipairs(ns.Tracker.Runs()) do
        local name = classColor(run.class) .. tostring(run.char or "?") .. "|r"
        local tag
        if run.id == ns.char.run then tag = colored(L.RUN_CURRENT, C.accent)
        elseif run.imported == ns.Hub.SOURCE then
            tag = colored(run.rank and string.format(L.RUN_RANK, run.rank, run.board or L.RUN_FOREVERLINE) or L.RUN_FOREVERLINE, C.muted)
        elseif run.imported then tag = colored(L.RUN_IMPORTED, C.muted) end
        if run.private then tag = (tag and tag .. " · " or "") .. colored(L.RUN_PRIVATE, C.muted) end
        if run.id == ghostId then tag = (tag and tag .. " · " or "") .. colored(L.GHOST, C.warn) end
        local lv = string.format(L.RUN_LEVELS, tostring(run.startLevel or "?"), tostring(run.level or "?"))
        local id = run.id
        items[#items + 1] = {
            cells = { name .. (tag and ("  " .. tag) or ""), lv, ns.FormatTime(run.time), tostring(run.started or "") },
            selected = page.selected == id,
            onClick = function() page.selected = id; page.delete.armed = nil; UI.Render() end,
            tip = { tostring(run.char or "?") .. (run.realm and run.realm ~= "" and ("-" .. run.realm) or ""),
                string.format("%d %s · %s %s", #(run.segs or {}), L.COL_GUIDE, ns.FormatNumber(run.xp or 0), L.XP) },
        }
    end
    page.list:SetData(items, true)
    local sel = page.selected and ns.db.runs[page.selected]
    page.race:SetUsable(sel and page.selected ~= ns.char.run and true or false)
    page.export:SetUsable(sel and true or false)
    page.share:SetUsable(sel and not sel.imported and true or false)
    page.share:SetText(sel and sel.private and L.SHARE or L.UNSHARE)
    page.delete:SetUsable(sel and page.selected ~= ns.char.run and true or false)
    page.delete:SetText(page.delete.armed and page.delete.armed == page.selected and L.DELETE_CONFIRM or L.DELETE)
end

---------------------------------------------------------------------------
-- Group
---------------------------------------------------------------------------
local function buildGroup(page)
    local T, C = ns.Theme, ns.Theme.C
    page.note = T.Text(page, "", 12, C.muted)
    page.note:SetPoint("TOPLEFT", 14, -12)
    page.note:SetWidth(510)
    page.list = List(page, { { 10, 500, "LEFT" } }, 18)
    page.list:SetPoint("TOPLEFT", 12, -34)
    page.list:SetPoint("TOPRIGHT", -12, -34)
    page.list:SetHeight(18 * ROW_H)
end

local function renderGroup(page)
    local L = ns.L
    local items = {}
    if not (ns.Group.HasApi() and ns.Group.Active()) then
        page.note:SetText(L.GROUP_NONE)
    else
        local peers = ns.Group.Peers()
        page.note:SetText(#peers == 0 and L.GROUP_EMPTY or "")
        for _, e in ipairs(peers) do
            items[#items + 1] = { cells = { e.name .. "  " .. ns.Group.Line(e.data) }, tip = { e.name, ns.Group.Line(e.data) } }
        end
    end
    page.list:SetData(items, true)
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local PAGES = {
    { id = "live", label = "TAB_LIVE", build = buildLive, render = renderLive },
    { id = "runs", label = "TAB_RUNS", build = buildRuns, render = renderRuns },
    { id = "group", label = "TAB_GROUP", build = buildGroup, render = renderGroup },
}

local function build()
    local T, L = ns.Theme, ns.L
    T.Apply()
    win = T.Window(WIDTH, HEIGHT, "windowPos")
    win:SetSubtitle(ns.version ~= "dev" and ns.version or nil)
    local x = 12
    for _, p in ipairs(PAGES) do
        local b = T.FlatButton(win, L[p.label], 96, 22)
        b:SetPoint("TOPLEFT", x, -36)
        b:SetScript("OnClick", function() UI.Show(p.id) end)
        tabs[p.id] = b
        x = x + 100
        local page = CreateFrame("Frame", nil, win)
        page:SetPoint("TOPLEFT", 0, -62)
        page:SetPoint("BOTTOMRIGHT", 0, 0)
        p.build(page)
        page:Hide()
        pages[p.id] = page
    end
    win:SetScript("OnHide", function()
        if pages.live then pages.live.new.armed = nil end
        if pages.runs then pages.runs.delete.armed = nil end
    end)
end

function UI.Render()
    if not (win and win:IsShown()) then return end
    for _, p in ipairs(PAGES) do
        local on = p.id == UI.tab
        pages[p.id]:SetShown(on)
        tabs[p.id]:SetPrimary(on)
        if on then p.render(pages[p.id]) end
    end
end

function UI.Show(tab)
    if not win then build() end
    if tab then UI.tab = tab end
    if not win:IsShown() then
        win:RestorePosition("CENTER", 0, 40)
        win:Show()
    end
    UI.Render()
end

function UI.Hide() if win then win:Hide() end end
function UI.IsShown() return win and win:IsShown() and true or false end
function UI.Toggle() if UI.IsShown() then UI.Hide() else UI.Show() end end

function UI.Restyle()
    ns.Theme.Apply()
    UI.Render()
    ns.Widget.Update()
end
