-- Quests: class quests (the ones the quest log files under your class name, e.g. "Shaman").
--   * tracked by themselves once, when they come into the quest log (if you untrack one
--     afterwards, it is left alone)
--   * always in the list, whatever the filters say, and on top - above your focus too
--   * shown in a card in your class colour with a "CLASS QUEST" header (UI/QuestCard.lua), and "Class quest"
--     in your class colour in the mouse-over box (UI/QuestInfo.lua)
-- They get no arrow by themselves: the automatic focus works as before.
local ADDON, NA = ...

local CQ = {}
NA.ClassQuests = CQ

local function className()
    if type(UnitClass) ~= "function" then return nil end
    local ok, name = pcall(UnitClass, "player")
    if ok and type(name) == "string" and name ~= "" then return name end
    return nil
end

-- "ffRRGGBB" of your class colour (gold if the game doesn't say)
function CQ.ClassColorHex()
    if type(UnitClass) == "function" and type(RAID_CLASS_COLORS) == "table" then
        local ok, _, file = pcall(UnitClass, "player")
        local c = ok and file and RAID_CLASS_COLORS[file]
        if c and c.r then
            return string.format("ff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255)
        end
    end
    return "ffffd100"
end

-- { r, g, b } of your class colour (gold if the game doesn't say)
function CQ.ClassColor()
    local hex = CQ.ClassColorHex()
    return { tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255, tonumber(hex:sub(7, 8), 16) / 255 }
end

-- your class emblem as an inline picture for a text line ("" if the game doesn't say)
function CQ.IconMarkup(size)
    if type(UnitClass) ~= "function" or type(CLASS_ICON_TCOORDS) ~= "table" then return "" end
    local ok, _, file = pcall(UnitClass, "player")
    local c = ok and file and CLASS_ICON_TCOORDS[file]
    if not c then return "" end
    size = math.floor((size or 12) + 0.5)
    return string.format("|TInterface\\TargetingFrame\\UI-Classes-Circles:%d:%d:0:-1:256:256:%d:%d:%d:%d|t",
        size, size, c[1] * 256, c[2] * 256, c[3] * 256, c[4] * 256)
end

function CQ.IsClassQuest(q)
    local name = className()
    return q ~= nil and name ~= nil and q.zone == name
end

-- quest log: questID -> logIndex for every quest under your class header
local function classQuestsInLog()
    local found = {}
    local name = className()
    local QL = C_QuestLog
    if not (name and QL and QL.GetNumQuestLogEntries and QL.GetInfo) then return found end
    local header
    for i = 1, QL.GetNumQuestLogEntries() or 0 do
        local info = QL.GetInfo(i)
        if info then
            if info.isHeader then header = info.title
            elseif info.questID and header == name then found[info.questID] = i end
        end
    end
    return found
end

-- the watch list itself first (the list we show is made from it); the other way only when the
-- game has no watch list (user report 2026-11-28: "The Great Cat Spirit" counted as tracked, wasn't)
local function isWatched(questID)
    local QL = C_QuestLog
    if QL.GetNumQuestWatches and QL.GetQuestIDForQuestWatchIndex then
        for i = 1, QL.GetNumQuestWatches() or 0 do
            if QL.GetQuestIDForQuestWatchIndex(i) == questID then return true end
        end
        return false
    end
    if QL.GetQuestWatchType then
        local ok, w = pcall(QL.GetQuestWatchType, questID)
        if ok and w ~= nil then return true end
    end
    return false
end

local function watch(questID, logIndex)
    if C_QuestLog.AddQuestWatch then
        local ok = pcall(C_QuestLog.AddQuestWatch, questID)
        if ok then return end
    end
    if type(AddQuestWatch) == "function" and logIndex then pcall(AddQuestWatch, logIndex) end
end

local MAX_TRIES = 5 -- per quest and session: the game may refuse (e.g. too many tracked quests)
local tries = {}

-- track every class quest we haven't tracked before. It counts as done only once the game really
-- shows it tracked; if not, we try again at the next quest log update (a few times at most).
function CQ.Check()
    NA.db.classTracked = NA.db.classTracked or {}
    local done = NA.db.classTracked
    local inLog = classQuestsInLog()
    local added = false
    for questID, logIndex in pairs(inLog) do
        if not done[questID] then
            if not isWatched(questID) and (tries[questID] or 0) < MAX_TRIES then
                tries[questID] = (tries[questID] or 0) + 1
                watch(questID, logIndex)
            end
            if isWatched(questID) then
                done[questID] = true
                added = true
            end
        end
    end
    -- (questIDs are kept: there are only a few class quests, and forgetting one while the quest
    -- log is still loading would track again a quest you untracked yourself)
    if added and NA.Tracker then NA.Tracker.RequestRefresh() end
end

-- visible: the list after filters, sorting and FocusFirst; all: every tracked quest.
-- Class quests go on top (in the order they had), even when a filter hid them.
function CQ.Apply(visible, all)
    local top, seen = {}, {}
    for _, q in ipairs(visible) do
        if CQ.IsClassQuest(q) then top[#top + 1] = q; seen[q.questID] = true end
    end
    for _, q in ipairs(all) do
        if not seen[q.questID] and CQ.IsClassQuest(q) then top[#top + 1] = q; seen[q.questID] = true end
    end
    if #top == 0 then return visible end
    for _, q in ipairs(visible) do
        if not seen[q.questID] then top[#top + 1] = q end
    end
    return top
end

NA.OnInit(function()
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "QUEST_ACCEPTED", "QUEST_LOG_UPDATE" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    ev:SetScript("OnEvent", function() NA.SafeCall(CQ.Check) end)
    CQ.events = ev
    C_Timer.After(2, function() NA.SafeCall(CQ.Check) end) -- quest log can arrive a little after login
end)
