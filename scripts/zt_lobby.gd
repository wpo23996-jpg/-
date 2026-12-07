extends Control

# Original 3D lobby for Zaotai Brawl. Existing stage select and gameplay remain separate.
const CHEF_SCENE := "res://assets/zt/chef.glb"
const CAT_SCENE := "res://assets/kitchen/m/cat_walk.glb"
const SELECT_SCENE := "res://zt_select.tscn"
const GAME_SCENE := "res://zt_game.tscn"

var font: Font
var _notice: Label
var _hero_root: Node3D
var _cat_root: Node3D
var _viewport: SubViewport

const C_BG := Color("211b2b")
const C_PANEL := Color("292337")
const C_PANEL_2 := Color("393047")
const C_GOLD := Color("e7b85a")
const C_CREAM := Color("fff0d2")
const C_MUTED := Color("c9bda9")
const C_RED := Color("c94b3f")

func _ready() -> void:
	Engine.time_scale = 1.0
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["PingFang SC", "Noto Sans CJK SC", "Microsoft YaHei", "sans-serif"])
	sf.font_weight = 700
	font = sf
	_build_3d_backdrop()
	_build_hud()

func _build_3d_backdrop() -> void:
	var container := SubViewportContainer.new()
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(container)
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(1280, 720)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.transparent_bg = false
	container.add_child(_viewport)

	var world := Node3D.new()
	world.name = "KitchenLobbyWorld"
	_viewport.add_child(world)
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("24243b")
	sky_mat.sky_horizon_color = Color("8b5140")
	sky_mat.ground_bottom_color = Color("211b27")
	sky_mat.ground_horizon_color = Color("624033")
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c8a58a")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env_node.environment = env
	world.add_child(env_node)

	var camera := Camera3D.new()
	camera.position = Vector3(0, 2.95, 7.35)
	camera.fov = 43.0
	camera.look_at(Vector3(0, 1.1, -0.1), Vector3.UP)
	world.add_child(camera)
	camera.current = true

	_add_light(world, Vector3(-3.2, 5.0, 3.2), Color("ffd59a"), 1050.0, 8.5)
	_add_light(world, Vector3(3.4, 3.8, -1.4), Color("ff8b43"), 720.0, 6.0)
	_add_light(world, Vector3(-4.5, 2.8, -1.8), Color("8d9be9"), 360.0, 5.0)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -25, 0)
	sun.light_color = Color("ffe0b2")
	sun.light_energy = 0.7
	world.add_child(sun)

	# Floor and rear wall: restrained materials, readable perspective, no busy decoration.
	_box(world, Vector3(0, -0.18, 0), Vector3(14, 0.32, 12), Color("49333a"))
	for z in range(-4, 5):
		_box(world, Vector3(0, 0.002, float(z) + 0.5), Vector3(13.8, 0.012, 0.018), Color("8a6252"))
	for x in range(-6, 7):
		_box(world, Vector3(float(x) + 0.5, 0.003, 0.0), Vector3(0.018, 0.012, 9.8), Color("8a6252"))
	_box(world, Vector3(0, 2.2, -3.5), Vector3(14, 4.7, 0.38), Color("302737"))
	_box(world, Vector3(0, 4.55, -3.25), Vector3(14, 0.18, 0.7), Color("583a35"))

	# Back counter, shelves and warm brick oven.
	_box(world, Vector3(2.9, 0.78, -2.65), Vector3(5.2, 0.22, 1.05), Color("8b5234"))
	_box(world, Vector3(2.9, 0.39, -2.65), Vector3(4.9, 0.72, 0.82), Color("4a3030"))
	_box(world, Vector3(2.9, 1.5, -3.0), Vector3(4.8, 0.12, 0.45), Color("a36a3f"))
	_box(world, Vector3(4.0, 2.45, -3.15), Vector3(2.15, 2.0, 0.45), Color("7a3e32"))
	_box(world, Vector3(4.0, 2.35, -2.88), Vector3(1.55, 1.22, 0.12), Color("241c2a"))
	var oven_glow := _sphere(world, Vector3(4.0, 1.95, -2.72), Vector3(0.52, 0.55, 0.16), Color("ff8b32"), true)
	var oven_core := _sphere(world, Vector3(4.0, 1.85, -2.60), Vector3(0.26, 0.32, 0.1), Color("ffd05b"), true)
	_box(world, Vector3(4.0, 1.64, -2.75), Vector3(1.9, 0.16, 0.5), Color("b77a42"))

	# Left side: a few hanging copper pans, intentionally kept in the background.
	_box(world, Vector3(-3.6, 3.2, -3.12), Vector3(3.1, 0.10, 0.18), Color("a97849"))
	for i in range(3):
		var px := -4.6 + float(i) * 0.92
		_box(world, Vector3(px, 2.78, -3.12), Vector3(0.035, 0.72, 0.035), Color("b98a55"))
		_cylinder(world, Vector3(px, 2.32, -3.10), 0.34 - float(i) * 0.035, 0.08, Color("a96a3e"), 24)
		_cylinder(world, Vector3(px, 2.37, -3.10), 0.25 - float(i) * 0.03, 0.035, Color("d49a57"), 24)

	# Foreground island and a low brass presentation plinth for the hero.
	_box(world, Vector3(0, 0.42, 1.55), Vector3(8.5, 0.58, 1.15), Color("57352f"))
	_box(world, Vector3(0, 0.73, 1.55), Vector3(8.65, 0.12, 1.22), Color("b27a42"))
	_cylinder(world, Vector3(-0.55, 0.94, 0.15), 1.38, 0.28, Color("6d3f38"), 48)
	_cylinder(world, Vector3(-0.55, 1.10, 0.15), 1.31, 0.08, Color("d4a052"), 48)
	_cylinder(world, Vector3(-0.55, 1.16, 0.15), 1.22, 0.045, Color("6a3d39"), 48)

	# Real supplied GLB character models with their own embedded animations.
	var chef_pack := load(CHEF_SCENE) as PackedScene
	if chef_pack != null:
		_hero_root = chef_pack.instantiate() as Node3D
		if _hero_root != null:
			_hero_root.position = Vector3(-0.55, 1.18, 0.12)
			_hero_root.rotation.y = PI
			_hero_root.scale = Vector3.ONE * 1.05
			world.add_child(_hero_root)
			_play_animation(_hero_root, "idle")
	var cat_pack := load(CAT_SCENE) as PackedScene
	if cat_pack != null:
		_cat_root = cat_pack.instantiate() as Node3D
		if _cat_root != null:
			_cat_root.position = Vector3(1.15, 1.18, 0.35)
			_cat_root.rotation.y = PI
			_cat_root.scale = Vector3.ONE * 0.62
			world.add_child(_cat_root)
			_play_animation(_cat_root, "walk", 0.28)

	# Small ingredient silhouettes add kitchen identity without competing with the hero.
	_sphere(world, Vector3(-4.3, 0.95, 1.45), Vector3(0.28, 0.22, 0.25), Color("bd4937"))
	_sphere(world, Vector3(-3.9, 0.94, 1.42), Vector3(0.25, 0.20, 0.22), Color("d65b3f"))
	_sphere(world, Vector3(4.4, 0.98, 1.35), Vector3(0.5, 0.28, 0.36), Color("e8b94e"))

