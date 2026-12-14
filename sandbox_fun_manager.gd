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

# Moon Gravity Toggle
var moon_gravity: bool = false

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

	# --- ON-FOOT DASH BUTTON (Bottom-right) ---
	dash_btn = _make_action_button("💨 DASH", Color(0.12, 0.55, 0.92))
	dash_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	dash_btn.offset_left = -132
	dash_btn.offset_right = -18
	dash_btn.offset_top = -310
	dash_btn.offset_bottom = -254
	dash_btn.button_down.connect(_on_dash_pressed)
	add_child(dash_btn)

	# --- DRIVING NITRO & HOP BUTTONS (Only visible while driving!) ---
	nitro_btn = _make_action_button("🔥 NITRO", Color(0.95, 0.32, 0.08))
	nitro_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	nitro_btn.offset_left = -142
	nitro_btn.offset_right = -18
	nitro_btn.offset_top = -235
	nitro_btn.offset_bottom = -170
	nitro_btn.visible = false
	nitro_btn.button_down.connect(func(): is_nitro_held = true)
	nitro_btn.button_up.connect(func(): is_nitro_held = false)
	add_child(nitro_btn)

	hop_btn = _make_action_button("⬆️ HOP", Color(0.2, 0.72, 0.35))
	hop_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hop_btn.offset_left = -260
	hop_btn.offset_right = -152
	hop_btn.offset_top = -235
	hop_btn.offset_bottom = -170
	hop_btn.visible = false
	hop_btn.button_down.connect(_on_hop_pressed)
	add_child(hop_btn)

func _make_action_button(label_text: String, base_col: Color) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.focus_mode = Control.FOCUS_NONE
	btn.process_mode = Node.PROCESS_MODE_ALWAYS
	btn.add_theme_font_size_override("font_size", 18)
	btn.add_theme_color_override("font_color", Color.WHITE)
	var normal := StyleBoxFlat.new()
	normal.bg_color = base_col
	normal.border_color = Color(1, 1, 1, 0.85)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(14)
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
		overdrive_btn.visible = (overdrive_charge >= 100.0)

	# Toggle driving vs on-foot action buttons
	var cur_car = player.get("current_car")
	var driving: bool = is_instance_valid(cur_car)
	dash_btn.visible = not driving and player.visible
	nitro_btn.visible = driving
	hop_btn.visible = driving
	if not driving:
		is_nitro_held = false

	# Cooldowns & Nitro fuel
	if dash_cooldown > 0.0:
		dash_cooldown -= delta
		dash_btn.text = "💨 %.1fs" % maxf(dash_cooldown, 0.0)
	else:
		dash_btn.text = "💨 DASH"

	if hop_cooldown > 0.0:
		hop_cooldown -= delta

	if is_nitro_held and driving:
		if not is_overdrive:
			nitro_fuel = maxf(nitro_fuel - delta * 0.35, 0.0)
	else:
		nitro_fuel = minf(nitro_fuel + delta * 0.22, 1.0)
	if driving:
		nitro_btn.text = "🔥 NITRO %d%%" % int(nitro_fuel * 100.0) if not is_overdrive else "⚡ INF NITRO"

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
	if dash_cooldown > 0.0 or not is_instance_valid(player):
		return
	if is_instance_valid(player.get("current_car")):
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
	challenge_panel.visible = true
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
