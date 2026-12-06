extends Node3D

signal obstacle_hit
signal coin_collected

const SEGMENT_LENGTH: float = 18.0
const SEGMENT_COUNT: int = 9
const LANE_WIDTH: float = 2.7

const GATE_COUNT: int = 2
const GATE_SPACING: float = 90.0
const GATE_TARGET_WIDTH: float = 20.5

const TREE_POOL_COUNT: int = 26
const TREE_BASE_HEIGHT: float = 10.5
const TREE_CULL_FAR_Z: float = -138.0
const TREE_CULL_NEAR_Z: float = 12.0

const GATE_CANDIDATES: Array[String] = [
	"res://Tripo Demo Model.glb",
	"res://processed/models/tripo_demo_model.glb",
	"res://Asset/Tripo Demo Model.glb",
	"res://incoming/models/Tripo Demo Model.glb"
]

const TREE_CANDIDATES: Array[String] = [
	"res://ancient tree 3d model-reduced (1)-reduced.glb",
	"res://processed/models/ancient_tree.glb",
	"res://Asset/ancient tree 3d model-reduced (1)-reduced.glb",
	"res://incoming/models/ancient tree 3d model-reduced (1)-reduced.glb"
]

const SEARCH_FOLDERS: Array[String] = [
	"res://",
	"res://processed/models",
	"res://Asset",
	"res://incoming/models"
]

var segments: Array[Node3D] = []
var obstacles: Array[Area3D] = []
var coins: Array[Area3D] = []
var gates: Array[Node3D] = []

# GPU-instanced forest (1 draw call per mesh surface -> 26 full-quality trees at 60 FPS)
var _tree_mm_layers: Array[Dictionary] = []
var _tree_slots: Array[Dictionary] = []

# Shared procedural PBR materials
var mat_stone_floor: StandardMaterial3D
var mat_carved_trim: StandardMaterial3D
var mat_dark_stone: StandardMaterial3D
var mat_moss_stone: StandardMaterial3D
var mat_jungle_bank: StandardMaterial3D
var mat_gold_inlay: StandardMaterial3D
var mat_danger: StandardMaterial3D
var mat_ember: StandardMaterial3D
var mat_wood_beam: StandardMaterial3D
var mat_gold_coin: StandardMaterial3D
var mat_flame: StandardMaterial3D

# Shared reusable meshes & shapes (zero runtime allocation / GC spikes)
var mesh_road: BoxMesh
var mesh_curb_base: BoxMesh
var mesh_curb_cap: BoxMesh
var mesh_jungle_bank: BoxMesh
var mesh_lane_strip: BoxMesh
var mesh_center_medallion: BoxMesh
var mesh_pillar_base: BoxMesh
var mesh_pillar_shaft: BoxMesh
var mesh_pillar_cap: BoxMesh
var mesh_brazier_bowl: CylinderMesh
var mesh_flame_orb: SphereMesh

var mesh_hurdle_body: BoxMesh
var mesh_hurdle_glow: BoxMesh
var mesh_hurdle_cap: BoxMesh
var mesh_arch_beam: BoxMesh
var mesh_arch_post: BoxMesh
var mesh_arch_trim: BoxMesh
var mesh_monolith_body: BoxMesh
var mesh_monolith_core: BoxMesh
var mesh_monolith_cap: BoxMesh
var mesh_coin: CylinderMesh

var shape_hurdle: BoxShape3D
var shape_arch: BoxShape3D
var shape_monolith: BoxShape3D
var shape_coin: SphereShape3D

var _rng := RandomNumberGenerator.new()
var _spawned_index: int = 0
var _env_models_loaded: bool = false

func _ready() -> void:
	_rng.randomize()
	_create_materials()
	_create_shared_meshes()
	_create_physics_floor()
	_build_track_pool()
	_init_tree_slots()
	call_deferred("_load_environment_models")

func _create_physics_floor() -> void:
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

func _hash2(x: int, y: int) -> float:
	var n: int = (x * 374761393 + y * 668265263) ^ 1274126177
	n = (n ^ (n >> 13)) * 1274126177
	return float(n & 0x7FFF) / 32767.0

