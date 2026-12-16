local _, N = ...
N.L = {
 TITLE="Gather & Forage", FINDER="Finder", STARRED="Starred", SEEKER="Seeker", CLOSE="Close",
 DRAG_WINDOW="Drag the title to move this window",
 STARRED_HELP="Saved materials and sources. Review them in Finder or Seeker.",
 MATERIAL_STAR="Star this material", MATERIAL_WOWHEAD="View this item on Wowhead",
 MATERIAL_STAR_PREVIEW="Material bookmark preview: %s. No bookmark is saved in this lab.",
 MATERIAL_LINK_PREVIEW="Item link preview: https://www.wowhead.com/forever/item=%d (%s).",
 CHOOSE_SEEKER="Choose a material for Seeker", BACK_SELECTED="Back to selected materials", ADD_SEEKER="Add to Seeker", ALREADY_SELECTED="In Seeker",
 REMOVE_SEEKER="Remove from Seeker",
 EMPTY_SELECTION="No materials selected. Choose Add material to get started.",
 SET_SEEKER_ZONE="Set Seeker zone", SEEKER_ZONE="Seeker zone", ZONE_IN_SEEKER="Gathering zone: %s",
 CHOOSE_HELP="Search or choose a material, then review its acquisition before adding it. Example data only.",
 ADD_REVIEW="Add this material to your gathering selection?", ADD_INFO="This example has no supported gathering method. Return to choose another material.",
 ADD_NOTE="Adds to this lab session only. No targets are built and guidance does not start.",
 GOALS_REVIEW="Review quantities after planning. Set required amounts on Materials; both views use the same selection.",
 QUANTITY="Required amount", PROGRESS="Progress", SKINNING="Skinning", INVALID_AMOUNT="Use a positive whole number, or leave blank for Continuous.",
 LAB="Presentation lab - placeholder content", FOOT="Layout only. Controls switch examples; no searches, bookmarks, goals or posts are saved.",
 SEARCH="Search", SEARCH_HINT="Name, item ID or link", SEARCH_NEXT_HINT="Search another material...", ALL_PROFS="All professions", ALL_MATS="All materials",
 MADE="Made by professions", RECENT="Recently planned - account", SAVED="Starred materials", MATERIALS="Materials",
 RESULTS="Finder results", GOALS="Goals", TARGETS="Targets", PLANNING="Planning", RETURN="Return to Seeker",
 SOURCES="Sources", ZONES="Zones", HIGH="Highest %", NODES="Node locations", REPORTED="Reported", SEEN="Seen",
 CHANCE="Highest chance", COUNT="Most node locations", ALL_SOURCES="All sources", CREATURES="Creatures", OBJECTS="Other objects",
 LOCATION="See locations", STAR="Star for material", WOWHEAD="Wowhead", SELECTED="Selected source: ",
 MATERIAL="Material", ZONE="Zone", LINEN="Linen Cloth", COPPER="Copper Ore", BARRENS="The Barrens", UNKNOWN="Unknown",
 BACK="Materials", EXAMPLE="Example:", CREATURE_EXAMPLE="Creature sources", NODE_EXAMPLE="Gatherable sources",
 ZONE_TOTAL="18 zones", SOURCE_TOTAL="40 sources", DISPLAY="Showing %d-%d of %d", HINT="Scroll to inspect more placeholder entries.",
 CAVEAT="Reported rates; Seen means recorded locations. Values in this lab are illustrative.",
 MINING="Mining", PRIMARY="Gathering nodes", ALTERNATIVES="Other ways to obtain this material", PROVIDES="Provides",
 REVIEW="Review in Finder", SELECT="Review in Seeker", REMOVE="Remove", METHOD="Method", GOAL="Goal", PRIORITY="Priority",
 CONTINUOUS="Continuous", PREP="What would you like to gather?", CHOSEN="Selected materials", ADD="Add material",
 WHERE="Where am I gathering?", BUILD="Build targets", BUILD_HINT="Presentation only - no target build is connected.",
 TARGET_HINT="Providers of the chosen materials. Select a row to inspect its layout.",
 PLACE="Place post", POSTS="Posts", MOVE="Move", RADIUS="Radius", PREVIEW="Build preview", START="Start seeking",
 POST_TITLE="Your gathering posts", COLLAPSE="Collapse", EXPAND="Planning controls", MAP_TOOLS="Gather & Forage map tools",
 MAP_HINT="Native WoW map. This lab creates no pins, posts or route.", MAP_UNAVAILABLE="Native map is unavailable in this host.",
 RETURN_RESULTS="Return to results", CLEAR="Clear locations", FILTERS="Materials on map", SHOW_POSTS="Show posts",
 RADIUS_VALUE="625 yd", BENCH_ONLY="Example controls only", NO_WRITE="Preview action - nothing was changed.",
 SECTION_NOTE="Each row is an independent horizontally browsable collection.",
 NEXT="Next", PREVIOUS="Previous", RESET="Reset example", CHECK="Check layout", REPORT="Layout report printed to chat.",
 MATERIAL_NAMES={"Linen Cloth","Copper Ore","Light Leather","Silver Ore","Medium Leather","Briarthorn","Wool Cloth","Silk Cloth"},
 CRAFT_NAMES={"Linen Bandage","Copper Bar","Bolt of Linen Cloth","Coarse Thread Sample","Handcrafted Material With a Longer Name","Silver Bar","Leatherworking Supply","Engineering Part"},
 ZONE_NAMES={"The Barrens","Silverpine Forest","Elwynn Forest","Teldrassil","Westfall","Loch Modan","Durotar","Dun Morogh","Stonetalon Mountains","Thousand Needles","Darkshore","Hillsbrad Foothills","Wetlands","Desolace","Ashenvale","Duskwood","Redridge Mountains","Thunder Bluff"},
 SOURCE_NAMES={"Kolkar Wrangler","Venture Co. Drudger","Southsea Brigand","Razormane Quilboar","Burning Blade Bruiser","Kolkar Stormer","Theramore Marine","Northwatch Guard"},
 OBJECT_NAMES={"Battered Chest","Solid Chest","Worn Container","Sealed Supply Crate"},
 NODE_NAMES={"Copper Vein","Rich Copper Deposit"},
 POST_NAMES={"Crossroads approach","Eastern rise","Southern hollow"},
}
local L=N.L
L.FOOT="Interactive fixtures only. Rates, locations and collections are illustrative; no product data is read or saved."
L.J_SEARCH="Search fixture materials"
L.J_RECENT="Materials from built plans across characters. Example history only."
L.J_COLLECTIONS="Browse collections or search by name, item ID or link."
L.J_MATCHES="%d matching materials"
L.J_EMPTY="No matching materials"
L.J_EMPTY_HELP="Try a shorter name, or clear the search to browse the collections."
L.J_CLEAR="Clear search"
L.J_BACK="Back to materials"
L.J_ZONES="%d zones"
L.J_SOURCES="%d sources"
L.J_SOURCE="%s - group %02d"
L.J_UNAVAILABLE="Optional source unavailable"
L.J_UNAVAILABLE_HELP="This example has no usable source response. Your material stays selected; retry or return to materials."
L.J_RETRY="Retry example"
L.J_UNKNOWN="Acquisition not recorded"
L.J_UNKNOWN_HELP="The material is identified, but no acquisition evidence is available. No rate or location can be inferred."
L.J_PRODUCTION="Made by a profession"
L.J_PRODUCTION_HELP="A recorded profession operation and its ingredients belong here. This is a production answer, not a farming location or a reported drop chance."
L.J_NO_SOURCES="No recorded sources in this example"
L.J_NO_SOURCES_HELP="No sources are available here. This does not mean the material cannot be obtained elsewhere."
L.J_NO_COORDS="Locations unavailable for this source. You can still inspect its evidence and keep the research context."
L.J_MAP="%s / %s / %s"
L.J_MAP_HELP="Illustrative source marks on the native map; not verified locations. Clear removes only these lab marks."
L.J_MAP_CLEARED="Lab marks cleared. Return keeps your selected material, zone, source and scroll positions."
L.J_MAP_UNAVAILABLE="Native map unavailable. Your research context is retained."
L.J_POST="Post authoring belongs to the shared post service. This lab places no saved posts."
L.J_COPY="External research is not connected in this fixture. No browser or provider is opened."
L.J_STAR="Bookmark controls remain illustrative. Nothing was saved."
L.J_FIXTURES="Example materials: Linen Cloth, Copper Ore, Copper Bar, Unknown Material, Unavailable Material, Unmapped Material, Empty Material."
L.J_ITEMS={
 {id=2589,name="Linen Cloth",kind="creature",icon="INV_Fabric_Linen_01"},
 {id=2770,name="Copper Ore",kind="node",icon="INV_Ore_Copper_01"},
 {id=2318,name="Light Leather",kind="creature",icon="INV_Misc_LeatherScrap_03"},
 {id=2840,name="Copper Bar",kind="production",icon="INV_Ingot_02"},
 {id=1251,name="Linen Bandage",kind="production",icon="INV_Misc_Bandage_15"},
 {id=2996,name="Bolt of Linen Cloth",kind="production",icon="INV_Fabric_Linen_02"},
 {id=900001,name="Unknown Material",kind="unknown",icon="INV_Misc_QuestionMark"},
 {id=900002,name="Unavailable Material",kind="unavailable",icon="INV_Misc_QuestionMark"},
 {id=900003,name="Unmapped Material",kind="unmapped",icon="INV_Misc_QuestionMark"},
 {id=900004,name="Empty Material",kind="empty",icon="INV_Misc_QuestionMark"},
 {id=2775,name="Silver Ore",kind="node",icon="INV_Ore_Silver_01"},
 {id=2592,name="Wool Cloth",kind="creature",icon="INV_Fabric_Wool_01"},
 {id=4306,name="Silk Cloth",kind="creature",icon="INV_Fabric_Silk_01"},
 {id=2319,name="Medium Leather",kind="creature",icon="INV_Misc_LeatherScrap_05"},
}

