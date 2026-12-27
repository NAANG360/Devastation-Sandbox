class_name BossModeController
extends Node

# Manages:
# - Boss Battle Mode (active only when "No Effect" is disabled in Admin Panel)
# - Global Boss Bars for the Boss Player AND every owned vehicle / aircraft / summon
# - Lightweight Golden Aura (low-draw-call shell + ground ring + sparse sparks)
# - Phase 2 Truth-Seeking Orbs (9 obsidian orbs that grow big, orbit, shield, and launch)
# - Telekinesis (grab, hover-hold, and yeet NPCs, players, cars, or rigid props)

var player: Node3D = null
var boss_active: bool = false
var phase2_active: bool = false
var boss_max_hp: float = 5000.0
var boss_hp: float = 5000.0

# Visual nodes (attached to player)
var aura_root: Node3D = null
var aura_shell: MeshInstance3D = null
var aura_ring: MeshInstance3D = null
var aura_particles: CPUParticles3D = null

var orbs_root: Node3D = null
var orbs: Array[MeshInstance3D] = []
var orb_cooldowns: Array[float] = []
var orb_angle: float = 0.0
var orb_scale_current: float = 0.0
var orb_hit_tick: float = 0.0

# Telekinesis state
var tk_target: Node3D = null
var tk_hold_dist: float = 11.0
var tk_ring: MeshInstance3D = null

# Boss Bars HUD
var hud_layer: CanvasLayer = null
var bar_stack: VBoxContainer = null
var main_bar_lbl: Label = null
var main_bar: ProgressBar = null
var sub_bars_box: VBoxContainer = null
var sub_bar_timer: float = 0.0

func setup(owner_p: Node3D) -> void:
	player = owner_p
	_build_boss_hud()

func _make_style(bg: Color, radius: int = 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	return s

func _build_boss_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 70
	add_child(hud_layer)

	bar_stack = VBoxContainer.new()
	bar_stack.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar_stack.offset_left = 120.0
	bar_stack.offset_right = -120.0
	bar_stack.offset_top = 10.0
	bar_stack.offset_bottom = 170.0
	bar_stack.add_theme_constant_override("separation", 4)
	bar_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_stack.visible = false
	hud_layer.add_child(bar_stack)

	main_bar_lbl = Label.new()
	main_bar_lbl.text = "BOSS - PHASE 1"
	main_bar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main_bar_lbl.add_theme_font_size_override("font_size", 16)
	main_bar_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.28))
	main_bar_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.08))
	main_bar_lbl.add_theme_constant_override("outline_size", 5)
	bar_stack.add_child(main_bar_lbl)

	main_bar = ProgressBar.new()
	main_bar.custom_minimum_size = Vector2(0, 18)
	main_bar.max_value = boss_max_hp
	main_bar.value = boss_hp
	main_bar.show_percentage = false
	main_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_bar.add_theme_stylebox_override("background", _make_style(Color(0.08, 0.07, 0.12, 0.85), 6))
	main_bar.add_theme_stylebox_override("fill", _make_style(Color(0.96, 0.74, 0.12), 6))
	bar_stack.add_child(main_bar)

	sub_bars_box = VBoxContainer.new()
	sub_bars_box.add_theme_constant_override("separation", 3)
	sub_bars_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_stack.add_child(sub_bars_box)

func set_boss_mode(enabled: bool) -> void:
	if boss_active == enabled:
		return
	boss_active = enabled
	phase2_active = false
	if boss_active:
		boss_max_hp = 5000.0
		boss_hp = boss_max_hp
		if is_instance_valid(player):
			player.set("max_health", boss_max_hp)
			player.set("current_health", boss_hp)
		_spawn_golden_aura()
		_spawn_truth_seeking_orbs()
		if is_instance_valid(bar_stack):
			bar_stack.visible = true
		_update_main_bar_visuals()
		_notify("Boss Battle Mode enabled. Golden Aura active.")
	else:
		_clear_aura_and_orbs()
		release_telekinesis(false)
		if is_instance_valid(bar_stack):
			bar_stack.visible = false
		if is_instance_valid(player):
			player.set("max_health", 350.0)
			player.set("current_health", minf(float(player.get("current_health")), 350.0))
		_notify("No Effect enabled. Returned to normal mode.")

