extends Node3D
# Reuse the approved physical workshop and car, never a screenshot.
const REPAIR = preload("res://scenes/RepairBay.tscn")
var bay
var camera: Camera3D
var car: Node3D
var surface_faces := PackedVector3Array()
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
    for i in range(36):
        var drop=MeshInstance3D.new()
        drop.mesh=drop_mesh
        drop.material_override=water
        drop.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(drop)
        drop.visible=false
        spray_drops.append(drop)
    for i in range(12):
        var drop=MeshInstance3D.new()
        drop.mesh=drop_mesh
        drop.material_override=water
        drop.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(drop)
        drop.visible=false
        splash_drops.append(drop)
    create_hud()
    if not setup_surface():
        get_tree().quit(3)
        return
    refresh()
    if review_dir!="": review()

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
    for entry in car.find_children("*","MeshInstance3D",true,false):
        var m=entry as MeshInstance3D
        if m.mesh==null or not m.is_visible_in_tree(): continue
        for point in m.mesh.get_faces():
            surface_faces.append(m.global_transform*point)

func surface_at(p: Vector2) -> Dictionary:
    var origin=camera.project_ray_origin(p)
    var direction=camera.project_ray_normal(p)
    var nearest=INF
    var result: Dictionary={}
    for i in range(0,surface_faces.size()-2,3):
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
func conform_mesh(p: Vector3,normal: Vector3) -> ArrayMesh:
    const N=5
    var center=camera.unproject_position(p)
    var verts=PackedVector3Array()
    var uv=PackedVector2Array()
    var indices=PackedInt32Array()
    var valid: Array[bool]=[]
    for y in range(N):
        for x in range(N):
            var tex=Vector2(float(x)/float(N-1),float(y)/float(N-1))
            var screen=center+(tex-Vector2(.5,.5))*70.0
            var hit=surface_at(screen)
            var good=false
            var point=p
            if not hit.is_empty():
                var at: Vector3=hit["point"]
                var n: Vector3=hit["normal"]
                good=at.distance_to(p)<.57 and n.dot(normal)>.35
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
    var arrays=[]
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX]=verts
    arrays[Mesh.ARRAY_TEX_UV]=uv
    arrays[Mesh.ARRAY_INDEX]=indices
    var mesh=ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    return mesh

func patch(mesh: ArrayMesh,foam: bool,idx: int) -> MeshInstance3D:
    var node=MeshInstance3D.new()
    node.mesh=mesh
    var mat=ShaderMaterial.new()
    mat.shader=PATCH_SHADER
    mat.set_shader_parameter("foam",foam)
    mat.set_shader_parameter("seed",float(idx)*.731+1.0)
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
    for item in spots:
        item["mud"].visible=false
        item["foam"].visible=false
        item["mud"].queue_free()
        item["foam"].queue_free()
    spots.clear()
    collect_faces()
    # Sample the actual visible mesh. Nothing is placed on an empty pixel.
    for y in range(238,520,54):
        for x in range(350,960,65):
            var p=Vector2(x,y)
            var hit=surface_at(p)
            if hit.is_empty(): continue
            var pos: Vector3=hit["point"]
            var norm: Vector3=hit["normal"]
            if pos.y<bay.service_y+.25: continue
            var mesh=conform_mesh(pos,norm)
            if mesh==null: continue
            var dirty=patch(mesh,false,spots.size()+side*100)
            var bubbles=patch(mesh,true,spots.size()+side*100)
            bubbles.visible=false
            spots.append({"at":pos,"normal":norm,"mud":dirty,"foam":bubbles,"hit":false})
    if spots.size()<12:
        push_error("Insufficient actual car surface targets: "+str(spots.size()))
        return false
    stage=0
    visited=0
    held=false
    print("WASH SIDE ",side+1," targets: ",spots.size())
    return true

