-- LevelPilot: Data
-- Reads quest, NPC, object and item data from QuestieDB and turns its zone coordinates into world
-- positions the arrow can point at.

local ADDON, ns = ...

local Data = {}
ns.Data = Data

local CONTRACT = 6          -- the QuestieDB contract this file was written against
local MAX_POINTS = 150      -- per NPC or object; more than this is thinned out evenly
local MAX_SOURCES = 25      -- NPCs or objects looked at for one item

local Quest, Npc, Object, Item
local areaToMap = {}        -- AreaID -> UiMapID
local dungeonByName = {}    -- lower-case name without "the" -> entrances
local dungeonEntrances = {} -- dungeon AreaID -> { {areaId, x, y}, ... }
local dungeonAreas = {}     -- lower-case name without "the" -> { areaId, ... }

local npcPoints, objectPoints, itemPoints = {}, {}, {}
local mapNames = {}

local function isEmpty(value)
  return value == nil or value == 0 or (type(value) == "table" and next(value) == nil)
end
Data.IsEmpty = isEmpty

--- QuestieDB keeps its zone maps as Lua source in a string, as Questie decodes them.
local function decode(value)
  if type(value) == "table" then return value end
  if type(value) ~= "string" or not loadstring then return {} end
  local chunk = loadstring(value)
  if not chunk then return {} end
  local ok, result = pcall(chunk)
  return (ok and type(result) == "table") and result or {}
end

