extends GutTest

# Zapisywane ustawienia (spec 23, etap 9c-2). Testy piszą tylko do własnego pliku.

const PATH := "user://test_user_settings.cfg"

func before_each() -> void:
	_remove()
	UserSettings.path_override = PATH

func after_each() -> void:
	UserSettings.path_override = ""
	_remove()

func _remove() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)

func _write(text: String) -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func _values(settings: UserSettings) -> Array:
	return [settings.show_welcome, settings.volume, settings.muted]

func _defaults() -> Array:
	return [true, UserSettings.DEFAULT_VOLUME, false]

func test_no_file_gives_the_defaults() -> void:
	assert_eq(_values(UserSettings.load_settings()), _defaults())

func test_saved_values_come_back() -> void:
	var settings := UserSettings.load_settings()
	settings.show_welcome = false
	settings.volume = UserSettings.MIN_VOLUME
	settings.muted = true
	settings.save()
	assert_eq(_values(UserSettings.load_settings()), [false, UserSettings.MIN_VOLUME, true])

func test_a_broken_file_gives_the_defaults_without_an_error() -> void:
	for text: String in ["[settings\nvolume=", "to nie jest plik ustawień = [", "\u0001\u0002"]:
		_write(text)
		assert_eq(_values(UserSettings.load_settings()), _defaults(), text)
	assert_true(Engine.print_error_messages, "drukowanie błędów wraca")

func test_a_wrong_type_or_out_of_range_value_gives_its_default() -> void:
	for volume: String in ["\"głośno\"", "50.5", str(UserSettings.MAX_VOLUME + 1), str(UserSettings.MIN_VOLUME - 1)]:
		_write("[settings]\nshow_welcome=\"nie\"\nvolume=%s\nmuted=1\n" % volume)
		assert_eq(_values(UserSettings.load_settings()), _defaults(), volume)
	_write("[settings]\nshow_welcome=\"nie\"\nvolume=%d\n" % UserSettings.MAX_VOLUME)
	assert_eq(_values(UserSettings.load_settings()), [true, UserSettings.MAX_VOLUME, false], "dobra wartość zostaje")

# Ten jeden mechanizm chroni ustawienia gracza przed każdym testem i narzędziem.
func test_tests_and_tools_never_touch_the_players_file() -> void:
	UserSettings.path_override = ""
	assert_eq(UserSettings.file_path(), "")
	var settings := UserSettings.load_settings()
	assert_false(settings.show_welcome, "żadnego okna powitalnego w testach")
	settings.save()	# nic nie zapisuje
	assert_true(UserSettings.is_tool_run(true, PackedStringArray()))
	assert_true(UserSettings.is_tool_run(false, PackedStringArray(["res://addons/gut/gui/GutRunner.tscn"])))
	assert_false(UserSettings.is_tool_run(false, PackedStringArray(["--path", "."])), "zwykła gra zapisuje")
