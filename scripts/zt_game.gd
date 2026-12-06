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
const DEMO_SPOTS: Array = [["chili", 325, 430], ["honey", 475, 385], ["chili", 648, 455], ["chili", 880, 335], ["honey", 1040, 480], ["chili", 200, 520]]
# cost, damage, seconds between shots, range, slow factor
const TOWERS: Dictionary = {"chili": [70, 24.0, 0.42, 5.2, 1.0, "辣椒喷射器"], "honey": [80, 14.0, 0.75, 5.7, 0.5, "蜂蜜罐"]}
const CHEF_H: float = 3.0
const RAT_H: float = 1.5
const RAT_SPEED: float = 1.1
const CHEF_SPEED: float = 2.8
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
var placing: String = ""
var joy_id: int = -1
var joy_from: Vector2 = Vector2.ZERO
var joy: Vector2 = Vector2.ZERO
var want_attack: bool = false
var font: Font
var info: Label
var tip: Label
var banner: Label
var again: Button
var joy_base: Panel
var joy_knob: Panel
var btns: Dictionary = {}


func px(p: Array) -> Vector3:
	return Vector3((float(p[0]) / 1376.0 - 0.5) * W, 0.0, (float(p[1]) / 768.0 - 0.5) * D)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--demo":
			demo = true
	D = 18.0 / sin(deg_to_rad(PITCH))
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
		m.scale = Vector3.ONE * 1.5
		m.position.y = 0.03
		m.rotation.y = randf() * 0.6
		crates.append({"node": holder, "pos": holder.position, "hp": 2})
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
			anim.get_animation(an).loop_mode = Animation.LOOP_LINEAR if an == "walk" else Animation.LOOP_NONE
	return anim


func _make_chef() -> void:
	var holder := Node3D.new()
	add_child(holder)
	_shadow(holder, 0.75)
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
		anim.play("walk")
		anim.seek(0.0, true)
		anim.pause()


func _spawn_rat() -> void:
	var holder := Node3D.new()
	add_child(holder)
	_shadow(holder, 0.42)
	var turn := Node3D.new()
	holder.add_child(turn)
	var inst: Node3D = load(A + "rat.glb").instantiate()
	turn.add_child(inst)
	var sz: float = randf_range(0.93, 1.08)
	var sc: float = RAT_H / 1.7 * sz
	inst.scale = Vector3.ONE * sc
	var anim: AnimationPlayer = _anims(inst)
	var wl: float = 1.3
	if anim != null and anim.has_animation("walk"):
		wl = anim.get_animation("walk").length
		anim.play("walk")
		anim.seek(randf() * wl, true)
	var bar := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.1, 0.14)
	bar.mesh = qm
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bm.billboard_keep_scale = true
	bm.no_depth_test = true
	bm.albedo_color = Color(0.95, 0.25, 0.2)
	bar.material_override = bm
	bar.position.y = RAT_H * sz + 0.35
	bar.visible = false
	holder.add_child(bar)
	var hp: float = 80.0 * (1.0 + 0.18 * float(wave - 1))
	holder.position = path[0]
	rats.append({"node": holder, "turn": turn, "inst": inst, "anim": anim, "d": 0.0, "hp": hp, "max": hp, "slow": 0.0, "bar": bar, "dead": false, "t": 0.0,
		"nat": 1.021 * sc / wl, "pos": path[0], "side": randf_range(-0.35, 0.35), "sc": sc})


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
	if _path_dist(p) < 1.35:
		return false
	for t in towers:
		if t["pos"].distance_to(p) < 2.2:
			return false
	for c in crates:
		if c["pos"].distance_to(p) < 1.3:
			return false
	return true


