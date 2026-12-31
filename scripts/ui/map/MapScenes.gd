class_name MapScenes
extends RefCounted

# Co robią ludziki: zamienia bieżący stan gry na scenki. Tylko odczyt, bez losowania,
# więc ten sam stan daje zawsze te same scenki w tych samych miejscach (spec 24b).

const FRONTS_PER_WAR := 2
const FRONT_GAP := MapSpots.FRONT_BATTLE_ROOM	# dwie walki jednej wojny nie zlewają się nawet z daleka
const BATTLE_ROOM := 55.0		# inne scenki na lądzie nie wchodzą na bitwę
const PEACE_SCENES := 3
const PEACE_SCENES_AT_WAR := 1
const LISTENERS := 4
const PEACE_BY_TERRAIN := {
	"plains": ["farmer", "shepherd", "monk"],
	"fertile": ["farmer", "shepherd", "caravan"],
	"desert": ["caravan", "shepherd", "monk"],
	"mountains": ["shepherd", "monk", "farmer"],
	"coast": ["boat", "farmer", "monk"],
}
const PEACE_TEXTS := {
	"farmer": "Rolnik uprawia pole",
	"shepherd": "Pasterz pilnuje owiec",
	"caravan": "Karawana w drodze",
	"monk": "Pielgrzym w drodze",
	"boat": "Łódź rybacka",
}

var _state: Node
var _scenes: Array[MapScene] = []
var _used: Dictionary = {}		# prowincja → ile wolnych miejsc już zajęto
var _troubled: Dictionary = {}	# prowincje z walką albo okupacją

static func build(state: Node) -> Array[MapScene]:
	var builder := MapScenes.new()
	builder._state = state
	var wars: Array = state.active_wars.filter(func(war: War) -> bool: return war.state != "ENDED")
	# Najpierw wszystkie bitwy, bo omijają je pozostałe scenki.
	var without_front: Array[War] = []
	for war: War in wars:
		if not builder._add_battles(war):
			without_front.append(war)
	for war: War in wars:
		builder._add_garrisons(war)
	for war: War in without_front:
		builder._add_camp(war.attacker_id, war.defender_id)
		builder._add_camp(war.defender_id, war.attacker_id)
	for mission: PreacherMission in state.preacher_missions:
		builder._add_preacher(mission)
	for mission: MissionaryMission in state.missionary_missions:
		if mission.source_id == mission.initiator_id:
			builder._add_envoys(mission.source_id, mission.target_id, false)
	for rel: RelationState in state.relations:
		if rel.envoy_outcome == "refused" and rel.envoy_turn == state.current_turn:
			builder._add_envoys(rel.envoy_sender_id, rel.religion_b_id if rel.envoy_sender_id == rel.religion_a_id else rel.religion_a_id, true)
	builder._add_aid()
	builder._add_feasts()
	for province: Province in state.province_graph.all_provinces():
		if MapGeometry.shared().has_province(province.id):
			builder._add_peace(province)
	return builder._scenes

# ---------- wojna ----------

# Zwraca false, gdy strony nie mają wspólnej granicy lądowej.
func _add_battles(war: War) -> bool:
	var occupied := WarManager.new().occupied_provinces(war, _state)
	var battles: Array[Vector2] = []
	battles.assign(_scenes.map(func(scene: MapScene) -> Vector2: return scene.at))	# na razie są tu same bitwy
	var pairs: Array = []	# [okupowana, −długość granicy, prowincja napastnika, prowincja obrońcy]
	for own: String in _provinces(war.attacker_id):
		for foreign: String in _provinces(war.defender_id):
			var length := MapSpots.border(own, foreign).size()
			if length > 0:
				pairs.append([occupied.has(own) or occupied.has(foreign), -length, own, foreign])
	pairs.sort()	# pary z zajętą prowincją na końcu
	var fronts: Array[Vector2] = []
	for pair: Array in pairs:
		if pair[0] and not fronts.is_empty():	# przy zajętej prowincji walka toczy się tylko z braku innego miejsca
			break
		var at := MapSpots.front(pair[2], pair[3], battles + fronts)
		if fronts.any(func(other: Vector2) -> bool: return other.distance_to(at) < FRONT_GAP):
			continue
		_add_battle(war, pair[2], pair[3], at)
		fronts.append(at)
		if fronts.size() == FRONTS_PER_WAR:
			break
	return not fronts.is_empty()

