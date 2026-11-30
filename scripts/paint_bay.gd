extends Node3D
const REPAIR = preload("res://scenes/RepairBay.tscn")
const PAINT_SHADER = preload("res://assets/materials/paint_coat.gdshader")
const JET_SHADER = preload("res://assets/materials/paint_fan.gdshader")
const RES=128
const COLORS=[Color("#e44d50"),Color("#3e83da"),Color("#f4b641"),Color("#35ad82"),Color("#9f68d9"),Color("#e98749"),Color("#ed78a7"),Color("#445365")]
var bay
var car: Node3D
var body: MeshInstance3D
var cam: Camera3D
var coat: MeshInstance3D
var gun: Node3D
var fan: MeshInstance3D
var home: Vector3
var coverage: Array[Image]=[]
var maps: Array[ImageTexture]=[]
var masks: Array[Image]=[]
var materials: Array[ShaderMaterial]=[]
var faces: Array[Dictionary]=[]
var targets: Array[Vector3]=[]
var bounds: AABB
var side=0
var pass_index=0
var completed=false
var held=false
var selected=-1
var finger=-1
var last=Vector2.ZERO
var review_dir=""
var progress: ProgressBar
var status: Label
var instruction: Label
var swatches: Array[Button]=[]
var replay: Button
var particles: Array[MeshInstance3D]=[]
var particle_mat: StandardMaterial3D
var spray_on=false
var impact=Vector3.ZERO
var elapsed=0.0
var report: Array[Dictionary]=[]
var protected_nodes: Array[Node]=[]
var protected_materials: Array[Material]=[]

func _ready() -> void:
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--paint-review="): review_dir=arg.trim_prefix("--paint-review=")
    bay=REPAIR.instantiate()
    add_child(bay)
    if not bay.ready_ok:
        push_error("Paint workshop failed to initialise")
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
    cam=bay.cam
    cam.position=Vector3(8.5,bay.service_y+3.15,3.4)
    cam.look_at(Vector3(0,bay.service_y+1.0,.45))
    cam.size=4.6
    var prefix: String=bay.VEHICLES[bay.vehicle_index]
    body=car.find_child(prefix+"_body",true,false) as MeshInstance3D
    if body==null or body.mesh==null:
        push_error("Approved paint body missing")
        get_tree().quit(3)
        return
    bounds=body.get_aabb()
    for n in car.find_children("*","MeshInstance3D",true,false):
        if n!=body:
            protected_nodes.append(n)
            protected_materials.append(n.get_active_material(0))
    # Two independently painted local-space masks, one per side of body.
    for i in range(2):
        var im=Image.create(RES,RES,false,Image.FORMAT_RGBA8)
        im.fill(Color.BLACK)
        coverage.append(im)
        maps.append(ImageTexture.create_from_image(im))
    if not build_coat():
        get_tree().quit(4)
        return
    build_booth()
    build_tool()
    create_hud()
    collect_faces()
    if not build_targets():
        get_tree().quit(5)
        return
    refresh()
    if review_dir!="": review()

# Classify only the original mint/lavender paint texels. White roof,
# neutral trim, amber/red lights, windows and separate wheels stay original.
func eligible(c: Color) -> bool:
    if c.v<.16 or c.s<.14: return false
    if bay.vehicle_index==0: return c.h>.29 and c.h<.59
    return c.h>.62 and c.h<.90

func make_mask(base: StandardMaterial3D) -> Image:
    var source: Image
    if base.albedo_texture!=null:
        source=base.albedo_texture.get_image()
        if source.is_compressed(): source.decompress()
        source.convert(Image.FORMAT_RGBA8)
    else:
        source=Image.create(1,1,false,Image.FORMAT_RGBA8)
        source.fill(Color.WHITE)
    # Limit CPU startup cost without changing original car textures.
    if source.get_width()>512 or source.get_height()>512:
        source.resize(mini(512,source.get_width()),mini(512,source.get_height()),Image.INTERPOLATE_NEAREST)
    var out=Image.create(source.get_width(),source.get_height(),false,Image.FORMAT_RGBA8)
    for y in range(source.get_height()):
        for x in range(source.get_width()):
            var c=source.get_pixel(x,y)*base.albedo_color
            var mask=1.0 if eligible(c) else 0.0
            out.set_pixel(x,y,Color(mask,mask,mask,1))
    return out

