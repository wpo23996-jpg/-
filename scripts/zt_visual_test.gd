extends Node3D
# 灶台乱斗：视觉测试场景。A stage with the game's own models under two looks ("before" = what the arena does today,
# "after" = the proposed light, tone mapping and material treatment), plus two shots of the real arena.
# Run with  -- --visual-audit  to save the pictures into res://preview/oa and quit.
const A: String = "res://assets/zt/"
const CHARACTERS: Array = ["chef.glb", "rat.glb", "king.glb", "cheese.glb"]

var stage: Node3D
var env: Environment
var key: DirectionalLight3D
var fill: DirectionalLight3D
var back: DirectionalLight3D
var cam: Camera3D
var models: Array = []
var out_dir: String = ""
var flash_rat: Node3D


func _ready() -> void:
	var audit: bool = false
	for a in OS.get_cmdline_user_args():
		if a == "--visual-audit":
			audit = true
	out_dir = ProjectSettings.globalize_path("res://preview/oa")
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_viewport().msaa_3d = Viewport.MSAA_4X
	_build_stage()
	_look(true)
	_shot_view(6)
	if audit:
		_run_audit()


func _build_stage() -> void:
	stage = Node3D.new()
	add_child(stage)
	var we := WorldEnvironment.new()
	env = Environment.new()
	we.environment = env
	stage.add_child(we)
	key = DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-55.0, -28.0, 0.0)
	stage.add_child(key)
	fill = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-30.0, 140.0, 0.0)
	stage.add_child(fill)
	back = DirectionalLight3D.new()
	back.rotation_degrees = Vector3(-20.0, 180.0, 0.0)
	stage.add_child(back)
	cam = Camera3D.new()
	cam.near = 0.1
	cam.far = 200.0
	stage.add_child(cam)
	cam.current = true
	var floor_node := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60.0, 40.0)
	floor_node.mesh = pm
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 uv = wpos.xz / 2.0;
	vec2 f = fract(uv);
	vec2 cell = floor(uv);
	float checker = mod(cell.x + cell.y, 2.0);
	vec3 tile = mix(vec3(0.18, 0.21, 0.26), vec3(0.23, 0.26, 0.32), checker);
	float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	float grout = 1.0 - smoothstep(0.02, 0.045, edge);
	ALBEDO = mix(tile, vec3(0.13, 0.145, 0.175), grout * 0.85);
	ROUGHNESS = 0.82;
}
"""
	var fm := ShaderMaterial.new()
	fm.shader = sh
	floor_node.material_override = fm
	stage.add_child(floor_node)
	# the cast: chef, rats and the rat king in front, the three turrets at level 1 and level 3 behind, props to the side
	_actor("chef.glb", Vector3(-4.0, 0, 0), 1.45 / 1.7, 0.35, "idle")
	_actor("rat.glb", Vector3(-0.6, 0, 0.2), 0.95 / 1.7, -0.4, "walk")
	flash_rat = _actor("rat.glb", Vector3(0.9, 0, 0.6), 0.95 / 1.7, 0.5, "walk")
	_actor("cheese.glb", Vector3(-1.6, 0, -1.4), 1.0 / 1.7, 0.2, "walk")
	_actor("king.glb", Vector3(2.6, 0, -0.6), 2.0 / 1.7, -0.3, "walk")
	var kinds: Array = ["chili", "honey", "meat"]
	for i in 3:
		_turret(String(kinds[i]), 1, Vector3(6.0 + 2.6 * float(i), 0, 1.0))
		_turret(String(kinds[i]), 3, Vector3(6.0 + 2.6 * float(i), 0, -1.8))
	_prop("barrel.glb", Vector3(13.6, 0, 0.6), 1.5, 0.5)
	_prop("crate.glb", Vector3(13.4, 0, -1.6), 1.35, 0.02)
	_prop("gear.glb", Vector3(-6.4, 0, -1.2), 2.2, 0.082)
	_prop("spring.glb", Vector3(-6.2, 0, 1.0), 1.15, 0.379)


func _register(root: Node, character: bool) -> void:
	if root is MeshInstance3D:
		var mi: MeshInstance3D = root
		for i in mi.mesh.get_surface_count():
			var mat: Material = mi.mesh.surface_get_material(i)
			if mat is BaseMaterial3D:
				models.append({"mi": mi, "i": i, "src": mat, "character": character})
	for c in root.get_children():
		_register(c, character)


func _actor(file: String, p: Vector3, sc: float, yaw: float, anim_name: String) -> Node3D:
	var holder := Node3D.new()
	stage.add_child(holder)
	holder.position = p
	holder.rotation.y = yaw
	var inst: Node3D = load(A + file).instantiate()
	holder.add_child(inst)
	inst.scale = Vector3.ONE * sc
	var anim: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	if anim != null and anim.has_animation(anim_name):
		anim.play(anim_name)
		anim.seek(anim.get_animation(anim_name).length * 0.3, true)
		anim.pause()
	_register(inst, true)
	return holder


func _prop(file: String, p: Vector3, sc: float, lift: float) -> void:
	var m: Node3D = load(A + file).instantiate()
	stage.add_child(m)
	m.position = p + Vector3(0, lift * sc, 0)
	m.scale = Vector3.ONE * sc
	_register(m, false)


func _turret(kind: String, lv: int, p: Vector3) -> void:
	# assembled exactly as _build and _set_model do in the arena
	var holder := Node3D.new()
	stage.add_child(holder)
	holder.position = p
	var base: Node3D = load(A + "base.glb").instantiate()
	holder.add_child(base)
	base.scale = Vector3.ONE * 1.25
	base.position.y = 0.121 * 1.25
	var top := Node3D.new()
	holder.add_child(top)
	top.position.y = 0.25
	top.rotation.y = PI * 0.82
	var m: Node3D = load(A + kind + ("_b" if lv == 3 else "_a") + ".glb").instantiate()
	top.add_child(m)
	var th: float = [1.1, 1.28, 1.5][lv - 1]
	if kind == "meat" and lv == 3:
		m.scale = Vector3.ONE * th / 0.82
		m.position.y = 0.41 * th / 0.82
	else:
		m.scale = Vector3.ONE * th
	_register(holder, false)


func _look(after: bool) -> void:
	# before: the arena as shipped in v2 (flat white ambient, one sun, no shadow, no tone mapping, _matte on every non-character model)
	# after: tone mapping with head-room, warm key with soft shadow, cool fill, back light, sky reflections, per-class materials with a rim
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.13, 0.08, 0.06) if not after else Color(0.07, 0.08, 0.11)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	if after:
		env.ambient_light_color = Color(0.62, 0.72, 0.9)
		env.ambient_light_energy = 0.38
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.tonemap_white = 2.2
		var sky := Sky.new()
		var sm := ProceduralSkyMaterial.new()
		sm.sky_top_color = Color(0.75, 0.8, 0.92)
		sm.sky_horizon_color = Color(0.95, 0.88, 0.78)
		sm.ground_bottom_color = Color(0.25, 0.24, 0.28)
		sm.ground_horizon_color = Color(0.6, 0.56, 0.52)
		sky.sky_material = sm
		env.sky = sky
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		key.light_color = Color(1.0, 0.94, 0.86)
		key.light_energy = 0.95
		key.shadow_enabled = true
		key.shadow_blur = 1.6
		key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		key.directional_shadow_max_distance = 60.0
		fill.visible = true
		fill.light_color = Color(0.7, 0.82, 1.0)
		fill.light_energy = 0.28
		back.visible = true
		back.light_color = Color(1.0, 0.9, 0.75)
		back.light_energy = 0.45
	else:
		env.ambient_light_color = Color(1.0, 0.96, 0.9)
		env.ambient_light_energy = 0.95
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		env.sky = null
		env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
		key.light_color = Color(1, 1, 1)
		key.light_energy = 1.1
		key.shadow_enabled = false
		fill.visible = false
		back.visible = false
	for e in models:
		var m2: BaseMaterial3D = e["src"].duplicate()
		if after:
			m2.rim_enabled = true
			m2.rim_tint = 0.35
			if e["character"]:
				m2.metallic = 0.0
				m2.roughness = 0.85
				m2.rim = 0.3
			else:
				# one baked colour texture per model and no metal or roughness map, so the whole model shares one sheen
				m2.metallic = 0.18
				m2.metallic_texture = null
				m2.roughness = 0.42
				m2.roughness_texture = null
				m2.rim = 0.22
		elif not e["character"]:
			m2.metallic = 0.0
			m2.metallic_texture = null
			m2.roughness = 0.85
			m2.roughness_texture = null
			m2.normal_enabled = false
			m2.ao_enabled = false
		e["mi"].set_surface_override_material(e["i"], m2)


func _flash(on: bool) -> void:
	# hit flash on one rat: the arena has none today, only a scale punch
	for e in models:
		var mi: MeshInstance3D = e["mi"]
		if flash_rat.is_ancestor_of(mi):
			var m2: BaseMaterial3D = mi.get_surface_override_material(e["i"])
			m2.emission_enabled = on
			m2.emission = Color(1.0, 0.93, 0.8)
			m2.emission_energy_multiplier = 0.38


func _shot_view(n: int) -> void:
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 28.0
	if n == 1:
		cam.position = Vector3(-2.9, 1.5, 3.4)
		cam.look_at(Vector3(-4.0, 0.72, 0.0), Vector3.UP)
	elif n == 2:
		cam.position = Vector3(2.4, 2.3, 6.2)
		cam.look_at(Vector3(0.7, 0.75, -0.2), Vector3.UP)
	elif n == 3:
		cam.position = Vector3(8.6, 4.6, 8.2)
		cam.look_at(Vector3(8.6, 0.8, -0.5), Vector3.UP)
	else:
		# the game's own angle: orthographic, pitched 50 degrees
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 11.5
		var pr: float = deg_to_rad(44.0)
		cam.position = Vector3(3.6, 40.0 * sin(pr), -0.4 + 40.0 * cos(pr))
		cam.rotation = Vector3(-pr, 0.0, 0.0)


func _save(file: String) -> void:
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(file))
	print("ZTVISUAL saved ", file, " ", img.get_width(), "x", img.get_height())


func _run_audit() -> void:
	_look(true)
	_shot_view(1)
	await _save("va_1_chef.png")
	_flash(true)
	_shot_view(2)
	await _save("va_2_rats.png")
	_flash(false)
	_shot_view(3)
	await _save("va_3_turrets_after.png")
	_look(false)
	await _save("va_3_turrets_before.png")
	_shot_view(6)
	await _save("va_6_light_before.png")
	_look(true)
	await _save("va_6_light_after.png")
	# shots 4 and 5 come from the real arena, playing itself
	stage.queue_free()
	await get_tree().process_frame
	var arena: Node3D = load("res://zt_open_arena.tscn").instantiate()
	add_child(arena)
	arena.set("camera_zoom", 30.0)
	arena.get("cam").size = 30.0
	for i in 20:
		await get_tree().process_frame
	await _save("va_4_arena.png")
	arena.set("camera_zoom", 8.6)
	Engine.time_scale = 4.0
	for i in 150:
		await get_tree().process_frame
	Engine.time_scale = 1.0
	await _save("va_5_combat_a.png")
	Engine.time_scale = 4.0
	for i in 90:
		await get_tree().process_frame
	Engine.time_scale = 1.0
	await _save("va_5_combat_b.png")
	print("ZTVISUAL done")
	get_tree().quit()
