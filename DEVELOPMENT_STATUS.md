# RUNWILD Development Status

## Completed

- Godot 4.6.3 project inspected; Mobile renderer and Jolt retained.
- `game_info.json` scene catalog and a separately instanced environment scene named `City`.
- Responsive landscape UI with keyboard arrows and retained swipe input.
- Gameplay controller separated from `CityEnvironment` and `CityTrack` systems.
- Buffered jump, lane movement, slide, fair six-type obstacle patterns, moving traffic, coins, recycled road/scenery, and bounded active object counts.
- Imported city buildings, trees, streetlights, benches, asphalt road sections, and four traffic vehicle models, with recycled track placement.
- Synthesized UI, jump, slide, coin, and crash SFX with working volume and mute settings.
- Coin pickup feedback, score pulse, pause/restart/game-over flow, settings, characters, missions, tutorial, and local persistence.
- Three-way Market Mile, Rooftop Run, and Matatu Depot junctions with route-specific building variants and obstacle mixes.
- Imported pursuing matatu with heat feedback, near-miss combo rewards, and route/style scoring.
- Imported `assets/free_ukraine_cars.glb`; its road mesh now forms recycled track sections, and its four named vehicles supply moving traffic and parked cars.
- Imported `assets/lowpoly_city_street_pack_buildings_stylized.glb` and `assets/modular_buildings.glb` for gameplay architecture, trees, lamps, and benches.
- Replaced the primitive player visual with `assets/rigged guy2.glb`, fit to the runner's capsule, and connected its idle, jump, air, land, and slide animations.
- Added a repeatable headless smoke test at `tests/headless_smoke.gd`.

## Incomplete

- Pedestrian models and a run animation clip are not included in the supplied GLBs. Fully separate route geometry, more environments, authored audio, power-ups, shop, daily rewards, and Android export are future work.
- Visual playtesting on desktop/Android and real-device frame-rate profiling remain outstanding.

## QA performed

- `godot --headless --path . --editor --quit`: project scan and script registration completed. The editor printed a localhost listener error caused by the restricted environment; the project scan itself completed.
- `godot --headless --path . --quit-after 120`: booted without script/runtime errors.
- `godot --headless --path . --script res://tests/headless_smoke.gd`: passed (`RUNWILD_HEADLESS_SMOKE_OK`) with no leaked objects.
- The smoke test covers JSON scene catalog, scene loading/name, arrow mappings, settings/SFX volume, character browsing, generated obstacles/coins, traffic movement, road/scenery recycling, jump, slide, coin count, pause, restart, game over, persistence, and home return. It restores the pre-test save data.

## Recommended next milestone

Run the project in Godot's graphical editor at 16:9 and ultrawide landscape sizes, tune obstacle visibility and sound levels by feel, then profile on a budget Android device before adding authored art or additional environments.
