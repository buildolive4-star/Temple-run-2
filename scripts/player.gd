extends CharacterBody3D

signal model_loaded(character_id: String, display_name: String, model_path: String)
signal animations_changed(anims: Array[Dictionary], active_anim: String)
signal active_animation_changed(anim_name: String)

const SEARCH_FOLDERS: Array[String] = [
	"res://",
	"res://assets/characters",
	"res://processed/models",
	"res://Asset",
	"res://incoming/models"
]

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
	"foliage",
	"bamboo",
	"bambusa",
	"crystal",
	"deities",
	"hindu",
	"mandir",
	"sakura",
	"樱花",
	"fire",
	"coin",
	"tori",
	"torii",
	"japanese",
	"twisted",
	"shild",
	"shield",
	"magnet",
	"goblin",
	"wildfox",
	"fox",
	"werewolf",
	"wolf",
	"caps"
]

const LANE_WIDTH: float = 2.7
const JUMP_VELOCITY: float = 16.0
const GRAVITY: float = 48.0
const FAST_FALL_SPEED: float = -34.0
const SLIDE_DURATION: float = 0.64
const COYOTE_TIME: float = 0.14
const INPUT_BUFFER_TIME: float = 0.18

var current_lane: int = 0
var is_sliding: bool = false
var is_crashed: bool = false
var is_running_active: bool = false
var showcase_mode: bool = true
var current_run_speed: float = 25.5

var slide_timer: float = 0.0
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var crash_timer: float = 0.0
var run_cycle: float = 0.0
var showcase_yaw: float = 0.0
var _idle_frame: int = 0

var selected_character_id: String = "hero_boy"
var loaded_model_path: String = "Loading..."
var character_catalog: Array[Dictionary] = []

var collider: CollisionShape3D
var capsule_shape: CapsuleShape3D
var model_pivot: Node3D
var blob_shadow: MeshInstance3D
var active_model_root: Node3D
var fallback_mesh: MeshInstance3D
var skeleton: Skeleton3D
var anim_player: AnimationPlayer
var _using_baked_anim: bool = false
var _available_anims: Array[Dictionary] = []
var current_showcase_anim: String = "run"
var _active_play_state: String = ""

# Cached skeleton bone indices & rest transforms for real-time procedural skeletal animation
var _bones: Dictionary = {}
var _rest_rot: Dictionary = {}
var _rest_pos: Dictionary = {}
var _global_rest_inv: Dictionary = {}
# Auto-calibrated character anatomical frame & arm rest drop (seamlessly converts 0-deg T-Pose rigs into natural A-Pose)
var _char_x: Vector3 = Vector3(1.0, 0.0, 0.0)
var _char_y: Vector3 = Vector3(0.0, 1.0, 0.0)
var _char_z: Vector3 = Vector3(0.0, 0.0, 1.0)
var _l_shoulder_drop_z: float = 0.0
var _r_shoulder_drop_z: float = 0.0
var _l_upperarm_drop_z: float = 0.0
var _r_upperarm_drop_z: float = 0.0
var _l_elbow_axis: Vector3 = Vector3(-1.0, 0.0, 0.0)
var _r_elbow_axis: Vector3 = Vector3(-1.0, 0.0, 0.0)

# Footstep & landing dust puffs (lightweight shared sphere mesh)
var _dust_nodes: Array[Dictionary] = []
var _dust_mat: StandardMaterial3D
var _dust_mesh: SphereMesh
var _was_on_floor: bool = true

# Powerup body energy effects (Shield, Magnet, Turbo Boost, 2X Multiplier) & Golden Showcase Pedestal
var _shield_aura: Node3D
var _shield_ring_a: MeshInstance3D
var _shield_ring_b: MeshInstance3D
var _shield_ring_c: MeshInstance3D
var _magnet_aura: Node3D
var _magnet_ring: MeshInstance3D
var _magnet_orb_a: MeshInstance3D
var _magnet_orb_b: MeshInstance3D
var _boost_aura: Node3D
var _boost_ring_a: MeshInstance3D
var _boost_ring_b: MeshInstance3D
var _boost_ring_c: MeshInstance3D
var _mult_aura: Node3D
var _mult_ring_base: MeshInstance3D
var _revive_aura: Node3D
var _revive_ring_a: MeshInstance3D
var _revive_ring_b: MeshInstance3D
var _showcase_pedestal: Node3D
var _pedestal_ring: MeshInstance3D
var _shield_visual_on: bool = false
var _magnet_visual_on: bool = false
var _boost_visual_on: bool = false
var _mult_visual_on: bool = false
var _revive_visual_on: bool = false
var _aura_time: float = 0.0
var _shield_burst_timer: float = 0.0
var _revive_burst_timer: float = 0.0

var _touch_start: Vector2 = Vector2.ZERO
var _touch_active: bool = false

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(45.0)

	capsule_shape = CapsuleShape3D.new()
	capsule_shape.radius = 0.34
	capsule_shape.height = 1.72
	collider = CollisionShape3D.new()
	collider.shape = capsule_shape
	collider.position = Vector3(0.0, 0.86, 0.0)
	add_child(collider)

	model_pivot = Node3D.new()
	add_child(model_pivot)

	_build_ground_blob_shadow()
	_build_powerup_auras_and_pedestal()

	_dust_mat = StandardMaterial3D.new()
	_dust_mat.albedo_color = Color(0.84, 0.75, 0.58)
	_dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_dust_mesh = SphereMesh.new()
	_dust_mesh.radius = 0.085
	_dust_mesh.height = 0.17
	_dust_mesh.radial_segments = 6
	_dust_mesh.rings = 3

	_discover_characters()
	_build_fallback_explorer()

func _is_environment_model(file_name_lower: String) -> bool:
	for kw: String in ENV_MODEL_KEYWORDS:
		if file_name_lower.contains(kw):
			return true
	return false

func _find_model_by_keywords(exact_paths: Array[String], keywords: Array[String]) -> String:
	for p: String in exact_paths:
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
				if (low.ends_with(".glb") or low.ends_with(".gltf")) and not _is_environment_model(low):
					for kw: String in keywords:
						if low.contains(kw):
							var full: String = (folder + fname) if folder.ends_with("/") else (folder + "/" + fname)
							if ResourceLoader.exists(full):
								dir.list_dir_end()
								return full
			fname = dir.get_next()
		dir.list_dir_end()
	return ""

func _discover_characters() -> void:
	character_catalog.clear()

	# 1. PRIMARY MAIN HERO: Hero Boy (11 baked animations: run, jump, dance_01..06, press-up, lift_heavy, cry)
	var hero_boy_path: String = _find_model_by_keywords(
		[
			"res://assets/characters/hero_boy.glb",
			"res://hero_boy.glb"
		],
		["hero_boy", "8cdc2909"]
	)

	# 2. Soldier
	var soldier_path: String = _find_model_by_keywords(
		[
			"res://soldier character 3d model_Clone1 (1).glb",
			"res://processed/models/soldier_character.glb",
			"res://Asset/soldier character 3d model_Clone1 (1).glb"
		],
		["soldier"]
	)

	# 3. Fantasy Warrior
	var fantasy_path: String = _find_model_by_keywords(
		[
			"res://fantasy character 3d model_Clone1.glb",
			"res://processed/models/fantasy_character.glb",
			"res://Asset/fantasy character 3d model_Clone1.glb"
		],
		["fantasy character", "fantasy_character", "fantasy"]
	)

	# 4. Explorer
	var explorer_path: String = _find_model_by_keywords(
		[
			"res://male explorer 3d model.glb",
			"res://processed/models/male_explorer.glb",
			"res://Asset/male explorer 3d model.glb"
		],
		["explorer", "male modell", "male_modell"]
	)

	character_catalog.append({
		"id": "hero_boy",
		"name": "Hero Boy",
		"title": "Main Stunt Runner",
		"path": hero_boy_path,
		"available": hero_boy_path != "",
		"height": 1.88,
		"accent": Color(1.0, 0.36, 0.24)
	})

	character_catalog.append({
		"id": "soldier",
		"name": "Soldier",
		"title": "Commando Hero",
		"path": soldier_path,
		"available": soldier_path != "",
		"height": 1.90,
		"accent": Color(0.28, 0.90, 0.46)
	})

	character_catalog.append({
		"id": "fantasy_warrior",
		"name": "Fantasy Hero",
		"title": "Mythic Warrior",
		"path": fantasy_path,
		"available": fantasy_path != "",
		"height": 1.90,
		"accent": Color(0.96, 0.46, 1.0)
	})

	character_catalog.append({
		"id": "explorer",
		"name": "Explorer",
		"title": "Temple Adventurer",
		"path": explorer_path,
		"available": explorer_path != "",
		"height": 1.85,
		"accent": Color(0.18, 0.84, 0.94)
	})

