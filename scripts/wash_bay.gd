extends Node3D
# Reuse the approved physical workshop and car, never a screenshot.
const REPAIR = preload("res://scenes/RepairBay.tscn")
var bay
var touch_root: Control
var camera: Camera3D
var car: Node3D
var surface_faces := PackedVector3Array()
var broadphase=preload("res://scripts/screen_triangles.gd").new()
var spots: Array[Dictionary] = []
var side := 0
var stage := 0
var visited := 0
var held := false
var finger := -1
var cursor := Vector2.ZERO
var last := Vector2.ZERO
var tool: Node3D
var gun: Node3D
var sponge: Node3D
var spray_drops: Array[MeshInstance3D] = []
var home := Vector3.ZERO
var water_target := Vector3.ZERO
var hud_hint: Label
var hud_step: Label
var hud_progress: ProgressBar
var hud_icon: TextureRect
var hud_count: Label
var finished := false
var review_dir := ""
var clock := 0.0
var report: Array[Dictionary] = []
var restart: Button
var wash_pad: MeshInstance3D
const PATCH_SHADER = preload("res://assets/materials/wash_surface.gdshader")
var spray_active := false
var spray_normal := Vector3.UP
var splash_drops: Array[MeshInstance3D] = []
const JET_SHADER = preload("res://assets/materials/wash_jet.gdshader")
var jet: MeshInstance3D
var distribution: Array[Dictionary] = []
var job_seed: int = 0
const RUNOFF_SHADER = preload("res://assets/materials/wash_runoff.gdshader")
var runoff_nodes: Array[MeshInstance3D] = []
var runoff_cursor := 0
var runoff_last := -10.0
var runoff_report := 0
var washer_sound: AudioStreamPlayer
var scrub_sound: AudioStreamPlayer
const SFX=preload("res://scripts/service_sfx.gd")

