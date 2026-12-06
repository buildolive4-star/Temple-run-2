extends CharacterBody3D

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
const JUMP_VELOCITY: float = 13.8
const GRAVITY: float = 38.0
const FAST_FALL_SPEED: float = -26.0
const SLIDE_DURATION: float = 0.68
const COYOTE_TIME: float = 0.12
const INPUT_BUFFER_TIME: float = 0.15

var current_lane: int = 0
var is_sliding: bool = false
var is_crashed: bool = false
var is_running_active: bool = false
var current_run_speed: float = 15.0

var slide_timer: float = 0.0
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var crash_timer: float = 0.0
var run_cycle: float = 0.0
var loaded_model_path: String = "Loading 3D Explorer..."

var collider: CollisionShape3D
var capsule_shape: CapsuleShape3D
var model_pivot: Node3D
var fallback_mesh: MeshInstance3D
var skeleton: Skeleton3D
var anim_player: AnimationPlayer

# Cached skeleton bone indices & rest transforms for smooth real-time animation
var _bones: Dictionary = {}
var _rest_rot: Dictionary = {}
var _rest_pos: Dictionary = {}
var _global_rest_inv: Dictionary = {}

# Footstep & landing dust ring
var _dust_nodes: Array[Dictionary] = []
var _dust_mat: StandardMaterial3D
var _was_on_floor: bool = true

var _touch_start: Vector2 = Vector2.ZERO
var _touch_active: bool = false

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(45.0)

	capsule_shape = CapsuleShape3D.new()
	capsule_shape.radius = 0.36
	capsule_shape.height = 1.75
	collider = CollisionShape3D.new()
	collider.shape = capsule_shape
	collider.position = Vector3(0.0, 0.88, 0.0)
	add_child(collider)

	model_pivot = Node3D.new()
	add_child(model_pivot)

	_dust_mat = StandardMaterial3D.new()
	_dust_mat.albedo_color = Color(0.85, 0.76, 0.62, 0.72)
	_dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dust_mat.roughness = 1.0

	_build_fallback_explorer()
	call_deferred("_load_explorer_model")

const ENV_MODEL_KEYWORDS: Array[String] = [
	"tree",
	"gate",
	"arch",
	"tripo demo",
	"tripo_demo",
	"bldg",
	"rock",
	"prop",
	"temple",
	"pillar",
	"wall",
	"bush",
	"foliage"
]

func _is_environment_model(file_name_lower: String) -> bool:
	for kw: String in ENV_MODEL_KEYWORDS:
		if file_name_lower.contains(kw):
			return true
	return false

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
				if (low.ends_with(".glb") or low.ends_with(".gltf")) and not _is_environment_model(low):
					var full: String = (folder + fname) if folder.ends_with("/") else (folder + "/" + fname)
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
						skeleton = _find_skeleton(root3d)
						if skeleton != null:
							_cache_humanoid_rig(skeleton)
						anim_player = _find_animation_player(root3d)
						if anim_player != null and not anim_player.get_animation_list().is_empty():
							_play_best_run_animation()
						loaded_model_path = path
						model_loaded.emit(path)
						print("[TempleRun2] Loaded Rigged 3D Model: ", path, " | Bones mapped: ", _bones.size())
						return
					else:
						root3d.queue_free()
	loaded_model_path = "Fallback Explorer"
	model_loaded.emit(loaded_model_path)

func _normalize_model_transform(root: Node3D, meshes: Array[MeshInstance3D]) -> void:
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
	# Model toes point +Z in glTF rest pose -> rotate 180 deg to run toward -Z
	root.rotation_degrees.y = 180.0

