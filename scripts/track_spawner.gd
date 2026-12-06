extends Node3D

signal obstacle_hit
signal coin_collected
signal environment_progress(loaded: int, total: int, label: String)

const SEGMENT_LENGTH: float = 20.0
const SEGMENT_COUNT: int = 8
const LANE_WIDTH: float = 2.7

const GATE_COUNT: int = 2
const GATE_SPACING: float = 100.0
const GATE_TARGET_WIDTH: float = 20.5

const CRYSTAL_POOL_SIZE: int = 3
const FALLEN_TREE_POOL_SIZE: int = 2
const CULL_NEAR_Z: float = 12.0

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

# GPU-instanced background scenery groups (each group = 1 draw call!)
var _scenery_groups: Array[Dictionary] = []

# Pre-warmed pooled 3D special obstacles (ZERO runtime GLB instantiation!)
var _crystal_pool: Array[Dictionary] = []
var _fallen_tree_pool: Array[Dictionary] = []

# Cached Ancient Tree mesh data reused for Fallen Tree Obstacle (0 extra VRAM!)
var _ancient_tree_meshes: Array[Dictionary] = []
var _ancient_tree_norm_scale: float = 1.0

# Quality mode: 0 = Ultra Smooth, 1 = Balanced 60 FPS (Default), 2 = High Detail
var quality_mode: int = 1
var _cull_scale: float = 1.0
var _density_ratio: float = 1.0

# Progressive frame-budgeted GLB loader (instant Home Screen with zero startup freeze!)
var _load_step: int = 0
var _load_timer: float = 0.0
const TOTAL_LOAD_STEPS: int = 7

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
var mat_pink_glow: StandardMaterial3D
var mat_tree_warn: StandardMaterial3D

# Shared reusable meshes & collision shapes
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
var mesh_crystal_ring: CylinderMesh
var mesh_tree_warn_bar: BoxMesh

var shape_hurdle: BoxShape3D
var shape_arch: BoxShape3D
var shape_monolith: BoxShape3D
var shape_crystal: BoxShape3D
var shape_fallen_tree: BoxShape3D
var shape_coin: SphereShape3D

var _rng := RandomNumberGenerator.new()
var _spawned_index: int = 0
var _anim_time: float = 0.0

func _ready() -> void:
	_rng.randomize()
	_create_materials()
	_create_shared_meshes()
	_create_physics_floor()
	_build_track_pool()
	set_quality_mode(1)

func set_quality_mode(mode: int) -> void:
	quality_mode = clampi(mode, 0, 2)
	match quality_mode:
		0:
			# Ultra Smooth (for older/budget phones)
			_cull_scale = 0.72
			_density_ratio = 0.65
		1:
			# Balanced 60 FPS (default sweet spot)
			_cull_scale = 1.0
			_density_ratio = 0.88
		_:
			# High Detail
			_cull_scale = 1.24
			_density_ratio = 1.0
	_sync_all_scenery_groups()

func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)
	_anim_time += dt

	# Progressive 1-model-per-tick background loading so UI boots immediately at 60 FPS
	if _load_step < TOTAL_LOAD_STEPS:
		_load_timer += dt
		if _load_timer >= 0.06:
			_load_timer = 0.0
			_run_next_load_step()

	# Animate active visible Rigged Pink Crystal Obstacles!
	_animate_active_crystals(_anim_time)