func _ready() -> void:
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--wash-review="):
            review_dir=arg.trim_prefix("--wash-review=")
    bay=REPAIR.instantiate()
    add_child(bay)
    if not bay.ready_ok:
        push_error("Approved workshop did not initialise")
        get_tree().quit(2)
        return
    bay.ready_ok=false
    bay.set_process(false)
    bay.set_process_unhandled_input(false)
    bay.set_process_input(false)
    bay.hud_root.visible=false
    bay.guide.visible=false
    bay.hub.visible=false
    bay.ratchet.visible=false
    bay.replacement.visible=false
    for lug in bay.lugs: lug.visible=false
    for n in bay.get_children():
        if String(n.name).begins_with("WheelTray") or String(n.name).begins_with("TrayEdge") or n is Label3D:
            if n is Node3D: n.visible=false
    car=bay.car
    bay.wheel.reparent(car,true)
    camera=bay.cam
    camera.position=Vector3(8.1,bay.service_y+3.0,3.4)
    camera.look_at(Vector3(0,bay.service_y+1.0,.45))
    camera.size=4.6
    # A dedicated, low-profile wash mat and drainage slots, with no walls
    # or floor geometry covering the car.
    wash_pad=bay.block("WashMat",Vector3(0,bay.service_y+.002,.45),Vector3(3.30,.004,5.15),Color("#426a7b"))
    for z in range(8):
        bay.block("DrainSlot",Vector3(1.53,bay.service_y+.006,-1.55+z*.56),Vector3(.16,.006,.07),Color("#243f50"))
    home=camera.project_position(Vector2(1100,480),camera.global_position.distance_to(Vector3(0,1,.45))-.75)
    # Original model built from curved casing, tapered metal lance, rubber
    # grip, nozzle collar, trigger and hose connector. No image placeholders.
    gun=Node3D.new()
    gun.name="PressureWasher"
    add_child(gun)
    curved(gun,Vector3(0,.025,.035),Vector3(.26,.24,.49),Color("#1789be"),0.06)
    curved(gun,Vector3(0,.025,.19),Vector3(.20,.19,.23),Color("#214d68"),0.0)
    curved(gun,Vector3(0,-.19,.14),Vector3(.16,.37,.19),Color("#263e4b"),0.0)
    for i in range(5):
        piece(gun,Vector3(0,-.09-i*.047,.215),Vector3(.17,.018,.033),Color("#4e6471"))
    tube(gun,Vector3(0,.025,-.29),.064,.055,.39,Color("#c3d6de"),.7)
    tube(gun,Vector3(0,.025,-.51),.093,.079,.14,Color("#f2b643"),.15)
    tube(gun,Vector3(0,.025,-.60),.063,.052,.07,Color("#293f4e"),.25)
    curved(gun,Vector3(0,-.11,-.022),Vector3(.13,.15,.075),Color("#f5c759"),.08)
    piece(gun,Vector3(0,-.25,-.015),Vector3(.08,.045,.24),Color("#314f60"))
    var connector=Node3D.new()
    gun.add_child(connector)
    connector.position=Vector3(0,-.39,.14)
    connector.rotation_degrees.x=90
    tube(connector,Vector3.ZERO,.047,.047,.10,Color("#b1c3ca"),.6)
    sponge=Node3D.new()
    sponge.name="WashSponge"
    add_child(sponge)
    curved(sponge,Vector3.ZERO,Vector3(.49,.19,.35),Color("#ffd267"),0.0)
    curved(sponge,Vector3(0,-.075,0),Vector3(.48,.075,.34),Color("#4ba98e"),0.0)
    # Reuse two meshes/materials instead of allocating per frame.
    var drop_mesh=SphereMesh.new()
    drop_mesh.radius=1.0
    drop_mesh.height=2.0
    drop_mesh.radial_segments=8
    drop_mesh.rings=4
    var water=bay.material(Color("#9eeaff"),0.0,.19)
    water.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    for i in range(60):
        var drop=MeshInstance3D.new()
        drop.mesh=drop_mesh
        drop.material_override=water
        drop.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(drop)
        drop.visible=false
        spray_drops.append(drop)
    for i in range(24):
        var drop=MeshInstance3D.new()
        drop.mesh=drop_mesh
        drop.material_override=water
        drop.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(drop)
        drop.visible=false
        splash_drops.append(drop)
    jet=MeshInstance3D.new()
    jet.name="ContinuousPressureFan"
    var arrays=[]
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3(-.035,0,0),Vector3(.035,0,0),Vector3(-.36,0,-1),Vector3(.36,0,-1)])
    arrays[Mesh.ARRAY_TEX_UV]=PackedVector2Array([Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(1,1)])
    arrays[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,1,3,2])
    var fan_mesh=ArrayMesh.new()
    fan_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    jet.mesh=fan_mesh
    var fan_mat=ShaderMaterial.new()
    fan_mat.shader=JET_SHADER
    jet.material_override=fan_mat
    jet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(jet)
    jet.visible=false
    # Bounded reusable pool of projected water films.
    for i in range(12):
        var runoff=MeshInstance3D.new()
        var mat=ShaderMaterial.new()
        mat.shader=RUNOFF_SHADER
        mat.set_shader_parameter("strength",0.0)
        runoff.material_override=mat
        runoff.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(runoff)
        runoff.visible=false
        runoff_nodes.append(runoff)
    job_seed=701+int(bay.vehicle_index)*7919 if review_dir!="" else int(Time.get_ticks_msec())%1000000
    washer_sound=SFX.make_player(self,"wash",true)
    scrub_sound=SFX.make_player(self,"scrub",true)
    create_hud()
    if not setup_surface():
        get_tree().quit(3)
        return
    refresh()
    if review_dir!="": review()
    elif "--verify-paint-wash" in OS.get_cmdline_user_args(): verify_saved_paint()

func verify_saved_paint() -> void:
    var saved=car.find_child("SavedPaintCoat",true,false) as MeshInstance3D
    if not bay.require(saved!=null,"Saved paint not restored in wash"): return
    if not bay.require(int(saved.get_meta("saved_color"))==bay.vehicle_index and int(saved.get_meta("saved_finish"))==bay.vehicle_index*2,"Wrong independent saved paint in wash"): return
    if not await bay.visible_pixels([saved],5000,"saved_paint_wash"): return
    print("PASS: persisted paint restored in wash")
    get_tree().quit()