func _build(kind: String, p: Vector3) -> bool:
	var td: Array = TOWERS[kind]
	if gold < int(td[0]) or not _can_build(p):
		return false
	gold -= int(td[0])
	var holder := Node3D.new()
	add_child(holder)
	holder.position = p
	_shadow(holder, 1.1)
	var base: Node3D = load(A + "base.glb").instantiate()
	holder.add_child(base)
	_matte(base)
	base.scale = Vector3.ONE * 2.0
	base.position.y = 0.121 * 2.0
	var top := Node3D.new()
	holder.add_child(top)
	top.position.y = 0.4
	var m: Node3D = load(A + kind + ".glb").instantiate()
	top.add_child(m)
	_matte(m)
	var ms: float = 2.1 if kind == "chili" else 2.3
	m.scale = Vector3.ONE * ms
	m.position.y = (0.404 if kind == "chili" else 0.355) * ms
	holder.scale = Vector3.ONE * 0.2
	var tw := create_tween()
	tw.tween_property(holder, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	towers.append({"kind": kind, "node": holder, "top": top, "pos": p, "cd": 0.3, "yaw": 0.0})
	_refresh()
	return true


func _damage(r: Dictionary, dmg: float, slow: float) -> void:
	if r["dead"]:
		return
	r["hp"] -= dmg
	if slow < 1.0:
		r["slow"] = 1.5
	r["bar"].visible = true
	r["bar"].scale.x = clampf(r["hp"] / r["max"], 0.02, 1.0)
	var inst: Node3D = r["inst"]
	var tw := create_tween()
	tw.tween_property(inst, "scale", Vector3.ONE * r["sc"] * 1.18, 0.06)
	tw.tween_property(inst, "scale", Vector3.ONE * r["sc"], 0.1)
	if r["hp"] <= 0.0:
		r["dead"] = true
		r["t"] = 0.0
		r["bar"].visible = false
		gold += 14
		if r["anim"] != null and r["anim"].has_animation("die"):
			r["anim"].speed_scale = 1.0
			r["anim"].play("die", 0.1)
		_refresh()


func _fire(t: Dictionary, r: Dictionary) -> void:
	var td: Array = TOWERS[t["kind"]]
	var s := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.22 if t["kind"] == "chili" else 0.3
	sm.height = sm.radius * 2.0
	s.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.42, 0.1) if t["kind"] == "chili" else Color(1.0, 0.8, 0.15)
	s.material_override = mat
	add_child(s)
	s.position = t["pos"] + Vector3(0.0, 1.9, 0.0)
	shots.append({"node": s, "target": r, "dmg": float(td[1]), "slow": float(td[4])})
	var top: Node3D = t["top"]
	var tw := create_tween()
	tw.tween_property(top, "scale", Vector3(1.08, 0.9, 1.08), 0.05)
	tw.tween_property(top, "scale", Vector3.ONE, 0.12)


func _process(dt: float) -> void:
	clock += dt
	if not over:
		_waves(dt)
	_rats(dt)
	_towers(dt)
	_shots(dt)
	_chef(dt)
	if demo:
		_demo()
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
			sp *= 0.5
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
		var td: Array = TOWERS[t["kind"]]
		var best = null
		for r in rats:
			if not r["dead"] and r["pos"].distance_to(t["pos"]) < float(td[3]) and (best == null or r["d"] > best["d"]):
				best = r
		if best == null:
			continue
		var dv: Vector3 = best["pos"] - t["pos"]
		# the chili nozzle points along the model's -Z, the honey spout along its +X
		var want: float = atan2(-dv.x, -dv.z) if t["kind"] == "chili" else atan2(-dv.z, dv.x)
		var top: Node3D = t["top"]
		top.rotation.y = lerp_angle(top.rotation.y, want, minf(1.0, dt * 8.0))
		if t["cd"] <= 0.0:
			t["cd"] = float(td[2])
			_fire(t, best)


func _shots(dt: float) -> void:
	for s in shots.duplicate():
		var r: Dictionary = s["target"]
		var node: MeshInstance3D = s["node"]
		if r["dead"] or not is_instance_valid(r["node"]):
			node.queue_free()
			shots.erase(s)
			continue
		var goal: Vector3 = r["pos"] + Vector3(0.0, 0.8, 0.0)
		var step: float = 20.0 * dt
		if node.position.distance_to(goal) <= step:
			_damage(r, s["dmg"], s["slow"])
			node.queue_free()
			shots.erase(s)
		else:
			node.position = node.position.move_toward(goal, step)


