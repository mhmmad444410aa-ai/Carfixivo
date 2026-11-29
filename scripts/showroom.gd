extends Node3D

const MANIFEST = "res://assets/kenney_racing/vehicles.json"
const WORDS = {
	"en": ["Car showroom", "Previous", "Next", "Back", "Models not installed"],
	"ar": ["معرض السيارات", "السابق", "التالي", "رجوع", "النماذج غير مثبتة"],
	"pt": ["Exposição de carros", "Anterior", "Próximo", "Voltar", "Modelos não instalados"]
}
var vehicles: Array[String] = []
var index := 0
var platform: Node3D
var model: Node3D
var label: Label
var previous: Button
var following: Button
var choose: Button
var language := "en"

func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://progress.cfg") == OK:
		var saved := str(cfg.get_value("game", "language", "en"))
		if WORDS.has(saved):
			language = saved
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#9bd6ed")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.9
	world.environment = env
	add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45, -35, 0)
	light.light_energy = 1.4
	add_child(light)
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(6, 4, 7)
	camera.look_at(Vector3(0, 0.8, 0))
	camera.current = true
	var base := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 3.0
	disc.bottom_radius = 3.2
	disc.height = 0.32
	base.mesh = disc
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#ecf6fa")
	base.material_override = mat
	base.position.y = -0.16
	add_child(base)
	platform = Node3D.new()
	add_child(platform)
	build_ui()
	if FileAccess.file_exists(MANIFEST):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
		if parsed is Array:
			for path in parsed:
				if path is String and ResourceLoader.exists(path, "PackedScene"):
					vehicles.append(path)
	show_model()

func build_ui() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var root := Control.new()
	canvas.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label = Label.new()
	root.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = 18
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 36)
	label.modulate = Color("#173d59")
	var row := HBoxContainer.new()
	root.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	row.offset_left = 24
	row.offset_right = -24
	row.offset_top = -92
	row.offset_bottom = -16
	row.add_theme_constant_override("separation", 12)
	if language == "ar":
		row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	var words: Array = WORDS[language]
	previous = make_button(row, words[1], step.bind(-1))
	make_button(row, words[3], back)
	choose = make_button(row, {"en":"Use car","ar":"اختر السيارة","pt":"Usar carro"}[language], select_car)
	following = make_button(row, words[2], step.bind(1))

func make_button(row: HBoxContainer, title: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 27)
	button.pressed.connect(callback)
	row.add_child(button)
	return button

func show_model() -> void:
	if is_instance_valid(model):
		platform.remove_child(model)
		model.queue_free()
		model = null
	var words: Array = WORDS[language]
	choose.disabled = vehicles.is_empty()
	previous.disabled = vehicles.size() < 2
	following.disabled = vehicles.size() < 2
	if vehicles.is_empty():
		label.text = words[0] + " • " + words[4]
		return
	var packed := load(vehicles[index]) as PackedScene
	if packed == null:
		label.text = words[4]
		return
	model = packed.instantiate() as Node3D
	if model == null:
		label.text = words[4]
		return
	platform.rotation.y = 0.0
	platform.add_child(model)
	var bounds := AABB()
	var first := true
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		var relative := platform.global_transform.affine_inverse() * mesh.global_transform
		var b: AABB = relative * mesh.get_aabb()
		bounds = b if first else bounds.merge(b)
		first = false
	var span := maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
	if span > 0.001:
		var factor := 4.3 / span
		model.scale *= factor
		var centre := bounds.get_center()
		model.position -= Vector3(centre.x, bounds.position.y, centre.z) * factor
	label.text = words[0] + "   " + str(index + 1) + " / " + str(vehicles.size())

func step(amount: int) -> void:
	if not vehicles.is_empty():
		index = posmod(index + amount, vehicles.size())
		show_model()

func _process(delta: float) -> void:
	if is_instance_valid(platform):
		platform.rotate_y(delta * 0.45)

func select_car() -> void:
	if vehicles.is_empty():
		return
	var cfg := ConfigFile.new()
	cfg.load("user://progress.cfg")
	cfg.set_value("game", "vehicle", vehicles[index])
	cfg.set_value("game", "language", language)
	if cfg.save("user://progress.cfg") == OK:
		back()

func back() -> void:
	get_tree().change_scene_to_file("res://scenes/Garage.tscn")
