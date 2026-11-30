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
var workshop: Node3D
var full_shell: Node3D
var cut_shell: Node3D
var service_y := 0.0
var visibility_report: Array[Dictionary] = []
const VEHICLES = ["car","police","spectral"]
const VEHICLE_NAMES = ["SPORT COUPE","POLICE CRUISER","SPECTRAL GT"]
var vehicle_index := 2
var switch_car: Button
var guide: MeshInstance3D
var guide_clock := 0.0
var step_dots: Array[Label] = []
var step_title: Label
var service_brakes: Dictionary = {}
var shell_shader = preload("res://assets/materials/workshop.gdshader")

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

# Measure the authored floor rather than using the bottom of the inspection pit.
func sample_floor(shell: Node3D) -> float:
    var b=bounds(shell)
    var heights: Array[float]=[]
    var probes=[Vector2(-.8,-1.3),Vector2(.8,-1.3),Vector2(-.8,1.3),Vector2(.8,1.3),Vector2(0,0)]
    for probe in probes:
        var best=-INF
        for entry in shell.find_children("*","MeshInstance3D",true,false):
            var m=entry as MeshInstance3D
            if m.mesh==null: continue
            var f=m.mesh.get_faces()
            for i in range(0,f.size(),3):
                var a=m.global_transform*f[i]
                var bb=m.global_transform*f[i+1]
                var c=m.global_transform*f[i+2]
                var normal=(bb-a).cross(c-a).normalized()
                if absf(normal.y)<.96: continue
                var h=(a.y+bb.y+c.y)/3.0
                # Ignore ceiling and roof triangles, retain the floor / pit cover.
                if h>b.position.y+b.size.y*.40: continue
                var hit=Geometry3D.ray_intersects_triangle(Vector3(probe.x,b.end.y+1.0,probe.y),Vector3.DOWN,a,bb,c)
                if hit!=null:
                    best=maxf(best,hit.y)
        if best>-INF: heights.append(best)
    if heights.is_empty():
        push_error("No authored floor surface found at the repair bay")
        get_tree().quit(2)
        return b.position.y
    heights.sort()
    return heights[int(heights.size()/2)]

# Preserve the publisher's original mesh and materials in the exterior view.
# Gameplay uses a triangle-filtered cutaway of the same model.
func cutaway(shell: Node3D, floor_y: float) -> void:
    for entry in shell.find_children("*","MeshInstance3D",true,false):
        var m=entry as MeshInstance3D
        if m.mesh==null: continue
        var source=m.mesh
        var clipped=ArrayMesh.new()
        for si in range(source.get_surface_count()):
            var arr=source.surface_get_arrays(si)
            var verts: PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
            var indices: PackedInt32Array=PackedInt32Array()
            if arr[Mesh.ARRAY_INDEX]!=null: indices=arr[Mesh.ARRAY_INDEX]
            if indices.is_empty():
                indices.resize(verts.size())
                for i in range(verts.size()): indices[i]=i
            var retained=PackedInt32Array()
            for i in range(0,indices.size()-2,3):
                var a=m.global_transform*verts[indices[i]]
                var b=m.global_transform*verts[indices[i+1]]
                var c=m.global_transform*verts[indices[i+2]]
                var mid=(a+b+c)/3.0
                var hi=maxf(a.y,maxf(b.y,c.y))
                # Keep the authored ground and rear/left walls. Remove the roof,
                # camera-facing wall, office partition and any foreground obstruction.
                var keep_ground=hi<=floor_y+.07
                var keep_back=(mid.x < -2.35 or mid.z < -3.15) and hi<=floor_y+3.5
                if keep_ground or keep_back:
                    retained.append(indices[i])
                    retained.append(indices[i+1])
                    retained.append(indices[i+2])
            if retained.is_empty(): continue
            arr[Mesh.ARRAY_INDEX]=retained
            clipped.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
            clipped.surface_set_material(clipped.get_surface_count()-1,source.surface_get_material(si))
        if clipped.get_surface_count()==0:
            m.visible=false
        else:
            m.mesh=clipped

