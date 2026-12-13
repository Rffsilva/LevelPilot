-- LevelPilot: Core
-- Saved settings, event dispatch, the refresh loop and slash commands.

local ADDON, ns = ...
_G.LevelPilot = ns

ns.name = ADDON
ns.ready = false       -- quest data loaded and usable
ns.status = "Starting" -- shown in the frame while not ready

BINDING_HEADER_LEVELPILOT = "LevelPilot"
BINDING_NAME_LEVELPILOT_TOGGLE = "Show / hide the guide"
BINDING_NAME_LEVELPILOT_SKIP = "Skip the current quest"
_G["BINDING_NAME_CLICK LevelPilotTargetButton:LeftButton"] = "Target the current quest mob"

local defaults = {
  autoAccept = false,  -- accept quests automatically (hold Shift to stop)
  autoTurnIn = false,  -- hand in quests automatically
  showNext = true,     -- show the "up next" list under the arrow
  nextCount = 3,
  locked = false,
  sound = true,
  killPriority = 1,    -- 1 off (nearest first), 2 on, 3 strong
  maxAbove = 2,        -- pick up quests up to this many levels above you
  groupQuests = false, -- suggest group / elite quests
  scale = 1,
  shown = true,
  mapPin = true,
  zoneAdvice = true,   -- zone verdict along the bottom of the frame
  errands = true,      -- sell, repair and trainer stops
  planSteer = true,    -- let the plan send you to a faster zone
  party = true,        -- compare quests with party members and favour shared ones
  groupPlan = true,    -- in a party: follow the party's plan and the same next quest (off: your own solo plan)
  rares = true,        -- shout when a rare mob is in front of you
  gear = true,         -- upgrade lines on tooltips, reward and bag advice
  announce = true,     -- show each new instruction in the middle of the screen
  mini = false,        -- the guide folded down to its header line
  minimap = true,      -- a small button on the minimap
  minimapAngle = 205,  -- where on the minimap's edge, in degrees
  welcomed = false,    -- the first-run welcome was shown
}

local charDefaults = {
  ignored = {}, -- [questId] = true, quests the player chose to skip
}

local function applyDefaults(target, source)
  for key, value in pairs(source) do
    if target[key] == nil then
      if type(value) == "table" then
        target[key] = {}
        applyDefaults(target[key], value)
      else
        target[key] = value
      end
    end
  end
end

function ns.Print(message)
  local frame = DEFAULT_CHAT_FRAME
  if frame then frame:AddMessage("|cff33d6ffLevelPilot|r: " .. tostring(message)) end
end

--------------------------------------------------------------------------------
-- Events
--------------------------------------------------------------------------------

local handlers = {}
local eventFrame = CreateFrame("Frame")
ns.eventFrame = eventFrame

eventFrame:SetScript("OnEvent", function(_, event, ...)
  local list = handlers[event]
  if not list then return end
  for i = 1, #list do list[i](event, ...) end
end)

