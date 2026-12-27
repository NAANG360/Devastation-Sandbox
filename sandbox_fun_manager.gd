class_name SandboxFunManager
extends CanvasLayer

var player: CharacterBody3D = null

# Chaos Score & Combo
var chaos_score: int = 0
var combo_count: int = 0
var combo_timer: float = 0.0
const COMBO_WINDOW: float = 5.5

# Overdrive (Everyday Player Super-Mode!)
var overdrive_charge: float = 0.0
var is_overdrive: bool = false
var overdrive_timer: float = 0.0
const OVERDRIVE_DURATION: float = 15.0

# Car Nitro & Hydraulics Hop
var nitro_fuel: float = 1.0
var is_nitro_held: bool = false
var hop_requested: bool = false
var hop_cooldown: float = 0.0

# On-foot Dash
var dash_cooldown: float = 0.0

# Moon Gravity & Playground Mode Toggles
var moon_gravity: bool = false
var playground_mode: bool = false

# Everyday Power-Up Timers (from Golden Chaos Crates)
var super_jump_timer: float = 0.0
var invincible_timer: float = 0.0
var fall_safe_timer: float = 0.0

# Grappling Hook (Just Cause style!)
var is_grappling: bool = false
var grapple_target: Vector3 = Vector3.ZERO
var grapple_timer: float = 0.0
var grapple_cooldown: float = 0.0
var grapple_beam: MeshInstance3D = null

# Air Ground-Slam
var is_slamming: bool = false
var slam_cooldown: float = 0.0

# Active World Collectibles (1 ring + 1 crate max for mobile FPS)
var active_ring: Node3D = null
var active_crate: Node3D = null
var crate_respawn_timer: float = 18.0
var ring_respawn_timer: float = 5.0
var grapple_btn: Button = null
var slap_btn: Button = null
var powerup_label: Label = null

# Dynamic Mini-Challenges
var challenge_type: String = ""
var challenge_title: String = ""
var challenge_goal: float = 2.0
var challenge_progress: float = 0.0
var challenge_timer: float = 0.0
var challenge_cooldown: float = 6.0
var last_challenge_idx: int = -1

# Camera micro-shake
var shake_strength: float = 0.0
var shake_timer: float = 0.0

# Procedural world toys (capped for mobile FPS)
var spawned_ramps: Array[Node3D] = []
var spawned_barrels: Array[Node3D] = []
var world_prop_timer: float = 5.0
const MAX_RAMPS: int = 4
const MAX_BARRELS: int = 8

# UI Nodes
var chaos_label: Label = null
var rank_label: Label = null
var combo_label: Label = null
var combo_bar: ProgressBar = null
var overdrive_bar: ProgressBar = null
var overdrive_btn: Button = null
var challenge_panel: PanelContainer = null
var challenge_label: Label = null
var popup_label: Label = null
var hitmarker_label: Label = null
var dash_btn: Button = null
var nitro_btn: Button = null
var hop_btn: Button = null
var flip_car_btn: Button = null
var slowmo_btn: Button = null
var cash_label: Label = null
var cash: int = 0
var slowmo_active: bool = false
var overdrive_border: ColorRect = null

var popup_tween: Tween = null
var hitmarker_tween: Tween = null

func _ready():
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	player = get_parent() as CharacterBody3D
	_build_ui()
	call_deferred("_spawn_initial_world_toys")