func get_character_catalog() -> Array[Dictionary]:
	return character_catalog

func _get_character_entry(char_id: String) -> Dictionary:
	for entry: Dictionary in character_catalog:
		if String(entry["id"]) == char_id:
			return entry
	if not character_catalog.is_empty():
		return character_catalog[0]
	return {
		"id": "hero_boy",
		"name": "Hero Boy",
		"title": "Main Stunt Runner",
		"path": "",
		"available": false,
		"height": 1.88,
		"accent": Color(1.0, 0.36, 0.24)
	}

func select_character(char_id: String) -> void:
	var entry: Dictionary = _get_character_entry(char_id)
	# If requested character file isn't bundled, fall back cleanly to first available character
	if not bool(entry["available"]):
		for alt: Dictionary in character_catalog:
			if bool(alt["available"]):
				entry = alt
				break
	selected_character_id = String(entry["id"])
	call_deferred("_load_character_entry", entry)

func _load_character_entry(entry: Dictionary) -> void:
	# Free previous character so ONLY ONE character's meshes & textures stay in VRAM
	if is_instance_valid(active_model_root):
		active_model_root.queue_free()
		active_model_root = null
	skeleton = null
	anim_player = null
	_using_baked_anim = false
	_available_anims.clear()
	_active_play_state = ""
	current_showcase_anim = "run"
	_bones.clear()
	_rest_rot.clear()
	_rest_pos.clear()
	_global_rest_inv.clear()
	_char_x = Vector3(1.0, 0.0, 0.0)
	_char_y = Vector3(0.0, 1.0, 0.0)
	_char_z = Vector3(0.0, 0.0, 1.0)
	_l_shoulder_drop_z = 0.0
	_r_shoulder_drop_z = 0.0
	_l_upperarm_drop_z = 0.0
	_r_upperarm_drop_z = 0.0
	_l_elbow_axis = Vector3(-1.0, 0.0, 0.0)
	_r_elbow_axis = Vector3(-1.0, 0.0, 0.0)

	var path: String = String(entry["path"])
	var display_name: String = String(entry["name"])
	var target_h: float = float(entry["height"])

	if path != "" and ResourceLoader.exists(path):
		var packed: Resource = load(path)
		if packed is PackedScene:
			var instance: Node = (packed as PackedScene).instantiate()
			if instance is Node3D:
				var root3d: Node3D = instance as Node3D
				var meshes: Array[MeshInstance3D] = []
				_collect_meshes(root3d, meshes)
				if not meshes.is_empty():
					if is_instance_valid(fallback_mesh):
						fallback_mesh.visible = false
					model_pivot.add_child(root3d)
					active_model_root = root3d
					_normalize_model_transform(root3d, meshes, target_h)
					skeleton = _find_skeleton(root3d)
					if skeleton != null:
						_cache_humanoid_rig(skeleton)
					anim_player = _find_animation_player(root3d)
					if anim_player != null and not anim_player.get_animation_list().is_empty():
						_rebuild_available_animations()
						_using_baked_anim = _play_best_run_animation()
					if anim_player != null and not _using_baked_anim:
						anim_player.stop()
					if skeleton != null and not _using_baked_anim:
						_apply_idle_bones(0.0, 0.0, 1.0)
					loaded_model_path = path
					model_loaded.emit(selected_character_id, display_name, path)
					animations_changed.emit(_available_anims, current_showcase_anim)
					print("[TempleRun2] Loaded Character [", display_name, "]: ", path, " | Bones mapped: ", _bones.size(), " | Anims: ", _available_anims.size())
					return
				else:
					root3d.queue_free()

	if is_instance_valid(fallback_mesh):
		fallback_mesh.visible = true
	loaded_model_path = "Fallback " + display_name
	model_loaded.emit(selected_character_id, display_name, loaded_model_path)
	animations_changed.emit(_available_anims, current_showcase_anim)

func _normalize_model_transform(root: Node3D, meshes: Array[MeshInstance3D], target_height: float) -> void:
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
	var s: float = clampf(target_height / height, 0.001, 1000.0)
	root.scale = Vector3(s, s, s)
	var center: Vector3 = combined.get_center()
	root.position = Vector3(
		-center.x * s,
		-combined.position.y * s,
		-center.z * s
	)
	# Rest pose faces +Z -> rotate 180 deg so forward running faces -Z down the temple track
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

func _format_anim_label(anim_name: String) -> String:
	var low: String = anim_name.to_lower()
	match low:
		"run": return "▶ RUN"
		"jump": return "↑ JUMP"
		"press-up", "press_up": return "⚡ PRESS-UP"
		"lift_heavy": return "♦ LIFT"
		"cry": return "♥ CRY"
		"dance_01": return "★ DANCE 1"
		"dance_02": return "★ DANCE 2"
		"dance_03": return "★ DANCE 3"
		"dance_04": return "★ DANCE 4"
		"dance_05": return "★ DANCE 5"
		"dance_06": return "★ DANCE 6"
		_: return anim_name.replace("_", " ").to_upper()

func _rebuild_available_animations() -> void:
	_available_anims.clear()
	if anim_player == null:
		return
	var list: PackedStringArray = anim_player.get_animation_list()
	if list.is_empty():
		return
	var preferred_order: Array[String] = [
		"run", "jump", "dance_01", "dance_02", "dance_03",
		"dance_04", "dance_05", "dance_06", "press-up", "lift_heavy", "cry"
	]
	var added: Dictionary = {}
	for pname: String in preferred_order:
		for raw_name: String in list:
			if raw_name.to_lower() == pname and not added.has(raw_name):
				added[raw_name] = true
				_available_anims.append({"id": raw_name, "label": _format_anim_label(raw_name)})
	for raw_name: String in list:
		if raw_name.to_lower() == "reset" or raw_name.to_lower().contains("t-pose") or raw_name.to_lower().contains("tpose"):
			continue
		if not added.has(raw_name):
			added[raw_name] = true
			_available_anims.append({"id": raw_name, "label": _format_anim_label(raw_name)})

func get_available_animations() -> Array[Dictionary]:
	return _available_anims

func get_current_showcase_animation() -> String:
	return current_showcase_anim

func play_showcase_animation(anim_name: String) -> void:
	if anim_player == null or not _using_baked_anim:
		return
	if _active_play_state == "showcase:" + anim_name and anim_player.is_playing() and anim_player.current_animation == anim_name:
		return
	if anim_player.has_animation(anim_name):
		var anim: Animation = anim_player.get_animation(anim_name)
		if anim != null:
			anim.loop_mode = Animation.LOOP_LINEAR
		anim_player.speed_scale = 1.0
		anim_player.play(anim_name, 0.06)
		current_showcase_anim = anim_name
		_active_play_state = "showcase:" + anim_name
		active_animation_changed.emit(current_showcase_anim)

func _play_best_run_animation() -> bool:
	if anim_player == null:
		return false
	var list: PackedStringArray = anim_player.get_animation_list()
	if list.is_empty():
		return false
	for anim_name: String in list:
		var low: String = anim_name.to_lower()
		if low == "run" or low.contains("run") or low.contains("sprint") or low.contains("walk"):
			var anim: Animation = anim_player.get_animation(anim_name)
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR
			anim_player.speed_scale = 1.0
			anim_player.play(anim_name)
			current_showcase_anim = anim_name
			_active_play_state = "run"
			return true
	return false

func _play_baked_state(state_key: String, candidates: Array[String], loop: bool, speed: float = 1.0, blend_sec: float = 0.14, seek_pos: float = -1.0) -> bool:
	if anim_player == null or not _using_baked_anim:
		return false
	anim_player.speed_scale = speed
	if _active_play_state == state_key:
		return true
	var list: PackedStringArray = anim_player.get_animation_list()
	var chosen: String = ""
	for cand: String in candidates:
		for raw: String in list:
			if raw.to_lower() == cand:
				chosen = raw
				break
		if chosen != "":
			break
	if chosen == "":
		for cand: String in candidates:
			for raw: String in list:
				if raw.to_lower().contains(cand):
					chosen = raw
					break
			if chosen != "":
				break
	if chosen == "":
		return false
	var anim: Animation = anim_player.get_animation(chosen)
	if anim != null:
		anim.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	anim_player.play(chosen, blend_sec)
	if seek_pos >= 0.0:
		anim_player.seek(seek_pos, true)
	_active_play_state = state_key
	return true

