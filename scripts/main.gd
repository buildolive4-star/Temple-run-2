extends Node3D

const PlayerScript: GDScript = preload("res://scripts/player.gd")
const ChaserScript: GDScript = preload("res://scripts/chaser.gd")
const TrackSpawnerScript: GDScript = preload("res://scripts/track_spawner.gd")
const HudScript: GDScript = preload("res://scripts/hud.gd")
const DragonShowcaseScript: GDScript = preload("res://scripts/dragon_showcase.gd")

enum GamePage {
	WELCOME,
	LOADING,
	HOME,
	MODE_SELECT,
	CHARACTERS,
	DRAGON,
	UPGRADE,
	SHOP,
	PROFILE,
	MORE,
	SETTINGS,
	INTRO,
	PLAYING,
	PAUSED,
	REVIVE,
	GAME_OVER
}

var player: CharacterBody3D
var chaser: Node3D
var dragon_showcase: Node3D
var spawner: Node3D
var camera: Camera3D
var world_env: WorldEnvironment
var sun_light: DirectionalLight3D
var sky_backdrop: MeshInstance3D
var sky_mat_ref: StandardMaterial3D
var _tex_sky_default: Texture2D
var _tex_sky_ice: Texture2D
var _sky_tex_aspect: float = 0.5628
var _last_sky_fov: float = -1.0
var _last_vp_size: Vector2 = Vector2.ZERO
var hud: CanvasLayer

var current_page: GamePage = GamePage.WELCOME
var is_running: bool = false
var is_game_over: bool = false

var run_speed: float = 25.5
var start_speed: float = 25.5
var max_speed: float = 43.0
var speed_accel: float = 0.62

var distance_traveled: float = 0.0
var run_score_float: float = 0.0
var coins_collected: int = 0
var best_score: int = 0
var total_coins: int = 1250
var total_diamonds: int = 50
var total_runs: int = 0
var player_xp: int = 120
var player_level: int = 1
var camera_shake: float = 0.0

var selected_character_id: String = "hero_boy"
var selected_character_name: String = "Hero Boy"
var selected_mode: int = 3 # 0 = Temple Run, 1 = Jungle Run, 2 = Sky Run, 3 = Ice Kingdom
var quality_mode: int = 1
var difficulty_mode: int = 1 # 0 = Easy, 1 = Medium, 2 = Hard
var _diff_pwr_mult: float = 1.0
var _diff_score_mult: float = 1.25
var show_fps: bool = false
var sound_enabled: bool = true
var music_enabled: bool = true

# Upgrades & Shop inventory (Hero Boy = Main Stunt Hero + Soldier + Fantasy Hero + Explorer!)
var upgrade_health_lvl: int = 1
var upgrade_speed_lvl: int = 1
var upgrade_defense_lvl: int = 1
var owned_items: Dictionary = {
	"char_hero_boy": true,
	"char_soldier": true,
	"char_fantasy_warrior": true,
	"char_explorer": true,
	"skin_classic": true,
	"weapon_none": true
}
var equipped_skin: String = "skin_classic"
var equipped_weapon: String = "weapon_none"
var daily_claimed_day: String = ""

# Active run powerups (5 color-coded powers!) & 4-5 min Diamond Heart Revival state
var shield_timer: float = 0.0
var magnet_timer: float = 0.0
var boost_timer: float = 0.0
var mult_timer: float = 0.0
var extra_revives: int = 0
var run_elapsed_sec: float = 0.0
var next_revive_spawn_sec: float = 255.0
var revive_used_this_run: bool = false
var _vis_sh: bool = false
var _vis_mg: bool = false
var _vis_bs: bool = false
var _vis_mx: bool = false
var _vis_rv: bool = false

# First-time new-user gesture hints (shown once per obstacle type & persisted)
var tut_seen: Dictionary = {}

# Loading & 3.0s Forward Scenic Jungle Tour state
var _world_loaded: bool = false
var _world_pct: int = 0
var _world_ready_text: String = "Loading 3D Models... 0%"
var _loading_min_timer: float = 0.0
var _intro_timer: float = 0.0
var _intro_phase: int = -1
var _intro_chaser_started: bool = false
const INTRO_DURATION: float = 2.4
var _low_fps_streak: int = 0
var _is_exiting: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 10
	Engine.max_fps = 60
	# Critical Android relaunch fix: keep auto_accept_quit=true so swipe-from-recents NEVER leaves a zombie process!
	get_tree().set_auto_accept_quit(true)
	get_tree().set_quit_on_go_back(false)
	get_tree().paused = false

	_load_save_data()
	AudioManager.set_app_suspended(false)
	AudioManager.set_sound_enabled(sound_enabled)
	AudioManager.set_music_enabled(music_enabled)
	_apply_difficulty_tuning()
	_setup_environment_and_lights()
	_setup_camera()
	_setup_world_nodes()
	_setup_hud()
	_apply_quality_mode(quality_mode)
	_apply_mode_theme(selected_mode)
	_open_welcome_page()

func _apply_quality_mode(mode: int) -> void:
	quality_mode = clampi(mode, 0, 2)
	var vp: Viewport = get_viewport()
	if vp != null:
		match quality_mode:
			0: vp.scaling_3d_scale = 0.54
			1: vp.scaling_3d_scale = 0.60
			_: vp.scaling_3d_scale = 0.76
	if is_instance_valid(world_env) and world_env.environment != null:
		world_env.environment.fog_enabled = (quality_mode >= 2)
	if is_instance_valid(spawner):
		spawner.call("set_quality_mode", quality_mode)

func _apply_difficulty_tuning() -> void:
	difficulty_mode = clampi(difficulty_mode, 0, 2)
	var speed_bonus: float = float(upgrade_speed_lvl - 1) * 0.55
	match difficulty_mode:
		0:
			# EASY: Relaxed pace, longer glowing powers, gentle obstacle spacing
			start_speed = 20.5 + speed_bonus * 0.55
			max_speed = 32.5 + speed_bonus
			speed_accel = 0.40
			_diff_pwr_mult = 1.25
			_diff_score_mult = 1.0
		1:
			# MEDIUM: Crisp temple adventure pace, balanced obstacles & rewards
			start_speed = 25.5 + speed_bonus * 0.60
			max_speed = 43.0 + speed_bonus
			speed_accel = 0.62
			_diff_pwr_mult = 1.0
			_diff_score_mult = 1.25
		_:
			# HARD: High-speed adrenaline, dual-lane obstacle combos, +60% score bonus!
			start_speed = 29.5 + speed_bonus * 0.65
			max_speed = 49.0 + speed_bonus
			speed_accel = 0.80
			_diff_pwr_mult = 0.88
			_diff_score_mult = 1.60
	if is_instance_valid(spawner):
		spawner.call("set_difficulty_mode", difficulty_mode)

func _setup_environment_and_lights() -> void:
	var env := Environment.new()
	# Single-pass 60 FPS mobile GLES3: BG_COLOR avoids extra sky shader pass behind sky_backdrop.png
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.16, 0.44, 0.78)

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.98, 0.92, 0.82)
	env.ambient_light_energy = 0.98
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.adjustment_enabled = false

	env.fog_enabled = false
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.98, 0.78, 0.42)
	env.fog_light_energy = 0.55
	env.fog_depth_curve = 1.45
	env.fog_depth_begin = 74.0
	env.fog_depth_end = 126.0
	env.fog_sky_affect = 0.0

	world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.add_to_group("sun_lights")
	sun_light.light_color = Color(1.0, 0.95, 0.82)
	sun_light.light_energy = 1.72
	sun_light.shadow_enabled = false
	sun_light.rotation_degrees = Vector3(-38.0, -26.0, 0.0)
	add_child(sun_light)

