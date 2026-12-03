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
const FLEET=preload("res://scripts/fleet.gd")
const VEHICLES=FLEET.IDS
const VEHICLE_NAMES=FLEET.NAMES
var vehicle_index := 0
var switch_car: Button
var guide: MeshInstance3D
var guide_clock := 0.0
var step_dots: Array[Label] = []
var step_title: Label
var service_brakes: Dictionary = {}
const FLOOR_SHADER = preload("res://assets/materials/service_floor.gdshader")
var hud_step_icons: Array[PanelContainer] = []
var hud_symbol: TextureRect
var hud_root: Control
var brake_disc: MeshInstance3D
var brake_caliper: MeshInstance3D
var worn_material_count=0
var ratchet_sound: AudioStreamPlayer
var fit_sound: AudioStreamPlayer
var ratchet_rest := Vector3.ZERO
const SFX=preload("res://scripts/service_sfx.gd")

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
# The original Cozy room is a 4 m square diorama. Preserve its authored
# materials and details; enlarge it uniformly and use an open service apron.
# Retain the approved PBR maps. Suppress excess emission and reduce albedo
# instead of replacing the authored materials with a flat colour.
func balance_materials(root: Node3D, factor: float) -> void:
    for entry in root.find_children("*","MeshInstance3D",true,false):
        var m=entry as MeshInstance3D
        if m.mesh==null: continue
        for i in range(m.mesh.get_surface_count()):
            var original=m.get_active_material(i) as StandardMaterial3D
            if original==null: continue
            var finish=original.duplicate() as StandardMaterial3D
            var c=finish.albedo_color
            finish.albedo_color=Color(c.r*factor,c.g*factor,c.b*factor,c.a)
            finish.emission_enabled=false
            m.set_surface_override_material(i,finish)

# Remove triangles fully enclosed by the display vehicle's measured bounds
# if a duplicate was baked into the authored room. Keep the rest of the mesh.
func vertex_key(p: Vector3) -> String:
    return "%d,%d,%d"%[roundi(p.x*1000),roundi(p.y*1000),roundi(p.z*1000)]

func component_root(parents: Array[int], i: int) -> int:
    while parents[i]!=i:
        parents[i]=parents[parents[i]]
        i=parents[i]
    return i

func join_components(parents: Array[int], a: int, b: int) -> void:
    var ar=component_root(parents,a)
    var br=component_root(parents,b)
    if ar!=br: parents[br]=ar

