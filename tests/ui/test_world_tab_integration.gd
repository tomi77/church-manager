extends GutTest

const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const WarScript := preload("res://scripts/engine/War.gd")

func _make_state() -> Node:
	var gs: Node = GameStateScript.new()
	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("islam", religions, graph)
	return gs

func _shell(state: Node) -> MainShell:
	var s: MainShell = MainShellScene.instantiate()
	add_child_autofree(s)
	await get_tree().process_frame
	s.bind_state(state)
	return s

func test_full_loop_alliance():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 100
	var dm := DiplomacyManager.new()
	var rel := dm.get_or_create_relation(state, "islam", "western_christianity")
	rel.theological_trust = 70.0

	var shell := await _shell(state)
	var world: WorldTab = shell.get_node("%WorldTab")
	world._on_religion_selected("western_christianity")

	var panel: ActionPanel = world.get_node("%ActionPanel")
	panel.get_node("%AllianceButton").emit_signal("pressed")

	# Sojusz aktywny
	var rel_after := dm.get_or_create_relation(state, "islam", "western_christianity")
	assert_true(rel_after.alliance_active)
	# Prestiż spadł
	assert_eq(state.get_player_religion().prestige, 76)	# 100 - 20 × 0,8 (Hierarchia) × 1,5 (brak kontaktu)
	# Header zaktualizowany
	assert_eq(shell.get_node("%Header").get_node("%PrestigeLabel").text, "⚑ 76")
	# Marker w liście (po refreshu)
	var list: RelationList = world.get_node("%RelationList")
	assert_eq(list._items["western_christianity"].marker, "🔗")

func test_full_loop_rewanz():
	var state := _make_state()
	add_child_autofree(state)
	var player: Religion = state.get_player_religion()
	player.interdict_grievance_from_id = "western_christianity"
	player.interdict_grievance_until = state.current_turn + 5
	player.axes["C"] = 20.0

	var shell := await _shell(state)
	var world: WorldTab = shell.get_node("%WorldTab")
	world._on_religion_selected("western_christianity")

	var panel: ActionPanel = world.get_node("%ActionPanel")
	var rewanz_btn: Button = panel.get_node("%RewanzButton")
	assert_true(rewanz_btn.visible)

	rewanz_btn.emit_signal("pressed")
	panel.get_node("%ConfirmDialog").emit_signal("confirmed")

	# Wojna utworzona
	var has_war: bool = false
	for war: War in state.active_wars:
		if war.attacker_id == "islam" and war.defender_id == "western_christianity" and war.casus_belli == "rewanz":
			has_war = true
	assert_true(has_war)
	# Grievance wyzerowany
	assert_eq(player.interdict_grievance_from_id, "")
	# Marker w liście zmienił się na ⚔
	var list: RelationList = world.get_node("%RelationList")
	assert_eq(list._items["western_christianity"].marker, "⚔")

# Poza interdyktem NPC nic nie losują, więc tura ma jeden możliwy przebieg.
class InterdictOnlyAI extends AIManager:
	func should_interdict() -> bool:
		return true
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false
	func should_preach(_religion: Religion) -> bool:
		return false
	func should_react() -> bool:
		return false
	func choose_war_target(_state: Node, _attacker: Religion, _only_id: String = "") -> Dictionary:
		return {}

func test_full_loop_npc_interdict_to_rewanz_war():
	var state := _make_state()
	add_child_autofree(state)
	state.current_turn = TurnManager.NPC_GRACE_TURNS + 5
	var player: Religion = state.get_player_religion()
	player.prestige = 100
	var author: Religion = state.get_religion("zoroastrianism")
	author.prestige = 100
	var war: War = WarScript.new()
	war.attacker_id = "islam"
	war.defender_id = author.id
	state.active_wars.append(war)
	WarManager.new().conclude_peace(war, {}, state)
	DiplomacyManager.new().get_or_create_relation(state, "islam", author.id).military_tension = 60.0

	var shell := await _shell(state)
	# „Zakończ turę” tworzy własny TurnManager bez wstrzykniętego losu, więc test
	# wykonuje te same kroki co Header: rozliczenie i sygnał turn_ended.
	var tm := TurnManager.new()
	tm.set_ai_override(InterdictOnlyAI.new())
	tm.process_turn(state)
	shell.get_node("%Header").emit_signal("turn_ended")

	var summary: TurnSummaryDialog = shell._summary_dialog
	assert_not_null(summary)
	assert_string_contains(summary.get_node("%OwnLabel").text,
		"Interdykt przeciw Tobie, autor: %s." % author.display_name)
	summary.get_node("%CloseButton").emit_signal("pressed")

	shell.set_current_tab("world")
	var world: WorldTab = shell.get_node("%WorldTab")
	world._on_religion_selected(author.id)
	var panel: ActionPanel = world.get_node("%ActionPanel")
	var rewanz_btn: Button = panel.get_node("%RewanzButton")
	assert_true(panel.get_node("%GrievanceBox").visible)
	assert_true(rewanz_btn.visible)
	assert_false(rewanz_btn.disabled)

	rewanz_btn.emit_signal("pressed")
	assert_true(panel.get_node("%ConfirmDialog").visible)
	panel.get_node("%ConfirmDialog").emit_signal("confirmed")

	var found: War = WarManager.new().find_war("islam", author.id, state)
	assert_not_null(found)
	if found != null:
		assert_eq(found.attacker_id, "islam")
		assert_eq(found.casus_belli, "rewanz")
	assert_false(panel.get_node("%GrievanceBox").visible)
	panel.get_node("%ConfirmDialog").hide()

