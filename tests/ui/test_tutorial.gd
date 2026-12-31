extends GutTest

# Samouczek (spec 23, etap 9c-2): okno powitalne i lista „Pierwsze kroki”.

const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const InputGuard := preload("res://tests/ui/input_guard.gd")
const PATH := "user://test_tutorial_settings.cfg"

const T := preload("res://scripts/ui/TutorialTexts.gd")
# Tabela ze specu 23, „9c-2: samouczek”.
const TASKS: Dictionary = {
	"islam": [T.PROVINCE, T.FACTIONS, T.TEMPLE, T.ENVOYS, T.PREACHERS],
	"western_christianity": [T.PROVINCE, T.FACTIONS, T.TEMPLE, T.ENVOYS, T.PREACHERS],
	"eastern_christianity": [T.PROVINCE, T.FACTIONS, T.TEMPLE, T.ENVOYS, T.PREACHERS],
	"zoroastrianism": [T.PROVINCE, T.FACTIONS, T.TEMPLE, T.ENVOYS, T.PREACHERS],
	"coptic_christianity": [T.PROVINCE, T.FACTIONS, T.TEMPLE, T.ENVOYS, T.PREACHERS, T.DOCTRINE],
	"arabian_paganism": [T.FACTIONS, T.TEMPLE, T.ENVOYS, T.FEAST, T.DOCTRINE],
	"slavic_paganism": [T.PROVINCE, T.FACTIONS, T.TEMPLE, T.ENVOYS, T.FEAST],
}

var _shell: MainShell
var _state: Node

func before_each() -> void:
	_remove()
	_shell = null

func after_each() -> void:
	UserSettings.path_override = ""
	_remove()

func _remove() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)