func _chef(dt: float) -> void:
	var anim: AnimationPlayer = chef["anim"]
	var turn: Node3D = chef["turn"]
	if chef["state"] == "attack":
		chef["t"] += dt
		if chef["t"] > 0.42 and not chef["hit"]:
			chef["hit"] = true
			var fw := Vector3(sin(chef["yaw"]), 0.0, cos(chef["yaw"]))
			for r in rats:
				var dv: Vector3 = r["pos"] - chef["pos"]
				if not r["dead"] and dv.length() < 2.9 and (dv.length() < 1.2 or dv.normalized().dot(fw) > 0.1):
					_damage(r, 34.0, 1.0)
			for c in crates.duplicate():
				if c["pos"].distance_to(chef["pos"]) < 2.9:
					c["hp"] -= 1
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
		if chef["t"] > 0.85:
			chef["state"] = "idle"
			if anim != null:
				anim.play("walk", 0.1)
				anim.pause()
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
				anim.play("walk", 0.1)
			anim.speed_scale = clampf(sp / chef["nat"], 0.5, 1.8)
		chef["state"] = "walk"
	elif chef["state"] == "walk":
		chef["state"] = "idle"
		if anim != null:
			anim.pause()


func _demo() -> void:
	# the auto-player: builds on fixed spots as gold allows and sends the chef at the leading rat
	if towers.size() < DEMO_SPOTS.size():
		var sp: Array = DEMO_SPOTS[towers.size()]
		if gold >= int(TOWERS[sp[0]][0]):
			if not _build(String(sp[0]), px([sp[1], sp[2]])):
				print("ZTGAME could not build at ", sp)
				towers.append({"kind": "chili", "node": Node3D.new(), "top": Node3D.new(), "pos": Vector3(99, 0, 99), "cd": 9e9, "yaw": 0.0})
	var goal = null
	for r in rats:
		if not r["dead"] and r["d"] > total * 0.55 and (goal == null or r["d"] > goal["d"]):
			goal = r
	var gp: Vector3 = chef["pos"]
	var reach: float = 2.0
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
	info.text = "奶酪 %d    金币 %d    第 %d/%d 波" % [lives, gold, maxi(wave, 1), WAVES]
	for k in btns:
		btns[k].disabled = gold < int(TOWERS[k][0])


func _style(col: Color, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.border_color = Color(0.2, 0.1, 0.05)
	sb.set_border_width_all(4)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _button(text: String, col: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 26)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _style(col, 18))
	b.add_theme_stylebox_override("hover", _style(col, 18))
	b.add_theme_stylebox_override("pressed", _style(col.darkened(0.25), 18))
	b.add_theme_stylebox_override("disabled", _style(Color(0.4, 0.4, 0.4, 0.8), 18))
	b.focus_mode = Control.FOCUS_NONE
	return b