func _apply_mode_theme(mode_id: int) -> void:
	selected_mode = clampi(mode_id, 0, 3)
	if is_instance_valid(spawner):
		spawner.call("set_mode_theme", selected_mode)
	if is_instance_valid(world_env) and world_env.environment != null and is_instance_valid(sun_light):
		var env: Environment = world_env.environment
		match selected_mode:
			1:
				# Jungle Run (Lush Emerald Tropical Sunlight)
				env.background_color = Color(0.10, 0.36, 0.24)
				env.ambient_light_color = Color(0.84, 0.98, 0.84)
				env.ambient_light_energy = 0.98
				sun_light.light_color = Color(0.92, 1.0, 0.82)
				if sky_mat_ref != null:
					if _tex_sky_default != null:
						sky_mat_ref.albedo_texture = _tex_sky_default
						_sky_tex_aspect = float(_tex_sky_default.get_width()) / maxf(float(_tex_sky_default.get_height()), 1.0)
					sky_mat_ref.albedo_color = Color(0.84, 1.0, 0.86)
			2:
				# Sky Run (Radiant Celestial Azure)
				env.background_color = Color(0.18, 0.54, 0.92)
				env.ambient_light_color = Color(0.86, 0.94, 1.0)
				env.ambient_light_energy = 0.98
				sun_light.light_color = Color(0.94, 0.98, 1.0)
				if sky_mat_ref != null:
					if _tex_sky_default != null:
						sky_mat_ref.albedo_texture = _tex_sky_default
						_sky_tex_aspect = float(_tex_sky_default.get_width()) / maxf(float(_tex_sky_default.get_height()), 1.0)
					sky_mat_ref.albedo_color = Color(0.86, 0.95, 1.0)
			3:
				# Ice Kingdom (Crisp Snowy Mountain Peaks & Frozen Sapphire Sky)
				env.background_color = Color(0.22, 0.56, 0.92)
				env.ambient_light_color = Color(0.88, 0.96, 1.0)
				env.ambient_light_energy = 1.06
				sun_light.light_color = Color(0.95, 0.98, 1.0)
				if sky_mat_ref != null:
					var active_ice_tex: Texture2D = _tex_sky_ice if _tex_sky_ice != null else _tex_sky_default
					if active_ice_tex != null:
						sky_mat_ref.albedo_texture = active_ice_tex
						_sky_tex_aspect = float(active_ice_tex.get_width()) / maxf(float(active_ice_tex.get_height()), 1.0)
					sky_mat_ref.albedo_color = Color(1.0, 1.0, 1.0)
			_:
				# Temple Run (Golden Ancient Sunrise)
				env.background_color = Color(0.16, 0.44, 0.78)
				env.ambient_light_color = Color(0.98, 0.92, 0.82)
				env.ambient_light_energy = 0.98
				sun_light.light_color = Color(1.0, 0.95, 0.82)
				if sky_mat_ref != null:
					if _tex_sky_default != null:
						sky_mat_ref.albedo_texture = _tex_sky_default
						_sky_tex_aspect = float(_tex_sky_default.get_width()) / maxf(float(_tex_sky_default.get_height()), 1.0)
					sky_mat_ref.albedo_color = Color(1.0, 1.0, 1.0)
	_update_sky_backdrop_transform(true)

func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 62.0
	camera.near = 0.2
	camera.far = 115.0
	camera.position = Vector3(0.8, 2.4, 4.9)
	add_child(camera)
	camera.current = true
	camera.look_at(Vector3(0.0, 1.35, -3.5), Vector3.UP)
	_setup_sky_backdrop()

func _setup_sky_backdrop() -> void:
	if ResourceLoader.exists("res://assets/textures/sky_backdrop.png"):
		var r_def: Resource = load("res://assets/textures/sky_backdrop.png")
		if r_def is Texture2D:
			_tex_sky_default = r_def as Texture2D
	if ResourceLoader.exists("res://assets/textures/ice_sky_backdrop.png"):
		var r_ice: Resource = load("res://assets/textures/ice_sky_backdrop.png")
		if r_ice is Texture2D:
			_tex_sky_ice = r_ice as Texture2D
	var tex: Texture2D = _tex_sky_ice if (selected_mode == 3 and _tex_sky_ice != null) else _tex_sky_default
	if tex == null:
		return
	_sky_tex_aspect = float(tex.get_width()) / maxf(float(tex.get_height()), 1.0)

	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)

	sky_mat_ref = StandardMaterial3D.new()
	sky_mat_ref.albedo_texture = tex
	sky_mat_ref.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sky_mat_ref.disable_fog = true
	sky_mat_ref.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sky_mat_ref.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sky_mat_ref.cull_mode = BaseMaterial3D.CULL_DISABLED

	sky_backdrop = MeshInstance3D.new()
	sky_backdrop.mesh = quad
	sky_backdrop.material_override = sky_mat_ref
	sky_backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sky_backdrop.position = Vector3(0.0, 0.0, -108.0)
	camera.add_child(sky_backdrop)
	_update_sky_backdrop_transform(true)

func _update_sky_backdrop_transform(force: bool = false) -> void:
	if not is_instance_valid(sky_backdrop) or not is_instance_valid(camera):
		return
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var vp_size: Vector2 = vp.get_visible_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return
	if not force and absf(camera.fov - _last_sky_fov) < 0.05 and vp_size.is_equal_approx(_last_vp_size):
		return
	_last_sky_fov = camera.fov
	_last_vp_size = vp_size
	var dist: float = 108.0
	var frust_h: float = 2.0 * dist * tan(deg_to_rad(camera.fov * 0.5)) * 1.05
	var frust_w: float = frust_h * (vp_size.x / vp_size.y)
	var quad_w: float = maxf(frust_w, frust_h * _sky_tex_aspect)
	var quad_h: float = quad_w / maxf(_sky_tex_aspect, 0.1)
	sky_backdrop.scale = Vector3(quad_w, quad_h, 1.0)
	sky_backdrop.position = Vector3(0.0, frust_h * 0.02, -dist)

func _setup_world_nodes() -> void:
	spawner = Node3D.new()
	spawner.set_script(TrackSpawnerScript)
	add_child(spawner)
	spawner.connect("obstacle_hit", _on_obstacle_hit)
	spawner.connect("coin_collected", _on_coin_collected)
	spawner.connect("shield_collected", _on_shield_collected)
	spawner.connect("magnet_collected", _on_magnet_collected)
	spawner.connect("boost_collected", _on_boost_collected)
	spawner.connect("multiplier_collected", _on_multiplier_collected)
	spawner.connect("revive_collected", _on_revive_collected)
	spawner.connect("hazard_warning", _on_hazard_warning)
	spawner.connect("environment_progress", _on_environment_progress)
	spawner.call("set_quality_mode", quality_mode)
	spawner.call("set_difficulty_mode", difficulty_mode)

	player = CharacterBody3D.new()
	player.set_script(PlayerScript)
	add_child(player)
	player.connect("model_loaded", _on_character_model_loaded)
	player.connect("animations_changed", _on_player_animations_changed)
	player.connect("active_animation_changed", _on_player_active_animation_changed)
	player.call("select_character", selected_character_id)

	chaser = Node3D.new()
	chaser.set_script(ChaserScript)
	add_child(chaser)

	dragon_showcase = Node3D.new()
	dragon_showcase.set_script(DragonShowcaseScript)
	dragon_showcase.position = Vector3(-1.45, 0.25, -0.55)
	dragon_showcase.rotation_degrees.y = 14.0
	dragon_showcase.visible = false
	add_child(dragon_showcase)
	dragon_showcase.connect("animations_ready", _on_dragon_animations_ready)