func build_coat() -> bool:
    coat=MeshInstance3D.new()
    coat.name="ProgressivePaintCoat"
    coat.mesh=body.mesh
    body.add_child(coat)
    coat.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var count=0
    for i in range(body.mesh.get_surface_count()):
        var base=body.get_active_material(i) as StandardMaterial3D
        if base==null:
            push_error("Unexpected original paint material type")
            return false
        var mask=make_mask(base)
        masks.append(mask)
        for y in range(mask.get_height()):
            for x in range(mask.get_width()):
                if mask.get_pixel(x,y).r>.5: count+=1
        var mat=ShaderMaterial.new()
        mat.shader=PAINT_SHADER
        mat.set_shader_parameter("eligible_mask",ImageTexture.create_from_image(mask))
        mat.set_shader_parameter("coverage_a",maps[0])
        mat.set_shader_parameter("coverage_b",maps[1])
        mat.set_shader_parameter("min_bound",bounds.position)
        mat.set_shader_parameter("size_bound",bounds.size)
        mat.set_shader_parameter("paint_color",COLORS[0])
        mat.set_shader_parameter("uv_scale",Vector2(base.uv1_scale.x,base.uv1_scale.y))
        mat.set_shader_parameter("uv_offset",Vector2(base.uv1_offset.x,base.uv1_offset.y))
        mat.set_shader_parameter("original_texture",base.albedo_texture if base.albedo_texture!=null else white_texture())
        mat.set_shader_parameter("original_tint",base.albedo_color)
        coat.set_surface_override_material(i,mat)
        materials.append(mat)
    print("PAINT MASK texels: ",count," / surfaces ",materials.size())
    if count==0:
        push_error("No original coloured paint texels found")
        return false
    return true

func white_texture() -> ImageTexture:
    var im=Image.create(1,1,false,Image.FORMAT_RGBA8)
    im.fill(Color.WHITE)
    return ImageTexture.create_from_image(im)

func build_booth() -> void:
    # Reuse approved open Cozy bay; add low-profile floor and filtered panels.
    var floor=bay.block("PaintMat",Vector3(0,bay.service_y+.003,.45),Vector3(3.45,.006,5.25),Color("#536779"))
    floor.material_override=bay.material(Color("#536779"),.08,.62)
    for i in range(9):
        bay.block("ExtractionGrille",Vector3(-1.55,bay.service_y+.010,-1.65+i*.52),Vector3(.18,.008,.08),Color("#263f50"))
    for z in [-2.5,2.9]:
        bay.block("PaintStand",Vector3(-1.95,bay.service_y+.8,z),Vector3(.12,1.6,.12),Color("#486578"))
        var lamp=bay.block("PaintLight",Vector3(-1.95,bay.service_y+1.6,z),Vector3(.18,.65,.32),Color("#f0efe5"))
        var m=bay.material(Color("#e3eff4"))
        m.emission_enabled=true
        m.emission=Color("#e3eff4")
        m.emission_energy_multiplier=.3
        lamp.material_override=m

func shape(parent: Node3D,pos: Vector3,dimensions: Vector3,color: Color,metal: float=0.0) -> void:
    var n=MeshInstance3D.new()
    var mesh=SphereMesh.new()
    mesh.radius=.5
    mesh.height=1
    mesh.radial_segments=20
    mesh.rings=10
    n.mesh=mesh
    n.material_override=bay.material(color,metal,.37)
    parent.add_child(n)
    n.position=pos
    n.scale=dimensions

func cylinder(parent: Node3D,pos: Vector3,radius: float,height: float,color: Color,along_z: bool=false) -> void:
    var n=MeshInstance3D.new()
    var mesh=CylinderMesh.new()
    mesh.top_radius=radius
    mesh.bottom_radius=radius*.84
    mesh.height=height
    mesh.radial_segments=20
    n.mesh=mesh
    n.material_override=bay.material(color,.15,.35)
    parent.add_child(n)
    n.position=pos
    if along_z: n.rotation_degrees.x=90

