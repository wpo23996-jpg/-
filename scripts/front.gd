extends Control
# opening animation, main menu and level select
const K = preload("res://scripts/kitchen3d.gd")
const Save = preload("res://scripts/save.gd")
const UI: String = "res://assets/kitchen/ui3/"
const NAMES: Array = ["后厨", "冷库", "面包房", "后院", "宴会厅"]
static var seen_splash: bool = false
var font: Font
var vw: float = 1280.0
var bg: TextureRect
var page: Control
var t: float = 0.0
var stage: String = "splash"
var can_tap: bool = false
var tap_label: Label
var specks: Array = []
var auto: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Engine.time_scale = 1.0
	for a in OS.get_cmdline_user_args():
		if a == "--frontdemo":
			auto = true
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["PingFang SC", "Noto Sans CJK SC", "Microsoft YaHei", "sans-serif"])
	sf.font_weight = 800
	font = sf
	vw = get_viewport_rect().size.x
	var black := ColorRect.new()
	black.color = Color(0.05, 0.03, 0.02)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	bg = TextureRect.new()
	bg.texture = load(UI + "menu_bg.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.position = Vector2.ZERO
	bg.size = Vector2(vw, 720.0)
	bg.pivot_offset = bg.size * 0.5
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.03, 0.02, 0.42)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	# warm specks drifting up through the whole front end
	for i in 36:
		var sp := ColorRect.new()
		sp.color = Color(1.0, 0.85, 0.5, randf_range(0.15, 0.5))
		var sz: float = randf_range(3.0, 7.0)
		sp.size = Vector2(sz, sz)
		sp.rotation = 0.8
		sp.position = Vector2(randf() * vw, randf() * 720.0)
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(sp)
		specks.append([sp, randf_range(12.0, 40.0), randf() * TAU])
	page = Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(page)
	if seen_splash:
		_menu()
	else:
		_splash()


func _lbl(parent: Control, txt: String, rect: Rect2, size: int, col: Color = Color(1.0, 0.95, 0.8), outline: int = 10) -> Label:
	var l := Label.new()
	l.text = txt
	l.position = rect.position
	l.size = rect.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.2, 0.09, 0.03))
	l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _img(parent: Control, n: String, rect: Rect2) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = load(UI + n + ".png")
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.position = rect.position
	tr.size = rect.size
	tr.pivot_offset = rect.size * 0.5
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tr)
	return tr


func _btn(parent: Control, n: String, rect: Rect2, txt: String, size: int, cb: Callable) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = load(UI + n + ".png")
	if ResourceLoader.exists(UI + n + "_p.png"):
		b.texture_pressed = load(UI + n + "_p.png")
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.position = rect.position
	b.size = rect.size
	b.pivot_offset = rect.size * 0.5
	b.pressed.connect(cb)
	parent.add_child(b)
	_lbl(b, txt, Rect2(0, -4, rect.size.x, rect.size.y), size, Color(0.3, 0.16, 0.04), 0)
	return b


func _clear() -> void:
	for c in page.get_children():
		c.queue_free()


