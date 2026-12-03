extends Node3D
# Stage test for real 3D characters on the painted map: matching camera tilt, one sun, real shadows,
# rats that turn with the road. The rats here are stand-ins built from primitives.
const G = preload("res://scripts/game.gd")
const MODEL: String = "res://assets/kitchen/m/rat_walk.glb"
# model file, scale to world, ground covered by one walk cycle (model units), x offset of the feet, pace, body radius
const KINDS: Array = [
	["res://assets/kitchen/m/rat_walk.glb", 0.365, 1.465, 0.115, 0.55, 0.2],
	["res://assets/kitchen/m/fat_walk.glb", 0.52, 0.535, 0.0, 0.25, 0.36],
	["res://assets/kitchen/m/bomber_walk.glb", 0.3, 0.916, 0.0, 0.6, 0.17],
	["res://assets/kitchen/m/shield_walk.glb", 0.40, 0.922, 0.0, 0.42, 0.24],
	["res://assets/kitchen/m/king_walk.glb", 0.59, 0.473, 0.0, 0.22, 0.4],
	["res://assets/kitchen/m/cat_walk.glb", 0.365, 0.627, 0.0, 0.32, 0.18],
	["res://assets/kitchen/m/chef_walk.glb", 0.47, 0.553, 0.0, 0.32, 0.22],
]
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
var lean: float = 38.0
var puffs: Array = []
var towers: Array = []
var shots: Array = []
# tower model, world scale, range, seconds between shots, shot colour, turns to aim
const TOWERS: Array = [
	["res://assets/kitchen/m/tw_chili.glb", 0.95, 2.6, 0.5, Color(1.0, 0.55, 0.15), true],
	["res://assets/kitchen/m/tw_meat.glb", 0.95, 3.4, 1.8, Color(0.55, 0.25, 0.15), true],
	["res://assets/kitchen/m/tw_cook.glb", 0.9, 2.2, 1.4, Color(0.95, 0.97, 1.0), false],
	["res://assets/kitchen/m/tw_pepper.glb", 0.95, 3.8, 1.5, Color(0.2, 0.18, 0.16), true],
	["res://assets/kitchen/m/tw_house.glb", 1.0, 0.0, 0.0, Color(1, 1, 1), false],
]
var prints: Array = []
var toon: Shader
var puff_mesh: SphereMesh
var print_mesh: SphereMesh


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
	env.ambient_light_energy = 0.36
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.position = Vector3(-7, 10, -5)
	sun.look_at(Vector3.ZERO, Vector3.UP)
	sun.light_color = Color(1.0, 0.97, 0.93)
	sun.light_energy = 1.0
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
	# cartoon shading for characters: clean light and shadow bands plus a rim of light
	toon = Shader.new()
	toon.code = """shader_type spatial;
render_mode specular_disabled;
uniform vec3 tint = vec3(1.0);
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform bool use_tex = false;
void fragment() {
	vec3 c = (use_tex ? texture(tex, UV).rgb * 1.25 : COLOR.rgb) * tint;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	// the sun is behind the rats as they come toward the camera, so their fronts get a soft fill of their own
	EMISSION = c * (0.34 + 0.2 * ndv + rim * 0.12);
}
void light() {
	float nl = dot(NORMAL, LIGHT);
	float band = smoothstep(-0.35, 0.75, nl);
	DIFFUSE_LIGHT += vec3(0.36, 0.345, 0.32) * band * mix(0.4, 1.0, ATTENUATION);
}
"""
	puff_mesh = SphereMesh.new()
	puff_mesh.radius = 0.03
	puff_mesh.height = 0.06
	puff_mesh.radial_segments = 8
	puff_mesh.rings = 4
	print_mesh = SphereMesh.new()
	print_mesh.radius = 0.03
	print_mesh.height = 0.06
	print_mesh.radial_segments = 10
	print_mesh.rings = 4
	# towers on the first build spots, each kind once or twice
	var plan: Array = [0, 1, 4, 3, 2, 0, 3, 1, 2]
	for i in plan.size():
		var td: Array = TOWERS[plan[i]]
		if not ResourceLoader.exists(td[0]):
			continue
		var sp: Vector2 = G.K_SPOTS[i]
		towers.append(_make_tower(td, Vector3(sp.x * s, 0.0, sp.y * s * zs)))
	if ResourceLoader.exists("res://assets/kitchen/m/tw_pop.glb"):
		var kc := Vector2(1160.0, 985.0) / 1920.0 * 1672.0
		towers.append(_make_tower(["res://assets/kitchen/m/tw_pop.glb", 1.0, 0.0, 0.0, Color(1, 1, 1), false], Vector3(kc.x * s, 0.0, kc.y * s * zs)))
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