func _run_next_load_step() -> void:
	match _load_step:
		0:
			_setup_temple_gates()
			environment_progress.emit(1, TOTAL_LOAD_STEPS, "Temple Gate")
		1:
			_setup_ancient_trees_and_fallen_pool()
			environment_progress.emit(2, TOTAL_LOAD_STEPS, "Ancient Trees")
		2:
			_setup_pink_crystal_pool()
			environment_progress.emit(3, TOTAL_LOAD_STEPS, "Rigged Pink Crystals")
		3:
			_setup_scenery_glb_group(
				"golden_bamboo",
				["res://as01_bambusa_golden_bamboo (1)-reduced.glb", "res://processed/models/golden_bamboo.glb"],
				["bamboo", "bambusa"],
				[],
				16, 7.8, 92.0, 6.6, 10.6, -0.25, 0.80, 1.24, false
			)
			environment_progress.emit(4, TOTAL_LOAD_STEPS, "Golden Bamboo")
		4:
			_setup_scenery_glb_group(
				"rock_pile",
				["res://rock pile 3d model.glb", "res://processed/models/rock_pile.glb"],
				["rock pile", "rock"],
				[],
				14, 2.35, 88.0, 6.2, 10.8, -0.30, 0.78, 1.32, false
			)
			environment_progress.emit(5, TOTAL_LOAD_STEPS, "Temple Rocks")
		5:
			_setup_scenery_glb_group(
				"hindu_deities",
				["res://hindu temple deities 3d model-reduced.glb", "res://processed/models/hindu_deities.glb"],
				["deities", "hindu"],
				[],
				6, 5.4, 100.0, 6.85, 7.25, 0.0, 0.94, 1.08, true
			)
			environment_progress.emit(6, TOTAL_LOAD_STEPS, "Temple Deities")
		6:
			_setup_scenery_glb_group(
				"sakura_tree",
				["res://樱花树3d模型-reduced.glb", "res://processed/models/sakura_tree.glb"],
				["樱花", "sakura", "cherry"],
				[],
				6, 9.6, 98.0, 11.2, 15.6, -0.35, 0.85, 1.22, false
			)
			environment_progress.emit(7, TOTAL_LOAD_STEPS, "All 3D Worlds Ready")
	_load_step += 1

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
	var sz: int = 512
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

			var dy_edge: float = minf(row_local_y, row_h - row_local_y)
			var dx_edge: float = minf(col_local_x, col_w - col_local_x)
			var edge_d: float = minf(dx_edge, dy_edge)

			var tile_var: float = _hash2(col_idx + 11, row_idx + 23)
			var grain_fine: float = _hash2(x >> 1, y >> 1)
			var grain_med: float = _hash2(x >> 3, y >> 3)
			var grain_coarse: float = _hash2(x >> 5, y >> 5)

			var crack_v: float = absf((col_local_x - row_local_y * 1.15) - (tile_var * 52.0 - 26.0))
			var has_crack: bool = tile_var > 0.66 and crack_v < 2.2

			var h_val: float = 0.72 + (tile_var - 0.5) * 0.11 + (grain_med - 0.5) * 0.09 + (grain_fine - 0.5) * 0.04
			var r: float = 0.52 + (tile_var - 0.5) * 0.13 + (grain_med - 0.5) * 0.07
			var g: float = 0.45 + (tile_var - 0.5) * 0.11 + (grain_med - 0.5) * 0.06
			var b: float = 0.35 + (tile_var - 0.5) * 0.09 + (grain_med - 0.5) * 0.05

			if edge_d < 5.5:
				var groove_t: float = edge_d / 5.5
				h_val = lerpf(0.12, h_val, groove_t)
				var moss_chance: float = clampf((grain_coarse - 0.40) * 2.2, 0.0, 1.0)
				r = lerpf(lerpf(0.16, 0.20, moss_chance), r, groove_t)
				g = lerpf(lerpf(0.14, 0.36, moss_chance), g, groove_t)
				b = lerpf(lerpf(0.11, 0.14, moss_chance), b, groove_t)
			elif edge_d < 11.0:
				var bevel_boost: float = (1.0 - (edge_d - 5.5) / 5.5) * 0.08
				r += bevel_boost
				g += bevel_boost * 0.92
				b += bevel_boost * 0.78
				h_val += 0.06

			if has_crack:
				h_val -= 0.24
				r *= 0.58
				g *= 0.58
				b *= 0.56

			var u_norm: float = float(x) / float(sz)
			var edge_moss_zone: float = maxf(0.0, (0.14 - minf(u_norm, 1.0 - u_norm)) / 0.14)
			var moss_amt: float = clampf(edge_moss_zone * (0.45 + grain_coarse * 0.85), 0.0, 0.75)
			if moss_amt > 0.05:
				r = lerpf(r, 0.19 + grain_med * 0.06, moss_amt)
				g = lerpf(g, 0.38 + grain_med * 0.10, moss_amt)
				b = lerpf(b, 0.13 + grain_med * 0.04, moss_amt)

			heights[y * sz + x] = clampf(h_val, 0.0, 1.0)
			albedo_img.set_pixel(x, y, Color(clampf(r, 0.0, 1.0), clampf(g, 0.0, 1.0), clampf(b, 0.0, 1.0), 1.0))

	var strength: float = 3.8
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
			var r: float = lerpf(0.14, 0.26, patch)
			var g: float = lerpf(0.24, 0.39, patch)
			var b: float = lerpf(0.10, 0.14, patch)
			if g1 > 0.78 and g2 > 0.55:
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
	mat_stone_floor.normal_scale = 1.18
	mat_stone_floor.roughness = 0.72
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

	mat_pink_glow = StandardMaterial3D.new()
	mat_pink_glow.albedo_color = Color(1.0, 0.28, 0.76, 0.78)
	mat_pink_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_pink_glow.emission_enabled = true
	mat_pink_glow.emission = Color(1.0, 0.22, 0.74)
	mat_pink_glow.emission_energy_multiplier = 1.9

	mat_tree_warn = StandardMaterial3D.new()
	mat_tree_warn.albedo_color = Color(0.95, 0.72, 0.14, 0.82)
	mat_tree_warn.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_tree_warn.emission_enabled = true
	mat_tree_warn.emission = Color(0.95, 0.66, 0.10)
	mat_tree_warn.emission_energy_multiplier = 1.2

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

	mesh_hurdle_body = BoxMesh.new()
	mesh_hurdle_body.size = Vector3(2.10, 0.70, 0.56)

	mesh_hurdle_glow = BoxMesh.new()
	mesh_hurdle_glow.size = Vector3(2.16, 0.18, 0.62)

	mesh_hurdle_cap = BoxMesh.new()
	mesh_hurdle_cap.size = Vector3(0.30, 0.88, 0.66)

	mesh_arch_beam = BoxMesh.new()
	mesh_arch_beam.size = Vector3(2.44, 1.00, 0.74)

	mesh_arch_post = BoxMesh.new()
	mesh_arch_post.size = Vector3(0.26, 2.55, 0.44)

	mesh_arch_trim = BoxMesh.new()
	mesh_arch_trim.size = Vector3(2.50, 0.20, 0.80)

	mesh_monolith_body = BoxMesh.new()
	mesh_monolith_body.size = Vector3(1.75, 2.75, 0.96)

	mesh_monolith_core = BoxMesh.new()
	mesh_monolith_core.size = Vector3(0.42, 2.25, 1.02)

	mesh_monolith_cap = BoxMesh.new()
	mesh_monolith_cap.size = Vector3(2.05, 0.34, 1.16)

	mesh_coin = CylinderMesh.new()
	mesh_coin.top_radius = 0.42
	mesh_coin.bottom_radius = 0.42
	mesh_coin.height = 0.14
	mesh_coin.radial_segments = 14
	mesh_coin.rings = 1

	mesh_crystal_ring = CylinderMesh.new()
	mesh_crystal_ring.top_radius = 1.08
	mesh_crystal_ring.bottom_radius = 1.14
	mesh_crystal_ring.height = 0.06
	mesh_crystal_ring.radial_segments = 16
	mesh_crystal_ring.rings = 1

	mesh_tree_warn_bar = BoxMesh.new()
	mesh_tree_warn_bar.size = Vector3(2.25, 0.05, 0.72)

	# Slightly forgiving hitboxes (~80% of visual) so gameplay feels smooth & fair
	shape_hurdle = BoxShape3D.new()
	shape_hurdle.size = Vector3(1.68, 0.74, 0.46)

	shape_arch = BoxShape3D.new()
	shape_arch.size = Vector3(1.92, 1.05, 0.56)

	shape_monolith = BoxShape3D.new()
	shape_monolith.size = Vector3(1.52, 2.50, 0.78)

	shape_crystal = BoxShape3D.new()
	shape_crystal.size = Vector3(1.42, 2.20, 0.80)

	shape_fallen_tree = BoxShape3D.new()
	shape_fallen_tree.size = Vector3(1.85, 0.68, 0.52)

	shape_coin = SphereShape3D.new()
	shape_coin.radius = 0.72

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
	root.add_child(_make_mesh(mesh_road, mat_stone_floor, Vector3(0.0, -0.4, 0.0)))

	for side: float in [-1.0, 1.0]:
		root.add_child(_make_mesh(mesh_curb_base, mat_carved_trim, Vector3(side * 5.32, 0.14, 0.0)))
		root.add_child(_make_mesh(mesh_curb_cap, mat_moss_stone, Vector3(side * 5.20, 0.94, 0.0)))

		root.add_child(_make_mesh(
			mesh_jungle_bank,
			mat_jungle_bank,
			Vector3(side * 18.6, -0.58, 0.0),
			Vector3(0.0, 0.0, side * 3.5)
		))

		if seg_index % 2 == 0:
			var px: float = side * 5.45
			root.add_child(_make_mesh(mesh_pillar_base, mat_dark_stone, Vector3(px, 0.38, 0.0)))
			root.add_child(_make_mesh(mesh_pillar_shaft, mat_carved_trim, Vector3(px, 2.45, 0.0)))
			root.add_child(_make_mesh(mesh_pillar_cap, mat_dark_stone, Vector3(px, 4.42, 0.0)))
			root.add_child(_make_mesh(mesh_brazier_bowl, mat_dark_stone, Vector3(px, 4.78, 0.0)))
			root.add_child(_make_mesh(mesh_flame_orb, mat_flame, Vector3(px, 5.18, 0.0)))

	for div_x: float in [-1.35, 1.35]:
		root.add_child(_make_mesh(mesh_lane_strip, mat_gold_inlay, Vector3(div_x, 0.012, 0.0)))

	for mz: float in [-6.5, 0.0, 6.5]:
		root.add_child(_make_mesh(
			mesh_center_medallion,
			mat_gold_inlay,
			Vector3(0.0, 0.014, mz),
			Vector3(0.0, 45.0, 0.0)
		))

	return root

