class_name TFMeshBuilder
extends RefCounted
## Lightweight procedural 3D ArrayMesh builders (involute-style gears, beveled bolts,
## helical coil springs, domed crystal glass, knurled dials, and Sky-Workshop terraces).


static func build_gear(outer_r: float = 0.24, thickness: float = 0.08, teeth: int = 12, hole_r: float = 0.055) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inner_r: float = outer_r * 0.80
	var root_r: float = outer_r * 0.84
	var half_h: float = thickness * 0.5
	var segs: int = teeth * 4

	var ring_pts: Array[Vector2] = []
	for i in segs:
		var a: float = (float(i) / float(segs)) * TAU
		var phase: int = i % 4
		var r: float = root_r if (phase == 0 or phase == 3) else outer_r
		# Subtle involute tooth taper
		var angle_off: float = 0.0
		if phase == 1:
			angle_off = 0.04 / maxf(float(teeth), 6.0) * TAU
		elif phase == 2:
			angle_off = -0.04 / maxf(float(teeth), 6.0) * TAU
		ring_pts.append(Vector2(cos(a + angle_off) * r, sin(a + angle_off) * r))

	var n: int = ring_pts.size()
	for i in n:
		var j: int = (i + 1) % n
		var p0: Vector2 = ring_pts[i]
		var p1: Vector2 = ring_pts[j]
		var ai: float = (float(i) / float(n)) * TAU
		var aj: float = (float(j) / float(n)) * TAU
		var h0 := Vector2(cos(ai) * hole_r, sin(ai) * hole_r)
		var h1 := Vector2(cos(aj) * hole_r, sin(aj) * hole_r)

		# Top face
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(p0.x, p0.y) * 2.0 + Vector2(0.5, 0.5))
		st.add_vertex(Vector3(h0.x, half_h, h0.y))
		st.set_uv(Vector2(p1.x, p1.y) * 2.0 + Vector2(0.5, 0.5))
		st.add_vertex(Vector3(p1.x, half_h, p1.y))
		st.set_uv(Vector2(p0.x, p0.y) * 2.0 + Vector2(0.5, 0.5))
		st.add_vertex(Vector3(p0.x, half_h, p0.y))
		st.add_vertex(Vector3(h0.x, half_h, h0.y))
		st.add_vertex(Vector3(h1.x, half_h, h1.y))
		st.add_vertex(Vector3(p1.x, half_h, p1.y))

		# Bottom face
		st.set_normal(Vector3.DOWN)
		st.add_vertex(Vector3(h0.x, -half_h, h0.y))
		st.add_vertex(Vector3(p0.x, -half_h, p0.y))
		st.add_vertex(Vector3(p1.x, -half_h, p1.y))
		st.add_vertex(Vector3(h0.x, -half_h, h0.y))
		st.add_vertex(Vector3(p1.x, -half_h, p1.y))
		st.add_vertex(Vector3(h1.x, -half_h, h1.y))

		# Outer tooth wall
		var edge := Vector3(p1.x - p0.x, 0.0, p1.y - p0.y)
		var norm := Vector3(-edge.z, 0.0, edge.x).normalized()
		st.set_normal(norm)
		st.set_uv(Vector2(float(i) / float(n), 0.0))
		st.add_vertex(Vector3(p0.x, -half_h, p0.y))
		st.set_uv(Vector2(float(i) / float(n), 1.0))
		st.add_vertex(Vector3(p0.x, half_h, p0.y))
		st.set_uv(Vector2(float(j) / float(n), 1.0))
		st.add_vertex(Vector3(p1.x, half_h, p1.y))
		st.add_vertex(Vector3(p0.x, -half_h, p0.y))
		st.add_vertex(Vector3(p1.x, half_h, p1.y))
		st.add_vertex(Vector3(p1.x, -half_h, p1.y))

	return st.commit()


static func build_hex_bolt(radius: float = 0.08, height: float = 0.09) -> ArrayMesh:
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius * 1.04
	cyl.height = height
	cyl.radial_segments = 6
	cyl.rings = 1
	var arr := cyl.get_mesh_arrays()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


static func build_coil_spring(radius: float = 0.09, tube_r: float = 0.018, height: float = 0.24, turns: float = 4.5) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps: int = 44
	var sides: int = 6
	var prev_ring: Array[Vector3] = []

	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		var ang: float = t * turns * TAU
		var center := Vector3(cos(ang) * radius, (t - 0.5) * height, sin(ang) * radius)
		var radial := Vector3(cos(ang), 0.0, sin(ang)).normalized()
		var up := Vector3.UP
		var ring: Array[Vector3] = []
		for j in sides:
			var sa: float = (float(j) / float(sides)) * TAU
			ring.append(center + (radial * cos(sa) + up * sin(sa)) * tube_r)
		if not prev_ring.is_empty():
			for j in sides:
				var jn: int = (j + 1) % sides
				var a: Vector3 = prev_ring[j]
				var b: Vector3 = prev_ring[jn]
				var c: Vector3 = ring[jn]
				var d: Vector3 = ring[j]
				var n: Vector3 = (b - a).cross(d - a).normalized()
				st.set_normal(n)
				st.set_uv(Vector2(float(j) / float(sides), t))
				st.add_vertex(a)
				st.add_vertex(c)
				st.add_vertex(b)
				st.add_vertex(a)
				st.add_vertex(d)
				st.add_vertex(c)
		prev_ring = ring
	return st.commit()


