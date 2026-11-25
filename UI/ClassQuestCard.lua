-- UI: the card around a class quest in the list.
-- A thin frame in your class colour around the whole quest (round icon, title, objectives, use button),
-- a soft dark background with a touch of the class colour, and a "CLASS QUEST" header on top with
-- your class emblem. UI/QuestBlock.lua calls Card.Apply; UI/QuestSection.lua leaves room for it
-- (block.topPad above the quest, block.bottomPad below).
local ADDON, NA = ...

local Card = {}
NA.ClassQuestCard = Card

local FONT = "Fonts\\FRIZQT__.TTF"
local WHITE = "Interface\\Buttons\\WHITE8x8"
local LEFT = -31      -- from the quest's left edge: room for the round icon
local RIGHT = 3       -- past the quest's right edge
local BOTTOM = 6      -- room under the last line
local HEADER_GAP = 13 -- between the header and the title (the round icon reaches up a little)

local function edge(card)
    local t = card:CreateTexture(nil, "BORDER")
    t:SetTexture(WHITE)
    return t
end

local function create(block)
    local card = CreateFrame("Frame", nil, block.frame)
    card:SetFrameLevel(math.max(block.frame:GetFrameLevel() - 1, 0))

    local bg = card:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture(WHITE)
    bg:SetAllPoints()
    card.bg = bg

    -- header strip: a little stronger class colour behind the "CLASS QUEST" words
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

    local head = card:CreateFontString(nil, "OVERLAY")
    head:SetJustifyH("LEFT")
    head:SetShadowOffset(1, -1)
    head:SetShadowColor(0, 0, 0, 1)
    card.head = head

    block.card = card
    return card
end

-- shows / hides the card for this quest; returns the room it needs above and below the quest
function Card.Apply(block, isClass, height, fsz)
    if not isClass then
        if block.card then block.card:Hide() end
        return 0, 0
    end
    local card = block.card or create(block)
    local CQ = NA.ClassQuests
    local c = CQ.ClassColor()
    local r, g, b = c[1], c[2], c[3]

    local headSize = math.max(fsz - 2, 8)
    local headH = headSize + 6
    local topPad = headH + HEADER_GAP

    card.head:SetFont(FONT, headSize, "")
    card.head:SetText(CQ.IconMarkup(headSize + 2) .. " CLASS QUEST")
    card.head:SetTextColor(r, g, b)
    card.head:ClearAllPoints()
    card.head:SetPoint("LEFT", card, "TOPLEFT", 6, -(headH / 2) - 1)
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
