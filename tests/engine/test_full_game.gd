extends GutTest

# Spec 23 etap 5a: bierna partia może się rozstrzygnąć, ale nie przed turą 40.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const TURNS := 100
const EARLIEST_END_TURN := 40
const PLAYABLE: Array[String] = ["islam", "western_christianity", "eastern_christianity",
	"zoroastrianism", "coptic_christianity", "arabian_paganism", "slavic_paganism"]

class NoScholarAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	func should_strike_disaster() -> bool:
		return false
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false

# Bez losowych kataklizmów i modlitw o łaskę; reszta NPC bez zmian.
class CalmAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	func should_strike_disaster() -> bool:
		return false

func _new_game(player_id: String) -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	var religions := ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph)
	gs.initialize(player_id, religions, graph)
	RelationLoader.apply_from_file(gs, "res://data/relations_historical.json")
	autofree(gs)
	return gs

func _seeded_rng(seed_value: int) -> RandomNumberGenerator:
	seed(seed_value)  # WarManager.attack_province używa globalnego randf()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng

func _play(gs: Node, ai: AIManager) -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(ai)
	for i in TURNS:
		tm.process_turn(gs)
		if gs.game_outcome != null:
			return

func _assert_not_decided_early(gs: Node, label: String) -> void:
	if gs.game_outcome != null:
		assert_gte(gs.game_outcome.end_turn, EARLIEST_END_TURN, "%s: %s/%s" % [
			label, gs.game_outcome.winner_id, gs.game_outcome.reason])
	else:
		assert_eq(gs.current_turn, TURNS + 1, label)
	var player: Religion = gs.get_player_religion()
	if player.defeated_at_turn != -1:
		assert_gte(player.defeated_at_turn, EARLIEST_END_TURN, "%s: porażka %s" % [label, player.defeated_reason])

func test_passive_game_without_scholars_is_not_decided_before_turn_40() -> void:
	for player_id: String in PLAYABLE:
		var gs := _new_game(player_id)
		_play(gs, NoScholarAI.new(_seeded_rng(1)))
		_assert_not_decided_early(gs, player_id)

func test_passive_game_is_not_decided_before_turn_40() -> void:
	for seed_value: int in [1, 2, 3]:
		for player_id: String in PLAYABLE:
			var gs := _new_game(player_id)
			_play(gs, CalmAI.new(_seeded_rng(seed_value)))
			_assert_not_decided_early(gs, "%s seed=%d" % [player_id, seed_value])
