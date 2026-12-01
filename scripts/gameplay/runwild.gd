extends Node3D

const PLAYER_SCRIPT = preload("res://scripts/player/runner.gd")
const CITY_SCENE = preload("res://scenes/environment/city.tscn")
const RUN_CAMERA_HEIGHT := 4.5
const RUN_CAMERA_TRAIL := 7.2
const RUN_CAMERA_LOOK_AHEAD := 4.5
var save_data: Dictionary = {"coins":0,"best_distance":0,"best_score":0,"character":0,"unlocked":[0],"graphics":1,"fps":0,"sensitivity":72,"music":0.6,"sfx":0.8,"muted":false,"tutorial":true,"missions":{"distance":0,"coins":0,"jumps":0,"claimed":[]},"tutorial_done":false}
var camera: Camera3D
var city_environment: CityEnvironment
var runner: CharacterBody3D
var ui: CanvasLayer
var ui_root: Control
var screen: String = "splash"
var paused_run := false
var game_over := false
var distance := 0.0
var run_coins := 0
var score := 0
var speed := 11.0
var swipe_start := Vector2.ZERO
var swiping := false
var hud_label: Label
var toast_label: Label
var char_index := 0
var preview_character := 0
var settings_from_pause := false
var elapsed := 0.0
var pursuer: Node3D
var style_score := 0
var near_miss_combo := 0
var chase_pressure := 0.0
var current_route := "CITY RUN"
var current_district := "Old Town"
var route_label: Label

func _ready() -> void:
	save_data = SaveData.data
	_apply_settings()
	AudioManager.apply_settings(bool(save_data.get("muted", false)), float(save_data.get("sfx", 0.8)))
	_build_world()
	city_environment.obstacle_hit.connect(_on_obstacle_hit)
	city_environment.plane_ride_started.connect(_on_plane_ride_started)
	city_environment.coin_collected.connect(_on_coin_collected)
	city_environment.near_miss.connect(_on_near_miss)
	city_environment.route_chosen.connect(_on_route_chosen)
	_build_ui()
	_show_splash()
	get_tree().paused = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and screen == "game" and not game_over:
		_pause_game()

func _apply_settings() -> void:
	var fps: int = int(save_data.get("fps", 0))
	Engine.max_fps = 30 if fps == 30 else (60 if fps == 60 else 0)
	var quality: int = int(save_data.get("graphics", 1))	
	get_viewport().scaling_3d_scale = 0.75 if quality == 0 else (0.9 if quality == 1 else 1.0)

func _save() -> void:
	SaveData.data = save_data
	SaveData.save()

func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#31577d")
	sky_mat.sky_horizon_color = Color("#f5bb82")
	sky_mat.ground_bottom_color = Color("#182c40")
	sky_mat.ground_horizon_color = Color("#ca916d")
	sky.sky_material = sky_mat
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#b9d8e8")
	e.ambient_light_energy = 0.65
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.fog_enabled = true
	e.fog_light_color = Color("#c9b6a1")
	e.fog_density = 0.0022
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, -25, 0)
	sun.light_color = Color("#ffe0b1")
	sun.light_energy = 1.15
	sun.shadow_enabled = false
	add_child(sun)
	camera = Camera3D.new()
	camera.position = Vector3(0, RUN_CAMERA_HEIGHT, RUN_CAMERA_TRAIL)
	camera.rotation_degrees = Vector3(-16.7, 0, 0)
	camera.current = true
	add_child(camera)
	city_environment = CITY_SCENE.instantiate() as CityEnvironment
	add_child(city_environment)

func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	ui_root = Control.new()
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(ui_root)

func _clear_ui() -> void:
	for child in ui_root.get_children(): child.queue_free()

