extends GutTest

# Spec 23 etap 7b: NPC zwołuje koalicje i przed wojną liczy wsparcie obrońcy.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const SLAVS := "slavic_paganism"
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const COPTS := "coptic_christianity"
const ISLAM := "islam"

var wm := WarManager.new()
var dm := DiplomacyManager.new()
var cm := CoalitionManager.new()
var sm := SupportManager.new()

class QuietAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	func should_strike_disaster() -> bool:
		return false
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false
	func should_preach(_religion: Religion) -> bool:
		return false
	func should_attack_in_war(_striker: Religion, _war: War) -> bool:
		return false
	func choose_war_target(_state: Node, _attacker: Religion, _only_id: String = "") -> Dictionary:
		return {}
	func should_interdict() -> bool:
		return false
	func should_start_diplomacy() -> bool:
		return false
	func should_call_coalition() -> bool:
		return true

# Cel to Słowianie, potępieni interdyktem.
func _state(player_id: String = ISLAM) -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	for religion: Religion in gs.all_religions():
		religion.prestige = 100
	gs.get_religion(SLAVS).condemned_until = 100
	_tense(gs, EAST, 60.0)
	_tense(gs, COPTS, 45.0)
	return gs

func _tense(gs: Node, id: String, tension: float) -> void:
	dm.get_or_create_relation(gs, id, SLAVS).military_tension = tension

func _turn(gs: Node, ai: AIManager = QuietAI.new()) -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(ai)
	tm.process_turn(gs)

func _target(gs: Node, id: String) -> String:
	return AIManager.new().choose_coalition_target(gs, gs.get_religion(id))

func test_an_npc_convenes_against_the_target_with_the_highest_tension() -> void:
	var gs := _state()
	assert_eq(_target(gs, EAST), SLAVS)
	gs.get_religion(WEST).condemned_until = 100
	dm.get_or_create_relation(gs, EAST, WEST).military_tension = 70.0
	dm.get_or_create_relation(gs, COPTS, WEST).military_tension = 45.0
	assert_eq(_target(gs, EAST), WEST)
	_turn(gs)
	assert_eq(cm.find_against(gs, WEST).convener_id, EAST)

func test_what_stops_an_npc() -> void:
	for why: String in ["tension", "prestige", "reason", "nobody", "chance"]:
		var gs := _state()
		match why:
			"tension": _tense(gs, EAST, AIManager.AI_COALITION_TENSION - 1.0)
			"prestige": gs.get_religion(EAST).prestige = AIManager.AI_COALITION_MIN_PRESTIGE - 1
			"reason": gs.get_religion(SLAVS).condemned_until = 0
			"nobody": _tense(gs, COPTS, 0.0)
		if why == "chance":
			var rng := RandomNumberGenerator.new()
			rng.seed = 1
			var ai := AIManager.new(rng)
			var calls := 0
			for i in 1000:
				calls += int(ai.should_call_coalition())
			assert_between(calls, 150, 250, "20% na turę")
		else:
			assert_eq(_target(gs, EAST), "", why)

# Koalicja przeciw graczowi (Słowianie) dopiero po okresie ochronnym albo po prowokacji.
func test_the_player_is_protected_during_the_grace_period() -> void:
	for row: Array in [[TurnManager.NPC_GRACE_TURNS, false, false], [TurnManager.NPC_GRACE_TURNS, true, true],
			[TurnManager.NPC_GRACE_TURNS + 1, false, true]]:
		var gs := _state(SLAVS)
		gs.current_turn = row[0]
		if row[1]:
			gs.provoked_by_player[EAST] = true
		_turn(gs)
		assert_eq(cm.find_against(gs, SLAVS) != null, row[2], str(row))

func test_npcs_convene_against_each_other_from_the_first_turn() -> void:
	var gs := _state()
	_turn(gs)
	assert_not_null(cm.find_against(gs, SLAVS))

# === Zaproszenie gracza ===

# Gracz to Koptowie: poza nim chętny bywa tylko Zachód.
func test_the_player_joins_a_coalition_that_already_works() -> void:
	var gs := _state(COPTS)
	_tense(gs, WEST, 45.0)
	assert_true(cm.convene(gs, EAST, SLAVS))
	var coalition := cm.find_against(gs, SLAVS)
	assert_eq(coalition.members, [EAST, WEST] as Array[String])
	var offer: Dictionary = gs.pending_coalition_invites[0]
	assert_eq(offer, {"from_id": EAST, "target_id": SLAVS})
	assert_true(cm.answer_invite(gs, offer, true))
	assert_has(coalition.members, COPTS)
	assert_eq(gs.pending_coalition_invites.size(), 0)
	assert_false(cm.answer_invite(gs, offer, true), "drugi raz nic")
	assert_eq(coalition.members.count(COPTS), 1)

