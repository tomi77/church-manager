extends GutTest

# Spec 27: zapis partii oddaje cały stan i nie psuje się na złych danych.

const GameStateScript := preload("res://scripts/engine/GameState.gd")

var manager := SaveManager.new()

func _game(player_id: String = "islam") -> Node:
	var state: Node = autofree(GameStateScript.new())
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	state.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	RelationLoader.apply_from_file(state, "res://data/relations_historical.json")
	return state

# Przez bajty, tak jak przez plik.
func _through_file(state: Node) -> Node:
	var loaded := manager.from_data(bytes_to_var(var_to_bytes(manager.to_data(state))))
	assert_not_null(loaded)
	return autofree(loaded)

func test_every_state_after_real_turns_survives() -> void:
	seed(27)
	var state := _game("slavic_paganism")
	for i in 60:
		if state.is_game_over():
			break
		TurnManager.new().process_turn(state)
		if i % 10 == 9:
			assert_eq(var_to_str(manager.to_data(_through_file(state))), var_to_str(manager.to_data(state)), "tura %d" % i)

func test_a_loaded_game_plays_on() -> void:
	seed(5)
	var state := _game()
	for i in 15:
		TurnManager.new().process_turn(state)
	var loaded := _through_file(state)
	for i in 15:
		TurnManager.new().process_turn(loaded)
	assert_eq(loaded.current_turn, 31)
	assert_eq(state.current_turn, 16, "wczytana partia nie dzieli niczego z zapisaną")

func test_every_class_of_the_state_can_be_saved_with_changed_fields() -> void:
	for name_: String in SaveManager.CLASSES:
		var object: Object = SaveManager.CLASSES[name_].new()
		var changed := 0
		for field: String in manager._fields(object):
			var value: Variant = object.get(field)
			match typeof(value):
				TYPE_BOOL: object.set(field, not value)
				TYPE_INT: object.set(field, value + 7)
				TYPE_FLOAT: object.set(field, value + 1.5)
				TYPE_STRING: object.set(field, "zmienione")
				_: continue
			changed += 1
		var made := {}
		var data: Variant = manager._encode(object, {})
		assert_true(manager._make_objects(data, made), name_)
		var decoded := manager._decode(data, made)
		assert_true(decoded[0], name_)
		assert_eq(manager._encode(decoded[1], {}), manager._encode(object, {}), name_)
		assert_true(changed > 0 or name_ == "ProvinceGraph", name_)

func test_a_peace_offer_and_a_call_keep_pointing_at_the_running_war() -> void:
	var state := _game()
	var war := War.new()
	war.attacker_id = "islam"
	war.defender_id = "zoroastrianism"
	state.active_wars.append(war)
	var offer := PeaceOffer.new()
	offer.war = war
	state.pending_peace_offers.append(offer)
	state.pending_support_calls.append({"war": war, "religion_id": "islam"})
	state.game_outcome = GameOutcome.new()
	var loaded := _through_file(state)
	assert_same(loaded.pending_peace_offers[0].war, loaded.active_wars[0])
	assert_same(loaded.pending_support_calls[0]["war"], loaded.active_wars[0])
	assert_ne(loaded.active_wars[0], war)
	assert_not_null(loaded.game_outcome)

func test_an_older_save_without_a_field_gets_its_default() -> void:
	var state := _game()
	state.next_proposal_turn = 9
	var data := manager.to_data(state)
	data.erase("next_proposal_turn")
	data["dawne_pole"] = 3
	var religion: Dictionary = data["_religions"]["islam"]["fields"]
	religion.erase("unheard_prayers")
	var loaded: Node = autofree(manager.from_data(data))
	assert_eq(loaded.next_proposal_turn, 0)
	assert_eq(loaded.get_religion("islam").unheard_prayers, 0)

# Pola w skrypcie mogą zmienić kolejność albo zniknąć, a w zapisie obiekt stoi tylko w pierwszym z nich.
func test_shared_objects_survive_a_changed_order_and_a_removed_field() -> void:
	var state := _game()
	var war := War.new()
	war.attacker_id = "islam"
	state.active_wars.append(war)
	var offer := PeaceOffer.new()
	offer.war = war
	state.pending_peace_offers.append(offer)
	for removed: bool in [false, true]:
		var data := manager.to_data(state)
		var wars: Array = data["active_wars"]
		data["active_wars"] = [{"@ref": wars[0]["@id"]}]
		data["dawne_pole" if removed else "pending_ideas_dawniej"] = wars
		var loaded: Node = autofree(manager.from_data(data))
		assert_not_null(loaded)
		assert_eq(loaded.active_wars[0].attacker_id, "islam")
		assert_same(loaded.pending_peace_offers[0].war, loaded.active_wars[0])

func test_bad_data_gives_no_state() -> void:
	var good := manager.to_data(_game())
	var cases: Array[Dictionary] = [{}]
	for change: Array in [["current_turn", "sto"], ["current_turn", 0], ["province_graph", null], ["province_graph", 5],
			["player_religion_id", "nikt"], ["active_wars", {}], ["active_wars", [5]],
			["active_wars", [{"@class": "Node", "@id": 900, "fields": {}}]], ["active_wars", [{"@ref": 999}]],
			["active_wars", [{"@class": "Idea", "@id": 900, "fields": {}}]],
			["game_outcome", {"@class": "War", "@id": 900, "fields": {}}]]:
		var data := good.duplicate(true)
		data[change[0]] = change[1]
		cases.append(data)
	for i in cases.size():
		assert_null(manager.from_data(cases[i]), "przypadek %d" % i)

func test_copying_replaces_the_old_game() -> void:
	var target := _game("islam")
	target.provoked_by_player["islam"] = true
	var source := _game("coptic_christianity")
	manager.copy_into(target, source)
	assert_eq(target.player_religion_id, "coptic_christianity")
	assert_eq(target.provoked_by_player, {})