func build_tool() -> void:
    gun=Node3D.new()
    add_child(gun)
    gun.name="PaintSprayer"
    shape(gun,Vector3(0,.035,0),Vector3(.27,.25,.46),Color("#824fb2"),.15)
    shape(gun,Vector3(0,-.19,.12),Vector3(.17,.37,.18),Color("#334b5e"))
    cylinder(gun,Vector3(0,.045,-.32),.082,.26,Color("#d4e2e8"),true)
    cylinder(gun,Vector3(0,.045,-.47),.10,.10,Color("#e7b74b"),true)
    cylinder(gun,Vector3(0,.30,.02),.145,.34,Color("#e7eef1"))
    cylinder(gun,Vector3(0,.49,.02),.15,.065,Color("#3d5367"))
    shape(gun,Vector3(0,-.10,-.055),Vector3(.12,.16,.08),Color("#d8b863"))
    home=cam.project_position(Vector2(1120,475),cam.global_position.distance_to(Vector3(0,1,.45))-.75)
    gun.global_position=home
    gun.rotation_degrees=Vector3(-8,-35,0)
    fan=MeshInstance3D.new()
    var arr=[]
    arr.resize(Mesh.ARRAY_MAX)
    arr[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3(-.035,0,0),Vector3(.035,0,0),Vector3(-.34,0,-1),Vector3(.34,0,-1)])
    arr[Mesh.ARRAY_TEX_UV]=PackedVector2Array([Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(1,1)])
    arr[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,1,3,2])
    var mesh=ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
    fan.mesh=mesh
    var mat=ShaderMaterial.new()
    mat.shader=JET_SHADER
    fan.material_override=mat
    fan.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(fan)
    fan.visible=false
    var particle_mesh=SphereMesh.new()
    particle_mesh.radius=1
    particle_mesh.height=2
    particle_mesh.radial_segments=8
    particle_mesh.rings=4
    particle_mat=bay.material(COLORS[0])
    particle_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    for i in range(24):
        var n=MeshInstance3D.new()
        n.mesh=particle_mesh
        n.material_override=particle_mat
        n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(n)
        n.visible=false
        particles.append(n)

func collect_faces() -> void:
    faces.clear()
    for entry in car.find_children("*","MeshInstance3D",true,false):
        var m=entry as MeshInstance3D
        if m==coat or m.mesh==null or not m.is_visible_in_tree(): continue
        for si in range(m.mesh.get_surface_count()):
            var arr=m.mesh.surface_get_arrays(si)
            var verts: PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
            var uv=PackedVector2Array()
            if arr[Mesh.ARRAY_TEX_UV]!=null: uv=arr[Mesh.ARRAY_TEX_UV]
            var idx=PackedInt32Array()
            if arr[Mesh.ARRAY_INDEX]!=null: idx=arr[Mesh.ARRAY_INDEX]
            if idx.is_empty():
                idx.resize(verts.size())
                for j in range(verts.size()): idx[j]=j
            for j in range(0,idx.size()-2,3):
                var i0=idx[j]
                var i1=idx[j+1]
                var i2=idx[j+2]
                faces.append({"a":m.global_transform*verts[i0],"b":m.global_transform*verts[i1],"c":m.global_transform*verts[i2],"body":m==body,"surface":si,"u0":uv[i0] if uv.size()>i0 else Vector2.ZERO,"u1":uv[i1] if uv.size()>i1 else Vector2.ZERO,"u2":uv[i2] if uv.size()>i2 else Vector2.ZERO})

