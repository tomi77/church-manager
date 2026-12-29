extends GutTest

const FaithTabScene := preload("res://scenes/ui/faith/FaithTab.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")

func _make_state() -> Node:
	var gs: Node = GameStateScript.new()
	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("islam", religions, graph)
	return gs

func _instance_tab(state: Node) -> FaithTab:
	var t: FaithTab = FaithTabScene.instantiate()
	add_child_autofree(t)
	await get_tree().process_frame
	t.bind_state(state)
	return t

func test_tab_renders_without_state():
	var t: FaithTab = FaithTabScene.instantiate()
	add_child_autofree(t)
	await get_tree().process_frame
	assert_not_null(t)

func test_tab_renders_child_components_without_doctrine_actions_list():
	var state := _make_state()
	add_child_autofree(state)
	var t := await _instance_tab(state)
	assert_not_null(t.get_node("%DoctrineActions"))
	assert_not_null(t.get_node("%TraitCard"))
	assert_eq(t.find_children("DoctrineList", "", true, false).size(), 0)

func test_tab_propagates_state_to_children():
	var state := _make_state()
	add_child_autofree(state)
	var t := await _instance_tab(state)
	assert_eq(t.get_node("%DoctrineActions").state, state)
	assert_eq(t.get_node("%TraitCard").state, state)

func test_tab_refresh_propagates_to_children():
	var state := _make_state()
	add_child_autofree(state)
	var t := await _instance_tab(state)
	# Mutuj os i sprawdz, ze refresh dociera
	state.get_player_religion().axes["A"] = 100.0
	t.refresh()
	assert_eq(t.get_node("%DoctrineActions").get_node("%ASlider").get_node("%ValueLabel").text, "100")

func test_tab_refresh_no_op_when_state_null():
	var t: FaithTab = FaithTabScene.instantiate()
	add_child_autofree(t)
	await get_tree().process_frame
	t.refresh()  # Bez crasha
	assert_null(t.state)

func test_two_pages_and_one_visible_at_a_time() -> void:
	var state := _make_state()
	add_child_autofree(state)
	var t := await _instance_tab(state)
	for row: Array in [["%DoctrineButton", true], ["%ScholarsButton", false], ["%ScholarsButton", false], ["%DoctrineButton", true]]:
		(t.get_node(row[0]) as Button).pressed.emit()
		assert_eq(t.get_node("%DoctrinePage").visible, row[1])
		assert_eq(t.get_node("%ScholarsPage").visible, not row[1])
		assert_eq(t.get_node("%DoctrineButton").button_pressed, row[1])
		assert_eq(t.get_node("%ScholarsButton").button_pressed, not row[1])

# Spec 25: przy 1280x720 strona „Doktryna” mieści się bez przewijania, także z prognozą i z powodami blokad.
func test_doctrine_page_fits_the_smallest_window_for_every_religion() -> void:
	var state := _make_state()
	add_child_autofree(state)
	var ids: Array = state.all_religions().map(func(r: Religion) -> String: return r.id).filter(
		func(id: String) -> bool: return not state.province_graph.provinces_with_owner(id).is_empty())
	assert_eq(ids.size(), 7)
	var fires := 0
	for id: String in ids:
		state.player_religion_id = id
		var religion: Religion = state.get_player_religion()
		var start := religion.prestige
		for prestige: int in [start, 20, 0]:
			religion.prestige = prestige
			await _assert_doctrine_fits(state, "%s, prestiż %d" % [id, prestige])
		# Po soborach i ideach osie mają ułamki, więc napisy na przyciskach są dłuższe.
		var axes := religion.axes.duplicate()
		for axis: String in DoctrineActions.AXES:
			religion.axes[axis] += 0.5
		await _assert_doctrine_fits(state, "%s, ułamki" % id)
		religion.axes = axes
		if religion.action_id == OwnActionManager.SACRED_FIRE:
			religion.prestige = start
			var province: Province = state.province_graph.provinces_with_owner(id)[0]
			assert_true(OwnActionManager.new().use(state, religion, province.id))
			state.current_turn += 1
			await _assert_doctrine_fits(state, "%s, po Świętym Ogniu" % id)
			fires += 1
	assert_eq(fires, 1)

func _assert_doctrine_fits(state: Node, label: String) -> void:
	var shell: MainShell = preload("res://scenes/ui/MainShell.tscn").instantiate()
	add_child(shell)
	shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
	shell.size = Vector2(1280, 720)
	shell.bind_state(state)
	shell.set_current_tab("faith")
	var t: FaithTab = shell.get_node("%FaithTab")
	var actions: DoctrineActions = t.get_node("%DoctrineActions")
	var scroll: ScrollContainer = t.get_node("%Scroll")
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	# Bez wyboru, potem każda oś w obie strony: linia o skutkach ma wtedy różną długość.
	var choices: Array = [["A", 0]]
	for axis: String in DoctrineActions.AXES:
		choices.append_array([[axis, -1], [axis, 1]])
	for choice: Array in choices:
		actions._on_direction_chosen(choice[1], choice[0])
		for i in 3:
			await get_tree().process_frame
		var where := "%s, wybór %s %d" % [label, choice[0], choice[1]]
		assert_lte(bar.max_value, bar.page, where)
		assert_lte(actions.get_global_rect().end.x, scroll.get_global_rect().end.x, where)
		for button: Button in actions.find_children("*", "Button", true, false):
			assert_lte(button.get_global_rect().end.x, scroll.get_global_rect().end.x, "%s, %s" % [where, button.text])
		for axis: String in DoctrineActions.AXES:
			var line: Label = actions.get_node("%%%sSlider" % axis).get_node("%EffectsLabel")
			assert_eq(line.get_visible_line_count(), line.get_line_count(), where)
			# Jeden wiersz o położeniu; po wyborze kierunku najwyżej nagłówek i skutki.
			assert_lte(line.get_line_count(), 2 if axis == choice[0] and choice[1] != 0 else 1, "%s, oś %s" % [where, axis])
			assert_lte(line.get_global_rect().end.x, scroll.get_global_rect().end.x, where)
	shell.free()
