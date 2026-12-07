extends Control

const NAMES: Array[String] = [
	"前厅入门竞技场", "烈焰烧烤竞技场", "食材加工工坊", "冰霜冷库竞技场",
	"中央料理竞技场", "地下酒窖迷宫", "焦糖甜品熔炉", "机械传送厨房",
	"终极御膳大殿", "首领挑战：鼠王角斗场", "中央抢奶酪 + 跨服偷袭",
	"主厨自由颠勺（厨神反击）", "无尽鼠潮 + 全球榜冲分"
]
const FEATURES: Array[String] = [
	"熟悉建造、移动与挥锅", "火焰机关与爆炸木桶", "多种食材路线交错",
	"冰面减速与多入口防守", "中央交汇，考验炮塔布局", "多路鼠群围攻奶酪",
	"甜品机关与狭窄通道", "齿轮改变鼠群行进路线", "多路线终极防线",
	"迎战鼠王，集中火力", "守住奶酪并阻止偷袭", "只靠主厨动作反击",
	"无限波次，挑战最高纪录"
]
const SAVE_PATH := "user://zt_save.cfg"
var unlocked_level: int = 1
var stars: Array[int] = []
var font: Font
var overlay: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Engine.time_scale = 1.0
	_load_progress()
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["PingFang SC", "Noto Sans CJK SC", "Microsoft YaHei", "sans-serif"])
	sf.font_weight = 800
	font = sf
	var bg := TextureRect.new()
	bg.texture = load("res://assets/zt/cover.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0.055, 0.035, 0.06, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var header := Control.new()
	header.set_anchors_preset(Control.PRESET_TOP_WIDE)
	header.offset_top = 72
	header.offset_bottom = 166
	add_child(header)
	var title := Label.new()
	title.text = "灶台乱斗"
	title.add_theme_font_override("font", font)
	var narrow := get_viewport_rect().size.x < 800.0
	title.add_theme_font_size_override("font_size", 40 if narrow else 56)
	title.add_theme_color_override("font_color", Color(1.0, 0.83, 0.28))
	title.add_theme_color_override("font_outline_color", Color(0.12, 0.06, 0.04))
	title.add_theme_constant_override("outline_size", 10)
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.position = Vector2(-250 if not narrow else -190, 0)
	title.size = Vector2(500 if not narrow else 380, 62)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_child(title)

	var guide := _button("? 玩法指南", Vector2(150, 54))
	if narrow:
		guide.set_anchors_preset(Control.PRESET_CENTER_TOP)
		guide.position = Vector2(-174, 70)
	else:
		guide.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		guide.position = Vector2(-174, 10)
	guide.pressed.connect(_show_guide)
	header.add_child(guide)
	var unlock := _button("解锁全关（测试）", Vector2(190, 54))
	if narrow:
		unlock.set_anchors_preset(Control.PRESET_CENTER_TOP)
		unlock.position = Vector2(4, 70)
	else:
		unlock.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		unlock.position = Vector2(-378, 10)
	unlock.pressed.connect(_unlock_all)
	header.add_child(unlock)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 28
	scroll.offset_top = 178
	scroll.offset_right = -28
	scroll.offset_bottom = -24
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var grid := GridContainer.new()
	var vw := get_viewport_rect().size.x
	grid.columns = 3 if vw >= 1000.0 else (2 if vw >= 650.0 else 1)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	scroll.add_child(grid)
	for i in range(NAMES.size()):
		grid.add_child(_level_card(i + 1))


func _load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		unlocked_level = clampi(int(cfg.get_value("progress", "unlocked", 1)), 1, 13)
		var saved: Variant = cfg.get_value("progress", "stars", [])
		stars.clear()
		for s in saved:
			stars.append(int(s))
	while stars.size() < 13:
		stars.append(0)


func _save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "unlocked", unlocked_level)
	cfg.set_value("progress", "stars", stars)
	cfg.save(SAVE_PATH)


func _button(caption: String, minimum: Vector2) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size = minimum
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_color_override("font_color", Color(0.24, 0.12, 0.07))
	b.add_theme_color_override("font_hover_color", Color(0.12, 0.08, 0.04))
	for state in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1.0, 0.82, 0.43) if state != "pressed" else Color(0.86, 0.61, 0.29)
		sb.set_corner_radius_all(13)
		sb.set_border_width_all(3)
		sb.border_color = Color(0.24, 0.12, 0.07)
		b.add_theme_stylebox_override(state, sb)
	b.focus_mode = Control.FOCUS_NONE
	return b


