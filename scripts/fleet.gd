extends RefCounted
# Original procedural low-poly vehicles. Body is a single paintable mesh;
# glazing, lamps, trim and four independent wheel assemblies are separate.
const IDS=["compact-car","coupe","city-hatch","family-suv","utility-pickup","delivery-van","classic-sedan","roadster"]
const NAMES=["COZY COMPACT","COZY COUPE","CITY HATCH","FAMILY SUV","UTILITY PICKUP","DELIVERY VAN","CLASSIC SEDAN","ROADSTER"]
const COLORS=[Color("#40b9a1"),Color("#9965d4"),Color("#35a88e"),Color("#477fc9"),Color("#c77d3a"),Color("#bc6854"),Color("#a261af"),Color("#c7a33e")]
# length, width, belt height, roof height, cabin start/end (fraction of length),
# wheel radius, cabin type (0 enclosed, 1 pickup, 2 roadster)
const SPECS=[
    [4.15,1.82,1.02,1.61,-.30,.37,.39,0],
    [4.75,2.02,1.24,1.98,-.34,.40,.46,0],
    [4.85,1.98,1.12,1.78,-.38,.04,.44,1],
    [4.75,1.98,1.28,2.14,-.40,.43,.43,0],
    [4.80,1.84,1.00,1.58,-.23,.24,.40,0],
    [4.35,1.92,.95,1.27,-.19,.12,.39,2]
]
static func instantiate(id: int) -> Node3D:
    if id<0 or id>=IDS.size(): return null
    if id<2:
        var packed=load("res://assets/models/"+IDS[id]+".glb") as PackedScene
        return packed.instantiate() as Node3D if packed!=null else null
    var spec: Array=SPECS[id-2]
    var length=float(spec[0])
    var width=float(spec[1])
    var belt=float(spec[2])
    var roof=float(spec[3])
    var start=float(spec[4])*length
    var end=float(spec[5])*length
    var radius=float(spec[6])
    var kind=int(spec[7])
    var root=Node3D.new()
    root.name=IDS[id]
    var paint=COLORS[id]
    var body=loft(root,IDS[id]+"_body",[
        Vector3(-length*.5,width*.38,.38),
        Vector3(-length*.46,width*.48,belt*.80),
        Vector3(-length*.34,width*.50,belt),
        Vector3(length*.28,width*.50,belt),
        Vector3(length*.45,width*.48,belt*.82),
        Vector3(length*.5,width*.38,.42)
    ],.34,paint)
    # Flat UV-independent material: only the separate body mesh is eligible.
    var dark=Color("#243846")
    var glass=Color("#50788f")
    var cabin_start=start
    var cabin_end=end
    loft(root,"CabinGlass",[
        Vector3(cabin_start,width*.43,belt+.01),
        Vector3(cabin_start+length*.10,width*.35,roof),
        Vector3(cabin_end-length*.06,width*.35,roof),
        Vector3(cabin_end,width*.43,belt+.01)
    ],belt-.02,glass)
    if kind!=2:
        box(root,"Roof",Vector3(0,roof+.015,(cabin_start+cabin_end)*.5+length*.02),Vector3(width*.72,.08,maxf(.45,cabin_end-cabin_start-length*.17)),paint.darkened(.12))
    for x in [-1,1]:
        var side=float(x)
        box(root,"Sill",Vector3(side*width*.49,.42,0),Vector3(.07,.14,length*.66),dark)
        box(root,"Mirror",Vector3(side*width*.53,belt+.15,cabin_start+length*.08),Vector3(.20,.13,.24),dark)
        for z in [-1,1]:
            var front=float(z)
            var suffix=("f" if z<0 else "r")+("l" if x<0 else "r")
            var wheel=Node3D.new()
            wheel.name=IDS[id]+"_wheel_"+suffix
            root.add_child(wheel)
            wheel.position=Vector3(side*width*.50,radius,front*length*.30)
            cylinder(wheel,"Tyre",Vector3.ZERO,radius,.30,Color("#202a32"),32)
            cylinder(wheel,"Rim",Vector3(side*.165,0,0),radius*.69,.045,Color("#b8c4cc"),24)
            cylinder(wheel,"Cap",Vector3(side*.195,0,0),radius*.25,.04,Color("#536b7d"),16)
            box(root,"Lamp",Vector3(side*width*.31,belt*.67,front*length*.477),Vector3(width*.24,.15,.07),Color("#fff1c6") if z<0 else Color("#b73336"))
    for z in [-1,1]:
        box(root,"Bumper",Vector3(0,.48,float(z)*length*.49),Vector3(width*.86,.15,.14),dark)
    if kind==1:
        box(root,"PickupBed",Vector3(0,belt+.025,length*.28),Vector3(width*.77,.07,length*.34),dark)
        for x in [-1,1]: box(root,"BedRail",Vector3(float(x)*width*.42,belt+.13,length*.27),Vector3(.13,.25,length*.36),paint.darkened(.1))
    if id==3 or id==5:
        for x in [-1,1]: box(root,"RoofRail",Vector3(float(x)*width*.28,roof+.12,(start+end)*.5),Vector3(.07,.09,maxf(.5,end-start-length*.23)),dark)
    return root

