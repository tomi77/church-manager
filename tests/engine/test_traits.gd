extends GutTest

const GameStateScript := preload("res://scripts/engine/GameState.gd")
const ISLAM := "islam"
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const ZORO := "zoroastrianism"
const COPTS := "coptic_christianity"
const ARABS := "arabian_paganism"
const SLAVS := "slavic_paganism"
const OldStart := preload("res://tests/old_start.gd")

var traits := TraitManager.new()

func _state(player_id: String = ISLAM) -> Node:
	var gs: Node = autofree(GameStateScript.new())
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

func test_umma_pays_per_province_only_with_mecca() -> void:
	var gs := _state()
	var islam: Religion = gs.get_religion(ISLAM)
	assert_eq(traits.prestige_per_turn(gs, islam), 0, "Mekka należy do Religii Arabskich")
	_province(gs, "mekka").owner = ISLAM
	assert_eq(traits.prestige_per_turn(gs, islam), 2 * TraitManager.UMMA_PRESTIGE_PER_PROVINCE)
	assert_eq(traits.prestige_per_turn(gs, gs.get_religion(ARABS)), 0)

func test_umma_prestige_is_added_every_turn() -> void:
	var gains: Array[int] = []
	for with_trait: bool in [true, false]:
		var gs := _state()
		_province(gs, "mekka").owner = ISLAM
		var islam: Religion = gs.get_religion(ISLAM)
		if not with_trait:
			islam.trait_id = ""
		islam.prestige = 100
		TurnManager.new()._apply_province_prestige(gs)
		gains.append(islam.prestige - 100)
	assert_eq(gains, [TurnManager.HOLY_SITE_PRESTIGE_PER_TURN + 2 * TraitManager.UMMA_PRESTIGE_PER_PROVINCE, TurnManager.HOLY_SITE_PRESTIGE_PER_TURN])

func test_west_gets_more_prestige_for_a_new_vassal() -> void:
	for row: Array in [[WEST, 25], [EAST, 20]]:
		var gs := _state(COPTS)	# gracz jest klientem, więc zgoda NPC dotyczy tylko patrona
		var dm := DiplomacyManager.new()
		var rel := dm.get_or_create_relation(gs, COPTS, row[0])
		rel.theological_trust = 90.0
		rel.military_tension = 0.0
		var patron: Religion = gs.get_religion(row[0])
		patron.prestige = 100
		assert_true(dm.recognize_suzerainty(gs, COPTS, row[0]), row[0])
		assert_eq(patron.prestige, 100 + row[1], row[0])

func test_arabs_can_run_one_more_preacher_mission() -> void:
	var pm := PreacherManager.new()
	var as_player := _state(ARABS)
	assert_eq(pm.mission_limit(as_player, ARABS), PreacherManager.MAX_PLAYER_MISSIONS + 1)
	assert_eq(pm.mission_limit(as_player, ISLAM), PreacherManager.MAX_NPC_MISSIONS)
	assert_eq(pm.mission_limit(_state(ISLAM), ARABS), PreacherManager.MAX_NPC_MISSIONS + 1)

func test_arabian_npc_sends_a_second_mission() -> void:
	var gs := _state(WEST)
	OldStart.apply(gs)
	var pm := PreacherManager.new()
	gs.get_religion(ARABS).prestige = 200
	assert_true(pm.dispatch(gs, ARABS, "lewant"))
	assert_true(pm.dispatch(gs, ARABS, "jerozolima"))
	assert_eq(pm.block_reason(gs, ARABS, "abisynia"), "limit")

func test_schism_religion_has_no_trait() -> void:
	var gs := _state()
	var east: Religion = gs.get_religion(EAST)
	var born := SchismManager.new().trigger_schism(east.dominant_faction(), east, gs)
	assert_eq(born.trait_id, "")