# Spectral's original detailed tyre, bead, rim, spokes and hub-cap meshes
# move as a group. Brakes and suspension remain attached to the vehicle.
func prepare_spectral() -> bool:
    car.rotation_degrees.y=-90
    for pair in [["Front_Left","wheel_FL"],["Front_Right","wheel_FR"],["Rear_Left","wheel_RL"],["Rear_Right","wheel_RR"]]:
        var prefix: String=pair[0]
        var tire=car.find_child(prefix+"_Tire",true,false) as Node3D
        if tire==null:
            push_error("Spectral missing tyre "+prefix)
            return false
        var group=Node3D.new()
        group.name=pair[1]
        car.add_child(group)
        group.global_position=bounds(tire).get_center()
        var brake_group=Node3D.new()
        brake_group.name=prefix+"_ServiceBrake"
        car.add_child(brake_group)
        brake_group.global_position=group.global_position
        var parts: Array[Node]=car.find_children(prefix+"_*","MeshInstance3D",true,false)
        var moved=0
        for part in parts:
            var suffix=String(part.name).trim_prefix(prefix+"_")
            if suffix.begins_with("Brake_"):
                part.reparent(brake_group,true)
            elif suffix.begins_with("Tire") or suffix.begins_with("Sidewall") or suffix.begins_with("Rim") or suffix.begins_with("Spoke") or suffix.begins_with("Hub"):
                part.reparent(group,true)
                moved+=1
        if moved<5 or brake_group.get_child_count()<2:
            push_error("Incomplete Spectral assembly "+prefix)
            return false
        service_brakes[pair[1]]=brake_group
        print("SPECTRAL WHEEL ",pair[1],": ",moved," original components")
    return true

# Preserve imported textures and mesh detail; tune each material independently.
func polish_vehicle(root: Node3D) -> void:
    for entry in root.find_children("*","MeshInstance3D",true,false):
        var m=entry as MeshInstance3D
        if m.mesh==null: continue
        for i in range(m.mesh.get_surface_count()):
            var original=m.get_active_material(i) as StandardMaterial3D
            if original==null: continue
            var finish=original.duplicate() as StandardMaterial3D
            var tag=(String(m.name)+" "+original.resource_name).to_lower()
            if "tire" in tag or "tyre" in tag or "rubber" in tag or "sidewall" in tag:
                finish.roughness=.86
                finish.metallic=0.0
            elif "rim" in tag or "spoke" in tag or "brake_disc" in tag:
                finish.metallic=.72
                finish.roughness=.31
            elif "paint" in tag or "body" in tag or "hood" in tag or "fender" in tag:
                finish.metallic=.36
                finish.roughness=.24
                finish.clearcoat_enabled=true
                finish.clearcoat=.8
                finish.clearcoat_roughness=.18
            m.set_surface_override_material(i,finish)

func finish_workshop_surfaces() -> void:
    # Keep the original authored geometry. Replace the dirty industrial finish
    # with clean tiled epoxy, blue lower walls and light enamel panels.
    var mat=ShaderMaterial.new()
    mat.shader=shell_shader
    mat.set_shader_parameter("floor_y",service_y)
    for entry in cut_shell.find_children("*","MeshInstance3D",true,false):
        var mesh_instance=entry as MeshInstance3D
        if mesh_instance.visible:
            mesh_instance.material_override=mat

