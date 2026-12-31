extends GutTest

# Ziarno wyznacza całą partię: na tym opierają się pomiary balansu (tools/balance) i odtwarzanie błędów.

const GameStateScript := preload("res://scripts/engine/GameState.gd")
const TURNS := 40

func _play(game_seed: int) -> String:
	seed(game_seed)
	var state: Node = autofree(GameStateScript.new())
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	state.initialize("islam", ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	RelationLoader.apply_from_file(state, "res://data/relations_historical.json")
	for i in TURNS:
		TurnManager.new().process_turn(state)
	return var_to_str(SaveManager.new().to_data(state))

func test_the_same_seed_gives_the_same_game() -> void:
	var first := _play(11)
	assert_true(_play(11) == first, "to samo ziarno")
	assert_false(_play(12) == first, "inne ziarno")
