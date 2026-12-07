extends Node3D

@onready var map_root: Node3D = $MapRoot
@onready var actors_root: Node3D = $ActorsRoot
@onready var cam: Camera3D = $Camera3D

const ARENA_W := 16.0
const ARENA_D := 12.0

const GLB_PATHS := {
	"island": ["res://assets/zt/block_island.glb"],
	"crate":  ["res://assets/zt/block_crate.glb"],
	"bush":   ["res://assets/zt/block_bush.glb"],
	"pot":    ["res://assets/zt/soup_pot.glb"],
	"cheese": ["res://assets/zt/cheese_gem.glb"],
	"rat":    ["res://assets/zt/rat_enemy.glb", "res://assets/zt/rat.glb"],
}

var hero: Node3D
var hero_hp := 20
var hero_ammo := 3
var ammo_timer := 0.0
var move_dir := Vector2.ZERO
var aim_dir := Vector2(1, 0)
var cam_offset := Vector3(0.0, 13.5, 10.6)
var enemies: Array[Node3D] = []
var spawn_timer := 0.0
var score_cheese := 0
var top_status_label: Label


func _ready() -> void:
	_build_floor()
	_build_perimeter_counters()
	_build_arena_props()
	_spawn_hero()
	_spawn_initial_rats()
	_build_battle_hud()


func _process(delta: float) -> void:
	# Keyboard fallback for desktop/CI testing
	var kb := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var v := move_dir if move_dir.length() > 0.05 else kb
	if hero and v.length() > 0.05:
		var step := Vector3(v.x, 0, v.y).normalized() * 6.2 * delta
		hero.position.x = clamp(hero.position.x + step.x, -ARENA_W * 0.45, ARENA_W * 0.45)
		hero.position.z = clamp(hero.position.z + step.z, -ARENA_D * 0.45, ARENA_D * 0.45)
		hero.rotation.y = lerp_angle(hero.rotation.y, atan2(v.x, v.y), clamp(delta * 12.0, 0.0, 1.0))

	if hero:
		var target_pos := hero.global_position + cam_offset
		target_pos.x = clamp(target_pos.x, -3.5, 3.5)
		target_pos.z = clamp(target_pos.z, 7.5, 13.0)
		cam.global_position = cam.global_position.lerp(target_pos, clamp(delta * 6.0, 0.0, 1.0))

	# Ammo regeneration
	if hero_ammo < 3:
		ammo_timer += delta
		if ammo_timer >= 0.85:
			ammo_timer = 0.0
			hero_ammo += 1

	# Simple rat chase
	for rat in enemies:
		if is_instance_valid(rat) and hero:
			var to_h := hero.position - rat.position
			to_h.y = 0
			if to_h.length() > 1.2:
				rat.position += to_h.normalized() * 2.1 * delta
				rat.rotation.y = atan2(to_h.x, to_h.z)


func _perform_attack(is_super: bool = false) -> void:
	if not is_super and hero_ammo <= 0:
		return
	if not is_super:
		hero_ammo -= 1
	var reach := 4.4 if is_super else 3.2
	var knock := 4.5 if is_super else 2.6
	for rat in enemies:
		if is_instance_valid(rat) and hero:
			var d := rat.position - hero.position
			d.y = 0
			if d.length() <= reach:
				var push := d.normalized() * knock
				rat.position.x = clamp(rat.position.x + push.x, -ARENA_W * 0.45, ARENA_W * 0.45)
				rat.position.z = clamp(rat.position.z + push.z, -ARENA_D * 0.45, ARENA_D * 0.45)
				score_cheese += 1
				if top_status_label:
					top_status_label.text = "灶台守卫战  第 3/5 波   奶酪: %d" % score_cheese


func _build_floor() -> void:
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(ARENA_W + 2.0, ARENA_D + 2.0)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/kitchen_floor.gdshader")
	var mi := MeshInstance3D.new()
	mi.mesh = floor_mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	map_root.add_child(mi)


func _build_perimeter_counters() -> void:
	var wall_h := 1.45
	var wall_t := 1.4
	var half_w := ARENA_W * 0.5 + wall_t * 0.5
	var half_d := ARENA_D * 0.5 + wall_t * 0.5
	_add_counter_strip(Vector3(0, 0, -half_d), Vector3(ARENA_W + wall_t * 2.0, wall_h, wall_t))
	_add_counter_strip(Vector3(0, 0, half_d), Vector3(ARENA_W + wall_t * 2.0, wall_h, wall_t))
	_add_counter_strip(Vector3(-half_w, 0, 0), Vector3(wall_t, wall_h, ARENA_D))
	_add_counter_strip(Vector3(half_w, 0, 0), Vector3(wall_t, wall_h, ARENA_D))


