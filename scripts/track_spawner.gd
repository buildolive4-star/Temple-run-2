extends Node3D

signal obstacle_hit
signal coin_collected
signal shield_collected
signal magnet_collected
signal boost_collected
signal multiplier_collected
signal environment_progress(loaded: int, total: int, label: String)

const SEGMENT_LENGTH: float = 20.0
const SEGMENT_COUNT: int = 6
const LANE_WIDTH: float = 2.7

const GATE_COUNT: int = 2
const GATE_SPACING: float = 96.0
const GATE_TARGET_WIDTH: float = 20.5

const HURDLE_POOL_SIZE: int = 5
const ARCH_POOL_SIZE: int = 5
const TORII_POOL_SIZE: int = 4
const FIRE_POOL_SIZE: int = 3
const CRYSTAL_POOL_SIZE: int = 3
const ANCIENT_OBS_POOL_SIZE: int = 2
const GOBLIN_POOL_SIZE: int = 3
const SHIELD_POOL_SIZE: int = 2
const MAGNET_POOL_SIZE: int = 2
const BOOST_POOL_SIZE: int = 2
const MULT_POOL_SIZE: int = 2
const COIN_POOL_SIZE: int = 32

const SEARCH_FOLDERS: Array[String] = [
	"res://",
	"res://processed/models",
	"res://Asset",
	"res://incoming/models"
]

var segments: Array[Node3D] = []
var segment_scenery_holders: Array[Node3D] = []
var scenery_meshes: Array[MeshInstance3D] = []
var mandir_meshes: Array[MeshInstance3D] = []
var gates: Array[Node3D] = []

# Intro one-by-one forest/temple pop-in props
var _intro_props: Array[Dictionary] = []
var _intro_active: bool = false
var _intro_elapsed: float = 0.0

# 100% pre-allocated ZERO-GC runtime pools
var _hurdle_pool: Array[Dictionary] = []        # Twisted Tree (STRAIGHT UPRIGHT Jumpable Tree!)
var _arch_pool: Array[Dictionary] = []          # Tree Arch (Slide Under!)
var _torii_pool: Array[Dictionary] = []         # Japanese Torii Gate (Swipe OR Jump!)
var _fire_pool: Array[Dictionary] = []          # Burning Chair (Jump OR Swipe — Clean Flames!)
var _crystal_pool: Array[Dictionary] = []       # Rigged Pink Crystal (Swipe Dodge!)
var _ancient_obs_pool: Array[Dictionary] = []   # Ancient Tree (STRAIGHT UPRIGHT Tall Tree — Swipe Dodge!)
var _goblin_pool: Array[Dictionary] = []        # BIG 2.35m Rigged Charging Goblin (Swipe Dodge!)
var _shield_pool: Array[Dictionary] = []        # Shield Powerup (caps_shild.glb)
var _magnet_pool: Array[Dictionary] = []        # Coin Magnet Powerup (magnet.glb)
var _boost_pool: Array[Dictionary] = []         # Turbo Speed Boost Powerup
var _mult_pool: Array[Dictionary] = []          # 2X Score & Coin Multiplier Powerup

# ALL 32 Spinning 3D Gold Coins rendered in ONE SINGLE GPU DRAW CALL via MultiMeshInstance3D!
var _coin_mmi: MultiMeshInstance3D
var _coin_mesh_xf: Transform3D = Transform3D.IDENTITY
var _coin_active: PackedByteArray = PackedByteArray()
var _coin_pos: PackedVector3Array = PackedVector3Array()
var _coin_rot: PackedFloat32Array = PackedFloat32Array()
var _hidden_xf := Transform3D(Basis.from_scale(Vector3(0.0001, 0.0001, 0.0001)), Vector3(0.0, -80.0, 80.0))

var _ancient_tree_meshes: Array[Dictionary] = []

var quality_mode: int = 1
var _scenery_vis_range: float = 92.0
var is_world_loaded: bool = false

var _load_step: int = 0
var _load_timer: float = 0.0
const TOTAL_LOAD_STEPS: int = 14

# Shared materials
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
var mat_slide_warn: StandardMaterial3D
var mat_torii_seal: StandardMaterial3D
var mat_shield_glow: StandardMaterial3D
var mat_magnet_glow: StandardMaterial3D
var mat_boost_glow: StandardMaterial3D
var mat_mult_glow: StandardMaterial3D
var mat_goblin_skin: StandardMaterial3D
var mat_goblin_ring: StandardMaterial3D

# Shared reusable meshes & batched segment ArrayMeshes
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
var mesh_mandir_plinth: BoxMesh

var _seg_carved_even: ArrayMesh
var _seg_carved_odd: ArrayMesh
var _seg_dark_even: ArrayMesh
var _seg_moss_both: ArrayMesh
var _seg_banks_both: ArrayMesh
var _seg_gold_inlays: ArrayMesh
var _seg_flames_even: ArrayMesh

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
var mesh_slide_warn_bar: BoxMesh
var mesh_torii_seal_bar: BoxMesh
var mesh_powerup_ring: TorusMesh
var mesh_powerup_beam: CylinderMesh

var _rng := RandomNumberGenerator.new()
var _spawned_index: int = 0
var _powerup_cycle: int = 0
var _anim_time: float = 0.0

func _ready() -> void:
	_rng.randomize()
	_create_materials()
	_create_shared_meshes()
	_bake_batched_segment_meshes()
	_build_track_pool()
	_build_initial_obstacle_pools()
	_build_coin_multimesh_pool()
	set_quality_mode(1)

func set_quality_mode(mode: int) -> void:
	quality_mode = clampi(mode, 0, 2)
	match quality_mode:
		0: _scenery_vis_range = 72.0
		1: _scenery_vis_range = 94.0
		_: _scenery_vis_range = 118.0
	if mat_stone_floor != null:
		mat_stone_floor.normal_enabled = (quality_mode >= 2 and mat_stone_floor.normal_texture != null)
	for mi: MeshInstance3D in scenery_meshes:
		if is_instance_valid(mi):
			mi.visibility_range_end = _scenery_vis_range
	var mandir_range: float = maxf(_scenery_vis_range, 122.0)
	for mi: MeshInstance3D in mandir_meshes:
		if is_instance_valid(mi):
			mi.visibility_range_end = mandir_range

func set_mode_theme(mode_id: int) -> void:
	match mode_id:
		1:
			mat_stone_floor.albedo_color = Color(0.84, 0.96, 0.80)
			mat_carved_trim.albedo_color = Color(0.76, 0.92, 0.72)
			mat_jungle_bank.albedo_color = Color(0.70, 1.0, 0.68)
			mat_moss_stone.albedo_color = Color(0.16, 0.48, 0.16)
			mat_gold_inlay.albedo_color = Color(0.42, 0.95, 0.56)
		2:
			mat_stone_floor.albedo_color = Color(0.92, 0.96, 1.0)
			mat_carved_trim.albedo_color = Color(0.86, 0.92, 1.0)
			mat_jungle_bank.albedo_color = Color(0.68, 0.86, 1.0)
			mat_moss_stone.albedo_color = Color(0.24, 0.58, 0.88)
			mat_gold_inlay.albedo_color = Color(0.32, 0.88, 1.0)
		_:
			mat_stone_floor.albedo_color = Color(1.0, 1.0, 1.0)
			mat_carved_trim.albedo_color = Color(1.0, 1.0, 1.0)
			mat_jungle_bank.albedo_color = Color(1.0, 1.0, 1.0)
			mat_moss_stone.albedo_color = Color(0.24, 0.36, 0.19)
			mat_gold_inlay.albedo_color = Color(0.84, 0.65, 0.24)

func trigger_intro_reveal() -> void:
	_intro_active = true
	_intro_elapsed = 0.0
	for item: Dictionary in _intro_props:
		var node: Node3D = item["node"]
		if is_instance_valid(node):
			var seg_idx: int = int(item["seg_idx"])
			var side_idx: int = int(item["side_idx"])
			# Stagger from far jungle down toward hero so everything blooms right along the aerial tour!
			item["delay"] = float(maxi(0, SEGMENT_COUNT - 1 - seg_idx)) * 0.22 + float(side_idx) * 0.10
			node.scale = Vector3(0.01, 0.01, 0.01)
	for gi: int in range(gates.size()):
		if is_instance_valid(gates[gi]):
			gates[gi].scale = Vector3(0.01, 0.01, 0.01)

func finish_intro_reveal_immediately() -> void:
	_intro_active = false
	for item: Dictionary in _intro_props:
		var node: Node3D = item["node"]
		if is_instance_valid(node):
			node.scale = item["base_scale"]
	for g: Node3D in gates:
		if is_instance_valid(g):
			g.scale = Vector3.ONE

func _update_intro_reveal(dt: float) -> void:
	if not _intro_active:
		return
	_intro_elapsed += dt
	var all_done: bool = true
	for item: Dictionary in _intro_props:
		var node: Node3D = item["node"]
		if not is_instance_valid(node):
			continue
		var d: float = float(item["delay"])
		var t: float = clampf((_intro_elapsed - d) / 0.52, 0.0, 1.0)
		if t < 1.0:
			all_done = false
		var ease_t: float = 1.0 - pow(1.0 - t, 3.0)
		var overshoot: float = 1.0 + sin(t * PI) * 0.08
		var bs: Vector3 = item["base_scale"]
		var s: float = maxf(0.01, ease_t * overshoot)
		node.scale = bs * s

	for gi: int in range(gates.size()):
		if is_instance_valid(gates[gi]):
			var gt: float = clampf((_intro_elapsed - 0.12 - float(gi) * 0.30) / 0.56, 0.0, 1.0)
			if gt < 1.0:
				all_done = false
			var ge: float = 1.0 - pow(1.0 - gt, 3.0)
			var gs: float = maxf(0.01, ge)
			gates[gi].scale = Vector3(gs, gs, gs)

	if all_done or _intro_elapsed >= 2.6:
		finish_intro_reveal_immediately()

func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)
	_anim_time += dt

	if _load_step < TOTAL_LOAD_STEPS:
		_load_timer += dt
		if _load_timer >= 0.025:
			_load_timer = 0.0
			_run_next_load_step()

	_update_intro_reveal(dt)
	_animate_active_crystals(_anim_time)
	_animate_active_fires(_anim_time)
	_animate_active_goblins(_anim_time)
	_animate_active_powerups(_anim_time, dt)