func _setup_hud() -> void:
	hud = CanvasLayer.new()
	hud.set_script(HudScript)
	add_child(hud)

	hud.get_started_pressed.connect(_on_get_started_pressed)
	hud.play_pressed.connect(_open_mode_select_page)
	hud.mode_selected_play.connect(_on_mode_play_pressed)
	hud.skip_intro_pressed.connect(_on_skip_intro_pressed)
	hud.restart_pressed.connect(_start_run_with_intro)
	hud.open_characters_pressed.connect(_open_characters_page)
	hud.open_dragon_pressed.connect(_open_dragon_page)
	hud.open_upgrade_pressed.connect(_open_upgrade_page)
	hud.open_shop_pressed.connect(_open_shop_page)
	hud.open_profile_pressed.connect(_open_profile_page)
	hud.open_more_pressed.connect(_open_more_page)
	hud.open_settings_pressed.connect(_open_settings_page)
	hud.back_to_home_pressed.connect(_open_home_page)
	hud.character_selected.connect(_on_character_selected)
	hud.character_animation_pressed.connect(_on_character_animation_pressed)
	hud.dragon_animation_pressed.connect(_on_dragon_animation_pressed)
	hud.dragon_fire_mode_pressed.connect(_on_dragon_fire_mode_pressed)
	hud.dragon_pause_toggled.connect(_on_dragon_pause_toggled)
	hud.upgrade_hero_pressed.connect(_on_upgrade_hero_pressed)
	hud.shop_buy_item.connect(_on_shop_buy_item)
	hud.claim_daily_reward.connect(_on_claim_daily_reward)
	hud.buy_currency_pressed.connect(_open_shop_coins_tab)
	hud.quality_changed.connect(_on_quality_changed)
	hud.difficulty_changed.connect(_on_difficulty_changed)
	hud.fps_toggled.connect(_on_fps_toggled)
	hud.sound_toggled.connect(_on_sound_toggled)
	hud.music_toggled.connect(_on_music_toggled)
	hud.pause_pressed.connect(_on_pause_pressed)
	hud.resume_pressed.connect(_on_resume_pressed)
	hud.revive_accepted.connect(_on_revive_accepted)
	hud.revive_declined.connect(_on_revive_declined)

	hud.call("configure_catalog", player.call("get_character_catalog"), selected_character_id)
	hud.call("configure_character_animations", player.call("get_available_animations"), String(player.call("get_current_showcase_animation")))
	_sync_dragon_hud()
	hud.call("configure_settings", quality_mode, difficulty_mode, show_fps, sound_enabled, music_enabled)
	hud.call("set_world_ready", false, 0, _world_ready_text)
	PerformanceManager.telemetry_updated.connect(_on_telemetry_updated)

func _on_environment_progress(loaded: int, total: int, label: String) -> void:
	_world_pct = clampi(int(round(float(loaded) / maxf(float(total), 1.0) * 100.0)), 0, 100)
	if loaded >= total:
		_world_loaded = true
		_world_ready_text = "%s Ready • All 3D Models Loaded!" % selected_character_name
		hud.call("set_world_ready", true, 100, _world_ready_text)
	else:
		_world_loaded = false
		_world_ready_text = "Loading %s (%d%%)..." % [label, _world_pct]
		hud.call("set_world_ready", false, _world_pct, _world_ready_text)

func _on_character_model_loaded(char_id: String, display_name: String, _model_path: String) -> void:
	selected_character_id = char_id
	selected_character_name = display_name
	if _world_loaded:
		_world_ready_text = "%s Ready • All 3D Models Loaded!" % display_name
		hud.call("set_world_ready", true, 100, _world_ready_text)

func _on_player_animations_changed(anims: Array[Dictionary], active_anim: String) -> void:
	if is_instance_valid(hud):
		hud.call("configure_character_animations", anims, active_anim)

func _on_player_active_animation_changed(active_anim: String) -> void:
	if is_instance_valid(hud):
		hud.call("set_active_character_animation", active_anim)

func _on_character_animation_pressed(anim_name: String) -> void:
	if is_instance_valid(player):
		player.call("play_showcase_animation", anim_name)

func _sync_dragon_hud() -> void:
	if is_instance_valid(hud) and is_instance_valid(dragon_showcase) and dragon_showcase.has_method("get_animations"):
		var raw_anims: Variant = dragon_showcase.call("get_animations")
		if raw_anims is Array:
			hud.call(
				"configure_dragon_animations",
				raw_anims,
				String(dragon_showcase.call("get_active_animation")),
				String(dragon_showcase.call("get_fire_mode")),
				bool(dragon_showcase.call("get_is_paused"))
			)

func _on_dragon_animations_ready(_anims: Array[Dictionary], _active_anim: String) -> void:
	_sync_dragon_hud()

func _on_dragon_animation_pressed(anim_name: String) -> void:
	if is_instance_valid(dragon_showcase):
		dragon_showcase.call("play_animation", anim_name)

func _on_dragon_fire_mode_pressed(mode: String) -> void:
	if is_instance_valid(dragon_showcase):
		dragon_showcase.call("set_fire_mode", mode)

func _on_dragon_pause_toggled() -> void:
	if is_instance_valid(dragon_showcase):
		var paused_now: bool = bool(dragon_showcase.call("toggle_pause"))
		if is_instance_valid(hud):
			hud.call(
				"set_dragon_ui_state",
				String(dragon_showcase.call("get_active_animation")),
				String(dragon_showcase.call("get_fire_mode")),
				paused_now
			)

func _on_get_started_pressed() -> void:
	current_page = GamePage.LOADING
	_loading_min_timer = 0.0
	if is_instance_valid(dragon_showcase):
		dragon_showcase.call("set_showcase_visible", false)
	hud.call("show_loading", _world_pct, _world_ready_text)

func _is_valid_hero_id(cid: String) -> bool:
	return cid == "hero_boy" or cid == "soldier" or cid == "fantasy_warrior" or cid == "explorer"

func _sync_powerup_visuals(force: bool = false) -> void:
	var sh: bool = shield_timer > 0.0
	var mg: bool = magnet_timer > 0.0
	var bs: bool = boost_timer > 0.0
	var mx: bool = mult_timer > 0.0
	var rv: bool = extra_revives > 0
	if not force and sh == _vis_sh and mg == _vis_mg and bs == _vis_bs and mx == _vis_mx and rv == _vis_rv:
		return
	_vis_sh = sh
	_vis_mg = mg
	_vis_bs = bs
	_vis_mx = mx
	_vis_rv = rv
	if is_instance_valid(player):
		player.call("set_powerup_visuals", sh, mg, bs, mx, rv)

func _open_welcome_page() -> void:
	get_tree().paused = false
	current_page = GamePage.WELCOME
	is_running = false
	is_game_over = false
	if is_instance_valid(chaser):
		chaser.call("hide_chaser")
	if is_instance_valid(dragon_showcase):
		dragon_showcase.call("set_showcase_visible", false)
	if is_instance_valid(spawner):
		spawner.call("set_animations_active", false)
	player.visible = true
	player.call("reset_player")
	player.call("set_showcase_mode", true)
	player.call("set_pedestal_visible", false)
	hud.call("show_welcome")