func hit_at(p: Vector2) -> Dictionary:
    var origin=cam.project_ray_origin(p)
    var direction=cam.project_ray_normal(p)
    var nearest=INF
    var result: Dictionary={}
    for tri in faces:
        var a: Vector3=tri["a"]
        var b: Vector3=tri["b"]
        var c: Vector3=tri["c"]
        var hit=Geometry3D.ray_intersects_triangle(origin,direction,a,b,c)
        if hit==null: continue
        var pt: Vector3=hit
        var dist=origin.distance_squared_to(pt)
        if dist>=nearest: continue
        nearest=dist
        var norm=(b-a).cross(c-a).normalized()
        if norm.dot(direction)>0: norm=-norm
        result={"at":pt,"normal":norm,"paint":false}
        if not tri["body"]: continue
        var v0=b-a
        var v1=c-a
        var v2=pt-a
        var d00=v0.dot(v0)
        var d01=v0.dot(v1)
        var d11=v1.dot(v1)
        var denom=d00*d11-d01*d01
        if absf(denom)<.000000001: continue
        var t=(d11*v2.dot(v0)-d01*v2.dot(v1))/denom
        var u=(d00*v2.dot(v1)-d01*v2.dot(v0))/denom
        var tex: Vector2=tri["u0"]*(1.0-t-u)+tri["u1"]*t+tri["u2"]*u
        var si=int(tri["surface"])
        var mat=materials[si]
        var sc: Vector2=mat.get_shader_parameter("uv_scale")
        var off: Vector2=mat.get_shader_parameter("uv_offset")
        tex=tex*sc+off
        var mask=masks[si]
        var x=clampi(int(fposmod(tex.x,1.0)*mask.get_width()),0,mask.get_width()-1)
        var y=clampi(int(fposmod(tex.y,1.0)*mask.get_height()),0,mask.get_height()-1)
        result["paint"]=mask.get_pixel(x,y).r>.5
    return result

func local_uv(p: Vector3) -> Vector2:
    var q=body.to_local(p)-bounds.position
    return Vector2(clampf(q.z/maxf(.001,bounds.size.z),0,1),clampf(q.y/maxf(.001,bounds.size.y),0,1))

func local_side(p: Vector3) -> int:
    return 1 if body.to_local(p).x>=bounds.get_center().x else 0

func build_targets() -> bool:
    targets.clear()
    side=local_side(cam.global_position)
    for y in range(205,541,31):
        for x in range(320,1001,37):
            var hit=hit_at(Vector2(x,y))
            if hit.is_empty() or not hit["paint"]: continue
            var p: Vector3=hit["at"]
            if local_side(p)!=side: continue
            targets.append(p)
    print("PAINT SIDE ",side," targets=",targets.size())
    if targets.size()<8:
        push_error("Insufficient eligible body targets")
        return false
    return true

func covered(p: Vector3) -> bool:
    var uv=local_uv(p)
    return coverage[side].get_pixel(clampi(roundi(uv.x*(RES-1)),0,RES-1),clampi(roundi(uv.y*(RES-1)),0,RES-1)).r>.65

func count_covered() -> int:
    var n=0
    for p in targets:
        if covered(p): n+=1
    return n

func stamp(p: Vector3) -> void:
    var uv=local_uv(p)
    var center=uv*float(RES-1)
    var rx=maxi(3,roundi(.27/maxf(.1,bounds.size.z)*RES))
    var ry=maxi(3,roundi(.27/maxf(.1,bounds.size.y)*RES))
    var im=coverage[side]
    for y in range(maxi(0,int(center.y)-ry),mini(RES,int(center.y)+ry+1)):
        for x in range(maxi(0,int(center.x)-rx),mini(RES,int(center.x)+rx+1)):
            var d=Vector2((float(x)-center.x)/rx,(float(y)-center.y)/ry).length()
            var amount=1.0-smoothstep(.57,1.0,d)
            var value=maxf(im.get_pixel(x,y).r,amount)
            im.set_pixel(x,y,Color(value,value,value,1))
    maps[side].update(im)

