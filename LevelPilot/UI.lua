-- LevelPilot: UI
-- The guide frame: an arrow, the distance, what to do, where, and what comes next.

local ADDON, ns = ...

local UI = {}
ns.UI = UI

local Planner = ns.Planner

local WIDTH = 340
local PAD = 10
local ARROW = "Interface\\AddOns\\" .. ADDON .. "\\Media\\arrow.tga"
local MAX_NEXT = 5
local MAX_NEAR = 4
local ROW = 15

-- One look for every LevelPilot window.
local ACCENT = { 0.20, 0.84, 1.00 }
local MOVE = { 1.00, 0.72, 0.30 }
UI.ACCENT = ACCENT

--- Dark panel with a thin edge.
function UI.Skin(target, alpha)
  local background = target:CreateTexture(nil, "BACKGROUND")
  background:SetAllPoints()
  background:SetColorTexture(0.035, 0.045, 0.065, alpha or 0.92)
  local function edge(a, b, wide, tall)
    local line = target:CreateTexture(nil, "BORDER")
    line:SetPoint(a)
    line:SetPoint(b)
    if wide then line:SetWidth(wide) end
    if tall then line:SetHeight(tall) end
    line:SetColorTexture(0, 0, 0, 0.9)
    return line
  end
  edge("TOPLEFT", "TOPRIGHT", nil, 1)
  edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 1)
  edge("TOPLEFT", "BOTTOMLEFT", 1, nil)
  edge("TOPRIGHT", "BOTTOMRIGHT", 1, nil)
  return background
end

--- A movable window with a title bar and a body that scrolls with the mouse wheel.
---@return table window { panel, content, width, SetContentHeight(h), ToTop() }
function UI.Window(name, titleText, width, wanted)
  local window = { width = width - 40 }
  local panel = CreateFrame("Frame", name, UIParent)
  window.panel = panel
  local screen = UIParent and UIParent.GetHeight and UIParent:GetHeight()
  if type(screen) ~= "number" or screen <= 0 then screen = 768 end
  panel:SetSize(width, math.max(300, math.min(wanted or 600, screen * 0.8)))
  panel:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
  panel:SetFrameStrata("HIGH")
  panel:SetMovable(true)
  panel:EnableMouse(true)
  panel:SetClampedToScreen(true)
  panel:RegisterForDrag("LeftButton")
  panel:SetScript("OnDragStart", panel.StartMoving)
  panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
  panel:Hide()
  UI.Skin(panel, 0.96)

  local bar = panel:CreateTexture(nil, "BORDER")
  bar:SetPoint("TOPLEFT", 1, -1)
  bar:SetPoint("TOPRIGHT", -1, -1)
  bar:SetHeight(30)
  bar:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.14)
  local under = panel:CreateTexture(nil, "ARTWORK")
  under:SetPoint("TOPLEFT", 1, -31)
  under:SetPoint("TOPRIGHT", -1, -31)
  under:SetHeight(1)
  under:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.55)

  local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 14, -8)
  title:SetText("|cff33d6ffLevel|rPilot  |cff8c8c8c" .. titleText .. "|r")
  local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 1, 1)

  local scroll = CreateFrame("ScrollFrame", nil, panel)
  scroll:SetPoint("TOPLEFT", 16, -40)
  scroll:SetPoint("BOTTOMRIGHT", -22, 12)
  local content = CreateFrame("Frame", nil, scroll)
  content:SetSize(width - 40, 10)
  scroll:SetScrollChild(content)
  window.content, window.scroll = content, scroll

  local track = panel:CreateTexture(nil, "ARTWORK")
  track:SetPoint("TOPRIGHT", -8, -40)
  track:SetPoint("BOTTOMRIGHT", -8, 12)
  track:SetWidth(5)
  track:SetColorTexture(1, 1, 1, 0.06)
  local thumb = panel:CreateTexture(nil, "OVERLAY")
  thumb:SetWidth(5)
  thumb:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.7)

  local function place(offset)
    local view = scroll:GetHeight() or 0
    local most = math.max(0, (content:GetHeight() or 0) - view)
    offset = math.max(0, math.min(most, offset or scroll:GetVerticalScroll() or 0))
    scroll:SetVerticalScroll(offset)
    if most <= 0 or view <= 0 then
      thumb:Hide()
      track:Hide()
      return
    end
    track:Show()
    thumb:Show()
    local length = math.max(24, view * view / (view + most))
    thumb:SetHeight(length)
    thumb:ClearAllPoints()
    thumb:SetPoint("TOPRIGHT", track, "TOPRIGHT", 0, -(view - length) * (offset / most))
  end
  local function wheel(_, delta) place((scroll:GetVerticalScroll() or 0) - (delta or 0) * 70) end
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", wheel)
  panel:EnableMouseWheel(true)
  panel:SetScript("OnMouseWheel", wheel)

  function window.SetContentHeight(height)
    content:SetHeight(math.max(10, height or 10))
    place()
  end
  function window.ToTop() place(0) end
  return window
end

-- Colour and one-word label per kind of step.
local KINDS = {
  kill   = { 1.00, 0.30, 0.25, "KILL" },
  loot   = { 1.00, 0.55, 0.20, "LOOT" },
  object = { 0.40, 0.80, 1.00, "COLLECT" },
  vendor = { 0.60, 0.90, 0.60, "BUY" },
  event  = { 0.80, 0.70, 1.00, "GO" },
  turnin = { 1.00, 0.85, 0.10, "TURN IN" },
  accept = { 1.00, 0.85, 0.10, "ACCEPT" },
  grind  = { 0.75, 0.75, 0.75, "GRIND" },
  corpse = { 0.80, 0.80, 1.00, "RUN BACK" },
  errand = { 1.00, 0.60, 0.20, "TOWN" },
  dungeon = { 1.00, 0.60, 0.20, "DUNGEON" },
  info   = { 0.60, 0.80, 1.00, "WAIT" },
}
local NEUTRAL = { 0.6, 0.6, 0.6, "" }

local frame, arrow, check, distanceText, tagText, headline, subline, whereline, stripe, flash
local titleButton, headerTint, xpBar
local nearHeader, nearRows = nil, {}
local nextHeader, nextRows = nil, {}
local partyHeader, partyRows = nil, {}
local asker
local moveButton
local miniButton -- folds the guide down to its header line
local moreRow -- the line under the list that opens every quest to choose from
local adviceLine, adviceButton
local announcer
local targetButton, lastMacro
local pin

local function colorCode(kind)
  local color = KINDS[kind] or NEUTRAL
  return ("|cff%02x%02x%02x"):format(color[1] * 255, color[2] * 255, color[3] * 255)
end

local function formatDistance(yards)
  if not yards then return "" end
  if yards >= 1000 then return ("%.1fk yd"):format(yards / 1000) end
  return ("%d yd"):format(yards)
end

local function place(point)
  if not point then return nil end
  local zone = ns.Data.MapName(point.map) or "Unknown zone"
  return ("%s %.0f, %.0f"):format(zone, point.mx, point.my)
end

