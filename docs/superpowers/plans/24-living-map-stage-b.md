# Etap 24b: ludziki na mapie — plan wdrożenia

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Na mapie widać ludziki, które robią to, co dzieje się w grze: pracują w czasie pokoju, walczą na granicach, pilnują zajętych prowincji i nawracają.

**Architecture:** `MapScenes.build(state)` zamienia stan gry na listę scenek (`MapScene`), bez losowania. Miejsca dla nich wylicza raz `MapSpots` z kształtów mapy. `MapPeopleLayer` rysuje i porusza scenkami, korzystając z siatek `MapFigures`. `MapView` podpina warstwę, podpowiedzi, kliknięcia i przełącznik **Animacje**. Zasady gry się nie zmieniają.

**Tech Stack:** Godot 4.8, GDScript 2.0, GUT.

**Spec:** `docs/superpowers/specs/24-living-map-design.md`, „Część 24b” i „Jakość”. Ekran wyboru religii to plan 24c.

## Założenia do przyjęcia przez użytkownika

Spec jest przyjęty. Plan rozstrzyga poniższe szczegóły; tak działa prototyp.

1. **Misjonarz chodzi w kółko:** idzie od miasta swojej religii do ziemi drugiej religii, naucza tam 9 sekund i wraca. Na morzu płynie łodzią. Liczba tur do końca misji nie wpływa na jego położenie. Widać go także z daleka.
2. **Kliknięcie w bitwę otwiera prowincję obrońcy,** a w misjonarza tę, przez którą idzie (na morzu tę, do której płynie).
3. **Walka omija zajęte prowincje.** Gdy napastnik okupuje już prowincję, bitwa stoi przy innej, która się broni. Na granicy zajętej toczy się tylko z braku innego miejsca. Gdy to obrońca zajął ziemię napastnika, opis brzmi „Wojna: A – B”, bo napastnik może wtedy tylko odbijać.
4. **Prowincja z walką albo okupacją ma jedną scenkę pokojową** zamiast dwóch–trzech. W małej prowincji scenki pokojowe ustępują też miejsca misjom i garnizonom.
5. **Obozy nie pokazują wspierających.** Stoją tylko przy bitwach. Gdy wróg nie ma już ziemi, obóz ma tylko strona, która ją ma.
6. **Nowogród ma pasterza zamiast łodzi.** W zasadach jest wybrzeżem, ale na mapie leży daleko od morza.
7. **Miasta i ich nazwy leżą nad ludzikami,** więc z daleka nazwa może zakryć kawałek bitwy.
8. **Przełącznik „Animacje” działa do zamknięcia gry,** także w następnej partii. Nie zapisuje się na dysku.
9. **Pierwsze otwarcie mapy trwa o około 0,2 s dłużej,** bo gra raz szuka miejsc dla ludzików.

## Zasady

- Identyfikatory po angielsku, teksty UI, komentarze i commity po polsku z pełnymi znakami. Wcięcia tabulatorami. Węzły przez `%Name`. Sygnały przez `emit_signal("nazwa")`.
- Bloki `diff` są względem stanu po poprzednim zadaniu i pochodzą wprost z gita. Zapisz blok do pliku i nałóż przez `git apply PLIK`. Nowe pliki, także `.uid`, też są w blokach.
- Po dodaniu pliku `.gd` uruchom `godot --headless --path . --import`. Pliki `.uid` z bloków muszą zostać bez zmian.
- Każdy commit kończy się pustą linią i stopką `Co-Authored-By` z instrukcji atrybucji sesji.
- `cmux-assets/` nie trafia do repo, więc `git status` pokaże ten katalog jako nieśledzony. Task 4 zapisuje tam tylko `cmux-assets/spec-24-map-b/`; reszty nie ruszaj.
- **PLIK** oznacza test jednego pliku: `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gtest=res://ŚCIEŻKA -gexit`.
- **TEST** oznacza pełny zestaw w sześciu procesach naraz (około 40 s). Nigdy nie uruchamiaj dwóch zestawów jednocześnie:

```bash
L=/tmp/s24b-gut; mkdir -p $L; rm -f $L/*.log; find tests/ui -name 'test_*.gd' | sort | sed 's|^|res://|' > $L/ui.txt; (godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests/engine -gexit > $L/engine.log 2>&1 & for i in 0 1 2 3 4; do T=$(awk "NR%5==$i" $L/ui.txt | paste -sd, -); godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gexit "-gtest=$T" > $L/ui$i.log 2>&1 & done; wait); grep -hE 'SCRIPT ERROR|Parse Error|Failed\]' $L/*.log | sort | uniq -c; cat $L/*.log | awk '/^Scripts/{s+=$2} /^Tests/{t+=$2} /^Passing Tests/{p+=$3} END{print "SUMA skrypty",s,"testy",t,"przechodzi",p}'
```

GUT po cichu pomija plik, który się nie parsuje, więc zawsze porównuj liczbę skryptów i testów z podaną w kroku. Stan wyjściowy: 95 skryptów, 1494 testy.

## Pliki

| Plik | Odpowiedzialność |
|---|---|
| `scripts/ui/map/MapSpots.gd` | wolne miejsca w prowincji, morze przy brzegu, wspólna granica |
| `scripts/ui/map/MapScene.gd` | dane jednej scenki |
| `scripts/ui/map/MapScenes.gd` | stan gry → lista scenek z opisami |
| `scripts/ui/map/MapFigures.gd` | siatki ludzi, zwierząt i sprzętów |
| `scripts/ui/map/MapPeopleLayer.gd` | rysunek, ruch, trafienie myszą |
| `scripts/ui/map/MapSymbols.gd` | `Pen` udostępniony ludzikom, elipsa |
| `scripts/ui/map/MapView.gd`, `.tscn` | warstwa ludzików, podpowiedzi, kliknięcia, przełącznik |

## Chunk 1: Miejsca i scenki

### Task 1: Miejsca dla ludzików

`MapSpots` wylicza z kształtów mapy, gdzie ludziki mogą stać. Wyniki są stałe i zapamiętane na całe uruchomienie gry.

**Files:**
- Create: `scripts/ui/map/MapSpots.gd`
- Test: `tests/ui/test_map_spots.gd`

- [ ] **Step 1: Testy.** Nałóż blok:

````diff
diff --git a/tests/ui/test_map_spots.gd b/tests/ui/test_map_spots.gd
new file mode 100644
index 0000000..47229a7
--- /dev/null
+++ b/tests/ui/test_map_spots.gd
@@ -0,0 +1,57 @@
+extends GutTest
+
+# Miejsca dla ludzików: leżą tam, gdzie powinny, i nie zasłaniają miast.
+
+func _town_box(id: String) -> Rect2:
+	return Rect2(MapSpots.TOWN_ROOM.position + MapGeometry.shared().town(id), MapSpots.TOWN_ROOM.size)
+
+func test_every_province_has_room_for_people_on_its_own_land() -> void:
+	for id: String in MapGeometry.shared().province_ids():
+		var spots := MapSpots.land(id)
+		assert_between(spots.size(), MapSpots.MIN_SPOTS, MapSpots.MAX_SPOTS, id)
+		for spot in spots:
+			assert_eq(MapGeometry.shared().province_at(spot), id)
+			assert_true(MapSpots.is_land(spot), "%s: %s to jezioro" % [id, spot])
+
+func test_spots_keep_clear_of_towns_and_of_each_other() -> void:
+	for id: String in MapGeometry.shared().province_ids():
+		var spots := MapSpots.land(id)
+		for i in spots.size():
+			for town: String in MapGeometry.shared().province_ids():
+				assert_false(_town_box(town).has_point(spots[i]), "%s zasłania %s" % [id, town])
+			for j in i:
+				assert_gte(spots[i].distance_to(spots[j]), MapSpots.SPOT_GAPS[-1], id)
+
+func test_every_coastal_province_has_room_for_a_boat_at_sea() -> void:
+	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
+	for province: Province in graph.all_provinces():
+		if province.terrain != "coast" or province.id == "nowogrod":	# Nowogród leży daleko od morza
+			continue
+		var at := MapSpots.sea(province.id)
+		assert_ne(at, Vector2.INF, province.id)
+		for side: float in [-1.0, 0.0, 1.0]:	# także na końcach trasy łodzi
+			assert_false(MapSpots.is_land(at + Vector2(side * MapSpots.BOAT_RANGE, 0)), province.id)
+
+func test_only_neighbors_on_land_share_a_border() -> void:
+	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
+	var routes := MapGeometry.shared().routes
+	var ids: Array = MapGeometry.shared().province_ids()
+	for a: String in ids:
+		for b: String in ids:
+			if a >= b:
+				continue
+			var by_sea: bool = routes.has([a, b]) or routes.has([b, a])
+			assert_eq(not MapSpots.border(a, b).is_empty(), graph.are_neighbors(a, b) and not by_sea, "%s – %s" % [a, b])
+	assert_eq(MapSpots.border("lewant", "mezopotamia"), MapSpots.border("mezopotamia", "lewant"))
+
+func test_the_front_lies_on_the_border_away_from_towns() -> void:
+	var at := MapSpots.front("mezopotamia", "lewant")
+	assert_true(MapSpots.border("mezopotamia", "lewant").has(at))
+	assert_false(_town_box("lewant").has_point(at) or _town_box("mezopotamia").has_point(at))
+	assert_eq(MapSpots.front("rzym", "karthago"), Vector2.INF)
+
+func test_the_front_moves_away_from_another_battle() -> void:
+	var first := MapSpots.front("armenia", "lewant")
+	var second := MapSpots.front("anatolia", "lewant", [first] as Array[Vector2])
+	assert_true(MapSpots.border("anatolia", "lewant").has(second))
+	assert_gt(second.distance_to(first), MapSpots.FRONT_TOWN_CAP)
diff --git a/tests/ui/test_map_spots.gd.uid b/tests/ui/test_map_spots.gd.uid
new file mode 100644
index 0000000..884efd5
--- /dev/null
+++ b/tests/ui/test_map_spots.gd.uid
@@ -0,0 +1 @@
+uid://c8u5ghxbqmtqb
````

- [ ] **Step 2: Sprawdź, że testy nie przechodzą.** Uruchom PLIK dla `tests/ui/test_map_spots.gd`. Oczekiwane: plik się nie parsuje, bo nie ma `MapSpots`.

- [ ] **Step 3: Kod.** Nałóż blok:

````diff
diff --git a/scripts/ui/map/MapSpots.gd b/scripts/ui/map/MapSpots.gd
new file mode 100644
index 0000000..2f58272
--- /dev/null
+++ b/scripts/ui/map/MapSpots.gd
@@ -0,0 +1,207 @@
+class_name MapSpots
+extends RefCounted
+
+# Miejsca dla ludzików wyliczone z kształtów mapy: wolne pola w prowincji, morze przy brzegu, odcinek granicy.
+# Kształty się nie zmieniają, więc każde miejsce powstaje raz i zawsze jest takie samo.
+
+const MAX_SPOTS := 5
+const MIN_SPOTS := 3
+const GRID := 13.0
+const TOWN_ROOM := Rect2(-38, -22, 76, 50)	# miasto z nazwą w chwili, gdy pojawiają się scenki
+const TOWN_CAP := 45.0					# dalej od miasta nie jest już lepiej
+const FRONT_TOWN_CAP := 60.0
+const SPOT_GAPS: Array[float] = [40.0, 28.0]	# odstęp scenek; mniejszy dopiero w małej prowincji
+const EDGE_ROOMS: Array[float] = [14.0, 9.0, 5.0]	# od granicy i brzegu; mniej dopiero w wąskiej prowincji
+const SEA_ROOM := 13.0
+const BOAT_RANGE := 10.0					# ile łódź pływa w każdą stronę
+const BORDER_REACH := 2.0
+const BORDER_STEP := 4.0
+const BORDER_MIN := 3						# mniej punktów to róg, nie granica (Jerozolima – Mekka)
+
+static var _spots: Dictionary = {}
+static var _all: Dictionary = {}
+static var _sea: Dictionary = {}
+static var _borders: Dictionary = {}
+static var _boxes: Dictionary = {}	# "land" | "lakes" → prostokąty kształtów, żeby nie sprawdzać odległych
+
+# Wolne miejsca w prowincji, od najlepszego. Mała prowincja ma ich mniej.
+static func land(province_id: String) -> Array[Vector2]:
+	if not _spots.has(province_id):
+		_spots[province_id] = _find_land(province_id)
+	return _spots[province_id]
+
+# Zapas, gdy zabraknie wolnych miejsc: punkt prowincji poza miastami, najdalej od zajętych.
+static func spare(province_id: String, taken: Array[Vector2]) -> Vector2:
+	if not _all.has(province_id):
+		_all[province_id] = _candidates(province_id, EDGE_ROOMS[-1])
+	var best := Vector2.INF
+	var best_room := -1.0
+	for candidate: Array in _all[province_id]:
+		var room := INF
+		for other in taken:
+			room = minf(room, other.distance_to(candidate[1]))
+		if room > best_room:
+			best = candidate[1]
+			best_room = room
+	return best
+
+# Miejsce na łódź najbliżej miasta; Vector2.INF, gdy w pobliżu nie ma morza.
+static func sea(province_id: String) -> Vector2:
+	if not _sea.has(province_id):
+		_sea[province_id] = _find_sea(province_id)
+	return _sea[province_id]
+
+# Punkty wspólnej granicy lądowej; pusto dla prowincji, które się nie stykają (także dla szlaków morskich).
+static func border(a: String, b: String) -> PackedVector2Array:
+	var key := "%s %s" % ([a, b] if a < b else [b, a])
+	if not _borders.has(key):
+		_borders[key] = _find_border(a, b) if a < b else _find_border(b, a)
+	return _borders[key]
+
+# Punkt granicy daleko od miast i od bitew, które już stoją w innych miejscach.
+static func front(a: String, b: String, battles: Array[Vector2] = []) -> Vector2:
+	var best := Vector2.INF
+	var best_room := -INF
+	var towns := _towns_near(MapGeometry.shared().bounds(a).merge(MapGeometry.shared().bounds(b)))
+	for point in border(a, b):
+		var room := minf(_town_distance(point, towns), FRONT_TOWN_CAP)
+		for battle in battles:
+			room = minf(room, point.distance_to(battle) - FRONT_TOWN_CAP)
+		if room > best_room:
+			best = point
+			best_room = room
+	return best
+
+static func is_land(point: Vector2) -> bool:
+	return _in_shapes(point, "land") and not _in_shapes(point, "lakes")
+
+static func _find_land(province_id: String) -> Array[Vector2]:
+	var out: Array[Vector2] = []
+	for gap in SPOT_GAPS:
+		for edge in EDGE_ROOMS:
+			out = _spread(_candidates(province_id, edge), gap)
+			if out.size() >= MIN_SPOTS:
+				return out
+	return out
+
+# [ocena, punkt]: najlepiej daleko od miast i tam, gdzie jest mało gór i drzew.
+static func _candidates(province_id: String, edge: float) -> Array:
+	var geometry := MapGeometry.shared()
+	var box := geometry.bounds(province_id)
+	var rooms: Array[PackedVector2Array] = []
+	for polygon in geometry.polygons(province_id):
+		for inner in Geometry2D.offset_polygon(polygon, -edge):
+			if not Geometry2D.is_polygon_clockwise(inner):
+				rooms.append(inner)
+	var towns := _towns_near(box)
+	var symbols := _symbols_in(box.grow(20.0))
+	var out: Array = []
+	var y := box.position.y
+	while y < box.end.y:
+		var x := box.position.x
+		while x < box.end.x:
+			var point := Vector2(x, y)
+			x += GRID
+			if not _in_any(point, rooms):
+				continue
+			var room := _town_distance(point, towns)
+			if room > 0.0 and not _in_shapes(point, "lakes"):
+				out.append([minf(room, TOWN_CAP) - 8.0 * _crowd(point, symbols), point])
+		y += GRID
+	out.sort_custom(func(p: Array, q: Array) -> bool: return p[0] > q[0] if p[0] != q[0] else p[1] < q[1])
+	return out
+
+static func _spread(candidates: Array, gap: float) -> Array[Vector2]:
+	var out: Array[Vector2] = []
+	for candidate: Array in candidates:
+		var point: Vector2 = candidate[1]
+		if out.all(func(other: Vector2) -> bool: return other.distance_to(point) >= gap):
+			out.append(point)
+			if out.size() == MAX_SPOTS:
+				break
+	return out
+
+static func _find_sea(province_id: String) -> Vector2:
+	var town := MapGeometry.shared().town(province_id)
+	var world := Rect2(Vector2.ZERO, MapGeometry.shared().size).grow(-SEA_ROOM * 2.0)
+	var towns := _towns_near(Rect2(town, Vector2.ZERO).grow(150.0))
+	for ring in range(3, 16):
+		for i in 24:
+			var point := town + Vector2.from_angle(TAU * i / 24.0) * ring * 10.0
+			if not world.has_point(point) or _town_distance(point, towns) == 0.0 or is_land(point):
+				continue
+			var free := true
+			for k in 8:	# łódź pływa w poziomie, więc na boki potrzebuje więcej miejsca
+				free = free and not is_land(point + Vector2.from_angle(TAU * k / 8.0) * Vector2(SEA_ROOM * 2.0, SEA_ROOM))
+			if free:
+				return point
+	return Vector2.INF
+
+static func _find_border(a: String, b: String) -> PackedVector2Array:
+	var geometry := MapGeometry.shared()
+	var out := PackedVector2Array()
+	if not geometry.bounds(a).grow(BORDER_REACH).intersects(geometry.bounds(b)):
+		return out
+	var near: Array[PackedVector2Array] = []
+	for polygon in geometry.polygons(b):
+		near.append_array(Geometry2D.offset_polygon(polygon, BORDER_REACH))
+	for polygon in geometry.polygons(a):
+		for i in polygon.size():
+			var from := polygon[i]
+			var to := polygon[(i + 1) % polygon.size()]
+			var steps := maxi(1, roundi(from.distance_to(to) / BORDER_STEP))
+			for k in steps:
+				var point := from.lerp(to, float(k) / steps)
+				if _in_any(point, near):
+					out.append(point)
+	return out if out.size() >= BORDER_MIN else PackedVector2Array()
+
+static func _symbols_in(box: Rect2) -> PackedVector2Array:
+	var out := PackedVector2Array()
+	for flat: Array in MapGeometry.shared().symbols["near"].values():
+		for i in range(0, flat.size(), 3):
+			var at := Vector2(flat[i], flat[i + 1])
+			if box.has_point(at):
+				out.append(at)
+	return out
+
+static func _crowd(point: Vector2, symbols: PackedVector2Array) -> int:
+	var count := 0
+	for symbol in symbols:
+		if absf(symbol.x - point.x) < 20.0 and absf(symbol.y - point.y) < 13.0:
+			count += 1
+	return count
+
+static func _towns_near(box: Rect2) -> PackedVector2Array:
+	var out := PackedVector2Array()
+	for id: String in MapGeometry.shared().province_ids():
+		if box.grow(TOWN_CAP * 2.0).has_point(MapGeometry.shared().town(id)):
+			out.append(MapGeometry.shared().town(id))
+	return out
+
+# Odległość od najbliższego miasta razem z nazwą; 0 = punkt na nim leży.
+static func _town_distance(point: Vector2, towns: PackedVector2Array) -> float:
+	var best := INF
+	for town in towns:
+		var away := point - town
+		best = minf(best, away.distance_to(away.clamp(TOWN_ROOM.position, TOWN_ROOM.end)))
+	return best
+
+static func _in_shapes(point: Vector2, what: String) -> bool:
+	var shapes: Array[PackedVector2Array] = MapGeometry.shared().get(what)
+	if not _boxes.has(what):
+		_boxes[what] = shapes.map(func(shape: PackedVector2Array) -> Rect2:
+			var box := Rect2(shape[0], Vector2.ZERO)
+			for corner in shape:
+				box = box.expand(corner)
+			return box)
+	for i in shapes.size():
+		if _boxes[what][i].has_point(point) and Geometry2D.is_point_in_polygon(point, shapes[i]):
+			return true
+	return false
+
+static func _in_any(point: Vector2, polygons: Array[PackedVector2Array]) -> bool:
+	for polygon in polygons:
+		if Geometry2D.is_point_in_polygon(point, polygon):
+			return true
+	return false
diff --git a/scripts/ui/map/MapSpots.gd.uid b/scripts/ui/map/MapSpots.gd.uid
new file mode 100644
index 0000000..04fde88
--- /dev/null
+++ b/scripts/ui/map/MapSpots.gd.uid
@@ -0,0 +1 @@
+uid://60xj5ywaf5at
````

Potem `godot --headless --path . --import` i `git status --short`: pliki `.uid` mają zostać takie jak w bloku.

- [ ] **Step 4: PLIK dla `tests/ui/test_map_spots.gd`, potem TEST.** Oczekiwane: brak linii o błędach, 96 skryptów, 1500 testów, wszystkie przechodzą.

- [ ] **Step 5: Commit**

```bash
git add tests/ui/test_map_spots.gd tests/ui/test_map_spots.gd.uid scripts/ui/map/MapSpots.gd scripts/ui/map/MapSpots.gd.uid
git commit -m "feat: miejsca dla ludzików na mapie (spec 24b)"
```

### Task 2: Scenki ze stanu gry

`MapScenes.build(state)` mówi, kto gdzie stoi i co robi. Tylko odczytuje stan.

**Files:**
- Create: `scripts/ui/map/MapScene.gd`, `scripts/ui/map/MapScenes.gd`
- Test: `tests/ui/test_map_scenes.gd`

- [ ] **Step 1: Testy.** Nałóż blok:

