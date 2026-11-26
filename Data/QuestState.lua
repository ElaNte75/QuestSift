-- Data: what the game itself says about a quest, read the way the game's own quest log reads it.
-- Rule (user, 2026-11-26): the list may filter, sort and style quests, but every quest it shows
-- must say everything the game would say about it - progress, time left, failed. We never change
-- how a quest works, only how it looks.
--   * Lines   - objective lines from GetQuestLogLeaderBoard (what the quest log uses; on this
--               server C_QuestLog.GetQuestObjectives can lag behind: "8/10" while the log says 10/10)
--   * TimeLeft - seconds left on a timed quest, or nil
--   * IsFailed - the quest failed (time ran out, the escort died...)
--   * IsEscort - an escort quest (QuestieDB "party accept" flag, or the quest text says "escort")
local ADDON, NA = ...

local QS = {}
NA.QuestState = QS

local PARTY_ACCEPT = 2 -- QuestieDB questFlags: escort quests

local function isSecret(v) return type(issecretvalue) == "function" and issecretvalue(v) end

local function call(fn, ...)
    if type(fn) ~= "function" then return false end
    return pcall(fn, ...)
end

-- objective lines, or nil when the game gives none this way (the caller falls back)
function QS.Lines(logIndex)
    if not logIndex or type(GetNumQuestLeaderBoards) ~= "function" or type(GetQuestLogLeaderBoard) ~= "function" then
        return nil
    end
    local okN, n = call(GetNumQuestLeaderBoards, logIndex)
    if not okN or type(n) ~= "number" or n == 0 then return nil end
    local lines = {}
    for j = 1, n do
        local ok, text, _, finished = call(GetQuestLogLeaderBoard, j, logIndex)
        if ok and type(text) == "string" and not isSecret(text) and text ~= "" then
            lines[#lines + 1] = { text = text, finished = finished and true or false }
        end
    end
    if #lines == 0 then return nil end
    return lines
end

-- C_QuestLog.GetQuestObjectives (type, numbers...) corrected with what the quest log says: text,
-- done, and the "have/need" count. For code that needs the objective type too (hover box, arrow,
-- bag marks). Returns a table (maybe empty).
function QS.Objectives(questID, logIndex)
    local QL = C_QuestLog
    local objs = {}
    if QL and QL.GetQuestObjectives then
        local ok, r = pcall(QL.GetQuestObjectives, questID)
        if ok and type(r) == "table" then objs = r end
    end
    if not logIndex and QL and QL.GetLogIndexForQuestID then
        local ok, i = pcall(QL.GetLogIndexForQuestID, questID)
        if ok then logIndex = i end
    end
    local fromLog = QS.Lines(logIndex)
    if not fromLog then return objs end
    local out = {}
    for i, l in ipairs(fromLog) do
        local o = {}
        for k, v in pairs(objs[i] or {}) do o[k] = v end
        o.text, o.finished = l.text, l.finished
        local have, need = l.text:match("(%d+)%s*/%s*(%d+)")
        if have then o.numFulfilled, o.numRequired = tonumber(have), tonumber(need)
        elseif l.finished and o.numRequired then o.numFulfilled = o.numRequired end
        out[i] = o
    end
    return out
end

-- seconds left on a timed quest, or nil
function QS.TimeLeft(questID, logIndex)
    local QL = C_QuestLog
    if QL and QL.GetTimeAllowed then
        local ok, total, elapsed = pcall(QL.GetTimeAllowed, questID)
        if ok and type(total) == "number" and total > 0 and type(elapsed) == "number" then
            return math.max(total - elapsed, 0)
        end
    end
    -- older way: the game's list of running quest timers and the quest each belongs to
    if logIndex and type(GetQuestTimers) == "function" and type(GetQuestIndexForTimer) == "function" then
        local ok, timers = pcall(function() return { GetQuestTimers() } end)
        if ok then
            for i, left in ipairs(timers) do
                local okI, idx = pcall(GetQuestIndexForTimer, i)
                if okI and idx == logIndex and type(left) == "number" then return math.max(left, 0) end
            end
        end
    end
    return nil
end

function QS.IsFailed(questID, logIndex)
    local QL = C_QuestLog
    if QL and QL.IsFailed then
        local ok, failed = pcall(QL.IsFailed, questID)
        if ok and failed then return true end
    end
    -- older way: the quest log's "complete" value is -1 for a failed quest
    if logIndex and type(GetQuestLogTitle) == "function" then
        local ok, _, _, _, _, _, complete = pcall(GetQuestLogTitle, logIndex)
        if ok and complete == -1 then return true end
    end
    return false
end

function QS.IsEscort(questID, title, lines)
    local DB = NA.QuestieDB
    if DB and DB.On and DB.On() then
        local flags = DB.Quest(questID, "questFlags")
        if type(flags) == "number" and bit and bit.band and bit.band(flags, PARTY_ACCEPT) ~= 0 then return true end
    end
    local function says(s) return type(s) == "string" and not isSecret(s) and s:lower():find("escort", 1, true) ~= nil end
    if says(title) then return true end
    for _, l in ipairs(lines or {}) do
        if says(l.text) then return true end
    end
    return false
end

-- "4:32" / "1:02:05"
function QS.FormatTime(sec)
    sec = math.max(math.floor((sec or 0) + 0.5), 0)
    local h, m, s = math.floor(sec / 3600), math.floor(sec / 60) % 60, sec % 60
    if h > 0 then return string.format("%d:%02d:%02d", h, m, s) end
    return string.format("%d:%02d", m, s)
end