--------------------------------------------------------------------------------
-- Target button (a secure button: it may only be changed out of combat)
--------------------------------------------------------------------------------

--- Keep the target button on the frame's corner. It is not anchored to the frame, so the frame
--- itself stays free to move, resize and hide during combat.
function UI.SyncSecure()
  if not targetButton or InCombatLockdown() then return end
  local visible = frame:IsShown()
  local step = Planner.current
  local name = visible and step and step.targetName or nil

  targetButton:SetScale(ns.db.scale or 1)
  if name and frame:GetRight() then
    targetButton:ClearAllPoints()
    targetButton:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", frame:GetRight() - 92, frame:GetTop() - 3)
    targetButton:SetAlpha(1)
    targetButton:Show()
    local macro = "/cleartarget\n/targetexact " .. name .. "\n/cleartarget [dead]"
    if macro ~= lastMacro then
      targetButton:SetAttribute("macrotext", macro)
      lastMacro = macro
    end
  else
    targetButton:Hide()
  end
end

local function createTargetButton()
  targetButton = CreateFrame("Button", "LevelPilotTargetButton", UIParent, "SecureActionButtonTemplate")
  targetButton:SetSize(18, 18)
  targetButton:SetFrameStrata("MEDIUM")
  targetButton:SetFrameLevel(20)
  targetButton:RegisterForClicks("AnyUp", "AnyDown")
  targetButton:SetAttribute("type", "macro")
  local icon = targetButton:CreateTexture(nil, "ARTWORK")
  icon:SetAllPoints()
  icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_8")
  targetButton:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  targetButton:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    local step = Planner.current
    GameTooltip:AddLine("Target " .. (step and step.targetName or "quest mob"), 1, 1, 1)
    GameTooltip:AddLine("Click to target one that is close enough to see.", nil, nil, nil, true)
    GameTooltip:AddLine("You can bind a key to this in Key Bindings > AddOns.", 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
  end)
  targetButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
  targetButton:Hide()
end

--------------------------------------------------------------------------------
-- Frame
--------------------------------------------------------------------------------

local function iconButton(parent, texture, tooltipTitle, tooltipText, onClick)
  local button = CreateFrame("Button", nil, parent)
  button:SetSize(16, 16)
  button:SetNormalTexture(texture)
  button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  button:SetScript("OnClick", onClick)
  button:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(tooltipTitle, 1, 1, 1)
    GameTooltip:AddLine(tooltipText, nil, nil, nil, true)
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return button
end

local function text(parent, font, width)
  local fontString = parent:CreateFontString(nil, "OVERLAY", font)
  fontString:SetJustifyH("LEFT")
  fontString:SetWordWrap(false)
  if width then fontString:SetWidth(width) end
  return fontString
end

local function showTooltip(self)
  local step = Planner.current
  GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
  if not step then
    GameTooltip:AddLine("LevelPilot", 1, 1, 1)
  else
    GameTooltip:AddLine(step.title or "LevelPilot", 1, 0.82, 0)
    if step.level and step.level > 0 then
      GameTooltip:AddLine("Quest level " .. step.level, 0.7, 0.7, 0.7)
    end
    local objectives = step.kind ~= "accept" and C_QuestLog.GetQuestObjectives
      and C_QuestLog.GetQuestObjectives(step.questId)
    if type(objectives) == "table" then
      for _, objective in ipairs(objectives) do
        if objective and objective.text then
          if objective.finished then
            GameTooltip:AddLine("- " .. objective.text, 0.4, 0.9, 0.4)
          else
            GameTooltip:AddLine("- " .. objective.text, 1, 1, 1)
          end
        end
      end
    end
    if step.point and step.point.dungeon then
      GameTooltip:AddLine("This is inside a dungeon. The arrow leads to the entrance.", 1, 0.5, 0.3, true)
    end
    if step.group then
      GameTooltip:AddLine("Group quest: bring help, or skip it.", 1, 0.5, 0.3, true)
    end
  end
  GameTooltip:AddLine(" ")
  if step and step.questId then GameTooltip:AddLine("Click the quest name: open it in your quest log", 0.4, 0.8, 1) end
  if step and step.pinned then
    GameTooltip:AddLine("Pinned by you. Right-click the quest name: release it", 1, 0.82, 0)
  else
    GameTooltip:AddLine("Right-click the quest name: choose a quest to do first", 1, 0.82, 0)
  end
  if not ns.db.locked then GameTooltip:AddLine("Drag to move", 0.6, 0.6, 0.6) end
  GameTooltip:Show()
end

function UI.ResetPosition()
  ns.db.pos = nil
  frame:ClearAllPoints()
  frame:SetPoint("CENTER", UIParent, "CENTER", 0, 180)
  UI.SyncSecure()
end

local function updateArrow()
  if ns.db.mini then
    arrow:Hide()
    return
  end
  local step = Planner.current
  local point = step and (step.travelPoint or step.point)
  if not ns.ready or not point or (step.offContinent and not step.travelPoint) or step.here
    or Planner.noPosition then
    arrow:Hide()
    return
  end
  local px, py = UnitPosition("player")
  local facing = GetPlayerFacing()
  if not px or not facing then
    arrow:Hide()
    return
  end
  -- World X grows to the north and world Y to the west; facing is counter-clockwise from north.
  local north, west = point.x - px, point.y - py
  local relative = math.atan2(west, north) - facing
  arrow:SetRotation(relative)
  -- Green when heading straight for it, through yellow to red when facing away.
  local off = math.abs(((relative + math.pi) % (2 * math.pi)) - math.pi) / math.pi
  if off < 0.5 then
    arrow:SetVertexColor(off * 2, 1, 0.1)
  else
    arrow:SetVertexColor(1, (1 - off) * 2, 0.1)
  end
  arrow:Show()
  distanceText:SetText(formatDistance(math.sqrt(north * north + west * west)))
end

--- A line in one of the lists: what to do and how far. A click opens its quest in the quest log.
local function questRow(parent)
  local row = CreateFrame("Button", nil, parent)
  row:SetSize(WIDTH - 12, ROW)
  local glow = row:CreateTexture(nil, "HIGHLIGHT")
  glow:SetAllPoints()
  glow:SetColorTexture(1, 1, 1, 0.09)
  row.right = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  row.right:SetPoint("RIGHT", -4, 0)
  row.right:SetJustifyH("RIGHT")
  row.label = text(row, "GameFontHighlightSmall", WIDTH - 12 - 70)
  row.label:SetPoint("LEFT", 6, 0)
  row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  row:SetScript("OnClick", function(self, button)
    local step = self.step
    if not step or not step.questId then return end
    if button == "RightButton" then
      Planner.Pin(step.questId, step.title)
    else
      ns.OpenQuest(step.questId, step.title)
    end
  end)
  row:SetScript("OnEnter", function(self)
    local step = self.step
    if not step then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
    GameTooltip:AddLine(step.title or step.headline or "", 1, 0.82, 0)
    if step.headline and step.headline ~= step.title then GameTooltip:AddLine(step.headline, 1, 1, 1, true) end
    if step.sub and step.sub ~= "" then GameTooltip:AddLine(step.sub, 0.8, 0.8, 0.8, true) end
    if step.questId then
      GameTooltip:AddLine("Click: open it in your quest log", 0.4, 0.8, 1)
      GameTooltip:AddLine("Right-click: do this quest first", 1, 0.82, 0)
    end
    GameTooltip:Show()
  end)
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  row:Hide()
  return row