func piece(parent: Node3D, p: Vector3, size: Vector3, color: Color) -> void:
    var obj=MeshInstance3D.new()
    var b=BoxMesh.new()
    b.size=size
    obj.mesh=b
    obj.material_override=bay.material(color,.08,.42)
    parent.add_child(obj)
    obj.position=p

func curved(parent: Node3D,p: Vector3,dimensions: Vector3,color: Color,metal: float) -> void:
    var m=MeshInstance3D.new()
    var mesh=SphereMesh.new()
    mesh.radius=.5
    mesh.height=1.0
    mesh.radial_segments=20
    mesh.rings=10
    m.mesh=mesh
    m.material_override=bay.material(color,metal,.38)
    parent.add_child(m)
    m.position=p
    m.scale=dimensions

func tube(parent: Node3D,p: Vector3,front: float,back: float,length: float,color: Color,metal: float) -> void:
    var m=MeshInstance3D.new()
    var mesh=CylinderMesh.new()
    mesh.top_radius=front
    mesh.bottom_radius=back
    mesh.height=length
    mesh.radial_segments=20
    m.mesh=mesh
    m.material_override=bay.material(color,metal,.32)
    parent.add_child(m)
    m.position=p
    m.rotation_degrees.x=-90

func collect_faces() -> void:
    surface_faces.clear()
    broadphase.clear()
    for entry in car.find_children("*","MeshInstance3D",true,false):
        var m=entry as MeshInstance3D
        if m.mesh==null or not m.is_visible_in_tree(): continue
        for point in m.mesh.get_faces():
            surface_faces.append(m.global_transform*point)
    for i in range(0,surface_faces.size()-2,3):
        broadphase.insert(camera,surface_faces[i],surface_faces[i+1],surface_faces[i+2],i)

func surface_at(p: Vector2) -> Dictionary:
    var origin=camera.project_ray_origin(p)
    var direction=camera.project_ray_normal(p)
    var nearest=INF
    var result: Dictionary={}
    for i in broadphase.query(p):
        var a=surface_faces[i]
        var b=surface_faces[i+1]
        var c=surface_faces[i+2]
        var hit=Geometry3D.ray_intersects_triangle(origin,direction,a,b,c)
        if hit==null: continue
        var at: Vector3=hit
        var dist=origin.distance_squared_to(at)
        if dist>=nearest: continue
        var normal=(b-a).cross(c-a).normalized()
        if normal.dot(direction)>0: normal=-normal
        nearest=dist
        result={"point":at,"normal":normal}
    return result

# Project a small tessellated UV patch onto the real visible car triangles.
# Invalid samples or steep discontinuities are discarded, preventing floating blobs.
func conform_mesh(p: Vector3,normal: Vector3,extent: Vector2) -> ArrayMesh:
    const N=5
    var center=camera.unproject_position(p)
    var verts=PackedVector3Array()
    var uv=PackedVector2Array()
    var indices=PackedInt32Array()
    var valid: Array[bool]=[]
    for y in range(N):
        for x in range(N):
            var tex=Vector2(float(x)/float(N-1),float(y)/float(N-1))
            var screen=center+(tex-Vector2(.5,.5))*extent
            var hit=surface_at(screen)
            var good=false
            var point=p
            if not hit.is_empty():
                var at: Vector3=hit["point"]
                var n: Vector3=hit["normal"]
                good=at.distance_to(p)<.90 and n.dot(normal)>.30
                if good: point=at+n*.012
            valid.append(good)
            verts.append(point)
            uv.append(tex)
    for y in range(N-1):
        for x in range(N-1):
            var q=y*N+x
            for tri in [[q,q+1,q+N],[q+1,q+N+1,q+N]]:
                if valid[tri[0]] and valid[tri[1]] and valid[tri[2]]:
                    for i in tri: indices.append(i)
    if indices.is_empty(): return null
    # Compute distance to the actual clipped mesh boundary, not just the
    # rectangular UV border. Fade alpha along open edges on curved panels.
    var edges: Dictionary={}
    for i in range(0,indices.size(),3):
        for e in [[indices[i],indices[i+1]],[indices[i+1],indices[i+2]],[indices[i+2],indices[i]]]:
            var key=Vector2i(mini(e[0],e[1]),maxi(e[0],e[1]))
            edges[key]=int(edges.get(key,0))+1
    var boundary: Array[Vector2i]=[]
    for key in edges:
        if edges[key]==1: boundary.append(key)
    var colors=PackedColorArray()
    for i in range(uv.size()):
        var distance=1.0
        for edge in boundary:
            var nearest=Geometry2D.get_closest_point_to_segment(uv[i],uv[edge.x],uv[edge.y])
            distance=minf(distance,uv[i].distance_to(nearest))
        colors.append(Color(1,1,1,clampf(distance/.19,0.0,1.0)))
    var arrays=[]
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX]=verts
    arrays[Mesh.ARRAY_TEX_UV]=uv
    arrays[Mesh.ARRAY_COLOR]=colors
    arrays[Mesh.ARRAY_INDEX]=indices
    var mesh=ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    return mesh

