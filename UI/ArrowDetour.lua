-- UI: the quest arrow (UI/Arrow.lua) first leads you to a helper item the quest needs but you
-- don't have yet (e.g. "The Sacred Flame": first the empty Etched Phial from the dryads, then the
-- moonwell where the game puts the quest's spot). Works for every quest the same way:
--   * missing helper items = Data/QuestSteps.lua QS.Missing (Questie's requiredSourceItems)
--   * where they come from = the mobs that drop it, the objects that hold it, the vendors that sell it
--     (Questie's spawn lists); the arrow points at the nearest spawn on the map you are on
--   * near the nearest spawn (arrowArriveYards): hidden - you are there
--   * the item comes from another zone only: hidden (the quest box says where: "Get ... - dropped by ...")
--   * once the item is in your bags: back to the quest's own spot as before
--   * quest ready to hand in, or nothing known about the item: no detour
local ADDON, NA = ...

local D = {}
NA.ArrowDetour = D

local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a = pcall(fn, ...)
    if ok then return a end
    return nil
end

-- add the spawn points of one mob / object to the list: { [areaID] = { {x, y}, ... } }
local function addSpawns(list, spawns)
    if type(spawns) ~= "table" then return end
    for areaID, pts in pairs(spawns) do
        if type(pts) == "table" then
            for _, p in ipairs(pts) do
                if type(p) == "table" and type(p[1]) == "number" and type(p[2]) == "number" and p[1] >= 0 then
                    list[#list + 1] = { area = areaID, x = p[1], y = p[2] }
                end
            end
        end
    end
end

local spawnCache = {} -- [itemID] = list (the database doesn't change while you play)
local function sourceSpawns(itemID)
    if spawnCache[itemID] then return spawnCache[itemID] end
    local DB = NA.QuestieDB
    local list = {}
    spawnCache[itemID] = list
    for _, k in ipairs({ "npcDrops", "vendors" }) do
        local ids = DB.Item(itemID, k)
        if type(ids) == "table" then
            for _, id in ipairs(ids) do addSpawns(list, DB.Npc(id, "spawns")) end
        end
    end
    local objs = DB.Item(itemID, "objectDrops")
    if type(objs) == "table" then
        for _, id in ipairs(objs) do addSpawns(list, DB.Object(id, "spawns")) end
    end
    return list
end

-- is Questie's zone (areaID) the map you are on? -> that map's number, or nil
local function mapHere(areaID, ctx)
    local m = NA.QuestieDB.UiMapOfArea and NA.QuestieDB.UiMapOfArea(areaID)
    if m and (m == ctx.mapID or m == ctx.zoneID) then return m end
    if not m and ctx.zoneName and NA.QuestSteps.ZoneName(areaID) == ctx.zoneName then return ctx.zoneID end
    return nil
end

-- every place the missing helper items come from, on the game's maps (for UI/MapItemSpots.lua):
-- list of { map = uiMapID, x, y (0..1), name = item name }; empty when nothing is missing
function D.Spots(questID)
    local QS = NA.QuestSteps
    local out = {}
    if not (questID and QS and QS.On() and QS.Missing) then return out end
    if call(C_QuestLog.IsComplete, questID) then return out end
    for _, itemID in ipairs(QS.Missing(questID)) do
        local name = QS.ItemName(itemID)
        for _, s in ipairs(sourceSpawns(itemID)) do
            local m = NA.QuestieDB.UiMapOfArea and NA.QuestieDB.UiMapOfArea(s.area)
            if m then out[#out + 1] = { map = m, x = s.x / 100, y = s.y / 100, name = name } end
        end
    end
    return out
end

-- the detour for this quest:
--   nil   = nothing missing (or nothing known): guide to the quest as usual
--   false = an item is missing but it isn't found on this map: show no arrow
--   { vec = {dx east, dy south}, dist, name } = lead here first
function D.Target(questID)
    local QS = NA.QuestSteps
    if not (questID and QS and QS.On() and QS.Missing and NA.MapInfo) then return nil end
    if call(C_QuestLog.IsComplete, questID) then return nil end
    local missing = QS.Missing(questID)
    if #missing == 0 then return nil end
    local ctx = NA.MapInfo.Get()
    local best, bestName, known
    for _, itemID in ipairs(missing) do
        local spawns = sourceSpawns(itemID)
        if #spawns > 0 then known = true end
        for _, s in ipairs(spawns) do
            local m = mapHere(s.area, ctx)
            if m then
                local px, py = NA.MapInfo.PlayerPos(m)
                local w, h = NA.MapInfo.WorldSize(m)
                if px and w then
                    local dx, dy = (s.x / 100 - px) * w, (s.y / 100 - py) * h
                    local d = math.sqrt(dx * dx + dy * dy)
                    if not best or d < best.dist then
                        best, bestName = { vec = { dx, dy }, dist = d }, QS.ItemName(itemID)
                    end
                end
            end
        end
    end
    if best then
        best.name = "Get " .. bestName
        return best
    end
    if known then return false end
    return nil
end
