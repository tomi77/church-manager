extends GutTest

# Spec 23 etap 5a: kaznodzieje, nawrócenie i obrona.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const OldStart := preload("res://tests/old_start.gd")

var pm: PreacherManager

func before_each() -> void:
	pm = PreacherManager.new()

func _state(player_id: String) -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	# Środek wszystkich osi, żeby krańce doktryny (etap 9b) nie mieszały się do badanych reguł.
	for religion: Religion in gs.all_religions():
		religion.baseline_axes = {"A": 50.0, "B": 50.0, "C": 50.0, "D": 50.0}
		religion.axes = religion.baseline_axes.duplicate()
	return gs

func _province(gs: Node, id: String) -> Province:
	return gs.province_graph.get_province(id)

func _tension(gs: Node, a: String, b: String) -> float:
	return DiplomacyManager.new().get_or_create_relation(gs, a, b).military_tension

# NPC się nie bronią, więc testy widzą samą presję.
class PassiveOwnersAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	func choose_province_reaction(_religion: Religion, _pressure: float) -> String:
		return ""

func _advance(gs: Node) -> void:
	pm.process(gs, PassiveOwnersAI.new())

# === Wysyłanie ===

func test_dispatch_costs_prestige_and_raises_tension() -> void:
	var gs := _state(WEST)
	var player: Religion = gs.get_player_religion()
	player.prestige = 50
	assert_true(pm.dispatch(gs, WEST, "karthago"))
	assert_eq(player.prestige, 30)
	assert_eq(_tension(gs, WEST, EAST), 10.0)
	var mission := pm.mission_of(gs, WEST, "karthago")
	assert_eq(mission.turns_remaining, 6)
	assert_eq(gs.provoked_by_player, {EAST: true}, "właściciel może odpowiedzieć przed turą 21")
	assert_false(pm.dispatch(gs, WEST, "karthago"), "druga misja w tej samej prowincji")
	assert_eq(player.prestige, 30, "odmowa nic nie kosztuje")

func test_gate_names_every_reason() -> void:
	var gs := _state(WEST)
	OldStart.apply(gs)
	var player: Religion = gs.get_player_religion()
	assert_eq(pm.block_reason(gs, WEST, "karthago"), "", "zaufanie 0 nie przeszkadza")
	assert_eq(pm.block_reason(gs, WEST, "atlantis"), "invalid")
	assert_eq(pm.block_reason(gs, WEST, "rzym"), "own")
	assert_eq(pm.block_reason(gs, WEST, "tracja"), "not_adjacent")
	player.prestige = 19
	assert_eq(pm.block_reason(gs, WEST, "karthago"), "prestige")
	var rel := DiplomacyManager.new().get_or_create_relation(gs, WEST, EAST)
	rel.alliance_active = true
	assert_eq(pm.block_reason(gs, WEST, "karthago"), "alliance")
	rel.alliance_active = false
	var war := War.new()
	war.attacker_id = EAST
	war.defender_id = WEST
	gs.active_wars.append(war)
	assert_eq(pm.block_reason(gs, WEST, "karthago"), "at_war")
	player.defeated_at_turn = 3
	assert_eq(pm.block_reason(gs, WEST, "karthago"), "game_over")
	# Islam ma jedną prowincję.
	assert_eq(pm.block_reason(gs, EAST, "mezopotamia"), "last_province")

func test_player_has_two_missions_and_an_npc_one() -> void:
	var gs := _state(EAST)
	OldStart.apply(gs)
	gs.get_player_religion().prestige = 200
	assert_true(pm.dispatch(gs, EAST, "egipt"))
	assert_true(pm.dispatch(gs, EAST, "aleksandria"))
	assert_eq(pm.block_reason(gs, EAST, "arabia_polnocna"), "limit")
	gs.get_religion("coptic_christianity").prestige = 200
	assert_true(pm.dispatch(gs, "coptic_christianity", "libia"))
	assert_eq(pm.block_reason(gs, "coptic_christianity", "jemen"), "limit")
	assert_eq(gs.provoked_by_player, {"coptic_christianity": true}, "wysłanie przez NPC nie prowokuje")
	# Dwie misje kończą się w tej samej turze i obie dają presję przez wszystkie tury.
	# Niska presja startowa: bez limitu 100 i bez nawrócenia.
	_province(gs, "egipt").pressure[EAST] = 0.0
	_province(gs, "aleksandria").pressure[EAST] = 0.0
	for turn in PreacherManager.MISSION_TURNS:
		_advance(gs)
	for id: String in ["egipt", "aleksandria"]:
		assert_eq(_province(gs, id).get_pressure(EAST),
			PreacherManager.MISSION_TURNS * pm.pressure_per_turn(gs, EAST, _province(gs, id)), id)
	assert_eq(gs.preacher_missions.size(), 0)

