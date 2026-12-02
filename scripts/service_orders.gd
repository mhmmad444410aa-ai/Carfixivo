extends RefCounted
## New mission loop. No dependencies on the rejected art or gameplay.
const ORDERS = [
    {"vehicle":"compact","faults":["flat_tyre","dirty_body"],"pay":45},
    {"vehicle":"pickup","faults":["dead_battery","flat_tyre"],"pay":65},
    {"vehicle":"sports","faults":["scratched_body","dead_battery"],"pay":75},
    {"vehicle":"van","faults":["dirty_body","scratched_body","flat_tyre"],"pay":90}
]
const REPAIRS = {
    "flat_tyre":{"tool":"wrench","part":"tyre","steps":["loosen","remove","fit","tighten"]},
    "dead_battery":{"tool":"spanner","part":"battery","steps":["disconnect","remove","fit","connect"]},
    "dirty_body":{"tool":"washer","part":"","steps":["rinse","soap","rinse_again"]},
    "scratched_body":{"tool":"sprayer","part":"paint","steps":["sand","prime","paint","polish"]}
}
var order_id := -1
var phase := "board"
var detected: Array[String] = []
var repaired: Array[String] = []
var active_fault := ""
var step_index := 0
var coins := 0
var completed := 0
var mistakes := 0
var parts := {"tyre":3,"battery":3,"paint":3}
var test_points := 0
var claimed := false

func start(id: int) -> bool:
    if phase != "board" or id < 0 or id >= ORDERS.size():return false
    order_id=id
    phase="diagnose"
    detected.clear()
    repaired.clear()
    active_fault=""
    step_index=0
    mistakes=0
    test_points=0
    claimed=false
    return true

func inspect(fault: String) -> bool:
    if phase!="diagnose" or not fault in ORDERS[order_id]["faults"] or fault in detected:return false
    detected.append(fault)
    if detected.size()==ORDERS[order_id]["faults"].size():phase="repair"
    return true

func choose(fault: String, tool: String) -> bool:
    if phase!="repair" or active_fault!="" or not fault in detected or fault in repaired:return false
    var spec: Dictionary=REPAIRS[fault]
    if tool!=spec["tool"]:
        mistakes+=1
        return false
    var part: String=spec["part"]
    if part!="" and int(parts.get(part,0))<1:return false
    active_fault=fault
    step_index=0
    return true

func act(step: String) -> bool:
    if phase!="repair" or active_fault=="":return false
    var spec: Dictionary=REPAIRS[active_fault]
    var steps: Array=spec["steps"]
    if step!=steps[step_index]:
        mistakes+=1
        return false
    step_index+=1
    if step_index==steps.size():
        var part: String=spec["part"]
        if part!="":parts[part]-=1
        repaired.append(active_fault)
        active_fault=""
        step_index=0
        if repaired.size()==detected.size():phase="test"
    return true

func test_checkpoint(id: int) -> bool:
    if phase!="test" or id!=test_points:return false
    test_points+=1
    if test_points==3:phase="delivery"
    return true

func deliver() -> int:
    if phase!="delivery" or claimed:return 0
    claimed=true
    var pay: int=ORDERS[order_id]["pay"]
    coins+=pay
    completed+=1
    phase="board"
    return pay

func restock(part: String) -> bool:
    if phase!="board" or not parts.has(part) or coins<10:return false
    coins-=10
    parts[part]+=1
    return true
