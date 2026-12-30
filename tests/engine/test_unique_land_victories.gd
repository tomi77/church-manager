extends GutTest

# Spec 23 etap 9b-2: własne zwycięstwa na ziemi, z prowincjami bezpośrednich wasali.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const PATRON := "judaism"	# spoza tabeli, więc może być patronem każdej badanej religii
const VASSAL := "manichaeism"
const SUB_VASSAL := "buddhism"
const OUTSIDER := "germanic_paganism"
const TURNS := VictoryManager.UNIQUE_VICTORY_TURNS_REQUIRED

# [religia, powód, wymagane prowincje, razem prowincji]
func _rows() -> Array:
	return [
		["islam", "islam_caliphate", [VictoryManager.ISLAM_MEKKA_ID, VictoryManager.ISLAM_JERUSALEM_ID],
			VictoryManager.ISLAM_PROVINCES_REQUIRED],
		["western_christianity", "western_reformation", [VictoryManager.WESTERN_ROME_ID],
			VictoryManager.WESTERN_PROVINCES_REQUIRED],
		["eastern_christianity", "east_christianity_pentarchy", VictoryManager.EAST_CHRISTIANITY_IDS,
			VictoryManager.EAST_CHRISTIANITY_IDS.size()],
		["zoroastrianism", "zoroastrianism_renaissance", [VictoryManager.ZOROASTRIANISM_PERSEPOLIS_ID],
			VictoryManager.ZOROASTRIANISM_PROVINCES_REQUIRED],
		["coptic_christianity", "coptic_citadel", VictoryManager.COPTIC_CITADEL_IDS,
			VictoryManager.COPTIC_PROVINCES_REQUIRED],
		["arabian_paganism", "arabian_submission", [VictoryManager.ARABIAN_MEKKA_ID], 1],
		["slavic_paganism", "slavic_sacred_groves", VictoryManager.SLAVIC_SACRED_GROVES_IDS,
			VictoryManager.SLAVIC_PROVINCES_REQUIRED],
	]

