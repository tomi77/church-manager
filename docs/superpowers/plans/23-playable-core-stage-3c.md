# Etap 3c: widoczne liczniki zwycięstw i czytelny Rewanż — plan wdrożenia

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Gracz widzi w nagłówku, za ile tur wygra on albo najgroźniejszy rywal, a przy aktywnej urazie zawsze wie, czy i dlaczego Rewanż jest zablokowany.

**Architecture:** `VictoryManager.victory_progress_list` (tylko odczyt) zwraca posortowaną listę postępów z tabeli `VICTORY_COUNTERS`; nagłówek tylko ją wyświetla. W `ActionPanel` ramka, przycisk i powód Rewanżu wynikają z jednego wywołania `WarManager.declare_block_reason`, a teksty powodów są wspólne z `ProvinceActions`.

**Tech Stack:** Godot 4.6 (lokalnie 4.8), GDScript 2.0, GUT.

**Spec:** `docs/superpowers/specs/23-playable-core-design.md`, „Etap 3b”, podsekcja „Decyzje otwarte”. Sekcję „Etap 3c” dopisuje Task 4.

## Zasady

- Identyfikatory w kodzie po angielsku (bez polskich słów, także w transliteracji). Istniejących ID, np. `rewanz`, nie zmieniaj. Teksty UI i komentarze po polsku.
- Wcięcia tabulatorami. Węzły przez `%Name`.
- Bloki `diff` są względem stanu po poprzednim zadaniu: `-` usuń, `+` dodaj, reszta to kontekst. Blok „nowy plik” to cała treść.
- Komenda testów (poniżej `TEST`), około 25 s:
  `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`
- Po dodaniu nowego pliku `.gd` uruchom `godot --headless --path . --import` i commituj też jego `.uid`.
- Plik testów, który się nie parsuje, GUT po cichu pomija i kończy z „All tests passed!”. Dlatego zawsze porównuj liczbę skryptów i testów, nie sam komunikat.
- **Stan wyjściowy (sprawdzony uruchomieniem): 73 skrypty / 1032 testy, PASS.**
- **Liczby po zadaniach są NIESPRAWDZONE**, wyliczone z liczby dodanych testów (skrypty / testy): Task 1: 74 / 1041 (+9), Task 2: 74 / 1043 (+12 −10), Task 3: 74 / 1049 (+6), Task 4 bez zmian. Kodu z tego planu nie uruchamiano. Gdy test nie przechodzi, najpierw sprawdź, czy błąd nie jest w teście z planu. Popraw go bez osłabiania asercji i zgłoś różnicę.
- `tests/engine/test_full_game.gd` ma przechodzić **bez zmian** po każdym zadaniu. Jeśli padnie, zatrzymaj się i zgłoś.
- `cmux-assets/` jest nieśledzone: nigdy `git add -A`, pliki dodawaj po nazwie.
- Polecenia na pierwszym planie giną po 120 s; skrypty okna (Task 4) uruchamiaj w tle z wyjściem do pliku.
- Do commitów dodawaj linię `Co-Authored-By` według instrukcji sesji, która je tworzy.
- Poza zakresem: równoległe wojny, balans (także długość okna Rewanżu), puste miejsce w okienku klęski, liczniki porażki, interdykty NPC, postęp zwycięstw bez licznika.

## Liczniki zwycięstw (stan silnika)

Źródło: `VictoryManager.update_counters`, `evaluate_*`, `check`. Każdy licznik rośnie o 1 na turę, a w turze bez spełnionego warunku spada od razu do 0.

| Licznik | Stała (wartość) | Kto | Kiedy się zeruje |
|---|---|---|---|
| `domination_turns` | `DOMINATION_TURNS_REQUIRED` (3) | każda religia, także ze schizmy | mniej niż 50% wszystkich prowincji |
| `prestige_hegemony_turns` | `PRESTIGE_HEGEMONY_TURNS_REQUIRED` (10) | każda, także ze schizmy | prestiż poniżej 2× drugiej niepokonanej religii albo równy 0 |
| `holy_land_turns` | `HOLY_LAND_TURNS_REQUIRED` (20) | religia z własnymi `holy_sites`; religia ze schizmy ich nie ma | brak któregoś własnego świętego miejsca albo żadnego cudzego |
| `zoroastrianism_renaissance_turns` | `ZOROASTRIANISM_RENAISSANCE_TURNS_REQUIRED` (20) | `zoroastrianism` | utrata Persepolis albo mniej niż 3 prowincje |
| `coptic_citadel_turns` | `COPTIC_CITADEL_TURNS_REQUIRED` (20) | `coptic_christianity` | utrata jednej z 3 prowincji, D < 85, mniej niż 3 frakcje, napięcie którejś ≥ 50; bez flagi `homeland_secured` nie rusza |
| `arabian_submission_turns` | `ARABIAN_SUBMISSION_TURNS_REQUIRED` (15) | `arabian_paganism` | utrata Mekki, A < 65, B < 60, C > 35, D < 70, mniej niż 3 frakcje |
| `slavic_sacred_groves_turns` | `SLAVIC_SACRED_GROVES_TURNS_REQUIRED` (20) | `slavic_paganism` | utrata jednego z 7 gajów, A > 30, B > 30; bez flagi `homeland_secured` nie rusza |
| `dharma_turns` | `HINDU_DHARMA_TURNS_REQUIRED` (50) | `hinduism`; nie ma go w grze, więc dziś nigdy się nie pokaże | mniej niż 2 prowincje |

Reguły odliczania:

- `process_turn` robi kolejno `advance_turn()`, przyrost licznika i ocenę. Wygrana pada przy `licznik >= stała`, więc zostaje `stała − licznik` kliknięć „Zakończ turę”, a tura wygranej to `current_turn + (stała − licznik)`. Bez dodatkowego ±1.
- **Schizma:** w okresie łaski licznik rośnie, tylko wygrana jest pomijana. Pierwsza możliwa tura to `birth_turn + SCHISM_GRACE_TURNS`, więc zostaje większa z dwóch liczb. Licznik może wtedy przekroczyć stałą.
- **Limit tur:** wygrane są sprawdzane przed limitem, więc odliczanie kończące się dokładnie w turze 200 jest prawdziwe, a późniejsze nie; takich pozycji lista nie zwraca.
- **Religia pokonana:** jej liczniki nie zerują się, tylko zamierają, więc trzeba ją pominąć.
- **Remis w tej samej turze:** wygrywa mniejsze `id` religii, a w jednej religii warunek unikalny przed uniwersalnymi (dominacja, hegemonia, Święta Ziemia). Sortowanie jest takie samo.

## Pliki

| Plik | Odpowiedzialność po zmianie |
|---|---|
| `scripts/engine/VictoryManager.gd` | tabela liczników, lista postępów, opis warunku z tych samych stałych |
| `scripts/ui/Header.gd`, `scenes/ui/Header.tscn` | dwa napisy i podpowiedź; żadnych warunków ani progów |
| `scripts/ui/UIConstants.gd` | odmiana „turę / tury / tur” |
| `scripts/ui/dialogs/GameOverDialog.gd` | jedyne źródło nazw zwycięstw, dostęp bez dopisku w nawiasie |
| `scripts/ui/map/ProvinceActions.gd` | wspólne teksty blokad wojny |
| `scripts/ui/world/ActionPanel.gd`, `scenes/ui/world/ActionPanel.tscn` | ramka urazy, przycisk i powód Rewanżu |

---

## Chunk 1: liczniki zwycięstw

### Task 0: plan w repo

- [ ] **Step 1:** `git status --short` — nowy plan (plus nieśledzone `cmux-assets/`). Jeśli plan jest już w historii, pomiń to zadanie.
- [ ] **Step 2:** `git add docs/superpowers/plans/23-playable-core-stage-3c.md`, commit `docs: plan etapu 3c (spec 23)`.

### Task 1: lista postępów w `VictoryManager`

**Files:**
- Modify: `scripts/engine/VictoryManager.gd`
- Test: `tests/engine/test_victory_progress.gd` (nowy)

- [ ] **Step 1: test**

`tests/engine/test_victory_progress.gd` (nowy plik):

