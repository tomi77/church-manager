extends GutTest

const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")

func _state(player_id: String = "slavic_paganism") -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	add_child_autofree(gs)
	return gs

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
	return tab.get_node("%DetailPanel").get_node("%Actions")

func _press(actions: ProvinceActions, button: String) -> void:
	actions.get_node("%" + button).emit_signal("pressed")
	await get_tree().process_frame
	await get_tree().process_frame

func _picker_buttons(actions: ProvinceActions) -> Array:
	return actions.get_node("%CBPicker").get_node("%CBList").get_children().filter(
		func(b: Node) -> bool: return not b.is_queued_for_deletion())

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
	var picker: Control = actions.get_node("%CBPicker")
	assert_true(picker.visible)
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
	assert_string_contains(actions.get_node("%WarReasonLabel").text, "Brak sąsiedztwa")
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
		"Zwycięstwo! Okupujesz: Tracja.\nWojsko utrwala okupację. Tury do kolejnego ataku: 2.")

func test_defender_sees_who_attacks() -> void:
	var state := _state()
	assert_not_null(WarManager.new().declare_war("eastern_christianity", "slavic_paganism", "border_dispute", state))
	var actions := await _select(await _shell(state), "tracja")
	assert_false(actions.get_node("%WarButton").visible)
	assert_false(actions.get_node("%AttackButton").visible)
	assert_string_contains(actions.get_node("%WarReasonLabel").text, "Bronisz się")

# Relacja, w której misjonarza można wysłać; warunki psują dopiero poszczególne testy.
func _open_mission(state: Node) -> RelationState:
	var rel := DiplomacyManager.new().get_or_create_relation(state, "slavic_paganism", "eastern_christianity")
	rel.theological_trust = DiplomacyManager.MISSIONARIES_TRUST_THRESHOLD + 20.0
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
	assert_false(actions.get_node("%MissionReasonLabel").visible)
	rel.theological_trust = 0.0
	actions.refresh()
	assert_true(actions.get_node("%MissionButton").disabled)
	assert_true(actions.get_node("%MissionReasonLabel").visible)
	assert_string_contains(actions.get_node("%MissionReasonLabel").text, "zaufanie")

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
