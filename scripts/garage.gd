extends Node3D

# Original geometry and interaction prototype; imported art is a later milestone.
const WORDS = {
	"en": ["CARFIXIVO", "Wash • Repair • Paint", "Tap brown dirt spots", "Replace wheel", "Paint", "Rotate", "New job", "Jobs", "Finish", "Great work!", "Repair the red wheel", "Choose a colour"],
	"ar": ["كارفيكسيفو", "غسيل • إصلاح • طلاء", "المس بقع الأوساخ البنية", "تبديل العجلة", "طلاء", "تدوير", "مهمة جديدة", "المهمات", "إنهاء", "عمل رائع!", "أصلح العجلة الحمراء", "اختر لوناً"],
	"pt": ["CARFIXIVO", "Lavar • Reparar • Pintar", "Toque nas manchas", "Trocar roda", "Pintar", "Girar", "Nova missão", "Missões", "Concluir", "Muito bem!", "Conserte a roda vermelha", "Escolha uma cor"]
}
const COLOURS = [Color("#29a8e7"), Color("#e85f67"), Color("#f7ba3b"), Color("#50b783"), Color("#8d73d5")]
var language: String = "en"
var completed: int = 0
var dirt: Array[Area3D] = []
var car: Node3D
var selected_vehicle := ""
var dirt_positions: Array[Vector3] = []
var original_wheel_material: Material
var body: MeshInstance3D
var wheel: MeshInstance3D
var paint_material: StandardMaterial3D
var fixed: bool = false
var painted: bool = false
var colour_index: int = 0
var target_yaw: float = 0.0
var header: Label
var status: Label
var score: Label
var repair_button: Button
var paint_button: Button
var rotate_button: Button
var new_button: Button
var finish_button: Button
var showroom_button: Button
var panel: HBoxContainer
var stage: int = 0
var job_done: bool = false

func _ready() -> void:
	load_progress()
	build_world()
	build_ui()
	reset_job()
	refresh()

