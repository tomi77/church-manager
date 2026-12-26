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
