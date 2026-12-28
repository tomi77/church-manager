extends GutTest

const GameStateScript := preload("res://scripts/engine/GameState.gd")
const ISLAM := "islam"
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const ZORO := "zoroastrianism"
const COPTS := "coptic_christianity"
const ARABS := "arabian_paganism"
const SLAVS := "slavic_paganism"

var traits := TraitManager.new()

func _state(player_id: String = ISLAM) -> Node:
	var gs: Node = autofree(GameStateScript.new())
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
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
	assert_eq(gains, [TurnManager.HOLY_SITE_PRESTIGE_PER_TURN + 2, TurnManager.HOLY_SITE_PRESTIGE_PER_TURN])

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
