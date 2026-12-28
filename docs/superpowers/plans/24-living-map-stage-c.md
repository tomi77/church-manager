# Etap 24c: wybór religii na mapie — plan wdrożenia

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Religię wybiera się na tej samej mapie co w grze: każda ma jeden obszar w swoim kolorze, dużą nazwę, teren i ludziki, a kliknięcie otwiera jej kartę.

**Architecture:** Z `MapView` wychodzi wspólna podstawa `MapCanvas` (teren, przybliżanie, mysz, klawisze). Dzieli się ona na obszary: w `MapView` to prowincje, w nowym `ReligionMap` połączone ziemie religii. `StartMenu` łączy `ReligionMap` z kartą `ReligionCard`. Mapa wyboru czyta osobny, tymczasowy stan gry, więc autoload `GameState` zmienia się dopiero po **Rozpocznij grę**. Opisy zwycięstw daje `VictoryManager`. Zasady gry się nie zmieniają.

**Tech Stack:** Godot 4.8, GDScript 2.0, GUT.

**Spec:** `docs/superpowers/specs/24-living-map-design.md`, „Część 24c” i „Jakość”.

## Założenia przyjęte przez użytkownika (2026-12-28)

Spec i założenia są przyjęte. Plan rozstrzyga poniższe szczegóły; tak działa prototyp.

1. **Ludziki widać także z daleka,** najwyżej jedną scenkę na prowincję i nigdy pod nazwą religii. Po przybliżeniu są wszystkie i nazwa może wtedy którąś zasłonić. W grze z daleka scenek pokojowych nie ma.
2. **Na mapie wyboru nie ma miast ani świętych miejsc,** bo spec prosi o sam kolor, nazwę, teren i ludziki. Nie ma też przycisku **Moje ziemie**.
3. **Kolory ziem są mocniejsze niż w grze,** bo bez granic prowincji to one mówią, czyja jest ziemia. Religie Arabskie dostają ciemniejszy brąz, także na mapie w grze, bo dotychczasowy zlewał się z pustynią.
4. **Karta podaje też nazwy prowincji,** a przy zwycięstwie liczbę tur, przez które trzeba utrzymać warunek. Koptowie i Słowianie mają dopisek, że tury liczą się dopiero po wygranej wojnie albo zdobyciu prowincji. Karta opisuje tylko własne zwycięstwo religii, bez wspólnych.
5. **Kartę zamyka ×, `Esc` albo kliknięcie w morze.** Kliknięcie innej religii podmienia kartę. Religię wybiera też kliknięcie w jej nazwę albo ludzika, nawet gdy stoją na cudzej ziemi lub morzu. Mapa sama się przesuwa, żeby wybrana ziemia nie leżała pod kartą.
6. **Przez pierwsze 0,4 s po otwarciu karty „Rozpocznij grę” nie działa,** żeby szybkie dwa kliknięcia w mapę nie zaczęły gry. Tak samo po wyborze Enterem.
7. **Klawiatura:** Tab przechodzi po nazwach religii i podświetla ich ziemie, Enter otwiera kartę i ustawia się na „Rozpocznij grę”.
8. **Miejsca nazw są wpisane na stałe** dla siedmiu religii w grze. Test pilnuje, żeby nie nachodziły na siebie, a środek każdej leżał na jej ziemi. Długie nazwy wystają na morze albo do sąsiada.

## Zasady

- Identyfikatory po angielsku, teksty UI, komentarze i commity po polsku z pełnymi znakami. Wcięcia tabulatorami. Węzły przez `%Name`. Sygnały przez `emit_signal("nazwa")`.
- Bloki `diff` są względem stanu po poprzednim zadaniu i pochodzą wprost z gita. Zapisz blok do pliku i nałóż przez `git apply PLIK`. Nowe pliki, także `.uid`, też są w blokach.
- Po dodaniu pliku `.gd` uruchom `godot --headless --path . --import`. Pliki `.uid` z bloków muszą zostać bez zmian.
- Każdy commit kończy się pustą linią i stopką `Co-Authored-By` z instrukcji atrybucji sesji.
- `cmux-assets/` nie trafia do repo, więc `git status` pokaże ten katalog jako nieśledzony. Task 5 zapisuje tam tylko `cmux-assets/spec-24-map-c/`; reszty nie ruszaj.
- **PLIK** oznacza test jednego pliku: `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gtest=res://ŚCIEŻKA -gexit`.
- **TEST** oznacza pełny zestaw w sześciu procesach naraz (około 40 s). Nigdy nie uruchamiaj dwóch zestawów jednocześnie:

```bash
L=/tmp/s24c-gut; mkdir -p $L; find $L -name '*.log' -delete; find tests/ui -name 'test_*.gd' | sort | sed 's|^|res://|' > $L/ui.txt; (godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests/engine -gexit > $L/engine.log 2>&1 & for i in 0 1 2 3 4; do T=$(awk "NR%5==$i" $L/ui.txt | paste -sd, -); godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gexit "-gtest=$T" > $L/ui$i.log 2>&1 & done; wait); grep -hE 'SCRIPT ERROR|Parse Error|Failed\]' $L/*.log | sort | uniq -c; cat $L/*.log | awk '/^Scripts/{s+=$2} /^Tests/{t+=$2} /^Passing Tests/{p+=$3} END{print "SUMA skrypty",s,"testy",t,"przechodzi",p}'
```

GUT po cichu pomija plik, który się nie parsuje, więc zawsze porównuj liczbę skryptów i testów z podaną w kroku. Stan wyjściowy: 98 skryptów, 1553 testy.

## Pliki

| Plik | Odpowiedzialność |
|---|---|
| `scripts/engine/VictoryManager.gd` | które zwycięstwo jest własne, jego opis i liczba tur |
| `scripts/ui/map/MapCanvas.gd` | wspólna mapa: widok, mysz, klawisze, warstwy |
| `scripts/ui/map/MapView.gd` | mapa w grze: prowincje i miasta |
| `scripts/ui/map/ReligionMap.gd`, `.tscn` | mapa wyboru: ziemie i nazwy religii |
| `scripts/ui/map/MapGeometry.gd` | łączenie wielokątów w jeden obszar |
| `scripts/ui/ReligionCard.gd`, `.tscn` | karta wybranej religii |
| `scripts/ui/StartMenu.gd`, `.tscn` | ekran wyboru: mapa, karta, start gry |

## Chunk 1: Opisy zwycięstw i wspólna mapa

### Task 1: Opis własnego zwycięstwa

Karta religii potrzebuje opisu zwycięstwa, a trzy z siedmiu (Islam i oba Chrześcijaństwa) jeszcze go nie mają. Liczby pochodzą z tych samych stałych, które sprawdza silnik.

**Files:**
- Modify: `scripts/engine/VictoryManager.gd`
- Test: `tests/engine/test_victory_progress.gd`

- [ ] **Step 1: Testy.** Nałóż blok:

````diff
diff --git a/tests/engine/test_victory_progress.gd b/tests/engine/test_victory_progress.gd
index 9b2c2c5..c5b8747 100644
--- a/tests/engine/test_victory_progress.gd
+++ b/tests/engine/test_victory_progress.gd
@@ -108,6 +108,46 @@ func test_victory_rules_read_exactly() -> void:
 		var reason: String = counter["reason"]
 		assert_eq(VictoryManager.new().victory_rule(reason, gs), expected.get(reason, ""), reason)
 
+# Karta religii na ekranie wyboru (spec 24c) obiecuje dokładnie to zwycięstwo, które sprawdza silnik.
+func test_every_playable_religion_has_its_own_victory_with_a_rule() -> void:
+	var gs := _game()
+	var vm := VictoryManager.new()
+	var rules := {
+		"islam_caliphate": "Mekka, Jerozolima i liczba prowincji co najmniej 5",
+		"east_christianity_pentarchy": "liczba wasali co najmniej 3",
+		"western_reformation": "Rzym; prestiż ≥600; liczba wasali co najmniej 4",
+	}
+	for id: String in ["mekka", "jerozolima", "persja", "persepolis"]:
+		gs.province_graph.get_province(id).owner = "islam"
+	gs.get_religion(WEST).prestige = VictoryManager.WESTERN_PRESTIGE_REQUIRED
+	var playable := 0
+	for religion: Religion in gs.all_religions():
+		if religion.starting_provinces_snapshot.is_empty():
+			continue
+		playable += 1
+		var reason: String = VictoryManager.UNIQUE_VICTORIES[religion.id]
+		var turns := vm.victory_turns_required(reason)
+		if turns > 0:
+			for counter: Dictionary in VictoryManager.VICTORY_COUNTERS:
+				if counter["reason"] == reason:
+					gs.victory_progress[religion.id] = {counter["counter"]: turns}
+		else:
+			assert_eq(vm.victory_rule(reason, gs), rules[reason])
+			if reason != "islam_caliphate":	# wasale
+				for other: Religion in gs.all_religions():
+					other.suzerain_id = religion.id if other != religion else ""
+		assert_eq(vm.evaluate_unique_victory(religion, gs), reason, religion.id)
+		assert_ne(vm.victory_rule(reason, gs), "", religion.id)
+	assert_eq(playable, VictoryManager.UNIQUE_VICTORIES.size())
+
+func test_only_starting_lands_need_a_won_war_or_a_new_province() -> void:
+	var gs := _game()
+	var vm := VictoryManager.new()
+	var needing: Array = gs.all_religions().filter(func(religion: Religion) -> bool: return vm.needs_homeland_secured(religion)).map(
+		func(religion: Religion) -> String: return religion.id)
+	needing.sort()
+	assert_eq(needing, ["coptic_christianity", "slavic_paganism"])
+
 func _prepare(gs: Node, reason: String) -> String:
 	match reason:
 		"domination":
````

- [ ] **Step 2: Sprawdź, że testy nie przechodzą.** Uruchom PLIK dla `tests/engine/test_victory_progress.gd`. Oczekiwane: plik się nie parsuje, bo nie ma `UNIQUE_VICTORIES`.

- [ ] **Step 3: Kod.** Nałóż blok:

````diff
diff --git a/scripts/engine/VictoryManager.gd b/scripts/engine/VictoryManager.gd
index 7355dba..43cde9b 100644
--- a/scripts/engine/VictoryManager.gd
+++ b/scripts/engine/VictoryManager.gd
@@ -97,6 +97,16 @@ const VICTORY_COUNTERS: Array[Dictionary] = [
 	{"reason": "holy_land", "counter": "holy_land_turns",
 		"required": HOLY_LAND_TURNS_REQUIRED, "religion_id": ""},
 ]
