extends Node3D

# WildFox / Werewolf Chaser behind the Hero (classic Temple Run 2 predator!)
# Runs aggressively right behind the player at run start, then retreats & hides to save GPU.
# Instantly surges back behind the player on any mistake / shield break / revive!

const SEARCH_FOLDERS: Array[String] = [
	"res://",
	"res://processed/models",
	"res://Asset",
	"res://incoming/models"
]

enum ChaseState {
	HIDDEN,
	CHASING,
	RETREATING,
	CAUGHT
}

var state: ChaseState = ChaseState.HIDDEN
var _chase_timer: float = 0.0
var _run_cycle: float = 0.0
var _target_z: float = 14.0
var _pivot: Node3D
var _skeleton: Skeleton3D
var _anim_player: AnimationPlayer
var _using_baked_anim: bool = false
var _bones: Dictionary = {}
var _rest_rot: Dictionary = {}
var _global_rest_inv: Dictionary = {}

func _ready() -> void:
	_pivot = Node3D.new()
	add_child(_pivot)
	visible = false
	position = Vector3(0.0, 0.0, 14.0)
	call_deferred("_load_chaser_model")

func _find_chaser_path() -> String:
	var exact_candidates: Array[String] = [
		"res://wildfox.glb",
		"res://wild_fox.glb",
		"res://Werewolf mode Emil Toranescu - Curse Of Strahd D&D 3d model_Clone1.glb",
		"res://processed/models/werewolf.glb"
	]
	for p: String in exact_candidates:
		if ResourceLoader.exists(p):
			return p
	for kw: String in ["wildfox", "wild_fox", "fox", "werewolf", "wolf"]:
		for folder: String in SEARCH_FOLDERS:
			var dir: DirAccess = DirAccess.open(folder)
			if dir == null:
				continue
			dir.list_dir_begin()
			var fname: String = dir.get_next()
			while fname != "":
				if not dir.current_is_dir():
					var low: String = fname.to_lower()
					if (low.ends_with(".glb") or low.ends_with(".gltf")) and low.contains(kw):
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

