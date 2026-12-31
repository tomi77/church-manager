extends GutTest

const ActionsScene := preload("res://scenes/ui/map/ProvinceActions.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const OldStart := preload("res://tests/old_start.gd")

func _make_state() -> Node:
	var gs: Node = GameStateScript.new()
	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("islam", religions, graph)
	return gs

func _instance(state: Node, province_id: String) -> ProvinceActions:
	var pa: ProvinceActions = ActionsScene.instantiate()
	add_child_autofree(pa)
	await get_tree().process_frame
	pa.bind(state, province_id)
	return pa

func test_actions_hidden_when_player_owns_province():
	var state := _make_state()
	OldStart.apply(state)
	add_child_autofree(state)
	# islam = player; mezopotamia owner=islam
	var pa := await _instance(state, "mezopotamia")
	assert_false(pa.get_node("%WarButton").visible)
	assert_false(pa.get_node("%MissionButton").visible)
	assert_false(pa.get_node("%DiplomacyButton").visible)

func test_diplomacy_button_always_visible_for_foreign_province():
	var state := _make_state()
	add_child_autofree(state)
	var pa := await _instance(state, "lewant")	# owner=eastern_christianity
	assert_true(pa.get_node("%DiplomacyButton").visible)

func test_diplomacy_button_emits_navigate_signal():
	var state := _make_state()
	add_child_autofree(state)
	var pa := await _instance(state, "lewant")
	watch_signals(pa)
	pa.get_node("%DiplomacyButton").emit_signal("pressed")
	assert_signal_emitted_with_parameters(pa, "navigate_to_diplomacy", ["eastern_christianity"])

func test_war_button_disabled_without_neighbor_province():
	var state := _make_state()
	add_child_autofree(state)
	# Islam ma tylko Arabię Północną, a ta nie sąsiaduje z Egiptem.
	var pa := await _instance(state, "egipt")
	var btn: Button = pa.get_node("%WarButton")
	assert_true(btn.visible, "War button must be visible for foreign province")
	assert_true(btn.disabled, "War button must be disabled without neighbor")

func test_war_button_enabled_with_guaranteed_cb():
	var state := _make_state()
	OldStart.apply(state)
	add_child_autofree(state)
	var zoroastrianism: Religion = state.get_religion("zoroastrianism")
	zoroastrianism.parent_religion_id = "islam"
	# mezopotamia (islam) sąsiaduje z persja (zoroastrianism) — check first
	var pa := await _instance(state, "persja")
	var btn: Button = pa.get_node("%WarButton")
	assert_true(btn.visible)
	assert_false(btn.disabled, "War must be enabled given guaranteed CB + neighbor")

func test_cb_picker_cancel_refreshes_actions():
	var state := _make_state()
	OldStart.apply(state)
	add_child_autofree(state)
	var zoroastrianism: Religion = state.get_religion("zoroastrianism")
	zoroastrianism.parent_religion_id = "islam"
	var pa := await _instance(state, "persja")
	var picker := pa.get_node("%CBPicker")
	# War was enabled in setup — open picker (simulate multi-CB scenario)
	# Force visible state, then trigger cancel
	picker.visible = true
	picker.emit_signal("cancelled")
	# After cancel, picker hides itself in _on_cancel before emitting; verify war button still in coherent state
	var btn: Button = pa.get_node("%WarButton")
	assert_true(btn.visible)
	assert_false(btn.disabled, "War button must remain enabled after cancel (CBs still available)")

func test_preach_button_sends_and_shows_the_mission():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 50
	var pa := await _instance(state, "lewant")
	var btn: Button = pa.get_node("%PreachButton")
	assert_true(btn.visible)
	assert_false(btn.disabled, "zaufanie 0 nie przeszkadza")
	assert_string_contains(pa.get_node("%PreachInfoLabel").text, "Koszt 20 prestiżu")
	watch_signals(pa)
	btn.emit_signal("pressed")
	assert_signal_emitted_with_parameters(pa, "preachers_sent", ["lewant"])
	assert_eq(state.get_player_religion().prestige, 30)
	assert_true(btn.disabled)
	assert_string_contains(pa.get_node("%PreachInfoLabel").text, "jeszcze przez 6 tur")

# Opis i przycisk w jednej ramce, przycisk zawsze na górze: wiadomo, co do czego należy.
func test_every_action_has_its_own_card_with_the_button_first() -> void:
	var state := _make_state()
	add_child_autofree(state)
	for foreign: String in ["lewant", "rzym"]:	# z granicą i bez niej
		var pa := await _instance(state, foreign)
		var button: Button = pa.get_node("%PreachButton")
		assert_same(pa.get_node("%PreachInfoLabel").get_parent(), button.get_parent(), foreign)
		assert_eq(button.get_index(), 0, foreign)
		for card: Control in pa.find_children("*Card", "PanelContainer", false):
			assert_eq(card.visible, card.find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.visible), "%s %s" % [foreign, card.name])