func _collect_meshes(node: Node, out_list: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out_list.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		_collect_meshes(child, out_list)

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child: Node in node.get_children():
		var found: Skeleton3D = _find_skeleton(child)
		if found != null:
			return found
	return null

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

func _cache_humanoid_rig(skel: Skeleton3D) -> void:
	_bones.clear()
	_rest_rot.clear()
	_rest_pos.clear()
	_global_rest_inv.clear()

	var lookup: Dictionary = {
		"hip": ["Hip", "Hips", "Pelvis", "mixamorig:Hips"],
		"waist": ["Waist", "Spine", "mixamorig:Spine"],
		"spine1": ["Spine01", "Spine1", "mixamorig:Spine1"],
		"spine2": ["Spine02", "Spine2", "Chest", "mixamorig:Spine2"],
		"head": ["Head", "NeckTwist01", "mixamorig:Head"],
		"l_thigh": ["L_Thigh", "LeftUpLeg", "thigh_l", "mixamorig:LeftUpLeg"],
		"l_calf": ["L_Calf", "LeftLeg", "calf_l", "shin_l", "mixamorig:LeftLeg"],
		"l_foot": ["L_Foot", "LeftFoot", "foot_l", "mixamorig:LeftFoot"],
		"r_thigh": ["R_Thigh", "RightUpLeg", "thigh_r", "mixamorig:RightUpLeg"],
		"r_calf": ["R_Calf", "RightLeg", "calf_r", "shin_r", "mixamorig:RightLeg"],
		"r_foot": ["R_Foot", "RightFoot", "foot_r", "mixamorig:RightFoot"],
		"l_upperarm": ["L_Upperarm", "LeftArm", "upperarm_l", "mixamorig:LeftArm"],
		"l_forearm": ["L_Forearm", "LeftForeArm", "forearm_l", "mixamorig:LeftForeArm"],
		"r_upperarm": ["R_Upperarm", "RightArm", "upperarm_r", "mixamorig:RightArm"],
		"r_forearm": ["R_Forearm", "RightForeArm", "forearm_r", "mixamorig:RightForeArm"]
	}

	var count: int = skel.get_bone_count()
	for key: String in lookup.keys():
		var aliases: Array = lookup[key]
		var found_idx: int = -1
		for alias: String in aliases:
			var direct: int = skel.find_bone(alias)
			if direct != -1:
				found_idx = direct
				break
		if found_idx == -1:
			for i: int in range(count):
				var bname: String = skel.get_bone_name(i).to_lower()
				for alias: String in aliases:
					if bname == alias.to_lower():
						found_idx = i
						break
				if found_idx != -1:
					break
		if found_idx != -1:
			_bones[key] = found_idx
			var rest_xf: Transform3D = skel.get_bone_rest(found_idx)
			_rest_rot[key] = rest_xf.basis.orthonormalized().get_rotation_quaternion()
			_rest_pos[key] = rest_xf.origin
			_global_rest_inv[key] = skel.get_bone_global_rest(found_idx).basis.orthonormalized().inverse()

func _rotate_bone_char_space(key: String, pitch_x: float, yaw_y: float = 0.0, roll_z: float = 0.0, blend: float = 1.0) -> void:
	if skeleton == null or not _bones.has(key):
		return
	var idx: int = int(_bones[key])
	var rest_q: Quaternion = _rest_rot[key]
	var inv_basis: Basis = _global_rest_inv[key]

	var q_delta := Quaternion.IDENTITY
	if absf(pitch_x) > 0.0001:
		var ax_x: Vector3 = (inv_basis * Vector3(1.0, 0.0, 0.0)).normalized()
		q_delta = q_delta * Quaternion(ax_x, pitch_x)
	if absf(yaw_y) > 0.0001:
		var ax_y: Vector3 = (inv_basis * Vector3(0.0, 1.0, 0.0)).normalized()
		q_delta = q_delta * Quaternion(ax_y, yaw_y)
	if absf(roll_z) > 0.0001:
		var ax_z: Vector3 = (inv_basis * Vector3(0.0, 0.0, 1.0)).normalized()
		q_delta = q_delta * Quaternion(ax_z, roll_z)

	var target_q: Quaternion = (rest_q * q_delta).normalized()
	if blend < 0.999:
		var current_q: Quaternion = skeleton.get_bone_pose_rotation(idx)
		skeleton.set_bone_pose_rotation(idx, current_q.slerp(target_q, clampf(blend, 0.0, 1.0)))
	else:
		skeleton.set_bone_pose_rotation(idx, target_q)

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
	position = Vector3(0.0, 0.05, 0.0)
	velocity = Vector3.ZERO
	is_sliding = false
	is_crashed = false
	is_running_active = false
	slide_timer = 0.0
	coyote_timer = 0.0
	jump_buffer_timer = 0.0
	crash_timer = 0.0
	run_cycle = 0.0
	_was_on_floor = true
	_set_collider_slide(false)
	model_pivot.position = Vector3.ZERO
	model_pivot.rotation = Vector3.ZERO
	model_pivot.scale = Vector3.ONE
	if skeleton != null:
		skeleton.reset_bone_poses()

func set_running_state(active: bool, speed: float) -> void:
	is_running_active = active
	current_run_speed = speed

func trigger_crash() -> void:
	is_crashed = true
	is_running_active = false
	is_sliding = false
	crash_timer = 0.0
	velocity = Vector3(0.0, 5.2, 0.0)
	_spawn_dust_burst(5)

func _set_collider_slide(sliding: bool) -> void:
	if sliding:
		capsule_shape.height = 0.82
		collider.position.y = 0.42
	else:
		capsule_shape.height = 1.75
		collider.position.y = 0.88

func _unhandled_input(event: InputEvent) -> void:
	if not is_running_active or is_crashed:
		return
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
		if delta_v.length() >= 44.0:
			_touch_active = false
			if absf(delta_v.x) > absf(delta_v.y):
				if delta_v.x > 0.0:
					move_lane(1)
				else:
					move_lane(-1)
			else:
				if delta_v.y < 0.0:
					request_jump()
				else:
					request_slide()
	elif event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo:
			match key_ev.keycode:
				KEY_LEFT, KEY_A: move_lane(-1)
				KEY_RIGHT, KEY_D: move_lane(1)
				KEY_UP, KEY_W, KEY_SPACE: request_jump()
				KEY_DOWN, KEY_S: request_slide()

func move_lane(dir: int) -> void:
	current_lane = clampi(current_lane + dir, -1, 1)

func request_jump() -> void:
	jump_buffer_timer = INPUT_BUFFER_TIME

func request_slide() -> void:
	if not is_on_floor():
		velocity.y = minf(velocity.y, FAST_FALL_SPEED)
	is_sliding = true
	slide_timer = SLIDE_DURATION
	_set_collider_slide(true)
	_spawn_dust_burst(3)

func _physics_process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)
	_update_dust(dt)

	if is_crashed:
		crash_timer += dt
		if not is_on_floor():
			velocity.y -= GRAVITY * dt
		velocity.x = lerpf(velocity.x, 0.0, dt * 6.0)
		velocity.z = 0.0
		move_and_slide()
		position.z = 0.0
		_animate_crash(dt)
		return

	if not is_running_active:
		if not is_on_floor():
			velocity.y -= GRAVITY * dt
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		position.z = 0.0
		_animate_idle(dt)
		return

	# Horizontal spring-damped lane switching physics
	var target_x: float = float(current_lane) * LANE_WIDTH
	var x_diff: float = target_x - position.x
	velocity.x = clampf(x_diff * 15.0, -24.0, 24.0)
	velocity.z = 0.0

	var grounded: bool = is_on_floor()
	if grounded:
		coyote_timer = COYOTE_TIME
		if not _was_on_floor:
			_spawn_dust_burst(4)
	else:
		coyote_timer = maxf(0.0, coyote_timer - dt)
		velocity.y -= GRAVITY * dt
	_was_on_floor = grounded

	if jump_buffer_timer > 0.0:
		jump_buffer_timer -= dt
		if coyote_timer > 0.0:
			velocity.y = JUMP_VELOCITY
			coyote_timer = 0.0
			jump_buffer_timer = 0.0
			is_sliding = false
			slide_timer = 0.0
			_set_collider_slide(false)
			_spawn_dust_burst(3)

	if is_sliding:
		slide_timer -= dt
		if slide_timer <= 0.0:
			is_sliding = false
			_set_collider_slide(false)

	move_and_slide()
	# Keep player locked to Z=0 while world scrolls cleanly at speed
	position.z = 0.0

	var blend: float = clampf(dt * 18.0, 0.0, 1.0)
	if is_sliding:
		_animate_slide(dt, blend)
	elif not is_on_floor():
		_animate_jump(dt, blend)
	else:
		_animate_sprint(dt, blend)

