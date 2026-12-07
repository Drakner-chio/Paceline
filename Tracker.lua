local _, ns = ...

-- Runs the clock: one run per character, kept in PacelineDB.runs (so other
-- characters can race it as a ghost). Called once a second (Main.lua).
local Tracker = {}
ns.Tracker = Tracker

local S = ns.Splits
local MAX_STEP = 10      -- seconds counted at most per tick (loading screens, stalls)

local last = {}          -- last XP reading { level, xp, max }
local lastTick
local listeners = {}

function Tracker.OnChange(fn) listeners[#listeners + 1] = fn end
local function changed(what, data)
    for _, fn in ipairs(listeners) do ns.Call(fn, what, data) end
end

local function readXP()
    return {
        level = ns.Num(ns.Call(_G.UnitLevel, "player")),
        xp = ns.Num(ns.Call(_G.UnitXP, "player")),
        max = ns.Num(ns.Call(_G.UnitXPMax, "player")),
    }
end

local function now() return ns.Num(ns.Call(_G.GetTime)) or 0 end
local function epoch() return ns.Num(ns.Call(_G.time)) end

local function today()
    local d = ns.Call(_G.date, "%Y-%m-%d %H:%M")
    return type(d) == "string" and d or "?"
end

local function me()
    local name = ns.Str(ns.Call(_G.UnitName, "player")) or "?"
    local realm = ns.Str(ns.Call(_G.GetRealmName)) or ""
    local _, class = ns.Call(_G.UnitClass, "player")
    return name, realm, ns.Str(class)
end

-- faction and race as English tokens ("Horde", "Orc"), the game build
local function meta()
    local faction = ns.Str((ns.Call(_G.UnitFactionGroup, "player")))
    local _, race = ns.Call(_G.UnitRace, "player")
    local build = ns.Str((ns.Call(_G.GetBuildInfo)))
    return faction, ns.Str(race), build
end

---------------------------------------------------------------------------
-- runs
---------------------------------------------------------------------------
function Tracker.Runs()
    local list = {}
    for _, run in pairs(ns.db.runs) do list[#list + 1] = run end
    table.sort(list, function(a, b) return tostring(a.started or "") > tostring(b.started or "") end)
    return list
end

function Tracker.Run()
    local id = ns.char.run
    return id and ns.db.runs[id] or nil
end

local function newId(name, realm)
    local t = ns.Num(ns.Call(_G.time)) or math.floor(now())
    local id = name .. "-" .. realm .. "-" .. t
    local n = 1
    while ns.db.runs[id] do n = n + 1; id = name .. "-" .. realm .. "-" .. t .. "-" .. n end
    return id
end

function Tracker.StartNew()
    local old = Tracker.Run()
    if old and not old.finished then S.Finish(old, today(), epoch()) end
    local name, realm, class = me()
    local x = readXP()
    local run = S.NewRun({ id = newId(name, realm), char = name, realm = realm, class = class,
                           level = x.level, date = today() })
    run.account = ns.db.account
    run.faction, run.race, run.game = meta()
    run.addon = ns.version
    run.startedAt = epoch()
    ns.db.runs[run.id] = run
    ns.char.run = run.id
    ns.char.paused = nil
    last = x
    Tracker.CheckGuide()
    changed("run", run)
    return run
end

function Tracker.Delete(id)
    if not id or id == ns.char.run then return false end
    ns.db.runs[id] = nil
    if ns.db.ghost == id then ns.db.ghost = "best" end
    changed("runs")
    return true
end

-- Keep a run out of foreverline.de (or let it go there again).
function Tracker.SetPrivate(id, private)
    local run = id and ns.db.runs[id]
    if not run or run.imported then return false end
    run.private = private and true or nil
    changed("runs")
    return true
end

function Tracker.AddImported(run, from, prefix)
    local id = (prefix or "import") .. "-" .. tostring(run.char or "?") .. "-" .. (epoch() or 0)
    while ns.db.runs[id] do id = id .. "x" end
    run.id = id
    run.imported = from or true
    ns.db.runs[id] = run
    changed("runs")
    return run
end

---------------------------------------------------------------------------
-- ghost
---------------------------------------------------------------------------
function Tracker.Ghost()
    local run = Tracker.Run()
    local mode = ns.Opt("ghost")
    local exceptId = run and run.id
    if mode == "last" then return S.LastGhost(Tracker.Runs(), exceptId), "last" end
    if mode == "top" then return S.BestGhost(Tracker.Runs(), exceptId, true), "top" end
    if mode ~= "best" and ns.db.runs[mode] and mode ~= exceptId then return ns.db.runs[mode], "run" end
    return S.BestGhost(Tracker.Runs(), exceptId), "best"
end

function Tracker.Live()
    local run = Tracker.Run()
    if not run then return nil end
    return S.Live(run, (Tracker.Ghost()))
end

---------------------------------------------------------------------------
-- clock
---------------------------------------------------------------------------
function Tracker.Paused()
    local run = Tracker.Run()
    if not run or run.finished then return true, "finished" end
    if ns.char.paused then return true, "manual" end
    if ns.Opt("pauseAfk") and ns.IsTrue(ns.Call(_G.UnitIsAFK, "player")) then return true, "afk" end
    return false
end

function Tracker.TogglePause()
    ns.char.paused = not ns.char.paused or nil
    lastTick = now()
    changed("pause")
end

-- the loaded guide: switch segments (a split when one is left)
function Tracker.CheckGuide()
    local run = Tracker.Run()
    if not run or run.finished then return end
    local st = ns.RXP.State()
    if not st or st.detour then return end
    local left = S.Enter(run, st.key, st.label, st.total, { gid = st.gid, rxp = st.rxp }, epoch())
    S.Step(run, st.step)
    if left then
        changed("split", left)
        if ns.Opt("announceSplits") and ns.L then
            ns.Print(string.format(ns.L.SPLIT_LINE, tostring(left.label or "?"), ns.FormatTime(left.time)))
        end
    end
end

function Tracker.Tick(t)
    t = t or now()
    local run = Tracker.Run()
    if not run then return end
    local dt = lastTick and (t - lastTick) or 0
    lastTick = t
    -- a broken guide check must not stop the clock; the error is still reported
    local ok, err = pcall(Tracker.CheckGuide)
    if not ok then
        local handler = _G.geterrorhandler and _G.geterrorhandler()
        if handler then pcall(handler, err) end
    end
    if not Tracker.Paused() and dt > 0 then S.AddTime(run, math.min(dt, MAX_STEP)) end
end

-- PLAYER_XP_UPDATE / PLAYER_LEVEL_UP
function Tracker.OnXP()
    local run = Tracker.Run()
    local x = readXP()
    if not (run and x.level and x.xp) then return end
    if not run.finished then
        S.AddXP(run, S.XPGain(last, x))
        if last.level and x.level > last.level then
            for l = last.level + 1, x.level do S.Level(run, l) end
            changed("level", x.level)
        end
        local maxLevel = ns.Num(ns.Call(_G.GetMaxPlayerLevel))
        if maxLevel and x.level >= maxLevel then
            S.Finish(run, today(), epoch())
            changed("finished", run)
        end
    end
    last = x
end

-- after login: our run, or a new one for a new character
function Tracker.Init()
    last = readXP()
    lastTick = now()
    local run = Tracker.Run()
    if not run then run = Tracker.StartNew() end
    run.level = math.max(run.level or 0, last.level or 0)
    if not run.faction then run.faction, run.race, run.game = meta() end
    if ns.Hub then ns.Hub.Load() end
    return run
end

-- tests
function Tracker._Reset() last, lastTick, listeners = {}, nil, {} end
