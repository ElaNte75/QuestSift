-- UI: the card around a special quest in the list - a class quest, a timed quest, an escort quest
-- (and one that failed). A thin frame in the card's colour around the whole quest (round icon,
-- title, objectives, use button), a soft dark background with a touch of that colour, and a header
-- on top: "CLASS QUEST" (with your class emblem) / "TIMED QUEST" / "ESCORT QUEST", joined when a
-- quest is more than one ("CLASS QUEST - TIMED"). A timed quest shows its time left at the right
-- of the header, counting down (red in the last minute).
-- Colour: failed = red; class quest = your class colour; timed = teal; escort = steel blue (neutral:
-- no class has them, user decision 2026-11-26). At 0:00 the list re-reads the game: the quest shows failed.
-- UI/QuestBlock.lua calls Card.Apply; UI/QuestSection.lua leaves room for it
-- (block.topPad above the quest, block.bottomPad below).
local ADDON, NA = ...

local Card = {}
NA.QuestCard = Card

local FONT = "Fonts\\FRIZQT__.TTF"
local WHITE = "Interface\\Buttons\\WHITE8x8"
local LEFT = -31      -- from the quest's left edge: room for the round icon
local RIGHT = 3       -- past the quest's right edge
local BOTTOM = 6      -- room under the last line
local HEADER_GAP = 13 -- between the header and the title (the round icon reaches up a little)

local RED = { 1, 0.25, 0.2 }
local TEAL = { 0.25, 0.85, 0.75 }  -- timed: no class has this colour
local STEEL = { 0.62, 0.72, 0.85 } -- escort: no class has this colour either

local function edge(card)
    local t = card:CreateTexture(nil, "BORDER")
    t:SetTexture(WHITE)
    return t
end

local function headText(card)
    local fs = card:CreateFontString(nil, "OVERLAY")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
    return fs
end

-- the time left, once a second while the quest is on screen
local function tick(card, elapsed)
    card.acc = (card.acc or 0) + elapsed
    if card.acc < 0.2 then return end
    card.acc = 0
    local left = math.max((card.endsAt or 0) - GetTime(), 0)
    card.timer:SetText(NA.QuestState.FormatTime(left))
    -- time is up: read the quest again now (it shows failed), don't wait for the next refresh
    if left <= 0 and not card.askedAtZero then
        card.askedAtZero = true
        if NA.Tracker and NA.Tracker.RequestRefresh then NA.Tracker.RequestRefresh() end
    end
    if left < 60 then card.timer:SetTextColor(RED[1], RED[2], RED[3]) else card.timer:SetTextColor(1, 1, 1) end
end

local function create(block)
    local card = CreateFrame("Frame", nil, block.frame)
    card:SetFrameLevel(math.max(block.frame:GetFrameLevel() - 1, 0))

    local bg = card:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture(WHITE)
    bg:SetAllPoints()
    card.bg = bg

    -- header strip: a little stronger colour behind the header words
    local strip = card:CreateTexture(nil, "BACKGROUND", nil, 1)
    strip:SetTexture(WHITE)
    strip:SetPoint("TOPLEFT", 1, -1)
    strip:SetPoint("TOPRIGHT", -1, -1)
    card.strip = strip

    card.top, card.bottom, card.left, card.right = edge(card), edge(card), edge(card), edge(card)
    card.top:SetPoint("TOPLEFT"); card.top:SetPoint("TOPRIGHT"); card.top:SetHeight(1)
    card.bottom:SetPoint("BOTTOMLEFT"); card.bottom:SetPoint("BOTTOMRIGHT"); card.bottom:SetHeight(1)
    card.left:SetPoint("TOPLEFT"); card.left:SetPoint("BOTTOMLEFT"); card.left:SetWidth(1)
    card.right:SetPoint("TOPRIGHT"); card.right:SetPoint("BOTTOMRIGHT"); card.right:SetWidth(1)

    card.head = headText(card)
    card.head:SetJustifyH("LEFT")
    card.timer = headText(card)
    card.timer:SetJustifyH("RIGHT")

    block.card = card
    return card
end

-- which cards a quest has: class, timed, escort, failed (each true / false)
-- (also asked by UI/CardOpen.lua: the list opens when a quest gets a card)
function Card.Kinds(q)
    local CQ = NA.ClassQuests
    return {
        class = CQ and CQ.IsClassQuest(q) or false,
        -- (a failed timed quest keeps its "TIMED"; a helper item that runs out counts too: Data/HelperItems.lua)
        timed = q.timeLeft ~= nil or q.isTimed == true or q.itemTimeLeft ~= nil,
        escort = q.isEscort and true or false,
        failed = q.isFailed and true or false,
    }
end

-- shows / hides the card for this quest; returns the room it needs above and below the quest
function Card.Apply(block, q, height, fsz)
    local CQ = NA.ClassQuests
    local k = Card.Kinds(q)
    local isClass, timed, escort, failed = k.class, k.timed, k.escort, k.failed
    local timeLeft = q.timeLeft or q.itemTimeLeft
    if not (isClass or timed or escort or failed) then
        if block.card then
            block.card:SetScript("OnUpdate", nil)
            block.card:Hide()
        end
        return 0, 0
    end
    local card = block.card or create(block)

    -- header words and colour
    local parts = {}
    if isClass then parts[#parts + 1] = "CLASS QUEST" end
    if timed then parts[#parts + 1] = isClass and "TIMED" or "TIMED QUEST" end
    if escort then parts[#parts + 1] = (isClass or timed) and "ESCORT" or "ESCORT QUEST" end
    if failed then parts[#parts + 1] = (#parts > 0) and "FAILED" or "QUEST FAILED" end
    local c
    if failed then c = RED
    elseif isClass then c = CQ.ClassColor()
    elseif timed then c = TEAL
    else c = STEEL end
    local r, g, b = c[1], c[2], c[3]

    local headSize = math.max(fsz - 2, 8)
    local headH = headSize + 6
    local topPad = headH + HEADER_GAP
    local emblem = isClass and (CQ.IconMarkup(headSize + 2) .. " ") or ""

    card.head:SetFont(FONT, headSize, "")
    card.head:SetText(emblem .. table.concat(parts, " - "))
    card.head:SetTextColor(r, g, b)
    card.head:ClearAllPoints()
    card.head:SetPoint("LEFT", card, "TOPLEFT", 6, -(headH / 2) - 1)

    card.timer:SetFont(FONT, headSize, "")
    card.timer:ClearAllPoints()
    card.timer:SetPoint("RIGHT", card, "TOPRIGHT", -6, -(headH / 2) - 1)
    if timeLeft and not failed then
        card.endsAt = GetTime() + timeLeft
        card.askedAtZero = nil
        card.acc = 1
        card.timer:Show()
        card:SetScript("OnUpdate", tick)
        tick(card, 0)
    else
        card.timer:Hide()
        card:SetScript("OnUpdate", nil)
    end

    card.strip:SetHeight(headH)
    card.strip:SetVertexColor(r, g, b, 0.18)
    card.bg:SetVertexColor(r * 0.12, g * 0.12, b * 0.12, 0.55)
    for _, t in ipairs({ card.top, card.bottom, card.left, card.right }) do t:SetVertexColor(r, g, b, 0.9) end

    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", block.frame, "TOPLEFT", LEFT, topPad)
    card:SetPoint("BOTTOMRIGHT", block.frame, "TOPRIGHT", RIGHT, -(height + BOTTOM))
    card:Show()
    return topPad, BOTTOM + 2
end