func _add_battle(war: War, own: String, foreign: String, at: Vector2) -> void:
	var scene := _scene("battle", foreign, at, war.attacker_id)
	scene.other_id = war.defender_id
	var sm := SupportManager.new()
	scene.helpers = sm.supporters(war, war.attacker_id)
	scene.other_helpers = sm.supporters(war, war.defender_id)
	# Pokonany napastnik już nie uderza. Ten, któremu zajęto ziemię, może ją tylko odbijać, a prowincji już zajętej nie atakuje.
	var wm := WarManager.new()
	var attacker: Religion = _state.get_religion(war.attacker_id)
	var strikes: bool = (attacker == null or attacker.defeated_at_turn == -1) \
			and wm.provinces_occupied_by(war, war.defender_id, _state).is_empty() \
			and not wm.provinces_occupied_by(war, war.attacker_id, _state).has(foreign)
	var lines: Array[String] = []
	lines.append("%s: %s" % [_does(war.attacker_id, "atakuje", "atakują"), _place(foreign)] if strikes
		else "Wojna: %s – %s" % [_name(war.attacker_id), _name(war.defender_id)])
	for side: Array in [[war.attacker_id, scene.helpers], [war.defender_id, scene.other_helpers]]:
		if not side[1].is_empty():
			lines.append("Po stronie %s: %s" % [_name(side[0]), ", ".join(side[1].map(_name))])
	scene.description = "\n".join(lines)
	# Każdy stoi na swojej ziemi; gdy granica nie rozstrzyga, od strony swojego miasta.
	var support := MapSpots.footing(at, own, foreign) - MapSpots.footing(at, foreign, own)
	if support < 0 or support == 0 and MapGeometry.shared().town(own).x > MapGeometry.shared().town(foreign).x:
		scene.religion_id = war.defender_id
		scene.other_id = war.attacker_id
		var left := scene.other_helpers
		scene.other_helpers = scene.helpers
		scene.helpers = left
	_troubled[own] = true
	_troubled[foreign] = true

func _add_garrisons(war: War) -> void:
	var wm := WarManager.new()
	for side: String in [war.attacker_id, war.defender_id]:
		for id: String in wm.provinces_occupied_by(war, side, _state):
			_troubled[id] = true
			var scene := _scene_in_province("garrison", id, side)
			if scene != null:
				scene.description = "%s: %s" % [_does(side, "okupuje", "okupują"), _place(id)]

# Obóz stoi w prowincji najbliższej ziemi wroga, a gdy wróg nie ma ziemi, w pierwszej własnej.
func _add_camp(side: String, enemy: String) -> void:
	var pair := _closest(side, enemy)
	var home: Array[String] = _provinces(side) if pair.is_empty() else pair
	if home.is_empty():
		return
	var scene := _scene_in_province("camp", home[0], side)
	if scene != null:
		scene.description = "Obóz: %s. Wojna z: %s" % [_name(side), _name(enemy)]

# ---------- nawracanie ----------

func _add_preacher(mission: PreacherMission) -> void:
	var province: Province = _state.province_graph.get_province(mission.province_id)
	if province == null or province.owner == mission.source_id:
		return
	var scene := _scene_in_province("preacher", province.id, mission.source_id)
	if scene == null:
		return
	var pressure := province.get_pressure(mission.source_id)
	scene.other_id = province.owner
	scene.converted = clampi(floori(pressure / 100.0 * (LISTENERS + 1)), 0, LISTENERS)
	scene.description = "%s: %s (presja %s)" % [
		_does(mission.source_id, "nawraca", "nawracają"), province.display_name, UIConstants.format_number(pressure)]

# Wymiana to w zasadach dwie misje, ale na mapie jedna podróż: poselstwo tego, kto ją zaczął, tam i z powrotem.
# Odprawione poselstwo widać w turze odmowy.
func _add_envoys(source_id: String, target_id: String, refused: bool) -> void:
	var pair := _closest(source_id, target_id)
	if pair.is_empty():
		return
	var scene := _scene("missionary", pair[1], MapGeometry.shared().town(pair[0]), source_id)
	scene.goal = MapGeometry.shared().town(pair[1])
	scene.other_id = target_id
	scene.refused = refused
	scene.description = "%s: %s → %s%s" % [
		ActionNames.word(source_id, "exchange"), _name(source_id), _name(target_id), " (odmowa)" if refused else ""]

# Pomoc przy kataklizmie: grupka idzie z miasta, które oddało ludzi, i zostaje przy mieście celu do końca kataklizmu.
func _add_aid() -> void:
	var geometry := MapGeometry.shared()
	for province: Province in _state.province_graph.all_provinces():
		for helper_id: String in province.aided_by:
			var home: String = province.aided_by[helper_id]
			if not geometry.has_province(province.id) or not geometry.has_province(home):
				continue
			var scene := _scene("aid", province.id, geometry.town(home), helper_id)
			scene.goal = geometry.town(province.id)
			scene.other_id = province.owner
			scene.description = "Pomoc: %s → %s" % [_name(helper_id), province.display_name]