````diff
diff --git a/tests/ui/test_map_scenes.gd b/tests/ui/test_map_scenes.gd
new file mode 100644
index 0000000..d3837d2
--- /dev/null
+++ b/tests/ui/test_map_scenes.gd
@@ -0,0 +1,249 @@
+extends GutTest
+
+# Scenki mówią to, co stan gry: kto z kim walczy, kto okupuje i kto nawraca (spec 24b).
+
+const GameStateScript := preload("res://scripts/engine/GameState.gd")
+const EAST := "eastern_christianity"
+const WEST := "western_christianity"
+const COPTIC := "coptic_christianity"
+const ZORO := "zoroastrianism"
+const SLAVIC := "slavic_paganism"
+
+var _state: Node
+
+func before_each() -> void:
+	_state = GameStateScript.new()
+	add_child_autofree(_state)
+	_state.initialize("islam", ReligionLoader.load_from_file("res://data/religions_historical.json"),
+		ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json"))
+
+func _war(attacker: String, defender: String) -> War:
+	var war := War.new()
+	war.attacker_id = attacker
+	war.defender_id = defender
+	_state.active_wars.append(war)
+	return war
+
+func _preacher(source: String, province_id: String, pressure: float) -> void:
+	var mission := PreacherMission.new()
+	mission.source_id = source
+	mission.province_id = province_id
+	_state.preacher_missions.append(mission)
+	_state.province_graph.get_province(province_id).pressure[source] = pressure
+
+func _missionary(source: String, target: String) -> void:
+	var mission := MissionaryMission.new()
+	mission.source_id = source
+	mission.target_id = target
+	_state.missionary_missions.append(mission)
+
+func _owner(province_id: String) -> String:
+	return _state.province_graph.get_province(province_id).owner
+
+func _of(kind: String) -> Array:
+	return MapScenes.build(_state).filter(func(scene: MapScene) -> bool: return scene.kind == kind)
+
+func _peaceful_in(province_id: String) -> Array:
+	return MapScenes.build(_state).filter(func(scene: MapScene) -> bool:
+		return scene.is_peaceful() and scene.province_id == province_id)
+
+func _picture() -> Array:
+	return MapScenes.build(_state).map(func(scene: MapScene) -> Array:
+		return [scene.kind, scene.province_id, scene.at, scene.goal, scene.phase])
+
+# ---------- pokój ----------
+
+func test_a_peaceful_world_shows_two_or_three_scenes_in_every_province() -> void:
+	for province: Province in _state.province_graph.all_provinces():
+		var scenes := _peaceful_in(province.id)
+		assert_between(scenes.size(), 2, MapScenes.PEACE_SCENES, province.id)
+		for scene: MapScene in scenes:
+			assert_eq(scene.religion_id, province.owner)
+			if province.id != "nowogrod":
+				assert_has(MapScenes.PEACE_BY_TERRAIN[province.terrain], scene.kind)
+			assert_string_contains(scene.description, province.display_name)
+	for scene in MapScenes.build(_state):
+		assert_true(scene.is_peaceful(), scene.kind)
+
+func test_boats_stay_at_sea_and_the_rest_on_land() -> void:
+	for scene in MapScenes.build(_state):
+		assert_eq(MapSpots.is_land(scene.at), scene.kind != "boat", "%s w %s" % [scene.kind, scene.province_id])
+
+func test_a_coast_without_the_sea_gets_a_shepherd_instead_of_a_boat() -> void:
+	var kinds := _peaceful_in("nowogrod").map(func(scene: MapScene) -> String: return scene.kind)
+	assert_has(kinds, "shepherd")
+	assert_does_not_have(kinds, "boat")
+
+func test_the_same_state_always_gives_the_same_picture() -> void:
+	_war("islam", EAST)
+	_preacher(WEST, "karthago", 40.0)
+	_missionary(COPTIC, WEST)
+	assert_eq(_picture(), _picture())
+
+func test_a_new_preacher_does_not_move_the_peaceful_scenes() -> void:
+	var places := func() -> Array: return _peaceful_in("persja").map(func(scene: MapScene) -> Vector2: return scene.at)
+	var before: Array = places.call()
+	_preacher("islam", "persja", 60.0)
+	assert_eq(places.call(), before)
+
+# ---------- wojna ----------
+
+func test_a_war_is_fought_on_the_common_border_in_two_places_at_most() -> void:
+	_war(WEST, SLAVIC)
+	var battles := _of("battle")
+	assert_eq(battles.size(), MapScenes.FRONTS_PER_WAR)
+	assert_gte(battles[0].at.distance_to(battles[1].at), MapScenes.FRONT_GAP)
+	for scene: MapScene in battles:
+		assert_eq(_owner(scene.province_id), SLAVIC, "kliknięcie otwiera atakowaną prowincję")
+		assert_true(MapSpots.border("italia_polnocna", scene.province_id).has(scene.at))
+		assert_string_contains(scene.description, "atakuje: ")
+	assert_eq(_of("camp").size(), 0)
+
+func test_each_side_stands_by_its_own_land() -> void:
+	_war("islam", EAST)
+	for scene: MapScene in _of("battle"):
+		var foe_is_left := MapGeometry.shared().town(scene.province_id).x < MapGeometry.shared().town("mezopotamia").x
+		assert_eq(scene.religion_id, EAST if foe_is_left else "islam", scene.province_id)
+
+func test_supporters_stand_on_the_side_they_help() -> void:
+	var war := _war("islam", EAST)
+	war.ally_supporters.append(COPTIC)
+	war.coalition_supporters[ZORO] = "islam"
+	for scene: MapScene in _of("battle"):
+		var islam_left := scene.religion_id == "islam"
+		assert_eq(scene.helpers if islam_left else scene.other_helpers, [ZORO])
+		assert_eq(scene.other_helpers if islam_left else scene.helpers, [COPTIC])
+		assert_string_contains(scene.description, "Po stronie Islam: Zoroastryzm")
+
+func test_sides_without_a_common_border_wait_in_camps_at_home() -> void:
+	_war(WEST, COPTIC)
+	assert_eq(_of("battle").size(), 0)
+	var camps := _of("camp")
+	assert_eq(camps.map(func(scene: MapScene) -> String: return scene.religion_id), [WEST, COPTIC])
+	for scene: MapScene in camps:
+		assert_eq(_owner(scene.province_id), scene.religion_id)
+	assert_eq(camps.map(func(scene: MapScene) -> String: return scene.province_id), ["rzym", "aleksandria"], "najbliżej wroga")
+	assert_eq(camps[0].description, "Obóz: Chrześcijaństwo Zachodnie. Wojna z: Koptyjski Kościół")
+
+func test_a_war_against_a_religion_without_land_still_shows_a_camp() -> void:
+	_war(ZORO, "judaism")
+	assert_eq(_of("camp").map(func(scene: MapScene) -> String: return scene.religion_id), [ZORO])
+
+func test_an_occupied_province_has_a_garrison_and_the_fight_moves_on() -> void:
+	var war := _war("islam", EAST)
+	war.contested_provinces.append("lewant")
+	var garrisons := _of("garrison")
+	assert_eq(garrisons.size(), 1)
+	assert_eq([garrisons[0].province_id, garrisons[0].religion_id], ["lewant", "islam"])
+	assert_eq(garrisons[0].description, "Islam okupuje: Lewant")
+	war.contested_provinces.assign(["armenia"])
+	assert_eq(_of("battle")[0].province_id, "lewant", "najpierw walka o prowincję, która się broni")
+	assert_string_contains(_of("battle")[0].description, "Islam atakuje: Lewant")
+	war.contested_provinces.assign(["armenia", "lewant", "jerozolima"])
+	for scene: MapScene in _of("battle"):
+		assert_eq(scene.description, "Wojna: Islam – Chrześcijaństwo Wschodnie")
+
+func test_a_defender_who_takes_land_gets_a_garrison_and_a_neutral_description() -> void:
+	_war("islam", EAST).counter_provinces.append("mezopotamia")
+	var garrison: MapScene = _of("garrison")[0]
+	assert_eq([garrison.province_id, garrison.religion_id], ["mezopotamia", EAST])
+	assert_eq(_peaceful_in("mezopotamia").size(), MapScenes.PEACE_SCENES_AT_WAR)
+	for scene: MapScene in _of("battle"):
+		assert_eq(scene.description, "Wojna: Islam – Chrześcijaństwo Wschodnie", "napastnik może teraz tylko odbijać")
+
+func test_the_fight_avoids_the_attackers_occupied_land_too() -> void:
+	var war := _war(EAST, "islam")
+	for id: String in ["lewant", "armenia"]:
+		war.counter_provinces.assign([id])
+		var free := "armenia" if id == "lewant" else "lewant"
+		assert_true(MapSpots.border(free, "mezopotamia").has(_of("battle")[0].at), "zajęta: " + id)
+
+func test_battles_of_different_wars_do_not_cover_each_other() -> void:
+	_war(EAST, SLAVIC)
+	_war("islam", EAST)
+	_war("islam", ZORO)
+	var battles := _of("battle")
+	assert_gte(battles.size(), 3)
+	for i in battles.size():
+		for j in i:
+			assert_gte(battles[i].at.distance_to(battles[j].at), MapScenes.BATTLE_ROOM, "%s – %s" % [battles[i].description, battles[j].description])
+
+func test_trouble_leaves_fewer_peaceful_scenes() -> void:
+	_war("islam", EAST).contested_provinces.append("lewant")
+	for id: String in ["lewant", "mezopotamia", "armenia"]:
+		assert_lte(_peaceful_in(id).size(), MapScenes.PEACE_SCENES_AT_WAR, id)
+	assert_gt(_peaceful_in("egipt").size(), MapScenes.PEACE_SCENES_AT_WAR)
+
+func test_nothing_else_stands_on_a_battle() -> void:
+	_war("islam", EAST).contested_provinces.assign(["armenia", "lewant"])
+	_war(WEST, SLAVIC)
+	for id: String in ["persja", "mezopotamia", "panonia", "morawy"]:
+		_preacher(COPTIC, id, 40.0)
+	for battle: MapScene in _of("battle"):
+		for scene in MapScenes.build(_state):
+			if scene.kind not in ["battle", "boat"]:
+				assert_gte(scene.at.distance_to(battle.at), MapScenes.BATTLE_ROOM, "%s w %s" % [scene.kind, scene.province_id])
+
+func test_an_ended_war_leaves_no_soldiers() -> void:
+	var war := _war("islam", EAST)
+	war.contested_provinces.append("lewant")
+	war.state = "ENDED"
+	assert_eq(_of("battle") + _of("garrison") + _of("camp"), [])
+
+# ---------- nawracanie ----------
+
+func test_a_preacher_wins_more_listeners_as_pressure_grows() -> void:
+	for step: Array in [[0.0, 0], [45.0, 2], [72.0, 3], [100.0, 4]]:
+		_state.preacher_missions.clear()
+		_preacher("islam", "persja", step[0])
+		var scene: MapScene = _of("preacher")[0]
+		assert_eq(scene.converted, step[1], "presja %s" % step[0])
+		assert_eq([scene.province_id, scene.religion_id, scene.other_id], ["persja", "islam", ZORO])
+	assert_eq(_of("preacher")[0].description, "Islam nawraca: Persja (presja 100)")
+
+func test_a_preacher_leaves_the_picture_once_the_province_is_converted() -> void:
+	_preacher("islam", "persja", 90.0)
+	_state.province_graph.get_province("persja").owner = "islam"
+	assert_eq(_of("preacher"), [])
+
+func test_missions_in_one_province_never_vanish_or_cover_each_other() -> void:
+	for source: String in ["islam", WEST, COPTIC, ZORO, SLAVIC]:	# Jerozolima ma mniej miejsc niż misji
+		_preacher(source, "jerozolima", 40.0)
+	var places: Array = _of("preacher").map(func(scene: MapScene) -> Vector2: return scene.at)
+	assert_eq(places.size(), 5)
+	for i in places.size():
+		for j in i:
+			assert_ne(places[i], places[j])
+
+func test_a_crowded_province_keeps_everyone_on_its_own_land() -> void:
+	for province: Province in _state.province_graph.all_provinces():
+		_state.preacher_missions.clear()
+		for source: String in ["islam", WEST, EAST, COPTIC, ZORO, SLAVIC, "arabian_paganism"]:
+			_preacher(source, province.id, 40.0)
+		var scenes := _of("preacher")
+		assert_eq(scenes.size(), 6, province.id)
+		for i in scenes.size():
+			assert_eq(MapGeometry.shared().province_at(scenes[i].at), province.id)
+			for j in i:
+				assert_gt(scenes[i].at.distance_to(scenes[j].at), 10.0, province.id)
+
+func test_two_missionaries_teach_in_different_places() -> void:
+	_missionary(COPTIC, WEST)
+	_missionary(EAST, WEST)
+	var scenes := _of("missionary")
+	assert_eq(scenes[0].province_id, scenes[1].province_id)
+	assert_ne(scenes[0].goal, scenes[1].goal)
+
+func test_a_missionary_walks_from_the_sender_to_the_receiver() -> void:
+	_missionary(COPTIC, WEST)
+	var scene: MapScene = _of("missionary")[0]
+	assert_eq(_owner(MapGeometry.shared().province_at(scene.at)), COPTIC)
+	assert_eq(MapGeometry.shared().province_at(scene.goal), scene.province_id)
+	assert_eq(_owner(scene.province_id), WEST)
+	assert_eq(scene.description, "Misjonarz: Koptyjski Kościół → Chrześcijaństwo Zachodnie")
+
+func test_a_religion_without_land_has_no_people() -> void:
+	_missionary("judaism", WEST)
+	_war("judaism", EAST)
+	for scene in MapScenes.build(_state):
+		assert_ne(scene.religion_id, "judaism", scene.kind)
diff --git a/tests/ui/test_map_scenes.gd.uid b/tests/ui/test_map_scenes.gd.uid
new file mode 100644
index 0000000..67e0ab5
--- /dev/null
+++ b/tests/ui/test_map_scenes.gd.uid
@@ -0,0 +1 @@
+uid://r561m4usjulj
````

- [ ] **Step 2: Sprawdź, że testy nie przechodzą.** Uruchom PLIK dla `tests/ui/test_map_scenes.gd`. Oczekiwane: plik się nie parsuje, bo nie ma `MapScene` i `MapScenes`.

- [ ] **Step 3: Kod.** Nałóż blok:

````diff
diff --git a/scripts/ui/map/MapScene.gd b/scripts/ui/map/MapScene.gd
new file mode 100644
index 0000000..19d196b
--- /dev/null
+++ b/scripts/ui/map/MapScene.gd
@@ -0,0 +1,22 @@
+class_name MapScene
+extends RefCounted
+
+# Jedna scenka z ludzikami na mapie. Same dane: tworzy je MapScenes, rysuje MapPeopleLayer.
+
+const PEACE_KINDS: Array[String] = ["farmer", "shepherd", "caravan", "monk", "boat"]
+
+var kind: String = ""			# jeden z PEACE_KINDS | battle | camp | garrison | preacher | missionary
+var province_id: String = ""	# tę prowincję otwiera kliknięcie
+var at := Vector2.ZERO			# punkt mapy
+var goal := Vector2.ZERO		# missionary: dokąd idzie z at
+var religion_id: String = ""	# czyje to ludziki; w bitwie strona po lewej
+var other_id: String = ""		# w bitwie strona po prawej, u nauczających słuchacze
+var helpers: Array[String] = []			# wspierający stronę po lewej
+var other_helpers: Array[String] = []	# wspierający stronę po prawej
+var converted: int = 0			# preacher: ilu słuchaczy ma już kolor kaznodziei
+var description: String = ""
+var phase: float = 0.0			# przesunięcie animacji, żeby scenki nie ruszały się równo
+
+# Scenki pokojowe widać dopiero z bliska.
+func is_peaceful() -> bool:
+	return kind in PEACE_KINDS
diff --git a/scripts/ui/map/MapScene.gd.uid b/scripts/ui/map/MapScene.gd.uid
new file mode 100644
index 0000000..789546d
--- /dev/null
+++ b/scripts/ui/map/MapScene.gd.uid
@@ -0,0 +1 @@
+uid://pfscc50tbrfn
diff --git a/scripts/ui/map/MapScenes.gd b/scripts/ui/map/MapScenes.gd
new file mode 100644
index 0000000..d8aed00
--- /dev/null
+++ b/scripts/ui/map/MapScenes.gd
@@ -0,0 +1,228 @@
+class_name MapScenes
+extends RefCounted
+
+# Co robią ludziki: zamienia bieżący stan gry na scenki. Tylko odczyt, bez losowania,
+# więc ten sam stan daje zawsze te same scenki w tych samych miejscach (spec 24b).
+
+const FRONTS_PER_WAR := 2
+const FRONT_GAP := 130.0		# dwie walki jednej wojny nie zlewają się nawet z daleka
+const BATTLE_ROOM := 55.0		# inne scenki nie wchodzą na bitwę
+const PEACE_SCENES := 3
+const PEACE_SCENES_AT_WAR := 1
+const LISTENERS := 4
+const PEACE_BY_TERRAIN := {
+	"plains": ["farmer", "shepherd", "monk"],
+	"fertile": ["farmer", "shepherd", "caravan"],
+	"desert": ["caravan", "shepherd", "monk"],
+	"mountains": ["shepherd", "monk", "farmer"],
+	"coast": ["boat", "farmer", "monk"],
+}
+const PEACE_TEXTS := {
+	"farmer": "Rolnik uprawia pole",
+	"shepherd": "Pasterz pilnuje owiec",
+	"caravan": "Karawana w drodze",
+	"monk": "Pielgrzym w drodze",
+	"boat": "Łódź rybacka",
+}
+
+var _state: Node
+var _scenes: Array[MapScene] = []
+var _used: Dictionary = {}		# prowincja → ile wolnych miejsc już zajęto
+var _troubled: Dictionary = {}	# prowincje z walką albo okupacją
+
+static func build(state: Node) -> Array[MapScene]:
+	var builder := MapScenes.new()
+	builder._state = state
+	var wars: Array = state.active_wars.filter(func(war: War) -> bool: return war.state != "ENDED")
+	# Najpierw wszystkie bitwy, bo omijają je pozostałe scenki.
+	var without_front: Array = wars.filter(func(war: War) -> bool: return not builder._add_battles(war))
+	for war: War in wars:
+		builder._add_garrisons(war)
+	for war: War in without_front:
+		builder._add_camp(war.attacker_id, war.defender_id)
+		builder._add_camp(war.defender_id, war.attacker_id)
+	for mission: PreacherMission in state.preacher_missions:
+		builder._add_preacher(mission)
+	for mission: MissionaryMission in state.missionary_missions:
+		builder._add_missionary(mission)
+	for province: Province in state.province_graph.all_provinces():
+		if MapGeometry.shared().has_province(province.id):
+			builder._add_peace(province)
+	return builder._scenes
+
+# ---------- wojna ----------
+
+# Zwraca false, gdy strony nie mają wspólnej granicy lądowej.
+func _add_battles(war: War) -> bool:
+	var occupied := WarManager.new().occupied_provinces(war, _state)
+	var battles: Array[Vector2] = []
+	battles.assign(_scenes.map(func(scene: MapScene) -> Vector2: return scene.at))	# na razie są tu same bitwy
+	var pairs: Array = []	# [okupowana, −długość granicy, prowincja napastnika, prowincja obrońcy]
+	for own: String in _provinces(war.attacker_id):
+		for foreign: String in _provinces(war.defender_id):
+			var length := MapSpots.border(own, foreign).size()
+			if length > 0:
+				pairs.append([occupied.has(own) or occupied.has(foreign), -length, own, foreign])
+	pairs.sort()	# tam, gdzie prowincja jest już zajęta, walka toczy się tylko z braku innego miejsca
+	var fronts: Array[Vector2] = []
+	for pair: Array in pairs:
+		var at := MapSpots.front(pair[2], pair[3], battles + fronts)
+		if fronts.any(func(other: Vector2) -> bool: return other.distance_to(at) < FRONT_GAP):
+			continue
+		_add_battle(war, pair[2], pair[3], at)
+		fronts.append(at)
+		if fronts.size() == FRONTS_PER_WAR:
+			break
+	return not fronts.is_empty()
+
+func _add_battle(war: War, own: String, foreign: String, at: Vector2) -> void:
+	var scene := _scene("battle", foreign, at, war.attacker_id)
+	scene.other_id = war.defender_id
+	var sm := SupportManager.new()
+	scene.helpers = sm.supporters(war, war.attacker_id)
+	scene.other_helpers = sm.supporters(war, war.defender_id)
+	# Napastnik, któremu zajęto ziemię, może ją tylko odbijać, a prowincji już zajętej nie atakuje.
+	var wm := WarManager.new()
+	var strikes: bool = wm.provinces_occupied_by(war, war.defender_id, _state).is_empty() \
+			and not wm.provinces_occupied_by(war, war.attacker_id, _state).has(foreign)
+	var lines: Array[String] = []
+	lines.append("%s atakuje: %s" % [_name(war.attacker_id), _place(foreign)] if strikes
+		else "Wojna: %s – %s" % [_name(war.attacker_id), _name(war.defender_id)])
+	for side: Array in [[war.attacker_id, scene.helpers], [war.defender_id, scene.other_helpers]]:
+		if not side[1].is_empty():
+			lines.append("Po stronie %s: %s" % [_name(side[0]), ", ".join(side[1].map(_name))])
+	scene.description = "\n".join(lines)
+	if MapGeometry.shared().town(own).x > MapGeometry.shared().town(foreign).x:	# każdy stoi od strony swojej ziemi
+		scene.religion_id = war.defender_id
+		scene.other_id = war.attacker_id
+		var left := scene.other_helpers
+		scene.other_helpers = scene.helpers
+		scene.helpers = left
+	_troubled[own] = true
+	_troubled[foreign] = true
+
+func _add_garrisons(war: War) -> void:
+	var wm := WarManager.new()
+	for side: String in [war.attacker_id, war.defender_id]:
+		for id: String in wm.provinces_occupied_by(war, side, _state):
+			_troubled[id] = true
+			var scene := _scene_in_province("garrison", id, side)
+			if scene != null:
+				scene.description = "%s okupuje: %s" % [_name(side), _place(id)]
+
+# Obóz stoi w prowincji najbliższej ziemi wroga, a gdy wróg nie ma ziemi, w pierwszej własnej.
+func _add_camp(side: String, enemy: String) -> void:
+	var pair := _closest(side, enemy)
+	var home: Array[String] = _provinces(side) if pair.is_empty() else pair
+	if home.is_empty():
+		return
+	var scene := _scene_in_province("camp", home[0], side)
+	if scene != null:
+		scene.description = "Obóz: %s. Wojna z: %s" % [_name(side), _name(enemy)]
+
+# ---------- nawracanie ----------
+
+func _add_preacher(mission: PreacherMission) -> void:
+	var province: Province = _state.province_graph.get_province(mission.province_id)
+	if province == null or province.owner == mission.source_id:
+		return
+	var scene := _scene_in_province("preacher", province.id, mission.source_id)
+	if scene == null:
+		return
+	var pressure := province.get_pressure(mission.source_id)
+	scene.other_id = province.owner
+	scene.converted = clampi(floori(pressure / 100.0 * (LISTENERS + 1)), 0, LISTENERS)
+	scene.description = "%s nawraca: %s (presja %s)" % [
+		_name(mission.source_id), province.display_name, UIConstants.format_number(pressure)]
+
+func _add_missionary(mission: MissionaryMission) -> void:
+	var pair := _closest(mission.source_id, mission.target_id)
+	if pair.is_empty():
+		return
+	var scene := _scene_in_province("missionary", pair[1], mission.source_id)
+	if scene == null:
+		return
+	scene.goal = scene.at	# naucza na wolnym miejscu obok miasta celu
+	scene.at = MapGeometry.shared().town(pair[0])
+	scene.other_id = mission.target_id
+	scene.description = "Misjonarz: %s → %s" % [_name(mission.source_id), _name(mission.target_id)]
+
+# ---------- pokój ----------
+
+func _add_peace(province: Province) -> void:
+	var limit := PEACE_SCENES_AT_WAR if _troubled.has(province.id) else PEACE_SCENES
+	var kinds: Array = PEACE_BY_TERRAIN.get(province.terrain, PEACE_BY_TERRAIN["plains"])
+	# Scenki pokojowe biorą miejsca od końca, a pozostałe od początku, więc nowa misja ich nie przestawia.
+	var free := MapSpots.land(province.id).slice(_used.get(province.id, 0))
+	for kind: String in kinds.slice(0, limit):
+		var sea := MapSpots.sea(province.id) if kind == "boat" else Vector2.INF
+		if kind == "boat" and sea == Vector2.INF:	# Nowogród jest wybrzeżem w zasadach, ale nie na mapie
+			kind = "shepherd"
+		var at := sea if kind == "boat" else _next_calm(free)
+		if at != Vector2.INF:
+			_scene(kind, province.id, at, province.owner).description = "%s: %s" % [PEACE_TEXTS[kind], province.display_name]
+
+func _next_calm(free: Array[Vector2]) -> Vector2:
+	while not free.is_empty():
+		var at: Vector2 = free.pop_back()
+		if _is_calm(at):
+			return at
+	return Vector2.INF
+
+func _is_calm(at: Vector2) -> bool:
+	return not _scenes.any(func(scene: MapScene) -> bool:
+		return scene.kind == "battle" and scene.at.distance_to(at) < BATTLE_ROOM)
+
+# ---------- wspólne ----------
+
+func _scene(kind: String, province_id: String, at: Vector2, religion_id: String) -> MapScene:
+	var scene := MapScene.new()
+	scene.kind = kind
+	scene.province_id = province_id
+	scene.at = at
+	scene.religion_id = religion_id
+	scene.phase = absi(hash("%s %s %s" % [kind, province_id, religion_id])) % 1000 / 100.0
+	_scenes.append(scene)
+	return scene
+
+# Scenka na pierwszym wolnym miejscu prowincji; null tylko dla prowincji bez kształtu.
+func _scene_in_province(kind: String, province_id: String, religion_id: String) -> MapScene:
+	if not MapGeometry.shared().has_province(province_id):
+		return null
+	var spots := MapSpots.land(province_id)
+	var used: int = _used.get(province_id, 0)
+	for i in range(used, spots.size()):
+		if _is_calm(spots[i]):
+			_used[province_id] = i + 1
+			return _scene(kind, province_id, spots[i], religion_id)
+	_used[province_id] = spots.size()
+	var taken: Array[Vector2] = []
+	for scene in _scenes:
+		taken.append(scene.goal if scene.kind == "missionary" else scene.at)
+	return _scene(kind, province_id, MapSpots.spare(province_id, taken), religion_id)
+
+func _provinces(religion_id: String) -> Array[String]:
+	var out: Array[String] = []
+	for province: Province in _state.province_graph.provinces_with_owner(religion_id):
+		if MapGeometry.shared().has_province(province.id):
+			out.append(province.id)
+	return out
+
+# [prowincja a, prowincja b] o najbliższych miastach; pusto, gdy któraś religia nie ma ziemi.
+func _closest(a: String, b: String) -> Array[String]:
+	var out: Array[String] = []
+	var best := INF
+	for own: String in _provinces(a):
+		for foreign: String in _provinces(b):
+			var distance := MapGeometry.shared().town(own).distance_to(MapGeometry.shared().town(foreign))
+			if distance < best:
+				best = distance
+				out.assign([own, foreign])
+	return out
+
+func _name(religion_id: String) -> String:
+	var religion: Religion = _state.get_religion(religion_id)
+	return religion_id if religion == null else religion.display_name
+
+func _place(province_id: String) -> String:
+	return _state.province_graph.get_province(province_id).display_name
diff --git a/scripts/ui/map/MapScenes.gd.uid b/scripts/ui/map/MapScenes.gd.uid
new file mode 100644
index 0000000..d6c0133
--- /dev/null
+++ b/scripts/ui/map/MapScenes.gd.uid
@@ -0,0 +1 @@
+uid://u0l1jsdfmwvm
````

Potem `godot --headless --path . --import` i `git status --short`: pliki `.uid` mają zostać takie jak w bloku.

- [ ] **Step 4: PLIK dla `tests/ui/test_map_scenes.gd`, potem TEST.** Oczekiwane: brak linii o błędach, 97 skryptów, 1524 testów, wszystkie przechodzą.

- [ ] **Step 5: Commit**

```bash
git add tests/ui/test_map_scenes.gd tests/ui/test_map_scenes.gd.uid scripts/ui/map/MapScene.gd scripts/ui/map/MapScene.gd.uid scripts/ui/map/MapScenes.gd scripts/ui/map/MapScenes.gd.uid
git commit -m "feat: scenki ze stanu gry (spec 24b)"
```

## Chunk 2: Rysunek, ruch i mysz

### Task 3: Ludziki w widoku mapy

Warstwa ludzików leży nad terenem, a pod miastami. Porusza się tylko na widocznej mapie i przy włączonym przełączniku.

**Files:**
- Create: `scripts/ui/map/MapFigures.gd`, `scripts/ui/map/MapPeopleLayer.gd`
- Modify: `scripts/ui/map/MapSymbols.gd`, `scripts/ui/map/MapView.gd`, `scenes/ui/map/MapView.tscn`
- Test: `tests/ui/test_map_people.gd`

- [ ] **Step 1: Testy.** Nałóż blok:

````diff
diff --git a/tests/ui/test_map_people.gd b/tests/ui/test_map_people.gd
new file mode 100644
index 0000000..64170ed
--- /dev/null
+++ b/tests/ui/test_map_people.gd
@@ -0,0 +1,218 @@
+extends GutTest
+
+# Ludziki w widoku mapy: kiedy je widać, kiedy się ruszają i co robi mysz.
+
+const MapViewScene := preload("res://scenes/ui/map/MapView.tscn")
+const GameStateScript := preload("res://scripts/engine/GameState.gd")
+const EAST := "eastern_christianity"
+
+func after_each() -> void:
+	MapPeopleLayer.animated = true
+
+func _make_state() -> Node:
+	var gs: Node = GameStateScript.new()
+	add_child_autofree(gs)
+	gs.initialize("islam", ReligionLoader.load_from_file("res://data/religions_historical.json"),
+		ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json"))
+	return gs
+
+func _with_war() -> Node:
+	var gs := _make_state()
+	var war := War.new()
+	war.attacker_id = "islam"
+	war.defender_id = EAST
+	gs.active_wars.append(war)
+	return gs
+
+func _with_missionary(source := "coptic_christianity", target := "western_christianity") -> Node:
+	var gs := _make_state()
+	var mission := MissionaryMission.new()
+	mission.source_id = source
+	mission.target_id = target
+	gs.missionary_missions.append(mission)
+	return gs
+
+func _view(state: Node) -> MapView:
+	var viewport := SubViewport.new()
+	viewport.size = Vector2i(1232, 578)
+	add_child_autofree(viewport)
+	var map: MapView = MapViewScene.instantiate()
+	viewport.add_child(map)
+	map.bind_state(state)
+	await get_tree().process_frame
+	await get_tree().process_frame
+	return map
+
+func _people(map: MapView) -> MapPeopleLayer:
+	return map.get_node("%People")
+
+func _first(map: MapView, kind: String, province_id := "") -> MapScene:
+	return _people(map).scenes.filter(func(scene: MapScene) -> bool:
+		return scene.kind == kind and province_id in ["", scene.province_id])[0]
+
+func _at(map: MapView, scene: MapScene) -> Vector2:
+	return map.to_view(_people(map).position_of(scene))
+
+func _positions(map: MapView) -> Array:
+	return _people(map).scenes.map(func(scene: MapScene) -> Vector2: return _people(map).position_of(scene))
+
+func _click(map: MapView, at: Vector2) -> void:
+	for down: bool in [true, false]:
+		var event := InputEventMouseButton.new()
+		event.position = at
+		event.button_index = MOUSE_BUTTON_LEFT
+		event.pressed = down
+		map.get_viewport().push_input(event, true)
+
+# ---------- widoczność ----------
+
+func test_peaceful_scenes_appear_only_up_close() -> void:
+	var map := await _view(_with_war())
+	var monk := _first(map, "monk", "persepolis")
+	map.show_whole_map()
+	assert_false(_people(map).is_shown(monk))
+	assert_true(_people(map).is_shown(_first(map, "battle")))
+	assert_null(_people(map).scene_at(_at(map, monk)), "niewidocznej scenki nie da się trafić")
+	map.zoom_at(_at(map, monk), 3.0)
+	assert_true(_people(map).is_shown(monk))
+	assert_eq(_people(map).scene_at(_at(map, monk)), monk)
+
+func test_people_keep_a_readable_size_on_screen() -> void:
+	assert_eq(MapPeopleLayer.screen_scale(0.1), MapPeopleLayer.MIN_SCALE)
+	assert_eq(MapPeopleLayer.screen_scale(50.0), MapPeopleLayer.MAX_SCALE)
+
+func test_every_kind_of_scene_can_be_drawn_and_hit() -> void:
+	var people: MapPeopleLayer = autofree(MapPeopleLayer.new())
+	var kinds: Array = MapScene.PEACE_KINDS + (["battle", "camp", "garrison", "preacher", "missionary"] as Array[String])
+	for kind: String in kinds:
+		assert_true(people.has_method("_draw_" + kind), kind)
+		assert_has(MapPeopleLayer.HIT, kind)
+
+# ---------- ruch ----------
+
+func test_people_move_only_while_the_map_is_visible() -> void:
+	var map := await _view(_make_state())
+	assert_true(_people(map).is_processing())
+	map.hide()
+	assert_false(_people(map).is_processing())
+	map.show()
+	assert_true(_people(map).is_processing())
+
+func test_the_switch_stops_people_but_keeps_them_on_the_map() -> void:
+	var map := await _view(_with_missionary())
+	var button: Button = map.get_node("%AnimationsButton")
+	assert_true(button.button_pressed)
+	button.button_pressed = false
+	assert_false(_people(map).is_processing())
+	var missionary := _first(map, "missionary")
+	assert_eq(_people(map).position_of(missionary), missionary.goal, "bez ruchu misjonarz naucza u celu")
+	assert_true(_people(map).is_shown(missionary))
+	var listener := _at(map, missionary) + Vector2(28, 0) * MapPeopleLayer.screen_scale(map.zoom)
+	assert_eq(_people(map).scene_at(listener), missionary, "słuchacze też należą do scenki")
+	map.hide()
+	map.show()
+	map.refresh()
+	assert_false(_people(map).is_processing(), "powrót na zakładkę nie włącza ruchu")
+	var next := await _view(_make_state())
+	assert_false(next.get_node("%AnimationsButton").button_pressed, "nowa mapa pamięta przełącznik")
+
+func test_a_refresh_does_not_move_anyone() -> void:
+	var map := await _view(_with_missionary())
+	_people(map).time = 7.0
+	var before := _positions(map)
+	map.refresh()
+	assert_eq(_positions(map), before)
+
+func test_a_refresh_shows_a_new_war() -> void:
+	var gs := _make_state()
+	var map := await _view(gs)
+	var war := War.new()
+	war.attacker_id = "islam"
+	war.defender_id = EAST
+	gs.active_wars.append(war)
+	map.refresh()
+	assert_eq(_first(map, "battle").religion_id in ["islam", EAST], true)
+
+func test_walkers_face_the_way_they_go() -> void:
+	var map := await _view(_make_state())
+	var people := _people(map)
+	for kind: String in ["shepherd", "monk", "boat"]:
+		var scene := _first(map, kind)
+		for t: float in [1.0, 5.0, 9.0, 13.0]:
+			people.time = t
+			var before := people.position_of(scene).x
+			var left := people._faces_left(scene)
+			people.time = t + 0.01
+			assert_eq(people.position_of(scene).x < before, left, "%s po %s s" % [kind, t])
+
+func test_a_missionary_goes_there_teaches_and_comes_back() -> void:
+	var map := await _view(_with_missionary())
+	var people := _people(map)
+	var scene := _first(map, "missionary")
+	scene.phase = 0.0
+	var walk := scene.at.distance_to(scene.goal) / MapPeopleLayer.WALK_SPEED
+	var seen: Array[Vector2] = []
+	for t: float in [0.0, walk * 0.5, walk + 1.0, walk + MapPeopleLayer.TEACH_SECONDS + walk * 0.5]:
+		people.time = t
+		seen.append(people.position_of(scene))
+	var middle := scene.at.lerp(scene.goal, 0.5)
+	assert_almost_eq(seen[0], scene.at, Vector2.ONE * 0.1)
+	assert_almost_eq(seen[1], middle, Vector2.ONE * 0.1)
+	assert_eq(seen[2], scene.goal)
+	assert_almost_eq(seen[3], middle, Vector2.ONE * 0.1)
+
+# ---------- mysz ----------
+
+func test_hovering_people_explains_what_they_do() -> void:
+	var map := await _view(_with_war())
+	var battle := _first(map, "battle")
+	assert_eq(map._get_tooltip(_at(map, battle)), battle.description)
+	var edge := Vector2(30, 0) * MapPeopleLayer.screen_scale(map.zoom)
+	assert_eq(_people(map).scene_at(_at(map, battle) + edge), battle)
+	assert_ne(_people(map).scene_at(_at(map, battle) + edge * 1.4), battle)
+	battle.helpers.append("zoroastrianism")
+	assert_ne(_people(map).scene_at(_at(map, battle) + edge * 1.4), battle, "pomoc z lewej nie poszerza prawej")
+	battle.helpers.clear()
+	battle.other_helpers.append("coptic_christianity")
+	assert_eq(_people(map).scene_at(_at(map, battle) + edge * 1.4), battle, "wspierający też należą do bitwy")
+	battle.at = MapGeometry.shared().town("mezopotamia")
+	assert_eq(map._get_tooltip(_at(map, battle)), "Mezopotamia", "miasto wygrywa z ludzikami")
+
+func test_clicking_people_opens_their_province() -> void:
+	var map := await _view(_with_war())
+	watch_signals(map)
+	var battle := _first(map, "battle")
+	_click(map, _at(map, battle))
+	assert_signal_emitted_with_parameters(map, "province_selected", [battle.province_id])
+
+func test_clicking_a_boat_opens_the_province_instead_of_the_sea() -> void:
+	var map := await _view(_make_state())
+	watch_signals(map)
+	var boat := _first(map, "boat", "karthago")
+	map.show_whole_map()
+	map.zoom_at(_at(map, boat), 3.0)
+	_click(map, _at(map, boat))
+	assert_signal_emitted_with_parameters(map, "province_selected", ["karthago"])
+
+# Pierwszy punkt drogi, w którym prowincja pod misjonarzem spełnia warunek; "" to morze.
+func _travel(map: MapView, scene: MapScene, wanted: Callable) -> bool:
+	scene.phase = 0.0
+	_people(map).time = 0.0
+	while _people(map).time < scene.at.distance_to(scene.goal) / MapPeopleLayer.WALK_SPEED:
+		if wanted.call(MapGeometry.shared().province_at(_people(map).position_of(scene))) and map._town_at(_at(map, scene)) == "":
+			return true
+		_people(map).time += 0.25
+	return false
+
+func test_a_travelling_missionary_opens_the_province_on_the_way() -> void:
+	var map := await _view(_with_missionary("islam", "arabian_paganism"))
+	var scene := _first(map, "missionary")
+	assert_true(_travel(map, scene, func(id: String) -> bool: return id == "mezopotamia"))
+	assert_ne(scene.province_id, "mezopotamia")
+	assert_eq(map.province_at(_at(map, scene)), "mezopotamia")
+
+func test_a_sailing_missionary_opens_the_province_he_heads_for() -> void:
+	var map := await _view(_with_missionary())
+	var scene := _first(map, "missionary")
+	assert_true(_travel(map, scene, func(id: String) -> bool: return id == ""))
+	assert_eq(map.province_at(_at(map, scene)), scene.province_id)
diff --git a/tests/ui/test_map_people.gd.uid b/tests/ui/test_map_people.gd.uid
new file mode 100644
index 0000000..fbc78d2
--- /dev/null
+++ b/tests/ui/test_map_people.gd.uid
@@ -0,0 +1 @@
+uid://bbq13g2xqsly
````

- [ ] **Step 2: Sprawdź, że testy nie przechodzą.** Uruchom PLIK dla `tests/ui/test_map_people.gd`. Oczekiwane: plik się nie parsuje, bo nie ma `MapPeopleLayer`.

- [ ] **Step 3: Kod.** Nałóż blok:

````diff
diff --git a/scenes/ui/map/MapView.tscn b/scenes/ui/map/MapView.tscn
index 47693ca..19fcb44 100644
--- a/scenes/ui/map/MapView.tscn
+++ b/scenes/ui/map/MapView.tscn
@@ -1,8 +1,9 @@
-[gd_scene load_steps=8 format=3]
+[gd_scene load_steps=9 format=3]
 
 [ext_resource type="Script" path="res://scripts/ui/map/MapView.gd" id="1"]
 [ext_resource type="Script" path="res://scripts/ui/map/MapTerrainLayer.gd" id="2"]
 [ext_resource type="Script" path="res://scripts/ui/map/MapProvinceLayer.gd" id="3"]
+[ext_resource type="Script" path="res://scripts/ui/map/MapPeopleLayer.gd" id="4"]
 
 [sub_resource type="FastNoiseLite" id="noise"]
 frequency = 0.012
@@ -74,6 +75,10 @@ mouse_filter = 2
 texture = SubResource("paper")
 expand_mode = 1
 
+[node name="People" type="Node2D" parent="MapContent"]
+unique_name_in_owner = true
+script = ExtResource("4")
+
 [node name="NodesLayer" type="Control" parent="MapContent"]
 unique_name_in_owner = true
 mouse_filter = 2
@@ -106,3 +111,9 @@ text = "Cała mapa"
 [node name="HomeButton" type="Button" parent="Controls"]
 unique_name_in_owner = true
 text = "Moje ziemie"
+
+[node name="AnimationsButton" type="Button" parent="Controls"]
+unique_name_in_owner = true
+tooltip_text = "Włącz albo zatrzymaj ruch ludzików"
+toggle_mode = true
+text = "Animacje"
diff --git a/scripts/ui/map/MapFigures.gd b/scripts/ui/map/MapFigures.gd
new file mode 100644
index 0000000..769a6fb
--- /dev/null
+++ b/scripts/ui/map/MapFigures.gd
@@ -0,0 +1,120 @@
+class_name MapFigures
+extends RefCounted
+
+# Rysunki ludzików, zwierząt i sprzętów jako siatki. Każda powstaje raz dla danego koloru.
+# Jednostka jak w MapSymbols: człowiek ma około 22 wysokości, stopy leżą w y = 9. Wszyscy patrzą w prawo.
+
+const SKIN := Color("e2b88a")
+const WOOD := Color("6b4b2c")
+const STEEL := Color("d5d6d0")
+const CLOTH := Color("f2ead6")
+
+static var _meshes: Dictionary = {}
+
+static func hat_for(religion_id: String, armed: bool) -> String:
+	if UIConstants.base_religion(religion_id) in ["islam", "arabian_paganism"]:
+		return "turban"
+	return "helm" if armed else ""
+
+static func person(color: Color, hat := "", stride := false) -> ArrayMesh:
+	return _cached("person %s %s %s" % [color.to_html(), hat, stride], _draw_person.bind(color, hat, stride))
+
+static func _draw_person(p: MapSymbols.Pen, color: Color, hat: String, stride: bool) -> void:
+	p.ellipse(Vector2(0, 9), Vector2(6, 1.8), Color(MapSymbols.INK, 0.22))
+	var feet: Array = [-4.2, 3.6] if stride else [-2.0, 2.0]
+	p.line([-1.4, 5, feet[0], 9], MapSymbols.INK, 1.6)
+	p.line([1.4, 5, feet[1], 9], MapSymbols.INK, 1.6)
+	p.shape([-2.4, -4, 2.4, -4, 4.2, 6, -4.2, 6], color)
+	p.line([-3.2, 1.5, 3.2, 1.5], MapSymbols.INK, 1.0)
+	p.disc(Vector2(0, -7), 3.2, SKIN)
+	p.fill_disc(Vector2(0.2, -7), 0.5, MapSymbols.INK)
+	p.fill_disc(Vector2(2.0, -7), 0.5, MapSymbols.INK)
+	match hat:
+		"helm":
+			p.shape([-3.4, -8, -2, -11, 0, -13.2, 2, -11, 3.4, -8], Color("a9aba6"))
+		"hood":
+			p.shape([-3.6, -5, -3, -10, 0, -12, 3, -10, 3.4, -8.4, -1.6, -8.6, -2, -5], color.darkened(0.25))
+		"straw":
+			p.shape([-5, -8, 0, -12, 5, -8], Color("dcb95e"))
+		"turban":
+			p.disc(Vector2(0, -10), 2.9, CLOTH)
+
+# Przedmioty trzymane w ręce mają uchwyt w (0, 0), żeby obracały się wokół dłoni.
+static func prop(kind: String, color := Color.WHITE) -> ArrayMesh:
+	return _cached("%s %s" % [kind, color.to_html()], _draw_prop.bind(kind, color))
+
+static func _draw_prop(p: MapSymbols.Pen, kind: String, color: Color) -> void:
+	match kind:
+		"spear":
+			p.line([-8, 0, 12, 0], WOOD, 1.5)
+			p.shape([12, -1.8, 17, 0, 12, 1.8], STEEL, 0.8)
+		"sword":
+			p.line([0, 0, 11, 0], MapSymbols.INK, 3.0)
+			p.line([1.5, 0, 10.5, 0], STEEL, 1.8)
+			p.line([2, -2.4, 2, 2.4], MapSymbols.INK, 1.3)
+		"shield":
+			p.disc(Vector2.ZERO, 3.7, color.lightened(0.25))
+			p.fill_disc(Vector2.ZERO, 1.1, MapSymbols.INK)
+		"spark":
+			for i in 7:
+				var ray := Vector2.from_angle(TAU * i / 7.0 - 0.4)
+				p.line([ray.x * 2.0, ray.y * 2.0, ray.x * 5.6, ray.y * 5.6], Color("c8412a"), 1.5)
+		"dust":
+			p.ellipse(Vector2.ZERO, Vector2(36, 9), Color(0.62, 0.44, 0.24, 0.30))
+		"light":
+			for radius: float in [17.0, 13.0, 9.0]:
+				p.fill_disc(Vector2.ZERO, radius, Color(1.0, 0.90, 0.55, 0.22))
+		"staff":
+			p.line([0, 9, 0, -12], WOOD, 1.5)
+		"cross":
+			p.line([0, 9, 0, -17], WOOD, 1.5)
+			p.line([-3, -13, 3, -13], WOOD, 1.5)
+		"standard":
+			p.line([0, 9, 0, -12], WOOD, 1.5)
+			p.disc(Vector2(0, -13), 2.6, Color("e8b84a"))
+		"arm":
+			p.line([0, 0, 6, -6], MapSymbols.INK, 2.8)
+			p.line([0.4, -0.4, 5.6, -5.6], SKIN, 1.6)
+		"hoe":
+			p.line([-2, 0, 11, 0], WOOD, 1.5)
+			p.line([11, -0.5, 10, 4], MapSymbols.INK, 1.8)
+		"crops":
+			for i in 3:
+				p.line([0, i * 3.2, 20, i * 3.2], Color("8f6a38"), 1.3)
+				for k in 4:
+					p.line([2 + k * 5, i * 3.2, 3 + k * 5, i * 3.2 - 4.4], Color("c79a34"), 1.4)
+		"sheep":
+			p.ellipse(Vector2(0, 5.4), Vector2(5.4, 1.4), Color(MapSymbols.INK, 0.2))
+			for x: float in [-2.4, 2.4]:
+				p.line([x, 2, x, 5.4], MapSymbols.INK, 1.2)
+			p.ellipse(Vector2.ZERO, Vector2(5.8, 4.2), MapSymbols.INK)
+			p.ellipse(Vector2.ZERO, Vector2(5.0, 3.4), Color("f4eedd"))
+			p.disc(Vector2(5, -1.4), 1.9, Color("5d4a38"))
+		"camel":
+			p.ellipse(Vector2(2, 9), Vector2(11, 1.8), Color(MapSymbols.INK, 0.2))
+			for x: float in [-6.0, -3.0, 4.0, 7.0]:
+				p.line([x, 1, x, 9], Color("8a6236"), 1.4)
+			p.shape([-9, 2, -7, -4, -3, -5, 0, -11, 3, -5, 8, -4, 11, -11, 16, -11, 16, -8, 13, -8, 9, 2], Color("c79a62"))
+			p.shape([-5, -4, 5, -4, 4, 1, -4, 1], color.darkened(0.1))
+		"boat":
+			p.shape([-12, 0, 12, 0, 8, 5, -8, 5], Color("8a6236"))
+			p.line([0, 0, 0, -16], MapSymbols.INK, 1.3)
+			p.shape([1, -15, 10, -7, 1, -3], color.lightened(0.45))
+		"tent":
+			p.ellipse(Vector2(0, 9), Vector2(16, 2.4), Color(MapSymbols.INK, 0.2))
+			p.shape([-14, 9, 0, -9, 14, 9], CLOTH.darkened(0.06))
+			p.fill([-14, 9, 0, -9, -5, 9], color)
+			p.fill([5, 9, 0, -9, 14, 9], color)
+			p.shape([-3.4, 9, 0, -1, 3.4, 9], WOOD, 0.8)
+			p.line([-14, 9, 0, -9, 14, 9], MapSymbols.INK, 1.1)
+		"pole":
+			p.line([0, 9, 0, -21], WOOD, 1.7)
+		"flag":
+			p.shape([0, 0, 13, 1.5, 9.5, 4.5, 13, 8, 0, 8], color)
+
+static func _cached(key: String, paint: Callable) -> ArrayMesh:
+	if not _meshes.has(key):
+		var pen := MapSymbols.Pen.new()
+		paint.call(pen)
+		_meshes[key] = pen.finish()
+	return _meshes[key]
diff --git a/scripts/ui/map/MapFigures.gd.uid b/scripts/ui/map/MapFigures.gd.uid
new file mode 100644
index 0000000..e944146
--- /dev/null
+++ b/scripts/ui/map/MapFigures.gd.uid
@@ -0,0 +1 @@
+uid://cogsln4fjbtg6
diff --git a/scripts/ui/map/MapPeopleLayer.gd b/scripts/ui/map/MapPeopleLayer.gd
new file mode 100644
index 0000000..eb06f3e
--- /dev/null
+++ b/scripts/ui/map/MapPeopleLayer.gd
@@ -0,0 +1,246 @@
+class_name MapPeopleLayer
+extends Node2D
+
+# Rysuje i porusza ludzikami. Pozycja zależy tylko od scenki i czasu animacji,
+# więc odświeżenie mapy niczego nie przestawia ani nie cofa.
+
+const MIN_SCALE := 0.85			# rozmiar ludzika na ekranie: z daleka i z bliska
+const MAX_SCALE := 1.9
+const SCALE_PER_ZOOM := 0.7
+const WALK_SPEED := 16.0		# misjonarz, jednostki mapy na sekundę
+const TEACH_SECONDS := 9.0
+const STEP_SECONDS := 0.22
+const HIT := {	# obszar trafienia w jednostkach ludzika
+	"battle": Rect2(-34, -24, 68, 40), "camp": Rect2(-24, -24, 50, 36), "garrison": Rect2(-22, -24, 44, 36),
+	"preacher": Rect2(-24, -20, 60, 34), "missionary": Rect2(-10, -18, 20, 30), "farmer": Rect2(-12, -14, 34, 28),
+	"shepherd": Rect2(-20, -14, 46, 28), "caravan": Rect2(-28, -14, 60, 28), "monk": Rect2(-9, -14, 20, 28),
+	"boat": Rect2(-14, -18, 28, 26),
+}
+const WANDER := {"shepherd": 9.0, "caravan": 16.0, "monk": 11.0, "boat": MapSpots.BOAT_RANGE}	# ile chodzi w każdą stronę, jednostki mapy
+
+static var animated: bool = true	# przełącznik „Animacje”; zostaje na następną partię
+
+var map: MapView = null
+var scenes: Array[MapScene] = []
+var time: float = 0.0
+var peace_alpha: float = 0.0:	# widoczność scenek pokojowych
+	set(value):
+		peace_alpha = value
+		queue_redraw()
+
+# Rysowana właśnie scenka
+var _origin := Vector2.ZERO
+var _scale: float = 1.0
+var _tint := Color.WHITE
+
+func _ready() -> void:
+	# Bez tego silnik bierze za obszar rysunku rozmiar siatki w (0, 0) i z bliska nie rysuje niczego.
+	RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true, Rect2(Vector2.ZERO, MapGeometry.shared().size))
+	visibility_changed.connect(_update_process)	# własny sygnał: przy sygnale rodzica warstwa ma jeszcze stary stan
+	_update_process()
+
+func set_scenes(list: Array[MapScene]) -> void:
+	scenes = list
+	_update_process()
+	queue_redraw()
+
+func set_animated(on: bool) -> void:
+	animated = on
+	_update_process()
+	queue_redraw()
+
+func _update_process() -> void:
+	set_process(animated and is_visible_in_tree() and not scenes.is_empty())
+
+func _process(delta: float) -> void:
+	time += delta
+	queue_redraw()
+
+# ---------- położenie ----------
+
+static func screen_scale(zoom: float) -> float:
+	return clampf(zoom * SCALE_PER_ZOOM, MIN_SCALE, MAX_SCALE)
+
+func is_shown(scene: MapScene) -> bool:
+	return not scene.is_peaceful() or peace_alpha > 0.0
+
+# Punkt mapy, w którym scenka jest teraz.
+func position_of(scene: MapScene) -> Vector2:
+	if scene.kind == "missionary":
+		return scene.at.lerp(scene.goal, _journey(scene).x)
+	if not WANDER.has(scene.kind) or not animated:
+		return scene.at
+	return scene.at + Vector2(sin(_wander_angle(scene)) * WANDER[scene.kind], 0.0)
+
+# Scenka pod punktem widoku; ta narysowana później leży na wierzchu.
+func scene_at(point: Vector2) -> MapScene:
+	var size_ := screen_scale(map.zoom)
+	for i in range(scenes.size() - 1, -1, -1):
+		var scene := scenes[i]
+		if is_shown(scene) and _hit_rect(scene).has_point((point - map.to_view(position_of(scene))) / size_):
+			return scene
+	return null
+
+func _hit_rect(scene: MapScene) -> Rect2:
+	var rect: Rect2 = HIT[scene.kind]
+	if scene.kind == "battle":	# każdy wspierający poszerza swoją stronę
+		return rect.grow_individual(scene.helpers.size() * 9.0, 0, scene.other_helpers.size() * 9.0, 0)
+	if scene.kind == "missionary" and _journey(scene).y == 0.0:	# razem ze słuchaczami
+		return rect.grow_individual(0, 0, 26, 0)
+	return rect
+
+# x: część drogi za sobą, y: 1 naprzód, −1 z powrotem, 0 naucza. Bez animacji misjonarz naucza u celu.
+func _journey(scene: MapScene) -> Vector2:
+	if not animated:
+		return Vector2(1, 0)
+	var walk := scene.at.distance_to(scene.goal) / WALK_SPEED
+	var t := fposmod(time + scene.phase * 3.0, walk * 2.0 + TEACH_SECONDS)
+	if t < walk:
+		return Vector2(t / walk, 1)
+	if t < walk + TEACH_SECONDS:
+		return Vector2(1, 0)
+	return Vector2(1.0 - (t - walk - TEACH_SECONDS) / walk, -1)
+
+func _wander_angle(scene: MapScene) -> float:
+	return (time + scene.phase) * (5.0 / WANDER[scene.kind])
+
+# ---------- rysunek ----------
+
+func _draw() -> void:
+	if map == null:
+		return
+	_scale = screen_scale(map.zoom) / map.zoom
+	var room := Rect2(map.to_map(Vector2.ZERO), map.size / map.zoom).grow(45.0 * _scale)
+	for scene in scenes:
+		_origin = position_of(scene)
+		if not is_shown(scene) or not room.has_point(_origin):
+			continue
+		_tint = Color(1, 1, 1, peace_alpha if scene.is_peaceful() else 1.0)
+		call("_draw_" + scene.kind, scene)
+
+func _put(mesh: ArrayMesh, at: Vector2, size_ := 1.0, angle := 0.0, flip := false) -> void:
+	# Lustro odwraca także kąt, więc postać po prawej uderza tak samo jak ta po lewej.
+	var pose := Transform2D(angle, Vector2.ONE * size_ * _scale, 0.0, Vector2.ZERO)
+	if flip:
+		pose = Transform2D(Vector2(-1, 0), Vector2(0, 1), Vector2.ZERO) * pose
+	pose.origin = _origin + at * _scale
+	draw_mesh(mesh, null, pose, _tint)
+
+func _is_stride(scene: MapScene, shift := 0.0) -> bool:
+	return animated and int((time + scene.phase + shift) / STEP_SECONDS) % 2 == 0
+
+func _wave(scene: MapScene, speed: float, shift := 0.0) -> float:
+	return sin((time + scene.phase) * speed + shift) if animated else 0.0
+
+func _faces_left(scene: MapScene) -> bool:
+	return animated and cos(_wander_angle(scene)) < 0.0
+
+func _color(religion_id: String) -> Color:
+	return UIConstants.map_color(religion_id)
+
+func _draw_battle(scene: MapScene) -> void:
+	_put(MapFigures.prop("dust"), Vector2(0, 9))
+	for i in scene.helpers.size():
+		_warrior(scene, scene.helpers[i], Vector2(-30 - i * 9, -12 + i * 3), false, true, i + 5.0)
+	for i in scene.other_helpers.size():
+		_warrior(scene, scene.other_helpers[i], Vector2(30 + i * 9, -12 + i * 3), true, true, i + 7.0)
+	_warrior(scene, scene.religion_id, Vector2(-22, -4), false, true, 1.0)
+	_warrior(scene, scene.other_id, Vector2(22, -5), true, true, 2.0)
+	_warrior(scene, scene.religion_id, Vector2(-10, 3), false, false, 0.0)
+	_warrior(scene, scene.other_id, Vector2(10, 3), true, false, 0.6)
+	var flash := _wave(scene, 5.0)
+	if not animated or flash > 0.3:
+		_put(MapFigures.prop("spark"), Vector2(0, -8), 1.0 if not animated else 0.6 + flash * 0.5)
+
+func _warrior(scene: MapScene, religion_id: String, at: Vector2, flip: bool, spear: bool, shift: float) -> void:
+	var side := -1.0 if flip else 1.0
+	var blow := _wave(scene, 5.0, shift)
+	at += Vector2(blow * (2.4 if spear else 1.6) * side, 0)
+	_put(MapFigures.person(_color(religion_id), MapFigures.hat_for(religion_id, true), blow > 0.0), at, 1.0, 0.0, flip)
+	if spear:
+		_put(MapFigures.prop("spear"), at + Vector2(3 * side, 0), 1.0, -0.25, flip)
+	else:
+		_put(MapFigures.prop("sword"), at + Vector2(3.4 * side, -1), 1.0, -0.8 + blow * 0.6, flip)
+	_put(MapFigures.prop("shield", _color(religion_id)), at + Vector2(1.6 * side, 2), 1.0, 0.0, flip)
+
+func _draw_garrison(scene: MapScene) -> void:
+	_flag(scene, Vector2(0, -1))
+	for side: float in [-1.0, 1.0]:
+		var at := Vector2(12 * side, 1)
+		_put(MapFigures.person(_color(scene.religion_id), MapFigures.hat_for(scene.religion_id, true)), at, 1.0, 0.0, side < 0.0)
+		_put(MapFigures.prop("spear"), at + Vector2(5 * side, -1), 1.0, -PI / 2 + _wave(scene, 1.5, side) * 0.06)
+
+func _draw_camp(scene: MapScene) -> void:
+	_flag(scene, Vector2(13, -5))
+	_put(MapFigures.prop("tent", _color(scene.religion_id)), Vector2(-4, -1))
+	var at := Vector2(16 + _wave(scene, 0.8) * 5.0, 3)
+	var left := animated and cos((time + scene.phase) * 0.8) < 0.0
+	_put(MapFigures.person(_color(scene.religion_id), MapFigures.hat_for(scene.religion_id, true), _is_stride(scene)), at, 1.0, 0.0, left)
+	_put(MapFigures.prop("spear"), at + Vector2(-5 if left else 5, -1), 1.0, -PI / 2)
+
+func _flag(scene: MapScene, at: Vector2) -> void:
+	_put(MapFigures.prop("pole"), at)
+	_put(MapFigures.prop("flag", _color(scene.religion_id)), at + Vector2(0.8, -20), 1.0, _wave(scene, 2.6) * 0.12)
+
+func _draw_preacher(scene: MapScene) -> void:
+	_teacher(scene, Vector2(-12, 0))
+	for i in MapScenes.LISTENERS:	# nawróceni stoją najbliżej
+		_listener(scene, i, scene.religion_id if i < scene.converted else scene.other_id)
+
+func _draw_missionary(scene: MapScene) -> void:
+	var way := _journey(scene).y
+	if way == 0.0:
+		_teacher(scene, Vector2.ZERO)
+		for i in 2:
+			_listener(scene, i, scene.other_id, Vector2(12, 0))
+		return
+	var flip := (scene.goal.x - scene.at.x) * way < 0.0
+	if not MapSpots.is_land(_origin):
+		_put(MapFigures.prop("boat", _color(scene.religion_id)), Vector2(0, 4 + _wave(scene, 2.0)), 1.0, _wave(scene, 1.6) * 0.06, flip)
+		return
+	_put(MapFigures.person(_color(scene.religion_id), "hood", _is_stride(scene)), Vector2.ZERO, 1.0, 0.0, flip)
+	_put(_staff(scene.religion_id), Vector2(-6 if flip else 6, 0))
+
+func _teacher(scene: MapScene, at: Vector2) -> void:
+	_put(MapFigures.prop("light"), at + Vector2(0, -6), 1.0 + _wave(scene, 2.0) * 0.06)
+	_put(MapFigures.person(_color(scene.religion_id), "hood"), at)
+	_put(_staff(scene.religion_id), at + Vector2(-7, 0))
+	_put(MapFigures.prop("arm"), at + Vector2(3, -2), 1.0, _wave(scene, 3.0) * 0.35)
+
+func _listener(scene: MapScene, i: int, religion_id: String, shift := Vector2.ZERO) -> void:
+	var places: Array[Vector2] = [Vector2(6, 3), Vector2(16, -2), Vector2(23, 4), Vector2(32, 0)]
+	var nod := maxf(0.0, _wave(scene, 2.4, i * 1.7)) * 1.2
+	var hat := MapFigures.hat_for(religion_id, false) if i % 2 == 0 else ""
+	_put(MapFigures.person(_color(religion_id), hat), places[i] + shift - Vector2(0, nod), 0.86, 0.0, true)
+
+func _staff(religion_id: String) -> ArrayMesh:
+	return MapFigures.prop("cross" if UIConstants.base_religion(religion_id).ends_with("christianity") else "standard")
+
+func _draw_farmer(scene: MapScene) -> void:
+	_put(MapFigures.prop("crops"), Vector2(3, 3))
+	_put(MapFigures.person(_color(scene.religion_id), "straw"), Vector2(-5, 0))
+	_put(MapFigures.prop("hoe"), Vector2(-2, -1), 1.0, 0.1 + _wave(scene, 3.2) * 0.45)
+
+func _draw_shepherd(scene: MapScene) -> void:
+	var left := _faces_left(scene)
+	_put(MapFigures.person(_color(scene.religion_id), MapFigures.hat_for(scene.religion_id, false), _is_stride(scene)),
+		Vector2(-14, 0), 1.0, 0.0, left)
+	_put(MapFigures.prop("staff"), Vector2(-20 if left else -8, 0))
+	var flock: Array[Vector2] = [Vector2(4, 4), Vector2(15, -1), Vector2(19, 7)]
+	for i in flock.size():
+		_put(MapFigures.prop("sheep"), flock[i] + Vector2(_wave(scene, 1.1, i * 2.0) * 2.0, 0), 1.0, 0.0, left)
+
+func _draw_caravan(scene: MapScene) -> void:
+	var left := _faces_left(scene)
+	var side := -1.0 if left else 1.0
+	for x: float in [-20.0, 2.0]:
+		_put(MapFigures.prop("camel", _color(scene.religion_id)), Vector2(x * side, absf(_wave(scene, 4.0, x)) * -1.0), 0.9, 0.0, left)
+	_put(MapFigures.person(_color(scene.religion_id), "turban", _is_stride(scene)), Vector2(24 * side, 0), 1.0, 0.0, left)
+
+func _draw_monk(scene: MapScene) -> void:
+	var left := _faces_left(scene)
+	_put(MapFigures.person(_color(scene.religion_id).darkened(0.25), "hood", _is_stride(scene)), Vector2.ZERO, 1.0, 0.0, left)
+	_put(MapFigures.prop("staff"), Vector2(-6 if left else 6, 0))
+
+func _draw_boat(scene: MapScene) -> void:
+	_put(MapFigures.prop("boat", _color(scene.religion_id)), Vector2(0, _wave(scene, 2.0)), 1.0, _wave(scene, 1.6) * 0.06, _faces_left(scene))
diff --git a/scripts/ui/map/MapPeopleLayer.gd.uid b/scripts/ui/map/MapPeopleLayer.gd.uid
new file mode 100644
index 0000000..1f8f435
--- /dev/null
+++ b/scripts/ui/map/MapPeopleLayer.gd.uid
@@ -0,0 +1 @@
+uid://b7tj0cy3mvjqf
diff --git a/scripts/ui/map/MapSymbols.gd b/scripts/ui/map/MapSymbols.gd
index 6147834..2a1c0bb 100644
--- a/scripts/ui/map/MapSymbols.gd
+++ b/scripts/ui/map/MapSymbols.gd
@@ -22,7 +22,7 @@ static func multimesh(set_name: String, kind: String) -> MultiMesh:
 	return _multimeshes[key]
 
 static func _mesh(kind: String) -> ArrayMesh:
-	var p := _Pen.new()
+	var p := Pen.new()
 	match kind:
 		"mountain", "mountain_snow":
 			p.shape([-13, 6, -6, -5, -2, -13, 3, -7, 13, 6], Color("cdb98c"))
@@ -58,8 +58,8 @@ static func _mesh(kind: String) -> ArrayMesh:
 			p.shape([1, -14, 10, -7, 1, -3], Color("f0e4c4"))
 	return p.finish()
 
-# Zbiera trójkąty z kolorami wierzchołków.
-class _Pen:
+# Zbiera trójkąty z kolorami wierzchołków. Korzysta z niej też MapFigures.
+class Pen:
 	var _points := PackedVector2Array()
 	var _colors := PackedColorArray()
 
@@ -92,10 +92,13 @@ class _Pen:
 		fill_disc(center, radius, color)
 
 	func fill_disc(center: Vector2, radius: float, color: Color) -> void:
+		ellipse(center, Vector2(radius, radius), color)
+
+	func ellipse(center: Vector2, radii: Vector2, color: Color) -> void:
 		for i in 12:
 			_add(center, color)
-			_add(center + Vector2.from_angle(TAU * i / 12.0) * radius, color)
-			_add(center + Vector2.from_angle(TAU * (i + 1) / 12.0) * radius, color)
+			_add(center + Vector2.from_angle(TAU * i / 12.0) * radii, color)
+			_add(center + Vector2.from_angle(TAU * (i + 1) / 12.0) * radii, color)
 
 	func finish() -> ArrayMesh:
 		var arrays := []
diff --git a/scripts/ui/map/MapView.gd b/scripts/ui/map/MapView.gd
index aa68908..efd3677 100644
--- a/scripts/ui/map/MapView.gd
+++ b/scripts/ui/map/MapView.gd
@@ -51,17 +51,21 @@ var _pulse: Tween = null
 @onready var _coast: MapTerrainLayer = %Coast
 @onready var _far_symbols: Node2D = %FarSymbols
 @onready var _near_symbols: Node2D = %NearSymbols
+@onready var _people: MapPeopleLayer = %People
 @onready var _nodes_layer: Control = %NodesLayer
 
 func _ready() -> void:
 	for layer: MapProvinceLayer in [_fill, _hover, _marks, _alert]:
 		layer.map = self
+	_people.map = self
 	_add_symbols(_far_symbols, "far")
 	_add_symbols(_near_symbols, "near")
 	%ZoomInButton.pressed.connect(func() -> void: zoom_at(size * 0.5, ZOOM_STEP))
 	%ZoomOutButton.pressed.connect(func() -> void: zoom_at(size * 0.5, 1.0 / ZOOM_STEP))
 	%WholeMapButton.pressed.connect(show_whole_map)
 	%HomeButton.pressed.connect(show_home)
+	%AnimationsButton.set_pressed_no_signal(MapPeopleLayer.animated)
+	%AnimationsButton.toggled.connect(_people.set_animated)
 	resized.connect(_on_resized)
 	mouse_exited.connect(_set_hovered.bind(""))
 	visibility_changed.connect(_on_visibility_changed)
@@ -86,6 +90,7 @@ func refresh() -> void:
 		_nodes[p.id].set_selected(p.id == selected_id)
 	for layer: MapProvinceLayer in [_fill, _hover, _marks, _alert]:
 		layer.queue_redraw()
+	_people.set_scenes(MapScenes.build(state))
 	_update_pulse()
 	_ensure_home_view()
 	_update_names()
@@ -137,20 +142,40 @@ func _on_node_pressed(province_id: String) -> void:
 	set_selected_id(province_id)
 	emit_signal("province_selected", province_id)
 
-# Prowincja pod punktem widoku; miasto wygrywa z ziemią sąsiada, na którą nachodzi.
+# Prowincja pod punktem widoku; miasto i ludziki wygrywają z ziemią sąsiada, na którą nachodzą.
 func province_at(point: Vector2) -> String:
+	var town := _town_at(point)
+	if town != "":
+		return town
+	var scene := _people.scene_at(point)
+	if scene != null:
+		return _province_of(scene)
+	return _land_at(to_map(point))
+
+func _town_at(point: Vector2) -> String:
 	for id: String in _nodes:
 		if TOWN_HIT.has_point(point - to_view(MapGeometry.shared().town(id))):
 			return id
-	var found := MapGeometry.shared().province_at(to_map(point))
+	return ""
+
+func _land_at(at: Vector2) -> String:
+	var found := MapGeometry.shared().province_at(at)
 	return found if _nodes.has(found) else ""
 
+# Misjonarz jest w drodze, więc otwiera prowincję, przez którą idzie; na morzu tę, do której zmierza.
+func _province_of(scene: MapScene) -> String:
+	var here := _land_at(_people.position_of(scene)) if scene.kind == "missionary" else ""
+	return scene.province_id if here == "" else here
+
 func _set_hovered(id: String) -> void:
 	if hovered_id != id:
 		hovered_id = id
 		_hover.queue_redraw()
 
 func _get_tooltip(at: Vector2) -> String:
+	var scene := _people.scene_at(at) if _town_at(at) == "" else null
+	if scene != null:
+		return scene.description
 	var id := province_at(at)
 	return "" if id == "" else _nodes[id].province.display_name
 
@@ -236,6 +261,7 @@ func _apply_view() -> void:
 	_far_symbols.visible = near < 1.0
 	_near_symbols.modulate.a = near
 	_near_symbols.visible = near > 0.0
+	_people.peace_alpha = near
 	for id: String in _nodes:
 		_nodes[id].place(MapGeometry.shared().town(id), zoom)
 	_update_names()
````

Potem `godot --headless --path . --import` i `git status --short`: pliki `.uid` mają zostać takie jak w bloku.

- [ ] **Step 4: PLIK dla `tests/ui/test_map_people.gd`, potem TEST.** Oczekiwane: brak linii o błędach, 98 skryptów, 1538 testów, wszystkie przechodzą.

- [ ] **Step 5: Commit**

```bash
git add tests/ui/test_map_people.gd tests/ui/test_map_people.gd.uid scripts/ui/map/MapFigures.gd scripts/ui/map/MapFigures.gd.uid scripts/ui/map/MapPeopleLayer.gd scripts/ui/map/MapPeopleLayer.gd.uid scripts/ui/map/MapSymbols.gd scripts/ui/map/MapView.gd scenes/ui/map/MapView.tscn
git commit -m "feat: ludziki na mapie i przełącznik Animacje (spec 24b)"
```

## Chunk 3: Prawdziwe okno i dokumentacja

### Task 4: Prawdziwe okno i CLAUDE.md

**Files:**
- Modify: `CLAUDE.md`
- Create poza repo: `/tmp/s24b-check.gd`

- [ ] **Step 1: Skrypt sprawdzający.** Zapisz jako `/tmp/s24b-check.gd`:

````gdscript
extends SceneTree
# Spec 24b: prawdziwe okno, prawdziwe zdarzenia myszy i klawiatury, zrzuty i płynność.
# godot --path . -s /tmp/s24b-check.gd -- KATALOG_ZRZUTOW SZEROKOSC WYSOKOSC

var _dir := ""
var _tag := ""
var _errors := 0
var _shell: Control
var _tab: MapTab
var _map: MapView
var _panel: Control

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_dir = args[0]
	_tag = "%sx%s" % [args[1], args[2]]
	DirAccess.make_dir_recursive_absolute(_dir)
	run(Vector2i(int(args[1]), int(args[2])))

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		print("BŁĄD ", _tag, ": ", what)

func _shot(name_: String) -> void:
	await _frames(4)
	root.get_texture().get_image().save_png(_dir.path_join("%s-%s.png" % [_tag, name_]))

func _button(at: Vector2, down: bool, index := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = index
	event.pressed = down
	root.push_input(event, true)

# Bez puszczenia kółka następne kliknięcie trafia w element spod kółka.
func _wheel(at: Vector2) -> void:
	_button(at, true, MOUSE_BUTTON_WHEEL_UP)
	_button(at, false, MOUSE_BUTTON_WHEEL_UP)

func _move(at: Vector2, relative := Vector2.ZERO) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.relative = relative
	root.push_input(event, true)

func _click(at: Vector2) -> void:
	_move(at)
	_button(at, true)
	_button(at, false)
	await _frames(3)

func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)
	await _frames(3)

func _town(id: String) -> Vector2:
	return _map.global_position + _map.to_view(MapGeometry.shared().town(id))

func _fps(label: String, step: Callable) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await _frames(5)
	var times: Array[int] = []
	for i in 150:
		var t := Time.get_ticks_usec()
		step.call(i)
		await process_frame
		times.append(Time.get_ticks_usec() - t)
	times.sort()
	var sum := 0
	for t in times:
		sum += t
	print(_tag, " ", label, ": średnio ", roundi(1e6 * times.size() / sum), " kl/s, 95% klatek do ",
		times[int(times.size() * 0.95)] / 1000.0, " ms, najgorsza ", times[-1] / 1000.0, " ms")
	_check(1e6 * times.size() / sum >= 60.0, label + " poniżej 60 kl/s")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)

