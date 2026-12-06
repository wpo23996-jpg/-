extends Node3D
# 灶台乱斗 第1关「前厅入门竞技场」: the painted arena from the asset pack is the floor, rats follow its road
# from the skull gate to the golden gate, the chef runs freely and swings the pan, turrets are built beside the road.
const A: String = "res://assets/zt/"
const W: float = 32.0
const PITCH: float = 50.0
# road centre line traced on the 1376x768 map picture
const PATH_PX: Array = [[150, 420], [240, 420], [262, 465], [265, 545], [300, 582], [350, 585], [385, 555], [390, 470], [390, 372], [410, 330], [470, 315],
	[530, 330], [555, 380], [556, 470], [575, 510], [640, 526], [700, 515], [735, 470], [740, 370], [760, 302], [820, 275], [960, 275], [1010, 300],
	[1035, 350], [1050, 400], [1100, 420], [1200, 420], [1235, 420]]
const CRATES_PX: Array = [[470, 440], [640, 400], [900, 380]]
# per level: cost (build or upgrade), damage, seconds between shots, range, speed left to a slowed rat
const STATS: Dictionary = {
	"chili": [[70, 24.0, 0.42, 4.6, 1.0], [65, 38.0, 0.36, 5.2, 1.0], [95, 58.0, 0.3, 5.9, 1.0]],
	"honey": [[80, 14.0, 0.75, 5.0, 0.5], [70, 22.0, 0.65, 5.5, 0.42], [105, 34.0, 0.55, 6.2, 0.35]]}
const NAMES: Dictionary = {"chili": "辣椒喷射器", "honey": "蜂蜜罐"}
const TOWER_H: Array = [1.1, 1.28, 1.5]
const DEMO_STEPS: Array = [["build", "chili", 325, 430], ["build", "honey", 648, 455], ["up", 0], ["build", "chili", 880, 335], ["up", 1], ["up", 0], ["up", 2]]
const CHEF_H: float = 1.7
const RAT_H: float = 0.85
const RAT_SPEED: float = 0.75
const CHEF_SPEED: float = 1.9
const WAVES: int = 6

var D: float = 0.0
var cam: Camera3D
var path: Array = []
var cum: Array = []
var total: float = 0.0
var rats: Array = []
var towers: Array = []
var shots: Array = []
var crates: Array = []
var chef: Dictionary = {}
var gold: int = 150
var lives: int = 20
var wave: int = 0
var to_spawn: int = 0
var spawn_t: float = 2.0
var gap_t: float = 3.0
var over: bool = false
var demo: bool = false
var clock: float = 0.0
var log_t: float = 0.0
var ui: Control
var menu: Control = null
var menu_tower = null
var menu_sel: String = ""
var menu_opts: Dictionary = {}
var menu_pos: Vector3 = Vector3.ZERO
var mark: MeshInstance3D
var range_disc: MeshInstance3D
var glow_tex: GradientTexture2D
var tip_t: float = 0.0
var touch_from: Dictionary = {}
var joy_live: bool = false
var demo_i: int = 0
var demo_wait: float = 0.0
var demo_stage: int = 0
var joy_id: int = -1
var joy_from: Vector2 = Vector2.ZERO
var joy: Vector2 = Vector2.ZERO
var want_attack: bool = false
var font: Font
var info: Label
var gold_lab: Label
var life_fill: Panel
var tip: Label
var banner: Label
var again: Button
var joy_base: Panel
var joy_knob: Panel


func px(p: Array) -> Vector3:
	return Vector3((float(p[0]) / 1376.0 - 0.5) * W, 0.0, (float(p[1]) / 768.0 - 0.5) * D)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--demo":
			demo = true
	D = 18.0 / sin(deg_to_rad(PITCH))
	get_viewport().msaa_3d = Viewport.MSAA_4X
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	glow_tex = GradientTexture2D.new()
	glow_tex.gradient = gr
	glow_tex.fill = GradientTexture2D.FILL_RADIAL
	glow_tex.fill_from = Vector2(0.5, 0.5)
	glow_tex.fill_to = Vector2(1.0, 0.5)
	glow_tex.width = 64
	glow_tex.height = 64
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.13, 0.08, 0.06)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1.0, 0.96, 0.9)
	e.ambient_light_energy = 0.95
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, -28.0, 0.0)
	sun.light_energy = 1.1
	add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(W, D)
	floor_mesh.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_texture = load(A + "map01.jpg")
	floor_mesh.material_override = fm
	add_child(floor_mesh)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 18.0
	cam.near = 0.5
	cam.far = 120.0
	add_child(cam)
	var pr: float = deg_to_rad(PITCH)
	cam.position = Vector3(0.0, 40.0 * sin(pr), 40.0 * cos(pr))
	cam.rotation = Vector3(-pr, 0.0, 0.0)
	cam.current = true
	for p in PATH_PX:
		path.append(px(p))
	cum.append(0.0)
	for i in range(1, path.size()):
		total += path[i].distance_to(path[i - 1])
		cum.append(total)
	for c in CRATES_PX:
		var holder := Node3D.new()
		add_child(holder)
		holder.position = px(c)
		var m: Node3D = load(A + "crate.glb").instantiate()
		holder.add_child(m)
		m.scale = Vector3.ONE * 0.95
		m.position.y = 0.02
		m.rotation.y = randf() * 0.6
		crates.append({"node": holder, "pos": holder.position, "hp": 2})
	mark = _disc(0.75, Color(1.0, 0.9, 0.3, 0.4))
	range_disc = _disc(1.0, Color(1.0, 1.0, 1.0, 0.16))
	_make_chef()
	_build_hud()
	_refresh()


