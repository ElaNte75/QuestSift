-- UI: the folded list opens by itself when a quest gets a card (UI/QuestCard.lua) - a class quest
-- you just took, a timed or escort quest that starts, a helper item that starts its clock, a quest
-- that failed. User decision 2026-11-28: in a city the list is folded (Quests/Quiet.lua), and a
-- class quest taken there was never seen, though it may need something done right there.
--   * only when the card is NEW: a quest that already had its card doesn't open the list again, so
--     a class quest you carry doesn't keep the list open in every city
--   * the quests that already have cards when you log in / reload don't count (they aren't new)
--   * folding the list by hand after that keeps it folded, until the next new card
-- UI/Tracker.lua calls CardOpen.Check with the quests the list shows.
local ADDON, NA = ...

local CO = {}
NA.CardOpen = CO

local SETTLE = 5 -- seconds after login / reload: the quest log is still arriving, nothing is new
local seen = {}  -- "questID:kind" -> true
local startedAt

-- returns true when it opened the list
-- visible: what the list shows; all: every tracked quest
function CO.Check(visible, all)
    local Card = NA.QuestCard
    if not (Card and Card.Kinds) then return false end
    startedAt = startedAt or GetTime()
    local settling = GetTime() - startedAt < SETTLE
    local isNew = false
    local tracked = {}
    for _, q in ipairs(all or {}) do tracked[q.questID] = true end
    for _, q in ipairs(visible) do
        tracked[q.questID] = true
        for kind, on in pairs(Card.Kinds(q)) do
            if on then
                local key = tostring(q.questID) .. ":" .. kind
                if not seen[key] then
                    seen[key] = true
                    if not settling then isNew = true end
                end
            end
        end
    end
    -- forget the quests you no longer track (one you drop and take again counts as new); a quest
    -- that only left the list for a while (a filter) is kept, so it doesn't open the list again
    for key in pairs(seen) do
        if not tracked[tonumber(key:match("^(-?%d+):"))] then seen[key] = nil end
    end
    if isNew and NA.db.collapsedAll then
        NA.db.collapsedAll = false
        return true
    end
    return false
end
