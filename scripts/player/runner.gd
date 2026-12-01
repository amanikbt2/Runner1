extends CharacterBody3D
class_name Runner

const RIGGED_CHARACTER_SCENE = preload("res://assets/rigged guy2.glb")
const SKATEBOARD_SCENE = preload("res://assets/skateboard.glb")
const CHARACTER_SCALE := 0.00027
const SKATEBOARD_SCALE := 0.0007
const PLANE_RIDE_DURATION := 2.4
const PLANE_RIDE_HEIGHT := 2.5

@export var lane_spacing: float = 2.5
@export var lane_change_speed: float = 14.0
@export var run_speed: float = 10.0
@export var jump_velocity: float = 9.0
@export var slide_duration: float = 0.75
var lane: int = 1
var sliding: bool = false
var slide_left: float = 0.0
var jumps: int = 0
var slides: int = 0
var changes: int = 0
var jump_buffer: float = 0.0
var visual: Node3D
var capsule: CollisionShape3D
var normal_shape: CapsuleShape3D
var animation_player: AnimationPlayer
var plane_ride_elapsed := 0.0
var plane_ride_start_y := 0.0
var plane_ride_active := false
var plane_ride_vehicle: Node3D
var crash_grace_left := 0.0

func _ready() -> void:
	collision_layer = 1
	collision_mask = 1
	normal_shape = CapsuleShape3D.new()
	normal_shape.radius = 0.34
	normal_shape.height = 1.8
	capsule = CollisionShape3D.new()
	capsule.shape = normal_shape
	capsule.position.y = 0.9
	add_child(capsule)
	visual = Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	_build_visual()

func _build_visual() -> void:
	for child in visual.get_children(): child.queue_free()
	_ensure_skateboard()
	var character := RIGGED_CHARACTER_SCENE.instantiate() as Node3D
	character.name = "RiggedCharacter"
	character.scale = Vector3.ONE * CHARACTER_SCALE
	character.rotation.y = PI
	visual.add_child(character)
	animation_player = character.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_play_animation("Idle")
	if is_instance_valid(animation_player):
		for animation_name in ["Idle", "In the air", "Push", "Swim", "Ninja jump, in the air"]:
			if animation_player.has_animation(animation_name):
				animation_player.get_animation(animation_name).loop_mode = Animation.LOOP_LINEAR
		animation_player.advance(0.0)
	var skeleton := character.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton != null:
		var lowest_foot_y := 0.0
		for bone_names in [["mixamorig_LeftFoot", "mixamorig:LeftFoot"], ["mixamorig_LeftToeBase", "mixamorig:LeftToeBase"], ["mixamorig_RightFoot", "mixamorig:RightFoot"], ["mixamorig_RightToeBase", "mixamorig:RightToeBase"]]:
			var bone_index := skeleton.find_bone(bone_names[0])
			if bone_index < 0:
				bone_index = skeleton.find_bone(bone_names[1])
			if bone_index >= 0:
				lowest_foot_y = minf(lowest_foot_y, skeleton.get_bone_global_pose(bone_index).origin.y)
		character.position.y = -lowest_foot_y * CHARACTER_SCALE

func _ensure_skateboard() -> Node3D:
	var skateboard := visual.get_node_or_null("Skateboard") as Node3D
	if skateboard == null:
		skateboard = SKATEBOARD_SCENE.instantiate() as Node3D
		skateboard.name = "Skateboard"
		visual.add_child(skateboard)
	skateboard.visible = true
	skateboard.scale = Vector3.ONE * SKATEBOARD_SCALE
	skateboard.position = Vector3(0.0, 0.08, 0.0)
	return skateboard

func _play_animation(animation_name: String) -> void:
	if is_instance_valid(animation_player) and animation_player.has_animation(animation_name):
		if animation_player.current_animation != animation_name or not animation_player.is_playing():
			animation_player.play(animation_name, 0.12)

func play_action_animation(animation_name: String) -> void:
	var special_action := animation_name == "Roll"
	if not plane_ride_active and (special_action or (not sliding and is_on_floor())):
		_play_animation(animation_name)

func set_palette(_primary: Color, _accent: Color) -> void:
	# Keep the imported character's authored textures and colors intact.
	pass

func move_lane(direction: int) -> void:
	var old := lane
	lane = clampi(lane + direction, 0, 2)
	if old != lane: changes += 1

func jump() -> void:
	if not sliding and not plane_ride_active:
		jump_buffer = 0.14
		_play_animation("Ninja jump" if (jumps + 1) % 2 == 1 else "Jump")