func _cache_humanoid_rig(skel: Skeleton3D) -> void:
	_bones.clear()
	_rest_rot.clear()
	_rest_pos.clear()
	_global_rest_inv.clear()

	var exact_lookup: Dictionary = {
		"hip": ["Hip", "Hips", "Pelvis", "mixamorig:Hips", "mixamorig_Hips", "pelvis", "hips"],
		"waist": ["Waist", "Spine", "mixamorig:Spine", "mixamorig_Spine", "spine", "spine_01"],
		"spine1": ["Spine01", "Spine1", "mixamorig:Spine1", "mixamorig_Spine1", "spine_02", "spine.001"],
		"spine2": ["Spine02", "Spine2", "Chest", "mixamorig:Spine2", "mixamorig_Spine2", "chest", "spine.002"],
		"head": ["Head", "NeckTwist01", "mixamorig:Head", "mixamorig_Head", "head"],
		"l_thigh": ["L_Thigh", "LeftUpLeg", "thigh_l", "Thigh_L", "thigh.L", "mixamorig:LeftUpLeg", "mixamorig_LeftUpLeg", "upperleg_l"],
		"l_calf": ["L_Calf", "LeftLeg", "calf_l", "Calf_L", "shin_l", "shin.L", "lowerleg_l", "mixamorig:LeftLeg", "mixamorig_LeftLeg"],
		"l_foot": ["L_Foot", "LeftFoot", "foot_l", "Foot_L", "foot.L", "mixamorig:LeftFoot", "mixamorig_LeftFoot"],
		"r_thigh": ["R_Thigh", "RightUpLeg", "thigh_r", "Thigh_R", "thigh.R", "mixamorig:RightUpLeg", "mixamorig_RightUpLeg", "upperleg_r"],
		"r_calf": ["R_Calf", "RightLeg", "calf_r", "Calf_R", "shin_r", "shin.R", "lowerleg_r", "mixamorig:RightLeg", "mixamorig_RightLeg"],
		"r_foot": ["R_Foot", "RightFoot", "foot_r", "Foot_R", "foot.R", "mixamorig:RightFoot", "mixamorig_RightFoot"],
		"l_shoulder": ["L_Clavicle", "LeftShoulder", "clavicle_l", "shoulder_l", "mixamorig:LeftShoulder", "mixamorig_LeftShoulder"],
		"l_upperarm": ["L_Upperarm", "LeftArm", "upperarm_l", "upper_arm.L", "UpperArm_L", "arm_l", "mixamorig:LeftArm", "mixamorig_LeftArm"],
		"l_forearm": ["L_Forearm", "LeftForeArm", "forearm_l", "forearm.L", "ForeArm_L", "lowerarm_l", "mixamorig:LeftForeArm", "mixamorig_LeftForeArm"],
		"l_hand": ["L_Hand", "LeftHand", "hand_l", "Hand_L", "hand.L", "mixamorig:LeftHand", "mixamorig_LeftHand"],
		"r_shoulder": ["R_Clavicle", "RightShoulder", "clavicle_r", "shoulder_r", "mixamorig:RightShoulder", "mixamorig_RightShoulder"],
		"r_upperarm": ["R_Upperarm", "RightArm", "upperarm_r", "upper_arm.R", "UpperArm_R", "arm_r", "mixamorig:RightArm", "mixamorig_RightArm"],
		"r_forearm": ["R_Forearm", "RightForeArm", "forearm_r", "forearm.R", "ForeArm_R", "lowerarm_r", "mixamorig:RightForeArm", "mixamorig_RightForeArm"],
		"r_hand": ["R_Hand", "RightHand", "hand_r", "Hand_R", "hand.R", "mixamorig:RightHand", "mixamorig_RightHand"]
	}

	var count: int = skel.get_bone_count()
	for key: String in exact_lookup.keys():
		var aliases: Array = exact_lookup[key]
		var found_idx: int = -1
		for alias: String in aliases:
			var direct: int = skel.find_bone(alias)
			if direct != -1:
				found_idx = direct
				break
		if found_idx == -1:
			for i: int in range(count):
				var bname: String = skel.get_bone_name(i).to_lower().replace(":", "_")
				for alias: String in aliases:
					var alow: String = alias.to_lower().replace(":", "_")
					if bname == alow or bname.ends_with(alow):
						found_idx = i
						break
				if found_idx != -1:
					break
		# Smart fuzzy substring fallback for varied character rigs (Soldier, Fantasy Hero, Explorer, etc.)
		if found_idx == -1:
			found_idx = _fuzzy_find_bone(skel, count, key)
		if found_idx != -1:
			_bones[key] = found_idx
			var rest_xf: Transform3D = skel.get_bone_rest(found_idx)
			_rest_rot[key] = rest_xf.basis.orthonormalized().get_rotation_quaternion()
			_rest_pos[key] = rest_xf.origin
			_global_rest_inv[key] = skel.get_bone_global_rest(found_idx).basis.orthonormalized().inverse()

	_calibrate_arm_rest_geometry(skel)

func _calibrate_arm_rest_geometry(skel: Skeleton3D) -> void:
	# 1. Auto-detect character's true anatomical frame (+X=Left, +Y=Up, +Z=Forward) directly from skeleton rest pose
	#    so even if Blender/glTF exports a rotated Armature, every limb & elbow rotation stays 100% accurate!
	_char_x = Vector3(1.0, 0.0, 0.0)
	_char_y = Vector3(0.0, 1.0, 0.0)
	_char_z = Vector3(0.0, 0.0, 1.0)
	if _bones.has("hip") and _bones.has("head") and _bones.has("l_upperarm") and _bones.has("r_upperarm"):
		var hip_p: Vector3 = skel.get_bone_global_rest(int(_bones["hip"])).origin
		var head_p: Vector3 = skel.get_bone_global_rest(int(_bones["head"])).origin
		var lu_p: Vector3 = skel.get_bone_global_rest(int(_bones["l_upperarm"])).origin
		var ru_p: Vector3 = skel.get_bone_global_rest(int(_bones["r_upperarm"])).origin
		var up_v: Vector3 = head_p - hip_p
		var left_v: Vector3 = lu_p - ru_p
		if up_v.length_squared() > 0.000001 and left_v.length_squared() > 0.000001:
			var cy: Vector3 = up_v.normalized()
			var cz_raw: Vector3 = left_v.normalized().cross(cy)
			if cz_raw.length_squared() > 0.01:
				var cz: Vector3 = cz_raw.normalized()
				var cx: Vector3 = cy.cross(cz).normalized()
				_char_x = cx
				_char_y = cy
				_char_z = cz

	# 2. Automatically lower 0-deg T-Pose rigs (like Mixamo Fantasy Hero) into natural -64 deg A-Pose
	#    AND compute exact anatomical forward-bending (+char_z) elbow hinge axes for BOTH T-Pose and A-Pose rigs!
	_l_shoulder_drop_z = 0.0
	_r_shoulder_drop_z = 0.0
	_l_upperarm_drop_z = 0.0
	_r_upperarm_drop_z = 0.0
	_l_elbow_axis = -_char_x
	_r_elbow_axis = -_char_x

	var target_arm_angle: float = -1.12 # ~64 deg below horizontal (sleek natural A-Pose)

	if _bones.has("l_upperarm") and _bones.has("l_forearm"):
		var lu_pos: Vector3 = skel.get_bone_global_rest(int(_bones["l_upperarm"])).origin
		var lf_pos: Vector3 = skel.get_bone_global_rest(int(_bones["l_forearm"])).origin
		var l_u_vec: Vector3 = lf_pos - lu_pos
		if l_u_vec.length_squared() > 0.0000001:
			var l_u_dir: Vector3 = l_u_vec.normalized()
			var l_ang: float = atan2(l_u_dir.dot(_char_y), maxf(0.01, l_u_dir.dot(_char_x)))
			var l_drop: float = clampf(target_arm_angle - l_ang, -1.38, 0.35)
			if _bones.has("l_shoulder") and absf(l_drop) > 0.20:
				_l_shoulder_drop_z = l_drop * 0.16
				_l_upperarm_drop_z = l_drop * 0.84
			else:
				_l_upperarm_drop_z = l_drop
			var l_f_dir: Vector3 = l_u_dir
			if _bones.has("l_hand"):
				var lh_pos: Vector3 = skel.get_bone_global_rest(int(_bones["l_hand"])).origin
				if (lh_pos - lf_pos).length_squared() > 0.0000001:
					l_f_dir = (lh_pos - lf_pos).normalized()
			var lf_xy: Vector3 = _char_x * l_f_dir.dot(_char_x) + _char_y * l_f_dir.dot(_char_y)
			if lf_xy.length() > 0.001:
				_l_elbow_axis = lf_xy.normalized().cross(_char_z).normalized()

	if _bones.has("r_upperarm") and _bones.has("r_forearm"):
		var ru_pos: Vector3 = skel.get_bone_global_rest(int(_bones["r_upperarm"])).origin
		var rf_pos: Vector3 = skel.get_bone_global_rest(int(_bones["r_forearm"])).origin
		var r_u_vec: Vector3 = rf_pos - ru_pos
		if r_u_vec.length_squared() > 0.0000001:
			var r_u_dir: Vector3 = r_u_vec.normalized()
			var r_ang: float = atan2(r_u_dir.dot(_char_y), maxf(0.01, -r_u_dir.dot(_char_x)))
			var r_drop: float = clampf(-(target_arm_angle - r_ang), -0.35, 1.38)
			if _bones.has("r_shoulder") and absf(r_drop) > 0.20:
				_r_shoulder_drop_z = r_drop * 0.16
				_r_upperarm_drop_z = r_drop * 0.84
			else:
				_r_upperarm_drop_z = r_drop
			var r_f_dir: Vector3 = r_u_dir
			if _bones.has("r_hand"):
				var rh_pos: Vector3 = skel.get_bone_global_rest(int(_bones["r_hand"])).origin
				if (rh_pos - rf_pos).length_squared() > 0.0000001:
					r_f_dir = (rh_pos - rf_pos).normalized()
			var rf_xy: Vector3 = _char_x * r_f_dir.dot(_char_x) + _char_y * r_f_dir.dot(_char_y)
			if rf_xy.length() > 0.001:
				_r_elbow_axis = rf_xy.normalized().cross(_char_z).normalized()

