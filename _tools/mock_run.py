import os
import sys
from lupa import LuaRuntime

root = sys.argv[1]
# the add-on's name = its folder name (New_Addon before the rename, QuestSift after)
ADDON_NAME = os.path.basename(os.path.normpath(root))
lua = LuaRuntime(unpack_returned_tuples=True)
lua.globals().ADDON_NAME = ADDON_NAME

mock = r'''
-- Minimal fake WoW environment: every frame/texture/fontstring accepts any method.
local timers = {}
unpack = unpack or table.unpack
do local tn = tonumber
   tonumber = function(...) if select("#", ...) > 1 and select(2, ...) == nil then error("bad argument #2 to 'tonumber' (base out of range)") end return tn(...) end end
local function newObj(kind)
    local o = { _kind = kind, _shown = true, _text = "", _w = 100, _h = 20 }
    local mt = {}
    mt.__index = function(t, k)
        if k == "GetStringHeight" then return function(self) return 11.67 end end
        if k == "Text" or k == "Low" or k == "High" then return nil end
        if k == "GetFrameLevel" then return function() return 1 end end
        if k == "GetStringWidth" then return function(self) return 40 end end
        if k == "GetText" then return function(self) return self._text end end
        if k == "SetText" then return function(self, s) self._text = s end end
        if k == "SetShown" then return function(self, v) self._shown = v and true or false end end
        if k == "IsShown" then return function(self) return self._shown end end
        if k == "Show" then return function(self) self._shown = true end end
        if k == "Hide" then return function(self) self._shown = false end end
        if k == "SetSize" then return function(self, w, h) self._w, self._h = w, h end end
        if k == "SetWidth" then return function(self, w) self._w = w end end
        if k == "SetHeight" then return function(self, h) self._h = h end end
        if k == "GetWidth" then return function(self) return self._w end end
        if k == "GetHeight" then return function(self) return self._h end end
        if k == "GetPoint" then return function() return "TOPRIGHT", nil, "TOPRIGHT", 0, -26 end end
        if k == "GetEffectiveScale" then return function() return 1 end end
        if k == "CreateFontString" or k == "CreateTexture" then return function() return newObj("region") end end
        if k == "HookScript" then return function(self, ev, fn) rawset(self, "_hook_" .. tostring(ev), fn); if ev ~= "OnTooltipSetUnit" then self._hook = fn end end end
        if k == "SetScript" then return function(self, ev, fn) self["_s_" .. ev] = fn end end
        if k == "GetScript" then return function(self, ev) return rawget(self, "_s_" .. ev) end end
        if k == "GetFrameLevel" then return function() return 1 end end
        if k == "SetAtlas" then return function() end end
        return function() end
    end
    return setmetatable(o, mt)
end

local registered = {}
function CreateFrame(kind, name, parent)
    local f = newObj(kind)
    if name then _G[name] = f end
    f.RegisterEvent = function(self, ev) registered[ev] = self end
    f.GetName = function(self) return name end
    return f
end
UIParent = newObj("Frame")
SlashCmdList = {}
UISpecialFrames = {}
SOUNDKIT = { UI_QUEST_ROLLING_FORWARD_01 = 1 }
soundCalls = 0
function PlaySound() soundCalls = soundCalls + 1 end
function PlaySoundFile() soundCalls = soundCalls + 1; return true end
RightManagedFrameContainer = newObj("Frame")
ObjectiveTrackerFrame = newObj("Frame")
GameTooltip = newObj("Frame")
C_Timer = { After = function(sec, fn) timers[#timers + 1] = fn end, NewTicker = function() end }
C_Texture = { GetAtlasInfo = function(n) return n ~= "UI-QuestTrackerButton-Expand-All" and {} or nil end }
function date() return "now" end
function IsShiftKeyDown() return false end
function InCombatLockdown() return false end
local cvars = { nameplateShowEnemies = "0", nameplateMaxDistance = "60" }
-- the fake game caps the nameplate range at 60 yards, like a game might
C_CVar = { GetCVar = function(n) return cvars[n] end,
           SetCVar = function(n, v) if n == "nameplateMaxDistance" then v = math.min(tonumber(v), 60) end cvars[n] = v end }
C_NamePlate = { GetNamePlateForUnit = function(u) return nil end }
function UnitExists() return false end
function UnitGUID() return "guid" end
function hooksecurefunc() end
function hooksecurefunc() end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end

local log = {{ id = 1, title = "Dwarven Digging", level = 8, complete = false, objs = { {text="0/5 Broken Tools", finished=false, type="item", numFulfilled=0, numRequired=5} } },
             { id = 2, title = "Mazzranache", level = 8, complete = false, objs = { {text="1/1 Prairie Wolf Heart", finished=true, type="item"}, {text="Bristleback Quilboar slain: 3/8", finished=false, type="monster", numFulfilled=3, numRequired=8} } },
             { id = 3, title = "Longwalker Malah", level = 9, complete = true, objs = {} } }
_G.mocklog = log
C_QuestLog = {
    GetNumQuestWatches = function() return #log end,
    GetQuestIDForQuestWatchIndex = function(i) return log[i].id end,
    GetLogIndexForQuestID = function(id) return id end,
    GetInfo = function(i) return { title = log[i].title, level = log[i].level, questID = i } end,
    IsComplete = function(id) return log[id].complete end,
    GetQuestObjectives = function(id) return log[id].objs end,
    GetTitleForQuestID = function(id) return log[id].title end,
    RemoveQuestWatch = function() end,
    SetSelectedQuest = function() end,
    GetNumQuestLogEntries = function() return #log end,
}
C_Map = { GetBestMapForUnit = function() return 1412 end,
          GetMapInfo = function(id) return { name = "Mulgore", mapType = 3, parentMapID = 12 } end }
-- map is 4000x3000 yards; player at (0.5,0.5); quest1 ~120y away, quest2 ~1200y, quest3 ~600y
C_Map.GetMapWorldSize = function(id) return 4000, 3000 end
C_Map.GetPlayerMapPosition = function(id, unit) return { GetXY = function() return 0.5, 0.5 end } end
C_QuestLog.GetQuestsOnMap = function(id) return { {questID = 1, x = 0.53, y = 0.5}, {questID = 2, x = 0.8, y = 0.5}, {questID = 3, x = 0.65, y = 0.5} } end
GetTime = function() return os.clock() + 100 end
GetZoneText = function() return "Mulgore" end
QuestSiftProbeDB = {}
GetQuestLogSpecialItemInfo = function(i) if i == 2 then return "|cff0070dd|Hitem:5555::::::::|h[Magic Stone]|h|r", "icon", 1, false end end
GetItemCount = function() return 3 end
C_Container = { GetItemCooldown = function() return 0, 0, 1 end }
-- bags: slot 1 = the quest's usable item, 2 = a quest item no quest needs, 3 = an objective item,
-- 4 = an item that starts a quest, 5 = an ordinary item
bagItems = { { 5555, "Magic Stone" }, { 7777, "Old Letter" }, { 8888, "Broken Tools" }, { 9999, "Torn Map" }, { 1111, "Linen Cloth" } }
C_Container.GetContainerItemInfo = function(bag, slot) local it = bag == 0 and bagItems[slot]
    if it then return { itemID = it[1], iconFileID = it[1] + 100000, hyperlink = "|Hitem:" .. it[1] .. "|h[" .. it[2] .. "]|h" } end end
C_Container.GetContainerItemQuestInfo = function(bag, slot)
    if bag == 0 and slot == 4 then return { isQuestItem = true, questID = 77, isActive = false } end
    if bag == 0 and slot == 3 then return { isQuestItem = true, questID = 1, isActive = true } end
    return { isQuestItem = (bag == 0 and slot == 2) } end
C_Item = { GetItemInfoInstant = function(id) return id, "", "", "", 0, (id == 7777 or id == 9999) and 12 or 7, 0 end }
_G.mockFocus = 0
C_SuperTrack = { GetSuperTrackedQuestID = function() return _G.mockFocus end,
                 SetSuperTrackedQuestID = function(id) _G.mockFocus = id end }
C_QuestLog.GetQuestsOnMap = function(id) return { {questID = 1, x = 0.58, y = 0.5}, {questID = 2, x = 0.51, y = 0.5}, {questID = 3, x = 0.65, y = 0.5} } end
GetQuestLogCompletionText =function(i) if i == 3 then return "Find Longwalker Malah near the edge." end return "" end
GetQuestLogQuestText = function(i) return "desc", "objective text" end

-- a fake QuestieDB: quest 50 (done) asks for item 7777, quest 60 (not taken) hands out item 4242
mockQDB = { quests = { [50] = { name = "Old Quest", objectives = { {}, {}, { { 7777, "Old Letter" } } } },
                       [60] = { name = "Frostmaw", sourceItemId = 4242, requiredSourceItems = { 5810 } } },
            items = { [4242] = { class = 12 }, [5810] = { class = 12 } } }
QuestDB = { Get = function(id, key) local q = mockQDB.quests[id]; return q and q[key] end,
            GetAllIds = function() return { 50, 60 } end,
            Exists = function(id) return mockQDB.quests[id] ~= nil end }
ItemDB = { Get = function(id, key) local i = mockQDB.items[id]; return i and i[key] end }
-- quest 2 (Mazzranache, in the log): the giver hands you 4343, a Fresh Carcass (5811) from Feral
-- Mountain Lions is needed but not counted, Prairie Wolf Heart (5101) from Prairie Wolves is counted
mockQDB.quests[2] = { name = "Mazzranache", sourceItemId = 4343, requiredSourceItems = { 5811 },
    objectives = { { { 901, "Bristleback Quilboar" } }, {}, { { 5101 } } }, finishedBy = { { 900 } },
    extraObjectives = { { nil, 0, "Use the Fresh Carcass to lure Frostmaw", 1 } } }
mockQDB.items[4343] = { name = "Kodo Skin Scroll", class = 12 }
mockQDB.items[5811] = { name = "Fresh Carcass", class = 12, npcDrops = { 2385 } }
mockQDB.items[5101] = { name = "Prairie Wolf Heart", class = 12, npcDrops = { 902 } }
mockNpcs = { [900] = { name = "Melor Stonehoof", zoneID = 1638 }, [2385] = { name = "Feral Mountain Lion", zoneID = 267 },
             [901] = { name = "Bristleback Quilboar", zoneID = 215 }, [902] = { name = "Prairie Wolf", zoneID = 215 } }
NpcDB = { Get = function(id, key) local n = mockNpcs[id]; return n and n[key] end }
ObjectDB = { Get = function() return nil end }
mockAreas = { [267] = "Hillsbrad Foothills", [1638] = "Thunder Bluff", [215] = "Mulgore" }
strsplit = strsplit or function(sep, str) local t = {} for x in (str .. sep):gmatch("(.-)" .. sep:gsub("%-", "%%-")) do t[#t + 1] = x end return table.unpack(t) end

-- load files in TOC order with the shared namespace
local NA = {}
local function loadFile(path)
    local f = assert(io.open(path, "r")); local src = f:read("*a"); f:close()
    local chunk = assert(load(src, path))
    return chunk(ADDON_NAME, NA)
end
return { NA = NA, loadFile = loadFile, registered = registered, timers = timers }
'''
env = lua.execute(mock)
toc = open(os.path.join(root, ADDON_NAME + ".toc"), encoding="utf-8").read().splitlines()
files = [l.strip() for l in toc if l.strip() and not l.startswith("##") and not l.strip().startswith("Probe")]
for f in files:
    env.loadFile(root + "/" + f)

