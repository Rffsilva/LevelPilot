-- LevelPilot: Town
-- Errands that aren't quests but stop the levelling if ignored: bags full, gear about to break,
-- new skills waiting at the class trainer. Each becomes a step with a named NPC to walk to.
-- Nothing is sold, repaired or bought for the player.

local ADDON, ns = ...

local Town = {}
ns.Town = Town

local SELL_AT, SELL_UNTIL = 2, 6        -- free bag slots: start nagging at, stop at
local REPAIR_AT = 0.25                  -- lowest item durability, as a fraction
local REPAIR_NOW = 0.08                 -- below this the repair comes before anything else
local repairUrgent = false
local TRAINER_RANGE = 500               -- yards: only when a trainer is on the way
local SNOOZE = 900                      -- seconds an errand stays away after it is skipped

local lists = { sell = {}, repair = {}, train = {}, flight = {}, inn = {} }

--- Flight masters of the player's faction, as points.

--- Flight masters the character can really fly between. Until a flight map has been opened once
--- on this character nothing is known about that, and every flight master counts.
local knownList, knownFrom, knownStamp = nil, 0, 0
local flightStamp = 1
function Town.FlightMasters()
  local seen = ns.char and ns.char.flights
  if type(seen) ~= "table" or not seen.seen then return lists.flight end
  if knownList and knownFrom == #lists.flight and knownStamp == flightStamp then return knownList end
  local out = {}
  for _, master in ipairs(lists.flight) do
    local known = seen.spots[("%d:%d:%d"):format(master.map or 0, math.floor(master.x / 50), math.floor(master.y / 50))]
    if not known then
      local zone = (ns.Data.MapName(master.map) or ""):lower()
      if zone ~= "" then
        for place in pairs(seen.places) do
          if zone:find(place, 1, true) or place:find(zone, 1, true) then known = true break end
        end
      end
    end
    if known then out[#out + 1] = master end
  end
  knownList, knownFrom, knownStamp = out, #lists.flight, flightStamp
  return out
end

--- How many of the faction's flight masters the character has, and whether that is known at all.
function Town.FlightsKnown()
  local seen = ns.char and ns.char.flights
  if type(seen) ~= "table" or not seen.seen then return nil, #lists.flight end
  return #Town.FlightMasters(), #lists.flight
end

local function flights()
  if not ns.char then return nil end
  local seen = ns.char.flights
  if type(seen) ~= "table" then seen = {}; ns.char.flights = seen end
  seen.places = type(seen.places) == "table" and seen.places or {}
  seen.spots = type(seen.spots) == "table" and seen.spots or {}
  return seen
end

--- The flight master the player is standing next to is one the character has.
local function learnHere(seen)
  local px, py, _, continent = UnitPosition("player")
  if not px then return end
  for _, master in ipairs(lists.flight) do
    if master.c == continent and (master.x - px) ^ 2 + (master.y - py) ^ 2 < 60 * 60 then
      seen.spots[("%d:%d:%d"):format(master.map or 0, math.floor(master.x / 50), math.floor(master.y / 50))] = true
    end
  end
end

local function learnName(seen, name)
  if type(name) ~= "string" or (issecretvalue and issecretvalue(name)) then return end
  -- "Menethil Harbor, Wetlands": the town and the zone are both remembered.
  for part in name:gmatch("[^,]+") do
    part = part:gsub("^%s+", ""):gsub("%s+$", ""):lower()
    if #part >= 4 then seen.places[part] = true end
  end
end

--- A flight map is open: read which flight paths the character has.
function Town.ReadFlights()
  local seen = flights()
  if not seen then return end
  local read = 0
  if NumTaxiNodes and TaxiNodeName and TaxiNodeGetType then
    for index = 1, NumTaxiNodes() or 0 do
      local kind = TaxiNodeGetType(index)
      if kind == "CURRENT" or kind == "REACHABLE" then
        learnName(seen, TaxiNodeName(index))
        read = read + 1
      end
    end
  end
  if read == 0 and C_TaxiMap and C_TaxiMap.GetAllTaxiNodes and GetTaxiMapID then
    local ok, nodes = pcall(C_TaxiMap.GetAllTaxiNodes, GetTaxiMapID())
    local unreachable = type(Enum) == "table" and Enum.FlightPathState and Enum.FlightPathState.Unreachable or 2
    if ok and type(nodes) == "table" then
      for _, node in ipairs(nodes) do
        if node.state ~= unreachable then
          learnName(seen, node.name)
          read = read + 1
        end
      end
    end
  end
  learnHere(seen)
  seen.seen = true
  flightStamp = flightStamp + 1
  if ns.Plan and ns.Plan.Forget then ns.Plan.Forget() end
end

ns.On("TAXIMAP_OPENED", function() ns.Safe(Town.ReadFlights) end)
-- "New flight path discovered": the one right here.
ns.On("UI_INFO_MESSAGE", function(_, _, text)
  if text and ERR_NEWTAXIPATH and text == ERR_NEWTAXIPATH then
    local seen = flights()
    if seen and seen.seen then
      learnHere(seen)
      flightStamp = flightStamp + 1
    end
  end
end)

local built = false
local needs = {}                        -- kind -> true
local snoozed = {}                      -- kind -> time it may come back

local TEXT = {
  -- urgency scales the distance: the smaller, the sooner it wins over the quests around you.
  sell = { headline = "Sell your loot", why = "Your bags are full", urgency = 0.03 },
  repair = { headline = "Repair your gear", why = "Your gear is nearly broken", urgency = 0.5 },
  train = { headline = "Train new skills", why = "New skills at your level", urgency = 0.6 },
}

--------------------------------------------------------------------------------
-- Who can help, and where they stand
--------------------------------------------------------------------------------

local function hasFlag(flags, flag)
  return flag and flag > 0 and flags % (flag * 2) >= flag
end

local function addNpc(list, npcId, name, role)
  for _, point in ipairs(ns.Data.NpcPoints(npcId)) do
    if not point.dungeon then
      list[#list + 1] = { c = point.c, x = point.x, y = point.y, map = point.map, mx = point.mx, my = point.my,
        name = name, role = role }
    end
  end
end

--- Read every vendor, repairer and class trainer of the player's faction from the database,
--- a slice per frame.
function Town.Build()
  local lib = ns.Data.lib
  local Npc = lib and lib.Npc
  local flagsEnum = lib and lib.Enum and lib.Enum.npcFlags
  if not (Npc and Npc.GetAllIds and Npc.npcFlags and flagsEnum) then return end

  local ids = Npc.GetAllIds()
  local faction = ns.Data.factionLetter
  local trainerTitle = (UnitClass("player") or "") .. " Trainer"
  local index = 1

  local function slice()
    local stop = debugprofilestop and (debugprofilestop() + 6) or nil
    local last = math.min(#ids, index + (stop and 100000 or 400))
    while index <= last do
      local npcId = ids[index]
      index = index + 1
      local flags = Npc.npcFlags(npcId) or 0
      if flags > 0 then
        local friendly = Npc.friendlyToFaction(npcId)
        if type(friendly) == "string" and friendly:find(faction, 1, true) then
          local sells, repairs = hasFlag(flags, flagsEnum.VENDOR), hasFlag(flags, flagsEnum.REPAIR)
          local trains = hasFlag(flags, flagsEnum.TRAINER) and Npc.subName(npcId) == trainerTitle
          local flies = hasFlag(flags, flagsEnum.FLIGHT_MASTER)
          if sells or repairs or trains or flies or hasFlag(flags, flagsEnum.INNKEEPER) then
            local name, role = Npc.name(npcId), Npc.subName(npcId)
            if name then
              if sells or repairs then addNpc(lists.sell, npcId, name, role) end
              if repairs then addNpc(lists.repair, npcId, name, role) end
              if trains then addNpc(lists.train, npcId, name, role) end
              if flies then addNpc(lists.flight, npcId, name, role) end
              if hasFlag(flags, flagsEnum.INNKEEPER) then addNpc(lists.inn, npcId, name, role) end
            end
          end
        end
      end
      if stop and debugprofilestop() > stop then break end
    end
    if index <= #ids then
      C_Timer.After(0, slice)
    else
      built = true
      Town.Check()
      ns.RequestRebuild()
    end
  end
  slice()
end

--------------------------------------------------------------------------------
-- What needs doing
--------------------------------------------------------------------------------

--- The lowest durability of anything worn, 0..1, or nil when nothing wears.
local function lowestDurability()
  if not GetInventoryItemDurability then return nil end
  local lowest
  for slot = 1, 18 do
    local current, maximum = GetInventoryItemDurability(slot)
    if type(current) == "number" and type(maximum) == "number" and maximum > 0 then
      local fraction = current / maximum
      if not lowest or fraction < lowest then lowest = fraction end
    end
  end
  return lowest
end

--- Work out the errands again. Asks for a rebuild when the set changed.
function Town.Check()
  if not ns.char then return end
  local was = (needs.sell and 1 or 0) + (needs.repair and 2 or 0) + (needs.train and 4 or 0)

  local free = ns.Guide.FreeBagSlots()
  if free then
    needs.sell = free <= SELL_AT or (needs.sell and free < SELL_UNTIL) or nil
  end
  local durability = lowestDurability()
  needs.repair = durability and durability < REPAIR_AT or nil
  local urgent = durability ~= nil and durability < REPAIR_NOW
  if urgent ~= repairUrgent then
    repairUrgent = urgent
    was = -1 -- rebuild: the step's place in the queue changed
  end
  needs.train = ns.char.trainDue and not ns.char.noTrainer or nil

  local is = (needs.sell and 1 or 0) + (needs.repair and 2 or 0) + (needs.train and 4 or 0)
  if is ~= was and ns.ready then ns.RequestRebuild() end
end

--- Add a step for every errand that is due.
--------------------------------------------------------------------------------
-- Hearthstone: where it is set, whether it is ready, and when to set it somewhere new
--------------------------------------------------------------------------------

local HEARTHSTONE = 6948
local STAY_MINUTES = 60 -- a zone worth this much questing is worth a hearth
local hearthDeclined = {} -- [map] = true: not asked again this session

local function rememberHearth()
  if not ns.char then return end
  local px, py, _, continent = UnitPosition("player")
  local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  if px and map then ns.char.hearth = { c = continent, x = px, y = py, map = map } end
  ns.RequestRebuild()
end
ns.On("HEARTHSTONE_BOUND", function() ns.Safe(rememberHearth) end)

--- Where the hearthstone leads, when it is known, in the bags and off cooldown (or nearly).
---@return table? point { c, x, y, map }
function Town.Hearth()
  local bind = ns.char and ns.char.hearth
  if type(bind) ~= "table" or not bind.x then return nil end
  local count = GetItemCount and GetItemCount(HEARTHSTONE) or 0
  if type(count) ~= "number" or count < 1 then return nil end
  local get = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
  if get then
    local ok, start, length = pcall(get, HEARTHSTONE)
    if ok and type(start) == "number" and type(length) == "number" and length > 0
      and start + length - GetTime() > 60 then
      return nil
    end
  end
  return bind
end

--- A step to set the hearthstone in this zone, when the plan keeps the player here for a while.
local function hearthStep(steps)
  local state = ns.Zones.state
  local map = state and state.map
  if not map or hearthDeclined[map] or #lists.inn == 0 then return end
  local block = state.plan and state.plan.blocks and state.plan.blocks[1]
  if not block or block.map ~= map or (block.minutes or 0) < STAY_MINUTES then return end
  local bind = ns.char and ns.char.hearth
  if type(bind) == "table" and bind.map == map then return end
  -- Not recorded yet: the game still says where it is set, by name.
  local set = GetBindLocation and GetBindLocation()
  if type(set) == "string" and set ~= "" then
    local zone, sub = GetZoneText and GetZoneText(), GetSubZoneText and GetSubZoneText()
    if set == zone or set == sub or set == ns.Zones.Name(map) then return end
  end
  local inns = {}
  for _, inn in ipairs(lists.inn) do
    if inn.map == map then inns[#inns + 1] = inn end
  end
  if #inns == 0 then return end
  steps[#steps + 1] = {
    key = "errand:hearth", kind = "errand", errand = "hearth", points = inns,
    headline = "Set your hearthstone here", sub = "You will be questing in this zone for a while",
    urgency = 0.7, maxRange = 500,
  }
end

function Town.AddSteps(steps)
  if not built or not ns.db.errands then return end
  ns.Safe(hearthStep, steps)
  local now = GetTime()
  for kind, text in pairs(TEXT) do
    if needs[kind] and #lists[kind] > 0 and (snoozed[kind] or 0) <= now then
      steps[#steps + 1] = {
        key = "errand:" .. kind, kind = "errand", errand = kind, points = lists[kind],
        headline = text.headline, sub = text.why,
        urgency = (kind == "repair" and repairUrgent) and 0.03 or text.urgency,
        maxRange = kind == "train" and TRAINER_RANGE or nil,
      }
    end
  end
end

--- The planner chose a point for an errand: name who stands there.
function Town.Describe(step)
  local point = step.point
  if not point then return end
  step.targetName = point.name
  if step.errand == "hearth" then
    step.sub = ("Talk to %s and make this inn your home: the way back gets short"):format(point.name)
    return
  end
  step.sub = ("%s: talk to %s%s"):format(TEXT[step.errand].why, point.name,
    point.role and point.role ~= "" and (" (" .. point.role .. ")") or "")
end

--- The player doesn't want this errand now.
function Town.Skip(step)
  local kind = step.errand
  if kind == "hearth" then
    local map = ns.Zones.state and ns.Zones.state.map
    if map then hearthDeclined[map] = true end
    ns.Print("keeping your hearthstone where it is.")
    return
  end
  snoozed[kind] = GetTime() + SNOOZE
  if kind == "train" then
    -- Twice in a row means the trainer has nothing for this character: stop offering.
    ns.char.trainSkips = (ns.char.trainSkips or 0) + 1
    ns.char.trainDue = nil
    if ns.char.trainSkips >= 2 then
      ns.char.noTrainer = true
      ns.Print("no more trainer reminders for this character. /lp trainer turns them back on.")
    end
  else
    ns.Print(("\"%s\" is off for 15 minutes."):format(TEXT[kind].headline))
  end
  Town.Check()
end

function Town.EnableTrainer()
  ns.char.noTrainer, ns.char.trainSkips = nil, 0
  ns.Print("trainer reminders are on.")
end

--------------------------------------------------------------------------------
-- Events
--------------------------------------------------------------------------------

ns.On("BAG_UPDATE_DELAYED", function() Town.Check() end)
ns.On("UPDATE_INVENTORY_DURABILITY", function() Town.Check() end)
ns.On("MERCHANT_CLOSED", function() Town.Check() end)
ns.On("PLAYER_LEVEL_UP", function(_, level)
  if ns.char and type(level) == "number" and level % 2 == 0 then
    ns.char.trainDue = level
    Town.Check()
  end
end)
ns.On("TRAINER_SHOW", function()
  if not ns.char then return end
  ns.char.trainDue, ns.char.trainSkips = nil, 0
  Town.Check()
end)
ns.On("MERCHANT_SHOW", function()
  if needs.repair and CanMerchantRepair and CanMerchantRepair() then
    ns.UI.Announce("Repair here", "Click the anvil button at the bottom of the vendor window.")
  elseif needs.sell then
    ns.UI.Announce("Sell here", "Right-click the grey and unwanted items in your bags.")
  end
end)
