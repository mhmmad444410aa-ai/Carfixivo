extends SceneTree
func _initialize() -> void:
    call_deferred("run")
func run() -> void:
    var game = load("res://scenes/Main.tscn").instantiate()
    root.add_child(game)
    await process_frame
    game.coins=0
    game.completed=0
    game.start_job("wash",0)
    while not game.marks.is_empty():
        game.interact(game.marks[0])
    if game.scene!="reward" or game.completed!=1:
        quit(1)
        return
    game.start_job("wheel",1)
    for i in range(5):
        game.press(game.bolt_pos(i))
    game.press(Vector2(950,420))
    game.release(Vector2(420,348))
    for i in range(5):
        game.press(game.bolt_pos(i))
    if game.scene!="reward" or game.completed!=2:
        quit(2)
        return
    game.start_job("paint",2)
    for i in range(game.strips.size()):
        game.interact(Vector2(358+470*(i+0.5)/game.strips.size(),350))
    if game.scene!="reward" or game.completed!=3:
        quit(3)
        return
    print("PASS: wash, wheel, paint and sequential unlocks")
    quit()
