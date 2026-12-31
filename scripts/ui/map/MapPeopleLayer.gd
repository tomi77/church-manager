class_name MapPeopleLayer
extends Node2D

# Rysuje i porusza ludzikami. Pozycja zależy tylko od scenki i czasu animacji,
# więc odświeżenie mapy niczego nie przestawia ani nie cofa. Poselstwa mają własny początek i koniec drogi:
# wychodzą, gdy się pojawią, są w gościnie do końca wymiany, a potem wracają, choć w stanie gry już ich nie ma.

const MIN_SCALE := 0.85			# rozmiar ludzika na ekranie: z daleka i z bliska
const MAX_SCALE := 1.9
const SCALE_PER_ZOOM := 0.7
const WALK_SPEED := 16.0		# poseł z wymiany, jednostki mapy na sekundę
const MAX_WALK_SECONDS := 12.0	# dalekie poselstwo idzie szybciej
const MIN_VISIT_SECONDS := 3.0	# wręczenie darów widać także przy szybkim kończeniu tur
const REFUSAL_SECONDS := 2.0
const TOWN_LEFT := 30.0			# tyle pikseli od środka miasta zajmują jego znaki: z lewej i z prawej
const TOWN_RIGHT := 50.0
const ROUTE_STEP := 4.0			# co tyle jednostek mapy sprawdzamy, czy pod drogą jest morze
const SHORT_STRETCH := 6		# krótsze odcinki morza albo lądu nie zmieniają środka podróży
const STEP_SECONDS := 0.22
const HELPER_SPACING := 9.0		# o tyle każdy wspierający poszerza swoją stronę bitwy
const DRAW_MARGIN := 45.0		# zasięg rysunku scenki poza jej punktem
const HIT := {	# obszar trafienia w jednostkach ludzika
	"battle": Rect2(-34, -24, 68, 40), "camp": Rect2(-24, -24, 50, 36), "garrison": Rect2(-22, -24, 44, 36),
	"feast": Rect2(-24, -22, 48, 36),
	"preacher": Rect2(-24, -20, 60, 34), "missionary": Rect2(-10, -18, 20, 30), "aid": Rect2(-18, -20, 36, 32), "farmer": Rect2(-12, -14, 34, 28),
	"shepherd": Rect2(-20, -14, 46, 28), "caravan": Rect2(-28, -14, 60, 28), "monk": Rect2(-9, -14, 20, 28),
	"boat": Rect2(-14, -18, 28, 26),
}
const WANDER := {"shepherd": 9.0, "caravan": 16.0, "monk": 11.0, "boat": MapSpots.BOAT_RANGE}	# ile chodzi w każdą stronę, jednostki mapy

static var animated: bool = true	# przełącznik „Animacje”; zostaje na następną partię

var map: MapCanvas = null
var scenes: Array[MapScene] = []
var time: float = 0.0
var _envoys: Dictionary = {}	# klucz → scenka poselstwa z ostatniego stanu gry
var peace_alpha: float = 0.0:	# widoczność scenek pokojowych
	# Przerysowuje także bez zmiany wartości: rysunek zależy od przesunięcia i przybliżenia mapy.
	set(value):
		peace_alpha = value
		queue_redraw()

# Rysowana właśnie scenka
var _origin := Vector2.ZERO
var _scale: float = 1.0
var _tint := Color.WHITE

func _ready() -> void:
	# Bez tego silnik bierze za obszar rysunku rozmiar siatki w (0, 0) i z bliska nie rysuje niczego.
	RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true, Rect2(Vector2.ZERO, MapGeometry.shared().size))
	visibility_changed.connect(_update_process)	# własny sygnał: przy sygnale rodzica warstwa ma jeszcze stary stan
	_update_process()

func set_scenes(list: Array[MapScene]) -> void:
	var travels := func(scene: MapScene) -> bool: return scene.is_travelling()
	scenes = _with_envoys(list) if list.any(travels) or scenes.any(travels) else list
	_update_process()
	queue_redraw()

