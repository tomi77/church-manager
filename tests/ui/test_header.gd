extends GutTest

const HeaderScene := preload("res://scenes/ui/Header.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")

func _make_state() -> Node:
	var gs: Node = GameStateScript.new()
	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("islam", religions, graph)
	return gs

func _instance_header(state: Node) -> Header:
	var h: Header = HeaderScene.instantiate()
	add_child_autofree(h)
	await get_tree().process_frame
	h.bind_state(state)
	return h

func test_header_renders_player_name():
	var state := _make_state()
	add_child_autofree(state)
	var h := await _instance_header(state)
	var player: Religion = state.get_player_religion()
	assert_eq(h.get_node("%NameLabel").text, player.display_name)
	assert_eq(h.get_node("%IconLabel").text, player.icon)

func test_header_renders_turn():
	var state := _make_state()
	add_child_autofree(state)
	state.current_turn = 14
	var h := await _instance_header(state)
	assert_eq(h.get_node("%TurnLabel").text, "Tura 14")

func test_header_renders_prestige():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 285
	var h := await _instance_header(state)
	assert_eq(h.get_node("%PrestigeLabel").text, "⚑ 285")

func test_header_wars_label_red_when_active():
	var state := _make_state()
	add_child_autofree(state)
	var war := War.new()
	war.attacker_id = "islam"
	war.defender_id = "zoroastrianism"
	war.state = "BATTLING"
	state.active_wars.append(war)
	var h := await _instance_header(state)
	assert_eq(h.get_node("%WarsLabel").text, "⚔ 1 wojna")
	assert_almost_eq(h.get_node("%WarsLabel").modulate.r, 1.0, 0.01)

func test_header_wars_label_gray_when_no_active():
	var state := _make_state()
	add_child_autofree(state)
	var h := await _instance_header(state)
	assert_eq(h.get_node("%WarsLabel").text, "⚔ brak wojen")
	assert_lt(h.get_node("%WarsLabel").modulate.r, 1.0)

func test_header_end_turn_button_emits_signal():
	var state := _make_state()
	add_child_autofree(state)
	var h := await _instance_header(state)
	watch_signals(h)
	h.get_node("%EndTurnButton").emit_signal("pressed")
	assert_signal_emitted(h, "turn_ended")

func test_header_end_turn_advances_turn():
	var state := _make_state()
	add_child_autofree(state)
	var initial_turn: int = state.current_turn
	var h := await _instance_header(state)
	h.get_node("%EndTurnButton").emit_signal("pressed")
	assert_eq(state.current_turn, initial_turn + 1)

func test_header_shows_no_resources_or_food() -> void:
	var state := _make_state()
	add_child_autofree(state)
	var h := await _instance_header(state)
	for label: Label in h.find_children("*", "Label", true, false):
		assert_false(label.text.contains("📦") or label.text.contains("🌾"), str(label.name))

# Nazwa leży w jednej linii z liczbami obok, a nie przy górnej krawędzi paska.
func test_name_is_level_with_the_numbers() -> void:
	var state := _make_state()
	add_child_autofree(state)
	var shell: MainShell = load("res://scenes/ui/MainShell.tscn").instantiate()
	add_child_autofree(shell)
	shell.bind_state(state)
	await wait_process_frames(3)
	var header: Header = shell.find_children("*", "Header", true, false)[0]
	var name_label: Label = header.get_node("%NameLabel")
	assert_eq(name_label.vertical_alignment, VERTICAL_ALIGNMENT_CENTER)
	assert_almost_eq(name_label.get_global_rect().get_center().y,
			(header.get_node("%TurnLabel") as Label).get_global_rect().get_center().y, 1.0)

