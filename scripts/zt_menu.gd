extends Control
# 灶台乱斗 front end: home, game modes, turret workshop and chef's shop, laid out after the UI paintings and built from
# the pieces tools/cut_ui_art.py cuts out of them. Everything the player keeps lives in user://zt_save.cfg.
const NAMES: Array = ["前厅入门竞技场", "烈焰烧烤竞技场", "食材加工工坊", "冰霜冷库竞技场", "中央料理竞技场", "地下酒窖迷宫", "焦糖甜品熔炉", "机械传送厨房", "终极御膳大殿", "首领挑战：鼠王角斗场", "中央抢奶酪 + 跨服偷袭", "主厨自由颠勺（厨神反击）", "无尽鼠潮 + 全球榜冲分"]
const SAVE: String = "user://zt_save.cfg"
const A: String = "res://assets/zt/"
const ART: String = "res://assets/zt/ui/art/"
# title, line under it, level it starts (0 opens the campaign grid), banner colour, map shown on the card
const MODES: Array = [
	["主线战役", "九间厨房，一路打到御膳大殿", 0, Color(1.0, 0.8, 0.22), 1],
	["首领挑战", "鼠王角斗场，三波定胜负", 10, Color(0.95, 0.42, 0.34), 10],
	["夺取奶酪", "中央抢奶酪，提防偷袭", 11, Color(0.4, 0.74, 0.98), 11],
	["厨神反击", "不建塔，只靠主厨一口锅", 12, Color(0.55, 0.86, 0.45), 12],
	["无尽鼠潮", "没有终点，看你撑到第几波", 13, Color(0.74, 0.56, 1.0), 13]]
# kind, name, damage, seconds between shots, range, painting
const TOWERS: Array = [
	["chili", "辣椒喷射器", 24.0, 0.42, 4.6, "art_chili.png"],
	["meat", "肉丸投石机", 54.0, 1.15, 6.3, "art_meat.png"],
	["honey", "蜂蜜罐", 14.0, 0.75, 5.0, "art_honey.png"]]
const SKINS: Array = [
	["classic", "经典白厨", 0, Color(1, 1, 1)],
	["gold", "黄金厨神", 60, Color(1.0, 0.86, 0.4)],
	["flame", "烈焰主厨", 40, Color(1.0, 0.6, 0.5)]]
const MODE_ART: Array = ["mode_campaign.png", "mode_boss.png", "mode_steal.png", "mode_chef.png", "mode_endless.png"]
const TIPS: Array = ["蜂蜜减速搭配辣椒火焰可触发焦糖炙烤暴击！", "肉丸砸中着火的老鼠会「铁板爆炒」，溅射更大", "蜂蜜减速后用肉丸砸中，会留下拔丝陷阱", "敲碎木箱能拿奶酪，油桶一敲就炸", "炮塔可以升两级，升满后外形会变"]
const INK := Color(0.05, 0.05, 0.09)
const NAVY := Color(0.16, 0.18, 0.26)
const SLATE := Color(0.24, 0.27, 0.37)
const CREAM := Color(0.97, 0.93, 0.82)
const YELLOW := Color(1.0, 0.78, 0.16)
const CORAL := Color(0.93, 0.42, 0.3)

var font: Font
var cfg := ConfigFile.new()
var cheese: int = 300
var gems: int = 20
var unlocked: int = 1
var stars: Array = []
var wk: Dictionary = {"chili": 1, "honey": 1, "meat": 1}
var skin: String = "classic"
var owned: Array = ["classic"]
var bg: TextureRect
var shade: ColorRect
var cheese_lab: Label
var gem_lab: Label
var back_tab: Button
var home_tab: Button
var help_btn: Button
var title_box: Control
var title_lab: Label
var toast: Label
var toast_t: float = 0.0
var pages: Dictionary = {}
var page: String = ""
var popups: Dictionary = {}
var popup: String = ""
var chef_pivot: Node3D
var chef_anim: AnimationPlayer
var chef_model: Node3D
var wk_sel: int = 0
var wk_root: Control
var wk_art: TextureRect
var wk_t: float = 0.0
var shop_root: Control
var wardrobe_info: Control
var level_grid: GridContainer
var loading: Control
var cur_mode: int = 0
var mode_cards: Array = []
var wk_cards: Array = []
var shop_cards: Array = []
var spin: Array = []
var home_star_fill: Panel
var home_star_lab: Label
var home_mode_pic: TextureRect
var mute_btn: Button
var muted: bool = false
var sfx_streams: Dictionary = {}
var sfx_players: Array = []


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
	cheese_lab.text = str(cheese)
	gem_lab.text = str(gems)


func _store(roll_from_cheese: int = -1, roll_from_gems: int = -1) -> void:
	cfg.set_value("wallet", "cheese", cheese)
	cfg.set_value("wallet", "gems", gems)
	cfg.set_value("progress", "unlocked", unlocked)
	cfg.set_value("progress", "stars", stars)
	for k in wk.keys():
		cfg.set_value("workshop", k, wk[k])
	cfg.set_value("chef", "skin", skin)
	cfg.set_value("chef", "owned", owned)
	cfg.save(SAVE)
	# the counters roll to their new values instead of snapping
	_roll(cheese_lab, roll_from_cheese if roll_from_cheese >= 0 else cheese, cheese)
	_roll(gem_lab, roll_from_gems if roll_from_gems >= 0 else gems, gems)