# Trwające poselstwo zachowuje swoją scenkę, a skończone dochodzi do domu. Pomoc tylko dochodzi do celu: ludzie tam zostają.
func _with_envoys(list: Array[MapScene]) -> Array[MapScene]:
	var out: Array[MapScene] = []
	var current := {}
	for scene in list:
		if scene.is_travelling():
			var key := [scene.kind, scene.religion_id, scene.province_id if scene.kind == "aid" else scene.other_id, scene.refused]
			if _envoys.has(key):
				scene = _envoys[key]
			else:
				_set_out(scene)
				_envoys[key] = scene	# następne poselstwo z tej listy stanie obok
			current[key] = scene
		out.append(scene)
	for scene in scenes:
		if not scene.is_travelling() or scene in current.values() or not animated:
			continue
		if scene.leaving < 0.0:
			scene.leaving = maxf(time, scene.started + _walk_seconds(scene) + MIN_VISIT_SECONDS)
		if not _is_home(scene):
			out.append(scene)
	_envoys = current
	return out

func _set_out(scene: MapScene) -> void:
	scene.started = time
	var taken: Array = (scenes + _envoys.values()).filter(func(other: MapScene) -> bool:
		return other != scene and other.is_travelling() and other.goal == scene.goal).map(func(other: MapScene) -> int: return other.slot)
	while scene.slot in taken:
		scene.slot += 1
	if scene.refused:
		scene.leaving = time + _walk_seconds(scene) + REFUSAL_SECONDS
	var steps := maxi(1, ceili(scene.at.distance_to(scene.goal) / ROUTE_STEP))
	scene.sea.resize(steps)
	for i in steps:
		scene.sea[i] = 0 if MapSpots.is_land(scene.at.lerp(scene.goal, (i + 0.5) / steps)) else 1
	_smooth(scene.sea, 1)	# jeziorka i zatoki
	_smooth(scene.sea, 0)	# wysepki

# Krótkie odcinki danego rodzaju zlewa z resztą drogi; brzegi trasy zostają na lądzie.
static func _smooth(route: PackedByteArray, kind: int) -> void:
	var from := 0
	while from < route.size():
		var to := from
		while to < route.size() and route[to] == route[from]:
			to += 1
		if route[from] == kind and to - from < SHORT_STRETCH and (kind == 1 or (from > 0 and to < route.size())):
			for i in range(from, to):
				route[i] = 1 - kind
		from = to

static func _walk_seconds(scene: MapScene) -> float:
	return minf(scene.at.distance_to(scene.goal) / WALK_SPEED, MAX_WALK_SECONDS)

# Wróciło (pomoc: rozeszła się po mieście) i nie ma go już w stanie gry.
func _is_over(scene: MapScene) -> bool:
	return scene.is_travelling() and not scene in _envoys.values() and _is_home(scene)

func _is_home(scene: MapScene) -> bool:
	return scene.leaving >= 0.0 and time >= scene.leaving + (0.0 if scene.kind == "aid" else _walk_seconds(scene))

func set_animated(on: bool) -> void:
	animated = on
	_update_process()
	queue_redraw()

func _update_process() -> void:
	set_process(animated and is_visible_in_tree() and not scenes.is_empty())

func _process(delta: float) -> void:
	time += delta
	if scenes.any(_is_over):
		scenes = scenes.filter(func(scene: MapScene) -> bool: return not _is_over(scene))
	queue_redraw()

# ---------- położenie ----------

static func screen_scale(zoom: float) -> float:
	return clampf(zoom * SCALE_PER_ZOOM, MIN_SCALE, MAX_SCALE)

func is_shown(scene: MapScene) -> bool:
	if scene.is_travelling() and animated and _is_home(scene):
		return false
	return not scene.is_peaceful() or peace_alpha > 0.0

