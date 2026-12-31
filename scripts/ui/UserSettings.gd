class_name UserSettings
extends RefCounted

# Ustawienia gracza zapisywane w user:// (spec 23, etap 9c-2). To nie jest zapis partii.

const DEFAULT_PATH := "user://settings.cfg"
const SECTION := "settings"
const DEFAULT_VOLUME := 70
const MIN_VOLUME := 0
const MAX_VOLUME := 100

static var path_override: String = ""	# testy i zrzuty: własny plik

var show_welcome: bool = true
var volume: int = DEFAULT_VOLUME
var muted: bool = false

# "" = nie czytaj i nie zapisuj niczego. Testy i skrypty z tools/ startują z -s, czyli z własną pętlą główną
# (panel GUT w edytorze uruchamia scenę z addons/gut), więc nie dotkną ustawień gracza, choćby o tym zapomniały.
static func file_path() -> String:
	if path_override != "":
		return path_override
	return "" if tool_run() else DEFAULT_PATH

static func tool_run() -> bool:
	var loop := Engine.get_main_loop()
	return is_tool_run(loop != null and loop.get_script() != null, OS.get_cmdline_args())

static func is_tool_run(scripted_loop: bool, args: PackedStringArray) -> bool:
	return scripted_loop or Array(args).any(func(arg: String) -> bool: return "addons/gut" in arg)

# „Nie pokazuj w następnych partiach” wyłącza też samoczynne pojawianie się listy „Pierwsze kroki”. Bez pliku
# (testy) lista jest, choć okna powitalnego nie ma.
static func first_steps_hidden() -> bool:
	return file_path() != "" and not load_settings().show_welcome

# Brak pliku, uszkodzony plik i zła wartość dają wartości domyślne. Bez pliku (testy) nie ma też okna powitalnego.
static func load_settings() -> UserSettings:
	var settings := UserSettings.new()
	var from := file_path()
	if from == "":
		settings.show_welcome = false
		return settings
	var file := ConfigFile.new()
	if not FileAccess.file_exists(from):
		return settings
	# Uszkodzony plik to nie błąd gry, a ConfigFile sam by go zgłosił.
	var printing := Engine.print_error_messages
	Engine.print_error_messages = false
	var error := file.load(from)
	Engine.print_error_messages = printing
	if error != OK:
		return settings
	var welcome: Variant = file.get_value(SECTION, "show_welcome", settings.show_welcome)
	if welcome is bool:
		settings.show_welcome = welcome
	var level: Variant = file.get_value(SECTION, "volume", settings.volume)
	if level is int and level >= MIN_VOLUME and level <= MAX_VOLUME:
		settings.volume = level
	var silent: Variant = file.get_value(SECTION, "muted", settings.muted)
	if silent is bool:
		settings.muted = silent
	return settings

func save() -> void:
	var to := file_path()
	if to == "":
		return
	var file := ConfigFile.new()
	file.set_value(SECTION, "show_welcome", show_welcome)
	file.set_value(SECTION, "volume", clampi(volume, MIN_VOLUME, MAX_VOLUME))
	file.set_value(SECTION, "muted", muted)
	var error := file.save(to)
	if error != OK:
		push_warning("Nie udało się zapisać ustawień: %s" % error_string(error))