func _animate_idle(dt: float) -> void:
	run_cycle += dt * 2.4
	var breathe: float = sin(run_cycle)
	var blend: float = clampf(dt * 10.0, 0.0, 1.0)
	model_pivot.position.y = lerpf(model_pivot.position.y, 0.0, blend)
	model_pivot.rotation = model_pivot.rotation.lerp(Vector3.ZERO, blend)

	if skeleton == null:
		return
	_rotate_bone_char_space("waist", 0.03 + breathe * 0.02, 0.0, 0.0, blend)
	_rotate_bone_char_space("spine1", 0.02 + breathe * 0.025, 0.0, 0.0, blend)
	_rotate_bone_char_space("spine2", breathe * 0.02, 0.0, 0.0, blend)
	_rotate_bone_char_space("head", -0.02, sin(run_cycle * 0.5) * 0.14, 0.0, blend)
	_rotate_bone_char_space("l_thigh", -0.04, 0.0, 0.03, blend)
	_rotate_bone_char_space("l_calf", 0.08, 0.0, 0.0, blend)
	_rotate_bone_char_space("l_foot", -0.04, 0.0, 0.0, blend)
	_rotate_bone_char_space("r_thigh", 0.04, 0.0, -0.03, blend)
	_rotate_bone_char_space("r_calf", 0.06, 0.0, 0.0, blend)
	_rotate_bone_char_space("r_foot", -0.04, 0.0, 0.0, blend)
	# Relaxed athletic guard arms (bringing out of A-pose)
	_rotate_bone_char_space("l_upperarm", 0.08 + breathe * 0.03, 0.0, -0.18, blend)
	_rotate_bone_char_space("l_forearm", -0.45, 0.0, 0.0, blend)
	_rotate_bone_char_space("r_upperarm", 0.08 + breathe * 0.03, 0.0, 0.18, blend)
	_rotate_bone_char_space("r_forearm", -0.45, 0.0, 0.0, blend)