```gdscript
extends GutTest

# Spec 23 etap 3c: odliczanie do zwycięstwa musi zgadzać się z faktyczną turą wygranej.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const EAST := "eastern_christianity"
const WEST := "western_christianity"

# Bez uczonych i nowych wojen: warunek trwa, dopóki test sam go nie złamie.
class QuietAI extends AIManager:
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false
	func should_declare_war(_attacker: Religion, _defender: Religion, _state: Node) -> bool:
		return false

func _game(player_id: String = "islam") -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	_level_prestige(gs)
	return gs

# Równy, wysoki prestiż: hegemonia nie wyprzedzi badanego warunku.
func _level_prestige(gs: Node) -> void:
	for religion: Religion in gs.all_religions():
		religion.prestige = 1000

func _process_turn(gs: Node) -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(QuietAI.new())
	tm.process_turn(gs)

func _own(gs: Node, religion_id: String, province_id: String) -> void:
	gs.province_graph.get_province(province_id).owner = religion_id

func _own_half_of_the_map(gs: Node, religion_id: String) -> void:
	var provinces: Array = gs.province_graph.all_provinces()
	var needed := ceili(provinces.size() * VictoryManager.DOMINATION_PROVINCE_SHARE)
	for province: Province in provinces:
		if gs.province_graph.provinces_with_owner(religion_id).size() >= needed:
			return
		province.owner = religion_id

# baseline_axes idzie za osiami, żeby nowe osie nie podnosiły napięcia frakcji.
func _set_axes(religion: Religion, axes: Dictionary) -> void:
	religion.axes.merge(axes, true)
	religion.baseline_axes = religion.axes.duplicate()

func _entries(gs: Node) -> Array[Dictionary]:
	return VictoryManager.new().victory_progress_list(gs)

func _entry(gs: Node, religion_id: String, reason: String) -> Dictionary:
	for entry: Dictionary in _entries(gs):
		if entry["religion_id"] == religion_id and entry["reason"] == reason:
			return entry
	return {}

func _keys(entries: Array[Dictionary]) -> Array:
	return entries.map(func(entry: Dictionary) -> String:
		return "%s/%s/%d" % [entry["religion_id"], entry["reason"], entry["turns_left"]])

func test_every_counter_is_in_the_table() -> void:
	var gs := _game()
	VictoryManager.new().update_counters(gs)
	var in_state: Array = gs.victory_progress["islam"].keys()
	var in_table: Array = VictoryManager.VICTORY_COUNTERS.map(
		func(entry: Dictionary) -> String: return entry["counter"])
	in_state.sort()
	in_table.sort()
	assert_eq(in_table, in_state)

# Pełna lista 12 religii, bo tabela obejmuje też Hinduizm.
func test_table_matches_the_evaluators() -> void:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	gs.initialize("islam", ReligionLoader.load_from_file("res://data/religions_historical.json"),
		ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json"))
	var vm := VictoryManager.new()
	for entry: Dictionary in VictoryManager.VICTORY_COUNTERS:
		var reason: String = entry["reason"]
		var id: String = entry["religion_id"] if entry["religion_id"] != "" else WEST
		var religion: Religion = gs.get_religion(id)
		gs.victory_progress[id] = {entry["counter"]: entry["required"] - 1}
		assert_eq(vm.evaluate_unique_victory(religion, gs) + vm.evaluate_universal_victory(religion, gs), "", reason)
		gs.victory_progress[id] = {entry["counter"]: entry["required"]}
		assert_eq(vm.evaluate_unique_victory(religion, gs) + vm.evaluate_universal_victory(religion, gs), reason)
		gs.victory_progress.erase(id)
		assert_ne(vm.victory_rule(reason, gs), "", reason + ": opis warunku")

func _prepare(gs: Node, reason: String) -> String:
	match reason:
		"domination":
			_own_half_of_the_map(gs, WEST)
			return WEST
		"prestige_hegemony":
			gs.get_religion(EAST).prestige = 100000
			return EAST
		"holy_land":
			_own(gs, WEST, "jerozolima")
			_own(gs, WEST, "konstantynopol")
			return WEST
		"zoroastrianism_renaissance":
			_own(gs, "zoroastrianism", "mezopotamia")
			return "zoroastrianism"
		"coptic_citadel":
			var copts: Religion = gs.get_religion("coptic_christianity")
			copts.homeland_secured = true
			_set_axes(copts, {"D": VictoryManager.COPTIC_AXIS_D_REQUIRED})
			return copts.id
		"arabian_submission":
			var arabs: Religion = gs.get_religion("arabian_paganism")
			_set_axes(arabs, {
				"A": VictoryManager.ARABIAN_AXIS_A_REQUIRED, "B": VictoryManager.ARABIAN_AXIS_B_REQUIRED,
				"C": VictoryManager.ARABIAN_AXIS_C_MAX, "D": VictoryManager.ARABIAN_AXIS_D_REQUIRED})
			return arabs.id
		"slavic_sacred_groves":
			gs.get_religion("slavic_paganism").homeland_secured = true
			return "slavic_paganism"
	return ""

# Pełne tury dla każdego licznika religii obecnych w grze.
func test_countdown_matches_the_real_winning_turn() -> void:
	for counter: Dictionary in VictoryManager.VICTORY_COUNTERS:
		var reason: String = counter["reason"]
		if reason == "hindu_dharma":
			continue	# Hinduizmu nie ma w grze
		var gs := _game()
		var id := _prepare(gs, reason)
		_process_turn(gs)
		var entry := _entry(gs, id, reason)
		assert_eq(entry.get("turns", -1), 1, reason)
		var left: int = entry.get("turns_left", 0)
		assert_eq(left, counter["required"] - 1, reason)
		var predicted: int = gs.current_turn + left
		for i in range(1, left):
			_process_turn(gs)
			assert_null(gs.game_outcome, "%s: za wcześnie, tura %d" % [reason, gs.current_turn])
			assert_eq(_entry(gs, id, reason).get("turns_left", -1), left - i, reason)
		_process_turn(gs)
		assert_not_null(gs.game_outcome, reason)
		if gs.game_outcome != null:
			assert_eq(gs.game_outcome.winner_id, id, reason)
			assert_eq(gs.game_outcome.reason, reason)
			assert_eq(gs.game_outcome.end_turn, predicted, reason)

func test_many_counters_are_sorted_like_the_real_winner() -> void:
	var gs := _game()
	gs.victory_progress = {
		"zoroastrianism": {"zoroastrianism_renaissance_turns": VictoryManager.ZOROASTRIANISM_RENAISSANCE_TURNS_REQUIRED - 15},
		EAST: {"prestige_hegemony_turns": VictoryManager.PRESTIGE_HEGEMONY_TURNS_REQUIRED - 3, "holy_land_turns": 0},
		"slavic_paganism": {"slavic_sacred_groves_turns": VictoryManager.SLAVIC_SACRED_GROVES_TURNS_REQUIRED - 2},
		"islam": {"domination_turns": VictoryManager.DOMINATION_TURNS_REQUIRED - 2},
	}
	assert_eq(_keys(_entries(gs)), ["islam/domination/2", "slavic_paganism/slavic_sacred_groves/2",
		EAST + "/prestige_hegemony/3", "zoroastrianism/zoroastrianism_renaissance/15"])
	gs.victory_progress = {"zoroastrianism": {
		"holy_land_turns": VictoryManager.HOLY_LAND_TURNS_REQUIRED - 1,
		"prestige_hegemony_turns": VictoryManager.PRESTIGE_HEGEMONY_TURNS_REQUIRED - 1,
		"domination_turns": VictoryManager.DOMINATION_TURNS_REQUIRED - 1,
		"zoroastrianism_renaissance_turns": VictoryManager.ZOROASTRIANISM_RENAISSANCE_TURNS_REQUIRED - 1}}
	assert_eq(_keys(_entries(gs)), ["zoroastrianism/zoroastrianism_renaissance/1", "zoroastrianism/domination/1",
		"zoroastrianism/prestige_hegemony/1", "zoroastrianism/holy_land/1"])

func test_losing_the_condition_removes_the_entry() -> void:
	var gs := _game()
	_prepare(gs, "holy_land")
	_process_turn(gs)
	_process_turn(gs)
	assert_eq(_entry(gs, WEST, "holy_land").get("turns", -1), 2)
	_own(gs, EAST, "konstantynopol")
	_process_turn(gs)
	assert_eq(_entry(gs, WEST, "holy_land"), {})

# Liczniki pokonanej religii zamierają zamiast się wyzerować.
func test_defeated_religion_is_skipped() -> void:
	var gs := _game()
	gs.victory_progress = {EAST: {"prestige_hegemony_turns": 7}}
	assert_eq(_entries(gs).size(), 1)
	gs.get_religion(EAST).defeated_at_turn = 1
	assert_eq(_entries(gs).size(), 0)

# Dominacja trwa 3 tury, ale religia ze schizmy nie wygra przed końcem okresu łaski.
func test_schism_grace_delays_the_countdown() -> void:
	var gs := _game()
	var east: Religion = gs.get_religion(EAST)
	var faction: Faction = east.get_faction("cesarze_teologowie")
	faction.influence = 0.4
	var child := SchismManager.new().trigger_schism(faction, east, gs)
	_level_prestige(gs)
	_own_half_of_the_map(gs, child.id)
	var win_turn: int = child.birth_turn + VictoryManager.SCHISM_GRACE_TURNS
	while gs.current_turn < win_turn - 1:
		_process_turn(gs)
		assert_null(gs.game_outcome, "tura %d" % gs.current_turn)
		var entry := _entry(gs, child.id, "domination")
		assert_eq(entry.get("turns_left", -1), win_turn - gs.current_turn)
		assert_lte(entry.get("turns", 99), VictoryManager.DOMINATION_TURNS_REQUIRED, "nie pokazujemy 9/3")
	assert_true(_entry(gs, child.id, "domination").get("in_grace", false))
	_process_turn(gs)
	assert_not_null(gs.game_outcome)
	if gs.game_outcome != null:
		assert_eq(gs.game_outcome.winner_id, child.id)
		assert_eq(gs.game_outcome.end_turn, win_turn)

func test_countdown_past_the_turn_limit_is_not_shown() -> void:
	var gs := _game()
	gs.current_turn = VictoryManager.TURN_LIMIT - 5
	gs.victory_progress = {
		EAST: {"prestige_hegemony_turns": VictoryManager.PRESTIGE_HEGEMONY_TURNS_REQUIRED - 5},
		WEST: {"prestige_hegemony_turns": VictoryManager.PRESTIGE_HEGEMONY_TURNS_REQUIRED - 6},
	}
	assert_eq(_keys(_entries(gs)), [EAST + "/prestige_hegemony/5"])

func test_nothing_is_listed_after_the_game_ends() -> void:
	var gs := _game()
	gs.victory_progress = {EAST: {"prestige_hegemony_turns": 7}}
	gs.game_outcome = GameOutcome.new()
	assert_eq(_entries(gs).size(), 0)
```

