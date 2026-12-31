extends GutTest

const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const InputGuard := preload("res://tests/ui/input_guard.gd")
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const SLAVS := "slavic_paganism"

func _state(player_id: String) -> Node:
	var gs: Node = GameStateScript.new()
	add_child_autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	return gs

# Kartagina przejdzie do gracza przy najbliższym końcu tury. Obrońca bez prestiżu może najwyżej
# prowadzić dialog (100 − 10), więc losowe AI nie zmieni wyniku.
func _conversion_due() -> Node:
	var state := _state(WEST)
	assert_true(PreacherManager.new().dispatch(state, WEST, "karthago"))
	var karthago: Province = state.province_graph.get_province("karthago")
	karthago.pressure[WEST] = 100.0
	karthago.conversion_turns[WEST] = PreacherManager.CONVERSION_TURNS - 1
	state.get_religion(EAST).prestige = 0
	return state

# Słowianie okupują Trację i w swojej turze żądają jej od gracza (Bizancjum).
func _offer_due() -> Node:
	var state := _state(EAST)
	var war := War.new()
	war.attacker_id = SLAVS
	war.defender_id = EAST
	war.state = "BATTLING"
	war.battles_won = 1
	war.contested_provinces = ["tracja"]
	state.active_wars.append(war)
	return state

func _settle() -> void:
	for i in range(4):
		await get_tree().process_frame

func _shell(state: Node) -> MainShell:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.disable_3d = true
	add_child_autofree(viewport)
	var shell: MainShell = MainShellScene.instantiate()
	shell.state = state
	viewport.add_child(shell)
	shell.bind_state(state)
	await _settle()
	return shell

func _end_turn_button(shell: MainShell) -> Button:
	return shell.get_node("%Header").get_node("%EndTurnButton")

func _end_turn(shell: MainShell) -> void:
	_end_turn_button(shell).emit_signal("pressed")
	await _settle()

