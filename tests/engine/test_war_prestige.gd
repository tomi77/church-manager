extends GutTest

# Spec 23 etap 6a: prestiż za wynik wojny i za długi pokój.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const SLAVS := "slavic_paganism"
const EAST := "eastern_christianity"

var wm := WarManager.new()

# Bez uczonych, kaznodziejów, wojen, interdyktów i własnych akcji NPC: prestiż zmieniają tylko badane reguły.
class QuietAI extends AIManager:
	func should_feast() -> bool:
		return false
	func should_pray_grace() -> bool:
		return false
	func should_strike_disaster() -> bool:
		return false
	func should_use_own_action() -> bool:
		return false
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false
	func should_preach(_religion: Religion) -> bool:
		return false
	func choose_war_target(_state: Node, _attacker: Religion, _only_id: String = "") -> Dictionary:
		return {}
	func should_interdict() -> bool:
		return false

# Prognoza w okienku pokoju ma się zgadzać z tym, co naprawdę zrobi pokój.
func test_the_forecast_equals_what_peace_really_does() -> void:
	# [prowincje okupowane i żądane, czy była bitwa, prestiż obrońcy przed]
	for row: Array in [[["tracja"], true, 100], [["tracja", "anatolia"], true, 4], [[], true, 100], [[], false, 100]]:
		var gs := _state()
		var war := War.new()
		war.attacker_id = SLAVS
		war.defender_id = EAST
		war.state = "BATTLING"
		war.battles_won = 1 if row[1] else 0
		war.contested_provinces.assign(row[0])
		gs.active_wars.append(war)
		gs.get_religion(SLAVS).prestige = 100
		gs.get_religion(EAST).prestige = row[2]
		var terms: Dictionary = {} if row[0].is_empty() else wm.annexation_terms(war, gs)
		var forecast := {}
		for id: String in [SLAVS, EAST]:
			forecast[id] = wm.peace_prestige_change(war, terms, id, gs)
		assert_true(wm.conclude_peace(war, terms, gs))
		assert_eq(gs.get_religion(SLAVS).prestige - 100, forecast[SLAVS], str(row))
		assert_eq(gs.get_religion(EAST).prestige - row[2], forecast[EAST], str(row))

func _state(player_id: String = "islam") -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	for religion: Religion in gs.all_religions():
		religion.prestige = 100
	return gs

# Wojna Słowian z Bizancjum; bitwy i okupację ustawia test.
func _war(gs: Node, battles: int, occupied: Array[String] = []) -> War:
	var war := War.new()
	war.attacker_id = SLAVS
	war.defender_id = EAST
	war.state = "BATTLING"
	war.battles_won = battles
	war.contested_provinces = occupied
	gs.active_wars.append(war)
	return war

func _east_provinces(gs: Node, count: int) -> Array[String]:
	var ids: Array[String] = []
	for province: Province in gs.province_graph.provinces_with_owner(EAST):
		if ids.size() < count:
			ids.append(province.id)
	assert_eq(ids.size(), count)
	return ids

func _assert_prestige(gs: Node, slavs: int, east: int, what: String) -> void:
	assert_eq(gs.get_religion(SLAVS).prestige, slavs, what + ": atakujący")
	assert_eq(gs.get_religion(EAST).prestige, east, what + ": obrońca")

func test_annexation_pays_the_attacker_up_to_the_limit_and_costs_the_defender() -> void:
	for row: Array in [[1, 30], [2, 40], [3, 50], [4, 50]]:
		var gs := _state()
		var war := _war(gs, 1, _east_provinces(gs, row[0]))
		assert_true(wm.conclude_peace(war, wm.annexation_terms(war, gs), gs))
		_assert_prestige(gs, 100 + row[1], 85, "prowincje: %d" % row[0])

func test_defender_who_lost_nothing_after_a_battle_gains_prestige() -> void:
	# [bitwy wygrane, przegrane, prestiż Bizancjum]; [0, 1] to odparty atak
	for row: Array in [[0, 0, 100], [1, 0, 120], [0, 1, 120]]:
		var gs := _state()
		var war := _war(gs, row[0], ["tracja"] as Array[String])	# okupacja bez aneksji to nie strata
		war.battles_lost = row[1]
		assert_true(wm.conclude_peace(war, {}, gs))
		_assert_prestige(gs, 100, row[2], "bitwy: %d/%d" % [row[0], row[1]])

func test_a_collapse_from_exhaustion_pays_like_a_peace() -> void:
	# [kto padł, okupowane, prestiż Słowian, prestiż Bizancjum]
	for row: Array in [[SLAVS, 1, 100, 120], [EAST, 1, 130, 85], [EAST, 0, 100, 100]]:
		var gs := _state()
		wm.force_loss(_war(gs, 1, _east_provinces(gs, row[1])), row[0], gs)
		_assert_prestige(gs, row[2], row[3], str(row))