# === Presja ===

func test_mission_adds_8_for_6_turns_also_above_the_passive_cap() -> void:
	var gs := _state(WEST)
	assert_true(pm.dispatch(gs, WEST, "karthago"))
	var karthago := _province(gs, "karthago")
	# Wojna wypowiedziana po wysłaniu nie przerywa misji (bramka działa tylko przy wysyłaniu).
	var war := War.new()
	war.attacker_id = EAST
	war.defender_id = WEST
	gs.active_wars.append(war)
	for turn in range(1, 7):
		_advance(gs)
		assert_eq(karthago.get_pressure(WEST), 20.0 + 8.0 * turn)
	assert_eq(gs.preacher_missions.size(), 0)
	_advance(gs)
	assert_eq(karthago.get_pressure(WEST), 66.0, "bez misji spada o 2")

func test_pressure_without_a_mission_falls_to_50_and_stays() -> void:
	var gs := _state(WEST)
	var karthago := _province(gs, "karthago")
	karthago.pressure[WEST] = 53.0
	for expected: float in [51.0, 50.0, 50.0]:
		_advance(gs)
		assert_eq(karthago.get_pressure(WEST), expected)
	assert_eq(karthago.get_pressure(EAST), 55.0, "presja właściciela nie spada")

func test_mission_ends_when_the_sender_owns_the_province_or_is_defeated() -> void:
	var gs := _state(WEST)
	assert_true(pm.dispatch(gs, WEST, "karthago"))
	_province(gs, "karthago").change_owner(WEST)
	_advance(gs)
	assert_eq(gs.preacher_missions.size(), 0)
	var other := _state(WEST)
	assert_true(pm.dispatch(other, WEST, "karthago"))
	other.get_player_religion().defeated_at_turn = 1
	_advance(other)
	assert_eq(other.preacher_missions.size(), 0)
	assert_eq(_province(other, "karthago").get_pressure(WEST), 20.0)

# === Nawrócenie ===

# O jedną turę od nawrócenia. Bez misji presja spada do 98, czyli nadal powyżej progu.
func _ripen(gs: Node, province_id: String, source_id: String) -> void:
	_province(gs, province_id).pressure[source_id] = 100.0
	_province(gs, province_id).conversion_turns[source_id] = PreacherManager.CONVERSION_TURNS - 1

func test_three_consecutive_turns_above_85_convert_the_province() -> void:
	var gs := _state(WEST)
	assert_true(pm.dispatch(gs, WEST, "karthago"))
	var karthago := _province(gs, "karthago")
	karthago.pressure[WEST] = 77.0
	_advance(gs)
	assert_eq(karthago.get_pressure(WEST), 85.0)
	assert_true(karthago.conversion_turns.is_empty(), "równo 85 się nie liczy")
	_advance(gs)
	assert_eq(karthago.conversion_turns[WEST], 1)
	karthago.pressure[WEST] = 70.0
	_advance(gs)
	assert_true(karthago.conversion_turns.is_empty(), "przerwa zeruje licznik")
	karthago.pressure[WEST] = 80.0
	# Pełna misja: ma ją zakończyć nawrócenie, a nie upływ czasu.
	pm.mission_of(gs, WEST, "karthago").turns_remaining = PreacherManager.MISSION_TURNS
	for turns_left: int in [2, 1]:
		_advance(gs)
		assert_eq(karthago.owner, EAST)
		assert_eq(pm.turns_to_conversion(karthago, WEST), turns_left)
	assert_eq(gs.preacher_missions.size(), 1)
	_advance(gs)
	assert_eq(karthago.owner, WEST)
	assert_eq(gs.preacher_missions.size(), 0)

func test_last_province_is_never_converted() -> void:
	var gs := _state(EAST)
	OldStart.apply(gs)
	_ripen(gs, "mezopotamia", EAST)
	# Licznik mógł dojrzeć, zanim prowincja stała się ostatnią.
	_province(gs, "mezopotamia").conversion_turns[EAST] = PreacherManager.CONVERSION_TURNS
	_advance(gs)
	assert_eq(_province(gs, "mezopotamia").owner, "islam")

