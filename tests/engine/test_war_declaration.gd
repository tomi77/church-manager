extends GutTest

const GameStateScript := preload("res://scripts/engine/GameState.gd")

func _state(player_id: String = "slavic_paganism") -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	autofree(gs)
	return gs

func test_every_playable_religion_has_a_casus_belli_against_each_neighbor() -> void:
	var gs := _state()
	var wm := WarManager.new()
	for religion: Religion in gs.all_religions():
		var neighbors := 0
		for other: Religion in gs.all_religions():
			if other == religion:
				continue
			var cbs := wm.available_casus_belli(religion, other, gs)
			if wm.shares_border(religion.id, other.id, gs):
				neighbors += 1
				assert_eq(cbs.back(), WarManager.BORDER_DISPUTE_CB, "%s -> %s" % [religion.id, other.id])
			else:
				assert_false(cbs.has(WarManager.BORDER_DISPUTE_CB), "%s -> %s" % [religion.id, other.id])
		assert_gt(neighbors, 0, religion.id + ": brak sąsiadów")

func test_border_dispute_costs_double_and_gives_no_bonus() -> void:
	var gs := _state()
	var player: Religion = gs.get_player_religion()
	var prestige := player.prestige
	var war := WarManager.new().declare_war("slavic_paganism", "eastern_christianity", "border_dispute", gs)
	assert_not_null(war)
	assert_eq(player.prestige, prestige - 2 * WarManager.DECLARE_WAR_PRESTIGE)
	assert_eq(WarManager.CB_BONUS["border_dispute"], 0.0)

func test_declare_refusal_reasons_cost_nothing() -> void:
	var gs := _state()
	var wm := WarManager.new()
	var player: Religion = gs.get_player_religion()
	assert_eq(wm.declare_block_reason("slavic_paganism", "slavic_paganism", "border_dispute", gs), "invalid")
	assert_eq(wm.declare_block_reason("slavic_paganism", "missing", "border_dispute", gs), "invalid")
	assert_eq(wm.declare_block_reason("slavic_paganism", "islam", "border_dispute", gs), "no_casus_belli")
	player.prestige = 2 * WarManager.DECLARE_WAR_PRESTIGE - 1
	assert_eq(wm.declare_block_reason("slavic_paganism", "eastern_christianity", "border_dispute", gs), "prestige")
	assert_null(wm.declare_war("slavic_paganism", "eastern_christianity", "border_dispute", gs))
	assert_eq(player.prestige, 2 * WarManager.DECLARE_WAR_PRESTIGE - 1)
	player.prestige = 100
	player.defeated_at_turn = 1
	assert_eq(wm.declare_block_reason("slavic_paganism", "eastern_christianity", "border_dispute", gs), "game_over")
	player.defeated_at_turn = -1
	gs.game_outcome = GameOutcome.new()
	assert_eq(wm.declare_block_reason("slavic_paganism", "eastern_christianity", "border_dispute", gs), "game_over")

func test_a_defeated_religion_cannot_be_attacked_by_anyone() -> void:
	var gs := _state()
	var wm := WarManager.new()
	var slavs: Religion = gs.get_religion("slavic_paganism")
	var east: Religion = gs.get_religion("eastern_christianity")
	assert_eq(wm.declare_block_reason(slavs.id, east.id, "border_dispute", gs), "")
	slavs.interdict_grievance_from_id = east.id
	slavs.interdict_grievance_until = gs.current_turn + 5
	east.defeated_at_turn = 1
	for cb: String in ["border_dispute", "rewanz"]:
		assert_eq(wm.declare_block_reason(slavs.id, east.id, cb, gs), "target_defeated", cb)
		assert_null(wm.declare_war(slavs.id, east.id, cb, gs), cb)
	assert_true(wm.declarable_casus_belli(slavs, east, gs).is_empty())
	assert_eq(wm.declare_block_reason("islam", east.id, "border_dispute", gs), "target_defeated", "NPC")
	assert_eq(slavs.interdict_grievance_from_id, east.id, "odmowa nie zużywa Rewanżu")

# Trwającą wojnę z religią, która w międzyczasie przegrała, da się zakończyć pokojem.
func test_a_war_with_a_defeated_religion_can_still_end() -> void:
	var gs := _state()
	var wm := WarManager.new()
	var war := wm.declare_war("slavic_paganism", "eastern_christianity", "border_dispute", gs)
	gs.get_religion("eastern_christianity").defeated_at_turn = 1
	gs.get_religion("eastern_christianity").war_weariness = WarManager.ACCEPT_WHITE_PEACE_WEARINESS + 1.0
	assert_true(wm.propose_peace(war, "slavic_paganism", {}, gs))
	assert_eq(gs.active_wars.size(), 0)

func test_second_war_between_the_same_pair_is_refused_both_ways() -> void:
	var gs := _state()
	var wm := WarManager.new()
	assert_not_null(wm.declare_war("slavic_paganism", "eastern_christianity", "border_dispute", gs))
	assert_eq(wm.declare_block_reason("slavic_paganism", "eastern_christianity", "border_dispute", gs), "at_war")
	assert_null(wm.declare_war("slavic_paganism", "eastern_christianity", "border_dispute", gs))
	assert_null(wm.declare_war("eastern_christianity", "slavic_paganism", "border_dispute", gs))
	assert_eq(gs.active_wars.size(), 1)
	gs.active_wars.clear()
	assert_not_null(wm.declare_war("eastern_christianity", "slavic_paganism", "border_dispute", gs))

func test_npc_skips_a_casus_belli_it_cannot_afford() -> void:
	var gs := _state()
	var attacker: Religion = gs.get_religion("arabian_paganism")
	var defender: Religion = gs.get_religion("islam")
	DiplomacyManager.new().get_or_create_relation(gs, attacker.id, defender.id).military_tension = 80.0
	defender.prestige = 0	# słaby obrońca: próg szansy tu nie przeszkadza (spec 23, etap 7b)
	defender.war_weariness = 75.0
	attacker.prestige = 2 * WarManager.DECLARE_WAR_PRESTIGE - 1
	assert_false(AIManager.new().should_declare_war(attacker, defender, gs))
	attacker.prestige = 2 * WarManager.DECLARE_WAR_PRESTIGE
	assert_true(AIManager.new().should_declare_war(attacker, defender, gs))

func test_treaties_block_war_both_ways() -> void:
	var gs := _state()
	var wm := WarManager.new()
	var slavs: Religion = gs.get_religion("slavic_paganism")
	var east: Religion = gs.get_religion("eastern_christianity")
	var rel := DiplomacyManager.new().get_or_create_relation(gs, slavs.id, east.id)
	var coalition := Coalition.new()
	coalition.members = [slavs.id, east.id]
	for reason: String in ["alliance", "vassal", "coalition"]:
		rel.alliance_active = reason == "alliance"
		slavs.suzerain_id = east.id if reason == "vassal" else ""
		gs.active_coalitions.clear()
		if reason == "coalition":
			gs.active_coalitions.append(coalition)
		assert_eq(wm.declare_block_reason(slavs.id, east.id, "border_dispute", gs), reason)
		assert_eq(wm.declare_block_reason(east.id, slavs.id, "border_dispute", gs), reason)
		assert_null(wm.declare_war(slavs.id, east.id, "border_dispute", gs))
	gs.active_coalitions.clear()
	assert_eq(wm.declare_block_reason(slavs.id, east.id, "border_dispute", gs), "")