func _find_asset_path(candidates: Array[String], keywords: Array[String], exclude_keywords: Array[String] = []) -> String:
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
					var excluded: bool = false
					for ex: String in exclude_keywords:
						if low.contains(ex):
							excluded = true
							break
					if not excluded:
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

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child: Node in node.get_children():
		var f: Skeleton3D = _find_skeleton(child)
		if f != null:
			return f
	return null

func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child: Node in node.get_children():
		var f: AnimationPlayer = _find_animation_player(child)
		if f != null:
			return f
	return null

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

# ---------------------------------------------------------------------------
# 1. GIANT ANCIENT DEMON TEMPLE GATE (Pooled x2, spans cleanly across track)
# ---------------------------------------------------------------------------
func _setup_temple_gates() -> void:
	var gate_path: String = _find_asset_path(
		["res://Tripo Demo Model.glb", "res://processed/models/tripo_demo_model.glb", "res://Asset/Tripo Demo Model.glb"],
		["tripo demo", "tripo_demo", "gate", "arch"]
	)
	var packed_gate: PackedScene = null
	if gate_path != "":
		var res: Resource = load(gate_path)
		if res is PackedScene:
			packed_gate = res as PackedScene
			print("[TempleRun2] Loaded Ancient Temple Gate: ", gate_path)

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
					var rotate_90: bool = aabb.size.z > aabb.size.x * 1.12
					var span_width: float = aabb.size.z if rotate_90 else aabb.size.x
					var s: float = clampf(GATE_TARGET_WIDTH / maxf(span_width, 0.01), 0.01, 500.0)

					var align_pivot := Node3D.new()
					if rotate_90:
						align_pivot.rotation_degrees.y = 90.0
					root3d.scale = Vector3(s, s, s)
					var c: Vector3 = aabb.get_center()
					root3d.position = Vector3(-c.x * s, -aabb.position.y * s - 0.18, -c.z * s)
					for m: MeshInstance3D in meshes:
						m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						m.visibility_range_end = 135.0
					align_pivot.add_child(root3d)
					gate_holder.add_child(align_pivot)
				else:
					root3d.queue_free()
					_build_fallback_gate(gate_holder)
			else:
				_build_fallback_gate(gate_holder)
		else:
			_build_fallback_gate(gate_holder)

		gate_holder.position = Vector3(0.0, 0.0, -38.0 - float(i) * GATE_SPACING)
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

