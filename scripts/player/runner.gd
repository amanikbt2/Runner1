extends CharacterBody3D
class_name Runner

const RIGGED_CHARACTER_SCENE = preload("res://assets/rigged guy2.glb")
const CHARACTER_SCALE := 0.00022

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

func _ready() -> void:
	collision_layer = 1
	collision_mask = 1
	normal_shape = CapsuleShape3D.new()
	normal_shape.radius = 0.48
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
	var character := RIGGED_CHARACTER_SCENE.instantiate() as Node3D
	character.name = "RiggedCharacter"
	character.scale = Vector3.ONE * CHARACTER_SCALE
	character.rotation.x = PI * 0.5
	visual.add_child(character)
	var mesh_instance := character.find_child("mesh", true, false) as MeshInstance3D
	if mesh_instance != null and mesh_instance.mesh != null:
		var character_bounds: AABB = character.transform * mesh_instance.mesh.get_aabb()
		character.position.y = -character_bounds.position.y
	animation_player = character.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_play_animation("Idle")

func _play_animation(animation_name: String) -> void:
	if is_instance_valid(animation_player) and animation_player.has_animation(animation_name):
		animation_player.play(animation_name)

func set_palette(_primary: Color, _accent: Color) -> void:
	# Keep the imported character's authored textures and colors intact.
	pass

func move_lane(direction: int) -> void:
	var old := lane
	lane = clampi(lane + direction, 0, 2)
	if old != lane: changes += 1

func jump() -> void:
	if not sliding:
		jump_buffer = 0.14
		_play_animation("Jump")

func slide() -> void:
	if not sliding and is_on_floor():
		sliding = true
		slide_left = slide_duration
		slides += 1
		normal_shape.height = 0.85
		normal_shape.radius = 0.42
		capsule.position.y = 0.43
		_play_animation("Slide")

func _physics_process(delta: float) -> void:
	var was_on_floor := is_on_floor()
	var target_x := float(lane - 1) * lane_spacing
	position.x = move_toward(position.x, target_x, lane_change_speed * delta)
	velocity.z = -run_speed
	jump_buffer = maxf(0.0, jump_buffer - delta)
	if is_on_floor() and jump_buffer > 0.0 and not sliding:
		velocity.y = jump_velocity
		jump_buffer = 0.0
		jumps += 1
	elif not is_on_floor():
		velocity.y -= 21.0 * delta
	else:
		velocity.y = minf(velocity.y, 0.0)
	move_and_slide()
	if sliding:
		slide_left -= delta
		if slide_left <= 0.0:
			sliding = false
			normal_shape.height = 1.8
			normal_shape.radius = 0.48
			capsule.position.y = 0.9
			_play_animation("Slide_ getting up")
	if not is_on_floor():
		if animation_player.current_animation != "Jump" and (animation_player.current_animation != "In the air" or not animation_player.is_playing()):
			_play_animation("In the air")
	elif not was_on_floor:
		_play_animation("Land")
	elif not animation_player.is_playing():
		_play_animation("Idle")
	visual.position.y = 0.035 * sin(Time.get_ticks_msec() * 0.018) if is_on_floor() and not sliding else 0.0

func reset_runner() -> void:
	lane = 1
	position = Vector3(0, 0, 0)
	velocity = Vector3.ZERO
	sliding = false
	slide_left = 0.0
	normal_shape.height = 1.8
	normal_shape.radius = 0.48
	capsule.position.y = 0.9
	visual.scale = Vector3.ONE
	_play_animation("Idle")
	jumps = 0
	jump_buffer = 0.0
	slides = 0
	changes = 0