func _label(parent: Control, text: String, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l

func _button(parent: Control, text: String, callback: Callable, width := 220.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 54)
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", Color("#182638"))
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#ffc36e")
	style.corner_radius_top_left = 16
	style.corner_radius_top_right = 16
	style.corner_radius_bottom_left = 16
	style.corner_radius_bottom_right = 16
	style.content_margin_left = 18
	style.content_margin_right = 18
	b.add_theme_stylebox_override("normal", style)
	var hover := style.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#ffdc9c")
	b.add_theme_stylebox_override("hover", hover)
	b.pressed.connect(_on_button_pressed.bind(callback))
	parent.add_child(b)
	return b

func _on_button_pressed(callback: Callable) -> void:
	AudioManager.play_ui()
	callback.call()

func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.12, 0.19, 0.9)
	style.corner_radius_top_left = 22
	style.corner_radius_top_right = 22
	style.corner_radius_bottom_left = 22
	style.corner_radius_bottom_right = 22
	p.add_theme_stylebox_override("panel", style)
	p.set_anchors_preset(Control.PRESET_CENTER)
	var view_size := get_viewport().get_visible_rect().size
	p.size = Vector2(minf(520.0, view_size.x - 32.0), minf(600.0, view_size.y - 32.0))
	p.position = -p.size * 0.5
	return p

func _center_screen(title: String) -> VBoxContainer:
	_clear_ui()
	var p := _panel()
	ui_root.add_child(p)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 13)
	p.add_child(box)
	_label(box, title, 38, Color("#ffd18c"))
	return box

func _show_splash() -> void:
	screen = "splash"
	_clear_ui()
	var title := _label(ui_root, "RUNWILD", 64, Color("#ffd18c"))
	title.set_anchors_preset(Control.PRESET_CENTER)
	title.position = Vector2(-210, -70)
	title.size = Vector2(420, 80)
	var sub := _label(ui_root, "CHASE THE UNKNOWN  ·  WILDLIGHT GAMES", 18, Color("#e9f3eb"))
	sub.set_anchors_preset(Control.PRESET_CENTER)
	sub.position = Vector2(-260, 15)
	sub.size = Vector2(520, 42)
	var timer := get_tree().create_timer(1.5)
	timer.timeout.connect(_show_home)

func _show_home() -> void:
	screen = "home"
	if is_instance_valid(pursuer): pursuer.queue_free()
	pursuer = null
	city_environment.show_home()
	get_tree().paused = false
	_build_avatar()
	_clear_ui()
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(root)
	var title := _label(root, "RUNWILD", 54, Color("#ffd18c"))
	title.position = Vector2(38, 16); title.size = Vector2(410, 72); title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var tag := _label(root, "CHASE THE UNKNOWN", 17, Color("#ffffff"))
	tag.position = Vector2(43, 78); tag.size = Vector2(310, 36); tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var profile := _label(root, "LEVEL 1     ◈ %d" % int(save_data["coins"]), 22, Color("#fff0ce"))
	profile.anchor_left = 1; profile.anchor_right = 1; profile.offset_left = -330; profile.offset_right = -24; profile.offset_top = 24; profile.offset_bottom = 74
	var buttons := VBoxContainer.new()
	buttons.anchor_left = 1; buttons.anchor_right = 1; buttons.anchor_top = 0.5; buttons.anchor_bottom = 0.5
	buttons.offset_left = -275; buttons.offset_right = -38; buttons.offset_top = -165; buttons.offset_bottom = 190
	buttons.add_theme_constant_override("separation", 10)
	root.add_child(buttons)
	_button(buttons,"PLAY",_start_run,230)
	_button(buttons,"CHARACTERS",_show_characters,230)
	_button(buttons,"MISSIONS",_show_missions,230)
	_button(buttons,"SETTINGS",_show_settings,230)
	var daily := _label(root, "CITY RUN  •  FIRST LIGHT", 18, Color("#ffe1b3"))
	daily.position = Vector2(30, 0); daily.anchor_top = 1; daily.anchor_bottom = 1; daily.offset_top = -66; daily.offset_bottom = -22; daily.size.x = 460; daily.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

func _build_avatar() -> void:
	if is_instance_valid(runner): runner.queue_free()
	runner = PLAYER_SCRIPT.new()
	runner.name = "ShowcaseRunner"
	runner.position = Vector3(-2.0, 0.0, 0.0)
	runner.set_physics_process(false)
	add_child(runner)
	_set_character_palette(runner)
	camera.position = Vector3(0, 4.5, 8.5)
	camera.look_at(Vector3(0, 1.0, -5))