+# Własne zwycięstwo każdej religii w grze (ekran wyboru); te same kody zwraca evaluate_unique_victory.
+const UNIQUE_VICTORIES: Dictionary = {
+	"islam": "islam_caliphate",
+	"western_christianity": "western_reformation",
+	"eastern_christianity": "east_christianity_pentarchy",
+	"zoroastrianism": "zoroastrianism_renaissance",
+	"coptic_christianity": "coptic_citadel",
+	"arabian_paganism": "arabian_submission",
+	"slavic_paganism": "slavic_sacred_groves",
+}
 # Liczniki z defeat_progress; dotyczą każdej religii.
 const DEFEAT_COUNTERS: Array[Dictionary] = [
 	{"reason": "elimination", "counter": "zero_provinces_turns", "required": ELIMINATION_TURNS_REQUIRED},
@@ -240,8 +250,27 @@ func victory_rule(reason: String, state: Node) -> String:
 		"slavic_sacred_groves":
 			return "%s; Dogmatyzm ≤%d, Hierarchia ≤%d" % [
 				_province_names(SLAVIC_SACRED_GROVES_IDS, state), int(SLAVIC_AXIS_A_MAX), int(SLAVIC_AXIS_B_MAX)]
+		"islam_caliphate":
+			return "%s i liczba prowincji co najmniej %d" % [
+				_province_names([ISLAM_MEKKA_ID, ISLAM_JERUSALEM_ID], state), ISLAM_PROVINCES_REQUIRED]
+		"east_christianity_pentarchy":
+			return "liczba wasali co najmniej %d" % EAST_CHRISTIANITY_VASSALS_REQUIRED
+		"western_reformation":
+			return "%s; prestiż ≥%d; liczba wasali co najmniej %d" % [
+				_province_names([WESTERN_ROME_ID], state), WESTERN_PRESTIGE_REQUIRED, WESTERN_VASSALS_REQUIRED]
 	return ""
 
+# Przez ile kolejnych tur trzeba utrzymać warunek; 0 = wystarczy go spełnić.
+func victory_turns_required(reason: String) -> int:
+	for counter: Dictionary in VICTORY_COUNTERS:
+		if counter["reason"] == reason:
+			return counter["required"]
+	return 0
+
+# Czy licznik rusza dopiero po wygranej wojnie albo zdobyciu prowincji.
+func needs_homeland_secured(religion: Religion) -> bool:
+	return not _homeland_ids(religion).is_empty()
+
 func _province_names(province_ids: Array, state: Node) -> String:
 	var names: Array[String] = []
 	for id: String in province_ids:
````

Potem `godot --headless --path . --import` i `git status --short`: pliki `.uid` mają zostać takie jak w bloku.

- [ ] **Step 4: PLIK dla `tests/engine/test_victory_progress.gd`, potem TEST.** Oczekiwane: brak linii o błędach, 98 skryptów, 1555 testów, wszystkie przechodzą.

- [ ] **Step 5:** **Commit**

```bash
git add tests/engine/test_victory_progress.gd scripts/engine/VictoryManager.gd
git commit -m "feat: opis własnego zwycięstwa każdej religii (spec 24c)"
```

### Task 2: Wspólna podstawa map

Czysty podział `MapView` na dwie klasy, bez zmiany działania. Chroni go 109 istniejących testów `tests/ui/test_map_*.gd`; tych testów nie zmieniaj.

**Files:**
- Create: `scripts/ui/map/MapCanvas.gd`
- Modify: `scripts/ui/map/MapView.gd`, `scripts/ui/map/MapProvinceLayer.gd`, `scripts/ui/map/MapPeopleLayer.gd`

- [ ] **Step 1: Kod.** Nałóż blok:

````diff
diff --git a/scripts/ui/map/MapCanvas.gd b/scripts/ui/map/MapCanvas.gd
new file mode 100644
index 0000000..d730d1e
--- /dev/null
+++ b/scripts/ui/map/MapCanvas.gd
@@ -0,0 +1,299 @@
+class_name MapCanvas
+extends Control
+
+# Wspólna mapa: teren, przybliżanie, przesuwanie, mysz i klawisze. Dzieli się na obszary (area):
+# w MapView są nimi prowincje, a w ReligionMap całe ziemie religii. Podklasa mówi, jakie to obszary i co znaczy ich wybór.
+
+signal selection_cleared
+
+const MAX_ZOOM_RATIO := 6.0		# względem widoku całej mapy
+const ZOOM_STEP := 1.25
+const WHEEL_STEP := 1.12
+const PAN_STEP := 60.0			# strzałki, w pikselach
+const ZOOM_IN_KEYS: Array[Key] = [KEY_PLUS, KEY_EQUAL, KEY_KP_ADD]
+const ZOOM_OUT_KEYS: Array[Key] = [KEY_MINUS, KEY_KP_SUBTRACT]
+const DRAG_THRESHOLD := 6.0		# mniejszy ruch to nadal kliknięcie
+# Krotność widoku całej mapy: początek i koniec przejścia między zestawami symboli.
+# Zakres jest wąski i leży między krokami kółka i przycisków, żeby widok nie stawał na dwóch zestawach naraz.
+# Dotyczy to okna 16:9; przy innych proporcjach i przy geście na gładziku może się to zdarzyć.
+const NEAR_SYMBOLS_FROM := 2.31
+const NEAR_SYMBOLS_FULL := 2.38
+const FOCUS_MARGIN := 72.0		# mieści też przycisk × obok panelu
+
+var state: Node = null
+var selected_id: String = ""
+var hovered_id: String = ""
+var zoom: float = 1.0
+var covered_right: float = 0.0:	# szerokość panelu, który zasłania prawy brzeg
+	set(value):
+		covered_right = value
+		if not area_ids().is_empty():
+			_apply_view()
+
+var fill_alpha: float = 0.27	# krycie koloru właściciela na terenie
+
+var _offset := Vector2.ZERO		# punkt mapy w lewym górnym rogu widoku
+var _pressed_at := Vector2.INF
+var _dragging: bool = false
+
+@onready var _content: Control = %MapContent
+@onready var _fill: MapProvinceLayer = %Fill
+@onready var _hover: MapProvinceLayer = %Hover
+@onready var _marks: MapProvinceLayer = %Marks
+@onready var _alert: MapProvinceLayer = %Alert
+@onready var _water: MapTerrainLayer = %Water
+@onready var _coast: MapTerrainLayer = %Coast
+@onready var _far_symbols: Node2D = %FarSymbols
+@onready var _near_symbols: Node2D = %NearSymbols
+@onready var _people: MapPeopleLayer = %People
+@onready var _nodes_layer: Control = %NodesLayer
+
+func _ready() -> void:
+	for layer: MapProvinceLayer in [_fill, _hover, _marks, _alert]:
+		layer.map = self
+	_people.map = self
+	_add_symbols(_far_symbols, "far")
+	_add_symbols(_near_symbols, "near")
+	%ZoomInButton.pressed.connect(func() -> void: zoom_at(size * 0.5, ZOOM_STEP))
+	%ZoomOutButton.pressed.connect(func() -> void: zoom_at(size * 0.5, 1.0 / ZOOM_STEP))
+	%WholeMapButton.pressed.connect(show_whole_map)
+	%AnimationsButton.set_pressed_no_signal(MapPeopleLayer.animated)
+	%AnimationsButton.toggled.connect(_people.set_animated)
+	resized.connect(_on_resized)
+	mouse_exited.connect(_set_hovered.bind(""))
+	visibility_changed.connect(_on_visibility_changed)
+	if state != null:
+		refresh()
+
+func bind_state(s: Node) -> void:
+	state = s
+	if is_inside_tree():
+		refresh()
+
+# ---------- obszary: uzupełnia podklasa ----------
+
+func refresh() -> void:
+	pass
+
+func area_ids() -> Array:
+	return []
+
+func polygons(_id: String) -> Array[PackedVector2Array]:
+	return []
+
+# Obrys obszaru odsunięty do środka o by.
+func inset(_id: String, _by: float = MapGeometry.BAND_INSET) -> Array[PackedVector2Array]:
+	return []
+
+func owner_of(id: String) -> String:
+	return id
+
+func occupier_of(_id: String) -> String:
+	return ""
+
+func threat_of(_id: String) -> String:
+	return ""
+
+func threat_level(_id: String) -> String:
+	return "none"
+
+# Obszar pod punktem widoku; "" = morze albo ziemia poza grą.
+func area_at(_point: Vector2) -> String:
+	return ""
+
+func _area_name(_id: String) -> String:
+	return ""
+
+# Czy punkt zajmuje coś, co leży nad ludzikami.
+func _covers_people(_point: Vector2) -> bool:
+	return false
+
+func _select(_id: String) -> void:
+	pass
+
+# Prostokąt mapy, który po wyborze obszaru ma być widoczny obok panelu.
+func _focus_box(_id: String) -> Rect2:
+	return Rect2()
+
+# Widok się zmienił. near: 0 = z daleka, 1 = z bliska.
+func _on_view_changed(_near: float) -> void:
+	pass
+
+# ---------- podświetlenie ----------
+
+func _set_hovered(id: String) -> void:
+	if hovered_id != id:
+		hovered_id = id
+		_hover.queue_redraw()
+
+func _get_tooltip(at: Vector2) -> String:
+	var scene := null if _covers_people(at) else _people.scene_at(at)
+	if scene != null:
+		return scene.description
+	var id := area_at(at)
+	return "" if id == "" else _area_name(id)
+
+# ---------- widok ----------
+
+func to_view(point: Vector2) -> Vector2:
+	return (point - _offset) * zoom
+
+func to_map(point: Vector2) -> Vector2:
+	return point / zoom + _offset
+
+func min_zoom() -> float:
+	var world := MapGeometry.shared().size
+	return maxf(maxf(size.x / world.x, size.y / world.y), 0.01)
+
+func zoom_at(point: Vector2, factor: float) -> void:
+	var anchor := to_map(point)
+	zoom = clampf(zoom * factor, min_zoom(), min_zoom() * MAX_ZOOM_RATIO)
+	_offset = anchor - point / zoom
+	_apply_view()
+
+func pan(by: Vector2) -> void:
+	_offset -= by / zoom
+	_apply_view()
+
+func show_whole_map() -> void:
+	zoom = min_zoom()
+	_offset = (MapGeometry.shared().size - size / zoom) * 0.5
+	_apply_view()
+	if covered_right > 0.0:
+		reveal(selected_id)
+
+# Odsuwa mapę, gdy obszar leży pod panelem albo przy samym brzegu.
+func reveal(id: String) -> void:
+	if not area_ids().has(id):
+		return
+	var box := _focus_box(id)
+	var at := to_view(box.position)
+	var room := Rect2(Vector2.ZERO, Vector2(size.x - covered_right, size.y)).grow(-FOCUS_MARGIN).abs()
+	var slack := room.size - box.size * zoom	# ujemny: obszar się nie mieści, więc staje na środku
+	var last := room.position + slack.max(Vector2.ZERO)
+	var target := at.clamp(room.position, last)
+	for axis in 2:
+		if slack[axis] < 0.0:
+			target[axis] = room.position[axis] + slack[axis] * 0.5
+	pan(target - at)
+
+func _on_resized() -> void:
+	if state == null or area_ids().is_empty() or size.x <= 0.0 or size.y <= 0.0:
+		return
+	zoom_at(size * 0.5, 1.0)
+	if covered_right > 0.0:
+		reveal(selected_id)
+
+func _apply_view() -> void:
+	# Pod panelem może być pusto, inaczej z daleka nie dałoby się wysunąć spod niego wschodnich prowincji.
+	var room := Vector2(size.x - covered_right, size.y)
+	_offset = _offset.clamp(Vector2.ZERO, (MapGeometry.shared().size - room / zoom).max(Vector2.ZERO))
+	_content.scale = Vector2.ONE * zoom
+	_content.position = -_offset * zoom
+	# Grubość linii zmienia się skokami, żeby nie rysować mapy od nowa przy każdym ruchu kółka.
+	var line_scale := 1.0 / pow(1.5, roundf(log(zoom) / log(1.5)))
+	for layer: Node2D in [_water, _coast, _marks, _alert]:
+		layer.line_scale = line_scale
+	var near := smoothstep(NEAR_SYMBOLS_FROM, NEAR_SYMBOLS_FULL, zoom / min_zoom())
+	_far_symbols.modulate.a = 1.0 - near
+	_far_symbols.visible = near < 1.0
+	_near_symbols.modulate.a = near
+	_near_symbols.visible = near > 0.0
+	_people.peace_alpha = near
+	_on_view_changed(near)
+
+# ---------- wejście ----------
+
+func _gui_input(event: InputEvent) -> void:
+	if event is InputEventMouseButton:
+		_on_mouse_button(event)
+	elif event is InputEventMouseMotion:
+		_on_mouse_motion(event)
+	elif event is InputEventMagnifyGesture:
+		zoom_at(event.position, event.factor)
+		accept_event()
+	elif event is InputEventPanGesture:
+		pan(-event.delta * 12.0)
+		accept_event()
+	elif event is InputEventKey and event.pressed:
+		_on_key(event)
+
+func _on_mouse_button(event: InputEventMouseButton) -> void:
+	match event.button_index:
+		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
+			if event.pressed:
+				zoom_at(event.position, WHEEL_STEP if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / WHEEL_STEP)
+			accept_event()
+		MOUSE_BUTTON_LEFT:
+			if event.pressed:
+				# Po pierwszym kliknięciu mapa mogła się przesunąć; drugie z pary trafiłoby gdzie indziej.
+				if not event.double_click:
+					_pressed_at = event.position
+					_dragging = false
+			elif _pressed_at != Vector2.INF:
+				var clicked := not _dragging
+				_pressed_at = Vector2.INF
+				_dragging = false
+				mouse_default_cursor_shape = Control.CURSOR_ARROW
+				if clicked:
+					_click(event.position)
+			accept_event()
+
+# Przeciąganie przerwane zmianą zakładki nie może trwać po powrocie.
+func _on_visibility_changed() -> void:
+	_pressed_at = Vector2.INF
+	_dragging = false
+	mouse_default_cursor_shape = Control.CURSOR_ARROW
+
+func _click(at: Vector2) -> void:
+	var id := area_at(at)
+	if id != "":
+		_select(id)
+	elif selected_id != "":
+		emit_signal("selection_cleared")
+
+func _on_mouse_motion(event: InputEventMouseMotion) -> void:
+	if _pressed_at == Vector2.INF:
+		_set_hovered(area_at(event.position))
+	elif _dragging:
+		pan(event.relative)
+	elif event.position.distance_to(_pressed_at) > DRAG_THRESHOLD:
+		_dragging = true
+		mouse_default_cursor_shape = Control.CURSOR_DRAG
+		_set_hovered("")
+		pan(event.position - _pressed_at)
+
+# Po kliknięciu nazwy, miasta albo przycisku fokus ma on, a klawisze przybliżania nadal należą do mapy.
+func _unhandled_key_input(event: InputEvent) -> void:
+	if event.pressed and event.keycode in ZOOM_IN_KEYS + ZOOM_OUT_KEYS and is_visible_in_tree():
+		var focused := get_viewport().gui_get_focus_owner()
+		if focused != null and is_ancestor_of(focused):
+			_on_key(event)
+
+func _on_key(event: InputEventKey) -> void:
+	if event.keycode in ZOOM_IN_KEYS:
+		zoom_at(size * 0.5, ZOOM_STEP)
+		accept_event()
+		return
+	if event.keycode in ZOOM_OUT_KEYS:
+		zoom_at(size * 0.5, 1.0 / ZOOM_STEP)
+		accept_event()
+		return
+	match event.keycode:
+		KEY_LEFT:
+			pan(Vector2(PAN_STEP, 0))
+		KEY_RIGHT:
+			pan(Vector2(-PAN_STEP, 0))
+		KEY_UP:
+			pan(Vector2(0, PAN_STEP))
+		KEY_DOWN:
+			pan(Vector2(0, -PAN_STEP))
+		_:
+			return
+	accept_event()
+
+func _add_symbols(layer: Node2D, set_name: String) -> void:
+	for kind: String in MapGeometry.shared().symbols[set_name]:
+		var instance := MultiMeshInstance2D.new()
+		instance.multimesh = MapSymbols.multimesh(set_name, kind)
+		layer.add_child(instance)
diff --git a/scripts/ui/map/MapCanvas.gd.uid b/scripts/ui/map/MapCanvas.gd.uid
new file mode 100644
index 0000000..dd8d346
--- /dev/null
+++ b/scripts/ui/map/MapCanvas.gd.uid
@@ -0,0 +1 @@
+uid://bcrqqnyp187rl
diff --git a/scripts/ui/map/MapPeopleLayer.gd b/scripts/ui/map/MapPeopleLayer.gd
index 1af36c8..7d1ea27 100644
--- a/scripts/ui/map/MapPeopleLayer.gd
+++ b/scripts/ui/map/MapPeopleLayer.gd
@@ -22,7 +22,7 @@ const WANDER := {"shepherd": 9.0, "caravan": 16.0, "monk": 11.0, "boat": MapSpot
 
 static var animated: bool = true	# przełącznik „Animacje”; zostaje na następną partię
 
-var map: MapView = null
+var map: MapCanvas = null
 var scenes: Array[MapScene] = []
 var time: float = 0.0
 var peace_alpha: float = 0.0:	# widoczność scenek pokojowych
diff --git a/scripts/ui/map/MapProvinceLayer.gd b/scripts/ui/map/MapProvinceLayer.gd
index 2505a00..87adbc7 100644
--- a/scripts/ui/map/MapProvinceLayer.gd
+++ b/scripts/ui/map/MapProvinceLayer.gd
@@ -1,8 +1,8 @@
 class_name MapProvinceLayer
 extends Node2D
 
-# Kolory prowincji i oznaczenia stanu. „fill” leży pod rzekami, „marks” nad nimi, „alert” pulsuje osobno.
-# „hover” to sama najechana prowincja, żeby ruch myszy nie rysował od nowa wszystkich kolorów.
+# Kolory obszarów mapy (prowincji albo ziem religii) i oznaczenia stanu. „fill” leży pod rzekami, „marks” nad nimi, „alert” pulsuje osobno.
+# „hover” to sam najechany obszar, żeby ruch myszy nie rysował od nowa wszystkich kolorów.
 
 @export_enum("fill", "hover", "marks", "alert") var part: String = "fill"
 
@@ -10,7 +10,7 @@ const HIGHLIGHT := Color("fff6d8")	# wybór i najechanie
 const SELECTED_WIDTH := 5.5
 const THREAT_WIDTH := 4.5
 
-var map: MapView = null
+var map: MapCanvas = null
 var line_scale: float = 1.0:
 	set(value):
 		if not is_equal_approx(line_scale, value):
@@ -20,45 +20,44 @@ var line_scale: float = 1.0:
 func _draw() -> void:
 	if map == null or map.state == null:
 		return
-	var geometry := MapGeometry.shared()
-	var ids := map.province_ids()
+	var ids := map.area_ids()
 	match part:
 		"fill":
 			for id: String in ids:
-				_draw_fill(geometry, id)
+				_draw_fill(id)
 		"hover":
 			if map.hovered_id in ids:	# neutralne rozjaśnienie: kolor właściciela zmieniałby odcień pasów okupanta
-				for polygon in geometry.polygons(map.hovered_id):
+				for polygon in map.polygons(map.hovered_id):
 					draw_colored_polygon(polygon, Color(HIGHLIGHT, 0.2))
 		"marks":	# osobne przebiegi, żeby granica sąsiada nie przecięła obwódki
 			for id: String in ids:
-				for polygon in geometry.polygons(id):
+				for polygon in map.polygons(id):
 					MapTerrainLayer.outline(self, polygon, Color(MapSymbols.INK, 0.8), 1.2 * line_scale)
 			for id: String in ids:
 				if map.threat_level(id) == "subtle":
-					_draw_threat(geometry, id, 0.7)
+					_draw_threat(id, 0.7)
 			if map.selected_id in ids:
-				for polygon in geometry.polygons(map.selected_id):
+				for polygon in map.polygons(map.selected_id):
 					MapTerrainLayer.outline(self, polygon, MapSymbols.INK, SELECTED_WIDTH * line_scale)
 					MapTerrainLayer.outline(self, polygon, HIGHLIGHT, 3.2 * line_scale)
 		"alert":
 			for id: String in ids:
 				if map.threat_level(id) == "alert":
-					_draw_threat(geometry, id, 0.95)
+					_draw_threat(id, 0.95)
 
-func _draw_fill(geometry: MapGeometry, id: String) -> void:
+func _draw_fill(id: String) -> void:
 	var color := UIConstants.map_color(map.owner_of(id))
-	for polygon in geometry.polygons(id):
-		draw_colored_polygon(polygon, Color(color, 0.27))
-	for ring in geometry.inset(id):
+	for polygon in map.polygons(id):
+		draw_colored_polygon(polygon, Color(color, map.fill_alpha))
+	for ring in map.inset(id):
 		MapTerrainLayer.outline(self, ring, Color(color, 0.5), MapGeometry.BAND_INSET * 2.0)
 	var occupier := map.occupier_of(id)
 	if occupier != "":
-		for line in geometry.stripes(id):
+		for line in MapGeometry.shared().stripes(id):
 			draw_polyline(line, Color(UIConstants.map_color(occupier), 0.72), 3.2)
 
-func _draw_threat(geometry: MapGeometry, id: String, alpha: float) -> void:
-	for ring in geometry.inset(id, threat_inset(line_scale)):
+func _draw_threat(id: String, alpha: float) -> void:
+	for ring in map.inset(id, threat_inset(line_scale)):
 		MapTerrainLayer.outline(self, ring, Color(UIConstants.map_color(map.threat_of(id)), alpha), THREAT_WIDTH * line_scale)
 
 # Zagrożenie zaczyna się za obwódką wyboru, więc obie widać naraz przy każdym przybliżeniu.
diff --git a/scripts/ui/map/MapView.gd b/scripts/ui/map/MapView.gd
index efd3677..35b7f15 100644
--- a/scripts/ui/map/MapView.gd
+++ b/scripts/ui/map/MapView.gd
@@ -1,81 +1,23 @@
 class_name MapView
-extends Control
+extends MapCanvas
 
-# Mapa świata: warstwy w MapContent, przybliżanie i przesuwanie, wybór prowincji (spec 24a).
+# Mapa świata w grze: prowincje, miasta i ich oznaczenia (spec 24a).
 # Tylko odczytuje stan gry. Odświeżenie zmienia kolory i oznaczenia, nigdy widoku.
 
 signal province_selected(province_id: String)
-signal selection_cleared
 
 const ProvinceNodeScene := preload("res://scenes/ui/map/ProvinceNode.tscn")
-const MAX_ZOOM_RATIO := 6.0		# względem widoku całej mapy
-const ZOOM_STEP := 1.25
-const WHEEL_STEP := 1.12
-const PAN_STEP := 60.0			# strzałki, w pikselach
-const ZOOM_IN_KEYS: Array[Key] = [KEY_PLUS, KEY_EQUAL, KEY_KP_ADD]
-const ZOOM_OUT_KEYS: Array[Key] = [KEY_MINUS, KEY_KP_SUBTRACT]
-const DRAG_THRESHOLD := 6.0		# mniejszy ruch to nadal kliknięcie
-# Krotność widoku całej mapy: początek i koniec przejścia między zestawami symboli.
-# Zakres jest wąski i leży między krokami kółka i przycisków, żeby widok nie stawał na dwóch zestawach naraz.
-# Dotyczy to okna 16:9; przy innych proporcjach i przy geście na gładziku może się to zdarzyć.
-const NEAR_SYMBOLS_FROM := 2.31
-const NEAR_SYMBOLS_FULL := 2.38
 const HOME_MARGIN := 60.0
-const FOCUS_MARGIN := 72.0		# mieści też przycisk × obok panelu
 const TOWN_HIT := Rect2(-18, -16, 36, 30)
 
-var state: Node = null
-var selected_id: String = ""
-var hovered_id: String = ""
-var zoom: float = 1.0
-var covered_right: float = 0.0:	# szerokość panelu, który zasłania prawy brzeg
-	set(value):
-		covered_right = value
-		if not _nodes.is_empty():
-			_apply_view()
-
 var _nodes: Dictionary = {}		# id → ProvinceNode
 var _occupiers: Dictionary = {}	# prowincja → okupant
-var _offset := Vector2.ZERO		# punkt mapy w lewym górnym rogu widoku
 var _view_owner: String = ""	# religia, dla której ustawiono widok startowy
-var _pressed_at := Vector2.INF
-var _dragging: bool = false
 var _pulse: Tween = null
 
-@onready var _content: Control = %MapContent
-@onready var _fill: MapProvinceLayer = %Fill
-@onready var _hover: MapProvinceLayer = %Hover
-@onready var _marks: MapProvinceLayer = %Marks
-@onready var _alert: MapProvinceLayer = %Alert
-@onready var _water: MapTerrainLayer = %Water
-@onready var _coast: MapTerrainLayer = %Coast
-@onready var _far_symbols: Node2D = %FarSymbols
-@onready var _near_symbols: Node2D = %NearSymbols
-@onready var _people: MapPeopleLayer = %People
-@onready var _nodes_layer: Control = %NodesLayer
-
 func _ready() -> void:
-	for layer: MapProvinceLayer in [_fill, _hover, _marks, _alert]:
-		layer.map = self
-	_people.map = self
-	_add_symbols(_far_symbols, "far")
-	_add_symbols(_near_symbols, "near")
-	%ZoomInButton.pressed.connect(func() -> void: zoom_at(size * 0.5, ZOOM_STEP))
-	%ZoomOutButton.pressed.connect(func() -> void: zoom_at(size * 0.5, 1.0 / ZOOM_STEP))
-	%WholeMapButton.pressed.connect(show_whole_map)
+	super()
 	%HomeButton.pressed.connect(show_home)
-	%AnimationsButton.set_pressed_no_signal(MapPeopleLayer.animated)
-	%AnimationsButton.toggled.connect(_people.set_animated)
-	resized.connect(_on_resized)
-	mouse_exited.connect(_set_hovered.bind(""))
-	visibility_changed.connect(_on_visibility_changed)
-	if state != null:
-		refresh()
-
-func bind_state(s: Node) -> void:
-	state = s
-	if is_inside_tree():
-		refresh()
 
 func refresh() -> void:
 	if state == null or state.province_graph == null:
@@ -100,6 +42,15 @@ func refresh() -> void:
 func province_ids() -> Array:
 	return _nodes.keys()
 
+func area_ids() -> Array:
+	return province_ids()
+
+func polygons(id: String) -> Array[PackedVector2Array]:
+	return MapGeometry.shared().polygons(id)
+
+func inset(id: String, by: float = MapGeometry.BAND_INSET) -> Array[PackedVector2Array]:
+	return MapGeometry.shared().inset(id, by)
+
 func owner_of(id: String) -> String:
 	return _nodes[id].province.owner
 
@@ -138,7 +89,7 @@ func set_selected_id(id: String) -> void:
 	_marks.queue_redraw()
 	_update_names()
 
-func _on_node_pressed(province_id: String) -> void:
+func _select(province_id: String) -> void:
 	set_selected_id(province_id)
 	emit_signal("province_selected", province_id)
 
@@ -167,46 +118,19 @@ func _province_of(scene: MapScene) -> String:
 	var here := _land_at(_people.position_of(scene)) if scene.kind == "missionary" else ""
 	return scene.province_id if here == "" else here
 
-func _set_hovered(id: String) -> void:
-	if hovered_id != id:
-		hovered_id = id
-		_hover.queue_redraw()
-
-func _get_tooltip(at: Vector2) -> String:
-	var scene := _people.scene_at(at) if _town_at(at) == "" else null
-	if scene != null:
-		return scene.description
-	var id := province_at(at)
-	return "" if id == "" else _nodes[id].province.display_name
-
-# ---------- widok ----------
-
-func to_view(point: Vector2) -> Vector2:
-	return (point - _offset) * zoom
-
-func to_map(point: Vector2) -> Vector2:
-	return point / zoom + _offset
+func area_at(point: Vector2) -> String:
+	return province_at(point)
 
-func min_zoom() -> float:
-	var world := MapGeometry.shared().size
-	return maxf(maxf(size.x / world.x, size.y / world.y), 0.01)
+func _area_name(id: String) -> String:
+	return _nodes[id].province.display_name
 
-func zoom_at(point: Vector2, factor: float) -> void:
-	var anchor := to_map(point)
-	zoom = clampf(zoom * factor, min_zoom(), min_zoom() * MAX_ZOOM_RATIO)
-	_offset = anchor - point / zoom
-	_apply_view()
+func _covers_people(point: Vector2) -> bool:
+	return _town_at(point) != ""
 
-func pan(by: Vector2) -> void:
-	_offset -= by / zoom
-	_apply_view()
+func _focus_box(id: String) -> Rect2:
+	return Rect2(MapGeometry.shared().town(id), Vector2.ZERO)
 
-func show_whole_map() -> void:
-	zoom = min_zoom()
-	_offset = (MapGeometry.shared().size - size / zoom) * 0.5
-	_apply_view()
-	if covered_right > 0.0:
-		reveal(selected_id)
+# ---------- widok ----------
 
 func show_home() -> void:
 	var box := Rect2()
@@ -223,45 +147,18 @@ func show_home() -> void:
 	_offset = box.get_center() - room * 0.5 / zoom
 	_apply_view()
 
-# Odsuwa mapę, gdy miasto leży pod panelem albo przy samym brzegu.
-func reveal(id: String) -> void:
-	if not _nodes.has(id):
-		return
-	var at := to_view(MapGeometry.shared().town(id))
-	var room := Rect2(Vector2.ZERO, Vector2(size.x - covered_right, size.y)).grow(-FOCUS_MARGIN).abs()
-	pan(at.clamp(room.position, room.end) - at)
-
 func _ensure_home_view() -> void:
 	if size.x > 0.0 and size.y > 0.0 and _view_owner != state.player_religion_id:
 		_view_owner = state.player_religion_id
 		show_home()
 
 func _on_resized() -> void:
-	if state == null or _nodes.is_empty() or size.x <= 0.0 or size.y <= 0.0:
-		return
-	if _view_owner == "":
+	if _view_owner == "" and not _nodes.is_empty():
 		_ensure_home_view()
 	else:
-		zoom_at(size * 0.5, 1.0)
-		if covered_right > 0.0:
-			reveal(selected_id)
+		super()
 
-func _apply_view() -> void:
-	# Pod panelem może być pusto, inaczej z daleka nie dałoby się wysunąć spod niego wschodnich prowincji.
-	var room := Vector2(size.x - covered_right, size.y)
-	_offset = _offset.clamp(Vector2.ZERO, (MapGeometry.shared().size - room / zoom).max(Vector2.ZERO))
-	_content.scale = Vector2.ONE * zoom
-	_content.position = -_offset * zoom
-	# Grubość linii zmienia się skokami, żeby nie rysować mapy od nowa przy każdym ruchu kółka.
-	var line_scale := 1.0 / pow(1.5, roundf(log(zoom) / log(1.5)))
-	for layer: Node2D in [_water, _coast, _marks, _alert]:
-		layer.line_scale = line_scale
-	var near := smoothstep(NEAR_SYMBOLS_FROM, NEAR_SYMBOLS_FULL, zoom / min_zoom())
-	_far_symbols.modulate.a = 1.0 - near
-	_far_symbols.visible = near < 1.0
-	_near_symbols.modulate.a = near
-	_near_symbols.visible = near > 0.0
-	_people.peace_alpha = near
+func _on_view_changed(_near: float) -> void:
 	for id: String in _nodes:
 		_nodes[id].place(MapGeometry.shared().town(id), zoom)
 	_update_names()
@@ -289,113 +186,20 @@ func _update_names() -> void:
 		if node.name_visible:
 			taken.append(rect)
 
-# ---------- wejście ----------
-
-func _gui_input(event: InputEvent) -> void:
-	if event is InputEventMouseButton:
-		_on_mouse_button(event)
-	elif event is InputEventMouseMotion:
-		_on_mouse_motion(event)
-	elif event is InputEventMagnifyGesture:
-		zoom_at(event.position, event.factor)
-		accept_event()
-	elif event is InputEventPanGesture:
-		pan(-event.delta * 12.0)
-		accept_event()
-	elif event is InputEventKey and event.pressed:
-		_on_key(event)
-
-func _on_mouse_button(event: InputEventMouseButton) -> void:
-	match event.button_index:
-		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
-			if event.pressed:
-				zoom_at(event.position, WHEEL_STEP if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / WHEEL_STEP)
-			accept_event()
-		MOUSE_BUTTON_LEFT:
-			if event.pressed:
-				# Po pierwszym kliknięciu mapa mogła się przesunąć; drugie z pary trafiłoby gdzie indziej.
-				if not event.double_click:
-					_pressed_at = event.position
-					_dragging = false
-			elif _pressed_at != Vector2.INF:
-				var clicked := not _dragging
-				_pressed_at = Vector2.INF
-				_dragging = false
-				mouse_default_cursor_shape = Control.CURSOR_ARROW
-				if clicked:
-					_click(event.position)
-			accept_event()
-
-# Przeciąganie przerwane zmianą zakładki nie może trwać po powrocie.
 func _on_visibility_changed() -> void:
-	_pressed_at = Vector2.INF
-	_dragging = false
-	mouse_default_cursor_shape = Control.CURSOR_ARROW
+	super()
 	_update_pulse()
 
-func _click(at: Vector2) -> void:
-	var id := province_at(at)
-	if id != "":
-		_on_node_pressed(id)
-	elif selected_id != "":
-		emit_signal("selection_cleared")
-
-func _on_mouse_motion(event: InputEventMouseMotion) -> void:
-	if _pressed_at == Vector2.INF:
-		_set_hovered(province_at(event.position))
-	elif _dragging:
-		pan(event.relative)
-	elif event.position.distance_to(_pressed_at) > DRAG_THRESHOLD:
-		_dragging = true
-		mouse_default_cursor_shape = Control.CURSOR_DRAG
-		_set_hovered("")
-		pan(event.position - _pressed_at)
-
-# Po kliknięciu miasta albo przycisku fokus ma on, a klawisze przybliżania nadal należą do mapy.
-func _unhandled_key_input(event: InputEvent) -> void:
-	if event.pressed and event.keycode in ZOOM_IN_KEYS + ZOOM_OUT_KEYS and is_visible_in_tree():
-		var focused := get_viewport().gui_get_focus_owner()
-		if focused != null and is_ancestor_of(focused):
-			_on_key(event)
-
-func _on_key(event: InputEventKey) -> void:
-	if event.keycode in ZOOM_IN_KEYS:
-		zoom_at(size * 0.5, ZOOM_STEP)
-		accept_event()
-		return
-	if event.keycode in ZOOM_OUT_KEYS:
-		zoom_at(size * 0.5, 1.0 / ZOOM_STEP)
-		accept_event()
-		return
-	match event.keycode:
-		KEY_LEFT:
-			pan(Vector2(PAN_STEP, 0))
-		KEY_RIGHT:
-			pan(Vector2(-PAN_STEP, 0))
-		KEY_UP:
-			pan(Vector2(0, PAN_STEP))
-		KEY_DOWN:
-			pan(Vector2(0, -PAN_STEP))
-		_:
-			return
-	accept_event()
-
 # ---------- budowa ----------
 
 func _spawn_node(id: String) -> void:
 	var node: ProvinceNode = ProvinceNodeScene.instantiate()
 	_nodes_layer.add_child(node)
 	node.place(MapGeometry.shared().town(id), zoom)
-	node.pressed.connect(_on_node_pressed)
+	node.pressed.connect(_select)
 	node.get_node("%ClickArea").focus_entered.connect(reveal.bind(id))	# Tab nie trafia na niewidoczne miasto
 	_nodes[id] = node
 
-func _add_symbols(layer: Node2D, set_name: String) -> void:
-	for kind: String in MapGeometry.shared().symbols[set_name]:
-		var instance := MultiMeshInstance2D.new()
-		instance.multimesh = MapSymbols.multimesh(set_name, kind)
-		layer.add_child(instance)
-
 func _update_pulse() -> void:
 	var needed: bool = is_visible_in_tree() \
 			and _nodes.keys().any(func(id: String) -> bool: return threat_level(id) == "alert")
````

Potem `godot --headless --path . --import` i `git status --short`: plik `.uid` ma zostać taki jak w bloku.

- [ ] **Step 2: TEST.** Oczekiwane: brak linii o błędach, 98 skryptów, 1555 testów, wszystkie przechodzą.

- [ ] **Step 3:** **Commit**

```bash
git add scripts/ui/map/MapCanvas.gd scripts/ui/map/MapCanvas.gd.uid scripts/ui/map/MapView.gd scripts/ui/map/MapProvinceLayer.gd scripts/ui/map/MapPeopleLayer.gd
git commit -m "refactor: MapCanvas, wspólna podstawa map (spec 24c)"
```

## Chunk 2: Mapa religii

### Task 3: Mapa religii

`ReligionMap` łączy prowincje każdej religii w jeden obszar, podpisuje go i podświetla w całości.

**Files:**
- Create: `scripts/ui/map/ReligionMap.gd`, `scenes/ui/map/ReligionMap.tscn`
- Modify: `scripts/ui/map/MapGeometry.gd`
- Test: `tests/ui/test_religion_map.gd`

- [ ] **Step 1: Testy.** Nałóż blok:

````diff
diff --git a/tests/ui/test_religion_map.gd b/tests/ui/test_religion_map.gd
new file mode 100644
index 0000000..d0da6c5
--- /dev/null
+++ b/tests/ui/test_religion_map.gd
@@ -0,0 +1,230 @@
+extends GutTest
+
+const ReligionMapScene := preload("res://scenes/ui/map/ReligionMap.tscn")
+const GameStateScript := preload("res://scripts/engine/GameState.gd")
+const EXTENT := Vector2(1232, 602)	# miejsce mapy na ekranie wyboru w oknie 1280×720
+
+func _make_state() -> Node:
+	var gs: Node = GameStateScript.new()
+	add_child_autofree(gs)
+	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
+	gs.initialize("", ReligionLoader.with_provinces(
+		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
+	return gs
+
+func _view(extent := EXTENT) -> ReligionMap:
+	var viewport := SubViewport.new()
+	viewport.size = Vector2i(extent)
+	add_child_autofree(viewport)
+	var map: ReligionMap = ReligionMapScene.instantiate()
+	viewport.add_child(map)
+	map.bind_state(_make_state())
+	await get_tree().process_frame
+	await get_tree().process_frame
+	return map
+
+func _click(map: ReligionMap, at: Vector2) -> void:
+	for down: bool in [true, false]:
+		var event := InputEventMouseButton.new()
+		event.position = at
+		event.button_index = MOUSE_BUTTON_LEFT
+		event.pressed = down
+		map.get_viewport().push_input(event, true)
+
+func _town(map: ReligionMap, id: String) -> Vector2:
+	return map.to_view(MapGeometry.shared().town(id))
+
+func _land_size(polygon: PackedVector2Array) -> float:
+	return absf(MapGeometry.signed_area(polygon))
+
+# ---------- ziemie ----------
+
+func test_each_religions_land_is_one_area_without_inner_borders() -> void:
+	var map := await _view()
+	assert_eq(map.area_ids().size(), 7)
+	for id: String in map.area_ids():
+		var provinces := 0.0
+		for province: Province in map.state.province_graph.provinces_with_owner(id):
+			for polygon in MapGeometry.shared().polygons(province.id):
+				provinces += _land_size(polygon)
+		var joined := 0.0
+		for polygon in map.polygons(id):
+			joined += _land_size(polygon)
+		assert_almost_eq(joined, provinces, provinces * 0.001, id)
+	# Duże osobne kawałki to tylko ziemie rozdzielone morzem albo obcą prowincją.
+	var pieces := {}
+	for id: String in map.area_ids():
+		pieces[id] = map.polygons(id).filter(func(polygon: PackedVector2Array) -> bool: return _land_size(polygon) > 5000.0).size()
+	assert_eq(pieces, {"islam": 1, "western_christianity": 1, "eastern_christianity": 3, "zoroastrianism": 1,
+		"coptic_christianity": 1, "arabian_paganism": 1, "slavic_paganism": 1})
+
+func test_joining_does_not_depend_on_the_order() -> void:
+	var squares: Array[PackedVector2Array] = []
+	for x: float in [0.0, 20.0, 10.0]:	# środkowy łączy dwa, które leżały osobno
+		squares.append(PackedVector2Array([Vector2(x, 0), Vector2(x + 10, 0), Vector2(x + 10, 10), Vector2(x, 10)]))
+	for i in 3:
+		var joined := MapGeometry.join(squares)
+		assert_eq(joined.size(), 1)
+		assert_almost_eq(_land_size(joined[0]), 300.0, 0.1)
+		squares.append(squares.pop_front())
+	assert_eq(MapGeometry.join([squares[0], squares[1]] as Array[PackedVector2Array]).size() +
+		MapGeometry.join([squares[1], squares[2]] as Array[PackedVector2Array]).size() +
+		MapGeometry.join([squares[0], squares[2]] as Array[PackedVector2Array]).size(), 4, "osobne zostają osobne")
+
+func test_the_preview_draws_no_occupation_or_threat() -> void:
+	var map := await _view()
+	for id: String in map.area_ids():
+		assert_eq(map.owner_of(id), id)
+		assert_eq(map.occupier_of(id), "")
+		assert_eq(map.threat_level(id), "none")
+		assert_gt(map.inset(id).size(), 0)
+
+# ---------- wybór ----------
+
+func test_a_click_on_any_province_or_name_selects_the_religion() -> void:
+	var map := await _view()
+	watch_signals(map)
+	var count := 0
+	for province: Province in map.state.province_graph.all_provinces():
+		var at := _town(map, province.id)
+		if not Rect2(Vector2.ZERO, map.size).has_point(at) or map._name_at(at) not in ["", province.owner]:
+			continue
+		_click(map, at)
+		count += 1
+		assert_eq(map.selected_id, province.owner, province.id)
+		assert_signal_emit_count(map, "religion_selected", count)
+	assert_gt(count, 20)
+	for id: String in map.area_ids():
+		_click(map, map.name_rect(id).get_center())
+		assert_signal_emitted_with_parameters(map, "religion_selected", [id])
+
+func test_a_click_on_a_boat_at_sea_selects_its_religion() -> void:
+	var map := await _view()
+	var people: MapPeopleLayer = map.get_node("%People")
+	var boats := people.scenes.filter(func(scene: MapScene) -> bool: return scene.kind == "boat")
+	assert_gt(boats.size(), 0)
+	var at := map.to_view(people.position_of(boats[0]))
+	assert_eq(MapGeometry.shared().province_at(map.to_map(at)), "", "łódź jest na morzu")
+	_click(map, at)
+	assert_eq(map.selected_id, boats[0].religion_id)
+
+func test_selecting_redraws_the_ring_and_land_is_coloured_stronger_than_in_game() -> void:
+	var map := await _view()
+	await get_tree().process_frame
+	watch_signals(map.get_node("%Marks"))
+	map.set_selected_id("islam")
+	await get_tree().process_frame
+	assert_signal_emitted(map.get_node("%Marks"), "draw")
+	var game: MapView = autofree(MapView.new())
+	assert_gt(map.fill_alpha, game.fill_alpha)
+
+func test_a_click_on_the_sea_clears_only_an_existing_selection() -> void:
+	var map := await _view()
+	watch_signals(map)
+	var sea := map.to_view(Vector2(200, 600))
+	_click(map, sea)
+	assert_signal_not_emitted(map, "selection_cleared")
+	_click(map, _town(map, "egipt"))
+	_click(map, sea)
+	assert_signal_emitted(map, "selection_cleared")
+
+func test_hover_marks_the_whole_religion() -> void:
+	var map := await _view()
+	map.get_viewport().notification(Node.NOTIFICATION_VP_MOUSE_ENTER)	# bez tego osobny viewport nie śledzi kursora
+	var event := InputEventMouseMotion.new()
+	event.position = _town(map, "libia")
+	map.get_viewport().push_input(event, true)
+	assert_eq(map.hovered_id, "eastern_christianity")
+	assert_eq(map._get_tooltip(map.name_rect("islam").get_center()), "Islam")
+
+func test_the_keyboard_reaches_every_religion() -> void:
+	var map := await _view()
+	watch_signals(map)
+	map.grab_focus()
+	var reached := {}
+	for i in map.area_ids().size():
+		map.get_viewport().gui_get_focus_owner().find_next_valid_focus().grab_focus()
+		for down: bool in [true, false]:
+			var event := InputEventKey.new()
+			event.keycode = KEY_ENTER
+			event.pressed = down
+			map.get_viewport().push_input(event, true)
+		reached[map.selected_id] = true
+		assert_eq(map.hovered_id, map.selected_id, "fokus podświetla ziemie")
+	assert_eq(reached.size(), 7)
+	assert_signal_emit_count(map, "religion_selected", 7)
+
+# ---------- widok ----------
+
+func test_it_starts_with_all_names_visible_and_apart() -> void:
+	for extent: Vector2 in [EXTENT, Vector2(1552, 782)]:
+		var map := await _view(extent)
+		assert_almost_eq(map.zoom, map.min_zoom(), 0.001)
+		var taken: Array[Rect2] = []
+		for id: String in map.area_ids():
+			var rect := map.name_rect(id)
+			assert_true(Rect2(Vector2.ZERO, extent).encloses(rect), id)
+			assert_false(taken.any(func(other: Rect2) -> bool: return other.intersects(rect)), id)
+			assert_eq(map._owners.get(MapGeometry.shared().province_at(ReligionMap.NAME_AT[id])), id, "nazwa stoi na swojej ziemi")
+			taken.append(rect)
+	assert_eq(ReligionMap.NAME_AT.size(), 7)
+
+func test_a_focused_name_is_brought_into_view() -> void:
+	var map := await _view()
+	map.zoom_at(Vector2.ZERO, 4.0)
+	assert_false(Rect2(Vector2.ZERO, map.size).intersects(map.name_rect("islam")))
+	map._names["islam"].grab_focus()
+	assert_true(Rect2(Vector2.ZERO, map.size).encloses(map.name_rect("islam")))
+
+func test_resizing_keeps_the_whole_map_or_the_chosen_zoom() -> void:
+	var map := await _view()
+	for extent: Vector2 in [Vector2(1232, 842), Vector2(1672, 602), EXTENT]:
+		map.size = extent
+		assert_almost_eq(map.zoom, map.min_zoom(), 0.001, str(extent))
+	map.zoom_at(map.size * 0.5, 3.0)
+	var zoom := map.zoom
+	map.size = Vector2(1232, 700)
+	assert_almost_eq(map.zoom, zoom, 0.001, "własne przybliżenie zostaje")
+
+func test_names_keep_their_size_on_screen() -> void:
+	var map := await _view()
+	var before := map.name_rect("islam").size
+	map.zoom_at(map.to_view(ReligionMap.NAME_AT["islam"]), 4.0)
+	assert_eq(map.name_rect("islam").size, before)
+	var button: Button = map._names["islam"]
+	assert_almost_eq(button.scale.x * map.zoom, 1.0, 0.001)
+	assert_almost_eq(button.get_global_rect().position, map.name_rect("islam").position, Vector2.ONE * 0.5)
+
+func test_people_are_seen_from_afar_and_more_of_them_up_close() -> void:
+	var map := await _view()
+	var people: MapPeopleLayer = map.get_node("%People")
+	var far := people.scenes
+	var provinces := {}
+	for scene in far:
+		assert_true(scene.is_peaceful() and people.is_shown(scene))
+		assert_false(provinces.has(scene.province_id), scene.province_id)
+		provinces[scene.province_id] = true
+		for id: String in map.area_ids():
+			assert_false(map.name_rect(id).has_point(map.to_view(scene.at)), "%s pod nazwą" % scene.description)
+	assert_gt(far.size(), 15)
+	map.zoom_at(map.size * 0.5, 4.0)
+	assert_gt(people.scenes.size(), far.size() * 2)
+	map.show_whole_map()
+	assert_eq(people.scenes, far)
+
+func test_the_chosen_land_is_visible_beside_the_card() -> void:
+	var map := await _view()
+	for ratio: float in [1.0, 1.6]:
+		for id: String in map.area_ids():
+			map.covered_right = 0.0
+			map.show_whole_map()
+			map.zoom_at(Vector2.ZERO, ratio)
+			map.covered_right = 330.0
+			map.reveal(id)
+			var name_ := map.name_rect(id)
+			assert_true(name_.position.x >= 0.0 and name_.end.x <= map.size.x - 330.0, "%s ×%s" % [id, ratio])
+
+func test_the_game_only_button_is_hidden() -> void:
+	var map := await _view()
+	assert_false(map.get_node("%HomeButton").visible)
+	assert_true(map.get_node("%AnimationsButton").visible)
diff --git a/tests/ui/test_religion_map.gd.uid b/tests/ui/test_religion_map.gd.uid
new file mode 100644
index 0000000..0349387
--- /dev/null
+++ b/tests/ui/test_religion_map.gd.uid
@@ -0,0 +1 @@
+uid://dt3lvhobsttic
````

- [ ] **Step 2: Sprawdź, że testy nie przechodzą.** Uruchom PLIK dla `tests/ui/test_religion_map.gd`. Oczekiwane: plik się nie parsuje, bo nie ma `ReligionMap`.

- [ ] **Step 3: Kod.** Nałóż blok:

````diff
diff --git a/scenes/ui/map/ReligionMap.tscn b/scenes/ui/map/ReligionMap.tscn
new file mode 100644
index 0000000..f797aaa
--- /dev/null
+++ b/scenes/ui/map/ReligionMap.tscn
@@ -0,0 +1,10 @@
+[gd_scene load_steps=3 format=3]
+
+[ext_resource type="PackedScene" path="res://scenes/ui/map/MapView.tscn" id="1"]
+[ext_resource type="Script" path="res://scripts/ui/map/ReligionMap.gd" id="2"]
+
+[node name="ReligionMap" instance=ExtResource("1")]
+script = ExtResource("2")
+
+[node name="HomeButton" parent="Controls" index="3"]
+visible = false
diff --git a/scripts/ui/map/MapGeometry.gd b/scripts/ui/map/MapGeometry.gd
index f3364c8..3ff189b 100644
--- a/scripts/ui/map/MapGeometry.gd
+++ b/scripts/ui/map/MapGeometry.gd
@@ -7,6 +7,7 @@ extends RefCounted
 const PATH := "res://data/map_geometry.json"
 const BAND_INSET := 1.6		# pas koloru wzdłuż granicy leży wewnątrz prowincji
 const STRIPE_STEP := 9.0
+const SLIVER := 3.0				# mniejsze wielokąty na styku prowincji to błąd zaokrągleń, nie ziemia
 
 var size := Vector2.ZERO
 var land: Array[PackedVector2Array] = []
@@ -59,12 +60,42 @@ func bounds(province_id: String) -> Rect2:
 func inset(province_id: String, by: float = BAND_INSET) -> Array[PackedVector2Array]:
 	var key := "%s %.2f" % [province_id, by]
 	if not _insets.has(key):
-		var out: Array[PackedVector2Array] = []
-		for polygon in polygons(province_id):
-			out.append_array(Geometry2D.offset_polygon(polygon, -by))
-		_insets[key] = out
+		_insets[key] = shrink(polygons(province_id), by)
 	return _insets[key]
 
+# Pole wielokąta; ujemne dla dziury z merge_polygons.
+static func signed_area(ring: PackedVector2Array) -> float:
+	var sum := 0.0
+	for i in ring.size():
+		sum += ring[i - 1].cross(ring[i])
+	return sum * 0.5
+
+static func shrink(list: Array[PackedVector2Array], by: float) -> Array[PackedVector2Array]:
+	var out: Array[PackedVector2Array] = []
+	for polygon in list:
+		out.append_array(Geometry2D.offset_polygon(polygon, -by))
+	return out
+
+# Łączy stykające się wielokąty w większe, bez granic w środku. Na stykach zostają szczeliny i okruchy;
+# pomija je razem z dziurami, bo żadna religia nie otacza obcej ziemi.
+static func join(list: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
+	var out: Array[PackedVector2Array] = []
+	var waiting := list.duplicate()
+	while not waiting.is_empty():
+		var joined: PackedVector2Array = waiting.pop_back()
+		var i := 0
+		while i < waiting.size():
+			var outer := Geometry2D.merge_polygons(joined, waiting[i]).filter(func(ring: PackedVector2Array) -> bool:
+				return signed_area(ring) > SLIVER)
+			if outer.size() == 1:
+				joined = outer[0]
+				waiting.remove_at(i)
+				i = 0	# większy obszar może dotykać tych, które przedtem leżały osobno
+			else:
+				i += 1
+		out.append(joined)
+	return out
+
 # Ukośne pasy okupacji przycięte do kształtu prowincji.
 func stripes(province_id: String) -> Array[PackedVector2Array]:
 	if not _stripes.has(province_id):
diff --git a/scripts/ui/map/ReligionMap.gd b/scripts/ui/map/ReligionMap.gd
new file mode 100644
index 0000000..3701811
--- /dev/null
+++ b/scripts/ui/map/ReligionMap.gd
@@ -0,0 +1,166 @@
+class_name ReligionMap
+extends MapCanvas
+
+# Mapa wyboru religii (spec 24c): ziemie każdej religii to jeden obszar z jej kolorem i nazwą.
+# Teren, przybliżanie i ludziki są te same co w grze.
+
+signal religion_selected(religion_id: String)
+
+const NAME_FONT_SIZE := 24
+# Środek nazwy na mapie, dobrany tak, żeby z daleka nazwy nie nachodziły na siebie.
+const NAME_AT: Dictionary = {
+	"islam": Vector2(1645, 615),
+	"western_christianity": Vector2(985, 400),
+	"eastern_christianity": Vector2(1390, 505),
+	"zoroastrianism": Vector2(1845, 655),
+	"coptic_christianity": Vector2(1400, 860),
+	"arabian_paganism": Vector2(1660, 880),
+	"slavic_paganism": Vector2(1290, 215),
+}
+
+var _areas: Dictionary = {}		# religia → Array[PackedVector2Array]
+var _insets: Dictionary = {}	# "religia odsunięcie" → Array[PackedVector2Array]
+var _owners: Dictionary = {}	# prowincja → religia
+var _names: Dictionary = {}		# religia → Button
+var _scenes: Array[MapScene] = []
+var _far_scenes: Array[MapScene] = []	# z daleka najwyżej jedna na prowincję, nie pod nazwą
+var _placed: bool = false
+var _whole: bool = true			# widać całą mapę; zmiana okna ma to zachować
+
+func _init() -> void:
+	fill_alpha = 0.42	# bez granic prowincji i miast to kolor mówi, czyja jest ziemia
+
+func refresh() -> void:
+	if state == null or state.province_graph == null or not _areas.is_empty():
+		return	# przed grą nic się nie zmienia, więc mapa powstaje raz
+	for religion: Religion in state.all_religions():
+		var pieces: Array[PackedVector2Array] = []
+		for province: Province in state.province_graph.provinces_with_owner(religion.id):
+			if MapGeometry.shared().has_province(province.id):
+				_owners[province.id] = religion.id
+				pieces.append_array(MapGeometry.shared().polygons(province.id))
+		if not pieces.is_empty():
+			_areas[religion.id] = MapGeometry.join(pieces)
+			_spawn_name(religion)
+	_scenes = MapScenes.build(state)
+	_on_resized()
+
+func set_selected_id(id: String) -> void:
+	selected_id = id
+	_marks.queue_redraw()
+
+# ---------- obszary ----------
+
+func area_ids() -> Array:
+	return _areas.keys()
+
+func polygons(id: String) -> Array[PackedVector2Array]:
+	return _areas[id]
+
+func inset(id: String, by: float = MapGeometry.BAND_INSET) -> Array[PackedVector2Array]:
+	var key := "%s %.2f" % [id, by]
+	if not _insets.has(key):
+		_insets[key] = MapGeometry.shrink(polygons(id), by)
+	return _insets[key]
+
+# Nazwa i ludziki wygrywają z ziemią sąsiada, na którą nachodzą.
+func area_at(point: Vector2) -> String:
+	var named := _name_at(point)
+	if named != "":
+		return named
+	var scene := _people.scene_at(point)
+	if scene != null:
+		return scene.religion_id
+	return _owners.get(MapGeometry.shared().province_at(to_map(point)), "")
+
+func _name_at(point: Vector2) -> String:
+	for id: String in _names:
+		if name_rect(id).has_point(point):
+			return id
+	return ""
+
+# Prostokąt nazwy w pikselach widoku.
+func name_rect(id: String) -> Rect2:
+	var extent: Vector2 = _names[id].size
+	return Rect2(to_view(NAME_AT[id]) - extent * 0.5, extent)
+
+func _area_name(id: String) -> String:
+	return state.get_religion(id).display_name
+
+func _covers_people(point: Vector2) -> bool:
+	return _name_at(point) != ""
+
+func _focus_box(id: String) -> Rect2:
+	var extent: Vector2 = _names[id].size / zoom
+	var box := Rect2(NAME_AT[id] - extent * 0.5, extent)
+	for polygon in polygons(id):
+		for point in polygon:
+			box = box.expand(point)
+	return box
+
+func _select(id: String) -> void:
+	set_selected_id(id)
+	emit_signal("religion_selected", id)
+
+# ---------- widok ----------
+
+func _on_resized() -> void:
+	if _areas.is_empty() or size.x <= 0.0 or size.y <= 0.0:	# przed ułożeniem okna mapa nie ma rozmiaru
+		return
+	if not _placed:
+		_placed = true
+		zoom = min_zoom()
+		_pick_far_scenes()
+		show_whole_map()
+	elif _whole:
+		show_whole_map()
+	else:
+		super()
+
+func _on_view_changed(near: float) -> void:
+	_whole = is_equal_approx(zoom, min_zoom())
+	_people.peace_alpha = 1.0	# tu ludziki widać także z daleka
+	var scenes := _scenes if near > 0.0 else _far_scenes
+	if not is_same(_people.scenes, scenes):
+		_people.set_scenes(scenes)
+	for id: String in _names:
+		var button: Button = _names[id]
+		button.scale = Vector2.ONE / zoom
+		button.position = NAME_AT[id] - button.size * 0.5 / zoom
+
+# Klawiatura podświetla ziemie tak jak mysz, a Tab nie trafia na niewidoczną nazwę.
+func _on_name_focused(id: String) -> void:
+	reveal(id)
+	_set_hovered(id)
+
+# Z daleka nazwy zajmują dużo miejsca, więc zostają tylko scenki, których nie zasłaniają.
+func _pick_far_scenes() -> void:
+	var seen := {}
+	for scene in _scenes:
+		var people := Rect2(to_view(scene.at), Vector2.ZERO).grow(MapPeopleLayer.DRAW_MARGIN * 0.5)
+		if not seen.has(scene.province_id) and not _names.keys().any(func(id: String) -> bool:
+				return name_rect(id).intersects(people)):
+			seen[scene.province_id] = true
+			_far_scenes.append(scene)
+
+# ---------- budowa ----------
+
+func _spawn_name(religion: Religion) -> void:
+	var button := Button.new()
+	button.text = religion.display_name.replace(" ", "\n")
+	button.accessibility_name = religion.display_name
+	button.theme_type_variation = &"OverlayButton"
+	button.mouse_filter = Control.MOUSE_FILTER_IGNORE	# mysz obsługuje mapa, przycisk służy klawiaturze
+	button.add_theme_font_override("font", get_theme_font("font", "Heading"))
+	button.add_theme_font_size_override("font_size", NAME_FONT_SIZE)
+	button.add_theme_constant_override("line_spacing", -10)
+	button.add_theme_constant_override("outline_size", 8)
+	button.add_theme_color_override("font_outline_color", Color(MapTerrainLayer.PAPER, 0.9))
+	for role: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
+		button.add_theme_color_override(role, UIConstants.map_color(religion.id).darkened(0.6))
+	button.pressed.connect(_select.bind(religion.id))
+	button.focus_entered.connect(_on_name_focused.bind(religion.id))
+	button.focus_exited.connect(_set_hovered.bind(""))
+	_nodes_layer.add_child(button)
+	button.size = button.get_combined_minimum_size()
+	_names[religion.id] = button
diff --git a/scripts/ui/map/ReligionMap.gd.uid b/scripts/ui/map/ReligionMap.gd.uid
new file mode 100644
index 0000000..84d7aa9
--- /dev/null
+++ b/scripts/ui/map/ReligionMap.gd.uid
@@ -0,0 +1 @@
+uid://bv8cv14cuq2ke
````

Potem `godot --headless --path . --import` i `git status --short`: pliki `.uid` mają zostać takie jak w bloku.

- [ ] **Step 4: PLIK dla `tests/ui/test_religion_map.gd`, potem TEST.** Oczekiwane: brak linii o błędach, 99 skryptów, 1571 testów, wszystkie przechodzą.

- [ ] **Step 5:** **Commit**

```bash
git add tests/ui/test_religion_map.gd tests/ui/test_religion_map.gd.uid scripts/ui/map/ReligionMap.gd scripts/ui/map/ReligionMap.gd.uid scenes/ui/map/ReligionMap.tscn scripts/ui/map/MapGeometry.gd
git commit -m "feat: mapa religii bez podziału na prowincje (spec 24c)"
```

## Chunk 3: Ekran wyboru

### Task 4: Karta religii i ekran wyboru

Siatkę przycisków zastępuje mapa z kartą wysuwaną z prawej. Rozpoczęcie gry działa jak dotąd (`_start_game`).

**Files:**
- Create: `scripts/ui/ReligionCard.gd`, `scenes/ui/ReligionCard.tscn`
- Modify: `scripts/ui/StartMenu.gd`, `scenes/ui/StartMenu.tscn`, `scripts/ui/UIConstants.gd`
- Test: `tests/ui/test_start_menu.gd`

- [ ] **Step 1: Testy.** Nałóż blok:

````diff
diff --git a/tests/ui/test_start_menu.gd b/tests/ui/test_start_menu.gd
index 682c321..f7beda3 100644
--- a/tests/ui/test_start_menu.gd
+++ b/tests/ui/test_start_menu.gd
@@ -1,19 +1,70 @@
 extends GutTest
 
 const StartMenuScene := preload("res://scenes/ui/StartMenu.tscn")
+const InputGuard := preload("res://tests/ui/input_guard.gd")
+
+# Prawdziwy ekran, tylko bez zmiany sceny na końcu.
+class QuietMenu extends StartMenu:
+	var opened: int = 0
+
+	func _open_game() -> void:
+		opened += 1
+
+func after_each() -> void:
+	GameState.reset()
 
 func _instance_menu() -> StartMenu:
-	var m: StartMenu = StartMenuScene.instantiate()
-	add_child_autofree(m)
+	var viewport := SubViewport.new()
+	viewport.size = Vector2i(1280, 720)
+	add_child_autofree(viewport)
+	var scene: Control = StartMenuScene.instantiate()
+	scene.set_script(QuietMenu)
+	var m: StartMenu = scene
+	viewport.add_child(m)
+	await get_tree().process_frame
 	await get_tree().process_frame
 	return m
 
-func test_grid_populated_with_7_playable_religions():
+func _map(m: StartMenu) -> ReligionMap:
+	return m.get_node("%ReligionMap")
+
+func _card(m: StartMenu) -> ReligionCard:
+	return m.get_node("%Card")
+
+func _text(m: StartMenu, label: String) -> String:
+	return _card(m).get_node("%" + label).text
+
+func _click(m: StartMenu, at: Vector2) -> void:
+	for down: bool in [true, false]:
+		var event := InputEventMouseButton.new()
+		event.position = at
+		event.button_index = MOUSE_BUTTON_LEFT
+		event.pressed = down
+		m.get_viewport().push_input(event, true)
+
+func _click_name(m: StartMenu, id: String) -> void:
+	_click(m, _map(m).global_position + _map(m).name_rect(id).get_center())
+
+func _key(m: StartMenu, code: Key) -> void:
+	for down: bool in [true, false]:
+		var event := InputEventKey.new()
+		event.keycode = code
+		event.pressed = down
+		m.get_viewport().push_input(event, true)
+
+func test_the_map_shows_7_playable_religions_and_no_card() -> void:
 	var m := await _instance_menu()
-	var grid: GridContainer = m.get_node("%ReligionGrid")
-	assert_eq(grid.get_child_count(), 7)
+	assert_eq(_map(m).area_ids().size(), 7)
+	assert_false(_card(m).visible)
+	assert_false(m.get_node("%CloseButton").visible)
 
-func test_with_provinces_drops_landless_religions():
+func test_people_move_from_the_start() -> void:
+	var m := await _instance_menu()
+	var people: MapPeopleLayer = _map(m).get_node("%People")
+	assert_gt(people.scenes.size(), 0)
+	assert_true(people.is_processing())
+
+func test_with_provinces_drops_landless_religions() -> void:
 	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
 	var all := ReligionLoader.load_from_file("res://data/religions_historical.json")
 	var ids: Array = ReligionLoader.with_provinces(all, graph).map(func(r): return r.id)
@@ -21,35 +72,109 @@ func test_with_provinces_drops_landless_religions():
 	assert_false(ids.has("buddhism"))
 	assert_true(ids.has("slavic_paganism"))
 
-func test_start_button_disabled_initially():
+func test_a_click_opens_the_card() -> void:
 	var m := await _instance_menu()
-	assert_true(m.get_node("%StartButton").disabled)
+	watch_signals(m)
+	_click_name(m, "coptic_christianity")
+	assert_signal_emitted_with_parameters(m, "religion_selected", ["coptic_christianity"])
+	assert_true(_card(m).visible)
+	assert_eq(_text(m, "IconLabel"), "☥")
+	assert_eq(_text(m, "NameLabel"), "Koptyjski Kościół")
+	assert_eq(_text(m, "ProvincesLabel"), "Prowincje: 3")
+	assert_eq(_text(m, "ProvinceNamesLabel"), "Egipt, Aleksandria, Abisynia")
+	assert_eq(_text(m, "VictoryNameLabel"), "Cytadela Pustelnicza")
+	assert_eq(_text(m, "VictoryRuleLabel"), "Aleksandria, Egipt, Abisynia; Transcendencja ≥85; komplet frakcji, każda z napięciem <50.\n"
+		+ "Utrzymaj to przez 20 kolejnych tur.\nTury liczą się dopiero po wygranej wojnie albo zdobyciu prowincji.")
+	assert_eq(_map(m).covered_right, 330.0)
 
-func test_card_click_enables_start_button():
+func test_the_chosen_land_moves_out_from_under_the_card() -> void:
 	var m := await _instance_menu()
-	watch_signals(m)
-	var first_card: Button = m.get_node("%ReligionGrid").get_child(0)
-	first_card.emit_signal("pressed")
-	assert_false(m.get_node("%StartButton").disabled)
-	assert_signal_emitted(m, "religion_selected")
+	assert_gt(_map(m).name_rect("zoroastrianism").end.x, _map(m).size.x - 330.0, "bez tego test niczego nie sprawdza")
+	_click_name(m, "zoroastrianism")
+	assert_lte(_map(m).name_rect("zoroastrianism").end.x, _map(m).size.x - 330.0)
 
-func test_selected_info_updates_on_card_click():
+func test_another_religion_replaces_the_card() -> void:
 	var m := await _instance_menu()
-	var first_card: Button = m.get_node("%ReligionGrid").get_child(0)
-	first_card.emit_signal("pressed")
-	var info_text: String = m.get_node("%SelectedInfoLabel").text
-	assert_string_contains(info_text, "Wybrana:")
+	_click_name(m, "coptic_christianity")
+	_click_name(m, "islam")
+	assert_eq(_card(m).religion_id, "islam")
+	assert_eq(_text(m, "VictoryNameLabel"), "Pełen Kalifat")
+	assert_eq(_text(m, "VictoryRuleLabel"), "Mekka, Jerozolima i liczba prowincji co najmniej 5.")
 
-func test_religion_selected_signal_carries_id():
+func test_every_card_fits_in_the_smallest_window() -> void:
 	var m := await _instance_menu()
-	watch_signals(m)
-	var first_card: Button = m.get_node("%ReligionGrid").get_child(0)
-	first_card.emit_signal("pressed")
-	var params = get_signal_parameters(m, "religion_selected", 0)
-	assert_typeof(params[0], TYPE_STRING)
-	assert_true(params[0].length() > 0)
+	for id: String in _map(m).area_ids():
+		_map(m)._select(id)
+		await get_tree().process_frame
+		await get_tree().process_frame
+		assert_lte(_card(m).size.y, _map(m).size.y, id)
+		assert_eq(_card(m).size.x, 330.0, id)
+
+func test_the_card_closes_with_escape_button_and_sea() -> void:
+	var m := await _instance_menu()
+	var ways := {
+		"Esc": func() -> void: _key(m, KEY_ESCAPE),
+		"×": func() -> void: _click(m, m.get_node("%CloseButton").get_global_rect().get_center()),
+		"morze": func() -> void: _click(m, _map(m).global_position + Vector2(20, 200)),
+	}
+	for way: String in ways:
+		_click_name(m, "coptic_christianity")
+		await get_tree().process_frame
+		assert_true(_card(m).visible)
+		ways[way].call()
+		assert_false(_card(m).visible, way)
+		assert_false(m.get_node("%CloseButton").visible, way)
+		assert_eq(_map(m).selected_id, "", way)
+		assert_eq(_map(m).covered_right, 0.0, way)
+		assert_eq(m.get_viewport().gui_get_focus_owner(), _map(m), way)
+
+func test_start_waits_a_moment_after_the_card_opens() -> void:
+	var m := await _instance_menu()
+	_click_name(m, "islam")
+	InputGuard.prolong(_card(m))
+	_card(m).get_node("%StartButton").emit_signal("pressed")
+	assert_eq(m.opened, 0)
+	InputGuard.expire(_card(m))
+	_click_name(m, "coptic_christianity")	# mysz zmienia religię w otwartej karcie bez blokady
+	_card(m).get_node("%StartButton").emit_signal("pressed")
+	assert_eq(m.opened, 1)
+	assert_eq(GameState.player_religion_id, "coptic_christianity")
+
+func test_the_keyboard_alone_starts_a_game() -> void:
+	var m := await _instance_menu()
+	_key(m, KEY_TAB)
+	_key(m, KEY_ENTER)
+	assert_true(_card(m).visible)
+	assert_eq(m.get_viewport().gui_get_focus_owner(), _card(m).get_node("%StartButton"))
+	InputGuard.prolong(_card(m))
+	_key(m, KEY_ENTER)
+	assert_eq(m.opened, 0, "podwójny Enter")
+	InputGuard.expire(_card(m))
+	_key(m, KEY_ENTER)
+	assert_eq(m.opened, 1)
+
+func test_a_double_enter_on_another_name_does_not_start() -> void:
+	var m := await _instance_menu()
+	_click_name(m, "islam")
+	InputGuard.expire(_card(m))
+	_map(m)._names["coptic_christianity"].grab_focus()
+	_key(m, KEY_ENTER)
+	assert_eq(_card(m).religion_id, "coptic_christianity")
+	assert_gt(_card(m)._guard_until_msec, 0)
+
+func test_the_mouse_does_not_move_focus_to_start() -> void:
+	var m := await _instance_menu()
+	_click_name(m, "islam")
+	assert_eq(m.get_viewport().gui_get_focus_owner(), _map(m))
+
+func test_the_preview_leaves_the_game_state_alone() -> void:
+	GameState.reset()
+	var m := await _instance_menu()
+	_click_name(m, "islam")
+	assert_eq(GameState.player_religion_id, "")
+	assert_null(GameState.province_graph)
 
-func test_new_game_starts_with_historical_relations():
+func test_new_game_starts_with_historical_relations() -> void:
 	var m := await _instance_menu()
 	m._start_game("islam")
 	assert_eq(GameState.player_religion_id, "islam")
````

- [ ] **Step 2: Sprawdź, że testy nie przechodzą.** Uruchom PLIK dla `tests/ui/test_start_menu.gd`. Oczekiwane: plik się nie parsuje, bo nie ma `ReligionCard`.

- [ ] **Step 3: Kod.** Nałóż blok:

````diff
diff --git a/scenes/ui/ReligionCard.tscn b/scenes/ui/ReligionCard.tscn
new file mode 100644
index 0000000..5f85521
--- /dev/null
+++ b/scenes/ui/ReligionCard.tscn
@@ -0,0 +1,56 @@
+[gd_scene load_steps=2 format=3]
+
+[ext_resource type="Script" path="res://scripts/ui/ReligionCard.gd" id="1"]
+
+[node name="ReligionCard" type="PanelContainer"]
+visible = false
+custom_minimum_size = Vector2(330, 0)
+theme_type_variation = &"MapPanel"
+script = ExtResource("1")
+
+[node name="VBox" type="VBoxContainer" parent="."]
+
+[node name="IconLabel" type="Label" parent="VBox"]
+unique_name_in_owner = true
+theme_override_font_sizes/font_size = 64
+horizontal_alignment = 1
+
+[node name="NameLabel" type="Label" parent="VBox"]
+unique_name_in_owner = true
+theme_type_variation = &"Heading"
+horizontal_alignment = 1
+autowrap_mode = 2
+
+[node name="Separator1" type="HSeparator" parent="VBox"]
+
+[node name="ProvincesLabel" type="Label" parent="VBox"]
+unique_name_in_owner = true
+
+[node name="ProvinceNamesLabel" type="Label" parent="VBox"]
+unique_name_in_owner = true
+theme_type_variation = &"Caption"
+autowrap_mode = 2
+
+[node name="Separator2" type="HSeparator" parent="VBox"]
+
+[node name="VictoryTitleLabel" type="Label" parent="VBox"]
+theme_type_variation = &"Caption"
+text = "Własne zwycięstwo"
+
+[node name="VictoryNameLabel" type="Label" parent="VBox"]
+unique_name_in_owner = true
+theme_type_variation = &"Heading"
+autowrap_mode = 2
+
+[node name="VictoryRuleLabel" type="Label" parent="VBox"]
+unique_name_in_owner = true
+autowrap_mode = 2
+
+[node name="Spacer" type="Control" parent="VBox"]
+size_flags_vertical = 3
+
+[node name="StartButton" type="Button" parent="VBox"]
+unique_name_in_owner = true
+custom_minimum_size = Vector2(0, 48)
+theme_type_variation = &"PrimaryButton"
+text = "Rozpocznij grę"
diff --git a/scenes/ui/StartMenu.tscn b/scenes/ui/StartMenu.tscn
index 30ac949..6d71096 100644
--- a/scenes/ui/StartMenu.tscn
+++ b/scenes/ui/StartMenu.tscn
@@ -1,8 +1,9 @@
-[gd_scene load_steps=3 format=3]
+[gd_scene load_steps=5 format=3]
 
 [ext_resource type="Script" path="res://scripts/ui/StartMenu.gd" id="1"]
-
-[ext_resource type="Script" path="res://scripts/ui/ManuscriptBackdrop.gd" id="backdrop"]
+[ext_resource type="Script" path="res://scripts/ui/ManuscriptBackdrop.gd" id="2"]
+[ext_resource type="PackedScene" path="res://scenes/ui/map/ReligionMap.tscn" id="3"]
+[ext_resource type="PackedScene" path="res://scenes/ui/ReligionCard.tscn" id="4"]
 
 [node name="StartMenu" type="Control"]
 script = ExtResource("1")
@@ -13,15 +14,16 @@ anchor_bottom = 1.0
 anchor_right = 1.0
 anchor_bottom = 1.0
 mouse_filter = 2
-script = ExtResource("backdrop")
+script = ExtResource("2")
 
 [node name="VBox" type="VBoxContainer" parent="."]
 anchor_right = 1.0
 anchor_bottom = 1.0
-offset_left = 64.0
-offset_top = 32.0
-offset_right = -64.0
-offset_bottom = -32.0
+offset_left = 24.0
+offset_top = 16.0
+offset_right = -24.0
+offset_bottom = -24.0
+theme_override_constants/separation = 4
 
 [node name="TitleLabel" type="Label" parent="VBox"]
 text = "Religion Manager"
@@ -32,22 +34,31 @@ horizontal_alignment = 1
 text = "Wybierz religię, którą poprowadzisz przez VII wiek"
 horizontal_alignment = 1
 
-[node name="ReligionGrid" type="GridContainer" parent="VBox"]
-unique_name_in_owner = true
-columns = 3
-size_flags_stretch_ratio = 1.0
-size_flags_horizontal = 3
+[node name="MapArea" type="Control" parent="VBox"]
 size_flags_vertical = 3
+clip_contents = true
 
-[node name="BottomRow" type="HBoxContainer" parent="VBox"]
+[node name="ReligionMap" parent="VBox/MapArea" instance=ExtResource("3")]
+unique_name_in_owner = true
+layout_mode = 1
 
-[node name="SelectedInfoLabel" type="Label" parent="VBox/BottomRow"]
+[node name="Card" parent="VBox/MapArea" instance=ExtResource("4")]
 unique_name_in_owner = true
-text = "Wybierz religię…"
-size_flags_horizontal = 3
+layout_mode = 1
+anchor_left = 1.0
+anchor_right = 1.0
+anchor_bottom = 1.0
+offset_left = -330.0
 
-[node name="StartButton" type="Button" parent="VBox/BottomRow"]
+[node name="CloseButton" type="Button" parent="VBox/MapArea"]
 unique_name_in_owner = true
-theme_type_variation = &"PrimaryButton"
-text = "Rozpocznij grę →"
-disabled = true
+visible = false
+layout_mode = 1
+anchor_left = 1.0
+anchor_right = 1.0
+offset_left = -376.0
+offset_top = 8.0
+offset_right = -336.0
+offset_bottom = 48.0
+tooltip_text = "Zamknij kartę (Esc)"
+text = "×"
diff --git a/scripts/ui/ReligionCard.gd b/scripts/ui/ReligionCard.gd
new file mode 100644
index 0000000..1a8cce8
--- /dev/null
+++ b/scripts/ui/ReligionCard.gd
@@ -0,0 +1,57 @@
+class_name ReligionCard
+extends PanelContainer
+
+# Karta religii na ekranie wyboru: czym się gra i jak ta religia wygrywa na swój sposób.
+
+signal start_pressed
+
+var religion_id: String = ""
+var _guard_until_msec: int = 0
+
+@onready var _start: Button = %StartButton
+
+func _ready() -> void:
+	_start.pressed.connect(_on_start_pressed)
+
+func show_religion(religion: Religion, state: Node) -> void:
+	religion_id = religion.id
+	%IconLabel.text = religion.icon
+	%IconLabel.add_theme_color_override("font_color", UIConstants.religion_accent_color(religion.id).lightened(0.25))
+	%NameLabel.text = religion.display_name
+	var names: Array[String] = []
+	for province: Province in state.province_graph.provinces_with_owner(religion.id):
+		names.append(province.display_name)
+	%ProvincesLabel.text = "Prowincje: %d" % names.size()
+	%ProvinceNamesLabel.text = ", ".join(names)
+	var reason: String = VictoryManager.UNIQUE_VICTORIES[religion.id]
+	%VictoryNameLabel.text = GameOverDialog.reason_name(reason)
+	%VictoryRuleLabel.text = _rule_text(religion, reason, state)
+	if not visible:	# drugie z szybkich kliknięć w mapę nie może rozpocząć gry
+		_guard_start()
+	visible = true
+
+func clear() -> void:
+	religion_id = ""
+	visible = false
+
+func focus_start() -> void:
+	_guard_start()	# to samo z drugim z szybkich naciśnięć Enter
+	_start.grab_focus()
+
+func _guard_start() -> void:
+	_guard_until_msec = Time.get_ticks_msec() + ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC
+
+func _rule_text(religion: Religion, reason: String, state: Node) -> String:
+	var vm := VictoryManager.new()
+	var rule := vm.victory_rule(reason, state)
+	var lines: Array[String] = [rule.left(1).to_upper() + rule.substr(1) + "."]
+	var turns := vm.victory_turns_required(reason)
+	if turns > 0:
+		lines.append("Utrzymaj to przez %d kolejnych tur." % turns)
+	if vm.needs_homeland_secured(religion):
+		lines.append("Tury liczą się dopiero po wygranej wojnie albo zdobyciu prowincji.")
+	return "\n".join(lines)
+
+func _on_start_pressed() -> void:
+	if Time.get_ticks_msec() >= _guard_until_msec:
+		emit_signal("start_pressed")
diff --git a/scripts/ui/ReligionCard.gd.uid b/scripts/ui/ReligionCard.gd.uid
new file mode 100644
index 0000000..5e9d1fb
--- /dev/null
+++ b/scripts/ui/ReligionCard.gd.uid
@@ -0,0 +1 @@
+uid://0xg1exeroidm
diff --git a/scripts/ui/StartMenu.gd b/scripts/ui/StartMenu.gd
index 35d4d30..5ed6637 100644
--- a/scripts/ui/StartMenu.gd
+++ b/scripts/ui/StartMenu.gd
@@ -1,61 +1,67 @@
 class_name StartMenu
 extends Control
 
+# Ekran wyboru religii: mapa świata bez podziału na prowincje i karta wybranej religii (spec 24c).
+
 signal religion_selected(id: String)
 
-var _selected_id: String = ""
-var _religions: Array[Religion] = []
+const GameStateScript := preload("res://scripts/engine/GameState.gd")
+
+var _preview: Node = null	# stan tylko dla mapy; prawdziwa gra zaczyna się w _start_game
 
-@onready var _grid: GridContainer = %ReligionGrid
-@onready var _info_label: Label = %SelectedInfoLabel
-@onready var _start_btn: Button = %StartButton
+@onready var _map: ReligionMap = %ReligionMap
+@onready var _card: ReligionCard = %Card
+@onready var _close_button: Button = %CloseButton
 
 func _ready() -> void:
-	_religions = _load_playable()
-	_populate_grid()
-	_start_btn.disabled = true
-	_start_btn.pressed.connect(_on_start_pressed)
+	_preview = GameStateScript.new()
+	add_child(_preview)
+	var graph := _load_graph()
+	_preview.initialize("", _load_playable(graph), graph)
+	_map.religion_selected.connect(_on_religion_selected)
+	_map.selection_cleared.connect(close_card)
+	_close_button.pressed.connect(close_card)
+	_card.start_pressed.connect(_on_start_pressed)
+	_map.bind_state(_preview)
+	_map.grab_focus()	# Tab przechodzi stąd po nazwach religii
 
-func _load_playable() -> Array[Religion]:
-	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
+func _load_graph() -> ProvinceGraph:
+	return ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
+
+func _load_playable(graph: ProvinceGraph) -> Array[Religion]:
 	return ReligionLoader.with_provinces(
 		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph)
 
-func _populate_grid() -> void:
-	for r: Religion in _religions:
-		var btn := Button.new()
-		btn.text = "%s\n%s" % [r.icon, r.display_name]
-		btn.custom_minimum_size = UIConstants.CARD_SIZE
-		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
-		btn.toggle_mode = true
-		btn.set_meta("religion_id", r.id)
-		btn.add_theme_color_override("font_color", UIConstants.religion_accent_color(r.id).lightened(0.25))
-		btn.pressed.connect(_on_card_pressed.bind(r.id))
-		_grid.add_child(btn)
-
-func _on_card_pressed(religion_id: String) -> void:
-	_selected_id = religion_id
-	for button: Button in _grid.get_children():
-		button.set_pressed_no_signal(button.get_meta("religion_id") == religion_id)
-	var r := _find_religion(religion_id)
-	if r != null:
-		_info_label.text = "Wybrana: %s" % r.display_name
-	_start_btn.disabled = false
+func _on_religion_selected(religion_id: String) -> void:
+	var by_keyboard := get_viewport().gui_get_focus_owner() is Button
+	_card.show_religion(_preview.get_religion(religion_id), _preview)
+	_close_button.visible = true
+	_map.covered_right = _card.size.x
+	_map.reveal(religion_id)
+	if by_keyboard:
+		_card.focus_start()
 	emit_signal("religion_selected", religion_id)
 
+func close_card() -> void:
+	_card.clear()
+	_close_button.visible = false
+	_map.covered_right = 0.0
+	_map.set_selected_id("")
+	_map.grab_focus()
+
+func _unhandled_key_input(event: InputEvent) -> void:
+	if event.is_action_pressed("ui_cancel") and _card.visible:
+		close_card()
+		get_viewport().set_input_as_handled()
+
 func _on_start_pressed() -> void:
-	if _selected_id == "":
-		return
-	_start_game(_selected_id)
+	_start_game(_card.religion_id)
+	_open_game()
+
+func _open_game() -> void:
 	get_tree().change_scene_to_file("res://scenes/ui/MainShell.tscn")
 
 func _start_game(religion_id: String) -> void:
-	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
-	GameState.initialize(religion_id, _load_playable(), graph)
+	var graph := _load_graph()
+	GameState.initialize(religion_id, _load_playable(graph), graph)
 	RelationLoader.apply_from_file(GameState, "res://data/relations_historical.json")
-
-func _find_religion(id: String) -> Religion:
-	for r: Religion in _religions:
-		if r.id == id:
-			return r
-	return null
diff --git a/scripts/ui/UIConstants.gd b/scripts/ui/UIConstants.gd
index e5df714..281f045 100644
--- a/scripts/ui/UIConstants.gd
+++ b/scripts/ui/UIConstants.gd
@@ -43,7 +43,7 @@ const MAP_COLORS: Dictionary = {
 	"eastern_christianity": Color("7a4a86"),
 	"zoroastrianism": Color("b5522f"),
 	"coptic_christianity": Color("4f7a78"),
-	"arabian_paganism": Color("b3803a"),
+	"arabian_paganism": Color("8f5e1f"),
 	"slavic_paganism": Color("5c8038"),
 }
 
@@ -224,7 +224,6 @@ const COLOR_DANGER: Color = Color("ff9a79")
 const COLOR_RADAR_GRID: Color = Color("534b3d")
 const COLOR_RADAR_AXIS: Color = Color("887653")
 const COLOR_MODAL_DIM: Color = Color(0.03, 0.04, 0.03, 0.8)
-const CARD_SIZE: Vector2 = Vector2(240, 150)
 const THEME: Theme = preload("res://assets/ui/manuscript_theme.tres")
 
 static func tension_style(phase: int) -> StyleBoxFlat:
````

Potem `godot --headless --path . --import` i `git status --short`: pliki `.uid` mają zostać takie jak w bloku.

- [ ] **Step 4: PLIK dla `tests/ui/test_start_menu.gd`, potem TEST.** Oczekiwane: brak linii o błędach, 99 skryptów, 1578 testów, wszystkie przechodzą.

- [ ] **Step 5:** **Commit**

```bash
git add tests/ui/test_start_menu.gd scripts/ui/ReligionCard.gd scripts/ui/ReligionCard.gd.uid scenes/ui/ReligionCard.tscn scripts/ui/StartMenu.gd scenes/ui/StartMenu.tscn scripts/ui/UIConstants.gd
git commit -m "feat: wybór religii na mapie i karta religii (spec 24c)"
```

## Chunk 4: Prawdziwe okno i dokumentacja

### Task 5: Prawdziwe okno i CLAUDE.md

**Files:**
- Modify: `CLAUDE.md`
- Create poza repo: `/tmp/s24c-check.gd`

- [ ] **Step 1: Skrypt sprawdzający.** Zapisz jako `/tmp/s24c-check.gd`:

````gdscript
extends SceneTree
# Spec 24c: prawdziwe okno, prawdziwa mysz i klawiatura, zrzuty i płynność ekranu wyboru religii.
# godot --path . -s /tmp/s24c-check.gd -- KATALOG_ZRZUTOW SZEROKOSC WYSOKOSC

var _dir := ""
var _tag := ""
var _errors := 0
var _menu: Control
var _map: ReligionMap
var _card: Control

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

func _move(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	root.push_input(event, true)

func _click(at: Vector2) -> void:
	_move(at)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
	await _frames(3)

func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)
	await _frames(3)

func _name(id: String) -> Vector2:
	return _map.global_position + _map.name_rect(id).get_center()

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
	var mean := 1e6 * times.size() / sum
	print(_tag, " ", label, ": średnio ", roundi(mean), " kl/s, 95% klatek do ",
		times[int(times.size() * 0.95)] / 1000.0, " ms, najgorsza ", times[-1] / 1000.0, " ms")
	_check(mean >= 60.0, label + " poniżej 60 kl/s")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)

func run(extent: Vector2i) -> void:
	# Błąd skryptu przerywa sprawdzenie bez zamknięcia okna, więc po minucie kończymy z błędem.
	create_timer(60.0).timeout.connect(func() -> void:
		print("BŁĄD ", _tag, ": sprawdzenie nie dobiegło końca")
		quit(1))
	await _frames(2)
	root.size = extent
	await _frames(2)
	var start := Time.get_ticks_msec()
	change_scene_to_file("res://scenes/Main.tscn")
	await _frames(3)
	print(_tag, " wczytanie ", Time.get_ticks_msec() - start, " ms")
	_menu = current_scene.get_node("StartMenu")
	_map = _menu.get_node("%ReligionMap")
	_card = _menu.get_node("%Card")
	await _shot("1-start")
	var people: Node = _map.get_node("%People")
	var time: float = people.time
	await _frames(10)
	_check(people.time > time, "ludziki stoją od startu")

	_move(_town("libia"))
	_check(_map.hovered_id == "eastern_christianity", "najechanie na Libię")
	await _shot("2-najechanie")
	for id: String in _map.area_ids():
		await _click(_name(id))
		_check(_card.visible and _card.religion_id == id, "kliknięcie w nazwę: " + id)
		_check(_card.size.y <= _map.size.y, "karta się nie mieści: " + id)
		await _shot("3-karta-" + id)
		await _key(KEY_ESCAPE)
		_check(not _card.visible, "Esc nie zamyka karty")
		_map.show_whole_map()
		await _frames(2)
	await _click(_town("kijow"))
	_check(_card.religion_id == "slavic_paganism", "kliknięcie w ziemię")
	await _click(_map.global_position + Vector2(20, 200))
	_check(not _card.visible, "kliknięcie w morze nie zamyka karty")

	_map.show_whole_map()
	_map.zoom_at(_map.size * 0.5, 3.0)
	await _shot("4-blisko")
	_map.show_whole_map()
	await _fps("cała mapa, bez ruchu widoku", func(_i: int) -> void: pass)
	await _fps("przybliżanie", func(i: int) -> void: _map.zoom_at(_map.size * 0.5, 1.02 if i < 75 else 1.0 / 1.02))
	_map.zoom_at(_map.size * 0.5, 2.5)
	await _fps("z bliska, przesuwanie", func(i: int) -> void: _map.pan(Vector2(8 if i % 40 < 20 else -8, 0)))
	_map.show_whole_map()
	var ids := _map.area_ids()
	await _fps("ruch myszy nad mapą", func(i: int) -> void: _move(_name(ids[i % ids.size()])))

	# Sama klawiatura: Tab do pierwszej nazwy, Enter otwiera kartę, drugi Enter zaczyna grę.
	_map.grab_focus()
	await _key(KEY_TAB)
	await _shot("5-klawiatura")
	await _key(KEY_ENTER)
	_check(_card.visible, "Enter nie otwiera karty")
	var chosen: String = _card.religion_id
	await _key(KEY_ENTER)
	_check(current_scene.name == "Main", "gra ruszyła mimo blokady")
	await create_timer(0.5).timeout
	await _key(KEY_ENTER)
	await _frames(20)
	var gs := root.get_node("GameState")
	_check(current_scene.name == "MainShell" and gs.player_religion_id == chosen, "gra się nie zaczęła")
	await _shot("6-gra")
	print(_tag, " KONIEC, błędów: ", _errors)
	quit(mini(_errors, 1))
````

- [ ] **Step 2: Oba okna, jedno po drugim** (razem około minuty; naraz zafałszowałyby pomiar płynności). Skrypt sam kończy się po minucie. Nie ruszaj wtedy myszą nad oknem:

```bash
D=$PWD/cmux-assets/spec-24-map-c; godot --path . -s /tmp/s24c-check.gd -- $D 1280 720 > /tmp/s24c-check-1280.log 2>&1; godot --path . -s /tmp/s24c-check.gd -- $D 1600 900 > /tmp/s24c-check-1600.log 2>&1; grep -hE 'BŁĄD|ERROR|kl/s|wczytanie|KONIEC' /tmp/s24c-check-1280.log /tmp/s24c-check-1600.log
```

Oczekiwane: dwa razy `KONIEC, błędów: 0`, brak `SCRIPT ERROR`, każdy pomiar średnio co najmniej 60 kl/s (prototyp: co najmniej 112 na ekranie 120 Hz), 24 zrzuty.

- [ ] **Step 3: Obejrzyj wszystkie zrzuty.** Sprawdź: w środku ziem jednej religii nie ma granic, z daleka nazwy nie nachodzą na siebie ani na ludziki, każdą religię łatwo odróżnić od sąsiadów i od ziem niczyich, wybrana ziemia jest widoczna obok karty, tekst karty się mieści, `6-gra` pokazuje rozpoczętą grę. Uwagi opisz w raporcie.

- [ ] **Step 4: Dokumentacja.** Nałóż blok:

````diff
diff --git a/CLAUDE.md b/CLAUDE.md
index a420bb2..975a45d 100644
--- a/CLAUDE.md
+++ b/CLAUDE.md
@@ -13,7 +13,7 @@ User-facing text, comments, commit messages, and specs are in **Polish**. Code i
 Test runner (GUT — Godot Unit Testing addon at `addons/gut/`):
 
 ```bash
-# Full suite (currently 1553 tests)
+# Full suite (currently 1578 tests)
 godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
 
 # Single test file (use res:// absolute path — relative names may not be picked up)
@@ -49,7 +49,7 @@ The engine layer is split into **data classes** (resources/data containers — `
 - **Refresh model:** every component has `bind_state(state)` and `refresh()`. After engine mutations, the chain `state_changed` signal → `MainShell.refresh()` → tab refresh causes a full rerender (no dirty-tracking). MapTab's `ProvinceDetailPanel` additionally refreshes itself on `war_declared` / `missionaries_sent` for immediate feedback.
 - **Identifier language:** all code identifiers (class names, file names, variables, signal names, religion/trait/faction/doctrine IDs) are English. Polish appears only in user-facing strings (`Label.text`, `display_name` in JSON), comments, commit messages, and `docs/` specs/plans.
 - **End-of-game flow:** `MainShell` instancjonuje `GameOverDialog` (scripts/ui/dialogs/) gdy `state.game_outcome != null` (gra wygrana) lub gracz dostał `defeated_at_turn != -1` (Plan 12). Przycisk End Turn dezaktywuje się przy game_outcome oraz gdy otwarte jest okienko decyzji wojennej (`WarDecisionDialog`). Plan 13 (`docs/superpowers/specs/13-victory-extensions-design.md`) rozszerza Plan 12 o D3 schizma totalna (3 frakcje w fazie 3 przez 2 tury) i 3 unikalne warunki wygranej: Reformacja Apostolska (Chrześcijaństwo Zachodnie), Dharmiczna Trwałość (Hinduizm), Środkowa Droga Globalna (Buddyzm). Plan 14 (`docs/superpowers/specs/14-coptic-citadel-design.md`) dodaje unikalny warunek "Cytadela Pustelnicza" dla Koptyjskiego Kościoła + 4 nowe prowincje (aleksandria, abisynia, libia, karthago). Plan 15 (`docs/superpowers/specs/15-ghost-edges-cleanup-design.md`) zamyka 3 pozostałe ghost edges przez dodanie prowincji jemen, italia_polnocna, tracja. Plan 16 (`docs/superpowers/specs/16-arabian-submission-design.md`) dodaje unikalny warunek "Przyjęcie Islamu" dla Religii Arabskich (doktrynalna mimikra profilu islamskiego: A≥65, B≥60, C≤35, D≥70 + mekka + 3 frakcje, przez 15 tur). Plan 17 (`docs/superpowers/specs/17-slavic-sacred-groves-design.md`) dodaje 7 prowincji Slavic heartland (arkona, gnieszno, morawy, panonia, gardariki, nowogrod, kijow) i unikalny warunek "Ziemia Świętych Gajów" dla Religii Słowiańskich (kontrola wszystkich 7 + A≤30, B≤30 przez 20 tur) — mapa ma teraz 26 prowincji. Plan 18 (`docs/superpowers/specs/18-npc-doctrine-ai-design.md`) — pierwsza implementacja AI: NPC religie dispatchują scholarów i auto-resolve ideas via faction-weighted heuristic. Nowa klasa `AIManager` (stateless, RefCounted, RNG injection dla testów). `TurnManager` ma `set_ai_override` setter dla test isolation. Plan 19 (`docs/superpowers/specs/19-war-ai-attack-design.md`) — pierwsza war AI: NPC atakujący wykonują `attack_province` per turn (cel musi graniczyć z atakującym — sąsiedztwo jest wymagane od spec 23; od etapu 7a uderza też obrońca, a odbicie własnej prowincji nie wymaga granicy). Brak NPC declarations/peace (Plan 20+). Plan 20 (`docs/superpowers/specs/20-war-ai-declare-peace-design.md`) — NPC proaktywnie deklarują wojny (tension >= 70 + pełne guards, od etapu 7b także szansa co najmniej `AI_WAR_MIN_WIN_CHANCE` w najlepszym ataku) i oferują pokój kontekstowo (attacker: contested OR weariness > 70; defender: weariness > 60; od etapu 7a okupant, także obrońca, żąda aneksji od razu i proponuje pierwszy). NPC rozstrzyga swoje klęski od spec 23 (`TurnManager._npc_resolve_defeats`); smart CB + forced_council — Plan 21+. Plan 21 (`docs/superpowers/specs/21-trust-bootstrap-design.md`) — bootstrap `theological_trust` przez asymetryczny drift do per-pair `affinity` (3-tier: same=35, related=20, cross=5, Iranian-bridge model). Religia ma nowe pole `religious_family` (4 rodziny: abrahamic, iranian, dharmic, pagan). Drift +0.5/turn aplikowany w `_process_diplomacy`. Bootstrap odblokowuje misjonarzy (>30) organicznie po ~70 turach dla same-family; suzerainty i sobór wymagają zaufania >40, a od etapu 6b (spec 23) NPC inicjują je same. Plan 22 (`docs/superpowers/specs/22-economic-cooperation-bootstrap-design.md`) — bootstrap `economic_cooperation` przez asymetryczny drift do per-pair geographic affinity (3-tier z liczby par sąsiadujących prowincji: strong border 3+ → 30, limited 1-2 → 15, no contact → 5). Drift +0.5/turn aplikowany w `_process_diplomacy` **wewnątrz war guard** (różnica od Plan 21 trust drift, który pozostaje poza war guard — handel rozpada się podczas wojny, dogmat nie). Bootstrap aktywuje econ-path do alliance threshold (60) jako realny budżet (po suzerainty: 30+20=50), a od etapu 6b (spec 23) sojusz mogą zawrzeć także same NPC.
-- **Map rendering** (`scripts/ui/map/`, spec 24): `MapView` (Control) ma warstwy od dołu: `ground` → `fill` → `hover` → `water` → `marks` → `alert` → `coast` → symbole terenu z `MapSymbols` (MultiMesh, zestaw `far` i `near`) → papier → ludziki `MapPeopleLayer` → miasta `ProvinceNode`; `ground`, `water` i `coast` to `MapTerrainLayer`, a `fill`, `hover`, `marks` i `alert` to `MapProvinceLayer`. Zmiana najechania odświeża tylko `%Hover`, bo pełne rysowanie `fill` kosztuje ok. 11 ms. Mapa tylko odczytuje stan: `refresh()` zmienia kolory i oznaczenia, nigdy widoku (`zoom`, `_offset`). Kształty daje `MapGeometry.shared()` z `data/map_geometry.json`; tego pliku nie edytuj ręcznie, robi go `tools/map/generate_map_geometry.gd` z danych Natural Earth (polecenie w nagłówku skryptu). **Prowincje stykają się na mapie wtedy i tylko wtedy, gdy sąsiadują w `provinces_historical.json`;** wyjątkiem są dwa szlaki morskie. Pilnuje tego `test_map_geometry.gd`, więc zmiana sąsiedztwa albo nowa prowincja wymaga punktów w `SEEDS` generatora i nowego pliku. `position` w JSON-ie nie służy już mapie. Mysz obsługuje `MapView` (przycisk miasta `ClickArea` ją przepuszcza i służy klawiaturze). Kolory ziem bierz z `UIConstants.map_color`, nie z `religion_color`. Panel prowincji leży nad mapą w `MapTab`; zamyka go `close_panel()`, a po otwarciu jego przyciski czekają `LAYOUT_SHIFT_GUARD_MSEC` (test, który klika od razu, woła `InputGuard.expire`). Ludziki (spec 24b): `MapScenes.build(state)` zamienia stan gry na listę `MapScene` (same dane, bez losowania, więc odświeżenie nikogo nie przestawia), miejsca wylicza raz `MapSpots`, a `MapPeopleLayer` rysuje je siatkami z `MapFigures`. Pozycja zależy tylko od scenki i `time`. Nowy rodzaj scenki wymaga `_draw_<rodzaj>` i wpisu w `HIT`, a pokojowy także w `MapScene.PEACE_KINDS` i `MapScenes.PEACE_BY_TERRAIN`/`PEACE_TEXTS`. Ruch działa tylko na widocznej mapie i przy włączonym `MapPeopleLayer.animated` (statyczne; test, który je zmienia, przywraca `true`). Warstwa ma ustawiony `canvas_item_set_custom_rect`; bez niego silnik z bliska nie rysuje niczego. `MapSpots` pamięta miejsca i suche punkty granic z oceną, ilu walczących stanie na swojej ziemi (`footing`; ta sama ocena wybiera strony bitwy), `land()` zwraca zapamiętaną tablicę, więc jej nie zmieniaj; `peace_alpha` przerysowuje warstwę także bez zmiany wartości, bo od tego zależy przesuwanie mapy przy wyłączonych animacjach. **Note:** `ProvinceNode` extends `Control` (not Node2D) so it nests cleanly inside MapView's Control hierarchy — putting Controls inside Node2D breaks input routing.
+- **Map rendering** (`scripts/ui/map/`, spec 24): `MapCanvas` to wspólna podstawa map: widok, mysz, klawisze i warstwy podzielone na obszary (`area_ids`, `polygons`, `owner_of`). Dziedziczą z niej `MapView` (gra, obszar = prowincja) i `ReligionMap` (wybór religii, obszar = połączone ziemie religii z `MapGeometry.join`); scena `ReligionMap.tscn` dziedziczy po `MapView.tscn`. Warstwy od dołu: `ground` → `fill` → `hover` → `water` → `marks` → `alert` → `coast` → symbole terenu z `MapSymbols` (MultiMesh, zestaw `far` i `near`) → papier → ludziki `MapPeopleLayer` → miasta `ProvinceNode` (w `ReligionMap` nazwy religii); `ground`, `water` i `coast` to `MapTerrainLayer`, a `fill`, `hover`, `marks` i `alert` to `MapProvinceLayer`. Zmiana najechania odświeża tylko `%Hover`, bo pełne rysowanie `fill` kosztuje ok. 11 ms. Mapa tylko odczytuje stan: `refresh()` zmienia kolory i oznaczenia, nigdy widoku (`zoom`, `_offset`). Kształty daje `MapGeometry.shared()` z `data/map_geometry.json`; tego pliku nie edytuj ręcznie, robi go `tools/map/generate_map_geometry.gd` z danych Natural Earth (polecenie w nagłówku skryptu). **Prowincje stykają się na mapie wtedy i tylko wtedy, gdy sąsiadują w `provinces_historical.json`;** wyjątkiem są dwa szlaki morskie. Pilnuje tego `test_map_geometry.gd`, więc zmiana sąsiedztwa albo nowa prowincja wymaga punktów w `SEEDS` generatora i nowego pliku. `position` w JSON-ie nie służy już mapie. Mysz obsługuje `MapCanvas` (przycisk miasta albo nazwy ją przepuszcza i służy klawiaturze). Kolory ziem bierz z `UIConstants.map_color`, nie z `religion_color`. Panel prowincji leży nad mapą w `MapTab`; zamyka go `close_panel()`, a po otwarciu jego przyciski czekają `LAYOUT_SHIFT_GUARD_MSEC` (test, który klika od razu, woła `InputGuard.expire`). Ludziki (spec 24b): `MapScenes.build(state)` zamienia stan gry na listę `MapScene` (same dane, bez losowania, więc odświeżenie nikogo nie przestawia), miejsca wylicza raz `MapSpots`, a `MapPeopleLayer` rysuje je siatkami z `MapFigures`. Pozycja zależy tylko od scenki i `time`. Nowy rodzaj scenki wymaga `_draw_<rodzaj>` i wpisu w `HIT`, a pokojowy także w `MapScene.PEACE_KINDS` i `MapScenes.PEACE_BY_TERRAIN`/`PEACE_TEXTS`. Ruch działa tylko na widocznej mapie i przy włączonym `MapPeopleLayer.animated` (statyczne; test, który je zmienia, przywraca `true`). Warstwa ma ustawiony `canvas_item_set_custom_rect`; bez niego silnik z bliska nie rysuje niczego. `MapSpots` pamięta miejsca i suche punkty granic z oceną, ilu walczących stanie na swojej ziemi (`footing`; ta sama ocena wybiera strony bitwy), `land()` zwraca zapamiętaną tablicę, więc jej nie zmieniaj; `peace_alpha` przerysowuje warstwę także bez zmiany wartości, bo od tego zależy przesuwanie mapy przy wyłączonych animacjach. Ekran wyboru religii (spec 24c): `StartMenu` pokazuje `ReligionMap` na własnym, tymczasowym stanie (`_preview`) i kartę `ReligionCard`; autoload `GameState` wypełnia dopiero `_start_game`. Nowa religia w grze wymaga koloru w `UIConstants.MAP_COLORS`, miejsca nazwy w `ReligionMap.NAME_AT`, wpisu w `VictoryManager.UNIQUE_VICTORIES`, opisu w `victory_rule` i nazwy w `GameOverDialog.REASON_LABELS`. **Note:** `ProvinceNode` extends `Control` (not Node2D) so it nests cleanly inside MapView's Control hierarchy — putting Controls inside Node2D breaks input routing.
 
 ### Project conventions
 
````

- [ ] **Step 5: TEST.** Oczekiwane: 99 skryptów, 1578 testów, wszystkie przechodzą.

- [ ] **Step 6:** **Commit**

```bash
git add CLAUDE.md
git commit -m "docs: wybór religii na mapie w CLAUDE.md"
```