func _add_counter_strip(pos: Vector3, size: Vector3) -> void:
	var c := Node3D.new()
	c.position = pos
	map_root.add_child(c)
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(size.x, size.y * 0.78, size.z)
	base.mesh = bm
	base.position.y = size.y * 0.39
	base.material_override = _toy_mat(Color(0.36, 0.68, 0.94), 0.55)
	c.add_child(base)

	var top := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(size.x + 0.08, size.y * 0.24, size.z + 0.08)
	top.mesh = tm
	top.position.y = size.y * 0.88
	top.material_override = _toy_mat(Color(0.98, 0.73, 0.48), 0.45)
	c.add_child(top)


func _build_arena_props() -> void:
	for p in [Vector3(-4.0, 0, -2.5), Vector3(4.0, 0, -2.5), Vector3(-4.0, 0, 2.5), Vector3(4.0, 0, 2.5)]:
		_place_prop("island", p, Vector3(2.4, 1.15, 1.5))
	for p in [Vector3(-5.8, 0, 0.0), Vector3(5.8, 0, 0.0), Vector3(-1.8, 0, 3.4), Vector3(1.8, 0, -3.4)]:
		_place_prop("crate", p, Vector3(1.05, 1.05, 1.05))
	for p in [Vector3(-6.6, 0, -2.2), Vector3(-6.6, 0, -1.1), Vector3(6.6, 0, 2.2), Vector3(6.6, 0, 1.1)]:
		_place_prop("bush", p, Vector3(1.1, 1.0, 1.1))
	_place_prop("pot", Vector3(0, 0, 0), Vector3(1.3, 1.0, 1.3))


func _spawn_hero() -> void:
	hero = Node3D.new()
	hero.position = Vector3(0, 0, 2.4)
	actors_root.add_child(hero)

	var info: Dictionary = GameState.HEROES.get(GameState.selected_hero_id, GameState.HEROES["mech_chef"])
	var loaded := _try_glb([info["glb"], "res://assets/zt/chef.glb"])
	if loaded:
		_fit_height(loaded, 1.85)
		hero.add_child(loaded)
	else:
		var body := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.42
		cap.height = 1.35
		body.mesh = cap
		body.position.y = 0.68
		body.material_override = _toy_mat(info["color"], 0.45)
		hero.add_child(body)

	var ring := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.75, 1.75)
	ring.mesh = pm
	ring.position.y = 0.03
	var rmat := ShaderMaterial.new()
	rmat.shader = load("res://shaders/foot_ring.gdshader")
	ring.material_override = rmat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hero.add_child(ring)


func _spawn_initial_rats() -> void:
	for p in [Vector3(-2.6, 0, -0.6), Vector3(2.8, 0, 0.8), Vector3(-1.5, 0, -2.2)]:
		var r := Node3D.new()
		r.position = p
		actors_root.add_child(r)
		var loaded := _try_glb(GLB_PATHS["rat"])
		if loaded:
			_fit_height(loaded, 1.0)
			r.add_child(loaded)
		else:
			var m := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.45
			sm.height = 0.72
			m.mesh = sm
			m.position.y = 0.36
			m.material_override = _toy_mat(Color(0.45, 0.42, 0.50), 0.7)
			r.add_child(m)

		var ring := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(1.3, 1.3)
		ring.mesh = pm
		ring.position.y = 0.03
		var rmat := ShaderMaterial.new()
		rmat.shader = load("res://shaders/foot_ring.gdshader")
		rmat.set_shader_parameter("ring_color", Color(0.98, 0.22, 0.22, 0.92))
		ring.material_override = rmat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.add_child(ring)
		enemies.append(r)


