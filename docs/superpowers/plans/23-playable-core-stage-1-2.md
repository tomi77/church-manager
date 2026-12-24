# Grywalny rdzeń, etapy 1–2 — plan implementacji

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Bierna partia 7 religiami nie kończy się sama, a gracz może reagować na frakcje i schizmy.

**Architecture:** Napięcie frakcji liczone względem osi startowych (`Religion.baseline_axes`). Reakcje i schizmy w `SchismManager` (bezstanowy), wywoływane z `TurnManager` i `FactionsTab`. Słowianie dostają trwałą flagę `Religion.groves_secured`.

**Tech Stack:** Godot (lokalnie 4.8, projekt 4.6), GDScript 2.0, GUT.

**Spec:** `docs/superpowers/specs/23-playable-core-design.md` (etapy 1 i 2).

**Stan wyjściowy (2026-12-24):** gałąź `spec-23-playable-core`, 826/826 testów zielonych. Bierna partia: porażki w turze 19, wygrana Słowian w turze 21.

## Zasady

- Wcięcia tabami. Sygnały przez `emit_signal("name", args)`. Identyfikatory po angielsku, teksty UI i komentarze po polsku.
- Testy tworzą stan przez `GameStateScript.new()` i ładują fixture'y z `data/`.
- Commity kończ linią `Co-Authored-By:` zgodną z konwencją sesji.
- Przed Task 1 zacommituj osobno cztery nieśledzone pliki `*.uid` (`git add scripts/engine/*.uid tests/engine/*.uid tests/ui/*.uid && git commit -m "chore: pliki uid"`), żeby nie wpadły do commitów zadań.

Komendy (dalej `GUT <plik>` i `GUT ALL`):

