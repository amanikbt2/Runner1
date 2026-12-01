extends Node3D
class_name CityTrack

signal obstacle_hit(body: Node3D)
signal plane_ride_started(body: Node3D, plane: Node3D)
signal coin_collected(world_position: Vector3)
signal near_miss()
signal route_chosen(route_name: String, district_name: String)

const LANES: Array[float] = [-2.5, 0.0, 2.5]
const ROAD_LENGTH := 5000.0
const ROAD_SEGMENT_LENGTH := 52.0
const PATTERN_GAP := 26.0
const VEHICLE_SCENE = preload("res://assets/free_ukraine_cars.glb")
const OBSTACLE_SCENES: Array[PackedScene] = [
	preload("res://assets/obstacle1.glb"),
	preload("res://assets/obstacle2.glb"),
	preload("res://assets/obstacle3.glb"),
	preload("res://assets/obstacle4.glb"),
]
const CAR_NODE_NAMES: Array[String] = ["lada_samara_cars_cherry_003", "wolga_cars_blue_002", "Uaz_white_002", "marshrutka_yellow"]
const CITY_SCENE = preload("res://assets/lowpoly_city_street_pack_buildings_stylized.glb")
const MODULAR_BUILDING_SCENE = preload("res://assets/modular_buildings.glb")
const CITY_BUILDING_NODE_NAMES: Array[String] = ["Cube_045", "Cube_046", "Cube_047", "Cube", "Cube_027"]
const CITY_BUILDING_SCALES: Array[float] = [0.8, 0.55, 0.8, 0.42, 0.65]
const CITY_TREE_NODE_NAMES: Array[String] = ["Tree_6A_007", "Tree_6A_010"]
const CITY_LAMP_NODE_NAMES: Array[String] = ["Light_01_006", "Light_01_001"]
const CITY_BENCH_NODE_NAMES: Array[String] = ["banca_01_004", "banca_01_005"]
const CITY_PACK_UNIT_SCALE := 0.01
const IMPORTED_BUILDING_SCENES: Array[PackedScene] = [
	preload("res://assets/building_pack.glb"),
	preload("res://assets/municipal_building.glb"),
	preload("res://assets/full_gameready_city_buildings_hongkong.glb"),
	preload("res://assets/residential_complex_modern_apartment_building.glb"),
	preload("res://assets/modern_villa_apartment_house_home_building.glb"),
	preload("res://assets/game_ready_building_5.glb"),
	preload("res://assets/office_building_hallway.glb"),
	preload("res://assets/big_square_commercial_building.glb"),
]
const PEDESTRIAN_SCENE = preload("res://assets/Rigged guy.glb")
const FENCE_SCENE = preload("res://assets/fense1.glb")
const GRASS_SCENES: Array[PackedScene] = [
	preload("res://assets/grass1.glb"),
	preload("res://assets/grass2.glb"),
	preload("res://assets/grass3.glb"),
]
const PLANE_SCENE = preload("res://assets/plane.glb")

var road_floor: StaticBody3D
var horizon_city: Node3D
var scenery: Array[Node3D] = []
var obstacles: Array[Area3D] = []
var coins: Array[Area3D] = []
var sway_props: Array[Node3D] = []
var road_visuals: Array[Node3D] = []
var asset_template: Node3D
var car_sources: Array[Node3D] = []
var obstacle_asset_template: Node3D
var obstacle_sources: Array[Node3D] = []
var road_source: Node3D
var city_asset_template: Node3D
var modular_asset_template: Node3D
var city_building_sources: Array[Node3D] = []
var city_tree_sources: Array[Node3D] = []
var city_lamp_sources: Array[Node3D] = []
var city_bench_sources: Array[Node3D] = []
var modular_building_source: Node3D
var imported_asset_template: Node3D
var imported_building_sources: Array[Node3D] = []
var pedestrian_source: Node3D
var fence_source: Node3D
var plane_source: Node3D
var ground_cover_sources: Array[Node3D] = []
var traffic_car_serial := 0
var next_pattern_z := -204.0
var pattern_serial := 8
var route_gates: Array[Dictionary] = []
var next_route_z := -180.0
var district_name := "Old Town"