func _is_left_bone(low: String) -> bool:
	return low.contains("left") or low.begins_with("l_") or low.ends_with("_l") or low.ends_with(".l") or low.contains("_l_")

func _is_right_bone(low: String) -> bool:
	return low.contains("right") or low.begins_with("r_") or low.ends_with("_r") or low.ends_with(".r") or low.contains("_r_")

func _fuzzy_find_bone(skel: Skeleton3D, count: int, key: String) -> int:
	for i: int in range(count):
		var low: String = skel.get_bone_name(i).to_lower()
		match key:
			"hip":
				if low.contains("hip") or low.contains("pelvis"):
					return i
			"waist":
				if low.contains("spine") and not low.contains("2") and not low.contains("3"):
					return i
			"spine1":
				if low.contains("spine1") or low.contains("spine_1") or low.contains("spine01"):
					return i
			"spine2":
				if low.contains("chest") or low.contains("spine2") or low.contains("spine02"):
					return i
			"head":
				if low.contains("head") and not low.contains("top") and not low.contains("end"):
					return i
			"l_thigh":
				if _is_left_bone(low) and (low.contains("thigh") or low.contains("upleg") or low.contains("upperleg")):
					return i
			"r_thigh":
				if _is_right_bone(low) and (low.contains("thigh") or low.contains("upleg") or low.contains("upperleg")):
					return i
			"l_calf":
				if _is_left_bone(low) and (low.contains("calf") or low.contains("shin") or low.contains("lowerleg") or (low.contains("leg") and not low.contains("up"))):
					return i
			"r_calf":
				if _is_right_bone(low) and (low.contains("calf") or low.contains("shin") or low.contains("lowerleg") or (low.contains("leg") and not low.contains("up"))):
					return i
			"l_foot":
				if _is_left_bone(low) and low.contains("foot"):
					return i
			"r_foot":
				if _is_right_bone(low) and low.contains("foot"):
					return i
			"l_shoulder":
				if _is_left_bone(low) and (low.contains("clavicle") or low.contains("shoulder")):
					return i
			"r_shoulder":
				if _is_right_bone(low) and (low.contains("clavicle") or low.contains("shoulder")):
					return i
			"l_upperarm":
				if _is_left_bone(low) and (low.contains("upperarm") or low.contains("upper_arm") or (low.contains("arm") and not low.contains("fore") and not low.contains("lower"))):
					return i
			"r_upperarm":
				if _is_right_bone(low) and (low.contains("upperarm") or low.contains("upper_arm") or (low.contains("arm") and not low.contains("fore") and not low.contains("lower"))):
					return i
			"l_forearm":
				if _is_left_bone(low) and (low.contains("forearm") or low.contains("lowerarm") or low.contains("lower_arm")):
					return i
			"r_forearm":
				if _is_right_bone(low) and (low.contains("forearm") or low.contains("lowerarm") or low.contains("lower_arm")):
					return i
			"l_hand":
				if _is_left_bone(low) and low.contains("hand") and not low.contains("thumb") and not low.contains("index") and not low.contains("mid") and not low.contains("ring") and not low.contains("pinky"):
					return i
			"r_hand":
				if _is_right_bone(low) and low.contains("hand") and not low.contains("thumb") and not low.contains("index") and not low.contains("mid") and not low.contains("ring") and not low.contains("pinky"):
					return i
	return -1

func _rotate_bone_char_space(key: String, pitch_x: float, yaw_y: float = 0.0, roll_z: float = 0.0, blend: float = 1.0) -> void:
	if skeleton == null or not _bones.has(key):
		return
	var idx: int = int(_bones[key])
	var rest_q: Quaternion = _rest_rot[key]
	var inv_basis: Basis = _global_rest_inv[key]

	var q_delta := Quaternion.IDENTITY
	if absf(pitch_x) > 0.0001:
		var ax_x: Vector3 = (inv_basis * _char_x).normalized()
		q_delta = q_delta * Quaternion(ax_x, pitch_x)
	if absf(yaw_y) > 0.0001:
		var ax_y: Vector3 = (inv_basis * _char_y).normalized()
		q_delta = q_delta * Quaternion(ax_y, yaw_y)
	if absf(roll_z) > 0.0001:
		var ax_z: Vector3 = (inv_basis * _char_z).normalized()
		q_delta = q_delta * Quaternion(ax_z, roll_z)

	var target_q: Quaternion = (rest_q * q_delta).normalized()
	if blend < 0.999:
		var current_q: Quaternion = skeleton.get_bone_pose_rotation(idx)
		skeleton.set_bone_pose_rotation(idx, current_q.slerp(target_q, clampf(blend, 0.0, 1.0)))
	else:
		skeleton.set_bone_pose_rotation(idx, target_q)

func _rotate_bone_axis_char_space(key: String, axis_char: Vector3, angle: float, blend: float = 1.0) -> void:
	if skeleton == null or not _bones.has(key):
		return
	var idx: int = int(_bones[key])
	var rest_q: Quaternion = _rest_rot[key]
	var inv_basis: Basis = _global_rest_inv[key]
	var q_delta := Quaternion.IDENTITY
	if absf(angle) > 0.0001 and axis_char.length_squared() > 0.0001:
		var ax_local: Vector3 = (inv_basis * axis_char.normalized()).normalized()
		q_delta = Quaternion(ax_local, angle)
	var target_q: Quaternion = (rest_q * q_delta).normalized()
	if blend < 0.999:
		var current_q: Quaternion = skeleton.get_bone_pose_rotation(idx)
		skeleton.set_bone_pose_rotation(idx, current_q.slerp(target_q, clampf(blend, 0.0, 1.0)))
	else:
		skeleton.set_bone_pose_rotation(idx, target_q)

func _build_ground_blob_shadow() -> void:
	blob_shadow = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.45, 1.45)
	blob_shadow.mesh = quad
	blob_shadow.rotation_degrees.x = -90.0
	blob_shadow.position = Vector3(0.0, 0.03, 0.0)
	blob_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = false
	if ResourceLoader.exists("res://assets/textures/blob_shadow.png"):
		mat.albedo_texture = load("res://assets/textures/blob_shadow.png")
	else:
		mat.albedo_color = Color(0.04, 0.03, 0.02, 0.48)
	blob_shadow.material_override = mat
	add_child(blob_shadow)

func _update_blob_shadow() -> void:
	if not is_instance_valid(blob_shadow):
		return
	var height_above_floor: float = maxf(0.0, position.y)
	blob_shadow.position = Vector3(0.0, 0.03 - position.y, 0.0)
	var s: float = clampf(1.0 - height_above_floor * 0.16, 0.42, 1.05)
	blob_shadow.scale = Vector3(s, s, s)

func _build_fallback_explorer() -> void:
	fallback_mesh = MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.35
	cap.height = 1.2
	fallback_mesh.mesh = cap
	fallback_mesh.position.y = 0.95
	fallback_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.16, 0.82, 0.92)
	mat.roughness = 0.35
	fallback_mesh.material_override = mat
	model_pivot.add_child(fallback_mesh)

