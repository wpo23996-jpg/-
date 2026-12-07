extends Control

var hero_stage_root: Node3D
var hero_pivot: Node3D
var dragging_hero := false
var last_drag_x := 0.0
var mode_label: Label
var popup_layer: Control


func _ready() -> void:
	_build_background()
	_build_3d_hero_viewport()
	_build_hud()
	popup_layer = Control.new()
	popup_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	popup_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(popup_layer)


func _build_background() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/lobby_bg.gdshader")
	bg.material = mat
	add_child(bg)


func _build_3d_hero_viewport() -> void:
	var vpc := SubViewportContainer.new()
	vpc.stretch = true
	vpc.set_anchors_preset(Control.PRESET_FULL_RECT)
	vpc.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(vpc)

	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.size = Vector2i(1280, 720)
	vpc.add_child(vp)

	hero_stage_root = Node3D.new()
	vp.add_child(hero_stage_root)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.65, 0.78, 1.0)
	e.ambient_light_energy = 0.85
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 0.98
	env.environment = e
	hero_stage_root.add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 30, 0)
	sun.light_energy = 1.15
	hero_stage_root.add_child(sun)

	var cam := Camera3D.new()
	cam.fov = 34.0
	hero_stage_root.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.55, 4.4), Vector3(0, 1.0, 0), Vector3.UP)

	hero_pivot = Node3D.new()
	hero_stage_root.add_child(hero_pivot)
	_refresh_hero_model()


func _refresh_hero_model() -> void:
	for c in hero_pivot.get_children():
		c.queue_free()

	# Glowing cyan floor ring
	var ring := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.2, 2.2)
	ring.mesh = pm
	ring.position.y = 0.02
	var rmat := ShaderMaterial.new()
	rmat.shader = load("res://shaders/foot_ring.gdshader")
	ring.material_override = rmat
	hero_pivot.add_child(ring)

	var hero_info: Dictionary = GameState.HEROES.get(GameState.selected_hero_id, GameState.HEROES["mech_chef"])
	var glb_path: String = hero_info["glb"]
	if ResourceLoader.exists(glb_path):
		var sc := load(glb_path) as PackedScene
		if sc:
			var inst := sc.instantiate()
			if inst is Node3D:
				hero_pivot.add_child(inst)
				return

	# Clean stylized toy placeholder when .glb not yet uploaded
	var col: Color = hero_info["color"]
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.48
	cap.height = 1.55
	body.mesh = cap
	body.position.y = 0.80
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = col
	bmat.roughness = 0.42
	body.material_override = bmat
	hero_pivot.add_child(body)

	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.42
	head.mesh = sm
	head.position.y = 1.65
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(1.0, 0.84, 0.70)
	hmat.roughness = 0.5
	head.material_override = hmat
	hero_pivot.add_child(head)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging_hero = event.pressed
		last_drag_x = event.position.x
	elif event is InputEventMouseMotion and dragging_hero and hero_pivot:
		var dx: float = event.position.x - last_drag_x
		last_drag_x = event.position.x
		hero_pivot.rotate_y(dx * 0.012)