func _animate_sprint(dt: float, blend: float) -> void:
	var stride_freq: float = clampf(current_run_speed * 0.62, 8.5, 16.0)
	var prev_sin: float = sin(run_cycle)
	run_cycle += dt * stride_freq
	var s: float = sin(run_cycle)
	var c: float = cos(run_cycle)

	# Foot-strike dust puff on each step zero-crossing
	if (prev_sin < 0.0 and s >= 0.0) or (prev_sin > 0.0 and s <= 0.0):
		_spawn_dust_burst(1)

	# Natural vertical bounce & banking into lane switches
	var bounce: float = absf(s) * 0.11 - 0.04
	model_pivot.position.y = lerpf(model_pivot.position.y, bounce, blend)
	var bank_z: float = clampf(-velocity.x * 0.022, -0.26, 0.26)
	model_pivot.rotation.z = lerpf(model_pivot.rotation.z, bank_z, blend)
	model_pivot.rotation.x = lerpf(model_pivot.rotation.x, 0.0, blend)
	model_pivot.rotation.y = lerpf(model_pivot.rotation.y, 0.0, blend)

	if skeleton == null:
		return

	# Torso forward sprint lean & counter-twist
	_rotate_bone_char_space("hip", 0.08, -s * 0.12, s * 0.05, blend)
	_rotate_bone_char_space("waist", 0.11, s * 0.12, 0.0, blend)
	_rotate_bone_char_space("spine1", 0.09, s * 0.10, 0.0, blend)
	_rotate_bone_char_space("spine2", 0.06, s * 0.08, 0.0, blend)
	_rotate_bone_char_space("head", -0.22, -s * 0.08, 0.0, blend)

	# Left & Right Legs (negative X = forward kick, positive X = backward push, calf ONLY bends positive!)
	var l_thigh_x: float = -s * 0.88 - 0.12
	var l_calf_x: float = clampf(0.22 + maxf(0.0, c) * 1.15 + maxf(0.0, -s) * 0.45, 0.12, 1.50)
	var l_foot_x: float = clampf(-l_calf_x * 0.35 + s * 0.25, -0.45, 0.45)

	var r_thigh_x: float = s * 0.88 - 0.12
	var r_calf_x: float = clampf(0.22 + maxf(0.0, -c) * 1.15 + maxf(0.0, s) * 0.45, 0.12, 1.50)
	var r_foot_x: float = clampf(-r_calf_x * 0.35 - s * 0.25, -0.45, 0.45)

	_rotate_bone_char_space("l_thigh", l_thigh_x, 0.0, 0.0, blend)
	_rotate_bone_char_space("l_calf", l_calf_x, 0.0, 0.0, blend)
	_rotate_bone_char_space("l_foot", l_foot_x, 0.0, 0.0, blend)

	_rotate_bone_char_space("r_thigh", r_thigh_x, 0.0, 0.0, blend)
	_rotate_bone_char_space("r_calf", r_calf_x, 0.0, 0.0, blend)
	_rotate_bone_char_space("r_foot", r_foot_x, 0.0, 0.0, blend)

	# Sprinter Arms (opposite phase to legs, elbows bent ~85 deg forward = negative X)
	var l_arm_x: float = s * 0.82 - 0.08
	var r_arm_x: float = -s * 0.82 - 0.08
	var l_elbow_x: float = -1.25 - maxf(0.0, -s) * 0.35
	var r_elbow_x: float = -1.25 - maxf(0.0, s) * 0.35

	_rotate_bone_char_space("l_upperarm", l_arm_x, 0.0, -0.22, blend)
	_rotate_bone_char_space("l_forearm", l_elbow_x, 0.0, 0.0, blend)
	_rotate_bone_char_space("r_upperarm", r_arm_x, 0.0, 0.22, blend)
	_rotate_bone_char_space("r_forearm", r_elbow_x, 0.0, 0.0, blend)

