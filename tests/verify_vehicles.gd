extends SceneTree

func _initialize() -> void:
	var file := "res://assets/kenney_racing/vehicles.json"
	if not FileAccess.file_exists(file):
		push_error("Missing vehicle manifest")
		quit(1)
		return
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not paths is Array or paths.size() < 2:
		push_error("Invalid vehicle manifest")
		quit(1)
		return
	for path in paths:
		var scene := load(path) as PackedScene
		if scene == null:
			push_error("Unimportable vehicle: " + str(path))
			quit(1)
			return
		var node := scene.instantiate()
		if not node is Node3D:
			node.free()
			push_error("Expected 3D vehicle: " + str(path))
			quit(1)
			return
		node.free()
	print("Validated ", paths.size(), " vehicle scenes")
	quit(0)
