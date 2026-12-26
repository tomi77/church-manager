extends GutTest

# Spec 23 etap 7a: pokój i wyczerpanie, gdy okupuje obrońca.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const SLAVS := "slavic_paganism"
const EAST := "eastern_christianity"

var wm := WarManager.new()

func _state(player_id: String = "islam") -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	for religion: Religion in gs.all_religions():
		religion.prestige = 100
	return gs

# Obrońca okupuje podane prowincje napastnika po wygranych bitwach.
func _war(gs: Node, occupied: Array[String], attacker_id: String = SLAVS, defender_id: String = EAST) -> War:
	var war := War.new()
	war.attacker_id = attacker_id
	war.defender_id = defender_id
	war.state = "BATTLING"
	war.battles_lost = maxi(1, occupied.size())
	war.counter_provinces = occupied
	gs.active_wars.append(war)
	return war

func _owner(gs: Node, province_id: String) -> String:
	return gs.province_graph.get_province(province_id).owner

func _prestige(gs: Node) -> Array[int]:
	return [gs.get_religion(SLAVS).prestige, gs.get_religion(EAST).prestige]

func test_the_defender_annexes_and_gets_the_winners_prestige() -> void:
	# [okupowane, nagroda obrońcy]
	for row: Array in [[["panonia"], 30], [["panonia", "morawy"], 40], [["panonia", "morawy", "gardariki", "kijow"], 50]]:
		var gs := _state()
		var occupied: Array[String] = []
		occupied.assign(row[0])
		var war := _war(gs, occupied)
		var terms := wm.annexation_terms(war, gs)
		var forecast: Array[int] = [wm.peace_prestige_change(war, terms, SLAVS, gs), wm.peace_prestige_change(war, terms, EAST, gs)]
		assert_eq(forecast, [-WarManager.PROVINCE_LOSS_PRESTIGE, row[1]] as Array[int], str(row))
		assert_true(wm.conclude_peace(war, terms, gs))
		for id: String in occupied:
			assert_eq(_owner(gs, id), EAST)
		assert_eq(_prestige(gs), [100 + forecast[0], 100 + forecast[1]] as Array[int], "nagroda zwycięzcy zamiast nagrody za obronę")
		assert_eq(war.outcome, "WIN")

func test_the_annexation_event_names_who_lost_and_who_gained() -> void:
	var gs := _state()
	wm.conclude_peace(_war(gs, ["panonia"]), {"annexation": {"provinces": ["panonia"], "policy": "nawracaj"}}, gs)
	var event: Dictionary = gs.turn_events.filter(func(e: Dictionary) -> bool: return e["kind"] == "annexed")[0]
	assert_eq([event["from_id"], event["to_id"], event["province_id"]], [SLAVS, EAST, "panonia"])

func test_assimilation_shifts_the_religion_that_annexed() -> void:
	var gs := _state()
	var before: Array[float] = [gs.get_religion(SLAVS).get_axis("C"), gs.get_religion(EAST).get_axis("C")]
	wm.conclude_peace(_war(gs, ["panonia"]), {"annexation": {"provinces": ["panonia"], "policy": "zasymiluj"}}, gs)
	assert_eq(gs.get_religion(SLAVS).get_axis("C"), before[0])
	assert_eq(gs.get_religion(EAST).get_axis("C"), before[1] + WarManager.ASYMILACJA_AXIS_C_DELTA)

func test_white_peace_with_an_occupying_defender_is_a_won_defence() -> void:
	var gs := _state()
	wm.conclude_peace(_war(gs, ["panonia"]), {}, gs)
	assert_eq(_owner(gs, "panonia"), SLAVS)
	assert_eq(_prestige(gs), [100, 100 + WarManager.DEFENSE_PRESTIGE] as Array[int])
	assert_true(gs.get_religion(EAST).homeland_secured)

func test_an_exhausted_attacker_loses_what_the_defender_occupies() -> void:
	var gs := _state()
	wm.force_loss(_war(gs, ["panonia"]), SLAVS, gs)
	assert_eq(_owner(gs, "panonia"), EAST)
	assert_eq(gs.pending_defeat_events[0].religion_id, SLAVS)
	assert_eq(gs.pending_defeat_events[0].lost_provinces, ["panonia"] as Array[String])
	assert_eq(_prestige(gs), [100 - WarManager.PROVINCE_LOSS_PRESTIGE, 130] as Array[int])

func test_an_exhausted_defender_loses_its_occupation() -> void:
	var gs := _state()
	wm.force_loss(_war(gs, ["panonia"]), EAST, gs)
	assert_eq(_owner(gs, "panonia"), SLAVS)
	assert_eq(gs.pending_defeat_events[0].lost_provinces, [] as Array[String])
	assert_eq(_prestige(gs), [100, 100] as Array[int])

# Remis wyczerpania: pierwszy pada napastnik, a obrońca bierze to, co okupuje.
func test_when_both_are_exhausted_the_attacker_falls_and_loses_land() -> void:
	var gs := _state()
	_war(gs, ["panonia"])
	for id: String in [SLAVS, EAST]:
		gs.get_religion(id).war_weariness = WarManager.WEARINESS_FORCED_PEACE
	TurnManager.new()._process_active_wars(gs)
	assert_eq(_owner(gs, "panonia"), EAST)
	assert_eq(gs.pending_defeat_events.size(), 1)
	assert_eq(gs.pending_defeat_events[0].religion_id, SLAVS)