func _shadow(parent: Node3D, r: float) -> void:
	var s := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = 0.02
	s.mesh = cm
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = Color(0.0, 0.0, 0.0, 0.3)
	s.material_override = sm
	s.position.y = 0.03
	parent.add_child(s)


func _matte(n: Node) -> void:
	# the turret models carry metal and normal maps that turn them black without reflections; light them as plain painted surfaces
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n
		for i in mi.mesh.get_surface_count():
			var mat: Material = mi.mesh.surface_get_material(i)
			if mat is BaseMaterial3D:
				var m2: BaseMaterial3D = mat.duplicate()
				m2.metallic = 0.0
				m2.metallic_texture = null
				m2.roughness = 0.85
				m2.roughness_texture = null
				m2.normal_enabled = false
				m2.ao_enabled = false
				mi.set_surface_override_material(i, m2)
	for c in n.get_children():
		_matte(c)


func _anims(inst: Node3D) -> AnimationPlayer:
	var anim: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	if anim != null:
		for an in anim.get_animation_list():
			anim.get_animation(an).loop_mode = Animation.LOOP_LINEAR if (an == "walk" or an == "idle") else Animation.LOOP_NONE
	return anim


func _make_chef() -> void:
	var holder := Node3D.new()
	add_child(holder)
	_shadow(holder, 0.42)
	var turn := Node3D.new()
	holder.add_child(turn)
	var inst: Node3D = load(A + "chef.glb").instantiate()
	turn.add_child(inst)
	var sc: float = CHEF_H / 1.7
	inst.scale = Vector3.ONE * sc
	var anim: AnimationPlayer = _anims(inst)
	var wl: float = 0.767
	if anim != null and anim.has_animation("walk"):
		wl = anim.get_animation("walk").length
	holder.position = px([1080, 520])
	chef = {"node": holder, "turn": turn, "anim": anim, "pos": holder.position, "state": "idle", "t": 0.0, "hit": false, "nat": 0.791 * sc / wl, "yaw": 0.0}
	if anim != null:
		anim.play("idle")


func _spawn_rat() -> void:
	var holder := Node3D.new()
	add_child(holder)
	_shadow(holder, 0.25)
	var turn := Node3D.new()
	holder.add_child(turn)
	var inst: Node3D = load(A + "rat.glb").instantiate()
	turn.add_child(inst)
	var sz: float = randf_range(0.93, 1.08)
	var sc: float = RAT_H / 1.7 * sz
	inst.scale = Vector3.ONE * sc
	var anim: AnimationPlayer = _anims(inst)
	var wl: float = 0.767
	if anim != null and anim.has_animation("walk"):
		wl = anim.get_animation("walk").length
		anim.play("walk")
		anim.seek(randf() * wl, true)
	var bar := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.7, 0.1)
	bar.mesh = qm
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bm.billboard_keep_scale = true
	bm.no_depth_test = true
	bm.albedo_color = Color(0.95, 0.25, 0.2)
	bar.material_override = bm
	bar.position.y = RAT_H * sz + 0.28
	bar.visible = false
	holder.add_child(bar)
	var hp: float = 80.0 * (1.0 + 0.18 * float(wave - 1))
	holder.position = path[0]
	rats.append({"node": holder, "turn": turn, "inst": inst, "anim": anim, "d": 0.0, "hp": hp, "max": hp, "slow": 0.0, "bar": bar, "dead": false, "t": 0.0,
		"nat": 0.832 * sc / wl, "slowf": 0.5, "pos": path[0], "side": randf_range(-0.28, 0.28), "sc": sc})


func _along(d: float) -> Array:
	var i: int = 1
	while i < path.size() - 1 and cum[i] < d:
		i += 1
	var a: Vector3 = path[i - 1]
	var b: Vector3 = path[i]
	var f: float = clampf((d - cum[i - 1]) / maxf(cum[i] - cum[i - 1], 0.001), 0.0, 1.0)
	return [a.lerp(b, f), (b - a).normalized()]


func _path_dist(p: Vector3) -> float:
	var best: float = 999.0
	for i in range(1, path.size()):
		var a: Vector3 = path[i - 1]
		var ab: Vector3 = path[i] - a
		var f: float = clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * f))
	return best


func _can_build(p: Vector3) -> bool:
	if absf(p.x) > 12.6 or absf(p.z) > D * 0.36:
		return false
	if _path_dist(p) < 1.15:
		return false
	for t in towers:
		if t["pos"].distance_to(p) < 1.8:
			return false
	for c in crates:
		if c["pos"].distance_to(p) < 1.1:
			return false
	return true


