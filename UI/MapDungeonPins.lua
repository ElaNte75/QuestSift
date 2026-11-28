-- UI: the "Hide dungeon quests" button (the skull on the list's title, Data/DungeonFilter.lua) also
-- hides the game's world map markers of those quests while you are outside the dungeon - e.g. the
-- circles at a dungeon's entrance. User decision 2026-11-28: they made you go there for a quest that
-- is done inside the dungeon. Skull off, or inside the dungeon: the map shows them as the game does.
-- The markers are the game's own: we only hide them. The game shows them again when it draws the
-- map anew, so we look while the map is open; when they must show again, the game redraws the map.
local ADDON, NA = ...

local MDP = {}
NA.MapDungeonPins = MDP

local TICK = 0.2
local TEMPLATES = { "QuestPinTemplate", "QuestBlobPinTemplate" } -- the circles and the quest areas
local hidAny = false

local function hides(pin)
    local id = pin and pin.questID
    if type(id) ~= "number" or id <= 0 then return false end
    return NA.DungeonFilter.IsDungeonQuest(id)
end

-- every marker on the open map
function MDP.Update()
    local map = WorldMapFrame
    if not (map and map:IsShown() and map.EnumeratePinsByTemplate) then return end
    local D = NA.DungeonFilter
    if not D then return end
    local on = NA.Filters.IsEnabled(D) and not D.InInstance()
    if not on then
        -- skull turned off / you went inside: the game draws its markers again
        if hidAny then
            hidAny = false
            if map.RefreshAllDataProviders then pcall(map.RefreshAllDataProviders, map) end
        end
        return
    end
    -- the game's quest markers (the map on this server has no "all pins" list - seen in game)
    for _, tpl in ipairs(TEMPLATES) do
        local ok, iter = pcall(map.EnumeratePinsByTemplate, map, tpl)
        if ok and iter then
            for pin in iter do
                if pin:IsShown() and hides(pin) then
                    pin:Hide()
                    hidAny = true
                end
            end
        end
    end
end

-- the world map may be made after login (it loads when first needed): a small frame inside it that
-- looks while the map is open (as UI/MapArea.lua does)
local function attach()
    local map = WorldMapFrame
    if not map or MDP.driver then return end
    local driver = CreateFrame("Frame", nil, map)
    local acc = TICK
    driver:SetScript("OnShow", function() acc = TICK end)
    driver:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + (elapsed or 0)
        if acc < TICK then return end
        acc = 0
        NA.SafeCall(MDP.Update)
    end)
    MDP.driver = driver
end

NA.OnInit(function()
    attach()
    local ev = CreateFrame("Frame")
    pcall(ev.RegisterEvent, ev, "ADDON_LOADED")
    ev:SetScript("OnEvent", function() attach() end)
    MDP.events = ev
end)