func _build_powerup_auras_and_pedestal() -> void:
	# 1. Sleek Translucent Cyan Protective Shield Forcefield + Razor-Slim Orbiting Energy Rings
	_shield_aura = Node3D.new()
	_shield_aura.visible = false
	_shield_aura.position = Vector3(0.0, 0.98, 0.0)

	var dome_mesh := SphereMesh.new()
	dome_mesh.radius = 1.06
	dome_mesh.height = 2.12
	dome_mesh.radial_segments = 16
	dome_mesh.rings = 8
	var dome_mat := StandardMaterial3D.new()
	dome_mat.albedo_color = Color(0.22, 0.90, 1.0, 0.14)
	dome_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dome_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dome_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var dome_mi := MeshInstance3D.new()
	dome_mi.mesh = dome_mesh
	dome_mi.material_override = dome_mat
	dome_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shield_aura.add_child(dome_mi)

	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 1.01
	ring_mesh.outer_radius = 1.045
	ring_mesh.rings = 20
	ring_mesh.ring_segments = 6
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.16, 0.95, 1.0)
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shield_ring_a = MeshInstance3D.new()
	_shield_ring_a.mesh = ring_mesh
	_shield_ring_a.material_override = ring_mat
	_shield_ring_a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shield_aura.add_child(_shield_ring_a)

	_shield_ring_b = MeshInstance3D.new()
	_shield_ring_b.mesh = ring_mesh
	_shield_ring_b.material_override = ring_mat
	_shield_ring_b.rotation_degrees = Vector3(68.0, 0.0, 35.0)
	_shield_ring_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shield_aura.add_child(_shield_ring_b)

	var shield_base_mesh := TorusMesh.new()
	shield_base_mesh.inner_radius = 0.86
	shield_base_mesh.outer_radius = 0.96
	shield_base_mesh.rings = 16
	shield_base_mesh.ring_segments = 6
	_shield_ring_c = MeshInstance3D.new()
	_shield_ring_c.mesh = shield_base_mesh
	_shield_ring_c.material_override = ring_mat
	_shield_ring_c.position = Vector3(0.0, -0.82, 0.0)
	_shield_ring_c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shield_aura.add_child(_shield_ring_c)
	add_child(_shield_aura)

	# 2. Neon Purple-Magenta Coin Magnet Energy Aura + Orbiting Spheres (OPAQUE 60 FPS!)
	_magnet_aura = Node3D.new()
	_magnet_aura.visible = false
	_magnet_aura.position = Vector3(0.0, 1.02, 0.0)

	var mag_ring_mesh := TorusMesh.new()
	mag_ring_mesh.inner_radius = 0.90
	mag_ring_mesh.outer_radius = 0.98
	mag_ring_mesh.rings = 16
	mag_ring_mesh.ring_segments = 6
	var mag_mat := StandardMaterial3D.new()
	mag_mat.albedo_color = Color(0.88, 0.24, 1.0)
	mag_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_magnet_ring = MeshInstance3D.new()
	_magnet_ring.mesh = mag_ring_mesh
	_magnet_ring.material_override = mag_mat
	_magnet_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_magnet_aura.add_child(_magnet_ring)

	var orb_mesh := SphereMesh.new()
	orb_mesh.radius = 0.12
	orb_mesh.height = 0.24
	orb_mesh.radial_segments = 6
	orb_mesh.rings = 3
	var orb_mat := StandardMaterial3D.new()
	orb_mat.albedo_color = Color(1.0, 0.34, 0.94)
	orb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_magnet_orb_a = MeshInstance3D.new()
	_magnet_orb_a.mesh = orb_mesh
	_magnet_orb_a.material_override = orb_mat
	_magnet_orb_a.position = Vector3(0.96, 0.18, 0.0)
	_magnet_orb_a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_magnet_aura.add_child(_magnet_orb_a)

	_magnet_orb_b = MeshInstance3D.new()
	_magnet_orb_b.mesh = orb_mesh
	_magnet_orb_b.material_override = orb_mat
	_magnet_orb_b.position = Vector3(-0.96, -0.18, 0.0)
	_magnet_orb_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_magnet_aura.add_child(_magnet_orb_b)
	add_child(_magnet_aura)

	# 3. Fiery Red-Orange Speed Boost Aura Rings Around Character (OPAQUE 60 FPS!)
	_boost_aura = Node3D.new()
	_boost_aura.visible = false
	_boost_aura.position = Vector3(0.0, 0.96, 0.0)
	var boost_ring_mesh := TorusMesh.new()
	boost_ring_mesh.inner_radius = 0.80
	boost_ring_mesh.outer_radius = 0.89
	boost_ring_mesh.rings = 16
	boost_ring_mesh.ring_segments = 6
	var boost_mat := StandardMaterial3D.new()
	boost_mat.albedo_color = Color(1.0, 0.24, 0.12)
	boost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var boost_hot_mat := StandardMaterial3D.new()
	boost_hot_mat.albedo_color = Color(1.0, 0.56, 0.10)
	boost_hot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_boost_ring_a = MeshInstance3D.new()
	_boost_ring_a.mesh = boost_ring_mesh
	_boost_ring_a.material_override = boost_mat
	_boost_ring_a.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_boost_ring_a.position = Vector3(0.0, 0.0, 0.22)
	_boost_ring_a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_boost_aura.add_child(_boost_ring_a)

	_boost_ring_b = MeshInstance3D.new()
	_boost_ring_b.mesh = boost_ring_mesh
	_boost_ring_b.material_override = boost_hot_mat
	_boost_ring_b.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_boost_ring_b.position = Vector3(0.0, 0.0, 0.72)
	_boost_ring_b.scale = Vector3(0.76, 0.76, 0.76)
	_boost_ring_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_boost_aura.add_child(_boost_ring_b)

	_boost_ring_c = MeshInstance3D.new()
	_boost_ring_c.mesh = boost_ring_mesh
	_boost_ring_c.material_override = boost_mat
	_boost_ring_c.position = Vector3(0.0, -0.78, 0.0)
	_boost_ring_c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_boost_aura.add_child(_boost_ring_c)
	add_child(_boost_aura)

	# 4. Royal Golden 2X Coin Multiplier Crown + Body Ring Aura (OPAQUE 60 FPS!)
	_mult_aura = Node3D.new()
	_mult_aura.visible = false
	_mult_aura.position = Vector3(0.0, 0.0, 0.0)
	var halo_mesh := TorusMesh.new()
	halo_mesh.inner_radius = 0.40
	halo_mesh.outer_radius = 0.48
	halo_mesh.rings = 14
	halo_mesh.ring_segments = 6
	var halo_mat := StandardMaterial3D.new()
	halo_mat.albedo_color = Color(1.0, 0.84, 0.14)
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var halo_mi := MeshInstance3D.new()
	halo_mi.mesh = halo_mesh
	halo_mi.material_override = halo_mat
	halo_mi.position = Vector3(0.0, 2.08, 0.0)
	halo_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mult_aura.add_child(halo_mi)

	var gold_body_ring := TorusMesh.new()
	gold_body_ring.inner_radius = 0.84
	gold_body_ring.outer_radius = 0.92
	gold_body_ring.rings = 16
	gold_body_ring.ring_segments = 6
	_mult_ring_base = MeshInstance3D.new()
	_mult_ring_base.mesh = gold_body_ring
	_mult_ring_base.material_override = halo_mat
	_mult_ring_base.position = Vector3(0.0, 0.95, 0.0)
	_mult_ring_base.rotation_degrees = Vector3(22.0, 0.0, 18.0)
	_mult_ring_base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mult_aura.add_child(_mult_ring_base)
	add_child(_mult_aura)

	# 5. Sapphire-Blue Diamond Heart Revival Aura (Glows around character when Extra Life is stored/triggered!)
	_revive_aura = Node3D.new()
	_revive_aura.visible = false
	_revive_aura.position = Vector3(0.0, 0.98, 0.0)
	var rev_ring_mesh := TorusMesh.new()
	rev_ring_mesh.inner_radius = 0.92
	rev_ring_mesh.outer_radius = 1.00
	rev_ring_mesh.rings = 16
	rev_ring_mesh.ring_segments = 6
	var rev_mat := StandardMaterial3D.new()
	rev_mat.albedo_color = Color(0.26, 0.64, 1.0)
	rev_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_revive_ring_a = MeshInstance3D.new()
	_revive_ring_a.mesh = rev_ring_mesh
	_revive_ring_a.material_override = rev_mat
	_revive_ring_a.position = Vector3(0.0, -0.78, 0.0)
	_revive_ring_a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_revive_aura.add_child(_revive_ring_a)

	var rev_mat_hi := StandardMaterial3D.new()
	rev_mat_hi.albedo_color = Color(0.68, 0.90, 1.0)
	rev_mat_hi.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_revive_ring_b = MeshInstance3D.new()
	_revive_ring_b.mesh = halo_mesh
	_revive_ring_b.material_override = rev_mat_hi
	_revive_ring_b.position = Vector3(0.0, 1.15, 0.0)
	_revive_ring_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_revive_aura.add_child(_revive_ring_b)
	add_child(_revive_aura)

	# 5. Glowing Circular Golden Pedestal (Character Select & Upgrade Showcase)
	_showcase_pedestal = Node3D.new()
	_showcase_pedestal.visible = false
	var disc := CylinderMesh.new()
	disc.top_radius = 1.25
	disc.bottom_radius = 1.42
	disc.height = 0.16
	disc.radial_segments = 24
	var disc_mat := StandardMaterial3D.new()
	disc_mat.albedo_color = Color(0.88, 0.64, 0.16)
	disc_mat.metallic = 0.65
	disc_mat.roughness = 0.28
	disc_mat.emission_enabled = true
	disc_mat.emission = Color(0.95, 0.68, 0.12)
	disc_mat.emission_energy_multiplier = 0.45
	var disc_mi := MeshInstance3D.new()
	disc_mi.mesh = disc
	disc_mi.material_override = disc_mat
	disc_mi.position = Vector3(0.0, -0.06, 0.0)
	disc_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_showcase_pedestal.add_child(disc_mi)

	var glow_ring := TorusMesh.new()
	glow_ring.inner_radius = 1.24
	glow_ring.outer_radius = 1.38
	glow_ring.rings = 24
	glow_ring.ring_segments = 6
	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(1.0, 0.88, 0.34, 0.85)
	glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pedestal_ring = MeshInstance3D.new()
	_pedestal_ring.mesh = glow_ring
	_pedestal_ring.material_override = glow_mat
	_pedestal_ring.position = Vector3(0.0, 0.05, 0.0)
	_pedestal_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_showcase_pedestal.add_child(_pedestal_ring)
	add_child(_showcase_pedestal)

