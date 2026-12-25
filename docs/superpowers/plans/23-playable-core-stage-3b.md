# Etap 3b: poprawki po wojnie gracza — plan wdrożenia

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Zwycięstwa po jednej aneksji wymagają 20 tur utrzymania, Koptowie muszą coś obronić albo zdobyć, wyczerpany gracz nie wypowiada wojen, a okienko klęski nie pokazuje pustego rankingu.

**Architecture:** Nowe warunki trwałości to dwa kolejne liczniki w `VictoryManager.update_counters`; ewaluatory czytają tylko licznik. Flaga Słowian `groves_secured` staje się wspólną `homeland_secured` i bramkuje także licznik cytadeli. Wyczerpanie atakującego sprawdza `WarManager.declare_block_reason`, wspólne dla gracza, NPC i UI.

**Tech Stack:** Godot 4.6 (lokalnie 4.8), GDScript 2.0, GUT.

**Spec:** `docs/superpowers/specs/23-playable-core-design.md`, sekcja „Etap 3b”.

## Zasady

- Identyfikatory w kodzie po angielsku (bez polskich słów, także w transliteracji). Istniejących ID nie zmieniaj. Teksty UI i komentarze po polsku.
- Wcięcia tabulatorami. Węzły przez `%Name`.
- Bloki `diff` są względem stanu po poprzednim zadaniu: `-` usuń, `+` dodaj, reszta to kontekst. Blok „nowy plik” to cała treść.
- Komenda testów (poniżej `TEST`), około 20 s:
  `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`
- Po dodaniu nowego pliku `.gd` uruchom `godot --headless --path . --import` i commituj też jego `.uid`.
- Plik testów, który się nie parsuje, GUT po cichu pomija i kończy z „All tests passed!”. Dlatego zawsze porównuj liczbę skryptów i testów, nie sam komunikat.
- Stan wyjściowy: 72 skrypty / 1022 testy, PASS. Po zadaniach (skrypty / testy): Task 1: 72 / 1025, Task 2: 72 / 1025, Task 3: 73 / 1029, Task 4: 73 / 1031, Task 5: 73 / 1032, Task 6 bez zmian. Liczby pochodzą z odtworzenia tego planu na kopii repo.
- `tests/engine/test_full_game.gd` ma przechodzić **bez zmian** po każdym zadaniu. Jeśli padnie, zatrzymaj się i zgłoś.
- `cmux-assets/` jest nieśledzone: nigdy `git add -A`.
- Polecenia na pierwszym planie giną po 120 s; skrypty okna (Task 6) uruchamiaj w tle z wyjściem do pliku.
- Do commitów dodawaj linię `Co-Authored-By` według instrukcji sesji, która je tworzy.
- Poza zakresem: strojenie progów, `is_exhausted` a równoległe wojny, limit Soboru Pokojowego, pokazywanie nowych liczników w UI (decyzje otwarte w specu).

---

## Chunk 1: silnik

### Task 0: plan i spec w repo

- [ ] **Step 1:** `git status --short` — zmieniony spec i nowy plan (plus nieśledzone `cmux-assets/`). Jeśli oba pliki są już w historii, pomiń to zadanie.
- [ ] **Step 2:** `git add docs/superpowers/specs/23-playable-core-design.md docs/superpowers/plans/23-playable-core-stage-3b.md`, commit `docs: plan etapu 3b (spec 23)`. Task 6 commituje potem tylko późniejsze zmiany specu.

### Task 1: Święta Ziemia i Renesans Saszański przez 20 tur

Oba warunki rozstrzygały grę w turze aneksji. Teraz `update_counters` liczy kolejne tury, a utrata warunku zeruje licznik. `VictoryManager.check` sam wywołuje `update_counters`, więc w testach jedno `check` to jedna tura; nie łącz obu w pętli.

`_ensure_progress_entry` dziś nie uzupełnia brakujących kluczy: gdy wpis religii istnieje, zostawia go bez zmian. Test, który ręcznie buduje `victory_progress` bez nowego licznika, dostałby błąd przy `+= 1`. `merge` dodaje brakujące klucze i nie nadpisuje istniejących.

Istniejące testy, które padają po samej zmianie silnika (sprawdzone uruchomieniem):

- `tests/engine/test_victory_manager_universal.gd`: `test_holy_land_returns_reason_when_all_own_holy_sites_plus_one_foreign`
- `tests/engine/test_victory_manager_unique.gd`: `test_zoroastrianism_renaissance_requires_persepolis_and_3_provinces`

Sześć innych zostałoby zielonych, ale przestałoby cokolwiek sprawdzać, bo bez licznika ewaluator zawsze zwraca `""`: `test_holy_land_blocked_when_no_own_holy_sites`, `…_when_own_holy_site_lost`, `…_without_foreign_holy_site` (universal) oraz `test_zoroastrianism_renaissance_blocked_without_persepolis`, `…_with_only_2_provinces`, `…_does_not_crash_when_persepolis_missing` (unique). Ten krok przepisuje je na licznik.

**Files:**
- Modify: `scripts/engine/VictoryManager.gd`
- Test: `tests/engine/test_victory_manager_constants.gd`
- Test: `tests/engine/test_victory_manager_unique.gd`
- Test: `tests/engine/test_victory_manager_universal.gd`

- [ ] **Step 1: testy**

`tests/engine/test_victory_manager_constants.gd`:

```diff
@@ -13,4 +13,5 @@ func test_universal_constants_exist():
 	assert_eq(VictoryManager.VASSAL_DEFEAT_TURNS_REQUIRED, 20)
 	assert_eq(VictoryManager.SCHISM_GRACE_TURNS, 10)
+	assert_eq(VictoryManager.HOLY_LAND_TURNS_REQUIRED, 20)
 
 func test_unique_constants_exist():
@@ -20,4 +21,5 @@ func test_unique_constants_exist():
 	assert_eq(VictoryManager.ZOROASTRIANISM_PROVINCES_REQUIRED, 3)
 	assert_eq(VictoryManager.ZOROASTRIANISM_PERSEPOLIS_ID, "persepolis")
+	assert_eq(VictoryManager.ZOROASTRIANISM_RENAISSANCE_TURNS_REQUIRED, 20)
 	assert_eq(VictoryManager.ISLAM_PROVINCES_REQUIRED, 5)
 	assert_eq(VictoryManager.ISLAM_MEKKA_ID, "mekka")
```

`tests/engine/test_victory_manager_unique.gd`:

