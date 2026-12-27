class_name WaterAndGraphicsEnhancer
extends Node3D

# Creates a mobile-fast, gorgeous animated Godot 4 ocean/water shader with:
# - Dual scrolling wave displacement & animated normals
# - Fresnel sky reflection & sparkling sunlit highlights
# - Deep cobalt -> tropical turquoise gradient & animated white foam crests
# - Real water splash particle bursts when players/cars/ragdolls hit water!

const WATER_SHADER_CODE := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(0.01, 0.14, 0.34, 0.94);
uniform vec4 shallow_color : source_color = vec4(0.04, 0.56, 0.72, 0.86);
uniform vec4 foam_color : source_color = vec4(0.95, 0.99, 1.0, 0.96);
uniform float wave_speed = 1.25;
uniform float wave_height = 0.48;

varying float v_crest;
varying vec3 v_world_pos;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * wave_speed;
	float w1 = sin(wp.x * 0.12 + t * 1.1) * cos(wp.z * 0.09 + t * 0.8);
	float w2 = sin((wp.x * 0.24 - wp.z * 0.19) + t * 1.65) * 0.52;
	float w3 = cos((wp.x * 0.07 + wp.z * 0.31) - t * 1.35) * 0.30;
	float h = (w1 + w2 + w3) * wave_height;
	VERTEX.y += h;
	v_crest = clamp((w1 + w2 + w3) * 0.38 + 0.52, 0.0, 1.0);
	v_world_pos = wp + vec3(0.0, h, 0.0);

	float dx = 0.12 * cos(wp.x * 0.12 + t * 1.1) * cos(wp.z * 0.09 + t * 0.8) + 0.125 * cos((wp.x * 0.24 - wp.z * 0.19) + t * 1.65);
	float dz = -0.09 * sin(wp.x * 0.12 + t * 1.1) * sin(wp.z * 0.09 + t * 0.8) - 0.10 * cos((wp.x * 0.24 - wp.z * 0.19) + t * 1.65);
	NORMAL = normalize(vec3(-dx * wave_height * 2.1, 1.0, -dz * wave_height * 2.1));
}

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	// Dual scrolling caustic interference pattern
	float c1 = sin(v_world_pos.x * 0.45 + TIME * 1.4) * sin(v_world_pos.z * 0.45 - TIME * 1.1);
	float c2 = cos((v_world_pos.x - v_world_pos.z) * 0.32 + TIME * 1.7);
	float caustic = smoothstep(0.45, 0.95, (c1 + c2) * 0.5 + 0.35);

	vec3 base_col = mix(deep_color.rgb, shallow_color.rgb, clamp(v_crest * 0.62 + fresnel * 0.52, 0.0, 1.0));
	base_col += vec3(0.06, 0.24, 0.30) * caustic * 0.55;
	float foam_mask = smoothstep(0.74, 0.94, v_crest + caustic * 0.14);
	vec3 final_col = mix(base_col, foam_color.rgb, foam_mask * 0.68);
	final_col += vec3(0.24, 0.36, 0.48) * fresnel;

	ALBEDO = final_col;
	ROUGHNESS = mix(0.04, 0.24, foam_mask);
	METALLIC = 0.28;
	SPECULAR = 0.96;
	ALPHA = mix(0.84, 0.98, clamp(fresnel + foam_mask * 0.8, 0.0, 1.0));
}
"""

static var _cached_water_mat: ShaderMaterial = null

static func get_water_material() -> ShaderMaterial:
	if _cached_water_mat == null:
		var sh := Shader.new()
		sh.code = WATER_SHADER_CODE
		_cached_water_mat = ShaderMaterial.new()
		_cached_water_mat.shader = sh
	return _cached_water_mat

static func create_ocean_mesh(center: Vector3, size_xz: float = 3600.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "ShaderOceanWater"
	var pm := PlaneMesh.new()
	pm.size = Vector2(size_xz, size_xz)
	pm.subdivide_width = 16
	pm.subdivide_depth = 16
	mi.mesh = pm
	mi.material_override = get_water_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(center.x, -14.5, center.z)
	return mi

static func spawn_water_splash(world: Node, pos: Vector3, scale_mult: float = 1.0) -> void:
	if not is_instance_valid(world):
		return
	var splash := CPUParticles3D.new()
	splash.name = "WaterSplashVFX"
	splash.one_shot = true
	splash.explosiveness = 0.92
	splash.amount = 12
	splash.lifetime = 0.75
	splash.direction = Vector3(0.0, 1.0, 0.0)
	splash.spread = 48.0
	splash.initial_velocity_min = 4.5 * scale_mult
	splash.initial_velocity_max = 10.5 * scale_mult
	splash.gravity = Vector3(0.0, -16.0, 0.0)
	var sm := SphereMesh.new()
	sm.radius = 0.18 * scale_mult
	sm.height = 0.36 * scale_mult
	sm.radial_segments = 6
	sm.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.96, 1.0, 0.88)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = mat
	splash.mesh = sm
	world.add_child(splash)
	splash.global_position = pos
	splash.emitting = true

	# Expanding ripple ring on water surface
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.55 * scale_mult
	tm.outer_radius = 0.75 * scale_mult
	ring.mesh = tm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.92, 0.98, 1.0, 0.75)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = rmat
	world.add_child(ring)
	ring.global_position = Vector3(pos.x, pos.y + 0.08, pos.z)
	var tw := world.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(4.5, 1.0, 4.5), 0.7)
	tw.tween_property(rmat, "albedo_color:a", 0.0, 0.7)
	tw.chain().tween_callback(ring.queue_free)

	world.get_tree().create_timer(1.2).timeout.connect(func():
		if is_instance_valid(splash):
			splash.queue_free()
	)

static func upgrade_scene_water_and_atmosphere(scene_root: Node) -> void:
	if not is_instance_valid(scene_root):
		return
	# Upgrade any existing water meshes in the scene to the animated shader!
	for n in scene_root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if not is_instance_valid(mi):
			continue
		var ln: String = mi.name.to_lower()
		if "water" in ln or "ocean" in ln or "river" in ln or "pond" in ln or "pool" in ln:
			mi.material_override = get_water_material()

	# Spawn surrounding animated ocean if not already present
	if scene_root.find_child("ShaderOceanWater", true, false) == null:
		var ocean := create_ocean_mesh(Vector3.ZERO, 3800.0)
		scene_root.add_child(ocean)