func _disc(r: float, col: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = 0.02
	cm.radial_segments = 48
	m.mesh = cm
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = col
	m.material_override = sm
	m.position.y = 0.05
	m.visible = false
	add_child(m)
	return m


func _build(kind: String, p: Vector3) -> bool:
	var cost: int = int(STATS[kind][0][0])
	if gold < cost or not _can_build(p):
		return false
	gold -= cost
	var holder := Node3D.new()
	add_child(holder)
	holder.position = p
	_shadow(holder, 0.72)
	var base: Node3D = load(A + "base.glb").instantiate()
	holder.add_child(base)
	_matte(base)
	base.scale = Vector3.ONE * 1.25
	base.position.y = 0.121 * 1.25
	var top := Node3D.new()
	holder.add_child(top)
	top.position.y = 0.25
	var t: Dictionary = {"kind": kind, "lv": 1, "spent": cost, "node": holder, "top": top, "model": null, "pos": p, "cd": 0.3, "kick": 0.0}
	towers.append(t)
	_set_model(t)
	_burst(p + Vector3(0, 0.3, 0), Color(1.0, 0.9, 0.6), 14, 3.0)
	_refresh()
	return true


func _set_model(t: Dictionary) -> void:
	if t["model"] != null:
		t["model"].queue_free()
	var m: Node3D = load(A + String(t["kind"]) + ("_b" if int(t["lv"]) == 3 else "_a") + ".glb").instantiate()
	t["top"].add_child(m)
	m.scale = Vector3.ONE * float(TOWER_H[int(t["lv"]) - 1])
	t["model"] = m
	var top: Node3D = t["top"]
	top.scale = Vector3.ONE * 0.3
	var tw := create_tween()
	tw.tween_property(top, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _upgrade(t: Dictionary) -> bool:
	if int(t["lv"]) >= 3:
		return false
	var cost: int = int(STATS[t["kind"]][int(t["lv"])][0])
	if gold < cost:
		return false
	gold -= cost
	t["spent"] += cost
	t["lv"] += 1
	_set_model(t)
	_ring(t["pos"], Color(0.5, 1.0, 0.4), 2.2)
	_burst(t["pos"] + Vector3(0, 0.8, 0), Color(0.6, 1.0, 0.5), 18, 3.5)
	_refresh()
	return true


func _sell(t: Dictionary) -> void:
	gold += int(float(t["spent"]) * 0.6)
	_burst(t["pos"] + Vector3(0, 0.5, 0), Color(1.0, 0.85, 0.3), 16, 3.0)
	t["node"].queue_free()
	towers.erase(t)
	_refresh()


func _fx_mat(col: Color, add: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


func _flash(p: Vector3, col: Color, size: float, life: float) -> void:
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	q.mesh = qm
	var m: StandardMaterial3D = _fx_mat(col, true)
	m.albedo_texture = glow_tex
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.no_depth_test = true
	q.material_override = m
	add_child(q)
	q.position = p
	q.scale = Vector3.ONE * 0.5
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(q, "scale", Vector3.ONE * 1.25, life)
	tw.tween_property(m, "albedo_color:a", 0.0, life)
	tw.chain().tween_callback(q.queue_free)


func _burst(p: Vector3, col: Color, n: int, speed: float) -> void:
	var ps := CPUParticles3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.14
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = _fx_mat(col, false)
	ps.mesh = sm
	ps.amount = n
	ps.lifetime = 0.4
	ps.one_shot = true
	ps.explosiveness = 1.0
	ps.direction = Vector3(0, 1, 0)
	ps.spread = 75.0
	ps.initial_velocity_min = speed * 0.5
	ps.initial_velocity_max = speed
	ps.gravity = Vector3(0, -11.0, 0)
	ps.scale_amount_min = 0.5
	ps.scale_amount_max = 1.2
	add_child(ps)
	ps.position = p
	ps.emitting = true
	var tw := create_tween()
	tw.tween_interval(0.9)
	tw.tween_callback(ps.queue_free)


func _ring(p: Vector3, col: Color, r: float) -> void:
	var q := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.82
	tm.outer_radius = 1.0
	tm.rings = 40
	tm.ring_segments = 6
	q.mesh = tm
	var m: StandardMaterial3D = _fx_mat(col, false)
	q.material_override = m
	add_child(q)
	q.position = Vector3(p.x, 0.08, p.z)
	q.scale = Vector3(0.3, 0.1, 0.3)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(q, "scale", Vector3(r, 0.1, r), 0.35).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.35)
	tw.chain().tween_callback(q.queue_free)


func _number(p: Vector3, v: float, col: Color, big: bool) -> void:
	var l := Label3D.new()
	l.text = str(int(v))
	l.font = font
	l.font_size = 72 if big else 48
	l.pixel_size = 0.008
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.modulate = col
	l.outline_size = 16
	l.outline_modulate = Color(0.15, 0.06, 0.04)
	add_child(l)
	l.position = p + Vector3(randf_range(-0.2, 0.2), 1.0, 0.0)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y + 0.9, 0.55).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.55).set_ease(Tween.EASE_IN)
	tw.tween_property(l, "outline_modulate:a", 0.0, 0.55).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(l.queue_free)


