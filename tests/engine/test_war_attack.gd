extends GutTest

const GameStateScript := preload("res://scripts/engine/GameState.gd")

func _state(player_id: String = "slavic_paganism") -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	autofree(gs)
	return gs

func _war(gs: Node, attacker_id: String = "slavic_paganism", defender_id: String = "eastern_christianity") -> War:
	var war := War.new()
	war.attacker_id = attacker_id
	war.defender_id = defender_id
	war.state = "BATTLING"
	gs.active_wars.append(war)
	return war

func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng

func test_only_bordering_enemy_provinces_can_be_attacked() -> void:
	var gs := _state()
	var wm := WarManager.new()
	var war := _war(gs)
	assert_eq(wm.attackable_provinces(war, "slavic_paganism", gs), ["tracja"] as Array[String])
	assert_eq(wm.attack_block_reason(war, "slavic_paganism", "konstantynopol", gs), "not_adjacent")
	assert_eq(wm.attack_block_reason(war, "slavic_paganism", "kijow", gs), "invalid_target")
	assert_eq(wm.attack_block_reason(war, "slavic_paganism", "mekka", gs), "invalid_target")
	assert_eq(wm.attack_block_reason(war, "slavic_paganism", "missing", gs), "invalid_target")

func test_war_state_blocks_attack() -> void:
	var gs := _state()
	var wm := WarManager.new()
	var war := _war(gs)
	for entry: Array in [["MOBILIZING", "mobilizing"], ["ENDED", "war_ended"]]:
		war.state = entry[0]
		assert_eq(wm.attack_block_reason(war, "slavic_paganism", "tracja", gs), entry[1])
	war.state = "BATTLING"
	gs.get_player_religion().defeated_at_turn = 1
	assert_eq(wm.attack_block_reason(war, "slavic_paganism", "tracja", gs), "game_over")

func test_one_attack_per_war_per_turn() -> void:
	var gs := _state()
	var wm := WarManager.new()
	var war := _war(gs)
	gs.get_religion("eastern_christianity").prestige = 1000000
	assert_eq(wm.attack_province(war, "slavic_paganism", "tracja", gs, _rng(1))["error"], "")
	assert_eq(war.battles_lost, 1)
	assert_eq(wm.attack_province(war, "slavic_paganism", "tracja", gs, _rng(1))["error"], "used")
	assert_eq(war.battles_lost, 1)
	gs.advance_turn()
	assert_eq(wm.attack_block_reason(war, "slavic_paganism", "tracja", gs), "")

func test_occupation_keeps_the_owner_and_is_not_a_springboard() -> void:
	var gs := _state()
	var wm := WarManager.new()
	var war := _war(gs)
	gs.get_player_religion().prestige = 1000000
	assert_true(wm.attack_province(war, "slavic_paganism", "tracja", gs, _rng(1))["victory"])
	assert_eq(gs.province_graph.get_province("tracja").owner, "eastern_christianity")
	assert_eq(wm.occupied_provinces(war, gs), ["tracja"] as Array[String])
	for i in WarManager.OCCUPATION_TURNS:
		gs.advance_turn()
	assert_eq(wm.attack_block_reason(war, "slavic_paganism", "tracja", gs), "occupied")
	assert_eq(wm.attack_block_reason(war, "slavic_paganism", "konstantynopol", gs), "not_adjacent")

func test_same_seed_gives_the_same_battle() -> void:
	var results: Array = []
	for i in 2:
		var gs := _state()
		var war := _war(gs)
		var rng := _rng(7)
		var line: Array[bool] = []
		for turn in 10:
			war.resting_until.clear()
			war.contested_provinces.clear()
			line.append(WarManager.new().attack_province(war, "slavic_paganism", "tracja", gs, rng)["victory"])
			gs.advance_turn()
		results.append(line)
	assert_eq(results[0], results[1])
	assert_true(results[0].has(true) and results[0].has(false), "seed ma dać oba wyniki")

func test_npc_attack_uses_the_injected_rng() -> void:
	var outcomes: Array = []
	for i in 2:
		seed(i)	 # globalny generator nie może mieć wpływu
		var gs := _state("islam")
		var war := _war(gs)
		var tm := TurnManager.new()
		tm.set_ai_override(AIManager.new(_rng(5)))
		var battles: Array[bool] = []	# wynik bitwy w każdej turze, nie tylko suma
		for turn in 12:
			war.resting_until.clear()
			war.contested_provinces.clear()
			var won := war.battles_won
			war.last_strike_turn["eastern_christianity"] = gs.current_turn	# badamy tylko napastnika
			tm._npc_attack_wars(gs)
			gs.advance_turn()
			battles.append(war.battles_won > won)
		assert_eq(war.battles_won + war.battles_lost, 12, "jedna bitwa na turę")
		outcomes.append(battles)
	assert_eq(outcomes[0], outcomes[1])
	assert_true(outcomes[0].has(true) and outcomes[0].has(false), "seed ma dać oba wyniki")
