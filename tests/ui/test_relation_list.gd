extends GutTest

const RelationListScene := preload("res://scenes/ui/world/RelationList.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const CoalitionScript := preload("res://scripts/engine/Coalition.gd")
const WarScript := preload("res://scripts/engine/War.gd")

func _make_state() -> Node:
	var gs: Node = GameStateScript.new()
	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("islam", religions, graph)
	return gs

func _instance_list(state: Node) -> RelationList:
	var l: RelationList = RelationListScene.instantiate()
	add_child_autofree(l)
	await get_tree().process_frame
	l.bind_state(state)
	return l

func test_list_excludes_player():
	var state := _make_state()
	add_child_autofree(state)
	var l := await _instance_list(state)
	var ids: Array = []
	for item in l._items.values():
		ids.append(item.religion.id)
	assert_does_not_have(ids, "islam")

func test_list_includes_all_other_religions():
	var state := _make_state()
	add_child_autofree(state)
	var l := await _instance_list(state)
	var expected_count: int = state.all_religions().size() - 1
	assert_eq(l._items.size(), expected_count)

func test_click_item_emits_religion_selected():
	var state := _make_state()
	add_child_autofree(state)
	var l := await _instance_list(state)
	watch_signals(l)
	var first_id: String = l._items.keys()[0]
	l._items[first_id]._on_pressed()
	assert_signal_emitted_with_parameters(l, "religion_selected", [first_id])

func test_set_selected_updates_only_one_item():
	var state := _make_state()
	add_child_autofree(state)
	var l := await _instance_list(state)
	var target_id: String = l._items.keys()[2]
	l.set_selected(target_id)
	for id: String in l._items:
		assert_eq(l._items[id].is_selected, id == target_id)

func test_war_marker():
	var state := _make_state()
	add_child_autofree(state)
	var war: War = WarScript.new()
	war.attacker_id = "islam"
	war.defender_id = "zoroastrianism"
	war.state = "BATTLING"
	state.active_wars.append(war)
	var l := await _instance_list(state)
	assert_eq(l._items["zoroastrianism"].marker, "⚔")

func test_coalition_marker():
	var state := _make_state()
	add_child_autofree(state)
	var c: Coalition = CoalitionScript.new()
	c.target_id = "islam"
	c.members = ["western_christianity"]
	state.active_coalitions.append(c)
	var l := await _instance_list(state)
	assert_eq(l._items["western_christianity"].marker, "●")

func test_vassal_marker():
	var state := _make_state()
	add_child_autofree(state)
	state.get_religion("coptic_christianity").suzerain_id = "islam"
	var l := await _instance_list(state)
	assert_eq(l._items["coptic_christianity"].marker, "↑👑")

func test_grievance_marker():
	var state := _make_state()
	add_child_autofree(state)
	var player: Religion = state.get_player_religion()
	player.interdict_grievance_from_id = "western_christianity"
	player.interdict_grievance_until = state.current_turn + 5
	var l := await _instance_list(state)
	assert_eq(l._items["western_christianity"].marker, "⚠")

func test_war_sorted_first():
	var state := _make_state()
	add_child_autofree(state)
	var war: War = WarScript.new()
	war.attacker_id = "islam"
	war.defender_id = "zoroastrianism"
	war.state = "BATTLING"
	state.active_wars.append(war)
	var l := await _instance_list(state)
	var first_child: RelationListItem = l.get_child(0)
	assert_eq(first_child.religion.id, "zoroastrianism")

# Znaczniki bierzemy z prawdziwej listy, więc nowy albo zmieniony bez opisu wyjdzie w teście.
func test_every_marker_has_a_description() -> void:
	var seen: Dictionary = {}
	for kind: String in ["war", "coalition", "alliance", "vassal", "patron", "grievance"]:
		var state := _make_state()
		add_child_autofree(state)
		var player: Religion = state.get_player_religion()
		var other: Religion = state.get_religion("western_christianity")
		match kind:
			"war":
				var war: War = WarScript.new()
				war.attacker_id = player.id
				war.defender_id = other.id
				state.active_wars.append(war)
			"coalition":
				var c: Coalition = CoalitionScript.new()
				c.target_id = player.id
				c.members = [other.id]
				state.active_coalitions.append(c)
			"alliance":
				DiplomacyManager.new().get_or_create_relation(state, player.id, other.id).alliance_active = true
			"vassal":
				other.suzerain_id = player.id
			"patron":
				player.suzerain_id = other.id
			"grievance":
				player.interdict_grievance_from_id = other.id
				player.interdict_grievance_until = state.current_turn + 5
		var l := await _instance_list(state)
		var marker := l._compute_marker(other)
		assert_true(RelationListItem.MARKER_TEXTS.has(marker), "%s: „%s”" % [kind, marker])
		seen[marker] = true
	assert_eq(seen.size(), RelationListItem.MARKER_TEXTS.size(), "każdy opis ma swój stan")

func test_refresh_keeps_the_buttons_and_the_focus() -> void:
	var state := _make_state()
	add_child_autofree(state)
	var l := await _instance_list(state)
	var item: RelationListItem = l._items["zoroastrianism"]
	item.grab_focus()
	var war: War = WarScript.new()
	war.attacker_id = "islam"
	war.defender_id = "zoroastrianism"
	state.active_wars.append(war)
	l.refresh()
	assert_eq(l.get_child(0), item, "wojna na początku")
	assert_true(item.has_focus())