end

local function sectionHeader(label)
  local header = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  header:SetJustifyH("LEFT")
  header:SetText(label)
  header:Hide()
  return header
end

function UI.Create()
  if frame then return end

  frame = CreateFrame("Frame", "LevelPilotFrame", UIParent)
  UI.frame = frame
  frame:SetSize(WIDTH, 92)
  frame:SetFrameStrata("MEDIUM")
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self)
    if not ns.db.locked then self:StartMoving() end
  end)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    -- Keep the top-left corner: the frame grows downwards as the lists change.
    local scale = self:GetScale()
    ns.db.pos = { x = self:GetLeft() * scale, y = self:GetTop() * scale }
    UI.ApplyPosition()
  end)
  frame:SetScript("OnEnter", showTooltip)
  frame:SetScript("OnLeave", function() GameTooltip:Hide() end)

  UI.Skin(frame, 0.84)

  -- Header: what kind of step, which quest, and the buttons.
  headerTint = frame:CreateTexture(nil, "BORDER")
  headerTint:SetPoint("TOPLEFT", 1, -1)
  headerTint:SetPoint("TOPRIGHT", -1, -1)
  headerTint:SetHeight(21)
  headerTint:SetColorTexture(0.6, 0.6, 0.6, 0.16)

  stripe = frame:CreateTexture(nil, "ARTWORK")
  stripe:SetPoint("TOPLEFT", 1, -1)
  stripe:SetPoint("BOTTOMLEFT", 1, 1)
  stripe:SetWidth(3)
  stripe:SetColorTexture(0.6, 0.6, 0.6, 1)

  flash = frame:CreateTexture(nil, "ARTWORK")
  flash:SetAllPoints()
  flash:SetColorTexture(1, 1, 1, 1)
  flash:SetAlpha(0)
  local group = flash:CreateAnimationGroup()
  local fade = group:CreateAnimation("Alpha")
  fade:SetFromAlpha(0.35)
  fade:SetToAlpha(0)
  fade:SetDuration(0.7)
  flash.animation = group

  local options = iconButton(frame, "Interface\\Buttons\\UI-OptionsButton", "Settings",
    "Open the LevelPilot settings.", function() ns.Options.Toggle() end)
  options:SetPoint("TOPRIGHT", -5, -4)
  local skip = iconButton(frame, "Interface\\Buttons\\UI-GroupLoot-Pass-Up", "Skip this",
    "Don't want to do this one? Click to skip it. The guide moves on and won't suggest it again."
    .. " /lp unskip brings skipped quests back.", function() ns.SkipCurrent() end)
  skip:SetPoint("RIGHT", options, "LEFT", -5, 0)
  local advisor = iconButton(frame, "Interface\\Icons\\INV_Misc_Map_01", "Zones and cleanup",
    "Where to quest next for your level, what to pick up, and which old quests to drop.",
    function() ns.Advisor.Toggle() end)
  advisor:SetPoint("RIGHT", skip, "LEFT", -5, 0)
  local planButton = iconButton(frame, "Interface\\Icons\\INV_Scroll_03", "The plan",
    "The fastest route for the next levels: which zones, in what order, and when dungeons pay more.",
    function() ns.Plan.Toggle() end)
  planButton:SetPoint("RIGHT", advisor, "LEFT", -5, 0)
  miniButton = iconButton(frame, "Interface\\Buttons\\UI-MinusButton-Up", "Minimise",
    "Fold the guide down to one line, or open it again. The plan and the map marks keep working."
    .. " To hide the guide completely: /lp, or the Guide tab in the settings.",
    function()
      ns.db.mini = not ns.db.mini
      UI.Refresh()
    end)
  miniButton:SetPoint("TOPRIGHT", -113, -4)
  for _, button in ipairs({ advisor, planButton }) do
    local icon = button:GetNormalTexture()
    if icon and icon.SetTexCoord then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
  end

  tagText = text(frame, "GameFontNormalSmall", WIDTH - PAD - 140)
  tagText:SetPoint("TOPLEFT", PAD, -6)
  -- The quest's name in the header opens it in the quest log.
  titleButton = CreateFrame("Button", nil, frame)
  titleButton:SetPoint("TOPLEFT", 4, -1)
  titleButton:SetSize(WIDTH - 144, 21)
  local titleGlow = titleButton:CreateTexture(nil, "HIGHLIGHT")
  titleGlow:SetAllPoints()
  titleGlow:SetColorTexture(1, 1, 1, 0.08)
  titleButton:RegisterForDrag("LeftButton")
  titleButton:SetScript("OnDragStart", function() if not ns.db.locked then frame:StartMoving() end end)
  titleButton:SetScript("OnDragStop", function() frame:GetScript("OnDragStop")(frame) end)
  titleButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  titleButton:SetScript("OnClick", function(_, button)
    local step = Planner.current
    if button == "RightButton" then
      if step and step.pinned then Planner.Pin(nil) else UI.Pick() end
    elseif step and step.questId then
      ns.OpenQuest(step.questId, step.title)
    end
  end)
  titleButton:SetScript("OnEnter", showTooltip)
  titleButton:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- Body: the arrow and the one thing to do.
  arrow = frame:CreateTexture(nil, "OVERLAY")
  arrow:SetSize(44, 44)
  arrow:SetPoint("TOPLEFT", 12, -27)
  arrow:SetTexture(ARROW)

  check = frame:CreateTexture(nil, "OVERLAY")
  check:SetSize(30, 30)
  check:SetPoint("CENTER", arrow, "CENTER")
  check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
  check:Hide()

  distanceText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  distanceText:SetPoint("TOP", arrow, "BOTTOM", 0, 1)
  distanceText:SetWidth(64)
  distanceText:SetJustifyH("CENTER")

  local textWidth = WIDTH - 70 - PAD
  headline = text(frame, "GameFontNormalLarge", textWidth)
  headline:SetPoint("TOPLEFT", 70, -28)
  headline:SetTextColor(1, 1, 1)

  subline = text(frame, "GameFontHighlightSmall", textWidth)
  subline:SetPoint("TOPLEFT", headline, "BOTTOMLEFT", 0, -3)

  whereline = text(frame, "GameFontNormalSmall", textWidth)
  whereline:SetPoint("TOPLEFT", subline, "BOTTOMLEFT", 0, -3)
  whereline:SetTextColor(0.55, 0.75, 0.95)

  -- Lists: the rest of what this spot offers, then what comes after.
  nearHeader = sectionHeader("ALSO RIGHT HERE")
  for index = 1, MAX_NEAR do nearRows[index] = questRow(frame) end
  nextHeader = sectionHeader("UP NEXT")
  for index = 1, MAX_NEXT do nextRows[index] = questRow(frame) end
  moreRow = questRow(frame)
  moreRow:SetScript("OnClick", function() UI.Pick() end)
  moreRow:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
    GameTooltip:AddLine("Choose a quest yourself", 1, 0.82, 0)
    GameTooltip:AddLine("Lists every quest in your log. Pick one and the arrow stays on it until its work is done; "
      .. "what is far from it waits, hand-ins included.", 1, 1, 1, true)
    GameTooltip:AddLine("The quest log has the same button beside it.", 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
  end)

  -- Friends: who is connected and whether they are on the same quest.
  partyHeader = sectionHeader("PARTY")
  for index = 1, 4 do
    local row = questRow(frame)
    row:SetScript("OnClick", nil)
    row:SetScript("OnEnter", function(self)
      local member = self.member
      if not member then return end
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
      GameTooltip:AddLine(member.name, 1, 0.82, 0)
      if not member.connected then
        GameTooltip:AddLine("Nothing heard from their LevelPilot. They need the same version, with Party questing ticked.", 1, 1, 1, true)
      elseif member.quest then
        GameTooltip:AddLine("Their arrow is on: " .. member.quest, 1, 1, 1, true)
      else
        GameTooltip:AddLine("Connected. Their arrow is not on a quest right now.", 1, 1, 1, true)
      end
      GameTooltip:Show()
    end)
    partyRows[index] = row
  end

  -- The move to another zone: a suggestion until it is clicked.
  moveButton = CreateFrame("Button", nil, frame)
  moveButton:SetSize(WIDTH - 12, 22)
  local moveBack = moveButton:CreateTexture(nil, "BACKGROUND")
  moveBack:SetAllPoints()
  moveBack:SetColorTexture(MOVE[1], MOVE[2], MOVE[3], 0.13)
  moveButton.back = moveBack
  local moveEdge = moveButton:CreateTexture(nil, "BORDER")
  moveEdge:SetPoint("TOPLEFT")
  moveEdge:SetPoint("BOTTOMLEFT")
  moveEdge:SetWidth(3)
  moveEdge:SetColorTexture(MOVE[1], MOVE[2], MOVE[3], 1)
  moveButton.edge = moveEdge
  local moveGlow = moveButton:CreateTexture(nil, "HIGHLIGHT")
  moveGlow:SetAllPoints()
  moveGlow:SetColorTexture(1, 1, 1, 0.10)
  moveButton.title = text(moveButton, "GameFontNormal", WIDTH - 12 - 96)
  moveButton.title:SetPoint("LEFT", 10, 0)
  moveButton.action = moveButton:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  moveButton.action:SetPoint("RIGHT", -8, 0)
  moveButton:SetScript("OnClick", function(self)
    if Planner.HeadingName() then
      Planner.Head(nil)
      ns.Print("staying here. The arrow is back on what is closest.")
    elseif self.map then
      Planner.Head(self.map)
      ns.Print(("heading to %s. Click the button again to stay here instead."):format(ns.Zones.Name(self.map)))
    end
    ns.Planner.Rebuild()
    UI.Refresh()
  end)
  moveButton:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
    if Planner.HeadingName() then
      GameTooltip:AddLine("You are heading to " .. Planner.HeadingName(), 0.33, 1, 0.33)
      GameTooltip:AddLine("Click to stay here instead.", 1, 1, 1, true)
    else
      GameTooltip:AddLine("Move to " .. (self.map and ns.Zones.Name(self.map) or "the next zone"), MOVE[1], MOVE[2], MOVE[3])
      if self.why then GameTooltip:AddLine(self.why, 0.8, 0.8, 0.8, true) end
      GameTooltip:AddLine("Click and the arrow takes you there now. Until you do, it keeps you on what is close by.", 1, 1, 1, true)
    end
    GameTooltip:Show()
  end)
  moveButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
  moveButton:Hide()

  -- A line of zone advice; click for the full picture.
  adviceLine = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  adviceLine:SetJustifyH("LEFT")
  adviceLine:SetJustifyV("TOP")
  adviceLine:SetWidth(WIDTH - 2 * PAD)
  adviceLine:SetHeight(12)
  adviceButton = CreateFrame("Button", nil, frame)
  adviceButton:SetAllPoints(adviceLine)
  adviceButton:SetScript("OnClick", function() ns.Advisor.Toggle() end)
  adviceButton:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
    GameTooltip:AddLine("Click for zones, pick-ups and quest log cleanup", 1, 1, 1)
    GameTooltip:Show()
  end)
  adviceButton:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- How far through the level, along the bottom edge.
  xpBar = frame:CreateTexture(nil, "OVERLAY")
  xpBar:SetPoint("BOTTOMLEFT", 1, 1)
  xpBar:SetHeight(2)
  xpBar:SetColorTexture(0.58, 0.35, 0.95, 0.9)
  xpBar:SetWidth(1)

  createTargetButton()

  frame:SetScript("OnUpdate", updateArrow)
  frame:SetScript("OnShow", UI.SyncSecure)
  frame:SetScript("OnHide", UI.SyncSecure)
  ns.On("PLAYER_REGEN_ENABLED", UI.SyncSecure)

  UI.ApplyPosition()
  ns.Safe(UI.MinimapButton)
  UI.Refresh()
