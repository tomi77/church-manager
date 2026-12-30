extends GutTest

# Spec 23 etap 9d-1: wierni ginący w bitwach.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const SLAVS := "slavic_paganism"
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const SURE_WIN := 10000000		# prestiż, przy którym wynik bitwy jest pewny

var wm := WarManager.new()
var sm := SupportManager.new()
var lm := LandManager.new()

# Gracz to islam, więc wszystkie strony są NPC.
func _state() -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("islam", ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	# Tracja graniczy z Panonią i Kijowem; Gniezno ma u Słowian najwięcej wiernych, ale z nią nie sąsiaduje.
	var populations := {"tracja": 2000, "konstantynopol": 3000, "panonia": 4000, "kijow": 3600, "gnieszno": 8000,
		"rzym": 5000, "italia_polnocna": 2000, "jerozolima": 1000}
	for id: String in populations:
		gs.province_graph.get_province(id).population = populations[id]
	return gs

# Słowianie napadli Bizancjum.
func _war(gs: Node) -> War:
	var war := War.new()
	war.attacker_id = SLAVS
	war.defender_id = EAST
	war.casus_belli = WarManager.BORDER_DISPUTE_CB
	war.state = "BATTLING"
	gs.active_wars.append(war)
	return war

func _strike(gs: Node, war: War, striker_id: String, province_id: String, victory: bool) -> void:
	gs.get_religion(striker_id).prestige = SURE_WIN if victory else 0
	gs.get_religion(war.other_side(striker_id)).prestige = 0 if victory else SURE_WIN
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var result := wm.attack_province(war, striker_id, province_id, gs, rng)
	assert_eq(result["error"], "")
	assert_eq(result["victory"], victory)

func _population(gs: Node, id: String) -> int:
	return gs.province_graph.get_province(id).population

func _populations(gs: Node) -> Dictionary:
	var result := {}
	for province: Province in gs.province_graph.all_provinces():
		result[province.id] = province.population
	return result

# Tylko zmienione prowincje: id → ilu zginęło.
func _lost(before: Dictionary, gs: Node) -> Dictionary:
	var result := {}
	for id: String in before:
		if before[id] != _population(gs, id):
			result[id] = before[id] - _population(gs, id)
	return result

func _events(gs: Node, kind: String) -> Array:
	return gs.turn_events.filter(func(e: Dictionary) -> bool: return e["kind"] == kind).map(
		func(e: Dictionary) -> Array: return [e["from_id"], e["to_id"], e["third_id"], e["province_id"], e["amount"]])

func _rate(won: bool) -> float:
	return LandManager.SIDE_LOSS_RATE * (LandManager.WINNER_LOSS_FACTOR if won else 1.0)

func test_both_sides_lose_believers() -> void:
	for victory: bool in [true, false]:
		var gs := _state()
		var before := _populations(gs)
		_strike(gs, _war(gs), SLAVS, "tracja", victory)
		var attacker := roundi(4000 * _rate(victory))
		var defender := roundi(2000 * _rate(not victory))
		assert_eq(_lost(before, gs), {"panonia": attacker, "tracja": defender}, str(victory))
		assert_eq(_events(gs, "battle_losses"), [
			[SLAVS, EAST, "", "panonia", attacker],
			[EAST, SLAVS, "", "tracja", defender]], str(victory))
		assert_eq(_events(gs, "support_losses"), [], str(victory))

# [kto pomaga, po której stronie]
func test_helpers_lose_their_share_in_their_biggest_province() -> void:
	for victory: bool in [true, false]:
		for row: Array in [[WEST, EAST], [WEST, SLAVS]]:
			var gs := _state()
			var war := _war(gs)
			sm.add(gs, war, row[0], row[1], false)
			var before := _populations(gs)
			_strike(gs, war, SLAVS, "tracja", victory)
			var side_won: bool = victory == (row[1] == SLAVS)
			var dead := roundi(before["rzym"] * _rate(side_won) * SupportManager.SHARE)
			var lost := _lost(before, gs)
			assert_eq(lost.get("rzym"), dead, str(row, victory))
			# Pomoc nie zmniejsza strat stron.
			assert_eq(lost.get("tracja"), roundi(2000 * _rate(not victory)), str(row, victory))
			assert_eq(lost.get("panonia"), roundi(4000 * _rate(victory)), str(row, victory))
			assert_eq(lost.size(), 3, str(row, victory))
			assert_eq(_events(gs, "support_losses"), [[row[0], row[1], war.other_side(row[1]), "rzym", dead]],
				str(row, victory))

# Chrześcijaństwo Zachodnie nie styka się ani z Zoroastryzmem, ani z islamem.
func test_a_helper_from_far_away_loses_half_as_much() -> void:
	for victory: bool in [true, false]:
		var gs := _state()
		var war := _war(gs)
		war.attacker_id = "zoroastrianism"
		war.defender_id = "islam"
		sm.add(gs, war, WEST, "islam", true)
		var before := _populations(gs)
		_strike(gs, war, "zoroastrianism", "arabia_polnocna", victory)
		var dead := roundi(5000 * _rate(not victory) * SupportManager.SHARE_WITHOUT_CONTACT)
		assert_eq(_lost(before, gs).get("rzym"), dead, str(victory))

func test_an_ally_loses_nobody_away_from_the_defenders_land() -> void:
	var gs := _state()
	var war := _war(gs)
	sm.add(gs, war, WEST, EAST, true)
	var before := _populations(gs)
	_strike(gs, war, EAST, "panonia", true)
	assert_false(_lost(before, gs).has("rzym"))
	assert_eq(_events(gs, "support_losses"), [])

func test_a_coalition_member_loses_everywhere() -> void:
	var gs := _state()
	var war := _war(gs)
	sm.add(gs, war, WEST, EAST, false)
	var before := _populations(gs)
	_strike(gs, war, EAST, "panonia", true)
	assert_eq(_lost(before, gs).get("rzym"), roundi(5000 * _rate(true) * SupportManager.SHARE))

# Odbicie własnej ziemi: właściciel traci w niej, okupant w sąsiedniej własnej prowincji.
func test_recapturing_costs_believers_too() -> void:
	var gs := _state()
	var war := _war(gs)
	war.taken_by(SLAVS).append("tracja")
	var before := _populations(gs)
	_strike(gs, war, EAST, "tracja", true)
	assert_eq(_lost(before, gs), {"tracja": roundi(2000 * _rate(true)), "panonia": roundi(4000 * _rate(false))})

# Słowianie trzymają Jerozolimę, z którą nie graniczą: giną w swojej najludniejszej prowincji.
func test_a_side_without_a_neighbouring_province_loses_in_its_biggest() -> void:
	var gs := _state()
	var war := _war(gs)
	war.taken_by(SLAVS).append("jerozolima")
	var before := _populations(gs)
	_strike(gs, war, EAST, "jerozolima", true)
	assert_eq(_lost(before, gs), {"jerozolima": roundi(1000 * _rate(true)), "gnieszno": roundi(8000 * _rate(false))})

func test_forecasts_and_blocked_strikes_kill_nobody() -> void:
	var gs := _state()
	var war := _war(gs)
	sm.add(gs, war, WEST, EAST, false)
	var before := _populations(gs)
	wm.win_chance(war, SLAVS, "tracja", gs)
	sm.forecast(gs, SLAVS, WEST, WarManager.BORDER_DISPUTE_CB)
	assert_eq(wm.attack_province(war, SLAVS, "rzym", gs)["error"], "invalid_target")
	assert_eq(_lost(before, gs), {})
	assert_eq(_events(gs, "battle_losses"), [])

func test_the_players_own_battles_reach_the_next_summary() -> void:
	var gs := _state()
	_strike(gs, _war(gs), SLAVS, "tracja", true)
	for kind: String in ["battle_losses", "support_losses"]:
		assert_has(TurnManager.PLAYER_TURN_KINDS, kind)
