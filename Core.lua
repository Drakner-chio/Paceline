local ADDON, ns = ...

ns.name = ADDON
-- the packager writes the version into the TOC; "dev" for a git checkout
do
    local get = (_G.C_AddOns and _G.C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
    local ok, v = pcall(get or function() end, ADDON, "Version")
    ns.version = (ok and type(v) == "string" and not v:find("@", 1, true)) and v or "dev"
end

-- version of another addon, nil if it isn't loaded
function ns.AddonVersion(name)
    local A = _G.C_AddOns
    local loaded = A and A.IsAddOnLoaded or _G.IsAddOnLoaded
    local okL, isLoaded = pcall(loaded or function() end, name)
    if not okL or isLoaded ~= true then return nil end
    local get = (A and A.GetAddOnMetadata) or _G.GetAddOnMetadata
    local ok, v = pcall(get or function() end, name, "Version")
    if ok and type(v) == "string" and v ~= "" and not v:find("@", 1, true) then return v end
    return "?"
end

-- Secret values: game queries may return protected values. Never compare or
-- do arithmetic on them directly; only plain values pass these helpers.
local issecretvalue = _G.issecretvalue

function ns.Plain(value)
    if value == nil then return nil end
    if issecretvalue then
        local ok, secret = pcall(issecretvalue, value)
        if not ok or secret then return nil end
    end
    return value
end

function ns.Num(value)
    value = ns.Plain(value)
    if type(value) == "number" then return value end
    return nil
end

function ns.Str(value)
    value = ns.Plain(value)
    if type(value) == "string" then return value end
    return nil
end

-- Only a plain `true` counts as yes.
function ns.IsTrue(value)
    return ns.Plain(value) == true
end

local function passResults(ok, ...)
    if ok then return ... end
    return nil
end

-- Calls fn safely; returns nothing on error.
function ns.Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    return passResults(pcall(fn, ...))
end

function ns.CallMethod(obj, method, ...)
    if type(obj) ~= "table" then return nil end
    local fn = obj[method]
    if type(fn) ~= "function" then return nil end
    return passResults(pcall(fn, obj, ...))
end

function ns.FormatNumber(n)
    n = math.floor((n or 0) + 0.5)
    local s = tostring(math.abs(n))
    local sep = ns.L and ns.L.THOUSANDS or ","
    local out = s:reverse():gsub("(%d%d%d)", "%1" .. sep):reverse()
    if out:sub(1, 1) == sep then out = out:sub(2) end
    return (n < 0 and "-" or "") .. out
end

-- 75 -> "1:15", 3725 -> "1:02:05"
function ns.FormatTime(sec)
    sec = math.floor((sec or 0) + 0.5)
    if sec < 0 then sec = 0 end
    local h = math.floor(sec / 3600)
    local m = math.floor((sec % 3600) / 60)
    local s = sec % 60
    if h > 0 then return string.format("%d:%02d:%02d", h, m, s) end
    return string.format("%d:%02d", m, s)
end

-- signed difference: "+1:15" (slower) / "−0:42" (faster) / "±0:00"
function ns.FormatDelta(sec)
    if sec == nil then return "" end
    local r = math.floor(math.abs(sec) + 0.5)
    if r == 0 then return "±0:00" end
    return (sec > 0 and "+" or "−") .. ns.FormatTime(r)
end

function ns.Print(msg)
    local frame = _G.DEFAULT_CHAT_FRAME
    if frame and frame.AddMessage then
        frame:AddMessage("|cff4fc3f7Paceline|r: " .. tostring(msg))
    end
end

ns.defaults = {
    minimapButton = true,
    widget = true,           -- the small split timer
    widgetLocked = false,
    pauseAfk = true,         -- the clock stops while AFK
    ghost = "best",          -- "best" (best segments), "last" (last other run) or a run id
    announceSplits = false,  -- chat line at every split
    look = "auto",
    ownLook = false,
    share = true,            -- runs may go to foreverline.de (through the Foreverline app)
}

-- Data format of PacelineDB for the Foreverline app (docs/data-format.md).
ns.FORMAT = 1

local function randomId()
    local chars = "abcdefghijklmnopqrstuvwxyz0123456789"
    local out = {}
    for i = 1, 8 do
        local k = math.random(1, #chars)
        out[i] = chars:sub(k, k)
    end
    return table.concat(out)
end

function ns.InitDB()
    PacelineDB = type(PacelineDB) == "table" and PacelineDB or {}
    PacelineCharDB = type(PacelineCharDB) == "table" and PacelineCharDB or {}
    ns.db = PacelineDB
    ns.char = PacelineCharDB
    for k, v in pairs(ns.defaults) do
        if ns.db[k] == nil then ns.db[k] = v end
    end
    ns.db.runs = type(ns.db.runs) == "table" and ns.db.runs or {}
    -- one id per WoW account (all characters share this file): tells the
    -- Foreverline app which runs are this account's own
    if type(ns.db.account) ~= "string" or ns.db.account == "" then ns.db.account = randomId() end
    ns.db.format = ns.FORMAT
    ns.db.locale = ns.Str(ns.Call(_G.GetLocale)) or ns.db.locale
    ns.db.addonVersion = ns.version
    -- runs from before 0.2 were all made on this account
    for _, run in pairs(ns.db.runs) do
        if type(run) == "table" and not run.imported and not run.account then run.account = ns.db.account end
    end
end

function ns.Opt(key)
    if ns.db and ns.db[key] ~= nil then return ns.db[key] end
    return ns.defaults[key]
end
