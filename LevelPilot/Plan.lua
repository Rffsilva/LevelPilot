-- LevelPilot: Plan
-- The bigger picture. Plays the next levels forward on paper: at each level it weighs every
-- zone by experience per hour (quest rewards plus the kills they take, against the time to
-- get there and do them), goes where that is best, and notes when dungeons come into reach.
-- The result is a list of blocks: "level 29-30: Duskwood, 9 quests, about 50 min".
-- Everything here is an estimate; the arrow still reacts to what actually happens.

local ADDON, ns = ...

local Plan = {}
ns.Plan = Plan

local Data, Quests, Zones = ns.Data, ns.Quests, ns.Zones

local LEVELS_AHEAD = 6        -- how far the plan looks
local MAX_BLOCKS = 10
local MAX_LEVEL = 60
local RECALC_AFTER = 20       -- seconds a plan stays good unless something big changes

-- Experience to finish each level (classic values); the current level uses the game's own number.
local XP_TO_LEVEL = { 400, 900, 1400, 2100, 2800, 3600, 4500, 5400, 6500, 7600, 8800, 10100, 11400,
  12900, 14400, 16000, 17700, 19400, 21300, 23200, 25200, 27300, 29400, 31700, 34000, 36400, 38900,
  41400, 44300, 47400, 50800, 54500, 58600, 62800, 67100, 71600, 76100, 80800, 85700, 90700, 95800,
  101000, 106300, 111800, 117500, 123200, 129100, 135100, 141200, 147500, 153900, 160400, 167100,
  173900, 180800, 187900, 195000, 202300, 209800 }

-- Minutes a quest takes once you are in the zone, and the mobs it has you kill on the way.
-- Calibrated so questing at level 28 lands near the 15,000-23,000 experience an hour that
-- players measured there, travel between quests included.
local MINUTES = { kill = 9, loot = 12, other = 7 }
local KILLS = { kill = 10, loot = 14, other = 2 }
local SAME_CONTINENT, OTHER_CONTINENT = 12, 25 -- minutes to change zone
local WORTH_A_TRIP = 5                        -- quests another zone must offer to be worth going
local RUN_SPEED = 7 * 60                      -- yards a minute on foot
local GRIND_KILLS_PER_HOUR = 70
local GRIND_SPAWN_CAP = 2.2

-- Name, lowest level worth going, highest, the faction when only one can get in, and the
-- faction whose land it lies in (a hard, risky trip for the other side).
Plan.DUNGEONS = {
  { "Ragefire Chasm", 13, 18, "H" }, { "The Deadmines", 17, 24, nil, "A" }, { "Wailing Caverns", 17, 24, nil, "H" },
  { "Shadowfang Keep", 22, 30, nil, "H" }, { "Blackfathom Deeps", 24, 32 }, { "The Stockade", 24, 32, "A" },
  { "Gnomeregan", 29, 38, nil, "A" }, { "Razorfen Kraul", 29, 38, nil, "H" }, { "Scarlet Monastery", 30, 45, nil, "H" },
  { "Razorfen Downs", 37, 46, nil, "H" }, { "Uldaman", 41, 51 }, { "Zul'Farrak", 44, 54 },
  { "Maraudon", 46, 55 }, { "Sunken Temple", 50, 56 }, { "Blackrock Depths", 52, 60 },
  { "Dire Maul", 56, 60 }, { "Stratholme", 58, 60 }, { "Scholomance", 58, 60 },
}

local function duration(minutes)
  if minutes >= 90 then return ("%.1f hours"):format(minutes / 60) end
  return ("%d min"):format(math.max(1, minutes))
end

local medianXP          -- quest level -> typical reward, for quests the database has no number for
local zoneContinent = {}

local function mobXP(level) return 45 + 5 * level end

--- Share of a quest's reward that is left when the character has outlevelled it.
local function rewardShare(questLevel, level)
  local over = level - questLevel
  if over <= 5 then return 1 end
  if over == 6 then return 0.8 elseif over == 7 then return 0.6 elseif over == 8 then return 0.4 end
  if over == 9 then return 0.2 end
  return 0.1
end