func _build_ui():
	# Golden screen edge glow when Overdrive is active
	overdrive_border = ColorRect.new()
	overdrive_border.set_anchors_preset(Control.PRESET_FULL_RECT)
	overdrive_border.color = Color(1.0, 0.78, 0.1, 0.0)
	overdrive_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overdrive_border)

	# --- TOP-LEFT: Compact Chaos & Combo Pill ---
	var top_box := PanelContainer.new()
	top_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	top_box.offset_left = 14
	top_box.offset_top = 14
	top_box.offset_right = 235
	top_box.offset_bottom = 116
	top_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.07, 0.11, 0.72)
	bg.border_color = Color(1.0, 0.65, 0.1, 0.85)
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(12)
	bg.content_margin_left = 10
	bg.content_margin_right = 10
	bg.content_margin_top = 6
	bg.content_margin_bottom = 6
	top_box.add_theme_stylebox_override("panel", bg)
	add_child(top_box)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_box.add_child(v)

	var row1 := HBoxContainer.new()
	row1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(row1)

	chaos_label = Label.new()
	chaos_label.text = "🔥 CHAOS: 0"
	chaos_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chaos_label.add_theme_font_size_override("font_size", 18)
	chaos_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.5))
	row1.add_child(chaos_label)

	combo_label = Label.new()
	combo_label.text = ""
	combo_label.add_theme_font_size_override("font_size", 18)
	combo_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.2))
	row1.add_child(combo_label)

	rank_label = Label.new()
	rank_label.text = "RANK: ROOKIE"
	rank_label.add_theme_font_size_override("font_size", 12)
	rank_label.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0))
	v.add_child(rank_label)

	combo_bar = ProgressBar.new()
	combo_bar.min_value = 0.0
	combo_bar.max_value = COMBO_WINDOW
	combo_bar.value = 0.0
	combo_bar.show_percentage = false
	combo_bar.custom_minimum_size = Vector2(0, 5)
	combo_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cb_fill := StyleBoxFlat.new()
	cb_fill.bg_color = Color(1.0, 0.35, 0.15)
	cb_fill.set_corner_radius_all(3)
	combo_bar.add_theme_stylebox_override("fill", cb_fill)
	v.add_child(combo_bar)

	overdrive_bar = ProgressBar.new()
	overdrive_bar.min_value = 0.0
	overdrive_bar.max_value = 100.0
	overdrive_bar.value = 0.0
	overdrive_bar.show_percentage = false
	overdrive_bar.custom_minimum_size = Vector2(0, 8)
	overdrive_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ob_fill := StyleBoxFlat.new()
	ob_fill.bg_color = Color(1.0, 0.82, 0.12)
	ob_fill.set_corner_radius_all(4)
	overdrive_bar.add_theme_stylebox_override("fill", ob_fill)
	v.add_child(overdrive_bar)

	# --- TOP-CENTER: Mini-Challenge Pill ---
	challenge_panel = PanelContainer.new()
	challenge_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	challenge_panel.offset_left = -185
	challenge_panel.offset_right = 185
	challenge_panel.offset_top = 12
	challenge_panel.offset_bottom = 52
	challenge_panel.visible = false
	challenge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cbg := StyleBoxFlat.new()
	cbg.bg_color = Color(0.08, 0.12, 0.2, 0.82)
	cbg.border_color = Color(0.25, 0.85, 1.0, 0.9)
	cbg.set_border_width_all(2)
	cbg.set_corner_radius_all(14)
	cbg.content_margin_left = 12
	cbg.content_margin_right = 12
	cbg.content_margin_top = 5
	cbg.content_margin_bottom = 5
	challenge_panel.add_theme_stylebox_override("panel", cbg)
	add_child(challenge_panel)

	challenge_label = Label.new()
	challenge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	challenge_label.add_theme_font_size_override("font_size", 15)
	challenge_label.add_theme_color_override("font_color", Color(0.85, 0.97, 1.0))
	challenge_panel.add_child(challenge_label)

	# --- CENTER-TOP: Arcade Action Feed Popup ---
	popup_label = Label.new()
	popup_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	popup_label.offset_left = -220
	popup_label.offset_right = 220
	popup_label.offset_top = 64
	popup_label.offset_bottom = 112
	popup_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup_label.add_theme_font_size_override("font_size", 26)
	popup_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.2))
	popup_label.add_theme_color_override("font_outline_color", Color.BLACK)
	popup_label.add_theme_constant_override("outline_size", 6)
	popup_label.modulate.a = 0.0
	popup_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(popup_label)

	# --- CENTER: Hitmarker Crosshair Flash ---
	hitmarker_label = Label.new()
	hitmarker_label.set_anchors_preset(Control.PRESET_CENTER)
	hitmarker_label.offset_left = -24
	hitmarker_label.offset_right = 24
	hitmarker_label.offset_top = -24
	hitmarker_label.offset_bottom = 24
	hitmarker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hitmarker_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hitmarker_label.text = "✕"
	hitmarker_label.add_theme_font_size_override("font_size", 28)
	hitmarker_label.add_theme_color_override("font_color", Color(1.0, 0.25, 0.2))
	hitmarker_label.add_theme_color_override("font_outline_color", Color.BLACK)
	hitmarker_label.add_theme_constant_override("outline_size", 4)
	hitmarker_label.modulate.a = 0.0
	hitmarker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hitmarker_label)

	# --- OVERDRIVE ACTIVATION BUTTON (Appears when meter hits 100%) ---
	overdrive_btn = _make_action_button("⚡ OVERDRIVE!", Color(0.95, 0.65, 0.05))
	overdrive_btn.set_anchors_preset(Control.PRESET_TOP_LEFT)
	overdrive_btn.offset_left = 14
	overdrive_btn.offset_top = 124
	overdrive_btn.offset_right = 188
	overdrive_btn.offset_bottom = 172
	overdrive_btn.visible = false
	overdrive_btn.button_down.connect(activate_overdrive)
	add_child(overdrive_btn)

	# --- POWER-UP STATUS PILL (Below Overdrive btn) ---
	powerup_label = Label.new()
	powerup_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	powerup_label.offset_left = 16
	powerup_label.offset_top = 178
	powerup_label.offset_right = 270
	powerup_label.offset_bottom = 208
	powerup_label.add_theme_font_size_override("font_size", 14)
	powerup_label.add_theme_color_override("font_color", Color(0.35, 1.0, 0.7))
	powerup_label.add_theme_color_override("font_outline_color", Color.BLACK)
	powerup_label.add_theme_constant_override("outline_size", 4)
	powerup_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(powerup_label)

	# --- CASH COUNTER (Top-left below powerup pill) ---
	cash_label = Label.new()
	cash_label.text = "$0"
	cash_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	cash_label.offset_left = 16
	cash_label.offset_top = 208
	cash_label.offset_right = 180
	cash_label.offset_bottom = 238
	cash_label.add_theme_font_size_override("font_size", 18)
	cash_label.add_theme_color_override("font_color", Color(0.68, 0.92, 0.64))
	cash_label.add_theme_color_override("font_outline_color", Color(0.08, 0.08, 0.1))
	cash_label.add_theme_constant_override("outline_size", 4)
	cash_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cash_label)

	# --- BULLET-TIME SLOW-MO TOGGLE (Top-left below cash) ---
	slowmo_btn = _make_action_button("SLOW-MO", Color(0.2, 0.21, 0.24))
	slowmo_btn.set_anchors_preset(Control.PRESET_TOP_LEFT)
	slowmo_btn.offset_left = 14
	slowmo_btn.offset_top = 244
	slowmo_btn.offset_right = 122
	slowmo_btn.offset_bottom = 282
	slowmo_btn.add_theme_font_size_override("font_size", 13)
	slowmo_btn.button_down.connect(toggle_slowmo)
	add_child(slowmo_btn)

	# --- ON-FOOT GRAPPLE HOOK BUTTON ---
	grapple_btn = _make_action_button("GRAPPLE", Color(0.2, 0.22, 0.25))
	grapple_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	grapple_btn.offset_left = -132
	grapple_btn.offset_right = -18
	grapple_btn.offset_top = -370
	grapple_btn.offset_bottom = -320
	grapple_btn.button_down.connect(_on_grapple_pressed)
	add_child(grapple_btn)

	# --- ON-FOOT SUPER RAGDOLL SLAP BUTTON ---
	slap_btn = _make_action_button("SLAP", Color(0.86, 0.32, 0.14))
	slap_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	slap_btn.offset_left = -132
	slap_btn.offset_right = -18
	slap_btn.offset_top = -432
	slap_btn.offset_bottom = -382
	slap_btn.button_down.connect(func():
		if is_instance_valid(player) and player.has_method("trigger_super_slap"):
			player.trigger_super_slap()
	)
	add_child(slap_btn)

	# --- ON-FOOT DASH / AIR SLAM BUTTON ---
	dash_btn = _make_action_button("DASH", Color(0.24, 0.34, 0.46))
	dash_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	dash_btn.offset_left = -132
	dash_btn.offset_right = -18
	dash_btn.offset_top = -308
	dash_btn.offset_bottom = -258
	dash_btn.button_down.connect(_on_dash_pressed)
	add_child(dash_btn)

	# --- DRIVING NITRO, HOP & FLIP/REPAIR BUTTONS ---
	nitro_btn = _make_action_button("NITRO", Color(0.68, 0.26, 0.16))
	nitro_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	nitro_btn.offset_left = -136
	nitro_btn.offset_right = -18
	nitro_btn.offset_top = -232
	nitro_btn.offset_bottom = -174
	nitro_btn.visible = false
	nitro_btn.button_down.connect(func(): is_nitro_held = true)
	nitro_btn.button_up.connect(func(): is_nitro_held = false)
	add_child(nitro_btn)

	hop_btn = _make_action_button("HOP", Color(0.22, 0.48, 0.30))
	hop_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hop_btn.offset_left = -244
	hop_btn.offset_right = -146
	hop_btn.offset_top = -232
	hop_btn.offset_bottom = -174
	hop_btn.visible = false
	hop_btn.button_down.connect(_on_hop_pressed)
	add_child(hop_btn)

	flip_car_btn = _make_action_button("FLIP / FIX", Color(0.24, 0.25, 0.28))
	flip_car_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	flip_car_btn.offset_left = -244
	flip_car_btn.offset_right = -146
	flip_car_btn.offset_top = -294
	flip_car_btn.offset_bottom = -244
	flip_car_btn.add_theme_font_size_override("font_size", 13)
	flip_car_btn.visible = false
	flip_car_btn.button_down.connect(_on_flip_car_pressed)
	add_child(flip_car_btn)

	# Clean icon HUD: hide bulky AI cards; convert Dash & Nitro into sleek small round icon buttons
	top_box.visible = false
	challenge_panel.visible = false
	overdrive_btn.visible = false
	powerup_label.visible = false
	slowmo_btn.visible = false
	grapple_btn.visible = false
	slap_btn.visible = false
	hop_btn.visible = false
	flip_car_btn.visible = false

	# Small round DASH button with crisp forward arrow icon (on-foot)
	dash_btn.text = ""
	dash_btn.offset_left = -78
	dash_btn.offset_right = -24
	dash_btn.offset_top = -310
	dash_btn.offset_bottom = -256
	var d_st := StyleBoxFlat.new()
	d_st.bg_color = Color(0.11, 0.13, 0.16, 0.88)
	d_st.border_color = Color(0.45, 0.72, 0.95, 0.92)
	d_st.set_border_width_all(2)
	d_st.set_corner_radius_all(27)
	dash_btn.add_theme_stylebox_override("normal", d_st)
	dash_btn.add_theme_stylebox_override("hover", d_st)
	dash_btn.draw.connect(func():
		var c := dash_btn.size * 0.5
		# Forward arrow shaft + chevron
		dash_btn.draw_line(c + Vector2(-12, 0), c + Vector2(10, 0), Color(0.92, 0.96, 1.0), 3.0)
		dash_btn.draw_line(c + Vector2(2, -9), c + Vector2(12, 0), Color(0.92, 0.96, 1.0), 3.0)
		dash_btn.draw_line(c + Vector2(2, 9), c + Vector2(12, 0), Color(0.92, 0.96, 1.0), 3.0)
	)

	# Small round NITRO button with crisp NOS canister icon (in car)
	nitro_btn.text = ""
	nitro_btn.offset_left = -78
	nitro_btn.offset_right = -24
	nitro_btn.offset_top = -310
	nitro_btn.offset_bottom = -256
	var n_st := StyleBoxFlat.new()
	n_st.bg_color = Color(0.11, 0.13, 0.16, 0.88)
	n_st.border_color = Color(0.22, 0.68, 0.98, 0.95)
	n_st.set_border_width_all(2)
	n_st.set_corner_radius_all(27)
	nitro_btn.add_theme_stylebox_override("normal", n_st)
	nitro_btn.add_theme_stylebox_override("hover", n_st)
	nitro_btn.draw.connect(func():
		var c := nitro_btn.size * 0.5
		# NOS canister body + neck + valve + flame accent
		nitro_btn.draw_rect(Rect2(c + Vector2(-8, -7), Vector2(16, 20)), Color(0.16, 0.58, 0.96))
		nitro_btn.draw_rect(Rect2(c + Vector2(-8, -1), Vector2(16, 6)), Color(0.96, 0.96, 0.96))
		nitro_btn.draw_rect(Rect2(c + Vector2(-4, -12), Vector2(8, 5)), Color(0.75, 0.78, 0.82))
		nitro_btn.draw_rect(Rect2(c + Vector2(-6, -15), Vector2(12, 3)), Color(0.96, 0.32, 0.18))
	)

	# Small round BACKPACK icon button for Inventory & Armor
	var bag_btn := Button.new()
	bag_btn.name = "InventoryIconBtn"
	bag_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	bag_btn.offset_left = -78
	bag_btn.offset_right = -24
	bag_btn.offset_top = -374
	bag_btn.offset_bottom = -320
	bag_btn.focus_mode = Control.FOCUS_NONE
	var b_st := StyleBoxFlat.new()
	b_st.bg_color = Color(0.11, 0.13, 0.16, 0.88)
	b_st.border_color = Color(0.86, 0.66, 0.24, 0.92)
	b_st.set_border_width_all(2)
	b_st.set_corner_radius_all(27)
	bag_btn.add_theme_stylebox_override("normal", b_st)
	bag_btn.add_theme_stylebox_override("hover", b_st)
	bag_btn.draw.connect(func():
		var c := bag_btn.size * 0.5
		# Backpack silhouette icon
		bag_btn.draw_rect(Rect2(c + Vector2(-10, -6), Vector2(20, 18)), Color(0.84, 0.64, 0.26))
		bag_btn.draw_rect(Rect2(c + Vector2(-7, 2), Vector2(14, 7)), Color(0.56, 0.40, 0.14))
		bag_btn.draw_arc(c + Vector2(0, -6), 6.0, PI, TAU, 10, Color(0.92, 0.90, 0.84), 2.5)
	)
	bag_btn.button_down.connect(func():
		var inv: Node = get_node_or_null("/root/InventoryManager")
		if is_instance_valid(inv) and inv.has_method("toggle_inventory"):
			inv.call("toggle_inventory")
	)
	add_child(bag_btn)

	# Money text cleanly anchored directly beneath the top-left minimap!
	cash_label.visible = true
	cash_label.offset_left = 18
	cash_label.offset_top = 188
	cash_label.offset_right = 210
	cash_label.offset_bottom = 218
	call_deferred("_anchor_cash_under_minimap")