func _animate_jump(_dt: float, blend: float) -> void:
	model_pivot.position.y = lerpf(model_pivot.position.y, 0.05, blend)
	var bank_z: float = clampf(-velocity.x * 0.02, -0.25, 0.25)
	model_pivot.rotation.z = lerpf(model_pivot.rotation.z, bank_z, blend)
	model_pivot.rotation.x = lerpf(model_pivot.rotation.x, 0.08 if velocity.y > 0.0 else -0.08, blend)

	if skeleton == null:
		return
	var rise: float = clampf(velocity.y / JUMP_VELOCITY, -1.0, 1.0)
	_rotate_bone_char_space("hip", 0.10, 0.0, 0.0, blend)
	_rotate_bone_char_space("waist", 0.16, 0.0, 0.0, blend)
	_rotate_bone_char_space("spine1", 0.12, 0.0, 0.0, blend)
	_rotate_bone_char_space("head", -0.20, 0.0, 0.0, blend)

	# Lead leg tucked high, trailing leg swept back dynamically
	_rotate_bone_char_space("l_thigh", -1.18 - rise * 0.15, 0.0, 0.0, blend)
	_rotate_bone_char_space("l_calf", 1.48, 0.0, 0.0, blend)
	_rotate_bone_char_space("l_foot", 0.35, 0.0, 0.0, blend)

	_rotate_bone_char_space("r_thigh", 0.42 - rise * 0.25, 0.0, 0.0, blend)
	_rotate_bone_char_space("r_calf", 0.85, 0.0, 0.0, blend)
	_rotate_bone_char_space("r_foot", 0.30, 0.0, 0.0, blend)

	# Arms raised upward/forward in athletic leap
	_rotate_bone_char_space("l_upperarm", -1.15 - rise * 0.35, 0.0, -0.32, blend)
	_rotate_bone_char_space("l_forearm", -0.95, 0.0, 0.0, blend)
	_rotate_bone_char_space("r_upperarm", -0.85 - rise * 0.35, 0.0, 0.32, blend)
	_rotate_bone_char_space("r_forearm", -1.05, 0.0, 0.0, blend)