func patch(mesh: ArrayMesh,foam: bool,idx: int,opacity: float,style: float) -> MeshInstance3D:
    var node=MeshInstance3D.new()
    node.mesh=mesh
    var mat=ShaderMaterial.new()
    mat.shader=PATCH_SHADER
    mat.set_shader_parameter("foam",foam)
    mat.set_shader_parameter("seed",float(idx)*.731+float(job_seed%97)*.13+1.0)
    mat.set_shader_parameter("density",opacity)
    mat.set_shader_parameter("shape_style",style)
    mat.set_shader_parameter("strength",0.0 if foam else 1.0)
    node.material_override=mat
    node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    node.extra_cull_margin=.10
    add_child(node)
    return node

func fade_patch(node: MeshInstance3D,value: float) -> void:
    var mat=node.material_override as ShaderMaterial
    var old=float(mat.get_shader_parameter("strength"))
    if value>0.0: node.visible=true
    var tw=node.create_tween()
    tw.tween_method(func(v: float): mat.set_shader_parameter("strength",v),old,value,.18)
    if value<=0.0:
        tw.tween_callback(func(): node.visible=false)

func setup_surface() -> bool:
    clear_runoff()
    for item in spots:
        item["mud"].visible=false
        item["foam"].visible=false
        item["mud"].queue_free()
        item["foam"].queue_free()
    spots.clear()
    collect_faces()
    # Irregular, seeded sampling of the real projected car. Bias dirt toward
    # lower body panels and wheel spray areas, with sparse marks on upper panels.
    var rng=RandomNumberGenerator.new()
    rng.seed=job_seed+side*104729
    var car_box: AABB=bay.bounds(car)
    var chosen: Array[Vector2]=[]
    var candidates: Array[Vector2]=[]
    # Jittered candidates are shuffled using the same seeded generator.
    for y in range(238,520,46):
        for x in range(350,960,54):
            candidates.append(Vector2(x+rng.randf_range(-23,23),y+rng.randf_range(-19,19)))
    for i in range(candidates.size()-1,0,-1):
        var j=rng.randi_range(0,i)
        var tmp=candidates[i]
        candidates[i]=candidates[j]
        candidates[j]=tmp
    for attempt in range(2):
        for p in candidates:
            if spots.size()>=30: break
            if attempt==1 and spots.size()>=18: break
            var spaced=true
            for previous in chosen:
                if previous.distance_to(p)<(38.0 if attempt==0 else 32.0):
                    spaced=false
                    break
            if not spaced: continue
            var hit=surface_at(p)
            if hit.is_empty(): continue
            var pos: Vector3=hit["point"]
            var norm: Vector3=hit["normal"]
            if pos.y<bay.service_y+.25: continue
            var height=clampf((pos.y-car_box.position.y)/maxf(.1,car_box.size.y),0.0,1.0)
            if attempt==0 and rng.randf()>lerpf(.95,.38,height): continue
            var size_px=Vector2(rng.randf_range(42,119),rng.randf_range(31,88))
            var style=rng.randf()
            var opacity=lerpf(.98,.57,height)*rng.randf_range(.76,1.0)
            var mud_mesh=conform_mesh(pos,norm,size_px)
            if mud_mesh==null: continue
            # Larger overlapping soap regions, separately projected to follow
            # the panels instead of scaling dirt geometry off the body.
            var foam_mesh=conform_mesh(pos,norm,Vector2(maxf(100,size_px.x*1.48),maxf(86,size_px.y*1.55)))
            if foam_mesh==null: foam_mesh=mud_mesh
            var idx=spots.size()+side*100
            var dirty=patch(mud_mesh,false,idx,opacity,style)
            var bubbles=patch(foam_mesh,true,idx,1.0,style)
            bubbles.visible=false
            spots.append({"at":pos,"normal":norm,"mud":dirty,"foam":bubbles,"hit":false})
            chosen.append(p)
            distribution.append({"side":side+1,"screen":[p.x,p.y],"size":[size_px.x,size_px.y],"height":height,"opacity":opacity,"style":style})
    if spots.size()<12:
        push_error("Insufficient actual car surface targets: "+str(spots.size()))
        return false
    stage=0
    visited=0
    held=false
    print("WASH SIDE ",side+1," targets: ",spots.size())
    return true

