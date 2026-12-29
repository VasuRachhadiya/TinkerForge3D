extends Node
## Optional desktop screenshot capture script for visual framing & safe-area validation.
## Run: godot_console --path . --resolution 450x920 --script tools/capture_preview.gd (not headless)

const OUT_DIR: String = "res://reports/screenshots"


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		print("SKIP capture_preview: headless dummy renderer cannot read back viewport pixels.")
		get_tree().quit(0)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var main_scene: PackedScene = load("res://scenes/Main.tscn")
	var main_node = main_scene.instantiate()
	add_child(main_node)
	await _wait_frames(8)
	_snap("01_title_screen.png")

	main_node.start_level("ch1_01_pocket_watch")
	await _wait_frames(8)
	_snap("02_gameplay_disassemble.png")

	main_node._open_sky_workshop()
	await _wait_frames(8)
	_snap("03_sky_workshop.png")

	print("PASS: Captured visual validation screenshots to %s" % OUT_DIR)
	get_tree().quit(0)


func _wait_frames(n: int) -> void:
	for _i in n:
		await get_tree().process_frame


func _snap(filename: String) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(OUT_DIR + "/" + filename)
		print("[SNAP] " + OUT_DIR + "/" + filename)
