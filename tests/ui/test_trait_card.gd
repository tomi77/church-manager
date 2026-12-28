extends GutTest

const TraitCardScene := preload("res://scenes/ui/faith/TraitCard.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")

func _make_state(player_id: String = "islam") -> Node:
	var gs: Node = GameStateScript.new()
	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, religions, graph)
	return gs

func _instance_card(state: Node) -> TraitCard:
	var c: TraitCard = TraitCardScene.instantiate()
	add_child_autofree(c)
	await get_tree().process_frame
	c.bind_state(state)
	return c

func test_card_renders_without_state():
	var c: TraitCard = TraitCardScene.instantiate()
	add_child_autofree(c)
	await get_tree().process_frame
	assert_not_null(c)

func test_card_shows_the_trait_of_every_religion_in_the_game():
	for id: String in VictoryManager.UNIQUE_VICTORIES:
		var state := _make_state(id)
		autofree(state)
		var c := await _instance_card(state)
		var info: Dictionary = UIConstants.TRAIT_INFO[state.get_player_religion().trait_id]
		assert_eq(c.get_node("%NameLabel").text, "Cecha: " + info["name"], id)
		assert_eq(c.get_node("%DescriptionLabel").text, info["description"], id)
		assert_ne(c.get_node("%StatusLabel").text, "", id)

func test_descriptions_show_the_numbers_of_the_rules():
	var texts := {
		"umma": "+1 prestiżu", "caesaropapism": "o 25% wolniej", "apostolic_succession": "o 5 prestiżu",
		"desert_memory": "o 25% wolniej", "tribal_pluralism": "o 1 misję", "blood_and_soil": "o 10%.",
		"sassanian_resurrection": "Poniżej 5 prowincji: 2 razy silniejsza presja z sąsiedztwa (bez kaznodziejów). Z Persepolis: armia silniejsza o 10%.",
	}
	for id: String in texts:
		assert_string_contains(UIConstants.TRAIT_INFO[id]["description"], texts[id])

func _status(state: Node) -> String:
	return TraitTexts.status(state, state.get_player_religion())

func test_umma_status_depends_on_mecca():
	var state := _make_state("islam")
	autofree(state)
	var c := await _instance_card(state)
	var label: Label = c.get_node("%StatusLabel")
	assert_eq(_status(state), "Nie działa: Mekkę ma inna religia (Religie Arabskie).")
	state.province_graph.get_province("mekka").owner = "islam"
	assert_eq(_status(state), "Działa: +2 prestiżu na turę.")
	assert_eq(label.text, "Nie działa: Mekkę ma inna religia (Religie Arabskie).")
	c.refresh()
	assert_eq(label.text, "Działa: +2 prestiżu na turę.")

func test_sassanian_status_has_two_parts():
	var state := _make_state("zoroastrianism")
	autofree(state)
	assert_eq(_status(state), "Presja: działa (Twoje prowincje: 2).\nArmia: działa, Persepolis jest Twoje.")
	for id: String in ["kijow", "gardariki", "nowogrod", "panonia"]:
		state.province_graph.get_province(id).owner = "zoroastrianism"
	state.province_graph.get_province("persepolis").owner = "islam"
	assert_eq(_status(state), "Presja: nie działa (Twoje prowincje: 5).\nArmia: nie działa, Persepolis ma inna religia (Islam).")

func test_apostolic_status_names_the_whole_bonus():
	var state := _make_state("western_christianity")
	autofree(state)
	assert_eq(_status(state), "Nowy wasal da Ci 25 prestiżu.")

func test_pluralism_status_counts_missions():
	var state := _make_state("arabian_paganism")
	autofree(state)
	assert_true(PreacherManager.new().dispatch(state, "arabian_paganism", "lewant"))
	assert_eq(_status(state), "Misje w drodze: 1 z 3.")

func test_card_without_a_trait():
	var state := _make_state("islam")
	autofree(state)
	var c := await _instance_card(state)
	state.get_player_religion().trait_id = ""
	c.refresh()
	assert_eq(c.get_node("%NameLabel").text, "Cecha: brak")
	assert_eq(c.get_node("%StatusLabel").text, "")

# Spec 10 §2: PanelContainer z subtelnym tłem Color(0.1, 0.1, 0.1).
func test_card_panel_has_subtle_dark_background():
	var c: TraitCard = TraitCardScene.instantiate()
	add_child_autofree(c)
	await get_tree().process_frame
	var style: StyleBox = c.get_theme_stylebox("panel")
	assert_not_null(style, "TraitCard musi mieć theme_override_styles/panel")
	assert_true(style is StyleBoxFlat, "panel stylebox powinien być StyleBoxFlat")
	var flat: StyleBoxFlat = style
	assert_eq(flat.bg_color, Color(0.1, 0.1, 0.1), "spec 10 §2: tło Color(0.1, 0.1, 0.1)")