func test_counter_does_not_grow_while_the_province_is_the_last_one() -> void:
	var gs := _state(EAST)
	OldStart.apply(gs)
	var mezopotamia := _province(gs, "mezopotamia")
	mezopotamia.pressure[EAST] = 100.0
	mezopotamia.ignored_threats[EAST] = true
	for turn in PreacherManager.CONVERSION_TURNS + 1:
		_advance(gs)
	assert_eq(mezopotamia.conversion_turns.get(EAST, 0), 0)
	assert_true(mezopotamia.ignored_threats.is_empty(), "próg 85 kasuje zignorowanie także tutaj")
	# Po zdobyciu drugiej prowincji odliczanie rusza od początku.
	_province(gs, "mekka").change_owner("islam")
	for turn in PreacherManager.CONVERSION_TURNS - 1:
		_advance(gs)
		assert_eq(mezopotamia.owner, "islam")
	_advance(gs)
	assert_eq(mezopotamia.owner, EAST)

func test_defeated_and_absent_religions_do_not_convert() -> void:
	var gs := _state("islam")
	_ripen(gs, "karthago", WEST)
	gs.get_religion(WEST).defeated_at_turn = 1
	_ripen(gs, "jerozolima", "judaism")
	_advance(gs)
	assert_eq(_province(gs, "karthago").owner, EAST)
	assert_eq(_province(gs, "jerozolima").owner, EAST)
	# Dojrzały licznik słabszej religii nie wystarcza, gdy silniejsza dopiero przekroczyła 85.
	var rivals := _state("islam")
	var contested := _province(rivals, "karthago")
	_ripen(rivals, "karthago", WEST)
	contested.pressure[WEST] = 90.0
	contested.pressure["coptic_christianity"] = 100.0
	_advance(rivals)
	assert_eq(contested.owner, EAST)
	assert_eq(contested.conversion_turns[WEST], PreacherManager.CONVERSION_TURNS)
	assert_eq(contested.conversion_turns["coptic_christianity"], 1)

# Nawrócona prowincja liczy się do własnego zwycięstwa jak zdobyta (spec 23, etap 9b-2).
func test_converted_province_counts_toward_the_own_victory() -> void:
	# [religia, prowincja nawracana, brakujące poza nią, licznik]
	for row: Array in [["slavic_paganism", "tracja", ["anatolia", "lewant", "armenia"], "slavic_sacred_groves_turns"],
			["coptic_christianity", "libia", ["karthago"], "coptic_citadel_turns"]]:
		var gs := _state(row[0])
		gs.get_player_religion().axes.merge({"A": VictoryManager.SLAVIC_AXIS_A_MAX,
			"B": VictoryManager.SLAVIC_AXIS_B_MAX} if row[0] == "slavic_paganism"
			else {"D": VictoryManager.COPTIC_AXIS_D_REQUIRED}, true)
		for id: String in row[2]:
			_province(gs, id).owner = row[0]
		VictoryManager.new().update_counters(gs)
		assert_eq(gs.victory_progress[row[0]][row[3]], 0, row[0] + ": przed nawróceniem")
		_ripen(gs, row[1], row[0])
		_advance(gs)
		VictoryManager.new().update_counters(gs)
		assert_eq(gs.victory_progress[row[0]][row[3]], 1, row[0])

func test_converted_province_leaves_the_occupation() -> void:
	var gs := _state("islam")
	var war := War.new()
	war.attacker_id = "slavic_paganism"
	war.defender_id = EAST
	war.contested_provinces = ["karthago"]
	gs.active_wars.append(war)
	_ripen(gs, "karthago", WEST)
	_advance(gs)
	assert_true(WarManager.new().occupied_provinces(war, gs).is_empty())

class NoScholarAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false

# Zoroastryzm ma dwie prowincje; nawrócenie przed schizmami zostawiłoby jedną i odwołało rozłam.
func test_schism_forecast_holds_in_a_turn_with_a_conversion_due() -> void:
	var gs := _state("zoroastrianism")
	var player: Religion = gs.get_player_religion()
	player.factions[0].influence = 0.5
	player.factions[0].tension = 95.0
	player.factions[0].turns_in_phase3 = 1
	_ripen(gs, "persja", "islam")
	assert_true(SchismManager.new().will_split_next_turn(gs, player, player.factions[0]))
	var tm := TurnManager.new()
	tm.set_ai_override(NoScholarAI.new())
	tm.process_turn(gs)
	assert_true(gs.all_religions().any(
		func(r: Religion) -> bool: return r.parent_religion_id == "zoroastrianism"))