func _make_action_button(label_text: String, base_col: Color) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.focus_mode = Control.FOCUS_NONE
	btn.process_mode = Node.PROCESS_MODE_ALWAYS
	btn.add_theme_font_size_override("font_size", 15)
	btn.add_theme_color_override("font_color", Color(0.96, 0.96, 0.94))
	var normal := StyleBoxFlat.new()
	normal.bg_color = base_col
	normal.border_color = Color(0.42, 0.43, 0.46, 0.9)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = base_col.darkened(0.25)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", normal)
	btn.add_theme_stylebox_override("pressed", pressed)
	return btn

func _process(delta: float):
	if not is_instance_valid(player):
		return

	# Combo decay
	if combo_timer > 0.0:
		combo_timer -= delta
		combo_bar.value = maxf(combo_timer, 0.0)
		if combo_timer <= 0.0:
			combo_count = 0
			combo_label.text = ""

	# Overdrive countdown
	if is_overdrive:
		overdrive_timer -= delta
		overdrive_bar.value = clampf((overdrive_timer / OVERDRIVE_DURATION) * 100.0, 0.0, 100.0)
		overdrive_border.color.a = 0.08 + 0.04 * sin(Time.get_ticks_msec() * 0.012)
		if overdrive_timer <= 0.0:
			is_overdrive = false
			overdrive_charge = 0.0
			overdrive_border.color.a = 0.0
			show_popup("OVERDRIVE ENDED", Color(0.8, 0.8, 0.8))
	else:
		overdrive_bar.value = overdrive_charge
		overdrive_btn.visible = false

	# Power-up & safety timers
	if super_jump_timer > 0.0:
		super_jump_timer = maxf(super_jump_timer - delta, 0.0)
	if invincible_timer > 0.0:
		invincible_timer = maxf(invincible_timer - delta, 0.0)
	if fall_safe_timer > 0.0:
		fall_safe_timer = maxf(fall_safe_timer - delta, 0.0)
	if grapple_cooldown > 0.0:
		grapple_cooldown = maxf(grapple_cooldown - delta, 0.0)
	if slam_cooldown > 0.0:
		slam_cooldown = maxf(slam_cooldown - delta, 0.0)
	_update_powerup_label()

	# Toggle driving vs on-foot action buttons
	var cur_car = player.get("current_car")
	var driving: bool = is_instance_valid(cur_car)
	var on_foot_vis: bool = (not driving) and player.visible
	dash_btn.visible = on_foot_vis
	grapple_btn.visible = on_foot_vis
	nitro_btn.visible = driving
	hop_btn.visible = driving
	if is_instance_valid(flip_car_btn):
		flip_car_btn.visible = driving
	if not driving:
		is_nitro_held = false
	else:
		if is_grappling:
			_stop_grapple(false)
		is_slamming = false

	# Process active Grapple zip & Air Ground-Slam
	if on_foot_vis:
		_process_grapple(delta)
		_process_ground_slam(delta)

	# Cooldowns & dynamic Dash / Slam label
	var can_slam: bool = on_foot_vis and (not player.is_on_floor()) and (not is_grappling) and slam_cooldown <= 0.0
	if dash_cooldown > 0.0 and not can_slam:
		dash_cooldown -= delta
		dash_btn.text = "DASH %.1fs" % maxf(dash_cooldown, 0.0)
	else:
		if dash_cooldown > 0.0:
			dash_cooldown = maxf(dash_cooldown - delta, 0.0)
		dash_btn.text = "SLAM" if can_slam else "DASH"

	if is_grappling:
		grapple_btn.text = "RELEASE"
	elif grapple_cooldown > 0.0:
		grapple_btn.text = "%.1fs" % grapple_cooldown
	else:
		grapple_btn.text = "GRAPPLE"

	# Spin & manage Stunt Ring + Chaos Crate
	if is_instance_valid(active_ring):
		active_ring.rotate_y(delta * 1.4)
	else:
		ring_respawn_timer -= delta
		if ring_respawn_timer <= 0.0:
			ring_respawn_timer = 6.0
			_spawn_stunt_ring()

	if is_instance_valid(active_crate):
		active_crate.rotate_y(delta * 1.8)
	else:
		crate_respawn_timer -= delta
		if crate_respawn_timer <= 0.0:
			crate_respawn_timer = 32.0
			_spawn_chaos_crate_nearby()

	if hop_cooldown > 0.0:
		hop_cooldown -= delta

	if is_nitro_held and driving:
		if not is_overdrive:
			nitro_fuel = maxf(nitro_fuel - delta * 0.35, 0.0)
	else:
		nitro_fuel = minf(nitro_fuel + delta * 0.22, 1.0)
	if driving:
		nitro_btn.text = "NITRO %d%%" % int(nitro_fuel * 100.0) if not is_overdrive else "NITRO MAX"

	# Mini-challenge lifecycle
	if challenge_type != "":
		challenge_timer -= delta
		_update_challenge_label()
		if challenge_timer <= 0.0:
			challenge_type = ""
			challenge_panel.visible = false
			challenge_cooldown = 12.0
	else:
		challenge_cooldown -= delta
		if challenge_cooldown <= 0.0:
			_start_next_challenge()

	# Camera micro-shake
	if shake_timer > 0.0:
		shake_timer -= delta
		var active_cam: Camera3D = get_viewport().get_camera_3d()
		if is_instance_valid(active_cam):
			if shake_timer > 0.0:
				active_cam.h_offset = randf_range(-shake_strength, shake_strength)
				active_cam.v_offset = randf_range(-shake_strength, shake_strength)
			else:
				active_cam.h_offset = 0.0
				active_cam.v_offset = 0.0

	# Keep ambient stunt ramps & explosive barrels populated nearby
	world_prop_timer -= delta
	if world_prop_timer <= 0.0:
		world_prop_timer = 14.0
		_maintain_world_toys()

