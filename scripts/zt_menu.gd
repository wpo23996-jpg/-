extends Control
# 灶台乱斗 front end: the home page with the chef on show, five mode cards, the campaign grid, the turret workshop and the chef's shop.
# Everything the player keeps lives in user://zt_save.cfg, which zt_game.gd reads at the start of a battle and pays into at the end.
const NAMES: Array = ["前厅入门竞技场", "烈焰烧烤竞技场", "食材加工工坊", "冰霜冷库竞技场", "中央料理竞技场", "地下酒窖迷宫", "焦糖甜品熔炉", "机械传送厨房", "终极御膳大殿", "首领挑战：鼠王角斗场", "中央抢奶酪 + 跨服偷袭", "主厨自由颠勺（厨神反击）", "无尽鼠潮 + 全球榜冲分"]
const SAVE: String = "user://zt_save.cfg"
const A: String = "res://assets/zt/"
# title, line under it, level it starts (0 opens the campaign grid), card colour, map shown on the card
const MODES: Array = [
	["主线战役", "九间厨房，一路打到御膳大殿", 0, Color(1.0, 0.8, 0.22), 1],
	["首领挑战", "鼠王角斗场，三波定胜负", 10, Color(0.98, 0.45, 0.36), 10],
	["夺取奶酪", "中央抢奶酪，提防偷袭", 11, Color(0.45, 0.8, 0.98), 11],
	["厨神反击", "不建塔，只靠主厨一口锅", 12, Color(0.62, 0.9, 0.5), 12],
	["无尽鼠潮", "没有终点，看你撑到第几波", 13, Color(0.78, 0.6, 1.0), 13]]
# kind, name, damage, seconds between shots, range, what it is for
const TOWERS: Array = [
	["chili", "辣椒喷射器", 24.0, 0.42, 4.6, "射速快，点燃老鼠"],
	["honey", "蜂蜜罐", 14.0, 0.75, 5.0, "命中后减速"],
	["meat", "肉丸投石机", 54.0, 1.15, 6.3, "范围伤害"]]
# id, name, price in gems, tint laid over the chef's texture
const SKINS: Array = [
	["classic", "经典白厨", 0, Color(1, 1, 1)],
	["gold", "黄金厨神", 60, Color(1.0, 0.86, 0.4)],
	["flame", "烈焰主厨", 40, Color(1.0, 0.6, 0.5)]]
const INK := Color(0.07, 0.06, 0.13)
const NAVY := Color(0.15, 0.14, 0.3)
const CREAM := Color(0.97, 0.92, 0.78)
const YELLOW := Color(1.0, 0.82, 0.2)
const CORAL := Color(0.95, 0.42, 0.34)

var font: Font
var cfg := ConfigFile.new()
var cheese: int = 300
var gems: int = 20
var unlocked: int = 1
var stars: Array = []
var wk: Dictionary = {"chili": 1, "honey": 1, "meat": 1}
var skin: String = "classic"
var owned: Array = ["classic"]
var cheese_lab: Label
var gem_lab: Label
var back_btn: Button
var toast: Label
var toast_t: float = 0.0
var pages: Dictionary = {}
var page: String = ""
var popups: Dictionary = {}
var popup: String = ""
var chef_pivot: Node3D
var chef_anim: AnimationPlayer
var chef_model: Node3D
var wk_pivot: Node3D
var wk_sel: int = 0
var wk_info: Control
var shop_info: Control
var level_grid: GridContainer


func _load() -> void:
	cfg.load(SAVE)
	cheese = int(cfg.get_value("wallet", "cheese", 300))
	gems = int(cfg.get_value("wallet", "gems", 20))
	unlocked = clampi(int(cfg.get_value("progress", "unlocked", 1)), 1, NAMES.size())
	stars = cfg.get_value("progress", "stars", [])
	while stars.size() < NAMES.size():
		stars.append(0)
	for k in wk.keys():
		wk[k] = clampi(int(cfg.get_value("workshop", k, 1)), 1, 5)
	skin = String(cfg.get_value("chef", "skin", "classic"))
	owned = cfg.get_value("chef", "owned", ["classic"])


