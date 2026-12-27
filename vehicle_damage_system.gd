class_name VehicleDamageSystem
extends Node

# Attaches to any vehicle (TrafficCar, kinematic_car, cube_car) to provide:
# - Zone-based part detachment (bumper, hood, doors, trunk, roof, wheels) on hit!
# - Real driving consequences (missing wheel pulls steering & slows car, missing hood triggers smoke)
# - Progressive Engine Smoke (<60% HP) -> Engine Fire (<35% HP) -> MASSIVE KABOOM (0 HP)!

var vehicle: Node3D = null
var max_hp: float = 280.0
var hp: float = 280.0
var is_exploded: bool = false

var detached_parts: Dictionary = {}
var missing_wheels: int = 0
var steering_pull: float = 0.0
var speed_penalty: float = 1.0

var smoke_particles: CPUParticles3D = null
var fire_particles: CPUParticles3D = null
var fire_light: OmniLight3D = null
var fire_burn_timer: float = 0.0

const PART_ZONES := [
	{"id": "front_bumper", "offset": Vector3(0.0, 0.45, -2.1), "size": Vector3(1.85, 0.35, 0.35), "col": Color(0.18, 0.18, 0.20)},
	{"id": "hood", "offset": Vector3(0.0, 0.95, -1.45), "size": Vector3(1.65, 0.18, 1.15), "col": Color(0.85, 0.22, 0.18)},
	{"id": "left_door", "offset": Vector3(-0.98, 0.85, 0.0), "size": Vector3(0.14, 0.72, 1.35), "col": Color(0.82, 0.20, 0.16)},
	{"id": "right_door", "offset": Vector3(0.98, 0.85, 0.0), "size": Vector3(0.14, 0.72, 1.35), "col": Color(0.82, 0.20, 0.16)},
	{"id": "trunk", "offset": Vector3(0.0, 0.92, 1.75), "size": Vector3(1.65, 0.28, 0.85), "col": Color(0.82, 0.20, 0.16)},
	{"id": "wheel_fl", "offset": Vector3(-0.95, 0.36, -1.3), "size": Vector3(0.32, 0.68, 0.68), "col": Color(0.10, 0.10, 0.11)},
	{"id": "wheel_fr", "offset": Vector3(0.95, 0.36, -1.3), "size": Vector3(0.32, 0.68, 0.68), "col": Color(0.10, 0.10, 0.11)},
	{"id": "wheel_rl", "offset": Vector3(-0.95, 0.36, 1.3), "size": Vector3(0.32, 0.68, 0.68), "col": Color(0.10, 0.10, 0.11)},
	{"id": "wheel_rr", "offset": Vector3(0.95, 0.36, 1.3), "size": Vector3(0.32, 0.68, 0.68), "col": Color(0.10, 0.10, 0.11)}
]

func setup(owner_car: Node3D, starting_hp: float = 280.0) -> void:
	vehicle = owner_car
	max_hp = starting_hp
	hp = starting_hp
	_build_vfx()

func _build_vfx() -> void:
	if not is_instance_valid(vehicle):
		return
	smoke_particles = CPUParticles3D.new()
	smoke_particles.name = "EngineDamageSmoke"
	smoke_particles.emitting = false
	smoke_particles.amount = 10
	smoke_particles.lifetime = 1.25
	smoke_particles.direction = Vector3(0.0, 1.0, 0.15)
	smoke_particles.spread = 24.0
	smoke_particles.initial_velocity_min = 2.2
	smoke_particles.initial_velocity_max = 4.6
	smoke_particles.gravity = Vector3(0.0, 1.8, 0.0)
	smoke_particles.scale_amount_min = 0.55
	smoke_particles.scale_amount_max = 1.4
	var sm := SphereMesh.new()
	sm.radius = 0.26
	sm.height = 0.52
	sm.radial_segments = 6
	sm.rings = 4
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.24, 0.24, 0.26, 0.72)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = smat
	smoke_particles.mesh = sm
	smoke_particles.position = Vector3(0.0, 1.15, -1.35)
	vehicle.add_child(smoke_particles)

	fire_particles = CPUParticles3D.new()
	fire_particles.name = "EngineDamageFire"
	fire_particles.emitting = false
	fire_particles.amount = 12
	fire_particles.lifetime = 0.65
	fire_particles.direction = Vector3(0.0, 1.0, 0.0)
	fire_particles.spread = 28.0
	fire_particles.initial_velocity_min = 2.6
	fire_particles.initial_velocity_max = 5.4
	fire_particles.gravity = Vector3(0.0, 2.5, 0.0)
	fire_particles.scale_amount_min = 0.45
	fire_particles.scale_amount_max = 1.05
	var fm := SphereMesh.new()
	fm.radius = 0.22
	fm.height = 0.44
	fm.radial_segments = 6
	fm.rings = 4
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(1.0, 0.48, 0.08, 0.92)
	fmat.emission_enabled = true
	fmat.emission = Color(1.0, 0.36, 0.04)
	fmat.emission_energy_multiplier = 3.5
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.material = fmat
	fire_particles.mesh = fm
	fire_particles.position = Vector3(0.0, 1.05, -1.35)
	vehicle.add_child(fire_particles)

