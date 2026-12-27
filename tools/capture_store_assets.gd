extends SceneTree

const OUT_DIR := "store_assets"

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + OUT_DIR))
	call_deferred("_run_capture")

func _hide_all_ui(node: Node) -> void:
	if node is CanvasLayer:
		(node as CanvasLayer).visible = false
	elif node is Control:
		(node as Control).visible = false
	for c in node.get_children():
		_hide_all_ui(c)

func _wait_frames(count: int) -> void:
	for i in range(count):
		await process_frame

func _apply_vibrant_visuals(world: Node) -> void:
	# Override mobile downscaling so screenshots are crisp native 1080p
	root.scaling_3d_scale = 1.0
	root.msaa_3d = Viewport.MSAA_4X

	# Re-trigger DirectionalLight3D sunny vibrant preset
	var sun := world.find_child("DirectionalLight3D", true, false)
	if is_instance_valid(sun):
		if sun.has_method("_apply_mode"):
			sun.call("_apply_mode", 0, true)
		if sun is DirectionalLight3D:
			var dl := sun as DirectionalLight3D
			dl.rotation_degrees.x = -52.0
			dl.light_color = Color(1.0, 0.96, 0.86)
			dl.light_energy = 1.55
			dl.shadow_enabled = true

	# Explicitly enforce vibrant WorldEnvironment post-processing filters
	var we := world.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if is_instance_valid(we) and we.environment != null:
		var env := we.environment
		env.adjustment_enabled = true
		env.adjustment_brightness = 1.08
		env.adjustment_contrast = 1.12
		env.adjustment_saturation = 1.44
		env.glow_enabled = true
		env.glow_intensity = 0.45
		env.glow_bloom = 0.14
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 1.08
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.84, 0.92, 1.0)
		env.ambient_light_energy = 1.2
		env.background_energy_multiplier = 1.12
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_density = 0.22
		env.fog_depth_begin = 160.0
		env.fog_depth_end = 420.0
		env.fog_light_color = Color(0.58, 0.85, 1.0)
		env.fog_light_energy = 1.05
		if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
			var sky := env.sky.sky_material as ProceduralSkyMaterial
			sky.sky_top_color = Color(0.14, 0.56, 0.96)
			sky.sky_horizon_color = Color(0.62, 0.88, 1.0)
			sky.ground_horizon_color = Color(0.58, 0.84, 0.95)
			sky.ground_bottom_color = Color(0.32, 0.56, 0.36)
			sky.sky_energy_multiplier = 1.18

	# Disable distance culling so the full city skyline renders cleanly
	var map_opt := world.find_child("MapOptimizer", true, false)
	if is_instance_valid(map_opt) and "render_distance" in map_opt:
		map_opt.render_distance = 1200.0
	var city := world.find_child("maincity", true, false)
	if is_instance_valid(city):
		_clear_visibility_culling(city)

func _clear_visibility_culling(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).visibility_range_end = 0.0
	for c in node.get_children():
		_clear_visibility_culling(c)

func _compute_city_aabb(city: Node) -> AABB:
	var has_box := false
	var total := AABB()
	var stack: Array[Node] = [city]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if not mi.visible or mi.mesh == null:
				continue
			var local_aabb := mi.mesh.get_aabb()
			var world_aabb := mi.global_transform * local_aabb
			# Skip huge ground planes or far-away props (> 600m) so center stays on buildings
			if world_aabb.size.length() > 500.0 or world_aabb.get_center().length() > 600.0:
				continue
			if not has_box:
				total = world_aabb
				has_box = true
			else:
				total = total.merge(world_aabb)
	if not has_box:
		return AABB(Vector3(-40.0, 0.0, -180.0), Vector3(80.0, 30.0, 120.0))
	return total

func _save_rgb_png(img: Image, rel_path: String, target_w: int = 0, target_h: int = 0) -> void:
	if img == null or img.is_empty():
		push_error("Empty image for " + rel_path)
		return
	if target_w > 0 and target_h > 0:
		var src_w := img.get_width()
		var src_h := img.get_height()
		var src_aspect := float(src_w) / maxf(1.0, float(src_h))
		var dst_aspect := float(target_w) / maxf(1.0, float(target_h))
		if src_aspect > dst_aspect:
			var new_w := int(round(src_h * dst_aspect))
			var x_off := int((src_w - new_w) / 2)
			img = img.get_region(Rect2i(x_off, 0, new_w, src_h))
		elif src_aspect < dst_aspect:
			var new_h := int(round(src_w / dst_aspect))
			var y_off := int((src_h - new_h) / 2)
			img = img.get_region(Rect2i(0, y_off, src_w, new_h))
		img.resize(target_w, target_h, Image.INTERPOLATE_LANCZOS)
	if img.get_format() != Image.FORMAT_RGB8:
		var bg := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
		bg.fill(Color(0.043, 0.043, 0.071, 1.0))
		img.convert(Image.FORMAT_RGBA8)
		bg.blend_rect(img, Rect2i(0, 0, img.get_width(), img.get_height()), Vector2i.ZERO)
		bg.convert(Image.FORMAT_RGB8)
		img = bg
	var abs_path := ProjectSettings.globalize_path("res://" + OUT_DIR + "/" + rel_path)
	var err := img.save_png(abs_path)
	print("[StoreAssets] Saved ", abs_path, " (", img.get_width(), "x", img.get_height(), ") err=", err)

