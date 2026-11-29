extends Node3D
# Builds the site, the bulldozer, camera and HUD. `-- --demo` runs a scripted
# drive and saves preview screenshots (used by the cloud preview render).

const TerrainScript = preload("res://scripts/terrain.gd")
const DozerScript = preload("res://scripts/dozer.gd")
const DL: String = "res://assets/dl/"
const LANE_Z: float = 3.2
const SHOT_FRAMES: Array = [75, 150, 240, 330]

var terrain
var dozer
var cam: Camera3D
var demo: bool = false
var stills: bool = false
var out_dir: String = "res://preview"
var t: float = 0.0
var frame: int = 0
var last_shot: int = -1

var prog_label: Label
var prog_bar: ProgressBar
var prog_timer: float = 0.0
var stick_base: Panel
var stick_knob: Panel
var blade_btn: Button
var joy_id: int = -1
var joy_origin: Vector2 = Vector2.ZERO
var joy_vec: Vector2 = Vector2.ZERO


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--demo":
			demo = true
		elif a == "--stills":
			demo = true
			stills = true
		elif a.begins_with("--out="):
			out_dir = a.substr(6)
	_build_env()
	terrain = TerrainScript.new()
	add_child(terrain)
	_build_surroundings()
	_build_props()
	dozer = DozerScript.new()
	dozer.terrain = terrain
	add_child(dozer)
	dozer.place(-24.0, LANE_Z, -PI * 0.5)
	cam = Camera3D.new()
	cam.fov = 52.0
	cam.near = 0.2
	cam.far = 900.0
	add_child(cam)
	cam.current = true
	_build_hud()
	if demo:
		_prepare_demo()
	_snap_camera()
	_update_progress()


func _build_env() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var hdr = TerrainScript.try_tex(DL + "sky.hdr")
	if hdr != null:
		var pm := PanoramaSkyMaterial.new()
		pm.panorama = hdr
		sky.sky_material = pm
	else:
		var ps := ProceduralSkyMaterial.new()
		ps.sky_top_color = Color(0.22, 0.42, 0.72)
		ps.sky_horizon_color = Color(0.72, 0.8, 0.88)
		ps.ground_horizon_color = Color(0.6, 0.58, 0.52)
		ps.ground_bottom_color = Color(0.3, 0.27, 0.22)
		sky.sky_material = ps
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.92
	env.tonemap_white = 6.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.06
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.03
	env.fog_enabled = true
	env.fog_light_color = Color(0.74, 0.78, 0.82)
	env.fog_density = 0.0018
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-38.0), deg_to_rad(-50.0), 0.0)
	var man: Dictionary = _read_manifest()
	if man.has("sun_dir") and man["sun_dir"] is Array and man["sun_dir"].size() == 3:
		var sd := Vector3(man["sun_dir"][0], man["sun_dir"][1], man["sun_dir"][2])
		if sd.y > 0.12:
			sun.transform = Transform3D().looking_at(-sd.normalized(), Vector3.UP)
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.light_energy = 2.2
	sun.light_angular_distance = 0.8
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 90.0
	sun.shadow_blur = 1.2
	sun.shadow_bias = 0.04
	add_child(sun)


func _build_surroundings() -> void:
	# Ground outside the work area uses the same material, so there is no seam.
	var s: float = TerrainScript.SIZE
	var far: float = 260.0
	var strips: Array = [
		[Vector3(0, 0, -(s * 0.5 + far * 0.5)), Vector2(far * 2.0 + s, far)],
		[Vector3(0, 0, (s * 0.5 + far * 0.5)), Vector2(far * 2.0 + s, far)],
		[Vector3(-(s * 0.5 + far * 0.5), 0, 0), Vector2(far, s)],
		[Vector3((s * 0.5 + far * 0.5), 0, 0), Vector2(far, s)],
	]
	for st in strips:
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = st[1]
		pm.subdivide_width = 8
		pm.subdivide_depth = 8
		mi.mesh = pm
		mi.position = st[0]
		mi.material_override = terrain.smat
		add_child(mi)


func _read_manifest() -> Dictionary:
	var path := DL + "manifest.json"
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	return {}


