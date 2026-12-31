extends GutTest

# Scenki mówią to, co stan gry: kto z kim walczy, kto okupuje i kto nawraca (spec 24b).

const OldStart := preload("res://tests/old_start.gd")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const COPTIC := "coptic_christianity"
const ZORO := "zoroastrianism"
const SLAVIC := "slavic_paganism"

var _state: Node

func before_each() -> void:
	_state = GameStateScript.new()
	add_child_autofree(_state)
	_state.initialize("islam", ReligionLoader.load_from_file("res://data/religions_historical.json"),
		ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json"))
	OldStart.apply(_state)

func _war(attacker: String, defender: String) -> War:
	var war := War.new()
	war.attacker_id = attacker
	war.defender_id = defender
	_state.active_wars.append(war)
	return war

func _preacher(source: String, province_id: String, pressure: float) -> void:
	var mission := PreacherMission.new()
	mission.source_id = source
	mission.province_id = province_id
	_state.preacher_missions.append(mission)
	_state.province_graph.get_province(province_id).pressure[source] = pressure

func _missionary(source: String, target: String) -> void:
	var mission := MissionaryMission.new()
	mission.initiator_id = source
	mission.source_id = source
	mission.target_id = target
	_state.missionary_missions.append(mission)

func _owner(province_id: String) -> String:
	return _state.province_graph.get_province(province_id).owner

func _of(kind: String) -> Array:
	return MapScenes.build(_state).filter(func(scene: MapScene) -> bool: return scene.kind == kind)

func _peaceful_in(province_id: String) -> Array:
	return MapScenes.build(_state).filter(func(scene: MapScene) -> bool:
		return scene.is_peaceful() and scene.province_id == province_id)

func _picture() -> Array:
	return MapScenes.build(_state).map(func(scene: MapScene) -> Array:
		return [scene.kind, scene.province_id, scene.at, scene.goal, scene.phase])

# ---------- pokój ----------

func test_a_peaceful_world_shows_two_or_three_scenes_in_every_province() -> void:
	for province: Province in _state.province_graph.all_provinces():
		var scenes := _peaceful_in(province.id)
		assert_between(scenes.size(), 2, MapScenes.PEACE_SCENES, province.id)
		for scene: MapScene in scenes:
			assert_eq(scene.religion_id, province.owner)
			if province.id != "nowogrod":
				assert_has(MapScenes.PEACE_BY_TERRAIN[province.terrain], scene.kind)
			assert_string_contains(scene.description, province.display_name)
	for scene in MapScenes.build(_state):
		assert_true(scene.is_peaceful(), scene.kind)

func test_boats_stay_at_sea_and_the_rest_on_land() -> void:
	for scene in MapScenes.build(_state):
		assert_eq(MapSpots.is_land(scene.at), scene.kind != "boat", "%s w %s" % [scene.kind, scene.province_id])

func test_a_coast_without_the_sea_gets_a_shepherd_instead_of_a_boat() -> void:
	var kinds := _peaceful_in("nowogrod").map(func(scene: MapScene) -> String: return scene.kind)
	assert_has(kinds, "shepherd")
	assert_does_not_have(kinds, "boat")

func test_the_same_state_always_gives_the_same_picture() -> void:
	_war("islam", EAST)
	_preacher(WEST, "karthago", 40.0)
	_missionary(COPTIC, WEST)
	assert_eq(_picture(), _picture())

func test_a_new_preacher_does_not_move_the_peaceful_scenes() -> void:
	var places := func() -> Array: return _peaceful_in("persja").map(func(scene: MapScene) -> Vector2: return scene.at)
	var before: Array = places.call()
	_preacher("islam", "persja", 60.0)
	assert_eq(places.call(), before)

# ---------- wojna ----------

func test_a_war_is_fought_on_the_common_border_in_two_places_at_most() -> void:
	_war(WEST, SLAVIC)
	var battles := _of("battle")
	assert_eq(battles.size(), MapScenes.FRONTS_PER_WAR)
	assert_gte(battles[0].at.distance_to(battles[1].at), MapScenes.FRONT_GAP)
	for scene: MapScene in battles:
		assert_eq(_owner(scene.province_id), SLAVIC, "kliknięcie otwiera atakowaną prowincję")
		assert_true(MapSpots.border("italia_polnocna", scene.province_id).has(scene.at))
		assert_string_contains(scene.description, "atakuje: ")
	assert_eq(_of("camp").size(), 0)

func test_each_side_stands_by_its_own_land() -> void:
	_war("islam", EAST)
	for scene: MapScene in _of("battle"):
		var islam_left := scene.religion_id == "islam"
		assert_eq(scene.other_id, EAST if islam_left else "islam")
		var left := "mezopotamia" if islam_left else scene.province_id
		var right := scene.province_id if islam_left else "mezopotamia"
		assert_gt(_on_own_land(scene.at, left, right), _on_own_land(scene.at, right, left), scene.province_id)

# Ile miejsc walczących leży na ziemi swojej strony; liczone tu osobno, żeby sprawdzać wynik, a nie tę samą funkcję.
func _on_own_land(at: Vector2, left: String, right: String) -> int:
	var count := 0
	for x in MapSpots.FOOTING:
		for side: float in [-1.0, 1.0]:
			var foot := at + Vector2(x * side, MapSpots.FEET)
			if MapSpots.is_land(foot) and MapGeometry.shared().province_at(foot) == (left if side < 0.0 else right):
				count += 1
	return count

# Bitwa jedynej wojny na świecie: a (islam) napada na b.
func _only_battle(a: String, b: String) -> MapScene:
	for province: Province in _state.province_graph.all_provinces():
		province.change_owner("islam" if province.id == a else (EAST if province.id == b else "judaism"))
	return _of("battle")[0]

func test_no_battle_on_any_border_has_its_sides_reversed() -> void:
	_war("islam", EAST)
	var checked := 0
	for a: String in MapGeometry.shared().province_ids():
		for b: String in MapGeometry.shared().province_ids():
			if a >= b or MapSpots.border(a, b).is_empty():
				continue
			var scene := _only_battle(a, b)
			var left := a if scene.religion_id == "islam" else b
			var right := b if left == a else a
			var good := _on_own_land(scene.at, left, right)
			assert_gte(good, _on_own_land(scene.at, right, left), "%s – %s: strony odwrócone" % [a, b])
			assert_gt(good, 0, "%s – %s: nikt nie stoi u siebie" % [a, b])
			checked += 1
	assert_gt(checked, 30)

func test_a_battle_near_the_sea_keeps_the_fighters_on_land() -> void:
	_war("islam", EAST)
	var at := _only_battle("italia_polnocna", "panonia").at
	for x in MapSpots.FOOTING:
		for side: float in [-1.0, 1.0]:
			assert_true(MapSpots.is_land(at + Vector2(x * side, MapSpots.FEET)), "walczący na wodzie: %s" % [x * side])
	# Na granicy z Rzymem pełne oparcie jest dopiero bliżej miasta, więc jeden walczący może stać w wodzie.
	var scene := _only_battle("italia_polnocna", "rzym")
	var north_left := scene.religion_id == "islam"
	assert_gte(_on_own_land(scene.at, "italia_polnocna" if north_left else "rzym", "rzym" if north_left else "italia_polnocna"), 6)

func test_supporters_stand_on_the_side_they_help() -> void:
	var war := _war("islam", EAST)
	war.ally_supporters.append(COPTIC)
	war.coalition_supporters[ZORO] = "islam"
	for scene: MapScene in _of("battle"):
		var islam_left := scene.religion_id == "islam"
		assert_eq(scene.helpers if islam_left else scene.other_helpers, [ZORO])
		assert_eq(scene.other_helpers if islam_left else scene.helpers, [COPTIC])
		assert_string_contains(scene.description, "Po stronie Islam: Zoroastryzm")

func test_sides_without_a_common_border_wait_in_camps_at_home() -> void:
	_war(WEST, COPTIC)
	assert_eq(_of("battle").size(), 0)
	var camps := _of("camp")
	assert_eq(camps.map(func(scene: MapScene) -> String: return scene.religion_id), [WEST, COPTIC])
	for scene: MapScene in camps:
		assert_eq(_owner(scene.province_id), scene.religion_id)
	assert_eq(camps.map(func(scene: MapScene) -> String: return scene.province_id), ["rzym", "aleksandria"], "najbliżej wroga")
	assert_eq(camps[0].description, "Obóz: Chrześcijaństwo Zachodnie. Wojna z: Koptyjski Kościół")

func test_every_war_without_a_border_has_its_camps() -> void:
	_war(WEST, COPTIC)
	_war(COPTIC, ZORO)
	assert_eq(_of("camp").map(func(scene: MapScene) -> String: return scene.religion_id), [WEST, COPTIC, COPTIC, ZORO])

func test_a_war_against_a_religion_without_land_still_shows_a_camp() -> void:
	_war(ZORO, "judaism")
	assert_eq(_of("camp").map(func(scene: MapScene) -> String: return scene.religion_id), [ZORO])

func test_an_occupied_province_has_a_garrison_and_the_fight_moves_on() -> void:
	var war := _war("islam", EAST)
	war.contested_provinces.append("lewant")
	var garrisons := _of("garrison")
	assert_eq(garrisons.size(), 1)
	assert_eq([garrisons[0].province_id, garrisons[0].religion_id], ["lewant", "islam"])
	assert_eq(garrisons[0].description, "Islam okupuje: Lewant")
	war.contested_provinces.assign(["armenia"])
	assert_eq(_of("battle")[0].province_id, "lewant", "najpierw walka o prowincję, która się broni")
	assert_string_contains(_of("battle")[0].description, "Islam atakuje: Lewant")
	war.contested_provinces.assign(["armenia", "lewant", "jerozolima"])
	for scene: MapScene in _of("battle"):
		assert_eq(scene.description, "Wojna: Islam – Chrześcijaństwo Wschodnie")

func test_a_defender_who_takes_land_gets_a_garrison_and_a_neutral_description() -> void:
	_war("islam", EAST).counter_provinces.append("mezopotamia")
	var garrison: MapScene = _of("garrison")[0]
	assert_eq([garrison.province_id, garrison.religion_id], ["mezopotamia", EAST])
	assert_eq(_peaceful_in("mezopotamia").size(), MapScenes.PEACE_SCENES_AT_WAR)
	for scene: MapScene in _of("battle"):
		assert_eq(scene.description, "Wojna: Islam – Chrześcijaństwo Wschodnie", "napastnik może teraz tylko odbijać")

func test_a_defeated_attacker_no_longer_attacks_in_the_description() -> void:
	_war("islam", EAST)
	_state.get_religion("islam").defeated_at_turn = 3
	for scene: MapScene in _of("battle"):
		assert_eq(scene.description, "Wojna: Islam – Chrześcijaństwo Wschodnie")

func test_descriptions_use_the_plural_for_religions_with_a_plural_name() -> void:
	var war := _war("arabian_paganism", "islam")
	_preacher("arabian_paganism", "egipt", 40.0)
	assert_string_contains(_of("battle")[0].description, "Religie Arabskie atakują: Mezopotamia")
	assert_string_contains(_of("preacher")[0].description, "Religie Arabskie nawracają: Egipt")
	war.contested_provinces.append("mezopotamia")
	assert_eq(_of("garrison")[0].description, "Religie Arabskie okupują: Mezopotamia")

func test_every_war_shows_its_garrisons() -> void:
	_war("islam", EAST).contested_provinces.append("lewant")
	_war(ZORO, "islam").contested_provinces.append("mezopotamia")
	assert_eq(_of("garrison").map(func(scene: MapScene) -> Array: return [scene.province_id, scene.religion_id]),
		[["lewant", "islam"], ["mezopotamia", ZORO]])

func test_a_province_taken_by_a_third_side_has_no_garrison() -> void:
	_war("islam", EAST).contested_provinces.append("lewant")
	_state.province_graph.get_province("lewant").change_owner(ZORO)
	assert_eq(_of("garrison"), [])

func test_one_war_never_has_more_fronts_than_the_limit() -> void:
	for province: Province in _state.province_graph.all_provinces():
		if province.owner != EAST:
			province.change_owner(SLAVIC)
	_war(EAST, SLAVIC)
	assert_eq(_of("battle").size(), MapScenes.FRONTS_PER_WAR)

func test_the_fight_avoids_the_attackers_occupied_land_too() -> void:
	var war := _war(EAST, "islam")
	for id: String in ["lewant", "armenia"]:
		war.counter_provinces.assign([id])
		var free := "armenia" if id == "lewant" else "lewant"
		assert_true(MapSpots.border(free, "mezopotamia").has(_of("battle")[0].at), "zajęta: " + id)

func test_the_fight_stands_by_an_occupied_province_only_when_there_is_no_other_place() -> void:
	var war := _war("islam", EAST)
	var places := func() -> Array: return _of("battle").map(func(scene: MapScene) -> String: return scene.province_id)
	war.contested_provinces.assign(["lewant"])
	assert_eq(places.call(), ["armenia"])
	war.contested_provinces.assign(["armenia"])
	assert_eq(places.call(), ["lewant"])
	war.contested_provinces.assign(["armenia", "lewant"])
	assert_eq(places.call().size(), 1, "wszystkie graniczne prowincje zajęte")

func test_battles_of_different_wars_do_not_cover_each_other() -> void:
	_war(EAST, SLAVIC)
	_war("islam", EAST)
	_war("islam", ZORO)
	var battles := _of("battle")
	assert_gte(battles.size(), 3)
	for i in battles.size():
		for j in i:
			assert_gte(battles[i].at.distance_to(battles[j].at), MapScenes.BATTLE_ROOM, "%s – %s" % [battles[i].description, battles[j].description])

func test_trouble_leaves_fewer_peaceful_scenes() -> void:
	_war("islam", EAST).contested_provinces.append("lewant")
	for id: String in ["lewant", "mezopotamia", "armenia"]:
		assert_lte(_peaceful_in(id).size(), MapScenes.PEACE_SCENES_AT_WAR, id)
	assert_gt(_peaceful_in("egipt").size(), MapScenes.PEACE_SCENES_AT_WAR)

func test_nothing_else_stands_on_a_battle() -> void:
	_war("islam", EAST).contested_provinces.assign(["armenia", "lewant"])
	_war(WEST, SLAVIC)
	for id: String in ["persja", "mezopotamia", "panonia", "morawy"]:
		_preacher(COPTIC, id, 40.0)
	for battle: MapScene in _of("battle"):
		for scene in MapScenes.build(_state):
			if scene.kind not in ["battle", "boat"]:
				assert_gte(scene.at.distance_to(battle.at), MapScenes.BATTLE_ROOM, "%s w %s" % [scene.kind, scene.province_id])

func test_an_ended_war_leaves_no_soldiers() -> void:
	var war := _war("islam", EAST)
	war.contested_provinces.append("lewant")
	war.state = "ENDED"
	assert_eq(_of("battle") + _of("garrison") + _of("camp"), [])

# ---------- nawracanie ----------

func test_a_preacher_wins_more_listeners_as_pressure_grows() -> void:
	for step: Array in [[0.0, 0], [45.0, 2], [72.0, 3], [100.0, 4]]:
		_state.preacher_missions.clear()
		_preacher("islam", "persja", step[0])
		var scene: MapScene = _of("preacher")[0]
		assert_eq(scene.converted, step[1], "presja %s" % step[0])
		assert_eq([scene.province_id, scene.religion_id, scene.other_id], ["persja", "islam", ZORO])
	assert_eq(_of("preacher")[0].description, "Islam nawraca: Persja (presja 100)")

func test_a_preacher_leaves_the_picture_once_the_province_is_converted() -> void:
	_preacher("islam", "persja", 90.0)
	_state.province_graph.get_province("persja").owner = "islam"
	assert_eq(_of("preacher"), [])

func test_missions_in_one_province_never_vanish_or_cover_each_other() -> void:
	for source: String in ["islam", WEST, COPTIC, ZORO, SLAVIC]:	# Jerozolima ma mniej miejsc niż misji
		_preacher(source, "jerozolima", 40.0)
	var places: Array = _of("preacher").map(func(scene: MapScene) -> Vector2: return scene.at)
	assert_eq(places.size(), 5)
	for i in places.size():
		for j in i:
			assert_ne(places[i], places[j])

func test_a_crowded_province_keeps_everyone_on_its_own_land() -> void:
	for province: Province in _state.province_graph.all_provinces():
		_state.preacher_missions.clear()
		for source: String in ["islam", WEST, EAST, COPTIC, ZORO, SLAVIC, "arabian_paganism"]:
			_preacher(source, province.id, 40.0)
		var scenes := _of("preacher")
		assert_eq(scenes.size(), 6, province.id)
		for i in scenes.size():
			assert_eq(MapGeometry.shared().province_at(scenes[i].at), province.id)
			for j in i:
				assert_gt(scenes[i].at.distance_to(scenes[j].at), 10.0, province.id)

func test_a_missionary_walks_from_the_sender_to_the_receiver() -> void:
	_missionary(COPTIC, WEST)
	var scene: MapScene = _of("missionary")[0]
	assert_eq(_owner(MapGeometry.shared().province_at(scene.at)), COPTIC)
	assert_eq(scene.goal, MapGeometry.shared().town(scene.province_id))
	assert_eq(_owner(scene.province_id), WEST)
	assert_eq(scene.other_id, WEST)
	assert_eq(scene.description, "Wymiana posłów: Koptyjski Kościół → Chrześcijaństwo Zachodnie")

func test_a_religion_without_land_has_no_people() -> void:
	_missionary("judaism", WEST)
	_war("judaism", EAST)
	for scene in MapScenes.build(_state):
		assert_ne(scene.religion_id, "judaism", scene.kind)

func test_aid_walks_from_the_helper_to_the_struck_town() -> void:
	var target: Province = _state.province_graph.get_province("italia_polnocna")
	target.aided_by = {SLAVIC: "morawy"}
	var scenes := _of("aid")
	assert_eq(scenes.size(), 1)
	var scene: MapScene = scenes[0]
	assert_eq([scene.at, scene.goal], [MapGeometry.shared().town("morawy"), MapGeometry.shared().town("italia_polnocna")])
	assert_eq([scene.religion_id, scene.other_id, scene.province_id], [SLAVIC, target.owner, target.id])
	assert_string_contains(scene.description, "Pomoc: ")
	target.aided_by = {}
	assert_eq(_of("aid"), [])
