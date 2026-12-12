-- LevelPilot: Quests
-- Reads the quest log, and works out which quests this character could pick up right now.

local ADDON, ns = ...

local Quests = {}
ns.Quests = Quests

local Data = ns.Data
local isEmpty = Data.IsEmpty
local band = bit.band

--- True when the single-bit `mask` is set in `value`. Plain arithmetic: race masks can be wider
--- than the 32 bits the bit library handles.
local function hasBit(value, mask)
  return mask > 0 and math.floor(value / mask) % 2 == 1
end

-- Quest tags that aren't solo leveling content.
local GROUP_TAGS = { [1] = true }                                         -- Group / Elite
local SKIP_TAGS = { [41] = true, [62] = true, [81] = true, [83] = true,   -- PvP, Raid, Dungeon, Legendary
  [84] = true, [85] = true, [88] = true, [89] = true }                    -- Escort (group), Heroic, 10/25 raid

local pool = {}      -- quests this character's race and class could ever do: array of entries
Quests.pool = pool
local dungeonPool = {} -- dungeon area id -> quests done inside that dungeon
Quests.dungeonPool = dungeonPool
local dungeonQuests = {} -- the same quests as one list
Quests.dungeonQuests = dungeonQuests
Quests.wanted = {}     -- dungeon quests worth picking up now (set by the plan)
Quests.poolProgress = 0

--------------------------------------------------------------------------------
-- Client API differences
--------------------------------------------------------------------------------

local function isCompleted(questId)
  if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
    return C_QuestLog.IsQuestFlaggedCompleted(questId)
  end
  return IsQuestFlaggedCompleted and IsQuestFlaggedCompleted(questId) or false
end
Quests.IsCompleted = isCompleted

local function questTag(questId)
  if C_QuestLog and C_QuestLog.GetQuestTagInfo then
    local info = C_QuestLog.GetQuestTagInfo(questId)
    return info and info.tagID
  elseif GetQuestTagInfo then
    return (GetQuestTagInfo(questId))
  end
end

--- A quest stays worth doing while the player is at most this many levels above it.
local function greenRange()
  if C_QuestLog and C_QuestLog.GetTrivialRange then
    return C_QuestLog.GetTrivialRange() or 6
  elseif GetQuestGreenRange then
    return GetQuestGreenRange() or 6
  end
  return 6
end

Quests.GreenRange = greenRange

local function maxQuests()
  local limit = C_QuestLog and C_QuestLog.GetMaxNumQuestsCanAccept and C_QuestLog.GetMaxNumQuestsCanAccept()
  if type(limit) == "number" and limit > 0 then return limit end
  return MAX_QUESTLOG_QUESTS or MAX_QUESTS or 20
end

--------------------------------------------------------------------------------
-- Quest log
--------------------------------------------------------------------------------

---@return table log Array of { id, title, level, group, complete, failed, objectives }.
---@return table active questId -> true for every quest in the log.
function Quests.ReadLog()
  local log, active = {}, {}

  local function add(questId, title, level, group, complete, failed)
    if not questId or questId <= 0 or active[questId] then return end
    active[questId] = true
    local objectives = C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(questId) or {}
    log[#log + 1] = {
      id = questId, title = title or Data.Quest.name(questId) or ("Quest " .. questId),
      level = level or 0, group = group or 0, complete = complete, failed = failed,
      objectives = objectives,
    }
  end

  if C_QuestLog.GetInfo then
    local count = C_QuestLog.GetNumQuestLogEntries()
    for index = 1, count do
      local info = C_QuestLog.GetInfo(index)
      if info and not info.isHeader and not info.isHidden and not info.isTask then
        local questId = info.questID
        local failed = C_QuestLog.IsFailed and C_QuestLog.IsFailed(questId) or false
        local complete = (not failed) and C_QuestLog.IsComplete and C_QuestLog.IsComplete(questId) or false
        add(questId, info.title, info.level, info.suggestedGroup, complete, failed)
      end
    end
  elseif GetQuestLogTitle then
    local count = GetNumQuestLogEntries()
    for index = 1, count do
      local title, level, group, isHeader, _, isComplete, _, questId = GetQuestLogTitle(index)
      if title and not isHeader then
        add(questId, title, level, tonumber(group), isComplete == 1 or isComplete == true, isComplete == -1)
      end
    end
  end

  return log, active