func slide() -> void:
	if not sliding and not plane_ride_active and is_on_floor():
		sliding = true
		slide_left = slide_duration
		slides += 1
		normal_shape.height = 0.85
		normal_shape.radius = 0.30
		capsule.position.y = 0.43
		_play_animation("Swim")

func _physics_process(delta: float) -> void:
	var was_on_floor := is_on_floor()
	crash_grace_left = maxf(0.0, crash_grace_left - delta)
	var target_x := float(lane - 1) * lane_spacing
	position.x = move_toward(position.x, target_x, lane_change_speed * delta)
	velocity.z = -run_speed
	jump_buffer = maxf(0.0, jump_buffer - delta)
	if plane_ride_active:
		plane_ride_elapsed += delta
		var ride_progress := clampf(plane_ride_elapsed / PLANE_RIDE_DURATION, 0.0, 1.0)
		position.y = plane_ride_start_y + sin(ride_progress * PI) * PLANE_RIDE_HEIGHT
		velocity.y = 0.0
		if animation_player.current_animation == "Ninja jump" and not animation_player.is_playing():
			_play_animation("Ninja jump, in the air")
	elif is_on_floor() and jump_buffer > 0.0 and not sliding:
		velocity.y = jump_velocity
		jump_buffer = 0.0
		jumps += 1
	elif not is_on_floor():
		velocity.y -= 21.0 * delta
	else:
		velocity.y = minf(velocity.y, 0.0)
	move_and_slide()
	if plane_ride_active and plane_ride_elapsed >= PLANE_RIDE_DURATION:
		plane_ride_active = false
		position.y = plane_ride_start_y
		velocity.y = 0.0
		capsule.set_deferred("disabled", false)
		crash_grace_left = 0.55
		if is_instance_valid(plane_ride_vehicle):
			plane_ride_vehicle.queue_free()
		plane_ride_vehicle = null
		_play_animation("Ninja jump, landing")
	if sliding:
		slide_left -= delta
		if slide_left <= 0.0:
			sliding = false
			normal_shape.height = 1.8
			normal_shape.radius = 0.34
			capsule.position.y = 0.9
			_play_animation("Slide, getting up")
	if plane_ride_active:
		pass
	elif not is_on_floor():
		if animation_player.current_animation in ["Ninja jump, landing", "Roll"] and animation_player.is_playing():
			pass
		else:
			var jump_clip := "Ninja jump" if jumps % 2 == 1 else "Jump"
			if animation_player.current_animation == jump_clip and animation_player.is_playing():
				pass
			elif animation_player.current_animation != "In the air":
				_play_animation("In the air")
	elif not was_on_floor:
		if animation_player.current_animation != "Ninja jump, landing":
			_play_animation("Land")
	elif animation_player.current_animation == "Roll" and animation_player.is_playing():
		pass
	elif animation_player.current_animation not in ["Land", "Slide, getting up", "Ninja jump, landing"] or not animation_player.is_playing():
		_play_animation("Push")
	visual.position.y = 0.035 * sin(Time.get_ticks_msec() * 0.018) if is_on_floor() and not sliding else 0.0

func reset_runner() -> void:
	_ensure_skateboard()
	if is_instance_valid(plane_ride_vehicle):
		plane_ride_vehicle.queue_free()
	plane_ride_vehicle = null
	plane_ride_active = false
	plane_ride_elapsed = 0.0
	crash_grace_left = 0.0
	capsule.disabled = false
	lane = 1
	position = Vector3(0, 0, 0)
	velocity = Vector3.ZERO
	sliding = false
	slide_left = 0.0
	normal_shape.height = 1.8
	normal_shape.radius = 0.34
	capsule.position.y = 0.9
	visual.scale = Vector3.ONE
	_play_animation("Idle")
	jumps = 0
	jump_buffer = 0.0
	slides = 0
	changes = 0

func start_plane_ride(plane: Node3D) -> void:
	if plane_ride_active or not is_instance_valid(plane):
		return
	plane_ride_active = true
	plane_ride_elapsed = 0.0
	plane_ride_start_y = position.y
	plane_ride_vehicle = plane
	sliding = false
	slide_left = 0.0
	jump_buffer = 0.0
	capsule.set_deferred("disabled", true)
	plane.reparent(self, true)
	plane.position = Vector3(0.0, -0.08, 0.0)
	plane.rotation = Vector3.ZERO
	_play_animation("Ninja jump")