func _open_home_page() -> void:
	get_tree().paused = false
	current_page = GamePage.HOME
	is_running = false
	is_game_over = false
	camera_shake = 0.0
	shield_timer = 0.0
	magnet_timer = 0.0
	boost_timer = 0.0
	mult_timer = 0.0
	extra_revives = 0
	AudioManager.set_gameplay_intensity(false)
	if is_instance_valid(chaser):
		chaser.call("hide_chaser")
	if is_instance_valid(dragon_showcase):
		dragon_showcase.position = Vector3(-1.75, 0.25, -1.10)
		dragon_showcase.rotation_degrees.y = 18.0
		dragon_showcase.call("set_showcase_visible", true)
		dragon_showcase.call("set_pedestal_visible", false)
	player.visible = true
	player.call("reset_player")
	player.call("set_showcase_mode", true)
	player.call("set_pedestal_visible", false)
	_sync_powerup_visuals(true)
	spawner.call("reset_track")
	spawner.call("set_animations_active", false)
	hud.call("configure_character_animations", player.call("get_available_animations"), String(player.call("get_current_showcase_animation")))
	_sync_dragon_hud()
	hud.call("show_home", total_coins, total_diamonds, best_score, _world_ready_text)

func _open_mode_select_page() -> void:
	if not _world_loaded:
		return
	current_page = GamePage.MODE_SELECT
	if is_instance_valid(dragon_showcase):
		dragon_showcase.call("set_showcase_visible", false)
	hud.call("show_mode_select", selected_mode, total_coins, total_diamonds, difficulty_mode)

func _on_mode_play_pressed(mode_id: int) -> void:
	_apply_mode_theme(mode_id)
	_save_data()
	_start_run_with_intro()

func _open_characters_page() -> void:
	get_tree().paused = false
	current_page = GamePage.CHARACTERS
	is_running = false
	is_game_over = false
	AudioManager.set_gameplay_intensity(false)
	if is_instance_valid(chaser):
		chaser.call("hide_chaser")
	if is_instance_valid(dragon_showcase):
		dragon_showcase.call("set_showcase_visible", false)
	player.visible = true
	player.call("reset_player")
	player.call("set_showcase_mode", true)
	player.call("set_pedestal_visible", true)
	hud.call("configure_catalog", player.call("get_character_catalog"), selected_character_id)
	hud.call("configure_character_animations", player.call("get_available_animations"), String(player.call("get_current_showcase_animation")))
	hud.call("show_characters", selected_character_id, total_coins, total_diamonds)

func _open_dragon_page() -> void:
	get_tree().paused = false
	current_page = GamePage.DRAGON
	is_running = false
	is_game_over = false
	AudioManager.set_gameplay_intensity(false)
	if is_instance_valid(chaser):
		chaser.call("hide_chaser")
	player.visible = false
	player.call("set_pedestal_visible", false)
	if is_instance_valid(dragon_showcase):
		dragon_showcase.position = Vector3(0.0, 0.20, 0.0)
		dragon_showcase.rotation_degrees.y = 0.0
		dragon_showcase.call("set_showcase_visible", true)
		dragon_showcase.call("set_pedestal_visible", true)
	_sync_dragon_hud()
	hud.call("show_dragon", total_coins, total_diamonds)

func _open_upgrade_page() -> void:
	get_tree().paused = false
	current_page = GamePage.UPGRADE
	is_running = false
	if is_instance_valid(dragon_showcase):
		dragon_showcase.call("set_showcase_visible", false)
	player.visible = true
	player.call("reset_player")
	player.call("set_showcase_mode", true)
	player.call("set_pedestal_visible", true)
	hud.call("show_upgrade", selected_character_name, upgrade_health_lvl, upgrade_speed_lvl, upgrade_defense_lvl, total_coins, total_diamonds)

func _open_shop_page() -> void:
	current_page = GamePage.SHOP
	if is_instance_valid(dragon_showcase):
		dragon_showcase.call("set_showcase_visible", false)
	hud.call("show_shop", total_coins, total_diamonds, owned_items, equipped_skin, equipped_weapon, selected_character_id, 0)

func _open_shop_coins_tab() -> void:
	current_page = GamePage.SHOP
	if is_instance_valid(dragon_showcase):
		dragon_showcase.call("set_showcase_visible", false)
	hud.call("show_shop", total_coins, total_diamonds, owned_items, equipped_skin, equipped_weapon, selected_character_id, 3)

func _open_profile_page() -> void:
	current_page = GamePage.PROFILE
	if is_instance_valid(dragon_showcase):
		dragon_showcase.call("set_showcase_visible", false)
	hud.call("show_profile", "Player123", player_level, player_xp, total_runs, total_coins, best_score)

func _open_more_page() -> void:
	current_page = GamePage.MORE
	if is_instance_valid(dragon_showcase):
		dragon_showcase.call("set_showcase_visible", false)
	var today_str: String = Time.get_date_string_from_system()
	var can_claim: bool = (daily_claimed_day != today_str)
	hud.call("show_more", can_claim, total_runs, best_score, total_coins)

func _open_settings_page() -> void:
	get_tree().paused = false
	current_page = GamePage.SETTINGS
	is_running = false
	is_game_over = false
	if is_instance_valid(dragon_showcase):
		dragon_showcase.call("set_showcase_visible", false)
	AudioManager.set_gameplay_intensity(false)
	hud.call("configure_settings", quality_mode, difficulty_mode, show_fps, sound_enabled, music_enabled)
	hud.call("show_settings")

func _on_character_selected(char_id: String) -> void:
	var clean_id: String = char_id if _is_valid_hero_id(char_id) else "hero_boy"
	selected_character_id = clean_id
	player.call("select_character", clean_id)
	_save_data()

func _on_upgrade_hero_pressed(stat_key: String) -> void:
	var cost: int = 500
	if total_coins < cost:
		hud.call("show_toast", "Need 500 Coins to Upgrade!")
		return
	var upgraded: bool = false
	match stat_key:
		"health":
			if upgrade_health_lvl < 10:
				upgrade_health_lvl += 1
				upgraded = true
		"speed":
			if upgrade_speed_lvl < 10:
				upgrade_speed_lvl += 1
				upgraded = true
		"defense":
			if upgrade_defense_lvl < 10:
				upgrade_defense_lvl += 1
				upgraded = true
		_:
			if upgrade_health_lvl <= upgrade_speed_lvl and upgrade_health_lvl <= upgrade_defense_lvl and upgrade_health_lvl < 10:
				upgrade_health_lvl += 1
				upgraded = true
			elif upgrade_speed_lvl <= upgrade_defense_lvl and upgrade_speed_lvl < 10:
				upgrade_speed_lvl += 1
				upgraded = true
			elif upgrade_defense_lvl < 10:
				upgrade_defense_lvl += 1
				upgraded = true

	if upgraded:
		total_coins -= cost
		_apply_difficulty_tuning()
		AudioManager.play_level_up()
		_save_data()
		hud.call("show_upgrade", selected_character_name, upgrade_health_lvl, upgrade_speed_lvl, upgrade_defense_lvl, total_coins, total_diamonds)
		hud.call("show_toast", "Hero Upgraded!")
	else:
		hud.call("show_toast", "Max Level Reached!")

