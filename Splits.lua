local _, ns = ...

-- The run model and the comparisons, without any game calls (tested outside
-- the game).
--
-- run = {
--   v = 1, id, char, realm, class, startLevel, level, started (date text),
--   time   = active seconds in this run,
--   xp     = XP earned,
--   open   = key of the segment the clock runs in (nil: none),
--   segs   = { { key, label, total, time, xp, step, done, marks = { [step] = seconds into the segment },
--               gid, rxp, at, doneAt }, ... },
--            gid: Syncline's guide id (same in every language), rxp: "group\name" in the
--            client's language, at/doneAt: Unix time of first entry / when done
--   levels = { [level] = run.time when reached },
--   finished = date text or nil, imported = sender name or nil,
-- }
-- A segment is one RestedXP guide. Coming back to a guide continues its
-- segment, so a guide is always one row.
local S = {}
ns.Splits = S

S.VERSION = 1

function S.NewRun(info)
    info = info or {}
    local run = {
        v = S.VERSION, id = info.id, char = info.char, realm = info.realm, class = info.class,
        startLevel = info.level, level = info.level, started = info.date,
        time = 0, xp = 0, segs = {}, levels = {},
    }
    -- levels only from level-ups: the start level was already partly played
    return run
end

function S.Seg(run, key)
    if not (run and key) then return nil end
    for i, s in ipairs(run.segs) do
        if s.key == key then return s, i end
    end
    return nil
end

function S.Open(run)
    return run and run.open and S.Seg(run, run.open) or nil
end

-- A segment counts as done once its guide was (nearly) finished when it was left.
local function finishedEnough(seg)
    if not (seg.total and seg.total > 0) then return true end
    return (seg.step or 0) >= seg.total - 1
end

function S.Leave(run, epoch)
    local s = S.Open(run)
    if s and finishedEnough(s) then
        if not s.done then s.doneAt = epoch end
        s.done = true
    end
    run.open = nil
    return s
end

