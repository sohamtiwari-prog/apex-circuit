extends SceneTree
## The front wing as built, bent, and gone (and an F3 car's), for review.
##   godot --rendering-method mobile --resolution 1600x720 --script res://tests/damage_shots.gd -- <out_dir>
func _initialize() -> void:
	_run()
func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var world := Node3D.new()
	root.add_child(world)
	Look.build(world, "park", "day", "styria")
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(200, 200)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.2, 0.2, 0.21)
	fm.roughness = 0.85
	var fl := MeshInstance3D.new()
	fl.mesh = floor_mesh
	fl.material_override = fm
	fl.position.y = -0.43
	world.add_child(fl)
	var cars: Array = []
	var specs := [["gp26", 0], ["gp26", 1], ["gp26", 2], ["f3", 1]] if OS.get_cmdline_user_args().size() < 2 else [["gt3", 0], ["gt3", 0], ["gt3", 0], ["gt3", 0]]
	for k in specs.size():
		var c := RaceCar.new()
		c.setup(CarSpecs.get_spec(specs[k][0], k * (3 if specs[k][0] == "gt3" else 1)))
		world.add_child(c)
		c.freeze = true
		c.global_position = Vector3(k * 4.0, 0, 0)
		cars.append(c)
	for i in 30:
		await process_frame
	for k in specs.size():
		cars[k].wing_damage = specs[k][1]
		cars[k].apply_damage()
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.current = true
	for k in specs.size():
		cam.fov = 34
		cam.position = Vector3(k * 4.0 + 2.2, 1.0, 5.4)
		cam.look_at(Vector3(k * 4.0, -0.1, 2.2), Vector3.UP)
		for i in 8:
			await process_frame
		root.get_viewport().get_texture().get_image().save_png("%s/dmg_%d.png" % [out, k])
	quit(0)
