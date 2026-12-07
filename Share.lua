local _, ns = ...

-- A run as one line of text, to hand on as a ghost (copy & paste).
--   PCL1^char^realm^class^startLevel^level^time^xp^started^levels^segs[^faction^race^finished^locale]
--   (the last four came with 0.2; older versions ignore them, missing ones stay empty)
--   levels: "level:time,level:time"
--   segs:   seg;seg  with seg = key~label~total~time~xp~done~marks
--   marks:  "step:time,step:time" (at most MAX_MARKS, evenly picked)
-- Fields are %-escaped for % ^ ; ~ , : and line breaks / "|".
local Share = {}
ns.Share = Share

local HEAD = "PCL1"
local MAX_MARKS = 30

local function esc(s)
    s = tostring(s or "")
    return (s:gsub("[%%%^;~,:|\r\n]", function(c) return string.format("%%%02X", c:byte()) end))
end

local function unesc(s)
    return (tostring(s or ""):gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
end

local function int(n) return tostring(math.floor((tonumber(n) or 0) + 0.5)) end

local function split(s, sep)
    local out = {}
    if s == nil or s == "" then return out end
    local pos = 1
    while true do
        local a, b = s:find(sep, pos, true)
        if not a then out[#out + 1] = s:sub(pos); break end
        out[#out + 1] = s:sub(pos, a - 1)
        pos = b + 1
    end
    return out
end

local function marksText(marks)
    local steps = {}
    for step in pairs(marks or {}) do steps[#steps + 1] = step end
    table.sort(steps)
    local pick = {}
    if #steps <= MAX_MARKS then
        pick = steps
    else
        for i = 1, MAX_MARKS do
            pick[#pick + 1] = steps[math.floor((i - 1) * (#steps - 1) / (MAX_MARKS - 1)) + 1]
        end
    end
    local parts = {}
    for _, step in ipairs(pick) do parts[#parts + 1] = int(step) .. ":" .. int(marks[step]) end
    return table.concat(parts, ",")
end

function Share.Export(run)
    local levels = {}
    local ls = {}
    for l in pairs(run.levels or {}) do ls[#ls + 1] = l end
    table.sort(ls)
    for _, l in ipairs(ls) do levels[#levels + 1] = int(l) .. ":" .. int(run.levels[l]) end
    local segs = {}
    for _, s in ipairs(run.segs or {}) do
        segs[#segs + 1] = table.concat({ esc(s.key), esc(s.label), int(s.total), int(s.time), int(s.xp),
            s.done and "1" or "0", marksText(s.marks) }, "~")
    end
    return table.concat({ HEAD, esc(run.char), esc(run.realm), esc(run.class), int(run.startLevel),
        int(run.level), int(run.time), int(run.xp), esc(run.started), table.concat(levels, ","),
        table.concat(segs, ";"), esc(run.faction), esc(run.race), run.finished and "1" or "0",
        esc(run.locale or (ns.db and ns.db.locale)) }, "^")
end

local function pairsList(text)
    local out = {}
    for _, part in ipairs(split(text, ",")) do
        local a, b = part:match("^(%d+):(%d+)$")
        if a then out[tonumber(a)] = tonumber(b) end
    end
    return out
end

-- Returns a run table (marked imported) or nil, error key.
function Share.Import(text)
    text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local f = split(text, "^")
    if f[1] ~= HEAD then return nil, "format" end
    if #f < 11 then return nil, "short" end
    local run = {
        v = ns.Splits.VERSION,
        char = unesc(f[2]), realm = unesc(f[3]), class = unesc(f[4]),
        startLevel = tonumber(f[5]), level = tonumber(f[6]),
        time = tonumber(f[7]) or 0, xp = tonumber(f[8]) or 0, started = unesc(f[9]),
        levels = pairsList(f[10]), segs = {}, imported = true, finished = true,
    }
    local function opt(i) local v = f[i] and unesc(f[i]); return v ~= "" and v or nil end
    run.faction, run.race, run.locale = opt(12), opt(13), opt(15)
    run.complete = f[14] == "1" or nil
    for _, segText in ipairs(split(f[11], ";")) do
        local p = split(segText, "~")
        if #p >= 6 and p[1] ~= "" then
            run.segs[#run.segs + 1] = {
                key = unesc(p[1]), label = unesc(p[2]), total = tonumber(p[3]),
                time = tonumber(p[4]) or 0, xp = tonumber(p[5]) or 0, done = p[6] == "1",
                marks = pairsList(p[7]),
            }
        end
    end
    if #run.segs == 0 then return nil, "empty" end
    return run
end
