extends Node3D

const PlayerScript: GDScript = preload("res://scripts/player.gd")
const TrackSpawnerScript: GDScript = preload("res://scripts/track_spawner.gd")
const HudScript: GDScript = preload("res://scripts/hud.gd")

enum GamePage {
	HOME,
	CHARACTERS,
	SETTINGS,
	PLAYING,
	PAUSED,
	GAME_OVER
}

var player: CharacterBody3D
var spawner: Node3D
var camera: Camera3D
var sky_backdrop: MeshInstance3D
var _sky_tex_aspect: float = 0.5628
var hud: CanvasLayer

var current_page: GamePage = GamePage.HOME
var is_running: bool = false
var is_game_over: bool = false

var run_speed: float = 13.0
var start_speed: float = 13.0
var max_speed: float = 25.0
var speed_accel: float = 0.24

var distance_traveled: float = 0.0
var coins_collected: int = 0
var best_score: int = 0
var total_coins: int = 0
var camera_shake: float = 0.0

var selected_character_id: String = "explorer"
var selected_character_name: String = "Explorer"
var quality_mode: int = 1
var difficulty_mode: int = 1
var show_fps: bool = true
var sound_enabled: bool = true
var music_enabled: bool = true

var _world_loaded: bool = false
var _world_ready_text: String = "Loading 3D Temple World... 0%"
var _low_fps_streak: int = 0

func _ready() -> void:
	process_priority = 10
	Engine.max_fps = 0
	_load_save_data()
	AudioManager.set_sound_enabled(sound_enabled)
	AudioManager.set_music_enabled(music_enabled)
	_apply_difficulty_tuning()
	_setup_environment_and_lights()
	_setup_camera()
	_setup_world_nodes()
	_setup_hud()
	_apply_quality_mode(quality_mode)
	_open_home_page()

var sun_light: DirectionalLight3D

func _apply_quality_mode(mode: int) -> void:
	quality_mode = clampi(mode, 0, 2)
	var vp: Viewport = get_viewport()
	if vp != null:
		match quality_mode:
			0: vp.scaling_3d_scale = 0.65
			1: vp.scaling_3d_scale = 0.75
			_: vp.scaling_3d_scale = 0.90
	if is_instance_valid(spawner):
		spawner.call("set_quality_mode", quality_mode)

func _apply_difficulty_tuning() -> void:
	match difficulty_mode:
		0:
			# Relaxed (smooth & easy)
			start_speed = 14.5
			max_speed = 24.0
			speed_accel = 0.22
		1:
			# Normal (snappy, fast, smooth & fun)
			start_speed = 16.8
			max_speed = 29.5
			speed_accel = 0.30
		_:
			# Pro (classic turbo rush)
			start_speed = 19.5
			max_speed = 35.0
			speed_accel = 0.42

func _setup_environment_and_lights() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.14, 0.42, 0.74)
	sky_mat.sky_horizon_color = Color(0.98, 0.72, 0.40)
	sky_mat.ground_bottom_color = Color(0.11, 0.16, 0.09)
	sky_mat.ground_horizon_color = Color(0.56, 0.46, 0.28)
	sky.sky_material = sky_mat
	env.sky = sky

	# Single-pass GLES3 lighting: ZERO offscreen HDR/post-process FBOs, ZERO shadow-map passes!
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.96, 0.90, 0.80)
	env.ambient_light_energy = 0.82
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.adjustment_enabled = false

	# Lightweight golden sunrise horizon haze far down the track (>76m) blending seamlessly into the backdrop!
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.98, 0.78, 0.42)
	env.fog_light_energy = 0.62
	env.fog_depth_curve = 1.45
	env.fog_depth_begin = 76.0
	env.fog_depth_end = 138.0
	env.fog_sky_affect = 0.0

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.add_to_group("sun_lights")
	sun_light.light_color = Color(1.0, 0.94, 0.78)
	sun_light.light_energy = 1.65
	sun_light.shadow_enabled = false
	sun_light.rotation_degrees = Vector3(-36.0, -28.0, 0.0)
	add_child(sun_light)

	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.55, 0.78, 1.0)
	fill.light_energy = 0.42
	fill.shadow_enabled = false
	fill.rotation_degrees = Vector3(-24.0, 146.0, 0.0)
	add_child(fill)

func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 62.0
	camera.near = 0.2
	camera.far = 185.0
	camera.position = Vector3(0.8, 2.4, 4.9)
	add_child(camera)
	camera.current = true
	camera.look_at(Vector3(0.0, 1.35, -3.5), Vector3.UP)
	_setup_sky_backdrop()

func _setup_sky_backdrop() -> void:
	if not ResourceLoader.exists("res://assets/textures/sky_backdrop.png"):
		return
	var res: Resource = load("res://assets/textures/sky_backdrop.png")
	if not (res is Texture2D):
		return
	var tex: Texture2D = res as Texture2D
	_sky_tex_aspect = float(tex.get_width()) / maxf(float(tex.get_height()), 1.0)

	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.disable_fog = true
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	sky_backdrop = MeshInstance3D.new()
	sky_backdrop.mesh = quad
	sky_backdrop.material_override = mat
	sky_backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sky_backdrop.position = Vector3(0.0, 0.0, -172.0)
	camera.add_child(sky_backdrop)
	_update_sky_backdrop_transform()