end

function UI.ApplyPosition()
  local scale = ns.db.scale or 1
  frame:SetScale(scale)
  frame:ClearAllPoints()
  local position = ns.db.pos
  if position and position.x and position.y then
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", position.x / scale, position.y / scale)
  else
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 180)
  end
  UI.SyncSecure()
end

--------------------------------------------------------------------------------
-- World map pin
--------------------------------------------------------------------------------

local function updatePin()
  local map = WorldMapFrame
  local step = Planner.current
  local point = step and (step.travelPoint or step.point)
  if not ns.db.mapPin or not ns.ready or not point or not map or not map:IsShown()
    or not map.GetMapID or not map.GetCanvas then
    if pin then pin:Hide() end
    return
  end
  local mapId, canvas = map:GetMapID(), map:GetCanvas()
  if not mapId or not canvas then return end

  local x, y
  if point.map == mapId then
    x, y = point.mx / 100, point.my / 100
  elseif C_Map.GetMapPosFromWorldPos then
    local _, position = C_Map.GetMapPosFromWorldPos(point.c, CreateVector2D(point.x, point.y), mapId)
    if position then x, y = position:GetXY() end
  end
  if not x or x < 0 or x > 1 or y < 0 or y > 1 then
    if pin then pin:Hide() end
    return
  end

  if not pin then
    pin = CreateFrame("Frame", nil, canvas)
    pin:SetSize(30, 30)
    local icon = pin:CreateTexture(nil, "OVERLAY")
    icon:SetAllPoints()
    icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
    pin:EnableMouse(true)
    pin:SetScript("OnEnter", function(self)
      local current = Planner.current
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine("LevelPilot: go here", 0.2, 0.84, 1)
      if current then
        GameTooltip:AddLine(current.headline, 1, 1, 1)
        GameTooltip:AddLine(current.sub, 0.8, 0.8, 0.8, true)
      end
      GameTooltip:Show()
    end)
    pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  pin:SetParent(canvas)
  pin:SetFrameLevel(math.min(canvas:GetFrameLevel() + 2500, 9000))
  pin:ClearAllPoints()
  pin:SetPoint("CENTER", canvas, "TOPLEFT", canvas:GetWidth() * x, -canvas:GetHeight() * y)
  pin:Show()
