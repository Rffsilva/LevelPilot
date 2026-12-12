-- LevelPilot: Advisor
-- The bigger picture, in one window: where the character stands in this zone, which zones suit
-- its level next, what to pick up, and which old quests to clear out of the log.
-- /lp zones, the map button on the guide frame, or a click on the advice line.

local ADDON, ns = ...

local Advisor = {}
ns.Advisor = Advisor

local Zones, Planner = ns.Zones, ns.Planner

local WIDTH = 440
local MAX_ROWS = 8
local MAX_PICKUPS = 8
local CONFIRM_SECONDS = 4

local DUNGEONS = ns.Plan.DUNGEONS

local panel, window, summary, cleanupHeader
local rows = {}
local confirming, confirmUntil -- quest id waiting for its second click, and until when

local function gold(text) return "|cffffd100" .. text .. "|r" end
local function grey(text) return "|cff8c8c8c" .. text .. "|r" end

local function distanceText(zone)
  if zone.far then return "another continent" end
  if not zone.nearest then return "" end
  if zone.nearest >= 1000 then return ("%.1fk yd away"):format(zone.nearest / 1000) end
  return ("%d yd away"):format(zone.nearest)
end

local KIND_NOTE = { kill = "kill", loot = "kill and loot" }

--- Build the text of the top part of the window.
local function summaryText()
  local state = Zones.state
  if not ns.ready then return ns.status end
  if not state then return "No position yet. Step outside and this fills in." end

  local lines = {}
  local function add(line) lines[#lines + 1] = line end

  local completed = Zones.CompletedCount()
  add(("Level %d"):format(state.level)
    .. (completed and ("   -   %d quests completed on this character"):format(completed) or ""))
  local pace = ns.Guide.Pace()
  if pace then
    local line = ("%d%% through the level, %s XP to go"):format(pace.percent, ns.Guide.Number(pace.toLevel))
    if pace.perHour then
      line = line .. ("   -   %s XP an hour, about %s to level %d"):format(
        ns.Guide.Number(pace.perHour),
        pace.minutes >= 90 and ("%.1f hours"):format(pace.minutes / 60) or ("%d min"):format(math.max(1, pace.minutes)),
        state.level + 1)
    end
    add(grey(line))
  end
  add(" ")

  add(gold("WHERE YOU ARE"))
  local zone = state.zone
  if zone and state.map then
    add(("%s  %s   -   %d of %d quests done"):format(
      Zones.Name(state.map), grey("levels " .. Zones.RangeText(zone)), zone.done, zone.total))
    add(("%d to pick up, %d in progress, %d of those near your level"):format(zone.avail, state.work, state.goodLeft))
  end
  add((state.moveOn and "|cffffb84d" or "|cff9fd3ff") .. (state.verdict or "") .. "|r")
  add(" ")

  add(gold("WHERE TO GO NEXT") .. grey("   best for level " .. state.level .. " first"))
  if #state.best == 0 then
    add(grey("No other zone has enough quests for you right now."))
  end
  for index = 1, math.min(#state.best, 4) do
    local target = state.best[index]
    local worth = ""
    -- Only when the database knows the reward of nearly every quest there; a part total misleads.
    if (target.xp or 0) > 0 and (target.xpKnown or 0) >= target.good * 0.8 then
      -- Quest rewards only; kills on the way add more.
      worth = (", about %s XP"):format(ns.Guide.Number(target.xp))
    end
    add(("%d.  %s  %s   -   %d quests near your level%s  %s"):format(
      index, Zones.Name(target.map), grey("levels " .. Zones.RangeText(target)), target.good, worth,
      grey(distanceText(target))))
  end
  add(" ")

  -- What to pick up: here while there is work here, else in the zone to move to.
  local map = state.recommended or state.map
  if state.moveOn and state.left > 0 then map = state.map end
  add(gold("QUESTS TO PICK UP") .. grey("   in " .. (map and Zones.Name(map) or "this area")))
  local shown = 0
  for _, step in ipairs(Planner.ranked) do
    if step.kind == "accept" and step.point and step.point.map == map then
      shown = shown + 1
      local note = KIND_NOTE[step.questKind]
      local xp = ns.Data.XP(step.questId)
      add(("%s %s  %s%s%s"):format(
        grey(("[%d]"):format(step.level or 0)), step.title or "?",
        grey("from " .. (step.targetName or "?")), note and ("  |cffff7766" .. note .. "|r") or "",
        xp and grey(("  %s XP"):format(ns.Guide.Number(xp))) or ""))
      if shown >= MAX_PICKUPS then break end
    end
  end
  if shown == 0 then add(grey("Nothing to pick up there right now.")) end
  if Planner.logFull then add("|cffff7766Your quest log is full: clean it up below first.|r") end

  -- Dungeons that fit the level, and rares worth the detour.
  local fitting = {}
  for _, dungeon in ipairs(DUNGEONS) do
    if state.level >= dungeon[2] and state.level <= dungeon[3]
      and (not dungeon[4] or dungeon[4] == ns.Data.factionLetter)
      and (not dungeon[5] or dungeon[5] == ns.Data.factionLetter) then
      fitting[#fitting + 1] = ("%s %s"):format(dungeon[1], grey(("(%d-%d)"):format(dungeon[2], dungeon[3])))
    end
  end
  if #fitting > 0 then
    add(" ")
    add(gold("DUNGEONS FOR YOUR LEVEL") .. grey("   needs a group of five"))
    add(table.concat(fitting, ",  "))
  end

  local party = ns.Party.Summary()
  if #party > 0 then
    add(" ")
    add(gold("YOUR PARTY"))
    for _, line in ipairs(party) do add(line) end
  end

  local px, py = UnitPosition("player")
  local rares = ns.Rares.Nearby(state.map, px, py, state.level, 3)
  if #rares > 0 then
    add(" ")
    add(gold("RARE MOBS IN THIS ZONE") .. grey("   good gear if you find one"))
    for _, rare in ipairs(rares) do
      add(("%s %s%s  %s"):format(grey(("[%d]"):format(rare.level)), rare.name,
        rare.elite and "  |cffff7766elite|r" or "",
        grey(("%s %s, at %.0f, %.0f"):format(ns.Guide.Distance(rare.distance),
          ns.Guide.Compass(rare.point, px, py), rare.point.mx, rare.point.my))))
    end
  end

  return table.concat(lines, "\n")
end

local function refresh()
  if not panel or not panel:IsShown() then return end
  summary:SetText(summaryText())

  local top = -4 - (summary:GetStringHeight() or 260) - 14
  cleanupHeader:ClearAllPoints()
  cleanupHeader:SetPoint("TOPLEFT", 0, top)

  local suggestions = ns.ready and Zones.cleanup or {}
  if #suggestions == 0 then
    cleanupHeader:SetText(gold("QUEST LOG CLEANUP") .. grey("   nothing to clean up: your log is tidy"))
  else
    cleanupHeader:SetText(gold("QUEST LOG CLEANUP") .. grey("   click a name to read it, Abandon twice to drop it"))
  end

  local now = GetTime()
  if confirming and now > (confirmUntil or 0) then confirming = nil end

  local y = top - 18
  for index = 1, MAX_ROWS do
    local row = rows[index]
    local suggestion = suggestions[index]
    if suggestion then
      row.suggestion = suggestion
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", 0, y)
      row.title:SetText(("%s %s"):format(grey(("[%d]"):format(suggestion.level or 0)), suggestion.title or "?"))
      row.reason:SetText((suggestion.abandon and "|cffff7766" or "|cffc8c8c8") .. suggestion.reason .. "|r")
      row.button:SetShown(suggestion.abandon)
      row.button:SetText(confirming == suggestion.id and "Sure?" or "Abandon")
      row:Show()
      y = y - 32
    else
      row.suggestion = nil
      row:Hide()
    end
  end
  if #suggestions > MAX_ROWS then y = y - 4 end

  window.SetContentHeight(-y + 8)
end
Advisor.Refresh = refresh

local function onAbandonClick(button)
  local suggestion = button:GetParent().suggestion
  if not suggestion then return end
  if confirming ~= suggestion.id then
    confirming, confirmUntil = suggestion.id, GetTime() + CONFIRM_SECONDS
    refresh()
    return
  end
  confirming = nil
  if Zones.Abandon(suggestion.id, suggestion.title) then
    ns.Print(("abandoned \"%s\"."):format(suggestion.title or "?"))
  else
    ns.Print(("couldn't abandon \"%s\" from here. Drop it from your quest log instead."):format(suggestion.title or "?"))
  end
  ns.RequestRebuild()
end

local function create()
  window = ns.UI.Window("LevelPilotAdvisor", "where to quest", WIDTH, 640)
  panel = window.panel
  local content, width = window.content, window.width

  summary = content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  summary:SetPoint("TOPLEFT", 0, -4)
  summary:SetWidth(width)
  summary:SetJustifyH("LEFT")
  summary:SetJustifyV("TOP")
  summary:SetSpacing(4)

  cleanupHeader = content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  cleanupHeader:SetJustifyH("LEFT")

  for index = 1, MAX_ROWS do
    local row = CreateFrame("Frame", nil, content)
    row:SetSize(width, 30)
    -- The name opens the quest in the quest log.
    local open = CreateFrame("Button", nil, row)
    open:SetPoint("TOPLEFT", 0, 0)
    open:SetSize(width - 96, 30)
    local glow = open:CreateTexture(nil, "HIGHLIGHT")
    glow:SetAllPoints()
    glow:SetColorTexture(1, 1, 1, 0.08)
    open:SetScript("OnClick", function()
      local suggestion = row.suggestion
      if suggestion then ns.OpenQuest(suggestion.id, suggestion.title) end
    end)
    open:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
      GameTooltip:AddLine("Click: open it in your quest log", 0.4, 0.8, 1)
      GameTooltip:Show()
    end)
    open:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row.title = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.title:SetPoint("TOPLEFT", 4, 0)
    row.title:SetWidth(width - 100)
    row.title:SetJustifyH("LEFT")
    row.title:SetWordWrap(false)
    row.reason = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.reason:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -1)
    row.reason:SetWidth(width - 100)
    row.reason:SetJustifyH("LEFT")
    row.reason:SetWordWrap(false)
    row.button = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.button:SetSize(86, 22)
    row.button:SetPoint("RIGHT", 0, 0)
    row.button:SetScript("OnClick", onAbandonClick)
    row:Hide()
    rows[index] = row
  end

  local elapsedTotal = 0
  panel:SetScript("OnShow", function() ns.Safe(refresh) end)
  panel:SetScript("OnUpdate", function(_, elapsed)
    elapsedTotal = elapsedTotal + elapsed
    if elapsedTotal >= 1 then
      elapsedTotal = 0
      ns.Safe(refresh)
    end
  end)
end

function Advisor.Toggle()
  if not panel then create() end
  panel:SetShown(not panel:IsShown())
  if panel:IsShown() then refresh() end
end
