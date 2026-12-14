extends Node3D

signal obstacle_hit
signal coin_collected
signal shield_collected
signal magnet_collected
signal boost_collected
signal multiplier_collected
signal revive_collected
signal hazard_warning(code: String, text: String, col: Color)
signal environment_progress(loaded: int, total: int, label: String)

const SEGMENT_LENGTH: float = 24.0
const SEGMENT_COUNT: int = 5
const LANE_WIDTH: float = 2.7

const SEG_MODE_NORMAL: int = 0

const GATE_COUNT: int = 2
const GATE_SPACING: float = 96.0
const GATE_TARGET_WIDTH: float = 20.5

const HURDLE_POOL_SIZE: int = 3
const ARCH_POOL_SIZE: int = 3
const TORII_POOL_SIZE: int = 3
const FIRE_POOL_SIZE: int = 3
const CRYSTAL_POOL_SIZE: int = 3
const ANCIENT_OBS_POOL_SIZE: int = 2
const GOBLIN_POOL_SIZE: int = 3
const SHIELD_POOL_SIZE: int = 1
const MAGNET_POOL_SIZE: int = 1
const BOOST_POOL_SIZE: int = 1
const MULT_POOL_SIZE: int = 1
const REVIVE_POOL_SIZE: int = 1
const ICE_ARCH_POOL_SIZE: int = 3
const ICE_HURDLE_POOL_SIZE: int = 3
const ICE_CRYSTAL_POOL_SIZE: int = 3
const ICE_PINE_POOL_SIZE: int = 4
const ICE_DRAGON_POOL_SIZE: int = 3
const FIRE_DRAGON_POOL_SIZE: int = 4
const COIN_POOL_SIZE: int = 24

const SEARCH_FOLDERS: Array[String] = [
	"res://",
	"res://assets/ice_world",
	"res://processed/models",
	"res://Asset",
	"res://incoming/models"
]

var segments: Array[Node3D] = []
var _seg_data: Array[Dictionary] = []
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
var _goblin_pool: Array[Dictionary] = []        # BIG 2.60m Rigged Charging Goblin (Swipe Dodge!)
var _shield_pool: Array[Dictionary] = []        # Glowing Shield Sticker (Electric Cyan)
var _magnet_pool: Array[Dictionary] = []        # Coin Magnet 3D Model (Neon Purple-Magenta)
var _boost_pool: Array[Dictionary] = []         # Glowing Running Speed Sticker (Fiery Red-Orange)
var _mult_pool: Array[Dictionary] = []          # Glowing 2X Coins Sticker (Royal Gold)
var _revive_pool: Array[Dictionary] = []        # Rare Glowing Diamond Revival Heart (Sapphire Blue)

# Ice Kingdom (Mode 3) dedicated 3D pools & guardian landmarks
var _ice_hurdle_pool: Array[Dictionary] = []    # Snowy Ice Tree Low Hurdle (Jump Over!)
var _ice_arch_pool: Array[Dictionary] = []      # Single-Lane Ice Arch (Slide Under!)
var _ice_crystal_pool: Array[Dictionary] = []   # Glowing Ice Crystal Formation (Swipe Dodge!)
var _ice_pine_pool: Array[Dictionary] = []      # Tall Snowy Pine Tree (Swipe Dodge!)
var _ice_dragon_pool: Array[Dictionary] = []    # Swooping Ice Dragon Boss (Swipe Dodge!)
var _fire_dragon_pool: Array[Dictionary] = []   # Animated Fire Dragon (4 Attack Styles!)
var _ice_guardian_dragons: Array[Dictionary] = []
var _ice_seg_holders: Array[Node3D] = []
var _temple_seg_holders: Array[Node3D] = []
var _gate_temple_nodes: Array[Node3D] = []
var _gate_ice_nodes: Array[Node3D] = []
var active_mode: int = 0

# ALL 32 Spinning 3D Gold Coins rendered in ONE SINGLE GPU DRAW CALL via MultiMeshInstance3D!
var _coin_mmi: MultiMeshInstance3D
var _coin_mesh_xf: Transform3D = Transform3D.IDENTITY
var _coin_active: PackedByteArray = PackedByteArray()
var _coin_pos: PackedVector3Array = PackedVector3Array()
var _coin_rot: PackedFloat32Array = PackedFloat32Array()
var _hidden_xf := Transform3D(Basis.from_scale(Vector3(0.0001, 0.0001, 0.0001)), Vector3(0.0, -80.0, 80.0))

var _ancient_tree_meshes: Array[Dictionary] = []

var quality_mode: int = 1
var difficulty_mode: int = 1 # 0 = Easy, 1 = Medium, 2 = Hard
var _scenery_vis_range: float = 72.0
var is_world_loaded: bool = false
var _animations_active: bool = false
var _anim_frame: int = 0
var _revive_spawn_queued: bool = false

var _load_step: int = 0
var _load_timer: float = 0.0
const TOTAL_LOAD_STEPS: int = 17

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
var mat_revive_glow: StandardMaterial3D
var mat_goblin_skin: StandardMaterial3D
var mat_goblin_ring: StandardMaterial3D
var mat_snow_bank: StandardMaterial3D
var mat_ice_road: StandardMaterial3D
var mat_ice_trim: StandardMaterial3D
var mat_ice_base: StandardMaterial3D
var mat_ice_lane: StandardMaterial3D
var mat_ice_dragon_ring: StandardMaterial3D

# Shared reusable meshes & batched segment ArrayMeshes
var mesh_road: BoxMesh
var mesh_sticker_quad: QuadMesh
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

func set_difficulty_mode(mode: int) -> void:
	difficulty_mode = clampi(mode, 0, 2)

func queue_revive_spawn() -> void:
	_revive_spawn_queued = true

func set_quality_mode(mode: int) -> void:
	quality_mode = clampi(mode, 0, 2)
	match quality_mode:
		0: _scenery_vis_range = 58.0
		1: _scenery_vis_range = 72.0
		_: _scenery_vis_range = 92.0
	if mat_stone_floor != null:
		mat_stone_floor.normal_enabled = (quality_mode >= 2 and mat_stone_floor.normal_texture != null)
	if mat_ice_road != null:
		mat_ice_road.normal_enabled = (quality_mode >= 2 and mat_ice_road.normal_texture != null)
	for mi: MeshInstance3D in scenery_meshes:
		if is_instance_valid(mi):
			mi.visibility_range_end = _scenery_vis_range
	var mandir_range: float = maxf(_scenery_vis_range, 96.0)
	for mi: MeshInstance3D in mandir_meshes:
		if is_instance_valid(mi):
			mi.visibility_range_end = mandir_range

func set_animations_active(active: bool) -> void:
	_animations_active = active

func set_mode_theme(mode_id: int) -> void:
	active_mode = clampi(mode_id, 0, 3)
	var is_ice: bool = (active_mode == 3)
	for th: Node3D in _temple_seg_holders:
		if is_instance_valid(th):
			th.visible = not is_ice
	for ih: Node3D in _ice_seg_holders:
		if is_instance_valid(ih):
			ih.visible = is_ice
	for gt: Node3D in _gate_temple_nodes:
		if is_instance_valid(gt):
			gt.visible = not is_ice
	for gi: Node3D in _gate_ice_nodes:
		if is_instance_valid(gi):
			gi.visible = is_ice
	match active_mode:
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
		3:
			mat_stone_floor.albedo_color = Color(0.82, 0.94, 1.0)
			mat_carved_trim.albedo_color = Color(0.72, 0.90, 1.0)
			mat_jungle_bank.albedo_color = Color(0.90, 0.96, 1.0)
			mat_moss_stone.albedo_color = Color(0.46, 0.84, 1.0)
			mat_gold_inlay.albedo_color = Color(0.32, 0.92, 1.0)
		_:
			mat_stone_floor.albedo_color = Color(1.0, 1.0, 1.0)
			mat_carved_trim.albedo_color = Color(1.0, 1.0, 1.0)
			mat_jungle_bank.albedo_color = Color(1.0, 1.0, 1.0)
			mat_moss_stone.albedo_color = Color(0.24, 0.36, 0.19)
			mat_gold_inlay.albedo_color = Color(0.84, 0.65, 0.24)

func trigger_intro_reveal() -> void:
	# Keep ALL Mandirs, Ancient Trees, Rocks, and Demon Gates at 100% FULL SCALE during the Jungle Tour!
	finish_intro_reveal_immediately()

func finish_intro_reveal_immediately() -> void:
	_intro_active = false
	for item: Dictionary in _intro_props:
		var node: Node3D = item["node"]
		if is_instance_valid(node):
			node.scale = item["base_scale"]
	for g: Node3D in gates:
		if is_instance_valid(g):
			g.scale = Vector3.ONE

