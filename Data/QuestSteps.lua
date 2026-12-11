-- Data: "step by step" for a quest, in a few words, from Questie's database (Data/QuestieDBLink.lua).
-- Shown in the quest box and the "i" window (UI/QuestInfo.lua):
--   before the objectives: the item the quest giver handed you (keep it), helper items the quest
--     needs but doesn't count (e.g. Frostmaw: get a Fresh Carcass from Feral Mountain Lions)
--   under each objective: where it is (which mobs drop the item, in which zone)
--   after: special steps the database has text for ("Use ... to lure ..."), and who to hand it in to
-- The database doesn't know the order of the steps: helper items first, then the objectives, then
-- the hand-in - the usual order. Setting: questSteps (on); needs QuestieDB.
local ADDON, NA = ...

local QS = {}
NA.QuestSteps = QS

local MAX_NAMES = 3

function QS.On()
    return NA.QuestieDB ~= nil and NA.QuestieDB.On() and NA.db.questSteps ~= false
end

local function Q(id, k) return NA.QuestieDB.Quest(id, k) end
local function I(id, k) return NA.QuestieDB.Item(id, k) end
local function N(id, k) return NA.QuestieDB.Npc(id, k) end
local function O(id, k) return NA.QuestieDB.Object(id, k) end

local function public(v)
    if type(issecretvalue) == "function" and issecretvalue(v) then return nil end
    return v
end

function QS.ZoneName(areaID)
    if type(areaID) ~= "number" or not (C_Map and C_Map.GetAreaInfo) then return nil end
    local ok, name = pcall(C_Map.GetAreaInfo, areaID)
    name = ok and public(name)
    return (type(name) == "string" and name ~= "") and name or nil
end

function QS.ItemName(itemID)
    local f = C_Item and C_Item.GetItemNameByID
    local ok, name = pcall(f or GetItemInfo, itemID)
    name = ok and public(name)
    if type(name) == "string" and name ~= "" then return name end
    name = I(itemID, "name")
    return type(name) == "string" and name or ("item " .. tostring(itemID))
end

function QS.Have(itemID)
    local f = (C_Item and C_Item.GetItemCount) or GetItemCount
    if not f then return 0 end
    local ok, n = pcall(f, itemID)
    return (ok and tonumber(public(n))) or 0
end