# ---------------------------------------------------------------------------
# 2. ANCIENT TREES (GPU-Instanced MultiMesh) + FALLEN ANCIENT TREE OBSTACLE POOL
# ---------------------------------------------------------------------------
func _setup_ancient_trees_and_fallen_pool() -> void:
	var tree_path: String = _find_asset_path(
		["res://ancient tree 3d model-reduced (1)-reduced.glb", "res://processed/models/ancient_tree.glb"],
		["ancient tree", "tree"],
		["樱花", "sakura", "cherry", "bamboo"]
	)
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
					var s: float = clampf(10.5 / maxf(aabb.size.y, 0.01), 0.01, 500.0)
					_ancient_tree_norm_scale = s
					var c: Vector3 = aabb.get_center()
					var norm_xf := Transform3D(
						Basis.from_scale(Vector3(s, s, s)),
						Vector3(-c.x * s, -aabb.position.y * s, -c.z * s)
					)

					var layers: Array[Dictionary] = []
					for m: MeshInstance3D in meshes:
						if m.mesh == null:
							continue
						var rel_xf: Transform3D = _compute_relative_transform(m, root3d)
						var override_mat: Material = m.material_override
						if override_mat == null and m.mesh.get_surface_count() == 1:
							override_mat = m.get_surface_override_material(0)

						# Save reference for Fallen Ancient Tree Obstacle (0 extra VRAM!)
						_ancient_tree_meshes.append({
							"mesh": m.mesh,
							"mat": override_mat,
							"local_xf": norm_xf * rel_xf
						})

						var mm := MultiMesh.new()
						mm.transform_format = MultiMesh.TRANSFORM_3D
						mm.mesh = m.mesh
						mm.instance_count = 12
						var mm_inst := MultiMeshInstance3D.new()
						mm_inst.multimesh = mm
						mm_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						mm_inst.custom_aabb = AABB(Vector3(-45.0, -5.0, -160.0), Vector3(90.0, 38.0, 185.0))
						if override_mat != null:
							mm_inst.material_override = override_mat
						add_child(mm_inst)
						layers.append({"mm": mm, "local_xf": norm_xf * rel_xf})

					root3d.queue_free()
					if not layers.is_empty():
						_register_scenery_group("ancient_tree", layers, 12, 98.0, 8.6, 14.2, -0.35, 0.84, 1.24, false)
						_build_fallen_tree_obstacle_pool()
						print("[TempleRun2] Loaded Ancient Tree (GPU Instanced + Fallen Obstacle): ", tree_path)
						return
				else:
					root3d.queue_free()

	_build_fallback_tree_group()
	_build_fallen_tree_obstacle_pool()

func _build_fallback_tree_group() -> void:
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.35
	trunk_mesh.bottom_radius = 0.72
	trunk_mesh.height = 5.4
	trunk_mesh.radial_segments = 8
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.32, 0.21, 0.13)
	trunk_mat.roughness = 0.95

	var mm_t := MultiMesh.new()
	mm_t.transform_format = MultiMesh.TRANSFORM_3D
	mm_t.mesh = trunk_mesh
	mm_t.instance_count = 12
	var mmi_t := MultiMeshInstance3D.new()
	mmi_t.multimesh = mm_t
	mmi_t.material_override = trunk_mat
	mmi_t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi_t.custom_aabb = AABB(Vector3(-45.0, -5.0, -160.0), Vector3(90.0, 38.0, 185.0))
	add_child(mmi_t)

	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 2.75
	crown_mesh.height = 4.4
	crown_mesh.radial_segments = 10
	crown_mesh.rings = 6
	var crown_mat := StandardMaterial3D.new()
	crown_mat.albedo_color = Color(0.16, 0.38, 0.15)
	crown_mat.roughness = 0.90

	var mm_c := MultiMesh.new()
	mm_c.transform_format = MultiMesh.TRANSFORM_3D
	mm_c.mesh = crown_mesh
	mm_c.instance_count = 12
	var mmi_c := MultiMeshInstance3D.new()
	mmi_c.multimesh = mm_c
	mmi_c.material_override = crown_mat
	mmi_c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi_c.custom_aabb = AABB(Vector3(-45.0, -5.0, -160.0), Vector3(90.0, 38.0, 185.0))
	add_child(mmi_c)

	var layers: Array[Dictionary] = [
		{"mm": mm_t, "local_xf": Transform3D(Basis.IDENTITY, Vector3(0.0, 2.7, 0.0))},
		{"mm": mm_c, "local_xf": Transform3D(Basis.IDENTITY, Vector3(0.0, 6.6, 0.0))}
	]
	_register_scenery_group("ancient_tree", layers, 12, 98.0, 8.6, 14.2, -0.35, 0.84, 1.24, false)

func _build_fallen_tree_obstacle_pool() -> void:
	for i: int in range(FALLEN_TREE_POOL_SIZE):
		var area := Area3D.new()
		area.collision_layer = 4
		area.collision_mask = 2
		area.visible = false
		area.monitoring = false
		area.position = Vector3(0.0, -40.0, 40.0)

		var visual := Node3D.new()
		if not _ancient_tree_meshes.is_empty():
			# Reuse the exact Ancient Tree GPU mesh tilted cleanly on its side across the lane!
			var fallen_pivot := Node3D.new()
			fallen_pivot.scale = Vector3(0.46, 0.46, 0.46)
			for md: Dictionary in _ancient_tree_meshes:
				var mi := MeshInstance3D.new()
				mi.mesh = md["mesh"]
				if md["mat"] != null:
					mi.material_override = md["mat"]
				mi.transform = md["local_xf"]
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visibility_range_end = 105.0
				fallen_pivot.add_child(mi)
			visual.add_child(fallen_pivot)
		else:
			var log_mesh := CylinderMesh.new()
			log_mesh.top_radius = 0.36
			log_mesh.bottom_radius = 0.44
			log_mesh.height = 2.6
			visual.add_child(_make_mesh(log_mesh, mat_wood_beam, Vector3(0.0, 0.42, 0.0), Vector3(0.0, 0.0, 90.0)))

		# Subtle golden jump indicator glow along ground under the fallen tree trunk
		area.add_child(_make_mesh(mesh_tree_warn_bar, mat_tree_warn, Vector3(0.0, 0.03, 0.0)))
		area.add_child(visual)

		var col := CollisionShape3D.new()
		col.shape = shape_fallen_tree
		col.position = Vector3(0.0, 0.40, 0.0)
		area.add_child(col)

		area.body_entered.connect(func(_body: Node3D) -> void:
			if area.monitoring:
				obstacle_hit.emit()
		)
		add_child(area)
		_fallen_tree_pool.append({
			"area": area,
			"visual": visual,
			"active": false
		})

