extends Node
# Yüklənmiş ən yeni pck faylını qoşur, sonra oyunu açır. Bu səhnə pck ilə yenilənmir, sadə saxla.

const Updater := preload("res://scripts/version.gd")

func _ready() -> void:
	if not OS.has_feature("editor"):
		var best := Updater.current()
		var best_file := ""
		for f in DirAccess.get_files_at("user://"):
			if f.begins_with("ressam-") and f.ends_with(".pck"):
				var v := f.trim_prefix("ressam-").trim_suffix(".pck")
				if Updater.newer(v, best):
					best = v
					best_file = f
		if best_file != "" and not ProjectSettings.load_resource_pack("user://" + best_file):
			DirAccess.remove_absolute("user://" + best_file)
	get_tree().change_scene_to_file.call_deferred("res://scenes/main.tscn")