static func build_dome(radius: float = 0.52, height: float = 0.30, radial_segs: int = 24, rings: int = 7) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rings:
		var v0: float = float(r) / float(rings)
		var v1: float = float(r + 1) / float(rings)
		var phi0: float = v0 * (PI * 0.48)
		var phi1: float = v1 * (PI * 0.48)
		for s in radial_segs:
			var u0: float = float(s) / float(radial_segs)
			var u1: float = float(s + 1) / float(radial_segs)
			var th0: float = u0 * TAU
			var th1: float = u1 * TAU
			var p00 := Vector3(cos(phi0) * cos(th0) * radius, sin(phi0) * height, cos(phi0) * sin(th0) * radius)
			var p10 := Vector3(cos(phi0) * cos(th1) * radius, sin(phi0) * height, cos(phi0) * sin(th1) * radius)
			var p01 := Vector3(cos(phi1) * cos(th0) * radius, sin(phi1) * height, cos(phi1) * sin(th0) * radius)
			var p11 := Vector3(cos(phi1) * cos(th1) * radius, sin(phi1) * height, cos(phi1) * sin(th1) * radius)
			st.set_normal(p00.normalized())
			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_normal(p11.normalized())
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)
			st.set_normal(p01.normalized())
			st.set_uv(Vector2(u0, v1))
			st.add_vertex(p01)

			st.set_normal(p00.normalized())
			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_normal(p10.normalized())
			st.set_uv(Vector2(u1, v0))
			st.add_vertex(p10)
			st.set_normal(p11.normalized())
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)
	return st.commit()


static func build_mesh_for_part(part: Dictionary) -> Mesh:
	var kind: String = str(part.get("kind", "plate"))
	var sz: Array = part.get("size", [0.4, 0.2, 0.4])
	var sx: float = float(sz[0])
	var sy: float = float(sz[1])
	var sz_z: float = float(sz[2])

	match kind:
		"bolt":
			return build_hex_bolt(sx * 0.52, sy * 0.72)
		"pin":
			var c := CylinderMesh.new()
			c.top_radius = sx * 0.36
			c.bottom_radius = sx * 0.48
			c.height = sy
			c.radial_segments = 12
			return c
		"spring":
			return build_coil_spring(sx * 0.42, 0.02, sy, 4.0)
		"clip":
			var b := BoxMesh.new()
			b.size = Vector3(sx, sy * 0.65, sz_z * 0.55)
			return b
		"glass":
			return build_dome(sx * 0.5, sy * 0.75, 22, 6)
		"gear":
			return build_gear(sx * 0.5, sy, 14, sx * 0.14)
		"dial":
			var t := TorusMesh.new()
			t.inner_radius = sx * 0.34
			t.outer_radius = sx * 0.52
			t.rings = 20
			t.ring_segments = 8
			return t
		"wing":
			var t2 := TorusMesh.new()
			t2.inner_radius = sx * 0.44
			t2.outer_radius = sx * 0.52
			t2.rings = 28
			t2.ring_segments = 8
			return t2
		"core":
			var s := SphereMesh.new()
			s.radius = sx * 0.48
			s.height = sx * 0.96
			s.radial_segments = 16
			s.rings = 10
			return s
		_: # plate / bezel
			var cyl := CylinderMesh.new()
			cyl.top_radius = sx * 0.5
			cyl.bottom_radius = sx * 0.52
			cyl.height = sy
			cyl.radial_segments = 24
			return cyl