static func mat(color: Color) -> StandardMaterial3D:
    var m=StandardMaterial3D.new()
    m.albedo_color=color
    m.roughness=.48
    m.cull_mode=BaseMaterial3D.CULL_DISABLED
    return m

static func mesh_node(parent: Node3D,id: String,mesh: Mesh,pos: Vector3,color: Color) -> MeshInstance3D:
    var n=MeshInstance3D.new()
    n.name=id
    # Bake PrimitiveMesh surfaces into ArrayMesh resources with owned base
    # materials. No renderer surface is left with a null base material,
    # and wheel copies retain their original material after instance overrides.
    var baked=mesh as ArrayMesh
    if baked==null:
        baked=ArrayMesh.new()
        for i in range(mesh.get_surface_count()):
            baked.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,mesh.surface_get_arrays(i))
            baked.surface_set_material(i,mat(color))
    else:
        for i in range(baked.get_surface_count()):
            if baked.surface_get_material(i)==null:
                baked.surface_set_material(i,mat(color))
    n.mesh=baked
    parent.add_child(n)
    n.position=pos
    return n

static func box(parent: Node3D,id: String,pos: Vector3,size: Vector3,color: Color) -> MeshInstance3D:
    var m=BoxMesh.new()
    m.size=size
    return mesh_node(parent,id,m,pos,color)

static func cylinder(parent: Node3D,id: String,pos: Vector3,radius: float,depth: float,color: Color,segments: int) -> MeshInstance3D:
    var m=CylinderMesh.new()
    m.top_radius=radius
    m.bottom_radius=radius
    m.height=depth
    m.radial_segments=segments
    var n=mesh_node(parent,id,m,pos,color)
    n.rotation_degrees.z=90
    return n

# Four-corner cross sections, bevelled shoulders and caps, genuine 3D triangles.
static func loft(parent: Node3D,id: String,rings: Array,bottom: float,color: Color) -> MeshInstance3D:
    var points=PackedVector3Array()
    for ring in rings:
        var z=float(ring.x)
        var w=float(ring.y)
        var top=float(ring.z)
        points.append_array(PackedVector3Array([Vector3(-w*.82,bottom,z),Vector3(-w,bottom+.12,z),Vector3(-w,top-.13,z),Vector3(-w*.77,top,z),Vector3(w*.77,top,z),Vector3(w,top-.13,z),Vector3(w,bottom+.12,z),Vector3(w*.82,bottom,z)]))
    var surface=SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    surface.set_material(mat(color))
    for i in range(rings.size()-1):
        for j in range(8):
            var a=i*8+j
            var b=i*8+(j+1)%8
            for k in [a,a+8,b,b,a+8,b+8]:
                surface.set_uv(Vector2(.5,.5))
                surface.add_vertex(points[k])
    var last=(rings.size()-1)*8
    for j in range(1,7):
        for k in [0,j,j+1,last,last+j+1,last+j]:
            surface.set_uv(Vector2(.5,.5))
            surface.add_vertex(points[k])
    surface.generate_normals()
    var mesh=surface.commit()
    return mesh_node(parent,id,mesh,Vector3.ZERO,color)