func _bounds(n: Node, xf: Transform3D, acc: Array) -> void:
	if n is MeshInstance3D and n.mesh != null:
		var bb: AABB = xf * n.transform * n.mesh.get_aabb()
		if acc.is_empty():
			acc.append(bb)
		else:
			acc[0] = acc[0].merge(bb)
	var nx: Transform3D = xf
	if n is Node3D:
		nx = xf * n.transform
	for c in n.get_children():
		_bounds(c, nx, acc)


func _spawn(ps: PackedScene, pos: Vector3, yaw: float, sc: float) -> Node3D:
	var inst = ps.instantiate()
	if not (inst is Node3D):
		return null
	add_child(inst)
	inst.position = pos
	inst.rotation.y = yaw
	inst.scale = Vector3(sc, sc, sc)
	return inst


func _build_props() -> void:
	var man: Dictionary = _read_manifest()
	if not man.has("models"):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var half: float = TerrainScript.SIZE * 0.5
	var clutter_i: int = 0
	for m in man["models"]:
		var p: String = m.get("path", "")
		if p == "" or not ResourceLoader.exists(p):
			continue
		var ps = load(p)
		if not (ps is PackedScene):
			continue
		var kind: String = m.get("kind", "")
		match kind:
			"rock":
				for k in 4:
					var a: float = rng.randf_range(0.0, TAU)
					var d: float = rng.randf_range(half + 6.0, half + 30.0)
					_spawn(ps, Vector3(cos(a) * d, 0.0, sin(a) * d), rng.randf_range(0.0, TAU), rng.randf_range(1.0, 2.2))
			"tree":
				for k in 4:
					var a2: float = rng.randf_range(0.0, TAU)
					var d2: float = rng.randf_range(half + 16.0, half + 85.0)
					_spawn(ps, Vector3(cos(a2) * d2, 0.0, sin(a2) * d2), rng.randf_range(0.0, TAU), rng.randf_range(0.85, 1.35))
			"shrub":
				for k in 6:
					var a3: float = rng.randf_range(0.0, TAU)
					var d3: float = rng.randf_range(half + 5.0, half + 40.0)
					_spawn(ps, Vector3(cos(a3) * d3, 0.0, sin(a3) * d3), rng.randf_range(0.0, TAU), rng.randf_range(0.8, 1.5))
			"grass":
				for k in 40:
					var gx: float = rng.randf_range(-half - 22.0, half + 22.0)
					var gz: float = rng.randf_range(-half - 22.0, half + 22.0)
					if absf(gx) < half + 1.5 and absf(gz) < half + 1.5:
						continue
					_spawn(ps, Vector3(gx, 0.0, gz), rng.randf_range(0.0, TAU), rng.randf_range(0.9, 1.6))
			"fence":
				var probe = ps.instantiate()
				var acc: Array = []
				_bounds(probe, Transform3D(), acc)
				probe.free()
				if acc.is_empty():
					continue
				var bb: AABB = acc[0]
				var along_x: bool = bb.size.x >= bb.size.z
				var length: float = maxf(bb.size.x if along_x else bb.size.z, 0.5)
				var n: int = int(ceil((half * 2.0 + 6.0) / length))
				for k in n:
					var off: float = -half - 3.0 + (k + 0.5) * length
					# far side (-z) and the end of the lanes (+x)
					_spawn(ps, Vector3(off, 0.0, -half - 3.0), 0.0 if along_x else PI * 0.5, 1.0)
					_spawn(ps, Vector3(half + 3.0, 0.0, off), PI * 0.5 if along_x else 0.0, 1.0)
			_:
				for k in 3:
					var cx: float = -half + 5.0 + clutter_i * 2.2 + rng.randf_range(-0.4, 0.4)
					_spawn(ps, Vector3(cx, 0.0, half + 2.5 + rng.randf_range(-0.8, 0.8)), rng.randf_range(0.0, TAU), 1.0)
					clutter_i += 1