-- "A, B, C and 2 more" from a list of ids and a name reader; also the zone of the first one
local function names(ids, read)
    if type(ids) ~= "table" then return nil end
    local out, seen, firstZone = {}, {}, nil
    local extra = 0
    for _, id in ipairs(ids) do
        local n = read(id, "name")
        if type(n) == "string" and not seen[n] then
            seen[n] = true
            if #out < MAX_NAMES then
                out[#out + 1] = n
                firstZone = firstZone or QS.ZoneName(read(id, "zoneID"))
            else
                extra = extra + 1
            end
        end
    end
    if #out == 0 then return nil end
    local text = table.concat(out, ", ")
    if extra > 0 then text = text .. " and " .. extra .. " more" end
    return text, firstZone
end

-- where an item comes from: "dropped by Feral Mountain Lion (Hillsbrad Foothills)", "from Iron Crate", "sold by X"
function QS.ItemSources(itemID)
    local parts = {}
    local mobs, zone = names(I(itemID, "npcDrops"), N)
    if mobs then parts[#parts + 1] = "dropped by " .. mobs .. (zone and (" (" .. zone .. ")") or "") end
    local objs, ozone = names(I(itemID, "objectDrops"), O)
    if objs then parts[#parts + 1] = "from " .. objs .. (ozone and (" (" .. ozone .. ")") or "") end
    local sellers, szone = names(I(itemID, "vendors"), N)
    if sellers then parts[#parts + 1] = "sold by " .. sellers .. (szone and (" (" .. szone .. ")") or "") end
    if #parts == 0 then return nil end
    return table.concat(parts, "; ")
end

local function objectiveItems(questID)
    local set = {}
    local o = Q(questID, "objectives")
    if type(o) == "table" and type(o[3]) == "table" then
        for _, it in ipairs(o[3]) do if type(it) == "table" and type(it[1]) == "number" then set[it[1]] = true end end
    end
    return set
end

-- steps before the objectives: list of { kind = "item", text, done }
function QS.Before(questID)
    if not (QS.On() and questID) then return {} end
    local out = {}
    local given = Q(questID, "sourceItemId")
    if type(given) == "number" and given > 0 then
        local n = QS.ItemName(given)
        if QS.Have(given) > 0 then
            out[#out + 1] = { kind = "item", done = true, text = "Keep " .. n .. " (the quest giver gave it to you)" }
        else
            out[#out + 1] = { kind = "item", text = "You don't have " .. n .. " any more (it came with the quest)" }
        end
    end
    local objItems = objectiveItems(questID)
    local helpers = Q(questID, "requiredSourceItems")
    if type(helpers) == "table" then
        for _, itemID in ipairs(helpers) do
            if type(itemID) == "number" and itemID ~= given and not objItems[itemID] then
                local n = QS.ItemName(itemID)
                local from = QS.ItemSources(itemID)
                local held = QS.Have(itemID) > 0
                out[#out + 1] = { kind = "item", done = held,
                                  text = (held and "You have " or "Get ") .. n .. ((not held and from) and (" - " .. from) or "") }
            end
        end
    end
    return out
end

-- helper items the quest needs that you don't have yet (the "Get ..." lines of QS.Before): list of itemIDs.
-- Used by UI/ArrowDetour.lua to lead you to them before the quest's own spot.
function QS.Missing(questID)
    if not (QS.On() and questID) then return {} end
    local out = {}
    local given = Q(questID, "sourceItemId")
    local objItems = objectiveItems(questID)
    local helpers = Q(questID, "requiredSourceItems")
    if type(helpers) == "table" then
        for _, itemID in ipairs(helpers) do
            if type(itemID) == "number" and itemID ~= given and not objItems[itemID] and QS.Have(itemID) == 0 then
                out[#out + 1] = itemID
            end
        end
    end
    return out
end

local function lower(s) return type(s) == "string" and s:lower() or "" end

-- where one of the game's objectives is: "dropped by ...", "in Alterac Mountains", or nil
function QS.Where(questID, objective)
    if not (QS.On() and questID and objective and objective.text) then return nil end
    local text = lower(objective.text)
    local o = Q(questID, "objectives")
    if type(o) ~= "table" then return nil end
    if objective.type == "item" and type(o[3]) == "table" then
        for _, it in ipairs(o[3]) do
            local id = type(it) == "table" and it[1]
            if type(id) == "number" and text:find(lower(QS.ItemName(id)), 1, true) then return QS.ItemSources(id) end
        end
    elseif objective.type == "monster" and type(o[1]) == "table" then
        for _, c in ipairs(o[1]) do
            local id = type(c) == "table" and c[1]
            local n = id and N(id, "name")
            if type(n) == "string" and (text:find(lower(n), 1, true) or (c[2] and text:find(lower(c[2]), 1, true))) then
                local z = QS.ZoneName(N(id, "zoneID"))
                return z and ("in " .. z) or nil
            end
        end
    elseif objective.type == "object" and type(o[2]) == "table" then
        for _, c in ipairs(o[2]) do
            local id = type(c) == "table" and c[1]
            local n = id and O(id, "name")
            if type(n) == "string" and text:find(lower(n), 1, true) then
                local z = QS.ZoneName(O(id, "zoneID"))
                return n .. (z and (", in " .. z) or "")
            end
        end
    end
    return nil
end

-- who you hand it in to: "Melor Stonehoof (Thunder Bluff)", or nil
function QS.HandIn(questID)
    if not (QS.On() and questID) then return nil end
    local f = Q(questID, "finishedBy")
    if type(f) ~= "table" then return nil end
    local n, z = names(f[1], N)
    if not n then n, z = names(f[2], O) end
    if not n then return nil end
    return n .. (z and (" (" .. z .. ")") or "")
end

-- steps after the objectives: special steps with text, then the hand-in. list of { kind, text }
function QS.After(questID)
    if not (QS.On() and questID) then return {} end
    local out = {}
    local extra = Q(questID, "extraObjectives")
    if type(extra) == "table" then
        for _, e in ipairs(extra) do
            local t = type(e) == "table" and e[3]
            if type(t) == "string" and t ~= "" then out[#out + 1] = { kind = "other", text = t } end
        end
    end
    local trig = Q(questID, "triggerEnd")
    if type(trig) == "table" and type(trig[1]) == "string" and trig[1] ~= "" then
        local zone
        if type(trig[2]) == "table" then for area in pairs(trig[2]) do zone = zone or QS.ZoneName(area) end end
        out[#out + 1] = { kind = "event", text = trig[1] .. (zone and (" (" .. zone .. ")") or "") }
    end
    local who = QS.HandIn(questID)
    if who then out[#out + 1] = { kind = "turnin", text = "Then hand it in to " .. who } end
    return out
end
