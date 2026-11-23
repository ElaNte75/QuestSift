-- Options page "Bags": marks on the quest items in your bags (Items/BagQuestItems.lua).
local ADDON, NA = ...

NA.Options.AddPage("bags", "Bags", function(parent)
    local W = NA.Widgets
    local BQ = NA.BagQuestItems
    local st = W.Stack(parent)
    local refreshers = {}
    local function add(w) refreshers[#refreshers + 1] = w.Refresh; return w end
    local deps = {}
    local function refreshDeps()
        for _, r in ipairs(deps) do W.SetActive(r, BQ.IsOn()) end
    end

    st:Add(W.PageHeader(parent, "Bags", "Which quest items in your bags are still needed."), "header")

    st:Add(add(W.Checkbox(parent, "Mark quest items in the bags",
        "Keep, maybe keep, or throw away: a mark on each quest item, and its tooltip says which quest it is for.",
        function() return BQ.IsOn() end,
        function(v) BQ.Set(v); refreshDeps() end)), "row")

    -- where the database comes from: the Quest info page
    local QDBL = NA.QuestieDB
    st:Add(W.Note(parent, (QDBL and QDBL.On()) and "The \"maybe\" and \"throw away\" marks come from QuestieDB (on, Quest info page)."
        or "|cffff6655Only the \"keep\" mark for now:|r the \"maybe\" and \"throw away\" marks need QuestieDB (Quest info page)."), "note")

    -- size and place (both kinds)
    st:Add(W.Section(parent, "Mark"), "section")
    local sizeRow = st:Add(W.Row(parent, "Size"), "row")
    add(sizeRow:SetControl(W.Slider(sizeRow, BQ.MIN_SIZE, BQ.MAX_SIZE, 1, " px",
        function() return BQ.Size() end,
        function(v) NA.db.bagMarkSize = v; BQ.Refresh() end,
        nil, { majorEvery = 4 })))
    deps[#deps + 1] = sizeRow
    local sideRow = st:Add(W.Row(parent, "Position"), "row")
    add(sideRow:SetControl(W.Dropdown(sideRow, BQ.SIDES,
        function() return BQ.Side() end,
        function(key) NA.db.bagMarkSide = key; BQ.Refresh() end)))
    deps[#deps + 1] = sideRow

    -- picture + colour for one kind of item
    local function kindSection(title, kind, prefix, note)
        st:Add(W.Section(parent, title), "section")
        local styleRow = st:Add(W.Row(parent, "Picture"), "row")
        add(styleRow:SetControl(W.Dropdown(styleRow, BQ.STYLES,
            function() return BQ.Style(kind) end,
            function(key) NA.db[prefix .. "Style"] = key; BQ.Refresh() end)))
        deps[#deps + 1] = styleRow
        local colorRow = st:Add(W.Row(parent, "Colour"), "row")
        add(colorRow:SetControl(W.Dropdown(colorRow, BQ.COLORS,
            function() return BQ.Color(kind) end,
            function(key) NA.db[prefix .. "Color"] = key; BQ.Refresh() end)))
        deps[#deps + 1] = colorRow
        st:Add(W.Note(parent, note), "note")
    end
    kindSection("Keep: needed by a quest", "useful", "bagUseful",
        "A quest you have now needs it (the tooltip names the quest).")
    kindSection("Maybe: its quest isn't in your log", "maybe", "bagMaybe",
        "You can still take its quest (you haven't yet, or you dropped it). Keep it if you will do it. Needs QuestieDB.")
    kindSection("Throw away: not needed any more", "orphan", "bagOrphan",
        "You finished its quest, or its quest can never be yours (other faction or class). Needs QuestieDB.")

    st:Add(W.Note(parent, "Items that start a quest keep the game's own \"!\" and get only a tooltip line. Quest rewards (keys, tools) get no mark. Works with the game's bags (separate or combined) and with bag add-ons."), "note")

    return function()
        for _, r in ipairs(refreshers) do r() end
        refreshDeps()
    end
end)
