extends GutTest

# Spec 23 etap 3: każda religia może zdobyć prowincję, używając tylko akcji dostępnych w UI.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const PLAYABLE: Array[String] = ["islam", "western_christianity", "eastern_christianity",
	"zoroastrianism", "coptic_christianity", "arabian_paganism", "slavic_paganism"]
const MAX_TURNS := 40

func _new_game(player_id: String) -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	autofree(gs)
	return gs

func _player_turn(gs: Node, rng: RandomNumberGenerator) -> void:
	var wm := WarManager.new()
	var player: Religion = gs.get_player_religion()
	var fighting := false
	for war: War in gs.active_wars.duplicate():
		if war.attacker_id != player.id:
			continue
		fighting = true
		if wm.propose_peace(war, player.id, wm.annexation_terms(war, gs), gs):
			continue
		var targets := wm.attackable_provinces(war, player.id, gs)
		if not targets.is_empty():
			wm.attack_province(war, player.id, targets[0], gs, rng)
	if fighting:
		return
	for other: Religion in gs.all_religions():
		var cbs := wm.declarable_casus_belli(player, other, gs)
		if wm.shares_border(player.id, other.id, gs) and not cbs.is_empty():
			wm.declare_war(player.id, other.id, cbs[0], gs)
			return

func test_every_religion_can_conquer_a_province() -> void:
	for player_id: String in PLAYABLE:
		var gs := _new_game(player_id)
		var rng := RandomNumberGenerator.new()
		rng.seed = 1
		var tm := TurnManager.new()
		tm.set_ai_override(AIManager.new(rng))
		var start: int = gs.province_graph.provinces_with_owner(player_id).size()
		for i in MAX_TURNS:
			_player_turn(gs, rng)
			if gs.province_graph.provinces_with_owner(player_id).size() > start:
				break
			tm.process_turn(gs)
		assert_gt(gs.province_graph.provinces_with_owner(player_id).size(), start, player_id)
		gut.p("%s: pierwsza zdobycz w turze %d" % [player_id, gs.current_turn])
