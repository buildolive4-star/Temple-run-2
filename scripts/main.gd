extends Node3D

const PlayerScript: GDScript = preload("res://scripts/player.gd")
const TrackSpawnerScript: GDScript = preload("res://scripts/track_spawner.gd")
const HudScript: GDScript = preload("res://scripts/hud.gd")

var player: CharacterBody3D
var spawner: Node3D
var camera: Camera3D
var hud: CanvasLayer

var is_running: bool = false
var is_game_over: bool = false
var run_speed: float = 15.0
var max_speed: float = 34.0
var distance_traveled: float = 0.0
var coins_collected: int = 0
var best_score: int = 0
var camera_shake: float = 0.0

func _ready() -> void:
	Engine.max_fps = 60
	_load_best_score()
	_setup_environment_and_lights()
	_setup_camera()
	_setup_world_nodes()
	_setup_hud()
	_reset_to_title()

func _setup_environment_and_lights() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.16, 0.42, 0.68)
	sky_mat.sky_horizon_color = Color(0.95, 0.72, 0.44)
	sky_mat.ground_bottom_color = Color(0.11, 0.16, 0.10)
	sky_mat.ground_horizon_color = Color(0.56, 0.46, 0.30)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.92, 0.88, 0.80)
	env.ambient_light_energy = 0.72
	# Lightweight GLES3 depth fog blends distant trees & temple horizon smoothly with zero pop-in
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.84, 0.66, 0.44)
	env.fog_light_energy = 0.85
	env.fog_depth_curve = 1.25
	env.fog_depth_begin = 58.0
	env.fog_depth_end = 140.0
	env.fog_sky_affect = 0.22

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.add_to_group("sun_lights")
	sun.light_color = Color(1.0, 0.92, 0.78)
	sun.light_energy = 1.50
	sun.shadow_enabled = false
	sun.rotation_degrees = Vector3(-40.0, -34.0, 0.0)
	add_child(sun)

	# Subtle cool jungle rim/fill light (no shadows) to accentuate carved stone relief & 3D model depth
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.62, 0.80, 0.92)
	fill.light_energy = 0.38
	fill.shadow_enabled = false
	fill.rotation_degrees = Vector3(-24.0, 142.0, 0.0)
	add_child(fill)

func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 65.0
	camera.near = 0.2
	camera.far = 158.0
	camera.position = Vector3(0.0, 4.2, 6.8)
	add_child(camera)
	camera.current = true
	camera.look_at(Vector3(0.0, 1.5, -14.0), Vector3.UP)

func _setup_world_nodes() -> void:
	spawner = Node3D.new()
	spawner.set_script(TrackSpawnerScript)
	add_child(spawner)
	spawner.connect("obstacle_hit", _on_obstacle_hit)
	spawner.connect("coin_collected", _on_coin_collected)

	player = CharacterBody3D.new()
	player.set_script(PlayerScript)
	add_child(player)

func _setup_hud() -> void:
	hud = CanvasLayer.new()
	hud.set_script(HudScript)
	add_child(hud)
	hud.start_pressed.connect(_start_run)
	hud.restart_pressed.connect(_start_run)
	hud.pause_toggled.connect(_on_pause_toggled)
	if player.has_signal("model_loaded"):
		player.connect("model_loaded", _on_model_loaded)
	PerformanceManager.telemetry_updated.connect(hud.update_telemetry)

func _on_model_loaded(model_path: String) -> void:
	if not is_running and not is_game_over:
		hud.call("show_title", best_score, model_path)

func _on_coin_collected() -> void:
	if not is_running or is_game_over:
		return
	coins_collected += 1

func _on_obstacle_hit() -> void:
	if not is_running or is_game_over:
		return
	_trigger_game_over()

func _reset_to_title() -> void:
	is_running = false
	is_game_over = false
	run_speed = 15.0
	distance_traveled = 0.0
	coins_collected = 0
	camera_shake = 0.0
	player.call("reset_player")
	spawner.call("reset_track")
	hud.call("show_title", best_score, String(player.get("loaded_model_path")))

func _start_run() -> void:
	get_tree().paused = false
	is_running = true
	is_game_over = false
	run_speed = 15.5
	distance_traveled = 0.0
	coins_collected = 0
	camera_shake = 0.0
	player.call("reset_player")
	player.call("set_running_state", true, run_speed)
	spawner.call("reset_track")
	hud.call("show_playing")

func _on_pause_toggled(paused: bool) -> void:
	if not is_running or is_game_over:
		return
	get_tree().paused = paused

func _physics_process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)
	if is_running and not is_game_over:
		run_speed = minf(max_speed, run_speed + dt * 0.42)
		player.call("set_running_state", true, run_speed)
		distance_traveled += run_speed * dt
		spawner.call("advance_track", dt, run_speed)
		var score: int = int(distance_traveled * 2.0) + coins_collected * 25
		hud.call("update_score", score, int(distance_traveled), coins_collected, run_speed)

	# Dynamic chase camera with speed FOV boost and crash camera shake
	var speed_ratio: float = clampf((run_speed - 15.0) / (max_speed - 15.0), 0.0, 1.0)
	camera.fov = lerpf(camera.fov, 64.0 + speed_ratio * 10.0, minf(dt * 4.0, 1.0))

	var shake_offset := Vector3.ZERO
	if camera_shake > 0.0:
		camera_shake = maxf(0.0, camera_shake - dt * 2.8)
		shake_offset = Vector3(
			randf_range(-camera_shake, camera_shake),
			randf_range(-camera_shake, camera_shake),
			0.0
		)

	var target_cam := Vector3(
		player.position.x * 0.58,
		4.1 + player.position.y * 0.35,
		6.8
	) + shake_offset
	camera.position = camera.position.lerp(target_cam, minf(dt * 9.0, 1.0))
	camera.look_at(Vector3(player.position.x * 0.45, 1.65 + player.position.y * 0.25, -14.0), Vector3.UP)

func _trigger_game_over() -> void:
	is_game_over = true
	is_running = false
	camera_shake = 0.45
	player.call("trigger_crash")
	var final_score: int = int(distance_traveled * 2.0) + coins_collected * 25
	if final_score > best_score:
		best_score = final_score
		_save_best_score()
	hud.call("show_game_over", final_score, best_score, int(distance_traveled), coins_collected)

func _load_best_score() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://temple_run_save.cfg") == OK:
		best_score = int(cfg.get_value("stats", "best_score", 0))

func _save_best_score() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("stats", "best_score", best_score)
	cfg.save("user://temple_run_save.cfg")
