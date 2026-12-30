extends GutTest

const PanelScene := preload("res://scenes/ui/map/ProvinceDetailPanel.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const OldStart := preload("res://tests/old_start.gd")

func _make_state() -> Node:
	var gs: Node = GameStateScript.new()
	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("islam", religions, graph)
	return gs

func _instance(state: Node) -> ProvinceDetailPanel:
	var p: ProvinceDetailPanel = PanelScene.instantiate()
	add_child_autofree(p)
	await get_tree().process_frame
	p.bind_state(state)
	return p

func test_panel_hidden_with_no_selection():
	var state := _make_state()
	add_child_autofree(state)
	var p := await _instance(state)
	assert_false(p.visible)

func test_panel_shows_when_province_selected():
	var state := _make_state()
	add_child_autofree(state)
	var p := await _instance(state)
	p.set_province("mekka")
	assert_true(p.visible)
	assert_eq(p.current_province_id, "mekka")

func test_panel_clear_hides():
	var state := _make_state()
	add_child_autofree(state)
	var p := await _instance(state)
	p.set_province("mekka")
	p.clear()
	assert_false(p.visible)
	assert_eq(p.current_province_id, "")

func test_panel_relays_navigate_signal():
	var state := _make_state()
	add_child_autofree(state)
	var p := await _instance(state)
	p.set_province("lewant")
	watch_signals(p)
	var actions := p.get_node("%Actions")
	actions.emit_signal("navigate_to_diplomacy", "eastern_christianity")
	assert_signal_emitted_with_parameters(p, "navigate_to_diplomacy", ["eastern_christianity"])

func test_panel_relays_war_declared_signal():
	var state := _make_state()
	add_child_autofree(state)
	var p := await _instance(state)
	p.set_province("lewant")
	watch_signals(p)
	var actions := p.get_node("%Actions")
	actions.emit_signal("war_declared", "eastern_christianity", "krucjata")
	assert_signal_emitted_with_parameters(p, "war_declared", ["eastern_christianity", "krucjata"])

func test_panel_relays_missionaries_sent_signal():
	var state := _make_state()
	add_child_autofree(state)
	var p := await _instance(state)
	p.set_province("lewant")
	watch_signals(p)
	var actions := p.get_node("%Actions")
	actions.emit_signal("missionaries_sent", "eastern_christianity")
	assert_signal_emitted_with_parameters(p, "missionaries_sent", ["eastern_christianity"])

# Własna prowincja nie ma akcji, więc sam nagłówek „Akcje:” wisiałby nad pustką.
func test_actions_heading_hidden_for_own_province():
	var state := _make_state()
	OldStart.apply(state)
	add_child_autofree(state)
	var p := await _instance(state)
	var title: Label = p.get_node("%ActionsTitle")
	var separator: HSeparator = p.get_node("%ActionsSeparator")
	p.set_province("mezopotamia")
	assert_false(title.visible, "własna prowincja")
	assert_false(separator.visible, "własna prowincja")
	p.set_province("lewant")
	assert_true(title.visible, "cudza prowincja")
	assert_true(separator.visible, "cudza prowincja")
	# Prowincja może zmienić właściciela przy otwartym panelu (nawrócenie, aneksja).
	state.province_graph.get_province("lewant").change_owner("islam")
	p.refresh()
	assert_false(title.visible, "po przejęciu")
	assert_false(separator.visible, "po przejęciu")

func test_panel_refresh_noop_when_no_province():
	var state := _make_state()
	add_child_autofree(state)
	var p := await _instance(state)
	# Should not crash, simply return early
	p.refresh()
	assert_eq(p.current_province_id, "")