func trigger_phase2() -> void:
	if not boss_active or phase2_active:
		return
	phase2_active = true
	_update_main_bar_visuals()
	_notify("Phase 2 awakened: Giant Truth-Seeking Orbs deployed.")

func sync_hp_from_player(cur_hp: float, max_hp_val: float) -> void:
	if not boss_active:
		return
	boss_max_hp = maxf(max_hp_val, 1.0)
	boss_hp = clampf(cur_hp, 0.0, boss_max_hp)
	if is_instance_valid(main_bar):
		main_bar.max_value = boss_max_hp
		main_bar.value = boss_hp
	if not phase2_active and boss_hp <= boss_max_hp * 0.5 and boss_hp > 0.0:
		trigger_phase2()

func _update_main_bar_visuals() -> void:
	if not is_instance_valid(main_bar_lbl) or not is_instance_valid(main_bar):
		return
	var uname: String = str(GlobalData.username) if GlobalData.username != "" else str(player.name)
	if phase2_active:
		main_bar_lbl.text = "BOSS: " + uname.to_upper() + " - PHASE 2 (TRUTH-SEEKING ORBS)"
		main_bar_lbl.add_theme_color_override("font_color", Color(0.84, 0.58, 1.0))
		main_bar.add_theme_stylebox_override("fill", _make_style(Color(0.58, 0.24, 0.96), 6))
	else:
		main_bar_lbl.text = "BOSS: " + uname.to_upper() + " - PHASE 1"
		main_bar_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.28))
		main_bar.add_theme_stylebox_override("fill", _make_style(Color(0.96, 0.74, 0.12), 6))

func _spawn_golden_aura() -> void:
	_clear_aura_and_orbs()
	if not is_instance_valid(player):
		return

	aura_root = Node3D.new()
	aura_root.name = "BossGoldenAura"
	player.add_child(aura_root)

	# 1. Ultra-cheap additive golden energy shell (1 draw call, zero shadows)
	aura_shell = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.72
	cm.bottom_radius = 1.05
	cm.height = 2.35
	cm.radial_segments = 12
	cm.rings = 1
	aura_shell.mesh = cm
	aura_shell.position = Vector3(0.0, 1.15, 0.0)
	aura_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(1.0, 0.80, 0.18, 0.22)
	smat.emission_enabled = true
	smat.emission = Color(1.0, 0.78, 0.14)
	smat.emission_energy_multiplier = 2.6
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aura_shell.material_override = smat
	aura_root.add_child(aura_shell)

	# 2. Rotating golden ground ring
	aura_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.15
	tm.outer_radius = 1.38
	tm.rings = 14
	tm.ring_segments = 6
	aura_ring.mesh = tm
	aura_ring.position = Vector3(0.0, 0.08, 0.0)
	aura_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(1.0, 0.85, 0.22, 0.78)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.80, 0.16)
	rmat.emission_energy_multiplier = 3.2
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aura_ring.material_override = rmat
	aura_root.add_child(aura_ring)

	# 3. Minimal rising golden sparks (only 8 particles -> super light on Mali-G52)
	aura_particles = CPUParticles3D.new()
	aura_particles.amount = 8
	aura_particles.lifetime = 1.1
	aura_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	aura_particles.emission_ring_radius = 1.1
	aura_particles.emission_ring_height = 0.2
	aura_particles.direction = Vector3(0.0, 1.0, 0.0)
	aura_particles.spread = 12.0
	aura_particles.gravity = Vector3.ZERO
	aura_particles.initial_velocity_min = 1.6
	aura_particles.initial_velocity_max = 3.0
	var pm := BoxMesh.new()
	pm.size = Vector3(0.10, 0.28, 0.10)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(1.0, 0.88, 0.30, 0.85)
	pmat.emission_enabled = true
	pmat.emission = Color(1.0, 0.82, 0.20)
	pmat.emission_energy_multiplier = 3.0
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.material = pmat
	aura_particles.mesh = pm
	aura_root.add_child(aura_particles)