- [ ] **Step 2:** `TEST` — nowy plik się nie parsuje (brak `VICTORY_COUNTERS`; `Parse Error` w logu), więc GUT go pomija: 73 / 1032. „All tests passed!” nic tu nie znaczy.
- [ ] **Step 3: implementacja**

`scripts/engine/VictoryManager.gd`, przed linią `# === Public API …`:

```gdscript
# === Spec 23 etap 3c: liczniki utrzymania ===
# Wszystkie liczniki z victory_progress; religion_id == "" oznacza każdą religię.
# Kolejność jak w check: warunki unikalne przed uniwersalnymi. Nowy licznik dopisz też tutaj.
const VICTORY_COUNTERS: Array[Dictionary] = [
	{"reason": "zoroastrianism_renaissance", "counter": "zoroastrianism_renaissance_turns",
		"required": ZOROASTRIANISM_RENAISSANCE_TURNS_REQUIRED, "religion_id": "zoroastrianism"},
	{"reason": "hindu_dharma", "counter": "dharma_turns",
		"required": HINDU_DHARMA_TURNS_REQUIRED, "religion_id": "hinduism"},
	{"reason": "coptic_citadel", "counter": "coptic_citadel_turns",
		"required": COPTIC_CITADEL_TURNS_REQUIRED, "religion_id": "coptic_christianity"},
	{"reason": "arabian_submission", "counter": "arabian_submission_turns",
		"required": ARABIAN_SUBMISSION_TURNS_REQUIRED, "religion_id": "arabian_paganism"},
	{"reason": "slavic_sacred_groves", "counter": "slavic_sacred_groves_turns",
		"required": SLAVIC_SACRED_GROVES_TURNS_REQUIRED, "religion_id": "slavic_paganism"},
	{"reason": "domination", "counter": "domination_turns",
		"required": DOMINATION_TURNS_REQUIRED, "religion_id": ""},
	{"reason": "prestige_hegemony", "counter": "prestige_hegemony_turns",
		"required": PRESTIGE_HEGEMONY_TURNS_REQUIRED, "religion_id": ""},
	{"reason": "holy_land", "counter": "holy_land_turns",
		"required": HOLY_LAND_TURNS_REQUIRED, "religion_id": ""},
]
```

Po funkcji `check`:

```gdscript
# Tylko odczyt, dla UI: rozpoczęte liczniki od najbliższej wygranej, w kolejności rozstrzygania remisów.
# turns_left = ile razy trzeba zakończyć turę, jeśli warunek się utrzyma.
func victory_progress_list(state: Node) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if state.is_game_over():
		return result
	for religion: Religion in state.all_religions():
		if religion.defeated_at_turn != -1:
			continue
		var progress: Dictionary = state.victory_progress.get(religion.id, {})
		# W okresie łaski licznik rośnie, tylko wygrana jest niemożliwa.
		var grace_left := 0
		if _is_in_schism_grace(religion, state):
			grace_left = religion.birth_turn + SCHISM_GRACE_TURNS - state.current_turn
		for order in VICTORY_COUNTERS.size():
			var counter: Dictionary = VICTORY_COUNTERS[order]
			if counter["religion_id"] != "" and counter["religion_id"] != religion.id:
				continue
			var turns: int = progress.get(counter["counter"], 0)
			if turns <= 0:
				continue
			var required: int = counter["required"]
			var turns_left := maxi(1, maxi(required - turns, grace_left))
			# Wcześniej grę skończy limit tur.
			if state.current_turn + turns_left > TURN_LIMIT:
				continue
			result.append({
				"religion_id": religion.id,
				"reason": counter["reason"],
				"turns": mini(turns, required),
				"required": required,
				"turns_left": turns_left,
				"in_grace": grace_left > required - turns,
				"rule": victory_rule(counter["reason"], state),
				"order": order,
			})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["turns_left"] != b["turns_left"]:
			return a["turns_left"] < b["turns_left"]
		if a["religion_id"] != b["religion_id"]:
			return a["religion_id"] < b["religion_id"]
		return a["order"] < b["order"]
	)
	return result

# Co trzeba utrzymać, z tych samych stałych co update_counters. Trwałej flagi homeland_secured
# nie da się stracić, a bez niej licznik nie rusza, więc opis jej nie wymienia.
func victory_rule(reason: String, state: Node) -> String:
	match reason:
		"domination":
			return "co najmniej %d%% wszystkich prowincji" % roundi(DOMINATION_PROVINCE_SHARE * 100.0)
		"prestige_hegemony":
			return "prestiż co najmniej %s× wyższy niż u drugiej religii w rankingu" \
					% String.num(PRESTIGE_HEGEMONY_RATIO).trim_suffix(".0")
		"holy_land":
			return "wszystkie własne święte miejsca i co najmniej jedno cudze"
		"zoroastrianism_renaissance":
			return "%s i liczba prowincji co najmniej %d" % [
				_province_names([ZOROASTRIANISM_PERSEPOLIS_ID], state), ZOROASTRIANISM_PROVINCES_REQUIRED]
		"hindu_dharma":
			return "liczba prowincji co najmniej %d" % HINDU_PROVINCES_REQUIRED
		"coptic_citadel":
			return "%s; Transcendencja ≥%d; komplet frakcji, każda z napięciem <%d" % [
				_province_names(COPTIC_CITADEL_IDS, state), int(COPTIC_AXIS_D_REQUIRED), int(COPTIC_FACTION_TENSION_MAX)]
		"arabian_submission":
			return "%s; Dogmatyzm ≥%d, Hierarchia ≥%d, Synkretyzm ≤%d, Transcendencja ≥%d; liczba frakcji co najmniej %d" % [
				_province_names([ARABIAN_MEKKA_ID], state), int(ARABIAN_AXIS_A_REQUIRED), int(ARABIAN_AXIS_B_REQUIRED),
				int(ARABIAN_AXIS_C_MAX), int(ARABIAN_AXIS_D_REQUIRED), ARABIAN_ACTIVE_FACTIONS_REQUIRED]
		"slavic_sacred_groves":
			return "%s; Dogmatyzm ≤%d, Hierarchia ≤%d" % [
				_province_names(SLAVIC_SACRED_GROVES_IDS, state), int(SLAVIC_AXIS_A_MAX), int(SLAVIC_AXIS_B_MAX)]
	return ""

func _province_names(province_ids: Array, state: Node) -> String:
	var names: Array[String] = []
	for id: String in province_ids:
		var province: Province = state.province_graph.get_province(id)
		names.append(id if province == null else province.display_name)
	return ", ".join(names)
```

`check`, `update_counters` i ewaluatory zostają bez zmian; zgodność tabeli pilnują dwa pierwsze testy.

- [ ] **Step 4:** `godot --headless --path . --import`, potem `TEST` — oczekiwane PASS, 74 / 1041 (niesprawdzone).
- [ ] **Step 5:** `git add scripts/engine/VictoryManager.gd tests/engine/test_victory_progress.gd tests/engine/test_victory_progress.gd.uid`, commit `feat: lista postępów zwycięstw z liczbą pozostałych tur (spec 23)`.

### Task 2: postęp zwycięstw w nagłówku

Jeden wiersz ostrzeżeń zostaje, bo nowy zabrałby wysokość mapie. Pomiar na obecnym oknie 1280x720 (sprawdzony): wiersz ma 1050 px i odstęp 12 px.

| Napis | Szerokość |
|---|---|
| `👑 Za 19 tur wygrasz` | 157 px |
| `👑 Za 19 tur wygra: Chrześcijaństwo Wschodnie` | 364 px |
| `⚠ Cesarze-Teologowie: schizma w następnej turze!` | 392 px |

Własny napis ma ograniczoną długość, więc zachowuje naturalną szerokość. Ostrzeżenie frakcji i rywal dzielą resztę po około 434 px i przycinają się. Liczba tur stoi na początku, więc przycięcie jej nie zje. Nazwę zwycięstwa, `N/M`, warunek i pozostałe postępy pokazuje podpowiedź, taka sama na obu napisach.

Zmiana dotychczasowego zachowania: po końcu gry postęp znika zawsze, także po wygranej przez hegemonię (powód podaje okienko końca gry). Dotychczasowy test pilnował odwrotnej reguły i jest usuwany.

**Files:**
- Modify: `scenes/ui/Header.tscn`
- Modify: `scripts/ui/Header.gd`
- Modify: `scripts/ui/UIConstants.gd`
- Modify: `scripts/ui/dialogs/GameOverDialog.gd`
- Test: `tests/ui/test_header.gd`

