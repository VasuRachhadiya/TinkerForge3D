class_name TFSkyWorkshop
extends Node3D
## Floating 3D Sky-Workshop Island displaying restored relics on sunlit pedestals.

var mats: TFMaterialLibrary
var _island_root: Node3D
var _windmill_sails: Node3D
var _pedestal_relics: Array[Node3D] = []
var _orbit_yaw: float = 0.0
var _camera: Camera3D


func _ready() -> void:
	mats = TFMaterialLibrary.new()
	_build_island()
	_build_camera()
	rebuild_display()


func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.fov = 42.0
	_camera.position = Vector3(0.0, 3.6, 8.8)
	add_child(_camera)
	_camera.look_at(Vector3(0.0, -0.7, 0.0), Vector3.UP)


func set_active_camera(active: bool) -> void:
	if _camera != null:
		_camera.current = active


func _build_island() -> void:
	_island_root = Node3D.new()
	add_child(_island_root)

	# Stepped floating stone + grass/brass workshop deck
	var rock := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 2.9
	rm.bottom_radius = 0.65
	rm.height = 1.6
	rm.radial_segments = 14
	rock.mesh = rm
	rock.position = Vector3(0.0, -0.95, 0.0)
	rock.material_override = mats.make_enamel("island_stone", Color(0.55, 0.50, 0.44))
	_island_root.add_child(rock)

	var deck := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 2.95
	dm.bottom_radius = 2.85
	dm.height = 0.22
	dm.radial_segments = 24
	deck.mesh = dm
	deck.position = Vector3(0.0, -0.06, 0.0)
	deck.material_override = mats.make_walnut("walnut")
	_island_root.add_child(deck)

	# Miniature brass windmill tower
	var tower := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.16
	tm.bottom_radius = 0.26
	tm.height = 1.35
	tm.radial_segments = 10
	tower.mesh = tm
	tower.position = Vector3(-1.85, 0.65, -1.25)
	tower.material_override = mats.make_enamel("tower_cream", Color(0.94, 0.89, 0.78))
	_island_root.add_child(tower)

	_windmill_sails = Node3D.new()
	_windmill_sails.position = Vector3(-1.85, 1.15, -1.04)
	_island_root.add_child(_windmill_sails)
	var brass: Material = mats.make_brushed_metal("mill_brass", Color(0.86, 0.68, 0.30))
	for i in 4:
		var blade := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.14, 0.85, 0.03)
		blade.mesh = bm
		blade.position = Vector3(0.0, 0.42, 0.0).rotated(Vector3.FORWARD, i * PI * 0.5)
		blade.rotation.z = i * PI * 0.5
		blade.material_override = brass
		_windmill_sails.add_child(blade)

	# Soft stylized sky clouds drifting around the island
	var cloud_mat := StandardMaterial3D.new()
	cloud_mat.albedo_color = Color(0.98, 0.96, 0.92, 0.82)
	cloud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloud_mat.roughness = 0.95
	for i in 4:
		var cl := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.55 + (i % 2) * 0.25
		sm.height = 0.55
		sm.radial_segments = 10
		sm.rings = 6
		cl.mesh = sm
		var a: float = i * 1.57 + 0.4
		cl.position = Vector3(cos(a) * 4.4, -0.4 + (i % 2) * 0.7, sin(a) * 4.4)
		cl.material_override = cloud_mat
		_island_root.add_child(cl)


func rebuild_display() -> void:
	for n in _pedestal_relics:
		n.queue_free()
	_pedestal_relics.clear()

	var terraces: int = 1
	var completed: Dictionary = {}
	if has_node("/root/TFGameState"):
		terraces = int(get_node("/root/TFGameState").unlocked_terraces)
		completed = get_node("/root/TFGameState").completed_levels

	var slot_count: int = mini(12, terraces * 3)
	var ped_mat: Material = mats.make_enamel("ped_marble", Color(0.90, 0.86, 0.79))
	var completed_keys: Array = completed.keys()

	for i in slot_count:
		var ang: float = (float(i) / float(slot_count)) * TAU
		var ring_r: float = 1.65 if i < 6 else 2.25
		var ped := Node3D.new()
		ped.position = Vector3(cos(ang) * ring_r, 0.08, sin(ang) * ring_r)
		_island_root.add_child(ped)

		var base := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.30
		cm.bottom_radius = 0.34
		cm.height = 0.22
		cm.radial_segments = 12
		base.mesh = cm
		base.material_override = ped_mat
		ped.add_child(base)

		if i < completed_keys.size():
			var rid: String = str(completed_keys[i])
			var bp: Dictionary = TFRelicCatalog.load_relic(rid)
			if not bp.is_empty():
				var mini_relic := TFMeshBuilder.build_relic_chassis(
					str(bp.get("shape_type", "watch")),
					mats,
					Color(str(bp.get("accent_color", "#C99A3B"))),
					Color(str(bp.get("enamel_color", "#2A6D70")))
				)
				mini_relic.scale = Vector3.ONE * 0.34
				mini_relic.position = Vector3(0.0, 0.22, 0.0)
				ped.add_child(mini_relic)
		_pedestal_relics.append(ped)


func _process(delta: float) -> void:
	_orbit_yaw += delta * 0.16
	if _island_root != null:
		_island_root.rotation.y = _orbit_yaw
	if _windmill_sails != null:
		_windmill_sails.rotation.z -= delta * 1.1
