-- Data: reads Questie's quest database (the separate add-on "QuestieDB", optional) to tell which
-- quests use an item and where you stand with each of them. Same approach as the add-on
-- "QuestJunk for QuestieDB" (our own code):
--   * an index item -> quests, built a few hundred quests per frame after login: items a quest
--     asks for (objectives), helper items it needs (requiredSourceItems), the item the quest giver
--     hands you (sourceItemId), items that start the quest (startedBy), the item's related quests
--     (minus the quests that only give it as a reward)
--   * the state of each quest: in your log / not taken yet / repeatable / done / never for you
-- Setting: useQuestieDB (on). Without the add-on everything here answers nil.
local ADDON, NA = ...

local QL = {}
NA.QuestieDB = QL

local BATCH = 250
local QUEST_CLASS = 12

local function isSecret(v) return type(issecretvalue) == "function" and issecretvalue(v) end
local function public(v) if isSecret(v) then return nil end return v end
local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, r = pcall(fn, ...)
    if not ok then return nil end
    return public(r)
end

local QDB, IDB, LQ, NDB, ODB
local CONTRACT = 6 -- the version of QuestieDB's rules for add-ons that we were written for
local function isDB(t) return type(t) == "table" and type(t.Get) == "function" end
local function find()
    -- the official way in (QuestieDB with contract 6 or newer); the names further down are going away
    if type(_G.GetLibQuestieDB) == "function" then
        local ok, lib = pcall(_G.GetLibQuestieDB, CONTRACT, ADDON)
        if ok and type(lib) == "table" and isDB(lib.Quest) and type(lib.Quest.GetAllIds) == "function" then
            LQ, QDB = lib, lib.Quest
            IDB = isDB(lib.Item) and lib.Item or nil
            NDB = isDB(lib.Npc) and lib.Npc or nil
            ODB = isDB(lib.Object) and lib.Object or nil
            return
        end
    end
    -- an older QuestieDB
    local q, i, l = _G.QuestDB, _G.ItemDB, _G.LibQuestieDB
    if type(q) == "table" and type(q.Get) == "function" and type(q.GetAllIds) == "function" then QDB = q end
    if type(i) == "table" and type(i.Get) == "function" then IDB = i end
    if type(l) == "table" then LQ = l end
    if type(_G.NpcDB) == "table" and type(_G.NpcDB.Get) == "function" then NDB = _G.NpcDB end
    if type(_G.ObjectDB) == "table" and type(_G.ObjectDB.Get) == "function" then ODB = _G.ObjectDB end
end

-- the add-on is loaded (whatever the setting)
function QL.Found() return QDB ~= nil end
-- "loaded" / "off" (in the AddOns folder but not loaded: turned off in the add-on list) / "missing"
local NAME = "QuestieDB"
local function addonInfo()
    local f = (C_AddOns and C_AddOns.GetAddOnInfo) or GetAddOnInfo
    if not f then return nil end
    local ok, name, _, _, _, reason = pcall(f, NAME)
    if not ok then return nil end
    return name, reason
end
function QL.Status()
    if QDB then return "loaded" end
    local name, reason = addonInfo()
    if not name or reason == "MISSING" then return "missing" end
    return "off"
end

-- turn it on in the add-on list (it loads after a reload); true when the game now lists it as on
function QL.TurnOn()
    local f = (C_AddOns and C_AddOns.EnableAddOn) or EnableAddOn
    if not f then return false end
    pcall(f, NAME)
    local st = (C_AddOns and C_AddOns.GetAddOnEnableState) or GetAddOnEnableState
    if not st then return true end
    local ok, v = pcall(st, NAME, UnitName("player"))
    if ok and type(v) == "number" then return v > 0 end
    ok, v = pcall(st, UnitName("player"), NAME) -- older games: (character, name)
    if ok and type(v) == "number" then return v > 0 end
    return true
end

-- loaded and switched on
function QL.On() return QDB ~= nil and NA.db and NA.db.useQuestieDB ~= false end

local function QGet(id, key)
    local ok, v = pcall(QDB.Get, id, key)
    if ok then return v end
end
local function IGet(id, key)
    if not IDB then return nil end
    local ok, v = pcall(IDB.Get, id, key)
    if ok then return v end
end

-- raw reads for the other parts (Data/QuestSteps.lua, Mobs/MobHelperItems.lua): nil when off
local function get(db, id, key)
    if not (db and id and QL.On()) then return nil end
    local ok, v = pcall(db.Get, id, key)
    if ok then return v end
end
function QL.Quest(id, key) return get(QDB, id, key) end
function QL.Item(id, key) return get(IDB, id, key) end
function QL.Npc(id, key) return get(NDB, id, key) end
function QL.Object(id, key) return get(ODB, id, key) end

