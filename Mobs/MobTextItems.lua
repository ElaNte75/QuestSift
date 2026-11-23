-- Mobs: helper items for quests Questie's database does not know (fallback to Mobs/MobHelperItems.lua).
-- Some servers (e.g. Forever) bring quests from later expansions with their own quest/item ids,
-- so QuestieDB has nothing on them. Example: "Kyle's Gone Missing!" - Plainstriders drop Tender
-- Strider Meat, the game keeps marking them after you have it.
-- Here, without the database: the mob's tooltip names the quest with no open count, and the
-- quest's own text names a quest item you already hold ("Feed Kyle Tender Strider Meat"),
-- or you hold the quest's own usable item (the "use" button next to the quest - what the bag marks use too)
-- -> the mark turns grey (Mobs/QuestMobMarker.lua asks MT.AllHeld) and no longer counts as "near".
local ADDON, NA = ...

local MT = {}
NA.MobTextItems = MT

local function public(v)
    if type(issecretvalue) == "function" and issecretvalue(v) then return nil end
    return v
end

-- title -> { questID, text (lower case), useItem } for your quest log; names (lower case) of quest
-- items in the bags; ids of every item in the bags
local byTitle, heldNames, heldIDs = {}, {}, {}
local questsDirty, bagsDirty = true, true

local function rebuildQuests()
    questsDirty = false
    wipe(byTitle)
    local QL = C_QuestLog
    if not (QL and QL.GetNumQuestLogEntries and QL.GetInfo) then return end
    for i = 1, QL.GetNumQuestLogEntries() or 0 do
        local info = QL.GetInfo(i)
        local title = info and public(info.title)
        if info and not info.isHeader and info.questID and type(title) == "string" then
            local text = ""
            if type(GetQuestLogQuestText) == "function" then
                local ok, desc, objectives = pcall(GetQuestLogQuestText, i)
                if ok then
                    desc, objectives = public(desc), public(objectives)
                    text = (type(objectives) == "string" and objectives or "") .. "\n" .. (type(desc) == "string" and desc or "")
                end
            end
            local useItem
            if type(GetQuestLogSpecialItemInfo) == "function" then
                local ok, link = pcall(GetQuestLogSpecialItemInfo, i)
                link = ok and public(link)
                useItem = link and tonumber(tostring(link):match("item:(%d+)"))
            end
            byTitle[title] = { questID = info.questID, text = text:lower(), useItem = useItem }
        end
    end
end

local function rebuildBags()
    bagsDirty = false
    wipe(heldNames); wipe(heldIDs)
    local C = C_Container
    local numSlots = (C and C.GetContainerNumSlots) or GetContainerNumSlots
    if not numSlots then return end
    for bag = 0, 4 do
        local okN, n = pcall(numSlots, bag)
        for slot = 1, (okN and tonumber(n)) or 0 do
            local link, isQuest, itemID
            if C and C.GetContainerItemInfo then
                local ok, info = pcall(C.GetContainerItemInfo, bag, slot)
                link = ok and info and info.hyperlink
                itemID = ok and info and public(info.itemID)
            elseif GetContainerItemInfo then
                local ok, _, _, _, _, _, _, l = pcall(GetContainerItemInfo, bag, slot)
                link = ok and l
            end
            if link then
                if C and C.GetContainerItemQuestInfo then
                    local ok, q = pcall(C.GetContainerItemQuestInfo, bag, slot)
                    isQuest = ok and q and q.isQuestItem
                elseif GetContainerItemQuestInfo then
                    local ok, q = pcall(GetContainerItemQuestInfo, bag, slot)
                    isQuest = ok and q
                end
                link = public(link)
                itemID = tonumber(itemID) or (type(link) == "string" and tonumber(link:match("item:(%d+)")))
                if itemID then heldIDs[itemID] = true end
                local name = isQuest and type(link) == "string" and link:match("%[(.-)%]")
                if name and name ~= "" then heldNames[name:lower()] = true end
            end
        end
    end
end

-- the quest is Questie's business (Mobs/MobHelperItems.lua) when its database knows it
local function knownToQuestie(questID)
    local DB = NA.QuestieDB
    if not (DB and DB.On and DB.On()) then return false end
    local ok, name = pcall(DB.Quest, questID, "name")
    return ok and name ~= nil
end

local function namesHeldItem(text)
    for name in pairs(heldNames) do
        if text:find(name, 1, true) then return true end
    end
    return false
end

-- Every quest the tooltip names has no open count, Questie does not know it, and you hold its
-- usable item or its text names a quest item you hold. titles/quests = from Mobs/QuestMobMarker.lua (tooltip titles, { title, open }).
function MT.AllHeld(unit, titles, quests)
    if not (titles and #titles > 0) then return false end
    if questsDirty then rebuildQuests() end
    if bagsDirty then rebuildBags() end
    if next(heldIDs) == nil then return false end
    for _, title in ipairs(titles) do
        for _, t in ipairs(quests or {}) do
            if t.title == title and (t.open or 0) > 0 then return false end
        end
        local q = byTitle[title]
        if not q or knownToQuestie(q.questID) then return false end
        if not ((q.useItem and heldIDs[q.useItem]) or namesHeldItem(q.text)) then return false end
    end
    return true
end

function MT._Dirty() questsDirty, bagsDirty = true, true end -- for _tools/mock_run.py

NA.OnInit(function()
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "BAG_UPDATE_DELAYED" }) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", function(_, e)
        if e == "BAG_UPDATE_DELAYED" then bagsDirty = true else questsDirty = true end
        if NA.QuestMobMarker and NA.db and NA.db.markQuestMobs then NA.QuestMobMarker.RequestRefresh() end
    end)
end)