func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)
	_anim_time += dt

	if _load_step < TOTAL_LOAD_STEPS:
		_load_timer += dt
		if _load_timer >= 0.025:
			_load_timer = 0.0
			_run_next_load_step()
		return

	if not _animations_active:
		return

	_anim_frame += 1
	_animate_active_powerups(_anim_time, dt)
	_animate_active_fire_dragons(_anim_time, dt)
	if active_mode == 3:
		_animate_ice_world(_anim_time)
	else:
		_animate_active_fires(_anim_time)
		# 30Hz smooth bone updates for distant/active skinned obstacles = 50% less mobile CPU skinning!
		if _anim_frame % 2 == 0:
			_animate_active_crystals(_anim_time)
			_animate_active_goblins(_anim_time)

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
				[0, 3],
				7.2, 11.2, 13.8, -0.25, 0.88, 1.08, false, 1, true
			)
			environment_progress.emit(12, TOTAL_LOAD_STEPS, "Golden Bamboo")
		12:
			_attach_scenery_to_segments(
				["res://rock pile 3d model.glb", "res://processed/models/rock_pile.glb"],
				["rock pile", "rock"],
				[],
				[0, 4],
				2.15, 7.6, 9.4, -0.28, 0.85, 1.08, false, 1, false
			)
			environment_progress.emit(13, TOTAL_LOAD_STEPS, "Temple Rocks")
		13:
			_attach_scenery_to_segments(
				["res://樱花树3d模型-reduced.glb", "res://processed/models/sakura_tree.glb"],
				["樱花", "sakura", "cherry"],
				[],
				[2],
				9.2, 11.4, 14.0, -0.35, 0.88, 1.08, false, 1, true
			)
			environment_progress.emit(14, TOTAL_LOAD_STEPS, "Sakura & Forest")
		14:
			_setup_ice_world_segments_and_gates()
			environment_progress.emit(15, TOTAL_LOAD_STEPS, "Ice Bridge & Frost Gates")
		15:
			_setup_ice_world_obstacles_and_dragons()
			environment_progress.emit(16, TOTAL_LOAD_STEPS, "Ice Dragons & Crystals")
		16:
			_setup_fire_dragon_obstacle_pool()
			is_world_loaded = true
			set_mode_theme(active_mode)
			reset_track()
			environment_progress.emit(17, TOTAL_LOAD_STEPS, "Fire Dragon & Worlds Ready!")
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

	# OPAQUE UNSHADED high-visibility accent materials (zero alpha-blend overdraw on mobile GPUs!)
	mat_pink_glow = StandardMaterial3D.new()
	mat_pink_glow.albedo_color = Color(1.0, 0.24, 0.78)
	mat_pink_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	mat_slide_warn = StandardMaterial3D.new()
	mat_slide_warn.albedo_color = Color(0.16, 0.92, 1.0)
	mat_slide_warn.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	mat_torii_seal = StandardMaterial3D.new()
	mat_torii_seal.albedo_color = Color(1.0, 0.20, 0.14)
	mat_torii_seal.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	mat_shield_glow = StandardMaterial3D.new()
	mat_shield_glow.albedo_color = Color(0.16, 0.95, 1.0) # Electric Cyan
	mat_shield_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	mat_magnet_glow = StandardMaterial3D.new()
	mat_magnet_glow.albedo_color = Color(0.88, 0.24, 1.0) # Neon Purple-Magenta
	mat_magnet_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	mat_boost_glow = StandardMaterial3D.new()
	mat_boost_glow.albedo_color = Color(1.0, 0.24, 0.12) # Fiery Red-Orange
	mat_boost_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	mat_mult_glow = StandardMaterial3D.new()
	mat_mult_glow.albedo_color = Color(1.0, 0.84, 0.14) # Royal Gold
	mat_mult_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	mat_revive_glow = StandardMaterial3D.new()
	mat_revive_glow.albedo_color = Color(0.26, 0.64, 1.0) # Sapphire Blue
	mat_revive_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	mat_goblin_skin = StandardMaterial3D.new()
	mat_goblin_skin.albedo_color = Color(0.28, 0.64, 0.22)
	mat_goblin_skin.roughness = 0.65

	mat_goblin_ring = StandardMaterial3D.new()
	mat_goblin_ring.albedo_color = Color(1.0, 0.20, 0.12)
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

	var snow_albedo: Texture2D = _load_tex_safe("res://assets/textures/snow_ground_albedo.png")
	mat_snow_bank = StandardMaterial3D.new()
	if snow_albedo != null:
		mat_snow_bank.albedo_texture = snow_albedo
	else:
		mat_snow_bank.albedo_color = Color(0.84, 0.94, 1.0)
	mat_snow_bank.roughness = 0.88
	mat_snow_bank.uv1_scale = Vector3(5.0, 4.0, 1.0)
	mat_snow_bank.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	var ice_road_albedo: Texture2D = _load_tex_safe("res://assets/textures/ice_road_albedo.png")
	var ice_road_normal: Texture2D = _load_tex_safe("res://assets/textures/ice_road_normal.png")
	var ice_trim_albedo: Texture2D = _load_tex_safe("res://assets/textures/ice_trim_albedo.png")

	mat_ice_road = StandardMaterial3D.new()
	if ice_road_albedo != null:
		mat_ice_road.albedo_texture = ice_road_albedo
	else:
		mat_ice_road.albedo_color = Color(0.28, 0.72, 0.98)
	if ice_road_normal != null:
		mat_ice_road.normal_texture = ice_road_normal
		mat_ice_road.normal_scale = 0.85
		mat_ice_road.normal_enabled = false
	mat_ice_road.roughness = 0.34
	mat_ice_road.metallic = 0.08
	mat_ice_road.uv1_scale = Vector3(1.5, 3.0, 1.0)
	mat_ice_road.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	mat_ice_trim = StandardMaterial3D.new()
	if ice_trim_albedo != null:
		mat_ice_trim.albedo_texture = ice_trim_albedo
	else:
		mat_ice_trim.albedo_color = Color(0.46, 0.80, 0.98)
	mat_ice_trim.roughness = 0.42
	mat_ice_trim.uv1_scale = Vector3(1.0, 2.0, 1.0)
	mat_ice_trim.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	mat_ice_base = StandardMaterial3D.new()
	mat_ice_base.albedo_color = Color(0.32, 0.68, 0.94)
	mat_ice_base.roughness = 0.30
	mat_ice_base.metallic = 0.12

	mat_ice_lane = StandardMaterial3D.new()
	mat_ice_lane.albedo_color = Color(0.46, 0.96, 1.0)
	mat_ice_lane.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	mat_ice_dragon_ring = StandardMaterial3D.new()
	mat_ice_dragon_ring.albedo_color = Color(0.26, 0.86, 1.0)
	mat_ice_dragon_ring.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

func _create_shared_meshes() -> void:
	mesh_road = BoxMesh.new()
	mesh_road.size = Vector3(9.6, 0.8, SEGMENT_LENGTH)

	mesh_sticker_quad = QuadMesh.new()
	mesh_sticker_quad.size = Vector2(1.75, 1.75)

	mesh_curb_base = BoxMesh.new()
	mesh_curb_base.size = Vector3(1.15, 1.35, SEGMENT_LENGTH)

	mesh_curb_cap = BoxMesh.new()
	mesh_curb_cap.size = Vector3(0.72, 0.34, SEGMENT_LENGTH)

	mesh_jungle_bank = BoxMesh.new()
	mesh_jungle_bank.size = Vector3(26.0, 1.2, SEGMENT_LENGTH + 0.2)

	mesh_lane_strip = BoxMesh.new()
	mesh_lane_strip.size = Vector3(0.09, 0.022, SEGMENT_LENGTH - 1.2)

	mesh_center_medallion = BoxMesh.new()
	mesh_center_medallion.size = Vector3(0.45, 0.024, 0.45)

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
	mesh_crystal_ring.top_radius = 1.24
	mesh_crystal_ring.bottom_radius = 1.32
	mesh_crystal_ring.height = 0.05
	mesh_crystal_ring.radial_segments = 14
	mesh_crystal_ring.rings = 1

	mesh_slide_warn_bar = BoxMesh.new()
	mesh_slide_warn_bar.size = Vector3(2.30, 0.08, 0.34)

	mesh_torii_seal_bar = BoxMesh.new()
	mesh_torii_seal_bar.size = Vector3(2.26, 0.32, 0.32)

	mesh_powerup_ring = TorusMesh.new()
	mesh_powerup_ring.inner_radius = 0.78
	mesh_powerup_ring.outer_radius = 0.86
	mesh_powerup_ring.rings = 14
	mesh_powerup_ring.ring_segments = 6

	mesh_powerup_beam = CylinderMesh.new()
	mesh_powerup_beam.top_radius = 0.12
	mesh_powerup_beam.bottom_radius = 0.36
	mesh_powerup_beam.height = 2.0
	mesh_powerup_beam.radial_segments = 8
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
		var px: float = side * 5.65
		carved_even_parts.append({"mesh": mesh_pillar_shaft, "xf": Transform3D(Basis.IDENTITY, Vector3(px, 2.35, 0.0))})
		dark_even_parts.append({"mesh": mesh_pillar_base, "xf": Transform3D(Basis.IDENTITY, Vector3(px, 0.38, 0.0))})
		dark_even_parts.append({"mesh": mesh_pillar_cap, "xf": Transform3D(Basis.IDENTITY, Vector3(px, 4.30, 0.0))})
		dark_even_parts.append({"mesh": mesh_brazier_bowl, "xf": Transform3D(Basis.IDENTITY, Vector3(px, 4.64, 0.0))})
		flame_parts.append({"mesh": mesh_flame_orb, "xf": Transform3D(Basis.from_scale(Vector3(0.65, 0.72, 0.65)), Vector3(px, 4.98, 0.0))})

	# Clean, crisp dual lane lines only (no busy floor diamond tiles!)
	var gold_parts: Array[Dictionary] = []
	for div_x: float in [-1.35, 1.35]:
		gold_parts.append({"mesh": mesh_lane_strip, "xf": Transform3D(Basis.IDENTITY, Vector3(div_x, 0.012, 0.0))})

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

	var temple_holder := Node3D.new()
	root.add_child(temple_holder)
	_temple_seg_holders.append(temple_holder)

	# 1. Standard Full 3-Lane Stone Road + Gold Lane Lines (100% Solid Continuous Bridge)
	var road_full: MeshInstance3D = _make_mesh(mesh_road, mat_stone_floor, Vector3(0.0, -0.4, 0.0))
	temple_holder.add_child(road_full)
	var gold_inlays: MeshInstance3D = _make_mesh(_seg_gold_inlays, mat_gold_inlay, Vector3.ZERO)
	temple_holder.add_child(gold_inlays)

	temple_holder.add_child(_make_mesh(_seg_moss_both, mat_moss_stone, Vector3.ZERO))
	temple_holder.add_child(_make_mesh(_seg_banks_both, mat_jungle_bank, Vector3.ZERO))

	if seg_index % 2 == 0:
		temple_holder.add_child(_make_mesh(_seg_carved_even, mat_carved_trim, Vector3.ZERO))
		temple_holder.add_child(_make_mesh(_seg_dark_even, mat_dark_stone, Vector3.ZERO))
		temple_holder.add_child(_make_mesh(_seg_flames_even, mat_flame, Vector3.ZERO))
	else:
		temple_holder.add_child(_make_mesh(_seg_carved_odd, mat_carved_trim, Vector3.ZERO))

	var holder := Node3D.new()
	temple_holder.add_child(holder)
	segment_scenery_holders.append(holder)

	var ice_holder := Node3D.new()
	ice_holder.visible = false
	root.add_child(ice_holder)
	_ice_seg_holders.append(ice_holder)

	_seg_data.append({
		"root": root,
		"road_full": road_full,
		"gold_inlays": gold_inlays,
		"mode": SEG_MODE_NORMAL,
		"warned": false
	})
	return root

func _configure_segment_layout(seg_idx: int, mode: int, _safe_lane: int = 0) -> void:
	if seg_idx < 0 or seg_idx >= _seg_data.size():
		return
	var sd: Dictionary = _seg_data[seg_idx]
	sd["mode"] = SEG_MODE_NORMAL
	sd["warned"] = false
	(sd["road_full"] as Node3D).visible = true
	(sd["gold_inlays"] as Node3D).visible = true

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
		_hurdle_pool.append({"node": n, "visual": visual, "active": false, "warned": false})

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
		_arch_pool.append({"node": n, "visual": visual, "active": false, "warned": false})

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
		_torii_pool.append({"node": n, "visual": visual, "active": false, "warned": false})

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
		mi.extra_cull_margin = 16.0
		mi.ignore_occlusion_culling = true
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
	var coin_meshes: Array[Dictionary] = _extract_normalized_meshes(coin_path, 0.72, true, false)
	if coin_meshes.is_empty():
		return
	var md: Dictionary = coin_meshes[0]
	_coin_mmi.multimesh.mesh = md["mesh"]
	_coin_mmi.material_override = md["mat"]
	_coin_mesh_xf = md["local_xf"]

# ---------------------------------------------------------------------------
# 2. CLEAN SINGLE-LANE TREE ARCH SLIDE-UNDER OBSTACLE (2.85m tall x 2.45m wide!)
# ---------------------------------------------------------------------------
func _upgrade_tree_arch_slide_pool() -> void:
	var arch_path: String = _find_asset_path(
		["res://tree arch 3d model-reduced.glb", "res://processed/models/tree_arch.glb"],
		["tree arch", "tree_arch"]
	)
	if arch_path == "":
		return
	var raw_meshes: Array[Dictionary] = _extract_normalized_meshes(arch_path, 2.85, false, true)
	if raw_meshes.is_empty():
		return

	var sz: Vector3 = raw_meshes[0]["aabb_size"]
	var rotate_90: bool = sz.z > sz.x * 1.12
	var span_w: float = sz.z if rotate_90 else sz.x
	var width_fix: float = clampf(2.45 / maxf(span_w, 0.25), 0.72, 1.25)

	for entry: Dictionary in _arch_pool:
		var visual: Node3D = entry["visual"]
		_clear_children(visual)
		visual.add_child(_make_mesh(mesh_slide_warn_bar, mat_slide_warn, Vector3(0.0, 0.025, 0.0)))
		var holder := Node3D.new()
		if rotate_90:
			holder.rotation_degrees.y = 90.0
		holder.scale = Vector3(width_fix, 1.0, width_fix)
		holder.position = Vector3(0.0, -0.04, 0.0)
		_attach_mesh_entries(holder, raw_meshes, 115.0)
		visual.add_child(holder)

