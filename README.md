# Gather & Forage 1.0.0-rc.1 source

Use a clean copy for each build. Use Node.js 24, Sharp 0.35.6 and PowerShell 7.2 or later. Preserve the input file bytes when extracting. See LICENSE.txt and CREDITS.txt.

1. Obtain the [ForeverDB .120 source ZIP](https://codeload.github.com/foreverfraddons/forever-db/zip/639112e5d19a59595e10429de37a8136ca3e61a5) from the publisher. Save it as forever-db-120.zip.
2. In the extracted source directory run `npm install --no-save --package-lock=false sharp@0.35.6` if Sharp is not already on the Node search path.
3. Run `pwsh -File ./build.ps1 -DatabaseZip ./forever-db-120.zip`. The script reads the two database modules as data, restores the captured line endings and checks the source hashes. It builds the guide and resource indexes, then assembles the five folders under dist. Only those five folders go in Interface/AddOns.

The editable material records are the catalogue, details, enrichment and summary JSON files under tools/dbslim/builds/enrichment-001. The herb and mining supplement is tools/dbslim/inputs/gather-20261214.json. To verify this supplement extract the .245 archive linked in CREDITS.txt and run `node tools/dbslim/lib/gather-spots.cjs PATH` after the build. PATH contains ForeverDB and ForeverDB_Full. The script checks the existing supplement. The two index compilers validate their inputs and pin the accepted revisions. Update the appropriate manifest hashes and revision assertions deliberately when changing data.

The editable Lua, UI and artwork inputs are under research and tools/target-index/guide. Build scripts combine the earlier UI with current modules. The dated trees are build inputs, not installable alternatives. The release script sets public metadata, preserves the saved character key and installs the shared notices. Only the final dist tree is for play.
