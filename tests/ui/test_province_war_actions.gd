extends GutTest

const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const InputGuard := preload("res://tests/ui/input_guard.gd")
const OldStart := preload("res://tests/old_start.gd")

func _state(player_id: String = "slavic_paganism") -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	add_child_autofree(gs)
	return gs

# Poganie nie wysyłają kaznodziejów (etap 9e): testy przycisku kaznodziejów grają monoteistą na ziemiach Słowian.
func _monotheist(state: Node) -> Node:
	state.get_player_religion().religious_family = "abrahamic"
	return state

func _shell(state: Node) -> MainShell:
	var shell: MainShell = MainShellScene.instantiate()
	shell.state = state
	add_child_autofree(shell)
	shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
	shell.size = Vector2(1280, 720)
	await get_tree().process_frame
	shell.bind_state(state)
	shell.set_current_tab("map")
	return shell

func _select(shell: MainShell, province_id: String) -> ProvinceActions:
	var tab: MapTab = shell.get_node("%MapTab")
	tab.get_node("%MapView").get_node_for_id(province_id).get_node("%ClickArea").emit_signal("pressed")
	await get_tree().process_frame
	var actions: ProvinceActions = tab.get_node("%DetailPanel").get_node("%Actions")
	InputGuard.expire(actions)	# otwarcie panelu blokuje kliknięcia (test_map_layout.gd)
	return actions

func _press(actions: ProvinceActions, button: String) -> void:
	actions.get_node("%" + button).emit_signal("pressed")
	await get_tree().process_frame
	await get_tree().process_frame

func _picker_buttons(actions: ProvinceActions) -> Array:
	return actions.get_node("%CBPicker").get_node("%CBList").get_children().filter(
		func(b: Node) -> bool: return not b.is_queued_for_deletion())

func _settle() -> void:
	for i in range(4):
		await get_tree().process_frame

# Powłoka w osobnym viewporcie, żeby prawdziwe kliknięcia przechodziły przez GUI.
func _viewport_shell(state: Node, height: int = 720) -> MainShell:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, height)
	viewport.disable_3d = true
	add_child_autofree(viewport)
	var shell: MainShell = MainShellScene.instantiate()
	shell.state = state
	viewport.add_child(shell)
	shell.bind_state(state)
	shell.set_current_tab("map")
	await _settle()
	return shell

