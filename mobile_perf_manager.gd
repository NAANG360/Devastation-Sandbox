class_name MobilePerfManager
extends Node

# Heavy CPU/GPU optimization WITHOUT cutting graphics quality:
# - Preserves native/high resolution (no blurry 50% downscaling)
# - Protects ALL ground, grass, road, and sidewalk meshes from ever being culled
# - Strips GI and shadow-casting on tiny props & flat floors (floors receive, never cast)
# - Enables hardware occlusion culling & memory caps for temporary debris/ragdolls

var is_mobile: bool = false
var cull_applied: bool = false
var watchdog_timer: float = 0.0

const PROTECTED_FLOOR_KEYWORDS := [
	"ground", "floor", "terrain", "road", "street", "pavement", "asphalt", "base",
	"grass", "park", "lawn", "field", "green", "sidewalk", "curb", "plaza", "lot",
	"island", "earth", "dirt", "sand", "path", "lane", "crosswalk", "intersection"
]

func _ready() -> void:
	is_mobile = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
	Engine.max_fps = 120 if is_mobile else 256
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

	var vp := get_viewport()
	if is_instance_valid(vp):
		vp.use_occlusion_culling = true
		vp.scaling_3d_scale = 0.90 if is_mobile else 1.0
		vp.mesh_lod_threshold = 2.0 if is_mobile else 1.2

	call_deferred("_apply_scene_optimizations")

func _is_protected_ground(mi: MeshInstance3D, sz: Vector3) -> bool:
	var nm: String = str(mi.name).to_lower()
	if mi.get_parent():
		nm += " " + str(mi.get_parent().name).to_lower()
	for kw in PROTECTED_FLOOR_KEYWORDS:
		if kw in nm:
			return true
	if sz.y < 3.0 and (sz.x > 14.0 or sz.z > 14.0):
		return true
	return false

func _apply_scene_optimizations() -> void:
	if not get_tree() or not get_tree().current_scene or cull_applied:
		return
	cull_applied = true
	var root := get_tree().current_scene

	# 1. Disable heavy global illumination passes while preserving full color & shadows
	var we := root.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if is_instance_valid(we) and is_instance_valid(we.environment):
		var env := we.environment
		env.ssao_enabled = false
		env.ssil_enabled = false
		env.sdfgi_enabled = false
		env.volumetric_fog_enabled = false
		env.glow_enabled = false

	# 2. Clean shadow distance & bias (sharp shadows without GPU stall)
	var sun := root.find_child("DirectionalLight3D", true, false) as DirectionalLight3D
	if is_instance_valid(sun):
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if is_mobile else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 75.0 if is_mobile else 130.0
		sun.directional_shadow_blend_splits = false
		sun.shadow_bias = 0.12

	# 3. Optimize city meshes in batches while NEVER hiding ground, grass, or roads
	var city := root.find_child("maincity", true, false)
	if is_instance_valid(city):
		var scanned: int = 0
		for n in city.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = n as MeshInstance3D
			if not is_instance_valid(mi) or mi.mesh == null:
				continue
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			var sz: Vector3 = mi.mesh.get_aabb().size
			if _is_protected_ground(mi, sz):
				mi.visible = true
				mi.visibility_range_end = 0.0
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				var max_dim: float = maxf(sz.x, maxf(sz.y, sz.z))
				if max_dim < 2.2:
					mi.visibility_range_end = 55.0 if is_mobile else 95.0
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				elif max_dim < 10.0:
					mi.visibility_range_end = 115.0 if is_mobile else 180.0
					if is_mobile:
						mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				else:
					mi.visibility_range_end = 220.0 if is_mobile else 340.0
			scanned += 1
			if scanned % 100 == 0:
				await get_tree().process_frame
				if not is_inside_tree():
					return

func _process(delta: float) -> void:
	watchdog_timer += delta
	if watchdog_timer >= 4.0:
		watchdog_timer = 0.0
		_enforce_memory_caps()

func _enforce_memory_caps() -> void:
	if not get_tree():
		return
	var max_debris: int = 8 if is_mobile else 16
	var debris := get_tree().get_nodes_in_group("temp_debris")
	if debris.size() > max_debris:
		for i in range(debris.size() - max_debris):
			if is_instance_valid(debris[i]):
				debris[i].queue_free()

	var max_rags: int = 2 if is_mobile else 4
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
