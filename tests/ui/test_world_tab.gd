extends GutTest

const WorldTabScene := preload("res://scenes/ui/world/WorldTab.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")

func _make_state() -> Node:
	var gs: Node = GameStateScript.new()
	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("islam", religions, graph)
	return gs

func _instance(state: Node) -> WorldTab:
	var t: WorldTab = WorldTabScene.instantiate()
	add_child_autofree(t)
	await get_tree().process_frame
	t.bind_state(state)
	return t

func test_auto_selects_first_npc_religion():
	var state := _make_state()
	add_child_autofree(state)
	var t := await _instance(state)
	assert_ne(t.get_node("%ActionPanel").target_id, "")
	assert_ne(t.get_node("%ActionPanel").target_id, "islam")

func test_list_selection_updates_action_panel():
	var state := _make_state()
	add_child_autofree(state)
	var t := await _instance(state)
	t._on_religion_selected("western_christianity")
	assert_eq(t.get_node("%ActionPanel").target_id, "western_christianity")

func test_action_state_change_emits_state_changed_up():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 100
	var dm := DiplomacyManager.new()
	var rel := dm.get_or_create_relation(state, "islam", "western_christianity")
	rel.theological_trust = 70.0
	var t := await _instance(state)
	t._on_religion_selected("western_christianity")
	watch_signals(t)
	t.get_node("%ActionPanel").get_node("%AllianceButton").emit_signal("pressed")
	assert_signal_emitted(t, "state_changed")

# Sześć religii i długa nazwa ze schizmy mieszczą się bez paska i bez wychodzenia za okno.
func test_the_religions_fit_the_narrow_window() -> void:
	var state := _make_state()
	add_child_autofree(state)
	state.get_religion("slavic_paganism").display_name = "Plemienna Starszyzna (Schizma)"
	var t := await _instance(state)
	t.set_anchors_preset(Control.PRESET_TOP_LEFT)
	t.size = Vector2(580, 600)
	for i in 4:
		await get_tree().process_frame
	var scroll: ScrollContainer = t.get_node("%Scroll")
	assert_false(scroll.get_h_scroll_bar().visible)
	for item: Control in t.get_node("%RelationList").get_children():
		assert_lte(item.get_global_rect().end.x, scroll.get_v_scroll_bar().global_position.x - 4.0, item.name)

# Paski są jeszcze widać, ale nazwa uciekła nad okno.
func test_a_hidden_name_of_the_chosen_religion_comes_back() -> void:
	var state := _make_state()
	add_child_autofree(state)
	var t := await _instance(state)
	t.set_anchors_preset(Control.PRESET_TOP_LEFT)
	t.size = Vector2(580, 400)
	await get_tree().process_frame
	await get_tree().process_frame
	var scroll: ScrollContainer = t.get_node("%Scroll")
	var panel: ActionPanel = t.get_node("%ActionPanel")
	var title: Control = panel.get_node("%TargetNameLabel")
	scroll.scroll_vertical = int(title.get_global_rect().end.y - scroll.global_position.y)
	await get_tree().process_frame
	assert_true(scroll.get_global_rect().encloses(panel.get_node("%Bars").get_global_rect()), "paski widać")
	assert_false(scroll.get_global_rect().encloses(title.get_global_rect()), "nazwy nie widać")
	t.preselect_religion(panel.target_id)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(scroll.get_global_rect().encloses(title.get_global_rect()))

func test_a_religion_chosen_elsewhere_is_shown_from_its_name() -> void:
	var state := _make_state()
	add_child_autofree(state)
	var t := await _instance(state)
	t.set_anchors_preset(Control.PRESET_TOP_LEFT)
	t.size = Vector2(580, 400)
	await get_tree().process_frame
	await get_tree().process_frame
	var scroll: ScrollContainer = t.get_node("%Scroll")
	scroll.scroll_vertical = 1000
	assert_gt(scroll.scroll_vertical, 200, "test wymaga przewinięcia")
	t.preselect_religion("western_christianity")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(scroll.get_global_rect().encloses(t.get_node("%ActionPanel").get_node("%Bars").get_global_rect()))