func room() -> void:
    var env=WorldEnvironment.new()
    var e=Environment.new()
    e.background_mode=Environment.BG_COLOR
    e.background_color=Color("#c4e0ee")
    e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    e.ambient_light_color=Color("#f5f5ef")
    e.ambient_light_energy=.64
    e.tonemap_mode=Environment.TONE_MAPPER_FILMIC
    env.environment=e
    add_child(env)
    full_shell=model("workshop")
    if full_shell==null: return
    place_on(full_shell,Vector3(3.1,0,0),-.12)
    for door_name in ["roller_door_L","roller_door_R"]:
        var door=full_shell.find_child(door_name,true,false) as Node3D
        if door!=null: door.scale.y*=.035
    service_y=sample_floor(full_shell)
    print("Measured authored floor height: ",service_y)
    cut_shell=full_shell.duplicate() as Node3D
    cut_shell.name="GameplayCutaway"
    add_child(cut_shell)
    cut_shell.global_transform=full_shell.global_transform
    cutaway(cut_shell,service_y)
    full_shell.visible=false
    finish_workshop_surfaces()
    # A clean service platform bridges the inspection pit. Keep all working
    # surfaces below the car and leave the right side open for the camera.
    block("PitBridge",Vector3(0,service_y+.10,0),Vector3(3.7,.20,5.35),Color("#354f63"))
    for x in [-1.74,1.74]:
        block("PlatformSafetyEdge",Vector3(x,service_y+.21,0),Vector3(.09,.018,5.1),Color("#efbd3f"))
    var lift=model("lift")
    if lift==null: return
    place_on(lift,Vector3(4.6,0,-4.7),service_y+.04)
    var station=model("bench")
    if station==null: return
    place_on(station,Vector3(-2.9,0,-3.5),service_y+.04)
    var trolley=model("trolley")
    if trolley==null: return
    sized(trolley,1.25)
    place_on(trolley,Vector3(-2.5,0,2.15),service_y+.04)
    var vise=model("vise")
    if vise==null: return
    sized(vise,.36)
    place_on(vise,Vector3(-2.35,0,-3.5),service_y+.98)
    var station2=model("bench")
    if station2==null: return
    station2.rotation_degrees.y=90
    place_on(station2,Vector3(-3.5,0,-.7),service_y+.04)
    # Additional authored equipment, positioned outside the interaction corridor.
    var spare_station=model("trolley")
    if spare_station!=null:
        sized(spare_station,1.15)
        place_on(spare_station,Vector3(-3.3,0,-2.2),service_y+.04)
    # Architectural light strips provide a readable workshop silhouette.
    for z in [-2.4,0.0,2.4]:
        var lamp=block("WallLight",Vector3(-3.8,service_y+2.75,z),Vector3(.10,.14,1.05),Color("#fff4dc"))
        var lm=material(Color("#fff4dc"))
        lm.emission_enabled=true
        lm.emission=Color("#fff4dc")
        lm.emission_energy_multiplier=1.1
        lamp.material_override=lm
    var key=DirectionalLight3D.new()
    add_child(key)
    key.rotation_degrees=Vector3(-48,-32,0)
    key.light_energy=.72
    key.shadow_enabled=true
    spot(Vector3(2.4,service_y+3.6,2.1),Color("#f1f7ff"),.70,9)
    spot(Vector3(-2.2,service_y+3.4,-2.6),Color("#fff1d9"),.55,8)
    spot(Vector3(-1.0,service_y+2.8,3.2),Color("#c5e5ff"),.65,7)

func _ready() -> void:
    var prefs=ConfigFile.new()
    if prefs.load("user://carfixivo_vehicle.cfg")==OK:
        vehicle_index=clampi(int(prefs.get_value("garage","vehicle",2)),0,VEHICLES.size()-1)
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--vehicle="):
            vehicle_index=clampi(int(arg.trim_prefix("--vehicle=")),0,VEHICLES.size()-1)
        if arg.begins_with("--review="):
            testing=true
            capture_dir=arg.trim_prefix("--review=")
    room()
    car=model(VEHICLES[vehicle_index])
    if car==null: return
    if vehicle_index==2 and not prepare_spectral():
        get_tree().quit(3)
        return
    polish_vehicle(car)
    sized(car,4.55)
    place_on(car,Vector3.ZERO,service_y+.24)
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
    if vehicle_index==2:
        hub=service_brakes[String(wheel.name)] as Node3D
    else:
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
    sized(ratchet,.85)
    ratchet.global_position=tool_home
    ratchet.visible=false
    # Low-profile workshop trays support both detached wheels rather than floating props.
    for slot in [old_tray,new_tray]:
        var base_pos=Vector3(slot.x,service_y+.05,slot.z)
        block("WheelTray",base_pos,Vector3(.76,.10,1.02),Color("#344c60"))
        for side in [-1,1]:
            block("TrayEdge",base_pos+Vector3(0,.07,float(side)*.47),Vector3(.76,.045,.07),Color("#e2b347"))
    guide=MeshInstance3D.new()
    var ring=TorusMesh.new()
    ring.inner_radius=radius*1.06
    ring.outer_radius=radius*1.12
    ring.rings=48
    ring.ring_segments=12
    guide.mesh=ring
    var glow=material(Color("#ffce57"),0.0,.55)
    glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    guide.material_override=glow
    add_child(guide)
    guide.rotation_degrees.z=90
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
    cam.position=Vector3(7.0,service_y+3.35,6.0)
    cam.look_at(Vector3(.15,service_y+1.0,0))
    cam.size=5.1

func camera_close() -> void:
    # Keep the vehicle wheel, the real tool, and both part trays in frame.
    cam.position=socket+Vector3(5.3,1.25,.28)
    cam.look_at(socket+Vector3(.45,.0,0))
    cam.size=3.35

