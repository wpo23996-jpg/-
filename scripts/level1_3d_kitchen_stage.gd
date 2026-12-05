extends Node3D
## Fully 3D replacement for level 1's painted background. Coordinates are mapped
## from the 1672x941 reference board so the gameplay lane/build anchors stay aligned.

var map_scale: float = 19.2 / 1672.0
var map_z_scale: float = 1.269
var path_points: Array = []
var build_points: Array[Vector2] = []
var animated: Array[Dictionary] = []
var flicker_lights: Array[OmniLight3D] = []
var clock: float = 0.0

const FLOOR_W := 19.2
const FLOOR_D := 13.7
const TILE := 1.2

func _ready() -> void:
	_build_floor()
	_build_route()
	_build_back_wall_and_shelves()
	_build_left_counter()
	_build_stove_station()
	_build_right_pantry()
	_build_mouse_entrance()
	_build_front_prep_counter()
	_build_tomatoes()
	_build_hanging_tools()
	_build_build_pads()
	_build_ambient_lights()

func _mat(c: Color, rough: float = 0.82, metallic: float = 0.0, glow: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metallic
	if c.a < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m

func _box(parent: Node3D, pos: Vector3, size: Vector3, c: Color, bevel: float = 0.0) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.position = pos
	n.material_override = _mat(c)
	parent.add_child(n)
	return n

func _cyl(parent: Node3D, pos: Vector3, r: float, h: float, c: Color, sides: int = 24) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r * 1.04
	mesh.height = h
	mesh.radial_segments = sides
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.position = pos
	n.material_override = _mat(c, 0.48, 0.18 if c.r < 0.6 else 0.0)
	parent.add_child(n)
	return n

func _sphere(parent: Node3D, pos: Vector3, size: Vector3, c: Color, glow: float = 0.0) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 20
	mesh.rings = 12
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.position = pos
	n.scale = size
	n.material_override = _mat(c, 0.5, 0.0, glow)
	parent.add_child(n)
	return n

func _torus(parent: Node3D, pos: Vector3, inner: float, outer: float, c: Color) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 32
	mesh.ring_segments = 12
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.position = pos
	n.material_override = _mat(c, 0.38, 0.35)
	parent.add_child(n)
	return n

func _p(px: float, py: float, y: float = 0.0) -> Vector3:
	return Vector3(px * map_scale, y, py * map_scale * map_z_scale)

func _root(px: float, py: float) -> Node3D:
	var n := Node3D.new()
	n.position = _p(px, py)
	add_child(n)
	return n

func _build_floor() -> void:
	# A thick tiled floor replaces the flat PNG completely.
	_box(self, Vector3(FLOOR_W * 0.5, -0.22, FLOOR_D * 0.5), Vector3(FLOOR_W + 0.4, 0.44, FLOOR_D + 0.4), Color("4b2a3b"))
	var colors := [Color("e99a32"), Color("f4ad3d"), Color("e58b2d"), Color("f0a33a")]
	var cols := 16
	var rows := 12
	var zstep := FLOOR_D / float(rows)
	for z in rows:
		for x in cols:
			var tile := _box(self, Vector3((x + 0.5) * TILE, 0.015, (z + 0.5) * zstep), Vector3(TILE - 0.045, 0.075, zstep - 0.045), colors[(x + z * 2) % colors.size()])
			# A slightly raised darker front edge gives the tiles a hand-crafted chunky profile.
			_box(self, tile.position + Vector3(0, -0.022, zstep * 0.47), Vector3(TILE - 0.06, 0.018, 0.025), Color("bd682b"))
	# Back and side brick walls are real geometry, not part of a texture.
	_box(self, Vector3(FLOOR_W * 0.5, 1.18, -0.18), Vector3(FLOOR_W, 2.35, 0.34), Color("542b42"))
	_box(self, Vector3(-0.16, 0.82, FLOOR_D * 0.5), Vector3(0.32, 1.65, FLOOR_D), Color("633148"))
	_box(self, Vector3(FLOOR_W + 0.16, 0.82, FLOOR_D * 0.5), Vector3(0.32, 1.65, FLOOR_D), Color("633148"))
	for x in range(18):
		for y in range(3):
			var brick := _box(self, Vector3(0.55 + x * 1.08, 1.95 + y * 0.38, -0.37), Vector3(1.02, 0.33, 0.09), Color("71344b") if (x + y) % 3 else Color("843c4b"))

func _build_route() -> void:
	if path_points.size() < 2:
		return
	_add_ribbon(path_points, 2.18, Color("b85e37"), 0.085)
	_add_ribbon(path_points, 2.02, Color("ffe0a0"), 0.115)
	# A few flour flecks add texture without making the path noisy.
	for i in range(36):
		var idx := int(float(i) / 36.0 * float(path_points.size() - 1))
		var p: Vector3 = path_points[idx]
		_sphere(self, p + Vector3(randf_range(-0.45, 0.45), 0.135, randf_range(-0.35, 0.35)), Vector3(0.045, 0.012, 0.035), Color("f4c879"))

func _add_ribbon(points: Array, width: float, c: Color, y: float) -> void:
	var verts := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in points.size():
		var prev: Vector3 = points[maxi(0, i - 1)]
		var nxt: Vector3 = points[mini(points.size() - 1, i + 1)]
		var dir := Vector2(nxt.x - prev.x, nxt.z - prev.z).normalized()
		var side := Vector3(-dir.y, 0, dir.x) * width * 0.5
		verts.append(Vector3(points[i].x, y, points[i].z) + side)
		verts.append(Vector3(points[i].x, y, points[i].z) - side)
	for i in points.size() - 1:
		var a := i * 2
		indices.append_array(PackedInt32Array([a, a + 2, a + 1, a + 1, a + 2, a + 3]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(c, 0.95)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _build_back_wall_and_shelves() -> void:
	var shelf := _root(350, 118)
	_box(shelf, Vector3(0, 0.72, 0.2), Vector3(4.4, 0.16, 0.72), Color("9b542e"))
	_box(shelf, Vector3(0, 1.12, -0.12), Vector3(4.4, 0.72, 0.14), Color("3c263c"))
	for i in 6:
		var x := -1.75 + float(i) * 0.7
		var jar := _cyl(shelf, Vector3(x, 0.92, 0.22), 0.16, 0.38, Color("b77a46") if i % 2 == 0 else Color("778a8b"))
		_cyl(shelf, Vector3(x, 1.13, 0.22), 0.17, 0.055, Color("e6bd7b"))
	# Hanging utensils are separate swinging objects.
	for i in 4:
		var pan := Node3D.new()
		pan.position = _p(820 + i * 100, 20, 1.6)
		add_child(pan)
		_cyl(pan, Vector3(0, 0, 0), 0.19, 0.075, Color("45384a"))
		_box(pan, Vector3(0.27, 0.01, 0), Vector3(0.62, 0.055, 0.08), Color("a77b50"))
		animated.append({"node": pan, "kind": "swing", "phase": i * 0.9, "base": pan.rotation})

func _build_left_counter() -> void:
	var r := _root(255, 180)
	_box(r, Vector3(0, 0.42, 0), Vector3(4.8, 0.84, 1.45), Color("673449"))
	_box(r, Vector3(0, 0.91, 0), Vector3(4.95, 0.16, 1.58), Color("b66a36"))
	for x in [-1.9, -0.65, 0.65, 1.9]:
		_box(r, Vector3(x, 0.45, 0.75), Vector3(0.9, 0.58, 0.045), Color("9c4c34"))
		_sphere(r, Vector3(x + 0.32, 0.47, 0.79), Vector3(0.07, 0.07, 0.035), Color("ffc45a"))
	# Oversized stock pot and wooden spoon.
	var pot := Node3D.new()
	pot.position = Vector3(0.8, 1.0, 0.0)
	r.add_child(pot)
	_cyl(pot, Vector3(0, 0.35, 0), 0.48, 0.62, Color("aaa3bd"))
	_torus(pot, Vector3(0, 0.68, 0), 0.39, 0.47, Color("e2d7e4"))
	var soup := _cyl(pot, Vector3(0, 0.665, 0), 0.36, 0.025, Color("d98b35"))
	animated.append({"node": soup, "kind": "liquid", "phase": 0.5, "base": soup.scale})
	_box(pot, Vector3(0.52, 0.36, 0), Vector3(0.48, 0.06, 0.08), Color("49374a"))
	_add_steam(pot, Vector3(0, 0.92, 0), 3)

func _build_stove_station() -> void:
	var r := _root(1210, 170)
	_box(r, Vector3(0, 0.47, 0), Vector3(4.0, 0.94, 2.1), Color("613048"))
	_box(r, Vector3(0, 1.0, 0), Vector3(4.12, 0.16, 2.22), Color("a65b37"))
	for x in [-0.95, 0.95]:
		_cyl(r, Vector3(x, 1.11, -0.2), 0.57, 0.12, Color("282638"))
		_torus(r, Vector3(x, 1.18, -0.2), 0.39, 0.48, Color("e69a36"))
		var flame := _sphere(r, Vector3(x, 1.32, -0.2), Vector3(0.78, 0.42, 0.68), Color("f05a23"), 0.55)
		var core := _sphere(r, Vector3(x, 1.42, -0.2), Vector3(0.4, 0.32, 0.36), Color("ffd35b"), 0.8)
		animated.append({"node": flame, "kind": "flame", "phase": randf() * TAU, "base": flame.scale})
		animated.append({"node": core, "kind": "core", "phase": randf() * TAU, "base": core.scale})
		var pot := Node3D.new()
		pot.position = Vector3(x, 1.23, -0.2)
		r.add_child(pot)
		_cyl(pot, Vector3(0, 0.38, 0), 0.48, 0.68, Color("b9a9c6"))
		_torus(pot, Vector3(0, 0.74, 0), 0.4, 0.48, Color("e7dbe9"))
		var liquid := _cyl(pot, Vector3(0, 0.73, 0), 0.36, 0.028, Color("e9a64b"))
		animated.append({"node": liquid, "kind": "liquid", "phase": x, "base": liquid.scale})
		_add_steam(pot, Vector3(0, 0.94, 0), 4)
		var light := OmniLight3D.new()
		light.position = Vector3(x, 0.5, 0)
		light.light_color = Color("ff7130")
		light.light_energy = 1.0
		light.omni_range = 3.4
		light.shadow_enabled = false
		r.add_child(light)
		flicker_lights.append(light)
	# Heavy oven fascia and three tactile knobs.
	for x in [-0.72, 0, 0.72]:
		var knob := _cyl(r, Vector3(x, 0.52, 1.08), 0.14, 0.10, Color("d93e35"))
		knob.rotation.x = PI * 0.5
		animated.append({"node": knob, "kind": "knob", "phase": x, "base": knob.rotation})

func _add_steam(parent: Node3D, origin: Vector3, count: int) -> void:
	for i in count:
		var puff := _sphere(parent, origin + Vector3((i - (count - 1) * 0.5) * 0.16, i * 0.12, 0), Vector3(0.18, 0.25, 0.16), Color(0.94, 0.88, 0.9, 0.62))
		puff.material_override = _mat(Color(0.94, 0.88, 0.9, 0.62), 1.0)
		animated.append({"node": puff, "kind": "steam", "phase": i * 1.7, "base": puff.scale, "origin": puff.position})

func _build_right_pantry() -> void:
	var r := _root(1585, 585)
	_box(r, Vector3(0, 0.82, 0), Vector3(1.45, 1.65, 0.36), Color("5a3046"))
	_box(r, Vector3(0, 0.82, 0.21), Vector3(1.08, 1.38, 0.08), Color("e6a13d"))
	_box(r, Vector3(0, 0.76, 0.28), Vector3(0.86, 1.2, 0.05), Color("32243b"))
	for y in [0.42, 0.78, 1.12]:
		_box(r, Vector3(0, y, 0.34), Vector3(0.82, 0.045, 0.08), Color("c27b38"))
	for y in [0.56, 0.91]:
		for x in [-0.2, 0.2]:
			_cyl(r, Vector3(x, y, 0.4), 0.1, 0.18, Color("e4ad56"), 16)
	var door := Node3D.new()
	door.position = Vector3(-0.42, 0.16, 0.44)
	r.add_child(door)
	_box(door, Vector3(0.4, 0.43, 0), Vector3(0.82, 0.84, 0.08), Color("a75c32"))
	_sphere(door, Vector3(0.72, 0.43, 0.07), Vector3(0.08, 0.08, 0.08), Color("ffd16a"))
	animated.append({"node": door, "kind": "door", "phase": 0.0, "base": door.rotation})

func _build_mouse_entrance() -> void:
	var r := _root(65, 390)
	_box(r, Vector3(0, 0.28, 0), Vector3(1.35, 0.56, 0.38), Color("8e4b36"))
	_box(r, Vector3(0, 0.55, 0.08), Vector3(1.55, 0.18, 0.46), Color("d58a40"))
	_box(r, Vector3(0, 0.06, 0.22), Vector3(0.88, 0.48, 0.06), Color("261e31"))
	# Cheese crumbs near the entrance.
	for i in 4:
		_sphere(r, Vector3(-0.5 + i * 0.3, 0.12, 0.45), Vector3(0.1, 0.06, 0.1), Color("f4c45c"))

func _build_front_prep_counter() -> void:
	var r := _root(270, 825)
	_box(r, Vector3(0, 0.36, 0), Vector3(4.3, 0.72, 1.35), Color("693448"))
	_box(r, Vector3(0, 0.77, 0), Vector3(4.42, 0.14, 1.48), Color("a85e34"))
	for x in [-1.8, -0.6, 0.6, 1.8]:
		_box(r, Vector3(x, 0.4, 0.70), Vector3(0.82, 0.55, 0.04), Color("9c4d35"))
	var board := _box(r, Vector3(0.1, 0.88, -0.1), Vector3(1.4, 0.09, 0.72), Color("d9a35a"))
	var knife := _box(r, Vector3(0.1, 0.98, -0.1), Vector3(0.75, 0.035, 0.12), Color("c9d0d8"))
	knife.rotation.y = -0.35
	var handle := _box(r, Vector3(-0.3, 0.98, -0.1), Vector3(0.28, 0.07, 0.15), Color("4c2c36"))
	handle.rotation.y = -0.35
	var bowl := _cyl(r, Vector3(1.3, 0.94, 0.05), 0.3, 0.14, Color("b9a8c4"))
	_add_steam(r, Vector3(-1.25, 0.9, -0.15), 2)

func _build_tomatoes() -> void:
	var r := _root(150, 760)
	for i in 2:
		var tomato := _sphere(r, Vector3(i * 0.7, 0.35, i * 0.22), Vector3(0.82, 0.72, 0.78), Color("e92f31"))
		var stem := _sphere(r, Vector3(i * 0.7, 0.72, i * 0.22), Vector3(0.22, 0.07, 0.22), Color("438d3d"))
		animated.append({"node": tomato, "kind": "bob", "phase": i * 1.2, "base": tomato.position})

func _build_hanging_tools() -> void:
	for i in 5:
		var tool := Node3D.new()
		tool.position = _p(720 + i * 95, 12, 2.2)
		add_child(tool)
		_cyl(tool, Vector3(0, 0, 0), 0.12, 0.08, Color("4c3a4d"))
		_box(tool, Vector3(0, -0.3, 0), Vector3(0.06, 0.55, 0.05), Color("ba8550"))
		animated.append({"node": tool, "kind": "swing", "phase": i * 0.6, "base": tool.rotation})

func _build_build_pads() -> void:
	var pts := build_points
	if pts.is_empty():
		pts = [Vector2(420,375), Vector2(710,270), Vector2(1080,375), Vector2(1240,490), Vector2(690,700), Vector2(690,490), Vector2(320,600), Vector2(1150,700)]
	for p in pts:
		var at := _p(p.x, p.y, 0.1)
		var pad := Node3D.new()
		pad.position = at
		add_child(pad)
		_cyl(pad, Vector3(0, 0.08, 0), 0.53, 0.22, Color("38273f"))
		_cyl(pad, Vector3(0, 0.20, 0), 0.48, 0.08, Color("f2a62e"))
		_torus(pad, Vector3(0, 0.25, 0), 0.39, 0.46, Color("ffd45a"))
		# 3D chef hat: crown made from soft lobes, band and short base.
		var hat := Node3D.new()
		hat.position = Vector3(0, 0.28, 0)
		pad.add_child(hat)
		_box(hat, Vector3(0, 0.12, 0), Vector3(0.34, 0.22, 0.24), Color("f4e9dc"))
		for i in 3:
			_sphere(hat, Vector3(-0.11 + i * 0.11, 0.32 + (0.04 if i == 1 else 0.0), 0), Vector3(0.20, 0.25, 0.21), Color("fff0df"))
		_box(hat, Vector3(0, 0.02, 0.01), Vector3(0.36, 0.06, 0.26), Color("cbb9bd"))

func _build_ambient_lights() -> void:
	var warm := OmniLight3D.new()
	warm.position = Vector3(13.8, 2.6, 1.5)
	warm.light_color = Color("ff762f")
	warm.light_energy = 1.15
	warm.omni_range = 6.5
	warm.shadow_enabled = false
	add_child(warm)
	flicker_lights.append(warm)
	var fill := OmniLight3D.new()
	fill.position = Vector3(4.0, 3.5, 4.5)
	fill.light_color = Color("ffc77c")
	fill.light_energy = 0.55
	fill.omni_range = 11.0
	fill.shadow_enabled = false
	add_child(fill)

func _process(delta: float) -> void:
	clock += delta
	for item in animated:
		var n: Node3D = item.node
		var phase: float = item.phase
		match item.kind:
			"flame":
				n.scale = item.base * Vector3(1.0 + 0.12 * sin(clock * 9.0 + phase), 0.9 + 0.24 * sin(clock * 13.0 + phase), 1.0)
			"core":
				n.scale = item.base * Vector3(1.0, 0.9 + 0.16 * sin(clock * 15.0 + phase), 1.0)
			"steam":
				var cycle := fposmod(clock * 0.36 + phase, 1.0)
				n.position = item.origin + Vector3(0, cycle * 0.65, 0)
				n.scale = item.base * (0.55 + cycle * 0.75)
				n.visible = cycle < 0.92
			"liquid":
				n.scale.y = item.base.y * (1.0 + 0.10 * sin(clock * 5.0 + phase))
			"swing":
				n.rotation.z = 0.06 * sin(clock * 1.4 + phase)
			"door":
				n.rotation.y = item.base.y + 0.07 + 0.035 * sin(clock * 0.65 + phase)
			"bob":
				n.position.y = item.base.y + 0.025 * sin(clock * 1.6 + phase)
			"knob":
				n.rotation.y = item.base.y + 0.025 * sin(clock * 1.8 + phase)
	for i in flicker_lights.size():
		flicker_lights[i].light_energy = (0.95 if i == 0 else 0.8) + 0.18 * sin(clock * 8.0 + i * 1.3)
