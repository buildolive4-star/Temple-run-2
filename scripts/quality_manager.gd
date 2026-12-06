extends Node

var shadow_distance: float = 85.0
var preserve_hero_quality: bool = true
var config_data: Dictionary = {}

func _ready() -> void:
	_purge_stale_shader_cache()
	var path: String = "res://smart_asset_config.json"
	if FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(parsed) == TYPE_DICTIONARY:
			config_data = parsed

func _purge_stale_shader_cache() -> void:
	# Clean up any leftover GLES3 shader binary blobs from previous installs
	var dirs_to_clean: Array[String] = ["user://shader_cache", "user://vulkan"]
	for d_path: String in dirs_to_clean:
		_remove_dir_recursive(d_path)

func _remove_dir_recursive(path: String) -> void:
	var dir: DirAccess = DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while entry != "":
		if entry != "." and entry != "..":
			var child_path: String = path.path_join(entry)
			if dir.current_is_dir():
				_remove_dir_recursive(child_path)
			else:
				dir.remove(entry)
		entry = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func set_shadow_distance(dist: float) -> void:
	shadow_distance = dist
	for light: Node in get_tree().get_nodes_in_group("sun_lights"):
		if light is DirectionalLight3D:
			(light as DirectionalLight3D).directional_shadow_max_distance = dist
