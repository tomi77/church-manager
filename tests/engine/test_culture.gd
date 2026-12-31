extends GutTest

# Spec 23 etap 9e: kultura pogan i święto.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const SLAVS := "slavic_paganism"
const ARABS := "arabian_paganism"
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const CAP := Province.PASSIVE_PRESSURE_CAP

var culture: CultureManager

func before_each() -> void:
	culture = CultureManager.new()

# Bez losu i inicjatywy NPC: zostaje sama presja i święta, które włącza test.
class CalmAI extends AIManager:
	var feasts := false
	func should_pray_grace() -> bool:
		return false
	func choose_rescue_province(_state: Node, _religion: Religion) -> String:
		return ""
	func should_strike_disaster() -> bool:
		return false
	func should_use_own_action() -> bool:
		return false
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false
	func should_preach(_religion: Religion) -> bool:
		return false
	func should_react() -> bool:
		return false
	func should_build_temple() -> bool:
		return false
	func should_declare_war(_a: Religion, _d: Religion, _state: Node) -> bool:
		return false
	func should_interdict() -> bool:
		return false
	func should_call_coalition() -> bool:
		return false
	func should_start_diplomacy() -> bool:
		return false
	func should_feast() -> bool:
		return feasts

# `home` prowincji Słowian wokół celu "cel"; każda religia ma też zaplecze, żeby "cel" nie był ostatni.
func _state(home: int = CultureManager.REFERENCE_PROVINCES, player_id: String = SLAVS,
		terrain: String = "plains", sender: String = SLAVS, third: String = "") -> Node:
	var graph := ProvinceGraph.new()
	_add(graph, "cel", EAST, terrain)
	_add(graph, "zaplecze", EAST)
	for i in home:
		_add(graph, "dom%d" % i, sender)
	graph.add_edge("cel", "dom0")
	if third != "":
		_add(graph, "zachod", third)
		_add(graph, "zachod2", third)
		graph.add_edge("cel", "zachod")
	var gs: Node = GameStateScript.new()
	autofree(gs)
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	for religion: Religion in gs.all_religions():
		religion.baseline_axes = {"A": 50.0, "B": 50.0, "C": 50.0, "D": 50.0}
		religion.axes = religion.baseline_axes.duplicate()
		religion.prestige = 100
	return gs

func _add(graph: ProvinceGraph, id: String, owner: String, terrain: String = "plains") -> Province:
	var province := Province.new()
	province.id = id
	province.display_name = id
	province.owner = owner
	province.terrain = terrain
	province.population = 100
	province.pressure = {owner: 80.0}
	graph.add_province(province)
	return province

func _p(gs: Node, id: String) -> Province:
	return gs.province_graph.get_province(id)

func _gain(gs: Node, sender: String = SLAVS) -> float:
	return culture.gain_per_turn(gs, sender, _p(gs, "cel"))

func _turn(gs: Node, ai: CalmAI = null) -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(ai if ai != null else CalmAI.new())
	tm.process_turn(gs)

func _relation(gs: Node, a: String = SLAVS, b: String = EAST) -> RelationState:
	return DiplomacyManager.new().get_or_create_relation(gs, a, b)

func _war(gs: Node) -> War:
	var war := War.new()
	war.attacker_id = EAST
	war.defender_id = SLAVS
	gs.active_wars.append(war)
	return war

# === Kto ma kulturę ===

func test_pagans_and_their_schisms_have_culture_instead_of_preachers() -> void:
	var gs := _state()
	var pm := PreacherManager.new()
	var slavs: Religion = gs.get_religion(SLAVS)
	assert_true(culture.has_culture(slavs))
	assert_false(culture.has_culture(gs.get_religion(EAST)))
	assert_false(culture.has_culture(null))
	assert_eq(pm.block_reason(gs, SLAVS, "cel"), "culture")
	assert_false(pm.dispatch(gs, SLAVS, "cel"))
	var born := SchismManager.new().trigger_schism(slavs.dominant_faction(), slavs, gs)
	assert_true(culture.has_culture(born), "schizma dziedziczy kulturę")
	assert_eq(pm.block_reason(gs, born.id, "cel"), "culture")