end

--------------------------------------------------------------------------------
-- World map: numbered pins for what comes after the current step
--------------------------------------------------------------------------------

local MAX_STEP_PINS = 12
local stepPins = {}
local PIN_ICON = {
  accept = "Interface\\GossipFrame\\AvailableQuestIcon",
  turnin = "Interface\\GossipFrame\\ActiveQuestIcon",
  errand = "Interface\\GossipFrame\\VendorGossipIcon",
}
local PIN_DEFAULT = "Interface\\GossipFrame\\BattleMasterGossipIcon" -- crossed swords: kill, collect, use

local function stepPin(index, canvas)
  local stepPinFrame = stepPins[index]
  if not stepPinFrame then
    stepPinFrame = CreateFrame("Frame", nil, canvas)
    stepPinFrame:SetSize(18, 18)
    stepPinFrame.icon = stepPinFrame:CreateTexture(nil, "ARTWORK")
    stepPinFrame.icon:SetAllPoints()
    stepPinFrame.number = stepPinFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    stepPinFrame.number:SetPoint("BOTTOMLEFT", stepPinFrame, "TOPRIGHT", -6, -6)
    stepPinFrame:EnableMouse(true)
    stepPinFrame:SetScript("OnEnter", function(self)
      local step = self.step
      if not step then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(("LevelPilot: step %d"):format(self.order + 1), 0.2, 0.84, 1)
      GameTooltip:AddLine(step.headline or "", 1, 1, 1)
      if step.sub then GameTooltip:AddLine(step.sub, 0.8, 0.8, 0.8, true) end
      GameTooltip:Show()
    end)
    stepPinFrame:SetScript("OnLeave", function() GameTooltip:Hide() end)
    stepPins[index] = stepPinFrame
  end
  return stepPinFrame
end

local function updateStepPins()
  local map = WorldMapFrame
  local used = 0
  if ns.db.mapPin and ns.ready and map and map:IsShown() and map.GetMapID and map.GetCanvas then
    local mapId, canvas = map:GetMapID(), map:GetCanvas()
    if mapId and canvas then
      local width, height = canvas:GetWidth(), canvas:GetHeight()
      local level = math.min(canvas:GetFrameLevel() + 2400, 8900)
      for order, step in ipairs(Planner.Upcoming(MAX_STEP_PINS)) do
        local point = step.point
        if point and point.map == mapId and not step.offContinent then
          used = used + 1
          local stepPinFrame = stepPin(used, canvas)
          stepPinFrame.step, stepPinFrame.order = step, order
          stepPinFrame.icon:SetTexture(PIN_ICON[step.kind] or PIN_DEFAULT)
          stepPinFrame.number:SetText(order + 1)
          stepPinFrame:SetParent(canvas)
          stepPinFrame:SetFrameLevel(level)
          stepPinFrame:ClearAllPoints()
          stepPinFrame:SetPoint("CENTER", canvas, "TOPLEFT", width * point.mx / 100, -height * point.my / 100)
          stepPinFrame:Show()
        end
      end
    end
  end
  for index = used + 1, #stepPins do stepPins[index]:Hide() end
end

--------------------------------------------------------------------------------
-- Refresh
--------------------------------------------------------------------------------

--- The zone verdict and the number of quests worth cleaning up, for the bottom of the frame.
local function adviceText(withVerdict)
  local state = ns.Zones.state
  if not ns.ready or not state then return nil end
  local line = (withVerdict and state.verdict) and ("|cff9fd3ff" .. state.verdict .. "|r") or nil
  local drop = 0
  for _, suggestion in ipairs(ns.Zones.cleanup) do
    if suggestion.abandon then drop = drop + 1 end
  end
  if drop > 0 then
    line = (line and (line .. "  ") or "") .. ("|cffff7766%d old quest%s to clean up|r |cff8c8c8c- click|r"):format(drop, drop == 1 and "" or "s")
  end
  return line
end

local function rowText(step, withTitle)
  local what = step.headline or ""
  if step.kind == "accept" or step.kind == "turnin" then what = step.title or what end
  local label = ("%s%s|r  %s"):format(colorCode(step.kind), (KINDS[step.kind] or NEUTRAL)[4], what)
  -- "Wolves slain: 3/10" out of the objective text.
  local progress = type(step.sub) == "string" and step.sub:match("(%d+%s*/%s*%d+)") or nil
  if progress then label = label .. "  |cffffffff" .. progress:gsub("%s", "") .. "|r" end
  if withTitle and step.title and step.kind ~= "accept" and step.kind ~= "turnin" then
    label = label .. "  |cff8c8c8c" .. step.title .. "|r"
  end
  return label
end

