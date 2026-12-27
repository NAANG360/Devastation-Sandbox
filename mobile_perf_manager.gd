class_name MobilePerfManager
extends Node

# Heavy cost-cutting optimizer targeting Exynos 850 / Mali-G52 (Galaxy A12 Nacho) & 2 GB RAM devices:
# - Unlocks 256 FPS cap with VSync disabled
# - Aggressive dynamic 3D resolution scaler (0.50..0.85 on mobile) with bilinear upscaling
# - Strips heavy post-processing (Glow, SSAO, SSIL, SDFGI, Fog) while keeping ACES + vibrant saturation
# - Single-cascade 256px orthogonal shadow (32m range) + optional Turbo FPS mode (shadows off)
# - Per-mesh distance culling (no dithered fade shader overhead) & strict 2 GB RAM object budgets

var hud_layer: CanvasLayer = null
var fps_lbl: Label = null
var is_mobile: bool = false
var turbo_mode: bool = false
var current_scale: float = 0.68
var sample_timer: float = 0.0
var cull_applied: bool = false
var watchdog_timer: float = 0.0
var fps_ema: float = 120.0

func _ready() -> void:
	is_mobile = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
	Engine.max_fps = 256
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

	var vp := get_viewport()
	if is_instance_valid(vp):
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		vp.use_debanding = false
		vp.use_occlusion_culling = true
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.mesh_lod_threshold = 3.0 if is_mobile else 1.5
		current_scale = 0.65 if is_mobile else 0.92
		vp.scaling_3d_scale = current_scale

	_build_fps_hud()
	call_deferred("_apply_scene_optimizations")

func _build_fps_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 90
	add_child(hud_layer)
	fps_lbl = Label.new()
	fps_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	fps_lbl.offset_left = -195.0
	fps_lbl.offset_right = -12.0
	fps_lbl.offset_top = 12.0
	fps_lbl.offset_bottom = 36.0
	fps_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fps_lbl.add_theme_font_size_override("font_size", 13)
	fps_lbl.add_theme_color_override("font_color", Color(0.86, 0.96, 0.88))
	fps_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.06))
	fps_lbl.add_theme_constant_override("outline_size", 4)
	hud_layer.add_child(fps_lbl)

func toggle_turbo_mode() -> bool:
	turbo_mode = not turbo_mode
	var root := get_tree().current_scene if get_tree() else null
	if is_instance_valid(root):
		var sun := root.find_child("DirectionalLight3D", true, false) as DirectionalLight3D
		if is_instance_valid(sun):
			sun.shadow_enabled = not turbo_mode
	var vp := get_viewport()
	if is_instance_valid(vp):
		current_scale = 0.52 if turbo_mode else (0.65 if is_mobile else 0.92)
		vp.scaling_3d_scale = current_scale
	return turbo_mode

func _apply_scene_optimizations() -> void:
	if not get_tree() or not get_tree().current_scene or cull_applied:
		return
	cull_applied = true
	var root := get_tree().current_scene

	# 1. Strip expensive GPU post-processing on mobile while preserving ACES + vibrant colors!
	var we := root.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if is_instance_valid(we) and is_instance_valid(we.environment):
		var env := we.environment
		env.ssao_enabled = false
		env.ssil_enabled = false
		env.sdfgi_enabled = false
		env.volumetric_fog_enabled = false
		if is_mobile:
			env.glow_enabled = false
			env.fog_enabled = false
			env.tonemap_mode = Environment.TONE_MAPPER_ACES
			env.adjustment_enabled = true
			env.adjustment_saturation = 1.40
			env.adjustment_contrast = 1.06

	# 2. Single-cascade orthogonal sun shadow with tight 32m range on mobile
	var sun := root.find_child("DirectionalLight3D", true, false) as DirectionalLight3D
	if is_instance_valid(sun):
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 32.0 if is_mobile else 68.0
		sun.directional_shadow_blend_splits = false
		sun.shadow_bias = 0.14

	# 3. Tighten camera far clip to slash vertex & fragment overdraw
	var cam := get_viewport().get_camera_3d()
	if is_instance_valid(cam):
		cam.far = 135.0 if is_mobile else 240.0

	# 4. City mesh distance culling + shadow stripping (zero dither fade cost on Mali-G52)
	var city := root.find_child("maincity", true, false)
	if is_instance_valid(city):
		var scanned: int = 0
		for n in city.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = n as MeshInstance3D
			if not is_instance_valid(mi) or mi.mesh == null:
				continue
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			var sz: Vector3 = mi.mesh.get_aabb().size
			var max_dim: float = maxf(sz.x, maxf(sz.y, sz.z))
			if max_dim < 2.5:
				mi.visibility_range_end = 28.0 if is_mobile else 62.0
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif max_dim < 10.0:
				mi.visibility_range_end = 62.0 if is_mobile else 125.0
				if is_mobile:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				mi.visibility_range_end = 135.0 if is_mobile else 240.0
			scanned += 1
			if scanned % 90 == 0:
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
			var res_pct: int = int(round(current_scale * 100.0))
			fps_lbl.text = str(int(round(inst_fps))) + " FPS | " + str(mem_mb) + " MB | " + str(res_pct) + "%"

		var vp := get_viewport()
		if is_instance_valid(vp) and not turbo_mode:
			if fps_ema < 95.0 and current_scale > 0.50:
				current_scale = maxf(0.50, current_scale - 0.04)
				vp.scaling_3d_scale = current_scale
			elif fps_ema > 145.0 and current_scale < (0.85 if is_mobile else 1.0):
				current_scale = minf(0.85 if is_mobile else 1.0, current_scale + 0.02)
				vp.scaling_3d_scale = current_scale

	watchdog_timer += delta
	if watchdog_timer >= 3.5:
		watchdog_timer = 0.0
		_enforce_memory_caps()

func _enforce_memory_caps() -> void:
	if not get_tree():
		return
	var max_debris: int = 10 if is_mobile else 16
	var debris := get_tree().get_nodes_in_group("temp_debris")
	if debris.size() > max_debris:
		for i in range(debris.size() - max_debris):
			if is_instance_valid(debris[i]):
				debris[i].queue_free()

	var max_rags: int = 2 if is_mobile else 3
	var rags := get_tree().get_nodes_in_group("active_ragdolls")
	if rags.size() > max_rags:
		for i in range(rags.size() - max_rags):
			if is_instance_valid(rags[i]) and not bool(rags[i].get("is_player_ragdoll")):
				rags[i].queue_free()

static func purge_world_clutter(tree: SceneTree) -> void:
	if not tree:
		return
	for grp in ["temp_debris", "active_ragdolls"]:
		for n in tree.get_nodes_in_group(grp):
			if is_instance_valid(n):
				n.queue_free()
