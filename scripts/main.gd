extends Node3D

const PALETTE = ["#f6b944","#ef6574","#40b4cc","#76ce86","#9a84eb","#ff8e50","#f0f6fa","#35526e","#d9a1df","#fbe66d"]
const TEXT = {
	"en": ["CARFIXIVO","YOUR DREAM GARAGE","Start a job","Cars","Workshop","Language","Wash","Wheels","Paint","Delivery","Home","Drag over the dirt","Tap highlighted wheels","Choose a paint colour","Drive through the gates","Great job!","Next job","Left","Right","Go","Stop","Coins","Back","Choose workshop","Choose car","Progress","Try again","Use car"],
	"ar": ["كارفيكسيفو","ورشتك المميزة","ابدأ مهمة","السيارات","الورشة","اللغة","غسيل","عجلات","طلاء","تسليم","الرئيسية","مرر إصبعك على الأوساخ","المس العجلات المميزة","اختر لون الطلاء","قد السيارة عبر البوابات","عمل رائع!","مهمة جديدة","يسار","يمين","انطلاق","توقف","العملات","رجوع","اختر الورشة","اختر السيارة","التقدم","حاول مجدداً","استخدم السيارة"],
	"pt": ["CARFIXIVO","SUA OFICINA DOS SONHOS","Começar","Carros","Oficina","Idioma","Lavar","Rodas","Pintar","Entrega","Início","Passe o dedo sobre a sujeira","Toque nas rodas marcadas","Escolha uma cor","Passe pelos portões","Muito bem!","Nova missão","Esquerda","Direita","Avançar","Parar","Moedas","Voltar","Escolher oficina","Escolher carro","Progresso","Tente novamente","Usar carro"]
}
var cars: Array = []
var skies: Array = []
var language := "en"
var car_index := 0
var site := 0
var coins := 0
var jobs := 0
var phase := -1
var car: Node3D
var paint_mesh: MeshInstance3D
var paint_surface := -1
var paint_mat: StandardMaterial3D
var wheels: Array[Node3D] = []
var wheel_origins: Array[Vector3] = []
var dirty: Array[MeshInstance3D] = []
var wheel_marks: Array[MeshInstance3D] = []
var wheel_step: Array[int] = []
var room: Node3D
var track: Node3D
var camera: Camera3D
var env: Environment
var root_ui: Control
var top: Label
var hint: Label
var progress: ProgressBar
var bar: HBoxContainer
var extra: VBoxContainer
var dragging := false
var yaw_goal := 0.0
var drive_speed := 0.0
var target_lane := 0
var gates: Array[Node3D] = []
var passed := 0
var distance := 0.0
var theme_ui: Theme
var rng := RandomNumberGenerator.new()
var selected_colour := 0
var feedback: Label

func _ready() -> void:
	rng.randomize()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/content.json"))
	if parsed is Dictionary:
		cars = parsed.get("cars", [])
		skies = parsed.get("skies", [])
	load_save()
	build_world()
	build_ui()
	if not cars.is_empty():
		spawn_car()
	home()

func trw(n: int) -> String:
	return TEXT[language][n]

func mat(c: Color, rough: float = 0.65) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

func block(parent: Node3D, size: Vector3, p: Vector3, col: Color) -> MeshInstance3D:
	var x := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	x.mesh = b
	x.material_override = mat(col)
	x.position = p
	parent.add_child(x)
	return x

