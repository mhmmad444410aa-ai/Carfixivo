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
    # Tools are original low-poly physical meshes, independent from the car.
    gun=Node3D.new()
    add_child(gun)
    piece(gun,Vector3.ZERO,Vector3(.24,.23,.47),Color("#277fae"))
    piece(gun,Vector3(0,-.18,.12),Vector3(.17,.32,.16),Color("#28485d"))
    piece(gun,Vector3(0,.015,-.37),Vector3(.11,.12,.49),Color("#d4e8ed"))
    piece(gun,Vector3(0,.015,-.62),Vector3(.19,.17,.13),Color("#f6b844"))
    piece(gun,Vector3(0,-.08,-.05),Vector3(.18,.11,.12),Color("#f6b844"))
    sponge=Node3D.new()
    add_child(sponge)
    piece(sponge,Vector3.ZERO,Vector3(.49,.19,.35),Color("#ffd267"))
    piece(sponge,Vector3(0,-.10,0),Vector3(.49,.065,.35),Color("#4ba98e"))
    for i in range(12):
        var mesh=SphereMesh.new()
        mesh.radius=.025+float(i%3)*.006
        mesh.height=mesh.radius*2.0
        mesh.radial_segments=8
        mesh.rings=4
        var drop=MeshInstance3D.new()
        drop.mesh=mesh
        var m=bay.material(Color("#7cdbf5"),.0,.25)
        m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
        drop.material_override=m
        drop.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(drop)
        drop.visible=false
        spray_drops.append(drop)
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

func patch(p: Vector3, normal: Vector3, foam: bool, idx: int) -> Node3D:
    var group=Node3D.new()
    add_child(group)
    group.global_position=p+normal*.023
    group.basis=Basis.looking_at(normal,Vector3.UP if absf(normal.dot(Vector3.UP))<.92 else Vector3.RIGHT)
    var rng=RandomNumberGenerator.new()
    rng.seed=1907+idx*37
    for i in range(7 if foam else 5):
        var m=MeshInstance3D.new()
        var sphere=SphereMesh.new()
        sphere.radius=1
        sphere.height=2
        sphere.radial_segments=12
        sphere.rings=6
        m.mesh=sphere
        var tone=Color("#d9f4ff").lerp(Color.WHITE,rng.randf()) if foam else Color("#805027").lerp(Color("#ba8b52"),rng.randf())
        m.material_override=bay.material(tone,0.0,.76)
        m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        group.add_child(m)
        m.position=Vector3(rng.randf_range(-.075,.075),rng.randf_range(-.075,.075),0)
        var r=rng.randf_range(.065,.115)
        m.scale=Vector3(r,r,.047 if foam else .014)
    return group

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
            var dirty=patch(pos,norm,false,spots.size()+side*100)
            var bubbles=patch(pos,norm,true,spots.size()+side*100)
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
    if not held: tool.global_position=home
    restart.visible=finished

func grab(p: Vector2) -> void:
    if finished: return
    if camera.unproject_position(tool.global_position).distance_to(p)>95: return
    held=true
    cursor=p
    last=p

func stroke(p: Vector2) -> void:
    if not held or finished: return
    cursor=p
    var hit=surface_at(p)
    if hit.is_empty():
        tool.global_position=camera.project_position(p,camera.global_position.distance_to(Vector3(0,1,.45))-.85)
        return
    var pos: Vector3=hit["point"]
    var norm: Vector3=hit["normal"]
    water_target=pos
    if stage==1:
        tool.global_position=pos+norm*.11
        tool.basis=Basis.looking_at(norm,Vector3.UP if absf(norm.dot(Vector3.UP))<.92 else Vector3.RIGHT)
    else:
        tool.global_position=pos+norm*.72+Vector3(0,.22,.12)
        tool.look_at(pos,Vector3.UP)
    for item in spots:
        if item["hit"]: continue
        var at: Vector3=item["at"]
        if camera.unproject_position(at).distance_to(p)>39 or at.distance_to(pos)>.30: continue
        item["hit"]=true
        visited+=1
        if stage==0:
            item["mud"].scale=Vector3.ONE*.46
        elif stage==1:
            item["mud"].visible=false
            item["foam"].visible=true
        else:
            item["foam"].visible=false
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
        for drop in spray_drops: drop.visible=false
    refresh()

func drag(p: Vector2) -> void:
    if not held: return
    var count=maxi(1,ceili(last.distance_to(p)/14))
    for i in range(1,count+1):
        if not held: break
        stroke(last.lerp(p,float(i)/count))
    last=p

func drop_tool() -> void:
    held=false
    tool.global_position=home
    tool.rotation=Vector3.ZERO
    for drop in spray_drops: drop.visible=false

func _process(delta: float) -> void:
    clock+=delta
    if not held or stage==1 or finished: return
    var nozzle=gun.global_position-gun.global_transform.basis.z*.61
    for i in range(spray_drops.size()):
        var t=fmod(clock*5.5+float(i)/spray_drops.size(),1.0)
        var d=spray_drops[i]
        d.visible=true
        d.global_position=nozzle.lerp(water_target,t)+Vector3(0,sin(t*PI)*.035,cos(float(i)*2.1)*.045*t)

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
                    await capture("02-spray")
            drop_tool()
            if expected_side==0 and expected_stage==1:
                if not await bay.visible_pixels(targets("foam"),1400,"wash_visible_foam"): return
                await capture("03-foam")
            if expected_side==0 and expected_stage==2:
                await capture("04-second-side")
        if expected_side==1:
            if not bay.require(finished,"Both sides did not finish"): return
    for item in spots:
        if not bay.require(not item["mud"].visible and not item["foam"].visible,"Dirty patch after completion"): return
    if not bay.require(report.size()==6,"Incomplete six-stage report"): return
    await capture("05-clean")
    var f=FileAccess.open(review_dir+"/wash-report.json",FileAccess.WRITE)
    f.store_string(JSON.stringify({"steps":report,"visibility":bay.visibility_report},"  "))
    f.close()
    print("PASS: real mesh wash, tool gate, six stages, both sides and clean final surface")
    get_tree().quit()