# ==============================================================================
# PUBLIC API: EVENTS, JUICE, OVERDRIVE, NITRO, HOP, DASH, MOON GRAVITY
# ==============================================================================
func register_event(event_type: String, base_points: int, title: String = ""):
	combo_count = mini(combo_count + 1, 8)
	combo_timer = COMBO_WINDOW
	var mult: int = maxi(combo_count, 1)
	var gained: int = base_points * mult
	chaos_score += gained

	if not is_overdrive:
		overdrive_charge = minf(overdrive_charge + clampf(float(base_points) * 0.14, 8.0, 35.0), 100.0)
		if overdrive_charge >= 100.0 and not overdrive_btn.visible:
			show_popup("⚡ OVERDRIVE READY!", Color(1.0, 0.85, 0.1))

	chaos_label.text = "🔥 CHAOS: " + str(chaos_score)
	combo_label.text = ("x" + str(mult)) if mult > 1 else ""
	rank_label.text = "RANK: " + _get_rank_name(chaos_score)

	if title != "":
		var msg: String = "+%d %s" % [gained, title]
		if mult > 1:
			msg += " (x%d!)" % mult
		show_popup(msg, Color(1.0, 0.9, 0.25))

	# Advance active mini-challenge
	if challenge_type != "" and challenge_type == event_type:
		challenge_progress += 1.0
		_check_challenge_complete()

func register_airtime(seconds: float):
	if seconds < 0.7:
		return
	var pts: int = int(seconds * 140.0)
	register_event("stunt", pts, "✈️ BIG AIR %.1fs!" % seconds)
	if challenge_type == "airtime":
		challenge_progress += seconds
		_check_challenge_complete()

func flash_hitmarker(is_kill: bool = false):
	if not is_instance_valid(hitmarker_label):
		return
	hitmarker_label.add_theme_color_override("font_color", Color(1.0, 0.2, 0.15) if is_kill else Color(1.0, 0.95, 0.35))
	hitmarker_label.modulate.a = 1.0
	if hitmarker_tween and hitmarker_tween.is_valid():
		hitmarker_tween.kill()
	hitmarker_tween = create_tween()
	hitmarker_tween.tween_property(hitmarker_label, "modulate:a", 0.0, 0.18)

func trigger_shake(strength: float = 0.15, duration: float = 0.14):
	shake_strength = maxf(shake_strength, strength)
	shake_timer = maxf(shake_timer, duration)

func show_popup(text: String, col: Color = Color(1.0, 0.92, 0.2)):
	if not is_instance_valid(popup_label):
		return
	popup_label.text = text
	popup_label.add_theme_color_override("font_color", col)
	popup_label.modulate.a = 1.0
	popup_label.scale = Vector2(1.2, 1.2)
	if popup_tween and popup_tween.is_valid():
		popup_tween.kill()
	popup_tween = create_tween()
	popup_tween.tween_property(popup_label, "scale", Vector2(1.0, 1.0), 0.15).set_trans(Tween.TRANS_BACK)
	popup_tween.tween_interval(1.2)
	popup_tween.tween_property(popup_label, "modulate:a", 0.0, 0.35)

func activate_overdrive():
	is_overdrive = true
	overdrive_timer = OVERDRIVE_DURATION
	overdrive_charge = 100.0
	overdrive_btn.visible = false
	trigger_shake(0.25, 0.22)
	show_popup("⚡ OVERDRIVE UNLEASHED! (15s)", Color(1.0, 0.85, 0.1))

func is_nitro_active() -> bool:
	return is_nitro_held and (is_overdrive or nitro_fuel > 0.02)

func consume_hop_request() -> bool:
	if hop_requested:
		hop_requested = false
		return true
	return false

func get_gravity_multiplier() -> float:
	return 0.32 if moon_gravity else 1.0

func toggle_moon_gravity() -> bool:
	moon_gravity = not moon_gravity
	show_popup("🌙 MOON GRAVITY ON!" if moon_gravity else "🌍 NORMAL GRAVITY", Color(0.55, 0.85, 1.0))
	return moon_gravity

func _on_hop_pressed():
	if hop_cooldown > 0.0:
		return
	hop_cooldown = 1.4
	hop_requested = true

func _on_dash_pressed():
	if not is_instance_valid(player):
		return
	if is_instance_valid(player.get("current_car")):
		return
	# If airborne, morph Dash into a superhero Air Ground-Slam!
	if not player.is_on_floor() and not is_grappling and slam_cooldown <= 0.0:
		_start_ground_slam()
		return
	if dash_cooldown > 0.0:
		return
	dash_cooldown = 1.6
	var cam_node: Camera3D = get_viewport().get_camera_3d()
	var fwd: Vector3 = -cam_node.global_transform.basis.z if is_instance_valid(cam_node) else -player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3(0, 0, -1)
	var boost: float = 28.0 if is_overdrive else 20.0
	player.velocity.x = fwd.x * boost
	player.velocity.z = fwd.z * boost
	if player.is_on_floor():
		player.velocity.y = 5.5
	trigger_shake(0.08, 0.1)