end

--- True when the quest is in the log, including under a collapsed header.
local function isActive(questId, active)
  if active[questId] then return true end
  if C_QuestLog.IsOnQuest then return C_QuestLog.IsOnQuest(questId) end
  return false
end

--------------------------------------------------------------------------------
-- The pool: every quest this race and class could do, read once per session
--------------------------------------------------------------------------------

local function list(value)
  if type(value) == "table" and next(value) ~= nil then return value end
  return nil
end

local function number(value)
  if type(value) == "number" and value ~= 0 then return value end
  return nil
end

--- Read one quest and return its pool entry, or nil when this character can never do it or it
--- isn't solo leveling content.
local function readQuest(questId)
  local Quest = Data.Quest

  local races = Quest.requiredRaces(questId)
  if races and races ~= 0 and not hasBit(races, Data.raceMask) then return nil end
  local classes = Quest.requiredClasses(questId)
  local classQuest = classes and classes ~= 0
  if classQuest and not hasBit(classes, Data.classMask) then return nil end

  local special = Quest.specialFlags(questId)
  if special and band(special, 1) ~= 0 then return nil end -- repeatable

  local zone = Quest.zoneOrSort(questId) or 0
  -- Zephras Isle is the Skyborne starting island: nobody else can quest there.
  if zone > 0 and Data.AreaMap(zone) == 2521 and not Data.isSkyborne then return nil end
  if zone < 0 and not classQuest then return nil end        -- professions, holidays, battlegrounds
  local dungeon = zone > 0 and Data.IsDungeonArea(zone) or nil

  if not isEmpty(Quest.requiredSkill(questId)) or not isEmpty(Quest.requiredRanks(questId))
    or not isEmpty(Quest.requiredMinRep(questId)) or not isEmpty(Quest.requiredMaxRep(questId))
    or number(Quest.requiredSpell(questId)) or number(Quest.requiredSpecialization(questId)) then
    return nil
  end

  local startedBy = Quest.startedBy(questId)
  if type(startedBy) ~= "table" or (isEmpty(startedBy[1]) and isEmpty(startedBy[2])) then
    return nil -- starts from a dropped item, or nowhere
  end
  -- Every giver hostile to this faction: the quest can't be picked up.
  if not isEmpty(startedBy[1]) and isEmpty(startedBy[2]) and Data.Npc.friendlyToFaction then
    local reachable = false
    for _, npcId in pairs(startedBy[1]) do
      local friendly = Data.Npc.friendlyToFaction(npcId)
      if type(friendly) ~= "string" or friendly == "" or friendly:find(Data.factionLetter, 1, true) then
        reachable = true
        break
      end
    end
    if not reachable then return nil end
  end

  local name = Quest.name(questId)
  if not name or name == "" then return nil end

  return {
    id = questId,
    name = name,
    area = zone,
    dungeon = dungeon and zone or nil,
    req = Quest.requiredLevel(questId) or 1,
    level = Quest.questLevel(questId) or 1,
    maxLevel = number(Quest.requiredMaxLevel(questId)),
    preSingle = list(Quest.preQuestSingle(questId)),
    preGroup = list(Quest.preQuestGroup(questId)),
    exclusive = list(Quest.exclusiveTo(questId)),
    parent = number(Quest.parentQuest(questId)),
    nextInChain = number(Quest.nextQuestInChain(questId)),
    class = classQuest or nil,
    breadcrumbFor = number(Quest.breadcrumbForQuestId(questId)),
    untilCompleted = number(Quest.availableUntilCompleted(questId)),
    startingWith = number(Quest.availableStartingWith(questId)),
    disabledBy = number(Quest.disabledByQuest(questId)),
  }
end