func create_hud() -> void:
    var layer=CanvasLayer.new()
    add_child(layer)
    var root=Control.new()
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
    var back=Button.new()
    root.add_child(back)
    back.text="Tyre service"
    back.position=Vector2(18,104)
    back.size=Vector2(216,53)
    bay.style_button(back,Color("#277e91"))
    back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/RepairBay.tscn"))
    restart=Button.new()
    root.add_child(restart)
    restart.text="Wash again"
    restart.position=Vector2(1030,104)
    restart.size=Vector2(230,55)
    bay.style_button(restart,Color("#31896f"))
    restart.pressed.connect(func(): get_tree().reload_current_scene())
    restart.visible=false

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
        tool.global_position=pos+norm*.11
        tool.basis=Basis.looking_at(norm,Vector3.UP if absf(norm.dot(Vector3.UP))<.92 else Vector3.RIGHT)
    else:
        tool.global_position=pos+norm*1.18+Vector3(0,.25,.12)
        tool.look_at(pos,Vector3.UP)
    for item in spots:
        if item["hit"]: continue
        var at: Vector3=item["at"]
        if camera.unproject_position(at).distance_to(p)>39 or at.distance_to(pos)>.30: continue
        item["hit"]=true
        visited+=1
        if stage==0:
            fade_patch(item["mud"],.38)
        elif stage==1:
            fade_patch(item["mud"],0.0)
            fade_patch(item["foam"],1.0)
        else:
            fade_patch(item["foam"],0.0)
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
        stop_spray()
    refresh()
    if spray_active and held: update_spray()

func drag(p: Vector2) -> void:
    if not held: return
    var count=maxi(1,ceili(last.distance_to(p)/14))
    for i in range(1,count+1):
        if not held: break
        stroke(last.lerp(p,float(i)/count))
    last=p

func stop_spray() -> void:
    spray_active=false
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
    var across=aim.cross(Vector3.UP).normalized()
    if across.length_squared()<.01: across=Vector3.RIGHT
    var up=across.cross(aim).normalized()
    for i in range(spray_drops.size()):
        var t=fmod(clock*7.0+float(i)/float(spray_drops.size()),1.0)
        var fan=(float(i%9)-4.0)/4.0
        var spread=across*fan*.20*t+up*sin(float(i)*2.4)*.075*t
        var d=spray_drops[i]
        d.visible=true
        d.global_position=nozzle.lerp(water_target,t)+spread
        d.basis=Basis.looking_at(aim,Vector3.UP if absf(aim.y)<.93 else Vector3.RIGHT)
        d.scale=Vector3(.012,.012,.042+float(i%3)*.012)
    for i in range(splash_drops.size()):
        var t=fmod(clock*4.0+float(i)/float(splash_drops.size()),1.0)
        var theta=float(i)*TAU/float(splash_drops.size())
        var d=splash_drops[i]
        d.visible=true
        d.global_position=water_target+spray_normal*(.025+.16*sin(t*PI))+across*cos(theta)*t*.21+up*sin(theta)*t*.15
        d.scale=Vector3.ONE*(.018*(1.0-t)+.008)

func _process(delta: float) -> void:
    clock+=delta
    if review_dir=="": update_spray()

func _unhandled_input(e: InputEvent) -> void:
    if review_dir!="": return
    if e is InputEventScreenTouch:
        if e.pressed and finger==-1:
            finger=e.index
            grab(e.position)
        elif not e.pressed and finger==e.index:
            drop_tool()
            finger=-1
    elif e is InputEventScreenDrag and e.index==finger:
        drag(e.position)
    elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
        if e.pressed: grab(e.position)
        else: drop_tool()
    elif e is InputEventMouseMotion:
        drag(e.position)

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
                if expected_side==0 and expected_stage==0 and visited==1:
                    if not await bay.visible_pixels(spray_drops,35,"wash_visible_spray"): return
                    await capture("02-spray")
            drop_tool()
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
    await capture("05-clean")
    var f=FileAccess.open(review_dir+"/wash-report.json",FileAccess.WRITE)
    f.store_string(JSON.stringify({"steps":report,"visibility":bay.visibility_report},"  "))
    f.close()
    print("PASS: real mesh wash, tool gate, six stages, both sides and clean final surface")
    get_tree().quit()