func _set_character_palette(target: CharacterBody3D) -> void:
	var palettes: Array = [[Color("#ffb24a"),Color("#31d6c4")],[Color("#e87979"),Color("#f7d66d")],[Color("#a28bdf"),Color("#69d5df")]]
	var palette: Array = palettes[clampi(int(save_data.get("character", 0)),0,2)]
	target.set_palette(palette[0], palette[1])

func _show_characters() -> void:
	var first_open := screen != "characters"
	screen = "characters"
	var box := _center_screen("RUNNERS")
	if first_open: preview_character = clampi(int(save_data.get("character", 0)),0,2)
	var index := preview_character
	var names := ["NOVA  ·  Trailblazer", "KITO  ·  Street artist", "SAGE  ·  Cloud chaser"]
	_label(box, names[index], 24)
	_label(box, "Three original city runners. Each brings a new color to the chase.", 15, Color("#d6e3e8"))
	_button(box, "← PREVIOUS", func(): _change_character(-1), 230)
	_button(box, "NEXT →", func(): _change_character(1), 230)
	var unlock: Array = save_data.get("unlocked", [0])
	if index in unlock:
		_button(box, "EQUIPPED" if int(save_data["character"]) == index else "SELECT RUNNER", func(): _equip_character(index), 230)
	else:
		_button(box, "UNLOCK · 150 ◈", func(): _unlock_character(index), 230)
	_button(box, "BACK", _show_home, 230)

func _change_character(delta: int) -> void:
	preview_character = posmod(preview_character + delta,3)
	_show_characters()

func _equip_character(index: int) -> void:
	save_data["character"] = index
	_save()
	_show_characters()

func _unlock_character(index: int) -> void:
	var unlock: Array = save_data.get("unlocked", [0])
	if int(save_data["coins"]) >= 150:
		save_data["coins"] = int(save_data["coins"]) - 150
		unlock.append(index)
		save_data["unlocked"] = unlock
		save_data["character"] = index
		preview_character = index
		_save()
	_show_characters()

func _show_missions() -> void:
	screen = "missions"
	var box := _center_screen("CITY CHALLENGES")
	var m: Dictionary = save_data.get("missions", {})
	_label(box,"Run 500 m  ·  %d / 500" % int(m.get("distance",0)),19)
	_label(box,"Collect 25 coins  ·  %d / 25" % int(m.get("coins",0)),19)
	_label(box,"Jump 10 times  ·  %d / 10" % int(m.get("jumps",0)),19)
	if not ("coins" in m.get("claimed", [])) and int(m.get("coins",0)) >= 25:
		_button(box,"CLAIM 50 ◈",func(): _claim_mission("coins",50),230)
	else:
		_label(box,"Coin challenge reward: 50 ◈",16,Color("#d6e3e8"))
	if not ("distance" in m.get("claimed", [])) and int(m.get("distance",0)) >= 500:
		_button(box,"CLAIM 100 ◈",func(): _claim_mission("distance",100),230)
	if not ("jumps" in m.get("claimed", [])) and int(m.get("jumps",0)) >= 10:
		_button(box,"CLAIM 75 ◈",func(): _claim_mission("jumps",75),230)
	_button(box,"BACK",_show_home,230)

func _claim_mission(key: String, reward: int) -> void:
	var m: Dictionary = save_data.get("missions", {})
	var claimed: Array = m.get("claimed", [])
	if key in claimed: return
	claimed.append(key); m["claimed"] = claimed; save_data["missions"] = m
	save_data["coins"] = int(save_data["coins"]) + reward
	_save(); _show_missions()