func skin(inst: Node3D, shade: float = 1.0) -> ShaderMaterial:
	var vm := ShaderMaterial.new()
	vm.shader = toon
	vm.set_shader_parameter("tint", Vector3(shade, shade, shade))
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m0 = mi.mesh.surface_get_material(0) if mi.mesh != null and mi.mesh.get_surface_count() > 0 else null
		if m0 is BaseMaterial3D and m0.albedo_texture != null:
			vm.set_shader_parameter("tex", m0.albedo_texture)
			vm.set_shader_parameter("use_tex", true)
		mi.material_override = vm
	return vm


func _make_tower(td: Array, at: Vector3) -> Dictionary:
	var tilt := Node3D.new()
	add_child(tilt)
	tilt.position = at
	tilt.rotation.x = -deg_to_rad(lean * 0.6)
	var root := Node3D.new()
	tilt.add_child(root)
	var inst: Node3D = load(td[0]).instantiate()
	root.add_child(inst)
	inst.scale = Vector3.ONE * td[1]
	skin(inst)
	return {"tilt": tilt, "root": root, "inst": inst, "td": td, "yaw": PI * 0.75, "cd": randf() * 1.0, "kick": 0.0}


func make_rat(kind: int = -1, d0: float = 0.0) -> Dictionary:
	# characters lean back from the camera so their front and sides show, not just the top of the head
	var tilt := Node3D.new()
	add_child(tilt)
	tilt.rotation.x = -deg_to_rad(lean)
	var root := Node3D.new()
	tilt.add_child(root)
	var legs: Array = []
	var tail: Node3D = null
	var anim: AnimationPlayer = null
	var sz: float = 1.0
	var alen: float = 1.0
	var kd: Array = KINDS[0]
	if spawn_i % 5 == 2 and ResourceLoader.exists(KINDS[1][0]):
		kd = KINDS[1]
	elif spawn_i % 5 == 4 and ResourceLoader.exists(KINDS[2][0]):
		kd = KINDS[2]
	if kind >= 0 and ResourceLoader.exists(KINDS[kind][0]):
		kd = KINDS[kind]
	if ResourceLoader.exists(kd[0]):
		var inst: Node3D = load(kd[0]).instantiate()
		root.add_child(inst)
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
		var vm := ShaderMaterial.new()
		vm.shader = toon
		var shade: float = randf_range(0.82, 1.12)
		vm.set_shader_parameter("tint", Vector3(shade * randf_range(0.96, 1.05), shade, shade * randf_range(0.94, 1.04)))
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var m0 = mi.mesh.surface_get_material(0) if mi.mesh != null and mi.mesh.get_surface_count() > 0 else null
			if m0 is BaseMaterial3D and m0.albedo_texture != null:
				vm.set_shader_parameter("tex", m0.albedo_texture)
				vm.set_shader_parameter("use_tex", true)
			mi.material_override = vm
		sz = 1.0 if kind >= 0 else randf_range(0.88, 1.14)
		# the model faces +Z and stands off-centre; turn it to face -Z over its own feet
		inst.rotation.y = PI
		inst.scale = Vector3.ONE * kd[1] * sz
		inst.position = Vector3(kd[3] * kd[1] * sz, 0.0, 0.0)
		if anim != null:
			alen = anim.current_animation_length
			anim.seek(randf() * alen, true)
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
	return {"root": root, "tilt": tilt, "legs": legs, "tail": tail, "anim": anim, "d": d0, "lane": 0 if kind >= 0 else spawn_i % lanes.size(), "lat": randf_range(-0.2, 0.2), "yaw": 0.0, "spd": kd[4] * randf_range(0.85, 1.15), "stride": kd[2] * kd[1] * sz, "rad": kd[5] * sz, "sz": sz, "alen": alen, "lastph": 0.0}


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
	if frame == 2:
		# parade: every character at once, fastest in front, each with its own walk
		var order: Array = [2, 0, 3, 5, 6, 1, 4]
		for i in order.size():
			rats.append(make_rat(order[i], 7.6 - i * 1.05))
			spawn_i += 1
	var lead: Variant = null
	for r in rats:
		# keep a body's distance: slow down behind whoever is just ahead, on this road or one merging in
		var room: float = 1.0
		if r.has("pos"):
			for o in rats:
				if o == r or not o.has("pos"):
					continue
				var gap: Vector3 = o["pos"] - r["pos"]
				var gl: float = gap.length()
				var need: float = r["rad"] + o["rad"]
				if gl < need * 1.6 and gap.dot(r["dir"]) > 0.0:
					room = minf(room, clampf((gl - need * 0.85) / (need * 0.75), 0.0, 1.0))
		r["cur"] = lerpf(r.get("cur", r["spd"]), r["spd"] * room, minf(1.0, dt * 6.0))
		r["d"] += r["cur"] * dt
		var p: Vector3 = at(r["lane"], r["d"])
		var q: Vector3 = at(r["lane"], r["d"] + 0.25)
		var dir: Vector3 = q - p
		if dir.length() > 0.001:
			dir = dir.normalized()
			# never a flat profile: sideways walkers turn their face and chest part-way to the camera
			var fd: Vector3 = (dir + Vector3(0, 0, 0.2) * absf(dir.x)).normalized()
			r["yaw"] = lerp_angle(r["yaw"], atan2(-fd.x, -fd.z), minf(1.0, dt * 7.0))
		var side: Vector3 = Vector3(-dir.z, 0, dir.x)
		r["dir"] = dir
		r["pos"] = p + side * r["lat"]
		var ph: float = r["d"] / 0.36 * TAU
		r["tilt"].position = p + side * r["lat"]
		r["root"].rotation.y = r["yaw"]
		if r["anim"] != null:
			# one drawn cycle is two steps; play it at the pace the feet actually cover ground
			# short legs would need a frantic cadence to cover the ground; cap it and accept a little glide
			r["anim"].speed_scale = minf(1.6, r["cur"] / r["stride"] * r["alen"])
			# each footfall kicks up flour and leaves a print
			var ap: float = r["anim"].current_animation_position / r["alen"]
			for step in [[0.15, -1.0], [0.65, 1.0]]:
				if (r["lastph"] < step[0] and ap >= step[0]):
					_footfall(r["tilt"].position + side * step[1] * 0.055 + dir * 0.05, r["yaw"])
			r["lastph"] = ap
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
	if rats.size() > 0:
		var mid := Vector3.ZERO
		for r in rats:
			mid += r["tilt"].position
		mid /= float(rats.size())
		var spread: float = 0.0
		for r in rats:
			spread = maxf(spread, mid.distance_to(r["tilt"].position))
		csize = lerpf(csize, clampf(spread * 1.25 + 1.6, 3.4, 7.5), minf(1.0, dt * 1.5))
		tgt = tgt.lerp(mid, minf(1.0, dt * 2.0))
	# towers turn to the nearest rat in range and fire
	for t in towers:
		var td: Array = t["td"]
		t["kick"] = maxf(0.0, t["kick"] - dt * 5.0)
		t["inst"].scale = Vector3(1.0 + t["kick"] * 0.06, 1.0 - t["kick"] * 0.08, 1.0 + t["kick"] * 0.06) * td[1]
		var best: Variant = null
		if td[2] > 0.0:
			for r in rats:
				var dd: float = t["tilt"].position.distance_to(r["tilt"].position)
				if dd < td[2] and (best == null or dd < t["tilt"].position.distance_to(best["tilt"].position)):
					best = r
		if best != null:
			var to: Vector3 = best["tilt"].position - t["tilt"].position
			if td[5]:
				t["yaw"] = lerp_angle(t["yaw"], atan2(-to.x, -to.z), minf(1.0, dt * 6.0))
			t["cd"] -= dt
			if t["cd"] <= 0.0:
				t["cd"] = td[3]
				t["kick"] = 1.0
				_shoot(t, best)
		t["root"].rotation.y = t["yaw"]
	for i in range(shots.size() - 1, -1, -1):
		var sh: Dictionary = shots[i]
		sh["t"] += dt / sh["life"]
		if sh["t"] >= 1.0:
			_footfall(sh["to"], 0.0)
			sh["n"].queue_free()
			shots.remove_at(i)
			continue
		var pp: Vector3 = sh["from"].lerp(sh["to"], sh["t"])
		pp.y += sin(sh["t"] * PI) * sh["arc"]
		sh["n"].position = pp
	for i in range(puffs.size() - 1, -1, -1):
		var pf: Dictionary = puffs[i]
		pf["t"] += dt
		var u: float = pf["t"] / pf["life"]
		if u >= 1.0:
			pf["n"].queue_free()
			puffs.remove_at(i)
			continue
		pf["n"].position += pf["v"] * dt
		pf["v"] *= 1.0 - minf(1.0, dt * 3.0)
		pf["n"].scale = Vector3.ONE * (0.8 + u * 2.6)
		pf["m"].albedo_color = Color(1.0, 0.97, 0.9, 0.75 * (1.0 - u))
	for i in range(prints.size() - 1, -1, -1):
		var pr: Dictionary = prints[i]
		pr["t"] += dt
		if pr["t"] >= 6.0:
			pr["n"].queue_free()
			prints.remove_at(i)
			continue
		pr["m"].albedo_color = Color(0.5, 0.37, 0.27, 0.55 * (1.0 - pr["t"] / 6.0))
	_place_cam()
	if frame % 150 == 0:
		print("WALK3D f=%d rats=%d lead_d=%.1f" % [frame, rats.size(), lead["d"] if lead != null else 0.0])


