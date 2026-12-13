#!/bin/sh
# Builds the two packages into dist/ (not committed):
#   LevelPilot.zip              both folders, works on its own      -> GitHub release
#   LevelPilot-curseforge.zip   LevelPilot only, QuestieDB required -> CurseForge
#   LevelPilot-without-database.zip   the same file, under the name the README links to
set -e
cd "$(dirname "$0")"
version=$(sed -n 's/^## Version: *//p' LevelPilot/LevelPilot.toc | tr -d '\r')
rm -rf dist && mkdir -p dist/stage
cp -R LevelPilot dist/stage/LevelPilot
cp LICENSE dist/stage/LevelPilot/LICENSE
find dist/stage -name .DS_Store -delete
(cd dist/stage && zip -qr -X ../LevelPilot-curseforge.zip LevelPilot)
cp dist/LevelPilot-curseforge.zip dist/LevelPilot-without-database.zip
cp -R LevelPilot_Data dist/stage/LevelPilot_Data
find dist/stage -name .DS_Store -delete
(cd dist/stage && zip -qr -X ../LevelPilot.zip LevelPilot LevelPilot_Data)
rm -rf dist/stage
echo "LevelPilot $version"
ls -l dist