```bash
godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests/engine -gtest=res://tests/engine/PLIK.gd -gexit
godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

Dla testów UI podmień `tests/engine` na `tests/ui`. Po dodaniu nowego `class_name`: `godot --headless --path . --quit`.

## Pliki

| Plik | Zmiana |
|---|---|
| `scripts/engine/ReligionLoader.gd` | filtr religii z prowincjami |
| `scripts/ui/StartMenu.gd` | świat tylko z 7 religii |
| `scripts/engine/Religion.gd` | `baseline_axes`, `last_faction_response_turn`, `groves_secured`, `icon` bez zmian |
| `scripts/engine/Faction.gd` | `turns_in_phase3` |
| `scripts/engine/GameState.gd` | zapis `baseline_axes` |
| `scripts/engine/TurnManager.gd` | nowe napięcie, reakcje NPC, schizmy |
| `scripts/engine/SchismManager.gd` | `respond`, `process_schisms`, pełna schizma |
| `scripts/engine/VictoryManager.gd` | flaga gajów, `record_war_result` |
| `scripts/engine/WarManager.gd` | zgłoszenie wyniku wojny |
| `scripts/ui/factions/*`, `scripts/ui/MainShell.gd`, `scripts/ui/UIConstants.gd` | przyciski reakcji, kolor schizmy |
| `tests/engine/test_full_game.gd` | nowy test całej partii |

---

## Chunk 1: świat 7 religii i test całej partii

### Task 1: świat tylko z religii mających prowincje

**Files:** Modify `scripts/engine/ReligionLoader.gd`, `scripts/ui/StartMenu.gd`, `tests/ui/test_start_menu.gd`

- [ ] **Step 1: failing test** — w `tests/ui/test_start_menu.gd` zastąp `test_grid_populated_with_12_religions`:

```gdscript
func test_grid_populated_with_7_playable_religions():
	var m := await _instance_menu()
	var grid: GridContainer = m.get_node("%ReligionGrid")
	assert_eq(grid.get_child_count(), 7)

func test_with_provinces_drops_landless_religions():
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	var all := ReligionLoader.load_from_file("res://data/religions_historical.json")
	var ids: Array = ReligionLoader.with_provinces(all, graph).map(func(r): return r.id)
	assert_eq(ids.size(), 7)
	assert_false(ids.has("buddhism"))
	assert_true(ids.has("slavic_paganism"))
```

- [ ] **Step 2:** `GUT tests/ui/test_start_menu.gd` → FAIL (`with_provinces` nie istnieje).
- [ ] **Step 3:** w `ReligionLoader.gd`:

```gdscript
# Spec 23: w grze są tylko religie, które mają na starcie ziemię.
static func with_provinces(religions: Array[Religion], graph: ProvinceGraph) -> Array[Religion]:
	var result: Array[Religion] = []
	for r: Religion in religions:
		if not graph.provinces_with_owner(r.id).is_empty():
			result.append(r)
	return result
```

W `StartMenu.gd`:

```gdscript
func _ready() -> void:
	_religions = _load_playable()
	_populate_grid()
	_start_btn.disabled = true
	_start_btn.pressed.connect(_on_start_pressed)

func _load_playable() -> Array[Religion]:
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	return ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph)

func _on_start_pressed() -> void:
	if _selected_id == "":
		return
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	GameState.initialize(_selected_id, _load_playable(), graph)
	get_tree().change_scene_to_file("res://scenes/ui/MainShell.tscn")
```

- [ ] **Step 4:** `GUT tests/ui/test_start_menu.gd` → PASS; `GUT ALL` → PASS.
- [ ] **Step 5:** `git commit -am "feat: w grze tylko religie z prowincjami (spec 23)"`

### Task 2: test całej partii (czerwony do końca chunku 2)

**Files:** Create `tests/engine/test_full_game.gd`

- [ ] **Step 1:** utwórz plik:

```gdscript
extends GutTest

# Spec 23 etap 1: bierna partia nie może rozstrzygać się sama.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const TURNS := 100
const PLAYABLE: Array[String] = ["islam", "western_christianity", "eastern_christianity",
	"zoroastrianism", "coptic_christianity", "arabian_paganism", "slavic_paganism"]

class NoScholarAI extends AIManager:
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false

func _new_game(player_id: String) -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	var religions := ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph)
	gs.initialize(player_id, religions, graph)
	autofree(gs)
	return gs

func _play(gs: Node, ai: AIManager) -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(ai)
	for i in TURNS:
		tm.process_turn(gs)
		if gs.game_outcome != null:
			return

func _assert_undecided(gs: Node, label: String) -> void:
	var outcome: String = "" if gs.game_outcome == null else "%s/%s@%d" % [
		gs.game_outcome.winner_id, gs.game_outcome.reason, gs.game_outcome.end_turn]
	assert_eq(outcome, "", label + ": partia rozstrzygnęła się sama")
	for r: Religion in gs.all_religions():
		assert_eq(r.defeated_at_turn, -1, "%s: %s przegrała (%s)" % [label, r.id, r.defeated_reason])

func test_passive_world_stays_undecided() -> void:
	for player_id: String in PLAYABLE:
		var gs := _new_game(player_id)
		_play(gs, NoScholarAI.new())
		_assert_undecided(gs, player_id)
		assert_eq(gs.all_religions().size(), PLAYABLE.size(), player_id + ": schizma w biernym świecie")

func test_ai_world_stays_undecided() -> void:
	for seed_value in [1, 2, 3]:
		for player_id: String in PLAYABLE:
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_value
			var gs := _new_game(player_id)
			_play(gs, AIManager.new(rng))
			_assert_undecided(gs, "%s seed=%d" % [player_id, seed_value])
```

- [ ] **Step 2:** `GUT tests/engine/test_full_game.gd` → FAIL: `total_schism@19`, `slavic_sacred_groves@21`. Nie commituj jeszcze — plik wchodzi w Task 6.

---

## Chunk 2: napięcie, schizmy, Słowianie

### Task 3: napięcie względem osi startowych

**Files:** Modify `Religion.gd`, `GameState.gd`, `TurnManager.gd`; Test `tests/engine/test_turn_manager.gd`, `tests/engine/test_diplomacy_manager.gd`

- [ ] **Step 1: failing tests** (dopisz; `_make_state()` już istnieje, gracz = islam):

```gdscript
func test_faction_tension_stable_without_axis_shift() -> void:
	var gs := _make_state()
	var sufis: Faction = gs.get_religion("islam").get_faction("sufis")
	var tm := TurnManager.new()
	tm._update_faction_tensions(gs)
	assert_almost_eq(sufis.tension, 20.0, 0.001)

func test_faction_tension_grows_with_shift_against_preference() -> void:
	var gs := _make_state()
	var islam: Religion = gs.get_religion("islam")
	var sufis: Faction = islam.get_faction("sufis")  # A -1, D +1
	islam.shift_axis("A", 10.0)
	TurnManager.new()._update_faction_tensions(gs)
	assert_almost_eq(sufis.tension, 22.0, 0.001)
	islam.shift_axis("A", 20.0)
	TurnManager.new()._update_faction_tensions(gs)
	assert_almost_eq(sufis.tension, 26.0, 0.001, "limit +4 na turę")

func test_faction_tension_returns_to_20() -> void:
	var gs := _make_state()
	var sufis: Faction = gs.get_religion("islam").get_faction("sufis")
	sufis.tension = 50.0
	TurnManager.new()._update_faction_tensions(gs)
	assert_almost_eq(sufis.tension, 49.0, 0.001)
```

- [ ] **Step 2:** `GUT tests/engine/test_turn_manager.gd` → FAIL.
- [ ] **Step 3:** w `Religion.gd` dodaj:

```gdscript
@export var baseline_axes: Dictionary = {}			 # osie z chwili narodzin; {} = brak przesunięcia
@export var last_faction_response_turn: int = 0		 # max jedna reakcja na frakcję na turę
@export var groves_secured: bool = false			 # Słowianie: gaje obronione (spec 23)

func opposed_shift(faction: Faction) -> float:
	var total := 0.0
	for pref: Dictionary in faction.axis_preferences:
		var axis: String = pref.get("axis", "")
		if not baseline_axes.has(axis):
			continue
		var direction: int = pref.get("direction", 0)
		total += maxf(0.0, (float(baseline_axes[axis]) - get_axis(axis)) * direction)
	return total
```

W `GameState.initialize`, w pętli po religiach ze snapshotem: `r.baseline_axes = r.axes.duplicate()`.

W `TurnManager.gd` usuń `FACTION_TENSION_PER_DIVERGED_AXIS`, `AXIS_DIVERGENCE_THRESHOLD` i `_compute_faction_tension_delta`; dodaj:

```gdscript
const TENSION_PER_OPPOSED_POINT := 0.2
const TENSION_MAX_GROWTH := 4.0
const TENSION_REST := 20.0
const TENSION_DECAY := 1.0

func _update_faction_tensions(state: Node) -> void:
	for religion: Religion in state.all_religions():
		for faction: Faction in religion.factions:
			var shift := religion.opposed_shift(faction)
			if shift > 0.0:
				faction.add_tension(minf(TENSION_MAX_GROWTH, shift * TENSION_PER_OPPOSED_POINT))
			else:
				faction.tension = move_toward(faction.tension, TENSION_REST, TENSION_DECAY)
```

- [ ] **Step 3b:** w `test_diplomacy_manager.gd` (ok. linii 1559, cykl 4 soborów wasalnych) test zeruje `axis_preferences`, więc napięcie dryfowałoby do 20 między soborami. Pętlę czekania na cooldown otocz zachowaniem napięcia:

```gdscript
		var after_council := dom.tension
		for _t in range(DiplomacyManager.VASSAL_COUNCIL_COOLDOWN_TURNS + 1):
			tm.process_turn(gs)
		dom.tension = after_council  # test cyklu wasalstwa, nie dryfu do 20
```

- [ ] **Step 4:** `GUT ALL`. Oczekiwane: czerwony tylko `test_full_game.gd` (Słowianie@21).
- [ ] **Step 5:** `git add scripts tests/engine/test_turn_manager.gd tests/engine/test_diplomacy_manager.gd && git commit -m "feat: napięcie frakcji względem osi startowych (spec 23)"`

### Task 4: schizma z ziemią

**Files:** Modify `Faction.gd`, `SchismManager.gd`, `TurnManager.gd`, `UIConstants.gd`; Test `tests/engine/test_schism_manager.gd`

- [ ] **Step 1: failing tests:**

```gdscript
func test_schism_waits_one_turn_then_splits_provinces() -> void:
	var gs := _make_state()
	var rel: Religion = gs.get_religion("eastern_christianity")  # 8 prowincji
	var faction: Faction = rel.factions[0]  # wpływ 0.45
	faction.tension = 90.0
	var sm := SchismManagerScript.new()
	var count: int = gs.all_religions().size()
	sm.process_schisms(gs)
	assert_eq(gs.all_religions().size(), count, "pierwsza tura to ostrzeżenie")
	sm.process_schisms(gs)
	var new_id: String = rel.id + "_" + faction.id + "_schizma"
	var child: Religion = gs.get_religion(new_id)
	assert_not_null(child)
	assert_eq(gs.province_graph.provinces_with_owner(new_id).size(), 3)
	assert_eq(gs.province_graph.provinces_with_owner(rel.id).size(), 5)
	assert_eq(child.religious_family, rel.religious_family)
	assert_eq(child.baseline_axes, child.axes)
	var total := 0.0
	for f: Faction in rel.factions:
		total += f.influence
	assert_almost_eq(total, 1.0, 0.001)

func test_at_most_one_schism_per_religion_per_turn() -> void:
	var gs := _make_state()
	var rel: Religion = gs.get_religion("eastern_christianity")
	for f: Faction in rel.factions:
		f.tension = 95.0
	var sm := SchismManagerScript.new()
	sm.process_schisms(gs)
	sm.process_schisms(gs)
	assert_eq(rel.factions.size(), 2)

func test_schism_counter_resets_when_tension_drops() -> void:
	var gs := _make_state()
	var faction: Faction = gs.get_religion("eastern_christianity").factions[0]
	var sm := SchismManagerScript.new()
	faction.tension = 90.0
	sm.process_schisms(gs)
	faction.tension = 70.0
	sm.process_schisms(gs)
	assert_eq(faction.turns_in_phase3, 0)

func test_one_province_religion_cannot_split() -> void:
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")  # 1 prowincja
	rel.factions[0].tension = 90.0
	var sm := SchismManagerScript.new()
	sm.process_schisms(gs)
	sm.process_schisms(gs)
	assert_eq(rel.factions.size(), 3)
```

- [ ] **Step 2:** `GUT tests/engine/test_schism_manager.gd` → FAIL.
- [ ] **Step 3:** w `Faction.gd`: `@export var turns_in_phase3: int = 0`.

W `SchismManager.gd` dodaj:

```gdscript
const SCHISM_TURNS_IN_PHASE3 := 2

func process_schisms(state: Node) -> void:
	for religion: Religion in state.all_religions():
		if religion.defeated_at_turn != -1:
			continue
		for faction: Faction in religion.factions.duplicate():
			if get_phase(faction) < 3:
				faction.turns_in_phase3 = 0
				continue
			faction.turns_in_phase3 += 1
			if faction.turns_in_phase3 < SCHISM_TURNS_IN_PHASE3:
				continue
			if religion.factions.size() < 2 \
					or state.province_graph.provinces_with_owner(religion.id).size() < 2:
				continue
			# Najwyżej jedna schizma na religię na turę: skalowanie wpływów
			# mogłoby inaczej wypchnąć kolejną frakcję ponad próg.
			if trigger_schism(faction, religion, state) != null:
				break

func _transfer_provinces(parent: Religion, child: Religion, influence: float, state: Node) -> void:
	var owned: Array = state.province_graph.provinces_with_owner(parent.id)
	if owned.size() < 2:
		return
	owned.sort_custom(func(a: Province, b: Province) -> bool:
		if a.is_holy_site != b.is_holy_site:
			return b.is_holy_site
		return a.id < b.id)
	var count: int = maxi(1, int(floor(owned.size() * influence)))
	for i in mini(count, owned.size() - 1):
		owned[i].owner = child.id
	child.ever_owned_province = true
```

W `trigger_schism`, przed `return new_rel` (po `state.add_religion(new_rel)`):

```gdscript
	new_rel.icon = religion.icon
	new_rel.religious_family = religion.religious_family
	new_rel.baseline_axes = new_rel.axes.duplicate()
	faction.turns_in_phase3 = 0
	_transfer_provinces(religion, new_rel, faction.influence, state)
	var total := 0.0
	for f: Faction in religion.factions:
		total += f.influence
	if total > 0.0:
		for f: Faction in religion.factions:
			f.influence /= total
```

Wpływ frakcji użyty do prowincji to wartość sprzed skalowania. Nowa religia ma jedną frakcję — ustaw po transferze `faction.influence = 1.0`.

W `TurnManager.process_turn` po `_update_faction_tensions(state)` dodaj `_process_schisms(state)`:

```gdscript
func _process_schisms(state: Node) -> void:
	SchismManager.new().process_schisms(state)
```

W `UIConstants.religion_color` (kolor schizmy = kolor macierzy):

```gdscript
static func religion_color(religion_id: String) -> Color:
	if RELIGION_COLORS.has(religion_id):
		return RELIGION_COLORS[religion_id]
	for key: String in RELIGION_COLORS:
		if religion_id.begins_with(key + "_"):
			return RELIGION_COLORS[key]
	return RELIGION_COLOR_DEFAULT
```

Tak samo zrób dla akcentu, jeśli `UIConstants` ma analogiczną funkcję dla `RELIGION_ACCENT_COLORS`.

- [ ] **Step 4:** `GUT ALL` → czerwony tylko `test_full_game.gd`.
- [ ] **Step 5:** `git add scripts tests/engine/test_schism_manager.gd && git commit -m "feat: schizma po turze ostrzeżenia zabiera prowincje (spec 23)"`

### Task 5: reakcje na frakcje w silniku i u NPC

**Files:** Modify `SchismManager.gd`, `TurnManager.gd`; Test `tests/engine/test_schism_manager.gd`

- [ ] **Step 1: failing tests:**

```gdscript
func test_respond_once_per_turn() -> void:
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")
	var faction: Faction = rel.factions[0]
	faction.tension = 60.0
	var sm := SchismManagerScript.new()
	assert_true(sm.respond(gs, rel, faction, "suppress"))
	assert_false(sm.respond(gs, rel, faction, "suppress"))
	gs.current_turn += 1
	assert_true(sm.respond(gs, rel, faction, "dialog"))

func test_respond_requires_phase1() -> void:
	var gs := _make_state()
	var rel: Religion = gs.get_religion("islam")
	assert_false(SchismManagerScript.new().respond(gs, rel, rel.factions[0], "concession"))

func test_npc_uses_concession_above_65_and_player_is_skipped() -> void:
	var gs := _make_state()  # gracz = islam
	var npc: Religion = gs.get_religion("eastern_christianity")
	var mine: Religion = gs.get_religion("islam")
	npc.factions[0].tension = 70.0
	mine.factions[0].tension = 70.0
	TurnManager.new()._npc_respond_factions(gs)
	assert_almost_eq(npc.factions[0].tension, 50.0, 0.001)
	assert_almost_eq(mine.factions[0].tension, 70.0, 0.001)
```

- [ ] **Step 2:** `GUT tests/engine/test_schism_manager.gd` → FAIL.
- [ ] **Step 3:** w `SchismManager.gd`:

```gdscript
const NPC_RESPONSE_TENSION := 65.0

func can_respond(state: Node, religion: Religion, faction: Faction) -> bool:
	return get_phase(faction) >= 1 and religion.last_faction_response_turn != state.current_turn

# action: "suppress" | "dialog" | "concession"
func respond(state: Node, religion: Religion, faction: Faction, action: String) -> bool:
	if not can_respond(state, religion, faction):
		return false
	match action:
		"suppress":
			respond_stlumienie(faction)
		"dialog":
			respond_dialoguj(faction, religion)
		"concession":
			if not respond_koncesja(faction, religion):
				return false
		_:
			return false
	religion.last_faction_response_turn = state.current_turn
	return true
```

W `TurnManager.gd`, między `_update_faction_tensions` a `_process_schisms`, wywołaj `_npc_respond_factions(state)`:

```gdscript
func _npc_respond_factions(state: Node) -> void:
	var sm := SchismManager.new()
	for religion: Religion in state.all_religions():
		if religion.id == state.player_religion_id or religion.defeated_at_turn != -1:
			continue
		var worst: Faction = null
		for faction: Faction in religion.factions:
			if faction.tension > SchismManager.NPC_RESPONSE_TENSION \
					and (worst == null or faction.tension > worst.tension):
				worst = faction
		if worst != null:
			sm.respond(state, religion, worst, "concession")
```

- [ ] **Step 4:** `GUT ALL` → czerwony tylko `test_full_game.gd`.
- [ ] **Step 5:** `git add scripts tests/engine/test_schism_manager.gd && git commit -m "feat: reakcje na frakcje, NPC stosuje koncesję (spec 23)"`

### Task 6: Słowianie muszą zdobyć zwycięstwo

**Files:** Modify `VictoryManager.gd`, `WarManager.gd`; Test `tests/engine/test_victory_manager_flags.gd`, `tests/engine/test_victory_manager_endgame.gd`

- [ ] **Step 1: failing tests** w `test_victory_manager_flags.gd`:

```gdscript
func test_slavic_groves_counter_needs_secured_flag() -> void:
	var gs := _make_state("slavic_paganism")
	var vm := VictoryManager.new()
	vm.update_counters(gs)
	assert_eq(gs.victory_progress["slavic_paganism"]["slavic_sacred_groves_turns"], 0)

func test_slavic_province_outside_heartland_secures_groves() -> void:
	var gs := _make_state("slavic_paganism")
	gs.province_graph.get_province("tracja").owner = "slavic_paganism"
	VictoryManager.new().update_counters(gs)
	assert_true(gs.get_religion("slavic_paganism").groves_secured)

func test_slavic_successful_defense_secures_groves() -> void:
	var gs := _make_state("slavic_paganism")
	var war := War.new()
	war.attacker_id = "eastern_christianity"
	war.defender_id = "slavic_paganism"
	gs.active_wars.append(war)
	WarManager.new().offer_peace(war, {}, gs)
	assert_true(gs.get_religion("slavic_paganism").groves_secured)

func test_slavic_white_peace_as_attacker_does_not_secure() -> void:
	var gs := _make_state("slavic_paganism")
	var war := War.new()
	war.attacker_id = "slavic_paganism"
	war.defender_id = "eastern_christianity"
	gs.active_wars.append(war)
	WarManager.new().offer_peace(war, {}, gs)
	assert_false(gs.get_religion("slavic_paganism").groves_secured)
```

- [ ] **Step 2:** `GUT tests/engine/test_victory_manager_flags.gd` → FAIL.
- [ ] **Step 3:** w `VictoryManager.gd`:

```gdscript
# Spec 23: wygrana wojna. loser_id == "" przy pokoju bez wymuszonej porażki.
func record_war_result(war: War, loser_id: String, annexed: int, state: Node) -> void:
	var defender: Religion = state.get_religion(war.defender_id)
	if defender != null and loser_id != war.defender_id and annexed == 0:
		defender.groves_secured = true
	var attacker: Religion = state.get_religion(war.attacker_id)
	if attacker != null and loser_id != war.attacker_id and (annexed > 0 or loser_id == war.defender_id):
		attacker.groves_secured = true
```

Flaga jest ustawiana dla każdej religii, ale czyta ją tylko warunek Słowian.

W `update_counters`, na początku bloku `if religion.id == "slavic_paganism":`:

```gdscript
			for prov: Province in state.province_graph.provinces_with_owner(religion.id):
				if not SLAVIC_SACRED_GROVES_IDS.has(prov.id):
					religion.groves_secured = true
			var groves_active: bool = religion.groves_secured
```

(zastępuje `var groves_active: bool = true`; pętlę po `SLAVIC_SACRED_GROVES_IDS` poprzedź warunkiem `if groves_active:`).

W `WarManager.gd`: `_apply_annexation` ma zwracać `int` — liczbę przejętych prowincji (licznik zwiększany po `province.owner = war.attacker_id`; wczesne `return` zwraca 0). W `offer_peace`:

```gdscript
	var annexed := 0
	if terms.has("annexation"):
		var ann: Dictionary = terms["annexation"]
		annexed = _apply_annexation(war, ann.get("provinces", []), ann.get("policy", "nawracaj"), state)
```

i przed `return true`: `VictoryManager.new().record_war_result(war, "", annexed, state)`. W `force_loss` na końcu: `VictoryManager.new().record_war_result(war, loser_id, 0, state)`.

- [ ] **Step 4:** istniejące testy licznika gajów (`test_update_counters_increments_slavic_sacred_groves_when_all_conditions_met` w `test_victory_manager_flags.gd` i `test_check_marks_slavic_sacred_groves_with_game_outcome` w `test_victory_manager_endgame.gd`) mają teraz ustawiać `gs.get_religion("slavic_paganism").groves_secured = true` przed liczeniem. To samo w testach resetu licznika, inaczej przechodzą z niewłaściwego powodu.
- [ ] **Step 5:** `GUT ALL` → **wszystko zielone, łącznie z `test_full_game.gd`**. Jeśli `test_ai_world_stays_undecided` jest czerwony, nie osłabiaj asercji i nie zmieniaj seedów: zgłoś użytkownikowi, która religia, który powód i która tura.
- [ ] **Step 6:** `git add scripts tests/engine && git commit -m "feat: Słowianie muszą zdobyć zwycięstwo; test całej partii (spec 23)"`


Uwaga o pokryciu: w świecie z AI nie dochodzi do wojen ani schizm (sprawdzone na 420 partiach, najwyższe napięcie ok. 65), więc ten test obejmuje uczonych i idee. Schizmy i koncesję NPC pokrywają testy jednostkowe.

---

## Chunk 3: UI i domknięcie

### Task 7: przyciski reakcji w zakładce Frakcje

**Files:** Modify `scenes/ui/factions/FactionCard.tscn`, `scripts/ui/factions/FactionCard.gd`, `scripts/ui/factions/FactionsTab.gd`, `scripts/ui/MainShell.gd`; Test `tests/ui/test_factions_tab.gd`

- [ ] **Step 1: failing tests:**

```gdscript
func test_response_buttons_hidden_below_phase1():
	var state := _make_state("islam")
	add_child_autofree(state)
	var t := await _instance_tab(state)
	assert_false(_cards(t)[0].get_node("%Responses").visible)

func test_response_button_applies_and_emits_state_changed():
	var state := _make_state("islam")
	add_child_autofree(state)
	var ulama: Faction = state.get_player_religion().get_faction("ulama")
	ulama.tension = 60.0
	var t := await _instance_tab(state)
	watch_signals(t)
	_cards(t)[0].get_node("%SuppressButton").emit_signal("pressed")
	await get_tree().process_frame
	assert_almost_eq(ulama.tension, 45.0, 0.001)
	assert_signal_emitted(t, "state_changed")
	assert_true(_cards(t)[0].get_node("%SuppressButton").disabled, "jedna reakcja na turę")
```

- [ ] **Step 2:** `GUT tests/ui/test_factions_tab.gd` → FAIL.
- [ ] **Step 3:** na końcu `FactionCard.tscn`:

```
[node name="Responses" type="VBoxContainer" parent="VBox"]
unique_name_in_owner = true
visible = false

[node name="SuppressButton" type="Button" parent="VBox/Responses"]
unique_name_in_owner = true
text = "Stłum"

[node name="DialogButton" type="Button" parent="VBox/Responses"]
unique_name_in_owner = true
text = "Dialoguj"

[node name="ConcessionButton" type="Button" parent="VBox/Responses"]
unique_name_in_owner = true
text = "Koncesja"
```

W `FactionCard.gd`:

```gdscript
signal response_chosen(faction_id: String, action: String)

@onready var _responses: VBoxContainer = %Responses
@onready var _suppress_btn: Button = %SuppressButton
@onready var _dialog_btn: Button = %DialogButton
@onready var _concession_btn: Button = %ConcessionButton

var _can_respond: bool = false
var _prestige: int = 0

func set_response_state(can_respond: bool, prestige: int) -> void:
	_can_respond = can_respond
	_prestige = prestige
	if is_inside_tree():
		refresh()

func _emit_response(action: String) -> void:
	if _faction != null:
		emit_signal("response_chosen", _faction.id, action)

func _apply_responses() -> void:
	_responses.visible = SchismManager.new().get_phase(_faction) >= 1
	_suppress_btn.disabled = not _can_respond
	_dialog_btn.disabled = not _can_respond
	_concession_btn.disabled = not _can_respond or _prestige < SchismManager.KONCESJA_PRESTIGE_COST
	_suppress_btn.tooltip_text = "Napięcie -%d, wpływ frakcji -%d%%" % [
		int(SchismManager.TENSION_REDUCE_STLUM), int(SchismManager.INFLUENCE_REDUCE_STLUM * 100.0)]
	_dialog_btn.tooltip_text = "Napięcie -%d, oś przesuwa się ku frakcji" % int(SchismManager.TENSION_REDUCE_DIALOGUJ)
	_concession_btn.tooltip_text = "Napięcie -%d, koszt %d prestiżu" % [
		int(SchismManager.TENSION_REDUCE_KONCESJA), SchismManager.KONCESJA_PRESTIGE_COST]
```

W `_ready()` przed `refresh()` podłącz przyciski:

```gdscript
	_suppress_btn.pressed.connect(_emit_response.bind("suppress"))
	_dialog_btn.pressed.connect(_emit_response.bind("dialog"))
	_concession_btn.pressed.connect(_emit_response.bind("concession"))
```

W `refresh()` dodaj na końcu `_apply_responses()`.

W `FactionsTab.gd` dodaj `signal state_changed`, w pętli po `bind_faction`:

```gdscript
		card.set_response_state(SchismManager.new().can_respond(state, religion, f), religion.prestige)
		card.response_chosen.connect(_on_response_chosen)
```

oraz:

```gdscript
func _on_response_chosen(faction_id: String, action: String) -> void:
	var religion: Religion = state.get_player_religion()
	var faction: Faction = religion.get_faction(faction_id)
	if faction != null and SchismManager.new().respond(state, religion, faction, action):
		refresh()
		emit_signal("state_changed")
```

Stare karty są usuwane przez `queue_free`, więc test po kliknięciu czeka klatkę. W `MainShell._ready()`: `_factions_tab.state_changed.connect(_on_world_state_changed)`.

- [ ] **Step 4:** `GUT ALL` → PASS.
- [ ] **Step 5:** `git add scenes scripts tests/ui && git commit -m "feat(ui): reakcje na frakcje w zakładce Frakcje (spec 23)"`

### Task 8: sprawdzenie w prawdziwej grze i dokumentacja

- [ ] **Step 1:** `godot --path .`. Wybierz chrześcijaństwo wschodnie. Sprawdź: 7 kart w menu; 30 razy „End Turn” bez końca gry; mapa i zakładki bez błędów w konsoli.
- [ ] **Step 2:** w tej samej grze wywołaj przesunięcie osi (np. sobór ekumeniczny po zbudowaniu zaufania) albo tymczasowo ustaw `tension_start` frakcji `patriarchowie` na 90 w JSON. Sprawdź przyciski, schizmę po turze ostrzeżenia, kolor nowej religii na mapie i listę w zakładce Świat. Przywróć JSON (`git checkout data/religions_historical.json`).
- [ ] **Step 3:** w `CLAUDE.md` popraw liczbę testów na aktualną i dopisz pod workflow: „Spec 23: etap jest ukończony dopiero, gdy mechaniki da się użyć z UI w prawdziwej grze. Napięcie frakcji liczone względem `baseline_axes`; w grze 7 religii z prowincjami.”
- [ ] **Step 4:** `git commit -am "docs: spec 23 etapy 1–2 w CLAUDE.md"`
