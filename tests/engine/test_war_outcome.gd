extends GutTest

const GameStateScript := preload("res://scripts/engine/GameState.gd")
const TRACJA_TERMS := {"annexation": {"provinces": ["tracja"], "policy": "nawracaj"}}

func _state(player_id: String = "slavic_paganism") -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	autofree(gs)
	return gs

# Wojna Słowian z Bizancjum po wygranej bitwie o Trację, stoczonej przez silnik.
func _war_with_occupied_tracja(gs: Node) -> War:
	var war := War.new()
	war.attacker_id = "slavic_paganism"
	war.defender_id = "eastern_christianity"
	war.state = "BATTLING"
	gs.active_wars.append(war)
	var slavs: Religion = gs.get_religion("slavic_paganism")
	var prestige := slavs.prestige
	slavs.prestige = 1000000
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	assert_true(WarManager.new().attack_province(war, "slavic_paganism", "tracja", gs, rng)["victory"])
	slavs.prestige = prestige
	return war

func _owner(gs: Node, province_id: String) -> String:
	return gs.province_graph.get_province(province_id).owner

func test_annexation_skips_a_province_lost_to_a_schism() -> void:
	var gs := _state()
	var war := _war_with_occupied_tracja(gs)
	var east: Religion = gs.get_religion("eastern_christianity")
	# Tracja przechodzi do religii potomnej, która nie bierze udziału w wojnie.
	var child := SchismManager.new().trigger_schism(east.get_faction("patriarchowie"), east, gs)
	gs.province_graph.get_province("tracja").owner = child.id
	assert_eq(WarManager.new().occupied_provinces(war, gs).size(), 0)
	WarManager.new().conclude_peace(war, TRACJA_TERMS, gs)
	assert_eq(_owner(gs, "tracja"), child.id)
	assert_eq(war.outcome, "DRAW")

func test_province_lost_and_regained_needs_a_new_battle() -> void:
	var gs := _state()
	var war := _war_with_occupied_tracja(gs)
	var tracja: Province = gs.province_graph.get_province("tracja")
	TurnManager.new()._process_active_wars(gs)
	assert_eq(war.contested_provinces, ["tracja"] as Array[String], "trwająca okupacja zostaje")
	tracja.owner = "islam"
	TurnManager.new()._process_active_wars(gs)
	tracja.owner = "eastern_christianity"
	assert_eq(WarManager.new().occupied_provinces(war, gs).size(), 0)

func test_white_peace_returns_the_occupation() -> void:
	var gs := _state()
	var war := _war_with_occupied_tracja(gs)
	WarManager.new().conclude_peace(war, {}, gs)
	assert_eq(_owner(gs, "tracja"), "eastern_christianity")
	assert_eq(war.outcome, "DRAW")

func test_defender_collapse_gives_the_occupation_to_the_attacker() -> void:
	var gs := _state()
	var war := _war_with_occupied_tracja(gs)
	WarManager.new().force_loss(war, "eastern_christianity", gs)
	assert_eq(_owner(gs, "tracja"), "slavic_paganism")
	assert_eq(gs.pending_defeat_events[0].lost_provinces, ["tracja"] as Array[String])
	assert_eq(gs.active_wars.size(), 0)

func test_attacker_collapse_loses_the_occupation() -> void:
	var gs := _state()
	var war := _war_with_occupied_tracja(gs)
	WarManager.new().force_loss(war, "slavic_paganism", gs)
	assert_eq(_owner(gs, "tracja"), "eastern_christianity")
	assert_false(gs.get_religion("slavic_paganism").homeland_secured)

func test_annexation_secures_the_groves() -> void:
	var gs := _state()
	WarManager.new().conclude_peace(_war_with_occupied_tracja(gs), TRACJA_TERMS, gs)
	assert_eq(_owner(gs, "tracja"), "slavic_paganism")
	assert_true(gs.get_religion("slavic_paganism").homeland_secured)

func test_defender_collapse_after_a_lost_battle_secures_the_groves() -> void:
	var gs := _state()
	var war := War.new()
	war.attacker_id = "slavic_paganism"
	war.defender_id = "eastern_christianity"
	war.battles_lost = 1	# bitwa bez zdobyczy: liczy się sama wymuszona porażka
	gs.active_wars.append(war)
	WarManager.new().force_loss(war, "eastern_christianity", gs)
	assert_true(gs.get_religion("slavic_paganism").homeland_secured)

func test_slavic_defender_losing_a_province_in_collapse_does_not_secure() -> void:
	var gs := _state()
	var war := War.new()
	war.attacker_id = "eastern_christianity"
	war.defender_id = "slavic_paganism"
	war.battles_won = 1
	war.contested_provinces = ["panonia"]
	gs.active_wars.append(war)
	WarManager.new().force_loss(war, "slavic_paganism", gs)
	assert_eq(_owner(gs, "panonia"), "eastern_christianity")
	assert_false(gs.get_religion("slavic_paganism").homeland_secured)
