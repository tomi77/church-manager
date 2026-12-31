extends GutTest

# Spec 23, etap 9c-1: dane dla gracza (siła armii, zmiany zaufania, odliczanie porażki i końca gry).
# Zasady się nie zmieniają: te testy sprawdzają, że odczyty zgadzają się z tym, co liczy silnik.

const GameStateScript := preload("res://scripts/engine/GameState.gd")

# Bez dyplomacji, wojen i kataklizmów z inicjatywy NPC.
class QuietAI extends AIManager:
	func should_strike_disaster() -> bool:
		return false
	func should_pray_grace() -> bool:
		return false

func _state(player_id: String = "islam") -> Node:
	var gs: Node = GameStateScript.new()
	gs.initialize(player_id, ReligionLoader.load_from_file("res://data/religions_historical.json"),
		ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json"))
	add_child_autofree(gs)
	return gs

func _turns() -> TurnManager:
	var turns := TurnManager.new()
	turns.set_ai_override(QuietAI.new())
	return turns

# ---------- siła armii ----------

func _war(attacker_id: String, defender_id: String) -> War:
	var war := War.new()
	war.attacker_id = attacker_id
	war.defender_id = defender_id
	return war

func test_army_breakdown_equals_war_strength_without_bonuses_of_the_war() -> void:
	var state := _state()
	var wm := WarManager.new()
	for religion: Religion in state.all_religions():
		religion.war_weariness = 70.0
		religion.army_bonus_until = state.current_turn + 2
		# Obrońca bez prowincji docelowej: ani powodu wojny, ani terenu, ani nieopłaconego kosztu.
		var war := _war("nobody", religion.id)
		var parts := wm.army_breakdown(religion, state)
		assert_eq(parts["total"], wm.compute_army_strength(religion, null, war, state), religion.id)

func test_army_breakdown_parts_sum_to_total() -> void:
	var state := _state()
	var religion: Religion = state.get_player_religion()
	religion.war_weariness = 70.0
	religion.army_bonus_until = state.current_turn + 2
	religion.prestige = 140
	var parts := WarManager.new().army_breakdown(religion, state)
	assert_almost_eq(parts["population"] + parts["prestige"] + parts["doctrine"] + parts["weariness"]
		+ parts["bonus"], parts["total"] as float, 0.001)
	assert_lt(parts["weariness"], 0.0)
	assert_gt(parts["bonus"], 0.0)
	var population := 0
	for province: Province in state.province_graph.provinces_with_owner(religion.id):
		population += province.population
	assert_almost_eq(parts["population"], population * WarManager.BASE_POPULATION_FACTOR, 0.001)

# ---------- zmiany zaufania ----------

func _relation(state: Node, a: String, b: String, trust: float) -> RelationState:
	var rel := DiplomacyManager.new().get_or_create_relation(state, a, b)
	rel.theological_trust = trust
	rel.military_tension = 0.0
	return rel

func _assert_change(rel: RelationState, amount: float, reason: String, actor: String, turn: int) -> void:
	assert_almost_eq(rel.last_trust_change, amount, 0.001)
	assert_eq(rel.last_trust_reason, reason)
	assert_eq(rel.last_trust_actor_id, actor)
	assert_eq(rel.last_trust_turn, turn)

func test_new_relation_has_no_trust_change() -> void:
	_assert_change(RelationState.new(), 0.0, "", "", -1)

func test_zero_change_records_nothing() -> void:
	var rel := RelationState.new()
	assert_eq(rel.change_trust(-10.0, "interdict", "islam", 3), 0.0)
	_assert_change(rel, 0.0, "", "", -1)

func test_interdict_records_the_real_drop_and_puts_it_in_the_event() -> void:
	var state := _state()
	state.current_turn = 7
	var rel := _relation(state, "islam", "zoroastrianism", 6.0)	# obcięcie do zera
	state.get_player_religion().prestige = 500
	assert_true(DiplomacyManager.new().proclaim_interdict(state, "islam", "zoroastrianism"))
	_assert_change(rel, -6.0, "interdict", "islam", 7)
	var event: Dictionary = state.turn_events.filter(
		func(e: Dictionary) -> bool: return e["kind"] == "interdict")[0]
	assert_eq(event["amount"], -6)

func test_council_records_the_gain() -> void:
	var state := _state()
	var player: Religion = state.get_player_religion()
	player.prestige = 500
	var rel := _relation(state, "islam", "eastern_christianity", 90.0)
	state.get_religion("eastern_christianity").axes["C"] = 80.0
	player.axes["C"] = 80.0
	var dm := DiplomacyManager.new()
	var axis := ""
	for candidate: String in ["A", "B", "C", "D"]:
		if dm.council_block_reason(state, "islam", "eastern_christianity", candidate) == "":
			axis = candidate
			break
	assert_ne(axis, "", "potrzebna oś, na której sobór jest możliwy")
	assert_true(dm.ecumenical_council(state, "islam", "eastern_christianity", axis))
	_assert_change(rel, minf(10.0, dm.council_trust_gain(player)), "council", "islam", 1)

func test_missionaries_record_the_gain() -> void:
	var state := _state()
	var player: Religion = state.get_player_religion()
	player.prestige = 500
	player.axes["C"] = 80.0
	var rel := _relation(state, "islam", "eastern_christianity", 50.0)
	var gain := DiplomacyManager.MISSIONARIES_TRUST_GAIN * DoctrineEffects.new().trust_factor(player)
	assert_true(DiplomacyManager.new().send_missionaries(state, "islam", "eastern_christianity"))
	_assert_change(rel, gain, "missionaries", "islam", 1)

func test_legate_records_the_gain() -> void:
	var state := _state("western_christianity")
	var player: Religion = state.get_player_religion()
	player.prestige = 500
	var rel := _relation(state, "western_christianity", "islam", 100.0 - OwnActionManager.LEGATE_TRUST + 4.0)
	assert_true(OwnActionManager.new().use(state, player, "islam"))
	_assert_change(rel, OwnActionManager.LEGATE_TRUST - 4.0, "legate", "western_christianity", 1)

func test_drift_and_comrade_trust_record_nothing() -> void:
	var state := _state()
	var rel := _relation(state, "islam", "eastern_christianity", 0.0)
	_turns().process_turn(state)
	assert_gt(rel.theological_trust, 0.0, "dryf powinien ruszyć zaufanie")
	_assert_change(rel, 0.0, "", "", -1)

# ---------- frakcje ----------

func test_tension_rises_exactly_when_doctrine_provokes() -> void:
	var state := _state()
	var religion: Religion = state.get_player_religion()
	for faction: Faction in religion.factions:
		assert_false(TurnManager.raises_tension(religion.opposed_shift(faction)))
	var faction: Faction = religion.factions[0]
	var pref: Dictionary = faction.axis_preferences[0]
	religion.shift_axis(pref["axis"], -10.0 * pref["direction"])
	assert_true(TurnManager.raises_tension(religion.opposed_shift(faction)))
	assert_gt(TurnManager.next_tension(religion, faction), faction.tension)

# ---------- porażka i limit tur ----------

func _lose_all_lands(state: Node) -> void:
	for province: Province in state.province_graph.provinces_with_owner(state.player_religion_id):
		province.owner = "zoroastrianism"

# Zapowiedziana liczba tur to dokładnie liczba zakończeń tury do porażki.
func _assert_defeat_after_countdown(state: Node, reason: String) -> void:
	var vm := VictoryManager.new()
	var player: Religion = state.get_player_religion()
	var warnings := vm.defeat_countdowns(state, player)
	assert_eq(warnings.size(), 1)
	assert_eq(warnings[0]["reason"], reason)
	var left: int = warnings[0]["turns_left"]
	for i in left:
		assert_eq(player.defeated_at_turn, -1, "za wcześnie, po %d turach z %d" % [i, left])
		assert_eq(vm.defeat_countdowns(state, player)[0]["turns_left"], left - i)
		_turns().process_turn(state)
	assert_eq(player.defeated_reason, reason)
	assert_eq(vm.defeat_countdowns(state, player), [] as Array[Dictionary])

func test_elimination_countdown_matches_the_defeat() -> void:
	var state := _state()
	_lose_all_lands(state)
	assert_eq(VictoryManager.new().defeat_countdowns(state, state.get_player_religion())[0]["turns_left"],
		VictoryManager.ELIMINATION_TURNS_REQUIRED)
	_assert_defeat_after_countdown(state, "elimination")

func test_elimination_countdown_in_the_middle_of_counting() -> void:
	var state := _state()
	_turns().process_turn(state)
	_lose_all_lands(state)
	_turns().process_turn(state)
	_assert_defeat_after_countdown(state, "elimination")

func test_vassalage_countdown_matches_the_defeat() -> void:
	var state := _state()
	# Patron, który nie zwolni wasala ani nie przegra przed końcem odliczania.
	state.get_player_religion().suzerain_id = "eastern_christianity"
	_assert_defeat_after_countdown(state, "long_vassalage")

func test_no_countdown_in_a_safe_game() -> void:
	var state := _state()
	assert_eq(VictoryManager.new().defeat_countdowns(state, state.get_player_religion()), [] as Array[Dictionary])

func test_a_defeat_the_turn_limit_comes_first_is_not_announced() -> void:
	var state := _state()
	state.current_turn = VictoryManager.TURN_LIMIT - VictoryManager.VASSAL_DEFEAT_TURNS_REQUIRED + 1
	state.get_player_religion().suzerain_id = "eastern_christianity"
	assert_eq(VictoryManager.new().defeat_countdowns(state, state.get_player_religion()), [] as Array[Dictionary])

# check ustala porażki przed limitem, więc porażka w tej samej turze jest prawdziwa.
func test_a_defeat_on_the_last_turn_is_announced_and_happens() -> void:
	var state := _state()
	state.current_turn = VictoryManager.TURN_LIMIT - VictoryManager.ELIMINATION_TURNS_REQUIRED
	_lose_all_lands(state)
	assert_eq(VictoryManager.new().turns_to_limit(state), VictoryManager.ELIMINATION_TURNS_REQUIRED)
	_assert_defeat_after_countdown(state, "elimination")

func test_only_the_nearer_defeat_is_announced() -> void:
	var state := _state()
	_lose_all_lands(state)
	state.get_player_religion().suzerain_id = "eastern_christianity"
	_assert_defeat_after_countdown(state, "elimination")

func test_nearer_vassalage_hides_the_elimination() -> void:
	var state := _state()
	_lose_all_lands(state)
	var player: Religion = state.get_player_religion()
	player.suzerain_id = "eastern_christianity"
	player.ever_owned_province = true
	state.defeat_progress[player.id] = {"vassalage_turns": VictoryManager.VASSAL_DEFEAT_TURNS_REQUIRED - 1}
	_assert_defeat_after_countdown(state, "long_vassalage")

func test_turns_to_limit_matches_the_end_of_the_game() -> void:
	var state := _state()
	state.current_turn = VictoryManager.TURN_LIMIT - 3
	var left := VictoryManager.new().turns_to_limit(state)
	assert_eq(left, 3)
	for i in left:
		assert_null(state.game_outcome, "za wcześnie, po %d turach" % i)
		_turns().process_turn(state)
	assert_eq(state.game_outcome.reason, "turn_limit")

func test_rank_follows_the_ranking() -> void:
	var state := _state()
	var vm := VictoryManager.new()
	for religion: Religion in state.all_religions():
		religion.prestige = 100
	state.get_player_religion().prestige = 90
	var ranking := vm.compute_ranking(state)
	assert_eq(vm.rank_of(state, "islam"), ranking.size())
	state.get_player_religion().prestige = 101
	assert_eq(vm.rank_of(state, "islam"), 1)