func _build_battle_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.position = Vector2(-210, 18)
	top.custom_minimum_size = Vector2(420, 50)
	top.add_theme_stylebox_override("panel", GameState.make_pop_style(Color(0.10, 0.16, 0.28, 0.86), Color(0.05, 0.08, 0.14), 14, 3, 3))
	canvas.add_child(top)
	top_status_label = Label.new()
	top_status_label.text = "灶台守卫战  第 3/5 波   奶酪: 0" if GameState.selected_mode == "defense" else "奶酪争霸  7 / 10"
	top_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_status_label.add_theme_font_size_override("font_size", 22)
	top.add_child(top_status_label)

	var back := Button.new()
	back.text = "返回"
	back.position = Vector2(20, 18)
	back.custom_minimum_size = Vector2(92, 48)
	back.add_theme_stylebox_override("normal", GameState.make_pop_style(Color(0.14, 0.28, 0.56, 0.88), Color(0.06, 0.10, 0.18), 12, 3, 3))
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/zt_main_lobby.tscn"))
	GameState.make_juicy_button(back)
	canvas.add_child(back)

	# Sleek translucent blue left joystick visual
	var joy_l := Panel.new()
	joy_l.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joy_l.position = Vector2(68, -190)
	joy_l.custom_minimum_size = Vector2(130, 130)
	joy_l.add_theme_stylebox_override("panel", GameState.make_pop_style(Color(0.20, 0.58, 0.98, 0.28), Color(0.45, 0.82, 1.0, 0.72), 65, 3, 0))
	canvas.add_child(joy_l)

	# Sleek translucent yellow Super button (Flame)
	var btn_sup := Button.new()
	btn_sup.text = "大招"
	btn_sup.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_sup.position = Vector2(-300, -155)
	btn_sup.custom_minimum_size = Vector2(96, 96)
	btn_sup.add_theme_font_size_override("font_size", 22)
	btn_sup.add_theme_stylebox_override("normal", GameState.make_pop_style(Color(1.0, 0.78, 0.12, 0.82), Color(1.0, 0.94, 0.55, 0.9), 48, 4, 2))
	btn_sup.pressed.connect(func(): _perform_attack(true))
	GameState.make_juicy_button(btn_sup)
	canvas.add_child(btn_sup)

	# Sleek translucent red Attack button (Frying Pan)
	var btn_atk := Button.new()
	btn_atk.text = "挥锅"
	btn_atk.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_atk.position = Vector2(-175, -195)
	btn_atk.custom_minimum_size = Vector2(124, 124)
	btn_atk.add_theme_font_size_override("font_size", 24)
	btn_atk.add_theme_stylebox_override("normal", GameState.make_pop_style(Color(0.95, 0.26, 0.24, 0.78), Color(1.0, 0.65, 0.65, 0.85), 62, 4, 2))
	btn_atk.pressed.connect(func(): _perform_attack(false))
	GameState.make_juicy_button(btn_atk)
	canvas.add_child(btn_atk)


func _place_prop(kind: String, pos: Vector3, s: Vector3) -> void:
	var h := Node3D.new()
	h.position = pos
	map_root.add_child(h)
	var loaded := _try_glb(GLB_PATHS.get(kind, []))
	if loaded:
		_fit_height(loaded, s.y)
		h.add_child(loaded)
		return
	match kind:
		"island":
			var b := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(s.x, s.y * 0.72, s.z)
			b.mesh = bm
			b.position.y = s.y * 0.36
			b.material_override = _toy_mat(Color(0.35, 0.72, 0.90), 0.55)
			h.add_child(b)
			var t := MeshInstance3D.new()
			var tm := BoxMesh.new()
			tm.size = Vector3(s.x + 0.08, s.y * 0.30, s.z + 0.08)
			t.mesh = tm
			t.position.y = s.y * 0.85
			t.material_override = _toy_mat(Color(0.99, 0.82, 0.62), 0.45)
			h.add_child(t)
		"crate":
			var c := MeshInstance3D.new()
			var cm := BoxMesh.new()
			cm.size = s
			c.mesh = cm
			c.position.y = s.y * 0.5
			c.material_override = _toy_mat(Color(0.76, 0.46, 0.24), 0.75)
			h.add_child(c)
		"bush":
			var bu := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = s.x * 0.55
			sm.height = s.y
			bu.mesh = sm
			bu.position.y = s.y * 0.48
			bu.material_override = _toy_mat(Color(0.24, 0.72, 0.28), 0.75)
			h.add_child(bu)
		"pot":
			var p := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.62
			pm.bottom_radius = 0.52
			pm.height = 0.85
			p.mesh = pm
			p.position.y = 0.43
			p.material_override = _toy_mat(Color(1.0, 0.78, 0.14), 0.32, 0.35)
			h.add_child(p)


func _try_glb(paths: Array) -> Node3D:
	for p in paths:
		if ResourceLoader.exists(p):
			var sc := load(p) as PackedScene
			if sc:
				var inst := sc.instantiate()
				if inst is Node3D:
					return inst
	return null


func _fit_height(node: Node3D, desired_h: float) -> void:
	var aabb := _calc_aabb(node)
	if aabb.size.y > 0.001:
		var scale_f := desired_h / aabb.size.y
		node.scale = Vector3.ONE * scale_f
		node.position.y = -aabb.position.y * scale_f


func _calc_aabb(node: Node) -> AABB:
	var res := AABB()
	var first := true
	for c in node.get_children():
		if c is MeshInstance3D and c.mesh:
			var b: AABB = c.mesh.get_aabb()
			res = b if first else res.merge(b)
			first = false
		var sub := _calc_aabb(c)
		if sub.size != Vector3.ZERO:
			res = sub if first else res.merge(sub)
			first = false
	return res


func _toy_mat(col: Color, rough: float = 0.6, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m
