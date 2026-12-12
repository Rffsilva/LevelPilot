-- LevelPilot: Zones
-- Zone advice: how far along the current zone is, which zone to move to next, and which quests
-- in the log are no longer worth keeping.
--
-- The level ranges below are what the published WoW Forever "zones by level" guides agree on.
-- Everything else comes from the quest database and this character's own history: the game
-- remembers every quest a character has completed, so "done" counts are exact.

local ADDON, ns = ...

local Zones = {}
ns.Zones = Zones

local Data, Quests = ns.Data, ns.Quests

-- UiMapID -> { from, to }.
local GUIDE = {
  [1426] = { 1, 10 },  [1429] = { 1, 10 },  [1438] = { 1, 10 },  [1411] = { 1, 10 },  -- Dun Morogh, Elwynn, Teldrassil, Durotar
  [1412] = { 1, 10 },  [1420] = { 1, 10 },  [2521] = { 1, 12 },                       -- Mulgore, Tirisfal, Zephras Isle
  [1436] = { 10, 20 }, [1432] = { 10, 20 }, [1439] = { 10, 20 }, [1421] = { 10, 20 }, -- Westfall, Loch Modan, Darkshore, Silverpine
  [1413] = { 10, 25 }, [1433] = { 15, 25 }, [1442] = { 15, 27 }, [1431] = { 18, 30 }, -- Barrens, Redridge, Stonetalon, Duskwood
  [1440] = { 18, 30 }, [1437] = { 20, 30 }, [1424] = { 20, 33 }, [1441] = { 25, 35 }, -- Ashenvale, Wetlands, Hillsbrad, Thousand Needles
  [1416] = { 30, 40 }, [1417] = { 30, 40 }, [1443] = { 30, 40 }, [1434] = { 30, 45 }, -- Alterac, Arathi, Desolace, Stranglethorn
  [2548] = { 35, 45 }, [1418] = { 35, 45 }, [1435] = { 35, 45 }, [1445] = { 35, 45 }, -- Riverglades, Badlands, Swamp of Sorrows, Dustwallow
  [2652] = { 38, 45 }, [1425] = { 40, 50 }, [1444] = { 40, 50 }, [1446] = { 40, 50 }, -- Shen'dralas, Hinterlands, Feralas, Tanaris
  [1427] = { 45, 50 }, [1419] = { 45, 55 }, [1447] = { 45, 55 }, [1449] = { 48, 55 }, -- Searing Gorge, Blasted Lands, Azshara, Un'Goro
  [1448] = { 48, 55 }, [1428] = { 50, 58 }, [1422] = { 51, 58 }, [1423] = { 53, 60 }, -- Felwood, Burning Steppes, W. and E. Plaguelands
  [1452] = { 53, 60 }, [1430] = { 55, 60 }, [1450] = { 55, 60 }, [1451] = { 55, 60 }, -- Winterspring, Deadwind, Moonglade, Silithus
  [2482] = { 55, 60 },                                                                -- Mount Hyjal
}

-- Capital cities: fine to quest in, never a zone to "move to".
local CITY = { [1453] = true, [1454] = true, [1455] = true, [1456] = true, [1457] = true, [1458] = true }

-- Zones that belong to one faction: its starting lands, the zones round them and its capitals.
-- The other faction may find a neutral quest or two there (Ratchet in the Barrens), but the
-- zone is not somewhere to send them to level.
local HORDE_LAND = { [1411] = true, [1412] = true, [1413] = true, [1420] = true, [1421] = true,
  [1454] = true, [1456] = true, [1458] = true }
local ALLIANCE_LAND = { [1429] = true, [1426] = true, [1438] = true, [1439] = true, [1436] = true,
  [1432] = true, [1433] = true, [1431] = true, [1437] = true, [1453] = true, [1455] = true, [1457] = true }

--- True when the zone is the other faction's land.
function Zones.EnemyLand(map)
  if Data.factionLetter == "H" then return ALLIANCE_LAND[map] == true end
  return HORDE_LAND[map] == true
end

