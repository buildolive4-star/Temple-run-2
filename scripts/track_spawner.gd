extends Node3D

signal obstacle_hit
signal coin_collected

const SEGMENT_LENGTH: float = 18.0
const SEGMENT_COUNT: int = 10
const LANE_WIDTH: float = 2.7

var segments: Array[Node3D] = []
var obstacles: Array[Area3D] = []
var coins: Array[Area3D] = []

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
	_create_physics_floor()
	_build_pool()

func _create_physics_floor() -> void:
	# Continuous physics ground collider so CharacterBody3D stands, jumps, and lands solidly
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(12.0, 1.0, 240.0)
	col.shape = shape
	col.position = Vector3(0.0, -0.5, -80.0)
	floor_body.add_child(col)
	add_child(floor_body)

func _create_materials() -> void:
	mat_stone = StandardMaterial3D.new()
	mat_stone.albedo_color = Color(0.36, 0.33, 0.28)
	mat_stone.roughness = 0.88

	mat_trim = StandardMaterial3D.new()
	mat_trim.albedo_color = Color(0.58, 0.47, 0.31)
	mat_trim.roughness = 0.65

	mat_danger = StandardMaterial3D.new()
	mat_danger.albedo_color = Color(0.78, 0.22, 0.14)
	mat_danger.emission_enabled = true
	mat_danger.emission = Color(0.95, 0.36, 0.08)
	mat_danger.emission_energy_multiplier = 0.55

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
	mat_flame.emission_energy_multiplier = 2.0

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
	for o: Area3D in obstacles:
		if is_instance_valid(o):
			o.queue_free()
	obstacles.clear()
	for c: Area3D in coins:
		if is_instance_valid(c):
			c.queue_free()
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

	if _spawned_index > 4 and _rng.randf() < 0.42:
		var other_lane: int = blocked_lane
		while other_lane == blocked_lane:
			other_lane = _rng.randi_range(-1, 1)
		_spawn_obstacle(other_lane, z_center - 5.0, _rng.randi_range(0, 2))

	var coin_lane: int = _rng.randi_range(-1, 1)
	for step: int in range(4):
		var cz: float = z_center + 4.5 - float(step) * 2.6
		var cy: float = 1.05 if (coin_lane != blocked_lane or kind != 0) else 2.25
		_spawn_coin(coin_lane, cy, cz)

func _spawn_obstacle(lane: int, z_pos: float, kind: int) -> void:
	var area := Area3D.new()
	area.collision_layer = 4
	area.collision_mask = 2
	var x_pos: float = float(lane) * LANE_WIDTH

	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	var col := CollisionShape3D.new()
	var col_shape := BoxShape3D.new()

	match kind:
		0:
			# Low fiery hurdle (height 0.9m) -> Jump cleanly over
			box.size = Vector3(2.15, 0.90, 0.65)
			col_shape.size = Vector3(1.85, 0.82, 0.55)
			area.position = Vector3(x_pos, 0.45, z_pos)
			mesh_inst.material_override = mat_danger
		1:
			# High temple arch beam (bottom at 1.15m) -> Slide cleanly underneath
			box.size = Vector3(2.45, 1.35, 0.80)
			col_shape.size = Vector3(2.10, 1.20, 0.65)
			area.position = Vector3(x_pos, 1.85, z_pos)
			mesh_inst.material_override = mat_trim
		_:
			# Tall ancient monolith -> Dodge left or right
			box.size = Vector3(2.05, 2.9, 1.05)
			col_shape.size = Vector3(1.80, 2.7, 0.90)
			area.position = Vector3(x_pos, 1.45, z_pos)
			mesh_inst.material_override = mat_danger

	mesh_inst.mesh = box
	col.shape = col_shape
	area.add_child(mesh_inst)
	area.add_child(col)
	area.body_entered.connect(func(_body: Node3D) -> void: obstacle_hit.emit())
	add_child(area)
	obstacles.append(area)

func _spawn_coin(lane: int, y_pos: float, z_pos: float) -> void:
	var area := Area3D.new()
	area.collision_layer = 8
	area.collision_mask = 2
	area.position = Vector3(float(lane) * LANE_WIDTH, y_pos, z_pos)

	var coin := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.42
	cyl.bottom_radius = 0.42
	cyl.height = 0.14
	coin.mesh = cyl
	coin.rotation_degrees.x = 90.0
	coin.material_override = mat_gold

	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.68
	col.shape = sphere

	area.add_child(coin)
	area.add_child(col)
	area.body_entered.connect(func(_body: Node3D) -> void:
		if is_instance_valid(area) and area.monitoring:
			area.set_deferred("monitoring", false)
			coin_collected.emit()
			area.queue_free()
	)
	add_child(area)
	coins.append(area)

func advance_track(delta: float, speed: float) -> void:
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

	var keep_obs: Array[Area3D] = []
	for o: Area3D in obstacles:
		if not is_instance_valid(o):
			continue
		o.position.z += dz
		if o.position.z > 10.0:
			o.queue_free()
			continue
		keep_obs.append(o)
	obstacles = keep_obs

	var keep_coins: Array[Area3D] = []
	for c: Area3D in coins:
		if not is_instance_valid(c):
			continue
		c.position.z += dz
		c.rotate_y(delta * 4.5)
		if c.position.z > 10.0:
			c.queue_free()
			continue
		keep_coins.append(c)
	coins = keep_coins