-- Field Kit: presentation-only post editing vocabulary.
local L=N.L
L.K_TITLE="Gathering posts"
L.K_EDIT="Edit"
L.K_MAP="Current map"
L.K_EMPTY="No posts here"
L.K_EMPTY_HELP="Choose a place on the map to begin."
L.K_POST_NAMES={"Crossroads approach","Eastern rise","Southern hollow","River crossing","North ridge","Old watchtower"}
L.K_POST_NUMBER="Gathering post %d"
L.K_LONG_NAME="The long eastern approach beyond the old watchtower"
L.K_AWAKE="Awake"
L.K_ASLEEP="Asleep"
L.K_STATE_HELP="Includes this post in the route construction"
L.K_ASLEEP_ACTION="Awake: included. Click to put this post Asleep."
L.K_AWAKE_ACTION="Asleep: excluded. Click to wake this post."
L.K_INCLUDED="Included in this plan · Awake"
L.K_SAVED="Saved for later · Asleep"
L.K_YARDS="%d yd"
L.K_DASH="—"
L.K_NUDGE="Nudge"
L.K_NUDGE_HELP="Adjust the fixture offset by 25 yd. Map geometry is not changed in this presentation lab."
L.K_OFFSET="E %d yd\nN %d yd"
L.K_CHOOSE="Choose a post"
L.K_NEXT="Next post in this zone"
L.K_COUNT="%d posts · radius in yards"
L.K_RETURN_FINDER="Return to Finder"
L.K_RETURN_TARGETS="Return to Targets"
L.K_PLACE="+ Place another post"
L.K_CANCEL="Cancel placement"
L.K_PLACE_HELP="Place one post\n\nClick the map where you want to gather. Right-click cancels."
L.K_MOVE_HELP="Move this post\n\nClick its new map position. Right-click cancels."
L.K_MAP_VIS="Map visibility  >"
L.K_MAP_HELP="Finder location marks are separate from your posts. Clear locations removes only those research marks. Post markers and radius overlays are not rendered in this specimen."
L.K_OPTIONS="Plan options  >"
L.K_OPTIONS_HELP="Awake posts are included; Asleep posts are kept for later. Selection alone never changes this. Building a preview does not start guidance."
L.K_DIRTY="Preview needs rebuilding"
L.K_READY="Fixture preview refreshed"
L.K_NO_AWAKE="All posts are Asleep. Wake one to preview."
L.K_FIXTURE="Session-only fixtures. No route is generated or saved."
L.K_OPEN="Open the post editor"
L.K_PATHSEEKER="Pathseeker"
L.K_FILTER_TAB="Map\nfilters"
L.K_FILTER_TITLE="Map filters"
L.K_FILTER_HELP="Node and source display options live here. These two controls are presentation placeholders."
L.K_FILTER_NODES="Gathering nodes"
L.K_FILTER_SOURCES="Creature and object sources"
L.K_POST_COUNT="%d posts"
L.K_STATS="Field Kit: refreshes %d; map checks %d / changes %d; radius callbacks %d / changes %d; frames %d; owned errors %d. Counters since reload; not a CPU or memory measurement."
L.PI_TITLE="Post identity"
L.PI_DETAILS="Edit details"
L.PI_NAME="Name"
L.PI_NOTE="Note (optional)"
L.PI_SAVE="Save"
L.PI_CANCEL="Cancel"
L.PI_CLOSE="Close"
L.PI_COVERAGE="Current coverage"
L.PI_COVERAGE_HELP="Selected materials with fixture sources inside this post. Display only."
L.PI_EMPTY_COVERAGE="No selected materials covered."
L.PI_VALIDATION="Enter a name (up to 64 characters) and a note up to 320 characters."
L.PI_FIXTURE="Illustrative positions and coverage. Session only."
L.PI_HOVER="Click to edit this post."
L.PI_HOVER_CLOSE="Click again to close this post. Unsaved edits are discarded."
L.PI_GRAB="Hold click to move"
L.PI_DRAGGING="Release to place · Esc to cancel"
L.PI_GRAB_HELP="Hold the left mouse button here and drag to move the post and its note together. Release to place; Escape restores its position."
L.PI_RADIUS_LESS="Reduce radius"
L.PI_RADIUS_MORE="Increase radius"
L.PI_RADIUS_HELP="Adjust this post's radius by 25 yd. Changes apply immediately; Save and Cancel only affect Name and Note."
L.MI_ZONE="Material locations"
L.MI_SCOPE="Connected map proof: Linen Cloth / The Barrens. Other materials and zones remain presentation fixtures."
L.MI_UNSUPPORTED="This map proof supports Linen Cloth in The Barrens. Your selection has not changed."
L.MI_MISSING="Enable Map Inspection Lab to test this connected map view."
L.MI_FAILED="Could not open location inspection: %s"
L.MI_TARGETS="Recorded target snapshot · %s"
L.MI_BUILD="Build targets to capture the selected materials and zone for this lab session."
L.MI_SNAPSHOT="Linen Cloth / The Barrens · recorded fixture snapshot. Other selected materials are not included in this proof."
L.MI_NO_SNAPSHOT="No connected target snapshot. Select Linen Cloth and The Barrens on Materials, then Build targets."
L.MI_CHANGED="Selections changed since this snapshot. Rebuild on Materials to inspect the new selection."
L.MI_BACK="Back to materials"