# Water flows down a narrow, mesh-conforming film. No free-floating plane
# crosses the silhouette; a new film reuses one slot of the bounded pool.
func clear_runoff() -> void:
    for node in runoff_nodes:
        node.visible=false
        node.set_meta("expiry",0.0)

func add_runoff(pos: Vector3,normal: Vector3) -> void:
    if clock-runoff_last<.10 and review_dir=="": return
    var screen=camera.unproject_position(pos)
    var down: Vector3=Vector3.DOWN-normal*Vector3.DOWN.dot(normal)
    if down.length_squared()<.03: down=Vector3.DOWN
    var down_screen=camera.unproject_position(pos+down.normalized()*.35)-screen
    if down_screen.y<3.0: down_screen=Vector2(0,22)
    var center_hit=surface_at(screen+down_screen*.72)
    if center_hit.is_empty(): return
    var at: Vector3=center_hit["point"]
    var n: Vector3=center_hit["normal"]
    if at.distance_to(pos)>.65 or n.dot(normal)<.30: return
    var film=conform_mesh(at,n,Vector2(60,100))
    if film==null: return
    var node=runoff_nodes[runoff_cursor]
    runoff_cursor=(runoff_cursor+1)%runoff_nodes.size()
    node.mesh=film
    var mat=node.material_override as ShaderMaterial
    mat.set_shader_parameter("strength",1.0)
    mat.set_shader_parameter("seed",float(runoff_cursor)*1.71)
    mat.set_shader_parameter("birth",clock)
    node.set_meta("birth",clock)
    node.set_meta("expiry",clock+2.2)
    node.visible=true
    runoff_last=clock
    runoff_report+=1

func advance_runoff() -> void:
    for node in runoff_nodes:
        if not node.visible: continue
        var remain=float(node.get_meta("expiry",0.0))-clock
        if remain<=0.0:
            node.visible=false
            continue
        var mat=node.material_override as ShaderMaterial
        mat.set_shader_parameter("age",clock-float(node.get_meta("birth",clock)))
        mat.set_shader_parameter("strength",clampf(remain/.8,0.0,1.0))