func _update_sky_backdrop_transform() -> void:
	if not is_instance_valid(sky_backdrop) or not is_instance_valid(camera):
		return
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var vp_size: Vector2 = vp.get_visible_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return
	var dist: float = 172.0
	var frust_h: float = 2.0 * dist * tan(deg_to_rad(camera.fov * 0.5)) * 1.04
	var frust_w: float = frust_h * (vp_size.x / vp_size.y)
	# Aspect-locked cover scale -> ZERO stretching on any Android phone or tablet!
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
	spawner.connect("environment_progress", _on_environment_progress)
	spawner.call("set_quality_mode", quality_mode)

	player = CharacterBody3D.new()
	player.set_script(PlayerScript)
	add_child(player)
	player.connect("model_loaded", _on_character_model_loaded)
	player.call("select_character", selected_character_id)

func _setup_hud() -> void:
	hud = CanvasLayer.new()
	hud.set_script(HudScript)
	add_child(hud)
	hud.play_pressed.connect(_start_run)
	hud.restart_pressed.connect(_start_run)
	hud.open_characters_pressed.connect(_open_characters_page)
	hud.open_settings_pressed.connect(_open_settings_page)
	hud.back_to_home_pressed.connect(_open_home_page)
	hud.character_selected.connect(_on_character_selected)
	hud.quality_changed.connect(_on_quality_changed)
	hud.difficulty_changed.connect(_on_difficulty_changed)
	hud.fps_toggled.connect(_on_fps_toggled)
	hud.sound_toggled.connect(_on_sound_toggled)
	hud.music_toggled.connect(_on_music_toggled)
	hud.pause_pressed.connect(_on_pause_pressed)
	hud.resume_pressed.connect(_on_resume_pressed)

	hud.call("configure_catalog", player.call("get_character_catalog"), selected_character_id)
	hud.call("configure_settings", quality_mode, difficulty_mode, show_fps, sound_enabled, music_enabled)
	hud.call("set_world_ready", false, 0, _world_ready_text)
	PerformanceManager.telemetry_updated.connect(_on_telemetry_updated)

func _on_environment_progress(loaded: int, total: int, label: String) -> void:
	var pct: int = clampi(int(round(float(loaded) / maxf(float(total), 1.0) * 100.0)), 0, 100)
	if loaded >= total:
		_world_loaded = true
		_world_ready_text = "%s Ready • Temple World Loaded" % selected_character_name
		hud.call("set_world_ready", true, 100, _world_ready_text)
	else:
		_world_loaded = false
		_world_ready_text = "Loading %s (%d%%)..." % [label, pct]
		hud.call("set_world_ready", false, pct, _world_ready_text)

func _on_character_model_loaded(char_id: String, display_name: String, _model_path: String) -> void:
	selected_character_id = char_id
	selected_character_name = display_name
	if _world_loaded:
		_world_ready_text = "%s Ready • Temple World Loaded" % display_name
		hud.call("set_world_ready", true, 100, _world_ready_text)

func _on_character_selected(char_id: String) -> void:
	selected_character_id = char_id
	player.call("select_character", char_id)
	_save_data()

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
		if fps > 5.0 and fps < 42.0:
			_low_fps_streak += 1
			if _low_fps_streak >= 3:
				_low_fps_streak = 0
				_apply_quality_mode(quality_mode - 1)
				hud.call("configure_settings", quality_mode, difficulty_mode, show_fps, sound_enabled, music_enabled)
		else:
			_low_fps_streak = 0

func _open_home_page() -> void:
	get_tree().paused = false
	current_page = GamePage.HOME
	is_running = false
	is_game_over = false
	camera_shake = 0.0
	run_speed = start_speed
	AudioManager.set_gameplay_intensity(false)
	player.call("reset_player")
	player.call("set_showcase_mode", true)
	spawner.call("reset_track")
	hud.call("show_home", best_score, total_coins, _world_ready_text)

func _open_characters_page() -> void:
	get_tree().paused = false
	current_page = GamePage.CHARACTERS
	is_running = false
	is_game_over = false
	AudioManager.set_gameplay_intensity(false)
	player.call("reset_player")
	player.call("set_showcase_mode", true)
	hud.call("configure_catalog", player.call("get_character_catalog"), selected_character_id)
	hud.call("show_characters", selected_character_id)

func _open_settings_page() -> void:
	get_tree().paused = false
	current_page = GamePage.SETTINGS
	is_running = false
	is_game_over = false
	AudioManager.set_gameplay_intensity(false)
	hud.call("configure_settings", quality_mode, difficulty_mode, show_fps, sound_enabled, music_enabled)
	hud.call("show_settings")