func _on_shop_buy_item(item_id: String, cost: int, currency: String) -> void:
	if currency == "coins_pack":
		if total_diamonds >= cost:
			total_diamonds -= cost
			total_coins += 1000 if cost <= 20 else 3000
			AudioManager.play_level_up()
			_save_data()
			hud.call("show_shop", total_coins, total_diamonds, owned_items, equipped_skin, equipped_weapon, selected_character_id, 3)
			hud.call("show_toast", "Coins Added!")
		else:
			hud.call("show_toast", "Not enough Diamonds!")
		return
	if currency == "free_bonus":
		total_coins += 250
		total_diamonds += 10
		AudioManager.play_level_up()
		_save_data()
		hud.call("show_shop", total_coins, total_diamonds, owned_items, equipped_skin, equipped_weapon, selected_character_id, 3)
		hud.call("show_toast", "+250 Coins & +10 Diamonds!")
		return

	if bool(owned_items.get(item_id, false)):
		if item_id == "char_hero_boy" or item_id == "char_explorer" or item_id == "char_soldier" or item_id == "char_fantasy_warrior":
			_on_character_selected(item_id.replace("char_", ""))
		elif item_id.begins_with("skin_"):
			equipped_skin = item_id
		elif item_id.begins_with("weapon_"):
			equipped_weapon = item_id
		AudioManager.play_click()
		_save_data()
		hud.call("refresh_shop_state", total_coins, total_diamonds, owned_items, equipped_skin, equipped_weapon, selected_character_id)
		hud.call("show_toast", "Equipped!")
		return

	var can_afford: bool = (total_coins >= cost) if currency == "coins" else (total_diamonds >= cost)
	if not can_afford:
		hud.call("show_toast", "Not enough %s!" % ("Coins" if currency == "coins" else "Diamonds"))
		return

	if currency == "coins":
		total_coins -= cost
	else:
		total_diamonds -= cost
	owned_items[item_id] = true
	if item_id.begins_with("skin_"):
		equipped_skin = item_id
	elif item_id.begins_with("weapon_"):
		equipped_weapon = item_id
	elif item_id == "char_hero_boy" or item_id == "char_explorer" or item_id == "char_soldier" or item_id == "char_fantasy_warrior":
		_on_character_selected(item_id.replace("char_", ""))
	AudioManager.play_level_up()
	_save_data()
	hud.call("refresh_shop_state", total_coins, total_diamonds, owned_items, equipped_skin, equipped_weapon, selected_character_id)
	hud.call("show_toast", "Unlocked & Equipped!")

func _on_claim_daily_reward() -> void:
	var today_str: String = Time.get_date_string_from_system()
	if daily_claimed_day == today_str:
		hud.call("show_toast", "Already claimed today!")
		return
	daily_claimed_day = today_str
	total_coins += 300
	total_diamonds += 15
	AudioManager.play_level_up()
	_save_data()
	hud.call("show_more", false, total_runs, best_score, total_coins)
	hud.call("show_toast", "Daily Reward: +300 Coins & +15 Diamonds!")

func _on_quality_changed(mode: int) -> void:
	_low_fps_streak = 0
	_apply_quality_mode(mode)
	_save_data()

func _on_difficulty_changed(mode: int) -> void:
	difficulty_mode = mode
	_apply_difficulty_tuning()
	_save_data()

func _on_fps_toggled(enabled: bool) -> void:
	show_fps = enabled
	_save_data()

func _on_sound_toggled(enabled: bool) -> void:
	sound_enabled = enabled
	AudioManager.set_sound_enabled(enabled)
	_save_data()

func _on_music_toggled(enabled: bool) -> void:
	music_enabled = enabled
	AudioManager.set_music_enabled(enabled)
	_save_data()

func _on_telemetry_updated(fps: float, frame_ms: float, draw_calls: int, ram_mb: float) -> void:
	hud.call("update_telemetry", fps, frame_ms, draw_calls, ram_mb)
	if current_page == GamePage.PLAYING and quality_mode > 0:
		if fps > 5.0 and fps < 38.0:
			_low_fps_streak += 1
			if _low_fps_streak >= 3:
				_low_fps_streak = 0
				_apply_quality_mode(quality_mode - 1)
				hud.call("configure_settings", quality_mode, difficulty_mode, show_fps, sound_enabled, music_enabled)
		else:
			_low_fps_streak = 0

func _start_run_with_intro() -> void:
	if not _world_loaded:
		return
	get_tree().paused = false
	current_page = GamePage.INTRO
	_intro_timer = 0.0
	_intro_phase = -1
	_intro_chaser_started = false
	is_running = false
	is_game_over = false
	revive_used_this_run = false
	_apply_difficulty_tuning()
	run_speed = start_speed
	distance_traveled = 0.0
	run_score_float = 0.0
	coins_collected = 0
	camera_shake = 0.0
	_low_fps_streak = 0
	shield_timer = 6.0 if equipped_weapon == "weapon_shield_start" else 0.0
	magnet_timer = 6.0 if equipped_weapon == "weapon_magnet_start" else 0.0
	boost_timer = 0.0
	mult_timer = 0.0
	extra_revives = 0
	run_elapsed_sec = 0.0
	# Spawn the rare glowing Diamond Revival Heart every 4 to 5 minutes (240-300 seconds)!
	next_revive_spawn_sec = randf_range(240.0, 300.0)

	AudioManager.set_gameplay_intensity(true)
	if is_instance_valid(dragon_showcase):
		dragon_showcase.call("set_showcase_visible", false)
	player.visible = true
	player.call("reset_player")
	player.call("set_showcase_mode", false)
	player.call("set_pedestal_visible", false)
	_sync_powerup_visuals(true)
	spawner.call("reset_track")
	spawner.call("trigger_intro_reveal")
	spawner.call("set_animations_active", true)
	# Delay chaser entrance until Phase 2 (2.15s) for dramatic reveal & max FPS during tour
	if is_instance_valid(chaser):
		chaser.call("hide_chaser")

	# Snap camera immediately to high forward-looking Jungle Panorama so the 3.0s Tour showcases the temple avenue & sunrise!
	if is_instance_valid(camera):
		camera.position = Vector3(-7.0, 10.2, 10.5)
		camera.fov = 70.0
		camera.look_at(Vector3(0.0, 2.8, -42.0), Vector3.UP)
		_update_sky_backdrop_transform(true)

	hud.call("show_intro", selected_mode)

func _on_skip_intro_pressed() -> void:
	if current_page != GamePage.INTRO:
		return
	spawner.call("finish_intro_reveal_immediately")
	if not _intro_chaser_started and is_instance_valid(chaser):
		_intro_chaser_started = true
		chaser.call("start_chase", 4.5)
	if is_instance_valid(camera):
		camera.position = Vector3(0.0, 4.45, 7.25)
		camera.fov = 66.0
		camera.look_at(Vector3(0.0, 1.45, -18.0), Vector3.UP)
		_update_sky_backdrop_transform(true)
	_begin_active_gameplay()

func _begin_active_gameplay() -> void:
	current_page = GamePage.PLAYING
	is_running = true
	if not _intro_chaser_started and is_instance_valid(chaser):
		_intro_chaser_started = true
		chaser.call("start_chase", 4.5)
	if is_instance_valid(spawner):
		spawner.call("set_animations_active", true)
	player.call("set_running_state", true, run_speed)
	hud.call("show_playing")

func _on_pause_pressed() -> void:
	if current_page != GamePage.PLAYING:
		return
	current_page = GamePage.PAUSED
	get_tree().paused = true
	if is_instance_valid(spawner):
		spawner.call("set_animations_active", false)
	AudioManager.set_gameplay_intensity(false)
	hud.call("show_pause")

func _on_resume_pressed() -> void:
	if current_page != GamePage.PAUSED:
		return
	current_page = GamePage.PLAYING
	get_tree().paused = false
	if is_instance_valid(spawner):
		spawner.call("set_animations_active", true)
	AudioManager.set_gameplay_intensity(true)
	hud.call("hide_pause")

func _on_coin_collected() -> void:
	if not is_running or is_game_over:
		return
	var bonus: int = 2 if equipped_weapon == "weapon_coin_boost" else 1
	if mult_timer > 0.0:
		bonus *= 2
	coins_collected += bonus
	AudioManager.play_coin()