func create_hud() -> void:
    var layer=CanvasLayer.new()
    add_child(layer)
    var root=Control.new()
    touch_root=root
    layer.add_child(root)
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter=Control.MOUSE_FILTER_IGNORE
    var title_panel=bay.hud_panel(root,Vector2(18,16),Vector2(385,76),Color("#164764"))
    var title_row=HBoxContainer.new()
    title_panel.add_child(title_row)
    title_row.mouse_filter=Control.MOUSE_FILTER_IGNORE
    bay.icon_tex(title_row,"water",52)
    var title_stack=VBoxContainer.new()
    title_row.add_child(title_stack)
    title_stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
    bay.hud_label(title_stack,"CARFIXIVO",27,Color("#fff4d9"))
    bay.hud_label(title_stack,"3D CAR WASH",17,Color("#bde5f1"))
    var right=bay.hud_panel(root,Vector2(935,16),Vector2(325,70),Color("#164764"))
    hud_count=bay.hud_label(right,"",21,Color("#ffdf83"))
    var bottom=bay.hud_panel(root,Vector2(250,605),Vector2(780,99),Color("#164764"))
    var row=HBoxContainer.new()
    bottom.add_child(row)
    row.mouse_filter=Control.MOUSE_FILTER_IGNORE
    hud_icon=bay.icon_tex(row,"water",66)
    var stack=VBoxContainer.new()
    row.add_child(stack)
    stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
    stack.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    stack.add_theme_constant_override("separation",2)
    hud_step=bay.hud_label(stack,"",19,Color("#ffdf83"))
    hud_hint=bay.hud_label(stack,"",23)
    hud_progress=ProgressBar.new()
    stack.add_child(hud_progress)
    hud_progress.show_percentage=false
    hud_progress.custom_minimum_size=Vector2(0,14)
    hud_progress.max_value=6
    hud_progress.mouse_filter=Control.MOUSE_FILTER_IGNORE
    hud_progress.add_theme_stylebox_override("fill",bay.panel_style(Color("#69c995")))
    var back: Button=bay.rail_button(root,"Repair","Tyre service","wrench",0,Color("#246ca8"))
    back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/RepairBay.tscn"))
    var paint_button: Button=bay.rail_button(root,"Paint","Paint shop","paint",1,Color("#8452aa"))
    paint_button.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/PaintBay.tscn"))
    restart=bay.rail_button(root,"Replay","Wash again","done",2,Color("#31896f"))
    restart.pressed.connect(func(): get_tree().reload_current_scene())
    restart.visible=false
    var home_button: Button=bay.rail_button(root,"Home","Home","brand",3,Color("#e5b342"))
    home_button.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/MainMenu.tscn"))

func refresh() -> void:
    var labels=["RINSE THE DIRT","SCRUB WITH SPONGE","RINSE THE FOAM"]
    var instructions=["Drag the spray gun over the dirt","Drag the sponge over all marked areas","Spray away every foam patch"]
    hud_step.text="WASH COMPLETE" if finished else labels[stage]
    hud_hint.text="Both sides are clean!" if finished else instructions[stage]
    hud_count.text="COMPLETE" if finished else "SIDE %d / 2   •   %d / 3"%[side+1,stage+1]
    hud_progress.value=6 if finished else side*3+stage+float(visited)/maxi(1,spots.size())
    hud_icon.texture=load("res://assets/ui/"+("done" if finished else ("sponge" if stage==1 else "water"))+".svg")
    gun.visible=not finished and stage!=1
    sponge.visible=not finished and stage==1
    tool=sponge if stage==1 else gun
    if not held:
        tool.global_position=home
        tool.rotation_degrees=Vector3(-10,-35,0)
    restart.visible=finished

func grab(p: Vector2) -> void:
    if finished: return
    if camera.unproject_position(tool.global_position).distance_to(p)>95: return
    held=true
    spray_active=false
    cursor=p
    last=p

func stroke(p: Vector2) -> void:
    if not held or finished: return
    cursor=p
    var hit=surface_at(p)
    if hit.is_empty():
        stop_spray()
        tool.global_position=camera.project_position(p,camera.global_position.distance_to(Vector3(0,1,.45))-.85)
        return
    var pos: Vector3=hit["point"]
    var norm: Vector3=hit["normal"]
    water_target=pos
    spray_normal=norm
    spray_active=stage!=1
    if stage==1:
        if washer_sound.playing: washer_sound.stop()
        if not scrub_sound.playing: scrub_sound.play()
        tool.global_position=pos+norm*.11
        tool.basis=Basis.looking_at(norm,Vector3.UP if absf(norm.dot(Vector3.UP))<.92 else Vector3.RIGHT)
    else:
        if scrub_sound.playing: scrub_sound.stop()
        if not washer_sound.playing: washer_sound.play()
        # Avoid aiming the stream straight down the orthographic viewing axis.
        # Keep the nozzle on the visible side of the panel, but offset it
        # laterally in the image so the full fan is readable on both cars.
        var right=camera.global_transform.basis.x.normalized()
        var view_dir=camera.global_transform.basis.z.normalized()
        var vertical=camera.global_transform.basis.y.normalized()
        var screen_x=camera.unproject_position(pos).x
        var lateral_sign=1.0 if screen_x<700.0 else -1.0
        var lateral=right*lateral_sign*1.20+vertical*.32
        # Do not let the lateral offset put the gun inside the panel.
        var inward=minf(0.0,lateral.dot(norm))
        lateral-=norm*inward
        tool.global_position=pos+norm*.90+view_dir*.50+lateral
        tool.look_at(pos,Vector3.UP)
    for item in spots:
        if item["hit"]: continue
        var at: Vector3=item["at"]
        if camera.unproject_position(at).distance_to(p)>39 or at.distance_to(pos)>.30: continue
        item["hit"]=true
        visited+=1
        if stage==0:
            fade_patch(item["mud"],.38)
            add_runoff(at,norm)
        elif stage==1:
            fade_patch(item["mud"],0.0)
            fade_patch(item["foam"],1.0)
        else:
            fade_patch(item["foam"],0.0)
            add_runoff(at,norm)
    if visited==spots.size():
        report.append({"side":side+1,"stage":stage+1,"targets":visited})
        held=false
        if stage<2:
            stage+=1
            visited=0
            for item in spots: item["hit"]=false
        elif side==0:
            side=1
            car.rotate_y(PI)
            if not setup_surface():
                get_tree().quit(3)
                return
        else:
            finished=true
            if review_dir=="": Career.finish_service("wash",int(bay.vehicle_index))
        stop_spray()
    refresh()
    if spray_active and held: update_spray()

