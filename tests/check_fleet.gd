extends SceneTree
const FLEET=preload("res://scripts/fleet.gd")
const MATERIALS=preload("res://scripts/vehicle_materials.gd")
func _initialize() -> void: call_deferred("run")
func run() -> void:
    for i in range(8):
        var car=FLEET.instantiate(i)
        assert(car!=null)
        root.add_child(car)
        var body=car.find_child(FLEET.IDS[i]+"_body",true,false) as MeshInstance3D
        assert(body!=null and body.mesh!=null)
        for suffix in ["fl","fr","rl","rr"]:
            var wheel=car.find_child(FLEET.IDS[i]+"_wheel_"+suffix,true,false)
            assert(wheel!=null)
        if i>=2:
            for part in car.find_children("*","MeshInstance3D",true,false):
                var mesh_node=part as MeshInstance3D
                assert(mesh_node.mesh is ArrayMesh,"Procedural mesh must own its surface resources")
                for surface in range(mesh_node.mesh.get_surface_count()):
                    assert(mesh_node.mesh.surface_get_material(surface)!=null,"Missing base surface material")
                    assert(mesh_node.get_active_material(surface)!=null,"Missing active surface material")
            var base=body.get_active_material(0) as StandardMaterial3D
            assert(base!=null and MATERIALS.make_mask(base,i).get_pixel(0,0).r>.5)
        car.free()
    print("PASS: eight real 3D vehicles, independent wheels, paintable bodies")
    quit()
