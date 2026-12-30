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
