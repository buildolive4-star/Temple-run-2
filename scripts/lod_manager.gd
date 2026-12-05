extends Node

@export var lod0_max_distance: float = 18.0
@export var lod1_max_distance: float = 48.0
@export var lod2_max_distance: float = 110.0
@export var cull_distance: float = 220.0

var distance_bias: float = 1.0
var _tracked_groups: Array[Dictionary] = []

func register_asset_lod_group(root_node: Node3D, lod_nodes: Array[Node3D], is_hero: bool = false) -> void:
	_tracked_groups.append({"root": root_node, "lods": lod_nodes, "is_hero": is_hero})

func set_performance_bias(bias: float) -> void:
	distance_bias = clampf(bias, 0.55, 1.25)

func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var cam_pos: Vector3 = camera.global_position
	for entry: Dictionary in _tracked_groups:
		var root: Node3D = entry["root"]
		if not is_instance_valid(root):
			continue
		var dist: float = cam_pos.distance_to(root.global_position)
		var is_hero: bool = bool(entry["is_hero"])
		var effective_bias: float = 1.0 if is_hero else distance_bias
		var lods: Array = entry["lods"]
		var active_idx: int = _pick_lod_index(dist, effective_bias, lods.size())
		root.visible = dist <= (cull_distance * effective_bias) or is_hero
		for i: int in range(lods.size()):
			if is_instance_valid(lods[i]):
				(lods[i] as Node3D).visible = (i == active_idx)

func _pick_lod_index(dist: float, bias: float, count: int) -> int:
	if count <= 1:
		return 0
	if dist <= lod0_max_distance * bias:
		return 0
	elif dist <= lod1_max_distance * bias and count > 1:
		return 1
	elif dist <= lod2_max_distance * bias and count > 2:
		return 2
	return count - 1