func _damage(r: Dictionary, dmg: float, slowf: float, col: Color = Color(1.0, 0.95, 0.8), big: bool = false) -> void:
	if r["dead"]:
		return
	r["hp"] -= dmg
	if slowf < 1.0:
		r["slow"] = 1.5
		r["slowf"] = slowf
	r["bar"].visible = true
	r["bar"].scale.x = clampf(r["hp"] / r["max"], 0.02, 1.0)
	_number(r["pos"], dmg, col, big)
	var inst: Node3D = r["inst"]
	var tw := create_tween()
	tw.tween_property(inst, "scale", Vector3.ONE * r["sc"] * 1.2, 0.05)
	tw.tween_property(inst, "scale", Vector3.ONE * r["sc"], 0.1)
	if r["hp"] <= 0.0:
		r["dead"] = true
		r["t"] = 0.0
		r["bar"].visible = false
		gold += 14
		_burst(r["pos"] + Vector3(0, 0.4, 0), Color(1.0, 0.85, 0.3), 8, 3.0)
		if r["anim"] != null and r["anim"].has_animation("die"):
			r["anim"].speed_scale = 1.0
			r["anim"].play("die", 0.1)
		_refresh()


func _fire(t: Dictionary, r: Dictionary) -> void:
	var st: Array = STATS[t["kind"]][int(t["lv"]) - 1]
	var h: float = float(TOWER_H[int(t["lv"]) - 1])
	var dv: Vector3 = r["pos"] - t["pos"]
	dv.y = 0.0
	var dir: Vector3 = dv.normalized()
	var muzzle: Vector3 = t["pos"] + Vector3(0.0, 0.25 + h * 0.62, 0.0) + dir * h * 0.6
	var chili: bool = t["kind"] == "chili"
	var s := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.1 if chili else 0.17
	sm.height = sm.radius * 2.0
	s.mesh = sm
	s.material_override = _fx_mat(Color(1.0, 0.5, 0.12) if chili else Color(1.0, 0.78, 0.12), false)
	add_child(s)
	s.position = muzzle
	if chili:
		s.scale = Vector3(0.8, 0.8, 3.2)
	shots.append({"node": s, "kind": t["kind"], "target": r, "dmg": float(st[1]), "slowf": float(st[4]), "from": muzzle, "u": 0.0, "dur": maxf(dv.length() / 9.0, 0.25)})
	_flash(muzzle, Color(1.0, 0.62, 0.2) if chili else Color(1.0, 0.85, 0.3), 1.1 if chili else 0.8, 0.12)
	t["kick"] = 1.0


func _process(dt: float) -> void:
	clock += dt
	if not over:
		_waves(dt)
	_rats(dt)
	_towers(dt)
	_shots(dt)
	_chef(dt)
	if tip_t > 0.0:
		tip_t -= dt
		if tip_t <= 0.0:
			tip.visible = false
	if demo:
		_demo(dt)
		log_t -= dt
		if log_t <= 0.0:
			log_t = 5.0
			print("ZTGAME t=", int(clock), " wave=", wave, " rats=", rats.size(), " gold=", gold, " lives=", lives, " towers=", towers.size())


func _waves(dt: float) -> void:
	if to_spawn > 0:
		spawn_t -= dt
		if spawn_t <= 0.0:
			spawn_t = 1.5
			to_spawn -= 1
			_spawn_rat()
	elif rats.is_empty():
		if wave >= WAVES:
			_finish(true)
			return
		gap_t -= dt
		if gap_t <= 0.0:
			gap_t = 4.0
			wave += 1
			to_spawn = 5 + wave * 2
			spawn_t = 0.2
			_refresh()


func _rats(dt: float) -> void:
	for r in rats.duplicate():
		if r["dead"]:
			r["t"] += dt
			if r["t"] > 2.2:
				r["node"].queue_free()
				rats.erase(r)
			continue
		var sp: float = RAT_SPEED
		if r["slow"] > 0.0:
			r["slow"] -= dt
			sp *= float(r["slowf"])
		r["d"] += sp * dt
		if r["d"] >= total:
			lives -= 1
			r["node"].queue_free()
			rats.erase(r)
			_refresh()
			if lives <= 0 and not over:
				_finish(false)
			continue
		var pd: Array = _along(r["d"])
		var dir: Vector3 = pd[1]
		var pos: Vector3 = pd[0] + Vector3(dir.z, 0.0, -dir.x) * r["side"]
		r["pos"] = pos
		r["node"].position = pos
		var turn: Node3D = r["turn"]
		turn.rotation.y = lerp_angle(turn.rotation.y, atan2(dir.x, dir.z), minf(1.0, dt * 6.0))
		if r["anim"] != null:
			r["anim"].speed_scale = clampf(sp / r["nat"], 0.3, 1.8)


