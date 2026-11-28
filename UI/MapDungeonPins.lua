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
local hidAny = false

local function hides(pin)
    local id = pin and pin.questID
    if type(id) ~= "number" or id <= 0 then return false end
    return NA.DungeonFilter.IsDungeonQuest(id)
end

-- every marker on the open map
function MDP.Update()
    local map = WorldMapFrame
    if not (map and map:IsShown() and map.EnumerateAllPins) then return end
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
    local ok, iter = pcall(map.EnumerateAllPins, map)
    if not ok or not iter then return end
    for pin in iter do
        if pin:IsShown() and hides(pin) then
            pin:Hide()
            hidAny = true
        end
    end
end

NA.OnInit(function()
    local map = WorldMapFrame
    if not map then return end
    map:HookScript("OnShow", function() NA.SafeCall(MDP.Update) end)
    local acc = 0
    map:HookScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if acc < TICK then return end
        acc = 0
        NA.SafeCall(MDP.Update)
    end)
end)
