# Field Guide 0.3.20-dev · Seeker

For missing route marks, leave the map open during a running path and use `/gnstyle kitstats`. The two Route lines show the viewed zone, planned zone, and the marker layer level or reason it is hidden.

**Route marks** on the world map (M) and zone map (Shift+M) follow Gathering and Mixed Pathseeker routes in the matching zone. Brass marks the current stop and silver marks up to two more. Short arrows show the next heading where space allows. Each trail shows five dots or clears entirely. The marks let clicks through and disappear during Planning, inspection and pause. Sites are recorded locations and may be empty.

**Seeker → Behaviour** sets how you travel. Pathseeker is the default in this lab. For **Next nearest**, choose **Whole zone** or **Posts only** and apply. Choose **Start nearest** to follow your nearest ready target without building a route. Posts only uses awake posts, even if you start outside them. Whole zone includes selected targets beyond your posts.

**Check distance** starts at 20 yards and adjusts from 5 to 200 yards. **Revisit delay** starts at ten minutes and adjusts from 30 seconds to 30 minutes. Dragging previews a change. Apply updates the running or paused session. The check takes effect on the next position update after guidance is running.

Right-click the compass for the mode selector. Open **Behaviour** there to keep your proposed choices. Cancel discards them. Switching mode or search area during a session requires **Stop & apply** and keeps your goals. Start again when ready. Applied settings survive Stop until you reload the UI or log out.

**Minimap clockwork** appears on Gathering and Mixed Pathseeker routes. Brass arcs mark the next planned gathering location. The short silver hand points in from your side. The long gold hand shows the direction to the following eligible stop. Hands shorten or hide near the rim or player arrow. The marker clears when you check the site and moves on when the next one is in view. The game’s tracking dot and elevation indicators are independent. A planned location may be empty.

**Creature targets** appear when you hover a Planning group with selected creature sources. Move onto the panel to inspect up to three portraits, or choose **+N** to browse the named list. A number stands in for a missing portrait. Clicking the map icon still controls focus.

**Whilst you're here** shows a local creature and its collection method on arrival. Click the portrait to advance or use the arrows. Use the material header arrow to change materials. Multiple creatures repeat every six seconds within the displayed material. Hovering pauses rotation. Browsing leaves your targets and route unchanged.

Planning uses the same material icons and location counts as **See locations**. Hover to inspect a group. Click to hold focus and click again to restore all groups. While placing or moving a post, clicks pass through the icons.

**Build preview** narrows the display to selected sites within awake posts. Lines join consecutive gathering stops within each run and shading marks creature areas. Gaps between runs stay open. Editing a post restores the zone view until you rebuild. Map filters change visibility only. With the map open, **/gnstyle kitstats** reports visible marks and the drawing layer.

Choose a zone and materials in Seeker, review Targets and open Planning. With at least one awake post, use **Build preview** and then **Start seeking** in the planned zone. Changing a post or target requires a fresh preview. The compass follows the plan that was started. Stop it before launching another.

* Gathering follows the silver entry crescent, then the gold run crescent in Pathseeker. The centre points to the next site in either mode. Reaching your check distance checks the site. Completing a circuit leaves material goals open.
* Mixed can warn you about a creature area on this run or the next. Within 150 yards, the bronze chevron points towards the area. The ring fills as you approach. Within 40 yards it closes and **Whilst you're here** shows the targets. If you're already inside, the targets appear directly. The ring fades when you move more than 75 yards away. The centre and crescent stay on gathering.
* Kill & Collect uses only the bronze cue. Choose **Next group** or **Previous group** to change groups. The addon never infers depletion.

Hover over the compass for one second to reveal the controls. Right-click opens session controls. Left-click skips a gathering site. Ctrl-click opens Finder and Ctrl-right-click opens Seeker. Shift-drag the centre to move the compass for this session. Pause holds your position in the plan. Stop dismisses guidance. At circuit completion use the session menu to dismiss the compass or return to planning.

Checked and skipped gathering sites use your chosen revisit delay, including after Stop. If no sites are ready, try again later. Positions are recorded locations. Guidance uses straight-line bearings and cannot check terrain or the presence of a live spawn.

---