func build() -> void:
	_clear_run()
	_prepare_vehicle_assets()
	_prepare_obstacle_assets()
	_prepare_city_assets()
	_build_road()
	horizon_city = Node3D.new()
	horizon_city.name = "DistantSkyline"
	add_child(horizon_city)
	_build_horizon_city()
	for z in range(0, -448, -32):
		_spawn_city_block(float(z))
	for i in range(8):
		_spawn_pattern(-28.0 - float(i) * PATTERN_GAP, i)
	next_pattern_z = -28.0 - 8.0 * PATTERN_GAP
	pattern_serial = 8
	route_gates.clear()
	next_route_z = -180.0
	for gate_index in range(4):
		_spawn_route_gate(next_route_z - float(gate_index) * 220.0)
	next_route_z -= 4.0 * 220.0

func update_track(player_z: float, player_x: float, delta: float) -> void:
	if is_instance_valid(road_floor) and player_z < road_floor.position.z - 1200.0:
		road_floor.position.z -= 2500.0
	_update_road_visuals(player_z)
	if is_instance_valid(horizon_city):
		horizon_city.position.z = player_z - 160.0
	_update_city_blocks(player_z)
	_update_sway_props()
	if next_pattern_z > player_z - 140.0:
		_spawn_pattern(next_pattern_z, pattern_serial)
		next_pattern_z -= PATTERN_GAP
		pattern_serial += 1
	if next_route_z > player_z - 140.0:
		_spawn_route_gate(next_route_z)
		next_route_z -= 220.0
	_update_obstacles(player_z, player_x, delta)
	_update_coins(player_z, delta)
	_update_routes(player_z, player_x)

func _clear_run() -> void:
	for child in get_children():
		child.queue_free()
	scenery.clear()
	obstacles.clear()
	coins.clear()
	sway_props.clear()
	road_visuals.clear()
	car_sources.clear()
	obstacle_sources.clear()
	traffic_car_serial = 0
	asset_template = null
	obstacle_asset_template = null
	road_source = null
	city_asset_template = null
	modular_asset_template = null
	city_building_sources.clear()
	city_tree_sources.clear()
	city_lamp_sources.clear()
	city_bench_sources.clear()
	modular_building_source = null
	imported_building_sources.clear()
	pedestrian_source = null
	fence_source = null
	plane_source = null
	ground_cover_sources.clear()
	imported_asset_template = null
	route_gates.clear()
	road_floor = null
	horizon_city = null

func _build_road() -> void:
	road_floor = StaticBody3D.new()
	road_floor.name = "RecycledRoad"
	road_floor.position = Vector3(0.0, -0.15, -190.0)
	add_child(road_floor)
	var floor_shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(10.5, 0.3, ROAD_LENGTH)
	floor_shape.shape = box_shape
	road_floor.add_child(floor_shape)
	for segment_index in range(12):
		_spawn_road_segment(-ROAD_SEGMENT_LENGTH * (float(segment_index) + 0.5))

func _prepare_vehicle_assets() -> void:
	asset_template = VEHICLE_SCENE.instantiate() as Node3D
	asset_template.name = "ImportedVehicleLibrary"
	add_child(asset_template)
	for node_name in CAR_NODE_NAMES:
		var source := asset_template.find_child(node_name, true, false) as Node3D
		if source != null:
			car_sources.append(source)
	road_source = asset_template.find_child("road_2_border_long_009", true, false) as Node3D
	asset_template.visible = false

func _prepare_obstacle_assets() -> void:
	obstacle_asset_template = Node3D.new()
	obstacle_asset_template.name = "ImportedObstacleLibrary"
	add_child(obstacle_asset_template)
	for index in range(OBSTACLE_SCENES.size()):
		var obstacle := OBSTACLE_SCENES[index].instantiate() as Node3D
		if obstacle == null:
			continue
		obstacle.name = "ObstacleAsset%d" % (index + 1)
		obstacle_asset_template.add_child(obstacle)
		obstacle_sources.append(obstacle)
	obstacle_asset_template.visible = false

