-- Mobs: helper items, from Questie's database (Data/QuestieDBLink.lua).
-- Some quests need an item that is not one of their counted objectives (e.g. "Frostmaw": a Fresh
-- Carcass from Feral Mountain Lions lures the yeti). The game marks those mobs but never says why,
-- and keeps marking them after you have the item. With the database:
--   * the mob's tooltip: "QuestSift: Frostmaw - drops Fresh Carcass. You have it." / "...yet."
--   * the mark on the mob turns grey once you hold every helper item it gives for its quests
--     (Mobs/QuestMobMarker.lua asks MH.AllHeld), and it no longer counts as "this quest is near"
-- Setting: mobHelperItems (on); needs QuestieDB.
local ADDON, NA = ...

local MH = {}
NA.MobHelperItems = MH

function MH.On()
    return NA.QuestieDB ~= nil and NA.QuestieDB.On() and NA.db.mobHelperItems ~= false
end

local function isSecret(v) return type(issecretvalue) == "function" and issecretvalue(v) end

function MH.NpcID(guid)
    if type(guid) ~= "string" or isSecret(guid) then return nil end
    local ok, kind, id = pcall(function()
        local k, _, _, _, _, n = strsplit("-", guid)
        return k, n
    end)
    if not ok or (kind ~= "Creature" and kind ~= "Vehicle") then return nil end
    return tonumber(id)
end

-- npcID -> { { questID, title, itemID } } for the quests in your log; plus title -> questID
local byNpc, byTitle, dirty = {}, {}, true