# Punkt mapy, w którym scenka jest teraz.
func position_of(scene: MapScene) -> Vector2:
	if scene.is_travelling():
		var way := _journey(scene).x
		return scene.at.lerp(scene.goal, way) + _beside_town(scene) * way / map.zoom
	if not WANDER.has(scene.kind) or not animated:
		return scene.at
	return scene.at + Vector2(sin(_wander_angle(scene)) * WANDER[scene.kind], 0.0)

# W gościnie stoi obok miasta, a nie pod jego ikoną: na zmianę z lewej i z prawej, a kolejne pary wyżej.
func _beside_town(scene: MapScene) -> Vector2:
	var size_ := screen_scale(map.zoom)
	var x := TOWN_RIGHT + 10.0 * size_ if scene.slot % 2 == 1 else -TOWN_LEFT - 36.0 * size_
	return Vector2(x, (-6.0 - 30.0 * (scene.slot / 2)) * size_)

func is_visiting(scene: MapScene) -> bool:
	return scene.is_travelling() and _journey(scene).y == 0.0

# Scenka pod punktem widoku; ta narysowana później leży na wierzchu.
func scene_at(point: Vector2) -> MapScene:
	var size_ := screen_scale(map.zoom)
	for i in range(scenes.size() - 1, -1, -1):
		var scene := scenes[i]
		if is_shown(scene) and _hit_rect(scene).has_point((point - map.to_view(position_of(scene))) / size_):
			return scene
	return null

func _hit_rect(scene: MapScene) -> Rect2:
	var rect: Rect2 = HIT[scene.kind]
	if scene.kind == "battle":	# każdy wspierający poszerza swoją stronę
		return rect.grow_individual(scene.helpers.size() * HELPER_SPACING, 0, scene.other_helpers.size() * HELPER_SPACING, 0)
	if scene.kind == "missionary" and _journey(scene).y == 0.0:	# razem z gospodarzami
		return rect.grow_individual(0, 0, 26, 0)
	return rect

# x: część drogi za sobą, y: 1 naprzód, −1 z powrotem, 0 w gościnie. Bez animacji poseł stoi u celu.
func _journey(scene: MapScene) -> Vector2:
	if not animated:
		return Vector2(1, 0)
	var walk := maxf(_walk_seconds(scene), 0.01)
	if time < scene.started + walk:
		return Vector2((time - scene.started) / walk, 1)
	if scene.kind == "aid" or scene.leaving < 0.0 or time < scene.leaving:
		return Vector2(1, 0)
	return Vector2(maxf(0.0, 1.0 - (time - scene.leaving) / walk), -1)

func _wander_angle(scene: MapScene) -> float:
	return (time + scene.phase) * (5.0 / WANDER[scene.kind])

# ---------- rysunek ----------

func _draw() -> void:
	if map == null:
		return
	_scale = screen_scale(map.zoom) / map.zoom
	var view := Rect2(map.to_map(Vector2.ZERO), map.size / map.zoom)
	for scene in scenes:
		_origin = position_of(scene)
		if not is_shown(scene) or not view.grow(_reach(scene) * _scale).has_point(_origin):
			continue
		_tint = Color(1, 1, 1, peace_alpha if scene.is_peaceful() else 1.0)
		call("_draw_" + scene.kind, scene)

# Jak daleko od punktu scenki sięga rysunek, w jednostkach ludzika.
func _reach(scene: MapScene) -> float:
	return DRAW_MARGIN + HELPER_SPACING * maxi(scene.helpers.size(), scene.other_helpers.size())

func _put(mesh: ArrayMesh, at: Vector2, size_ := 1.0, angle := 0.0, flip := false) -> void:
	# Lustro odwraca także kąt, więc postać po prawej uderza tak samo jak ta po lewej.
	var pose := Transform2D(angle, Vector2.ONE * size_ * _scale, 0.0, Vector2.ZERO)
	if flip:
		pose = Transform2D(Vector2(-1, 0), Vector2(0, 1), Vector2.ZERO) * pose
	pose.origin = _origin + at * _scale
	draw_mesh(mesh, null, pose, _tint)

