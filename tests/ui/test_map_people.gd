extends GutTest

# Ludziki w widoku mapy: kiedy je widać, kiedy się ruszają i co robi mysz.

const MapViewScene := preload("res://scenes/ui/map/MapView.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const EAST := "eastern_christianity"
const OldStart := preload("res://tests/old_start.gd")

func after_each() -> void:
	MapPeopleLayer.animated = true

func _make_state() -> Node:
	var gs: Node = GameStateScript.new()
	add_child_autofree(gs)
	gs.initialize("islam", ReligionLoader.load_from_file("res://data/religions_historical.json"),
		ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json"))
	return gs

func _with_war() -> Node:
	var gs := _make_state()
	var war := War.new()
	war.attacker_id = "islam"
	war.defender_id = EAST
	gs.active_wars.append(war)
	return gs

func _with_missionary(source := "coptic_christianity", target := "western_christianity") -> Node:
	var gs := _make_state()
	var mission := MissionaryMission.new()
	mission.initiator_id = source
	mission.source_id = source
	mission.target_id = target
	gs.missionary_missions.append(mission)
	return gs

func _view(state: Node) -> MapView:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1232, 578)
	add_child_autofree(viewport)
	var map: MapView = MapViewScene.instantiate()
	viewport.add_child(map)
	map.bind_state(state)
	await get_tree().process_frame
	await get_tree().process_frame
	return map

func _people(map: MapView) -> MapPeopleLayer:
	return map.get_node("%People")

func _first(map: MapView, kind: String, province_id := "") -> MapScene:
	return _people(map).scenes.filter(func(scene: MapScene) -> bool:
		return scene.kind == kind and province_id in ["", scene.province_id])[0]

func _at(map: MapView, scene: MapScene) -> Vector2:
	return map.to_view(_people(map).position_of(scene))

func _positions(map: MapView) -> Array:
	return _people(map).scenes.map(func(scene: MapScene) -> Vector2: return _people(map).position_of(scene))

func _scene_in_the_middle(map: MapView, kind: String) -> MapScene:
	var scene := MapScene.new()
	scene.kind = kind
	scene.religion_id = "islam"
	scene.other_id = EAST
	scene.at = map.to_map(map.size * 0.5)
	scene.goal = scene.at + Vector2(20, 0)
	return scene

func _frames() -> void:
	for i in 3:
		await get_tree().process_frame

func _click(map: MapView, at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		map.get_viewport().push_input(event, true)

# ---------- widoczność ----------

func test_peaceful_scenes_appear_only_up_close() -> void:
	var map := await _view(_with_war())
	var monk := _first(map, "monk", "persepolis")
	map.show_whole_map()
	assert_false(_people(map).is_shown(monk))
	assert_true(_people(map).is_shown(_first(map, "battle")))
	assert_null(_people(map).scene_at(_at(map, monk)), "niewidocznej scenki nie da się trafić")
	map.zoom_at(_at(map, monk), 3.0)
	assert_true(_people(map).is_shown(monk))
	assert_eq(_people(map).scene_at(_at(map, monk)), monk)

func test_people_keep_a_readable_size_on_screen() -> void:
	assert_eq(MapPeopleLayer.screen_scale(0.1), MapPeopleLayer.MIN_SCALE)
	assert_eq(MapPeopleLayer.screen_scale(50.0), MapPeopleLayer.MAX_SCALE)

func test_every_kind_of_scene_has_a_drawing_and_a_hit_area() -> void:
	var people: MapPeopleLayer = autofree(MapPeopleLayer.new())
	var kinds: Array = MapScene.PEACE_KINDS + (["battle", "camp", "garrison", "preacher", "missionary"] as Array[String])
	for kind: String in kinds:
		assert_true(people.has_method("_draw_" + kind), kind)
		assert_has(MapPeopleLayer.HIT, kind)

func test_every_kind_is_really_drawn() -> void:
	var map := await _view(_with_war())
	var people := _people(map)
	people.peace_alpha = 1.0
	for kind: String in MapPeopleLayer.HIT:	# błąd w rysunku to błąd silnika, więc test go nie przepuści
		var scene := _scene_in_the_middle(map, kind)
		people.set_scenes([scene] as Array[MapScene])
		watch_signals(people)
		await _frames()
		assert_signal_emitted(people, "draw", kind)

# ---------- ruch ----------

func test_people_move_only_while_the_map_is_visible() -> void:
	var map := await _view(_make_state())
	assert_true(_people(map).is_processing())
	map.hide()
	assert_false(_people(map).is_processing())
	map.show()
	assert_true(_people(map).is_processing())

func test_moving_people_are_redrawn_on_their_own() -> void:
	var map := await _view(_make_state())
	watch_signals(_people(map))
	await _frames()
	assert_signal_emitted(_people(map), "draw")

func test_a_still_map_is_redrawn_after_a_refresh_and_a_pan() -> void:
	var map := await _view(_with_war())
	var people := _people(map)
	people.set_animated(false)
	await _frames()
	watch_signals(people)
	map.refresh()
	await _frames()
	assert_signal_emit_count(people, "draw", 1, "odświeżenie")
	map.pan(Vector2(-5, 0))
	await _frames()
	assert_signal_emit_count(people, "draw", 2, "przesunięcie")

func test_the_switch_stops_people_but_keeps_them_on_the_map() -> void:
	var map := await _view(_with_missionary())
	var button: Button = map.get_node("%AnimationsButton")
	assert_true(button.button_pressed)
	button.button_pressed = false
	assert_false(_people(map).is_processing())
	var missionary := _first(map, "missionary")
	assert_eq(_people(map).position_of(missionary), missionary.goal, "bez ruchu misjonarz naucza u celu")
	assert_true(_people(map).is_shown(missionary))
	var listener := _at(map, missionary) + Vector2(28, 0) * MapPeopleLayer.screen_scale(map.zoom)
	assert_eq(_people(map).scene_at(listener), missionary, "słuchacze też należą do scenki")
	map.hide()
	map.show()
	map.refresh()
	assert_false(_people(map).is_processing(), "powrót na zakładkę nie włącza ruchu")
	var next := await _view(_make_state())
	assert_false(next.get_node("%AnimationsButton").button_pressed, "nowa mapa pamięta przełącznik")

func test_a_refresh_does_not_move_anyone() -> void:
	var map := await _view(_with_missionary())
	_people(map).time = 7.0
	var before := _positions(map)
	map.refresh()
	assert_eq(_positions(map), before)

func test_a_refresh_shows_a_new_war() -> void:
	var gs := _make_state()
	var map := await _view(gs)
	var war := War.new()
	war.attacker_id = "islam"
	war.defender_id = EAST
	gs.active_wars.append(war)
	map.refresh()
	assert_has(["islam", EAST], _first(map, "battle").religion_id)

func test_walkers_face_the_way_they_go() -> void:
	var map := await _view(_make_state())
	var people := _people(map)
	for kind: String in ["shepherd", "monk", "boat"]:
		var scene := _first(map, kind)
		for t: float in [1.0, 5.0, 9.0, 13.0]:
			people.time = t
			var before := people.position_of(scene).x
			var left := people._faces_left(scene)
			people.time = t + 0.01
			assert_eq(people.position_of(scene).x < before, left, "%s po %s s" % [kind, t])

func test_a_missionary_goes_there_teaches_and_comes_back() -> void:
	var map := await _view(_with_missionary())
	var people := _people(map)
	var scene := _first(map, "missionary")
	scene.phase = 0.0
	var walk := scene.at.distance_to(scene.goal) / MapPeopleLayer.WALK_SPEED
	var seen: Array[Vector2] = []
	for t: float in [0.0, walk * 0.5, walk + 1.0, walk + MapPeopleLayer.TEACH_SECONDS + walk * 0.5]:
		people.time = t
		seen.append(people.position_of(scene))
	var middle := scene.at.lerp(scene.goal, 0.5)
	assert_almost_eq(seen[0], scene.at, Vector2.ONE * 0.1)
	assert_almost_eq(seen[1], middle, Vector2.ONE * 0.1)
	assert_eq(seen[2], scene.goal)
	assert_almost_eq(seen[3], middle, Vector2.ONE * 0.1)

# ---------- mysz ----------

func test_hovering_people_explains_what_they_do() -> void:
	var map := await _view(_with_war())
	var battle := _first(map, "battle")
	assert_eq(map._get_tooltip(_at(map, battle)), battle.description)
	var edge := Vector2(30, 0) * MapPeopleLayer.screen_scale(map.zoom)
	assert_eq(_people(map).scene_at(_at(map, battle) + edge), battle)
	assert_ne(_people(map).scene_at(_at(map, battle) + edge * 1.4), battle)
	battle.helpers.append("zoroastrianism")
	assert_ne(_people(map).scene_at(_at(map, battle) + edge * 1.4), battle, "pomoc z lewej nie poszerza prawej")
	battle.helpers.clear()
	battle.other_helpers.append("coptic_christianity")
	assert_eq(_people(map).scene_at(_at(map, battle) + edge * 1.4), battle, "wspierający też należą do bitwy")
	battle.at = MapGeometry.shared().town("mezopotamia")
	assert_eq(map._get_tooltip(_at(map, battle)), "Mezopotamia", "miasto wygrywa z ludzikami")

func test_the_scene_drawn_later_is_hit_first() -> void:
	var map := await _view(_make_state())
	var under := _scene_in_the_middle(map, "battle")
	var over := _scene_in_the_middle(map, "garrison")
	_people(map).set_scenes([under, over] as Array[MapScene])
	assert_eq(_people(map).scene_at(map.size * 0.5), over)

func test_clicking_people_opens_their_province() -> void:
	var map := await _view(_with_war())
	watch_signals(map)
	var battle := _first(map, "battle")
	_click(map, _at(map, battle))
	assert_signal_emitted_with_parameters(map, "province_selected", [battle.province_id])

func test_clicking_a_boat_opens_the_province_instead_of_the_sea() -> void:
	var map := await _view(_make_state())
	watch_signals(map)
	var boat := _first(map, "boat", "karthago")
	map.show_whole_map()
	map.zoom_at(_at(map, boat), 3.0)
	_click(map, _at(map, boat))
	assert_signal_emitted_with_parameters(map, "province_selected", ["karthago"])

# Pierwszy punkt drogi, w którym prowincja pod misjonarzem spełnia warunek; "" to morze.
func _travel(map: MapView, scene: MapScene, wanted: Callable) -> bool:
	scene.phase = 0.0
	_people(map).time = 0.0
	while _people(map).time < scene.at.distance_to(scene.goal) / MapPeopleLayer.WALK_SPEED:
		if wanted.call(MapGeometry.shared().province_at(_people(map).position_of(scene))) and map._town_at(_at(map, scene)) == "":
			return true
		_people(map).time += 0.25
	return false

func test_a_travelling_missionary_opens_the_province_on_the_way() -> void:
	var gs := _with_missionary("islam", "arabian_paganism")
	OldStart.apply(gs)
	var map := await _view(gs)
	var scene := _first(map, "missionary")
	assert_true(_travel(map, scene, func(id: String) -> bool: return id == "mezopotamia"))
	assert_ne(scene.province_id, "mezopotamia")
	assert_eq(map.province_at(_at(map, scene)), "mezopotamia")

func test_a_sailing_missionary_opens_the_province_he_heads_for() -> void:
	var map := await _view(_with_missionary())
	var scene := _first(map, "missionary")
	assert_true(_travel(map, scene, func(id: String) -> bool: return id == ""))
	assert_eq(map.province_at(_at(map, scene)), scene.province_id)