- [ ] **Step 1: testy.** W `tests/ui/test_header.gd` usuń wszystko od linii `# --- Postęp hegemonii prestiżu (spec 23) ---` do końca pliku (10 testów: 8 `test_header_hegemony_*` i 2 `test_header_fits_both_alerts_*`) i wstaw (12 testów):

```gdscript
# --- Postęp do zwycięstwa (spec 23 etap 3c) ---

const EAST := "eastern_christianity"

func _set_counter(state: Node, religion_id: String, counter: String, turns: int) -> void:
	if not state.victory_progress.has(religion_id):
		state.victory_progress[religion_id] = {}
	state.victory_progress[religion_id][counter] = turns

func _required(counter: String) -> int:
	for entry: Dictionary in VictoryManager.VICTORY_COUNTERS:
		if entry["counter"] == counter:
			return entry["required"]
	return 0

# Licznik, któremu brakuje `left` tur do wygranej, niezależnie od progu.
func _set_left(state: Node, religion_id: String, counter: String, left: int) -> void:
	_set_counter(state, religion_id, counter, _required(counter) - left)

func _header_for(state: Node) -> Header:
	add_child_autofree(state)
	return await _instance_header(state)

func test_turns_text_uses_polish_plural() -> void:
	var expected := {1: "1 turę", 2: "2 tury", 4: "4 tury", 5: "5 tur", 11: "11 tur", 12: "12 tur",
		14: "14 tur", 19: "19 tur", 21: "21 tur", 22: "22 tury", 49: "49 tur"}
	for n: int in expected:
		assert_eq(UIConstants.turns_text(n), expected[n])

func test_header_victory_progress_hidden_without_counters() -> void:
	var state := _make_state()
	_set_counter(state, EAST, "prestige_hegemony_turns", 0)
	var h := await _header_for(state)
	assert_false(h.get_node("%RivalVictoryLabel").visible)
	assert_false(h.get_node("%OwnVictoryLabel").visible)
	assert_true(h.get_node("%Spacer").visible)

func test_header_shows_rival_progress_as_warning() -> void:
	var state := _make_state()
	_set_left(state, EAST, "prestige_hegemony_turns", 3)
	var h := await _header_for(state)
	var label: Label = h.get_node("%RivalVictoryLabel")
	assert_true(label.visible)
	assert_eq(label.text, "👑 Za 3 tury wygra: %s" % state.get_religion(EAST).display_name)
	assert_eq(label.theme_type_variation, &"Warning")
	assert_ne(label.mouse_filter, Control.MOUSE_FILTER_IGNORE, "tooltip musi działać")
	assert_false(h.get_node("%OwnVictoryLabel").visible)

func test_header_shows_own_progress_without_warning() -> void:
	var state := _make_state()
	_set_left(state, "islam", "holy_land_turns", 12)
	var h := await _header_for(state)
	var label: Label = h.get_node("%OwnVictoryLabel")
	assert_true(label.visible)
	assert_eq(label.text, "👑 Za 12 tur wygrasz")
	assert_eq(label.theme_type_variation, &"")
	assert_ne(label.mouse_filter, Control.MOUSE_FILTER_IGNORE, "tooltip musi działać")
	assert_false(h.get_node("%RivalVictoryLabel").visible)

func _many_counters_state() -> Node:
	var state := _make_state()
	_set_left(state, EAST, "holy_land_turns", 18)
	_set_left(state, EAST, "prestige_hegemony_turns", 4)
	_set_left(state, "slavic_paganism", "slavic_sacred_groves_turns", 1)
	_set_left(state, "islam", "holy_land_turns", 15)
	_set_left(state, "islam", "domination_turns", 2)
	return state

func test_header_picks_the_nearest_rival_and_the_nearest_own_victory() -> void:
	var state := _many_counters_state()
	var h := await _header_for(state)
	assert_eq(h.get_node("%RivalVictoryLabel").text,
		"👑 Za 1 turę wygra: %s" % state.get_religion("slavic_paganism").display_name)
	assert_eq(h.get_node("%OwnVictoryLabel").text, "👑 Za 2 tury wygrasz")

func test_header_tooltip_lists_every_progress_with_its_rule() -> void:
	var state := _many_counters_state()
	var h := await _header_for(state)
	var tooltip: String = h.get_node("%RivalVictoryLabel").tooltip_text
	assert_eq(h.get_node("%OwnVictoryLabel").tooltip_text, tooltip)
	var east_name: String = state.get_religion(EAST).display_name
	for expected: Array in [
			[east_name + ": Hegemonia prestiżu", "prestige_hegemony_turns", 4],
			[east_name + ": Święta Ziemia", "holy_land_turns", 18],
			["Ziemia Świętych Gajów", "slavic_sacred_groves_turns", 1],
			["Ty: Dominacja terytorialna", "domination_turns", 2],
			["Ty: Święta Ziemia", "holy_land_turns", 15]]:
		var required := _required(expected[1])
		assert_string_contains(tooltip, "%s %d/%d, za %s" % [
			expected[0], required - expected[2], required, UIConstants.turns_text(expected[2])])
	var entries := VictoryManager.new().victory_progress_list(state)
	assert_eq(entries.size(), 5)
	for entry: Dictionary in entries:
		assert_string_contains(tooltip, entry["rule"])
	assert_string_ends_with(tooltip, "Utrata warunku zeruje licznik.")

func test_header_victory_progress_follows_changes_and_disappears() -> void:
	var state := _make_state()
	_set_counter(state, EAST, "prestige_hegemony_turns", 5)
	var h := await _header_for(state)
	_set_counter(state, EAST, "prestige_hegemony_turns", 0)
	_set_left(state, "islam", "prestige_hegemony_turns", 9)
	h.refresh()
	assert_false(h.get_node("%RivalVictoryLabel").visible)
	assert_eq(h.get_node("%OwnVictoryLabel").text, "👑 Za 9 tur wygrasz")
	_set_counter(state, "islam", "prestige_hegemony_turns", 0)
	h.refresh()
	assert_false(h.get_node("%OwnVictoryLabel").visible)

func test_header_victory_progress_ignores_defeated_religion() -> void:
	var state := _make_state()
	_set_counter(state, EAST, "prestige_hegemony_turns", 6)
	state.get_religion(EAST).defeated_at_turn = 4
	var h := await _header_for(state)
	assert_false(h.get_node("%RivalVictoryLabel").visible)

func test_header_victory_progress_hidden_after_any_game_end() -> void:
	for reason: String in ["prestige_hegemony", "islam_caliphate", "turn_limit"]:
		var state := _make_state()
		_set_counter(state, EAST, "prestige_hegemony_turns", 9)
		_set_counter(state, "islam", "domination_turns", 2)
		var outcome := GameOutcome.new()
		outcome.winner_id = EAST
		outcome.reason = reason
		state.game_outcome = outcome
		var h := await _header_for(state)
		assert_false(h.get_node("%RivalVictoryLabel").visible, reason)
		assert_false(h.get_node("%OwnVictoryLabel").visible, reason)

# Liczba na ekranie = liczba kliknięć „Zakończ turę” do końca gry.
func test_header_countdown_matches_end_turn_clicks() -> void:
	var state := _make_state()
	state.get_religion(EAST).prestige = 100000
	var h := await _header_for(state)
	var label: Label = h.get_node("%RivalVictoryLabel")
	var button: Button = h.get_node("%EndTurnButton")
	button.emit_signal("pressed")
	for left in range(VictoryManager.PRESTIGE_HEGEMONY_TURNS_REQUIRED - 1, 0, -1):
		assert_null(state.game_outcome, "zostało %d" % left)
		assert_string_starts_with(label.text, "👑 Za %s wygra: " % UIConstants.turns_text(left))
		button.emit_signal("pressed")
	assert_not_null(state.game_outcome)
	if state.game_outcome != null:
		assert_eq(state.game_outcome.winner_id, EAST)
	assert_false(label.visible)

# Prawdziwy MainShell (marginesy 24 px) w 1280x720: ostrzeżenie frakcji, rywal i własny postęp naraz.
func _assert_all_alerts_fit(faction_name: String, rival_name: String) -> Header:
	var state := _make_state()
	add_child_autofree(state)
	state.current_turn = 120
	state.get_player_religion().prestige = 1170
	var faction: Faction = state.get_player_religion().get_faction("sufis")
	faction.display_name = faction_name
	faction.tension = 90.0
	faction.turns_in_phase3 = 1
	state.get_religion(EAST).display_name = rival_name
	# Rozłam wymaga dwóch prowincji, a islam startuje z jedną.
	state.province_graph.get_province("persja").owner = "islam"
	_set_left(state, EAST, "holy_land_turns", 19)
	_set_left(state, "islam", "holy_land_turns", 19)
	var shell: MainShell = load("res://scenes/ui/MainShell.tscn").instantiate()
	add_child_autofree(shell)
	shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
	shell.size = Vector2(1280, 720)
	shell.bind_state(state)
	await get_tree().process_frame
	await get_tree().process_frame
	var h: Header = shell.get_node("%Header")
	var alert: Label = h.get_node("%FactionAlertLabel")
	var rival: Label = h.get_node("%RivalVictoryLabel")
	var own: Label = h.get_node("%OwnVictoryLabel")
	var button: Button = h.get_node("%EndTurnButton")
	for label: Label in [alert, rival, own]:
		assert_true(label.visible, label.name)
	assert_false(h.get_node("%Spacer").visible)
	assert_lte(button.get_global_rect().end.x, shell.global_position.x + 1280.0, "przycisk w oknie")
	assert_gt(alert.size.x, 300.0, "ostrzeżenie frakcji czytelne")
	assert_gt(rival.size.x, 300.0, "rywal czytelny")
	assert_lte(alert.get_global_rect().end.x, rival.global_position.x, "bez nakładania")
	assert_lte(rival.get_global_rect().end.x, own.global_position.x, "bez nakładania")
	assert_lte(own.get_global_rect().end.x, button.global_position.x, "własny postęp przed przyciskiem")
	return h

func _text_width(label: Label) -> float:
	return label.get_theme_font("font").get_string_size(
		label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x

func test_header_fits_all_alerts_with_the_longest_real_names() -> void:
	var h := await _assert_all_alerts_fit("Cesarze-Teologowie", "Chrześcijaństwo Wschodnie")
	assert_eq(h.get_node("%FactionAlertLabel").text, "⚠ Cesarze-Teologowie: schizma w następnej turze!")
	for label_name: String in ["%FactionAlertLabel", "%RivalVictoryLabel", "%OwnVictoryLabel"]:
		var label: Label = h.get_node(label_name)
		assert_lte(_text_width(label), label.size.x, label_name + " nie jest przycięty")

# Liczba tur stoi na początku, więc przycięcie długiej nazwy jej nie zasłoni.
func test_header_fits_all_alerts_with_absurdly_long_names() -> void:
	var h := await _assert_all_alerts_fit("Cesarze-Teologowie ".repeat(10), "Chrześcijaństwo Wschodnie ".repeat(10))
	assert_string_starts_with(h.get_node("%RivalVictoryLabel").text, "👑 Za 19 tur wygra: ")
```