local function buildMedians()
  local byLevel = {}
  for _, entry in ipairs(Quests.pool) do
    local xp = Data.XP(entry.id)
    if xp and entry.level and entry.level > 0 then
      local list = byLevel[entry.level]
      if not list then
        list = {}
        byLevel[entry.level] = list
      end
      list[#list + 1] = xp
    end
  end
  medianXP = {}
  for level, list in pairs(byLevel) do
    table.sort(list)
    medianXP[level] = list[math.ceil(#list / 2)]
  end
end

local function questXP(entry)
  local xp = Data.XP(entry.id)
  if xp then return xp end
  local level = entry.level or 1
  for offset = 0, 5 do
    local guess = medianXP[level - offset] or medianXP[level + offset]
    if guess then return guess end
  end
  return 100 * level
end

local function continentOf(map, zone)
  if zone.continent then return zone.continent end
  local known = zoneContinent[map]
  if known ~= nil then return known or nil end
  for index = 1, math.min(#zone.entries, 6) do
    local points = Data.StarterPoints(zone.entries[index].id)
    if points and points[1] then
      zoneContinent[map] = points[1].c
      return points[1].c
    end
  end
  zoneContinent[map] = false
  return nil
end

--- Whether the quests that must come first are done, or already earlier in the plan.
local function unlocked(entry, taken)
  if entry.preSingle then
    local any = false
    for _, required in pairs(entry.preSingle) do
      if taken[required] or Quests.IsCompleted(required) then any = true break end
    end
    if not any then return false end
  end
  if entry.preGroup then
    for _, required in pairs(entry.preGroup) do
      if not (taken[required] or Quests.IsCompleted(required)) then return false end
    end
  end
  return true
end

local anchors = {}
local ENEMY_CITY = {}

local function markEnemyCities()
  local horde = Data.factionLetter == "H"
  for map in pairs(ENEMY_CITY) do ENEMY_CITY[map] = nil end
  for _, map in ipairs(horde and { 1453, 1455, 1457 } or { 1454, 1456, 1458 }) do ENEMY_CITY[map] = true end
end

--- Roughly where a zone's quest givers stand: the middle of a sample of them.
local function anchorOf(map, zone)
  local anchor = anchors[map]
  if anchor ~= nil then return anchor or nil end
  local count, x, y, continent = 0, 0, 0, nil
  local step = math.max(1, math.floor(#zone.entries / 12))
  for index = 1, #zone.entries, step do
    local points = Data.StarterPoints(zone.entries[index].id)
    local point = points and points[1]
    if point and point.map == map and (not continent or point.c == continent) then
      continent = point.c
      count, x, y = count + 1, x + point.x, y + point.y
    end
  end
  anchor = count > 0 and { c = continent, x = x / count, y = y / count, map = map } or false
  anchors[map] = anchor
  return anchor or nil
end

--- Somewhere to walk to in a zone, or nil.
function Plan.Anchor(map)
  local zone = Zones.list and Zones.list[map]
  return zone and anchorOf(map, zone) or nil
end

--- Minutes to get to a zone from `from` ({ c, x, y, map }), and how.
local function travelMinutes(from, toMap, zone, level)
  if from.map == toMap then return 0, nil end
  local anchor = anchorOf(toMap, zone)
  if not anchor or not from.x then
    local continent = continentOf(toMap, zone)
    if continent and from.c and continent ~= from.c then return OTHER_CONTINENT, "across the sea" end
    return SAME_CONTINENT, nil
  end
  local minutes, how = ns.Travel.Minutes(from, anchor, level)
  return math.max(1, minutes), how
end

local function dungeonNotes(fromLevel, toLevel, first)
  local notes = {}
  for _, dungeon in ipairs(Plan.DUNGEONS) do
    -- Inside an enemy capital: not for this faction.
    local opens = (dungeon[4] and dungeon[4] ~= Data.factionLetter) and 999 or dungeon[2]
    -- In reach already: only the ones near the character's level, not everything it has outgrown.
    if (first and fromLevel >= opens and fromLevel <= opens + 5 and fromLevel <= dungeon[3])
      or (opens > fromLevel and opens <= toLevel) then
      notes[#notes + 1] = { name = dungeon[1], from = opens, to = dungeon[3], now = fromLevel >= opens,
        risky = dungeon[5] ~= nil and dungeon[5] ~= Data.factionLetter }
    end
  end
  return notes
end

-- One measured run at level 27-29 gave about 13,500 experience in 54 minutes: a third of that
-- level's bar. The same share of a level per run is assumed at every level, and corrected by
-- the runs this account actually does (see "Learning from real runs" below).
local RUN_MINUTES = 54
local RUN_SHARE = 0.326      -- of the level's experience bar, per run, at the right level
local RUN_PRIOR = 2          -- the assumption counts as this many measured runs
local RUNS_PER_VISIT = 2
local SECOND_RUN = 0.85      -- quests inside are done by then
local GATHER_MINUTES = 5     -- getting everyone through the door
local DUNGEON_GROUP = 4      -- members needed before a dungeon can be started
local FIND_GROUP = 6         -- minutes to find each player still missing for a dungeon
local QUEST_FETCH = 3        -- minutes to pick up and hand in one dungeon quest
local SWITCH_MARGIN = 1.15   -- leaving the zone you are questing in must pay this much better
local ENTRANCE_NAME = { ["Sunken Temple"] = "The Temple of Atal'Hakkar" }
local entrances, areasOf = {}, {}

local function entranceOf(name)
  local point = entrances[name]
  if point == nil then
    point = Data.DungeonEntrance(ENTRANCE_NAME[name] or name) or false
    entrances[name] = point
  end
  return point or nil
end
Plan.Entrance = entranceOf

--- What one run is worth and how long it takes: the assumption, pulled towards measured runs.
local function runFigures()
  local runs = ns.db and ns.db.runs
  local count = runs and runs.count or 0
  if count <= 0 then return RUN_SHARE, RUN_MINUTES end
  return (RUN_SHARE * RUN_PRIOR + runs.share) / (RUN_PRIOR + count),
    (RUN_MINUTES * RUN_PRIOR + runs.minutes) / (RUN_PRIOR + count)
end

local function memberOpen(member, questId)
  if member.me then return not Quests.IsCompleted(questId) end
  return member.open[questId] == true
end

--- The quests done inside a dungeon that the party could take along now.
---@return table list { { entry, reward, level, who = { [memberIndex] = bool } }, ... }
---@return number xp What they pay the average member.
local function dungeonQuests(name, members, low, taken)
  local areas = areasOf[name]
  if not areas then
    areas = Data.DungeonAreas(ENTRANCE_NAME[name] or name)
    areasOf[name] = areas
  end
  local list, total = {}, 0
  local ignored = ns.char.ignored
  for _, areaId in ipairs(areas) do
    for _, entry in ipairs(Quests.dungeonPool[areaId] or {}) do
      local questLevel = entry.level or 0
      if not taken[entry.id] and not ignored[entry.id] and questLevel > 0 and (entry.req or 0) <= low
        and questLevel <= low + 4 and questLevel >= low - 6 and not (entry.maxLevel and low > entry.maxLevel)
        and unlocked(entry, taken) then
        local reward = questXP(entry)
        local who, having = {}, 0
        for index, member in ipairs(members) do
          who[index] = memberOpen(member, entry.id)
          if who[index] then
            having = having + 1
            total = total + reward * rewardShare(questLevel, member.level)
          end
        end
        if having > 0 then list[#list + 1] = { entry = entry, reward = reward, level = questLevel, who = who } end
      end
    end
  end
  table.sort(list, function(a, b) return a.entry.id < b.entry.id end)
  return list, total / #members
end

--- Every dungeon the party could run now, as an activity with its experience an hour: the
--- trip there, finding the players still missing and fetching its quests all counted.
---@param low number The level it must suit (the lowest in the party).
---@param from table Where the trip starts: { c, x, y, map }.
---@param visits table dungeon name -> times it is already in the plan.
local function dungeonActivities(low, from, members, size, taken, visits)
  local out = {}
  local share, runMinutes = runFigures()
  local levelXP = XP_TO_LEVEL[low] or 100000
  local finding = size >= DUNGEON_GROUP and 0 or (DUNGEON_GROUP + 1 - size) * FIND_GROUP
  for index, dungeon in ipairs(Plan.DUNGEONS) do
    local locked = dungeon[4] and dungeon[4] ~= Data.factionLetter
    local risky = dungeon[5] and dungeon[5] ~= Data.factionLetter
    if not locked and not risky and low >= dungeon[2] and low <= dungeon[3] then
      -- Full value in the lower part of its range, less as the mobs turn green and grey.
      local span = math.max(1, dungeon[3] - dungeon[2])
      local into = (low - dungeon[2]) / span
      local suits = into <= 0.6 and 1 or (1 - (into - 0.6) * 1.2)
      local been = visits[dungeon[1]] or 0

      local point = entranceOf(dungeon[1])
      local travel, how = 15, nil
      if point and from.x then
        travel, how = ns.Travel.Minutes(from, point, low)
      elseif point and from.c and point.c ~= from.c then
        travel, how = 25, "across the sea"
      end
      local quests, questGain = {}, 0
      if been == 0 then quests, questGain = dungeonQuests(dungeon[1], members, low, taken) end
      local runXP = share * levelXP * (1 + SECOND_RUN * (RUNS_PER_VISIT - 1)) * suits * 0.7 ^ been
      local xp = runXP + questGain
      local minutes = travel + finding + GATHER_MINUTES + runMinutes * RUNS_PER_VISIT + #quests * QUEST_FETCH
      out[#out + 1] = { dungeon = dungeon[1], index = index, from = dungeon[2], to = dungeon[3], xp = xp,
        runXP = runXP, questXP = questGain, list = quests, quests = #quests, minutes = minutes,
        rate = xp / minutes * 60, travel = travel, how = how, point = point, finding = finding,
        needsGroup = size < DUNGEON_GROUP }
    end
  end
  table.sort(out, function(a, b)
    if a.rate ~= b.rate then return a.rate > b.rate end
    return a.index < b.index
  end)
  return out
end

--- Killing mobs on the spot, as an activity: what is left when nothing else pays.
local function grindActivity(level, size)
  local _, share = ns.Party.Effect("other", size)
  -- Each extra hand kills faster, but an open-world camp only respawns so fast:
  -- past roughly double speed the party is waiting on mobs. (An assumption, not a measurement.)
  local speed = size > 1 and math.min(1 + 0.7 * (size - 1), GRIND_SPAWN_CAP) or 1
  return { grind = true, rate = mobXP(level) * GRIND_KILLS_PER_HOUR * speed * share * ns.Guide.PaceFactor(), travel = 0 }
end

--- What a zone is worth to the party: the best run of its quests. A quest only pays the
--- members who still have it to do, and it must suit the lowest level among them. Alone,
--- the party is just the player.
---@return table? run { count, xp, minutes, rate, candidates } or nil when nothing fits
local function zoneRun(zone, members, low, taken, travel, size)
  local candidates = {}
  local ignored = ns.char.ignored
  local count = #members
  for _, entry in ipairs(zone.entries) do
    local questLevel = entry.level or 0
    if not taken[entry.id] and not ignored[entry.id] and questLevel > 0
      and (entry.req or 0) <= low and questLevel <= low + 2 and questLevel >= low - 6
      and unlocked(entry, taken) then
      local reward = questXP(entry)
      local who, having, total = {}, 0, 0
      for index, member in ipairs(members) do
        local open = memberOpen(member, entry.id)
        who[index] = open
        if open then
          having = having + 1
          total = total + reward * rewardShare(questLevel, member.level)
        end
      end
      if having > 0 then
        if not entry.kind then entry.kind = Data.QuestKind(entry.id) end
        local kind = MINUTES[entry.kind] and entry.kind or "other"
        -- A group kills faster and shares kill credit, but everyone needs their own drops.
        local timeFactor, killFactor = ns.Party.Effect(kind, size)
        local mobs = KILLS[kind] * mobXP(math.min(questLevel, low)) * killFactor
        local minutes = MINUTES[kind] * timeFactor / ns.Guide.PaceFactor() + math.max(0, questLevel - low) * 1.5
        local xp = total / count + mobs -- the average member's gain
        candidates[#candidates + 1] = { entry = entry, xp = xp, minutes = minutes, kind = kind, rate = xp / minutes,
          who = who, having = having, reward = reward, mobs = mobs, level = questLevel }
      end
    end
  end
  if #candidates == 0 then return nil end
  table.sort(candidates, function(a, b)
    if a.rate ~= b.rate then return a.rate > b.rate end
    return a.entry.id < b.entry.id
  end)

  -- The best prefix: keep adding quests while the hourly rate, travel included, still rises.
  local best, xp, minutes = nil, 0, travel
  for index, candidate in ipairs(candidates) do
    xp, minutes = xp + candidate.xp, minutes + candidate.minutes
    local rate = xp / math.max(minutes, 1) * 60
    -- A zone is judged on a fair handful of quests, not on its single best one.
    if not best or index <= WORTH_A_TRIP or rate >= best.rate * 0.97 then
      best = { count = index, xp = xp, minutes = minutes, rate = rate }
    end
  end
  best.candidates = candidates
  return best
end

local function give(member, xp)
  member.need = member.need - xp
  while member.need <= 0 and member.level < MAX_LEVEL do
    member.level = member.level + 1
    member.need = member.need + (XP_TO_LEVEL[member.level] or 200000)
  end
end

--- The one engine behind every plan. Plays the next levels forward: at each step it works out
--- the experience an hour of everything the party could do (each zone's quests, each dungeon,
--- killing mobs), every trip counted, and does the best. Alone, the party is one player.
---@param others table Party members whose open quests are known: { { name, level, need, open }, ... }
---@param without number Party members left out because they don't run LevelPilot.
local function simulate(others, without)
  local state = Zones.state
  if not ns.ready or not state or not state.level then return nil end
  if not medianXP then buildMedians() end
  markEnemyCities()

  local px, py, _, continent = UnitPosition("player")
  local from = { c = continent, x = px, y = py, map = state.map, hearth = ns.Town.Hearth() }
  local xpNow, xpMax = UnitXP and UnitXP("player"), UnitXPMax and UnitXPMax("player")
  local members = { { name = ns.Party.Me() or "You", level = state.level, me = true,
    need = (type(xpMax) == "number" and xpMax > 0) and (xpMax - (xpNow or 0)) or (XP_TO_LEVEL[state.level] or 100000) } }
  for _, other in ipairs(others) do
    members[#members + 1] = { name = other.name, level = other.level, open = other.open,
      need = (other.need and other.need > 0) and other.need or (XP_TO_LEVEL[other.level] or 100000) }
  end
  local size = math.max(#members, ns.Party.Size())

  local function lowest()
    local low = MAX_LEVEL
    for _, member in ipairs(members) do if member.level < low then low = member.level end end
    return low
  end

  local start = lowest()
  local taken, blocks, total = {}, {}, 0
  local options, visits = {}, {}
  local hereRate, alone
  local rates = {} -- what everything pays at the start, for the figure beside a group plan's
  while lowest() < MAX_LEVEL and lowest() < start + LEVELS_AHEAD and #blocks < MAX_BLOCKS do
    local low = lowest()
    local opening = #blocks == 0

    -- Questing: every zone, by what its quests pay the party an hour.
    local bestMap, bestRun, stay
    for map, zone in pairs(Zones.list) do
      if #zone.entries > 0 and not ENEMY_CITY[map] and (map == from.map or not Zones.EnemyLand(map)) then
        local travel, how = travelMinutes(from, map, zone, low)
        local run = zoneRun(zone, members, low, taken, travel, size)
        if run and opening then rates["z" .. map] = run.rate end
        if run and run.count >= (map == from.map and 1 or WORTH_A_TRIP) then
          run.travel, run.how = travel, how
          if map == from.map then stay = run end
          if opening then
            options[#options + 1] = { map = map, rate = run.rate, travel = travel, how = how, quests = run.count,
              here = map == from.map }
          end
          if not bestRun or run.rate > bestRun.rate or (run.rate == bestRun.rate and map < bestMap) then
            bestMap, bestRun = map, run
          end
        end
      end
    end
    -- Don't leave a zone for one that is only a little better.
    if stay and bestRun ~= stay and bestRun.rate < stay.rate * SWITCH_MARGIN then bestMap, bestRun = from.map, stay end
    local questRate = bestRun and bestRun.rate or 0

    -- The other things to do: a dungeon, or just killing mobs.
    local dungeons = dungeonActivities(low, from, members, size, taken, visits)
    local grind = grindActivity(low, size)
    if opening then
      hereRate = stay and stay.rate or nil
      -- What there is to do without a dungeon group, for while one is being found.
      if bestRun and questRate * 1.1 >= grind.rate then
        alone = { map = bestMap, rate = questRate, travel = bestRun.travel, how = bestRun.how, quests = bestRun.count }
      else
        alone = { grind = true, rate = grind.rate }
      end
      rates.g = grind.rate
      local listed = 0
      for index, dungeon in ipairs(dungeons) do
        rates["d" .. dungeon.dungeon] = dungeon.rate
        if listed < 4 and (index <= 2 or dungeon.quests > 0) then
          listed = listed + 1
          options[#options + 1] = dungeon
        end
      end
      options[#options + 1] = grind
    end
    local dungeon = dungeons[1]

    local block = { fromLevel = low, quests = 0, shared = 0, kills = 0, xp = 0, minutes = 0, missed = {}, names = {} }
    if dungeon and dungeon.rate > questRate * (bestMap == from.map and SWITCH_MARGIN or 1) and dungeon.rate > grind.rate then
      block.dungeon, block.dungeonIndex, block.rate = dungeon.dungeon, dungeon.index, dungeon.rate
      block.range = { dungeon.from, dungeon.to }
      block.needsGroup, block.finding = dungeon.needsGroup, dungeon.finding
      block.map = dungeon.point and dungeon.point.map or from.map
      block.minutes, block.travel, block.how = dungeon.minutes, dungeon.travel, dungeon.how
      block.quests, block.xp, block.questXP = dungeon.quests, dungeon.xp, dungeon.questXP
      block.entries = {}
      for _, quest in ipairs(dungeon.list) do
        taken[quest.entry.id] = true
        block.entries[#block.entries + 1] = quest.entry
        if #block.names < 6 then block.names[#block.names + 1] = quest.entry end
      end
      for memberIndex, member in ipairs(members) do
        local gain = dungeon.runXP
        for _, quest in ipairs(dungeon.list) do
          if quest.who[memberIndex] then gain = gain + quest.reward * rewardShare(quest.level, member.level) end
        end
        give(member, gain)
      end
      visits[dungeon.dungeon] = (visits[dungeon.dungeon] or 0) + 1
      if dungeon.point then
        from = { c = dungeon.point.c, x = dungeon.point.x, y = dungeon.point.y, map = dungeon.point.map }
      end
    elseif not bestRun or grind.rate > questRate * 1.1 then
      -- Nothing better: the lowest member grinds out the level, the others gain alongside.
      local lowMember
      for _, member in ipairs(members) do
        if member.level == low and (not lowMember or member.need > lowMember.need) then lowMember = member end
      end
      local xp = lowMember.need
      block.grind, block.map, block.rate, block.xp = true, from.map, grind.rate, xp
      block.minutes = xp / math.max(1, grind.rate) * 60
      for _, member in ipairs(members) do give(member, xp) end
    else
      block.map, block.rate = bestMap, bestRun.rate
      block.minutes, block.travel, block.how = bestRun.travel, bestRun.travel, bestRun.how
      -- Do its quests in order until the level turns; then look again.
      for index = 1, bestRun.count do
        local candidate = bestRun.candidates[index]
        taken[candidate.entry.id] = true
        block.quests = block.quests + 1
        if candidate.having == #members then block.shared = block.shared + 1 end
        if candidate.kind ~= "other" then block.kills = block.kills + 1 end
        block.xp, block.minutes = block.xp + candidate.xp, block.minutes + candidate.minutes
        if #block.names < 6 then block.names[#block.names + 1] = candidate.entry end
        for memberIndex, member in ipairs(members) do
          if candidate.who[memberIndex] then
            give(member, candidate.reward * rewardShare(candidate.level, member.level) + candidate.mobs)
          else
            block.missed[member.name] = (block.missed[member.name] or 0) + 1
            give(member, candidate.mobs)
          end
        end
        local now = lowest()
        if now > low then
          if now >= start + LEVELS_AHEAD or now >= MAX_LEVEL then break end
          -- A new level can make something else better: stop here if this zone is running dry.
          if index >= 3 and bestRun.count - index <= 2 then break end
        end
      end
      local anchor = anchorOf(bestMap, Zones.list[bestMap])
      from = anchor and { c = anchor.c, x = anchor.x, y = anchor.y, map = bestMap }
        or { c = continentOf(bestMap, Zones.list[bestMap]) or from.c, map = bestMap }
    end
    block.toLevel = lowest()
    block.dungeons = dungeonNotes(block.fromLevel, block.toLevel, opening)
    total = total + block.minutes

    -- Same zone twice in a row reads better as one line.
    local last = blocks[#blocks]
    if last and last.map == block.map and not last.grind and not block.grind and not last.dungeon
      and not block.dungeon then
      last.toLevel, last.quests, last.shared = block.toLevel, last.quests + block.quests, last.shared + block.shared
      last.kills, last.xp = last.kills + block.kills, last.xp + block.xp
      last.minutes, last.travel = last.minutes + block.minutes, (last.travel or 0) + (block.travel or 0)
      for name, count in pairs(block.missed) do last.missed[name] = (last.missed[name] or 0) + count end
      for _, note in ipairs(block.dungeons) do last.dungeons[#last.dungeons + 1] = note end
      for _, entry in ipairs(block.names) do if #last.names < 6 then last.names[#last.names + 1] = entry end end
    else
      blocks[#blocks + 1] = block
    end
  end

  local names = {}
  for index, member in ipairs(members) do names[index] = member.name end
  table.sort(options, function(a, b)
    if a.rate ~= b.rate then return a.rate > b.rate end
    return (a.map or a.index or 0) < (b.map or b.index or 0)
  end)
  return { blocks = blocks, minutes = total, members = #members, names = names, without = without or 0,
    fromLevel = start, toLevel = lowest(), options = options, size = size, hereRate = hereRate,
    hereMap = state.map, alone = alone, rates = rates }
end

--- A dungeon chosen by hand: its quests are worth picking up before going in. Makes them
--- available to the step list wherever their givers are, and remembers which they are.
Plan.chosenQuests = {}
function Plan.Chosen()
  local name = ns.Planner.headingDungeon
  local state = Zones.state
  if not name or not state or not state.level then
    if Plan.chosenFor then
      Plan.chosenFor, Plan.chosenQuests = nil, {}
      if not ns.db.planSteer then Quests.wanted, Quests.wantedFar = {}, false end
    end
    return
  end
  local list = dungeonQuests(name, { { me = true, level = state.level } }, state.level, {})
  local chosen, names = {}, {}
  local wanted = Quests.wanted
  local have = {}
  for _, entry in ipairs(wanted) do have[entry.id] = true end
  for _, quest in ipairs(list) do
    local entry = quest.entry
    chosen[entry.id] = true
    if not have[entry.id] then wanted[#wanted + 1] = entry end
  end
  Quests.wantedFar = true
  Plan.chosenQuests = chosen
  if Plan.chosenFor ~= name then
    Plan.chosenFor = name
    Plan.chosenTold = false
  end
end

local groupKey, groupAt

--- Keep the group plan up to date when this client is the one that works it out.
function Plan.UpdateGroup()
  if not ns.ready or not ns.db.party then return end
  local others, without = ns.Party.PlanMembers()
  if #others == 0 or ns.Party.Coordinator() ~= ns.Party.Me() then return end
  local state = Zones.state
  if not state then return end
  local parts = { tostring(state.level), tostring(state.map), tostring(Plan.version or 0) }
  for _, other in ipairs(others) do parts[#parts + 1] = other.name .. other.level end
  local key = table.concat(parts, ":")
  local now = GetTime()
  if key == groupKey and groupAt and now - groupAt < 60 then return end
  groupKey, groupAt = key, now
  local plan = ns.Safe(simulate, others, without)
  if plan and #plan.blocks > 0 then ns.Party.Publish(plan) end
end

local cached, cachedAt, cachedKey

--- Something the plan rests on changed (flight paths learned): work it out afresh.
function Plan.Forget() cached = nil end

--- The player's own plan; worked out again when the level, zone or quest history changed.
function Plan.Get(force)
  local state = Zones.state
  if not ns.ready or not state then return nil end
  local key = ("%s:%s:%s:%d"):format(tostring(state.level), tostring(state.map), tostring(Plan.version or 0),
    ns.Party.Size())
  local now = GetTime()
  if not force and cached and cachedKey == key and now - cachedAt < RECALC_AFTER then return cached end
  cached = ns.Safe(simulate, {}, 0)
  cachedAt, cachedKey = now, key
  return cached
end

--- Something that changes the plan happened (a quest handed in, a level gained).
function Plan.MarkDirty()
  Plan.version = (Plan.version or 0) + 1
end

--- Follow the first move of the plan (the party's when there is one, else the player's own):
--- say it in the zone advice and steer the arrow.
function Plan.Steer()
  local state = Zones.state
  local own = Plan.Get()
  if not state or not own or not own.blocks[1] then return end
  Plan.CloseRun()
  state.plan = own
  state.dungeonGoal = nil
  -- Quests for the dungeons in the plan can be picked up whenever their giver is close by.
  local wanted, seen = {}, {}
  for _, planned in ipairs(own.blocks) do
    for _, entry in ipairs(planned.entries or {}) do
      if not seen[entry.id] then
        seen[entry.id] = true
        wanted[#wanted + 1] = entry
      end
    end
  end
  Quests.wanted, Quests.wantedFar = wanted, false

  ns.Safe(Plan.UpdateGroup)
  local group = ns.db.groupPlan and ns.Party.GroupPlan() or nil
  local plan = (group and group.blocks[1]) and group or own
  local block = plan.blocks[1]
  ns.Guide.Expect(block.rate, plan == own and not block.dungeon)
  local lead = plan == group and "Group plan: " or "Fastest now: "
  local rate = (block.rate or 0) > 0 and ("about %s XP an hour"):format(ns.Guide.Number(block.rate)) or nil
  local trip = (block.travel or 0) >= 1 and ("%s away%s"):format(duration(block.travel), block.how and (" " .. block.how) or "") or nil

  if block.dungeon then
    -- Its quests are worth picking up on the way, group or not.
    local me = { { me = true, level = state.level } }
    local list = dungeonQuests(block.dungeon, me, state.level, {})
    for _, quest in ipairs(list) do
      if not seen[quest.entry.id] then
        seen[quest.entry.id] = true
        wanted[#wanted + 1] = quest.entry
      end
    end
    local quests = #list > 0 and ("%d quest%s to take along"):format(#list, #list == 1 and "" or "s") or nil

    if ns.Party.Size() >= DUNGEON_GROUP then
      state.moveOn = true
      Quests.wantedFar = true -- the group is going: its quests are worth a detour now
      state.dungeonGoal = { dungeon = block.dungeon, point = entranceOf(block.dungeon) }
      local bits = { rate, trip, quests }
      local parts = {}
      for index = 1, 3 do if bits[index] then parts[#parts + 1] = bits[index] end end
      state.verdict = ("%srun %s%s."):format(lead, block.dungeon, #parts > 0 and (", " .. table.concat(parts, ", ")) or "")
      return
    end
    -- No group yet: say so, and keep the arrow on what can be done meanwhile.
    state.verdict = ("%sfind a group for %s%s%s."):format(lead, block.dungeon,
      rate and (", " .. rate .. " even with the time to find one") or "", quests and (", " .. quests) or "")
    local alone = own.alone
    if alone and alone.map and alone.map ~= state.map and alone.rate >= (own.hereRate or 0) * SWITCH_MARGIN then
      state.recommended, state.moveOn = alone.map, true
      state.verdict = state.verdict .. (" Until then: quest in %s."):format(Zones.Name(alone.map))
    end
    return
  end

  if block.grind then
    if plan == group then state.verdict = "Group plan: nothing better right now than killing mobs together here." end
    return
  end
  if not block.map or block.map == 0 then return end
  if block.map == state.map then
    if plan == group then
      state.verdict = ("Group plan: stay in %s, %d quest%s for the party here."):format(Zones.Name(block.map),
        block.quests, block.quests == 1 and "" or "s")
    end
    return
  end
  local stay = plan == own and own.hereRate or 0
  state.recommended, state.moveOn = block.map, true
  state.verdict = ("%s%s, %d quest%s%s%s%s."):format(lead, Zones.Name(block.map), block.quests,
    block.quests == 1 and "" or "s", trip and (", " .. trip) or "", rate and (": " .. rate) or "",
    stay > 0 and (" against %s here"):format(ns.Guide.Number(stay)) or "")
end

ns.On("QUEST_TURNED_IN", Plan.MarkDirty)
ns.On("PLAYER_LEVEL_UP", Plan.MarkDirty)

--------------------------------------------------------------------------------
-- Learning from real runs: what a dungeon visit actually paid, and how long it took
--------------------------------------------------------------------------------

local run, lastXP, lastMax

local function watchXP()
  local xp, max = UnitXP and UnitXP("player"), UnitXPMax and UnitXPMax("player")
  if type(xp) ~= "number" or type(max) ~= "number" or max <= 0 then return end
  if run and lastXP and lastMax then
    -- In shares of a level bar, so a level gained inside counts properly.
    if xp >= lastXP and max == lastMax then
      run.share = run.share + (xp - lastXP) / max
    else
      run.share = run.share + (lastMax - lastXP) / lastMax + xp / max
    end
  end
  lastXP, lastMax = xp, max
end

local function watchInstance()
  local inside, kind
  if IsInInstance then inside, kind = IsInInstance() end
  local now = GetTime()
  if inside and kind == "party" then
    if run and run.leftAt then run.leftAt = nil end -- back in after a death or a reset
    if not run then
      run = { startedAt = now, share = 0 }
      watchXP()
    end
  elseif run and not run.leftAt then
    run.leftAt = now
  end
end

--- Close a run once the player has been outside for a few minutes, and keep it if it was a real one.
function Plan.CloseRun(force)
  if not run or not run.leftAt then return end
  if not force and GetTime() - run.leftAt < 300 then return end
  local minutes = (run.leftAt - run.startedAt) / 60
  if minutes >= 20 and minutes <= 180 and run.share >= 0.05 and ns.db then
    local runs = ns.db.runs or { count = 0, share = 0, minutes = 0 }
    -- Recent runs matter most: older ones fade once there are ten.
    if runs.count >= 10 then
      runs.share, runs.minutes, runs.count = runs.share * 0.9, runs.minutes * 0.9, runs.count * 0.9
    end
    runs.count, runs.share, runs.minutes = runs.count + 1, runs.share + run.share, runs.minutes + minutes
    ns.db.runs = runs
    Plan.MarkDirty()
  end
  run = nil
end

ns.On("PLAYER_XP_UPDATE", watchXP)
ns.On("PLAYER_ENTERING_WORLD", function() watchInstance() Plan.CloseRun() end)
ns.On("ZONE_CHANGED_NEW_AREA", function() watchInstance() Plan.CloseRun() end)

--------------------------------------------------------------------------------
-- The plan window
--------------------------------------------------------------------------------

local WIDTH = 460
local panel, body

local function gold(text) return "|cffffd100" .. text .. "|r" end
local function grey(text) return "|cff8c8c8c" .. text .. "|r" end


local function plural(count, word) return ("%d %s%s"):format(count, word, count == 1 and "" or "s") end

local function change(rate, against)
  if not against or against <= 0 then return "" end
  local percent = (rate - against) / against * 100
  return percent >= 0 and ("  |cff55ff55+%d%%|r"):format(percent) or ("  |cffff7766%d%%|r"):format(percent)
end

--- The ranked list: everything there is to do right now, by experience an hour.
local dungeonIndex = {}
for index, dungeon in ipairs(Plan.DUNGEONS) do dungeonIndex[dungeon[1]] = index end

--- What a line of the plan stands for, so it can be gone to or suggested to the party.
local function shareOf(item, why)
  if item.dungeon then
    return dungeonIndex[item.dungeon] and { kind = "d", id = dungeonIndex[item.dungeon], rate = item.rate, why = why } or nil
  elseif item.grind then
    return { kind = "g", id = 0, rate = item.rate, why = why }
  elseif item.map and item.map ~= 0 then
    return { kind = "z", id = item.map, rate = item.rate, why = why }
  end
end

--- Is this the option the arrow is on: the place chosen by hand, else where the player is.
local function isSelected(option)
  local P = ns.Planner
  if P.headingDungeon then return option.dungeon == P.headingDungeon end
  if P.heading then return option.map == P.heading and not option.dungeon end
  local goal = Zones.state and Zones.state.dungeonGoal
  if goal then return option.dungeon == goal.dungeon end
  return (option.here or (option.map and Zones.state and option.map == Zones.state.map)) and not option.dungeon and not option.grind
end

--- What each thing pays the player, from their own plan: shown beside the party's figure.
local function ownRates()
  local own = Plan.Get()
  return own and own.rates or {}
end

---@param only string? "dungeons": every dungeon in reach, for the list at the bottom.
---@param mine table? The player's own rates (ownRates), given for a group plan.
local function optionLines(add, plan, limit, only, mine)
  local shown, zones, hereShown = 0, 0, false
  for _, option in ipairs(plan.options or {}) do
    local what, detail, against = nil, nil, ""
    local why = {}
    if option.map and Zones.state and option.map == Zones.state.map then option.here = true end
    local trip = (option.travel or 0) >= 1 and ("%s%s"):format(duration(option.travel), option.how and (" " .. option.how) or "") or nil
    if only == "dungeons" and not option.dungeon then
      -- not for this list
    elseif option.dungeon and only ~= "dungeons" and not isSelected(option)
      and (option.rate or 0) < (plan.hereRate or 0) then
      -- pays less than staying: it is in the dungeon list at the bottom
    elseif option.dungeon then
      what = "|cffff9933" .. option.dungeon .. "|r"
      detail = (trip or "no trip") .. (option.needsGroup and ", needs a group" or "")
      why[#why + 1] = "Two runs in a row, the second a little quicker."
      if (option.quests or 0) > 0 then why[#why + 1] = plural(option.quests, "quest") .. " inside add their reward on the first visit." end
      if option.list and #option.list > 0 then
        local names = {}
        for index = 1, math.min(#option.list, 5) do names[index] = option.list[index].entry.name end
        why[#why + 1] = "Click and the arrow takes you to pick up first: " .. table.concat(names, ", ")
          .. (#option.list > 5 and " and more." or ".")
      end
      if option.needsGroup then
        why[#why + 1] = (option.finding or 0) > 0 and ("About %s to find a group is counted in."):format(duration(option.finding))
          or "Needs a group of five."
      end
      against = change(option.rate, plan.hereRate)
    elseif option.grind then
      what, detail = "|cffc8c8c8Killing mobs here|r", "no trip"
      why[#why + 1] = "What plain killing pays when no quest is worth the walk."
    elseif zones < 5 or (option.here and not hereShown) then
      zones = zones + 1
      hereShown = hereShown or option.here
      what = (option.here and "|cffffffff" or "|cff9fd3ff") .. Zones.Name(option.map) .. "|r"
      detail = ("%s, %s"):format(option.here and "here" or (trip or "no trip"), plural(option.quests or 0, "quest"))
      if not option.here then against = change(option.rate, plan.hereRate) end
      why[#why + 1] = ("%s near your level: their rewards plus the kills along the way."):format(plural(option.quests or 0, "quest"))
    end
    if what and shown < limit then
      shown = shown + 1
      if trip and not option.here then why[#why + 1] = ("The trip of %s is counted against it."):format(trip) end
      why[#why + 1] = ("Comes to about %s XP an hour%s."):format(ns.Guide.Number(option.rate),
        mine and " each, the party's average" or "")
      local yours = mine and mine[option.dungeon and ("d" .. option.dungeon) or option.grind and "g"
        or ("z" .. tostring(option.map))]
      if yours and yours > 0 then
        against = (" |cff8c8c8c(you %s)|r"):format(ns.Guide.Number(yours)) .. against
        why[#why + 1] = ("For you it is about %s XP an hour: your level and the quests you still have."):format(
          ns.Guide.Number(yours))
      end
      local mark = isSelected(option) and "|cff55ff55>|r " or "   "
      if only == "dungeons" then
        add(("%s%s  |cffffffff%s|r%s  %s"):format(mark, what, ns.Guide.Number(option.rate), against, grey(detail)),
          shareOf(option, why))
      else
        add(("%s%d.  %s  |cffffffff%s|r%s  %s"):format(mark, shown, what,
          ns.Guide.Number(option.rate), against, grey(detail)), shareOf(option, why))
      end
    end
  end
end

--- The steps of a plan, one line each; the detail goes into the explanation shown on hover.
local function blockLines(add, plan, group)
  local planned, inside = {}, {}
  for _, block in ipairs(plan.blocks) do if block.dungeon then planned[block.dungeon] = true end end
  for index, block in ipairs(plan.blocks) do
    local span = block.toLevel > block.fromLevel and ("%d-%d"):format(block.fromLevel, block.toLevel)
      or ("%d"):format(block.fromLevel)
    local trip = (block.travel or 0) >= 1
      and ("%s getting there%s"):format(duration(block.travel), block.how and (" " .. block.how) or "") or nil
    local why = {}
    if trip then why[#why + 1] = trip:gsub("^%l", string.upper) .. "." end
    if block.dungeon then
      local needs = block.needsGroup
      if needs == nil then needs = ns.Party.Size() < DUNGEON_GROUP end
      if needs then why[#why + 1] = "Needs a group: ask in chat or use the group finder. The time to find one is counted." end
      if (block.quests or 0) > 0 then
        local names = {}
        for _, entry in ipairs(block.names or {}) do names[#names + 1] = entry.name end
        why[#why + 1] = ("%s inside%s%s"):format(plural(block.quests, "quest"),
          (block.questXP or 0) > 0 and (", about %s XP"):format(ns.Guide.Number(block.questXP)) or "",
          #names > 0 and (": pick up " .. table.concat(names, ", ", 1, math.min(#names, 4))
            .. (block.quests > 4 and " and more" or "")) or ": pick them up first")
      end
      add(("%d.  |cff8c8c8cLevel %s|r  |cffff9933%s|r  %s"):format(index, span, block.dungeon,
        grey(("two runs, %s%s"):format(duration(block.minutes), needs and ", needs a group" or ""))), shareOf(block, why))
    elseif block.grind then
      why[#why + 1] = "No quest pays better at this point, so killing mobs fills the gap."
      add(("%d.  |cff8c8c8cLevel %s|r  |cffc8c8c8kill mobs%s|r  %s"):format(index, span, group and " together" or "",
        grey(duration(block.minutes))), shareOf(block, why))
    else
      if group then
        why[#why + 1] = ("%d of the quests are new for everyone."):format(block.shared or 0)
        for name, count in pairs(block.missed or {}) do
          why[#why + 1] = name == ns.Party.Me() and ("You have done %d of these already."):format(count)
            or ("%s has done %d of these already."):format(name, count)
        end
      else
        local names = {}
        for _, entry in ipairs(block.names or {}) do names[#names + 1] = entry.name end
        if #names > 0 then why[#why + 1] = "Starts with: " .. table.concat(names, ", ", 1, math.min(#names, 5)) end
      end
      if (block.rate or 0) > 0 then why[#why + 1] = ("About %s XP an hour while you are there."):format(ns.Guide.Number(block.rate)) end
      add(("%d.  |cff8c8c8cLevel %s|r  |cff9fd3ff%s|r  %s"):format(index, span, Zones.Name(block.map),
        grey(("%s, %s"):format(plural(block.quests, "quest"), duration(block.minutes)))), shareOf(block, why))
    end
  end
end

--- Every dungeon in reach with what it pays, always the last list.
local function dungeonLines(add, plan, mine)
  local any = false
  for _, option in ipairs(plan.options or {}) do
    if option.dungeon then any = true break end
  end
  if not any then return end
  add(" ")
  add(gold("DUNGEONS") .. grey("   XP an hour for two runs, trip counted"))
  optionLines(add, plan, 8, "dungeons", mine)
end

local function planText()
  if not ns.ready then return ns.status or "Loading..." end
  local plan = Plan.Get()
  if not plan or #plan.blocks == 0 then return "No plan yet. Step outside and this fills in." end

  local lines, shares = {}, {}
  local function add(line, share)
    lines[#lines + 1] = line
    shares[#lines] = share
  end
  Plan.lines, Plan.shares = lines, shares

  -- This session against what the plan said.
  local session = ns.Guide.Session()
  if session and session.perHour then
    add(gold("THIS SESSION") .. grey(("   %s played"):format(duration(session.seconds / 60))))
    local line = ("%s XP an hour"):format(ns.Guide.Number(session.perHour))
    if session.expected then
      local off = (session.perHour - session.expected) / session.expected * 100
      line = line .. grey(("   the plan expected about %s"):format(ns.Guide.Number(session.expected)))
        .. (off >= 0 and ("  |cff55ff55%+d%%|r"):format(off) or ("  |cffff7766%+d%%|r"):format(off))
    end
    add(line .. grey(("   %s handed in"):format(plural(session.quests, "quest"))))
    local factor = ns.Guide.PaceFactor()
    if math.abs(factor - 1) >= 0.05 then
      add(grey(("The plan is tuned to your pace: %d%% of the standard estimate."):format(factor * 100)))
    end
    add(" ")
  end

  add(("|cffffffffLevel %d to %d|r  %s"):format(plan.fromLevel, plan.toLevel, grey("about " .. duration(plan.minutes) .. " of play")))
  add(grey("Hover a line for why. Click it to go there" .. (ns.Party.Size() > 1 and " and suggest it to your party." or ".")))
  local known, all = ns.Town.FlightsKnown()
  if (all or 0) > 0 and not known then
    add("|cffffb84dOpen any flight master's map once|r " .. grey("so trips count only the flight paths you have."))
  end
  add(" ")

  -- The party's plan, the same for everyone who runs LevelPilot. It replaces the solo one.
  local group = ns.Party.GroupPlan()
  if group and not ns.db.groupPlan then
    group = nil
    add("|cffffb84dSolo plan is on.|r " .. grey("/lp group follows the party's plan again."))
    add(" ")
  end
  if group then
    local mine = ownRates()
    add(gold("GROUP PLAN") .. grey(("   %d of you, worked out by %s"):format(group.members or 2,
      group.by == ns.Party.Me() and "you" or (group.by or "?"))))
    if group.options and #group.options > 0 then
      add(grey("Best now, XP an hour each (yours in brackets)"))
      optionLines(add, group, 6, nil, mine)
      add(" ")
    end
    add(gold("THE ROUTE") .. grey(("   about %s"):format(duration(group.minutes or 0))))
    blockLines(add, group, true)
    dungeonLines(add, group, mine)
    if (group.without or 0) > 0 then
      add(grey(("%d member%s without LevelPilot not counted."):format(group.without, group.without == 1 and "" or "s")))
    end
    return table.concat(lines, "\n")
  end

  local others, without = ns.Party.PlanMembers()
  if #others == 0 and without > 0 then
    add(gold("NO GROUP PLAN YET"))
    for _, line in ipairs(ns.Party.Status()) do add(grey(line)) end
    add(" ")
  end

  if plan.options and #plan.options > 0 then
    add(gold("BEST NOW") .. grey("   XP an hour, trip counted"))
    optionLines(add, plan, 6)
    add(" ")
  end

  add(gold("THE ROUTE"))
  blockLines(add, plan, false)
  dungeonLines(add, plan)

  -- Dungeon quests already in the log.
  local waiting = 0
  for _, planned in ipairs(ns.Planner.steps or {}) do
    if planned.point and planned.point.dungeon and planned.kind ~= "accept" then waiting = waiting + 1 end
  end
  if waiting > 0 then
    add(" ")
    add(("|cffff9933%d objective%s in your log need a dungeon.|r Do them in one run with a group."):format(
      waiting, waiting == 1 and "" or "s"))
  end

  return table.concat(lines, "\n")
end
Plan.Text = planText

local window
local rowPool = {}
local LINE = 4 -- space between lines

--- Go there, and in a party suggest it to the others.
local function choose(share)
  if not share then return end
  local label = ns.Party.ShareLabel(share)
  ns.Party.Follow(share)
  if ns.Party.Suggest(share) then
    ns.Print(("suggested to your party: %s. Your arrow is heading there."):format(label))
  elseif share.kind == "g" then
    ns.Print("staying here. The arrow is back on what is closest.")
  else
    ns.Print(("the arrow now leads you to: %s. Click the green button on the guide to stay instead."):format(label))
  end
  ns.Planner.Rebuild()
  ns.UI.Refresh()
end

local function planRow(index)
  local row = rowPool[index]
  if row then return row end
  row = CreateFrame("Button", nil, window.content)
  row:SetWidth(window.width)
  row.glow = row:CreateTexture(nil, "HIGHLIGHT")
  row.glow:SetAllPoints()
  row.glow:SetColorTexture(0.2, 0.84, 1, 0.13)
  row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  row.text:SetPoint("TOPLEFT", 0, 0)
  row.text:SetWidth(window.width)
  row.text:SetJustifyH("LEFT")
  row.text:SetJustifyV("TOP")
  row.text:SetSpacing(LINE)
  row:SetScript("OnClick", function(self) choose(self.share) end)
  row:SetScript("OnEnter", function(self)
    if not self.share then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine((ns.Party.ShareLabel(self.share):gsub("^%l", string.upper)), 1, 0.82, 0)
    for _, reason in ipairs(self.share.why or {}) do GameTooltip:AddLine(reason, 1, 1, 1, true) end
    GameTooltip:AddLine(" ")
    if ns.Party.Size() > 1 then
      GameTooltip:AddLine("Click: go there and suggest it to your party.", 0.4, 0.8, 1, true)
    else
      GameTooltip:AddLine("Click: point the arrow there now.", 0.4, 0.8, 1, true)
    end
    GameTooltip:Show()
  end)
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  rowPool[index] = row
  return row
end

local function refresh()
  if not panel or not panel:IsShown() then return end
  local whole = planText()
  local lines, shares = Plan.lines, Plan.shares
  if not lines or #lines == 0 or table.concat(lines, "\n") ~= whole then lines, shares = { whole }, {} end

  -- Lines that can be clicked get a row each; the text between them is one block.
  local used, y = 0, -4
  local function put(textValue, share)
    used = used + 1
    local row = planRow(used)
    row.share = share
    row.text:SetText(textValue)
    local height = (row.text:GetStringHeight() or 14) + LINE
    row:SetHeight(height)
    row:EnableMouse(share ~= nil)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 0, y)
    row:Show()
    y = y - height
  end
  local pending = {}
  for index = 1, #lines do
    if shares[index] then
      if #pending > 0 then
        put(table.concat(pending, "\n"))
        pending = {}
      end
      put(lines[index], shares[index])
    else
      pending[#pending + 1] = lines[index]
    end
  end
  if #pending > 0 then put(table.concat(pending, "\n")) end
  for index = used + 1, #rowPool do rowPool[index]:Hide() end
  window.SetContentHeight(-y + 12)
end
Plan.Choose = choose

local function create()
  window = ns.UI.Window("LevelPilotPlan", "the plan", WIDTH, 620)
  panel = window.panel
  panel:SetPoint("CENTER", UIParent, "CENTER", -40, 20)

  local elapsedTotal = 0
  panel:SetScript("OnShow", function() ns.Safe(refresh) end)
  panel:SetScript("OnUpdate", function(_, elapsed)
    elapsedTotal = elapsedTotal + elapsed
    if elapsedTotal >= 2 then
      elapsedTotal = 0
      ns.Safe(refresh)
    end
  end)
end

function Plan.Toggle()
  if not panel then create() end
  panel:SetShown(not panel:IsShown())
  if panel:IsShown() then
    window.ToTop()
    ns.Safe(refresh)
  end
end
