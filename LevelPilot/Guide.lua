-- LevelPilot: Guide
-- Turns a step into plain words ("Talk to Marshal McBride", "620 yd north-east, in Wetlands"),
-- and covers the moments when questing isn't what to do next: dead, flying, bags full.

local ADDON, ns = ...

local Guide = {}
ns.Guide = Guide

local Data = ns.Data

-- Counter-clockwise from north, as the game measures facing.
local DIRECTIONS = { "north", "north-west", "west", "south-west", "south", "south-east", "east", "north-east" }

--- The compass direction from the player to a point.
function Guide.Compass(point, px, py)
  local angle = math.atan2(point.y - py, point.x - px) -- world Y grows west, world X north
  local index = math.floor((angle % (2 * math.pi)) / (math.pi / 4) + 0.5) % 8 + 1
  return DIRECTIONS[index]
end

function Guide.Distance(yards)
  if not yards then return "" end
  if yards >= 1000 then return ("%.1fk yd"):format(yards / 1000) end
  return ("%d yd"):format(yards)
end

local function zoneName(point)
  return Data.MapName(point.map) or "an unknown zone"
end

--- Where to go for a step, as one line.
---@param step table
---@param px number? Player world position, when known.
---@param py number?
---@param hereMap number? The zone map the player is in.
function Guide.Where(step, px, py, hereMap)
  local point = step.point
  if step.where then return step.where end
  if step.kind == "grind" then return "Stay in " .. (step.title or "this zone") end
  if not point then return "|cffff9933Place unknown: check the quest text|r" end
  if step.offContinent then
    local via = step.via
    if via then
      local direction = px and (" " .. Guide.Compass(via.from, px, py)) or ""
      return ("Take the %s from %s to %s  -  %s%s, %s %.0f, %.0f"):format(
        via.how, via.from.name, via.to.name, Guide.Distance(step.distance), direction,
        zoneName(via.from), via.from.mx, via.from.my)
    end
    return ("In %s, across the sea: take a boat or zeppelin"):format(zoneName(point))
  end
  if step.here then
    return step.spread and "You're there: they are all around you" or "You're there"
  end

  local distance = Guide.Distance(step.distance)
  local direction = px and (" " .. Guide.Compass(point, px, py)) or ""
  if px and step.distance and step.distance > 2500 and step.kind ~= "corpse" then
    local bind = ns.Town.Hearth()
    if bind and bind.c == point.c
      and math.sqrt((bind.x - point.x) ^ 2 + (bind.y - point.y) ^ 2) < step.distance * 0.4 then
      return ("%s%s, in %s  -  |cff9fd3ffFaster: use your hearthstone|r"):format(distance, direction, zoneName(point))
    end
    local hint = ns.Travel.FlightHint(step, point.c, px, py)
    if hint then
      return ("%s%s, in %s  -  |cff9fd3ff%s|r"):format(distance, direction, zoneName(point), hint)
    end
  end
  local spot = ("%s %.0f, %.0f"):format(zoneName(point), point.mx, point.my)
  if point.dungeon then
    return ("%s%s to the dungeon entrance  -  %s"):format(distance, direction, spot)
  elseif hereMap and point.map ~= hereMap then
    return ("%s%s, in %s  -  %.0f, %.0f"):format(distance, direction, zoneName(point), point.mx, point.my)
  end
  return ("%s%s  -  %s"):format(distance, direction, spot)
end

--- What to do for a step, as a short order and a line of detail. Used for the on-screen prompt.
---@return string order
---@return string detail
function Guide.Instruction(step)
  local kind = step.kind
  local name = step.targetName
  if kind == "accept" then
    return name and ("Talk to " .. name) or "Pick up a quest", "Accept: " .. (step.title or "")
  elseif kind == "turnin" then
    return name and ("Talk to " .. name) or "Hand in your quest", "Turn in: " .. (step.title or "")
  elseif kind == "kill" then
    return step.headline or "Kill the quest mobs", step.sub or ""
  elseif kind == "loot" then
    return name and ("Kill " .. name) or (step.headline or "Collect the quest item"), step.headline or ""
  end
  return step.headline or "", step.sub or ""
end

--------------------------------------------------------------------------------
-- States that come before questing
--------------------------------------------------------------------------------

local corpse = { key = "corpse", kind = "corpse", points = {}, headline = "Run back to your body",
  sub = "You are a ghost. Follow the arrow, then accept the resurrection." }
local dead = { key = "dead", kind = "info", points = {}, headline = "Release your spirit",
  sub = "Then follow the arrow back to your body.", where = "Click Release Spirit" }
local flying = { key = "taxi", kind = "info", points = {}, headline = "Enjoy the flight",
  sub = "The guide picks up again when you land.", where = "On a flight path" }

--- Where the player's body lies, as a point, when the game tells us.
local function corpsePoint()
  if not (C_DeathInfo and C_DeathInfo.GetCorpseMapPosition and C_Map.GetBestMapForUnit) then return nil end
  local map = C_Map.GetBestMapForUnit("player")
  local position = map and C_DeathInfo.GetCorpseMapPosition(map)
  if not position then return nil end
  local continent, world = C_Map.GetWorldPosFromMapPos(map, position)
  if not continent or not world then return nil end
  local mapX, mapY = position:GetXY()
  local worldX, worldY = world:GetXY()
  return { c = continent, x = worldX, y = worldY, map = map, mx = mapX * 100, my = mapY * 100 }
end

