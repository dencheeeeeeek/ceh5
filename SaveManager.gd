extends Node

const LEVELS_FILE = "user://levels.json"
const DEFAULT_LEVELS_FILE = "res://levels.json"

func _ready():
	print("--- SAVEMANAGER INIT ---")
	ensure_levels_file_exists()
	print("USER PATH: ", ProjectSettings.globalize_path("user://"))

func ensure_levels_file_exists():
	if not FileAccess.file_exists(LEVELS_FILE):
		print("ENSURE: user://levels.json не найден, копирую из res://...")
		if FileAccess.file_exists(DEFAULT_LEVELS_FILE):
			var default_file = FileAccess.open(DEFAULT_LEVELS_FILE, FileAccess.READ)
			if default_file:
				var content = default_file.get_as_text()
				default_file.close()
				
				var new_file = FileAccess.open(LEVELS_FILE, FileAccess.WRITE)
				if new_file:
					new_file.store_string(content)
					new_file.close()
					print("ENSURE: Файл успешно создан!")
				else:
					push_error("ENSURE: Не удалось открыть user://levels.json для записи!")
			else:
				push_error("ENSURE: Не удалось прочитать res://levels.json!")
		else:
			push_error("ENSURE: res://levels.json вообще отсутствует в проекте!")

func read_levels() -> Dictionary:
	if not FileAccess.file_exists(LEVELS_FILE):
		print("READ: Файл не существует, вызываю ensure...")
		ensure_levels_file_exists()
		
	if not FileAccess.file_exists(LEVELS_FILE):
		push_error("READ: Файл так и не появился!")
		return {}
		
	var file = FileAccess.open(LEVELS_FILE, FileAccess.READ)
	if not file:
		push_error("READ: Не удалось открыть файл для чтения!")
		return {}
		
	var text = file.get_as_text()
	file.close()
	
	var data = JSON.parse_string(text)
	if data == null:
		push_error("READ: Ошибка парсинга JSON! Текст файла: " + text)
		return {}
		
	print("READ SUCCESS: ", data)
	return data

func write_levels(data: Dictionary) -> bool:
	var file = FileAccess.open(LEVELS_FILE, FileAccess.WRITE)
	if not file:
		push_error("WRITE: Не удалось открыть файл для записи!")
		return false
		
	var text = JSON.stringify(data, "\t")
	file.store_string(text)
	file.close() # ОБЯЗАТЕЛЬНО
	print("WRITE OK: ", ProjectSettings.globalize_path(LEVELS_FILE), " | size: ", text.length())
	return true

func get_stars(level_id: int) -> int:
	var data = read_levels()
	if data.is_empty() or not "levels" in data: return 0
	
	for level in data["levels"]:
		if int(level["id"]) == level_id:
			return int(level.get("stars_earned", 0))
	return 0

func set_stars(level_id: int, stars: int):
	print("SET_STARS: level=", level_id, ", stars=", stars)
	var data = read_levels()
	if data.is_empty() or not "levels" in data: return
	
	var updated = false
	for level in data["levels"]:
		if int(level["id"]) == level_id:
			var current = int(level.get("stars_earned", 0))
			print("SET_STARS: current=", current)
			if stars > current:
				level["stars_earned"] = stars
				updated = true
				print("SET_STARS: updated to ", stars)
			break
			
	if updated:
		write_levels(data)
	else:
		print("SET_STARS: рекорд не побит, запись не требуется.")
