extends GutTest

const GameStateScript := preload("res://scripts/engine/GameState.gd")

func _make_state() -> Node:
	var gs: Node = GameStateScript.new()
	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("islam", religions, graph)
	return gs

func _set_counter(state: Node, rid: String, key: String, value: int) -> void:
	if not state.victory_progress.has(rid):
		state.victory_progress[rid] = {"domination_turns": 0, "prestige_hegemony_turns": 0}
	state.victory_progress[rid][key] = value

func test_domination_returns_reason_when_counter_meets_threshold():
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")
	_set_counter(gs, "islam", "domination_turns", VictoryManager.DOMINATION_TURNS_REQUIRED)
	var vm := VictoryManager.new()
	assert_eq(vm.evaluate_universal_victory(rel, gs), "domination")

func test_domination_returns_empty_one_below_threshold():
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")
	_set_counter(gs, "islam", "domination_turns", VictoryManager.DOMINATION_TURNS_REQUIRED - 1)
	var vm := VictoryManager.new()
	assert_eq(vm.evaluate_universal_victory(rel, gs), "")

func test_prestige_hegemony_returns_reason_when_counter_meets_threshold():
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")
	_set_counter(gs, "islam", "prestige_hegemony_turns", VictoryManager.PRESTIGE_HEGEMONY_TURNS_REQUIRED)
	var vm := VictoryManager.new()
	assert_eq(vm.evaluate_universal_victory(rel, gs), "prestige_hegemony")

# Western Christianity ma own holy_sites: ["rzym", "jerozolima"] (fixture).
# Startowo zachód kontroluje rzym; jerozolima jest eastern's; konstantynopol jest is_holy_site eastern's.
# Warunek: kontrola obu własnych (rzym + jerozolima) i wymaganej liczby cudzych is_holy_site.
func _state_with_western_holy_land() -> Node:
	var gs := _make_state()
	gs.province_graph.get_province("jerozolima").owner = "western_christianity"
	for id: String in ["konstantynopol", "aleksandria", "arkona"].slice(0, VictoryManager.HOLY_LAND_FOREIGN_SITES_REQUIRED):
		gs.province_graph.get_province(id).owner = "western_christianity"
	return gs

# check() sam wywołuje update_counters, więc jedno wywołanie = jedna tura.
func _check_turns(gs: Node, turns: int) -> void:
	for _i in range(turns):
		VictoryManager.new().check(gs)

func _holy_land_turns(gs: Node, religion_id: String) -> int:
	VictoryManager.new().update_counters(gs)
	return gs.victory_progress[religion_id]["holy_land_turns"]

func test_holy_land_wins_only_after_20_consecutive_turns():
	var gs := _state_with_western_holy_land()
	_check_turns(gs, VictoryManager.HOLY_LAND_TURNS_REQUIRED - 1)
	assert_null(gs.game_outcome, "19 tur to za mało")
	_check_turns(gs, 1)
	assert_not_null(gs.game_outcome)
	assert_eq(gs.game_outcome.winner_id, "western_christianity")
	assert_eq(gs.game_outcome.reason, "holy_land")

func test_losing_a_holy_site_resets_the_holy_land_counter():
	var gs := _state_with_western_holy_land()
	_check_turns(gs, VictoryManager.HOLY_LAND_TURNS_REQUIRED - 1)
	gs.province_graph.get_province("konstantynopol").owner = "eastern_christianity"
	_check_turns(gs, 1)
	assert_eq(gs.victory_progress["western_christianity"]["holy_land_turns"], 0)
	gs.province_graph.get_province("konstantynopol").owner = "western_christianity"
	_check_turns(gs, VictoryManager.HOLY_LAND_TURNS_REQUIRED - 1)
	assert_null(gs.game_outcome, "po utracie liczy się od nowa")
	_check_turns(gs, 1)
	assert_not_null(gs.game_outcome)

# Testy budują czasem victory_progress ręcznie, bez nowszych liczników.
func test_counters_missing_from_a_partial_entry_start_at_zero():
	var gs := _state_with_western_holy_land()
	gs.victory_progress["western_christianity"] = {"domination_turns": 0}
	assert_eq(_holy_land_turns(gs, "western_christianity"), 1)

func test_holy_land_blocked_when_no_own_holy_sites():
	# Manicheizm ma puste holy_sites — warunek niedostępny mimo zdobycia cudzego
	var gs := _make_state()
	var rel: Religion = gs.get_religion("manichaeism")
	assert_eq(rel.holy_sites.size(), 0)
	gs.province_graph.get_province("jerozolima").owner = "manichaeism"
	assert_eq(_holy_land_turns(gs, "manichaeism"), 0)

func test_holy_land_blocked_when_own_holy_site_lost():
	# Zachód straci rzym (jego własne) — mimo posiadania cudzego (konstantynopol) i jerozolimy → nie wygrywa
	var gs := _state_with_western_holy_land()
	gs.province_graph.get_province("rzym").owner = "islam"
	assert_eq(_holy_land_turns(gs, "western_christianity"), 0)

func test_holy_land_blocked_with_too_few_foreign_holy_sites():
	# Zachód kontroluje wszystkie własne (rzym + jerozolima), ale o jedno cudze miejsce za mało
	var gs := _state_with_western_holy_land()
	gs.province_graph.get_province("konstantynopol").owner = "eastern_christianity"
	assert_eq(_holy_land_turns(gs, "western_christianity"), 0)

func test_universal_victory_returns_empty_when_nothing_met():
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")
	var vm := VictoryManager.new()
	assert_eq(vm.evaluate_universal_victory(rel, gs), "")

# Zwycięstwa wspólne liczą tylko własne prowincje (spec 23 etap 9b-2).
func test_domination_ignores_vassal_lands() -> void:
	var gs := _make_state()
	var provinces: Array = gs.province_graph.all_provinces()
	var needed := ceili(provinces.size() * VictoryManager.DOMINATION_PROVINCE_SHARE)
	for i in provinces.size():
		provinces[i].owner = "islam" if i < needed - 1 else ""
	provinces[needed - 1].owner = "judaism"
	gs.get_religion("judaism").suzerain_id = "islam"
	VictoryManager.new().update_counters(gs)
	assert_eq(gs.victory_progress["islam"]["domination_turns"], 0)
	provinces[needed - 1].owner = "islam"
	VictoryManager.new().update_counters(gs)
	assert_eq(gs.victory_progress["islam"]["domination_turns"], 1, "z własną prowincją próg jest osiągnięty")