--- Build the pool a few milliseconds per frame, then call `onDone`.
function Quests.BuildPool(onDone)
  local ids = Data.Quest.GetAllIds()
  local total = #ids
  local index = 0
  local clock = debugprofilestop or function() return GetTime() * 1000 end

  local function step()
    local started = clock()
    while index < total do
      index = index + 1
      local ok, entry = pcall(readQuest, ids[index])
      if ok and entry then
        if entry.dungeon then
          local list = dungeonPool[entry.dungeon]
          if not list then
            list = {}
            dungeonPool[entry.dungeon] = list
          end
          list[#list + 1] = entry
          dungeonQuests[#dungeonQuests + 1] = entry
        else
          pool[#pool + 1] = entry
        end
      end
      if clock() - started > 6 then break end
    end
    Quests.poolProgress = total > 0 and index / total or 1
    if index < total then
      ns.status = ("Loading quest data... %d%%"):format(Quests.poolProgress * 100)
      C_Timer.After(0, step)
    else
      onDone()
    end
  end

  step()
end

--------------------------------------------------------------------------------
-- What can be picked up right now
--------------------------------------------------------------------------------

local hiddenQuests

--- Quests Questie knows are not in the game or broken. Optional: without Questie nothing is hidden.
local function questieHidden()
  if hiddenQuests ~= nil then return hiddenQuests end
  local loader = _G.QuestieLoader
  if type(loader) == "table" and type(loader.ImportModule) == "function" then
    local ok, corrections = pcall(loader.ImportModule, loader, "QuestieCorrections")
    if ok and type(corrections) == "table" and type(corrections.hiddenQuests) == "table"
      and next(corrections.hiddenQuests) ~= nil then
      hiddenQuests = corrections.hiddenQuests
      return hiddenQuests
    end
  end
  return nil -- not ready yet: ask again next time
end

local function anyDoneOrActive(ids, active)
  for _, questId in pairs(ids) do
    if isCompleted(questId) or isActive(questId, active) then return true end
  end
  return false
end

---@param active table questId -> true, from ReadLog
---@return table available Array of pool entries, each with `.kind` filled in.
function Quests.Available(active)
  local available = {}
  local level = UnitLevel("player") or 1
  local lowest = level - greenRange()
  local highest = level + (ns.db.maxAbove or 2)
  local ignored = ns.char.ignored
  local hidden = questieHidden()
  local allowGroup = ns.db.groupQuests

  local wanted = Quests.wanted
  for index = 1, #pool + #wanted do
    local entry = pool[index] or wanted[index - #pool]
    local questId = entry.id
    local questLevel = entry.level
    if questLevel <= 0 then questLevel = level end -- scales with the player

    local ok = entry.req <= level and questLevel >= lowest and questLevel <= highest
      and not (entry.maxLevel and level > entry.maxLevel)
      and not ignored[questId]
      and not (hidden and hidden[questId])
      and not isActive(questId, active)
      and not isCompleted(questId)

    if ok and entry.preSingle then
      ok = false
      for _, required in pairs(entry.preSingle) do
        if isCompleted(required) then ok = true break end
      end
    elseif ok and entry.preGroup then
      for _, required in pairs(entry.preGroup) do
        if not isCompleted(required) then ok = false break end
      end
    end

    if ok and entry.parent then ok = isActive(entry.parent, active) end
    if ok and entry.nextInChain then
      ok = not (isCompleted(entry.nextInChain) or isActive(entry.nextInChain, active))
    end
    if ok and entry.exclusive then ok = not anyDoneOrActive(entry.exclusive, active) end
    if ok and entry.breadcrumbFor then
      ok = not (isCompleted(entry.breadcrumbFor) or isActive(entry.breadcrumbFor, active))
    end
    if ok and entry.untilCompleted then ok = not isCompleted(entry.untilCompleted) end
    if ok and entry.startingWith then
      ok = isCompleted(entry.startingWith) or isActive(entry.startingWith, active)
    end
    if ok and entry.disabledBy then ok = not isActive(entry.disabledBy, active) end

    if ok then
      if entry.tag == nil then entry.tag = questTag(questId) or 0 end
      -- Dungeon quests are only here because the plan asked for them.
      if not entry.dungeon and (SKIP_TAGS[entry.tag] or (GROUP_TAGS[entry.tag] and not allowGroup)) then ok = false end
    end

    if ok then
      if not entry.kind then entry.kind = Data.QuestKind(questId) end
      available[#available + 1] = entry
    end
  end

  return available
end

--- True when there is room in the log for another quest.
function Quests.HasRoom(logCount)
  return logCount < maxQuests()
end

Quests.IsGroupTag = function(questId)
  local tag = questTag(questId)
  return tag and (GROUP_TAGS[tag] or SKIP_TAGS[tag]) or false
end
