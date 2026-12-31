extends GutTest

# Spec 27: miejsca na partie, okno „Twoje partie” i zapisywanie w trakcie gry.

const StartMenuScene := preload("res://scenes/ui/StartMenu.tscn")
const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const InputGuard := preload("res://tests/ui/input_guard.gd")
const DIRECTORY := "user://test_saves"

class QuietMenu extends StartMenu:
	var opened: int = 0
	func _open_game() -> void:
		opened += 1
	func _quit_game() -> void:
		pass

class QuietShell extends MainShell:
	var starts: int = 0
	var quits: int = 0
	func _open_start_screen() -> void:
		starts += 1
	func _quit_game() -> void:
		quits += 1

func before_each() -> void:
	SaveSlots.directory_override = DIRECTORY
	_clean()

func after_each() -> void:
	_clean()
	SaveSlots.directory_override = ""
	SaveSlots.leave()
	SaveSlots.last_save_ok = true
	GameState.reset()

func _clean() -> void:
	for slot in SaveSlots.COUNT:
		SaveSlots.erase(slot)
	DirAccess.remove_absolute(DIRECTORY)

func _game(player_id: String, turn: int) -> Node:
	var state: Node = autofree(GameStateScript.new())
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	state.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	RelationLoader.apply_from_file(state, "res://data/relations_historical.json")
	state.current_turn = turn
	return state

func _save_in(slot: int, player_id: String, turn: int, extras: Dictionary = {}) -> void:
	SaveSlots.begin(slot)
	assert_true(SaveSlots.save_current(_game(player_id, turn), extras))
	SaveSlots.leave()

func _add(scene: PackedScene, script: Script) -> Control:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	add_child_autofree(viewport)
	var control: Control = scene.instantiate()
	control.set_script(script)
	viewport.add_child(control)
	await _settle()
	return control

func _settle() -> void:
	for i in 3:
		await get_tree().process_frame

func _press(dialog: SlotsDialog, button: Button) -> void:
	dialog._guard_until_msec = 0
	button.emit_signal("pressed")

func test_slots_are_independent_and_can_be_erased() -> void:
	assert_false(SaveSlots.any_used())
	assert_eq(SaveSlots.first_free(), 0)
	_save_in(0, "islam", 12)
	_save_in(1, "slavic_paganism", 34)
	assert_eq(SaveSlots.first_free(), 2)
	assert_eq(SaveSlots.info(1)["turn"], 34)
	assert_eq(SaveSlots.info(2), {})
	assert_eq(SaveSlots.load_into(GameState, 0), "")
	assert_eq([GameState.player_religion_id, GameState.current_turn, SaveSlots.current], ["islam", 12, 0])
	SaveSlots.erase(0)
	assert_eq(SaveSlots.info(0), {})
	assert_true(SaveSlots.is_used(1))

func test_a_damaged_or_foreign_file_is_refused_and_leaves_the_state_alone() -> void:
	_save_in(0, "islam", 12)
	var bytes := FileAccess.get_file_as_bytes(SaveSlots.path(0))
	var broken := bytes.duplicate()
	broken[broken.size() / 2] ^= 255
	for content: PackedByteArray in [PackedByteArray(), broken, bytes.slice(0, bytes.size() / 2)]:
		var file := FileAccess.open(SaveSlots.path(0), FileAccess.WRITE)
		file.store_buffer(content)
		file.close()
		assert_eq(SaveSlots.info(0), {"error": SaveSlots.DAMAGED})
		assert_eq(SaveSlots.load_into(GameState, 0), SaveSlots.DAMAGED)
		assert_eq(GameState.player_religion_id, "")
	SaveSlots._write(0, {"format": SaveSlots.FORMAT + 1})
	assert_eq(SaveSlots.info(0), {"error": SaveSlots.OTHER_VERSION})

func test_tool_runs_never_touch_the_players_saves() -> void:
	SaveSlots.directory_override = ""
	assert_eq(SaveSlots.directory(), "")
	SaveSlots.begin(0)
	assert_eq(SaveSlots.current, -1)
	assert_false(SaveSlots.any_used())

func test_without_saves_the_game_goes_straight_to_the_religions() -> void:
	var menu: QuietMenu = await _add(StartMenuScene, QuietMenu)
	assert_null(menu._slots)
	assert_false(menu.get_node("%SlotsButton").visible)
	menu._on_religion_selected("islam")
	menu._on_start_pressed()
	assert_eq(SaveSlots.current, 0)