# === Obrona ===

# Gracz: chrześcijaństwo wschodnie, zachód wywiera presję na Kartaginę i ma tam misję.
func _under_pressure(pressure: float) -> Node:
	var gs := _state(EAST)
	assert_true(pm.dispatch(gs, WEST, "karthago"))
	_province(gs, "karthago").pressure[WEST] = pressure
	gs.get_player_religion().prestige = 100
	return gs

func test_suppress_lowers_pressure_and_ends_the_mission() -> void:
	var gs := _under_pressure(80.0)
	assert_true(pm.react(gs, "karthago", "suppress"))
	assert_eq(gs.get_player_religion().prestige, 85)
	assert_eq(_province(gs, "karthago").get_pressure(WEST), 55.0)
	assert_eq(gs.preacher_missions.size(), 0)
	assert_eq(_tension(gs, EAST, WEST), 20.0, "10 za wysłanie i 10 za stłumienie")

func test_dialog_lowers_pressure_and_shifts_axis_c() -> void:
	var gs := _under_pressure(80.0)
	var player: Religion = gs.get_player_religion()
	var before := player.get_axis("C")
	assert_true(pm.react(gs, "karthago", "dialog"))
	assert_eq(player.prestige, 95)
	assert_eq(_province(gs, "karthago").get_pressure(WEST), 70.0)
	assert_eq(player.get_axis("C"), before + 2.0)
	assert_eq(gs.preacher_missions.size(), 1, "dialog nie przerywa misji")
	assert_eq(_tension(gs, EAST, WEST), 10.0)

func test_reaction_limits() -> void:
	var gs := _under_pressure(90.0)
	var player: Religion = gs.get_player_religion()
	player.prestige = 14
	assert_eq(pm.react_block_reason(gs, "karthago", "suppress"), "prestige")
	assert_true(pm.react(gs, "karthago", "dialog"))
	assert_eq(pm.react_block_reason(gs, "karthago", "dialog"), "used")
	assert_false(pm.react(gs, "karthago", "dialog"))
	gs.current_turn += 1
	assert_eq(pm.react_block_reason(gs, "karthago", "dialog"), "")
	_province(gs, "karthago").pressure[WEST] = 50.0
	assert_eq(pm.react_block_reason(gs, "karthago", "dialog"), "no_threat")
	_province(gs, "karthago").pressure[WEST] = 60.0
	player.defeated_at_turn = 1
	assert_eq(pm.react_block_reason(gs, "karthago", "dialog"), "game_over")

func test_ignore_closes_the_warning_until_85() -> void:
	var gs := _under_pressure(60.0)
	var karthago := _province(gs, "karthago")
	assert_eq(pm.warnings(gs, gs.get_player_religion()), [karthago] as Array[Province])
	assert_true(pm.react(gs, "karthago", "ignore"))
	assert_eq(gs.get_player_religion().prestige, 100)
	assert_true(pm.warnings(gs, gs.get_player_religion()).is_empty())
	assert_eq(pm.react_block_reason(gs, "karthago", "ignore"), "cannot_ignore")
	assert_eq(pm.react_block_reason(gs, "karthago", "suppress"), "", "ignorowanie nie zużywa reakcji")
	karthago.pressure[WEST] = 85.0
	assert_false(pm.needs_attention(gs, karthago))
	karthago.pressure[WEST] = 86.0
	assert_true(pm.needs_attention(gs, karthago))
	assert_eq(pm.react_block_reason(gs, "karthago", "ignore"), "cannot_ignore")
	# Zagrożenie minęło, więc następne ostrzega od nowa.
	gs.preacher_missions.clear()
	karthago.pressure[WEST] = 51.0
	_advance(gs)
	karthago.pressure[WEST] = 60.0
	assert_true(pm.needs_attention(gs, karthago))

