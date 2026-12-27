extends Node

@export var backrooms_door_scene: PackedScene
@export var weird_sound: AudioStream
@export var void_y_level: float = -15.0

var glitch_ui: CanvasLayer
var glitch_rect: ColorRect
var glitch_bars: Array[ColorRect] = []
var glitch_text: Label = null
var audio_player: AudioStreamPlayer
var spawned_door: Node3D = null
var reality_glitch_timer: float = 95.0
var is_glitching: bool = false

@onready var map_loader = $"../MapLoader"

func _ready():
	# 1. THE INVISIBLE VOID NET
	var void_area = Area3D.new()
	void_area.name = "DynamicVoidTrigger"
	var collision = CollisionShape3D.new()
	var box = BoxShape3D.new()
	box.size = Vector3(20000, 10, 20000)
	collision.shape = box
	void_area.add_child(collision)
	add_child(void_area)
	void_area.global_position = Vector3(0, void_y_level, 0)
	void_area.body_entered.connect(_on_void_entered)

	# 2. FULLSCREEN REALITY-TEAR GLITCH OVERLAY
	glitch_ui = CanvasLayer.new()
	glitch_ui.layer = 105
	add_child(glitch_ui)

	glitch_rect = ColorRect.new()
	glitch_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	glitch_rect.color = Color(0.85, 0.82, 0.24, 0.0)
	glitch_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glitch_rect.hide()
	glitch_ui.add_child(glitch_rect)

	for i in range(6):
		var bar := ColorRect.new()
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
		bar.offset_top = float(i * 120)
		bar.offset_bottom = float(i * 120 + 28)
		bar.color = Color(0.1, 0.95, 0.85, 0.65) if (i % 2 == 0) else Color(0.95, 0.12, 0.35, 0.65)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.hide()
		glitch_ui.add_child(bar)
		glitch_bars.append(bar)

	glitch_text = Label.new()
	glitch_text.set_anchors_preset(Control.PRESET_CENTER)
	glitch_text.offset_left = -260
	glitch_text.offset_right = 260
	glitch_text.offset_top = -36
	glitch_text.offset_bottom = 36
	glitch_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glitch_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	glitch_text.text = "REALITY DESYNC // NO-CLIPPING..."
	glitch_text.add_theme_font_size_override("font_size", 24)
	glitch_text.add_theme_color_override("font_color", Color(1.0, 0.96, 0.55))
	glitch_text.add_theme_color_override("font_outline_color", Color.BLACK)
	glitch_text.add_theme_constant_override("outline_size", 6)
	glitch_text.hide()
	glitch_ui.add_child(glitch_text)

	# 3. THE AUDIO
	audio_player = AudioStreamPlayer.new()
	audio_player.stream = weird_sound
	add_child(audio_player)

func _process(delta: float) -> void:
	if DisplayServer.get_name() == "headless" or is_glitching:
		return
	# Very rare random reality glitch (~1.2% chance every 95 seconds while roaming the city)
	reality_glitch_timer -= delta
	if reality_glitch_timer <= 0.0:
		reality_glitch_timer = randf_range(85.0, 140.0)
		if randf() < 0.012:
			var local_p := _find_local_player()
			if is_instance_valid(local_p) and not bool(local_p.get("is_in_backrooms")):
				trigger_reality_glitch_backrooms(local_p)

func _find_local_player() -> CharacterBody3D:
	for p in get_tree().get_nodes_in_group("player"):
		if is_instance_valid(p) and p is CharacterBody3D and p.is_multiplayer_authority():
			return p as CharacterBody3D
	return null

func trigger_reality_glitch_backrooms(body: CharacterBody3D) -> void:
	if is_glitching or not is_instance_valid(body):
		return
	is_glitching = true
	if weird_sound and is_instance_valid(audio_player):
		audio_player.pitch_scale = 0.78
		audio_player.play()
	var cam := get_viewport().get_camera_3d()
	var orig_fov: float = cam.fov if is_instance_valid(cam) else 72.0
	glitch_rect.show()
	glitch_text.show()

	for step in range(14):
		if not is_inside_tree():
			return
		var col_pick := Color(0.95, 0.12, 0.35, 0.35) if (step % 3 == 0) else (Color(0.10, 0.92, 0.88, 0.32) if (step % 3 == 1) else Color(0.92, 0.88, 0.22, 0.45))
		glitch_rect.color = col_pick
		for b in glitch_bars:
			b.visible = (randi() % 2 == 0)
			var y_pos: float = randf_range(0.0, 720.0)
			b.offset_top = y_pos
			b.offset_bottom = y_pos + randf_range(8.0, 46.0)
		if is_instance_valid(cam):
			cam.fov = orig_fov + randf_range(-14.0, 22.0)
		await get_tree().create_timer(0.14).timeout

	if is_instance_valid(cam):
		cam.fov = orig_fov
	glitch_rect.hide()
	glitch_text.hide()
	for b in glitch_bars:
		b.hide()
	is_glitching = false
	if is_instance_valid(body):
		trigger_backrooms(body)

func _on_void_entered(body):
	trigger_backrooms(body)

func trigger_backrooms(body):
	if body is CharacterBody3D and (body.name == "player" or body.name == "Player" or body.has_method("rpc_respawn") or body.has_method("live_enter_backrooms")):
		if not body.is_multiplayer_authority(): return
		if map_loader and map_loader.has_method("load_client_map"):
			map_loader.load_client_map("res://backrooms.tscn", Vector3(0, -10000, 0))
		body.velocity = Vector3.ZERO
		body.global_position = Vector3(0, -9990, 0)
		if body.has_method("live_enter_backrooms") and not body.get("is_in_backrooms"):
			body.live_enter_backrooms()
		if weird_sound:
			audio_player.pitch_scale = 1.0
			audio_player.play()
		_play_glitch_effect()

func _play_glitch_effect():
	if not is_instance_valid(glitch_rect): return
	glitch_rect.color = Color(0.85, 0.82, 0.24, 0.78)
	var tween = create_tween()
	for i in range(5):
		tween.tween_callback(glitch_rect.show)
		tween.tween_interval(0.04)
		tween.tween_callback(glitch_rect.hide)
		tween.tween_interval(0.04)

func spawn_night_door():
	if not backrooms_door_scene: return
	if is_instance_valid(spawned_door): return
	if not get_tree().current_scene: return
	var all_meshes = get_tree().current_scene.find_children("*", "MeshInstance3D", true, false)
	var possible_doors = []
	for mesh in all_meshes:
		if "door" in mesh.name.to_lower():
			possible_doors.append(mesh)
	if possible_doors.size() > 0:
		var chosen_door = possible_doors.pick_random()
		spawned_door = backrooms_door_scene.instantiate()
		get_tree().current_scene.add_child(spawned_door)
		spawned_door.global_position = chosen_door.global_position
		spawned_door.global_position.z += 1.0

func remove_night_door():
	if is_instance_valid(spawned_door):
		spawned_door.queue_free()
		spawned_door = null
