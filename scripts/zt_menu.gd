extends Control
# 灶台乱斗 level select: the pack's cover behind thirteen level plates.
const NAMES: Array = ["前厅入门竞技场", "烈焰烧烤竞技场", "食材加工工坊", "冰霜冷库竞技场", "中央料理竞技场", "地下酒窖迷宫", "焦糖甜品熔炉", "机械传送厨房", "终极御膳大殿", "首领挑战：鼠王角斗场", "中央抢奶酪 + 跨服偷袭", "主厨自由颠勺（厨神反击）", "无尽鼠潮 + 全球榜冲分"]


func _flat(col: Color, radius: int, border: Color, bw: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Engine.time_scale = 1.0
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["PingFang SC", "Noto Sans CJK SC", "Microsoft YaHei", "sans-serif"])
	sf.font_weight = 800
	var bg := TextureRect.new()
	bg.texture = load("res://assets/zt/cover.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0.08, 0.04, 0.12, 0.62)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var title := Label.new()
	title.text = "灶台乱斗"
	title.add_theme_font_override("font", sf)
	title.add_theme_font_size_override("font_size", 76)
	title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.3))
	title.add_theme_color_override("font_outline_color", Color(0.16, 0.08, 0.05))
	title.add_theme_constant_override("outline_size", 18)
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 26
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 130
	add_child(center)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	center.add_child(grid)
	var cream := Color(0.96, 0.9, 0.72)
	var slate := Color(0.23, 0.24, 0.3)
	for i in NAMES.size():
		var b := Button.new()
		b.text = "%d\n%s" % [i + 1, NAMES[i]]
		b.custom_minimum_size = Vector2(226, 118)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_override("font", sf)
		b.add_theme_font_size_override("font_size", 21)
		var special: bool = i >= 9
		for st in ["normal", "hover", "pressed"]:
			var col: Color = (Color(1.0, 0.8, 0.45) if special else cream)
			b.add_theme_stylebox_override(st, _flat(col.darkened(0.15) if st == "pressed" else col, 18, slate, 6))
		for st in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(st, Color(0.3, 0.16, 0.1))
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_pick.bind(i + 1))
		grid.add_child(b)


func _pick(n: int) -> void:
	Engine.set_meta("zt_level", n)
	get_tree().change_scene_to_file("res://zt_game.tscn")
