extends Node3D
# A real mesh-based vertical slice. No concept art or baked gameplay screens.
const WHEEL_NAMES = ["wheel_FL","wheel_FR","wheel_RL","wheel_RR"]
var car: Node3D
var wheel: Node3D
var replacement: Node3D
var ratchet: Node3D
var hub: Node3D
var cam: Camera3D
var lugs: Array[MeshInstance3D] = []
var loose: Array[bool] = [false,false,false,false,false]
var socket := Vector3.ZERO
var outward := Vector3.RIGHT
var axis_u := Vector3.UP
var axis_v := Vector3.FORWARD
var wheel_face := Vector3.ZERO
var old_tray := Vector3.ZERO
var new_tray := Vector3.ZERO
var tool_home := Vector3.ZERO
var phase := 0
var dragging := ""
var pointer := Vector2.ZERO
var held_lug := -1
var held_time := 0.0
var duration := 0.42
var title: Label
var hint: Label
var badge: Label
var meter: ProgressBar
var replay: Button
var testing := false
var ready_ok := false
var wheel_original: Transform3D
var paint := Color("#f6b64c")
var capture_dir := ""
var active_touch := -1

func material(c: Color, metallic: float = 0.0, roughness: float = .6) -> StandardMaterial3D:
    var m = StandardMaterial3D.new()
    m.albedo_color=c
    m.metallic=metallic
    m.roughness=roughness
    return m

func block(n: String, p: Vector3, size: Vector3, colour: Color) -> MeshInstance3D:
    var o=MeshInstance3D.new()
    o.name=n
    var b=BoxMesh.new()
    b.size=size
    o.mesh=b
    o.material_override=material(colour)
    add_child(o)
    o.position=p
    return o

func model(n: String, p: Vector3 = Vector3.ZERO) -> Node3D:
    var packed=load("res://assets/models/"+n+".glb") as PackedScene
    if packed==null:
        push_error("Missing GLB "+n)
        return null
    var node=packed.instantiate() as Node3D
    add_child(node)
    node.position=p
    return node

func bounds(n: Node3D) -> AABB:
    var all: Array[Node] = n.find_children("*","MeshInstance3D",true,false)
    if n is MeshInstance3D: all.push_front(n)
    var found=false
    var b=AABB()
    for entry in all:
        var m=entry as MeshInstance3D
        if m.mesh==null: continue
        var a=m.global_transform*m.get_aabb()
        if not found:
            b=a
            found=true
        else:
            b=b.merge(a)
    return b

func sized(n: Node3D, width: float) -> void:
    var b=bounds(n)
    var max_dimension=maxf(b.size.x,maxf(b.size.y,b.size.z))
    if max_dimension>.001: n.scale*=width/max_dimension

func place_on(n: Node3D, p: Vector3, y: float) -> void:
    n.global_position=p
    var b=bounds(n)
    n.global_position+=Vector3(p.x-b.get_center().x,y-b.position.y,p.z-b.get_center().z)

func spot(p: Vector3, colour: Color, energy: float, radius: float) -> void:
    var l=OmniLight3D.new()
    add_child(l)
    l.position=p
    l.light_color=colour
    l.light_energy=energy
    l.omni_range=radius

