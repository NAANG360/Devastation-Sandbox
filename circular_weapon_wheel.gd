class_name CircularWeaponWheel
extends CanvasLayer

const WEAPON_DB := {
	"Fists":        {"cat": "Melee",     "dmg": "30",   "rate": "Fast",   "desc": "Close-range punch"},
	"Bat":          {"cat": "Melee",     "dmg": "55",   "rate": "Medium", "desc": "Heavy knockback bat"},
	"Pistol":       {"cat": "Sidearm",   "dmg": "28",   "rate": "Fast",   "desc": "Accurate 9mm sidearm"},
	"SMG":          {"cat": "Auto",      "dmg": "14x4", "rate": "Rapid",  "desc": "4-round compact burst"},
	"Shotgun":      {"cat": "Heavy",     "dmg": "18x6", "rate": "Slow",   "desc": "6-pellet buckshot"},
	"Rifle":        {"cat": "Assault",   "dmg": "20x3", "rate": "Burst",  "desc": "3-round assault rifle"},
	"Sniper":       {"cat": "Precision", "dmg": "160",  "rate": "Slow",   "desc": "Long-range bolt action"},
	"Minigun":      {"cat": "Heavy",     "dmg": "12x5", "rate": "Rapid",  "desc": "Rotary multi-barrel"},
	"RPG":          {"cat": "Explosive", "dmg": "260",  "rate": "Slow",   "desc": "High-explosive rocket"},
	"Plasma":       {"cat": "Energy",    "dmg": "65",   "rate": "Fast",   "desc": "Precision energy bolt"},
	"Impulse":      {"cat": "Gadget",    "dmg": "25",   "rate": "Medium", "desc": "Launches targets away"},
	"Flamethrower": {"cat": "Special",   "dmg": "35",   "rate": "Stream", "desc": "Close-range fire jet"},
	"C4":           {"cat": "Explosive", "dmg": "200",  "rate": "Remote", "desc": "Remote sticky charge"},
	"Grapple":      {"cat": "Gadget",    "dmg": "0",    "rate": "Fast",   "desc": "Grappling hook launcher"}
}

var player: CharacterBody3D = null
var slots: Array[String] = ["Fists", "Pistol", "SMG", "Shotgun", "Rifle", "Sniper", "RPG", "Grapple"]
var selected_slot: int = 0
var is_open: bool = false
var swap_mode: bool = false

var root_ctrl: Control = null
var wheel_canvas: Control = null
var center_title: Label = null
var center_stats: Label = null
var swap_panel: PanelContainer = null
var swap_grid: GridContainer = null
var swap_header: Label = null

func _ready():
	layer = 85
	process_mode = Node.PROCESS_MODE_ALWAYS
	player = get_parent() as CharacterBody3D
	_build_ui()
	root_ctrl.visible = false

