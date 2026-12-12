# LevelPilot data

This folder is a copy of **QuestieDB 1.1.13**, the quest database made by the Questie team and its
contributors (code: Logonz; data: Muehe, TheCrux (BreakBB), Drejjmit, Dyaxler, Cheeq,
TechnoHunter, Yttrium and many others). All credit for the data belongs to them.

It is included so LevelPilot works when QuestieDB is not installed. When QuestieDB is installed,
LevelPilot uses that and this folder is never loaded.

Changes made to the original, as the GPL v3 asks to be stated:

- the folder and its .toc file were renamed to `LevelPilot_Data`;
- `src/config.lua`: `config.addonName` set to `LevelPilot_Data` so the copy finds its own data;
- the .toc title and notes were changed, and it is marked load-on-demand;
- the `icons`, `Types` folders and the changelog were left out. The name and logo of the original
  project are not used.

The licence of the original applies to this folder: see `LICENSE.md` and `gpl-3.0.md`.
The original project: https://github.com/Questie/Questie