func room() -> void:
    var env=WorldEnvironment.new()
    var e=Environment.new()
    e.background_mode=Environment.BG_COLOR
    e.background_color=Color("#c1e7ed")
    e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    e.ambient_light_color=Color("#e8f5ff")
    e.ambient_light_energy=.75
    e.tonemap_mode=Environment.TONE_MAPPER_FILMIC
    env.environment=e
    add_child(env)
    var key=DirectionalLight3D.new()
    add_child(key)
    key.rotation_degrees=Vector3(-48,-36,0)
    key.light_energy=1.7
    key.shadow_enabled=true
    spot(Vector3(3,4,2),Color("#e6f6ff"),2.6,10)
    spot(Vector3(-3,3,-3),Color("#ffd7a2"),1.8,9)
    block("Floor",Vector3(0,-.16,0),Vector3(13,.3,12),Color("#829baa"))
    block("BackWall",Vector3(-5.8,2.1,0),Vector3(.24,4.4,12),Color("#cbdde0"))
    block("RearWall",Vector3(0,2.1,-5.8),Vector3(12,4.4,.24),Color("#b4cfd5"))
    block("WallStripe",Vector3(-5.64,1.28,0),Vector3(.06,.28,12),Color("#267f9b"))
    block("RearStripe",Vector3(0,1.28,-5.64),Vector3(12,.28,.06),Color("#267f9b"))
    for i in range(8):
        block("FloorJoint",Vector3(0,.003,-5.2+i*1.45),Vector3(12,.008,.018),Color("#6b8998"))
        block("FloorJoint",Vector3(-5.2+i*1.45,.003,0),Vector3(.018,.008,12),Color("#6b8998"))
    block("ServicePlatform",Vector3(0,.18,0),Vector3(3.5,.36,5.2),Color("#264b68"))
    for x in [-1.59,1.59]:
        block("SafetyEdge",Vector3(x,.371,0),Vector3(.12,.025,5.05),paint)
    # Sourced models furnish the room; the architecture is original level geometry.
    var bench=model("bench")
    sized(bench,2.45)
    bench.rotation_degrees.y=90
    place_on(bench,Vector3(-4.6,0,-1.5),0)
    var wall=model("toolwall")
    sized(wall,2.2)
    wall.rotation_degrees.y=90
    place_on(wall,Vector3(-5.2,0,-1.5),1.12)
    for z in [-3.1,1.8]:
        block("WindowFrame",Vector3(-5.62,2.8,z),Vector3(.08,1.55,2.2),Color("#284e6e"))
        block("WindowGlass",Vector3(-5.56,2.8,z),Vector3(.03,1.4,2.02),Color("#92ddf0"))
        block("WindowBar",Vector3(-5.53,2.8,z),Vector3(.04,1.4,.07),Color("#e2eef1"))

func _ready() -> void:
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--review="):
            testing=true
            capture_dir=arg.trim_prefix("--review=")
    room()
    car=model("car")
    if car==null: return
    sized(car,4.55)
    place_on(car,Vector3.ZERO,.39)
    for n in WHEEL_NAMES:
        var w=car.find_child(n,true,false) as Node3D
        if w==null or bounds(w).size.length()<.1:
            push_error("Wheel not independent: "+n)
            return
    var fl=car.find_child("wheel_FL",true,false) as Node3D
    var fr=car.find_child("wheel_FR",true,false) as Node3D
    wheel=fl if fl.global_position.x>fr.global_position.x else fr
    wheel.reparent(self,true)
    wheel_original=wheel.global_transform
    socket=wheel.global_position
    outward=Vector3.RIGHT
    axis_u=Vector3.UP
    axis_v=Vector3.FORWARD
    var b=bounds(wheel)
    var thickness=b.end.x-socket.x
    var radius=maxf(b.size.y,b.size.z)*.5
    wheel_face=socket+outward*(thickness+.026)
    hub=model("hub")
    sized(hub,radius*1.55)
    hub.rotation_degrees.z=90
    hub.position=socket-outward*.03
    # Independent replacement mesh; no changes to body or other wheels.
    replacement=wheel.duplicate() as Node3D
    replacement.name="ReplacementWheel"
    add_child(replacement)
    replacement.global_transform=wheel_original
    old_tray=socket+Vector3(1.2,-.3,-1.55)
    new_tray=socket+Vector3(1.25,-.3,1.5)
    tool_home=socket+Vector3(1.1,.42,-.95)
    replacement.global_position=new_tray
    replacement.visible=false
    ratchet=model("ratchet")
    sized(ratchet,.6)
    ratchet.global_position=tool_home
    ratchet.visible=false
    for i in range(5):
        var lug=MeshInstance3D.new()
        var mesh=CylinderMesh.new()
        mesh.top_radius=radius*.103
        mesh.bottom_radius=radius*.103
        mesh.height=.052
        mesh.radial_segments=6
        lug.mesh=mesh
        lug.material_override=material(Color("#f1c875"),.5,.27)
        add_child(lug)
        lug.rotation_degrees.z=90
        var a=TAU*i/5.0
        lug.global_position=wheel_face+axis_u*cos(a)*radius*.43+axis_v*sin(a)*radius*.43
        lugs.append(lug)
        lug.visible=false
    cam=Camera3D.new()
    cam.projection=Camera3D.PROJECTION_ORTHOGONAL
    cam.size=7.0
    add_child(cam)
    cam.current=true
    camera_wide()
    ui()
    ready_ok=true
    update_ui()
    if testing: review()

