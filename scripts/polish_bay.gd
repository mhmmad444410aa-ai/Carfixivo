extends Node3D
# Dedicated mesh-surface detailing service. Reuses the tested paint raycaster,
# not the paint gameplay, and never modifies the saved body colour.
const PAINT=preload("res://scenes/PaintBay.tscn")
const SFX=preload("res://scripts/service_sfx.gd")
var bay
var camera: Camera3D
var car: Node3D
var touch_root: Control
var router=preload("res://scripts/touch_router.gd").new()
var tool: Node3D
var pad: MeshInstance3D
var home: Vector3
var rest: Basis
var sound: AudioStreamPlayer
var scratches: Array[Dictionary]=[]
var side=0
var phase=0
var finished=false
var held=false
var active=-1
var hint: Label
var progress: ProgressBar
var status: Label
var replay: Button
var review_dir=""
var completed_count=0
var total_count=0
var ready_ok=false

func _ready() -> void:
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--polish-review="): review_dir=arg.trim_prefix("--polish-review=")
    bay=PAINT.instantiate()
    add_child(bay)
    bay.set_process(false)
    bay.set_process_input(false)
    bay.set_process_unhandled_input(false)
    bay.touch_root.visible=false
    bay.gun.visible=false
    bay.stop_spray()
    camera=bay.cam
    car=bay.car
    home=camera.project_position(Vector2(1090,465),camera.global_position.distance_to(Vector3(0,1,.45))-.75)
    build_tool()
    build_hud()
    if not setup_side():
        fail_setup()
        return
    ready_ok=true
    refresh()
    if review_dir!="": review()

func component(parent: Node3D,mesh: Mesh,pos: Vector3,color: Color) -> MeshInstance3D:
    var n=MeshInstance3D.new()
    n.mesh=mesh
    n.material_override=bay.bay.material(color,.12,.48)
    parent.add_child(n)
    n.position=pos
    return n

func build_tool() -> void:
    tool=Node3D.new()
    tool.name="RotaryPolisher3D"
    add_child(tool)
    var casing=CylinderMesh.new()
    casing.top_radius=.13
    casing.bottom_radius=.16
    casing.height=.24
    casing.radial_segments=24
    component(tool,casing,Vector3(0,.16,0),Color("#217a9e"))
    var handle=BoxMesh.new()
    handle.size=Vector3(.11,.12,.39)
    component(tool,handle,Vector3(0,.28,.13),Color("#26394c"))
    var head=CylinderMesh.new()
    head.top_radius=.19
    head.bottom_radius=.19
    head.height=.065
    head.radial_segments=32
    pad=component(tool,head,Vector3(0,.018,0),Color("#efb353"))
    for i in range(6):
        var detail=BoxMesh.new()
        detail.size=Vector3(.035,.012,.08)
        var angle=TAU*float(i)/6.0
        var mark=component(pad,detail,Vector3(cos(angle)*.115,-.031,sin(angle)*.115),Color("#865f34"))
        mark.rotation.y=-angle
    tool.global_position=home
    tool.rotation_degrees=Vector3(25,-20,35)
    rest=tool.basis
    sound=SFX.make_player(self,"scrub",true)

# Sample both edges of each ribbon on the visible, eligible body mesh.
func ribbon(center: Vector2) -> ArrayMesh:
    var verts=PackedVector3Array()
    for line in range(3):
        for i in range(9):
            var x=-26.0+float(i)*6.0
            var y=float(line-1)*5.0+x*.17+sin(float(i)*.75+line)*2.1
            var a=bay.hit_at(center+Vector2(x,y-1.65))
            var b=bay.hit_at(center+Vector2(x,y+1.65))
            var c=bay.hit_at(center+Vector2(x+6.0,y-.6))
            var d=bay.hit_at(center+Vector2(x+6.0,y+2.7))
            if a.is_empty() or b.is_empty() or c.is_empty() or d.is_empty(): continue
            if not a["paint"] or not b["paint"] or not c["paint"] or not d["paint"]: continue
            var pa: Vector3=a["at"]
            var pd: Vector3=d["at"]
            if pa.distance_to(pd)>.16: continue
            var v=PackedVector3Array()
            for hit in [a,b,c,d]:
                var point: Vector3=hit["at"]
                var normal: Vector3=hit["normal"]
                # Move the surface ribbon toward the actual viewing ray as well
                # as its local normal, avoiding depth conflict on curved panels.
                v.append(point+normal*.018-camera.project_ray_normal(center)*.035)
            for j in [0,1,2,2,1,3]: verts.append(v[j])
    if verts.size()<24: return null
    var arrays=[]
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX]=verts
    var result=ArrayMesh.new()
    result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    return result

