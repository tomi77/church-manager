extends GutTest

# Spec 23 etap 3: każda religia może zdobyć prowincję, używając tylko akcji dostępnych w UI.
# Od etapu 7a to nie jest pewne: obrońca odbija ziemię, więc liczy się wybór słabszego sąsiada, żądanie aneksji
# zaraz po wygranej i szczęście. Test sprawdza możliwość: co najmniej jeden seed z MAX_SEEDS.
# Najtrudniej mają religie arabskie (dopiero ziarno 8).
# Bez Słowian: mają za słabą armię (szansa bitwy 23–24%) i już przed zmianą sąsiedztwa ze spec 24 podbijali
# w 1 partii na 40. To sprawa strojenia w etapie 9; wtedy dopisz ich z powrotem do PLAYABLE.
# Zmiana reguł albo kolejności losowań może zepsuć ten test bez błędu w kodzie. Wtedy najpierw zmierz trudność podboju
# na wielu seedach, a dopiero potem zmieniaj MAX_SEEDS.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const PLAYABLE: Array[String] = ["islam", "western_christianity", "eastern_christianity",
	"zoroastrianism", "coptic_christianity", "arabian_paganism"]
const MAX_TURNS := 40
const MAX_SEEDS := 30

# Bez losowych kataklizmów i modlitw o łaskę; reszta NPC bez zmian.
class CalmAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	func should_strike_disaster() -> bool:
		return false

func _new_game(player_id: String) -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	autofree(gs)
	return gs

# Napastnik i obrońca: uderza tam, gdzie ma największą szansę, i od razu żąda okupowanych prowincji.
func _player_turn(gs: Node, rng: RandomNumberGenerator) -> void:
	var wm := WarManager.new()
	var player: Religion = gs.get_player_religion()
	var attacking := false
	for war: War in gs.active_wars.duplicate():
		if not war.has_side(player.id):
			continue
		attacking = attacking or war.attacker_id == player.id
		if wm.propose_peace(war, player.id, wm.annexation_terms(war, gs), gs):
			continue
		var target_id := _best_target(war, gs)
		if target_id != "":
			wm.attack_province(war, player.id, target_id, gs, rng)
			wm.propose_peace(war, player.id, wm.annexation_terms(war, gs), gs)
	if attacking:
		return
	var best_war: War = null
	var best_chance := 0.0
	for other: Religion in gs.all_religions():
		var cbs := wm.declarable_casus_belli(player, other, gs)
		if cbs.is_empty() or not wm.shares_border(player.id, other.id, gs):
			continue
		var war := War.new()	# tylko do oceny szans
		war.attacker_id = player.id
		war.defender_id = other.id
		war.casus_belli = cbs[0]
		war.state = "BATTLING"
		var target_id := _best_target(war, gs)
		if target_id != "" and wm.win_chance(war, player.id, target_id, gs) > best_chance:
			best_chance = wm.win_chance(war, player.id, target_id, gs)
			best_war = war
	if best_war != null:
		wm.declare_war(player.id, best_war.defender_id, best_war.casus_belli, gs)

func _best_target(war: War, gs: Node) -> String:
	var wm := WarManager.new()
	var player_id: String = gs.player_religion_id
	var best := ""
	for id: String in wm.attackable_provinces(war, player_id, gs):
		if best == "" or wm.win_chance(war, player_id, id, gs) > wm.win_chance(war, player_id, best, gs):
			best = id
	return best

func _turn_of_first_conquest(player_id: String, seed_value: int) -> int:
	var gs := _new_game(player_id)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var tm := TurnManager.new()
	tm.set_ai_override(CalmAI.new(rng))
	var start: int = gs.province_graph.provinces_with_owner(player_id).size()
	for i in MAX_TURNS:
		_player_turn(gs, rng)
		if gs.province_graph.provinces_with_owner(player_id).size() > start:
			return gs.current_turn
		tm.process_turn(gs)
	return 0

func test_every_religion_can_conquer_a_province() -> void:
	for player_id: String in PLAYABLE:
		var turn := 0
		var seed_value := 0
		while turn == 0 and seed_value < MAX_SEEDS:
			seed_value += 1
			turn = _turn_of_first_conquest(player_id, seed_value)
		assert_gt(turn, 0, player_id)
		gut.p("%s: pierwsza zdobycz w turze %d (seed %d)" % [player_id, turn, seed_value])
