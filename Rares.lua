-- LevelPilot: Rares
-- Rare mobs drop good gear for a levelling character. This shouts when one is in front of the
-- player, and knows from the database which ones live in the zone.

local ADDON, ns = ...

local Rares = {}
ns.Rares = Rares

local RANK_RARE_ELITE, RANK_RARE = 2, 4
local AGAIN_AFTER = 300 -- seconds before the same rare is announced again

local byMap = {}        -- uiMapId -> { { name, level, elite, points }, ... }
local told = {}         -- name -> time
local built = false

--- Read every rare from the database, a slice per frame.
function Rares.Build()
  local Npc = ns.Data.lib and ns.Data.lib.Npc
  if not (Npc and Npc.GetAllIds and Npc.rank) then return end
  local ids = Npc.GetAllIds()
  local index = 1

  local function slice()
    local stop = debugprofilestop and (debugprofilestop() + 5) or nil
    local last = math.min(#ids, index + (stop and 100000 or 400))
    while index <= last do
      local npcId = ids[index]
      index = index + 1
      local rank = Npc.rank(npcId)
      if rank == RANK_RARE or rank == RANK_RARE_ELITE then
        local name = Npc.name(npcId)
        local points = ns.Data.NpcPoints(npcId)
        local first = points[1]
        if name and first and not first.dungeon then
          local list = byMap[first.map]
          if not list then
            list = {}
            byMap[first.map] = list
          end
          list[#list + 1] = { name = name, level = Npc.maxLevel(npcId) or Npc.minLevel(npcId) or 0,
            elite = rank == RANK_RARE_ELITE, points = points }
        end
      end
      if stop and debugprofilestop() > stop then break end
    end
    if index <= #ids then C_Timer.After(0, slice) else built = true end
  end
  slice()
end

--- Rares of this zone the character can take on, nearest first.
---@return table list { { name, level, elite, distance, point }, ... }
function Rares.Nearby(map, px, py, level, count)
  local out = {}
  if not built or not map or not px then return out end
  for _, rare in ipairs(byMap[map] or {}) do
    if rare.level >= level - 6 and rare.level <= level + (rare.elite and 0 or 2) then
      local best, bestDistance
      for _, point in ipairs(rare.points) do
        local dx, dy = point.x - px, point.y - py
        local d = math.sqrt(dx * dx + dy * dy)
        if not bestDistance or d < bestDistance then best, bestDistance = point, d end
      end
      out[#out + 1] = { name = rare.name, level = rare.level, elite = rare.elite, distance = bestDistance, point = best }
    end
  end
  table.sort(out, function(a, b) return a.distance < b.distance end)
  for i = #out, (count or 3) + 1, -1 do out[i] = nil end
  return out
end

--------------------------------------------------------------------------------
-- A rare in front of the player
--------------------------------------------------------------------------------

local function check(unit)
  if not ns.db or not ns.db.rares or not unit or not UnitExists or not UnitExists(unit) then return end
  local class = UnitClassification and UnitClassification(unit)
  if class ~= "rare" and class ~= "rareelite" then return end
  if UnitIsDead(unit) or (UnitIsFriend and UnitIsFriend("player", unit)) then return end
  local name = UnitName(unit)
  if not name then return end
  local now = GetTime()
  if told[name] and now - told[name] < AGAIN_AFTER then return end
  told[name] = now

  local level, mine = UnitLevel(unit) or 0, UnitLevel("player") or 1
  local advice
  if level <= 0 or level > mine + 3 then
    advice = "Too strong for now: leave it."
  elseif class == "rareelite" and level > mine - 3 then
    advice = "Elite: bring a friend, or leave it."
  else
    advice = "Kill it: rares drop good gear."
  end
  ns.Print(("rare spotted: |cffffd100%s|r (level %s). %s"):format(name, level > 0 and level or "??", advice))
  ns.UI.Announce(("Rare: %s (level %s)"):format(name, level > 0 and level or "??"), advice)
  if ns.db.sound and PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then
    PlaySound(SOUNDKIT.RAID_WARNING, "Master")
  end
end

ns.On("NAME_PLATE_UNIT_ADDED", function(_, unit) check(unit) end)
ns.On("UPDATE_MOUSEOVER_UNIT", function() check("mouseover") end)
ns.On("PLAYER_TARGET_CHANGED", function() check("target") end)
