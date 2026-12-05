extends Node3D

signal model_loaded(model_path: String)

const MODEL_CANDIDATES: Array[String] = [
	"res://processed/models/male_explorer.glb",
	"res://male explorer 3d model.glb",
	"res://Asset/male explorer 3d model.glb",
	"res://Asset/Male modell.glb",
	"res://Asset/male_modell.glb"
]

const SEARCH_FOLDERS: Array[String] = [
	"res://processed/models",
	"res://",
	"res://Asset",
	"res://incoming/models"
]

const LANE_WIDTH: float = 2.7
const JUMP_VELOCITY: float = 12.6
const GRAVITY: float = 34.0
const SLIDE_DURATION: float = 0.65

var current_lane: int = 0
var velocity_y: float = 0.0
var is_grounded: bool = true
var is_sliding: bool = false
var slide_timer: float = 0.0
var run_cycle: float = 0.0
var loaded_model_path: String = "Loading 3D Explorer..."

var model_pivot: Node3D
var fallback_mesh: MeshInstance3D
var anim_player: AnimationPlayer
var _touch_start: Vector2 = Vector2.ZERO
var _touch_active: bool = false

func _ready() -> void:
	model_pivot = Node3D.new()
	add_child(model_pivot)
	_build_fallback_explorer()
	call_deferred("_load_explorer_model")

func _collect_candidate_paths() -> Array[String]:
	var paths: Array[String] = []
	for p: String in MODEL_CANDIDATES:
		paths.append(p)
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
					var full: String = folder + "/" + fname
					if not paths.has(full):
						paths.append(full)
			fname = dir.get_next()
		dir.list_dir_end()
	return paths

func _load_explorer_model() -> void:
	var candidates: Array[String] = _collect_candidate_paths()
	for path: String in candidates:
		if ResourceLoader.exists(path):
			var packed: Resource = load(path)
			if packed is PackedScene:
				var instance: Node = (packed as PackedScene).instantiate()
				if instance is Node3D:
					var root3d: Node3D = instance as Node3D
					var meshes: Array[MeshInstance3D] = []
					_collect_meshes(root3d, meshes)
					if not meshes.is_empty():
						if is_instance_valid(fallback_mesh):
							fallback_mesh.queue_free()
						model_pivot.add_child(root3d)
						_normalize_model_transform(root3d, meshes)
						anim_player = _find_animation_player(root3d)
						if anim_player != null:
							_play_best_run_animation()
						loaded_model_path = path
						model_loaded.emit(path)
						print("[TempleRun2] Loaded 3D Explorer Model: ", path)
						return
					else:
						root3d.queue_free()
	loaded_model_path = "Fallback (Upload real binary .glb in Asset/)"
	model_loaded.emit(loaded_model_path)

func _normalize_model_transform(root: Node3D, meshes: Array[MeshInstance3D]) -> void:
	if meshes.is_empty():
		return
	var combined := AABB()
	var first: bool = true
	for m: MeshInstance3D in meshes:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var local_aabb: AABB = m.get_aabb()
		var xform: Transform3D = m.transform
		var p: Node = m.get_parent()
		while p != null and p != root:
			if p is Node3D:
				xform = (p as Node3D).transform * xform
			p = p.get_parent()
		var world_aabb: AABB = xform * local_aabb
		if first:
			combined = world_aabb
			first = false
		else:
			combined = combined.merge(world_aabb)

	var height: float = maxf(combined.size.y, 0.01)
	var target_height: float = 1.85
	var s: float = clampf(target_height / height, 0.001, 1000.0)
	root.scale = Vector3(s, s, s)
	var center: Vector3 = combined.get_center()
	root.position = Vector3(
		-center.x * s,
		-combined.position.y * s,
		-center.z * s
	)
	root.rotation_degrees.y = 180.0

func _collect_meshes(node: Node, out_list: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out_list.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		_collect_meshes(child, out_list)

func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child: Node in node.get_children():
		var found: AnimationPlayer = _find_animation_player(child)
		if found != null:
			return found
	return null

func _play_best_run_animation() -> void:
	if anim_player == null:
		return
	var list: PackedStringArray = anim_player.get_animation_list()
	if list.is_empty():
		return
	for anim_name: String in list:
		if anim_name.to_lower().contains("run") or anim_name.to_lower().contains("walk"):
			anim_player.play(anim_name)
			return
	anim_player.play(list[0])

func _build_fallback_explorer() -> void:
	fallback_mesh = MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.35
	cap.height = 1.2
	fallback_mesh.mesh = cap
	fallback_mesh.position.y = 0.95
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.16, 0.82, 0.92)
	mat.roughness = 0.35
	fallback_mesh.material_override = mat
	model_pivot.add_child(fallback_mesh)