func test_preach_button_explains_every_refusal():
	var state := _make_state()
	add_child_autofree(state)
	var player: Religion = state.get_player_religion()
	player.prestige = 0
	for row: Array in [["lewant", "prestiżu"], ["egipt", "sąsiad"]]:
		var pa := await _instance(state, row[0])
		assert_true(pa.get_node("%PreachButton").disabled, row[0])
		assert_string_contains(pa.get_node("%PreachInfoLabel").text, row[1])
	var pa_lewant := await _instance(state, "lewant")
	var info: Label = pa_lewant.get_node("%PreachInfoLabel")
	var war := War.new()
	war.attacker_id = "islam"
	war.defender_id = "eastern_christianity"
	state.active_wars.append(war)
	pa_lewant.refresh()
	assert_eq(info.text, ProvinceActions.PREACH_BLOCK_TEXTS["at_war"])
	state.active_wars.clear()
	var rel := DiplomacyManager.new().get_or_create_relation(state, "islam", "eastern_christianity")
	rel.alliance_active = true
	pa_lewant.refresh()
	assert_eq(info.text, ProvinceActions.PREACH_BLOCK_TEXTS["alliance"])
	rel.alliance_active = false
	for id: String in ["mekka", "medyna"]:
		var mission := PreacherMission.new()
		mission.source_id = "islam"
		mission.province_id = id
		state.preacher_missions.append(mission)
	pa_lewant.refresh()
	assert_eq(info.text, "Masz już %d misje w drodze." % PreacherManager.MAX_PLAYER_MISSIONS)
	for province: Province in state.province_graph.provinces_with_owner("eastern_christianity"):
		if province.id != "lewant":
			province.owner = "islam"
	pa_lewant.refresh()
	assert_eq(info.text, ProvinceActions.PREACH_BLOCK_TEXTS["last_province"])
	player.defeated_at_turn = 1
	var defeated := await _instance(state, "lewant")
	assert_eq(defeated.get_node("%PreachInfoLabel").text, ProvinceActions.DEFEATED_TEXT)

func test_preach_info_keeps_the_mission_when_another_block_appears():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 50
	var pa := await _instance(state, "lewant")
	var info: Label = pa.get_node("%PreachInfoLabel")
	assert_true(PreacherManager.new().dispatch(state, "islam", "lewant"))
	var war := War.new()
	war.attacker_id = "islam"
	war.defender_id = "eastern_christianity"
	state.active_wars.append(war)
	pa.refresh()
	assert_string_contains(info.text, "działają tu jeszcze przez 6 tur")
	assert_false(info.text.contains("nie przejdą"), "nie zaprzecza trwającej misji")
	assert_true(pa.get_node("%PreachButton").disabled)
	# Po klęsce tury już nie biegną dla gracza, więc odliczanie byłoby nieprawdą.
	state.get_player_religion().defeated_at_turn = 1
	pa.refresh()
	assert_eq(info.text, ProvinceActions.DEFEATED_TEXT)

func test_preach_button_hidden_on_own_province():
	var state := _make_state()
	OldStart.apply(state)
	add_child_autofree(state)
	var pa := await _instance(state, "mezopotamia")
	assert_false(pa.get_node("%PreachButton").visible)
	assert_false(pa.get_node("%PreachInfoLabel").visible)

func test_preach_warns_about_lost_protection_only_while_it_matters():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 100
	var pa := await _instance(state, "lewant")
	var info: Label = pa.get_node("%PreachInfoLabel")
	# Tura, czy wschód był już atakowany → czy ostrzegać.
	for row: Array in [[1, false, true], [TurnManager.NPC_GRACE_TURNS, false, true],
			[TurnManager.NPC_GRACE_TURNS + 1, false, false], [1, true, false]]:
		state.current_turn = row[0]
		state.provoked_by_player = {"eastern_christianity": true} if row[1] else {}
		pa.refresh()
		assert_false(pa.get_node("%PreachButton").disabled)
		assert_eq(info.text.contains(ProvinceActions.aggression_text(state, "eastern_christianity")), row[2], str(row))

# Cecha religii zmienia limit misji i presję, więc teksty nie mogą cytować samych stałych (spec 23, etap 8a).
func test_preaching_texts_follow_the_traits() -> void:
	var state := _make_state()
	OldStart.apply(state)
	add_child_autofree(state)
	state.player_religion_id = "arabian_paganism"
	state.get_player_religion().prestige = 500
	state.get_player_religion().religious_family = "abrahamic"	# poganie nie wysyłają kaznodziejów (etap 9e)
	for religion: Religion in state.all_religions():
		religion.axes["A"] = 50.0	# bez skutków Dogmatyzmu zostaje sama cecha
	var actions := await _instance(state, "abisynia")
	assert_string_contains(actions.get_node("%PreachInfoLabel").text, "Presja +6 na turę")
	state.province_graph.get_province("persja").owner = "islam"	# Mezopotamia nie jest już ostatnią prowincją islamu
	for id: String in ["lewant", "jerozolima"]:
		assert_true(PreacherManager.new().dispatch(state, "arabian_paganism", id), id)
	actions.refresh()
	assert_eq(actions.get_node("%PreachInfoLabel").text, "Masz już 2 misje w drodze.")