func _towers(dt: float) -> void:
	for t in towers:
		t["cd"] -= dt
		t["kick"] = maxf(0.0, t["kick"] - dt * 6.0)
		var m: Node3D = t["model"]
		# recoil: the gun slides back along its own barrel (the models face -Z) and eases forward again
		m.position.z = 0.16 * t["kick"] * t["kick"]
		var st: Array = STATS[t["kind"]][int(t["lv"]) - 1]
		var best = null
		for r in rats:
			if not r["dead"] and r["pos"].distance_to(t["pos"]) < float(st[3]) and (best == null or r["d"] > best["d"]):
				best = r
		if best == null:
			continue
		var dv: Vector3 = best["pos"] - t["pos"]
		var top: Node3D = t["top"]
		top.rotation.y = lerp_angle(top.rotation.y, atan2(-dv.x, -dv.z), minf(1.0, dt * 9.0))
		if t["cd"] <= 0.0:
			t["cd"] = float(st[2])
			_fire(t, best)


func _shots(dt: float) -> void:
	for s in shots.duplicate():
		var r: Dictionary = s["target"]
		var node: MeshInstance3D = s["node"]
		if not is_instance_valid(r["node"]):
			node.queue_free()
			shots.erase(s)
			continue
		var goal: Vector3 = r["pos"] + Vector3(0.0, 0.4, 0.0)
		var hit: bool = false
		if s["kind"] == "chili":
			var step: float = 26.0 * dt
			if node.position.distance_to(goal) <= step:
				hit = true
			else:
				node.look_at(goal, Vector3.UP)
				node.position = node.position.move_toward(goal, step)
		else:
			s["u"] += dt / s["dur"]
			var u: float = minf(s["u"], 1.0)
			node.position = s["from"].lerp(goal, u) + Vector3(0.0, sin(u * PI) * 1.7, 0.0)
			hit = u >= 1.0
		if hit:
			if s["kind"] == "chili":
				_flash(goal, Color(1.0, 0.5, 0.15), 1.0, 0.14)
				_burst(goal, Color(1.0, 0.6, 0.15), 6, 3.2)
				_damage(r, s["dmg"], 1.0, Color(1.0, 0.75, 0.35))
			else:
				_ring(goal, Color(1.0, 0.8, 0.15), 1.3)
				_burst(goal, Color(1.0, 0.82, 0.2), 9, 2.6)
				_damage(r, s["dmg"], s["slowf"], Color(1.0, 0.9, 0.3))
			node.queue_free()
			shots.erase(s)


func _chef(dt: float) -> void:
	var anim: AnimationPlayer = chef["anim"]
	var turn: Node3D = chef["turn"]
	if chef["state"] == "attack":
		chef["t"] += dt
		if chef["t"] > 0.42 and not chef["hit"]:
			chef["hit"] = true
			var fw := Vector3(sin(chef["yaw"]), 0.0, cos(chef["yaw"]))
			var shake: bool = false
			_ring(chef["pos"] + fw * 1.0, Color(1.0, 0.75, 0.3), 1.5)
			for r in rats:
				var dv: Vector3 = r["pos"] - chef["pos"]
				if not r["dead"] and dv.length() < 1.9 and (dv.length() < 0.8 or dv.normalized().dot(fw) > 0.1):
					_damage(r, 34.0, 1.0, Color(1.0, 0.55, 0.2), true)
					_flash(r["pos"] + Vector3(0, 0.5, 0), Color(1.0, 0.7, 0.3), 1.6, 0.16)
					_burst(r["pos"] + Vector3(0, 0.5, 0), Color(1.0, 0.8, 0.4), 8, 4.0)
					shake = true
			for c in crates.duplicate():
				if c["pos"].distance_to(chef["pos"]) < 1.9:
					c["hp"] -= 1
					shake = true
					_burst(c["pos"] + Vector3(0, 0.6, 0), Color(0.8, 0.55, 0.3), 10, 3.5)
					var cn: Node3D = c["node"]
					var tw := create_tween()
					tw.tween_property(cn, "rotation:z", 0.25, 0.06)
					tw.tween_property(cn, "rotation:z", -0.2, 0.08)
					tw.tween_property(cn, "rotation:z", 0.0, 0.08)
					if c["hp"] <= 0:
						gold += 30
						crates.erase(c)
						var tw2 := create_tween()
						tw2.tween_interval(0.2)
						tw2.tween_property(cn, "scale", Vector3.ONE * 0.05, 0.2)
						tw2.tween_callback(cn.queue_free)
						_refresh()
			if shake:
				var sk := create_tween()
				sk.tween_property(cam, "h_offset", 0.12, 0.04)
				sk.tween_property(cam, "h_offset", -0.08, 0.05)
				sk.tween_property(cam, "h_offset", 0.0, 0.06)
		if chef["t"] > 0.85:
			chef["state"] = "idle"
			if anim != null:
				anim.speed_scale = 1.0
				anim.play("idle", 0.15)
		return
	if want_attack:
		want_attack = false
		chef["state"] = "attack"
		chef["t"] = 0.0
		chef["hit"] = false
		if anim != null and anim.has_animation("attack"):
			anim.speed_scale = 1.0
			anim.play("attack", 0.08)
			anim.seek(0.0, true)
		return
	var mv := Vector3(joy.x, 0.0, joy.y)
	if mv.length() > 0.15:
		var sp: float = CHEF_SPEED * minf(mv.length(), 1.0)
		var np: Vector3 = chef["pos"] + mv.normalized() * sp * dt
		np.x = clampf(np.x, -13.3, 13.3)
		np.z = clampf(np.z, -D * 0.37, D * 0.38)
		chef["pos"] = np
		chef["node"].position = np
		chef["yaw"] = lerp_angle(chef["yaw"], atan2(mv.x, mv.z), minf(1.0, dt * 10.0))
		turn.rotation.y = chef["yaw"]
		if anim != null:
			if chef["state"] != "walk":
				anim.play("walk", 0.15)
			anim.speed_scale = clampf(sp / chef["nat"], 0.5, 1.9)
		chef["state"] = "walk"
	elif chef["state"] == "walk":
		chef["state"] = "idle"
		if anim != null:
			anim.speed_scale = 1.0
			anim.play("idle", 0.2)


