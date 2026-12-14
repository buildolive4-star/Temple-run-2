extends Node3D

signal animations_ready(anims: Array[Dictionary], active_anim: String)

const DRAGON_MODEL_PATH: String = "res://assets/dragon/dragon_with_fire.glb"

var _pivot: Node3D
var _model_root: Node3D
var _anim_player: AnimationPlayer
var _fire_nodes: Array[Node3D] = []
var _pedestal: Node3D
var _pedestal_ring: MeshInstance3D

var _anims: Array[Dictionary] = []
var active_anim: String = "Hover"
var fire_mode: String = "auto" # "auto", "on", "off"
var is_paused: bool = false
var _time: float = 0.0
var _is_loaded: bool = false

func _ready() -> void:
	_build_pedestal()
	_pivot = Node3D.new()
	add_child(_pivot)
	call_deferred("_load_dragon")

func _build_pedestal() -> void:
	_pedestal = Node3D.new()
	_pedestal.visible = false
	var disc := CylinderMesh.new()
	disc.top_radius = 1.45
	disc.bottom_radius = 1.65
	disc.height = 0.16
	disc.radial_segments = 24
	var disc_mat := StandardMaterial3D.new()
	disc_mat.albedo_color = Color(0.86, 0.34, 0.12)
	disc_mat.metallic = 0.55
	disc_mat.roughness = 0.32
	disc_mat.emission_enabled = true
	disc_mat.emission = Color(0.96, 0.38, 0.08)
	disc_mat.emission_energy_multiplier = 0.45
	var disc_mi := MeshInstance3D.new()
	disc_mi.mesh = disc
	disc_mi.material_override = disc_mat
	disc_mi.position = Vector3(0.0, -0.06, 0.0)
	disc_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pedestal.add_child(disc_mi)

	var glow_ring := TorusMesh.new()
	glow_ring.inner_radius = 1.45
	glow_ring.outer_radius = 1.58
	glow_ring.rings = 24
	glow_ring.ring_segments = 6
	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(1.0, 0.54, 0.16, 0.85)
	glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pedestal_ring = MeshInstance3D.new()
	_pedestal_ring.mesh = glow_ring
	_pedestal_ring.material_override = glow_mat
	_pedestal_ring.position = Vector3(0.0, 0.05, 0.0)
	_pedestal_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pedestal.add_child(_pedestal_ring)
	add_child(_pedestal)

func _load_dragon() -> void:
	if not ResourceLoader.exists(DRAGON_MODEL_PATH):
		return
	var res: Resource = load(DRAGON_MODEL_PATH)
	if not (res is PackedScene):
		return
	var inst: Node = (res as PackedScene).instantiate()
	if not (inst is Node3D):
		return
	var root3d: Node3D = inst as Node3D

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root3d, meshes)
	if meshes.is_empty():
		root3d.queue_free()
		return

	var combined := AABB()
	var first: bool = true
	for m: MeshInstance3D in meshes:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mlow: String = m.name.to_lower()
		if mlow == "fireouter" or mlow == "firemid" or mlow == "firecore":
			continue
		var xf: Transform3D = _rel_xform(m, root3d)
		var wa: AABB = xf * m.get_aabb()
		if first:
			combined = wa
			first = false
		else:
			combined = combined.merge(wa)
	if first:
		for m: MeshInstance3D in meshes:
			var xf: Transform3D = _rel_xform(m, root3d)
			var wa: AABB = xf * m.get_aabb()
			if first:
				combined = wa
				first = false
			else:
				combined = combined.merge(wa)

	# Normalize to ~2.65m body height / ~3.55m wingspan so Dragon clearly towers taller than the 1.88m hero!
	var s_h: float = 2.65 / maxf(combined.size.y, 0.01)
	var s_w: float = 3.55 / maxf(combined.size.z, 0.01)
	var s: float = clampf(minf(s_h, s_w), 0.01, 500.0)
	root3d.scale = Vector3(s, s, s)
	var c: Vector3 = combined.get_center()
	root3d.position = Vector3(-c.x * s, -combined.position.y * s, -c.z * s)

	# Dragon head + fire point along -X in model space -> +90 deg Y on parent pivot aims directly +Z toward camera!
	var align_pivot := Node3D.new()
	align_pivot.rotation_degrees.y = 90.0
	align_pivot.add_child(root3d)
	_pivot.add_child(align_pivot)
	_model_root = root3d
	_collect_fire_nodes(root3d)

	_anim_player = _find_animation_player(root3d)
	if _anim_player != null:
		# Manual advance lets _process apply fire_mode override deterministically after every animation tick!
		_anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_build_anim_list()
		if not _anims.is_empty():
			var initial_anim: String = String(_anims[0]["id"])
			for entry: Dictionary in _anims:
				if String(entry["id"]).to_lower() == "hover":
					initial_anim = String(entry["id"])
					break
			play_animation(initial_anim)

	_is_loaded = true
	animations_ready.emit(_anims, active_anim)

func _rel_xform(node: Node3D, root: Node) -> Transform3D:
	var xf: Transform3D = node.transform
	var p: Node = node.get_parent()
	while p != null and p != root:
		if p is Node3D:
			xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf

func _collect_meshes(node: Node, out_list: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out_list.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		_collect_meshes(child, out_list)

func _collect_fire_nodes(node: Node) -> void:
	if node is Node3D:
		var low: String = node.name.to_lower()
		if low == "fireouter" or low == "firemid" or low == "firecore":
			_fire_nodes.append(node as Node3D)
	for child: Node in node.get_children():
		_collect_fire_nodes(child)

func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child: Node in node.get_children():
		var f: AnimationPlayer = _find_animation_player(child)
		if f != null:
			return f
	return null

func _format_dragon_label(raw_name: String) -> String:
	var low: String = raw_name.to_lower()
	match low:
		"fire breath": return "🔥 FIRE BREATH"
		"roar": return "⚡ ROAR"
		"fly": return "▲ FLY"
		"fly fast": return "▲▲ FLY FAST"
		"hover": return "♦ HOVER"
		"glide": return "★ GLIDE"
		"dive": return "↓ DIVE"
		"bank left": return "◀ BANK L"
		"bank right": return "▶ BANK R"
		"takeoff": return "↑ TAKEOFF"
		"land": return "↓ LAND"
		"bite": return "★ BITE"
		"tail whip": return "⚡ TAIL WHIP"
		"wing spread": return "♦ WING SPREAD"
		"wing fold": return "♦ WING FOLD"
		"rear up": return "↑ REAR UP"
		"look around": return "★ LOOK"
		"sleep": return "♥ SLEEP"
		"idle": return "★ IDLE"
		_: return raw_name.to_upper()

func _build_anim_list() -> void:
	_anims.clear()
	if _anim_player == null:
		return
	var raw_list: PackedStringArray = _anim_player.get_animation_list()
	var preferred_order: Array[String] = [
		"Idle", "Look Around", "Sleep", "Fly", "Fly Fast", "Hover",
		"Glide", "Dive", "Bank Left", "Bank Right", "Takeoff", "Land",
		"Roar", "Fire Breath", "Bite", "Tail Whip", "Wing Spread", "Wing Fold", "Rear Up"
	]
	var added: Dictionary = {}
	for pref: String in preferred_order:
		for r: String in raw_list:
			if r.to_lower() == pref.to_lower() and not added.has(r):
				added[r] = true
				_anims.append({"id": r, "label": _format_dragon_label(r)})
	for r: String in raw_list:
		if r.to_lower() == "reset":
			continue
		if not added.has(r):
			added[r] = true
			_anims.append({"id": r, "label": _format_dragon_label(r)})

func get_animations() -> Array[Dictionary]:
	return _anims

func get_active_animation() -> String:
	return active_anim

func get_fire_mode() -> String:
	return fire_mode

func get_is_paused() -> bool:
	return is_paused

func set_pedestal_visible(show_p: bool) -> void:
	if is_instance_valid(_pedestal):
		_pedestal.visible = show_p

func set_showcase_visible(show_d: bool) -> void:
	visible = show_d
	if not show_d:
		set_pedestal_visible(false)

func play_animation(anim_name: String) -> void:
	if _anim_player == null:
		return
	if active_anim == anim_name and not is_paused and _anim_player.is_playing() and _anim_player.current_animation == anim_name:
		return
	if _anim_player.has_animation(anim_name):
		var anim_res: Animation = _anim_player.get_animation(anim_name)
		if anim_res != null:
			anim_res.loop_mode = Animation.LOOP_LINEAR
		is_paused = false
		active_anim = anim_name
		_anim_player.play(anim_name, 0.06)
		_anim_player.advance(0.01)
		_apply_fire_override()

func set_fire_mode(mode: String) -> void:
	if mode == "auto" or mode == "on" or mode == "off":
		fire_mode = mode
		_apply_fire_override()

func toggle_pause() -> bool:
	is_paused = not is_paused
	return is_paused

func set_paused(p: bool) -> void:
	is_paused = p

func _apply_fire_override() -> void:
	if _fire_nodes.is_empty():
		return
	if fire_mode == "on":
		var pulse_x: float = 1.02 + sin(_time * 22.0) * 0.14
		var pulse_yz: float = 1.00 + cos(_time * 18.0) * 0.12
		for idx: int in range(_fire_nodes.size()):
			var fn: Node3D = _fire_nodes[idx]
			if is_instance_valid(fn):
				var f_scale: float = 1.0 - float(idx) * 0.04
				fn.visible = true
				fn.scale = Vector3(pulse_x * f_scale, pulse_yz * f_scale, pulse_yz * f_scale)
				fn.rotation.x = _time * (4.0 + float(idx) * 2.2)
	elif fire_mode == "off":
		for fn: Node3D in _fire_nodes:
			if is_instance_valid(fn):
				fn.scale = Vector3(0.0001, 0.0001, 0.0001)
	else:
		for fn: Node3D in _fire_nodes:
			if is_instance_valid(fn):
				fn.visible = true

func _process(delta: float) -> void:
	if not visible or not _is_loaded:
		return
	var dt: float = minf(delta, 0.05)
	_time += dt

	# Gentle showcase presentation turn toward camera + subtle hover sway
	if is_instance_valid(_pivot):
		_pivot.rotation.y = sin(_time * 0.65) * 0.22
	if is_instance_valid(_pedestal_ring) and _pedestal.visible:
		_pedestal_ring.rotation.z = _time * 0.8

	if _anim_player != null:
		if not is_paused:
			_anim_player.advance(dt)
		_apply_fire_override()
