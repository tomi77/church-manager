# Etap 2b: sobory, edykty i frakcje — plan wdrożenia

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Gracz może z zakładki Wiara wydać edykt albo zwołać sobór, a każde przesunięcie doktryny złości którąś frakcję.

**Architecture:** Silnik (`DoctrineManager`) dostaje sprawdzenie dostępności, wykonanie i prognozę skutków. Nowy komponent `DoctrineActions` w zakładce Wiara tylko to wywołuje i wyświetla. Frakcje dostają dodatkowe preferencje w danych.

**Tech Stack:** Godot 4.6 (lokalnie 4.8), GDScript 2.0, GUT.

**Spec:** `docs/superpowers/specs/23-playable-core-design.md`, sekcja „Etap 2b”.

## Zasady

- Identyfikatory w kodzie po angielsku (bez polskich słów, także w transliteracji). Teksty UI i komentarze po polsku.
- Wcięcia tabulatorami. Sygnały przez `emit_signal("name", ...)`. Węzły przez `%Name`.
- Po dodaniu każdego nowego pliku `.gd` (także testu), przed commitem, uruchom `godot --headless --path . --import`; pliki `.uid` commituj.
- Krok „FAIL” z nowym plikiem testów wygląda jak sukces: plik się nie parsuje, GUT go pomija i kończy z „All tests passed!”. Oczekiwany jest `SCRIPT ERROR: Parse Error` w logu i niezmieniona liczba skryptów.
- Oczekiwane po zadaniu (skrypty / testy): Task 1: 59 / 882, Task 2: 60 / 889, Task 3: 61 / 894, Task 4: 62 / 896. Mniej oznacza pominięty plik.
- `cmux-assets/` jest nieśledzone: nigdy `git add -A`.
- Komenda testów (poniżej `TEST`):
  `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`
- Stan wyjściowy: 880/880.
- Poza zakresem: edykty i sobory NPC, zmiana reguły napięcia, efekty doktryn progowych, warunek zwycięstwa Koptów (odłożony do etapu 3).

---

## Chunk 1: dane i silnik

### Task 1: każdy kierunek zmiany ma przeciwną frakcję

**Files:**
- Modify: `data/religions_historical.json`
- Test: `tests/engine/test_faction_opposition.gd` (nowy)

- [ ] **Step 1: test**

```gdscript
extends GutTest

# Spec 23 etap 2b: w religiach z prowincjami nie ma darmowego kierunku zmiany doktryny.
func _playable() -> Array[Religion]:
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	return ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph)

func test_every_axis_direction_is_opposed_by_some_faction() -> void:
	for religion: Religion in _playable():
		for axis: String in ["A", "B", "C", "D"]:
			for direction: int in [1, -1]:
				var opposed := false
				for faction: Faction in religion.factions:
					if faction.get_preference_for_axis(axis) == -direction:
						opposed = true
				assert_true(opposed, "%s: nikt nie sprzeciwia się %s%+d" % [religion.id, axis, direction])

func test_no_faction_wants_both_directions_of_an_axis() -> void:
	for religion: Religion in _playable():
		for faction: Faction in religion.factions:
			var seen: Array[String] = []
			for pref: Dictionary in faction.axis_preferences:
				assert_false(seen.has(pref["axis"]), "%s/%s: oś %s dwa razy" % [religion.id, faction.id, pref["axis"]])
				seen.append(pref["axis"])
```

- [ ] **Step 2:** `TEST` — pierwszy test FAIL (23 asercje).
- [ ] **Step 3: dane.** Dopisz preferencje **na końcu** `axis_preferences` (pierwsza preferencja decyduje o skutku `Dialoguj` i nie może się zmienić). Format wpisu: `{"axis": "C", "direction": 1}`.