# Bizancjum pyta gracza, a zanim ten odpowie, koalicję z Bizancjum zwołuje zmęczony Zachód, który walczy z celem.
func test_an_invite_survives_when_a_partner_convenes_first() -> void:
	for inviter_stays: bool in [true, false]:
		var gs := _state(COPTS)
		assert_true(cm.convene(gs, EAST, SLAVS))
		var offer: Dictionary = gs.pending_coalition_invites[0]
		assert_null(cm.find_against(gs, SLAVS))
		var war := War.new()
		war.attacker_id = SLAVS
		war.defender_id = WEST
		war.state = "BATTLING"
		gs.active_wars.append(war)
		gs.get_religion(WEST).war_weariness = SupportManager.WEARINESS_LIMIT
		_tense(gs, WEST, 60.0)
		assert_true(cm.convene(gs, WEST, SLAVS))
		var coalition := cm.find_against(gs, SLAVS)
		assert_eq(coalition.members, [WEST, EAST] as Array[String])
		if not inviter_stays:
			coalition.members = [WEST, ISLAM]
		assert_eq(cm.is_invite_valid(gs, offer), inviter_stays)
		assert_eq(cm.answer_invite(gs, offer, true), inviter_stays)
		assert_eq(COPTS in coalition.members, inviter_stays)

func test_with_only_the_player_willing_the_coalition_waits_for_the_answer() -> void:
	for accept: bool in [true, false]:
		var gs := _state(COPTS)
		assert_true(cm.convene(gs, EAST, SLAVS))
		assert_null(cm.find_against(gs, SLAVS))
		assert_eq(gs.get_religion(EAST).prestige, 100, "płaci dopiero po zgodzie")
		assert_eq(cm.answer_invite(gs, gs.pending_coalition_invites[0], accept), accept)
		assert_eq(cm.find_against(gs, SLAVS) != null, accept)
		assert_eq(gs.get_religion(EAST).prestige, 80 if accept else 100)

func test_nobody_asks_the_player_about_the_same_target_again_for_ten_turns() -> void:
	var gs := _state(COPTS)
	assert_true(cm.convene(gs, EAST, SLAVS))
	cm.answer_invite(gs, gs.pending_coalition_invites[0], false)
	assert_eq(cm.block_reason(gs, EAST, SLAVS), "nobody")
	gs.current_turn += CoalitionManager.INVITE_INTERVAL_TURNS - 1
	assert_eq(cm.block_reason(gs, EAST, SLAVS), "nobody")
	gs.current_turn += 1
	assert_eq(cm.block_reason(gs, EAST, SLAVS), "")

func test_a_tired_player_is_not_invited() -> void:
	var gs := _state(COPTS)
	gs.get_religion(COPTS).war_weariness = SupportManager.WEARINESS_LIMIT
	assert_eq(cm.block_reason(gs, EAST, SLAVS), "nobody")

func test_an_outdated_invite_does_nothing() -> void:
	for how: String in ["reason", "prestige", "tension", "defeat", "game_over", "end_turn"]:
		var gs := _state(COPTS)
		assert_true(cm.convene(gs, EAST, SLAVS))
		var offer: Dictionary = gs.pending_coalition_invites[0]
		match how:
			"reason": gs.get_religion(SLAVS).condemned_until = 0
			"prestige": gs.get_religion(EAST).prestige = 0
			"tension": _tense(gs, COPTS, 0.0)
			"defeat": gs.get_religion(COPTS).defeated_at_turn = 1
			"game_over": gs.game_outcome = GameOutcome.new()
			"end_turn":
				gs.get_religion(SLAVS).condemned_until = 0
				_turn(gs)
				assert_eq(gs.pending_coalition_invites.size(), 0)
		assert_false(cm.is_invite_valid(gs, offer), how)
		assert_false(cm.answer_invite(gs, offer, true), how)
		assert_null(cm.find_against(gs, SLAVS), how)
		assert_eq(gs.get_religion(COPTS).prestige >= 100, true, "bez kary: " + how)

# Działająca koalicja żyje jeszcze kilka tur po zniknięciu powodu, ale nikogo już do niej nie zaprasza.
func _assert_invite_expired(gs: Node) -> void:
	var coalition := cm.find_against(gs, SLAVS)
	assert_eq(cm.reason(gs, SLAVS), "")
	var offer: Dictionary = gs.pending_coalition_invites[0]
	var prestige: int = gs.get_religion(COPTS).prestige
	assert_false(cm.is_invite_valid(gs, offer))
	assert_false(cm.answer_invite(gs, offer, true))
	assert_does_not_have(coalition.members, COPTS)
	assert_eq(gs.get_religion(COPTS).prestige, prestige)

func test_an_invite_to_a_working_coalition_expires_with_its_reason() -> void:
	var gs := _state(COPTS)
	_tense(gs, WEST, 45.0)
	assert_true(cm.convene(gs, EAST, SLAVS))
	gs.get_religion(SLAVS).condemned_until = 0
	_assert_invite_expired(gs)

func test_an_invite_expires_when_the_reason_runs_out_at_the_end_of_the_turn() -> void:
	var gs := _state(COPTS)
	_tense(gs, WEST, 45.0)
	gs.get_religion(SLAVS).condemned_until = gs.current_turn + 1
	_turn(gs)
	_assert_invite_expired(gs)

