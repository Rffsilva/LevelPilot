-- LevelPilot: Gear
-- "Is this better than what I'm wearing?" A rough answer from the item's stats and what the
-- class cares about while levelling: a line on item tooltips, a shout when an upgrade lands in
-- the bags, and which quest reward to take. Nothing is equipped or chosen for the player.

local ADDON, ns = ...

local Gear = {}
ns.Gear = Gear

-- What a point of each stat is worth while levelling. Rough on purpose: good enough to tell a
-- clear upgrade from a sidegrade.
local S, A, ST, I, SP = "ITEM_MOD_STRENGTH_SHORT", "ITEM_MOD_AGILITY_SHORT", "ITEM_MOD_STAMINA_SHORT",
  "ITEM_MOD_INTELLECT_SHORT", "ITEM_MOD_SPIRIT_SHORT"
local DPS, ARMOR = "ITEM_MOD_DAMAGE_PER_SECOND_SHORT", "RESISTANCE0_NAME"
local AP, POWER = "ITEM_MOD_ATTACK_POWER_SHORT", "ITEM_MOD_SPELL_POWER_SHORT"

local WEIGHTS = {
  WARRIOR = { [S] = 1, [A] = 0.6, [ST] = 0.7, [DPS] = 4, [AP] = 0.5, [ARMOR] = 0.02 },
  PALADIN = { [S] = 1, [ST] = 0.7, [I] = 0.4, [A] = 0.3, [DPS] = 3.5, [AP] = 0.5, [ARMOR] = 0.02 },
  HUNTER = { [A] = 1, [ST] = 0.6, [I] = 0.3, [DPS] = 3, [AP] = 0.5, [ARMOR] = 0.01 },
  ROGUE = { [A] = 1, [S] = 0.6, [ST] = 0.5, [DPS] = 4, [AP] = 0.5, [ARMOR] = 0.01 },
  PRIEST = { [I] = 1, [SP] = 0.8, [ST] = 0.6, [POWER] = 1, [ARMOR] = 0.01 },
  MAGE = { [I] = 1, [ST] = 0.6, [SP] = 0.5, [POWER] = 1, [ARMOR] = 0.01 },
  WARLOCK = { [I] = 0.9, [ST] = 0.8, [SP] = 0.4, [POWER] = 1, [ARMOR] = 0.01 },
  SHAMAN = { [I] = 0.7, [S] = 0.7, [A] = 0.5, [ST] = 0.6, [DPS] = 3, [POWER] = 0.6, [ARMOR] = 0.015 },
  DRUID = { [I] = 0.7, [A] = 0.7, [S] = 0.7, [ST] = 0.6, [SP] = 0.4, [POWER] = 0.6, [ARMOR] = 0.015 },
}
local DEFAULT = { [S] = 0.7, [A] = 0.7, [ST] = 0.7, [I] = 0.7, [SP] = 0.4, [DPS] = 3, [ARMOR] = 0.015 }

-- Heaviest armour a class wears: 1 cloth, 2 leather, 3 mail, 4 plate. { before level 40, from 40 }.
local ARMOR_TYPE = {
  WARRIOR = { 3, 4 }, PALADIN = { 3, 4 }, HUNTER = { 2, 3 }, SHAMAN = { 2, 3 },
  ROGUE = { 2, 2 }, DRUID = { 2, 2 }, PRIEST = { 1, 1 }, MAGE = { 1, 1 }, WARLOCK = { 1, 1 },
}

-- Equip location -> inventory slots it can go in.
local SLOTS = {
  INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 },
  INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 },
  INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 },
  INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 },
  INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 },
  INVTYPE_HOLDABLE = { 17 }, INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 },
}

local ARMOR_CLASS, WEAPON_CLASS = 4, 2
local MIN_GAIN = 0.05 -- an "upgrade" is at least this much better

local function classFile()
  return select(2, UnitClass("player")) or "NONE"
end

local function itemInfo(link)
  local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if not get then return nil end
  return get(link)
end

local function itemStats(link)
  local get = (C_Item and C_Item.GetItemStats) or GetItemStats
  if not get then return nil end
  local ok, stats = pcall(get, link)
  return ok and type(stats) == "table" and stats or nil
end

--- What an item is worth to this class, or nil when it can't be told.
function Gear.Score(link)
  local stats = itemStats(link)
  if not stats then return nil end
  local weights = WEIGHTS[classFile()] or DEFAULT
  local total = 0
  for stat, amount in pairs(stats) do
    if type(amount) == "number" then total = total + amount * (weights[stat] or 0) end
  end
  return total
end