func _store() -> void:
	cfg.set_value("wallet", "cheese", cheese)
	cfg.set_value("wallet", "gems", gems)
	cfg.set_value("progress", "unlocked", unlocked)
	cfg.set_value("progress", "stars", stars)
	for k in wk.keys():
		cfg.set_value("workshop", k, wk[k])
	cfg.set_value("chef", "skin", skin)
	cfg.set_value("chef", "owned", owned)
	cfg.save(SAVE)
	cheese_lab.text = str(cheese)
	gem_lab.text = str(gems)


func _flat(col: Color, radius: int, border: Color, bw: int, skew: float = 0.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.skew = Vector2(skew, 0.0)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 5)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.anti_aliasing_size = 1.5
	return sb


func _label(text: String, size: int, col: Color, outline: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _btn(text: String, size: Vector2, col: Color, font_size: int, skew: float = 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.size = size
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", font_size)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var c: Color = col.darkened(0.14) if st == "pressed" else (col.darkened(0.45) if st == "disabled" else col)
		b.add_theme_stylebox_override(st, _flat(c, 18, INK, 6, skew))
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(st, INK if col.v > 0.6 else CREAM)
	b.focus_mode = Control.FOCUS_NONE
	b.button_down.connect(_btn_down.bind(b))
	b.button_up.connect(_btn_up.bind(b))
	return b


func _btn_down(b: Control) -> void:
	b.pivot_offset = b.size * 0.5
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2(0.9, 0.9), 0.06)


func _btn_up(b: Control) -> void:
	b.pivot_offset = b.size * 0.5
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _say(msg: String) -> void:
	toast.text = msg
	toast.visible = true
	toast.modulate.a = 1.0
	toast_t = 1.6


func _stage(size: Vector2, cam_pos: Vector3, look: Vector3) -> Dictionary:
	# a small 3D stage drawn into the page: its own world, a camera, three lights and a pivot that turns
	var box := SubViewportContainer.new()
	box.stretch = true
	box.size = size
	box.custom_minimum_size = size
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.size = Vector2i(int(size.x), int(size.y))
	box.add_child(vp)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.8, 1.0)
	e.ambient_light_energy = 0.75
	we.environment = e
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-40.0, -30.0, 0.0)
	key.light_color = Color(1.0, 0.95, 0.88)
	key.light_energy = 1.1
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20.0, 160.0, 0.0)
	rim.light_color = Color(0.7, 0.8, 1.0)
	rim.light_energy = 0.6
	vp.add_child(rim)
	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	cam.position = cam_pos
	cam.look_at_from_position(cam_pos, look, Vector3.UP)
	cam.current = true
	var pivot := Node3D.new()
	vp.add_child(pivot)
	return {"box": box, "pivot": pivot}


func _tint(n: Node, col: Color) -> void:
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n
		for i in mi.mesh.get_surface_count():
			var mat: Material = mi.mesh.surface_get_material(i)
			if mat is BaseMaterial3D:
				var m2: BaseMaterial3D = mat.duplicate()
				m2.albedo_color = col
				mi.set_surface_override_material(i, m2)
	for c in n.get_children():
		_tint(c, col)