func _circle_style(col: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.border_color = border
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(200)
	sb.corner_detail = 16
	sb.anti_aliasing = true
	return sb


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := Theme.new()
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["PingFang SC", "Noto Sans CJK SC", "Noto Sans SC", "Microsoft YaHei", "sans-serif"])
	th.default_font = sf
	th.default_font_size = 22
	root.theme = th
	layer.add_child(root)

	var top := PanelContainer.new()
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(0.06, 0.07, 0.08, 0.6)
	tsb.set_corner_radius_all(14)
	tsb.content_margin_left = 18
	tsb.content_margin_right = 18
	tsb.content_margin_top = 10
	tsb.content_margin_bottom = 10
	top.add_theme_stylebox_override("panel", tsb)
	top.position = Vector2(24, 20)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	top.add_child(hb)
	prog_label = Label.new()
	prog_label.text = "平整度 0%"
	hb.add_child(prog_label)
	prog_bar = ProgressBar.new()
	prog_bar.custom_minimum_size = Vector2(260, 14)
	prog_bar.show_percentage = false
	prog_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.18)
	bg.set_corner_radius_all(7)
	var fg := StyleBoxFlat.new()
	fg.bg_color = Color(0.98, 0.72, 0.1)
	fg.set_corner_radius_all(7)
	prog_bar.add_theme_stylebox_override("background", bg)
	prog_bar.add_theme_stylebox_override("fill", fg)
	hb.add_child(prog_bar)

	stick_base = Panel.new()
	stick_base.add_theme_stylebox_override("panel", _circle_style(Color(0, 0, 0, 0.22), Color(1, 1, 1, 0.45)))
	stick_base.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	stick_base.offset_left = 70
	stick_base.offset_top = -230
	stick_base.offset_right = 240
	stick_base.offset_bottom = -60
	stick_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(stick_base)
	stick_knob = Panel.new()
	stick_knob.add_theme_stylebox_override("panel", _circle_style(Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.0)))
	stick_knob.size = Vector2(70, 70)
	stick_knob.position = Vector2(50, 50)
	stick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stick_base.add_child(stick_knob)

	blade_btn = Button.new()
	blade_btn.text = "铲刀\n放下"
	blade_btn.toggle_mode = true
	blade_btn.button_pressed = true
	blade_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	blade_btn.offset_left = -210
	blade_btn.offset_top = -220
	blade_btn.offset_right = -80
	blade_btn.offset_bottom = -90
	blade_btn.focus_mode = Control.FOCUS_NONE
	var on := _circle_style(Color(0.98, 0.72, 0.1, 0.92), Color(1, 1, 1, 0.6))
	var off := _circle_style(Color(0, 0, 0, 0.3), Color(1, 1, 1, 0.45))
	blade_btn.add_theme_stylebox_override("normal", off)
	blade_btn.add_theme_stylebox_override("hover", off)
	blade_btn.add_theme_stylebox_override("pressed", on)
	blade_btn.add_theme_stylebox_override("hover_pressed", on)
	blade_btn.add_theme_color_override("font_pressed_color", Color(0.1, 0.08, 0.02))
	blade_btn.add_theme_color_override("font_hover_pressed_color", Color(0.1, 0.08, 0.02))
	blade_btn.toggled.connect(_on_blade_toggled)
	root.add_child(blade_btn)


func _on_blade_toggled(down: bool) -> void:
	blade_btn.text = "铲刀\n放下" if down else "铲刀\n抬起"
	dozer.blade_down = down


func _unhandled_input(ev: InputEvent) -> void:
	if demo:
		return
	var vs: Vector2 = get_viewport().get_visible_rect().size
	if ev is InputEventScreenTouch:
		if ev.pressed and joy_id == -1 and ev.position.x < vs.x * 0.5:
			joy_id = ev.index
			joy_origin = ev.position
			joy_vec = Vector2.ZERO
		elif not ev.pressed and ev.index == joy_id:
			joy_id = -1
			joy_vec = Vector2.ZERO
	elif ev is InputEventScreenDrag and ev.index == joy_id:
		joy_vec = ((ev.position - joy_origin) / 70.0).limit_length(1.0)