N.L.MI_ZONE_HINT="See this material’s recorded locations throughout the selected zone."

-- Selected-source actions, target tables and real post coverage.
N.L.targets={
 plan="Planning",rank="Sort by %s",
 addTarget="Add target for %s",inTarget="Included for %s. Manage in Seeker.",
 wh="WH",wowHint="Copy Wowhead link",
 tableNames={"Creatures","Other objects"},sorts={"Reported","Seen","Balanced"},
 method={herbalism="Herbalism",mining="Mining",drop="Drop",skinning="Skinning",chest="Chest",other_object="Object",fishing="Fishing"},
 multiple="Multiple methods", unavailable="Zone data unavailable. Try again or choose another zone.",
 localEmpty="None of the selected materials have recorded locations here.",
 indexed="Recorded sources vary by zone. Choose a material to see its locations.",
 profile="Field Guide lab - indexed sources",
 dataCounts="Field Guide cache · zones %d/3 · rankings %d/8",
 dataAction="Lookups %d · last %.2f ms · peak %.2f ms",
 dataLoad="%s · first load %.2f ms",
 dataHeap="Guide, inspection and loaded data · %.2f MiB",
 dataUnknown="Addon memory reading unavailable.",
 session="Recorded sources from ForeverDB. Selections and posts last for this session.",
 sharedSites="Locations can be shared by more than one source.",
 gatheringSources="Gathering nodes  %d     Creatures  %d     Other objects  %d",
 emptyTitle="No mapped locations",
 noPositions="This material is in the catalogue, but has no recorded gathering or drop locations.",
 zone="%d local materials",range="%d-%d of %d",total="%d included",
 sort="Sort by",bulkOff="All off",bulkOn="All on",restore="Restore %d",clear="Clear selection",
 target="Target",reported="Reported",seen="Seen",include="Include",wow="Wowhead",loc="See locations",
 all="Material locations",back="Back to materials",build="Build targets",positions="%d locations",
 tab="%s  %d/%d",count="Showing %d-%d of %d",seenHint="Seen counts recorded locations.",
 hint="Only checked sources go to Planning.",ready="Preview ready",unknown="Unknown",
 empty="No recorded sources for these materials in %s.",nothing="Include a target before planning.",
 sortHint="Compare six leading rates at a time by Seen. A band ends below half its leading rate.",
 clearHint="Forget this table's choices, including any held by All off.",
 starred="Remove star",starHint="Star this source for this material in this session.",
 link="Wowhead link",close="Close",loading="Preparing preview...",
 includeHint="Change inclusion for this material.",
 TR_PLAN_SCALE="Invalid map scale",TR_PLAN_START="No origin",TR_PLAN_POSTS="No post",
 TR_PLAN_LIMIT="Too many route points. Try a smaller radius.",TR_PLAN_PRIORITY_MISSING="Missing priority",
 status="Changes pending",loaded="Planning preview is up to date.",noPoints="No included locations in this post.",

 unsupported="No recorded targets for this selection. Try The Barrens or Durotar.",
 buildHint="Build targets for the selected materials and zone.",
 noLocal="No selected targets in this zone.", report="Recorded locations. Seen counts sites, not live spawns.",
 coverage="Included sites inside this post. Hover a material for sources.",
 untested="No connected target data here.",
 counts="%s  ·  %d sites", within="%s  ·  %d", other="+%d other sources",
 postSummary="%d nodes  /  %d creature sites  /  %d other sites",
 preview="%d route points  /  %d creature areas", previewEmpty="No included sites in awake posts.",
 postHint="Selected post coverage. Only awake posts enter the preview.",
 herbalism="Herbalism",filters="Gold marks gathering nodes. Copper marks other sources. Filters only affect map visibility.",
 nudge="Move the post by 25 yards.",
 scope="%s  /  %s", noRecorded="No recorded sources for this zone.", noZone="Choose a supported zone in Materials.",
 zoneHint="Select a zone for Seeker", nodeLabel="%s / %s", 
}
N.L.targets.method.object=N.L.targets.tableNames[2]