func _roll(lab: Label, from: int, to: int) -> void:
	if from == to:
		lab.text = str(to)
		return
	var tw := lab.create_tween()
	tw.tween_method(_set_number.bind(lab), float(from), float(to), 0.6).set_ease(Tween.EASE_OUT)
	lab.pivot_offset = lab.size * 0.5
	lab.scale = Vector2(1.3, 1.3)
	var pop := lab.create_tween()
	pop.tween_property(lab, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _set_number(v: float, lab: Label) -> void:
	lab.text = str(int(round(v)))


func _box(col: Color, radius: int, border: Color = INK, bw: int = 5, depth: int = 0, skew: float = 0.0) -> StyleBoxFlat:
	# the house style: a thick dark outline, and for anything pressable a heavier lower edge that reads as thickness
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.border_width_bottom = bw + depth
	sb.skew = Vector2(skew, 0.0)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4 + depth
	sb.anti_aliasing_size = 1.5
	return sb


func _label(text: String, size: int, col: Color, outline: int = 10) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _pic(file: String, pos: Vector2, size: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(file)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = pos
	t.size = size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _btn(text: String, size: Vector2, col: Color, font_size: int, skew: float = 0.0, depth: int = 8) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.size = size
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", font_size)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var c: Color = col.darkened(0.12) if st == "pressed" else (col.darkened(0.5) if st == "disabled" else col)
		b.add_theme_stylebox_override(st, _box(c, 14, INK, 5, 3 if st == "pressed" else depth, skew))
	var bright: bool = col.v > 0.6 and col.s < 0.35
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(st, INK if bright else Color(1, 1, 1))
	b.add_theme_color_override("font_outline_color", INK)
	b.add_theme_constant_override("outline_size", 0 if bright else 10)
	b.focus_mode = Control.FOCUS_NONE
	bind_juicy_button(b)
	return b


func bind_juicy_button(b: BaseButton) -> void:
	b.button_down.connect(_btn_down.bind(b))
	b.button_up.connect(_btn_up.bind(b))


func _btn_down(b: Control) -> void:
	b.pivot_offset = b.size * 0.5
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2(0.9, 0.9), 0.06)


func _btn_up(b: Control) -> void:
	b.pivot_offset = b.size * 0.5
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_sparks(get_global_mouse_position())
	_sfx("click")


func _sparks(at: Vector2) -> void:
	# a ring of warm dots thrown out from the finger
	for i in 8:
		var dot := Panel.new()
		dot.add_theme_stylebox_override("panel", _box(Color(1.0, 0.86, 0.4), 6, Color(1.0, 0.6, 0.1), 1))
		dot.size = Vector2(10, 10)
		dot.position = at - Vector2(5, 5)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(dot)
		var dir := Vector2.RIGHT.rotated(TAU * float(i) / 8.0 + 0.3)
		var tw := dot.create_tween()
		tw.set_parallel(true)
		tw.tween_property(dot, "position", at + dir * 52.0 - Vector2(5, 5), 0.3).set_ease(Tween.EASE_OUT)
		tw.tween_property(dot, "modulate:a", 0.0, 0.3)
		tw.chain().tween_callback(dot.queue_free)


func _stagger(nodes: Array, first: float = 0.1) -> void:
	# cards arrive one after another instead of all at once
	var i: int = 0
	for n in nodes:
		if not (n is Control) or not is_instance_valid(n):
			continue
		var c: Control = n
		c.pivot_offset = c.size * 0.5
		c.modulate.a = 0.0
		c.scale = Vector2(0.8, 0.8)
		var tw := c.create_tween()
		tw.tween_interval(first + 0.05 * float(i))
		tw.tween_property(c, "modulate:a", 1.0, 0.08)
		tw.parallel().tween_property(c, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		i += 1


func _sfx_setup() -> void:
	for n in ["click", "upgrade", "coin"]:
		var path: String = "res://assets/zt/sfx/sfx_%s.wav" % n
		if ResourceLoader.exists(path):
			sfx_streams[n] = load(path)
	for i in 6:
		var pl := AudioStreamPlayer.new()
		add_child(pl)
		sfx_players.append(pl)


func _sfx(n: String) -> void:
	if muted or not sfx_streams.has(n):
		return
	for pl in sfx_players:
		if not pl.playing:
			pl.stream = sfx_streams[n]
			pl.play()
			return


func _toggle_mute() -> void:
	muted = not muted
	mute_btn.text = "静音" if muted else "声音"
	cfg.set_value("settings", "mute", muted)
	cfg.save(SAVE)


func _pedestal(parent: Control, centre: Vector2, radius: float, beam: float) -> Control:
	var c := Control.new()
	c.position = centre
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	c.draw.connect(_draw_pedestal.bind(c, radius, beam))
	return c


func _draw_pedestal(c: Control, r: float, beam: float) -> void:
	# a metal drum seen from above its rim, a ring of cyan light on top and a faint column of it rising
	c.draw_colored_polygon(PackedVector2Array([Vector2(-r * 0.84, 0), Vector2(r * 0.84, 0), Vector2(r * 1.08, -beam), Vector2(-r * 1.08, -beam)]), Color(0.4, 0.9, 1.0, 0.09))
	c.draw_colored_polygon(PackedVector2Array([Vector2(-r * 0.6, 0), Vector2(r * 0.6, 0), Vector2(r * 0.76, -beam), Vector2(-r * 0.76, -beam)]), Color(0.5, 0.95, 1.0, 0.07))
	c.draw_set_transform(Vector2(0, 26), 0.0, Vector2(1.0, 0.3))
	c.draw_circle(Vector2.ZERO, r * 1.1, Color(0.04, 0.04, 0.08, 0.7))
	c.draw_set_transform(Vector2(0, 18), 0.0, Vector2(1.0, 0.3))
	c.draw_circle(Vector2.ZERO, r * 1.03, Color(0.05, 0.05, 0.09))
	c.draw_circle(Vector2.ZERO, r, Color(0.26, 0.29, 0.4))
	c.draw_set_transform(Vector2(0, 0), 0.0, Vector2(1.0, 0.3))
	c.draw_circle(Vector2.ZERO, r * 1.03, Color(0.05, 0.05, 0.09))
	c.draw_circle(Vector2.ZERO, r, Color(0.5, 0.55, 0.68))
	c.draw_circle(Vector2.ZERO, r * 0.88, Color(0.16, 0.2, 0.32))
	c.draw_circle(Vector2.ZERO, r * 0.8, Color(0.25, 0.8, 0.98, 0.6))
	c.draw_arc(Vector2.ZERO, r * 0.8, 0.0, TAU, 64, Color(0.75, 0.98, 1.0), 6.0)
	c.draw_circle(Vector2.ZERO, r * 0.45, Color(0.7, 0.97, 1.0, 0.45))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _chef_stage(size: Vector2, tint: Color, dist: float = 5.4) -> Dictionary:
	# a small 3D stage drawn into the page: its own world, a camera, two lights and the chef on a pivot
	var box := SubViewportContainer.new()
	box.stretch = true
	box.size = size
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X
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
	rim.light_color = Color(0.55, 0.85, 1.0)
	rim.light_energy = 0.8
	vp.add_child(rim)
	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 1.15, dist), Vector3(0.0, 0.86, 0.0), Vector3.UP)
	cam.current = true
	var pivot := Node3D.new()
	vp.add_child(pivot)
	var model: Node3D = load(A + "chef.glb").instantiate()
	pivot.add_child(model)
	var anim: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	if anim != null:
		for an in anim.get_animation_list():
			anim.get_animation(an).loop_mode = Animation.LOOP_LINEAR if (an == "walk" or an == "idle") else Animation.LOOP_NONE
		if anim.has_animation("idle"):
			anim.play("idle")
	_tint(model, tint)
	return {"box": box, "pivot": pivot, "model": model, "anim": anim}


