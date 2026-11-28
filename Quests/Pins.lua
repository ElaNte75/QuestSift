-- Quests: several quests chosen by hand at once ("pinned"). User decision 2026-11-28:
--   * a click on a quest's round icon in our list pins it / unpins it; any number can be pinned
--   * pinned quests are on top of the list (under the class quests), the nearest first
--   * the game's focus (arrow, map area) can follow ONE quest: it follows the first pinned one, the
--     nearest - Quests/AutoFocus.lua asks Pins.First() instead of picking the nearest of all
--   * a pinned quest stays pinned until you unpin it or it leaves the quest log (turned in /
--     abandoned); kept after /reload (NA.db.pinned)
--   * the round icon of a pinned quest has the yellow ring; the one the arrow follows also glows
-- No pins = everything works as before (automatic focus, your own focus from the map / quest log).
local ADDON, NA = ...

local Pins = {}
NA.Pins = Pins

local function list()
    NA.db.pinned = NA.db.pinned or {}
    return NA.db.pinned
end

function Pins.Is(questID) return questID ~= nil and list()[questID] == true end
function Pins.Any() return next(list()) ~= nil end

local function setFocus(id)
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then pcall(C_SuperTrack.SetSuperTrackedQuestID, id or 0) end
end

-- round icon clicked
function Pins.Toggle(questID)
    if not questID then return end
    local p = list()
    if p[questID] then p[questID] = nil else p[questID] = true end
    -- your pins now lead: a focus you chose earlier (map / quest log) no longer holds the arrow
    if NA.AutoFocus and NA.AutoFocus.ClearManual then NA.AutoFocus.ClearManual() end
    -- the last pin removed: the focus goes too, as when you cleared your focus before (user report
    -- 2026-11-28: after unpinning both, one still held the focus). Automatic focus then waits until
    -- another quest becomes the closest (Quests/AutoFocus.lua: "you cleared the focus").
    if not Pins.Any() then setFocus(0) end
    if NA.Tracker then NA.Tracker.RequestRefresh() end
end

-- the pinned quests among quests, nearest first
local function pinnedOf(quests)
    local out = {}
    for _, q in ipairs(quests) do
        if Pins.Is(q.questID) then out[#out + 1] = q end
    end
    return NA.DistanceSort and NA.DistanceSort.Apply(out) or out
end

-- the pinned quest the arrow follows (the nearest), nil = no pins
function Pins.First(quests)
    return pinnedOf(quests)[1]
end

-- visible: the list after the filters; all: every quest the list may show. Pinned quests on top.
function Pins.Apply(visible, all)
    local p = list()
    if next(p) == nil then return visible end
    -- forget pins of quests no longer in the quest log
    local inLog = {}
    for _, q in ipairs(all) do inLog[q.questID] = true end
    if next(inLog) then
        for id in pairs(p) do if not inLog[id] then p[id] = nil end end
    end
    local top = pinnedOf(all)
    if #top == 0 then return visible end
    local seen = {}
    for _, q in ipairs(top) do seen[q.questID] = true end
    for _, q in ipairs(visible) do
        if not seen[q.questID] then top[#top + 1] = q end
    end
    -- automatic focus off: nobody else moves the arrow, so the pins do it here
    if NA.AutoFocus and not NA.AutoFocus.IsOn() then
        local first = top[1]
        local cur = NA.Actions and NA.Actions.GetFocusedQuestID()
        if first and cur ~= first.questID then setFocus(first.questID) end
    end
    return top
end