```diff
@@ -93,21 +93,45 @@ func test_judaism_return_blocked_with_3_provinces():
 # === Zoroastryzm ===
 
-func test_zoroastrianism_renaissance_requires_persepolis_and_3_provinces():
-	# Zoroastryzm startowo ma persję + persepolis (2 prowincje) — dodajmy trzecią (mezopotamia)
+# Zoroastryzm startowo ma persję + persepolis (2 prowincje); trzecia to mezopotamia.
+func _state_with_renaissance() -> Node:
 	var gs := _make_state()
-	var rel: Religion = gs.get_religion("zoroastrianism")
 	gs.province_graph.get_province("mezopotamia").owner = "zoroastrianism"
-	assert_eq(gs.province_graph.provinces_with_owner("zoroastrianism").size(), 3)
-	assert_eq(gs.province_graph.get_province("persepolis").owner, "zoroastrianism")
-	var vm := VictoryManager.new()
-	assert_eq(vm.evaluate_unique_victory(rel, gs), "zoroastrianism_renaissance")
+	return gs
 
-func test_zoroastrianism_renaissance_blocked_without_persepolis():
-	var gs := _make_state()
-	var rel: Religion = gs.get_religion("zoroastrianism")
+# check() sam wywołuje update_counters, więc jedno wywołanie = jedna tura.
+func _check_turns(gs: Node, turns: int) -> void:
+	for _i in range(turns):
+		VictoryManager.new().check(gs)
+
+func _renaissance_turns(gs: Node) -> int:
+	VictoryManager.new().update_counters(gs)
+	return gs.victory_progress["zoroastrianism"]["zoroastrianism_renaissance_turns"]
+
+func test_zoroastrianism_renaissance_wins_only_after_20_consecutive_turns():
+	var gs := _state_with_renaissance()
+	_check_turns(gs, VictoryManager.ZOROASTRIANISM_RENAISSANCE_TURNS_REQUIRED - 1)
+	assert_null(gs.game_outcome, "19 tur to za mało")
+	_check_turns(gs, 1)
+	assert_not_null(gs.game_outcome)
+	assert_eq(gs.game_outcome.winner_id, "zoroastrianism")
+	assert_eq(gs.game_outcome.reason, "zoroastrianism_renaissance")
+
+func test_losing_the_third_province_resets_the_renaissance_counter():
+	var gs := _state_with_renaissance()
+	_check_turns(gs, VictoryManager.ZOROASTRIANISM_RENAISSANCE_TURNS_REQUIRED - 1)
+	gs.province_graph.get_province("mezopotamia").owner = "islam"
+	_check_turns(gs, 1)
+	assert_eq(gs.victory_progress["zoroastrianism"]["zoroastrianism_renaissance_turns"], 0)
 	gs.province_graph.get_province("mezopotamia").owner = "zoroastrianism"
-	gs.province_graph.get_province("persepolis").owner = "islam"  # utrata persepolis
-	var vm := VictoryManager.new()
-	assert_eq(vm.evaluate_unique_victory(rel, gs), "")
+	_check_turns(gs, VictoryManager.ZOROASTRIANISM_RENAISSANCE_TURNS_REQUIRED - 1)
+	assert_null(gs.game_outcome, "po utracie liczy się od nowa")
+	_check_turns(gs, 1)
+	assert_not_null(gs.game_outcome)
+
+func test_zoroastrianism_renaissance_blocked_without_persepolis():
+	var gs := _state_with_renaissance()
+	gs.province_graph.get_province("armenia").owner = "zoroastrianism"	# nadal 3 prowincje
+	gs.province_graph.get_province("persepolis").owner = "islam"
+	assert_eq(_renaissance_turns(gs), 0)
 
 func test_zoroastrianism_renaissance_blocked_with_only_2_provinces():
@@ -115,9 +139,7 @@ func test_zoroastrianism_renaissance_blocked_with_only_2_provinces():
 	# Test weryfikuje że stan startowy nie spełnia warunku.
 	var gs := _make_state()
-	var rel: Religion = gs.get_religion("zoroastrianism")
 	assert_eq(gs.province_graph.provinces_with_owner("zoroastrianism").size(), 2,
 		"sanity: zoroastryzm startuje z 2 prowincjami (mapa historyczna)")
-	var vm := VictoryManager.new()
-	assert_eq(vm.evaluate_unique_victory(rel, gs), "")
+	assert_eq(_renaissance_turns(gs), 0)
 
 # === Chrześcijaństwo Wschodnie ===
@@ -304,9 +326,8 @@ func test_judaism_return_does_not_crash_when_jerusalem_missing_from_graph():
 
 func test_zoroastrianism_renaissance_does_not_crash_when_persepolis_missing():
-	var gs := _make_state()
-	var rel: Religion = gs.get_religion("zoroastrianism")
+	var gs := _state_with_renaissance()
+	gs.province_graph.get_province("armenia").owner = "zoroastrianism"
 	gs.province_graph._provinces.erase("persepolis")
-	var vm := VictoryManager.new()
-	assert_eq(vm.evaluate_unique_victory(rel, gs), "")
+	assert_eq(_renaissance_turns(gs), 0)
 
 func test_islam_caliphate_does_not_crash_when_mekka_missing():
```

`tests/engine/test_victory_manager_universal.gd`:

```diff
@@ -36,16 +36,48 @@ func test_prestige_hegemony_returns_reason_when_counter_meets_threshold():
 	assert_eq(vm.evaluate_universal_victory(rel, gs), "prestige_hegemony")
 
-func test_holy_land_returns_reason_when_all_own_holy_sites_plus_one_foreign():
-	# Western Christianity ma own holy_sites: ["rzym", "jerozolima"] (fixture).
-	# Startowo zachód kontroluje rzym; jerozolima jest eastern's; konstantynopol jest is_holy_site eastern's.
-	# Aby spełnić warunek: kontrola obu własnych (rzym + jerozolima) + 1 cudzy is_holy_site (konstantynopol).
+# Western Christianity ma own holy_sites: ["rzym", "jerozolima"] (fixture).
+# Startowo zachód kontroluje rzym; jerozolima jest eastern's; konstantynopol jest is_holy_site eastern's.
+# Warunek: kontrola obu własnych (rzym + jerozolima) + 1 cudzy is_holy_site (konstantynopol).
+func _state_with_western_holy_land() -> Node:
 	var gs := _make_state()
-	var rel: Religion = gs.get_religion("western_christianity")
-	gs.province_graph.get_province("jerozolima").owner = "western_christianity"		# własne (z eastern's posiadania)
-	gs.province_graph.get_province("konstantynopol").owner = "western_christianity"	# cudze is_holy_site (NIE na liście zachodu)
-	assert_eq(gs.province_graph.get_province("rzym").owner, "western_christianity",
-		"sanity: rzym jest startowo zachodu")
-	var vm := VictoryManager.new()
-	assert_eq(vm.evaluate_universal_victory(rel, gs), "holy_land")
+	gs.province_graph.get_province("jerozolima").owner = "western_christianity"
+	gs.province_graph.get_province("konstantynopol").owner = "western_christianity"
+	return gs
+
+# check() sam wywołuje update_counters, więc jedno wywołanie = jedna tura.
+func _check_turns(gs: Node, turns: int) -> void:
+	for _i in range(turns):
+		VictoryManager.new().check(gs)
+
+func _holy_land_turns(gs: Node, religion_id: String) -> int:
+	VictoryManager.new().update_counters(gs)
+	return gs.victory_progress[religion_id]["holy_land_turns"]
+
+func test_holy_land_wins_only_after_20_consecutive_turns():
+	var gs := _state_with_western_holy_land()
+	_check_turns(gs, VictoryManager.HOLY_LAND_TURNS_REQUIRED - 1)
+	assert_null(gs.game_outcome, "19 tur to za mało")
+	_check_turns(gs, 1)
+	assert_not_null(gs.game_outcome)
+	assert_eq(gs.game_outcome.winner_id, "western_christianity")
+	assert_eq(gs.game_outcome.reason, "holy_land")
+
+func test_losing_a_holy_site_resets_the_holy_land_counter():
+	var gs := _state_with_western_holy_land()
+	_check_turns(gs, VictoryManager.HOLY_LAND_TURNS_REQUIRED - 1)
+	gs.province_graph.get_province("konstantynopol").owner = "eastern_christianity"
+	_check_turns(gs, 1)
+	assert_eq(gs.victory_progress["western_christianity"]["holy_land_turns"], 0)
+	gs.province_graph.get_province("konstantynopol").owner = "western_christianity"
+	_check_turns(gs, VictoryManager.HOLY_LAND_TURNS_REQUIRED - 1)
+	assert_null(gs.game_outcome, "po utracie liczy się od nowa")
+	_check_turns(gs, 1)
+	assert_not_null(gs.game_outcome)
+
+# Testy budują czasem victory_progress ręcznie, bez nowszych liczników.
+func test_counters_missing_from_a_partial_entry_start_at_zero():
+	var gs := _state_with_western_holy_land()
+	gs.victory_progress["western_christianity"] = {"domination_turns": 0}
+	assert_eq(_holy_land_turns(gs, "western_christianity"), 1)
 
 func test_holy_land_blocked_when_no_own_holy_sites():
@@ -55,25 +87,17 @@ func test_holy_land_blocked_when_no_own_holy_sites():
 	assert_eq(rel.holy_sites.size(), 0)
 	gs.province_graph.get_province("jerozolima").owner = "manichaeism"
-	var vm := VictoryManager.new()
-	assert_ne(vm.evaluate_universal_victory(rel, gs), "holy_land")
+	assert_eq(_holy_land_turns(gs, "manichaeism"), 0)
 
 func test_holy_land_blocked_when_own_holy_site_lost():
 	# Zachód straci rzym (jego własne) — mimo posiadania cudzego (konstantynopol) i jerozolimy → nie wygrywa
-	var gs := _make_state()
-	var rel: Religion = gs.get_religion("western_christianity")
-	gs.province_graph.get_province("rzym").owner = "islam"							# utrata własnego
-	gs.province_graph.get_province("jerozolima").owner = "western_christianity"		# drugie własne kontrolowane
-	gs.province_graph.get_province("konstantynopol").owner = "western_christianity"	# cudze is_holy_site
-	var vm := VictoryManager.new()
-	assert_ne(vm.evaluate_universal_victory(rel, gs), "holy_land")
+	var gs := _state_with_western_holy_land()
+	gs.province_graph.get_province("rzym").owner = "islam"
+	assert_eq(_holy_land_turns(gs, "western_christianity"), 0)
 
 func test_holy_land_blocked_without_foreign_holy_site():
 	# Zachód kontroluje wszystkie własne (rzym + jerozolima), ale żadnego cudzego is_holy_site
-	var gs := _make_state()
-	var rel: Religion = gs.get_religion("western_christianity")
-	gs.province_graph.get_province("jerozolima").owner = "western_christianity"
-	# konstantynopol pozostaje eastern's; brak cudzego is_holy_site pod zachodu kontrolą
-	var vm := VictoryManager.new()
-	assert_ne(vm.evaluate_universal_victory(rel, gs), "holy_land")
+	var gs := _state_with_western_holy_land()
+	gs.province_graph.get_province("konstantynopol").owner = "eastern_christianity"
+	assert_eq(_holy_land_turns(gs, "western_christianity"), 0)
 
 func test_universal_victory_returns_empty_when_nothing_met():
```