func _show_settings() -> void:
	screen = "settings"
	var box := _center_screen("SETTINGS")
	_button(box,"GRAPHICS: " + ["LOW","MEDIUM","HIGH"][int(save_data["graphics"])],func():
		save_data["graphics"] = (int(save_data["graphics"])+1)%3
		_apply_settings(); _save(); _show_settings(),230)
	_button(box,"FRAME RATE: " + ("AUTO" if int(save_data["fps"]) == 0 else str(save_data["fps"])),func():
		var values := [0,30,60]
		save_data["fps"] = values[(values.find(int(save_data["fps"]))+1)%values.size()]
		_apply_settings(); _save(); _show_settings(),230)
	_button(box,"SFX VOLUME: %d%%" % int(float(save_data.get("sfx",0.8))*100.0),func():
		var values: Array[float] = [0.2,0.4,0.6,0.8,1.0]
		var current := values.find(float(save_data.get("sfx",0.8)))
		save_data["sfx"] = values[(current+1)%values.size()]
		AudioManager.apply_settings(bool(save_data["muted"]), float(save_data["sfx"]))
		_save(); _show_settings(),230)
	_button(box,"SFX: " + ("MUTED" if bool(save_data["muted"]) else "ON"),func():
		save_data["muted"] = not bool(save_data["muted"])
		AudioManager.apply_settings(bool(save_data["muted"]), float(save_data.get("sfx", 0.8)))
		_save(); _show_settings(),230)
	_button(box,"SWIPE: " + str(int(save_data["sensitivity"])) + " PX",func():
		save_data["sensitivity"] = 52 if int(save_data["sensitivity"]) >= 92 else int(save_data["sensitivity"])+20
		_save(); _show_settings(),230)
	_button(box,"TUTORIAL: " + ("ON" if bool(save_data["tutorial"]) else "OFF"),func():
		save_data["tutorial"] = not bool(save_data["tutorial"])
		_save(); _show_settings(),230)
	_button(box,"BACK",_settings_back,230)

func _settings_back() -> void:
	if settings_from_pause:
		settings_from_pause=false
		paused_run=false
		if is_instance_valid(runner): runner.set_physics_process(true)
		_build_hud()
	else:
		_show_home()

func _build_game_world() -> void:
	city_environment.start_run()
	_build_pursuer()
	runner = PLAYER_SCRIPT.new()
	runner.name = "Runner"
	runner.position = Vector3.ZERO
	runner.run_speed = speed
	add_child(runner)
	_set_character_palette(runner)
	camera.position = Vector3(0, RUN_CAMERA_HEIGHT, RUN_CAMERA_TRAIL)
	camera.rotation = Vector3.ZERO
	camera.look_at(Vector3(0, 1, -RUN_CAMERA_LOOK_AHEAD))

func _build_pursuer() -> void:
	if is_instance_valid(pursuer): pursuer.queue_free()
	pursuer = city_environment.spawn_chaser_vehicle(self)
	if not is_instance_valid(pursuer):
		return
	pursuer.name = "ChasingMatatu"
	pursuer.position = Vector3(0, 0, 6.0)

func _on_obstacle_hit(body: Node3D) -> void:
	if body == runner and screen == "game" and not game_over and runner.crash_grace_left <= 0.0 and not runner.plane_ride_active:
		_finish_run()

func _on_plane_ride_started(body: Node3D, plane: Node3D) -> void:
	if body != runner or screen != "game" or game_over or not is_instance_valid(runner):
		return
	runner.call_deferred("start_plane_ride", plane)
	style_score += 350
	chase_pressure = maxf(0.0, chase_pressure - 0.2)
	_show_toast("PLANE LIFT  ·  +350 STYLE")

func _on_coin_collected(world_position: Vector3) -> void:
	if screen != "game" or game_over:
		return
	run_coins += 1
	AudioManager.play_coin()
	_spawn_coin_burst(world_position)
	if is_instance_valid(hud_label):
		var pulse := create_tween()
		hud_label.scale = Vector2(1.08, 1.08)
		pulse.tween_property(hud_label, "scale", Vector2.ONE, 0.18)

func _on_near_miss() -> void:
	near_miss_combo += 1
	if is_instance_valid(runner):
		runner.play_action_animation("Roll")
	style_score += 100 * near_miss_combo
	chase_pressure = maxf(0.0, chase_pressure - 0.32)
	_show_toast("CLOSE CALL  ·  x%d STYLE  +%d" % [near_miss_combo, 100 * near_miss_combo])

func _on_route_chosen(route_name: String, district_name: String) -> void:
	current_route = route_name
	current_district = district_name
	style_score += 250
	_show_toast("ROUTE: %s  ·  +250 STYLE" % route_name)

