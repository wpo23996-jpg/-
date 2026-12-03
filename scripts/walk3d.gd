extends Node3D
# Stage test for real 3D characters on the painted map: matching camera tilt, one sun, real shadows,
# rats that turn with the road. The rats here are stand-ins built from primitives.
const G = preload("res://scripts/game.gd")
const MODEL: String = "res://assets/kitchen/m/rat.glb"
var elev: float = deg_to_rad(52.0)
var s: float = 19.2 / 1672.0
var zs: float = 1.0
var lanes: Array = []
var rats: Array = []
var cam: Camera3D
var frame: int = 0
var spawn_i: int = 0
var tgt: Vector3
var csize: float = 10.8
var lean: float = 30.0


func _ready() -> void:
	zs = 1.0 / sin(elev)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--elev="):
			elev = deg_to_rad(a.substr(7).to_float())
			zs = 1.0 / sin(elev)
	for ln in G.K_LANES:
		var pts: Array = []
		for p in ln:
			pts.append(Vector3(p.x * s, 0.0, p.y * s * zs))
		lanes.append(pts)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.1, 0.07, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.9, 0.95, 1.0)
	env.ambient_light_energy = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.position = Vector3(-7, 10, -5)
	sun.look_at(Vector3.ZERO, Vector3.UP)
	sun.light_color = Color(1.0, 0.97, 0.93)
	sun.light_energy = 0.75
	sun.shadow_opacity = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 50.0
	sun.shadow_blur = 1.5
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(19.2, 10.8 * zs)
	ground.mesh = pm
	# the painted map keeps its own colours; the sun only adds the characters' shadows on top
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
void fragment() { vec3 c = texture(tex, UV).rgb; ALBEDO = c; EMISSION = c * 0.5; ROUGHNESS = 1.0; }
void light() { DIFFUSE_LIGHT += vec3(0.36) * ATTENUATION; }
"""
	var gm := ShaderMaterial.new()
	gm.shader = sh
	gm.set_shader_parameter("tex", load("res://assets/kitchen/map1.png"))
	ground.material_override = gm
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.position = Vector3(9.6, 0.0, 5.4 * zs)
	add_child(ground)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = csize
	cam.far = 200.0
	add_child(cam)
	tgt = Vector3(9.6, 0.0, 5.4 * zs)
	_place_cam()
	cam.make_current()
	print("WALK3D ready lanes=%d model=%s" % [lanes.size(), str(ResourceLoader.exists(MODEL))])


func _place_cam() -> void:
	cam.size = csize
	cam.position = tgt + Vector3(0.0, sin(elev), cos(elev)) * 25.0
	cam.look_at(tgt, Vector3.UP)


func mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	m.metallic_specular = 0.2
	return m


func part(parent: Node3D, mesh: Mesh, c: Color, pos: Vector3, scl: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(c)
	mi.position = pos
	mi.scale = scl
	mi.rotation = rot
	mi.layers = 2
	parent.add_child(mi)
	return mi


func make_rat() -> Dictionary:
	# characters lean back from the camera so their front and sides show, not just the top of the head
	var tilt := Node3D.new()
	add_child(tilt)
	tilt.rotation.x = -deg_to_rad(lean)
	var root := Node3D.new()
	tilt.add_child(root)
	var legs: Array = []
	var tail: Node3D = null
	var anim: AnimationPlayer = null
	if ResourceLoader.exists(MODEL):
		var inst: Node3D = load(MODEL).instantiate()
		root.add_child(inst)
		inst.scale = Vector3.ONE * 0.62
		anim = inst.find_child("AnimationPlayer", true, false)
		if anim != null and anim.get_animation_list().size() > 0:
			var an: String = anim.get_animation_list()[0]
			anim.get_animation(an).loop_mode = Animation.LOOP_LINEAR
			anim.play(an)
		else:
			# no clip in the file: the named leg and tail parts are swung by code
			for nm in ["leg_fl", "leg_fr", "leg_bl", "leg_br"]:
				var lg = inst.find_child(nm, true, false)
				if lg != null:
					legs.append(lg)
			tail = inst.find_child("tail", true, false)
		var vm := StandardMaterial3D.new()
		vm.vertex_color_use_as_albedo = true
		vm.vertex_color_is_srgb = true
		vm.roughness = 0.8
		vm.metallic_specular = 0.25
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = vm
		if rats.is_empty():
			print("WALK3D model parts legs=%d tail=%s meshes=%d" % [legs.size(), str(tail != null), inst.find_children("*", "MeshInstance3D", true, false).size()])
	else:
		var fur := Color(0.40, 0.25, 0.22)
		var pink := Color(0.86, 0.42, 0.40)
		var cap := CapsuleMesh.new()
		cap.radius = 0.15
		cap.height = 0.62
		part(root, cap, fur, Vector3(0, 0.22, 0.0), Vector3(1.0, 1.0, 0.95), Vector3(PI * 0.5, 0, 0))
		var bx := SphereMesh.new()
		bx.radius = 0.16
		bx.height = 0.32
		part(root, bx, Color(0.30, 0.17, 0.14), Vector3(0, 0.29, 0.06), Vector3(1.0, 0.75, 1.5))
		var sp := SphereMesh.new()
		sp.radius = 0.12
		sp.height = 0.24
		part(root, sp, fur, Vector3(0, 0.21, -0.38), Vector3(0.95, 0.85, 1.5))
		part(root, sp, pink, Vector3(0, 0.18, -0.56), Vector3(0.25, 0.25, 0.25))
		for sx in [-1.0, 1.0]:
			part(root, sp, pink, Vector3(sx * 0.11, 0.35, -0.3), Vector3(0.6, 0.6, 0.15))
		var cy := CylinderMesh.new()
		cy.top_radius = 0.035
		cy.bottom_radius = 0.04
		cy.height = 0.16
		for lp in [Vector3(-0.11, 0.15, -0.2), Vector3(0.11, 0.15, -0.2), Vector3(-0.11, 0.15, 0.2), Vector3(0.11, 0.15, 0.2)]:
			var hip := Node3D.new()
			hip.position = lp
			root.add_child(hip)
			part(hip, cy, pink, Vector3(0, -0.075, 0))
			legs.append(hip)
		tail = Node3D.new()
		tail.position = Vector3(0, 0.2, 0.3)
		root.add_child(tail)
		var tc := CylinderMesh.new()
		tc.top_radius = 0.012
		tc.bottom_radius = 0.028
		tc.height = 0.42
		part(tail, tc, pink, Vector3(0, 0.03, 0.21), Vector3.ONE, Vector3(-PI * 0.5 + 0.15, 0, 0))
	return {"root": root, "tilt": tilt, "legs": legs, "tail": tail, "anim": anim, "d": 0.0, "lane": spawn_i % lanes.size(), "lat": randf_range(-0.16, 0.16), "yaw": 0.0, "spd": randf_range(0.5, 0.6)}


func at(lane: int, d: float) -> Vector3:
	var pts: Array = lanes[lane]
	var acc: float = 0.0
	for i in pts.size() - 1:
		var seg: float = pts[i].distance_to(pts[i + 1])
		if acc + seg >= d:
			return pts[i].lerp(pts[i + 1], (d - acc) / maxf(seg, 0.0001))
		acc += seg
	return pts[pts.size() - 1]


func _process(dt: float) -> void:
	frame += 1
	if spawn_i < 16 and frame >= 10 + spawn_i * 38:
		rats.append(make_rat())
		spawn_i += 1
	var lead: Variant = null
	for r in rats:
		r["d"] += r["spd"] * dt
		var p: Vector3 = at(r["lane"], r["d"])
		var q: Vector3 = at(r["lane"], r["d"] + 0.25)
		var dir: Vector3 = q - p
		if dir.length() > 0.001:
			dir = dir.normalized()
			r["yaw"] = lerp_angle(r["yaw"], atan2(-dir.x, -dir.z), minf(1.0, dt * 7.0))
		var side: Vector3 = Vector3(-dir.z, 0, dir.x)
		var ph: float = r["d"] / 0.36 * TAU
		r["tilt"].position = p + side * r["lat"]
		r["root"].rotation.y = r["yaw"]
		if r["anim"] != null:
			# one drawn cycle is two steps; play it at the pace the feet actually cover ground
			r["anim"].speed_scale = r["spd"] / 0.31 * 0.8
		if r["anim"] == null and r["legs"].is_empty():
			# no skeleton yet: a stiff waddle stands in for the walk
			r["root"].rotation.z = sin(ph * 0.5) * 0.1
			r["root"].position.y = absf(sin(ph * 0.5)) * 0.035
		for i in r["legs"].size():
			r["legs"][i].rotation.x = sin(ph + (0.0 if i == 0 or i == 3 else PI)) * 0.65
		if r["tail"] != null:
			r["tail"].rotation.y = sin(ph) * 0.35
		if lead == null or r["d"] > lead["d"]:
			lead = r
	if frame > 120 and lead != null:
		csize = lerpf(csize, 3.6, minf(1.0, dt * 1.2))
		tgt = tgt.lerp(lead["tilt"].position, minf(1.0, dt * 1.5))
	_place_cam()
	if frame % 150 == 0:
		print("WALK3D f=%d rats=%d lead_d=%.1f" % [frame, rats.size(), lead["d"] if lead != null else 0.0])