func test_a_saved_game_can_be_continued() -> void:
	_save_in(0, "islam", 12)
	_save_in(2, "slavic_paganism", 34)
	var menu: QuietMenu = await _add(StartMenuScene, QuietMenu)
	var dialog: SlotsDialog = menu._slots
	assert_eq(menu.get_viewport().gui_get_focus_owner(), dialog.button(2, "ContinueButton"), "najnowsza partia")
	dialog.button(2, "ContinueButton").emit_signal("pressed")
	assert_eq(menu.opened, 0, "drugi klik po wejściu na ekran")
	_press(dialog, dialog.button(2, "ContinueButton"))
	assert_eq(menu.opened, 1)
	assert_eq([GameState.player_religion_id, GameState.current_turn, SaveSlots.current], ["slavic_paganism", 34, 2])

func test_a_new_game_takes_the_chosen_empty_slot() -> void:
	_save_in(0, "islam", 12)
	var menu: QuietMenu = await _add(StartMenuScene, QuietMenu)
	assert_null(menu._slots.button(0, "NewGameButton"), "zajętego miejsca nie da się nadpisać")
	_press(menu._slots, menu._slots.button(2, "NewGameButton"))
	await _settle()
	assert_null(menu._slots)
	assert_eq(menu.get_viewport().gui_get_focus_owner(), menu.get_node("%ReligionMap"))
	menu._on_religion_selected("islam")
	menu._on_start_pressed()
	assert_eq(SaveSlots.current, 2)
	assert_true(menu.get_node("%SlotsButton").visible)

func test_erasing_asks_first() -> void:
	_save_in(0, "islam", 12)
	var menu: QuietMenu = await _add(StartMenuScene, QuietMenu)
	var dialog: SlotsDialog = menu._slots
	_press(dialog, dialog.button(0, "EraseButton"))
	assert_eq(menu.get_viewport().gui_get_focus_owner(), dialog.get_node("%CancelButton"))
	assert_string_contains(dialog.get_node("%ConfirmBody").text, "tura 12")
	dialog.get_node("%EraseButton").emit_signal("pressed")
	assert_true(SaveSlots.is_used(0), "podwójny klik")
	_press(dialog, dialog.get_node("%CancelButton"))
	assert_true(SaveSlots.is_used(0))
	_press(dialog, dialog.button(0, "EraseButton"))
	_press(dialog, dialog.get_node("%EraseButton"))
	assert_false(SaveSlots.is_used(0))
	assert_not_null(dialog.button(0, "NewGameButton"))

func test_a_damaged_slot_can_only_be_erased_and_everything_fits() -> void:
	for slot in SaveSlots.COUNT:
		_save_in(slot, "eastern_christianity", 200)
	SaveSlots._write(1, {"format": 0})
	var menu: QuietMenu = await _add(StartMenuScene, QuietMenu)
	assert_null(menu._slots.button(1, "ContinueButton"))
	assert_not_null(menu._slots.button(1, "EraseButton"))
	assert_true(Rect2(0, 0, 1280, 720).encloses(menu._slots.get_node("%Panel").get_global_rect()))
	assert_false(menu.get_node("%SlotsButton").get_global_rect().intersects(menu.get_node("%QuitButton").get_global_rect()))

func _shell(state: Node) -> QuietShell:
	var shell: QuietShell = await _add(MainShellScene, QuietShell)
	shell.bind_state(state)
	await _settle()
	return shell

func test_the_game_saves_itself_from_the_start_and_after_a_change() -> void:
	SaveSlots.begin(1)
	var state := _game("islam", 1)
	var shell := await _shell(state)
	assert_eq(SaveSlots.info(1)["turn"], 1)
	state.get_player_religion().prestige = 321
	shell._on_world_state_changed()
	await _settle()
	assert_eq(SaveSlots.load_into(GameState, 1), "")
	assert_eq(GameState.get_player_religion().prestige, 321)

func test_going_to_the_start_screen_keeps_the_saved_game() -> void:
	SaveSlots.begin(0)
	var shell := await _shell(_game("islam", 7))
	shell._open_menu()
	assert_eq(shell._menu.get_node("%SaveLabel").text, "Partia zapisuje się sama.")
	shell._menu.get_node("%EndGameButton").emit_signal("pressed")
	await _settle()
	assert_eq(shell.starts, 1, "bez pytania")
	assert_eq(SaveSlots.info(0)["turn"], 7)
	assert_eq(SaveSlots.current, -1)

