extends Control


func _ready() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/lobby_bg.gdshader")
	bg.material = mat
	add_child(bg)

	var back := Button.new()
	back.text = "← 返回"
	back.position = Vector2(28, 24)
	back.custom_minimum_size = Vector2(130, 56)
	back.add_theme_font_size_override("font_size", 22)
	back.add_theme_stylebox_override("normal", GameState.make_pop_style(Color(0.14, 0.28, 0.56), Color(0.06, 0.10, 0.18), 14, 4, 5))
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/zt_main_lobby.tscn"))
	GameState.make_juicy_button(back)
	add_child(back)

	var title := Label.new()
	title.text = "厨神通行证  Lv.%d / 30" % GameState.pass_level
	title.position = Vector2(180, 28)
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.25))
	add_child(title)

	var scroll := ScrollContainer.new()
	scroll.position = Vector2(40, 120)
	scroll.size = Vector2(1200, 440)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)
	scroll.add_child(hbox)

	for lv in [1, 5, 10, 15, 20, 25, 30]:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 14)
		hbox.add_child(col)

		var deluxe_txt := "豪华 Lv.%d\n%s" % [lv, "星际机甲主厨" if lv == 30 else "颠勺盲盒 / 宝石"]
		var d_card := Button.new()
		d_card.text = deluxe_txt
		d_card.custom_minimum_size = Vector2(180, 165)
		d_card.add_theme_font_size_override("font_size", 18)
		d_card.add_theme_color_override("font_color", Color(0.16, 0.10, 0.02))
		d_card.add_theme_stylebox_override("normal", GameState.make_pop_style(Color(1.0, 0.82, 0.18), Color(0.12, 0.08, 0.04), 16, 4, 6))
		GameState.make_juicy_button(d_card)
		col.add_child(d_card)

		var f_card := Button.new()
		f_card.text = "免费 Lv.%d\n奶酪 x%d" % [lv, lv * 50]
		f_card.custom_minimum_size = Vector2(180, 165)
		f_card.add_theme_font_size_override("font_size", 18)
		f_card.add_theme_stylebox_override("normal", GameState.make_pop_style(Color(0.16, 0.72, 0.96), Color(0.08, 0.10, 0.18), 16, 4, 6))
		GameState.make_juicy_button(f_card)
		col.add_child(f_card)

	var act := Button.new()
	act.text = "已激活豪华通行证" if GameState.pass_deluxe else "激活豪华通行证 (测试免费)"
	act.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	act.position = Vector2(-340, -96)
	act.custom_minimum_size = Vector2(300, 72)
	act.add_theme_font_size_override("font_size", 22)
	act.add_theme_color_override("font_color", Color(0.16, 0.10, 0.02))
	act.add_theme_stylebox_override("normal", GameState.make_pop_style(Color(1.0, 0.82, 0.16), Color(0.12, 0.08, 0.04), 16, 4, 6))
	act.pressed.connect(func():
		GameState.pass_deluxe = true
		GameState.save_data()
		act.text = "已激活豪华通行证"
	)
	GameState.make_juicy_button(act)
	add_child(act)