# ---------------------------------------------------------------------------
# 3. RIGGED PINK CRYSTAL OBSTACLE POOL (Animated Skeleton3D / AnimationPlayer!)
# ---------------------------------------------------------------------------
func _setup_pink_crystal_pool() -> void:
	var crystal_path: String = _find_asset_path(
		["res://pink crystal cluster 3d model_Clone1.glb", "res://processed/models/pink_crystal.glb"],
		["pink crystal", "crystal"]
	)
	var packed_crystal: PackedScene = null
	if crystal_path != "":
		var res: Resource = load(crystal_path)
		if res is PackedScene:
			packed_crystal = res as PackedScene
			print("[TempleRun2] Loaded Rigged Pink Crystal Obstacle: ", crystal_path)

	for i: int in range(CRYSTAL_POOL_SIZE):
		var area := Area3D.new()
		area.collision_layer = 4
		area.collision_mask = 2
		area.visible = false
		area.monitoring = false
		area.position = Vector3(0.0, -40.0, 40.0)

		var pivot := Node3D.new()
		var skel: Skeleton3D = null
		var anim_p: AnimationPlayer = null
		var bone_data: Array[Dictionary] = []
		var has_baked_anim: bool = false

		if packed_crystal != null:
			var inst: Node = packed_crystal.instantiate()
			if inst is Node3D:
				var root3d: Node3D = inst as Node3D
				_strip_collisions(root3d)
				var meshes: Array[MeshInstance3D] = []
				_collect_meshes(root3d, meshes)
				if not meshes.is_empty():
					var aabb: AABB = _compute_combined_aabb(root3d, meshes)
					var s_h: float = 2.65 / maxf(aabb.size.y, 0.01)
					var horiz_max: float = maxf(aabb.size.x, aabb.size.z)
					var s_w: float = 2.05 / maxf(horiz_max, 0.01)
					var s: float = clampf(minf(s_h, s_w), 0.01, 500.0)
					root3d.scale = Vector3(s, s, s)
					var c: Vector3 = aabb.get_center()
					root3d.position = Vector3(-c.x * s, -aabb.position.y * s, -c.z * s)
					for m: MeshInstance3D in meshes:
						m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						m.visibility_range_end = 108.0

					skel = _find_skeleton(root3d)
					anim_p = _find_animation_player(root3d)
					if anim_p != null and not anim_p.get_animation_list().is_empty():
						var first_anim: String = anim_p.get_animation_list()[0]
						var anim_res: Animation = anim_p.get_animation(first_anim)
						if anim_res != null:
							anim_res.loop_mode = Animation.LOOP_LINEAR
						anim_p.play(first_anim)
						has_baked_anim = true
					elif skel != null:
						# Cache rigged bones for live procedural crystal pulse & swaying bloom animation!
						var bcount: int = mini(skel.get_bone_count(), 24)
						for bi: int in range(bcount):
							var rest_xf: Transform3D = skel.get_bone_rest(bi)
							bone_data.append({
								"idx": bi,
								"rest_rot": rest_xf.basis.orthonormalized().get_rotation_quaternion(),
								"rest_pos": rest_xf.origin,
								"phase": float(bi) * 1.15 + float(i) * 0.85,
								"is_root": skel.get_bone_parent(bi) == -1
							})
					pivot.add_child(root3d)
				else:
					root3d.queue_free()
					_build_fallback_pink_crystal(pivot)
			else:
				_build_fallback_pink_crystal(pivot)
		else:
			_build_fallback_pink_crystal(pivot)

		# Glowing mystical pink base energy halo so players spot the crystal clearly!
		area.add_child(_make_mesh(mesh_crystal_ring, mat_pink_glow, Vector3(0.0, 0.03, 0.0)))
		area.add_child(pivot)

		var col := CollisionShape3D.new()
		col.shape = shape_crystal
		col.position = Vector3(0.0, 1.10, 0.0)
		area.add_child(col)

		area.body_entered.connect(func(_body: Node3D) -> void:
			if area.monitoring:
				obstacle_hit.emit()
		)
		add_child(area)
		_crystal_pool.append({
			"area": area,
			"pivot": pivot,
			"skeleton": skel,
			"bones": bone_data,
			"has_baked_anim": has_baked_anim,
			"phase": float(i) * 1.7,
			"active": false
		})

func _build_fallback_pink_crystal(pivot: Node3D) -> void:
	var spike := CylinderMesh.new()
	spike.top_radius = 0.06
	spike.bottom_radius = 0.55
	spike.height = 2.45
	spike.radial_segments = 6
	pivot.add_child(_make_mesh(spike, mat_pink_glow, Vector3(0.0, 1.22, 0.0)))
	pivot.add_child(_make_mesh(spike, mat_pink_glow, Vector3(-0.42, 0.95, 0.15), Vector3(0.0, 0.0, 18.0)))
	pivot.add_child(_make_mesh(spike, mat_pink_glow, Vector3(0.42, 0.95, -0.15), Vector3(0.0, 0.0, -18.0)))