func _get_rank_name(score: int) -> String:
	if score >= 10000: return "👑 DEVASTATION KING"
	if score >= 5000: return "🔥 CITY LEGEND"
	if score >= 2500: return "⚡ CHAOS AGENT"
	if score >= 1000: return "💀 MENACE"
	if score >= 350: return "👊 TROUBLEMAKER"
	return "ROOKIE"

# ==============================================================================
# DYNAMIC MINI-CHALLENGES
# ==============================================================================
func _start_next_challenge():
	var pool: Array[Dictionary] = [
		{"type": "wreck", "title": "Wreck 2 Cars", "goal": 2.0, "time": 40.0},
		{"type": "kill", "title": "KO 3 NPCs/Cops", "goal": 3.0, "time": 35.0},
		{"type": "airtime", "title": "Catch 1.5s Car Air", "goal": 1.5, "time": 40.0},
		{"type": "hijack", "title": "Hijack 2 Cars", "goal": 2.0, "time": 40.0},
		{"type": "explosion", "title": "Trigger 2 Blasts", "goal": 2.0, "time": 40.0}
	]
	var idx: int = randi() % pool.size()
	if idx == last_challenge_idx:
		idx = (idx + 1) % pool.size()
	last_challenge_idx = idx
	var ch: Dictionary = pool[idx]
	challenge_type = str(ch["type"])
	challenge_title = str(ch["title"])
	challenge_goal = float(ch["goal"])
	challenge_progress = 0.0
	challenge_timer = float(ch["time"])
	challenge_panel.visible = false
	_update_challenge_label()

func _update_challenge_label():
	if not is_instance_valid(challenge_label):
		return
	if challenge_type == "airtime":
		challenge_label.text = "🎯 %s [%.1f/%.1fs] • %ds" % [challenge_title, minf(challenge_progress, challenge_goal), challenge_goal, int(ceilf(challenge_timer))]
	else:
		challenge_label.text = "🎯 %s [%d/%d] • %ds" % [challenge_title, mini(int(challenge_progress), int(challenge_goal)), int(challenge_goal), int(ceilf(challenge_timer))]

func _check_challenge_complete():
	_update_challenge_label()
	if challenge_progress >= challenge_goal:
		challenge_type = ""
		challenge_panel.visible = false
		challenge_cooldown = 14.0
		chaos_score += 500
		chaos_label.text = "🔥 CHAOS: " + str(chaos_score)
		rank_label.text = "RANK: " + _get_rank_name(chaos_score)
		overdrive_charge = 100.0
		show_popup("🏆 CHALLENGE COMPLETE! +500 + OVERDRIVE!", Color(0.25, 1.0, 0.45))
		trigger_shake(0.2, 0.2)

# ==============================================================================
# PROCEDURAL STUNT RAMPS & EXPLOSIVE BARRELS
# ==============================================================================
func _get_reference_origin_and_dir() -> Array:
	var ref_node: Node3D = player
	var cur_car = player.get("current_car") if is_instance_valid(player) else null
	if is_instance_valid(cur_car) and cur_car is Node3D:
		ref_node = cur_car as Node3D
	var cam_node: Camera3D = get_viewport().get_camera_3d()
	var fwd: Vector3 = -cam_node.global_transform.basis.z if is_instance_valid(cam_node) else -ref_node.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3(0, 0, -1)
	return [ref_node.global_position, fwd]

func _ground_y_at(pos: Vector3, fallback_y: float) -> float:
	var space_state: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	if not space_state:
		return fallback_y
	var q := PhysicsRayQueryParameters3D.create(Vector3(pos.x, pos.y + 8.0, pos.z), Vector3(pos.x, pos.y - 25.0, pos.z))
	var hit: Dictionary = space_state.intersect_ray(q)
	if hit and hit.has("position"):
		return float((hit["position"] as Vector3).y)
	return fallback_y

func spawn_stunt_ramp_ahead():
	if not is_instance_valid(player) or not get_tree().current_scene:
		return
	_prune_invalid(spawned_ramps)
	while spawned_ramps.size() >= MAX_RAMPS:
		var old_r: Node3D = spawned_ramps.pop_front()
		if is_instance_valid(old_r):
			old_r.queue_free()

	var ref: Array = _get_reference_origin_and_dir()
	var origin: Vector3 = ref[0] as Vector3
	var fwd: Vector3 = ref[1] as Vector3
	var target_pos: Vector3 = origin + fwd * 12.0
	target_pos.y = _ground_y_at(target_pos, origin.y)

	var ramp := _create_stunt_ramp(target_pos, fwd)
	get_tree().current_scene.add_child(ramp)
	spawned_ramps.append(ramp)
	show_popup("🏁 STUNT RAMP DEPLOYED!", Color(1.0, 0.85, 0.1))

func spawn_barrel_cluster_ahead():
	if not is_instance_valid(player) or not get_tree().current_scene:
		return
	_prune_invalid(spawned_barrels)
	var ref: Array = _get_reference_origin_and_dir()
	var origin: Vector3 = ref[0] as Vector3
	var fwd: Vector3 = ref[1] as Vector3
	var right: Vector3 = fwd.cross(Vector3.UP).normalized()
	var center: Vector3 = origin + fwd * 9.0
	var offsets: Array[Vector3] = [
		Vector3.ZERO,
		right * 1.15,
		-right * 1.15,
		fwd * 1.15 + right * 0.6,
		fwd * 1.15 - right * 0.6
	]
	for off in offsets:
		while spawned_barrels.size() >= MAX_BARRELS:
			var old_b: Node3D = spawned_barrels.pop_front()
			if is_instance_valid(old_b):
				old_b.queue_free()
		var p: Vector3 = center + off
		p.y = _ground_y_at(p, origin.y)
		var barrel := ExplosiveBarrel.new()
		get_tree().current_scene.add_child(barrel)
		barrel.global_position = p
		spawned_barrels.append(barrel)
	show_popup("🛢️ EXPLOSIVE BARRELS DEPLOYED!", Color(1.0, 0.35, 0.15))

func _create_stunt_ramp(pos: Vector3, fwd: Vector3) -> StaticBody3D:
	var ramp := StaticBody3D.new()
	ramp.name = "StuntRamp"
	var yaw: float = atan2(-fwd.x, -fwd.z)
	ramp.global_position = pos
	ramp.rotation.y = yaw

	# Sloped ramp slab (tilted 20 degrees upward along -Z)
	var slab := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(5.6, 0.4, 8.5)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(1.0, 0.78, 0.08)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.55, 0.05)
	rmat.emission_energy_multiplier = 0.5
	bm.material = rmat
	slab.mesh = bm
	slab.position = Vector3(0.0, 1.35, 0.0)
	slab.rotation_degrees = Vector3(20.0, 0.0, 0.0)
	slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slab.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	slab.visibility_range_end = 120.0
	ramp.add_child(slab)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(5.6, 0.4, 8.5)
	col.shape = bs
	col.position = Vector3(0.0, 1.35, 0.0)
	col.rotation_degrees = Vector3(20.0, 0.0, 0.0)
	ramp.add_child(col)

	# Launch Booster Area3D at top lip of the ramp!
	var boost_area := Area3D.new()
	var bcol := CollisionShape3D.new()
	var bshape := BoxShape3D.new()
	bshape.size = Vector3(5.4, 2.2, 2.5)
	bcol.shape = bshape
	boost_area.position = Vector3(0.0, 3.0, -3.5)
	boost_area.add_child(bcol)
	ramp.add_child(boost_area)

	var launch_dir: Vector3 = fwd
	boost_area.body_entered.connect(func(body: Node3D):
		if body is CharacterBody3D:
			var cb: CharacterBody3D = body as CharacterBody3D
			if cb.velocity.length() > 6.0:
				cb.velocity = launch_dir * maxf(cb.velocity.length() * 1.25, 30.0) + Vector3(0.0, 15.0, 0.0)
				trigger_shake(0.18, 0.16)
				show_popup("🚀 RAMP LAUNCH!", Color(0.25, 0.95, 1.0))
		elif body is RigidBody3D:
			var rb: RigidBody3D = body as RigidBody3D
			rb.apply_central_impulse((launch_dir * 22.0 + Vector3(0.0, 14.0, 0.0)) * maxf(rb.mass, 1.0))
	)
	return ramp

