# RUNWILD — Chase the Unknown

RUNWILD is an original, landscape-first 3D endless runner prototype for Android and desktop. It uses procedural primitive geometry and Godot's Mobile renderer, with gameplay and visuals separated so placeholder models can be replaced later.

## Current build

- Splash, 3D home showcase, and a separately instanced `City` environment scene.
- Three-lane runner with buffered jumping, timed sliding, keyboard arrows, and mobile swipes.
- Recycled road, bounded city blocks, skyline landmark, moving roadside trees, parked cars, moving traffic, six readable obstacle types, and fair patterns that leave escape lanes.
- Distance, score, collectible coins, coin pickup effects, procedural UI/jump/slide/coin/crash sounds, pause, restart, and game over.
- Responsive landscape layouts, graphics/frame-rate controls, SFX volume and mute, characters, missions, tutorial, and persistent local saves.
- Repeatable three-way route junctions for Market Mile, Rooftop Run, and Matatu Depot, with route-specific building mixes and obstacle patterns.
- A pursuing matatu with a readable heat meter, near-miss combos, and style-score rewards for risky clean dodges and route choices.
- Imported repeating asphalt road sections and four detailed traffic/parked vehicle models from `assets/free_ukraine_cars.glb`.
- Authored low-poly buildings, trees, streetlights, and benches from the city asset packs used throughout the gameplay track.
- Eight additional building GLBs from `New models` now fill both the street-facing and second building rows, with a supplied rigged pedestrian model placed along the sidewalks.
- `grass1.glb`, `grass2.glb`, and `grass3.glb` fill roadside and empty second-row gaps with fitted grass patches; the dense original `grass1.glb` is preserved under `assets/source_models/` while the game uses a sampled copy.
- Rigged player character loaded from `assets/rigged guy2.glb`, using its imported push, jump, land, swim-slide, and roll animations.

## Scene catalog

The root `game_info.json` contains the available scenes:

```json
{"scenes": ["city"]}
```

`scenes/environment/city.tscn` is the current environment scene. Add future scene IDs to the JSON `scenes` array when those environments are created.

## Run and verify

Open the project in Godot 4.6 or later and run it. The boot scene is `scenes/boot/main.tscn`.

```sh
godot --headless --path . --quit-after 120
godot --headless --path . --script res://tests/headless_smoke.gd
```

The smoke script checks the scene catalog, arrow bindings, track recycling, moving traffic, jump/slide, coin collection, pause/restart, game over, and returning home.

## Controls

- Desktop: Left / A changes left; Right / D changes right; Up / W / Space jumps; Down / S slides; Escape pauses.
- Mobile: swipe left/right to change lanes, swipe up to jump, swipe down to slide. Touches handled by UI buttons do not become swipes.

## Architecture

- `scripts/gameplay/runwild.gd`: run state, screen flow, camera, HUD, scoring, mission updates, and saves.
- `scenes/environment/city.tscn` + `scripts/environment/city_environment.gd`: city home showcase and gameplay track lifecycle.
- `scripts/track/city_track.gd`: imported road/vehicle placement, scenery generation/recycling, obstacle patterns, traffic movement, collectibles, and collision signals.
- `scripts/player/runner.gd`: CharacterBody3D movement, collision, and replaceable visual hierarchy.
- `scripts/core/audio_manager.gd`: generated lightweight sound effects and volume/mute behavior.
- `scripts/core/save_data.gd`: persistent `user://runwild_save.json` save data.
- `project.godot`: landscape display, Mobile renderer, input actions, and Jolt physics settings.

## Extending content

- **Obstacle:** add a type in `CityTrack._spawn_obstacle()` and match its collision shape to its visual. Types 0–5 currently cover a low barrier, overhead barrier, lane block, crate, lateral moving hazard, and moving traffic car.
- **Track/environment:** create a new environment scene and track generator, then add its ID to `game_info.json` under `scenes`.
- **Mission:** add counters/rewards to the save `missions` dictionary, update them in `_finish_run()`, and guard claims with the `claimed` array.
- **Character:** add a palette and unlock rule in the character menu. Keep movement and collision independent of the visual hierarchy.
- **Models:** `assets/rigged guy2.glb` supplies the animated player model. `assets/free_ukraine_cars.glb` supplies the road and vehicles. The city packs and the additional architecture GLBs in `assets/` supply recycled street and skyline buildings; `assets/Rigged guy.glb` supplies sidewalk pedestrians. Keep models separate from gameplay/collision nodes.

## Known limitations

The game has not had a visual playtest on a desktop window or Android device. The route choices currently select building variants and obstacle mixes on the shared three-lane road; fully separate geometry paths are still future work. The supplied GLBs do not include pedestrian models or a run clip, and obstacle props still use prototype meshes. It has no authored music, power-ups, or Android export preset. The sound effects are generated tones.
# Runner1
# Runner1
# Runner1
# Runner1