# Weld positional duplicates across material/UV seams, then remove complete
# disconnected display-vehicle components. Never slice a car into fragments.
func remove_baked_display(body: MeshInstance3D, region: AABB) -> void:
    var src=body.mesh
    var parents: Array[int]=[]
    var records: Array[Dictionary]=[]
    var vertex_owner: Dictionary={}
    var surfaces: Array[Dictionary]=[]
    for si in range(src.get_surface_count()):
        var arr=src.surface_get_arrays(si)
        var verts: PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
        var indices=PackedInt32Array()
        if arr[Mesh.ARRAY_INDEX]!=null: indices=arr[Mesh.ARRAY_INDEX]
        if indices.is_empty():
            indices.resize(verts.size())
            for i in range(verts.size()): indices[i]=i
        var first=records.size()
        for i in range(0,indices.size()-2,3):
            var points: Array[Vector3]=[]
            var id=records.size()
            parents.append(id)
            for j in range(3):
                var p=body.global_transform*verts[indices[i+j]]
                points.append(p)
                var key=vertex_key(p)
                if vertex_owner.has(key): join_components(parents,id,int(vertex_owner[key]))
                else: vertex_owner[key]=id
            records.append({"points":points})
        surfaces.append({"arr":arr,"idx":indices,"first":first,"material":src.surface_get_material(si)})
    var stats: Dictionary={}
    var search=region.grow(.32)
    search.position.y=region.position.y-.12
    search.size.y=region.size.y+.52
    for i in range(records.size()):
        var root=component_root(parents,i)
        var points: Array=records[i]["points"]
        var data: Dictionary=stats.get(root,{"bounds":AABB(points[0],Vector3.ZERO),"triangles":0,"core":0,"near":0})
        var bb: AABB=data["bounds"]
        for p in points: bb=bb.expand(p)
        data["bounds"]=bb
        data["triangles"]+=1
        var center: Vector3=(points[0]+points[1]+points[2])/3.0
        if region.has_point(center): data["core"]+=1
        if search.has_point(center): data["near"]+=1
        stats[root]=data
    var rejected: Dictionary={}
    for root in stats:
        var data: Dictionary=stats[root]
        var bb: AABB=data["bounds"]
        var count=float(data["triangles"])
        var near_fraction=float(data["near"])/count
        var core_fraction=float(data["core"])/count
        # Keep structural meshes (floor, walls and full-height lift posts).
        # A bounded car component may extend beyond the original display AABB.
        var bounded=bb.size.x<=search.size.x*1.12 and bb.size.z<=search.size.z*1.12 and bb.size.y<=search.size.y*1.12
        if bounded and near_fraction>=.72 and (core_fraction>=.06 or search.has_point(bb.get_center())):
            rejected[root]=true
            print("DISPLAY COMPONENT removed: ",bb," triangles=",data["triangles"])
    var clipped=ArrayMesh.new()
    var removed=0
    for surface in surfaces:
        var arr: Array=surface["arr"]
        var idx: PackedInt32Array=surface["idx"]
        var kept=PackedInt32Array()
        for i in range(0,idx.size()-2,3):
            var id=int(surface["first"])+int(i/3)
            if rejected.has(component_root(parents,id)):
                removed+=1
            else:
                for j in range(3): kept.append(idx[i+j])
        if kept.is_empty(): continue
        arr[Mesh.ARRAY_INDEX]=kept
        clipped.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
        clipped.surface_set_material(clipped.get_surface_count()-1,surface["material"])
    if removed>0 and clipped.get_surface_count()>0:
        body.mesh=clipped
    print("DISPLAY REGION: removed ",removed," merged triangles in ",rejected.size()," whole components")
    print("DISPLAY MEASURED BOUNDS ",region," search ",search)

func room() -> void:
    var env=WorldEnvironment.new()
    var e=Environment.new()
    e.background_mode=Environment.BG_COLOR
    e.background_color=Color("#789aa9")
    e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    e.ambient_light_color=Color("#e5efff")
    e.ambient_light_energy=.36
    e.tonemap_mode=Environment.TONE_MAPPER_FILMIC
    e.tonemap_exposure=.82
    env.environment=e
    add_child(env)
    full_shell=model("car-workshop")
    if full_shell==null: return
    # Reduce the old 10 m diorama to 6.2 m; keep all fixed props behind the car.
    full_shell.scale=Vector3.ONE*1.55
    place_on(full_shell,Vector3(-4.95,0,-.75),-.18)
    var display=full_shell.find_child("car-workshop_car_display",true,false) as Node3D
    var glass=full_shell.find_child("car-workshop_car_glass",true,false) as Node3D
    var toolbox=full_shell.find_child("car-workshop_toolbox_display",true,false) as Node3D
    var body=full_shell.find_child("car-workshop_body",true,false) as MeshInstance3D
    if display==null or glass==null or toolbox==null or body==null:
        push_error("Approved workshop hierarchy not found")
        get_tree().quit(2)
        return
    var display_bounds=bounds(display).merge(bounds(glass)).grow(.025)
    remove_baked_display(body,display_bounds)
    display.get_parent().remove_child(display)
    display.free()
    glass.get_parent().remove_child(glass)
    glass.free()
    assert(full_shell.find_child("car-workshop_car_display",true,false)==null)
    assert(full_shell.find_child("car-workshop_car_glass",true,false)==null)
    toolbox.global_position+=Vector3(-.60,0,-.58)
    var edge=bounds(full_shell).end.x
    if edge> -2.35:
        full_shell.global_position.x-=edge+2.35
    balance_materials(full_shell,.80)
    service_y=.12
    # Continuous base under the original room and the service apron.
    # Top remains below all authored geometry and does not occlude the car.
    block("WorkshopBase",Vector3(-1.7,-.25,.15),Vector3(12.5,.18,8.3),Color("#435965"))
    var floor=block("ServiceApron",Vector3(.55,.045,.45),Vector3(6.65,.15,7.30),Color("#718994"))
    var tiles=ShaderMaterial.new()
    tiles.shader=FLOOR_SHADER
    floor.material_override=tiles
    # Recessed-looking painted service rectangle; no raised obstacles.
    for x in [-1.62,2.98]:
        block("ServiceMarking",Vector3(x,.124,.45),Vector3(.065,.008,5.9),Color("#e0b64c"))
    for z in [-2.5,3.4]:
        block("ServiceMarking",Vector3(.68,.124,z),Vector3(4.6,.008,.065),Color("#e0b64c"))
    # Parking guides near the rear equipment, keeping the working side clear.
    for i in range(6):
        block("EquipmentZoneStripe",Vector3(-2.53,.124,-1.65+i*.64),Vector3(.20,.008,.34),Color("#c89a43"))
    var key=DirectionalLight3D.new()
    add_child(key)
    key.rotation_degrees=Vector3(-49,-38,0)
    key.light_energy=.46
    key.shadow_enabled=true
    key.directional_shadow_max_distance=24.0
    spot(Vector3(3.0,4.1,3.2),Color("#fff4df"),.22,11)
    spot(Vector3(-2.7,3.4,-1.8),Color("#d9edff"),.18,11)
    print("COZY ROOM: removed display nodes; room right edge ",bounds(full_shell).end.x)