func _prepare_city_assets() -> void:
	city_asset_template = CITY_SCENE.instantiate() as Node3D
	city_asset_template.name = "ImportedCityAssetLibrary"
	add_child(city_asset_template)
	for node_name in CITY_BUILDING_NODE_NAMES:
		var source := city_asset_template.find_child(node_name, true, false) as Node3D
		if source != null:
			city_building_sources.append(source)
	for node_name in CITY_TREE_NODE_NAMES:
		var tree_source := city_asset_template.find_child(node_name, true, false) as Node3D
		if tree_source != null:
			city_tree_sources.append(tree_source)
	for node_name in CITY_LAMP_NODE_NAMES:
		var lamp_source := city_asset_template.find_child(node_name, true, false) as Node3D
		if lamp_source != null:
			city_lamp_sources.append(lamp_source)
	for node_name in CITY_BENCH_NODE_NAMES:
		var bench_source := city_asset_template.find_child(node_name, true, false) as Node3D
		if bench_source != null:
			city_bench_sources.append(bench_source)
	city_asset_template.visible = false
	modular_asset_template = MODULAR_BUILDING_SCENE.instantiate() as Node3D
	modular_asset_template.name = "ImportedModularBuildingLibrary"
	add_child(modular_asset_template)
	modular_building_source = modular_asset_template.find_child("Builgind", true, false) as Node3D
	modular_asset_template.visible = false
	imported_asset_template = Node3D.new()
	imported_asset_template.name = "ImportedBuildingLibrary"
	add_child(imported_asset_template)
	for scene in IMPORTED_BUILDING_SCENES:
		var source := scene.instantiate() as Node3D
		if source == null:
			continue
		source.name = "BuildingAsset_%s" % scene.resource_path.get_file().get_basename()
		imported_asset_template.add_child(source)
		imported_building_sources.append(source)
	pedestrian_source = PEDESTRIAN_SCENE.instantiate() as Node3D
	if pedestrian_source != null:
		pedestrian_source.name = "PedestrianAsset"
		imported_asset_template.add_child(pedestrian_source)
	fence_source = FENCE_SCENE.instantiate() as Node3D
	if fence_source != null:
		fence_source.name = "RoadsideFenceAsset"
		imported_asset_template.add_child(fence_source)
	plane_source = PLANE_SCENE.instantiate() as Node3D
	if plane_source != null:
		plane_source.name = "RoadPlaneAsset"
		imported_asset_template.add_child(plane_source)
	for scene in GRASS_SCENES:
		var grass_source := scene.instantiate() as Node3D
		if grass_source == null:
			continue
		grass_source.name = "GroundCover_%s" % scene.resource_path.get_file().get_basename()
		imported_asset_template.add_child(grass_source)
		ground_cover_sources.append(grass_source)
	imported_asset_template.visible = false

func _asset_local_transform(source: Node3D, source_root: Node3D) -> Transform3D:
	return source_root.global_transform.affine_inverse() * source.global_transform

func _source_local_bounds(source: Node3D) -> AABB:
	var bounds := AABB()
	return _collect_source_bounds(source, source, bounds)

func _collect_source_bounds(source: Node3D, node: Node, bounds: AABB) -> AABB:
	if node is MeshInstance3D and node.mesh != null:
		var relative_transform: Transform3D = source.global_transform.affine_inverse() * node.global_transform
		var mesh_bounds: AABB = relative_transform * node.mesh.get_aabb()
		bounds = mesh_bounds if bounds.size == Vector3.ZERO else bounds.merge(mesh_bounds)
	for child in node.get_children():
		bounds = _collect_source_bounds(source, child, bounds)
	return bounds

func _duplicate_asset_model(parent: Node3D, source: Node3D, source_root: Node3D, local_position: Vector3, model_scale: float, instance_name: String) -> Node3D:
	var model := source.duplicate() as Node3D
	model.name = instance_name
	parent.add_child(model)
	var model_transform := _asset_local_transform(source, source_root)
	model_transform.basis = model_transform.basis.scaled(Vector3.ONE * model_scale)
	var bounds := Transform3D(model_transform.basis, Vector3.ZERO) * _source_local_bounds(source)
	local_position.y -= bounds.position.y
	model_transform.origin = local_position
	model.transform = model_transform
	return model

func _spawn_building_model(parent: Node3D, local_position: Vector3, variant: int, scale_multiplier: float = 1.0) -> Node3D:
	if not imported_building_sources.is_empty() and posmod(variant, imported_building_sources.size() + CITY_BUILDING_NODE_NAMES.size() + 1) < imported_building_sources.size():
		var imported_index := posmod(variant, imported_building_sources.size())
		return _duplicate_fitted_asset(parent, imported_building_sources[imported_index], imported_asset_template, local_position, Vector3(10.5, 24.0, 11.0) * scale_multiplier, "ImportedCityBuilding")
	if modular_building_source != null and posmod(variant, CITY_BUILDING_NODE_NAMES.size() + 1) == CITY_BUILDING_NODE_NAMES.size():
		return _duplicate_asset_model(parent, modular_building_source, modular_asset_template, local_position, 0.86 * scale_multiplier, "ModularStoneBuilding")
	if city_building_sources.is_empty():
		return null
	var index := posmod(variant, city_building_sources.size())
	var scale := CITY_PACK_UNIT_SCALE * CITY_BUILDING_SCALES[index] * scale_multiplier
	return _duplicate_asset_model(parent, city_building_sources[index], city_asset_template, local_position, scale, "ImportedStreetBuilding")