func test_eastern_factions_get_angry_slower_but_calm_down_as_usual() -> void:
	var gs := _state()
	for row: Array in [[EAST, 1.0 - TraitManager.CAESAROPAPISM_TENSION_CUT], [WEST, 1.0]]:
		var religion: Religion = gs.get_religion(row[0])
		var faction := religion.dominant_faction()
		var pref: Dictionary = faction.axis_preferences[0]
		faction.tension = 40.0
		religion.shift_axis(pref["axis"], -10.0 * pref["direction"])
		assert_almost_eq(TurnManager.next_tension(religion, faction) - 40.0,
			10.0 * TurnManager.TENSION_PER_OPPOSED_POINT * row[1], 0.001, row[0])
		religion.axes = religion.baseline_axes.duplicate()
		assert_eq(TurnManager.next_tension(religion, faction), 40.0 - TurnManager.TENSION_DECAY, row[0])

func test_doctrine_forecast_matches_the_slower_growth() -> void:
	var gs := _state(EAST)
	var east: Religion = gs.get_religion(EAST)
	var pref: Dictionary = east.dominant_faction().axis_preferences[0]
	var delta: float = -10.0 * pref["direction"]
	var preview := DoctrineManager.new().preview_shift(east, pref["axis"], delta)
	east.shift_axis(pref["axis"], delta)
	for row: Dictionary in preview:
		var faction: Faction = row["faction"]
		assert_almost_eq(row["per_turn"], TurnManager.next_tension(east, faction) - faction.tension, 0.001, faction.id)

func test_small_zoroastrianism_presses_its_neighbours_twice_as_hard() -> void:
	# Mezopotamia graniczy z Persją i Persepolis: 2 punkty z każdej strony.
	for row: Array in [[[], 8.0], [["kijow", "gardariki"], 8.0], [["kijow", "gardariki", "nowogrod"], 4.0]]:
		var gs := _state()
		OldStart.apply(gs)
		for id: String in row[0]:
			_province(gs, id).owner = ZORO
		# Persja i Persepolis plus dodane.
		assert_eq(gs.province_graph.provinces_with_owner(ZORO).size(), 2 + row[0].size())
		var target := _province(gs, "mezopotamia")
		target.pressure.clear()
		TurnManager.new()._apply_passive_pressure(gs)
		assert_eq(target.get_pressure(ZORO), row[1], "dodatkowe prowincje: %d" % row[0].size())

func test_coptic_provinces_resist_foreign_pressure() -> void:
	var gs := _state()
	var abyssinia := _province(gs, "abisynia")
	abyssinia.terrain = "plains"
	abyssinia.pressure.clear()
	TurnManager.new()._apply_passive_pressure(gs)
	var kept := 1.0 - TraitManager.DESERT_PRESSURE_CUT
	assert_eq(abyssinia.get_pressure(ARABS), 2.0 * kept)	# na równinie 2 punkty od sąsiada
	var pm := PreacherManager.new()
	assert_eq(pm.pressure_per_turn(gs, ARABS, abyssinia), PreacherManager.PRESSURE_PER_TURN * kept)
	assert_eq(pm.pressure_per_turn(gs, ARABS, _province(gs, "jemen")), PreacherManager.PRESSURE_PER_TURN)
	gs.get_religion(ARABS).prestige = 100
	assert_true(pm.dispatch(gs, ARABS, "abisynia"))
	abyssinia.pressure[ARABS] = 50.0
	pm.process(gs, AIManager.new())
	assert_eq(abyssinia.get_pressure(ARABS), 56.0)

func test_one_mission_does_not_convert_a_coptic_province() -> void:
	for row: Array in [["", true], [TraitManager.DESERT_MEMORY, false]]:
		var gs := _state(COPTS)	# gracz się nie broni
		gs.get_religion(COPTS).trait_id = row[0]
		gs.get_religion(ARABS).prestige = 100
		var target := _province(gs, "abisynia")
		target.pressure[ARABS] = Province.PASSIVE_PRESSURE_CAP
		var pm := PreacherManager.new()
		assert_true(pm.dispatch(gs, ARABS, "abisynia"))
		for i in 12:
			pm.process(gs, AIManager.new())
		assert_eq(target.owner == ARABS, row[1], "cecha: %s" % row[0])

