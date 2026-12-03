extends SceneTree
# Exercise live scenes through the viewport's native touch input path,
# not by emitting pressed or invoking gameplay methods in the test.
func _initialize() -> void:
    call_deferred("run")

func check(ok: bool,message: String) -> bool:
    if not ok:
        push_error(message)
        quit(1)
    return ok

func touch(pos: Vector2,pressed: bool) -> void:
    var e=InputEventScreenTouch.new()
    e.index=0
    e.position=pos
    e.pressed=pressed
    root.push_input(e,true)

func slide(pos: Vector2,from: Vector2) -> void:
    var e=InputEventScreenDrag.new()
    e.index=0
    e.position=pos
    e.relative=pos-from
    root.push_input(e,true)

func tap(pos: Vector2) -> void:
    touch(pos,true)
    await process_frame
    touch(pos,false)
    await process_frame
    await process_frame

func button(name: String) -> Button:
    var scene=current_scene
    if scene.get("menu_root")!=null:
        return scene.menu_root.find_child(name,true,false) as Button
    if scene.get("touch_root")!=null:
        return scene.touch_root.find_child(name,true,false) as Button
    return scene.hud_root.find_child(name,true,false) as Button

func click(name: String) -> bool:
    var b=button(name)
    if not check(b!=null and b.is_visible_in_tree() and not b.disabled,"Missing usable button "+name): return false
    await tap(b.get_global_rect().get_center())
    return true

func scene_ready(path: String) -> bool:
    for i in range(1200):
        await process_frame
        if current_scene!=null and current_scene.scene_file_path==path:
            await process_frame
            await process_frame
            return true
    return check(false,"Navigation failed to "+path)