func _prepare_demo() -> void:
	# Level three lanes beforehand so the footage shows finished strips next to raw ground.
	var dt: float = 1.0 / 30.0
	for lane in [12.2, 9.2, 6.2]:
		dozer.place(-26.0, lane, -PI * 0.5)
		dozer.blade_down = true
		dozer.throttle = 1.0
		dozer.steer = 0.0
		var guard: int = 0
		while dozer.pos2.x < 26.0 and guard < 900:
			dozer.step(dt)
			guard += 1
	dozer.throttle = 0.0
	dozer.soil_load = 0.0
	dozer.place(-24.0, LANE_Z, -PI * 0.5)
	terrain.dirty = true


func _process(dt: float) -> void:
	t += dt
	frame += 1
	if stills:
		# only draw the few frames that become screenshots
		var need: bool = frame < 3
		for mk in SHOT_FRAMES:
			if frame >= mk - 3 and frame <= mk + 1:
				need = true
		RenderingServer.render_loop_enabled = need
	if demo:
		dozer.blade_down = true
		dozer.throttle = 1.0 if t > 0.4 else 0.0
		dozer.steer = clampf((dozer.pos2.y - LANE_Z) * 0.5 + (-PI * 0.5 - dozer.yaw) * 2.0, -1.0, 1.0)
	else:
		var thr: float = -joy_vec.y
		var str_in: float = -joy_vec.x
		thr += Input.get_axis("ui_down", "ui_up")
		str_in += Input.get_axis("ui_right", "ui_left")
		dozer.throttle = clampf(thr, -1.0, 1.0)
		dozer.steer = clampf(str_in, -1.0, 1.0)
		if Input.is_action_just_pressed("ui_accept"):
			blade_btn.button_pressed = not blade_btn.button_pressed
	dozer.step(dt)
	terrain.flush()
	stick_knob.position = Vector2(50, 50) + joy_vec * 50.0
	_update_camera(dt)
	prog_timer += dt
	if prog_timer > 0.5:
		prog_timer = 0.0
		_update_progress()
	if demo:
		_demo_shots()


func _update_progress() -> void:
	var p: float = terrain.progress()
	prog_bar.value = p * 100.0
	prog_label.text = "平整度 %d%%" % int(round(p * 100.0))


func _shot_index() -> int:
	if not demo:
		return 0
	if t < 3.5:
		return 0
	if t < 6.5:
		return 1
	if t < 9.5:
		return 2
	return 3


func _camera_goal(shot: int) -> Array:
	var f2: Vector2 = dozer.forward2()
	var f := Vector3(f2.x, 0, f2.y)
	var r := Vector3(-f2.y, 0, f2.x)
	var p: Vector3 = dozer.global_position
	match shot:
		1:
			return [p + f * 9.5 + r * 5.5 + Vector3(0, 1.9, 0), p + f * 2.4 + Vector3(0, 1.1, 0)]
		2:
			return [p + r * 9.5 + f * 1.0 + Vector3(0, 2.4, 0), p + f * 0.6 + Vector3(0, 1.3, 0)]
		3:
			return [p - f * 15.0 + r * 9.0 + Vector3(0, 13.0, 0), p + f * 3.0 + Vector3(0, 0.5, 0)]
	return [p - f * 10.5 + r * 1.6 + Vector3(0, 5.0, 0), p + f * 2.0 + Vector3(0, 1.5, 0)]


func _snap_camera() -> void:
	var g: Array = _camera_goal(_shot_index())
	cam.global_position = g[0]
	cam.look_at(g[1], Vector3.UP)
	last_shot = _shot_index()


func _update_camera(dt: float) -> void:
	var shot: int = _shot_index()
	if shot != last_shot:
		_snap_camera()
		return
	var g: Array = _camera_goal(shot)
	cam.global_position = cam.global_position.lerp(g[0], minf(1.0, 4.0 * dt))
	cam.look_at(g[1], Vector3.UP)


func _demo_shots() -> void:
	var at: int = SHOT_FRAMES.find(frame)
	if at >= 0 and stills:
		var n: int = at + 1
		await RenderingServer.frame_post_draw
		var im: Image = get_viewport().get_texture().get_image()
		im.save_png(out_dir + "/shot_%d.png" % n)
