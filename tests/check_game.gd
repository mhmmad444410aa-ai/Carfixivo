extends SceneTree
const State = preload("res://scripts/workshop_state.gd")
func _initialize() -> void:
    call_deferred("run")
func require(ok: bool, desc: String) -> bool:
    if not ok:
        push_error(desc)
        quit(1)
    return ok
func run() -> void:
    var g = load("res://scenes/Main.tscn").instantiate()
    root.add_child(g)
    await process_frame
    g.capture_mode=true
    # Exercise visible button hitboxes, not only direct state-machine calls.
    g.screen="home"
    g.queue_redraw()
    await process_frame
    await process_frame
    g.press(Vector2(1093,195))
    if not require(g.screen=="jobs","Vertical Play button responds"): return
    g.queue_redraw()
    await process_frame
    await process_frame
    g.press(Vector2(90,52))
    if not require(g.screen=="home","Back responds"): return
    g.queue_redraw()
    await process_frame
    await process_frame
    g.press(Vector2(1093,323))
    if not require(g.screen=="wash","Vertical Wash button responds"): return
    g.queue_redraw()
    await process_frame
    await process_frame
    g.press(Vector2(1130,373))
    if not require(g.tool==1 and not g.down,"Tool selection responds without painting"): return
    g.start_job("wash",0)
    if not require(g.job.marks.size()>5,"Wash positions on actual body"): return
    if not require(not g.job.wash_hit(0,2),"Wrong tool must not advance"): return
    for stage in range(3):
        g.tool=stage
        for p in g.job.marks:
            g.work(p)
    if not require(g.job.done,"Three-stage wash"): return
    g.start_job("wheel",1)
    if not require(not g.job.remove_tyre(),"Cannot remove before unbolting"): return
    for i in range(5): g.work(g.bolt_pos(i))
    if not require(g.job.phase==1,"Five bolts removed"): return
    g.dragging=true
    g.release(g.TRAY)
    if not require(not g.job.tyre_installed and g.job.phase==2,"Drag old tyre out"): return
    g.dragging=true
    g.release(g.HUB)
    if not require(g.job.tyre_installed and g.job.phase==3,"Drag tyre back"): return
    for i in range(5): g.work(g.bolt_pos(i))
    if not require(g.job.done,"Tightening complete"): return
    g.start_job("paint",2)
    if not require(g.cells.size()>8,"Paint coverage from actual car mask"): return
    g.colour=3
    g.paint_brush(g.cells[0])
    if not require(g.paint_dirty,"Brush schedules a batched upload"): return
    for p in g.cells: g.work(p)
    if not require(g.job.done,"Body brush coverage"): return
    if not require(g.paint_image.get_data()!=g.source_image.get_data(),"Paint pixels actually changed"): return
    print("PASS layered game: wash tools, tyre drag gates, actual paint pixels")
    quit()
