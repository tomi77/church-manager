extends GutTest

# Spec 23 etap 5b: interdykty, dołączanie do potępień, wyjście z sojuszu i wasalstwa.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const ISLAM := "islam"
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const COPTS := "coptic_christianity"
const SLAVS := "slavic_paganism"

var dm := DiplomacyManager.new()

# Bez relacji startowych: napięcia i zaufanie ustawia test.
func _state(player_id: String = ISLAM) -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	for religion: Religion in gs.all_religions():
		religion.prestige = 1000
	return gs

func _tension(gs: Node, a: String, b: String, value: float) -> RelationState:
	var rel := dm.get_or_create_relation(gs, a, b)
	rel.military_tension = value
	return rel

func _prestige(gs: Node, id: String) -> int:
	return gs.get_religion(id).prestige

# === Bramka i skutki ===

func test_interdict_gate_names_the_reason() -> void:
	var gs := _state()
	assert_eq(dm.interdict_block_reason(gs, WEST, EAST), "")
	assert_eq(dm.interdict_block_reason(gs, WEST, WEST), "invalid")
	assert_eq(dm.interdict_block_reason(gs, WEST, "nobody"), "invalid")
	gs.get_religion(EAST).interdict_immunity_until = gs.current_turn
	assert_eq(dm.interdict_block_reason(gs, WEST, EAST), "", "odporność do bieżącej tury już nie chroni")
	gs.game_outcome = GameOutcome.new()
	assert_eq(dm.interdict_block_reason(gs, WEST, EAST), "game_over")
	gs.game_outcome = null
	gs.get_religion(WEST).prestige = DiplomacyManager.INTERDICT_PRESTIGE_COST - 1
	assert_eq(dm.interdict_block_reason(gs, WEST, EAST), "prestige")
	gs.get_religion(EAST).interdict_immunity_until = gs.current_turn + 1
	assert_eq(dm.interdict_block_reason(gs, WEST, EAST), "immune")
	gs.get_religion(EAST).defeated_at_turn = 1
	assert_eq(dm.interdict_block_reason(gs, WEST, EAST), "target_defeated")
	gs.get_religion(WEST).defeated_at_turn = 1
	assert_eq(dm.interdict_block_reason(gs, WEST, EAST), "game_over")
	assert_false(dm.proclaim_interdict(gs, WEST, EAST))
	assert_eq(gs.get_religion(EAST).interdict_grievance_from_id, "")

func test_condemnation_raises_the_threat_for_ten_turns_without_stacking() -> void:
	var gs := _state()
	gs.current_turn = 30
	assert_true(dm.proclaim_interdict(gs, WEST, EAST))
	assert_true(dm.proclaim_interdict(gs, COPTS, EAST))
	assert_eq(dm.compute_threat_index(gs, EAST), 15.0)
	assert_eq(dm.compute_threat_index(gs, WEST), 0.0)
	gs.current_turn = 39
	assert_eq(dm.compute_threat_index(gs, EAST), 15.0)
	gs.current_turn = 40
	assert_eq(dm.compute_threat_index(gs, EAST), 0.0)

func test_the_player_and_npcs_condemn_the_same_religion_once_per_ten_turns() -> void:
	for source_id: String in [ISLAM, WEST]:
		var gs := _state(ISLAM)
		gs.current_turn = 30
		assert_true(dm.proclaim_interdict(gs, source_id, EAST))
		var prestige := _prestige(gs, source_id)
		for turn: int in [30, 39]:
			gs.current_turn = turn
			assert_eq(dm.interdict_block_reason(gs, source_id, EAST), "repeat", "%s, tura %d" % [source_id, turn])
			assert_false(dm.proclaim_interdict(gs, source_id, EAST))
		assert_eq(_prestige(gs, source_id), prestige, "odrzucony interdykt nic nie kosztuje")
		assert_eq(dm.interdict_block_reason(gs, source_id, COPTS), "", "inny cel bez limitu")
		assert_eq(dm.interdict_block_reason(gs, SLAVS, EAST), "", "inny autor bez limitu")
		gs.current_turn = 40
		assert_true(dm.proclaim_interdict(gs, source_id, EAST), "odrzucona próba nie przesuwa terminu")

func test_every_end_of_a_war_is_remembered() -> void:
	for by_defeat: bool in [false, true]:
		var gs := _state()
		gs.current_turn = 25
		var rel := _tension(gs, SLAVS, EAST, 0.0)
		assert_eq(rel.war_ended_turn, -1)
		var war := War.new()
		war.attacker_id = SLAVS
		war.defender_id = EAST
		gs.active_wars.append(war)
		if by_defeat:
			WarManager.new().force_loss(war, EAST, gs)
		else:
			WarManager.new().conclude_peace(war, {}, gs)
		assert_eq(rel.war_ended_turn, 25, "klęska: %s" % by_defeat)