func material(colour: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.roughness = 0.45
	return mat

func box_mesh(parent: Node3D, size: Vector3, pos: Vector3, colour: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.position = pos
	instance.material_override = material(colour)
	parent.add_child(instance)
	return instance

func build_world() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#c9e9f6")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#f1f6ff")
	env.ambient_light_energy = 0.9
	world.environment = env
	add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55, -30, 0)
	light.light_energy = 1.3
	add_child(light)
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(7.5, 5.8, 8.5)
	camera.look_at(Vector3(0, 0.85, 0))
	camera.fov = 45
	camera.current = true
	box_mesh(self, Vector3(16, 0.2, 14), Vector3(0,-0.15,0), Color("#d5e4eb"))
	box_mesh(self, Vector3(8, 0.12, 6), Vector3(0,0,0), Color("#7e9fb2"))
	box_mesh(self, Vector3(16, 4, 0.3), Vector3(0,1.9,-6), Color("#76b4cf"))
	for i in range(5):
		box_mesh(self, Vector3(1.3,0.2,0.6), Vector3(-5+i*2.5,2.8,-5.7), Color("#e9f8ff"))
	box_mesh(self, Vector3(2.5,1.1,1), Vector3(-5,0.55,-3), Color("#f5b64b"))
	box_mesh(self, Vector3(2.5,0.16,1.2), Vector3(-5,1.15,-3), Color("#476377"))
	car = Node3D.new()
	add_child(car)
	if try_imported_car():
		return
	body = box_mesh(car, Vector3(2.6,0.65,4.0), Vector3(0,0.9,0), COLOURS[0])
	paint_material = body.material_override as StandardMaterial3D
	box_mesh(car, Vector3(2.05,0.7,1.85), Vector3(0,1.55,-0.25), Color("#7cc9e8"))
	for side in [-1, 1]:
		for z in [-1.3, 1.3]:
			var tire := MeshInstance3D.new()
			var cylinder := CylinderMesh.new()
			cylinder.top_radius = 0.48
			cylinder.bottom_radius = 0.48
			cylinder.height = 0.38
			tire.mesh = cylinder
			tire.rotation_degrees.z = 90
			tire.position = Vector3(side*1.27,0.5,z)
			tire.material_override = material(Color("#303c48"))
			car.add_child(tire)
			if side == 1 and z == 1.3:
				wheel = tire
	for side in [-1, 1]:
		box_mesh(car, Vector3(0.55,0.23,0.12), Vector3(side*0.82,0.98,2.04), Color("#fff2a3"))
		box_mesh(car, Vector3(0.55,0.23,0.12), Vector3(side*0.82,0.98,-2.04), Color("#f55e66"))

func try_imported_car() -> bool:
	var file := "res://assets/kenney_racing/vehicles.json"
	if not FileAccess.file_exists(file):
		return false
	var list: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not list is Array or list.is_empty():
		return false
	var candidates: Array = list.duplicate()
	if selected_vehicle in candidates:
		candidates.erase(selected_vehicle)
		candidates.push_front(selected_vehicle)
	for path in candidates:
		var packed := load(path) as PackedScene
		if packed == null:
			continue
		var imported := packed.instantiate() as Node3D
		if imported == null:
			continue
		car.add_child(imported)
		var b := find_part(imported, "body")
		var tire := find_part(imported, "wheel-front-right")
		if b == null or tire == null:
			car.remove_child(imported)
			imported.free()
			continue
		var bounds := AABB()
		var first := true
		for child in imported.find_children("*", "MeshInstance3D", true, false):
			var mesh := child as MeshInstance3D
			var relative := car.global_transform.affine_inverse() * mesh.global_transform
			var part: AABB = relative * mesh.get_aabb()
			bounds = part if first else bounds.merge(part)
			first = false
		var span := maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
		if span <= 0.001:
			car.remove_child(imported)
			imported.free()
			continue
		var factor := 4.3 / span
		imported.scale *= factor
		var centre := bounds.get_center()
		imported.position -= Vector3(centre.x, bounds.position.y, centre.z) * factor
		body = b
		wheel = tire
		original_wheel_material = wheel.material_override
		paint_material = material(COLOURS[0])
		body.material_override = paint_material
		var relative := car.global_transform.affine_inverse() * body.global_transform
		var surface: AABB = relative * body.get_aabb()
		var p := surface.position
		var size := surface.size
		dirt_positions = [
			Vector3(p.x + size.x * 0.28, p.y + size.y + 0.04, p.z + size.z * 0.2),
			Vector3(p.x + size.x * 0.72, p.y + size.y + 0.04, p.z + size.z * 0.8),
			Vector3(p.x + size.x + 0.04, p.y + size.y * 0.48, p.z + size.z * 0.3),
			Vector3(p.x - 0.04, p.y + size.y * 0.48, p.z + size.z * 0.7),
			Vector3(p.x + size.x * 0.5, p.y + size.y * 0.55, p.z + size.z + 0.04)
		]
		selected_vehicle = str(path)
		return true
	return false

func find_part(root: Node3D, part_name: String) -> MeshInstance3D:
	for child in root.find_children("*", "MeshInstance3D", true, false):
		var cursor: Node = child
		while cursor != null and cursor != root:
			if str(cursor.name).to_lower().replace("_", "-") == part_name:
				return child as MeshInstance3D
			cursor = cursor.get_parent()
	return null

func build_ui() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var root := Control.new()
	canvas.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := VBoxContainer.new()
	root.add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 22
	top.offset_right = -22
	top.offset_top = 12
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header = Label.new()
	header.add_theme_font_size_override("font_size", 35)
	header.modulate = Color("#173d59")
	top.add_child(header)
	status = Label.new()
	status.add_theme_font_size_override("font_size", 26)
	status.modulate = Color("#173d59")
	top.add_child(status)
	score = Label.new()
	score.add_theme_font_size_override("font_size", 24)
	score.modulate = Color("#173d59")
	top.add_child(score)
	var language_row := HBoxContainer.new()
	top.add_child(language_row)
	for code in ["en","ar","pt"]:
		var b := Button.new()
		b.text = code.to_upper()
		b.custom_minimum_size = Vector2(65,48)
		b.pressed.connect(set_language.bind(code))
		language_row.add_child(b)
	panel = HBoxContainer.new()
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 18
	panel.offset_right = -18
	panel.offset_top = -100
	panel.offset_bottom = -18
	panel.add_theme_constant_override("separation", 10)
	repair_button = action_button(repair)
	paint_button = action_button(paint)
	rotate_button = action_button(rotate_car)
	finish_button = action_button(finish_job)
	new_button = action_button(reset_job)
	showroom_button = action_button(open_showroom)

func open_showroom() -> void:
	get_tree().change_scene_to_file("res://scenes/Showroom.tscn")

func action_button(callback: Callable) -> Button:
	var b := Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0,72)
	b.add_theme_font_size_override("font_size", 23)
	b.pressed.connect(callback)
	panel.add_child(b)
	return b