func prepare_cozy_car() -> bool:
    var prefix: String=VEHICLES[vehicle_index]
    for suffix in ["fl","fr","rl","rr"]:
        var part=car.find_child(prefix+"_wheel_"+suffix,true,false) as Node3D
        if part==null:
            push_error("Missing independent Cozy wheel "+suffix)
            return false
        part.name="wheel_"+suffix.to_upper()
    return true

func _ready() -> void:
    var prefs=ConfigFile.new()
    if prefs.load(vehicle_pref_path())==OK:
        vehicle_index=clampi(int(prefs.get_value("garage","vehicle",0)),0,VEHICLES.size()-1)
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--vehicle="):
            vehicle_index=clampi(int(arg.trim_prefix("--vehicle=")),0,VEHICLES.size()-1)
        if arg.begins_with("--review="):
            testing=true
            capture_dir=arg.trim_prefix("--review=")
    room()
    car=FLEET.instantiate(vehicle_index)
    if car!=null: add_child(car)
    if car==null: return
    if not prepare_cozy_car():
        get_tree().quit(3)
        return
    sized(car,4.8)
    place_on(car,Vector3(0,0,.45),service_y+.025)
    balance_materials(car,.90)
    if not has_meta("skip_saved_paint"):
        preload("res://scripts/vehicle_materials.gd").apply_saved(car,vehicle_index)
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
    sized(hub,radius*1.48)
    hub.rotation_degrees.z=90
    hub.position=socket-outward*.03
    # Independent replacement mesh; no changes to body or other wheels.
    replacement=wheel.duplicate() as Node3D
    # Independently own the procedural wheel's mesh/material resources.
    # The detached used wheel may change its appearance without mutating the spare.
    if vehicle_index>=2:
        for part in replacement.find_children("*","MeshInstance3D",true,false):
            var m=part as MeshInstance3D
            if m.mesh!=null:
                m.mesh=m.mesh.duplicate(true) as Mesh
    replacement.name="ReplacementWheel"
    add_child(replacement)
    replacement.global_transform=wheel_original
    old_tray=socket+Vector3(1.1,0,-1.35)
    new_tray=socket+Vector3(1.15,0,1.35)
    tool_home=socket+Vector3(1.0,.55,-.80)
    old_tray.y=service_y+radius+.10
    new_tray.y=service_y+radius+.10
    replacement.global_position=new_tray
    replacement.visible=false
    build_brakes(radius)
    ratchet_sound=SFX.make_player(self,"ratchet")
    fit_sound=SFX.make_player(self,"fit")
    ratchet=model("ratchet")
    sized(ratchet,.85)
    ratchet.global_position=tool_home
    ratchet_rest=ratchet.rotation_degrees
    ratchet.visible=false
    # Separate, colour-coded stations; spare wheels rest on their own trays.
    for idx in range(2):
        var slot: Vector3=[old_tray,new_tray][idx]
        var base_pos=Vector3(slot.x,service_y+.05,slot.z)
        var station_color=Color("#cf9a46") if idx==0 else Color("#55a99b")
        block("WheelTray",base_pos,Vector3(.83,.10,1.08),Color("#324e60"))
        for side in [-1,1]:
            block("TrayEdge",base_pos+Vector3(0,.07,float(side)*.50),Vector3(.83,.045,.07),station_color)
        var tag=Label3D.new()
        add_child(tag)
        tag.text="USED" if idx==0 else "NEW"
        tag.font_size=38
        tag.pixel_size=.0033
        tag.modulate=Color("#f5f7f2")
        tag.outline_size=4
        tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
        tag.position=base_pos+Vector3(.06,.12,.0)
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
    elif "--verify-paint-repair" in OS.get_cmdline_user_args(): verify_saved_paint()

