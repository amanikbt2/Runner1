extends Node3D
class_name CityEnvironment

signal obstacle_hit(body: Node3D)
signal plane_ride_started(body: Node3D, plane: Node3D)
signal coin_collected(world_position: Vector3)
signal near_miss()
signal route_chosen(route_name: String, district_name: String)

const TRACK_SCRIPT = preload("res://scripts/track/city_track.gd")
var home_showcase: Node3D
var run_track: CityTrack

func _ready() -> void:
	name = "City"
	_build_home_showcase()

func start_run() -> void:
	if is_instance_valid(run_track):
		run_track.set_process(false)
		run_track.set_physics_process(false)
		run_track.queue_free()
	run_track = TRACK_SCRIPT.new()
	run_track.name = "CityTrack"
	add_child(run_track)
	run_track.obstacle_hit.connect(func(body: Node3D) -> void: obstacle_hit.emit(body))
	run_track.plane_ride_started.connect(func(body: Node3D, plane: Node3D) -> void: plane_ride_started.emit(body, plane))
	run_track.coin_collected.connect(func(pos: Vector3) -> void: coin_collected.emit(pos))
	run_track.near_miss.connect(func() -> void: near_miss.emit())
	run_track.route_chosen.connect(func(route_name: String, district_name: String) -> void: route_chosen.emit(route_name, district_name))
	run_track.build()
	home_showcase.visible = false
	run_track.visible = true

func update_run(player_z: float, delta: float, player_x: float = 0.0) -> void:
	if is_instance_valid(run_track):
		run_track.update_track(player_z, player_x, delta)

func spawn_chaser_vehicle(parent: Node3D) -> Node3D:
	if is_instance_valid(run_track):
		return run_track.spawn_chaser_vehicle(parent)
	return null

func show_home() -> void:
	if is_instance_valid(run_track):
		run_track.queue_free()
		run_track = null
	home_showcase.visible = true

func _build_home_showcase() -> void:
	home_showcase = Node3D.new()
	home_showcase.name = "CityHomeShowcase"
	add_child(home_showcase)
	_add_mesh(home_showcase, PlaneMesh.new(), Vector3(0, -0.08, -10), Vector3(45, 1, 100), Color("#274456"))
	_add_box(home_showcase, Vector3(0, 0, -8), Vector3(8.5, 0.18, 80), Color("#344756"))
	for side in [-1, 1]:
		for i in range(6):
			var height := 8.0 + float((i * 7 + side * 3) % 8)
			var x := float(side) * (10.0 + float(i % 2) * 2.5)
			var color: Color = [Color("#426b79"), Color("#bb8067"), Color("#597987")][i % 3]
			_add_box(home_showcase, Vector3(x, height * 0.5, -float(i) * 12.0 - 4.0), Vector3(6.0, height, 8.0), color)
			for floor_index in range(1, int(height / 3.0)):
				for window_index in range(2):
					var window_color := Color("#ffd89b") if (floor_index + window_index + i) % 4 == 0 else Color("#83b5bd")
					_add_box(home_showcase, Vector3(x + (float(window_index) - 0.5) * 2.2, float(floor_index) * 2.5 + 1.2, -float(i) * 12.0 + 0.08), Vector3(0.8, 0.9, 0.08), window_color)
		_add_car(home_showcase, Vector3(float(side) * 5.7, 0.0, -1.5), Color("#e4a75f") if side < 0 else Color("#69aeb2"))
	for x in [-1.25, 1.25]:
		_add_box(home_showcase, Vector3(x, 0.015, -8), Vector3(0.055, 0.02, 80), Color("#dcbf87"))

func _add_car(parent: Node3D, pos: Vector3, paint: Color) -> void:
	var car := Node3D.new()
	car.name = "ShowcaseCar"
	car.position = pos
	parent.add_child(car)
	_add_box(car, Vector3(0, 0.55, 0), Vector3(1.8, 0.72, 3.2), paint)
	_add_box(car, Vector3(0, 1.2, -0.15), Vector3(1.35, 0.68, 1.5), Color("#314b5e"))
	_add_box(car, Vector3(0, 1.25, -0.15), Vector3(1.38, 0.36, 1.55), Color("#9bc8ce"))
	for x in [-0.88, 0.88]:
		for z in [-1.0, 1.0]:
			var tire := CylinderMesh.new()
			tire.top_radius = 0.31
			tire.bottom_radius = 0.31
			tire.height = 0.2
			var wheel := _add_mesh(car, tire, Vector3(x, 0.33, z), Vector3.ONE, Color("#202a32"))
			wheel.rotation_degrees.z = 90

func _add_box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return _add_mesh(parent, box, pos, Vector3.ONE, color)

func _add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, scale: Vector3, color: Color) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.position = pos
	item.scale = scale
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.75
	item.material_override = material
	parent.add_child(item)
	return item