func _on_shield_collected() -> void:
	if not is_running or is_game_over:
		return
	shield_timer = (8.5 + float(upgrade_defense_lvl - 1) * 1.4) * _diff_pwr_mult
	_sync_powerup_visuals(true)
	AudioManager.play_powerup()
	hud.call("show_toast", "CYAN SHIELD ACTIVE! SMASH OBSTACLES!")

func _on_magnet_collected() -> void:
	if not is_running or is_game_over:
		return
	magnet_timer = (10.0 + float(upgrade_speed_lvl - 1) * 1.4) * _diff_pwr_mult
	_sync_powerup_visuals(true)
	AudioManager.play_powerup()
	hud.call("show_toast", "PURPLE MAGNET! ALL LANES PULLED!")

func _on_boost_collected() -> void:
	if not is_running or is_game_over:
		return
	boost_timer = (5.8 + float(upgrade_speed_lvl - 1) * 0.45) * _diff_pwr_mult
	camera_shake = 0.14
	_sync_powerup_visuals(true)
	if is_instance_valid(chaser):
		chaser.call("surge_back", 6.5)
	AudioManager.play_powerup()
	hud.call("show_toast", "SPEED RUSH ACTIVE! INVINCIBLE TURBO!")

func _on_multiplier_collected() -> void:
	if not is_running or is_game_over:
		return
	mult_timer = (11.0 + float(upgrade_health_lvl - 1) * 0.85) * _diff_pwr_mult
	_sync_powerup_visuals(true)
	AudioManager.play_powerup()
	hud.call("show_toast", "2X GOLD COINS & DOUBLE SCORE!")

func _on_revive_collected() -> void:
	if not is_running or is_game_over:
		return
	extra_revives += 1
	player.call("trigger_revive_burst")
	_sync_powerup_visuals(true)
	AudioManager.play_level_up()
	hud.call("show_hazard_banner", "♥ DIAMOND HEART COLLECTED! (+1 FREE REVIVE)", Color(0.26, 0.64, 1.0), 2.8)

func _on_hazard_warning(code: String, text: String, col: Color) -> void:
	if not is_running or is_game_over:
		return
	# New-user obstacle gesture guidance (Left/Right/Jump/Slide) shown ONCE per obstacle type!
	if not bool(tut_seen.get(code, false)):
		tut_seen[code] = true
		_save_data()
		hud.call("show_hazard_banner", "GUIDE: " + text, col, 2.9)

func _on_obstacle_hit() -> void:
	if not is_running or is_game_over:
		return
	# Turbo Boost is completely invincible!
	if boost_timer > 0.0:
		camera_shake = 0.16
		AudioManager.play_shield_break()
		return
	# If Shield is active, smash straight through obstacle & surge WildFox chaser back!
	if shield_timer > 0.0:
		shield_timer = 0.0
		camera_shake = 0.25
		player.call("trigger_shield_burst")
		_sync_powerup_visuals(true)
		AudioManager.play_shield_break()
		if is_instance_valid(chaser):
			chaser.call("surge_back", 6.0)
		hud.call("show_toast", "SHIELD SAVED YOU!")
		return

	# Offer Revive if player collected a Diamond Revival Heart OR hasn't used standard 1x revive!
	if extra_revives > 0 or not revive_used_this_run:
		_trigger_revive_prompt()
	else:
		_trigger_game_over()

func _trigger_revive_prompt() -> void:
	current_page = GamePage.REVIVE
	is_running = false
	camera_shake = 0.34
	if is_instance_valid(spawner):
		spawner.call("set_animations_active", false)
	AudioManager.play_crash()
	AudioManager.set_gameplay_intensity(false)
	player.call("trigger_crash")
	if is_instance_valid(chaser):
		chaser.call("catch_player", player.position.x)
	hud.call("show_revive", extra_revives)

func _on_revive_accepted() -> void:
	var used_heart: bool = false
	if extra_revives > 0:
		extra_revives -= 1
		used_heart = true
	else:
		revive_used_this_run = true
	current_page = GamePage.PLAYING
	is_running = true
	is_game_over = false
	shield_timer = 4.5 + float(upgrade_health_lvl - 1) * 0.5
	spawner.call("clear_obstacles_near_player")
	spawner.call("set_animations_active", true)
	player.call("revive_player", run_speed)
	if used_heart:
		player.call("trigger_revive_burst")
	_sync_powerup_visuals(true)
	if is_instance_valid(chaser):
		chaser.call("surge_back", 6.0)
	AudioManager.play_revive()
	AudioManager.set_gameplay_intensity(true)
	hud.call("show_playing")
	hud.call("show_toast", "♥ DIAMOND HEART REVIVED YOU!" if used_heart else "REVIVED WITH PROTECTIVE SHIELD!")

func _on_revive_declined() -> void:
	_trigger_game_over()

