# Production plan
Goal: one night that plays from the first sail to the free port with no seams, and is fun.

Milestones
1. Foundation: walking on moving ships, rooms, sound, navigation. Done, tested in `tests/core_deck.gd`.
2. Modules built in parallel: WORLD, SHIPS-SIM, SHIP-ART, CHARACTERS, CAPTAIN, PEOPLE, MISSION, UI/SOUND/EFFECTS.
3. Integration: the whole night runs from start to ending.
4. Playtest passes: every route in and out is driven by a probe, then judged for feel, clarity, tension and looks. Fix, repeat.
5. Builds: web, Windows, macOS, Linux.

Fun checks (a build is not done until each is true)
- Sailing alone is pleasant for two minutes, and tacking away from the frigate feels clever.
- In the first minute the player knows what they want and sees at least three ways in.
- Being noticed always gives a readable warning and time to answer.
- A mistake leads to a new situation, not a reload.
- At least one thing happens per run that nobody scripted.