func _spawn_truth_seeking_orbs() -> void:
	if not is_instance_valid(player):
		return
	orbs_root = Node3D.new()
	orbs_root.name = "TruthSeekingOrbsRoot"
	player.add_child(orbs_root)
	orbs.clear()
	orb_cooldowns.clear()
	orb_scale_current = 0.01

	# Shared low-poly sphere mesh + obsidian violet-rimmed material (1 mesh, 1 mat for all 9 orbs!)
	var sm := SphereMesh.new()
	sm.radius = 0.58
	sm.height = 1.16
	sm.radial_segments = 12
	sm.rings = 8

	var omat := StandardMaterial3D.new()
	omat.albedo_color = Color(0.03, 0.02, 0.06, 1.0)
	omat.metallic = 0.85
	omat.roughness = 0.12
	omat.emission_enabled = true
	omat.emission = Color(0.42, 0.14, 0.88)
	omat.emission_energy_multiplier = 1.35

	for i in range(9):
		var orb := MeshInstance3D.new()
		orb.name = "TruthSeekingOrb_" + str(i)
		orb.mesh = sm
		orb.material_override = omat
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		orb.visible = false
		orbs_root.add_child(orb)
		orbs.append(orb)
		orb_cooldowns.append(0.0)

func _clear_aura_and_orbs() -> void:
	if is_instance_valid(aura_root):
		aura_root.queue_free()
		aura_root = null
	if is_instance_valid(orbs_root):
		orbs_root.queue_free()
		orbs_root = null
	orbs.clear()
	orb_cooldowns.clear()

func launch_truth_seeking_orb() -> void:
	if not boss_active or not phase2_active or not is_instance_valid(player):
		_notify("Enter Boss Phase 2 to fire Truth-Seeking Orbs.")
		return
	var ready_idx: int = -1
	for i in range(orb_cooldowns.size()):
		if orb_cooldowns[i] <= 0.0:
			ready_idx = i
			break
	if ready_idx == -1:
		return
	orb_cooldowns[ready_idx] = 3.2
	if is_instance_valid(orbs[ready_idx]):
		orbs[ready_idx].visible = false

	var cam := player.get_viewport().get_camera_3d()
	var dir: Vector3 = -cam.global_transform.basis.z.normalized() if is_instance_valid(cam) else -player.global_transform.basis.z.normalized()
	var start_pos: Vector3 = player.global_position + Vector3(0.0, 2.0, 0.0) + dir * 2.2
	var world: Node = player.get_tree().current_scene
	if not is_instance_valid(world):
		return

	var proj := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.72
	sm.height = 1.44
	sm.radial_segments = 10
	sm.rings = 6
	proj.mesh = sm
	proj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.02, 0.01, 0.05)
	mat.emission_enabled = true
	mat.emission = Color(0.55, 0.18, 1.0)
	mat.emission_energy_multiplier = 2.4
	proj.material_override = mat
	world.add_child(proj)
	proj.global_position = start_pos

	var end_pos: Vector3 = start_pos + dir * 85.0
	var ss := player.get_world_3d().direct_space_state
	if ss:
		var q := PhysicsRayQueryParameters3D.create(start_pos, end_pos)
		q.exclude = [player.get_rid()]
		var hit := ss.intersect_ray(q)
		if hit:
			end_pos = hit["position"]

	var flight_t: float = clampf(start_pos.distance_to(end_pos) / 72.0, 0.08, 1.2)
	var tw := world.create_tween()
	tw.tween_property(proj, "global_position", end_pos, flight_t)
	tw.tween_callback(func():
		if is_instance_valid(proj):
			proj.queue_free()
		_detonate_orb_at(end_pos)
	)