func _physics_process(delta: float) -> void:
	if is_exploded or not is_instance_valid(vehicle):
		return
	var ratio: float = hp / maxf(max_hp, 1.0)
	if ratio < 0.35 and hp > 0.0:
		# Engine fire slowly burns the car down until KABOOM!
		fire_burn_timer += delta
		if fire_burn_timer >= 0.45:
			fire_burn_timer = 0.0
			apply_damage(10.0, vehicle.global_position + Vector3(0.0, 1.0, 0.0), false)

func apply_damage(amount: float, hit_world_pos: Vector3 = Vector3.INF, allow_detach: bool = true) -> void:
	if is_exploded or not is_instance_valid(vehicle):
		return
	hp -= amount

	if allow_detach and amount >= 18.0:
		_try_detach_nearest_part(hit_world_pos)

	var ratio: float = hp / maxf(max_hp, 1.0)
	if is_instance_valid(smoke_particles):
		smoke_particles.emitting = ratio < 0.62 or detached_parts.has("hood")
	if is_instance_valid(fire_particles):
		fire_particles.emitting = ratio < 0.36

	if hp <= 0.0:
		_explode_car()

func _try_detach_nearest_part(hit_world_pos: Vector3) -> void:
	var best_zone: Dictionary = {}
	var best_dist: float = INF
	var local_hit: Vector3 = Vector3.ZERO
	var has_hit: bool = hit_world_pos != Vector3.INF
	if has_hit:
		local_hit = vehicle.to_local(hit_world_pos)

	for z in PART_ZONES:
		var zid: String = str(z["id"])
		if detached_parts.has(zid):
			continue
		if has_hit:
			var d: float = local_hit.distance_to(z["offset"] as Vector3)
			if d < best_dist:
				best_dist = d
				best_zone = z
		else:
			best_zone = z
			if randi() % 3 == 0:
				break

	if best_zone.is_empty():
		return

	var part_id: String = str(best_zone["id"])
	detached_parts[part_id] = true

	# Try hiding any real matching mesh on the vehicle first (e.g., tire/wheel/door/hood)
	_hide_matching_car_mesh(part_id, best_zone["offset"] as Vector3)

	# Apply driving consequences!
	if part_id.begins_with("wheel_"):
		missing_wheels += 1
		speed_penalty = maxf(0.32, 1.0 - float(missing_wheels) * 0.22)
		if part_id.ends_with("l"):
			steering_pull -= 0.42
		else:
			steering_pull += 0.42
	elif part_id == "hood":
		speed_penalty = minf(speed_penalty, 0.85)
		if is_instance_valid(smoke_particles):
			smoke_particles.emitting = true

	# Spawn flying RigidBody3D detached part chunk!
	if not vehicle.get_tree() or not vehicle.get_tree().current_scene:
		return
	var chunk := RigidBody3D.new()
	chunk.mass = 12.0
	chunk.add_to_group("temp_debris")
	var mi := MeshInstance3D.new()
	var is_wheel: bool = part_id.begins_with("wheel_")
	if is_wheel:
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.34
		cyl.bottom_radius = 0.34
		cyl.height = 0.28
		mi.mesh = cyl
		mi.rotation_degrees.z = 90.0
	else:
		var bm := BoxMesh.new()
		bm.size = best_zone["size"] as Vector3
		mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = _sample_vehicle_color(best_zone["col"] as Color, is_wheel)
	mat.roughness = 0.55
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chunk.add_child(mi)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = (best_zone["size"] as Vector3) * 0.85
	col.shape = bs
	chunk.add_child(col)

	vehicle.get_tree().current_scene.add_child(chunk)
	chunk.global_position = vehicle.to_global(best_zone["offset"] as Vector3)
	var out_dir: Vector3 = (chunk.global_position - vehicle.global_position).normalized()
	if out_dir.length() < 0.05:
		out_dir = Vector3(randf_range(-1.0, 1.0), 0.8, randf_range(-1.0, 1.0)).normalized()
	chunk.apply_central_impulse((out_dir * randf_range(8.0, 15.0) + Vector3(0.0, randf_range(5.0, 10.0), 0.0)) * chunk.mass)
	chunk.angular_velocity = Vector3(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0), randf_range(-9.0, 9.0))
	vehicle.get_tree().create_timer(6.0).timeout.connect(func():
		if is_instance_valid(chunk):
			chunk.queue_free()
	)