func _export_icon() -> void:
	var icon_setting: String = str(ProjectSettings.get_setting("application/config/icon", "res://icon.svg"))
	var tex := ResourceLoader.load(icon_setting)
	if tex is Texture2D:
		var img := (tex as Texture2D).get_image()
		_save_rgb_png(img, "icon-512x512.png", 512, 512)
	else:
		push_warning("Could not load project icon: " + icon_setting)

func _run_capture() -> void:
	_export_icon()

	var main_packed := ResourceLoader.load("res://main.tscn") as PackedScene
	if main_packed == null:
		push_error("Failed to load res://main.tscn")
		quit(1)
		return

	var world := main_packed.instantiate()
	root.add_child(world)
	current_scene = world

	await _wait_frames(25)
	_apply_vibrant_visuals(world)
	_hide_all_ui(root)
	await _wait_frames(10)

	var cam := world.find_child("Camera3D", true, false) as Camera3D
	if cam == null:
		cam = Camera3D.new()
		cam.transform = Transform3D(Basis(), Vector3(-3.2, 2.0, -135.6))
		world.add_child(cam)
	cam.make_current()
	cam.fov = 72.0
	cam.far = 1200.0
	_apply_vibrant_visuals(world)
	_hide_all_ui(root)
	await _wait_frames(10)

	# Compute real city AABB so skyline & aerial cameras ALWAYS aim directly at the city
	var city := world.find_child("maincity", true, false)
	var city_aabb := _compute_city_aabb(city) if is_instance_valid(city) else AABB(Vector3(-40.0, 0.0, -180.0), Vector3(80.0, 30.0, 120.0))
	var city_center := city_aabb.get_center()
	var city_radius := maxf(45.0, minf(120.0, Vector2(city_aabb.size.x, city_aabb.size.z).length() * 0.42))
	print("[StoreAssets] Computed city center=", city_center, " size=", city_aabb.size, " radius=", city_radius)

	# 1. Feature Banner (1024x500) + Screenshot 1 (1920x1080) from exact NetworkManager camera (NO MENU)
	var vp_img := root.get_texture().get_image()
	_save_rgb_png(vp_img.duplicate(), "banner-1024x500.png", 1024, 500)
	_save_rgb_png(vp_img.duplicate(), "screenshot-1-network-cam.png", 1920, 1080)

	# 2. Screenshot 2: Street-level open city vista looking into the city center
	cam.global_position = Vector3(-18.0, 5.5, -110.0)
	cam.look_at(Vector3(city_center.x, 8.0, city_center.z), Vector3.UP)
	_apply_vibrant_visuals(world)
	_hide_all_ui(root)
	await _wait_frames(8)
	_save_rgb_png(root.get_texture().get_image(), "screenshot-2-city-street.png", 1920, 1080)

	# 3. Screenshot 3: Elevated city skyline looking directly across the downtown buildings
	cam.global_position = Vector3(city_center.x + city_radius * 0.72, 28.0, city_center.z + city_radius * 0.72)
	cam.look_at(Vector3(city_center.x, 10.0, city_center.z), Vector3.UP)
	_apply_vibrant_visuals(world)
	_hide_all_ui(root)
	await _wait_frames(8)
	_save_rgb_png(root.get_texture().get_image(), "screenshot-3-city-skyline.png", 1920, 1080)

	# 4. Screenshot 4: Vehicles showcase on the avenue
	var car_paths := ["res://Rangerover.tscn", "res://defender.tscn", "res://cube_car.tscn"]
	for idx in range(car_paths.size()):
		if ResourceLoader.exists(car_paths[idx]):
			var car_sc := ResourceLoader.load(car_paths[idx]) as PackedScene
			if car_sc:
				var car := car_sc.instantiate()
				world.add_child(car)
				if car is Node3D:
					(car as Node3D).global_position = Vector3(-8.0 + float(idx) * 6.5, 1.2, -132.0)
					(car as Node3D).rotation_degrees = Vector3(0.0, 28.0 - float(idx) * 18.0, 0.0)
	cam.global_position = Vector3(-1.5, 4.2, -120.0)
	cam.look_at(Vector3(-1.5, 1.8, -132.0), Vector3.UP)
	_apply_vibrant_visuals(world)
	_hide_all_ui(root)
	await _wait_frames(10)
	_save_rgb_png(root.get_texture().get_image(), "screenshot-4-vehicles.png", 1920, 1080)

	# 5. Screenshot 5: Wide aerial sandbox overview aimed at city center
	cam.global_position = Vector3(city_center.x - city_radius * 0.85, 52.0, city_center.z - city_radius * 0.85)
	cam.look_at(Vector3(city_center.x, 4.0, city_center.z), Vector3.UP)
	_apply_vibrant_visuals(world)
	_hide_all_ui(root)
	await _wait_frames(8)
	_save_rgb_png(root.get_texture().get_image(), "screenshot-5-sandbox-aerial.png", 1920, 1080)

	print("[StoreAssets] All store assets captured successfully!")
	quit(0)