func _duplicate_fitted_asset(parent: Node3D, source: Node3D, source_root: Node3D, local_position: Vector3, max_size: Vector3, instance_name: String) -> Node3D:
	var bounds := _source_local_bounds(source)
	if bounds.size.x <= 0.0 or bounds.size.y <= 0.0 or bounds.size.z <= 0.0:
		return _duplicate_asset_model(parent, source, source_root, local_position, 1.0, instance_name)
	var model_scale := minf(max_size.x / bounds.size.x, minf(max_size.y / bounds.size.y, max_size.z / bounds.size.z))
	var model := source.duplicate() as Node3D
	model.name = instance_name
	parent.add_child(model)
	var model_transform := _asset_local_transform(source, source_root)
	model_transform.basis = model_transform.basis.scaled(Vector3.ONE * model_scale)
	var scaled_bounds := Transform3D(model_transform.basis, Vector3.ZERO) * bounds
	model_transform.origin = local_position - Vector3(scaled_bounds.position.x + scaled_bounds.size.x * 0.5, scaled_bounds.position.y, scaled_bounds.position.z + scaled_bounds.size.z * 0.5)
	model.transform = model_transform
	return model

func _spawn_road_segment(center_z: float) -> void:
	if not is_instance_valid(road_source):
		return
	var segment := road_source.duplicate() as Node3D
	segment.name = "ImportedRoadSegment"
	add_child(segment)
	var segment_transform := _asset_local_transform(road_source, asset_template)
	segment_transform.origin = Vector3(0.0, -0.15, center_z)
	segment.transform = segment_transform
	road_visuals.append(segment)

func _update_road_visuals(player_z: float) -> void:
	if road_visuals.is_empty():
		return
	var farthest_z := 0.0
	for segment in road_visuals:
		if is_instance_valid(segment):
			farthest_z = minf(farthest_z, segment.position.z)
	for segment in road_visuals:
		if is_instance_valid(segment) and segment.position.z > player_z + 80.0:
			farthest_z -= ROAD_SEGMENT_LENGTH
			segment.position.z = farthest_z

func _spawn_city_block(z: float) -> void:
	var block := Node3D.new()
	block.name = "CityBlock"
	block.position.z = z
	add_child(block)
	scenery.append(block)
	for side in [-1, 1]:
		var block_index := int(absf(z) / 32.0)
		var fence_this_side: bool = block_index % 4 == 0 or (block_index % 4 == 2 and side == (1 if block_index % 8 == 2 else -1))
		var grass_z := 11.0 if fence_this_side else -11.0
		_add_ground_cover(block, Vector3(float(side) * 7.5, 0.0, grass_z), block_index + (1 if side > 0 else 0))
		if fence_this_side:
			for fence_index in range(4):
				_spawn_fence_segment(block, Vector3(float(side) * 6.5, 0.0, -8.0 - float(fence_index) * 2.0))
		var side_offset := 1 if side > 0 else 0
		var district_offset := 0
		match district_name:
			"Market Mile": district_offset = 1
			"Rooftop Run": district_offset = 3
			"Matatu Depot": district_offset = 4
		var variant := int(absf(z) / 32.0) + side_offset + district_offset
		var center_x := float(side) * (12.0 + float(int(absf(z) / 32.0) % 2) * 1.8)
		_spawn_building_model(block, Vector3(center_x, 0.0, 0.0), variant)
		if int(absf(z) / 32.0) % 2 == 0:
			_spawn_building_model(block, Vector3(float(side) * 21.5, 0.0, -10.0), variant + 5, 0.72)
		else:
			_add_ground_cover(block, Vector3(float(side) * 21.5, 0.0, -10.0), block_index + side_offset + 1)
		# Several staggered blocks beyond the roadside make each streamed section feel urban and continuous.
		for outer_row in range(3):
			var outer_x := float(side) * (32.0 + float(outer_row) * 10.5)
			var outer_z := float(outer_row - 1) * 10.0
			var outer_scale: float = [0.82, 0.72, 0.62][outer_row]
			_spawn_building_model(block, Vector3(outer_x, 0.0, outer_z), variant + 7 + outer_row * 3, outer_scale)
		if side < 0 and int(absf(z) / 32.0) % 3 == 0:
			_add_parked_car(block, Vector3(float(side) * 5.8, 0.0, 2.0), Color("#e4a75f"))
		if side < 0:
			_add_street_lamp(block, Vector3(float(side) * 5.0, 0.0, -5.0))
		else:
			_add_tree(block, Vector3(float(side) * 5.7, 0.0, -10.0), float(side) + z * 0.11)
		if pedestrian_source != null and side > 0 and int(absf(z) / 32.0) % 3 == 1:
			_duplicate_fitted_asset(block, pedestrian_source, imported_asset_template, Vector3(5.2, 0.0, 3.0), Vector3(1.0, 1.85, 1.0), "StreetPedestrian")
		if side > 0 and int(absf(z) / 32.0) % 4 == 0:
			_add_bench(block, Vector3(float(side) * 6.2, 0.0, -5.0), int(absf(z) / 32.0))

