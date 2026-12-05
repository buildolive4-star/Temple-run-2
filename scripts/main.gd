extends Node3D

const PlayerScript: GDScript = preload("res://scripts/player.gd")
const TrackSpawnerScript: GDScript = preload("res://scripts/track_spawner.gd")
const HudScript: GDScript = preload("res://scripts/hud.gd")

var player: Node3D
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
	sky_mat.sky_top_color = Color(0.14, 0.34, 0.62)
	sky_mat.sky_horizon_color = Color(0.95, 0.66, 0.36)
	sky_mat.ground_bottom_color = Color(0.14, 0.12, 0.10)
	sky_mat.ground_horizon_color = Color(0.55, 0.42, 0.28)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.95, 0.90, 0.82)
	env.ambient_light_energy = 0.75
	env.fog_enabled = false

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.add_to_group("sun_lights")
	sun.light_color = Color(1.0, 0.94, 0.82)
	sun.light_energy = 1.45
	# Keep real-time shadow maps off by default for instant boot & zero mobile GPU hang
	sun.shadow_enabled = false
	sun.rotation_degrees = Vector3(-42.0, -32.0, 0.0)
	add_child(sun)

func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 66.0
	camera.near = 0.2
	camera.far = 180.0
	camera.position = Vector3(0.0, 4.4, 7.2)
	add_child(camera)
	camera.current = true
	camera.look_at(Vector3(0.0, 1.5, -14.0), Vector3.UP)

func _setup_world_nodes() -> void:
	spawner = Node3D.new()
	spawner.set_script(TrackSpawnerScript)
	add_child(spawner)

	player = Node3D.new()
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

func _reset_to_title() -> void:
	is_running = false
	is_game_over = false
	run_speed = 15.0
	distance_traveled = 0.0
	coins_collected = 0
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
	player.call("reset_player")
	spawner.call("reset_track")
	hud.call("show_playing")

func _on_pause_toggled(paused: bool) -> void:
	if not is_running or is_game_over:
		return
	get_tree().paused = paused

func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)
	if is_running and not is_game_over:
		run_speed = minf(max_speed, run_speed + dt * 0.42)
		var step: float = run_speed * dt
		distance_traveled += step
		player.call("update_run", dt, run_speed)
		var result: Dictionary = spawner.call(
			"advance_and_check",
			dt,
			run_speed,
			player.position,
			bool(player.get("is_sliding")),
			player.position.y
		)
		coins_collected += int(result["coins"])
		if bool(result["hit"]):
			_trigger_game_over()
			return
		var score: int = int(distance_traveled * 2.0) + coins_collected * 25
		hud.call("update_score", score, int(distance_traveled), coins_collected, run_speed)
	else:
		player.call("update_idle", dt)

	var target_cam := Vector3(
		player.position.x * 0.58,
		4.2 + player.position.y * 0.35,
		7.0
	)
	camera.position = camera.position.lerp(target_cam, minf(dt * 8.0, 1.0))
	camera.look_at(Vector3(player.position.x * 0.45, 1.65 + player.position.y * 0.25, -14.0), Vector3.UP)

func _trigger_game_over() -> void:
	is_game_over = true
	is_running = false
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