local function rebuild()
    dirty = false
    wipe(byNpc); wipe(byTitle)
    local DB = NA.QuestieDB
    local QL = C_QuestLog
    if not (QL and QL.GetNumQuestLogEntries and QL.GetInfo) then return end
    for i = 1, QL.GetNumQuestLogEntries() or 0 do
        local info = QL.GetInfo(i)
        if info and not info.isHeader and info.questID and info.title then
            local q = info.questID
            byTitle[info.title] = q
            local given = DB.Quest(q, "sourceItemId")
            local objItems = {}
            local o = DB.Quest(q, "objectives")
            if type(o) == "table" and type(o[3]) == "table" then
                for _, it in ipairs(o[3]) do if type(it) == "table" and type(it[1]) == "number" then objItems[it[1]] = true end end
            end
            local helpers = DB.Quest(q, "requiredSourceItems")
            for _, itemID in ipairs(type(helpers) == "table" and helpers or {}) do
                if type(itemID) == "number" and itemID ~= given and not objItems[itemID] then
                    for _, npc in ipairs(DB.Item(itemID, "npcDrops") or {}) do
                        if type(npc) == "number" then
                            local list = byNpc[npc]
                            if not list then list = {}; byNpc[npc] = list end
                            list[#list + 1] = { questID = q, title = info.title, itemID = itemID }
                        end
                    end
                end
            end
        end
    end
end

-- what this mob gives as a helper item for quests in your log: list of { questID, title, itemID, name, have }
function MH.ForNpc(npcID)
    if not (MH.On() and npcID) then return nil end
    if dirty then rebuild() end
    local list = byNpc[npcID]
    if not list then return nil end
    local QS = NA.QuestSteps
    local out = {}
    for _, e in ipairs(list) do
        out[#out + 1] = { questID = e.questID, title = e.title, itemID = e.itemID,
                          name = QS and QS.ItemName(e.itemID) or ("item " .. e.itemID),
                          have = QS and QS.Have(e.itemID) or 0 }
    end
    return out
end

-- is this mob also a real objective of the quest (to kill, or it drops a counted item)?
local function isObjectiveMob(questID, npcID)
    local DB = NA.QuestieDB
    local o = DB.Quest(questID, "objectives")
    if type(o) ~= "table" then return false end
    for _, c in ipairs(type(o[1]) == "table" and o[1] or {}) do
        if type(c) == "table" and c[1] == npcID then return true end
    end
    for _, it in ipairs(type(o[3]) == "table" and o[3] or {}) do
        if type(it) == "table" and type(it[1]) == "number" then
            for _, npc in ipairs(DB.Item(it[1], "npcDrops") or {}) do if npc == npcID then return true end end
        end
    end
    -- "kill any of these": { { npcID, ... }, npcID, text }
    for _, k in ipairs(type(o[5]) == "table" and o[5] or {}) do
        for _, npc in ipairs(type(k) == "table" and type(k[1]) == "table" and k[1] or {}) do
            if npc == npcID then return true end
        end
    end
    return false
end

-- What this mob is for in this quest, by QuestieDB: the names to look for in the quest's objective
-- lines - the mob's own name (an objective to kill it) and the items it drops that the quest counts
-- (e.g. Theramore Marine -> "Theramore Medal"). Lower case; nil when QuestieDB knows nothing.
-- Mobs/QuestMobMarker.lua: when the tooltip shows no "3/10", these lines say if the mob is still needed.
function MH.ObjectiveNames(questID, npcID)
    if not (MH.On() and questID and npcID) then return nil end
    local DB = NA.QuestieDB
    local o = DB.Quest(questID, "objectives")
    if type(o) ~= "table" then return nil end
    local out = {}
    for _, c in ipairs(type(o[1]) == "table" and o[1] or {}) do
        if type(c) == "table" and c[1] == npcID then
            local n = c[2] or DB.Npc(npcID, "name")
            if type(n) == "string" and n ~= "" then out[#out + 1] = n:lower() end
        end
    end
    for _, it in ipairs(type(o[3]) == "table" and o[3] or {}) do
        if type(it) == "table" and type(it[1]) == "number" then
            for _, npc in ipairs(DB.Item(it[1], "npcDrops") or {}) do
                if npc == npcID then
                    local n = DB.Item(it[1], "name")
                    if type(n) == "string" and n ~= "" then out[#out + 1] = n:lower() end
                    break
                end
            end
        end
    end
    if #out == 0 then return nil end
    return out
end

-- Does this quest want from this mob only helper items you already hold?
-- The tooltip may still show an open count for the quest ("The Sacred Flame": 0/1 Filled Etched Phial
-- on the dryads that give the EMPTY phial). That count is not this mob's when QuestieDB says the mob
-- is no objective of the quest - unless the open line names the mob itself.
local function titleHeld(title, helpers, npcID, quests, mobName)
    local q = byTitle[title]
    if not q or isObjectiveMob(q, npcID) then return false end
    local any = false
    for _, e in ipairs(helpers) do
        if e.title == title then
            any = true
            if e.have < 1 then return false end
        end
    end
    if not any then return false end
    for _, t in ipairs(quests or {}) do
        if t.title == title then
            for _, line in ipairs(t.openLines or {}) do
                if mobName and line:lower():find(mobName, 1, true) then return false end
            end
        end
    end
    return true
end

local function helpersOf(unit)
    if not MH.On() then return nil end
    local ok, guid = pcall(UnitGUID, unit)
    local npcID = ok and MH.NpcID(guid)
    local helpers = npcID and MH.ForNpc(npcID)
    if not helpers then return nil end
    local okN, name = pcall(UnitName, unit)
    name = okN and type(name) == "string" and not isSecret(name) and name ~= "" and name:lower() or nil
    return helpers, npcID, name
end

-- The mark's quests (tooltip titles; or, when the game marks the mob without naming a quest, the
-- quests it gives a helper item for) all want from it only helper items you already hold.
-- quests = the tooltip's { title, open, openLines } list (Mobs/QuestMobMarker.lua), may be nil
function MH.AllHeld(unit, titles, quests)
    local helpers, npcID, name = helpersOf(unit)
    if not helpers then return false end
    local want = {}
    if titles and #titles > 0 then
        for _, t in ipairs(titles) do want[t] = true end
    else
        for _, e in ipairs(helpers) do want[e.title] = true end
    end
    for title in pairs(want) do
        if not titleHeld(title, helpers, npcID, quests, name) then return false end
    end
    return next(want) ~= nil
end

-- the titles without the quests whose helper item from this mob you already hold
function MH.WithoutHeld(unit, titles, quests)
    if not titles or #titles < 2 then return titles end
    local helpers, npcID, name = helpersOf(unit)
    if not helpers then return titles end
    local out = {}
    for _, t in ipairs(titles) do
        if not titleHeld(t, helpers, npcID, quests, name) then out[#out + 1] = t end
    end
    return out
end

-- ---------------------------------------------------------------- the mob's tooltip
local function prefix()
    local g = (NA.Widgets and NA.Widgets.colors and NA.Widgets.colors.gold) or { 1, 0.82, 0.3 }
    return string.format("|cff%02x%02x%02xQuestSift:|r ", math.floor(g[1] * 255 + 0.5), math.floor(g[2] * 255 + 0.5), math.floor(g[3] * 255 + 0.5))
end

function MH.TooltipLines(guid)
    local list = MH.ForNpc(MH.NpcID(guid))
    if not list then return nil end
    local out = {}
    for _, e in ipairs(list) do
        local text = prefix() .. "|cffffffff" .. e.title .. "|r - drops |cffffffff" .. e.name .. "|r."
        if e.have > 0 then
            out[#out + 1] = { text = text .. " You have it" .. (e.have > 1 and (" (" .. e.have .. ")") or "") .. ".", r = 0.3, g = 1, b = 0.3 }
        else
            out[#out + 1] = { text = text .. " You don't have it yet.", r = 1, g = 0.82, b = 0 }
        end
    end
    return out
end

local function addUnitLines(tt)
    if tt ~= GameTooltip then return end
    local _, unit = tt:GetUnit()
    if not unit then return end
    local ok, guid = pcall(UnitGUID, unit)
    if not ok or isSecret(guid) then return end
    for _, l in ipairs(MH.TooltipLines(guid) or {}) do tt:AddLine(l.text, l.r, l.g, l.b, true) end
end

NA.OnInit(function()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tt) NA.SafeCall(addUnitLines, tt) end)
    elseif GameTooltip and GameTooltip.HookScript then
        GameTooltip:HookScript("OnTooltipSetUnit", function(tt) NA.SafeCall(addUnitLines, tt) end)
    end
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "BAG_UPDATE_DELAYED" }) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", function(_, e)
        if e ~= "BAG_UPDATE_DELAYED" then dirty = true end
        -- "you have it" may have changed: look at the marks again
        if NA.QuestMobMarker and MH.On() then NA.QuestMobMarker.RequestRefresh() end
    end)
end)