func _spawn_initial_world_toys():
	if not is_inside_tree():
		return
	await get_tree().create_timer(3.5).timeout
	if not is_inside_tree() or not is_instance_valid(player):
		return
	_maintain_world_toys()

func _maintain_world_toys():
	if not is_instance_valid(player) or not get_tree().current_scene:
		return
	_prune_invalid(spawned_ramps)
	_prune_invalid(spawned_barrels)
	var tm: Node = get_tree().current_scene.find_child("TrafficManager", true, false)
	if not is_instance_valid(tm) or not ("waypoints" in tm):
		return
	var wps: Array = tm.get("waypoints")
	if wps.is_empty():
		return

	var ref_pos: Vector3 = player.global_position
	var cur_car = player.get("current_car")
	if is_instance_valid(cur_car) and cur_car is Node3D:
		ref_pos = (cur_car as Node3D).global_position

	# Spawn up to 2 ambient stunt ramps on nearby road waypoints
	if spawned_ramps.size() < 2:
		for _attempt in range(8):
			var wp: Vector3 = wps[randi() % wps.size()] as Vector3
			var d: float = wp.distance_to(ref_pos)
			if d > 22.0 and d < 75.0:
				var dir: Vector3 = (ref_pos - wp)
				dir.y = 0.0
				dir = dir.normalized() if dir.length() > 0.1 else Vector3(0, 0, -1)
				var ramp := _create_stunt_ramp(wp, dir)
				get_tree().current_scene.add_child(ramp)
				spawned_ramps.append(ramp)
				break

	# Spawn ambient explosive barrels near roadsides
	if spawned_barrels.size() < 4:
		for _attempt in range(8):
			var wp: Vector3 = wps[randi() % wps.size()] as Vector3
			var d: float = wp.distance_to(ref_pos)
			if d > 18.0 and d < 65.0:
				for bi in range(3):
					var bp: Vector3 = wp + Vector3(randf_range(-2.5, 2.5), 0.0, randf_range(-2.5, 2.5))
					bp.y = _ground_y_at(bp, wp.y)
					var barrel := ExplosiveBarrel.new()
					get_tree().current_scene.add_child(barrel)
					barrel.global_position = bp
					spawned_barrels.append(barrel)
				break

func _prune_invalid(arr: Array[Node3D]):
	for i in range(arr.size() - 1, -1, -1):
		if not is_instance_valid(arr[i]):
			arr.remove_at(i)

# ==============================================================================
# WAVE 2: GRAPPLING HOOK, GROUND-SLAM, STUNT RINGS, CHAOS CRATES & POWER-UPS
# ==============================================================================
func grant_fall_safety(duration: float = 3.0):
	fall_safe_timer = maxf(fall_safe_timer, duration)

func is_fall_safe() -> bool:
	return fall_safe_timer > 0.0 or is_slamming or is_grappling or playground_mode or invincible_timer > 0.0 or is_overdrive

func is_invincible_rammer() -> bool:
	return invincible_timer > 0.0

func get_speed_multiplier() -> float:
	var mult: float = 1.0
	if is_overdrive:
		mult = maxf(mult, 1.65)
	if playground_mode:
		mult = maxf(mult, 1.85)
	return mult

func get_jump_multiplier() -> float:
	var mult: float = 1.0
	if is_overdrive:
		mult = maxf(mult, 1.75)
	if super_jump_timer > 0.0:
		mult = maxf(mult, 2.15)
	if playground_mode:
		mult = maxf(mult, 2.0)
	return mult

func toggle_playground_mode() -> bool:
	playground_mode = not playground_mode
	show_popup("🎮 PLAYGROUND MODE ON!" if playground_mode else "🎮 PLAYGROUND MODE OFF", Color(0.35, 1.0, 0.75))
	return playground_mode

func _update_powerup_label():
	if not is_instance_valid(powerup_label):
		return
	var tags: PackedStringArray = PackedStringArray()
	if invincible_timer > 0.0:
		tags.append("🛡️ INVINCIBLE %ds" % int(ceilf(invincible_timer)))
	if super_jump_timer > 0.0:
		tags.append("🦘 SUPER JUMP %ds" % int(ceilf(super_jump_timer)))
	if playground_mode:
		tags.append("🎮 PLAYGROUND")
	if moon_gravity:
		tags.append("🌙 MOON G")
	powerup_label.text = "  ".join(tags)

# --- GRAPPLING HOOK ---
func trigger_grapple_weapon(origin: Vector3, dir: Vector3) -> void:
	if not is_instance_valid(player):
		return
	if is_grappling:
		_stop_grapple(true)
		return
	if grapple_cooldown > 0.0:
		return
	var space_state: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	if not space_state:
		return
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir.normalized() * 75.0)
	q.exclude = [player.get_rid()]
	var hit: Dictionary = space_state.intersect_ray(q)
	if not hit or not hit.has("position"):
		show_popup("NO GRAPPLE SURFACE", Color(0.85, 0.85, 0.85))
		return
	grapple_target = hit["position"] as Vector3
	is_grappling = true
	grapple_timer = 2.4
	grapple_cooldown = 0.85
	grant_fall_safety(4.0)
	_ensure_grapple_beam()
	trigger_shake(0.06, 0.08)

func _on_grapple_pressed():
	if not is_instance_valid(player):
		return
	if is_grappling:
		_stop_grapple(true)
		return
	if grapple_cooldown > 0.0:
		return
	var cam_node: Camera3D = get_viewport().get_camera_3d()
	if not is_instance_valid(cam_node):
		return
	var vp_center: Vector2 = get_viewport().get_visible_rect().size * 0.5
	var ray_origin: Vector3 = cam_node.project_ray_origin(vp_center)
	var ray_dir: Vector3 = cam_node.project_ray_normal(vp_center)
	var space_state: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	if not space_state:
		return
	var q := PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + ray_dir * 70.0)
	q.exclude = [player.get_rid()]
	var hit: Dictionary = space_state.intersect_ray(q)
	if not hit or not hit.has("position"):
		show_popup("🪝 AIM AT A BUILDING OR CAR!", Color(0.7, 0.9, 1.0))
		return

	grapple_target = hit["position"] as Vector3
	is_grappling = true
	grapple_timer = 2.4
	grapple_cooldown = 1.2
	grant_fall_safety(4.0)
	_ensure_grapple_beam()
	trigger_shake(0.08, 0.1)