func drag(p: Vector2) -> void:
    if not held: return
    var count=clampi(ceili(last.distance_to(p)/18),1,32)
    for i in range(1,count+1):
        if not held: break
        stroke(last.lerp(p,float(i)/count))
    last=p

func stop_spray() -> void:
    spray_active=false
    if is_instance_valid(washer_sound): washer_sound.stop()
    if is_instance_valid(scrub_sound): scrub_sound.stop()
    jet.visible=false
    for drop in spray_drops: drop.visible=false
    for drop in splash_drops: drop.visible=false

func drop_tool() -> void:
    held=false
    tool.global_position=home
    tool.rotation_degrees=Vector3(-10,-35,0)
    stop_spray()

func update_spray() -> void:
    if not held or not spray_active or stage==1 or finished: return
    var nozzle=gun.global_position+gun.global_transform.basis*Vector3(0,.025,-.63)
    var aim=(water_target-nozzle).normalized()
    if aim.length_squared()<.01: return
    # The spray sheet faces the camera while its long axis follows the
    # physical nozzle-to-panel direction.
    var view=camera.global_transform.basis.z.normalized()
    var face_up=(view-aim*view.dot(aim)).normalized()
    if face_up.length_squared()<.01: face_up=Vector3.UP if absf(aim.y)<.93 else Vector3.RIGHT
    jet.global_position=nozzle
    jet.basis=Basis.looking_at(aim,face_up)
    jet.scale=Vector3(1.0,1.0,nozzle.distance_to(water_target))
    jet.extra_cull_margin=1.0
    jet.visible=true
    var across=jet.global_transform.basis.x.normalized()
    var up=jet.global_transform.basis.y.normalized()
    for i in range(spray_drops.size()):
        var t=fmod(clock*7.0+float(i)/float(spray_drops.size()),1.0)
        var fan=(float(i%15)-7.0)/7.0
        var spread=across*fan*.29*t+up*sin(float(i)*2.4)*.11*t
        var d=spray_drops[i]
        d.visible=true
        d.global_position=nozzle.lerp(water_target,t)+spread
        d.basis=Basis.looking_at(aim,Vector3.UP if absf(aim.y)<.93 else Vector3.RIGHT)
        d.scale=Vector3(.018,.018,.060+float(i%3)*.019)
    for i in range(splash_drops.size()):
        var t=fmod(clock*4.0+float(i)/float(splash_drops.size()),1.0)
        var theta=float(i)*TAU/float(splash_drops.size())
        var d=splash_drops[i]
        d.visible=true
        d.global_position=water_target+spray_normal*(.025+.26*sin(t*PI))+across*cos(theta)*t*.36+up*sin(theta)*t*.23
        d.scale=Vector3.ONE*(.029*(1.0-t)+.009)

func _process(delta: float) -> void:
    clock+=delta
    advance_runoff()
    if review_dir=="": update_spray()

func _unhandled_input(e: InputEvent) -> void:
    if review_dir!="": return
    if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
        if e.pressed: grab(e.position)
        else: drop_tool()
    elif e is InputEventMouseMotion: drag(e.position)

