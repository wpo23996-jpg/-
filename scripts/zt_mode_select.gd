extends Control

var cards_box: HBoxContainer


func _ready() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/lobby_bg.gdshader")
	bg.material = mat
	add_child(bg)

	var back := Button.new()
	back.text = "← 返回大厅"
	back.position = Vector2(28, 24)
	back.custom_minimum_size = Vector2(150, 56)
	back.add_theme_font_size_override("font_size", 20)
	back.add_theme_stylebox_override("normal", GameState.make_pop_style(Color(0.14, 0.28, 0.56), Color(0.06, 0.10, 0.18), 14, 4, 5))
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/zt_main_lobby.tscn"))
	GameState.make_juicy_button(back)
	add_child(back)

	var tabs := HBoxContainer.new()
	tabs.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tabs.position = Vector2(-240, 24)
	tabs.add_theme_constant_override("separation", 20)
	add_child(tabs)

	var t1 := _make_tab("灶台守卫战 (动作塔防)", "defense", Color(0.20, 0.74, 0.96))
	var t2 := _make_tab("奶酪争霸 (缩圈乱斗)", "cheese_rush", Color(0.76, 0.30, 0.96))
	tabs.add_child(t1)
	tabs.add_child(t2)

	var scroll := ScrollContainer.new()
	scroll.position = Vector2(60, 140)
	scroll.size = Vector2(1160, 440)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	cards_box = HBoxContainer.new()
	cards_box.add_theme_constant_override("separation", 26)
	scroll.add_child(cards_box)

	_populate_cards()


func _make_tab(txt: String, mode_id: String, col: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(230, 58)
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_stylebox_override("normal", GameState.make_pop_style(col, Color(0.08, 0.10, 0.18), 16, 4, 5))
	b.pressed.connect(func():
		GameState.selected_mode = mode_id
		GameState.save_data()
		_populate_cards()
	)
	GameState.make_juicy_button(b)
	return b


func _populate_cards() -> void:
	for c in cards_box.get_children():
		c.queue_free()

	var count := 6 if GameState.selected_mode == "defense" else 3
	var mode_title := "灶台守卫战" if GameState.selected_mode == "defense" else "奶酪争霸"
	var accent := Color(0.24, 0.72, 0.98) if GameState.selected_mode == "defense" else Color(0.86, 0.42, 0.98)

	for i in range(1, count + 1):
		var card := Button.new()
		card.custom_minimum_size = Vector2(260, 360)
		card.text = "%s\n第 %d 关\n\n★★★\n4人联机 / 单人\n\n[ 点击出战 ]" % [mode_title, i]
		card.add_theme_font_size_override("font_size", 22)
		card.add_theme_stylebox_override("normal", GameState.make_pop_style(accent, Color(0.08, 0.10, 0.18), 22, 5, 8))
		card.pressed.connect(func():
			GameState.selected_stage = i
			GameState.save_data()
			get_tree().change_scene_to_file("res://scenes/zt_arena.tscn")
		)
		GameState.make_juicy_button(card)
		cards_box.add_child(card)