-- Switches the clock to the guide `key`. Returns the segment just left (a
-- split) when that changed something.
-- extra: { gid, rxp } (optional), epoch: Unix time (optional).
function S.Enter(run, key, label, total, extra, epoch)
    if not key then return nil end
    local left
    if run.open ~= key then left = S.Leave(run, epoch) end
    local seg = S.Seg(run, key)
    if not seg then
        seg = { key = key, label = label, total = total, time = 0, xp = 0, step = 0, marks = {}, at = epoch }
        run.segs[#run.segs + 1] = seg
    end
    if extra then
        seg.gid = extra.gid or seg.gid
        seg.rxp = extra.rxp or seg.rxp
    end
    if label then seg.label = label end
    if total and total > 0 then seg.total = total end
    run.open = key
    return left
end

-- RestedXP's active step in the open guide; the first time a step is reached
-- is kept as a mark (for the ghost inside a segment).
function S.Step(run, step)
    local seg = S.Open(run)
    if not (seg and step) then return end
    if step > (seg.step or 0) then seg.step = step end
    seg.marks = seg.marks or {}
    if seg.marks[step] == nil then seg.marks[step] = seg.time end
end

function S.AddTime(run, dt)
    if not (run and dt and dt > 0) or run.finished then return end
    run.time = run.time + dt
    local seg = S.Open(run)
    if seg then seg.time = seg.time + dt end
end

function S.AddXP(run, xp)
    if not (run and xp and xp > 0) or run.finished then return end
    run.xp = run.xp + xp
    local seg = S.Open(run)
    if seg then seg.xp = seg.xp + xp end
end

function S.Level(run, level)
    if not (run and level) then return end
    if not run.level or level > run.level then run.level = level end
    if run.levels[level] == nil then run.levels[level] = run.time end
end

function S.Finish(run, date, epoch)
    S.Leave(run, epoch)
    run.finished = date or true
    run.finishedAt = epoch
end

-- XP gained between two readings of (level, xp, xpMax). One level up in
-- between is counted; more (should not happen) only from the new level.
function S.XPGain(last, now)
    if not (last and now and last.level and now.level and last.xp and now.xp) then return 0 end
    if now.level == last.level then
        return math.max(0, now.xp - last.xp)
    elseif now.level == last.level + 1 and last.max then
        return math.max(0, last.max - last.xp) + now.xp
    elseif now.level > last.level then
        return now.xp
    end
    return 0
end

function S.XPPerHour(xp, sec)
    if not (xp and sec) or sec < 60 then return nil end
    return xp / sec * 3600
end

---------------------------------------------------------------------------
-- Ghosts
---------------------------------------------------------------------------
-- A ghost is anything shaped like a run (segs with key/time/marks).

-- Best segments over `runs` (a list), skipping `exceptId`: per guide the
-- fastest finished segment. Imported runs (friends, foreverline.de) only
-- with `withImported`.
function S.BestGhost(runs, exceptId, withImported)
    local ghost = { segs = {}, best = true }
    local index = {}
    for _, run in ipairs(runs) do
        if run.id ~= exceptId and (withImported or not run.imported) then
            for _, s in ipairs(run.segs or {}) do
                if s.done and s.time and s.time > 0 then
                    local have = index[s.key]
                    if not have or s.time < have.time then
                        index[s.key] = s
                        have = s
                    end
                end
            end
        end
    end
    for key, s in pairs(index) do
        ghost.segs[#ghost.segs + 1] = { key = key, label = s.label, total = s.total, time = s.time, marks = s.marks, done = true }
    end
    return ghost
end

-- The newest other run (by id order is not enough: by `started`, then id).
function S.LastGhost(runs, exceptId)
    local best
    for _, run in ipairs(runs) do
        if run.id ~= exceptId and #(run.segs or {}) > 0 then
            if not best or tostring(run.started or "") > tostring(best.started or "") then best = run end
        end
    end
    return best
end

-- Ghost time `step` steps into segment gseg: its mark (or the nearest earlier
-- one), else linear over the guide's steps.
function S.GhostAt(gseg, step, total)
    if not gseg then return nil end
    if not step or step <= 0 then return 0 end
    if type(gseg.marks) == "table" and next(gseg.marks) then
        local at
        for s in pairs(gseg.marks) do
            if s <= step and (not at or s > at) then at = s end
        end
        if at then return math.min(gseg.marks[at], gseg.time or gseg.marks[at]) end
        return 0
    end
    total = total or gseg.total
    if total and total > 0 then return (gseg.time or 0) * math.min(1, step / total) end
    return nil
end

-- One row per segment of `run`: { key, label, time, xp, ghost, diff, cum, done, open, best }
-- diff: this segment against the ghost's; cum: summed over all shared
-- segments so far (the open one counted up to the current step).
function S.Compare(run, ghost)
    local rows, cum = {}, nil
    for _, s in ipairs(run.segs or {}) do
        local g = ghost and S.Seg(ghost, s.key) or nil
        local row = { key = s.key, label = s.label, time = s.time, xp = s.xp, done = s.done,
                      open = run.open == s.key, step = s.step, total = s.total }
        if g then
            local gt = g.time
            if row.open and not s.done then
                gt = S.GhostAt(g, s.step, s.total) or g.time
            end
            row.ghost = g.time
            row.diff = s.time - gt
            cum = (cum or 0) + row.diff
            row.cum = cum
            row.best = s.done and g.time and s.time < g.time
        end
        rows[#rows + 1] = row
    end
    return rows, cum
end

-- The live numbers for the open segment.
function S.Live(run, ghost)
    local seg = S.Open(run)
    if not seg then return nil end
    local rows, cum = S.Compare(run, ghost)
    local row
    for _, r in ipairs(rows) do if r.open then row = r end end
    return {
        label = seg.label, time = seg.time, step = seg.step, total = seg.total,
        diff = row and row.diff, cum = cum,
        ghostTime = row and row.ghost,
        xph = S.XPPerHour(seg.xp, seg.time),
        runTime = run.time, runXph = S.XPPerHour(run.xp, run.time),
    }
end

-- Time per level: { { level, time }, ... } for levels fully played in this run.
function S.LevelTimes(run)
    local out = {}
    local list = {}
    for l, t in pairs(run.levels or {}) do list[#list + 1] = { l = l, t = t } end
    table.sort(list, function(a, b) return a.l < b.l end)
    for i = 1, #list - 1 do
        if list[i + 1].l == list[i].l + 1 then
            out[#out + 1] = { level = list[i].l, time = list[i + 1].t - list[i].t }
        end
    end
    return out
end
