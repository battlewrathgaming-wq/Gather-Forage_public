# Gather & Forage — Resource Map Lab 0.5.2

Visual comparison build over the accepted 0.4.0 resource index. Same 48 supported zones, 433 optional resource payloads, recorded positions, grouping, loading and cache behaviour. No new resources or GatherMate data. Automatic All / Seeker tracked choices remain a browser demonstration and are not wired here.

## Visual changes

Clipped-square resource art with a narrow tarnished-gold rim; matching legend/launcher, quieter olive pinpricks and threads, ivory exact-position highlights. Group badges/counts rest at 62% opacity. Approaching the badge makes it clearer; direct hover or resource-wide focus keeps it clear. Proximity changes only badges; direct hover still reveals exact nodes. Existing right-click cell hiding/relocation is retained.

Hover the portal to open the resource drawer; click individual resources to show them. Portal click hides/shows the selected layer. `/gnmap demo` exposes both gathering professions as a test fixture; `/gnmap live` restores your professions. `/gnmap motion off|on` controls fades for this session.

Group hover reveals locations without a floating tooltip. For interaction instructions, open the drawer and hover **[i] Group controls** under **Info**. The drawer holds a small help entry; its explanation appears only on deliberate hover. Resource-choice tooltips remain available in the drawer.

## Compare in the actual client

1. `/reload`, then `/gnmap native` and `/gnmap`. Choose the same zone and resource set for both treatments. Let construction settle. Keep Questie enabled.
2. `/gnmap art classic` restores the previous badge/dot appearance and stops proximity sampling. Run `/gnmap artprobe` and leave the mouse still for ten seconds.
3. `/gnmap art styled`, then `/gnmap artprobe`; repeat the same still-mouse interval. For a second pair, move the mouse across the same area during both probes.
4. Try direct hover, click a resource group, hide/show, map close/reopen and a brief pan/zoom. Check readable counts, smooth proximity, no flicker or stale highlights, and no input interruption.
5. `/reload` writes the reports. Existing `/gnmapperf status` reports construction; new visual probes save independently under `GatherNextResourceMapLabDB.visualProbes` (last ten).

The probe records map-visible frame intervals, recent frame p95 (last 256 frames), longest interval, counts over 33/50 ms, and measured proximity slices. Whole-client work, camera movement and other addons contribute to frame intervals. This does not isolate GPU time or establish causation from one run. Compare repeated matched runs and your input/frame experience. Both modes retain loaded art textures/regions, so this is not a native memory comparison.

## Work bounds and limits

Five reusable 32x32 RGBA TGA assets total 20,570 bytes on disk. Each decorated badge uses one rim and one mask; dots reuse their existing texture region. Regions are created once and pooled with pins. One shared proximity driver samples at most every 50 ms while the overview is visible; each scan handles at most 64 summaries with a soft 0.75 ms stop. A stationary settled pointer performs no per-pin scans/writes. The lightweight cursor sampler remains while shown; hiding/clearing detaches it. Reduced motion snaps proximity rather than easing.

Data and frame construction still use the original cooperative driver. The art probe uses a bounded second report list and does not replace saved build reports. `/gnmap art classic|styled` is session-only; reload defaults to styled.

Offline checks and simulator images cannot certify actual client frame delivery, fonts, masking or Questie coexistence. Native verification is pending. The simulator uses a capture-only MapCanvas fixture, with known unrelated Blizzard errors; it does not replace native map lifecycle testing.

## Settled layout check (0.5.1)

After new groups finish their fade, one bounded pass checks the combined badge/count footprint. Newer conflicting badges yield first; clear badges stay put. Candidates stay near their original cell, inside the map and off their own exact nodes. Trails follow the moved badge; node coordinates/group membership do not change. A crowded group with no safe candidate stays put and is counted as unresolved. Cached reopen does not repeat a completed pass. Restored right-click-hidden badges also request a pass after relocation.

Group hover now reveals nodes without a tooltip covering them. Names and gesture hints remain in the resource drawer. The build recorder adds a `layout` stage and `layoutMoved` / `layoutUnresolved` counts. Native fit/performance verification remains pending.

## Local inspection clarity (0.5.2)

Hovering a group fades nearby badges and counts to 14% opacity inside 96 screen pixels, blending back to normal by 128 pixels. Exact nodes remain readable. The hovered badge stays clear, including when other groups of the same resource are nearby. Clicking a group retains this local quiet area around the clicked badge while resource-wide location focus is active. Hovering another group temporarily takes priority. Leaving hover or clearing focus restores normal proximity styling. Faded badges remain clickable. The existing bounded fade driver handles the transition; no new art, node frames or data loads are added. Classic comparison mode retains its previous appearance.