func verify_saved_paint() -> void:
    var saved=car.find_child("SavedPaintCoat",true,false) as MeshInstance3D
    if not require(saved!=null,"Saved paint not restored in repair"): return
    if not require(int(saved.get_meta("saved_color"))==vehicle_index and int(saved.get_meta("saved_finish"))==vehicle_index*2,"Wrong independent saved paint in repair"): return
    if not await visible_pixels([saved],5000,"saved_paint_repair"): return
    print("PASS: persisted paint restored in repair")
    get_tree().quit()

func build_brakes(radius: float) -> void:
    brake_disc=MeshInstance3D.new()
    brake_disc.name="BrakeDisc"
    var disc=CylinderMesh.new()
    disc.top_radius=radius*.77
    disc.bottom_radius=radius*.77
    disc.height=.045
    disc.radial_segments=40
    brake_disc.mesh=disc
    brake_disc.material_override=material(Color("#a0a7a9"),.72,.42)
    add_child(brake_disc)
    brake_disc.rotation_degrees.z=90
    brake_disc.global_position=socket-outward*.12
    brake_caliper=MeshInstance3D.new()
    brake_caliper.name="BrakeCaliper"
    var shape=BoxMesh.new()
    shape.size=Vector3(.12,radius*.39,radius*.33)
    brake_caliper.mesh=shape
    brake_caliper.material_override=material(Color("#b94b36"),.2,.42)
    add_child(brake_caliper)
    brake_caliper.global_position=socket-outward*.13+axis_u*radius*.70
    # Keep additional components hidden until the old wheel is removed.
    brake_disc.visible=false
    brake_caliper.visible=false

func mark_worn_wheel() -> void:
    if worn_material_count>0: return
    var meshes=wheel.find_children("*","MeshInstance3D",true,false)
    if wheel is MeshInstance3D: meshes.push_front(wheel)
    for entry in meshes:
        var m=entry as MeshInstance3D
        if m.mesh==null: continue
        for i in range(m.mesh.get_surface_count()):
            var original=m.get_active_material(i) as StandardMaterial3D
            if original==null: continue
            var used=original.duplicate() as StandardMaterial3D
            var c=used.albedo_color
            used.albedo_color=Color(c.r*.63,c.g*.53,c.b*.42,c.a)
            used.roughness=.92
            used.metallic=0.0
            m.set_surface_override_material(i,used)
            worn_material_count+=1

func camera_wide() -> void:
    cam.position=Vector3(7.8,service_y+3.4,6.8)
    cam.look_at(Vector3(-.55,service_y+1.02,.35))
    cam.size=4.95