func set_pedestal_visible(show_pedestal: bool) -> void:
	if is_instance_valid(_showcase_pedestal):
		_showcase_pedestal.visible = show_pedestal

func set_powerup_visuals(shield_on: bool, magnet_on: bool, boost_on: bool = false, mult_on: bool = false, revive_on: bool = false) -> void:
	_shield_visual_on = shield_on
	_magnet_visual_on = magnet_on
	_boost_visual_on = boost_on
	_mult_visual_on = mult_on
	_revive_visual_on = revive_on
	if is_instance_valid(_shield_aura):
		_shield_aura.visible = shield_on or (_shield_burst_timer > 0.0)
	if is_instance_valid(_magnet_aura):
		_magnet_aura.visible = magnet_on
	if is_instance_valid(_boost_aura):
		_boost_aura.visible = boost_on
	if is_instance_valid(_mult_aura):
		_mult_aura.visible = mult_on
	if is_instance_valid(_revive_aura):
		_revive_aura.visible = revive_on or (_revive_burst_timer > 0.0)

func trigger_shield_burst() -> void:
	_shield_burst_timer = 0.45
	_spawn_dust_burst(5)

func trigger_revive_burst() -> void:
	_revive_burst_timer = 0.85
	_spawn_dust_burst(6)

func set_showcase_mode(enabled: bool) -> void:
	showcase_mode = enabled
	if not enabled:
		showcase_yaw = 0.0
		set_pedestal_visible(false)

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
	_shield_visual_on = false
	_magnet_visual_on = false
	_boost_visual_on = false
	_mult_visual_on = false
	_revive_visual_on = false
	_shield_burst_timer = 0.0
	_revive_burst_timer = 0.0
	set_powerup_visuals(false, false, false, false, false)
	_set_collider_slide(false)
	model_pivot.position = Vector3.ZERO
	model_pivot.rotation = Vector3.ZERO
	model_pivot.scale = Vector3.ONE
	if skeleton != null:
		skeleton.reset_bone_poses()
		if not _using_baked_anim:
			_apply_idle_bones(0.0, 0.0, 1.0)
	if _using_baked_anim and anim_player != null:
		_active_play_state = ""
		play_showcase_animation(current_showcase_anim)

func revive_player(speed: float) -> void:
	is_crashed = false
	is_running_active = true
	is_sliding = false
	slide_timer = 0.0
	crash_timer = 0.0
	velocity = Vector3.ZERO
	position.y = 0.05
	current_run_speed = speed
	_set_collider_slide(false)
	model_pivot.position = Vector3.ZERO
	model_pivot.rotation = Vector3.ZERO
	_active_play_state = ""
	if _using_baked_anim:
		_play_baked_state("run", ["run", "sprint", "walk"], true, clampf(speed / 23.0, 1.0, 1.75), 0.10)
	_shield_burst_timer = 0.55
	_spawn_dust_burst(6)

func set_running_state(active: bool, speed: float) -> void:
	is_running_active = active
	current_run_speed = speed
	if active:
		showcase_mode = false
		set_pedestal_visible(false)

func trigger_crash() -> void:
	is_crashed = true
	is_running_active = false
	is_sliding = false
	crash_timer = 0.0
	velocity = Vector3(0.0, 5.0, 0.0)
	_active_play_state = ""
	_spawn_dust_burst(4)

func _set_collider_slide(sliding: bool) -> void:
	if sliding:
		capsule_shape.height = 0.80
		collider.position.y = 0.41
	else:
		capsule_shape.height = 1.72
		collider.position.y = 0.86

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
		if delta_v.length() >= 22.0:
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
	var next_lane: int = clampi(current_lane + dir, -1, 1)
	if next_lane != current_lane:
		current_lane = next_lane
		AudioManager.play_swipe()

func request_jump() -> void:
	jump_buffer_timer = INPUT_BUFFER_TIME

func request_slide() -> void:
	if position.y > 0.05:
		velocity.y = minf(velocity.y, FAST_FALL_SPEED)
	is_sliding = true
	slide_timer = SLIDE_DURATION
	_set_collider_slide(true)
	_spawn_dust_burst(3)
	AudioManager.play_slide()

func _init_dust_pool() -> void:
	_dust_nodes.clear()
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	for i: int in range(6):
		var puff := MeshInstance3D.new()
		puff.mesh = _dust_mesh
		puff.material_override = _dust_mat
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.visible = false
		parent_node.add_child(puff)
		_dust_nodes.append({
			"node": puff,
			"vel": Vector3.ZERO,
			"life": 0.0,
			"active": false
		})

func _process(delta: float) -> void:
	if not visible:
		return
	var dt: float = minf(delta, 0.05)
	_aura_time += dt
	if _dust_nodes.is_empty():
		_init_dust_pool()
	_update_dust(dt)
	_update_blob_shadow()
	_update_powerup_auras(dt)

	if is_crashed:
		crash_timer += dt
		if position.y > 0.0:
			velocity.y -= GRAVITY * dt
			position.y = maxf(0.0, position.y + velocity.y * dt)
		else:
			velocity.y = 0.0
		velocity.x = lerpf(velocity.x, 0.0, minf(dt * 6.0, 1.0))
		position.z = 0.0
		_animate_crash(dt)
		return

	if not is_running_active:
		position.y = maxf(0.0, lerpf(position.y, 0.0, minf(dt * 12.0, 1.0)))
		velocity = Vector3.ZERO
		position.z = 0.0
		_animate_idle(dt)
		return

	# Razor-snappy frame-synced spring lane switching!
	var target_x: float = float(current_lane) * LANE_WIDTH
	var prev_x: float = position.x
	position.x = lerpf(position.x, target_x, 1.0 - exp(-28.0 * dt))
	velocity.x = (position.x - prev_x) / maxf(dt, 0.001)
	position.z = 0.0

	var grounded: bool = position.y <= 0.01 and velocity.y <= 0.0
	if grounded:
		position.y = 0.0
		velocity.y = 0.0
		coyote_timer = COYOTE_TIME
		if not _was_on_floor:
			_spawn_dust_burst(3)
	else:
		coyote_timer = maxf(0.0, coyote_timer - dt)
		velocity.y -= GRAVITY * dt
		position.y += velocity.y * dt
		if position.y <= 0.0:
			position.y = 0.0
			velocity.y = 0.0
			grounded = true
			if not _was_on_floor:
				_spawn_dust_burst(3)
	_was_on_floor = grounded

	if jump_buffer_timer > 0.0:
		jump_buffer_timer -= dt
		if coyote_timer > 0.0:
			velocity.y = JUMP_VELOCITY
			position.y = 0.02
			grounded = false
			coyote_timer = 0.0
			jump_buffer_timer = 0.0
			is_sliding = false
			slide_timer = 0.0
			_set_collider_slide(false)
			_spawn_dust_burst(2)
			AudioManager.play_jump()

	if is_sliding:
		slide_timer -= dt
		if slide_timer <= 0.0:
			is_sliding = false
			_set_collider_slide(false)

	var blend: float = 1.0 - exp(-22.0 * dt)
	if is_sliding:
		_animate_slide(dt, blend)
	elif not grounded:
		_animate_jump(dt, blend)
	else:
		_animate_sprint(dt, blend)