static func build_relic_chassis(shape_type: String, mats: TFMaterialLibrary, accent: Color, enamel: Color) -> Node3D:
	## Distinct silhouette per relic type so all 32 relics feel handcrafted & iconic.
	var root := Node3D.new()
	root.name = "RelicChassis"

	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 0.72
	base_mesh.bottom_radius = 0.80
	base_mesh.height = 0.24
	base_mesh.radial_segments = 24

	var base_mi := MeshInstance3D.new()
	base_mi.mesh = base_mesh
	base_mi.position = Vector3(0.0, 0.02, 0.0)
	base_mi.material_override = mats.make_brushed_metal("chassis_brass_" + accent.to_html(false), Color(0.82, 0.62, 0.28).lerp(accent, 0.3))
	root.add_child(base_mi)

	# Enamel waist collar
	var collar := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.68
	cm.bottom_radius = 0.72
	cm.height = 0.14
	cm.radial_segments = 20
	collar.mesh = cm
	collar.position = Vector3(0.0, 0.14, 0.0)
	collar.material_override = mats.make_enamel("chassis_enamel_" + enamel.to_html(false), enamel)
	root.add_child(collar)

	# Upper crisp brass bezel ring + 12 radial watchmaker tick pips
	var bezel := MeshInstance3D.new()
	var bz := TorusMesh.new()
	bz.inner_radius = 0.59
	bz.outer_radius = 0.67
	bz.rings = 32
	bz.ring_segments = 10
	bezel.mesh = bz
	bezel.position = Vector3(0.0, 0.28, 0.0)
	bezel.material_override = mats.make_brushed_metal("bezel_gold", Color(0.92, 0.74, 0.34), 0.92, 0.22)
	root.add_child(bezel)

	var tick_mat: Material = mats.make_brushed_metal("tick_gold", Color(0.97, 0.84, 0.44), 0.95, 0.18)
	for i in 12:
		var ang: float = (float(i) / 12.0) * TAU
		var tick := MeshInstance3D.new()
		var tb := BoxMesh.new()
		tb.size = Vector3(0.03, 0.025, 0.10 if i % 3 == 0 else 0.055)
		tick.mesh = tb
		tick.position = Vector3(sin(ang) * 0.53, 0.30, cos(ang) * 0.53)
		tick.rotation.y = ang
		tick.material_override = tick_mat
		root.add_child(tick)

	# Subtle blued-steel / brass artisan hands sitting on top of dial
	var hand_m := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.035, 0.022, 0.44)
	hand_m.mesh = hm
	hand_m.position = Vector3(0.09, 0.315, -0.09)
	hand_m.rotation.y = -0.78
	hand_m.material_override = mats.make_brushed_metal("hand_steel", Color(0.18, 0.28, 0.42), 0.88, 0.22)
	root.add_child(hand_m)

	var hand_h := MeshInstance3D.new()
	var hh := BoxMesh.new()
	hh.size = Vector3(0.048, 0.026, 0.28)
	hand_h.mesh = hh
	hand_h.position = Vector3(-0.07, 0.322, -0.04)
	hand_h.rotation.y = 1.05
	hand_h.material_override = tick_mat
	root.add_child(hand_h)

	# Decorative silhouette ears / handles / arches based on shape_type
	var brass_mat: Material = mats.make_brushed_metal("trim_brass", Color(0.88, 0.70, 0.34))
	if shape_type in ["watch", "chronometer", "compass_boss", "astrolabe", "barometer"]:
		# Crown ring loop at -Z
		var crown := MeshInstance3D.new()
		var ct := TorusMesh.new()
		ct.inner_radius = 0.11
		ct.outer_radius = 0.16
		ct.rings = 16
		ct.ring_segments = 6
		crown.mesh = ct
		crown.rotation_degrees = Vector3(90, 0, 0)
		crown.position = Vector3(0.0, 0.12, -0.88)
		crown.material_override = brass_mat
		root.add_child(crown)
	elif shape_type in ["owl", "bird", "drone", "propeller"]:
		# Twin articulated wings/vanes
		for side in [-1.0, 1.0]:
			var vane := MeshInstance3D.new()
			var vb := BoxMesh.new()
			vb.size = Vector3(0.46, 0.08, 0.26)
			vane.mesh = vb
			vane.position = Vector3(side * 0.86, 0.16, 0.04)
			vane.rotation_degrees = Vector3(0, side * -18.0, side * 12.0)
			vane.material_override = brass_mat
			root.add_child(vane)
	elif shape_type in ["helmet", "hatch", "engine_boss", "sovereign_boss", "orrery_unit"]:
		# Outer brass stabilizer ribs / gantry ring
		for i in 4:
			var ang: float = i * PI * 0.5
			var rib := MeshInstance3D.new()
			var rb := BoxMesh.new()
			rb.size = Vector3(0.14, 0.26, 0.18)
			rib.mesh = rb
			rib.position = Vector3(cos(ang) * 0.74, 0.14, sin(ang) * 0.74)
			rib.rotation_degrees = Vector3(0, -rad_to_deg(ang), 0)
			rib.material_override = brass_mat
			root.add_child(rib)
	elif shape_type in ["box", "radio", "amp", "key_unit"]:
		# Square artisan cabinet plinth
		var box := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.52, 0.20, 1.24)
		box.mesh = bm
		box.position = Vector3(0.0, -0.02, 0.0)
		box.material_override = mats.make_walnut("walnut")
		root.add_child(box)

	return root