func _is_stride(scene: MapScene, shift := 0.0) -> bool:
	return animated and int((time + scene.phase + shift) / STEP_SECONDS) % 2 == 0

func _wave(scene: MapScene, speed: float, shift := 0.0) -> float:
	return sin((time + scene.phase) * speed + shift) if animated else 0.0

func _faces_left(scene: MapScene) -> bool:
	return animated and cos(_wander_angle(scene)) < 0.0

func _color(religion_id: String) -> Color:
	return UIConstants.map_color(religion_id)

func _draw_battle(scene: MapScene) -> void:
	_put(MapFigures.prop("dust"), Vector2(0, 9))
	for i in scene.helpers.size():
		_warrior(scene, scene.helpers[i], Vector2(-30 - i * HELPER_SPACING, -12 + i * 3), false, true, i + 5.0)
	for i in scene.other_helpers.size():
		_warrior(scene, scene.other_helpers[i], Vector2(30 + i * HELPER_SPACING, -12 + i * 3), true, true, i + 7.0)
	_warrior(scene, scene.religion_id, Vector2(-22, -4), false, true, 1.0)
	_warrior(scene, scene.other_id, Vector2(22, -5), true, true, 2.0)
	_warrior(scene, scene.religion_id, Vector2(-10, 3), false, false, 0.0)
	_warrior(scene, scene.other_id, Vector2(10, 3), true, false, 0.6)
	var flash := _wave(scene, 5.0)
	if not animated or flash > 0.3:
		_put(MapFigures.prop("spark"), Vector2(0, -8), 1.0 if not animated else 0.6 + flash * 0.5)

func _warrior(scene: MapScene, religion_id: String, at: Vector2, flip: bool, spear: bool, shift: float) -> void:
	var side := -1.0 if flip else 1.0
	var blow := _wave(scene, 5.0, shift)
	at += Vector2(blow * (2.4 if spear else 1.6) * side, 0)
	_put(MapFigures.person(_color(religion_id), MapFigures.hat_for(religion_id, true), blow > 0.0), at, 1.0, 0.0, flip)
	if spear:
		_put(MapFigures.prop("spear"), at + Vector2(3 * side, 0), 1.0, -0.25, flip)
	else:
		_put(MapFigures.prop("sword"), at + Vector2(3.4 * side, -1), 1.0, -0.8 + blow * 0.6, flip)
	_put(MapFigures.prop("shield", _color(religion_id)), at + Vector2(1.6 * side, 2), 1.0, 0.0, flip)

func _draw_garrison(scene: MapScene) -> void:
	_flag(scene, Vector2(0, -1))
	for side: float in [-1.0, 1.0]:
		var at := Vector2(12 * side, 1)
		_put(MapFigures.person(_color(scene.religion_id), MapFigures.hat_for(scene.religion_id, true)), at, 1.0, 0.0, side < 0.0)
		_put(MapFigures.prop("spear"), at + Vector2(5 * side, -1), 1.0, -PI / 2 + _wave(scene, 1.5, side) * 0.06)

func _draw_camp(scene: MapScene) -> void:
	_flag(scene, Vector2(13, -5))
	_put(MapFigures.prop("tent", _color(scene.religion_id)), Vector2(-4, -1))
	var at := Vector2(16 + _wave(scene, 0.8) * 5.0, 3)
	var left := animated and cos((time + scene.phase) * 0.8) < 0.0
	_put(MapFigures.person(_color(scene.religion_id), MapFigures.hat_for(scene.religion_id, true), _is_stride(scene)), at, 1.0, 0.0, left)
	_put(MapFigures.prop("spear"), at + Vector2(-5 if left else 5, -1), 1.0, -PI / 2)

