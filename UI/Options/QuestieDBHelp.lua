-- Options: the small window "How to get QuestieDB" (button on the Quest info page when the add-on is
-- missing). The game doesn't let add-ons open a web page, so it shows the address ready to copy
-- (Ctrl+C) and the two ways to install: the CurseForge app, or by hand.
local ADDON, NA = ...

local Help = {}
NA.QuestieDBHelp = Help

Help.URL = "https://www.curseforge.com/wow/addons/questiedb"

local STEPS = {
    "|cffffd14dWith the CurseForge app|r",
    "1. Open the CurseForge app, World of Warcraft, your Forever install.",
    "2. Search for \"QuestieDB\" and click Install.",
    "3. Restart the game (a /reload is not enough for a new add-on).",
    " ",
    "|cffffd14dBy hand|r",
    "1. Copy the address below (it is selected: press Ctrl+C) and open it in your web browser.",
    "2. Download the Forever file (QuestieDB-...-Forever.zip).",
    "3. Unzip it into your game folder: _forever_\\Interface\\AddOns (you get a folder \"QuestieDB\").",
    "4. Restart the game.",
}

local frame
local function build()
    local W = NA.Widgets
    local C, S = W.colors, W.size
    local f = CreateFrame("Frame", "QuestSiftQuestieDBHelp", UIParent)
    f:SetSize(470, 300)
    f:SetPoint("CENTER")
    -- above the options window (DIALOG, level 30, its border +20): one layer higher
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetFrameLevel(100)
    f:SetToplevel(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    W.Fill(f, C.popupBg)
    W.Outline(f, C.border)
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "QuestSiftQuestieDBHelp") end -- Esc closes it

    local title = W.Text(f, S.title, C.gold)
    title:SetPoint("TOPLEFT", 14, -12)
    title:SetText("How to get QuestieDB")

    local close = W.Button(f, "X", 22, 22, function() f:Hide() end)
    close:SetPoint("TOPRIGHT", -8, -8)

    local intro = W.Text(f, S.font, C.text)
    intro:SetPoint("TOPLEFT", 14, -38)
    intro:SetPoint("RIGHT", f, "RIGHT", -14, 0)
    intro:SetText("QuestieDB is Questie's quest database, a free add-on of its own. QuestSift reads it for the bag marks, the quest steps and the helper items on mobs.")

    local last = intro
    for _, line in ipairs(STEPS) do
        local fs = W.Text(f, S.small, C.text)
        fs:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -4)
        fs:SetPoint("RIGHT", f, "RIGHT", -14, 0)
        fs:SetText(line)
        last = fs
    end

    -- the address: an edit box, so it can be selected and copied (typing in it changes nothing)
    local box = CreateFrame("EditBox", nil, f)
    box:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -10)
    box:SetPoint("RIGHT", f, "RIGHT", -14, 0)
    box:SetHeight(24)
    box:SetFontObject(ChatFontNormal)
    box:SetTextColor(1, 1, 1)
    box:SetAutoFocus(false)
    box:SetTextInsets(6, 6, 0, 0)
    W.Fill(box, C.controlBg)
    W.Outline(box, C.controlBorder)
    local function reset(self) self:SetText(Help.URL); self:HighlightText(); self:SetCursorPosition(0) end
    box:SetScript("OnTextChanged", function(self, user) if user then reset(self) end end)
    box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    box:SetScript("OnMouseUp", function(self) self:HighlightText() end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus(); f:Hide() end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    f.box = box

    -- a new frame is already "shown", so OnShow would not run the first time: Help.Show fills it
    f.Fill = function()
        box:SetText(Help.URL)
        box:SetCursorPosition(0)
        box:SetFocus()
        box:HighlightText()
    end
    -- the height follows the text
    f:SetScript("OnUpdate", function(self)
        self:SetScript("OnUpdate", nil)
        local top, bottom = self:GetTop(), box:GetBottom()
        if top and bottom then self:SetHeight(top - bottom + 16) end
    end)
    return f
end

function Help.Show()
    frame = frame or build()
    frame:Show()
    frame.Fill()
end

function Help.Hide() if frame then frame:Hide() end end