func _demo(dt: float) -> void:
	# the auto-player: taps a spot, picks from the wheel, confirms, upgrades as gold allows, and sends the chef at rats that get far
	demo_wait -= dt
	if demo_i < DEMO_STEPS.size() and demo_wait <= 0.0:
		var st: Array = DEMO_STEPS[demo_i]
		var cost: int = 0
		var tw = null
		var id: String = "up"
		if st[0] == "build":
			id = String(st[1])
			cost = int(STATS[st[1]][0][0])
		else:
			tw = towers[int(st[1])] if int(st[1]) < towers.size() else null
			cost = int(STATS[tw["kind"]][int(tw["lv"])][0]) if tw != null and int(tw["lv"]) < 3 else 99999
		if demo_stage == 0:
			if gold >= cost:
				if st[0] == "build":
					_open_menu(px([st[2], st[3]]), null)
				else:
					_open_menu(tw["pos"], tw)
				demo_stage = 1
				demo_wait = 0.8
		elif demo_stage == 1:
			_opt_press(id)
			demo_stage = 2
			demo_wait = 0.7
		else:
			_opt_press(id)
			_close_menu()
			demo_stage = 0
			demo_i += 1
			demo_wait = 1.0
	var goal = null
	for r in rats:
		if not r["dead"] and r["d"] > total * 0.55 and (goal == null or r["d"] > goal["d"]):
			goal = r
	var gp: Vector3 = chef["pos"]
	var reach: float = 1.35
	if goal != null:
		gp = goal["pos"]
	elif not crates.is_empty():
		gp = crates[0]["pos"]
	else:
		gp = px([1080, 520])
		if gp.distance_to(chef["pos"]) < 0.4:
			joy = Vector2.ZERO
			return
		reach = 0.0
	var dv: Vector3 = gp - chef["pos"]
	if dv.length() < reach:
		joy = Vector2.ZERO
		if chef["state"] != "attack":
			chef["yaw"] = atan2(dv.x, dv.z)
			chef["turn"].rotation.y = chef["yaw"]
			want_attack = true
	else:
		joy = Vector2(dv.x, dv.z).normalized()


func _finish(won: bool) -> void:
	over = true
	print("ZTGAME ", "WON" if won else "LOST", " clock=", int(clock), " lives=", lives, " gold=", gold, " towers=", towers.size())
	banner.text = "守住了！" if won else "奶酪被偷光了"
	banner.visible = true
	again.visible = true


func _refresh() -> void:
	if info == null:
		return
	info.text = "第 %d/%d 波" % [maxi(wave, 1), WAVES]
	gold_lab.text = str(gold)
	life_fill.size.x = 196.0 * clampf(float(lives) / 20.0, 0.0, 1.0)