- [ ] **Step 2:** `TEST` — FAIL: trzy zmienione pliki się nie parsują (brak stałych; `SCRIPT ERROR: Parse Error` w logu), więc GUT je pomija: 69 / 961.
- [ ] **Step 3: implementacja**

`scripts/engine/VictoryManager.gd`:

```diff
@@ -13,4 +13,5 @@ const DOMINATION_TURNS_REQUIRED := 3				# kolejnych tur ze spełnionym progiem d
 const PRESTIGE_HEGEMONY_RATIO := 2.0				# prestiż ≥ 2× drugiej najwyższej
 const PRESTIGE_HEGEMONY_TURNS_REQUIRED := 10		# kolejnych tur ze spełnionym progiem hegemonii
+const HOLY_LAND_TURNS_REQUIRED := 20				# kolejnych tur z kompletem świętych miejsc (spec 23)
 const ELIMINATION_TURNS_REQUIRED := 5				# 0 prowincji przez N kolejnych tur (D1)
 const VASSAL_DEFEAT_TURNS_REQUIRED := 20			# suzerain_id != "" przez N kolejnych tur (D2)
@@ -25,4 +26,5 @@ const JUDAISM_FACTION_UNITY_TENSION_MAX := 30.0
 const ZOROASTRIANISM_PROVINCES_REQUIRED := 3
 const ZOROASTRIANISM_PERSEPOLIS_ID := "persepolis"
+const ZOROASTRIANISM_RENAISSANCE_TURNS_REQUIRED := 20	# trwałość warunków przez 20 tur (spec 23)
 
 const ISLAM_PROVINCES_REQUIRED := 5
@@ -177,5 +179,5 @@ func update_counters(state: Node) -> void:
 		if religion.defeated_at_turn != -1:
 			continue
-		_ensure_progress_entry(state.victory_progress, religion.id, {"domination_turns": 0, "prestige_hegemony_turns": 0, "dharma_turns": 0, "coptic_citadel_turns": 0, "arabian_submission_turns": 0, "slavic_sacred_groves_turns": 0})
+		_ensure_progress_entry(state.victory_progress, religion.id, {"domination_turns": 0, "prestige_hegemony_turns": 0, "dharma_turns": 0, "coptic_citadel_turns": 0, "arabian_submission_turns": 0, "slavic_sacred_groves_turns": 0, "holy_land_turns": 0, "zoroastrianism_renaissance_turns": 0})
 		_ensure_progress_entry(state.defeat_progress, religion.id, {"zero_provinces_turns": 0, "vassalage_turns": 0, "total_schism_turns": 0})
 
@@ -197,4 +199,17 @@ func update_counters(state: Node) -> void:
 			state.victory_progress[religion.id]["prestige_hegemony_turns"] = 0
 
+		# Spec 23: Święta Ziemia — komplet własnych świętych miejsc + co najmniej jedno cudze.
+		if _holds_holy_land(religion, state):
+			state.victory_progress[religion.id]["holy_land_turns"] += 1
+		else:
+			state.victory_progress[religion.id]["holy_land_turns"] = 0
+
+		# Spec 23: Renesans Saszański — Persepolis + ≥ ZOROASTRIANISM_PROVINCES_REQUIRED prowincji.
+		if religion.id == "zoroastrianism":
+			if _holds_renaissance_lands(religion, state):
+				state.victory_progress[religion.id]["zoroastrianism_renaissance_turns"] += 1
+			else:
+				state.victory_progress[religion.id]["zoroastrianism_renaissance_turns"] = 0
+
 		# Plan 13 §5.2: hindu dharma — kontrola ≥ HINDU_PROVINCES_REQUIRED prowincji.
 		# Tylko Hinduizm — inne religie mają default 0 i nie podlegają.
@@ -304,5 +319,6 @@ func update_counters(state: Node) -> void:
 func _ensure_progress_entry(dict: Dictionary, key: String, default: Dictionary) -> void:
 	if not dict.has(key):
-		dict[key] = default.duplicate()
+		dict[key] = {}
+	dict[key].merge(default)	# uzupełnia brakujące liczniki, istniejących nie nadpisuje
 
 func evaluate_universal_victory(religion: Religion, state: Node) -> String:
@@ -319,10 +335,10 @@ func evaluate_universal_victory(religion: Religion, state: Node) -> String:
 
 	# (3) Święta Ziemia
-	if _evaluate_holy_land(religion, state):
+	if vp.get("holy_land_turns", 0) >= HOLY_LAND_TURNS_REQUIRED:
 		return "holy_land"
 
 	return ""
 
-func _evaluate_holy_land(religion: Religion, state: Node) -> bool:
+func _holds_holy_land(religion: Religion, state: Node) -> bool:
 	# Prerequisite: religia musi mieć przynajmniej jedno własne święte miejsce.
 	if religion.holy_sites.is_empty():
@@ -394,4 +410,8 @@ func _judaism_return_satisfied(religion: Religion, state: Node) -> bool:
 
 func _zoroastrianism_renaissance_satisfied(religion: Religion, state: Node) -> bool:
+	var vp: Dictionary = state.victory_progress.get(religion.id, {})
+	return vp.get("zoroastrianism_renaissance_turns", 0) >= ZOROASTRIANISM_RENAISSANCE_TURNS_REQUIRED
+
+func _holds_renaissance_lands(religion: Religion, state: Node) -> bool:
 	# Null guard: custom mapy mogą nie zawierać persepolis.
 	var persepolis: Province = state.province_graph.get_province(ZOROASTRIANISM_PERSEPOLIS_ID)
```

- [ ] **Step 4:** `TEST` — PASS, 72 / 1025.
- [ ] **Step 5:** `git add scripts/engine/VictoryManager.gd tests/engine/test_victory_manager_constants.gd tests/engine/test_victory_manager_unique.gd tests/engine/test_victory_manager_universal.gd`, commit `feat: Święta Ziemia i Renesans wymagają 20 tur (spec 23)`.

### Task 2: `groves_secured` → `homeland_secured`

Sama zmiana nazwy, bez zmiany zachowania. `record_war_result` już dziś ustawia flagę każdej religii (obrońcy i atakującemu); tylko reguła „prowincja spoza ziem startowych” jest słowiańska. Od Tasku 3 flagi używają też Koptowie, więc nazwa nie może mówić o gajach. Starych planów i specu 17 nie zmieniaj.

**Files:**
- Modify: `scripts/engine/Religion.gd`
- Modify: `scripts/engine/VictoryManager.gd`
- Test: `tests/engine/test_victory_manager_endgame.gd`
- Test: `tests/engine/test_victory_manager_flags.gd`
- Test: `tests/engine/test_war_outcome.gd`

- [ ] **Step 1:** we wszystkich pięciu plikach zamień `groves_secured` na `homeland_secured`. Potem w `scripts/engine/Religion.gd` zmień też komentarz (diff względem stanu po zamianie nazwy):

`scripts/engine/Religion.gd`:

```diff
@@ -30,5 +30,5 @@ extends Resource
 @export var last_faction_response_turn: int = 0		 # religia: max jedna reakcja na frakcje w turze
 @export var last_doctrine_action_turn: int = 0		 # max jeden edykt albo sobór w turze
-@export var homeland_secured: bool = false			 # Słowianie: gaje obronione (spec 23)
+@export var homeland_secured: bool = false	# wygrana wojna albo zdobyta prowincja; trwałe (spec 23)
 
 func get_axis(axis: String) -> float:
```

- [ ] **Step 2:** `grep -rn groves_secured scripts tests` — brak trafień.
- [ ] **Step 3:** `TEST` — PASS, 72 / 1025.
- [ ] **Step 4:** `git add scripts/engine/Religion.gd scripts/engine/VictoryManager.gd tests/engine/test_victory_manager_endgame.gd tests/engine/test_victory_manager_flags.gd tests/engine/test_war_outcome.gd`, commit `refactor: homeland_secured zamiast groves_secured (spec 23)`.

### Task 3: Cytadela Pustelnicza wymaga wojny albo zdobyczy

Flaga bramkuje **licznik**, więc 20 tur liczy się dopiero od wygranej wojny albo zdobyczy.