# Święto: ludzie przy ognisku, u gracza i u NPC.
func _add_feasts() -> void:
	var culture := CultureManager.new()
	for province: Province in _state.province_graph.all_provinces():
		var left := culture.festival_turns_left(_state, province)
		if left == 0:
			continue
		var scene := _scene_in_province("feast", province.id, province.owner)
		if scene != null:
			scene.description = "%s: %s, jeszcze przez %s" % [
				UIConstants.feast_name(province.owner), province.display_name, UIConstants.turns_text(left)]

# ---------- pokój ----------

func _add_peace(province: Province) -> void:
	var limit := PEACE_SCENES_AT_WAR if _troubled.has(province.id) else PEACE_SCENES
	var kinds: Array = PEACE_BY_TERRAIN.get(province.terrain, PEACE_BY_TERRAIN["plains"])
	# Scenki pokojowe biorą miejsca od końca, a pozostałe od początku, więc nowa misja ich nie przestawia.
	var free := MapSpots.land(province.id).slice(_used.get(province.id, 0))
	for kind: String in kinds.slice(0, limit):
		var sea := MapSpots.sea(province.id) if kind == "boat" else Vector2.INF
		if kind == "boat" and sea == Vector2.INF:	# Nowogród jest wybrzeżem w zasadach, ale nie na mapie
			kind = "shepherd"
		var at := sea if kind == "boat" else _next_calm(free)
		if at != Vector2.INF:
			_scene(kind, province.id, at, province.owner).description = "%s: %s" % [PEACE_TEXTS[kind], province.display_name]

func _next_calm(free: Array[Vector2]) -> Vector2:
	while not free.is_empty():
		var at: Vector2 = free.pop_back()
		if _is_calm(at):
			return at
	return Vector2.INF

func _is_calm(at: Vector2) -> bool:
	return not _scenes.any(func(scene: MapScene) -> bool:
		return scene.kind == "battle" and scene.at.distance_to(at) < BATTLE_ROOM)

# ---------- wspólne ----------

func _scene(kind: String, province_id: String, at: Vector2, religion_id: String) -> MapScene:
	var scene := MapScene.new()
	scene.kind = kind
	scene.province_id = province_id
	scene.at = at
	scene.religion_id = religion_id
	scene.phase = absi(hash("%s %s %s" % [kind, province_id, religion_id])) % 1000 / 100.0
	_scenes.append(scene)
	return scene

# Scenka na pierwszym wolnym miejscu prowincji; null tylko dla prowincji bez kształtu.
func _scene_in_province(kind: String, province_id: String, religion_id: String) -> MapScene:
	if not MapGeometry.shared().has_province(province_id):
		return null
	var spots := MapSpots.land(province_id)
	var used: int = _used.get(province_id, 0)
	for i in range(used, spots.size()):
		if _is_calm(spots[i]):
			_used[province_id] = i + 1
			return _scene(kind, province_id, spots[i], religion_id)
	_used[province_id] = spots.size()
	var taken: Array[Vector2] = []
	for scene in _scenes:
		taken.append(scene.at)
	return _scene(kind, province_id, MapSpots.spare(province_id, taken), religion_id)

func _provinces(religion_id: String) -> Array[String]:
	var out: Array[String] = []
	for province: Province in _state.province_graph.provinces_with_owner(religion_id):
		if MapGeometry.shared().has_province(province.id):
			out.append(province.id)
	return out

# [prowincja a, prowincja b] o najbliższych miastach; pusto, gdy któraś religia nie ma ziemi.
func _closest(a: String, b: String) -> Array[String]:
	var out: Array[String] = []
	var best := INF
	for own: String in _provinces(a):
		for foreign: String in _provinces(b):
			var distance := MapGeometry.shared().town(own).distance_to(MapGeometry.shared().town(foreign))
			if distance < best:
				best = distance
				out.assign([own, foreign])
	return out

func _name(religion_id: String) -> String:
	var religion: Religion = _state.get_religion(religion_id)
	return religion_id if religion == null else religion.display_name

# Nazwa religii z czasownikiem w dobrej liczbie: „Islam okupuje”, „Religie Arabskie okupują”.
func _does(religion_id: String, singular: String, plural: String) -> String:
	var religion := _name(religion_id)
	return "%s %s" % [religion, plural if religion.begins_with("Religie ") else singular]

func _place(province_id: String) -> String:
	return _state.province_graph.get_province(province_id).display_name
