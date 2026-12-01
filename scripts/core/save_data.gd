extends Node

const PATH := "user://runwild_save.json"
var data: Dictionary = {
	"coins": 0, "best_distance": 0, "best_score": 0, "character": 0,
	"unlocked": [0], "graphics": 1, "fps": 0, "sensitivity": 72,
	"music": 0.6, "sfx": 0.8, "muted": false, "tutorial": true,
	"missions": {"distance": 0, "coins": 0, "jumps": 0, "claimed": []}, "tutorial_done": false
}

func _ready() -> void:
	load_data()

func load_data() -> void:
	if not FileAccess.file_exists(PATH): return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null: return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		for key: Variant in data:
			if parsed.has(key): data[key] = parsed[key]

func save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null: f.store_string(JSON.stringify(data))

func add_coins(amount: int) -> void:
	data["coins"] = int(data.get("coins", 0)) + amount
	save()
