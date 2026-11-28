-- Quests: quests that must be done NOW get the focus by themselves - a timed quest (the clock is
-- running), an escort quest (someone is walking with you), or a quest whose helper item you just
-- got (e.g. the Fresh Zhevra Carcass for "Ishamuhale", user decision 2026-11-28). User decision 2026-11-26: such a quest
-- is not one you take and do later, the focus shows it is the one to do this moment.
--   * timed first, then escort, then helper item; not when it failed or is already done
--   * once per quest: it takes the focus when it starts; if you move the focus yourself after that,
--     your choice is kept (Quests/AutoFocus.lua treats it like a focus you chose, kept until done)
--   * only while auto focus is on (Quest list -> auto focus), like the rest of the automatic focus
local ADDON, NA = ...

local UF = {}
NA.UrgentFocus = UF

local done = {} -- questID -> true once we gave it the focus (forgotten when it is no longer urgent)

local function urgent(q)
    if q.isComplete or q.isFailed then return nil end
    if q.timeLeft then return 1 end
    if q.isEscort then return 2 end
    if q.helperItem then return 3 end -- you just got the item the quest needs (Data/HelperItems.lua)
    return nil
end

-- the quest that should take the focus now (nil = none); called by Quests/AutoFocus.lua
function UF.Pick(quests)
    local best, bestRank
    local still = {}
    for _, q in ipairs(quests) do
        local rank = urgent(q)
        if rank then
            still[q.questID] = true
            if not done[q.questID] and (not bestRank or rank < bestRank) then best, bestRank = q, rank end
        end
    end
    for id in pairs(done) do if not still[id] then done[id] = nil end end
    if best then
        done[best.questID] = true
        return best.questID
    end
    return nil
end
