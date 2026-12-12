-- LevelPilot: Party
-- Questing together. The game only tells an addon about its own character's finished quests,
-- so party members who also run LevelPilot ask each other: "which of these have you done, and
-- which are you on?" The answers steer the guide towards quests the party can do together and
-- away from ones a friend has already finished. Members without the addon are still checked
-- for the quests in the player's own log, which the game does expose.

local ADDON, ns = ...

local Party = {}
ns.Party = Party

local PREFIX = "LevelPilot"
ns.version = "3.4.0"
local MAX_IDS = 150          -- quests asked about at once
local PER_MESSAGE = 40       -- ids in one addon message (the game caps a message at 255 bytes)
local MESSAGE_BYTES = 240    -- how long a packed message may get
local SEND_GAP = 0.3         -- seconds between messages, to stay under the game's throttle
local ASK_EVERY = 45         -- seconds before asking the party again
local STALE = 900            -- seconds an answer is trusted

local peers = {}             -- name -> { level, status = { [questId] = "d"|"l"|"c"|"n" }, at }
local outbox = {}
local sending = false
local lastAsked, lastSignature = 0, nil
Party.peers = peers

--- Names come in several spellings here: "Anna", "Anna-Realm", and on this game a first name
--- with a surname, "Anna Brightwood", in messages while the party list says "Anna". Everyone is
--- known by the first word of their name.
local function shortName(name)
  if type(name) ~= "string" then return nil end
  return name:match("^[^%-%s]+") or name
end

local function squash(name)
  return type(name) == "string" and name:gsub("[%-%s]", ""):lower() or nil
end

--- Which party member sent this? Matched against every spelling the game gives for each member.
local function whoSent(sender)
  local want, first = squash(sender), shortName(sender)
  local loose
  for index = 0, 4 do
    local unit = index == 0 and "player" or ("party" .. index)
    local ok, name, realm = pcall(UnitName, unit)
    if ok and type(name) == "string" and not (issecretvalue and issecretvalue(name)) then
      local key = shortName(name)
      if squash(name) == want or (type(realm) == "string" and squash(name .. realm) == want) then return key end
      if GetUnitName then
        local fine, full = pcall(GetUnitName, unit, true)
        if fine and squash(full) == want then return key end
      end
      if key == first then loose = loose or key end
    end
  end
  return loose or first
end

