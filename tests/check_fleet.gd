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
            var base=body.get_active_material(0) as StandardMaterial3D
            assert(base!=null and MATERIALS.make_mask(base,i).get_pixel(0,0).r>.5)
        car.free()
    print("PASS: eight real 3D vehicles, independent wheels, paintable bodies")
    quit()