func _animate_active_crystals(t: float) -> void:
	for entry: Dictionary in _crystal_pool:
		if not bool(entry["active"]):
			continue
		var area: Area3D = entry["area"]
		if not is_instance_valid(area) or area.position.z < -105.0 or area.position.z > 12.0:
			continue
		var ph: float = float(entry["phase"])
		var pivot: Node3D = entry["pivot"]
		# Subtle living crystal breathing scale + shimmer rotation
		var pulse: float = 1.0 + sin(t * 3.4 + ph) * 0.045
		pivot.scale = Vector3(pulse, 1.0 + sin(t * 2.6 + ph) * 0.055, pulse)
		pivot.rotation.y = sin(t * 1.15 + ph) * 0.14

		# Drive rigged Skeleton3D bones smoothly if no baked AnimationPlayer clip exists
		if not bool(entry["has_baked_anim"]):
			var skel: Skeleton3D = entry["skeleton"]
			if skel != null:
				var bones: Array = entry["bones"]
				for bd: Dictionary in bones:
					var bi: int = int(bd["idx"])
					var bp: float = float(bd["phase"])
					var rest_q: Quaternion = bd["rest_rot"]
					if bool(bd["is_root"]):
						var q_root := Quaternion(Vector3.UP, sin(t * 1.4 + bp) * 0.08)
						skel.set_bone_pose_rotation(bi, (rest_q * q_root).normalized())
					else:
						var sway_x: float = sin(t * 3.1 + bp) * 0.14
						var sway_z: float = cos(t * 2.7 + bp) * 0.14
						var q_delta := Quaternion.from_euler(Vector3(sway_x, 0.0, sway_z))
						skel.set_bone_pose_rotation(bi, (rest_q * q_delta).normalized())

# ---------------------------------------------------------------------------
# 4. GENERIC GPU-INSTANCED BACKGROUND SCENERY ENGINE (1 Draw Call Per Asset!)
# ---------------------------------------------------------------------------
func _setup_scenery_glb_group(
	group_name: String,
	exact_paths: Array[String],
	keywords: Array[String],
	exclude_keywords: Array[String],
	pool_count: int,
	target_height: float,
	cull_far_dist: float,
	min_x: float,
	max_x: float,
	base_y: float,
	min_scale: float,
	max_scale: float,
	face_inward: bool
) -> void:
	var model_path: String = _find_asset_path(exact_paths, keywords, exclude_keywords)
	if model_path == "":
		return
	var res: Resource = load(model_path)
	if not (res is PackedScene):
		return
	var inst: Node = (res as PackedScene).instantiate()
	if not (inst is Node3D):
		return
	var root3d: Node3D = inst as Node3D
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root3d, meshes)
	if meshes.is_empty():
		root3d.queue_free()
		return

	var aabb: AABB = _compute_combined_aabb(root3d, meshes)
	var s: float = clampf(target_height / maxf(aabb.size.y, 0.01), 0.01, 500.0)
	var c: Vector3 = aabb.get_center()
	var norm_xf := Transform3D(
		Basis.from_scale(Vector3(s, s, s)),
		Vector3(-c.x * s, -aabb.position.y * s, -c.z * s)
	)

	var layers: Array[Dictionary] = []
	for m: MeshInstance3D in meshes:
		if m.mesh == null:
			continue
		var rel_xf: Transform3D = _compute_relative_transform(m, root3d)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m.mesh
		mm.instance_count = pool_count

		var mm_inst := MultiMeshInstance3D.new()
		mm_inst.multimesh = mm
		mm_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mm_inst.custom_aabb = AABB(Vector3(-45.0, -5.0, -165.0), Vector3(90.0, 38.0, 190.0))
		if m.material_override != null:
			mm_inst.material_override = m.material_override
		elif m.mesh.get_surface_count() == 1 and m.get_surface_override_material(0) != null:
			mm_inst.material_override = m.get_surface_override_material(0)
		add_child(mm_inst)
		layers.append({"mm": mm, "local_xf": norm_xf * rel_xf})

	root3d.queue_free()
	if not layers.is_empty():
		_register_scenery_group(group_name, layers, pool_count, cull_far_dist, min_x, max_x, base_y, min_scale, max_scale, face_inward)
		print("[TempleRun2] Loaded Scenery [", group_name, "] (GPU Instanced x", pool_count, "): ", model_path)

func _register_scenery_group(
	group_name: String,
	layers: Array[Dictionary],
	pool_count: int,
	cull_far_dist: float,
	min_x: float,
	max_x: float,
	base_y: float,
	min_scale: float,
	max_scale: float,
	face_inward: bool
) -> void:
	var slots: Array[Dictionary] = []
	var pair_count: int = maxi(1, pool_count / 2)
	var span_z: float = maxf(cull_far_dist + 26.0, 118.0)
	var z_step: float = span_z / float(pair_count)
	for i: int in range(pool_count):
		var side: float = -1.0 if (i % 2 == 0) else 1.0
		var pair_idx: int = i / 2
		var z_pos: float = 4.0 - float(pair_idx) * z_step + _rng.randf_range(-z_step * 0.22, z_step * 0.22)
		var yaw: float = (PI * 0.5 if side < 0.0 else -PI * 0.5) if face_inward else _rng.randf_range(0.0, TAU)
		slots.append({
			"side": side,
			"x": side * _rng.randf_range(min_x, max_x),
			"y": base_y,
			"z": z_pos,
			"scale": _rng.randf_range(min_scale, max_scale),
			"yaw": yaw,
			"tilt_x": 0.0 if face_inward else _rng.randf_range(-0.04, 0.04),
			"tilt_z": 0.0 if face_inward else _rng.randf_range(-0.04, 0.04)
		})

	var grp: Dictionary = {
		"name": group_name,
		"layers": layers,
		"slots": slots,
		"cull_far": cull_far_dist,
		"min_x": min_x,
		"max_x": max_x,
		"base_y": base_y,
		"min_scale": min_scale,
		"max_scale": max_scale,
		"face_inward": face_inward,
		"recycle_step": z_step * 0.5
	}
	_scenery_groups.append(grp)
	_sync_scenery_group(grp)

func _sync_all_scenery_groups() -> void:
	for grp: Dictionary in _scenery_groups:
		_sync_scenery_group(grp)