func _add_ground_cover(parent: Node3D, pos: Vector3, variant: int) -> void:
	if ground_cover_sources.is_empty():
		return
	var source := ground_cover_sources[posmod(variant, ground_cover_sources.size())]
	_duplicate_fitted_asset(parent, source, imported_asset_template, pos, Vector3(3.0, 2.0, 3.0), "RoadsideGrass")

func _spawn_fence_segment(parent: Node3D, local_position: Vector3) -> void:
	if fence_source == null or not is_instance_valid(imported_asset_template):
		return
	var fence := fence_source.duplicate() as Node3D
	fence.name = "RoadsideFence"
	parent.add_child(fence)
	var fence_transform := _asset_local_transform(fence_source, imported_asset_template)
	fence_transform.basis = fence_transform.basis.scaled(Vector3(1.2, 4.5, 1.2))
	fence_transform.basis = Basis(Vector3.UP, PI * 0.5) * fence_transform.basis
	var bounds := Transform3D(fence_transform.basis, Vector3.ZERO) * _source_local_bounds(fence_source)
	fence_transform.origin = local_position - Vector3(bounds.position.x + bounds.size.x * 0.5, bounds.position.y, bounds.position.z + bounds.size.z * 0.5)
	fence.transform = fence_transform

func _add_parked_car(parent: Node3D, pos: Vector3, paint: Color) -> void:
	if not car_sources.is_empty():
		var choice := posmod(int(absf(parent.position.z / 32.0)), car_sources.size())
		_spawn_model_vehicle(parent, choice, Vector3(pos.x, 0.0, pos.z), 0.52 if choice == 3 else 0.7)
		return
	var car := Node3D.new()
	car.name = "ParkedCar"
	car.position = pos
	parent.add_child(car)
	var body := BoxMesh.new()
	body.size = Vector3(1.8, 0.72, 3.2)
	_add_mesh(car, body, Vector3(0, 0.55, 0), paint)
	var cabin := BoxMesh.new()
	cabin.size = Vector3(1.35, 0.68, 1.5)
	_add_mesh(car, cabin, Vector3(0, 1.2, -0.15), Color("#314b5e"))
	var glass := BoxMesh.new()
	glass.size = Vector3(1.38, 0.36, 1.55)
	_add_mesh(car, glass, Vector3(0, 1.25, -0.15), Color("#9bc8ce"))
	for wheel_x in [-0.88, 0.88]:
		for wheel_z in [-1.0, 1.0]:
			var tire := CylinderMesh.new()
			tire.top_radius = 0.31
			tire.bottom_radius = 0.31
			tire.height = 0.2
			var wheel := _add_mesh(car, tire, Vector3(wheel_x, 0.33, wheel_z), Color("#202a32"))
			wheel.rotation_degrees.z = 90.0

func _add_street_lamp(parent: Node3D, pos: Vector3) -> void:
	if not city_lamp_sources.is_empty():
		var lamp_source := city_lamp_sources[posmod(int(absf(pos.x + pos.z)), city_lamp_sources.size())]
		_duplicate_asset_model(parent, lamp_source, city_asset_template, pos, CITY_PACK_UNIT_SCALE * 0.45, "ImportedStreetLamp")
		return
	var pole := CylinderMesh.new()
	pole.top_radius = 0.07
	pole.bottom_radius = 0.11
	pole.height = 5.6
	_add_mesh(parent, pole, pos + Vector3(0, 2.8, 0), Color("#394a52"))
	var arm := BoxMesh.new()
	arm.size = Vector3(1.0, 0.09, 0.09)
	_add_mesh(parent, arm, pos + Vector3(-0.42, 5.45, 0), Color("#394a52"))
	var lamp := SphereMesh.new()
	lamp.radius = 0.16
	lamp.height = 0.32
	var bulb := _add_mesh(parent, lamp, pos + Vector3(-0.8, 5.38, 0), Color("#ffe2a0"))
	bulb.material_override = _material(Color("#ffe2a0"), 0.5, Color("#ffd58a"))

