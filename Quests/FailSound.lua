-- Quests: the game's "quest failed" sound when a quest in your list fails (time ran out, the
-- escort died...). User decision 2026-11-26. Once per failure; nothing at login or for quests that
-- had already failed when first seen. The demo quests (UI/Demo.lua) count too, so you can hear it.
local ADDON, NA = ...

local Fail = {}
NA.FailSound = Fail

local known -- questID -> had it failed the last time we looked

function Fail.Play()
    local kit = SOUNDKIT and SOUNDKIT.IG_QUEST_FAILED or 847
    pcall(PlaySound, kit, "Master")
end

-- called by the tracker every time it reads the quest list
function Fail.Check(quests)
    local now = {}
    local justFailed = false
    for _, q in ipairs(quests) do
        now[q.questID] = q.isFailed and true or false
        if known and q.isFailed and known[q.questID] == false then justFailed = true end
    end
    known = now
    if justFailed then Fail.Play() end
end
