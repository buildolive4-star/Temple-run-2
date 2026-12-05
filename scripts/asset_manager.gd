extends Node

const SEARCH_DIRS: Array[String] = ["res://processed/models", "res://Asset"]
const GENERATED_LOD_DIR: String = "res://generated/lod"

var library_index: Dictionary = {}

func _ready() -> void:
	refresh_library_index()

func refresh_library_index() -> void:
	library_index.clear()
	for dir_path: String in SEARCH_DIRS:
		var dir: DirAccess = DirAccess.open(dir_path)
		if dir == null:
			continue
		dir.list_dir_begin()
		var file_name: String = dir.get_next()
		while file_name != "":
			if not dir.current_is_dir() and (file_name.ends_with(".glb") or file_name.ends_with(".gltf")):
				var key: String = file_name.get_basename()
				if not library_index.has(key):
					library_index[key] = {
						"lod0": dir_path + "/" + file_name,
						"lod1": GENERATED_LOD_DIR + "/" + key + "_lod1.glb",
						"lod2": GENERATED_LOD_DIR + "/" + key + "_lod2.glb"
					}
			file_name = dir.get_next()
		dir.list_dir_end()
