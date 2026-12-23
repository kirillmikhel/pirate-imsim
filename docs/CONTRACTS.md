# Under Dark Sail: production contracts

A pirate immersive sim prototype in Godot 4.7.2, GDScript, Compatibility renderer. Must also run in a web export (no threads, no compute, no SDFGI/volumetric fog, no C#). The approved design is `docs/design.md`; read it first. This file says how the modules fit together. **Where the two differ on gameplay, the design wins.**

## The slice: one night, one situation
Dusk (20:30) to dawn (05:30), about 21 real minutes. The player starts on their sloop with four crew, within sight of a navy prison ship at anchor. Free the prisoner any way you like, get away, reach the free port harbour. The guard frigate hunts whoever its lookout sees. The two halves are one continuous simulation with no loading, no scripted triggers and no "mission failed". All six islands exist as places; the silver ship is a lit silhouette under the main fort (robbing it is out of scope, but the prisoner knows something about it).

Routes that must all work: (1) row/swim to the anchor cable hole; (2) side ladder; (3) open gunport on the dark port side; (4) stern windows; and three ways into the cell: from the cable store, down from the gun room, through the powder store. Also: come alongside under a false navy flag with a transfer order; rum for the watch; crew creates a distraction; cut the cable and let her drift on the reef; fight; burn or blow her up. Chase answers: dump cargo and cross the reef, sail close to the wind, go dark and turn, lit decoy boat, let them board.

## Rules for code
1. **Seven laws** in design.md. In particular nothing may test "is this the player" to decide an effect. Perception, fire, noise and damage treat everyone alike.
2. **Do not reference other modules' internals.** Use only what this file lists. If you need more, add it to your own module and document it here in your section.
3. **Moving decks.** Everyone aboard is a CHILD of the Ship node. Compute positions on ships in ship-local space (`ship.to_local/to_global`, `ship.mark(name)`, `ship.nav.path(local, local)`). Never cache world positions of things on ships.
4. Forward is -Z for ships and people. Metres, seconds. Layout numbers live in `ship/layouts/layouts.gd` and are shared truth: collision, rooms, sound and navigation all come from them. If you must change them, keep `tests/core_deck.gd` green.
5. Physics tick order: Sea -100, Ship -50, people 0, camera +50. Gameplay goes in `_physics_process`.
6. Collision layers (bit values): world 1, ship 2, people 4, props 8. Raycasts for sight use mask 1|2 (props low enough to see over do not block).
7. Performance target: 60 fps on a normal laptop's integrated GPU in a browser. Few real lights (at most about 8 OmniLights near the camera, no shadows except the moon and at most one lamp), merge meshes, MultiMesh for repeats, avoid per-frame group scans over many nodes (stagger them).
8. Style of code: typed GDScript, small files, short comments that say why. No dead code.

## Autoloads (core/, owned by the producer)
`Sea` wind, `height(x,z)`, `normal`, `depth`, `terrain` callable. `Sim` clock (`hour`, `night_hours()`), `make_noise(pos, kind, source, scale)`, signal `noise`, `hearing(ev, ear, ear_ship)`, `light_at(pos)`, `file_report`. `Stim` `emit(kind, pos, radius, amount, source)`, `explode(pos, power, source)`. `Game` shared refs, `say(who, speaker, text, kind)`, signals `subtitle hint goal_changed fx ended`, input actions. `Sfx` `play(name, pos, volume, pitch)`. `Probe` test driver. You may fix bugs in core, but announce API changes in this file.

Core classes: `Ship`, `ShipLayout`, `Layouts`, `NavGrid`, `Person`, `Awareness`, `Reactive`.

### Groups and duck-typed interfaces
- **"interactable"**: Node3D with `interact_prompt(who: Person) -> String` ("" = not available now), `interact(who: Person)`, optional `interact_time() -> float` (hold E), `interact_range() -> float` (default 1.7), `interact_noise`. The captain picks the best one in view; NPCs may call `interact` too.
- **"reactive"**: `receive_stim(kind, amount, from, source)`. `Reactive` is the ready-made component.
- **"lamp"**: Node3D with `lit: bool`, `reach: float`, `set_lit(b: bool)`. Class `Lamp` in `ship/lamp.gd` (SHIPS-SIM) is the ready-made one, with light and flame, and is itself interactable (douse/light) and breakable.
- **"visible_thing"**: anything unusual a person may notice: `oddity() -> Dictionary` `{what: String, weight: 0..1}` or `{}`. Examples: a body, an open cage, a cut bell rope, a hook on the rail, fire.
- **"loose"**: things that can be picked up: `take(who)`, `item_id: String`.

### Items and knowledge
`Captain.items: Dictionary` name -> count. Ids: `lantern, hook, powder, whistle, pistol, shot, cutlass, rum, iron_keys, signal_book, navy_coat, transfer_order, planks`. `Captain.knows: Dictionary` name -> true. Ids: `signal_tonight, watch_change, silver_secret, channel_chart`. NPCs carry `items` too (guard may hold keys).

## Modules, files and public surface
Each module owns its folder. Main scene is `main.tscn` -> `mission/night.gd`.

### WORLD `world/`
`World.new()` added to the scene is enough; it is then `World.it`. It brings its own moon light, environment, sky, sea and collision (layer 1): **do not add another DirectionalLight or WorldEnvironment.** It works headless too.
- Consts: `PLACES` (sea points; added `free_port_berth`, `cove_west`, `cove_east`, `channel`), `ASHORE` (points on land with ground height: `quay`, `quay_ladder`, `tavern_door`, `navy_jetty`, `navy_parade`), `REEF_NORTH`, `REEF_SOUTH`. The free port quay runs along z 292..362 with its face at x = -668, top 1.4 m; lie at `free_port_berth` heading north or south to be alongside.
- Sets `Sea.terrain`; drives `Sim.ambient_light` (about 0.34 at dusk, 0.16 moonlit, 0.10 with the moon behind cloud, less in the shadow of cliffs) and `Sim.fog`.
- `contrast(viewer, target) -> 0..1`, `fog_at(pos) -> 0..1`, `fog_range(pos) -> metres a ship can be made out`, `in_land_shadow(pos) -> bool`, `land_height(x, z)`. contrast costs about 15 us: stagger it.
- `weather.shift(dir, speed, in_seconds)` starts an announced wind change (signal, cloud bank on the horizon it comes from, patches on the water). `weather.auto = false` stops the random ones. `weather.warning` = seconds left.
- Below deck (captain or free camera indoors) the ambient light rises a little and the unshadowed dusk light goes out, so lamps must carry the rooms.
- `sky.moon_dir` points at the moon, `sky.moon_visible` 0.38..1.
- `World.halo(strength) -> MeshInstance3D`: glow for a flame, add it under any lamp; visible from any distance. Hide it when the lamp goes out.
- `set_hull_masks(ships)` runs by itself every frame from `Ship.all` (nearest six): water is cut inside `layout.half_beam` until the rail (`wall_top`) is under water. Foam and wakes come from `speed` and `yaw_rate`. Lit outdoor nodes in group "lamp" mirror in the sea by themselves (nearest ten).
- Colour: the Compatibility renderer shades in display colour. In shaders do NOT convert vertex or uniform colours to linear.
- Terrain, towns, trees and noise are baked into `world/baked/world_data.res`. To change them edit `world/bake/` and run `tools/bake_world.sh`.
- Probes: `world_data.gd` (depths, rules), `world_waves.gd --shots` (CPU and GPU waves agree within 6 cm), `world_look.gd --shots` (`SHOTS=start,quay` picks views), `world_wake.gd --shots`.

### SHIPS-SIM `ship/` (except `ship/model/`)
Handling numbers per hull are in `ship/hulls.gd`. Everything below works for every vessel and for whoever is at the post.
**Orders, not commands.** `Ship.rudder, sail_set, sail_trim, anchor_down` are orders when written and the real state when read. The wheel turns, sails go up and the anchor comes home only as fast as hands allow: `anchor_down = true` bites at once, `false` starts weighing (sloop 8 s, frigate about 70, fewer hands take longer; `weighing`, `weigh_progress`). `sail_order`, `rudder_order` read back the order.
- **Hands**: `crew_jobs[job] = person`, better `man(job, who)` / `relieve(job, who)`. `hands_ok(job)` 0, 1, or 1.3 for the right `crew_id`; the person must be able, near the mark, and not too drunk. Helm unmanned: rudder centres and she rounds up. Sails unmanned: the helmsman does it at a third of the pace. `muster(jobs)` sends the nearest able idle Npcs of the ship's side to the posts (call it now and then, it re-sends whoever wandered off). `crew_factor()` hands aboard against hands needed; caps how much sail can be carried. `free_hands()`. A ship that never had a crew behaves as fully manned (`assume_hands`), for tests.
- **Load**: `load_cargo(tons)`, `stow(kind, tons)`, `unload()`, `jettison(n)`, `cargo: Array` of `{kind, tons, floats}`, `load_state()` light / laden / overloaded, `draft()`. One 2.5 t piece still crosses the reef, two do not. Aground: `aground`, `kedge()`, signals `grounded`, `refloated`. The anchor station offers it.
- **Contact**: under 1 m/s hulls lie together by themselves (`alongside: Ship`) until one makes sail. `grapple(ship)`, `grappled`, `cast_off()`. `ShipCaptain.cross(person, ship)` swings anybody over.
- **Damage**: `breach(pos, size)`, `holes` (`room, patched, flowing` ...), `patch(hole)`, `worst_hole()`, `planks`, `flood` room -> 0..1, `room_water_y(room)` **ship-local** height (room floor when dry), `waterline()` ship-local sea level, `sail_damage, mast_ok, rudder_ok, rudder_jury`, `sinking`, `gone`; signals `struck(what)`, `sunk`. Fire burns the ship herself (`ShipTimbers`): timber that burns out opens the hull.
- **Guns**: `fire_gun("p" | "s" | "chaser" | mark, world_pos)`, `guns[mark] = {loaded, t}`, `powder` (sloop 6), signal `gun_fired(mark)`. `Cannonball.launch(ship, pos, velocity)`.
- `cut_cable()`, `drop_second_anchor()`, `set_flag(f)`, `manoeuvre_state()` with `wind_angle, wind_side, speed, trim, best_trim, sail, sail_order, rudder, heel, leeway, depth, draft, load_state, luffing, in_irons, no_go, aground, anchor, weighing (0..1 or -1), flood, powder, planks`.
- **`ShipStation`**: made by every Ship at helm, sails, guns, chaser, pump, anchor (or winch), lookout, chart, cargo_*; node name `Station_<mark>`. `interact(who)` mans the job and calls `who.take_station(station)`; `control(input, delta)` as in the CAPTAIN section (`aim` is a direction; what it points at is what the gun is laid on); `station_left(who)` gives the post back to whoever was relieved. Anchor and cargo act at once and are not held. Do not add a second raise-anchor point at a winch.
- **`Rowboat`** (extends Ship): `Rowboat.create(parent, at, heading)`, `row(pull, steer)` each tick, `tow_behind(ship)`, `moor(ship)`, `haul_alongside(ship)`, `cast_off_line()`, `set_adrift(push)`, `towed_by, moored_to, is_empty()`. Carries an unlit `Lamp` and a rope to interact with.
- **`Lamp`**: `lit, reach, set_lit(b), broken, smash()`, `Lamp.make(parent, local_pos, reach, lit)`. Real light only near the camera, visible glow from afar. Broken while lit, its oil burns.
- **`ShipPilot`** (for any helmsman, also crew): `ShipPilot.new(ship)`, `steer_to(world_pos, delta, sail) -> distance left`, `hold(yaw, sail)`, `heave_to()`, `knows_reefs`. Tacks legally, plans round charted shallows, dodges what it sees.
- **`ShipCaptain`** (child of a Ship): `awareness`, `state` (`watch, weigh, chase, search, investigate, salvage, board, home`), `quarry`, `watching`, `sightings`, `home`, `home_name`, `patience`, `greed`, `knows_reefs`, `stationary` (a guard ship that never sails), `expected[ship] = night_hours` (from then on that ship of ours may be under way). `raise_alarm(pos, traits)`, `stand_down()`. Signals `level_changed(level, before)`, `spyglass(ship or null)`, `challenge(ship, text)`, `guns_warning(side, seconds)` (4 s before every volley; also `Game.fx("linstock")`), `boarding(ship, party)`, `lost(ship)`, `aground_by_mistake`, `gave_up(traits)`, `state_changed`. Answer with `hail("signal_tonight" | "navy" | "merchant" | "bluff", ship) -> bool` while `can_be_hailed`. A story without the signal holds once, about 75 s, only with lamps lit and nothing contradicting it. An Npc may define `board(ship)`; otherwise the party swings over by itself.
- How the frigate reads a stranger: lit and lying still = nothing; under way or dark = curious; both = she comes; after an alarm everything counts one step more. At anchor her guns are housed: no shot for 60 s after the first alarm, anchor up after about 70 s. The prison ship's "all well" lamp calls her off only before she has sailed.
- `FloatingCargo` (group `floating_cargo`). Extra `Game.fx` kind: `linstock`.
- Probes: `tools/play.sh tests/shipsim_{sail,hull,chase}.gd tests/shipsim_sea.tscn` (empty sea), `CASE=reef` picks one chase; `tests/shipsim_night.gd` runs in the real night. `tests/night_chase.gd` plays the whole chase there: `CASE=run|reef|wind|dark|decoy|cable|still`, `SEED=n`, give it `T=500`.

### SHIP-ART `ship/model/`, `assets/`
`ShipModel` (Node3D child "Model" of Ship): `static func create(ship: Ship) -> ShipModel`, call it once after the ship is in the tree. Reads the ship every frame (`rudder, sail_set, sail_trim, flag, anchor_down, ship_name, sail_damage, room_water_y(room)`), never writes to it. `ShipModel` draws masts, yards, sails, **the wheel, all cannons (sloop: `model.guns[mark]` is a Node3D you may move for recoil, `model.muzzle(mark)` is the world position to fire from), the anchor cable, the flag and the stern windows**. Do not place those again.
- `set_cutaway(room: String, camera_pos: Vector3)`: call EVERY frame while the captain is aboard, with `ship.room_at(captain)`; "" or a deck name means open air. It removes what stands between lens and captain and opens the room like a doll's house if the camera is outside it. It switches itself off 0.3 s after the last call. Best camera below deck: 2.2 to 2.6 m behind, lens 1.75 to 2.0 m above the floor (beams start at 2.3 m), fov about 70. It may pass through walls and ceilings, the cutaway handles that.
- `set_windows_lit(b)` stern lights, `show_cable(b)`, `set_room_water(room, local_y)`.
- The sea must not be drawn inside a hull: rooms lie below the waterline. The ocean shader should discard where the point is inside a ship outline (`ShipLayout.half_beam(z)`).

`Props.make(name: String) -> Node3D` for: `barrel, rum_barrel, keg, crate, chest, coil, stove, hammock, desk, bed, table, bench, bell, winch, cannon, swivel, lantern, ladder, cage_wall, cage_door, door, iron_door, hatch_cover, keys, signal_book, navy_coat, bottle, hook, cutlass, pistol, planks, bucket, pump, wheel, compass, chart_table, rowboat_oars, signal_lamp, flag, transfer_order, powder, whistle, spyglass`. Origin on the floor, facing -Z. Exceptions:
- `door`, `iron_door`, `cage_door`: origin at the hinge on the floor, leaf runs toward +X, turn around Y. Sized versions: `Props.door(w, h)`, `iron_door(w, h)`, `cage_door(w)`, `cage_wall(w)` (runs from the origin along +X, 2.6 m high).
- `hatch_cover`: hinge along Z at the origin, leaf toward +X, turn around Z. `Props.hatch_cover(Vector2(size_x, size_z))` for other holes. Origin at the middle of the hinged edge.
- Held things (`hook, cutlass, pistol`): origin at the grip, pointing -Z. `lantern` stands on its base; its ring is 0.5 m up. `hammock`: origin where the sleeper lies, slung along Z.
- Moving parts are named children: `Spin` (wheel, winch), `Bell` and `Rope` (bell; hide Rope when cut), `Handle` (pump), `Glow` (lantern, signal_lamp, stove): `Props.set_glow(node, on)`. `Props.set_flag(flag_node, "navy")`, `Props.flag(design, size, streaming)`.
`Props.draw(kit, name)` merges a prop into another mesh. `Props.material()` is the shared material. After changing `layouts.gd` run `tools/bake_ships.sh` (without it ships are rebuilt at load: correct, slower, plainer shading).

### CHARACTERS `people/model/`
`PersonModel` (Node3D child of Person at the zero transform: feet at the origin, facing -Z). The owner calls `update_motion` every physics tick; the model thins its own work when far or hidden. It never moves the Person.
- `static func create(outfit: String, seed := 0) -> PersonModel`. Outfits `captain, pirate, pilot, gunner, carpenter, lookout, navy, marine, officer, navy_captain, cook, prisoner`. The seed picks face, skin, hair and small colour changes.
- `set_outfit(o)`: changes clothes, keeps face and hair (disguise).
- `update_motion(p: Person, delta)`: reads speed (real `velocity`, so no walking against walls), `sneaking, swimming, climbing, drunk, fear, weapon_out, carrying, carried_by, dead, unconscious, asleep, bound, wet, bloody` and picks the animation.
- With `weapon_out`, `set_pose("guard")` (or `parry`) is the blade raised to block; without a weapon `guard` stands at ease.
- `set_pose(name)`: a job or resting pose for the whole body, "" to end it: `helm, haul, pump, row, spyglass, lean_rail, sit, cower, work, warm_hands, guard, aim, sleep, listen`. Walking faster than a shuffle overrides it, so no need to clear it before moving. Also `stir`. In `helm` the hands follow the ship's rudder; the wheel hub must be at (0, 1.12, -0.58) from the person. `spyglass` and `work` bring their own small tool when the right hand is empty.
- `play(name)` one-shots, usable while walking: `attack, attack2, block, shoot, reload, throw, interact, takedown, taken, hit, wave, whistle, drink, salute, row, point, shout, pickup`. `one_shot_length(name) -> float`, signal `struck(name)` at the moment of contact (blade lands, shot fires, thing leaves the hand).
- `hold(prop: Node3D, hand := "R")` (null = empty hand; frees the previous prop). Held things: origin at the grip, blade/barrel along -Z, up +Y. A lantern hangs from its origin, held up while `lit`, down by the leg when dark. Things from `Props.make` need no adjusting. `hand_node(hand)`, `held(hand)`, `hold(prop, "both")` carries before the chest.
- `PersonModel.warm_up()` bakes all motion (about 60 ms); call it while loading. Beyond 7 m a far mesh with a third of the triangles takes over.
- `head_position()`, `look_at_point(world_pos)` (`Vector3.INF` = stop), `set_wet(0..1)`, `set_bloody(0..1)` (both also follow the Person), `set_ghost(on)`: frozen pale outline for a last known place; `copy_pose(other)` copies another model's exact pose first.
- **Lying people**: asleep: lie on their back AT the origin height, hips at the origin, feet toward -Z, so put the Person at the hammock mark. Dead/unconscious: collapse and lie around the origin on the floor. **Carried**: give the carried Person the same transform as the carrier; the pose itself lies over the right shoulder. Seats (`sit, row`): origin on the floor, seat 0.45 m high, hips above the origin.

### CAPTAIN `people/captain/`
`Captain` (movement, climbing, swimming, interaction, tools, fighting, carrying, disguise) and `CaptainCamera` (made by the captain, `Game.captain.cam`).
- **State**: `at_station: String`, `items`, `knows`, `tool` (one of `Captain.TOOLS`: `lantern, hook, powder, cutlass, pistol, rum`, or `none`), `focus: Node3D`, `focus_text`, `hold_progress` 0..1, `visibility` 0..1, `noise_level` 0..1, `reload_progress` 0..1 (1 = loaded), `powder_charges` (= `items.powder`, starts at 3), `breath` 0..1, `poise` 0..1 (guard left when blocking), `beaten_down: bool`.
- **Calls**: `take_station(s)`, `leave_station()`, `give(item, n := 1)`, `spend(item, n := 1) -> bool`, `climb(ship, points)`, `climb_route(route)`, `peek(ship, local_eye, local_dir)` first-person look through a keyhole or gap (any movement ends it), `carry(person)`, `put_down()`, `put_on(clothes)`, `watched_by() -> Person` (who can see the captain now, or null), `revive(health)` after `beaten`, `sees(person) -> bool`.
- **Signals**: `beaten(by)`, `surrendered(to)`, `heard(ev, strength)` (ev as in `Sim.noise`; only noises whose source is out of sight), `tool_changed(tool)`, `item_changed(item, count)`, `whistled(loud)`, `coat_changed(clothes)`.
- **Keys**: E act (hold), G put down the body / let go, 1-6 and wheel choose a tool (same number again = empty hands), LMB use, RMB aim / block / second use, F lantern shutter, V tap = soft whistle (12 m, lures one), hold = loud call (35 m, crew), Z spyglass (wheel zooms), X hold = change coat (new action `coat`).
- **Stations**: `who.take_station(s)`; `s` is a Node3D with `station_name: String` (or `job`), its position is where the captain stands, optional `control(input: Dictionary, delta)`, `station_left(who)`. `input`: `{steer: -1..1, sail: -1..1, trim: -1..1, fire: bool, aim: Vector3 world direction, turn: -1..1, row: -1..1, action: bool}`. `steer, turn` = A/D, `sail, row` = W/S, `trim` = R/T, `fire` = LMB just pressed.
- **Captain-only-sees**: people out of the captain's sight are hidden by setting `layers = 0` on their meshes (lights stay). Do not use `layers` of person meshes for anything else. `faction == "crew"` is always shown.
- **`ClimbRoute`** (`people/captain/climb_route.gd`, for everybody): `ClimbRoute.make(ship, points, prompt, needs_hook := false)`. Points run from outside to inside, for the feet, ship-local; layout marks can be passed as they are, the step over the rail or sill is added. NPCs just call `route.interact(npc)`; signal `finished(who, at_end)`.
- **`HidingPlace`**: `HidingPlace.make(ship, local_pos, prompt)`: a locker or a tarpaulin that swallows a body, or hides the captain (`exposure() == 0`).
- **Interactables** may also have `interact_at(who) -> Vector3` when the thing to look at is not the node origin.

**Added to `Person`, for everyone**: `exposure() -> float` 0..1, how easy they are to see now (light, posture, movement): guards' senses should use it. `strike(amount, by) -> String` every hand-to-hand blow: returns `hit, blocked` (`blocking`, front only) or `parried` (captain; the attacker is `staggered`). `shove(dir, power, by)` (goes over a nearby rail). `staggered`, `dazzled` (seconds blind: senses should see nothing while > 0), `dive` 0..1 when swimming.
Optional methods the captain calls on a Person when present: `offer(item, who) -> bool` (rum or a paper held out to them), `on_grabbed(who)` / `on_released(who)` (takedown started / broken off).

### PEOPLE `people/npc/`, `people/crew/`
`Npc.make(role, ship, mark, name) -> Npc` adds a person to a ship (`mark`: mark name or ship-local Vector3). Roles: `guard, marine, officer, captain, cook, sailor, sleeper, prisoner, crew`. Sets clothes, faction and model. Fields: `home: Ship`, `post`, `items`, `knows`, `awareness`, `believes` (who it thinks you are), `sober` (0..1), `alarm_known` (this person knows something is wrong), `mode` (what it is doing now), `surrendered`.
- `routine: Array` of `{from, to (night_hours), at: mark name or Vector3, do: "stand|patrol|sleep|cook|sit|work|man", points: [marks or Vector3], job: "helm"}`. The first entry whose time fits wins; none = stand at `post`.
- `order_to(local_pos, then := "stand")`, `go_to(local_pos) -> bool`, `stay_put()`, `follow(person)`, `climb(ship, points)`, `learn(news: Dictionary, by: Person)` (tell it something), `speak(line_key)`, `say(text, kind := "voice", meaning := "")`.
- **Challenge**: `challenge(target)`; signal `challenged(npc, options: Array[{id, text}])` on the Npc and `Game.challenge(npc, target, options)`; reply with `npc.answer(id)`, ends with `Game.challenge_over(npc, accepted)`. About 9 s to answer; walking off counts as an answer.
- **Fighting**: blows go through `Person.strike` (see CAPTAIN), which respects `blocking` (front only). `Npc.wind_up: float` 0..1 while a blow or shot is coming.
- **Oddities** that people have words for (`oddity().what` containing): `body, cage, hook, rope, fire, door, hat, boat, blood, rum, planks`. Anything else is described with your own `what` text.
- `offer(item, who) -> bool`: `rum`, `transfer_order`. `on_grabbed/on_released`. **Rum**: any node in group `rum` or a loose item with `item_id == "rum"` within sight tempts sailors. **Bell**: three strokes within six seconds is an alarm, one or two are a puzzle. A bell nobody is near frightens people.
- `Senses.sees(viewer, target)`, `Senses.visibility(viewer, target)`.
- `Prisoner` (`people/npc/prisoner.gd`, extends Npc): `freed, calm, following, told_secret`, `interact` = follow, wait, hush. MISSION sets `freed` when the cage opens.
- `Crew` (`people/crew/crew.gd`): `Crew.make(crew_id, ship)`; `crew_id`, `trust` 0..1, `skill`, `duty`. `Crew.NAMES` holds placeholder names. `Orders.give(order, who := "all", from: Person = Game.captain, target = null) -> bool` (false = nobody could hear or see it): `make_sail, shorten_sail, weigh_anchor, drop_anchor, douse_lights, light_lamps, fire_guns, hold_fire, patch, dump_cargo, board, follow, stay, to_stations, at_ease, steer` (target: world position), `standing_hide, standing_follow, standing_signal, standing_distract, signal` (the agreed signal). `Orders.LIST` has labels for the order wheel. `Orders.standing` is the current standing order. Orders are sound (voice, shout, whistle) or lantern light, so others notice them.

### MISSION `mission/`
`Night` (main scene, `Game.world`) builds everything: world, ships with models, lamps, people, props, HUD. `ships: Dictionary` (`sloop, prison, frigate, rowboat, shore_boat`), `crew: Dictionary` (crew_id -> person), `prisoner`, `things: Dictionary` (name -> mission object, for probes). Missing modules are skipped, not fatal (`Kit.cls(name)`).
- All mission objects extend `Thing` (`mission/thing.gd`): the interactable interface with ship-local placement. Everything works for any `Person`.
- Lamplight stops at decks and bulkheads (`Ship.light_path`): `Sim.light_at` only counts a lamp in the same room, under the open sky, or through one open door or hatch.
- Crouching at a locked door works the lock quietly and very slowly (not the cage); standing forces it, fast and loud. A guard blinded by an opened lantern can be taken down from any side. A boat tied up near a side ladder lies at its foot. `night_heist.gd` plays the whole job: `ROUTE=cable|ladder|gunport|stern HOUR=2.3 tools/play.sh tests/night_heist.gd`.
- `Door` (doors, hatches, cage door): `portal, locked, key_item, open, iron`, `set_open(b)`, `can_pass(who)`. Updates `ship.set_portal`. **NPCs need no door code**: a Door opens by itself for an able Npc that walks (`wish`) at it and may pass, and closes behind them. Locked: key, powder (FORCE), or slow noisy forcing (hold E; carpenter is faster).
- `ClimbRoute`: use the CAPTAIN module's class (see there). (Old note:) Calls `who.climb(ship, points)` if the person has it (points are ship-local, in travel order), else carries the person along itself with `climbing = true`. `needs_hook` routes want item `hook`, unless you stand in a boat below.
- `Loose`: things to pick up (`take(who)`, `item_id`). Uses `who.give(item, n)` when present, else `who.items`.
- `Bell`: `interact` rings (noise "bell") while `has_rope`. `SignalLamps`: `send("well"|"alarm", who)` tells the frigate if it can see; an NPC's `interact` sends what the NPC believes.
- `Prisoner extends Npc`: `freed, calm, following, told_secret`.
- `Capture`: listens to `Captain.beaten` (falls back to `Person.downed`) and `Captain.surrendered`. Endings through `Game.ended(kind, facts)`; kinds `clean, known, hunted, alone, prisoner_dead, fort`. `Game.facts` keys: `prisoner_name, prisoner ("free"|"dead"|"fort"|"left"), seen_by (Array of {who, traits}), reports (Array), killed, stunned, spared, crew_state (id -> text), promises (id -> {promise, kept}), vessel, sloop, time, captures, alarm, secret (String), chased, hour_text, notes (Array of String)`.

### UI, SOUND, EFFECTS `ui/`, `audio/`, `fx/`, `core/sfx.gd`
**Sound.** `Sim.make_noise(pos, kind, source)` is already audible: `Sfx` listens to `Sim.noise` and plays the matching sound (footsteps by surface and wetness, a mumbled voice in the speaker's own pitch and mood, whistle, bell, shot, cannon near or far). **Do not call `Sfx.play` for the same event.** Use `Sfx` only for sounds nobody in the world reacts to.
- `Sfx.play(name, pos, volume := 1.0, pitch := 1.0)`, `Sfx.play_ui(name, volume := 1.0)`, `Sfx.loop(name, node, volume := 1.0, reach := 25.0)` a lasting sound that sticks to a Node3D (call again to change the volume, 0 = stop), `Sfx.has(name) -> bool`.
- **One-shots**: feet `step run sneak wet sand land thud climb`; wood `creak door door_close door_locked hatch unlock break chop hammer`; metal `bell clang keys coin winch`; hands `pickup throw rope hook_throw hook_catch drink pour pump`; fight `swing clash hit stab choke draw reload dry_fire fizz pistol musket cannon cannon_far ball_pass blast blast_far`; water `splash splash_small splash_big swim oar`; sails `sail_crack sail_drop`; people `whistle whistle_navy voice_calm voice_curious voice_angry voice_scared shout grunt whisper die snore laugh`; `gull`; interface `ui_tick ui_select ui_page ui_page_close ui_quill ui_stamp goal heartbeat notice_calm notice_curious notice_searching notice_hostile`.
- **Loops**: `sea_calm sea_rough lapping bow_wash wind_low rigging below_deck crowd fire flood sail_flap`. The beds, fire on any burning `Reactive`, flooding, luffing sails, gulls and the harbour crowd run by themselves.
- Music follows the worst suspicion near the captain by itself. All sound is synthesised by `audio/synth/*.py`.

**Effects.** `Game.fx.emit(kind, pos, power)` with `explosion splash sparks smoke blood splinters muzzle cannon dust bubbles drops lantern_flash`. Flames on burning `Reactive` nodes, lamp halos and bow spray appear by themselves. `Fx` is made by the HUD.

**Hud** (`Hud.new()`, one CanvasLayer, made by Night after the captain). Title and pause are skipped under a probe (`Hud.title()` shows it).
- Texts from others: `Game.say(...)` subtitles, `Game.hint.emit("Press [E] to climb")` keys in square brackets become key caps, each hint shows once; `Game.set_goal(...)`; `Game.ended.emit(kind, facts)` opens the ledger.
- Subtitles obey hearing: `Game.say` lines reach the player only as far as their `kind` carries through the walls between; half-heard lines lose words. Say lines louder (`shout`) or move the speaker if the player must get them.
- A challenge takes the keys 1 to 6 while it is up. A `ShipCaptain` hail (`challenge` signal, `hail(answer)`) is shown the same way.
- Reads if present: everything in CAPTAIN's state list, `Ship.manoeuvre_state()`, an `Awareness` in a property `awareness` on a non-Person child of a Ship (that is how it finds the frigate's `ShipCaptain`), `Orders.give`, `Orders.standing`.
- `Game.ui_open` is true while a menu, the chart or the order wheel is up: ignore player input then.

## Web build and performance
- `tools/export.sh [Web] [Windows] [Linux]` builds into `build/` and zips it. On itch.io upload `UnderDarkSail-web.zip` as HTML, no SharedArrayBuffer needed. The page is `web/shell.html`; the exported game starts in `boot.tscn` (loads piece by piece, then `main.tscn`). Probes start `main.tscn` directly.
- A release build says nothing about script errors: `--export-debug Web` prints them in the browser console. **F3** in the game shows what a frame costs, also in the console.
- `ui/quality.gd` lowers the render scale, then drops moon shadows, when frames stay under 42 per second. It owns `scaling_3d_scale`: do not set it elsewhere.
- In a browser sneak is C only (Ctrl+W closes the tab) and losing the mouse (Esc) opens the pause page.
- Budget: about 300 k triangles and 250 draw calls. `tests/look_night.gd --shots` prints both for eight views (`CENSUS=1` or `CENSUS=calls` lists the big spenders), `tests/perf_ticks.gd` the script time.
- `Lods.add(mesh)` in every bake (`tools/bake_lods.gd` for files baked without it). `Detail.until(node, metres)` hides small things from afar and knows about the spyglass; `Props` use it already. Far trees are `FarPlants`. In a closed hold (`World.NO_WINDOWS`) land and other ships are not drawn.

## Testing
- `tools/import.sh` after adding a `class_name` or an asset. `tools/play.sh tests/x.gd` runs headless faster than real time. `tools/play.sh tests/x.gd --shots` renders; `p.shot("name")` writes `shots/name.jpg`, which you must LOOK AT with the Read tool. `p.camera(from, to)` gives a free camera.
- A probe is `extends RefCounted` with `func run(p)`. See `tests/core_deck.gd`. Leave at least one probe per module named `tests/<module>_*.gd`.
- `tests/core_deck.gd` must stay green.
- `--shots` is slow software rendering on a shared 4-core machine: few frames, few shots, one run at a time.