# Bez klatek, żeby test zdążył przytrzymać blokadę, zanim minie.
func _push_click(viewport: Viewport, position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = position
	viewport.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		viewport.push_input(event, true)

func _click_at(viewport: Viewport, position: Vector2) -> void:
	_push_click(viewport, position)
	await _settle()

func _center(control: Control) -> Vector2:
	return control.get_global_transform() * (control.size * 0.5)

# W niskim oknie panel jest przewinięty, więc po zamknięciu listy pod kursorem
# ląduje przycisk misjonarza, dyplomacji albo kaznodziejów.
const SCROLLED_HEIGHT := 540
func _double_click_in_picker(actions: ProvinceActions, target: Button, expect_button_underneath: bool) -> void:
	# Dół przycisku: gracz nie celuje w środek, a wyżej po zamknięciu listy leży odstęp między ramkami, nie przycisk.
	var position := target.get_global_transform() * (target.size * Vector2(0.5, 0.8))
	_push_click(actions.get_viewport(), position)
	InputGuard.prolong(actions)
	await _settle()
	assert_false(actions.get_node("%CBPicker").visible, "pierwsze kliknięcie zamyka listę")
	var mission: Button = actions.get_node("%MissionButton")
	var diplomacy: Button = actions.get_node("%DiplomacyButton")
	var preach: Button = actions.get_node("%PreachButton")
	if expect_button_underneath:
		assert_true([mission, diplomacy, preach].any(
			func(b: Button) -> bool: return not b.disabled and b.get_global_rect().has_point(position)),
			"test ma sens tylko, gdy pod kursorem jest przycisk akcji")
	assert_false(mission.disabled)
	watch_signals(actions)
	await _click_at(actions.get_viewport(), position)
	assert_signal_not_emitted(actions, "missionaries_sent")
	assert_signal_not_emitted(actions, "navigate_to_diplomacy")
	assert_signal_not_emitted(actions, "preachers_sent")
	# Blokada obejmuje też przyciski, które w tym układzie nie leżą pod kursorem.
	for button: Button in [mission, diplomacy, preach]:
		button.emit_signal("pressed")
	assert_signal_not_emitted(actions, "missionaries_sent")
	assert_signal_not_emitted(actions, "navigate_to_diplomacy")
	assert_signal_not_emitted(actions, "preachers_sent")

func test_double_click_on_a_casus_belli_does_not_hit_the_button_underneath() -> void:
	var state := _monotheist(_state())
	state.current_turn = TurnManager.NPC_GRACE_TURNS + 1
	_open_mission(state)
	var actions := await _select(await _viewport_shell(state, SCROLLED_HEIGHT), "tracja")
	await _click_at(actions.get_viewport(), _center(actions.get_node("%WarButton")))
	await _double_click_in_picker(actions, _picker_buttons(actions)[0], true)
	assert_eq(state.active_wars.size(), 1)
	assert_eq(state.missionary_missions.size(), 0)

func test_double_click_on_cancel_does_not_hit_the_button_underneath() -> void:
	var state := _state()
	state.current_turn = TurnManager.NPC_GRACE_TURNS + 1
	_open_mission(state)
	var actions := await _select(await _viewport_shell(state, SCROLLED_HEIGHT), "tracja")
	await _click_at(actions.get_viewport(), _center(actions.get_node("%WarButton")))
	# Po „Anuluj” pod kursorem ląduje opis kaznodziejów, nie przycisk (żadna wysokość okna tego nie zmienia).
	await _double_click_in_picker(actions, actions.get_node("%CBPicker").get_node("%CancelButton"), false)
	assert_eq(state.missionary_missions.size(), 0)
	InputGuard.expire(actions)
	await _press(actions, "MissionButton")
	assert_eq(state.missionary_missions.size(), 2, "blokada po zamknięciu listy mija")

func _two_casus_belli_state() -> Node:
	var state := _state("zoroastrianism")
	OldStart.apply(state)
	state.get_player_religion().axes["A"] = 70.0
	state.get_player_religion().prestige = 15
	return state

func test_unaffordable_casus_belli_does_not_widen_the_panel() -> void:
	var shell := await _viewport_shell(_two_casus_belli_state())
	var actions := await _select(shell, "mezopotamia")
	await _settle()
	var panel: Control = shell.get_node("%MapTab").get_node("%DetailPanel")
	var width := panel.size.x
	await _press(actions, "WarButton")
	await _settle()
	assert_true(_picker_buttons(actions)[1].disabled)
	assert_eq(panel.size.x, width)

func test_opening_the_picker_scrolls_it_into_view() -> void:
	var shell := await _viewport_shell(_two_casus_belli_state())
	var actions := await _select(shell, "mezopotamia")
	await _settle()
	var scroll: ScrollContainer = shell.get_node("%MapTab").get_node("%DetailPanel").get_node("%Scroll")
	await _press(actions, "WarButton")
	await _settle()
	var picker: Control = actions.get_node("%CBPicker")
	assert_gt(scroll.scroll_vertical, 0, "przypadek wymaga przewinięcia")
	assert_lte(picker.get_global_rect().end.y, scroll.get_global_rect().end.y + 1.0)
	assert_gte(picker.get_global_rect().position.y, scroll.get_global_rect().position.y - 1.0)

# Wygrany atak na Trację w tej turze.
func _attacked_tracja() -> Array:
	var state := _state()
	var war := WarManager.new().declare_war("slavic_paganism", "eastern_christianity", "border_dispute", state)
	war.state = "BATTLING"
	state.get_player_religion().prestige = 100000000
	var shell := await _shell(state)
	var actions := await _select(shell, "tracja")
	await _press(actions, "AttackButton")
	assert_string_contains(actions.get_node("%WarReasonLabel").text, "Zwycięstwo!")
	return [state, shell, actions]

func test_attack_result_disappears_in_the_next_turn() -> void:
	var context := await _attacked_tracja()
	var actions: ProvinceActions = context[2]
	context[0].current_turn += 1
	actions.refresh()
	assert_false(actions.get_node("%WarReasonLabel").text.contains("Zwycięstwo!"))

func test_attack_result_is_forgotten_after_selecting_another_province() -> void:
	var context := await _attacked_tracja()
	var shell: MainShell = context[1]
	await _select(shell, "konstantynopol")
	var actions := await _select(shell, "tracja")
	assert_false(actions.get_node("%WarReasonLabel").text.contains("Zwycięstwo!"))

func test_nobody_acts_on_the_map_after_the_game_is_over() -> void:
	var state := _state()
	_open_mission(state)
	var shell := await _shell(state)
	state.game_outcome = GameOutcome.new()
	assert_true(state.is_game_over())
	var actions := await _select(shell, "tracja")
	assert_true(actions.get_node("%WarButton").disabled)
	assert_eq(actions.get_node("%WarReasonLabel").text, "Gra jest rozstrzygnięta.")
	assert_true(actions.get_node("%MissionButton").disabled)
	assert_eq(actions.get_node("%MissionReasonLabel").text, "Gra jest rozstrzygnięta.")
	await _press(actions, "MissionButton")
	assert_eq(state.missionary_missions.size(), 0)

func test_picker_shows_name_and_cost_and_declares() -> void:
	var state := _state()
	var actions := await _select(await _shell(state), "tracja")
	assert_false(actions.get_node("%WarButton").disabled)
	await _press(actions, "WarButton")
	var buttons := _picker_buttons(actions)
	assert_eq(buttons.size(), 1)
	assert_eq(buttons[0].text, "⚔ Spór graniczny (20⚑)")
	assert_eq(state.active_wars.size(), 0, "samo otwarcie listy nie wypowiada wojny")
	buttons[0].emit_signal("pressed")
	assert_eq(state.active_wars.size(), 1)
	assert_false(actions.get_node("%WarButton").visible)
	assert_true(actions.get_node("%AttackButton").visible)
	assert_true(actions.get_node("%AttackButton").disabled)
	assert_eq(actions.get_node("%WarReasonLabel").text, "Mobilizacja. Tury do ataku: 2.")

func test_picker_blocks_a_casus_belli_the_player_cannot_afford() -> void:
	var state := _state("zoroastrianism")
	OldStart.apply(state)
	state.get_player_religion().axes["A"] = 70.0	# nawrócenie mieczem (10) obok sporu (20)
	state.get_player_religion().prestige = 15
	var actions := await _select(await _shell(state), "mezopotamia")
	await _press(actions, "WarButton")
	var buttons := _picker_buttons(actions)
	assert_eq(buttons.size(), 2)
	assert_false(buttons[0].disabled)
	assert_true(buttons[1].disabled)
	assert_string_contains(buttons[1].text, "za mało prestiżu")

func test_picker_closes_when_another_province_is_selected() -> void:
	var shell := await _shell(_state())
	var actions := await _select(shell, "tracja")
	await _press(actions, "WarButton")
	assert_true(actions.get_node("%CBPicker").visible)
	await _select(shell, "konstantynopol")
	assert_false(actions.get_node("%CBPicker").visible)

func test_picker_closes_on_refresh() -> void:
	var shell := await _shell(_state())
	var actions := await _select(shell, "tracja")
	await _press(actions, "WarButton")
	assert_true(actions.get_node("%CBPicker").visible)
	shell.refresh()
	assert_false(actions.get_node("%CBPicker").visible)

func test_picker_is_on_screen_at_1280x720() -> void:
	var actions := await _select(await _shell(_state("coptic_christianity")), "jerozolima")
	await _press(actions, "WarButton")
	await _settle()
	var picker: Control = actions.get_node("%CBPicker")
	assert_true(picker.visible)
	assert_true(picker.get_node("%WarningLabel").visible)
	assert_gt(picker.size.y, 0.0)
	assert_gte(picker.get_global_rect().position.y, 0.0)
	assert_lte(picker.get_global_rect().end.y, 720.0)
	assert_lte(picker.get_global_rect().end.x, 1280.0)

func test_refusal_reasons_are_visible_text() -> void:
	var state := _state()
	var shell := await _shell(state)
	var actions := await _select(shell, "konstantynopol")
	assert_true(actions.get_node("%WarButton").disabled)
	assert_true(actions.get_node("%WarReasonLabel").visible)
	assert_eq(actions.get_node("%WarReasonLabel").text,
		"Brak sąsiedztwa: żadna Twoja prowincja nie sąsiaduje z tą prowincją.")
	# Pokonanemu nie pomoże sąsiedztwo, więc to jest powód, także daleko od granicy.
	var east: Religion = state.get_religion("eastern_christianity")
	east.defeated_at_turn = 1
	actions.refresh()
	assert_true(actions.get_node("%WarButton").disabled)
	assert_eq(actions.get_node("%WarReasonLabel").text, UIConstants.TARGET_DEFEATED_TEXT)
	east.defeated_at_turn = -1
	state.get_player_religion().prestige = 0
	actions = await _select(shell, "tracja")
	assert_eq(actions.get_node("%WarReasonLabel").text, "Za mało prestiżu, by wypowiedzieć wojnę.")
	actions = await _select(shell, "kijow")
	assert_false(actions.get_node("%WarReasonLabel").visible)

func test_treaty_refusal_is_visible_text() -> void:
	var state := _state()
	var rel := DiplomacyManager.new().get_or_create_relation(state, "slavic_paganism", "eastern_christianity")
	rel.alliance_active = true
	var actions := await _select(await _shell(state), "tracja")
	assert_true(actions.get_node("%WarButton").disabled)
	assert_string_contains(actions.get_node("%WarReasonLabel").text, "sojusz")
	rel.alliance_active = false
	state.get_player_religion().suzerain_id = "eastern_christianity"
	actions.refresh()
	assert_string_contains(actions.get_node("%WarReasonLabel").text, "wasal")

func test_exhausted_defender_refusal_is_visible_text() -> void:
	var state := _state()
	state.get_religion("eastern_christianity").war_weariness = WarManager.WEARINESS_FORCED_PEACE - 1.0
	var actions := await _select(await _shell(state), "tracja")
	assert_true(actions.get_node("%WarButton").disabled)
	assert_true(actions.get_node("%WarReasonLabel").visible)
	assert_string_contains(actions.get_node("%WarReasonLabel").text, "wyczerpany")

func test_exhausted_player_refusal_is_visible_text() -> void:
	var state := _state()
	state.get_player_religion().war_weariness = WarManager.WEARINESS_FORCED_PEACE
	var actions := await _select(await _shell(state), "tracja")
	assert_true(actions.get_node("%WarButton").disabled)
	assert_true(actions.get_node("%WarReasonLabel").visible)
	assert_string_contains(actions.get_node("%WarReasonLabel").text, "Twoja religia jest zbyt wyczerpana")

func test_attack_result_disappears_with_the_war() -> void:
	var state := _state()
	var wm := WarManager.new()
	var war := wm.declare_war("slavic_paganism", "eastern_christianity", "border_dispute", state)
	war.state = "BATTLING"
	state.get_player_religion().prestige = 100000000
	var actions := await _select(await _shell(state), "tracja")
	await _press(actions, "AttackButton")
	assert_string_contains(actions.get_node("%WarReasonLabel").text, "Zwycięstwo!")
	wm.conclude_peace(war, {}, state)
	actions.refresh()
	assert_false(actions.get_node("%WarReasonLabel").visible)

func test_attack_button_fights_once_and_reports_the_result() -> void:
	var state := _state()
	var war := WarManager.new().declare_war("slavic_paganism", "eastern_christianity", "border_dispute", state)
	war.state = "BATTLING"
	state.get_player_religion().prestige = 100000000
	var shell := await _shell(state)
	var actions := await _select(shell, "tracja")
	assert_eq(actions.get_node("%AttackButton").text, "⚔ Atakuj (szansa 100%)")
	watch_signals(shell.get_node("%MapTab"))
	await _press(actions, "AttackButton")
	assert_eq(war.battles_won, 1)
	assert_signal_emitted(shell.get_node("%MapTab"), "state_changed")
	assert_true(actions.get_node("%AttackButton").disabled)
	assert_eq(actions.get_node("%WarReasonLabel").text,
		"Zwycięstwo! Okupujesz: Tracja.\nWojsko umacnia się po wygranej. Tury do kolejnego ataku: 2.")

# Bizancjum napadło na gracza (Słowianie); wojska obu stron są już w polu.
func _defensive_war(state: Node) -> War:
	var war := WarManager.new().declare_war("eastern_christianity", "slavic_paganism", "border_dispute", state)
	war.state = "BATTLING"
	return war

func test_defender_counterattacks_from_the_map() -> void:
	var state := _state()
	var war := _defensive_war(state)
	state.get_player_religion().prestige = 100000000
	var actions := await _select(await _shell(state), "tracja")
	assert_false(actions.get_node("%WarButton").visible)
	assert_eq(actions.get_node("%AttackButton").text, "⚔ Kontratakuj (szansa 100%)")
	await _press(actions, "AttackButton")
	assert_eq(war.counter_provinces, ["tracja"] as Array[String])
	assert_true(actions.get_node("%AttackButton").disabled)
	assert_eq(actions.get_node("%WarReasonLabel").text,
		"Zwycięstwo! Okupujesz: Tracja.\nWojsko umacnia się po wygranej. Tury do kolejnego ataku: 2.")

func test_strike_refusals_are_visible_text() -> void:
	var state := _state()
	var war := _defensive_war(state)
	var actions := await _select(await _shell(state), "tracja")
	war.contested_provinces = ["panonia"]
	# [stan wojny, kto już uderzył, początek powodu]
	for row: Array in [["MOBILIZING", "", "Mobilizacja."], ["BATTLING", "slavic_paganism", "Twoje wojsko już uderzyło"],
			["BATTLING", "eastern_christianity", "Najpierw odbij własne prowincje: Panonia."]]:
		war.state = row[0]
		war.last_strike_turn = {row[1]: state.current_turn}
		actions.refresh()
		assert_true(actions.get_node("%AttackButton").disabled, str(row))
		assert_eq(actions.get_node("%AttackButton").text, "⚔ Kontratakuj", str(row))
		assert_string_starts_with(actions.get_node("%WarReasonLabel").text, row[2])

func test_own_occupied_province_can_be_recaptured() -> void:
	for player_attacks: bool in [true, false]:
		var state := _state()
		var war: War
		if player_attacks:
			war = WarManager.new().declare_war("slavic_paganism", "eastern_christianity", "border_dispute", state)
			war.state = "BATTLING"
		else:
			war = _defensive_war(state)
		war.taken_by("eastern_christianity").append("panonia")
		state.get_player_religion().prestige = 100000000
		var shell := await _shell(state)
		var actions := await _select(shell, "panonia")
		var panel: ProvinceDetailPanel = shell.get_node("%MapTab").get_node("%DetailPanel")
		var button: Button = actions.get_node("%AttackButton")
		assert_true(panel.get_node("%ActionsTitle").visible)
		assert_eq(button.text, "⚔ Odbij (szansa 100%)")
		assert_false(button.disabled)
		assert_eq(actions.get_node("%WarReasonLabel").text, "Okupuje: %s." % state.get_religion("eastern_christianity").display_name)
		for other: String in ["%WarButton", "%MissionButton", "%DiplomacyButton", "%PreachButton"]:
			assert_false(actions.get_node(other).visible, other)
		await _press(actions, "AttackButton")
		assert_eq(WarManager.new().occupier_id(war, state), "")
		assert_true(button.visible, "zostaje, więc nic nie przeskakuje pod kursorem")
		assert_true(button.disabled)
		assert_eq(actions.get_node("%WarReasonLabel").text, "Zwycięstwo! Odbita prowincja: Panonia.")
		assert_true(panel.get_node("%ActionsTitle").visible)
		state.advance_turn()
		panel.refresh()
		assert_false(button.visible)
		assert_false(actions.get_node("%WarReasonLabel").visible)
		assert_false(panel.get_node("%ActionsTitle").visible, "zwykła własna prowincja nie ma akcji")

func test_a_failed_recapture_says_why_there_is_no_second_try() -> void:
	var state := _state()
	var war := _defensive_war(state)
	war.contested_provinces = ["panonia"]
	state.get_religion("eastern_christianity").prestige = 100000000
	var actions := await _select(await _shell(state), "panonia")
	await _press(actions, "AttackButton")
	assert_eq(war.battles_won, 1)
	assert_true(actions.get_node("%AttackButton").disabled)
	assert_eq(actions.get_node("%AttackButton").text, "⚔ Odbij")
	assert_eq(actions.get_node("%WarReasonLabel").text, "Atak odparty. Obrona: %s.\nOkupuje: %s.\nTwoje wojsko już uderzyło w tej wojnie. Kolejne uderzenie w następnej turze." \
		% [state.get_religion("eastern_christianity").display_name, state.get_religion("eastern_christianity").display_name])

func test_defeated_player_cannot_recapture() -> void:
	var state := _state()
	var war := _defensive_war(state)
	war.contested_provinces = ["panonia"]
	state.get_player_religion().defeated_at_turn = 1
	var actions := await _select(await _shell(state), "panonia")
	assert_true(actions.get_node("%AttackButton").disabled)
	assert_string_contains(actions.get_node("%WarReasonLabel").text, "przegrała")
	await _press(actions, "AttackButton")
	assert_eq(war.battles_won + war.battles_lost, 0)

# Relacja, w której misjonarza można wysłać; warunki psują dopiero poszczególne testy.
func _open_mission(state: Node) -> RelationState:
	var rel := DiplomacyManager.new().get_or_create_relation(state, "slavic_paganism", "eastern_christianity")
	rel.theological_trust = 60.0
	rel.military_tension = 0.0
	var player: Religion = state.get_player_religion()
	player.axes["C"] = DiplomacyManager.MISSIONARIES_EXCLUSIVITY_BLOCK + 10.0
	player.prestige = 1000
	return rel

func test_mission_refusal_is_visible_text() -> void:
	var state := _state()
	var rel := _open_mission(state)
	var actions := await _select(await _shell(state), "tracja")
	assert_false(actions.get_node("%MissionButton").disabled)
	assert_eq(actions.get_node("%MissionReasonLabel").text, "Koszt 12⚑. Zaufanie rośnie od razu, a za 3 tury mogą przyjść idee.")
	rel.theological_trust = 20.0
	actions.refresh()
	assert_false(actions.get_node("%MissionButton").disabled, "niskie zaufanie nie blokuje")
	assert_eq(actions.get_node("%MissionReasonLabel").text, "Koszt 18⚑. Zaufają: 61%. Przyjmą podejrzliwie, bez zmiany zaufania: 19%. Odmówią: 20% (napięcie +5).")
	rel.military_tension = 90.0
	actions.refresh()
	assert_true(actions.get_node("%MissionButton").disabled)
	assert_string_contains(actions.get_node("%MissionReasonLabel").text, "apięcie za wysokie")

func test_war_on_a_defeated_religion_is_refused_with_a_reason() -> void:
	var state := _state()
	state.get_religion("eastern_christianity").defeated_at_turn = 1
	var actions := await _select(await _shell(state), "tracja")
	assert_true(actions.get_node("%WarButton").disabled)
	assert_eq(actions.get_node("%WarReasonLabel").text, UIConstants.TARGET_DEFEATED_TEXT)

func test_defeated_player_cannot_act() -> void:
	var state := _state()
	_open_mission(state)
	state.get_player_religion().defeated_at_turn = 1
	var actions := await _select(await _shell(state), "tracja")
	assert_true(actions.get_node("%WarButton").disabled)
	assert_string_contains(actions.get_node("%WarReasonLabel").text, "przegrała")
	assert_true(actions.get_node("%MissionButton").disabled)
	assert_string_contains(actions.get_node("%MissionReasonLabel").text, "przegrała")
	await _press(actions, "MissionButton")
	assert_eq(state.missionary_missions.size(), 0)
	assert_eq(state.get_player_religion().prestige, 1000)

func test_defeated_attacker_cannot_attack() -> void:
	var state := _state()
	var war := WarManager.new().declare_war("slavic_paganism", "eastern_christianity", "border_dispute", state)
	war.state = "BATTLING"
	state.get_player_religion().defeated_at_turn = 1
	var actions := await _select(await _shell(state), "tracja")
	assert_true(actions.get_node("%AttackButton").disabled)
	assert_string_contains(actions.get_node("%WarReasonLabel").text, "przegrała")
	await _press(actions, "AttackButton")
	assert_eq(war.battles_won + war.battles_lost, 0)

func test_picker_warns_about_lost_protection_only_while_it_matters() -> void:
	var state := _state()
	var actions := await _select(await _shell(state), "tracja")
	var warning: Label = actions.get_node("%CBPicker").get_node("%WarningLabel")
	for row: Array in [[1, false, true], [TurnManager.NPC_GRACE_TURNS, false, true],
			[TurnManager.NPC_GRACE_TURNS + 1, false, false], [1, true, false]]:
		state.current_turn = row[0]
		state.provoked_by_player = {"eastern_christianity": true} if row[1] else {}
		actions.refresh()
		await _press(actions, "WarButton")
		assert_true(actions.get_node("%CBPicker").visible)
		assert_eq(warning.visible, row[2], str(row))
		if row[2]:
			assert_eq(warning.text, ProvinceActions.aggression_text(state, "eastern_christianity"))

# Kto przewinął panel do przycisku, widzi też opis z ostrzeżeniem.
func test_preach_warning_fits_the_panel_at_1280x720() -> void:
	var state := _monotheist(_state())
	state.province_graph.get_province("tracja").pressure = {"eastern_christianity": 70.0, "slavic_paganism": 20.0}
	var shell := await _viewport_shell(state)
	var actions := await _select(shell, "tracja")
	await _settle()
	var info: Label = actions.get_node("%PreachInfoLabel")
	var button: Button = actions.get_node("%PreachButton")
	assert_string_contains(info.text, ProvinceActions.aggression_text(state, "eastern_christianity"))
	var scroll: ScrollContainer = shell.get_node("%MapTab").get_node("%DetailPanel").get_node("%Scroll")
	scroll.ensure_control_visible(actions.preach_card())
	await _settle()
	var area := scroll.get_global_rect().grow(1.0)
	assert_true(area.encloses(button.get_global_rect()), str(button.get_global_rect()))
	assert_true(area.encloses(info.get_global_rect()), str(info.get_global_rect()))
	assert_true(Rect2(0, 0, 1280, 720).encloses(info.get_global_rect()))

# Po wysłaniu opis się skraca i przewinięty panel się dosuwa; drugi klik nie może nic uruchomić.
func test_double_click_on_preach_does_not_hit_another_button() -> void:
	for turn: int in [1, TurnManager.NPC_GRACE_TURNS + 1]:
		var state := _monotheist(_state())
		state.current_turn = turn
		_open_mission(state)
		var shell := await _viewport_shell(state, 560)
		var actions := await _select(shell, "tracja")
		await _settle()
		var scroll: ScrollContainer = shell.get_node("%MapTab").get_node("%DetailPanel").get_node("%Scroll")
		scroll.scroll_vertical = 100000
		await _settle()
		assert_gt(scroll.scroll_vertical, 0, "przypadek wymaga przewinięcia")
		assert_false(actions.get_node("%MissionButton").disabled)
		var position := _center(actions.get_node("%PreachButton"))
		watch_signals(actions)
		_push_click(actions.get_viewport(), position)
		InputGuard.prolong(actions)
		await _settle()
		assert_signal_emitted(actions, "preachers_sent")
		await _click_at(actions.get_viewport(), position)
		assert_eq(state.preacher_missions.size(), 1, "tura %d" % turn)
		assert_eq(state.missionary_missions.size(), 0, "tura %d" % turn)
		assert_signal_not_emitted(actions, "navigate_to_diplomacy")
		assert_false(actions.get_node("%CBPicker").visible, "tura %d" % turn)
		# Blokada obejmuje oba przyciski niezależnie od tego, który wyląduje pod kursorem.
		actions.get_node("%WarButton").emit_signal("pressed")
		assert_false(actions.get_node("%CBPicker").visible, "tura %d" % turn)
		actions.get_node("%DiplomacyButton").emit_signal("pressed")
		assert_signal_not_emitted(actions, "navigate_to_diplomacy")

# Sygnał odświeża całą powłokę. Test udaje, że trwało to dłużej niż blokada: musi zostać ustawiona jeszcze raz, po nim.
func _outlast_guard(actions: ProvinceActions, during_refresh: Array[int]) -> void:
	during_refresh.append(actions._guard_until_msec)
	actions._guard_until_msec = 0

func test_the_guard_covers_the_refresh_and_starts_again_after_it() -> void:
	assert_gte(ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC, 300, "blokada krótsza niż dwuklik nic nie chroni")
	for signal_name: String in ["war_declared", "preachers_sent", "own_action_used"]:
		# Własna akcja na mapie potrzebuje religii, która ją ma: Święty Ogień u siebie.
		var own := signal_name == "own_action_used"
		var state := _state("zoroastrianism" if own else "slavic_paganism")
		state.get_player_religion().prestige = 1000
		if signal_name == "preachers_sent":
			_monotheist(state)
		var actions := await _select(await _shell(state), "persepolis" if own else "tracja")
		var during_refresh: Array[int] = []
		var before := Time.get_ticks_msec()
		if signal_name == "war_declared":
			actions.war_declared.connect(func(_id: String, _cb: String) -> void: _outlast_guard(actions, during_refresh))
			actions._on_cb_chosen(WarManager.BORDER_DISPUTE_CB, "eastern_christianity")
		elif signal_name == "preachers_sent":
			actions.preachers_sent.connect(func(_id: String) -> void: _outlast_guard(actions, during_refresh))
			actions.get_node("%PreachButton").emit_signal("pressed")
		else:
			actions.own_action_used.connect(func(_id: String) -> void: _outlast_guard(actions, during_refresh))
			actions.get_node("%OwnActionButton").emit_signal("pressed")
		assert_eq(during_refresh.size(), 1, signal_name)
		assert_gt(during_refresh.max(), 0, signal_name + ": blokada działa już w trakcie odświeżania")
		assert_gte(actions._guard_until_msec, before + ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC,
				signal_name + ": blokada liczy się od końca odświeżenia i trwa pełny czas")
		assert_lte(actions._guard_until_msec, Time.get_ticks_msec() + ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC,
				signal_name + ": blokada nie trwa dłużej niż ustawiony czas")

# Panonię okupują dwaj wrogowie: Bizancjum i islam, każdy w swojej wojnie. Zwraca obie wojny.
func _two_occupiers(state: Node) -> Array[War]:
	var first := _defensive_war(state)
	first.contested_provinces = ["panonia"]
	var second := War.new()
	second.attacker_id = "islam"
	second.defender_id = "slavic_paganism"
	second.state = "BATTLING"
	second.contested_provinces = ["panonia"]
	state.active_wars.append(second)
	return [first, second]

func test_a_recapture_result_stays_when_another_enemy_still_holds_the_province() -> void:
	var state := _state()
	var first := _two_occupiers(state)[0]
	state.get_player_religion().prestige = 100000000
	var actions := await _select(await _shell(state), "panonia")
	await _press(actions, "AttackButton")
	assert_eq(first.contested_provinces, [] as Array[String])
	assert_false(actions.get_node("%AttackButton").disabled, "druga wojna ma własne uderzenie")
	assert_eq(actions.get_node("%WarReasonLabel").text, "Zwycięstwo! Odbita prowincja: Panonia.\nOkupuje jeszcze: %s." \
		% state.get_religion("islam").display_name)

func test_a_failed_recapture_does_not_blame_the_other_occupier() -> void:
	var state := _state()
	var wars := _two_occupiers(state)
	state.get_religion("eastern_christianity").prestige = 100000000
	var actions := await _select(await _shell(state), "panonia")
	await _press(actions, "AttackButton")
	assert_eq(wars[0].battles_won, 1, "bitwę wygrywa napastnik pierwszej wojny")
	assert_false(actions.get_node("%AttackButton").disabled, "druga wojna ma własne uderzenie")
	assert_eq(actions.get_node("%WarReasonLabel").text, "Atak odparty. Obrona: %s.\nOkupuje jeszcze: %s." \
		% [state.get_religion("eastern_christianity").display_name, state.get_religion("islam").display_name])

func test_double_click_on_recapture_strikes_in_one_war_only() -> void:
	var state := _state()
	var wars := _two_occupiers(state)
	var first := wars[0]
	var second := wars[1]
	state.get_player_religion().prestige = 100000000
	var actions := await _select(await _viewport_shell(state), "panonia")
	await _settle()
	var button: Button = actions.get_node("%AttackButton")
	# Po pierwszym kliknięciu treść panelu się zmienia: przycisk ma wtedy zapas od krawędzi.
	var scroll: ScrollContainer = actions.find_parent("DetailPanel").get_node("%Scroll")
	scroll.ensure_control_visible(button)
	await _settle()
	var position := _center(button)
	# Odświeżenie trwa dłużej niż blokada: musi zostać ustawiona jeszcze raz, po nim.
	var during_refresh: Array[int] = []
	actions.province_attacked.connect(func(_id: String) -> void: _outlast_guard(actions, during_refresh))
	var before := Time.get_ticks_msec()
	_push_click(actions.get_viewport(), position)
	assert_gt(during_refresh.max(), 0, "blokada działa już w trakcie odświeżania")
	assert_gte(actions._guard_until_msec, before + ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC,
			"blokada liczy się od końca odświeżenia i trwa pełny czas")
	assert_lte(actions._guard_until_msec, Time.get_ticks_msec() + ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC,
			"blokada nie trwa dłużej niż ustawiony czas")
	InputGuard.prolong(actions)
	await _settle()
	assert_eq(first.contested_provinces, [] as Array[String])
	assert_true(button.get_global_rect().has_point(position), "test ma sens tylko, gdy przycisk jest nadal pod kursorem")
	assert_false(button.disabled)
	await _click_at(actions.get_viewport(), position)
	assert_eq(second.contested_provinces, ["panonia"] as Array[String], "drugie kliknięcie dwukliku")
	InputGuard.expire(actions)
	await _click_at(actions.get_viewport(), position)
	assert_eq(second.contested_provinces, [] as Array[String], "blokada mija")