func _animate_slide(_dt: float, blend: float) -> void:
	# Drop character cleanly low onto the stone track for an authentic baseball/temple slide
	model_pivot.position.y = lerpf(model_pivot.position.y, -0.58, blend)
	model_pivot.rotation.x = lerpf(model_pivot.rotation.x, 0.0, blend)
	model_pivot.rotation.z = lerpf(model_pivot.rotation.z, clampf(-velocity.x * 0.015, -0.18, 0.18), blend)

	if skeleton == null:
		return
	_rotate_bone_char_space("hip", -0.78, 0.18, 0.0, blend)
	_rotate_bone_char_space("waist", -0.18, 0.0, 0.0, blend)
	_rotate_bone_char_space("spine1", -0.10, 0.0, 0.0, blend)
	_rotate_bone_char_space("head", 0.55, 0.0, 0.0, blend)

	# Front leg extended straight forward, back knee tucked under
	_rotate_bone_char_space("l_thigh", -0.55, 0.0, 0.0, blend)
	_rotate_bone_char_space("l_calf", 0.12, 0.0, 0.0, blend)
	_rotate_bone_char_space("r_thigh", 0.15, 0.0, 0.0, blend)
	_rotate_bone_char_space("r_calf", 1.65, 0.0, 0.0, blend)

	# Arms swept out for slide balance
	_rotate_bone_char_space("l_upperarm", -0.55, 0.0, -0.55, blend)
	_rotate_bone_char_space("l_forearm", -0.65, 0.0, 0.0, blend)
	_rotate_bone_char_space("r_upperarm", 0.45, 0.0, 0.45, blend)
	_rotate_bone_char_space("r_forearm", -0.75, 0.0, 0.0, blend)

func _animate_crash(dt: float) -> void:
	var t: float = clampf(crash_timer * 3.8, 0.0, 1.0)
	var blend: float = clampf(dt * 14.0, 0.0, 1.0)
	model_pivot.position.y = lerpf(model_pivot.position.y, -0.62 * t, blend)
	model_pivot.rotation.x = lerpf(model_pivot.rotation.x, 1.25 * t, blend)
	if skeleton == null:
		return
	_rotate_bone_char_space("waist", -0.35 * t, 0.0, 0.0, blend)
	_rotate_bone_char_space("l_thigh", -0.45 * t, 0.0, -0.25 * t, blend)
	_rotate_bone_char_space("r_thigh", -0.25 * t, 0.0, 0.25 * t, blend)
	_rotate_bone_char_space("l_upperarm", -1.4 * t, 0.0, -0.65 * t, blend)
	_rotate_bone_char_space("r_upperarm", -1.2 * t, 0.0, 0.65 * t, blend)

func _spawn_dust_burst(count: int) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	for i: int in range(count):
		var puff := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = randf_range(0.08, 0.16)
		sphere.height = sphere.radius * 2.0
		puff.mesh = sphere
		puff.material_override = _dust_mat
		puff.position = Vector3(
			position.x + randf_range(-0.35, 0.35),
			maxf(0.08, position.y + 0.08),
			position.z + randf_range(-0.2, 0.35)
		)
		parent_node.add_child(puff)
		_dust_nodes.append({
			"node": puff,
			"vel": Vector3(randf_range(-1.4, 1.4), randf_range(0.8, 2.4), randf_range(2.5, 6.0)),
			"life": 0.42
		})

func _update_dust(dt: float) -> void:
	var keep: Array[Dictionary] = []
	for d: Dictionary in _dust_nodes:
		var n: MeshInstance3D = d["node"]
		if not is_instance_valid(n):
			continue
		var life: float = float(d["life"]) - dt
		if life <= 0.0:
			n.queue_free()
			continue
		var vel: Vector3 = d["vel"]
		n.position += vel * dt
		var s: float = maxf(0.05, life / 0.42)
		n.scale = Vector3(s, s, s)
		d["life"] = life
		keep.append(d)
	_dust_nodes = keep
