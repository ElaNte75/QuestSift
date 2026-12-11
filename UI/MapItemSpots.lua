-- UI: on the world map, an oval around the places where you get a helper item the focused quest
-- needs but you don't have yet - the same places the arrow leads you to first (UI/ArrowDetour.lua).
-- E.g. "The Sacred Flame": an oval around the dryads that carry the empty Etched Phial.
--   * places close together make one group, one oval each (two far groups = two ovals, so no oval
--     covers empty ground between them)
--   * a thin line around it and a light fill, in the look chosen for the quest areas
--     (Options -> Map: colour, opacity, outline only, thickness - UI/MapArea.lua); map colours off =
--     the game's blue
--   * on the map you are looking at (any zone); the item is in your bags, or the quest is ready to
--     hand in: the oval goes away. Not on the minimap (the arrow leads you there).
--   * point at it: a tooltip with the quest's steps - 1. here: get the item (who drops it),
--     2. the quest's objectives, 3. who to hand it in to; done steps green with a tick
-- The game draws its own quest areas itself and takes no points from add-ons, so this oval is ours,
-- drawn on the map's own canvas so it follows zoom and scrolling.
-- User decisions 2026-12-11: our own marks (not the game's yellow waypoint); an oval per group
-- instead of one mark per place.
local ADDON, NA = ...

local MS = {}
NA.MapItemSpots = MS

local SPOT_TICK, MAP_TICK = 0.5, 0.1
local LINK_YARDS = 150   -- places closer than this (to any place of the group) join the group
local PAD_YARDS = 25     -- room around the outer places
local MIN_YARDS = 35     -- smallest half-size of an oval
local SEGMENTS = 48      -- pieces of the line around an oval
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask" -- round picture: cuts the fill to an oval

-- line colour for each colour of Options -> Map (UI/MapArea.lua COLORS)
local LINE = {
    SoftWhite = { 1, 1, 1 }, White = { 1, 1, 1 }, Grey = { 0.75, 0.75, 0.75 },
    Orange = { 1, 0.55, 0.10 }, Amber = { 1, 0.75, 0.20 }, Red = { 1, 0.25, 0.20 },
    Game = { 0.35, 0.65, 1 }, Blue = { 0.30, 0.50, 1 },
}
local GAME_FILL = "Interface\\WorldMap\\UI-QuestBlob-Inside"

local spots = {}   -- current list from NA.ArrowDetour.Spots
local ovals = {}   -- drawn ovals (frames), reused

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

-- the look: fill picture, line colour, opacity 0..1, outline only, line thickness (px)
local function look()
    local MA = NA.MapArea
    if MA and MA.IsOn() then
        local key = MA.Color()
        return MA.TexPath("Fill"), LINE[key] or LINE.Game, MA.Opacity() / 100, MA.OutlineOnly(), 1 + MA.Thickness() * 0.5
    end
    return GAME_FILL, LINE.Game, 0.45, false, 2
end

-- places in yards on this map -> groups -> ovals { cx, cy, rx, ry } in yards
local function groupsOf(points)
    local n = #points
    local group, out = {}, {}
    for i = 1, n do
        if not group[i] then
            local list, k = { i }, 1
            group[i] = true
            while k <= #list do
                local a = points[list[k]]
                for j = 1, n do
                    if not group[j] then
                        local b = points[j]
                        local dx, dy = a[1] - b[1], a[2] - b[2]
                        if dx * dx + dy * dy <= LINK_YARDS * LINK_YARDS then
                            group[j] = true
                            list[#list + 1] = j
                        end
                    end
                end
                k = k + 1
            end
            -- oval: centre of the box around the group, half-sizes with room; then grown until
            -- every place is inside
            local x0, x1, y0, y1 = math.huge, -math.huge, math.huge, -math.huge
            for _, idx in ipairs(list) do
                local p = points[idx]
                x0, x1 = math.min(x0, p[1]), math.max(x1, p[1])
                y0, y1 = math.min(y0, p[2]), math.max(y1, p[2])
            end
            local cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
            local rx = math.max((x1 - x0) / 2 + PAD_YARDS, MIN_YARDS)
            local ry = math.max((y1 - y0) / 2 + PAD_YARDS, MIN_YARDS)
            local worst = 1
            for _, idx in ipairs(list) do
                local p = points[idx]
                local ex = (math.abs(p[1] - cx) + PAD_YARDS * 0.5) / rx
                local ey = (math.abs(p[2] - cy) + PAD_YARDS * 0.5) / ry
                worst = math.max(worst, ex * ex + ey * ey)
            end
            local grow = math.sqrt(worst)
            out[#out + 1] = { cx = cx, cy = cy, rx = rx * grow, ry = ry * grow }
        end
    end
    return out
end

-- ---------------------------------------------------------------- tooltip: the quest's steps
local GREEN, WHITE, GOLD = { 0.3, 1, 0.3 }, { 1, 1, 1 }, { 1, 0.82, 0.3 }
local TICK_MARK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t "

local function line(tip, text, done)
    local c = done and GREEN or WHITE
    tip:AddLine((done and TICK_MARK or "") .. text, c[1], c[2], c[3], true)
end

function MS.ShowSteps(owner)
    local id = focusedID()
    local QS = NA.QuestSteps
    if not (id and QS) then return end
    local tip = GameTooltip
    tip:SetOwner(owner, "ANCHOR_CURSOR")
    local title = call(C_QuestLog.GetTitleForQuestID, id) or ""
    tip:SetText(title, GOLD[1], GOLD[2], GOLD[3])
    -- 1. here: the missing items and where they come from
    local missing = QS.Missing and QS.Missing(id) or {}
    for _, itemID in ipairs(missing) do
        local from = QS.ItemSources(itemID)
        line(tip, "1. Here: get " .. QS.ItemName(itemID) .. (from and (" - " .. from) or ""), false)
    end
    -- 2. the quest's objectives as the game writes them
    local ok, objs = pcall(NA.QuestState.Objectives, id)
    if ok and type(objs) == "table" then
        for _, o in ipairs(objs) do
            if type(o.text) == "string" and o.text ~= "" then
                line(tip, "2. Then: " .. o.text, o.finished)
            end
        end
    end
    -- special steps the database has words for
    for _, st in ipairs(QS.After(id)) do
        if st.kind ~= "turnin" then line(tip, "2. Then: " .. st.text, false) end
    end
    -- 3. hand it in
    local who = QS.HandIn(id)
    if who then line(tip, "3. Hand it in to " .. who, false) end
    tip:Show()
end

local function ovalFrame(i, canvas)
    local o = ovals[i]
    if o then return o end
    o = CreateFrame("Frame", nil, canvas)
    -- pointing shows the steps; clicks go through to the map
    if o.SetMouseMotionEnabled and o.SetMouseClickEnabled then
        o:SetMouseMotionEnabled(true)
        o:SetMouseClickEnabled(false)
    else
        o:EnableMouse(true)
    end
    o:SetScript("OnEnter", function(self) NA.SafeCall(MS.ShowSteps, self) end)
    o:SetScript("OnLeave", function() GameTooltip:Hide() end)
    o.fill = o:CreateTexture(nil, "BACKGROUND")
    o.fill:SetAllPoints()
    if o.CreateMaskTexture then
        local m = o:CreateMaskTexture()
        m:SetAllPoints()
        pcall(m.SetTexture, m, MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        if o.fill.AddMaskTexture then o.fill:AddMaskTexture(m); o.masked = true end
    end
    o.lines = {}
    if o.CreateLine then
        for s = 1, SEGMENTS do o.lines[s] = o:CreateLine(nil, "ARTWORK") end
    end
    ovals[i] = o
    return o
end

function MS.UpdateWorld()
    local map = WorldMapFrame
    if not (map and map:IsShown()) then return end
    local canvas = call(map.GetCanvas, map)
    local shown = call(map.GetMapID, map)
    local n = 0
    local ww, wh
    if shown and NA.MapInfo then ww, wh = NA.MapInfo.WorldSize(shown) end
    if canvas and shown and ww then
        local points = {}
        for _, s in ipairs(spots) do
            if s.map == shown then points[#points + 1] = { s.x * ww, s.y * wh } end
        end
        if #points > 0 then
            local cw, ch = canvas:GetWidth(), canvas:GetHeight()
            local sx, sy = cw / ww, ch / wh -- yards -> canvas units
            local scale = call(map.GetCanvasScale, map) or 1
            if scale <= 0 then scale = 1 end
            local fillTex, rgb, alpha, outline, thick = look()
            for _, g in ipairs(groupsOf(points)) do
                n = n + 1
                local o = ovalFrame(n, canvas)
                local w, h = g.rx * 2 * sx, g.ry * 2 * sy
                o:SetSize(w, h)
                o:ClearAllPoints()
                o:SetPoint("CENTER", canvas, "TOPLEFT", g.cx * sx, -g.cy * sy)
                o:SetFrameLevel(canvas:GetFrameLevel() + 2000)
                -- fill (only where the round cut-out works; without it a square would show)
                if o.masked and not outline then
                    o.fill:SetTexture(fillTex)
                    o.fill:SetAlpha(alpha * 0.6)
                    o.fill:Show()
                else
                    o.fill:Hide()
                end
                -- line around it
                local lw = thick / scale
                for s = 1, #o.lines do
                    local a0 = (s - 1) / SEGMENTS * 2 * math.pi
                    local a1 = s / SEGMENTS * 2 * math.pi
                    local l = o.lines[s]
                    l:SetColorTexture(rgb[1], rgb[2], rgb[3], math.min(1, alpha + 0.4))
                    l:SetThickness(lw)
                    l:SetStartPoint("CENTER", o, math.cos(a0) * w / 2, math.sin(a0) * h / 2)
                    l:SetEndPoint("CENTER", o, math.cos(a1) * w / 2, math.sin(a1) * h / 2)
                    l:Show()
                end
                o:Show()
            end
        end
    end
    for i = n + 1, #ovals do ovals[i]:Hide() end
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
        if acc < MAP_TICK then return end
        acc = 0
        NA.SafeCall(MS.UpdateWorld)
    end)
    MS.worldDriver = driver
end

NA.OnInit(function()
    local driver = CreateFrame("Frame")
    local acc = SPOT_TICK
    driver:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + (elapsed or 0)
        if acc < SPOT_TICK then return end
        acc = 0
        NA.SafeCall(refreshSpots)
    end)
    MS.driver = driver
    attachWorld()
    local ev = CreateFrame("Frame")
    pcall(ev.RegisterEvent, ev, "ADDON_LOADED")
    ev:SetScript("OnEvent", function() attachWorld() end)
    MS.events = ev
end)