func _footfall(at: Vector3, yaw: float) -> void:
	for i in 6:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(1.0, 0.97, 0.9, 0.75)
		var n := MeshInstance3D.new()
		n.mesh = puff_mesh
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.position = at + Vector3(randf_range(-0.03, 0.03), 0.02, randf_range(-0.03, 0.03))
		add_child(n)
		puffs.append({"n": n, "m": m, "t": 0.0, "life": randf_range(0.5, 0.9), "v": Vector3(randf_range(-0.22, 0.22), randf_range(0.15, 0.38), randf_range(-0.22, 0.22))})
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.albedo_color = Color(0.5, 0.37, 0.27, 0.55)
	var pn := MeshInstance3D.new()
	pn.mesh = print_mesh
	pn.material_override = pm
	pn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pn.position = Vector3(at.x, 0.004, at.z)
	pn.rotation = Vector3(0.0, yaw, 0.0)
	pn.scale = Vector3(1.15, 0.04, 1.9)
	add_child(pn)
	prints.append({"n": pn, "m": pm, "t": 0.0})


func _shoot(t: Dictionary, target: Dictionary) -> void:
	var td: Array = t["td"]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = td[4]
	var n := MeshInstance3D.new()
	n.mesh = puff_mesh
	n.material_override = m
	n.scale = Vector3.ONE * (2.4 if td[3] > 1.0 else 1.3)
	add_child(n)
	var from: Vector3 = t["tilt"].position + Vector3(0, 0.75 * td[1], 0)
	var to: Vector3 = target["tilt"].position + Vector3(0, 0.2, 0)
	shots.append({"n": n, "from": from, "to": to, "t": 0.0, "life": clampf(from.distance_to(to) / 6.0, 0.12, 0.6), "arc": 0.9 if td[0].ends_with("tw_meat.glb") else 0.05})