func panel_style(bg: Color) -> StyleBoxFlat:
    var st=StyleBoxFlat.new()
    st.bg_color=bg
    st.set_corner_radius_all(18)
    st.set_border_width_all(2)
    st.border_color=bg.lightened(.26)
    st.shadow_color=Color(0.04,0.09,0.14,.35)
    st.shadow_size=5
    st.shadow_offset=Vector2(0,4)
    st.content_margin_left=17
    st.content_margin_right=17
    st.content_margin_top=8
    st.content_margin_bottom=8
    return st

func hud_label(parent: Control, value: String, font_size: int, tint: Color=Color.WHITE) -> Label:
    var l=Label.new()
    parent.add_child(l)
    l.text=value
    l.add_theme_font_size_override("font_size",font_size)
    l.add_theme_color_override("font_color",tint)
    l.mouse_filter=Control.MOUSE_FILTER_IGNORE
    return l

func hud_panel(root: Control, pos: Vector2, size: Vector2, color: Color) -> PanelContainer:
    var p=PanelContainer.new()
    root.add_child(p)
    p.position=pos
    p.size=size
    p.mouse_filter=Control.MOUSE_FILTER_IGNORE
    p.add_theme_stylebox_override("panel",panel_style(color))
    return p

func style_button(b: Button, colour: Color) -> void:
    b.add_theme_font_size_override("font_size",22)
    b.add_theme_stylebox_override("normal",panel_style(colour))
    b.add_theme_stylebox_override("hover",panel_style(colour.lightened(.12)))
    b.add_theme_stylebox_override("pressed",panel_style(colour.darkened(.12)))

func next_vehicle() -> void:
    if phase!=0 or testing: return
    var prefs=ConfigFile.new()
    prefs.set_value("garage","vehicle",(vehicle_index+1)%VEHICLES.size())
    prefs.save("user://carfixivo_vehicle.cfg")
    get_tree().reload_current_scene()

func ui() -> void:
    var layer=CanvasLayer.new()
    add_child(layer)
    var root=Control.new()
    layer.add_child(root)
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter=Control.MOUSE_FILTER_IGNORE
    var brand=hud_panel(root,Vector2(20,16),Vector2(420,76),Color("#18496e"))
    var stack=VBoxContainer.new()
    brand.add_child(stack)
    stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
    title=hud_label(stack,"CARFIXIVO",29,Color("#fff2ce"))
    hud_label(stack,VEHICLE_NAMES[vehicle_index]+"  /  TYRE WORKSHOP",16,Color("#b8e5ff"))
    var status=hud_panel(root,Vector2(933,16),Vector2(327,76),Color("#18496e"))
    var status_stack=VBoxContainer.new()
    status.add_child(status_stack)
    status_stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
    badge=hud_label(status_stack,"SERVICE ORDER",19,Color("#ffde83"))
    var steps=HBoxContainer.new()
    status_stack.add_child(steps)
    steps.mouse_filter=Control.MOUSE_FILTER_IGNORE
    steps.add_theme_constant_override("separation",12)
    for i in range(6):
        step_dots.append(hud_label(steps,str(i+1),21))
    var bottom=hud_panel(root,Vector2(192,596),Vector2(896,111),Color("#18496e"))
    var v=VBoxContainer.new()
    bottom.add_child(v)
    v.mouse_filter=Control.MOUSE_FILTER_IGNORE
    step_title=hud_label(v,"INSPECTION",20,Color("#ffda72"))
    step_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    hint=hud_label(v,"",24)
    hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    meter=ProgressBar.new()
    meter.show_percentage=false
    meter.mouse_filter=Control.MOUSE_FILTER_IGNORE
    meter.custom_minimum_size=Vector2(0,14)
    meter.max_value=13
    v.add_child(meter)
    var fill=panel_style(Color("#8ad64d"))
    fill.set_border_width_all(0)
    fill.shadow_size=0
    meter.add_theme_stylebox_override("fill",fill)
    var track=panel_style(Color("#0d324c"))
    track.shadow_size=0
    meter.add_theme_stylebox_override("background",track)
    switch_car=Button.new()
    switch_car.text="Next car  ›"
    root.add_child(switch_car)
    switch_car.position=Vector2(20,105)
    switch_car.size=Vector2(190,54)
    style_button(switch_car,Color("#247fae"))
    switch_car.pressed.connect(next_vehicle)
    replay=Button.new()
    replay.text="Repair again"
    root.add_child(replay)
    replay.position=Vector2(1010,105)
    replay.size=Vector2(250,60)
    style_button(replay,Color("#389a56"))
    replay.pressed.connect(func(): get_tree().reload_current_scene())
    replay.visible=false

