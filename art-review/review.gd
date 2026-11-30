extends Node3D

var camera: Camera3D
var output_dir: String
var report: Dictionary = {}

func bounds(root: Node3D) -> AABB:
    var first=true
    var result=AABB()
    for n in root.find_children("*","MeshInstance3D",true,false):
        var m=n as MeshInstance3D
        if m.mesh==null: continue
        var b=m.global_transform*m.get_aabb()
        result=b if first else result.merge(b)
        first=false
    return result

func light(pos: Vector3, color: Color, energy: float) -> void:
    var o=OmniLight3D.new()
    add_child(o)
    o.position=pos
    o.light_color=color
    o.light_energy=energy
    o.omni_range=15

func _ready() -> void:
    output_dir=OS.get_cmdline_user_args()[0]
    var env=WorldEnvironment.new()
    var e=Environment.new()
    e.background_mode=Environment.BG_COLOR
    e.background_color=Color("#b9dbe5")
    e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    e.ambient_light_color=Color("#f4f6ff")
    e.ambient_light_energy=.66
    env.environment=e
    add_child(env)
    var key=DirectionalLight3D.new()
    add_child(key)
    key.rotation_degrees=Vector3(-50,-35,0)
    key.light_energy=.95
    key.shadow_enabled=true
    light(Vector3(4,5,5),Color("#fff1db"),.8)
    light(Vector3(-4,3,-4),Color("#d6e9ff"),.55)
    camera=Camera3D.new()
    camera.projection=Camera3D.PROJECTION_ORTHOGONAL
    add_child(camera)
    camera.current=true
    run()

func capture(slug: String) -> void:
    await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var im=get_viewport().get_texture().get_image()
    if im.save_png(output_dir+"/"+slug+".png")!=OK:
        push_error("Capture failed: "+slug)
        get_tree().quit(1)

func run() -> void:
    for slug in ["car-workshop","compact-car","coupe"]:
        var scene=load("res://models/"+slug+".glb") as PackedScene
        if scene==null:
            push_error("Missing asset "+slug)
            get_tree().quit(2)
            return
        var item=scene.instantiate() as Node3D
        add_child(item)
        var b=bounds(item)
        if b.size.length()<.1:
            push_error("Empty model "+slug)
            get_tree().quit(3)
            return
        item.position-=b.get_center()
        b=bounds(item)
        var span=maxf(b.size.x,maxf(b.size.y,b.size.z))
        # Two views to inspect the actual geometry and original textures.
        camera.size=span*1.25
        camera.position=Vector3(1.25,.85,1.4)*span*1.65
        camera.look_at(b.get_center())
        await capture(slug+"-front")
        camera.position=Vector3(-1.25,.72,-1.4)*span*1.65
        camera.look_at(b.get_center())
        await capture(slug+"-rear")
        var node_names: Array[String]=[]
        for n in item.find_children("*","Node3D",true,false):
            node_names.append(String(n.name))
        report[slug]={"bounds":str(b.size),"mesh_nodes":item.find_children("*","MeshInstance3D",true,false).size(),"nodes":node_names}
        item.queue_free()
        await get_tree().process_frame
    var f=FileAccess.open(output_dir+"/godot-model-report.json",FileAccess.WRITE)
    f.store_string(JSON.stringify(report,"  "))
    f.close()
    print("PASS: genuine rendered asset previews")
    get_tree().quit()