func _generate_temple_stone_textures() -> Array[ImageTexture]:
	var sz: int = 256
	var albedo_img: Image = Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
	var normal_img: Image = Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
	var heights := PackedFloat32Array()
	heights.resize(sz * sz)

	var rows: int = 6
	var cols: int = 4
	var row_h: float = float(sz) / float(rows)
	var col_w: float = float(sz) / float(cols)

	for y: int in range(sz):
		var row_idx: int = int(floor(float(y) / row_h))
		var row_local_y: float = float(y) - float(row_idx) * row_h
		var row_offset: float = (col_w * 0.5) if (row_idx % 2 == 1) else 0.0

		for x: int in range(sz):
			var shifted_x: float = fposmod(float(x) + row_offset, float(sz))
			var col_idx: int = int(floor(shifted_x / col_w))
			var col_local_x: float = shifted_x - float(col_idx) * col_w

			# Distance to nearest mortar groove
			var dy_edge: float = minf(row_local_y, row_h - row_local_y)
			var dx_edge: float = minf(col_local_x, col_w - col_local_x)
			var edge_d: float = minf(dx_edge, dy_edge)

			# Per-tile warm sandstone tone variation + micro grain
			var tile_var: float = _hash2(col_idx + 11, row_idx + 23)
			var grain_fine: float = _hash2(x, y)
			var grain_med: float = _hash2(x >> 2, y >> 2)
			var grain_coarse: float = _hash2(x >> 4, y >> 4)

			# Subtle diagonal crack on occasional flagstones
			var crack_v: float = absf((col_local_x - row_local_y * 1.15) - (tile_var * 28.0 - 14.0))
			var has_crack: bool = tile_var > 0.68 and crack_v < 1.35

			var h_val: float = 0.72 + (tile_var - 0.5) * 0.10 + (grain_med - 0.5) * 0.09 + (grain_fine - 0.5) * 0.04
			var r: float = 0.48 + (tile_var - 0.5) * 0.12 + (grain_med - 0.5) * 0.06
			var g: float = 0.42 + (tile_var - 0.5) * 0.10 + (grain_med - 0.5) * 0.05
			var b: float = 0.33 + (tile_var - 0.5) * 0.08 + (grain_med - 0.5) * 0.04

			# Edge bevel highlight & recessed mortar groove
			if edge_d < 3.0:
				var groove_t: float = edge_d / 3.0
				h_val = lerpf(0.15, h_val, groove_t)
				# Subtle moss creeping inside mortar crevices
				var moss_chance: float = clampf((grain_coarse - 0.42) * 2.2, 0.0, 1.0)
				var mortar_r: float = lerpf(0.17, 0.21, moss_chance)
				var mortar_g: float = lerpf(0.15, 0.34, moss_chance)
				var mortar_b: float = lerpf(0.12, 0.14, moss_chance)
				r = lerpf(mortar_r, r, groove_t)
				g = lerpf(mortar_g, g, groove_t)
				b = lerpf(mortar_b, b, groove_t)
			elif edge_d < 6.0:
				# Crisp sun-worn stone bevel rim
				var bevel_boost: float = (1.0 - (edge_d - 3.0) / 3.0) * 0.07
				r += bevel_boost
				g += bevel_boost * 0.92
				b += bevel_boost * 0.78
				h_val += 0.05

			if has_crack:
				h_val -= 0.22
				r *= 0.62
				g *= 0.62
				b *= 0.60

			# Outer moss patches along the left/right edges of the temple deck
			var u_norm: float = float(x) / float(sz)
			var edge_moss_zone: float = maxf(0.0, (0.14 - minf(u_norm, 1.0 - u_norm)) / 0.14)
			var moss_amt: float = clampf(edge_moss_zone * (0.45 + grain_coarse * 0.85), 0.0, 0.75)
			if moss_amt > 0.05:
				r = lerpf(r, 0.20 + grain_med * 0.06, moss_amt)
				g = lerpf(g, 0.36 + grain_med * 0.10, moss_amt)
				b = lerpf(b, 0.14 + grain_med * 0.04, moss_amt)

			heights[y * sz + x] = clampf(h_val, 0.0, 1.0)
			albedo_img.set_pixel(x, y, Color(clampf(r, 0.0, 1.0), clampf(g, 0.0, 1.0), clampf(b, 0.0, 1.0), 1.0))

	# Convert height buffer into tangent-space normal map for 3D stone relief
	var strength: float = 3.2
	for y: int in range(sz):
		var ym: int = (y - 1 + sz) % sz
		var yp: int = (y + 1) % sz
		for x: int in range(sz):
			var xm: int = (x - 1 + sz) % sz
			var xp: int = (x + 1) % sz
			var dx: float = (heights[y * sz + xp] - heights[y * sz + xm]) * strength
			var dy: float = (heights[yp * sz + x] - heights[ym * sz + x]) * strength
			var n := Vector3(-dx, -dy, 1.0).normalized()
			normal_img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, 1.0))

	albedo_img.generate_mipmaps()
	normal_img.generate_mipmaps()
	return [
		ImageTexture.create_from_image(albedo_img),
		ImageTexture.create_from_image(normal_img)
	]