func _add_bench(parent: Node3D, pos: Vector3, variant: int) -> void:
	if city_bench_sources.is_empty():
		return
	var source := city_bench_sources[posmod(variant, city_bench_sources.size())]
	_duplicate_asset_model(parent, source, city_asset_template, pos, CITY_PACK_UNIT_SCALE * 0.65, "ImportedStreetBench")

func _add_tree(parent: Node3D, pos: Vector3, phase: float) -> void:
	if not city_tree_sources.is_empty():
		var tree_index := posmod(int(absf(phase * 10.0)), city_tree_sources.size())
		var tree_source := city_tree_sources[tree_index]
		var tree := _duplicate_asset_model(parent, tree_source, city_asset_template, pos, CITY_PACK_UNIT_SCALE * 0.38, "ImportedStreetTree")
		tree.set_meta("sway_phase", phase)
		sway_props.append(tree)

func _update_sway_props() -> void:
	var t := Time.get_ticks_msec() * 0.001
	for i in range(sway_props.size() - 1, -1, -1):
		var prop := sway_props[i]
		if not is_instance_valid(prop):
			sway_props.remove_at(i)
			continue
		prop.rotation.z = sin(t * 0.8 + float(prop.get_meta("sway_phase", 0.0))) * 0.035

func _build_horizon_city() -> void:
	for row in range(3):
		for index in range(10):
			var side := -1.0 if index % 2 == 0 else 1.0
			var x := side * (29.0 + float(index / 2) * 11.0)
			var z := -float(row) * 135.0 - float(index % 3) * 24.0
			_spawn_building_model(horizon_city, Vector3(x, 0.0, z), index + row * 3, 0.5)
	_spawn_building_model(horizon_city, Vector3(-47.0, 0.0, -88.0), 1, 0.75)

func _spawn_pattern(z: float, pattern: int) -> void:
	var blocked_lane := pattern % 3
	var hazard_kinds: Array[int] = [0, 1, 2, 3, 4, 5]
	match district_name:
		"Market Mile": hazard_kinds = [3, 0, 4, 5]
		"Rooftop Run": hazard_kinds = [1, 0, 2, 1]
		"Matatu Depot": hazard_kinds = [5, 4, 0, 5]
	if pattern >= 4 and randi_range(0, 11) == 0 and plane_source != null:
		_spawn_plane(LANES[blocked_lane], z)
	else:
		_spawn_obstacle(LANES[blocked_lane], z, hazard_kinds[pattern % hazard_kinds.size()])
	# A single blocked lane always leaves two clean escape lanes.
	if pattern % 3 == 0:
		for coin_index in range(5):
			_spawn_coin(LANES[(blocked_lane + 1) % 3], z - 4.0 - float(coin_index) * 1.15)
	else:
		_spawn_coin(LANES[(blocked_lane + 2) % 3], z - 5.0)

func _spawn_route_gate(z: float) -> void:
	var gate := Node3D.new()
	gate.name = "RouteJunction"
	gate.position.z = z
	add_child(gate)
	for lane_index in range(3):
		var x := LANES[lane_index]
		var post := BoxMesh.new()
		post.size = Vector3(0.12, 3.2, 0.12)
		_add_mesh(gate, post, Vector3(x, 1.6, 0), Color("#d8a668"))
		var sign := BoxMesh.new()
		sign.size = Vector3(1.9, 0.72, 0.12)
		var sign_color: Color = [Color("#e98b54"), Color("#56a99d"), Color("#dfc16c")][lane_index]
		_add_mesh(gate, sign, Vector3(x, 3.15, 0), sign_color)
		var labels := ["MARKET", "ROOFTOPS", "DEPOT"]
		var label := Label3D.new()
		label.text = labels[lane_index]
		label.position = Vector3(x, 3.15, -0.09)
		label.font_size = 28
		label.pixel_size = 0.008
		label.modulate = Color("#fff6dd")
		label.outline_size = 4
		label.outline_modulate = Color("#283845")
		gate.add_child(label)
		var arrow := BoxMesh.new()
		arrow.size = Vector3(0.65, 0.08, 0.08)
		var arrow_mesh := _add_mesh(gate, arrow, Vector3(x, 3.17, -0.08), Color("#fff1ce"))
		arrow_mesh.rotation_degrees.z = [-30.0, 90.0, 30.0][lane_index]
	var header := BoxMesh.new()
	header.size = Vector3(8.0, 0.15, 0.15)
	_add_mesh(gate, header, Vector3(0, 4.0, 0), Color("#d8a668"))
	route_gates.append({"node": gate, "z": z, "resolved": false})

