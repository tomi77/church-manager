extends GutTest

const ActionPanelScene := preload("res://scenes/ui/world/ActionPanel.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const InputGuard := preload("res://tests/ui/input_guard.gd")
const CoalitionScript := preload("res://scripts/engine/Coalition.gd")

func _make_state() -> Node:
	var gs: Node = GameStateScript.new()
	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("islam", religions, graph)
	return gs

func _instance(state: Node, target_id: String) -> ActionPanel:
	var p: ActionPanel = ActionPanelScene.instantiate()
	add_child_autofree(p)
	await get_tree().process_frame
	p.bind_state(state)
	p.set_target(target_id)
	return p

func test_renders_target_name():
	var state := _make_state()
	add_child_autofree(state)
	var p := await _instance(state, "western_christianity")
	var text: String = p.get_node("%TargetNameLabel").text
	assert_string_contains(text, "Chrześcijaństwo Zachodnie")

func test_alliance_disabled_when_low_prestige():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 0
	DiplomacyManager.new().get_or_create_relation(state, "islam", "western_christianity").theological_trust = 70.0
	var p := await _instance(state, "western_christianity")
	assert_true(p.get_node("%AllianceButton").disabled)
	assert_string_contains(p.get_node("%AllianceButton").tooltip_text, "Brak prestiżu")

func test_alliance_enabled_when_conditions_met():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 100
	var dm := DiplomacyManager.new()
	var rel := dm.get_or_create_relation(state, "islam", "western_christianity")
	rel.theological_trust = 70.0
	var p := await _instance(state, "western_christianity")
	assert_false(p.get_node("%AllianceButton").disabled)

func test_alliance_click_invokes_manager():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 100
	var dm := DiplomacyManager.new()
	var rel := dm.get_or_create_relation(state, "islam", "western_christianity")
	rel.theological_trust = 70.0
	var p := await _instance(state, "western_christianity")
	watch_signals(p)
	p.get_node("%AllianceButton").emit_signal("pressed")
	assert_signal_emitted(p, "state_changed")
	var rel_after := dm.get_or_create_relation(state, "islam", "western_christianity")
	assert_true(rel_after.alliance_active)

func test_interdict_disabled_when_low_prestige():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 0
	var p := await _instance(state, "western_christianity")
	assert_true(p.get_node("%InterdictButton").disabled)

func test_interdict_opens_confirm_dialog():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 100
	var p := await _instance(state, "western_christianity")
	p.get_node("%InterdictButton").emit_signal("pressed")
	assert_true(p.get_node("%ConfirmDialog").visible)

func test_interdict_confirmed_invokes_manager():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 100
	var p := await _instance(state, "western_christianity")
	p.get_node("%InterdictButton").emit_signal("pressed")
	p.get_node("%ConfirmDialog").emit_signal("confirmed")
	var target: Religion = state.get_religion("western_christianity")
	assert_eq(target.interdict_grievance_from_id, "islam")
	assert_true(target.interdict_grievance_until > state.current_turn)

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

# Okienko otwiera się nad siatką przycisków, więc drugie kliknięcie dwukliku może trafić w jego OK.
func test_the_second_click_of_a_double_click_does_not_confirm():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 100
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.disable_3d = true
	viewport.gui_embed_subwindows = true
	add_child_autofree(viewport)
	var p: ActionPanel = ActionPanelScene.instantiate()
	viewport.add_child(p)
	p.bind_state(state)
	p.set_target("western_christianity")
	for i in 4:
		await get_tree().process_frame
	_push_click(viewport, p.get_node("%InterdictButton").get_global_rect().get_center())
	var dialog: ConfirmPopup = p.get_node("%ConfirmDialog")
	var timer: Timer = p._ok_guard
	timer.paused = true	# drugie kliknięcie nie może ścigać się z zegarem
	assert_true(dialog.visible)
	assert_true(dialog.get_ok_button().disabled)
	for i in 4:
		await get_tree().process_frame
	var position := Vector2(dialog.position) + dialog.get_ok_button().get_global_rect().get_center()
	_push_click(viewport, position)
	await get_tree().process_frame
	assert_true(dialog.visible)
	assert_eq(state.get_player_religion().prestige, 100)
	timer.paused = false
	for i in 10000:
		if not dialog.get_ok_button().disabled:
			break
		await get_tree().process_frame
	assert_eq(dialog.gui_get_focus_owner(), dialog.get_ok_button(), "Enter znowu potwierdza")
	_push_click(viewport, position)
	await get_tree().process_frame
	assert_false(dialog.visible)
	assert_eq(state.get_player_religion().prestige, 100 - DiplomacyManager.INTERDICT_PRESTIGE_COST)

func test_low_trust_shows_the_odds_instead_of_a_block():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 100
	DiplomacyManager.new().get_or_create_relation(state, "islam", "western_christianity").theological_trust = 5.0
	var p := await _instance(state, "western_christianity")
	assert_false(p.get_node("%MissionariesButton").disabled)
	assert_string_contains(p.get_node("%MissionariesButton").get_parent().get_child(1).text, "Odmówią: 29% (napięcie +5).")

func test_missionaries_disabled_above_tension_threshold_with_a_reason():
	var state := _make_state()
	add_child_autofree(state)
	var player: Religion = state.get_player_religion()
	player.prestige = 100
	player.axes["C"] = 60.0
	var rel := DiplomacyManager.new().get_or_create_relation(state, "islam", "western_christianity")
	rel.theological_trust = 70.0
	rel.military_tension = DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE
	var p := await _instance(state, "western_christianity")
	var button: Button = p.get_node("%MissionariesButton")
	assert_false(button.disabled, "na progu jeszcze można")
	rel.military_tension = DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE + 1.0
	p.refresh()
	assert_true(button.disabled)
	assert_eq(button.tooltip_text, "Napięcie za wysokie (>%d)." % int(DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE))

func test_ecu_council_shows_picker_on_click():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 100
	state.get_player_religion().axes["C"] = 60.0
	var dm := DiplomacyManager.new()
	var rel := dm.get_or_create_relation(state, "islam", "western_christianity")
	rel.theological_trust = 70.0
	var p := await _instance(state, "western_christianity")
	p.get_node("%EcuCouncilButton").emit_signal("pressed")
	assert_true(p.get_node("%PickerContainer").visible)

func test_vassal_patron_visible_when_player_unsuzerained():
	var state := _make_state()
	add_child_autofree(state)
	var p := await _instance(state, "western_christianity")
	assert_true(p.get_node("%VassalPatronButton").visible)

func test_vassal_patron_hidden_when_player_is_client():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().suzerain_id = "eastern_christianity"
	var p := await _instance(state, "western_christianity")
	assert_false(p.get_node("%VassalPatronButton").visible)

func test_vassal_council_visible_only_for_clients():
	var state := _make_state()
	add_child_autofree(state)
	state.get_religion("coptic_christianity").suzerain_id = "islam"
	var p := await _instance(state, "coptic_christianity")
	assert_true(p.get_node("%VassalCouncilButton").visible)
	p.set_target("western_christianity")
	assert_false(p.get_node("%VassalCouncilButton").visible)

func test_rewanz_hidden_when_no_cb():
	var state := _make_state()
	add_child_autofree(state)
	var p := await _instance(state, "western_christianity")
	assert_false(p.get_node("%RewanzButton").visible)

func test_rewanz_visible_when_grievance_active():
	var state := _make_state()
	add_child_autofree(state)
	var player: Religion = state.get_player_religion()
	player.interdict_grievance_from_id = "western_christianity"
	player.interdict_grievance_until = state.current_turn + 5
	player.axes["C"] = 20.0
	var p := await _instance(state, "western_christianity")
	assert_true(p.get_node("%RewanzButton").visible)

func test_rewanz_confirmation_warns_only_without_a_shared_border():
	for target_id: String in ["western_christianity", "eastern_christianity"]:
		var state := _make_state()
		add_child_autofree(state)
		var player: Religion = state.get_player_religion()
		player.interdict_grievance_from_id = target_id
		player.interdict_grievance_until = state.current_turn + 5
		player.axes["C"] = 20.0
		var p := await _instance(state, target_id)
		p.get_node("%RewanzButton").emit_signal("pressed")
		var text: String = p.get_node("%ConfirmDialog").dialog_text
		assert_string_contains(text, "Wypowiedzieć wojnę? Przeciwnik: %s. Powód: Rewanż, koszt %d prestiżu. Prawo do Rewanżu jest jednorazowe." % [
			state.get_religion(target_id).display_name, WarManager.new().declare_cost("rewanz")])
		assert_eq(text.contains("nie macie wspólnej granicy"), target_id == "western_christianity", target_id)
		p.get_node("%ConfirmDialog").hide()

func test_grievance_box_visible_when_active():
	var state := _make_state()
	add_child_autofree(state)
	var player: Religion = state.get_player_religion()
	player.interdict_grievance_from_id = "western_christianity"
	player.interdict_grievance_until = state.current_turn + 5
	var p := await _instance(state, "western_christianity")
	assert_true(p.get_node("%GrievanceBox").visible)

func test_coalition_box_visible_when_targeted():
	var state := _make_state()
	add_child_autofree(state)
	var c: Coalition = CoalitionScript.new()
	c.target_id = "islam"
	c.members = ["western_christianity", "eastern_christianity"]
	state.active_coalitions.append(c)
	var p := await _instance(state, "western_christianity")
	assert_true(p.get_node("%CoalitionBox").visible)

func test_picker_execute_invokes_ecu_council():
	var state := _make_state()
	add_child_autofree(state)
	var player: Religion = state.get_player_religion()
	player.prestige = 100
	player.axes["C"] = 60.0
	player.axes["B"] = 50.0	 # B≤60: bez zniżki
	state.get_religion("western_christianity").factions.clear()	# nikt się nie sprzeciwia
	var dm := DiplomacyManager.new()
	var rel := dm.get_or_create_relation(state, "islam", "western_christianity")
	rel.theological_trust = 70.0
	var p := await _instance(state, "western_christianity")
	p.get_node("%EcuCouncilButton").emit_signal("pressed")
	InputGuard.expire(p)
	assert_true(p._council_picker.is_visible_in_tree())
	assert_false(p._picker.is_visible_in_tree())
	assert_string_contains(p.get_node("%PickerLabel").text, "Płacisz 45 prestiżu, potem obie strony zyskują po 15")
	p._council_picker.get_node("%CButton").emit_signal("pressed")
	assert_false(p.get_node("%PickerContainer").visible)
	assert_eq(player.prestige, 70)	# 100 - 30 × 1,5 (brak kontaktu) + 15
	assert_almost_eq(player.get_axis("C"), 52.0, 0.001)

func test_council_picker_shows_both_shifts_and_why_an_axis_is_closed():
	var state := _make_state()
	add_child_autofree(state)
	var player: Religion = state.get_player_religion()
	player.prestige = 100
	player.axes = {"A": 60.0, "B": 50.0, "C": 50.0, "D": 50.0}
	var west: Religion = state.get_religion("western_christianity")
	west.axes = {"A": 73.0, "B": 90.0, "C": 55.9, "D": 80.0}
	var against := Faction.new()
	against.influence = 1.0
	against.axis_preferences = [{"axis": "D", "direction": 1}]
	west.factions.clear()
	west.factions.append(against)
	DiplomacyManager.new().get_or_create_relation(state, "islam", west.id).theological_trust = 70.0
	var p := await _instance(state, west.id)
	p.get_node("%EcuCouncilButton").emit_signal("pressed")
	for row: Array in [["A", "Dogmatyzm / Mistycyzm: Ty 60 → 66.5, druga strona 73 → 66.5", false],
			["B", "Hierarchia / Równouprawnienie: Ty 50 → 58, druga strona 90 → 82", false],
			["C", "Synkretyzm / Ekskluzywizm: różnica poniżej 6", true],
			["D", "Transcendencja / Doczesność: jej frakcje są przeciw", true]]:
		var button: Button = p._council_picker.get_node("%" + row[0] + "Button")
		assert_eq(button.text, row[1])
		assert_eq(button.disabled, row[2], row[0])

func test_open_council_picker_follows_the_state():
	var state := _ready_to_act_state()
	state.get_religion("western_christianity").factions.clear()
	var p := await _instance(state, "western_christianity")
	p.get_node("%EcuCouncilButton").emit_signal("pressed")
	state.get_player_religion().axes["A"] = 10.0
	p.refresh()
	assert_string_contains(p._council_picker.get_node("%AButton").text, "Ty 10 → 18")
	state.get_player_religion().prestige = 0
	p.refresh()
	assert_false(p.get_node("%PickerContainer").visible, "wybór znika razem z prawem do soboru")

# Potwierdzenie innej akcji nie może odciąć otwartego wyboru od stanu gry.
func test_council_picker_closes_after_an_interdict_and_survives_a_cancelled_one():
	for confirmed: bool in [true, false]:
		var state := _ready_to_act_state()
		var west: Religion = state.get_religion("western_christianity")
		west.factions.clear()
		west.axes["A"] = 80.0
		var player: Religion = state.get_player_religion()
		player.axes["A"] = 50.0
		var rel := DiplomacyManager.new().get_or_create_relation(state, player.id, west.id)
		rel.theological_trust = 45.0	# interdykt zbija poniżej progu soboru
		var p := await _instance(state, west.id)
		p.get_node("%EcuCouncilButton").emit_signal("pressed")
		InputGuard.expire(p)
		p.get_node("%InterdictButton").emit_signal("pressed")
		p.get_node("%ConfirmDialog").hide()
		p.get_node("%ConfirmDialog").emit_signal("confirmed" if confirmed else "canceled")
		assert_eq(p.get_node("%PickerContainer").visible, not confirmed)
		if confirmed:
			continue
		InputGuard.expire(p)
		player.axes["A"] = 10.0
		p.refresh()
		assert_string_contains(p._council_picker.get_node("%AButton").text, "Ty 10 → 18")
		p._council_picker.get_node("%AButton").emit_signal("pressed")
		assert_almost_eq(player.get_axis("A"), 18.0, 0.001)
		assert_false(p.get_node("%PickerContainer").visible)

func _vassal_council_state() -> Node:
	var state := _ready_to_act_state()
	state.get_player_religion().axes["B"] = 80.0
	var west: Religion = state.get_religion("western_christianity")
	west.suzerain_id = "islam"
	west.axes["A"] = 50.0
	return state

func test_vassal_council_picker_closes_with_the_right_to_hold_it():
	for reason: String in ["release", "prestige"]:
		var state := _vassal_council_state()
		var p := await _instance(state, "western_christianity")
		p.get_node("%VassalCouncilButton").emit_signal("pressed")
		InputGuard.expire(p)
		assert_true(p._picker.is_visible_in_tree(), reason)
		if reason == "release":
			p.get_node("%ReleaseButton").emit_signal("pressed")
			p.get_node("%ConfirmDialog").hide()
			p.get_node("%ConfirmDialog").emit_signal("confirmed")
		else:
			state.get_player_religion().prestige = DiplomacyManager.VASSAL_COUNCIL_PRESTIGE_COST - 1
			p.refresh()
		assert_false(p.get_node("%PickerContainer").visible, reason)

func test_vassal_council_works_after_a_cancelled_interdict():
	var state := _vassal_council_state()
	var p := await _instance(state, "western_christianity")
	p.get_node("%VassalCouncilButton").emit_signal("pressed")
	InputGuard.expire(p)
	p._picker.get_node("%AButton").emit_signal("pressed")
	p._picker.get_node("%DeltaPlus5Button").emit_signal("pressed")
	p.get_node("%InterdictButton").emit_signal("pressed")
	p.get_node("%ConfirmDialog").hide()
	p.get_node("%ConfirmDialog").emit_signal("canceled")
	InputGuard.expire(p)
	p.refresh()
	assert_true(p._picker.is_visible_in_tree())
	p._picker.get_node("%ExecuteButton").emit_signal("pressed")
	assert_almost_eq(state.get_religion("western_christianity").get_axis("A"), 55.0, 0.001)
	assert_false(p.get_node("%PickerContainer").visible)

const ACTION_BUTTONS: Array[String] = [
	"AllianceButton", "InterdictButton", "MissionariesButton", "EcuCouncilButton",
	"VassalPatronButton", "VassalClientButton", "VassalCouncilButton", "RewanzButton",
	"BreakAllianceButton", "RenounceButton", "ReleaseButton",
]

# Warunki, przy których bez klęski i końca gry akcje byłyby dostępne.
func _ready_to_act_state() -> Node:
	var state := _make_state()
	add_child_autofree(state)
	var player: Religion = state.get_player_religion()
	player.prestige = 1000
	player.axes["C"] = 60.0
	player.interdict_grievance_from_id = "western_christianity"
	player.interdict_grievance_until = state.current_turn + 5
	DiplomacyManager.new().get_or_create_relation(state, "islam", "western_christianity").theological_trust = 70.0
	return state

func _close(state: Node, reason: String) -> void:
	if reason == "defeated":
		state.get_player_religion().defeated_at_turn = state.current_turn
	else:
		state.game_outcome = GameOutcome.new()

func _assert_nothing_changed(state: Node, label: String) -> void:
	assert_eq(state.get_player_religion().prestige, 1000, label)
	assert_eq(state.get_player_religion().suzerain_id, "", label)
	assert_eq(state.get_religion("western_christianity").suzerain_id, "", label)
	assert_eq(state.get_religion("western_christianity").interdict_grievance_from_id, "", label)
	assert_false(DiplomacyManager.new().get_or_create_relation(state, "islam", "western_christianity").alliance_active, label)
	assert_eq(state.missionary_missions.size(), 0, label)
	assert_eq(state.active_wars.size(), 0, label)

func test_closed_game_disables_every_action_with_a_reason():
	for reason: String in ["defeated", "game_over"]:
		var state := _ready_to_act_state()
		var p := await _instance(state, "western_christianity")
		assert_false(p.get_node("%AllianceButton").disabled, reason)
		assert_false(p.get_node("%ClosedLabel").visible, reason)
		_close(state, reason)
		p.refresh()
		var text: String = ProvinceActions.DEFEATED_TEXT if reason == "defeated" else ProvinceActions.GAME_OVER_TEXT
		assert_true(p.get_node("%ClosedLabel").visible, reason)
		assert_eq(p.get_node("%ClosedLabel").text, text, reason)
		for button_name: String in ACTION_BUTTONS:
			var button: Button = p.get_node("%" + button_name)
			assert_true(button.disabled, "%s %s" % [reason, button_name])
			assert_eq(button.tooltip_text.get_slice("\n", button.tooltip_text.get_slice_count("\n") - 1), text,
				"%s %s" % [reason, button_name])
			button.emit_signal("pressed")
		assert_false(p.get_node("%ConfirmDialog").visible, reason)
		assert_false(p.get_node("%PickerContainer").visible, reason)
		_assert_nothing_changed(state, reason)

func test_closing_the_game_closes_open_picker_and_confirmation():
	for reason: String in ["defeated", "game_over"]:
		for button_name: String in ["EcuCouncilButton", "InterdictButton"]:
			var label := "%s %s" % [reason, button_name]
			var state := _ready_to_act_state()
			var p := await _instance(state, "western_christianity")
			p.get_node("%" + button_name).emit_signal("pressed")
			assert_true(p.get_node("%PickerContainer").visible or p.get_node("%ConfirmDialog").visible, label)
			_close(state, reason)
			p.refresh()
			assert_false(p.get_node("%PickerContainer").visible, label)
			assert_false(p.get_node("%ConfirmDialog").visible, label)

# Stan mógł się zamknąć bez refresh(), więc bronią się też same handlery.
func test_picker_and_confirmation_do_nothing_after_the_game_closes():
	for reason: String in ["defeated", "game_over"]:
		for action: String in ["sobor_ekum", "interdykt", "rewanz"]:
			var label := "%s %s" % [reason, action]
			var state := _ready_to_act_state()
			var p := await _instance(state, "western_christianity")
			if action == "sobor_ekum":
				p._show_picker(action)
			else:
				p._request_confirm(action)
			_close(state, reason)
			watch_signals(p)
			if action == "sobor_ekum":
				p._council_picker.emit_signal("axis_chosen", "C")
			else:
				p.get_node("%ConfirmDialog").emit_signal("confirmed")
			assert_signal_not_emitted(p, "state_changed", label)
			_assert_nothing_changed(state, label)
			p.get_node("%ConfirmDialog").hide()

func test_interdict_on_a_defeated_religion_is_blocked_with_a_reason():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 100
	var p := await _instance(state, "western_christianity")
	assert_false(p.get_node("%InterdictButton").disabled)
	var target: Religion = state.get_religion("western_christianity")
	target.interdict_immunity_until = state.current_turn + 3
	p.refresh()
	assert_eq(p.get_node("%InterdictButton").tooltip_text,
		"Działa jak interdykt.\nReligia odporna na potępienie do tury %d." % (state.current_turn + 2))
	target.interdict_immunity_until = 0
	state.get_religion("western_christianity").defeated_at_turn = 1
	p.refresh()
	assert_true(p.get_node("%InterdictButton").disabled)
	assert_eq(p.get_node("%InterdictButton").tooltip_text, "Działa jak interdykt.\nTa religia już przegrała.")

func test_interdict_button_says_when_the_religion_can_be_condemned_again():
	var state := _make_state()
	add_child_autofree(state)
	state.current_turn = 5
	state.get_player_religion().prestige = 100
	var p := await _instance(state, "western_christianity")
	var button: Button = p.get_node("%InterdictButton")
	button.emit_signal("pressed")
	p.get_node("%ConfirmDialog").emit_signal("confirmed")
	p.get_node("%ConfirmDialog").hide()
	assert_true(button.disabled)
	assert_eq(button.tooltip_text, "Działa jak interdykt.\nTę religię możesz potępić ponownie od tury 15.")
	p.set_target("eastern_christianity")
	assert_false(button.disabled, "inna religia bez limitu")
	p.set_target("western_christianity")
	state.current_turn = 14
	p.refresh()
	assert_true(button.disabled)
	state.current_turn = 15
	p.refresh()
	assert_false(button.disabled)

func test_interdict_confirmation_names_the_joiners():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 100
	var p := await _instance(state, "western_christianity")
	p.get_node("%InterdictButton").emit_signal("pressed")
	assert_false(p.get_node("%ConfirmDialog").dialog_text.contains("dołączą"))
	DiplomacyManager.new().get_or_create_relation(state, "slavic_paganism", "western_christianity").military_tension = 60.0
	p.get_node("%ConfirmDialog").hide()
	p.get_node("%InterdictButton").emit_signal("pressed")
	assert_string_contains(p.get_node("%ConfirmDialog").dialog_text,
		"dołączą: %s." % state.get_religion("slavic_paganism").display_name)
	p.get_node("%ConfirmDialog").hide()

func test_interdict_confirmation_warns_about_lost_protection_only_while_it_matters():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 100
	var p := await _instance(state, "western_christianity")
	for religion: Religion in state.all_religions():
		if not religion.id in ["islam", "western_christianity"]:
			DiplomacyManager.new().get_or_create_relation(state, religion.id, "western_christianity").military_tension = 60.0
	for row: Array in [[1, false, true], [TurnManager.NPC_GRACE_TURNS, false, true],
			[TurnManager.NPC_GRACE_TURNS + 1, false, false], [1, true, false]]:
		state.current_turn = row[0]
		state.provoked_by_player = {"western_christianity": true} if row[1] else {}
		p.get_node("%InterdictButton").emit_signal("pressed")
		var dialog: ConfirmPopup = p.get_node("%ConfirmDialog")
		assert_eq(dialog.dialog_text.contains(ProvinceActions.aggression_text(state, "western_christianity")), row[2], str(row))
		await get_tree().process_frame
		var box: Vector2 = dialog.get_node("Center/Panel").size
		assert_true(box.x <= 1280 and box.y <= 720, "okienko %s" % box)
		dialog.hide()

# Uraza wobec Zachodu do tury 15 (wyłącznie); trwa tura 10.
func _grieved_state() -> Node:
	var state := _make_state()
	add_child_autofree(state)
	state.current_turn = 10
	var player: Religion = state.get_player_religion()
	player.prestige = 1000
	player.interdict_grievance_from_id = "western_christianity"
	player.interdict_grievance_until = 15
	return state

func test_grievance_box_shows_the_real_last_turn():
	var state := _grieved_state()
	var p := await _instance(state, "western_christianity")
	assert_string_contains(p.get_node("%GrievanceLabel").text, "dostępne do tury 14 (jeszcze przez 5 tur)")
	assert_false(p.get_node("%RewanzButton").disabled)
	state.current_turn = 14
	p.refresh()
	assert_true(p.get_node("%RewanzButton").visible, "ostatnia tura")
	assert_string_contains(p.get_node("%GrievanceLabel").text, "do tury 14 (jeszcze przez 1 turę)")
	state.current_turn = 15
	p.refresh()
	assert_false(p.get_node("%RewanzButton").visible)
	assert_false(p.get_node("%GrievanceBox").visible)
	state.current_turn = 10
	p.set_target("eastern_christianity")
	assert_false(p.get_node("%RewanzButton").visible, "uraza dotyczy innej religii")
	assert_false(p.get_node("%GrievanceBox").visible, "uraza dotyczy innej religii")

func test_blocked_rewanz_stays_visible_with_the_shared_reason():
	for reason: String in ["prestige", "alliance", "vassal", "coalition", "at_war", "attacker_exhausted", "defender_exhausted"]:
		var state := _grieved_state()
		var player: Religion = state.get_player_religion()
		match reason:
			"prestige": player.prestige = 0
			"alliance": DiplomacyManager.new().get_or_create_relation(state, "islam", "western_christianity").alliance_active = true
			"vassal": player.suzerain_id = "western_christianity"
			"coalition":
				var coalition: Coalition = CoalitionScript.new()
				coalition.target_id = "eastern_christianity"
				coalition.members = ["islam", "western_christianity"]
				state.active_coalitions.append(coalition)
			"at_war":
				var war := War.new()
				war.attacker_id = "western_christianity"
				war.defender_id = "islam"
				state.active_wars.append(war)
			"attacker_exhausted": player.war_weariness = 85.0
			"defender_exhausted": state.get_religion("western_christianity").war_weariness = 85.0
		var p := await _instance(state, "western_christianity")
		var button: Button = p.get_node("%RewanzButton")
		var box: String = p.get_node("%GrievanceLabel").text
		assert_true(button.visible, reason)
		assert_true(button.disabled, reason)
		assert_string_contains(button.tooltip_text, ProvinceActions.DECLARE_BLOCK_TEXTS[reason])
		assert_string_contains(box, button.tooltip_text)
		assert_false(box.contains("dostępne do tury"), reason)
		assert_eq(box.count("po turze 14"), 1, "termin podany raz: " + reason)

func test_rewanz_against_a_defeated_religion_shows_only_the_reason():
	var state := _grieved_state()
	var west: Religion = state.get_religion("western_christianity")
	west.defeated_at_turn = 5
	var p := await _instance(state, west.id)
	assert_true(p.get_node("%RewanzButton").disabled)
	assert_eq(p.get_node("%RewanzButton").tooltip_text, UIConstants.TARGET_DEFEATED_TEXT)
	assert_eq(p.get_node("%GrievanceLabel").text,
		"⚠ Interdykt przeciw Tobie, autor: %s.\n%s" % [west.display_name, UIConstants.TARGET_DEFEATED_TEXT])

func test_exhaustion_text_does_not_suggest_waiting():
	var state := _grieved_state()
	state.get_player_religion().war_weariness = 85.0
	var p := await _instance(state, "western_christianity")
	assert_string_contains(p.get_node("%GrievanceLabel").text, "Rewanż i tak wygaśnie po turze 14.")

func test_breaking_an_alliance_needs_confirmation():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 100
	var rel := DiplomacyManager.new().get_or_create_relation(state, "islam", "western_christianity")
	var p := await _instance(state, "western_christianity")
	assert_true(p.get_node("%AllianceButton").visible)
	assert_false(p.get_node("%BreakAllianceButton").visible)
	rel.alliance_active = true
	p.refresh()
	assert_false(p.get_node("%AllianceButton").visible)
	assert_true(p.get_node("%BreakAllianceButton").visible)
	p.get_node("%BreakAllianceButton").emit_signal("pressed")
	assert_true(rel.alliance_active, "dopiero po potwierdzeniu")
	assert_string_contains(p.get_node("%ConfirmDialog").dialog_text, "10 prestiżu")
	assert_string_contains(p.get_node("%ConfirmDialog").dialog_text, "napięcie rośnie o 20")
	assert_eq(p.get_node("%ConfirmDialog").get_cancel_button().text, "Anuluj")
	p.get_node("%ConfirmDialog").emit_signal("confirmed")
	p.get_node("%ConfirmDialog").hide()
	assert_false(rel.alliance_active)
	assert_eq(state.get_player_religion().prestige, 90)
	assert_true(p.get_node("%AllianceButton").visible)

func test_leaving_vassalage_needs_confirmation():
	for as_vassal: bool in [true, false]:
		var state := _make_state()
		add_child_autofree(state)
		var player: Religion = state.get_player_religion()
		player.prestige = 100
		var target: Religion = state.get_religion("western_christianity")
		var client: Religion = player if as_vassal else target
		client.suzerain_id = target.id if as_vassal else player.id
		var p := await _instance(state, target.id)
		assert_eq(p.get_node("%RenounceButton").visible, as_vassal)
		assert_eq(p.get_node("%ReleaseButton").visible, not as_vassal)
		p.get_node("%RenounceButton" if as_vassal else "%ReleaseButton").emit_signal("pressed")
		assert_ne(client.suzerain_id, "", "dopiero po potwierdzeniu")
		p.get_node("%ConfirmDialog").emit_signal("confirmed")
		p.get_node("%ConfirmDialog").hide()
		assert_eq(client.suzerain_id, "")
		assert_eq(player.prestige, 90 if as_vassal else 100)
		assert_false(p.get_node("%RenounceButton").visible)
		assert_false(p.get_node("%ReleaseButton").visible)

func test_the_break_in_patronage_is_announced_before_and_after_the_click():
	var state := _make_state()
	add_child_autofree(state)
	state.current_turn = 30
	var west: Religion = state.get_religion("western_christianity")
	west.suzerain_id = "islam"
	DiplomacyManager.new().get_or_create_relation(state, "islam", west.id).theological_trust = 60.0
	var p := await _instance(state, west.id)
	var dialog: ConfirmPopup = p.get_node("%ConfirmDialog")
	p.get_node("%ReleaseButton").emit_signal("pressed")
	assert_string_contains(dialog.dialog_text, "napięcie spada o 10")
	assert_string_contains(dialog.dialog_text, "Do patronatu możecie wrócić od tury 40.")
	dialog.emit_signal("confirmed")
	dialog.hide()
	InputGuard.expire(p)
	for button: String in ["VassalPatronButton", "VassalClientButton"]:
		assert_true(p.get_node("%" + button).visible, button)
		assert_true(p.get_node("%" + button).disabled, button)
		assert_eq(p.get_node("%" + button).tooltip_text, "Po rozstaniu możecie wrócić do patronatu od tury 40.")
	state.current_turn = 40
	p.refresh()
	assert_false(p.get_node("%VassalPatronButton").tooltip_text.contains("Po rozstaniu"))
	state.get_player_religion().suzerain_id = west.id
	p.refresh()
	p.get_node("%RenounceButton").emit_signal("pressed")
	assert_string_contains(dialog.dialog_text, "Do patronatu możecie wrócić od tury 50.")
	dialog.hide()

func test_panel_shows_the_trait_of_the_selected_religion() -> void:
	var state := _make_state()
	add_child_autofree(state)
	var panel := await _instance(state, "eastern_christianity")
	var label: Label = panel.get_node("%TraitLabel")
	assert_eq(label.text, "Cecha: Cezaropapizm. Napięcie frakcji tej religii rośnie co turę o 25% wolniej.")
	state.get_religion("eastern_christianity").trait_id = ""
	panel.refresh()
	assert_false(label.visible, "religia ze schizmy nie ma cechy")

func _rows(p: ActionPanel) -> Array:
	return p.get_node("%Rows").get_children().filter(func(row: Control) -> bool: return row.visible)

# Najpierw to, co można zrobić; obok każdego przycisku skutek albo powód blokady.
func test_actions_are_split_into_available_and_blocked_with_a_text_each() -> void:
	var state := _ready_to_act_state()
	var p := await _instance(state, "western_christianity")
	for prestige: int in [1000, 0]:
		state.get_player_religion().prestige = prestige
		p.refresh()
		var rows := _rows(p)
		var blocked := false
		var counts := [0, 0]
		assert_eq(rows[0], p.get_node("%AvailableLabel"))
		for row: Control in rows.slice(1):
			if row == p.get_node("%BlockedLabel"):
				blocked = true
				continue
			var button: Button = row.get_child(0)
			counts[int(blocked)] += 1
			assert_eq(button.disabled, blocked, button.name)
			assert_ne(row.get_child(1).text, "", button.name)
			if blocked:
				assert_string_ends_with(button.tooltip_text, row.get_child(1).text)
		assert_gt(counts[0], 0)
		assert_gt(counts[1], 0)

func test_a_row_that_changes_groups_keeps_the_focus() -> void:
	var state := _ready_to_act_state()
	var p := await _instance(state, "western_christianity")
	var button: Button = p.get_node("%InterdictButton")
	button.grab_focus()
	state.get_player_religion().prestige = 0
	p.refresh()
	assert_true(button.disabled)
	assert_true(button.has_focus())

func test_bars_show_the_value_and_the_nearest_threshold() -> void:
	var state := _make_state()
	add_child_autofree(state)
	var rel := DiplomacyManager.new().get_or_create_relation(state, "islam", "western_christianity")
	var p := await _instance(state, "western_christianity")
	for row: Array in [[15.0, "wspólna narada: ponad 40"], [35.0, "wspólna narada: ponad 40"], [45.0, "sojusz: od 50"], [80.0, "sojusz: od 50"]]:
		rel.theological_trust = row[0]
		p.refresh()
		assert_eq(p.get_node("%TrustBar").get_node("%Bar").value, row[0])
		assert_eq(p.get_node("%TrustBar").get_node("%MarkLabel").text, row[1])
	for row: Array in [[10.0, "sojusz: poniżej 50"], [90.0, "rozmowy: do 85"]]:
		rel.military_tension = row[0]
		p.refresh()
		assert_eq(p.get_node("%TensionBar").get_node("%MarkLabel").text, row[1])
	assert_eq(p.get_node("%EconomyBar").get_node("%MarkLabel").text, "sojusz: od 60")

# Drugi klik dwukliku: wiersze przeszły między grupami, więc pod kursorem może leżeć inna akcja.
func test_every_immediate_action_guards_the_next_click() -> void:
	for action: String in ["AllianceButton", "MissionariesButton", "VassalPatronButton", "VassalClientButton", "council", "vassal_council"]:
		var state := _vassal_council_state() if action == "vassal_council" else _ready_to_act_state()
		var west: Religion = state.get_religion("western_christianity")
		west.factions.clear()
		west.axes = {"A": 40.0, "B": 50.0, "C": 50.0, "D": 50.0}
		if action == "VassalPatronButton":
			for province: Province in state.province_graph.provinces_with_owner("eastern_christianity"):
				province.owner = "islam"
			DiplomacyManager.new().get_or_create_relation(state, west.id, "slavic_paganism").military_tension = 80.0
		var p := await _instance(state, west.id)
		match action:
			"council":
				p.get_node("%EcuCouncilButton").pressed.emit()
				InputGuard.expire(p)
				p._council_picker.get_node("%AButton").pressed.emit()
			"vassal_council":
				p.get_node("%VassalCouncilButton").pressed.emit()
				InputGuard.expire(p)
				p._picker.executed.emit("A", 5.0)
			_:
				assert_false(p.get_node("%" + action).disabled, action)
				p.get_node("%" + action).pressed.emit()
		InputGuard.prolong(p)
		var prestige: int = state.get_player_religion().prestige
		p.get_node("%InterdictButton").pressed.emit()
		assert_false(p.get_node("%ConfirmDialog").visible, action)
		assert_eq(state.get_player_religion().prestige, prestige, action)

func test_confirmation_names_the_action_covers_the_game_and_closes_with_escape() -> void:
	var state := _ready_to_act_state()
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.gui_embed_subwindows = true
	add_child_autofree(viewport)
	var p: ActionPanel = ActionPanelScene.instantiate()
	viewport.add_child(p)
	p.bind_state(state)
	p.set_target("western_christianity")
	var dialog: ConfirmPopup = p.get_node("%ConfirmDialog")
	for row: Array in [["InterdictButton", "Ogłoś potępienie"], ["RewanzButton", "Wypowiedz wojnę"]]:
		InputGuard.expire(p)
		p.get_node("%" + row[0]).pressed.emit()
		assert_eq(dialog.get_ok_button().text, row[1])
		assert_eq(Rect2i(dialog.position, dialog.size), Rect2i(0, 0, 1280, 720))
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.pressed = true
		dialog.push_input(event)
		assert_false(dialog.visible)
	assert_eq(state.get_player_religion().prestige, 1000)

# Spec 23 etap 9b: koszt na przycisku to koszt po doktrynie, ten sam, który zostanie pobrany.
func test_the_shown_cost_matches_the_charge_at_both_ends_of_hierarchy():
	for value: float in [DoctrineEffects.HIGH, DoctrineEffects.LOW]:
		var state := _make_state()
		add_child_autofree(state)
		var player: Religion = state.get_player_religion()
		player.axes["B"] = value
		player.prestige = 100
		DiplomacyManager.new().get_or_create_relation(state, "islam", "eastern_christianity").theological_trust = 70.0
		var p := await _instance(state, "eastern_christianity")
		var cost := DiplomacyManager.new().action_cost(state, DiplomacyManager.MISSIONARIES_PRESTIGE_COST,
			"islam", "eastern_christianity")
		assert_ne(cost, DiplomacyManager.MISSIONARIES_PRESTIGE_COST, str(value))
		assert_string_contains(p.get_node("%MissionariesButton").text, "(%d⚑)" % cost)
		p.get_node("%MissionariesButton").pressed.emit()
		assert_eq(player.prestige, 100 - cost, str(value))

# --- Zwierzchnictwo a własne zwycięstwo (spec 23 etap 9b-2) ---

const PATRON_NOTE := "Dopóki masz patrona, nie naliczasz własnego zwycięstwa."

func _client_offer_state(own_turns: int) -> Node:
	var state := _ready_to_act_state()
	state.victory_progress["islam"] = {"islam_caliphate_turns": own_turns}
	for province: Province in state.province_graph.provinces_with_owner("eastern_christianity"):
		province.owner = "western_christianity"
	DiplomacyManager.new().get_or_create_relation(state, "western_christianity", "slavic_paganism").military_tension = 80.0
	return state

func test_becoming_a_vassal_warns_that_the_own_victory_will_not_count() -> void:
	var state := _client_offer_state(0)
	var p := await _instance(state, "western_christianity")
	var button: Button = p.get_node("%VassalClientButton")
	assert_false(button.disabled, button.tooltip_text)
	assert_eq(button.tooltip_text, PATRON_NOTE)
	assert_string_ends_with(button.get_parent().get_child(1).text, PATRON_NOTE)

func test_becoming_a_vassal_without_a_countdown_needs_no_confirmation() -> void:
	var state := _client_offer_state(0)
	var p := await _instance(state, "western_christianity")
	p.get_node("%VassalClientButton").pressed.emit()
	assert_false(p.get_node("%ConfirmDialog").visible)
	assert_eq(state.get_player_religion().suzerain_id, "western_christianity")

func test_becoming_a_vassal_during_a_countdown_needs_confirmation() -> void:
	for confirmed: bool in [false, true]:
		var state := _client_offer_state(3)
		var p := await _instance(state, "western_christianity")
		var dialog: ConfirmPopup = p.get_node("%ConfirmDialog")
		p.get_node("%VassalClientButton").pressed.emit()
		assert_true(dialog.visible)
		assert_eq(dialog.get_ok_button().text, "Zostań wasalem")
		assert_eq(dialog.dialog_text, "Zostać wasalem? Patron: %s.\n" % state.get_religion("western_christianity").display_name
			+ "Odliczanie do własnego zwycięstwa (Pełen Kalifat, 3/%d) przepadnie.\n" % VictoryManager.UNIQUE_VICTORY_TURNS_REQUIRED
			+ PATRON_NOTE)
		assert_eq(state.get_player_religion().suzerain_id, "", "dopiero po potwierdzeniu")
		await get_tree().process_frame
		var box: Vector2 = dialog.get_node("Center/Panel").size
		assert_true(box.x <= 1280 and box.y <= 720, "okienko %s" % box)
		dialog.emit_signal("confirmed" if confirmed else "canceled")
		dialog.hide()
		assert_eq(state.get_player_religion().suzerain_id, "western_christianity" if confirmed else "")

func test_releasing_a_vassal_says_its_lands_stop_counting() -> void:
	var state := _make_state()
	add_child_autofree(state)
	state.get_religion("western_christianity").suzerain_id = "islam"
	var p := await _instance(state, "western_christianity")
	p.get_node("%ReleaseButton").pressed.emit()
	var dialog: ConfirmPopup = p.get_node("%ConfirmDialog")
	assert_string_contains(dialog.dialog_text, "\nZiemie tego wasala przestaną się liczyć do Twojego własnego zwycięstwa.")
	dialog.hide()