func run() -> void:
    var repair="res://scenes/RepairBay.tscn"
    var wash="res://scenes/WashBay.tscn"
    var paint="res://scenes/PaintBay.tscn"
    var menu="res://scenes/MainMenu.tscn"
    change_scene_to_file(menu)
    if not await scene_ready(menu): return
    if not await click("Career"): return
    if not await scene_ready("res://scenes/CareerBoard.tscn"): return
    if not check(current_scene.buttons.size()==8 and not current_scene.buttons[0].disabled and current_scene.buttons[1].disabled,"Career board unlock state failed"): return
    if not await click("Next"): return
    if not check(current_scene.page==1 and current_scene.buttons[0].disabled,"Career page navigation failed"): return
    if not await click("Home"): return
    if not await scene_ready(menu): return
    if not await click("Polish"): return
    if not await scene_ready("res://scenes/PolishBay.tscn"): return
    if not check(current_scene.ready_ok and current_scene.scratches.size()>=3,"Detailing scene not playable"): return
    if not await click("Home"): return
    if not await scene_ready(menu): return
    var initial=int(current_scene.selected)
    var shell=current_scene.garage_shell as Node3D
    if not check(shell!=null and shell.get_child_count()>=35,"Showroom real 3D garage geometry missing"): return
    if not check(current_scene.key_light.shadow_enabled,"Showroom shadows disabled"): return
    if not check(current_scene.menu_root.find_child("ServiceRailBackdrop",true,false)!=null,"Service rail design missing"): return
    var garage_pos=button("Garage").get_global_rect().get_center()
    touch(garage_pos,true)
    current_scene.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
    touch(garage_pos,false)
    if not check(int(current_scene.selected)==initial and current_scene.touch_router.finger==-1,"Focus loss must cancel pending menu click"): return
    for i in range(16):
        if not await click("Garage"): return
        if not check(int(current_scene.selected)==(initial+i+1)%8,"Main menu click lost or duplicated"): return
    await RenderingServer.frame_post_draw
    get_root().get_texture().get_image().save_png("review_output/touch/main-menu.png")
    if not await click("Repair"): return
    if not await scene_ready(repair): return
    var first=int(current_scene.vehicle_index)
    if not await click("ChangeCar"): return
    if not await scene_ready(repair): return
    if not check(int(current_scene.vehicle_index)!=first,"Touch Change car failed"): return
    var game=current_scene
    await tap(game.cam.unproject_position(game.socket))
    if not check(game.phase==1,"Touch wheel inspection failed"): return
    touch(game.cam.unproject_position(game.ratchet.global_position),true)
    if not check(game.dragging=="tool","Ratchet pickup failed"): return
    game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
    if not check(game.dragging=="" and game.touch_router.finger==-1 and game.phase==1,"Repair interruption did not reset tool safely"): return
    if not await click("Wash"): return
    if not await scene_ready(wash): return
    game=current_scene
    var home: Vector2=game.camera.unproject_position(game.tool.global_position)
    var point: Vector2=game.camera.unproject_position(game.spots[0]["at"])
    touch(home,true)
    if not check(game.held,"Touch wash tool pickup failed"): return
    slide(point,home)
    touch(point,false)
    if not check(game.visited>0 and not game.held,"Touch wash stroke or release failed"): return
    home=game.camera.unproject_position(game.tool.global_position)
    touch(home,true)
    if not check(game.held,"Wash interruption test could not grab tool"): return
    game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
    if not check(not game.held and not game.spray_active and game.touch_router.finger==-1,"Wash interruption left tool active"): return
    if not await click("Paint"): return
    if not await scene_ready(paint): return
    game=current_scene
    if not await click("Swatch2"): return
    if not await click("Finish1"): return
    if not check(game.selected==2 and game.finish_type==1,"Touch paint palette failed"): return
    home=game.cam.unproject_position(game.gun.global_position)
    point=game.cam.unproject_position(game.targets[0])
    touch(home,true)
    if not check(game.held,"Touch paint tool pickup failed"): return
    slide(point,home)
    await create_timer(.5).timeout
    touch(point,false)
    if not check(game.paint_started and game.paint_elapsed>0.0 and not game.held and not game.spray_audio.playing,"Touch paint deposition or release failed"): return
    home=game.cam.unproject_position(game.gun.global_position)
    touch(home,true)
    slide(point,home)
    game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
    if not check(not game.held and not game.spray_audio.playing and game.touch_router.finger==-1,"Paint interruption left spray or finger active"): return
    if not await click("Wash"): return
    if not await scene_ready(wash): return
    if not await click("Repair"): return
    if not await scene_ready(repair): return
    if not await click("Home"): return
    if not await scene_ready(menu): return
    if not await click("Wash"): return
    if not await scene_ready(wash): return
    if not await click("Home"): return
    if not await scene_ready(menu): return
    if not await click("Paint"): return
    if not await scene_ready(paint): return
    if not await click("Home"): return
    if not await scene_ready(menu): return
    var store=preload("res://scripts/vehicle_store.gd")
    if not check(store.save("compact-car",3,1)==OK and store.save("coupe",5,2)==OK,"Could not seed independent saved paint"): return
    for i in range(8):
        if not await click("Garage"): return
        var car_menu=current_scene
        if int(car_menu.selected)>1: continue
        var coat=car_menu.display_car.find_child("SavedPaintCoat",true,false)
        if not check(coat!=null,"Saved paint missing from showroom"): return
        var expected_color=3 if int(car_menu.selected)==0 else 5
        var expected_finish=1 if int(car_menu.selected)==0 else 2
        if not check(int(coat.get_meta("saved_color"))==expected_color and int(coat.get_meta("saved_finish"))==expected_finish,"Showroom restored wrong paint"): return
    var career=root.get_node("Career")
    if not check(career.persist(0,0,100,false),"Could not seed isolated shop balance"): return
    if not await click("Shop"): return
    if not await scene_ready("res://scenes/UpgradeShop.tscn"): return
    if not check(not current_scene.buttons["lights"].disabled and current_scene.buttons["cabinet"].disabled,"Shop affordability wrong"): return
    if not await click("Buy_lights"): return
    if not check(career.coins==20 and current_scene.buttons["lights"].disabled,"Shop purchase UI failed"): return
    if not await click("Home"): return
    if not await scene_ready(menu): return
    if not check(current_scene.garage_shell.find_child("Upgrade_lights",true,false)!=null and current_scene.key_light.light_energy>1.2,"Purchased upgrade missing in real showroom"): return
    print("PASS: standard GUI navigation, ten menu clicks, repair inspection, wash drag, paint palette and duration spray, application interruption and showroom saved paint")
    quit()