func _process(delta: float) -> void:
	if get_tree().paused or current_page == GamePage.PAUSED:
		return
	var dt: float = minf(delta, 0.05)

	if current_page == GamePage.LOADING:
		_loading_min_timer += dt
		var fake_smooth_pct: int = clampi(int(round(_loading_min_timer * 140.0)), 0, 100)
		var display_pct: int = mini(_world_pct, fake_smooth_pct) if not _world_loaded else mini(100, fake_smooth_pct)
		hud.call("update_loading_progress", display_pct, _world_ready_text)
		if _world_loaded and _loading_min_timer >= 0.72:
			_open_home_page()
		return

	if current_page == GamePage.INTRO:
		_intro_timer += dt
		if _intro_timer >= 1.65 and not _intro_chaser_started:
			_intro_chaser_started = true
			if is_instance_valid(chaser):
				chaser.call("start_chase", 4.0)
		if _intro_chaser_started and is_instance_valid(chaser):
			chaser.call("update_chaser", dt, player.position, run_speed)
		var next_phase: int = 0
		if _intro_timer >= 1.65:
			next_phase = 2
		elif _intro_timer >= 0.85:
			next_phase = 1
		if next_phase != _intro_phase:
			_intro_phase = next_phase
			if selected_mode == 3:
				match _intro_phase:
					0:
						hud.call("update_intro_caption", "ICE KINGDOM TOUR", "Snowy Mountain Peaks • Crystal Sky & Frozen Bridge")
					1:
						hud.call("update_intro_caption", "FROZEN ICE ARCH GATE", "Dodge Ice Dragons, Snowy Pines & Frost Crystals")
					_:
						hud.call("update_intro_caption", "GET READY • RUN!", "Grab Shield, Magnet, Turbo & 2X Powerups!")
			else:
				match _intro_phase:
					0:
						hud.call("update_intro_caption", "JUNGLE & TEMPLE TOUR", "Golden Sunrise • Sacred Mandirs & Ancient Forest")
					1:
						hud.call("update_intro_caption", "DEMON TEMPLE GATE", "Swipe, Jump & Slide Through Ancient Obstacles")
					_:
						hud.call("update_intro_caption", "GET READY • RUN!", "Grab Shield, Magnet, Turbo & 2X Powerups!")
		if _intro_timer >= INTRO_DURATION:
			_begin_active_gameplay()

	if current_page == GamePage.PLAYING and is_running and not is_game_over:
		run_speed = minf(max_speed, run_speed + dt * speed_accel)
		run_elapsed_sec += dt
		if run_elapsed_sec >= next_revive_spawn_sec:
			spawner.call("queue_revive_spawn")
			next_revive_spawn_sec = run_elapsed_sec + randf_range(240.0, 300.0)
		if shield_timer > 0.0:
			shield_timer = maxf(0.0, shield_timer - dt)
		if magnet_timer > 0.0:
			magnet_timer = maxf(0.0, magnet_timer - dt)
		if boost_timer > 0.0:
			boost_timer = maxf(0.0, boost_timer - dt)
		if mult_timer > 0.0:
			mult_timer = maxf(0.0, mult_timer - dt)

		var eff_speed: float = run_speed + (13.0 if boost_timer > 0.0 else 0.0)
		_sync_powerup_visuals()
		player.call("set_running_state", true, eff_speed)
		distance_traveled += eff_speed * dt
		spawner.call("advance_track", dt, eff_speed, player.position, bool(player.get("is_sliding")), shield_timer > 0.0, magnet_timer > 0.0, boost_timer > 0.0)
		if is_instance_valid(chaser):
			chaser.call("update_chaser", dt, player.position, eff_speed)
		var score_mult: float = (1.0 + float(upgrade_health_lvl - 1) * 0.12) * _diff_score_mult
		var pwr_mult: float = 2.0 if mult_timer > 0.0 else 1.0
		run_score_float += eff_speed * dt * 2.0 * score_mult * pwr_mult
		var score: int = int(run_score_float) + coins_collected * 25
		hud.call("update_score", score, int(distance_traveled), coins_collected, shield_timer, magnet_timer, boost_timer, mult_timer, extra_revives)

	# Smooth frame-rate independent cinematic camera framing
	var shake_offset := Vector3.ZERO
	if camera_shake > 0.0:
		camera_shake = maxf(0.0, camera_shake - dt * 2.8)
		shake_offset = Vector3(
			randf_range(-camera_shake, camera_shake),
			randf_range(-camera_shake, camera_shake),
			0.0
		)

	var target_pos: Vector3
	var target_look: Vector3
	var target_fov: float = 62.0

	match current_page:
		GamePage.HOME:
			target_pos = Vector3(0.45, 2.40, 6.45)
			target_look = Vector3(-0.45, 1.25, -4.5)
			target_fov = 62.0
		GamePage.WELCOME, GamePage.LOADING, GamePage.MODE_SELECT, GamePage.SHOP, GamePage.PROFILE, GamePage.MORE, GamePage.SETTINGS:
			target_pos = Vector3(0.95, 2.35, 5.25)
			target_look = Vector3(-0.35, 1.38, -4.5)
			target_fov = 60.0
		GamePage.CHARACTERS, GamePage.UPGRADE:
			target_pos = Vector3(0.0, 1.75, 5.45)
			target_look = Vector3(-0.15, 0.55, 0.0)
			target_fov = 54.0
		GamePage.DRAGON:
			target_pos = Vector3(0.0, 2.15, 6.30)
			target_look = Vector3(0.0, 1.35, 0.0)
			target_fov = 58.0
		GamePage.INTRO:
			# Crisp 2.4s Forward Scenic Jungle & Temple Tour — ALWAYS looking forward down -Z!
			if _intro_timer < 0.85:
				var u0: float = clampf(_intro_timer / 0.85, 0.0, 1.0)
				var s0: float = u0 * u0 * (3.0 - 2.0 * u0)
				target_pos = Vector3(-7.0, 10.2, 10.5).lerp(Vector3(7.0, 7.8, -14.0), s0)
				target_look = Vector3(0.0, 2.8, -42.0).lerp(Vector3(0.0, 2.5, -56.0), s0)
				target_fov = lerpf(70.0, 67.0, s0)
			elif _intro_timer < 1.65:
				var u1: float = clampf((_intro_timer - 0.85) / 0.80, 0.0, 1.0)
				var s1: float = u1 * u1 * (3.0 - 2.0 * u1)
				target_pos = Vector3(7.0, 7.8, -14.0).lerp(Vector3(-3.2, 4.0, 2.0), s1)
				target_look = Vector3(0.0, 2.5, -56.0).lerp(Vector3(0.0, 1.6, -26.0), s1)
				target_fov = lerpf(67.0, 66.0, s1)
			else:
				var u2: float = clampf((_intro_timer - 1.65) / 0.75, 0.0, 1.0)
				var s2: float = u2 * u2 * (3.0 - 2.0 * u2)
				target_pos = Vector3(-3.2, 4.0, 2.0).lerp(Vector3(0.0, 4.45, 7.25), s2)
				target_look = Vector3(0.0, 1.6, -26.0).lerp(Vector3(0.0, 1.45, -18.0), s2)
				target_fov = lerpf(66.0, 66.0, s2)
		_:
			var speed_ratio: float = clampf((run_speed - start_speed) / maxf(max_speed - start_speed, 1.0), 0.0, 1.0)
			var boost_fov: float = 10.0 if boost_timer > 0.0 else 0.0
			target_fov = 66.0 + speed_ratio * 11.0 + boost_fov
			target_pos = Vector3(
				player.position.x * 0.52,
				4.45 + player.position.y * 0.30,
				7.25
			) + shake_offset
			target_look = Vector3(player.position.x * 0.38, 1.45 + player.position.y * 0.22, -18.0)

	if current_page == GamePage.INTRO:
		camera.fov = target_fov
		camera.position = target_pos
		camera.look_at(target_look, Vector3.UP)
	else:
		var fov_t: float = 1.0 - exp(-6.5 * dt)
		var pos_t: float = 1.0 - exp(-9.5 * dt)
		camera.fov = lerpf(camera.fov, target_fov, fov_t)
		camera.position = camera.position.lerp(target_pos, pos_t)
		camera.look_at(target_look, Vector3.UP)
	_update_sky_backdrop_transform()

func _trigger_game_over() -> void:
	current_page = GamePage.GAME_OVER
	is_game_over = true
	is_running = false
	shield_timer = 0.0
	magnet_timer = 0.0
	boost_timer = 0.0
	mult_timer = 0.0
	extra_revives = 0
	_sync_powerup_visuals(true)
	if is_instance_valid(spawner):
		spawner.call("set_animations_active", false)
	if not bool(player.get("is_crashed")):
		camera_shake = 0.40
		AudioManager.play_crash()
		player.call("trigger_crash")
	AudioManager.set_gameplay_intensity(false)
	if is_instance_valid(chaser):
		chaser.call("catch_player", player.position.x)

	var final_score: int = int(run_score_float) + coins_collected * 25
	total_coins += coins_collected
	total_runs += 1
	player_xp += maxi(25, int(distance_traveled * 0.8))
	while player_xp >= player_level * 500:
		player_xp -= player_level * 500
		player_level += 1
		total_diamonds += 5

	var is_new_best: bool = false
	if final_score > best_score:
		best_score = final_score
		is_new_best = true
	_save_data()
	hud.call("show_game_over", final_score, best_score, is_new_best, int(distance_traveled), coins_collected, total_coins)

func _cfg_int(cfg: ConfigFile, section: String, key: String, fallback: int) -> int:
	var v: Variant = cfg.get_value(section, key, fallback)
	if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
		return int(v)
	return fallback

func _cfg_bool(cfg: ConfigFile, section: String, key: String, fallback: bool) -> bool:
	var v: Variant = cfg.get_value(section, key, fallback)
	if typeof(v) == TYPE_BOOL:
		return bool(v)
	return fallback

func _cfg_str(cfg: ConfigFile, section: String, key: String, fallback: String) -> String:
	var v: Variant = cfg.get_value(section, key, fallback)
	if typeof(v) == TYPE_STRING:
		return String(v)
	return fallback