func _start_run() -> void:
	# Do NOT allow starting until 100% of 3D models are completely loaded!
	if not _world_loaded:
		return
	get_tree().paused = false
	current_page = GamePage.PLAYING
	is_running = true
	is_game_over = false
	_apply_difficulty_tuning()
	run_speed = start_speed
	distance_traveled = 0.0
	coins_collected = 0
	camera_shake = 0.0
	_low_fps_streak = 0
	AudioManager.set_gameplay_intensity(true)
	player.call("reset_player")
	player.call("set_showcase_mode", false)
	player.call("set_running_state", true, run_speed)
	spawner.call("reset_track")
	hud.call("show_playing")

func _on_pause_pressed() -> void:
	if current_page != GamePage.PLAYING:
		return
	current_page = GamePage.PAUSED
	get_tree().paused = true
	AudioManager.set_gameplay_intensity(false)
	hud.call("show_pause")

func _on_resume_pressed() -> void:
	if current_page != GamePage.PAUSED:
		return
	current_page = GamePage.PLAYING
	get_tree().paused = false
	AudioManager.set_gameplay_intensity(true)
	hud.call("hide_pause")

func _on_coin_collected() -> void:
	if not is_running or is_game_over:
		return
	coins_collected += 1
	AudioManager.play_coin()

func _on_obstacle_hit() -> void:
	if not is_running or is_game_over:
		return
	_trigger_game_over()

func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)

	if current_page == GamePage.PLAYING and is_running and not is_game_over:
		run_speed = minf(max_speed, run_speed + dt * speed_accel)
		player.call("set_running_state", true, run_speed)
		distance_traveled += run_speed * dt
		spawner.call("advance_track", dt, run_speed, player.position, bool(player.get("is_sliding")))
		var score: int = int(distance_traveled * 2.0) + coins_collected * 25
		hud.call("update_score", score, int(distance_traveled), coins_collected, run_speed)

	# Smooth cinematic camera framing tailored to each page (frame-rate independent!)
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
		GamePage.HOME, GamePage.SETTINGS:
			target_pos = Vector3(0.65, 2.45, 5.45)
			target_look = Vector3(0.0, 1.50, -6.0)
			target_fov = 62.0
		GamePage.CHARACTERS:
			target_pos = Vector3(0.35, 1.78, 3.65)
			target_look = Vector3(0.0, 1.05, 0.0)
			target_fov = 52.0
		_:
			var speed_ratio: float = clampf((run_speed - start_speed) / maxf(max_speed - start_speed, 1.0), 0.0, 1.0)
			target_fov = 63.0 + speed_ratio * 8.0
			target_pos = Vector3(
				player.position.x * 0.56,
				4.05 + player.position.y * 0.34,
				6.75
			) + shake_offset
			target_look = Vector3(player.position.x * 0.44, 1.60 + player.position.y * 0.24, -14.5)

	var fov_t: float = 1.0 - exp(-6.0 * dt)
	var pos_t: float = 1.0 - exp(-10.0 * dt)
	camera.fov = lerpf(camera.fov, target_fov, fov_t)
	camera.position = camera.position.lerp(target_pos, pos_t)
	camera.look_at(target_look, Vector3.UP)
	_update_sky_backdrop_transform()

func _trigger_game_over() -> void:
	current_page = GamePage.GAME_OVER
	is_game_over = true
	is_running = false
	camera_shake = 0.42
	AudioManager.play_crash()
	AudioManager.set_gameplay_intensity(false)
	player.call("trigger_crash")

	var final_score: int = int(distance_traveled * 2.0) + coins_collected * 25
	total_coins += coins_collected
	var is_new_best: bool = false
	if final_score > best_score:
		best_score = final_score
		is_new_best = true
	_save_data()
	hud.call("show_game_over", final_score, best_score, is_new_best, int(distance_traveled), coins_collected, total_coins)

func _load_save_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://temple_run_save.cfg") == OK:
		best_score = int(cfg.get_value("stats", "best_score", 0))
		total_coins = int(cfg.get_value("stats", "total_coins", 0))
		selected_character_id = String(cfg.get_value("player", "character_id", "explorer"))
		quality_mode = int(cfg.get_value("settings", "quality_mode", 1))
		difficulty_mode = int(cfg.get_value("settings", "difficulty_mode", 1))
		show_fps = bool(cfg.get_value("settings", "show_fps", true))
		sound_enabled = bool(cfg.get_value("settings", "sound_enabled", true))
		music_enabled = bool(cfg.get_value("settings", "music_enabled", true))

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		match current_page:
			GamePage.CHARACTERS, GamePage.SETTINGS, GamePage.GAME_OVER:
				_open_home_page()
			GamePage.PLAYING:
				_on_pause_pressed()
			GamePage.PAUSED:
				_on_resume_pressed()

func _save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("stats", "best_score", best_score)
	cfg.set_value("stats", "total_coins", total_coins)
	cfg.set_value("player", "character_id", selected_character_id)
	cfg.set_value("settings", "quality_mode", quality_mode)
	cfg.set_value("settings", "difficulty_mode", difficulty_mode)
	cfg.set_value("settings", "show_fps", show_fps)
	cfg.set_value("settings", "sound_enabled", sound_enabled)
	cfg.set_value("settings", "music_enabled", music_enabled)
	cfg.save("user://temple_run_save.cfg")