# ---------------------------------------------------------------------------
# 3. CLEAN SINGLE-LANE UPRIGHT TWISTED TREE (1.95m tall — Jump Over OR Swipe!)
# ---------------------------------------------------------------------------
func _upgrade_twisted_tree_jump_pool() -> void:
	var twist_path: String = _find_asset_path(
		["res://twisted tree 3d model-reduced.glb", "res://processed/models/twisted_tree.glb"],
		["twisted tree", "twisted_tree", "twisted"]
	)
	if twist_path == "":
		return
	var raw_meshes: Array[Dictionary] = _extract_normalized_meshes(twist_path, 1.95, false, true)
	if raw_meshes.is_empty():
		return

	for entry: Dictionary in _hurdle_pool:
		var visual: Node3D = entry["visual"]
		_clear_children(visual)
		var holder := Node3D.new()
		holder.rotation_degrees = Vector3.ZERO
		holder.scale = Vector3(0.95, 1.0, 0.95)
		holder.position = Vector3(0.0, -0.04, 0.0)
		_attach_mesh_entries(holder, raw_meshes, 115.0)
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
					m.visibility_range_end = 115.0
					m.extra_cull_margin = 16.0
					m.ignore_occlusion_culling = true
					visible_meshes.append(m)

				var ref_meshes: Array[MeshInstance3D] = core_meshes if not core_meshes.is_empty() else visible_meshes
				if not ref_meshes.is_empty():
					var core_aabb: AABB = _compute_combined_aabb(root3d, ref_meshes)
					# Clean single-lane 1.85m blazing chair obstacle
					var s_h: float = 1.85 / maxf(core_aabb.size.y, 0.01)
					var horiz_max: float = maxf(core_aabb.size.x, core_aabb.size.z)
					var s_w: float = 2.10 / maxf(horiz_max, 0.01)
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
					var fire_base_ring := _make_mesh(mesh_crystal_ring, mat_ember, Vector3(0.0, 0.04, 0.0))
					fire_base_ring.extra_cull_margin = 16.0
					pivot.add_child(fire_base_ring)
					var flame_core := _make_mesh(mesh_flame_orb, mat_ember, Vector3(0.0, 0.72, 0.0))
					flame_core.scale = Vector3(1.55, 1.85, 1.55)
					flame_core.extra_cull_margin = 16.0
					pivot.add_child(flame_core)
					var flame_top := _make_mesh(mesh_flame_orb, mat_flame, Vector3(0.0, 1.32, 0.0))
					flame_top.scale = Vector3(1.05, 1.40, 1.05)
					flame_top.extra_cull_margin = 16.0
					pivot.add_child(flame_top)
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
			"active": false,
			"warned": false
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
	var raw_meshes: Array[Dictionary] = _extract_normalized_meshes(torii_path, 3.05, false, false)
	if raw_meshes.is_empty():
		return

	var sz: Vector3 = raw_meshes[0]["aabb_size"]
	var rotate_90: bool = sz.z > sz.x * 1.12
	var span_w: float = sz.z if rotate_90 else sz.x
	var fit_scale: float = clampf(2.45 / maxf(span_w, 0.25), 0.72, 1.22)

	for entry: Dictionary in _torii_pool:
		var visual: Node3D = entry["visual"]
		_clear_children(visual)
		# Dual solid glowing red/ember barrier beams so Torii Gate never looks like an open empty pass-through!
		visual.add_child(_make_mesh(mesh_torii_seal_bar, mat_torii_seal, Vector3(0.0, 0.42, 0.0)))
		visual.add_child(_make_mesh(mesh_torii_seal_bar, mat_ember, Vector3(0.0, 0.84, 0.0)))
		visual.add_child(_make_mesh(mesh_hurdle_cap, mat_dark_stone, Vector3(-1.05, 0.50, 0.0)))
		visual.add_child(_make_mesh(mesh_hurdle_cap, mat_dark_stone, Vector3(1.05, 0.50, 0.0)))
		var holder := Node3D.new()
		if rotate_90:
			holder.rotation_degrees.y = 90.0
		holder.scale = Vector3(fit_scale, fit_scale, fit_scale)
		_attach_mesh_entries(holder, raw_meshes, 115.0)
		visual.add_child(holder)

# ---------------------------------------------------------------------------
# 6. GIANT 2.95M RIGGED RUNNING FANTASY GOBLIN OBSTACLE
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
					# Imposing 2.60m tall Goblin strictly within its lane!
					var s: float = clampf(2.60 / maxf(aabb.size.y, 0.01), 0.005, 500.0)
					root3d.scale = Vector3(s * 1.05, s, s * 1.05)
					var c: Vector3 = aabb.get_center()
					root3d.position = Vector3(-c.x * s * 1.05, -aabb.position.y * s, -c.z * s * 1.05)
					root3d.rotation_degrees.y = 0.0
					for m: MeshInstance3D in meshes:
						m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						m.visibility_range_end = 115.0
						m.extra_cull_margin = 16.0
						m.ignore_occlusion_culling = true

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
			"active": false,
			"warned": false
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
# 7. FIVE COLOR-CODED GLOWING POWERUP POOLS (4 Custom Stickers + 3D Magnet!)
# ---------------------------------------------------------------------------
func _make_sticker_pickup_pivot(tex_path: String, glow_mat: StandardMaterial3D, quad_scale: float = 1.0) -> Dictionary:
	var pivot := Node3D.new()
	pivot.position = Vector3(0.0, 1.45, 0.0)

	var tex: Texture2D = _load_tex_safe(tex_path)
	if tex != null:
		var smat := StandardMaterial3D.new()
		smat.albedo_texture = tex
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.cull_mode = BaseMaterial3D.CULL_DISABLED
		smat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var quad_mi := _make_mesh(mesh_sticker_quad, smat, Vector3.ZERO)
		quad_mi.scale = Vector3(quad_scale, quad_scale, 1.0)
		quad_mi.visibility_range_end = 115.0
		pivot.add_child(quad_mi)
	else:
		var disc := CylinderMesh.new()
		disc.top_radius = 0.65
		disc.bottom_radius = 0.65
		disc.height = 0.16
		pivot.add_child(_make_mesh(disc, glow_mat, Vector3.ZERO, Vector3(90.0, 0.0, 0.0)))

	# Distinct colored outer glowing halo ring around every sticker!
	var aura_ring := _make_mesh(mesh_powerup_ring, glow_mat, Vector3.ZERO)
	aura_ring.scale = Vector3(1.18, 1.18, 1.18)
	aura_ring.visibility_range_end = 115.0
	pivot.add_child(aura_ring)
	return {"pivot": pivot, "ring": aura_ring}

func _setup_powerup_pools() -> void:
	# 1. SHIELD STICKER (Electric Cyan Glow — Old caps_shild.glb removed!)
	for i: int in range(SHIELD_POOL_SIZE):
		var root := Node3D.new()
		root.visible = false
		root.position = Vector3(0.0, -40.0, 40.0)
		var built: Dictionary = _make_sticker_pickup_pivot("res://assets/textures/sticker_shield.png", mat_shield_glow, 1.02)
		root.add_child(built["pivot"])
		add_child(root)
		_shield_pool.append({"node": root, "pivot": built["pivot"], "ring": built["ring"], "phase": float(i) * 2.0, "is_sticker": true, "active": false})

	# 2. COIN MAGNET (magnet.glb — Neon Purple-Magenta Glow)
	var magnet_path: String = _find_asset_path(
		["res://magnet.glb", "res://processed/models/magnet.glb"],
		["magnet"]
	)
	var magnet_meshes: Array[Dictionary] = _extract_normalized_meshes(magnet_path, 1.40, true, false)
	for i: int in range(MAGNET_POOL_SIZE):
		var root := Node3D.new()
		root.visible = false
		root.position = Vector3(0.0, -40.0, 40.0)
		var pivot := Node3D.new()
		pivot.position = Vector3(0.0, 1.42, 0.0)
		if not magnet_meshes.is_empty():
			_attach_mesh_entries(pivot, magnet_meshes, 115.0)
		else:
			var mag_box := BoxMesh.new()
			mag_box.size = Vector3(0.84, 0.84, 0.30)
			pivot.add_child(_make_mesh(mag_box, mat_magnet_glow, Vector3.ZERO))
		var aura_ring := _make_mesh(mesh_powerup_ring, mat_magnet_glow, Vector3.ZERO)
		pivot.add_child(aura_ring)
		root.add_child(pivot)
		add_child(root)
		_magnet_pool.append({"node": root, "pivot": pivot, "ring": aura_ring, "phase": float(i) * 2.3, "is_sticker": false, "active": false})

	# 3. TURBO SPEED BOOST STICKER ("RUNNING NEVER STOP" — Fiery Red-Orange Glow)
	for i: int in range(BOOST_POOL_SIZE):
		var root := Node3D.new()
		root.visible = false
		root.position = Vector3(0.0, -40.0, 40.0)
		var built: Dictionary = _make_sticker_pickup_pivot("res://assets/textures/sticker_speed.png", mat_boost_glow, 1.08)
		root.add_child(built["pivot"])
		add_child(root)
		_boost_pool.append({"node": root, "pivot": built["pivot"], "ring": built["ring"], "phase": float(i) * 1.8, "is_sticker": true, "active": false})

	# 4. 2X COINS & SCORE STICKER ("2X CROWN FIRE" — Royal Gold Glow)
	for i: int in range(MULT_POOL_SIZE):
		var root := Node3D.new()
		root.visible = false
		root.position = Vector3(0.0, -40.0, 40.0)
		var built: Dictionary = _make_sticker_pickup_pivot("res://assets/textures/sticker_2x.png", mat_mult_glow, 1.05)
		root.add_child(built["pivot"])
		add_child(root)
		_mult_pool.append({"node": root, "pivot": built["pivot"], "ring": built["ring"], "phase": float(i) * 2.1, "is_sticker": true, "active": false})

	# 5. RARE REVIVAL DIAMOND HEART STICKER (Spawns every 4-5 min — Sapphire Blue Glow!)
	for i: int in range(REVIVE_POOL_SIZE):
		var root := Node3D.new()
		root.visible = false
		root.position = Vector3(0.0, -40.0, 40.0)
		var built: Dictionary = _make_sticker_pickup_pivot("res://assets/textures/sticker_revive.png", mat_revive_glow, 1.12)
		root.add_child(built["pivot"])
		add_child(root)
		_revive_pool.append({"node": root, "pivot": built["pivot"], "ring": built["ring"], "phase": float(i) * 2.5, "is_sticker": true, "active": false})

