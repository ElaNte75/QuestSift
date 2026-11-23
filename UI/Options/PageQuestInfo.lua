-- Options page "Quest info": the small box on mouse-over (UI/QuestInfo.lua) and the quest details
-- window opened with the "i" button (UI/QuestInfoWindow.lua).
local ADDON, NA = ...

NA.Options.AddPage("questinfo", "Quest info", function(parent)
    local W = NA.Widgets
    local Win = NA.QuestInfoWindow
    local st = W.Stack(parent)
    local refreshers = {}
    local function add(w) refreshers[#refreshers + 1] = w.Refresh; return w end
    local function relist() if NA.Tracker then NA.Tracker.RequestRefresh() end end

    st:Add(W.PageHeader(parent, "Quest info", "What a quest asks of you, in a few words, and what it gives."), "header")

    local deps, hoverCheck, buttonCheck = {}, nil, nil
    local dbCheck, stepsCheck
    local function refreshDeps()
        if dbCheck then W.SetActive(dbCheck, NA.QuestieDB and NA.QuestieDB.Found()) end
        if stepsCheck then W.SetActive(stepsCheck, NA.QuestieDB and NA.QuestieDB.On()) end
        local all = NA.QuestInfo.Enabled()
        if hoverCheck then W.SetActive(hoverCheck, all) end
        if buttonCheck then W.SetActive(buttonCheck, all) end
        local on = Win.ButtonOn()
        for _, r in ipairs(deps) do W.SetActive(r, on) end
        if deps.opacity then W.SetActive(deps.opacity, on and NA.db.questInfoBackground ~= false) end
    end
    -- Questie's database (the add-on QuestieDB, optional): the source of the extra quest information
    -- used by the quest steps here, the bag marks and the helper items on mobs
    local QDBL = NA.QuestieDB
    st:Add(W.Section(parent, "QuestieDB"), "section")
    dbCheck = st:Add(add(W.Checkbox(parent, "Use QuestieDB",
        "Questie's quest database (a free add-on of its own). It knows every quest an item is for, which mobs drop it, and who you hand a quest in to. Used for the quest steps below, the bag marks (Bags page) and the helper items on mobs (Quest mobs page).",
        function() return NA.db.useQuestieDB ~= false end,
        function(v)
            NA.db.useQuestieDB = v
            refreshDeps(); Win.Refresh(); relist()
            if NA.BagQuestItems then NA.BagQuestItems.Refresh() end
            if NA.QuestMobMarker then NA.QuestMobMarker.RefreshAll() end
        end)), "row")
    stepsCheck = st:Add(add(W.Checkbox(parent, "Step by step",
        "Items the quest needs but doesn't count (and which mobs drop them), where each objective is, special steps and who to hand it in to. In the summary and in the window.",
        function() return NA.db.questSteps ~= false end,
        function(v) NA.db.questSteps = v; Win.Refresh() end)), "sub")
    local status = QDBL and QDBL.Status() or "missing"
    if status == "loaded" then
        st:Add(W.Note(parent, "|cff55dd55QuestieDB found.|r"), "note")
    elseif status == "off" then
        -- in the AddOns folder but turned off in the add-on list: turn it on, then reload
        local note = st:Add(W.Note(parent, "|cffffd14dQuestieDB is installed but turned off|r in the add-on list. Turn it on to get these."), "note")
        local onRow = st:Add(W.Row(parent, "Turn it on"), "row")
        local btn
        btn = onRow:SetControl(W.ControlButton(onRow, "Turn on QuestieDB", function()
            if btn.reload then ReloadUI(); return end
            if QDBL.TurnOn() then
                note.text:SetText("|cff55dd55QuestieDB is turned on.|r It loads after a reload.")
                btn.text:SetText("Reload now")
                btn.reload = true
            else
                note.text:SetText("|cffff6655Could not turn it on.|r Turn it on in the add-on list (AddOns button at character select).")
            end
        end))
    else
        st:Add(W.Note(parent, "|cffff6655QuestieDB not found.|r Install the add-on \"QuestieDB\" to get these. It is on CurseForge."), "note")
        local getRow = st:Add(W.Row(parent, "Get it"), "row")
        getRow:SetControl(W.ControlButton(getRow, "How to get QuestieDB", function() NA.QuestieDBHelp.Show() end))
    end

    st:Add(W.Section(parent, "Quest info"), "section")
    st:Add(add(W.Checkbox(parent, "Enable quest info",
        "Ticked: the summary on mouse-over and the \"i\" button with the details window, as set below. Unticked: none of them, the list works as without this.",
        function() return NA.QuestInfo.Enabled() end,
        function(v)
            NA.db.questInfoEnabled = v
            if not v then Win.Hide() end
            refreshDeps(); relist()
        end)), "row")

    st:Add(W.Section(parent, "Mouse over a quest"), "section")
    hoverCheck = st:Add(add(W.Checkbox(parent, "Show a short summary",
        "With the mouse over a quest in the list, a small box says what to do, how far it is and what each objective needs.",
        function() return NA.db.questInfoHover ~= false end,
        function(v) NA.db.questInfoHover = v end)), "row")

    st:Add(W.Section(parent, "Details window"), "section")
    buttonCheck = st:Add(add(W.Checkbox(parent, "Show the \"i\" button",
        "A small \"i\" button next to each quest in the list. Click it to open a window with what to do, the quest's text and its rewards; click it again (or the X) to close it. The window can be moved by its title.",
        function() return NA.db.questInfoButton ~= false end,
        function(v)
            NA.db.questInfoButton = v
            if not v then Win.Hide() end
            refreshDeps(); relist()
        end)), "row")
    deps[#deps + 1] = st:Add(add(W.Checkbox(parent, "Show the rewards",
        "The window lists the items you get (and the ones to choose from), the money and the experience. Mouse over an item to see it.",
        function() return Win.RewardsOn() end,
        function(v) NA.db.questInfoRewards = v; Win.Refresh() end)), "row")

    local fontRow = st:Add(W.Row(parent, "Text size"), "row")
    add(fontRow:SetControl(W.Slider(fontRow, Win.MIN_FONT, Win.MAX_FONT, 1, " px",
        function() return Win.FontSize() end,
        function(v) NA.db.questInfoFont = v; Win.Refresh() end,
        nil, { majorEvery = 1 })))
    deps[#deps + 1] = fontRow
    local wRow = st:Add(W.Row(parent, "Width"), "row")
    add(wRow:SetControl(W.Slider(wRow, Win.MIN_W, Win.MAX_W, 10, " px",
        function() return Win.Width() end,
        function(v) NA.db.questInfoWidth = v; Win.Refresh() end,
        nil, { majorEvery = 100 })))
    deps[#deps + 1] = wRow
    local hRow = st:Add(W.Row(parent, "Height"), "row")
    add(hRow:SetControl(W.Slider(hRow, Win.MIN_H, Win.MAX_H, 10, " px",
        function() return Win.Height() end,
        function(v) NA.db.questInfoHeight = v; Win.Refresh() end,
        nil, { majorEvery = 100 })))
    deps[#deps + 1] = hRow
    local scaleRow = st:Add(W.Row(parent, "Window scale"), "row")
    add(scaleRow:SetControl(W.Slider(scaleRow, Win.MIN_SCALE, Win.MAX_SCALE, 5, "%",
        function() return Win.Scale() end,
        function(v) NA.db.questInfoScale = v; Win.ApplyLook() end,
        nil, { majorEvery = 30 })))
    deps[#deps + 1] = scaleRow
    local bgCheck = st:Add(add(W.Checkbox(parent, "Show a background",
        "A dark panel with a thin gold edge behind the window. Untick it for text only.",
        function() return NA.db.questInfoBackground ~= false end,
        function(v) NA.db.questInfoBackground = v; refreshDeps(); Win.ApplyLook() end)), "row")
    deps[#deps + 1] = bgCheck
    local opacityRow = st:Add(W.Row(parent, "Opacity"), "sub")
    add(opacityRow:SetControl(W.Slider(opacityRow, 10, 100, 5, "%",
        function() return tonumber(NA.db.questInfoOpacity) or 85 end,
        function(v) NA.db.questInfoOpacity = v; Win.ApplyLook() end,
        nil, { majorEvery = 30 })))
    deps.opacity = opacityRow
    local resetRow = st:Add(W.Row(parent, "Position"), "row")
    resetRow:SetControl(W.ControlButton(resetRow, "Back to default", function() Win.ResetPosition() end))
    deps[#deps + 1] = resetRow
    st:Add(W.Note(parent, "Every quest opens in a window of this size; what doesn't fit scrolls with the mouse wheel. Back to default puts the window next to the quest list. Esc also closes it."), "note")

    return function()
        for _, r in ipairs(refreshers) do r() end
        refreshDeps()
    end
end)
