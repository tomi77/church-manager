extends GutTest

# Spec 23 etap 6a: zgoda NPC, koszt i kontakt, sobór, misjonarze.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const ISLAM := "islam"
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const COPTS := "coptic_christianity"
const ARABS := "arabian_paganism"
const ZORO := "zoroastrianism"
const SLAVS := "slavic_paganism"

var dm := DiplomacyManager.new()

# Osie wszędzie 50 i 1000 prestiżu; relacje ustawia test.
func _state(player_id: String = ISLAM) -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	for religion: Religion in gs.all_religions():
		religion.prestige = 1000
		religion.axes = {"A": 50.0, "B": 50.0, "C": 50.0, "D": 50.0}
	return gs

func _rel(gs: Node, a: String, b: String, trust: float, tension: float = 0.0) -> RelationState:
	var rel := dm.get_or_create_relation(gs, a, b)
	rel.theological_trust = trust
	rel.military_tension = tension
	return rel

func _prestige(gs: Node, id: String) -> int:
	return gs.get_religion(id).prestige

func _add_war(gs: Node, attacker_id: String, defender_id: String) -> War:
	var war := War.new()
	war.attacker_id = attacker_id
	war.defender_id = defender_id
	gs.active_wars.append(war)
	return war

# === Kontakt i koszt ===

func test_eleven_of_the_starting_pairs_have_contact() -> void:
	var gs := _state()
	var religions: Array = gs.all_religions()
	var by_border := 0
	var by_one_province: Array[Array] = []
	for i in religions.size():
		for j in range(i + 1, religions.size()):
			var a: String = religions[i].id
			var b: String = religions[j].id
			assert_eq(dm.has_contact(gs, a, b), dm.has_contact(gs, b, a), "%s, %s" % [a, b])
			if WarManager.new().shares_border(a, b, gs):
				assert_true(dm.has_contact(gs, a, b))
				by_border += 1
			elif dm.has_contact(gs, a, b):
				by_one_province.append(dm._pair_key(a, b))
	assert_eq(by_border, 9)
	assert_eq(by_one_province.size(), 2)
	assert_true(by_one_province.has([COPTS, ISLAM]))
	assert_true(by_one_province.has([ARABS, ZORO]))

func test_cost_combines_hierarchy_and_missing_contact() -> void:
	var gs := _state()
	for row: Array in [[60.0, EAST, 20, 30, 10], [61.0, EAST, 16, 24, 8], [60.0, WEST, 30, 45, 15], [61.0, WEST, 24, 36, 12]]:
		gs.get_religion(ISLAM).axes["B"] = row[0]
		assert_eq(dm.action_cost(gs, DiplomacyManager.ALLIANCE_PRESTIGE_COST, ISLAM, row[1]), row[2], str(row))
		assert_eq(dm.action_cost(gs, DiplomacyManager.COUNCIL_PRESTIGE_COST, ISLAM, row[1]), row[3], str(row))
		assert_eq(dm.action_cost(gs, DiplomacyManager.MISSIONARIES_PRESTIGE_COST, ISLAM, row[1]), row[4], str(row))

# === Sojusz ===

func test_alliance_needs_trust_economy_or_a_common_enemy() -> void:
	# [zaufanie, ekonomia, napięcie islamu i Bizancjum z Koptami, powód]
	for row: Array in [[50.0, 0.0, 0.0, 0.0, ""], [49.9, 0.0, 0.0, 0.0, "closeness"],
			[0.0, 60.0, 0.0, 0.0, ""], [0.0, 59.9, 0.0, 0.0, "closeness"],
			[35.0, 0.0, 50.0, 50.0, ""], [34.9, 0.0, 50.0, 50.0, "closeness"],
			[35.0, 0.0, 49.9, 50.0, "closeness"], [35.0, 0.0, 50.0, 49.9, "closeness"]]:
		var gs := _state()
		_rel(gs, ISLAM, EAST, row[0]).economic_cooperation = row[1]
		_rel(gs, ISLAM, COPTS, 0.0, row[2])
		_rel(gs, EAST, COPTS, 0.0, row[3])
		assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), row[4], "gracz %s" % str(row))
		assert_eq(dm.alliance_block_reason(gs, EAST, ISLAM), row[4], "NPC %s" % str(row))

func test_a_defeated_religion_is_nobodys_common_enemy() -> void:
	var gs := _state()
	_rel(gs, ISLAM, COPTS, 0.0, 80.0)
	_rel(gs, EAST, COPTS, 0.0, 80.0)
	assert_eq(dm.common_enemy(gs, ISLAM, EAST), COPTS)
	gs.get_religion(COPTS).defeated_at_turn = 1
	assert_eq(dm.common_enemy(gs, ISLAM, EAST), "")

func test_alliance_gate_names_the_reason() -> void:
	var gs := _state()
	var rel := _rel(gs, ISLAM, EAST, 80.0, 49.9)
	assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), "")
	assert_eq(dm.alliance_block_reason(gs, ISLAM, ISLAM), "invalid")
	assert_eq(dm.alliance_block_reason(gs, ISLAM, "nobody"), "invalid")
	gs.get_religion(ISLAM).prestige = 19
	assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), "prestige")
	gs.get_religion(ISLAM).axes["C"] = 19.9
	gs.get_religion(EAST).axes["C"] = 60.1
	assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), "exclusivity")
	assert_eq(dm.alliance_block_reason(gs, EAST, ISLAM), "", "liczy się Ekskluzywizm proponującego")
	rel.military_tension = 50.0
	assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), "tension")
	_add_war(gs, EAST, ISLAM)
	assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), "at_war")
	rel.alliance_active = true
	assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), "allied")
	gs.get_religion(EAST).defeated_at_turn = 1
	assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), "target_defeated")
	assert_eq(dm.alliance_block_reason(gs, EAST, ISLAM), "game_over")
	gs.get_religion(EAST).defeated_at_turn = -1
	gs.game_outcome = GameOutcome.new()
	assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), "game_over")

func test_a_second_alliance_costs_nothing_because_it_is_refused() -> void:
	var gs := _state()
	_rel(gs, ISLAM, WEST, 80.0)
	assert_true(dm.declare_alliance(gs, ISLAM, WEST))
	assert_eq(_prestige(gs, ISLAM), 970, "bez kontaktu 30 zamiast 20")
	assert_false(dm.declare_alliance(gs, ISLAM, WEST))
	assert_false(dm.declare_alliance(gs, WEST, ISLAM))
	assert_eq(_prestige(gs, ISLAM), 970)
	assert_eq(_prestige(gs, WEST), 1000)
