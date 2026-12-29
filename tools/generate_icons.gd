extends SceneTree
## Generates crisp PNG app icons & adaptive launcher layers directly from res://icon.svg.


func _init() -> void:
	var out_dir: String = "res://assets/icons"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	var f := FileAccess.open("res://icon.svg", FileAccess.READ)
	if f == null:
		printerr("FAIL: icon.svg missing")
		quit(1)
		return
	var svg_bytes: PackedByteArray = f.get_buffer(f.get_length())
	f.close()

	for sz in [512, 192, 432]:
		var img := Image.new()
		var scale: float = float(sz) / 512.0
		var err := img.load_svg_from_buffer(svg_bytes, scale)
		if err != OK:
			printerr("FAIL: SVG load err %d at %d" % [err, sz])
			quit(1)
			return
		var fname: String = "%s/icon_%d.png" % [out_dir, sz]
		if sz == 432:
			fname = "%s/adaptive_fg_432.png" % out_dir
		img.save_png(fname)
		print("[ICON] Saved %s (%dx%d)" % [fname, img.get_width(), img.get_height()])

	# Solid sunlit watchmaker teal-brass background for Android adaptive icon
	var bg := Image.create(432, 432, false, Image.FORMAT_RGBA8)
	bg.fill(Color(0.137, 0.282, 0.298, 1.0))
	bg.save_png(out_dir + "/adaptive_bg_432.png")
	print("[ICON] Saved adaptive_bg_432.png")
	quit(0)
