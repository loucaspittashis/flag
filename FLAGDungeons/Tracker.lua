-- =====================================================================
--  FLAG Dungeons - Tracker.lua
--  Hover a dungeon quest in the game's quest tracker (the list of your
--  quests on the right): the tooltip says how to do it (ns.HowTo).
--  Only hooks (hooksecurefunc) - never changes the tracker itself.
-- =====================================================================
local ADDON, ns = ...

local hooked = {}
local ours   -- the block our lines are showing for

local function QuestOf(block)
    if type(block) ~= "table" then return nil end
    local q = rawget(block, "id") or rawget(block, "questID")
    if type(q) == "number" and not ns.IsSecret(q) then return q end
end

local function OnEnter(_, block)
    local qid = QuestOf(block)
    local how = qid and ns.HowTo and ns.HowTo(qid)
    if not how then return end
    -- the tracker may have shown its own tooltip already: add to it
    if not (GameTooltip:IsShown() and GameTooltip:GetOwner() == block) then
        GameTooltip:SetOwner(block, "ANCHOR_LEFT")
        GameTooltip:SetText(ns.QuestTitle and ns.QuestTitle(qid) or "Quest", 1, 1, 1, 1, true)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("FLAG Dungeons - how to do it", 1, 0.78, 0.25)
    GameTooltip:AddLine(how, 0.9, 0.9, 0.9, true)
    GameTooltip:Show()
    ours = block
end

local function OnLeave(_, block)
    if ours and ours == block and GameTooltip:GetOwner() == block then GameTooltip:Hide() end
    ours = nil
end

-- the tracker's quest sections (names differ between game versions)
local function Hook()
    for _, name in ipairs({ "QuestObjectiveTracker", "CampaignQuestObjectiveTracker", "QUEST_TRACKER_MODULE", "CAMPAIGN_QUEST_TRACKER_MODULE" }) do
        local t = _G[name]
        if type(t) == "table" and not hooked[t] and type(t.OnBlockHeaderEnter) == "function" then
            hooked[t] = true
            pcall(hooksecurefunc, t, "OnBlockHeaderEnter", OnEnter)
            if type(t.OnBlockHeaderLeave) == "function" then pcall(hooksecurefunc, t, "OnBlockHeaderLeave", OnLeave) end
        end
    end
end
ns.HookTracker = Hook   -- (tests)

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and name ~= "Blizzard_ObjectiveTracker" then return end
    Hook()
end)
