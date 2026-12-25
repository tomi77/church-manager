extends GutTest

# Spec 23 etap 5a: kaznodzieje, nawrócenie i obrona.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const EAST := "eastern_christianity"
const WEST := "western_christianity"

var pm: PreacherManager

func before_each() -> void:
	pm = PreacherManager.new()

func _state(player_id: String) -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	return gs

func _province(gs: Node, id: String) -> Province:
	return gs.province_graph.get_province(id)

func _tension(gs: Node, a: String, b: String) -> float:
	return DiplomacyManager.new().get_or_create_relation(gs, a, b).military_tension

func _advance(gs: Node) -> void:
	pm.process(gs)

# === Wysyłanie ===

func test_dispatch_costs_prestige_and_raises_tension() -> void:
	var gs := _state(WEST)
	var player: Religion = gs.get_player_religion()
	player.prestige = 50
	assert_true(pm.dispatch(gs, WEST, "karthago"))
	assert_eq(player.prestige, 30)
	assert_eq(_tension(gs, WEST, EAST), 10.0)
	var mission := pm.mission_of(gs, WEST, "karthago")
	assert_eq(mission.turns_remaining, 6)
	assert_eq(gs.provoked_by_player, {EAST: true}, "właściciel może odpowiedzieć przed turą 21")
	assert_false(pm.dispatch(gs, WEST, "karthago"), "druga misja w tej samej prowincji")
	assert_eq(player.prestige, 30, "odmowa nic nie kosztuje")

func test_gate_names_every_reason() -> void:
	var gs := _state(WEST)
	var player: Religion = gs.get_player_religion()
	assert_eq(pm.block_reason(gs, WEST, "karthago"), "", "zaufanie 0 nie przeszkadza")
	assert_eq(pm.block_reason(gs, WEST, "atlantis"), "invalid")
	assert_eq(pm.block_reason(gs, WEST, "rzym"), "own")
	assert_eq(pm.block_reason(gs, WEST, "tracja"), "not_adjacent")
	player.prestige = 19
	assert_eq(pm.block_reason(gs, WEST, "karthago"), "prestige")
	var rel := DiplomacyManager.new().get_or_create_relation(gs, WEST, EAST)
	rel.alliance_active = true
	assert_eq(pm.block_reason(gs, WEST, "karthago"), "alliance")
	rel.alliance_active = false
	var war := War.new()
	war.attacker_id = EAST
	war.defender_id = WEST
	gs.active_wars.append(war)
	assert_eq(pm.block_reason(gs, WEST, "karthago"), "at_war")
	player.defeated_at_turn = 3
	assert_eq(pm.block_reason(gs, WEST, "karthago"), "game_over")
	# Islam ma jedną prowincję.
	assert_eq(pm.block_reason(gs, EAST, "mezopotamia"), "last_province")

func test_player_has_two_missions_and_an_npc_one() -> void:
	var gs := _state(EAST)
	gs.get_player_religion().prestige = 200
	assert_true(pm.dispatch(gs, EAST, "egipt"))
	assert_true(pm.dispatch(gs, EAST, "aleksandria"))
	assert_eq(pm.block_reason(gs, EAST, "mekka"), "limit")
	gs.get_religion("coptic_christianity").prestige = 200
	assert_true(pm.dispatch(gs, "coptic_christianity", "libia"))
	assert_eq(pm.block_reason(gs, "coptic_christianity", "jemen"), "limit")

# === Presja ===

func test_mission_adds_8_for_6_turns_also_above_the_passive_cap() -> void:
	var gs := _state(WEST)
	assert_true(pm.dispatch(gs, WEST, "karthago"))
	var karthago := _province(gs, "karthago")
	for turn in range(1, 7):
		_advance(gs)
		assert_eq(karthago.get_pressure(WEST), 20.0 + 8.0 * turn)
	assert_eq(gs.preacher_missions.size(), 0)
	_advance(gs)
	assert_eq(karthago.get_pressure(WEST), 66.0, "bez misji spada o 2")

func test_pressure_without_a_mission_falls_to_50_and_stays() -> void:
	var gs := _state(WEST)
	var karthago := _province(gs, "karthago")
	karthago.pressure[WEST] = 53.0
	for expected: float in [51.0, 50.0, 50.0]:
		_advance(gs)
		assert_eq(karthago.get_pressure(WEST), expected)
	assert_eq(karthago.get_pressure(EAST), 55.0, "presja właściciela nie spada")

func test_mission_ends_when_the_sender_owns_the_province_or_is_defeated() -> void:
	var gs := _state(WEST)
	assert_true(pm.dispatch(gs, WEST, "karthago"))
	_province(gs, "karthago").change_owner(WEST)
	_advance(gs)
	assert_eq(gs.preacher_missions.size(), 0)
	var other := _state(WEST)
	assert_true(pm.dispatch(other, WEST, "karthago"))
	other.get_player_religion().defeated_at_turn = 1
	_advance(other)
	assert_eq(other.preacher_missions.size(), 0)
	assert_eq(_province(other, "karthago").get_pressure(WEST), 20.0)