- [ ] **Step 2:** `TEST` — `tests/ui/test_header.gd` się nie parsuje (brak `UIConstants.turns_text`), więc liczba skryptów spada o 1 względem Tasku 1.
- [ ] **Step 3: implementacja**

`scripts/ui/UIConstants.gd`, po `province_names`:

```gdscript
# Biernik: „za 1 turę”, „za 3 tury”, „za 12 tur”.
static func turns_text(n: int) -> String:
	if n == 1:
		return "1 turę"
	var teen: bool = n % 100 >= 12 and n % 100 <= 14
	return "%d %s" % [n, "tury" if n % 10 >= 2 and n % 10 <= 4 and not teen else "tur"]
```

`scripts/ui/dialogs/GameOverDialog.gd`, po `REASON_LABELS`:

```gdscript
# Nazwa zwycięstwa bez dopisku w nawiasie (nagłówek podaje religię osobno).
static func reason_name(reason: String) -> String:
	return str(REASON_LABELS.get(reason, reason)).get_slice(" (", 0)
```

`scenes/ui/Header.tscn`:

```diff
-; Obok ostrzeżenia frakcji, w tym samym wierszu; te same ustawienia przycinania.
-[node name="HegemonyLabel" type="Label" parent="Info/Alerts"]
+; Obok ostrzeżenia frakcji, w tym samym wierszu; te same ustawienia przycinania.
+[node name="RivalVictoryLabel" type="Label" parent="Info/Alerts"]
 unique_name_in_owner = true
 visible = false
-text = "👑 Hegemonia"
+text = "👑 Rywal"
+theme_type_variation = &"Warning"
 size_flags_horizontal = 3
 clip_text = true
 text_overrun_behavior = 3
 mouse_filter = 1
 
+; Krótki napis o ograniczonej długości, więc bez przycinania.
+[node name="OwnVictoryLabel" type="Label" parent="Info/Alerts"]
+unique_name_in_owner = true
+visible = false
+text = "👑 Ty"
+mouse_filter = 1
+
 [node name="Spacer" type="Control" parent="Info/Alerts"]
```

`scripts/ui/Header.gd`:

```diff
-@onready var _hegemony: Label = %HegemonyLabel
+@onready var _rival_victory: Label = %RivalVictoryLabel
+@onready var _own_victory: Label = %OwnVictoryLabel
```

```diff
-	_refresh_hegemony(player)
-	# Widoczne ostrzeżenie samo wypełnia wolne miejsce zamiast odstępu.
-	_spacer.visible = not (_faction_alert.visible or _hegemony.visible)
+	_refresh_victory_progress(player)
+	# Ostrzeżenie frakcji i rywal same wypełniają wolne miejsce zamiast odstępu.
+	_spacer.visible = not (_faction_alert.visible or _rival_victory.visible)
```

Całą funkcję `_refresh_hegemony` z komentarzem nad nią zastąp:

```gdscript
# Spec 23 etap 3c: najbliższe zwycięstwo rywala i gracza; reszta w podpowiedzi.
# Warunki i liczby pochodzą z VictoryManager.
func _refresh_victory_progress(player: Religion) -> void:
	var entries := VictoryManager.new().victory_progress_list(state)
	var rival: Dictionary = {}
	var own: Dictionary = {}
	for entry: Dictionary in entries:	# od najbliższej wygranej
		if entry["religion_id"] == player.id:
			if own.is_empty():
				own = entry
		elif rival.is_empty():
			rival = entry
	_rival_victory.visible = not rival.is_empty()
	if not rival.is_empty():
		# Liczba na początku, bo długa nazwa jest przycinana od końca.
		_rival_victory.text = "👑 Za %s wygra: %s" % [
			UIConstants.turns_text(rival["turns_left"]), state.get_religion(rival["religion_id"]).display_name]
	_own_victory.visible = not own.is_empty()
	if not own.is_empty():
		_own_victory.text = "👑 Za %s wygrasz" % UIConstants.turns_text(own["turns_left"])
	var tooltip := _victory_tooltip(entries, player)
	_rival_victory.tooltip_text = tooltip
	_own_victory.tooltip_text = tooltip

func _victory_tooltip(entries: Array[Dictionary], player: Religion) -> String:
	var lines: Array[String] = ["Kto wygra, jeśli utrzyma warunek:"]
	for entry: Dictionary in entries:
		var who: String = "Ty" if entry["religion_id"] == player.id \
				else state.get_religion(entry["religion_id"]).display_name
		var grace: String = " (okres ochronny po schizmie)" if entry["in_grace"] else ""
		lines.append("• %s: %s %d/%d, za %s%s" % [who, GameOverDialog.reason_name(entry["reason"]),
			entry["turns"], entry["required"], UIConstants.turns_text(entry["turns_left"]), grace])
		lines.append("   Warunek: %s." % entry["rule"])
	lines.append("Utrata warunku zeruje licznik.")
	return "\n".join(lines)
```

- [ ] **Step 4:** `grep -rn "HegemonyLabel\|_refresh_hegemony" scripts scenes tests` — brak trafień. `TEST` — oczekiwane PASS, 74 / 1043 (niesprawdzone).
- [ ] **Step 5:** `git add scenes/ui/Header.tscn scripts/ui/Header.gd scripts/ui/UIConstants.gd scripts/ui/dialogs/GameOverDialog.gd tests/ui/test_header.gd`, commit `feat: postęp wszystkich zwycięstw w nagłówku (spec 23)`.

## Chunk 2: Rewanż, okno, dokumentacja

### Task 3: Rewanż mówi, dlaczego jest zablokowany

Dziś przycisk pokazuje się tylko wtedy, gdy Rewanż można wypowiedzieć, a ramka zależy od samej urazy. Po zmianie aktywna uraza pokazuje **oba**, a `WarManager.declare_block_reason(gracz, cel, "rewanz", stan)` decyduje o reszcie.

Fakty z kodu:

- `interdict_grievance_until` jest wyłączne: interdykt w turze T daje `T + 10`, a Rewanż działa w turach T+1…T+9 (9 tur). Ostatnia tura to `until − 1`; obecny tekst „do tury %d” zawyża ją o 1.
- Klęska zostawia zmęczenie co najmniej 90, a blokada trwa od 81 w górę. Spadek to 1 na turę pokoju, więc blokada trwa co najmniej 10 tur (przy zmęczeniu 100: 20). Uraza powstała w chwili klęski w całości mieści się w blokadzie, dlatego ramka mówi, że wygaśnie mimo blokady.
- Rewanż kosztuje 10 prestiżu, nie 20 (`declare_cost`).
- `no_casus_belli` przy aktywnej urazie znaczy tylko jedno: Synkretyzm nie jest poniżej `GRIEVANCE_EKSKLUZYWIZM_THRESHOLD` (30). Dotyczy to też islamu na starcie, bo ma dokładnie 30.
- `game_over` silnik zwraca zarówno po końcu gry, jak i po klęsce gracza, więc wtedy tekst daje `_closed_text()`. Pokazuje go już `%ClosedLabel`, dlatego osobny powód pod przyciskami jest ukryty.

`_request_confirm` nie potrzebuje własnego strażnika: nieaktywny przycisk nie emituje kliknięcia, a `declare_war` sprawdza tę samą bramkę.

**Files:**
- Modify: `scenes/ui/world/ActionPanel.tscn`
- Modify: `scripts/ui/world/ActionPanel.gd`
- Modify: `scripts/ui/map/ProvinceActions.gd`
- Test: `tests/ui/test_action_panel.gd`
- Test: `tests/ui/test_world_tab_integration.gd`

