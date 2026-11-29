extends Node3D
# Tracked bulldozer: model built from parts in code (placeholder until a scanned
# model is bought), plus driving and blade logic. Forward is -Z.

const BLADE_Z: float = 2.85
const HALF_BLADE: float = 1.8
const MAX_F: float = 3.2
const MAX_R: float = 2.4

var terrain = null
var throttle: float = 0.0
var steer: float = 0.0
var blade_down: bool = true
var pos2: Vector2 = Vector2.ZERO
var yaw: float = 0.0
var speed: float = 0.0
var soil_load: float = 0.0

var _blade: Node3D
var _blade_y: float = 0.0
var _dust: CPUParticles3D
var _y: float = 0.0
var _pitch: float = 0.0
var _roll: float = 0.0
var _paints: Array = []
var _m_yellow: ShaderMaterial
var _m_dark: ShaderMaterial
var _m_steel: ShaderMaterial
var _m_track: ShaderMaterial
var _m_glass: StandardMaterial3D
var _m_chrome: StandardMaterial3D
var _m_lamp: StandardMaterial3D


func _ready() -> void:
	_make_materials()
	_build_tracks()
	_build_body()
	_build_blade()
	_build_dust()
	place(pos2.x, pos2.y, yaw)


func _paint(col: Color, metal: float, rough: float, dirt_amt: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/paint.gdshader")
	m.set_shader_parameter("base", col)
	m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("dirt_amt", dirt_amt)
	var p := "res://assets/dl/ground_b_diff.jpg"
	if not ResourceLoader.exists(p):
		p = "res://assets/dl/ground_a_diff.jpg"
	if ResourceLoader.exists(p):
		m.set_shader_parameter("dirt", load(p))
		m.set_shader_parameter("has_dirt", 1.0)
	_paints.append(m)
	return m


func _make_materials() -> void:
	_m_yellow = _paint(Color(0.80, 0.52, 0.04), 0.15, 0.42, 1.0)
	_m_dark = _paint(Color(0.06, 0.06, 0.065), 0.5, 0.55, 1.0)
	_m_steel = _paint(Color(0.42, 0.41, 0.40), 0.9, 0.34, 0.75)
	_m_track = _paint(Color(0.10, 0.095, 0.09), 0.7, 0.6, 1.35)
	_m_glass = StandardMaterial3D.new()
	_m_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_m_glass.albedo_color = Color(0.35, 0.45, 0.48, 0.38)
	_m_glass.roughness = 0.04
	_m_glass.metallic = 0.3
	_m_chrome = StandardMaterial3D.new()
	_m_chrome.albedo_color = Color(0.8, 0.8, 0.82)
	_m_chrome.metallic = 1.0
	_m_chrome.roughness = 0.15
	_m_lamp = StandardMaterial3D.new()
	_m_lamp.albedo_color = Color(1, 0.97, 0.85)
	_m_lamp.emission_enabled = true
	_m_lamp.emission = Color(1, 0.95, 0.8)
	_m_lamp.emission_energy_multiplier = 1.5


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 28
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


# Cylinder between two points (hydraulic rams, rails).
func _rod(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material) -> void:
	var d: Vector3 = b - a
	var mi := _cyl(parent, radius, d.length(), (a + b) * 0.5, mat)
	var up := d.normalized()
	var axis := Vector3.UP.cross(up)
	if axis.length() > 0.0001:
		mi.transform.basis = Basis(axis.normalized(), Vector3.UP.angle_to(up))


func _build_tracks() -> void:
	var side_rot := Vector3(0, 0, PI * 0.5)
	for sx in [-1.0, 1.0]:
		var x: float = sx * 1.0
		var t := Node3D.new()
		t.position = Vector3(x, 0, 0)
		add_child(t)
		# belt: flat runs plus rounded ends
		_box(t, Vector3(0.56, 0.1, 3.2), Vector3(0, 0.05, 0), _m_track)
		_box(t, Vector3(0.56, 0.1, 3.2), Vector3(0, 0.95, 0), _m_track)
		_cyl(t, 0.5, 0.56, Vector3(0, 0.5, -1.6), _m_track, side_rot)
		_cyl(t, 0.5, 0.56, Vector3(0, 0.5, 1.6), _m_track, side_rot)
		# frame, hubs, rollers
		_box(t, Vector3(0.36, 0.5, 3.1), Vector3(0, 0.5, 0), _m_dark)
		_box(t, Vector3(0.08, 0.34, 2.7), Vector3(sx * 0.2, 0.52, 0), _m_yellow)
		_cyl(t, 0.33, 0.6, Vector3(0, 0.5, -1.6), _m_yellow, side_rot)
		_cyl(t, 0.36, 0.6, Vector3(0, 0.5, 1.6), _m_steel, side_rot)
		_cyl(t, 0.12, 0.64, Vector3(0, 0.5, 1.6), _m_dark, side_rot)
		for k in 6:
			_cyl(t, 0.13, 0.6, Vector3(0, 0.2, -1.25 + k * 0.5), _m_steel, side_rot)
		for k in 2:
			_cyl(t, 0.1, 0.6, Vector3(0, 0.84, -0.6 + k * 1.2), _m_steel, side_rot)
		# grousers along the flat runs and around both ends
		var n_flat: int = 17
		for k in n_flat:
			var z: float = -1.6 + k * (3.2 / (n_flat - 1))
			_box(t, Vector3(0.6, 0.05, 0.07), Vector3(0, -0.015, z), _m_track)
			_box(t, Vector3(0.6, 0.05, 0.07), Vector3(0, 1.015, z), _m_track)
		for e in [-1.0, 1.0]:
			for k in range(1, 8):
				var a: float = k * PI / 8.0
				var py: float = 0.5 - cos(a) * 0.52
				var pz: float = e * (1.6 + sin(a) * 0.52)
				_box(t, Vector3(0.6, 0.05, 0.07), Vector3(0, py, pz), _m_track, Vector3(-e * a, 0, 0))
		# fender
		_box(self, Vector3(0.66, 0.05, 2.5), Vector3(x, 1.09, 0.35), _m_yellow)


func _build_body() -> void:
	_box(self, Vector3(1.5, 0.55, 3.7), Vector3(0, 0.72, 0.05), _m_dark)
	# engine hood with a sloped nose and side louvres
	_box(self, Vector3(1.28, 0.95, 1.9), Vector3(0, 1.55, -0.95), _m_yellow)
	_box(self, Vector3(1.2, 0.1, 1.7), Vector3(0, 2.05, -0.95), _m_yellow)
	for sx in [-1.0, 1.0]:
		for k in 7:
			_box(self, Vector3(0.02, 0.05, 1.1), Vector3(sx * 0.65, 1.3 + k * 0.09, -0.95), _m_dark)
	# radiator guard
	_box(self, Vector3(1.4, 1.15, 0.1), Vector3(0, 1.5, -1.95), _m_yellow)
	_box(self, Vector3(1.1, 0.85, 0.04), Vector3(0, 1.52, -2.01), _m_dark)
	for k in 9:
		_box(self, Vector3(1.1, 0.025, 0.03), Vector3(0, 1.14 + k * 0.095, -2.04), _m_steel)
	# exhaust and air pre-cleaner
	_cyl(self, 0.055, 1.0, Vector3(0.38, 2.55, -1.25), _m_dark)
	_cyl(self, 0.07, 0.3, Vector3(0.38, 2.2, -1.25), _m_steel)
	_cyl(self, 0.1, 0.22, Vector3(-0.38, 2.3, -1.3), _m_dark)
	_cyl(self, 0.04, 0.2, Vector3(-0.38, 2.12, -1.3), _m_steel)
	# cab: floor, pillars, roof, glass, seat
	_box(self, Vector3(1.75, 0.14, 1.7), Vector3(0, 1.17, 0.8), _m_yellow)
	_box(self, Vector3(1.7, 0.55, 1.6), Vector3(0, 1.5, 0.8), _m_yellow)
	for sx in [-1.0, 1.0]:
		for z in [0.04, 1.56]:
			_box(self, Vector3(0.09, 0.95, 0.09), Vector3(sx * 0.8, 2.22, z), _m_dark)
		_box(self, Vector3(0.03, 0.88, 1.42), Vector3(sx * 0.82, 2.22, 0.8), _m_glass)
	_box(self, Vector3(1.52, 0.88, 0.03), Vector3(0, 2.22, 0.03), _m_glass)
	_box(self, Vector3(1.52, 0.88, 0.03), Vector3(0, 2.22, 1.57), _m_glass)
	_box(self, Vector3(1.86, 0.11, 1.85), Vector3(0, 2.75, 0.8), _m_yellow)
	_box(self, Vector3(1.6, 0.05, 1.6), Vector3(0, 2.83, 0.8), _m_dark)
	_box(self, Vector3(0.5, 0.5, 0.5), Vector3(0, 1.95, 1.0), _m_dark)
	_box(self, Vector3(0.5, 0.6, 0.12), Vector3(0, 2.3, 1.28), _m_dark)
	for sx in [-1.0, 1.0]:
		_box(self, Vector3(0.16, 0.1, 0.06), Vector3(sx * 0.6, 2.68, -0.14), _m_lamp)
	# rear tank and tow hitch
	_box(self, Vector3(1.5, 0.75, 0.5), Vector3(0, 1.38, 1.95), _m_yellow)
	_box(self, Vector3(0.4, 0.2, 0.3), Vector3(0, 0.6, 2.05), _m_steel)
	# handrails
	for sx in [-1.0, 1.0]:
		_rod(self, Vector3(sx * 0.9, 1.24, 0.0), Vector3(sx * 0.9, 1.75, 0.0), 0.02, _m_dark)
		_rod(self, Vector3(sx * 0.9, 1.75, 0.0), Vector3(sx * 0.9, 1.75, -0.7), 0.02, _m_dark)


func _build_blade() -> void:
	_blade = Node3D.new()
	add_child(_blade)
	var r: float = 1.05
	var zb: float = -2.62
	var segs: int = 9
	for k in segs:
		var a: float = deg_to_rad(-46.0 + 92.0 * (k + 0.5) / segs)
		var y: float = 0.66 + r * sin(a)
		var z: float = zb - r * (1.0 - cos(a))
		var m: Material = _m_steel
		_box(_blade, Vector3(3.7, r * deg_to_rad(92.0) / segs + 0.012, 0.05), Vector3(0, y, z), m, Vector3(-a, 0, 0))
	# cutting edge, top guard, end plates, back ribs
	_box(_blade, Vector3(3.72, 0.16, 0.035), Vector3(0, 0.0, zb - 0.335), _m_dark, Vector3(deg_to_rad(40.0), 0, 0))
	_box(_blade, Vector3(3.7, 0.07, 0.1), Vector3(0, 1.43, zb - 0.3), _m_yellow)
	for sx in [-1.0, 1.0]:
		_box(_blade, Vector3(0.05, 1.42, 0.42), Vector3(sx * 1.86, 0.69, zb - 0.14), _m_yellow)
	_box(_blade, Vector3(3.6, 1.1, 0.04), Vector3(0, 0.68, zb + 0.06), _m_yellow)
	for k in 5:
		_box(_blade, Vector3(0.06, 1.05, 0.2), Vector3(-1.5 + k * 0.75, 0.68, zb + 0.16), _m_yellow)
	_box(_blade, Vector3(3.6, 0.12, 0.2), Vector3(0, 0.4, zb + 0.16), _m_yellow)
	_box(_blade, Vector3(3.6, 0.12, 0.2), Vector3(0, 1.0, zb + 0.16), _m_yellow)
	# push arms and hydraulic rams
	for sx in [-1.0, 1.0]:
		_box(_blade, Vector3(0.14, 0.2, 2.5), Vector3(sx * 1.44, 0.42, -1.35), _m_yellow, Vector3(deg_to_rad(-2.0), 0, 0))
		_rod(_blade, Vector3(sx * 0.78, 1.72, -1.5), Vector3(sx * 0.78, 1.34, -2.05), 0.075, _m_yellow)
		_rod(_blade, Vector3(sx * 0.78, 1.34, -2.05), Vector3(sx * 0.78, 0.98, -2.5), 0.04, _m_chrome)
		_rod(_blade, Vector3(sx * 1.44, 0.55, -1.6), Vector3(sx * 1.3, 0.75, -2.5), 0.045, _m_chrome)


func _build_dust() -> void:
	_dust = CPUParticles3D.new()
	_dust.position = Vector3(0, 0.45, -3.3)
	_dust.amount = 70
	_dust.lifetime = 1.8
	_dust.local_coords = false
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(1.8, 0.25, 0.4)
	_dust.direction = Vector3(0, 1, -0.3)
	_dust.spread = 55.0
	_dust.initial_velocity_min = 0.4
	_dust.initial_velocity_max = 1.4
	_dust.gravity = Vector3(0, 0.25, 0)
	_dust.scale_amount_min = 0.9
	_dust.scale_amount_max = 2.4
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.0))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	grad.add_point(0.15, Color(1, 1, 1, 1.0))
	_dust.color_ramp = grad
	var puff := Gradient.new()
	puff.set_color(0, Color(1, 1, 1, 1))
	puff.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = puff
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 1.0)
	var dm := StandardMaterial3D.new()
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dm.vertex_color_use_as_albedo = true
	dm.albedo_color = Color(0.62, 0.52, 0.4, 0.22)
	dm.albedo_texture = gt
	qm.material = dm
	_dust.mesh = qm
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust.emitting = false
	add_child(_dust)