func test_slavs_and_arabs_send_no_preachers_as_player_or_npc() -> void:
	for player_id: String in [SLAVS, ARABS, EAST]:
		var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
		var gs: Node = GameStateScript.new()
		autofree(gs)
		gs.initialize(player_id, ReligionLoader.with_provinces(
			ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
		for religion: Religion in gs.all_religions():
			religion.prestige = 500
		var ai := AIManager.new()
		for id: String in [SLAVS, ARABS]:
			assert_eq(ai.choose_preach_target(gs, gs.get_religion(id)), "", id)
			for province: Province in graph.all_provinces():
				assert_false(PreacherManager.new().dispatch(gs, id, province.id))
		assert_eq(gs.preacher_missions.size(), 0)

func test_pagan_province_still_accepts_foreign_preachers() -> void:
	var gs := _state(3, EAST)
	assert_true(PreacherManager.new().dispatch(gs, EAST, "dom0"))

func test_tribal_pluralism_no_longer_gives_a_mission() -> void:
	var gs := _state(2, ARABS, "plains", ARABS)
	assert_eq(PreacherManager.new().mission_limit(gs, ARABS), PreacherManager.MAX_PLAYER_MISSIONS)

# === Siła ===

func test_strength_lists_every_factor() -> void:
	var gs := _state()
	var source := _p(gs, "dom0")
	var base := culture.strength(gs, source)
	assert_eq(base, {"total": 1.0, "provinces": CultureManager.REFERENCE_PROVINCES, "size": 1.0, "believers": 1.0,
		"temple": 1.0, "trait": 1.0, "doctrine": 1.0, "feast": 1.0})
	source.base_population = 100
	source.population = 150
	assert_almost_eq(culture.strength(gs, source)["believers"], 1.5, 0.001)
	source.temple = true
	assert_almost_eq(culture.strength(gs, source)["temple"], 1.0 + CultureManager.TEMPLE_BONUS, 0.001)
	gs.get_religion(SLAVS).axes["A"] = 20.0
	var doctrine := DoctrineEffects.new().preacher_factor(gs.get_religion(SLAVS))
	assert_gt(doctrine, 1.0)
	assert_almost_eq(culture.strength(gs, source)["doctrine"], doctrine, 0.001)
	source.festival_until = gs.current_turn + 1
	assert_eq(culture.strength(gs, source)["feast"], CultureManager.FEAST_FACTOR)
	assert_almost_eq(culture.strength(gs, source)["total"],
		1.5 * (1.0 + CultureManager.TEMPLE_BONUS) * doctrine * CultureManager.FEAST_FACTOR, 0.001)
	source.festival_until = gs.current_turn
	assert_eq(culture.strength(gs, source)["feast"], 1.0, "tura końca jest wyłączna")
	assert_eq(culture.strength(gs, source, true)["feast"], CultureManager.FEAST_FACTOR, "prognoza ze świętem")

func test_tribal_pluralism_strengthens_culture() -> void:
	var gs := _state(CultureManager.REFERENCE_PROVINCES, ARABS, "plains", ARABS)
	assert_almost_eq(culture.strength(gs, _p(gs, "dom0"))["trait"], 1.0 + CultureManager.PLURALISM_BONUS, 0.001)

func test_province_without_base_population_counts_as_full() -> void:
	var gs := _state()
	_p(gs, "dom0").base_population = 0
	assert_eq(culture.strength(gs, _p(gs, "dom0"))["believers"], 1.0)

func test_small_cultures_are_stronger_up_to_a_limit() -> void:
	var reference := float(CultureManager.REFERENCE_PROVINCES)
	for row: Array in [[1, CultureManager.MAX_SIZE_FACTOR], [2, minf(CultureManager.MAX_SIZE_FACTOR, reference / 2.0)],
			[CultureManager.REFERENCE_PROVINCES * 2, 0.5]]:
		var gs := _state(row[0])
		assert_almost_eq(culture.strength(gs, _p(gs, "dom0"))["size"], row[1], 0.001, str(row))

# === Przyrost ===

func test_gain_follows_terrain_and_the_targets_resistance() -> void:
	for row: Array in [["plains", 2.0], ["mountains", 1.0], ["desert", 1.0]]:
		assert_almost_eq(_gain(_state(CultureManager.REFERENCE_PROVINCES, SLAVS, row[0])), row[1], 0.001, row[0])
	var gs := _state()
	gs.get_religion(EAST).trait_id = TraitManager.DESERT_MEMORY
	assert_almost_eq(_gain(gs), 2.0 * (1.0 - TraitManager.DESERT_PRESSURE_CUT), 0.001)
	_p(gs, "cel").protected_until = gs.current_turn + 1
	assert_eq(_gain(gs), 0.0, "Święty Ogień")

func test_only_the_excess_over_50_is_slowed() -> void:
	var gs := _state()
	var target := _p(gs, "cel")
	_p(gs, "dom0").temple = true
	var full := 2.0 * (1.0 + CultureManager.TEMPLE_BONUS)
	for row: Array in [[0.0, full], [CAP - 1.0, 1.0 + (full - 1.0) * CultureManager.OVER_CAP_RATE],
			[CAP, full * CultureManager.OVER_CAP_RATE], [CAP + 10.0, full * CultureManager.OVER_CAP_RATE],
			[100.0, 0.0]]:
		target.pressure[SLAVS] = row[0]
		assert_almost_eq(_gain(gs), row[1], 0.001, str(row))
		_turn(gs)
		assert_almost_eq(target.get_pressure(SLAVS), row[0] + row[1], 0.001, "rozliczenie: %s" % str(row))

func test_neighbours_add_up_in_any_order() -> void:
	var results: Array[float] = []
	for order: Array in [["dom0", "dom1"], ["dom1", "dom0"]]:
		var gs := _state()
		var graph := ProvinceGraph.new()
		for id: String in ["cel", "zaplecze"] + order:
			graph.add_province(_p(gs, id))
		for i in range(2, CultureManager.REFERENCE_PROVINCES):
			graph.add_province(_p(gs, "dom%d" % i))
		for id: String in order:
			graph.add_edge("cel", id)
		_p(gs, "dom1").temple = true
		gs.province_graph = graph
		_p(gs, "cel").pressure[SLAVS] = CAP - 1.0
		var expected := CAP - 1.0 + 1.0 + (2.0 + 2.0 * (1.0 + CultureManager.TEMPLE_BONUS) - 1.0) * CultureManager.OVER_CAP_RATE
		assert_almost_eq(CAP - 1.0 + _gain(gs), expected, 0.001)
		_turn(gs)
		results.append(_p(gs, "cel").get_pressure(SLAVS))
		assert_almost_eq(results[-1], expected, 0.001)
	assert_eq(results[0], results[1])

# === Kiedy kultura stoi ===

func test_war_and_alliance_stop_culture_only_above_50() -> void:
	for reason: String in ["war", "alliance"]:
		var gs := _state()
		if reason == "war":
			_war(gs)
		else:
			_relation(gs).alliance_active = true
		var target := _p(gs, "cel")
		assert_eq(culture.stop_reason(gs, SLAVS, target), reason)
		assert_false(culture.holds(gs, SLAVS, target))
		target.pressure[SLAVS] = CAP - 1.0
		assert_almost_eq(_gain(gs), 1.0, 0.001, "do 50 działa: " + reason)
		target.pressure[SLAVS] = CAP + 6.0
		assert_eq(_gain(gs), 0.0, reason)
		PreacherManager.new().process(gs, CalmAI.new())
		assert_eq(target.get_pressure(SLAVS), CAP + 6.0 - PreacherManager.PRESSURE_DECAY, "opada: " + reason)

func test_pressure_above_50_holds_while_culture_works_and_falls_after() -> void:
	var gs := _state()
	var target := _p(gs, "cel")
	target.pressure[SLAVS] = CAP + 10.0
	target.protected_until = 100	# nic nie dodaje, a kultura nadal działa
	assert_true(culture.holds(gs, SLAVS, target))
	_turn(gs)
	assert_eq(target.get_pressure(SLAVS), CAP + 10.0)
	_p(gs, "dom0").owner = EAST
	assert_eq(culture.stop_reason(gs, SLAVS, target), "no_border")
	_turn(gs)
	assert_eq(target.get_pressure(SLAVS), CAP + 10.0 - PreacherManager.PRESSURE_DECAY)

func test_stop_reason_of_the_others() -> void:
	var gs := _state()
	var target := _p(gs, "cel")
	assert_eq(culture.stop_reason(gs, SLAVS, target), "")
	assert_eq(culture.stop_reason(gs, EAST, _p(gs, "dom0")), "no_culture")
	gs.get_religion(SLAVS).defeated_at_turn = 1
	assert_eq(culture.stop_reason(gs, SLAVS, target), "defeated")
	assert_eq(culture.gain_per_turn(gs, EAST, _p(gs, "dom0")), 0.0)
	assert_eq(culture.gain_per_turn(gs, SLAVS, _p(gs, "dom1")), 0.0, "własna")

# === Nawrócenie ===

func test_culture_alone_converts_and_says_so() -> void:
	var gs := _state()
	var target := _p(gs, "cel")
	target.pressure[SLAVS] = PreacherManager.CONVERSION_PRESSURE
	for turn in PreacherManager.CONVERSION_TURNS:
		_turn(gs)
	assert_eq(target.owner, SLAVS)
	var events: Array = gs.turn_events.filter(func(e: Dictionary) -> bool: return e["kind"] == "converted")
	assert_eq(events.size(), 1)
	assert_eq(events[0]["third_id"], CultureManager.CONVERSION_TAG)

func test_preacher_conversion_is_not_tagged_as_culture() -> void:
	var gs := _state(3, EAST)
	var target := _p(gs, "dom0")
	target.pressure[EAST] = 100.0
	target.conversion_turns[EAST] = PreacherManager.CONVERSION_TURNS - 1
	PreacherManager.new().process(gs, CalmAI.new())
	assert_eq(gs.turn_events[-1]["kind"], "converted")
	assert_eq(gs.turn_events[-1]["third_id"], "")

func test_culture_never_converts_the_last_province() -> void:
	var gs := _state()
	_p(gs, "zaplecze").owner = SLAVS
	var target := _p(gs, "cel")
	target.pressure[SLAVS] = 90.0
	for turn in PreacherManager.CONVERSION_TURNS + 1:
		_turn(gs)
	assert_eq(target.owner, EAST)

# === Święto ===

func test_feast_costs_prestige_and_records_an_event() -> void:
	var gs := _state()
	var tension := _relation(gs).military_tension
	assert_eq(culture.feast_block_reason(gs, SLAVS, "dom0"), "")
	assert_true(culture.start_feast(gs, SLAVS, "dom0"))
	assert_eq(gs.get_religion(SLAVS).prestige, 100 - CultureManager.FEAST_COST)
	assert_eq(_p(gs, "dom0").festival_until, gs.current_turn + CultureManager.FEAST_TURNS)
	assert_eq(culture.festival_turns_left(gs, _p(gs, "dom0")), CultureManager.FEAST_TURNS)
	assert_eq(culture.festival_province(gs, SLAVS), _p(gs, "dom0"))
	assert_eq(_relation(gs).military_tension, tension)
	assert_true(gs.provoked_by_player.is_empty())
	assert_eq(gs.turn_events[-1], {"kind": "culture_feast", "from_id": SLAVS, "to_id": "", "province_id": "dom0",
		"amount": 0, "third_id": "", "turn": gs.current_turn})

func test_feast_gate_names_every_reason() -> void:
	var gs := _state()
	assert_eq(culture.feast_block_reason(gs, SLAVS, "atlantis"), "invalid")
	assert_eq(culture.feast_block_reason(gs, EAST, "zaplecze"), "no_culture")
	assert_eq(culture.feast_block_reason(gs, SLAVS, "cel"), "not_owned")
	assert_eq(culture.feast_block_reason(gs, SLAVS, "dom1"), "no_target", "bez obcych sąsiadów")
	_p(gs, "cel").pressure[SLAVS] = CAP
	_war(gs)
	assert_eq(culture.feast_block_reason(gs, SLAVS, "dom0"), "no_target", "wojna i 50: kultura nic nie doda")
	_p(gs, "cel").pressure[SLAVS] = 30.0
	assert_eq(culture.feast_block_reason(gs, SLAVS, "dom0"), "", "do 50 działa mimo wojny")
	gs.active_wars.clear()
	gs.get_religion(SLAVS).prestige = CultureManager.FEAST_COST - 1
	assert_eq(culture.feast_block_reason(gs, SLAVS, "dom0"), "prestige")
	assert_false(culture.start_feast(gs, SLAVS, "dom0"))
	_p(gs, "dom1").festival_until = gs.current_turn + 1
	assert_eq(culture.feast_block_reason(gs, SLAVS, "dom0"), "festival", "jedno naraz w religii")
	gs.get_religion(SLAVS).defeated_at_turn = 1
	assert_eq(culture.feast_block_reason(gs, SLAVS, "dom0"), "game_over")

func test_feast_effect_shows_each_neighbour() -> void:
	var gs := _state()
	assert_eq(culture.feast_effect(gs, "dom0"),
		[{"province_id": "cel", "before": 2.0, "after": 2.0 * CultureManager.FEAST_FACTOR}])

func test_owner_change_ends_the_feast() -> void:
	var gs := _state()
	culture.start_feast(gs, SLAVS, "dom0")
	_p(gs, "dom0").change_owner(EAST)
	assert_eq(_p(gs, "dom0").festival_until, 0)
	assert_null(culture.festival_province(gs, SLAVS))

# Pięć rozliczeń z potrojoną kulturą, u gracza i u NPC.
func test_feast_lasts_exactly_its_turns_for_the_player_and_an_npc() -> void:
	for player_id: String in [SLAVS, EAST]:
		var gs := _state(CultureManager.REFERENCE_PROVINCES, player_id)
		gs.current_turn = TurnManager.NPC_GRACE_TURNS + 1	# po ochronie początku gry
		var ai := CalmAI.new()
		gs.get_religion(SLAVS).prestige = CultureManager.FEAST_COST + CultureManager.NPC_FEAST_RESERVE
		if player_id == SLAVS:
			assert_true(culture.start_feast(gs, SLAVS, "dom0"))
		else:
			ai.feasts = true
		var target := _p(gs, "cel")
		var steps: Array[float] = []
		for turn in CultureManager.FEAST_TURNS + 2:
			var before := target.get_pressure(SLAVS)
			_turn(gs, ai)
			ai.feasts = false
			steps.append(target.get_pressure(SLAVS) - before)
		var expected: Array[float] = []
		for turn in CultureManager.FEAST_TURNS + 2:
			expected.append(2.0 * (CultureManager.FEAST_FACTOR if turn < CultureManager.FEAST_TURNS else 1.0))
		assert_eq(steps, expected, player_id)

# === NPC ===

func test_npc_keeps_a_reserve_and_the_player_is_not_played_for() -> void:
	var gs := _state(CultureManager.REFERENCE_PROVINCES, EAST)
	gs.current_turn = TurnManager.NPC_GRACE_TURNS + 1	# po ochronie początku gry
	var slavs: Religion = gs.get_religion(SLAVS)
	var ai := AIManager.new()
	slavs.prestige = CultureManager.FEAST_COST + CultureManager.NPC_FEAST_RESERVE - 1
	assert_eq(ai.choose_feast_province(gs, slavs), "")
	slavs.prestige += 1
	assert_eq(ai.choose_feast_province(gs, slavs), "dom0")
	var own := _state()
	var always := CalmAI.new()
	always.feasts = true
	_turn(own, always)
	assert_null(culture.festival_province(own, SLAVS))

func test_npc_picks_the_best_province_and_skips_last_provinces() -> void:
	var gs := _state(CultureManager.REFERENCE_PROVINCES, EAST)
	gs.current_turn = TurnManager.NPC_GRACE_TURNS + 1	# po ochronie początku gry
	var graph: ProvinceGraph = gs.province_graph
	graph.add_edge("zaplecze", "dom1")
	_p(gs, "dom1").temple = true
	var ai := AIManager.new()
	var slavs: Religion = gs.get_religion(SLAVS)
	assert_eq(ai.choose_feast_province(gs, slavs), "dom1")
	_p(gs, "zaplecze").owner = WEST
	_p(gs, "cel").owner = WEST
	assert_eq(ai.choose_feast_province(gs, slavs), "dom1")
	_p(gs, "zaplecze").owner = EAST	# obie obce prowincje są ostatnimi
	assert_eq(ai.choose_feast_province(gs, slavs), "")

func test_npc_feasts_with_its_chance() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var reference := RandomNumberGenerator.new()
	reference.seed = 1
	var ai := AIManager.new(rng)
	for i in 50:
		assert_eq(ai.should_feast(), reference.randf() < CultureManager.NPC_FEAST_CHANCE)

# === Kultura bez wiernych ===

func test_culture_without_believers_stands_and_falls() -> void:
	var gs := _state()
	var target := _p(gs, "cel")
	_p(gs, "dom0").base_population = 100
	_p(gs, "dom0").population = 0
	assert_eq(culture.stop_reason(gs, SLAVS, target), "no_believers")
	assert_eq(_gain(gs), 0.0)
	target.pressure[SLAVS] = CAP + 10.0
	_turn(gs)
	assert_eq(target.get_pressure(SLAVS), CAP + 10.0 - PreacherManager.PRESSURE_DECAY)
	# Wystarczy jeden sąsiad z wiernymi.
	gs.province_graph.add_edge("cel", "dom1")
	assert_eq(culture.stop_reason(gs, SLAVS, target), "")
	assert_gt(_gain(gs), 0.0)

# === Kultura i kaznodzieje w jednej prowincji ===

# Obok kultury Słowian kaznodzieje Zachodu z prowincji "zachod".
func _two_pushers() -> Node:
	return _state(CultureManager.REFERENCE_PROVINCES, SLAVS, "plains", SLAVS, WEST)

func test_culture_and_preachers_of_another_religion_add_up_and_decay_apart() -> void:
	var gs := _two_pushers()
	var target := _p(gs, "cel")
	var pm := PreacherManager.new()
	target.pressure[SLAVS] = CAP
	target.pressure[WEST] = CAP
	assert_true(pm.dispatch(gs, WEST, "cel"))
	var cultural := _gain(gs)
	var preached := pm.pressure_per_turn(gs, WEST, target)
	_turn(gs)
	assert_almost_eq(target.get_pressure(SLAVS), CAP + cultural, 0.001, "kultura")
	assert_almost_eq(target.get_pressure(WEST), CAP + preached, 0.001, "kaznodzieje, bierna stoi na 50")
	gs.preacher_missions.clear()
	_war(gs)
	_turn(gs)
	assert_almost_eq(target.get_pressure(SLAVS), maxf(CAP, CAP + cultural - PreacherManager.PRESSURE_DECAY), 0.001,
		"wojna zatrzymuje kulturę")
	assert_almost_eq(target.get_pressure(WEST), CAP + preached - PreacherManager.PRESSURE_DECAY, 0.001,
		"bez misji opada")

func test_conversion_is_credited_to_the_stronger_of_culture_and_preachers() -> void:
	for winner: String in [SLAVS, WEST]:
		var gs := _two_pushers()
		var target := _p(gs, "cel")
		for id: String in [SLAVS, WEST]:
			target.pressure[id] = PreacherManager.CONVERSION_PRESSURE + (10.0 if id == winner else 1.0)
			target.conversion_turns[id] = PreacherManager.CONVERSION_TURNS - 1
		PreacherManager.new().process(gs, CalmAI.new())
		var event: Dictionary = gs.turn_events[-1]
		assert_eq([event["kind"], event["from_id"], event["to_id"], event["third_id"]],
			["converted", EAST, winner, CultureManager.CONVERSION_TAG if winner == SLAVS else ""], winner)
		assert_eq(target.owner, winner)

# === Święto a zmiana właściciela w grze ===

func test_schism_ends_the_feast_in_the_provinces_that_leave() -> void:
	var gs := _state()
	for province: Province in gs.province_graph.provinces_with_owner(SLAVS):
		province.festival_until = gs.current_turn + CultureManager.FEAST_TURNS
	var slavs: Religion = gs.get_religion(SLAVS)
	var born := SchismManager.new().trigger_schism(slavs.dominant_faction(), slavs, gs)
	var left: Array = gs.province_graph.provinces_with_owner(born.id)
	assert_gt(left.size(), 0)
	for province: Province in left:
		assert_eq(province.festival_until, 0, province.id)
	assert_null(culture.festival_province(gs, born.id))

func test_annexation_ends_the_feast() -> void:
	var gs := _state()
	assert_true(culture.start_feast(gs, SLAVS, "dom0"))
	var war := _war(gs)
	war.contested_provinces = ["dom0"]
	var wm := WarManager.new()
	assert_true(wm.conclude_peace(war, wm.annexation_terms(war, gs), gs))
	assert_eq(_p(gs, "dom0").owner, EAST)
	assert_eq(_p(gs, "dom0").festival_until, 0)
	assert_null(culture.festival_province(gs, SLAVS))

# === Ochrona początku gry ===

func test_early_protection_keeps_npc_culture_at_50_on_the_players_land() -> void:
	var gs := _state(CultureManager.REFERENCE_PROVINCES, EAST)
	var target := _p(gs, "cel")
	gs.current_turn = TurnManager.NPC_GRACE_TURNS
	target.pressure[SLAVS] = CAP - 1.0
	assert_eq(culture.stop_reason(gs, SLAVS, target), "early")
	assert_almost_eq(culture.gain_per_turn(gs, SLAVS, target), 1.0, 0.001, "do 50 działa")
	target.pressure[SLAVS] = CAP
	assert_eq(culture.gain_per_turn(gs, SLAVS, target), 0.0)
	gs.current_turn = TurnManager.NPC_GRACE_TURNS + 1
	assert_eq(culture.stop_reason(gs, SLAVS, target), "")
	assert_gt(culture.gain_per_turn(gs, SLAVS, target), 0.0, "po ochronie rusza")

func test_early_protection_ends_for_a_provoked_religion_and_never_covers_npcs() -> void:
	var gs := _state(CultureManager.REFERENCE_PROVINCES, EAST)
	gs.current_turn = 1
	var target := _p(gs, "cel")
	gs.provoked_by_player[SLAVS] = true
	assert_eq(culture.stop_reason(gs, SLAVS, target), "", "gracz zaatakował pierwszy")
	gs.provoked_by_player.clear()
	gs.player_religion_id = WEST
	assert_eq(culture.stop_reason(gs, SLAVS, target), "", "ziemia NPC")
	gs.player_religion_id = SLAVS
	assert_eq(culture.stop_reason(gs, SLAVS, target), "", "kultura gracza")