func _detonate_orb_at(pos: Vector3) -> void:
	if not is_instance_valid(player):
		return
	var world: Node = player.get_tree().current_scene
	if not is_instance_valid(world):
		return
	var blast := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 10
	sm.rings = 6
	blast.mesh = sm
	blast.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0.02, 0.16, 0.82)
	mat.emission_enabled = true
	mat.emission = Color(0.62, 0.20, 1.0)
	mat.emission_energy_multiplier = 3.5
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blast.material_override = mat
	world.add_child(blast)
	blast.global_position = pos
	var tw := world.create_tween().set_parallel(true)
	tw.tween_property(blast, "scale", Vector3(11.0, 11.0, 11.0), 0.32).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.38)
	tw.chain().tween_callback(blast.queue_free)

	for grp in ["npcs", "vehicles", "player"]:
		for n in player.get_tree().get_nodes_in_group(grp):
			if n == player or not is_instance_valid(n) or not (n is Node3D):
				continue
			var d: float = (n as Node3D).global_position.distance_to(pos)
			if d <= 12.0:
				var push: Vector3 = ((n as Node3D).global_position - pos).normalized() * 24.0 + Vector3(0.0, 11.0, 0.0)
				if n.has_method("take_damage_at"):
					n.take_damage_at(240.0, pos)
				elif n.has_method("take_damage"):
					n.take_damage(240.0)
				if n.has_method("launch_ragdoll"):
					n.launch_ragdoll(push)
				elif n.has_method("rpc_trigger_ragdoll"):
					n.rpc("rpc_trigger_ragdoll", push)

# ==============================================================================
# TELEKINESIS (GRAB -> SUSPEND -> THROW)
# ==============================================================================
func toggle_telekinesis() -> void:
	if not is_instance_valid(player):
		return
	if is_instance_valid(tk_target):
		release_telekinesis(true)
		return

	var cam := player.get_viewport().get_camera_3d()
	if not is_instance_valid(cam):
		return
	var origin: Vector3 = cam.global_position
	var fwd: Vector3 = -cam.global_transform.basis.z.normalized()
	var max_range: float = 55.0 if boss_active else 38.0

	# First try direct raycast aim
	var ss := player.get_world_3d().direct_space_state
	var picked: Node3D = null
	if ss:
		var q := PhysicsRayQueryParameters3D.create(origin, origin + fwd * max_range)
		q.exclude = [player.get_rid()]
		var hit := ss.intersect_ray(q)
		if hit and hit["collider"] is Node3D:
			var col: Node3D = hit["collider"] as Node3D
			if col != player and (col is CharacterBody3D or col is RigidBody3D or col.is_in_group("vehicles") or col.is_in_group("npcs")):
				picked = col

	# Fallback: nearest entity inside aim cone
	if not is_instance_valid(picked):
		var best_score: float = 9999.0
		for grp in ["npcs", "vehicles", "player"]:
			for n in player.get_tree().get_nodes_in_group(grp):
				if n == player or not is_instance_valid(n) or not (n is Node3D):
					continue
				var n3: Node3D = n as Node3D
				var to_n: Vector3 = n3.global_position - origin
				var dist: float = to_n.length()
				if dist < 2.0 or dist > max_range:
					continue
				var dot_v: float = to_n.normalized().dot(fwd)
				if dot_v > 0.72:
					var score: float = dist * (1.5 - dot_v)
					if score < best_score:
						best_score = score
						picked = n3

	if not is_instance_valid(picked):
		_notify("Telekinesis: No target in view.")
		return

	tk_target = picked
	tk_hold_dist = clampf(origin.distance_to(picked.global_position), 7.0, 22.0)
	_spawn_tk_ring()
	_notify("Telekinesis locked: " + str(picked.name) + ". Tap again to launch.")