func _say(msg: String) -> void:
	toast.text = msg
	toast.visible = true
	toast.modulate.a = 1.0
	toast_t = 1.8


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


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Engine.time_scale = 1.0
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["PingFang SC", "Noto Sans CJK SC", "Microsoft YaHei", "sans-serif"])
	sf.font_weight = 900
	font = sf
	_sfx_setup()
	bg = TextureRect.new()
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	shade = ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_build_home()
	_build_modes()
	_build_workshop()
	_build_shop()
	_build_top()
	_build_levels()
	_build_wardrobe()
	_build_help()
	toast = _label("", 24, YELLOW, 10)
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast.offset_top = -64
	toast.offset_bottom = -24
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.visible = false
	add_child(toast)
	_load()
	_store()
	muted = bool(cfg.get_value("settings", "mute", false))
	mute_btn.text = "静音" if muted else "声音"
	cur_mode = clampi(int(cfg.get_value("ui", "mode", 0)), 0, MODES.size() - 1)
	if chef_model != null:
		_tint(chef_model, _skin_colour())
	_refresh_home()
	_show_page("home", true)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--page="):
			var want: String = a.substr(7)
			if want == "loading":
				_show_loading(0.78, false)
			elif pages.has(want):
				_show_page(want, true)
			elif popups.has(want):
				if want == "levels":
					_show_page("modes", true)
				_open(want)


func _process(dt: float) -> void:
	if chef_pivot != null:
		chef_pivot.rotation.y += dt * 0.45
	for sp in spin:
		if is_instance_valid(sp):
			sp.rotation.y += dt * 0.8
	if wk_art != null and page == "workshop":
		wk_t += dt
		wk_art.position.y = 96.0 + sin(wk_t * 1.8) * 7.0
	if toast_t > 0.0:
		toast_t -= dt
		toast.modulate.a = clampf(toast_t / 0.4, 0.0, 1.0)
		if toast_t <= 0.0:
			toast.visible = false


func _skin_colour() -> Color:
	for s in SKINS:
		if s[0] == skin:
			return s[3]
	return Color(1, 1, 1)


# ---------- the bar every page shares

func _build_top() -> void:
	back_tab = _btn("", Vector2(104, 66), SLATE, 20, -0.12, 6)
	back_tab.position = Vector2(-12, -8)
	back_tab.add_child(_pic(ART + "icon_back.png", Vector2(38, 14), Vector2(34, 40)))
	back_tab.pressed.connect(_on_back)
	add_child(back_tab)
	title_box = Control.new()
	title_box.position = Vector2(122, 4)
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title_box)
	title_box.add_child(_pic(ART + "icon_hat.png", Vector2(8, 6), Vector2(58, 44)))
	title_lab = _label("", 40, YELLOW, 12)
	title_lab.position = Vector2(74, -2)
	title_box.add_child(title_lab)
	var underline := ColorRect.new()
	underline.color = YELLOW
	underline.position = Vector2(0, 58)
	underline.size = Vector2(246, 4)
	title_box.add_child(underline)
	var x: float = -444.0
	for it in ["cheese", "gems"]:
		var pill := Panel.new()
		pill.add_theme_stylebox_override("panel", _box(Color(0.08, 0.09, 0.15, 0.95), 16, INK, 4))
		pill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		pill.position = Vector2(x + 22, 13)
		pill.size = Vector2(148, 38)
		add_child(pill)
		var ic := _pic(ART + ("icon_cheese.png" if it == "cheese" else "icon_gem.png"), Vector2(-30, -8), Vector2(54, 52))
		pill.add_child(ic)
		var num := _label("0", 24, Color(1, 1, 1), 8)
		num.position = Vector2(24, 0)
		num.size = Vector2(88, 38)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pill.add_child(num)
		var plus := _btn("+", Vector2(34, 34), YELLOW, 22, 0.0, 4)
		plus.position = Vector2(116, 0)
		plus.pressed.connect(_show_page.bind("shop", false))
		pill.add_child(plus)
		if it == "cheese":
			cheese_lab = num
		else:
			gem_lab = num
		x += 190.0
	home_tab = _btn("", Vector2(100, 66), SLATE, 20, 0.12, 6)
	home_tab.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	home_tab.position = Vector2(-88, -8)
	home_tab.add_child(_pic(ART + "icon_home.png", Vector2(26, 14), Vector2(46, 38)))
	home_tab.pressed.connect(_go_home)
	add_child(home_tab)
	help_btn = _btn("?", Vector2(56, 50), CORAL, 26, 0.0, 6)
	help_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	help_btn.position = Vector2(-72, 8)
	help_btn.pressed.connect(_open.bind("help"))
	add_child(help_btn)
	mute_btn = _btn("声音", Vector2(84, 50), SLATE, 20, 0.0, 6)
	mute_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mute_btn.position = Vector2(-570, 8)
	mute_btn.pressed.connect(_toggle_mute)
	add_child(mute_btn)