func build_world() -> void:
	var e := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#4a7788")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#e6f6ff")
	env.ambient_light_energy = 0.75
	e.environment = env
	add_child(e)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-52,-35,0)
	key.light_energy = 1.3
	key.shadow_enabled = true
	add_child(key)
	var fill := OmniLight3D.new()
	fill.position = Vector3(-3,4,2)
	fill.light_color = Color("#89e9ed")
	fill.omni_range = 12
	fill.light_energy = 1.0
	add_child(fill)
	camera = Camera3D.new()
	add_child(camera)
	camera.current = true
	camera.fov = 39
	room = Node3D.new()
	add_child(room)
	block(room,Vector3(14,.18,12),Vector3(0,-.12,0),Color("#43566b"))
	for i in range(-3,4):
		block(room,Vector3(.045,.025,12),Vector3(i*2,-.015,0),Color("#7b91a1"))
	for i in range(-2,3):
		block(room,Vector3(14,.025,.045),Vector3(0,-.015,i*2),Color("#7b91a1"))
	block(room,Vector3(6.2,.12,4.5),Vector3(0,.025,0),Color("#28394d"))
	for x in [-3.0,3.0]:
		block(room,Vector3(.16,.14,4.5),Vector3(x,.09,0),Color("#f5bd43"))
		block(room,Vector3(.24,3.6,.24),Vector3(x,1.8,-2.4),Color("#2baaa4"))
	block(room,Vector3(6.4,.23,.3),Vector3(0,3.55,-2.4),Color("#2baaa4"))
	for x in [-4.8,4.8]:
		block(room,Vector3(1.5,1.15,1),Vector3(x,.575,-2.6),Color("#da745a"))
		for j in range(3):
			block(room,Vector3(1.25,.05,.05),Vector3(x,.35+j*.3,-2.07),Color("#dce5e7"))
		block(room,Vector3(1.65,.13,1.1),Vector3(x,1.2,-2.6),Color("#24354a"))
		for j in range(4):
			block(room,Vector3(.2,.32,.25),Vector3(x-.5+j*.32,1.44,-2.6),Color(PALETTE[j]))
	set_site()
	garage_camera()

func set_site() -> void:
	if skies.is_empty():
		return
	var p: String = skies[site % skies.size()]
	if ResourceLoader.exists(p):
		var pan := PanoramaSkyMaterial.new()
		pan.panorama = load(p) as Texture2D
		var sky := Sky.new()
		sky.sky_material = pan
		sky.radiance_size = Sky.RADIANCE_SIZE_128
		env.sky = sky
		env.background_mode = Environment.BG_SKY

func garage_camera() -> void:
	camera.position = Vector3(5.2,3.4,6.8)
	camera.look_at(Vector3(0,1.0,0))

func spawn_car() -> void:
	clear_markers()
	if is_instance_valid(car):
		remove_child(car)
		car.queue_free()
	wheels.clear()
	wheel_origins.clear()
	wheel_step.clear()
	paint_mesh = null
	paint_surface = -1
	paint_mat = null
	var packed := load(cars[car_index % cars.size()]) as PackedScene
	if packed == null:
		return
	car = packed.instantiate() as Node3D
	add_child(car)
	var bounds := AABB()
	var first := true
	for n in car.find_children("*","MeshInstance3D",true,false):
		var mesh := n as MeshInstance3D
		var relative := car.global_transform.affine_inverse() * mesh.global_transform
		var b: AABB = relative * mesh.get_aabb()
		bounds = b if first else bounds.merge(b)
		first = false
		for surf in range(mesh.mesh.get_surface_count()):
			var material := mesh.mesh.surface_get_material(surf)
			if material != null and material.resource_name.to_lower().contains("paint"):
				paint_mesh = mesh
				paint_surface = surf
	for n in car.find_children("*","Node3D",true,false):
		if str(n.name).to_lower().begins_with("wheel_"):
			wheels.append(n as Node3D)
			wheel_origins.append(n.position)
			wheel_step.append(0)
	var span := maxf(bounds.size.z,maxf(bounds.size.x,bounds.size.y))
	if span > .001:
		var factor := 5.1 / span
		car.scale *= factor
		car.position -= Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*factor
		car.position.y += .09
	yaw_goal = 0
	if paint_mesh != null:
		paint_mat = mat(Color(PALETTE[selected_colour]),.28)
		paint_mesh.set_surface_override_material(paint_surface,paint_mat)

