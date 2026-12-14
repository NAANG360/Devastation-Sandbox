class_name WheelRotator
extends Node

@export var model_faces_backwards: bool = false
@export var max_steer_angle_rad: float = 0.45
@export var steer_smooth_speed: float = 10.0

const TIRE_KEYWORDS := ["tire", "wheel", "tyre", "rim"]
const FRONT_KEYWORDS := ["fl", "fr", "front", "f_l", "f_r", "lf", "rf"]
const REAR_KEYWORDS := ["bl", "br", "rl", "rr", "rear", "back", "b_l", "b_r"]

class WheelRig:
	var steer_pivot: Node3D
	var spin_pivot: Node3D
	var radius: float = 0.35
	var is_front: bool = false
	var spin_sign: float = 1.0

var car: Node3D = null
var wheels: Array[WheelRig] = []
var prev_global_pos: Vector3 = Vector3.ZERO
var current_steer_rad: float = 0.0
var initialized: bool = false

func _ready():
	car = get_parent() as Node3D
	if not is_instance_valid(car):
		set_process(false)
		return
	if "model_faces_backwards" in car:
		model_faces_backwards = bool(car.get("model_faces_backwards"))
	prev_global_pos = car.global_position
	call_deferred("_discover_and_rig_wheels")

func _discover_and_rig_wheels():
	if not is_instance_valid(car) or not car.is_inside_tree():
		return
	wheels.clear()

	# Skip rigging if this VehicleBody3D already has VehicleWheel3D nodes handling rotation
	var existing_vwheels := car.find_children("*", "VehicleWheel3D", true, false)
	if existing_vwheels.size() >= 2:
		initialized = true
		set_process(false)
		return

	var candidates: Array[Node3D] = []
	_collect_tire_nodes(car, candidates)
	if candidates.is_empty():
		set_process(false)
		return

	var forward_sign := 1.0 if model_faces_backwards else -1.0
	var local_z_list: Array[float] = []
	var centers_local: Array[Vector3] = []
	var radii: Array[float] = []

	for node in candidates:
		var bounds := _compute_car_local_aabb(node)
		var center := bounds.get_center()
		centers_local.append(center)
		local_z_list.append(center.z)
		var r := maxf(maxf(bounds.size.y, bounds.size.z) * 0.5, 0.22)
		radii.append(r)

	var avg_z := 0.0
	for z in local_z_list:
		avg_z += z
	avg_z /= maxf(float(local_z_list.size()), 1.0)

	for i in range(candidates.size()):
		var tire_node := candidates[i]
		if not is_instance_valid(tire_node) or not tire_node.get_parent():
			continue

		var local_center := centers_local[i]
		var world_center := car.to_global(local_center)
		var original_global_xform := tire_node.global_transform
		var original_parent := tire_node.get_parent()

		# Build centered SteerPivot -> SpinPivot so tires spin around their true axle center
		var steer_pivot := Node3D.new()
		steer_pivot.name = "WheelSteerPivot_" + str(i)
		var spin_pivot := Node3D.new()
		spin_pivot.name = "WheelSpinPivot_" + str(i)

		car.add_child(steer_pivot)
		steer_pivot.global_transform = Transform3D(car.global_transform.basis.orthonormalized(), world_center)
		steer_pivot.add_child(spin_pivot)
		spin_pivot.transform = Transform3D.IDENTITY

		original_parent.remove_child(tire_node)
		spin_pivot.add_child(tire_node)
		tire_node.global_transform = original_global_xform

		var rig := WheelRig.new()
		rig.steer_pivot = steer_pivot
		rig.spin_pivot = spin_pivot
		rig.radius = radii[i]
		rig.is_front = _detect_is_front(tire_node.name.to_lower(), local_center.z, avg_z, forward_sign)
		rig.spin_sign = 1.0 if model_faces_backwards else -1.0
		wheels.append(rig)

	prev_global_pos = car.global_position
	initialized = true

func _collect_tire_nodes(node: Node, out: Array[Node3D]):
	for child in node.get_children():
		if child == self or child.name.begins_with("WheelSteerPivot_"):
			continue
		var lname := child.name.to_lower()
		var is_tire := false
		for k in TIRE_KEYWORDS:
			if k in lname:
				is_tire = true
				break
		if is_tire and child is Node3D and _has_mesh_descendant(child):
			out.append(child)
			# Don't descend into a matched tire container so we don't split rim & rubber
			continue
		if child.get_child_count() > 0:
			_collect_tire_nodes(child, out)

func _has_mesh_descendant(node: Node) -> bool:
	if node is MeshInstance3D and node.mesh != null:
		return true
	for c in node.get_children():
		if _has_mesh_descendant(c):
			return true
	return false

func _compute_car_local_aabb(node: Node3D) -> AABB:
	var inv_car := car.global_transform.affine_inverse()
	var meshes: Array[MeshInstance3D] = []
	if node is MeshInstance3D and node.mesh != null:
		meshes.append(node)
	for c in node.find_children("*", "MeshInstance3D", true, false):
		if c is MeshInstance3D and c.mesh != null:
			meshes.append(c)

	var has_box := false
	var total := AABB()
	for m in meshes:
		var local_to_car := inv_car * m.global_transform
		var aabb := m.mesh.get_aabb()
		for corner_idx in range(8):
			var pt := local_to_car * aabb.get_endpoint(corner_idx)
			if not has_box:
				total = AABB(pt, Vector3.ZERO)
				has_box = true
			else:
				total = total.expand(pt)
	if not has_box:
		return AABB(car.to_local(node.global_position), Vector3(0.6, 0.6, 0.6))
	return total

func _detect_is_front(lname: String, local_z: float, avg_z: float, forward_sign: float) -> bool:
	for k in FRONT_KEYWORDS:
		if k in lname:
			return true
	for k in REAR_KEYWORDS:
		if k in lname:
			return false
	# Fallback: compare local Z to car's forward axis
	return (local_z - avg_z) * forward_sign > 0.0

func _process(delta: float):
	if not initialized or not is_instance_valid(car) or wheels.is_empty():
		return

	var forward := car.global_transform.basis.z.normalized()
	if not model_faces_backwards:
		forward = -forward

	var displacement := car.global_position - prev_global_pos
	prev_global_pos = car.global_position
	if displacement.length_squared() < 0.000004:
		return
	var signed_dist := displacement.dot(forward)

	# Determine current steering target from parent car properties
	var target_steer := 0.0
	if "current_steering" in car:
		target_steer = clampf(float(car.get("current_steering")) * 0.45, -max_steer_angle_rad, max_steer_angle_rad)
	elif "steering" in car:
		target_steer = clampf(float(car.get("steering")), -max_steer_angle_rad, max_steer_angle_rad)
	elif "ai_steer_angle" in car:
		target_steer = clampf(float(car.get("ai_steer_angle")), -max_steer_angle_rad, max_steer_angle_rad)

	current_steer_rad = lerpf(current_steer_rad, target_steer, clampf(steer_smooth_speed * delta, 0.0, 1.0))

	for rig in wheels:
		if not is_instance_valid(rig.spin_pivot):
			continue
		if absf(signed_dist) > 0.0005:
			var delta_angle := (signed_dist / rig.radius) * rig.spin_sign
			rig.spin_pivot.rotate_x(delta_angle)
		if rig.is_front and is_instance_valid(rig.steer_pivot):
			rig.steer_pivot.rotation.y = current_steer_rad
