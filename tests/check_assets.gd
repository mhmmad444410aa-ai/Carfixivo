extends SceneTree
func _initialize() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/content.json"))
	if not data is Dictionary or data.get("cars",[]).size() != 11 or data.get("skies",[]).size() != 5:
		push_error("Missing expected content")
		quit(1)
		return
	for path in data["cars"]:
		var resource := load(path) as PackedScene
		if resource == null:
			push_error("Invalid car: "+str(path))
			quit(1)
			return
		var car := resource.instantiate()
		var wheel_count := 0
		var paint := false
		for n in car.find_children("*","Node3D",true,false):
			if str(n.name).to_lower().begins_with("wheel_"):
				wheel_count += 1
			if n is MeshInstance3D:
				for i in range(n.mesh.get_surface_count()):
					var m: Material = n.mesh.surface_get_material(i)
					if m != null and m.resource_name.to_lower().contains("paint"):
						paint = true
		car.free()
		if wheel_count < 4 or not paint:
			push_error("Vehicle lacks interactive wheel or paint parts: "+str(path))
			quit(1)
			return
	for path in data["skies"]:
		if not load(path) is Texture2D:
			push_error("Invalid panorama: "+str(path))
			quit(1)
			return
	print("Validated 11 interactive vehicles and five panoramas")
	quit(0)
