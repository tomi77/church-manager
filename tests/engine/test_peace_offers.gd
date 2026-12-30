extends GutTest

const GameStateScript := preload("res://scripts/engine/GameState.gd")

# Nie wypowiada nowych wojen i nie atakuje, więc zmienia się tylko zmęczenie.
class IdleAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false
	func should_attack_in_war(_attacker: Religion, _war: War) -> bool:
		return false
	func choose_war_target(_state: Node, _attacker: Religion, _only_id: String = "") -> Dictionary:
		return {}

func _state(player_id: String) -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	autofree(gs)
	return gs

# Słowianie atakują Bizancjum i okupują Trację.
func _war(gs: Node, occupied: bool = true) -> War:
	var war := War.new()
	war.attacker_id = "slavic_paganism"
	war.defender_id = "eastern_christianity"
	war.state = "BATTLING"
	war.battles_won = 1
	if occupied:
		war.contested_provinces = ["tracja"]
	gs.active_wars.append(war)
	return war

func _turn(gs: Node) -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(IdleAI.new())
	tm.process_turn(gs)

func test_npc_accepts_white_peace_above_40_and_annexation_above_60() -> void:
	var gs := _state("slavic_paganism")
	var wm := WarManager.new()
	var war := _war(gs)
	var east: Religion = gs.get_religion("eastern_christianity")
	var annex := wm.annexation_terms(war, gs)
	east.war_weariness = 40.0
	assert_eq(wm.peace_block_reason(war, "slavic_paganism", {}, gs), "refused")
	assert_false(wm.propose_peace(war, "slavic_paganism", {}, gs))
	assert_eq(war.state, "BATTLING")
	east.war_weariness = 41.0
	assert_eq(wm.peace_block_reason(war, "slavic_paganism", {}, gs), "")
	east.war_weariness = 60.0
	assert_eq(wm.peace_block_reason(war, "slavic_paganism", annex, gs), "refused")
	east.war_weariness = 61.0
	assert_true(wm.propose_peace(war, "slavic_paganism", annex, gs))
	assert_eq(gs.province_graph.get_province("tracja").owner, "slavic_paganism")
	assert_eq(gs.active_wars.size(), 0)

func test_only_the_occupying_side_can_demand_provinces() -> void:
	var gs := _state("eastern_christianity")
	var wm := WarManager.new()
	var war := _war(gs)
	assert_eq(wm.peace_block_reason(war, "eastern_christianity", wm.annexation_terms(war, gs), gs), "no_occupation")
	assert_eq(wm.peace_block_reason(war, "islam", {}, gs), "invalid")
	war.contested_provinces.clear()
	assert_eq(wm.peace_block_reason(war, "slavic_paganism", wm.annexation_terms(war, gs), gs), "no_occupation")
	war.counter_provinces = ["panonia"]
	var annex := wm.annexation_terms(war, gs)
	assert_eq(wm.peace_block_reason(war, "slavic_paganism", annex, gs), "no_occupation", "okupuje obrońca")
	gs.get_religion("slavic_paganism").war_weariness = 60.0
	assert_eq(wm.peace_block_reason(war, "eastern_christianity", annex, gs), "refused", "ten sam próg co dla obrońcy")
	gs.get_religion("slavic_paganism").war_weariness = 61.0
	assert_eq(wm.peace_block_reason(war, "eastern_christianity", annex, gs), "")

func test_npc_without_provinces_accepts_any_peace() -> void:
	var gs := _state("slavic_paganism")
	var war := _war(gs, false)
	for province: Province in gs.province_graph.provinces_with_owner("eastern_christianity"):
		province.owner = "islam"
	assert_eq(WarManager.new().peace_block_reason(war, "slavic_paganism", {}, gs), "")

func test_npc_war_continues_until_the_other_npc_consents() -> void:
	var gs := _state("islam")
	var war := _war(gs)
	_turn(gs)
	assert_eq(war.state, "BATTLING", "obrońca nie jest zmęczony")
	gs.get_religion("eastern_christianity").war_weariness = 60.0	# +3 w turze
	_turn(gs)
	assert_eq(war.state, "ENDED")
	assert_eq(gs.province_graph.get_province("tracja").owner, "slavic_paganism")
	assert_eq(gs.pending_peace_offers.size(), 0)

func test_offer_to_the_player_waits_for_the_answer() -> void:
	var gs := _state("eastern_christianity")
	var war := _war(gs)
	_turn(gs)
	assert_eq(gs.pending_peace_offers.size(), 1)
	assert_eq(gs.province_graph.get_province("tracja").owner, "eastern_christianity")
	assert_true(WarManager.new().answer_peace_offer(gs.pending_peace_offers[0], true, gs))
	assert_eq(gs.province_graph.get_province("tracja").owner, "slavic_paganism")
	assert_eq(war.state, "ENDED")
	assert_eq(gs.pending_peace_offers.size(), 0)

