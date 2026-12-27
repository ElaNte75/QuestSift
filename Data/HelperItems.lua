-- Data: a helper item of a quest that you hold right now (QuestieDB "requiredSourceItems": an item
-- the quest needs that is not one of its counted objectives - e.g. "Ishamuhale": the Fresh Zhevra
-- Carcass from Zhevras lures him). User decision 2026-11-28: once you hold it
--   * the quest gets the item's use button (when it has none of its own) - Data/QuestSource.lua
--   * if the item runs out after a while (its tooltip says "Duration: 30 min"), the quest shows in a
--     "TIMED QUEST" card counting down the item's time (UI/QuestCard.lua)
--   * the quest takes the focus once (Quests/UrgentFocus.lua)
--   * the mobs that drop it show a green tick instead of the "!" (Mobs/QuestMobMarker.lua)
-- Needs QuestieDB (setting useQuestieDB); without it nothing here answers.
local ADDON, NA = ...

local HI = {}
NA.HelperItems = HI

local CACHE_TIME = 0.5

local function isSecret(v) return type(issecretvalue) == "function" and issecretvalue(v) end

-- itemID -> { bag, slot, link, icon } for everything in your bags (read at most twice a second)
local held, heldAt = {}, -1
local function scanBags()
    local now = GetTime()
    if now - heldAt < CACHE_TIME then return held end
    heldAt = now
    held = {}
    local C = C_Container
    if not (C and C.GetContainerNumSlots and C.GetContainerItemID) then return held end
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        local okN, n = pcall(C.GetContainerNumSlots, bag)
        for slot = 1, (okN and n) or 0 do
            local ok, id = pcall(C.GetContainerItemID, bag, slot)
            if ok and type(id) == "number" and not held[id] then
                local e = { bag = bag, slot = slot }
                if C.GetContainerItemLink then
                    local okL, link = pcall(C.GetContainerItemLink, bag, slot)
                    if okL and not isSecret(link) then e.link = link end
                end
                if C.GetContainerItemInfo then
                    local okI, info = pcall(C.GetContainerItemInfo, bag, slot)
                    if okI and type(info) == "table" then e.icon = info.iconFileID end
                end
                held[id] = e
            end
        end
    end
    return held
end

-- seconds the item in this bag slot has left, from its tooltip ("Duration: 29 min"), or nil
local UNITS = { sec = 1, min = 60, hour = 3600, hr = 3600, day = 86400 }
local function durationOf(bag, slot)
    if not (C_TooltipInfo and C_TooltipInfo.GetBagItem) then return nil end
    local ok, data = pcall(C_TooltipInfo.GetBagItem, bag, slot)
    if not ok or type(data) ~= "table" or not data.lines then return nil end
    for _, line in ipairs(data.lines) do
        local text = line.leftText
        if type(text) == "string" and not isSecret(text) and text:find("Duration", 1, true) then
            local n, unit = text:match("(%d+)%s*(%a+)")
            unit = unit and unit:lower()
            for key, mult in pairs(UNITS) do
                if n and unit and unit:sub(1, #key) == key then return tonumber(n) * mult end
            end
        end
    end
    return nil
end

-- when each held helper item runs out (GetTime), refined as its tooltip counts down
local expiresAt = {}

local function helperIDs(questID)
    local DB = NA.QuestieDB
    if not (DB and DB.On and DB.On()) then return nil end
    local list = DB.Quest(questID, "requiredSourceItems")
    if type(list) ~= "table" then return nil end
    local given = DB.Quest(questID, "sourceItemId")
    local objItems = {}
    local o = DB.Quest(questID, "objectives")
    if type(o) == "table" and type(o[3]) == "table" then
        for _, it in ipairs(o[3]) do if type(it) == "table" and type(it[1]) == "number" then objItems[it[1]] = true end end
    end
    local out = {}
    for _, id in ipairs(list) do
        if type(id) == "number" and id ~= given and not objItems[id] then out[#out + 1] = id end
    end
    return out
end
HI.IDs = helperIDs -- also used by Quests/HelperPickup.lua

local function usable(itemID)
    local f = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    if not f then return false end
    local ok, spell = pcall(f, itemID)
    return ok and spell ~= nil
end

-- the quest's helper item you hold now: { itemID, link, icon, usable, expiresIn } or nil
function HI.For(questID)
    local ids = questID and helperIDs(questID)
    if not ids or #ids == 0 then return nil end
    local bags = scanBags()
    for _, id in ipairs(ids) do
        local e = bags[id]
        if e then
            local left = durationOf(e.bag, e.slot)
            local now = GetTime()
            if left then
                -- the tooltip rounds down to whole minutes: keep the earliest end we have seen
                local at = now + left
                if not expiresAt[id] or at < expiresAt[id] or expiresAt[id] < now then expiresAt[id] = at end
            else
                expiresAt[id] = nil
            end
            return { itemID = id, link = e.link, icon = e.icon, usable = usable(id),
                     expiresIn = expiresAt[id] and math.max(expiresAt[id] - now, 0) or nil }
        else
            expiresAt[id] = nil
        end
    end
    return nil
end