func _spawn_coin_burst(world_position: Vector3) -> void:
	var flash := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.22
	sphere.height = 0.44
	flash.mesh = sphere
	flash.position = world_position
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#ffd35b")
	material.emission_enabled = true
	material.emission = Color("#ffba3b")
	material.emission_energy_multiplier = 2.0
	flash.material_override = material
	add_child(flash)
	var burst := create_tween()
	burst.tween_property(flash, "scale", Vector3(2.2, 2.2, 2.2), 0.22)
	burst.tween_callback(flash.queue_free)

func _start_run() -> void:
	screen="game"; paused_run=false; game_over=false; distance=0; run_coins=0; score=0; speed=11; elapsed=0
	style_score=0; near_miss_combo=0; chase_pressure=0.0; current_route="CITY RUN"; current_district="Old Town"
	_build_game_world(); _build_hud()
	if bool(save_data.get("tutorial",true)) and not bool(save_data.get("tutorial_done",false)):
		_show_toast("SWIPE TO DODGE  ·  UP TO JUMP  ·  DOWN TO SLIDE")

func _build_hud() -> void:
	_clear_ui()
	var root := Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); ui_root.add_child(root)
	hud_label=_label(root,"DISTANCE  0 m       SCORE  0       ◈ 0       STYLE  0",20,Color("#ffffff")); hud_label.position=Vector2(22,14); hud_label.size=Vector2(850,50); hud_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	route_label=_label(root,"OLD TOWN  ·  CITY RUN",15,Color("#ffe0ad")); route_label.position=Vector2(24,58); route_label.size=Vector2(460,35); route_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	_button(root,"Ⅱ",_pause_game,68).set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	var pause_button := root.get_child(root.get_child_count()-1) as Button
	pause_button.position=Vector2(-92,18); pause_button.size=Vector2(68,58)
	if bool(save_data.get("tutorial",true)) and not bool(save_data.get("tutorial_done",false)):
		var tutorial := _label(root,"← / →  DODGE      ↑  JUMP      ↓  SLIDE      COLLECT THE GOLD",16,Color("#fff2d9"))
		tutorial.anchor_top=1; tutorial.anchor_bottom=1; tutorial.offset_top=-52; tutorial.offset_bottom=-15; tutorial.size.x=900; tutorial.position.x=25
		_button(root,"GOT IT",func(): save_data["tutorial_done"]=true; _save(); tutorial.queue_free(),110).set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)

func _show_toast(msg: String) -> void:
	if is_instance_valid(toast_label): toast_label.queue_free()
	toast_label=_label(ui_root,msg,18,Color("#fff0c5")); toast_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); toast_label.position=Vector2(-400,-90); toast_label.size=Vector2(800,45)

func _process(delta: float) -> void:
	if screen == "home" and is_instance_valid(runner):
		runner.visual.rotation.y = sin(Time.get_ticks_msec()*0.00035)*0.08
		camera.position.x = sin(Time.get_ticks_msec()*0.00018)*0.28
	elif screen == "game" and not paused_run and not game_over and is_instance_valid(runner):
		elapsed += delta
		distance = maxf(0.0,-runner.position.z)
		speed = minf(18.0,11.0+distance*0.012)
		runner.run_speed=speed
		chase_pressure = minf(1.0, chase_pressure + delta * 0.035)
		score=int(distance*10.0)+run_coins*25+style_score
		camera.position.x=lerpf(camera.position.x,runner.position.x*0.22,delta*2.0)
		camera.position.z=runner.position.z+RUN_CAMERA_TRAIL
		camera.position.y=RUN_CAMERA_HEIGHT + runner.position.y * 0.35
		camera.look_at(runner.position+Vector3(0,1,-RUN_CAMERA_LOOK_AHEAD))
		if is_instance_valid(pursuer):
			var target_gap := 3.8 + (1.0 - chase_pressure) * 3.2
			pursuer.position = pursuer.position.lerp(runner.position + Vector3(0, 0, target_gap), delta * (1.5 + chase_pressure))
			pursuer.position.x = lerpf(pursuer.position.x, runner.position.x * 0.65, delta * 1.2)
			pursuer.rotation.y = lerp_angle(pursuer.rotation.y, (runner.position.x - pursuer.position.x) * 0.08, delta * 2.0)
		if is_instance_valid(hud_label): hud_label.text="DISTANCE  %d m       SCORE  %d       ◈ %d       STYLE  %d" % [int(distance),score,run_coins,style_score]
		if is_instance_valid(route_label): route_label.text="%s  ·  %s  ·  HEAT %d%%" % [current_district.to_upper(), current_route, int(chase_pressure * 100.0)]
		_update_world()