func _build_ui():
	root_ctrl = Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root_ctrl)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.05, 0.06, 0.58)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root_ctrl.add_child(dim)

	wheel_canvas = Control.new()
	wheel_canvas.set_anchors_preset(Control.PRESET_CENTER)
	wheel_canvas.offset_left = -205
	wheel_canvas.offset_right = 205
	wheel_canvas.offset_top = -205
	wheel_canvas.offset_bottom = 205
	wheel_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wheel_canvas.draw.connect(_on_wheel_draw)
	root_ctrl.add_child(wheel_canvas)

	var hub := VBoxContainer.new()
	hub.set_anchors_preset(Control.PRESET_CENTER)
	hub.offset_left = -76
	hub.offset_right = 76
	hub.offset_top = -44
	hub.offset_bottom = 44
	hub.alignment = BoxContainer.ALIGNMENT_CENTER
	hub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(hub)

	center_title = Label.new()
	center_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_title.add_theme_font_size_override("font_size", 18)
	center_title.add_theme_color_override("font_color", Color(0.95, 0.72, 0.24))
	hub.add_child(center_title)

	center_stats = Label.new()
	center_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	center_stats.add_theme_font_size_override("font_size", 11)
	center_stats.add_theme_color_override("font_color", Color(0.84, 0.84, 0.86))
	hub.add_child(center_stats)

	for i in range(8):
		var ang: float = -PI * 0.5 + (TAU / 8.0) * float(i)
		var rad: float = 138.0
		var cx: float = 205.0 + cos(ang) * rad
		var cy: float = 205.0 + sin(ang) * rad
		var btn := Button.new()
		btn.name = "SliceBtn_" + str(i)
		btn.focus_mode = Control.FOCUS_NONE
		btn.flat = true
		btn.position = Vector2(cx - 50.0, cy - 26.0)
		btn.size = Vector2(100.0, 52.0)
		btn.add_theme_font_size_override("font_size", 14)
		btn.add_theme_color_override("font_color", Color(0.96, 0.96, 0.94))
		var slot_idx: int = i
		btn.button_down.connect(func(): _on_slice_tapped(slot_idx))
		wheel_canvas.add_child(btn)

	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bar.offset_left = -180
	bar.offset_right = 180
	bar.offset_top = -72
	bar.offset_bottom = -24
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 12)
	root_ctrl.add_child(bar)

	var swap_btn := _make_btn("Swap Loadout", Color(0.22, 0.23, 0.26))
	swap_btn.button_down.connect(_toggle_swap_panel)
	bar.add_child(swap_btn)

	var close_btn := _make_btn("Close", Color(0.56, 0.18, 0.18))
	close_btn.button_down.connect(close_wheel)
	bar.add_child(close_btn)

	swap_panel = PanelContainer.new()
	swap_panel.set_anchors_preset(Control.PRESET_CENTER)
	swap_panel.offset_left = -255
	swap_panel.offset_right = 255
	swap_panel.offset_top = -175
	swap_panel.offset_bottom = 175
	swap_panel.visible = false
	var sp_bg := StyleBoxFlat.new()
	sp_bg.bg_color = Color(0.11, 0.11, 0.12, 0.97)
	sp_bg.border_color = Color(0.32, 0.32, 0.36)
	sp_bg.set_border_width_all(2)
	sp_bg.set_corner_radius_all(6)
	sp_bg.content_margin_left = 14
	sp_bg.content_margin_right = 14
	sp_bg.content_margin_top = 12
	sp_bg.content_margin_bottom = 12
	swap_panel.add_theme_stylebox_override("panel", sp_bg)
	root_ctrl.add_child(swap_panel)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 8)
	swap_panel.add_child(sv)

	swap_header = Label.new()
	swap_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	swap_header.add_theme_font_size_override("font_size", 16)
	swap_header.add_theme_color_override("font_color", Color(0.95, 0.72, 0.24))
	sv.add_child(swap_header)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sv.add_child(scroll)

	swap_grid = GridContainer.new()
	swap_grid.columns = 3
	swap_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	swap_grid.add_theme_constant_override("h_separation", 6)
	swap_grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(swap_grid)

	var back_btn := _make_btn("Back to Wheel", Color(0.22, 0.23, 0.26))
	back_btn.button_down.connect(_toggle_swap_panel)
	sv.add_child(back_btn)

	_refresh_labels()

func _make_btn(txt: String, col: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(145, 42)
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", Color(0.96, 0.96, 0.94))
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(4)
	sb.border_color = Color(0.38, 0.38, 0.42)
	sb.set_border_width_all(1)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)
	return b

func toggle_wheel():
	if is_open:
		close_wheel()
	else:
		open_wheel(false)

func open_wheel(open_in_swap_mode: bool = false):
	is_open = true
	swap_mode = open_in_swap_mode
	root_ctrl.visible = true
	swap_panel.visible = swap_mode
	wheel_canvas.visible = not swap_mode
	if swap_mode:
		_rebuild_swap_grid()
	_refresh_labels()
	wheel_canvas.queue_redraw()

func close_wheel():
	is_open = false
	swap_mode = false
	root_ctrl.visible = false
	swap_panel.visible = false
	if is_instance_valid(player) and player.has_method("_sync_crosshair_visibility"):
		player._sync_crosshair_visibility()