# ---------- opening: the kitchen fades up, the badge drops in, the name rises, then it waits for a tap
func _splash() -> void:
	stage = "splash"
	t = 0.0
	bg.modulate = Color(1, 1, 1, 0)
	bg.scale = Vector2(1.12, 1.12)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(bg, "modulate", Color(1, 1, 1, 1), 1.1)
	tw.tween_property(bg, "scale", Vector2(1.0, 1.0), 3.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var badge: TextureRect = _img(page, "app_icon", Rect2(vw * 0.5 - 120, 70, 240, 240))
	badge.scale = Vector2.ZERO
	badge.rotation = -0.5
	var tb := create_tween()
	tb.tween_interval(0.7)
	tb.tween_property(badge, "scale", Vector2(1.0, 1.0), 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tb.parallel().tween_property(badge, "rotation", 0.0, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var title: Label = _lbl(page, "后厨保卫战", Rect2(vw * 0.5 - 500, 380, 1000, 110), 92, Color(1.0, 0.86, 0.35), 18)
	title.modulate = Color(1, 1, 1, 0)
	var sub: Label = _lbl(page, "K I T C H E N    D E F E N S E", Rect2(vw * 0.5 - 500, 436, 1000, 50), 26, Color(1.0, 0.95, 0.85), 8)
	sub.modulate = Color(1, 1, 1, 0)
	var tt := create_tween()
	tt.tween_interval(1.3)
	tt.tween_property(title, "modulate", Color(1, 1, 1, 1), 0.5)
	tt.parallel().tween_property(title, "position:y", 320.0, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tt.tween_property(sub, "modulate", Color(1, 1, 1, 1), 0.5)
	tap_label = _lbl(page, "点击屏幕开始", Rect2(vw * 0.5 - 300, 580, 600, 60), 30)
	tap_label.modulate = Color(1, 1, 1, 0)


func _process(dt: float) -> void:
	t += dt
	for sp in specks:
		var n: ColorRect = sp[0]
		n.position.y -= sp[1] * dt
		n.position.x += sin(t * 0.9 + sp[2]) * 10.0 * dt
		if n.position.y < -10.0:
			n.position = Vector2(randf() * vw, 730.0)
	if stage == "splash":
		if t > 2.4:
			can_tap = true
			tap_label.modulate = Color(1, 1, 1, 0.55 + 0.45 * sin(t * 4.0))
		if auto and t > 4.0:
			_leave_splash()
	elif auto:
		if stage == "menu" and t > 3.0:
			_levels()
		elif stage == "levels" and t > 3.5:
			auto = false


func _unhandled_input(ev: InputEvent) -> void:
	if stage == "splash" and can_tap and ev is InputEventMouseButton and ev.pressed:
		_leave_splash()


func _leave_splash() -> void:
	seen_splash = true
	_menu()


# ---------- main menu
func _menu() -> void:
	_clear()
	stage = "menu"
	t = 0.0
	bg.modulate = Color(1, 1, 1, 1)
	bg.scale = Vector2(1, 1)
	_img(page, "app_icon", Rect2(vw * 0.5 - 60, 18, 120, 120))
	_lbl(page, "后厨保卫战", Rect2(vw * 0.5 - 400, 128, 800, 80), 58, Color(1.0, 0.86, 0.35), 14)
	var rows: Array = [
		["btn_yellow", "闯  关", "一关一个房间，守住奶酪", _levels],
		["btn_yellow", "挑战赛", "和三位对手同场比分  最好 %d 分" % int(Save.take("challenge")), _go.bind("challenge", 2)],
		["btn_yellow", "无尽模式", "看你能撑到第几波  最好第 %d 波" % int(Save.take("endless")), _go.bind("endless", 1)],
	]
	for i in rows.size():
		var y: float = 232.0 + i * 148.0
		var b: TextureButton = _btn(page, rows[i][0], Rect2(vw * 0.5 - 180, y, 360, 104), rows[i][1], 40, rows[i][3])
		var note: Label = _lbl(page, rows[i][2], Rect2(vw * 0.5 - 400, y + 98, 800, 34), 20, Color(1.0, 0.95, 0.85), 8)
		b.scale = Vector2(0.6, 0.6)
		b.modulate = Color(1, 1, 1, 0)
		note.modulate = Color(1, 1, 1, 0)
		var tw := create_tween()
		tw.tween_interval(0.12 * i)
		tw.tween_property(b, "scale", Vector2(1, 1), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(b, "modulate", Color(1, 1, 1, 1), 0.2)
		tw.tween_property(note, "modulate", Color(1, 1, 1, 1), 0.2)
	_lbl(page, "测试版", Rect2(vw - 150, 676, 140, 36), 18, Color(1, 1, 1, 0.7), 6)


# ---------- level select: one ticket per room
func _levels() -> void:
	_clear()
	stage = "levels"
	t = 0.0
	_lbl(page, "选一个房间", Rect2(vw * 0.5 - 400, 40, 800, 80), 50, Color(1.0, 0.86, 0.35), 14)
	var unlocked: int = int(Save.take("unlocked"))
	var stars: Array = Save.take("stars")
	var n: int = NAMES.size()
	var w: float = 214.0
	var x0: float = vw * 0.5 - (n * w + (n - 1) * 16.0) * 0.5
	for i in n:
		var x: float = x0 + i * (w + 16.0)
		var open: bool = i + 1 <= unlocked
		var card := Control.new()
		card.position = Vector2(x, 190.0)
		card.size = Vector2(w, 330.0)
		card.pivot_offset = card.size * 0.5
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.add_child(card)
		var b := TextureButton.new()
		b.texture_normal = load(UI + "panel.png")
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_SCALE
		b.size = card.size
		b.disabled = not open
		b.pressed.connect(_go.bind("story", i + 1))
		card.add_child(b)
		_lbl(card, "第 %d 关" % (i + 1), Rect2(0, 44, w, 40), 26, Color(0.35, 0.2, 0.08), 0)
		_lbl(card, NAMES[i], Rect2(0, 92, w, 60), 40, Color(0.25, 0.12, 0.04), 0)
		if open:
			for sidx in 3:
				_img(card, "ic_star" if sidx < int(stars[i]) else "ic_star_off", Rect2(w * 0.5 - 81 + sidx * 54, 190, 54, 54))
		else:
			_img(card, "ic_lock", Rect2(w * 0.5 - 45, 170, 90, 90))
			card.modulate = Color(0.7, 0.7, 0.7)
		card.scale = Vector2(0.7, 0.7)
		card.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_interval(0.07 * i)
		tw.tween_property(card, "scale", Vector2(1, 1), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(card, "modulate:a", 1.0, 0.2)
	_btn(page, "btn_yellow", Rect2(vw * 0.5 - 110, 580, 220, 80), "返  回", 30, _menu)


func _go(mode: String, level: int) -> void:
	K.mode = mode
	K.cur_level = level
	get_tree().change_scene_to_file("res://kitchen3d.tscn")