func setup_side() -> bool:
    for item in scratches:
        item["mesh"].visible=false
        item["mesh"].queue_free()
    scratches.clear()
    phase=0
    for point in bay.targets:
        var p: Vector2=camera.unproject_position(point)
        if p.x<340 or p.x>985 or p.y<210 or p.y>550: continue
        var spaced=true
        for item in scratches:
            if p.distance_to(item["screen"])<86: spaced=false
        if not spaced: continue
        var mesh=ribbon(p)
        if mesh==null: continue
        var mark=MeshInstance3D.new()
        mark.name="BodyScratch"
        mark.mesh=mesh
        mark.extra_cull_margin=.15
        var m=StandardMaterial3D.new()
        m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
        m.cull_mode=BaseMaterial3D.CULL_DISABLED
        m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
        m.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
        # The saved paint coat is itself transparent. Draw the scratch layer
        # after that coat rather than allowing distance sorting to hide it.
        m.render_priority=12
        m.albedo_color=Color(.96,.93,.82,.98)
        mark.material_override=m
        mark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(mark)
        scratches.append({"mesh":mark,"screen":p,"amount":0.0})
        if scratches.size()>=5: break
    total_count+=scratches.size()*2
    return scratches.size()>=3

func build_hud() -> void:
    var layer=CanvasLayer.new()
    add_child(layer)
    touch_root=Control.new()
    layer.add_child(touch_root)
    touch_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    touch_root.mouse_filter=Control.MOUSE_FILTER_IGNORE
    var brand: PanelContainer=bay.bay.hud_panel(touch_root,Vector2(18,16),Vector2(390,76),Color("#244c63"))
    var column=VBoxContainer.new()
    brand.add_child(column)
    column.mouse_filter=Control.MOUSE_FILTER_IGNORE
    bay.bay.hud_label(column,"CARFIXIVO",27,Color("#fff4d9"))
    bay.bay.hud_label(column,"3D DETAILING STUDIO",17,Color("#d5eefa"))
    var box: PanelContainer=bay.bay.hud_panel(touch_root,Vector2(890,16),Vector2(370,74),Color("#244c63"))
    status=bay.bay.hud_label(box,"",23,Color("#ffdf83"))
    var foot: PanelContainer=bay.bay.hud_panel(touch_root,Vector2(230,605),Vector2(820,99),Color("#244c63"))
    var col=VBoxContainer.new()
    foot.add_child(col)
    col.mouse_filter=Control.MOUSE_FILTER_IGNORE
    hint=bay.bay.hud_label(col,"",22)
    progress=ProgressBar.new()
    col.add_child(progress)
    progress.show_percentage=false
    progress.custom_minimum_size=Vector2(0,13)
    progress.max_value=4
    var menu: Button=bay.bay.rail_button(touch_root,"Home","Home","brand",0,Color("#e5b342"))
    menu.pressed.connect(func():get_tree().change_scene_to_file("res://scenes/MainMenu.tscn"))
    var paint: Button=bay.bay.rail_button(touch_root,"Paint","Paint shop","paint",1,Color("#8452aa"))
    paint.pressed.connect(func():get_tree().change_scene_to_file("res://scenes/PaintBay.tscn"))
    replay=bay.bay.rail_button(touch_root,"Replay","Detail again","done",2,Color("#31896f"))
    replay.pressed.connect(func():get_tree().reload_current_scene())
    replay.visible=false

func refresh() -> void:
    status.text="DETAILING COMPLETE" if finished else "SIDE %d / 2 • %s"%[side+1,"SAND" if phase==0 else "POLISH"]
    hint.text="Both sides restored!" if finished else ("Hold the tool over each scratch to sand" if phase==0 else "Hold the soft pad over each mark to polish")
    var sum=0.0
    for item in scratches: sum+=float(item["amount"])
    progress.value=4.0 if finished else side*2+phase+sum/maxi(1,scratches.size())
    replay.visible=finished

func grab(p: Vector2) -> void:
    if not ready_ok or finished: return
    if camera.unproject_position(tool.global_position).distance_to(p)>100: return
    held=true
    active=-1

func aim(p: Vector2) -> void:
    if not held or finished: return
    active=-1
    var hit=bay.hit_at(p)
    if hit.is_empty() or not hit["paint"]:
        sound.stop()
        tool.global_position=camera.project_position(p,camera.global_position.distance_to(Vector3(0,1,.45))-.75)
        return
    var at: Vector3=hit["at"]
    var n: Vector3=hit["normal"]
    tool.global_position=at+n*.045
    tool.basis=Basis(Quaternion(Vector3.UP,n))
    var best=50.0
    for i in range(scratches.size()):
        if float(scratches[i]["amount"])>=1.0: continue
        var dist=p.distance_to(scratches[i]["screen"])
        if dist<best:
            best=dist
            active=i
    if active>=0:
        if not sound.playing: sound.play()
    else: sound.stop()

