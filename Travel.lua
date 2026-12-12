-- LevelPilot: Travel
-- Getting somewhere far: which boat or zeppelin crosses the sea, and when a flight beats walking.

local ADDON, ns = ...

local Travel = {}
ns.Travel = Travel

-- Sea crossings. who: A = Alliance, H = Horde, AH = both. Coordinates are zone map percent.
local CROSSINGS = {
  { who = "A", how = "boat",
    { map = 1437, x = 5.0, y = 63.5, name = "Menethil Harbor" }, { map = 1445, x = 71.5, y = 56.4, name = "Theramore" } },
  { who = "A", how = "boat",
    { map = 1437, x = 4.6, y = 57.1, name = "Menethil Harbor" }, { map = 1439, x = 32.4, y = 43.8, name = "Auberdine" } },
  { who = "AH", how = "boat",
    { map = 1434, x = 25.9, y = 73.1, name = "Booty Bay" }, { map = 1413, x = 63.7, y = 38.6, name = "Ratchet" } },
  { who = "H", how = "zeppelin",
    { map = 1411, x = 50.9, y = 13.8, name = "Orgrimmar" }, { map = 1420, x = 60.7, y = 58.8, name = "Undercity" } },
  { who = "H", how = "zeppelin",
    { map = 1411, x = 50.6, y = 12.6, name = "Orgrimmar" }, { map = 1434, x = 31.4, y = 30.2, name = "Grom'gol" } },
}

local FLY_OVER = 2500      -- yards: only think about flying beyond this
local FLY_SAVES = 0.6      -- the walking that is left must be under this share of the direct walk

local resolved = false
local legs = {}            -- { from = point, to = point, how = }, both directions, this faction only

local function toPoint(spot)
  if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
  local continent, world = C_Map.GetWorldPosFromMapPos(spot.map, CreateVector2D(spot.x / 100, spot.y / 100))
  if not continent or not world then return nil end
  local worldX, worldY = world:GetXY()
  return { c = continent, x = worldX, y = worldY, map = spot.map, mx = spot.x, my = spot.y, name = spot.name }
end

local function resolve()
  resolved = true
  local faction = ns.Data.factionLetter or "A"
  for _, crossing in ipairs(CROSSINGS) do
    if crossing.who:find(faction, 1, true) then
      local a, b = toPoint(crossing[1]), toPoint(crossing[2])
      if a and b and a.c ~= b.c then
        legs[#legs + 1] = { from = a, to = b, how = crossing.how }
        legs[#legs + 1] = { from = b, to = a, how = crossing.how }
      end
    end
  end
end

local function distance(ax, ay, bx, by)
  local dx, dy = ax - bx, ay - by
  return math.sqrt(dx * dx + dy * dy)
end

--- The crossing to take from this continent to reach `target` on another one.
---@return table? leg { from, to, how }
---@return number? yards To the dock.
function Travel.Crossing(continent, px, py, target)
  if not resolved then resolve() end
  local best, bestCost, bestWalk
  for _, leg in ipairs(legs) do
    if leg.from.c == continent and leg.to.c == target.c then
      local walk = distance(px, py, leg.from.x, leg.from.y)
      local cost = walk + distance(leg.to.x, leg.to.y, target.x, target.y)
      if not bestCost or cost < bestCost then best, bestCost, bestWalk = leg, cost, walk end
    end
  end
  return best, bestWalk
end

local function nearestMaster(masters, continent, x, y)
  local best, bestDistance
  for i = 1, #masters do
    local master = masters[i]
    if master.c == continent then
      local d = distance(x, y, master.x, master.y)
      if not bestDistance or d < bestDistance then best, bestDistance = master, d end
    end
  end
  return best, bestDistance
end

--- A flight that saves most of a long walk, as text, or nil.
function Travel.FlightHint(step, continent, px, py)
  local point, walk = step.point, step.distance
  if not point or not walk or walk < FLY_OVER then return nil end
  local masters = ns.Town.FlightMasters()
  if #masters < 2 then return nil end
  local from, fromDistance = nearestMaster(masters, continent, px, py)
  local to, toDistance = nearestMaster(masters, continent, point.x, point.y)
  if not from or not to or from == to or from.map == to.map then return nil end
  if fromDistance + toDistance > walk * FLY_SAVES then return nil end
  return ("Faster: fly from %s to %s"):format(ns.Data.MapName(from.map) or "here", ns.Data.MapName(to.map) or "there"), from
end

--------------------------------------------------------------------------------
-- How long a trip takes
--------------------------------------------------------------------------------

local RUN = 7 * 60          -- yards a minute on foot
local MOUNTED = RUN * 1.6   -- from level 40
local FLIGHT = 1500         -- yards a minute on a flight path, a careful guess
local BOARDING = 1          -- minutes lost talking to the flight master and landing
local CROSSING = 5          -- minutes waiting for and riding a boat or zeppelin
local NO_ROUTE = 25         -- minutes when no crossing is known

--- Minutes to get from one place to another, and how.
---@param from table { c, x, y }
---@param to table { c, x, y }
---@param level number Character level: 40 and up rides.
---@return number minutes
---@return string how "on foot", "by flight", "by boat", "by zeppelin"
function Travel.Minutes(from, to, level)
  local bind = from.hearth
  if bind then
    -- From where the player really stands, with the hearthstone ready: it may be the short way.
    local plain = { c = from.c, x = from.x, y = from.y }
    local normal, how = Travel.Minutes(plain, to, level)
    local home = 0.5 + Travel.Minutes(bind, to, level)
    if home < normal * 0.7 and normal - home >= 3 then return home, "by hearthstone" end
    return normal, how
  end
  local speed = (level or 1) >= 40 and MOUNTED or RUN
  if from.c ~= to.c then
    local leg, walk = Travel.Crossing(from.c, from.x, from.y, to)
    if not leg then return NO_ROUTE, "across the sea" end
    -- To the dock, across, and on from the far dock (which may itself be a flight).
    local onward = Travel.Minutes(leg.to, to, level)
    local toDock = Travel.Minutes(from, leg.from, level)
    return toDock + CROSSING + onward, "by " .. leg.how
  end

  local walk = distance(from.x, from.y, to.x, to.y)
  local onFoot = walk / speed
  local masters = ns.Town.FlightMasters()
  if walk > 1500 and #masters >= 2 then
    local a, toA = nearestMaster(masters, from.c, from.x, from.y)
    local b, fromB = nearestMaster(masters, to.c, to.x, to.y)
    if a and b and a ~= b then
      local flying = toA / speed + BOARDING + distance(a.x, a.y, b.x, b.y) / FLIGHT + fromB / speed
      if flying < onFoot * 0.85 then return flying, "by flight" end
    end
  end
  return onFoot, (level or 1) >= 40 and "riding" or "on foot"
end