func update_ui() -> void:
    var messages=["Touch the highlighted wheel","Drag the wrench to each bolt and hold","Drag the old wheel to the empty tray","Move the replacement onto the hub","Hold the wrench on each bolt to tighten","Excellent work!  Service complete"]
    var names=["INSPECT","LOOSEN","REMOVE","REPLACE","TIGHTEN","COMPLETE"]
    hint.text=messages[phase]
    step_title.text=names[phase]
    badge.text="ORDER  %02d   •   %d / 6"%[vehicle_index+1,phase+1]
    for i in range(step_dots.size()):
        step_dots[i].modulate=Color("#b2e875") if i<phase else (Color("#ffdc71") if i==phase else Color("#82a7bc"))
    var count=loose.count(true)
    meter.value=[0,count,5,6,7+count,13][phase]
    replay.visible=phase==5
    switch_car.visible=phase==0
    guide.visible=phase in [0,2,3]
    guide.global_position=wheel_face+outward*.09 if phase==0 else (old_tray if phase==2 else wheel_face+outward*.09)
    if phase==2: guide.global_position+=Vector3(.12,0,0)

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
    if ready_ok and not testing:
        advance_hold(delta)
        guide_clock+=delta
        if guide.visible: guide.scale=Vector3.ONE*(1.0+.035*sin(guide_clock*5.0))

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

# Pixel-difference visibility test: compare the actual rendered view with
# the target hidden. Projected hit locations alone cannot prove visibility.
func visible_pixels(objects: Array, minimum: int, name: String) -> bool:
    await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var before=get_viewport().get_texture().get_image()
    var previous: Array[bool]=[]
    for o in objects:
        previous.append(o.visible)
        o.visible=false
    await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var after=get_viewport().get_texture().get_image()
    for i in range(objects.size()):
        objects[i].visible=previous[i]
    var count=0
    # Sample the unobstructed gameplay region at 2-pixel intervals.
    for y in range(108,mini(598,before.get_height()),2):
        for x in range(24,mini(1256,before.get_width()),2):
            var a=before.get_pixel(x,y)
            var b=after.get_pixel(x,y)
            if absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)>.12:
                count+=4
    visibility_report.append({"target":name,"changed_pixels":count,"minimum":minimum})
    print("VISIBILITY ",name,": ",count," pixels (minimum ",minimum,")")
    return require(count>=minimum,"Target is visually occluded: "+name)

func require(ok: bool, reason: String) -> bool:
    if not ok:
        push_error(reason)
        get_tree().quit(1)
    return ok

func review() -> void:
    await get_tree().process_frame
    # Actual exterior establishing image, then restore the interior gameplay camera.
    full_shell.visible=true
    cut_shell.visible=false
    cam.position=Vector3(19,12,18)
    cam.look_at(Vector3(3.1,2.1,0))
    cam.size=16.5
    await capture("00-workshop-exterior")
    full_shell.visible=false
    cut_shell.visible=true
    camera_wide()
    if not await visible_pixels([car,wheel],18000,"inspection_car"): return
    await capture("01-inspection")
    press(cam.unproject_position(socket))
    if not require(phase==1,"Inspection hit failed"): return
    if not await visible_pixels([wheel],4500,"installed_wheel"): return
    if not await visible_pixels([ratchet],350,"ratchet"): return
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
    if not await visible_pixels([hub],800,"exposed_hub"): return
    if not await visible_pixels([replacement],3500,"replacement_in_tray"): return
    await capture("03-exposed-hub")
    press(cam.unproject_position(replacement.global_position))
    move(cam.unproject_position(socket))
    release(pointer)
    if not require(phase==4 and replacement.global_position.distance_to(socket)<.01,"Replacement fitting failed"): return
    if not await visible_pixels([replacement],4500,"refitted_wheel"): return
    await capture("04-refit")
    for i in range(5):
        press(cam.unproject_position(ratchet.global_position))
        move(cam.unproject_position(lugs[i].global_position))
        advance_hold(.50)
        release(pointer)
    if not require(phase==5,"Tightening failed"): return
    await capture("05-service-complete")
    var f=FileAccess.open(capture_dir+"/visibility-report.json",FileAccess.WRITE)
    f.store_string(JSON.stringify(visibility_report,"  "))
    f.close()
    print("PASS: actual projected 3D interaction, tool hold, five bolts, detached old wheel, replacement wheel and tightening")
    get_tree().quit()