func _skin_colour() -> Color:
	for s in SKINS:
		if s[0] == skin:
			return s[3]
	return Color(1, 1, 1)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Engine.time_scale = 1.0
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["PingFang SC", "Noto Sans CJK SC", "Microsoft YaHei", "sans-serif"])
	sf.font_weight = 800
	font = sf
	cfg.load(SAVE)
	var bg := TextureRect.new()
	bg.texture = load(A + "cover.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0.07, 0.05, 0.2, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_build_home()
	_build_modes()
	_build_top()
	_build_levels()
	_build_workshop()
	_build_shop()
	_build_help()
	toast = _label("", 24, YELLOW, 8)
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast.offset_top = -170
	toast.offset_bottom = -130
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.visible = false
	add_child(toast)
	_load()
	_store()
	_dress_chef()
	_show_page("home", true)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--page="):
			var want: String = a.substr(7)
			if pages.has(want):
				_show_page(want, true)
			elif popups.has(want):
				if want == "levels":
					_show_page("modes", true)
				_open(want)


func _process(dt: float) -> void:
	if chef_pivot != null:
		chef_pivot.rotation.y += dt * 0.45
	if wk_pivot != null:
		wk_pivot.rotation.y += dt * 0.7
	if toast_t > 0.0:
		toast_t -= dt
		toast.modulate.a = clampf(toast_t / 0.4, 0.0, 1.0)
		if toast_t <= 0.0:
			toast.visible = false


func _page_root(name_: String) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.visible = false
	add_child(c)
	pages[name_] = c
	return c


func _show_page(name_: String, instant: bool = false) -> void:
	if page == name_:
		return
	var old: Control = pages.get(page, null)
	var now: Control = pages[name_]
	page = name_
	if back_btn != null:
		back_btn.visible = name_ != "home"
	if instant:
		if old != null:
			old.visible = false
		now.visible = true
		now.modulate.a = 1.0
		now.position.x = 0.0
		return
	# the old page fades back, the new one slides in from the right
	if old != null:
		var out := create_tween()
		out.tween_property(old, "modulate:a", 0.0, 0.12)
		out.tween_callback(old.hide)
	now.visible = true
	now.modulate.a = 0.0
	now.position.x = 60.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(now, "modulate:a", 1.0, 0.2).set_delay(0.08)
	tw.tween_property(now, "position:x", 0.0, 0.28).set_delay(0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _build_top() -> void:
	back_btn = _btn("‹ 返回", Vector2(120, 50), NAVY, 22)
	back_btn.position = Vector2(20, 18)
	back_btn.visible = false
	back_btn.pressed.connect(_on_back)
	add_child(back_btn)
	var x: float = -486.0
	for it in [["cheese.png", "cheese"], ["", "gems"]]:
		var pill := Panel.new()
		pill.add_theme_stylebox_override("panel", _flat(Color(0.08, 0.07, 0.16, 0.92), 24, INK, 5))
		pill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		pill.position = Vector2(x, 18)
		pill.size = Vector2(196, 50)
		add_child(pill)
		if it[0] != "":
			var ic := TextureRect.new()
			ic.texture = load(A + "ui/" + String(it[0]))
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.position = Vector2(8, 3)
			ic.size = Vector2(44, 44)
			pill.add_child(ic)
		else:
			var gem := Panel.new()
			gem.add_theme_stylebox_override("panel", _flat(Color(0.75, 0.3, 0.95), 9, INK, 4))
			gem.position = Vector2(16, 11)
			gem.size = Vector2(28, 28)
			gem.rotation = 0.785
			gem.pivot_offset = Vector2(14, 14)
			pill.add_child(gem)
		var num := _label("0", 26, CREAM, 6)
		num.position = Vector2(56, 0)
		num.size = Vector2(86, 50)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pill.add_child(num)
		var plus := _btn("+", Vector2(40, 38), YELLOW, 24)
		plus.position = Vector2(150, 6)
		plus.pressed.connect(_open.bind("shop"))
		pill.add_child(plus)
		if it[1] == "cheese":
			cheese_lab = num
		else:
			gem_lab = num
		x += 210.0
	var help := _btn("?", Vector2(52, 50), CORAL, 26)
	help.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	help.position = Vector2(-70, 18)
	help.pressed.connect(_open.bind("help"))
	add_child(help)


func _on_back() -> void:
	if popup != "":
		_close()
	else:
		_show_page("home")


func _build_home() -> void:
	var root := _page_root("home")
	var title := _label("灶台乱斗", 68, YELLOW, 18)
	title.position = Vector2(36, 78)
	root.add_child(title)
	var sub := _label("守住奶酪，敲晕每一只老鼠", 22, CREAM, 6)
	sub.position = Vector2(42, 168)
	root.add_child(sub)
	var st: Dictionary = _stage(Vector2(560, 600), Vector3(0.0, 1.15, 5.4), Vector3(0.0, 0.86, 0.0))
	var box: SubViewportContainer = st["box"]
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.position = Vector2(-240, -270)
	root.add_child(box)
	chef_pivot = st["pivot"]
	chef_model = load(A + "chef.glb").instantiate()
	chef_pivot.add_child(chef_model)
	chef_anim = chef_model.find_child("AnimationPlayer", true, false)
	if chef_anim != null:
		for an in chef_anim.get_animation_list():
			chef_anim.get_animation(an).loop_mode = Animation.LOOP_LINEAR if (an == "walk" or an == "idle") else Animation.LOOP_NONE
		if chef_anim.has_animation("idle"):
			chef_anim.play("idle")
	var plate := Panel.new()
	plate.add_theme_stylebox_override("panel", _flat(Color(0.3, 0.6, 1.0, 0.22), 200, Color(0.6, 0.85, 1.0, 0.55), 4))
	plate.set_anchors_preset(Control.PRESET_CENTER)
	plate.position = Vector2(-130, 176)
	plate.size = Vector2(380, 70)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(plate)
	root.move_child(plate, box.get_index())
	var hit := Button.new()
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.set_anchors_preset(Control.PRESET_CENTER)
	hit.position = Vector2(-110, -220)
	hit.size = Vector2(300, 480)
	hit.pressed.connect(_chef_swing)
	root.add_child(hit)
	var hint := _label("点一下主厨，看他挥锅", 17, Color(0.8, 0.86, 1.0), 5)
	hint.set_anchors_preset(Control.PRESET_CENTER)
	hint.position = Vector2(-40, 262)
	root.add_child(hint)
	var y: float = -80.0
	for it in [["炮塔工坊", "workshop", Color(0.36, 0.56, 0.98)], ["厨神商店", "shop", CORAL]]:
		var b := _btn(String(it[0]), Vector2(230, 88), it[2], 30, 0.12)
		b.set_anchors_preset(Control.PRESET_CENTER_LEFT)
		b.position = Vector2(44, y)
		b.pressed.connect(_open.bind(String(it[1])))
		root.add_child(b)
		y += 108.0
	var go := _btn("开始乱斗", Vector2(350, 118), YELLOW, 50, 0.12)
	go.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	go.position = Vector2(-396, -156)
	go.pressed.connect(_show_page.bind("modes", false))
	root.add_child(go)


func _chef_swing() -> void:
	if chef_anim != null and chef_anim.has_animation("attack"):
		chef_anim.play("attack", 0.05)
		chef_anim.seek(0.0, true)
		if chef_anim.has_animation("idle"):
			chef_anim.queue("idle")


func _dress_chef() -> void:
	if chef_model != null:
		_tint(chef_model, _skin_colour())


func _build_modes() -> void:
	var root := _page_root("modes")
	var title := _label("选择模式", 46, YELLOW, 14)
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.position = Vector2(-140, 88)
	title.size = Vector2(280, 60)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(title)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 120
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	center.add_child(row)
	for i in MODES.size():
		var m: Array = MODES[i]
		var card := _btn("", Vector2(222, 400), m[3], 20, 0.1)
		card.clip_contents = false
		row.add_child(card)
		var thumb := TextureRect.new()
		thumb.texture = load(A + "map%02d.jpg" % int(m[4]))
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		thumb.position = Vector2(24, 28)
		thumb.size = Vector2(174, 150)
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var clip := Panel.new()
		clip.add_theme_stylebox_override("panel", _flat(INK, 12, INK, 5))
		clip.position = Vector2(19, 23)
		clip.size = Vector2(184, 160)
		clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(clip)
		card.add_child(thumb)
		var name_lab := _label(String(m[0]), 32, INK)
		name_lab.position = Vector2(8, 196)
		name_lab.size = Vector2(206, 46)
		name_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(name_lab)
		var desc := _label(String(m[1]), 17, Color(0.16, 0.12, 0.2))
		desc.position = Vector2(22, 250)
		desc.size = Vector2(178, 80)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(desc)
		var tag := _label("第 1–9 关" if int(m[2]) == 0 else "第 %d 关" % int(m[2]), 18, CREAM, 6)
		tag.position = Vector2(8, 344)
		tag.size = Vector2(206, 30)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(tag)
		card.pressed.connect(_pick_mode.bind(i))


func _pick_mode(i: int) -> void:
	var lv: int = int(MODES[i][2])
	if lv == 0:
		_open("levels")
	else:
		_pick(lv)


func _popup_root(name_: String, title: String, size: Vector2) -> Panel:
	var veil := ColorRect.new()
	veil.color = Color(0.03, 0.02, 0.08, 0.7)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.visible = false
	add_child(veil)
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", _flat(NAVY, 28, INK, 8))
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.position = -size * 0.5 + Vector2(0, 20)
	card.size = size
	card.pivot_offset = size * 0.5
	veil.add_child(card)
	var head := _label(title, 36, YELLOW, 10)
	head.position = Vector2(34, 16)
	card.add_child(head)
	var x := _btn("×", Vector2(56, 52), CORAL, 30)
	x.position = Vector2(size.x - 76, 16)
	x.pressed.connect(_close)
	card.add_child(x)
	popups[name_] = veil
	return card


func _open(name_: String) -> void:
	if popup != "":
		popups[popup].visible = false
	popup = name_
	if name_ == "levels":
		_fill_levels()
	elif name_ == "workshop":
		_fill_workshop()
	elif name_ == "shop":
		_fill_shop()
	var veil: ColorRect = popups[name_]
	veil.visible = true
	veil.modulate.a = 0.0
	var card: Control = veil.get_child(0)
	card.scale = Vector2(0.82, 0.82)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(veil, "modulate:a", 1.0, 0.14)
	tw.tween_property(card, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _close() -> void:
	if popup == "":
		return
	var veil: ColorRect = popups[popup]
	popup = ""
	var tw := create_tween()
	tw.tween_property(veil, "modulate:a", 0.0, 0.12)
	tw.tween_callback(veil.hide)


func _build_levels() -> void:
	var card := _popup_root("levels", "主线战役", Vector2(900, 600))
	level_grid = GridContainer.new()
	level_grid.columns = 3
	level_grid.add_theme_constant_override("h_separation", 18)
	level_grid.add_theme_constant_override("v_separation", 14)
	level_grid.position = Vector2(42, 84)
	card.add_child(level_grid)


func _fill_levels() -> void:
	for c in level_grid.get_children():
		c.queue_free()
	for n in range(1, 10):
		var open: bool = n <= unlocked
		var b := _btn("", Vector2(260, 156), CREAM if open else Color(0.4, 0.4, 0.48), 18)
		level_grid.add_child(b)
		var thumb := TextureRect.new()
		thumb.texture = load(A + "map%02d.jpg" % n)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		thumb.position = Vector2(12, 12)
		thumb.size = Vector2(236, 92)
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb.modulate = Color(1, 1, 1) if open else Color(0.35, 0.35, 0.4)
		b.add_child(thumb)
		var nm := _label("%d  %s" % [n, NAMES[n - 1]], 18, INK)
		nm.position = Vector2(14, 108)
		nm.size = Vector2(160, 40)
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(nm)
		var got: int = int(stars[n - 1])
		var sl := _label(("★".repeat(got) + "☆".repeat(3 - got)) if open else "未解锁", 20 if open else 16, Color(0.85, 0.5, 0.05) if open else CREAM)
		sl.position = Vector2(170, 108)
		sl.size = Vector2(80, 40)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(sl)
		if open:
			b.pressed.connect(_pick.bind(n))
		else:
			b.pressed.connect(_say.bind("先通关第 %d 关" % (n - 1)))


func _build_workshop() -> void:
	var card := _popup_root("workshop", "炮塔工坊", Vector2(1000, 600))
	var y: float = 96.0
	for i in TOWERS.size():
		var tab := _btn(String(TOWERS[i][1]), Vector2(220, 84), CREAM, 24)
		tab.position = Vector2(34, y)
		tab.pressed.connect(_pick_tower.bind(i))
		card.add_child(tab)
		y += 100.0
	var combo := _label("连携配方\n蜂蜜 + 辣椒 = 焦糖炙烤\n蜂蜜 + 肉丸 = 拔丝陷阱\n辣椒 + 肉丸 = 铁板爆炒", 17, CREAM, 4)
	combo.position = Vector2(36, 410)
	combo.size = Vector2(230, 150)
	card.add_child(combo)
	var st: Dictionary = _stage(Vector2(360, 400), Vector3(0.0, 1.9, 4.6), Vector3(0.0, 0.75, 0.0))
	var box: SubViewportContainer = st["box"]
	box.position = Vector2(280, 110)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(box)
	wk_pivot = st["pivot"]
	wk_info = Control.new()
	wk_info.position = Vector2(660, 90)
	wk_info.size = Vector2(310, 480)
	card.add_child(wk_info)


func _pick_tower(i: int) -> void:
	wk_sel = i
	_fill_workshop()


func _fill_workshop() -> void:
	var t: Array = TOWERS[wk_sel]
	var kind: String = String(t[0])
	var lv: int = int(wk[kind])
	for c in wk_pivot.get_children():
		c.queue_free()
	var base: Node3D = load(A + "base.glb").instantiate()
	wk_pivot.add_child(base)
	base.scale = Vector3.ONE * 1.25
	base.position.y = 0.121 * 1.25
	var m: Node3D = load(A + kind + ("_b" if lv >= 4 else "_a") + ".glb").instantiate()
	wk_pivot.add_child(m)
	if kind == "meat" and lv >= 4:
		m.scale = Vector3.ONE * 1.5 / 0.82
		m.position.y = 0.25 + 0.41 * 1.5 / 0.82
	else:
		m.scale = Vector3.ONE * 1.3
		m.position.y = 0.25
	for c in wk_info.get_children():
		c.queue_free()
	var nm := _label(String(t[1]), 32, YELLOW, 8)
	wk_info.add_child(nm)
	var lvl := _label("工坊等级 Lv.%d / 5    %s" % [lv, String(t[5])], 17, CREAM, 4)
	lvl.position = Vector2(0, 48)
	wk_info.add_child(lvl)
	var dmg_k: float = 1.0 + 0.08 * float(lv - 1)
	var rng_k: float = 1.0 + 0.03 * float(lv - 1)
	var rows: Array = [["攻击力", float(t[2]) * dmg_k, 80.0], ["射速", 1.0 / float(t[3]), 2.6], ["射程", float(t[4]) * rng_k, 8.0]]
	var y: float = 92.0
	for r in rows:
		var cap := _label("%s  %.1f" % [String(r[0]), float(r[1])], 20, CREAM, 4)
		cap.position = Vector2(0, y)
		wk_info.add_child(cap)
		var track := Panel.new()
		track.add_theme_stylebox_override("panel", _flat(Color(0.06, 0.05, 0.12), 8, INK, 3))
		track.position = Vector2(0, y + 32)
		track.size = Vector2(300, 22)
		wk_info.add_child(track)
		var fill := Panel.new()
		fill.add_theme_stylebox_override("panel", _flat(YELLOW, 6, Color(0.85, 0.6, 0.1), 2))
		fill.position = Vector2(3, 3)
		fill.size = Vector2(294.0 * clampf(float(r[1]) / float(r[2]), 0.05, 1.0), 16)
		track.add_child(fill)
		y += 72.0
	var note := _label("每级：攻击力 +8%，射程 +3%，开局即生效", 15, Color(0.75, 0.8, 1.0), 3)
	note.position = Vector2(0, y + 4)
	wk_info.add_child(note)
	var cost: int = 150 * lv
	var up := _btn("已满级" if lv >= 5 else "升级  %d 奶酪" % cost, Vector2(300, 80), YELLOW, 28, 0.08)
	up.position = Vector2(0, y + 46)
	up.disabled = lv >= 5
	up.pressed.connect(_upgrade.bind(kind, cost))
	wk_info.add_child(up)


func _upgrade(kind: String, cost: int) -> void:
	if int(wk[kind]) >= 5:
		return
	if cheese < cost:
		_say("奶酪不够，去打一关或到商店看看")
		return
	cheese -= cost
	wk[kind] = int(wk[kind]) + 1
	_store()
	_fill_workshop()
	_say("升级成功")


func _build_shop() -> void:
	var card := _popup_root("shop", "厨神商店", Vector2(1000, 600))
	shop_info = Control.new()
	shop_info.position = Vector2(34, 90)
	shop_info.size = Vector2(932, 480)
	card.add_child(shop_info)


func _shop_row(y: float, title: String, sub: String, action: String, col: Color, enabled: bool, act: Callable) -> void:
	var plate := Panel.new()
	plate.add_theme_stylebox_override("panel", _flat(Color(0.1, 0.09, 0.2), 18, INK, 5))
	plate.position = Vector2(0, y)
	plate.size = Vector2(932, 86)
	shop_info.add_child(plate)
	var a := _label(title, 26, CREAM, 5)
	a.position = Vector2(24, 10)
	plate.add_child(a)
	var b := _label(sub, 16, Color(0.75, 0.8, 1.0), 3)
	b.position = Vector2(26, 50)
	plate.add_child(b)
	var go := _btn(action, Vector2(200, 60), col, 24, 0.08)
	go.position = Vector2(708, 13)
	go.disabled = not enabled
	go.pressed.connect(act)
	plate.add_child(go)


func _fill_shop() -> void:
	for c in shop_info.get_children():
		c.queue_free()
	var today: String = Time.get_date_string_from_system()
	var claimed: bool = String(cfg.get_value("daily", "day", "")) == today
	_shop_row(0.0, "每日免费奶酪", "每天一次，领 100 奶酪", "已领取" if claimed else "领取 +100", YELLOW, not claimed, _claim_daily)
	_shop_row(100.0, "宝石兑换奶酪", "10 宝石换 300 奶酪；通关拿星会送宝石", "兑换", Color(0.75, 0.45, 0.98), true, _trade)
	var head := _label("主厨外观", 24, YELLOW, 6)
	head.position = Vector2(6, 206)
	shop_info.add_child(head)
	var x: float = 0.0
	for s in SKINS:
		var id: String = String(s[0])
		var plate := Panel.new()
		plate.add_theme_stylebox_override("panel", _flat(Color(0.1, 0.09, 0.2), 18, YELLOW if id == skin else INK, 5))
		plate.position = Vector2(x, 246)
		plate.size = Vector2(298, 220)
		shop_info.add_child(plate)
		var swatch := Panel.new()
		swatch.add_theme_stylebox_override("panel", _flat(s[3], 40, INK, 5))
		swatch.position = Vector2(109, 18)
		swatch.size = Vector2(80, 80)
		plate.add_child(swatch)
		var nm := _label(String(s[1]), 24, CREAM, 5)
		nm.position = Vector2(0, 104)
		nm.size = Vector2(298, 36)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plate.add_child(nm)
		var have: bool = owned.has(id)
		var text: String = "使用中" if id == skin else ("使用" if have else "%d 宝石" % int(s[2]))
		var go := _btn(text, Vector2(200, 56), CREAM if have else Color(0.75, 0.45, 0.98), 22, 0.08)
		go.position = Vector2(49, 150)
		go.disabled = id == skin
		go.pressed.connect(_skin_press.bind(id, int(s[2])))
		plate.add_child(go)
		x += 317.0


func _claim_daily() -> void:
	cfg.set_value("daily", "day", Time.get_date_string_from_system())
	cheese += 100
	_store()
	_fill_shop()
	_say("奶酪 +100")


func _trade() -> void:
	if gems < 10:
		_say("宝石不够")
		return
	gems -= 10
	cheese += 300
	_store()
	_say("奶酪 +300")


func _skin_press(id: String, price: int) -> void:
	if not owned.has(id):
		if gems < price:
			_say("宝石不够")
			return
		gems -= price
		owned.append(id)
	skin = id
	_store()
	_dress_chef()
	_fill_shop()
	_say("已换上新外观")


func _build_help() -> void:
	var card := _popup_root("help", "玩法指南", Vector2(820, 520))
	var body := _label("· 左手拖动移动主厨，右手点平底锅挥锅\n· 点空地建炮塔，点炮塔升级或回收\n· 老鼠走到金门会偷走奶酪，20 块奶酪丢光就输\n· 敲碎木箱能拿奶酪；油桶一敲就炸\n· 蜂蜜减速后用辣椒点燃，触发焦糖炙烤\n· 蜂蜜减速后用肉丸砸中，留下拔丝陷阱\n· 通关按剩余奶酪给 1–3 星，星越多奖励越多\n· 奶酪在工坊里永久升级炮塔", 22, CREAM, 4)
	body.position = Vector2(40, 96)
	body.size = Vector2(740, 400)
	body.add_theme_constant_override("line_spacing", 10)
	card.add_child(body)


func _pick(n: int) -> void:
	Engine.set_meta("zt_level", n)
	get_tree().change_scene_to_file("res://zt_game.tscn")
