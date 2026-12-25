extends GutTest

# Spec 23 etap 3b: „Cytadela Pustelnicza” wymaga wygranej wojny albo zdobytej prowincji. Prawdziwe dane i pełne tury.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const COPTS := "coptic_christianity"
const PEACEFUL_TURNS := 30	# bez warunku wojny cytadela wygrywała w 22. turze

var gs: Node
var tm: TurnManager

# Bierni Koptowie straciliby prowincje cytadeli, a test dotyczy bramki wojny.
class NoPreacherAI extends AIManager:
	func should_preach(_religion: Religion) -> bool:
		return false

func before_each() -> void:
	gs = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(COPTS, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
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

# Wszystkie warunki poza flagą; napięcia frakcji startują z 20.
func _raise_transcendence() -> void:
	gs.get_player_religion().axes["D"] = VictoryManager.COPTIC_AXIS_D_REQUIRED

func test_starting_provinces_do_not_open_the_gate() -> void:
	VictoryManager.new().update_counters(gs)
	assert_false(gs.get_player_religion().homeland_secured)

func test_councils_without_war_do_not_win_and_a_conquest_wins_20_turns_later() -> void:
	_play_peacefully(PEACEFUL_TURNS)
	var copts: Religion = gs.get_player_religion()
	# Bez tych asercji brak wygranej nic by nie znaczył: wszystkie pozostałe warunki są spełnione.
	assert_gte(copts.get_axis("D"), VictoryManager.COPTIC_AXIS_D_REQUIRED)
	assert_lt(copts.most_tense_faction().tension, VictoryManager.COPTIC_FACTION_TENSION_MAX)
	for id: String in [VictoryManager.COPTIC_ALEKSANDRIA_ID, VictoryManager.COPTIC_EGIPT_ID, VictoryManager.COPTIC_ABISYNIA_ID]:
		assert_eq(gs.province_graph.get_province(id).owner, COPTS)
	assert_false(copts.homeland_secured)
	assert_eq(_citadel_turns(), 0, "licznik nie rośnie na zapas")
	assert_null(gs.game_outcome)

	var war := War.new()
	war.attacker_id = COPTS
	war.defender_id = "eastern_christianity"
	war.battles_won = 1
	war.contested_provinces = ["libia"]
	gs.active_wars.append(war)
	var wm := WarManager.new()
	assert_true(wm.conclude_peace(war, wm.annexation_terms(war, gs), gs))
	assert_true(copts.homeland_secured)

	_play_peacefully(VictoryManager.COPTIC_CITADEL_TURNS_REQUIRED - 1)
	assert_eq(_citadel_turns(), VictoryManager.COPTIC_CITADEL_TURNS_REQUIRED - 1)
	assert_null(gs.game_outcome)
	_play_peacefully(1)
	assert_not_null(gs.game_outcome)
	assert_eq(gs.game_outcome.reason, "coptic_citadel")
	assert_eq(gs.game_outcome.winner_id, COPTS)

# Sama reguła „prowincja spoza listy”, bez wojny i record_war_result.
func test_province_outside_the_citadel_opens_the_gate() -> void:
	_raise_transcendence()
	gs.province_graph.get_province("libia").owner = COPTS
	VictoryManager.new().update_counters(gs)
	assert_true(gs.get_player_religion().homeland_secured)
	assert_eq(_citadel_turns(), 1)

func test_defended_war_opens_the_gate() -> void:
	_raise_transcendence()
	VictoryManager.new().update_counters(gs)
	assert_eq(_citadel_turns(), 0, "przed wojną bramka jest zamknięta")
	var war := War.new()
	war.attacker_id = "eastern_christianity"
	war.defender_id = COPTS
	war.battles_lost = 1
	gs.active_wars.append(war)
	WarManager.new().conclude_peace(war, {}, gs)
	VictoryManager.new().update_counters(gs)
	assert_eq(_citadel_turns(), 1)