lua.globals().MOCK_ROOT = root
run = lua.eval(r'''
function(env)
    -- fire ADDON_LOADED then PLAYER_LOGIN through the frame registered by Init
    local init = env.registered["ADDON_LOADED"]
    init._s_OnEvent(init, "ADDON_LOADED", ADDON_NAME)
    local init2 = env.registered["PLAYER_LOGIN"]
    init2._s_OnEvent(init2, "PLAYER_LOGIN")
    -- run all queued timers (twice, in case timers queue timers)
    for round = 1, 3 do
        local t = env.timers
        env.timers = {}
        for _, fn in ipairs(t) do fn() end
    end
    local NA = env.NA
    local out = {}
    if not NA.Tracker.frame then
        return "NO FRAME. errors:\n" .. table.concat(NA.errors, "\n")
    end
    out[#out+1] = "ready=" .. tostring(NA.Tracker.ready) .. " refreshes=" .. tostring(NA.Tracker.refreshCount) .. " quests=" .. tostring(NA.Tracker.questCount)
    out[#out+1] = "blizzard hidden=" .. tostring(not ObjectiveTrackerFrame:IsShown())
    out[#out+1] = "tracker frame height=" .. tostring(NA.Tracker.frame:GetHeight())
    for i, b in ipairs(NA.Tracker.section.blocks) do
        out[#out+1] = "block " .. i .. " h=" .. tostring(b.height) .. " title=" .. tostring(b.title:GetText()) .. " lines=" .. tostring(#b.quest.lines)
    end
    out[#out+1] = "total=" .. tostring(NA.Tracker.totalCount) .. " visible=" .. tostring(NA.Tracker.questCount)
    for _, e in ipairs(QuestSiftProbeDB.zoneLog or {}) do for _, l in ipairs(e.quests) do out[#out+1] = "zonelog: " .. l end end
    for _, e in ipairs(QuestSiftProbeDB.distLog or {}) do for _, l in ipairs(e.quests) do out[#out+1] = "distlog(" .. e.limit .. "): " .. l end end
    -- gear button on the title opens/closes Options
    local ob = NA.Tracker.optionsButton
    ob:GetScript("OnEnter")(ob); ob:GetScript("OnLeave")(ob)
    ob:GetScript("OnMouseDown")(ob); ob:GetScript("OnMouseUp")(ob)
    ob:GetScript("OnClick")(ob)
    out[#out+1] = "gear click -> options shown=" .. tostring(NA.Options.frame ~= nil and NA.Options.frame:IsShown())
    ob:GetScript("OnClick")(ob)
    NA.Options.Open()
    if not NA.Options.frame then return "OPTIONS FAILED:\n" .. table.concat(NA.errors, "\n") end
    NA.Options.SelectPage("mobs")
    NA.Options.SelectPage("complete")
    NA.Options.SelectPage("quests")
    local oc = NA.Options.frame.pageFrames
    out[#out+1] = "options: frame=" .. tostring(NA.Options.frame ~= nil) .. " pages=" .. tostring(#NA.Options.order) .. " refreshers=" .. tostring(NA.Options.frame.refreshers.quests ~= nil and NA.Options.frame.refreshers.mobs ~= nil)
    NA.QuestMobMarker.TestSound()
    SlashCmdList["QUESTSIFT"]()
    -- nameplate switch logic (cvars is the fake game setting)
    local function cv() return C_CVar.GetCVar("nameplateShowEnemies") end
    NA.db.markQuestMobs = true;  NA.db.showNameplates = false; NA.Nameplates.Apply(); local n1 = cv()  -- name only
    NA.db.markQuestMobs = false; NA.db.showNameplates = false; NA.Nameplates.Apply(); local n2 = cv()  -- neither
    NA.db.markQuestMobs = false; NA.db.showNameplates = true;  NA.Nameplates.Apply(); local n3 = cv()  -- bars only
    NA.db.markQuestMobs = true;  NA.db.showNameplates = false; NA.Nameplates.Apply()
    C_CVar.SetCVar("nameplateShowEnemies", "0"); NA.Nameplates.Check()                                   -- V pressed in name-only mode
    local n4 = tostring(NA.db.showNameplates) .. "/" .. cv()
    C_CVar.SetCVar("nameplateShowEnemies", "0"); NA.Nameplates.Check()                                   -- V pressed again
    local n5 = tostring(NA.db.showNameplates) .. "/" .. cv()
    NA.db.markQuestMobs = false; NA.db.showNameplates = true; NA.Nameplates.Apply()
    C_CVar.SetCVar("nameplateShowEnemies", "0"); NA.Nameplates.Check()                                   -- V with mark off
    local n6 = tostring(NA.db.showNameplates) .. "/" .. cv()
    out[#out+1] = "nameplates: nameOnly=" .. n1 .. " neither=" .. n2 .. " barsOnly=" .. n3 .. " V(nameOnly)=" .. n4 .. " V again=" .. n5 .. " V(markOff)=" .. n6
    -- nameplate range: asked 45 -> game uses 45; asked 100 -> the game caps it at 60 and we read the real value back
    NA.db.nameplateRange = 45; NA.Nameplates.Apply(); local r1 = NA.Nameplates.Range()
    NA.db.nameplateRange = 100; NA.Nameplates.Apply(); local r2 = NA.Nameplates.Range()
    out[#out+1] = "range: asked45->" .. tostring(r1) .. " asked100->" .. tostring(r2)
    -- marker on a fake plate in both modes
    local plate = CreateFrame("Frame", nil, UIParent); plate.UnitFrame = CreateFrame("Frame", nil, plate)
    C_NamePlate.GetNamePlateForUnit = function() return plate end
    function UnitExists() return true end
    function UnitCanAttack() return true end
    function UnitIsPlayer() return false end
    function UnitIsDead() return false end
    function UnitName() return "Palemane Tanner" end
    function UnitSelectionColor() return 1, 0, 0 end
    C_QuestLog.UnitIsRelatedToActiveQuest = function() return true end
    local e0 = #NA.errors
    NA.db.markQuestMobs = true; NA.db.showNameplates = false; NA.QuestMobMarker.UpdateUnit("nameplate1")
    NA.db.showNameplates = true; NA.QuestMobMarker.UpdateUnit("nameplate1")
    NA.db.markQuestMobs = false; NA.QuestMobMarker.UpdateUnit("nameplate1")
    out[#out+1] = "marker modes: new errors=" .. (#NA.errors - e0)
    -- tapped by another player: mark yes, quest added no (unless the option is off)
    C_TooltipInfo = { GetUnit = function() return { lines = { { type = 17, leftText = "Tapped Quest" } } } end }
    Enum = Enum or {}; Enum.TooltipDataLineType = { QuestTitle = 17 }
    function UnitGUID() return "guid-1" end
    NA.db.markQuestMobs = true; NA.db.mobAddsQuest = true
    function UnitIsTapDenied() return true end
    NA.db.ignoreTapped = true;  NA.QuestMobMarker.UpdateUnit("nameplate1")
    local t1 = tostring(NA.QuestMobMarker.IsQuestNear("Tapped Quest"))
    NA.db.ignoreTapped = false; NA.QuestMobMarker.UpdateUnit("nameplate1")
    local t2 = tostring(NA.QuestMobMarker.IsQuestNear("Tapped Quest"))
    function UnitIsTapDenied() return false end
    out[#out+1] = "tapped: ignoreOn->near=" .. t1 .. " ignoreOff->near=" .. t2
    -- dead: no scanning, no sound, no "near" quest; alive again: back to normal
    C_TooltipInfo = { GetUnit = function() return { lines = { { type = 17, leftText = "Ghost Quest" } } } end }
    NA.db.soundQuestMob = true
    UnitIsDeadOrGhost = function() return true end
    local sc0 = soundCalls; NA.QuestMobMarker.UpdateUnit("nameplate1")
    local d1 = tostring(NA.QuestMobMarker.IsQuestNear("Ghost Quest")) .. "/sound=" .. (soundCalls - sc0)
    UnitIsDeadOrGhost = function() return false end
    NA.QuestMobMarker.UpdateUnit("nameplate1")
    local d2 = tostring(NA.QuestMobMarker.IsQuestNear("Ghost Quest"))
    UnitIsDeadOrGhost = nil
    out[#out+1] = "mobs while dead (want false/sound=0 then true): " .. d1 .. " then " .. d2
    -- quiet: flying -> no near quest / sound; city -> also list folds and opens again when leaving
    local flying = true; UnitOnTaxi = function() return flying end
    sc0 = soundCalls; NA.QuestMobMarker.UpdateUnit("nameplate1")
    local qf = tostring(NA.QuestMobMarker.IsQuestNear("Ghost Quest")) .. "/sound=" .. (soundCalls - sc0)
    NA.db.quietFlying = false; local qf2 = tostring(NA.QuestMobMarker.IsQuestNear("Ghost Quest")); NA.db.quietFlying = true
    NA.db.collapsedAll = false; NA.Quiet.Check(); local qfl = tostring(NA.db.collapsedAll)
    local keepF = _G.mockFocus; _G.mockFocus = 0; NA.Tracker.Refresh(); _G.mockFocus = 0; NA.Tracker.Refresh()
    out[#out+1] = "no auto focus while flying (want 0): " .. tostring(_G.mockFocus); _G.mockFocus = keepF; NA.Tracker.Refresh()
    flying = false; NA.Quiet.Check(); NA.Tracker.Refresh(); qfl = qfl .. "/" .. tostring(NA.db.collapsedAll)
    out[#out+1] = "list folds while flying (want true/false): " .. qfl
    -- landing with the list folded by hand before the flight: opens too (user decision 2026-11-11)
    NA.db.collapsedAll = true; flying = true; NA.Quiet.Check(); flying = false; NA.Quiet.Check(); NA.Tracker.Refresh()
    out[#out+1] = "landing opens a folded list (want false): " .. tostring(NA.db.collapsedAll)
    local realBest = C_Map.GetBestMapForUnit
    NA.db.collapsedAll = false
    C_Map.GetBestMapForUnit = function() return 1454 end; NA.Quiet.Check()
    local qc1 = tostring(NA.db.collapsedAll) .. "/" .. tostring(NA.Quiet.Mobs())
    C_Map.GetBestMapForUnit = realBest; NA.Quiet.Check(); NA.Tracker.Refresh()
    local qc2 = tostring(NA.db.collapsedAll) .. "/" .. tostring(NA.Quiet.Mobs())
    C_Map.GetBestMapForUnit = function() return 1454 end; NA.Quiet.Check()
    NA.Tracker.header:GetScript("OnClick")(NA.Tracker.header)   -- opened by hand in the city
    NA.Tracker.header:GetScript("OnClick")(NA.Tracker.header)   -- and folded by hand again
    C_Map.GetBestMapForUnit = realBest; NA.Quiet.Check()
    local qc3 = tostring(NA.db.collapsedAll)
    NA.db.collapsedAll = false; UnitOnTaxi = nil; NA.Quiet.Check()
    out[#out+1] = "quiet flying (want false/sound=0, off->true): " .. qf .. ", " .. qf2
    out[#out+1] = "quiet city (want true/true, false/false, by hand stays true): " .. qc1 .. ", " .. qc2 .. ", " .. qc3
    do -- dead / ghost: the list folds like on a flight, opens again when you come back to life
        local realD = UnitIsDeadOrGhost; local isDead = true
        UnitIsDeadOrGhost = function() return isDead end
        NA.db.collapsedAll = false; NA.Quiet.Check(); NA.Tracker.Refresh(); local dl = tostring(NA.db.collapsedAll)
        isDead = false; NA.Quiet.Check(); NA.Tracker.Refresh(); dl = dl .. "/" .. tostring(NA.db.collapsedAll)
        UnitIsDeadOrGhost = realD; NA.Quiet.Check()
        out[#out+1] = "list folds while dead (want true/false): " .. dl
    end
    -- mob mark look: colour by the mob's level (player 6), progress from the tooltip or the quest lines
    local mobLv = 9
    UnitLevel = function(u) if u == "player" then return 6 end return mobLv end
    local ML, QCc = NA.MobLook, NA.QuestColor
    local function mc() local c = ML.ColorFor("nameplate1"); for k, v in pairs(QCc.COLORS) do if v == c then return k end end; return tostring(c) end
    local m1 = mc(); mobLv = -1; local m2 = mc(); mobLv = 6; local m3 = mc()
    NA.db.mobColorsCustom = true; mobLv = 8; local m4 = mc(); NA.db.mobColorsCustom = false
    NA.db.mobColors = false; local m5 = mc(); NA.db.mobColors = true
    UnitLevel = function(u) if u == "player" then return 13 end return mobLv end
    mobLv = 10; local m6 = mc(); mobLv = 11; local m7 = mc(); mobLv = 7; local m8 = mc()
    UnitLevel = function(u) if u == "player" then return 6 end return mobLv end
    out[#out+1] = "mob colours me 13 (want 10=green, 11=yellow, 7=grey): " .. m6 .. "," .. m7 .. "," .. m8
    C_TooltipInfo = { GetUnit = function() return { lines = { { type = 17, leftText = "Tanner Quest" }, { type = 8, leftText = "Palemane Tanner slain: 2/7" } } } end }
    local e1 = #NA.errors; NA.QuestMobMarker.UpdateUnit("nameplate1")
    local p1 = ML.ProgressFor("nameplate1", { { title = "Tanner Quest", progress = "2/7" } }, { "Tanner Quest" })
    local p2 = ML.ProgressFor("nameplate1", {}, { "Mazzranache" })
    NA.db.mobProgress = false; local p3 = tostring(ML.ProgressFor("nameplate1", { { title = "Tanner Quest", progress = "2/7" } }, { "Tanner Quest" })); NA.db.mobProgress = true
    C_TooltipInfo = nil; UnitLevel = nil
    out[#out+1] = "mob colours (want orange,red,yellow,orange,nil): " .. m1 .. "," .. m2 .. "," .. m3 .. "," .. m4 .. "," .. m5 .. " errors=" .. (#NA.errors - e1)
    out[#out+1] = "mob progress (want 2/7, nil, nil): " .. tostring(p1) .. ", " .. tostring(p2) .. ", " .. p3
    C_TooltipInfo = nil
    local Z, D = NA.Filters.list[1], NA.Filters.list[2]
    local s1 = tostring(NA.Filters.IsEnabled(Z)) .. "/" .. tostring(NA.Filters.IsEnabled(D))
    NA.Filters.SetEnabled(Z, true)
    local s2 = tostring(NA.Filters.IsEnabled(Z)) .. "/" .. tostring(NA.Filters.IsEnabled(D))
    NA.Filters.SetEnabled(D, true)
    local s3 = tostring(NA.Filters.IsEnabled(Z)) .. "/" .. tostring(NA.Filters.IsEnabled(D))
    NA.Filters.SetEnabled(D, false)
    local s4 = tostring(NA.Filters.IsEnabled(Z)) .. "/" .. tostring(NA.Filters.IsEnabled(D))
    NA.db.filters.zone = true; NA.db.filters.distance = true  -- both on in old saved settings
    NA.Filters.Apply({})
    local s5 = tostring(NA.Filters.IsEnabled(Z)) .. "/" .. tostring(NA.Filters.IsEnabled(D))
    NA.Filters.SetEnabled(D, true)
    out[#out+1] = "zone/dist: start=" .. s1 .. " zoneOn=" .. s2 .. " distOn=" .. s3 .. " distOff=" .. s4 .. " bothSaved->" .. s5
    -- quest-complete sound: nothing at first look, one sound when a quest turns complete, none again
    local before = soundCalls
    NA.Tracker.Refresh()
    local same = soundCalls - before
    mocklog[1].complete = true
    NA.Tracker.Refresh()
    local after = soundCalls - before
    NA.Tracker.Refresh()
    local again = soundCalls - before
    out[#out+1] = "complete sound: unchanged=" .. same .. " afterComplete=" .. after .. " afterAgain=" .. again
    local pg = {}
    for _, k in ipairs(NA.Options.order) do pg[#pg+1] = NA.Options.pages[k].label end
    out[#out+1] = "pages: " .. table.concat(pg, " | ")
    -- list layout: width, background, unlocked outline, saved position, scroll
    local Lay = NA.ListLayout
    NA.db.listWidth = 420; NA.db.listBackground = true; NA.db.listOpacity = 30; NA.db.listLocked = false
    Lay.ApplyLook(); NA.Tracker.Refresh()
    out[#out+1] = "layout: width=" .. NA.Tracker.frame:GetWidth() .. " headerW=" .. NA.Tracker.header:GetWidth() .. " blockW=" .. NA.Tracker.section.blocks[1].frame:GetWidth() .. " locked=" .. tostring(Lay.IsLocked())
    -- old save (from the bottom-left) becomes "from the nearest corner"; screen 1920x1080 in this test
    UIParent.GetWidth = function() return 1920 end; UIParent.GetHeight = function() return 1080 end
    NA.db.listPos = { right = 1850, top = 680 }; Lay.ApplyPosition()
    local lp = NA.db.listPos
    local pos1 = tostring(lp.vert) .. lp.side .. " " .. lp.x .. "," .. lp.y
    local c2 = Lay.CornerPos(500, 200, 260)
    out[#out+1] = "position corners (want TOPRIGHT -70,-400 / BOTTOMLEFT 240,200): " .. pos1 .. " / " .. c2.vert .. c2.side .. " " .. c2.x .. "," .. c2.y
    Lay.events:GetScript("OnEvent")(Lay.events, "DISPLAY_SIZE_CHANGED")
    Lay.ResetPosition()
    out[#out+1] = "position reset: " .. tostring(NA.db.listPos == nil)
    NA.db.listMaxHeight = 150; NA.db.listWidth = 100  -- out-of-range values are cut to the limits
    out[#out+1] = "limits: width=" .. Lay.Width() .. " maxHeight=" .. Lay.MaxHeight()
    NA.Options.SelectPage("interface")
    out[#out+1] = "interface page ok"
    Lay.ShowPreview(true); NA.db.listWidth = 300; NA.db.listMaxHeight = 150; Lay.UpdatePreview(); Lay.ShowPreview(false)
    out[#out+1] = "preview ok: " .. tostring(Lay.preview ~= nil)
    -- scale and text size: out-of-range values are cut, applying them works, window scale applies
    NA.db.listScale = 500; NA.db.listFontSize = 30
    out[#out+1] = "scale/font limits: scale=" .. Lay.Scale() .. " font=" .. Lay.FontSize()
    NA.db.listScale = 130; NA.db.listFontSize = 14; NA.db.optionsScale = 90
    Lay.ApplyScale(); NA.Options.ApplyScale(); NA.Tracker.Refresh()
    out[#out+1] = "scale applied: ok"
    out[#out+1] = "itemsShown=" .. tostring(NA.Tracker.itemsShown)
    local order = {}
    for i, b in ipairs(NA.Tracker.section.blocks) do if b.frame:IsShown() then order[#order+1] = b.quest.title end end
    out[#out+1] = "order: " .. table.concat(order, " > ")
    -- ready-to-turn-in quests: shown within the distance, always after the open ones, closest first
    NA.db.distanceYards = 1000; NA.db.sortByDistance = true
    NA.Tracker.Refresh()
    local order2 = {}
    for _, q in ipairs(NA.DistanceSort.Apply(NA.Filters.Apply(NA.Tracker.allQuests))) do
        order2[#order2+1] = q.title .. (q.isComplete and "(done)" or "")
    end
    out[#out+1] = "order 1000y: " .. table.concat(order2, " > ")
    -- auto focus: closest open quest; a quest focused by hand is kept; a cleared focus stays cleared
    -- (in the mock only quest 2 is still open; 1 and 3 are ready to turn in)
    NA.Tracker.Refresh(); local f1 = _G.mockFocus
    _G.mockFocus = 3; NA.Tracker.Refresh(); NA.Tracker.Refresh(); local f2 = _G.mockFocus   -- ready quest by hand: kept
    _G.mockFocus = 0; NA.Tracker.Refresh(); local f3 = _G.mockFocus   -- cleared by hand: stays cleared
    NA.db.autoFocusNearest = false; _G.mockFocus = 3; NA.Tracker.Refresh(); local f4 = _G.mockFocus
    NA.db.autoFocusNearest = true
    -- arrow: points to the focused quest; hides when arrived / no focus
    GetPlayerFacing = function() return 0 end
    _G.mockFocus = 2; NA.Arrow.Update()
    local a1 = tostring(NA.Arrow.frame:IsShown()) .. " " .. tostring(NA.Arrow.dist:GetText())
    -- combat: hidden while fighting; back at once, or after the wait when "Wait after combat" is on
    local ce = NA.ArrowCombat.events
    local function sh() NA.Arrow.Update(); return tostring(NA.Arrow.frame:IsShown()) end
    ce:GetScript("OnEvent")(ce, "PLAYER_REGEN_DISABLED"); local k1 = sh()
    ce:GetScript("OnEvent")(ce, "PLAYER_REGEN_ENABLED"); local k2 = sh()
    NA.db.arrowCombatWait = true; NA.db.arrowCombatDelay = 30
    ce:GetScript("OnEvent")(ce, "PLAYER_REGEN_DISABLED"); ce:GetScript("OnEvent")(ce, "PLAYER_REGEN_ENABLED"); local k3 = sh()
    local ct = GetTime; GetTime = function() return ct() + 31 end; local k4 = sh(); GetTime = ct
    NA.db.arrowHideCombat = false; ce:GetScript("OnEvent")(ce, "PLAYER_REGEN_DISABLED"); local k5 = sh()
    ce:GetScript("OnEvent")(ce, "PLAYER_REGEN_ENABLED")
    NA.db.arrowHideCombat, NA.db.arrowCombatWait = true, false; GetTime = function() return ct() + 1000 end; sh(); GetTime = ct
    -- dead: not released = hidden; ghost = points to the corpse (map 4000x3000, corpse 0.5,0.55 = 150 yd south)
    local dead, ghost = false, false
    UnitIsDeadOrGhost = function() return dead or ghost end
    UnitIsGhost = function() return ghost end
    C_DeathInfo = { GetCorpseMapPosition = function() return { GetXY = function() return 0.5, 0.55 end } end }
    dead = true; local g1 = sh()
    dead, ghost = false, true; local g2 = sh() .. " " .. tostring(NA.Arrow.dist:GetText()) .. " " .. tostring(NA.Arrow.title:GetText())
    ghost = false; local g3 = sh() .. " " .. tostring(NA.Arrow.title:GetText())
    ghost = true; NA.db.arrowCorpse = false; local g4 = sh(); NA.db.arrowCorpse = true
    C_DeathInfo.GetCorpseMapPosition = function() return { GetXY = function() return 0.5, 0.515 end } end -- 45 yd
    local g5 = sh(); NA.db.arrowCorpseYards = 50; local g6 = sh(); NA.db.arrowCorpseYards = nil
    -- died in a fight with "Wait after combat" on: the corpse arrow shows at once
    C_DeathInfo.GetCorpseMapPosition = function() return { GetXY = function() return 0.5, 0.55 end } end
    NA.db.arrowCombatWait = true; ce:GetScript("OnEvent")(ce, "PLAYER_REGEN_DISABLED"); ce:GetScript("OnEvent")(ce, "PLAYER_REGEN_ENABLED")
    local g7 = sh(); NA.db.arrowCombatWait = false
    ghost = false; GetTime = function() return ct() + 2000 end; sh(); GetTime = ct
    out[#out+1] = "corpse right after combat with wait (want true): " .. g7
    -- quest area: player at 0.5,0.5 on a 4000x3000 map; quest 2's area = x 0.51..0.60 (40 yd east of you)
    local realCF = CreateFrame
    local areaFrom = 0.51
    CreateFrame = function(kind, ...)
        local f = realCF(kind, ...)
        if kind == "QuestPOIFrame" then
            f.DrawBlob = function() end
            f.UpdateMouseOverTooltip = function(_, x, y) if x >= areaFrom and x <= 0.60 then return 2, 1 end return nil end
        end
        return f
    end
    NA.QuestArea.Reset(true); _G.mockFocus = 2
    NA.db.arrowAreaYards = 0; local ar1 = sh()                -- outside, no margin: arrow shows
    NA.db.arrowAreaYards = 60; NA.QuestArea.Reset(); local ar2 = sh()   -- 40 yd from the area, margin 60: hidden
    areaFrom = 0.53; NA.QuestArea.Reset(); local ar3 = sh()    -- area now 120 yd away: back at once
    areaFrom = 0.40; NA.QuestArea.Reset(); local ar4 = sh()    -- inside: hidden
    NA.db.arrowUseArea = false; areaFrom = 0.53; NA.QuestArea.Reset(); local ar5 = sh(); NA.db.arrowUseArea = nil
    CreateFrame = realCF; NA.QuestArea.Reset(true); NA.db.arrowAreaYards = nil
    out[#out+1] = "arrow area (want true/false/true/false, off->false: arrival kept, old rules): " .. ar1 .. "/" .. ar2 .. "/" .. ar3 .. "/" .. ar4 .. ", " .. ar5
    out[#out+1] = "arrow dead (want false / true 150 yd Your corpse / true Mazzranache): " .. g1 .. " / " .. g2 .. " / " .. g3
    out[#out+1] = "corpse options (want off=false / 45yd,hide30=true / hide50=false): " .. g4 .. " / " .. g5 .. " / " .. g6
    out[#out+1] = "arrow combat (want false/true/false/true/true): " .. k1 .. "/" .. k2 .. "/" .. k3 .. "/" .. k4 .. "/" .. k5
    -- quest colours by difficulty (player level 6 in this test)
    UnitLevel = function() return 6 end
    local QC = NA.QuestColor
    local function cname(c) for k, v in pairs(QC.COLORS) do if v == c then return k end end return c == QC.GOLD and "gold" or "?" end
    local function col(lv, done) return cname(QC.For({ level = lv, isComplete = done })) end
    local q1 = col(12) .. "," .. col(9) .. "," .. col(6) .. "," .. col(3) .. "," .. col(1) .. "," .. col(12, true)
    NA.db.questColorsCustom = true; NA.db.questColorRed = 2; NA.db.questColorGrey = 4
    local q2 = col(8) .. "," .. col(7) .. "," .. col(4) .. "," .. col(3) .. "," .. col(2)
    NA.db.questColorsCustom, NA.db.questColorRed, NA.db.questColorGrey = false, 5, 8
    NA.db.questColors = false; local q3 = col(12); NA.db.questColors = true
    local q4
    do
        local realQDC = GetQuestDifficultyColor
        GetQuestDifficultyColor = function() return { r = 1, g = 0.82, b = 0 } end -- Forever: -3 = yellow
        UnitLevel = function() return 17 end
        q4 = col(14) .. "," .. col(15) .. "," .. tostring(QC.Tier({ questID = 1, level = 14 }))
        GetQuestDifficultyColor = realQDC; UnitLevel = function() return 6 end
    end
    NA.Tracker.Refresh()
    out[#out+1] = "quest colours game (want red,orange,yellow,green,grey,gold): " .. q1
    out[#out+1] = "quest colours custom red+2 grey-4 (want red,yellow,yellow,green,grey): " .. q2
    out[#out+1] = "quest colours off (want gold): " .. q3
    out[#out+1] = "quest colours classic rules, lv17 (want green,yellow,2): " .. q4
    _G.mockFocus = 0; NA.Arrow.Update()
    local a2 = tostring(NA.Arrow.frame:IsShown())
    NA.db.arrowLocked = false; NA.Arrow.ApplyLook(); local a3 = tostring(NA.Arrow.frame:IsShown())
    NA.db.arrowLocked = true; NA.Arrow.ApplyLook(); _G.mockFocus = 3
    NA.Arrow.driver:GetScript("OnUpdate")(nil, 1)
    for _, st in ipairs(NA.Arrow.STYLES) do for _, c in ipairs(NA.Arrow.COLORS) do
        NA.db.arrowStyle, NA.db.arrowColor = st.key, c.key; NA.Arrow.ApplyStyle() end end
    NA.db.arrowSize = 500; out[#out+1] = "arrow styles ok, size limit=" .. NA.Arrow.Size()
    NA.db.arrowSize, NA.db.arrowStyle, NA.db.arrowColor = nil, nil, nil; NA.Arrow.ApplyStyle()
    -- progress = arrived: hidden although far away; comes back only far + after the wait
    _G.mockFocus = 2; NA.Arrow.Update(); local p1 = tostring(NA.Arrow.frame:IsShown())
    NA.Arrow.Activity(2, "test"); NA.Arrow.Update(); local p2 = tostring(NA.Arrow.frame:IsShown())
    NA.db.arrowReturnYards = 30; NA.db.arrowArriveYards = 10; NA.db.arrowWaitSeconds = 0 -- quest 2 is 40 yd away
    local t0 = GetTime; GetTime = function() return t0() + 1000 end
    NA.Arrow.Update(); local p3 = tostring(NA.Arrow.frame:IsShown()); GetTime = t0
    NA.db.arrowReturnYards, NA.db.arrowArriveYards, NA.db.arrowWaitSeconds = nil, nil, nil
    NA.Arrow.CheckProgress(); NA.Arrow.CheckProgress()
    out[#out+1] = "arrow progress (want true/false/true): " .. p1 .. "/" .. p2 .. "/" .. p3
    -- quest gets done while "arrived": the arrow must guide again (to the turn-in)
    _G.mockFocus = 2; NA.Arrow.CheckProgress(); NA.Arrow.Activity(2, "test"); NA.Arrow.Update()
    local c1 = tostring(NA.Arrow.frame:IsShown())
    _G.mocklog[2].complete = true; NA.Arrow.CheckProgress(); NA.Arrow.Update()
    local c2 = tostring(NA.Arrow.frame:IsShown()); _G.mocklog[2].complete = false
    out[#out+1] = "arrow after quest done (want false/true): " .. c1 .. "/" .. c2
    out[#out+1] = "arrow (want shown/hidden/unlocked shown): " .. a1 .. " / " .. a2 .. " / " .. a3
    -- beyond the distance limit: still focuses the closest open quest (list may hide it)
    NA.db.distanceYards = 100; _G.mockFocus = 0; NA.Tracker.Refresh(); NA.Tracker.Refresh()
    local f5 = _G.mockFocus; NA.db.distanceYards = 1000
    -- turn-ins count too: ready quest 1 moved to ~20 yd, open quest 2 at ~40 yd
    local oldMap = C_QuestLog.GetQuestsOnMap
    -- the map info is cached per GetTime(): make the fake clock always move on (os.clock may not)
    local tick = 5000; GetTime = function() tick = tick + 0.01; return tick end
    C_QuestLog.GetQuestsOnMap = function() return { {questID = 1, x = 0.505, y = 0.5}, {questID = 2, x = 0.51, y = 0.5}, {questID = 3, x = 0.65, y = 0.5} } end
    local function fresh() NA.db.autoFocusNearest = false; NA.Tracker.Refresh(); NA.db.autoFocusNearest = true; _G.mockFocus = 0; NA.Tracker.Refresh() end
    NA.db.autoFocusTurnIns = false; fresh(); local f6 = _G.mockFocus
    NA.db.autoFocusTurnIns = true; fresh(); local f7 = _G.mockFocus
    NA.db.autoFocusTurnIns = false; C_QuestLog.GetQuestsOnMap = oldMap; fresh()
    out[#out+1] = "turn-ins (want 2 then 1): " .. tostring(f6) .. " then " .. tostring(f7)
    out[#out+1] = "auto focus (want 2/3/0/3): " .. f1 .. "/" .. f2 .. "/" .. f3 .. "/" .. f4 .. " | beyond limit (want 2 or 0-cleared): " .. f5
    do -- only within the distance: quest 2 is ~40 yd away. 30 yd = our focus goes away; option off = closest
    NA.db.distanceYards = 1000; fresh(); local r1 = _G.mockFocus
    NA.db.distanceYards = 30; NA.Tracker.Refresh(); local r2 = _G.mockFocus
    NA.db.autoFocusInRange = false; NA.Tracker.Refresh(); local r3 = _G.mockFocus
    NA.db.autoFocusInRange = nil; NA.db.distanceYards = 1000; NA.Tracker.Refresh()
    out[#out+1] = "auto focus within the distance (want 2/0, off->2): " .. r1 .. "/" .. r2 .. ", " .. r3
    end
    do -- easier first: quest 2 (red, closer) and quest 1 (yellow, a bit further), both open
        local oldMap, oUL, L = C_QuestLog.GetQuestsOnMap, UnitLevel, _G.mocklog
        local c1, l2 = L[1].complete, L[2].level
        L[1].complete = false; L[2].level = 16; UnitLevel = function() return 8 end
        C_QuestLog.GetQuestsOnMap = function() return { {questID = 1, x = 0.51, y = 0.5}, {questID = 2, x = 0.505, y = 0.5}, {questID = 3, x = 0.65, y = 0.5} } end
        fresh(); local e1 = _G.mockFocus
        NA.db.autoFocusEasyFirst = false; fresh(); local e2 = _G.mockFocus
        NA.db.autoFocusEasyFirst = nil; L[2].level = 8; L[1].level = 3; fresh(); local e3 = _G.mockFocus -- further grey vs yellow
        local low = tostring(NA.QuestColor.IsLowLevel({ questID = 1, level = 3 })) .. "/" .. tostring(NA.QuestColor.IsLowLevel({ questID = 2, level = 8 }))
        L[1].complete, L[2].level, L[1].level = c1, l2, 8; UnitLevel = oUL; C_QuestLog.GetQuestsOnMap = oldMap; fresh()
        out[#out+1] = "auto focus easier first (want 1, off->2, grey vs yellow->1): " .. e1 .. ", " .. e2 .. ", " .. e3 .. " | low level (want true/false): " .. low
    end
    -- quick buttons on the title: arrow / distance / zone
    local HT = NA.HeaderToggles
    local function st() local z, d
        for _, f in ipairs(NA.Filters.list) do if f.id == "zone" then z = NA.Filters.IsEnabled(f) elseif f.id == "distance" then d = NA.Filters.IsEnabled(f) end end
        return string.format("arrow=%s dist=%s zone=%s", tostring(NA.Arrow.IsOn()), tostring(d), tostring(z)) end
    local hb = {}; for _, b in ipairs(HT.buttons) do hb[b.def.key] = b; b:GetScript("OnEnter")(b); b:GetScript("OnLeave")(b) end
    local h0 = st()
    hb.arrow:GetScript("OnClick")(hb.arrow); local h1 = st()
    hb.zone:GetScript("OnClick")(hb.zone); local h2 = st()
    hb.distance:GetScript("OnClick")(hb.distance); local h3 = st()
    hb.distance:GetScript("OnClick")(hb.distance); local h4 = st()
    hb.arrow:GetScript("OnClick")(hb.arrow); local h5 = st()
    local dg0 = tostring(NA.Filters.IsEnabled(NA.DungeonFilter))
    hb.dungeon:GetScript("OnClick")(hb.dungeon); local dgb1 = tostring(NA.Filters.IsEnabled(NA.DungeonFilter))
    hb.dungeon:GetScript("OnClick")(hb.dungeon); local dgb2 = tostring(NA.Filters.IsEnabled(NA.DungeonFilter))
    out[#out+1] = "dungeon button (want true/false/true): " .. dg0 .. "/" .. dgb1 .. "/" .. dgb2
    out[#out+1] = "header buttons: " .. #HT.buttons .. " | start " .. h0 .. " | arrow " .. h1 .. " | zone " .. h2 .. " | dist " .. h3 .. " | dist " .. h4 .. " | arrow " .. h5
    -- info box on mouse-over: print what it says for each quest
    local cap = {}
    local tt = GameTooltip
    local oA, oD = tt.AddLine, tt.AddDoubleLine
    tt.AddLine = function(_, t) cap[#cap+1] = "    " .. tostring(t) end
    tt.AddDoubleLine = function(_, l, r) cap[#cap+1] = "    " .. tostring(l) .. "   [" .. tostring(r) .. "]" end
    for _, b in ipairs(NA.Tracker.section.blocks) do
        if b.quest then cap[#cap+1] = "  --- box:"; NA.Actions.ShowTooltip(b.titleBtn, b.quest) end
    end
    tt.AddLine, tt.AddDoubleLine = oA, oD
    out[#out+1] = "quest info box:" .. string.char(10) .. table.concat(cap, string.char(10))
    -- quest object tooltip: "7/8" read from its lines; a mob (unit) or our own buttons don't count
    local lines = { "Smooth Boulder", "Rocks to Rests", " - Smooth Boulder: 7/8" }
    local ft = { NumLines = function() return #lines end, GetName = function() return "FakeTip" end,
                 IsShown = function() return true end, GetUnit = function() return nil end, GetItem = function() return nil end,
                 GetOwner = function() return UIParent end }
    for i = 1, 3 do _G["FakeTipTextLeft" .. i] = { GetText = function() return lines[i] end } end
    GetCursorPosition = function() return 500, 400 end
    local op1 = tostring(NA.ObjectProgress.ReadProgress(ft))
    NA.ObjectProgress.Refresh(ft)
    do -- mouse left the object: the tooltip fades out, the label must go (user report)
        local realUE = UnitExists; UnitExists = function() return false end
        NA.ObjectProgress.Refresh(ft); local s1 = tostring(NA.ObjectProgress.IsLabelShown())
        ft.GetAlpha = function() return 0.5 end; NA.ObjectProgress.Refresh(ft); local s2 = tostring(NA.ObjectProgress.IsLabelShown())
        ft.GetAlpha = function() return 1 end; NA.ObjectProgress.Refresh(ft); local s3 = tostring(NA.ObjectProgress.IsLabelShown())
        NA.ObjectProgress.SetFading(true); NA.ObjectProgress.Refresh(ft); local s4 = tostring(NA.ObjectProgress.IsLabelShown())
        NA.ObjectProgress.SetFading(false); ft.GetAlpha = nil
        UnitExists = realUE
        out[#out+1] = "object label fading out (want true/false/true/false): " .. s1 .. "/" .. s2 .. "/" .. s3 .. "/" .. s4
    end
    lines[3] = " - Smooth Boulder: 8/8"; local op2, op2d = NA.ObjectProgress.ReadProgress(ft)
    ft.GetOwner = function() return NA.Tracker.header end; NA.ObjectProgress.Refresh(ft)
    -- dungeon filter: quest 2 marked as a dungeon quest by the game
    C_QuestLog.GetQuestTagInfo = function(id) if id == 2 then return { tagID = 81, tagName = "Dungeon" } end return nil end
    local function shows2()
        for _, q in ipairs(NA.Filters.Apply(NA.Tracker.allQuests)) do if q.questID == 2 then return "shown" end end
        return "hidden"
    end
    local dg1 = shows2() .. "/" .. tostring(NA.DungeonFilter.Hides(2))
    NA.db.dungeonOnlyInside = false
    IsInInstance = function() return true, "party" end; local dg2 = shows2(); IsInInstance = nil
    NA.db.dungeonOnlyInside = nil
    NA.Filters.SetEnabled(NA.DungeonFilter, false); local dg3 = shows2(); NA.Filters.SetEnabled(NA.DungeonFilter, true)
    C_QuestLog.GetQuestTagInfo = nil
    -- focused by hand: first in the list, even when a filter hides it
    local function firstID() return NA.Tracker.section.blocks[1] and NA.Tracker.section.blocks[1].questID end
    NA.db.collapsedAll = false
    _G.mockFocus = 1; NA.Tracker.Refresh(); NA.Tracker.Refresh(); local ff1 = tostring(firstID())
    C_QuestLog.GetQuestTagInfo = function(id) if id == 1 then return { tagID = 81 } end return nil end
    NA.Tracker.Refresh(); local ff2 = tostring(firstID()) .. "/" .. tostring(NA.Tracker.questCount)
    NA.db.focusedFirst = false; NA.Tracker.Refresh(); local ff3 = tostring(firstID()); NA.db.focusedFirst = nil
    C_QuestLog.GetQuestTagInfo = function(id) if id == 2 then return { tagID = 81, tagName = "Dungeon" } end return nil end
    out[#out+1] = "focused first (want 1, 1 even as dungeon, off->not 1): " .. ff1 .. ", " .. ff2 .. ", " .. ff3
    -- a focus of yours while the distances are unknown is still yours (was missed - user report)
    local realGet = NA.MapInfo.Get
    NA.MapInfo.Get = function() return { ok = false } end
    _G.mockFocus = 3; NA.Tracker.Refresh()
    local mf = tostring(NA.AutoFocus.ManualID()) .. "/" .. tostring(firstID())
    NA.MapInfo.Get = realGet; NA.Tracker.Refresh()
    mf = mf .. "/" .. tostring(NA.AutoFocus.ManualID())
    out[#out+1] = "manual focus with no distances (want 3/3/3): " .. mf
    do -- dead: no auto focus; a focus the game drops comes back; yours kept after /reload (user report)
        local realDead = UnitIsDeadOrGhost
        _G.mockFocus = 3; NA.Tracker.Refresh(); NA.Tracker.Refresh()
        UnitIsDeadOrGhost = function() return true end
        _G.mockFocus = 0; NA.Tracker.Refresh(); NA.Tracker.Refresh(); local d1 = tostring(_G.mockFocus)
        UnitIsDeadOrGhost = function() return false end
        NA.Tracker.Refresh(); local d2 = tostring(_G.mockFocus) .. "/" .. tostring(NA.AutoFocus.ManualID())
        env.loadFile(MOCK_ROOT .. "/Quests/AutoFocus.lua"); NA.Tracker.Refresh(); NA.Tracker.Refresh()
        local d3 = tostring(_G.mockFocus) .. "/" .. tostring(NA.AutoFocus.ManualID())
        env.loadFile(MOCK_ROOT .. "/Quests/AutoFocus.lua"); _G.mockFocus = 0; NA.Tracker.Refresh(); NA.Tracker.Refresh()
        local d4 = tostring(_G.mockFocus) .. "/" .. tostring(NA.AutoFocus.ManualID())
        UnitIsDeadOrGhost = realDead
        out[#out+1] = "dead / reload (want 0, 3/3, 3/3, 3/3): " .. d1 .. ", " .. d2 .. ", " .. d3 .. ", " .. d4
    end
    -- inside a dungeon: only its quests even with the skull off (user report); option off = filters as usual
    local all = NA.Tracker.allQuests
    local dz = "Ragefire Chasm"
    local oldZ1, oldZ2 = all[1].zone, all[2].zone
    all[1].zone, all[2].zone = dz, dz
    local nIn = 2
    IsInInstance = function() return true, "party" end
    GetInstanceInfo = function() return dz end
    NA.Filters.SetEnabled(NA.DungeonFilter, false)
    local v1 = NA.Filters.Apply(all); local n1 = #v1 .. "/" .. tostring(NA.Filters.narrowed)
    NA.db.dungeonOnlyInside = false
    local v2 = NA.Filters.Apply(all); local n2 = tostring(NA.Filters.narrowed)
    NA.db.dungeonOnlyInside = nil; NA.Filters.SetEnabled(NA.DungeonFilter, true)
    IsInInstance = nil; GetInstanceInfo = nil; all[1].zone, all[2].zone = oldZ1, oldZ2
    out[#out+1] = "dungeon only inside, skull off (want " .. nIn .. "/true, off->false): " .. n1 .. ", " .. n2
    do -- inside: none of its quests = empty list; battleground counts; untracked quests of the place show
    IsInInstance = function() return true, "pvp" end
    GetInstanceInfo = function() return "Warsong Gulch" end
    local e1 = #NA.Filters.Apply(all) .. "/" .. tostring(NA.Filters.narrowed)
    local QL = C_QuestLog
    local oN, oI, oW, oL = QL.GetNumQuestLogEntries, QL.GetInfo, QL.GetNumQuestWatches, QL.GetLogIndexForQuestID
    local entries = { { isHeader = true, title = "Warsong Gulch" }, { questID = 1, title = "Dwarven Digging", level = 8 },
                      { questID = 2, title = "Mazzranache", level = 8 }, { isHeader = true, title = "Mulgore" },
                      { questID = 3, title = "Longwalker Malah", level = 9 } }
    QL.GetNumQuestLogEntries = function() return #entries end
    QL.GetInfo = function(i) return entries[i] end
    QL.GetLogIndexForQuestID = function(id) for i, e in ipairs(entries) do if e.questID == id then return i end end end
    QL.GetNumQuestWatches = function() return 1 end   -- only quest 1 tracked
    NA.db.collapsedAll = false; NA.Tracker.Refresh()
    local ids = {}; for _, b in ipairs(NA.Tracker.section.blocks) do if b.quest and b.frame:IsShown() then ids[#ids+1] = b.questID end end
    local e2 = table.concat(ids, ",")
    -- class quest: on top, above a quest you focused yourself, marked "(Class quest)"
    entries = { { isHeader = true, title = "Mulgore" }, { questID = 1, title = "Dwarven Digging", level = 8 },
                { questID = 2, title = "Mazzranache", level = 8 }, { isHeader = true, title = "Shaman" },
                { questID = 3, title = "Longwalker Malah", level = 9 } }
    QL.GetNumQuestWatches = oW
    IsInInstance = nil; GetInstanceInfo = nil
    local oUC = UnitClass; UnitClass = function() return "Shaman", "SHAMAN" end
    local keepF = _G.mockFocus; _G.mockFocus = 2; NA.Tracker.Refresh(); NA.Tracker.Refresh()
    local b1 = NA.Tracker.section.blocks[1]
    local c1 = tostring(b1 and b1.questID) .. "/" .. tostring(NA.Tracker.section.blocks[2] and NA.Tracker.section.blocks[2].questID)
        .. "/" .. tostring(b1 and b1.title:GetText() and b1.title:GetText():find("(Class quest)", 1, true) ~= nil)
    UnitClass = oUC
    out[#out+1] = "class quest on top of your focus (want 3/2/true): " .. c1
    QL.GetNumQuestLogEntries, QL.GetInfo, QL.GetNumQuestWatches, QL.GetLogIndexForQuestID = oN, oI, oW, oL
    _G.mockFocus = keepF; NA.Tracker.Refresh()
    out[#out+1] = "inside, nothing of it (want 0/true): " .. e1 .. " | battleground with an untracked quest (want 1 and 2): " .. e2
    end
    out[#out+1] = "dungeon filter (want hidden/true, inside shown, off shown): " .. dg1 .. ", " .. dg2 .. ", " .. dg3
    -- a mob's tooltip refilled without its unit (seen in game) must not show the label
    local realUE = UnitExists; UnitExists = function() return false end
    ft.GetOwner = function() return UIParent end; lines[1] = "Sunscale Lashtail"; lines[3] = " - Sunscale Lashtail slain: 3/8"
    ft.GetUnit = function() return "Sunscale Lashtail" end; NA.ObjectProgress.Refresh(ft)
    ft.GetUnit = function() return nil end; NA.ObjectProgress.Refresh(ft); local op3 = tostring(NA.ObjectProgress.IsLabelShown())
    lines[1] = "Smooth Boulder"; lines[3] = " - Smooth Boulder: 7/8"
    GameTooltip:GetScript("OnHide") -- (no real hide in the mock)
    UnitExists = realUE
    out[#out+1] = "object label after a mob tooltip (want false): " .. op3
    out[#out+1] = "object progress (want 7/8, 8/8 done=true): " .. op1 .. ", " .. tostring(op2) .. " done=" .. tostring(op2d)
    -- quest details window ("i" button), rewards, mouse-over box off
    GetNumQuestLogChoices = function() return 2 end
    GetQuestLogChoiceInfo = function(i) return "Choice " .. i, "icon" .. i, 1, 3, true end
    GetNumQuestLogRewards = function() return 1 end
    GetQuestLogRewardInfo = function(i) return "Reward", "iconR", 5, 1, true end
    GetQuestLogRewardMoney = function() return 12345 end
    GetQuestLogRewardXP = function() return 850 end
    GetQuestLogItemLink = function(k, i) return "|Hitem:1|h[" .. k .. i .. "]|h" end
    local selected = {}
    SelectQuestLogEntry = function(i) selected[#selected + 1] = i end
    GetQuestLogSelection = function() return 7 end
    NA.Tracker.Refresh()
    local QIW = NA.QuestInfoWindow
    local b1 = NA.Tracker.section.blocks[1]
    b1.info:GetScript("OnClick")(b1.info)
    local w1 = tostring(QIW.ShownID() == b1.questID)
    QIW.Refresh()
    local wt = {}
    for _, fs in ipairs(QIW.pools.heads) do if fs.fs:IsShown() then wt[#wt+1] = "#" .. fs.fs:GetText() end end
    for i = 1, QIW.pools.texts.used do wt[#wt+1] = QIW.pools.texts[i]:GetText() end
    for i = 1, QIW.pools.tiles.used do wt[#wt+1] = "[" .. QIW.pools.tiles[i].name:GetText() .. "]" end
    out[#out+1] = "details window: " .. table.concat(wt, " | ")
    local sz1 = QuestSiftInfoWindow:GetWidth() .. "x" .. QuestSiftInfoWindow:GetHeight()
    NA.db.questInfoWidth = 9999; NA.db.questInfoHeight = 300; QIW.Refresh()
    local sz2 = QuestSiftInfoWindow:GetWidth() .. "x" .. QuestSiftInfoWindow:GetHeight()
    NA.db.questInfoWidth, NA.db.questInfoHeight = nil, nil; QIW.Refresh()
    out[#out+1] = "details window size (want 360x480, 560x300): " .. sz1 .. ", " .. sz2
    out[#out+1] = "quest log selection put back (want ..,7): " .. table.concat(selected, ",")
    b1.info:GetScript("OnClick")(b1.info); local w2 = tostring(QIW.ShownID())
    local b2 = NA.Tracker.section.blocks[2]
    b1.info:GetScript("OnClick")(b1.info); b2.info:GetScript("OnClick")(b2.info)
    local w3 = tostring(QIW.ShownID() == b2.questID)
    NA.db.questInfoRewards = false; QIW.Refresh(); local w4 = tostring(QIW.pools.tiles.used); NA.db.questInfoRewards = true
    NA.db.questInfoScale = 500; NA.db.questInfoBackground = false; QIW.ApplyLook(); NA.db.questInfoScale = nil; NA.db.questInfoBackground = nil
    NA.db.questInfoButton = false; NA.Tracker.Refresh(); local w5 = tostring(b1.info:IsShown()); NA.db.questInfoButton = true; NA.Tracker.Refresh()
    b1.info:GetScript("OnClick")(b1.info); NA.db.questInfoEnabled = false; NA.Tracker.Refresh()
    local en1 = tostring(b1.info:IsShown()) .. "/" .. tostring(NA.QuestInfo.HoverOn()); NA.db.questInfoEnabled = nil; NA.Tracker.Refresh()
    out[#out+1] = "quest info disabled (want false/false): " .. en1
    QIW.Hide()
    out[#out+1] = "details window (want true/nil/true/0/false): " .. w1 .. "/" .. w2 .. "/" .. w3 .. "/" .. w4 .. "/" .. w5
    local shown = 0; local oShow = GameTooltip.Show; GameTooltip.Show = function() shown = shown + 1 end
    NA.db.questInfoHover = false; NA.Actions.ShowTooltip(b1.titleBtn, b1.quest); local hv1 = shown
    NA.db.questInfoHover = true; NA.Actions.ShowTooltip(b1.titleBtn, b1.quest); local hv2 = shown
    GameTooltip.Show = oShow
    out[#out+1] = "mouse-over box (want 0 then 1): " .. hv1 .. " then " .. hv2
    do -- the mouse-over box: what to do only, no story; points to the "i" window
        local txt = {}
        for _, q in ipairs(NA.Tracker.allQuests) do
            for _, e in ipairs(NA.QuestInfo.Build(q)) do txt[#txt+1] = e.text or "" end
        end
        local all = table.concat(txt, " | ")
        out[#out+1] = "mouse-over box short (want false/true): " .. tostring(all:find("near the edge", 1, true) ~= nil) .. "/" .. tostring(all:find("click i", 1, true) ~= nil)
    end
    -- the game's quest area on the world map, painted in our colour
    local paints, drawn = {}, {}
    local pin = { SetFillTexture = function(_, p) paints[#paints+1] = p:match("[^%c]-([%w%-]+)$") end,
                  DrawBlob = function(_, id) drawn[#drawn+1] = id end }
    WorldMapFrame = CreateFrame("Frame")
    WorldMapFrame.EnumeratePinsByTemplate = function() local done = false; return function() if not done then done = true; return pin end end end
    _G.mockFocus = 2; NA.MapArea.Update(); NA.MapArea.Update()
    NA.db.mapAreaColor = "Red"; NA.MapArea.Apply()
    local fa, sc = {}, {}
    pin.SetFillAlpha = function(_, v) fa[#fa+1] = v end
    pin.SetBorderScalar = function(_, v) sc[#sc+1] = string.format("%.2f", v) end
    NA.db.mapAreaOutline = true; NA.db.mapAreaThickness = 1; NA.MapArea.Update()
    NA.db.mapAreaThickness = 99; NA.MapArea.Update(); NA.db.mapAreaOutline = nil; NA.db.mapAreaThickness = nil
    out[#out+1] = "outline only (want fill 0,0 / thickness 0.04,0.20): " .. table.concat(fa, ",") .. " / " .. table.concat(sc, ",")
    pin.SetFillAlpha, pin.SetBorderScalar = nil, nil
    NA.db.mapArea = false; NA.MapArea.Apply(); NA.MapArea.Apply()
    NA.db.mapArea = nil; NA.db.mapAreaColor = nil; WorldMapFrame = nil
    out[#out+1] = "map area paints (want UI-StatusBar, REDGRAD64, UI-QuestBlob-Inside): " .. table.concat(paints, ", ") .. " | drawn " .. table.concat(drawn, ",")
    -- options pages build
    do -- the Quest info page drawn as if QuestieDB were installed but turned off (the "Turn it on" button)
        local realStatus = NA.QuestieDB.Status
        NA.QuestieDB.Status = function() return "off" end
        local e1 = #NA.errors
        NA.Options.Open(); NA.Options.SelectPage("questinfo"); NA.Options.SelectPage("map"); NA.Options.frame:Hide()
        NA.QuestieDB.Status = realStatus
        out[#out+1] = "quest info page with QuestieDB off: new errors=" .. (#NA.errors - e1)
    end
    -- minimap areas (UI/MinimapArea.lua): our inside colour, the game's back when off
    local mmPics = {}
    Minimap = { SetQuestBlobInsideTexture = function(_, f) mmPics[#mmPics+1] = (f:match("[^\\]+$")) end }
    NA.db.mapAreaColor = "Red"; NA.MinimapArea.Update(true)
    NA.db.mapMinimap = false; NA.MinimapArea.Update(); NA.MinimapArea.Update()
    NA.db.mapMinimap = nil; NA.db.mapAreaColor = nil; Minimap = nil
    out[#out+1] = "minimap area (want REDGRAD64, UI-QuestBlob-Inside): " .. table.concat(mmPics, ", ")
    -- look presets (UI/Theme.lua): every preset with the options window, list background and details window shown
    local te = #NA.errors
    NA.Options.Open(); NA.Options.SelectPage("interface")
    NA.db.listBackground = true
    NA.QuestInfoWindow.Show(NA.Tracker.section.blocks[1].quest)
    local golds = {}
    for _, p in ipairs(NA.Theme.PRESETS) do
        NA.Theme.Set(p.key)
        golds[#golds+1] = p.key .. "=" .. string.format("%.2f", NA.Widgets.colors.gold[1])
    end
    NA.Theme.Set("Nope"); NA.Theme.Set("QuestSift")
    golds[#golds+1] = "back=" .. string.format("%.2f", NA.Widgets.colors.gold[1]) .. "/" .. NA.db.theme
    NA.QuestInfoWindow.Hide(); NA.db.listBackground = false; NA.ListLayout.ApplyLook(); NA.Options.frame:Hide()
    out[#out+1] = "look presets (want QuestSift=1.00 GearQuest=0.90 Midnight=0.81 Forest=0.85 Game=1.00 back=1.00/QuestSift): "
        .. table.concat(golds, " ") .. " new errors=" .. (#NA.errors - te)
    NA.db.useQuestieDB = false
    do -- bag marks (Items/BagQuestItems.lua): squares of an unknown bag add-on (bag in the parent, slot in GetID)
        -- plus an action-bar-like button with the same picture but no bag (must not be marked)
        local bagWin = CreateFrame("Frame"); bagWin.GetID = function() return 0 end
        local btns, all = {}, {}
        local function square(j, parent)
            local b = CreateFrame("Button")
            b.GetObjectType = function() return "Button" end
            b.IsVisible = function() return true end
            b.IsForbidden = function() return false end
            b.GetID = function() return j end
            b.GetParent = function() return parent end
            local pic = bagItems[j] and bagItems[j][1] + 100000
            b.icon = { GetTexture = function() return pic end }
            b.CreateTexture = function(self) local t = CreateFrame("Texture"); t.SetTexture = function(tt, x) tt._tex = x:match("(%a+)$") end; if rawget(self, "_n") == 1 then rawset(self, "_mark", t) end; rawset(self, "_n", (rawget(self, "_n") or 0) + 1); return t end
            all[#all + 1] = b
            return b
        end
        for j = 1, 5 do btns[j] = square(j, bagWin) end
        local other = square(2, CreateFrame("Frame")) -- parent has no bag number
        rawset(other:GetParent(), "GetID", function() return 99 end)
        EnumerateFrames = function(f)
            if f == nil then return all[1] end
            for i, x in ipairs(all) do if x == f then return all[i + 1] end end
        end
        local function marks()
            local r = {}
            for j = 1, 5 do local m = rawget(btns[j], "_mark"); r[j] = (m and m:IsShown()) and (m._tex or "x") or "-" end
            local m = rawget(other, "_mark"); r[6] = (m and m:IsShown()) and "BAD" or "-"
            return table.concat(r, ",")
        end
        NA.BagQuestItems.Refresh()
        local on = marks()
        NA.BagQuestItems.Refresh(); NA.BagQuestItems.Refresh()
        local lines = {}
        local tip = { GetItem = function() return "Broken Tools", "|Hitem:8888|h[Broken Tools]|h" end,
                      AddLine = function(_, x) lines[#lines + 1] = x end }
        if GameTooltip._hook then GameTooltip._hook(tip) end
        out[#out+1] = "bag tooltip after 3 refreshes (want one quest name): " .. table.concat(lines, " || ")
        NA.db.bagMarks = false; NA.BagQuestItems.Refresh(); local off = marks(); NA.db.bagMarks = nil
        out[#out+1] = "bag marks (want Tick,-,Tick,-,-,- / off -,-,-,-,-,-): " .. on .. " / " .. off
        EnumerateFrames = nil
        NA.Options.Open(); NA.Options.SelectPage("bags"); NA.Options.frame:Hide()
    end
    -- "ready to turn in" mode (the "?"): only done quests, filters off and back as they were after
    do
        local F, TI = NA.Filters, NA.TurnInMode
        local function fstate() local t = {} for _, f in ipairs(F.list) do t[#t+1] = f.id .. "=" .. tostring(F.IsEnabled(f)) end return table.concat(t, ",") end
        local before = fstate()
        TI.Toggle(); NA.Tracker.Refresh()
        local shown, allDone = 0, true
        for _, b in ipairs(NA.Tracker.section.blocks) do if b.frame:IsShown() then shown = shown + 1; if not b.quest.isComplete then allDone = false end end end
        local anyOn = false
        for _, f in ipairs(F.list) do if F.IsEnabled(f) then anyOn = true end end
        TI.Toggle(); NA.Tracker.Refresh()
        local back = fstate() == before
        TI.Toggle(); local zf; for _, f in ipairs(F.list) do if f.id == "dungeon" then zf = f end end
        local wasOn = before:find("dungeon=true") ~= nil
        F.Toggle(zf); local ended = not TI.IsOn(); local flipped = F.IsEnabled(zf) ~= wasOn; F.Toggle(zf)
        NA.Tracker.Refresh()
        out[#out+1] = "turn-in mode (want shown>0 onlyDone=true filtersOff=true back=true / click ends=true flips=true same=true): shown>0=" .. tostring(shown > 0)
            .. " onlyDone=" .. tostring(allDone) .. " filtersOff=" .. tostring(not anyOn) .. " back=" .. tostring(back)
            .. " / click ends=" .. tostring(ended) .. " flips=" .. tostring(flipped) .. " same=" .. tostring(fstate() == before)
    end
    ;(function() -- QuestieDB (Data/QuestieDBLink.lua): keep / maybe / throw away in the bags
        local QL = NA.QuestieDB
        local e0 = #NA.errors
        local oldIdx, oldDone = C_QuestLog.GetLogIndexForQuestID, C_QuestLog.IsQuestFlaggedCompleted
        C_QuestLog.GetLogIndexForQuestID = function(id) if id <= 3 then return id end end
        C_QuestLog.IsQuestFlaggedCompleted = function(id) return id == 50 end
        local found = tostring(QL.Found())
        NA.db.useQuestieDB = true
        local v1 = QL.Evaluate(7777, true); local v2 = QL.Evaluate(4242, true); local v3 = QL.Evaluate(5810, true)
        local v4 = QL.Evaluate(1111, true)
        NA.db.useQuestieDB = false; local v5 = tostring(QL.Evaluate(7777, true)); NA.db.useQuestieDB = true
        out[#out+1] = "questiedb (want found=true junk maybe maybe unknown / off=nil): found=" .. found .. " " .. tostring(v1) .. " " .. tostring(v2)
            .. " " .. tostring(v3) .. " " .. tostring(v4) .. " / off=" .. v5
        -- bag marks: slot 2 Old Letter -> cross, new slot 6 (the Frostmaw scroll) -> question mark
        bagItems[6] = { 4242, "Kodo Skin Scroll" }
        local bagWin = CreateFrame("Frame"); bagWin.GetID = function() return 0 end
        local btns = {}
        for j = 1, 6 do
            local b = CreateFrame("Button")
            b.GetObjectType = function() return "Button" end
            b.IsVisible = function() return true end
            b.IsForbidden = function() return false end
            b.GetID = function() return j end
            b.GetParent = function() return bagWin end
            local pic = bagItems[j][1] + 100000
            b.icon = { GetTexture = function() return pic end }
            b.CreateTexture = function(self) local t = CreateFrame("Texture"); t.SetTexture = function(tt, x) tt._tex = x:match("(%a+)$") end; if rawget(self, "_n") == 1 then rawset(self, "_mark", t) end; rawset(self, "_n", (rawget(self, "_n") or 0) + 1); return t end
            btns[j] = b
        end
        EnumerateFrames = function(f)
            for i, x in ipairs(btns) do if x == f then return btns[i + 1] end end
            return btns[1] -- the scan carries on from the last frame it saw: our squares come "after" it
        end
        local oldII = C_Item.GetItemInfoInstant
        C_Item.GetItemInfoInstant = function(id) if id == 4242 then return id, "", "", "", 0, 12, 0 end return oldII(id) end
        NA.BagQuestItems.Discover(); NA.BagQuestItems.Refresh()
        local r = {}
        for j = 1, 6 do local m = rawget(btns[j], "_mark"); r[j] = (m and m:IsShown()) and (m._tex or "x") or "-" end
        out[#out+1] = "questiedb bag marks (want Tick,Cross,Tick,-,-,Question): " .. table.concat(r, ",")
        local lines = {}
        local tip = { GetItem = function() return "Kodo Skin Scroll", "|Hitem:4242|h[Kodo Skin Scroll]|h" end,
                      AddLine = function(_, x) lines[#lines + 1] = x end }
        GameTooltip._hook(tip)
        out[#out+1] = "questiedb tooltip (want Keep it if... + Frostmaw - not taken yet): " .. table.concat(lines, " || ")
        bagItems[6] = nil; EnumerateFrames = nil; C_Item.GetItemInfoInstant = oldII
        C_QuestLog.GetLogIndexForQuestID, C_QuestLog.IsQuestFlaggedCompleted = oldIdx, oldDone
        NA.db.useQuestieDB = false
        out[#out+1] = "questiedb new errors=" .. (#NA.errors - e0)
    end)()
    ;(function() -- step by step (Data/QuestSteps.lua) and helper items on mobs (Mobs/MobHelperItems.lua)
        local QS, MH, M = NA.QuestSteps, NA.MobHelperItems, NA.QuestMobMarker
        local e0 = #NA.errors
        NA.db.useQuestieDB = true
        C_Map.GetAreaInfo = function(a) return mockAreas[a] end
        local realCount = GetItemCount
        GetItemCount = function(id) return id == 4343 and 1 or 0 end
        local b = QS.Before(2)
        local before = {}
        for _, st in ipairs(b) do before[#before + 1] = (st.done and "+" or "-") .. st.text end
        local w1 = QS.Where(2, { type = "item", text = "1/1 Prairie Wolf Heart" })
        local w2 = QS.Where(2, { type = "monster", text = "Bristleback Quilboar slain: 3/8" })
        local after = {}
        for _, st in ipairs(QS.After(2)) do after[#after + 1] = st.text end
        out[#out+1] = "steps before (want +Keep Kodo Skin Scroll... | -Get Fresh Carcass - dropped by Feral Mountain Lion (Hillsbrad Foothills)): " .. table.concat(before, " | ")
        out[#out+1] = "steps where (want dropped by Prairie Wolf (Mulgore) / in Mulgore): " .. tostring(w1) .. " / " .. tostring(w2)
        out[#out+1] = "steps after (want Use the Fresh Carcass... | Then hand it in to Melor Stonehoof (Thunder Bluff)): " .. table.concat(after, " | ")
        local q2
        for _, q in ipairs(NA.Tracker.allQuests or {}) do if q.title == "Mazzranache" then q2 = q end end
        local hit = 0
        for _, e in ipairs(q2 and NA.QuestInfo.Build(q2) or {}) do
            if e.text and (e.text:find("Get Fresh Carcass", 1, true) or e.text:find("Melor Stonehoof", 1, true) or e.text:find("Prairie Wolf (Mulgore)", 1, true)) then hit = hit + 1 end
        end
        out[#out+1] = "steps in the quest box (want 2: carcass + hand-in; the wolf heart is already done): " .. hit
        -- the lion: tooltip line, grey mark once you have the carcass
        local LION = "Creature-0-1-2-3-2385-0001"
        function UnitGUID() return LION end
        function UnitName() return "Feral Mountain Lion" end
        function UnitIsTapDenied() return false end
        C_TooltipInfo = { GetUnit = function() return { lines = { { type = 17, leftText = "Mazzranache" } } } end }
        NA.db.markQuestMobs = true; NA.db.mobAddsQuest = true
        local tl0 = MH.TooltipLines(LION)
        local realTime = GetTime
        GetTime = function() return realTime() + 5000 end
        M.UpdateUnit("nameplate1"); local nearMissing = tostring(M.IsQuestNear("Mazzranache"))
        GetItemCount = function() return 1 end
        local tl1 = MH.TooltipLines(LION)
        GetTime = function() return realTime() + 6000 end
        M.UpdateUnit("nameplate1"); local nearHeld = tostring(M.IsQuestNear("Mazzranache"))
        GetTime = realTime
        out[#out+1] = "helper items (want don't have / You have it / nearMissing=true nearHeld=false): "
            .. tostring(tl0 and tl0[1].text:match("don't have")) .. " / " .. tostring(tl1 and tl1[1].text:match("You have it"))
            .. " / nearMissing=" .. nearMissing .. " nearHeld=" .. nearHeld
        NA.db.useQuestieDB = false
        out[#out+1] = "steps off (want 0 0 nil): " .. #QS.Before(2) .. " " .. #QS.After(2) .. " " .. tostring(MH.ForNpc(2385))
        GetItemCount = realCount
        -- quests QuestieDB does not know (Mobs/MobTextItems.lua): the quest text names a quest item you hold
        do
            local MT = NA.MobTextItems
            local title = "Mazzranache"
            local realText = GetQuestLogQuestText
            local realSpecial = GetQuestLogSpecialItemInfo
            GetQuestLogSpecialItemInfo = function(i) return nil end
            local realSlots = C_Container.GetContainerNumSlots
            C_Container.GetContainerNumSlots = function(bag) return bag == 0 and #bagItems or 0 end
            GetQuestLogQuestText = function(i) return "desc", "Feed Kyle the Old Letter and return." end
            MT._Dirty()
            local a = MT.AllHeld("nameplate1", { title }, { { title = title, open = 0 } })
            local b2 = MT.AllHeld("nameplate1", { title }, { { title = title, open = 2 } })
            GetQuestLogQuestText = function(i) return "desc", "Kill some boars." end
            MT._Dirty()
            local c = MT.AllHeld("nameplate1", { title }, { { title = title, open = 0 } })
            local d = MT.AllHeld("nameplate1", {}, nil)
            -- second check: the quest's "use" button item (mock: Magic Stone 5555, slot 1, on log index 2)
            GetQuestLogSpecialItemInfo = function(i) return "|cff0070dd|Hitem:5555::::::::|h[Magic Stone]|h|r", "icon", 1, false end
            MT._Dirty()
            local e = MT.AllHeld("nameplate1", { title }, { { title = title, open = 0 } })
            GetQuestLogSpecialItemInfo = function(i) return "|cff0070dd|Hitem:4444::::::::|h[Not Here]|h|r", "icon", 1, false end
            MT._Dirty()
            local f = MT.AllHeld("nameplate1", { title }, { { title = title, open = 0 } })
            GetQuestLogSpecialItemInfo = realSpecial
            GetQuestLogQuestText = realText
            C_Container.GetContainerNumSlots = realSlots
            MT._Dirty()
            out[#out+1] = "text items (want true false false false / use button true false): " .. tostring(a) .. " " .. tostring(b2) .. " " .. tostring(c) .. " " .. tostring(d) .. " / " .. tostring(e) .. " " .. tostring(f)
        end
        -- party (Mobs/MobPartyNeeds.lua): you are done with the boars, party member Bob is not
        do
            local MP = NA.MobPartyNeeds
            local e1 = #NA.errors
            local realName, realTT = UnitName, C_TooltipInfo
            Enum.TooltipDataLineType.QuestPlayer = 18
            UnitName = function(u) if u == "player" then return "Me" elseif u == "party1" then return "Bob" end return "Bristleback Boar" end
            function UnitGUID() return "Creature-0-1-2-3-999-0001" end
            local function tip(lines) C_TooltipInfo = { GetUnit = function() return { lines = lines } end } end
            NA.db.markQuestMobs = true
            -- you done, Bob 10/14 (his name as a QuestPlayer line)
            tip({ { type = 17, leftText = "Boar Hunt" }, { type = 8, leftText = "Bristleback Boar slain: 14/14" },
                  { type = 18, leftText = "Bob" }, { type = 8, leftText = "Bristleback Boar slain: 10/14" } })
            M.UpdateUnit("nameplate1")
            local t1 = MP.TooltipLines("Creature-0-1-2-3-999-0001")
            local near1 = tostring(M.IsQuestNear("Boar Hunt"))
            -- same, but this server writes the name as a plain line (no QuestPlayer type)
            tip({ { type = 17, leftText = "Boar Hunt" }, { type = 8, leftText = "Bristleback Boar slain: 14/14" },
                  { type = 0, leftText = "Bob" }, { type = 8, leftText = "Bristleback Boar slain: 10/14" } })
            M.UpdateUnit("nameplate1")
            local t2 = MP.TooltipLines("Creature-0-1-2-3-999-0001")
            -- you still need it yourself: normal mark, no party line
            tip({ { type = 17, leftText = "Boar Hunt" }, { type = 8, leftText = "Bristleback Boar slain: 3/14" },
                  { type = 18, leftText = "Bob" }, { type = 8, leftText = "Bristleback Boar slain: 10/14" } })
            M.UpdateUnit("nameplate1")
            local t3 = MP.TooltipLines("Creature-0-1-2-3-999-0001")
            -- everyone done: no mark, no party line
            tip({ { type = 17, leftText = "Boar Hunt" }, { type = 8, leftText = "Bristleback Boar slain: 14/14" },
                  { type = 18, leftText = "Bob" }, { type = 8, leftText = "Bristleback Boar slain: 14/14" } })
            M.UpdateUnit("nameplate1")
            local t4 = MP.TooltipLines("Creature-0-1-2-3-999-0001")
            UnitName, C_TooltipInfo = realName, realTT
            out[#out+1] = "party (want Bob (10/14) near=false / Bob (10/14) / nil / nil): "
                .. tostring(t1 and t1[1].text:match("Bob %(10/14%)")) .. " near=" .. near1 .. " / "
                .. tostring(t2 and t2[1].text:match("Bob %(10/14%)")) .. " / " .. tostring(t3) .. " / " .. tostring(t4)
                .. " new errors=" .. (#NA.errors - e1)
        end
        local okH, errH = pcall(function() NA.QuestieDBHelp.Show(); NA.QuestieDBHelp.Hide(); NA.QuestieDBHelp.Show(); NA.QuestieDBHelp.Hide() end)
        local enabled = false
        C_AddOns = { EnableAddOn = function(n) if n == "QuestieDB" then enabled = true end end,
                     GetAddOnEnableState = function(n) return (n == "QuestieDB" and enabled) and 2 or 0 end,
                     GetAddOnInfo = function(n) return n, n, "", true, nil end }
        out[#out+1] = "questiedb status/turn on (want loaded true): " .. NA.QuestieDB.Status() .. " " .. tostring(NA.QuestieDB.TurnOn())
        C_AddOns = nil
        out[#out+1] = "questiedb help window (want true): " .. tostring(okH) .. " " .. tostring(errH or "")
        out[#out+1] = "steps new errors=" .. (#NA.errors - e0)
    end)()
    NA.Tracker.Refresh()
    out[#out+1] = "counts line (want Active: 3   Shown: n): " .. tostring(NA.Tracker.section.counts and NA.Tracker.section.counts._text)
    out[#out+1] = "errors=" .. tostring(#NA.errors)
    for _, e in ipairs(NA.errors) do out[#out+1] = e end
    -- click paths
    NA.Actions.OnClick(1, "LeftButton")
    NA.Actions.ShowTooltip(nil, NA.Tracker.section.blocks[1].quest)
    out[#out+1] = "click/tooltip ok"
    return table.concat(out, "\n")
end
''')
print(run(env))
