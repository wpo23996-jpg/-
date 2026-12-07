extends Node

const SAVE_PATH := "user://zaotai_save.json"

var player_name: String = "实习厨神"
var player_level: int = 18
var cheese: int = 1280
var gems: int = 340
var pass_level: int = 18
var pass_deluxe: bool = false

var selected_hero_id: String = "mech_chef"
var selected_mode: String = "defense" # "defense" | "cheese_rush"
var selected_stage: int = 1

const HEROES := {
	"mech_chef": {"name": "星际机甲主厨", "role": "近战击飞", "glb": "res://assets/zt/hero_mech_chef.glb", "color": Color(0.20, 0.56, 1.0)},
	"chili":     {"name": "烈焰辣椒妹",   "role": "远程灼烧", "glb": "res://assets/zt/hero_chili.glb",     "color": Color(0.95, 0.25, 0.22)},
	"honey":     {"name": "蜂蜜重装大叔", "role": "坦克减速", "glb": "res://assets/zt/hero_honey.glb",     "color": Color(0.98, 0.76, 0.14)},
	"smoothie":  {"name": "急冻冰沙师",   "role": "团队治疗", "glb": "res://assets/zt/hero_smoothie.glb",  "color": Color(0.28, 0.85, 0.92)},
	"sushi":     {"name": "寿司疾风忍",   "role": "高速刺客", "glb": "res://assets/zt/hero_sushi.glb",     "color": Color(0.25, 0.30, 0.55)},
}


func _ready() -> void:
	load_data()


func save_data() -> void:
	var data := {
		"player_name": player_name,
		"player_level": player_level,
		"cheese": cheese,
		"gems": gems,
		"pass_level": pass_level,
		"pass_deluxe": pass_deluxe,
		"selected_hero_id": selected_hero_id,
		"selected_mode": selected_mode,
		"selected_stage": selected_stage,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func load_data() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		cheese = int(parsed.get("cheese", cheese))
		gems = int(parsed.get("gems", gems))
		pass_level = int(parsed.get("pass_level", pass_level))
		pass_deluxe = bool(parsed.get("pass_deluxe", pass_deluxe))
		selected_hero_id = str(parsed.get("selected_hero_id", selected_hero_id))
		selected_mode = str(parsed.get("selected_mode", selected_mode))
		selected_stage = int(parsed.get("selected_stage", selected_stage))


func make_juicy_button(btn: Control) -> void:
	btn.pivot_offset = btn.size * 0.5
	btn.resized.connect(func(): btn.pivot_offset = btn.size * 0.5)
	if btn is BaseButton:
		btn.button_down.connect(func():
			var tw := btn.create_tween()
			tw.tween_property(btn, "scale", Vector2(0.90, 0.90), 0.06).set_trans(Tween.TRANS_QUAD)
		)
		btn.button_up.connect(func():
			var tw := btn.create_tween()
			tw.tween_property(btn, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		)


func make_pop_style(bg: Color, border: Color = Color(0.08, 0.11, 0.18), radius: int = 14, border_w: int = 4, shadow_h: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.04, 0.07, 0.14, 0.45)
	sb.shadow_size = 2
	sb.shadow_offset = Vector2(0, shadow_h)
	return sb