---@return boolean ok
---@return string? message
function Data.Init()
  Data.source = "QuestieDB"
  if type(GetLibQuestieDB) ~= "function" then
    -- No QuestieDB installed: load the copy of the database that ships with LevelPilot.
    local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
    local ok, loaded, reason = pcall(function() return load and load("LevelPilot_Data") end)
    if type(GetLibQuestieDB) ~= "function" then
      return false, "No quest database. Install QuestieDB, or enable \"LevelPilot data\" in the addon list."
        .. ((ok and reason) and (" (" .. tostring(reason) .. ")") or "")
    end
    Data.source = "built-in backup"
  end
  local lib, message = GetLibQuestieDB(CONTRACT, ADDON)
  if not lib then return false, message end

  Data.lib = lib
  Quest, Npc, Object, Item = lib.Quest, lib.Npc, lib.Object, lib.Item
  Data.Quest, Data.Npc, Data.Object, Data.Item = Quest, Npc, Object, Item
  if not (Quest and Npc and Object and Item) then
    return false, "QuestieDB has no quest data for this game version."
  end

  local zones = lib.Support and lib.Support.Get and lib.Support.Get("ZoneDB")
  local private = zones and zones.private
  if type(private) ~= "table" then
    return false, "QuestieDB has no zone data for this game version."
  end

  for areaId, mapId in pairs(decode(private.areaIdToUiMapId)) do areaToMap[areaId] = mapId end
  for areaId, mapId in pairs(decode(private.areaIdToUiMapIdOverride)) do areaToMap[areaId] = mapId end

  if type(private.dungeons) == "table" then
    for areaId, entry in pairs(private.dungeons) do
      local entrances = entry[4]
      if type(entrances) == "table" then
        dungeonEntrances[areaId] = entrances
        local areas = { areaId }
        if type(entry[1]) == "string" then
          local key = entry[1]:lower():gsub("^the ", "")
          dungeonByName[key] = entrances
          dungeonAreas[key] = areas
        end
        if type(entry[2]) == "table" then
          for _, alternative in ipairs(entry[2]) do
            areas[#areas + 1] = alternative
            if not dungeonEntrances[alternative] then dungeonEntrances[alternative] = entrances end
          end
        end
      end
    end
  end

  local raceId = select(3, UnitRace("player"))
  Data.isSkyborne = raceId == 95 or raceId == 96
  local raceMasks = lib.Enum and lib.Enum.raceMaskById
  Data.raceMask = (raceMasks and raceMasks[raceId]) or (raceId and 2 ^ (raceId - 1)) or 0
  local classId = select(3, UnitClass("player"))
  Data.classMask = classId and 2 ^ (classId - 1) or 0
  Data.factionLetter = UnitFactionGroup("player") == "Horde" and "H" or "A"

  local xp = lib.Support.Get("QuestXP")
  Data.questXP = xp and xp.db

  return true
end

--- Where the way into a dungeon is, by its name, as a point; nil when the database has none.
function Data.DungeonEntrance(name)
  local key = name:lower():gsub("^the ", "")
  local entrances = dungeonByName[key]
  if not entrances then
    -- "Sunken Temple" is "The Temple of Atal'Hakkar" in the data, and the like: try a part match.
    for known, list in pairs(dungeonByName) do
      if known:find(key, 1, true) or key:find(known, 1, true) then entrances = list break end
    end
  end
  local first = entrances and entrances[1]
  if type(first) ~= "table" then return nil end
  local point = Data.EntrancePoint(first[1], first[2], first[3])
  if point then point.dungeon = nil end
  return point
end

--- Every area id that is part of the dungeon with this name (its wings included).
function Data.DungeonAreas(name)
  local key = name:lower():gsub("^the ", "")
  local out = {}
  for known, areas in pairs(dungeonAreas) do
    if known == key or known:find(key, 1, true) or key:find(known, 1, true) then
      for _, areaId in ipairs(areas) do out[#out + 1] = areaId end
    end
  end
  table.sort(out)
  return out
end

--- Experience a quest pays at its own level, or nil when the database doesn't say.
function Data.XP(questId)
  local row = Data.questXP and Data.questXP[questId]
  local xp = type(row) == "table" and row[2] or nil
  return type(xp) == "number" and xp > 0 and xp or nil
end

function Data.AreaMap(areaId)
  return areaToMap[areaId]
end

function Data.IsDungeonArea(areaId)
  return dungeonEntrances[areaId] ~= nil
end

function Data.MapName(mapId)
  local name = mapNames[mapId]
  if name == nil then
    local info = mapId and C_Map.GetMapInfo(mapId)
    name = info and info.name or false
    mapNames[mapId] = name
  end
  return name or nil
end

--------------------------------------------------------------------------------
-- Points
--------------------------------------------------------------------------------
-- A point is { c = continent, x = worldX, y = worldY, map = UiMapID, mx = 0-100, my = 0-100,
-- dungeon = true when it is the entrance of the dungeon the real spot is in }.

local function makePoint(areaId, x, y, dungeon)
  local mapId = areaToMap[areaId]
  if not mapId or mapId == 0 or not x or not y then return nil end
  local continent, position = C_Map.GetWorldPosFromMapPos(mapId, CreateVector2D(x / 100, y / 100))
  if not continent or not position then return nil end
  local worldX, worldY = position:GetXY()
  return { c = continent, x = worldX, y = worldY, map = mapId, mx = x, my = y, dungeon = dungeon }
end

function Data.EntrancePoint(areaId, x, y) return makePoint(areaId, x, y, true) end

--- Add the points of one QuestieDB spawn list (AreaID -> coordinates) to `out`.
local function addSpawns(out, spawns)
  if type(spawns) ~= "table" then return end
  for areaId, coordinates in pairs(spawns) do
    local entrances = dungeonEntrances[areaId]
    if entrances then
      -- Inside a dungeon: lead to the entrance instead.
      for _, entrance in ipairs(entrances) do
        local point = makePoint(entrance[1], entrance[2], entrance[3], true)
        if point then out[#out + 1] = point end
      end
    elseif type(coordinates) == "table" then
      local count = #coordinates
      local stride = count > MAX_POINTS and math.ceil(count / MAX_POINTS) or 1
      for index = 1, count, stride do
        local coordinate = coordinates[index]
        if type(coordinate) == "table" and coordinate[1] and coordinate[1] >= 0 then
          local point = makePoint(areaId, coordinate[1], coordinate[2])
          if point then out[#out + 1] = point end
        end
      end
    end
  end
end

--- Add the first leg of each patrol path when a creature has no fixed spawn.
local function addWaypoints(out, waypoints)
  if type(waypoints) ~= "table" then return end
  for areaId, paths in pairs(waypoints) do
    if type(paths) == "table" and not dungeonEntrances[areaId] then
      for _, path in ipairs(paths) do
        local first = type(path) == "table" and path[1]
        if type(first) == "table" then
          local point = makePoint(areaId, first[1], first[2])
          if point then out[#out + 1] = point end
        end
      end
    end
  end
end

---@return table points Shared and cached: don't change it.
function Data.NpcPoints(npcId)
  local points = npcPoints[npcId]
  if not points then
    points = {}
    addSpawns(points, Npc.spawns(npcId))
    if #points == 0 then addWaypoints(points, Npc.waypoints(npcId)) end
    npcPoints[npcId] = points
  end
  return points
end

---@return table points Shared and cached: don't change it.
function Data.ObjectPoints(objectId)
  local points = objectPoints[objectId]
  if not points then
    points = {}
    addSpawns(points, Object.spawns(objectId))
    objectPoints[objectId] = points
  end
  return points
end

--- Points of a free-standing spawn list, such as an "explore this place" trigger.
function Data.SpawnListPoints(spawns)
  local points = {}
  addSpawns(points, spawns)
  return points
end

local function appendAll(out, points)
  for i = 1, #points do out[#out + 1] = points[i] end
end

--- Where an item comes from.
---@return table info { points, kind = "loot"|"object"|"vendor"|"none", npcId = a creature that drops it }
function Data.ItemSources(itemId, depth)
  local cached = itemPoints[itemId]
  if cached then return cached end

  local info = { points = {}, kind = "none" }
  itemPoints[itemId] = info

  local npcs = Item.npcDrops(itemId)
  if not isEmpty(npcs) then
    for index = 1, math.min(#npcs, MAX_SOURCES) do
      local points = Data.NpcPoints(npcs[index])
      if #points > 0 then
        info.npcId = info.npcId or npcs[index]
        appendAll(info.points, points)
      end
    end
    if #info.points > 0 then info.kind = "loot" end
  end

  local objects = Item.objectDrops(itemId)
  if not isEmpty(objects) then
    local before = #info.points
    for index = 1, math.min(#objects, MAX_SOURCES) do
      appendAll(info.points, Data.ObjectPoints(objects[index]))
    end
    if info.kind == "none" and #info.points > before then
      info.kind = "object"
      info.objectId = objects[1]
    end
  end

  if #info.points == 0 then
    local vendors = Item.vendors(itemId)
    if not isEmpty(vendors) then
      for index = 1, math.min(#vendors, MAX_SOURCES) do
        local friendly = Npc.friendlyToFaction(vendors[index])
        if not friendly or friendly:find(Data.factionLetter, 1, true) then
          local points = Data.NpcPoints(vendors[index])
          if #points > 0 then
            info.npcId = info.npcId or vendors[index]
            appendAll(info.points, points)
          end
        end
      end
      if #info.points > 0 then info.kind = "vendor" end
    end
  end

  -- Inside another item, such as a chest or a bag: go where that one comes from.
  if #info.points == 0 and (depth or 0) < 1 then
    local containers = Item.itemDrops(itemId)
    if not isEmpty(containers) then
      for index = 1, math.min(#containers, 5) do
        local inner = Data.ItemSources(containers[index], (depth or 0) + 1)
        if #inner.points > 0 then
          appendAll(info.points, inner.points)
          if info.kind == "none" then
            info.kind, info.npcId, info.objectId = inner.kind, inner.npcId, inner.objectId
          end
        end
      end
    end
  end

  return info
end

--- Where a quest is picked up.
---@return table points
---@return string? name Name of the first giver that has a known place.
function Data.StarterPoints(questId)
  local points, name = {}, nil
  local startedBy = Quest.startedBy(questId)
  if type(startedBy) ~= "table" then return points, nil end
  if type(startedBy[1]) == "table" then
    for _, npcId in ipairs(startedBy[1]) do
      local friendly = Npc.friendlyToFaction(npcId)
      if not friendly or friendly:find(Data.factionLetter, 1, true) then
        local npc = Data.NpcPoints(npcId)
        if #npc > 0 then
          name = name or Npc.name(npcId)
          appendAll(points, npc)
        end
      end
    end
  end
  if type(startedBy[2]) == "table" then
    for _, objectId in ipairs(startedBy[2]) do
      local object = Data.ObjectPoints(objectId)
      if #object > 0 then
        name = name or Object.name(objectId)
        appendAll(points, object)
      end
    end
  end
  return points, name
end

--- Where a quest is handed in.
---@return table points
---@return string? name
function Data.FinisherPoints(questId)
  local points, name = {}, nil
  local finishedBy = Quest.finishedBy(questId)
  if type(finishedBy) ~= "table" then return points, nil end
  if type(finishedBy[1]) == "table" then
    for _, npcId in ipairs(finishedBy[1]) do
      local npc = Data.NpcPoints(npcId)
      if #npc > 0 then
        name = name or Npc.name(npcId)
        appendAll(points, npc)
      end
    end
  end
  if type(finishedBy[2]) == "table" then
    for _, objectId in ipairs(finishedBy[2]) do
      local object = Data.ObjectPoints(objectId)
      if #object > 0 then
        name = name or Object.name(objectId)
        appendAll(points, object)
      end
    end
  end
  return points, name
end

--- What kind of quest this is, for deciding what to pick up first.
---@return "kill"|"loot"|"other"
function Data.QuestKind(questId)
  local objectives = Quest.objectives(questId)
  if type(objectives) ~= "table" then return "other" end
  if not isEmpty(objectives[1]) or not isEmpty(objectives[5]) then return "kill" end
  if type(objectives[3]) == "table" then
    for _, itemObjective in ipairs(objectives[3]) do
      local drops = itemObjective[1] and Item.npcDrops(itemObjective[1])
      if not isEmpty(drops) then return "loot" end
    end
  end
  return "other"
end
