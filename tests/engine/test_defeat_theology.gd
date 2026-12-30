extends GutTest

const GameStateScript := preload("res://scripts/engine/GameState.gd")

# Bez losowych kataklizmów i modlitw o łaskę; reszta NPC bez zmian.
class CalmAI extends AIManager:
	func should_strike_disaster() -> bool:
		return false
	func should_pray_grace() -> bool:
		return false

func _calm_turns() -> TurnManager:
	var turns := TurnManager.new()
	turns.set_ai_override(CalmAI.new())
	return turns

func _state(player_id: String) -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	autofree(gs)
	return gs

# Najniższe zmęczenie, przy którym religia jest wyczerpana (WarManager.is_exhausted).
func _exhaustion_limit() -> float:
	return WarManager.WEARINESS_FORCED_PEACE \
			- WarManager.WEARINESS_PER_TURN * (WarManager.MOBILIZATION_TURNS + 1)

# Atakujący dochodzi do progu klęski w najbliższej turze.
func _collapsing_attacker(gs: Node, attacker_id: String, defender_id: String) -> void:
	var war := War.new()
	war.attacker_id = attacker_id
	war.defender_id = defender_id
	gs.active_wars.append(war)
	gs.get_religion(attacker_id).war_weariness = WarManager.WEARINESS_FORCED_PEACE

func test_npc_does_not_declare_a_war_it_would_lose_by_exhaustion() -> void:
	var gs := _state("islam")
	var slavs: Religion = gs.get_religion("slavic_paganism")
	var east: Religion = gs.get_religion("eastern_christianity")
	DiplomacyManager.new().get_or_create_relation(gs, slavs.id, east.id).military_tension = 80.0
	slavs.prestige = 2000	# dość siły na próg szansy mimo zmęczenia (spec 23, etap 7b)
	var limit := _exhaustion_limit()
	slavs.war_weariness = limit
	assert_false(AIManager.new().should_declare_war(slavs, east, gs))
	slavs.war_weariness = limit - 1.0
	assert_true(AIManager.new().should_declare_war(slavs, east, gs))

func test_nobody_declares_war_on_an_exhausted_defender() -> void:
	var gs := _state("slavic_paganism")
	var wm := WarManager.new()
	var slavs: Religion = gs.get_religion("slavic_paganism")
	var east: Religion = gs.get_religion("eastern_christianity")
	DiplomacyManager.new().get_or_create_relation(gs, slavs.id, east.id).military_tension = 80.0
	slavs.prestige = 2000	# dość siły na próg szansy (spec 23, etap 7b)
	var limit := _exhaustion_limit()
	var prestige := slavs.prestige
	east.war_weariness = limit
	assert_eq(wm.declare_block_reason(slavs.id, east.id, "border_dispute", gs), "defender_exhausted")
	assert_null(wm.declare_war(slavs.id, east.id, "border_dispute", gs))
	assert_eq(slavs.prestige, prestige)
	assert_false(AIManager.new().should_declare_war(slavs, east, gs))
	east.war_weariness = limit - 1.0
	assert_true(AIManager.new().should_declare_war(slavs, east, gs))
	assert_not_null(wm.declare_war(slavs.id, east.id, "border_dispute", gs))

# Bada same klęski z wyczerpania, bez utraty ziemi w kontrataku.
class NoStrikesAI extends AIManager:
	func should_pray_grace() -> bool:
		return false
	func should_strike_disaster() -> bool:
		return false
	func should_attack_in_war(_striker: Religion, _war: War) -> bool:
		return false

