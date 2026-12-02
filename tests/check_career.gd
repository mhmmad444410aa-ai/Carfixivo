extends SceneTree
const STATE=preload("res://scripts/career_state.gd")
func _initialize() -> void:
    call_deferred("run")
func check(ok: bool,message: String) -> bool:
    if not ok:
        push_error(message)
        quit(1)
    return ok
func run() -> void:
    var state=STATE.new()
    state.save_override="user://career-regression-"+str(Time.get_ticks_usec())+".cfg"
    state.load_state()
    if not check(not state.finish_service("repair",0) and not state.start(1),"Free play or locked order accepted"): return
    if not check(not state.purchase("lights") and not state.purchase("unknown"),"Invalid or unaffordable purchase accepted"): return
    var expected_coins=0
    for id in range(40):
        var order=state.mission(id)
        var vehicle=int(order["vehicle"])
        if not check(order["services"].size()==floori(float(id)/10.0)+1 and state.start(id),"Mission unlock or difficulty failed"): return
        if not check(not state.start(id) and not state.finish_service(state.current_service(),1-vehicle),"Duplicate accept or wrong vehicle counted"): return
        for service in order["services"]:
            var wrong="wash" if service=="repair" else "repair"
            if not check(not state.finish_service(wrong,vehicle),"Wrong service counted"): return
            if not check(state.finish_service(service,vehicle),"Correct service rejected"): return
            var restored=STATE.new()
            restored.save_override=state.save_override
            restored.load_state()
            if not check(restored.mission_index==state.mission_index and restored.step_index==state.step_index and restored.coins==state.coins and restored.active==state.active,"Offline save restoration failed"): return
            restored.free()
        expected_coins+=int(order["reward"])
        if not check(state.coins==expected_coins and state.mission_index==id+1 and not state.active,"Reward or unlock failed"): return
        if not check(not state.finish_service(order["services"][-1],vehicle),"Duplicate reward granted"): return
    if not check(not state.start(40),"Out of range order accepted"): return
    var purchased=0
    for id in state.UPGRADES:
        var price=int(state.UPGRADES[id]["price"])
        if not check(state.purchase(id),"Upgrade purchase failed"): return
        purchased+=price
        if not check(state.coins==expected_coins-purchased and not state.purchase(id),"Duplicate charge or wrong balance"): return
    state.load_state()
    if not check(state.owned.size()==4 and state.coins==expected_coins-purchased and state.mission_index==40,"Upgrade reload corrupted career"): return
    var path=state.save_path()
    state.free()
    DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
    print("PASS: 40 career orders, ordered completion, vehicle gate, offline saves, unique rewards")
    quit()