func place(x: float, z: float, new_yaw: float) -> void:
	pos2 = Vector2(x, z)
	yaw = new_yaw
	speed = 0.0
	if terrain != null:
		_y = terrain.height_at(x, z)
	_pitch = 0.0
	_roll = 0.0
	_apply()


func forward2() -> Vector2:
	return Vector2(-sin(yaw), -cos(yaw))


func step(dt: float) -> void:
	var target: float = throttle * (MAX_F if throttle >= 0.0 else MAX_R)
	if soil_load > 0.02 and throttle > 0.0:
		target *= 0.82
	speed = move_toward(speed, target, 3.0 * dt)
	var turn: float = steer * 0.85 * (0.45 + 0.55 * absf(speed) / MAX_F)
	if speed < -0.05:
		turn = -turn
	yaw += turn * dt
	var f := forward2()
	var r := Vector2(-f.y, f.x)
	pos2 += f * speed * dt
	var lim: float = 28.0
	pos2.x = clampf(pos2.x, -lim, lim)
	pos2.y = clampf(pos2.y, -lim, lim)
	_blade_y = move_toward(_blade_y, 0.0 if blade_down else 0.65, 1.2 * dt)
	soil_load = 0.0
	if terrain != null:
		if blade_down and _blade_y < 0.05 and speed > 0.05:
			var bc: Vector2 = pos2 + f * BLADE_Z
			soil_load = terrain.doze(bc, f, HALF_BLADE, 0.0)
			terrain.relax(bc, f, HALF_BLADE)
		if absf(speed) > 0.05:
			for s in [-1.5, -0.9, -0.3, 0.3, 0.9, 1.5]:
				for o in [-0.2, 0.0, 0.2]:
					terrain.press(pos2 + r * (1.0 + o) + f * s)
					terrain.press(pos2 - r * (1.0 + o) + f * s)
		var hf: float = (terrain.height_at(pos2.x + f.x * 1.5 + r.x, pos2.y + f.y * 1.5 + r.y) + terrain.height_at(pos2.x + f.x * 1.5 - r.x, pos2.y + f.y * 1.5 - r.y)) * 0.5
		var hb: float = (terrain.height_at(pos2.x - f.x * 1.5 + r.x, pos2.y - f.y * 1.5 + r.y) + terrain.height_at(pos2.x - f.x * 1.5 - r.x, pos2.y - f.y * 1.5 - r.y)) * 0.5
		var hl: float = (terrain.height_at(pos2.x - r.x + f.x, pos2.y - r.y + f.y) + terrain.height_at(pos2.x - r.x - f.x, pos2.y - r.y - f.y)) * 0.5
		var hr: float = (terrain.height_at(pos2.x + r.x + f.x, pos2.y + r.y + f.y) + terrain.height_at(pos2.x + r.x - f.x, pos2.y + r.y - f.y)) * 0.5
		var k: float = minf(1.0, 8.0 * dt)
		_y = lerpf(_y, maxf((hf + hb) * 0.5, (hl + hr) * 0.5), k)
		_pitch = lerpf(_pitch, atan2(hf - hb, 3.0), k)
		_roll = lerpf(_roll, atan2(hr - hl, 2.0), k)
	_apply()


func _apply() -> void:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, _pitch) * Basis(Vector3.BACK, _roll)
	transform = Transform3D(b, Vector3(pos2.x, _y, pos2.y))
	if _blade != null:
		_blade.position.y = _blade_y
	if _dust != null:
		_dust.emitting = soil_load > 0.01
	var inv: Transform3D = global_transform.affine_inverse() if is_inside_tree() else transform.affine_inverse()
	for m in _paints:
		m.set_shader_parameter("inv_root", inv)
