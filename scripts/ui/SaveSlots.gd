class_name SaveSlots
extends RefCounted

# Miejsca na partie w user://saves (spec 27). Każda partia zapisuje się sama i tylko we własnym miejscu.

const COUNT := 3
const FORMAT := 1	# podnieś, gdy starszych zapisów nie da się już wczytać; mniejszy numer jest wtedy odrzucany
const DEFAULT_DIRECTORY := "user://saves"
const DAMAGED := "Zapis jest uszkodzony."
const OTHER_VERSION := "Zapis pochodzi z innej wersji gry."

static var directory_override: String = ""	# testy: własny katalog
static var current: int = -1	# miejsce trwającej partii; -1 = partia się nie zapisuje
static var last_save_ok: bool = true
static var restored_extras: Dictionary = {}	# stan interfejsu wczytanej partii; odbiera go MainShell

# "" = nie czytaj i nie zapisuj niczego, tak jak w UserSettings.
static func directory() -> String:
	if directory_override != "":
		return directory_override
	return "" if UserSettings.tool_run() else DEFAULT_DIRECTORY

static func path(slot: int) -> String:
	return "%s/slot_%d.save" % [directory(), slot + 1]

static func is_used(slot: int) -> bool:
	return directory() != "" and FileAccess.file_exists(path(slot))

static func any_used() -> bool:
	return range(COUNT).any(is_used)

# Pierwsze puste miejsce; -1 = nie ma.
static func first_free() -> int:
	for slot in COUNT:
		if not is_used(slot):
			return slot
	return -1

static func begin(slot: int, extras: Dictionary = {}) -> void:
	current = slot if directory() != "" else -1
	last_save_ok = true
	restored_extras = extras

static func leave() -> void:
	current = -1
	restored_extras = {}

# Czy wyjście z gry niczego nie skasuje.
static func is_safe() -> bool:
	return current != -1 and last_save_ok

static func save_current(state: Node, extras: Dictionary) -> bool:
	if current == -1:
		return false
	var player: Religion = state.get_player_religion()
	var encoded := SaveManager.new().to_data(state)
	# Przeglądarka bez trwałej pamięci przyjmie plik, ale zgubi go z zamknięciem karty.
	last_save_ok = not encoded.is_empty() and OS.is_userfs_persistent() and _write(current, {
		"format": FORMAT,
		"game_version": ProjectSettings.get_setting(UIConstants.VERSION_SETTING, ""),
		"religion": player.display_name,
		"turn": state.current_turn,
		"saved_at": Time.get_unix_time_from_system(),
		"extras": extras,
		"state": encoded})
	return last_save_ok

# {} = puste miejsce | {"error"} | {"religion", "turn", "saved_at"}
static func info(slot: int) -> Dictionary:
	if not is_used(slot):
		return {}
	var data := _read(slot)
	if data.has("error"):
		return data
	return {"religion": data["religion"], "turn": data["turn"], "saved_at": data["saved_at"]}

# Wczytuje partię do target. "" = udało się, inaczej powód; wtedy target zostaje bez zmian.
static func load_into(target: Node, slot: int) -> String:
	var data := _read(slot)
	if data.has("error"):
		return data["error"]
	var manager := SaveManager.new()
	var loaded := manager.from_data(data["state"])
	if loaded == null:
		return OTHER_VERSION	# suma kontrolna się zgadza, więc plik jest cały
	manager.copy_into(target, loaded)
	loaded.free()
	begin(slot, data["extras"])
	return ""

static func erase(slot: int) -> void:
	if not is_used(slot):
		return
	# W przeglądarce trwałą pamięć odświeża dopiero zamknięcie pliku otwartego do zapisu, a nie samo usunięcie.
	var file := FileAccess.open(path(slot), FileAccess.WRITE)
	if file != null:
		file.close()
	DirAccess.remove_absolute(path(slot))

# Suma kontrolna i zamiana gotowego pliku: przerwany zapis nie psuje poprzedniego.
static func _write(slot: int, data: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(directory())
	var bytes := var_to_bytes(data)
	var temporary := path(slot) + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		push_warning("Nie udało się zapisać partii: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_64(hash(bytes))
	file.store_buffer(bytes)
	file.flush()
	var error := file.get_error()
	file.close()
	if error == OK and not _is_whole(temporary, bytes):	# np. pełny dysk
		error = ERR_FILE_CANT_WRITE
	if error == OK:
		error = DirAccess.rename_absolute(temporary, path(slot))
	if error != OK:
		push_warning("Nie udało się zapisać partii: %s" % error_string(error))
	return error == OK

static func _is_whole(file_path: String, bytes: PackedByteArray) -> bool:
	var written := FileAccess.get_file_as_bytes(file_path)
	return written.size() == bytes.size() + 8 and written.slice(8) == bytes

static func _read(slot: int) -> Dictionary:
	var file := FileAccess.open(path(slot), FileAccess.READ)
	if file == null or file.get_length() <= 8:
		return {"error": DAMAGED}
	var expected := file.get_64()
	var bytes := file.get_buffer(file.get_length() - 8)
	if hash(bytes) != expected:
		return {"error": DAMAGED}
	var data: Variant = bytes_to_var(bytes)	# bez obiektów, więc plik nie uruchomi kodu
	if not data is Dictionary:
		return {"error": DAMAGED}
	if data.get("format") != FORMAT:
		return {"error": OTHER_VERSION}
	for key: String in ["religion", "turn", "saved_at", "extras", "state"]:
		if not data.has(key):
			return {"error": DAMAGED}
	return data if data["extras"] is Dictionary and data["state"] is Dictionary else {"error": DAMAGED}