--- A step that replaces the quest step for now, or nil when questing is what to do.
function Guide.Override(px, py)
  if UnitIsGhost and UnitIsGhost("player") then
    local point = corpsePoint()
    corpse.point = point
    corpse.where = (not point) and "Follow the body marker on your minimap" or nil
    corpse.distance, corpse.here, corpse.offContinent = nil, false, false
    if point and px then
      local dx, dy = point.x - px, point.y - py
      corpse.distance = math.sqrt(dx * dx + dy * dy)
      corpse.here = corpse.distance < 30
    end
    return corpse
  elseif UnitIsDead and UnitIsDead("player") then
    return dead
  elseif UnitOnTaxi and UnitOnTaxi("player") then
    return flying
  end
  return nil
end

--- Free bag slots, or nil when this client doesn't say.
function Guide.FreeBagSlots()
  local get = (C_Container and C_Container.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
  if not get then return nil end
  local free = 0
  for bag = 0, 4 do
    local slots = get(bag)
    if type(slots) == "number" then free = free + slots end
  end
  return free
end

--------------------------------------------------------------------------------
-- Pace: experience per hour this session, and how long the level will take
--------------------------------------------------------------------------------

local pace = { gained = 0 }

local function readXP()
  local xp, max = UnitXP and UnitXP("player"), UnitXPMax and UnitXPMax("player")
  if type(xp) ~= "number" or type(max) ~= "number" or max <= 0 then return nil end
  return xp, max
end

local function onXP()
  local xp, max = readXP()
  if not xp then return end
  if not pace.start then
    pace.start = GetTime()
  elseif xp >= pace.xp and max == pace.max then
    pace.gained = pace.gained + (xp - pace.xp)
  else
    pace.gained = pace.gained + (pace.max - pace.xp) + xp -- levelled up
  end
  pace.xp, pace.max = xp, max
end
ns.On("PLAYER_ENTERING_WORLD", onXP)
ns.On("PLAYER_XP_UPDATE", onXP)

-- The session: what was done since logging in, and what the plan said it would pay.
local session = { quests = 0, levels = 0, expectSum = 0, expectTime = 0 }
ns.On("QUEST_TURNED_IN", function() session.quests = session.quests + 1 end)
ns.On("PLAYER_LEVEL_UP", function() session.levels = session.levels + 1 end)

--- Note what the plan expects right now, weighted by how long it expected it.
---@param rate number? XP an hour the plan expects from what it is sending the player to now.
---@param learn boolean? True when this is outdoor questing or grinding, which the pace is learned from.
function Guide.Expect(rate, learn)
  local now = GetTime()
  if session.expectAt and session.expectRate and now > session.expectAt then
    local lasted = math.min(120, now - session.expectAt)
    session.expectSum = session.expectSum + session.expectRate * lasted
    session.expectTime = session.expectTime + lasted
    -- Kept between sessions: what was expected without any correction, against what came in.
    local inside = IsInInstance and IsInInstance()
    if session.expectLearn and not inside and ns.char and now - session.expectAt <= 120 then
      local kept = ns.char.pace
      if type(kept) ~= "table" then kept = { hours = 0, expected = 0, actual = 0 }; ns.char.pace = kept end
      kept.hours = kept.hours + lasted / 3600
      kept.expected = kept.expected + session.expectRate / Guide.PaceFactor() * lasted / 3600
      kept.actual = kept.actual + math.max(0, pace.gained - (session.gainedAt or pace.gained))
      if kept.hours > 8 then -- recent play counts for more
        kept.hours, kept.expected, kept.actual = kept.hours / 2, kept.expected / 2, kept.actual / 2
      end
    end
  end
  session.gainedAt = pace.gained
  session.expectAt, session.expectRate = now, (type(rate) == "number" and rate > 0) and rate or nil
  session.expectLearn = learn and true or false
end

--- How this character really does against the built-in estimates: 1 until an hour of outdoor
--- play has been measured, then between 0.6 and 1.6.
function Guide.PaceFactor()
  local kept = ns.char and ns.char.pace
  if type(kept) ~= "table" or (kept.hours or 0) < 1 or (kept.expected or 0) <= 0 then return 1 end
  return math.max(0.6, math.min(1.6, kept.actual / kept.expected))
end

--- This play session in numbers.
---@return table? session { seconds, gained, perHour?, quests, levels, expected? }
function Guide.Session()
  if not pace.start then return nil end
  local seconds = GetTime() - pace.start
  local result = { seconds = seconds, gained = pace.gained, quests = session.quests, levels = session.levels }
  if seconds >= 240 and pace.gained > 0 then result.perHour = pace.gained / seconds * 3600 end
  if session.expectTime >= 240 then result.expected = session.expectSum / session.expectTime end
  return result
end

--- How the level is going.
---@return table? pace { percent, toLevel, perHour?, minutes? }; perHour only after a few minutes of play.
function Guide.Pace()
  local xp, max = readXP()
  if not xp then return nil end
  local result = { percent = math.floor(xp / max * 100), toLevel = max - xp }
  local played = pace.start and (GetTime() - pace.start) or 0
  if played >= 240 and pace.gained > 0 then
    result.perHour = pace.gained / played * 3600
    result.minutes = result.toLevel / result.perHour * 60
  end
  return result
end

--- "12,400" from 12400.
function Guide.Number(value)
  local text = tostring(math.floor(value + 0.5))
  local count
  repeat text, count = text:gsub("^(%d+)(%d%d%d)", "%1,%2") until count == 0
  return text
end