func _spawn_tk_ring() -> void:
	if is_instance_valid(tk_ring):
		tk_ring.queue_free()
	var world: Node = player.get_tree().current_scene
	if not is_instance_valid(world):
		return
	tk_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.2
	tm.outer_radius = 1.4
	tm.rings = 14
	tm.ring_segments = 6
	tk_ring.mesh = tm
	tk_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.82, 0.22, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.76, 0.16)
	mat.emission_energy_multiplier = 3.4
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tk_ring.material_override = mat
	world.add_child(tk_ring)

func release_telekinesis(throw_forward: bool) -> void:
	var target := tk_target
	tk_target = null
	if is_instance_valid(tk_ring):
		tk_ring.queue_free()
		tk_ring = null
	if not throw_forward or not is_instance_valid(target) or not is_instance_valid(player):
		return

	var cam := player.get_viewport().get_camera_3d()
	var fwd: Vector3 = -cam.global_transform.basis.z.normalized() if is_instance_valid(cam) else -player.global_transform.basis.z.normalized()
	var power: float = 42.0 if boss_active else 28.0
	var launch: Vector3 = fwd * power + Vector3(0.0, 9.0, 0.0)

	if target.has_method("launch_ragdoll"):
		target.launch_ragdoll(launch)
	elif target.has_method("rpc_trigger_ragdoll"):
		target.rpc("rpc_trigger_ragdoll", launch)
	elif target is RigidBody3D:
		(target as RigidBody3D).linear_velocity = launch
	elif target is CharacterBody3D:
		(target as CharacterBody3D).velocity = launch
	_notify("Telekinesis throw.")

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return

	# 1. Telekinesis hold loop
	if is_instance_valid(tk_target):
		var cam := player.get_viewport().get_camera_3d()
		if is_instance_valid(cam):
			var hold_pos: Vector3 = cam.global_position - cam.global_transform.basis.z.normalized() * tk_hold_dist + Vector3(0.0, 0.8, 0.0)
			if tk_target is RigidBody3D:
				var rb := tk_target as RigidBody3D
				rb.linear_velocity = (hold_pos - rb.global_position) * 9.0
				rb.angular_velocity = Vector3(0.0, 3.0, 0.0)
			elif tk_target is CharacterBody3D:
				var cb := tk_target as CharacterBody3D
				cb.global_position = cb.global_position.lerp(hold_pos, clampf(delta * 10.0, 0.0, 1.0))
				cb.velocity = Vector3.ZERO
			else:
				tk_target.global_position = tk_target.global_position.lerp(hold_pos, clampf(delta * 10.0, 0.0, 1.0))
			if is_instance_valid(tk_ring):
				tk_ring.global_position = tk_target.global_position + Vector3(0.0, 0.6, 0.0)
				tk_ring.rotation.y += delta * 4.5
				tk_ring.rotation.x = sin(float(Time.get_ticks_msec()) * 0.004) * 0.35

	if not boss_active:
		return

	# 2. Golden aura pulse
	var t_sec: float = float(Time.get_ticks_msec()) * 0.001
	if is_instance_valid(aura_ring):
		aura_ring.rotation.y += delta * 2.2
	if is_instance_valid(aura_shell):
		var pulse: float = 1.0 + sin(t_sec * 5.0) * 0.08
		aura_shell.scale = Vector3(pulse, 1.0, pulse)

	# 3. Phase 2 Giant Truth-Seeking Orbs orbiting around the player
	if phase2_active and not orbs.is_empty():
		orb_angle += delta * 1.9
		orb_scale_current = lerpf(orb_scale_current, 1.35, clampf(delta * 3.5, 0.0, 1.0))
		var orbit_r: float = 2.85
		for i in range(orbs.size()):
			if orb_cooldowns[i] > 0.0:
				orb_cooldowns[i] = maxf(0.0, orb_cooldowns[i] - delta)
			var orb := orbs[i]
			if not is_instance_valid(orb):
				continue
			orb.visible = (orb_cooldowns[i] <= 0.0)
			if not orb.visible:
				continue
			var ang: float = orb_angle + float(i) * (TAU / float(orbs.size()))
			var bob_y: float = 1.85 + sin(ang * 2.0 + t_sec * 2.4) * 0.65
			orb.position = Vector3(cos(ang) * orbit_r, bob_y, sin(ang) * orbit_r)
			orb.scale = Vector3(orb_scale_current, orb_scale_current, orb_scale_current)

		# Periodic proximity knockback for enemies touching the orbiting orbs (throttled for FPS!)
		orb_hit_tick += delta
		if orb_hit_tick >= 0.35:
			orb_hit_tick = 0.0
			for n in player.get_tree().get_nodes_in_group("npcs"):
				if is_instance_valid(n) and n is Node3D:
					var d: float = (n as Node3D).global_position.distance_to(player.global_position)
					if d <= 3.8:
						var push: Vector3 = ((n as Node3D).global_position - player.global_position).normalized() * 18.0 + Vector3(0.0, 9.0, 0.0)
						if n.has_method("take_damage"): n.take_damage(80.0)
						if n.has_method("launch_ragdoll"): n.launch_ragdoll(push)

	# 4. Refresh sub-boss bars for ALL owned vehicles, aircraft, and summons every 0.5s
	sub_bar_timer += delta
	if sub_bar_timer >= 0.5:
		sub_bar_timer = 0.0
		_refresh_owned_boss_bars()