| Religia | Frakcja (`id`) | Dochodzi |
|---|---|---|
| islam | `ulama` | C +1 |
| islam | `sufis` | B -1 |
| western_christianity | `papiestwo` | C -1 |
| western_christianity | `zakonnicy` | C +1 |
| western_christianity | `reformatorzy` | D -1 |
| eastern_christianity | `patriarchowie` | C -1 |
| eastern_christianity | `hezychazm` | B -1 |
| eastern_christianity | `cesarze_teologowie` | C +1 |
| zoroastrianism | `magi_wielcy` | C -1, D -1 |
| zoroastrianism | `zurwanizm` | B -1 |
| coptic_christianity | `papież_aleksandryjski` | C -1 |
| coptic_christianity | `wierni_egipscy` | C +1, D -1 |
| arabian_paganism | `straznicy_kaaby` | D +1 |
| arabian_paganism | `kaplani_plemienni` | C -1, A +1 |
| arabian_paganism | `kupcy_wedrowcy` | D -1, B +1, A -1 |
| slavic_paganism | `wolchwi` | C -1 |
| slavic_paganism | `plemienna_starszyzna` | A +1 |
| slavic_paganism | `herosi_zemi` | B +1 |

- [ ] **Step 4:** `TEST` — wszystko PASS. Jeśli któryś istniejący test się wywali (zwłaszcza `test_full_game.gd`, bo AI waży idee preferencjami frakcji), **nie osłabiaj go**: zgłoś wynik i zatrzymaj się.
- [ ] **Step 5:** `git add data/religions_historical.json tests/engine/test_faction_opposition.gd*` i commit `feat: każda zmiana doktryny ma przeciwną frakcję (spec 23)`.

### Task 2: dostępność, wykonanie i prognoza akcji doktrynalnych

**Files:**
- Modify: `scripts/engine/DoctrineManager.gd`, `scripts/engine/Religion.gd`, `scripts/engine/TurnManager.gd`
- Test: `tests/engine/test_doctrine_actions.gd` (nowy)

- [ ] **Step 1: test**