func test_a_reaction_quiets_the_warning_until_the_next_turn() -> void:
	for row: Array in [["suppress", 80.0, false], ["dialog", 80.0, false], ["dialog", 99.0, true]]:
		var gs := _state("coptic_christianity")
		var karthago: Province = gs.province_graph.get_province("karthago")
		karthago.owner = "coptic_christianity"
		karthago.pressure = {"western_christianity": row[1]}
		gs.get_player_religion().prestige = 100
		assert_true(pm.needs_attention(gs, karthago))
		assert_true(pm.react(gs, "karthago", row[0]))
		assert_eq(pm.needs_attention(gs, karthago), row[2], "powyżej progu nawrócenia ostrzega zawsze")
		assert_eq(pm.react_block_reason(gs, "karthago", "ignore"), "cannot_ignore")
		gs.current_turn += 1
		assert_true(pm.needs_attention(gs, karthago), "presja nadal powyżej 50")

func test_dialog_below_50_reopens_an_ignored_warning() -> void:
	var gs := _under_pressure(55.0)
	var karthago := _province(gs, "karthago")
	assert_true(pm.react(gs, "karthago", "ignore"))
	assert_true(pm.react(gs, "karthago", "dialog"))
	# Misja w tym samym rozliczeniu podnosi presję z powrotem powyżej 50.
	_advance(gs)
	assert_eq(karthago.get_pressure(WEST), 53.0)
	gs.current_turn += 1
	assert_true(pm.needs_attention(gs, karthago))

func test_pressure_above_85_ends_ignoring_for_good() -> void:
	var gs := _under_pressure(60.0)
	var karthago := _province(gs, "karthago")
	assert_true(pm.react(gs, "karthago", "ignore"))
	karthago.pressure[WEST] = 80.0
	_advance(gs)
	assert_eq(karthago.get_pressure(WEST), 88.0)
	assert_true(pm.react(gs, "karthago", "dialog"))
	assert_eq(karthago.get_pressure(WEST), 78.0)
	gs.current_turn += 1	# po reakcji cisza trwa tylko do końca tury
	assert_true(pm.needs_attention(gs, karthago))

func test_suppress_touches_only_the_strongest_threat() -> void:
	var gs := _under_pressure(80.0)
	var karthago := _province(gs, "karthago")
	karthago.pressure["coptic_christianity"] = 70.0
	var weaker := PreacherMission.new()
	weaker.source_id = "coptic_christianity"
	weaker.province_id = "karthago"
	weaker.turns_remaining = PreacherManager.MISSION_TURNS
	gs.preacher_missions.append(weaker)
	assert_true(pm.react(gs, "karthago", "suppress"))
	assert_eq(karthago.get_pressure(WEST), 55.0)
	assert_eq(karthago.get_pressure("coptic_christianity"), 70.0)
	assert_eq(gs.preacher_missions, [weaker] as Array[PreacherMission])

func test_threat_is_the_strongest_religion_in_play() -> void:
	var gs := _state(EAST)
	var lewant := _province(gs, "lewant")
	lewant.pressure["judaism"] = 95.0
	lewant.pressure["islam"] = 60.0
	lewant.pressure["arabian_paganism"] = 70.0
	assert_eq(pm.top_threat(gs, lewant), "arabian_paganism")
	lewant.pressure["islam"] = 70.0
	assert_eq(pm.top_threat(gs, lewant), "arabian_paganism", "remis: mniejsze ID")
	gs.get_religion("arabian_paganism").defeated_at_turn = 1
	assert_eq(pm.top_threat(gs, lewant), "islam")

# === NPC ===

# Reaguje zawsze, więc test widzi samą regułę wyboru, bez losowania.
class AlertAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	func should_react() -> bool:
		return true

func test_npc_defends_from_70() -> void:
	# Presja po spadku o 2, prestiż przed → presja i prestiż po.
	for row: Array in [[71.0, 100, 69.0, 100], [72.0, 100, 45.0, 85], [80.0, 15, 53.0, 0], [80.0, 14, 68.0, 9], [80.0, 4, 78.0, 4]]:
		var gs := _state("islam")
		_province(gs, "karthago").pressure[WEST] = row[0]
		gs.get_religion(EAST).prestige = row[1]
		pm.process(gs, AlertAI.new())
		assert_eq(_province(gs, "karthago").get_pressure(WEST), row[2], str(row))
		assert_eq(gs.get_religion(EAST).prestige, row[3], str(row))

func test_npc_reacts_with_a_25_percent_chance() -> void:
	var east: Religion = _state("islam").get_religion(EAST)
	east.prestige = 100
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var reference := RandomNumberGenerator.new()
	reference.seed = 1
	var ai := AIManager.new(rng)
	var reactions := 0
	for i in 100:
		var expected := "suppress" if reference.randf() < 0.25 else ""
		assert_eq(ai.choose_province_reaction(east, 80.0), expected)
		reactions += int(expected != "")
	assert_between(reactions, 1, 99, "próba obejmuje oba wyniki")

class EagerPreacherAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	func should_strike_disaster() -> bool:
		return false
	func should_preach(_religion: Religion) -> bool:
		return true

func test_npcs_send_preachers_only_after_the_grace_turns() -> void:
	var gs := _state("islam")
	OldStart.apply(gs)
	var tm := TurnManager.new()
	tm.set_ai_override(EagerPreacherAI.new())
	gs.current_turn = TurnManager.NPC_GRACE_TURNS
	tm._npc_dispatch_preachers(gs)
	assert_eq(gs.preacher_missions.size(), 0)
	gs.current_turn += 1
	tm._npc_dispatch_preachers(gs)
	tm._npc_dispatch_preachers(gs)
	var sources: Array = gs.preacher_missions.map(func(m: PreacherMission) -> String: return m.source_id)
	sources.sort()
	assert_eq(sources, ["coptic_christianity", EAST, WEST, "zoroastrianism"],
		"po jednej misji na NPC, bez gracza i bez pogan (kultura)")

func test_npc_attacked_by_the_player_sends_early_but_only_to_the_player() -> void:
	var gs := _state(WEST)
	assert_true(pm.dispatch(gs, WEST, "karthago"))
	_province(gs, "egipt").pressure[EAST] = 90.0	# najlepszy cel, ale nie u gracza
	var tm := TurnManager.new()
	tm.set_ai_override(EagerPreacherAI.new())
	tm._npc_dispatch_preachers(gs)
	assert_eq(gs.current_turn, 1)
	assert_eq(gs.preacher_missions.size(), 2, "misja gracza i odpowiedź wschodu, nikt inny")
	assert_eq(gs.preacher_missions[1].source_id, EAST)
	assert_eq(_province(gs, gs.preacher_missions[1].province_id).owner, WEST)

func test_npc_aims_where_its_pressure_is_highest() -> void:
	var gs := _state("islam")
	var ai := AIManager.new()
	var east: Religion = gs.get_religion(EAST)
	assert_eq(ai.choose_preach_target(gs, east), "panonia")
	_province(gs, "egipt").pressure[EAST] = 30.0
	assert_eq(ai.choose_preach_target(gs, east), "egipt")
	east.prestige = AIManager.AI_PREACH_MIN_PRESTIGE - 1
	for i in 50:
		assert_false(ai.should_preach(east))

func test_npc_preaches_with_a_15_percent_chance() -> void:
	var east: Religion = _state("islam").get_religion(EAST)
	east.prestige = AIManager.AI_PREACH_MIN_PRESTIGE
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var reference := RandomNumberGenerator.new()
	reference.seed = 1
	var ai := AIManager.new(rng)
	var sent := 0
	for i in 100:
		var expected := reference.randf() < 0.15
		assert_eq(ai.should_preach(east), expected)
		sent += int(expected)
	assert_between(sent, 1, 99, "próba obejmuje oba wyniki")

class ZealousAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	func should_strike_disaster() -> bool:
		return false
	func should_preach(_religion: Religion) -> bool:
		return true
	func should_react() -> bool:
		return true

func test_turn_runs_npc_preaching_and_defence() -> void:
	var gs := _state("islam")
	gs.current_turn = TurnManager.NPC_GRACE_TURNS + 1
	_province(gs, "karthago").pressure[WEST] = 80.0
	gs.get_religion(EAST).prestige = 100
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var tm := TurnManager.new()
	tm.set_ai_override(ZealousAI.new(rng))
	tm.process_turn(gs)
	assert_false(gs.preacher_missions.is_empty(), "NPC wysłały kaznodziejów")
	assert_eq(_province(gs, "karthago").get_pressure(WEST),
		80.0 - PreacherManager.PRESSURE_DECAY - PreacherManager.SUPPRESS_PRESSURE)

func test_ai_does_not_defend_the_players_province() -> void:
	var gs := _under_pressure(80.0)
	pm.process(gs, AlertAI.new())
	assert_eq(gs.get_player_religion().prestige, 100)
	assert_eq(_province(gs, "karthago").get_pressure(WEST), 80.0 + PreacherManager.PRESSURE_PER_TURN)