Według `data/provinces_historical.json` Koptowie mają na starcie dokładnie Egipt, Aleksandrię i Abisynię, czyli trzy prowincje cytadeli. Reguła „prowincja spoza listy” nie jest więc spełniona w 1. turze i nie trzeba zapamiętywać stanu startowego. Pilnuje tego `test_starting_provinces_do_not_open_the_gate`.

Istniejące testy, które padają po samej zmianie silnika (sprawdzone uruchomieniem):

- `tests/engine/test_victory_manager_endgame.gd`: `test_check_marks_coptic_citadel_with_game_outcome`
- `tests/engine/test_victory_manager_flags.gd`: `test_update_counters_increments_coptic_citadel_when_all_conditions_met`

Cztery testy `test_update_counters_resets_coptic_citadel_*` i `test_update_counters_only_increments_coptic_citadel_for_coptic_christianity` zostałyby zielone z niewłaściwego powodu (zamknięta bramka), dlatego też ustawiają flagę.

**Files:**
- Modify: `scripts/engine/VictoryManager.gd`
- Test: `tests/engine/test_coptic_citadel.gd` (nowy)
- Test: `tests/engine/test_victory_manager_endgame.gd`
- Test: `tests/engine/test_victory_manager_flags.gd`

- [ ] **Step 1: testy**

`tests/engine/test_coptic_citadel.gd` (nowy plik):

```gdscript
extends GutTest

# Spec 23 etap 3b: „Cytadela Pustelnicza” wymaga wygranej wojny albo zdobytej prowincji. Prawdziwe dane i pełne tury.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const COPTS := "coptic_christianity"
const PEACEFUL_TURNS := 30	# bez warunku wojny cytadela wygrywała w 22. turze

var gs: Node
var tm: TurnManager

func before_each() -> void:
	gs = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(COPTS, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	tm = TurnManager.new()
	tm.set_ai_override(AIManager.new(rng))

# Sobory D+ do progu cytadeli i koncesje, bez żadnej wojny.
func _play_peacefully(turns: int) -> void:
	var copts: Religion = gs.get_player_religion()
	for _i in range(turns):
		if copts.get_axis("D") < VictoryManager.COPTIC_AXIS_D_REQUIRED:
			assert_true(DoctrineManager.new().perform(gs, copts, DoctrineManager.ACTION_COUNCIL, "D", 1))
		var worst := copts.most_tense_faction()
		if worst.tension > 40.0:
			SchismManager.new().respond(gs, copts, worst, "concession")
		tm.process_turn(gs)

func _citadel_turns() -> int:
	return gs.victory_progress[COPTS]["coptic_citadel_turns"]

# Wszystkie warunki poza flagą; napięcia frakcji startują z 20.
func _raise_transcendence() -> void:
	gs.get_player_religion().axes["D"] = VictoryManager.COPTIC_AXIS_D_REQUIRED

func test_starting_provinces_do_not_open_the_gate() -> void:
	VictoryManager.new().update_counters(gs)
	assert_false(gs.get_player_religion().homeland_secured)

func test_councils_without_war_do_not_win_and_a_conquest_wins_20_turns_later() -> void:
	_play_peacefully(PEACEFUL_TURNS)
	var copts: Religion = gs.get_player_religion()
	# Bez tych asercji brak wygranej nic by nie znaczył: wszystkie pozostałe warunki są spełnione.
	assert_gte(copts.get_axis("D"), VictoryManager.COPTIC_AXIS_D_REQUIRED)
	assert_lt(copts.most_tense_faction().tension, VictoryManager.COPTIC_FACTION_TENSION_MAX)
	for id: String in [VictoryManager.COPTIC_ALEKSANDRIA_ID, VictoryManager.COPTIC_EGIPT_ID, VictoryManager.COPTIC_ABISYNIA_ID]:
		assert_eq(gs.province_graph.get_province(id).owner, COPTS)
	assert_false(copts.homeland_secured)
	assert_eq(_citadel_turns(), 0, "licznik nie rośnie na zapas")
	assert_null(gs.game_outcome)

	var war := War.new()
	war.attacker_id = COPTS
	war.defender_id = "eastern_christianity"
	war.battles_won = 1
	war.contested_provinces = ["libia"]
	gs.active_wars.append(war)
	var wm := WarManager.new()
	assert_true(wm.conclude_peace(war, wm.annexation_terms(war, gs), gs))
	assert_true(copts.homeland_secured)

	_play_peacefully(VictoryManager.COPTIC_CITADEL_TURNS_REQUIRED - 1)
	assert_eq(_citadel_turns(), VictoryManager.COPTIC_CITADEL_TURNS_REQUIRED - 1)
	assert_null(gs.game_outcome)
	_play_peacefully(1)
	assert_not_null(gs.game_outcome)
	assert_eq(gs.game_outcome.reason, "coptic_citadel")
	assert_eq(gs.game_outcome.winner_id, COPTS)

# Sama reguła „prowincja spoza listy”, bez wojny i record_war_result.
func test_province_outside_the_citadel_opens_the_gate() -> void:
	_raise_transcendence()
	gs.province_graph.get_province("libia").owner = COPTS
	VictoryManager.new().update_counters(gs)
	assert_true(gs.get_player_religion().homeland_secured)
	assert_eq(_citadel_turns(), 1)

func test_defended_war_opens_the_gate() -> void:
	_raise_transcendence()
	VictoryManager.new().update_counters(gs)
	assert_eq(_citadel_turns(), 0, "przed wojną bramka jest zamknięta")
	var war := War.new()
	war.attacker_id = "eastern_christianity"
	war.defender_id = COPTS
	war.battles_lost = 1
	gs.active_wars.append(war)
	WarManager.new().conclude_peace(war, {}, gs)
	VictoryManager.new().update_counters(gs)
	assert_eq(_citadel_turns(), 1)
```

`tests/engine/test_victory_manager_endgame.gd`:

```diff
@@ -246,5 +246,6 @@ func test_check_marks_coptic_citadel_with_game_outcome() -> void:
 	var gs := _make_state("coptic_christianity")
 	var coptic: Religion = gs.get_religion("coptic_christianity")
-	# Spełnij wszystkie 5 warunków (po Task 4 counter będzie inkrementował).
+	# Spełnij wszystkie warunki (po Task 4 counter będzie inkrementował).
+	coptic.homeland_secured = true
 	coptic.axes["D"] = 90.0
 	for f: Faction in coptic.factions:
```

`tests/engine/test_victory_manager_flags.gd`:

```diff
@@ -324,4 +324,5 @@ func test_update_counters_increments_coptic_citadel_when_all_conditions_met() ->
 	var gs := _make_state("coptic_christianity")
 	var coptic: Religion = gs.get_religion("coptic_christianity")
+	coptic.homeland_secured = true
 	# Wszystkie 3 prowincje Coptic (już z fixture: egipt + aleksandria + abisynia są coptic)
 	# Axis D ≥ 85
@@ -341,4 +342,5 @@ func test_update_counters_resets_coptic_citadel_when_aleksandria_lost() -> void:
 	var gs := _make_state("coptic_christianity")
 	var coptic: Religion = gs.get_religion("coptic_christianity")
+	coptic.homeland_secured = true
 	coptic.axes["D"] = 90.0
 	for f: Faction in coptic.factions:
@@ -357,4 +359,5 @@ func test_update_counters_resets_coptic_citadel_when_axis_d_below_threshold() ->
 	var gs := _make_state("coptic_christianity")
 	var coptic: Religion = gs.get_religion("coptic_christianity")
+	coptic.homeland_secured = true
 	coptic.axes["D"] = 84.99  # tuż poniżej progu
 	for f: Faction in coptic.factions:
@@ -372,4 +375,5 @@ func test_update_counters_resets_coptic_citadel_when_faction_tension_at_threshol
 	var gs := _make_state("coptic_christianity")
 	var coptic: Religion = gs.get_religion("coptic_christianity")
+	coptic.homeland_secured = true
 	coptic.axes["D"] = 90.0
 	coptic.factions[0].tension = 50.0
@@ -388,4 +392,5 @@ func test_update_counters_resets_coptic_citadel_when_faction_lost_via_schism() -
 	var gs := _make_state("coptic_christianity")
 	var coptic: Religion = gs.get_religion("coptic_christianity")
+	coptic.homeland_secured = true
 	coptic.axes["D"] = 90.0
 	coptic.factions.pop_back()  # zostały 2 frakcje
@@ -405,4 +410,5 @@ func test_update_counters_only_increments_coptic_citadel_for_coptic_christianity
 	var gs := _make_state("islam")
 	var islam: Religion = gs.get_religion("islam")
+	islam.homeland_secured = true
 	islam.axes["D"] = 100.0  # axis D bardzo wysoki
 	for f: Faction in islam.factions:
```