# Jak w StartMenu._start_game.
func _new_state(religion_id: String) -> Node:
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	var state: Node = GameStateScript.new()
	add_child_autofree(state)
	state.initialize(religion_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	RelationLoader.apply_from_file(state, "res://data/relations_historical.json")
	return state

func _start(religion_id: String, turn: int = 1) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	add_child_autofree(viewport)
	_state = _new_state(religion_id)
	_state.current_turn = turn
	_shell = MainShellScene.instantiate()
	viewport.add_child(_shell)
	_shell.bind_state(_state)
	await _settle()

func _settle() -> void:
	for i in 4:
		await get_tree().process_frame

func _list() -> FirstSteps:
	return _shell.get_node("%FirstSteps")

func _click(control: Control) -> void:
	var at := control.get_global_rect().get_center()
	_click_at(at)

func _click_at(at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		_shell.get_viewport().push_input(event, true)

func _key(code: Key, shift: bool = false) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.shift_pressed = shift
		event.pressed = down
		_shell.get_viewport().push_input(event, true)

func _focused() -> Control:
	return _shell.get_viewport().gui_get_focus_owner()

# Klik w zadanie i przeczekanie blokady po przejściu.
func _go(id: String) -> void:
	_click(_list().row_button(id))
	await InputGuard.wait_out(_shell)

# --- które zadania i dokąd prowadzą ---

func test_every_religion_gets_the_tasks_from_the_spec() -> void:
	assert_eq(TASKS.size(), VictoryManager.UNIQUE_VICTORIES.size())
	for religion_id: String in TASKS:
		var ids := TutorialTexts.task_ids(_new_state(religion_id))
		assert_eq(Array(ids), TASKS[religion_id], religion_id)
		assert_between(ids.size(), 5, 6, religion_id)

func test_every_task_leads_to_an_allowed_and_affordable_place_on_turn_one() -> void:
	for religion_id: String in TASKS:
		var state := _new_state(religion_id)
		var player: Religion = state.get_player_religion()
		for id: String in TutorialTexts.task_ids(state):
			var context := "%s: %s" % [religion_id, id]
			var task := TutorialTexts.task(state, id)
			assert_false(TutorialTexts.is_done(state, id), context)
			assert_ne(task["title"], "", context)
			assert_ne(task["why"], "", context)
			assert_lte(task["cost"], player.prestige, context)
			match id:
				T.PROVINCE:
					assert_true(task["target_id"] in TutorialTexts.wanted_provinces(state), context)
					assert_not_null(state.province_graph.get_province(task["target_id"]), context)
				T.FACTIONS:
					assert_eq(task["target"], "factions", context)
				T.TEMPLE:
					var land := LandManager.new()
					assert_eq(land.temple_block_reason(state, player, task["target_id"]), "", context)
					assert_eq(task["cost"], land.temple_cost(state, religion_id), context)
				T.ENVOYS:
					var dm := DiplomacyManager.new()
					assert_eq(task["target"], "religion", context)
					assert_eq(dm.missionaries_block_reason(state, religion_id, task["target_id"]), "", context)
					assert_eq(task["cost"], dm.missionaries_cost(state, religion_id, task["target_id"]), context)
				T.PREACHERS:
					assert_eq(PreacherManager.new().block_reason(state, religion_id, task["target_id"]), "", context)
					var owner_id: String = state.province_graph.get_province(task["target_id"]).owner
					assert_string_contains(task["why"], ProvinceActions.aggression_text(state, owner_id), context)
				T.FEAST:
					assert_eq(CultureManager.new().feast_block_reason(state, religion_id, task["target_id"]), "", context)
					assert_eq(task["cost"], CultureManager.FEAST_COST, context)
				T.DOCTRINE:
					assert_eq(task["target"], "faith", context)
					var dm := DoctrineManager.new()
					var goal: Dictionary = VictoryManager.UNIQUE_GOALS[VictoryManager.UNIQUE_VICTORIES[religion_id]]
					var axis: Array = goal["axes"][0]
					assert_eq(dm.block_reason(state, player, DoctrineManager.ACTION_EDICT, axis[0], 1 if axis[2] else -1), "", context)
					assert_eq(task["cost"], dm.action_cost(DoctrineManager.ACTION_EDICT), context)

func test_task_names_follow_the_religion() -> void:
	var slavs := _new_state("slavic_paganism")
	assert_string_contains(TutorialTexts.task(slavs, T.ENVOYS)["title"], ActionNames.word("slavic_paganism", "exchange_send"))
	assert_string_contains(TutorialTexts.task(slavs, T.TEMPLE)["title"], UIConstants.temple_names("slavic_paganism")["accusative"])
	assert_string_contains(TutorialTexts.task(slavs, T.FEAST)["title"], UIConstants.feast_name("slavic_paganism").to_lower())

# Wymagane prowincje po kolei, a gdy wszystkie są własne, obca przy granicy z najmniejszą liczbą wiernych.
func test_the_province_to_look_at() -> void:
	var islam := _new_state("islam")
	assert_eq(TutorialTexts.task(islam, T.PROVINCE)["target_id"], VictoryManager.ISLAM_MEKKA_ID)
	var slavs := _new_state("slavic_paganism")
	var graph: ProvinceGraph = slavs.province_graph
	var best: Province = null
	for own: Province in graph.provinces_with_owner("slavic_paganism"):
		for id: String in graph.get_neighbors(own.id):
			var near := graph.get_province(id)
			if near.owner != "slavic_paganism" and (best == null or near.population < best.population):
				best = near
	assert_eq(TutorialTexts.task(slavs, T.PROVINCE)["target_id"], best.id)

func test_without_prestige_a_task_leads_where_it_will_be_possible() -> void:
	var state := _new_state("slavic_paganism")
	state.get_player_religion().prestige = 0
	for id: String in [T.TEMPLE, T.ENVOYS, T.FEAST]:
		var task := TutorialTexts.task(state, id)
		assert_ne(task["target"], "", id)
		assert_string_contains(task["why"], "prestiżu", id)

func test_a_task_with_no_place_says_why_and_leads_nowhere() -> void:
	var state := _new_state("islam")
	for other: Religion in state.all_religions():
		if other.id != "islam":
			DiplomacyManager.new().get_or_create_relation(state, "islam", other.id).alliance_active = true
	var preachers := TutorialTexts.task(state, T.PREACHERS)
	assert_eq([preachers["target"], preachers["target_id"]], ["", ""])
	assert_string_contains(preachers["why"], ProvinceActions.PREACH_BLOCK_TEXTS["alliance"])
	state.get_player_religion().axes["C"] = DiplomacyManager.MISSIONARIES_EXCLUSIVITY_BLOCK - 1.0
	var envoys := TutorialTexts.task(state, T.ENVOYS)
	assert_eq(envoys["target"], "")
	assert_string_contains(envoys["why"], "Ekskluzywizm")
	for province: Province in state.province_graph.provinces_with_owner("islam"):
		province.change_owner("zoroastrianism")
	assert_eq(TutorialTexts.task(state, T.TEMPLE)["target"], "")
	var slavs := _new_state("slavic_paganism")
	for province: Province in slavs.province_graph.all_provinces():
		province.owner = "slavic_paganism"
	var feast := TutorialTexts.task(slavs, T.FEAST)
	assert_eq(feast["target"], "")
	assert_ne(feast["why"], "")
	await _start("islam")
	_state.get_player_religion().axes["C"] = 0.0
	_shell.refresh()
	assert_true(_list().row_button(T.ENVOYS).disabled)

# --- odhaczanie z faktów ---

func test_facts_mark_a_task_and_it_stays_marked() -> void:
	await _start("slavic_paganism")
	var province: Province = _state.province_graph.get_province(TutorialTexts.task(_state, T.FEAST)["target_id"])
	assert_true(CultureManager.new().start_feast(_state, "slavic_paganism", province.id))
	_shell.refresh()
	assert_true(_list().done.has(T.FEAST), "także bez klikania w listę")
	province.festival_until = 0
	_shell.refresh()
	assert_true(_list().done.has(T.FEAST), "święto minęło")
	assert_false(_list().done.has(T.TEMPLE))

func test_a_new_state_starts_a_new_list() -> void:
	await _start("islam")
	_list().done[T.TEMPLE] = true
	_list().closed = true
	_shell.bind_state(_new_state("islam"))
	await _settle()
	assert_eq(_list().done.size(), 0)
	assert_true(_list().visible)

func test_looking_at_another_province_does_not_count() -> void:
	await _start("islam")
	var map_tab: MapTab = _shell.get_node("%MapTab")
	map_tab.open_province("rzym")
	assert_false(_list().done.has(T.PROVINCE))
	map_tab.open_province(VictoryManager.ISLAM_JERUSALEM_ID)
	assert_true(_list().done.has(T.PROVINCE), "każda brakująca wymagana")

# Przejście i odhaczenie każdego zadania w prawdziwej powłoce.
func _play(religion_id: String) -> void:
	await _start(religion_id)
	_state.get_player_religion().prestige = 500
	_shell.refresh()
	await _settle()
	var map_tab: MapTab = _shell.get_node("%MapTab")
	var panel: ProvinceDetailPanel = map_tab.get_node("%DetailPanel")
	for id: String in TutorialTexts.task_ids(_state):
		var context := "%s: %s" % [religion_id, id]
		var task := TutorialTexts.task(_state, id)
		assert_true(_list().is_visible_in_tree(), context)
		assert_false(_list().done.has(id), context)
		await _go(id)
		match id:
			T.PROVINCE, T.TEMPLE, T.FEAST, T.PREACHERS:
				assert_eq(panel.current_province_id, task["target_id"], context)
				assert_false(_list().visible, context)
				assert_eq(_list().done.has(id), id == T.PROVINCE, context + " przed wykonaniem")
				if id != T.PROVINCE:
					var path: String = {T.TEMPLE: "%Temple", T.FEAST: "%Culture", T.PREACHERS: "%Actions"}[id]
					var button: String = {T.TEMPLE: "%BuildButton", T.FEAST: "%FeastButton", T.PREACHERS: "%PreachButton"}[id]
					var section: Control = panel.get_node(path)
					InputGuard.expire(section)
					section.get_node(button).pressed.emit()
				map_tab.close_panel()
			T.FACTIONS:
				assert_eq(_shell.get_node("%TabBar").current_tab, "factions", context)
				_shell.set_current_tab("map")
			T.ENVOYS:
				var world: WorldTab = _shell.get_node("%WorldTab")
				assert_eq(_shell.get_node("%TabBar").current_tab, "world", context)
				assert_eq(world.shown_religion(), task["target_id"], context)
				assert_false(_list().done.has(id), context + " przed wykonaniem")
				var actions: ActionPanel = world.get_node("%ActionPanel")
				InputGuard.expire(actions)
				actions.get_node("%MissionariesButton").pressed.emit()
				_shell.set_current_tab("map")
			T.DOCTRINE:
				var faith: FaithTab = _shell.get_node("%FaithTab")
				assert_eq(_shell.get_node("%TabBar").current_tab, "faith", context)
				assert_eq(faith.page, FaithTab.Page.DOCTRINE, context)
				assert_false(_list().done.has(id), context + " przed wykonaniem")
				var goal: Dictionary = VictoryManager.UNIQUE_GOALS[VictoryManager.UNIQUE_VICTORIES[religion_id]]
				var doctrine: Node = faith.find_children("*", "DoctrineActions", true, false)[0]
				var axis: Array = goal["axes"][0]
				doctrine.get_node("%" + axis[0] + "Slider").choose(1 if axis[2] else -1)
				doctrine.get_node("%EdictButton").pressed.emit()
				_shell.set_current_tab("map")
		await InputGuard.wait_out(_shell)
		assert_true(_list().done.has(id), context + " po wykonaniu")
	assert_false(_list().visible, religion_id + ": wszystko zrobione")

func test_play_every_task_as_islam() -> void:
	await _play("islam")

func test_play_every_task_as_slavs() -> void:
	await _play("slavic_paganism")

func test_play_every_task_as_arabs() -> void:
	await _play("arabian_paganism")

func test_play_every_task_as_copts() -> void:
	await _play("coptic_christianity")

# --- lista na mapie ---

func test_the_list_hides_under_a_window_and_a_province_and_can_be_collapsed_and_closed() -> void:
	await _start("islam")
	assert_true(_list().visible)
	for tab_id: String in UITabBar.TABS:
		_shell.set_current_tab(tab_id)
		assert_false(_list().visible, tab_id)
	_shell.set_current_tab("map")
	assert_true(_list().visible)
	_shell.get_node("%MapTab").open_province("rzym")
	assert_false(_list().visible)
	_shell.get_node("%MapTab").close_panel()
	await _settle()
	var full := _list().size.y
	_click(_list().get_node("%CollapseButton"))
	await _settle()
	assert_lt(_list().size.y, full * 0.5)
	assert_false(_list().row_button(T.TEMPLE).is_visible_in_tree())
	_click(_list().get_node("%CollapseButton"))
	await _settle()
	assert_true(_list().row_button(T.TEMPLE).is_visible_in_tree())
	var at: Vector2 = _list().get_node("%CloseButton").get_global_rect().get_center()
	_click_at(at)
	InputGuard.hold(_shell)
	assert_false(_list().visible)
	_click_at(at)
	assert_false(_shell.get_node("%MapTab").has_open_province(), "drugi klik dwukliku nie trafia w mapę")
	await InputGuard.wait_out(_shell)

# Panel prowincji jest dłuższy niż okno, a zadanie nie mówi, że trzeba go przewinąć.
func test_a_task_shows_its_button_without_scrolling() -> void:
	var buttons := {T.PREACHERS: "PreachButton", T.TEMPLE: "BuildButton", T.FEAST: "FeastButton"}
	for religion_id: String in TASKS:
		await _start(religion_id)
		var panel: ProvinceDetailPanel = _shell.find_children("*", "ProvinceDetailPanel", true, false)[0]
		for id: String in TASKS[religion_id]:
			if not buttons.has(id):
				continue
			_shell._on_task_chosen(T.task(_state, id))
			await _settle()
			var button: Button = panel.find_children(buttons[id], "Button", true, false)[0]
			assert_true(button.is_visible_in_tree(), "%s %s" % [religion_id, id])
			assert_true(panel._scroll.get_global_rect().encloses(button.get_global_rect()), "%s %s: %s" % [religion_id, id, button.get_global_rect()])

func test_a_double_click_on_a_task_does_not_reach_what_it_opened() -> void:
	await _start("islam")
	var prestige: int = _state.get_player_religion().prestige
	var at := _list().row_button(T.PREACHERS).get_global_rect().get_center()
	_click_at(at)
	InputGuard.hold(_shell)
	await _settle()
	_click_at(at)
	_key(KEY_ENTER)
	assert_eq(_state.get_player_religion().prestige, prestige)
	assert_true(_shell.get_node("%MapTab").has_open_province())
	await InputGuard.wait_out(_shell)

func test_the_list_is_gone_after_defeat_and_after_the_game() -> void:
	await _start("islam")
	_state.get_player_religion().defeated_at_turn = 1
	_shell.refresh()
	assert_false(_list().visible)
	await _start("islam")
	_state.game_outcome = GameOutcome.new()
	_shell.refresh()
	assert_false(_list().visible)

func test_the_keyboard_reaches_the_list_after_the_bar_and_the_bar_still_works() -> void:
	await _start("islam")
	var menu: Button = _shell.get_node("%Header").get_node("%GameMenuButton")
	var faith: Button = _shell.get_node("%TabBar").get_node("%FaithButton")
	assert_eq(_focused(), faith)
	for expected: String in ["WorldButton", "FactionsButton", "EndTurnButton", "GameMenuButton"]:
		_key(KEY_TAB)
		assert_eq(String(_focused().name), expected)
	_key(KEY_TAB)
	assert_true(_list().is_ancestor_of(_focused()), "po ☰ lista")
	_key(KEY_TAB, true)
	assert_eq(_focused(), menu, "i z powrotem")
	_list().row_button(T.FACTIONS).grab_focus()
	_key(KEY_ENTER)
	assert_eq(_shell.get_node("%TabBar").current_tab, "factions")
	await InputGuard.wait_out(_shell)
	assert_eq(_focused(), _shell.get_node("%WindowCloseButton"))

func test_the_list_stays_clear_of_alerts_map_buttons_and_the_screen_edge() -> void:
	for religion_id: String in TASKS:
		# Wszystkie ostrzeżenia naraz: porażka, limit tur, frakcja, zagrożona prowincja i oba zwycięstwa.
		await _start(religion_id, VictoryManager.TURN_LIMIT - VictoryManager.TURN_LIMIT_WARNING_TURNS)
		var player: Religion = _state.get_player_religion()
		var rival := "western_christianity" if religion_id != "western_christianity" else "islam"
		player.factions[0].tension = 99.0
		player.suzerain_id = rival
		_state.defeat_progress[religion_id] = {"vassalage_turns": VictoryManager.VASSAL_DEFEAT_TURNS_REQUIRED - 3}
		_state.victory_progress[religion_id] = {"prestige_hegemony_turns": VictoryManager.PRESTIGE_HEGEMONY_TURNS_REQUIRED - 2}
		_state.victory_progress[rival] = {"prestige_hegemony_turns": VictoryManager.PRESTIGE_HEGEMONY_TURNS_REQUIRED - 1}
		_state.province_graph.provinces_with_owner(religion_id)[0].add_pressure(rival, PreacherManager.CONVERSION_PRESSURE)
		_shell.refresh()
		await _settle()
		var rect := _list().get_global_rect()
		var alerts: AlertBar = _shell.get_node("%AlertBar")
		for name_: String in ["VassalageAlert", "LimitAlert", "FactionAlert", "ThreatAlert", "RivalVictory", "OwnVictory"]:
			assert_true(alerts.get_node("%" + name_).visible, "%s: %s" % [religion_id, name_])
		for chip: Control in alerts.get_children():
			if chip.visible:
				assert_false(rect.intersects(chip.get_global_rect()), "%s: %s" % [religion_id, chip.name])
		var controls: Control = _shell.get_node("%MapTab").get_node("%MapView").get_node("Controls")
		assert_false(rect.intersects(controls.get_global_rect()), religion_id)
		assert_true(Rect2(0, 0, 1280, 720).encloses(rect), "%s: %s" % [religion_id, rect])
		var scroll: ScrollContainer = _list().get_node("%Scroll")
		assert_lte(_list().get_node("%Rows").size.y, scroll.size.y + 0.5, religion_id + ": bez przewijania")

# --- miejsce pod listą ---

const TOWN_HALF := Vector2(18, 16)

func _map() -> MapView:
	return _shell.get_node("%MapTab").get_node("%MapView")

func _town_rect(id: String) -> Rect2:
	var at := _map().global_position + _map().to_view(MapGeometry.shared().town(id))
	return Rect2(at - TOWN_HALF, TOWN_HALF * 2.0)

func _view() -> Array:
	return [_map().zoom, _map().to_view(Vector2.ZERO)]

func test_the_list_stands_off_the_left_edge() -> void:
	await _start("islam")
	assert_eq(_list().global_position.x, FirstSteps.MARGIN)

func test_no_town_hides_under_the_list() -> void:
	for religion_id: String in TASKS:
		await _start(religion_id)
		var rect := _list().get_global_rect()
		assert_almost_eq(_map().free_room().position.x, rect.end.x, 1.0, religion_id)
		for province: Province in _state.province_graph.provinces_with_owner(religion_id):
			assert_false(rect.intersects(_town_rect(province.id)), "%s, start: %s" % [religion_id, province.id])
		for province: Province in _state.province_graph.all_provinces():
			_map().get_node_for_id(province.id).get_node("%ClickArea").grab_focus()
			assert_false(_list().get_global_rect().intersects(_town_rect(province.id)),
				"%s, fokus: %s" % [religion_id, province.id])
		_map().show_home()
		for province: Province in _state.province_graph.provinces_with_owner(religion_id):
			assert_false(rect.intersects(_town_rect(province.id)), "%s, Moje ziemie: %s" % [religion_id, province.id])

func test_collapsing_and_closing_the_list_leave_the_map_alone() -> void:
	for button: String in ["CollapseButton", "CloseButton"]:
		await _start("islam")
		# Gracz przesuwa mapę do końca w prawo, więc lewy brzeg świata leży tuż za listą.
		_map().pan(Vector2(5000, 0))
		var view := _view()
		assert_gt(_map().to_view(Vector2.ZERO).x, 1.0, "warunek testu: pas pod listą")
		_click(_list().get_node("%" + button))
		await InputGuard.wait_out(_shell)
		assert_eq(_map().free_room().position.x, 0.0, button)
		_shell.refresh()
		await _settle()
		assert_eq(_view(), view, button)
		# Odsunięty z powrotem pas już nie wraca.
		_map().pan(Vector2(-5000, 0))
		_map().pan(Vector2(5000, 0))
		assert_almost_eq(_map().to_view(Vector2.ZERO).x, 0.0, 0.5, button)

func test_the_list_takes_no_room_when_it_is_hidden() -> void:
	await _start("islam")
	_shell.set_current_tab("faith")
	assert_eq(_map().free_room().position.x, 0.0)
	_shell.set_current_tab("map")
	assert_gt(_map().free_room().position.x, 0.0)
	_shell.get_node("%MapTab").open_province("mekka")
	assert_eq(_map().free_room().position.x, 0.0)

# --- menu gry ---

func test_the_menu_reopens_the_list_with_its_progress() -> void:
	await _start("islam")
	for id: String in TutorialTexts.task_ids(_state):
		_list().done[id] = true
	_list().closed = true
	_shell.refresh()
	_shell.set_current_tab("faith")
	_click(_shell.get_node("%Header").get_node("%GameMenuButton"))
	await _settle()
	_click(_shell._menu.get_node("%FirstStepsButton"))
	await InputGuard.wait_out(_shell)
	assert_null(_shell._menu)
	assert_false(_shell.get_node("%GameWindow").visible)
	assert_true(_list().is_visible_in_tree())
	assert_eq(_focused(), _list().get_node("%CloseButton"), "fokus na liście")
	assert_eq(_list().done.size(), TutorialTexts.task_ids(_state).size())
	_shell.refresh()
	assert_true(_list().visible, "po ponownym otwarciu nie zamyka się sama")

func test_a_decided_game_has_no_first_steps_in_the_menu() -> void:
	await _start("islam")
	_state.get_player_religion().defeated_at_turn = 1
	_shell._open_menu()
	assert_false(_shell._menu.get_node("%FirstStepsButton").visible)

# --- okno powitalne ---

func _welcome() -> WelcomeDialog:
	return _shell._welcome

func test_no_test_gets_the_welcome_window_by_itself() -> void:
	await _start("islam")
	assert_null(_welcome())

func test_the_welcome_window_tells_who_how_and_what_threatens() -> void:
	UserSettings.path_override = PATH
	await _start("slavic_paganism")
	assert_not_null(_welcome())
	var text := func(name_: String) -> String: return _welcome().get_node("%" + name_).text
	assert_string_contains(text.call("IdentityLabel"), _state.get_player_religion().display_name)
	assert_string_contains(text.call("IdentityLabel"), "7 prowincji")
	assert_eq(text.call("TraitLabel"), TraitTexts.line(_state.get_player_religion()))
	var vm := VictoryManager.new()
	assert_string_contains(text.call("GoalLabel"), vm.victory_rule("slavic_sacred_groves", _state))
	assert_string_contains(text.call("GoalLabel"), str(VictoryManager.UNIQUE_VICTORY_TURNS_REQUIRED))
	assert_string_contains(text.call("MissingLabel"),
		"ziem: masz 7 prowincji z %d" % VictoryManager.SLAVIC_PROVINCES_REQUIRED)
	assert_string_contains(text.call("MissingLabel"), TutorialTexts.OTHER_VICTORIES)
	for number: int in [TurnManager.NPC_GRACE_TURNS, VictoryManager.ELIMINATION_TURNS_REQUIRED,
			VictoryManager.VASSAL_DEFEAT_TURNS_REQUIRED, VictoryManager.TURN_LIMIT - 1]:
		assert_string_contains(text.call("ThreatsLabel"), str(number))

func test_the_missing_part_of_the_goal_follows_the_state() -> void:
	var state := _new_state("islam")
	var mecca: Province = state.province_graph.get_province(VictoryManager.ISLAM_MEKKA_ID)
	assert_string_contains(TutorialTexts.missing_text(state), mecca.display_name)
	mecca.change_owner("islam")
	assert_false(mecca.display_name in TutorialTexts.missing_text(state))
	assert_string_contains(TutorialTexts.missing_text(state),
		"ziem: masz 2 prowincje z %d" % VictoryManager.ISLAM_PROVINCES_REQUIRED)

func test_only_a_new_game_on_turn_one_is_welcomed() -> void:
	UserSettings.path_override = PATH
	await _start("islam", 2)
	assert_null(_welcome())

func test_the_welcome_window_is_modal_and_closes_with_mouse_or_escape() -> void:
	UserSettings.path_override = PATH
	for way: String in ["mysz", "Esc"]:
		await _start("islam")
		var at: Vector2 = _welcome().get_node("%StartButton").get_global_rect().get_center()
		_click_at(at)
		_key(KEY_ESCAPE)
		assert_not_null(_welcome(), "drugie kliknięcie z ekranu startowego nie zamyka")
		await InputGuard.wait_out(_shell)
		assert_eq(_focused(), _welcome().get_node("%StartButton"))
		_shell._open_menu()
		assert_null(_shell._menu)
		for i in 4:
			_key(KEY_TAB)
			assert_true(_welcome().is_ancestor_of(_focused()), way)
		if way == "mysz":
			_click_at(at)
			InputGuard.hold(_shell)
			_click_at(at)
		else:
			_key(KEY_ESCAPE)
			InputGuard.hold(_shell)
		await _settle()
		assert_null(_welcome(), way)
		assert_null(_shell._menu, way)
		assert_false(_shell.get_node("%MapTab").has_open_province(), way)
		await InputGuard.wait_out(_shell)
		assert_eq(_focused(), _shell.get_node("%TabBar").get_node("%FaithButton"), way)
		assert_true(UserSettings.load_settings().show_welcome, way)

func test_do_not_show_again_works_in_the_next_game() -> void:
	UserSettings.path_override = PATH
	await _start("islam")
	await InputGuard.wait_out(_shell)
	_click(_welcome().get_node("%HideCheck"))
	_click(_welcome().get_node("%StartButton"))
	await InputGuard.wait_out(_shell)
	assert_false(UserSettings.load_settings().show_welcome)
	assert_true(_list().visible, "w partii, w której zaznaczono pole, lista się pokazuje")
	await _start("slavic_paganism")
	assert_null(_welcome())
	assert_false(_list().visible, "w następnej partii lista sama się nie pojawia")
	# Postęp liczy się od początku partii, a lista jest w menu gry.
	_shell.get_node("%MapTab").open_province(TutorialTexts.wanted_provinces(_state)[0])
	_shell.get_node("%MapTab").close_panel()
	await _settle()
	assert_false(_list().visible)
	_click(_shell.get_node("%Header").get_node("%GameMenuButton"))
	await _settle()
	_click(_shell._menu.get_node("%FirstStepsButton"))
	await InputGuard.wait_out(_shell)
	assert_true(_list().is_visible_in_tree())
	assert_true(_list().done.has(T.PROVINCE), "zadanie zrobione przed otwarciem listy")

func test_the_welcome_window_fits_the_smallest_screen_for_every_religion() -> void:
	UserSettings.path_override = PATH
	for religion_id: String in TASKS:
		await _start(religion_id)
		var panel: Control = _welcome().get_node("%Panel")
		assert_true(Rect2(0, 0, 1280, 720).encloses(panel.get_global_rect()),
			"%s: %s" % [religion_id, panel.get_global_rect()])