func _flat(col: Color, radius: int, border: Color, bw: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.anti_aliasing_size = 1.5
	return sb


func _text(size: int, col: Color, outline: int) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.16, 0.1, 0.08))
	l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _icon(file: String, pos: Vector2, size: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(A + "ui/" + file)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = pos
	t.size = Vector2(size, size)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _corner(c: Control, right: float, bottom: float, w: float, h: float) -> void:
	c.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	c.offset_left = -right - w
	c.offset_right = -right
	c.offset_top = -bottom - h
	c.offset_bottom = -bottom


func _press_fx(b: BaseButton) -> void:
	b.pivot_offset = b.size * 0.5
	b.button_down.connect(func() -> void: b.scale = Vector2(0.92, 0.92))
	b.button_up.connect(func() -> void: b.scale = Vector2.ONE)


func _build_hud() -> void:
	# laid out after the pack's 战斗界面HUD picture; the turret cards, pan, heart and cheese are cut from it
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["PingFang SC", "Noto Sans CJK SC", "Microsoft YaHei", "sans-serif"])
	sf.font_weight = 800
	font = sf
	var slate := Color(0.23, 0.24, 0.3)
	var ink := Color(0.11, 0.11, 0.15)
	var cream := Color(0.96, 0.9, 0.72)
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	var bar := Panel.new()
	bar.add_theme_stylebox_override("panel", _flat(slate, 23, ink, 5))
	bar.position = Vector2(34, 20)
	bar.size = Vector2(250, 46)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(bar)
	life_fill = Panel.new()
	life_fill.add_theme_stylebox_override("panel", _flat(cream, 12, Color(0.8, 0.72, 0.5), 2))
	life_fill.position = Vector2(42, 10)
	life_fill.size = Vector2(196, 26)
	life_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(life_fill)
	ui.add_child(_icon("heart.png", Vector2(14, 10), 66))
	var plate := Panel.new()
	plate.add_theme_stylebox_override("panel", _flat(cream, 14, slate, 6))
	plate.position = Vector2(302, 18)
	plate.size = Vector2(176, 50)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(plate)
	info = _text(25, Color(0.3, 0.16, 0.1), 0)
	info.set_anchors_preset(Control.PRESET_FULL_RECT)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	plate.add_child(info)
	ui.add_child(_icon("cheese.png", Vector2(26, 76), 52))
	gold_lab = _text(36, Color(1.0, 0.84, 0.25), 10)
	gold_lab.position = Vector2(86, 78)
	ui.add_child(gold_lab)
	tip = _text(24, Color(1.0, 0.95, 0.6), 8)
	tip.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tip.offset_top = 84
	tip.visible = false
	ui.add_child(tip)
	var atk := TextureButton.new()
	atk.texture_normal = load(A + "ui/pan.png")
	atk.ignore_texture_size = true
	atk.stretch_mode = TextureButton.STRETCH_SCALE
	atk.focus_mode = Control.FOCUS_NONE
	_corner(atk, 8.0, 4.0, 186.0, 186.0)
	ui.add_child(atk)
	_press_fx(atk)
	atk.button_down.connect(func() -> void: want_attack = true)
	joy_base = Panel.new()
	joy_base.add_theme_stylebox_override("panel", _flat(Color(0.1, 0.1, 0.15, 0.35), 80, Color(1, 1, 1, 0.5), 4))
	joy_base.size = Vector2(160, 160)
	joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_base.visible = false
	ui.add_child(joy_base)
	joy_knob = Panel.new()
	joy_knob.add_theme_stylebox_override("panel", _flat(cream, 36, slate, 5))
	joy_knob.size = Vector2(72, 72)
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_knob.visible = false
	ui.add_child(joy_knob)
	banner = _text(84, Color(1.0, 0.86, 0.3), 18)
	banner.set_anchors_preset(Control.PRESET_FULL_RECT)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	banner.visible = false
	ui.add_child(banner)
	again = Button.new()
	again.text = "再来一次"
	again.add_theme_font_override("font", font)
	again.add_theme_font_size_override("font_size", 28)
	again.add_theme_color_override("font_color", Color(0.3, 0.16, 0.1))
	for st in ["normal", "hover", "pressed"]:
		var sb := _flat(cream if st != "pressed" else cream.darkened(0.15), 16, slate, 6)
		sb.content_margin_left = 28
		sb.content_margin_right = 28
		sb.content_margin_top = 10
		sb.content_margin_bottom = 10
		again.add_theme_stylebox_override(st, sb)
	again.focus_mode = Control.FOCUS_NONE
	again.set_anchors_preset(Control.PRESET_CENTER)
	again.grow_horizontal = Control.GROW_DIRECTION_BOTH
	again.offset_top = 90
	again.offset_bottom = 150
	again.visible = false
	again.pressed.connect(func() -> void: get_tree().reload_current_scene())
	ui.add_child(again)


func _say(msg: String) -> void:
	tip.text = msg
	tip.visible = true
	tip_t = 1.4


func _close_menu() -> void:
	if menu != null:
		var old: Control = menu
		menu = null
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(old, "scale", Vector2(0.7, 0.7), 0.1)
		tw.tween_property(old, "modulate:a", 0.0, 0.1)
		tw.chain().tween_callback(old.queue_free)
	menu_tower = null
	menu_sel = ""
	menu_opts.clear()
	mark.visible = false
	range_disc.visible = false


func _opt(id: String, tex: String, at: Vector2, price: String, ok: bool, act: Callable) -> void:
	var b := TextureButton.new()
	b.texture_normal = load(A + "ui/" + tex + ".png")
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_SCALE
	b.focus_mode = Control.FOCUS_NONE
	b.size = Vector2(78, 78)
	b.position = at - b.size * 0.5
	b.pivot_offset = b.size * 0.5
	if not ok:
		b.modulate = Color(0.55, 0.55, 0.6)
	menu.add_child(b)
	b.pressed.connect(_opt_press.bind(id))
	if price != "":
		var tag := TextureRect.new()
		tag.texture = load(A + "ui/tag.png")
		tag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tag.size = Vector2(58, 23)
		tag.position = Vector2(10, 62)
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(tag)
		var l := _text(15, Color(1.0, 0.84, 0.35) if ok else Color(1.0, 0.45, 0.4), 3)
		l.text = price
		l.size = Vector2(58, 19)
		l.position = Vector2(0, -1)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tag.add_child(l)
	menu_opts[id] = {"btn": b, "tex": tex, "ok": ok, "act": act}


