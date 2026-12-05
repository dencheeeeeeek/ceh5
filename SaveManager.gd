extends Node

const LEVELS_FILE = "user://levels.json"
const DEFAULT_LEVELS_FILE = "res://levels.json"
var DEBUG := OS.is_debug_build()

func _ready():
	print("--- [SaveManager] INIT ---")
	print("[SaveManager] USER PATH: ", ProjectSettings.globalize_path("user://"))
	ensure_levels_file_exists()
	print("[SaveManager] Файл существует: ", FileAccess.file_exists(LEVELS_FILE))

func ensure_levels_file_exists():
	# 1. Если файл уже есть — НЕ ТРОГАЕМ
	if FileAccess.file_exists(LEVELS_FILE):
		if DEBUG: print("[SaveManager] user://levels.json уже существует. Пропускаем ensure.")
		return
		
	if DEBUG: print("[SaveManager] user://levels.json не найден. Копирую из res://...")
	
	# 2. Проверяем наличие дефолтного файла
	if not FileAccess.file_exists(DEFAULT_LEVELS_FILE):
		push_error("[SaveManager] ОШИБКА: res://levels.json не найден в .pck! Проверь экспорт.")
		return
		
	# 3. Копируем
	var default_file = FileAccess.open(DEFAULT_LEVELS_FILE, FileAccess.READ)
	if default_file:
		var content = default_file.get_as_text()
		default_file.close()
		
		var new_file = FileAccess.open(LEVELS_FILE, FileAccess.WRITE)
		if new_file:
			new_file.store_string(content)
			new_file.close()
			if DEBUG: print("[SaveManager] Файл user://levels.json успешно создан.")
		else:
			push_error("[SaveManager] Не удалось открыть user://levels.json для записи!")
	else:
		push_error("[SaveManager] Не удалось прочитать res://levels.json!")

func read_levels() -> Dictionary:
	if not FileAccess.file_exists(LEVELS_FILE):
		if DEBUG: print("[SaveManager] read_levels: файла нет, вызываю ensure...")
		ensure_levels_file_exists()
		
	if not FileAccess.file_exists(LEVELS_FILE):
		push_error("[SaveManager] read_levels: файл так и не появился!")
		return {}
		
	var file = FileAccess.open(LEVELS_FILE, FileAccess.READ)
	if not file:
		push_error("[SaveManager] read_levels: не удалось открыть файл для чтения!")
		return {}
		
	var text = file.get_as_text()
	file.close()
	
	var data = JSON.parse_string(text)
	if data == null:
		push_error("[SaveManager] read_levels: Ошибка парсинга JSON!")
		return {}
		
	if DEBUG: print("[SaveManager] read_levels SUCCESS. Данные: ", data)
	return data

func write_levels(data: Dictionary) -> bool:
	var file = FileAccess.open(LEVELS_FILE, FileAccess.WRITE)
	if not file:
		push_error("[SaveManager] write_levels: не удалось открыть файл для записи!")
		return false
		
	var text = JSON.stringify(data, "\t")
	file.store_string(text)
	file.close() # ОБЯЗАТЕЛЬНО
	if DEBUG: print("[SaveManager] write_levels OK. Размер: ", text.length(), " байт.")
	
	# Проверка на чтение (чтобы убедиться, что записалось)
	var check = FileAccess.open(LEVELS_FILE, FileAccess.READ)
	if check:
		if DEBUG: print("[SaveManager] Проверка записи: ", check.get_as_text().length(), " байт.")
		check.close()
	
	return true

func get_stars(level_id: int) -> int:
	var data = read_levels()
	if data.is_empty() or not "levels" in data: return 0
	
	for level in data["levels"]:
		if int(level["id"]) == level_id:
			return int(level.get("stars_earned", 0))
	return 0

func set_stars(level_id: int, stars: int):
	if DEBUG: print("[SaveManager] set_stars: level=", level_id, ", stars=", stars)
	
	var data = read_levels()
	if data.is_empty() or not "levels" in data: return
	
	var updated = false
	for level in data["levels"]:
		if int(level["id"]) == level_id:
			var current = int(level.get("stars_earned", 0))
			if DEBUG: print("[SaveManager] set_stars: current=", current)
			
			if stars > current:
				level["stars_earned"] = stars
				updated = true
				if DEBUG: print("[SaveManager] set_stars: обновлено до ", stars)
			break
			
	if updated:
		write_levels(data)
	elif DEBUG:
		print("[SaveManager] set_stars: рекорд не побит, запись не требуется.")