- [ ] **Step 1: testy**

W `tests/ui/test_action_panel.gd` na końcu `test_rewanz_visible_when_grievance_active` dopisz:

```gdscript
	assert_false(p.get_node("%RewanzButton").disabled)
```

Na końcu tego samego pliku (5 testów):

```gdscript
# --- Rewanż: ramka, przycisk i powód z jednej bramki (spec 23 etap 3c) ---

const RIVAL := "western_christianity"

# Aktywna uraza i wszystkie warunki Rewanżu spełnione.
func _grievance_state() -> Node:
	var state := _make_state()
	add_child_autofree(state)
	var player: Religion = state.get_player_religion()
	player.prestige = 100
	player.axes["C"] = DiplomacyManager.GRIEVANCE_EKSKLUZYWIZM_THRESHOLD - 1.0
	player.interdict_grievance_from_id = RIVAL
	player.interdict_grievance_until = state.current_turn + 5
	return state

func _block_rewanz(state: Node, reason: String) -> void:
	var player: Religion = state.get_player_religion()
	match reason:
		"attacker_exhausted":
			player.war_weariness = WarManager.WEARINESS_FORCED_PEACE
		"defender_exhausted":
			state.get_religion(RIVAL).war_weariness = WarManager.WEARINESS_FORCED_PEACE
		"alliance":
			DiplomacyManager.new().get_or_create_relation(state, player.id, RIVAL).alliance_active = true
		"vassal":
			state.get_religion(RIVAL).suzerain_id = player.id
		"coalition":
			var coalition: Coalition = CoalitionScript.new()
			coalition.target_id = "zoroastrianism"
			coalition.members = [player.id, RIVAL]
			state.active_coalitions.append(coalition)
		"at_war":
			var war := War.new()
			war.attacker_id = RIVAL
			war.defender_id = player.id
			state.active_wars.append(war)
		"prestige":
			player.prestige = WarManager.new().declare_cost("rewanz") - 1
		"no_casus_belli":
			player.axes["C"] = DiplomacyManager.GRIEVANCE_EKSKLUZYWIZM_THRESHOLD

func test_blocked_rewanz_shows_a_disabled_button_and_the_reason() -> void:
	for reason: String in ["attacker_exhausted", "defender_exhausted", "alliance", "vassal", "coalition",
			"at_war", "prestige", "no_casus_belli"]:
		var state := _grievance_state()
		_block_rewanz(state, reason)
		assert_eq(WarManager.new().declare_block_reason("islam", RIVAL, "rewanz", state), reason, "test ma sens")
		var p := await _instance(state, RIVAL)
		var button: Button = p.get_node("%RewanzButton")
		var label: Label = p.get_node("%RewanzReasonLabel")
		assert_true(button.visible, reason)
		assert_true(button.disabled, reason)
		assert_true(label.visible, reason)
		assert_eq(button.tooltip_text, label.text, reason)
		if reason == "no_casus_belli":
			var limit := int(DiplomacyManager.GRIEVANCE_EKSKLUZYWIZM_THRESHOLD)
			assert_eq(label.text, "Rewanż wymaga Ekskluzywizmu powyżej %d (Synkretyzm poniżej %d)." % [100 - limit, limit])
		else:
			assert_eq(label.text, ProvinceActions.DECLARE_BLOCK_TEXTS.get(reason, "brak wspólnego tekstu"), reason)
			assert_eq(label.text, ProvinceActions.declare_block_text(reason), reason)
		var box: String = p.get_node("%GrievanceLabel").text
		assert_true(p.get_node("%GrievanceBox").visible, reason)
		assert_string_contains(box, "Rewanż jest zablokowany")
		assert_string_contains(box, "Uraza wygasa po turze %d, nawet jeśli blokada potrwa dłużej." % (state.current_turn + 4))
		assert_false(box.contains("jest dostępny"), reason)

func test_rewanz_is_available_with_exactly_its_cost() -> void:
	var state := _grievance_state()
	state.get_player_religion().prestige = WarManager.new().declare_cost("rewanz")
	var p := await _instance(state, RIVAL)
	assert_true(p.get_node("%RewanzButton").visible)
	assert_false(p.get_node("%RewanzButton").disabled)
	assert_eq(p.get_node("%RewanzButton").tooltip_text, "")
	assert_false(p.get_node("%RewanzReasonLabel").visible)
	assert_string_contains(p.get_node("%GrievanceLabel").text,
		"Rewanż jest dostępny. Ostatnia tura na Rewanż: %d." % (state.current_turn + 4))

func test_rewanz_disappears_right_after_the_announced_last_turn() -> void:
	var state := _grievance_state()
	var last_turn: int = state.get_player_religion().interdict_grievance_until - 1
	var p := await _instance(state, RIVAL)
	state.current_turn = last_turn
	p.refresh()
	assert_false(p.get_node("%RewanzButton").disabled)
	assert_string_contains(p.get_node("%GrievanceLabel").text, "Ostatnia tura na Rewanż: %d." % last_turn)
	state.current_turn = last_turn + 1
	p.refresh()
	for node_name: String in ["%RewanzButton", "%GrievanceBox", "%RewanzReasonLabel"]:
		assert_false(p.get_node(node_name).visible, node_name)

# Klęska i interdykt w tej samej turze: blokada wyczerpania trwa dłużej niż całe okno Rewanżu.
func test_exhaustion_after_a_defeat_outlasts_the_grievance() -> void:
	var state := _grievance_state()
	var player: Religion = state.get_player_religion()
	player.war_weariness = WarManager.WEARINESS_FORCED_PEACE
	state.get_religion(RIVAL).prestige = 100
	assert_true(DiplomacyManager.new().proclaim_interdict(state, RIVAL, player.id))
	var p := await _instance(state, RIVAL)
	var turns := TurnManager.new()
	var blocked_turns := 0
	turns.process_turn(state)
	p.refresh()
	while p.get_node("%RewanzButton").visible and blocked_turns < 50:
		assert_true(p.get_node("%RewanzButton").disabled, "tura %d" % state.current_turn)
		blocked_turns += 1
		turns.process_turn(state)
		p.refresh()
	assert_eq(blocked_turns, DiplomacyManager.GRIEVANCE_WINDOW_TURNS - 1)
	assert_false(p.get_node("%GrievanceBox").visible)

func test_closed_game_does_not_announce_rewanz() -> void:
	for reason: String in ["defeated", "game_over"]:
		var state := _grievance_state()
		_close(state, reason)
		var p := await _instance(state, RIVAL)
		assert_true(p.get_node("%RewanzButton").disabled, reason)
		assert_false(p.get_node("%RewanzReasonLabel").visible, reason + ": powód podaje już ClosedLabel")
		assert_false(p.get_node("%GrievanceLabel").text.contains("jest dostępny"), reason)
```

Na końcu `tests/ui/test_world_tab_integration.gd` (1 test):

```gdscript
# Najdłuższy powód blokady i ramka zawijają się zamiast poszerzać panel.
func test_blocked_rewanz_fits_the_panel_at_1280x720():
	var state := _make_state()
	add_child_autofree(state)
	var shell := await _shell(state)
	shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
	shell.size = Vector2(1280, 720)
	var world: WorldTab = shell.get_node("%WorldTab")
	world._on_religion_selected("western_christianity")
	var panel: ActionPanel = world.get_node("%ActionPanel")
	await get_tree().process_frame
	await get_tree().process_frame
	var width := panel.size.x
	var player: Religion = state.get_player_religion()
	player.axes["C"] = 20.0
	player.war_weariness = WarManager.WEARINESS_FORCED_PEACE
	player.interdict_grievance_from_id = "western_christianity"
	player.interdict_grievance_until = state.current_turn + 5
	shell.refresh()
	await get_tree().process_frame
	await get_tree().process_frame
	# Mniej wolno: przy dłuższej treści może dojść pionowy pasek przewijania.
	assert_lte(panel.size.x, width, "panel się nie poszerza")
	for node_name: String in ["%RewanzReasonLabel", "%GrievanceBox", "%RewanzButton"]:
		var control: Control = panel.get_node(node_name)
		assert_true(control.is_visible_in_tree(), node_name)
		assert_lte(control.get_global_rect().end.x, shell.global_position.x + 1280.0, node_name)
```

- [ ] **Step 2:** `TEST` — `tests/ui/test_action_panel.gd` się nie parsuje (brak `ProvinceActions.declare_block_text`), więc skryptów jest o 1 mniej, a nowy test integracyjny FAIL (`%RewanzReasonLabel` nie istnieje).
- [ ] **Step 3: implementacja**

`scripts/ui/map/ProvinceActions.gd`:

```diff
 const DECLARE_BLOCK_TEXTS: Dictionary = {
+	"at_war": "Już prowadzicie ze sobą wojnę.",
 	"prestige": "Za mało prestiżu, by wypowiedzieć wojnę.",
```

Przed `_declare_block_text` wstaw:

```gdscript
# Powód z WarManager.declare_block_reason; wspólny z Rewanżem w zakładce Świat.
static func declare_block_text(reason: String) -> String:
	return "" if reason == "" else DECLARE_BLOCK_TEXTS.get(reason, "Niedostępne.")
```