# Słowianie jako obrońca: aneksja to wygrana wojna; jako napastnik, który stracił ziemię, niczego nie wygrali.
func test_a_counter_annexation_secures_the_homeland_of_the_winner_only() -> void:
	var gs := _state()
	wm.conclude_peace(_war(gs, ["tracja"], EAST, SLAVS), {"annexation": {"provinces": ["tracja"], "policy": "nawracaj"}}, gs)
	assert_true(gs.get_religion(SLAVS).homeland_secured)
	assert_false(gs.get_religion(EAST).homeland_secured)
	gs = _state()
	wm.conclude_peace(_war(gs, ["panonia"]), {"annexation": {"provinces": ["panonia"], "policy": "nawracaj"}}, gs)
	assert_false(gs.get_religion(SLAVS).homeland_secured)
	assert_true(gs.get_religion(EAST).homeland_secured)

class QuietAI extends AIManager:
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false
	func should_attack_in_war(_striker: Religion, _war: War) -> bool:
		return false
	func choose_war_target(_state: Node, _attacker: Religion, _only_id: String = "") -> Dictionary:
		return {}

# Od okupacji do zmiany właściciela w prawdziwym rozliczeniu tury, bez udziału gracza.
func test_npc_defender_annexes_when_the_attacker_gets_tired() -> void:
	var gs := _state()
	var war := _war(gs, ["panonia"])
	var tm := TurnManager.new()
	tm.set_ai_override(QuietAI.new())
	tm.process_turn(gs)
	assert_eq(war.state, "BATTLING", "napastnik nie jest zmęczony")
	gs.get_religion(SLAVS).war_weariness = WarManager.ACCEPT_ANNEXATION_WEARINESS	# w turze jeszcze urośnie
	tm.process_turn(gs)
	assert_eq(war.state, "ENDED")
	assert_eq(_owner(gs, "panonia"), EAST)

# Oba warunki naraz: napastnik chce już białego pokoju, a obrońca by go przyjął. Pierwszeństwo ma okupant.
func test_the_occupier_proposes_before_the_other_side_can_ask_for_white_peace() -> void:
	var gs := _state()
	var war := _war(gs, ["panonia"])
	gs.get_religion(SLAVS).war_weariness = AIManager.AI_PEACE_ATTACKER_WEARINESS_GIVE_UP + 5.0
	gs.get_religion(EAST).war_weariness = WarManager.ACCEPT_WHITE_PEACE_WEARINESS + 5.0
	assert_eq(wm.peace_block_reason(war, SLAVS, {}, gs), "", "biały pokój też byłby możliwy")
	var tm := TurnManager.new()
	tm.set_ai_override(QuietAI.new())
	tm._npc_offer_peace(gs)
	assert_eq(war.state, "ENDED")
	assert_eq(_owner(gs, "panonia"), EAST)

func test_an_npc_defender_offers_the_player_peace_with_annexation() -> void:
	var gs := _state(SLAVS)
	var war := _war(gs, ["panonia"])
	var tm := TurnManager.new()
	tm.set_ai_override(QuietAI.new())
	tm.process_turn(gs)
	assert_eq(gs.pending_peace_offers.size(), 1)
	assert_eq(gs.pending_peace_offers[0].from_id, EAST)
	assert_eq(_owner(gs, "panonia"), SLAVS, "czeka na odpowiedź")
	assert_true(wm.answer_peace_offer(gs.pending_peace_offers[0], true, gs))
	assert_eq(_owner(gs, "panonia"), EAST)
	assert_eq(war.state, "ENDED")

# Panonię Słowian okupują naraz dwaj wrogowie, każdy w swojej wojnie.
func _two_occupiers(gs: Node) -> Array[War]:
	var first := _war(gs, ["panonia"])
	var second := _war(gs, [], "western_christianity", SLAVS)
	second.battles_won = 1
	second.battles_lost = 0
	second.contested_provinces = ["panonia"]
	return [first, second]

func test_annexation_by_one_enemy_ends_the_other_enemys_occupation() -> void:
	var gs := _state()
	var wars := _two_occupiers(gs)
	assert_eq(wm.occupier_id(wars[1], gs), "western_christianity")
	gs.get_religion(SLAVS).war_weariness = WarManager.ACCEPT_ANNEXATION_WEARINESS + 5.0
	var tm := TurnManager.new()
	tm.set_ai_override(QuietAI.new())
	tm._npc_offer_peace(gs)
	assert_eq(wars[0].state, "ENDED")
	assert_eq(_owner(gs, "panonia"), EAST)
	assert_eq(wm.occupier_id(wars[1], gs), "")

func test_the_second_demand_is_void_after_the_player_accepts_the_first() -> void:
	var gs := _state(SLAVS)
	_two_occupiers(gs)
	var tm := TurnManager.new()
	tm.set_ai_override(QuietAI.new())
	tm._npc_offer_peace(gs)
	assert_eq(gs.pending_peace_offers.size(), 2)
	var second: PeaceOffer = gs.pending_peace_offers[1]
	assert_true(wm.is_offer_valid(second, gs))
	assert_true(wm.answer_peace_offer(gs.pending_peace_offers[0], true, gs))
	assert_false(wm.is_offer_valid(second, gs))

# Gracz może odbić ziemię, zanim odpowie; żądanie traci wtedy ważność.
func test_a_recapture_voids_the_demand() -> void:
	var gs := _state(SLAVS)
	var war := _war(gs, ["panonia"])
	assert_true(wm.propose_peace(war, EAST, wm.annexation_terms(war, gs), gs))
	gs.get_religion(SLAVS).prestige = 100000000
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	assert_true(wm.attack_province(war, SLAVS, "panonia", gs, rng)["victory"])
	assert_false(wm.answer_peace_offer(gs.pending_peace_offers[0], true, gs))
	assert_eq(_owner(gs, "panonia"), SLAVS)
	assert_eq(war.state, "BATTLING")
