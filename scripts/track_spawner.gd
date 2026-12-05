extends Node3D

const SEGMENT_LENGTH: float = 18.0
const SEGMENT_COUNT: int = 10
const LANE_WIDTH: float = 2.7

var segments: Array[Node3D] = []
var obstacles: Array[Dictionary] = []
var coins: Array[Dictionary] = []

var mat_stone: StandardMaterial3D
var mat_trim: StandardMaterial3D
var mat_danger: StandardMaterial3D
var mat_gold: StandardMaterial3D
var mat_flame: StandardMaterial3D

var _rng := RandomNumberGenerator.new()
var _spawned_index: int = 0

func _ready() -> void:
	_rng.randomize()
	_create_materials()
	_build_pool()

func _create_materials() -> void:
	mat_stone = StandardMaterial3D.new()
	mat_stone.albedo_color = Color(0.36, 0.33, 0.28)
	mat_stone.roughness = 0.88

	mat_trim = StandardMaterial3D.new()
	mat_trim.albedo_color = Color(0.55, 0.45, 0.30)
	mat_trim.roughness = 0.65

	mat_danger = StandardMaterial3D.new()
	mat_danger.albedo_color = Color(0.72, 0.22, 0.14)
	mat_danger.emission_enabled = true
	mat_danger.emission = Color(0.95, 0.36, 0.08)
	mat_danger.emission_energy_multiplier = 0.65

	mat_gold = StandardMaterial3D.new()
	mat_gold.albedo_color = Color(1.0, 0.80, 0.15)
	mat_gold.metallic = 0.85
	mat_gold.roughness = 0.2
	mat_gold.emission_enabled = true
	mat_gold.emission = Color(0.95, 0.68, 0.1)
	mat_gold.emission_energy_multiplier = 0.45

	mat_flame = StandardMaterial3D.new()
	mat_flame.albedo_color = Color(1.0, 0.62, 0.12)
	mat_flame.emission_enabled = true
	mat_flame.emission = Color(1.0, 0.55, 0.05)
	mat_flame.emission_energy_multiplier = 2.2

func _build_pool() -> void:
	for i: int in range(SEGMENT_COUNT):
		var seg: Node3D = _create_temple_segment()
		add_child(seg)
		segments.append(seg)

func _create_temple_segment() -> Node3D:
	var root := Node3D.new()

	var road := MeshInstance3D.new()
	var road_box := BoxMesh.new()
	road_box.size = Vector3(9.4, 0.8, SEGMENT_LENGTH)
	road.mesh = road_box
	road.position = Vector3(0.0, -0.4, 0.0)
	road.material_override = mat_stone
	root.add_child(road)

	for side: float in [-1.0, 1.0]:
		var curb := MeshInstance3D.new()
		var curb_box := BoxMesh.new()
		curb_box.size = Vector3(0.75, 1.2, SEGMENT_LENGTH)
		curb.mesh = curb_box
		curb.position = Vector3(side * 5.0, 0.2, 0.0)
		curb.material_override = mat_trim
		root.add_child(curb)

		var pillar := MeshInstance3D.new()
		var p_box := BoxMesh.new()
		p_box.size = Vector3(1.1, 4.6, 1.1)
		pillar.mesh = p_box
		pillar.position = Vector3(side * 5.2, 2.2, 0.0)
		pillar.material_override = mat_trim
		root.add_child(pillar)

		var brazier := MeshInstance3D.new()
		var b_sphere := SphereMesh.new()
		b_sphere.radius = 0.36
		brazier.mesh = b_sphere
		brazier.position = Vector3(side * 5.2, 4.75, 0.0)
		brazier.material_override = mat_flame
		root.add_child(brazier)

	for div_x: float in [-1.35, 1.35]:
		var strip := MeshInstance3D.new()
		var s_box := BoxMesh.new()
		s_box.size = Vector3(0.08, 0.02, SEGMENT_LENGTH - 1.5)
		strip.mesh = s_box
		strip.position = Vector3(div_x, 0.01, 0.0)
		strip.material_override = mat_trim
		root.add_child(strip)

	return root

func reset_track() -> void:
	for o: Dictionary in obstacles:
		var node: Node3D = o["node"]
		if is_instance_valid(node):
			node.queue_free()
	obstacles.clear()
	for c: Dictionary in coins:
		var cnode: Node3D = c["node"]
		if is_instance_valid(cnode):
			cnode.queue_free()
	coins.clear()
	_spawned_index = 0
	for i: int in range(segments.size()):
		var z_pos: float = -float(i) * SEGMENT_LENGTH
		segments[i].position = Vector3(0.0, 0.0, z_pos)
		if i >= 2:
			_populate_segment(z_pos)

