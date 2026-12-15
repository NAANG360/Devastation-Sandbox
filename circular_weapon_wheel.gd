class_name CircularWeaponWheel
extends CanvasLayer

const WEAPON_DB := {
	"Fists":        {"icon": "🥊", "cat": "Melee",     "dmg": "30",  "rate": "Fast",    "desc": "Knockback fists (80 dmg in Overdrive)", "col": Color(0.95, 0.72, 0.25)},
	"Bat":          {"icon": "🏏", "cat": "Melee",     "dmg": "55",  "rate": "Med",     "desc": "Mega-yeet bat — sends NPCs flying!",     "col": Color(0.85, 0.52, 0.2)},
	"Pistol":       {"icon": "🔫", "cat": "Sidearm",   "dmg": "28",  "rate": "Fast",    "desc": "Crisp accurate sidearm",                 "col": Color(0.65, 0.75, 0.88)},
	"SMG":          {"icon": "⚡", "cat": "Auto",      "dmg": "14",  "rate": "Blazing", "desc": "Rapid-fire 4-round street spray",        "col": Color(0.25, 0.82, 1.0)},
	"Shotgun":      {"icon": "💥", "cat": "Heavy",     "dmg": "18x6","rate": "Slow",    "desc": "6-pellet close-range devastator",        "col": Color(1.0, 0.45, 0.15)},
	"Rifle":        {"icon": "🎯", "cat": "Assault",   "dmg": "20x3","rate": "Burst",   "desc": "Long-range 3-round tactical burst",      "col": Color(0.35, 0.85, 0.45)},
	"Sniper":       {"icon": "🔭", "cat": "Precision", "dmg": "160", "rate": "Slow",    "desc": "High-power laser rail shot (220m)",      "col": Color(0.95, 0.22, 0.32)},
	"Minigun":      {"icon": "🔥", "cat": "Heavy",     "dmg": "12x5","rate": "Insane",  "desc": "5-bullet hose of pure chaos!",           "col": Color(1.0, 0.65, 0.1)},
	"RPG":          {"icon": "🚀", "cat": "Explosive", "dmg": "260", "rate": "Heavy",   "desc": "Launches an actual explosive rocket!",   "col": Color(1.0, 0.25, 0.1)},
	"Plasma":       {"icon": "⚛️", "cat": "Sci-Fi",    "dmg": "65",  "rate": "Fast",    "desc": "Glowing cyan alien plasma bolts",        "col": Color(0.1, 0.95, 1.0)},
	"Impulse":      {"icon": "🌀", "cat": "Gadget",    "dmg": "25",  "rate": "Med",     "desc": "Gravity cannon — YEETS cars & NPCs!",    "col": Color(0.65, 0.3, 1.0)},
	"Flamethrower": {"icon": "☄️", "cat": "Special",   "dmg": "35",  "rate": "Stream",  "desc": "Short-range fireball blast!",            "col": Color(1.0, 0.38, 0.05)},
	"C4":           {"icon": "💣", "cat": "Explosive", "dmg": "200", "rate": "Remote",  "desc": "Sticky bomb — tap Detonate!",            "col": Color(0.95, 0.85, 0.15)}
}