```gdscript
extends GutTest

const GameStateScript := preload("res://scripts/engine/GameState.gd")

func _state(player_id: String = "western_christianity") -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	autofree(gs)
	return gs

func test_edict_shifts_by_five_and_charges() -> void:
	var gs := _state()
	var r: Religion = gs.get_player_religion()
	var before := r.get_axis("B")
	var prestige := r.prestige
	assert_true(DoctrineManager.new().perform(gs, r, DoctrineManager.ACTION_EDICT, "B", -1))
	assert_eq(r.get_axis("B"), before - 5.0)
	assert_eq(r.prestige, prestige - DoctrineManager.EDICT_PRESTIGE_COST)

func test_council_shifts_by_ten_and_tenses_every_faction() -> void:
	var gs := _state()
	var r: Religion = gs.get_player_religion()
	var before := r.get_axis("B")
	assert_true(DoctrineManager.new().perform(gs, r, DoctrineManager.ACTION_COUNCIL, "B", -1))
	assert_eq(r.get_axis("B"), before - 10.0)
	for f: Faction in r.factions:
		assert_eq(f.tension, 28.0, f.id)

func test_call_sobor_clamps_delta() -> void:
	var gs := _state()
	var r: Religion = gs.get_player_religion()
	var before := r.get_axis("B")
	DoctrineManager.new().call_sobor(r, "B", -40.0)
	assert_eq(r.get_axis("B"), before - DoctrineManager.COUNCIL_MAX_DELTA)

func test_one_action_per_turn() -> void:
	var gs := _state()
	var r: Religion = gs.get_player_religion()
	var dm := DoctrineManager.new()
	assert_true(dm.perform(gs, r, DoctrineManager.ACTION_EDICT, "B", -1))
	var prestige := r.prestige
	assert_eq(dm.block_reason(gs, r, DoctrineManager.ACTION_COUNCIL, "A", 1), "used")
	assert_false(dm.perform(gs, r, DoctrineManager.ACTION_COUNCIL, "A", 1))
	assert_eq(r.prestige, prestige)
	gs.advance_turn()
	assert_eq(dm.block_reason(gs, r, DoctrineManager.ACTION_COUNCIL, "A", 1), "")

func test_refusals_cost_nothing_and_keep_the_turn_action() -> void:
	var gs := _state()
	var r: Religion = gs.get_player_religion()
	var dm := DoctrineManager.new()
	var prestige := r.prestige
	assert_eq(dm.block_reason(gs, r, DoctrineManager.ACTION_EDICT, "X", 1), "invalid")
	assert_eq(dm.block_reason(gs, r, DoctrineManager.ACTION_EDICT, "A", 0), "invalid")
	assert_eq(dm.block_reason(gs, r, "other", "A", 1), "invalid")
	r.axes["A"] = 100.0
	assert_eq(dm.block_reason(gs, r, DoctrineManager.ACTION_EDICT, "A", 1), "axis_limit")
	assert_false(dm.perform(gs, r, DoctrineManager.ACTION_EDICT, "A", 1))
	assert_eq(r.prestige, prestige)
	r.prestige = DoctrineManager.EDICT_PRESTIGE_COST - 1
	assert_eq(dm.block_reason(gs, r, DoctrineManager.ACTION_EDICT, "B", -1), "prestige")
	r.prestige = 100
	r.defeated_at_turn = 1
	assert_eq(dm.block_reason(gs, r, DoctrineManager.ACTION_EDICT, "B", -1), "game_over")

func test_preview_matches_the_real_outcome() -> void:
	for kind: String in [DoctrineManager.ACTION_EDICT, DoctrineManager.ACTION_COUNCIL]:
		var gs := _state()
		var r: Religion = gs.get_player_religion()
		var dm := DoctrineManager.new()
		var preview := dm.preview(r, kind, "B", -1)
		assert_eq(preview.size(), r.factions.size())
		dm.perform(gs, r, kind, "B", -1)
		for entry: Dictionary in preview:
			var f: Faction = entry["faction"]
			assert_almost_eq(f.tension, float(entry["tension_after"]), 0.001, f.id)
			assert_almost_eq(TurnManager.next_tension(r, f) - f.tension, float(entry["per_turn"]), 0.001, f.id)

func test_preview_does_not_change_state() -> void:
	var gs := _state()
	var r: Religion = gs.get_player_religion()
	var axes := r.axes.duplicate()
	DoctrineManager.new().preview(r, DoctrineManager.ACTION_COUNCIL, "B", -1)
	assert_eq(r.axes, axes)
	assert_eq(r.factions[0].tension, 20.0)
```

- [ ] **Step 2:** `TEST` — FAIL (brak `perform`).
- [ ] **Step 3: implementacja.**

`Religion.gd` — pole obok `last_faction_response_turn` i parametr w `opposed_shift`:

```gdscript
@export var last_doctrine_action_turn: int = 0		 # max jeden edykt albo sobór w turze
```

```gdscript
# at_axes pozwala policzyć przesunięcie dla hipotetycznych osi (prognoza w UI).
func opposed_shift(faction: Faction, at_axes: Dictionary = {}) -> float:
	var current: Dictionary = axes if at_axes.is_empty() else at_axes
	var total := 0.0
	for pref: Dictionary in faction.axis_preferences:
		var axis: String = pref.get("axis", "")
		if not baseline_axes.has(axis):
			continue
		var direction: int = pref.get("direction", 0)
		total += maxf(0.0, (float(baseline_axes[axis]) - float(current.get(axis, 50.0))) * direction)
	return total
```

`TurnManager.gd` — wydziel krok napięcia:

```gdscript
static func next_tension(religion: Religion, faction: Faction) -> float:
	return tension_step(faction.tension, religion.opposed_shift(faction))

static func tension_step(tension: float, shift: float) -> float:
	if shift > 0.0:
		return clampf(tension + minf(TENSION_MAX_GROWTH, shift * TENSION_PER_OPPOSED_POINT), 0.0, 100.0)
	return move_toward(tension, TENSION_REST, TENSION_DECAY)
```

(Komentarz nad `next_tension` zostaje.)