func create_hud() -> void:
    var layer=CanvasLayer.new()
    add_child(layer)
    var root=Control.new()
    layer.add_child(root)
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter=Control.MOUSE_FILTER_IGNORE
    var brand=bay.hud_panel(root,Vector2(18,16),Vector2(370,76),Color("#584477"))
    var row=HBoxContainer.new()
    brand.add_child(row)
    row.mouse_filter=Control.MOUSE_FILTER_IGNORE
    bay.icon_tex(row,"paint",52)
    var stack=VBoxContainer.new()
    row.add_child(stack)
    stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
    bay.hud_label(stack,"CARFIXIVO",27,Color("#fff4d9"))
    bay.hud_label(stack,"3D PAINT SHOP",17,Color("#e9d7ff"))
    var right=bay.hud_panel(root,Vector2(920,16),Vector2(340,74),Color("#584477"))
    status=bay.hud_label(right,"",22,Color("#ffdf83"))
    var footer=bay.hud_panel(root,Vector2(206,568),Vector2(868,138),Color("#584477"))
    var v=VBoxContainer.new()
    footer.add_child(v)
    v.mouse_filter=Control.MOUSE_FILTER_IGNORE
    instruction=bay.hud_label(v,"Choose a paint colour",23)
    instruction.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    var colours=HBoxContainer.new()
    v.add_child(colours)
    colours.alignment=BoxContainer.ALIGNMENT_CENTER
    colours.mouse_filter=Control.MOUSE_FILTER_IGNORE
    colours.add_theme_constant_override("separation",10)
    for i in range(COLORS.size()):
        var b=Button.new()
        colours.add_child(b)
        b.custom_minimum_size=Vector2(79,46)
        bay.style_button(b,COLORS[i])
        b.pressed.connect(func(): choose_color(i))
        swatches.append(b)
    progress=ProgressBar.new()
    v.add_child(progress)
    progress.max_value=2
    progress.show_percentage=false
    progress.custom_minimum_size=Vector2(0,12)
    progress.mouse_filter=Control.MOUSE_FILTER_IGNORE
    var back=Button.new()
    root.add_child(back)
    back.text="Car wash"
    back.position=Vector2(18,104)
    back.size=Vector2(185,53)
    bay.style_button(back,Color("#277e91"))
    back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/WashBay.tscn"))
    replay=Button.new()
    root.add_child(replay)
    replay.text="Paint again"
    replay.position=Vector2(1035,105)
    replay.size=Vector2(225,53)
    bay.style_button(replay,Color("#31896f"))
    replay.pressed.connect(func(): get_tree().reload_current_scene())
    replay.visible=false

func choose_color(i: int) -> void:
    if completed or pass_index>0 or count_covered()>0: return
    selected=i
    for mat in materials: mat.set_shader_parameter("paint_color",COLORS[i])
    (fan.material_override as ShaderMaterial).set_shader_parameter("paint_color",COLORS[i])
    particle_mat.albedo_color=COLORS[i].lightened(.25)
    refresh()

func refresh() -> void:
    if completed:
        status.text="PAINT COMPLETE"
        instruction.text="Your new colour is ready!"
        progress.value=2
        replay.visible=true
        return
    var count=count_covered()
    status.text="SIDE %d / 2  •  %d%%"%[pass_index+1,roundi(100.0*count/maxi(1,targets.size()))]
    instruction.text="Choose a paint colour" if selected<0 else "Drag the sprayer across the coloured panels"
    progress.value=pass_index+float(count)/maxi(1,targets.size())
    for i in range(swatches.size()):
        swatches[i].text="✓" if i==selected else ""
        swatches[i].disabled=pass_index>0 or count>0

func grab(p: Vector2) -> void:
    if selected<0 or completed: return
    if cam.unproject_position(gun.global_position).distance_to(p)>100: return
    held=true
    last=p

func stroke(p: Vector2) -> void:
    if not held or completed: return
    var hit=hit_at(p)
    if hit.is_empty():
        stop_spray()
        gun.global_position=cam.project_position(p,cam.global_position.distance_to(Vector3(0,1,.45))-.75)
        return
    var at: Vector3=hit["at"]
    var normal: Vector3=hit["normal"]
    var right=cam.global_transform.basis.x.normalized()
    var lateral=right*(1.1 if p.x<700 else -1.1)+cam.global_transform.basis.y*.3
    lateral-=normal*minf(0.0,lateral.dot(normal))
    gun.global_position=at+normal*.9+cam.global_transform.basis.z*.5+lateral
    gun.look_at(at,Vector3.UP)
    impact=at
    spray_on=true
    update_spray()
    # Rays that hit glass, lights, wheels or unpainted trim do not stamp.
    if hit["paint"] and local_side(at)==side:
        stamp(at)
    var count=count_covered()
    if count==targets.size() and count>0:
        report.append({"side":side,"targets":count,"pass":pass_index+1})
        # Finish the coat after all sampled visible paintable zones are covered.
        coverage[side].fill(Color.WHITE)
        maps[side].update(coverage[side])
        held=false
        stop_spray()
        if pass_index==0:
            pass_index=1
            car.rotate_y(PI)
            collect_faces()
            if not build_targets():
                get_tree().quit(6)
                return
            gun.global_position=home
            gun.rotation_degrees=Vector3(-8,-35,0)
        else:
            completed=true
            gun.visible=false
    refresh()