W `_declare_block_text`:

```diff
-	return DECLARE_BLOCK_TEXTS.get(
-		wm.declare_block_reason(player.id, target.id, WarManager.BORDER_DISPUTE_CB, state), "Niedostępne.")
+	return declare_block_text(
+		wm.declare_block_reason(player.id, target.id, WarManager.BORDER_DISPUTE_CB, state))
```

`scenes/ui/world/ActionPanel.tscn`:

```diff
 [node name="GrievanceLabel" type="Label" parent="IndicatorsHBox/LeftCol/GrievanceBox"]
 unique_name_in_owner = true
-text = "Grievance"
+autowrap_mode = 3
+text = "Uraza"
```

```diff
 text = "⚔ Rewanż"
 
+[node name="RewanzReasonLabel" type="Label" parent="IndicatorsHBox/RightCol"]
+unique_name_in_owner = true
+visible = false
+autowrap_mode = 3
+theme_type_variation = &"Caption"
+
 [node name="PickerContainer" type="VBoxContainer" parent="."]
```

`scripts/ui/world/ActionPanel.gd`:

```diff
 @onready var _rewanz_btn: Button = %RewanzButton
+@onready var _rewanz_reason: Label = %RewanzReasonLabel
```

W `refresh`:

```diff
-	_refresh_grievance(player, target)
+	_refresh_rewanz(player, target)
```

Całą funkcję `_refresh_grievance` zastąp:

```gdscript
# Uraza po interdykcie pokazuje ramkę i przycisk; resztę rozstrzyga WarManager.declare_block_reason.
func _refresh_rewanz(player: Religion, target: Religion) -> void:
	var active: bool = player.interdict_grievance_from_id == target.id \
			and player.interdict_grievance_until > state.current_turn
	var blocked := _rewanz_block_text(player, target) if active else ""
	_grievance_box.visible = active
	_rewanz_btn.visible = active
	_rewanz_btn.disabled = blocked != ""
	_rewanz_btn.tooltip_text = blocked
	_rewanz_reason.text = blocked
	# Po klęsce i końcu gry powód stoi już w %ClosedLabel.
	_rewanz_reason.visible = blocked != "" and not _is_closed()
	if not active:
		return
	var last_turn := player.interdict_grievance_until - 1	# granica jest wyłączna
	# Blokada wyczerpania bywa dłuższa niż okno urazy, więc tekst nie obiecuje, że Rewanż wróci.
	var status := "Rewanż jest dostępny. Ostatnia tura na Rewanż: %d." if blocked == "" \
			else "Rewanż jest zablokowany. Uraza wygasa po turze %d, nawet jeśli blokada potrwa dłużej."
	_grievance_label.text = "⚠ Uraza po interdykcie: %s\n%s" % [target.display_name, status % last_turn]

# "" = Rewanż dostępny. Wołać tylko przy aktywnej urazie.
func _rewanz_block_text(player: Religion, target: Religion) -> String:
	var closed := _closed_text()
	if closed != "":
		return closed
	var reason := WarManager.new().declare_block_reason(player.id, target.id, "rewanz", state)
	# Uraza jest aktywna, więc brakuje tylko Ekskluzywizmu.
	if reason == "no_casus_belli":
		var limit := int(DiplomacyManager.GRIEVANCE_EKSKLUZYWIZM_THRESHOLD)
		return "Rewanż wymaga Ekskluzywizmu powyżej %d (Synkretyzm poniżej %d)." % [100 - limit, limit]
	return ProvinceActions.declare_block_text(reason)
```

W `_refresh_buttons` usuń trzy ostatnie linie, a potem całą funkcję `_rewanz_available`:

```diff
-	_rewanz_btn.visible = _rewanz_available(player, target)
-	_rewanz_btn.disabled = false
-	_rewanz_btn.tooltip_text = ""
```

```diff
-func _rewanz_available(player: Religion, target: Religion) -> bool:
-	var wm := WarManager.new()
-	return "rewanz" in wm.declarable_casus_belli(player, target, state)
-
```

W `_hide_all`:

```diff
 	_grievance_box.visible = false
+	_rewanz_reason.visible = false
 	_coalition_box.visible = false
```

- [ ] **Step 4:** `grep -rn "Grievance:\|_rewanz_available\|_refresh_grievance" scripts tests` — brak trafień. `TEST` — oczekiwane PASS, 74 / 1049 (niesprawdzone).
- [ ] **Step 5:** `git add scenes/ui/world/ActionPanel.tscn scripts/ui/world/ActionPanel.gd scripts/ui/map/ProvinceActions.gd tests/ui/test_action_panel.gd tests/ui/test_world_tab_integration.gd`, commit `fix: zablokowany Rewanż pokazuje powód (spec 23)`.

### Task 4: prawdziwe okno i dokumentacja

**Files:**
- Modify: `docs/superpowers/specs/23-playable-core-design.md`
- Modify: `CLAUDE.md`

- [ ] **Step 1:** `TEST` — PASS. Zapisz faktyczną liczbę skryptów i testów; oczekiwane 74 / 1049 (niesprawdzone).
- [ ] **Step 2: skrypt okna.** Zapisz jako `/tmp/s3c-window.gd`:

```gdscript
extends SceneTree

# Prawdziwe okno, etap 3c. Argumenty po "--": KATALOG_ZRZUTÓW header | win | rewanz.
var out := ""
var scenario := ""
var gs: Node
var shell: Node
var failures := 0
var finished := false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	scenario = args[1]
	_run()

func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > 240000:
		print("WATCHDOG")
		quit(3)
	return false

func _run() -> void:
	match scenario:
		"header":
			await _start("eastern_christianity")
			await _header()
		"win":
			await _start("eastern_christianity")
			await _win()
		"rewanz":
			await _start("islam")
			await _rewanz()
	print("KONIEC ", scenario, " doszedł=", finished, " błędy=", failures)
	quit(0 if finished and failures == 0 else 1)

func _frames(n: int = 4) -> void:
	for i in n:
		await process_frame

func _expect(ok: bool, what: String) -> void:
	print("OK " if ok else "BŁĄD ", what)
	if not ok:
		failures += 1

func _shot(name: String) -> void:
	await _frames(6)
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out)
	root.get_texture().get_image().save_png(out.path_join(scenario + "-" + name + ".png"))

func _center(control: Control) -> Vector2:
	return control.get_global_transform_with_canvas() * (control.size / 2.0)

func _move(p: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = p
	motion.global_position = p
	root.push_input(motion, true)

func _mouse(p: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = p
	event.global_position = p
	root.push_input(event, true)

func _reveal(control: Control) -> void:
	var node := control.get_parent()
	while node != null and not node is ScrollContainer:
		node = node.get_parent()
	if node != null:
		(node as ScrollContainer).ensure_control_visible(control)
		await _frames()

# Prawdziwe kliknięcie; zasłonięty albo ucięty przycisk nie dostanie zdarzenia.
func _click(button: BaseButton) -> void:
	await _reveal(button)
	var hit := [false]
	var mark := func() -> void: hit[0] = true
	button.pressed.connect(mark)
	var p := _center(button)
	_move(p)
	await _frames(2)
	_mouse(p, true)
	await _frames(1)
	_mouse(p, false)
	await _frames()
	if not hit[0]:
		_expect(false, "klik w %s" % button.name)
	if is_instance_valid(button) and button.pressed.is_connected(mark):
		button.pressed.disconnect(mark)

func _start(player_id: String) -> void:
	await _frames()
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await _frames(10)
	gs = root.get_node("GameState")
	change_scene_to_file("res://scenes/Main.tscn")
	await _frames(8)
	# Bez typów StartMenu/MainShell: odwołują się do autoloadu, którego kompilacja skryptu -s nie widzi.
	var menu: Control = current_scene.get_node("StartMenu")
	for card: Button in menu.get_node("%ReligionGrid").get_children():
		if card.get_meta("religion_id") == player_id:
			await _click(card)
	await _click(menu.get_node("%StartButton"))
	await _frames(10)
	shell = current_scene
	print("okno=", root.get_visible_rect(), " gracz=", gs.player_religion_id)

func _head(node_name: String) -> Control:
	return shell.get_node("%Header").get_node(node_name)

func _in_window(control: Control, what: String) -> void:
	_expect(control.is_visible_in_tree() and root.get_visible_rect().encloses(control.get_global_rect()), what)

# STAN WYMUSZONY: napięcie frakcji, wojna i liczniki są ustawione ręcznie; klikanie jest prawdziwe.
func _header() -> void:
	var player: Religion = gs.get_player_religion()
	var faction: Faction = player.get_faction("cesarze_teologowie")
	faction.influence = 0.4
	faction.tension = 90.0
	faction.turns_in_phase3 = 1
	player.prestige = 1170
	gs.current_turn = 120
	_expect(WarManager.new().declare_war(player.id, "slavic_paganism", "border_dispute", gs) != null, "wojna")
	gs.victory_progress = {
		player.id: {"prestige_hegemony_turns": 3, "holy_land_turns": 1},
		"western_christianity": {"holy_land_turns": 1},
		"zoroastrianism": {"zoroastrianism_renaissance_turns": 1},
	}
	shell.refresh()
	await _frames()
	for node_name: String in ["%FactionAlertLabel", "%RivalVictoryLabel", "%OwnVictoryLabel", "%EndTurnButton"]:
		_in_window(_head(node_name), node_name + " w oknie")
	print(_head("%FactionAlertLabel").text, " | ", _head("%RivalVictoryLabel").text, " | ", _head("%OwnVictoryLabel").text)
	await _shot("1-all-alerts")
	_move(_center(_head("%RivalVictoryLabel")))
	await create_timer(1.5).timeout
	await _shot("2-tooltip")
	var turn: int = gs.current_turn
	await _click(_head("%EndTurnButton"))
	_expect(gs.current_turn == turn + 1, "Zakończ turę działa")
	finished = true

# STAN WYMUSZONY: tylko prestiż gracza; licznik i wygraną robi silnik po prawdziwych kliknięciach.
func _win() -> void:
	gs.get_player_religion().prestige = 100000
	await _click(_head("%EndTurnButton"))
	var predicted := 0
	for left in range(VictoryManager.PRESTIGE_HEGEMONY_TURNS_REQUIRED - 1, 0, -1):
		var expected := "👑 Za %s wygrasz" % UIConstants.turns_text(left)
		_expect(_head("%OwnVictoryLabel").text == expected, "tura %d: %s" % [gs.current_turn, expected])
		if predicted == 0:
			predicted = gs.current_turn + left
			await _shot("1-countdown")
		if left == 1:
			await _shot("2-last-turn")
		await _click(_head("%EndTurnButton"))
	_expect(gs.game_outcome != null and gs.game_outcome.end_turn == predicted, "wygrana w turze %d" % predicted)
	_expect(not _head("%OwnVictoryLabel").visible, "postęp znika po końcu gry")
	await _shot("3-outcome")
	finished = true

# STAN WYMUSZONY: NPC nie rzuca dziś interdyktów, więc interdykt, Ekskluzywizm i zmęczenie są ustawione ręcznie.
func _rewanz() -> void:
	var player: Religion = gs.get_player_religion()
	player.axes["C"] = 20.0
	player.prestige = 100
	player.war_weariness = WarManager.WEARINESS_FORCED_PEACE
	gs.get_religion("western_christianity").prestige = 100
	_expect(DiplomacyManager.new().proclaim_interdict(gs, "western_christianity", player.id), "interdykt")
	await _click(shell.get_node("%TabBar").get_node("%WorldButton"))
	shell.get_node("%WorldTab").preselect_religion("western_christianity")
	shell.refresh()
	await _frames()
	var panel: Control = shell.get_node("%WorldTab").get_node("%ActionPanel")
	var button: Button = panel.get_node("%RewanzButton")
	_expect(button.is_visible_in_tree() and button.disabled, "Rewanż nieaktywny")
	await _reveal(panel.get_node("%RewanzReasonLabel"))
	_in_window(panel.get_node("%RewanzReasonLabel"), "powód: " + panel.get_node("%RewanzReasonLabel").text)
	print(panel.get_node("%GrievanceLabel").text)
	await _shot("1-blocked")
	player.war_weariness = 0.0
	shell.refresh()
	await _frames()
	_expect(not button.disabled and not panel.get_node("%RewanzReasonLabel").visible, "Rewanż dostępny")
	print(panel.get_node("%GrievanceLabel").text)
	await _shot("2-available")
	await _click(button)
	_expect(panel.get_node("%ConfirmDialog").visible, "okienko potwierdzenia")
	await _shot("3-confirm")
	finished = true
```