`DoctrineManager.gd` — stałe:

```gdscript
const COUNCIL_MAX_DELTA := 10.0
const ACTION_EDICT := "edict"
const ACTION_COUNCIL := "council"
```

w `call_sobor` zamień `religion.shift_axis(axis, delta)` na
`religion.shift_axis(axis, clampf(delta, -COUNCIL_MAX_DELTA, COUNCIL_MAX_DELTA))`, i dodaj:

```gdscript
func action_cost(kind: String) -> int:
	return SOBOR_PRESTIGE_COST if kind == ACTION_COUNCIL else EDICT_PRESTIGE_COST

func action_delta(kind: String) -> float:
	return COUNCIL_MAX_DELTA if kind == ACTION_COUNCIL else EDICT_MAX_DELTA

# "" = dostępne; inaczej "invalid" | "game_over" | "used" | "axis_limit" | "prestige".
func block_reason(state: Node, religion: Religion, kind: String, axis: String, direction: int) -> String:
	if not [ACTION_EDICT, ACTION_COUNCIL].has(kind) or not religion.axes.has(axis) or absi(direction) != 1:
		return "invalid"
	if state.is_game_over() or religion.defeated_at_turn != -1:
		return "game_over"
	if religion.last_doctrine_action_turn == state.current_turn:
		return "used"
	var value := religion.get_axis(axis)
	if (direction > 0 and value >= 100.0) or (direction < 0 and value <= 0.0):
		return "axis_limit"
	if religion.prestige < action_cost(kind):
		return "prestige"
	return ""

func perform(state: Node, religion: Religion, kind: String, axis: String, direction: int) -> bool:
	if block_reason(state, religion, kind, axis, direction) != "":
		return false
	var delta := action_delta(kind) * direction
	var done := call_sobor(religion, axis, delta) if kind == ACTION_COUNCIL \
			else issue_edict(religion, axis, delta)
	if done:
		religion.last_doctrine_action_turn = state.current_turn
	return done

# Skutek dla frakcji bez zmiany stanu: napięcie zaraz po akcji i zmiana na turę.
func preview(religion: Religion, kind: String, axis: String, direction: int) -> Array[Dictionary]:
	var shifted := religion.axes.duplicate()
	shifted[axis] = clampf(religion.get_axis(axis) + action_delta(kind) * direction, 0.0, 100.0)
	var jolt := FACTION_TENSION_FROM_SOBOR if kind == ACTION_COUNCIL else 0.0
	var result: Array[Dictionary] = []
	for faction: Faction in religion.factions:
		var after := clampf(faction.tension + jolt, 0.0, 100.0)
		var next := TurnManager.tension_step(after, religion.opposed_shift(faction, shifted))
		result.append({"faction": faction, "tension_after": after, "per_turn": next - after})
	return result
```

- [ ] **Step 4:** `TEST` — PASS.
- [ ] **Step 5:** `git add scripts/engine/DoctrineManager.gd scripts/engine/Religion.gd scripts/engine/TurnManager.gd tests/engine/test_doctrine_actions.gd*`, commit `feat: limit i prognoza edyktów i soborów (spec 23)`.

---

## Chunk 2: UI i domknięcie

### Task 3: panel akcji w zakładce Wiara

**Files:**
- Create: `scripts/ui/faith/DoctrineActions.gd`, `scenes/ui/faith/DoctrineActions.tscn`
- Modify: `scripts/ui/faith/FaithTab.gd`, `scenes/ui/faith/FaithTab.tscn`, `scripts/ui/MainShell.gd`
- Test: `tests/ui/test_doctrine_actions.gd` (nowy)

- [ ] **Step 1: test**