func camera_wide() -> void:
    cam.position=Vector3(8.3,5.4,7.6)
    cam.look_at(Vector3(0,.85,0))
    cam.size=7.0

func camera_close() -> void:
    # Keep the vehicle wheel, the real tool, and both part trays in frame.
    cam.position=socket+Vector3(7.1,2.4,.28)
    cam.look_at(socket+Vector3(.45,.0,0))
    cam.size=3.65

func panel_style(bg: Color) -> StyleBoxFlat:
    var s=StyleBoxFlat.new()
    s.bg_color=bg
    s.set_corner_radius_all(20)
    s.set_border_width_all(2)
    s.border_color=Color("#75b6d8")
    s.content_margin_left=24
    s.content_margin_right=24
    s.content_margin_top=12
    s.content_margin_bottom=12
    return s

func ui() -> void:
    var layer=CanvasLayer.new()
    add_child(layer)
    var root=Control.new()
    layer.add_child(root)
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter=Control.MOUSE_FILTER_IGNORE
    var top=PanelContainer.new()
    root.add_child(top)
    top.position=Vector2(24,18)
    top.size=Vector2(1232,86)
    top.mouse_filter=Control.MOUSE_FILTER_IGNORE
    top.add_theme_stylebox_override("panel",panel_style(Color("#193e60")))
    var h=HBoxContainer.new()
    top.add_child(h)
    title=Label.new()
    h.add_child(title)
    title.text="CARFIXIVO  •  TYRE SERVICE"
    title.add_theme_font_size_override("font_size",30)
    title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    badge=Label.new()
    h.add_child(badge)
    badge.add_theme_font_size_override("font_size",27)
    badge.modulate=Color("#ffdf7d")
    var bottom=PanelContainer.new()
    root.add_child(bottom)
    bottom.position=Vector2(24,600)
    bottom.size=Vector2(1232,102)
    bottom.mouse_filter=Control.MOUSE_FILTER_IGNORE
    bottom.add_theme_stylebox_override("panel",panel_style(Color("#193e60")))
    var v=VBoxContainer.new()
    bottom.add_child(v)
    hint=Label.new()
    v.add_child(hint)
    hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    hint.add_theme_font_size_override("font_size",27)
    meter=ProgressBar.new()
    meter.show_percentage=false
    meter.custom_minimum_size=Vector2(0,18)
    meter.max_value=13
    v.add_child(meter)
    var fill=panel_style(Color("#79cb5b"))
    fill.set_border_width_all(0)
    meter.add_theme_stylebox_override("fill",fill)
    replay=Button.new()
    replay.text="Replay"
    root.add_child(replay)
    replay.position=Vector2(1000,120)
    replay.size=Vector2(240,64)
    replay.add_theme_font_size_override("font_size",27)
    replay.pressed.connect(func(): get_tree().reload_current_scene())
    replay.visible=false

func update_ui() -> void:
    var messages=["Tap the front wheel to inspect the fault","Drag the ratchet onto each bolt and hold","Drag the old tyre away from the car","Drag the replacement tyre onto the hub","Use the ratchet to tighten each bolt","Service completed!  +45 coins"]
    hint.text=messages[phase]
    badge.text="ORDER 01  •  "+str(phase+1)+"/6"
    var count=loose.count(true)
    meter.value=[0,count,5,6,7+count,13][phase]
    replay.visible=phase==5

func near(p: Vector2, o: Vector3, r: float) -> bool:
    return not cam.is_position_behind(o) and cam.unproject_position(o).distance_to(p)<r

func on_plane(p: Vector2, center: Vector3) -> Vector3:
    var normal=-cam.global_transform.basis.z
    var plane=Plane(normal,center)
    var hit=plane.intersects_ray(cam.project_ray_origin(p),cam.project_ray_normal(p))
    return center if hit==null else hit

func press(p: Vector2) -> void:
    if not ready_ok: return
    pointer=p
    if phase==0 and near(p,socket,100):
        phase=1
        camera_close()
        ratchet.visible=true
        for lug in lugs: lug.visible=true
        update_ui()
    elif phase in [1,4] and near(p,ratchet.global_position,100):
        dragging="tool"
        held_lug=-1
        held_time=0
    elif phase==2 and near(p,wheel.global_position,110):
        dragging="old"
    elif phase==3 and near(p,replacement.global_position,110):
        dragging="new"

