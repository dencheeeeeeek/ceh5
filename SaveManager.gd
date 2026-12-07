extends Node

const LEVELS_FILE := "user://levels.json"
const PROGRESS_CFG := "user://progress.cfg"
const DEFAULT_LEVELS_FILE := "res://levels.json"
var DEBUG := OS.is_debug_build()

const FALLBACK_LEVELS := {
	"levels": [
		{ "id": 1, "scene_path": "res://scene/Level1.tscn", "stars_earned": 0, "grid_columns": 7, "total_cells": 28 },
		{ "id": 2, "scene_path": "res://scene/Level2.tscn", "stars_earned": 0, "grid_columns": 7, "total_cells": 35 },
		{ "id": 3, "scene_path": "res://scene/Level3.tscn", "stars_earned": 0, "grid_columns": 7, "total_cells": 35 },
		{ "id": 4, "scene_path": "res://scene/Level4.tscn", "stars_earned": 0, "grid_columns": 7, "total_cells": 35 },
		{ "id": 5, "scene_path": "res://scene/Level5.tscn", "stars_earned": 0, "grid_columns": 7, "total_cells": 35 }
	]
}

var _cache: Dictionary = {}

func _ready():
	print("--- [SaveManager] INIT ---")
	print("[SaveManager] USER PATH: ", ProjectSettings.globalize_path("user://"))
	ensure_levels_file_exists()
	_cache = _read_levels_from_disk()
	_sync_from_cfg()
	_write_all(_cache)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_EXIT_TREE:
		if not _cache.is_empty():
			_write_all(_cache)

func _load_default_levels() -> Dictionary:
	if FileAccess.file_exists(DEFAULT_LEVELS_FILE):
		var f := FileAccess.open(DEFAULT_LEVELS_FILE, FileAccess.READ)
		if f:
			var parsed = JSON.parse_string(f.get_as_text())
			f.close()
			if parsed is Dictionary and parsed.has("levels") and parsed["levels"] is Array:
				return parsed
	return FALLBACK_LEVELS.duplicate(true)

func ensure_levels_file_exists():
	var default_data := _load_default_levels()
	if not FileAccess.file_exists(LEVELS_FILE):
		_write_json(LEVELS_FILE, default_data)
		return

	var current_data := _read_levels_from_disk()
	if current_data.is_empty() or not current_data.has("levels") or not (current_data["levels"] is Array):
		_write_json(LEVELS_FILE, default_data)
		return

	var existing_ids := {}
	for lvl in current_data["levels"]:
		if lvl is Dictionary and lvl.has("id"):
			existing_ids[int(lvl["id"])] = true

	var added := false
	for def_lvl in default_data["levels"]:
		if def_lvl is Dictionary and def_lvl.has("id"):
			var def_id := int(def_lvl["id"])
			if not existing_ids.has(def_id):
				current_data["levels"].append(def_lvl.duplicate(true))
				added = true

	if added:
		_write_json(LEVELS_FILE, current_data)

func _read_levels_from_disk() -> Dictionary:
	if not FileAccess.file_exists(LEVELS_FILE):
		return FALLBACK_LEVELS.duplicate(true)

	var f := FileAccess.open(LEVELS_FILE, FileAccess.READ)
	if not f:
		return FALLBACK_LEVELS.duplicate(true)

	var text := f.get_as_text()
	f.close()

	var data = JSON.parse_string(text)
	if data == null or not (data is Dictionary) or not data.has("levels") or not (data["levels"] is Array):
		return FALLBACK_LEVELS.duplicate(true)

	return data

func _sync_from_cfg() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PROGRESS_CFG) != OK:
		return
	if not _cache.has("levels") or not (_cache["levels"] is Array):
		return

	for level in _cache["levels"]:
		if level is Dictionary and level.has("id"):
			var lid := int(level["id"])
			var cfg_stars := int(cfg.get_value("stars", str(lid), level.get("stars_earned", 0)))
			var cur_stars := int(level.get("stars_earned", 0))
			if cfg_stars > cur_stars:
				level["stars_earned"] = cfg_stars

func _write_json(path: String, data: Dictionary) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if not f:
		push_error("[SaveManager] Не удалось открыть для записи: " + path)
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.flush()
	f.close()
	return true

func _write_cfg(data: Dictionary) -> void:
	var cfg := ConfigFile.new()
	if data.has("levels") and data["levels"] is Array:
		for level in data["levels"]:
			if level is Dictionary and level.has("id"):
				var lid := str(int(level["id"]))
				var stars := int(level.get("stars_earned", 0))
				cfg.set_value("stars", lid, stars)
	cfg.save(PROGRESS_CFG)

func _write_all(data: Dictionary) -> void:
	_write_json(LEVELS_FILE, data)
	_write_cfg(data)

func read_levels() -> Dictionary:
	if _cache.is_empty():
		_cache = _read_levels_from_disk()
		_sync_from_cfg()
	return _cache

func write_levels(data: Dictionary) -> bool:
	_cache = data
	_write_cfg(_cache)
	return _write_json(LEVELS_FILE, _cache)

func get_stars(level_id: int) -> int:
	var data := read_levels()
	if not data.has("levels") or not (data["levels"] is Array):
		return 0
	for level in data["levels"]:
		if level is Dictionary and int(level.get("id", -1)) == level_id:
			return int(level.get("stars_earned", 0))
	return 0

func set_stars(level_id: int, stars: int) -> void:
	var data := read_levels()
	if not data.has("levels") or not (data["levels"] is Array):
		return

	var updated := false
	for level in data["levels"]:
		if level is Dictionary and int(level.get("id", -1)) == level_id:
			var current := int(level.get("stars_earned", 0))
			if stars > current:
				level["stars_earned"] = stars
				updated = true
			break

	if updated:
		_cache = data
		_write_all(_cache)
		if DEBUG:
			print("[SaveManager] Сохранён прогресс уровня ", level_id, ": ", stars, " звёзд")
