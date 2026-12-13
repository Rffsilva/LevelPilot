# LevelPilot

**One arrow. One instruction. The fastest way to the next level.**

LevelPilot is a leveling guide for WoW Forever. It reads your quest log, works out what pays the most experience an hour from where you are standing, and points an arrow at it. Prefer kill quests? One setting puts them first.

![LevelPilot: the guide, the plan and the zone advice](https://raw.githubusercontent.com/Rffsilva/LevelPilot/main/docs/overview.png)

## Follow the arrow
- **One step at a time.** What to do, who to talk to, how far and which way.
- **Everything at this spot.** Other quests you can work on right here are listed under the arrow, then the next stops with their distance.
- **Click a quest name** to open it in your quest log.
- **Pick your own.** Select any quest in your quest log and click the LevelPilot button beside it, or choose from "All my quests" on the guide. The arrow stays on that quest until its work is done, and what is around it comes next.
- **As small as you like.** Fold the guide down to one line, or switch it off and keep only the plan.
- **Fewer walks back.** Hand-ins close to each other are saved up for one trip.

## A plan built on XP an hour
- **Every option ranked.** Each zone, each dungeon and plain mob grinding is scored by experience an hour, with the trip there counted against it.
- **The route for the next levels.** Hover a line for the reasoning, click it to head there.
- **Dungeon runs prepared.** Choose a dungeon in the plan and the arrow first takes you to pick up its quests, nearest first, then to the entrance.
- **Real travel times.** It counts only the flight paths you have discovered, and uses boats, and your hearthstone when that is quicker.
- **It learns your pace.** After an hour of play the estimates are tuned to how fast you actually level.

## Made for parties
- **One shared plan.** Friends running LevelPilot get the same plan and the same next quest.
- **Your figure beside the party's.** The group plan shows the party's average XP an hour and yours in brackets.
- **Suggest a move.** Click any line of the plan and your friends get a pop-up to accept or decline.
- **See who is where.** Who has arrived, who is on the way and who is on the same quest.

## The small things
- Quest log cleanup: old quests worth dropping, each with the reason.
- Rare mobs in your zone, with level, direction and coordinates.
- Town errands when you are passing anyway: trainer, repairs, a full bag.
- Upgrade hints on item tooltips and quest rewards.

## It stays out of your way
Nothing is accepted, handed in, abandoned, sold or equipped for you. Automatic accept and hand-in exist, and are off until you turn them on.

## Requires QuestieDB
LevelPilot reads its quest data from the **QuestieDB** addon. The CurseForge app installs it for you. If you install by hand, download QuestieDB as well.

## Commands
- `/lp` shows or hides the guide and lists the commands
- `/lp plan` the fastest route for the next levels, with dungeons
- `/lp zones` where to quest next, what to pick up, quest log cleanup
- `/lp pin` choose a quest to do first, `/lp unpin` to go back to the usual order
- `/lp group` and `/lp solo` follow the party's plan or your own
- `/lp options` settings

Party sync uses the game's party addon channel only: quest numbers, your level, the plan and the step you are on. Nothing leaves the game.

Source and issues: https://github.com/Rffsilva/LevelPilot
