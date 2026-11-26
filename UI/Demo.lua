-- UI: demo of the special quest cards (UI/QuestCard.lua), to see how they look without such a quest.
-- "/qs demo" puts four made-up quests on top of the list, "/qs demo" again (or /reload) takes them away:
--   a class quest with a timer, a timed quest in its last minute (it fails at 0, with the sound),
--   an escort quest, a failed escort quest.
-- They are not real quests: clicking them does nothing, auto focus never picks them, nothing is saved.
local ADDON, NA = ...

local Demo = {}
NA.Demo = Demo

local on, startedAt = false, 0

function Demo.IsOn() return on end

function Demo.Toggle()
    on = not on
    startedAt = GetTime()
    -- the list may be folded (in a city, flying, dead, or by hand): open it so the demo can be seen
    if on and NA.db then NA.db.collapsedAll = false end
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cffffd100QuestSift:|r demo " .. (on and "on (type /qs demo again to hide it)" or "off"))
    end
    if NA.Tracker and NA.Tracker.RequestRefresh then NA.Tracker.RequestRefresh() end
end

-- made-up quest IDs are below zero (the real ones never are)
function Demo.IsDemo(questID) return type(questID) == "number" and questID < 0 end

local function className()
    local ok, name = pcall(UnitClass, "player")
    return ok and name or nil
end

local FAILED_LINE = { text = "Failed - abandon it and take it again", plain = true, failed = true }

-- a timed quest: the time left counts down from when the demo was turned on; at 0 it fails
local function timed(q, limit)
    local left = limit - (GetTime() - startedAt)
    q.isTimed = true
    if left > 0 then
        q.timeLeft = left
    else
        q.isFailed = true
        table.insert(q.lines, 1, FAILED_LINE)
    end
    return q
end

-- the made-up quests
local function quests()
    return {
        timed({ questID = -1, title = "Trial of the Lake (demo)", level = 14, zone = className(),
          lines = { { text = "Complete the Trial of the Lake." } } }, 300),
        timed({ questID = -2, title = "Against the Clock (demo)", level = 12,
          lines = { { text = "3/5 Hidden Crates found" } } }, 50),
        { questID = -3, title = "Protect the Caravan (demo)", level = 13, isEscort = true,
          lines = { { text = "Escort the caravan safely to the Crossroads." } } },
        { questID = -4, title = "Lost Wanderer (demo)", level = 11, isEscort = true, isFailed = true,
          lines = { FAILED_LINE, { text = "Escort the wanderer back to camp." } } },
    }
end

-- UI/Tracker.lua: the list as it will be drawn -> the demo quests on top of it
function Demo.Apply(visible)
    if not on then return visible end
    local out = quests()
    for _, q in ipairs(visible) do out[#out + 1] = q end
    return out
end