func _update_routes(player_z: float, player_x: float) -> void:
	for i in range(route_gates.size() - 1, -1, -1):
		var gate: Dictionary = route_gates[i]
		var node: Node3D = gate["node"]
		if not is_instance_valid(node):
			route_gates.remove_at(i)
			continue
		if not bool(gate["resolved"]) and player_z <= float(gate["z"]):
			var lane := 0 if player_x < -0.8 else (2 if player_x > 0.8 else 1)
			var routes := ["MARKET", "ROOFTOPS", "DEPOT"]
			var districts := ["Market Mile", "Rooftop Run", "Matatu Depot"]
			district_name = districts[lane]
			gate["resolved"] = true
			route_gates[i] = gate
			route_chosen.emit(routes[lane], district_name)
		if float(gate["z"]) > player_z + 45.0:
			node.queue_free()
			route_gates.remove_at(i)

func _spawn_obstacle(x: float, z: float, kind: int) -> void:
	var area := Area3D.new()
	area.name = "ImportedObstacle"
	area.position = Vector3(x, 0, z)
	area.collision_layer = 2
	area.collision_mask = 1
	var body_size := Vector3(1.5, 1.7, 1.5)
	var collision_position := Vector3(0.0, body_size.y * 0.5, 0.0)
	if not obstacle_sources.is_empty() and is_instance_valid(obstacle_asset_template):
		var model_index := randi_range(0, obstacle_sources.size() - 1)
		var source := obstacle_sources[model_index]
		var bounds := _source_local_bounds(source)
		var source_size := bounds.size
		if source_size.x > 0.0 and source_size.y > 0.0 and source_size.z > 0.0:
			var model_scale := minf(1.8 / source_size.x, minf(1.8 / source_size.y, 1.8 / source_size.z))
			var model := _duplicate_asset_model(area, source, obstacle_asset_template, Vector3.ZERO, model_scale, "Obstacle%d" % (model_index + 1))
			var scaled_bounds := Transform3D(model.transform.basis, Vector3.ZERO) * bounds
			body_size = scaled_bounds.size * 0.9
			collision_position = model.position + scaled_bounds.position + scaled_bounds.size * 0.5
	var collision := CollisionShape3D.new()
	var collision_box := BoxShape3D.new()
	collision_box.size = body_size
	collision.shape = collision_box
	collision.position = collision_position
	area.add_child(collision)
	if kind == 4:
		area.set_meta("moving", true)
		area.set_meta("base_x", x)
		area.set_meta("phase", z * 0.13)
	elif kind == 5:
		area.set_meta("traffic", true)
	area.body_entered.connect(_on_obstacle_body_entered.bind(area))
	add_child(area)
	obstacles.append(area)

func _spawn_plane(x: float, z: float) -> void:
	if plane_source == null or not is_instance_valid(imported_asset_template):
		_spawn_obstacle(x, z, 0)
		return
	var area := Area3D.new()
	area.name = "RideablePlane"
	area.position = Vector3(x, 0.0, z)
	area.collision_layer = 2
	area.collision_mask = 1
	var plane := _duplicate_fitted_asset(area, plane_source, imported_asset_template, Vector3.ZERO, Vector3(4.8, 1.6, 5.0), "RoadPlane")
	if plane == null:
		area.queue_free()
		_spawn_obstacle(x, z, 0)
		return
	var bounds := _source_local_bounds(plane_source)
	var collision_bounds := Transform3D(plane.transform.basis, Vector3.ZERO) * bounds
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = collision_bounds.size * 0.72
	collision.shape = box
	collision.position = plane.position + collision_bounds.position + collision_bounds.size * 0.5
	area.add_child(collision)
	area.set_meta("plane_ride", true)
	area.body_entered.connect(_on_obstacle_body_entered.bind(area))
	add_child(area)
	obstacles.append(area)

func _spawn_model_vehicle(parent: Node3D, source_index: int, local_position: Vector3, model_scale: float) -> Node3D:
	if car_sources.is_empty() or not is_instance_valid(asset_template):
		return null
	var source := car_sources[posmod(source_index, car_sources.size())]
	var vehicle := source.duplicate() as Node3D
	vehicle.name = "ImportedTrafficVehicle"
	parent.add_child(vehicle)
	var vehicle_transform := _asset_local_transform(source, asset_template)
	vehicle_transform.basis = vehicle_transform.basis.scaled(Vector3.ONE * model_scale)
	vehicle_transform.origin = local_position
	vehicle.transform = vehicle_transform
	return vehicle