func _scene(kind: String, province_id := "") -> MapScene:
	for scene: MapScene in _people().scenes:
		if scene.kind == kind and province_id in ["", scene.province_id]:
			return scene
	return null

func _people() -> MapPeopleLayer:
	return _map.get_node("%People")

func _spot(scene: MapScene) -> Vector2:
	return _map.global_position + _map.to_view(_people().position_of(scene))

func _look(at: Vector2, ratio: float) -> void:
	_map.show_whole_map()
	_map.zoom_at(_map.size * 0.5, ratio)
	_map.pan(_map.size * 0.5 - _map.to_view(at))

func _mission(resource: Resource, source: String, field: String, target: String) -> Resource:
	resource.source_id = source
	resource.set(field, target)
	return resource

# Ile pikseli różni się między dwiema klatkami w prostokącie okna.
func _changed(rect: Rect2i) -> int:
	var first := root.get_texture().get_image().get_region(rect)
	await _frames(20)
	var second := root.get_texture().get_image().get_region(rect)
	var count := 0
	for y in first.get_height():
		for x in first.get_width():
			if not first.get_pixel(x, y).is_equal_approx(second.get_pixel(x, y)):
				count += 1
	return count

func run(extent: Vector2i) -> void:
	# Błąd skryptu przerywa sprawdzenie bez zamknięcia okna, więc po minucie kończymy z błędem.
	create_timer(60.0).timeout.connect(func() -> void:
		print("BŁĄD ", _tag, ": sprawdzenie nie dobiegło końca")
		quit(1))
	await _frames(2)
	root.size = extent
	var gs: Node = load("res://scripts/engine/GameState.gd").new()
	root.add_child(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("eastern_christianity", ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	var wm := WarManager.new()
	var war := wm.declare_war("islam", "eastern_christianity", "border_dispute", gs)
	war.contested_provinces.append("lewant")
	war.ally_supporters.append("coptic_christianity")
	war.coalition_supporters["zoroastrianism"] = "islam"
	wm.declare_war("western_christianity", "slavic_paganism", "border_dispute", gs)
	var distant := War.new()	# bez wspólnej granicy, jak po utracie prowincji w trakcie wojny
	distant.attacker_id = "western_christianity"
	distant.defender_id = "arabian_paganism"
	gs.active_wars.append(distant)
	for entry: Array in [["islam", "persja", 72.0], ["western_christianity", "karthago", 90.0], ["eastern_christianity", "aleksandria", 30.0]]:
		gs.preacher_missions.append(_mission(PreacherMission.new(), entry[0], "province_id", entry[1]))
		graph.get_province(entry[1]).pressure[entry[0]] = entry[2]
	for entry: Array in [["coptic_christianity", "western_christianity"], ["western_christianity", "coptic_christianity"]]:
		gs.missionary_missions.append(_mission(MissionaryMission.new(), entry[0], "target_id", entry[1]))
	var start := Time.get_ticks_msec()
	_shell = load("res://scenes/ui/MainShell.tscn").instantiate()
	root.add_child(_shell)
	_shell.bind_state(gs)
	_shell.set_current_tab("map")
	await _frames(1)
	print(_tag, " wczytanie ", Time.get_ticks_msec() - start, " ms")
	await _frames(20)
	_tab = _shell.get_node("%MapTab")
	_map = _tab.get_node("%MapView")
	_panel = _tab.get_node("%DetailPanel")
	await _shot("1-start")
	_map.show_whole_map()
	await _shot("2-cala")

	# Kliknięcie w ludziki otwiera ich prowincję, także z daleka.
	for scene: MapScene in [_scene("battle", "armenia"), _scene("garrison"), _scene("preacher", "karthago")]:
		_map.show_whole_map()
		await _frames(2)
		await _click(_spot(scene))
		_check(_panel.visible and _panel.current_province_id == scene.province_id, "kliknięcie: %s w %s" % [scene.kind, scene.province_id])
		await _key(KEY_ESCAPE)
	var boat := _scene("boat", "karthago")
	_look(boat.at, 3.5)
	await _frames(2)
	await _click(_spot(boat))
	_check(_panel.visible and _panel.current_province_id == "karthago", "łódź nie otwiera prowincji")
	await _key(KEY_ESCAPE)

	for entry: Array in [["3-bitwa", _scene("battle", "armenia").at, 4.5], ["4-okupacja", _scene("garrison").at, 4.5],
			["5-kaznodzieja", _scene("preacher", "persja").at, 4.5], ["6-oboz", _scene("camp").at, 4.5],
			["7-bliski-wschod", MapGeometry.shared().town("lewant"), 2.6], ["8-europa", MapGeometry.shared().town("panonia"), 2.6],
			["9-najblizej", MapGeometry.shared().town("anatolia"), 6.0]]:
		_look(entry[1], entry[2])
		await _shot(entry[0])
	var missionary := _scene("missionary", "rzym")
	_people().time = missionary.at.distance_to(missionary.goal) / MapPeopleLayer.WALK_SPEED * 0.5 - missionary.phase * 3.0
	_look(_people().position_of(missionary), 4.5)
	await _shot("10-misjonarz-w-drodze")

	# Ruch i przełącznik w prawdziwym oknie.
	var battle := _scene("battle", "armenia")
	_look(battle.at, 4.5)
	await _frames(3)
	var scale_ := Vector2(root.get_texture().get_image().get_size()) / root.get_visible_rect().size
	var area := Rect2i(Rect2((_spot(battle) - Vector2(70, 40)) * scale_, Vector2(140, 80) * scale_))
	var moved := await _changed(area)
	_check(moved > 50, "bitwa się nie rusza (%d pikseli w %s)" % [moved, area])
	var button: Button = _map.get_node("%AnimationsButton")
	await _click(button.get_global_rect().get_center())
	await _frames(10)
	_check(not _people().is_processing(), "przełącznik nie zatrzymał ruchu")
	_check(await _changed(area) == 0, "ludziki ruszają się po wyłączeniu")
	await _shot("11-bez-animacji")
	await _click(button.get_global_rect().get_center())
	_check(_people().is_processing(), "przełącznik nie włączył ruchu")
	_shell.set_current_tab("faith")
	await _frames(2)
	_check(not _people().is_processing(), "animacje działają na innej zakładce")
	_shell.set_current_tab("map")
	await _frames(2)

	_map.show_whole_map()
	await _fps("cała mapa, bez ruchu widoku", func(_i: int) -> void: pass)
	await _fps("przybliżanie", func(i: int) -> void: _map.zoom_at(_map.size * 0.5, 1.02 if i < 75 else 1.0 / 1.02))
	_look(MapGeometry.shared().town("lewant"), 2.5)	# najwięcej ludzików naraz
	await _fps("dużo ludzików, przesuwanie", func(i: int) -> void: _map.pan(Vector2(8 if i % 40 < 20 else -8, 0)))
	var ids := _map.province_ids()
	await _fps("ruch myszy nad mapą", func(i: int) -> void: _move(_town(ids[i % ids.size()])))
	start = Time.get_ticks_usec()
	for i in 20:
		MapScenes.build(gs)
	print(_tag, " ustalenie scenek: ", (Time.get_ticks_usec() - start) / 20000.0, " ms")
	print(_tag, " KONIEC, błędów: ", _errors)
	quit(mini(_errors, 1))
````

- [ ] **Step 2: Oba okna, jedno po drugim** (razem poniżej dwóch minut; naraz zafałszowałyby pomiar płynności). Skrypt sam kończy się po minucie:

```bash
D=$PWD/cmux-assets/spec-24-map-b; godot --path . -s /tmp/s24b-check.gd -- $D 1280 720 > /tmp/s24b-check-1280.log 2>&1; godot --path . -s /tmp/s24b-check.gd -- $D 1600 900 > /tmp/s24b-check-1600.log 2>&1; grep -hE 'BŁĄD|ERROR|kl/s|scenek|wczytanie|KONIEC' /tmp/s24b-check-1280.log /tmp/s24b-check-1600.log
```

Oczekiwane: dwa razy `KONIEC, błędów: 0`, brak `SCRIPT ERROR`, każdy pomiar co najmniej 60 kl/s (prototyp: co najmniej 95 na ekranie 120 Hz), 22 zrzuty.

- [ ] **Step 3: Obejrzyj wszystkie zrzuty.** Sprawdź: strony bitwy stoją od strony swojej ziemi, garnizon jest w pasiastej prowincji, łodzie są na morzu, nikt nie zasłania miasta, z daleka nie ma scenek pokojowych. Uwagi opisz w raporcie.

- [ ] **Step 4: Dokumentacja.** Nałóż blok:

````diff
diff --git a/CLAUDE.md b/CLAUDE.md
index f93e65e..dbc1486 100644
--- a/CLAUDE.md
+++ b/CLAUDE.md
@@ -13,7 +13,7 @@ User-facing text, comments, commit messages, and specs are in **Polish**. Code i
 Test runner (GUT — Godot Unit Testing addon at `addons/gut/`):
 
 ```bash
-# Full suite (currently 1494 tests)
+# Full suite (currently 1538 tests)
 godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
 
 # Single test file (use res:// absolute path — relative names may not be picked up)
@@ -49,7 +49,7 @@ The engine layer is split into **data classes** (resources/data containers — `
 - **Refresh model:** every component has `bind_state(state)` and `refresh()`. After engine mutations, the chain `state_changed` signal → `MainShell.refresh()` → tab refresh causes a full rerender (no dirty-tracking). MapTab's `ProvinceDetailPanel` additionally refreshes itself on `war_declared` / `missionaries_sent` for immediate feedback.
 - **Identifier language:** all code identifiers (class names, file names, variables, signal names, religion/trait/faction/doctrine IDs) are English. Polish appears only in user-facing strings (`Label.text`, `display_name` in JSON), comments, commit messages, and `docs/` specs/plans.
 - **End-of-game flow:** `MainShell` instancjonuje `GameOverDialog` (scripts/ui/dialogs/) gdy `state.game_outcome != null` (gra wygrana) lub gracz dostał `defeated_at_turn != -1` (Plan 12). Przycisk End Turn dezaktywuje się przy game_outcome oraz gdy otwarte jest okienko decyzji wojennej (`WarDecisionDialog`). Plan 13 (`docs/superpowers/specs/13-victory-extensions-design.md`) rozszerza Plan 12 o D3 schizma totalna (3 frakcje w fazie 3 przez 2 tury) i 3 unikalne warunki wygranej: Reformacja Apostolska (Chrześcijaństwo Zachodnie), Dharmiczna Trwałość (Hinduizm), Środkowa Droga Globalna (Buddyzm). Plan 14 (`docs/superpowers/specs/14-coptic-citadel-design.md`) dodaje unikalny warunek "Cytadela Pustelnicza" dla Koptyjskiego Kościoła + 4 nowe prowincje (aleksandria, abisynia, libia, karthago). Plan 15 (`docs/superpowers/specs/15-ghost-edges-cleanup-design.md`) zamyka 3 pozostałe ghost edges przez dodanie prowincji jemen, italia_polnocna, tracja. Plan 16 (`docs/superpowers/specs/16-arabian-submission-design.md`) dodaje unikalny warunek "Przyjęcie Islamu" dla Religii Arabskich (doktrynalna mimikra profilu islamskiego: A≥65, B≥60, C≤35, D≥70 + mekka + 3 frakcje, przez 15 tur). Plan 17 (`docs/superpowers/specs/17-slavic-sacred-groves-design.md`) dodaje 7 prowincji Slavic heartland (arkona, gnieszno, morawy, panonia, gardariki, nowogrod, kijow) i unikalny warunek "Ziemia Świętych Gajów" dla Religii Słowiańskich (kontrola wszystkich 7 + A≤30, B≤30 przez 20 tur) — mapa ma teraz 26 prowincji. Plan 18 (`docs/superpowers/specs/18-npc-doctrine-ai-design.md`) — pierwsza implementacja AI: NPC religie dispatchują scholarów i auto-resolve ideas via faction-weighted heuristic. Nowa klasa `AIManager` (stateless, RefCounted, RNG injection dla testów). `TurnManager` ma `set_ai_override` setter dla test isolation. Plan 19 (`docs/superpowers/specs/19-war-ai-attack-design.md`) — pierwsza war AI: NPC atakujący wykonują `attack_province` per turn (cel musi graniczyć z atakującym — sąsiedztwo jest wymagane od spec 23; od etapu 7a uderza też obrońca, a odbicie własnej prowincji nie wymaga granicy). Brak NPC declarations/peace (Plan 20+). Plan 20 (`docs/superpowers/specs/20-war-ai-declare-peace-design.md`) — NPC proaktywnie deklarują wojny (tension >= 70 + pełne guards, od etapu 7b także szansa co najmniej `AI_WAR_MIN_WIN_CHANCE` w najlepszym ataku) i oferują pokój kontekstowo (attacker: contested OR weariness > 70; defender: weariness > 60; od etapu 7a okupant, także obrońca, żąda aneksji od razu i proponuje pierwszy). NPC rozstrzyga swoje klęski od spec 23 (`TurnManager._npc_resolve_defeats`); smart CB + forced_council — Plan 21+. Plan 21 (`docs/superpowers/specs/21-trust-bootstrap-design.md`) — bootstrap `theological_trust` przez asymetryczny drift do per-pair `affinity` (3-tier: same=35, related=20, cross=5, Iranian-bridge model). Religia ma nowe pole `religious_family` (4 rodziny: abrahamic, iranian, dharmic, pagan). Drift +0.5/turn aplikowany w `_process_diplomacy`. Bootstrap odblokowuje misjonarzy (>30) organicznie po ~70 turach dla same-family; suzerainty i sobór wymagają zaufania >40, a od etapu 6b (spec 23) NPC inicjują je same. Plan 22 (`docs/superpowers/specs/22-economic-cooperation-bootstrap-design.md`) — bootstrap `economic_cooperation` przez asymetryczny drift do per-pair geographic affinity (3-tier z liczby par sąsiadujących prowincji: strong border 3+ → 30, limited 1-2 → 15, no contact → 5). Drift +0.5/turn aplikowany w `_process_diplomacy` **wewnątrz war guard** (różnica od Plan 21 trust drift, który pozostaje poza war guard — handel rozpada się podczas wojny, dogmat nie). Bootstrap aktywuje econ-path do alliance threshold (60) jako realny budżet (po suzerainty: 30+20=50), a od etapu 6b (spec 23) sojusz mogą zawrzeć także same NPC.
-- **Map rendering** (`scripts/ui/map/`, spec 24): `MapView` (Control) ma warstwy od dołu: `ground` → `fill` → `hover` → `water` → `marks` → `alert` → `coast` → symbole terenu z `MapSymbols` (MultiMesh, zestaw `far` i `near`) → papier → miasta `ProvinceNode`; `ground`, `water` i `coast` to `MapTerrainLayer`, a `fill`, `hover`, `marks` i `alert` to `MapProvinceLayer`. Zmiana najechania odświeża tylko `%Hover`, bo pełne rysowanie `fill` kosztuje ok. 11 ms. Mapa tylko odczytuje stan: `refresh()` zmienia kolory i oznaczenia, nigdy widoku (`zoom`, `_offset`). Kształty daje `MapGeometry.shared()` z `data/map_geometry.json`; tego pliku nie edytuj ręcznie, robi go `tools/map/generate_map_geometry.gd` z danych Natural Earth (polecenie w nagłówku skryptu). **Prowincje stykają się na mapie wtedy i tylko wtedy, gdy sąsiadują w `provinces_historical.json`;** wyjątkiem są dwa szlaki morskie. Pilnuje tego `test_map_geometry.gd`, więc zmiana sąsiedztwa albo nowa prowincja wymaga punktów w `SEEDS` generatora i nowego pliku. `position` w JSON-ie nie służy już mapie. Mysz obsługuje `MapView` (przycisk miasta `ClickArea` ją przepuszcza i służy klawiaturze). Kolory ziem bierz z `UIConstants.map_color`, nie z `religion_color`. Panel prowincji leży nad mapą w `MapTab`; zamyka go `close_panel()`, a po otwarciu jego przyciski czekają `LAYOUT_SHIFT_GUARD_MSEC` (test, który klika od razu, woła `InputGuard.expire`). **Note:** `ProvinceNode` extends `Control` (not Node2D) so it nests cleanly inside MapView's Control hierarchy — putting Controls inside Node2D breaks input routing.
+- **Map rendering** (`scripts/ui/map/`, spec 24): `MapView` (Control) ma warstwy od dołu: `ground` → `fill` → `hover` → `water` → `marks` → `alert` → `coast` → symbole terenu z `MapSymbols` (MultiMesh, zestaw `far` i `near`) → papier → ludziki `MapPeopleLayer` → miasta `ProvinceNode`; `ground`, `water` i `coast` to `MapTerrainLayer`, a `fill`, `hover`, `marks` i `alert` to `MapProvinceLayer`. Zmiana najechania odświeża tylko `%Hover`, bo pełne rysowanie `fill` kosztuje ok. 11 ms. Mapa tylko odczytuje stan: `refresh()` zmienia kolory i oznaczenia, nigdy widoku (`zoom`, `_offset`). Kształty daje `MapGeometry.shared()` z `data/map_geometry.json`; tego pliku nie edytuj ręcznie, robi go `tools/map/generate_map_geometry.gd` z danych Natural Earth (polecenie w nagłówku skryptu). **Prowincje stykają się na mapie wtedy i tylko wtedy, gdy sąsiadują w `provinces_historical.json`;** wyjątkiem są dwa szlaki morskie. Pilnuje tego `test_map_geometry.gd`, więc zmiana sąsiedztwa albo nowa prowincja wymaga punktów w `SEEDS` generatora i nowego pliku. `position` w JSON-ie nie służy już mapie. Mysz obsługuje `MapView` (przycisk miasta `ClickArea` ją przepuszcza i służy klawiaturze). Kolory ziem bierz z `UIConstants.map_color`, nie z `religion_color`. Panel prowincji leży nad mapą w `MapTab`; zamyka go `close_panel()`, a po otwarciu jego przyciski czekają `LAYOUT_SHIFT_GUARD_MSEC` (test, który klika od razu, woła `InputGuard.expire`). Ludziki (spec 24b): `MapScenes.build(state)` zamienia stan gry na listę `MapScene` (same dane, bez losowania, więc odświeżenie nikogo nie przestawia), miejsca wylicza raz `MapSpots`, a `MapPeopleLayer` rysuje je siatkami z `MapFigures`. Pozycja zależy tylko od scenki i `time`. Nowy rodzaj scenki wymaga `_draw_<rodzaj>` i wpisu w `HIT`, a pokojowy także w `MapScene.PEACE_KINDS` i `MapScenes.PEACE_BY_TERRAIN`/`PEACE_TEXTS`. Ruch działa tylko na widocznej mapie i przy włączonym `MapPeopleLayer.animated` (statyczne; test, który je zmienia, przywraca `true`). Warstwa ma ustawiony `canvas_item_set_custom_rect`; bez niego silnik z bliska nie rysuje niczego. **Note:** `ProvinceNode` extends `Control` (not Node2D) so it nests cleanly inside MapView's Control hierarchy — putting Controls inside Node2D breaks input routing.
 
 ### Project conventions
 
````

- [ ] **Step 5: TEST.** Oczekiwane: 98 skryptów, 1538 testów, wszystkie przechodzą.

- [ ] **Step 6: Commit**

```bash
git add CLAUDE.md
git commit -m "docs: ludziki na mapie w CLAUDE.md"
```
