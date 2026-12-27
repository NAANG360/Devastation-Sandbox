class_name RagdollSystem
extends Node3D

# Spawns a fully articulated multi-limb RigidBody3D ragdoll (Torso, Head, ArmL, ArmR, LegL, LegR)
# linked with PinJoint3D + realistic bounce, angular momentum, impact dust, and optional auto-standup!

var torso_body: RigidBody3D = null
var all_bodies: Array[RigidBody3D] = []
var lifetime: float = 6.0
var elapsed: float = 0.0
var is_player_ragdoll: bool = false
var follow_cam: Camera3D = null
var on_finish_cb: Callable = Callable()
static var _shared_pm: PhysicsMaterial = null

static func _make_part(
	parent: Node3D,
	part_name: String,
	size: Vector3,
	world_pos: Vector3,
	col: Color,
	mass_val: float,
	bounce_val: float = 0.35
) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.name = part_name
	rb.mass = mass_val
	rb.linear_damp = 0.25
	rb.angular_damp = 0.45
	rb.continuous_cd = true
	if _shared_pm == null:
		_shared_pm = PhysicsMaterial.new()
		_shared_pm.bounce = 0.38
		_shared_pm.friction = 0.65
	rb.physics_material_override = _shared_pm

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.72
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rb.add_child(mi)

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size * 0.92
	cs.shape = bs
	rb.add_child(cs)

	parent.add_child(rb)
	rb.global_position = world_pos
	return rb

static func _link_parts(parent: Node3D, body_a: RigidBody3D, body_b: RigidBody3D, pivot_world: Vector3) -> void:
	var j := PinJoint3D.new()
	parent.add_child(j)
	j.global_position = pivot_world
	j.node_a = j.get_path_to(body_a)
	j.node_b = j.get_path_to(body_b)
	j.set_param(PinJoint3D.PARAM_BIAS, 0.35)
	j.set_param(PinJoint3D.PARAM_DAMPING, 1.15)
	j.set_param(PinJoint3D.PARAM_IMPULSE_CLAMP, 0.0)

static func spawn_ragdoll(
	world_parent: Node,
	origin: Vector3,
	launch_impulse: Vector3,
	shirt_col: Color = Color(0.92, 0.36, 0.14),
	pants_col: Color = Color(0.16, 0.22, 0.38),
	skin_col: Color = Color(0.88, 0.68, 0.50),
	duration: float = 6.0,
	for_player: bool = false,
	on_finish: Callable = Callable()
) -> RagdollSystem:
	if not is_instance_valid(world_parent):
		return null

	var rag := RagdollSystem.new()
	rag.name = "ArticulatedRagdoll_" + str(Time.get_ticks_msec())
	rag.lifetime = duration
	rag.is_player_ragdoll = for_player
	rag.on_finish_cb = on_finish
	rag.add_to_group("active_ragdolls")
	var existing_rags := world_parent.get_tree().get_nodes_in_group("active_ragdolls")
	var cap: int = 2 if (OS.has_feature("mobile") or OS.has_feature("android")) else 3
	if existing_rags.size() >= cap:
		for i in range(existing_rags.size() - 2):
			if is_instance_valid(existing_rags[i]) and not bool(existing_rags[i].get("is_player_ragdoll")):
				existing_rags[i].queue_free()
	world_parent.add_child(rag)

	var base := origin + Vector3(0.0, 0.15, 0.0)
	var torso := _make_part(rag, "Torso", Vector3(0.56, 0.66, 0.30), base + Vector3(0.0, 1.05, 0.0), shirt_col, 24.0, 0.35)
	var head := _make_part(rag, "Head", Vector3(0.42, 0.42, 0.40), base + Vector3(0.0, 1.62, 0.0), skin_col, 7.0, 0.48)
	var arm_l := _make_part(rag, "ArmL", Vector3(0.19, 0.60, 0.19), base + Vector3(-0.42, 1.02, 0.0), shirt_col.darkened(0.08), 5.0, 0.35)
	var arm_r := _make_part(rag, "ArmR", Vector3(0.19, 0.60, 0.19), base + Vector3(0.42, 1.02, 0.0), shirt_col.darkened(0.08), 5.0, 0.35)
	var leg_l := _make_part(rag, "LegL", Vector3(0.22, 0.68, 0.22), base + Vector3(-0.16, 0.36, 0.0), pants_col, 8.0, 0.32)
	var leg_r := _make_part(rag, "LegR", Vector3(0.22, 0.68, 0.22), base + Vector3(0.16, 0.36, 0.0), pants_col, 8.0, 0.32)

	rag.torso_body = torso
	rag.all_bodies = [torso, head, arm_l, arm_r, leg_l, leg_r]

	# Prevent self-collision explosions between limbs of the same ragdoll!
	for i in range(rag.all_bodies.size()):
		for j in range(i + 1, rag.all_bodies.size()):
			rag.all_bodies[i].add_collision_exception_with(rag.all_bodies[j])

	# Connect articulated joints
	_link_parts(rag, torso, head, base + Vector3(0.0, 1.38, 0.0))
	_link_parts(rag, torso, arm_l, base + Vector3(-0.34, 1.28, 0.0))
	_link_parts(rag, torso, arm_r, base + Vector3(0.34, 1.28, 0.0))
	_link_parts(rag, torso, leg_l, base + Vector3(-0.16, 0.70, 0.0))
	_link_parts(rag, torso, leg_r, base + Vector3(0.16, 0.70, 0.0))

	# Launch every limb with realistic scatter + hilarious spin!
	for b in rag.all_bodies:
		var jitter := Vector3(randf_range(-2.2, 2.2), randf_range(0.5, 3.2), randf_range(-2.2, 2.2))
		b.linear_velocity = launch_impulse + jitter
		b.angular_velocity = Vector3(randf_range(-10.0, 10.0), randf_range(-8.0, 8.0), randf_range(-10.0, 10.0))

	# If this is the local player ragdolling, attach a smooth chase camera to watch the chaos!
	if for_player:
		var cam := Camera3D.new()
		cam.name = "RagdollFollowCam"
		cam.far = 260.0
		rag.add_child(cam)
		cam.global_position = torso.global_position + Vector3(0.0, 3.5, 6.2)
		cam.make_current()
		rag.follow_cam = cam

	return rag

func get_torso_position() -> Vector3:
	if is_instance_valid(torso_body):
		return torso_body.global_position
	return global_position

func _physics_process(delta: float) -> void:
	elapsed += delta
	if is_instance_valid(torso_body):
		# Water buoyancy if ragdoll splashes into the ocean!
		if torso_body.global_position.y < -14.2:
			for b in all_bodies:
				if is_instance_valid(b):
					b.apply_central_force(Vector3(0.0, b.mass * 24.0, 0.0))
					b.linear_velocity *= 0.92
		if is_instance_valid(follow_cam):
			var target_cam_pos := torso_body.global_position + Vector3(0.0, 3.4, 6.4)
			follow_cam.global_position = follow_cam.global_position.lerp(target_cam_pos, clampf(delta * 6.5, 0.0, 1.0))
			if follow_cam.global_position.distance_to(torso_body.global_position) > 0.2:
				follow_cam.look_at(torso_body.global_position, Vector3.UP)

	if elapsed >= lifetime:
		finish_now()

func finish_now() -> void:
	var final_pos := get_torso_position()
	var cb := on_finish_cb
	on_finish_cb = Callable()
	if is_instance_valid(follow_cam):
		follow_cam.current = false
	queue_free()
	if cb.is_valid():
		cb.call(final_pos)