func _apply_idle_bones(breathe: float, head_yaw: float, blend: float) -> void:
	_rotate_bone_char_space("waist", 0.03 + breathe * 0.02, 0.0, 0.0, blend)
	_rotate_bone_char_space("spine1", 0.02 + breathe * 0.025, 0.0, 0.0, blend)
	_rotate_bone_char_space("spine2", breathe * 0.02, 0.0, 0.0, blend)
	_rotate_bone_char_space("head", -0.02, head_yaw, 0.0, blend)
	_rotate_bone_char_space("l_thigh", -0.04, 0.0, 0.03, blend)
	_rotate_bone_char_space("l_calf", 0.08, 0.0, 0.0, blend)
	_rotate_bone_char_space("l_foot", -0.04, 0.0, 0.0, blend)
	_rotate_bone_char_space("r_thigh", 0.04, 0.0, -0.03, blend)
	_rotate_bone_char_space("r_calf", 0.06, 0.0, 0.0, blend)
	_rotate_bone_char_space("r_foot", -0.04, 0.0, 0.0, blend)
	_rotate_bone_char_space("l_shoulder", 0.0, 0.0, _l_shoulder_drop_z, blend)
	_rotate_bone_char_space("r_shoulder", 0.0, 0.0, _r_shoulder_drop_z, blend)
	_rotate_bone_char_space("l_upperarm", 0.06 + breathe * 0.04, 0.0, _l_upperarm_drop_z - 0.12, blend)
	_rotate_bone_axis_char_space("l_forearm", _l_elbow_axis, 0.45 + breathe * 0.05, blend)
	_rotate_bone_char_space("r_upperarm", 0.06 + breathe * 0.04, 0.0, _r_upperarm_drop_z + 0.12, blend)
	_rotate_bone_axis_char_space("r_forearm", _r_elbow_axis, 0.45 + breathe * 0.05, blend)

func _animate_idle(dt: float) -> void:
	run_cycle += dt * 2.3
	var breathe: float = sin(run_cycle)
	var blend: float = clampf(dt * 10.0, 0.0, 1.0)
	model_pivot.position.y = lerpf(model_pivot.position.y, 0.0, blend)
	if showcase_mode:
		# Face heroically toward the Home / Character Select camera with subtle breathing sway
		var target_y: float = PI + sin(run_cycle * 0.45) * 0.24
		model_pivot.rotation.y = lerp_angle(model_pivot.rotation.y, target_y, blend)
	else:
		model_pivot.rotation.y = lerp_angle(model_pivot.rotation.y, 0.0, blend)
	model_pivot.rotation.x = lerpf(model_pivot.rotation.x, 0.0, blend)
	model_pivot.rotation.z = lerpf(model_pivot.rotation.z, 0.0, blend)

	if _using_baked_anim and anim_player != null:
		if anim_player.is_playing() and anim_player.current_animation == current_showcase_anim:
			_active_play_state = "showcase:" + current_showcase_anim
		elif not _active_play_state.begins_with("showcase:") or anim_player.current_animation != current_showcase_anim or not anim_player.is_playing():
			play_showcase_animation(current_showcase_anim)
		return
	if skeleton == null:
		return
	_idle_frame += 1
	if _idle_frame % 2 != 0:
		return
	_apply_idle_bones(breathe, sin(run_cycle * 0.5) * 0.14, blend)

func _animate_sprint(dt: float, blend: float) -> void:
	var stride_freq: float = clampf(current_run_speed * 0.58, 11.5, 19.5)
	var prev_sin: float = sin(run_cycle)
	run_cycle += dt * stride_freq
	var s: float = sin(run_cycle)
	var c: float = cos(run_cycle)

	if (prev_sin < 0.0 and s >= 0.0) or (prev_sin > 0.0 and s <= 0.0):
		_spawn_dust_burst(1)

	var bank_z: float = clampf(-velocity.x * 0.020, -0.24, 0.24)
	model_pivot.rotation.z = lerpf(model_pivot.rotation.z, bank_z, blend)
	model_pivot.rotation.x = lerpf(model_pivot.rotation.x, 0.0, blend)
	model_pivot.rotation.y = lerp_angle(model_pivot.rotation.y, 0.0, blend)

	if _using_baked_anim:
		model_pivot.position.y = lerpf(model_pivot.position.y, 0.0, blend)
		var run_spd: float = clampf(current_run_speed / 23.0, 1.0, 1.75)
		_play_baked_state("run", ["run", "sprint", "walk"], true, run_spd, 0.14)
		return

	var bounce: float = absf(s) * 0.10 - 0.035
	model_pivot.position.y = lerpf(model_pivot.position.y, bounce, blend)

	if skeleton == null:
		return

	_rotate_bone_char_space("hip", 0.08, -s * 0.12, s * 0.05, blend)
	_rotate_bone_char_space("waist", 0.11, s * 0.12, 0.0, blend)
	_rotate_bone_char_space("spine1", 0.09, s * 0.10, 0.0, blend)
	_rotate_bone_char_space("spine2", 0.06, s * 0.08, 0.0, blend)
	_rotate_bone_char_space("head", -0.22, -s * 0.08, 0.0, blend)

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

	var l_arm_x: float = s * 0.96 - 0.10
	var r_arm_x: float = -s * 0.96 - 0.10
	var l_elbow_bend: float = 1.38 + maxf(0.0, -s) * 0.38
	var r_elbow_bend: float = 1.38 + maxf(0.0, s) * 0.38

	_rotate_bone_char_space("l_shoulder", 0.0, s * 0.06, _l_shoulder_drop_z, blend)
	_rotate_bone_char_space("r_shoulder", 0.0, s * 0.06, _r_shoulder_drop_z, blend)
	_rotate_bone_char_space("l_upperarm", l_arm_x, -0.06, _l_upperarm_drop_z - 0.14, blend)
	_rotate_bone_axis_char_space("l_forearm", _l_elbow_axis, l_elbow_bend, blend)
	_rotate_bone_char_space("r_upperarm", r_arm_x, 0.06, _r_upperarm_drop_z + 0.14, blend)
	_rotate_bone_axis_char_space("r_forearm", _r_elbow_axis, r_elbow_bend, blend)

func _animate_jump(_dt: float, blend: float) -> void:
	var bank_z: float = clampf(-velocity.x * 0.02, -0.25, 0.25)
	model_pivot.rotation.z = lerpf(model_pivot.rotation.z, bank_z, blend)
	model_pivot.rotation.x = lerpf(model_pivot.rotation.x, 0.08 if velocity.y > 0.0 else -0.08, blend)
	model_pivot.rotation.y = lerp_angle(model_pivot.rotation.y, 0.0, blend)

	if _using_baked_anim:
		model_pivot.position.y = lerpf(model_pivot.position.y, 0.0, blend)
		_play_baked_state("jump", ["jump"], true, 1.55, 0.08, 0.04)
		return

	model_pivot.position.y = lerpf(model_pivot.position.y, 0.05, blend)
	if skeleton == null:
		return
	var rise: float = clampf(velocity.y / JUMP_VELOCITY, -1.0, 1.0)
	_rotate_bone_char_space("hip", 0.10, 0.0, 0.0, blend)
	_rotate_bone_char_space("waist", 0.16, 0.0, 0.0, blend)
	_rotate_bone_char_space("spine1", 0.12, 0.0, 0.0, blend)
	_rotate_bone_char_space("head", -0.20, 0.0, 0.0, blend)

	_rotate_bone_char_space("l_thigh", -1.18 - rise * 0.15, 0.0, 0.0, blend)
	_rotate_bone_char_space("l_calf", 1.48, 0.0, 0.0, blend)
	_rotate_bone_char_space("l_foot", 0.35, 0.0, 0.0, blend)

	_rotate_bone_char_space("r_thigh", 0.42 - rise * 0.25, 0.0, 0.0, blend)
	_rotate_bone_char_space("r_calf", 0.85, 0.0, 0.0, blend)
	_rotate_bone_char_space("r_foot", 0.30, 0.0, 0.0, blend)

	_rotate_bone_char_space("l_shoulder", 0.0, 0.0, _l_shoulder_drop_z, blend)
	_rotate_bone_char_space("r_shoulder", 0.0, 0.0, _r_shoulder_drop_z, blend)
	_rotate_bone_char_space("l_upperarm", -1.15 - rise * 0.35, 0.0, _l_upperarm_drop_z - 0.28, blend)
	_rotate_bone_axis_char_space("l_forearm", _l_elbow_axis, 0.98, blend)
	_rotate_bone_char_space("r_upperarm", -0.85 - rise * 0.35, 0.0, _r_upperarm_drop_z + 0.28, blend)
	_rotate_bone_axis_char_space("r_forearm", _r_elbow_axis, 1.08, blend)