- [ ] **Step 2:** `godot --headless --path . --import`, potem `TEST` — FAIL: 73 / 1029, 3 testy FAIL: `test_councils_without_war_do_not_win_and_a_conquest_wins_20_turns_later` (`[20] expected to equal [0]`: licznik doszedł do zwycięstwa bez wojny), `test_province_outside_the_citadel_opens_the_gate` (flaga nie jest ustawiona) i `test_defended_war_opens_the_gate` (licznik rośnie już przed wojną). `test_starting_provinces_do_not_open_the_gate` jest zielony od początku: to test strażniczy.
- [ ] **Step 3: implementacja**

`scripts/engine/VictoryManager.gd`:

```diff
@@ -57,7 +57,8 @@ const COPTIC_ALEKSANDRIA_ID := "aleksandria"
 const COPTIC_EGIPT_ID := "egipt"
 const COPTIC_ABISYNIA_ID := "abisynia"
+const COPTIC_CITADEL_IDS: Array[String] = [COPTIC_ALEKSANDRIA_ID, COPTIC_EGIPT_ID, COPTIC_ABISYNIA_ID]
 const COPTIC_AXIS_D_REQUIRED := 85.0					# axis D (Transcendencja) — Coptic startuje 70, lift +15
 const COPTIC_FACTION_TENSION_MAX := 50.0				# wszystkie 3 frakcje < 50 (poniżej phase 1)
-const COPTIC_CITADEL_TURNS_REQUIRED := 20				# trwałość 5 warunków przez 20 tur
+const COPTIC_CITADEL_TURNS_REQUIRED := 20				# trwałość 6 warunków przez 20 tur
 
 # === Plan 16: unikalne warunki — Arabian Paganism (Przyjęcie Islamu) ===
@@ -220,17 +221,9 @@ func update_counters(state: Node) -> void:
 				state.victory_progress[religion.id]["dharma_turns"] = 0
 
-		# Plan 14 §5.5: coptic_citadel_turns — kontrola 3 prowincji + axis D + faction unity.
+		# Plan 14 §5.5: coptic_citadel_turns — kontrola 3 prowincji + axis D + faction unity; spec 23: + homeland_secured.
 		if religion.id == "coptic_christianity":
-			var citadel_active: bool = true
-			var aleksandria: Province = state.province_graph.get_province(COPTIC_ALEKSANDRIA_ID)
-			var egipt: Province = state.province_graph.get_province(COPTIC_EGIPT_ID)
-			var abisynia: Province = state.province_graph.get_province(COPTIC_ABISYNIA_ID)
-			if aleksandria == null or aleksandria.owner != religion.id:
-				citadel_active = false
-			elif egipt == null or egipt.owner != religion.id:
-				citadel_active = false
-			elif abisynia == null or abisynia.owner != religion.id:
-				citadel_active = false
-			elif religion.get_axis("D") < COPTIC_AXIS_D_REQUIRED:
+			var citadel_active: bool = _update_homeland_secured(religion, COPTIC_CITADEL_IDS, state) \
+					and _owns_all(religion, COPTIC_CITADEL_IDS, state)
+			if religion.get_axis("D") < COPTIC_AXIS_D_REQUIRED:
 				citadel_active = false
 			elif religion.factions.size() < 3:
@@ -272,15 +265,7 @@ func update_counters(state: Node) -> void:
 		# Plan 17 §5.5: slavic_sacred_groves_turns — kontrola 7 prowincji + osie preserved.
 		if religion.id == "slavic_paganism":
-			for prov: Province in state.province_graph.provinces_with_owner(religion.id):
-				if not SLAVIC_SACRED_GROVES_IDS.has(prov.id):
-					religion.homeland_secured = true
-			var groves_active: bool = religion.homeland_secured
-			# Warunek 1: kontrola wszystkich 7 prowincji (null guard każda).
-			if groves_active:
-				for pid: String in SLAVIC_SACRED_GROVES_IDS:
-					var p: Province = state.province_graph.get_province(pid)
-					if p == null or p.owner != religion.id:
-						groves_active = false
-						break
+			# Warunek 1: kontrola wszystkich 7 prowincji.
+			var groves_active: bool = _update_homeland_secured(religion, SLAVIC_SACRED_GROVES_IDS, state) \
+					and _owns_all(religion, SLAVIC_SACRED_GROVES_IDS, state)
 			# Warunki 2-3: osie A i B preserved (tylko jeśli groves_active wciąż true).
 			if groves_active and religion.get_axis("A") > SLAVIC_AXIS_A_MAX:
@@ -317,4 +302,20 @@ func update_counters(state: Node) -> void:
 			state.defeat_progress[religion.id]["total_schism_turns"] = 0
 
+# Spec 23: flagę ustawia też record_war_result. Na starcie Słowianie i Koptowie mają dokładnie
+# swoje prowincje z listy, więc każda inna jest zdobyczą.
+func _update_homeland_secured(religion: Religion, homeland_ids: Array[String], state: Node) -> bool:
+	for province: Province in state.province_graph.provinces_with_owner(religion.id):
+		if not homeland_ids.has(province.id):
+			religion.homeland_secured = true
+	return religion.homeland_secured
+
+# Null guard: custom mapy mogą nie zawierać którejś prowincji — wtedy warunek niespełniony.
+func _owns_all(religion: Religion, province_ids: Array[String], state: Node) -> bool:
+	for id: String in province_ids:
+		var province: Province = state.province_graph.get_province(id)
+		if province == null or province.owner != religion.id:
+			return false
+	return true
+
 func _ensure_progress_entry(dict: Dictionary, key: String, default: Dictionary) -> void:
 	if not dict.has(key):
@@ -476,5 +477,5 @@ func _buddhism_middle_way_satisfied(religion: Religion, state: Node) -> bool:
 func _coptic_citadel_satisfied(religion: Religion, state: Node) -> bool:
 	# Counter coptic_citadel_turns aktualizowany w update_counters (Plan 14 Task 4).
-	# Helper reads tylko counter — faktyczne 5 warunków waliduje update_counters,
+	# Helper reads tylko counter — faktyczne 6 warunków waliduje update_counters,
 	# co gwarantuje że "20 tur" nie da się "udać" w jednej turze.
 	var vp: Dictionary = state.victory_progress.get(religion.id, {})
```

- [ ] **Step 4:** `TEST` — PASS, 73 / 1029.
- [ ] **Step 5:** `git add scripts/engine/VictoryManager.gd tests/engine/test_coptic_citadel.gd* tests/engine/test_victory_manager_endgame.gd tests/engine/test_victory_manager_flags.gd`, commit `feat: Cytadela Pustelnicza wymaga wojny albo zdobyczy (spec 23)`.

### Task 4: wyczerpany gracz nie wypowiada wojny

Prześledzona pętla: wypowiedzenie → zmęczenie ≥ 90 → `force_loss` → `resolve_defeat` → następne wypowiedzenie. Ani `force_loss`, ani `resolve_defeat` nie obniżają zmęczenia, więc po klęsce wynosi ono co najmniej 90, a blokada (próg 81) trwa do 80, czyli 10–12 tur pokoju po jednej wojnie i do 20 po kilku naraz (zmęczenie do 100). Klęska z wyczerpania kończy wszystkie wojny gracza, a Sobór Pokojowy jest w UI tylko podczas wojny, więc nie skraca blokady.

Strażnik w `AIManager.should_declare_war` jest odtąd zbędny (sprawdza to wspólna bramka); pilnuje tego istniejący `test_npc_does_not_declare_a_war_it_would_lose_by_exhaustion`.

**Czego to nie zamyka:** `is_exhausted` liczy tylko nową wojnę. Kto wypowie naraz wojnę wszystkim sąsiadom, zbiera naraz po jednej klęsce od każdego. Pomiar w Tasku 6. Nie poprawiaj tego tutaj.

**Files:**
- Modify: `scripts/engine/AIManager.gd`
- Modify: `scripts/engine/WarManager.gd`
- Modify: `scripts/ui/map/ProvinceActions.gd`
- Test: `tests/engine/test_defeat_theology.gd`
- Test: `tests/ui/test_province_war_actions.gd`

- [ ] **Step 1: testy**

`tests/engine/test_defeat_theology.gd`:

```diff
@@ -11,4 +11,9 @@ func _state(player_id: String) -> Node:
 	return gs
 
+# Najniższe zmęczenie, przy którym religia jest wyczerpana (WarManager.is_exhausted).
+func _exhaustion_limit() -> float:
+	return WarManager.WEARINESS_FORCED_PEACE \
+			- WarManager.WEARINESS_PER_TURN * (WarManager.MOBILIZATION_TURNS + 1)
+
 # Atakujący dochodzi do progu klęski w najbliższej turze.
 func _collapsing_attacker(gs: Node, attacker_id: String, defender_id: String) -> void:
@@ -24,6 +29,5 @@ func test_npc_does_not_declare_a_war_it_would_lose_by_exhaustion() -> void:
 	var east: Religion = gs.get_religion("eastern_christianity")
 	DiplomacyManager.new().get_or_create_relation(gs, slavs.id, east.id).military_tension = 80.0
-	var limit := WarManager.WEARINESS_FORCED_PEACE \
-			- WarManager.WEARINESS_PER_TURN * (WarManager.MOBILIZATION_TURNS + 1)
+	var limit := _exhaustion_limit()
 	slavs.war_weariness = limit
 	assert_false(AIManager.new().should_declare_war(slavs, east, gs))
@@ -37,6 +41,5 @@ func test_nobody_declares_war_on_an_exhausted_defender() -> void:
 	var east: Religion = gs.get_religion("eastern_christianity")
 	DiplomacyManager.new().get_or_create_relation(gs, slavs.id, east.id).military_tension = 80.0
-	var limit := WarManager.WEARINESS_FORCED_PEACE \
-			- WarManager.WEARINESS_PER_TURN * (WarManager.MOBILIZATION_TURNS + 1)
+	var limit := _exhaustion_limit()
 	var prestige := slavs.prestige
 	east.war_weariness = limit
@@ -49,4 +52,40 @@ func test_nobody_declares_war_on_an_exhausted_defender() -> void:
 	assert_not_null(wm.declare_war(slavs.id, east.id, "border_dispute", gs))
 
+# Cała pętla przez silnik tury: wojna, klęska, teologia klęski, próba następnej wojny.
+func test_player_cannot_farm_defeats_one_after_another() -> void:
+	var gs := _state("islam")
+	var wm := WarManager.new()
+	var player: Religion = gs.get_player_religion()
+	var turns := TurnManager.new()
+	var rng := RandomNumberGenerator.new()
+	rng.seed = 1
+	turns.set_ai_override(AIManager.new(rng))
+	player.war_weariness = _exhaustion_limit() - 1.0
+	assert_not_null(wm.declare_war("islam", "zoroastrianism", "border_dispute", gs), "tuż pod progiem wolno")
+	for _i in range(WarManager.MOBILIZATION_TURNS + 2):
+		turns.process_turn(gs)
+	assert_eq(gs.pending_defeat_events.size(), 1)
+	assert_eq(gs.pending_defeat_events[0].religion_id, "islam")
+	var dogmatism := player.get_axis("A")
+	wm.resolve_defeat(gs.pending_defeat_events[0], 1, gs)
+	assert_eq(player.get_axis("A"), dogmatism - 8.0)
+
+	# Klęska kończy wszystkie wojny gracza, więc UI nie da mu Soboru Pokojowego (-30 zmęczenia).
+	assert_eq(gs.active_wars.size(), 0)
+	assert_gte(player.war_weariness, WarManager.WEARINESS_FORCED_PEACE, "klęska nie obniża zmęczenia")
+	var prestige := player.prestige
+	for neighbor_id: String in ["zoroastrianism", "eastern_christianity", "arabian_paganism"]:
+		assert_true(wm.shares_border("islam", neighbor_id, gs), neighbor_id)
+		assert_eq(wm.declare_block_reason("islam", neighbor_id, "border_dispute", gs), "attacker_exhausted")
+		assert_null(wm.declare_war("islam", neighbor_id, "border_dispute", gs))
+	assert_eq(player.prestige, prestige)
+
+	var rest := 0
+	while wm.is_exhausted(player) and rest < 50:
+		turns.process_turn(gs)
+		rest += 1
+	assert_eq(rest, 12, "92 -> 80 po 1 na turę pokoju")
+	assert_eq(wm.declare_block_reason("islam", "arabian_paganism", "border_dispute", gs), "")
+
 func test_weariness_decays_only_without_any_war() -> void:
 	var gs := _state("islam")
```

`tests/ui/test_province_war_actions.gd`:

```diff
@@ -265,4 +265,12 @@ func test_exhausted_defender_refusal_is_visible_text() -> void:
 	assert_string_contains(actions.get_node("%WarReasonLabel").text, "wyczerpany")
 
+func test_exhausted_player_refusal_is_visible_text() -> void:
+	var state := _state()
+	state.get_player_religion().war_weariness = WarManager.WEARINESS_FORCED_PEACE
+	var actions := await _select(await _shell(state), "tracja")
+	assert_true(actions.get_node("%WarButton").disabled)
+	assert_true(actions.get_node("%WarReasonLabel").visible)
+	assert_string_contains(actions.get_node("%WarReasonLabel").text, "Twoja religia jest zbyt wyczerpana")
+
 func test_attack_result_disappears_with_the_war() -> void:
 	var state := _state()
```

- [ ] **Step 2:** `TEST` — FAIL: 73 / 1031, 2 testy FAIL: `test_player_cannot_farm_defeats_one_after_another`, `test_exhausted_player_refusal_is_visible_text`.
- [ ] **Step 3: implementacja**

`scripts/engine/AIManager.gd`:

```diff
@@ -97,7 +97,4 @@ func should_declare_war(attacker: Religion, defender: Religion, state: Node) ->
 		return false
 	var wm := WarManager.new()
-	# Wyczerpany NPC sam nie zaczyna wojny; wyczerpanego obrońcę odrzuca wspólna bramka (spec 23).
-	if wm.is_exhausted(attacker):
-		return false
 	# Bez wspólnej granicy nie ma czego atakować (spec 23).
 	if not wm.shares_border(attacker.id, defender.id, state):
@@ -107,5 +104,5 @@ func should_declare_war(attacker: Religion, defender: Religion, state: Node) ->
 	if rel.military_tension < AI_WAR_TENSION_THRESHOLD:
 		return false
-	# Traktaty, CB, prestiż na jego koszt i brak trwającej wojny tej pary — wspólna bramka z UI.
+	# Wyczerpanie obu stron, traktaty, CB, prestiż na jego koszt i brak trwającej wojny tej pary — wspólna bramka z UI.
 	return not wm.declarable_casus_belli(attacker, defender, state).is_empty()
 
```

`scripts/engine/WarManager.gd`:

```diff
@@ -147,5 +147,5 @@ func is_exhausted(religion: Religion) -> bool:
 
 # "" = można wypowiedzieć; inaczej "invalid" | "game_over" | "at_war" | powód z treaty_block_reason
-# | "defender_exhausted" | "no_casus_belli" | "prestige".
+# | "attacker_exhausted" | "defender_exhausted" | "no_casus_belli" | "prestige".
 func declare_block_reason(attacker_id: String, defender_id: String, cb: String, state: Node) -> String:
 	var attacker: Religion = state.get_religion(attacker_id)
@@ -160,4 +160,6 @@ func declare_block_reason(attacker_id: String, defender_id: String, cb: String,
 	if treaty != "":
 		return treaty
+	if is_exhausted(attacker):
+		return "attacker_exhausted"
 	if is_exhausted(defender):
 		return "defender_exhausted"
```

`scripts/ui/map/ProvinceActions.gd`:

```diff
@@ -14,4 +14,5 @@ const GAME_OVER_TEXT: String = "Gra jest rozstrzygnięta."
 const DECLARE_BLOCK_TEXTS: Dictionary = {
 	"prestige": "Za mało prestiżu, by wypowiedzieć wojnę.",
+	"attacker_exhausted": "Twoja religia jest zbyt wyczerpana, by zacząć wojnę. Zmęczenie spada co turę, gdy nie prowadzisz żadnej wojny.",
 	"defender_exhausted": "Przeciwnik jest zbyt wyczerpany wojną, żeby z nim walczyć.",
 	"alliance": "Łączy Was sojusz: nie możesz wypowiedzieć wojny sojusznikowi.",
```

- [ ] **Step 4:** `TEST` — PASS, 73 / 1031.
- [ ] **Step 5:** `git add scripts/engine/AIManager.gd scripts/engine/WarManager.gd scripts/ui/map/ProvinceActions.gd tests/engine/test_defeat_theology.gd tests/ui/test_province_war_actions.gd`, commit `fix: wyczerpany gracz nie wypowiada wojny (spec 23)`.

## Chunk 2: UI, pomiar, dokumentacja

### Task 5: okienko klęski bez pustego rankingu

Po klęsce gracza gra trwa, więc `_apply_player_defeat` podaje pusty ranking, a nagłówek „Ranking końcowy:” zostawał. Widoczność zależy od danych, nie od liczby dzieci listy: `queue_free` usuwa stare wiersze dopiero na końcu klatki.