- [ ] **Step 3: okno.** Uruchom kolejno w tle, z wyjściem do pliku, **bez** `--headless`:
  - `godot --path . -s /tmp/s3c-window.gd -- "$PWD/cmux-assets/spec-23-stage-3c" header`
  - `godot --path . -s /tmp/s3c-window.gd -- "$PWD/cmux-assets/spec-23-stage-3c" win`
  - `godot --path . -s /tmp/s3c-window.gd -- "$PWD/cmux-assets/spec-23-stage-3c" rewanz`

  Oczekiwane: `okno=[P: (0.0, 0.0), S: (1280.0, 720.0)]`, `KONIEC … doszedł=true błędy=0`, brak `SCRIPT ERROR` i `WATCHDOG`. Skryptu nie uruchamiano; przy błędzie najpierw sprawdź sam skrypt.

  Obejrzyj 8 zrzutów: `header-1-all-alerts`, `header-2-tooltip`, `win-1-countdown`, `win-2-last-turn`, `win-3-outcome`, `rewanz-1-blocked`, `rewanz-2-available`, `rewanz-3-confirm`. Sprawdź: trzy napisy w jednym wierszu, własny i rywala nieucięte, „Zakończ turę” w całości; podpowiedź widoczna i mieszcząca się w oknie (jeśli nie ma jej na zrzucie, sprawdź ją ręcznie i napisz to w raporcie); powód i ramka zawinięte. Błąd wyglądu naprawiaj osobnym cyklem test → poprawka → commit. Zrzutów nie commituj.
- [ ] **Step 4: spec.** W `docs/superpowers/specs/23-playable-core-design.md`:
  1. W „Etap 2b” zastąp punkt „Postęp hegemonii prestiżu w nagłówku: …” zdaniem: „Postęp hegemonii prestiżu w nagłówku; od etapu 3c nagłówek pokazuje wszystkie liczniki zwycięstw (patrz niżej).”
  2. W „Zauważone w UI etapu 3” usuń punkt „Tekst o urazie (Rewanż) widać także wtedy, gdy przycisk jest ukryty.”
  3. W „Etap 3b”, „Decyzje otwarte”, na początku obu punktów (liczniki w UI, Rewanż wyczerpanego gracza) dopisz „**Rozstrzygnięte, wdrożone w etapie 3c.**”.
  4. Przed „## Etap 4” wstaw:

```markdown
## Etap 3c: widoczne liczniki zwycięstw i Rewanż

- **Postęp do zwycięstwa:** nagłówek pokazuje najbliższą wygraną rywala („👑 Za 3 tury wygra: <nazwa>”, ostrzegawczo) i własną („👑 Za 12 tur wygrasz”). Podpowiedź wymienia wszystkie rozpoczęte liczniki z `N/M`, liczbą tur i warunkiem.
- Obejmuje wszystkie zwycięstwa z licznikiem: dominację (3 tury), hegemonię prestiżu (10), Przyjęcie Islamu (15), Świętą Ziemię, Renesans, Cytadelę i Gaje (po 20) oraz Dharmiczną Trwałość (50; Hinduizmu nie ma w grze). Źródłem jest `VictoryManager.victory_progress_list`; UI nie zna warunków ani progów.
- Liczba tur to liczba kliknięć „Zakończ turę” do wygranej, jeśli warunek się utrzyma. Uwzględnia okres łaski po schizmie. Religie pokonane i odliczania dłuższe niż limit 200 tur są pomijane, a po końcu gry postęp znika.
- **Rewanż:** aktywna uraza zawsze pokazuje ramkę i przycisk. Dostępność i powód wynikają z `WarManager.declare_block_reason`, a teksty są wspólne z panelem prowincji. Przy blokadzie przycisk jest nieaktywny z widocznym powodem, a ramka podaje ostatnią turę urazy i nie obiecuje, że Rewanż wróci.

### Decyzje otwarte

- **Rewanż jest dziś nieosiągalny dla gracza:** urazę ustawia tylko `DiplomacyManager.proclaim_interdict`, a w grze woła go wyłącznie gracz (`ActionPanel`). NPC nie rzuca interdyktów.
- **Okno Rewanżu a wyczerpanie:** okno trwa 9 tur, blokada po klęsce co najmniej 10 (do 20), więc uraza z chwili klęski zawsze przepada.
- **Zwycięstwa bez licznika** nie mają zapowiedzi: Pełen Kalifat (islam), Pentarchia (chrześcijaństwo wschodnie) i Reformacja Apostolska (chrześcijaństwo zachodnie) padają w turze spełnienia warunku.
- **Liczniki porażki** (eliminacja 5 tur, totalna schizma 2, wasalstwo 20) nie są widoczne w UI.
```

  5. W „Plany” dopisz `dla 3c: docs/superpowers/plans/23-playable-core-stage-3c.md` (w odwrotnych apostrofach jak pozostałe).
- [ ] **Step 5: `CLAUDE.md`.** Zmień `currently 1032 tests` na liczbę ze Stepu 1. Na końcu akapitu „Spec 23” dopisz:

  > Etap 3c: postęp zwycięstw w nagłówku pochodzi z `VictoryManager.victory_progress_list` (tabela `VICTORY_COUNTERS`; nowy licznik trzeba do niej dopisać); teksty blokad wojny są wspólne w `ProvinceActions.declare_block_text`.
- [ ] **Step 6:** `TEST` — PASS, liczba jak w Stepie 1. `git add CLAUDE.md docs/superpowers/specs/23-playable-core-design.md`, commit `docs: etap 3c w specu i CLAUDE.md (spec 23)`.
- [ ] **Step 7:** zgłoś użytkownikowi ścieżki zrzutów, faktyczną liczbę testów, odstępstwa od planu i cztery decyzje otwarte ze specu, zaczynając od nieosiągalnego Rewanżu.