func _animate_slide(_dt: float, blend: float) -> void:
	model_pivot.rotation.z = lerpf(model_pivot.rotation.z, clampf(-velocity.x * 0.015, -0.18, 0.18), blend)
	model_pivot.rotation.y = lerp_angle(model_pivot.rotation.y, 0.0, blend)

	if _using_baked_anim:
		model_pivot.position.y = lerpf(model_pivot.position.y, -0.36, blend)
		model_pivot.rotation.x = lerpf(model_pivot.rotation.x, 0.92, blend)
		_play_baked_state("slide", ["slide", "run", "sprint"], true, 0.28, 0.10)
		return

	model_pivot.position.y = lerpf(model_pivot.position.y, -0.58, blend)
	model_pivot.rotation.x = lerpf(model_pivot.rotation.x, 0.0, blend)
	if skeleton == null:
		return
	_rotate_bone_char_space("hip", -0.78, 0.18, 0.0, blend)
	_rotate_bone_char_space("waist", -0.18, 0.0, 0.0, blend)
	_rotate_bone_char_space("spine1", -0.10, 0.0, 0.0, blend)
	_rotate_bone_char_space("head", 0.55, 0.0, 0.0, blend)

	_rotate_bone_char_space("l_thigh", -0.55, 0.0, 0.0, blend)
	_rotate_bone_char_space("l_calf", 0.12, 0.0, 0.0, blend)
	_rotate_bone_char_space("r_thigh", 0.15, 0.0, 0.0, blend)
	_rotate_bone_char_space("r_calf", 1.65, 0.0, 0.0, blend)

	_rotate_bone_char_space("l_shoulder", 0.0, 0.0, _l_shoulder_drop_z, blend)
	_rotate_bone_char_space("r_shoulder", 0.0, 0.0, _r_shoulder_drop_z, blend)
	_rotate_bone_char_space("l_upperarm", -0.55, 0.0, _l_upperarm_drop_z - 0.28, blend)
	_rotate_bone_axis_char_space("l_forearm", _l_elbow_axis, 0.72, blend)
	_rotate_bone_char_space("r_upperarm", 0.45, 0.0, _r_upperarm_drop_z + 0.28, blend)
	_rotate_bone_axis_char_space("r_forearm", _r_elbow_axis, 0.80, blend)

func _animate_crash(dt: float) -> void:
	var t: float = clampf(crash_timer * 3.8, 0.0, 1.0)
	var blend: float = clampf(dt * 14.0, 0.0, 1.0)
	if _using_baked_anim:
		if _play_baked_state("crash", ["cry", "press-up"], true, 1.0, 0.12):
			model_pivot.position.y = lerpf(model_pivot.position.y, 0.0, blend)
			model_pivot.rotation.x = lerpf(model_pivot.rotation.x, 0.0, blend)
			model_pivot.rotation.z = lerpf(model_pivot.rotation.z, 0.0, blend)
			return
	model_pivot.position.y = lerpf(model_pivot.position.y, -0.62 * t, blend)
	model_pivot.rotation.x = lerpf(model_pivot.rotation.x, 1.25 * t, blend)
	if skeleton == null or _using_baked_anim:
		return
	_rotate_bone_char_space("waist", -0.35 * t, 0.0, 0.0, blend)
	_rotate_bone_char_space("l_thigh", -0.45 * t, 0.0, -0.25 * t, blend)
	_rotate_bone_char_space("r_thigh", -0.25 * t, 0.0, 0.25 * t, blend)
	_rotate_bone_char_space("l_shoulder", 0.0, 0.0, _l_shoulder_drop_z, blend)
	_rotate_bone_char_space("r_shoulder", 0.0, 0.0, _r_shoulder_drop_z, blend)
	_rotate_bone_char_space("l_upperarm", -1.4 * t, 0.0, _l_upperarm_drop_z - 0.30 * t, blend)
	_rotate_bone_axis_char_space("l_forearm", _l_elbow_axis, 0.85 * t, blend)
	_rotate_bone_char_space("r_upperarm", -1.2 * t, 0.0, _r_upperarm_drop_z + 0.30 * t, blend)
	_rotate_bone_axis_char_space("r_forearm", _r_elbow_axis, 0.85 * t, blend)

func _spawn_dust_burst(count: int) -> void:
	var spawned: int = 0
	for d: Dictionary in _dust_nodes:
		if not bool(d["active"]):
			var puff: MeshInstance3D = d["node"]
			var init_s: float = randf_range(0.65, 1.22)
			puff.scale = Vector3(init_s, init_s, init_s)
			puff.position = Vector3(
				position.x + randf_range(-0.30, 0.30),
				maxf(0.08, position.y + 0.08),
				position.z + randf_range(-0.16, 0.28)
			)
			puff.visible = true
			d["vel"] = Vector3(randf_range(-1.2, 1.2), randf_range(0.7, 2.0), randf_range(2.4, 5.2))
			d["life"] = 0.36
			d["active"] = true
			spawned += 1
			if spawned >= count:
				return

func _update_dust(dt: float) -> void:
	for d: Dictionary in _dust_nodes:
		if not bool(d["active"]):
			continue
		var n: MeshInstance3D = d["node"]
		var life: float = float(d["life"]) - dt
		if life <= 0.0:
			d["active"] = false
			n.visible = false
			continue
		var vel: Vector3 = d["vel"]
		n.position += vel * dt
		var s: float = maxf(0.05, life / 0.36)
		n.scale = Vector3(s, s, s)
		d["life"] = life

func _update_powerup_auras(dt: float) -> void:
	if _shield_burst_timer > 0.0:
		_shield_burst_timer = maxf(0.0, _shield_burst_timer - dt)
	if _revive_burst_timer > 0.0:
		_revive_burst_timer = maxf(0.0, _revive_burst_timer - dt)
	if is_instance_valid(_shield_aura):
		var show_sh: bool = _shield_visual_on or (_shield_burst_timer > 0.0)
		_shield_aura.visible = show_sh
		if show_sh:
			var pulse: float = 1.0 + sin(_aura_time * 7.5) * 0.07
			if _shield_burst_timer > 0.0:
				pulse += (_shield_burst_timer / 0.45) * 0.45
			_shield_aura.scale = Vector3(pulse, pulse, pulse)
			if is_instance_valid(_shield_ring_a):
				_shield_ring_a.rotation.y += dt * 4.4
				_shield_ring_a.rotation.x = sin(_aura_time * 3.0) * 0.55
			if is_instance_valid(_shield_ring_b):
				_shield_ring_b.rotation.z -= dt * 3.8
				_shield_ring_b.rotation.y -= dt * 3.0
			if is_instance_valid(_shield_ring_c):
				_shield_ring_c.rotation.y += dt * 3.2
	if is_instance_valid(_magnet_aura):
		_magnet_aura.visible = _magnet_visual_on
		if _magnet_visual_on:
			_magnet_aura.rotation.y += dt * 5.2
			var mp: float = 1.0 + sin(_aura_time * 8.5) * 0.07
			_magnet_aura.scale = Vector3(mp, mp, mp)
			if is_instance_valid(_magnet_ring):
				_magnet_ring.rotation.x = sin(_aura_time * 4.5) * 0.45
			if is_instance_valid(_magnet_orb_a):
				_magnet_orb_a.position.y = sin(_aura_time * 6.0) * 0.45
			if is_instance_valid(_magnet_orb_b):
				_magnet_orb_b.position.y = -sin(_aura_time * 6.0) * 0.45
	if is_instance_valid(_boost_aura):
		_boost_aura.visible = _boost_visual_on
		if _boost_visual_on:
			var bp: float = 1.0 + sin(_aura_time * 14.0) * 0.12
			_boost_aura.scale = Vector3(bp, bp, 1.0)
			if is_instance_valid(_boost_ring_a):
				_boost_ring_a.rotation.z += dt * 9.5
			if is_instance_valid(_boost_ring_b):
				_boost_ring_b.rotation.z -= dt * 11.5
			if is_instance_valid(_boost_ring_c):
				_boost_ring_c.rotation.y += dt * 7.5
	if is_instance_valid(_mult_aura):
		_mult_aura.visible = _mult_visual_on
		if _mult_visual_on:
			_mult_aura.rotation.y += dt * 4.5
			if is_instance_valid(_mult_ring_base):
				_mult_ring_base.rotation.x = sin(_aura_time * 4.2) * 0.40
	if is_instance_valid(_revive_aura):
		var show_rv: bool = _revive_visual_on or (_revive_burst_timer > 0.0)
		_revive_aura.visible = show_rv
		if show_rv:
			var rp: float = 1.0 + sin(_aura_time * 6.0) * 0.06
			if _revive_burst_timer > 0.0:
				rp += (_revive_burst_timer / 0.85) * 0.42
			_revive_aura.scale = Vector3(rp, rp, rp)
			if is_instance_valid(_revive_ring_a):
				_revive_ring_a.rotation.y += dt * 3.0
			if is_instance_valid(_revive_ring_b):
				_revive_ring_b.rotation.y -= dt * 4.2
	if is_instance_valid(_showcase_pedestal) and _showcase_pedestal.visible:
		if is_instance_valid(_pedestal_ring):
			_pedestal_ring.rotation.y += dt * 1.4
			var gp: float = 1.0 + sin(_aura_time * 3.2) * 0.03
			_pedestal_ring.scale = Vector3(gp, 1.0, gp)

