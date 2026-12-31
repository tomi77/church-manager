extends GutTest

# Spec 23 etap 9b-2: „Cytadela Pustelnicza” wymaga dwóch prowincji ponad święte trzy. Prawdziwe dane i pełne tury.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const COPTS := "coptic_christianity"
const PEACEFUL_TURNS := 30	# dłużej niż sobory do progu i czas utrzymania razem

var gs: Node
var tm: TurnManager

# Bierni Koptowie straciliby prowincje cytadeli, a test dotyczy brakującej ziemi.
class NoPreacherAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	func should_strike_disaster() -> bool:
		return false
	func should_preach(_religion: Religion) -> bool:
		return false

func before_each() -> void:
	gs = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(COPTS, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	# Kultura Religii Arabskich (etap 9e) też zabrałaby Koptom Abisynię: ziem cytadeli nie dosięga obca presja.
	for id: String in VictoryManager.COPTIC_CITADEL_IDS:
		gs.province_graph.get_province(id).protected_until = 1000
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	tm = TurnManager.new()
	tm.set_ai_override(NoPreacherAI.new(rng))

# Sobory D+ do progu cytadeli i koncesje, bez żadnej wojny.
func _play_peacefully(turns: int) -> void:
	var copts: Religion = gs.get_player_religion()
	for _i in range(turns):
		if copts.get_axis("D") < VictoryManager.COPTIC_AXIS_D_REQUIRED:
			assert_true(DoctrineManager.new().perform(gs, copts, DoctrineManager.ACTION_COUNCIL, "D", 1))
		var worst := copts.most_tense_faction()
		if worst.tension > 40.0:
			SchismManager.new().respond(gs, copts, worst, "concession")
		tm.process_turn(gs)

func _citadel_turns() -> int:
	return gs.victory_progress[COPTS]["coptic_citadel_turns"]

func test_councils_alone_do_not_win_and_two_conquests_win_after_the_hold_time() -> void:
	_play_peacefully(PEACEFUL_TURNS)
	var copts: Religion = gs.get_player_religion()
	# Bez tych asercji brak wygranej nic by nie znaczył: wszystkie pozostałe warunki są spełnione.
	assert_gte(copts.get_axis("D"), VictoryManager.COPTIC_AXIS_D_REQUIRED)
	assert_lt(copts.most_tense_faction().tension, VictoryManager.COPTIC_FACTION_TENSION_MAX)
	for id: String in VictoryManager.COPTIC_CITADEL_IDS:
		assert_eq(gs.province_graph.get_province(id).owner, COPTS)
	assert_eq(_citadel_turns(), 0, "licznik nie rośnie na zapas")
	assert_null(gs.game_outcome)

	var war := War.new()
	war.attacker_id = COPTS
	war.defender_id = "eastern_christianity"
	war.battles_won = 1
	war.contested_provinces = ["libia", "karthago"]
	gs.active_wars.append(war)
	var wm := WarManager.new()
	assert_true(wm.conclude_peace(war, wm.annexation_terms(war, gs), gs))
	assert_eq(gs.province_graph.provinces_with_owner(COPTS).size(), VictoryManager.COPTIC_PROVINCES_REQUIRED)

	_play_peacefully(VictoryManager.UNIQUE_VICTORY_TURNS_REQUIRED - 1)
	assert_eq(_citadel_turns(), VictoryManager.UNIQUE_VICTORY_TURNS_REQUIRED - 1)
	assert_null(gs.game_outcome)
	_play_peacefully(1)
	assert_not_null(gs.game_outcome)
	assert_eq(gs.game_outcome.reason, "coptic_citadel")
	assert_eq(gs.game_outcome.winner_id, COPTS)