# Pusta mapa z badaną religią: tylko wymagane prowincje i tyle innych, ile brakuje do progu.
# Religie spoza własnych świętych miejsc nie liczą się w teście, więc układ startowy nie ma znaczenia.
func _state(row: Array) -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	gs.initialize(row[0], ReligionLoader.load_from_file("res://data/religions_historical.json"),
		ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json"))
	for province: Province in gs.province_graph.all_provinces():
		province.owner = ""
	for religion: Religion in gs.all_religions():
		religion.prestige = 1000	# równy prestiż: bez hegemonii, a Zachód ponad progiem
	for id: String in row[2]:
		_own(gs, row[0], id)
	for id: String in _fillers(gs, row):
		_own(gs, row[0], id)
	var religion: Religion = gs.get_religion(row[0])
	match row[1]:
		"coptic_citadel":
			religion.axes["D"] = VictoryManager.COPTIC_AXIS_D_REQUIRED
		"arabian_submission":
			religion.axes.merge({"A": VictoryManager.ARABIAN_AXIS_A_REQUIRED, "B": VictoryManager.ARABIAN_AXIS_B_REQUIRED,
				"C": VictoryManager.ARABIAN_AXIS_C_MAX, "D": VictoryManager.ARABIAN_AXIS_D_REQUIRED}, true)
	return gs

func _fillers(gs: Node, row: Array) -> Array[String]:
	var result: Array[String] = []
	for province: Province in gs.province_graph.all_provinces():
		if result.size() >= row[3] - row[2].size():
			break
		if not province.id in row[2] and not province.is_holy_site:
			result.append(province.id)
	return result

func _own(gs: Node, religion_id: String, province_id: String) -> void:
	gs.province_graph.get_province(province_id).owner = religion_id

func _counter(gs: Node, row: Array) -> int:
	VictoryManager.new().update_counters(gs)
	return gs.victory_progress[row[0]][row[1] + "_turns"]

func _holds(gs: Node, row: Array) -> bool:
	return _counter(gs, row) > 0

# check() sam wywołuje update_counters, więc jedno wywołanie = jedna tura.
func _check_turns(gs: Node, turns: int) -> void:
	for _i in turns:
		VictoryManager.new().check(gs)

func test_every_playable_religion_wins_after_the_shared_number_of_turns() -> void:
	assert_eq(_rows().size(), VictoryManager.UNIQUE_VICTORIES.size())
	for row: Array in _rows():
		assert_eq(VictoryManager.UNIQUE_VICTORIES[row[0]], row[1])
		assert_eq(VictoryManager.new().victory_turns_required(row[1]), TURNS, row[1])
		var gs := _state(row)
		_check_turns(gs, TURNS - 1)
		assert_null(gs.game_outcome, "%s: za wcześnie" % row[1])
		_check_turns(gs, 1)
		assert_not_null(gs.game_outcome, row[1])
		if gs.game_outcome != null:
			assert_eq(gs.game_outcome.winner_id, row[0])
			assert_eq(gs.game_outcome.reason, row[1])

func test_losing_any_required_province_resets_the_counter() -> void:
	for row: Array in _rows():
		for id: String in row[2]:
			var gs := _state(row)
			gs.victory_progress[row[0]] = {row[1] + "_turns": TURNS - 1}
			_own(gs, OUTSIDER, id)
			assert_eq(_counter(gs, row), 0, "%s bez %s" % [row[1], id])

func test_a_vassal_province_fills_the_missing_one() -> void:
	for row: Array in _rows():
		var all: Array = row[2].duplicate()
		all.append_array(_fillers(_state(row), row))
		for id: String in all:
			var gs := _state(row)
			_own(gs, OUTSIDER, id)
			assert_false(_holds(gs, row), "%s: o jedną za mało (%s)" % [row[1], id])
			gs.get_religion(VASSAL).suzerain_id = row[0]
			_own(gs, VASSAL, id)
			assert_true(_holds(gs, row), "%s: prowincja wasala %s" % [row[1], id])

func test_only_direct_undefeated_vassals_count() -> void:
	for row: Array in _rows():
		var id: String = row[2][0]
		var gs := _state(row)
		var vassal: Religion = gs.get_religion(VASSAL)
		vassal.suzerain_id = row[0]
		gs.get_religion(SUB_VASSAL).suzerain_id = VASSAL
		_own(gs, SUB_VASSAL, id)
		assert_false(_holds(gs, row), row[1] + ": wasal wasala")
		_own(gs, VASSAL, id)
		vassal.defeated_at_turn = 3
		assert_false(_holds(gs, row), row[1] + ": wasal pokonany")
		vassal.defeated_at_turn = -1
		vassal.suzerain_id = ""
		assert_false(_holds(gs, row), row[1] + ": dawny wasal")

func test_a_religion_with_a_patron_does_not_count_until_it_leaves() -> void:
	for row: Array in _rows():
		var gs := _state(row)
		var religion: Religion = gs.get_religion(row[0])
		religion.suzerain_id = PATRON
		_check_turns(gs, TURNS)
		assert_null(gs.game_outcome, row[1])
		assert_eq(gs.victory_progress[row[0]][row[1] + "_turns"], 0, row[1])
		religion.suzerain_id = ""
		assert_eq(_counter(gs, row), 1, row[1] + ": od zera")

func test_a_won_war_without_new_provinces_is_not_enough() -> void:
	for row: Array in _rows():
		if not row[0] in ["slavic_paganism", "coptic_christianity"]:
			continue
		var gs := _state(row)
		for id: String in _fillers(gs, row):
			_own(gs, OUTSIDER, id)
		var war := War.new()
		war.attacker_id = "eastern_christianity"
		war.defender_id = row[0]
		war.battles_lost = 1
		gs.active_wars.append(war)
		assert_true(WarManager.new().conclude_peace(war, {}, gs))
		assert_eq(_counter(gs, row), 0, row[1])

func test_holy_land_needs_the_required_number_of_foreign_sites() -> void:
	var row: Array = _rows()[1]
	var gs := _state(row)
	var west: Religion = gs.get_religion(row[0])
	for id: String in west.holy_sites:
		_own(gs, west.id, id)
	var foreign: Array = gs.province_graph.all_provinces().filter(
		func(p: Province) -> bool: return p.is_holy_site and not p.id in west.holy_sites)
	var needed := VictoryManager.HOLY_LAND_FOREIGN_SITES_REQUIRED
	assert_gte(foreign.size(), needed, "mapa ma dość cudzych miejsc")
	for i in needed - 1:
		foreign[i].owner = west.id
	assert_eq(_holy_turns(gs, west.id), 0, "o jedno za mało")
	gs.get_religion(VASSAL).suzerain_id = west.id
	foreign[needed - 1].owner = VASSAL
	assert_eq(_holy_turns(gs, west.id), 0, "miejsce wasala się nie liczy")
	foreign[needed - 1].owner = west.id
	assert_eq(_holy_turns(gs, west.id), 1)

func _holy_turns(gs: Node, religion_id: String) -> int:
	VictoryManager.new().update_counters(gs)
	return gs.victory_progress[religion_id]["holy_land_turns"]

func test_axes_at_the_threshold_and_just_past_it() -> void:
	# [religia w tabeli, oś, próg, krok za próg]
	for limit: Array in [
			["arabian_paganism", "A", VictoryManager.ARABIAN_AXIS_A_REQUIRED, -0.01],
			["arabian_paganism", "B", VictoryManager.ARABIAN_AXIS_B_REQUIRED, -0.01],
			["arabian_paganism", "C", VictoryManager.ARABIAN_AXIS_C_MAX, 0.01],
			["arabian_paganism", "D", VictoryManager.ARABIAN_AXIS_D_REQUIRED, -0.01],
			["slavic_paganism", "A", VictoryManager.SLAVIC_AXIS_A_MAX, 0.01],
			["slavic_paganism", "B", VictoryManager.SLAVIC_AXIS_B_MAX, 0.01],
			["coptic_christianity", "D", VictoryManager.COPTIC_AXIS_D_REQUIRED, -0.01]]:
		var row: Array = _rows().filter(func(r: Array) -> bool: return r[0] == limit[0])[0]
		var gs := _state(row)
		gs.get_religion(row[0]).axes[limit[1]] = limit[2]
		assert_true(_holds(gs, row), "%s %s na progu" % [row[1], limit[1]])
		gs.get_religion(row[0]).axes[limit[1]] = limit[2] + limit[3]
		assert_false(_holds(gs, row), "%s %s za progiem" % [row[1], limit[1]])

func test_western_prestige_at_the_threshold() -> void:
	var row: Array = _rows()[1]
	var gs := _state(row)
	gs.get_religion(row[0]).prestige = VictoryManager.WESTERN_PRESTIGE_REQUIRED
	assert_true(_holds(gs, row))
	gs.get_religion(row[0]).prestige -= 1
	assert_false(_holds(gs, row))

func test_a_required_province_missing_from_the_map_does_not_crash() -> void:
	for row: Array in _rows():
		for id: String in row[2]:
			var gs := _state(row)
			gs.province_graph._provinces.erase(id)
			assert_false(_holds(gs, row), "%s bez %s na mapie" % [row[1], id])
			assert_ne(VictoryManager.new().victory_rule(row[1], gs), "")