func _level_card(n: int) -> Control:
	var unlocked := n <= unlocked_level
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(280, 214)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.095, 0.075, 0.94) if unlocked else Color(0.09, 0.085, 0.09, 0.92)
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(3)
	sb.border_color = Color(0.95, 0.72, 0.3) if unlocked else Color(0.38, 0.36, 0.34)
	card.add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	card.add_child(col)
	var preview := TextureRect.new()
	preview.custom_minimum_size = Vector2(264, 112)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	preview.texture = load("res://assets/zt/map%02d_v2.jpg" % n)
	preview.modulate = Color.WHITE if unlocked else Color(0.38, 0.38, 0.4)
	col.add_child(preview)
	var heading := Label.new()
	heading.text = "第 %02d 关  ·  %s" % [n, NAMES[n - 1]]
	heading.add_theme_font_override("font", font)
	heading.add_theme_font_size_override("font_size", 17)
	heading.add_theme_color_override("font_color", Color(1.0, 0.86, 0.52) if unlocked else Color(0.65, 0.63, 0.62))
	heading.clip_text = true
	col.add_child(heading)
	var feature := Label.new()
	feature.text = FEATURES[n - 1]
	feature.add_theme_font_override("font", font)
	feature.add_theme_font_size_override("font_size", 13)
	feature.add_theme_color_override("font_color", Color(0.91, 0.86, 0.76))
	col.add_child(feature)
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_SPACE_BETWEEN
	col.add_child(footer)
	var rating := Label.new()
	rating.text = "★".repeat(stars[n - 1]) + "☆".repeat(3 - stars[n - 1])
	rating.add_theme_font_size_override("font_size", 20)
	rating.add_theme_color_override("font_color", Color(1.0, 0.76, 0.18))
	footer.add_child(rating)
	var state := Label.new()
	state.text = "可挑战" if unlocked else "🔒 未解锁"
	state.add_theme_font_override("font", font)
	state.add_theme_font_size_override("font_size", 13)
	state.add_theme_color_override("font_color", Color(0.63, 0.95, 0.55) if unlocked else Color(0.75, 0.72, 0.7))
	footer.add_child(state)
	var hit := Button.new()
	hit.text = ""
	hit.flat = true
	hit.set_anchors_preset(Control.PRESET_FULL_RECT)
	hit.focus_mode = Control.FOCUS_NONE
	hit.pressed.connect(_pick.bind(n))
	card.add_child(hit)
	return card


func _pick(n: int) -> void:
	if n > unlocked_level:
		_show_notice("这一关尚未解锁，先完成前面的关卡吧！")
		return
	Engine.set_meta("zt_level", n)
	get_tree().change_scene_to_file("res://zt_game.tscn")


func _unlock_all() -> void:
	unlocked_level = 13
	_save_progress()
	get_tree().reload_current_scene()


func _show_notice(message: String) -> void:
	var popup := AcceptDialog.new()
	popup.dialog_text = message
	popup.title = "灶台乱斗"
	add_child(popup)
	popup.popup_centered()


func _show_guide() -> void:
	if overlay != null:
		overlay.queue_free()
	overlay = ColorRect.new()
	overlay.color = Color(0.025, 0.02, 0.025, 0.82)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 360)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-260, -180)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.18, 0.12, 0.09)
	sb.set_border_width_all(4)
	sb.border_color = Color(1.0, 0.75, 0.28)
	sb.set_corner_radius_all(22)
	panel.add_theme_stylebox_override("panel", sb)
	overlay.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 15)
	panel.add_child(col)
	var heading := Label.new()
	heading.text = "30 秒上手指南"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_override("font", font)
	heading.add_theme_font_size_override("font_size", 30)
	heading.add_theme_color_override("font_color", Color(1.0, 0.82, 0.34))
	col.add_child(heading)
	var body := Label.new()
	body.text = "① 造塔防守：点击道路旁的空地，建造辣椒、肉丸或蜂蜜炮塔。\n\n② 元素连携：蜂蜜减速鼠群，辣椒持续灼烧；肉丸负责重击，合理搭配守住奶酪。\n\n③ 主厨动作：左手拖动屏幕控制移动，右手点击平底锅挥击。靠近木箱可敲碎并获得奶酪。"
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_override("font", font)
	body.add_theme_font_size_override("font_size", 18)
	body.add_theme_color_override("font_color", Color(0.97, 0.91, 0.79))
	col.add_child(body)
	var close := _button("开始战斗", Vector2(180, 48))
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func(): overlay.queue_free(); overlay = null)
	col.add_child(close)