func rounded(c: Color, r: int, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.set_border_width_all(2)
	s.border_color = border
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s

func build_ui() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	root_ui = Control.new()
	canvas.add_child(root_ui)
	root_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme_ui = Theme.new()
	theme_ui.default_font_size = 24
	theme_ui.set_stylebox("normal","Button",rounded(Color("#20374e"),18,Color("#4c738a")))
	theme_ui.set_stylebox("hover","Button",rounded(Color("#247a86"),18,Color("#8ee2d5")))
	theme_ui.set_stylebox("pressed","Button",rounded(Color("#167f73"),18,Color("#d4fff2")))
	theme_ui.set_stylebox("disabled","Button",rounded(Color("#566478"),18,Color("#607082")))
	root_ui.theme = theme_ui
	var head := PanelContainer.new()
	root_ui.add_child(head)
	head.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	head.offset_left = 20
	head.offset_right = -20
	head.offset_top = 15
	head.add_theme_stylebox_override("panel",rounded(Color("#182c42"),20,Color("#4b8799")))
	top = Label.new()
	top.add_theme_font_size_override("font_size",29)
	head.add_child(top)
	hint = Label.new()
	root_ui.add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hint.offset_top = 88
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_shadow_color",Color("#172b40"))
	hint.add_theme_constant_override("shadow_offset_x",2)
	hint.add_theme_constant_override("shadow_offset_y",2)
	progress = ProgressBar.new()
	root_ui.add_child(progress)
	progress.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	progress.offset_left = -175
	progress.offset_right = 175
	progress.offset_top = 128
	progress.offset_bottom = 149
	progress.show_percentage = false
	feedback = Label.new()
	root_ui.add_child(feedback)
	feedback.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	feedback.offset_left = -220
	feedback.offset_right = 220
	feedback.offset_top = -160
	feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback.add_theme_font_size_override("font_size",35)
	bar = HBoxContainer.new()
	root_ui.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 20
	bar.offset_right = -20
	bar.offset_top = -90
	bar.offset_bottom = -15
	bar.add_theme_constant_override("separation",10)
	extra = VBoxContainer.new()
	root_ui.add_child(extra)
	extra.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	extra.offset_left = -205
	extra.offset_right = -18
	extra.offset_top = -135
	extra.offset_bottom = 135
	extra.add_theme_constant_override("separation",10)

func clear_buttons() -> void:
	for row in [bar,extra]:
		for child in row.get_children():
			row.remove_child(child)
			child.queue_free()
	feedback.text = ""
	bar.layout_direction = Control.LAYOUT_DIRECTION_RTL if language == "ar" else Control.LAYOUT_DIRECTION_LTR

func button(container: Container, txt: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0,60)
	b.pressed.connect(action)
	container.add_child(b)
	return b

func heading(title: String, detail: String, percent: float = 0) -> void:
	top.text = trw(0)+"  |  "+title+"     ★ "+str(coins)+"  •  "+str(jobs)
	top.layout_direction = bar.layout_direction
	hint.text = detail
	progress.value = percent
	progress.visible = phase >= 0 and phase < 4

func home() -> void:
	phase = -1
	drive_speed = 0
	clear_markers()
	if is_instance_valid(track):
		track.queue_free()
		track = null
	room.visible = true
	garage_camera()
	if not cars.is_empty():
		spawn_car()
	clear_buttons()
	heading(trw(1),trw(2))
	button(bar,trw(2),start_job)
	button(bar,trw(3),car_menu)
	button(bar,trw(4),site_menu)
	button(bar,trw(5),language_menu)

func car_menu() -> void:
	phase = -2
	clear_buttons()
	heading(trw(24),str(car_index+1)+" / "+str(cars.size()))
	button(bar,"◀",change_car.bind(-1))
	button(bar,trw(27),home)
	button(bar,"▶",change_car.bind(1))
	button(bar,trw(10),home)

func change_car(n: int) -> void:
	if not cars.is_empty():
		car_index = posmod(car_index+n,cars.size())
		spawn_car()
		save()
		car_menu()

func site_menu() -> void:
	phase = -3
	clear_buttons()
	heading(trw(23),str(site+1)+" / "+str(skies.size()))
	button(bar,"◀",change_site.bind(-1))
	button(bar,trw(10),home)
	button(bar,"▶",change_site.bind(1))

func change_site(n: int) -> void:
	if not skies.is_empty():
		site = posmod(site+n,skies.size())
		set_site()
		save()
		site_menu()

func language_menu() -> void:
	clear_buttons()
	for code in ["en","ar","pt"]:
		button(bar,{"en":"English","ar":"العربية","pt":"Português"}[code],set_lang.bind(code))
	button(bar,trw(10),home)

func set_lang(code: String) -> void:
	language = code
	save()
	home()

func clear_markers() -> void:
	for m in dirty + wheel_marks:
		if is_instance_valid(m):
			m.queue_free()
	dirty.clear()
	wheel_marks.clear()

func start_job() -> void:
	if cars.is_empty():
		return
	phase = 0
	spawn_car()
	clear_buttons()
	heading(trw(6),trw(11),0)
	button(bar,trw(10),home)
	button(bar,"↶",turn_car.bind(-1))
	button(bar,"↷",turn_car.bind(1))
	var b := car_bounds()
	var p := b.position
	var s := b.size
	for i in range(8):
		var z := p.z+s.z*(.18+.64*float(i%4)/3.0)
		var x := p.x+s.x*(.18 if i<4 else .82)
		var blob := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = .19
		ball.height = .38
		blob.mesh = ball
		blob.scale = Vector3(1.0,.28,1.0)
		blob.material_override = mat(Color("#935c36"))
		car.add_child(blob)
		blob.position = Vector3(x,p.y+s.y+.07,z)
		dirty.append(blob)

func car_bounds() -> AABB:
	var result := AABB()
	var first := true
	for n in car.find_children("*","MeshInstance3D",true,false):
		var m := n as MeshInstance3D
		var b: AABB = (car.global_transform.affine_inverse()*m.global_transform)*m.get_aabb()
		result = b if first else result.merge(b)
		first = false
	return result

func turn_car(n: int) -> void:
	yaw_goal += float(n)*PI/3

func _unhandled_input(event: InputEvent) -> void:
	if phase != 0 and phase != 1:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
		if dragging:
			touch_at(event.position)
	elif event is InputEventMouseMotion and dragging and phase == 0:
		touch_at(event.position)
	elif event is InputEventScreenTouch and event.pressed:
		touch_at(event.position)
	elif event is InputEventScreenDrag and phase == 0:
		touch_at(event.position)

func touch_at(point: Vector2) -> void:
	if phase == 0:
		var best: MeshInstance3D = null
		var d := 65.0
		for mark in dirty:
			var gap := camera.unproject_position(mark.global_position).distance_to(point)
			if gap < d:
				best = mark
				d = gap
		if best != null:
			dirty.erase(best)
			best.queue_free()
			heading(trw(6),trw(11),100.0*(8-dirty.size())/8.0)
			if dirty.is_empty():
				start_wheels()
	elif phase == 1:
		var best_index := -1
		var closest := 70.0
		for i in range(wheel_marks.size()):
			if wheel_step[i] >= 2:
				continue
			var gap := camera.unproject_position(wheel_marks[i].global_position).distance_to(point)
			if gap < closest:
				closest = gap
				best_index = i
		if best_index >= 0:
			fix_wheel(best_index)

func start_wheels() -> void:
	phase = 1
	dragging = false
	clear_buttons()
	heading(trw(7),trw(12),0)
	button(bar,trw(10),home)
	button(bar,"↶",turn_car.bind(-1))
	button(bar,"↷",turn_car.bind(1))
	for i in range(wheels.size()):
		var m := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = .14
		sphere.height = .28
		m.mesh = sphere
		m.material_override = mat(Color("#ffd44d"))
		wheels[i].add_child(m)
		wheel_marks.append(m)
	if wheels.is_empty():
		start_paint()

func fix_wheel(i: int) -> void:
	if wheel_step[i] == 0:
		wheel_step[i] = 1
		var direction := -1.0 if wheels[i].position.x < 0 else 1.0
		wheels[i].position.x += direction*.5
	else:
		wheel_step[i] = 2
		wheels[i].position = wheel_origins[i]
		wheel_marks[i].hide()
	var done := 0
	for state in wheel_step:
		done += state
	heading(trw(7),trw(12),100.0*done/maxi(1,wheels.size()*2))
	if done == wheels.size()*2:
		start_paint()

func start_paint() -> void:
	phase = 2
	clear_markers()
	clear_buttons()
	heading(trw(8),trw(13),0)
	button(bar,trw(10),home)
	button(bar,"↶",turn_car.bind(-1))
	button(bar,"↷",turn_car.bind(1))
	var go := button(bar,trw(9),start_drive)
	go.disabled = true
	for i in range(PALETTE.size()):
		var b := button(extra,"●",apply_colour.bind(i,go))
		b.custom_minimum_size.y = 32
		b.add_theme_font_size_override("font_size",18)
		b.add_theme_color_override("font_color",Color(PALETTE[i]))

func apply_colour(i: int, go: Button) -> void:
	selected_colour = i
	if paint_mat != null:
		paint_mat.albedo_color = Color(PALETTE[i])
	go.disabled = false
	progress.value = 100

func start_drive() -> void:
	phase = 3
	clear_buttons()
	room.visible = false
	track = Node3D.new()
	add_child(track)
	car.rotation = Vector3.ZERO
	car.position = Vector3(0,.1,0)
	drive_speed = 0
	distance = 0
	passed = 0
	target_lane = 0
	gates.clear()
	block(track,Vector3(13,.15,115),Vector3(0,-.08,-50),Color("#35445b"))
	for x in [-6.0,6.0]:
		block(track,Vector3(.2,.10,115),Vector3(x,.01,-50),Color("#f8c64b"))
	for z in range(0,105,4):
		for x in [-2.0,2.0]:
			block(track,Vector3(.12,.03,1.8),Vector3(x,.02,-z),Color("#e7e6df"))
	for i in range(8):
		var gate := Node3D.new()
		track.add_child(gate)
		gate.position = Vector3(float((i%3)-1)*3.6,0,-8.0-float(i)*11.0)
		block(gate,Vector3(.18,2.3,.18),Vector3(-1.45,1.15,0),Color("#50ceaa"))
		block(gate,Vector3(.18,2.3,.18),Vector3(1.45,1.15,0),Color("#50ceaa"))
		block(gate,Vector3(3.1,.2,.2),Vector3(0,2.3,0),Color("#f5ca5d"))
		gates.append(gate)
	car.rotation.y = PI
	camera.position = Vector3(0,6.2,9)
	camera.look_at(Vector3(0,.5,-5))
	heading(trw(9),trw(14),0)
	button(bar,trw(10),home)
	button(bar,trw(17),steer.bind(-1))
	button(bar,trw(19),accelerate.bind(true))
	button(bar,trw(20),accelerate.bind(false))
	button(bar,trw(18),steer.bind(1))

func steer(n: int) -> void:
	target_lane = clampi(target_lane+n,-1,1)

func accelerate(on: bool) -> void:
	drive_speed = 6.5 if on else 0.0

func _process(delta: float) -> void:
	if not is_instance_valid(car):
		return
	if phase == 3:
		car.position.x = move_toward(car.position.x,float(target_lane)*3.6,delta*7.0)
		car.position.z -= drive_speed*delta
		distance = -car.position.z
		camera.position = Vector3(car.position.x*.55,6.2,car.position.z+9)
		camera.look_at(Vector3(car.position.x*.55,.5,car.position.z-5))
		for gate in gates:
			if gate.visible and car.position.z <= gate.position.z:
				gate.hide()
				if absf(car.position.x-gate.position.x) < 1.8:
					passed += 1
		progress.value = clampf(distance/90.0*100.0,0,100)
		hint.text = trw(14)+"  "+str(passed)+" / 8"
		if distance >= 90:
			finish_job()
	elif phase == -2:
		car.rotate_y(delta*.4)
	else:
		car.rotation.y = move_toward(car.rotation.y,yaw_goal,delta*4.5)

func finish_job() -> void:
	drive_speed = 0
	phase = 4
	jobs += 1
	coins += 15+passed*5
	save()
	clear_buttons()
	heading(trw(15),"★ "+str(15+passed*5)+"    "+trw(21))
	feedback.text = "★  ★  ★" if passed >= 6 else "★  ★"
	button(bar,trw(10),home)
	button(bar,trw(16),next_job)

func next_job() -> void:
	if not cars.is_empty():
		car_index = (car_index+1)%cars.size()
	home()
	start_job()

func load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://carfixivo_v2.cfg") == OK:
		var code := str(cfg.get_value("game","language","en"))
		if TEXT.has(code):
			language = code
		car_index = posmod(int(cfg.get_value("game","car",0)),maxi(1,cars.size()))
		site = posmod(int(cfg.get_value("game","site",0)),maxi(1,skies.size()))
		coins = maxi(0,int(cfg.get_value("game","coins",0)))
		jobs = maxi(0,int(cfg.get_value("game","jobs",0)))

func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game","language",language)
	cfg.set_value("game","car",car_index)
	cfg.set_value("game","site",site)
	cfg.set_value("game","coins",coins)
	cfg.set_value("game","jobs",jobs)
	cfg.save("user://carfixivo_v2.cfg")