**Files:**
- Modify: `scenes/ui/dialogs/GameOverDialog.tscn`
- Modify: `scripts/ui/dialogs/GameOverDialog.gd`
- Test: `tests/ui/test_game_over_dialog.gd`

- [ ] **Step 1: test**

`tests/ui/test_game_over_dialog.gd`:

```diff
@@ -105,4 +105,18 @@ func test_dialog_player_defeat_mode_shows_defeat_message():
 	assert_true(text.contains("Przegrałeś") or text.contains("Pokonany"))
 
+func _assert_ranking_visible(dialog: Control, expected: bool, label: String) -> void:
+	assert_eq(dialog.get_node("%RankingHeaderLabel").visible, expected, label + ": nagłówek")
+	assert_eq(dialog.get_node("%RankingScroll").visible, expected, label + ": lista")
+
+func test_ranking_is_hidden_on_player_defeat_and_visible_at_the_end_of_the_game():
+	var dialog := _instantiate()
+	for reason: String in ["domination", "turn_limit"]:
+		dialog.show_outcome(_make_outcome("islam", reason))
+		_assert_ranking_visible(dialog, true, reason)
+	dialog.show_player_defeat("islam", "elimination")
+	_assert_ranking_visible(dialog, false, "klęska gracza")
+	dialog.show_outcome(_make_outcome())
+	_assert_ranking_visible(dialog, true, "wynik po klęsce")
+
 func test_dialog_player_defeat_mode_emits_close_signal():
 	var dialog := _instantiate()
```

- [ ] **Step 2:** `TEST` — FAIL: 73 / 1032, 1 test FAIL (`%RankingHeaderLabel` nie istnieje).
- [ ] **Step 3: implementacja**

`scenes/ui/dialogs/GameOverDialog.tscn`:

```diff
@@ -51,7 +51,9 @@ autowrap_mode = 3
 
 [node name="RankingHeaderLabel" type="Label" parent="PanelContainer/MarginContainer/MainBox"]
+unique_name_in_owner = true
 text = "Ranking końcowy:"
 
 [node name="RankingScroll" type="ScrollContainer" parent="PanelContainer/MarginContainer/MainBox"]
+unique_name_in_owner = true
 size_flags_vertical = 3
 horizontal_scroll_mode = 0
```

`scripts/ui/dialogs/GameOverDialog.gd`:

```diff
@@ -13,4 +13,6 @@ signal closed
 @onready var _reason_label: Label = %ReasonLabel
 @onready var _turn_label: Label = %TurnLabel
+@onready var _ranking_header: Label = %RankingHeaderLabel
+@onready var _ranking_scroll: ScrollContainer = %RankingScroll
 @onready var _ranking_list: VBoxContainer = %RankingList
 @onready var _new_game_btn: Button = %NewGameButton
@@ -104,4 +106,7 @@ func _religion_display_name(rid: String) -> String:
 
 func _populate_ranking(ranking: Array) -> void:
+	# Po klęsce gracza gra trwa, więc rankingu końcowego jeszcze nie ma.
+	_ranking_header.visible = not ranking.is_empty()
+	_ranking_scroll.visible = not ranking.is_empty()
 	for child in _ranking_list.get_children():
 		child.queue_free()
```

- [ ] **Step 4:** `TEST` — PASS, 73 / 1032.
- [ ] **Step 5:** `git add scenes/ui/dialogs/GameOverDialog.tscn scripts/ui/dialogs/GameOverDialog.gd tests/ui/test_game_over_dialog.gd`, commit `fix: okienko klęski bez pustego rankingu (spec 23)`.

### Task 6: pełny zestaw, pomiar, prawdziwe okno, dokumentacja

Pomiar niczego nie stroi: nie zmieniaj progów, warunków zwycięstwa ani danych.

**Files:**
- Modify: `docs/superpowers/specs/23-playable-core-design.md`
- Modify: `CLAUDE.md`

- [ ] **Step 1:** `TEST` — PASS, 73 / 1032.
- [ ] **Step 2: pomiar agresora.** Skopiuj skrypt z Tasku 10 planu `docs/superpowers/plans/23-playable-core-stage-3.md` (blok „zapisz jako `/tmp/s3-aggressor.gd`”) do `/tmp/s3b-aggressor.gd` i dodaj wariant, w którym Koptowie przestają walczyć po pierwszej zdobyczy:

```diff
@@ -16,5 +16,5 @@
 			for seed_value in range(1, SEEDS + 1):
 				_play(player_id, seed_value, mode)
-	for variant: String in ["peace", "war", "attacked"]:
+	for variant: String in ["peace", "war", "attacked", "conquest"]:
 		for seed_value in range(1, SEEDS + 1):
 			_play("coptic_christianity", seed_value, "citadel_" + variant)
@@ -47,5 +47,5 @@
 			_doctrine_to_citadel(gs, player)
 		_factions(gs, player)
-		if mode in ["greedy", "holy", "citadel_war"]:
+		if mode in ["greedy", "holy", "citadel_war"] or (mode == "citadel_conquest" and not player.homeland_secured):
 			_war_turn(gs, player, mode)
 		tm.process_turn(gs)
```

  Uruchom `godot --headless --path . -s /tmp/s3b-aggressor.gd` (około 15 s) i porównaj z pomiarem na prototypie:

| Scenariusz (5 ziaren) | Etap 3 | Etap 3b (prototyp) | Limit tur |
|---|---|---|---|
| zoroastryzm, `greedy` i `holy` | `zoroastrianism_renaissance`, 23 | to samo, tura 42; islam wyeliminowany w turze 27 | 200 |
| chrześcijaństwo wschodnie, `greedy` i `holy` | `holy_land`, 23 | to samo, tura 42 | 200 |
| Koptowie, `holy` | `holy_land`, 23 | to samo, tura 42 | 200 |
| Koptowie, `greedy` | `holy_land`, 52–59 | to samo, tury 71–78 | 200 |
| Słowianie, `greedy` i `holy` | `slavic_sacred_groves`, 42 | bez zmian, 42 | 200 |
| chrześcijaństwo zachodnie, religie arabskie, `greedy` i `holy` | limit tur, wygrywa chrześcijaństwo wschodnie | bez zmian | 200 |
| islam, `greedy` | limit tur, wygrywa chrześcijaństwo wschodnie | bez zmian | 200 |
| islam, `holy` | limit tur (3/5), zoroastryzm w turach 176 i 194 (2/5) | limit tur (3/5), gracz wyeliminowany w turach 180 i 198 (2/5) | 200 |
| `citadel_peace` | `coptic_citadel`, 22 | limit tur, wygrywa chrześcijaństwo wschodnie | 200 |
| `citadel_war` | `coptic_citadel`, 22 | limit tur, wygrywa chrześcijaństwo wschodnie | 200 |
| `citadel_attacked` | `coptic_citadel`, 22 | `coptic_citadel`, 52–59 | 200 |
| `citadel_conquest` (nowy) | — | `coptic_citadel`, 42 | 200 |

  Reguła kontrolna: nowa tura = tura spełnienia warunku + 19. `citadel_war` nie wygrywa, bo bot bez przerwy wypowiada wojny, wydaje cały prestiż i nie ma na koncesje: napięcie frakcji co kilka tur dochodzi do 50 i zeruje licznik. Skrypt kończy partię w chwili porażki gracza, więc przy eliminacji nie wiadomo, kto wygrałby później.
- [ ] **Step 3: pomiar hodowania klęsk.** Zapisz jako `/tmp/s3b-farm.gd`:

```gdscript
extends SceneTree

# Gracz hoduje klęski: co turę wypowiada każdą dozwoloną wojnę, odrzuca pokój i wybiera teologię klęski.
const PLAYABLE: Array[String] = ["islam", "western_christianity", "eastern_christianity",
	"zoroastrianism", "coptic_christianity", "arabian_paganism", "slavic_paganism"]
const TURNS := 100

func _initialize() -> void:
	for player_id: String in PLAYABLE:
		_play(player_id)
	quit()

func _play(player_id: String) -> void:
	seed(1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var gs: Node = load("res://scripts/engine/GameState.gd").new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	var tm := TurnManager.new()
	tm.set_ai_override(AIManager.new(rng))
	var wm := WarManager.new()
	var player: Religion = gs.get_player_religion()
	var defeats: Array[int] = []
	for i in TURNS:
		if gs.is_game_over() or player.defeated_at_turn != -1:
			break
		for event: DefeatEvent in gs.pending_defeat_events.duplicate():
			defeats.append(gs.current_turn)
			wm.resolve_defeat(event, 1, gs)
		for offer: PeaceOffer in gs.pending_peace_offers.duplicate():
			wm.answer_peace_offer(offer, false, gs)
		for other: Religion in gs.all_religions():
			var cbs := wm.declarable_casus_belli(player, other, gs)
			if other != player and not cbs.is_empty() and wm.shares_border(player.id, other.id, gs):
				wm.declare_war(player.id, other.id, cbs[0], gs)
		tm.process_turn(gs)
	print("%s klęski=%d tury=%s koniec=%d" % [player_id, defeats.size(), defeats, gs.current_turn])
	gs.free()
```

  Uruchom `godot --headless --path . -s /tmp/s3b-farm.gd`. Liczba klęsk gracza w 100 turach (prototyp, ziarno 1):

