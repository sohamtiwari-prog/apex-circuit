extends SceneTree
## The road cars in the showroom, front and rear three-quarter, for judging
## their shapes.
##   godot --rendering-method mobile --resolution 1600x720 --script res://tests/road_shots.gd -- <out_dir> [car,...]
func _initialize() -> void:
	_run()


func _shot(path: String) -> void:
	for i in 6:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var cars: Array = Array(String(args[1]).split(",")) if args.size() > 1 else Array(CarSpecs.ROAD)
	await process_frame
	var room := Showroom.new()
	root.add_child(room)
	room.build(Vector3(4.4, 1.5, 5.0), Vector3(0.0, 0.35, 0.0), 34.0)
	room.spin = 0.0
	for id in cars:
		room.show_spec(CarSpecs.get_spec(String(id), 0))
		for k in 2:
			room.showcase.rotation.y = deg_to_rad(-30.0 if k == 0 else 150.0)
			await _shot("%s/%s_%d.png" % [out, id, k])
	quit(0)