func _go_home() -> void:
	if popup != "":
		_close()
	_show_page("home")


func _on_back() -> void:
	if popup != "":
		_close()
	else:
		_show_page("home")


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
	var looks: Dictionary = {"home": [ART + "bg_workshop.jpg", Color(0.08, 0.05, 0.24, 0.12), ""], "modes": [ART + "bg_workshop.jpg", Color(0.08, 0.05, 0.24, 0.3), "游戏模式"],
		"workshop": [ART + "bg_workshop.jpg", Color(0.1, 0.07, 0.3, 0.25), "炮塔工坊"], "shop": [ART + "bg_shop.jpg", Color(0.1, 0.06, 0.04, 0.2), "厨神商店"]}
	bg.texture = load(String(looks[name_][0]))
	shade.color = looks[name_][1]
	if title_lab != null:
		title_lab.text = String(looks[name_][2])
		title_box.visible = name_ != "home"
		back_tab.visible = name_ != "home"
		home_tab.visible = name_ != "home"
		help_btn.visible = name_ == "home"
	if name_ == "workshop":
		_fill_workshop()
	elif name_ == "shop":
		_fill_shop()
	elif name_ == "home":
		_refresh_home()
	if mute_btn != null:
		mute_btn.visible = name_ == "home"
	if instant:
		if old != null:
			old.visible = false
		now.visible = true
		now.modulate.a = 1.0
		now.position.x = 0.0
		return
	if old != null:
		var out := create_tween()
		out.tween_property(old, "modulate:a", 0.0, 0.12)
		out.tween_callback(old.hide)
	now.visible = true
	now.modulate.a = 0.0
	now.position.x = 70.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(now, "modulate:a", 1.0, 0.2).set_delay(0.08)
	tw.tween_property(now, "position:x", 0.0, 0.3).set_delay(0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if name_ == "modes":
		_stagger(mode_cards, 0.12)
	elif name_ == "workshop":
		_stagger(wk_cards, 0.12)
	elif name_ == "shop":
		_stagger(shop_cards, 0.12)


# ---------- home

func _build_home() -> void:
	var root := _page_root("home")
	# who is playing: portrait, name and the stars collected so far
	root.add_child(_pic(ART + "avatar_chef.png", Vector2(18, 10), Vector2(92, 92)))
	var who := _label("主厨", 28, Color(1, 1, 1), 10)
	who.position = Vector2(120, 8)
	root.add_child(who)
	var track := Panel.new()
	track.add_theme_stylebox_override("panel", _box(Color(0.08, 0.09, 0.15, 0.95), 10, INK, 4))
	track.position = Vector2(120, 56)
	track.size = Vector2(214, 30)
	root.add_child(track)
	home_star_fill = Panel.new()
	home_star_fill.add_theme_stylebox_override("panel", _box(YELLOW, 5, Color(0, 0, 0, 0), 0))
	home_star_fill.position = Vector2(5, 5)
	home_star_fill.size = Vector2(10, 20)
	track.add_child(home_star_fill)
	home_star_lab = _label("★ 0/39", 18, Color(1, 1, 1), 6)
	home_star_lab.size = Vector2(214, 28)
	home_star_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	home_star_lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	track.add_child(home_star_lab)
	var title := _label("灶台乱斗", 50, YELLOW, 16)
	title.position = Vector2(28, 104)
	root.add_child(title)
	# the chef on his stand in the middle
	var mid := Control.new()
	mid.set_anchors_preset(Control.PRESET_CENTER)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(mid)
	_pedestal(mid, Vector2(40, 214), 200.0, 470.0)
	var st: Dictionary = _chef_stage(Vector2(560, 600), Color(1, 1, 1))
	var box: SubViewportContainer = st["box"]
	box.position = Vector2(-240, -290)
	mid.add_child(box)
	chef_pivot = st["pivot"]
	chef_model = st["model"]
	chef_anim = st["anim"]
	var hit := Button.new()
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.position = Vector2(-110, -240)
	hit.size = Vector2(300, 460)
	hit.pressed.connect(_chef_swing)
	mid.add_child(hit)
	var y: float = -110.0
	for it in [["炮塔工坊", "workshop", Color(0.3, 0.52, 0.98), "art_chili.png"], ["厨神商店", "shop", CORAL, "gem_3.png"], ["主厨外观", "wardrobe", Color(0.62, 0.42, 0.95), "avatar_chef.png"]]:
		var b := _btn("       " + String(it[0]), Vector2(280, 90), it[2], 30, 0.08)
		b.set_anchors_preset(Control.PRESET_CENTER_LEFT)
		b.position = Vector2(40, y)
		b.add_child(_pic(ART + String(it[3]), Vector2(16, 6), Vector2(74, 66)))
		if it[1] == "wardrobe":
			b.pressed.connect(_open.bind("wardrobe"))
		else:
			b.pressed.connect(_show_page.bind(String(it[1]), false))
		root.add_child(b)
		y += 108.0
	# bottom right: which mode the big button starts, and the big button
	var cur := _btn("", Vector2(300, 182), NAVY, 16, 0.0, 8)
	cur.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	cur.position = Vector2(-374, -370)
	cur.pressed.connect(_show_page.bind("modes", false))
	root.add_child(cur)
	var cap := _label("当前模式  ›  点这里更换", 17, CREAM, 6)
	cap.position = Vector2(14, 6)
	cur.add_child(cap)
	home_mode_pic = _pic(ART + String(MODE_ART[0]), Vector2(10, 32), Vector2(280, 132))
	cur.add_child(home_mode_pic)
	var go := _btn("开始乱斗", Vector2(360, 124), YELLOW, 54, 0.1, 12)
	go.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	go.position = Vector2(-404, -160)
	go.pressed.connect(_start_current)
	root.add_child(go)


func _refresh_home() -> void:
	if home_star_lab == null:
		return
	var total: int = 0
	for v in stars:
		total += int(v)
	home_star_lab.text = "★ %d/39" % total
	home_star_fill.size.x = maxf(10.0, 204.0 * float(total) / 39.0)
	home_mode_pic.texture = load(ART + String(MODE_ART[cur_mode]))


func _start_current() -> void:
	var lv: int = int(MODES[cur_mode][2])
	if lv == 0:
		_open("levels")
	else:
		_pick(lv)


func _chef_swing() -> void:
	if chef_anim != null and chef_anim.has_animation("attack"):
		chef_anim.play("attack", 0.05)
		chef_anim.seek(0.0, true)
		if chef_anim.has_animation("idle"):
			chef_anim.queue("idle")


# ---------- modes: two wide cards over three narrow ones

func _build_modes() -> void:
	var root := _page_root("modes")
	var area := Control.new()
	area.set_anchors_preset(Control.PRESET_CENTER)
	area.position = Vector2(-580, -262)
	area.size = Vector2(1160, 560)
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(area)
	var spots: Array = [Rect2(0, 0, 566, 272), Rect2(594, 0, 566, 272), Rect2(0, 288, 372, 262), Rect2(394, 288, 372, 262), Rect2(788, 288, 372, 262)]
	for i in MODES.size():
		var r: Rect2 = spots[i]
		var card := TextureButton.new()
		card.texture_normal = load(ART + String(MODE_ART[i]))
		card.ignore_texture_size = true
		card.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		card.focus_mode = Control.FOCUS_NONE
		card.position = r.position
		card.size = r.size
		area.add_child(card)
		bind_juicy_button(card)
		card.pressed.connect(_pick_mode.bind(i))
		mode_cards.append(card)


func _pick_mode(i: int) -> void:
	cur_mode = i
	cfg.set_value("ui", "mode", cur_mode)
	cfg.save(SAVE)
	_refresh_home()
	_start_current()


# ---------- pop-ups

func _popup_root(name_: String, title: String, size: Vector2) -> Panel:
	var veil := ColorRect.new()
	veil.color = Color(0.03, 0.02, 0.08, 0.72)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.visible = false
	add_child(veil)
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", _box(NAVY, 22, INK, 6, 8))
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.position = -size * 0.5 + Vector2(0, 24)
	card.size = size
	card.pivot_offset = size * 0.5
	veil.add_child(card)
	var head := _label(title, 36, YELLOW, 12)
	head.position = Vector2(30, 10)
	card.add_child(head)
	var x := _btn("×", Vector2(56, 52), CORAL, 30, 0.0, 6)
	x.position = Vector2(size.x - 74, 12)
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
	elif name_ == "wardrobe":
		_fill_wardrobe()
	var veil: ColorRect = popups[name_]
	veil.visible = true
	veil.modulate.a = 0.0
	var card: Control = veil.get_child(0)
	card.scale = Vector2(0.82, 0.82)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(veil, "modulate:a", 1.0, 0.14)
	tw.tween_property(card, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if name_ == "levels":
		_stagger(level_grid.get_children(), 0.1)
	elif name_ == "wardrobe":
		_stagger(wardrobe_info.get_children(), 0.1)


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
	level_grid.add_theme_constant_override("v_separation", 12)
	level_grid.position = Vector2(42, 74)
	card.add_child(level_grid)


func _fill_levels() -> void:
	for c in level_grid.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	for n in range(1, 10):
		var open: bool = n <= unlocked
		var b := _btn("", Vector2(260, 160), CREAM if open else Color(0.4, 0.42, 0.5), 18, 0.0, 8)
		level_grid.add_child(b)
		var thumb := _pic(A + "map%02d.jpg" % n, Vector2(10, 10), Vector2(240, 92))
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		thumb.modulate = Color(1, 1, 1) if open else Color(0.35, 0.35, 0.4)
		b.add_child(thumb)
		var nm := _label("%d  %s" % [n, NAMES[n - 1]], 18, INK, 0)
		nm.position = Vector2(14, 104)
		nm.size = Vector2(160, 40)
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(nm)
		var got: int = int(stars[n - 1])
		var sl := _label(("★".repeat(got) + "☆".repeat(3 - got)) if open else "未解锁", 20 if open else 16, Color(0.85, 0.5, 0.05) if open else CREAM, 0)
		sl.position = Vector2(170, 104)
		sl.size = Vector2(80, 40)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(sl)
		if open:
			b.pressed.connect(_pick.bind(n))
		else:
			b.pressed.connect(_say.bind("先通关第 %d 关" % (n - 1)))


func _build_help() -> void:
	var card := _popup_root("help", "玩法指南", Vector2(820, 520))
	var body := _label("· 左手拖动移动主厨，右手点平底锅挥锅\n· 点空地建炮塔，点炮塔升级或回收\n· 老鼠走到金门会偷走奶酪，20 块奶酪丢光就输\n· 敲碎木箱能拿奶酪；油桶一敲就炸\n· 蜂蜜减速后用辣椒点燃，触发焦糖炙烤\n· 蜂蜜减速后用肉丸砸中，留下拔丝陷阱\n· 通关按剩余奶酪给 1–3 星，星越多奖励越多\n· 奶酪在工坊里永久升级炮塔", 22, CREAM, 6)
	body.position = Vector2(40, 86)
	body.size = Vector2(740, 400)
	body.add_theme_constant_override("line_spacing", 10)
	card.add_child(body)


func _build_wardrobe() -> void:
	var card := _popup_root("wardrobe", "主厨外观", Vector2(1000, 470))
	wardrobe_info = Control.new()
	wardrobe_info.position = Vector2(34, 84)
	card.add_child(wardrobe_info)


func _fill_wardrobe() -> void:
	for c in wardrobe_info.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	var today: String = Time.get_date_string_from_system()
	var claimed: bool = String(cfg.get_value("daily", "day", "")) == today
	var daily := _btn("今日已领取" if claimed else "每日免费奶酪  +100", Vector2(330, 60), YELLOW, 22)
	daily.position = Vector2(520, -72)
	daily.disabled = claimed
	daily.pressed.connect(_claim_daily)
	wardrobe_info.add_child(daily)
	var x: float = 0.0
	spin = []
	for s in SKINS:
		var id: String = String(s[0])
		var plate := Panel.new()
		plate.add_theme_stylebox_override("panel", _box(Color(0.1, 0.11, 0.18), 16, YELLOW if id == skin else INK, 5, 6))
		plate.position = Vector2(x, 30)
		plate.size = Vector2(298, 320)
		wardrobe_info.add_child(plate)
		var stage3: Dictionary = _chef_stage(Vector2(250, 190), s[3], 3.7)
		var show_box: SubViewportContainer = stage3["box"]
		show_box.position = Vector2(24, -14)
		plate.add_child(show_box)
		spin.append(stage3["pivot"])
		var nm := _label(String(s[1]), 26, Color(1, 1, 1), 8)
		nm.position = Vector2(0, 166)
		nm.size = Vector2(298, 40)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plate.add_child(nm)
		var have: bool = owned.has(id)
		var text: String = "使用中" if id == skin else ("使用" if have else "%d 宝石" % int(s[2]))
		var go := _btn(text, Vector2(210, 62), CREAM if have else Color(0.72, 0.42, 0.98), 24)
		go.position = Vector2(44, 230)
		go.disabled = id == skin
		go.pressed.connect(_skin_press.bind(id, int(s[2])))
		plate.add_child(go)
		x += 317.0


func _claim_daily() -> void:
	cfg.set_value("daily", "day", Time.get_date_string_from_system())
	var was: int = cheese
	cheese += 100
	_store(was, -1)
	_fill_wardrobe()
	_say("奶酪 +100")


func _skin_press(id: String, price: int) -> void:
	var was: int = gems
	if not owned.has(id):
		if gems < price:
			_say("宝石不够")
			return
		gems -= price
		owned.append(id)
	skin = id
	_store(-1, was)
	if chef_model != null:
		_tint(chef_model, _skin_colour())
	_fill_wardrobe()
	_say("已换上新外观")


# ---------- workshop: three turret cards, the painting on its stand, the bars, the recipe, the upgrade

func _build_workshop() -> void:
	var root := _page_root("workshop")
	wk_root = Control.new()
	wk_root.set_anchors_preset(Control.PRESET_CENTER)
	wk_root.position = Vector2(-640, -360)
	wk_root.size = Vector2(1280, 720)
	wk_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(wk_root)


func _fill_workshop() -> void:
	for c in wk_root.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	var t: Array = TOWERS[wk_sel]
	var kind: String = String(t[0])
	var lv: int = int(wk[kind])
	wk_cards = []
	var shelf := Panel.new()
	shelf.add_theme_stylebox_override("panel", _box(Color(0.1, 0.1, 0.2, 0.72), 22, Color(0, 0, 0, 0), 0))
	shelf.position = Vector2(30, 102)
	shelf.size = Vector2(432, 578)
	wk_root.add_child(shelf)
	for i in TOWERS.size():
		var on: bool = i == wk_sel
		var card := Button.new()
		card.focus_mode = Control.FOCUS_NONE
		card.position = Vector2(18, 16 + 186 * i)
		card.size = Vector2(396, 172)
		var sb := _box(Color(0.5, 0.31, 0.16) if on else Color(0.2, 0.23, 0.33), 18, Color(1.0, 0.66, 0.2) if on else Color(0.36, 0.42, 0.58), 5, 6)
		if on:
			sb.shadow_color = Color(1.0, 0.6, 0.15, 0.55)
			sb.shadow_size = 14
		for st in ["normal", "hover", "pressed"]:
			card.add_theme_stylebox_override(st, sb)
		bind_juicy_button(card)
		wk_cards.append(card)
		card.pressed.connect(_pick_tower.bind(i))
		shelf.add_child(card)
		card.add_child(_pic(ART + String(TOWERS[i][5]), Vector2(12, 10), Vector2(170, 146)))
		var nm := _label(String(TOWERS[i][1]), 30, Color(1, 1, 1), 10)
		nm.position = Vector2(186, 36)
		card.add_child(nm)
		var lvl := _label("Lv.%d" % int(wk[String(TOWERS[i][0])]), 28, Color(1, 1, 1), 10)
		lvl.position = Vector2(190, 86)
		card.add_child(lvl)
		if on:
			var picked := _label("已选择", 22, Color(1.0, 0.72, 0.2), 8)
			picked.position = Vector2(70, 124)
			card.add_child(picked)
	# the stand: a cone of light, a glowing disc, the painting bobbing above it
	_pedestal(wk_root, Vector2(720, 548), 215.0, 420.0)
	wk_art = _pic(ART + String(t[5]), Vector2(492, 96), Vector2(456, 420))
	wk_root.add_child(wk_art)
	var dmg_k: float = 1.0 + 0.08 * float(lv - 1)
	var rng_k: float = 1.0 + 0.03 * float(lv - 1)
	var rows: Array = [["攻击力", float(t[2]) * dmg_k, 72.0], ["射速", 60.0 / float(t[3]), 150.0], ["射程", float(t[4]) * rng_k * 10.0, 72.0]]
	var y: float = 130.0
	for r in rows:
		var cap := _label(String(r[0]), 28, Color(1, 1, 1), 10)
		cap.position = Vector2(958, y)
		wk_root.add_child(cap)
		var lit: int = clampi(int(round(float(r[1]) / float(r[2]) * 8.0)), 1, 8)
		for c in 8:
			var cell := Panel.new()
			cell.add_theme_stylebox_override("panel", _box(YELLOW if c < lit else Color(0.09, 0.1, 0.2), 3, INK if c < lit else Color(0.2, 0.22, 0.36), 2, 2 if c < lit else 0))
			cell.position = Vector2(958 + 31 * c, y + 42)
			cell.size = Vector2(28, 20)
			wk_root.add_child(cell)
		var val := _label(str(int(round(float(r[1])))), 28, Color(1, 1, 1), 10)
		val.position = Vector2(1212, y + 30)
		wk_root.add_child(val)
		y += 76.0
	var recipe := Panel.new()
	recipe.add_theme_stylebox_override("panel", _box(Color(0.1, 0.1, 0.22, 0.92), 18, Color(0, 0, 0, 0), 0))
	recipe.position = Vector2(946, 376)
	recipe.size = Vector2(314, 150)
	wk_root.add_child(recipe)
	var meat: bool = kind == "meat"
	var left := _label("蜂蜜+肉丸 = " if meat else "蜂蜜+辣椒 = ", 21, Color(1, 1, 1), 8)
	left.position = Vector2(14, 12)
	recipe.add_child(left)
	var right := _label("拔丝陷阱" if meat else "焦糖炙烤暴击", 21, YELLOW, 8)
	right.position = Vector2(150, 12)
	recipe.add_child(right)
	recipe.add_child(_pic(ART + ("art_meat.png" if meat else "combo_chili.png"), Vector2(16, 62), Vector2(72, 72)))
	recipe.add_child(_pic(ART + "combo_honey.png", Vector2(122, 62), Vector2(72, 72)))
	recipe.add_child(_pic(ART + "combo_burst.png", Vector2(222, 58), Vector2(82, 78)))
	for mark in [["+", 94.0], ["=", 198.0]]:
		var sl := _label(String(mark[0]), 30, Color(1, 1, 1), 8)
		sl.position = Vector2(float(mark[1]), 76)
		recipe.add_child(sl)
	var note := _label("工坊等级 %d/5 · 每级攻击 +8%% 射程 +3%%" % lv, 15, Color(0.8, 0.85, 1.0), 5)
	note.position = Vector2(948, 536)
	wk_root.add_child(note)
	var cost: int = 150 * lv
	var up := _btn("已满级" if lv >= 5 else "升级 (%d      )" % cost, Vector2(316, 96), YELLOW, 38, 0.0, 12)
	up.add_theme_color_override("font_color", Color(1, 1, 1))
	up.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	up.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	up.add_theme_constant_override("outline_size", 12)
	up.position = Vector2(944, 574)
	up.disabled = lv >= 5
	up.pressed.connect(_upgrade.bind(kind, cost))
	wk_root.add_child(up)
	if lv < 5:
		up.add_child(_pic(ART + "icon_cheese.png", Vector2(214, 18), Vector2(52, 46)))


func _pick_tower(i: int) -> void:
	wk_sel = i
	_fill_workshop()


func _upgrade(kind: String, cost: int) -> void:
	if int(wk[kind]) >= 5:
		return
	if cheese < cost:
		_say("奶酪不够，去打一关或到商店看看")
		return
	var was: int = cheese
	cheese -= cost
	wk[kind] = int(wk[kind]) + 1
	_store(was, -1)
	_fill_workshop()
	_say("升级成功，下一场战斗生效")
	_sfx("upgrade")


# ---------- shop

func _build_shop() -> void:
	var root := _page_root("shop")
	shop_root = Control.new()
	shop_root.set_anchors_preset(Control.PRESET_CENTER)
	shop_root.position = Vector2(-640, -360)
	shop_root.size = Vector2(1280, 720)
	shop_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shop_root)


func _ribbon(parent: Control, text: String, pos: Vector2, size: Vector2, font_size: int) -> void:
	var rb := Panel.new()
	rb.add_theme_stylebox_override("panel", _box(Color(0.9, 0.42, 0.2), 6, Color(0.5, 0.2, 0.08), 4, 4))
	rb.position = pos
	rb.size = size
	parent.add_child(rb)
	var l := _label(text, font_size, Color(1, 1, 1), 10)
	l.size = size - Vector2(0, 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rb.add_child(l)


func _fill_shop() -> void:
	for c in shop_root.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	shop_cards = []
	var deal := Panel.new()
	deal.add_theme_stylebox_override("panel", _box(Color(0.17, 0.19, 0.27), 16, Color(0.9, 0.68, 0.3), 4, 6))
	deal.position = Vector2(72, 106)
	deal.size = Vector2(372, 588)
	shop_root.add_child(deal)
	shop_cards.append(deal)
	deal.add_child(_pic(ART + "shop_chest.png", Vector2(6, 78), Vector2(360, 286)))
	_ribbon(deal, "每日特惠礼盒", Vector2(-10, 14), Vector2(392, 68), 34)
	var what := _label("300 宝石 + 头像解锁", 26, Color(1, 1, 1), 10)
	what.position = Vector2(0, 372)
	what.size = Vector2(372, 40)
	what.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	deal.add_child(what)
	_ribbon(deal, "限购 · 3折", Vector2(-18, 420), Vector2(408, 58), 30)
	var buy := _btn("$1.99 / ¥12", Vector2(244, 74), YELLOW, 32, 0.0, 10)
	buy.add_theme_color_override("font_color", Color(1, 1, 1))
	buy.add_theme_constant_override("outline_size", 10)
	buy.position = Vector2(64, 494)
	buy.pressed.connect(_say.bind("内购还没有接入，暂时不能购买"))
	deal.add_child(buy)
	# picture, title, price text, gem price (0 = real money), what it gives
	var goods: Array = [
		["gem_1.png", "60 宝石", "¥6", 0, ""], ["gem_2.png", "300 宝石", "¥30", 0, ""], ["gem_3.png", "980 宝石", "¥98", 0, ""],
		["cheese_1.png", "1000 奶酪", "50", 50, "cheese1000"], ["cheese_2.png", "3000 奶酪", "120", 120, "cheese3000"], ["mystery_box.png", "传奇炮塔盲盒", "200", 200, "box"]]
	for row in 2:
		var tab := Panel.new()
		tab.add_theme_stylebox_override("panel", _box(Color(0.15, 0.17, 0.25), 8, Color(0, 0, 0, 0), 0, 0, -0.3))
		tab.position = Vector2(508, 88 + 312 * row)
		tab.size = Vector2(190, 44)
		shop_root.add_child(tab)
		var tl := _label("宝石充值" if row == 0 else "奶酪与盲盒", 26, Color(1, 1, 1), 8)
		tl.position = Vector2(20, 0)
		tl.size = Vector2(170, 40)
		tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tab.add_child(tl)
		for col in 3:
			var g: Array = goods[row * 3 + col]
			var card := Panel.new()
			card.add_theme_stylebox_override("panel", _box(Color(0.17, 0.19, 0.27), 14, INK, 5, 6, 0.04))
			card.position = Vector2(500 + 250 * col, 134 + 312 * row)
			card.size = Vector2(232, 250)
			shop_root.add_child(card)
			shop_cards.append(card)
			var name_lab := _label(String(g[1]), 28 if String(g[1]).length() <= 6 else 24, Color(1, 1, 1), 10)
			name_lab.position = Vector2(0, 8)
			name_lab.size = Vector2(232, 40)
			name_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			card.add_child(name_lab)
			card.add_child(_pic(ART + String(g[0]), Vector2(30, 52), Vector2(172, 124)))
			if row == 0 and col == 1:
				_ribbon(card, "首充双倍", Vector2(142, 56), Vector2(98, 34), 17)
			var price := _btn(String(g[2]) + ("      " if int(g[3]) > 0 else ""), Vector2(136, 50), YELLOW, 26, 0.0, 6)
			price.add_theme_color_override("font_color", Color(1, 1, 1))
			price.add_theme_color_override("font_hover_color", Color(1, 1, 1))
			price.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
			price.add_theme_constant_override("outline_size", 10)
			price.position = Vector2(48, 186)
			card.add_child(price)
			if int(g[3]) > 0:
				price.add_child(_pic(ART + "icon_gem.png", Vector2(78, 6), Vector2(34, 32)))
				price.pressed.connect(_buy.bind(String(g[4]), int(g[3])))
			else:
				price.pressed.connect(_say.bind("内购还没有接入，暂时不能购买"))


func _buy(what: String, price: int) -> void:
	if gems < price:
		_say("宝石不够")
		return
	var was_c: int = cheese
	var was_g: int = gems
	if what == "box":
		var open: Array = []
		for k in wk.keys():
			if int(wk[k]) < 5:
				open.append(k)
		if open.is_empty():
			_say("三种炮塔都已满级，盲盒先留着")
			return
		var k2: String = open[randi() % open.size()]
		wk[k2] = int(wk[k2]) + 1
		gems -= price
		for t in TOWERS:
			if t[0] == k2:
				_say("盲盒开出：%s 工坊等级 +1" % String(t[1]))
	else:
		gems -= price
		cheese += 1000 if what == "cheese1000" else 3000
		_say("奶酪 +%d" % (cheese - was_c))
		_sfx("coin")
	_store(was_c, was_g)


# ---------- the loading card between the menu and a battle

func _show_loading(until: float, then_go: bool) -> void:
	loading = Control.new()
	loading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(loading)
	var pic := TextureRect.new()
	pic.texture = load(ART + "bg_loading_1.jpg")
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loading.add_child(pic)
	var low := Control.new()
	low.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	low.position = Vector2(-640, -210)
	low.size = Vector2(1280, 210)
	loading.add_child(low)
	var cap := _label("正在热锅备战… 0%", 46, Color(1.0, 0.86, 0.45), 16)
	cap.position = Vector2(0, 0)
	cap.size = Vector2(1280, 64)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	low.add_child(cap)
	var track := Panel.new()
	track.add_theme_stylebox_override("panel", _box(Color(0.1, 0.08, 0.08), 22, Color(0.72, 0.68, 0.62), 6, 4))
	track.position = Vector2(232, 70)
	track.size = Vector2(816, 56)
	low.add_child(track)
	var fill := Panel.new()
	fill.add_theme_stylebox_override("panel", _box(Color(1.0, 0.62, 0.1), 16, Color(1.0, 0.86, 0.3), 4))
	fill.position = Vector2(10, 9)
	fill.size = Vector2(20, 34)
	track.add_child(fill)
	var rider := _pic(ART + "cheese_1.png", Vector2(0, -50), Vector2(64, 56))
	track.add_child(rider)
	var tip := Panel.new()
	tip.add_theme_stylebox_override("panel", _box(Color(0.1, 0.13, 0.2, 0.95), 10, INK, 4))
	tip.position = Vector2(290, 144)
	tip.size = Vector2(700, 48)
	low.add_child(tip)
	var tl := _label("小提示：" + String(TIPS[randi() % TIPS.size()]), 22, Color(1, 1, 1), 8)
	tl.size = Vector2(700, 44)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tip.add_child(tl)
	loading.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(loading, "modulate:a", 1.0, 0.12)
	tw.tween_method(_loading_step.bind(cap, fill, rider), 0.0, until, 1.0 * until).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if then_go:
		tw.tween_callback(get_tree().change_scene_to_file.bind("res://zt_game.tscn"))


func _loading_step(v: float, cap: Label, fill: Panel, rider: Control) -> void:
	cap.text = "正在热锅备战… %d%%" % int(v * 100.0)
	fill.size.x = 20.0 + 776.0 * v
	rider.position = Vector2(fill.size.x - 22.0, -48.0 + sin(v * 26.0) * 7.0)


func _pick(n: int) -> void:
	Engine.set_meta("zt_level", n)
	_show_loading(1.0, true)