func test_full_loop_peace_council_ends_war():
	var state := _make_state()
	add_child_autofree(state)
	var player: Religion = state.get_player_religion()
	player.prestige = 100
	player.war_weariness = 60.0
	var war: War = WarScript.new()
	war.attacker_id = "islam"
	war.defender_id = "zoroastrianism"
	war.state = "BATTLING"
	war.casus_belli = "stlumienie_herezji"
	state.active_wars.append(war)

	var shell := await _shell(state)
	var world: WorldTab = shell.get_node("%WorldTab")
	var conflict: ConflictSection = world.get_node("%ConflictSection")
	assert_true(conflict.visible)

	var row: VBoxContainer = conflict.get_node("%ListVBox").get_child(0)
	var peace_btn: Button = row.get_child(1).get_child(0)
	peace_btn.emit_signal("pressed")

	# Weariness zmalał per spec 04 sek.4
	assert_lt(state.get_player_religion().war_weariness, 60.0)

func test_full_loop_end_turn_advances():
	var state := _make_state()
	add_child_autofree(state)
	var initial_turn: int = state.current_turn

	var shell := await _shell(state)
	shell.get_node("%Header").get_node("%EndTurnButton").emit_signal("pressed")

	assert_eq(state.current_turn, initial_turn + 1)
	assert_string_contains(shell.get_node("%Header").get_node("%TurnLabel").text, str(state.current_turn))

func test_action_panel_stays_inside_the_window_in_every_bond():
	for row: Array in [["vassal", "RenounceButton"], ["patron", "ReleaseButton"],
			["alliance", "BreakAllianceButton"], ["grievance", "RewanzButton"], ["council", "PickerContainer"], ["vassal_council", "PickerContainer"]]:
		var state := _make_state()
		add_child_autofree(state)
		var player: Religion = state.get_player_religion()
		var west: Religion = state.get_religion("western_christianity")
		var rel := DiplomacyManager.new().get_or_create_relation(state, player.id, west.id)
		match row[0]:
			"vassal": player.suzerain_id = west.id
			"patron", "vassal_council": west.suzerain_id = player.id
			"alliance":
				rel.alliance_active = true
				rel.vassalage_ended_turn = state.current_turn	# widać też powód blokady patronatu
			"grievance":
				player.interdict_grievance_from_id = west.id
				player.interdict_grievance_until = state.current_turn + 5
				player.war_weariness = 85.0	# najdłuższy tekst ramki
			"council":
				rel.theological_trust = 45.0	# długi powód przy sojuszu
				player.axes["C"] = 50.0
				west.factions.clear()
		var shell: MainShell = MainShellScene.instantiate()
		add_child_autofree(shell)
		shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
		shell.size = Vector2(1280, 720)
		shell.bind_state(state)
		shell.set_current_tab("world")
		var world: WorldTab = shell.get_node("%WorldTab")
		world.preselect_religion(west.id)
		if row[0] == "council":
			world.get_node("%ActionPanel").get_node("%EcuCouncilButton").emit_signal("pressed")
		if row[0] == "vassal_council":
			player.prestige = 1000
			world.get_node("%ActionPanel").refresh()
			world.get_node("%ActionPanel").get_node("%VassalCouncilButton").emit_signal("pressed")
		for i in 4:
			await get_tree().process_frame
		var panel: ActionPanel = world.get_node("%ActionPanel")
		var scroll: ScrollContainer = world.get_node("VBox/MasterDetail/ActionScroll")
		var content: Control = world.get_parent()
		assert_true(panel.get_node("%" + row[1]).is_visible_in_tree(), row[0])
		assert_lte(scroll.get_global_rect().end.x, content.get_global_rect().end.x, row[0])
		var bar := scroll.get_v_scroll_bar()
		var right := bar.global_position.x if bar.visible else scroll.get_global_rect().end.x
		assert_lte(panel.get_global_rect().end.x, right, row[0])
		for control: Control in panel.find_children("*", "Control", true, false):
			if control.is_visible_in_tree():
				assert_lte(control.get_global_rect().end.x, right, "%s: %s" % [row[0], control.name])
