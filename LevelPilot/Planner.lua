-- LevelPilot: Planner
-- Turns the quest log and the quests on offer into steps, scores them by distance and kind, and
-- picks the one to do now. With the kill-quest preference on, kill quests count as closer than
-- they are, so they come first.

local ADDON, ns = ...

local Planner = {}
ns.Planner = Planner

local Data, Quests, Zones = ns.Data, ns.Quests, ns.Zones
local isEmpty = Data.IsEmpty

Planner.steps = {}    -- every step, unordered
Planner.ranked = {}   -- the same steps, best first
Planner.current = nil -- the step on show
Planner.noPosition = false

local ARRIVE_SPREAD = 25   -- yards: "you are at the mobs"
local ARRIVE_SINGLE = 8    -- yards: "you are at the NPC"
local DWELL = 12           -- seconds at a cleared spot before the arrow moves on
local REVISIT = 150        -- seconds before a cleared spot is suggested again
local HUB_RANGE = 120      -- yards: pick-ups and hand-ins this close come first
local FAR = 50000          -- score of a step on another continent
local PIN_AREA = 600       -- yards around a pinned quest that count as "the same area"
local UNKNOWN = 1000000    -- score of a step with no known place

local visited = setmetatable({}, { __mode = "k" }) -- point -> time it may be suggested again
local arrived = setmetatable({}, { __mode = "k" }) -- point -> time the player got there
local fallbackCache = {}                           -- questId -> points of its triggers and extras

--------------------------------------------------------------------------------
-- Building steps
--------------------------------------------------------------------------------

local reported = {}

--- Run `fn` so that one bad quest can't stop the guide; say what went wrong, once.
local function safe(fn, ...)
  local ok, result = pcall(fn, ...)
  if ok then return result end
  result = tostring(result)
  if not reported[result] then
    reported[result] = true
    ns.Print("|cffff5555error|r (please report): " .. result)
  end
  return nil
end

local function appendAll(out, points)
  for i = 1, #points do out[#out + 1] = points[i] end
end

local function contains(text, name)
  return type(name) == "string" and name ~= "" and text:find(name, 1, true) ~= nil
end

--- Places a quest names without tying them to one objective: its end trigger and extras.
local function fallbackPoints(questId)
  local points = fallbackCache[questId]
  if points then return points end
  points = {}
  local Quest = Data.Quest

  local trigger = Quest.triggerEnd(questId)
  if type(trigger) == "table" then appendAll(points, Data.SpawnListPoints(trigger[2])) end

  local extras = Quest.extraObjectives(questId)
  if type(extras) == "table" then
    for _, extra in ipairs(extras) do
      if type(extra) == "table" then
        if type(extra[1]) == "table" then appendAll(points, Data.SpawnListPoints(extra[1])) end
        if type(extra[5]) == "table" then
          for _, reference in ipairs(extra[5]) do
            local kind, id = reference[1], reference[2]
            if kind == "monster" then
              appendAll(points, Data.NpcPoints(id))
            elseif kind == "object" then
              appendAll(points, Data.ObjectPoints(id))
            elseif kind == "item" then
              appendAll(points, Data.ItemSources(id).points)
            end
          end
        end
      end
    end
  end

  fallbackCache[questId] = points
  return points
end