func _hide_matching_car_mesh(part_id: String, local_offset: Vector3) -> void:
	if not is_instance_valid(vehicle):
		return
	var target_world: Vector3 = vehicle.to_global(local_offset)
	var best_node: Node3D = null
	var best_d: float = 1.65
	var want_wheel: bool = part_id.begins_with("wheel_")
	for node in vehicle.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		if not is_instance_valid(mi) or not mi.visible:
			continue
		var ln: String = mi.name.to_lower()
		if want_wheel:
			if not ("wheel" in ln or "tire" in ln or "rim" in ln):
				continue
		else:
			if "wheel" in ln or "tire" in ln or "body" in ln or "chassis" in ln:
				continue
		var d: float = mi.global_position.distance_to(target_world)
		if d < best_d:
			best_d = d
			best_node = mi
	if is_instance_valid(best_node):
		best_node.visible = false

func _sample_vehicle_color(fallback: Color, is_wheel: bool) -> Color:
	if is_wheel:
		return fallback
	if is_instance_valid(vehicle):
		for node in vehicle.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = node as MeshInstance3D
			var mat: Material = mi.material_override
			if mat == null and mi.mesh and mi.mesh.get_surface_count() > 0:
				mat = mi.mesh.surface_get_material(0)
			if mat is StandardMaterial3D:
				return (mat as StandardMaterial3D).albedo_color
	return fallback

func _explode_car() -> void:
	if is_exploded or not is_instance_valid(vehicle):
		return
	is_exploded = true
	var blast_pos: Vector3 = vehicle.global_position + Vector3(0.0, 0.9, 0.0)
	var world: Node = vehicle.get_tree().current_scene if vehicle.get_tree() else null

	# Blow off remaining major parts
	for z in PART_ZONES:
		var zid: String = str(z["id"])
		if not detached_parts.has(zid) and randi() % 2 == 0:
			_try_detach_nearest_part(vehicle.to_global(z["offset"] as Vector3))

	# Char vehicle black
	var char_mat := StandardMaterial3D.new()
	char_mat.albedo_color = Color(0.07, 0.07, 0.08)
	char_mat.roughness = 0.95
	for node in vehicle.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_override = char_mat

	# Launch car upward!
	if vehicle is CharacterBody3D:
		(vehicle as CharacterBody3D).velocity = Vector3(randf_range(-6.0, 6.0), 14.0, randf_range(-6.0, 6.0))
	elif vehicle is RigidBody3D:
		(vehicle as RigidBody3D).apply_central_impulse(Vector3(randf_range(-8.0, 8.0), 18.0, randf_range(-8.0, 8.0)) * (vehicle as RigidBody3D).mass)

	# Fireball + Shockwave VFX
	if is_instance_valid(world):
		var fireball := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.6
		sm.height = 3.2
		fireball.mesh = sm
		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = Color(1.0, 0.45, 0.05, 0.92)
		fmat.emission_enabled = true
		fmat.emission = Color(1.0, 0.35, 0.02)
		fmat.emission_energy_multiplier = 5.0
		fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fireball.material_override = fmat
		world.add_child(fireball)
		fireball.global_position = blast_pos
		var tw := world.create_tween().set_parallel(true)
		tw.tween_property(fireball, "scale", Vector3(6.5, 6.5, 6.5), 0.42).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(fmat, "albedo_color:a", 0.0, 0.45)
		tw.chain().tween_callback(fireball.queue_free)

		# Radial explosion damage to nearby NPCs, players, cars, and destructible buildings!
		var blast_area := Area3D.new()
		var cs := CollisionShape3D.new()
		var ss := SphereShape3D.new()
		ss.radius = 12.0
		cs.shape = ss
		blast_area.add_child(cs)
		world.add_child(blast_area)
		blast_area.global_position = blast_pos
		world.get_tree().create_timer(0.08).timeout.connect(func():
			if is_instance_valid(blast_area):
				for b in blast_area.get_overlapping_bodies():
					if b != vehicle and is_instance_valid(b):
						if b.has_method("take_damage_at"):
							b.take_damage_at(240.0, blast_pos)
						elif b.has_method("take_damage"):
							b.take_damage(240.0)
				blast_area.queue_free()
		)
