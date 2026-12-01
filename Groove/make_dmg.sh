#!/bin/bash
# Builds Groove.dmg (drag-to-Applications installer). Run on a Mac.
set -e
cd "$(dirname "$0")"
./build_app.sh
rm -rf dmg_staging Groove.dmg
mkdir dmg_staging
cp -R Groove.app dmg_staging/
ln -s /Applications dmg_staging/Applications
hdiutil create -volname "Groove" -srcfolder dmg_staging -ov -format UDZO Groove.dmg
rm -rf dmg_staging
echo "Done: $(pwd)/Groove.dmg"