func _add_light(parent: Node3D, at: Vector3, tint: Color, energy: float, radius: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = tint
	light.light_energy = energy / 1000.0
	light.omni_range = radius
	light.shadow_enabled = true
	parent.add_child(light)

func _mat(color: Color, metallic: float = 0.0, roughness: float = 0.78, emission: Color = Color.BLACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	if emission != Color.BLACK:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = 1.1
	return m

func _box(parent: Node3D, at: Vector3, dimensions: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	mi.mesh = mesh
	mi.position = at
	mi.material_override = _mat(color)
	parent.add_child(mi)
	return mi

func _sphere(parent: Node3D, at: Vector3, dimensions: Vector3, color: Color, glow: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mi.mesh = mesh
	mi.position = at
	mi.scale = dimensions * 2.0
	mi.material_override = _mat(color, 0.0, 0.45, color if glow else Color.BLACK)
	parent.add_child(mi)
	return mi

func _cylinder(parent: Node3D, at: Vector3, radius: float, height: float, color: Color, sides: int = 32) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	mi.mesh = mesh
	mi.position = at
	mi.material_override = _mat(color, 0.55, 0.34)
	parent.add_child(mi)
	return mi

func _play_animation(root: Node, animation_name: String, speed: float = 1.0) -> void:
	for child in root.find_children("*", "AnimationPlayer", true, false):
		var player := child as AnimationPlayer
		if player != null and player.has_animation(animation_name):
			player.speed_scale = speed
			player.play(animation_name)
			return

func _build_hud() -> void:
	var hud := Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(hud)

	# Top left player identity and progress.
	var profile := _panel(hud, Rect2(22, 18, 264, 68), C_PANEL, C_GOLD, 15)
	var avatar := _label(profile, "厨", 28, C_CREAM, true)
	avatar.position = Vector2(12, 8)
	avatar.size = Vector2(48, 48)
	avatar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	avatar.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var player := _label(profile, "主厨队长", 18, C_CREAM, true)
	player.position = Vector2(70, 9)
	player.size = Vector2(175, 24)
	var level := _label(profile, "Lv.12", 12, C_MUTED)
	level.position = Vector2(70, 35)
	level.size = Vector2(38, 18)
	var xp_bg := _panel(profile, Rect2(112, 39, 126, 10), Color("171522"), Color("171522"), 5)
	var xp := ColorRect.new()
	xp.color = C_GOLD
	xp.position = Vector2(0, 0)
	xp.size = Vector2(78, 10)
	xp_bg.add_child(xp)

	# Resource counters are compact, consistent and aligned.
	var resources := HBoxContainer.new()
	resources.position = Vector2(690, 20)
	resources.size = Vector2(500, 54)
	resources.add_theme_constant_override("separation", 10)
	hud.add_child(resources)
	resources.add_child(_resource_chip("◆", "999", Color("b56aff")))
	resources.add_child(_resource_chip("●", "23,189", C_GOLD))
	resources.add_child(_resource_chip("✦", "180/180", Color("8dcf62")))
	var settings := _small_icon(hud, "⚙", Rect2(1192, 20, 58, 54))
	settings.pressed.connect(func(): _show_notice("设置面板将在下一步接入。"))

	# Side navigation: only three high-priority items per side.
	var left := VBoxContainer.new()
	left.position = Vector2(22, 202)
	left.size = Vector2(86, 330)
	left.add_theme_constant_override("separation", 12)
	hud.add_child(left)
	left.add_child(_nav_button("▣", "商店"))
	left.add_child(_nav_button("▤", "图鉴"))
	left.add_child(_nav_button("☷", "任务"))
	var right := VBoxContainer.new()
	right.position = Vector2(1170, 202)
	right.size = Vector2(88, 330)
	right.add_theme_constant_override("separation", 12)
	hud.add_child(right)
	right.add_child(_nav_button("♟", "好友"))
	right.add_child(_nav_button("★", "排行"))
	right.add_child(_nav_button("✉", "邮件"))

	# Bottom left progression, quiet and low-profile.
	var progress := _panel(hud, Rect2(24, 628, 300, 66), C_PANEL, Color("75543d"), 13)
	var progress_title := _label(progress, "本周厨艺通行证", 15, C_CREAM, true)
	progress_title.position = Vector2(14, 8)
	progress_title.size = Vector2(180, 22)
	var progress_bg := _panel(progress, Rect2(14, 39, 270, 12), Color("171522"), Color("171522"), 6)
	var progress_fill := ColorRect.new()
	progress_fill.color = C_GOLD
	progress_fill.size = Vector2(112, 12)
	progress_bg.add_child(progress_fill)
	var progress_count := _label(progress, "320 / 1000", 11, C_MUTED)
	progress_count.position = Vector2(208, 8)
	progress_count.size = Vector2(75, 22)
	progress_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	# Event strip between mode navigation and the main CTA.
	var event := _panel(hud, Rect2(354, 620, 390, 76), C_PANEL, Color("6e536f"), 14)
	var gem := _label(event, "✦", 34, Color("c18bff"), true)
	gem.position = Vector2(16, 13)
	gem.size = Vector2(48, 48)
	var event_title := _label(event, "限时厨房挑战", 17, C_CREAM, true)
	event_title.position = Vector2(74, 12)
	event_title.size = Vector2(190, 25)
	var event_sub := _label(event, "完成订单，领取稀有食材奖励", 12, C_MUTED)
	event_sub.position = Vector2(74, 39)
	event_sub.size = Vector2(285, 20)

	# Main CTA. It leads to the existing stage select scene; gameplay remains unchanged.
	var battle := _button(hud, "出战", Rect2(920, 610, 330, 88), true)
	battle.pressed.connect(func(): get_tree().change_scene_to_file(SELECT_SCENE))
	var modes := HBoxContainer.new()
	modes.position = Vector2(352, 530)
	modes.size = Vector2(520, 64)
	modes.add_theme_constant_override("separation", 10)
	hud.add_child(modes)
	modes.add_child(_mode_button("主线战役", true))
	modes.add_child(_mode_button("首领挑战", false))
	modes.add_child(_mode_button("无尽鼠潮", false))

	_notice = _label(hud, "", 15, C_CREAM, true)
	_notice.position = Vector2(420, 98)
	_notice.size = Vector2(440, 32)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.visible = false

func _panel(parent: Control, rect: Rect2, fill: Color, border: Color, radius: int) -> Panel:
	var p := Panel.new()
	p.position = rect.position
	p.size = rect.size
	p.custom_minimum_size = rect.size
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	style.shadow_color = Color(0, 0, 0, 0.32)
	style.shadow_size = 5
	style.shadow_offset = Vector2(0, 3)
	p.add_theme_stylebox_override("panel", style)
	parent.add_child(p)
	return p

func _label(parent: Control, text_value: String, font_size: int, color: Color, outline: bool = false) -> Label:
	var l := Label.new()
	l.text = text_value
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if outline:
		l.add_theme_color_override("font_outline_color", Color("1a1420"))
		l.add_theme_constant_override("outline_size", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _resource_chip(symbol: String, amount: String, tint: Color) -> Control:
	var chip := PanelContainer.new()
	chip.custom_minimum_size = Vector2(150, 48)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("292337")
	style.border_color = Color("62516a")
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	chip.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	chip.add_child(row)
	var icon := Label.new()
	icon.text = symbol
	icon.add_theme_font_size_override("font_size", 21)
	icon.add_theme_color_override("font_color", tint)
	row.add_child(icon)
	var value := Label.new()
	value.text = amount
	value.add_theme_font_override("font", font)
	value.add_theme_font_size_override("font_size", 15)
	value.add_theme_color_override("font_color", C_CREAM)
	row.add_child(value)
	var plus := Label.new()
	plus.text = "+"
	plus.add_theme_font_size_override("font_size", 19)
	plus.add_theme_color_override("font_color", C_GOLD)
	row.add_child(plus)
	return chip

func _small_icon(parent: Control, caption: String, rect: Rect2) -> Button:
	var b := Button.new()
	b.text = caption
	b.position = rect.position
	b.size = rect.size
	b.add_theme_font_size_override("font_size", 25)
	b.add_theme_color_override("font_color", C_CREAM)
	b.add_theme_stylebox_override("normal", _button_style(C_PANEL_2, C_GOLD, 12))
	b.add_theme_stylebox_override("hover", _button_style(Color("50415f"), C_GOLD, 12))
	b.focus_mode = Control.FOCUS_NONE
	parent.add_child(b)
	return b

func _nav_button(symbol: String, caption: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(84, 94)
	b.text = symbol + "\n" + caption
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", C_CREAM)
	b.add_theme_stylebox_override("normal", _button_style(C_PANEL, Color("65546d"), 13))
	b.add_theme_stylebox_override("hover", _button_style(Color("44384e"), C_GOLD, 13))
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): _show_notice(caption + "功能入口已预留。"))
	return b

func _mode_button(caption: String, active: bool) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(164, 58)
	b.text = caption
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", Color("34202a") if active else C_CREAM)
	b.add_theme_stylebox_override("normal", _button_style(C_GOLD if active else C_PANEL, C_GOLD if active else Color("65546d"), 12))
	b.add_theme_stylebox_override("hover", _button_style(Color("f1cb78") if active else Color("44384e"), C_GOLD, 12))
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): _show_notice(caption + "模式将在模式页选择。"))
	return b

func _button(parent: Control, caption: String, rect: Rect2, primary: bool) -> Button:
	var b := Button.new()
	b.position = rect.position
	b.size = rect.size
	b.text = caption
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 30 if primary else 18)
	b.add_theme_color_override("font_color", Color("34202a") if primary else C_CREAM)
	b.add_theme_color_override("font_hover_color", Color("241b25"))
	b.add_theme_stylebox_override("normal", _button_style(C_RED if primary else C_PANEL, C_GOLD if primary else Color("65546d"), 17))
	b.add_theme_stylebox_override("hover", _button_style(Color("e05b4d") if primary else Color("44384e"), Color("ffe0a0"), 17))
	b.add_theme_stylebox_override("pressed", _button_style(Color("a93c37") if primary else Color("211b2b"), C_GOLD, 17))
	b.focus_mode = Control.FOCUS_NONE
	parent.add_child(b)
	return b

func _button_style(fill: Color, border: Color, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 4
	s.shadow_offset = Vector2(0, 3)
	return s

func _show_notice(message: String) -> void:
	if _notice == null:
		return
	_notice.text = message
	_notice.visible = true
	get_tree().create_timer(2.0).timeout.connect(func():
		if is_instance_valid(_notice):
			_notice.visible = false
	)