--- Compare an item with what is worn.
---@return number? gain Fraction better than the worn item (1 = slot is empty); nil when it
---  is not wearable, not for this class, or can't be judged.
---@return string? note
function Gear.Upgrade(link)
  if not link then return nil end
  local name, _, _, _, minLevel, _, _, _, equipLoc, _, _, itemClass, itemSubClass = itemInfo(link)
  if not name then return nil end
  local slots = SLOTS[equipLoc or ""]
  if not slots then return nil end
  local level = UnitLevel("player") or 1
  if type(minLevel) == "number" and minLevel > level then return nil end

  local class = classFile()
  if itemClass == ARMOR_CLASS and type(itemSubClass) == "number" and itemSubClass >= 1 and itemSubClass <= 4 then
    local limit = ARMOR_TYPE[class]
    if limit and itemSubClass > limit[level >= 40 and 2 or 1] then return nil end
  elseif itemClass == ARMOR_CLASS and equipLoc == "INVTYPE_SHIELD"
    and class ~= "WARRIOR" and class ~= "PALADIN" and class ~= "SHAMAN" then
    return nil
  end

  local score = Gear.Score(link)
  if not score or score <= 0 then return nil end

  -- Against the weakest thing it could replace. A two-hander replaces both hands.
  local worn
  if equipLoc == "INVTYPE_2HWEAPON" then
    worn = 0
    for slot = 16, 17 do
      local equipped = GetInventoryItemLink("player", slot)
      if equipped then worn = worn + (Gear.Score(equipped) or 0) end
    end
  else
    for _, slot in ipairs(slots) do
      local equipped = GetInventoryItemLink("player", slot)
      local value = equipped and (Gear.Score(equipped) or 0) or 0
      if not worn or value < worn then worn = value end
    end
  end
  if not worn then return nil end
  if GetInventoryItemLink("player", slots[1]) == link then return nil end

  local note = itemClass == WEAPON_CLASS and "if you can use it" or nil
  if worn <= 0 then return 1, note end
  return (score - worn) / worn, note
end

--------------------------------------------------------------------------------
-- Tooltips
--------------------------------------------------------------------------------

local function onTooltipItem(tooltip)
  if not ns.db or not ns.db.gear or not tooltip or not tooltip.GetItem then return end
  local ok, _, link = pcall(tooltip.GetItem, tooltip)
  if not ok or not link then return end
  local gain, note = Gear.Upgrade(link)
  if not gain or gain < MIN_GAIN then return end
  local text = gain >= 1 and "LevelPilot: upgrade (that slot is empty or much weaker)"
    or ("LevelPilot: upgrade, about +%d%%"):format(gain * 100)
  tooltip:AddLine(text .. (note and ("  (" .. note .. ")") or ""), 0.2, 1, 0.3)
end

function Gear.HookTooltips()
  if type(TooltipDataProcessor) == "table" and TooltipDataProcessor.AddTooltipPostCall
    and type(Enum) == "table" and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip)
      if tooltip == GameTooltip or tooltip == ItemRefTooltip then ns.Safe(onTooltipItem, tooltip) end
    end)
  elseif GameTooltip and GameTooltip.HookScript and GameTooltip.HasScript
    and GameTooltip:HasScript("OnTooltipSetItem") then
    GameTooltip:HookScript("OnTooltipSetItem", function(tooltip) ns.Safe(onTooltipItem, tooltip) end)
  end
end

--------------------------------------------------------------------------------
-- Upgrades landing in the bags
--------------------------------------------------------------------------------

local seen = {}

local function scanBags()
  if not ns.ready or not ns.db.gear then return end
  local getLink = (C_Container and C_Container.GetContainerItemLink) or GetContainerItemLink
  local getSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
  if not getLink or not getSlots then return end
  local first = next(seen) == nil and not Gear.primed
  for bag = 0, 4 do
    for slot = 1, getSlots(bag) or 0 do
      local link = getLink(bag, slot)
      if link and not seen[link] then
        seen[link] = true
        -- What was already in the bags at login is old news.
        if not first then
          local gain, note = Gear.Upgrade(link)
          if gain and gain >= MIN_GAIN then
            ns.Print(("upgrade in your bags: %s%s. Equip it."):format(link, note and (" (" .. note .. ")") or ""))
            ns.UI.Announce("Upgrade in your bags", (itemInfo(link)) or "Equip it")
          end
        end
      end
    end
  end
  Gear.primed = true
end
ns.On("BAG_UPDATE_DELAYED", function() ns.Safe(scanBags) end)

--------------------------------------------------------------------------------
-- Quest rewards
--------------------------------------------------------------------------------

--- Which of the offered rewards to take, and why. Advice only.
function Gear.AdviseReward(retried)
  if not ns.db or not ns.db.gear or not GetNumQuestChoices or not GetQuestItemLink then return end
  local count = GetNumQuestChoices() or 0
  if count <= 1 then return end
  local bestGain, bestGainLink, bestPrice, bestPriceLink, missing = 0, nil, 0, nil, false
  for index = 1, count do
    local link = GetQuestItemLink("choice", index)
    if not link then
      missing = true
    else
      local gain = Gear.Upgrade(link)
      if gain and gain > bestGain then bestGain, bestGainLink = gain, link end
      local price = select(11, itemInfo(link))
      if type(price) == "number" and price > bestPrice then bestPrice, bestPriceLink = price, link end
    end
  end
  if missing and not retried then
    C_Timer.After(0.6, function() Gear.AdviseReward(true) end) -- the client was still loading the items
    return
  end
  if bestGainLink and bestGain >= MIN_GAIN then
    ns.Print(("take %s: the best upgrade for you."):format(bestGainLink))
    ns.UI.Announce("Take " .. (itemInfo(bestGainLink) or "the upgrade"), "The best upgrade for you")
  elseif bestPriceLink then
    ns.Print(("none of these is an upgrade. %s sells for the most."):format(bestPriceLink))
    ns.UI.Announce("Take " .. (itemInfo(bestPriceLink) or "any"), "No upgrade here: this one sells for the most")
  end
end
ns.On("QUEST_COMPLETE", function() ns.Safe(Gear.AdviseReward) end)