func _load_chaser_model() -> void:
	var path: String = _find_chaser_path()
	if path != "" and ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is PackedScene:
			var inst: Node = (res as PackedScene).instantiate()
			if inst is Node3D:
				var root3d: Node3D = inst as Node3D
				var meshes: Array[MeshInstance3D] = []
				_collect_meshes(root3d, meshes)
				if not meshes.is_empty():
					var combined := AABB()
					var first: bool = true
					for m: MeshInstance3D in meshes:
						m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						m.visibility_range_end = 42.0
						var xf: Transform3D = m.transform
						var p: Node = m.get_parent()
						while p != null and p != root3d:
							if p is Node3D:
								xf = (p as Node3D).transform * xf
							p = p.get_parent()
						var wa: AABB = xf * m.get_aabb()
						if first:
							combined = wa
							first = false
						else:
							combined = combined.merge(wa)
					var s: float = clampf(1.92 / maxf(combined.size.y, 0.01), 0.005, 500.0)
					root3d.scale = Vector3(s, s, s)
					var c: Vector3 = combined.get_center()
					root3d.position = Vector3(-c.x * s, -combined.position.y * s, -c.z * s)
					root3d.rotation_degrees.y = 180.0
					_pivot.add_child(root3d)
					_skeleton = _find_skeleton(root3d)
					if _skeleton != null:
						_cache_bones(_skeleton)
					_anim_player = _find_animation_player(root3d)
					if _anim_player != null and not _anim_player.get_animation_list().is_empty():
						var anim_name: String = _anim_player.get_animation_list()[0]
						var anim: Animation = _anim_player.get_animation(anim_name)
						if anim != null:
							anim.loop_mode = Animation.LOOP_LINEAR
						_anim_player.play(anim_name)
						_using_baked_anim = true
					return
				else:
					root3d.queue_free()

	# Clean sculpted beast fallback if no wolf/fox model is present
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.42
	body_mesh.height = 1.10
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.58, 0.22, 0.08)
	mat.roughness = 0.72
	var mi := MeshInstance3D.new()
	mi.mesh = body_mesh
	mi.material_override = mat
	mi.position = Vector3(0.0, 0.92, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pivot.add_child(mi)

func _cache_bones(skel: Skeleton3D) -> void:
	_bones.clear()
	_rest_rot.clear()
	_global_rest_inv.clear()
	var count: int = skel.get_bone_count()
	for i: int in range(count):
		var low: String = skel.get_bone_name(i).to_lower()
		var key: String = ""
		if (low.contains("left") or low.begins_with("l_") or low.ends_with("_l") or low.ends_with(".l")):
			if low.contains("thigh") or low.contains("upleg") or low.contains("upperleg"):
				key = "l_thigh"
			elif low.contains("calf") or low.contains("shin") or (low.contains("leg") and not low.contains("up")):
				key = "l_calf"
			elif low.contains("upperarm") or low.contains("upper_arm") or (low.contains("arm") and not low.contains("fore")):
				key = "l_arm"
		elif (low.contains("right") or low.begins_with("r_") or low.ends_with("_r") or low.ends_with(".r")):
			if low.contains("thigh") or low.contains("upleg") or low.contains("upperleg"):
				key = "r_thigh"
			elif low.contains("calf") or low.contains("shin") or (low.contains("leg") and not low.contains("up")):
				key = "r_calf"
			elif low.contains("upperarm") or low.contains("upper_arm") or (low.contains("arm") and not low.contains("fore")):
				key = "r_arm"
		elif low.contains("spine") and not _bones.has("spine"):
			key = "spine"
		if key != "" and not _bones.has(key):
			_bones[key] = i
			var rest_xf: Transform3D = skel.get_bone_rest(i)
			_rest_rot[key] = rest_xf.basis.orthonormalized().get_rotation_quaternion()
			_global_rest_inv[key] = skel.get_bone_global_rest(i).basis.orthonormalized().inverse()

func _rot_bone(key: String, pitch_x: float, roll_z: float = 0.0) -> void:
	if _skeleton == null or not _bones.has(key):
		return
	var idx: int = int(_bones[key])
	var rest_q: Quaternion = _rest_rot[key]
	var inv_b: Basis = _global_rest_inv[key]
	var q_d := Quaternion.IDENTITY
	if absf(pitch_x) > 0.001:
		q_d = q_d * Quaternion((inv_b * Vector3(1.0, 0.0, 0.0)).normalized(), pitch_x)
	if absf(roll_z) > 0.001:
		q_d = q_d * Quaternion((inv_b * Vector3(0.0, 0.0, 1.0)).normalized(), roll_z)
	_skeleton.set_bone_pose_rotation(idx, (rest_q * q_d).normalized())

func hide_chaser() -> void:
	state = ChaseState.HIDDEN
	_chase_timer = 0.0
	position = Vector3(0.0, 0.0, 14.0)
	visible = false

func start_chase(duration: float = 5.2) -> void:
	state = ChaseState.CHASING
	_chase_timer = duration
	_target_z = 2.65
	position = Vector3(0.0, 0.0, 5.2)
	visible = true

func surge_back(duration: float = 6.0) -> void:
	state = ChaseState.CHASING
	_chase_timer = duration
	_target_z = 2.15
	if not visible:
		position.z = 8.5
		visible = true

func catch_player(player_x: float) -> void:
	state = ChaseState.CAUGHT
	_target_z = 1.25
	if not visible:
		position = Vector3(player_x, 0.0, 5.5)
		visible = true

func update_chaser(dt: float, player_pos: Vector3, run_speed: float) -> void:
	if state == ChaseState.HIDDEN:
		return

	var follow_t: float = 1.0 - exp(-8.5 * dt)
	position.x = lerpf(position.x, player_pos.x, follow_t)

	match state:
		ChaseState.CHASING:
			_chase_timer -= dt
			position.z = lerpf(position.z, _target_z, 1.0 - exp(-3.2 * dt))
			if _chase_timer <= 0.0:
				state = ChaseState.RETREATING
				_target_z = 13.5
		ChaseState.RETREATING:
			position.z = lerpf(position.z, _target_z, 1.0 - exp(-1.8 * dt))
			if position.z >= 11.5:
				hide_chaser()
				return
		ChaseState.CAUGHT:
			position.z = lerpf(position.z, 1.35, 1.0 - exp(-6.0 * dt))

	# Predatory sprint animation
	var freq: float = clampf(run_speed * 0.72, 9.0, 16.0)
	_run_cycle += dt * freq
	var s: float = sin(_run_cycle)
	var c: float = cos(_run_cycle)
	_pivot.position.y = absf(s) * 0.16
	_pivot.rotation.x = 0.14 if state != ChaseState.CAUGHT else 0.04
	_pivot.rotation.z = clampf((player_pos.x - position.x) * 0.12, -0.25, 0.25)

	if _skeleton != null and not _using_baked_anim:
		_rot_bone("spine", 0.24 + s * 0.06)
		_rot_bone("l_thigh", -s * 0.92)
		_rot_bone("l_calf", clampf(0.25 + maxf(0.0, c) * 1.0, 0.12, 1.35))
		_rot_bone("r_thigh", s * 0.92)
		_rot_bone("r_calf", clampf(0.25 + maxf(0.0, -c) * 1.0, 0.12, 1.35))
		_rot_bone("l_arm", s * 0.88 - 0.18, -0.22)
		_rot_bone("r_arm", -s * 0.88 - 0.18, 0.22)