func spawn_chaser_vehicle(parent: Node3D) -> Node3D:
	if car_sources.size() < 4:
		return null
	return _spawn_model_vehicle(parent, 3, Vector3.ZERO, 0.58)

func _spawn_coin(x: float, z: float) -> void:
	var area := Area3D.new()
	area.position = Vector3(x, 1.1, z)
	area.collision_layer = 4
	area.collision_mask = 1
	var coin_mesh := CylinderMesh.new()
	coin_mesh.top_radius = 0.42
	coin_mesh.bottom_radius = 0.42
	coin_mesh.height = 0.12
	var visual := _add_mesh(area, coin_mesh, Vector3.ZERO, Color("#ffd04e"))
	visual.rotation_degrees.x = 90.0
	visual.material_override = _material(Color("#ffd04e"), 0.32, Color("#b88118"))
	var collision := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.65
	collision.shape = sphere
	area.add_child(collision)
	area.body_entered.connect(_on_coin_body_entered.bind(area))
	add_child(area)
	coins.append(area)

func _update_city_blocks(player_z: float) -> void:
	var farthest := -9999.0
	for i in range(scenery.size() - 1, -1, -1):
		var block := scenery[i]
		if not is_instance_valid(block):
			scenery.remove_at(i)
			continue
		farthest = minf(farthest, block.position.z)
		if block.position.z > player_z + 55.0:
			block.queue_free()
			scenery.remove_at(i)
	if farthest > player_z - 100.0:
		_spawn_city_block(farthest - 32.0)

func _update_obstacles(player_z: float, player_x: float, delta: float) -> void:
	for i in range(obstacles.size() - 1, -1, -1):
		var obstacle := obstacles[i]
		if not is_instance_valid(obstacle):
			obstacles.remove_at(i)
			continue
		if obstacle.position.z > player_z + 16.0:
			obstacle.queue_free()
			obstacles.remove_at(i)
		elif bool(obstacle.get_meta("traffic", false)):
			obstacle.position.z -= 5.5 * delta
		elif bool(obstacle.get_meta("moving", false)):
			var phase := float(obstacle.get_meta("phase", 0.0))
			var base_x := float(obstacle.get_meta("base_x", obstacle.position.x))
			obstacle.position.x = base_x + sin(Time.get_ticks_msec() * 0.0016 + phase) * 0.8
		var separation_z := absf(obstacle.position.z - player_z)
		var separation_x := absf(obstacle.position.x - player_x)
		if separation_z < 1.4 and separation_x > 1.45 and separation_x < 2.2 and not bool(obstacle.get_meta("near_checked", false)):
			obstacle.set_meta("near_checked", true)
			near_miss.emit()

func _update_coins(player_z: float, delta: float) -> void:
	for i in range(coins.size() - 1, -1, -1):
		var coin := coins[i]
		if not is_instance_valid(coin):
			coins.remove_at(i)
			continue
		if coin.position.z > player_z + 16.0:
			coin.queue_free()
			coins.remove_at(i)
		else:
			coin.rotation.y += delta * 2.0

func _on_obstacle_body_entered(body: Node3D, obstacle: Area3D) -> void:
	if not is_instance_valid(obstacle) or bool(obstacle.get_meta("ridden", false)):
		return
	if bool(obstacle.get_meta("plane_ride", false)):
		obstacle.set_meta("ridden", true)
		obstacles.erase(obstacle)
		obstacle.set_deferred("monitoring", false)
		obstacle.set_deferred("monitorable", false)
		plane_ride_started.emit(body, obstacle)
	else:
		obstacle_hit.emit(body)

func _on_coin_body_entered(body: Node3D, area: Area3D) -> void:
	if not is_instance_valid(area):
		return
	coin_collected.emit(area.global_position)
	coins.erase(area)
	area.queue_free()

func _add_mesh(parent: Node3D, mesh: Mesh, position: Vector3, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = position
	instance.material_override = _material(color)
	parent.add_child(instance)
	return instance

func _material(color: Color, roughness: float = 0.8, emission: Color = Color.BLACK) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	if emission != Color.BLACK:
		material.emission_enabled = true
		material.emission = emission
		material.emission_energy_multiplier = 1.2
	return material
