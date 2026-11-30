extends RefCounted
# State machine independent from drawing and input, with strict stage gates.
var phase := 0
var marks: Array[Vector2] = []
var cleaned: Array[bool] = []
var bolts: Array[bool] = [false,false,false,false,false]
var paint_cells: Array[bool] = []
var tyre_installed := true
var done := false
func reset(kind: String, count: int = 12) -> void:
    phase = 0
    done = false
    tyre_installed = true
    bolts.fill(false)
    marks.clear()
    cleaned.clear()
    paint_cells.clear()
    if kind == "wash":
        for i in range(count):
            marks.append(Vector2.ZERO)
            cleaned.append(false)
    if kind == "paint":
        paint_cells.resize(count)
        paint_cells.fill(false)
func wash_hit(i: int, tool: int) -> bool:
    if done or phase != tool or i < 0 or i >= cleaned.size() or cleaned[i]:
        return false
    cleaned[i] = true
    if not cleaned.has(false):
        phase += 1
        if phase == 3:
            done = true
        else:
            cleaned.fill(false)
    return true
func bolt_hit(i: int) -> bool:
    if done or not phase in [0,3] or i < 0 or i >= 5 or bolts[i]:
        return false
    bolts[i] = true
    if not bolts.has(false):
        if phase == 0:
            phase = 1
        else:
            done = true
    return true
func remove_tyre() -> bool:
    if phase != 1 or done:
        return false
    tyre_installed = false
    phase = 2
    return true
func install_tyre() -> bool:
    if phase != 2 or done:
        return false
    tyre_installed = true
    bolts.fill(false)
    phase = 3
    return true
func paint_hit(i: int) -> bool:
    if done or i < 0 or i >= paint_cells.size() or paint_cells[i]:
        return false
    paint_cells[i] = true
    if not paint_cells.has(false):
        done = true
    return true
func progress() -> float:
    if done:
        return 1.0
    if not cleaned.is_empty():
        return (float(phase)+float(cleaned.count(true))/cleaned.size())/3.0
    if not paint_cells.is_empty():
        return float(paint_cells.count(true))/paint_cells.size()
    return (float(phase)+float(bolts.count(true))/5.0 if phase in [0,3] else float(phase))/4.0