func _toggle_swap_panel():
	swap_mode = not swap_mode
	swap_panel.visible = swap_mode
	wheel_canvas.visible = not swap_mode
	if swap_mode:
		_rebuild_swap_grid()
	else:
		_refresh_labels()
		wheel_canvas.queue_redraw()

func _on_slice_tapped(idx: int):
	selected_slot = idx
	var w_name: String = slots[idx]
	if is_instance_valid(player) and player.has_method("rpc_equip_weapon"):
		player.rpc("rpc_equip_weapon", w_name)
	_refresh_labels()
	wheel_canvas.queue_redraw()
	close_wheel()

func _rebuild_swap_grid():
	for c in swap_grid.get_children():
		c.queue_free()
	swap_header.text = "Slot %d (%s) — Choose Weapon" % [selected_slot + 1, slots[selected_slot]]
	for w_name_var in WEAPON_DB.keys():
		var w_name: String = str(w_name_var)
		var info: Dictionary = WEAPON_DB[w_name] as Dictionary
		var b := Button.new()
		b.text = "%s\n%s • DMG %s" % [w_name, str(info["cat"]), str(info["dmg"])]
		b.custom_minimum_size = Vector2(148, 52)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_color_override("font_color", Color(0.95, 0.95, 0.93))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.18, 0.19, 0.21)
		sb.border_color = Color(0.35, 0.36, 0.40)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(4)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.add_theme_stylebox_override("pressed", sb)
		var chosen: String = w_name
		b.button_down.connect(func():
			slots[selected_slot] = chosen
			if is_instance_valid(player) and player.has_method("rpc_equip_weapon"):
				player.rpc("rpc_equip_weapon", chosen)
			_toggle_swap_panel()
		)
		swap_grid.add_child(b)

func _refresh_labels():
	var cur: String = slots[selected_slot]
	var info: Dictionary = WEAPON_DB.get(cur, WEAPON_DB["Fists"]) as Dictionary
	center_title.text = cur
	center_stats.text = "DMG %s  |  %s\n%s" % [str(info["dmg"]), str(info["rate"]), str(info["desc"])]
	for i in range(8):
		var btn: Button = wheel_canvas.get_node_or_null("SliceBtn_" + str(i)) as Button
		if is_instance_valid(btn):
			btn.text = slots[i]

func _on_wheel_draw():
	var center := Vector2(205.0, 205.0)
	var outer_r: float = 192.0
	var inner_r: float = 80.0
	var slice_ang: float = TAU / 8.0

	for i in range(8):
		var a0: float = -PI * 0.5 + slice_ang * (float(i) - 0.5) + 0.025
		var a1: float = -PI * 0.5 + slice_ang * (float(i) + 0.5) - 0.025
		var fill_col: Color = Color(0.28, 0.24, 0.16, 0.96) if i == selected_slot else Color(0.12, 0.13, 0.15, 0.94)
		var border_col: Color = Color(0.95, 0.72, 0.24) if i == selected_slot else Color(0.32, 0.34, 0.38)
		_draw_ring_wedge(center, inner_r, outer_r, a0, a1, fill_col, border_col)

	wheel_canvas.draw_circle(center, inner_r - 3.0, Color(0.09, 0.09, 0.10, 0.97))
	wheel_canvas.draw_arc(center, inner_r - 3.0, 0.0, TAU, 40, Color(0.38, 0.38, 0.42), 2.0, true)

func _draw_ring_wedge(center: Vector2, r_in: float, r_out: float, a0: float, a1: float, fill_col: Color, border_col: Color):
	var pts := PackedVector2Array()
	var steps: int = 10
	for s in range(steps + 1):
		var a: float = lerpf(a0, a1, float(s) / float(steps))
		pts.append(center + Vector2(cos(a), sin(a)) * r_out)
	for s in range(steps, -1, -1):
		var a: float = lerpf(a0, a1, float(s) / float(steps))
		pts.append(center + Vector2(cos(a), sin(a)) * r_in)
	wheel_canvas.draw_colored_polygon(pts, fill_col)
	wheel_canvas.draw_arc(center, r_out, a0, a1, steps, border_col, 2.0, true)