func move(p: Vector2) -> void:
    pointer=p
    if dragging=="tool":
        ratchet.global_position=on_plane(p,wheel_face+outward*.12)
    elif dragging=="old":
        wheel.global_position=on_plane(p,socket)
    elif dragging=="new":
        replacement.global_position=on_plane(p,socket)

func release(p: Vector2) -> void:
    if dragging=="old":
        if near(p,old_tray,110):
            wheel.global_position=old_tray
            phase=3
            replacement.visible=true
        else:
            wheel.global_transform=wheel_original
    elif dragging=="new":
        if near(p,socket,100):
            replacement.global_transform=wheel_original
            phase=4
            loose.fill(false)
            for lug in lugs: lug.visible=true
            ratchet.visible=true
        else:
            replacement.global_position=new_tray
    elif dragging=="tool":
        ratchet.global_position=tool_home
    dragging=""
    held_lug=-1
    held_time=0
    update_ui()

func advance_hold(delta: float) -> void:
    if dragging!="tool" or not phase in [1,4]: return
    var found=-1
    for i in range(5):
        if not loose[i] and near(pointer,lugs[i].global_position,25):
            found=i
            break
    if found<0:
        held_lug=-1
        held_time=0
        return
    if held_lug!=found:
        held_lug=found
        held_time=0
    held_time+=delta
    ratchet.rotation_degrees.x=sin(held_time*40)*18
    if held_time<duration: return
    loose[found]=true
    if phase==1:
        lugs[found].visible=false
    else:
        lugs[found].material_override=material(Color("#91d5a0"),.5,.25)
    held_time=0
    held_lug=-1
    if not loose.has(false):
        if phase==1:
            phase=2
            ratchet.visible=false
        else:
            phase=5
            ratchet.visible=false
        dragging=""
        ratchet.position=tool_home
    update_ui()

func _process(delta: float) -> void:
    if ready_ok and not testing: advance_hold(delta)

func _unhandled_input(event: InputEvent) -> void:
    if testing: return
    if event is InputEventScreenTouch:
        if event.pressed and active_touch==-1:
            active_touch=event.index
            press(event.position)
        elif not event.pressed and event.index==active_touch:
            release(event.position)
            active_touch=-1
    elif event is InputEventScreenDrag and event.index==active_touch:
        move(event.position)
    elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
        if event.pressed: press(event.position)
        else: release(event.position)
    elif event is InputEventMouseMotion:
        move(event.position)

func capture(name: String) -> void:
    await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var err=get_viewport().get_texture().get_image().save_png(capture_dir+"/"+name+".png")
    assert(err==OK,"Could not save actual viewport")

func require(ok: bool, reason: String) -> bool:
    if not ok:
        push_error(reason)
        get_tree().quit(1)
    return ok

func review() -> void:
    await get_tree().process_frame
    await capture("01-inspection")
    press(cam.unproject_position(socket))
    if not require(phase==1,"Inspection hit failed"): return
    await capture("02-loosen")
    # A direct pointer at a bolt is insufficient: the tool must first be grabbed.
    press(cam.unproject_position(lugs[0].global_position))
    advance_hold(1.0)
    if not require(not loose.has(true),"Bolt moved without tool"): return
    for i in range(5):
        press(cam.unproject_position(ratchet.global_position))
        move(cam.unproject_position(lugs[i].global_position))
        advance_hold(.50)
        release(pointer)
    if not require(phase==2,"All five bolts must loosen"): return
    press(cam.unproject_position(wheel.global_position))
    move(cam.unproject_position(old_tray))
    release(pointer)
    if not require(phase==3 and wheel.global_position.distance_to(old_tray)<.01,"Old wheel removal failed"): return
    await capture("03-exposed-hub")
    press(cam.unproject_position(replacement.global_position))
    move(cam.unproject_position(socket))
    release(pointer)
    if not require(phase==4 and replacement.global_position.distance_to(socket)<.01,"Replacement fitting failed"): return
    await capture("04-refit")
    for i in range(5):
        press(cam.unproject_position(ratchet.global_position))
        move(cam.unproject_position(lugs[i].global_position))
        advance_hold(.50)
        release(pointer)
    if not require(phase==5,"Tightening failed"): return
    await capture("05-service-complete")
    print("PASS: actual projected 3D interaction, tool hold, five bolts, detached old wheel, replacement wheel and tightening")
    get_tree().quit()
