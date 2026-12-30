extends GutTest

# Spec 23 etap 7b: siła, zmęczenie i koniec wsparcia w wojnie.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const SLAVS := "slavic_paganism"
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const COPTS := "coptic_christianity"
const ZORO := "zoroastrianism"

var wm := WarManager.new()
var dm := DiplomacyManager.new()
var sm := SupportManager.new()

# Gracz to islam, więc wszystkie strony są NPC. Prestiż po 100, bez relacji: te ustawia test.
func _state() -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("islam", ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	for religion: Religion in gs.all_religions():
		religion.prestige = 100
	return gs

# Słowianie napadli Bizancjum, które graniczy z nimi przez Trację (Bizancjum) oraz Panonię i Kijów (Słowianie).
func _war(gs: Node) -> War:
	var war := War.new()
	war.attacker_id = SLAVS
	war.defender_id = EAST
	war.casus_belli = "border_dispute"
	war.state = "BATTLING"
	gs.active_wars.append(war)
	return war

func _strength(gs: Node, war: War, id: String, province_id: String = "") -> float:
	var province: Province = null if province_id == "" else gs.province_graph.get_province(province_id)
	return wm.compute_army_strength(gs.get_religion(id), province, war, gs)

func _tension(gs: Node, a: String, b: String) -> float:
	return dm.get_or_create_relation(gs, a, b).military_tension

# [kto pomaga, napastnik, obrońca, kontakt z napastnikiem, kontakt z obrońcą]
func test_a_supporter_without_contact_with_either_side_adds_less() -> void:
	for row: Array in [[SLAVS, "islam", EAST, false, true], [COPTS, EAST, SLAVS, true, false], [WEST, ZORO, "islam", false, false]]:
		var gs := _state()
		var war := _war(gs)
		war.attacker_id = row[1]
		war.defender_id = row[2]
		assert_eq(dm.has_contact(gs, row[0], row[1]), row[3], str(row))
		assert_eq(dm.has_contact(gs, row[0], row[2]), row[4], str(row))
		var target: String = gs.province_graph.provinces_with_owner(row[2])[0].id
		var own := _strength(gs, war, row[2], target)
		var enemy := _strength(gs, war, row[1], target) \
				* TraitManager.new().strike_factor(gs, row[1], gs.province_graph.get_province(target))
		sm.add(gs, war, row[0], row[2], true)
		var share := SupportManager.SHARE if row[3] or row[4] else SupportManager.SHARE_WITHOUT_CONTACT
		var helped: float = own + share * _strength(gs, war, row[0])
		assert_almost_eq(wm.win_chance(war, row[1], target, gs), enemy / (enemy + helped), 0.0001, str(row))

func test_support_at_most_doubles_the_side() -> void:
	var gs := _state()
	var war := _war(gs)
	gs.get_religion(WEST).prestige = 100000
	sm.add(gs, war, WEST, EAST, true)
	var own := _strength(gs, war, EAST, "tracja")
	var enemy := _strength(gs, war, SLAVS, "tracja")
	assert_almost_eq(wm.win_chance(war, SLAVS, "tracja", gs), enemy / (enemy + (1.0 + SupportManager.MAX_SUPPORT) * own), 0.0001)

# [kto uderza, prowincja, kto ją okupuje, czy sojusznik obrońcy pomaga]
func test_an_ally_helps_only_with_the_defenders_own_land() -> void:
	for row: Array in [
			[SLAVS, "tracja", "", true],	# obrona własnej ziemi
			[EAST, "tracja", SLAVS, true],	# odbijanie własnej ziemi
			[EAST, "panonia", "", false],	# zajmowanie ziemi napastnika
			[SLAVS, "panonia", EAST, false]]:	# utrzymanie zdobyczy
		var gs := _state()
		var war := _war(gs)
		if row[2] != "":
			war.taken_by(row[2]).append(row[1])
		assert_eq(wm.attack_block_reason(war, row[0], row[1], gs), "", str(row))
		var before := wm.win_chance(war, row[0], row[1], gs)
		sm.add(gs, war, WEST, EAST, true)
		var after := wm.win_chance(war, row[0], row[1], gs)
		if not row[3]:
			assert_eq(after, before, str(row))
		elif row[0] == EAST:
			assert_gt(after, before, str(row))
		else:
			assert_lt(after, before, str(row))

func test_a_coalition_helps_its_side_in_every_strike() -> void:
	for side_id: String in [SLAVS, EAST]:
		for row: Array in [[SLAVS, "tracja", ""], [EAST, "tracja", SLAVS], [EAST, "panonia", ""], [SLAVS, "panonia", EAST]]:
			var gs := _state()
			var war := _war(gs)
			if row[2] != "":
				war.taken_by(row[2]).append(row[1])
			var before := wm.win_chance(war, row[0], row[1], gs)
			sm.add(gs, war, WEST, side_id, false)
			var after := wm.win_chance(war, row[0], row[1], gs)
			assert_true(after > before if row[0] == side_id else after < before, "%s wspierane, %s" % [side_id, row])

func test_an_ally_in_the_coalition_helps_once() -> void:
	var gs := _state()
	var war := _war(gs)
	sm.add(gs, war, WEST, EAST, true)
	var as_ally := wm.win_chance(war, SLAVS, "tracja", gs)
	var tension := _tension(gs, WEST, SLAVS)
	sm.add(gs, war, WEST, EAST, false)
	assert_eq(wm.win_chance(war, SLAVS, "tracja", gs), as_ally)
	assert_eq(sm.supporters(war, EAST), [WEST] as Array[String])
	assert_eq(_tension(gs, WEST, SLAVS), tension, "napięcie rośnie raz na wojnę")

func test_the_strike_uses_the_announced_chance() -> void:
	var gs := _state()
	var war := _war(gs)
	sm.add(gs, war, WEST, EAST, true)
	var announced := wm.win_chance(war, SLAVS, "tracja", gs)
	assert_eq(wm.attack_province(war, SLAVS, "tracja", gs)["p_win"], announced)

func test_joining_raises_tension_but_is_not_a_war() -> void:
	var gs := _state()
	var war := _war(gs)
	dm.get_or_create_relation(gs, WEST, SLAVS).military_tension = 25.0
	sm.add(gs, war, WEST, EAST, true)
	assert_eq(_tension(gs, WEST, SLAVS), 25.0 + SupportManager.TENSION_INCREASE)
	assert_null(wm.find_war(WEST, SLAVS, gs))
	assert_eq(gs.turn_events.map(func(e: Dictionary) -> Array: return [e["kind"], e["from_id"], e["to_id"]]),
		[["support_given", WEST, EAST]])

func test_coming_back_in_another_role_does_not_raise_tension_again() -> void:
	var gs := _state()
	var war := _war(gs)
	dm.get_or_create_relation(gs, WEST, SLAVS).military_tension = 25.0
	dm.get_or_create_relation(gs, WEST, EAST).alliance_active = true
	sm.add(gs, war, WEST, EAST, true)
	assert_true(dm.break_alliance(gs, WEST, EAST))
	assert_eq(sm.supporters(war, EAST), [] as Array[String])
	sm.add(gs, war, WEST, EAST, false)
	assert_eq(sm.supporters(war, EAST), [WEST] as Array[String])
	assert_eq(_tension(gs, WEST, SLAVS), 25.0 + SupportManager.TENSION_INCREASE, "raz na wojnę")
	dm.get_or_create_relation(gs, WEST, EAST).military_tension = 25.0
	war.drop_supporter(WEST)
	sm.add(gs, war, WEST, SLAVS, false)
	assert_eq(_tension(gs, WEST, EAST), 25.0 + SupportManager.TENSION_INCREASE, "z drugą stroną osobno")
	sm.add(gs, _war(gs), WEST, EAST, false)
	assert_eq(_tension(gs, WEST, SLAVS), 25.0 + 2.0 * SupportManager.TENSION_INCREASE, "nowa wojna liczy się osobno")

# === Zmęczenie ===

class IdleAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false
	func should_preach(_religion: Religion) -> bool:
		return false
	func should_attack_in_war(_striker: Religion, _war: War) -> bool:
		return false
	func choose_war_target(_state: Node, _attacker: Religion, _only_id: String = "") -> Dictionary:
		return {}
	func should_start_diplomacy() -> bool:
		return false

func _turn(gs: Node) -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(IdleAI.new())
	tm.process_turn(gs)

func test_a_supporter_tires_by_one_and_does_not_rest() -> void:
	var gs := _state()
	var war := _war(gs)
	for id: String in [WEST, COPTS]:
		gs.get_religion(id).war_weariness = 20.0
	sm.add(gs, war, WEST, EAST, true)
	_turn(gs)
	assert_eq(gs.get_religion(WEST).war_weariness, 20.0 + SupportManager.WEARINESS_PER_TURN)
	assert_eq(gs.get_religion(COPTS).war_weariness, 19.0, "reszta odpoczywa")
	assert_eq(gs.get_religion(EAST).war_weariness, WarManager.WEARINESS_PER_TURN, "walczący")

# Zachód pomaga w dwóch wojnach, a Koptowie w jednej, prowadząc własną.
func test_weariness_adds_up_over_wars() -> void:
	var gs := _state()
	var first := _war(gs)
	var second := _war(gs)
	second.attacker_id = ZORO
	second.defender_id = COPTS
	for id: String in [WEST, COPTS]:
		gs.get_religion(id).war_weariness = 20.0
	sm.add(gs, first, WEST, EAST, true)
	sm.add(gs, second, WEST, COPTS, true)
	sm.add(gs, first, COPTS, EAST, true)
	_turn(gs)
	assert_eq(gs.get_religion(WEST).war_weariness, 20.0 + 2.0 * SupportManager.WEARINESS_PER_TURN)
	assert_eq(gs.get_religion(COPTS).war_weariness, 20.0 + wm.weariness_per_turn(gs.get_religion(COPTS)) + SupportManager.WEARINESS_PER_TURN)

func test_support_ends_at_the_limit_without_a_penalty() -> void:
	var gs := _state()
	var war := _war(gs)
	dm.get_or_create_relation(gs, WEST, EAST).alliance_active = true
	sm.add(gs, war, WEST, EAST, true)
	gs.get_religion(WEST).war_weariness = SupportManager.WEARINESS_LIMIT - 2.0 * SupportManager.WEARINESS_PER_TURN
	_turn(gs)
	assert_eq(sm.supporters(war, EAST), [WEST] as Array[String])
	assert_eq(war.withdrawn, [] as Array[String])
	gs.get_religion(WEST).prestige = 100
	_turn(gs)
	assert_eq(sm.supporters(war, EAST), [] as Array[String])
	assert_eq(war.withdrawn, [WEST] as Array[String], "do tej wojny już nie wróci")
	assert_true(dm.find_relation(gs, WEST, EAST).alliance_active, "sojusz zostaje")
	assert_has(gs.turn_events.map(func(e: Dictionary) -> Array: return [e["kind"], e["from_id"], e["to_id"]]),
		["support_ended", WEST, EAST])
	assert_gte(gs.get_religion(WEST).prestige, 100, "bez kary")

# === Koniec ===

func test_every_end_of_the_war_ends_the_support() -> void:
	for how: String in ["peace", "exhaustion"]:
		var gs := _state()
		var war := _war(gs)
		sm.add(gs, war, WEST, EAST, true)
		sm.add(gs, war, COPTS, SLAVS, false)
		if how == "peace":
			wm.conclude_peace(war, {}, gs)
		else:
			wm.force_loss(war, SLAVS, gs)
		assert_eq(sm.supporters(war, EAST) + sm.supporters(war, SLAVS), [] as Array[String], how)
		assert_false(sm.is_supporting(gs, WEST), how)

func test_breaking_the_alliance_ends_only_the_allied_role() -> void:
	for breaker_id: String in [WEST, EAST]:
		var gs := _state()
		var war := _war(gs)
		dm.get_or_create_relation(gs, WEST, EAST).alliance_active = true
		dm.get_or_create_relation(gs, COPTS, EAST).alliance_active = true
		sm.add(gs, war, WEST, EAST, true)
		sm.add(gs, war, COPTS, EAST, true)
		assert_true(dm.break_alliance(gs, breaker_id, EAST if breaker_id == WEST else WEST))
		assert_eq(sm.supporters(war, EAST), [COPTS] as Array[String], breaker_id)
	var gs := _state()
	var war := _war(gs)
	dm.get_or_create_relation(gs, WEST, EAST).alliance_active = true
	sm.add(gs, war, WEST, EAST, true)
	sm.add(gs, war, WEST, EAST, false)
	assert_true(dm.break_alliance(gs, WEST, EAST))
	assert_eq(sm.supporters(war, EAST), [WEST] as Array[String], "jako członek koalicji pomaga dalej")

# Klęskę ogłasza VictoryManager na końcu tury.
func test_a_defeated_religion_neither_gives_nor_gets_support() -> void:
	for loser_id: String in [WEST, EAST]:
		var gs := _state()
		var war := _war(gs)
		sm.add(gs, war, WEST, EAST, true)
		sm.add(gs, war, COPTS, SLAVS, false)
		gs.defeat_progress[loser_id] = {"zero_provinces_turns": VictoryManager.ELIMINATION_TURNS_REQUIRED}
		for province: Province in gs.province_graph.provinces_with_owner(loser_id):
			province.change_owner("islam")
		VictoryManager.new().check(gs)
		assert_ne(gs.get_religion(loser_id).defeated_at_turn, -1)
		assert_eq(sm.supporters(war, EAST), [] as Array[String], loser_id)
		assert_eq(sm.supporters(war, SLAVS), [COPTS] as Array[String], "druga strona ma wsparcie dalej")