func test_a_failed_save_is_announced_and_leaving_asks() -> void:
	var file := FileAccess.open(DIRECTORY, FileAccess.WRITE)	# plik w miejscu katalogu
	file.close()
	SaveSlots.begin(0)
	var shell := await _shell(_game("islam", 7))
	var alert: Control = shell.get_node("%AlertBar").get_node("%SaveAlert")
	assert_true(alert.visible)
	shell._open_menu()
	assert_true(shell._menu.needs_confirmation)
	assert_eq(shell._menu.get_node("%SaveLabel").text, "Ta partia nie jest zapisana.")
	DirAccess.remove_absolute(DIRECTORY)
	shell._save()
	assert_false(alert.visible, "zapis znowu działa")

func test_a_failed_last_save_stops_the_way_out() -> void:
	for way: Array in [["%QuitButton", "quits"], ["%EndGameButton", "starts"]]:
		_clean()
		SaveSlots.begin(0)
		var shell := await _shell(_game("islam", 7))
		shell._open_menu()
		assert_false(shell._menu.needs_confirmation)
		_clean()
		var file := FileAccess.open(DIRECTORY, FileAccess.WRITE)
		file.close()
		shell._menu.get_node(way[0]).emit_signal("pressed")
		assert_eq(shell.get(way[1]), 0)
		assert_eq(shell.state.current_turn, 7, "stan zostaje")
		assert_true(shell._menu.get_node("%ConfirmButton").is_visible_in_tree())
		shell._menu.get_node("%ConfirmButton").emit_signal("pressed")
		assert_eq(shell.get(way[1]), 1)
		SaveSlots.leave()

func test_a_loaded_game_with_a_decision_waits_a_moment() -> void:
	var state := _game("islam", 7)
	var defeat := DefeatEvent.new()
	defeat.religion_id = "islam"
	defeat.opponent_id = "zoroastrianism"
	defeat.options = [{"label": "Pokuta", "axis": "A", "delta": 10.0}]
	state.pending_defeat_events.append(defeat)
	SaveSlots.begin(0)
	SaveSlots.save_current(state, {"first_steps": {}})
	assert_eq(SaveSlots.load_into(GameState, 0), "")
	var shell := await _shell(GameState)
	assert_not_null(shell._war_dialog)
	assert_not_null(shell._click_blocker)
	assert_null(shell.get_viewport().gui_get_focus_owner(), "Enter też jeszcze nie działa")
	await InputGuard.wait_out(shell)
	assert_true(shell._war_dialog.is_ancestor_of(shell.get_viewport().gui_get_focus_owner()), "klawiatura wraca do okienka")

func test_the_welcome_window_does_not_come_back_with_a_loaded_game() -> void:
	UserSettings.path_override = "user://test_saves_settings.cfg"
	var state := _game("islam", 1)
	SaveSlots.begin(0)
	var first := await _shell(state)
	assert_not_null(first._welcome)
	assert_eq(SaveSlots.load_into(state, 0), "")
	var again := await _shell(state)
	UserSettings.path_override = ""
	assert_null(again._welcome)

func test_a_slot_taken_by_another_window_is_not_overwritten() -> void:
	var menu: QuietMenu = await _add(StartMenuScene, QuietMenu)
	_save_in(0, "slavic_paganism", 34)
	menu._on_religion_selected("islam")
	menu._on_start_pressed()
	assert_eq(menu.opened, 0)
	assert_not_null(menu._slots)
	assert_eq(SaveSlots.info(0)["turn"], 34)

func test_a_decided_game_frees_its_slot() -> void:
	SaveSlots.begin(0)
	var state := _game("islam", 7)
	var shell := await _shell(state)
	assert_true(SaveSlots.is_used(0))
	state.get_player_religion().defeated_at_turn = 7
	shell.refresh()
	await _settle()
	assert_false(SaveSlots.is_used(0))

func test_the_first_steps_come_back_with_the_game() -> void:
	SaveSlots.begin(0)
	var state := _game("islam", 7)
	var shell := await _shell(state)
	shell.set_current_tab("factions")
	await _settle()
	assert_eq(SaveSlots.load_into(state, 0), "")
	var again := await _shell(state)
	assert_true(again.get_node("%FirstSteps").done.has(TutorialTexts.FACTIONS))