func _sync_scenery_group(grp: Dictionary) -> void:
	var layers: Array = grp["layers"]
	var slots: Array = grp["slots"]
	var far_limit: float = -float(grp["cull_far"]) * _cull_scale
	var active_cap: int = maxi(2, int(round(float(slots.size()) * _density_ratio)))

	# Compact ONLY visible slots into indices 0 .. vis_count-1 and set visible_instance_count!
	# Off-screen scenery instances now execute ZERO GPU vertex shaders!
	var vis_xforms: Array[Transform3D] = []
	for i: int in range(slots.size()):
		if i >= active_cap:
			break
		var slot: Dictionary = slots[i]
		var z_pos: float = float(slot["z"])
		if z_pos >= far_limit and z_pos <= CULL_NEAR_Z:
			var sc: float = float(slot["scale"])
			var b: Basis = Basis.from_euler(Vector3(float(slot["tilt_x"]), float(slot["yaw"]), float(slot["tilt_z"])))
			b = b.scaled(Vector3(sc, sc, sc))
			vis_xforms.append(Transform3D(b, Vector3(float(slot["x"]), float(slot["y"]), z_pos)))

	var vis_count: int = vis_xforms.size()
	for layer: Dictionary in layers:
		var mm: MultiMesh = layer["mm"]
		var local_xf: Transform3D = layer["local_xf"]
		mm.visible_instance_count = vis_count
		for vi: int in range(vis_count):
			mm.set_instance_transform(vi, vis_xforms[vi] * local_xf)

# ---------------------------------------------------------------------------
# 5. TRACK RESET, FAIR OBSTACLE SPAWNER & SMOOTH SCROLLING
# ---------------------------------------------------------------------------
func reset_track() -> void:
	for o: Area3D in obstacles:
		if is_instance_valid(o):
			o.queue_free()
	obstacles.clear()

	for c: Area3D in coins:
		if is_instance_valid(c):
			c.queue_free()
	coins.clear()

	for entry: Dictionary in _crystal_pool:
		entry["active"] = false
		var a: Area3D = entry["area"]
		if is_instance_valid(a):
			a.visible = false
			a.set_deferred("monitoring", false)
			a.position = Vector3(0.0, -40.0, 40.0)

	for entry: Dictionary in _fallen_tree_pool:
		entry["active"] = false
		var a: Area3D = entry["area"]
		if is_instance_valid(a):
			a.visible = false
			a.set_deferred("monitoring", false)
			a.position = Vector3(0.0, -40.0, 40.0)

	_spawned_index = 0
	for i: int in range(segments.size()):
		var z_pos: float = -float(i) * SEGMENT_LENGTH
		segments[i].position = Vector3(0.0, 0.0, z_pos)
		if i >= 2:
			_populate_segment(z_pos)

	for gi: int in range(gates.size()):
		if is_instance_valid(gates[gi]):
			gates[gi].position = Vector3(0.0, 0.0, -38.0 - float(gi) * GATE_SPACING)

	# Reset scenery slots cleanly
	for grp: Dictionary in _scenery_groups:
		var slots: Array = grp["slots"]
		var pair_count: int = maxi(1, slots.size() / 2)
		var span_z: float = maxf(float(grp["cull_far"]) + 26.0, 118.0)
		var z_step: float = span_z / float(pair_count)
		for i: int in range(slots.size()):
			var pair_idx: int = i / 2
			slots[i]["z"] = 4.0 - float(pair_idx) * z_step + _rng.randf_range(-z_step * 0.22, z_step * 0.22)
	_sync_all_scenery_groups()

func _try_activate_crystal_obstacle(lane: int, z_pos: float) -> bool:
	for entry: Dictionary in _crystal_pool:
		if not bool(entry["active"]):
			entry["active"] = true
			var a: Area3D = entry["area"]
			a.position = Vector3(float(lane) * LANE_WIDTH, 0.0, z_pos)
			a.visible = true
			a.monitoring = true
			return true
	return false

func _try_activate_fallen_tree_obstacle(lane: int, z_pos: float) -> bool:
	for entry: Dictionary in _fallen_tree_pool:
		if not bool(entry["active"]):
			entry["active"] = true
			var a: Area3D = entry["area"]
			var visual: Node3D = entry["visual"]
			# Place fallen tree leaning inward from the nearest outer temple curb!
			var side_sign: float = -1.0 if lane <= 0 else 1.0
			a.position = Vector3(float(lane) * LANE_WIDTH, 0.0, z_pos)
			if not _ancient_tree_meshes.is_empty():
				visual.position = Vector3(side_sign * 2.15, 0.35, 0.0)
				visual.rotation_degrees = Vector3(0.0, 0.0, -side_sign * 84.0)
			else:
				visual.position = Vector3.ZERO
				visual.rotation_degrees = Vector3.ZERO
			a.visible = true
			a.monitoring = true
			return true
	return false