func _build_hud() -> void:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["PingFang SC", "Noto Sans CJK SC", "Microsoft YaHei", "sans-serif"])
	sf.font_weight = 700
	font = sf
	var layer := CanvasLayer.new()
	add_child(layer)
	var ui := Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	info = Label.new()
	info.add_theme_font_override("font", font)
	info.add_theme_font_size_override("font_size", 28)
	info.add_theme_color_override("font_color", Color.WHITE)
	info.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0.05))
	info.add_theme_constant_override("outline_size", 8)
	info.position = Vector2(24, 14)
	ui.add_child(info)
	tip = Label.new()
	tip.add_theme_font_override("font", font)
	tip.add_theme_font_size_override("font_size", 24)
	tip.add_theme_color_override("font_color", Color(1.0, 0.95, 0.6))
	tip.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0.05))
	tip.add_theme_constant_override("outline_size", 8)
	tip.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tip.position = Vector2(-150, 60)
	tip.visible = false
	ui.add_child(tip)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	row.offset_bottom = -16
	row.add_theme_constant_override("separation", 16)
	ui.add_child(row)
	for k in ["chili", "honey"]:
		var b: Button = _button("%s %d" % [TOWERS[k][5], TOWERS[k][0]], Color(0.9, 0.3, 0.15) if k == "chili" else Color(0.92, 0.62, 0.1))
		b.pressed.connect(_pick.bind(k))
		row.add_child(b)
		btns[k] = b
	var atk: Button = _button("挥锅", Color(0.85, 0.2, 0.2))
	atk.add_theme_font_size_override("font_size", 34)
	atk.custom_minimum_size = Vector2(150, 150)
	atk.add_theme_stylebox_override("normal", _style(Color(0.85, 0.2, 0.2), 75))
	atk.add_theme_stylebox_override("hover", _style(Color(0.85, 0.2, 0.2), 75))
	atk.add_theme_stylebox_override("pressed", _style(Color(0.6, 0.12, 0.12), 75))
	atk.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	atk.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	atk.grow_vertical = Control.GROW_DIRECTION_BEGIN
	atk.offset_right = -36
	atk.offset_bottom = -36
	atk.offset_left = -186
	atk.offset_top = -186
	atk.button_down.connect(func() -> void: want_attack = true)
	ui.add_child(atk)
	joy_base = Panel.new()
	joy_base.add_theme_stylebox_override("panel", _style(Color(1, 1, 1, 0.22), 80))
	joy_base.size = Vector2(160, 160)
	joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_base.visible = false
	ui.add_child(joy_base)
	joy_knob = Panel.new()
	joy_knob.add_theme_stylebox_override("panel", _style(Color(1, 1, 1, 0.6), 36))
	joy_knob.size = Vector2(72, 72)
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_knob.visible = false
	ui.add_child(joy_knob)
	banner = Label.new()
	banner.add_theme_font_override("font", font)
	banner.add_theme_font_size_override("font_size", 84)
	banner.add_theme_color_override("font_color", Color(1.0, 0.9, 0.3))
	banner.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0.05))
	banner.add_theme_constant_override("outline_size", 18)
	banner.set_anchors_preset(Control.PRESET_FULL_RECT)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.visible = false
	ui.add_child(banner)
	again = _button("再来一次", Color(0.2, 0.6, 0.3))
	again.set_anchors_preset(Control.PRESET_CENTER)
	again.grow_horizontal = Control.GROW_DIRECTION_BOTH
	again.offset_top = 90
	again.offset_bottom = 150
	again.visible = false
	again.pressed.connect(func() -> void: get_tree().reload_current_scene())
	ui.add_child(again)


func _pick(k: String) -> void:
	placing = "" if placing == k else k
	tip.text = "点一下路边的空地放置" + String(TOWERS[k][5]) if placing != "" else ""
	tip.visible = placing != ""


func _ground(sp: Vector2) -> Vector3:
	var o: Vector3 = cam.project_ray_origin(sp)
	var n: Vector3 = cam.project_ray_normal(sp)
	return o + n * (-o.y / n.y)


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		var vs: Vector2 = get_viewport().get_visible_rect().size
		if ev.pressed:
			if placing != "":
				if _build(placing, _ground(ev.position)):
					placing = ""
					tip.visible = false
				else:
					tip.text = "这里放不了，换个靠路边的空地" if gold >= int(TOWERS[placing][0]) else "金币不够"
			elif joy_id < 0 and ev.position.x < vs.x * 0.5:
				joy_id = ev.index
				joy_from = ev.position
				joy_base.position = joy_from - joy_base.size * 0.5
				joy_knob.position = joy_from - joy_knob.size * 0.5
				joy_base.visible = true
				joy_knob.visible = true
		elif ev.index == joy_id:
			joy_id = -1
			joy = Vector2.ZERO
			joy_base.visible = false
			joy_knob.visible = false
	elif ev is InputEventScreenDrag and ev.index == joy_id:
		var v: Vector2 = (ev.position - joy_from) / 80.0
		if v.length() > 1.0:
			v = v.normalized()
		joy = v
		joy_knob.position = joy_from + v * 80.0 - joy_knob.size * 0.5
