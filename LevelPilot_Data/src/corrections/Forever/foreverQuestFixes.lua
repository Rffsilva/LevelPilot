---@class ForeverQuestFixes
local ForeverQuestFixes = QuestieLoader:CreateModule("ForeverQuestFixes")

---@type QuestieDB
local QuestieDB = QuestieLoader:ImportModule("QuestieDB")
---@type ZoneDB
local ZoneDB = QuestieLoader:ImportModule("ZoneDB")
---@type QuestieProfessions
local QuestieProfessions = QuestieLoader:ImportModule("QuestieProfessions")
---@type QuestieCorrections
local QuestieCorrections = QuestieLoader:ImportModule("QuestieCorrections")
---@type l10n
local l10n = QuestieLoader:ImportModule("l10n")

QuestieCorrections.itemObjectiveFirst[92682] = true
QuestieCorrections.itemObjectiveFirst[93045] = true
QuestieCorrections.itemObjectiveFirst[93404] = true
QuestieCorrections.killCreditObjectiveFirst[94489] = true
QuestieCorrections.objectObjectiveFirst[95885] = true
QuestieCorrections.itemObjectiveFirst[96018] = true
QuestieCorrections.itemObjectiveFirst[97277] = true
QuestieCorrections.itemObjectiveFirst[97485] = true
QuestieCorrections.itemObjectiveFirst[97663] = true
QuestieCorrections.killCreditObjectiveFirst[98386] = true

-- Static Corrections: shared by all characters and folded in during Generation.
function ForeverQuestFixes:Load()
  -- Static body stripped at package time (tools/distribution/strip-static.lua): this correction is
  -- already folded into the TOC metadata store. The repository copy keeps the full body.
  return {}
end