func camera_close() -> void:
    # Keep the vehicle wheel, the real tool, and both part trays in frame.
    cam.position=socket+Vector3(5.3,1.25,.28)
    cam.look_at(socket+Vector3(.45,.0,0))
    cam.size=3.40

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

func vehicle_pref_path() -> String:
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--vehicle-store="): return arg.trim_prefix("--vehicle-store=")
    return "user://carfixivo_vehicle.cfg"

# Shared vertical action rail. Large labels/icons and clear pressed feedback.
func rail_button(root: Control,id: String,label: String,icon_name: String,index: int,colour: Color) -> Button:
    var b=Button.new()
    b.name=id
    root.add_child(b)
    b.text=label
    b.icon=load("res://assets/ui/"+icon_name+".svg")
    b.expand_icon=true
    b.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
    b.position=Vector2(18,112+index*76)
    b.size=Vector2(208,65)
    b.focus_mode=Control.FOCUS_NONE
    var tone="blue" if id in ["Repair","ChangeCar"] else ("green" if id in ["Wash","Replay"] else ("red" if id=="Paint" else "yellow"))
    preload("res://scripts/menu_theme.gd").style(b,tone,20)
    return b

func next_vehicle() -> void:
    if phase!=0 or testing: return
    var prefs=ConfigFile.new()
    prefs.set_value("garage","vehicle",(vehicle_index+1)%VEHICLES.size())
    prefs.save(vehicle_pref_path())
    get_tree().reload_current_scene()

func icon_tex(parent: Control, name: String, size: int) -> TextureRect:
    var icon=TextureRect.new()
    parent.add_child(icon)
    icon.texture=load("res://assets/ui/"+name+".svg")
    icon.custom_minimum_size=Vector2(size,size)
    icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
    icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
    return icon

func ui() -> void:
    var layer=CanvasLayer.new()
    add_child(layer)
    hud_root=Control.new()
    layer.add_child(hud_root)
    hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    hud_root.mouse_filter=Control.MOUSE_FILTER_IGNORE
    var brand=hud_panel(hud_root,Vector2(18,16),Vector2(350,70),Color("#164764"))
    var brand_row=HBoxContainer.new()
    brand.add_child(brand_row)
    brand_row.mouse_filter=Control.MOUSE_FILTER_IGNORE
    brand_row.add_theme_constant_override("separation",12)
    icon_tex(brand_row,"brand",50)
    var stack=VBoxContainer.new()
    brand_row.add_child(stack)
    stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
    stack.add_theme_constant_override("separation",0)
    title=hud_label(stack,"CARFIXIVO",27,Color("#fff4d9"))
    hud_label(stack,VEHICLE_NAMES[vehicle_index],16,Color("#bde5f1"))
    var status=hud_panel(hud_root,Vector2(885,16),Vector2(375,70),Color("#164764"))
    var status_stack=VBoxContainer.new()
    status.add_child(status_stack)
    status_stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
    status_stack.add_theme_constant_override("separation",2)
    badge=hud_label(status_stack,"TYRE SERVICE",17,Color("#ffdf83"))
    var steps=HBoxContainer.new()
    status_stack.add_child(steps)
    steps.mouse_filter=Control.MOUSE_FILTER_IGNORE
    steps.add_theme_constant_override("separation",6)
    for i in range(6):
        var dot=PanelContainer.new()
        steps.add_child(dot)
        dot.custom_minimum_size=Vector2(48,31)
        dot.mouse_filter=Control.MOUSE_FILTER_IGNORE
        hud_step_icons.append(dot)
        var dot_label=hud_label(dot,str(i+1),18)
        dot_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
        step_dots.append(dot_label)
    var bottom=hud_panel(hud_root,Vector2(260,605),Vector2(760,99),Color("#164764"))
    var row=HBoxContainer.new()
    bottom.add_child(row)
    row.mouse_filter=Control.MOUSE_FILTER_IGNORE
    row.add_theme_constant_override("separation",14)
    hud_symbol=icon_tex(row,"inspect",66)
    var v=VBoxContainer.new()
    row.add_child(v)
    v.mouse_filter=Control.MOUSE_FILTER_IGNORE
    v.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    v.add_theme_constant_override("separation",2)
    step_title=hud_label(v,"INSPECT",19,Color("#ffdc77"))
    hint=hud_label(v,"",23)
    meter=ProgressBar.new()
    meter.show_percentage=false
    meter.mouse_filter=Control.MOUSE_FILTER_IGNORE
    meter.custom_minimum_size=Vector2(0,12)
    meter.max_value=13
    v.add_child(meter)
    var fill=panel_style(Color("#70c994"))
    fill.set_border_width_all(0)
    fill.shadow_size=0
    fill.content_margin_top=0
    fill.content_margin_bottom=0
    meter.add_theme_stylebox_override("fill",fill)
    var track=panel_style(Color("#0b3147"))
    track.shadow_size=0
    track.content_margin_top=0
    track.content_margin_bottom=0
    meter.add_theme_stylebox_override("background",track)
    switch_car=rail_button(hud_root,"ChangeCar","Change car","car",0,Color("#246ca8"))
    switch_car.pressed.connect(next_vehicle)
    var wash_button=rail_button(hud_root,"Wash","Car wash","water",1,Color("#198d9c"))
    wash_button.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/WashBay.tscn"))
    wash_button.visible=not testing
    var paint_button=rail_button(hud_root,"Paint","Paint shop","paint",2,Color("#8452aa"))
    paint_button.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/PaintBay.tscn"))
    paint_button.visible=not testing
    replay=rail_button(hud_root,"Replay","Repair again","done",3,Color("#31896f"))
    replay.pressed.connect(func(): get_tree().reload_current_scene())
    replay.visible=false
    var home_button=rail_button(hud_root,"Home","Home","brand",4,Color("#e5b342"))
    home_button.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/MainMenu.tscn"))
    home_button.visible=not testing