--- Run `fn(event, ...)` whenever `event` fires. An event this client doesn't know is ignored.
function ns.On(event, fn)
  local list = handlers[event]
  if not list then
    if not pcall(eventFrame.RegisterEvent, eventFrame, event) then return end
    list = {}
    handlers[event] = list
  end
  list[#list + 1] = fn
end

--------------------------------------------------------------------------------
-- Refresh loop
--------------------------------------------------------------------------------

local dirty = false
local sinceTick, sinceRebuild = 0, 0

--- Ask for the step list to be rebuilt. Many events arrive in a burst, so the rebuild itself is
--- delayed a moment and happens once.
function ns.RequestRebuild()
  dirty = true
end

-- One bad step must never stop the guide or flood the chat: report each fault once, carry on.
local reported = {}
function ns.Safe(fn, ...)
  local ok, result = pcall(fn, ...)
  if ok then return result end
  result = tostring(result)
  if not reported[result] then
    reported[result] = true
    ns.Print("|cffff5555error|r (please report): " .. result)
  end
  return nil
end

local function onUpdate(_, elapsed)
  sinceTick = sinceTick + elapsed
  sinceRebuild = sinceRebuild + elapsed
  if dirty and sinceRebuild >= 0.3 and ns.ready then
    dirty = false
    sinceRebuild = 0
    ns.Safe(ns.Planner.Rebuild)
    sinceTick = 1
  end
  if sinceTick >= 0.4 then
    sinceTick = 0
    if ns.ready then ns.Safe(ns.Planner.Tick) end
    ns.Safe(ns.UI.Refresh)
  end
end

--------------------------------------------------------------------------------
-- Startup
--------------------------------------------------------------------------------

ns.On("ADDON_LOADED", function(_, name)
  if name ~= ADDON then return end
  LevelPilotDB = LevelPilotDB or {}
  LevelPilotCharDB = LevelPilotCharDB or {}
  applyDefaults(LevelPilotDB, defaults)
  applyDefaults(LevelPilotCharDB, charDefaults)
  ns.db = LevelPilotDB
  ns.char = LevelPilotCharDB
end)

ns.On("PLAYER_LOGIN", function()
  ns.UI.Create()
  eventFrame:SetScript("OnUpdate", onUpdate)

  local ok, message = ns.Data.Init()
  if not ok then
    ns.status = "|cffff5555No quest database.|r\n" .. tostring(message or "")
    ns.Print("can't find where quests are. " .. tostring(message or ""))
    return
  end

  ns.status = "Loading quest data..."
  -- A moment after login the quest log and completed quests are filled in.
  C_Timer.After(1.5, function()
    ns.Quests.BuildPool(function()
      ns.Safe(ns.Zones.Build)
      ns.Safe(ns.Town.Build)
      ns.Safe(ns.Rares.Build)
      ns.Safe(ns.Gear.HookTooltips)
      ns.ready = true
      ns.RequestRebuild()
      if not ns.db.welcomed then
        ns.db.welcomed = true
        ns.Print("is guiding you. Follow the arrow: it always shows the next thing to do.")
        ns.Print("Click the map button for zone advice, /lp plan for the plan, /lp for help and options.")
        ns.UI.Announce("LevelPilot is guiding you", "Follow the arrow: it always shows the next thing to do.")
      end
    end)
  end)
end)

local rebuildEvents = {
  "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "PLAYER_LEVEL_UP",
  "UNIT_QUEST_LOG_CHANGED", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE",
}
for _, event in ipairs(rebuildEvents) do
  ns.On(event, ns.RequestRebuild)
end
ns.On("QUEST_TURNED_IN", function() ns.Zones.MarkDirty() end)
ns.On("PLAYER_LEVEL_UP", function(_, level)
  ns.Zones.MarkDirty()
  if type(level) == "number" then
    ns.UI.Announce(("Level %d!"):format(level),
      "Keep going.")
  end
end)

--------------------------------------------------------------------------------
-- Commands
--------------------------------------------------------------------------------

function ns.Toggle()
  ns.db.shown = not ns.db.shown
  ns.UI.Refresh()
  if not ns.db.shown then ns.Print("hidden. Type /lp to show it again.") end
end

--- Open a quest in the quest log, whichever quest log this client has.
---@return boolean opened
function ns.OpenQuest(questId, title)
  if not questId then return false end
  local index
  if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
    local ok, found = pcall(C_QuestLog.GetLogIndexForQuestID, questId)
    index = ok and found or nil
  end
  if (not index or index == 0) and GetQuestLogIndexByID then
    local ok, found = pcall(GetQuestLogIndexByID, questId)
    index = ok and found or nil
  end
  if not index or index == 0 then
    ns.Print(("\"%s\" is not in your quest log yet. The arrow leads to who gives it."):format(title or "That quest"))
    return false
  end
  -- The newer quest log, on the map.
  if QuestMapFrame_OpenToQuestDetails then
    if pcall(QuestMapFrame_OpenToQuestDetails, questId) then return true end
  end
  -- The classic quest log window.
  local opened = false
  if QuestLogFrame then
    if not QuestLogFrame:IsShown() then
      if ShowUIPanel then pcall(ShowUIPanel, QuestLogFrame) else pcall(QuestLogFrame.Show, QuestLogFrame) end
    end
    opened = QuestLogFrame:IsShown() and true or false
  elseif ToggleQuestLog then
    opened = pcall(ToggleQuestLog)
  end
  if C_QuestLog and C_QuestLog.SetSelectedQuest then pcall(C_QuestLog.SetSelectedQuest, questId) end
  if QuestLog_SetSelection then
    pcall(QuestLog_SetSelection, index)
  elseif SelectQuestLogEntry then
    pcall(SelectQuestLogEntry, index)
  end
  if QuestLog_Update then pcall(QuestLog_Update) end
  if not opened then ns.Print("couldn't open the quest log from here. Press L and look for \"" .. (title or "?") .. "\".") end
  return opened
end

--- Skip the quest of the current step: it is not suggested again on this character.
function ns.SkipCurrent()
  local step = ns.Planner.current
  if step and step.kind == "dungeon" then
    ns.Plan.dungeonSnoozed = GetTime() + 1800
    ns.Print(("not going to %s for now. It can come back in 30 minutes."):format(step.title or "the dungeon"))
    ns.Planner.current = nil
    ns.RequestRebuild()
    return
  end
  if step and step.kind == "travel" then
    ns.Planner.travelSnoozed = GetTime() + 1800
    ns.Print(("not going to %s for now. It can come back in 30 minutes."):format(step.title or "that zone"))
    ns.Planner.current = nil
    ns.RequestRebuild()
    return
  end
  if step and step.kind == "errand" then
    ns.Town.Skip(step)
    ns.Planner.current = nil
    ns.RequestRebuild()
    return
  end
  if not step or not step.questId then
    ns.Print("nothing to skip right now.")
    return
  end
  ns.char.ignored[step.questId] = true
  if ns.char.focus and ns.char.focus.id == step.questId then ns.char.focus = nil end
  ns.Print(("skipping \"%s\". Type /lp unskip to bring skipped quests back."):format(step.title or "?"))
  ns.Planner.current = nil
  ns.RequestRebuild()
end

function ns.Unskip()
  local count = 0
  for questId in pairs(ns.char.ignored) do
    ns.char.ignored[questId] = nil
    count = count + 1
  end
  ns.Print(("brought back %d skipped quest(s)."):format(count))
  ns.RequestRebuild()
end

_G.LevelPilot_Toggle = function() ns.Toggle() end
_G.LevelPilot_Skip = function() ns.SkipCurrent() end

SLASH_LEVELPILOT1 = "/lp"
SLASH_LEVELPILOT2 = "/levelpilot"
SlashCmdList.LEVELPILOT = function(input)
  local command = (input or ""):lower():match("^%s*(%S*)")
  if command == "" then
    ns.Toggle()
  elseif command == "options" or command == "config" or command == "settings" then
    ns.Options.Toggle()
  elseif command == "group" or command == "solo" then
    ns.db.groupPlan = command == "group"
    ns.Print(ns.db.groupPlan and "group plan: in a party you follow the party's plan and the same next quest."
      or "solo plan: you follow your own plan, also in a party.")
    ns.Plan.MarkDirty()
    ns.RequestRebuild()
  elseif command == "party" then
    local lines = ns.Party.Status()
    if #lines == 0 then ns.Print("you are not in a party.") end
    for _, line in ipairs(lines) do ns.Print(line) end
    if #lines > 0 then
      ns.Print(("%d messages sent, %d refused by the game and sent again. Plan mode: %s."):format(
        ns.Party.sent or 0, ns.Party.refused or 0, ns.db.groupPlan and "group" or "solo"))
    end
  elseif command == "plan" then
    ns.Plan.Toggle()
  elseif command == "zones" or command == "advisor" or command == "cleanup" then
    ns.Advisor.Toggle()
  elseif command == "trainer" then
    ns.Town.EnableTrainer()
  elseif command == "pin" then
    ns.UI.Pick()
  elseif command == "unpin" then
    ns.Planner.Pin(nil)
  elseif command == "skip" then
    ns.SkipCurrent()
  elseif command == "unskip" then
    ns.Unskip()
  elseif command == "lock" then
    ns.db.locked = not ns.db.locked
    ns.Print(ns.db.locked and "frame locked." or "frame unlocked: drag it where you want it.")
  elseif command == "reset" then
    ns.UI.ResetPosition()
    ns.Print("frame moved back to the middle of the screen.")
  else
    ns.Print("commands:")
    ns.Print("  /lp - show or hide the guide")
    ns.Print("  /lp plan - the fastest route for the next levels, with dungeons")
    ns.Print("  /lp zones - where to quest next, what to pick up, and quest log cleanup")
    ns.Print("  /lp options - settings   |   /lp trainer - turn trainer reminders back on")
    ns.Print("  /lp pin - choose a quest to do first   |   /lp unpin - back to the usual order")
    ns.Print("  /lp skip - skip the current quest   |   /lp unskip - bring skipped quests back")
    ns.Print("  /lp lock - lock or unlock the frame   |   /lp reset - move the frame back")
  end
end