func _ensure_grapple_beam():
	if is_instance_valid(grapple_beam):
		grapple_beam.visible = true
		return
	if not get_tree().current_scene:
		return
	grapple_beam = MeshInstance3D.new()
	grapple_beam.name = "GrappleBeam"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.045
	cyl.bottom_radius = 0.045
	cyl.height = 1.0
	cyl.radial_segments = 6
	cyl.rings = 1
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.15, 0.95, 1.0)
	bmat.emission_enabled = true
	bmat.emission = Color(0.15, 0.95, 1.0)
	bmat.emission_energy_multiplier = 4.5
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cyl.material = bmat
	grapple_beam.mesh = cyl
	grapple_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(grapple_beam)

func _process_grapple(delta: float):
	if not is_grappling:
		if is_instance_valid(grapple_beam):
			grapple_beam.visible = false
		return
	grapple_timer -= delta
	var start_pos: Vector3 = player.global_position + Vector3(0.0, 1.2, 0.0)
	var to_anchor: Vector3 = grapple_target - start_pos
	var dist: float = to_anchor.length()
	if dist < 3.2 or grapple_timer <= 0.0:
		_stop_grapple(true)
		return

	var pull_dir: Vector3 = to_anchor / dist
	player.velocity = pull_dir * 36.0 + Vector3(0.0, 3.0, 0.0)

	if is_instance_valid(grapple_beam):
		grapple_beam.visible = true
		grapple_beam.global_position = start_pos.lerp(grapple_target, 0.5)
		grapple_beam.scale = Vector3(1.0, maxf(dist, 0.1), 1.0)
		var up_v: Vector3 = Vector3.FORWARD if absf(pull_dir.dot(Vector3.UP)) > 0.98 else Vector3.UP
		grapple_beam.look_at(grapple_target, up_v)
		grapple_beam.rotate_x(PI * 0.5)

func _stop_grapple(slingshot: bool):
	is_grappling = false
	if is_instance_valid(grapple_beam):
		grapple_beam.visible = false
	if slingshot and is_instance_valid(player):
		player.velocity.y = maxf(player.velocity.y, 12.0)
		grant_fall_safety(3.5)

# --- AIR GROUND-SLAM ---
func _start_ground_slam():
	is_slamming = true
	slam_cooldown = 2.5
	grant_fall_safety(3.0)
	player.velocity.x *= 0.25
	player.velocity.z *= 0.25
	player.velocity.y = -42.0

func _process_ground_slam(_delta: float):
	if not is_slamming:
		return
	if player.is_on_floor():
		is_slamming = false
		_detonate_ground_slam()
	else:
		player.velocity.y = minf(player.velocity.y, -38.0)

func _detonate_ground_slam():
	var origin: Vector3 = player.global_position
	trigger_shake(0.42, 0.28)
	_spawn_shockwave_ring(origin + Vector3(0.0, 0.2, 0.0), Color(1.0, 0.48, 0.1), 13.0)

	var hit_count: int = 0
	var space_state: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	if space_state:
		var sq := PhysicsShapeQueryParameters3D.new()
		var sp := SphereShape3D.new()
		sp.radius = 12.5
		sq.shape = sp
		sq.transform = Transform3D(Basis.IDENTITY, origin)
		sq.exclude = [player.get_rid()]
		var hits: Array[Dictionary] = space_state.intersect_shape(sq, 24)
		for h in hits:
			var c = h.get("collider")
			if not is_instance_valid(c) or c == player:
				continue
			if c is ExplosiveBarrel:
				(c as ExplosiveBarrel).explode()
				hit_count += 1
				continue
			if c is Node3D:
				var away: Vector3 = (c as Node3D).global_position - origin
				away.y = 0.0
				away = away.normalized() if away.length() > 0.05 else Vector3(1, 0, 0)
				var impulse: Vector3 = away * 22.0 + Vector3(0.0, 14.0, 0.0)
				if c is CharacterBody3D:
					(c as CharacterBody3D).velocity += impulse
					hit_count += 1
				elif c is RigidBody3D:
					var rb: RigidBody3D = c as RigidBody3D
					rb.apply_central_impulse(impulse * maxf(rb.mass, 1.0))
					hit_count += 1
				if c.has_method("take_damage"):
					c.take_damage(160.0)

	if hit_count > 0:
		register_event("explosion", 200 + hit_count * 50, "☄️ GROUND SLAM! (%d HIT)" % hit_count)
	else:
		show_popup("☄️ GROUND SLAM!", Color(1.0, 0.55, 0.15))

func _spawn_shockwave_ring(pos: Vector3, col: Color, max_scale: float):
	if not get_tree().current_scene:
		return
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.72
	tm.outer_radius = 1.0
	tm.rings = 16
	tm.ring_segments = 8
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 5.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.material = mat
	ring.mesh = tm
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(ring)
	ring.global_position = pos
	ring.scale = Vector3(0.5, 0.4, 0.5)
	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(max_scale, 0.4, max_scale), 0.35).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.38)
	tw.chain().tween_callback(ring.queue_free)

# --- FLOATING NEON STUNT RINGS ---
func _spawn_stunt_ring():
	if not is_instance_valid(player) or not get_tree().current_scene:
		return
	var tm: Node = get_tree().current_scene.find_child("TrafficManager", true, false)
	var wps: Array = tm.get("waypoints") if (is_instance_valid(tm) and "waypoints" in tm) else []
	var ref: Array = _get_reference_origin_and_dir()
	var origin: Vector3 = ref[0] as Vector3
	var fwd: Vector3 = ref[1] as Vector3

	var spawn_pos: Vector3 = origin + fwd * 36.0 + Vector3(0.0, 3.0, 0.0)
	if not wps.is_empty():
		for _i in range(10):
			var wp: Vector3 = wps[randi() % wps.size()] as Vector3
			var d: float = wp.distance_to(origin)
			if d > 25.0 and d < 85.0:
				spawn_pos = wp + Vector3(0.0, 2.8, 0.0)
				break

	var area := Area3D.new()
	area.name = "NeonStuntRing"
	var mesh := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 2.6
	torus.outer_radius = 3.1
	torus.rings = 18
	torus.ring_segments = 8
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.95, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.1, 0.95, 1.0)
	mat.emission_energy_multiplier = 4.5
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	torus.material = mat
	mesh.mesh = torus
	mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	area.add_child(mesh)

	var col := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 3.6
	col.shape = sp
	area.add_child(col)

	get_tree().current_scene.add_child(area)
	area.global_position = spawn_pos
	active_ring = area

	area.body_entered.connect(func(body: Node3D):
		if not is_instance_valid(area) or area != active_ring:
			return
		var cur_c = player.get("current_car") if is_instance_valid(player) else null
		if body == player or (is_instance_valid(cur_c) and body == cur_c):
			active_ring = null
			ring_respawn_timer = 1.8
			nitro_fuel = 1.0
			overdrive_charge = minf(overdrive_charge + 35.0, 100.0)
			_spawn_shockwave_ring(area.global_position, Color(0.1, 0.95, 1.0), 8.0)
			register_event("stunt", 400, "💎 STUNT RING!")
			trigger_shake(0.14, 0.14)
			area.queue_free()
	)