func _flag(scene: MapScene, at: Vector2) -> void:
	_put(MapFigures.prop("pole"), at)
	_put(MapFigures.prop("flag", _color(scene.religion_id)), at + Vector2(0.8, -20), 1.0, _wave(scene, 2.6) * 0.12)

func _draw_feast(scene: MapScene) -> void:
	_put(MapFigures.prop("light"), Vector2(0, -1), 1.15 + _wave(scene, 3.0) * 0.08)
	_dancer(scene, Vector2(-7, -6), false, 0.0)
	_dancer(scene, Vector2(8, -5), true, 1.6)
	_put(MapFigures.prop("fire"), Vector2(0, 3), 1.0 + _wave(scene, 9.0) * 0.08)
	_dancer(scene, Vector2(-15, 3), false, 3.1)
	_dancer(scene, Vector2(15, 3), true, 4.7)

func _dancer(scene: MapScene, at: Vector2, flip: bool, shift: float) -> void:
	var hop := maxf(0.0, _wave(scene, 4.0, shift)) * 2.0
	_put(MapFigures.person(_color(scene.religion_id), MapFigures.hat_for(scene.religion_id, false), _is_stride(scene, shift)),
		at - Vector2(0, hop), 0.9, 0.0, flip)

func _draw_preacher(scene: MapScene) -> void:
	_teacher(scene, Vector2(-12, 0))
	for i in MapScenes.LISTENERS:	# nawróceni stoją najbliżej
		_listener(scene, i, scene.religion_id if i < scene.converted else scene.other_id)

# Poseł z darami: bez poświaty, laski i kaptura, żeby nikt go nie wziął za kaznodzieję.
func _draw_missionary(scene: MapScene) -> void:
	var way := _journey(scene).y
	var envoy := MapFigures.person(_color(scene.religion_id), MapFigures.hat_for(scene.religion_id, false), way != 0.0 and _is_stride(scene))
	if way == 0.0:
		_put(envoy, Vector2.ZERO)
		_put(MapFigures.prop("arm"), Vector2(3, -2), 1.0, 0.7 + _wave(scene, 2.0) * 0.15)
		for i in 2:
			_listener(scene, i, scene.other_id, Vector2(12, 0))
		_put(MapFigures.prop("gift"), Vector2(9, 5))
		return
	var flip := (scene.goal.x - scene.at.x) * way < 0.0
	if _draw_crossing(scene, flip):
		return
	_put(envoy, Vector2.ZERO, 1.0, 0.0, flip)
	if way > 0.0 or scene.refused:	# przyjęte dary zostają u gospodarzy
		_put(MapFigures.prop("gift"), Vector2(-5 if flip else 5, 1), 0.9)

# Łódź zamiast ludzi, gdy droga prowadzi teraz przez morze.
func _draw_crossing(scene: MapScene, flip: bool) -> bool:
	if scene.sea[mini(int(_journey(scene).x * scene.sea.size()), scene.sea.size() - 1)] == 0:
		return false
	_put(MapFigures.prop("boat", _color(scene.religion_id)), Vector2(0, 4 + _wave(scene, 2.0)), 1.0, _wave(scene, 1.6) * 0.06, flip)
	return true

# Kilkoro ludzi z tobołkami, a nie jeden poseł: ci nie wracają.
func _draw_aid(scene: MapScene) -> void:
	var walking := _journey(scene).y != 0.0
	var flip := walking and scene.goal.x < scene.at.x
	if walking and _draw_crossing(scene, flip):
		return
	var places: Array[Vector2] = [Vector2(1, -5), Vector2(-10, 1), Vector2(10, 2)]
	for i in places.size():
		var nod := 0.0 if walking else maxf(0.0, _wave(scene, 2.4, i * 1.7)) * 1.2
		_put(MapFigures.person(_color(scene.religion_id), MapFigures.hat_for(scene.religion_id, false) if i != 1 else "",
			walking and _is_stride(scene, i * 0.1)), places[i] - Vector2(0, nod), 0.9, 0.0, flip)
	_put(MapFigures.prop("gift"), Vector2(-15 if flip else 15, 4), 0.8)
	_put(MapFigures.prop("gift"), Vector2(-5, 6), 0.7)