func _animate_active_powerups(t: float, dt: float) -> void:
	for pool: Array[Dictionary] in [_shield_pool, _magnet_pool, _boost_pool, _mult_pool, _revive_pool]:
		for entry: Dictionary in pool:
			if not bool(entry["active"]):
				continue
			var pivot: Node3D = entry["pivot"]
			var ring: MeshInstance3D = entry["ring"]
			var ph: float = float(entry["phase"])
			if bool(entry.get("is_sticker", false)):
				# Keep sticker artwork vividly facing player while pulsing & gently swaying!
				pivot.rotation.y = sin(t * 2.6 + ph) * 0.30
				var pulse: float = 1.0 + sin(t * 5.2 + ph) * 0.08
				pivot.scale = Vector3(pulse, pulse, pulse)
				ring.rotation.z += dt * 3.0
				ring.rotation.x = sin(t * 2.4 + ph) * 0.42
			else:
				pivot.rotation.y += dt * 3.4
				ring.rotation.x += dt * 2.6
			pivot.position.y = 1.44 + sin(t * 4.5 + ph) * 0.18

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
		var temple_gate := Node3D.new()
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
						m.visibility_range_end = 105.0
					align_pivot.add_child(root3d)
					temple_gate.add_child(align_pivot)
				else:
					root3d.queue_free()
					_build_fallback_gate(temple_gate)
			else:
				_build_fallback_gate(temple_gate)
		else:
			_build_fallback_gate(temple_gate)

		gate_holder.add_child(temple_gate)
		_gate_temple_nodes.append(temple_gate)

		var ice_gate := Node3D.new()
		ice_gate.visible = false
		gate_holder.add_child(ice_gate)
		_gate_ice_nodes.append(ice_gate)

		gate_holder.position = Vector3(0.0, 0.0, -44.0 - float(i) * GATE_SPACING)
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
	var mesh_set: Array[Dictionary] = _extract_normalized_meshes(mandir_path, 10.6, false, false)
	if mesh_set.is_empty():
		return

	# 2 GRAND unobstructed alternating Mandirs (Left on seg 1, Right on seg 3)
	var vis_end: float = maxf(_scenery_vis_range, 96.0)
	var placements: Array[Array] = [[1, -1.0], [3, 1.0]]
	for pl: Array in placements:
		var seg_idx: int = int(pl[0])
		var side: float = float(pl[1])
		if seg_idx < 0 or seg_idx >= segment_scenery_holders.size():
			continue
		var holder: Node3D = segment_scenery_holders[seg_idx]
		var shrine := Node3D.new()
		shrine.position = Vector3(side * 10.2, 0.30, -2.0)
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
		_intro_props.append({"node": shrine, "base_scale": Vector3.ONE, "seg_idx": seg_idx, "side_idx": 0, "delay": 0.0})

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
	_ancient_tree_meshes = _extract_normalized_meshes(tree_path, 9.8, false, true)
	if not _ancient_tree_meshes.is_empty():
		_attach_mesh_set_to_segments(_ancient_tree_meshes, [0, 2, 4], 10.8, 13.4, -0.35, 0.88, 1.10, false, 1)
	_build_upright_ancient_tree_obstacle_pool()

func _build_upright_ancient_tree_obstacle_pool() -> void:
	for i: int in range(ANCIENT_OBS_POOL_SIZE):
		var root := Node3D.new()
		root.visible = false
		root.position = Vector3(0.0, -40.0, 40.0)

		var visual := Node3D.new()
		if not _ancient_tree_meshes.is_empty():
			# Clean upright single-lane 3.55m Ancient Tree (won't block neighboring lanes!)
			var upright_pivot := Node3D.new()
			upright_pivot.scale = Vector3(0.36, 0.36, 0.36)
			upright_pivot.position = Vector3(0.0, -0.05, 0.0)
			upright_pivot.rotation_degrees = Vector3.ZERO
			_attach_mesh_entries(upright_pivot, _ancient_tree_meshes, 115.0)
			visual.add_child(upright_pivot)
		else:
			var trunk := CylinderMesh.new()
			trunk.top_radius = 0.48
			trunk.bottom_radius = 0.64
			trunk.height = 4.6
			visual.add_child(_make_mesh(trunk, mat_wood_beam, Vector3(0.0, 2.3, 0.0)))

		root.add_child(visual)
		add_child(root)
		_ancient_obs_pool.append({"node": root, "visual": visual, "active": false, "warned": false})