local MIN_QUESTS = 3      -- a zone is only suggested with at least this many quests near your level
local NEAR_LEVEL = 3      -- a quest is "near your level" down to this many levels below you
local THIN = 2            -- this few near-level quests left means the zone has run thin
local zones = {}          -- UiMapID -> zone
local doneDirty = true

Zones.list = zones
Zones.state = nil         -- filled in by Update
Zones.cleanup = {}        -- filled in by Cleanup

local function zoneFor(map)
  local zone = zones[map]
  if not zone then
    zone = { map = map, total = 0, done = 0, avail = 0, good = 0, xp = 0, xpKnown = 0, levels = {}, entries = {} }
    zones[map] = zone
  end
  return zone
end

function Zones.Name(map)
  return Data.MapName(map) or "Unknown zone"
end

--- The zone's level range: the guides' when they give one, else worked out from its quests.
---@return number? from
---@return number? to
function Zones.Range(zone)
  local range = zone and (GUIDE[zone.map] or zone.range)
  if range then return range[1], range[2] end
end

function Zones.RangeText(zone)
  local from, to = Zones.Range(zone)
  return from and ("%d-%d"):format(from, to) or "?"
end

--- Sort every quest of the pool into its zone. Run once, when the pool is ready.
function Zones.Build()
  for _, entry in ipairs(Quests.pool) do
    local map = entry.area and entry.area > 0 and Data.AreaMap(entry.area)
    if map and map ~= 0 then
      entry.zone = map
      local zone = zoneFor(map)
      zone.total = zone.total + 1
      zone.entries[#zone.entries + 1] = entry
      if entry.level > 0 then zone.levels[#zone.levels + 1] = entry.level end
    end
  end
  for _, zone in pairs(zones) do
    local levels = zone.levels
    if #levels >= 5 then
      table.sort(levels)
      zone.range = { levels[math.ceil(#levels * 0.1)], levels[math.ceil(#levels * 0.9)] }
    end
  end
  doneDirty = true
end

--- A quest was handed in or a level gained: count finished quests again next time.
function Zones.MarkDirty()
  doneDirty = true
end

--- The zone map the player is in: the map itself, or the nearest parent that has quests.
local function currentMap()
  local map = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  for _ = 1, 4 do
    if not map then return nil end
    if zones[map] or GUIDE[map] then return map end
    local info = C_Map.GetMapInfo(map)
    map = info and info.parentMapID
  end
  return nil
end

--- How well a zone suits a level: 1 inside its range, falling off outside it.
local function fit(zone, level)
  local from, to = Zones.Range(zone)
  if not from then return 0.6 end
  if level < from then return math.max(0, 1 - (from - level) * 0.35) end
  if level > to then return math.max(0.15, 1 - (level - to) * 0.2) end
  return 1
end

local function byScore(a, b)
  if a.score ~= b.score then return a.score > b.score end
  return a.map < b.map
end

--- Work out where the character stands: what is left here and where to go next.
---@param steps table The planner's steps.
function Zones.Update(steps)
  local px, py, _, continent = UnitPosition("player")
  if not px then return end
  local level = UnitLevel("player") or 1
  local here = currentMap()

  if doneDirty then
    doneDirty = false
    for _, zone in pairs(zones) do
      local done = 0
      for _, entry in ipairs(zone.entries) do
        if Quests.IsCompleted(entry.id) then done = done + 1 end
      end
      zone.done = done
    end
  end

  for _, zone in pairs(zones) do
    zone.avail, zone.good, zone.nearest, zone.continent, zone.xp, zone.xpKnown = 0, 0, nil, nil, 0, 0
  end

  local function nearLevel(questLevel)
    return not questLevel or questLevel <= 0 or questLevel >= level - NEAR_LEVEL
  end

  local work, goodWork = 0, 0 -- objectives and hand-ins in this zone; those near the player's level
  for _, step in ipairs(steps) do
    local points = step.points
    if step.kind == "accept" then
      local first = points[1]
      if first then
        local zone = zoneFor(first.map)
        zone.avail = zone.avail + 1
        if nearLevel(step.level) then
          zone.good = zone.good + 1
          local xp = ns.Data.XP(step.questId)
          if xp then zone.xp, zone.xpKnown = zone.xp + xp, zone.xpKnown + 1 end
        end
        zone.continent = first.c
        for i = 1, #points do
          local point = points[i]
          if point.c == continent then
            local dx, dy = point.x - px, point.y - py
            local distance = math.sqrt(dx * dx + dy * dy)
            if not zone.nearest or distance < zone.nearest then zone.nearest = distance end
          end
        end
      end
    elseif here and step.kind ~= "grind" then
      for i = 1, math.min(#points, 8) do
        if points[i].map == here then
          work = work + 1
          if nearLevel(step.level) or step.kind == "turnin" then goodWork = goodWork + 1 end
          break
        end
      end
    end
  end

  local hereZone = here and zoneFor(here)
  local left = (hereZone and hereZone.avail or 0) + work
  local goodLeft = (hereZone and hereZone.good or 0) + goodWork

  -- Quests that open up here within a level or three: worth staying for.
  local opensAt
  if hereZone and left == 0 then
    for _, entry in ipairs(hereZone.entries) do
      if entry.req > level and entry.req <= level + 3 and not Quests.IsCompleted(entry.id)
        and (not opensAt or entry.req < opensAt) then
        opensAt = entry.req
      end
    end
    local _, to = Zones.Range(hereZone)
    if (to and level > to) or CITY[here] then opensAt = nil end
  end

  local best = {}
  for map, zone in pairs(zones) do
    if map ~= here and not CITY[map] and not Zones.EnemyLand(map) and zone.good >= MIN_QUESTS then
      local sameContinent = zone.continent == continent
      -- Nearer is better, but any zone on this continent beats a trip across the sea.
      local near = sameContinent and zone.nearest and math.max(0.75, 1 / (1 + zone.nearest / 8000)) or 1
      zone.score = (zone.good + (zone.avail - zone.good) * 0.2) * fit(zone, level)
        * (sameContinent and 1 or 0.4) * near
      zone.far = not sameContinent
      if zone.score > 0.5 then best[#best + 1] = zone end
    end
  end
  table.sort(best, byScore)

  local _, hereTo = Zones.Range(hereZone)
  local outlevelled = hereTo and level > hereTo + 2 or false
  -- Run thin: hardly anything near the player's level is left here, and another zone has plenty.
  local top = best[1]
  local thin = left > 0 and top ~= nil
    and ((goodLeft <= THIN and top.good >= goodLeft + 4) or (goodLeft <= 6 and top.good >= goodLeft * 3))
  local inCity = here and CITY[here] or false
  local moveOn = (left == 0 and not opensAt) or (outlevelled and left <= 2 and top ~= nil) or thin
    or (inCity and top ~= nil)

  local state = {
    map = here, zone = hereZone, work = work, left = left, goodLeft = goodLeft, thin = thin, level = level,
    opensAt = opensAt, outlevelled = outlevelled, moveOn = moveOn, best = best,
    recommended = moveOn and best[1] and best[1].map or nil,
  }

  local name = here and Zones.Name(here) or "this area"
  if not moveOn and opensAt then
    state.verdict = ("%s: more quests open at level %d. Kill mobs here until then."):format(name, opensAt)
    state.grind = opensAt
  elseif not moveOn then
    state.verdict = ("%s: %d to pick up, %d in progress."):format(name, hereZone and hereZone.avail or 0, work)
    if top and top.good >= goodLeft * 1.5 and top.good >= goodLeft + 4 then
      state.verdict = state.verdict .. (" %s (%s) has more for level %d: %d quests."):format(
        Zones.Name(top.map), Zones.RangeText(top), level, top.good)
    end
  elseif best[1] then
    local target = best[1]
    local why
    if inCity and left > 0 then
      why = ("%s: %d to pick up here first."):format(name, hereZone and hereZone.avail or 0)
    elseif left == 0 then
      why = "Finished in " .. name .. "."
    elseif thin then
      why = ("%s has run thin at level %d: %d quest(s) left near your level."):format(name, level, goodLeft)
    else
      why = "You have outgrown " .. name .. "."
    end
    state.verdict = ("%s Go to %s (%s): %d quests near your level."):format(
      why, Zones.Name(target.map), Zones.RangeText(target), target.good)
  else
    state.verdict = ("Finished in %s, and no zone has quests for you. Try a dungeon."):format(name)
  end

  Zones.state = state
end

--------------------------------------------------------------------------------
-- Quest log cleanup
--------------------------------------------------------------------------------

--- Look for quests in the log that are no longer worth their slot.
---@param log table From Quests.ReadLog
---@param steps table The planner's steps, already scored
---@return table suggestions Array of { id, title, level, reason, abandon = true|false }
function Zones.Cleanup(log, steps)
  local suggestions = {}
  local level = UnitLevel("player") or 1
  local green = Quests.GreenRange()
  local solo = not (IsInGroup and IsInGroup())

  -- What the planner found for each quest.
  local found = {}
  for _, step in ipairs(steps) do
    if step.questId and step.kind ~= "accept" then
      local info = found[step.questId]
      if not info then
        info = { any = false, reachable = false, dungeon = false }
        found[step.questId] = info
      end
      if step.point then
        info.any = true
        if not step.offContinent then info.reachable = true end
        if step.point.dungeon then info.dungeon = true end
      end
    end
  end

  for _, quest in ipairs(log) do
    local info = found[quest.id] or {}
    local questLevel = quest.level or 0
    local reason, abandon
    if quest.failed then
      reason, abandon = "Failed. Abandon it and pick it up again.", true
    elseif quest.complete then
      reason = nil -- ready to hand in: always worth it
    elseif questLevel > 0 and questLevel < level - green then
      reason, abandon = ("Grey (level %d): worth almost no experience now."):format(questLevel), true
    elseif info.any and not info.reachable and questLevel > 0 and questLevel <= level - 2 then
      reason, abandon = ("On another continent and only level %d."):format(questLevel), true
    elseif questLevel > level + 4 then
      reason, abandon = ("Too hard for now: come back around level %d."):format(questLevel - 2), false
    elseif info.dungeon and solo then
      reason, abandon = "Inside a dungeon: keep it for a dungeon run, or drop it.", false
    elseif quest.isGroup and solo then
      reason, abandon = "Group quest: needs help.", false
    end
    if reason then
      suggestions[#suggestions + 1] = {
        id = quest.id, title = quest.title, level = questLevel, reason = reason, abandon = abandon,
      }
    end
  end

  table.sort(suggestions, function(a, b)
    if a.abandon ~= b.abandon then return a.abandon end
    return a.level < b.level
  end)
  Zones.cleanup = suggestions
  return suggestions
end

--- Abandon one quest. Only ever called from the player's own click, twice, on that quest.
---@return boolean done
function Zones.Abandon(questId, title)
  local setAbandon, abandon, abandonName
  if C_QuestLog and C_QuestLog.SetSelectedQuest then
    -- Newer quest log: select by quest ID, and use the matching functions where they exist.
    setAbandon = C_QuestLog.SetAbandonQuest or SetAbandonQuest
    abandon = C_QuestLog.AbandonQuest or AbandonQuest
    abandonName = C_QuestLog.GetAbandonQuestName or GetAbandonQuestName
    if not setAbandon or not abandon then return false end
    C_QuestLog.SetSelectedQuest(questId)
  elseif GetQuestLogIndexByID and SelectQuestLogEntry and SetAbandonQuest and AbandonQuest then
    setAbandon, abandon, abandonName = SetAbandonQuest, AbandonQuest, GetAbandonQuestName
    local index = GetQuestLogIndexByID(questId)
    if not index or index <= 0 then return false end
    SelectQuestLogEntry(index)
  else
    return false
  end

  setAbandon()
  -- Make sure the game is about to drop the quest that was clicked, and nothing else.
  if abandonName and title then
    local name = abandonName()
    if name and name ~= title then return false end
  end
  abandon()
  return true
end

--- How many quests this character has ever completed, as the game records it.
function Zones.CompletedCount()
  if C_QuestLog and C_QuestLog.GetAllCompletedQuestIDs then
    local ids = C_QuestLog.GetAllCompletedQuestIDs()
    return type(ids) == "table" and #ids or nil
  end
  return nil
end
