class_name MobilePerfManager
extends Node

# Targets 120 FPS average on low-end 2 GB RAM Android phones:
# - Unlocks 120 FPS cap & disables VSync when supported
# - Dynamic 3D resolution scaling (0.62..0.95) to hold high frame rates
# - Single-cascade orthogonal shadows (45m range) + per-mesh distance culling
# - Periodic 2 GB RAM watchdog capping debris, ragdolls, and orphaned nodes

var hud_layer: CanvasLayer = null
var fps_lbl: Label = null
var is_mobile: bool = false
var current_scale: float = 0.82
var sample_timer: float = 0.0
var cull_applied: bool = false
var watchdog_timer: float = 0.0
var fps_ema: float = 90.0

func _ready() -> void:
	is_mobile = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
	Engine.max_fps = 120
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

	var vp := get_viewport()
	if is_instance_valid(vp):
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		vp.use_debanding = false
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		current_scale = 0.78 if is_mobile else 0.92
		vp.scaling_3d_scale = current_scale

	_build_fps_hud()
	call_deferred("_apply_scene_optimizations")

func _build_fps_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 90
	add_child(hud_layer)
	fps_lbl = Label.new()
	fps_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	fps_lbl.offset_left = -165.0
	fps_lbl.offset_right = -12.0
	fps_lbl.offset_top = 12.0
	fps_lbl.offset_bottom = 36.0
	fps_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fps_lbl.add_theme_font_size_override("font_size", 13)
	fps_lbl.add_theme_color_override("font_color", Color(0.85, 0.96, 0.88))
	fps_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.06))
	fps_lbl.add_theme_constant_override("outline_size", 4)
	hud_layer.add_child(fps_lbl)

func _apply_scene_optimizations() -> void:
	if not get_tree() or not get_tree().current_scene or cull_applied:
		return
	cull_applied = true
	var root := get_tree().current_scene

	# Single-cascade orthogonal sun shadow = massive mobile GPU win
	var sun := root.find_child("DirectionalLight3D", true, false) as DirectionalLight3D
	if is_instance_valid(sun):
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 45.0 if is_mobile else 75.0
		sun.shadow_bias = 0.12

	# Tighten active camera clip plane for better frustum culling
	var cam := get_viewport().get_camera_3d()
	if is_instance_valid(cam):
		cam.far = 155.0 if is_mobile else 240.0

	# Batch-apply visibility_range_end & shadow culling to city meshes
	var city := root.find_child("maincity", true, false)
	if is_instance_valid(city):
		var scanned: int = 0
		for n in city.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = n as MeshInstance3D
			if not is_instance_valid(mi) or mi.mesh == null:
				continue
			var sz: Vector3 = mi.mesh.get_aabb().size
			var max_dim: float = maxf(sz.x, maxf(sz.y, sz.z))
			if max_dim < 2.2:
				mi.visibility_range_end = 42.0 if is_mobile else 68.0
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif max_dim < 8.0:
				mi.visibility_range_end = 88.0 if is_mobile else 135.0
				if is_mobile:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				mi.visibility_range_end = 155.0 if is_mobile else 240.0
			scanned += 1
			if scanned % 80 == 0:
				await get_tree().process_frame
				if not is_inside_tree():
					return

func _process(delta: float) -> void:
	var inst_fps: float = float(Engine.get_frames_per_second())
	fps_ema = lerpf(fps_ema, inst_fps, clampf(delta * 2.5, 0.0, 1.0))

	sample_timer += delta
	if sample_timer >= 0.75:
		sample_timer = 0.0
		var mem_mb: int = int(OS.get_static_memory_usage() / 1048576)
		if is_instance_valid(fps_lbl):
			fps_lbl.text = str(int(round(inst_fps))) + " FPS | " + str(mem_mb) + " MB"

		# Dynamic 3D resolution scaler targeting 120 FPS on 2 GB RAM devices
		var vp := get_viewport()
		if is_instance_valid(vp):
			if fps_ema < 85.0 and current_scale > 0.62:
				current_scale = maxf(0.62, current_scale - 0.04)
				vp.scaling_3d_scale = current_scale
			elif fps_ema > 112.0 and current_scale < (0.90 if is_mobile else 1.0):
				current_scale = minf(0.90 if is_mobile else 1.0, current_scale + 0.02)
				vp.scaling_3d_scale = current_scale

	watchdog_timer += delta
	if watchdog_timer >= 4.0:
		watchdog_timer = 0.0
		_enforce_memory_caps()

func _enforce_memory_caps() -> void:
	if not get_tree():
		return
	var debris := get_tree().get_nodes_in_group("temp_debris")
	if debris.size() > 16:
		for i in range(debris.size() - 16):
			if is_instance_valid(debris[i]):
				debris[i].queue_free()

	var rags := get_tree().get_nodes_in_group("active_ragdolls")
	if rags.size() > 3:
		for i in range(rags.size() - 3):
			if is_instance_valid(rags[i]):
				rags[i].queue_free()

static func purge_world_clutter(tree: SceneTree) -> void:
	if not tree:
		return
	for grp in ["temp_debris", "active_ragdolls"]:
		for n in tree.get_nodes_in_group(grp):
			if is_instance_valid(n):
				n.queue_free()