# Najdłuższa nazwa religii, czterocyfrowe liczby i liczniki na przyciskach mieszczą się w 1280 px.
func test_top_bar_fits_the_smallest_window() -> void:
	for name_: String in ["Plemienna Starszyzna (Schizma)", "Cesarze-Teologowie ".repeat(10)]:
		var state := _make_state()
		add_child_autofree(state)
		state.current_turn = 199
		var player: Religion = state.get_player_religion()
		player.display_name = name_
		player.prestige = 12345
		for province: Province in state.province_graph.provinces_with_owner(player.id):
			province.population = 9999
		for i in 12:
			state.fruitless_returns.append("zoroastrianism")
		for enemy: String in ["zoroastrianism", "eastern_christianity"]:
			var war := War.new()
			war.attacker_id = "islam"
			war.defender_id = enemy
			war.state = "BATTLING"
			state.active_wars.append(war)
		player.factions[0].tension = 90.0
		player.interdict_grievance_from_id = "zoroastrianism"
		player.interdict_grievance_until = 300
		var shell: MainShell = load("res://scenes/ui/MainShell.tscn").instantiate()
		add_child_autofree(shell)
		shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
		shell.size = Vector2(1280, 720)
		shell.bind_state(state)
		for i in 3:
			await get_tree().process_frame
		assert_lte(shell.get_node("%TopBar").get_combined_minimum_size().x, 1280.0, name_)
		var h: Header = shell.get_node("%Header")
		assert_lte(h.get_node("%WarsLabel").get_global_rect().end.x, shell.get_node("%TabBar").global_position.x, name_)
		assert_lte(h.get_node("%GameMenuButton").get_global_rect().end.x, shell.global_position.x + 1280.0, name_)
		assert_eq(h.get_node("%NameLabel").tooltip_text, name_)

# Najgorszy przypadek: długa nazwa, prestiż czterocyfrowy, wierni pięciocyfrowi z dwucyfrową zmianą, wojny.
# Nazwa dostaje to, co zostaje, i przy krótkiej nie jest przycinana.
func test_the_name_takes_only_what_is_left() -> void:
	for row: Array in [["eastern_christianity", "", 1100, 7410], ["eastern_christianity", "", 9999, 99000],
			["western_christianity", "Plemienna Starszyzna (Schizma)", 9999, 99000],
			["western_christianity", "Cesarze-Teologowie ".repeat(10), 9999, 99000]]:
		var state: Node = GameStateScript.new()
		add_child_autofree(state)
		var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
		state.initialize(row[0], ReligionLoader.with_provinces(
			ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
		state.current_turn = 199
		var player: Religion = state.get_player_religion()
		if row[1] != "":
			player.display_name = row[1]
		player.prestige = row[2]
		var own: Array = state.province_graph.provinces_with_owner(player.id)
		for province: Province in own:
			province.population = 0
		own[0].population = row[3]
		for enemy: String in ["zoroastrianism", "islam", "slavic_paganism"]:
			var war := War.new()
			war.attacker_id = player.id
			war.defender_id = enemy
			war.state = "BATTLING"
			state.active_wars.append(war)
		var shell: MainShell = load("res://scenes/ui/MainShell.tscn").instantiate()
		add_child_autofree(shell)
		shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
		shell.size = Vector2(1280, 720)
		shell.bind_state(state)
		for i in 3:
			await get_tree().process_frame
		var h: Header = shell.get_node("%Header")
		var name_label: Label = h.get_node("%NameLabel")
		var case := "%s %d %d" % [player.display_name, row[2], row[3]]
		assert_lte(shell.get_node("%TopBar").get_combined_minimum_size().x, 1280.0, case)
		assert_lte(shell.get_node("%TopBar").size.x, 1280.0, case)
		assert_lte(h.get_node("%WarsLabel").get_global_rect().end.x, shell.get_node("%TabBar").global_position.x, case)
		assert_gt(name_label.size.x, 100.0, case)
		assert_lte(name_label.size.x, UIConstants.text_width(name_label), case)
		if row[3] == 7410:
			assert_eq(name_label.size.x, UIConstants.text_width(name_label), case)
