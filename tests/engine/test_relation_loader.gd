extends GutTest

const GameStateScript := preload("res://scripts/engine/GameState.gd")
const PATH := "res://data/relations_historical.json"

func _state() -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("islam", ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	RelationLoader.apply_from_file(gs, PATH)
	return gs

func _values(gs: Node, a: String, b: String) -> Array:
	var rel := DiplomacyManager.new().get_or_create_relation(gs, a, b)
	return [rel.military_tension, rel.theological_trust, rel.economic_cooperation]

func test_every_pair_of_the_seven_religions_starts_with_a_relation() -> void:
	var gs := _state()
	assert_eq(gs.relations.size(), 21)
	for rel: RelationState in gs.relations:
		assert_gt(rel.military_tension, 0.0, "%s–%s" % [rel.religion_a_id, rel.religion_b_id])

# Spec 05 §4: [napięcie, zaufanie, współpraca].
func test_values_come_from_spec_05() -> void:
	var gs := _state()
	for row: Array in [
			["islam", "western_christianity", 70.0, 10.0],
			["islam", "eastern_christianity", 65.0, 15.0],
			["islam", "zoroastrianism", 80.0, 5.0],
			["islam", "coptic_christianity", 40.0, 20.0],
			["islam", "arabian_paganism", 75.0, 5.0],
			["western_christianity", "eastern_christianity", 25.0, 40.0],
			["western_christianity", "zoroastrianism", 30.0, 15.0],
			["western_christianity", "coptic_christianity", 20.0, 30.0],
			["western_christianity", "arabian_paganism", 25.0, 10.0],
			["eastern_christianity", "zoroastrianism", 45.0, 20.0],
			["eastern_christianity", "coptic_christianity", 30.0, 20.0],
			["eastern_christianity", "arabian_paganism", 20.0, 10.0],
			["zoroastrianism", "coptic_christianity", 15.0, 15.0],
			["zoroastrianism", "arabian_paganism", 35.0, 10.0],
			["coptic_christianity", "arabian_paganism", 15.0, 15.0],
			["slavic_paganism", "eastern_christianity", 40.0, 15.0],
			["slavic_paganism", "islam", 20.0, 20.0]]:
		assert_eq(_values(gs, row[0], row[1]), [row[2], row[3], 20.0], "%s–%s" % [row[0], row[1]])
