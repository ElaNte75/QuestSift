-- Mobs: quest mobs only your party still needs.
-- In a group the game's mob tooltip lists, under each quest, the progress of every member who has
-- it (a line with their name, then their objective lines). Mobs/QuestMobMarker.lua reads only YOUR
-- lines for the mark; when you are done with this mob but a party member is not:
--   * the mark stays, in its own colour (blue), with the member's progress next to it
--   * it does not count as "this quest is near" (no sound, the list is not changed)
--   * the tooltip gets "QuestSift: <quest> - you are done here; Bob still needs it (10/14)."
local ADDON, NA = ...

local MP = {}
NA.MobPartyNeeds = MP

MP.COLOR = { 0.35, 0.65, 1 }

local function public(v)
    if type(issecretvalue) == "function" and issecretvalue(v) then return nil end
    return v
end

-- names of your party members (not you): name -> true
function MP.PartyNames()
    local out = {}
    for i = 1, 4 do
        local ok, name = pcall(UnitName, "party" .. i)
        name = ok and public(name)
        if type(name) == "string" and name ~= "" then out[name] = true end
    end
    return out
end

-- guid -> { { title, members = { { name, progress } } } } from the last look at the mob's nameplate
local byGUID = {}
local count = 0

function MP.Remember(guid, list)
    if type(guid) ~= "string" or public(guid) == nil then return end
    if not byGUID[guid] then
        count = count + 1
        if count > 200 then wipe(byGUID); count = 1 end
    end
    byGUID[guid] = list
end

function MP.Forget(guid)
    if type(guid) == "string" and public(guid) ~= nil then byGUID[guid] = nil end
end

-- the colour and number on the mark (after Mobs/QuestMobMarker.lua drew it)
function MP.Style(o, list)
    local c = MP.COLOR
    o.icon:SetDesaturated(true)
    o.icon:SetVertexColor(c[1], c[2], c[3])
    local m = list[1] and list[1].members[1]
    if m and m.progress and NA.MobLook and NA.MobLook.ProgressOn() then
        o.progress:SetText(m.progress)
        o.progress:SetTextColor(c[1], c[2], c[3])
        o.progress:Show()
    else
        o.progress:Hide()
    end
end

-- ---------------------------------------------------------------- the mob's tooltip
local function prefix()
    local g = (NA.Widgets and NA.Widgets.colors and NA.Widgets.colors.gold) or { 1, 0.82, 0.3 }
    return string.format("|cff%02x%02x%02xQuestSift:|r ", math.floor(g[1] * 255 + 0.5), math.floor(g[2] * 255 + 0.5), math.floor(g[3] * 255 + 0.5))
end

function MP.TooltipLines(guid)
    local list = type(guid) == "string" and public(guid) ~= nil and byGUID[guid]
    if not list then return nil end
    local out = {}
    for _, e in ipairs(list) do
        local who = {}
        for _, m in ipairs(e.members) do who[#who + 1] = m.name .. (m.progress and (" (" .. m.progress .. ")") or "") end
        out[#out + 1] = { text = prefix() .. "|cffffffff" .. e.title .. "|r - you are done here; "
            .. table.concat(who, ", ") .. (#who > 1 and " still need it." or " still needs it."),
            r = MP.COLOR[1], g = MP.COLOR[2], b = MP.COLOR[3] }
    end
    return out
end

local function addUnitLines(tt)
    if tt ~= GameTooltip or not NA.db.markQuestMobs then return end
    local _, unit = tt:GetUnit()
    if not unit then return end
    local ok, guid = pcall(UnitGUID, unit)
    if not ok then return end
    for _, l in ipairs(MP.TooltipLines(guid) or {}) do tt:AddLine(l.text, l.r, l.g, l.b, true) end
end

NA.OnInit(function()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tt) NA.SafeCall(addUnitLines, tt) end)
    elseif GameTooltip and GameTooltip.HookScript then
        GameTooltip:HookScript("OnTooltipSetUnit", function(tt) NA.SafeCall(addUnitLines, tt) end)
    end
    local ev = CreateFrame("Frame")
    pcall(ev.RegisterEvent, ev, "GROUP_ROSTER_UPDATE")
    ev:SetScript("OnEvent", function()
        wipe(byGUID); count = 0
        if NA.QuestMobMarker then NA.QuestMobMarker.RequestRefresh() end
    end)
end)
