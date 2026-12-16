# Gather & Forage — Field Guide Lab 0.3.12-dev

Independent presentation lab. Open with /gnstyle. It does not replace the production Finder/Seeker, write their settings or save its selections/posts across reload.

## Expanded evidence profile · Field Guide Lab

With the expanded profile, run **/gnstyle data** to print the decoded cache counts, available lookup timings, first package load times and combined addon memory. Lookup times include synchronous package loads. The memory snapshot runs only on request. The command leaves the cache and your choices intact.

The staged build with GatherNext_Data_Kalimdor and GatherNext_Data_EasternKingdoms uses this same interface with 531 catalogue items across 48 maps. The seven-material example below describes the unexpanded build. Post locations, goals and starting selections remain session examples.

Try **Shadowgem** in **The Barrens**. Scroll the vein list above the creature and object tables. Select a vein to inspect it. Add Shadowgem to Seeker and commit The Barrens to enable the target control. Each vein has its own tick in Targets. Review the ticks before planning, as new gathering families and ambiguous methods start off pending review. If a package is unavailable, retry after it becomes available. Clearing idle data leaves your session choices intact.

## Moving and scrolling

Drag the left title block (Gather & Forage) to move the full pane. A small grip and hover hint identify this area. Finder/Seeker page backgrounds, navigation and table controls do not move the window. The Field Kit retains its title-header grip; selected map posts retain their separate Hold click to move bar.

Lists use a visible native scrollbar thumb, arrows and mouse wheel. Drag down to later rows and up to earlier rows. The native thumb is also the input surface; list refreshes do not reanchor the track during dragging. Native WoW input/scale verification for this cleanup remains pending; Lua/Wowless checks and manual simulator input checks pass.

## Finder and Seeker

In **Seeker → Materials**, choose **Remove** beside a quantity to take that material out of Seeker. The gathering zone and other materials stay in place. Adding it again starts at **Continuous**. To keep a material without a quantity goal, clear its amount and press Enter. **Goals** remains a read-only summary.

The star icon pivots to saved-material/source specimens. Finder owns research; Seeker owns the selected material/quantity and planning pipeline.

Search supports partial names, exact names, item IDs and item links. Partial results offer choices; direct matches open the relevant creature/gathering view. Exact-result pages show Search another material as a passive placeholder; Back to materials restores the earlier query. Inline clear stays beside the input. A next-search draft survives zone/source refreshes.

The fixed material capsule owns material star/link previews and Add to Seeker. Adding keeps Finder open and creates one selection; In Seeker is its state and clicking again removes it. Removing discards that entry and its quantity; readding defaults to Continuous. Other materials/quantities remain unchanged. Main Seeker navigation is the deliberate way to review selections.

Zone choice is separate: the pickaxe explicitly sets the Seeker gathering zone. An unselected zone is dark grey; selected is full colour on gold. Hover explains state/action. Browsing other zones does not change the committed Seeker zone. Source rows retain source identity and recorded-location counts; most data remains illustrative.

## Optional connected map inspection

With GatherNext_MapInspectionLab present, the development build uses seven sample materials in The Barrens and Durotar where recorded. Search Copper Ore, choose Venture Co. Worker and use the bronze target icon to add it for the committed Seeker zone. The material must already be in Seeker. Change inclusion in Targets using the individual ticks or All off and Restore. Clear selection forgets held choices in that table. The gathering node has its own independent tick. Linen Cloth in The Barrens has 107 sources and 531 positions. Material locations opens the zone/material view; See locations opens the chosen source. Unsupported materials/zones remain presentation fixtures and must not be mistaken for connected data.

Inspection opens WoW's map, hides the full pane and suppresses the general resource overlay. Entry highlights all requested positions. Clicking a group keeps it highlighted after pointer exit; clicking again restores all. Source view has a header control to widen to Zone material view. Return restores Finder/Seeker context and closes the map. Inspection card position is draggable/clamped and retained for the session. Portrait is a placeholder. Inspection performance status is session-only; it is not dumped to SavedVariables.

## Planning and post fixtures

/gnstyle planning opens the native map and compact Field Kit. Edit / Posts / Map filters swap the same body. Post editing and Place another post sit above the stable Return island; Pathseeker options/preview sit below. Collapse leaves a small map-edge launcher. The normal planner return respects ownership of an already-open player map; the deliberate inspection return described above closes it.

Choose a post by dropdown or Next. Radius, Awake/Asleep, Move, Remove and 25-yard nudges share the same session post. Radius is bounded to 50–2500 yards. Selection does not change participation. Awake includes the post in the preview fixture. Move/Place arm a cancellable map click. Each map has a separate session collection. With Inspection loaded, Build preview computes route points and creature areas from selected sites within awake posts. The filters show or hide gathering nodes and other sites. They leave the preview unchanged. No guidance starts. Standalone mode retains the original fixtures.

Click a map post or Posts → Edit details to open its identity. Clicking the same marker again closes it. Save commits Name/Note and closes; unchanged fields show disabled Save and Close, edited fields show Save and Cancel. Cancel, Escape or same-marker close discards the text draft. Changing post/zone, deleting the post or leaving the map also discards it. With Inspection loaded, hover a Current coverage icon for the included sources in this post. A site shared by two materials remains eligible until both links are off. History/material-add controls do not belong here.

The selected-post mini-bar sits beside the marker: radius minus/plus, Sun/Moon state and Hold click to move. Only its dedicated grab bar starts movement. Marker and note move together without snapping. Release places; Escape restores the previous position. Close, map/zone/selection changes or changed canvas geometry cancel an active drag. Radius/state/released movement apply immediately; Name/Note Save/Cancel do not undo them. Native distances, rings and route construction are not supplied by these fixtures.

## Diagnostics and limits

/gnstyle check runs structural layout checks; PASS does not certify visual fit or performance. /gnstyle kitstats reports fixed activity/error counters, not CPU or memory measurements. /gnstyle kit posts, empty, long, asleep or normal replace the current map's session fixtures for review.

This candidate adds row actions, sorting and shared target choices to the established controls. Full material and zone coverage, portraits, persistence and production integration remain separate work. Native WoW is the final authority.
