-- Mobs: how the quest mark on a mob looks (Mobs/QuestMobMarker.lua draws it).
--   * colour by the mob's difficulty for you (mobColors): the game's colours, or your own level limits
--     (mobColorsCustom + mobColorRed / Orange / Green / Grey), separate from the quest colours.
--     "??" mobs (far above you) are always red.
--   * progress next to the mark (mobProgress): e.g. 3/10 - what the quest still needs from this mob.
local ADDON, NA = ...

local ML = {}
NA.MobLook = ML

ML.LIMITS = {
    red = { min = 1, max = 10, default = 4 },
    orange = { min = 1, max = 10, default = 2 },
    green = { min = 1, max = 10, default = 3 },
    grey = { min = 1, max = 15, default = 7 },
}
local KEYS = { red = "mobColorRed", orange = "mobColorOrange", green = "mobColorGreen", grey = "mobColorGrey" }

function ML.ColorsOn() return NA.db.mobColors ~= false end
function ML.CustomOn() return NA.db.mobColorsCustom == true end
function ML.ProgressOn() return NA.db.mobProgress ~= false end

function ML.Limit(which)
    local l = ML.LIMITS[which]
    local v = tonumber(NA.db[KEYS[which]]) or l.default
    return math.min(math.max(v, l.min), l.max)
end
function ML.SetLimit(which, v) NA.db[KEYS[which]] = v end

-- {r, g, b} for the mark, or nil = the mark's own yellow
function ML.ColorFor(unit)
    if not ML.ColorsOn() then return nil end
    local QC = NA.QuestColor
    if not QC then return nil end
    local ok, level = pcall(UnitLevel, unit)
    if not ok or type(level) ~= "number" then return nil end
    if level <= 0 then return QC.COLORS.red end -- "??": far above you
    local me = QC.PlayerLevel()
    if not me then return nil end
    local diff = level - me
    if ML.CustomOn() then return QC.CustomColor(diff, ML.Limit) end
    -- the classic rules, like the level number on the game's nameplates (yellow from 2 levels below
    -- you; 3 below = green). The game's colour functions here keep 3 below yellow - checked in game.
    return QC.GameColor(level, diff, false)
end

-- "3/10" for the first objective this mob still counts for, or nil
-- tooltipQuests: { title, progress } from the mob's tooltip (Mobs/QuestMobMarker.lua)
-- A mob that counts for several quests shows the numbers of ONE of them (user decision 2026-12-06):
-- the focused quest, else the one highest in our list, else the tooltip's order.
local function byPriority(titles)
    local T = NA.Tracker
    local all = T and T.allQuests or {}
    local focusTitle
    local A = NA.Actions
    local fid = A and A.GetFocusedQuestID and A.GetFocusedQuestID()
    if fid then
        for _, q in ipairs(all) do
            if q.questID == fid then focusTitle = q.title; break end
        end
    end
    local order = T and T.visibleOrder or {}
    local list = {}
    for i, t in ipairs(titles or {}) do
        local rank = (t == focusTitle) and 0 or (order[t] or (1000 + i))
        list[#list + 1] = { title = t, rank = rank, i = i }
    end
    table.sort(list, function(x, y)
        if x.rank ~= y.rank then return x.rank < y.rank end
        return x.i < y.i
    end)
    return list
end

-- "3/10" of one quest this mob still counts for (by byPriority), or nil
local function fromLines(q, name)
    if not (q and name) or q.isComplete then return nil end
    for _, line in ipairs(q.lines or {}) do
        if not line.finished and line.text and line.text:lower():find(name, 1, true) then
            local a, b = line.text:match("(%d+)%s*/%s*(%d+)")
            if a then return a .. "/" .. b end
        end
    end
    return nil
end

function ML.ProgressFor(unit, tooltipQuests, titles)
    if not ML.ProgressOn() then return nil end
    local fromTip = {}
    for _, t in ipairs(tooltipQuests or {}) do
        if t.progress and not fromTip[t.title] then fromTip[t.title] = t.progress end
    end
    local all = NA.Tracker and NA.Tracker.allQuests or {}
    local byTitle = {}
    for _, q in ipairs(all) do byTitle[q.title] = byTitle[q.title] or q end
    local name = UnitName(unit)
    name = name and name:lower()
    -- the quest in front first: its tooltip numbers, or - with no numbers in the tooltip - its
    -- objective that names this mob; nothing for it = the next quest
    for _, e in ipairs(byPriority(titles)) do
        local p = fromTip[e.title] or fromLines(byTitle[e.title], name)
        if p then return p end
    end
    return nil
end
