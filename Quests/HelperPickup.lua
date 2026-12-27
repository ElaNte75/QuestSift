-- Quests: a short message on the screen when you pick up a helper item of a quest in your log (an item
-- the quest needs that is not one of its counted objectives - Data/HelperItems.lua, QuestieDB). The
-- game counts nothing for it, so without this you hardly notice that you got it.
--   "Got Etched Phial" with the quest's name under it, 4 seconds, for every quest of that kind
--   * only when you had none of it before; not for what is in your bags at login or when you take a quest
--   * not for a quest that is ready to hand in
-- User decision 2026-12-14 / 2026-12-27.
local ADDON, NA = ...

local HP = {}
NA.HelperPickup = HP

local SHOW_SECONDS, FADE_SECONDS = 4, 0.6
local SETTLE_SECONDS = 3 -- after a loading screen the bags fill in late: look only then
local GOLD = { 1, 0.82, 0.30 }

local had = {}      -- [itemID] = did you hold it at the last look? (nil = not looked at yet)
local ready = false
local settle = 0    -- number of the last loading screen, so only its own timer counts

local function isComplete(questID)
    local ok, v = pcall(C_QuestLog.IsComplete, questID)
    return ok and v and true or false
end

-- helper items of the quests in your log: itemID -> quest title (one that still needs it, if any)
local function wanted()
    local out = {}
    local QL, HI = C_QuestLog, NA.HelperItems
    if not (QL and QL.GetNumQuestLogEntries and QL.GetInfo and HI and HI.IDs) then return out end
    for i = 1, QL.GetNumQuestLogEntries() or 0 do
        local info = QL.GetInfo(i)
        if info and not info.isHeader and info.questID and info.title then
            local ids = HI.IDs(info.questID)
            if ids and #ids > 0 then
                local open = not isComplete(info.questID)
                for _, id in ipairs(ids) do out[id] = out[id] or (open and info.title) or false end
            end
        end
    end
    return out
end

function HP.Show(text, sub)
    local f = HP.frame
    if not f then return end
    f.text:SetText(text)
    f.sub:SetText(sub or "")
    f.left = SHOW_SECONDS
    f:SetAlpha(1)
    f:Show()
end

-- look at the bags; tell = say what is new (false = only remember it)
function HP.Check(tell)
    if not (ready and NA.QuestSteps) then return end
    local names, quests, seen = {}, {}, {}
    local list = wanted()
    for id, title in pairs(list) do
        local have = NA.QuestSteps.Have(id) > 0
        if tell and have and had[id] == false and title then
            names[#names + 1] = NA.QuestSteps.ItemName(id)
            if not seen[title] then seen[title] = true; quests[#quests + 1] = title end
        end
        had[id] = have
    end
    for id in pairs(had) do if list[id] == nil then had[id] = nil end end -- quest gone
    if #names > 0 then
        table.sort(names); table.sort(quests)
        HP.Show("Got " .. table.concat(names, ", "), table.concat(quests, ", "))
    end
end

NA.OnInit(function()
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(600, 50)
    f:SetPoint("TOP", UIParent, "TOP", 0, -220) -- below the arrow's own place
    f:SetFrameStrata("HIGH")
    f:EnableMouse(false)
    f.text = f:CreateFontString(nil, "OVERLAY")
    f.text:SetFont("Fonts\\FRIZQT__.TTF", 22, "OUTLINE")
    f.text:SetPoint("TOP", f, "TOP", 0, 0)
    f.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    f.sub = f:CreateFontString(nil, "OVERLAY")
    f.sub:SetFont("Fonts\\FRIZQT__.TTF", 14, "OUTLINE")
    f.sub:SetPoint("TOP", f.text, "BOTTOM", 0, -3)
    f.sub:SetTextColor(1, 1, 1)
    f:Hide()
    f:SetScript("OnUpdate", function(self, elapsed)
        self.left = (self.left or 0) - (elapsed or 0)
        if self.left <= 0 then self:Hide() return end
        self:SetAlpha(math.min(1, self.left / FADE_SECONDS))
    end)
    HP.frame = f

    local function start()
        ready = false
        settle = settle + 1
        local mine = settle
        C_Timer.After(SETTLE_SECONDS, function()
            if mine ~= settle then return end
            ready = true
            NA.SafeCall(HP.Check, false)
        end)
    end
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "QUEST_ACCEPTED", "QUEST_REMOVED" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    ev:SetScript("OnEvent", function(_, e)
        if e == "PLAYER_ENTERING_WORLD" then start() else NA.SafeCall(HP.Check, true) end
    end)
    HP.events = ev
    start()
end)