--- The quest's database objectives as lists the log's objectives are matched against.
local function databaseObjectives(questId)
  local creatures, objects, items = {}, {}, {}
  local objectives = Data.Quest.objectives(questId)
  if type(objectives) ~= "table" then return creatures, objects, items end

  if type(objectives[1]) == "table" then
    for _, objective in ipairs(objectives[1]) do
      local npcId = objective[1]
      creatures[#creatures + 1] = { ids = { npcId }, name = Data.Npc.name(npcId), label = objective[2] }
    end
  end
  if type(objectives[5]) == "table" then
    for _, objective in ipairs(objectives[5]) do
      if type(objective[1]) == "table" then
        creatures[#creatures + 1] = {
          ids = objective[1], name = Data.Npc.name(objective[2] or objective[1][1]), label = objective[3],
        }
      end
    end
  end
  if type(objectives[2]) == "table" then
    for _, objective in ipairs(objectives[2]) do
      objects[#objects + 1] = { id = objective[1], name = Data.Object.name(objective[1]), label = objective[2] }
    end
  end
  if type(objectives[3]) == "table" then
    for _, objective in ipairs(objectives[3]) do
      items[#items + 1] = { id = objective[1], name = Data.Item.name(objective[1]), label = objective[2] }
    end
  end
  return creatures, objects, items
end

--- Take the entry the objective text names, else the first one not taken yet.
local function match(entries, text)
  for _, entry in ipairs(entries) do
    if not entry.used and (contains(text, entry.label) or contains(text, entry.name)) then
      entry.used = true
      return entry
    end
  end
  for _, entry in ipairs(entries) do
    if not entry.used then
      entry.used = true
      return entry
    end
  end
  return nil
end

local function newStep(quest, kind, key)
  return {
    key = key, kind = kind, questId = quest.id, title = quest.title, level = quest.level,
    points = {}, group = quest.isGroup,
  }
end

local function objectiveSteps(quest, steps)
  local creatures, objects, items = databaseObjectives(quest.id)

  for index, objective in ipairs(quest.objectives) do
    if objective and not objective.finished then
      local text = objective.text or ""
      local kind = objective.type
      local step

      if kind == "monster" then
        local entry = match(creatures, text)
        if entry then
          step = newStep(quest, "kill", "o:" .. quest.id .. ":" .. index)
          for _, npcId in ipairs(entry.ids) do appendAll(step.points, Data.NpcPoints(npcId)) end
          step.targetName = Data.Npc.name(entry.ids[1]) or entry.name
          step.headline = "Kill " .. (entry.name or entry.label or "the quest mobs")
          step.sub = text
        end
      elseif kind == "item" then
        local entry = match(items, text)
        if entry then
          local sources = Data.ItemSources(entry.id)
          local itemName = entry.name or entry.label or "the quest item"
          if sources.kind == "loot" then
            step = newStep(quest, "loot", "o:" .. quest.id .. ":" .. index)
            local npcName = sources.npcId and Data.Npc.name(sources.npcId)
            step.targetName = npcName
            step.headline = "Collect " .. itemName
            step.sub = (npcName and ("Kill " .. npcName .. " for it  -  ") or "") .. text
          elseif sources.kind == "vendor" then
            step = newStep(quest, "vendor", "o:" .. quest.id .. ":" .. index)
            local npcName = sources.npcId and Data.Npc.name(sources.npcId)
            step.targetName = npcName
            step.headline = "Buy " .. itemName
            step.sub = (npcName and ("Sold by " .. npcName .. "  -  ") or "") .. text
          else
            step = newStep(quest, "object", "o:" .. quest.id .. ":" .. index)
            local objectName = sources.objectId and Data.Object.name(sources.objectId)
            step.headline = "Collect " .. itemName
            step.sub = (objectName and ("Found in " .. objectName .. "  -  ") or "") .. text
          end
          appendAll(step.points, sources.points)
        end
      elseif kind == "object" then
        local entry = match(objects, text)
        if entry then
          step = newStep(quest, "object", "o:" .. quest.id .. ":" .. index)
          appendAll(step.points, Data.ObjectPoints(entry.id))
          step.headline = "Find " .. (entry.name or entry.label or "the quest object")
          step.sub = text
        end
      elseif kind == "reputation" or kind == "progressbar" then
        kind = nil -- nowhere to go for these
      end

      if kind and not step then
        step = newStep(quest, "event", "o:" .. quest.id .. ":" .. index)
        step.headline = text ~= "" and text or quest.title
        step.sub = "Quest objective"
      end
      if step then
        if #step.points == 0 then appendAll(step.points, fallbackPoints(quest.id)) end
        step.spread = #step.points > 1 and step.kind ~= "vendor"
        steps[#steps + 1] = step
      end
    end
  end
end

local function turnInStep(quest, steps)
  local step = newStep(quest, "turnin", "t:" .. quest.id)
  local points, name = Data.FinisherPoints(quest.id)
  step.points = points
  step.targetName = name
  step.headline = "Turn in: " .. quest.title
  step.sub = name and ("Talk to " .. name) or "Hand the quest in"
  steps[#steps + 1] = step
end

local KIND_NOTE = { kill = "Kill quest", loot = "Kill and loot quest" }

local function acceptStep(entry, steps)
  if not entry.points then entry.points, entry.giver = Data.StarterPoints(entry.id) end
  local points, name = entry.points, entry.giver
  if #points == 0 then return end
  -- A quest giver in the other faction's land is only offered once the player is standing there.
  local here = (C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")) or (Zones.state and Zones.state.map)
  local reachable = points
  for _, point in ipairs(points) do
    if point.map ~= here and Zones.EnemyLand(point.map) then
      reachable = {}
      for _, other in ipairs(points) do
        if other.map == here or not Zones.EnemyLand(other.map) then reachable[#reachable + 1] = other end
      end
      break
    end
  end
  if #reachable == 0 then return end
  points = reachable
  if entry.dungeon and not Quests.wantedFar then
    -- A dungeon quest for later in the plan: worth picking up when its giver is in this zone, not a trip.
    local near = false
    for _, point in ipairs(points) do
      if point.map == here and not point.dungeon then near = true break end
    end
    if not near then return end
  end
  local step = {
    key = "a:" .. entry.id, kind = "accept", questId = entry.id, title = entry.name,
    level = entry.level, questKind = entry.kind, points = points, targetName = name,
  }
  step.headline = "Accept: " .. entry.name
  -- How many quests follow on from this one.
  local chain, nextId, seen = 0, entry.nextInChain, {}
  while nextId and nextId ~= 0 and not seen[nextId] and chain < 8 do
    seen[nextId] = true
    chain = chain + 1
    local ok, following = pcall(Data.Quest.nextQuestInChain, nextId)
    nextId = ok and type(following) == "number" and following or nil
  end
  step.chain = chain
  step.sub = (name and ("Talk to " .. name) or "Pick the quest up")
    .. (entry.dungeon and "  -  Dungeon quest, for the run in your plan"
      or entry.class and "  -  Class quest"
      or chain >= 2 and ("  -  Starts a chain of %d quests"):format(chain + 1)
      or KIND_NOTE[entry.kind] and ("  -  " .. KIND_NOTE[entry.kind]) or "")
  steps[#steps + 1] = step
end

--- Read the quest log and the quests on offer again, and replace the step list.
function Planner.Rebuild()
  local log, active = Quests.ReadLog()
  local steps = {}
  local ignored = ns.char.ignored

  for _, quest in ipairs(log) do
    if not ignored[quest.id] and not quest.failed then
      quest.isGroup = (quest.group or 0) > 1 or Quests.IsGroupTag(quest.id)
      local allDone = true
      for _, objective in ipairs(quest.objectives) do
        if objective and not objective.finished then allDone = false break end
      end
      if quest.complete or allDone then
        safe(turnInStep, quest, steps)
      else
        safe(objectiveSteps, quest, steps)
      end
    end
  end

  -- A dungeon chosen by hand: its quests may be picked up wherever their givers are.
  safe(ns.Plan.Chosen)
  Planner.logCount = #log
  Planner.logFull = not Quests.HasRoom(#log)
  if not Planner.logFull then
    local available = safe(Quests.Available, active)
    if available then
      for _, entry in ipairs(available) do safe(acceptStep, entry, steps) end
    end
  end

  -- Where the character stands in this zone, and where to go next.
  safe(Zones.Update, steps)
  Planner.steps = steps
  if ns.db.planSteer then safe(ns.Plan.Steer) end
  local state = Zones.state
  -- A dungeon is the best thing to do right now: lead to its door.
  local goal = state and state.dungeonGoal
  if Planner.headingDungeon then
    -- Chosen by hand, or accepted from a friend's suggestion: lead to its door until inside.
    local inside = IsInInstance and IsInInstance()
    if inside then
      Planner.headingDungeon = nil
    else
      goal = { dungeon = Planner.headingDungeon, point = ns.Plan.Entrance(Planner.headingDungeon), chosen = true }
    end
  end
  if goal and goal.point and (goal.chosen or (ns.Plan.dungeonSnoozed or 0) < GetTime()) then
    steps[#steps + 1] = {
      key = "dungeon:" .. goal.dungeon, kind = "dungeon", points = { goal.point }, title = goal.dungeon,
      headline = "Go to " .. goal.dungeon,
      sub = goal.chosen and "You chose to go here" or "Best XP for your group right now: run it together",
    }
  end
  -- The plan says move to another zone, and nothing on the list leads there yet: lead there.
  if Planner.heading and state and state.map == Planner.heading then Planner.heading = nil end -- arrived
  local target = Planner.heading or (state and state.moveOn and state.recommended)
  if target and state and target ~= state.map and (Planner.heading or (Planner.travelSnoozed or 0) < GetTime()) then
    local leads = false
    for _, step in ipairs(steps) do
      for _, point in ipairs(step.points or {}) do
        if point.map == target then leads = true break end
      end
      if leads then break end
    end
    local anchor = not leads and ns.Plan.Anchor(target) or nil
    if anchor then
      steps[#steps + 1] = {
        key = "zone:" .. target, kind = "travel", points = { anchor }, title = Zones.Name(target),
        headline = "Go to " .. Zones.Name(target),
        sub = Planner.heading and "You chose to move here" or "Next in the plan: this is where the quests are now",
      }
    end
  end
  if #steps == 0 and state and state.map and not state.grind then
    -- No quest and no dungeon to send the player to: killing mobs is what is left.
    steps[#steps + 1] = {
      key = "grind", kind = "grind", points = {}, title = Zones.Name(state.map),
      headline = "Kill mobs around your level",
      sub = "No quests left for you nearby. Open the plan for where to go next.",
    }
  end
  if state and state.grind then
    steps[#steps + 1] = {
      key = "grind", kind = "grind", points = {}, title = Zones.Name(state.map),
      headline = "Kill mobs here to level " .. state.grind,
      sub = "More quests open in this zone at level " .. state.grind,
    }
  end

  safe(ns.Town.AddSteps, steps)

  Planner.steps = steps
  Planner.log = log
  Planner.Tick()
  safe(ns.Party.Ask)
  safe(ns.Party.Want)
  safe(ns.Party.SendOpen)
  safe(Zones.Cleanup, log, steps)
end

--------------------------------------------------------------------------------
-- Scoring
--------------------------------------------------------------------------------

local STUCK_AFTER = 480 -- seconds on one objective without progress before offering a way out

local groupSize = 1 -- set each tick

local function soloWeight(step)
  if step.kind == "errand" then return step.urgency or 0.5 end
  if step.kind == "dungeon" then return Planner.headingDungeon and 0.02 or 0.1 end -- ahead of far quests, behind what is right here
  if step.kind == "travel" then return Planner.heading and 0.02 or 0.3 end  -- after what is close by, before wandering
  local priority = ns.db.killPriority or 1
  local kind = step.kind
  if kind == "kill" then
    return priority == 3 and 0.2 or priority == 2 and 0.4 or 1
  elseif kind == "loot" then
    return priority == 3 and 0.35 or priority == 2 and 0.55 or 1
  elseif kind == "accept" then
    if priority == 1 then return 1 end
    return step.questKind == "kill" and 0.7 or step.questKind == "loot" and 0.85 or 1.1
  elseif kind == "turnin" then
    return 0.8
  elseif kind == "vendor" then
    return 1.2
  elseif kind == "event" then
    return 1.1
  end
  return 1
end

--- Find the step's nearest point on this continent that wasn't just cleared.
--- The step's weight, with what a group does to it: kill quests go faster together, quests
--- for dropped items go slower because everyone needs their own.
local function weight(step)
  local value = soloWeight(step)
  if groupSize > 1 then
    local kind = step.kind
    if kind == "accept" then kind = step.questKind end
    if kind == "kill" or kind == "loot" then
      value = value * (ns.Party.Effect(kind, groupSize))
    end
  end
  return value
end

local function nearest(step, continent, px, py, now)
  local best, bestDistance, anyHere, skipped = nil, nil, false, false
  local points = step.points
  for i = 1, #points do
    local point = points[i]
    if point.c == continent then
      anyHere = true
      local untilTime = visited[point]
      if untilTime and untilTime > now then
        skipped = true
      else
        local dx, dy = point.x - px, point.y - py
        local distance = dx * dx + dy * dy
        if not bestDistance or distance < bestDistance then best, bestDistance = point, distance end
      end
    end
  end
  if not best and skipped then
    -- Everything here was cleared a moment ago: start the round again.
    for i = 1, #points do visited[points[i]] = nil end
    return nearest(step, continent, px, py, now)
  end
  return best, bestDistance and math.sqrt(bestDistance) or nil, anyHere
end

local function score(step, continent, px, py, now, level, solo)
  local point, distance = nearest(step, continent, px, py, now)
  step.point, step.distance = point, distance
  step.offContinent = false
  step.via, step.travelPoint = nil, nil

  local zoneState = Zones.state
  if not point then
    step.point = step.points[1] -- somewhere to name, on another continent
    step.offContinent = step.point ~= nil
    step.score = step.point and (FAR * weight(step)) or (UNKNOWN + weight(step))
    if step.kind == "errand" then step.point, step.offContinent, step.score = nil, false, UNKNOWN + 2 end
    if step.offContinent then
      -- Across the sea: lead to the boat or zeppelin that goes there.
      local leg, walk = ns.Travel.Crossing(continent, px, py, step.point)
      if leg then step.via, step.travelPoint, step.distance = leg, leg.from, walk end
    end
    if step.kind == "grind" then step.score = 3000 end
    if step.point and step.kind == "accept" and zoneState and zoneState.recommended == step.point.map then
      step.score = 1200 * weight(step) -- the zone to move to: ahead of wandering elsewhere
    end
    return
  end

  local value = distance * weight(step)
  -- The player chose to move zones: what lies elsewhere waits, apart from town errands.
  if step.kind ~= "errand" then
    if Planner.heading and point.map ~= Planner.heading then value = value + 100000 end
    if Planner.headingDungeon and step.key ~= "dungeon:" .. Planner.headingDungeon then value = value + 100000 end
  end
  if step.kind == "errand" then
    ns.Town.Describe(step)
    -- A trainer is only worth it when one is on the way.
    step.score = (step.maxRange and distance > step.maxRange) and (UNKNOWN + 1) or value
    return
  end
  if step.kind == "accept" and zoneState and zoneState.map and point.map ~= zoneState.map then
    if zoneState.recommended == point.map then
      value = value * 0.5       -- the zone to move to: its quests first
    elseif distance > 400 then
      value = value + 1500      -- some other zone: no wandering off for one quest
    end
  end
  if (step.kind == "accept" or step.kind == "turnin") and distance < HUB_RANGE then value = value * 0.4 end
  if step.kind == "accept" and (step.chain or 0) >= 2 then value = value * 0.9 end -- a chain is worth starting
  if point.dungeon then value = value + 8000 end
  if step.group and solo and not ns.db.groupQuests then value = value + 4000 end
  if step.kind ~= "turnin" and step.kind ~= "accept" then
    local over = (step.level or 0) - level - 2
    if over > 0 then value = value + over * 500 end
  end
  step.score = value * ns.Party.Factor(step)
end

local function better(a, b)
  if a.score ~= b.score then return a.score < b.score end
  return a.key < b.key
end

--- Mark the spot the player is standing at, and its neighbours, as cleared for a while.
local function clearSpot(step, spot, now)
  local points = step.points
  for i = 1, #points do
    local point = points[i]
    if point.c == spot.c then
      local dx, dy = point.x - spot.x, point.y - spot.y
      if dx * dx + dy * dy < 35 * 35 then visited[point] = now + REVISIT end
    end
  end
  arrived[spot] = nil
end

--- Score every step from where the player stands and choose the one to show.
function Planner.Tick()
  local px, py, _, continent = UnitPosition("player")
  if not px then
    Planner.noPosition = true
    return
  end
  Planner.noPosition = false

  -- Dead or on a flight path: that comes before any quest.
  local override = ns.Guide.Override(px, py)
  if override then
    local changedTo = override.key ~= (Planner.current and Planner.current.key)
    Planner.current = override
    if changedTo then ns.UI.OnStepChanged(override) end
    return
  end

  local now = GetTime()
  local level = UnitLevel("player") or 1
  local solo = not (IsInGroup and IsInGroup())
  groupSize = ns.Party.Size()
  local steps, ranked = Planner.steps, Planner.ranked

  for i = #ranked, 1, -1 do ranked[i] = nil end
  for i = 1, #steps do
    steps[i].follow = nil
    steps[i].pinned = nil
    score(steps[i], continent, px, py, now, level, solo)
    ranked[i] = steps[i]
  end
  -- A dungeon chosen by hand: pick up its quests first, nearest first, then go to the door.
  local run = Planner.headingDungeon
  if run then
    local wantedFor = ns.Plan.chosenQuests or {}
    local door, pickups, names = nil, 0, {}
    for i = 1, #ranked do
      local step = ranked[i]
      if step.key == "dungeon:" .. run then
        door = step
      elseif step.kind == "accept" and wantedFor[step.questId] and step.point and step.distance and not step.offContinent
        and not step.point.dungeon then -- one given inside is picked up in there
        step.score = step.distance * 0.01
        step.forRun = run
        pickups = pickups + 1
        if #names < 5 then names[#names + 1] = step.title end
      end
    end
    if door then
      if pickups > 0 then
        door.score = door.score + 20000
        door.sub = ("After picking up %d quest%s for it"):format(pickups, pickups == 1 and "" or "s")
        if not ns.Plan.chosenTold then
          ns.Plan.chosenTold = true
          ns.Print(("%s: %d quest%s to pick up first (%s). The arrow takes you to them, then to the entrance. "
            .. "Click the X on the guide to leave one out."):format(run, pickups, pickups == 1 and "" or "s",
            table.concat(names, ", ")))
        end
      else
        door.sub = "You chose to go here"
      end
    end
  end

  -- Hand-ins: several at one place are worth the trip together; a single far one waits while
  -- there is still work close by.
  local workNear = false
  for i = 1, #ranked do
    local step = ranked[i]
    local kind = step.kind
    if (kind == "kill" or kind == "loot" or kind == "object" or kind == "event") and step.distance
      and step.distance < 400 and not step.offContinent then
      workNear = true
      break
    end
  end
  for i = 1, #ranked do
    local step = ranked[i]
    local point = step.point
    if step.kind == "turnin" and point and step.distance and not step.offContinent then
      local together = 1
      for j = 1, #ranked do
        local other = ranked[j]
        local spot = other.point
        if other ~= step and other.kind == "turnin" and spot and spot.c == point.c
          and (spot.x - point.x) ^ 2 + (spot.y - point.y) ^ 2 < 150 * 150 then
          together = together + 1
        end
      end
      step.baseSub = step.baseSub or step.sub or ""
      if together > 1 then
        step.score = step.score / (1 + 0.3 * (together - 1))
        step.sub = ("%s  -  %d quests to hand in there"):format(step.baseSub, together)
      else
        step.sub = step.baseSub
        if workNear and step.distance > 700 then step.score = step.score + 500 end
      end
    end
  end
  -- A quest the player pinned: its steps come first, then what is around it. What is far
  -- away, hand-ins included, waits until the pin is released.
  local pin = ns.char.focus
  if pin then
    local any, work = false, false
    for i = 1, #ranked do
      local step = ranked[i]
      if step.questId == pin.id and step.kind ~= "errand" then
        any = true
        if step.kind ~= "turnin" then work = true end
      end
    end
    if work then pin.work = true end
    if any and not (pin.work and not work) then
      local first
      for i = 1, #ranked do
        local step = ranked[i]
        if step.questId == pin.id and step.kind ~= "errand" then
          step.pinned = true
          step.score = step.score / UNKNOWN - 2 -- ahead of everything, in their own order
          if not first or step.score < first.score then first = step end
        end
      end
      local spot = first and not first.offContinent and first.point
      if spot then
        for i = 1, #ranked do
          local step = ranked[i]
          local point = step.point
          if not step.pinned and step.kind ~= "errand" then
            if not point or step.offContinent or point.c ~= spot.c
              or (point.x - spot.x) ^ 2 + (point.y - spot.y) ^ 2 > PIN_AREA * PIN_AREA then
              step.score = step.score + 50000
            end
          end
        end
      end
    elseif now - (pin.since or 0) > 3 then
      -- Its work is done, or the quest is gone: back to the usual order.
      ns.char.focus = nil
      ns.Print(any and ("\"%s\" is done. The pin is released: back to the usual order."):format(pin.title or "Your quest")
        or ("\"%s\" is finished. The pin is released."):format(pin.title or "That quest"))
    end
  end
  table.sort(ranked, better)

  -- Stay on the current step unless another one is clearly better: no flip-flopping.
  local best = ranked[1]
  local previousKey = Planner.current and Planner.current.key
  local previous
  if previousKey then
    for i = 1, #steps do
      if steps[i].key == previousKey then previous = steps[i] break end
    end
  end
  local chosen = best
  if previous and best and previous ~= best and previous.point and not previous.offContinent then
    local fighting = UnitAffectingCombat("player") and (previous.kind == "kill" or previous.kind == "loot")
    if fighting or best.score > previous.score * 0.8 - 15 then chosen = previous end
    if best.pinned and not previous.pinned and not fighting then chosen = best end
  end

  -- Group plan: be on the same quest as the player who leads it, when this character has a step
  -- for that quest. Selling, repairing and the like still come first.
  local target, leader = ns.Party.Target()
  if target and not (chosen and (chosen.kind == "errand" or chosen.pinned)) then
    local same, any
    local accepting = target.kind == "a"
    for i = 1, #ranked do
      local step = ranked[i]
      if step.questId == target.id and step.point then
        any = any or step
        if (step.kind == "accept") == accepting then same = step break end
      end
    end
    local follow = same or any
    if follow then
      follow.follow = leader
      chosen = follow
    end
  end

  -- Arriving: at mobs, stay a moment and then lead on to the next spawn.
  if chosen then
    chosen.here = false
    local point, distance = chosen.point, chosen.distance
    if point and distance then
      if chosen.spread then
        if distance < ARRIVE_SPREAD then
          chosen.here = true
          arrived[point] = arrived[point] or now
          if now - arrived[point] > DWELL and not UnitAffectingCombat("player") then
            clearSpot(chosen, point, now)
            score(chosen, continent, px, py, now, level, solo)
            chosen.here = false
          end
        end
      elseif distance < ARRIVE_SINGLE then
        chosen.here = true
      end
    end
  end

  -- Stuck: the same objective for a long time with no progress. Offer the way out.
  if chosen then
    local track = Planner.track
    if not track or track.key ~= chosen.key or track.sub ~= chosen.sub then
      track = { key = chosen.key, sub = chosen.sub, since = now }
      Planner.track = track
    end
    local kind = chosen.kind
    local slow = kind == "kill" or kind == "loot" or kind == "object" or kind == "event"
    chosen.stuck = slow and (now - track.since) > STUCK_AFTER
    if chosen.stuck and not track.told then
      track.told = true
      ns.UI.Announce("Taking a while?", "Click the red X on the guide to do another quest first.")
    end
  end

  local changed = (chosen and chosen.key) ~= previousKey
  Planner.current = chosen
  ns.Party.SendTarget(chosen)
  ns.Party.Want()
  if changed then ns.UI.OnStepChanged(chosen) end
end

--- Set or clear the zone the player chose to move to with the button on the guide.
---@param target number|string|nil A zone's map number, a dungeon's name, or nil to stay.
function Planner.Head(target)
  Planner.heading = type(target) == "number" and target or nil
  Planner.headingDungeon = type(target) == "string" and target or nil
  Planner.travelSnoozed = nil
  ns.RequestRebuild()
end

--- Where the player chose to go, as a name, or nil.
function Planner.HeadingName()
  if Planner.headingDungeon then return Planner.headingDungeon end
  return Planner.heading and Zones.Name(Planner.heading) or nil
end

--- Pin a quest: the arrow stays on it until its work is done. Nil releases the pin.
function Planner.Pin(questId, title)
  local pin = ns.char.focus
  if not questId then
    if pin then ns.Print(("\"%s\" released. Back to the usual order."):format(pin.title or "Your quest")) end
    ns.char.focus = nil
  else
    ns.char.ignored[questId] = nil -- a skipped quest picked by hand counts again
    ns.char.focus = { id = questId, title = title, since = GetTime() }
    ns.Print(("pinned \"%s\". The arrow stays on it until its work is done; /lp unpin releases it."):format(
      title or "that quest"))
  end
  ns.RequestRebuild()
end

--- The pinned quest's number, or nil.
function Planner.Pinned()
  local pin = ns.char.focus
  return pin and pin.id or nil, pin and pin.title or nil
end

--- The quests that can be pinned: those in the log, nearest first, then a few to pick up.
---@return table list { { questId, title, kind, distance, inLog }, ... }
function Planner.Choices(limit)
  local log, offers, seen = {}, {}, {}
  for i = 1, #Planner.ranked do
    local step = Planner.ranked[i]
    local kind = step.kind
    if step.questId and not seen[step.questId] and kind ~= "errand" and kind ~= "travel" and kind ~= "dungeon"
      and kind ~= "grind" then
      seen[step.questId] = true
      local choice = { questId = step.questId, title = step.title or step.headline, kind = kind, level = step.level,
        distance = (not step.offContinent) and step.distance or nil, inLog = kind ~= "accept", pinned = step.pinned }
      if choice.inLog then log[#log + 1] = choice elseif #offers < 5 and choice.distance then offers[#offers + 1] = choice end
    end
  end
  table.sort(log, function(a, b)
    if (a.distance or 1e9) ~= (b.distance or 1e9) then return (a.distance or 1e9) < (b.distance or 1e9) end
    return a.questId < b.questId
  end)
  for _, choice in ipairs(offers) do log[#log + 1] = choice end
  for i = #log, (limit or 18) + 1, -1 do log[i] = nil end
  return log
end

local SAME_AREA = 160 -- yards: close enough to do in the same go

--- Other things to do right where the current step is: the rest of what this spot offers.
---@return table steps Up to `count` steps, nearest first.
function Planner.Nearby(count)
  local list = {}
  local current = Planner.current
  local spot = current and current.point
  if not spot or current.offContinent or (count or 0) <= 0 then return list end
  local seen = { [current.key] = true }
  for i = 1, #Planner.ranked do
    local step = Planner.ranked[i]
    local point = step.point
    if not seen[step.key] and point and not step.offContinent and step.kind ~= "errand" and step.kind ~= "travel"
      and step.kind ~= "dungeon" and step.kind ~= "grind" and point.c == spot.c and step.score < UNKNOWN then
      local apart = math.sqrt((point.x - spot.x) ^ 2 + (point.y - spot.y) ^ 2)
      if apart <= SAME_AREA then
        seen[step.key] = true
        list[#list + 1] = step
        step.apart = apart
      end
    end
  end
  table.sort(list, function(a, b)
    if a.apart ~= b.apart then return a.apart < b.apart end
    return a.key < b.key
  end)
  for i = #list, count + 1, -1 do list[i] = nil end
  return list
end

--- The steps after the current one, best first.
---@return table steps Up to `count` steps.
function Planner.Upcoming(count, without)
  local list = {}
  local current = Planner.current
  local seenQuest = {}
  for i = 1, #Planner.ranked do
    local step = Planner.ranked[i]
    -- One line per quest and kind keeps the list from filling with one quest's objectives.
    local id = step.kind .. ":" .. tostring(step.questId)
    if step ~= current and not seenQuest[id] and step.score < UNKNOWN and not (without and without[step.key]) then
      seenQuest[id] = true
      list[#list + 1] = step
      if #list >= count then break end
    end
  end
  return list
end