func advance(delta: float) -> void:
    if not held or active<0 or finished: return
    var item=scratches[active]
    item["amount"]=minf(1.0,float(item["amount"])+delta*1.7)
    var mat=item["mesh"].material_override as StandardMaterial3D
    var amount=float(item["amount"])
    mat.albedo_color=Color(.96,.93,.82,lerpf(.98,.46,amount)) if phase==0 else Color(.96,.93,.82,lerpf(.46,0.0,amount))
    if amount>=1.0:
        if phase==1: item["mesh"].visible=false
        completed_count+=1
        active=-1
        sound.stop()
    for entry in scratches:
        if float(entry["amount"])<1.0:
            refresh()
            return
    release_tool(Vector2.ZERO)
    if phase==0:
        phase=1
        pad.material_override=bay.bay.material(Color("#eaf4f4"),.0,.85)
        for entry in scratches: entry["amount"]=0.0
    elif side==0:
        side=1
        car.rotate_y(PI)
        bay.collect_faces()
        if not bay.build_targets() or not setup_side():
            fail_setup()
            return
        pad.material_override=bay.bay.material(Color("#efb353"),.12,.48)
    else:
        finished=true
        if review_dir=="": Career.finish_service("polish",int(bay.bay.vehicle_index))
        tool.visible=false
    refresh()

func release_tool(_p: Vector2) -> void:
    held=false
    active=-1
    if is_instance_valid(sound): sound.stop()
    if is_instance_valid(tool):
        tool.global_position=home
        tool.basis=rest

func fail_setup() -> void:
    ready_ok=false
    release_tool(Vector2.ZERO)
    if is_instance_valid(hint): hint.text="Could not prepare surface. Return home and retry."
    if review_dir!="":
        push_error("Polish surface targets unavailable")
        get_tree().quit(8)

func _process(delta: float) -> void:
    if not ready_ok: return
    if held and active>=0: pad.rotate_y(delta*23.0)
    if review_dir=="": advance(minf(delta,.10))

func _input(e: InputEvent) -> void:
    if review_dir!="" or not ready_ok: return
    if e is InputEventScreenTouch or e is InputEventScreenDrag:
        router.route(e,touch_root,get_viewport(),grab,aim,release_tool)

func _unhandled_input(e: InputEvent) -> void:
    if review_dir!="" or not ready_ok: return
    if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
        if e.pressed: grab(e.position)
        else: release_tool(e.position)
    elif e is InputEventMouseMotion: aim(e.position)

func _notification(what: int) -> void:
    if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED] and is_instance_valid(tool):
        router.cancel()
        release_tool(Vector2.ZERO)

func capture(name: String) -> void:
    await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var err=get_viewport().get_texture().get_image().save_png(review_dir+"/"+name+".png")
    assert(err==OK,"Polish screenshot failed")

func review() -> void:
    var meshes: Array=[]
    for item in scratches: meshes.append(item["mesh"])
    if not await bay.bay.visible_pixels(meshes,100,"real_surface_scratches"): return
    await capture("01-scratched")
    aim(scratches[0]["screen"])
    advance(1.0)
    if not bay.bay.require(completed_count==0,"Scratch repaired without picking up tool"): return
    for expected_side in range(2):
        for expected_phase in range(2):
            if not bay.bay.require(side==expected_side and phase==expected_phase,"Wrong detailing phase"): return
            var points: Array[Vector2]=[]
            for item in scratches: points.append(item["screen"])
            grab(camera.unproject_position(tool.global_position))
            for point in points:
                if not held: break
                aim(point)
                if not bay.bay.require(active>=0 and sound.playing,"Polishing hit or audio failed"): return
                var index=active
                advance(.15)
                if not bay.bay.require(float(scratches[index]["amount"])>0.0 and float(scratches[index]["amount"])<1.0,"Polish must accumulate gradually"): return
                if expected_side==0 and expected_phase==0 and completed_count==0: await capture("02-sanding")
                advance(.55)
            release_tool(Vector2.ZERO)
            if not bay.bay.require(not sound.playing,"Polisher did not stop"): return
        if expected_side==0: await capture("03-second-side")
    if not bay.bay.require(finished and completed_count==total_count,"Incomplete scratch removal"): return
    for item in scratches:
        if not bay.bay.require(not item["mesh"].visible,"Scratch still visible"): return
    await capture("04-polished")
    var file=FileAccess.open(review_dir+"/polish-report.json",FileAccess.WRITE)
    file.store_string(JSON.stringify({"completed":completed_count,"total":total_count,"sides":2,"stages":["sand","polish"],"visibility":bay.bay.visibility_report},"  "))
    file.close()
    print("PASS: 3D surface scratches, progressive sanding and polishing, both sides, tool gate and audio stop")
    get_tree().quit()