func update_ui() -> void:
    var messages=["Touch the marked wheel","Drag and hold on each bolt","Move the old tyre to USED","Fit the NEW tyre on the hub","Hold on every bolt to tighten","Excellent work!"]
    var names=["INSPECT THE CAR","LOOSEN FIVE BOLTS","REMOVE THE TYRE","FIT THE NEW TYRE","TIGHTEN FIVE BOLTS","SERVICE COMPLETE"]
    var symbols=["inspect","wrench","wheel","wheel","wrench","done"]
    hint.text=messages[phase]
    step_title.text=names[phase]
    hud_symbol.texture=load("res://assets/ui/"+symbols[phase]+".svg")
    badge.text="ORDER %02d  /  STEP %d OF 6"%[vehicle_index+1,phase+1]
    for i in range(step_dots.size()):
        var tone=Color("#368e73") if i<phase else (Color("#c89035") if i==phase else Color("#244d62"))
        var st=panel_style(tone)
        st.shadow_size=0
        st.set_corner_radius_all(9)
        st.content_margin_left=4
        st.content_margin_right=4
        st.content_margin_top=1
        st.content_margin_bottom=1
        hud_step_icons[i].add_theme_stylebox_override("panel",st)
        step_dots[i].text="✓" if i<phase else str(i+1)
        step_dots[i].modulate=Color.WHITE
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
        mark_worn_wheel()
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
            brake_disc.visible=true
            brake_caliper.visible=true
            fit_sound.play()
            replacement.visible=true
        else:
            wheel.global_transform=wheel_original
    elif dragging=="new":
        if near(p,socket,100):
            replacement.global_transform=wheel_original
            phase=4
            brake_disc.visible=false
            brake_caliper.visible=false
            fit_sound.play()
            loose.fill(false)
            for lug in lugs: lug.visible=true
            ratchet.visible=true
        else:
            replacement.global_position=new_tray
    elif dragging=="tool":
        ratchet.global_position=tool_home
        ratchet.rotation_degrees=ratchet_rest
    dragging=""
    held_lug=-1
    held_time=0
    update_ui()

