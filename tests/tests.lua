local failures, passed = 0, 0

local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
    else
        failures = failures + 1
        print("FAIL " .. name .. ": " .. tostring(err))
    end
end

local function eq(a, b, msg)
    if a ~= b then error((msg or "") .. " expected " .. tostring(b) .. ", got " .. tostring(a), 2) end
end

local function near(a, b, msg)
    if type(a) ~= "number" or math.abs(a - b) > 0.001 then
        error((msg or "") .. " expected " .. tostring(b) .. ", got " .. tostring(a), 2)
    end
end

-- A fake RestedXP with one loaded guide; guide(group, name, steps) switches it.
local function fakeRXP()
    local rxp = { step = 1 }
    -- like RestedXP: more than one return value
    function rxp.GetGuideProgress() return rxp.step, 300, "x" end
    function rxp.guide(group, name, steps)
        local list = {}
        for i = 1, steps do list[i] = {} end
        rxp.currentGuide = { group = group, name = name, steps = list }
    end
    return rxp
end

local function reset()
    STUB.level, STUB.xp, STUB.xpMax, STUB.now, STUB.afk, STUB.clock = 5, 1000, 2800, 1000, false, 1700000000
    STUB.frames = {}
end

-- Fresh addon instance with optional extra globals.
local function boot(extra, keepDB)
    reset()
    local env, writes, store = MakeEnv()
    for k, v in pairs(extra or {}) do rawset(env, k, v) end
    if keepDB then
        rawset(env, "PacelineDB", keepDB.db)
        rawset(env, "PacelineCharDB", keepDB.char)
    end
    local ns = {}
    LoadAddon(ReadToc(), env, ns)
    local eventFrame = STUB.frames[#STUB.frames]
    eventFrame.scripts.OnEvent(eventFrame, "ADDON_LOADED", "Paceline")
    eventFrame.scripts.OnEvent(eventFrame, "PLAYER_ENTERING_WORLD")
    return ns, env, writes, store, eventFrame
end

local function tick(ns, sec)
    for _ = 1, sec do
        STUB.now = STUB.now + 1
        ns.Tracker.Tick(STUB.now)
    end
end

-- ---------------------------------------------------------------------------
test("only own globals are written (taint)", function()
    local _, _, writes = boot({ RXP = fakeRXP() })
    local allowed = { PacelineDB = true, PacelineCharDB = true, SLASH_PACELINE1 = true, SLASH_PACELINE2 = true,
        Paceline_OnCompartmentClick = true, Paceline_OnCompartmentEnter = true, Paceline_OnCompartmentLeave = true }
    for _, name in ipairs(writes) do
        if not allowed[name] then error("wrote global " .. name) end
    end
end)

test("time formats", function()
    local ns = boot()
    eq(ns.FormatTime(0), "0:00")
    eq(ns.FormatTime(75), "1:15")
    eq(ns.FormatTime(3725), "1:02:05")
    eq(ns.FormatDelta(42), "+0:42")
    eq(ns.FormatDelta(-75), "−1:15")
    eq(ns.FormatDelta(0.2), "±0:00")
    eq(ns.FormatNumber(25300), "25.300")
end)

test("XP gain over a level up", function()
    local ns = boot()
    local S = ns.Splits
    eq(S.XPGain({ level = 5, xp = 1000, max = 2800 }, { level = 5, xp = 1500 }), 500)
    eq(S.XPGain({ level = 5, xp = 2500, max = 2800 }, { level = 6, xp = 200 }), 500)
    eq(S.XPGain({ level = 5, xp = 1000 }, { level = 5, xp = 900 }), 0)
    eq(S.XPGain({}, { level = 5, xp = 900 }), 0)
end)

test("a new character gets a run", function()
    local ns = boot()
    local run = ns.Tracker.Run()
    assert(run, "no run")
    eq(run.char, "Drakner"); eq(run.class, "WARRIOR"); eq(run.startLevel, 5)
    eq(ns.db.runs[run.id], run)
end)

test("segments follow the loaded guide, time and XP land in the open one", function()
    local rxp = fakeRXP()
    rxp.guide("RestedXP Forever Route (H)", "01-06 Durotar", 100)
    local ns = boot({ RXP = rxp })
    tick(ns, 30)
    STUB.xp = 1600; ns.Tracker.OnXP()
    rxp.step = 99; tick(ns, 10)
    rxp.guide("RestedXP Forever Route (H)", "06-10 Durotar", 50)
    rxp.step = 1; tick(ns, 5)
    local run = ns.Tracker.Run()
    eq(#run.segs, 2)
    eq(run.segs[1].label, "01-06 Durotar")
    eq(run.segs[1].time, 40); eq(run.segs[1].xp, 600)
    eq(run.segs[1].done, true, "done")
    eq(run.segs[2].time, 5)
    eq(run.time, 45)
end)

test("detour guides (Sideline) keep the main guide's clock", function()
    local rxp = fakeRXP()
    rxp.guide("RestedXP Forever Route (H)", "01-06 Durotar", 100)
    local ns = boot({ RXP = rxp })
    tick(ns, 10)
    rxp.guide("Sideline", "Sideline 1", 8)
    tick(ns, 20)
    local run = ns.Tracker.Run()
    eq(#run.segs, 1); eq(run.segs[1].time, 30)
end)

test("pause: manual, AFK and long stalls", function()
    local rxp = fakeRXP()
    rxp.guide("G", "A", 10)
    local ns = boot({ RXP = rxp })
    tick(ns, 5)
    ns.Tracker.TogglePause(); tick(ns, 5)
    ns.Tracker.TogglePause(); tick(ns, 5)
    STUB.afk = true; tick(ns, 5); STUB.afk = false
    tick(ns, 1)
    STUB.now = STUB.now + 300; ns.Tracker.Tick(STUB.now)   -- loading screen / freeze
    eq(ns.Tracker.Run().time, 5 + 5 + 1 + 10)
end)

test("level splits and time per level", function()
    local ns = boot({ RXP = fakeRXP() })
    tick(ns, 10)
    STUB.level, STUB.xp = 6, 100; ns.Tracker.OnXP()
    tick(ns, 50)
    STUB.level, STUB.xp, STUB.xpMax = 7, 50, 4500; ns.Tracker.OnXP()
    local run = ns.Tracker.Run()
    eq(run.levels[6], 10); eq(run.levels[7], 60); eq(run.level, 7)
    local times = ns.Splits.LevelTimes(run)
    eq(#times, 1); eq(times[1].level, 6); eq(times[1].time, 50)
end)

test("max level finishes the run", function()
    local ns = boot({ RXP = fakeRXP() })
    STUB.maxLevel = 6
    STUB.level, STUB.xp = 6, 0; ns.Tracker.OnXP()
    STUB.maxLevel = 60
    local run = ns.Tracker.Run()
    assert(run.finished, "not finished")
    tick(ns, 10)
    eq(run.time, 0)
end)

test("ghost compare: per segment and summed, live by marks", function()
    local ns = boot()
    local S = ns.Splits
    local ghost = S.NewRun({ id = "g" })
    S.Enter(ghost, "a", "A", 10); S.Step(ghost, 1); S.AddTime(ghost, 50); S.Step(ghost, 5); S.AddTime(ghost, 50); S.Step(ghost, 10)
    S.Enter(ghost, "b", "B", 10); S.Step(ghost, 1); S.AddTime(ghost, 40); S.Step(ghost, 5); S.AddTime(ghost, 60); S.Step(ghost, 10)
    S.Leave(ghost)
    eq(ghost.segs[2].marks[5], 40)

    local run = S.NewRun({ id = "r" })
    S.Enter(run, "a", "A", 10); S.AddTime(run, 90); S.Step(run, 10)
    S.Enter(run, "b", "B", 10); S.Step(run, 5); S.AddTime(run, 50)
    local rows, cum = S.Compare(run, ghost)
    eq(rows[1].diff, -10)                 -- 90 vs 100
    eq(rows[2].diff, 10)                  -- 50 at step 5 vs ghost 40 there
    eq(cum, 0)
    local live = S.Live(run, ghost)
    eq(live.cum, 0); eq(live.diff, 10); eq(live.label, "B")
end)

test("ghost without marks: linear over the steps", function()
    local ns = boot()
    near(ns.Splits.GhostAt({ time = 200, total = 100 }, 25), 50)
    eq(ns.Splits.GhostAt({ time = 200, marks = { [10] = 30, [20] = 80 } }, 15), 30)
    eq(ns.Splits.GhostAt({ time = 200 }, 0), 0)
end)

test("best segments ghost skips the own run and unfinished segments", function()
    local ns = boot()
    local S = ns.Splits
    local r1 = { id = "1", segs = { { key = "a", time = 100, done = true }, { key = "b", time = 50, done = false } } }
    local r2 = { id = "2", segs = { { key = "a", time = 80, done = true }, { key = "b", time = 70, done = true } } }
    local me = { id = "3", segs = { { key = "a", time = 10, done = true } } }
    local g = S.BestGhost({ r1, r2, me }, "3")
    eq(S.Seg(g, "a").time, 80); eq(S.Seg(g, "b").time, 70)
end)

test("ghost modes in the tracker", function()
    local ns = boot({ RXP = fakeRXP() })
    local mine = ns.Tracker.Run()
    ns.db.runs.old = { id = "old", char = "Alt", started = "2026-11-01 10:00",
        segs = { { key = "x", time = 30, done = true } }, levels = {} }
    ns.db.runs.friend = { id = "friend", char = "Freund", started = "2026-10-01 10:00", imported = true,
        segs = { { key = "x", time = 20, done = true }, { key = "y", time = 5, done = true } }, levels = {} }
    local g, kind = ns.Tracker.Ghost()
    eq(kind, "best"); eq(#g.segs, 1); eq(g.segs[1].time, 30, "own runs only")
    ns.db.ghost = "top"
    g, kind = ns.Tracker.Ghost()
    eq(kind, "top"); eq(#g.segs, 2); eq(ns.Splits.Seg(g, "x").time, 20)
    ns.db.ghost = "last"
    g, kind = ns.Tracker.Ghost()
    eq(kind, "last"); eq(g.id, "old")
    ns.db.ghost = "old"
    g, kind = ns.Tracker.Ghost()
    eq(kind, "run"); eq(g.id, "old")
    ns.db.ghost = mine.id          -- never race yourself
    g, kind = ns.Tracker.Ghost()
    eq(kind, "best")
end)

test("export and import keep the run", function()
    local ns = boot()
    local S = ns.Splits
    local run = S.NewRun({ id = "r", char = "Dräk^ner", realm = "For;ever", class = "WARRIOR", level = 1, date = "2026-12-04 22:00" })
    S.Enter(run, "forever/Horde-01-12_Durotar.lua#1", "01-06 Durotar", 120)
    for i = 1, 120 do S.Step(run, i); S.AddTime(run, 3) end
    S.AddXP(run, 4000)
    S.Enter(run, "G\\B~:,%", "B ~ test", 10); S.AddTime(run, 12)
    S.Level(run, 2)
    local text = ns.Share.Export(run)
    assert(not text:find("[\r\n|]"), "bad characters")
    local back = ns.Share.Import(text)
    assert(back, "import failed")
    eq(back.char, "Dräk^ner"); eq(back.realm, "For;ever"); eq(back.time, 372); eq(back.xp, 4000)
    eq(#back.segs, 2)
    eq(back.segs[1].key, "forever/Horde-01-12_Durotar.lua#1"); eq(back.segs[1].done, true)
    eq(back.segs[2].key, "G\\B~:,%"); eq(back.segs[2].label, "B ~ test")
    eq(back.levels[2], 372)
    local n = 0
    for _ in pairs(back.segs[1].marks) do n = n + 1 end
    eq(n, 30, "marks cut down")
    eq(back.segs[1].marks[120], 357)
    eq(ns.Share.Import("nonsense"), nil)
end)

test("a second login continues the run", function()
    local rxp = fakeRXP()
    rxp.guide("G", "A", 10)
    local ns = boot({ RXP = rxp })
    tick(ns, 20)
    local saved = { db = ns.db, char = ns.char }
    local id = ns.char.run
    local ns2 = boot({ RXP = rxp }, saved)
    eq(ns2.char.run, id)
    tick(ns2, 5)
    eq(ns2.Tracker.Run().time, 25)
end)

test("new run and delete", function()
    local ns = boot({ RXP = fakeRXP() })
    local first = ns.Tracker.Run()
    STUB.clock = STUB.clock + 10
    local second = ns.Tracker.StartNew()
    assert(first.finished, "old run not finished")
    assert(first.id ~= second.id, "same id")
    eq(ns.Tracker.Delete(second.id), false)
    eq(ns.Tracker.Delete(first.id), true)
    eq(ns.db.runs[first.id], nil)
end)

test("group: payload, receiving and lines", function()
    local sent = {}
    local api = { VERSION = 1 }
    function api.Register(name, def) api.def = def; return true end
    function api.InGroup() return true end
    function api.MaxPayload() return 200 end
    function api.Send(name, payload, slot) sent[#sent + 1] = payload; return true end
    function api.MyGuide() return { id = "forever/x#1", group = "G", name = "A" } end
    function api.Changed() end
    local rxp = fakeRXP()
    rxp.guide("G", "A", 40)
    local ns = boot({ RXP = rxp, SynclineAPI = api })
    tick(ns, 3)
    ns.Group.Publish(true)
    local p = sent[#sent]
    assert(p and p:find("^s%^1%^forever/x#1%^"), "payload: " .. tostring(p))
    api.def.onMessage("Thrall-Forever", "s^1^forever/x#1^12^40^300^-45^25300^7^0^01-06 Durotar^0.1.0")
    local peers = ns.Group.Peers()
    eq(#peers, 1); eq(peers[1].name, "Thrall")
    local line = ns.Group.Line(peers[1].data)
    assert(line:find("5:00", 1, true) and line:find("−0:45", 1, true) and line:find("12/40", 1, true), line)
    eq(#api.def.rows(), 1)
    api.def.onMessage("Jaina", "s^9^x")   -- other protocol: ignored
    eq(#ns.Group.Peers(), 1)
end)

test("window and widget render without errors", function()
    local rxp = fakeRXP()
    rxp.guide("G", "A", 10)
    local ns = boot({ RXP = rxp })
    tick(ns, 5)
    ns.UI.Show("live"); ns.UI.Show("runs"); ns.UI.Show("group")
    ns.Widget.Render()
end)

test("data for the Foreverline app: account, meta, segment details", function()
    local api = { VERSION = 1 }
    function api.Register() return true end
    function api.MyGuide() return { id = "forever/x#1", group = "G", name = "A" } end
    local rxp = fakeRXP()
    rxp.guide("G", "A", 10)
    local ns = boot({ RXP = rxp, SynclineAPI = api })
    local run = ns.Tracker.Run()
    assert(type(ns.db.account) == "string" and #ns.db.account == 8, "account id")
    eq(ns.db.format, 1); eq(ns.db.locale, "deDE")
    eq(run.account, ns.db.account); eq(run.faction, "Horde"); eq(run.race, "Orc"); eq(run.game, "1.60.1")
    eq(run.startedAt, STUB.clock)
    tick(ns, 3)
    local seg = run.segs[1]
    eq(seg.key, "forever/x#1"); eq(seg.gid, "forever/x#1"); eq(seg.rxp, "G\\A"); eq(seg.at, STUB.clock)
    rxp.step = 10; tick(ns, 1)
    STUB.clock = STUB.clock + 60
    rxp.guide("G", "B", 10); tick(ns, 1)
    eq(seg.done, true); eq(seg.doneAt, STUB.clock)
    eq(run.segs[2].gid, nil); eq(run.segs[2].key, "G\\B")
end)

test("old runs get the account, imported ones don't", function()
    local db = { runs = { a = { id = "a", segs = {}, levels = {} }, b = { id = "b", imported = true, segs = {}, levels = {} } } }
    local ns = boot({ RXP = fakeRXP() }, { db = db, char = {} })
    eq(ns.db.runs.a.account, ns.db.account); eq(ns.db.runs.b.account, nil)
end)

test("private runs", function()
    local ns = boot({ RXP = fakeRXP() })
    local run = ns.Tracker.Run()
    eq(ns.Tracker.SetPrivate(run.id, true), true); eq(run.private, true)
    eq(ns.Tracker.SetPrivate(run.id, false), true); eq(run.private, nil)
    ns.db.runs.imp = { id = "imp", imported = true, segs = {}, levels = {} }
    eq(ns.Tracker.SetPrivate("imp", true), false)
end)

test("export carries faction, race, finished and locale", function()
    local ns = boot()
    local S = ns.Splits
    local run = S.NewRun({ id = "r", char = "A", level = 1 })
    run.faction, run.race = "Horde", "Troll"
    S.Enter(run, "k", "K", 5); S.AddTime(run, 10)
    S.Finish(run, "x", 5)
    local back = ns.Share.Import(ns.Share.Export(run))
    eq(back.faction, "Horde"); eq(back.race, "Troll"); eq(back.complete, true); eq(back.locale, "deDE")
    eq(run.finishedAt, 5)
    -- a string from 0.1 (11 fields) still imports
    local old = "PCL1^B^R^MAGE^1^5^100^50^2026^2:40^k~K~5~100~50~1~"
    local r2 = ns.Share.Import(old)
    assert(r2, "old format"); eq(r2.faction, nil); eq(r2.segs[1].time, 100)
end)

test("Foreverline data: loaded at login, replaced next time, ghost kept", function()
    local ns0 = boot()
    local S = ns0.Splits
    local function runText(char, t)
        local r = S.NewRun({ id = "x", char = char, level = 1, date = "2026-12-0" .. t })
        S.Enter(r, "k", "K", 5); S.AddTime(r, t * 100); S.Step(r, 5); S.Leave(r)
        return ns0.Share.Export(r)
    end
    local data = { version = 1, generated = 123, paceline = { ghosts = {
        { run = runText("Speedy", 1), board = "Durotar", rank = 1, player = "Speedy" },
        runText("Second", 2),
        "garbage",
    } } }
    local ns = boot({ RXP = fakeRXP(), ForeverlineData = data })
    local fl = {}
    for _, run in pairs(ns.db.runs) do if run.imported == "foreverline" then fl[#fl + 1] = run end end
    eq(#fl, 2)
    eq(ns.db.hubGenerated, 123)
    local speedy
    for _, r in ipairs(fl) do if r.char == "Speedy" then speedy = r end end
    eq(speedy.rank, 1); eq(speedy.board, "Durotar")
    ns.db.ghost = speedy.id
    -- next login with new data: old Foreverline runs go, the ghost follows Speedy's run
    data.paceline.ghosts = { { run = runText("Speedy", 1), board = "Durotar", rank = 2 } }
    local saved = { db = ns.db, char = ns.char }
    local ns2 = boot({ RXP = fakeRXP(), ForeverlineData = data }, saved)
    local n = 0
    for _, run in pairs(ns2.db.runs) do if run.imported == "foreverline" then n = n + 1 end end
    eq(n, 1)
    eq(ns2.db.runs[ns2.db.ghost].char, "Speedy"); eq(ns2.db.runs[ns2.db.ghost].rank, 2)
    -- Foreverline runs count only for "best incl. imported"
    local g = ns2.Tracker.Ghost()
    eq(ns2.Splits.Seg(g, "k") ~= nil, true)
    ns2.db.ghost = "best"
    g = ns2.Tracker.Ghost()
    eq(ns2.Splits.Seg(g, "k"), nil)
end)

print(string.format("%d passed, %d failed", passed, failures))
return failures