func _populate_segment(z_center: float) -> void:
	_spawned_index += 1
	var blocked_lane: int = _rng.randi_range(-1, 1)
	var kind: int = _rng.randi_range(0, 2)
	_spawn_obstacle(blocked_lane, z_center, kind)

	if _spawned_index > 4 and _rng.randf() < 0.45:
		var other_lane: int = blocked_lane
		while other_lane == blocked_lane:
			other_lane = _rng.randi_range(-1, 1)
		_spawn_obstacle(other_lane, z_center - 4.5, _rng.randi_range(0, 2))

	var coin_lane: int = _rng.randi_range(-1, 1)
	for step: int in range(4):
		var cz: float = z_center + 4.5 - float(step) * 2.6
		var cy: float = 1.05 if (coin_lane != blocked_lane or kind != 0) else 2.2
		_spawn_coin(coin_lane, cy, cz)

func _spawn_obstacle(lane: int, z_pos: float, kind: int) -> void:
	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	var x_pos: float = float(lane) * LANE_WIDTH
	match kind:
		0:
			box.size = Vector3(2.2, 1.0, 0.7)
			mesh_inst.position = Vector3(x_pos, 0.5, z_pos)
			mesh_inst.material_override = mat_danger
		1:
			box.size = Vector3(2.4, 1.35, 0.85)
			mesh_inst.position = Vector3(x_pos, 2.05, z_pos)
			mesh_inst.material_override = mat_trim
		_:
			box.size = Vector3(2.1, 2.9, 1.1)
			mesh_inst.position = Vector3(x_pos, 1.45, z_pos)
			mesh_inst.material_override = mat_danger
	mesh_inst.mesh = box
	add_child(mesh_inst)
	obstacles.append({"node": mesh_inst, "lane": lane, "kind": kind})

func _spawn_coin(lane: int, y_pos: float, z_pos: float) -> void:
	var coin := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.42
	cyl.bottom_radius = 0.42
	cyl.height = 0.14
	coin.mesh = cyl
	coin.rotation_degrees.x = 90.0
	coin.position = Vector3(float(lane) * LANE_WIDTH, y_pos, z_pos)
	coin.material_override = mat_gold
	add_child(coin)
	coins.append({"node": coin, "collected": false})

func advance_and_check(delta: float, speed: float, player_pos: Vector3, is_sliding: bool, player_y: float) -> Dictionary:
	var dz: float = speed * delta
	var min_z: float = 0.0
	for seg: Node3D in segments:
		seg.position.z += dz
		if seg.position.z < min_z:
			min_z = seg.position.z

	for seg: Node3D in segments:
		if seg.position.z > SEGMENT_LENGTH:
			var new_z: float = min_z - SEGMENT_LENGTH
			seg.position.z = new_z
			min_z = new_z
			_populate_segment(new_z)

	var hit: bool = false
	var keep_obs: Array[Dictionary] = []
	for o: Dictionary in obstacles:
		var n: Node3D = o["node"]
		if not is_instance_valid(n):
			continue
		n.position.z += dz
		if n.position.z > 10.0:
			n.queue_free()
			continue
		if absf(n.position.z - player_pos.z) < 0.78 and absf(n.position.x - player_pos.x) < 1.05:
			var kind: int = int(o["kind"])
			if kind == 0 and player_y < 0.88:
				hit = true
			elif kind == 1 and not is_sliding:
				hit = true
			elif kind == 2:
				hit = true
		keep_obs.append(o)
	obstacles = keep_obs

	var gained: int = 0
	var keep_coins: Array[Dictionary] = []
	for c: Dictionary in coins:
		var cn: Node3D = c["node"]
		if not is_instance_valid(cn):
			continue
		cn.position.z += dz
		cn.rotate_y(delta * 4.5)
		if cn.position.z > 10.0:
			cn.queue_free()
			continue
		if not bool(c["collected"]) and cn.position.distance_to(player_pos + Vector3(0.0, 1.0, 0.0)) < 1.35:
			c["collected"] = true
			gained += 1
			cn.queue_free()
			continue
		keep_coins.append(c)
	coins = keep_coins

	return {"hit": hit, "coins": gained}
