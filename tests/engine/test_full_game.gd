extends GutTest

# Spec 23 etap 1: bierna partia nie może rozstrzygać się sama.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const TURNS := 100
const PLAYABLE: Array[String] = ["islam", "western_christianity", "eastern_christianity",
	"zoroastrianism", "coptic_christianity", "arabian_paganism", "slavic_paganism"]

class NoScholarAI extends AIManager:
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false

func _new_game(player_id: String) -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	var religions := ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph)
	gs.initialize(player_id, religions, graph)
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

func _assert_undecided(gs: Node, label: String) -> void:
	var outcome: String = "" if gs.game_outcome == null else "%s/%s@%d" % [
		gs.game_outcome.winner_id, gs.game_outcome.reason, gs.game_outcome.end_turn]
	assert_eq(outcome, "", label + ": partia rozstrzygnęła się sama")
	if gs.game_outcome == null:
		assert_eq(gs.current_turn, TURNS + 1, label)
	for r: Religion in gs.all_religions():
		assert_eq(r.defeated_at_turn, -1, "%s: %s przegrała (%s)" % [label, r.id, r.defeated_reason])

func test_passive_world_stays_undecided() -> void:
	for player_id: String in PLAYABLE:
		var gs := _new_game(player_id)
		_play(gs, NoScholarAI.new(_seeded_rng(1)))
		_assert_undecided(gs, player_id)
		assert_eq(gs.all_religions().size(), PLAYABLE.size(), player_id + ": schizma w biernym świecie")

# Światy AI nie dochodzą dziś do wojen ani schizm, więc test obejmuje tylko uczonych i idee.
func test_ai_world_stays_undecided() -> void:
	for seed_value: int in [1, 2, 3]:
		for player_id: String in PLAYABLE:
			var gs := _new_game(player_id)
			_play(gs, AIManager.new(_seeded_rng(seed_value)))
			_assert_undecided(gs, "%s seed=%d" % [player_id, seed_value])
