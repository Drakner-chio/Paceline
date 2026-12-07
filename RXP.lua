local _, ns = ...

-- Read-only access to RestedXP: which guide is loaded and which step is active.
local R = {}
ns.RXP = R

-- Sideline's mini guides: the clock keeps running in the main guide
R.DETOUR_GROUPS = { Sideline = true }

function R.Get()
    local rxp = _G.RXP
    if type(rxp) == "table" then return rxp end
    return nil
end

function R.CurrentGuide()
    local rxp = R.Get()
    local guide = rxp and rxp.currentGuide
    if type(guide) == "table" and type(guide.steps) == "table" and not guide.empty then return guide end
    return nil
end

function R.StepIndex()
    local rxp = R.Get()
    -- GetGuideProgress returns more than the step: keep only the first value
    -- (tonumber's second argument is the number base)
    local step = rxp and ns.Call(rxp.GetGuideProgress)
    step = tonumber(step)
    if not step then
        local cdata = _G.RXPCData
        step = type(cdata) == "table" and tonumber(cdata.currentStep) or nil
    end
    return step
end

-- A key that is the same in every client language when Syncline knows the
-- guide (its GuideMap id), else "group\name".
function R.SynclineId(guide)
    local api = _G.SynclineAPI
    if type(api) == "table" then
        local mine = ns.Call(api.MyGuide)
        if type(mine) == "table" and mine.id and mine.group == guide.group and mine.name == guide.name then
            return tostring(mine.id)
        end
    end
    return nil
end

function R.Raw(guide)
    return tostring(guide.group) .. "\\" .. tostring(guide.name)
end

function R.Key(guide)
    return R.SynclineId(guide) or R.Raw(guide)
end

function R.Label(guide)
    return tostring(guide.displayname or guide.name or "?")
end

-- { key, label, step, total } of the loaded guide; detour = true for a
-- Sideline mini guide; nil without RestedXP or guide.
function R.State()
    local guide = R.CurrentGuide()
    if not guide then return nil end
    if R.DETOUR_GROUPS[tostring(guide.group)] then return { detour = true } end
    local gid = R.SynclineId(guide)
    return { key = gid or R.Raw(guide), gid = gid, rxp = R.Raw(guide), label = R.Label(guide),
             step = R.StepIndex(), total = #guide.steps }
end