func _generate_carved_trim_texture() -> ImageTexture:
	var sz: int = 128
	var img: Image = Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
	for y: int in range(sz):
		for x: int in range(sz):
			var grain: float = _hash2(x >> 1, y >> 1)
			var block_line: bool = (y % 32 < 3) or ((x + (y / 32) * 32) % 64 < 3)
			var gold_band: bool = (y >= 12 and y <= 18) or (y >= 110 and y <= 116)
			var r: float = 0.54 + (grain - 0.5) * 0.10
			var g: float = 0.44 + (grain - 0.5) * 0.08
			var b: float = 0.30 + (grain - 0.5) * 0.06
			if gold_band and ((x / 8) % 2 == 0):
				r = 0.78
				g = 0.60
				b = 0.24
			elif block_line:
				r *= 0.48
				g *= 0.48
				b *= 0.46
			img.set_pixel(x, y, Color(clampf(r, 0.0, 1.0), clampf(g, 0.0, 1.0), clampf(b, 0.0, 1.0), 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _generate_jungle_ground_texture() -> ImageTexture:
	var sz: int = 128
	var img: Image = Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
	for y: int in range(sz):
		for x: int in range(sz):
			var g1: float = _hash2(x >> 3, y >> 3)
			var g2: float = _hash2(x >> 1, y >> 1)
			var g3: float = _hash2(x, y)
			var patch: float = g1 * 0.6 + g2 * 0.3 + g3 * 0.1
			# Lush deep forest moss mixed with rich jungle soil
			var r: float = lerpf(0.14, 0.26, patch)
			var g: float = lerpf(0.24, 0.39, patch)
			var b: float = lerpf(0.10, 0.14, patch)
			if g1 > 0.78 and g2 > 0.55:
				# Rich dark earth / fallen leaf cluster
				r = 0.28 + g3 * 0.08
				g = 0.21 + g3 * 0.06
				b = 0.12 + g3 * 0.04
			img.set_pixel(x, y, Color(r, g, b, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _create_materials() -> void:
	var stone_textures: Array[ImageTexture] = _generate_temple_stone_textures()
	var trim_tex: ImageTexture = _generate_carved_trim_texture()
	var jungle_tex: ImageTexture = _generate_jungle_ground_texture()

	mat_stone_floor = StandardMaterial3D.new()
	mat_stone_floor.albedo_texture = stone_textures[0]
	mat_stone_floor.normal_enabled = true
	mat_stone_floor.normal_texture = stone_textures[1]
	mat_stone_floor.normal_scale = 0.85
	mat_stone_floor.roughness = 0.84
	mat_stone_floor.uv1_scale = Vector3(1.5, 3.0, 1.0)
	mat_stone_floor.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	mat_carved_trim = StandardMaterial3D.new()
	mat_carved_trim.albedo_texture = trim_tex
	mat_carved_trim.roughness = 0.68
	mat_carved_trim.uv1_scale = Vector3(1.0, 2.0, 1.0)
	mat_carved_trim.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	mat_dark_stone = StandardMaterial3D.new()
	mat_dark_stone.albedo_color = Color(0.24, 0.22, 0.19)
	mat_dark_stone.roughness = 0.92

	mat_moss_stone = StandardMaterial3D.new()
	mat_moss_stone.albedo_color = Color(0.26, 0.34, 0.20)
	mat_moss_stone.roughness = 0.90

	mat_jungle_bank = StandardMaterial3D.new()
	mat_jungle_bank.albedo_texture = jungle_tex
	mat_jungle_bank.roughness = 0.95
	mat_jungle_bank.uv1_scale = Vector3(5.0, 4.0, 1.0)
	mat_jungle_bank.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	mat_gold_inlay = StandardMaterial3D.new()
	mat_gold_inlay.albedo_color = Color(0.76, 0.59, 0.25)
	mat_gold_inlay.metallic = 0.55
	mat_gold_inlay.roughness = 0.38

	mat_wood_beam = StandardMaterial3D.new()
	mat_wood_beam.albedo_color = Color(0.38, 0.24, 0.14)
	mat_wood_beam.roughness = 0.85

	mat_danger = StandardMaterial3D.new()
	mat_danger.albedo_color = Color(0.42, 0.19, 0.14)
	mat_danger.roughness = 0.72

	mat_ember = StandardMaterial3D.new()
	mat_ember.albedo_color = Color(1.0, 0.42, 0.08)
	mat_ember.emission_enabled = true
	mat_ember.emission = Color(1.0, 0.38, 0.06)
	mat_ember.emission_energy_multiplier = 1.65

	mat_gold_coin = StandardMaterial3D.new()
	mat_gold_coin.albedo_color = Color(1.0, 0.82, 0.18)
	mat_gold_coin.metallic = 0.85
	mat_gold_coin.roughness = 0.22
	mat_gold_coin.emission_enabled = true
	mat_gold_coin.emission = Color(0.95, 0.68, 0.10)
	mat_gold_coin.emission_energy_multiplier = 0.55

	mat_flame = StandardMaterial3D.new()
	mat_flame.albedo_color = Color(1.0, 0.68, 0.16)
	mat_flame.emission_enabled = true
	mat_flame.emission = Color(1.0, 0.52, 0.05)
	mat_flame.emission_energy_multiplier = 2.2

func _create_shared_meshes() -> void:
	mesh_road = BoxMesh.new()
	mesh_road.size = Vector3(9.6, 0.8, SEGMENT_LENGTH)

	mesh_curb_base = BoxMesh.new()
	mesh_curb_base.size = Vector3(1.15, 1.35, SEGMENT_LENGTH)

	mesh_curb_cap = BoxMesh.new()
	mesh_curb_cap.size = Vector3(0.72, 0.34, SEGMENT_LENGTH)

	mesh_jungle_bank = BoxMesh.new()
	mesh_jungle_bank.size = Vector3(26.0, 1.2, SEGMENT_LENGTH + 0.2)

	mesh_lane_strip = BoxMesh.new()
	mesh_lane_strip.size = Vector3(0.14, 0.025, SEGMENT_LENGTH - 0.8)

	mesh_center_medallion = BoxMesh.new()
	mesh_center_medallion.size = Vector3(0.65, 0.028, 0.65)

	mesh_pillar_base = BoxMesh.new()
	mesh_pillar_base.size = Vector3(1.45, 0.75, 1.45)

	mesh_pillar_shaft = BoxMesh.new()
	mesh_pillar_shaft.size = Vector3(0.95, 3.85, 0.95)

	mesh_pillar_cap = BoxMesh.new()
	mesh_pillar_cap.size = Vector3(1.38, 0.42, 1.38)

	mesh_brazier_bowl = CylinderMesh.new()
	mesh_brazier_bowl.top_radius = 0.52
	mesh_brazier_bowl.bottom_radius = 0.28
	mesh_brazier_bowl.height = 0.38
	mesh_brazier_bowl.radial_segments = 10
	mesh_brazier_bowl.rings = 1

	mesh_flame_orb = SphereMesh.new()
	mesh_flame_orb.radius = 0.34
	mesh_flame_orb.height = 0.74
	mesh_flame_orb.radial_segments = 10
	mesh_flame_orb.rings = 6

	# Obstacle meshes (shared across all spawned obstacles)
	mesh_hurdle_body = BoxMesh.new()
	mesh_hurdle_body.size = Vector3(2.15, 0.72, 0.58)

	mesh_hurdle_glow = BoxMesh.new()
	mesh_hurdle_glow.size = Vector3(2.22, 0.20, 0.64)

	mesh_hurdle_cap = BoxMesh.new()
	mesh_hurdle_cap.size = Vector3(0.32, 0.92, 0.68)

	mesh_arch_beam = BoxMesh.new()
	mesh_arch_beam.size = Vector3(2.48, 1.05, 0.76)

	mesh_arch_post = BoxMesh.new()
	mesh_arch_post.size = Vector3(0.28, 2.55, 0.48)

	mesh_arch_trim = BoxMesh.new()
	mesh_arch_trim.size = Vector3(2.54, 0.22, 0.82)

	mesh_monolith_body = BoxMesh.new()
	mesh_monolith_body.size = Vector3(1.85, 2.85, 1.02)

	mesh_monolith_core = BoxMesh.new()
	mesh_monolith_core.size = Vector3(0.44, 2.35, 1.08)

	mesh_monolith_cap = BoxMesh.new()
	mesh_monolith_cap.size = Vector3(2.15, 0.36, 1.24)

	mesh_coin = CylinderMesh.new()
	mesh_coin.top_radius = 0.42
	mesh_coin.bottom_radius = 0.42
	mesh_coin.height = 0.14
	mesh_coin.radial_segments = 16
	mesh_coin.rings = 1

	shape_hurdle = BoxShape3D.new()
	shape_hurdle.size = Vector3(1.85, 0.82, 0.55)

	shape_arch = BoxShape3D.new()
	shape_arch.size = Vector3(2.10, 1.15, 0.65)

	shape_monolith = BoxShape3D.new()
	shape_monolith.size = Vector3(1.75, 2.70, 0.90)

	shape_coin = SphereShape3D.new()
	shape_coin.radius = 0.68

func _make_mesh(mesh_res: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh_res
	mi.material_override = mat
	mi.position = pos
	if rot_deg != Vector3.ZERO:
		mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _build_track_pool() -> void:
	for i: int in range(SEGMENT_COUNT):
		var seg: Node3D = _create_temple_segment(i)
		add_child(seg)
		segments.append(seg)

func _create_temple_segment(seg_index: int) -> Node3D:
	var root := Node3D.new()

	# Textured ancient carved sandstone flagstone deck
	root.add_child(_make_mesh(mesh_road, mat_stone_floor, Vector3(0.0, -0.4, 0.0)))

	# Stepped carved stone curbs + lush jungle earth banks extending smoothly on both sides
	for side: float in [-1.0, 1.0]:
		root.add_child(_make_mesh(mesh_curb_base, mat_carved_trim, Vector3(side * 5.32, 0.14, 0.0)))
		root.add_child(_make_mesh(mesh_curb_cap, mat_moss_stone, Vector3(side * 5.20, 0.94, 0.0)))

		# Wide mossy jungle terrain flanking the raised temple causeway
		root.add_child(_make_mesh(
			mesh_jungle_bank,
			mat_jungle_bank,
			Vector3(side * 18.6, -0.58, 0.0),
			Vector3(0.0, 0.0, side * 3.5)
		))

		# Carved stone torch pillars with flaming bronze braziers (alternating every 2 segments for clean rhythm)
		if seg_index % 2 == 0:
			var px: float = side * 5.45
			root.add_child(_make_mesh(mesh_pillar_base, mat_dark_stone, Vector3(px, 0.38, 0.0)))
			root.add_child(_make_mesh(mesh_pillar_shaft, mat_carved_trim, Vector3(px, 2.45, 0.0)))
			root.add_child(_make_mesh(mesh_pillar_cap, mat_dark_stone, Vector3(px, 4.42, 0.0)))
			root.add_child(_make_mesh(mesh_brazier_bowl, mat_dark_stone, Vector3(px, 4.78, 0.0)))
			root.add_child(_make_mesh(mesh_flame_orb, mat_flame, Vector3(px, 5.18, 0.0)))

	# Golden bronze inlaid temple lane guide strips
	for div_x: float in [-1.35, 1.35]:
		root.add_child(_make_mesh(mesh_lane_strip, mat_gold_inlay, Vector3(div_x, 0.012, 0.0)))

	# Decorative carved center temple diamond medallions spaced along the stone causeway
	for mz: float in [-6.0, 0.0, 6.0]:
		root.add_child(_make_mesh(
			mesh_center_medallion,
			mat_gold_inlay,
			Vector3(0.0, 0.014, mz),
			Vector3(0.0, 45.0, 0.0)
		))

	return root

func _find_asset_path(candidates: Array[String], keywords: Array[String]) -> String:
	for p: String in candidates:
		if ResourceLoader.exists(p):
			return p
	for folder: String in SEARCH_FOLDERS:
		var dir: DirAccess = DirAccess.open(folder)
		if dir == null:
			continue
		dir.list_dir_begin()
		var fname: String = dir.get_next()
		while fname != "":
			if not dir.current_is_dir():
				var low: String = fname.to_lower()
				if low.ends_with(".glb") or low.ends_with(".gltf"):
					for kw: String in keywords:
						if low.contains(kw):
							var full: String = (folder + fname) if folder.ends_with("/") else (folder + "/" + fname)
							if ResourceLoader.exists(full):
								dir.list_dir_end()
								return full
			fname = dir.get_next()
		dir.list_dir_end()
	return ""

func _collect_meshes(node: Node, out_list: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out_list.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		_collect_meshes(child, out_list)

func _strip_collisions(node: Node) -> void:
	if node is CollisionObject3D or node is CollisionShape3D:
		node.queue_free()
		return
	for child: Node in node.get_children():
		_strip_collisions(child)

func _compute_relative_transform(node: Node3D, root: Node) -> Transform3D:
	var xf: Transform3D = node.transform
	var p: Node = node.get_parent()
	while p != null and p != root:
		if p is Node3D:
			xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf

func _compute_combined_aabb(root: Node3D, meshes: Array[MeshInstance3D]) -> AABB:
	var combined := AABB()
	var first: bool = true
	for m: MeshInstance3D in meshes:
		var local_aabb: AABB = m.get_aabb()
		var xf: Transform3D = _compute_relative_transform(m, root)
		var world_aabb: AABB = xf * local_aabb
		if first:
			combined = world_aabb
			first = false
		else:
			combined = combined.merge(world_aabb)
	return combined

func _load_environment_models() -> void:
	if _env_models_loaded:
		return
	_env_models_loaded = true
	_setup_temple_gates()
	_setup_ancient_trees()

func _setup_temple_gates() -> void:
	var gate_path: String = _find_asset_path(GATE_CANDIDATES, ["tripo demo", "tripo_demo", "gate", "arch"])
	var packed_gate: PackedScene = null
	if gate_path != "":
		var res: Resource = load(gate_path)
		if res is PackedScene:
			packed_gate = res as PackedScene
			print("[TempleRun2] Loaded Ancient Temple Gate 3D Model: ", gate_path)

	for i: int in range(GATE_COUNT):
		var gate_holder := Node3D.new()
		if packed_gate != null:
			var inst: Node = packed_gate.instantiate()
			if inst is Node3D:
				var root3d: Node3D = inst as Node3D
				_strip_collisions(root3d)
				var meshes: Array[MeshInstance3D] = []
				_collect_meshes(root3d, meshes)
				if not meshes.is_empty():
					var aabb: AABB = _compute_combined_aabb(root3d, meshes)
					# Ensure the wide archway span runs left-to-right across X (so player runs cleanly through Z)
					var rotate_90: bool = aabb.size.z > aabb.size.x * 1.12
					var span_width: float = aabb.size.z if rotate_90 else aabb.size.x
					var s: float = clampf(GATE_TARGET_WIDTH / maxf(span_width, 0.01), 0.01, 500.0)

					var align_pivot := Node3D.new()
					if rotate_90:
						align_pivot.rotation_degrees.y = 90.0
					root3d.scale = Vector3(s, s, s)
					var c: Vector3 = aabb.get_center()
					root3d.position = Vector3(
						-c.x * s,
						-aabb.position.y * s - 0.18,
						-c.z * s
					)
					for m: MeshInstance3D in meshes:
						m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						m.visibility_range_end = 150.0
					align_pivot.add_child(root3d)
					gate_holder.add_child(align_pivot)
				else:
					root3d.queue_free()
					_build_fallback_gate(gate_holder)
			else:
				_build_fallback_gate(gate_holder)
		else:
			_build_fallback_gate(gate_holder)

		gate_holder.position = Vector3(0.0, 0.0, -36.0 - float(i) * GATE_SPACING)
		add_child(gate_holder)
		gates.append(gate_holder)

func _build_fallback_gate(holder: Node3D) -> void:
	for side: float in [-1.0, 1.0]:
		var col_box := BoxMesh.new()
		col_box.size = Vector3(2.4, 9.6, 2.4)
		holder.add_child(_make_mesh(col_box, mat_carved_trim, Vector3(side * 6.4, 4.8, 0.0)))
	var lintel := BoxMesh.new()
	lintel.size = Vector3(16.2, 2.2, 2.6)
	holder.add_child(_make_mesh(lintel, mat_dark_stone, Vector3(0.0, 9.8, 0.0)))
	var rune_bar := BoxMesh.new()
	rune_bar.size = Vector3(11.0, 0.45, 2.7)
	holder.add_child(_make_mesh(rune_bar, mat_ember, Vector3(0.0, 9.6, 0.0)))

func _init_tree_slots() -> void:
	_tree_slots.clear()
	var z_step: float = 12.2
	for i: int in range(TREE_POOL_COUNT):
		var side: float = -1.0 if (i % 2 == 0) else 1.0
		var pair_idx: int = i / 2
		var is_outer: bool = (pair_idx % 3 == 2)
		var x_abs: float = _rng.randf_range(12.2, 16.5) if is_outer else _rng.randf_range(7.8, 10.6)
		var z_pos: float = 6.0 - float(pair_idx) * z_step + _rng.randf_range(-2.2, 2.2)
		var sc: float = _rng.randf_range(0.84, 1.26)
		var yaw: float = _rng.randf_range(0.0, TAU)
		var tilt_x: float = _rng.randf_range(-0.05, 0.05)
		var tilt_z: float = _rng.randf_range(-0.05, 0.05)
		_tree_slots.append({
			"side": side,
			"x": side * x_abs,
			"y": -0.35,
			"z": z_pos,
			"scale": sc,
			"yaw": yaw,
			"tilt_x": tilt_x,
			"tilt_z": tilt_z
		})

func _setup_ancient_trees() -> void:
	var tree_path: String = _find_asset_path(TREE_CANDIDATES, ["ancient tree", "tree"])
	if tree_path != "":
		var res: Resource = load(tree_path)
		if res is PackedScene:
			var inst: Node = (res as PackedScene).instantiate()
			if inst is Node3D:
				var root3d: Node3D = inst as Node3D
				var meshes: Array[MeshInstance3D] = []
				_collect_meshes(root3d, meshes)
				if not meshes.is_empty():
					var aabb: AABB = _compute_combined_aabb(root3d, meshes)
					var s: float = clampf(TREE_BASE_HEIGHT / maxf(aabb.size.y, 0.01), 0.01, 500.0)
					var c: Vector3 = aabb.get_center()
					var norm_xf := Transform3D(
						Basis.from_scale(Vector3(s, s, s)),
						Vector3(-c.x * s, -aabb.position.y * s, -c.z * s)
					)

					for m: MeshInstance3D in meshes:
						if m.mesh == null:
							continue
						var rel_xf: Transform3D = _compute_relative_transform(m, root3d)
						var mm := MultiMesh.new()
						mm.transform_format = MultiMesh.TRANSFORM_3D
						mm.mesh = m.mesh
						mm.instance_count = TREE_POOL_COUNT

						var mm_inst := MultiMeshInstance3D.new()
						mm_inst.multimesh = mm
						mm_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						mm_inst.custom_aabb = AABB(Vector3(-45.0, -5.0, -170.0), Vector3(90.0, 38.0, 195.0))
						if m.material_override != null:
							mm_inst.material_override = m.material_override
						else:
							# Preserve per-surface override materials if present on MeshInstance3D
							var surf_count: int = m.mesh.get_surface_count()
							if surf_count == 1 and m.get_surface_override_material(0) != null:
								mm_inst.material_override = m.get_surface_override_material(0)
						add_child(mm_inst)
						_tree_mm_layers.append({
							"mm": mm,
							"local_xf": norm_xf * rel_xf
						})

					root3d.queue_free()
					if not _tree_mm_layers.is_empty():
						_sync_tree_multimeshes()
						print("[TempleRun2] Loaded Ancient Tree 3D Model (GPU Instanced x", TREE_POOL_COUNT, "): ", tree_path)
						return
				else:
					root3d.queue_free()

	# Fallback stylized jungle trees (also GPU-instanced in 2 draw calls)
	_build_fallback_tree_multimeshes()
	_sync_tree_multimeshes()

func _build_fallback_tree_multimeshes() -> void:
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.35
	trunk_mesh.bottom_radius = 0.72
	trunk_mesh.height = 5.4
	trunk_mesh.radial_segments = 8
	trunk_mesh.rings = 1
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.32, 0.21, 0.13)
	trunk_mat.roughness = 0.95

	var mm_trunk := MultiMesh.new()
	mm_trunk.transform_format = MultiMesh.TRANSFORM_3D
	mm_trunk.mesh = trunk_mesh
	mm_trunk.instance_count = TREE_POOL_COUNT
	var mmi_trunk := MultiMeshInstance3D.new()
	mmi_trunk.multimesh = mm_trunk
	mmi_trunk.material_override = trunk_mat
	mmi_trunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi_trunk.custom_aabb = AABB(Vector3(-45.0, -5.0, -170.0), Vector3(90.0, 38.0, 195.0))
	add_child(mmi_trunk)
	_tree_mm_layers.append({
		"mm": mm_trunk,
		"local_xf": Transform3D(Basis.IDENTITY, Vector3(0.0, 2.7, 0.0))
	})

	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 2.85
	crown_mesh.height = 4.6
	crown_mesh.radial_segments = 10
	crown_mesh.rings = 6
	var crown_mat := StandardMaterial3D.new()
	crown_mat.albedo_color = Color(0.16, 0.38, 0.15)
	crown_mat.roughness = 0.90

	var mm_crown := MultiMesh.new()
	mm_crown.transform_format = MultiMesh.TRANSFORM_3D
	mm_crown.mesh = crown_mesh
	mm_crown.instance_count = TREE_POOL_COUNT
	var mmi_crown := MultiMeshInstance3D.new()
	mmi_crown.multimesh = mm_crown
	mmi_crown.material_override = crown_mat
	mmi_crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi_crown.custom_aabb = AABB(Vector3(-45.0, -5.0, -170.0), Vector3(90.0, 38.0, 195.0))
	add_child(mmi_crown)
	_tree_mm_layers.append({
		"mm": mm_crown,
		"local_xf": Transform3D(Basis.IDENTITY, Vector3(0.0, 6.8, 0.0))
	})

func _sync_tree_multimeshes() -> void:
	if _tree_mm_layers.is_empty():
		return
	var zero_xf := Transform3D(Basis.from_scale(Vector3(0.0001, 0.0001, 0.0001)), Vector3(0.0, -100.0, 0.0))
	for i: int in range(_tree_slots.size()):
		var slot: Dictionary = _tree_slots[i]
		var z_pos: float = float(slot["z"])
		var visible_in_range: bool = z_pos >= TREE_CULL_FAR_Z and z_pos <= TREE_CULL_NEAR_Z
		var world_xf: Transform3D = zero_xf
		if visible_in_range:
			var sc: float = float(slot["scale"])
			var b: Basis = Basis.from_euler(Vector3(float(slot["tilt_x"]), float(slot["yaw"]), float(slot["tilt_z"])))
			b = b.scaled(Vector3(sc, sc, sc))
			world_xf = Transform3D(b, Vector3(float(slot["x"]), float(slot["y"]), z_pos))
		for layer: Dictionary in _tree_mm_layers:
			var mm: MultiMesh = layer["mm"]
			if visible_in_range:
				var local_xf: Transform3D = layer["local_xf"]
				mm.set_instance_transform(i, world_xf * local_xf)
			else:
				mm.set_instance_transform(i, zero_xf)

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

	for gi: int in range(gates.size()):
		if is_instance_valid(gates[gi]):
			gates[gi].position = Vector3(0.0, 0.0, -36.0 - float(gi) * GATE_SPACING)

	_init_tree_slots()
	_sync_tree_multimeshes()

func _populate_segment(z_center: float) -> void:
	_spawned_index += 1
	var blocked_lane: int = _rng.randi_range(-1, 1)
	var kind: int = _rng.randi_range(0, 2)
	_spawn_obstacle(blocked_lane, z_center, kind)

	if _spawned_index > 4 and _rng.randf() < 0.42:
		var other_lane: int = blocked_lane
		while other_lane == blocked_lane:
			other_lane = _rng.randi_range(-1, 1)
		_spawn_obstacle(other_lane, z_center - 5.2, _rng.randi_range(0, 2))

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
	var col := CollisionShape3D.new()

	match kind:
		0:
			# Low ancient magma hurdle -> Jump cleanly over
			area.position = Vector3(x_pos, 0.45, z_pos)
			area.add_child(_make_mesh(mesh_hurdle_body, mat_danger, Vector3(0.0, -0.04, 0.0)))
			area.add_child(_make_mesh(mesh_hurdle_glow, mat_ember, Vector3(0.0, 0.30, 0.0)))
			area.add_child(_make_mesh(mesh_hurdle_cap, mat_dark_stone, Vector3(-1.02, 0.0, 0.0)))
			area.add_child(_make_mesh(mesh_hurdle_cap, mat_dark_stone, Vector3(1.02, 0.0, 0.0)))
			col.shape = shape_hurdle
		1:
			# High carved temple arch beam (bottom clearance at 1.15m) -> Slide cleanly underneath
			area.position = Vector3(x_pos, 1.85, z_pos)
			area.add_child(_make_mesh(mesh_arch_beam, mat_wood_beam, Vector3(0.0, 0.0, 0.0)))
			area.add_child(_make_mesh(mesh_arch_trim, mat_ember, Vector3(0.0, -0.48, 0.0)))
			area.add_child(_make_mesh(mesh_arch_post, mat_carved_trim, Vector3(-1.12, -0.58, 0.0)))
			area.add_child(_make_mesh(mesh_arch_post, mat_carved_trim, Vector3(1.12, -0.58, 0.0)))
			col.shape = shape_arch
		_:
			# Tall ancient temple monolith -> Dodge left or right
			area.position = Vector3(x_pos, 1.45, z_pos)
			area.add_child(_make_mesh(mesh_monolith_body, mat_dark_stone, Vector3(0.0, 0.0, 0.0)))
			area.add_child(_make_mesh(mesh_monolith_core, mat_ember, Vector3(0.0, 0.0, 0.0)))
			area.add_child(_make_mesh(mesh_monolith_cap, mat_carved_trim, Vector3(0.0, 1.48, 0.0)))
			col.shape = shape_monolith

	area.add_child(col)
	area.body_entered.connect(func(_body: Node3D) -> void: obstacle_hit.emit())
	add_child(area)
	obstacles.append(area)

func _spawn_coin(lane: int, y_pos: float, z_pos: float) -> void:
	var area := Area3D.new()
	area.collision_layer = 8
	area.collision_mask = 2
	area.position = Vector3(float(lane) * LANE_WIDTH, y_pos, z_pos)

	var coin: MeshInstance3D = _make_mesh(mesh_coin, mat_gold_coin, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))
	var col := CollisionShape3D.new()
	col.shape = shape_coin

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

	# 1. Scroll & recycle temple road segments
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

	# 2. Scroll & recycle giant Ancient Demon Temple Gates (pooled, 0 runtime allocations)
	if not gates.is_empty():
		var farthest_gate_z: float = 0.0
		for g: Node3D in gates:
			g.position.z += dz
			if g.position.z < farthest_gate_z:
				farthest_gate_z = g.position.z
		for g: Node3D in gates:
			if g.position.z > 16.0:
				var next_gz: float = farthest_gate_z - GATE_SPACING
				g.position.z = next_gz
				farthest_gate_z = next_gz

	# 3. Scroll & recycle GPU-instanced Ancient Forest Trees (1 draw call, distance-culled)
	if not _tree_slots.is_empty():
		var farthest_tree_z: float = 0.0
		for slot: Dictionary in _tree_slots:
			var nz: float = float(slot["z"]) + dz
			slot["z"] = nz
			if nz < farthest_tree_z:
				farthest_tree_z = nz
		for slot: Dictionary in _tree_slots:
			if float(slot["z"]) > 16.0:
				var next_tz: float = farthest_tree_z - _rng.randf_range(5.4, 7.6)
				slot["z"] = next_tz
				farthest_tree_z = next_tz
				var side: float = float(slot["side"])
				var is_outer: bool = _rng.randf() < 0.34
				slot["x"] = side * (_rng.randf_range(12.2, 16.8) if is_outer else _rng.randf_range(7.8, 10.6))
				slot["scale"] = _rng.randf_range(0.84, 1.28)
				slot["yaw"] = _rng.randf_range(0.0, TAU)
		_sync_tree_multimeshes()

	# 4. Advance obstacles & coins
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