# ---------------------------------------------------------------------------
# 10. TOWERING 3.25M RIGGED PINK CRYSTAL OBSTACLE POOL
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
					# Clean single-lane 2.75m tall x 2.10m wide glowing crystal obstacle!
					var s_h: float = 2.75 / maxf(aabb.size.y, 0.01)
					var horiz_max: float = maxf(aabb.size.x, aabb.size.z)
					var s_w: float = 2.10 / maxf(horiz_max, 0.01)
					var s: float = clampf(minf(s_h, s_w), 0.01, 500.0)
					root3d.scale = Vector3(s, s, s)
					var c: Vector3 = aabb.get_center()
					root3d.position = Vector3(-c.x * s, -aabb.position.y * s, -c.z * s)
					for m: MeshInstance3D in meshes:
						m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						m.visibility_range_end = 115.0
						m.extra_cull_margin = 16.0
						m.ignore_occlusion_culling = true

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
						# Animate 6 key crystal spikes (3x faster mobile CPU skinning!)
						var bcount: int = mini(skel.get_bone_count(), 6)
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

		root.add_child(pivot)
		add_child(root)
		_crystal_pool.append({
			"node": root,
			"pivot": pivot,
			"skeleton": skel,
			"bones": bone_data,
			"has_baked_anim": has_baked_anim,
			"phase": float(i) * 1.7,
			"active": false,
			"warned": false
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
# 10B. ICE KINGDOM WORLD BUILDERS (Seamless Crystal Ice Road, Gates, Trees & Dragons)
# ---------------------------------------------------------------------------
func _setup_ice_world_segments_and_gates() -> void:
	var pine_meshes: Array[Dictionary] = _extract_normalized_meshes("res://assets/ice_world/snowy_pine_tree_3d_model.glb", 11.2, false, false)
	var ice_tree_meshes: Array[Dictionary] = _extract_normalized_meshes("res://assets/ice_world/snowy_ice_tree_3d_model.glb", 10.4, false, false)

	for si: int in range(_ice_seg_holders.size()):
		var ih: Node3D = _ice_seg_holders[si]
		# 100% Flat, Seamless Crystal Ice Road + Glowing Lane Guides + Snowy Banks + Frosted Curbs & Pillars
		ih.add_child(_make_mesh(mesh_road, mat_ice_road, Vector3(0.0, -0.40, 0.0)))
		ih.add_child(_make_mesh(_seg_gold_inlays, mat_ice_lane, Vector3(0.0, 0.004, 0.0)))
		ih.add_child(_make_mesh(_seg_moss_both, mat_ice_base, Vector3.ZERO))
		ih.add_child(_make_mesh(_seg_banks_both, mat_snow_bank, Vector3.ZERO))
		if si % 2 == 0:
			ih.add_child(_make_mesh(_seg_carved_even, mat_ice_trim, Vector3.ZERO))
			ih.add_child(_make_mesh(_seg_dark_even, mat_ice_base, Vector3.ZERO))
			ih.add_child(_make_mesh(_seg_flames_even, mat_ice_lane, Vector3.ZERO))
		else:
			ih.add_child(_make_mesh(_seg_carved_odd, mat_ice_trim, Vector3.ZERO))

		# Towering Roadside Snowy Pine Trees (both sides on every segment)
		if not pine_meshes.is_empty():
			for side: float in [-1.0, 1.0]:
				var pine_root := Node3D.new()
				var p_sc: float = _rng.randf_range(0.90, 1.15)
				pine_root.position = Vector3(side * _rng.randf_range(7.8, 10.6), -0.22, _rng.randf_range(-7.5, 7.5))
				pine_root.scale = Vector3(p_sc, p_sc, p_sc)
				pine_root.rotation.y = _rng.randf_range(0.0, TAU)
				_attach_mesh_entries(pine_root, pine_meshes, _scenery_vis_range)
				ih.add_child(pine_root)

		# Prominent Snowy Frosted Trees on segments [0, 2, 4]
		if not ice_tree_meshes.is_empty() and (si % 2 == 0):
			for side: float in [-1.0, 1.0]:
				var it_root := Node3D.new()
				var i_sc: float = _rng.randf_range(0.92, 1.16)
				it_root.position = Vector3(side * _rng.randf_range(8.8, 11.4), -0.18, _rng.randf_range(-5.5, 5.5))
				it_root.scale = Vector3(i_sc, i_sc, i_sc)
				it_root.rotation.y = _rng.randf_range(0.0, TAU)
				_attach_mesh_entries(it_root, ice_tree_meshes, _scenery_vis_range)
				ih.add_child(it_root)

	# Giant 20.5m Overhead Ice Arch Gates
	var arch_gate_meshes: Array[Dictionary] = _extract_normalized_meshes("res://assets/ice_world/ice_arch_3d_model.glb", 13.2, false, false)
	for gi: int in range(_gate_ice_nodes.size()):
		var igate: Node3D = _gate_ice_nodes[gi]
		if not arch_gate_meshes.is_empty():
			var sz: Vector3 = arch_gate_meshes[0]["aabb_size"]
			var fit_w: float = clampf(GATE_TARGET_WIDTH / maxf(sz.x, 0.25), 0.70, 1.35)
			var gholder := Node3D.new()
			gholder.scale = Vector3(fit_w, fit_w, fit_w)
			gholder.position = Vector3(0.0, -0.20, 0.0)
			_attach_mesh_entries(gholder, arch_gate_meshes, 108.0)
			igate.add_child(gholder)
		else:
			_build_fallback_gate(igate)

func _setup_ice_world_obstacles_and_dragons() -> void:
	# 1. Tall 3.85m Single-Lane Ice Arch (Slide Down!)
	var arch_obs_meshes: Array[Dictionary] = _extract_normalized_meshes("res://assets/ice_world/ice_arch_3d_model.glb", 3.85, false, false)
	for i: int in range(ICE_ARCH_POOL_SIZE):
		var root := Node3D.new()
		root.visible = false
		root.position = Vector3(0.0, -40.0, 40.0)
		var visual := Node3D.new()
		visual.add_child(_make_mesh(mesh_slide_warn_bar, mat_slide_warn, Vector3(0.0, 0.025, 0.0)))
		if not arch_obs_meshes.is_empty():
			var sz: Vector3 = arch_obs_meshes[0]["aabb_size"]
			var wfix: float = clampf(2.68 / maxf(sz.x, 0.25), 0.35, 1.15)
			var hld := Node3D.new()
			hld.scale = Vector3(wfix, 1.0, maxf(wfix, 0.65))
			hld.position = Vector3(0.0, -0.04, 0.0)
			_attach_mesh_entries(hld, arch_obs_meshes, 115.0)
			visual.add_child(hld)
		else:
			visual.add_child(_make_mesh(mesh_arch_beam, mat_ice_base, Vector3(0.0, 1.88, 0.0)))
		root.add_child(visual)
		add_child(root)
		_ice_arch_pool.append({"node": root, "visual": visual, "active": false, "warned": false})

	# 2. Low Sharp Crystal Ice Barrier (Jump Up Over!)
	var hurdle_meshes: Array[Dictionary] = _extract_normalized_meshes("res://assets/ice_world/ice_crystal_formation_3d_model.glb", 1.28, false, false)
	for i: int in range(ICE_HURDLE_POOL_SIZE):
		var root := Node3D.new()
		root.visible = false
		root.position = Vector3(0.0, -40.0, 40.0)
		var visual := Node3D.new()
		if not hurdle_meshes.is_empty():
			var sz: Vector3 = hurdle_meshes[0]["aabb_size"]
			var wfix: float = clampf(2.50 / maxf(sz.x, 0.25), 0.55, 1.45)
			var dfix: float = clampf(1.05 / maxf(sz.z, 0.25), 0.50, 1.25)
			var hld := Node3D.new()
			hld.scale = Vector3(wfix, 1.0, dfix)
			hld.position = Vector3(0.0, -0.04, 0.0)
			_attach_mesh_entries(hld, hurdle_meshes, 115.0)
			visual.add_child(hld)
			visual.add_child(_make_mesh(mesh_hurdle_glow, mat_ice_lane, Vector3(0.0, 0.85, 0.0)))
		else:
			visual.add_child(_make_mesh(mesh_hurdle_body, mat_ice_base, Vector3(0.0, 0.40, 0.0)))
			visual.add_child(_make_mesh(mesh_hurdle_glow, mat_ice_lane, Vector3(0.0, 0.72, 0.0)))
		root.add_child(visual)
		add_child(root)
		_ice_hurdle_pool.append({"node": root, "visual": visual, "active": false, "warned": false})

	# 3. Towering 4.10m Ice Crystal Spire (Swipe Left/Right!)
	var crystal_meshes: Array[Dictionary] = _extract_normalized_meshes("res://assets/ice_world/ice_crystal_formation_3d_model.glb", 4.10, false, false)
	for i: int in range(ICE_CRYSTAL_POOL_SIZE):
		var root := Node3D.new()
		root.visible = false
		root.position = Vector3(0.0, -40.0, 40.0)
		var pivot := Node3D.new()
		if not crystal_meshes.is_empty():
			var sz: Vector3 = crystal_meshes[0]["aabb_size"]
			var wfix: float = clampf(2.45 / maxf(maxf(sz.x, sz.z), 0.25), 0.45, 1.20)
			var hld := Node3D.new()
			hld.scale = Vector3(wfix, 1.0, wfix)
			_attach_mesh_entries(hld, crystal_meshes, 115.0)
			pivot.add_child(hld)
		else:
			_build_fallback_pink_crystal(pivot)
		pivot.add_child(_make_mesh(mesh_crystal_ring, mat_ice_dragon_ring, Vector3(0.0, 0.04, 0.0)))
		root.add_child(pivot)
		add_child(root)
		_ice_crystal_pool.append({"node": root, "pivot": pivot, "phase": float(i) * 1.5, "active": false, "warned": false})

	# Giant roadside Ice Crystal formations on alternating snowy segments (1, 3, 4)
	var big_crystal_meshes: Array[Dictionary] = _extract_normalized_meshes("res://assets/ice_world/ice_crystal_formation_3d_model.glb", 6.8, false, false)
	if not big_crystal_meshes.is_empty():
		for si: int in [1, 3, 4]:
			if si < _ice_seg_holders.size():
				var ih: Node3D = _ice_seg_holders[si]
				for side: float in [-1.0, 1.0]:
					var cr := Node3D.new()
					cr.position = Vector3(side * _rng.randf_range(7.4, 9.8), -0.18, _rng.randf_range(-6.0, 6.0))
					var csc: float = _rng.randf_range(0.88, 1.15)
					cr.scale = Vector3(csc, csc, csc)
					cr.rotation.y = _rng.randf_range(0.0, TAU)
					_attach_mesh_entries(cr, big_crystal_meshes, _scenery_vis_range)
					ih.add_child(cr)

	# 4. Towering 5.4m / 4.8m Center-Track Tree Obstacles (Snowy Pine + Snowy Ice Tree — Swipe Left/Right!)
	var pine_obs_meshes: Array[Dictionary] = _extract_normalized_meshes("res://assets/ice_world/snowy_pine_tree_3d_model.glb", 5.40, false, false)
	var ice_tree_obs_meshes: Array[Dictionary] = _extract_normalized_meshes("res://assets/ice_world/snowy_ice_tree_3d_model.glb", 4.80, false, false)
	for i: int in range(ICE_PINE_POOL_SIZE):
		var root := Node3D.new()
		root.visible = false
		root.position = Vector3(0.0, -40.0, 40.0)
		var visual := Node3D.new()
		var use_meshes: Array[Dictionary] = pine_obs_meshes if (i % 2 == 0 or ice_tree_obs_meshes.is_empty()) else ice_tree_obs_meshes
		if not use_meshes.is_empty():
			var sz: Vector3 = use_meshes[0]["aabb_size"]
			var wfix: float = clampf(2.55 / maxf(maxf(sz.x, sz.z), 0.25), 0.45, 1.35)
			var hld := Node3D.new()
			hld.scale = Vector3(wfix, 1.0, wfix)
			hld.position = Vector3(0.0, -0.05, 0.0)
			_attach_mesh_entries(hld, use_meshes, 115.0)
			visual.add_child(hld)
		else:
			visual.add_child(_make_mesh(mesh_monolith_body, mat_ice_base, Vector3(0.0, 1.45, 0.0)))
		root.add_child(visual)
		add_child(root)
		_ice_pine_pool.append({"node": root, "visual": visual, "active": false, "warned": false})

	# 5. Hovering / Charging Giant 2.95m Ice Dragon Boss Obstacles + Grand Ice Dragon Landmarks!
	var dragon_obs_meshes: Array[Dictionary] = _extract_normalized_meshes("res://assets/ice_world/ice_dragon_3d_model_Clone1.glb", 3.05, false, false)
	for i: int in range(ICE_DRAGON_POOL_SIZE):
		var root := Node3D.new()
		root.visible = false
		root.position = Vector3(0.0, -40.0, 40.0)
		var pivot := Node3D.new()
		pivot.position = Vector3(0.0, 0.35, 0.0)
		if not dragon_obs_meshes.is_empty():
			var sz: Vector3 = dragon_obs_meshes[0]["aabb_size"]
			var wfix: float = clampf(3.45 / maxf(sz.x, 0.25), 0.72, 1.35)
			var hld := Node3D.new()
			hld.scale = Vector3(wfix, maxf(wfix, 0.96), wfix)
			_attach_mesh_entries(hld, dragon_obs_meshes, 115.0)
			pivot.add_child(hld)
		else:
			_build_fallback_goblin(pivot)
		root.add_child(pivot)
		root.add_child(_make_mesh(mesh_crystal_ring, mat_ice_dragon_ring, Vector3(0.0, 0.04, 0.0)))
		add_child(root)
		_ice_dragon_pool.append({"node": root, "pivot": pivot, "phase": float(i) * 1.8, "active": false, "warned": false})

	var big_dragon_meshes: Array[Dictionary] = _extract_normalized_meshes("res://assets/ice_world/ice_dragon_3d_model_Clone1.glb", 7.2, false, false)
	if not big_dragon_meshes.is_empty():
		var placements: Array[Array] = [[1, -1.0], [3, 1.0]]
		for pl: Array in placements:
			var seg_idx: int = int(pl[0])
			var side: float = float(pl[1])
			if seg_idx < 0 or seg_idx >= _ice_seg_holders.size():
				continue
			var ih: Node3D = _ice_seg_holders[seg_idx]
			var shrine := Node3D.new()
			shrine.position = Vector3(side * 10.2, 0.45, -2.0)
			shrine.rotation_degrees.y = 36.0 if side < 0.0 else -36.0
			shrine.add_child(_make_mesh(mesh_mandir_plinth, mat_ice_base, Vector3(0.0, -0.45, 0.0)))
			var dr_piv := Node3D.new()
			_attach_mesh_entries(dr_piv, big_dragon_meshes, maxf(_scenery_vis_range, 96.0))
			shrine.add_child(dr_piv)
			ih.add_child(shrine)
			_ice_guardian_dragons.append({"pivot": dr_piv, "phase": float(seg_idx) * 1.4})

func _animate_ice_world(t: float) -> void:
	for entry: Dictionary in _ice_dragon_pool:
		if not bool(entry["active"]):
			continue
		var n: Node3D = entry["node"]
		if not is_instance_valid(n) or n.position.z < -56.0 or n.position.z > 8.0:
			continue
		var ph: float = float(entry["phase"])
		var pivot: Node3D = entry["pivot"]
		pivot.position.y = 0.48 + sin(t * 4.8 + ph) * 0.24
		pivot.rotation.z = sin(t * 5.2 + ph) * 0.14
		pivot.rotation.x = 0.12 + cos(t * 3.8 + ph) * 0.06
	for entry: Dictionary in _ice_crystal_pool:
		if not bool(entry["active"]):
			continue
		var n: Node3D = entry["node"]
		if not is_instance_valid(n) or n.position.z < -48.0 or n.position.z > 6.0:
			continue
		var ph: float = float(entry["phase"])
		var pivot: Node3D = entry["pivot"]
		var pulse: float = 1.0 + sin(t * 3.2 + ph) * 0.04
		pivot.scale = Vector3(pulse, 1.0 + sin(t * 2.5 + ph) * 0.05, pulse)
	for g: Dictionary in _ice_guardian_dragons:
		var piv: Node3D = g["pivot"]
		if is_instance_valid(piv):
			var ph: float = float(g["phase"])
			piv.position.y = sin(t * 2.2 + ph) * 0.28
			piv.rotation.z = sin(t * 1.7 + ph) * 0.05

# ---------------------------------------------------------------------------
# 10C. ANIMATED FIRE DRAGON OBSTACLE POOL (4 DISTINCT DODGE BEHAVIORS!)
# ---------------------------------------------------------------------------
func _collect_dragon_fire_nodes(node: Node, out_nodes: Array[Node3D]) -> void:
	if node is Node3D:
		var low: String = node.name.to_lower()
		if low == "fireouter" or low == "firemid" or low == "firecore":
			out_nodes.append(node as Node3D)
	for child: Node in node.get_children():
		_collect_dragon_fire_nodes(child, out_nodes)

func _setup_fire_dragon_obstacle_pool() -> void:
	var dragon_path: String = "res://assets/dragon/dragon_with_fire.glb"
	var packed_dragon: PackedScene = null
	if ResourceLoader.exists(dragon_path):
		var res: Resource = load(dragon_path)
		if res is PackedScene:
			packed_dragon = res as PackedScene

	for i: int in range(FIRE_DRAGON_POOL_SIZE):
		var root := Node3D.new()
		root.visible = false
		root.position = Vector3(0.0, -40.0, 40.0)

		var pivot := Node3D.new()
		var ap: AnimationPlayer = null
		var fire_nodes: Array[Node3D] = []

		if packed_dragon != null:
			var inst: Node = packed_dragon.instantiate()
			if inst is Node3D:
				var root3d: Node3D = inst as Node3D
				_strip_collisions(root3d)
				var meshes: Array[MeshInstance3D] = []
				_collect_meshes(root3d, meshes)
				if not meshes.is_empty():
					var body_meshes: Array[MeshInstance3D] = []
					for m: MeshInstance3D in meshes:
						var mlow: String = m.name.to_lower()
						if mlow != "fireouter" and mlow != "firemid" and mlow != "firecore":
							body_meshes.append(m)
					var ref_meshes: Array[MeshInstance3D] = body_meshes if not body_meshes.is_empty() else meshes
					var aabb: AABB = _compute_combined_aabb(root3d, ref_meshes)
					# Giant ~2.75m+ tall / ~3.65m wingspan Fire Dragon clearly towering over the 1.88m Hero!
					var s_h: float = 2.95 / maxf(aabb.size.y, 0.01)
					var s_w: float = 3.70 / maxf(aabb.size.z, 0.01)
					var s: float = clampf(minf(s_h, s_w), 0.01, 500.0)
					root3d.scale = Vector3(s, s, s)
					var c: Vector3 = aabb.get_center()
					root3d.position = Vector3(-c.x * s, -aabb.position.y * s, -c.z * s)
					for m: MeshInstance3D in meshes:
						m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						m.visibility_range_end = 115.0
						m.extra_cull_margin = 16.0
						m.ignore_occlusion_culling = true
					_collect_dragon_fire_nodes(root3d, fire_nodes)
					ap = _find_animation_player(root3d)
					if ap != null:
						ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
					# Dragon faces -X in model space -> +90 deg Y on align_pivot aims head & fire +Z toward incoming player!
					var align_pivot := Node3D.new()
					align_pivot.rotation_degrees.y = 90.0
					align_pivot.add_child(root3d)
					pivot.add_child(align_pivot)
				else:
					root3d.queue_free()
					_build_fallback_goblin(pivot)
			else:
				_build_fallback_goblin(pivot)
		else:
			_build_fallback_goblin(pivot)

		root.add_child(pivot)
		var slide_bar := _make_mesh(mesh_slide_warn_bar, mat_slide_warn, Vector3(0.0, 0.04, 0.0))
		slide_bar.extra_cull_margin = 16.0
		var overhead_beam := _make_mesh(mesh_arch_trim, mat_slide_warn, Vector3(0.0, 1.15, 0.0))
		overhead_beam.extra_cull_margin = 16.0
		slide_bar.add_child(overhead_beam)
		slide_bar.visible = false
		root.add_child(slide_bar)
		var ring := _make_mesh(mesh_crystal_ring, mat_boost_glow, Vector3(0.0, 0.04, 0.0))
		ring.extra_cull_margin = 16.0
		ring.visible = true
		root.add_child(ring)
		add_child(root)
		_fire_dragon_pool.append({
			"node": root,
			"pivot": pivot,
			"anim_player": ap,
			"fire_nodes": fire_nodes,
			"slide_bar": slide_bar,
			"ring": ring,
			"behavior": 0,
			"start_lane": 0,
			"target_lane": 0,
			"phase": float(i) * 1.45,
			"active": false,
			"warned": false
		})

func _set_fire_dragon_flame(entry: Dictionary, enabled: bool, t: float) -> void:
	var fnodes: Array = entry["fire_nodes"]
	for idx: int in range(fnodes.size()):
		var fn: Node3D = fnodes[idx] as Node3D
		if not is_instance_valid(fn):
			continue
		if enabled:
			var px: float = 1.12 + sin(t * 22.0 + float(idx)) * 0.14
			var pyz: float = 1.06 + cos(t * 18.0 + float(idx)) * 0.12
			fn.visible = true
			fn.scale = Vector3(px, pyz, pyz)
			fn.rotation.x = t * (4.5 + float(idx) * 2.0)
		else:
			fn.scale = Vector3(0.0001, 0.0001, 0.0001)

func _animate_active_fire_dragons(t: float, dt: float) -> void:
	for entry: Dictionary in _fire_dragon_pool:
		if not bool(entry["active"]):
			continue
		var n: Node3D = entry["node"]
		if not is_instance_valid(n) or n.position.z < -62.0 or n.position.z > 8.0:
			continue
		var ap: AnimationPlayer = entry["anim_player"]
		if ap != null:
			ap.advance(dt)
		var behavior: int = int(entry["behavior"])
		var ph: float = float(entry["phase"])
		var pivot: Node3D = entry["pivot"]
		_set_fire_dragon_flame(entry, behavior == 1, t + ph)
		match behavior:
			0:
				# Swoop right above slide clearance (clearly in player sightline!)
				pivot.position.y = 1.22 + sin(t * 5.6 + ph) * 0.06
				pivot.rotation.z = sin(t * 3.4 + ph) * 0.06
			1:
				# Grounded fire-breather
				pivot.position.y = 0.04
				pivot.rotation.z = sin(t * 2.4 + ph) * 0.03
			2:
				# Low snapping tail-whip / bite
				pivot.position.y = 0.0
				pivot.rotation.z = sin(t * 4.2 + ph) * 0.04
			_:
				# Swooping lane-crosser banking toward target lane
				pivot.position.y = 0.68 + sin(t * 6.4 + ph) * 0.14
				var dir_x: float = signf(float(int(entry["target_lane"]) - int(entry["start_lane"])))
				pivot.rotation.z = -dir_x * 0.28 + sin(t * 5.0 + ph) * 0.06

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
	for pool: Array[Dictionary] in [
		_hurdle_pool, _arch_pool, _torii_pool, _crystal_pool, _ancient_obs_pool, _goblin_pool,
		_ice_hurdle_pool, _ice_arch_pool, _ice_crystal_pool, _ice_pine_pool, _ice_dragon_pool,
		_fire_dragon_pool
	]:
		for entry: Dictionary in pool:
			if bool(entry["active"]):
				var n: Node3D = entry["node"]
				if is_instance_valid(n) and n.position.z > -44.0 and n.position.z < 10.0:
					entry["active"] = false
					n.visible = false
	for entry: Dictionary in _fire_pool:
		if bool(entry["active"]):
			var n: Node3D = entry["node"]
			if is_instance_valid(n) and n.position.z > -44.0 and n.position.z < 10.0:
				entry["active"] = false
				_set_fire_entry_playing(entry, false)
				n.visible = false
	# Restore any nearby Broken Bridge / Single-Lane Bridge back to solid 3-lane road on revive!
	for si: int in range(segments.size()):
		var sz: float = segments[si].position.z
		if sz > -38.0 and sz < 16.0:
			_configure_segment_layout(si, SEG_MODE_NORMAL, 0)

func reset_track() -> void:
	_deactivate_pool(_hurdle_pool)
	_deactivate_pool(_arch_pool)
	_deactivate_pool(_torii_pool)
	_deactivate_pool(_crystal_pool)
	_deactivate_pool(_ancient_obs_pool)
	_deactivate_pool(_goblin_pool)
	_deactivate_pool(_ice_hurdle_pool)
	_deactivate_pool(_ice_arch_pool)
	_deactivate_pool(_ice_crystal_pool)
	_deactivate_pool(_ice_pine_pool)
	_deactivate_pool(_ice_dragon_pool)
	_deactivate_pool(_fire_dragon_pool)
	_deactivate_pool(_shield_pool)
	_deactivate_pool(_magnet_pool)
	_deactivate_pool(_boost_pool)
	_deactivate_pool(_mult_pool)
	_deactivate_pool(_revive_pool)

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
	_revive_spawn_queued = false
	for i: int in range(segments.size()):
		var z_pos: float = -float(i) * SEGMENT_LENGTH
		segments[i].position = Vector3(0.0, 0.0, z_pos)
		_configure_segment_layout(i, SEG_MODE_NORMAL, 0)
		if is_world_loaded and i >= 2:
			_populate_segment(i, z_pos)

	for gi: int in range(gates.size()):
		if is_instance_valid(gates[gi]):
			gates[gi].position = Vector3(0.0, 0.0, -44.0 - float(gi) * GATE_SPACING)

func _try_activate_pool(pool: Array[Dictionary], lane: int, z_pos: float) -> bool:
	for entry: Dictionary in pool:
		if not bool(entry["active"]):
			entry["active"] = true
			entry["warned"] = false
			var n: Node3D = entry["node"]
			n.position = Vector3(float(lane) * LANE_WIDTH, 0.0, z_pos)
			n.visible = true
			return true
	return false

func _try_activate_fire_obstacle(lane: int, z_pos: float) -> bool:
	for entry: Dictionary in _fire_pool:
		if not bool(entry["active"]):
			entry["active"] = true
			entry["warned"] = false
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
			entry["warned"] = false
			var n: Node3D = entry["node"]
			var visual: Node3D = entry["visual"]
			n.position = Vector3(float(lane) * LANE_WIDTH, 0.0, z_pos)
			visual.position = Vector3.ZERO
			visual.rotation_degrees = Vector3(0.0, _rng.randf_range(0.0, 360.0), 0.0)
			n.visible = true
			return true
	return false

func _try_activate_ice_tree(lane: int, z_pos: float) -> bool:
	var n_trees: int = _ice_pine_pool.size()
	if n_trees == 0:
		return false
	var start_idx: int = _spawned_index % n_trees
	for step_i: int in range(n_trees):
		var entry: Dictionary = _ice_pine_pool[(start_idx + step_i) % n_trees]
		if not bool(entry["active"]):
			entry["active"] = true
			entry["warned"] = false
			var n: Node3D = entry["node"]
			n.position = Vector3(float(lane) * LANE_WIDTH, 0.0, z_pos)
			n.visible = true
			return true
	return false

func _pick_dragon_anim(ap: AnimationPlayer, candidates: Array[String]) -> void:
	if ap == null:
		return
	var raw_list: PackedStringArray = ap.get_animation_list()
	for cand: String in candidates:
		for r: String in raw_list:
			if r.to_lower() == cand.to_lower():
				var anim_res: Animation = ap.get_animation(r)
				if anim_res != null:
					anim_res.loop_mode = Animation.LOOP_LINEAR
				ap.play(r, 0.08)
				ap.advance(0.02)
				return
	if not raw_list.is_empty():
		var fallback: String = raw_list[0]
		var anim_res2: Animation = ap.get_animation(fallback)
		if anim_res2 != null:
			anim_res2.loop_mode = Animation.LOOP_LINEAR
		ap.play(fallback, 0.08)
		ap.advance(0.02)

func _try_activate_fire_dragon(lane: int, z_pos: float, behavior_override: int = -1) -> Dictionary:
	for entry: Dictionary in _fire_dragon_pool:
		if not bool(entry["active"]):
			var behavior: int = behavior_override if (behavior_override >= 0 and behavior_override <= 3) else ((_spawned_index % 4) if _spawned_index <= 14 else _rng.randi_range(0, 3))
			var start_l: int = clampi(lane, -1, 1)
			var target_l: int = start_l
			if behavior == 3:
				if start_l == -1:
					target_l = 0
				elif start_l == 1:
					target_l = 0
				else:
					target_l = -1 if _rng.randf() < 0.5 else 1
			entry["active"] = true
			entry["warned"] = false
			entry["behavior"] = behavior
			entry["start_lane"] = start_l
			entry["target_lane"] = target_l
			var n: Node3D = entry["node"]
			var pivot: Node3D = entry["pivot"]
			var slide_bar: MeshInstance3D = entry["slide_bar"]
			var ring: MeshInstance3D = entry["ring"]
			var ap: AnimationPlayer = entry["anim_player"]
			n.position = Vector3(float(start_l) * LANE_WIDTH, 0.0, z_pos)
			pivot.rotation = Vector3.ZERO
			match behavior:
				0:
					# Swoop High: Hovering right above slide clearance — SLIDE UNDER!
					pivot.position = Vector3(0.0, 1.22, 0.0)
					slide_bar.visible = true
					ring.visible = false
					_pick_dragon_anim(ap, ["Fly", "Hover", "Glide"])
					_set_fire_dragon_flame(entry, false, _anim_time)
				1:
					# Fire Breath: Guarding lane with 3D fire jet — SWIPE LEFT/RIGHT!
					pivot.position = Vector3(0.0, 0.04, 0.0)
					slide_bar.visible = false
					ring.visible = true
					_pick_dragon_anim(ap, ["Fire Breath", "Roar"])
					_set_fire_dragon_flame(entry, true, _anim_time)
				2:
					# Low Tail Whip / Bite: Grounded attack — JUMP OVER OR SWIPE!
					pivot.position = Vector3(0.0, 0.0, 0.0)
					slide_bar.visible = false
					ring.visible = true
					_pick_dragon_anim(ap, ["Tail Whip", "Bite", "Rear Up"])
					_set_fire_dragon_flame(entry, false, _anim_time)
				_:
					# Lane Cross: Sweeps laterally across adjacent lane — WATCH DIRECTION & SWIPE!
					pivot.position = Vector3(0.0, 0.68, 0.0)
					slide_bar.visible = false
					ring.visible = true
					var cross_anims: Array[String] = ["Bank Right", "Fly Fast"] if target_l > start_l else ["Bank Left", "Fly Fast"]
					_pick_dragon_anim(ap, cross_anims)
					_set_fire_dragon_flame(entry, false, _anim_time)
			n.visible = true
			return {"ok": true, "jumpable": (behavior == 2), "avoid_lane": target_l, "is_cross": (behavior == 3)}
	return {"ok": false, "jumpable": false, "avoid_lane": lane, "is_cross": false}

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

func _populate_segment(seg_idx: int, z_center: float) -> void:
	_spawned_index += 1

	# Difficulty-driven track pacing (Easy / Medium / Hard) — always solid 3-lane road!
	var dual_start: int = 26 if difficulty_mode == 0 else (16 if difficulty_mode == 1 else 8)
	var dual_chance: float = 0.10 if difficulty_mode == 0 else (0.20 if difficulty_mode == 1 else 0.34)
	var pwr_every: int = 3 if difficulty_mode == 0 else 4

	_configure_segment_layout(seg_idx, SEG_MODE_NORMAL, 0)

	# --- STANDARD 3-LANE ROAD (Temple/Jungle/Sky vs. Ice Kingdom!) ---
	var blocked_lane: int = _rng.randi_range(-1, 1)
	var avoid_lane: int = blocked_lane
	var is_jumpable: bool = false
	var allow_dual: bool = true

	if _spawned_index == 2 or (_spawned_index % 3 == 0 and _rng.randf() < 0.72):
		var dr_res: Dictionary = _try_activate_fire_dragon(blocked_lane, z_center - 1.5)
		if bool(dr_res["ok"]):
			is_jumpable = bool(dr_res["jumpable"])
			avoid_lane = int(dr_res["avoid_lane"])
			if bool(dr_res.get("is_cross", false)):
				allow_dual = false
		elif active_mode == 3:
			_try_activate_pool(_ice_crystal_pool, blocked_lane, z_center)
		else:
			_try_activate_pool(_hurdle_pool, blocked_lane, z_center)
			is_jumpable = true
	elif active_mode == 3:
		var roll_ice: float = _rng.randf()
		if roll_ice < 0.20 and _try_activate_pool(_ice_arch_pool, blocked_lane, z_center):
			is_jumpable = false
		elif roll_ice < 0.38 and _try_activate_pool(_ice_hurdle_pool, blocked_lane, z_center):
			is_jumpable = true
		elif roll_ice < 0.56 and _try_activate_pool(_ice_crystal_pool, blocked_lane, z_center):
			is_jumpable = false
		elif roll_ice < 0.76 and _try_activate_ice_tree(blocked_lane, z_center):
			is_jumpable = false
		elif roll_ice < 0.90 and _try_activate_pool(_ice_dragon_pool, blocked_lane, z_center - 4.0):
			is_jumpable = false
		else:
			var dr_ice: Dictionary = _try_activate_fire_dragon(blocked_lane, z_center - 2.0)
			if bool(dr_ice["ok"]):
				is_jumpable = bool(dr_ice["jumpable"])
				avoid_lane = int(dr_ice["avoid_lane"])
				if bool(dr_ice.get("is_cross", false)):
					allow_dual = false
			else:
				_try_activate_pool(_ice_crystal_pool, blocked_lane, z_center)
				is_jumpable = false
	elif _spawned_index >= 5 and (_spawned_index % 8 == 5):
		if _try_activate_upright_ancient_tree(blocked_lane, z_center):
			is_jumpable = false
		else:
			_try_activate_pool(_hurdle_pool, blocked_lane, z_center)
			is_jumpable = true
	else:
		var roll: float = _rng.randf()
		if roll < 0.16:
			_try_activate_pool(_arch_pool, blocked_lane, z_center)
			is_jumpable = false
		elif roll < 0.31:
			_try_activate_pool(_hurdle_pool, blocked_lane, z_center)
			is_jumpable = true
		elif roll < 0.44 and _try_activate_fire_obstacle(blocked_lane, z_center):
			is_jumpable = true
		elif roll < 0.58:
			_try_activate_pool(_torii_pool, blocked_lane, z_center)
			is_jumpable = true
		elif roll < 0.72 and _try_activate_pool(_goblin_pool, blocked_lane, z_center - 4.0):
			is_jumpable = false
		elif roll < 0.88:
			var dr_t: Dictionary = _try_activate_fire_dragon(blocked_lane, z_center - 2.0)
			if bool(dr_t["ok"]):
				is_jumpable = bool(dr_t["jumpable"])
				avoid_lane = int(dr_t["avoid_lane"])
				if bool(dr_t.get("is_cross", false)):
					allow_dual = false
			else:
				_try_activate_pool(_crystal_pool, blocked_lane, z_center)
		elif _try_activate_pool(_crystal_pool, blocked_lane, z_center):
			is_jumpable = false
		else:
			_try_activate_pool(_torii_pool, blocked_lane, z_center)
			is_jumpable = true

	# Glowing Powerups (or rare 4-5 min Diamond Revival Heart!)
	var powerup_lane: int = -99
	if _revive_spawn_queued:
		for _ptry: int in range(6):
			var pcand: int = _rng.randi_range(-1, 1)
			if pcand != blocked_lane and pcand != avoid_lane:
				powerup_lane = pcand
				break
		if powerup_lane == -99:
			powerup_lane = 0 if blocked_lane != 0 else 1
		if _try_activate_pool(_revive_pool, powerup_lane, z_center + 8.5):
			_revive_spawn_queued = false
	elif _spawned_index >= 2 and (_spawned_index % pwr_every == 2):
		for _ptry2: int in range(6):
			var pcand2: int = _rng.randi_range(-1, 1)
			if pcand2 != blocked_lane and pcand2 != avoid_lane:
				powerup_lane = pcand2
				break
		if powerup_lane == -99:
			powerup_lane = 0 if blocked_lane != 0 else 1
		_spawn_next_powerup(powerup_lane, z_center + 8.5)

	# Difficulty-scaled secondary obstacle (always leaves 1+ clear lane!)
	if allow_dual and _spawned_index >= dual_start and _rng.randf() < dual_chance:
		var other_lane: int = -99
		for _otry: int in range(6):
			var ocand: int = _rng.randi_range(-1, 1)
			if ocand != blocked_lane and ocand != avoid_lane:
				other_lane = ocand
				break
		if other_lane != -99 and other_lane != powerup_lane:
			if active_mode == 3:
				if _rng.randf() < 0.5:
					_try_activate_pool(_ice_hurdle_pool, other_lane, z_center - 10.5)
				else:
					_try_activate_pool(_ice_arch_pool, other_lane, z_center - 10.5)
			else:
				if _rng.randf() < 0.5:
					_try_activate_pool(_hurdle_pool, other_lane, z_center - 10.5)
				else:
					_try_activate_pool(_arch_pool, other_lane, z_center - 10.5)

	# 4 Spinning 3D Stylized Coins in a crisp clean line
	var coin_lane: int = blocked_lane
	if not is_jumpable or _rng.randf() < 0.65:
		for _try_i: int in range(6):
			var cand: int = _rng.randi_range(-1, 1)
			if cand != blocked_lane and cand != powerup_lane:
				coin_lane = cand
				break
	for step: int in range(4):
		var cz: float = z_center + 5.5 - float(step) * 3.0
		var cy: float = 1.05
		if coin_lane == blocked_lane and is_jumpable:
			cy = 2.25 if (step == 1 or step == 2) else 1.50
		_activate_coin(coin_lane, cy, cz)

func _spawn_next_powerup(lane: int, z_pos: float) -> void:
	match _powerup_cycle % 4:
		0: _try_activate_pool(_boost_pool, lane, z_pos)
		1: _try_activate_pool(_mult_pool, lane, z_pos)
		2: _try_activate_pool(_shield_pool, lane, z_pos)
		_: _try_activate_pool(_magnet_pool, lane, z_pos)
	_powerup_cycle += 1

func advance_track(delta: float, speed: float, player_pos: Vector3, player_sliding: bool, shield_active: bool = false, magnet_active: bool = false, boost_active: bool = false) -> void:
	var dz: float = speed * delta
	var px: float = player_pos.x
	var py: float = player_pos.y
	var hit_detected: bool = false
	var smash_through: bool = shield_active or boost_active

	# 1. Scroll & recycle solid 3-lane track segments
	var min_z: float = 0.0
	for seg: Node3D in segments:
		seg.position.z += dz
		if seg.position.z < min_z:
			min_z = seg.position.z

	for si: int in range(segments.size()):
		var seg: Node3D = segments[si]
		if seg.position.z > SEGMENT_LENGTH:
			var new_z: float = min_z - SEGMENT_LENGTH
			seg.position.z = new_z
			min_z = new_z
			_populate_segment(si, new_z)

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
		if not n.visible or absf(n.position.y) > 1.5:
			entry["active"] = false
			continue
		n.position.z += dz
		var oz: float = n.position.z
		if not bool(entry.get("warned", false)) and oz > -26.0 and oz < -10.0:
			entry["warned"] = true
			hazard_warning.emit("jump", "↑ LOW OBSTACLE — SWIPE UP TO JUMP!", Color(1.0, 0.72, 0.16))
		if oz > 10.0:
			entry["active"] = false
			n.visible = false
		elif oz > -0.46 and oz < 0.22 and absf(n.position.x - px) < 0.72 and py < 0.78:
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
		if not n.visible or absf(n.position.y) > 1.5:
			entry["active"] = false
			continue
		n.position.z += dz
		var oz: float = n.position.z
		if not bool(entry.get("warned", false)) and oz > -26.0 and oz < -10.0:
			entry["warned"] = true
			hazard_warning.emit("swipe", "← → BLOCKED LANE — SWIPE LEFT OR RIGHT!", Color(1.0, 0.42, 0.78))
		if oz > 10.0:
			entry["active"] = false
			n.visible = false
		elif oz > -0.50 and oz < 0.24 and absf(n.position.x - px) < 0.72 and py < 2.35:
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
		if not n.visible or absf(n.position.y) > 1.5:
			entry["active"] = false
			continue
		n.position.z += dz
		var oz: float = n.position.z
		if not bool(entry.get("warned", false)) and oz > -26.0 and oz < -10.0:
			entry["warned"] = true
			hazard_warning.emit("slide", "↓ TREE ARCH — SWIPE DOWN TO SLIDE!", Color(0.18, 0.94, 1.0))
		if oz > 10.0:
			entry["active"] = false
			n.visible = false
		elif oz > -0.48 and oz < 0.24 and absf(n.position.x - px) < 0.76 and (not player_sliding) and py < 1.80:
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
		if not n.visible or absf(n.position.y) > 1.5:
			entry["active"] = false
			continue
		n.position.z += dz
		var oz: float = n.position.z
		if not bool(entry.get("warned", false)) and oz > -26.0 and oz < -10.0:
			entry["warned"] = true
			hazard_warning.emit("swipe", "← → TORII GATE — SWIPE LEFT/RIGHT OR JUMP!", Color(1.0, 0.44, 0.34))
		if oz > 10.0:
			entry["active"] = false
			n.visible = false
		elif oz > -0.48 and oz < 0.22 and absf(n.position.x - px) < 0.72 and py < 1.05:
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
		if not n.visible or absf(n.position.y) > 1.5:
			entry["active"] = false
			_set_fire_entry_playing(entry, false)
			continue
		n.position.z += dz
		var oz: float = n.position.z
		if not bool(entry.get("warned", false)) and oz > -26.0 and oz < -10.0:
			entry["warned"] = true
			hazard_warning.emit("jump", "↑ FIRE OBSTACLE — SWIPE UP TO JUMP!", Color(1.0, 0.54, 0.14))
		if oz > 10.0:
			entry["active"] = false
			_set_fire_entry_playing(entry, false)
			n.visible = false
		elif oz > -0.48 and oz < 0.22 and absf(n.position.x - px) < 0.72 and py < 0.85:
			if smash_through:
				entry["active"] = false
				_set_fire_entry_playing(entry, false)
				n.visible = false
				if not boost_active:
					hit_detected = true
			elif not hit_detected:
				hit_detected = true

	# 8. BIG 2.60m Rigged Charging Goblins (Synchronized with track so they never overtake other lanes!)
	for entry: Dictionary in _goblin_pool:
		if not bool(entry["active"]):
			continue
		var n: Node3D = entry["node"]
		if not n.visible or absf(n.position.y) > 1.5:
			entry["active"] = false
			continue
		n.position.z += dz
		var oz: float = n.position.z
		if not bool(entry.get("warned", false)) and oz > -28.0 and oz < -10.0:
			entry["warned"] = true
			hazard_warning.emit("swipe", "← → CHARGING GOBLIN — SWIPE LEFT OR RIGHT!", Color(1.0, 0.30, 0.24))
		if oz > 10.0:
			entry["active"] = false
			n.visible = false
		elif oz > -0.52 and oz < 0.26 and absf(n.position.x - px) < 0.74 and py < 2.25:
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
		if not n.visible or absf(n.position.y) > 1.5:
			entry["active"] = false
			continue
		n.position.z += dz
		var oz: float = n.position.z
		if not bool(entry.get("warned", false)) and oz > -26.0 and oz < -10.0:
			entry["warned"] = true
			hazard_warning.emit("swipe", "← → CRYSTAL BLOCK — SWIPE LEFT OR RIGHT!", Color(1.0, 0.34, 0.86))
		if oz > 10.0:
			entry["active"] = false
			n.visible = false
		elif oz > -0.50 and oz < 0.24 and absf(n.position.x - px) < 0.72 and py < 2.10:
			if smash_through:
				entry["active"] = false
				n.visible = false
				if not boost_active:
					hit_detected = true
			elif not hit_detected:
				hit_detected = true

	# 9B. Ice Kingdom Obstacles (Ice Hurdle, Ice Arch, Ice Crystals, Snowy Pine & Swooping Ice Dragon!)
	for entry: Dictionary in _ice_hurdle_pool:
		if not bool(entry["active"]):
			continue
		var n: Node3D = entry["node"]
		if not n.visible or absf(n.position.y) > 1.5:
			entry["active"] = false
			continue
		n.position.z += dz
		var oz: float = n.position.z
		if not bool(entry.get("warned", false)) and oz > -26.0 and oz < -10.0:
			entry["warned"] = true
			hazard_warning.emit("jump", "↑ ICE HURDLE — SWIPE UP TO JUMP!", Color(0.42, 0.92, 1.0))
		if oz > 10.0:
			entry["active"] = false
			n.visible = false
		elif oz > -0.46 and oz < 0.22 and absf(n.position.x - px) < 0.72 and py < 0.78:
			if smash_through:
				entry["active"] = false
				n.visible = false
				if not boost_active:
					hit_detected = true
			elif not hit_detected:
				hit_detected = true

	for entry: Dictionary in _ice_arch_pool:
		if not bool(entry["active"]):
			continue
		var n: Node3D = entry["node"]
		if not n.visible or absf(n.position.y) > 1.5:
			entry["active"] = false
			continue
		n.position.z += dz
		var oz: float = n.position.z
		if not bool(entry.get("warned", false)) and oz > -26.0 and oz < -10.0:
			entry["warned"] = true
			hazard_warning.emit("slide", "↓ ICE ARCH — SWIPE DOWN TO SLIDE!", Color(0.24, 0.96, 1.0))
		if oz > 10.0:
			entry["active"] = false
			n.visible = false
		elif oz > -0.48 and oz < 0.24 and absf(n.position.x - px) < 0.76 and (not player_sliding) and py < 1.80:
			if smash_through:
				entry["active"] = false
				n.visible = false
				if not boost_active:
					hit_detected = true
			elif not hit_detected:
				hit_detected = true

	for entry: Dictionary in _ice_crystal_pool:
		if not bool(entry["active"]):
			continue
		var n: Node3D = entry["node"]
		if not n.visible or absf(n.position.y) > 1.5:
			entry["active"] = false
			continue
		n.position.z += dz
		var oz: float = n.position.z
		if not bool(entry.get("warned", false)) and oz > -26.0 and oz < -10.0:
			entry["warned"] = true
			hazard_warning.emit("swipe", "← → ICE CRYSTALS — SWIPE LEFT OR RIGHT!", Color(0.56, 0.88, 1.0))
		if oz > 10.0:
			entry["active"] = false
			n.visible = false
		elif oz > -0.50 and oz < 0.24 and absf(n.position.x - px) < 0.72 and py < 2.15:
			if smash_through:
				entry["active"] = false
				n.visible = false
				if not boost_active:
					hit_detected = true
			elif not hit_detected:
				hit_detected = true

	for entry: Dictionary in _ice_pine_pool:
		if not bool(entry["active"]):
			continue
		var n: Node3D = entry["node"]
		if not n.visible or absf(n.position.y) > 1.5:
			entry["active"] = false
			continue
		n.position.z += dz
		var oz: float = n.position.z
		if not bool(entry.get("warned", false)) and oz > -26.0 and oz < -10.0:
			entry["warned"] = true
			hazard_warning.emit("swipe", "← → GIANT ICE TREE — SWIPE LEFT OR RIGHT!", Color(0.76, 0.96, 1.0))
		if oz > 10.0:
			entry["active"] = false
			n.visible = false
		elif oz > -0.50 and oz < 0.24 and absf(n.position.x - px) < 0.74 and py < 2.35:
			if smash_through:
				entry["active"] = false
				n.visible = false
				if not boost_active:
					hit_detected = true
			elif not hit_detected:
				hit_detected = true

	for entry: Dictionary in _ice_dragon_pool:
		if not bool(entry["active"]):
			continue
		var n: Node3D = entry["node"]
		if not n.visible or absf(n.position.y) > 1.5:
			entry["active"] = false
			continue
		n.position.z += dz
		var oz: float = n.position.z
		if not bool(entry.get("warned", false)) and oz > -28.0 and oz < -10.0:
			entry["warned"] = true
			hazard_warning.emit("swipe", "❄ ICE DRAGON — SWIPE LEFT OR RIGHT!", Color(0.32, 0.82, 1.0))
		if oz > 10.0:
			entry["active"] = false
			n.visible = false
		elif oz > -0.52 and oz < 0.26 and absf(n.position.x - px) < 0.76 and py < 2.25:
			if smash_through:
				entry["active"] = false
				n.visible = false
				if not boost_active:
					hit_detected = true
			elif not hit_detected:
				hit_detected = true

	# 9C. Animated Fire Dragon (4 Attack Styles: Swoop High, Fire Breath, Low Tail, Lane-Cross!)
	for entry: Dictionary in _fire_dragon_pool:
		if not bool(entry["active"]):
			continue
		var n: Node3D = entry["node"]
		if not n.visible or absf(n.position.y) > 1.5:
			entry["active"] = false
			continue
		var behavior: int = int(entry["behavior"])
		n.position.z += dz
		var oz: float = n.position.z
		if behavior == 3:
			var sx: float = float(int(entry["start_lane"])) * LANE_WIDTH
			var tx: float = float(int(entry["target_lane"])) * LANE_WIDTH
			var u: float = clampf((oz - (-38.0)) / 22.0, 0.0, 1.0)
			var smooth_u: float = u * u * (3.0 - 2.0 * u)
			n.position.x = lerpf(sx, tx, smooth_u)

		if not bool(entry.get("warned", false)) and oz > -30.0 and oz < -10.0:
			entry["warned"] = true
			match behavior:
				0:
					hazard_warning.emit("dragon_slide", "🐉 SWOOPING DRAGON — SWIPE DOWN TO SLIDE!", Color(0.18, 0.94, 1.0))
				1:
					hazard_warning.emit("dragon_fire", "🔥 FIRE DRAGON BREATH — SWIPE LEFT OR RIGHT!", Color(1.0, 0.44, 0.14))
				2:
					hazard_warning.emit("dragon_jump", "🐉 DRAGON TAIL WHIP — SWIPE UP TO JUMP!", Color(1.0, 0.78, 0.20))
				_:
					var dir_txt: String = "RIGHT →" if int(entry["target_lane"]) > int(entry["start_lane"]) else "← LEFT"
					hazard_warning.emit("dragon_cross", "⚡ FLYING DRAGON (%s) — DODGE LANE!" % dir_txt, Color(1.0, 0.34, 0.62))

		if oz > 10.0:
			entry["active"] = false
			n.visible = false
		else:
			var dx_ok: bool = absf(n.position.x - px) < 0.74
			var hit_dragon: bool = false
			if dx_ok:
				match behavior:
					0:
						hit_dragon = (oz > -0.48 and oz < 0.24) and (not player_sliding) and py < 2.05
					1:
						hit_dragon = (oz > -0.54 and oz < 0.22) and py < 2.15
					2:
						hit_dragon = (oz > -0.48 and oz < 0.22) and py < 0.85
					_:
						hit_dragon = (oz > -0.52 and oz < 0.24) and py < 2.15
			if hit_dragon:
				if smash_through:
					entry["active"] = false
					n.visible = false
					if not boost_active:
						hit_detected = true
				elif not hit_detected:
					hit_detected = true

	# 10. All 5 Glowing Powerup Pickups (Shield, Magnet, Speed Boost, 2X Coins, Diamond Revival Heart!)
	for entry: Dictionary in _shield_pool:
		if not bool(entry["active"]):
			continue
		var n: Node3D = entry["node"]
		n.position.z += dz
		if n.position.z > 10.0:
			entry["active"] = false
			n.visible = false
		elif absf(n.position.z) < 1.32 and absf(n.position.x - px) < 1.30:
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
		elif absf(n.position.z) < 1.32 and absf(n.position.x - px) < 1.30:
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
		elif absf(n.position.z) < 1.32 and absf(n.position.x - px) < 1.30:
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
		elif absf(n.position.z) < 1.32 and absf(n.position.x - px) < 1.30:
			entry["active"] = false
			n.visible = false
			multiplier_collected.emit()

	for entry: Dictionary in _revive_pool:
		if not bool(entry["active"]):
			continue
		var n: Node3D = entry["node"]
		n.position.z += dz
		if n.position.z > 10.0:
			entry["active"] = false
			n.visible = false
		elif absf(n.position.z) < 1.40 and absf(n.position.x - px) < 1.35:
			entry["active"] = false
			n.visible = false
			revive_collected.emit()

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