func _teacher(scene: MapScene, at: Vector2) -> void:
	_put(MapFigures.prop("light"), at + Vector2(0, -6), 1.0 + _wave(scene, 2.0) * 0.06)
	_put(MapFigures.person(_color(scene.religion_id), "hood"), at)
	_put(_staff(scene.religion_id), at + Vector2(-7, 0))
	_put(MapFigures.prop("arm"), at + Vector2(3, -2), 1.0, _wave(scene, 3.0) * 0.35)

func _listener(scene: MapScene, i: int, religion_id: String, shift := Vector2.ZERO) -> void:
	var places: Array[Vector2] = [Vector2(6, 3), Vector2(16, -2), Vector2(23, 4), Vector2(32, 0)]
	var nod := maxf(0.0, _wave(scene, 2.4, i * 1.7)) * 1.2
	var hat := MapFigures.hat_for(religion_id, false) if i % 2 == 0 else ""
	_put(MapFigures.person(_color(religion_id), hat), places[i] + shift - Vector2(0, nod), 0.86, 0.0, true)

func _staff(religion_id: String) -> ArrayMesh:
	return MapFigures.prop("cross" if UIConstants.base_religion(religion_id).ends_with("christianity") else "standard")

func _draw_farmer(scene: MapScene) -> void:
	_put(MapFigures.prop("crops"), Vector2(3, 3))
	_put(MapFigures.person(_color(scene.religion_id), "straw"), Vector2(-5, 0))
	_put(MapFigures.prop("hoe"), Vector2(-2, -1), 1.0, 0.1 + _wave(scene, 3.2) * 0.45)

func _draw_shepherd(scene: MapScene) -> void:
	var left := _faces_left(scene)
	_put(MapFigures.person(_color(scene.religion_id), MapFigures.hat_for(scene.religion_id, false), _is_stride(scene)),
		Vector2(-14, 0), 1.0, 0.0, left)
	_put(MapFigures.prop("staff"), Vector2(-20 if left else -8, 0))
	var flock: Array[Vector2] = [Vector2(4, 4), Vector2(15, -1), Vector2(19, 7)]
	for i in flock.size():
		_put(MapFigures.prop("sheep"), flock[i] + Vector2(_wave(scene, 1.1, i * 2.0) * 2.0, 0), 1.0, 0.0, left)

func _draw_caravan(scene: MapScene) -> void:
	var left := _faces_left(scene)
	var side := -1.0 if left else 1.0
	for x: float in [-20.0, 2.0]:
		_put(MapFigures.prop("camel", _color(scene.religion_id)), Vector2(x * side, absf(_wave(scene, 4.0, x)) * -1.0), 0.9, 0.0, left)
	_put(MapFigures.person(_color(scene.religion_id), "turban", _is_stride(scene)), Vector2(24 * side, 0), 1.0, 0.0, left)

func _draw_monk(scene: MapScene) -> void:
	var left := _faces_left(scene)
	_put(MapFigures.person(_color(scene.religion_id).darkened(0.25), "hood", _is_stride(scene)), Vector2.ZERO, 1.0, 0.0, left)
	_put(MapFigures.prop("staff"), Vector2(-6 if left else 6, 0))

func _draw_boat(scene: MapScene) -> void:
	_put(MapFigures.prop("boat", _color(scene.religion_id)), Vector2(0, _wave(scene, 2.0)), 1.0, _wave(scene, 1.6) * 0.06, _faces_left(scene))