func _run_next_load_step() -> void:
	match _load_step:
		0:
			_upgrade_coin_multimesh_with_glb()
			environment_progress.emit(1, TOTAL_LOAD_STEPS, "3D Gold Coins")
		1:
			_upgrade_tree_arch_slide_pool()
			environment_progress.emit(2, TOTAL_LOAD_STEPS, "Tree Arch Obstacle")
		2:
			_upgrade_twisted_tree_jump_pool()
			environment_progress.emit(3, TOTAL_LOAD_STEPS, "Upright Twisted Trees")
		3:
			_setup_fire_animation_pool()
			environment_progress.emit(4, TOTAL_LOAD_STEPS, "Blazing Chair Obstacle")
		4:
			_upgrade_torii_gate_dodge_pool()
			environment_progress.emit(5, TOTAL_LOAD_STEPS, "Torii Gate Obstacle")
		5:
			_setup_goblin_obstacle_pool()
			environment_progress.emit(6, TOTAL_LOAD_STEPS, "Giant Rigged Goblin")
		6:
			_setup_powerup_pools()
			environment_progress.emit(7, TOTAL_LOAD_STEPS, "Shield, Magnet & Boosts")
		7:
			_setup_hindu_mandir_landmarks()
			environment_progress.emit(8, TOTAL_LOAD_STEPS, "Hindu Mandir")
		8:
			_setup_temple_gates()
			environment_progress.emit(9, TOTAL_LOAD_STEPS, "Demon Temple Gate")
		9:
			_setup_pink_crystal_pool()
			environment_progress.emit(10, TOTAL_LOAD_STEPS, "Rigged Pink Crystals")
		10:
			_setup_ancient_trees_and_upright_pool()
			environment_progress.emit(11, TOTAL_LOAD_STEPS, "Upright Ancient Trees")
		11:
			_attach_scenery_to_segments(
				["res://as01_bambusa_golden_bamboo (1)-reduced.glb", "res://processed/models/golden_bamboo.glb"],
				["bamboo", "bambusa"],
				[],
				[2, 4],
				7.6, 8.2, 10.6, -0.25, 0.88, 1.12, false, 1, true
			)
			environment_progress.emit(12, TOTAL_LOAD_STEPS, "Golden Bamboo")
		12:
			_attach_scenery_to_segments(
				["res://rock pile 3d model.glb", "res://processed/models/rock_pile.glb"],
				["rock pile", "rock"],
				[],
				[0, 2, 5],
				2.25, 6.8, 9.2, -0.28, 0.86, 1.18, false, 1, false
			)
			environment_progress.emit(13, TOTAL_LOAD_STEPS, "Temple Rocks")
		13:
			_attach_scenery_to_segments(
				["res://樱花树3d模型-reduced.glb", "res://processed/models/sakura_tree.glb"],
				["樱花", "sakura", "cherry"],
				[],
				[3],
				9.2, 10.2, 12.8, -0.35, 0.90, 1.12, false, 1, true
			)
			is_world_loaded = true
			reset_track()
			environment_progress.emit(14, TOTAL_LOAD_STEPS, "Jungle World Ready!")
	_load_step += 1