# --- GOLDEN CHAOS CRATES (RANDOM POWER-UP SUPPLY DROPS) ---
func spawn_chaos_crate_ahead():
	var ref: Array = _get_reference_origin_and_dir()
	var origin: Vector3 = ref[0] as Vector3
	var fwd: Vector3 = ref[1] as Vector3
	var pos: Vector3 = origin + fwd * 10.0
	pos.y = _ground_y_at(pos, origin.y) + 0.9
	_create_chaos_crate_at(pos)
	show_popup("📦 GOLDEN CHAOS CRATE DROPPED!", Color(1.0, 0.85, 0.15))

func _spawn_chaos_crate_nearby():
	if not is_instance_valid(player) or not get_tree().current_scene:
		return
	var ref: Array = _get_reference_origin_and_dir()
	var origin: Vector3 = ref[0] as Vector3
	var pos: Vector3 = origin + Vector3(randf_range(-38.0, 38.0), 0.0, randf_range(-38.0, 38.0))
	pos.y = _ground_y_at(pos, origin.y) + 0.9
	_create_chaos_crate_at(pos)

func _create_chaos_crate_at(pos: Vector3):
	if is_instance_valid(active_crate):
		active_crate.queue_free()
	if not get_tree().current_scene:
		return
	var area := Area3D.new()
	area.name = "GoldenChaosCrate"

	var cube := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.5, 1.5, 1.5)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(1.0, 0.82, 0.1)
	cmat.emission_enabled = true
	cmat.emission = Color(1.0, 0.72, 0.05)
	cmat.emission_energy_multiplier = 2.8
	bm.material = cmat
	cube.mesh = bm
	cube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	area.add_child(cube)

	# Tall vertical sky-beacon so players spot crates across the city!
	var beacon := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.18
	cyl.bottom_radius = 0.45
	cyl.height = 38.0
	cyl.radial_segments = 8
	cyl.rings = 1
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(1.0, 0.88, 0.2, 0.28)
	bmat.emission_enabled = true
	bmat.emission = Color(1.0, 0.85, 0.15)
	bmat.emission_energy_multiplier = 3.0
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cyl.material = bmat
	beacon.mesh = cyl
	beacon.position = Vector3(0.0, 19.0, 0.0)
	beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	area.add_child(beacon)

	var col := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 2.2
	col.shape = sp
	area.add_child(col)

	get_tree().current_scene.add_child(area)
	area.global_position = pos
	active_crate = area

	area.body_entered.connect(func(body: Node3D):
		if not is_instance_valid(area) or area != active_crate:
			return
		var cur_c = player.get("current_car") if is_instance_valid(player) else null
		if body == player or (is_instance_valid(cur_c) and body == cur_c):
			active_crate = null
			crate_respawn_timer = 32.0
			_spawn_shockwave_ring(area.global_position, Color(1.0, 0.85, 0.1), 7.5)
			_grant_random_crate_reward()
			area.queue_free()
	)

func _grant_random_crate_reward():
	var roll: int = randi() % 5
	trigger_shake(0.22, 0.2)
	match roll:
		0:
			activate_overdrive()
		1:
			super_jump_timer = 20.0
			show_popup("🦘 CRATE: SUPER JUMP (20s)!", Color(0.3, 1.0, 0.5))
		2:
			invincible_timer = 15.0
			show_popup("🛡️ CRATE: INVINCIBLE RAMMER (15s)!", Color(0.35, 0.85, 1.0))
		3:
			register_event("stunt", 600, "💰 CRATE JACKPOT!")
		4:
			spawn_barrel_rain()

# --- EXPLOSIVE BARREL RAIN (Phone 7777 / Crate Reward) ---
func spawn_barrel_rain():
	if not is_instance_valid(player) or not get_tree().current_scene:
		return
	_prune_invalid(spawned_barrels)
	var ref: Array = _get_reference_origin_and_dir()
	var origin: Vector3 = ref[0] as Vector3
	var fwd: Vector3 = ref[1] as Vector3
	var center: Vector3 = origin + fwd * 12.0
	for i in range(6):
		while spawned_barrels.size() >= MAX_BARRELS:
			var old_b: Node3D = spawned_barrels.pop_front()
			if is_instance_valid(old_b):
				old_b.queue_free()
		var ang: float = (TAU / 6.0) * float(i)
		var target_p: Vector3 = center + Vector3(cos(ang) * 3.8, 0.0, sin(ang) * 3.8)
		var ground_y: float = _ground_y_at(target_p, origin.y)
		var barrel := ExplosiveBarrel.new()
		get_tree().current_scene.add_child(barrel)
		barrel.global_position = Vector3(target_p.x, ground_y + 16.0 + float(i) * 1.5, target_p.z)
		spawned_barrels.append(barrel)
		var tw := barrel.create_tween()
		tw.tween_property(barrel, "global_position:y", ground_y, 0.55 + float(i) * 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	show_popup("☄️ BARREL RAIN INCOMING! SHOOT ONE!", Color(1.0, 0.35, 0.1))

func _exit_tree():
	if slowmo_active:
		Engine.time_scale = 1.0

func add_cash(amount: int):
	cash = maxi(0, cash + amount)
	if is_instance_valid(cash_label):
		cash_label.text = "$%d" % cash

func toggle_slowmo():
	slowmo_active = not slowmo_active
	Engine.time_scale = 0.35 if slowmo_active else 1.0
	if is_instance_valid(slowmo_btn):
		slowmo_btn.text = "SLOW-MO ON" if slowmo_active else "SLOW-MO"
	show_popup("Bullet Time ON" if slowmo_active else "Normal Speed", Color(0.92, 0.86, 0.48))

func _on_flip_car_pressed():
	if not is_instance_valid(player):
		return
	var cur_c = player.get("current_car")
	if is_instance_valid(cur_c) and cur_c is Node3D:
		var car: Node3D = cur_c as Node3D
		car.rotation_degrees.x = 0.0
		car.rotation_degrees.z = 0.0
		car.global_position.y += 1.4
		if "velocity" in car:
			car.set("velocity", Vector3.ZERO)
		if "health" in car and "max_health" in car:
			car.set("health", car.get("max_health"))
		show_popup("Vehicle uprighted and repaired", Color(0.84, 0.94, 0.86))

func _anchor_cash_under_minimap() -> void:
	if not is_instance_valid(player) or not is_instance_valid(cash_label):
		return
	var mm_vp: Variant = player.get("minimap_viewport")
	if is_instance_valid(mm_vp) and (mm_vp as Node).get_parent() is Control:
		var mm_ctrl := (mm_vp as Node).get_parent() as Control
		var r := mm_ctrl.get_global_rect()
		if r.size.y > 20.0:
			cash_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
			cash_label.offset_left = r.position.x + 4.0
			cash_label.offset_top = r.position.y + r.size.y + 4.0
			cash_label.offset_right = r.position.x + maxf(r.size.x, 160.0)
			cash_label.offset_bottom = cash_label.offset_top + 28.0
	var inv: Node = get_node_or_null("/root/InventoryManager")
	if is_instance_valid(inv) and inv.has_method("get_cash_display"):
		cash_label.text = str(inv.call("get_cash_display"))
		if inv.has_signal("inventory_changed") and not inv.is_connected("inventory_changed", _sync_cash_label):
			inv.connect("inventory_changed", _sync_cash_label)

func _sync_cash_label() -> void:
	var inv: Node = get_node_or_null("/root/InventoryManager")
	if is_instance_valid(cash_label) and is_instance_valid(inv) and inv.has_method("get_cash_display"):
		cash_label.text = str(inv.call("get_cash_display"))