func _populate_segment(z_center: float) -> void:
	_spawned_index += 1
	var blocked_lane: int = _rng.randi_range(-1, 1)
	var is_jumpable: bool = false

	# Periodically make an Ancient Tree fall onto the track as a fun jumpable obstacle!
	if _spawned_index >= 3 and (_spawned_index % 5 == 3):
		var edge_lane: int = -1 if _rng.randf() < 0.5 else 1
		if _try_activate_fallen_tree_obstacle(edge_lane, z_center):
			blocked_lane = edge_lane
			is_jumpable = true
		else:
			_spawn_basic_obstacle(blocked_lane, z_center, 0)
			is_jumpable = true
	else:
		var roll: float = _rng.randf()
		if roll < 0.34 and _try_activate_crystal_obstacle(blocked_lane, z_center):
			# Living Rigged Pink Crystal spire -> Dodge cleanly left/right
			is_jumpable = false
		elif roll < 0.62:
			_spawn_basic_obstacle(blocked_lane, z_center, 0) # Low hurdle (Jump)
			is_jumpable = true
		elif roll < 0.86:
			_spawn_basic_obstacle(blocked_lane, z_center, 1) # High arch beam (Slide)
			is_jumpable = false
		else:
			_spawn_basic_obstacle(blocked_lane, z_center, 2) # Carved monolith (Dodge)
			is_jumpable = false

	# Gentle optional second obstacle only later in run (after ~260m) with generous stagger (never traps!)
	if _spawned_index > 13 and _rng.randf() < 0.26:
		var other_lane: int = blocked_lane
		while other_lane == blocked_lane:
			other_lane = _rng.randi_range(-1, 1)
		if _rng.randf() < 0.45 and _try_activate_crystal_obstacle(other_lane, z_center - 8.5):
			pass
		else:
			_spawn_basic_obstacle(other_lane, z_center - 8.5, _rng.randi_range(0, 1))

	# Place gold coins cleanly along an open lane (or jump arc over jumpable obstacle!)
	var coin_lane: int = blocked_lane
	if not is_jumpable or _rng.randf() < 0.65:
		while coin_lane == blocked_lane:
			coin_lane = _rng.randi_range(-1, 1)
	for step: int in range(4):
		var cz: float = z_center + 4.8 - float(step) * 2.7
		var cy: float = 1.05
		if coin_lane == blocked_lane and is_jumpable:
			cy = 2.25 if (step == 1 or step == 2) else 1.50
		_spawn_coin(coin_lane, cy, cz)

func _spawn_basic_obstacle(lane: int, z_pos: float, kind: int) -> void:
	var area := Area3D.new()
	area.collision_layer = 4
	area.collision_mask = 2
	var x_pos: float = float(lane) * LANE_WIDTH
	var col := CollisionShape3D.new()

	match kind:
		0:
			area.position = Vector3(x_pos, 0.44, z_pos)
			area.add_child(_make_mesh(mesh_hurdle_body, mat_danger, Vector3(0.0, -0.04, 0.0)))
			area.add_child(_make_mesh(mesh_hurdle_glow, mat_ember, Vector3(0.0, 0.28, 0.0)))
			area.add_child(_make_mesh(mesh_hurdle_cap, mat_dark_stone, Vector3(-1.00, 0.0, 0.0)))
			area.add_child(_make_mesh(mesh_hurdle_cap, mat_dark_stone, Vector3(1.00, 0.0, 0.0)))
			col.shape = shape_hurdle
		1:
			area.position = Vector3(x_pos, 1.88, z_pos)
			area.add_child(_make_mesh(mesh_arch_beam, mat_wood_beam, Vector3(0.0, 0.0, 0.0)))
			area.add_child(_make_mesh(mesh_arch_trim, mat_ember, Vector3(0.0, -0.46, 0.0)))
			area.add_child(_make_mesh(mesh_arch_post, mat_carved_trim, Vector3(-1.10, -0.58, 0.0)))
			area.add_child(_make_mesh(mesh_arch_post, mat_carved_trim, Vector3(1.10, -0.58, 0.0)))
			col.shape = shape_arch
		_:
			area.position = Vector3(x_pos, 1.40, z_pos)
			area.add_child(_make_mesh(mesh_monolith_body, mat_dark_stone, Vector3(0.0, 0.0, 0.0)))
			area.add_child(_make_mesh(mesh_monolith_core, mat_ember, Vector3(0.0, 0.0, 0.0)))
			area.add_child(_make_mesh(mesh_monolith_cap, mat_carved_trim, Vector3(0.0, 1.44, 0.0)))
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

	# 1. Scroll & recycle temple floor segments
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

	# 2. Scroll & recycle Demon Temple Gates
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

	# 3. Scroll & recycle ALL GPU-instanced Scenery Groups (Trees, Bamboo, Rocks, Deities, Sakura)
	for grp: Dictionary in _scenery_groups:
		var slots: Array = grp["slots"]
		var far_z: float = 0.0
		for slot: Dictionary in slots:
			var nz: float = float(slot["z"]) + dz
			slot["z"] = nz
			if nz < far_z:
				far_z = nz
		var step: float = float(grp["recycle_step"])
		var min_x: float = float(grp["min_x"])
		var max_x: float = float(grp["max_x"])
		var min_sc: float = float(grp["min_scale"])
		var max_sc: float = float(grp["max_scale"])
		var face_in: bool = bool(grp["face_inward"])
		for slot: Dictionary in slots:
			if float(slot["z"]) > 15.0:
				var next_z: float = far_z - _rng.randf_range(step * 0.82, step * 1.18)
				slot["z"] = next_z
				far_z = next_z
				var side: float = float(slot["side"])
				slot["x"] = side * _rng.randf_range(min_x, max_x)
				slot["scale"] = _rng.randf_range(min_sc, max_sc)
				if not face_in:
					slot["yaw"] = _rng.randf_range(0.0, TAU)
		_sync_scenery_group(grp)

	# 4. Scroll & deactivate pooled Rigged Pink Crystals + Fallen Ancient Trees (0 allocations!)
	for entry: Dictionary in _crystal_pool:
		if bool(entry["active"]):
			var a: Area3D = entry["area"]
			a.position.z += dz
			if a.position.z > 10.0:
				entry["active"] = false
				a.visible = false
				a.monitoring = false
				a.position = Vector3(0.0, -40.0, 40.0)

	for entry: Dictionary in _fallen_tree_pool:
		if bool(entry["active"]):
			var a: Area3D = entry["area"]
			a.position.z += dz
			if a.position.z > 10.0:
				entry["active"] = false
				a.visible = false
				a.monitoring = false
				a.position = Vector3(0.0, -40.0, 40.0)

	# 5. Scroll basic obstacles & spinning coins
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