func test_rejected_offer_returns_after_the_cooldown() -> void:
	var gs := _state("eastern_christianity")
	var war := _war(gs)
	_turn(gs)
	assert_false(WarManager.new().answer_peace_offer(gs.pending_peace_offers[0], false, gs))
	assert_eq(war.state, "BATTLING")
	for i in WarManager.PEACE_OFFER_COOLDOWN_TURNS - 1:
		_turn(gs)
		assert_eq(gs.pending_peace_offers.size(), 0)
	_turn(gs)
	assert_eq(gs.pending_peace_offers.size(), 1)

func test_ignored_offer_expires_with_the_turn() -> void:
	var gs := _state("eastern_christianity")
	var war := _war(gs)
	_turn(gs)
	assert_eq(gs.pending_peace_offers.size(), 1)
	_turn(gs)
	assert_eq(gs.pending_peace_offers.size(), 0)
	assert_eq(war.state, "BATTLING")
	assert_eq(gs.province_graph.get_province("tracja").owner, "eastern_christianity")

func test_rejected_offer_cannot_be_accepted_later() -> void:
	var gs := _state("eastern_christianity")
	var war := _war(gs)
	_turn(gs)
	var offer: PeaceOffer = gs.pending_peace_offers[0]
	WarManager.new().answer_peace_offer(offer, false, gs)
	assert_false(WarManager.new().answer_peace_offer(offer, true, gs))
	assert_eq(war.state, "BATTLING")
	assert_eq(gs.province_graph.get_province("tracja").owner, "eastern_christianity")

func test_expired_offer_cannot_be_accepted() -> void:
	var gs := _state("eastern_christianity")
	var war := _war(gs)
	_turn(gs)
	var offer: PeaceOffer = gs.pending_peace_offers[0]
	_turn(gs)
	assert_false(WarManager.new().answer_peace_offer(offer, true, gs))
	assert_eq(war.state, "BATTLING")
	assert_eq(gs.province_graph.get_province("tracja").owner, "eastern_christianity")

func test_offer_cannot_be_accepted_after_game_over() -> void:
	var gs := _state("eastern_christianity")
	var war := _war(gs)
	_turn(gs)
	var offer: PeaceOffer = gs.pending_peace_offers[0]
	gs.game_outcome = GameOutcome.new()
	assert_false(WarManager.new().answer_peace_offer(offer, true, gs))
	assert_eq(war.state, "BATTLING")
	assert_eq(gs.province_graph.get_province("tracja").owner, "eastern_christianity")

func test_no_peace_proposals_after_war_end_or_game_over() -> void:
	var gs := _state("slavic_paganism")
	var wm := WarManager.new()
	var war := _war(gs)
	war.state = "ENDED"
	assert_eq(wm.peace_block_reason(war, "slavic_paganism", {}, gs), "war_ended")
	war.state = "BATTLING"
	gs.game_outcome = GameOutcome.new()
	assert_eq(wm.peace_block_reason(war, "slavic_paganism", {}, gs), "game_over")

func test_offer_disappears_when_the_war_ends() -> void:
	var gs := _state("eastern_christianity")
	var war := _war(gs)
	_turn(gs)
	WarManager.new().force_loss(war, "slavic_paganism", gs)
	assert_eq(gs.pending_peace_offers.size(), 0)

func test_offer_is_void_when_the_province_changed_owner() -> void:
	var gs := _state("eastern_christianity")
	var war := _war(gs)
	_turn(gs)
	var offer: PeaceOffer = gs.pending_peace_offers[0]
	gs.province_graph.get_province("tracja").owner = "islam"
	assert_false(WarManager.new().is_offer_valid(offer, gs))
	assert_false(WarManager.new().answer_peace_offer(offer, true, gs))
	assert_eq(gs.province_graph.get_province("tracja").owner, "islam")
	assert_eq(war.state, "BATTLING")

func test_defeated_player_demands_no_land() -> void:
	var gs := _state("slavic_paganism")
	var war := _war(gs)
	gs.get_religion("eastern_christianity").war_weariness = 60.0	# +3 w turze
	gs.get_player_religion().defeated_at_turn = 1
	_turn(gs)
	assert_eq(war.state, "BATTLING")
	assert_eq(gs.province_graph.get_province("tracja").owner, "eastern_christianity")

func test_defeated_player_is_ruled_like_an_npc() -> void:
	var gs := _state("eastern_christianity")
	var war := _war(gs)
	var player: Religion = gs.get_player_religion()
	player.defeated_at_turn = 1
	player.war_weariness = 65.0
	_turn(gs)
	assert_eq(gs.pending_peace_offers.size(), 0)
	assert_eq(war.state, "ENDED")
