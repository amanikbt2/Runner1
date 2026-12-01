extends SceneTree

func _initialize() -> void:
	call_deferred("run_checks")

func run_checks() -> void:
	var save_manager: Node = root.get_node("SaveData")
	var original_save: Dictionary = save_manager.data.duplicate(true)
	var save_existed := FileAccess.file_exists("user://runwild_save.json")
	_check_scene_catalog()
	_check_arrow_bindings()
	var main_scene: PackedScene = load("res://scenes/boot/main.tscn")
	assert(main_scene != null, "Boot scene must load")
	var game: Node = main_scene.instantiate()
	root.add_child(game)
	await process_frame
	assert(game.city_environment.name == "City", "Loaded environment must be labeled City")
	game._show_home()
	game.save_data["sfx"] = 0.8
	game.save_data["muted"] = false
	root.get_node("AudioManager").apply_settings(false, 0.8)
	game._show_settings()
	assert(game.screen == "settings")
	var volume_button: Button
	for child: Node in game.ui_root.find_children("*", "Button", true, false):
		if child is Button and (child as Button).text.begins_with("SFX VOLUME"):
			volume_button = child as Button
			break
	assert(volume_button != null, "Settings should expose actual SFX volume control")
	volume_button.pressed.emit()
	assert(float(game.save_data["sfx"]) == 1.0 and float(root.get_node("AudioManager").sfx_volume) == 1.0)
	game._show_characters()
	assert(game.screen == "characters")
	game._change_character(1)
	assert(int(game.save_data["character"]) == 0, "Browsing must not equip a runner")
	game._show_missions()
	assert(game.screen == "missions")
	game._show_home()
	game._start_run()
	await process_frame
	assert(game.screen == "game")
	assert(game.city_environment.run_track != null)
	assert(game.city_environment.run_track.obstacles.size() >= 8)
	assert(game.city_environment.run_track.coins.size() > 0)
	var traffic: Area3D
	for obstacle: Area3D in game.city_environment.run_track.obstacles:
		if bool(obstacle.get_meta("traffic", false)):
			traffic = obstacle
			break
	assert(traffic != null, "At least one traffic vehicle should be in the starter patterns")
	var traffic_z := traffic.position.z
	game.city_environment.update_run(-100.0, 0.1)
	assert(traffic.position.z < traffic_z, "Traffic should move predictably")
	for frame_index in range(3):
		await physics_frame
	game.runner.jump()
	await physics_frame
	assert(game.runner.jumps == 1, "Buffered jump must launch from the road")
	assert(game.runner.velocity.y > 0.0, "Jump must apply upward velocity")
	game.runner.position.y = 0.0
	game.runner.velocity.y = 0.0
	await physics_frame
	game.runner.slide()
	assert(game.runner.slides == 1)
	game._on_coin_collected(Vector3(0, 1, -5))
	assert(game.run_coins == 1, "Collecting a coin must update run total")
	for simulated_z in range(-120, -1800, -20):
		game.city_environment.update_run(float(simulated_z), 0.016)
	assert(game.city_environment.run_track.road_floor.position.z < -2500.0, "Road slab should recycle")
	assert(game.city_environment.run_track.scenery.size() <= 10, "City block count should stay bounded")
	game._pause_game()
	assert(game.paused_run)
	game.get_tree().paused = false
	game.paused_run = false
	game._start_run()
	assert(game.runner.lane == 1 and game.run_coins == 0, "Restart must reset run state")
	game.distance = 23.0
	game._finish_run()
	assert(game.screen == "game_over")
	assert(int(game.save_data["best_distance"]) >= 23)
	game._show_home()
	assert(game.screen == "home")
	await process_frame
	game.queue_free()
	root.get_node("AudioManager").stop_all()
	for cleanup_frame in range(3):
		await process_frame
		await physics_frame
	save_manager.data = original_save
	if save_existed:
		save_manager.save()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://runwild_save.json"))
	print("RUNWILD_HEADLESS_SMOKE_OK")
	quit(0)

func _check_scene_catalog() -> void:
	var file := FileAccess.open("res://game_info.json", FileAccess.READ)
	assert(file != null, "Root game_info.json must exist")
	var data: Variant = JSON.parse_string(file.get_as_text())
	assert(data is Dictionary)
	assert(data.get("scenes", []) == ["city"], "Only City should currently be listed")
	var city: PackedScene = load("res://scenes/environment/city.tscn")
	assert(city != null)

func _check_arrow_bindings() -> void:
	var actions: Dictionary = {"lane_left": KEY_LEFT, "lane_right": KEY_RIGHT, "jump": KEY_UP, "slide": KEY_DOWN}
	for action: String in actions:
		var key := InputEventKey.new()
		key.physical_keycode = actions[action]
		assert(InputMap.action_has_event(action, key), "Expected arrow key mapping for %s" % action)