func reset_player() -> void:
	current_lane = 0
	position = Vector3.ZERO
	velocity_y = 0.0
	is_grounded = true
	is_sliding = false
	slide_timer = 0.0
	model_pivot.position = Vector3.ZERO
	model_pivot.rotation = Vector3.ZERO
	model_pivot.scale = Vector3.ONE

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch_ev: InputEventScreenTouch = event as InputEventScreenTouch
		if touch_ev.pressed:
			_touch_start = touch_ev.position
			_touch_active = true
		else:
			_touch_active = false
	elif event is InputEventScreenDrag and _touch_active:
		var drag_ev: InputEventScreenDrag = event as InputEventScreenDrag
		var delta_v: Vector2 = drag_ev.position - _touch_start
		if delta_v.length() >= 48.0:
			_touch_active = false
			if absf(delta_v.x) > absf(delta_v.y):
				if delta_v.x > 0.0:
					move_lane(1)
				else:
					move_lane(-1)
			else:
				if delta_v.y < 0.0:
					jump()
				else:
					slide()
	elif event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo:
			match key_ev.keycode:
				KEY_LEFT, KEY_A: move_lane(-1)
				KEY_RIGHT, KEY_D: move_lane(1)
				KEY_UP, KEY_W, KEY_SPACE: jump()
				KEY_DOWN, KEY_S: slide()

func move_lane(dir: int) -> void:
	current_lane = clampi(current_lane + dir, -1, 1)

func jump() -> void:
	if is_grounded:
		velocity_y = JUMP_VELOCITY
		is_grounded = false
		is_sliding = false
		slide_timer = 0.0

func slide() -> void:
	if not is_grounded:
		velocity_y = minf(velocity_y, -24.0)
	is_sliding = true
	slide_timer = SLIDE_DURATION

func update_idle(delta: float) -> void:
	run_cycle += delta * 2.2
	model_pivot.position.y = sin(run_cycle) * 0.05
	model_pivot.rotation.z = lerpf(model_pivot.rotation.z, 0.0, delta * 8.0)

func update_run(delta: float, speed: float) -> void:
	var target_x: float = float(current_lane) * LANE_WIDTH
	var prev_x: float = position.x
	position.x = lerpf(position.x, target_x, minf(delta * 14.0, 1.0))
	var lateral_vel: float = (position.x - prev_x) / maxf(delta, 0.001)

	if not is_grounded:
		velocity_y -= GRAVITY * delta
		position.y += velocity_y * delta
		if position.y <= 0.0:
			position.y = 0.0
			velocity_y = 0.0
			is_grounded = true

	if is_sliding:
		slide_timer -= delta
		if slide_timer <= 0.0:
			is_sliding = false

	run_cycle += delta * (speed * 0.72)
	var target_scale: Vector3 = Vector3(1.08, 0.52, 1.08) if is_sliding else Vector3.ONE
	model_pivot.scale = model_pivot.scale.lerp(target_scale, minf(delta * 16.0, 1.0))

	var bob: float = absf(sin(run_cycle)) * 0.14 if (is_grounded and not is_sliding) else 0.0
	model_pivot.position.y = lerpf(model_pivot.position.y, bob, minf(delta * 18.0, 1.0))

	var target_tilt_z: float = clampf(-lateral_vel * 0.032, -0.28, 0.28)
	var target_pitch_x: float = -0.45 if is_sliding else (-0.14 if is_grounded else 0.16)
	model_pivot.rotation.z = lerpf(model_pivot.rotation.z, target_tilt_z, minf(delta * 12.0, 1.0))
	model_pivot.rotation.x = lerpf(model_pivot.rotation.x, target_pitch_x, minf(delta * 12.0, 1.0))
	model_pivot.rotation.y = sin(run_cycle) * 0.08 if (is_grounded and not is_sliding) else 0.0