```gdscript
extends GutTest

const FaithTabScene := preload("res://scenes/ui/faith/FaithTab.tscn")
const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")

func _state() -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("western_christianity", ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	add_child_autofree(gs)
	return gs

func _tab(state: Node) -> FaithTab:
	# FaithTab ma pełne kotwice, więc rozmiar nadaje rodzic.
	var host := Control.new()
	host.size = Vector2(1240, 580)
	add_child_autofree(host)
	var t: FaithTab = FaithTabScene.instantiate()
	host.add_child(t)
	await get_tree().process_frame
	t.bind_state(state)
	await get_tree().process_frame
	return t

func _pick(actions: DoctrineActions, button: String) -> void:
	(actions.get_node("%" + button) as Button).pressed.emit()

func test_nothing_selected_disables_actions() -> void:
	var t := await _tab(_state())
	var actions: DoctrineActions = t.get_node("%DoctrineActions")
	assert_true(actions.get_node("%EdictButton").disabled)
	assert_true(actions.get_node("%CouncilButton").disabled)

func test_selection_shows_direction_names_and_preview() -> void:
	var t := await _tab(_state())
	var actions: DoctrineActions = t.get_node("%DoctrineActions")
	_pick(actions, "BButton")
	_pick(actions, "DownButton")
	assert_eq(actions.get_node("%DownButton").text, "Równouprawnienie")
	var preview: String = actions.get_node("%PreviewLabel").text
	assert_string_contains(preview, "Papiestwo")
	assert_string_contains(preview, "20→28")
	assert_false(actions.get_node("%CouncilButton").disabled)

func test_council_button_changes_axis_and_blocks_the_turn() -> void:
	var state := _state()
	var t := await _tab(state)
	var actions: DoctrineActions = t.get_node("%DoctrineActions")
	watch_signals(t)
	var before: float = state.get_player_religion().get_axis("B")
	_pick(actions, "BButton")
	_pick(actions, "DownButton")
	_pick(actions, "CouncilButton")
	assert_eq(state.get_player_religion().get_axis("B"), before - 10.0)
	assert_signal_emitted(t, "state_changed")
	assert_true(actions.get_node("%EdictButton").disabled)
	assert_eq(actions.get_node("%EdictButton").tooltip_text, "W tej turze doktryna była już zmieniana.")
	assert_eq(t.get_node("%AxisRadar").get_node("%ValueLabelB").text, "B: %d" % int(before - 10.0))

func test_shell_refreshes_header_after_action() -> void:
	var state := _state()
	var shell: MainShell = MainShellScene.instantiate()
	shell.state = state
	add_child_autofree(shell)
	await get_tree().process_frame
	shell.bind_state(state)
	var header: Header = shell.get_node("%Header")
	var before: String = header.get_node("%PrestigeLabel").text
	var actions: DoctrineActions = shell.get_node("%FaithTab").get_node("%DoctrineActions")
	_pick(actions, "BButton")
	_pick(actions, "DownButton")
	_pick(actions, "EdictButton")
	assert_ne(header.get_node("%PrestigeLabel").text, before)

func test_requirement_text_clears_the_scrollbar() -> void:
	var t := await _tab(_state())
	var scroll: ScrollContainer = t.get_node("%Scroll")
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	assert_true(bar.visible, "test wymaga widocznego paska")
	var list: Control = t.get_node("%DoctrineList")
	assert_lt(list.get_global_rect().end.x, bar.get_global_rect().position.x - 8.0)
```

- [ ] **Step 2:** `godot --headless --path . --import`, potem `TEST` — FAIL.
- [ ] **Step 3: implementacja.**

`scripts/ui/faith/DoctrineActions.gd`:

```gdscript
class_name DoctrineActions
extends VBoxContainer

signal doctrine_changed

const BLOCK_TEXTS: Dictionary = {
	"invalid": "Wybierz oś i kierunek.",
	"game_over": "Gra jest rozstrzygnięta.",
	"used": "W tej turze doktryna była już zmieniana.",
	"axis_limit": "Oś jest już na skraju.",
	"prestige": "Za mało prestiżu.",
}
const AXES: Array[String] = ["A", "B", "C", "D"]

var state: Node = null
var _axis: String = ""
var _direction: int = 0

@onready var _up_btn: Button = %UpButton
@onready var _down_btn: Button = %DownButton
@onready var _edict_btn: Button = %EdictButton
@onready var _council_btn: Button = %CouncilButton
@onready var _preview_label: Label = %PreviewLabel

func _ready() -> void:
	for axis: String in AXES:
		var btn: Button = get_node("%%%sButton" % axis)
		btn.text = "%s / %s" % [UIConstants.AXIS_POLE_NAMES[axis][1], UIConstants.AXIS_POLE_NAMES[axis][-1]]
		btn.pressed.connect(_on_axis_pressed.bind(axis))
	_up_btn.pressed.connect(_on_direction_pressed.bind(1))
	_down_btn.pressed.connect(_on_direction_pressed.bind(-1))
	_edict_btn.pressed.connect(_on_action_pressed.bind(DoctrineManager.ACTION_EDICT))
	_council_btn.pressed.connect(_on_action_pressed.bind(DoctrineManager.ACTION_COUNCIL))
	refresh()

func bind_state(s: Node) -> void:
	state = s
	if is_inside_tree():
		refresh()

func refresh() -> void:
	for axis: String in AXES:
		(get_node("%%%sButton" % axis) as Button).set_pressed_no_signal(axis == _axis)
	_up_btn.set_pressed_no_signal(_direction == 1)
	_down_btn.set_pressed_no_signal(_direction == -1)
	_up_btn.disabled = _axis == ""
	_down_btn.disabled = _axis == ""
	_up_btn.text = "—" if _axis == "" else UIConstants.AXIS_POLE_NAMES[_axis][1]
	_down_btn.text = "—" if _axis == "" else UIConstants.AXIS_POLE_NAMES[_axis][-1]
	if state == null or state.get_player_religion() == null:
		return
	var religion: Religion = state.get_player_religion()
	var dm := DoctrineManager.new()
	_refresh_action(dm, religion, _edict_btn, DoctrineManager.ACTION_EDICT, "Edykt")
	_refresh_action(dm, religion, _council_btn, DoctrineManager.ACTION_COUNCIL, "Sobór")
	_preview_label.text = _preview_text(dm, religion)

func _refresh_action(dm: DoctrineManager, religion: Religion, btn: Button, kind: String, label: String) -> void:
	btn.text = "%s ±%d (%d⚑)" % [label, int(dm.action_delta(kind)), dm.action_cost(kind)]
	var reason := dm.block_reason(state, religion, kind, _axis, _direction)
	btn.disabled = reason != ""
	btn.tooltip_text = BLOCK_TEXTS.get(reason, "")

func _preview_text(dm: DoctrineManager, religion: Religion) -> String:
	if _axis == "" or _direction == 0:
		return "Wybierz oś i kierunek, aby zobaczyć reakcję frakcji."
	var edict := dm.preview(religion, DoctrineManager.ACTION_EDICT, _axis, _direction)
	var council := dm.preview(religion, DoctrineManager.ACTION_COUNCIL, _axis, _direction)
	var lines: Array[String] = []
	for i in edict.size():
		var faction: Faction = edict[i]["faction"]
		lines.append("%s: edykt %+.1f/turę · sobór %d→%d, potem %+.1f/turę" % [
			faction.display_name, edict[i]["per_turn"],
			roundi(faction.tension), roundi(council[i]["tension_after"]), council[i]["per_turn"]])
	return "\n".join(lines)

func _on_axis_pressed(axis: String) -> void:
	_axis = axis
	refresh()

func _on_direction_pressed(direction: int) -> void:
	_direction = direction
	refresh()

func _on_action_pressed(kind: String) -> void:
	if state == null:
		return
	if DoctrineManager.new().perform(state, state.get_player_religion(), kind, _axis, _direction):
		refresh()
		emit_signal("doctrine_changed")
```

`scenes/ui/faith/DoctrineActions.tscn`:

```
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/ui/faith/DoctrineActions.gd" id="1"]

[node name="DoctrineActions" type="VBoxContainer"]
script = ExtResource("1")

[node name="Axes" type="GridContainer" parent="."]
columns = 2

[node name="AButton" type="Button" parent="Axes"]
unique_name_in_owner = true
size_flags_horizontal = 3
toggle_mode = true

[node name="BButton" type="Button" parent="Axes"]
unique_name_in_owner = true
size_flags_horizontal = 3
toggle_mode = true

[node name="CButton" type="Button" parent="Axes"]
unique_name_in_owner = true
size_flags_horizontal = 3
toggle_mode = true

[node name="DButton" type="Button" parent="Axes"]
unique_name_in_owner = true
size_flags_horizontal = 3
toggle_mode = true

[node name="Directions" type="HBoxContainer" parent="."]

[node name="DirectionLabel" type="Label" parent="Directions"]
text = "W stronę:"

[node name="UpButton" type="Button" parent="Directions"]
unique_name_in_owner = true
size_flags_horizontal = 3
toggle_mode = true

[node name="DownButton" type="Button" parent="Directions"]
unique_name_in_owner = true
size_flags_horizontal = 3
toggle_mode = true

[node name="Actions" type="HBoxContainer" parent="."]

[node name="EdictButton" type="Button" parent="Actions"]
unique_name_in_owner = true
size_flags_horizontal = 3

[node name="CouncilButton" type="Button" parent="Actions"]
unique_name_in_owner = true
size_flags_horizontal = 3

[node name="PreviewLabel" type="Label" parent="."]
unique_name_in_owner = true
autowrap_mode = 3
theme_type_variation = &"Caption"
```

`FaithTab.tscn` — usuń `sub_resource ScrollGutter` i linię `theme_override_styles/panel`; dodaj `MarginContainer` i panel akcji. Końcówka pliku od węzła `Scroll`:

```
[node name="Scroll" type="ScrollContainer" parent="VBox"]
unique_name_in_owner = true
size_flags_horizontal = 3
size_flags_vertical = 3
horizontal_scroll_mode = 0

[node name="Gutter" type="MarginContainer" parent="VBox/Scroll"]
size_flags_horizontal = 3
theme_override_constants/margin_left = 0
theme_override_constants/margin_top = 0
theme_override_constants/margin_right = 16
theme_override_constants/margin_bottom = 0

[node name="Manuscript" type="VBoxContainer" parent="VBox/Scroll/Gutter"]

[node name="DoctrineHeading" type="Label" parent="VBox/Scroll/Gutter/Manuscript"]
text = "Tradycja i doktryny"
theme_type_variation = &"Heading"

[node name="DoctrineActions" parent="VBox/Scroll/Gutter/Manuscript" instance=ExtResource("5")]
unique_name_in_owner = true

[node name="TraitCard" parent="VBox/Scroll/Gutter/Manuscript" instance=ExtResource("3")]
unique_name_in_owner = true
size_flags_horizontal = 3

[node name="DoctrineList" parent="VBox/Scroll/Gutter/Manuscript" instance=ExtResource("4")]
unique_name_in_owner = true
size_flags_horizontal = 3
```

W nagłówku: `load_steps=6` (ScrollGutter znika, dochodzi scena) i
`[ext_resource type="PackedScene" path="res://scenes/ui/faith/DoctrineActions.tscn" id="5"]`.

`FaithTab.gd`: dodaj `signal state_changed`, `@onready var _doctrine_actions: DoctrineActions = %DoctrineActions`, wywołanie `_doctrine_actions.bind_state(...)` w `bind_state` i `_ready`, `_doctrine_actions.refresh()` w `refresh`, a w `_ready`:

```gdscript
	_doctrine_actions.doctrine_changed.connect(_on_doctrine_changed)

func _on_doctrine_changed() -> void:
	refresh()
	emit_signal("state_changed")
```

`MainShell.gd`, w `_ready` obok pozostałych: `_faith_tab.state_changed.connect(_on_world_state_changed)`.

