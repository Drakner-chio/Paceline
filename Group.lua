local _, ns = ...

-- The group, through Syncline's interface (SynclineAPI). Without Syncline
-- Paceline runs alone. Message (payload after Syncline's A^2^Paceline^):
--   s^<proto>^<guide key>^<step>^<steps>^<seconds in guide>^<delta or ->^<XP/h>^<level>^<paused 0/1>^<label>^<version>
-- sent on changes (split, pause) and every SEND_EVERY seconds while the clock runs.
local Group = {}
ns.Group = Group

local PROTO = 1
local NAME = "Paceline"
local SEND_EVERY = 15

local api
local peers = {}       -- [bare name] = { key, step, total, time, cum, xph, level, paused, label, version, at }
local lastSentAt = -1000

local function Bare(name) return (tostring(name or ""):gsub("%-.*", "")) end
local function clean(s, max)
    s = tostring(s or ""):gsub("[%^|\r\n]", " ")
    if max and #s > max then s = s:sub(1, max) end
    return s
end

function Group.Api()
    local a = _G.SynclineAPI
    if type(a) == "table" and type(a.VERSION) == "number" and a.VERSION >= 1 then return a end
    return nil
end

function Group.Active() return api ~= nil and ns.Call(api.InGroup) == true end

local function int(n) return tostring(math.floor((tonumber(n) or 0) + 0.5)) end

function Group.Payload()
    local run = ns.Tracker.Run()
    local live = ns.Tracker.Live()
    local paused = ns.Tracker.Paused()
    local seg = run and ns.Splits.Open(run)
    return table.concat({ "s", PROTO,
        clean(seg and seg.key or "-", 80), int(live and live.step), int(live and live.total), int(live and live.time),
        live and live.cum and int(live.cum) or "-",
        int(live and live.xph), int(run and run.level), paused and "1" or "0",
        clean(seg and seg.label or "", 40), clean(ns.version, 16) }, "^")
end

function Group.Publish(force, t)
    if not (api and Group.Active()) then return end
    t = t or ns.Num(ns.Call(_G.GetTime)) or 0
    if not force and t - lastSentAt < SEND_EVERY then return end
    local payload = Group.Payload()
    local max = ns.Call(api.MaxPayload, NAME) or 200
    if #payload > max then payload = payload:sub(1, max) end
    if ns.Call(api.Send, NAME, payload, "s") then lastSentAt = t end
end

function Group.OnMessage(sender, payload)
    local f = {}
    for part in (tostring(payload or "") .. "^"):gmatch("(.-)%^") do f[#f + 1] = part end
    if f[1] ~= "s" or tonumber(f[2]) ~= PROTO then return end
    peers[Bare(sender)] = {
        key = f[3] ~= "-" and f[3] or nil, step = tonumber(f[4]), total = tonumber(f[5]),
        time = tonumber(f[6]), cum = tonumber(f[7]), xph = tonumber(f[8]), level = tonumber(f[9]),
        paused = f[10] == "1", label = f[11], version = f[12],
        at = ns.Num(ns.Call(_G.GetTime)) or 0,
    }
    if ns.UI and ns.UI.IsShown() then ns.UI.Render() end
    if api then ns.Call(api.Changed) end
end

function Group.Peers()
    local out = {}
    for name, p in pairs(peers) do out[#out + 1] = { name = name, data = p } end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- One line of text about a group member (for our window and Syncline's card).
function Group.Line(p)
    local L = ns.L
    local run = ns.Tracker.Run()
    local mine = run and ns.Splits.Open(run)
    local parts = {}
    local label = p.label ~= "" and p.label or (p.key or "?")
    if mine and p.key and p.key ~= mine.key then label = label .. " (" .. L.GROUP_OTHER .. ")" end
    parts[#parts + 1] = label
    if p.time then parts[#parts + 1] = ns.FormatTime(p.time) end
    if p.step and p.total and p.total > 0 then parts[#parts + 1] = string.format(L.STEP, p.step, p.total) end
    if p.cum then parts[#parts + 1] = ns.FormatDelta(p.cum) end
    if p.xph and p.xph > 0 then parts[#parts + 1] = ns.FormatNumber(p.xph) .. " " .. L.XPH end
    if p.paused then parts[#parts + 1] = L.PAUSED end
    return table.concat(parts, " · ")
end

function Group.Rows()
    local rows = {}
    for _, e in ipairs(Group.Peers()) do
        rows[#rows + 1] = { text = string.format(ns.L.GROUP_ROW, e.name, Group.Line(e.data)) }
    end
    return rows
end

function Group.DockLines()
    local live = ns.Tracker.Live()
    if not live then return {} end
    local text = "Paceline " .. ns.FormatTime(live.time)
    if live.cum then text = text .. "  " .. ns.FormatDelta(live.cum) end
    return { { text = text, onClick = function() if ns.UI then ns.UI.Toggle() end end } }
end

function Group.Init()
    api = Group.Api()
    if not api then return end
    ns.Call(api.Register, NAME, {
        title = ns.L.GROUP_CARD,
        onMessage = Group.OnMessage,
        onRequest = function() Group.Publish(true) end,
        rows = Group.Rows,
        dock = Group.DockLines,
        views = { full = true, compact = true },
        dockDefault = false,
    })
end

function Group.HasApi() return api ~= nil end

-- tests
function Group._Reset() api, peers, lastSentAt = nil, {}, -1000 end