| Religia | Przed Taskiem 4 | Po Tasku 4 | Największa seria w jednej turze |
|---|---|---|---|
| islam | 17 (gracz przegrał w turze 44) | 15 | 3 |
| chrześcijaństwo zachodnie | 40 | 7 | 2 |
| chrześcijaństwo wschodnie | 71 | 37 | 6 |
| zoroastryzm | 42 | 8 | 2 |
| Koptowie | 35 | 14 | 2 |
| religie arabskie | 33 | 15 | 3 |
| Słowianie | 35 | 7 | 2 |

- [ ] **Step 4: prawdziwe okno.** Zapisz jako `/tmp/s3b-window.gd`:

```gdscript
extends SceneTree

# Prawdziwe okno, etap 3b. Argumenty po "--": KATALOG_ZRZUTÓW blocked | defeat.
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
	await _start("islam")
	if scenario == "blocked":
		await _blocked()
	else:
		await _defeat()
	print("KONIEC ", scenario, " doszedł=", finished, " błędy=", failures)
	quit(0 if finished and failures == 0 else 1)

func _frames(n: int = 4) -> void:
	for i in n:
		await process_frame

# Dłużej niż blokada 0,4 s po wyborze CB i decyzji w okienku.
func _past_guard() -> void:
	await create_timer(0.55).timeout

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

func _mouse(p: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = p
	event.global_position = p
	root.push_input(event, true)

# Prawdziwe kliknięcie; zasłonięty albo ucięty przycisk nie dostanie zdarzenia.
func _click(button: BaseButton) -> void:
	var node := button.get_parent()
	while node != null and not node is ScrollContainer:
		node = node.get_parent()
	if node != null:
		(node as ScrollContainer).ensure_control_visible(button)
		await _frames()
	var hit := [false]
	var mark := func() -> void: hit[0] = true
	button.pressed.connect(mark)
	var p: Vector2 = button.get_global_transform_with_canvas() * (button.size / 2.0)
	var motion := InputEventMouseMotion.new()
	motion.position = p
	motion.global_position = p
	root.push_input(motion, true)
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

func _end_turn() -> void:
	await _click(shell.get_node("%Header").get_node("%EndTurnButton"))

func _select(province_id: String) -> ProvinceActions:
	await _click(shell.get_node("%TabBar").get_node("%MapButton"))
	await _click(shell.get_node("%MapTab").get_node("%MapView").get_node_for_id(province_id).get_node("%ClickArea"))
	return shell.get_node("%MapTab").get_node("%DetailPanel").get_node("%Actions")

# Same kliknięcia: wojna bez ataków, odrzucone propozycje, klęska, teologia, próba następnej wojny.
func _blocked() -> void:
	var actions := await _select("persja")
	await _click(actions.get_node("%WarButton"))
	var cbs: Node = actions.get_node("%CBPicker").get_node("%CBList")
	await _click(cbs.get_child(cbs.get_child_count() - 1))
	_expect(gs.active_wars.size() == 1, "wojna wypowiedziana")
	for i in 60:
		await _past_guard()
		if shell._war_dialog == null:
			await _end_turn()
			continue
		var defeat: bool = not gs.pending_defeat_events.is_empty()
		await _click(shell._war_dialog.get_node("%OptionsBox").get_child(1))
		if defeat:
			finished = true
			break
	await _past_guard()
	for province_id: String in ["persja", "lewant"]:
		actions = await _select(province_id)
		var reason: Label = actions.get_node("%WarReasonLabel")
		_expect(actions.get_node("%WarButton").disabled, province_id + ": przycisk nieaktywny")
		_expect(reason.is_visible_in_tree() and reason.text.begins_with("Twoja religia jest zbyt wyczerpana"),
				"%s: tura %d, zmęczenie %d: %s" % [province_id, gs.current_turn, int(gs.get_player_religion().war_weariness), reason.text])
		await _shot(province_id)

# STAN WYMUSZONY: jedyna prowincja gracza zmienia właściciela, a potem licznik tur skacze pod limit.
func _defeat() -> void:
	gs.province_graph.get_province("mezopotamia").owner = "zoroastrianism"
	for i in VictoryManager.ELIMINATION_TURNS_REQUIRED:
		await _end_turn()
	_expect(gs.get_player_religion().defeated_reason == "elimination", "eliminacja w turze %d" % gs.current_turn)
	await _past_guard()
	await _expect_ranking(false, "1-player-defeat")
	await _click(shell._active_dialog.get_node("%CloseButton"))
	gs.current_turn = VictoryManager.TURN_LIMIT - 1
	await _end_turn()
	await _past_guard()
	await _expect_ranking(true, "2-turn-limit")
	finished = true

func _expect_ranking(expected: bool, shot: String) -> void:
	var dialog: Control = shell._active_dialog
	_expect(dialog != null, shot + ": okienko otwarte")
	for name: String in ["%RankingHeaderLabel", "%RankingScroll"]:
		_expect(dialog.get_node(name).is_visible_in_tree() == expected, "%s: %s widoczny=%s" % [shot, name, expected])
	await _shot(shot)
```

  Uruchom kolejno w tle, z wyjściem do pliku, **bez** `--headless`:
  - `godot --path . -s /tmp/s3b-window.gd -- "$PWD/cmux-assets/spec-23-stage-3b" blocked`: same kliknięcia; około 31. tury klęska, potem „Wypowiedz wojnę” nieaktywne z powodem przy Persji i Lewancie.
  - `godot --path . -s /tmp/s3b-window.gd -- "$PWD/cmux-assets/spec-23-stage-3b" defeat`: utrata prowincji i skok do 199. tury są ustawione ręcznie, resztę robi silnik; okienko klęski bez rankingu, okienko limitu tur z rankingiem.

  Oczekiwane: `okno=[P: (0.0, 0.0), S: (1280.0, 720.0)]`, `KONIEC … doszedł=true błędy=0`, brak `SCRIPT ERROR` i `WATCHDOG`. Obejrzyj cztery zrzuty: `blocked-persja`, `blocked-lewant`, `defeat-1-player-defeat`, `defeat-2-turn-limit`. Tekst powodu mieści się i nie jest ucięty, przyciski okienka są widoczne. Po ukryciu rankingu przyciski okienka klęski przesuwają się pod separator, a dół panelu (stałe 640x480) jest pusty: to znany skutek, nie poprawiaj go bez decyzji użytkownika. Inny błąd wyglądu naprawiaj osobnym cyklem test → poprawka → commit.
- [ ] **Step 5: spec.** W sekcji „Etap 3b” dopisz podsekcję „Pomiar po wdrożeniu” z własnymi wynikami Steps 2–3 (tury zwycięstw względem limitu 200, klęski w 100 turach). W trzech punktach oznaczonych „Rozstrzygnięte” zamień „do wdrożenia w etapie 3b” na „wdrożone w etapie 3b”.
- [ ] **Step 6: `CLAUDE.md`.** Zmień `currently 1022 tests` na `currently 1032 tests`. W akapicie „Spec 23” zamień `Sojusz, wasalstwo, wspólna koalicja i wyczerpany obrońca wykluczają wypowiedzenie wojny.` na:

  > Sojusz, wasalstwo, wspólna koalicja i wyczerpanie którejkolwiek strony wykluczają wypowiedzenie wojny. Etap 3b: `holy_land` i `zoroastrianism_renaissance` wymagają 20 kolejnych tur; liczniki Cytadeli Pustelniczej i Ziemi Świętych Gajów rosną dopiero z flagą `Religion.homeland_secured` (wygrana wojna albo zdobyta prowincja).
- [ ] **Step 7:** `TEST` — PASS, 73 / 1032. `git add CLAUDE.md docs/superpowers/specs/23-playable-core-design.md`, commit `docs: etap 3b w specu i CLAUDE.md (spec 23)`.
- [ ] **Step 8:** zgłoś użytkownikowi tabele z pomiarów i decyzje otwarte: seria klęsk z równoległych wojen, brak nowych liczników w UI.
