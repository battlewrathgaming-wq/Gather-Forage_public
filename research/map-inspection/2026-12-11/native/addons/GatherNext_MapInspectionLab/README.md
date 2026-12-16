# Map Inspection Lab 0.1.7-dev

Planning can pass the hovered material group's creature sites to Field Guide for portrait tabs. Inspection keeps its existing focus behaviour.

Field Guide Planning reuses the location pins, material groups and focus controls. It owns a separate set of pins while the Field Kit is open. No inspection card opens during planning.

Field Guide can request recorded locations for seven sample materials across The Barrens and Durotar. Inspecting a material includes all recorded sources regardless of target ticks. The standalone launcher still uses Linen Cloth in The Barrens. Portraits are placeholders.

The source card's Wowhead control opens a copyable URL using `https://www.wowhead.com/forever/npc=ID` for creatures and `/forever/object=ID` for objects. Version 0.1.4 corrects the previous `/classic/` path; it leaves rendering, grouping and cache behaviour unchanged.

After updating, `/reload`, inspect a creature and open its Wowhead link. The URL should contain `/forever/npc=`. This addon does not open an external browser automatically.

Offline connected-flow checks pass. Native verification of this integrated build remains pending. No SavedVariables are used by this inspection addon.