--- Lay the list, the party, the move button and the advice out under the arrow.
local function setLists(withLists)
  local y = -88
  -- One short list: first what else this spot offers, then what comes after.
  local list, isNear = {}, {}
  if withLists and ns.db.showNext then
    local room = math.min(ns.db.nextCount or 3, MAX_NEXT)
    local shown = {}
    for _, step in ipairs(Planner.Nearby(room)) do
      list[#list + 1] = step
      isNear[step] = true
      shown[step.key] = true
    end
    if #list < room then
      for _, step in ipairs(Planner.Upcoming(room - #list, shown)) do list[#list + 1] = step end
    end
  end
  nearHeader:Hide()
  nextHeader:Hide()
  if #list > 0 then y = y - 2 end
  for index = 1, #nextRows do
    local row, step = nextRows[index], list[index]
    if step then
      row.step = step
      row.label:SetText(rowText(step, false))
      row.right:SetText(isNear[step] and "|cff55ff55here|r" or (step.offContinent and "far away" or formatDistance(step.distance)))
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", 6, y)
      row:Show()
      y = y - ROW
    else
      row.step = nil
      row:Hide()
    end
  end
  for index = 1, #nearRows do nearRows[index]:Hide() end
  if withLists and ns.db.showNext then
    local _, pinnedTitle = Planner.Pinned()
    moreRow.label:SetText(pinnedTitle and ("|cffffd100PINNED|r  |cffc8c8c8" .. pinnedTitle .. "|r")
      or "|cff8c8c8cAll my quests: choose what to do first|r")
    moreRow.right:SetText(pinnedTitle and "|cffc8c8c8change|r" or "|cff8c8c8c>|r")
    moreRow:ClearAllPoints()
    moreRow:SetPoint("TOPLEFT", 6, y)
    moreRow:Show()
    y = y - ROW
  else
    moreRow:Hide()
  end

  -- The party, one line each.
  local members = withLists and ns.Party.Members() or {}
  partyHeader:Hide()
  if #members > 0 then y = y - 4 end
  for index = 1, #partyRows do
    local row, member = partyRows[index], members[index]
    if member then
      row.member = member
      local state
      if not member.connected then
        state = "|cff8c8c8cno LevelPilot heard|r"
      elseif member.arrived ~= nil then
        state = member.arrived and "|cff55ff55arrived|r" or "|cffffb84don the way|r"
      elseif member.same then
        state = "|cff55ff55same quest as you|r"
      elseif member.quest then
        state = "|cffc8c8c8on: " .. member.quest .. "|r"
      else
        state = "|cff9fd3ffconnected|r"
      end
      row.label:SetText(("|cffffffff%s|r  %s"):format(member.name, state))
      row.right:SetText(member.level and ("level " .. member.level) or "")
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", 6, y)
      row:Show()
      y = y - ROW
    else
      row.member = nil
      row:Hide()
    end
  end

  local state = ns.Zones.state
  local chosen = Planner.HeadingName()
  local target = withLists and state
    and (chosen or (ns.db.zoneAdvice and state.moveOn and state.recommended ~= state.map and state.recommended)) or nil
  if target then
    local name = chosen or ns.Zones.Name(target)
    moveButton.map = type(target) == "number" and target or nil
    if chosen then
      moveButton.title:SetText("|cff55ff55HEADING TO " .. name:upper() .. "|r")
      moveButton.action:SetText("|cffc8c8c8stay here|r")
      moveButton.edge:SetColorTexture(0.33, 1, 0.33, 1)
      moveButton.back:SetColorTexture(0.33, 1, 0.33, 0.10)
    else
      moveButton.title:SetText("|cffffb84dMOVE TO " .. name:upper() .. "|r")
      moveButton.action:SetText("|cffffffffgo|r |cffffb84d>|r")
      moveButton.edge:SetColorTexture(MOVE[1], MOVE[2], MOVE[3], 1)
      moveButton.back:SetColorTexture(MOVE[1], MOVE[2], MOVE[3], 0.13)
    end
    moveButton.why = state.verdict
    moveButton:ClearAllPoints()
    moveButton:SetPoint("TOPLEFT", 6, y - 5)
    moveButton:Show()
    y = y - 28
  else
    moveButton:Hide()
  end

  -- Old quests to drop: the one piece of advice that needs a click.
  local advice = withLists and ns.db.zoneAdvice and adviceText(false) or nil
  if advice then
    adviceLine:ClearAllPoints()
    adviceLine:SetPoint("TOPLEFT", PAD, y - 5)
    adviceLine:SetText(advice)
    y = y - 18
  end
  adviceLine:SetShown(advice ~= nil)
  adviceButton:SetShown(advice ~= nil)
  frame:SetHeight(-y + 8)

  -- Level progress along the bottom.
  local ok, xp, most = pcall(function() return UnitXP("player"), UnitXPMax("player") end)
  if ok and type(xp) == "number" and type(most) == "number" and most > 0
    and not (issecretvalue and (issecretvalue(xp) or issecretvalue(most))) then
    xpBar:SetWidth(math.max(1, (WIDTH - 2) * math.min(1, xp / most)))
    xpBar:Show()
  else
    xpBar:Hide()
  end
end

local function message(title, body, detail)
  tagText:SetText("|cff33d6ffLEVELPILOT|r")
  headline:SetText(title or "")
  subline:SetText(body or "")
  whereline:SetText(detail or "")
  stripe:SetColorTexture(0.6, 0.6, 0.6, 1)
  headerTint:SetColorTexture(0.6, 0.6, 0.6, 0.16)
  check:Hide()
  distanceText:SetText("")
  setLists(false)
end

--- Minimised: only the header line, with the instruction and the distance in it.
local function applyMini()
  local mini = ns.db.mini and true or false
  miniButton:SetNormalTexture(mini and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
  headline:SetShown(not mini)
  subline:SetShown(not mini)
  whereline:SetShown(not mini)
  distanceText:SetShown(not mini)
  if not mini then return end
  arrow:Hide()
  check:Hide()
  setLists(false)
  frame:SetHeight(23)
  local step = Planner.current
  if ns.ready and step and not Planner.noPosition then
    local color = KINDS[step.kind] or NEUTRAL
    local far = step.here and "|cff55ff55here|r"
      or (step.point and not step.offContinent and step.distance and formatDistance(step.distance)) or ""
    tagText:SetText(colorCode(step.kind) .. color[4] .. "|r" .. (step.pinned and " |cffffd100PINNED|r" or "")
      .. "  |cffffffff" .. (step.headline or "") .. "|r  |cff8c8c8c" .. far .. "|r")
  end
end

local refresh

--- Redraw the guide. Minimised, only its header line is kept.
function UI.Refresh()
  if not frame then return end
  refresh()
  if ns.db.shown then applyMini() end
end

--- Redraw the text. The arrow itself turns every frame in `updateArrow`.
function refresh()
  frame:SetShown(ns.db.shown)
  if not ns.db.shown then
    if pin then pin:Hide() end
    return
  end

  if not ns.ready then
    message("LevelPilot", ns.status)
    return
  end
  if Planner.noPosition then
    message("Guide paused", "No map position in here.", "It picks up again when you are back outside.")
    return
  end

  local step = Planner.current
  if not step then
    if Planner.logFull then
      message("Quest log is full", "Click the map button to see which quests to drop.")
    else
      message("Nothing left here", "No quests for your level were found.",
        "Try /lp unskip, a dungeon, or grind a level.")
    end
    return
  end

  local color = KINDS[step.kind] or NEUTRAL
  stripe:SetColorTexture(color[1], color[2], color[3], 1)
  headerTint:SetColorTexture(color[1], color[2], color[3], 0.16)
  tagText:SetText(colorCode(step.kind) .. color[4] .. "|r" .. (step.pinned and " |cffffd100PINNED|r" or "")
    .. (step.title and ("   |cffd0d0d0" .. step.title .. "|r") or ""))
  headline:SetText(step.headline or "")
  subline:SetText(step.stuck and "|cffffb84dSlow going? Click the X to do another quest first.|r" or ((step.sub or "") .. ns.Party.Note(step)))

  local point = step.point
  local px, py = UnitPosition("player")
  whereline:SetText(ns.Guide.Where(step, px, py, ns.Zones.state and ns.Zones.state.map))
  if not point then
    distanceText:SetText((step.kind == "grind" or step.kind == "info" or step.kind == "corpse") and "" or "?")
  elseif step.offContinent and not step.travelPoint then
    distanceText:SetText("far")
  end

  check:SetShown(step.here and true or false)
  if step.here then
    distanceText:SetText("|cff55ff55HERE|r")
  elseif point and not step.offContinent and not arrow:IsShown() then
    distanceText:SetText(formatDistance(step.distance))
  end

  setLists(true)
  if not logButton then pcall(UI.HookQuestLog) end
  UI.SyncSecure()
  pcall(updatePin)
  pcall(updateStepPins)
end

--- Show a large prompt in the upper middle of the screen for a few seconds.
function UI.Announce(title, body)
  if not ns.db or not ns.db.announce or not ns.db.shown then return end
  if not announcer then
    announcer = CreateFrame("Frame", nil, UIParent)
    announcer:SetSize(700, 60)
    announcer:SetPoint("TOP", UIParent, "TOP", 0, -150)
    announcer:SetFrameStrata("HIGH")
    announcer:EnableMouse(false)
    announcer.title = announcer:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    announcer.title:SetPoint("TOP", 0, 0)
    announcer.body = announcer:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    announcer.body:SetPoint("TOP", announcer.title, "BOTTOM", 0, -4)
    announcer:SetScript("OnUpdate", function(self, elapsed)
      self.age = (self.age or 0) + elapsed
      if self.age > 5.5 then
        self:Hide()
      elseif self.age > 4 then
        self:SetAlpha(1 - (self.age - 4) / 1.5)
      end
    end)
  end
  announcer.title:SetText(title or "")
  announcer.body:SetText(body or "")
  announcer.age = 0
  announcer:SetAlpha(1)
  announcer:Show()
end

--------------------------------------------------------------------------------
-- Minimap button
--------------------------------------------------------------------------------

local mapButton

local function placeMapButton()
  local angle = math.rad(ns.db.minimapAngle or 205)
  local radius = ((Minimap and Minimap.GetWidth and Minimap:GetWidth()) or 140) / 2 + 6
  mapButton:ClearAllPoints()
  mapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

--- Show, hide or create the minimap button to match the setting.
function UI.MinimapButton()
  if type(Minimap) ~= "table" then return end
  if not ns.db.minimap then
    if mapButton then mapButton:Hide() end
    return
  end
  if not mapButton then
    mapButton = CreateFrame("Button", "LevelPilotMinimapButton", Minimap)
    mapButton:SetSize(26, 26)
    mapButton:SetFrameStrata("MEDIUM")
    mapButton:SetFrameLevel(8)
    local icon = mapButton:CreateTexture(nil, "ARTWORK")
    icon:SetSize(18, 18)
    icon:SetPoint("CENTER")
    icon:SetTexture("Interface\\AddOns\\LevelPilot\\Media\\icon")
    if icon.SetTexCoord then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    local ring = mapButton:CreateTexture(nil, "OVERLAY")
    ring:SetSize(46, 46)
    ring:SetPoint("TOPLEFT", 0, 0)
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    mapButton:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
    mapButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    mapButton:RegisterForDrag("LeftButton")
    mapButton:SetScript("OnClick", function(_, button)
      if button == "RightButton" then
        ns.Options.Toggle()
      elseif IsShiftKeyDown and IsShiftKeyDown() then
        ns.Toggle()
      else
        ns.Plan.Toggle()
      end
    end)
    mapButton:SetScript("OnDragStart", function(self)
      self:SetScript("OnUpdate", function()
        local mx, my = Minimap:GetCenter()
        local cx, cy = GetCursorPosition()
        local scale = Minimap:GetEffectiveScale()
        if not (mx and cx and scale and scale > 0) then return end
        ns.db.minimapAngle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
        placeMapButton()
      end)
    end)
    mapButton:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    mapButton:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      GameTooltip:AddLine("|cff33d6ffLevel|rPilot", 1, 1, 1)
      GameTooltip:AddLine("Click: the plan", 1, 1, 1)
      GameTooltip:AddLine("Shift-click: show or hide the guide", 1, 1, 1)
      GameTooltip:AddLine("Right-click: settings", 1, 1, 1)
      GameTooltip:AddLine("Drag: move around the minimap", 0.6, 0.6, 0.6)
      GameTooltip:Show()
    end)
    mapButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  placeMapButton()
  mapButton:Show()
end

--- A question with two buttons near the top of the screen, such as a friend's suggestion.
--- It goes away by itself after a minute, which counts as no answer.
function UI.Ask(title, detail, onAccept, onDecline)
  if not asker then
    asker = CreateFrame("Frame", "LevelPilotAsk", UIParent)
    asker:SetSize(380, 104)
    asker:SetPoint("TOP", UIParent, "TOP", 0, -220)
    asker:SetFrameStrata("DIALOG")
    asker:EnableMouse(true)
    asker:SetMovable(true)
    asker:SetClampedToScreen(true)
    asker:RegisterForDrag("LeftButton")
    asker:SetScript("OnDragStart", asker.StartMoving)
    asker:SetScript("OnDragStop", asker.StopMovingOrSizing)
    UI.Skin(asker, 0.97)
    local bar = asker:CreateTexture(nil, "BORDER")
    bar:SetPoint("TOPLEFT", 1, -1)
    bar:SetPoint("TOPRIGHT", -1, -1)
    bar:SetHeight(3)
    bar:SetColorTexture(MOVE[1], MOVE[2], MOVE[3], 1)
    local brand = asker:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    brand:SetPoint("TOPLEFT", 14, -12)
    brand:SetText("|cff33d6ffLevel|rPilot  party suggestion")
    asker.title = asker:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    asker.title:SetPoint("TOPLEFT", 14, -28)
    asker.title:SetWidth(352)
    asker.title:SetJustifyH("LEFT")
    asker.title:SetWordWrap(false)
    asker.title:SetTextColor(1, 1, 1)
    asker.detail = asker:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    asker.detail:SetPoint("TOPLEFT", asker.title, "BOTTOMLEFT", 0, -4)
    asker.detail:SetWidth(352)
    asker.detail:SetJustifyH("LEFT")
    asker.detail:SetTextColor(0.75, 0.75, 0.75)
    asker.accept = CreateFrame("Button", nil, asker, "UIPanelButtonTemplate")
    asker.accept:SetSize(150, 24)
    asker.accept:SetPoint("BOTTOMLEFT", 14, 12)
    asker.accept:SetText("Accept: go there")
    asker.decline = CreateFrame("Button", nil, asker, "UIPanelButtonTemplate")
    asker.decline:SetSize(110, 24)
    asker.decline:SetPoint("BOTTOMRIGHT", -14, 12)
    asker.decline:SetText("Decline")
    asker.accept:SetScript("OnClick", function()
      asker:Hide()
      local fn = asker.onAccept
      asker.onAccept, asker.onDecline = nil, nil
      if fn then ns.Safe(fn) end
      ns.Planner.Rebuild()
      UI.Refresh()
    end)
    asker.decline:SetScript("OnClick", function()
      asker:Hide()
      local fn = asker.onDecline
      asker.onAccept, asker.onDecline = nil, nil
      if fn then ns.Safe(fn) end
    end)
    asker:SetScript("OnUpdate", function(self, elapsed)
      self.age = (self.age or 0) + elapsed
      if self.age > 60 then
        self.onAccept, self.onDecline = nil, nil
        self:Hide()
      end
    end)
  end
  asker.title:SetText(title or "")
  asker.detail:SetText(detail or "")
  asker.onAccept, asker.onDecline = onAccept, onDecline
  asker.age = 0
  asker:Show()
  if ns.db.sound and SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_SELECT then PlaySound(SOUNDKIT.IG_QUEST_LIST_SELECT) end
  UI.asker = asker
end

--- A new step is on show: flash the frame and make a sound, so it isn't missed.
--- The quest selected in the game's own quest log, whichever kind of log this client has.
local function logSelection()
  local questId
  if QuestMapFrame_GetDetailQuestID then
    local ok, id = pcall(QuestMapFrame_GetDetailQuestID)
    if ok and type(id) == "number" and id > 0 then questId = id end
  end
  if not questId and C_QuestLog and C_QuestLog.GetSelectedQuest then
    local ok, id = pcall(C_QuestLog.GetSelectedQuest)
    if ok and type(id) == "number" and id > 0 then questId = id end
  end
  if not questId and GetQuestLogSelection then
    local ok, index = pcall(GetQuestLogSelection)
    if ok and type(index) == "number" and index > 0 then
      if C_QuestLog and C_QuestLog.GetInfo then
        local fine, info = pcall(C_QuestLog.GetInfo, index)
        if fine and type(info) == "table" and not info.isHeader then questId = info.questID end
      end
      if not questId and GetQuestLogTitle then
        local fine, _, _, _, isHeader, _, _, _, id = pcall(GetQuestLogTitle, index)
        if fine and not isHeader and type(id) == "number" and id > 0 then questId = id end
      end
    end
  end
  if type(questId) ~= "number" or questId <= 0 then return nil end
  return questId, ns.Data.Quest.name(questId)
end

--- A button beside the game's quest log: pin the quest that is selected there.
local logButton
function UI.HookQuestLog()
  if logButton then return end
  local host = (type(QuestLogFrame) == "table" and QuestLogFrame.GetObjectType and QuestLogFrame)
    or (type(QuestMapFrame) == "table" and QuestMapFrame.GetObjectType and QuestMapFrame) or nil
  if not host then return end
  logButton = CreateFrame("Button", nil, host)
  logButton:SetSize(210, 24)
  logButton:SetFrameStrata("HIGH")
  -- Outside the log's right edge, so it never covers the log's own buttons.
  logButton:SetPoint("TOPLEFT", host, "TOPRIGHT", host == QuestLogFrame and -30 or 4, -44)
  UI.Skin(logButton, 0.95)
  local glow = logButton:CreateTexture(nil, "HIGHLIGHT")
  glow:SetAllPoints()
  glow:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.18)
  logButton.label = text(logButton, "GameFontNormalSmall", 198)
  logButton.label:SetPoint("LEFT", 8, 0)
  logButton:SetScript("OnClick", function(self)
    if not self.questId then return end
    if Planner.Pinned() == self.questId then Planner.Pin(nil) else Planner.Pin(self.questId, self.title) end
    self.since = 1 -- show the new state at once
  end)
  logButton:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
    GameTooltip:AddLine("LevelPilot", ACCENT[1], ACCENT[2], ACCENT[3])
    GameTooltip:AddLine("Sends the quest selected in your log to the arrow. It stays on that quest until its work "
      .. "is done; what is far from it waits, hand-ins included.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  logButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
  logButton:SetScript("OnUpdate", function(self, elapsed)
    self.since = (self.since or 1) + elapsed
    if self.since < 0.25 then return end
    self.since = 0
    local questId, title = logSelection()
    self.questId, self.title = questId, title
    if not questId or not ns.ready or not ns.db.shown then
      self.label:SetText("|cff33d6ffLevel|rPilot  |cff8c8c8cselect a quest|r")
    elseif Planner.Pinned() == questId then
      self.label:SetText("|cff33d6ffLevel|rPilot  |cffffd100pinned|r  |cffc8c8c8click to release|r")
    else
      self.label:SetText("|cff33d6ffLevel|rPilot  |cffffffffdo this quest first|r")
    end
  end)
end

--- A short list of the quests that can be pinned, opened from the quest name on the guide.
local picker
function UI.Pick()
  if not frame then return end
  if picker and picker:IsShown() then picker:Hide() return end
  if not picker then
    picker = CreateFrame("Frame", nil, UIParent)
    picker:SetFrameStrata("DIALOG")
    picker:SetWidth(WIDTH)
    picker:EnableMouse(true)
    UI.Skin(picker, 0.96)
    picker.title = text(picker, "GameFontNormalSmall", WIDTH - 2 * PAD)
    picker.title:SetPoint("TOPLEFT", PAD, -7)
    picker.rows = {}
  end
  local choices = Planner.Choices(16)
  local pinnedId = Planner.Pinned()
  local lines = {}
  if pinnedId then lines[#lines + 1] = { release = true } end
  for _, choice in ipairs(choices) do lines[#lines + 1] = choice end
  lines[#lines + 1] = { close = true }
  picker.title:SetText(#choices > 0 and "|cffffd100DO WHICH QUEST FIRST?|r" or "|cffffd100No quests to choose from here.|r")
  for index, line in ipairs(lines) do
    local row = picker.rows[index]
    if not row then
      row = CreateFrame("Button", nil, picker)
      row:SetSize(WIDTH - 12, ROW + 2)
      local glow = row:CreateTexture(nil, "HIGHLIGHT")
      glow:SetAllPoints()
      glow:SetColorTexture(1, 1, 1, 0.09)
      row.right = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
      row.right:SetPoint("RIGHT", -4, 0)
      row.label = text(row, "GameFontHighlightSmall", WIDTH - 12 - 70)
      row.label:SetPoint("LEFT", 6, 0)
      row:SetScript("OnClick", function(self)
        local chosen = self.line
        picker:Hide()
        if chosen.release then Planner.Pin(nil) elseif chosen.questId then Planner.Pin(chosen.questId, chosen.title) end
      end)
      picker.rows[index] = row
    end
    row.line = line
    row:SetPoint("TOPLEFT", 6, -24 - (index - 1) * (ROW + 2))
    if line.release then
      row.label:SetText("|cff55ff55Let LevelPilot choose again|r")
      row.right:SetText("")
    elseif line.close then
      row.label:SetText("|cff8c8c8cClose|r")
      row.right:SetText("")
    else
      local state = line.kind == "accept" and "|cff9fd3ffpick up|r  " or line.kind == "turnin" and "|cff55ff55hand in|r  " or ""
      row.label:SetText((line.questId == pinnedId and "|cffffd100> |r" or "") .. state .. (line.title or "?"))
      row.right:SetText(line.distance and formatDistance(line.distance) or "far")
    end
    row:Show()
  end
  for index = #lines + 1, #picker.rows do picker.rows[index]:Hide() end
  picker:SetHeight(24 + #lines * (ROW + 2) + 6)
  picker:ClearAllPoints()
  picker:SetPoint("TOPLEFT", frame, "TOPRIGHT", 4, 0)
  picker:Show()
end

function UI.OnStepChanged(step)
  if not frame or not step or not ns.db.shown then return end
  UI.Announce(ns.Guide.Instruction(step))
  if flash.animation then
    flash.animation:Stop()
    flash.animation:Play()
  end
  if ns.db.sound and SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_SELECT then
    PlaySound(SOUNDKIT.IG_QUEST_LIST_SELECT)
  end
  lastMacro = nil
end