-- Questie's dungeon list: areaID -> true for every dungeon / raid (and the other area IDs it goes by)
local dungeonAreas
local function dungeonList()
    if dungeonAreas then return dungeonAreas end
    local sup = LQ and LQ.Support
    local ok, zdb = pcall(function() return sup and sup.Get and sup.Get("ZoneDB") end)
    local list = ok and type(zdb) == "table" and type(zdb.private) == "table" and zdb.private.dungeons
    if type(list) ~= "table" then return nil end
    dungeonAreas = {}
    for areaID, entry in pairs(list) do
        dungeonAreas[areaID] = true
        if type(entry) == "table" and type(entry[2]) == "table" then
            for _, alt in ipairs(entry[2]) do dungeonAreas[alt] = true end
        end
    end
    return dungeonAreas
end

-- Questie's zone number (areaID, used in spawn lists) -> the game's map number (uiMapID); nil = unknown.
-- Questie keeps the list as text ("return { ... }"): read once, its own corrections on top.
local areaToMap
local function readList(text)
    if type(text) == "table" then return text end
    if type(text) ~= "string" or not loadstring then return nil end
    local fn = loadstring(text)
    if not fn then return nil end
    local ok, t = pcall(fn)
    return ok and type(t) == "table" and t or nil
end
function QL.UiMapOfArea(areaID)
    if type(areaID) ~= "number" then return nil end
    if not areaToMap then
        areaToMap = {}
        local sup = LQ and LQ.Support
        local ok, zdb = pcall(function() return sup and sup.Get and sup.Get("ZoneDB") end)
        local p = ok and type(zdb) == "table" and type(zdb.private) == "table" and zdb.private
        if p then
            for k, v in pairs(readList(p.areaIdToUiMapId) or {}) do areaToMap[k] = v end
            for k, v in pairs(readList(p.areaIdToUiMapIdOverride) or {}) do areaToMap[k] = v end
        end
    end
    local m = areaToMap[areaID]
    return (type(m) == "number" and m > 0) and m or nil
end

-- true when Questie says the quest is done inside a dungeon / raid (its zone is one); nil = unknown
-- (this server's game doesn't mark dungeon quests itself - seen in game 2026-11-28)
function QL.IsDungeonQuest(questID)
    local zone = QL.Quest(questID, "zoneOrSort")
    if type(zone) ~= "number" or zone <= 0 then return nil end
    local list = dungeonList()
    if not list then return nil end
    return list[zone] == true
end

-- ---------------------------------------------------------------- index item -> quests
local index, indexDone, ids, pos = {}, false, nil, 1
local builder = CreateFrame("Frame")

