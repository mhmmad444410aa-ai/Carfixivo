extends Node
signal changed
const COUNT=40
const SERVICES=["repair","wash","paint","polish"]
const LABELS={"repair":"Tyre service","wash":"Car wash","paint":"Paint shop","polish":"Scratch & polish"}
const SCENES={"repair":"res://scenes/RepairBay.tscn","wash":"res://scenes/WashBay.tscn","paint":"res://scenes/PaintBay.tscn","polish":"res://scenes/PolishBay.tscn"}
const VEHICLES=["Compact","Sport coupe"]
const UPGRADES={
    "lights":{"title":"LED workshop lights","price":80,"detail":"Brighter showroom and extra 3D light fixtures."},
    "cabinet":{"title":"Premium tool cabinet","price":140,"detail":"A new teal cabinet with drawers and worktop."},
    "lift":{"title":"Service lift","price":220,"detail":"A pair of 3D hydraulic lift columns and arms."},
    "compressor":{"title":"Air compressor","price":320,"detail":"A 3D air tank, motor and pressure gauge."}
}
var owned: Array[String]=[]
var mission_index=0
var step_index=0
var coins=0
var active=false
var save_override=""
var last_error=""

func _ready() -> void:
    load_state()

func save_path() -> String:
    if save_override!="": return save_override
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--career-store="): return arg.trim_prefix("--career-store=")
    return "user://carfixivo_career.cfg"

func mission(id: int) -> Dictionary:
    if id<0 or id>=COUNT: return {}
    var tier=floori(float(id)/10.0)
    var first=id%4
    var direction=1 if floori(float(id)/4.0)%2==0 else -1
    var services: Array[String]=[]
    for i in range(tier+1):
        services.append(SERVICES[posmod(first+i*direction,4)])
    return {"id":id,"vehicle":floori(float(id)/4.0)%2,"services":services,"reward":25+services.size()*15+tier*10}

func current_service() -> String:
    if not active or mission_index>=COUNT: return ""
    var order=mission(mission_index)
    return order["services"][step_index]

func load_state() -> void:
    mission_index=0
    step_index=0
    coins=0
    active=false
    owned.clear()
    var cfg=ConfigFile.new()
    if cfg.load(save_path())!=OK: return
    mission_index=clampi(int(cfg.get_value("career","mission",0)),0,COUNT)
    coins=clampi(int(cfg.get_value("career","coins",0)),0,1000000)
    var saved: Variant=cfg.get_value("career","upgrades",[])
    if saved is Array or saved is PackedStringArray:
        for id in saved:
            if id is String and UPGRADES.has(id) and not id in owned: owned.append(id)
    active=bool(cfg.get_value("career","active",false)) and mission_index<COUNT
    if active:
        step_index=clampi(int(cfg.get_value("career","step",0)),0,mission(mission_index)["services"].size()-1)

func persist(index: int,step: int,balance: int,in_progress: bool,new_owned: Variant=null) -> bool:
    var purchases: Array[String]=owned.duplicate()
    if new_owned!=null:
        purchases.assign(new_owned)
    var cfg=ConfigFile.new()
    cfg.set_value("career","mission",index)
    cfg.set_value("career","step",step)
    cfg.set_value("career","coins",balance)
    cfg.set_value("career","active",in_progress)
    cfg.set_value("career","upgrades",purchases)
    var target=save_path()
    var temporary=target+".tmp"
    var err=cfg.save(temporary)
    if err==OK:
        err=DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),ProjectSettings.globalize_path(target))
    if err!=OK:
        last_error="Could not save progress. Try again."
        return false
    mission_index=index
    step_index=step
    coins=balance
    active=in_progress
    owned=purchases
    last_error=""
    changed.emit()
    return true

func purchase(id: String) -> bool:
    if not UPGRADES.has(id) or id in owned:
        return false
    var price=int(UPGRADES[id]["price"])
    if coins<price:
        last_error="Earn more coins by completing orders."
        return false
    var next: Array[String]=owned.duplicate()
    next.append(id)
    return persist(mission_index,step_index,coins-price,active,next)

func start(id: int) -> bool:
    if active or id!=mission_index or id>=COUNT: return false
    return persist(id,0,coins,true)

# Only a genuine completion event from the requested service and vehicle advances
# the active order. Free play, wrong service, or repeating an already paid order
# cannot award currency.
func finish_service(service: String,vehicle: int) -> bool:
    if not active or mission_index>=COUNT: return false
    var order=mission(mission_index)
    if vehicle!=int(order["vehicle"]) or service!=current_service(): return false
    var next=step_index+1
    if next>=order["services"].size():
        return persist(mission_index+1,0,coins+int(order["reward"]),false)
    return persist(mission_index,next,coins,true)

func launch_current(tree: SceneTree) -> bool:
    var service=current_service()
    if service=="": return false
    var path="user://carfixivo_vehicle.cfg"
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--vehicle-store="): path=arg.trim_prefix("--vehicle-store=")
    var cfg=ConfigFile.new()
    cfg.load(path)
    cfg.set_value("garage","vehicle",int(mission(mission_index)["vehicle"]))
    if cfg.save(path)!=OK:
        last_error="Could not select mission vehicle."
        return false
    return tree.change_scene_to_file(SCENES[service])==OK
