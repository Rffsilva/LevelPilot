-- LevelPilot: Options
-- A small settings window. /lp options, or the cog on the guide frame.

local ADDON, ns = ...

local Options = {}
ns.Options = Options

local panel
local refreshers = {}

local function refresh()
  for _, fn in ipairs(refreshers) do fn() end
end

local function label(parent, textValue, font)
  local fontString = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
  fontString:SetJustifyH("LEFT")
  fontString:SetText(textValue)
  return fontString
end

local function checkbox(parent, y, key, title, hint, onChange)
  local box = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  box:SetSize(24, 24)
  box:SetPoint("TOPLEFT", 16, y)
  local caption = label(parent, title)
  caption:SetPoint("LEFT", box, "RIGHT", 4, 1)
  if hint then
    local note = label(parent, hint, "GameFontDisableSmall")
    note:SetPoint("TOPLEFT", caption, "BOTTOMLEFT", 0, -1)
    note:SetWidth(370)
    note:SetJustifyV("TOP")
  end
  box:SetScript("OnClick", function(self)
    ns.db[key] = self:GetChecked() and true or false
    if onChange then onChange() end
    ns.RequestRebuild()
    ns.UI.Refresh()
  end)
  refreshers[#refreshers + 1] = function() box:SetChecked(ns.db[key] and true or false) end
  return box
end

--- A row with a caption and a button that steps through `choices` ({ value, text } pairs).
local function cycle(parent, y, key, title, choices, onChange)
  local caption = label(parent, title)
  caption:SetPoint("TOPLEFT", 20, y - 5)
  local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  button:SetSize(130, 22)
  button:SetPoint("TOPRIGHT", -18, y)

  local function index()
    for i, choice in ipairs(choices) do
      if choice[1] == ns.db[key] then return i end
    end
    return 1
  end
  local function show() button:SetText(choices[index()][2]) end

  button:SetScript("OnClick", function()
    local nextIndex = index() % #choices + 1
    ns.db[key] = choices[nextIndex][1]
    show()
    if onChange then onChange() end
    ns.RequestRebuild()
    ns.UI.Refresh()
  end)
  refreshers[#refreshers + 1] = show
  return button
end

local WIDTH, HEIGHT = 430, 460
local pages, tabs = {}, {}
local selected = 1

local function select(index)
  selected = index
  for i, page in ipairs(pages) do
    page:SetShown(i == index)
    local tab = tabs[i]
    tab.line:SetShown(i == index)
    tab.label:SetTextColor(i == index and 1 or 0.62, i == index and 1 or 0.62, i == index and 1 or 0.62)
  end
  refresh()
end

--- A page of settings with its tab along the top. Returns the page to put controls on.
local function addPage(name, blurb)
  local index = #pages + 1
  local count = 5
  local tabWidth = (WIDTH - 2) / count

  local tab = CreateFrame("Button", nil, panel)
  tab:SetSize(tabWidth, 26)
  tab:SetPoint("TOPLEFT", 1 + (index - 1) * tabWidth, -32)
  local glow = tab:CreateTexture(nil, "HIGHLIGHT")
  glow:SetAllPoints()
  glow:SetColorTexture(1, 1, 1, 0.07)
  tab.label = tab:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  tab.label:SetPoint("CENTER", 0, 0)
  tab.label:SetText(name)
  tab.line = tab:CreateTexture(nil, "OVERLAY")
  tab.line:SetPoint("BOTTOMLEFT", 6, 0)
  tab.line:SetPoint("BOTTOMRIGHT", -6, 0)
  tab.line:SetHeight(2)
  tab.line:SetColorTexture(0.2, 0.84, 1, 1)
  tab:SetScript("OnClick", function() select(index) end)
  tabs[index] = tab

  local page = CreateFrame("Frame", nil, panel)
  page:SetPoint("TOPLEFT", 0, -60)
  page:SetPoint("BOTTOMRIGHT", 0, 0)
  local intro = label(page, blurb, "GameFontDisableSmall")
  intro:SetPoint("TOPLEFT", 20, -10)
  intro:SetWidth(WIDTH - 40)
  pages[index] = page
  return page, -34
end

local function button(parent, x, y, width, textValue, onClick)
  local control = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  control:SetSize(width, 22)
  control:SetPoint("TOPLEFT", x, y)
  control:SetText(textValue)
  control:SetScript("OnClick", onClick)
  return control
end

local function create()
  panel = CreateFrame("Frame", "LevelPilotOptions", UIParent)
  panel:SetSize(WIDTH, HEIGHT)
  panel:SetPoint("CENTER")
  panel:SetFrameStrata("DIALOG")
  panel:SetMovable(true)
  panel:EnableMouse(true)
  panel:SetClampedToScreen(true)
  panel:RegisterForDrag("LeftButton")
  panel:SetScript("OnDragStart", panel.StartMoving)
  panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
  panel:Hide()
  -- Not added to UISpecialFrames: an addon writing to that list taints the Escape key's own code
  -- and can stop the game menu from opening. Close with the X instead.

  ns.UI.Skin(panel, 0.97)
  local bar = panel:CreateTexture(nil, "BORDER")
  bar:SetPoint("TOPLEFT", 1, -1)
  bar:SetPoint("TOPRIGHT", -1, -1)
  bar:SetHeight(30)
  bar:SetColorTexture(0.2, 0.84, 1, 0.14)
  local strip = panel:CreateTexture(nil, "BORDER")
  strip:SetPoint("TOPLEFT", 1, -31)
  strip:SetPoint("TOPRIGHT", -1, -31)
  strip:SetHeight(28)
  strip:SetColorTexture(1, 1, 1, 0.04)
  local under = panel:CreateTexture(nil, "ARTWORK")
  under:SetPoint("TOPLEFT", 1, -59)
  under:SetPoint("TOPRIGHT", -1, -59)
  under:SetHeight(1)
  under:SetColorTexture(0.2, 0.84, 1, 0.35)

  local title = label(panel, "|cff33d6ffLevel|rPilot  |cff8c8c8csettings|r", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 14, -8)
  local version = label(panel, "version " .. tostring(ns.version or "?"), "GameFontDisableSmall")
  version:SetPoint("TOPRIGHT", -34, -11)

  local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 1, 1)

  local STEP = 42
  local page, y

  -- 1. The guide frame itself.
  page, y = addPage("Guide", "The frame with the arrow: what it shows and how it behaves.")
  checkbox(page, y, "shown", "Show the guide", "The arrow and the quest list. Off: only the plan, from the minimap button or /lp plan.")
  y = y - STEP
  checkbox(page, y, "mini", "Minimised: one line with the instruction and the distance")
  y = y - 30
  checkbox(page, y, "showNext", "Show what comes next", "A short list of the following steps under the arrow.")
  y = y - STEP
  checkbox(page, y, "announce", "Show each instruction on screen", "A large prompt when the next step changes.")
  y = y - STEP
  checkbox(page, y, "mapPin", "Mark the spot on the world map", "A star where the arrow is leading you, numbers for what follows.")
  y = y - STEP
  checkbox(page, y, "sound", "Sound when the step changes")
  y = y - 30
  checkbox(page, y, "locked", "Lock the frame in place")
  y = y - 30
  checkbox(page, y, "minimap", "Minimap button", nil, function() ns.UI.MinimapButton() end)
  y = y - 38
  cycle(page, y, "nextCount", "Steps in the list", {
    { 3, "3" }, { 4, "4" }, { 5, "5" }, { 1, "1" }, { 2, "2" },
  })
  y = y - 30
  cycle(page, y, "scale", "Size", {
    { 1, "Normal" }, { 1.15, "Large" }, { 1.3, "Huge" }, { 0.85, "Small" },
  }, function() ns.UI.ApplyPosition() end)
  y = y - 38
  button(page, 18, y, 180, "Reset frame position", function() ns.UI.ResetPosition() end)

  -- 2. Which quests, and in what order.
  page, y = addPage("Quests", "Which quests the guide picks, and what it does at a quest giver.")
  cycle(page, y, "killPriority", "Kill quests first", {
    { 1, "Off (nearest first)" }, { 2, "On" }, { 3, "Strongly" },
  })
  y = y - 30
  cycle(page, y, "maxAbove", "Pick up quests up to", {
    { 2, "2 levels above me" }, { 3, "3 levels above me" }, { 4, "4 levels above me" },
    { 0, "my level" }, { 1, "1 level above me" },
  })
  y = y - 38
  checkbox(page, y, "groupQuests", "Include group and elite quests", "Off: they are left until you are in a party.")
  y = y - STEP
  checkbox(page, y, "autoAccept", "Accept quests automatically", "Hold Shift while talking to stop it once.")
  y = y - STEP
  checkbox(page, y, "autoTurnIn", "Turn in quests automatically", "Stops when there is a reward to choose.")
  y = y - STEP - 4
  button(page, 18, y, 200, "Bring back skipped quests", function() ns.Unskip() end)

  -- 3. The plan: zones, dungeons, travel.
  page, y = addPage("Plan", "The fastest route: zones, dungeons and grinding, ranked by XP an hour.")
  checkbox(page, y, "planSteer", "Follow the fastest plan", "Suggests another zone or a dungeon when it pays clearly more XP an hour.",
    function() ns.RequestRebuild() end)
  y = y - STEP
  checkbox(page, y, "zoneAdvice", "Show zone advice on the guide", "The move button and the line of advice under the lists.")
  y = y - STEP
  checkbox(page, y, "errands", "Sell, repair and trainer stops", "Leads you to a vendor when your bags are full or your gear is breaking.",
    function() ns.RequestRebuild() end)
  y = y - STEP - 4
  local flights = label(page, "", "GameFontHighlightSmall")
  flights:SetPoint("TOPLEFT", 20, y)
  flights:SetWidth(WIDTH - 40)
  refreshers[#refreshers + 1] = function()
    local known, all = ns.Town.FlightsKnown()
    if (all or 0) == 0 then
      flights:SetText("")
    elseif known then
      flights:SetText(("|cffffd100Flight paths|r  you have %d of %d flight masters. Trips only count those."):format(known, all))
    else
      flights:SetText("|cffffd100Flight paths|r  not known yet: open any flight master's map once. Until then trips assume you have them all.")
    end
  end
  y = y - 40
  button(page, 18, y, 150, "Open the plan", function() ns.Plan.Toggle() end)
  button(page, 178, y, 190, "Open zones and cleanup", function() ns.Advisor.Toggle() end)

  -- 4. Playing with friends.
  page, y = addPage("Party", "Leveling with friends who also run LevelPilot.")
  checkbox(page, y, "party", "Party questing", "Favours shared quests and swaps progress with friends who run LevelPilot.",
    function() ns.RequestRebuild() end)
  y = y - STEP
  checkbox(page, y, "groupPlan", "Group plan in a party",
    "On: one shared plan and the same next quest for everyone. Off: your own plan.",
    function() ns.Plan.MarkDirty() ns.RequestRebuild() end)
  y = y - STEP - 6
  local heading = label(page, "|cffffd100Who is connected|r", "GameFontHighlightSmall")
  heading:SetPoint("TOPLEFT", 20, y)
  local status = label(page, "", "GameFontHighlightSmall")
  status:SetPoint("TOPLEFT", 20, y - 16)
  status:SetWidth(WIDTH - 40)
  status:SetJustifyV("TOP")
  status:SetSpacing(3)
  refreshers[#refreshers + 1] = function()
    local lines = ns.Party.Status and ns.Party.Status() or {}
    if #lines == 0 then
      status:SetText("|cff8c8c8cYou are not in a party. Everyone in the party should use the same version.|r")
    else
      status:SetText(table.concat(lines, "\n"))
    end
  end

  -- 5. The rest.
  page, y = addPage("Extras", "Small helpers that are not about the route.")
  checkbox(page, y, "gear", "Upgrade advice", "Marks upgrades on tooltips and says which quest reward to take.")
  y = y - STEP
  checkbox(page, y, "rares", "Rare mob alerts", "Shouts when a rare is in front of you.")
  y = y - STEP - 4
  local commands = label(page, "|cffffd100Commands|r\n/lp  help        /lp plan  the plan        /lp zones  zones and cleanup\n"
    .. "/lp group  /lp solo  plan mode        /lp party  who is connected\n/lp pin  choose a quest        /lp skip  /lp unskip        /lp options", "GameFontHighlightSmall")
  commands:SetPoint("TOPLEFT", 20, y)
  commands:SetWidth(WIDTH - 40)
  commands:SetSpacing(4)

  panel:SetScript("OnShow", function() select(selected) end)
  local elapsedTotal = 0
  panel:SetScript("OnUpdate", function(_, elapsed)
    elapsedTotal = elapsedTotal + elapsed
    if elapsedTotal >= 2 then
      elapsedTotal = 0
      ns.Safe(refresh)
    end
  end)
end

function Options.Toggle()
  if not panel then create() end
  panel:SetShown(not panel:IsShown())
end