func test_every_way_to_end_a_war_pays_exactly_once() -> void:
	for way: String in ["conclude_peace", "npc_accepts", "player_accepts", "force_loss", "turn"]:
		var gs := _state(EAST if way == "player_accepts" else "islam")
		var war := _war(gs, 1, ["tracja"] as Array[String])
		var terms := wm.annexation_terms(war, gs)
		match way:
			"conclude_peace":
				wm.conclude_peace(war, terms, gs)
			"npc_accepts":
				gs.get_religion(EAST).war_weariness = WarManager.ACCEPT_ANNEXATION_WEARINESS + 1.0
				assert_true(wm.propose_peace(war, SLAVS, terms, gs))
			"player_accepts":
				assert_true(wm.propose_peace(war, SLAVS, terms, gs))
				_assert_prestige(gs, 100, 100, "sama propozycja nic nie daje")
				assert_true(wm.answer_peace_offer(gs.pending_peace_offers[0], true, gs))
			"force_loss":
				wm.force_loss(war, EAST, gs)
			"turn":
				gs.get_religion(EAST).war_weariness = WarManager.WEARINESS_FORCED_PEACE
				TurnManager.new()._process_active_wars(gs)
		assert_eq(gs.active_wars.size(), 0, way)
		_assert_prestige(gs, 130, 85, way)
		assert_false(wm.conclude_peace(war, terms, gs), way)
		wm.force_loss(war, EAST, gs)
		_assert_prestige(gs, 130, 85, way + ", druga próba")

func test_events_carry_the_real_change() -> void:
	var gs := _state()
	gs.get_religion(EAST).prestige = 4
	var war := _war(gs, 1, ["tracja"] as Array[String])
	wm.conclude_peace(war, wm.annexation_terms(war, gs), gs)
	assert_eq(gs.get_religion(EAST).prestige, 0)
	var amounts := {}
	for event: Dictionary in gs.turn_events:
		if event["kind"] == "war_prestige":
			amounts[event["from_id"]] = event["amount"]
	assert_eq(amounts, {SLAVS: 30, EAST: -4})

# === Długi pokój ===

func _gain(gs: Node, religion_id: String, turn: int) -> int:
	gs.current_turn = turn
	var before: int = gs.get_religion(religion_id).prestige
	TurnManager.new()._apply_peace_prestige(gs)
	return gs.get_religion(religion_id).prestige - before

func test_peace_pays_from_the_eleventh_turn_of_the_game() -> void:
	var gs := _state()
	for row: Array in [[1, 0], [10, 0], [11, 2], [12, 2], [50, 2]]:
		assert_eq(_gain(gs, SLAVS, row[0]), row[1], "tura %d" % row[0])
	gs.get_religion(SLAVS).defeated_at_turn = 50
	assert_eq(_gain(gs, SLAVS, 51), 0, "religia, która przegrała, nic nie dostaje")

func test_any_war_restarts_the_count_for_both_sides_only() -> void:
	var gs := _state()
	gs.current_turn = 30
	var war := _war(gs, 0)
	for id: String in [SLAVS, EAST]:
		assert_eq(_gain(gs, id, 30), 0, "trwa wojna")
	assert_eq(_gain(gs, "islam", 30), 2, "cudza wojna nie przeszkadza")
	wm.conclude_peace(war, {}, gs)	# tura 30 jest jeszcze turą wojny
	for id: String in [SLAVS, EAST]:
		assert_eq(_gain(gs, id, 40), 0, "dziesiąta tura pokoju")
		assert_eq(_gain(gs, id, 41), 2, "jedenasta")

func test_a_religion_born_in_a_schism_counts_from_its_birth() -> void:
	var gs := _state()
	gs.get_religion(SLAVS).birth_turn = 25
	assert_eq(_gain(gs, SLAVS, 35), 0)
	assert_eq(_gain(gs, SLAVS, 36), 2)

func test_the_turn_pays_for_peace_but_not_in_the_turn_a_war_ends() -> void:
	var gs := _state()
	gs.current_turn = 20
	_war(gs, 1)
	gs.get_religion(EAST).war_weariness = WarManager.WEARINESS_FORCED_PEACE
	var tm := TurnManager.new()
	tm.set_ai_override(QuietAI.new())
	for province: Province in gs.province_graph.all_provinces():
		province.is_holy_site = false	# święte miejsca też dają prestiż
	for religion: Religion in gs.all_religions():
		religion.axes["D"] = 50.0	# Transcendencja też
	tm.process_turn(gs)
	assert_eq(gs.active_wars.size(), 0)
	assert_eq(gs.get_religion("coptic_christianity").prestige, 100 + WarManager.PEACE_PRESTIGE_PER_TURN)
	assert_eq(gs.get_religion(SLAVS).prestige, 100, "wojna trwała jeszcze w tej turze")

# Pokój gracza zapada przed rozliczeniem, które czyści zdarzenia.
func test_prestige_from_the_players_own_turn_reaches_exactly_one_summary() -> void:
	var gs := _state(SLAVS)
	var war := _war(gs, 1, ["tracja"] as Array[String])
	wm.conclude_peace(war, wm.annexation_terms(war, gs), gs)
	var tm := TurnManager.new()
	tm.set_ai_override(QuietAI.new())
	var kinds := func() -> Array: return gs.turn_events.map(func(e: Dictionary) -> String: return e["kind"])
	tm.process_turn(gs)
	assert_eq(kinds.call(), ["war_prestige", "war_prestige"])
	tm.process_turn(gs)
	assert_eq(kinds.call(), [])