func _build_hud() -> void:
	# Top-left profile badge
	var prof := PanelContainer.new()
	prof.position = Vector2(28, 22)
	prof.custom_minimum_size = Vector2(250, 74)
	prof.add_theme_stylebox_override("panel", GameState.make_pop_style(Color(0.12, 0.24, 0.46), Color(0.06, 0.10, 0.18), 14, 4, 5))
	add_child(prof)
	var pl := Label.new()
	pl.text = "  %s   LV.%d" % [GameState.player_name, GameState.player_level]
	pl.add_theme_font_size_override("font_size", 22)
	prof.add_child(pl)

	# Top-right currency bar
	var top_r := HBoxContainer.new()
	top_r.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_r.position = Vector2(-380, 22)
	top_r.add_theme_constant_override("separation", 14)
	add_child(top_r)
	top_r.add_child(_make_currency_pill("奶酪 %d +" % GameState.cheese, Color(0.98, 0.78, 0.14)))
	top_r.add_child(_make_currency_pill("宝石 %d +" % GameState.gems, Color(0.75, 0.28, 0.96)))

	# Left vertical compact buttons
	var left_v := VBoxContainer.new()
	left_v.position = Vector2(28, 150)
	left_v.add_theme_constant_override("separation", 16)
	add_child(left_v)

	var b_hero := _make_side_btn("厨师", Color(0.95, 0.34, 0.30))
	b_hero.pressed.connect(_open_hero_picker)
	left_v.add_child(b_hero)

	var b_shop := _make_side_btn("商店", Color(0.98, 0.56, 0.16))
	b_shop.pressed.connect(func(): _show_toast("厨神商店：每日精选皮肤与盲盒已就绪"))
	left_v.add_child(b_shop)

	var b_forge := _make_side_btn("工坊", Color(0.62, 0.32, 0.94))
	b_forge.pressed.connect(func(): _show_toast("炮塔工坊：辣椒塔 / 蜂蜜塔可升至 5 级"))
	left_v.add_child(b_forge)

	# Squad '+' invite buttons
	for x_pos in [310, 880]:
		var inv := Button.new()
		inv.text = "+\n邀请"
		inv.position = Vector2(x_pos, 310)
		inv.custom_minimum_size = Vector2(92, 92)
		inv.add_theme_font_size_override("font_size", 20)
		inv.add_theme_stylebox_override("normal", GameState.make_pop_style(Color(0.10, 0.30, 0.68, 0.65), Color(0.55, 0.85, 1.0, 0.85), 46, 3, 2))
		inv.pressed.connect(func(): _show_toast("4人小队房间已开启：人数不足将自动补 AI 队友"))
		GameState.make_juicy_button(inv)
		add_child(inv)

	# Bottom-left Battle Pass banner
	var bp := Button.new()
	bp.text = "厨神通行证   Lv.%d" % GameState.pass_level
	bp.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bp.position = Vector2(28, -104)
	bp.custom_minimum_size = Vector2(270, 78)
	bp.add_theme_font_size_override("font_size", 24)
	bp.add_theme_color_override("font_color", Color(0.18, 0.10, 0.02))
	bp.add_theme_stylebox_override("normal", GameState.make_pop_style(Color(0.99, 0.82, 0.22), Color(0.12, 0.08, 0.04), 16, 4, 6))
	bp.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/zt_battle_pass.tscn"))
	GameState.make_juicy_button(bp)
	add_child(bp)

	# Bottom-right Mode card + Start Battle button
	var mode_btn := Button.new()
	mode_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	mode_btn.position = Vector2(-500, -104)
	mode_btn.custom_minimum_size = Vector2(220, 78)
	mode_btn.add_theme_stylebox_override("normal", GameState.make_pop_style(Color(0.14, 0.28, 0.56), Color(0.06, 0.10, 0.18), 16, 4, 6))
	mode_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/zt_mode_select.tscn"))
	GameState.make_juicy_button(mode_btn)
	add_child(mode_btn)

	mode_label = Label.new()
	mode_label.text = "灶台守卫战 (切换)" if GameState.selected_mode == "defense" else "奶酪争霸 (切换)"
	mode_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mode_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mode_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	mode_label.add_theme_font_size_override("font_size", 20)
	mode_btn.add_child(mode_label)

	var play_btn := Button.new()
	play_btn.text = "开始对战"
	play_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	play_btn.position = Vector2(-260, -108)
	play_btn.custom_minimum_size = Vector2(232, 84)
	play_btn.add_theme_font_size_override("font_size", 30)
	play_btn.add_theme_color_override("font_color", Color(0.15, 0.09, 0.02))
	play_btn.add_theme_stylebox_override("normal", GameState.make_pop_style(Color(1.0, 0.80, 0.12), Color(0.10, 0.08, 0.04), 18, 5, 7))
	play_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/zt_arena.tscn"))
	GameState.make_juicy_button(play_btn)
	add_child(play_btn)


func _make_currency_pill(txt: String, col: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(165, 52)
	p.add_theme_stylebox_override("panel", GameState.make_pop_style(Color(0.10, 0.16, 0.30), Color(0.05, 0.08, 0.15), 14, 3, 4))
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", col)
	p.add_child(l)
	return p


func _make_side_btn(txt: String, col: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(96, 86)
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_stylebox_override("normal", GameState.make_pop_style(col, Color(0.08, 0.10, 0.18), 16, 4, 6))
	GameState.make_juicy_button(b)
	return b


func _open_hero_picker() -> void:
	for c in popup_layer.get_children():
		c.queue_free()
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.55)
	popup_layer.add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -420
	panel.offset_right = 420
	panel.offset_top = -170
	panel.offset_bottom = 170
	panel.add_theme_stylebox_override("panel", GameState.make_pop_style(Color(0.10, 0.24, 0.56), Color(0.06, 0.10, 0.18), 20, 5, 8))
	dim.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 18)
	panel.add_child(vb)

	var title := Label.new()
	title.text = "选择出战厨师 (5人阵容)"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	vb.add_child(title)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 14)
	vb.add_child(hb)

	for hid in GameState.HEROES.keys():
		var h: Dictionary = GameState.HEROES[hid]
		var card := Button.new()
		card.text = "%s\n(%s)" % [h["name"], h["role"]]
		card.custom_minimum_size = Vector2(146, 140)
		card.add_theme_font_size_override("font_size", 16)
		card.add_theme_stylebox_override("normal", GameState.make_pop_style(h["color"], Color(0.08, 0.10, 0.18), 16, 4, 6))
		card.pressed.connect(func():
			GameState.selected_hero_id = hid
			GameState.save_data()
			_refresh_hero_model()
			dim.queue_free()
		)
		GameState.make_juicy_button(card)
		hb.add_child(card)

	var close_btn := Button.new()
	close_btn.text = "关闭"
	close_btn.custom_minimum_size = Vector2(140, 48)
	close_btn.pressed.connect(func(): dim.queue_free())
	vb.add_child(close_btn)

	panel.scale = Vector2(0.85, 0.85)
	var tw := create_tween()
	tw.tween_property(panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _show_toast(msg: String) -> void:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER_TOP)
	p.position = Vector2(-260, 110)
	p.custom_minimum_size = Vector2(520, 56)
	p.add_theme_stylebox_override("panel", GameState.make_pop_style(Color(0.10, 0.14, 0.24, 0.94), Color(1.0, 0.82, 0.20), 14, 3, 4))
	var l := Label.new()
	l.text = msg
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 20)
	p.add_child(l)
	popup_layer.add_child(p)
	var tw := create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.3)
	tw.tween_callback(p.queue_free)