--- A short diary of what was sent and heard, kept with the settings: when the party sync does
--- not work it says where it stops. Only message kinds, names and result codes; no quest lists.
local LOG_MAX = 160
local lastLine, repeats
local function note(text)
  if not ns.db then return end
  local log = ns.db.syncLog
  if type(log) ~= "table" then
    log = {}
    ns.db.syncLog = log
  end
  if text == lastLine and #log > 0 then
    repeats = (repeats or 1) + 1
    log[#log] = ("%s  x%d"):format(lastLine, repeats)
    return
  end
  lastLine, repeats = text, nil
  log[#log + 1] = ("%s %s"):format(date and date("%H:%M:%S") or "", text)
  while #log > LOG_MAX do table.remove(log, 1) end
end
Party.Note_ = note

local function describe(value)
  if value == nil then return "nil" end
  local ok, text = pcall(tostring, value)
  return ok and (type(value) .. ":" .. text) or "?"
end

--- Who the game says is here, exactly as it says it.
local function noteRoster(why)
  local parts = {}
  for index = 1, 4 do
    local ok, name, realm = pcall(UnitName, "party" .. index)
    if ok and name then parts[#parts + 1] = ("%s/%s"):format(tostring(name), tostring(realm)) end
  end
  local ok, me, myRealm = pcall(UnitName, "player")
  note(("%s: me=%s/%s party=[%s] inGroup=%s raid=%s api=%s/%s v=%s"):format(why, tostring(ok and me), tostring(ok and myRealm),
    table.concat(parts, ", "), tostring(IsInGroup and IsInGroup()), tostring(IsInRaid and IsInRaid()),
    (C_ChatInfo and C_ChatInfo.SendAddonMessage) and "C" or (SendAddonMessage and "legacy" or "none"),
    (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) and "C" or (RegisterAddonMessagePrefix and "legacy" or "none"),
    tostring(ns.version or "?")))
end

--- The player's name the way party members are named here: without a realm.
local function myName() return shortName(UnitName("player")) end
Party.Me = myName

local function inParty()
  return IsInGroup and IsInGroup() and not (IsInRaid and IsInRaid())
end

-- The game lets an addon send a short burst and then about one message a second; anything
-- over that is dropped without a word. So: a small allowance that refills, and a message the
-- game refuses is kept and tried again.
local BURST, REFILL = 6, 1.1 -- messages in a row, then seconds for each further one
local allowance, allowanceAt = BURST, 0
Party.sent, Party.refused = 0, 0

local function transmit(message)
  local fn = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage
  if not fn then
    note("send " .. message:sub(1, 1) .. ": no send function in this client")
    return true
  end
  local ok, result = pcall(fn, PREFIX, message, "PARTY")
  note(("send %s -> %s"):format(message:sub(1, 1), ok and describe(result) or ("ERROR " .. tostring(result))))
  if not ok then return true end -- a broken call will not get better by repeating it
  -- Only "too many messages, try later" is worth another go: newer clients answer with a result
  -- number (3 and 8 are the two throttles), older ones with false. Anything else counts as sent,
  -- so an answer this client words differently can never hold the queue up.
  local results = type(Enum) == "table" and Enum.SendAddonMessageResult or nil
  local throttled = result == false
    or result == (results and results.AddonMessageThrottle or 3)
    or result == (results and results.ChannelThrottle or 8)
  return not throttled
end

local refusedSame = 0

local function send(text)
  outbox[#outbox + 1] = text
  if sending then return end
  sending = true
  local function pump()
    if not inParty() then
      for index = #outbox, 1, -1 do outbox[index] = nil end
      sending = false
      return
    end
    local now = GetTime()
    allowance = math.min(BURST, allowance + (now - allowanceAt) / REFILL)
    allowanceAt = now
    local wait = SEND_GAP
    if allowance < 1 then
      wait = REFILL
    elseif outbox[1] then
      allowance = allowance - 1
      -- Whatever goes wrong in there, the queue must keep moving.
      local fine, delivered = pcall(transmit, outbox[1])
      if not fine or delivered then
        table.remove(outbox, 1)
        Party.sent = Party.sent + 1
        refusedSame = 0
      else
        Party.refused = Party.refused + 1
        refusedSame = refusedSame + 1
        allowance, wait = 0, 2
        REFILL = math.min(2, REFILL + 0.1) -- the game wants it slower than assumed: slow down for good
        if refusedSame >= 6 then
          -- Refused six times in a row: not a throttle. Move on instead of blocking everything behind it.
          table.remove(outbox, 1)
          refusedSame = 0
        end
      end
    end
    if #outbox > 0 then C_Timer.After(wait, pump) else sending = false end
  end
  pump()
end

local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"
local function encode(number)
  local out = ""
  repeat
    local digit = number % 36
    out = DIGITS:sub(digit + 1, digit + 1) .. out
    number = (number - digit) / 36
  until number == 0
  return out
end

--------------------------------------------------------------------------------
-- Asking and answering
--------------------------------------------------------------------------------

--- The quests worth asking the party about: what is in the log and what the guide may offer.
local function wanted()
  local ids, seen = {}, {}
  local function add(questId)
    if questId and not seen[questId] and #ids < MAX_IDS then
      seen[questId] = true
      ids[#ids + 1] = questId
    end
  end
  for _, quest in ipairs(ns.Planner.log or {}) do add(quest.id) end
  for _, step in ipairs(ns.Planner.ranked or {}) do
    if step.kind == "accept" and (step.score or 1e9) < 6000 then add(step.questId) end
  end
  table.sort(ids)
  return ids
end

--- Ask the party about the current set of quests, when it changed or enough time has passed.
function Party.Ask(force)
  if not ns.ready or not ns.db.party or not inParty() then return end
  local ids = wanted()
  if #ids == 0 then return end
  local signature = table.concat(ids, ",")
  local now = GetTime()
  if not force and (now - lastAsked < ASK_EVERY) then return end
  if not force and signature == lastSignature and now - lastAsked < STALE / 2 then return end
  lastAsked, lastSignature = now, signature

  send(("H:%d"):format(UnitLevel("player") or 1))
  for first = 1, #ids, PER_MESSAGE do
    local parts = {}
    for index = first, math.min(#ids, first + PER_MESSAGE - 1) do parts[#parts + 1] = encode(ids[index]) end
    send("Q:" .. table.concat(parts, ","))
  end
end

local function answer(list)
  local inLog = {}
  for _, quest in ipairs(ns.Planner.log or {}) do inLog[quest.id] = quest.complete and "c" or "l" end
  local parts = {}
  for code in list:gmatch("[^,]+") do
    local questId = tonumber(code, 36)
    if questId then
      local status = inLog[questId] or (ns.Quests.IsCompleted(questId) and "d") or "n"
      parts[#parts + 1] = code .. ":" .. status
      if #parts >= 30 then
        send("R:" .. table.concat(parts, ","))
        parts = {}
      end
    end
  end
  if #parts > 0 then send("R:" .. table.concat(parts, ",")) end
end

local function peerFor(name)
  local peer = peers[name]
  if not peer then
    peer = { status = {} }
    peers[name] = peer
  end
  peer.at = GetTime()
  return peer
end

ns.On("CHAT_MSG_ADDON", function(_, prefix, text, channel, sender)
  if prefix ~= PREFIX then return end
  -- Values the game hides from addons can't be read: leave them alone.
  if issecretvalue and (issecretvalue(text) or issecretvalue(sender) or issecretvalue(channel)) then
    note("heard a message the game hides from addons")
    return
  end
  if type(text) ~= "string" or type(sender) ~= "string" then return end
  local name = whoSent(sender)
  local mine = name == myName()
  note(("heard %s from %s on %s%s%s"):format(text:sub(1, 1), sender, tostring(channel), mine and " (my own)" or "",
    (not ns.ready and " IGNORED: still loading") or (not ns.db.party and " IGNORED: party option off") or ""))
  if channel ~= "PARTY" or not ns.ready or not ns.db.party then return end
  if not name or mine then return end
  local kind, body = text:match("^(%u):(.*)$")
  if kind == "H" then
    peerFor(name).level = tonumber(body)
  elseif kind == "W" then
    -- The sender has no quest list from this player yet (it logged in late, or messages were lost).
    peerFor(name)
    local now = GetTime()
    if not Party.openForcedAt or now - Party.openForcedAt > 20 then
      Party.openForcedAt = now
      ns.Safe(Party.SendOpen, true)
    end
  elseif kind == "Q" then
    peerFor(name)
    ns.Safe(answer, body)
  elseif kind == "O" then
    -- Start of a member's list of quests they still have to do.
    local peer = peerFor(name)
    local level, need = body:match("^(%d+):(%d+)")
    peer.level, peer.need = tonumber(level) or peer.level, tonumber(need)
    peer.pending = {}
  elseif kind == "I" then
    local peer = peerFor(name)
    if peer.pending then
      for code in body:gmatch("[^,]+") do
        local questId = tonumber(code, 36)
        if questId then peer.pending[questId] = true end
      end
    end
  elseif kind == "J" then
    -- The same list packed: the first number as it is, each next one as the step up from the last.
    local peer = peerFor(name)
    if peer.pending then
      local questId
      for code in body:gmatch("[^,]+") do
        local value = tonumber(code, 36)
        if not value then break end
        questId = questId and (questId + value) or value
        peer.pending[questId] = true
      end
    end
  elseif kind == "E" then
    local peer = peerFor(name)
    if peer.pending then
      local got = 0
      for _ in pairs(peer.pending) do got = got + 1 end
      local expected = tonumber(body) or got
      peer.open, peer.pending, peer.openAt = peer.pending, nil, GetTime()
      -- Part of the list went missing on the way: use what came, and ask once more.
      peer.short = got < expected and ((peer.short or 0) + 1) or nil
      note(("list from %s: %d of %d quests"):format(name, got, expected))
      ns.Plan.MarkDirty()
      ns.RequestRebuild()
    end
  elseif kind == "T" then
    -- The step the sender's arrow is on: followed when the sender leads the plan.
    local code, what, where = body:match("^(%w+):(%a):?(%w*)$")
    local questId = code and tonumber(code, 36)
    if questId then
      peerFor(name).target = { id = questId, kind = what, at = GetTime(), map = where ~= "" and tonumber(where, 36) or nil }
    end
  elseif kind == "S" then
    -- A suggestion from a friend: a zone, a dungeon or killing mobs, with what it pays.
    local what, code, rate = body:match("^(%a):(%w+):(%w+)$")
    local id = code and tonumber(code, 36)
    if id and ns.ready then
      ns.Safe(Party.Suggested, name, { kind = what, id = id, rate = tonumber(rate, 36) or 0 })
    end
  elseif kind == "Y" then
    local answer, what, code = body:match("^(%d):(%a):(%w+)$")
    local id = code and tonumber(code, 36)
    if id then
      local label = Party.ShareLabel({ kind = what, id = id })
      if answer == "1" then
        ns.Print(("|cff55ff55%s is in:|r %s."):format(name, label))
        ns.UI.Announce(name .. " is in", label)
      else
        ns.Print(("%s declined: %s."):format(name, label))
      end
    end
  elseif kind == "A" then
    ns.Safe(Party.ReceivePlanOption, name, body)
  elseif kind == "G" then
    ns.Safe(Party.ReceivePlanBlock, name, body)
  elseif kind == "F" then
    ns.Safe(Party.ReceivePlanEnd, name, body)
  elseif kind == "R" then
    local peer = peerFor(name)
    for code, status in body:gmatch("([^,:]+):(%a)") do
      local questId = tonumber(code, 36)
      if questId then peer.status[questId] = status end
    end
    ns.RequestRebuild()
  end
end)

local function forgetLeavers()
  local present = {}
  if inParty() then
    for index = 1, 4 do
      local name = shortName(UnitName("party" .. index))
      if name then present[name] = true end
    end
  end
  for name in pairs(peers) do
    if not present[name] then peers[name] = nil end
  end
end

local rosterKey

ns.On("GROUP_ROSTER_UPDATE", function()
  -- The game fires this for many things (someone changes zone, goes offline): only a change in
  -- who is in the party starts the exchange again.
  local names = {}
  if inParty() then
    for index = 1, 4 do
      local name = shortName(UnitName("party" .. index))
      if name then names[#names + 1] = name end
    end
  end
  table.sort(names)
  local key = table.concat(names, ",")
  if not inParty() then Party.groupPlan = nil end
  if key == rosterKey then return end
  rosterKey = key
  noteRoster("roster")
  forgetLeavers()
  lastSignature = nil
  Party.openDirty, Party.openSentAt, Party.wantedAt = true, nil, nil
  Party.publishedSignature = nil
  C_Timer.After(3, function() ns.Safe(Party.Ask, true) end)
  ns.RequestRebuild()
end)
ns.On("PLAYER_ENTERING_WORLD", function()
  local register = (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) or RegisterAddonMessagePrefix
  if register then
    local ok, result = pcall(register, PREFIX)
    note(("register prefix -> %s"):format(ok and describe(result) or ("ERROR " .. tostring(result))))
  else
    note("register prefix: no function in this client")
  end
  noteRoster("login")
  -- After a login or reload everything heard before is gone: say so, and send ours again.
  Party.openDirty, Party.openSentAt, Party.wantedAt = true, nil, nil
end)
ns.On("QUEST_TURNED_IN", function() lastSignature = nil; Party.openDirty = true end)
ns.On("PLAYER_LEVEL_UP", function() Party.openDirty, Party.openSentAt = true, nil end)
ns.On("QUEST_ACCEPTED", function() lastSignature = nil end)

--------------------------------------------------------------------------------
-- What the party means for a step
--------------------------------------------------------------------------------

--- Party members by what they say about a quest.
---@return table done Names of members who finished it.
---@return table on Names of members who have it in their log.
---@return number known How many members answered (run LevelPilot).
local function standing(questId)
  local done, on, known = {}, {}, 0
  local now = GetTime()
  for name, peer in pairs(peers) do
    if now - (peer.at or 0) < STALE then
      local status = peer.status[questId]
      if status then
        known = known + 1
        if status == "d" then done[#done + 1] = name
        elseif status == "l" or status == "c" then on[#on + 1] = name end
      end
    end
  end
  table.sort(done)
  table.sort(on)
  return done, on, known
end

--- Members without the addon: the game says whether they share a quest that is in our log.
local function gameSaysOn(questId)
  if not (C_QuestLog and C_QuestLog.IsUnitOnQuest) then return 0 end
  local count = 0
  for index = 1, 4 do
    local unit = "party" .. index
    if UnitExists and UnitExists(unit) then
      local ok, on = pcall(C_QuestLog.IsUnitOnQuest, unit, questId)
      if ok and on == true then count = count + 1 end
    end
  end
  return count
end

--- How much a step's distance score is scaled by the party: under 1 pulls it forward.
function Party.Factor(step)
  if not step.questId or not ns.db or not ns.db.party or not inParty() then return 1 end
  local done, on = standing(step.questId)
  if step.kind == "accept" then
    if #on > 0 then return 0.55 end        -- a friend is on it: get it and do it together
    if #done > 0 then return 1.6 end       -- a friend already did it: they gain nothing
    return 1
  end
  if step.kind == "turnin" then return 1 end
  local shared = math.max(#on, gameSaysOn(step.questId))
  if shared > 0 then return 0.7 end        -- shared objective: kills count for both
  return 1.15                              -- only you need it: do it when the party isn't waiting
end

--- A short note for the guide frame about the party and this step, or "".
function Party.Note(step)
  if not step or not step.questId or not ns.db.party or not inParty() then return "" end
  local done, on = standing(step.questId)
  if step.follow then return ("  |cff55ff55same step as %s|r"):format(step.follow) end
  if #on > 0 then
    return ("  |cff55ff55%s %s on this too|r"):format(table.concat(on, ", "), #on == 1 and "is" or "are")
  elseif #done > 0 and step.kind == "accept" then
    return ("  |cffffb84d%s already did this|r"):format(table.concat(done, ", "))
  elseif step.kind ~= "accept" and step.kind ~= "turnin" and gameSaysOn(step.questId) > 0 then
    return "  |cff55ff55your party shares this|r"
  end
  return ""
end

--- Lines for the zones window: who is in the party and what could be shared.
function Party.Summary()
  local lines = {}
  if not ns.db.party or not inParty() then return lines end
  local level = UnitLevel("player") or 1
  for index = 1, 4 do
    local unit = "party" .. index
    local name = shortName(UnitName(unit))
    if name then
      local peer = peers[name]
      local theirLevel = (peer and peer.level) or UnitLevel(unit) or 0
      local note
      if peer and next(peer.status) then
        local together, theyDid = 0, 0
        for _, status in pairs(peer.status) do
          if status == "l" or status == "c" then together = together + 1 elseif status == "d" then theyDid = theyDid + 1 end
        end
        note = ("runs LevelPilot: on %d of your quests, already did %d of the ones around"):format(together, theyDid)
      else
        note = "no LevelPilot: only quests in your own log can be compared"
      end
      local gap = theirLevel > 0 and math.abs(theirLevel - level) or 0
      lines[#lines + 1] = ("%s  |cff8c8c8clevel %s  -  %s|r%s"):format(name, theirLevel > 0 and theirLevel or "?", note,
        gap >= 5 and "  |cffff7766big level gap: quests will be grey for one of you|r" or "")
    end
  end

  -- Quests in the log nobody else has: worth sharing.
  local share = {}
  for _, quest in ipairs(ns.Planner.log or {}) do
    local _, on, known = standing(quest.id)
    local pushable = true
    if C_QuestLog and C_QuestLog.IsPushableQuest then
      local ok, result = pcall(C_QuestLog.IsPushableQuest, quest.id)
      pushable = not ok or result ~= false
    end
    if pushable and not quest.complete and #on == 0 and (known > 0 or gameSaysOn(quest.id) == 0) and #share < 4 then
      share[#share + 1] = quest.title
    end
  end
  if #share > 0 and #lines > 0 then
    lines[#lines + 1] = "|cff9fd3ffShare from your quest log:|r " .. table.concat(share, ", ")
  end
  return lines
end

--------------------------------------------------------------------------------
-- What a group does to speed and experience
--------------------------------------------------------------------------------

-- Kill experience the whole party gets for one mob, against a solo kill (community-measured
-- classic values): no bonus for two, a growing one from three. Each member gets an equal share.
local KILL_BONUS = { 1, 1, 1.166, 1.3, 1.4 }
local EXTRA_HAND = 0.7   -- each extra member adds this much of a solo player's killing speed
local FIGHTING = 0.6     -- share of a quest's time that is fighting; the rest is walking

--- How many are questing together, the player included. 1 when solo or in a raid.
function Party.Size()
  if not ns.db or not ns.db.party or not inParty() then return 1 end
  local members = GetNumGroupMembers and GetNumGroupMembers() or 0
  if type(members) ~= "number" or members < 2 then
    members = 1
    for index = 1, 4 do
      if UnitExists and UnitExists("party" .. index) then members = members + 1 end
    end
  end
  return math.max(1, math.min(5, members))
end

--- What a group of `size` does to one quest.
---@param kind string "kill" | "loot" | "other"
---@return number time Multiplier on the minutes the quest takes.
---@return number kills Multiplier on the mob experience each member gets from it.
function Party.Effect(kind, size)
  if size <= 1 then return 1, 1 end
  local speed = 1 + EXTRA_HAND * (size - 1)
  local share = (KILL_BONUS[size] or 1.4) / size
  if kind == "kill" then
    -- Kill credit is shared: the same number of mobs, killed faster.
    return (1 - FIGHTING) + FIGHTING / speed, share
  elseif kind == "loot" then
    -- Drops are not shared: everyone needs their own, so `size` times the mobs.
    return (1 - FIGHTING) + FIGHTING * size / speed, share * size
  end
  return 1, share
end

--------------------------------------------------------------------------------
-- The group plan: who has what left, who works the plan out, and passing it round
--------------------------------------------------------------------------------

local OPEN_EVERY = 150       -- seconds between sending the list of open quests again
local OPEN_BELOW, OPEN_ABOVE = 6, 9 -- quest levels around the character that are sent
local PLAN_FRESH = 1200      -- seconds a received group plan is shown

--- Tell the party which quests this character still has to do, around its level.
function Party.SendOpen(force)
  if not ns.ready or not ns.db.party or not inParty() then return end
  local now = GetTime()
  if not force then
    if not Party.openDirty and Party.openSentAt then return end
    if Party.openSentAt and now - Party.openSentAt < OPEN_EVERY then return end
  end
  Party.openDirty, Party.openSentAt = false, now

  local level = UnitLevel("player") or 1
  local xp, xpMax = UnitXP and UnitXP("player"), UnitXPMax and UnitXPMax("player")
  local need = (type(xp) == "number" and type(xpMax) == "number" and xpMax > 0) and (xpMax - xp) or 0
  local ignored = ns.char.ignored
  local ids = {}
  for _, list in ipairs({ ns.Quests.pool, ns.Quests.dungeonQuests }) do
    for _, entry in ipairs(list) do
      local questLevel = entry.level or 0
      if questLevel >= level - OPEN_BELOW and questLevel <= level + OPEN_ABOVE
        and not ignored[entry.id] and not ns.Quests.IsCompleted(entry.id) then
        ids[#ids + 1] = entry.id
      end
    end
  end
  table.sort(ids)
  send(("O:%d:%d"):format(level, need))
  -- Packed as steps from one number to the next, as many as fit in a message.
  local parts, length, last = {}, 2, nil
  for _, id in ipairs(ids) do
    local code = encode(last and (id - last) or id)
    if length + #code + 1 > MESSAGE_BYTES then
      send("J:" .. table.concat(parts, ","))
      parts, length = {}, 2
      code = encode(id) -- every message starts from a full number, so a lost one costs only itself
    end
    parts[#parts + 1] = code
    length = length + #code + 1
    last = id
  end
  if #parts > 0 then send("J:" .. table.concat(parts, ",")) end
  send("E:" .. #ids)
end

--- Party members whose open quests are known, for the group plan. The player is not included.
---@return table list { { name, level, need, open }, ... } sorted by name
---@return number without Party members who don't run LevelPilot.
--- Ask party members whose quest list never arrived to send it (again).
function Party.Want()
  if not ns.ready or not ns.db.party or not inParty() then return end
  local now = GetTime()
  if Party.wantedAt and now - Party.wantedAt < 30 then return end
  for index = 1, 4 do
    local name = shortName(UnitName("party" .. index))
    local peer = name and peers[name]
    if name and not (peer and peer.open and not (peer.short and peer.short <= 2)) then
      if peer and peer.short then peer.short = peer.short + 1 end
      Party.wantedAt = now
      send("W:1")
      return
    end
  end
end

--- Where the party stands, for the plan window and /lp party.
---@return table lines One line per party member.
function Party.Status()
  local lines = {}
  if not inParty() then return lines end
  for index = 1, 4 do
    local name = shortName(UnitName("party" .. index))
    if name then
      local peer = peers[name]
      if peer and peer.open then
        note("status: " .. name .. " in the group plan")
        lines[#lines + 1] = ("%s: in the group plan (level %d)"):format(name, peer.level or 0)
      elseif peer then
        note("status: " .. name .. " heard, no quest list")
        lines[#lines + 1] = ("%s: runs LevelPilot, waiting for their quest list"):format(name)
      else
        note("status: " .. name .. " nothing heard")
        lines[#lines + 1] = ("%s: nothing heard yet (needs the same LevelPilot version, with Party questing ticked)"):format(name)
      end
    end
  end
  return lines
end

function Party.PlanMembers()
  local list, without = {}, 0
  if not ns.db.party or not inParty() then return list, without end
  for index = 1, 4 do
    local name = shortName(UnitName("party" .. index))
    if name then
      local peer = peers[name]
      if peer and peer.open and peer.level then
        list[#list + 1] = { name = name, level = peer.level, need = peer.need, open = peer.open }
      else
        without = without + 1
      end
    end
  end
  table.sort(list, function(a, b) return a.name < b.name end)
  return list, without
end

--- Who works the group plan out: the party leader if they run LevelPilot, else the first name.
function Party.Coordinator()
  local me = myName()
  local members = Party.PlanMembers()
  if #members == 0 then return nil end
  if UnitIsGroupLeader then
    if UnitIsGroupLeader("player") then return me end
    for index = 1, 4 do
      local unit = "party" .. index
      local name = shortName(UnitName(unit))
      if name and UnitIsGroupLeader(unit) and peers[name] and peers[name].open then return name end
    end
  end
  local first = me
  for _, member in ipairs(members) do
    if member.name < first then first = member.name end
  end
  return first
end

--- Send a group plan this client worked out to the party, and keep it as the one on show.
function Party.Publish(plan)
  local parts = {}
  for index, block in ipairs(plan.blocks) do
    -- A dungeon block carries the dungeon's number in place of the zone.
    parts[index] = ("%d:%d:%d:%d:%d:%d:%d:%s:%d"):format(block.dungeon and block.dungeonIndex or block.map or 0,
      block.fromLevel, block.toLevel, block.quests, math.floor(block.minutes + 0.5), block.shared or 0,
      math.floor((block.travel or 0) + 0.5), block.dungeon and "d" or block.grind and "g" or "q",
      math.floor((block.rate or 0) + 0.5))
  end
  local signature = table.concat(parts, ";")
  plan.by, plan.at = myName(), GetTime()
  Party.groupPlan = plan
  if signature == Party.publishedSignature and Party.publishedAt and GetTime() - Party.publishedAt < 300 then return end
  Party.publishedSignature, Party.publishedAt = signature, GetTime()
  for index, part in ipairs(parts) do send(("G:%d:%s"):format(index, part)) end
  for index, option in ipairs(plan.options or {}) do
    if index > 8 then break end
    send(("A:%d:%s:%d:%d:%d:%d:%d"):format(index, option.dungeon and "d" or option.grind and "g" or "z",
      option.dungeon and option.index or option.map or 0, math.floor(option.rate + 0.5),
      math.floor((option.travel or 0) + 0.5), option.quests or 0, option.needsGroup and 1 or 0))
  end
  send(("F:%d:%d:%d"):format(#parts, math.floor(plan.minutes + 0.5), plan.members or 1))
end

function Party.ReceivePlanBlock(name, body)
  local peer = peerFor(name)
  local index, map, from, to, quests, minutes, shared, travel, kind, rate =
    body:match("^(%d+):(%d+):(%d+):(%d+):(%d+):(%d+):(%d+):(%d+):(%a):(%d+)$")
  index = tonumber(index)
  if not index or index < 1 or index > 20 then return end
  local block = { map = tonumber(map), fromLevel = tonumber(from), toLevel = tonumber(to),
    quests = tonumber(quests), minutes = tonumber(minutes), shared = tonumber(shared), travel = tonumber(travel),
    grind = kind == "g", rate = tonumber(rate) }
  if kind == "d" then
    local dungeon = ns.Plan.DUNGEONS[block.map]
    if not dungeon then return end
    block.dungeon, block.dungeonIndex, block.map = dungeon[1], block.map, 0
  end
  peer.planParts = peer.planParts or {}
  peer.planParts[index] = block
end

function Party.ReceivePlanOption(name, body)
  local peer = peerFor(name)
  local index, kind, id, rate, travel, quests, needs = body:match("^(%d+):(%a):(%d+):(%d+):(%d+):(%d+):(%d)$")
  index, id = tonumber(index), tonumber(id)
  if not index or index < 1 or index > 10 then return end
  local option = { rate = tonumber(rate), travel = tonumber(travel), quests = tonumber(quests), needsGroup = needs == "1" }
  if kind == "d" then
    local dungeon = ns.Plan.DUNGEONS[id]
    if not dungeon then return end
    option.dungeon, option.index = dungeon[1], id
  elseif kind == "g" then
    option.grind = true
  else
    option.map = id
  end
  peer.planOptions = peer.planOptions or {}
  peer.planOptions[index] = option
end

function Party.ReceivePlanEnd(name, body)
  local peer = peerFor(name)
  local count, minutes, members = body:match("^(%d+):(%d+):(%d+)$")
  count = tonumber(count)
  local parts = peer.planParts
  local options = peer.planOptions or {}
  peer.planParts, peer.planOptions = nil, nil
  if not count or not parts then return end
  local blocks = {}
  for index = 1, count do
    if not parts[index] then return end -- a piece went missing: wait for the next send
    blocks[index] = parts[index]
  end
  -- Only the coordinator's plan counts, so everyone looks at the same one.
  local leads = Party.Coordinator() == name
  if not leads and UnitIsGroupLeader then
    for index = 1, 4 do
      local unit = "party" .. index
      if shortName(UnitName(unit)) == name and UnitIsGroupLeader(unit) then leads = true end
    end
  end
  if not leads then
    note("plan from " .. name .. " not used: they do not lead the plan here")
    return
  end
  local list = {}
  for index = 1, 10 do
    if options[index] then list[#list + 1] = options[index] end
  end
  Party.groupPlan = { blocks = blocks, minutes = tonumber(minutes) or 0, members = tonumber(members) or 2,
    by = name, at = GetTime(), options = list }
  ns.RequestRebuild()
end

--- The group plan on show, if there is a fresh one.
local TARGET_EVERY, TARGET_FRESH = 20, 60
local targetKey, targetAt

--- Tell the party which step this arrow is on: followed when this player leads the group plan,
--- and shown next to this player's name on everyone's guide.
function Party.SendTarget(step)
  if not ns.ready or not ns.db.party or not inParty() then return end
  local id = step and step.questId or 0
  local what = step and (step.kind == "accept" and "a" or step.kind == "turnin" and "t" or "o") or "o"
  local map = (C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")) or 0
  if type(map) ~= "number" then map = 0 end
  local key, now = id .. what .. map, GetTime()
  if key == targetKey and targetAt and now - targetAt < TARGET_EVERY then return end
  targetKey, targetAt = key, now
  send(("T:%s:%s:%s"):format(encode(id), what, encode(map)))
end

--- The quest the leader of the group plan is on right now, for this arrow to follow.
---@return table? target { id, kind } @return string? name Who leads.
function Party.Target()
  if not ns.db.party or not ns.db.groupPlan or not inParty() then return nil end
  local leader = Party.Coordinator()
  if not leader or leader == myName() then return nil end
  local peer = peers[leader]
  local target = peer and peer.target
  if not target or target.id == 0 or GetTime() - target.at > TARGET_FRESH then return nil end
  return target, leader
end

--------------------------------------------------------------------------------
-- Suggesting a step of the plan to the party
--------------------------------------------------------------------------------

--- What a suggestion is about, in words.
function Party.ShareLabel(share)
  if share.kind == "d" then
    local dungeon = ns.Plan.DUNGEONS[share.id]
    return "run " .. (dungeon and dungeon[1] or "a dungeon")
  elseif share.kind == "g" then
    return "kill mobs together here"
  end
  return "quest in " .. ns.Zones.Name(share.id)
end

--- Do what a suggestion says: point this player's arrow there.
function Party.Follow(share)
  if share.kind == "d" then
    local dungeon = ns.Plan.DUNGEONS[share.id]
    ns.Planner.Head(dungeon and dungeon[1] or nil)
  elseif share.kind == "g" then
    ns.Planner.Head(nil)
  else
    ns.Planner.Head(share.id)
  end
end

--- Suggest a step to the party. In a party of LevelPilot users each friend gets a pop-up.
---@return boolean sent
function Party.Suggest(share)
  if not share or not ns.db.party or not inParty() then return false end
  send(("S:%s:%s:%s"):format(share.kind, encode(share.id or 0), encode(math.floor(share.rate or 0))))
  return true
end

--- A friend suggests something: ask, and answer them.
function Party.Suggested(name, share)
  local label = Party.ShareLabel(share)
  local detail = (share.rate or 0) > 0 and ("about %s XP an hour for the party, trip counted"):format(ns.Guide.Number(share.rate)) or ""
  ns.UI.Ask(("%s suggests: %s"):format(name, label), detail, function()
    Party.Follow(share)
    send(("Y:1:%s:%s"):format(share.kind, encode(share.id or 0)))
    ns.Print(("going with %s: %s."):format(name, label))
  end, function()
    send(("Y:0:%s:%s"):format(share.kind, encode(share.id or 0)))
  end)
end

--- Everyone in the party, for the guide frame.
---@return table list { { name, level?, connected, same, quest? }, ... }
function Party.Members()
  local list = {}
  if not ns.db.party or not inParty() then return list end
  local mine = ns.Planner.current and ns.Planner.current.questId
  local now = GetTime()
  for index = 1, 4 do
    local name = shortName(UnitName("party" .. index))
    if name then
      local peer = peers[name]
      local member = { name = name, connected = peer ~= nil, level = peer and peer.level }
      local target = peer and peer.target
      -- On the way to a zone someone chose: has this friend got there yet?
      local heading = ns.Planner.heading
      if heading and target and target.map and now - target.at <= TARGET_FRESH then
        member.arrived = target.map == heading
      end
      if target and target.id ~= 0 and now - target.at <= TARGET_FRESH then
        member.same = mine ~= nil and target.id == mine
        local ok, title = pcall(ns.Data.Quest.name, target.id)
        member.quest = ok and type(title) == "string" and title or nil
      end
      list[#list + 1] = member
    end
  end
  return list
end

function Party.GroupPlan()
  local plan = Party.groupPlan
  if not plan or not ns.db.party or not inParty() then return nil end
  if GetTime() - (plan.at or 0) > PLAN_FRESH then return nil end
  return plan
end