var player: CharacterBody3D = null
var slots: Array[String] = ["Fists", "Pistol", "SMG", "Shotgun", "Rifle", "Sniper", "RPG", "C4"]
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
var swap_toggle_btn: Button = null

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

	# Subtle dark radial backdrop
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.04, 0.08, 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root_ctrl.add_child(dim)

	# Custom circular radial drawer
	wheel_canvas = Control.new()
	wheel_canvas.set_anchors_preset(Control.PRESET_CENTER)
	wheel_canvas.offset_left = -210
	wheel_canvas.offset_right = 210
	wheel_canvas.offset_top = -210
	wheel_canvas.offset_bottom = 210
	wheel_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wheel_canvas.draw.connect(_on_wheel_draw)
	root_ctrl.add_child(wheel_canvas)

	# Center Hub Info
	var hub := VBoxContainer.new()
	hub.set_anchors_preset(Control.PRESET_CENTER)
	hub.offset_left = -82
	hub.offset_right = 82
	hub.offset_top = -48
	hub.offset_bottom = 48
	hub.alignment = BoxContainer.ALIGNMENT_CENTER
	hub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(hub)

	center_title = Label.new()
	center_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_title.add_theme_font_size_override("font_size", 18)
	center_title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.3))
	hub.add_child(center_title)

	center_stats = Label.new()
	center_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	center_stats.add_theme_font_size_override("font_size", 11)
	center_stats.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0))
	hub.add_child(center_stats)

	# 8 Circular Slice Buttons placed mathematically around the circle!
	for i in range(8):
		var ang: float = -PI * 0.5 + (TAU / 8.0) * float(i)
		var rad: float = 142.0
		var cx: float = 210.0 + cos(ang) * rad
		var cy: float = 210.0 + sin(ang) * rad
		var btn := Button.new()
		btn.name = "SliceBtn_" + str(i)
		btn.focus_mode = Control.FOCUS_NONE
		btn.flat = true
		btn.position = Vector2(cx - 52.0, cy - 30.0)
		btn.size = Vector2(104.0, 60.0)
		btn.add_theme_font_size_override("font_size", 14)
		btn.add_theme_color_override("font_color", Color.WHITE)
		var slot_idx: int = i
		btn.button_down.connect(func(): _on_slice_tapped(slot_idx))
		wheel_canvas.add_child(btn)

	# Bottom Action Bar: Swap Loadout + Close
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bar.offset_left = -190
	bar.offset_right = 190
	bar.offset_top = -76
	bar.offset_bottom = -24
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 14)
	root_ctrl.add_child(bar)

	swap_toggle_btn = _make_btn("🔄 SWAP GUNS", Color(0.18, 0.55, 0.95))
	swap_toggle_btn.button_down.connect(_toggle_swap_panel)
	bar.add_child(swap_toggle_btn)

	var close_btn := _make_btn("✕ CLOSE", Color(0.82, 0.22, 0.22))
	close_btn.button_down.connect(close_wheel)
	bar.add_child(close_btn)

	# Loadout Swapper Drawer (lets you swap ANY of the 13 weapons into the selected slot!)
	swap_panel = PanelContainer.new()
	swap_panel.set_anchors_preset(Control.PRESET_CENTER)
	swap_panel.offset_left = -260
	swap_panel.offset_right = 260
	swap_panel.offset_top = -180
	swap_panel.offset_bottom = 175
	swap_panel.visible = false
	var sp_bg := StyleBoxFlat.new()
	sp_bg.bg_color = Color(0.07, 0.09, 0.15, 0.96)
	sp_bg.border_color = Color(0.25, 0.85, 1.0, 0.95)
	sp_bg.set_border_width_all(3)
	sp_bg.set_corner_radius_all(16)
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
	swap_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	swap_header.add_theme_font_size_override("font_size", 18)
	swap_header.add_theme_color_override("font_color", Color(1.0, 0.9, 0.25))
	sv.add_child(swap_header)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sv.add_child(scroll)

	swap_grid = GridContainer.new()
	swap_grid.columns = 3
	swap_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	swap_grid.add_theme_constant_override("h_separation", 8)
	swap_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(swap_grid)

	var back_btn := _make_btn("⬅ BACK TO WHEEL", Color(0.25, 0.65, 0.35))
	back_btn.button_down.connect(_toggle_swap_panel)
	sv.add_child(back_btn)

	_refresh_labels()

func _make_btn(txt: String, col: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(150, 46)
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", Color.WHITE)
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(12)
	sb.border_color = Color(1, 1, 1, 0.8)
	sb.set_border_width_all(2)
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
	swap_header.text = "🔫 SWAP SLOT #%d (%s) — PICK ANY WEAPON" % [selected_slot + 1, slots[selected_slot]]
	for w_name_var in WEAPON_DB.keys():
		var w_name: String = str(w_name_var)
		var info: Dictionary = WEAPON_DB[w_name] as Dictionary
		var b := Button.new()
		b.text = "%s %s\n%s" % [str(info["icon"]), w_name, str(info["cat"])]
		b.custom_minimum_size = Vector2(148, 56)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 13)
		var sb := StyleBoxFlat.new()
		sb.bg_color = (info["col"] as Color).darkened(0.45)
		sb.border_color = info["col"] as Color
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(10)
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
	center_title.text = "%s %s" % [str(info["icon"]), cur]
	center_stats.text = "DMG: %s • %s\n%s" % [str(info["dmg"]), str(info["rate"]), str(info["desc"])]
	for i in range(8):
		var btn: Button = wheel_canvas.get_node_or_null("SliceBtn_" + str(i)) as Button
		if is_instance_valid(btn):
			var wn: String = slots[i]
			var wi: Dictionary = WEAPON_DB.get(wn, WEAPON_DB["Fists"]) as Dictionary
			btn.text = "%s\n%s" % [str(wi["icon"]), wn]

func _on_wheel_draw():
	var center := Vector2(210.0, 210.0)
	var outer_r: float = 198.0
	var inner_r: float = 82.0
	var slice_ang: float = TAU / 8.0

	# Draw 8 crisp circular pie-ring wedges!
	for i in range(8):
		var a0: float = -PI * 0.5 + slice_ang * (float(i) - 0.5) + 0.03
		var a1: float = -PI * 0.5 + slice_ang * (float(i) + 0.5) - 0.03
		var wn: String = slots[i]
		var wi: Dictionary = WEAPON_DB.get(wn, WEAPON_DB["Fists"]) as Dictionary
		var accent: Color = wi["col"] as Color
		var fill_col: Color = accent.darkened(0.35) if i == selected_slot else Color(0.11, 0.13, 0.2, 0.92)
		var border_col: Color = Color(1.0, 0.92, 0.25) if i == selected_slot else accent
		_draw_ring_wedge(center, inner_r, outer_r, a0, a1, fill_col, border_col)

	# Center Hub Circle
	wheel_canvas.draw_circle(center, inner_r - 4.0, Color(0.06, 0.08, 0.13, 0.96))
	wheel_canvas.draw_arc(center, inner_r - 4.0, 0.0, TAU, 40, Color(1.0, 0.85, 0.2), 3.0, true)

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
	wheel_canvas.draw_arc(center, r_out, a0, a1, steps, border_col, 3.0, true)