-- Dynamic Corrections: selected from character/game facts such as faction, race or class.
-- These override legacy Dynamic Corrections and all Static Corrections at query time.
function ForeverQuestFixes:LoadDynamic()
    local questKeys = QuestieDB.questKeys
    local zoneIDs = ZoneDB.zoneIDs
    local raceIDs = QuestieDB.raceKeys
    local classIDs = QuestieDB.classKeys
    local sortKeys = QuestieDB.sortKeys
    local specialFlags = QuestieDB.specialFlags
    local profKeys = QuestieProfessions.professionKeys
    local specKeys = QuestieProfessions.specializationKeys
    local factionIDs = QuestieDB.factionIDs
    local rankKeys = QuestieProfessions.rankNames
    local playerClass = UnitClassBase("player")

    local questFixesHorde = {
        [652] = { -- Breaking the Keystone
            [questKeys.nextQuestInChain] = 688,
        },
        [687] = { -- Theldurin the Lost
            [questKeys.preQuestSingle] = {688},
        },
        [2278] = { -- The Platinum Discs
            [questKeys.nextQuestInChain] = 2280,
        },
        [2945] = { -- Grime-Encrusted Ring
            [questKeys.nextQuestInChain] = 2949,
        },
        [8978] = { -- Return to Mokvar
            [questKeys.nextQuestInChain] = ({
                ["DRUID"] = 84171,
                ["HUNTER"] = 84172,
                ["MAGE"] = 84173,
                ["PALADIN"] = 97412,
                ["PRIEST"] = 84174,
                ["ROGUE"] = 84175,
                ["SHAMAN"] = 84176,
                ["WARLOCK"] = 84177,
                ["WARRIOR"] = 84178,
            })[playerClass],
        },
        [8998] = { -- Back to the Beginning
            [questKeys.nextQuestInChain] = ({
                ["DRUID"] = 84203,
                ["HUNTER"] = 84204,
                ["MAGE"] = 84205,
                ["PALADIN"] = 97414,
                ["PRIEST"] = 84206,
                ["ROGUE"] = 84207,
                ["SHAMAN"] = 84208,
                ["WARLOCK"] = 84209,
                ["WARRIOR"] = 84210,
            })[playerClass],
        },
        [9015] = { -- The Challenge
            [questKeys.nextQuestInChain] = ({
                ["DRUID"] = 84187,
                ["HUNTER"] = 84188,
                ["MAGE"] = 84189,
                ["PALADIN"] = 97413,
                ["PRIEST"] = 84190,
                ["ROGUE"] = 84191,
                ["SHAMAN"] = 84192,
                ["WARLOCK"] = 84193,
                ["WARRIOR"] = 84194,
            })[playerClass],
        },
        [78124] = { -- Nar'thalas Almanac
            [questKeys.startedBy] = {{211022},{409496}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'Nar'thalas Almanac, Vol. 74' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [78127] = { -- The Dalaran Digest
            [questKeys.startedBy] = {{211022},{409501}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'The Dalaran Digest, Vol. 23' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [78142] = { -- Bewitchments and Glamours
            [questKeys.startedBy] = {{211022},{409562}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'Bewitchments and Glamours' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [78143] = { -- Secrets of the Dreamers
            [questKeys.startedBy] = {{211022},{409692}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'Secrets of the Dreamers' located just outside the Wailing Cavern dungeon and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [78145] = { -- Arcanic Systems Manual
            [questKeys.startedBy] = {{211022},{409700}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'Arcanic Systems Manual' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [78146] = { -- Goaz Scrolls
            [questKeys.startedBy] = {{211022},{409717}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'Goaz Scrolls' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [78147] = { -- Crimes Against Anatomy
            [questKeys.startedBy] = {{211022},{409735}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'Crimes Against Anatomy' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [78148] = { -- Runes of the Sorcerer-Kings
            [questKeys.startedBy] = {{211022},{409731}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'Runes of the Sorcerer-Kings' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [78149] = { -- Fury of the Land
            [questKeys.startedBy] = {{211022},{409711}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'Fury of the Land' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [78150] = { -- Friend of the Library
            [questKeys.startedBy] = {{211022}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"You will need to hand in 10 books to complete this quest, however you can hand 1 in at any time."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [79091] = { -- Archmage Antonidas: The Unabridged Autobiography
            [questKeys.startedBy] = {{211022},{386691}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'Archmage Antonidas: The Unabridged Autobiography' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [79092] = { -- Archmage Theocritus' Research Journal
            [questKeys.startedBy] = {{211022},{386759}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'Archmage Theocritus' Research Journal' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [79093] = { -- Rumi of Gnomeregan: The Collected Works
            [questKeys.startedBy] = {{211022},{408014}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'Rumi of Gnomeregan: The Collected Works' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [79094] = { -- The Lessons of Ta'zo
            [questKeys.startedBy] = {{211022},{405149}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'The Lessons of Ta'zo' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [79095] = { -- The Apothecary's Metaphysical Primer
            [questKeys.startedBy] = {{211022},{405879}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'The Apothecary's Metaphysical Primer' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [79096] = { -- Ataeric: On Arcane Curiosities
            [questKeys.startedBy] = {{211022},{410299}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'Ataeric: On Arcane Curiosities' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [79097] = { -- Baxtan: On Destructive Magics
            [questKeys.startedBy] = {{211022},{407566}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'Baxtan: On Destructive Magics' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [79535] = { -- Basilisks: Should Petrification be Feared?
            [questKeys.startedBy] = {{211022},{421526}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'Basilisks: Should Petrification be Feared?' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [79536] = { -- Greater Friend of the Library
            [questKeys.startedBy] = {{211022}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"You will need to hand in 20 books to complete this quest, however you can hand 1 in at any time."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [79947] = { -- Geomancy: The Stone-Cold Truth
            [questKeys.startedBy] = {{211022},{423895}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'Geomancy: The Stone-Cold Truth' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [79948] = { -- Defensive Magics 101
            [questKeys.startedBy] = {{211022},{423896}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'Defensive Magics 101' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [79949] = { -- A Web of Lies: Debunking Myths and Legends
            [questKeys.startedBy] = {{211022},{423897}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'A Web of Lies: Debunking Myths and Legends' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [79950] = { -- Demons and You
            [questKeys.startedBy] = {{211022},{423898}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'Demons and You' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [79951] = { -- Mummies: A Guide to the Unsavory Undead
            [questKeys.startedBy] = {{211022},{423899}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'Mummies: A Guide to the Unsavory Undead' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [79952] = { -- RwlRwlRwlRwl!
            [questKeys.startedBy] = {{211022},{423900}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'RwlRwlRwlRwl!' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [79953] = { -- A Ludite's Guide to Caring for Your Demonic Pet
            [questKeys.startedBy] = {{211022},{423901}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'A Ludite's Guide to Caring for Your Demonic Pet' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [81947] = { -- Sanguine Sorcery
            [questKeys.startedBy] = {{211022},{441247}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'Sanguine Sorcery' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [81949] = { -- Legends of the Tidesages
            [questKeys.startedBy] = {{211022},{441248}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'Legends of the Tidesages' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [81951] = { -- The Liminal and the Arcane
            [questKeys.startedBy] = {{211022},{441249}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'The Liminal and the Arcane' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [81952] = { -- Everyday Etiquette
            [questKeys.startedBy] = {{211022},{441250}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'Everyday Etiquette' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [81953] = { -- Stonewrought Design
            [questKeys.startedBy] = {{211022},{441251}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'Stonewrought Design' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [81954] = { -- Venomous Journeys
            [questKeys.startedBy] = {{211022},{441252}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'Venomous Journeys' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [81955] = { -- A Mind of Metal
            [questKeys.startedBy] = {{211022},{441253}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'A Mind of Metal' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [81956] = { -- Conjurer's Codex
            [questKeys.startedBy] = {{211022},{441254}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.objectivesText] = {"Collect 'Conjurer's Codex' and bring it to Owen Thadd in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [82208] = { -- Greater Friend of the Library
            [questKeys.startedBy] = {{211022}},
            [questKeys.finishedBy] = {{211022}},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [84395] = { -- Undead Potatoes
            [questKeys.startedBy] = {{7825},{463213}},
            [questKeys.finishedBy] = {{7825}},
            [questKeys.objectivesText] = {"Collect 'Undead Potatoes' and bring it to Oran Snakewrithe in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [84396] = { -- Magma or Lava?
            [questKeys.startedBy] = {{7825},{463206}},
            [questKeys.finishedBy] = {{7825}},
            [questKeys.objectivesText] = {"Collect 'Magma or Lava?' and bring it to Oran Snakewrithe in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [84397] = { -- Northern Kalimdor - A Comprehensive Guide
            [questKeys.startedBy] = {{7825},{463209}},
            [questKeys.finishedBy] = {{7825}},
            [questKeys.objectivesText] = {"Collect 'Northern Kalimdor - A Comprehensive Guide' and bring it to Oran Snakewrithe in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [84398] = { -- A Study of the Light
            [questKeys.startedBy] = {{7825},{463207}},
            [questKeys.finishedBy] = {{7825}},
            [questKeys.objectivesText] = {"Collect 'A Study of the Light' and bring it to Oran Snakewrithe in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [84399] = { -- Ka-Boom!
            [questKeys.startedBy] = {{7825},{463214}},
            [questKeys.finishedBy] = {{7825}},
            [questKeys.objectivesText] = {"Collect 'Ka-Boom!' and bring it to Oran Snakewrithe in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [84400] = { -- The Knight and the Lady
            [questKeys.startedBy] = {{7825},{463208}},
            [questKeys.finishedBy] = {{7825}},
            [questKeys.objectivesText] = {"Collect 'The Knight and the Lady' and bring it to Oran Snakewrithe in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [84401] = { -- Scourge: Undead Menace or Misunderstood?
            [questKeys.startedBy] = {{7825},{463212}},
            [questKeys.finishedBy] = {{7825}},
            [questKeys.objectivesText] = {"Collect 'Scourge: Undead Menace or Misunderstood?' and bring it to Oran Snakewrithe in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [84402] = { -- Necromancy 101
            [questKeys.startedBy] = {{7825},{463211}},
            [questKeys.finishedBy] = {{7825}},
            [questKeys.objectivesText] = {"Collect 'Necromancy 101' and bring it to Oran Snakewrithe in Undercity."},
            [questKeys.zoneOrSort] = zoneIDs.UNDERCITY,
        },
        [91899] = { -- A Sealed Crate
            [questKeys.zoneOrSort] = zoneIDs.THE_BARRENS,
        },
        [91900] = { -- A Sealed Crate
            [questKeys.zoneOrSort] = zoneIDs.THE_BARRENS,
        },
        [91901] = { -- A Sealed Crate
            [questKeys.zoneOrSort] = zoneIDs.THE_BARRENS,
        },
        [91902] = { -- A Sealed Crate
            [questKeys.zoneOrSort] = zoneIDs.THE_BARRENS,
        },
        [91903] = { -- A Sealed Crate
            [questKeys.zoneOrSort] = zoneIDs.THE_BARRENS,
        },
        [91904] = { -- A Sealed Crate
            [questKeys.zoneOrSort] = zoneIDs.THE_BARRENS,
        },
        [91905] = { -- A Sealed Crate
            [questKeys.zoneOrSort] = zoneIDs.THE_BARRENS,
        },
        [91906] = { -- A Sealed Crate
            [questKeys.zoneOrSort] = zoneIDs.THE_BARRENS,
        },
        [91907] = { -- A Sealed Crate
            [questKeys.zoneOrSort] = zoneIDs.THE_BARRENS,
        },
        [92867] = { -- Ground to Keep
            [questKeys.requiredRaces] = raceIDs.ALL_HORDE,
            [questKeys.requiredClasses] = classIDs.ROGUE,
            [questKeys.parentQuest] = 96786,
        },
        [93862] = { -- Crate Return
            [questKeys.zoneOrSort] = zoneIDs.THE_BARRENS,
        },
        [94004] = { -- Craftsman's Writ: Elixir of Ogre's Strength
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94212] = { -- Craftsman's Writ: Elixir of Wisdom
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94213] = { -- Craftsman's Writ: Lesser Mana Potion
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94214] = { -- Craftsman's Writ: Shadow Protection Potion
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94215] = { -- Craftsman's Writ: Free Action Potion
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94216] = { -- Craftsman's Writ: Elixir of Lesser Agility
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94217] = { -- Craftsman's Writ: Lesser Troll's Blood Elixir
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94218] = { -- Craftsman's Writ: Elixir of Defense
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94219] = { -- Craftsman's Writ: Draught of Water Breathing
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94220] = { -- Craftsman's Writ: Pearl-Handled Dagger
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94221] = { -- Craftsman's Writ: Golden Rod
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94222] = { -- Craftsman's Writ: Iridescent Hammer
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94223] = { -- Craftsman's Writ: Silver Skeleton Key
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94224] = { -- Craftsman's Writ: Heavy Bronze Mace
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94225] = { -- Craftsman's Writ: Rough Bronze Leggings
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94226] = { -- Craftsman's Writ: Green Iron Gauntlets
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94227] = { -- Craftsman's Writ: Big Bronze Knife
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94228] = { -- Craftsman's Writ: Green Iron Boots
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94229] = { -- Craftsman's Writ: Ornate Spyglass
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94230] = { -- Craftsman's Writ: Explosive Sheep
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94231] = { -- Craftsman's Writ: Moonsight Rifle
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94232] = { -- Craftsman's Writ: Minor Recombobulator
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94233] = { -- Craftsman's Writ: Practice Lock
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94234] = { -- Craftsman's Writ: Shadow Goggles
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94235] = { -- Craftsman's Writ: Gnomish Universal Remote
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94236] = { -- Craftsman's Writ: Big Bronze Bomb
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94237] = { -- Craftsman's Writ: Crafted Solid Shot
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94238] = { -- Craftsman's Writ: Heavy Leather Ball
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94239] = { -- Craftsman's Writ: Fine Leather Pants
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94240] = { -- Craftsman's Writ: Herbalist's Gloves
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94241] = { -- Craftsman's Writ: Dark Leather Tunic
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94242] = { -- Craftsman's Writ: Pilferer's Gloves
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94243] = { -- Craftsman's Writ: Heavy Quiver
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94244] = { -- Craftsman's Writ: Dark Leather Shoulders
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94245] = { -- Craftsman's Writ: Barbaric Gloves
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94246] = { -- Craftsman's Writ: Red Whelp Gloves
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94247] = { -- Craftsman's Writ: Lesser Wizard's Robe
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94248] = { -- Craftsman's Writ: Blue Overalls
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94249] = { -- Craftsman's Writ: Azure Silk Hood
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94250] = { -- Craftsman's Writ: Small Silk Pack
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94251] = { -- Craftsman's Writ: Phoenix Pants
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94252] = { -- Craftsman's Writ: Red Woolen Boots
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94253] = { -- Craftsman's Writ: Colorful Kilt
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94254] = { -- Craftsman's Writ: Greater Adept's Robe
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94255] = { -- Craftsman's Writ: Spider Silk Slippers
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,175}},
        },
        [94256] = { -- Craftsman's Writ: Frost Protection Potion
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94257] = { -- Craftsman's Writ: Lesser Invisibility Potion
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94258] = { -- Craftsman's Writ: Lesser Stoneshield Potion
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94259] = { -- Craftsman's Writ: Nature Protection Potion
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94260] = { -- Craftsman's Writ: Catseye Draught
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94261] = { -- Craftsman's Writ: Great Rage Potion
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94262] = { -- Craftsman's Writ: Mana Potion
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94263] = { -- Craftsman's Writ: Fire Protection Potion
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94264] = { -- Craftsman's Writ: Shadow Oil
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94265] = { -- Craftsman's Writ: Goblin Rocket Fuel
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94266] = { -- Craftsman's Writ: Elixir of Agility
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94267] = { -- Craftsman's Writ: Wildvine Potion
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94268] = { -- Craftsman's Writ: Steel Plate Helm
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94269] = { -- Craftsman's Writ: Inlaid Mithril Cylinder
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94270] = { -- Craftsman's Writ: Steel Weapon Chain
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94271] = { -- Craftsman's Writ: Ornate Mithril Shoulders
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94272] = { -- Craftsman's Writ: Blue Glittering Axe
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94273] = { -- Craftsman's Writ: Moonsteel Broadsword
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94274] = { -- Craftsman's Writ: Golden Scale Coif
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94275] = { -- Craftsman's Writ: Solid Sharpening Stone
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94276] = { -- Craftsman's Writ: Wicked Mithril Blade
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94277] = { -- Craftsman's Writ: Truesilver Rod
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94278] = { -- Craftsman's Writ: Golden Scale Gauntlets
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94279] = { -- Craftsman's Writ: Heavy Mithril Axe
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94280] = { -- Craftsman's Writ: Mechanical Dragonling
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94281] = { -- Craftsman's Writ: Advanced Target Dummy
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94282] = { -- Craftsman's Writ: Craftsman's Monocle
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94283] = { -- Craftsman's Writ: Goblin Land Mine
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94284] = { -- Craftsman's Writ: Catseye Ultra Goggles
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94285] = { -- Craftsman's Writ: Unstable Trigger
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94286] = { -- Craftsman's Writ: Flash Bomb
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94287] = { -- Craftsman's Writ: Fire Goggles
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94288] = { -- Craftsman's Writ: Mithril Frag Bomb
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94289] = { -- Craftsman's Writ: Gyromatic Micro-Adjuster
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94290] = { -- Craftsman's Writ: Mechanical Repair Kit
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94291] = { -- Craftsman's Writ: Dark Iron Bomb
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94292] = { -- Craftsman's Writ: Comfortable Leather Hat
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94293] = { -- Craftsman's Writ: Guardian Cloak
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94294] = { -- Craftsman's Writ: Dusky Bracers
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94295] = { -- Craftsman's Writ: Wild Leather Helmet
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94296] = { -- Craftsman's Writ: Wild Leather Shoulders
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94297] = { -- Craftsman's Writ: Quickdraw Quiver
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94298] = { -- Craftsman's Writ: Swift Boots
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94299] = { -- Craftsman's Writ: Nightscape Shoulders
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94300] = { -- Craftsman's Writ: Big Voodoo Mask
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94301] = { -- Craftsman's Writ: Big Voodoo Robe
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94302] = { -- Craftsman's Writ: Turtle Scale Breastplate
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94303] = { -- Craftsman's Writ: Thick Leather Ammo Pouch
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94304] = { -- Craftsman's Writ: Mageweave Bag
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94305] = { -- Craftsman's Writ: Shadoweave Gloves
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94306] = { -- Craftsman's Writ: Crimson Silk Robe
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94307] = { -- Craftsman's Writ: Shadoweave Robe
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94308] = { -- Craftsman's Writ: Enchanted Mageweave Pouch
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94309] = { -- Craftsman's Writ: Star Belt
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94310] = { -- Craftsman's Writ: Black Mageweave Vest
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94311] = { -- Craftsman's Writ: Red Mageweave Pants
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94312] = { -- Craftsman's Writ: Orange Martial Shirt
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94313] = { -- Craftsman's Writ: White Bandit Mask
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94314] = { -- Craftsman's Writ: Cindercloth Robe
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94315] = { -- Craftsman's Writ: Earthen Silk Belt
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,225}},
        },
        [94316] = { -- Craftsman's Writ: Potion of Demonslaying
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94317] = { -- Craftsman's Writ: Dreamless Sleep Potion
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94318] = { -- Craftsman's Writ: Greater Fire Protection Potion
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94319] = { -- Craftsman's Writ: Draught of Detect Demon
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94320] = { -- Craftsman's Writ: Gift of Arthas
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94321] = { -- Craftsman's Writ: Flask of Chromatic Resistance
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94322] = { -- Craftsman's Writ: Limited Invulnerability Potion
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94323] = { -- Craftsman's Writ: Major Rejuvenation Potion
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94324] = { -- Craftsman's Writ: Distilled Firewater
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94325] = { -- Craftsman's Writ: Radiant Circlet
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94326] = { -- Craftsman's Writ: Radiant Belt
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94327] = { -- Craftsman's Writ: Orcish War Leggings
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94328] = { -- Craftsman's Writ: Mithril Spurs
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94329] = { -- Craftsman's Writ: Imperial Plate Chest
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94330] = { -- Craftsman's Writ: Darkrune Gauntlets
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94331] = { -- Craftsman's Writ: Huge Thorium Battleaxe
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94332] = { -- Craftsman's Writ: Arcanite Skeleton Key
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94333] = { -- Craftsman's Writ: Ebon Shiv
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94334] = { -- Craftsman's Writ: Masterwork Target Dummy
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94335] = { -- Craftsman's Writ: Green Lens
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94336] = { -- Craftsman's Writ: Lifelike Mechanical Toad
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94337] = { -- Craftsman's Writ: Gnomish Alarm-O-Bot
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94338] = { -- Craftsman's Writ: Goblin Jumper Cables XL
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94339] = { -- Craftsman's Writ: Field Repair Bot 74A
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94340] = { -- Craftsman's Writ: Truesilver Transformer
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94341] = { -- Craftsman's Writ: Sniper Scope
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94342] = { -- Craftsman's Writ: Tranquil Mechanical Yeti
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94343] = { -- Craftsman's Writ: Wicked Leather Pants
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94344] = { -- Craftsman's Writ: Gordok Ogre Suit
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94345] = { -- Craftsman's Writ: Volcanic Breastplate
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94346] = { -- Craftsman's Writ: Runic Leather Headband
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94347] = { -- Craftsman's Writ: Wicked Leather Bracers
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94348] = { -- Craftsman's Writ: Chimeric Vest
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94349] = { -- Craftsman's Writ: Heavy Scorpid Helm
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94350] = { -- Craftsman's Writ: Runic Leather Bracers
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94351] = { -- Craftsman's Writ: Frostsaber Boots
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94352] = { -- Craftsman's Writ: Wizardweave Turban
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94353] = { -- Craftsman's Writ: Runecloth Bag
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94354] = { -- Craftsman's Writ: Runecloth Boots
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94355] = { -- Craftsman's Writ: Tuxedo Jacket
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94356] = { -- Craftsman's Writ: Felcloth Boots
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94357] = { -- Craftsman's Writ: Cenarion Herb Bag
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94358] = { -- Craftsman's Writ: Shadoweave Mask
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94359] = { -- Craftsman's Writ: Ghostweave Vest
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [94360] = { -- Craftsman's Writ: Soul Pouch
            [questKeys.reputationReward] = {{factionIDs.DUROTAR_SUPPLY_AND_LOGISTICS,300}},
        },
        [96786] = { -- The Syndicate Sting
            [questKeys.childQuests] = {92867},
        },
        [97286] = { -- Research Access
            [questKeys.startedBy] = {{211022}},
            [questKeys.finishedBy] = {{211022}},
        },
        [97287] = { -- Shrewd Negotiations
            [questKeys.finishedBy] = {{269127}},
        },
    }

    local questFixesAlliance = {
        [652] = { -- Breaking the Keystone
            [questKeys.nextQuestInChain] = 653,
        },
        [687] = { -- Theldurin the Lost
            [questKeys.preQuestSingle] = {653},
        },
        [2278] = { -- The Platinum Discs
            [questKeys.nextQuestInChain] = 2279,
        },
        [2945] = { -- Grime-Encrusted Ring
            [questKeys.nextQuestInChain] = 2947,
        },
        [8977] = { -- Return to Deliana
            [questKeys.nextQuestInChain] = ({
                ["DRUID"] = 84163,
                ["HUNTER"] = 84164,
                ["MAGE"] = 84165,
                ["PALADIN"] = 84166,
                ["PRIEST"] = 84167,
                ["ROGUE"] = 84168,
                ["SHAMAN"] = 97448,
                ["WARLOCK"] = 84169,
                ["WARRIOR"] = 84170,
            })[playerClass],
        },
        [8997] = { -- Back to the Beginning
            [questKeys.nextQuestInChain] = ({
                ["DRUID"] = 84195,
                ["HUNTER"] = 84196,
                ["MAGE"] = 84197,
                ["PALADIN"] = 84198,
                ["PRIEST"] = 84199,
                ["ROGUE"] = 84200,
                ["SHAMAN"] = 97450,
                ["WARLOCK"] = 84201,
                ["WARRIOR"] = 84202,
            })[playerClass],
        },
        [9015] = { -- The Challenge
            [questKeys.nextQuestInChain] = ({
                ["DRUID"] = 84179,
                ["HUNTER"] = 84180,
                ["MAGE"] = 84181,
                ["PALADIN"] = 84182,
                ["PRIEST"] = 84183,
                ["ROGUE"] = 84184,
                ["SHAMAN"] = 97449,
                ["WARLOCK"] = 84185,
                ["WARRIOR"] = 84186,
            })[playerClass],
        },
        [78124] = { -- Nar'thalas Almanac
            [questKeys.startedBy] = {{211033},{409496}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'Nar'thalas Almanac, Vol. 74' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [78127] = { -- The Dalaran Digest
            [questKeys.startedBy] = {{211033},{409501}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'The Dalaran Digest, Vol. 23' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [78142] = { -- Bewitchments and Glamours
            [questKeys.startedBy] = {{211033},{409562}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'Bewitchments and Glamours' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [78143] = { -- Secrets of the Dreamers
            [questKeys.startedBy] = {{211033},{409692}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'Secrets of the Dreamers' located just outside the Wailing Cavern dungeon and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [78145] = { -- Arcanic Systems Manual
            [questKeys.startedBy] = {{211033},{409700}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'Arcanic Systems Manual' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [78146] = { -- Goaz Scrolls
            [questKeys.startedBy] = {{211033},{409717}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'Goaz Scrolls' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [78147] = { -- Crimes Against Anatomy
            [questKeys.startedBy] = {{211033},{409735}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'Crimes Against Anatomy' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [78148] = { -- Runes of the Sorcerer-Kings
            [questKeys.startedBy] = {{211033},{409731}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'Runes of the Sorcerer-Kings' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [78149] = { -- Fury of the Land
            [questKeys.startedBy] = {{211033},{409711}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'Fury of the Land' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [78150] = { -- Friend of the Library
            [questKeys.startedBy] = {{211033}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"You will need to hand in 10 books to complete this quest, however you can hand 1 in at any time."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [79091] = { -- Archmage Antonidas: The Unabridged Autobiography
            [questKeys.startedBy] = {{211033},{386691}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'Archmage Antonidas: The Unabridged Autobiography' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [79092] = { -- Archmage Theocritus' Research Journal
            [questKeys.startedBy] = {{211033},{386759}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'Archmage Theocritus' Research Journal' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [79093] = { -- Rumi of Gnomeregan: The Collected Works
            [questKeys.startedBy] = {{211033},{408014}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'Rumi of Gnomeregan: The Collected Works' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [79094] = { -- The Lessons of Ta'zo
            [questKeys.startedBy] = {{211033},{405149}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'The Lessons of Ta'zo' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [79095] = { -- The Apothecary's Metaphysical Primer
            [questKeys.startedBy] = {{211033},{405879}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'The Apothecary's Metaphysical Primer' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [79096] = { -- Ataeric: On Arcane Curiosities
            [questKeys.startedBy] = {{211033},{410299}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'Ataeric: On Arcane Curiosities' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [79097] = { -- Baxtan: On Destructive Magics
            [questKeys.startedBy] = {{211033},{407566}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'Baxtan: On Destructive Magics' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [79535] = { -- Basilisks: Should Petrification be Feared?
            [questKeys.startedBy] = {{211033},{421526}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'Basilisks: Should Petrification be Feared?' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [79536] = { -- Greater Friend of the Library
            [questKeys.startedBy] = {{211033}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"You will need to hand in 20 books to complete this quest, however you can hand 1 in at any time."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [79947] = { -- Geomancy: The Stone-Cold Truth
            [questKeys.startedBy] = {{211033},{423895}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'Geomancy: The Stone-Cold Truth' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [79948] = { -- Defensive Magics 101
            [questKeys.startedBy] = {{211033},{423896}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'Defensive Magics 101' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [79949] = { -- A Web of Lies: Debunking Myths and Legends
            [questKeys.startedBy] = {{211033},{423897}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'A Web of Lies: Debunking Myths and Legends' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [79950] = { -- Demons and You
            [questKeys.startedBy] = {{211033},{423898}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'Demons and You' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [79951] = { -- Mummies: A Guide to the Unsavory Undead
            [questKeys.startedBy] = {{211033},{423899}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'Mummies: A Guide to the Unsavory Undead' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [79952] = { -- RwlRwlRwlRwl!
            [questKeys.startedBy] = {{211033},{423900}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'RwlRwlRwlRwl!' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [79953] = { -- A Ludite's Guide to Caring for Your Demonic Pet
            [questKeys.startedBy] = {{211033},{423901}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'A Ludite's Guide to Caring for Your Demonic Pet' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [81947] = { -- Sanguine Sorcery
            [questKeys.startedBy] = {{211033},{441247}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'Sanguine Sorcery' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [81949] = { -- Legends of the Tidesages
            [questKeys.startedBy] = {{211033},{441248}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'Legends of the Tidesages' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [81951] = { -- The Liminal and the Arcane
            [questKeys.startedBy] = {{211033},{441249}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'The Liminal and the Arcane' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [81952] = { -- Everyday Etiquette
            [questKeys.startedBy] = {{211033},{441250}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'Everyday Etiquette' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [81953] = { -- Stonewrought Design
            [questKeys.startedBy] = {{211033},{441251}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'Stonewrought Design' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [81954] = { -- Venomous Journeys
            [questKeys.startedBy] = {{211033},{441252}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'Venomous Journeys' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [81955] = { -- A Mind of Metal
            [questKeys.startedBy] = {{211033},{441253}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'A Mind of Metal' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [81956] = { -- Conjurer's Codex
            [questKeys.startedBy] = {{211033},{441254}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.objectivesText] = {"Collect 'Conjurer's Codex' and bring it to Garion Wendell in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [82208] = { -- Greater Friend of the Library
            [questKeys.startedBy] = {{211033}},
            [questKeys.finishedBy] = {{211033}},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [84395] = { -- Undead Potatoes
            [questKeys.startedBy] = {{5497},{463213}},
            [questKeys.finishedBy] = {{5497}},
            [questKeys.objectivesText] = {"Collect 'Undead Potatoes' and bring it to Jennea Cannon in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [84396] = { -- Magma or Lava?
            [questKeys.startedBy] = {{5497},{463206}},
            [questKeys.finishedBy] = {{5497}},
            [questKeys.objectivesText] = {"Collect 'Magma or Lava?' and bring it to Jennea Cannon in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [84397] = { -- Northern Kalimdor - A Comprehensive Guide
            [questKeys.startedBy] = {{5497},{463209}},
            [questKeys.finishedBy] = {{5497}},
            [questKeys.objectivesText] = {"Collect 'Northern Kalimdor - A Comprehensive Guide' and bring it to Jennea Cannon in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [84398] = { -- A Study of the Light
            [questKeys.startedBy] = {{5497},{463207}},
            [questKeys.finishedBy] = {{5497}},
            [questKeys.objectivesText] = {"Collect 'A Study of the Light' and bring it to Jennea Cannon in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [84399] = { -- Ka-Boom!
            [questKeys.startedBy] = {{5497},{463214}},
            [questKeys.finishedBy] = {{5497}},
            [questKeys.objectivesText] = {"Collect 'Ka-Boom!' and bring it to Jennea Cannon in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [84400] = { -- The Knight and the Lady
            [questKeys.startedBy] = {{5497},{463208}},
            [questKeys.finishedBy] = {{5497}},
            [questKeys.objectivesText] = {"Collect 'The Knight and the Lady' and bring it to Jennea Cannon in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [84401] = { -- Scourge: Undead Menace or Misunderstood?
            [questKeys.startedBy] = {{5497},{463212}},
            [questKeys.finishedBy] = {{5497}},
            [questKeys.objectivesText] = {"Collect 'Scourge: Undead Menace or Misunderstood?' and bring it to Jennea Cannon in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [84402] = { -- Necromancy 101
            [questKeys.startedBy] = {{5497},{463211}},
            [questKeys.finishedBy] = {{5497}},
            [questKeys.objectivesText] = {"Collect 'Necromancy 101' and bring it to Jennea Cannon in Stormwind."},
            [questKeys.zoneOrSort] = zoneIDs.STORMWIND_CITY,
        },
        [91899] = { -- A Sealed Crate
            [questKeys.zoneOrSort] = zoneIDs.REDRIDGE_MOUNTAINS,
        },
        [91900] = { -- A Sealed Crate
            [questKeys.zoneOrSort] = zoneIDs.REDRIDGE_MOUNTAINS,
        },
        [91901] = { -- A Sealed Crate
            [questKeys.zoneOrSort] = zoneIDs.REDRIDGE_MOUNTAINS,
        },
        [91902] = { -- A Sealed Crate
            [questKeys.zoneOrSort] = zoneIDs.REDRIDGE_MOUNTAINS,
        },
        [91903] = { -- A Sealed Crate
            [questKeys.zoneOrSort] = zoneIDs.REDRIDGE_MOUNTAINS,
        },
        [91904] = { -- A Sealed Crate
            [questKeys.zoneOrSort] = zoneIDs.REDRIDGE_MOUNTAINS,
        },
        [91905] = { -- A Sealed Crate
            [questKeys.zoneOrSort] = zoneIDs.REDRIDGE_MOUNTAINS,
        },
        [91906] = { -- A Sealed Crate
            [questKeys.zoneOrSort] = zoneIDs.REDRIDGE_MOUNTAINS,
        },
        [91907] = { -- A Sealed Crate
            [questKeys.zoneOrSort] = zoneIDs.REDRIDGE_MOUNTAINS,
        },
        [93862] = { -- Crate Return
            [questKeys.zoneOrSort] = zoneIDs.REDRIDGE_MOUNTAINS,
        },
        [94004] = { -- Craftsman's Writ: Elixir of Ogre's Strength
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94212] = { -- Craftsman's Writ: Elixir of Wisdom
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94213] = { -- Craftsman's Writ: Lesser Mana Potion
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94214] = { -- Craftsman's Writ: Shadow Protection Potion
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94215] = { -- Craftsman's Writ: Free Action Potion
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94216] = { -- Craftsman's Writ: Elixir of Lesser Agility
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94217] = { -- Craftsman's Writ: Lesser Troll's Blood Elixir
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94218] = { -- Craftsman's Writ: Elixir of Defense
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94219] = { -- Craftsman's Writ: Draught of Water Breathing
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94220] = { -- Craftsman's Writ: Pearl-Handled Dagger
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94221] = { -- Craftsman's Writ: Golden Rod
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94222] = { -- Craftsman's Writ: Iridescent Hammer
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94223] = { -- Craftsman's Writ: Silver Skeleton Key
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94224] = { -- Craftsman's Writ: Heavy Bronze Mace
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94225] = { -- Craftsman's Writ: Rough Bronze Leggings
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94226] = { -- Craftsman's Writ: Green Iron Gauntlets
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94227] = { -- Craftsman's Writ: Big Bronze Knife
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94228] = { -- Craftsman's Writ: Green Iron Boots
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94229] = { -- Craftsman's Writ: Ornate Spyglass
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94230] = { -- Craftsman's Writ: Explosive Sheep
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94231] = { -- Craftsman's Writ: Moonsight Rifle
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94232] = { -- Craftsman's Writ: Minor Recombobulator
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94233] = { -- Craftsman's Writ: Practice Lock
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94234] = { -- Craftsman's Writ: Shadow Goggles
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94235] = { -- Craftsman's Writ: Gnomish Universal Remote
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94236] = { -- Craftsman's Writ: Big Bronze Bomb
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94237] = { -- Craftsman's Writ: Crafted Solid Shot
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94238] = { -- Craftsman's Writ: Heavy Leather Ball
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94239] = { -- Craftsman's Writ: Fine Leather Pants
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94240] = { -- Craftsman's Writ: Herbalist's Gloves
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94241] = { -- Craftsman's Writ: Dark Leather Tunic
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94242] = { -- Craftsman's Writ: Pilferer's Gloves
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94243] = { -- Craftsman's Writ: Heavy Quiver
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94244] = { -- Craftsman's Writ: Dark Leather Shoulders
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94245] = { -- Craftsman's Writ: Barbaric Gloves
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94246] = { -- Craftsman's Writ: Red Whelp Gloves
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94247] = { -- Craftsman's Writ: Lesser Wizard's Robe
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94248] = { -- Craftsman's Writ: Blue Overalls
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94249] = { -- Craftsman's Writ: Azure Silk Hood
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94250] = { -- Craftsman's Writ: Small Silk Pack
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94251] = { -- Craftsman's Writ: Phoenix Pants
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94252] = { -- Craftsman's Writ: Red Woolen Boots
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94253] = { -- Craftsman's Writ: Colorful Kilt
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94254] = { -- Craftsman's Writ: Greater Adept's Robe
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94255] = { -- Craftsman's Writ: Spider Silk Slippers
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,175}},
        },
        [94256] = { -- Craftsman's Writ: Frost Protection Potion
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94257] = { -- Craftsman's Writ: Lesser Invisibility Potion
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94258] = { -- Craftsman's Writ: Lesser Stoneshield Potion
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94259] = { -- Craftsman's Writ: Nature Protection Potion
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94260] = { -- Craftsman's Writ: Catseye Draught
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94261] = { -- Craftsman's Writ: Great Rage Potion
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94262] = { -- Craftsman's Writ: Mana Potion
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94263] = { -- Craftsman's Writ: Fire Protection Potion
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94264] = { -- Craftsman's Writ: Shadow Oil
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94265] = { -- Craftsman's Writ: Goblin Rocket Fuel
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94266] = { -- Craftsman's Writ: Elixir of Agility
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94267] = { -- Craftsman's Writ: Wildvine Potion
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94268] = { -- Craftsman's Writ: Steel Plate Helm
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94269] = { -- Craftsman's Writ: Inlaid Mithril Cylinder
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94270] = { -- Craftsman's Writ: Steel Weapon Chain
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94271] = { -- Craftsman's Writ: Ornate Mithril Shoulders
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94272] = { -- Craftsman's Writ: Blue Glittering Axe
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94273] = { -- Craftsman's Writ: Moonsteel Broadsword
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94274] = { -- Craftsman's Writ: Golden Scale Coif
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94275] = { -- Craftsman's Writ: Solid Sharpening Stone
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94276] = { -- Craftsman's Writ: Wicked Mithril Blade
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94277] = { -- Craftsman's Writ: Truesilver Rod
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94278] = { -- Craftsman's Writ: Golden Scale Gauntlets
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94279] = { -- Craftsman's Writ: Heavy Mithril Axe
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94280] = { -- Craftsman's Writ: Mechanical Dragonling
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94281] = { -- Craftsman's Writ: Advanced Target Dummy
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94282] = { -- Craftsman's Writ: Craftsman's Monocle
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94283] = { -- Craftsman's Writ: Goblin Land Mine
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94284] = { -- Craftsman's Writ: Catseye Ultra Goggles
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94285] = { -- Craftsman's Writ: Unstable Trigger
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94286] = { -- Craftsman's Writ: Flash Bomb
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94287] = { -- Craftsman's Writ: Fire Goggles
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94288] = { -- Craftsman's Writ: Mithril Frag Bomb
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94289] = { -- Craftsman's Writ: Gyromatic Micro-Adjuster
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94290] = { -- Craftsman's Writ: Mechanical Repair Kit
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94291] = { -- Craftsman's Writ: Dark Iron Bomb
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94292] = { -- Craftsman's Writ: Comfortable Leather Hat
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94293] = { -- Craftsman's Writ: Guardian Cloak
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94294] = { -- Craftsman's Writ: Dusky Bracers
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94295] = { -- Craftsman's Writ: Wild Leather Helmet
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94296] = { -- Craftsman's Writ: Wild Leather Shoulders
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94297] = { -- Craftsman's Writ: Quickdraw Quiver
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94298] = { -- Craftsman's Writ: Swift Boots
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94299] = { -- Craftsman's Writ: Nightscape Shoulders
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94300] = { -- Craftsman's Writ: Big Voodoo Mask
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94301] = { -- Craftsman's Writ: Big Voodoo Robe
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94302] = { -- Craftsman's Writ: Turtle Scale Breastplate
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94303] = { -- Craftsman's Writ: Thick Leather Ammo Pouch
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94304] = { -- Craftsman's Writ: Mageweave Bag
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94305] = { -- Craftsman's Writ: Shadoweave Gloves
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94306] = { -- Craftsman's Writ: Crimson Silk Robe
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94307] = { -- Craftsman's Writ: Shadoweave Robe
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94308] = { -- Craftsman's Writ: Enchanted Mageweave Pouch
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94309] = { -- Craftsman's Writ: Star Belt
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94310] = { -- Craftsman's Writ: Black Mageweave Vest
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94311] = { -- Craftsman's Writ: Red Mageweave Pants
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94312] = { -- Craftsman's Writ: Orange Martial Shirt
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94313] = { -- Craftsman's Writ: White Bandit Mask
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94314] = { -- Craftsman's Writ: Cindercloth Robe
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94315] = { -- Craftsman's Writ: Earthen Silk Belt
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,225}},
        },
        [94316] = { -- Craftsman's Writ: Potion of Demonslaying
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94317] = { -- Craftsman's Writ: Dreamless Sleep Potion
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94318] = { -- Craftsman's Writ: Greater Fire Protection Potion
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94319] = { -- Craftsman's Writ: Draught of Detect Demon
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94320] = { -- Craftsman's Writ: Gift of Arthas
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94321] = { -- Craftsman's Writ: Flask of Chromatic Resistance
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94322] = { -- Craftsman's Writ: Limited Invulnerability Potion
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94323] = { -- Craftsman's Writ: Major Rejuvenation Potion
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94324] = { -- Craftsman's Writ: Distilled Firewater
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94325] = { -- Craftsman's Writ: Radiant Circlet
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94326] = { -- Craftsman's Writ: Radiant Belt
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94327] = { -- Craftsman's Writ: Orcish War Leggings
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94328] = { -- Craftsman's Writ: Mithril Spurs
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94329] = { -- Craftsman's Writ: Imperial Plate Chest
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94330] = { -- Craftsman's Writ: Darkrune Gauntlets
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94331] = { -- Craftsman's Writ: Huge Thorium Battleaxe
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94332] = { -- Craftsman's Writ: Arcanite Skeleton Key
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94333] = { -- Craftsman's Writ: Ebon Shiv
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94334] = { -- Craftsman's Writ: Masterwork Target Dummy
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94335] = { -- Craftsman's Writ: Green Lens
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94336] = { -- Craftsman's Writ: Lifelike Mechanical Toad
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94337] = { -- Craftsman's Writ: Gnomish Alarm-O-Bot
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94338] = { -- Craftsman's Writ: Goblin Jumper Cables XL
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94339] = { -- Craftsman's Writ: Field Repair Bot 74A
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94340] = { -- Craftsman's Writ: Truesilver Transformer
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94341] = { -- Craftsman's Writ: Sniper Scope
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94342] = { -- Craftsman's Writ: Tranquil Mechanical Yeti
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94343] = { -- Craftsman's Writ: Wicked Leather Pants
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94344] = { -- Craftsman's Writ: Gordok Ogre Suit
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94345] = { -- Craftsman's Writ: Volcanic Breastplate
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94346] = { -- Craftsman's Writ: Runic Leather Headband
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94347] = { -- Craftsman's Writ: Wicked Leather Bracers
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94348] = { -- Craftsman's Writ: Chimeric Vest
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94349] = { -- Craftsman's Writ: Heavy Scorpid Helm
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94350] = { -- Craftsman's Writ: Runic Leather Bracers
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94351] = { -- Craftsman's Writ: Frostsaber Boots
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94352] = { -- Craftsman's Writ: Wizardweave Turban
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94353] = { -- Craftsman's Writ: Runecloth Bag
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94354] = { -- Craftsman's Writ: Runecloth Boots
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94355] = { -- Craftsman's Writ: Tuxedo Jacket
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94356] = { -- Craftsman's Writ: Felcloth Boots
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94357] = { -- Craftsman's Writ: Cenarion Herb Bag
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94358] = { -- Craftsman's Writ: Shadoweave Mask
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94359] = { -- Craftsman's Writ: Ghostweave Vest
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [94360] = { -- Craftsman's Writ: Soul Pouch
            [questKeys.reputationReward] = {{factionIDs.AZEROTH_COMMERCE_AUTHORITY,300}},
        },
        [97286] = { -- Research Access
            [questKeys.startedBy] = {{211033}},
            [questKeys.finishedBy] = {{211033}},
        },
    }

    if UnitFactionGroup("Player") == "Horde" then
        return questFixesHorde
    else
        return questFixesAlliance
    end
end
