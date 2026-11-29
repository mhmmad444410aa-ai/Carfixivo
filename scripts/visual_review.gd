extends Node3D

var world: Node3D
var vehicle: Node3D
var camera: Camera3D
var cars: Array = []
var index := 0
var name_label: Label
var output_path := ""
var view_mode := 0
var ui: Control

func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://review_assets/manifest.json"))
	if not parsed is Dictionary:
		push_error("Visual review content manifest missing")
		get_tree().quit(1)
		return
	cars = parsed.get("cars", [])
	if cars.size() != 3:
		push_error("Missing review cars")
		get_tree().quit(1)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			output_path = arg.trim_prefix("--capture=")
		if arg.begins_with("--view="):
			view_mode = int(arg.trim_prefix("--view="))
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#c4dce9")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#f2f5fc")
	environment.ambient_light_energy = 0.82
	var we := WorldEnvironment.new()
	we.environment = environment
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-49,-28,0)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	add_child(sun)
	var fill := OmniLight3D.new()
	fill.position = Vector3(-4,5,3)
	fill.omni_range = 24
	fill.light_energy = 2.0
	add_child(fill)
	var garage := load("res://review_assets/garage.glb") as PackedScene
	if garage == null:
		push_error("Garage could not import")
		get_tree().quit(1)
		return
	world = garage.instantiate() as Node3D
	add_child(world)
	camera = Camera3D.new()
	add_child(camera)
	camera.current = true
	camera.fov = 43
	build_ui()
	choose_car(0)
	show_view(view_mode)
	if not output_path.is_empty():
		await get_tree().process_frame
		await get_tree().create_timer(0.8).timeout
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		if image == null or image.is_empty() or image.save_png(output_path) != OK:
			push_error("Screenshot capture failed")
			get_tree().quit(1)
			return
		print("Rendered actual engine screenshot: ",output_path)
		get_tree().quit(0)

func select_bounds(node: Node3D) -> AABB:
	var b := AABB()
	var first := true
	for child in node.find_children("*","MeshInstance3D",true,false):
		var mesh := child as MeshInstance3D
		var part: AABB = (node.global_transform.affine_inverse()*mesh.global_transform)*mesh.get_aabb()
		b = part if first else b.merge(part)
		first = false
	return b

func choose_car(step: int) -> void:
	index = posmod(index+step,cars.size())
	if is_instance_valid(vehicle):
		remove_child(vehicle)
		vehicle.queue_free()
	var packed := load(cars[index]["path"]) as PackedScene
	if packed == null:
		push_error("Could not load car")
		get_tree().quit(1)
		return
	vehicle = packed.instantiate() as Node3D
	add_child(vehicle)
	var bounds := select_bounds(vehicle)
	var span := maxf(bounds.size.x,bounds.size.z)
	if span < 0.01:
		push_error("Car bounds invalid")
		get_tree().quit(1)
		return
	var factor := 3.8/span
	vehicle.scale *= factor
	# Front apron of the open-sided 16x12m scene, outside the central pit.
	vehicle.position = Vector3(-4.6,0.15,2.0)-Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*factor
	name_label.text = str(cars[index]["title"])+"   "+str(index+1)+" / "+str(cars.size())

func show_view(mode: int) -> void:
	view_mode = mode
	if mode == 0:
		camera.position = Vector3(13,13,18)
		camera.look_at(Vector3(0,1,-2))
		camera.fov = 43
	else:
		camera.position = Vector3(1.5,3.8,8.7)
		camera.look_at(Vector3(-4.0,0.9,1.5))
		camera.fov = 40

func style(color: Color, corner: int = 16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(corner)
	s.content_margin_left = 20
	s.content_margin_right = 20
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	return s

func make_button(row: Container, label: String, callback: Callable, primary: bool = false) -> void:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(155,68)
	b.add_theme_font_size_override("font_size",24)
	b.add_theme_color_override("font_color",Color("#ffffff"))
	b.add_theme_stylebox_override("normal",style(Color("#d57829") if primary else Color("#233c58")))
	b.add_theme_stylebox_override("hover",style(Color("#2f7184")))
	b.add_theme_stylebox_override("pressed",style(Color("#1b5164")))
	b.pressed.connect(callback)
	row.add_child(b)

func build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	layer.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var head := PanelContainer.new()
	ui.add_child(head)
	head.position = Vector2(24,18)
	head.custom_minimum_size = Vector2(440,90)
	head.add_theme_stylebox_override("panel",style(Color("#18324e")))
	var stack := VBoxContainer.new()
	head.add_child(stack)
	var title := Label.new()
	title.text = "CARFIXIVO  /  GARAGE"
	title.add_theme_font_size_override("font_size",32)
	stack.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Workshop visual review • not a release"
	subtitle.add_theme_font_size_override("font_size",18)
	subtitle.modulate = Color("#b3d6e9")
	stack.add_child(subtitle)
	var footer := PanelContainer.new()
	ui.add_child(footer)
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_left = 24
	footer.offset_right = -24
	footer.offset_top = -120
	footer.offset_bottom = -16
	footer.add_theme_stylebox_override("panel",style(Color("#18324e")))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",14)
	footer.add_child(row)
	make_button(row,"◀ Car",choose_car.bind(-1))
	name_label = Label.new()
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size",25)
	row.add_child(name_label)
	make_button(row,"Car ▶",choose_car.bind(1))
	make_button(row,"Workshop",show_view.bind(0))
	make_button(row,"Detail",show_view.bind(1),true)