func reset_job() -> void:
	for patch in dirt:
		if is_instance_valid(patch):
			patch.queue_free()
	dirt.clear()
	fixed = false
	painted = false
	job_done = false
	stage = 0
	colour_index = 0
	paint_material.albedo_color = COLOURS[0]
	wheel.material_override = material(Color("#d8584e"))
	var locations := [Vector3(0.65,1.25,1.45),Vector3(-0.6,1.25,1.45),Vector3(1.32,0.95,0.55),Vector3(1.32,0.95,-0.7),Vector3(0.1,1.25,-1.65)]
	if not dirt_positions.is_empty():
		locations = dirt_positions.duplicate()
	for pos in locations:
		var patch := Area3D.new()
		patch.position = pos
		car.add_child(patch)
		var shape := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = 0.32
		shape.shape = sphere
		patch.add_child(shape)
		var visual := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.25
		sm.height = 0.5
		visual.mesh = sm
		visual.scale = Vector3(1,0.25,1)
		if pos.x > 1.2:
			visual.rotation_degrees.z = 90
		visual.material_override = material(Color("#87603f"))
		patch.add_child(visual)
		patch.input_event.connect(on_patch_input.bind(patch))
		dirt.append(patch)
	target_yaw = 0.0
	refresh()

func on_patch_input(_camera: Node, event: InputEvent, _pos: Vector3, _normal: Vector3, _index: int, patch: Area3D) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if patch in dirt:
			dirt.erase(patch)
			patch.queue_free()
			refresh()

func repair() -> void:
	if dirt.is_empty() and not job_done:
		fixed = true
		wheel.material_override = original_wheel_material if not dirt_positions.is_empty() else material(Color("#303c48"))
		refresh()

func paint() -> void:
	if fixed and not job_done:
		colour_index = (colour_index + 1) % COLOURS.size()
		paint_material.albedo_color = COLOURS[colour_index]
		painted = true
		refresh()

func rotate_car() -> void:
	target_yaw += PI / 2.0

func _process(delta: float) -> void:
	if is_instance_valid(car):
		car.rotation.y = move_toward(car.rotation.y,target_yaw,delta*3.0)

func finish_job() -> void:
	if dirt.is_empty() and fixed and painted and not job_done:
		job_done = true
		completed += 1
		save_progress()
		refresh()

func set_language(code: String) -> void:
	language = code
	save_progress()
	refresh()

func refresh() -> void:
	if not is_instance_valid(header):
		return
	var words: Array = WORDS[language]
	header.text = words[0] + "  •  " + words[1]
	score.text = words[7] + ": " + str(completed)
	if job_done:
		status.text = words[9]
	elif not dirt.is_empty():
		status.text = words[2] + " (" + str(dirt.size()) + ")"
	elif not fixed:
		status.text = words[10]
	else:
		status.text = words[11]
	repair_button.text = words[3]
	paint_button.text = words[4]
	rotate_button.text = words[5]
	new_button.text = words[6]
	finish_button.text = words[8]
	showroom_button.text = {"en":"Cars", "ar":"السيارات", "pt":"Carros"}[language]
	repair_button.disabled = not dirt.is_empty() or fixed or job_done
	paint_button.disabled = not fixed or job_done
	finish_button.disabled = not painted or job_done
	panel.layout_direction = Control.LAYOUT_DIRECTION_RTL if language == "ar" else Control.LAYOUT_DIRECTION_LTR
	header.layout_direction = panel.layout_direction
	status.layout_direction = panel.layout_direction

func load_progress() -> void:
	var config := ConfigFile.new()
	if config.load("user://progress.cfg") == OK:
		completed = maxi(0,int(config.get_value("game","completed",0)))
		selected_vehicle = str(config.get_value("game","vehicle",""))
		var saved := str(config.get_value("game","language","en"))
		if WORDS.has(saved):
			language = saved

func save_progress() -> void:
	var config := ConfigFile.new()
	config.set_value("game","completed",completed)
	config.set_value("game","language",language)
	config.set_value("game","vehicle",selected_vehicle)
	config.save("user://progress.cfg")
