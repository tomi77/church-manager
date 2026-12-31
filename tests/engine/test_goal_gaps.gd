extends GutTest

# Czego brakuje do własnego zwycięstwa (spec 23, etap 9c-2): ta sama metoda liczy warunek licznika.

const GameStateScript := preload("res://scripts/engine/GameState.gd")

var _vm := VictoryManager.new()

func _state(player_id: String) -> Node:
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	var state: Node = autofree(GameStateScript.new())
	state.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	return state

func _gaps(state: Node, religion_id: String) -> Dictionary:
	return _vm.goal_gaps(VictoryManager.UNIQUE_VICTORIES[religion_id], state.get_religion(religion_id), state)

func _owner(state: Node, province_id: String, religion_id: String) -> void:
	state.province_graph.get_province(province_id).change_owner(religion_id)

func test_islam_lacks_the_holy_cities_and_three_provinces() -> void:
	var gaps := _gaps(_state("islam"), "islam")
	assert_eq(gaps["missing"], [VictoryManager.ISLAM_MEKKA_ID, VictoryManager.ISLAM_JERUSALEM_ID])
	assert_eq([gaps["lands"], gaps["total"]], [1, VictoryManager.ISLAM_PROVINCES_REQUIRED])
	assert_false(gaps["met"])

func test_what_is_missing_follows_the_owner_of_a_province() -> void:
	var state := _state("islam")
	_owner(state, VictoryManager.ISLAM_MEKKA_ID, "islam")
	var gaps := _gaps(state, "islam")
	assert_eq(gaps["missing"], [VictoryManager.ISLAM_JERUSALEM_ID])
	assert_eq(gaps["lands"], 2)
	_owner(state, VictoryManager.ISLAM_MEKKA_ID, "arabian_paganism")
	assert_eq(_gaps(state, "islam")["missing"].size(), 2)

func test_vassal_lands_count_and_a_patron_blocks() -> void:
	var state := _state("islam")
	state.get_religion("arabian_paganism").suzerain_id = "islam"
	var gaps := _gaps(state, "islam")
	assert_eq(gaps["missing"], [VictoryManager.ISLAM_JERUSALEM_ID])
	assert_eq(gaps["lands"], 3)
	_owner(state, VictoryManager.ISLAM_JERUSALEM_ID, "islam")
	assert_true(_gaps(state, "islam")["met"])
	state.get_religion("islam").suzerain_id = "zoroastrianism"
	assert_true(_gaps(state, "islam")["patron"])
	assert_false(_gaps(state, "islam")["met"])

func test_axes_prestige_factions_and_tension() -> void:
	var state := _state("coptic_christianity")
	var gaps := _gaps(state, "coptic_christianity")
	assert_eq(gaps["missing"], [])
	assert_eq(gaps["axes"], [["D", VictoryManager.COPTIC_AXIS_D_REQUIRED, true]])
	assert_eq([gaps["factions"], gaps["tension_below"], gaps["prestige"]], [0, 0.0, 0])
	var copts: Religion = state.get_religion("coptic_christianity")
	copts.factions[0].tension = VictoryManager.COPTIC_FACTION_TENSION_MAX
	copts.factions.remove_at(2)
	gaps = _gaps(state, "coptic_christianity")
	assert_eq(gaps["tension_below"], VictoryManager.COPTIC_FACTION_TENSION_MAX)
	assert_eq(gaps["factions"], VictoryManager.COPTIC_FACTIONS_REQUIRED)
	var west := _gaps(_state("western_christianity"), "western_christianity")
	assert_eq(west["prestige"], VictoryManager.WESTERN_PRESTIGE_REQUIRED)

func test_every_victory_in_the_game_has_a_goal_that_the_counter_uses() -> void:
	for religion_id: String in VictoryManager.UNIQUE_VICTORIES:
		var reason: String = VictoryManager.UNIQUE_VICTORIES[religion_id]
		assert_true(VictoryManager.UNIQUE_GOALS.has(reason), reason)
		var state := _state(religion_id)
		assert_false(_gaps(state, religion_id)["met"], religion_id)
		# Spełniam wszystko, co podaje goal_gaps, i licznik rusza.
		var goal: Dictionary = VictoryManager.UNIQUE_GOALS[reason]
		var religion: Religion = state.get_religion(religion_id)
		for province: Province in state.province_graph.all_provinces():
			if province.id in goal["lands"]:
				province.change_owner(religion_id)
		for province: Province in state.province_graph.all_provinces():
			if state.province_graph.provinces_with_owner(religion_id).size() < goal["total"]:
				province.change_owner(religion_id)
		for axis: Array in goal.get("axes", []):
			religion.axes[axis[0]] = axis[1]
		religion.prestige = maxi(religion.prestige, goal.get("prestige", 0))
		assert_true(_gaps(state, religion_id)["met"], religion_id)
		_vm.update_counters(state)
		assert_eq(state.victory_progress[religion_id][reason + "_turns"], 1, religion_id)