func _update_world() -> void:
	city_environment.update_run(runner.position.z, get_process_delta_time(), runner.position.x)

func _finish_run() -> void:
	game_over=true; runner.play_action_animation("Roll"); runner.set_physics_process(false); get_tree().paused=false
	AudioManager.play_crash()
	_spawn_coin_burst(runner.global_position + Vector3(0, 1, 0))
	save_data["coins"]=int(save_data["coins"])+run_coins
	save_data["best_distance"]=maxi(int(save_data["best_distance"]),int(distance))
	save_data["best_score"]=maxi(int(save_data["best_score"]),score)
	var m: Dictionary=save_data.get("missions",{})
	m["distance"]=int(m.get("distance",0))+int(distance); m["coins"]=int(m.get("coins",0))+run_coins; m["jumps"]=int(m.get("jumps",0))+runner.jumps
	save_data["missions"]=m; _save()
	_show_game_over()

func _show_game_over() -> void:
	screen="game_over"; var box:=_center_screen("RUN COMPLETE")
	_label(box,"DISTANCE   %d m" % int(distance),24)
	_label(box,"SCORE   %d       COINS   %d" % [score,run_coins],20)
	_label(box,"BEST   %d m       TOP SCORE   %d" % [int(save_data["best_distance"]),int(save_data["best_score"])],16,Color("#d7e6eb"))
	_button(box,"RUN AGAIN",_start_run,230); _button(box,"HOME",_show_home,230)

func _pause_game() -> void:
	if screen != "game" or game_over: return
	if is_instance_valid(runner): runner.play_action_animation("Idle")
	paused_run=true; get_tree().paused=true
	var box:=_center_screen("PAUSED")
	box.process_mode=Node.PROCESS_MODE_ALWAYS
	_button(box,"RESUME",func(): get_tree().paused=false; paused_run=false; _build_hud(),230).process_mode=Node.PROCESS_MODE_ALWAYS
	_button(box,"RESTART",func(): get_tree().paused=false; _start_run(),230).process_mode=Node.PROCESS_MODE_ALWAYS
	_button(box,"SETTINGS",func():
		get_tree().paused=false
		settings_from_pause=true
		if is_instance_valid(runner): runner.set_physics_process(false)
		_show_settings(),230).process_mode=Node.PROCESS_MODE_ALWAYS
	_button(box,"HOME",func(): get_tree().paused=false; _show_home(),230).process_mode=Node.PROCESS_MODE_ALWAYS

func _unhandled_input(event: InputEvent) -> void:
	if screen == "game" and not paused_run and not game_over:
		if event.is_action_pressed("lane_left"): runner.move_lane(-1)
		elif event.is_action_pressed("lane_right"): runner.move_lane(1)
		elif event.is_action_pressed("jump"): runner.jump(); AudioManager.play_jump()
		elif event.is_action_pressed("slide"): runner.slide(); AudioManager.play_slide()
		elif event.is_action_pressed("pause"): _pause_game()
		elif event is InputEventScreenTouch:
			if event.pressed: swipe_start=event.position; swiping=true
			elif swiping:
				swiping=false
				var delta: Vector2=event.position-swipe_start
				var threshold:=float(save_data.get("sensitivity",72))
				if delta.length()>=threshold:
					if absf(delta.x)>absf(delta.y): runner.move_lane(1 if delta.x>0 else -1)
					elif delta.y<0: runner.jump(); AudioManager.play_jump()
					else: runner.slide(); AudioManager.play_slide()