func advance_hold(delta: float) -> void:
    if dragging!="tool" or not phase in [1,4]: return
    var found=-1
    var best=25.0
    for i in range(5):
        if loose[i] or cam.is_position_behind(lugs[i].global_position): continue
        var distance=cam.unproject_position(lugs[i].global_position).distance_to(pointer)
        if distance<best:
            found=i
            best=distance
    if found<0:
        held_lug=-1
        held_time=0
        return
    if held_lug!=found:
        held_lug=found
        held_time=0
    held_time+=delta
    ratchet.rotation_degrees=ratchet_rest+Vector3(sin(held_time*40)*18,0,0)
    if held_time<duration: return
    loose[found]=true
    ratchet_sound.play()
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
            if not testing: Career.finish_service("repair",vehicle_index)
        dragging=""
        ratchet.global_position=tool_home
        ratchet.rotation_degrees=ratchet_rest
    update_ui()

func _process(delta: float) -> void:
    if ready_ok and not testing:
        advance_hold(delta)
        guide_clock+=delta
        if guide.visible: guide.scale=Vector3.ONE*(1.0+.035*sin(guide_clock*5.0))

func _unhandled_input(event: InputEvent) -> void:
    if testing or not ready_ok: return
    if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
        if event.pressed: press(event.position)
        else: release(event.position)
    elif event is InputEventMouseMotion:
        move(event.position)

func capture(name: String) -> void:
    await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var image=get_viewport().get_texture().get_image()
    var err=image.save_png(capture_dir+"/"+name+".png")
    assert(err==OK,"Could not save actual viewport")
    if name=="00-workshop-exterior": return
    var white=0
    var sampled=0
    for y in range(108,mini(595,image.get_height()),3):
        for x in range(24,mini(1256,image.get_width()),3):
            var c=image.get_pixel(x,y)
            if minf(c.r,minf(c.g,c.b))>=.96: white+=1
            sampled+=1
    var fraction=float(white)/maxi(1,sampled)
    print("EXPOSURE ",name,": ",fraction)
    if fraction>.18:
        push_error("Too much near-white clipping in "+name)
        get_tree().quit(7)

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
    cam.position=Vector3(17,12,15)
    cam.look_at(Vector3(-2.1,1.2,-.4))
    cam.size=9.6
    await capture("00-workshop-exterior")
    camera_wide()
    if not require(full_shell.find_child("car-workshop_car_display",true,false)==null and full_shell.find_child("car-workshop_car_glass",true,false)==null,"Display car nodes still present"): return
    if not require(bounds(full_shell).end.x<bounds(car).position.x-.55,"Workshop equipment intrudes into service corridor"): return
    if not require(hud_step_icons.size()==6 and hud_symbol.texture!=null,"HUD assets missing"): return
    if not await visible_pixels([car,wheel],90000,"inspection_car"): return
    if not await visible_pixels([full_shell],8000,"workshop_background"): return
    await capture("01-inspection")
    press(cam.unproject_position(socket))
    if not require(phase==1 and worn_material_count>0,"Inspection or worn tyre finish failed"): return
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
    if not require(brake_disc.visible and brake_caliper.visible,"Brake assembly not exposed"): return
    if not await visible_pixels([hub],800,"exposed_hub"): return
    if not await visible_pixels([replacement],3500,"replacement_in_tray"): return
    await capture("03-exposed-hub")
    press(cam.unproject_position(replacement.global_position))
    move(cam.unproject_position(socket))
    release(pointer)
    if not require(phase==4 and replacement.global_position.distance_to(socket)<.01 and not brake_disc.visible and not brake_caliper.visible,"Replacement fitting or brake visibility failed"): return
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

var touch_router=preload("res://scripts/touch_router.gd").new()
func _input(e: InputEvent) -> void:
    if testing or not ready_ok or not is_instance_valid(hud_root): return
    if e is InputEventScreenTouch or e is InputEventScreenDrag:
        touch_router.route(e,hud_root,get_viewport(),press,move,release)

func _notification(what: int) -> void:
    if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED] and ready_ok and not testing:
        touch_router.cancel()
        release(Vector2(-10000,-10000))