func _load_tex_safe(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Texture2D:
			return res as Texture2D
	return null

func _optimize_mesh_materials_mobile(mi: MeshInstance3D, force_alpha_scissor: bool) -> void:
	if mi.mesh == null:
		return
	var sc: int = mi.mesh.get_surface_count()
	for si: int in range(sc):
		var mat: Material = mi.get_surface_override_material(si)
		if mat == null:
			mat = mi.mesh.surface_get_material(si)
		if mat is BaseMaterial3D:
			var bm: BaseMaterial3D = mat as BaseMaterial3D
			if force_alpha_scissor and bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
				bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				bm.alpha_scissor_threshold = 0.48
			bm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _create_materials() -> void:
	var stone_albedo: Texture2D = _load_tex_safe("res://assets/textures/temple_stone_albedo.png")
	var stone_normal: Texture2D = _load_tex_safe("res://assets/textures/temple_stone_normal.png")
	var trim_albedo: Texture2D = _load_tex_safe("res://assets/textures/carved_trim_albedo.png")
	var jungle_albedo: Texture2D = _load_tex_safe("res://assets/textures/jungle_ground_albedo.png")

	mat_stone_floor = StandardMaterial3D.new()
	if stone_albedo != null:
		mat_stone_floor.albedo_texture = stone_albedo
	else:
		mat_stone_floor.albedo_color = Color(0.50, 0.43, 0.33)
	if stone_normal != null:
		mat_stone_floor.normal_texture = stone_normal
		mat_stone_floor.normal_scale = 1.05
		mat_stone_floor.normal_enabled = false
	mat_stone_floor.roughness = 0.74
	mat_stone_floor.uv1_scale = Vector3(1.5, 3.0, 1.0)
	mat_stone_floor.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	mat_carved_trim = StandardMaterial3D.new()
	if trim_albedo != null:
		mat_carved_trim.albedo_texture = trim_albedo
	else:
		mat_carved_trim.albedo_color = Color(0.56, 0.45, 0.30)
	mat_carved_trim.roughness = 0.68
	mat_carved_trim.uv1_scale = Vector3(1.0, 2.0, 1.0)
	mat_carved_trim.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	mat_dark_stone = StandardMaterial3D.new()
	mat_dark_stone.albedo_color = Color(0.24, 0.22, 0.19)
	mat_dark_stone.roughness = 0.90

	mat_moss_stone = StandardMaterial3D.new()
	mat_moss_stone.albedo_color = Color(0.24, 0.36, 0.19)
	mat_moss_stone.roughness = 0.88

	mat_jungle_bank = StandardMaterial3D.new()
	if jungle_albedo != null:
		mat_jungle_bank.albedo_texture = jungle_albedo
	else:
		mat_jungle_bank.albedo_color = Color(0.18, 0.32, 0.12)
	mat_jungle_bank.roughness = 0.95
	mat_jungle_bank.uv1_scale = Vector3(5.0, 4.0, 1.0)
	mat_jungle_bank.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	mat_gold_inlay = StandardMaterial3D.new()
	mat_gold_inlay.albedo_color = Color(0.84, 0.65, 0.24)
	mat_gold_inlay.metallic = 0.55
	mat_gold_inlay.roughness = 0.35

	mat_wood_beam = StandardMaterial3D.new()
	mat_wood_beam.albedo_color = Color(0.40, 0.25, 0.14)
	mat_wood_beam.roughness = 0.84

	mat_danger = StandardMaterial3D.new()
	mat_danger.albedo_color = Color(0.45, 0.19, 0.14)
	mat_danger.roughness = 0.72

	mat_ember = StandardMaterial3D.new()
	mat_ember.albedo_color = Color(1.0, 0.44, 0.08)
	mat_ember.emission_enabled = true
	mat_ember.emission = Color(1.0, 0.38, 0.06)
	mat_ember.emission_energy_multiplier = 1.65

	mat_pink_glow = StandardMaterial3D.new()
	mat_pink_glow.albedo_color = Color(1.0, 0.28, 0.76, 0.55)
	mat_pink_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_pink_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	mat_slide_warn = StandardMaterial3D.new()
	mat_slide_warn.albedo_color = Color(0.18, 0.88, 0.96, 0.55)
	mat_slide_warn.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_slide_warn.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	mat_torii_seal = StandardMaterial3D.new()
	mat_torii_seal.albedo_color = Color(0.98, 0.18, 0.14, 0.78)
	mat_torii_seal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_torii_seal.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	mat_shield_glow = StandardMaterial3D.new()
	mat_shield_glow.albedo_color = Color(0.20, 0.92, 1.0, 0.78)
	mat_shield_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_shield_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	mat_magnet_glow = StandardMaterial3D.new()
	mat_magnet_glow.albedo_color = Color(1.0, 0.32, 0.76, 0.78)
	mat_magnet_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_magnet_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	mat_boost_glow = StandardMaterial3D.new()
	mat_boost_glow.albedo_color = Color(1.0, 0.60, 0.08, 0.84)
	mat_boost_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_boost_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	mat_mult_glow = StandardMaterial3D.new()
	mat_mult_glow.albedo_color = Color(0.22, 0.98, 0.52, 0.84)
	mat_mult_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_mult_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	mat_goblin_skin = StandardMaterial3D.new()
	mat_goblin_skin.albedo_color = Color(0.28, 0.64, 0.22)
	mat_goblin_skin.roughness = 0.65

	mat_goblin_ring = StandardMaterial3D.new()
	mat_goblin_ring.albedo_color = Color(1.0, 0.22, 0.14, 0.62)
	mat_goblin_ring.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_goblin_ring.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	mat_gold_coin = StandardMaterial3D.new()
	mat_gold_coin.albedo_color = Color(1.0, 0.82, 0.18)
	mat_gold_coin.metallic = 0.80
	mat_gold_coin.roughness = 0.24
	mat_gold_coin.emission_enabled = true
	mat_gold_coin.emission = Color(0.95, 0.68, 0.10)
	mat_gold_coin.emission_energy_multiplier = 0.55

	mat_flame = StandardMaterial3D.new()
	mat_flame.albedo_color = Color(1.0, 0.68, 0.16)
	mat_flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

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
	mesh_brazier_bowl.radial_segments = 8
	mesh_brazier_bowl.rings = 1

	mesh_flame_orb = SphereMesh.new()
	mesh_flame_orb.radius = 0.34
	mesh_flame_orb.height = 0.72
	mesh_flame_orb.radial_segments = 8
	mesh_flame_orb.rings = 5

	mesh_mandir_plinth = BoxMesh.new()
	mesh_mandir_plinth.size = Vector3(7.0, 0.95, 7.0)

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
	mesh_monolith_body.size = Vector3(1.75, 2.10, 0.96)

	mesh_monolith_core = BoxMesh.new()
	mesh_monolith_core.size = Vector3(0.42, 1.75, 1.02)

	mesh_monolith_cap = BoxMesh.new()
	mesh_monolith_cap.size = Vector3(2.05, 0.34, 1.16)

	mesh_coin = CylinderMesh.new()
	mesh_coin.top_radius = 0.42
	mesh_coin.bottom_radius = 0.42
	mesh_coin.height = 0.14
	mesh_coin.radial_segments = 12
	mesh_coin.rings = 1

	mesh_crystal_ring = CylinderMesh.new()
	mesh_crystal_ring.top_radius = 0.98
	mesh_crystal_ring.bottom_radius = 1.04
	mesh_crystal_ring.height = 0.04
	mesh_crystal_ring.radial_segments = 14
	mesh_crystal_ring.rings = 1

	mesh_slide_warn_bar = BoxMesh.new()
	mesh_slide_warn_bar.size = Vector3(2.25, 0.035, 0.55)

	mesh_torii_seal_bar = BoxMesh.new()
	mesh_torii_seal_bar.size = Vector3(1.95, 0.14, 0.14)

	mesh_powerup_ring = TorusMesh.new()
	mesh_powerup_ring.inner_radius = 0.78
	mesh_powerup_ring.outer_radius = 0.92
	mesh_powerup_ring.rings = 16
	mesh_powerup_ring.ring_segments = 6

	mesh_powerup_beam = CylinderMesh.new()
	mesh_powerup_beam.top_radius = 0.14
	mesh_powerup_beam.bottom_radius = 0.48
	mesh_powerup_beam.height = 4.2
	mesh_powerup_beam.radial_segments = 10
	mesh_powerup_beam.rings = 1

func _merge_parts(parts: Array[Dictionary]) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part: Dictionary in parts:
		var m: Mesh = part["mesh"]
		var xf: Transform3D = part["xf"]
		st.append_from(m, 0, xf)
	return st.commit()

func _bake_batched_segment_meshes() -> void:
	var carved_odd_parts: Array[Dictionary] = []
	var carved_even_parts: Array[Dictionary] = []
	var dark_even_parts: Array[Dictionary] = []
	var moss_parts: Array[Dictionary] = []
	var bank_parts: Array[Dictionary] = []
	var flame_parts: Array[Dictionary] = []

	for side: float in [-1.0, 1.0]:
		var curb_xf := Transform3D(Basis.IDENTITY, Vector3(side * 5.32, 0.14, 0.0))
		carved_odd_parts.append({"mesh": mesh_curb_base, "xf": curb_xf})
		carved_even_parts.append({"mesh": mesh_curb_base, "xf": curb_xf})
		moss_parts.append({"mesh": mesh_curb_cap, "xf": Transform3D(Basis.IDENTITY, Vector3(side * 5.20, 0.94, 0.0))})
		bank_parts.append({
			"mesh": mesh_jungle_bank,
			"xf": Transform3D(Basis.from_euler(Vector3(0.0, 0.0, deg_to_rad(side * 3.5))), Vector3(side * 18.6, -0.58, 0.0))
		})
		var px: float = side * 5.45
		carved_even_parts.append({"mesh": mesh_pillar_shaft, "xf": Transform3D(Basis.IDENTITY, Vector3(px, 2.45, 0.0))})
		dark_even_parts.append({"mesh": mesh_pillar_base, "xf": Transform3D(Basis.IDENTITY, Vector3(px, 0.38, 0.0))})
		dark_even_parts.append({"mesh": mesh_pillar_cap, "xf": Transform3D(Basis.IDENTITY, Vector3(px, 4.42, 0.0))})
		dark_even_parts.append({"mesh": mesh_brazier_bowl, "xf": Transform3D(Basis.IDENTITY, Vector3(px, 4.78, 0.0))})
		flame_parts.append({"mesh": mesh_flame_orb, "xf": Transform3D(Basis.IDENTITY, Vector3(px, 5.18, 0.0))})

	var gold_parts: Array[Dictionary] = []
	for div_x: float in [-1.35, 1.35]:
		gold_parts.append({"mesh": mesh_lane_strip, "xf": Transform3D(Basis.IDENTITY, Vector3(div_x, 0.012, 0.0))})
	for mz: float in [-6.5, 0.0, 6.5]:
		gold_parts.append({
			"mesh": mesh_center_medallion,
			"xf": Transform3D(Basis.from_euler(Vector3(0.0, deg_to_rad(45.0), 0.0)), Vector3(0.0, 0.014, mz))
		})

	_seg_carved_odd = _merge_parts(carved_odd_parts)
	_seg_carved_even = _merge_parts(carved_even_parts)
	_seg_dark_even = _merge_parts(dark_even_parts)
	_seg_moss_both = _merge_parts(moss_parts)
	_seg_banks_both = _merge_parts(bank_parts)
	_seg_gold_inlays = _merge_parts(gold_parts)
	_seg_flames_even = _merge_parts(flame_parts)

func _make_mesh(mesh_res: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh_res
	mi.material_override = mat
	mi.position = pos
	if rot_deg != Vector3.ZERO:
		mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _clear_children(node: Node) -> void:
	for child: Node in node.get_children():
		node.remove_child(child)
		child.queue_free()

func _build_track_pool() -> void:
	for i: int in range(SEGMENT_COUNT):
		var seg: Node3D = _create_temple_segment(i)
		add_child(seg)
		segments.append(seg)

func _create_temple_segment(seg_index: int) -> Node3D:
	var root := Node3D.new()
	root.add_child(_make_mesh(mesh_road, mat_stone_floor, Vector3(0.0, -0.4, 0.0)))
	root.add_child(_make_mesh(_seg_moss_both, mat_moss_stone, Vector3.ZERO))
	root.add_child(_make_mesh(_seg_banks_both, mat_jungle_bank, Vector3.ZERO))
	root.add_child(_make_mesh(_seg_gold_inlays, mat_gold_inlay, Vector3.ZERO))

	if seg_index % 2 == 0:
		root.add_child(_make_mesh(_seg_carved_even, mat_carved_trim, Vector3.ZERO))
		root.add_child(_make_mesh(_seg_dark_even, mat_dark_stone, Vector3.ZERO))
		root.add_child(_make_mesh(_seg_flames_even, mat_flame, Vector3.ZERO))
	else:
		root.add_child(_make_mesh(_seg_carved_odd, mat_carved_trim, Vector3.ZERO))

	var holder := Node3D.new()
	root.add_child(holder)
	segment_scenery_holders.append(holder)
	return root

func _build_initial_obstacle_pools() -> void:
	for i: int in range(HURDLE_POOL_SIZE):
		var n := Node3D.new()
		n.visible = false
		n.position = Vector3(0.0, -40.0, 40.0)
		var visual := Node3D.new()
		visual.add_child(_make_mesh(mesh_hurdle_body, mat_danger, Vector3(0.0, 0.40, 0.0)))
		visual.add_child(_make_mesh(mesh_hurdle_glow, mat_ember, Vector3(0.0, 0.72, 0.0)))
		visual.add_child(_make_mesh(mesh_hurdle_cap, mat_dark_stone, Vector3(-1.00, 0.44, 0.0)))
		visual.add_child(_make_mesh(mesh_hurdle_cap, mat_dark_stone, Vector3(1.00, 0.44, 0.0)))
		n.add_child(visual)
		add_child(n)
		_hurdle_pool.append({"node": n, "visual": visual, "active": false})

	for i: int in range(ARCH_POOL_SIZE):
		var n := Node3D.new()
		n.visible = false
		n.position = Vector3(0.0, -40.0, 40.0)
		var visual := Node3D.new()
		visual.add_child(_make_mesh(mesh_arch_beam, mat_wood_beam, Vector3(0.0, 1.88, 0.0)))
		visual.add_child(_make_mesh(mesh_arch_trim, mat_ember, Vector3(0.0, 1.42, 0.0)))
		visual.add_child(_make_mesh(mesh_arch_post, mat_carved_trim, Vector3(-1.10, 1.30, 0.0)))
		visual.add_child(_make_mesh(mesh_arch_post, mat_carved_trim, Vector3(1.10, 1.30, 0.0)))
		n.add_child(visual)
		add_child(n)
		_arch_pool.append({"node": n, "visual": visual, "active": false})

	for i: int in range(TORII_POOL_SIZE):
		var n := Node3D.new()
		n.visible = false
		n.position = Vector3(0.0, -40.0, 40.0)
		var visual := Node3D.new()
		visual.add_child(_make_mesh(mesh_monolith_body, mat_dark_stone, Vector3(0.0, 1.05, 0.0)))
		visual.add_child(_make_mesh(mesh_monolith_core, mat_ember, Vector3(0.0, 1.05, 0.0)))
		visual.add_child(_make_mesh(mesh_monolith_cap, mat_carved_trim, Vector3(0.0, 2.20, 0.0)))
		n.add_child(visual)
		add_child(n)
		_torii_pool.append({"node": n, "visual": visual, "active": false})

func _build_coin_multimesh_pool() -> void:
	_coin_active.resize(COIN_POOL_SIZE)
	_coin_pos.resize(COIN_POOL_SIZE)
	_coin_rot.resize(COIN_POOL_SIZE)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh_coin
	mm.instance_count = COIN_POOL_SIZE
	_coin_mesh_xf = Transform3D(Basis.from_euler(Vector3(deg_to_rad(90.0), 0.0, 0.0)), Vector3.ZERO)

	for i: int in range(COIN_POOL_SIZE):
		_coin_active[i] = 0
		_coin_pos[i] = Vector3(0.0, -80.0, 80.0)
		_coin_rot[i] = 0.0
		mm.set_instance_transform(i, _hidden_xf)

	_coin_mmi = MultiMeshInstance3D.new()
	_coin_mmi.multimesh = mm
	_coin_mmi.material_override = mat_gold_coin
	_coin_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_coin_mmi.extra_cull_margin = 160.0
	add_child(_coin_mmi)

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

func _collect_animation_players(node: Node, out_list: Array[AnimationPlayer]) -> void:
	if node is AnimationPlayer:
		out_list.append(node as AnimationPlayer)
	for child: Node in node.get_children():
		_collect_animation_players(child, out_list)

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

func _extract_normalized_meshes(model_path: String, target_height: float, center_y: bool = false, force_alpha_scissor: bool = false) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if model_path == "":
		return result
	var res: Resource = load(model_path)
	if not (res is PackedScene):
		return result
	var inst: Node = (res as PackedScene).instantiate()
	if not (inst is Node3D):
		return result
	var root3d: Node3D = inst as Node3D
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root3d, meshes)
	if meshes.is_empty():
		root3d.queue_free()
		return result

	var aabb: AABB = _compute_combined_aabb(root3d, meshes)
	var s: float = clampf(target_height / maxf(aabb.size.y, 0.01), 0.01, 500.0)
	var c: Vector3 = aabb.get_center()
	var y_shift: float = -c.y * s if center_y else -aabb.position.y * s
	var norm_xf := Transform3D(
		Basis.from_scale(Vector3(s, s, s)),
		Vector3(-c.x * s, y_shift, -c.z * s)
	)
	for m: MeshInstance3D in meshes:
		if m.mesh == null:
			continue
		_optimize_mesh_materials_mobile(m, force_alpha_scissor)
		var rel_xf: Transform3D = _compute_relative_transform(m, root3d)
		var override_mat: Material = m.material_override
		if override_mat == null and m.mesh.get_surface_count() == 1:
			override_mat = m.get_surface_override_material(0)
		result.append({
			"mesh": m.mesh,
			"mat": override_mat,
			"local_xf": norm_xf * rel_xf,
			"aabb_size": aabb.size * s
		})
	root3d.queue_free()
	return result

func _attach_mesh_entries(parent: Node3D, mesh_set: Array[Dictionary], vis_range: float = 94.0) -> void:
	for md: Dictionary in mesh_set:
		var mi := MeshInstance3D.new()
		mi.mesh = md["mesh"]
		if md["mat"] != null:
			mi.material_override = md["mat"]
		mi.transform = md["local_xf"]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = vis_range
		parent.add_child(mi)

# ---------------------------------------------------------------------------
# 1. 3D STYLIZED GOLD COIN MULTIMESH
# ---------------------------------------------------------------------------
func _upgrade_coin_multimesh_with_glb() -> void:
	var coin_path: String = _find_asset_path(
		["res://stylized_coin.glb", "res://processed/models/stylized_coin.glb"],
		["stylized_coin", "coin"]
	)
	if coin_path == "":
		return
	var coin_meshes: Array[Dictionary] = _extract_normalized_meshes(coin_path, 0.90, true, false)
	if coin_meshes.is_empty():
		return
	var md: Dictionary = coin_meshes[0]
	_coin_mmi.multimesh.mesh = md["mesh"]
	_coin_mmi.material_override = md["mat"]
	_coin_mesh_xf = md["local_xf"]

# ---------------------------------------------------------------------------
# 2. TREE ARCH SLIDE-UNDER OBSTACLE
# ---------------------------------------------------------------------------
func _upgrade_tree_arch_slide_pool() -> void:
	var arch_path: String = _find_asset_path(
		["res://tree arch 3d model-reduced.glb", "res://processed/models/tree_arch.glb"],
		["tree arch", "tree_arch"]
	)
	if arch_path == "":
		return
	var raw_meshes: Array[Dictionary] = _extract_normalized_meshes(arch_path, 1.95, false, true)
	if raw_meshes.is_empty():
		return

	var sz: Vector3 = raw_meshes[0]["aabb_size"]
	var rotate_90: bool = sz.z > sz.x * 1.12
	var span_w: float = sz.z if rotate_90 else sz.x
	var width_fix: float = clampf(3.05 / maxf(span_w, 0.25), 0.72, 1.25)

	for entry: Dictionary in _arch_pool:
		var visual: Node3D = entry["visual"]
		_clear_children(visual)
		visual.add_child(_make_mesh(mesh_slide_warn_bar, mat_slide_warn, Vector3(0.0, 0.025, 0.0)))
		var holder := Node3D.new()
		if rotate_90:
			holder.rotation_degrees.y = 90.0
		holder.scale = Vector3(width_fix, 1.06, width_fix)
		holder.position = Vector3(0.0, -0.04, 0.0)
		_attach_mesh_entries(holder, raw_meshes, 94.0)
		visual.add_child(holder)

# ---------------------------------------------------------------------------
# 3. TWISTED TREE OBSTACLE — STANDING 100% STRAIGHT UPRIGHT (Jump Over OR Swipe!)
# ---------------------------------------------------------------------------
func _upgrade_twisted_tree_jump_pool() -> void:
	var twist_path: String = _find_asset_path(
		["res://twisted tree 3d model-reduced.glb", "res://processed/models/twisted_tree.glb"],
		["twisted tree", "twisted_tree", "twisted"]
	)
	if twist_path == "":
		return
	# Stands 100% STRAIGHT UPRIGHT (compact 1.22m jumpable bonsai/gnarled tree!)
	var raw_meshes: Array[Dictionary] = _extract_normalized_meshes(twist_path, 1.22, false, true)
	if raw_meshes.is_empty():
		return

	for entry: Dictionary in _hurdle_pool:
		var visual: Node3D = entry["visual"]
		_clear_children(visual)
		var holder := Node3D.new()
		holder.rotation_degrees = Vector3.ZERO
		holder.scale = Vector3.ONE
		holder.position = Vector3(0.0, -0.04, 0.0)
		_attach_mesh_entries(holder, raw_meshes, 92.0)
		visual.add_child(holder)

# ---------------------------------------------------------------------------
# 4. BURNING CHAIR JUMP-OR-SWIPE OBSTACLE (No Giant Smoke Cloud!)
# ---------------------------------------------------------------------------
func _setup_fire_animation_pool() -> void:
	var fire_path: String = _find_asset_path(
		["res://fire_animation.glb", "res://processed/models/fire_animation.glb"],
		["fire_animation", "fire"]
	)
	var packed_fire: PackedScene = null
	if fire_path != "":
		var res: Resource = load(fire_path)
		if res is PackedScene:
			packed_fire = res as PackedScene

	for i: int in range(FIRE_POOL_SIZE):
		var root := Node3D.new()
		root.visible = false
		root.position = Vector3(0.0, -40.0, 40.0)

		var pivot := Node3D.new()
		var anim_players: Array[AnimationPlayer] = []
		var skel: Skeleton3D = null
		var bone_data: Array[Dictionary] = []
		var has_baked_anim: bool = false

		if packed_fire != null:
			var inst: Node = packed_fire.instantiate()
			if inst is Node3D:
				var root3d: Node3D = inst as Node3D
				_strip_collisions(root3d)
				var all_meshes: Array[MeshInstance3D] = []
				_collect_meshes(root3d, all_meshes)

				var core_meshes: Array[MeshInstance3D] = []
				var visible_meshes: Array[MeshInstance3D] = []
				for m: MeshInstance3D in all_meshes:
					var mlow: String = m.name.to_lower()
					if mlow.begins_with("plane"):
						m.visible = false
						continue
					if mlow.contains("sphere"):
						var keep_tight_flame: bool = (
							mlow.contains("015") or mlow.contains("014") or mlow.contains("013") or mlow.contains("012")
						)
						if not keep_tight_flame:
							m.visible = false
							continue
					else:
						core_meshes.append(m)
					m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					m.visibility_range_end = 92.0
					visible_meshes.append(m)

				var ref_meshes: Array[MeshInstance3D] = core_meshes if not core_meshes.is_empty() else visible_meshes
				if not ref_meshes.is_empty():
					var core_aabb: AABB = _compute_combined_aabb(root3d, ref_meshes)
					var s_h: float = 1.15 / maxf(core_aabb.size.y, 0.01)
					var horiz_max: float = maxf(core_aabb.size.x, core_aabb.size.z)
					var s_w: float = 1.45 / maxf(horiz_max, 0.01)
					var s: float = clampf(minf(s_h, s_w), 0.01, 500.0)
					root3d.scale = Vector3(s, s, s)
					var c: Vector3 = core_aabb.get_center()
					root3d.position = Vector3(-c.x * s, -core_aabb.position.y * s, -c.z * s)

					_collect_animation_players(root3d, anim_players)
					for ap: AnimationPlayer in anim_players:
						var anims: PackedStringArray = ap.get_animation_list()
						if not anims.is_empty():
							var first_anim: String = anims[0]
							var anim_res: Animation = ap.get_animation(first_anim)
							if anim_res != null:
								anim_res.loop_mode = Animation.LOOP_LINEAR
							ap.speed_scale = 1.25
							ap.play(first_anim)
							ap.pause()
							has_baked_anim = true

					skel = _find_skeleton(root3d)
					pivot.add_child(root3d)
					pivot.add_child(_make_mesh(mesh_flame_orb, mat_ember, Vector3(0.0, 0.92, 0.0)))
				else:
					root3d.queue_free()
					_build_fallback_fire(pivot)
			else:
				_build_fallback_fire(pivot)
		else:
			_build_fallback_fire(pivot)

		root.add_child(pivot)
		add_child(root)
		_fire_pool.append({
			"node": root,
			"pivot": pivot,
			"anim_players": anim_players,
			"skeleton": skel,
			"bones": bone_data,
			"has_baked_anim": has_baked_anim,
			"phase": float(i) * 1.9,
			"active": false
		})

func _build_fallback_fire(pivot: Node3D) -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.08
	cone.bottom_radius = 0.56
	cone.height = 1.15
	cone.radial_segments = 8
	pivot.add_child(_make_mesh(cone, mat_ember, Vector3(0.0, 0.58, 0.0)))

func _set_fire_entry_playing(entry: Dictionary, playing: bool) -> void:
	var aps: Array = entry["anim_players"]
	for ap_var: Variant in aps:
		if ap_var is AnimationPlayer:
			var ap: AnimationPlayer = ap_var as AnimationPlayer
			if playing:
				var anims: PackedStringArray = ap.get_animation_list()
				if not anims.is_empty() and not ap.is_playing():
					ap.play(anims[0])
			else:
				if ap.is_playing():
					ap.pause()

func _animate_active_fires(t: float) -> void:
	for entry: Dictionary in _fire_pool:
		if not bool(entry["active"]):
			continue
		var n: Node3D = entry["node"]
		if not is_instance_valid(n) or n.position.z < -56.0 or n.position.z > 8.0:
			continue
		var ph: float = float(entry["phase"])
		var pivot: Node3D = entry["pivot"]
		var flicker_y: float = 1.0 + sin(t * 10.5 + ph) * 0.05
		var flicker_xz: float = 1.0 + sin(t * 8.5 + ph + 1.2) * 0.035
		pivot.scale = Vector3(flicker_xz, flicker_y, flicker_xz)

# ---------------------------------------------------------------------------
# 5. JAPANESE TORII GATE (SWIPE LEFT/RIGHT OR JUMP OVER!)
# ---------------------------------------------------------------------------
func _upgrade_torii_gate_dodge_pool() -> void:
	var torii_path: String = _find_asset_path(
		["res://japanese_tori_gate (1).glb", "res://processed/models/japanese_tori_gate.glb"],
		["tori", "torii", "japanese"]
	)
	if torii_path == "":
		return
	var raw_meshes: Array[Dictionary] = _extract_normalized_meshes(torii_path, 2.05, false, false)
	if raw_meshes.is_empty():
		return

	var sz: Vector3 = raw_meshes[0]["aabb_size"]
	var rotate_90: bool = sz.z > sz.x * 1.12
	var span_w: float = sz.z if rotate_90 else sz.x
	var fit_scale: float = clampf(2.70 / maxf(span_w, 0.25), 0.70, 1.30)

	for entry: Dictionary in _torii_pool:
		var visual: Node3D = entry["visual"]
		_clear_children(visual)
		visual.add_child(_make_mesh(mesh_torii_seal_bar, mat_torii_seal, Vector3(0.0, 0.68, 0.0)))
		var holder := Node3D.new()
		if rotate_90:
			holder.rotation_degrees.y = 90.0
		holder.scale = Vector3(fit_scale, fit_scale, fit_scale)
		_attach_mesh_entries(holder, raw_meshes, 94.0)
		visual.add_child(holder)

# ---------------------------------------------------------------------------
# 6. BIG 2.35M RIGGED RUNNING FANTASY GOBLIN OBSTACLE
# ---------------------------------------------------------------------------
func _setup_goblin_obstacle_pool() -> void:
	var goblin_path: String = _find_asset_path(
		["res://fantasy goblin 3d model_Clone1-reduced.glb", "res://processed/models/fantasy_goblin.glb"],
		["goblin"]
	)
	var packed_goblin: PackedScene = null
	if goblin_path != "":
		var res: Resource = load(goblin_path)
		if res is PackedScene:
			packed_goblin = res as PackedScene

	for i: int in range(GOBLIN_POOL_SIZE):
		var root := Node3D.new()
		root.visible = false
		root.position = Vector3(0.0, -40.0, 40.0)

		var pivot := Node3D.new()
		var skel: Skeleton3D = null
		var bone_map: Dictionary = {}
		var rest_rot: Dictionary = {}
		var inv_rest: Dictionary = {}
		var has_baked_anim: bool = false

		if packed_goblin != null:
			var inst: Node = packed_goblin.instantiate()
			if inst is Node3D:
				var root3d: Node3D = inst as Node3D
				_strip_collisions(root3d)
				var meshes: Array[MeshInstance3D] = []
				_collect_meshes(root3d, meshes)
				if not meshes.is_empty():
					var aabb: AABB = _compute_combined_aabb(root3d, meshes)
					# BIG, IMPOSING 2.35m tall Giant Goblin!
					var s: float = clampf(2.35 / maxf(aabb.size.y, 0.01), 0.005, 500.0)
					root3d.scale = Vector3(s, s, s)
					var c: Vector3 = aabb.get_center()
					root3d.position = Vector3(-c.x * s, -aabb.position.y * s, -c.z * s)
					root3d.rotation_degrees.y = 0.0
					for m: MeshInstance3D in meshes:
						m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						m.visibility_range_end = 96.0

					skel = _find_skeleton(root3d)
					var anim_p: AnimationPlayer = _find_animation_player(root3d)
					if anim_p != null and not anim_p.get_animation_list().is_empty():
						var first_anim: String = anim_p.get_animation_list()[0]
						var anim_res: Animation = anim_p.get_animation(first_anim)
						if anim_res != null:
							anim_res.loop_mode = Animation.LOOP_LINEAR
						anim_p.play(first_anim)
						has_baked_anim = true
					elif skel != null:
						var bcount: int = skel.get_bone_count()
						for bi: int in range(bcount):
							var low: String = skel.get_bone_name(bi).to_lower()
							var k: String = ""
							var is_l: bool = low.contains("left") or low.begins_with("l_") or low.ends_with("_l") or low.ends_with(".l")
							var is_r: bool = low.contains("right") or low.begins_with("r_") or low.ends_with("_r") or low.ends_with(".r")
							if is_l and (low.contains("upleg") or low.contains("thigh") or low.contains("upperleg")):
								k = "l_thigh"
							elif is_r and (low.contains("upleg") or low.contains("thigh") or low.contains("upperleg")):
								k = "r_thigh"
							elif is_l and (low.contains("calf") or low.contains("shin") or (low.contains("leg") and not low.contains("up"))):
								k = "l_calf"
							elif is_r and (low.contains("calf") or low.contains("shin") or (low.contains("leg") and not low.contains("up"))):
								k = "r_calf"
							elif is_l and low.contains("forearm"):
								k = "l_forearm"
							elif is_r and low.contains("forearm"):
								k = "r_forearm"
							elif is_l and low.contains("arm") and not low.contains("fore"):
								k = "l_arm"
							elif is_r and low.contains("arm") and not low.contains("fore"):
								k = "r_arm"
							elif low.contains("head") and not low.contains("top") and not bone_map.has("head"):
								k = "head"
							elif low.contains("spine") and not bone_map.has("spine"):
								k = "spine"
							if k != "" and not bone_map.has(k):
								bone_map[k] = bi
								var rxf: Transform3D = skel.get_bone_rest(bi)
								rest_rot[k] = rxf.basis.orthonormalized().get_rotation_quaternion()
								inv_rest[k] = skel.get_bone_global_rest(bi).basis.orthonormalized().inverse()
					pivot.add_child(root3d)
				else:
					root3d.queue_free()
					_build_fallback_goblin(pivot)
			else:
				_build_fallback_goblin(pivot)
		else:
			_build_fallback_goblin(pivot)

		# Crimson danger ground ring beneath the Giant Goblin!
		root.add_child(_make_mesh(mesh_crystal_ring, mat_goblin_ring, Vector3(0.0, 0.03, 0.0)))
		root.add_child(pivot)
		add_child(root)
		_goblin_pool.append({
			"node": root,
			"pivot": pivot,
			"skeleton": skel,
			"bones": bone_map,
			"rest_rot": rest_rot,
			"inv_rest": inv_rest,
			"has_baked_anim": has_baked_anim,
			"phase": float(i) * 1.6,
			"active": false
		})

func _build_fallback_goblin(pivot: Node3D) -> void:
	var cap := CapsuleMesh.new()
	cap.radius = 0.52
	cap.height = 1.40
	pivot.add_child(_make_mesh(cap, mat_goblin_skin, Vector3(0.0, 1.15, 0.0)))
	var eye := SphereMesh.new()
	eye.radius = 0.16
	eye.height = 0.32
	pivot.add_child(_make_mesh(eye, mat_ember, Vector3(0.0, 1.92, 0.38)))

func _animate_active_goblins(t: float) -> void:
	for entry: Dictionary in _goblin_pool:
		if not bool(entry["active"]):
			continue
		var n: Node3D = entry["node"]
		if not is_instance_valid(n) or n.position.z < -56.0 or n.position.z > 6.0:
			continue
		var ph: float = float(entry["phase"])
		var pivot: Node3D = entry["pivot"]
		var s: float = sin(t * 11.5 + ph)
		var c: float = cos(t * 11.5 + ph)
		pivot.position.y = absf(s) * 0.16
		pivot.rotation.z = s * 0.07
		if not bool(entry["has_baked_anim"]):
			var skel: Skeleton3D = entry["skeleton"]
			if skel != null:
				var bones: Dictionary = entry["bones"]
				var rrots: Dictionary = entry["rest_rot"]
				var irests: Dictionary = entry["inv_rest"]
				for k: String in bones.keys():
					var bi: int = int(bones[k])
					var rq: Quaternion = rrots[k]
					var ib: Basis = irests[k]
					var ang: float = 0.0
					match k:
						"spine": ang = 0.24 + s * 0.08
						"head": ang = -0.18 + s * 0.10
						"l_thigh": ang = -s * 0.88
						"r_thigh": ang = s * 0.88
						"l_calf": ang = maxf(0.12, c * 1.15)
						"r_calf": ang = maxf(0.12, -c * 1.15)
						"l_arm": ang = s * 0.92 - 0.65
						"r_arm": ang = -s * 0.92 - 0.65
						"l_forearm": ang = -0.85
						"r_forearm": ang = -0.85
					var ax: Vector3 = (ib * Vector3(1.0, 0.0, 0.0)).normalized()
					skel.set_bone_pose_rotation(bi, (rq * Quaternion(ax, ang)).normalized())

# ---------------------------------------------------------------------------
# 7. FOUR HIGH-VISIBILITY POWERUP POOLS (Shield, Magnet, Turbo Boost, 2X Multiplier!)
# ---------------------------------------------------------------------------
func _setup_powerup_pools() -> void:
	# 1. SHIELD (caps_shild.glb) — 1.45m glowing shield + vertical cyan beacon!
	var shield_path: String = _find_asset_path(
		["res://caps_shild.glb", "res://processed/models/caps_shild.glb"],
		["caps_shild", "shild", "shield"]
	)
	var shield_meshes: Array[Dictionary] = _extract_normalized_meshes(shield_path, 1.45, true, false)
	for i: int in range(SHIELD_POOL_SIZE):
		var root := Node3D.new()
		root.visible = false
		root.position = Vector3(0.0, -40.0, 40.0)
		root.add_child(_make_mesh(mesh_powerup_beam, mat_shield_glow, Vector3(0.0, 2.1, 0.0)))
		var pivot := Node3D.new()
		pivot.position = Vector3(0.0, 1.35, 0.0)
		if not shield_meshes.is_empty():
			_attach_mesh_entries(pivot, shield_meshes, 96.0)
		else:
			var disc := CylinderMesh.new()
			disc.top_radius = 0.65
			disc.bottom_radius = 0.65
			disc.height = 0.18
			pivot.add_child(_make_mesh(disc, mat_shield_glow, Vector3.ZERO, Vector3(90.0, 0.0, 0.0)))
		var aura_ring := _make_mesh(mesh_powerup_ring, mat_shield_glow, Vector3.ZERO)
		pivot.add_child(aura_ring)
		root.add_child(pivot)
		add_child(root)
		_shield_pool.append({"node": root, "pivot": pivot, "ring": aura_ring, "phase": float(i) * 2.0, "active": false})

	# 2. MAGNET (magnet.glb) — 1.45m glowing magnet + vertical magenta beacon!
	var magnet_path: String = _find_asset_path(
		["res://magnet.glb", "res://processed/models/magnet.glb"],
		["magnet"]
	)
	var magnet_meshes: Array[Dictionary] = _extract_normalized_meshes(magnet_path, 1.45, true, false)
	for i: int in range(MAGNET_POOL_SIZE):
		var root := Node3D.new()
		root.visible = false
		root.position = Vector3(0.0, -40.0, 40.0)
		root.add_child(_make_mesh(mesh_powerup_beam, mat_magnet_glow, Vector3(0.0, 2.1, 0.0)))
		var pivot := Node3D.new()
		pivot.position = Vector3(0.0, 1.35, 0.0)
		if not magnet_meshes.is_empty():
			_attach_mesh_entries(pivot, magnet_meshes, 96.0)
		else:
			var mag_box := BoxMesh.new()
			mag_box.size = Vector3(0.85, 0.85, 0.30)
			pivot.add_child(_make_mesh(mag_box, mat_magnet_glow, Vector3.ZERO))
		var aura_ring := _make_mesh(mesh_powerup_ring, mat_magnet_glow, Vector3.ZERO)
		pivot.add_child(aura_ring)
		root.add_child(pivot)
		add_child(root)
		_magnet_pool.append({"node": root, "pivot": pivot, "ring": aura_ring, "phase": float(i) * 2.3, "active": false})

	# 3. TURBO SPEED BOOST (Blazing Orange-Gold Energy Prism + Vertical Beacon!)
	var boost_prism := CylinderMesh.new()
	boost_prism.top_radius = 0.06
	boost_prism.bottom_radius = 0.56
	boost_prism.height = 1.25
	boost_prism.radial_segments = 6
	for i: int in range(BOOST_POOL_SIZE):
		var root := Node3D.new()
		root.visible = false
		root.position = Vector3(0.0, -40.0, 40.0)
		root.add_child(_make_mesh(mesh_powerup_beam, mat_boost_glow, Vector3(0.0, 2.1, 0.0)))
		var pivot := Node3D.new()
		pivot.position = Vector3(0.0, 1.35, 0.0)
		pivot.add_child(_make_mesh(boost_prism, mat_ember, Vector3(0.0, 0.15, 0.0)))
		pivot.add_child(_make_mesh(boost_prism, mat_gold_coin, Vector3(0.0, -0.15, 0.0), Vector3(180.0, 0.0, 0.0)))
		var aura_ring := _make_mesh(mesh_powerup_ring, mat_boost_glow, Vector3.ZERO)
		pivot.add_child(aura_ring)
		root.add_child(pivot)
		add_child(root)
		_boost_pool.append({"node": root, "pivot": pivot, "ring": aura_ring, "phase": float(i) * 1.8, "active": false})

	# 4. 2X SCORE & COIN MULTIPLIER (Emerald-Gold Relic Star + Vertical Beacon!)
	var mult_gem := SphereMesh.new()
	mult_gem.radius = 0.56
	mult_gem.height = 1.12
	mult_gem.radial_segments = 8
	mult_gem.rings = 4
	for i: int in range(MULT_POOL_SIZE):
		var root := Node3D.new()
		root.visible = false
		root.position = Vector3(0.0, -40.0, 40.0)
		root.add_child(_make_mesh(mesh_powerup_beam, mat_mult_glow, Vector3(0.0, 2.1, 0.0)))
		var pivot := Node3D.new()
		pivot.position = Vector3(0.0, 1.35, 0.0)
		pivot.add_child(_make_mesh(mult_gem, mat_mult_glow, Vector3.ZERO))
		var aura_ring := _make_mesh(mesh_powerup_ring, mat_gold_coin, Vector3.ZERO)
		pivot.add_child(aura_ring)
		root.add_child(pivot)
		add_child(root)
		_mult_pool.append({"node": root, "pivot": pivot, "ring": aura_ring, "phase": float(i) * 2.1, "active": false})

func _animate_active_powerups(t: float, dt: float) -> void:
	for pool: Array[Dictionary] in [_shield_pool, _magnet_pool, _boost_pool, _mult_pool]:
		for entry: Dictionary in pool:
			if not bool(entry["active"]):
				continue
			var pivot: Node3D = entry["pivot"]
			var ring: MeshInstance3D = entry["ring"]
			var ph: float = float(entry["phase"])
			pivot.rotation.y += dt * 3.4
			pivot.position.y = 1.35 + sin(t * 4.5 + ph) * 0.18
			ring.rotation.x += dt * 2.6

# ---------------------------------------------------------------------------
# 8. GIANT ANCIENT DEMON TEMPLE GATE & GRAND HINDU MANDIR LANDMARKS
# ---------------------------------------------------------------------------
func _setup_temple_gates() -> void:
	var gate_path: String = _find_asset_path(
		["res://Tripo Demo Model.glb", "res://processed/models/tripo_demo_model.glb"],
		["tripo demo", "tripo_demo"],
		["tori", "torii", "japanese"]
	)
	var packed_gate: PackedScene = null
	if gate_path != "":
		var res: Resource = load(gate_path)
		if res is PackedScene:
			packed_gate = res as PackedScene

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
						m.visibility_range_end = 132.0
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

func _setup_hindu_mandir_landmarks() -> void:
	var mandir_path: String = _find_asset_path(
		["res://hindu temple deities 3d model-reduced.glb", "res://processed/models/hindu_deities.glb"],
		["hindu", "deities", "mandir"]
	)
	if mandir_path == "":
		return
	var mesh_set: Array[Dictionary] = _extract_normalized_meshes(mandir_path, 10.0, false, false)
	if mesh_set.is_empty():
		return

	var vis_end: float = maxf(_scenery_vis_range, 122.0)
	for seg_idx: int in [1, 4]:
		if seg_idx < 0 or seg_idx >= segment_scenery_holders.size():
			continue
		var holder: Node3D = segment_scenery_holders[seg_idx]
		var side_i: int = 0
		for side: float in [-1.0, 1.0]:
			var shrine := Node3D.new()
			shrine.position = Vector3(side * 9.5, 0.30, -3.0)
			shrine.rotation_degrees.y = 32.0 if side < 0.0 else -32.0
			shrine.add_child(_make_mesh(mesh_mandir_plinth, mat_carved_trim, Vector3(0.0, -0.35, 0.0)))

			for md: Dictionary in mesh_set:
				var mi := MeshInstance3D.new()
				mi.mesh = md["mesh"]
				if md["mat"] != null:
					mi.material_override = md["mat"]
				mi.transform = md["local_xf"]
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visibility_range_end = vis_end
				shrine.add_child(mi)
				mandir_meshes.append(mi)

			holder.add_child(shrine)
			_intro_props.append({"node": shrine, "base_scale": Vector3.ONE, "seg_idx": seg_idx, "side_idx": side_i, "delay": 0.0})
			side_i += 1

# ---------------------------------------------------------------------------
# 9. SEGMENT-ATTACHED SCENERY + UPRIGHT ANCIENT TREE OBSTACLE POOL
# ---------------------------------------------------------------------------
func _attach_mesh_set_to_segments(
	mesh_set: Array[Dictionary],
	seg_indices: Array[int],
	min_x: float,
	max_x: float,
	base_y: float,
	min_scale: float,
	max_scale: float,
	face_inward: bool,
	per_side: int
) -> void:
	if mesh_set.is_empty():
		return
	for seg_idx: int in seg_indices:
		if seg_idx < 0 or seg_idx >= segment_scenery_holders.size():
			continue
		var holder: Node3D = segment_scenery_holders[seg_idx]
		var side_i: int = 0
		for side: float in [-1.0, 1.0]:
			for k: int in range(per_side):
				var prop_root := Node3D.new()
				var z_off: float = _rng.randf_range(-6.0, 6.0) if per_side == 1 else (-4.8 + float(k) * 9.6)
				prop_root.position = Vector3(side * _rng.randf_range(min_x, max_x), base_y, z_off)
				var sc: float = _rng.randf_range(min_scale, max_scale)
				var base_sc := Vector3(sc, sc, sc)
				prop_root.scale = base_sc
				prop_root.rotation.y = (PI * 0.5 if side < 0.0 else -PI * 0.5) if face_inward else _rng.randf_range(0.0, TAU)
				for md: Dictionary in mesh_set:
					var mi := MeshInstance3D.new()
					mi.mesh = md["mesh"]
					if md["mat"] != null:
						mi.material_override = md["mat"]
					mi.transform = md["local_xf"]
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					mi.visibility_range_end = _scenery_vis_range
					prop_root.add_child(mi)
					scenery_meshes.append(mi)
				holder.add_child(prop_root)
				_intro_props.append({"node": prop_root, "base_scale": base_sc, "seg_idx": seg_idx, "side_idx": side_i, "delay": 0.0})
			side_i += 1

func _attach_scenery_to_segments(
	exact_paths: Array[String],
	keywords: Array[String],
	exclude_keywords: Array[String],
	seg_indices: Array[int],
	target_height: float,
	min_x: float,
	max_x: float,
	base_y: float,
	min_scale: float,
	max_scale: float,
	face_inward: bool,
	per_side: int,
	force_alpha_scissor: bool = false
) -> void:
	var model_path: String = _find_asset_path(exact_paths, keywords, exclude_keywords)
	if model_path == "":
		return
	var mesh_set: Array[Dictionary] = _extract_normalized_meshes(model_path, target_height, false, force_alpha_scissor)
	_attach_mesh_set_to_segments(mesh_set, seg_indices, min_x, max_x, base_y, min_scale, max_scale, face_inward, per_side)

func _setup_ancient_trees_and_upright_pool() -> void:
	var tree_path: String = _find_asset_path(
		["res://ancient tree 3d model-reduced (1)-reduced.glb", "res://processed/models/ancient_tree.glb"],
		["ancient tree", "ancient_tree"],
		["樱花", "sakura", "cherry", "bamboo", "arch", "twisted"]
	)
	_ancient_tree_meshes = _extract_normalized_meshes(tree_path, 10.2, false, true)
	if not _ancient_tree_meshes.is_empty():
		_attach_mesh_set_to_segments(_ancient_tree_meshes, [0, 3, 5], 9.8, 12.6, -0.35, 0.88, 1.14, false, 1)
	_build_upright_ancient_tree_obstacle_pool()

func _build_upright_ancient_tree_obstacle_pool() -> void:
	for i: int in range(ANCIENT_OBS_POOL_SIZE):
		var root := Node3D.new()
		root.visible = false
		root.position = Vector3(0.0, -40.0, 40.0)

		var visual := Node3D.new()
		if not _ancient_tree_meshes.is_empty():
			# Stands 100% STRAIGHT UPRIGHT (~3.85m tall) right in the lane — Swipe Left/Right to dodge!
			var upright_pivot := Node3D.new()
			upright_pivot.scale = Vector3(0.38, 0.38, 0.38)
			upright_pivot.position = Vector3(0.0, -0.05, 0.0)
			upright_pivot.rotation_degrees = Vector3.ZERO
			_attach_mesh_entries(upright_pivot, _ancient_tree_meshes, 94.0)
			visual.add_child(upright_pivot)
		else:
			var trunk := CylinderMesh.new()
			trunk.top_radius = 0.42
			trunk.bottom_radius = 0.56
			trunk.height = 3.6
			visual.add_child(_make_mesh(trunk, mat_wood_beam, Vector3(0.0, 1.8, 0.0)))

		root.add_child(visual)
		add_child(root)
		_ancient_obs_pool.append({"node": root, "visual": visual, "active": false})

# ---------------------------------------------------------------------------
# 10. RIGGED PINK CRYSTAL OBSTACLE POOL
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

	for i: int in range(CRYSTAL_POOL_SIZE):
		var root := Node3D.new()
		root.visible = false
		root.position = Vector3(0.0, -40.0, 40.0)

		var pivot := Node3D.new()
		var skel: Skeleton3D = null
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
					var s_h: float = 2.55 / maxf(aabb.size.y, 0.01)
					var horiz_max: float = maxf(aabb.size.x, aabb.size.z)
					var s_w: float = 2.00 / maxf(horiz_max, 0.01)
					var s: float = clampf(minf(s_h, s_w), 0.01, 500.0)
					root3d.scale = Vector3(s, s, s)
					var c: Vector3 = aabb.get_center()
					root3d.position = Vector3(-c.x * s, -aabb.position.y * s, -c.z * s)
					for m: MeshInstance3D in meshes:
						m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						m.visibility_range_end = 92.0

					skel = _find_skeleton(root3d)
					var anim_p: AnimationPlayer = _find_animation_player(root3d)
					if anim_p != null and not anim_p.get_animation_list().is_empty():
						var first_anim: String = anim_p.get_animation_list()[0]
						var anim_res: Animation = anim_p.get_animation(first_anim)
						if anim_res != null:
							anim_res.loop_mode = Animation.LOOP_LINEAR
						anim_p.play(first_anim)
						has_baked_anim = true
					elif skel != null:
						var bcount: int = mini(skel.get_bone_count(), 19)
						for bi: int in range(bcount):
							var rest_xf: Transform3D = skel.get_bone_rest(bi)
							bone_data.append({
								"idx": bi,
								"rest_rot": rest_xf.basis.orthonormalized().get_rotation_quaternion(),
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

		root.add_child(_make_mesh(mesh_crystal_ring, mat_pink_glow, Vector3(0.0, 0.03, 0.0)))
		root.add_child(pivot)
		add_child(root)
		_crystal_pool.append({
			"node": root,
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

func _animate_active_crystals(t: float) -> void:
	for entry: Dictionary in _crystal_pool:
		if not bool(entry["active"]):
			continue
		var n: Node3D = entry["node"]
		if not is_instance_valid(n) or n.position.z < -46.0 or n.position.z > 6.0:
			continue
		var ph: float = float(entry["phase"])
		var pivot: Node3D = entry["pivot"]
		var pulse: float = 1.0 + sin(t * 3.4 + ph) * 0.045
		pivot.scale = Vector3(pulse, 1.0 + sin(t * 2.6 + ph) * 0.055, pulse)
		pivot.rotation.y = sin(t * 1.15 + ph) * 0.14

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
# 11. TRACK RESET, CLEAR ON REVIVE, POOLED ACTIVATION & COLLISIONS
# ---------------------------------------------------------------------------
func _deactivate_pool(pool: Array[Dictionary]) -> void:
	for entry: Dictionary in pool:
		entry["active"] = false
		var n: Node3D = entry["node"]
		if is_instance_valid(n):
			n.visible = false
			n.position = Vector3(0.0, -40.0, 40.0)

func clear_obstacles_near_player() -> void:
	for pool: Array[Dictionary] in [_hurdle_pool, _arch_pool, _torii_pool, _crystal_pool, _ancient_obs_pool, _goblin_pool]:
		for entry: Dictionary in pool:
			if bool(entry["active"]):
				var n: Node3D = entry["node"]
				if is_instance_valid(n) and n.position.z > -28.0 and n.position.z < 10.0:
					entry["active"] = false
					n.visible = false
	for entry: Dictionary in _fire_pool:
		if bool(entry["active"]):
			var n: Node3D = entry["node"]
			if is_instance_valid(n) and n.position.z > -28.0 and n.position.z < 10.0:
				entry["active"] = false
				_set_fire_entry_playing(entry, false)
				n.visible = false

func reset_track() -> void:
	_deactivate_pool(_hurdle_pool)
	_deactivate_pool(_arch_pool)
	_deactivate_pool(_torii_pool)
	_deactivate_pool(_crystal_pool)
	_deactivate_pool(_ancient_obs_pool)
	_deactivate_pool(_goblin_pool)
	_deactivate_pool(_shield_pool)
	_deactivate_pool(_magnet_pool)
	_deactivate_pool(_boost_pool)
	_deactivate_pool(_mult_pool)

	if is_instance_valid(_coin_mmi) and _coin_mmi.multimesh != null:
		var mm: MultiMesh = _coin_mmi.multimesh
		for ci: int in range(COIN_POOL_SIZE):
			_coin_active[ci] = 0
			mm.set_instance_transform(ci, _hidden_xf)

	for entry: Dictionary in _fire_pool:
		entry["active"] = false
		_set_fire_entry_playing(entry, false)
		var n: Node3D = entry["node"]
		if is_instance_valid(n):
			n.visible = false
			n.position = Vector3(0.0, -40.0, 40.0)

	_spawned_index = 0
	_powerup_cycle = 0
	for i: int in range(segments.size()):
		var z_pos: float = -float(i) * SEGMENT_LENGTH
		segments[i].position = Vector3(0.0, 0.0, z_pos)
		if is_world_loaded and i >= 2:
			_populate_segment(z_pos)

	for gi: int in range(gates.size()):
		if is_instance_valid(gates[gi]):
			gates[gi].position = Vector3(0.0, 0.0, -38.0 - float(gi) * GATE_SPACING)

func _try_activate_pool(pool: Array[Dictionary], lane: int, z_pos: float) -> bool:
	for entry: Dictionary in pool:
		if not bool(entry["active"]):
			entry["active"] = true
			var n: Node3D = entry["node"]
			n.position = Vector3(float(lane) * LANE_WIDTH, 0.0, z_pos)
			n.visible = true
			return true
	return false

func _try_activate_fire_obstacle(lane: int, z_pos: float) -> bool:
	for entry: Dictionary in _fire_pool:
		if not bool(entry["active"]):
			entry["active"] = true
			var n: Node3D = entry["node"]
			n.position = Vector3(float(lane) * LANE_WIDTH, 0.0, z_pos)
			n.visible = true
			_set_fire_entry_playing(entry, true)
			return true
	return false

func _try_activate_upright_ancient_tree(lane: int, z_pos: float) -> bool:
	if _ancient_tree_meshes.is_empty():
		return false
	for entry: Dictionary in _ancient_obs_pool:
		if not bool(entry["active"]):
			entry["active"] = true
			var n: Node3D = entry["node"]
			var visual: Node3D = entry["visual"]
			n.position = Vector3(float(lane) * LANE_WIDTH, 0.0, z_pos)
			# Stands 100% STRAIGHT UPRIGHT in the lane!
			visual.position = Vector3.ZERO
			visual.rotation_degrees = Vector3(0.0, _rng.randf_range(0.0, 360.0), 0.0)
			n.visible = true
			return true
	return false

func _activate_coin(lane: int, y_pos: float, z_pos: float) -> void:
	if not is_instance_valid(_coin_mmi) or _coin_mmi.multimesh == null:
		return
	for ci: int in range(COIN_POOL_SIZE):
		if _coin_active[ci] == 0:
			_coin_active[ci] = 1
			var pos := Vector3(float(lane) * LANE_WIDTH, y_pos, z_pos)
			_coin_pos[ci] = pos
			_coin_rot[ci] = 0.0
			_coin_mmi.multimesh.set_instance_transform(ci, Transform3D(Basis.IDENTITY, pos) * _coin_mesh_xf)
			return

func _populate_segment(z_center: float) -> void:
	_spawned_index += 1
	var blocked_lane: int = _rng.randi_range(-1, 1)
	var is_jumpable: bool = false

	# Periodic Upright Tall Ancient Tree obstacle (Swipe Dodge!)
	if _spawned_index >= 5 and (_spawned_index % 8 == 5):
		if _try_activate_upright_ancient_tree(blocked_lane, z_center):
			is_jumpable = false
		else:
			_try_activate_pool(_hurdle_pool, blocked_lane, z_center)
			is_jumpable = true
	else:
		var roll: float = _rng.randf()
		if roll < 0.18:
			# 1. Tree Arch -> Slide Under!
			_try_activate_pool(_arch_pool, blocked_lane, z_center)
			is_jumpable = false
		elif roll < 0.36:
			# 2. Upright Twisted Tree -> Jump Over OR Swipe!
			_try_activate_pool(_hurdle_pool, blocked_lane, z_center)
			is_jumpable = true
		elif roll < 0.52 and _try_activate_fire_obstacle(blocked_lane, z_center):
			# 3. Blazing Chair -> Jump Over OR Swipe!
			is_jumpable = true
		elif roll < 0.68:
			# 4. Japanese Torii Gate -> Swipe OR Jump Over!
			_try_activate_pool(_torii_pool, blocked_lane, z_center)
			is_jumpable = true
		elif roll < 0.85 and _try_activate_pool(_goblin_pool, blocked_lane, z_center - 4.0):
			# 5. BIG 2.35m Rigged Charging Goblin -> Switch Path!
			is_jumpable = false
		elif _try_activate_pool(_crystal_pool, blocked_lane, z_center):
			# 6. Rigged Pink Crystal -> Swipe Dodge!
			is_jumpable = false
		else:
			_try_activate_pool(_torii_pool, blocked_lane, z_center)
			is_jumpable = true

	# Frequent, high-visibility Powerups (Shield -> Magnet -> Turbo Boost -> 2X Multiplier!)
	var powerup_lane: int = -99
	if _spawned_index >= 2 and (_spawned_index % 3 == 2):
		powerup_lane = blocked_lane
		while powerup_lane == blocked_lane:
			powerup_lane = _rng.randi_range(-1, 1)
		match _powerup_cycle % 4:
			0: _try_activate_pool(_shield_pool, powerup_lane, z_center + 2.5)
			1: _try_activate_pool(_magnet_pool, powerup_lane, z_center + 2.5)
			2: _try_activate_pool(_boost_pool, powerup_lane, z_center + 2.5)
			_: _try_activate_pool(_mult_pool, powerup_lane, z_center + 2.5)
		_powerup_cycle += 1

	# Gentle secondary obstacle later in the run (always leaves at least 1 clear lane!)
	if _spawned_index > 14 and _rng.randf() < 0.22:
		var other_lane: int = blocked_lane
		while other_lane == blocked_lane:
			other_lane = _rng.randi_range(-1, 1)
		if other_lane != powerup_lane:
			if _rng.randf() < 0.5:
				_try_activate_pool(_hurdle_pool, other_lane, z_center - 8.5)
			else:
				_try_activate_pool(_arch_pool, other_lane, z_center - 8.5)

	# 4 Spinning 3D Stylized Coins (1 GPU draw call for all coins!)
	var coin_lane: int = blocked_lane
	if not is_jumpable or _rng.randf() < 0.62:
		while coin_lane == blocked_lane:
			coin_lane = _rng.randi_range(-1, 1)
	for step: int in range(4):
		var cz: float = z_center + 4.8 - float(step) * 2.7
		var cy: float = 1.05
		if coin_lane == blocked_lane and is_jumpable:
			cy = 2.25 if (step == 1 or step == 2) else 1.50
		_activate_coin(coin_lane, cy, cz)

func advance_track(delta: float, speed: float, player_pos: Vector3, player_sliding: bool, shield_active: bool = false, magnet_active: bool = false, boost_active: bool = false) -> void:
	var dz: float = speed * delta
	var px: float = player_pos.x
	var py: float = player_pos.y
	var hit_detected: bool = false
	var smash_through: bool = shield_active or boost_active

	# 1. Scroll & recycle 6 segments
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

	# 3. Upright Twisted Tree (Jump Over OR Swipe!)
	for entry: Dictionary in _hurdle_pool:
		if not bool(entry["active"]):
			continue
		var n: Node3D = entry["node"]
		n.position.z += dz
		var oz: float = n.position.z
		if oz > 10.0:
			entry["active"] = false
			n.visible = false
		elif absf(oz) < 0.56 and absf(n.position.x - px) < 0.90 and py < 0.78:
			if smash_through:
				entry["active"] = false
				n.visible = false
				if not boost_active:
					hit_detected = true
			elif not hit_detected:
				hit_detected = true

	# 4. Upright Tall Ancient Tree (Swipe Left/Right to Dodge!)
	for entry: Dictionary in _ancient_obs_pool:
		if not bool(entry["active"]):
			continue
		var n: Node3D = entry["node"]
		n.position.z += dz
		var oz: float = n.position.z
		if oz > 10.0:
			entry["active"] = false
			n.visible = false
		elif absf(oz) < 0.62 and absf(n.position.x - px) < 0.90 and py < 2.35:
			if smash_through:
				entry["active"] = false
				n.visible = false
				if not boost_active:
					hit_detected = true
			elif not hit_detected:
				hit_detected = true

	# 5. Tree Arches (Slide Under!)
	for entry: Dictionary in _arch_pool:
		if not bool(entry["active"]):
			continue
		var n: Node3D = entry["node"]
		n.position.z += dz
		var oz: float = n.position.z
		if oz > 10.0:
			entry["active"] = false
			n.visible = false
		elif absf(oz) < 0.58 and absf(n.position.x - px) < 1.02 and (not player_sliding) and py < 1.80:
			if smash_through:
				entry["active"] = false
				n.visible = false
				if not boost_active:
					hit_detected = true
			elif not hit_detected:
				hit_detected = true

	# 6. Japanese Torii Gates (SWIPE LEFT/RIGHT OR JUMP OVER!)
	for entry: Dictionary in _torii_pool:
		if not bool(entry["active"]):
			continue
		var n: Node3D = entry["node"]
		n.position.z += dz
		var oz: float = n.position.z
		if oz > 10.0:
			entry["active"] = false
			n.visible = false
		elif absf(oz) < 0.58 and absf(n.position.x - px) < 0.88 and py < 1.05:
			if smash_through:
				entry["active"] = false
				n.visible = false
				if not boost_active:
					hit_detected = true
			elif not hit_detected:
				hit_detected = true

	# 7. Burning Chair (JUMP OVER OR SWIPE!)
	for entry: Dictionary in _fire_pool:
		if not bool(entry["active"]):
			continue
		var n: Node3D = entry["node"]
		n.position.z += dz
		var oz: float = n.position.z
		if oz > 10.0:
			entry["active"] = false
			_set_fire_entry_playing(entry, false)
			n.visible = false
		elif absf(oz) < 0.58 and absf(n.position.x - px) < 0.88 and py < 0.85:
			if smash_through:
				entry["active"] = false
				_set_fire_entry_playing(entry, false)
				n.visible = false
				if not boost_active:
					hit_detected = true
			elif not hit_detected:
				hit_detected = true

	# 8. BIG 2.35m Rigged Charging Goblins (Switch Path to Dodge!)
	for entry: Dictionary in _goblin_pool:
		if not bool(entry["active"]):
			continue
		var n: Node3D = entry["node"]
		n.position.z += dz * 1.24
		var oz: float = n.position.z
		if oz > 10.0:
			entry["active"] = false
			n.visible = false
		elif absf(oz) < 0.68 and absf(n.position.x - px) < 0.92 and py < 2.25:
			if smash_through:
				entry["active"] = false
				n.visible = false
				if not boost_active:
					hit_detected = true
			elif not hit_detected:
				hit_detected = true

	# 9. Rigged Pink Crystals (Swipe Dodge!)
	for entry: Dictionary in _crystal_pool:
		if not bool(entry["active"]):
			continue
		var n: Node3D = entry["node"]
		n.position.z += dz
		var oz: float = n.position.z
		if oz > 10.0:
			entry["active"] = false
			n.visible = false
		elif absf(oz) < 0.62 and absf(n.position.x - px) < 0.85 and py < 2.10:
			if smash_through:
				entry["active"] = false
				n.visible = false
				if not boost_active:
					hit_detected = true
			elif not hit_detected:
				hit_detected = true

	# 10. All 4 Powerup Pickups (Shield, Magnet, Turbo Boost, 2X Multiplier)
	for entry: Dictionary in _shield_pool:
		if not bool(entry["active"]):
			continue
		var n: Node3D = entry["node"]
		n.position.z += dz
		if n.position.z > 10.0:
			entry["active"] = false
			n.visible = false
		elif absf(n.position.z) < 1.25 and absf(n.position.x - px) < 1.25:
			entry["active"] = false
			n.visible = false
			shield_collected.emit()

	for entry: Dictionary in _magnet_pool:
		if not bool(entry["active"]):
			continue
		var n: Node3D = entry["node"]
		n.position.z += dz
		if n.position.z > 10.0:
			entry["active"] = false
			n.visible = false
		elif absf(n.position.z) < 1.25 and absf(n.position.x - px) < 1.25:
			entry["active"] = false
			n.visible = false
			magnet_collected.emit()

	for entry: Dictionary in _boost_pool:
		if not bool(entry["active"]):
			continue
		var n: Node3D = entry["node"]
		n.position.z += dz
		if n.position.z > 10.0:
			entry["active"] = false
			n.visible = false
		elif absf(n.position.z) < 1.25 and absf(n.position.x - px) < 1.25:
			entry["active"] = false
			n.visible = false
			boost_collected.emit()

	for entry: Dictionary in _mult_pool:
		if not bool(entry["active"]):
			continue
		var n: Node3D = entry["node"]
		n.position.z += dz
		if n.position.z > 10.0:
			entry["active"] = false
			n.visible = false
		elif absf(n.position.z) < 1.25 and absf(n.position.x - px) < 1.25:
			entry["active"] = false
			n.visible = false
			multiplier_collected.emit()

	# 11. Spinning 3D Stylized Coins (ONE MultiMesh Draw Call + Magnetic Pull!)
	if is_instance_valid(_coin_mmi) and _coin_mmi.multimesh != null:
		var mm: MultiMesh = _coin_mmi.multimesh
		var spin_step: float = delta * 4.5
		var p_mid := Vector3(px, py + 0.95, 0.0)
		var mag_t: float = 1.0 - exp(-15.0 * delta)
		for ci: int in range(COIN_POOL_SIZE):
			if _coin_active[ci] == 0:
				continue
			var cpos: Vector3 = _coin_pos[ci]
			cpos.z += dz
			if magnet_active and cpos.z > -32.0 and cpos.z < 2.5:
				cpos = cpos.lerp(p_mid, mag_t)
			var crot: float = _coin_rot[ci] + spin_step
			if cpos.z > 10.0:
				_coin_active[ci] = 0
				mm.set_instance_transform(ci, _hidden_xf)
			elif absf(cpos.z) < 1.10 and absf(cpos.x - px) < 1.20 and absf(cpos.y - p_mid.y) < 1.38:
				_coin_active[ci] = 0
				mm.set_instance_transform(ci, _hidden_xf)
				coin_collected.emit()
			else:
				_coin_pos[ci] = cpos
				_coin_rot[ci] = crot
				mm.set_instance_transform(ci, Transform3D(Basis(Vector3.UP, crot), cpos) * _coin_mesh_xf)

	if hit_detected:
		obstacle_hit.emit()