func _war(attacker_id: String, defender_id: String) -> War:
	var war := War.new()
	war.attacker_id = attacker_id
	war.defender_id = defender_id
	war.casus_belli = WarManager.BORDER_DISPUTE_CB
	war.state = "BATTLING"
	return war

# Szansa z cechą i bez niej przy tej samej wojnie.
func _chances(gs: Node, war: War, striker_id: String, province_id: String, trait_owner: String) -> Array[float]:
	var wm := WarManager.new()
	var with_trait := wm.win_chance(war, striker_id, province_id, gs)
	gs.get_religion(trait_owner).trait_id = ""
	return [with_trait, wm.win_chance(war, striker_id, province_id, gs)]

# Szansa po przemnożeniu siły uderzającego przez factor.
func _scaled(chance: float, factor: float) -> float:
	return chance * factor / (chance * factor + 1.0 - chance)

func test_persepolis_strengthens_zoroastrian_army_in_attack_and_defence() -> void:
	var gs := _state()
	var chances := _chances(gs, _war(ZORO, ISLAM), ZORO, "mezopotamia", ZORO)
	assert_almost_eq(chances[0], _scaled(chances[1], 1.0 + TraitManager.PERSEPOLIS_ARMY_BONUS), 0.0001, "atak")
	gs = _state()
	chances = _chances(gs, _war(ISLAM, ZORO), ISLAM, "persja", ZORO)
	assert_almost_eq(chances[0], _scaled(chances[1], 1.0 / (1.0 + TraitManager.PERSEPOLIS_ARMY_BONUS)), 0.0001, "obrona")
	gs = _state()
	_province(gs, "persepolis").owner = ISLAM
	chances = _chances(gs, _war(ZORO, ISLAM), ZORO, "mezopotamia", ZORO)
	assert_eq(chances[0], chances[1], "bez Persepolis")

func test_strikes_on_slavic_land_are_weaker() -> void:
	var gs := _state()
	var chances := _chances(gs, _war(EAST, SLAVS), EAST, "panonia", SLAVS)
	assert_almost_eq(chances[0], _scaled(chances[1], 1.0 - TraitManager.BLOOD_STRIKE_CUT), 0.0001)

func test_slavs_get_nothing_when_they_strike() -> void:
	var gs := _state()
	var chances := _chances(gs, _war(SLAVS, EAST), SLAVS, "tracja", SLAVS)
	assert_eq(chances[0], chances[1], "atak na cudzą ziemię")
	gs = _state()
	var war := _war(EAST, SLAVS)
	war.contested_provinces.append("panonia")
	chances = _chances(gs, war, SLAVS, "panonia", SLAVS)
	assert_eq(chances[0], chances[1], "odbicie własnej prowincji")

func test_slavic_land_weakens_the_helpers_of_the_striker_too() -> void:
	var gs := _state()
	var war := _war(EAST, SLAVS)
	war.coalition_supporters[COPTS] = EAST
	var alone := WarManager.new().win_chance(_war(EAST, SLAVS), EAST, "panonia", gs)
	var chances := _chances(gs, war, EAST, "panonia", SLAVS)
	assert_gt(chances[0], alone, "Koptowie pomagają")
	assert_almost_eq(chances[0], _scaled(chances[1], 1.0 - TraitManager.BLOOD_STRIKE_CUT), 0.0001)

func test_persepolis_strengthens_zoroastrian_help_in_a_foreign_war() -> void:
	var gs := _state()
	var war := _war(ISLAM, EAST)
	war.ally_supporters.append(ZORO)
	var sm := SupportManager.new()
	var target := _province(gs, "lewant")
	var with_trait := sm.support_strength(war, EAST, target, 1000000.0, gs)	# wysoko nad limitem MAX_SUPPORT
	gs.get_religion(ZORO).trait_id = ""
	assert_almost_eq(with_trait, (1.0 + TraitManager.PERSEPOLIS_ARMY_BONUS) * sm.support_strength(war, EAST, target, 1000000.0, gs), 0.001)