func capture(name: String) -> void:
    await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var err=get_viewport().get_texture().get_image().save_png(review_dir+"/"+name+".png")
    assert(err==OK)

func targets(kind: String) -> Array:
    var nodes: Array=[]
    for item in spots:
        nodes.append(item[kind])
    return nodes

func review() -> void:
    await get_tree().process_frame
    if not await bay.visible_pixels(targets("mud"),1200,"wash_visible_dirt"): return
    if not await bay.visible_pixels([gun],350,"wash_visible_gun"): return
    await capture("01-dirty")
    # Touching the car without picking up a tool is not a valid wash.
    var p=camera.unproject_position(spots[0]["at"])
    grab(p)
    stroke(p)
    if not bay.require(visited==0,"Wash progressed without grabbing tool"): return
    var spray_captured=false
    for expected_side in range(2):
        for expected_stage in range(3):
            if not bay.require(side==expected_side and stage==expected_stage,"Unexpected wash state"): return
            var points: Array[Vector2]=[]
            for item in spots: points.append(camera.unproject_position(item["at"]))
            grab(camera.unproject_position(tool.global_position))
            if not bay.require(held,"Tool could not be picked up"): return
            for point in points:
                if not held: break
                stroke(point)
                if expected_side==0 and expected_stage==0 and visited>0 and held and not spray_captured:
                    if not bay.require(washer_sound.playing,"Water sound did not start"): return
                    if not await bay.visible_pixels([jet],180,"wash_visible_continuous_fan"): return
                    if not await bay.visible_pixels(spray_drops,60,"wash_visible_spray"): return
                    await capture("02-spray")
                    var active_films: Array=[]
                    for film in runoff_nodes:
                        if film.visible: active_films.append(film)
                    if not bay.require(not active_films.is_empty(),"Water film missing after spray"): return
                    if not await bay.visible_pixels(active_films,20,"wash_visible_runoff"): return
                    await capture("02b-runoff")
                    spray_captured=true
            drop_tool()
            if not bay.require(not washer_sound.playing and not scrub_sound.playing,"Wash audio did not stop"): return
            await get_tree().create_timer(.25).timeout
            if expected_side==0 and expected_stage==1:
                if not await bay.visible_pixels(targets("foam"),1400,"wash_visible_foam"): return
                await capture("03-foam")
            if expected_side==0 and expected_stage==2:
                await capture("04-second-side")
        if expected_side==1:
            if not bay.require(finished,"Both sides did not finish"): return
    await get_tree().create_timer(.25).timeout
    for item in spots:
        if not bay.require(not item["mud"].visible and not item["foam"].visible,"Dirty patch after completion"): return
    if not bay.require(report.size()==6,"Incomplete six-stage report"): return
    if not bay.require(spray_captured and not jet.visible,"Spray capture or shutoff failed"): return
    if not bay.require(distribution.size()>=24,"Insufficient irregular targets"): return
    await get_tree().create_timer(2.3).timeout
    for film in runoff_nodes:
        if not bay.require(not film.visible,"Runoff did not dry"): return
    if not bay.require(runoff_report>0,"No runoff created"): return
    await capture("05-clean")
    var f=FileAccess.open(review_dir+"/wash-report.json",FileAccess.WRITE)
    f.store_string(JSON.stringify({"steps":report,"visibility":bay.visibility_report,"distribution":distribution,"seed":job_seed,"runoff_created":runoff_report},"  "))
    f.close()
    print("PASS: real mesh wash, tool gate, six stages, both sides and clean final surface")
    get_tree().quit()

var touch_router=preload("res://scripts/touch_router.gd").new()
func _input(e: InputEvent) -> void:
    if review_dir!="" or not is_instance_valid(touch_root): return
    if e is InputEventScreenTouch or e is InputEventScreenDrag:
        touch_router.route(e,touch_root,get_viewport(),grab,drag,touch_release)

func touch_release(_p: Vector2) -> void:
    drop_tool()

func _notification(what: int) -> void:
    if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED] and review_dir=="" and is_instance_valid(tool) and is_instance_valid(jet):
        touch_router.cancel()
        drop_tool()
