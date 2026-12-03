extends RefCounted
const STORE=preload("res://scripts/vehicle_store.gd")
const SHADER=preload("res://assets/materials/paint_coat.gdshader")
static func eligible(c: Color,index: int) -> bool:
    if c.v<.16 or c.s<.14: return false
    if index>=2: return true
    if index==0: return c.h>.29 and c.h<.59
    return c.h>.62 and c.h<.90

static func make_mask(base: StandardMaterial3D,index: int) -> Image:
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
            var mask=1.0 if eligible(c,index) else 0.0
            out.set_pixel(x,y,Color(mask,mask,mask,1))
    return out


static func white_texture() -> ImageTexture:
    var im=Image.create(1,1,false,Image.FORMAT_RGBA8)
    im.fill(Color.WHITE)
    return ImageTexture.create_from_image(im)

static func material_for(body: MeshInstance3D,base: StandardMaterial3D,mask: Image,index: int,finish: int,a: Texture2D,b: Texture2D,prior: Dictionary={}) -> ShaderMaterial:
    var m=ShaderMaterial.new()
    m.shader=SHADER
    m.set_shader_parameter("eligible_mask",ImageTexture.create_from_image(mask))
    m.set_shader_parameter("coverage_a",a)
    m.set_shader_parameter("coverage_b",b)
    m.set_shader_parameter("min_bound",body.get_aabb().position)
    m.set_shader_parameter("size_bound",body.get_aabb().size)
    m.set_shader_parameter("paint_color",STORE.COLORS[index])
    m.set_shader_parameter("finish_type",finish)
    m.set_shader_parameter("uv_scale",Vector2(base.uv1_scale.x,base.uv1_scale.y))
    m.set_shader_parameter("uv_offset",Vector2(base.uv1_offset.x,base.uv1_offset.y))
    m.set_shader_parameter("original_texture",base.albedo_texture if base.albedo_texture!=null else white_texture())
    m.set_shader_parameter("original_tint",base.albedo_color)
    m.set_shader_parameter("has_prior",not prior.is_empty())
    if not prior.is_empty():
        m.set_shader_parameter("prior_color",STORE.COLORS[int(prior["color"])])
        m.set_shader_parameter("prior_finish",int(prior["finish"]))
    return m

static func apply_saved(car: Node3D,index: int) -> MeshInstance3D:
    var id: String=STORE.IDS[index]
    var saved=STORE.read(id)
    if saved.is_empty(): return null
    var body=car.find_child(id+"_body",true,false) as MeshInstance3D
    if body==null: return null
    var coat=MeshInstance3D.new()
    coat.name="SavedPaintCoat"
    coat.mesh=body.mesh
    coat.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    body.add_child(coat)
    var white=white_texture()
    for i in range(body.mesh.get_surface_count()):
        var base=body.get_active_material(i) as StandardMaterial3D
        if base==null:
            coat.queue_free()
            return null
        var mask=make_mask(base,index)
        coat.set_surface_override_material(i,material_for(body,base,mask,int(saved["color"]),int(saved["finish"]),white,white))
    coat.set_meta("saved_color",int(saved["color"]))
    coat.set_meta("saved_finish",int(saved["finish"]))
    return coat