# Bez await: dwa wywołania pod rząd mieszczą się w blokadzie przy dowolnym FPS.
func _click(viewport: Viewport, position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = position
	viewport.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		viewport.push_input(event, true)

func _key(viewport: Viewport, keycode: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = down
		viewport.push_input(event, true)

func _close_button(shell: MainShell) -> Button:
	return shell._summary_dialog.get_node("%CloseButton")

func _own_text(shell: MainShell) -> String:
	return shell._summary_dialog.get_node("%OwnLabel").text

func test_events_are_split_between_the_player_and_the_world() -> void:
	var state := _state(EAST)
	var name_of := func(id: String) -> String: return state.get_religion(id).display_name
	state.record_event("preachers_sent", WEST, EAST, "karthago")
	state.record_event("converted", EAST, WEST, "karthago")
	state.record_event("war_declared", SLAVS, EAST)
	state.record_event("war_declared", "islam", "zoroastrianism")
	state.record_event("annexed", "zoroastrianism", "islam", "persja")
	state.record_event("preachers_sent", WEST, SLAVS, "morawy")
	var summary := TurnSummary.build(state)
	assert_eq(summary["own"], [
		"Obcy kaznodzieje na Twojej ziemi: Kartagina (wysyła: %s)." % name_of.call(WEST),
		"Tracisz prowincję przez nawrócenie: Kartagina (przejmuje: %s)." % name_of.call(WEST),
		"Nowa wojna przeciw Tobie: %s." % name_of.call(SLAVS)] as Array[String])
	assert_eq(summary["world"], [
		"Nowa wojna: %s → %s." % [name_of.call("islam"), name_of.call("zoroastrianism")],
		"Aneksja, Persja: %s → %s." % [name_of.call("zoroastrianism"), name_of.call("islam")]] as Array[String],
		"cudze misje nie trafiają do podsumowania")

func test_the_strength_miracle_of_an_enemy_names_the_bonus() -> void:
	var state := _state(EAST)
	state.record_event("grace_granted", WEST, EAST, "", 0, PrayerManager.STRENGTH)
	assert_eq(TurnSummary.build(state)["own"], ["Cud: armia przeciwnika jest silniejsza o %d%% jeszcze przez %s (%s)." % [
		roundi(PrayerManager.STRENGTH_BONUS_MONOTHEIST * 100), UIConstants.turns_text(PrayerManager.STRENGTH_TURNS - 1),
		state.get_religion(WEST).display_name]])

func test_every_event_kind_has_a_text() -> void:
	var state := _state(EAST)
	for kind: String in ["war_declared", "war_ended", "annexed", "converted", "schism", "peace_offer",
			"scholar_returned", "scholar_fruitless", "vassal_revolt", "preachers_sent", "preachers_suppressed",
			"influence_suppressed", "influence_dialog",
			"interdict", "condemnation_joined", "alliance_made", "council_held", "missionaries_sent", "missionaries_wary",
			"missionaries_refused", "alliance_broken",
			"vassalage_accepted", "vassalage_renounced", "vassal_released", "occupied", "recaptured",
			"support_called", "support_given", "support_refused", "support_ended",
			"coalition_formed", "coalition_joined", "coalition_left", "coalition_dissolved",
			"umma_call", "legate_sent", "sacred_fire", "mecca_fair", "aid_sent"]:
		for ids: Array in [[EAST, WEST], [WEST, EAST]]:
			state.turn_events.clear()
			state.record_event(kind, ids[0], ids[1], "karthago")
			var lines: Array = TurnSummary.build(state)["own"]
			assert_eq(lines.size(), 1)
			assert_false(lines[0].contains(kind), kind)
			assert_false(lines[0].contains("_christianity"), kind)

# Tłumienie i dialog NPC obniżają presję gracza także bez kaznodziejów, więc trzeba powiedzieć, skąd spadek.
func test_the_player_hears_why_his_pressure_fell() -> void:
	for row: Array in [["suppress", "Właściciel tłumi Twoje wpływy: Kartagina (%s). Presja −25, napięcie między Wami rośnie."],
			["dialog", "Właściciel osłabia Twoje wpływy dialogiem: Kartagina (%s). Presja −10."]]:
		var state := _state(WEST)
		var province: Province = state.province_graph.get_province("karthago")
		province.owner = EAST
		province.pressure = {WEST: 83.0}
		state.get_religion(EAST).prestige = 100
		assert_true(PreacherManager.new().react(state, "karthago", row[0]))
		assert_eq(TurnSummary.build(state)["own"], [row[1] % state.get_religion(EAST).display_name])

func test_the_player_hears_only_about_aid_for_himself() -> void:
	var state := _state(EAST)
	state.record_event("aid_sent", WEST, "islam", "mekka", 50)
	assert_eq(TurnSummary.build(state), {})
	state.record_event("aid_sent", WEST, EAST, "karthago", 50, AidManager.PRESSURE_TAG)
	state.record_event("aid_sent", WEST, EAST, "karthago", 50)	# Święty Ogień: bez presji
	var line: String = "Pomoc po kataklizmie: Kartagina, przybywa wiernych: 50 (przysyła: %s)." % state.get_religion(WEST).display_name
	assert_eq(TurnSummary.build(state)["own"], [line + " Z nimi rośnie presja tej religii.", line])

func test_battle_losses_of_one_war_share_a_line() -> void:
	var state := _state(EAST)
	var name_of := func(id: String) -> String: return state.get_religion(id).display_name
	var city := func(id: String) -> String: return state.province_graph.get_province(id).display_name
	state.record_event("battle_losses", EAST, WEST, "karthago", 20)
	state.record_event("support_losses", EAST, "coptic_christianity", "egipt", 3, "islam")
	state.record_event("battle_losses", WEST, EAST, "lewant", 50)	# cudze straty
	state.record_event("support_losses", WEST, EAST, "lewant", 7, "islam")	# pomagający gracza
	state.record_event("support_losses", WEST, "islam", "lewant", 7, EAST)
	state.record_event("battle_losses", EAST, WEST, "egipt", 11)
	state.record_event("battle_losses", EAST, WEST, "karthago", 9)
	state.record_event("support_losses", EAST, "coptic_christianity", "egipt", 2, "islam")
	var summary := TurnSummary.build(state)
	assert_eq(summary["own"], [
		"Straty wiernych w bitwach: 40 (przeciwnik: %s; prowincje: %s, %s)." % [
			name_of.call(WEST), city.call("karthago"), city.call("egipt")],
		"Straty wiernych za pomoc w wojnie: 5 (wspierana strona: %s, przeciwnik: %s; prowincje: %s)." % [
			name_of.call("coptic_christianity"), name_of.call("islam"), city.call("egipt")]] as Array[String])
	assert_eq(summary["world"], [] as Array[String])

func test_temple_lines_use_the_name_of_the_owners_religion() -> void:
	for row: Array in [[EAST, "Kościół ukończony", "Kościół utracony"],
			["slavic_paganism", "Święty gaj ukończony", "Święty gaj utracony"],
			["zoroastrianism", "Świątynia ognia ukończona", "Świątynia ognia utracona"],
			["arabian_paganism", "Sanktuarium ukończone", "Sanktuarium utracone"]]:
		var state := _state(row[0])
		state.record_event("temple_built", row[0], "", "egipt")
		state.record_event("temple_lost", row[0], "", "egipt")
		state.record_event("temple_built", WEST, "", "lewant")
		var city: String = state.province_graph.get_province("egipt").display_name
		var summary := TurnSummary.build(state)
		assert_eq(summary["own"], ["%s: %s." % [row[1], city], "%s: %s." % [row[2], city]] as Array[String])
		assert_eq(summary["world"], [] as Array[String])

# Straty i świątynie czyta tylko ten, kogo dotknęły; druga strona nie dostaje wiersza ani błędu.
func test_own_land_events_are_read_only_by_the_one_they_touched() -> void:
	var state := _state(EAST)
	for kind: String in ["battle_losses", "support_losses", "temple_built", "temple_lost"]:
		for row: Array in [[EAST, WEST, 1], [WEST, EAST, 0]]:
			state.turn_events.clear()
			state.record_event(kind, row[0], row[1], "karthago", 5, "islam")
			assert_eq(TurnSummary.build(state).get("own", []).size(), row[2], kind)
	state.turn_events.clear()	# pomagający gracza tracą po jego stronie, nie on
	state.record_event("support_losses", WEST, SLAVS, "karthago", 5, EAST)
	assert_eq(TurnSummary.build(state).get("own", []).size(), 0)

class StillAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	func should_attack_in_war(_striker: Religion, _war: War) -> bool:
		return false

func test_the_players_strike_reaches_the_summary() -> void:
	var state := _state(EAST)
	var war := War.new()
	war.attacker_id = EAST
	war.defender_id = "islam"
	war.casus_belli = WarManager.BORDER_DISPUTE_CB
	war.state = "BATTLING"
	state.active_wars.append(war)
	var wm := WarManager.new()
	var target := ""
	for province: Province in state.province_graph.provinces_with_owner("islam"):
		if target == "" and wm.attack_block_reason(war, EAST, province.id, state) == "":
			target = province.id
	assert_eq(wm.attack_province(war, EAST, target, state)["error"], "")
	var tm := TurnManager.new()
	tm.set_ai_override(StillAI.new())
	tm.process_turn(state)
	var lines: Array = TurnSummary.build(state)["own"].filter(
		func(line: String) -> bool: return line.begins_with("Straty wiernych w bitwach: "))
	assert_eq(lines.size(), 1)
	assert_string_contains(lines[0], "przeciwnik: " + state.get_religion("islam").display_name)

# Koalicja gracza należy do jego spraw, także gdy zwołał ją kto inny; cudza to wiadomość ze świata.
func test_a_coalition_lists_its_members() -> void:
	for player_id: String in [EAST, WEST, "islam", "slavic_paganism"]:
		var state := _state(player_id)
		var coalition := Coalition.new()
		coalition.target_id = "islam"
		coalition.convener_id = WEST
		coalition.members = [WEST, EAST]
		state.active_coalitions.append(coalition)
		var third: String = player_id if player_id in coalition.members else ""
		state.record_event("coalition_formed", WEST, "islam", "", 0, third)
		state.record_event("coalition_dissolved", WEST, "islam", "", 0, third)
		var lines: Array = TurnSummary.build(state)["world" if player_id == "slavic_paganism" else "own"]
		assert_eq(lines.size(), 2, player_id)
		for id: String in [WEST, EAST]:
			assert_string_contains(lines[0], state.get_religion(id).display_name)

# Zwołujący, który wcześniej wyszedł, nie traci już swojej koalicji; third_id to gracz, dopóki do niej należy.
func test_a_dissolved_coalition_is_the_players_only_while_a_member() -> void:
	for third: String in [EAST, ""]:
		var state := _state(EAST)
		state.record_event("coalition_dissolved", EAST, "islam", "", 0, third)
		assert_eq(TurnSummary.build(state)["own"], ["Rozpada się %s przeciw: %s." % [
			"Twoja koalicja" if third == EAST else "zwołana przez Ciebie koalicja", state.get_religion("islam").display_name]])

# Trzecia strona to przeciwnik wspieranego: gdy jest nim gracz, zdarzenie należy do jego spraw.
func test_support_names_all_three_sides() -> void:
	var state := _state(EAST)
	for kind: String in ["support_given", "support_refused", "support_ended"]:
		for row: Array in [[EAST, WEST, "islam", "own"], [WEST, EAST, "islam", "own"], [WEST, "islam", EAST, "own"],
				[WEST, "islam", "slavic_paganism", "world"]]:
			state.turn_events.clear()
			state.record_event(kind, row[0], row[1], "", 0, row[2])
			var summary := TurnSummary.build(state)
			assert_eq(summary[row[3]].size(), 1, str(row))
			var line: String = summary[row[3]][0]
			for id: String in row.slice(0, 3):
				if id != EAST:
					assert_true(line.contains(state.get_religion(id).display_name), "%s: %s" % [kind, line])

func test_war_prestige_shows_only_the_players_change() -> void:
	for won: bool in [true, false]:
		var state := _state(SLAVS if won else EAST)
		state.record_event("war_prestige", SLAVS, EAST, "", 30)
		state.record_event("war_prestige", EAST, SLAVS, "", -15)
		var summary := TurnSummary.build(state)
		assert_eq(summary["own"], ["Prestiż za wynik wojny: %s (przeciwnik: %s)." % [
			"+30" if won else "-15", state.get_religion(EAST if won else SLAVS).display_name]] as Array[String])
		assert_eq(summary["world"].size(), 0)

# Prowincje przejęte w schizmie nie mają własnych zdarzeń, więc wymienia je linia o schizmie.
func test_schism_lines_name_the_seceded_provinces() -> void:
	var state := _state(EAST)
	for parent_id: String in [WEST, EAST]:
		var parent: Religion = state.get_religion(parent_id)
		var faction: Faction = parent.factions[0]
		for candidate: Faction in parent.factions:
			if candidate.influence > faction.influence:
				faction = candidate
		state.turn_events.clear()
		var child := SchismManager.new().trigger_schism(faction, parent, state)
		assert_not_null(child, parent_id)
		var moved: Array = state.province_graph.provinces_with_owner(child.id).map(
			func(p: Province) -> String: return p.id)
		assert_false(moved.is_empty(), parent_id)
		var summary := TurnSummary.build(state)
		var line: String = summary["own" if parent_id == EAST else "world"][0]
		assert_string_contains(line, child.display_name)
		assert_string_contains(line, "Jej prowincje: %s." % UIConstants.province_names(moved, state))

# Cicha tura: bez prestiżu poganie nie urządzą święta obok ziem gracza (etap 9e).
func _quiet_state() -> Node:
	var state := _state(WEST)
	for id: String in ["slavic_paganism", "arabian_paganism"]:
		state.get_religion(id).prestige = 0
	return state

func test_quiet_turn_opens_no_dialog() -> void:
	var state := _quiet_state()
	assert_true(TurnSummary.build(state).is_empty())
	var shell := await _shell(state)
	await _end_turn(shell)
	assert_eq(state.current_turn, 2)
	assert_null(shell._summary_dialog)
	assert_false(shell.is_end_turn_disabled())

func test_a_quiet_turn_shows_its_number_and_changes() -> void:
	var state := _quiet_state()
	var shell := await _shell(state)
	var banner: TurnBanner = shell.get_node("%TurnBanner")
	assert_false(banner.visible)
	var land := LandManager.new()
	var prestige: int = state.get_player_religion().prestige
	var faithful := land.total_population(state, WEST)
	await _end_turn(shell)
	assert_true(banner.visible)
	assert_eq((banner.get_node("%BannerTitle") as Label).text, "Tura 2")
	assert_eq((banner.get_node("%BannerText") as Label).text, "Spokojna tura. Prestiż %+d, wierni %+d." % [
		state.get_player_religion().prestige - prestige, land.total_population(state, WEST) - faithful])
	assert_true(Rect2(Vector2.ZERO, shell.size).encloses(banner.get_rect()))
	assert_eq(banner.mouse_filter, Control.MOUSE_FILTER_IGNORE, "mapa pod napisem działa")
	for child in banner.find_children("*", "Control", true, false):
		assert_eq((child as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE, child.name)

func test_the_banner_stays_on_the_uncovered_map() -> void:
	var shell := await _shell(_quiet_state())
	shell.set_current_tab("world")
	await _end_turn(shell)
	var banner: TurnBanner = shell.get_node("%TurnBanner")
	assert_true(banner.visible)
	assert_lte(banner.get_rect().end.x, (shell.get_node("%GameWindow") as Control).position.x)

func test_no_banner_when_the_turn_opens_a_dialog() -> void:
	var shell := await _shell(_conversion_due())
	await _end_turn(shell)
	assert_not_null(shell._summary_dialog)
	assert_false((shell.get_node("%TurnBanner") as Control).visible)

func test_dialog_opens_after_the_turn_and_blocks_the_next_one() -> void:
	var state := _conversion_due()
	var shell := await _shell(state)
	await _end_turn(shell)
	assert_eq(state.province_graph.get_province("karthago").owner, WEST)
	assert_string_contains(_own_text(shell), "Zdobywasz prowincję przez nawrócenie: Kartagina")
	assert_false(shell._summary_dialog.get_node("%WorldBox").visible)
	assert_true(shell.is_end_turn_disabled())
	var panel: Control = shell._summary_dialog.get_node("Center/Panel")
	assert_true(Rect2(0, 0, 1280, 720).encloses(panel.get_global_rect()))
	shell.refresh()
	_close_button(shell).emit_signal("pressed")
	assert_null(shell._summary_dialog)
	assert_false(shell.is_end_turn_disabled())
	shell.refresh()
	assert_null(shell._summary_dialog, "zamknięte podsumowanie nie wraca")

func test_long_summary_fits_the_window() -> void:
	var state := _state(EAST)
	var shell := await _shell(state)
	for i in range(30):
		state.record_event("war_declared", SLAVS, EAST)
		state.record_event("war_declared", "islam", "zoroastrianism")
	shell._on_turn_ended()
	await _settle()
	var screen := Rect2(0, 0, 1280, 720)
	var panel: Control = shell._summary_dialog.get_node("Center/Panel")
	assert_true(screen.encloses(panel.get_global_rect()), "panel: %s" % panel.get_global_rect())
	assert_true(screen.encloses(_close_button(shell).get_global_rect()))

func test_war_decision_comes_first() -> void:
	var state := _conversion_due()
	var war := War.new()
	war.attacker_id = WEST
	war.defender_id = SLAVS
	state.active_wars.append(war)
	state.get_player_religion().war_weariness = 89.0	# ta tura kończy się klęską gracza
	var shell := await _shell(state)
	await _end_turn(shell)
	assert_not_null(shell._war_dialog)
	assert_null(shell._summary_dialog)
	shell._war_dialog.get_node("%OptionsBox").get_child(0).emit_signal("pressed")
	assert_null(shell._war_dialog)
	assert_string_contains(_own_text(shell), "Koniec wojny")

# Tekst powstaje od razu po turze: skutki decyzji z okienka wojennego do niego nie trafiają.
func test_summary_does_not_include_what_the_player_decided() -> void:
	var state := _offer_due()
	var shell := await _shell(state)
	await _end_turn(shell)
	shell._war_dialog.get_node("%OptionsBox").get_child(0).emit_signal("pressed")
	assert_eq(state.province_graph.get_province("tracja").owner, SLAVS)
	assert_string_contains(_own_text(shell), "Propozycja pokoju")
	assert_false(_own_text(shell).contains("Tracisz prowincję w wojnie"), _own_text(shell))
	assert_false(_own_text(shell).contains("Koniec wojny"), _own_text(shell))

func test_game_over_and_defeat_show_no_summary() -> void:
	for over: bool in [true, false]:
		var state := _state(WEST)
		var shell := await _shell(state)
		state.record_event("war_declared", EAST, WEST)
		if over:
			state.game_outcome = GameOutcome.new()
		else:
			state.get_player_religion().defeated_at_turn = 1
		shell._on_turn_ended()
		assert_null(shell._summary_dialog)
		assert_eq(shell.get_active_game_over_dialog_count(), 1)

func test_open_summary_closes_when_the_game_ends_or_the_player_loses() -> void:
	for over: bool in [true, false]:
		var state := _conversion_due()
		var shell := await _shell(state)
		await _end_turn(shell)
		assert_not_null(shell._summary_dialog)
		if over:
			state.game_outcome = GameOutcome.new()
		else:
			state.get_player_religion().defeated_at_turn = 1
		shell.refresh()
		assert_null(shell._summary_dialog)
		assert_eq(shell.is_end_turn_disabled(), over)
		# Pokonany gracz kończy tury dalej i podsumowań już nie dostaje.
		if not over:
			state.record_event("war_declared", EAST, WEST)
			shell._on_turn_ended()
			assert_null(shell._summary_dialog)

func test_second_enter_does_not_close_the_summary_or_end_the_turn() -> void:
	var state := _conversion_due()
	var shell := await _shell(state)
	var viewport := shell.get_viewport()
	_end_turn_button(shell).grab_focus()
	_key(viewport, KEY_ENTER)
	assert_not_null(shell._summary_dialog)
	_key(viewport, KEY_ENTER)
	_key(viewport, KEY_SPACE)
	assert_not_null(shell._summary_dialog)
	await InputGuard.wait_out(shell)
	assert_eq(viewport.gui_get_focus_owner(), _close_button(shell))
	_key(viewport, KEY_ENTER)
	assert_null(shell._summary_dialog)
	assert_eq(state.current_turn, 2)

func test_double_click_on_end_turn_keeps_the_summary() -> void:
	var state := _conversion_due()
	var shell := await _shell(state)
	var position := _end_turn_button(shell).get_global_rect().get_center()
	_click(shell.get_viewport(), position)
	_click(shell.get_viewport(), position)
	assert_eq(state.current_turn, 2)
	assert_not_null(shell._summary_dialog)

func test_double_click_on_a_quiet_turn_ends_one_turn() -> void:
	var state := _quiet_state()
	var shell := await _shell(state)
	var position := _end_turn_button(shell).get_global_rect().get_center()
	_click(shell.get_viewport(), position)
	_click(shell.get_viewport(), position)
	assert_eq(state.current_turn, 2)
	await InputGuard.wait_out(shell)
	_click(shell.get_viewport(), position)
	assert_eq(state.current_turn, 3, "blokada mija")

# Po cichej turze klawiatura wraca na przycisk, na którym była.
func test_double_enter_on_a_quiet_turn_ends_one_turn() -> void:
	var state := _quiet_state()
	var shell := await _shell(state)
	var viewport := shell.get_viewport()
	_end_turn_button(shell).grab_focus()
	_key(viewport, KEY_ENTER)
	_key(viewport, KEY_ENTER)
	assert_eq(state.current_turn, 2)
	await InputGuard.wait_out(shell)
	assert_eq(viewport.gui_get_focus_owner(), _end_turn_button(shell))
	_key(viewport, KEY_ENTER)
	assert_eq(state.current_turn, 3)

# Klawiatura wraca na „Zakończ turę” po ostatnim okienku, także po decyzji wojennej.
func test_focus_returns_to_end_turn_after_the_last_dialog() -> void:
	for with_decision: bool in [false, true]:
		var state := _offer_due() if with_decision else _conversion_due()
		var shell := await _shell(state)
		var viewport := shell.get_viewport()
		_end_turn_button(shell).grab_focus()
		_key(viewport, KEY_ENTER)
		if with_decision:
			assert_not_null(shell._war_dialog)
			await InputGuard.wait_out(shell)
			_key(viewport, KEY_ENTER)
			assert_null(shell._war_dialog)
		assert_not_null(shell._summary_dialog)
		await InputGuard.wait_out(shell)
		assert_eq(viewport.gui_get_focus_owner(), _close_button(shell))
		_key(viewport, KEY_ENTER)
		assert_null(shell._summary_dialog)
		await InputGuard.wait_out(shell)
		assert_eq(viewport.gui_get_focus_owner(), _end_turn_button(shell), "decyzja: %s" % with_decision)

func test_long_summary_scrolls_with_the_keyboard() -> void:
	var state := _state(EAST)
	var shell := await _shell(state)
	var viewport := shell.get_viewport()
	for i in range(30):
		state.record_event("war_declared", SLAVS, EAST)
	shell._on_turn_ended()
	await InputGuard.wait_out(shell)
	await _settle()
	var scroll: ScrollContainer = shell._summary_dialog.get_node("Center/Panel/Box/Scroll")
	assert_eq(viewport.gui_get_focus_owner(), _close_button(shell), "domyślnie Dalej")
	_key(viewport, KEY_UP)
	assert_eq(viewport.gui_get_focus_owner(), scroll)
	_key(viewport, KEY_DOWN)
	assert_gt(scroll.scroll_vertical, 0)
	_key(viewport, KEY_UP)
	assert_eq(scroll.scroll_vertical, 0)
	# Na końcu listy strzałka w dół wraca na „Dalej”.
	for i in range(100):
		if viewport.gui_get_focus_owner() != scroll:
			break
		_key(viewport, KEY_DOWN)
	assert_eq(viewport.gui_get_focus_owner(), _close_button(shell))

func test_unknown_event_kind_gets_no_text() -> void:
	var state := _state(EAST)
	for ids: Array in [[EAST, WEST], [WEST, EAST]]:
		state.turn_events.clear()
		state.record_event("mystery", ids[0], ids[1])
		assert_true(TurnSummary.build(state).is_empty())
		assert_push_error("mystery")
	assert_eq(TurnSummary._world_text(
		{"kind": "riddle", "from_id": EAST, "to_id": WEST, "province_id": ""}, state), "")
	assert_push_error("riddle")

func test_double_click_on_a_war_decision_does_not_close_the_summary() -> void:
	var state := _offer_due()
	var shell := await _shell(state)
	await _end_turn(shell)
	await InputGuard.wait_out(shell)
	var option: Button = shell._war_dialog.get_node("%OptionsBox").get_child(1)
	_click(shell.get_viewport(), option.get_global_rect().get_center())
	assert_not_null(shell._summary_dialog)
	InputGuard.hold(shell)
	await _settle()
	_click(shell.get_viewport(), _close_button(shell).get_global_rect().get_center())
	_key(shell.get_viewport(), KEY_ENTER)
	assert_not_null(shell._summary_dialog)
	await InputGuard.wait_out(shell)
	_click(shell.get_viewport(), _close_button(shell).get_global_rect().get_center())
	assert_null(shell._summary_dialog, "blokada mija")

func test_double_click_on_close_does_not_hit_what_is_underneath() -> void:
	var state := _conversion_due()
	var shell := await _shell(state)
	shell.set_current_tab("map")
	await _end_turn(shell)
	await InputGuard.wait_out(shell)
	_click(shell.get_viewport(), _close_button(shell).get_global_rect().get_center())
	assert_null(shell._summary_dialog)
	var world_tab: Button = shell.get_node("%TabBar").get_node("%WorldButton")
	_click(shell.get_viewport(), world_tab.get_global_rect().get_center())
	_click(shell.get_viewport(), _end_turn_button(shell).get_global_rect().get_center())
	assert_eq(shell.get_node("%TabBar").current_tab, "map")
	assert_eq(state.current_turn, 2)
	await InputGuard.wait_out(shell)
	_click(shell.get_viewport(), world_tab.get_global_rect().get_center())
	assert_eq(shell.get_node("%TabBar").current_tab, "world", "blokada mija")

func test_interdict_against_the_player_is_reported_with_its_supporters() -> void:
	var state := _state(EAST)
	var dm := DiplomacyManager.new()
	state.get_religion(WEST).prestige = 100
	dm.get_or_create_relation(state, SLAVS, EAST).military_tension = 60.0
	assert_true(dm.proclaim_interdict(state, WEST, EAST))
	var summary := TurnSummary.build(state)
	assert_eq(summary["own"], [
		"Interdykt przeciw Tobie, autor: %s. Szczegóły w oknie Świat." % state.get_religion(WEST).display_name,
		"Do potępienia Twojej religii dołącza: %s." % state.get_religion(SLAVS).display_name] as Array[String])
	state.turn_events.clear()
	dm.get_or_create_relation(state, SLAVS, "islam").military_tension = 60.0
	assert_true(dm.proclaim_interdict(state, WEST, "islam"))
	assert_eq(state.turn_events.size(), 2)
	assert_true(TurnSummary.build(state).is_empty(), "cudze interdykty nie trafiają do podsumowania")

# Spec 23 etap 6b: więzi między NPC widać, a ich wymiany posłów nie.
func test_diplomacy_between_npcs_is_world_news() -> void:
	var state := _state(EAST)
	for kind: String in ["alliance_made", "council_held", "missionaries_sent", "missionaries_wary", "missionaries_refused",
			"alliance_broken", "vassalage_accepted",
			"vassalage_renounced", "vassal_released", "vassal_revolt"]:
		state.record_event(kind, "islam", WEST)
	var a: String = state.get_religion("islam").display_name
	var b: String = state.get_religion(WEST).display_name
	assert_eq(TurnSummary.build(state)["world"], [
		"Nowy sojusz: %s, %s." % [a, b],
		"Wspólna narada: %s, %s." % [a, b],
		"Zerwany sojusz, zrywa: %s, dawny sojusznik: %s." % [a, b],
		"Nowy wasal: %s, patron: %s." % [a, b],
		"Wypowiedziane zwierzchnictwo, dawny wasal: %s, dawny patron: %s." % [a, b],
		"Zwolniony wasal: %s, dawny patron: %s." % [b, a],
		"Bunt wasala: %s, dawny patron: %s." % [a, b]] as Array[String])

func test_the_player_reads_who_acted() -> void:
	var state := _state(EAST)
	var west: String = state.get_religion(WEST).display_name
	for row: Array in [["alliance_broken", "Zrywasz sojusz: %s.", "Sojusz z Tobą zrywa: %s."],
			["vassalage_accepted", "Uznajesz zwierzchnictwo, patron: %s.", "Twój nowy wasal: %s."],
			["vassalage_renounced", "Wypowiadasz zwierzchnictwo, dawny patron: %s.", "Wasal wypowiada Ci zwierzchnictwo: %s."],
			["vassal_released", "Zwalniasz wasala: %s.", "Patron zwalnia Cię z zależności: %s."],
			["missionaries_sent", "Wysyłasz posłów: %s.", "Przybywają do Ciebie posłowie: %s."]]:
		state.turn_events.clear()
		state.record_event(row[0], EAST, WEST)
		state.record_event(row[0], WEST, EAST)
		assert_eq(TurnSummary.build(state)["own"], [row[1] % west, row[2] % west] as Array[String])

func test_occupation_lines_concern_only_the_player() -> void:
	var state := _state(EAST)
	var slavs: String = state.get_religion(SLAVS).display_name
	state.record_event("occupied", EAST, SLAVS, "tracja")
	state.record_event("recaptured", EAST, SLAVS, "panonia")
	state.record_event("occupied", "zoroastrianism", "islam", "persja")
	var summary := TurnSummary.build(state)
	assert_eq(summary["own"], ["Wróg okupuje Twoją prowincję: Tracja (%s). Dopóki trwa okupacja, możesz ją odbijać z mapy." % slavs,
		"Tracisz okupowaną prowincję: Panonia (odbija: %s)." % slavs] as Array[String])
	assert_eq(summary["world"], [] as Array[String])
	# Po klęsce i po rozstrzygnięciu gry nie ma już czym odbijać.
	var occupied := "Wróg okupuje Twoją prowincję: Tracja (%s)." % slavs
	state.get_player_religion().defeated_at_turn = 1
	assert_eq(TurnSummary.build(state)["own"][0], occupied, "po klęsce")
	state.get_player_religion().defeated_at_turn = -1
	state.game_outcome = GameOutcome.new()
	assert_eq(TurnSummary.build(state)["own"][0], occupied, "po końcu gry")

class EagerAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	func should_use_own_action() -> bool:
		return true

# NPC działa na początku rozliczenia, więc gracz czyta o premii, gdy jedna tura już minęła.
func test_npc_bonuses_are_counted_from_the_turn_the_player_reads_about_them() -> void:
	var gs: Node = GameStateScript.new()
	add_child_autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("eastern_christianity", ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	for religion: Religion in gs.all_religions():
		religion.prestige = 100
	var war := War.new()
	war.attacker_id = "eastern_christianity"
	war.defender_id = "islam"
	war.state = "BATTLING"
	gs.active_wars.append(war)
	var persepolis: Province = graph.get_province("persepolis")
	persepolis.pressure["eastern_christianity"] = 80.0
	var tm := TurnManager.new()
	tm.set_ai_override(EagerAI.new())
	tm.process_turn(gs)
	var texts := str(TurnSummary.build(gs))
	assert_string_contains(texts, "silniejsza o 15%% jeszcze przez %s" % UIConstants.turns_text(
		gs.get_religion("islam").army_bonus_until - gs.current_turn))
	assert_string_contains(texts, "usuwa Twoją presję i jeszcze przez %s" % UIConstants.turns_text(
		persepolis.protected_until - gs.current_turn))

# Współpraca nie rośnie powyżej 100, więc partner z 90 zyskuje 10, a nie całe FAIR_ECONOMY.
func test_the_mecca_fair_line_shows_the_real_gain() -> void:
	var arabs := "arabian_paganism"
	var setup := _state(arabs)
	var partner: String = OwnActionManager.new().fair_partners(setup, setup.get_religion(arabs))[0]
	var state := _state(partner)
	var religion: Religion = state.get_religion(arabs)
	religion.prestige = 100
	DiplomacyManager.new().get_or_create_relation(state, arabs, partner).economic_cooperation = 90.0
	assert_true(OwnActionManager.new().use(state, religion))
	assert_eq(TurnSummary.build(state)["own"], [
		"Targ w Mekce: współpraca gospodarcza rośnie o 10 (%s)." % religion.display_name] as Array[String])