- [ ] **Step 4:** `godot --headless --path . --import`, `TEST` — PASS.
- [ ] **Step 5:** `git add scripts/ui/faith/DoctrineActions.gd* scripts/ui/faith/FaithTab.gd scenes/ui/faith/DoctrineActions.tscn scenes/ui/faith/FaithTab.tscn scripts/ui/MainShell.gd tests/ui/test_doctrine_actions.gd*`, commit `feat(ui): edykty i sobory w zakładce Wiara (spec 23)`.

### Task 4: frakcje osiągalne zwykłą grą, dokumentacja, prawdziwe okno

**Files:**
- Test: `tests/engine/test_doctrine_reachability.gd` (nowy)
- Modify: `CLAUDE.md`

- [ ] **Step 1: test** (bez ręcznego ustawiania napięcia)

```gdscript
extends GutTest

const GameStateScript := preload("res://scripts/engine/GameState.gd")
const PLAYABLE: Array[String] = ["islam", "western_christianity", "eastern_christianity",
	"zoroastrianism", "coptic_christianity", "arabian_paganism", "slavic_paganism"]

class NoScholarAI extends AIManager:
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false

# Sobór przeciw pierwszej preferencji dominującej frakcji.
func _council_against_dominant(player_id: String) -> Array:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	autofree(gs)
	var r: Religion = gs.get_player_religion()
	var faction: Faction = r.dominant_faction()
	var pref: Dictionary = faction.axis_preferences[0]
	assert_true(DoctrineManager.new().perform(gs, r, DoctrineManager.ACTION_COUNCIL,
		pref["axis"], -int(pref["direction"])), player_id)
	return [gs, faction]

func _turns(gs: Node, count: int) -> void:
	seed(1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var tm := TurnManager.new()
	tm.set_ai_override(NoScholarAI.new(rng))
	for i in count:
		tm.process_turn(gs)

func test_one_council_wakes_the_dominant_faction() -> void:
	for player_id: String in PLAYABLE:
		var setup := _council_against_dominant(player_id)
		_turns(setup[0], 10)
		assert_gte(SchismManager.new().get_phase(setup[1]), 1, player_id)

func test_ignored_faction_eventually_splits() -> void:
	for player_id: String in PLAYABLE:
		var setup := _council_against_dominant(player_id)
		var gs: Node = setup[0]
		if gs.province_graph.provinces_with_owner(player_id).size() < 2:
			continue
		_turns(gs, 45)
		assert_gt(gs.all_religions().size(), PLAYABLE.size(), player_id + ": brak schizmy")
```

- [ ] **Step 2:** `TEST` — oczekiwane PASS. Jeśli dla którejś religii FAIL, **nie zmieniaj progów w teście**: zgłoś wartości napięć i zatrzymaj się.
- [ ] **Step 3: prawdziwe okno.** Napisz tymczasowy skrypt `-s` poza repo, który startuje `res://scenes/Main.tscn`, wybiera religię, klika prawdziwymi zdarzeniami myszy (oś → kierunek → Sobór → „Zakończ turę” ×8) i zapisuje zrzuty przy 1280×720 do `cmux-assets/spec-23-stage-2b/`: zakładka Wiara przed wyborem, z prognozą, po soborze; Frakcje po 8 turach. Uruchamiaj w tle (limit 120 s na pierwszym planie). Obejrzyj zrzuty: przyciski i prognoza widoczne bez przewijania, teksty „wymaga…” nie dotykają paska, karta Kupców (religie arabskie, 4 preferencje) się mieści.
- [ ] **Step 4:** w `CLAUDE.md` zaktualizuj liczbę testów na faktyczną z ostatniego przebiegu i dopisz do akapitu „Spec 23”: „Edykt ±5 i sobór ±10 z zakładki Wiara, jedna akcja na turę; każdy kierunek zmiany ma w religii przeciwną frakcję.”
- [ ] **Step 5:** `git add tests/engine/test_doctrine_reachability.gd* CLAUDE.md`, commit `test: frakcje osiągalne zwykłą grą (spec 23)`.
