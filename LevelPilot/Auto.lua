-- LevelPilot: Auto
-- Accepts and hands in quests when you talk to an NPC, so the guide keeps flowing.
-- Holding Shift stops it for that conversation. Never picks a reward for you.
--
-- Each quest is opened automatically only once per NPC every few minutes. Without that, closing
-- a quest window with Escape went back to the NPC's list, which opened the same quest again:
-- Escape could never get out of the conversation.

local ADDON, ns = ...

local RETRY_AFTER = 300 -- seconds before the same quest at the same NPC is opened for you again
local opened = {}       -- "npc:quest" -> time it was last opened automatically

local function paused()
  return IsShiftKeyDown()
end

--- True the first time this quest comes up at this NPC; false while it was opened recently.
local function firstTime(quest)
  local key = (UnitGUID and UnitGUID("npc") or "?") .. ":" .. tostring(quest)
  local now = GetTime()
  if opened[key] and now - opened[key] < RETRY_AFTER then return false end
  opened[key] = now
  return true
end

local function skippedId(questId)
  return questId and ns.char.ignored[questId] or false
end

--- True when a quest with this title was skipped by the player. The plain quest list of an NPC
--- gives titles only, no quest IDs.
local function skippedTitle(title)
  if not title or not ns.Data.Quest then return false end
  for questId in pairs(ns.char.ignored) do
    if ns.Data.Quest.name(questId) == title then return true end
  end
  return false
end

-- NPC with a list of conversation options (most quest givers).
ns.On("GOSSIP_SHOW", function()
  if paused() or not C_GossipInfo then return end

  if ns.db.autoTurnIn and C_GossipInfo.GetActiveQuests and C_GossipInfo.SelectActiveQuest then
    for _, quest in ipairs(C_GossipInfo.GetActiveQuests() or {}) do
      if quest.isComplete and quest.questID and firstTime("in" .. quest.questID) then
        C_GossipInfo.SelectActiveQuest(quest.questID)
        return
      end
    end
  end

  if ns.db.autoAccept and C_GossipInfo.GetAvailableQuests and C_GossipInfo.SelectAvailableQuest then
    for _, quest in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do
      if quest.questID and not quest.isTrivial and not quest.repeatable and not skippedId(quest.questID)
        and firstTime("get" .. quest.questID) then
        C_GossipInfo.SelectAvailableQuest(quest.questID)
        return
      end
    end
  end
end)

-- NPC that only lists quests.
ns.On("QUEST_GREETING", function()
  if paused() then return end

  if ns.db.autoTurnIn and GetNumActiveQuests and GetActiveTitle and SelectActiveQuest then
    for index = 1, GetNumActiveQuests() do
      local title, isComplete = GetActiveTitle(index)
      if isComplete and firstTime("in" .. tostring(title)) then
        SelectActiveQuest(index)
        return
      end
    end
  end

  if ns.db.autoAccept and GetNumAvailableQuests and GetAvailableTitle and SelectAvailableQuest then
    for index = 1, GetNumAvailableQuests() do
      local title = GetAvailableTitle(index)
      local trivial = IsAvailableQuestTrivial and IsAvailableQuestTrivial(index)
      if not trivial and not skippedTitle(title) and firstTime("get" .. tostring(title)) then
        SelectAvailableQuest(index)
        return
      end
    end
  end
end)

-- The quest's description, with the Accept button.
ns.On("QUEST_DETAIL", function()
  if paused() or not ns.db.autoAccept then return end
  local questId = GetQuestID and GetQuestID()
  if skippedId(questId) then return end
  AcceptQuest()
end)

-- "Do you have what I asked for?", with the Continue button.
ns.On("QUEST_PROGRESS", function()
  if paused() or not ns.db.autoTurnIn then return end
  if IsQuestCompletable() then CompleteQuest() end
end)

-- The reward page, with the Complete Quest button.
ns.On("QUEST_COMPLETE", function()
  if paused() or not ns.db.autoTurnIn then return end
  if GetNumQuestChoices() <= 1 then GetQuestReward(1) end
end)
