<img src="docs/icon.png" width="96" align="right" alt="LevelPilot icon">

# LevelPilot

**One arrow. One instruction. The fastest way to the next level.**

LevelPilot is a leveling guide for World of Warcraft that never makes you open a map and wonder what to do next. It reads your quest log, works out what pays the most experience an hour from where you are standing, and points an arrow at it. Prefer kill quests? One setting puts them first.

[![Download LevelPilot](https://img.shields.io/badge/Download-LevelPilot.zip-33d6ff?style=for-the-badge)](https://github.com/Rffsilva/LevelPilot/releases/latest/download/LevelPilot.zip)
[![Download without the database](https://img.shields.io/badge/Download-without_database-8c8c8c?style=for-the-badge)](https://github.com/Rffsilva/LevelPilot/releases/latest/download/LevelPilot-without-database.zip)

The first download works on its own. The second is the addon alone (about 100 KB) for players who already have QuestieDB installed.

![LevelPilot: the guide, the plan and the zone advice](docs/overview.png)

## What it does

### Follow the arrow
- **One step at a time.** What to do, who to talk to, how far and which way.
- **Everything at this spot.** Other quests you can work on right here are listed under the arrow with their progress, then the next stops with their distance.
- **Click a quest name** anywhere in the addon to open it in your quest log.
- **Pick your own.** Select any quest in your quest log and click the LevelPilot button beside it, or choose from "All my quests" on the guide. The arrow stays on that quest until its work is done, and what is around it comes next.
- **As small as you like.** Fold the guide down to one line, or switch it off and keep only the plan.
- **Fewer walks back.** Hand-ins close to each other are saved up for one trip.

### A plan built on XP an hour
- **Every option ranked.** Each zone, each dungeon and plain mob grinding is scored by experience an hour, with the trip there counted against it.
- **The route for the next levels.** The plan lays out which zones to do in which order, and why. Hover a line for the reasoning, click it to head there.
- **Dungeon runs prepared.** Choose a dungeon in the plan and the arrow first takes you to pick up its quests, nearest first, then to the entrance.
- **Real travel times.** It counts only the flight paths you have discovered, and uses boats, and your hearthstone when that is quicker.
- **It learns your pace.** After an hour of play the estimates are tuned to how fast you actually level.

### Made for parties
- **One shared plan.** Friends running LevelPilot get the same plan and the same next quest, worked out from the quests each of you still has.
- **Your figure beside the party's.** The group plan shows the party's average XP an hour and yours in brackets.
- **Suggest a move.** Click any line of the plan and your friends get a pop-up to accept or decline. Accepting points their arrow there too.
- **See who is where.** The guide shows who has arrived, who is on the way and who is on the same quest.

### The small things
- **Quest log cleanup.** Old quests worth dropping, each with the reason.
- **Rare mobs** in your zone, with level, direction and coordinates.
- **Town errands** when you are passing anyway: trainer, repairs, a full bag.
- **Upgrade hints** on item tooltips and quest rewards.

### It stays out of your way
Nothing is accepted, handed in, abandoned, sold or equipped for you. Automatic accept and hand-in exist, and are off until you turn them on. Abandoning a quest always takes your own two clicks.

## Install

1. [Download LevelPilot.zip](https://github.com/Rffsilva/LevelPilot/releases/latest/download/LevelPilot.zip) and unzip it.
2. Copy the `LevelPilot` and `LevelPilot_Data` folders into `Interface/AddOns`.
3. Log in. The arrow appears as soon as the quest data has loaded.

**Already have QuestieDB?** Take [the download without the database](https://github.com/Rffsilva/LevelPilot/releases/latest/download/LevelPilot-without-database.zip) and copy only the `LevelPilot` folder.

**Quest data.** If you have QuestieDB installed, LevelPilot uses it. If not, it loads `LevelPilot_Data`, a built-in copy of the same database, so it works on its own.

Built for WoW Forever (interface 16001).

## Commands

| Command | What it does |
| --- | --- |
| `/lp` | Show or hide the guide, and list the commands |
| `/lp plan` | The fastest route for the next levels, with dungeons |
| `/lp zones` | Where to quest next, what to pick up, quest log cleanup |
| `/lp group` / `/lp solo` | Follow the party's plan or your own |
| `/lp party` | Who in the party is connected |
| `/lp pin` / `/lp unpin` | Choose a quest to do first, or go back to the usual order |
| `/lp skip` / `/lp unskip` | Skip the current quest, or bring skipped quests back |
| `/lp options` | Settings |

The minimap button opens the plan. Shift-click hides the guide, right-click opens the options.

## Party sync and privacy

In a party, LevelPilot talks to other copies of itself over the game's party addon channel. It sends quest numbers, your level, the plan and the step you are on. Nothing leaves the game.

## Credits

All quest data is the work of the [Questie](https://github.com/Questie/Questie) team and its many contributors. `LevelPilot_Data` is a renamed copy of QuestieDB 1.1.13; [NOTICE.md](LevelPilot_Data/NOTICE.md) lists who made it and what was changed. LevelPilot is a separate project and is not affiliated with them.

## Licence

- `LevelPilot`: [GNU Affero General Public License v3.0](LICENSE)
- `LevelPilot_Data`: the licence of the original database, see [LevelPilot_Data/LICENSE.md](LevelPilot_Data/LICENSE.md)