# Cała pętla przez silnik tury: wojna, klęska, teologia klęski, próba następnej wojny.
func test_player_cannot_farm_defeats_one_after_another() -> void:
	var gs := _state("islam")
	var wm := WarManager.new()
	var player: Religion = gs.get_player_religion()
	player.axes["D"] = 50.0	# zwykłe tempo zmęczenia
	var turns := TurnManager.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	turns.set_ai_override(NoStrikesAI.new(rng))
	player.war_weariness = _exhaustion_limit() - 1.0
	assert_not_null(wm.declare_war("islam", "zoroastrianism", "border_dispute", gs), "tuż pod progiem wolno")
	for _i in range(WarManager.MOBILIZATION_TURNS + 2):
		turns.process_turn(gs)
	assert_eq(gs.pending_defeat_events.size(), 1)
	assert_eq(gs.pending_defeat_events[0].religion_id, "islam")
	var dogmatism := player.get_axis("A")
	wm.resolve_defeat(gs.pending_defeat_events[0], 1, gs)
	assert_eq(player.get_axis("A"), dogmatism - 8.0)

	# Klęska kończy wszystkie wojny gracza, więc UI nie da mu Soboru Pokojowego (-30 zmęczenia).
	assert_eq(gs.active_wars.size(), 0)
	assert_gte(player.war_weariness, WarManager.WEARINESS_FORCED_PEACE, "klęska nie obniża zmęczenia")
	var prestige := player.prestige
	for neighbor_id: String in ["zoroastrianism", "eastern_christianity", "arabian_paganism"]:
		assert_true(wm.shares_border("islam", neighbor_id, gs), neighbor_id)
		assert_eq(wm.declare_block_reason("islam", neighbor_id, "border_dispute", gs), "attacker_exhausted")
		assert_null(wm.declare_war("islam", neighbor_id, "border_dispute", gs))
	assert_eq(player.prestige, prestige)

	var rest := 0
	while wm.is_exhausted(player) and rest < 50:
		turns.process_turn(gs)
		rest += 1
	assert_eq(rest, 12, "92 -> 80 po 1 na turę pokoju")
	assert_eq(wm.declare_block_reason("islam", "arabian_paganism", "border_dispute", gs), "")

func test_weariness_decays_only_without_any_war() -> void:
	var gs := _state("islam")
	var war := War.new()
	war.attacker_id = "slavic_paganism"
	war.defender_id = "eastern_christianity"
	gs.active_wars.append(war)
	for religion: Religion in gs.all_religions():
		religion.war_weariness = 10.0
	gs.get_religion("coptic_christianity").war_weariness = WarManager.PEACE_WEARINESS_DECAY_PER_TURN / 2.0
	_calm_turns().process_turn(gs)
	assert_eq(gs.get_player_religion().war_weariness, 10.0 - WarManager.PEACE_WEARINESS_DECAY_PER_TURN)
	assert_eq(gs.get_religion("coptic_christianity").war_weariness, 0.0, "nie spada poniżej zera")
	for id: String in ["slavic_paganism", "eastern_christianity"]:
		assert_eq(gs.get_religion(id).war_weariness, 10.0 + WarManager.WEARINESS_PER_TURN, id)

func test_option_with_most_faction_support_wins() -> void:
	var gs := _state("islam")
	var event := DefeatEvent.new()
	event.options = WarManager.DEFEAT_OPTIONS.duplicate(true)
	var religion: Religion = gs.get_religion("western_christianity")
	religion.factions.clear()
	var faction := Faction.new()
	faction.influence = 1.0
	faction.axis_preferences = [{"axis": "B", "direction": -1}]
	religion.factions.append(faction)
	assert_eq(AIManager.new().choose_defeat_option(religion, event), 2)
	faction.axis_preferences = [{"axis": "A", "direction": -1}]
	assert_eq(AIManager.new().choose_defeat_option(religion, event), 1)
	faction.axis_preferences = []
	assert_eq(AIManager.new().choose_defeat_option(religion, event), 0, "remis: pierwsza")

func test_npc_resolves_its_defeat_in_the_same_turn() -> void:
	var gs := _state("islam")
	_collapsing_attacker(gs, "slavic_paganism", "eastern_christianity")
	var axes: Dictionary = gs.get_religion("slavic_paganism").axes.duplicate()
	var turns := TurnManager.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	turns.set_ai_override(CalmAI.new(rng))
	turns.process_turn(gs)
	assert_eq(gs.active_wars.filter(func(war: War) -> bool: return war.attacker_id == "slavic_paganism").size(), 0)
	assert_eq(gs.pending_defeat_events.size(), 0)
	assert_ne(gs.get_religion("slavic_paganism").axes, axes)
	assert_eq(gs.get_religion("slavic_paganism").war_weariness,
			WarManager.WEARINESS_FORCED_PEACE + WarManager.WEARINESS_PER_TURN,
			"w turze klęski nie ma jeszcze odpoczynku")

func test_player_defeat_waits_for_the_choice_across_turns() -> void:
	var gs := _state("islam")
	_collapsing_attacker(gs, "islam", "eastern_christianity")
	var axes: Dictionary = gs.get_player_religion().axes.duplicate()
	_calm_turns().process_turn(gs)
	_calm_turns().process_turn(gs)
	assert_eq(gs.pending_defeat_events.size(), 1)
	assert_eq(gs.get_player_religion().axes, axes)
	WarManager.new().resolve_defeat(gs.pending_defeat_events[0], 2, gs)
	assert_eq(gs.pending_defeat_events.size(), 0)
	assert_eq(gs.get_player_religion().get_axis("B"), float(axes["B"]) - 6.0)
