extends GutTest

# Spec 23, etap 9c-1: siła armii, zmiany zaufania, ostrzeżenia, kaznodzieje i numer klęski.

const GameStateScript := preload("res://scripts/engine/GameState.gd")
const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
const InputGuard := preload("res://tests/ui/input_guard.gd")
const WEST := "western_christianity"
const EAST := "eastern_christianity"

func _playable() -> Array[String]:
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	var result: Array[String] = []
	for religion: Religion in ReligionLoader.with_provinces(
			ReligionLoader.load_from_file("res://data/religions_historical.json"), graph):
		result.append(religion.id)
	return result

func _state(player_id: String = "islam") -> Node:
	var gs: Node = GameStateScript.new()
	gs.initialize(player_id, ReligionLoader.load_from_file("res://data/religions_historical.json"),
		ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json"))
	add_child_autofree(gs)
	return gs

func _shell(state: Node) -> MainShell:
	var shell: MainShell = MainShellScene.instantiate()
	add_child_autofree(shell)
	shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
	shell.size = Vector2(1280, 720)
	shell.bind_state(state)
	return shell

func _frames(count: int = 4) -> void:
	for i in count:
		await get_tree().process_frame

func _world(shell: MainShell, religion_id: String) -> ActionPanel:
	shell.set_current_tab("world")
	var world: WorldTab = shell.get_node("%WorldTab")
	world.preselect_religion(religion_id)
	return world.get_node("%ActionPanel")

func _strength(state: Node, religion_id: String) -> int:
	return roundi(WarManager.new().army_breakdown(state.get_religion(religion_id), state)["total"])

# ---------- siła armii ----------

func test_world_window_compares_army_strength() -> void:
	var state := _state()
	var panel := _world(_shell(state), WEST)
	var label: Label = panel.get_node("%StrengthLabel")
	assert_true(label.is_visible_in_tree())
	assert_eq(label.text, "Siła armii: Ty %d, oni %d" % [_strength(state, "islam"), _strength(state, WEST)])
	assert_ne(label.mouse_filter, Control.MOUSE_FILTER_IGNORE, "dymek musi działać")
	for word: String in ["Ty:", "Oni:", "z wiernych", "z prestiżu", "z doktryny", "ze zmęczenia", "z premii"]:
		assert_string_contains(label.tooltip_text, word)

func test_strength_parts_in_the_tooltip_add_up() -> void:
	var state := _state()
	var player: Religion = state.get_player_religion()
	player.war_weariness = 70.0
	player.army_bonus_until = state.current_turn + 2
	var regex := RegEx.new()
	regex.compile("[+−-]?\\d+")
	for line: String in DiplomacyTexts.army_breakdown(state, WEST).split("\n").slice(0, 2):
		var values := regex.search_all(line).map(
			func(found: RegExMatch) -> int: return found.get_string().replace("−", "-").to_int())
		var total: int = values.pop_front()
		assert_eq(values.size(), 5, line)
		assert_eq(values.reduce(func(sum: int, value: int) -> int: return sum + value, 0), total, line)

func test_war_forecast_shows_army_strength() -> void:
	var state := _state()
	var line := DiplomacyTexts.army_strength(state, EAST)
	for cbs: Array in [["border_dispute"], ["rewanz"]]:
		var typed: Array[String] = []
		typed.assign(cbs)
		assert_string_starts_with(DiplomacyTexts.war_forecast(state, EAST, typed), line + "\n")

func test_cb_list_and_revenge_confirmation_carry_the_breakdown() -> void:
	var state := _state()
	var player: Religion = state.get_player_religion()
	player.interdict_grievance_from_id = EAST
	player.interdict_grievance_until = state.current_turn + 5
	var actions: ProvinceActions = load("res://scenes/ui/map/ProvinceActions.tscn").instantiate()
	add_child_autofree(actions)
	actions.bind(state, "lewant")
	actions.get_node("%WarButton").emit_signal("pressed")
	var forecast: Label = actions.get_node("%CBPicker").get_node("%ForecastLabel")
	assert_eq(forecast.tooltip_text, DiplomacyTexts.army_breakdown(state, EAST))
	assert_ne(forecast.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	var panel := _world(_shell(state), EAST)
	panel.get_node("%RewanzButton").emit_signal("pressed")
	var confirm: ConfirmPopup = panel.get_node("%ConfirmDialog")
	assert_eq(confirm.hint, DiplomacyTexts.army_breakdown(state, EAST))
	confirm.hide()
	InputGuard.expire(panel)
	panel.get_node("%InterdictButton").emit_signal("pressed")
	assert_eq(confirm.hint, "", "dymek nie zostaje przy innym pytaniu")
	confirm.hide()

# ---------- zmiany zaufania ----------

func test_world_window_shows_the_last_trust_change() -> void:
	var state := _state()
	var panel := _world(_shell(state), WEST)
	var label: Label = panel.get_node("%TrustChangeLabel")
	assert_false(label.visible)
	state.current_turn = 12
	var rel := DiplomacyManager.new().get_or_create_relation(state, "islam", WEST)
	rel.theological_trust = 50.0
	rel.change_trust(-20.0, "interdict", WEST, 9)
	panel.refresh()
	assert_true(label.visible)
	assert_eq(label.text, "Ostatnia zmiana: −20 (interdykt, autor: %s, tura 9)." % state.get_religion(WEST).display_name)
	rel.change_trust(5.5, "legate", "islam", 12)
	panel.refresh()
	assert_eq(label.text, "Ostatnia zmiana: +5.5 (legat papieski, autor: Ty, tura 12).")

# Zmiana mniejsza niż wyświetlana dokładność byłaby napisem „+0”.
func test_a_change_that_rounds_to_zero_is_not_shown() -> void:
	var state := _state()
	var panel := _world(_shell(state), WEST)
	var rel := DiplomacyManager.new().get_or_create_relation(state, "islam", WEST)
	rel.theological_trust = 50.0
	for delta: float in [0.04, -0.04]:
		rel.change_trust(delta, "legate", "islam", 1)
		panel.refresh()
		assert_false((panel.get_node("%TrustChangeLabel") as Label).visible, str(delta))
		assert_eq(DiplomacyTexts.trust_change(state, rel), "")

func test_every_trust_reason_has_a_name() -> void:
	for reason: String in ["interdict", "council", "missionaries", "legate"]:
		assert_true(DiplomacyTexts.TRUST_REASONS.has(reason), reason)

func _own_lines(state: Node) -> String:
	var summary := TurnSummary.build(state)
	return "" if summary.is_empty() else "\n".join(summary["own"])

# Zdarzenie interdyktu trafia do podsumowania po turze, także rzucone przez gracza w jej trakcie.
func test_turn_summary_tells_both_sides_the_trust_drop() -> void:
	for row: Array in [["islam", EAST], [EAST, "islam"]]:
		var state := _state()
		var dm := DiplomacyManager.new()
		dm.get_or_create_relation(state, "islam", EAST).theological_trust = 60.0
		state.get_religion(row[0]).prestige = 500
		assert_true(dm.proclaim_interdict(state, row[0], row[1]))
		assert_string_contains(_own_lines(state), "(zaufanie -%d)" % int(DiplomacyManager.INTERDICT_TRUST_DECREASE))
		var turns := TurnManager.new()
		turns.set_ai_override(load("res://tests/engine/test_stage_9c_readouts.gd").QuietAI.new())
		turns.process_turn(state)
		assert_string_contains(_own_lines(state), "(zaufanie -%d)" % int(DiplomacyManager.INTERDICT_TRUST_DECREASE))

func test_interdict_without_a_trust_drop_and_condemnation_say_nothing_about_trust() -> void:
	var state := _state()
	var dm := DiplomacyManager.new()
	dm.get_or_create_relation(state, "islam", EAST).theological_trust = 0.0
	state.get_player_religion().prestige = 500
	assert_true(dm.proclaim_interdict(state, "islam", EAST))
	assert_false(_own_lines(state).contains("zaufanie"))
	state.turn_events.clear()
	assert_true(dm.join_condemnation(state, "islam", WEST, "zoroastrianism"))
	assert_string_contains(_own_lines(state), "potępienia")
	assert_false(_own_lines(state).contains("zaufanie"))

# Własne dołączenie pada w turze gracza; pokazuje je jedno podsumowanie, to po jej zakończeniu.
func test_own_condemnation_join_is_in_one_summary() -> void:
	var state := _state()
	assert_true(DiplomacyManager.new().join_condemnation(state, "islam", WEST, "zoroastrianism"))
	var turns := TurnManager.new()
	turns.set_ai_override(load("res://tests/engine/test_stage_9c_readouts.gd").QuietAI.new())
	turns.process_turn(state)
	assert_eq(_own_lines(state).count("Dołączasz do potępienia: "), 1)
	turns.process_turn(state)
	assert_false(_own_lines(state).contains("Dołączasz do potępienia"))

# ---------- kaznodzieje ----------

func test_preach_button_explains_which_bonds_block() -> void:
	var state := _state()
	var actions: ProvinceActions = load("res://scenes/ui/map/ProvinceActions.tscn").instantiate()
	add_child_autofree(actions)
	actions.bind(state, "lewant")
	var rule: Label = actions.get_node("%PreachRuleLabel")
	assert_true(rule.visible)
	assert_eq(rule.text,
		"Cudze sojusze nie przeszkadzają. Z sojuszy blokuje tylko Twój z właścicielem, blokuje też wojna z nim.")
	var owner: String = state.province_graph.get_province("lewant").owner
	DiplomacyManager.new().get_or_create_relation(state, "islam", owner).alliance_active = true
	actions.bind(state, "lewant")
	assert_false(rule.visible, "przy blokadzie mówi powód")
	actions.bind(state, state.province_graph.provinces_with_owner("islam")[0].id)
	assert_false(rule.visible, "własna prowincja")
	var pagans := _state("slavic_paganism")
	actions.bind(pagans, "lewant")
	assert_false(rule.visible, "poganie nie mają kaznodziejów")

# ---------- ostrzeżenia nad mapą ----------

func _lose_all_lands(state: Node) -> void:
	for province: Province in state.province_graph.provinces_with_owner(state.player_religion_id):
		province.owner = "arabian_paganism" if state.player_religion_id != "arabian_paganism" else "islam"

func test_defeat_warnings_name_the_turns_and_the_cause() -> void:
	var state := _state()
	var shell := _shell(state)
	var bar: AlertBar = shell.get_node("%AlertBar")
	for name_: String in ["%DefeatAlert", "%VassalageAlert", "%LimitAlert"]:
		assert_false(bar.get_node(name_).visible, name_)
	var lands: Array = state.province_graph.provinces_with_owner(state.player_religion_id)
	_lose_all_lands(state)
	state.get_player_religion().suzerain_id = EAST
	shell.refresh()
	assert_eq(bar.get_node("%DefeatAlert").text, "⚠ Porażka za %s: nie masz prowincji"
		% UIConstants.turns_text(VictoryManager.ELIMINATION_TURNS_REQUIRED))
	assert_false(bar.get_node("%VassalageAlert").visible, "tylko bliższa porażka")
	state.get_player_religion().ever_owned_province = true
	lands[0].owner = state.player_religion_id
	shell.refresh()
	assert_false(bar.get_node("%DefeatAlert").visible)
	assert_eq(bar.get_node("%VassalageAlert").text, "⚠ Porażka za %s: za długie wasalstwo"
		% UIConstants.turns_text(VictoryManager.VASSAL_DEFEAT_TURNS_REQUIRED))
	assert_string_contains(bar.get_node("%VassalageAlert").tooltip_text, state.get_religion(EAST).display_name)

func test_vassalage_warning_leads_to_the_patron() -> void:
	var state := _state()
	state.get_player_religion().suzerain_id = WEST
	var shell := _shell(state)
	var bar: AlertBar = shell.get_node("%AlertBar")
	watch_signals(bar)
	bar.get_node("%VassalageAlert").emit_signal("pressed")
	assert_signal_emitted_with_parameters(bar, "religion_requested", [WEST])
	assert_eq(shell.get_node("%WorldTab").shown_religion(), WEST)

func test_turn_limit_warning_from_its_first_to_its_last_turn() -> void:
	var state := _state()
	var shell := _shell(state)
	var alert: Label = shell.get_node("%AlertBar").get_node("%LimitAlert")
	var first := VictoryManager.TURN_LIMIT - VictoryManager.TURN_LIMIT_WARNING_TURNS
	state.current_turn = first - 1
	shell.refresh()
	assert_false(alert.visible)
	var vm := VictoryManager.new()
	for turn: int in [first, VictoryManager.TURN_LIMIT - 1]:
		state.current_turn = turn
		shell.refresh()
		assert_true(alert.visible)
		assert_eq(alert.text, "⌛ Koniec za %s, wygra najwyższy prestiż (Ty: %d. z %d)" % [
			UIConstants.turns_text(VictoryManager.TURN_LIMIT - turn), vm.rank_of(state, "islam"),
			vm.compute_ranking(state).size()])

func test_no_warnings_after_the_game_or_the_defeat() -> void:
	for ending: String in ["outcome", "defeat"]:
		var state := _state()
		_lose_all_lands(state)
		state.get_player_religion().suzerain_id = EAST
		state.current_turn = VictoryManager.TURN_LIMIT - 1
		if ending == "outcome":
			state.game_outcome = GameOutcome.new()
		else:
			state.get_player_religion().defeated_at_turn = 3
		var bar: AlertBar = load("res://scenes/ui/AlertBar.tscn").instantiate()
		add_child_autofree(bar)
		bar.bind_state(state)
		for name_: String in ["%DefeatAlert", "%VassalageAlert", "%LimitAlert"]:
			assert_false(bar.get_node(name_).visible, ending + name_)

# Komplet ostrzeżeń przy otwartym oknie, u każdej religii. Porażka jest jedna naraz, więc oba jej rodzaje osobno.
func test_all_new_alerts_fit_the_smallest_window_for_every_religion() -> void:
	for id: String in _playable():
		for defeat: String in ["%DefeatAlert", "%VassalageAlert"]:
			var state := _state(id)
			var player: Religion = state.get_player_religion()
			var patron := EAST if id != EAST else WEST
			player.ever_owned_province = true
			player.suzerain_id = patron
			player.factions[0].tension = 90.0
			if defeat == "%DefeatAlert":
				_lose_all_lands(state)
			state.current_turn = VictoryManager.TURN_LIMIT - VictoryManager.TURN_LIMIT_WARNING_TURNS
			var rival := "islam" if id != "islam" else WEST
			state.victory_progress[rival] = {"domination_turns": 1, "holy_land_turns": 1}
			var shell := _shell(state)
			shell.set_current_tab("world")
			await _frames()
			var bar: AlertBar = shell.get_node("%AlertBar")
			var window_x: float = shell.get_node("%GameWindow").global_position.x
			var taken: Array[Rect2] = []
			for name_: String in [defeat, "%FactionAlert", "%RivalVictory", "%LimitAlert"]:
				var chip: Control = bar.get_node(name_)
				assert_true(chip.visible, id + name_)
				var rect := chip.get_global_rect()
				assert_lte(rect.end.x, window_x, "%s %s pod oknem" % [id, name_])
				assert_lte(rect.end.y, 720.0, id + name_)
				assert_false(taken.any(func(other: Rect2) -> bool: return other.intersects(rect)), id + name_)
				taken.append(rect)
				if name_ in [defeat, "%LimitAlert"]:
					assert_gte(chip.size.x, UIConstants.text_width(chip) + chip.get_theme_stylebox("normal").get_minimum_size().x,
						"%s %s przycięty" % [id, name_])
			assert_almost_eq(bar.needed_height(), bar.get_combined_minimum_size().y, 0.5, id)

func test_world_window_rows_fit_for_every_religion() -> void:
	for id: String in _playable():
		var state := _state(id)
		var other := "islam" if id != "islam" else WEST
		var rel := DiplomacyManager.new().get_or_create_relation(state, id, other)
		rel.theological_trust = 50.0
		rel.change_trust(-20.0, "council", other, 188)
		var shell := _shell(state)
		var panel := _world(shell, other)
		await _frames()
		var right: float = panel.get_global_rect().end.x
		assert_lte(right, 1280.0, id)
		for name_: String in ["%StrengthLabel", "%TrustChangeLabel"]:
			var label: Control = panel.get_node(name_)
			assert_true(label.is_visible_in_tree(), id + name_)
			assert_lte(label.get_global_rect().end.x, right, id + name_)

# ---------- kilka klęsk naraz ----------

func _defeats(state: Node, count: int) -> void:
	for opponent: String in [EAST, "zoroastrianism", "arabian_paganism"].slice(0, count):
		var war := War.new()
		war.attacker_id = opponent
		war.defender_id = "islam"
		var event := DefeatEvent.new()
		event.religion_id = "islam"
		event.opponent_id = opponent
		event.options = [{"label": "Przyjmij", "axis": "A", "delta": 5.0}]
		state.pending_defeat_events.append(event)

func test_defeat_dialogs_are_numbered_only_when_there_are_several() -> void:
	for count: int in [1, 2, 3]:
		var state := _state()
		_defeats(state, count)
		var shell := _shell(state)
		for i in count:
			var dialog: WarDecisionDialog = shell._war_dialog
			var title: String = dialog.get_node("%TitleLabel").text
			var opponent: Religion = state.get_religion(state.pending_defeat_events[0].opponent_id)
			var expected := "Klęska w wojnie: " + opponent.display_name
			if count > 1:
				expected += " (%d z %d)" % [i + 1, count]
			assert_eq(title, expected)
			shell.refresh()	# samo odświeżenie nie przesuwa numeru
			assert_eq(shell._war_dialog.get_node("%TitleLabel").text, expected)
			dialog.get_node("%OptionsBox").get_child(0).emit_signal("pressed")
		assert_eq(state.pending_defeat_events.size(), 0)
		# Następna klęska liczy się od nowa.
		_defeats(state, 1)
		shell.refresh()
		assert_false((shell._war_dialog.get_node("%TitleLabel") as Label).text.contains(" z "))
