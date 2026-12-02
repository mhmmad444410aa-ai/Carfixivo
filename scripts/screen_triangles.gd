extends RefCounted
# Conservative screen-space broadphase for fixed orthographic cameras.
# Exact triangle intersection is still performed for every candidate.
const CELL=64.0
var bins: Dictionary={}
func clear() -> void:
    bins.clear()
func insert(cam: Camera3D,a: Vector3,b: Vector3,c: Vector3,index: int) -> void:
    var u=cam.unproject_position(a)
    var v=cam.unproject_position(b)
    var w=cam.unproject_position(c)
    var lo=Vector2(minf(u.x,minf(v.x,w.x)),minf(u.y,minf(v.y,w.y)))-Vector2.ONE
    var hi=Vector2(maxf(u.x,maxf(v.x,w.x)),maxf(u.y,maxf(v.y,w.y)))+Vector2.ONE
    for y in range(floori(lo.y/CELL),floori(hi.y/CELL)+1):
        for x in range(floori(lo.x/CELL),floori(hi.x/CELL)+1):
            var key=Vector2i(x,y)
            if not bins.has(key): bins[key]=[]
            bins[key].append(index)
func query(p: Vector2) -> Array:
    return bins.get(Vector2i(floori(p.x/CELL),floori(p.y/CELL)),[])
