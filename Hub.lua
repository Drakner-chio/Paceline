local _, ns = ...

-- Runs from foreverline.de. WoW addons can't go online: the Foreverline app
-- writes an addon folder "ForeverlineData" with one Lua file, and Paceline
-- reads it at login (like Raider.io). Shape (docs/data-format.md):
--   ForeverlineData = { version = 1, generated = <Unix time>,
--     paceline = { ghosts = { { run = "PCL1^…", board = "…", rank = 1, player = "…" }, … } } }
-- Every login replaces the Foreverline runs from before, so they stay current.
local Hub = {}
ns.Hub = Hub

Hub.SOURCE = "foreverline"

function Hub.Data()
    local data = _G.ForeverlineData
    if type(data) ~= "table" or type(data.paceline) ~= "table" then return nil end
    if type(data.paceline.ghosts) ~= "table" then return nil end
    return data
end

function Hub.Load()
    local data = Hub.Data()
    if not data then return 0 end
    local runs = ns.db.runs
    local ghostWas = runs[ns.Opt("ghost")]
    local ghostKey = ghostWas and ghostWas.imported == Hub.SOURCE and (tostring(ghostWas.char) .. "|" .. tostring(ghostWas.started))
    for id, run in pairs(runs) do
        if type(run) == "table" and run.imported == Hub.SOURCE then runs[id] = nil end
    end
    local n = 0
    for _, entry in ipairs(data.paceline.ghosts) do
        local text = type(entry) == "table" and entry.run or entry
        local run = type(text) == "string" and ns.Share.Import(text)
        if run then
            if type(entry) == "table" then
                run.board = type(entry.board) == "string" and entry.board or nil
                run.rank = tonumber(entry.rank)
                run.player = type(entry.player) == "string" and entry.player or nil
            end
            ns.Tracker.AddImported(run, Hub.SOURCE, "fl" .. (n + 1))
            n = n + 1
            if ghostKey and ghostKey == tostring(run.char) .. "|" .. tostring(run.started) then ns.db.ghost = run.id end
        end
    end
    if ghostWas and ghostWas.imported == Hub.SOURCE and not runs[ns.db.ghost] then ns.db.ghost = "top" end
    ns.db.hubGenerated = tonumber(data.generated)
    return n
end