func _refresh_owned_boss_bars() -> void:
	if not is_instance_valid(sub_bars_box) or not is_instance_valid(player):
		return
	for c in sub_bars_box.get_children():
		c.queue_free()

	# A. Owned / Active Vehicle
	var car: Node = player.get("current_car")
	if not is_instance_valid(car):
		car = player.get("active_car_instance")
	if is_instance_valid(car):
		var chp: float = float(car.get("health")) if "health" in car else 280.0
		_add_sub_boss_bar("BOSS VEHICLE: " + str(car.name).to_upper(), chp, 300.0, Color(0.94, 0.48, 0.14))

	# B. Owned Aircraft
	for ac in player.get_tree().get_nodes_in_group("vehicles"):
		if is_instance_valid(ac) and ac is FlyableAircraft:
			var ahp: float = float(ac.get("health"))
			_add_sub_boss_bar("BOSS AIRCRAFT: " + str(ac.name).to_upper(), ahp, 350.0, Color(0.24, 0.68, 0.96))
			break

	# C. Active Nine-Tails Summon
	var beast: Node = player.get("my_beast")
	if is_instance_valid(beast):
		var khp: float = float(player.get("kurama_hp"))
		var kmax: float = float(player.get("kurama_max_hp"))
		_add_sub_boss_bar("BOSS SUMMON: NINE-TAILS", khp, maxf(kmax, 1.0), Color(0.96, 0.28, 0.12))

func _add_sub_boss_bar(title: String, val: float, max_val: float, col: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_bars_box.add_child(row)

	var l := Label.new()
	l.text = title
	l.custom_minimum_size = Vector2(180, 0)
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", Color(0.94, 0.94, 0.98))
	row.add_child(l)

	var pb := ProgressBar.new()
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.custom_minimum_size = Vector2(0, 10)
	pb.max_value = max_val
	pb.value = clampf(val, 0.0, max_val)
	pb.show_percentage = false
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pb.add_theme_stylebox_override("background", _make_style(Color(0.08, 0.08, 0.12, 0.8), 4))
	pb.add_theme_stylebox_override("fill", _make_style(col, 4))
	row.add_child(pb)

func _notify(msg: String) -> void:
	if is_instance_valid(player):
		var fm: Node = player.get("fun_manager")
		if is_instance_valid(fm) and fm.has_method("show_popup"):
			fm.show_popup(msg, Color(1.0, 0.86, 0.30))
