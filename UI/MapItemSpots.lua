-- UI: marks on the world map and the minimap where you get a helper item the focused quest needs
-- but you don't have yet - the same places the arrow leads you to first (UI/ArrowDetour.lua).
-- E.g. "The Sacred Flame": a mark on every dryad that carries the empty Etched Phial.
--   * world map: on the map you are looking at (any zone); point at a mark = the item's name
--   * minimap: the marks around you, within the minimap's range
--   * the item is in your bags, or the quest is ready to hand in: the marks go away
-- User decision 2026-12-11: our own marks, not the game's single yellow waypoint.
local ADDON, NA = ...

local MS = {}
NA.MapItemSpots = MS

local TEX = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Marks\\Diamond"
local COLOR = { 1, 0.82, 0.30 }  -- gold, like the arrow
local WORLD_SIZE, MINI_SIZE = 14, 10
local SPOT_TICK, MINI_TICK = 0.5, 0.1

-- minimap range (yards across) per zoom level 0..5, outdoors / indoors (the game's usual sizes)
local MINI_OUT = { 466.667, 400, 333.333, 266.667, 200, 133.333 }
local MINI_IN  = { 300, 240, 180, 120, 80, 50 }

local spots = {}       -- current list from NA.ArrowDetour.Spots
local worldPins, miniPins = {}, {}

local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if ok then return a, b end
    return nil
end

local function focusedID()
    if C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID then
        local id = call(C_SuperTrack.GetSuperTrackedQuestID)
        if id and id ~= 0 then return id end
    end
    return nil
end

local function refreshSpots()
    local DT = NA.ArrowDetour
    local id = focusedID()
    local ok, list = pcall(function() return DT and id and DT.Spots(id) end)
    spots = (ok and type(list) == "table") and list or {}
end

-- ---------------------------------------------------------------- world map
local function worldPin(i, canvas)
    local p = worldPins[i]
    if not p then
        p = CreateFrame("Frame", nil, canvas)
        p.tex = p:CreateTexture(nil, "OVERLAY")
        p.tex:SetAllPoints()
        p.tex:SetTexture(TEX)
        p.tex:SetVertexColor(COLOR[1], COLOR[2], COLOR[3])
        p:EnableMouse(true)
        p:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText("Get " .. (self.name or ""), COLOR[1], COLOR[2], COLOR[3])
            GameTooltip:Show()
        end)
        p:SetScript("OnLeave", function() GameTooltip:Hide() end)
        worldPins[i] = p
    end
    return p
end

function MS.UpdateWorld()
    local map = WorldMapFrame
    if not (map and map:IsShown()) then return end
    local canvas = call(map.GetCanvas, map)
    local shown = call(map.GetMapID, map)
    local n = 0
    if canvas and shown then
        local w, h = canvas:GetWidth(), canvas:GetHeight()
        local scale = call(map.GetCanvasScale, map) or 1
        if scale <= 0 then scale = 1 end
        local size = WORLD_SIZE / scale
        for _, s in ipairs(spots) do
            if s.map == shown then
                n = n + 1
                local p = worldPin(n, canvas)
                p.name = s.name
                p:SetSize(size, size)
                p:ClearAllPoints()
                p:SetPoint("CENTER", canvas, "TOPLEFT", s.x * w, -s.y * h)
                p:SetFrameLevel(canvas:GetFrameLevel() + 2000)
                p:Show()
            end
        end
    end
    for i = n + 1, #worldPins do worldPins[i]:Hide() end
end

-- ---------------------------------------------------------------- minimap
local function miniPin(i)
    local p = miniPins[i]
    if not p then
        p = Minimap:CreateTexture(nil, "OVERLAY")
        p:SetTexture(TEX)
        p:SetVertexColor(COLOR[1], COLOR[2], COLOR[3])
        p:SetSize(MINI_SIZE, MINI_SIZE)
        miniPins[i] = p
    end
    return p
end

local function miniRadius()
    local zoom = (call(Minimap.GetZoom, Minimap) or 0) + 1
    local indoors = call(IsIndoors) and true or false
    local list = indoors and MINI_IN or MINI_OUT
    return (list[zoom] or list[1]) / 2
end

function MS.UpdateMini()
    if not Minimap then return end
    local n = 0
    if #spots > 0 and NA.MapInfo then
        local ctx = NA.MapInfo.Get()
        local radius = miniRadius()
        local half = Minimap:GetWidth() / 2
        local rotate = GetCVar and GetCVar("rotateMinimap") == "1"
        local face = rotate and call(GetPlayerFacing) or nil
        for _, s in ipairs(spots) do
            if s.map == ctx.mapID or s.map == ctx.zoneID then
                local px, py = NA.MapInfo.PlayerPos(s.map)
                local w, h = NA.MapInfo.WorldSize(s.map)
                if px and w then
                    local east, north = (s.x - px) * w, -(s.y - py) * h
                    if face then
                        local c, si = math.cos(face), math.sin(face)
                        east, north = east * c + north * si, -east * si + north * c
                    end
                    local d = math.sqrt(east * east + north * north)
                    if d < radius * 0.92 then
                        n = n + 1
                        local p = miniPin(n)
                        p:ClearAllPoints()
                        p:SetPoint("CENTER", Minimap, "CENTER", east / radius * half, north / radius * half)
                        p:Show()
                    end
                end
            end
        end
    end
    for i = n + 1, #miniPins do miniPins[i]:Hide() end
end

-- ---------------------------------------------------------------- drivers
local function attachWorld()
    local map = WorldMapFrame
    if not map or MS.worldDriver then return end
    local driver = CreateFrame("Frame", nil, map)
    local acc = 0
    driver:SetScript("OnShow", function() acc = 1 end)
    driver:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + (elapsed or 0)
        if acc < MINI_TICK then return end
        acc = 0
        NA.SafeCall(MS.UpdateWorld)
    end)
    MS.worldDriver = driver
end

NA.OnInit(function()
    local driver = CreateFrame("Frame")
    local accSpots, accMini = SPOT_TICK, 0
    driver:SetScript("OnUpdate", function(_, elapsed)
        elapsed = elapsed or 0
        accSpots, accMini = accSpots + elapsed, accMini + elapsed
        if accSpots >= SPOT_TICK then
            accSpots = 0
            NA.SafeCall(refreshSpots)
        end
        if accMini >= MINI_TICK then
            accMini = 0
            NA.SafeCall(MS.UpdateMini)
        end
    end)
    MS.driver = driver
    attachWorld()
    local ev = CreateFrame("Frame")
    pcall(ev.RegisterEvent, ev, "ADDON_LOADED")
    ev:SetScript("OnEvent", function() attachWorld() end)
    MS.events = ev
end)