func _try_load_cfg(cfg: ConfigFile, path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var f_len: int = f.get_length()
	f.close()
	if f_len <= 0 or f_len > 65536:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		return false
	var err: int = cfg.load(path)
	if err != OK:
		# Corrupted save file from mid-kill: delete it so it can never break relaunch
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		return false
	return true

func _load_save_data() -> void:
	var cfg := ConfigFile.new()
	var loaded: bool = _try_load_cfg(cfg, "user://insta_run_save.cfg")
	if not loaded:
		loaded = _try_load_cfg(cfg, "user://temple_run_save.cfg")
	if loaded:
		best_score = maxi(0, _cfg_int(cfg, "stats", "best_score", 0))
		total_coins = maxi(0, _cfg_int(cfg, "stats", "total_coins", 1250))
		total_diamonds = maxi(0, _cfg_int(cfg, "stats", "total_diamonds", 50))
		total_runs = maxi(0, _cfg_int(cfg, "stats", "total_runs", 0))
		player_xp = maxi(0, _cfg_int(cfg, "stats", "player_xp", 120))
		player_level = maxi(1, _cfg_int(cfg, "stats", "player_level", 1))
		var loaded_char: String = _cfg_str(cfg, "player", "character_id", "hero_boy")
		# Hero Boy is primary default hero (one-time migration from older default); also allow Soldier, Fantasy Hero & Explorer!
		selected_character_id = loaded_char if _is_valid_hero_id(loaded_char) else "hero_boy"
		if not _cfg_bool(cfg, "player", "hero_boy_default_v1", false):
			selected_character_id = "hero_boy"
		selected_mode = clampi(_cfg_int(cfg, "player", "selected_mode", 3), 0, 3)
		upgrade_health_lvl = clampi(_cfg_int(cfg, "upgrades", "health", 1), 1, 10)
		upgrade_speed_lvl = clampi(_cfg_int(cfg, "upgrades", "speed", 1), 1, 10)
		upgrade_defense_lvl = clampi(_cfg_int(cfg, "upgrades", "defense", 1), 1, 10)
		equipped_skin = _cfg_str(cfg, "shop", "equipped_skin", "skin_classic")
		equipped_weapon = _cfg_str(cfg, "shop", "equipped_weapon", "weapon_none")
		daily_claimed_day = _cfg_str(cfg, "rewards", "daily_day", "")

		# Safe PackedStringArray persistence (migrates old Dictionary format cleanly without crashes)
		var saved_keys: Variant = cfg.get_value("shop", "owned_keys", null)
		if saved_keys is PackedStringArray:
			for k: String in (saved_keys as PackedStringArray):
				if k != "char_werewolf":
					owned_items[k] = true
		else:
			var legacy_owned: Variant = cfg.get_value("shop", "owned", null)
			if legacy_owned is Dictionary:
				for k_var: Variant in (legacy_owned as Dictionary).keys():
					var k_str: String = String(k_var)
					if k_str != "char_werewolf" and bool((legacy_owned as Dictionary)[k_var]):
						owned_items[k_str] = true

		owned_items["char_hero_boy"] = true
		owned_items["char_soldier"] = true
		owned_items["char_fantasy_warrior"] = true
		owned_items["char_explorer"] = true
		owned_items["skin_classic"] = true
		owned_items["weapon_none"] = true

		var tut_keys: Variant = cfg.get_value("tutorial", "seen_keys", null)
		if tut_keys is PackedStringArray:
			for tk: String in (tut_keys as PackedStringArray):
				tut_seen[tk] = true

		quality_mode = clampi(_cfg_int(cfg, "settings", "quality_mode", 1), 0, 2)
		difficulty_mode = clampi(_cfg_int(cfg, "settings", "difficulty_mode", 1), 0, 2)
		show_fps = _cfg_bool(cfg, "settings", "show_fps", false)
		sound_enabled = _cfg_bool(cfg, "settings", "sound_enabled", true)
		music_enabled = _cfg_bool(cfg, "settings", "music_enabled", true)

func _clean_exit_app() -> void:
	if _is_exiting:
		return
	_is_exiting = true
	_save_data()
	AudioManager.shutdown_for_exit()
	get_tree().paused = false
	# Let Godot Android Godot.kt run clean EGL/Audio teardown + process termination
	get_tree().quit()

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			_save_data()
			AudioManager.set_app_suspended(true)
			if current_page == GamePage.PLAYING:
				_on_pause_pressed()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			_is_exiting = false
			if current_page != GamePage.PAUSED:
				get_tree().paused = false
			AudioManager.set_app_suspended(false)
			AudioManager.set_gameplay_intensity(current_page == GamePage.PLAYING or current_page == GamePage.INTRO)
			_update_sky_backdrop_transform(true)
		NOTIFICATION_WM_CLOSE_REQUEST:
			if not _is_exiting:
				_is_exiting = true
				_save_data()
				AudioManager.shutdown_for_exit()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			match current_page:
				GamePage.MODE_SELECT, GamePage.CHARACTERS, GamePage.DRAGON, GamePage.UPGRADE, GamePage.SHOP, GamePage.PROFILE, GamePage.MORE, GamePage.SETTINGS, GamePage.GAME_OVER:
					_open_home_page()
				GamePage.HOME:
					_open_welcome_page()
				GamePage.WELCOME:
					_clean_exit_app()
				GamePage.INTRO:
					_on_skip_intro_pressed()
				GamePage.PLAYING:
					_on_pause_pressed()
				GamePage.PAUSED:
					_on_resume_pressed()
				GamePage.REVIVE:
					_on_revive_declined()

func _save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("stats", "best_score", best_score)
	cfg.set_value("stats", "total_coins", total_coins)
	cfg.set_value("stats", "total_diamonds", total_diamonds)
	cfg.set_value("stats", "total_runs", total_runs)
	cfg.set_value("stats", "player_xp", player_xp)
	cfg.set_value("stats", "player_level", player_level)
	cfg.set_value("player", "character_id", selected_character_id)
	cfg.set_value("player", "hero_boy_default_v1", true)
	cfg.set_value("player", "selected_mode", selected_mode)
	cfg.set_value("upgrades", "health", upgrade_health_lvl)
	cfg.set_value("upgrades", "speed", upgrade_speed_lvl)
	cfg.set_value("upgrades", "defense", upgrade_defense_lvl)
	cfg.set_value("shop", "equipped_skin", equipped_skin)
	cfg.set_value("shop", "equipped_weapon", equipped_weapon)
	var owned_keys := PackedStringArray()
	for k_var: Variant in owned_items.keys():
		var k_str: String = String(k_var)
		if k_str != "char_werewolf" and bool(owned_items[k_var]):
			owned_keys.append(k_str)
	cfg.set_value("shop", "owned_keys", owned_keys)
	var tut_keys := PackedStringArray()
	for tk_var: Variant in tut_seen.keys():
		if bool(tut_seen[tk_var]):
			tut_keys.append(String(tk_var))
	cfg.set_value("tutorial", "seen_keys", tut_keys)
	cfg.set_value("rewards", "daily_day", daily_claimed_day)
	cfg.set_value("settings", "quality_mode", quality_mode)
	cfg.set_value("settings", "difficulty_mode", difficulty_mode)
	cfg.set_value("settings", "show_fps", show_fps)
	cfg.set_value("settings", "sound_enabled", sound_enabled)
	cfg.set_value("settings", "music_enabled", music_enabled)
	# Atomic save prevents corrupted config if Android kills process mid-write
	var tmp_path: String = "user://insta_run_save.cfg.tmp"
	var final_path: String = "user://insta_run_save.cfg"
	if cfg.save(tmp_path) == OK:
		var err_mv: int = DirAccess.rename_absolute(
			ProjectSettings.globalize_path(tmp_path),
			ProjectSettings.globalize_path(final_path)
		)
		if err_mv != OK:
			cfg.save(final_path)
	else:
		cfg.save(final_path)