local function addTo(itemID, questID)
    if type(itemID) ~= "number" or itemID <= 0 or type(questID) ~= "number" or questID <= 0 then return end
    local list = index[itemID]
    if not list then list = {}; index[itemID] = list end
    for _, q in ipairs(list) do if q == questID then return end end
    list[#list + 1] = questID
end
local function addList(items, questID)
    if type(items) ~= "table" then return end
    for _, it in ipairs(items) do addTo(it, questID) end
end

local function indexQuest(questID)
    -- objectives = { creatures, objects, items, ... }; an item objective is { itemID, text, ... }
    local o = QGet(questID, "objectives")
    if type(o) == "table" and type(o[3]) == "table" then
        for _, it in ipairs(o[3]) do if type(it) == "table" then addTo(it[1], questID) end end
    end
    addList(QGet(questID, "requiredSourceItems"), questID)
    addTo(QGet(questID, "sourceItemId"), questID)
    local s = QGet(questID, "startedBy") -- { npcs, objects, items }
    if type(s) == "table" then addList(s[3], questID) end
end

local function build(budget)
    if indexDone or not QDB then indexDone = true; builder:SetScript("OnUpdate", nil); return end
    if not ids then
        local ok, all = pcall(QDB.GetAllIds)
        ids = (ok and type(all) == "table") and all or {}
        pos = 1
    end
    local last = math.min(#ids, pos + budget - 1)
    for i = pos, last do pcall(indexQuest, ids[i]) end
    pos = last + 1
    if pos > #ids then
        indexDone = true
        ids = nil
        builder:SetScript("OnUpdate", nil)
        if NA.BagQuestItems then NA.BagQuestItems.Queue() end
    end
end

-- ---------------------------------------------------------------- quest state
local function inLog(questID)
    if call(C_QuestLog.GetLogIndexForQuestID, questID) then return true end
    return call(C_QuestLog.IsOnQuest, questID) == true
end
local function completed(questID)
    return call(C_QuestLog.IsQuestFlaggedCompleted, questID) == true
end

-- masks go past the game's 32-bit bit library: test bit by bit
local function overlap(a, b)
    local bit = 1
    while bit <= a and bit <= b do
        if math.floor(a / bit) % 2 == 1 and math.floor(b / bit) % 2 == 1 then return true end
        bit = bit * 2
    end
    return false
end

-- the other faction's and other classes' quests never open up (race-only ones are left open:
-- a wrong "never" would call a needed item junk)
local function forPlayer(questID)
    local enum = LQ and type(LQ.Enum) == "table" and LQ.Enum
    if not enum then return true end
    local races = QGet(questID, "requiredRaces")
    local masks = type(enum.factionRaceMasks) == "table" and enum.factionRaceMasks
    local faction = call(UnitFactionGroup, "player")
    local fm = masks and type(faction) == "string" and masks[faction]
    if type(races) == "number" and races > 0 and type(fm) == "number" and fm > 0 and not overlap(races, fm) then return false end
    local classes = QGet(questID, "requiredClasses")
    local keys = type(enum.classKeys) == "table" and enum.classKeys
    local _, classFile = UnitClass("player")
    local cb = keys and type(public(classFile)) == "string" and keys[classFile]
    if type(classes) == "number" and classes > 0 and type(cb) == "number" and cb > 0 and not overlap(classes, cb) then return false end
    return true
end

-- "active" (in your log) / "repeatable" / "done" / "closed" (never for you) / "open" (not taken yet)
function QL.State(questID)
    if inLog(questID) then return "active" end
    local flags = QGet(questID, "specialFlags")
    if type(flags) == "number" and flags % 2 == 1 then return "repeatable" end
    if completed(questID) then return "done" end
    local ok, known = pcall(QDB.Exists, questID)
    if ok and known == true then
        if not forPlayer(questID) then return "closed" end
        local ex = QGet(questID, "exclusiveTo")
        if type(ex) == "table" then
            for _, other in ipairs(ex) do if completed(other) then return "closed" end end
        end
        local target = QGet(questID, "breadcrumbForQuestId")
        if type(target) == "number" and target > 0 and (completed(target) or inLog(target)) then return "closed" end
        local nextQ = QGet(questID, "nextQuestInChain")
        if type(nextQ) == "number" and nextQ > 0 and completed(nextQ) then return "closed" end
    end
    return "open"
end

local RANK = { active = 1, repeatable = 2, open = 2, done = 3, closed = 3 }

function QL.QuestName(questID)
    local t = call(C_QuestLog.GetTitleForQuestID, questID)
    if type(t) == "string" and t ~= "" then return t end
    local n = QGet(questID, "name")
    if type(n) == "string" and n ~= "" then return n end
    return "#" .. questID
end

local function rewardQuests(itemID)
    local out = {}
    local r = IGet(itemID, "questRewards")
    if type(r) == "table" then
        for _, q in ipairs(r) do if type(q) == "number" and q > 0 then out[#out + 1] = q end end
    end
    return out
end

function QL.Ready() return indexDone end

local function itemQuests(itemID)
    build(math.huge) -- asked before the background pass is over: finish it now
    local list, seen = {}, {}
    local function add(q)
        if type(q) == "number" and q > 0 and not seen[q] then seen[q] = true; list[#list + 1] = q end
    end
    for _, q in ipairs(index[itemID] or {}) do add(q) end
    add(IGet(itemID, "startQuest"))
    -- related quests also name the quests that hand the item out; those don't need it
    local related = IGet(itemID, "relatedQuests")
    if type(related) == "table" then
        local gives = {}
        for _, q in ipairs(rewardQuests(itemID)) do gives[q] = true end
        for _, q in ipairs(related) do if not gives[q] then add(q) end end
    end
    return list
end

-- Is it a quest item at all? (the game's "Quest" class, or the database says so)
function QL.IsQuestItem(itemID)
    if not QL.On() then return false end
    if IGet(itemID, "class") == QUEST_CLASS then return true end
    local s = IGet(itemID, "startQuest")
    return type(s) == "number" and s > 0
end

-- verdict: "needed" / "maybe" / "junk" / "reward" / "unknown", rows = { { questID, title, state } } best first
-- nil when the database is off or missing, or (unless force) its index isn't built yet - the bag
-- marks wait for it instead of freezing the game for a moment; a tooltip forces it
function QL.Evaluate(itemID, force)
    if not (QL.On() and itemID) then return nil end
    if not indexDone and not force then return nil end
    local quests, verdict = itemQuests(itemID), nil
    if #quests == 0 then
        quests = rewardQuests(itemID)
        if #quests > 0 then verdict = "reward" end
    end
    local rows = {}
    for _, q in ipairs(quests) do rows[#rows + 1] = { questID = q, state = QL.State(q) } end
    table.sort(rows, function(a, b)
        if RANK[a.state] ~= RANK[b.state] then return RANK[a.state] < RANK[b.state] end
        return a.questID < b.questID
    end)
    for _, r in ipairs(rows) do r.title = QL.QuestName(r.questID) end
    if verdict then return verdict, rows end
    local best = rows[1] and RANK[rows[1].state]
    if not best then return "unknown", rows end
    if best == 1 then return "needed", rows end
    if best == 2 then return "maybe", rows end
    return "junk", rows
end

NA.OnInit(function()
    find()
    if not QDB then return end
    -- let Questie (if there) finish its own start first, then a few hundred quests per frame
    C_Timer.After(3, function()
        if not indexDone then builder:SetScript("OnUpdate", function() NA.SafeCall(build, BATCH) end) end
    end)
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "QUEST_TURNED_IN", "QUEST_ACCEPTED", "QUEST_REMOVED" }) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", function() if NA.BagQuestItems then NA.BagQuestItems.Queue() end end)
end)
