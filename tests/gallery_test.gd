extends SceneTree
## The track gallery against a database with server/gallery.sql (not in CI:
## run tests/rpc_server.py over a Postgres with both .sql files):
## share a track from the builder, see it in the gallery (and as the track
## of the week), like it, race it (saved, shared, its laps go up).
##   godot --headless --script res://tests/gallery_test.gd -- [url]

var failures: Array[String] = []


func _initialize() -> void:
	_run()


func _check(ok: bool, msg: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + msg)
	if not ok:
		failures.append(msg)


func _until(cond: Callable, frames := 600) -> bool:
	for i in frames:
		if cond.call():
			return true
		await process_frame
	return false


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var board: Node = root.get_node("Board")
	board.url = args[0] if args.size() > 0 else "http://127.0.0.1:3100"
	board.key = "sb_publishable_test"
	var save: Node = root.get_node("Save")
	save.data = save.default_profile()
	save.data["settings"]["player_name"] = "Tester"
	change_scene_to_file("res://scenes/builder.tscn")
	for i in 6:
		await process_frame
	var b = current_scene
	b._template("eight")
	b._name.text = "Gallery Eight"
	b.track["name"] = "Gallery Eight"
	b._changed()
	b._show_gallery()
	var g: GalleryPanel = b.gallery
	b._share_gallery()
	var id := String(MyTracks.make_id(b._finished()))
	var shared := await _until(func(): return MyTracks.is_shared(id))
	_check(shared, "Share to gallery: saved and marked shared (%s)" % id)
	await _until(func(): return g.sort == "new" and g.rows.any(func(r): return String(r["id"]) == id))
	var row: Dictionary = {}
	for r in g.rows:
		if String(r["id"]) == id:
			row = r
	_check(not row.is_empty() and String(row["name"]) == "Gallery Eight" and int(row["bridges"]) == 1 and bool(row["mine"]) and String(row["author"]) == "Tester",
		"it's in the gallery: name, 1 bridge, by you (%s)" % [row])
	_check(MyTracks.decode(String(row.get("code", ""))).get("id", "") == id, "and its code is the same track")
	var weekly := await _until(func(): return g._week.get_child_count() > 0)
	_check(weekly, "a track of the week")
	var liked := [-1]
	board.like_track(id, true, func(n: Variant): liked[0] = int(n))
	await _until(func(): return liked[0] >= 0)
	_check(liked[0] == 1, "a like counts once (%d)" % liked[0])
	board.like_track(id, true, func(n: Variant): liked[0] = int(n) + 100)
	await _until(func(): return liked[0] >= 100)
	_check(liked[0] == 101, "liking again doesn't add another")
	# Somebody else races it from the gallery.
	MyTracks.remove(id)
	_check(not MyTracks.ids().has(id), "(gone from this phone)")
	g.race_it(MyTracks.decode(String(row["code"])))
	await process_frame
	await process_frame
	_check(MyTracks.ids().has(id) and MyTracks.is_shared(id) and String(save.get_setting("track")) == id, "Race: saved in My tracks as shared, Quick race opens on it")
	print("")
	if failures.is_empty():
		print("ALL PASS")
		quit(0)
	else:
		print("%d FAILED" % failures.size())
		quit(1)
