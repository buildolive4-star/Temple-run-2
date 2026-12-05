extends Node

var shadow_distance: float = 85.0
var preserve_hero_quality: bool = true
var config_data: Dictionary = {}

func _ready() -> void:
	var path: String = "res://smart_asset_config.json"
	if FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(parsed) == TYPE_DICTIONARY:
			config_data = parsed

func set_shadow_distance(dist: float) -> void:
	shadow_distance = dist
	for light: Node in get_tree().get_nodes_in_group("sun_lights"):
		if light is DirectionalLight3D:
			(light as DirectionalLight3D).directional_shadow_max_distance = dist
