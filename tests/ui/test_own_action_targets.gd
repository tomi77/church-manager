extends GutTest

const GameStateScript := preload("res://scripts/engine/GameState.gd")
const ActionPanelScene := preload("res://scenes/ui/world/ActionPanel.tscn")
const DetailPanelScene := preload("res://scenes/ui/map/ProvinceDetailPanel.tscn")
const InputGuard := preload("res://tests/ui/input_guard.gd")
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const ZORO := "zoroastrianism"
const COPTS := "coptic_christianity"
const OldStart := preload("res://tests/old_start.gd")

func _state(player_id: String) -> Node:
	var gs: Node = GameStateScript.new()
	add_child_autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	gs.get_player_religion().prestige = 100
	return gs

func _show(scene: PackedScene, gs: Node) -> Control:
	var node: Control = scene.instantiate()
	add_child_autofree(node)
	await get_tree().process_frame
	node.bind_state(gs)
	return node

func _text(node: Node, label: String) -> String:
	return node.get_node("%" + label).text

func _info(button: Button) -> String:
	return button.get_parent().get_child(1).text

# === Legat ===

func test_legate_button_in_the_world_tab() -> void:
	var gs := _state(WEST)
	var rel := DiplomacyManager.new().get_or_create_relation(gs, WEST, COPTS)
	rel.theological_trust = 30.0
	var panel: ActionPanel = await _show(ActionPanelScene, gs)
	panel.set_target(COPTS)
	var button: Button = panel.get_node("%LegateButton")
	assert_true(button.visible)
	assert_false(button.disabled)
	assert_string_contains(_info(button), "Zaufanie 30 → 45")
	watch_signals(panel)
	panel._guard_until_msec = 1
	InputGuard.prolong(panel)
	button.pressed.emit()
	assert_eq(rel.theological_trust, 30.0, "drugi klik z dwukliku")
	InputGuard.expire(panel)
	button.pressed.emit()
	assert_eq(rel.theological_trust, 45.0)
	assert_signal_emitted(panel, "state_changed")
	assert_true(button.disabled)
	assert_string_contains(_info(button), "Następne użycie za 10 tur.")
	assert_eq(button.tooltip_text, "Następne użycie za 10 tur.")
	InputGuard.prolong(panel)
	panel.get_node("%MissionariesButton").pressed.emit()
	assert_true(gs.missionary_missions.is_empty(), "drugi klik po legacie")

func test_legate_button_belongs_to_the_west() -> void:
	var panel: ActionPanel = await _show(ActionPanelScene, _state(EAST))
	panel.set_target(COPTS)
	assert_false(panel.get_node("%LegateButton").visible)

# === Panel prowincji ===

func test_sacred_fire_button_in_own_province() -> void:
	var gs := _state(ZORO)
	OldStart.apply(gs)
	var province: Province = gs.province_graph.get_province("persepolis")
	province.pressure["islam"] = 40.0
	var panel: ProvinceDetailPanel = await _show(DetailPanelScene, gs)
	panel.set_province("persepolis")
	var actions: ProvinceActions = panel.get_node("%Actions")
	var button: Button = actions.get_node("%OwnActionButton")
	assert_true(button.is_visible_in_tree())
	assert_false(panel.get_node("%ProtectionLabel").visible)
	watch_signals(panel)
	InputGuard.prolong(actions)
	button.pressed.emit()
	assert_eq(province.get_pressure("islam"), 40.0, "drugi klik z dwukliku")
	InputGuard.expire(actions)
	button.pressed.emit()
	assert_signal_emitted_with_parameters(panel, "own_action_used", ["persepolis"])
	assert_eq(province.get_pressure("islam"), 0.0)
	assert_eq(_text(panel, "ProtectionLabel"), "Święty Ogień chroni prowincję %s jeszcze przez 5 tur." % province.display_name)
	assert_true(button.disabled)
	assert_eq(_text(actions, "OwnActionInfoLabel"), "Święty Ogień: Następne użycie za 8 tur.")
	panel.set_province("mezopotamia")
	assert_false(button.visible, "ogień tylko u siebie")

func test_desert_father_button_in_a_foreign_province() -> void:
	var gs := _state(COPTS)
	OldStart.apply(gs)
	var panel: ProvinceDetailPanel = await _show(DetailPanelScene, gs)
	panel.set_province("mezopotamia")
	var actions: ProvinceActions = panel.get_node("%Actions")
	var button: Button = actions.get_node("%OwnActionButton")
	assert_true(button.visible)
	assert_eq(OwnActionManager.new().block_reason(gs, gs.get_player_religion(), "mezopotamia"), "last_province")
	assert_true(button.disabled)
	assert_eq(_text(actions, "OwnActionInfoLabel"), "Ojciec Pustyni: To ostatnia prowincja tej religii: nie da się jej nawrócić.")
	gs.province_graph.get_province("lewant").protected_until = gs.current_turn + 2
	panel.set_province("lewant")
	assert_string_contains(_text(actions, "OwnActionInfoLabel"), "Bez skutku jeszcze przez 2 tury")
	panel.set_province("jerozolima")
	assert_false(_text(actions, "PreachInfoLabel").contains("Święty Ogień"))
	gs.province_graph.get_province("jerozolima").protected_until = gs.current_turn + 2
	panel.set_province("jerozolima")
	assert_string_contains(_text(actions, "PreachInfoLabel"), "Bez skutku jeszcze przez 2 tury")
	gs.province_graph.get_province("lewant").protected_until = 0
	panel.set_province("lewant")
	assert_false(button.disabled)
	assert_string_contains(_text(actions, "OwnActionInfoLabel"), "przez 6 tur")
	InputGuard.expire(actions)
	button.pressed.emit()
	assert_not_null(PreacherManager.new().mission_of(gs, COPTS, "lewant"))
	panel.set_province("nowogrod")
	assert_true(button.disabled)
	panel.set_province("egipt")
	assert_false(button.visible)

func test_map_tab_reports_an_own_action() -> void:
	var gs := _state(ZORO)
	var tab: MapTab = await _show(preload("res://scenes/ui/map/MapTab.tscn"), gs)
	var panel: ProvinceDetailPanel = tab.get_node("%DetailPanel")
	panel.set_province("persepolis")
	watch_signals(tab)
	InputGuard.expire(panel.get_node("%Actions"))
	panel.get_node("%Actions").get_node("%OwnActionButton").pressed.emit()
	assert_signal_emitted(tab, "state_changed")
