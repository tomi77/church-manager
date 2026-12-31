extends GutTest

# Dźwięki (spec 23, etap 9c-2). W testach autoload tylko zapamiętuje, co by zagrał.

const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const InputGuard := preload("res://tests/ui/input_guard.gd")
const SoundsScript := preload("res://scripts/ui/Sounds.gd")
const PATH := "user://test_sounds_settings.cfg"
const MAX_TOTAL_BYTES := 1000000
const EDGE := 200	# najwyższa próbka na brzegu, z 32767

var _shell: MainShell
var _state: Node

func before_each() -> void:
	_reset()

func after_each() -> void:
	_reset()

func _reset() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	UserSettings.path_override = ""
	Sounds.reload()
	Sounds.last_played = ""
	Sounds.play_count = 0

func _new_state(religion_id: String) -> Node:
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	var state: Node = GameStateScript.new()
	add_child_autofree(state)
	state.initialize(religion_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	RelationLoader.apply_from_file(state, "res://data/relations_historical.json")
	return state

func _start(religion_id: String = "slavic_paganism") -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	add_child_autofree(viewport)
	_state = _new_state(religion_id)
	_shell = MainShellScene.instantiate()
	viewport.add_child(_shell)
	_shell.bind_state(_state)
	await _settle()
	_forget()

func _settle() -> void:
	for i in 4:
		await get_tree().process_frame

func _forget() -> void:
	Sounds.last_played = ""
	Sounds.play_count = 0

func _click(control: Control) -> void:
	var at := control.get_global_rect().get_center()
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		control.get_viewport().push_input(event, true)

func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		_shell.get_viewport().push_input(event, true)

func _event(kind: String, from_id: String, to_id: String) -> Dictionary:
	return {"kind": kind, "from_id": from_id, "to_id": to_id, "province_id": "", "amount": 0, "third_id": "", "turn": 1}

# --- wybór dźwięku ---

func test_every_kind_of_event_has_its_sound() -> void:
	var cases: Array = [
		["turn_end", []],
		["war", [_event("war_declared", "islam", "me")]],
		["turn_end", [_event("war_declared", "me", "islam")]],
		["turn_end", [_event("war_declared", "islam", "coptic_christianity")]],
		["disaster", [_event("disaster_started", "me", "")]],
		["disaster", [_event("plague_spread", "me", "islam")]],
		["turn_end", [_event("plague_spread", "islam", "me")]],
		["turn_end", [_event("disaster_losses", "me", "")]],
		["turn_end", [_event("disaster_ended", "me", "")]],
		["conversion", [_event("converted", "me", "islam")]],
		["conversion", [_event("converted", "islam", "me")]],
		["turn_end", [_event("converted", "islam", "coptic_christianity")]],
		# Pierwszeństwo: wojna, kataklizm, nawrócenie.
		["war", [_event("converted", "me", "islam"), _event("disaster_started", "me", ""), _event("war_declared", "islam", "me")]],
		["disaster", [_event("converted", "me", "islam"), _event("disaster_started", "me", "")]],
	]
	for case: Array in cases:
		assert_eq(Sounds.turn_sound(case[1], "me"), case[0], str(case[1]))

func test_the_end_of_the_game_has_two_sounds() -> void:
	var state := _new_state("islam")
	assert_eq(Sounds.end_sound(state), "")
	state.game_outcome = GameOutcome.new()
	state.game_outcome.winner_id = "islam"
	assert_eq(Sounds.end_sound(state), "victory")
	state.game_outcome.winner_id = "zoroastrianism"
	assert_eq(Sounds.end_sound(state), "defeat")
	state.game_outcome = null
	state.get_player_religion().defeated_at_turn = 3
	assert_eq(Sounds.end_sound(state), "defeat")

func test_only_the_players_own_war_counts_as_started() -> void:
	assert_true(Sounds.started_war([_event("war_declared", "me", "islam")], "me"))
	assert_true(Sounds.started_war([_event("support_given", "me", "islam")], "me"), "dołączenie do cudzej wojny")
	assert_false(Sounds.started_war([_event("war_declared", "islam", "me"), _event("support_given", "islam", "me")], "me"))

# --- odtwarzanie ---

func test_an_action_sound_replaces_the_click_of_the_same_frame() -> void:
	for order: Array in [["click", "war"], ["war", "click"]]:
		_forget()
		for sound: String in order:
			Sounds.play(sound)
		await _settle()
		assert_eq([Sounds.last_played, Sounds.play_count], ["war", 1], str(order))
	assert_ne(Sounds.channel("click"), Sounds.channel("war"), "następne kliknięcie nie urywa zdarzenia")

func test_a_button_added_during_the_game_clicks_and_a_disabled_one_is_silent() -> void:
	await _start()
	var button := Button.new()
	button.size = Vector2(100, 40)
	button.position = Vector2(600, 300)
	_shell.add_child(button)
	await _settle()
	_click(button)
	await _settle()
	assert_eq([Sounds.last_played, Sounds.play_count], ["click", 1])
	_forget()
	button.disabled = true
	_click(button)
	await _settle()
	assert_eq(Sounds.play_count, 0)

# Scena główna jest w drzewie, zanim autoload jest gotowy.
func test_a_button_that_was_there_first_clicks_too() -> void:
	var button := Button.new()
	add_child_autofree(button)
	var late: Node = SoundsScript.new()
	add_child_autofree(late)
	button.pressed.emit()
	await _settle()
	assert_eq([late.last_played, late.play_count], ["click", 1])

func test_mute_and_zero_volume_are_silence() -> void:
	Sounds.set_muted(true)
	Sounds.play("war")
	await _settle()
	assert_eq(Sounds.play_count, 0)
	Sounds.set_muted(false)
	Sounds.set_volume(0)
	Sounds.play("war")
	await _settle()
	assert_eq(Sounds.play_count, 0)
	assert_true(is_finite(Sounds.channel("war").volume_db))
	Sounds.set_volume(50)
	Sounds.play("war")
	await _settle()
	assert_eq(Sounds.play_count, 1)
	assert_almost_eq(Sounds.channel("war").volume_db, linear_to_db(0.5), 0.001)

func test_settings_come_back_after_loading_again() -> void:
	UserSettings.path_override = PATH
	Sounds.reload()
	Sounds.set_volume(35)
	Sounds.set_muted(true)
	Sounds.volume = UserSettings.DEFAULT_VOLUME
	Sounds.muted = false
	Sounds.reload()
	assert_eq([Sounds.volume, Sounds.muted], [35, true])
	assert_true(UserSettings.load_settings().show_welcome, "zapis dźwięku nie rusza okna powitalnego")

# --- w grze ---

func test_ending_a_turn_plays_one_sound() -> void:
	await _start()
	_click(_shell.get_node("%Header").get_node("%EndTurnButton"))
	await _settle()
	assert_eq([Sounds.last_played, Sounds.play_count], ["turn_end", 1])

func test_the_game_end_sounds_once() -> void:
	await _start("islam")
	_state.game_outcome = GameOutcome.new()
	_state.game_outcome.winner_id = "islam"
	_shell.refresh()
	await _settle()
	assert_eq(Sounds.last_played, "victory")
	_shell.refresh()
	await _settle()
	assert_eq(Sounds.play_count, 1)

func test_a_turn_that_ends_the_game_plays_only_the_end() -> void:
	await _start("islam")
	_state.current_turn = VictoryManager.TURN_LIMIT - 1
	_click(_shell.get_node("%Header").get_node("%EndTurnButton"))
	await _settle()
	assert_not_null(_state.game_outcome)
	assert_eq([Sounds.last_played, Sounds.play_count], [Sounds.end_sound(_state), 1])

func test_a_defeat_outside_a_turn_sounds_too() -> void:
	await _start("islam")
	_state.get_player_religion().defeated_at_turn = 1
	_shell.refresh()
	await _settle()
	assert_eq(Sounds.last_played, "defeat")
	_forget()
	_state.game_outcome = GameOutcome.new()
	_shell.refresh()
	await _settle()
	assert_eq(Sounds.play_count, 0, "koniec gry gra raz")

# Klik w przycisk powłoki, który robi to, co dana droga wypowiedzenia albo dołączenia.
func test_the_players_war_sounds_at_once() -> void:
	await _start()
	_state.get_player_religion().prestige = 1000
	var actions: ProvinceActions = _open_province("tracja")
	actions._execute_war("eastern_christianity", "border_dispute")
	await _settle()
	assert_eq([Sounds.last_played, Sounds.play_count], ["war", 1])
	_forget()
	_shell.refresh()
	await _settle()
	assert_eq(Sounds.play_count, 0, "drugi raz nie gra")

func test_a_war_from_the_world_window_sounds() -> void:
	await _start("islam")
	var player: Religion = _state.get_player_religion()
	player.prestige = 1000
	player.interdict_grievance_from_id = "zoroastrianism"
	player.interdict_grievance_until = 99
	_shell.set_current_tab("world")
	var panel: ActionPanel = _shell.get_node("%WorldTab").get_node("%ActionPanel")
	panel.target_id = "zoroastrianism"
	panel._pending_action = "rewanz"
	panel._execute_pending()
	await _settle()
	assert_false(_state.active_wars.is_empty(), "warunek testu: wojna wybuchła")
	assert_eq(Sounds.last_played, "war")

func test_joining_someone_elses_war_sounds() -> void:
	await _start("islam")
	var war := WarManager.new().declare_war("zoroastrianism", "eastern_christianity", "border_dispute", _state)
	_state.turn_events.clear()
	SupportManager.new().add(_state, war, "islam", "eastern_christianity", true)
	_shell._on_war_decision_resolved()
	await _settle()
	assert_eq(Sounds.last_played, "war")

func test_the_players_battle_sounds() -> void:
	for won: bool in [true, false]:
		await _start()
		var war := WarManager.new().declare_war("slavic_paganism", "eastern_christianity", "border_dispute", _state)
		war.state = "BATTLING"
		_state.get_player_religion().prestige = 100000000 if won else 100
		if not won:
			_state.get_religion("eastern_christianity").prestige = 100000000
		var actions: ProvinceActions = _open_province("tracja")
		InputGuard.expire(actions)
		_shell._on_world_state_changed()	# wypowiedzenie już wybrzmiało
		await _settle()
		seed(1)
		_forget()
		actions._on_attack_pressed()
		await _settle()
		assert_eq(war.battles_won, 1 if won else 0, "warunek testu")
		assert_eq(Sounds.last_played, "battle_won" if won else "battle_lost")

func _open_province(province_id: String) -> ProvinceActions:
	var tab: MapTab = _shell.get_node("%MapTab")
	tab.open_province(province_id)
	return tab.get_node("%DetailPanel").get_node("%Actions")

# --- menu gry ---

func test_the_menu_sets_the_volume_with_mouse_and_keyboard() -> void:
	UserSettings.path_override = PATH
	Sounds.reload()
	var settings := UserSettings.load_settings()
	settings.show_welcome = false
	settings.save()
	await _start("islam")
	_shell._open_menu()
	await _settle()
	var slider: HSlider = _shell._menu.get_node("%VolumeSlider")
	var mute: CheckBox = _shell._menu.get_node("%MuteCheck")
	assert_eq(int(slider.value), UserSettings.DEFAULT_VOLUME)
	assert_false(mute.button_pressed)
	for i in 6:
		if _shell.get_viewport().gui_get_focus_owner() == slider:
			break
		_key(KEY_DOWN)
	assert_eq(_shell.get_viewport().gui_get_focus_owner(), slider, "strzałka w dół dochodzi do suwaka")
	_forget()
	_key(KEY_LEFT)
	await _settle()
	var expected := UserSettings.DEFAULT_VOLUME - int(slider.step)
	assert_eq([Sounds.volume, UserSettings.load_settings().volume], [expected, expected])
	assert_eq(Sounds.last_played, SoundsScript.SAMPLE, "próbka po zmianie strzałką")
	assert_string_contains(_shell._menu.get_node("%VolumeLabel").text, "%d%%" % expected)
	_key(KEY_DOWN)
	assert_eq(_shell.get_viewport().gui_get_focus_owner(), mute)
	_key(KEY_UP)
	assert_eq(_shell.get_viewport().gui_get_focus_owner(), slider)
	_forget()
	var rect := slider.get_global_rect()
	var at := Vector2(rect.position.x + rect.size.x * 0.25, rect.get_center().y)
	var down := InputEventMouseButton.new()
	down.position = at
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	_shell.get_viewport().push_input(down, true)
	await _settle()
	assert_eq(Sounds.play_count, 0, "w czasie przeciągania nie gra")
	assert_eq(Sounds.volume, int(slider.value), "działa od razu")
	var up: InputEventMouseButton = down.duplicate()
	up.pressed = false
	_shell.get_viewport().push_input(up, true)
	await _settle()
	assert_eq(Sounds.play_count, 1, "próbka po puszczeniu")
	assert_eq(UserSettings.load_settings().volume, int(slider.value))
	_click(mute)
	await _settle()
	assert_true(Sounds.muted)
	assert_true(UserSettings.load_settings().muted)
	assert_true(Rect2(0, 0, 1280, 720).encloses(_shell._menu.get_node("Center/Panel").get_global_rect()))

# --- pliki ---

func test_the_files_are_short_mono_16_bit_without_clicks_at_the_ends() -> void:
	var total := 0
	for sound: String in SoundsScript.NAMES:
		var path := "res://assets/audio/%s.wav" % sound
		assert_not_null(load(path), sound)
		var bytes := FileAccess.get_file_as_bytes(path)
		total += bytes.size()
		assert_eq(bytes.slice(0, 4).get_string_from_ascii(), "RIFF", sound)
		assert_eq([bytes.decode_u16(22), bytes.decode_u32(24), bytes.decode_u16(34)], [1, 22050, 16], sound)
		assert_lt(absi(bytes.decode_s16(44)), EDGE, sound + ": początek")
		assert_lt(absi(bytes.decode_s16(bytes.size() - 2)), EDGE, sound + ": koniec")
	assert_eq(SoundsScript.NAMES.size(), 9)
	assert_lt(total, MAX_TOTAL_BYTES)
