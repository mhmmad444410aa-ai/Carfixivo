extends SceneTree
func _initialize() -> void:
	call_deferred("check")
func check() -> void:
	var scene := load("res://scenes/Main.tscn") as PackedScene
	var game = scene.instantiate()
	root.add_child(game)
	await process_frame
	if game.cars.size() != 11 or game.paint_mat == null or game.wheels.size() < 4:
		push_error("Game car interaction missing")
		quit(1)
		return
	game.start_job()
	if game.dirty.size() != 8:
		push_error("Wash stage not populated")
		quit(1)
		return
	game.clear_markers()
	game.start_wheels()
	for i in range(game.wheels.size()):
		game.fix_wheel(i)
		game.fix_wheel(i)
	if game.phase != 2:
		push_error("Wheel stage transition failed")
		quit(1)
		return
	game.start_drive()
	if game.gates.size() != 8:
		push_error("Delivery stage not populated")
		quit(1)
		return
	game.home()
	game.queue_free()
	await process_frame
	print("Game scene, wash, wheel, paint and delivery transitions checked")
	quit(0)