# === Prognoza przed wojną ===

func _ally(gs: Node, a: String, b: String) -> void:
	dm.get_or_create_relation(gs, a, b).alliance_active = true

func test_the_forecast_matches_the_war_and_changes_nothing() -> void:
	for cb: String in ["border_dispute", "rewanz"]:	# różny koszt i premia
		_assert_forecast_matches(cb)

func _assert_forecast_matches(cb: String) -> void:
	var gs := _state()
	gs.get_religion(SLAVS).prestige = 40
	gs.get_religion(SLAVS).interdict_grievance_from_id = EAST
	gs.get_religion(SLAVS).interdict_grievance_until = gs.current_turn + 5
	_ally(gs, WEST, EAST)
	_ally(gs, COPTS, EAST)
	gs.get_religion(COPTS).war_weariness = SupportManager.WEARINESS_LIMIT	# odmówi
	var relations: int = gs.relations.size()
	var forecast := sm.forecast(gs, SLAVS, EAST, cb)
	assert_eq(sm.supporters(forecast, EAST), [WEST] as Array[String])
	assert_eq(gs.get_religion(SLAVS).prestige, 40)
	assert_eq(gs.active_wars.size(), 0)
	assert_eq(gs.relations.size(), relations)
	assert_eq(gs.turn_events, [] as Array[Dictionary])
	assert_eq(gs.pending_support_calls.size(), 0)
	var chance := wm.win_chance(forecast, SLAVS, "tracja", gs)
	var war := wm.declare_war(SLAVS, EAST, cb, gs)
	assert_eq(sm.supporters(war, EAST), sm.supporters(forecast, EAST))
	assert_lt(gs.get_religion(SLAVS).prestige, 40, "koszt zapłacony")
	assert_almost_eq(wm.win_chance(war, SLAVS, "tracja", gs), chance, 0.0001, cb)

func test_the_forecast_counts_the_coalition_on_both_sides() -> void:
	for east_attacks: bool in [true, false]:
		var gs := _state()
		assert_true(cm.convene(gs, EAST, SLAVS))
		var attacker_id := EAST if east_attacks else SLAVS
		var defender_id := SLAVS if east_attacks else EAST
		var forecast := sm.forecast(gs, attacker_id, defender_id, "border_dispute")
		assert_eq(sm.supporters(forecast, EAST), [COPTS] as Array[String])
		var war := wm.declare_war(attacker_id, defender_id, "border_dispute", gs)
		assert_eq(sm.supporters(war, EAST), sm.supporters(forecast, EAST))
		assert_eq(sm.supporters(war, SLAVS), sm.supporters(forecast, SLAVS))

# Gracz sam decyduje, więc liczymy na niego zawsze, gdy może pomóc; więź z napastnikiem mu nie przeszkadza.
func test_the_forecast_counts_on_the_player_unless_it_is_tired() -> void:
	for how: String in ["ally", "bond", "tired"]:
		var gs := _state(WEST)
		_ally(gs, WEST, EAST)
		if how == "bond":
			_ally(gs, WEST, SLAVS)
		elif how == "tired":
			gs.get_religion(WEST).war_weariness = SupportManager.WEARINESS_LIMIT
		var expected: Array[String] = []
		if how != "tired":
			expected = [WEST]
		assert_eq(sm.supporters(sm.forecast(gs, SLAVS, EAST, "border_dispute"), EAST), expected, how)

func test_an_npc_gives_up_a_war_it_would_lose_because_of_the_support() -> void:
	var gs := _state()
	gs.get_religion(SLAVS).condemned_until = 0
	_tense(gs, EAST, 80.0)
	var slavs: Religion = gs.get_religion(SLAVS)
	var east: Religion = gs.get_religion(EAST)
	east.prestige = 0
	var chance := 1.0
	for i in 1000:
		chance = AIManager.best_attack_chance(sm.forecast(gs, SLAVS, EAST, "border_dispute"), gs)
		if chance <= 0.40:
			break
		east.prestige += 5
	assert_between(chance, AIManager.AI_WAR_MIN_WIN_CHANCE, 0.40)
	assert_true(AIManager.new().should_declare_war(slavs, east, gs))
	_ally(gs, WEST, EAST)
	gs.get_religion(WEST).prestige = 1000
	assert_lt(AIManager.best_attack_chance(sm.forecast(gs, SLAVS, EAST, "border_dispute"), gs),
		AIManager.AI_WAR_MIN_WIN_CHANCE)
	assert_false(AIManager.new().should_declare_war(slavs, east, gs))

func test_the_check_uses_no_dice() -> void:
	var gs := _state()
	_tense(gs, EAST, 80.0)
	assert_false(wm.declarable_casus_belli(gs.get_religion(SLAVS), gs.get_religion(EAST), gs).is_empty(), "dochodzi do oceny szans")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var before := rng.state
	AIManager.new(rng).should_declare_war(gs.get_religion(SLAVS), gs.get_religion(EAST), gs)
	assert_eq(rng.state, before)