func stop_spray() -> void:
    spray_on=false
    fan.visible=false
    for n in particles: n.visible=false

func release_tool() -> void:
    held=false
    stop_spray()
    gun.global_position=home
    gun.rotation_degrees=Vector3(-8,-35,0)

func drag(p: Vector2) -> void:
    if not held: return
    var steps=maxi(1,ceili(last.distance_to(p)/18))
    for i in range(1,steps+1):
        if not held: break
        stroke(last.lerp(p,float(i)/steps))
    last=p

func update_spray() -> void:
    if not spray_on: return
    var nozzle=gun.global_position+gun.global_transform.basis*Vector3(0,.045,-.52)
    var aim=(impact-nozzle).normalized()
    if aim.length_squared()<.01: return
    var view=cam.global_transform.basis.z.normalized()
    var up=(view-aim*view.dot(aim)).normalized()
    if up.length_squared()<.01: up=Vector3.UP if absf(aim.y)<.9 else Vector3.RIGHT
    fan.global_position=nozzle
    fan.basis=Basis.looking_at(aim,up)
    fan.scale=Vector3(1,1,nozzle.distance_to(impact))
    fan.visible=true
    for i in range(particles.size()):
        var t=fmod(elapsed*5.0+float(i)/particles.size(),1.0)
        var n=particles[i]
        n.global_position=nozzle.lerp(impact,t)+fan.global_transform.basis.x.normalized()*sin(float(i)*2.2)*.27*t
        n.scale=Vector3.ONE*(.016+.017*t)
        n.visible=true

func _process(delta: float) -> void:
    elapsed+=delta
    if review_dir=="": update_spray()

func _unhandled_input(e: InputEvent) -> void:
    if review_dir!="": return
    if e is InputEventScreenTouch:
        if e.pressed and finger==-1:
            finger=e.index
            grab(e.position)
        elif not e.pressed and finger==e.index:
            release_tool()
            finger=-1
    elif e is InputEventScreenDrag and e.index==finger: drag(e.position)
    elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
        if e.pressed: grab(e.position)
        else: release_tool()
    elif e is InputEventMouseMotion: drag(e.position)

func capture(name: String) -> void:
    await get_tree().process_frame
    await RenderingServer.frame_post_draw
    assert(get_viewport().get_texture().get_image().save_png(review_dir+"/"+name+".png")==OK)

func review() -> void:
    await capture("01-original")
    var p=cam.unproject_position(targets[0])
    grab(p)
    stroke(p)
    if not bay.require(count_covered()==0,"Paint applied before choosing or grabbing tool"): return
    choose_color(0 if bay.vehicle_index==0 else 1)
    stroke(p)
    if not bay.require(count_covered()==0,"Paint applied without holding tool"): return
    var captured=false
    for pass_no in range(2):
        var points: Array[Vector2]=[]
        for target in targets: points.append(cam.unproject_position(target))
        grab(cam.unproject_position(gun.global_position))
        if not bay.require(held,"Paint tool could not be grabbed"): return
        for point in points:
            if not held: break
            stroke(point)
            if pass_no==0 and not captured and held and count_covered()>0:
                if not await bay.visible_pixels([coat],100,"paint_partial_coat"): return
                if not await bay.visible_pixels([fan],180,"paint_visible_spray"): return
                await capture("02-spray")
                captured=true
        release_tool()
        if pass_no==0:
            if not bay.require(pass_index==1,"First side not completed"): return
            await capture("03-second-side")
    if not bay.require(completed and captured and report.size()==2,"Two-side paint job incomplete"): return
    for i in range(protected_nodes.size()):
        if not bay.require(protected_nodes[i].get_active_material(0)==protected_materials[i],"Protected part material modified"): return
    if not bay.require(not fan.visible,"Sprayer failed to stop"): return
    if not await bay.visible_pixels([coat],5000,"paint_final_coat"): return
    await capture("04-finished")
    var f=FileAccess.open(review_dir+"/paint-report.json",FileAccess.WRITE)
    f.store_string(JSON.stringify({"sides":report,"protected_parts":protected_nodes.size(),"colour":COLORS[selected].to_html(),"visibility":bay.visibility_report},"  "))
    f.close()
    print("PASS: selective progressive paint, real spray, both sides and protected parts")
    get_tree().quit()