func _opt_press(id: String) -> void:
	# first tap picks the option and shows what it will do, second tap on the tick confirms
	if menu == null or not menu_opts.has(id):
		return
	var o: Dictionary = menu_opts[id]
	if not o["ok"]:
		_say("奶酪不够")
		return
	var b: TextureButton = o["btn"]
	if menu_sel != id and id != "max":
		if menu_opts.has(menu_sel):
			menu_opts[menu_sel]["btn"].texture_normal = load(A + "ui/" + String(menu_opts[menu_sel]["tex"]) + ".png")
		menu_sel = id
		b.texture_normal = load(A + "ui/opt_ok.png")
		b.scale = Vector2(0.8, 0.8)
		var tw := create_tween()
		tw.tween_property(b, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var rg: float = 0.0
		if STATS.has(id):
			rg = float(STATS[id][0][3])
		elif id == "up" and menu_tower != null:
			rg = float(STATS[menu_tower["kind"]][int(menu_tower["lv"])][3])
		if rg > 0.0:
			range_disc.position = Vector3(menu_pos.x, 0.05, menu_pos.z)
			range_disc.scale = Vector3(rg, 1.0, rg)
			range_disc.visible = true
		return
	o["act"].call()


func _open_menu(world: Vector3, tower) -> void:
	_close_menu()
	menu_pos = world
	menu_tower = tower
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var c: Vector2 = cam.unproject_position(world + Vector3(0.0, 0.45 if tower != null else 0.0, 0.0))
	c.x = clampf(c.x, 110.0, vs.x - 110.0)
	c.y = clampf(c.y, 120.0, vs.y - 125.0)
	menu = Control.new()
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(menu)
	menu.position = c
	var wheel := TextureRect.new()
	wheel.texture = load(A + "ui/wheel.png")
	wheel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wheel.size = Vector2(170, 170)
	wheel.position = Vector2(-85, -85)
	wheel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(wheel)
	if tower == null:
		mark.position = Vector3(world.x, 0.05, world.z)
		mark.visible = true
		for it in [["chili", Vector2(-54, -54)], ["honey", Vector2(54, -54)]]:
			var k: String = it[0]
			var cost: int = int(STATS[k][0][0])
			_opt(k, "opt_" + k, it[1], str(cost), gold >= cost, _menu_build.bind(k))
	else:
		var lv: int = int(tower["lv"])
		range_disc.position = Vector3(world.x, 0.05, world.z)
		var rg: float = float(STATS[tower["kind"]][lv - 1][3])
		range_disc.scale = Vector3(rg, 1.0, rg)
		range_disc.visible = true
		if lv < 3:
			var uc: int = int(STATS[tower["kind"]][lv][0])
			_opt("up", "opt_up", Vector2(0, -76), str(uc), gold >= uc, _menu_upgrade)
		else:
			_opt("max", "opt_max", Vector2(0, -76), "", true, _close_menu)
		_opt("sell", "opt_sell", Vector2(0, 76), "+%d" % int(float(tower["spent"]) * 0.6), true, _menu_sell)
	menu.scale = Vector2(0.5, 0.5)
	menu.modulate.a = 0.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(menu, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(menu, "modulate:a", 1.0, 0.08)


func _menu_build(k: String) -> void:
	if gold < int(STATS[k][0][0]):
		_say("奶酪不够")
		return
	_build(k, menu_pos)
	_close_menu()


func _menu_upgrade() -> void:
	if menu_tower == null:
		return
	if not _upgrade(menu_tower):
		_say("奶酪不够")
		return
	_close_menu()


func _menu_sell() -> void:
	if menu_tower != null:
		_sell(menu_tower)
	_close_menu()


func _ground(sp: Vector2) -> Vector3:
	var o: Vector3 = cam.project_ray_origin(sp)
	var n: Vector3 = cam.project_ray_normal(sp)
	return o + n * (-o.y / n.y)


func _tap(sp: Vector2) -> void:
	if menu != null:
		_close_menu()
		return
	if over:
		return
	var w: Vector3 = _ground(sp)
	for t in towers:
		# a tap on the tower's body lands a little behind its foot on the floor
		if minf(t["pos"].distance_to(w), t["pos"].distance_to(w + Vector3(0, 0, 0.8))) < 1.15:
			_open_menu(t["pos"], t)
			return
	if _can_build(w):
		_open_menu(w, null)
	else:
		_say("这里不能建塔，点路边的空地")


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		var vs: Vector2 = get_viewport().get_visible_rect().size
		if ev.pressed:
			touch_from[ev.index] = [ev.position, Time.get_ticks_msec()]
			if joy_id < 0 and ev.position.x < vs.x * 0.5:
				joy_id = ev.index
				joy_from = ev.position
				joy_live = false
		else:
			if ev.index == joy_id:
				joy_id = -1
				joy = Vector2.ZERO
				joy_live = false
				joy_base.visible = false
				joy_knob.visible = false
			if touch_from.has(ev.index):
				var tf: Array = touch_from[ev.index]
				touch_from.erase(ev.index)
				if ev.position.distance_to(tf[0]) < 16.0 and Time.get_ticks_msec() - int(tf[1]) < 450:
					_tap(ev.position)
	elif ev is InputEventScreenDrag and ev.index == joy_id:
		var v: Vector2 = ev.position - joy_from
		if not joy_live and v.length() > 16.0:
			joy_live = true
			joy_base.position = joy_from - joy_base.size * 0.5
			joy_base.visible = true
			joy_knob.visible = true
		if joy_live:
			v /= 80.0
			if v.length() > 1.0:
				v = v.normalized()
			joy = v
			joy_knob.position = joy_from + v * 80.0 - joy_knob.size * 0.5
