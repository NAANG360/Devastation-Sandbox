class_name QTEManager
extends CanvasLayer

var active_qte: bool = false
var qte_type: String = ""
var taps_needed: int = 1
var taps_done: int = 0
var time_left: float = 0.0
var total_time: float = 2.0
var global_cooldown: float = 0.0
var on_success_cb: Callable = Callable()
var on_fail_cb: Callable = Callable()

var panel: PanelContainer
var title_label: Label
var action_btn: Button
var timer_bar: ProgressBar
var result_label: Label

func _ready():
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()

func _build_ui():
	panel = PanelContainer.new()
	panel.process_mode = Node.PROCESS_MODE_ALWAYS
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.visible = false
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = -170
	panel.offset_right = 170
	panel.offset_top = -230
	panel.offset_bottom = -95

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.05, 0.16, 0.92)
	style.border_color = Color(0.62, 0.30, 1.0, 1.0)
	style.set_border_width_all(3)
	style.set_corner_radius_all(16)
	style.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	title_label = Label.new()
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 18)
	title_label.add_theme_color_override("font_color", Color(0.95, 0.85, 1.0))
	vbox.add_child(title_label)

	action_btn = Button.new()
	action_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	action_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	action_btn.custom_minimum_size = Vector2(300, 68)
	action_btn.focus_mode = Control.FOCUS_NONE
	action_btn.add_theme_font_size_override("font_size", 22)
	var btn_style := StyleBoxFlat.new()
	btn_style.bg_color = Color(0.48, 0.16, 0.88, 1.0)
	btn_style.border_color = Color(0.85, 0.65, 1.0, 1.0)
	btn_style.set_border_width_all(2)
	btn_style.set_corner_radius_all(12)
	action_btn.add_theme_stylebox_override("normal", btn_style)
	action_btn.add_theme_stylebox_override("hover", btn_style)
	var pressed_style := btn_style.duplicate() as StyleBoxFlat
	pressed_style.bg_color = Color(0.75, 0.35, 1.0, 1.0)
	action_btn.add_theme_stylebox_override("pressed", pressed_style)
	action_btn.button_down.connect(_on_qte_tap)
	vbox.add_child(action_btn)

	timer_bar = ProgressBar.new()
	timer_bar.custom_minimum_size = Vector2(0, 14)
	timer_bar.show_percentage = false
	timer_bar.max_value = 100.0
	timer_bar.value = 100.0
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.15, 0.12, 0.25, 1.0)
	bar_bg.set_corner_radius_all(6)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color(0.25, 0.92, 0.72, 1.0)
	bar_fill.set_corner_radius_all(6)
	timer_bar.add_theme_stylebox_override("background", bar_bg)
	timer_bar.add_theme_stylebox_override("fill", bar_fill)
	vbox.add_child(timer_bar)

	result_label = Label.new()
	result_label.visible = false
	result_label.set_anchors_preset(Control.PRESET_CENTER)
	result_label.offset_left = -200
	result_label.offset_right = 200
	result_label.offset_top = -120
	result_label.offset_bottom = -60
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_label.add_theme_font_size_override("font_size", 32)
	result_label.add_theme_color_override("font_outline_color", Color.BLACK)
	result_label.add_theme_constant_override("outline_size", 6)
	add_child(result_label)

func start_qte(title: String, button_label: String, required_taps: int, duration: float, success_cb: Callable, fail_cb: Callable = Callable()) -> bool:
	if active_qte or global_cooldown > 0.0:
		return false
	active_qte = true
	qte_type = title
	taps_needed = maxi(required_taps, 1)
	taps_done = 0
	total_time = maxf(duration, 0.5)
	time_left = total_time
	on_success_cb = success_cb
	on_fail_cb = fail_cb

	title_label.text = title
	_refresh_btn_label(button_label)
	action_btn.set_meta("base_label", button_label)
	timer_bar.value = 100.0
	panel.visible = true
	panel.scale = Vector2(0.85, 0.85)
	var tw := create_tween()
	tw.tween_property(panel, "scale", Vector2(1.0, 1.0), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return true

func _refresh_btn_label(base_label: String):
	if taps_needed > 1:
		action_btn.text = "%s (%d/%d)" % [base_label, taps_done, taps_needed]
	else:
		action_btn.text = base_label

func _on_qte_tap():
	if not active_qte:
		return
	taps_done += 1
	var base_label: String = str(action_btn.get_meta("base_label", "TAP!"))
	_refresh_btn_label(base_label)
	var pop := create_tween()
	action_btn.scale = Vector2(0.92, 0.92)
	pop.tween_property(action_btn, "scale", Vector2(1.0, 1.0), 0.08)

	if taps_done >= taps_needed:
		_finish_qte(true)

func _unhandled_input(event: InputEvent):
	if not active_qte:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE or event.keycode == KEY_E:
			_on_qte_tap()

func _process(delta: float):
	if global_cooldown > 0.0:
		global_cooldown = maxf(global_cooldown - delta, 0.0)
	if not active_qte:
		return
	time_left -= delta
	timer_bar.value = clampf((time_left / total_time) * 100.0, 0.0, 100.0)
	if time_left <= 0.0:
		_finish_qte(false)

func _finish_qte(success: bool):
	active_qte = false
	panel.visible = false
	global_cooldown = 10.0

	if success:
		_flash_result("⚡ PERFECT! ⚡", Color(0.3, 1.0, 0.65))
		if on_success_cb.is_valid():
			on_success_cb.call()
	else:
		_flash_result("✖ MISSED!", Color(1.0, 0.3, 0.3))
		if on_fail_cb.is_valid():
			on_fail_cb.call()

func _flash_result(msg: String, clr: Color):
	result_label.text = msg
	result_label.add_theme_color_override("font_color", clr)
	result_label.visible = true
	result_label.modulate = Color(1, 1, 1, 1)
	var tw := create_tween()
	tw.tween_interval(0.75)
	tw.tween_property(result_label, "modulate:a", 0.0, 0.35)
	tw.tween_callback(func(): result_label.visible = false)
