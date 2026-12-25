# Etap 5b: interdykty, sojusz i wasalstwo — plan wdrożenia

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** NPC rzucają interdykty i dołączają do potępień, gracz odpowiada Rewanżem albo dołącza, a z sojuszu i wasalstwa da się wyjść z zakładki Świat.

**Architecture:** Reguły interdyktu, dołączania, zerwania sojuszu i wyjścia z wasalstwa trzyma bezstanowy `DiplomacyManager`, wspólnie dla gracza i NPC; kiedy NPC ma powód, decyduje `AIManager`, a `TurnManager` woła to raz na turę po wypowiedzeniach wojny. Propozycja dla gracza czeka w `GameState.pending_condemnations` i używa istniejącego okienka decyzji. Stan Rewanżu w zakładce Świat wynika wyłącznie z `WarManager.declare_block_reason`.

**Tech Stack:** Godot 4.8, GDScript 2.0, GUT.

**Spec:** `docs/superpowers/specs/23-playable-core-design.md`, „Etap 5b: interdykty, sojusz i wasalstwo”.

## Rozstrzygnięcia

Punkty 1–4, 16 i 18 rozstrzygnął użytkownik (2026-12-25); są też w specu. W pozostałych spec milczy albo jest niejednoznaczny i obowiązuje zapis z planu.

1. **Gracz dostaje propozycję dołączenia na tych samych warunkach co NPC (użytkownik):** napięcie z potępionym co najmniej 50, brak sojuszu, patronatu i wasalstwa z nim. Bez warunku każdy interdykt NPC dawałby graczowi 5 prestiżu za klik.
2. **Premia za przyjęcie zwierzchnictwa (+20 prestiżu patrona i +20 ekonomii, razem) oraz spadek napięcia −10 po zwolnieniu należą się raz na parę religii i odnawiają się po 10 turach (użytkownik: „z zerowaniem po kilku turach”; liczba 10 to nasz wybór, stała `SUZERAINTY_BONUS_RENEWAL_TURNS`).** Inaczej darmowe `Zwolnij wasala` pozwalałoby w jednej turze w kółko zwalniać i przyjmować wasala.
   - 10 tur liczy się **od tury, w której dany bonus ostatnio faktycznie przyznano**, osobno dla premii i dla spadku napięcia. Bonus z tury T wraca w turze T+10.
   - Przyjęcie i zwolnienie działają także wcześniej, tylko bez bonusu, i nie przesuwają terminu.
   - Liczy się para, bez względu na to, kto w niej jest patronem.
   - Zwolnienie przy napięciu bliskim zera też zużywa spadek.
3. **Rewanż trwa 10 pełnych tur po turze interdyktu (użytkownik).** NPC rzuca w rozliczeniu tury T, więc potępiony gracz ma tury T+1…T+10. Granica zostaje wyłączna, ale przesuwa się o jeden: `interdict_grievance_until = T + 11`, a UI pokazuje wartość minus 1. Ta sama reguła obowiązuje po interdykcie gracza; potępiony NPC może wtedy odpowiedzieć już w rozliczeniu tury T. Trzy testy przypinające starą granicę zmienia Task 1. Zagrożenie +15 zostaje przy 10 rozliczeniach (T…T+9), bo działa tylko w rozliczeniu.
4. **Interdykt gracza zdejmuje 20-turową ochronę z potępionej religii, tak jak wojna i kaznodzieje (użytkownik).** UI ostrzega tym samym zdaniem w oknie potwierdzenia, dopóki ochrona działa. Dołączenie do cudzego potępienia ochrony nie zdejmuje. Czy NPC użyje wtedy Rewanżu (sprawdzone w kodzie, nieuruchamiane):
   - Tak, jeśli graniczy z graczem, napięcie po interdykcie wynosi co najmniej 70 i nie zaszła inna blokada wojny. Rzut to 20% na turę, więc przy stale spełnionych warunkach używa go około 9 na 10 potępionych.
   - NPC bierze pierwszy dostępny CB: osiowe, `stlumienie_herezji`, `rewanz`, `border_dispute`. Przy osiach startowych islam i Zachód mają wcześniej `nawrocenie_mieczem`, więc Rewanżu nie użyją. Pozostałe pięć religii z prowincjami nie ma CB z osi i weźmie Rewanż.
   - Rewanż nie otwiera wojen, których nie otworzyłby spór graniczny. Jest od niego tańszy (10 zamiast 20) i ma premię do siły.
   - Przy napięciach startowych jeden interdykt wystarcza praktycznie tylko graczowi grającemu islamem: Bizancjum 65→85, Zoroastryzm 80→100, Religie Arabskie 75→95. W innych parach sąsiadów potrzeba kaznodziejów albo drugiego interdyktu, a ten jest możliwy najwcześniej po 10 turach.
5. Dołączanie do cudzego potępienia działa także w pierwszych 20 turach, bo ochrona dotyczy rzucania. Do tury 20 wywoła je interdykt gracza albo sprowokowanej religii.
6. +15 zagrożenia nie sumuje się. Kolejny interdykt, także innego autora, tylko odnawia 10 tur.
7. „W ostatnich 10 turach”: różnica tur najwyżej 10, niezależnie kto wojnę zaczął i jak się skończyła. „Najwcześniej po 10 turach”: różnica co najmniej 10.
8. Losowanie: jeden rzut 25% na NPC i turę, tylko gdy ma dozwolony cel. Przy kilku powodach cel z największym napięciem. Religii, która już przegrała, nie potępi nikt, także gracz: odrzuca to wspólna bramka (`target_defeated`).
9. Potępienie samo nie tworzy koalicji, bo `evaluate_coalitions` patrzy tylko na religie prowadzące wojnę zaczepną. Z dwiema takimi wojnami wskaźnik wynosi 55, więc koalicja powstaje przy dwóch zamiast trzech.
10. Interdykty między NPC nie trafiają do podsumowania tury. Gracz widzi interdykt przeciw sobie, kto do niego dołączył i propozycję dołączenia.
11. Przed rzuceniem interdyktu okno potwierdzenia wymienia religie, które dołączą. Zdarzeń sprzed końca tury podsumowanie nie pokazuje.
12. Próg napięcia 50 sprawdzamy w chwili rzucenia. Przed otwarciem okienka napięcie spada o 1, więc ponowne sprawdzenie gubiłoby propozycje na granicy. Okienko sprawdza jeszcze klęskę, sojusz i wasalstwo.
13. Po zerwaniu sojuszu wspólna koalicja nadal blokuje wojnę, zgodnie z istniejącą bramką.
14. Przy wyczerpaniu do wspólnego tekstu dochodzi zdanie, że Rewanż i tak wygaśnie po turze N. Jest prawdziwe zawsze, także gdy blokada minęłaby wcześniej.
15. Przycisk `Sojusz` znika, gdy sojusz trwa; w jego miejscu jest `Zerwij sojusz`.
16. **NPC nie potępia własnego sojusznika, patrona ani wasala (użytkownik).** Gracza to nie wiąże. Tę samą więź (`DiplomacyManager.has_bond`) sprawdza dołączanie.
17. **NPC nie rzuca interdyktu na religię, z którą prowadzi wojnę.** Może to zrobić po jej końcu, bo zakończona wojna jest powodem przez 10 tur. Gracza to nie wiąże. Dołączyć do cudzego potępienia można także w trakcie wojny z potępionym.
18. **Tę samą religię można potępić raz na 10 tur; gracza i NPC wiąże ten sam limit (użytkownik).** Po interdykcie w turze T kolejny jest możliwy od T+10. Limit jest kierunkowy: liczy się para autor → potępiony, więc nie dotyczy innych celów ani innych autorów. Pilnuje go wspólna bramka (`repeat`) i jedna stała `DiplomacyManager.INTERDICT_REPEAT_TURNS`. Przycisk jest wtedy nieaktywny i podaje pierwszą dozwoloną turę.

## Zasady

- Identyfikatory po angielsku, teksty UI i komentarze po polsku z pełnymi znakami. Wcięcia tabulatorami. Węzły przez `%Name`. Sygnały przez `emit_signal("nazwa")`.
- Bloki `diff` są względem stanu po poprzednim zadaniu: `-` usuń, `+` dodaj, reszta to kontekst. „Nowy plik” to cała treść, „dopisz” oznacza koniec pliku.
- Komenda testów (`TEST`), z katalogu repo:
  `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`
- Po dodaniu pliku `.gd` uruchom `godot --headless --path . --import` i commituj też jego `.uid`.
- Plik testów, który się nie parsuje, GUT po cichu pomija. Zawsze porównuj liczbę skryptów i testów.
- **Stan wyjściowy (sprawdzony uruchomieniem): 82 skrypty / 1185 testów, PASS.**
- **Liczby po zadaniach są WYLICZONE, nie zmierzone.** Prototyp na kopii repo był zablokowany, więc kodu z tego planu nikt nie uruchamiał:

| Po zadaniu | Skrypty | Testy |
|---|---|---|
| 1 | 82 | 1186 (+1) |
| 2 | 83 | 1192 (+6) |
| 3 | 83 | 1203 (+11) |
| 4 | 83 | 1208 (+5) |
| 5 | 83 | 1213 (+5) |
| 6 | 83 | 1214 (+1) |
| 7 | 83 | 1217 (+3) |
| 8 | 83 | 1220 (+3) |
| 9 | 83 | 1227 (+7) |
| 10 | 81 | 1214 (+1, −14) |

- Gdy test nie przechodzi, najpierw sprawdź, czy błąd nie jest w teście z planu. Popraw go bez osłabiania asercji i zgłoś różnicę.
- `tests/engine/test_full_game.gd` ma przechodzić **bez zmian**. Jeśli bierna partia kończy się przed turą 40, zatrzymaj się i zgłoś; nie zmieniaj progów.
- Nigdy `git add -A`; pliki dodawaj po nazwie. `cmux-assets/` zostaje poza repo.
- Każdy commit z tego planu kończy się, po pustej linii, linią:
  `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`
- Poza zakresem: dyplomacja NPC (etap 6), sojusze obronne i kontratak (7), cechy religii (8), zapowiedzi i strojenie (9).

## Stan silnika, na którym opiera się plan (sprawdzony w kodzie)

- `proclaim_interdict` już daje +20 napięcia, −25 zaufania i urazę do tury T+10 (wyłącznie, czyli o turę za krótko). Nowa uraza nadpisuje starą.
- Ochronę pierwszych 20 tur zdejmuje wpis w `GameState.provoked_by_player`; dziś robią go tylko `WarManager.declare_war` i `PreacherManager`. Ostrzeżenie (`ProvinceActions.AGGRESSION_WARNING`) testy porównują ze stałą, nie z tekstem.
- Rewanż wymaga dziś osi C poniżej 30 (`WarManager.available_casus_belli`). NPC wypowiada wojnę z pierwszym dostępnym CB, tylko sąsiadowi i przy napięciu co najmniej 70; Rewanż tego nie zmienia.
- Każda wojna kończy się w `WarManager._end_war`, przy pokoju i przy klęsce.
- `RelationState` jest wspólny dla pary, więc limit powtórki (kierunkowy) trzyma `Religion`.
- `turn_events` czyści początek tury: podsumowanie pokazuje tylko to, co stało się w rozliczeniu.
- `ActionPanel` ukrywa Rewanż przy każdej blokadzie, a ramka pisze wtedy dalej, że jest dostępny. Kropkę na zakładce Świat i znak ⚠ na liście daje już sama uraza.
- `VictoryManager.update_counters` zeruje `vassalage_turns` na końcu tury, gdy patrona nie ma. Jawne zerowanie jest potrzebne przy powrocie pod patronat w tej samej turze.

### Istniejące testy do zmiany

| Test | Dlaczego | Zadanie |
|---|---|---|
| `test_war_manager.gd::test_cb_rewanz_blocked_when_exclusivism_too_low` | warunek doktryny znika | 1: odwrócona asercja |
| `test_diplomacy_manager.gd:1651` (`test_proclaim_interdict_records_grievance_on_target`), `:1664` (`test_proclaim_interdict_overwrites_previous_grievance`), `test_war_manager.gd:964` (integracja Rewanżu) | przypinają starą granicę T+10 | 1: `+ 1` w oczekiwanej wartości |
| `test_turn_summary.gd::test_every_event_kind_has_a_text` | dwa nowe zdarzenia | 6 |
| `test_action_panel.gd` (`ACTION_BUTTONS`) | nowe przyciski | 8, 9 |
| `test_province_detail_header.gd::test_header_renders_resources` | złoto i żywność znikają | 10 |
| `test_faith_tab.gd` (2 testy), `test_doctrine_actions.gd::test_requirement_text_clears_the_scrollbar` | `%DoctrineList` znika | 10 |
| `test_idea_inbox.gd` (2 testy przewijania) | bez listy zawartość jest za niska, by przewinąć o 200 px (oszacowane) | 10: niższe okno |
| `test_doctrine_list.gd`, `test_doctrine_row.gd`, 2 pierwsze testy `test_doctrine_info_parity.gd` | dotyczą usuniętych klas i stałej | 10: usunięte |

Limit powtórki interdyktu nie wymaga zmian w istniejących testach: żaden nie rzuca dwóch udanych interdyktów tego samego autora na ten sam cel. W `test_integration_people_council_protects_against_interdict` pierwsza próba jest odrzucona, a odrzucona nie uruchamia limitu.

Testy z ustalonym ziarnem (`test_war_reachability`, `test_full_game`, `test_coptic_citadel`, `test_doctrine_reachability`) mogą dostać inny ciąg losowy od pierwszego powodu do interdyktu. Gdy któryś padnie po Tasku 3, zatrzymaj się i zgłoś.

## Pliki

| Plik | Odpowiedzialność po zmianie |
|---|---|
| `scripts/engine/DiplomacyManager.gd` | bramka interdyktu, skutki, dołączanie, zerwanie sojuszu, wyjście z wasalstwa |
| `scripts/engine/WarManager.gd` | Rewanż bez doktryny, tura końca wojny |
| `scripts/engine/AIManager.gd` | powód, cel (bez sojusznika, patrona i wasala) i szansa interdyktu NPC |
| `scripts/engine/TurnManager.gd` | krok interdyktów NPC, czyszczenie propozycji |
| `scripts/engine/Religion.gd`, `RelationState.gd`, `GameState.gd` | nowe pola |
| `scripts/ui/dialogs/WarDecisionDialog.gd`, `scripts/ui/MainShell.gd` | propozycja `Dołącz` / `Nie` |
| `scripts/ui/TurnSummary.gd` | teksty o interdyktach |
| `scripts/ui/world/ActionPanel.gd` + `.tscn`, `scripts/ui/map/ProvinceActions.gd` | Rewanż z powodem blokady, trzy nowe akcje, wspólne ostrzeżenie o utracie ochrony, informacja o odnowieniu premii |
| `scripts/ui/Header.gd`, `scripts/ui/map/ProvinceDetailHeader.gd`, `scripts/ui/faith/FaithTab.gd` + sceny | sprzątanie |
| `tests/engine/test_interdicts.gd` (nowy) | reguły interdyktów, dołączania i zrywania więzi |

---

## Chunk 1: silnik interdyktów

### Task 0: pomiar „przed”

- [ ] **Step 1:** `TEST` — PASS, 82 / 1185.
- [ ] **Step 2:** Zapisz jako `/tmp/s5b-measure.gd`. Ten sam plik działa przed zmianami i po nich, bo nowe pola czyta przez `get`:

```gdscript
extends SceneTree

const PLAYABLE: Array[String] = ["islam", "western_christianity", "eastern_christianity",
	"zoroastrianism", "coptic_christianity", "arabian_paganism", "slavic_paganism"]
const SEEDS := 10

func _initialize() -> void:
	for player_id: String in PLAYABLE:
		_series(player_id)
	quit()

func _new_game(player_id: String) -> Node:
	var gs: Node = load("res://scripts/engine/GameState.gd").new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	RelationLoader.apply_from_file(gs, "res://data/relations_historical.json")
	return gs

func _series(player_id: String) -> void:
	var results := {}
	var ends: Array[int] = []
	var rows := {"interdykty": [], "przeciw graczowi": [], "dołączenia NPC": [], "propozycje dla gracza": [],
		"1. interdykt": [], "wojny": [], "wojny Rewanż": [], "koalicje": []}
	for seed_value in range(1, SEEDS + 1):
		seed(seed_value)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var gs := _new_game(player_id)
		var tm := TurnManager.new()
		tm.set_ai_override(AIManager.new(rng))
		var player: Religion = gs.get_player_religion()
		var counts := {}
		for key: String in rows:
			counts[key] = 0
		counts["1. interdykt"] = -1
		var seen_wars := {}
		var seen_coalitions := {}
		while not gs.is_game_over() and player.defeated_at_turn == -1 and gs.current_turn <= 200:
			var turn: int = gs.current_turn
			tm.process_turn(gs)
			for event: Dictionary in gs.turn_events:
				if event["kind"] == "interdict":
					counts["interdykty"] += 1
					counts["przeciw graczowi"] += int(event["to_id"] == player_id)
					if counts["1. interdykt"] == -1:
						counts["1. interdykt"] = turn
				elif event["kind"] == "condemnation_joined":
					counts["dołączenia NPC"] += 1
			var offers: Variant = gs.get("pending_condemnations")	# null przed zmianami
			counts["propozycje dla gracza"] += 0 if offers == null else offers.size()
			for war: War in gs.active_wars:
				if not seen_wars.has(war):
					seen_wars[war] = true
					counts["wojny"] += 1
					counts["wojny Rewanż"] += int(war.casus_belli == "rewanz")
			for coalition: Coalition in gs.active_coalitions:
				if not seen_coalitions.has(coalition):
					seen_coalitions[coalition] = true
					counts["koalicje"] += 1
		var result: String = "bez wyniku"
		if gs.game_outcome != null:
			result = "%s/%s" % [gs.game_outcome.winner_id, gs.game_outcome.reason]
		elif player.defeated_at_turn != -1:
			result = "porażka %s" % player.defeated_reason
		results[result] = results.get(result, 0) + 1
		ends.append(gs.current_turn)
		for key: String in rows:
			rows[key].append(counts[key])
		gs.free()
	print("%s | %s | koniec %s" % [player_id, results, ends])
	for key: String in rows:
		print("    %s: %s" % [key, rows[key]])
```

- [ ] **Step 3:** W tle: `godot --headless --path . -s /tmp/s5b-measure.gd > /tmp/s5b-measure-before.log 2>&1`. Oczekiwane: 7 bloków po 10 partii, brak `SCRIPT ERROR`, interdykty wszędzie 0. Bez commita.

### Task 1: Rewanż bez warunku doktryny, przez 10 pełnych tur

**Files:** Modify `scripts/engine/WarManager.gd:94-102`, `scripts/engine/DiplomacyManager.gd:94-98` i `proclaim_interdict`; Test `tests/engine/test_war_manager.gd:685-708, 964`, `tests/engine/test_diplomacy_manager.gd:1651, 1664`

- [ ] **Step 1: testy.** Zastąp `test_cb_rewanz_blocked_when_exclusivism_too_low`:

```gdscript
func test_cb_rewanz_does_not_depend_on_doctrine() -> void:
	var gs := _make_state()
	var wm := WarManager.new()
	var att: Religion = gs.get_religion("islam")
	var def: Religion = gs.get_religion("western_christianity")
	att.interdict_grievance_from_id = "western_christianity"
	att.interdict_grievance_until = gs.current_turn + 5
	for c: float in [0.0, 50.0, 100.0]:
		_pin_axes(att, 50.0, 50.0, c, 50.0)
		assert_true("rewanz" in wm.available_casus_belli(att, def, gs), "C=%s" % c)
```

  Test wyżej (`test_cb_rewanz_unlocked_when_grievance_active_and_exclusivism_high`) przemianuj na `test_cb_rewanz_unlocked_when_grievance_active`, a w jego asercji zostaw opis „Rewanż dostępny przy aktywnej urazie”. Pod nim dopisz:

```gdscript
func test_rewanz_lasts_ten_full_turns_after_the_interdict() -> void:
	var gs := _make_state()
	var wm := WarManager.new()
	gs.current_turn = 30
	gs.get_religion("islam").prestige = 100
	assert_true(DiplomacyManager.new().proclaim_interdict(gs, "islam", "judaism"))
	for row: Array in [[31, true], [40, true], [41, false]]:
		gs.current_turn = row[0]
		assert_eq("rewanz" in wm.available_casus_belli(gs.get_religion("judaism"), gs.get_religion("islam"), gs),
			row[1], "tura %d" % row[0])
```

  Stara granica w trzech asercjach zmienia się jawnie. `test_diplomacy_manager.gd`, w `test_proclaim_interdict_records_grievance_on_target` i `test_proclaim_interdict_overwrites_previous_grievance`:

```diff
-	assert_eq(target.interdict_grievance_until, t_before + DiplomacyManager.GRIEVANCE_WINDOW_TURNS)
+	assert_eq(target.interdict_grievance_until, t_before + DiplomacyManager.GRIEVANCE_WINDOW_TURNS + 1)
```

```diff
-	assert_eq(target.interdict_grievance_until, gs.current_turn + DiplomacyManager.GRIEVANCE_WINDOW_TURNS, "okno zresetowane")
+	assert_eq(target.interdict_grievance_until, gs.current_turn + DiplomacyManager.GRIEVANCE_WINDOW_TURNS + 1, "okno zresetowane")
```

  `test_war_manager.gd:964`:

```diff
-	assert_eq(grievance_turn, gs.current_turn + DiplomacyManager.GRIEVANCE_WINDOW_TURNS)
+	assert_eq(grievance_turn, gs.current_turn + DiplomacyManager.GRIEVANCE_WINDOW_TURNS + 1)
```

- [ ] **Step 2:** `TEST` — FAIL dla `C=50` i `C=100`, dla tury 40 i w trzech zmienionych asercjach.
- [ ] **Step 3: kod.** `WarManager.gd`:

```diff
 	   and attacker.interdict_grievance_from_id == defender.id \
-	   and attacker.interdict_grievance_until > state.current_turn \
-	   and attacker.get_axis("C") < DiplomacyManager.GRIEVANCE_EKSKLUZYWIZM_THRESHOLD:
+	   and attacker.interdict_grievance_until > state.current_turn:
 		result.append("rewanz")
```

  `DiplomacyManager.gd`, stałe:

```diff
-# Operator `>` (strict) — analogicznie do interdict_immunity_until z Plan 06.
-# Skutek: jeśli grievance_until = T+10, CB Rewanż dostępne w turach T+1..T+9 (efektywnie 9 tur okna).
+# Pełne tury po turze interdyktu T: Rewanż działa do T+10 włącznie. interdict_grievance_until = T+11
+# jest granicą wyłączną, więc ostatnia tura to wartość minus 1.
 const GRIEVANCE_WINDOW_TURNS := 10
-const GRIEVANCE_EKSKLUZYWIZM_THRESHOLD := 30.0	 # C<30 (Ekskluzywizm>70) — konsumowane przez WarManager.available_casus_belli
```

  W `proclaim_interdict` do wartości przypisywanej do `target.interdict_grievance_until` dodaj `+ 1`:

```gdscript
	target.interdict_grievance_until = state.current_turn + GRIEVANCE_WINDOW_TURNS + 1
```

- [ ] **Step 4:** `TEST` — PASS, 82 / 1186.
- [ ] **Step 5:** `git add scripts/engine/WarManager.gd scripts/engine/DiplomacyManager.gd tests/engine/test_war_manager.gd tests/engine/test_diplomacy_manager.gd`, commit `feat: Rewanż bez warunku doktryny, przez 10 pełnych tur (spec 23)`.

### Task 2: bramka interdyktu, wskaźnik zagrożenia, tura końca wojny

**Files:** Create `tests/engine/test_interdicts.gd`; Modify `scripts/engine/Religion.gd`, `RelationState.gd`, `DiplomacyManager.gd`, `WarManager.gd:338`, `scripts/ui/world/ActionPanel.gd:195-205`; Test też `tests/ui/test_action_panel.gd`

- [ ] **Step 1: testy.** Nowy plik `tests/engine/test_interdicts.gd`:

```gdscript
extends GutTest

# Spec 23 etap 5b: interdykty, dołączanie do potępień, wyjście z sojuszu i wasalstwa.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const ISLAM := "islam"
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const COPTS := "coptic_christianity"
const SLAVS := "slavic_paganism"

var dm := DiplomacyManager.new()

# Bez relacji startowych: napięcia i zaufanie ustawia test.
func _state(player_id: String = ISLAM) -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	for religion: Religion in gs.all_religions():
		religion.prestige = 1000
	return gs

func _tension(gs: Node, a: String, b: String, value: float) -> RelationState:
	var rel := dm.get_or_create_relation(gs, a, b)
	rel.military_tension = value
	return rel

func _prestige(gs: Node, id: String) -> int:
	return gs.get_religion(id).prestige

# === Bramka i skutki ===

func test_interdict_gate_names_the_reason() -> void:
	var gs := _state()
	assert_eq(dm.interdict_block_reason(gs, WEST, EAST), "")
	assert_eq(dm.interdict_block_reason(gs, WEST, WEST), "invalid")
	assert_eq(dm.interdict_block_reason(gs, WEST, "nobody"), "invalid")
	gs.get_religion(WEST).prestige = DiplomacyManager.INTERDICT_PRESTIGE_COST - 1
	assert_eq(dm.interdict_block_reason(gs, WEST, EAST), "prestige")
	gs.get_religion(EAST).interdict_immunity_until = gs.current_turn + 1
	assert_eq(dm.interdict_block_reason(gs, WEST, EAST), "immune")
	gs.get_religion(EAST).defeated_at_turn = 1
	assert_eq(dm.interdict_block_reason(gs, WEST, EAST), "target_defeated")
	gs.get_religion(WEST).defeated_at_turn = 1
	assert_eq(dm.interdict_block_reason(gs, WEST, EAST), "game_over")
	assert_false(dm.proclaim_interdict(gs, WEST, EAST))
	assert_eq(gs.get_religion(EAST).interdict_grievance_from_id, "")

func test_condemnation_raises_the_threat_for_ten_turns_without_stacking() -> void:
	var gs := _state()
	gs.current_turn = 30
	assert_true(dm.proclaim_interdict(gs, WEST, EAST))
	assert_true(dm.proclaim_interdict(gs, COPTS, EAST))
	assert_eq(dm.compute_threat_index(gs, EAST), 15.0)
	assert_eq(dm.compute_threat_index(gs, WEST), 0.0)
	gs.current_turn = 39
	assert_eq(dm.compute_threat_index(gs, EAST), 15.0)
	gs.current_turn = 40
	assert_eq(dm.compute_threat_index(gs, EAST), 0.0)

func test_the_player_and_npcs_condemn_the_same_religion_once_per_ten_turns() -> void:
	for source_id: String in [ISLAM, WEST]:
		var gs := _state(ISLAM)
		gs.current_turn = 30
		assert_true(dm.proclaim_interdict(gs, source_id, EAST))
		var prestige := _prestige(gs, source_id)
		for turn: int in [30, 39]:
			gs.current_turn = turn
			assert_eq(dm.interdict_block_reason(gs, source_id, EAST), "repeat", "%s, tura %d" % [source_id, turn])
			assert_false(dm.proclaim_interdict(gs, source_id, EAST))
		assert_eq(_prestige(gs, source_id), prestige, "odrzucony interdykt nic nie kosztuje")
		assert_eq(dm.interdict_block_reason(gs, source_id, COPTS), "", "inny cel bez limitu")
		assert_eq(dm.interdict_block_reason(gs, SLAVS, EAST), "", "inny autor bez limitu")
		gs.current_turn = 40
		assert_true(dm.proclaim_interdict(gs, source_id, EAST), "odrzucona próba nie przesuwa terminu")

func test_every_end_of_a_war_is_remembered() -> void:
	for by_defeat: bool in [false, true]:
		var gs := _state()
		gs.current_turn = 25
		var rel := _tension(gs, SLAVS, EAST, 0.0)
		assert_eq(rel.war_ended_turn, -1)
		var war := War.new()
		war.attacker_id = SLAVS
		war.defender_id = EAST
		gs.active_wars.append(war)
		if by_defeat:
			WarManager.new().force_loss(war, EAST, gs)
		else:
			WarManager.new().conclude_peace(war, {}, gs)
		assert_eq(rel.war_ended_turn, 25, "klęska: %s" % by_defeat)
```

  Dopisz do `tests/ui/test_action_panel.gd`:

```gdscript
func test_interdict_on_a_defeated_religion_is_blocked_with_a_reason():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 100
	var p := await _instance(state, "western_christianity")
	assert_false(p.get_node("%InterdictButton").disabled)
	state.get_religion("western_christianity").defeated_at_turn = 1
	p.refresh()
	assert_true(p.get_node("%InterdictButton").disabled)
	assert_eq(p.get_node("%InterdictButton").tooltip_text, "Ta religia już przegrała.")

func test_interdict_button_says_when_the_religion_can_be_condemned_again():
	var state := _make_state()
	add_child_autofree(state)
	state.current_turn = 5
	state.get_player_religion().prestige = 100
	var p := await _instance(state, "western_christianity")
	var button: Button = p.get_node("%InterdictButton")
	button.emit_signal("pressed")
	p.get_node("%ConfirmDialog").emit_signal("confirmed")
	p.get_node("%ConfirmDialog").hide()
	assert_true(button.disabled)
	assert_eq(button.tooltip_text, "Tę religię możesz potępić ponownie od tury 15.")
	p.set_target("eastern_christianity")
	assert_false(button.disabled, "inna religia bez limitu")
	p.set_target("western_christianity")
	state.current_turn = 14
	p.refresh()
	assert_true(button.disabled)
	state.current_turn = 15
	p.refresh()
	assert_false(button.disabled)
```

- [ ] **Step 2:** `TEST` — nowy skrypt się nie parsuje albo pada (brak `interdict_block_reason`, `war_ended_turn`), a dwa testy UI padają, bo przycisk jest aktywny.
- [ ] **Step 3: pola.** W `Religion.gd` po `interdict_grievance_until`:

```gdscript
@export var condemned_until: int = 0		# tura, do której (wyłącznie) potępienie podnosi wskaźnik zagrożenia
@export var last_interdicts: Dictionary = {}	# potępiona religia → tura naszego ostatniego interdyktu
```

  W `RelationState.gd` na końcu:

```gdscript
@export var war_ended_turn: int = -1			# tura końca ostatniej wojny tej pary; -1 = nie było
```

- [ ] **Step 4: `DiplomacyManager.gd`.** Po `GRIEVANCE_WINDOW_TURNS`:

```gdscript
# --- Potępienie (spec 23, etap 5b) ---
const CONDEMNATION_THREAT := 15.0
const CONDEMNATION_TURNS := 10	# rozliczenia tur T..T+9; granica wyłączna
const INTERDICT_REPEAT_TURNS := 10	# po interdykcie w turze T ten sam autor potępi tę religię znowu od T+10
```

```diff
 			threat += THREAT_PER_PASSIVE_WAR
+	var religion: Religion = state.get_religion(religion_id)
+	if religion != null and religion.condemned_until > state.current_turn:
+		threat += CONDEMNATION_THREAT
 	return clampf(threat, 0.0, THREAT_MAX)
```

  Całe `proclaim_interdict` zastąp:

```gdscript
# "" = można rzucić; inaczej "invalid" | "game_over" | "target_defeated" | "immune" | "repeat" | "prestige". Wspólna bramka gracza, AI i UI.
func interdict_block_reason(state: Node, source_id: String, target_id: String) -> String:
	var source: Religion = state.get_religion(source_id)
	var target: Religion = state.get_religion(target_id)
	if source == null or target == null or source_id == target_id:
		return "invalid"
	if state.is_game_over() or source.defeated_at_turn != -1:
		return "game_over"
	if target.defeated_at_turn != -1:
		return "target_defeated"
	# Świeży Sobór Ludowy chroni przed interdyktem (Plan 06).
	if target.interdict_immunity_until > state.current_turn:
		return "immune"
	if source.last_interdicts.has(target_id) \
			and state.current_turn < int(source.last_interdicts[target_id]) + INTERDICT_REPEAT_TURNS:
		return "repeat"
	if source.prestige < INTERDICT_PRESTIGE_COST:
		return "prestige"
	return ""

func proclaim_interdict(state: Node, source_id: String, target_id: String) -> bool:
	if interdict_block_reason(state, source_id, target_id) != "":
		return false
	var source: Religion = state.get_religion(source_id)
	var target: Religion = state.get_religion(target_id)
	var rel := get_or_create_relation(state, source_id, target_id)
	source.add_prestige(-INTERDICT_PRESTIGE_COST)
	source.last_interdicts[target_id] = state.current_turn
	rel.military_tension = clampf(rel.military_tension + INTERDICT_TENSION_INCREASE, 0.0, 100.0)
	rel.theological_trust = clampf(rel.theological_trust - INTERDICT_TRUST_DECREASE, 0.0, 100.0)
	# Nowa uraza zastępuje poprzednią; daje CB Rewanż przeciw autorowi.
	target.interdict_grievance_from_id = source_id
	target.interdict_grievance_until = state.current_turn + GRIEVANCE_WINDOW_TURNS + 1
	target.condemned_until = state.current_turn + CONDEMNATION_TURNS
	return true
```

- [ ] **Step 5: `WarManager._end_war`:**

```diff
 	state.active_wars.erase(war)
+	DiplomacyManager.new().get_or_create_relation(state, war.attacker_id, war.defender_id).war_ended_turn = state.current_turn
```

- [ ] **Step 6: `ActionPanel.gd`.** UI korzysta z tej samej bramki. Usuń `_interdict_available`, zmień jego wywołanie i podpowiedź:

```diff
-	_interdict_btn.disabled = not _interdict_available(player, target)
+	_interdict_btn.disabled = DiplomacyManager.new().interdict_block_reason(state, player.id, target.id) != ""
```

```gdscript
func _interdict_tooltip(player: Religion, target: Religion) -> String:
	match DiplomacyManager.new().interdict_block_reason(state, player.id, target.id):
		"": return "Interdykt (15⚑) — wymaga potwierdzenia"
		"prestige": return "Brak prestiżu (potrzeba 15)"
		"target_defeated": return "Ta religia już przegrała."
		"immune": return "Religia odporna na interdykt do tury %d" % (target.interdict_immunity_until - 1)
		"repeat": return "Tę religię możesz potępić ponownie od tury %d." % (
			int(player.last_interdicts[target.id]) + DiplomacyManager.INTERDICT_REPEAT_TURNS)
	return "Niedostępne."
```

- [ ] **Step 7:** `godot --headless --path . --import`, `TEST` — PASS, 83 / 1192.
- [ ] **Step 8:** `git add tests/engine/test_interdicts.gd tests/engine/test_interdicts.gd.uid scripts/engine/Religion.gd scripts/engine/RelationState.gd scripts/engine/DiplomacyManager.gd scripts/engine/WarManager.gd scripts/ui/world/ActionPanel.gd tests/ui/test_action_panel.gd`, commit `feat: bramka interdyktu i zagrożenie potępionego (spec 23)`.

### Task 3: interdykty NPC i prowokacja

**Files:** Modify `scripts/engine/AIManager.gd`, `scripts/engine/TurnManager.gd`, `scripts/engine/DiplomacyManager.gd`, `scripts/engine/GameState.gd:19` (komentarz); Test `tests/engine/test_interdicts.gd`

- [ ] **Step 1: testy.** Dopisz:

```gdscript
# === Interdykty NPC ===

class EagerInterdictAI extends AIManager:
	func should_interdict() -> bool:
		return true

func _add_mission(gs: Node, source_id: String, province_id: String) -> void:
	var mission := PreacherMission.new()
	mission.source_id = source_id
	mission.province_id = province_id
	mission.turns_remaining = PreacherManager.MISSION_TURNS
	gs.preacher_missions.append(mission)

func _target(gs: Node, npc_id: String) -> String:
	return AIManager.new().choose_interdict_target(gs, gs.get_religion(npc_id))

func _turn_manager() -> TurnManager:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var tm := TurnManager.new()
	tm.set_ai_override(EagerInterdictAI.new(rng))
	return tm

func test_preachers_on_own_land_are_a_reason_from_tension_50() -> void:
	var gs := _state()
	var rel := _tension(gs, EAST, WEST, 50.0)
	assert_eq(_target(gs, EAST), "", "samo napięcie to za mało")
	_add_mission(gs, WEST, "tracja")
	assert_eq(_target(gs, EAST), WEST)
	assert_eq(_target(gs, WEST), "", "powód ma tylko właściciel ziemi")
	rel.military_tension = 49.9
	assert_eq(_target(gs, EAST), "")

func test_a_war_is_a_reason_for_ten_turns_after_it_ends() -> void:
	var gs := _state()
	gs.current_turn = 40
	var rel := _tension(gs, EAST, WEST, 60.0)
	for row: Array in [[40, WEST], [30, WEST], [29, ""], [-1, ""]]:
		rel.war_ended_turn = row[0]
		assert_eq(_target(gs, EAST), row[1], "koniec wojny w turze %d" % row[0])

func test_the_same_religion_is_condemned_again_after_ten_turns() -> void:
	var gs := _state()
	gs.current_turn = 30
	_tension(gs, EAST, WEST, 60.0)
	_add_mission(gs, WEST, "tracja")
	assert_true(dm.proclaim_interdict(gs, EAST, WEST))
	gs.current_turn = 39
	assert_eq(_target(gs, EAST), "")
	gs.current_turn = 40
	assert_eq(_target(gs, EAST), WEST)

func test_npc_condemns_the_most_hated_target_it_may() -> void:
	var gs := _state()
	_tension(gs, EAST, WEST, 60.0)
	_tension(gs, EAST, SLAVS, 80.0)
	_add_mission(gs, WEST, "karthago")
	_add_mission(gs, SLAVS, "tracja")
	assert_eq(_target(gs, EAST), SLAVS)
	gs.get_religion(SLAVS).defeated_at_turn = 1
	assert_eq(_target(gs, EAST), WEST)
	gs.get_religion(EAST).prestige = DiplomacyManager.INTERDICT_PRESTIGE_COST - 1
	assert_eq(_target(gs, EAST), "")

func test_npc_condemns_with_a_25_percent_chance() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var reference := RandomNumberGenerator.new()
	reference.seed = 1
	var ai := AIManager.new(rng)
	var cast := 0
	for i in 100:
		var expected := reference.randf() < 0.25
		assert_eq(ai.should_interdict(), expected)
		cast += int(expected)
	assert_between(cast, 1, 99, "próba obejmuje oba wyniki")

func test_grace_turns_allow_only_an_answer_to_the_player() -> void:
	var gs := _state(WEST)
	_tension(gs, EAST, WEST, 60.0)
	_tension(gs, EAST, SLAVS, 90.0)
	_add_mission(gs, WEST, "karthago")
	_add_mission(gs, SLAVS, "tracja")
	gs.current_turn = TurnManager.NPC_GRACE_TURNS
	_turn_manager()._npc_proclaim_interdicts(gs)
	assert_eq(gs.get_religion(WEST).interdict_grievance_from_id, "", "bez prowokacji")
	assert_eq(gs.get_religion(SLAVS).interdict_grievance_from_id, "")
	gs.provoked_by_player[EAST] = true
	_turn_manager()._npc_proclaim_interdicts(gs)
	assert_eq(gs.get_religion(WEST).interdict_grievance_from_id, EAST)
	assert_eq(gs.get_religion(SLAVS).interdict_grievance_from_id, "", "tylko przeciw graczowi")
	gs.current_turn += 1
	_turn_manager()._npc_proclaim_interdicts(gs)
	assert_eq(gs.get_religion(SLAVS).interdict_grievance_from_id, EAST, "po ochronie przeciw każdemu")

func test_the_turn_runs_npc_interdicts() -> void:
	var gs := _state()
	gs.current_turn = TurnManager.NPC_GRACE_TURNS + 1
	_tension(gs, EAST, WEST, 60.0)
	_add_mission(gs, WEST, "karthago")
	_turn_manager().process_turn(gs)
	assert_eq(gs.get_religion(WEST).interdict_grievance_from_id, EAST)

func test_npc_never_condemns_its_ally_patron_or_vassal() -> void:
	for bond: String in ["none", "alliance", "patron", "vassal"]:
		var gs := _state()
		var rel := _tension(gs, EAST, WEST, 60.0)
		_add_mission(gs, WEST, "karthago")
		match bond:
			"alliance": rel.alliance_active = true
			"patron": gs.get_religion(EAST).suzerain_id = WEST
			"vassal": gs.get_religion(WEST).suzerain_id = EAST
		assert_eq(_target(gs, EAST), WEST if bond == "none" else "", bond)

func test_npc_does_not_condemn_a_religion_it_is_at_war_with() -> void:
	var gs := _state()
	var rel := _tension(gs, EAST, WEST, 60.0)
	_add_mission(gs, WEST, "karthago")
	var war := War.new()
	war.attacker_id = WEST
	war.defender_id = EAST
	gs.active_wars.append(war)
	assert_eq(_target(gs, EAST), "")
	WarManager.new().conclude_peace(war, {}, gs)
	rel.military_tension = 60.0
	assert_eq(_target(gs, EAST), WEST, "po wojnie znowu wolno")

# === Interdykt gracza a ochrona pierwszych tur ===

func test_only_a_successful_interdict_of_the_player_provokes() -> void:
	var gs := _state()
	gs.get_religion(ISLAM).prestige = 0
	assert_false(dm.proclaim_interdict(gs, ISLAM, EAST))
	assert_true(dm.proclaim_interdict(gs, WEST, ISLAM))
	assert_true(gs.provoked_by_player.is_empty())
	gs.get_religion(ISLAM).prestige = 1000
	assert_true(dm.proclaim_interdict(gs, ISLAM, EAST))
	assert_eq(gs.provoked_by_player, {EAST: true})

# Bizancjum graniczy z islamem i nie ma CB z osi, więc pierwszy na jego liście jest Rewanż.
func test_condemned_neighbour_answers_the_player_with_rewanz_in_the_grace_turns() -> void:
	var gs := _state()
	var rel := _tension(gs, EAST, ISLAM, 100.0)
	var tm := _turn_manager()
	for i in 100:	# szansa 20% na próbę
		tm._npc_declare_wars(gs)
	assert_eq(gs.active_wars.size(), 0, "bez interdyktu działa ochrona")
	rel.military_tension = 50.0
	assert_true(dm.proclaim_interdict(gs, ISLAM, EAST))
	assert_eq(rel.military_tension, 70.0)
	for i in 100:
		tm._npc_declare_wars(gs)
	assert_eq(gs.current_turn, 1)
	assert_eq(gs.active_wars.size(), 1)
	assert_eq(gs.active_wars[0].attacker_id, EAST)
	assert_eq(gs.active_wars[0].defender_id, ISLAM)
	assert_eq(gs.active_wars[0].casus_belli, "rewanz")
```

- [ ] **Step 2:** `TEST` — FAIL (brak `choose_interdict_target`, pusty `provoked_by_player`). `test_interdicts.gd` może się nie sparsować i zniknąć z licznika (82 skrypty zamiast 83); to też jest oczekiwany FAIL.
- [ ] **Step 3: `AIManager.gd`.** Stałe po `AI_REACT_CHANCE`, funkcje na końcu pliku:

```gdscript
# === Spec 23 etap 5b: interdykty ===
const AI_INTERDICT_TENSION := 50.0
const AI_INTERDICT_CHANCE := 0.25	# na turę, gdy jest kogo potępić
const AI_INTERDICT_WAR_MEMORY_TURNS := 10
```

```gdscript
# Osobno, żeby testy mogły wyłączyć los.
func should_interdict() -> bool:
	return rng.randf() < AI_INTERDICT_CHANCE

# Kaznodzieje tej religii na naszej ziemi albo niedawno zakończona z nią wojna.
func has_interdict_reason(state: Node, religion: Religion, target: Religion) -> bool:
	var rel := DiplomacyManager.new().get_or_create_relation(state, religion.id, target.id)
	if rel.military_tension < AI_INTERDICT_TENSION:
		return false
	if rel.war_ended_turn != -1 and state.current_turn - rel.war_ended_turn <= AI_INTERDICT_WAR_MEMORY_TURNS:
		return true
	return state.preacher_missions.any(func(mission: PreacherMission) -> bool:
		return mission.source_id == target.id \
				and state.province_graph.get_province(mission.province_id).owner == religion.id)

# Dozwolony cel z największym napięciem; "" = żaden. only_id != "" zawęża wybór do jednej religii.
func choose_interdict_target(state: Node, religion: Religion, only_id: String = "") -> String:
	var dm := DiplomacyManager.new()
	var best := ""
	var best_tension := -1.0
	for target: Religion in state.all_religions():
		if target.id == religion.id or (only_id != "" and target.id != only_id):
			continue
		if dm.interdict_block_reason(state, religion.id, target.id) != "" \
				or dm.has_bond(state, religion.id, target.id) \
				or WarManager.new().find_war(religion.id, target.id, state) != null \
				or not has_interdict_reason(state, religion, target):
			continue
		var tension := dm.get_or_create_relation(state, religion.id, target.id).military_tension
		if tension > best_tension:
			best = target.id
			best_tension = tension
	return best
```

- [ ] **Step 4: `TurnManager.gd`:**

```diff
 	_npc_declare_wars(state)
+	_npc_proclaim_interdicts(state)
 	_process_missionaries(state)
```

  Po `_npc_declare_wars`:

```gdscript
func _npc_proclaim_interdicts(state: Node) -> void:
	var ai := _get_ai()
	var dm := DiplomacyManager.new()
	for religion: Religion in state.all_religions():
		if religion.id == state.player_religion_id or religion.defeated_at_turn != -1 or _is_held_back(state, religion):
			continue
		var target_id := ai.choose_interdict_target(state, religion, _only_target(state))
		if target_id != "" and ai.should_interdict():
			dm.proclaim_interdict(state, religion.id, target_id)
```

  Komentarz stałej `NPC_GRACE_TURNS` uzupełnij: „nie zaczynają wojen, misji ani interdyktów”.
- [ ] **Step 5: `DiplomacyManager.gd`.** W `proclaim_interdict`:

```diff
 	source.last_interdicts[target_id] = state.current_turn
+	if source_id == state.player_religion_id:
+		state.provoked_by_player[target_id] = true	# jak wojna i kaznodzieje
```

  Po `proclaim_interdict`:

```gdscript
# Sojusz albo wasalstwo w dowolną stronę. Obie religie muszą istnieć.
func has_bond(state: Node, a_id: String, b_id: String) -> bool:
	if state.get_religion(a_id).suzerain_id == b_id or state.get_religion(b_id).suzerain_id == a_id:
		return true
	return get_or_create_relation(state, a_id, b_id).alliance_active
```

  Komentarz przy `GameState.provoked_by_player` zmień na: „religia → true: gracz ją zaatakował (wojna, kaznodzieje, interdykt), więc nie wiąże jej wobec niego NPC_GRACE_TURNS”.
- [ ] **Step 6:** `TEST` — PASS, 83 / 1203, w tym `test_full_game.gd` bez zmian.
- [ ] **Step 7:** `git add scripts/engine/AIManager.gd scripts/engine/TurnManager.gd scripts/engine/DiplomacyManager.gd scripts/engine/GameState.gd tests/engine/test_interdicts.gd`, commit `feat: NPC rzucają interdykty (spec 23)`.

### Task 4: dołączanie do potępienia

**Files:** Modify `scripts/engine/DiplomacyManager.gd`, `GameState.gd`, `TurnManager.gd`; Test `tests/engine/test_interdicts.gd`, `tests/engine/test_game_state.gd`

- [ ] **Step 1: testy.** Dopisz do `test_interdicts.gd`:

```gdscript
# === Dołączanie do potępienia ===

func test_hostile_npc_joins_unless_bound_to_the_condemned() -> void:
	for case: String in ["joins", "low_tension", "alliance", "patron", "vassal", "defeated"]:
		var gs := _state()
		var rel := _tension(gs, SLAVS, EAST, 50.0)
		var slavs: Religion = gs.get_religion(SLAVS)
		match case:
			"low_tension": rel.military_tension = 49.9
			"alliance": rel.alliance_active = true
			"patron": gs.get_religion(EAST).suzerain_id = SLAVS
			"vassal": slavs.suzerain_id = EAST
			"defeated": slavs.defeated_at_turn = 1
		var before := rel.military_tension
		assert_true(dm.proclaim_interdict(gs, WEST, EAST))
		var joined := case == "joins"
		assert_eq(slavs.prestige, 1005 if joined else 1000, case)
		assert_eq(rel.military_tension, before + 10.0 if joined else before, case)
		assert_eq(_prestige(gs, WEST), 1000 - DiplomacyManager.INTERDICT_PRESTIGE_COST, "autor nie dołącza do siebie")
		assert_eq(_prestige(gs, EAST), 1000)
		assert_eq(gs.get_religion(EAST).interdict_grievance_from_id, WEST, "Rewanż tylko przeciw autorowi")

func test_npcs_join_the_players_interdict_too() -> void:
	var gs := _state()
	_tension(gs, SLAVS, EAST, 60.0)
	_tension(gs, COPTS, EAST, 60.0)
	assert_eq(dm.condemnation_joiners(gs, ISLAM, EAST), [SLAVS, COPTS] as Array[String])
	assert_true(dm.proclaim_interdict(gs, ISLAM, EAST))
	assert_eq(_prestige(gs, SLAVS), 1005)
	assert_eq(_prestige(gs, COPTS), 1005)
	assert_eq(gs.pending_condemnations.size(), 0)

func test_the_player_gets_a_proposal_valid_for_one_turn() -> void:
	var gs := _state()
	var rel := _tension(gs, ISLAM, EAST, 49.0)
	assert_true(dm.proclaim_interdict(gs, COPTS, EAST))	# inny autor, bo ten sam mógłby dopiero po 10 turach
	assert_eq(gs.pending_condemnations.size(), 0, "bez powodu nie ma propozycji")
	rel.military_tension = 50.0
	assert_true(dm.proclaim_interdict(gs, WEST, EAST))
	assert_eq(gs.pending_condemnations, [{"from_id": WEST, "target_id": EAST}] as Array[Dictionary])
	assert_eq(_prestige(gs, ISLAM), 1000, "gracz decyduje sam")
	_turn_manager().process_turn(gs)
	assert_eq(gs.pending_condemnations.size(), 0)

func test_answering_the_proposal() -> void:
	for case: String in ["join", "refuse", "allied_since"]:
		var gs := _state()
		var rel := _tension(gs, ISLAM, EAST, 50.0)
		assert_true(dm.proclaim_interdict(gs, WEST, EAST))
		var offer: Dictionary = gs.pending_condemnations[0]
		rel.military_tension = 49.0	# spadek na koniec tury nie unieważnia propozycji
		rel.alliance_active = case == "allied_since"
		var joined := case == "join"
		assert_eq(dm.answer_condemnation(gs, offer, case != "refuse"), joined, case)
		assert_eq(_prestige(gs, ISLAM), 1005 if joined else 1000, case)
		assert_eq(rel.military_tension, 59.0 if joined else 49.0, case)
		assert_false(dm.answer_condemnation(gs, offer, true), "odpowiada się raz")
		assert_true(gs.provoked_by_player.is_empty(), "dołączenie nie zdejmuje ochrony")
```

  Dopisz do `test_game_state.gd`:

```gdscript
func test_reset_clears_pending_condemnations():
	var gs := _fresh_state()
	gs.pending_condemnations.append({"from_id": "islam", "target_id": "x"})
	gs.reset()
	assert_eq(gs.pending_condemnations.size(), 0)
```

- [ ] **Step 2:** `TEST` — FAIL (brak `pending_condemnations`). `test_interdicts.gd` może się nie sparsować i zniknąć z licznika (82 zamiast 83).
- [ ] **Step 3: `GameState.gd`.** Po `pending_peace_offers`, a w `reset()` obok jego czyszczenia:

```gdscript
var pending_condemnations: Array[Dictionary] = []	# {from_id: autor, target_id: potępiony}; do najbliższego End Turn
```

```diff
 	pending_peace_offers.clear()
+	pending_condemnations.clear()
```

  Tę samą linię dodaj w `TurnManager.process_turn` po `state.pending_peace_offers.clear()`.
- [ ] **Step 4: `DiplomacyManager.gd`.** Stałe pod `CONDEMNATION_TURNS`:

```gdscript
const CONDEMNATION_JOIN_TENSION := 50.0
const CONDEMNATION_JOIN_PRESTIGE := 5
const CONDEMNATION_JOIN_TENSION_INCREASE := 10.0
```

```diff
 	target.condemned_until = state.current_turn + CONDEMNATION_TURNS
+	for joiner_id: String in condemnation_joiners(state, source_id, target_id):
+		if joiner_id == state.player_religion_id:
+			state.pending_condemnations.append({"from_id": source_id, "target_id": target_id})
+		else:
+			join_condemnation(state, joiner_id, source_id, target_id)
 	return true
```

  Po `has_bond`:

```gdscript
# Religie z powodem, by dołączyć: NPC dołączają od razu, gracz dostaje propozycję.
func condemnation_joiners(state: Node, from_id: String, target_id: String) -> Array[String]:
	var result: Array[String] = []
	for rel: RelationState in state.relations:
		if rel.military_tension < CONDEMNATION_JOIN_TENSION or not target_id in [rel.religion_a_id, rel.religion_b_id]:
			continue
		var other_id := rel.religion_b_id if rel.religion_a_id == target_id else rel.religion_a_id
		if can_join_condemnation(state, other_id, from_id, target_id):
			result.append(other_id)
	return result

# Bez progu napięcia: ten liczy się tylko w chwili rzucenia interdyktu.
func can_join_condemnation(state: Node, religion_id: String, from_id: String, target_id: String) -> bool:
	var religion: Religion = state.get_religion(religion_id)
	var target: Religion = state.get_religion(target_id)
	if religion == null or target == null or religion_id == from_id or religion_id == target_id:
		return false
	if state.is_game_over() or religion.defeated_at_turn != -1 or target.defeated_at_turn != -1:
		return false
	return not has_bond(state, religion_id, target_id)

func join_condemnation(state: Node, religion_id: String, from_id: String, target_id: String) -> bool:
	if not can_join_condemnation(state, religion_id, from_id, target_id):
		return false
	state.get_religion(religion_id).add_prestige(CONDEMNATION_JOIN_PRESTIGE)
	var rel := get_or_create_relation(state, religion_id, target_id)
	rel.military_tension = clampf(rel.military_tension + CONDEMNATION_JOIN_TENSION_INCREASE, 0.0, 100.0)
	return true

func answer_condemnation(state: Node, offer: Dictionary, accept: bool) -> bool:
	if not state.pending_condemnations.has(offer):
		return false
	state.pending_condemnations.erase(offer)
	return accept and join_condemnation(state, state.player_religion_id, offer["from_id"], offer["target_id"])
```

- [ ] **Step 5:** `TEST` — PASS, 83 / 1208.
- [ ] **Step 6:** `git add scripts/engine/DiplomacyManager.gd scripts/engine/GameState.gd scripts/engine/TurnManager.gd tests/engine/test_interdicts.gd tests/engine/test_game_state.gd`, commit `feat: dołączanie do potępienia (spec 23)`.

## Chunk 2: interdykty w UI

### Task 5: propozycja `Dołącz` / `Nie`, zapowiedź dołączających i utraty ochrony

**Files:** Modify `scripts/ui/dialogs/WarDecisionDialog.gd`, `scripts/ui/MainShell.gd:133`, `scripts/ui/world/ActionPanel.gd` (`_request_confirm`), `scenes/ui/world/ActionPanel.tscn`, `scripts/ui/map/ProvinceActions.gd:37, 184-188, 208, 222`; Test `tests/ui/test_war_decision_dialog.gd`, `tests/ui/test_action_panel.gd`

- [ ] **Step 1: testy.** Dopisz do `test_war_decision_dialog.gd`:

```gdscript
# Zachód potępia islam, a gracz (Bizancjum) ma z islamem napięcie 60.
func _condemnation(state: Node) -> RelationState:
	var dm := DiplomacyManager.new()
	var rel := dm.get_or_create_relation(state, "eastern_christianity", "islam")
	rel.military_tension = 60.0
	state.get_religion("western_christianity").prestige = 100
	assert_true(dm.proclaim_interdict(state, "western_christianity", "islam"))
	return rel

func test_joining_or_refusing_a_condemnation() -> void:
	for join: bool in [true, false]:
		var state := _state("eastern_christianity")
		var rel := _condemnation(state)
		var before: int = state.get_player_religion().prestige
		var shell := await _shell(state)
		assert_string_contains(shell._war_dialog.get_node("%TitleLabel").text, state.get_religion("islam").display_name)
		assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text,
			state.get_religion("western_christianity").display_name)
		assert_eq(_option(shell, 0).text, "Dołącz")
		assert_eq(_option(shell, 1).text, "Nie")
		assert_true(shell.is_end_turn_disabled())
		await _assert_dialog_on_screen(shell)
		_option(shell, 0 if join else 1).emit_signal("pressed")
		assert_null(shell._war_dialog)
		assert_false(shell.is_end_turn_disabled())
		assert_eq(state.get_player_religion().prestige, before + (5 if join else 0))
		assert_eq(rel.military_tension, 70.0 if join else 60.0)

func test_condemnation_waits_for_the_peace_offer() -> void:
	var state := _state("eastern_christianity")
	_condemnation(state)
	_annexation_offer(state)
	var shell := await _shell(state)
	assert_string_contains(shell._war_dialog.get_node("%TitleLabel").text, "żąda ziem")
	_option(shell, 1).emit_signal("pressed")
	assert_string_contains(shell._war_dialog.get_node("%TitleLabel").text, "Potępienie")

func test_outdated_condemnation_opens_no_dialog() -> void:
	var state := _state("eastern_christianity")
	_condemnation(state).alliance_active = true
	var shell := await _shell(state)
	assert_null(shell._war_dialog)
	assert_false(shell.is_end_turn_disabled())
```

  Dopisz do `test_action_panel.gd`:

```gdscript
func test_interdict_confirmation_names_the_joiners():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 100
	var p := await _instance(state, "western_christianity")
	p.get_node("%InterdictButton").emit_signal("pressed")
	assert_false(p.get_node("%ConfirmDialog").dialog_text.contains("dołączą"))
	DiplomacyManager.new().get_or_create_relation(state, "slavic_paganism", "western_christianity").military_tension = 60.0
	p.get_node("%InterdictButton").emit_signal("pressed")
	assert_string_contains(p.get_node("%ConfirmDialog").dialog_text,
		"dołączą: %s." % state.get_religion("slavic_paganism").display_name)
	p.get_node("%ConfirmDialog").hide()

func test_interdict_confirmation_warns_about_lost_protection_only_while_it_matters():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 100
	var p := await _instance(state, "western_christianity")
	for row: Array in [[1, false, true], [TurnManager.NPC_GRACE_TURNS, false, true],
			[TurnManager.NPC_GRACE_TURNS + 1, false, false], [1, true, false]]:
		state.current_turn = row[0]
		state.provoked_by_player = {"western_christianity": true} if row[1] else {}
		p.get_node("%InterdictButton").emit_signal("pressed")
		var dialog: ConfirmationDialog = p.get_node("%ConfirmDialog")
		assert_eq(dialog.dialog_text.contains(ProvinceActions.AGGRESSION_WARNING), row[2], str(row))
		await get_tree().process_frame
		assert_true(dialog.size.x <= 1280 and dialog.size.y <= 720, "okno %s" % dialog.size)
		dialog.hide()
```

  W tym samym teście przed pętlą ustaw wszystkim religiom poza graczem i Zachodem napięcie 60 z Zachodem, żeby tekst był najdłuższy:

```gdscript
	for religion: Religion in state.all_religions():
		if not religion.id in ["islam", "western_christianity"]:
			DiplomacyManager.new().get_or_create_relation(state, religion.id, "western_christianity").military_tension = 60.0
```

- [ ] **Step 2:** `TEST` — FAIL (okienko się nie otwiera, brak ostrzeżenia).
- [ ] **Step 3: `WarDecisionDialog.gd`.** Komentarz na górze: „Okienko decyzji gracza po turze: propozycja pokoju, teologia klęski albo dołączenie do potępienia (spec 23).” Po `show_defeat`:

```gdscript
# offer z GameState.pending_condemnations.
func show_condemnation(offer: Dictionary) -> void:
	var dm := DiplomacyManager.new()
	var rel := dm.get_or_create_relation(_state, _state.player_religion_id, offer["target_id"])
	_title.text = "Potępienie: %s" % _state.get_religion(offer["target_id"]).display_name
	_body.text = "Interdykt rzuca: %s. Możesz dołączyć.\nZyskasz %d prestiżu, a napięcie z potępionym wzrośnie o %d (teraz %d). Nie daje mu to prawa do Rewanżu przeciw Tobie." % [
		_state.get_religion(offer["from_id"]).display_name, DiplomacyManager.CONDEMNATION_JOIN_PRESTIGE,
		int(DiplomacyManager.CONDEMNATION_JOIN_TENSION_INCREASE), int(rel.military_tension)]
	_add_option("Dołącz", func() -> void: dm.answer_condemnation(_state, offer, true))
	_add_option("Nie", func() -> void: dm.answer_condemnation(_state, offer, false))
```

- [ ] **Step 4: `MainShell._show_next_war_decision`**, na końcu funkcji:

```gdscript
	for offer: Dictionary in state.pending_condemnations:
		if DiplomacyManager.new().can_join_condemnation(state, player.id, offer["from_id"], offer["target_id"]):
			_open_war_dialog().show_condemnation(offer)
			return
```

- [ ] **Step 5: wspólne ostrzeżenie w `ProvinceActions.gd`.** Nowy tekst stałej pasuje też do interdyktu; `test_preach_warning_fits_the_panel_at_1280x720` ma nadal przechodzić bez zmian. **Ryzyko:** dłuższy tekst może dodać linię i opis nie zmieści się w panelu mapy (`tests/ui/test_province_war_actions.gd:389-404`). Wtedy skróć tekst, np. „⚠ Znosi ochronę początkową: ta religia może już przed turą %d atakować Cię kaznodziejami, interdyktem i wojną.” Nie luzuj asercji:

```gdscript
const AGGRESSION_WARNING: String = "⚠ Ten krok znosi ochronę początkową: ta religia będzie mogła już przed turą %d wysyłać do Ciebie kaznodziejów, rzucać interdykty i wypowiedzieć Ci wojnę." % (TurnManager.NPC_GRACE_TURNS + 1)
```

  Funkcję `_aggression_warning` zastąp statyczną i zmień oba wywołania na `aggression_warning(state, target.id)`:

```gdscript
# Wspólne z interdyktem w zakładce Świat. "" = krok nic już nie zmienia: ochrona minęła albo gracz ją zdjął wcześniej.
static func aggression_warning(game: Node, religion_id: String) -> String:
	var protected: bool = game.current_turn <= TurnManager.NPC_GRACE_TURNS \
			and not game.provoked_by_player.has(religion_id)
	return AGGRESSION_WARNING if protected else ""
```

- [ ] **Step 6: `ActionPanel`.** W `ActionPanel.tscn` węzłowi `ConfirmDialog` dodaj `dialog_autowrap = true` i `min_size = Vector2i(560, 0)`, bo bez zawijania długi tekst rozciągnąłby okno poza 1280 px. Szerokość musi być w `min_size`: pomiar na zwykłym `ConfirmationDialog` dał z `popup_centered(Vector2i(560, 0))` okno 200×812, a z `min_size` 560×292. W `_request_confirm` przed `_confirm_dialog.popup_centered()` dodaj `_confirm_dialog.reset_size()`, żeby okno nie zachowało wysokości po dłuższym tekście, i zmień gałąź interdyktu:

```diff
 		_confirm_dialog.dialog_text = "Rzucić Interdykt na %s? Kosztuje 15 prestiżu i podnosi napięcie." % name
+		var joiners := DiplomacyManager.new().condemnation_joiners(state, state.player_religion_id, target_id).map(
+			func(id: String) -> String: return state.get_religion(id).display_name)
+		if not joiners.is_empty():
+			_confirm_dialog.dialog_text += "\nDo potępienia dołączą: %s." % ", ".join(joiners)
+		var warning := ProvinceActions.aggression_warning(state, target_id)
+		if warning != "":
+			_confirm_dialog.dialog_text += "\n" + warning
```

- [ ] **Step 7:** `TEST` — PASS, 83 / 1213.
- [ ] **Step 8:** `git add scripts/ui/dialogs/WarDecisionDialog.gd scripts/ui/MainShell.gd scripts/ui/world/ActionPanel.gd scenes/ui/world/ActionPanel.tscn scripts/ui/map/ProvinceActions.gd tests/ui/test_war_decision_dialog.gd tests/ui/test_action_panel.gd`, commit `feat: propozycja dołączenia do potępienia (spec 23)`.

### Task 6: interdykt w podsumowaniu tury

**Files:** Modify `scripts/engine/DiplomacyManager.gd`, `scripts/ui/TurnSummary.gd`; Test `tests/ui/test_turn_summary.gd`

- [ ] **Step 1: testy.** W `test_every_event_kind_has_a_text` dodaj do listy `"interdict", "condemnation_joined"`. Dopisz:

```gdscript
func test_interdict_against_the_player_is_reported_with_its_supporters() -> void:
	var state := _state(EAST)
	var dm := DiplomacyManager.new()
	state.get_religion(WEST).prestige = 100
	dm.get_or_create_relation(state, SLAVS, EAST).military_tension = 60.0
	assert_true(dm.proclaim_interdict(state, WEST, EAST))
	var summary := TurnSummary.build(state)
	assert_eq(summary["own"], [
		"Interdykt przeciw Tobie, autor: %s. Szczegóły w zakładce Świat." % state.get_religion(WEST).display_name,
		"Do potępienia Twojej religii dołącza: %s." % state.get_religion(SLAVS).display_name] as Array[String])
	state.turn_events.clear()
	assert_true(dm.proclaim_interdict(state, WEST, "islam"))
	assert_true(TurnSummary.build(state).is_empty(), "cudze interdykty nie trafiają do podsumowania")
```

- [ ] **Step 2:** `TEST` — FAIL (nieznany rodzaj zdarzenia, puste podsumowanie).
- [ ] **Step 3: `DiplomacyManager.gd`.** Zdarzenie autora przed dołączającymi:

```diff
 	target.condemned_until = state.current_turn + CONDEMNATION_TURNS
+	state.record_event("interdict", source_id, target_id)
 	for joiner_id: String in condemnation_joiners(state, source_id, target_id):
```

  W `join_condemnation` przed `return true`:

```gdscript
	state.record_event("condemnation_joined", religion_id, target_id)
```

- [ ] **Step 4: `TurnSummary.gd`.** W `_text_from_player`:

```gdscript
		"interdict": return "Rzucasz interdykt: %s." % other
		"condemnation_joined": return "Dołączasz do potępienia: %s." % other
```

  W `_text_to_player`:

```gdscript
		"interdict": return "Interdykt przeciw Tobie, autor: %s. Szczegóły w zakładce Świat." % other
		"condemnation_joined": return "Do potępienia Twojej religii dołącza: %s." % other
```

- [ ] **Step 5:** `TEST` — PASS, 83 / 1214.
- [ ] **Step 6:** `git add scripts/engine/DiplomacyManager.gd scripts/ui/TurnSummary.gd tests/ui/test_turn_summary.gd`, commit `feat: interdykt w podsumowaniu tury (spec 23)`.

### Task 7: Rewanż w zakładce Świat

**Files:** Modify `scripts/ui/world/ActionPanel.gd`, `scenes/ui/world/ActionPanel.tscn`, `scripts/ui/map/ProvinceActions.gd:15`; Test `tests/ui/test_action_panel.gd`

- [ ] **Step 1: testy.** Dopisz:

```gdscript
# Uraza wobec Zachodu do tury 15 (wyłącznie); trwa tura 10.
func _grieved_state() -> Node:
	var state := _make_state()
	add_child_autofree(state)
	state.current_turn = 10
	var player: Religion = state.get_player_religion()
	player.prestige = 1000
	player.interdict_grievance_from_id = "western_christianity"
	player.interdict_grievance_until = 15
	return state

func test_grievance_box_shows_the_real_last_turn():
	var state := _grieved_state()
	var p := await _instance(state, "western_christianity")
	assert_string_contains(p.get_node("%GrievanceLabel").text, "dostępne do tury 14 (jeszcze przez 5 tur)")
	assert_false(p.get_node("%RewanzButton").disabled)
	state.current_turn = 14
	p.refresh()
	assert_true(p.get_node("%RewanzButton").visible, "ostatnia tura")
	assert_string_contains(p.get_node("%GrievanceLabel").text, "do tury 14 (jeszcze przez 1 turę)")
	state.current_turn = 15
	p.refresh()
	assert_false(p.get_node("%RewanzButton").visible)
	assert_false(p.get_node("%GrievanceBox").visible)

func test_blocked_rewanz_stays_visible_with_the_shared_reason():
	for reason: String in ["prestige", "alliance", "vassal", "at_war", "attacker_exhausted", "defender_exhausted"]:
		var state := _grieved_state()
		var player: Religion = state.get_player_religion()
		match reason:
			"prestige": player.prestige = 0
			"alliance": DiplomacyManager.new().get_or_create_relation(state, "islam", "western_christianity").alliance_active = true
			"vassal": player.suzerain_id = "western_christianity"
			"at_war":
				var war := War.new()
				war.attacker_id = "western_christianity"
				war.defender_id = "islam"
				state.active_wars.append(war)
			"attacker_exhausted": player.war_weariness = 85.0
			"defender_exhausted": state.get_religion("western_christianity").war_weariness = 85.0
		var p := await _instance(state, "western_christianity")
		var button: Button = p.get_node("%RewanzButton")
		var box: String = p.get_node("%GrievanceLabel").text
		assert_true(button.visible, reason)
		assert_true(button.disabled, reason)
		assert_string_contains(button.tooltip_text, ProvinceActions.DECLARE_BLOCK_TEXTS[reason])
		assert_string_contains(box, button.tooltip_text)
		assert_false(box.contains("dostępne do tury"), reason)

func test_exhaustion_text_does_not_suggest_waiting():
	var state := _grieved_state()
	state.get_player_religion().war_weariness = 85.0
	var p := await _instance(state, "western_christianity")
	assert_string_contains(p.get_node("%GrievanceLabel").text, "Rewanż i tak wygaśnie po turze 14.")
```

- [ ] **Step 2:** `TEST` — FAIL (tekst „do tury 15”, ukryty przycisk).
- [ ] **Step 3: `ProvinceActions.DECLARE_BLOCK_TEXTS`**, pierwszy wpis:

```gdscript
	"at_war": "Już prowadzicie ze sobą wojnę.",
```

- [ ] **Step 4: `ActionPanel.tscn`.** W węźle `GrievanceLabel` dodaj `autowrap_mode = 3`, a tekst zastępczy `Grievance` zmień na `Interdykt`.
- [ ] **Step 5: `ActionPanel.gd`.** Usuń `_rewanz_available`, zastąp `_refresh_grievance` i dodaj dwie funkcje:

```gdscript
func _grievance_active(player: Religion, target: Religion) -> bool:
	return player.interdict_grievance_from_id == target.id and player.interdict_grievance_until > state.current_turn

func _refresh_grievance(player: Religion, target: Religion) -> void:
	_grievance_box.visible = _grievance_active(player, target)
	if not _grievance_box.visible:
		return
	var last_turn: int = player.interdict_grievance_until - 1	# granica jest wyłączna
	var blocked := _rewanz_block_text(player, target)
	var status := "Casus belli Rewanż dostępne do tury %d (jeszcze przez %s)." % [
		last_turn, UIConstants.turns_text(player.interdict_grievance_until - state.current_turn)]
	if blocked != "":
		status = "Casus belli Rewanż przepada po turze %d, a teraz jest zablokowane: %s" % [last_turn, blocked]
	_grievance_label.text = "⚠ Interdykt przeciw Tobie, autor: %s.\n%s" % [target.display_name, status]

# "" = można wypowiedzieć wojnę; teksty wspólne z panelem prowincji.
func _rewanz_block_text(player: Religion, target: Religion) -> String:
	var reason := WarManager.new().declare_block_reason(player.id, target.id, "rewanz", state)
	match reason:
		"":
			return ""
		"game_over":
			return _closed_text()
		"attacker_exhausted", "defender_exhausted":
			return "%s Rewanż i tak wygaśnie po turze %d." % [
				ProvinceActions.DECLARE_BLOCK_TEXTS[reason], player.interdict_grievance_until - 1]
	return ProvinceActions.DECLARE_BLOCK_TEXTS.get(reason, "Niedostępne.")
```

```diff
-	_rewanz_btn.visible = _rewanz_available(player, target)
-	_rewanz_btn.disabled = false
-	_rewanz_btn.tooltip_text = ""
+	_rewanz_btn.visible = _grievance_active(player, target)
+	_rewanz_btn.tooltip_text = _rewanz_block_text(player, target) if _rewanz_btn.visible else ""
+	_rewanz_btn.disabled = _rewanz_btn.tooltip_text != ""
```

- [ ] **Step 6:** `TEST` — PASS, 83 / 1217.
- [ ] **Step 7:** `git add scripts/ui/world/ActionPanel.gd scenes/ui/world/ActionPanel.tscn scripts/ui/map/ProvinceActions.gd tests/ui/test_action_panel.gd`, commit `fix: Rewanż w zakładce Świat z powodem blokady (spec 23)`.

## Chunk 3: sojusz, wasalstwo i sprzątanie

### Task 8: zerwanie sojuszu

**Files:** Modify `scripts/engine/DiplomacyManager.gd`, `scripts/ui/world/ActionPanel.gd` + `.tscn`; Test `tests/engine/test_interdicts.gd`, `tests/ui/test_action_panel.gd`

- [ ] **Step 1: testy silnika.** Dopisz do `test_interdicts.gd`:

```gdscript
# === Zerwanie sojuszu ===

func test_breaking_an_alliance_costs_prestige_and_allows_war_at_once() -> void:
	var gs := _state(SLAVS)
	var rel := _tension(gs, SLAVS, EAST, 40.0)
	rel.alliance_active = true
	var wm := WarManager.new()
	assert_eq(wm.declare_block_reason(SLAVS, EAST, WarManager.BORDER_DISPUTE_CB, gs), "alliance")
	assert_true(dm.break_alliance(gs, SLAVS, EAST))
	assert_false(rel.alliance_active)
	assert_eq(rel.military_tension, 60.0)
	assert_eq(_prestige(gs, SLAVS), 990)
	assert_eq(_prestige(gs, EAST), 1000)
	assert_eq(wm.declare_block_reason(SLAVS, EAST, WarManager.BORDER_DISPUTE_CB, gs), "")

func test_breaking_an_alliance_never_goes_below_zero_and_needs_an_alliance() -> void:
	var gs := _state(SLAVS)
	gs.get_religion(SLAVS).prestige = 4
	assert_false(dm.break_alliance(gs, SLAVS, EAST))
	assert_eq(_prestige(gs, SLAVS), 4)
	_tension(gs, SLAVS, EAST, 0.0).alliance_active = true
	assert_true(dm.break_alliance(gs, SLAVS, EAST))
	assert_eq(_prestige(gs, SLAVS), 0)
```

- [ ] **Step 2: test UI.** W `test_action_panel.gd` dodaj `"BreakAllianceButton"` do `ACTION_BUTTONS` i dopisz:

```gdscript
func test_breaking_an_alliance_needs_confirmation():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 100
	var rel := DiplomacyManager.new().get_or_create_relation(state, "islam", "western_christianity")
	var p := await _instance(state, "western_christianity")
	assert_true(p.get_node("%AllianceButton").visible)
	assert_false(p.get_node("%BreakAllianceButton").visible)
	rel.alliance_active = true
	p.refresh()
	assert_false(p.get_node("%AllianceButton").visible)
	assert_true(p.get_node("%BreakAllianceButton").visible)
	p.get_node("%BreakAllianceButton").emit_signal("pressed")
	assert_true(rel.alliance_active, "dopiero po potwierdzeniu")
	assert_string_contains(p.get_node("%ConfirmDialog").dialog_text, "10 prestiżu")
	p.get_node("%ConfirmDialog").emit_signal("confirmed")
	p.get_node("%ConfirmDialog").hide()
	assert_false(rel.alliance_active)
	assert_eq(state.get_player_religion().prestige, 90)
	assert_true(p.get_node("%AllianceButton").visible)
```

- [ ] **Step 3:** `TEST` — FAIL (brak `break_alliance` i przycisku). `test_interdicts.gd` może się nie sparsować i zniknąć z licznika (82 zamiast 83).
- [ ] **Step 4: `DiplomacyManager.gd`.** Stałe po `ALLIANCE_TENSION_DROP`, funkcja po `declare_alliance`:

```gdscript
const BREAK_ALLIANCE_PRESTIGE_LOSS := 10
const BREAK_ALLIANCE_TENSION_INCREASE := 20.0
```

```gdscript
# Bez karencji: wojnę można wypowiedzieć w tej samej turze (spec 23).
func break_alliance(state: Node, source_id: String, target_id: String) -> bool:
	var source: Religion = state.get_religion(source_id)
	if source == null or state.get_religion(target_id) == null or source_id == target_id:
		return false
	var rel := get_or_create_relation(state, source_id, target_id)
	if state.is_game_over() or source.defeated_at_turn != -1 or not rel.alliance_active:
		return false
	rel.alliance_active = false
	source.add_prestige(-BREAK_ALLIANCE_PRESTIGE_LOSS)
	rel.military_tension = clampf(rel.military_tension + BREAK_ALLIANCE_TENSION_INCREASE, 0.0, 100.0)
	return true
```

- [ ] **Step 5: `ActionPanel.tscn`**, po `AllianceButton`:

```
[node name="BreakAllianceButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
unique_name_in_owner = true
visible = false
text = "💔 Zerwij sojusz (−10⚑)"
```

- [ ] **Step 6: `ActionPanel.gd`:**

```diff
 @onready var _alliance_btn: Button = %AllianceButton
+@onready var _break_alliance_btn: Button = %BreakAllianceButton
```

```diff
 	_alliance_btn.pressed.connect(_invoke_alliance)
+	_break_alliance_btn.pressed.connect(_request_confirm.bind("break_alliance"))
```

```diff
-	for button: Button in [_alliance_btn, _interdict_btn, _missionaries_btn, _ecu_council_btn,
+	for button: Button in [_alliance_btn, _break_alliance_btn, _interdict_btn, _missionaries_btn, _ecu_council_btn,
```

```diff
 func _refresh_buttons(player: Religion, target: Religion, rel: RelationState) -> void:
+	_alliance_btn.visible = not rel.alliance_active
+	_break_alliance_btn.visible = rel.alliance_active
+	_break_alliance_btn.disabled = false
+	_break_alliance_btn.tooltip_text = "Wymaga potwierdzenia"
```

  W `_request_confirm` przed `_confirm_dialog.reset_size()` (nowa gałąź tego samego `if`/`elif`):

```gdscript
	elif kind == "break_alliance":
		_confirm_dialog.dialog_text = "Zerwać sojusz? Sojusznik: %s.\nTracisz %d prestiżu, a napięcie rośnie o %d." % [
			name, DiplomacyManager.BREAK_ALLIANCE_PRESTIGE_LOSS, int(DiplomacyManager.BREAK_ALLIANCE_TENSION_INCREASE)]
```

  W `_on_confirmed` po gałęzi `rewanz`:

```gdscript
	elif action == "break_alliance":
		DiplomacyManager.new().break_alliance(state, state.player_religion_id, target_id)
```

- [ ] **Step 7:** `TEST` — PASS, 83 / 1220.
- [ ] **Step 8:** `git add scripts/engine/DiplomacyManager.gd scripts/ui/world/ActionPanel.gd scenes/ui/world/ActionPanel.tscn tests/engine/test_interdicts.gd tests/ui/test_action_panel.gd`, commit `feat: zerwanie sojuszu (spec 23)`.

### Task 9: wyjście z wasalstwa

**Files:** Modify `scripts/engine/DiplomacyManager.gd`, `RelationState.gd`, `scripts/ui/world/ActionPanel.gd` + `.tscn`; Test jak w Tasku 8 oraz `tests/ui/test_world_tab_integration.gd`

- [ ] **Step 1: testy silnika.** Dopisz do `test_interdicts.gd`:

```gdscript
# === Wyjście z wasalstwa ===

func test_vassal_renounces_its_patron() -> void:
	for start: int in [1000, 4]:
		var gs := _state()
		var client: Religion = gs.get_religion(ISLAM)
		client.prestige = start
		assert_false(dm.renounce_suzerainty(gs, ISLAM), "bez patrona nie ma czego wypowiadać")
		client.suzerain_id = EAST
		gs.defeat_progress[ISLAM] = {"zero_provinces_turns": 0, "vassalage_turns": 19, "total_schism_turns": 0}
		var rel := _tension(gs, ISLAM, EAST, 20.0)
		assert_true(dm.renounce_suzerainty(gs, ISLAM))
		assert_eq(client.suzerain_id, "")
		assert_eq(client.prestige, maxi(0, start - 10))
		assert_eq(rel.military_tension, 50.0)
		assert_eq(gs.defeat_progress[ISLAM]["vassalage_turns"], 0)
		assert_eq(WarManager.new().treaty_block_reason(client, gs.get_religion(EAST), gs), "", "bez karencji")

func test_patron_releases_only_its_own_vassal_for_free() -> void:
	var gs := _state()
	var client: Religion = gs.get_religion(COPTS)
	client.suzerain_id = ISLAM
	var rel := _tension(gs, ISLAM, COPTS, 25.0)
	assert_false(dm.release_vassal(gs, EAST, COPTS))
	assert_true(dm.release_vassal(gs, ISLAM, COPTS))
	assert_eq(client.suzerain_id, "")
	assert_eq(rel.military_tension, 15.0)
	assert_eq(_prestige(gs, ISLAM), 1000)
	assert_false(dm.release_vassal(gs, ISLAM, COPTS))

func _trusting_pair(gs: Node) -> RelationState:
	gs.get_religion(COPTS).axes["A"] = 50.0
	var rel := _tension(gs, ISLAM, COPTS, 50.0)
	rel.theological_trust = 100.0
	return rel

# Darmowe zwolnienie nie może być źródłem prestiżu, współpracy ani spokoju.
func test_accepting_and_releasing_in_one_turn_pays_once() -> void:
	var gs := _state()
	var rel := _trusting_pair(gs)
	for i in 3:
		assert_true(dm.recognize_suzerainty(gs, COPTS, ISLAM), "przyjęcie działa bez premii")
		assert_true(dm.release_vassal(gs, ISLAM, COPTS), "zwolnienie działa bez spadku napięcia")
	assert_eq(_prestige(gs, ISLAM), 1000 + DiplomacyManager.SUZERAINTY_PATRON_PRESTIGE_GAIN)
	assert_eq(rel.economic_cooperation, DiplomacyManager.SUZERAINTY_ECON_GAIN)
	assert_eq(rel.military_tension, 40.0)

# Cykl bez premii (tury 19 i 29) nie przesuwa terminu.
func test_suzerainty_bonuses_renew_ten_turns_after_they_were_granted() -> void:
	var gs := _state()
	var rel := _trusting_pair(gs)
	for row: Array in [[10, 0, 1], [19, 1, 1], [20, 0, 2], [29, 1, 2], [30, 0, 3]]:
		gs.current_turn = row[0]
		var granted: int = row[2]
		var what := "tura %d" % row[0]
		assert_eq(dm.suzerainty_bonus_wait(gs, rel), row[1], what)
		assert_eq(dm.release_relief_wait(gs, rel), row[1], what)
		assert_true(dm.recognize_suzerainty(gs, COPTS, ISLAM))
		assert_true(dm.release_vassal(gs, ISLAM, COPTS))
		assert_eq(_prestige(gs, ISLAM), 1000 + granted * DiplomacyManager.SUZERAINTY_PATRON_PRESTIGE_GAIN, what)
		assert_eq(rel.economic_cooperation, granted * DiplomacyManager.SUZERAINTY_ECON_GAIN, what)
		assert_eq(rel.military_tension, 50.0 - granted * DiplomacyManager.RELEASE_TENSION_DROP, what)
```

- [ ] **Step 2: test UI.** Do `ACTION_BUTTONS` dodaj `"RenounceButton", "ReleaseButton"` i dopisz:

```gdscript
func test_leaving_vassalage_needs_confirmation():
	for as_vassal: bool in [true, false]:
		var state := _make_state()
		add_child_autofree(state)
		var player: Religion = state.get_player_religion()
		player.prestige = 100
		var target: Religion = state.get_religion("western_christianity")
		var client: Religion = player if as_vassal else target
		client.suzerain_id = target.id if as_vassal else player.id
		var p := await _instance(state, target.id)
		assert_eq(p.get_node("%RenounceButton").visible, as_vassal)
		assert_eq(p.get_node("%ReleaseButton").visible, not as_vassal)
		p.get_node("%RenounceButton" if as_vassal else "%ReleaseButton").emit_signal("pressed")
		assert_ne(client.suzerain_id, "", "dopiero po potwierdzeniu")
		p.get_node("%ConfirmDialog").emit_signal("confirmed")
		p.get_node("%ConfirmDialog").hide()
		assert_eq(client.suzerain_id, "")
		assert_eq(player.prestige, 90 if as_vassal else 100)
		assert_false(p.get_node("%RenounceButton").visible)
		assert_false(p.get_node("%ReleaseButton").visible)

func test_missing_suzerainty_bonuses_are_announced_before_the_click():
	var state := _make_state()
	add_child_autofree(state)
	var rel := DiplomacyManager.new().get_or_create_relation(state, "islam", "western_christianity")
	var west: Religion = state.get_religion("western_christianity")
	var p := await _instance(state, "western_christianity")
	var label: Label = p.get_node("%VassalBonusLabel")
	var dialog: ConfirmationDialog = p.get_node("%ConfirmDialog")
	assert_false(label.visible, "premia czeka na pierwsze przyjęcie")
	rel.suzerainty_bonus_turn = state.current_turn
	rel.release_relief_turn = state.current_turn
	p.refresh()
	assert_true(label.visible)
	assert_string_contains(label.text, "za 10 tur")
	west.suzerain_id = "islam"
	p.refresh()
	assert_false(label.visible, "nie ma czego przyjmować")
	p.get_node("%ReleaseButton").emit_signal("pressed")
	assert_string_contains(dialog.dialog_text, "napięcie nie spadnie (spadek odnowi się za 10 tur)")
	state.current_turn += DiplomacyManager.SUZERAINTY_BONUS_RENEWAL_TURNS
	p.get_node("%ReleaseButton").emit_signal("pressed")
	assert_string_contains(dialog.dialog_text, "napięcie spada o 10")
	dialog.hide()
	west.suzerain_id = ""
	p.refresh()
	assert_false(label.visible, "premia się odnowiła")
```

  Test układu w `test_world_tab_integration.gd` (lista rezerwuje 420 px, a panel akcji nie przewija się w poziomie, więc długie napisy mogłyby wypchnąć zakładkę za okno):

```gdscript
func test_action_panel_stays_inside_1280_in_every_bond():
	for row: Array in [["vassal", "RenounceButton"], ["patron", "ReleaseButton"],
			["alliance", "BreakAllianceButton"], ["grievance", "RewanzButton"]]:
		var state := _make_state()
		add_child_autofree(state)
		var player: Religion = state.get_player_religion()
		var west: Religion = state.get_religion("western_christianity")
		var rel := DiplomacyManager.new().get_or_create_relation(state, player.id, west.id)
		match row[0]:
			"vassal": player.suzerain_id = west.id
			"patron": west.suzerain_id = player.id
			"alliance":
				rel.alliance_active = true
				rel.suzerainty_bonus_turn = state.current_turn	# widać też informację o odnowieniu premii
			"grievance":
				player.interdict_grievance_from_id = west.id
				player.interdict_grievance_until = state.current_turn + 5
				player.war_weariness = 85.0	# najdłuższy tekst ramki
		var shell: MainShell = MainShellScene.instantiate()
		add_child_autofree(shell)
		shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
		shell.size = Vector2(1280, 720)
		shell.bind_state(state)
		shell.set_current_tab("world")
		var world: WorldTab = shell.get_node("%WorldTab")
		world.preselect_religion(west.id)
		for i in 4:
			await get_tree().process_frame
		var panel: ActionPanel = world.get_node("%ActionPanel")
		var right := shell.global_position.x + 1280.0
		assert_true(panel.get_node("%" + row[1]).is_visible_in_tree(), row[0])
		assert_lte(panel.get_global_rect().end.x, right, row[0])
		for control: Control in panel.find_children("*", "Control", true, false):
			if control.is_visible_in_tree():
				assert_lte(control.get_global_rect().end.x, right, "%s: %s" % [row[0], control.name])
```

  Jeśli po wdrożeniu panel wychodzi za krawędź, skróć napisy przycisków (np. „⛓ Wypowiedz (−10⚑)”, „💔 Zerwij (−10⚑)”), nie asercje.

- [ ] **Step 3:** `TEST` — FAIL. `test_interdicts.gd` może się nie sparsować i zniknąć z licznika (82 zamiast 83).
- [ ] **Step 4: silnik.** `RelationState.gd`, na końcu:

```gdscript
@export var suzerainty_bonus_turn: int = -1	# tura ostatniej przyznanej premii za przyjęcie zwierzchnictwa; -1 = nie było
@export var release_relief_turn: int = -1	# tura ostatniego spadku napięcia po zwolnieniu wasala; -1 = nie było
```

  `DiplomacyManager.gd`, stałe po `SUZERAINTY_ECON_GAIN`:

```gdscript
const RENOUNCE_PRESTIGE_LOSS := 10
const RENOUNCE_TENSION_INCREASE := 30.0
const RELEASE_TENSION_DROP := 10.0
# Premia za przyjęcie i spadek napięcia po zwolnieniu: raz na parę, znowu po tylu turach od ostatniego przyznania.
const SUZERAINTY_BONUS_RENEWAL_TURNS := 10
```

```diff
 	client.suzerain_id = patron_id
-	patron.add_prestige(SUZERAINTY_PATRON_PRESTIGE_GAIN)
-	rel.economic_cooperation = clampf(rel.economic_cooperation + SUZERAINTY_ECON_GAIN, 0.0, 100.0)
+	if suzerainty_bonus_wait(state, rel) == 0:
+		rel.suzerainty_bonus_turn = state.current_turn
+		patron.add_prestige(SUZERAINTY_PATRON_PRESTIGE_GAIN)
+		rel.economic_cooperation = clampf(rel.economic_cooperation + SUZERAINTY_ECON_GAIN, 0.0, 100.0)
 	return true
```

  Po `recognize_suzerainty`:

```gdscript
# Za ile tur przyjęcie zwierzchnictwa znowu da premię; 0 = da ją teraz. Wspólne z UI.
func suzerainty_bonus_wait(state: Node, rel: RelationState) -> int:
	return _renewal_wait(state, rel.suzerainty_bonus_turn)

# To samo dla spadku napięcia po zwolnieniu wasala.
func release_relief_wait(state: Node, rel: RelationState) -> int:
	return _renewal_wait(state, rel.release_relief_turn)

func _renewal_wait(state: Node, granted_turn: int) -> int:
	if granted_turn == -1:
		return 0
	return maxi(0, granted_turn + SUZERAINTY_BONUS_RENEWAL_TURNS - state.current_turn)

# Wasal zrywa sam: płaci prestiżem i napięciem, bez karencji (spec 23).
func renounce_suzerainty(state: Node, client_id: String) -> bool:
	var client: Religion = state.get_religion(client_id)
	if client == null or client.suzerain_id == "" or state.is_game_over() or client.defeated_at_turn != -1:
		return false
	var rel := get_or_create_relation(state, client_id, client.suzerain_id)
	_end_vassalage(state, client)
	client.add_prestige(-RENOUNCE_PRESTIGE_LOSS)
	rel.military_tension = clampf(rel.military_tension + RENOUNCE_TENSION_INCREASE, 0.0, 100.0)
	return true

func release_vassal(state: Node, patron_id: String, client_id: String) -> bool:
	var patron: Religion = state.get_religion(patron_id)
	var client: Religion = state.get_religion(client_id)
	if patron == null or client == null or client.suzerain_id != patron_id:
		return false
	if state.is_game_over() or patron.defeated_at_turn != -1:
		return false
	_end_vassalage(state, client)
	var rel := get_or_create_relation(state, patron_id, client_id)
	if release_relief_wait(state, rel) == 0:
		rel.release_relief_turn = state.current_turn
		rel.military_tension = clampf(rel.military_tension - RELEASE_TENSION_DROP, 0.0, 100.0)
	return true

# Licznik zeruje się od razu: powrót pod patronat w tej samej turze zaczyna go od nowa.
func _end_vassalage(state: Node, client: Religion) -> void:
	client.suzerain_id = ""
	if state.defeat_progress.has(client.id):
		state.defeat_progress[client.id]["vassalage_turns"] = 0
```

- [ ] **Step 5: `ActionPanel.tscn`**, po `VassalCouncilButton`:

```
[node name="RenounceButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
unique_name_in_owner = true
visible = false
text = "⛓ Wypowiedz zwierzchnictwo (−10⚑)"

[node name="ReleaseButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
unique_name_in_owner = true
visible = false
text = "🕊 Zwolnij wasala"
```

  Pod siatką, przed `PickerContainer`:

```
[node name="VassalBonusLabel" type="Label" parent="IndicatorsHBox/RightCol"]
unique_name_in_owner = true
visible = false
autowrap_mode = 3
```

- [ ] **Step 6: `ActionPanel.gd`:**

```diff
 @onready var _vassal_council_btn: Button = %VassalCouncilButton
+@onready var _renounce_btn: Button = %RenounceButton
+@onready var _release_btn: Button = %ReleaseButton
+@onready var _vassal_bonus_label: Label = %VassalBonusLabel
```

```diff
 	_vassal_council_btn.pressed.connect(_show_picker.bind("sobor_wasalski"))
+	_renounce_btn.pressed.connect(_request_confirm.bind("renounce"))
+	_release_btn.pressed.connect(_request_confirm.bind("release"))
```

```diff
-			_vassal_patron_btn, _vassal_client_btn, _vassal_council_btn, _rewanz_btn]:
+			_vassal_patron_btn, _vassal_client_btn, _vassal_council_btn, _renounce_btn, _release_btn, _rewanz_btn]:
```

  W `_refresh_buttons` po wierszach soboru wasalskiego:

```gdscript
	_renounce_btn.visible = player.suzerain_id == target.id
	_release_btn.visible = target.suzerain_id == player.id
	for button: Button in [_renounce_btn, _release_btn]:
		button.disabled = false
		button.tooltip_text = "Wymaga potwierdzenia"
	# Przyjęcie działa od razu po kliknięciu, więc brak premii musi być widać wcześniej.
	var wait := DiplomacyManager.new().suzerainty_bonus_wait(state, rel)
	_vassal_bonus_label.visible = wait > 0 and (_vassal_patron_btn.visible or _vassal_client_btn.visible)
	_vassal_bonus_label.text = "Wasalstwo z tą religią nie da teraz premii (+%d prestiżu patrona, +%d ekonomii). Premia odnowi się za %s." % [
		DiplomacyManager.SUZERAINTY_PATRON_PRESTIGE_GAIN, int(DiplomacyManager.SUZERAINTY_ECON_GAIN),
		UIConstants.turns_text(wait)]
```

  W `_request_confirm`, kolejne gałęzie:

```gdscript
	elif kind == "renounce":
		_confirm_dialog.dialog_text = "Wypowiedzieć zwierzchnictwo? Patron: %s.\nTracisz %d prestiżu, a napięcie rośnie o %d." % [
			name, DiplomacyManager.RENOUNCE_PRESTIGE_LOSS, int(DiplomacyManager.RENOUNCE_TENSION_INCREASE)]
	elif kind == "release":
		var wait := DiplomacyManager.new().release_relief_wait(state, _get_rel())
		var relief := "napięcie spada o %d" % int(DiplomacyManager.RELEASE_TENSION_DROP)
		if wait > 0:
			relief = "napięcie nie spadnie (spadek odnowi się za %s)" % UIConstants.turns_text(wait)
		_confirm_dialog.dialog_text = "Zwolnić wasala: %s?\nBez kosztu, %s." % [name, relief]
```

  W `_on_confirmed`:

```gdscript
	elif action == "renounce":
		DiplomacyManager.new().renounce_suzerainty(state, state.player_religion_id)
	elif action == "release":
		DiplomacyManager.new().release_vassal(state, state.player_religion_id, target_id)
```

- [ ] **Step 7:** `TEST` — PASS, 83 / 1227.
- [ ] **Step 8:** `git add scripts/engine/DiplomacyManager.gd scripts/engine/RelationState.gd scripts/ui/world/ActionPanel.gd scenes/ui/world/ActionPanel.tscn tests/engine/test_interdicts.gd tests/ui/test_action_panel.gd tests/ui/test_world_tab_integration.gd`, commit `feat: wyjście z wasalstwa i zwolnienie wasala (spec 23)`.

### Task 10: sprzątanie UI

**Files:**
- Modify: `scripts/ui/Header.gd`, `scenes/ui/Header.tscn`, `scripts/ui/map/ProvinceDetailHeader.gd`, `scenes/ui/map/ProvinceDetailHeader.tscn`, `scripts/ui/faith/FaithTab.gd`, `scenes/ui/faith/FaithTab.tscn`, `scripts/ui/UIConstants.gd`, `scripts/ui/factions/FactionsTab.gd:24`
- Delete: `scripts/ui/faith/DoctrineList.gd`, `DoctrineRow.gd` (z `.uid`), `scenes/ui/faith/DoctrineList.tscn`, `DoctrineRow.tscn`, `tests/ui/test_doctrine_list.gd`, `test_doctrine_row.gd` (z `.uid`)
- Test: `tests/ui/test_header.gd`, `test_province_detail_header.gd`, `test_faith_tab.gd`, `test_doctrine_actions.gd`, `test_doctrine_info_parity.gd`, `test_idea_inbox.gd`

- [ ] **Step 1: testy.** Dopisz do `test_header.gd`:

```gdscript
func test_header_shows_no_resources_or_food() -> void:
	var state := _make_state()
	add_child_autofree(state)
	var h := await _instance_header(state)
	for label: Label in h.find_children("*", "Label", true, false):
		assert_false(label.text.contains("📦") or label.text.contains("🌾"), str(label.name))
```

  W `test_province_detail_header.gd` zastąp `test_header_renders_resources`:

```gdscript
func test_header_shows_no_gold_or_food():
	var state := _make_state()
	add_child_autofree(state)
	var h := await _instance(state, "mekka")
	for label: Label in h.find_children("*", "Label", true, false):
		assert_false(label.text.contains("💰") or label.text.contains("/turę"), str(label.name))
```

  W `test_faith_tab.gd` zastąp dwa testy:

```gdscript
func test_tab_renders_child_components_without_doctrine_actions_list():
	var state := _make_state()
	add_child_autofree(state)
	var t := await _instance_tab(state)
	assert_not_null(t.get_node("%AxisRadar"))
	assert_not_null(t.get_node("%TraitCard"))
	assert_eq(t.find_children("DoctrineList", "", true, false).size(), 0)

func test_tab_propagates_state_to_children():
	var state := _make_state()
	add_child_autofree(state)
	var t := await _instance_tab(state)
	assert_eq(t.get_node("%AxisRadar").state, state)
	assert_eq(t.get_node("%TraitCard").state, state)
```

  W `test_doctrine_actions.gd` zastąp `test_requirement_text_clears_the_scrollbar` (bez listy zawartość może się mieścić, więc test zmniejsza okno):

```gdscript
func test_content_clears_the_scrollbar() -> void:
	var t := await _tab(_state())
	t.get_node("%AxisRadar").visible = false	# jego 480 px wysokości rozpycha rząd
	(t.get_parent() as Control).size = Vector2(1240, 200)
	await get_tree().process_frame
	await get_tree().process_frame
	var bar: VScrollBar = (t.get_node("%Scroll") as ScrollContainer).get_v_scroll_bar()
	assert_true(bar.visible, "test wymaga widocznego paska")
	var card: Control = t.get_node("%TraitCard")
	assert_lt(card.get_global_rect().end.x, bar.get_global_rect().position.x - 8.0)
```

  W `test_idea_inbox.gd` dodaj po `_tab` funkcję i w `test_new_idea_scrolls_the_tab_to_the_top` oraz `test_replaced_item_scrolls_to_the_top_although_the_count_is_the_same` zamień `await _tab(state)` na `await _short_tab(state)`. Asercje bez zmian:

```gdscript
# Niskie okno, żeby zawartość dała się przewinąć; radar rozpychałby rząd do 480 px.
func _short_tab(state: Node) -> FaithTab:
	var t := await _tab(state)
	t.get_node("%AxisRadar").visible = false
	(t.get_parent() as Control).size = Vector2(1240, 200)
	await get_tree().process_frame
	await get_tree().process_frame
	return t
```

  Wysokość 200 px w obu plikach jest oszacowana. Jeśli zawartość nadal się nie przewija (brak paska albo za mały zakres), zmniejsz okno testu, nie asercję.

  Z `test_doctrine_info_parity.gd` usuń `test_every_axis_threshold_action_has_doctrine_info_entry` i `test_every_doctrine_info_entry_has_matching_axis_threshold`.
- [ ] **Step 2:** `TEST` — FAIL w `test_header_shows_no_resources_or_food`, `test_header_shows_no_gold_or_food` i `test_tab_renders_child_components_without_doctrine_actions_list`.
- [ ] **Step 3: nagłówek.** Z `Header.gd` usuń pola `_resources` i `_food`, trzy linie z `income`, `_resources.text` i `_food.text` oraz funkcje `_compute_income` i `_compute_food`. Z `Header.tscn` usuń węzły `ResourcesLabel` i `FoodLabel`.
- [ ] **Step 4: panel prowincji.** Z `ProvinceDetailHeader.gd` usuń pola `_gold` i `_food` oraz dwie ostatnie linie `refresh()`. Ze sceny usuń węzły `GoldLabel` i `FoodLabel`. Ludność zostaje.
- [ ] **Step 5: zakładka Wiara.** Z `FaithTab.gd` usuń pole `_doctrine_list` i dwa jego wywołania (`bind_state`, `refresh`). Z `FaithTab.tscn` usuń węzeł `DoctrineList` i zasób `id="4"`, a `load_steps=8` zmień na `7`. Etykietę `DoctrineHeading` zmień na „Tradycja i doktryna”. `git rm` pliki z listy „Delete”. Z `UIConstants.gd` usuń `DOCTRINE_INFO` z komentarzem. W `FactionsTab.gd:24` usuń z komentarza zdanie o wzorcu z `DoctrineList`. `DoctrineManager.AXIS_THRESHOLDS`, `Religion.resources` i dane prowincji zostają.
- [ ] **Step 6:** Wyszukaj w `scripts`, `scenes` i `tests` nazwy `DoctrineList`, `DoctrineRow`, `DOCTRINE_INFO`, `ResourcesLabel`, `GoldLabel`, `FoodLabel`. Oczekiwane: tylko asercja w `test_faith_tab.gd`.
- [ ] **Step 7:** `godot --headless --path . --import`, `TEST` — PASS, 81 / 1214 (−2 skrypty; +1 test, −5 −7 −2).
- [ ] **Step 8:** `git add` zmienionych plików po nazwie (usunięte dodał już `git rm`), commit `feat: UI bez martwych akcji doktryn i liczb zasobów (spec 23)`.

## Chunk 4: okno, pomiar i dokumentacja

### Task 11: prawdziwe okno, pomiar „po”, dokumentacja

**Files:** Modify `docs/superpowers/specs/23-playable-core-design.md`, `CLAUDE.md`

- [ ] **Step 1:** `TEST` 5 razy — PASS za każdym razem. Zapisz faktyczną liczbę skryptów i testów.
- [ ] **Step 2: skrypt okna.** Zapisz jako `/tmp/s5b-window.gd`:

```gdscript
extends SceneTree

# Prawdziwe okno, etap 5b. Argument po "--": KATALOG_ZRZUTÓW.
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const COPTS := "coptic_christianity"

var out := ""
var gs: Node
var shell: Node
var failures := 0
var finished := false

func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	_run()

func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > 300000:
		print("WATCHDOG")
		quit(3)
	return false

func _run() -> void:
	await _start(EAST)
	await _cleanup_views()
	await _interdict_and_rewanz()
	await _treaties()
	finished = true
	print("KONIEC doszedł=", finished, " błędy=", failures)
	quit(0 if failures == 0 else 1)

func _frames(n: int = 4) -> void:
	for i in n:
		await process_frame

func _unlock() -> void:
	await create_timer(0.6).timeout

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
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))

func _scroll_of(control: Control) -> ScrollContainer:
	var node := control.get_parent()
	while node != null and not node is ScrollContainer:
		node = node.get_parent()
	return node as ScrollContainer

func _reveal(control: Control) -> void:
	var scroll := _scroll_of(control)
	if scroll != null:
		scroll.ensure_control_visible(control)
		await _frames()

func _in_window(control: Control, what: String) -> void:
	await _reveal(control)
	var rect := control.get_global_rect()
	var ok := control.is_visible_in_tree() and root.get_visible_rect().encloses(rect)
	var scroll := _scroll_of(control)
	if scroll != null:
		ok = ok and scroll.get_global_rect().grow(1.0).encloses(rect)
	_expect(ok, what + " w oknie")

# Prawdziwe kliknięcie; zasłonięty albo ucięty przycisk nie dostanie zdarzenia.
func _click(button: BaseButton) -> void:
	await _reveal(button)
	var what := String(button.name)
	var hit := [false]
	button.pressed.connect(func() -> void: hit[0] = true, CONNECT_ONE_SHOT)
	var p: Vector2 = button.get_global_transform_with_canvas() * (button.size / 2.0)
	var motion := InputEventMouseMotion.new()
	motion.position = p
	motion.global_position = p
	root.push_input(motion, true)
	await _frames(2)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = p
		event.global_position = p
		root.push_input(event, true)
		await _frames(1)
	await _frames()
	if not hit[0]:
		_expect(false, "klik w " + what)

func _start(player_id: String) -> void:
	await _frames()
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await _frames(10)
	gs = root.get_node("GameState")
	change_scene_to_file("res://scenes/Main.tscn")
	await _frames(8)
	# Bez typów klas UI: MainShell odwołuje się do autoloadu, którego kompilacja skryptu -s nie widzi.
	var menu: Control = current_scene.get_node("StartMenu")
	for card: Button in menu.get_node("%ReligionGrid").get_children():
		if card.get_meta("religion_id") == player_id:
			await _click(card)
	await _click(menu.get_node("%StartButton"))
	await _frames(10)
	shell = current_scene
	print("okno=", root.get_visible_rect(), " gracz=", gs.player_religion_id)

func _tab(node_name: String) -> void:
	await _click(shell.get_node("%TabBar").get_node(node_name))

func _panel() -> Node:
	return shell.get_node("%WorldTab").get_node("%ActionPanel")

func _select(religion_id: String) -> void:
	shell.get_node("%WorldTab").preselect_religion(religion_id)
	await _frames()

func _rel(other_id: String) -> RelationState:
	return DiplomacyManager.new().get_or_create_relation(gs, EAST, other_id)

# Okno potwierdzenia jest osobnym Window, więc OK wywołuje sygnał, a nie klik.
func _confirm(button_name: String, shot: String) -> void:
	await _in_window(_panel().get_node(button_name), button_name)
	await _click(_panel().get_node(button_name))
	var dialog: ConfirmationDialog = _panel().get_node("%ConfirmDialog")
	_expect(dialog.visible, "potwierdzenie: " + button_name)
	print(dialog.dialog_text)
	await _shot(shot)
	dialog.get_ok_button().emit_signal("pressed")
	await _frames()

func _cleanup_views() -> void:
	await _tab("%FaithButton")
	await _shot("1-faith")
	await _tab("%MapButton")
	await _click(shell.get_node("%MapTab").get_node("%MapView").get_node_for_id("karthago").get_node("%ClickArea"))
	await _unlock()
	await _shot("2-province-panel")

# STAN WYMUSZONY: tura 25 i świeżo zakończone wojny Zachodu. Los i resztę robi tura.
func _interdict_and_rewanz() -> void:
	gs.current_turn = 25
	var seen_interdict := false
	var seen_offer := false
	for i in 40:
		if seen_interdict and seen_offer:
			break
		if gs.is_game_over() or gs.get_player_religion().defeated_at_turn != -1:
			break
		var dm := DiplomacyManager.new()
		var west: Religion = gs.get_religion(WEST)
		west.prestige = 500
		west.last_interdicts.clear()
		# Najpierw interdykt przeciw graczowi, potem przeciw Koptom, z propozycją dla gracza.
		var target_id := COPTS if seen_interdict else EAST
		var other_id := EAST if seen_interdict else COPTS
		var feud := dm.get_or_create_relation(gs, WEST, target_id)
		feud.war_ended_turn = gs.current_turn
		feud.military_tension = 55.0
		dm.get_or_create_relation(gs, WEST, other_id).military_tension = 0.0
		_rel(COPTS).military_tension = 60.0
		await _click(shell.get_node("%Header").get_node("%EndTurnButton"))
		for j in 10:
			await _unlock()
			if shell._war_dialog != null:
				var title: String = shell._war_dialog.get_node("%TitleLabel").text
				var options: Node = shell._war_dialog.get_node("%OptionsBox")
				if title.begins_with("Potępienie"):
					print(title, "\n", shell._war_dialog.get_node("%BodyLabel").text)
					await _in_window(shell._war_dialog.get_node("Center/Panel"), "okienko potępienia")
					if not seen_offer:
						await _shot("6-join-offer")
						var prestige: int = gs.get_player_religion().prestige
						await _click(options.get_child(0))
						_expect(gs.get_player_religion().prestige == prestige + 5, "dołączenie daje 5 prestiżu")
						seen_offer = true
						continue
				await _click(options.get_child(-1))
			elif shell._summary_dialog != null:
				var text: String = shell._summary_dialog.get_node("%OwnLabel").text
				if text.contains("Interdykt przeciw Tobie") and not seen_interdict:
					print(text)
					await _shot("3-summary-interdict")
				await _click(shell._summary_dialog.get_node("%CloseButton"))
			else:
				break
		var player: Religion = gs.get_player_religion()
		if not seen_interdict and player.interdict_grievance_from_id == WEST:
			seen_interdict = true
			await _check_rewanz(player)
	_expect(seen_interdict, "interdykt NPC przeciw graczowi")
	_expect(seen_offer, "propozycja dołączenia")

func _check_rewanz(player: Religion) -> void:
	await _tab("%WorldButton")
	await _select(WEST)
	var label: Label = _panel().get_node("%GrievanceLabel")
	var button: Button = _panel().get_node("%RewanzButton")
	print(label.text)
	await _in_window(label, "ramka interdyktu")
	await _in_window(button, "przycisk Rewanż")
	await _shot("4-rewanz")
	var weariness := player.war_weariness
	player.war_weariness = 85.0	# STAN WYMUSZONY
	shell.refresh()
	await _frames()
	print(label.text)
	_expect(button.visible and button.disabled, "zablokowany Rewanż widoczny")
	await _in_window(label, "ramka z powodem blokady")
	await _shot("5-rewanz-blocked")
	player.war_weariness = weariness
	shell.refresh()

func _treaties() -> void:
	await _tab("%WorldButton")
	await _select(COPTS)
	# STAN WYMUSZONY: sojusz, a potem obie strony wasalstwa.
	gs.active_wars.clear()
	var player: Religion = gs.get_player_religion()
	player.prestige = 100
	_rel(COPTS).alliance_active = true
	shell.refresh()
	await _shot("7-allied")
	await _confirm("%BreakAllianceButton", "8-break-alliance")
	_expect(not _rel(COPTS).alliance_active and player.prestige == 90, "sojusz zerwany za 10")
	player.suzerain_id = COPTS
	shell.refresh()
	await _confirm("%RenounceButton", "9-renounce")
	_expect(player.suzerain_id == "" and player.prestige == 80, "zwierzchnictwo wypowiedziane za 10")
	gs.get_religion(COPTS).suzerain_id = EAST
	shell.refresh()
	await _confirm("%ReleaseButton", "10-release")
	_expect(gs.get_religion(COPTS).suzerain_id == "" and player.prestige == 80, "wasal zwolniony za darmo")
	_rel(COPTS).suzerainty_bonus_turn = gs.current_turn	# STAN WYMUSZONY: premia już wzięta
	shell.refresh()
	await _in_window(_panel().get_node("%VassalBonusLabel"), "informacja o odnowieniu premii")
	await _shot("10b-bonus-renewal")
	# Najdłuższe potwierdzenie: dołączają wszyscy pozostali, a ochrona początkowa jeszcze działa.
	gs.current_turn = 1
	gs.provoked_by_player.clear()
	for religion: Religion in gs.all_religions():
		if not religion.id in [EAST, COPTS]:
			DiplomacyManager.new().get_or_create_relation(gs, religion.id, COPTS).military_tension = 60.0
	shell.refresh()
	await _confirm("%InterdictButton", "11-interdict-confirm")
	var dialog: ConfirmationDialog = _panel().get_node("%ConfirmDialog")
	_expect(dialog.dialog_text.contains("ochronę początkową"), "ostrzeżenie o utracie ochrony")
	_expect(dialog.size.x <= 1280 and dialog.size.y <= 720, "potwierdzenie interdyktu mieści się w oknie: %s" % dialog.size)
	_expect(gs.provoked_by_player.has(COPTS), "interdykt gracza zdejmuje ochronę")
	await _shot("12-after")
```

- [ ] **Step 3: okno.** W tle, z wyjściem do pliku, **bez** `--headless`: `godot --path . -s /tmp/s5b-window.gd -- "$PWD/cmux-assets/spec-23-stage-5b"`. Oczekiwane: `okno=[P: (0.0, 0.0), S: (1280.0, 720.0)]`, `KONIEC doszedł=true błędy=0`, brak `SCRIPT ERROR` i `WATCHDOG`. Skryptu nie uruchamiano; przy błędzie najpierw sprawdź sam skrypt.

  Obejrzyj wszystkie zrzuty. Sprawdź: teksty po polsku i nieucięte, brak ID w rodzaju `western_christianity`, siatka akcji mieści długie napisy, ramka Rewanżu i tekst w oknie potwierdzenia się zawijają, Wiara, nagłówek i panel prowincji nie mają pustych miejsc po usuniętych elementach. Błąd wyglądu naprawiaj osobnym cyklem test → poprawka → commit. Zrzutów nie commituj.
- [ ] **Step 4: pomiar „po”.** W tle: `godot --headless --path . -s /tmp/s5b-measure.gd > /tmp/s5b-measure-after.log 2>&1`. **Tylko raport, bez strojenia.** Odpowiedz:
  1. Czy któraś z 70 biernych partii kończy się przed turą 40. Jeśli tak, zgłoś to na początku raportu i nie zamykaj etapu.
  2. Zwycięzcy i tury końca przed i po.
  3. Ile interdyktów na partię, ile przeciw graczowi, od której tury; żaden nie może wypaść przed turą 21, bo gracz jest bierny.
  4. Ile dołączeń i propozycji dla gracza; jeśli okienko wyskakuje w większości tur, zgłoś to.
  5. Ile wojen z Rewanżu i ile koalicji przed i po.
- [ ] **Step 5: spec.** W „Etap 5b” przed „### Poza zakresem” wstaw `### Pomiar po wdrożeniu` (tabela przed/po, 10 ziaren na wiersz) i `### Rozstrzygnięcia z wdrożenia` (punkt 9 planu i odstępstwa, które wyszły we wdrożeniu; decyzje użytkownika z punktów 1–4, 16 i 18 już są w specu). W „Plany” zastąp „Plan 5b powstaje po wdrożeniu etapu 5a.” tekstem: „dla 5b: `docs/superpowers/plans/23-playable-core-stage-5b.md`.” W liniach o usterkach Rewanżu „Przeniesione do etapu 5” (128 i 184) dopisz „(załatwione w etapie 5b)”.
- [ ] **Step 6: `CLAUDE.md`.** Liczbę w `# Full suite (currently … tests)` zmień na faktyczną ze Stepu 1. W opisie `process_turn` po „NPC war declarations” dopisz „→ NPC interdicts”. Usuń zdanie „Do etapu 5 Rewanż jest dla gracza nieosiągalny (brak interdyktów NPC).” W zdaniu o `TurnManager.NPC_GRACE_TURNS` zmień „nie zaczynają wojen ani misji” na „nie zaczynają wojen, misji ani interdyktów”, a „religia zaatakowana przez gracza” na „religia zaatakowana przez gracza (wojna, kaznodzieje, interdykt)”. Na końcu akapitu „Spec 23” dopisz:

  > Etap 5b: `DiplomacyManager` trzyma interdykt i dołączanie do potępienia (`interdict_block_reason`, `can_join_condemnation`), `break_alliance`, `renounce_suzerainty` i `release_vassal`; powód i szansę NPC ustala `AIManager.choose_interdict_target` / `should_interdict`. Propozycja dołączenia dla gracza czeka w `GameState.pending_condemnations` do najbliższego End Turn, w tym samym okienku co pokój. `interdict_grievance_until` i `condemned_until` to granice wyłączne: ostatnia tura to wartość minus 1. Rewanż trwa 10 pełnych tur po turze interdyktu. NPC nie potępia sojusznika, patrona ani wasala (`has_bond`) ani religii, z którą prowadzi wojnę. Tę samą religię ten sam autor, także gracz, potępia raz na `INTERDICT_REPEAT_TURNS` tur. Premia za przyjęcie zwierzchnictwa i spadek napięcia po zwolnieniu należą się raz na parę i odnawiają się po `SUZERAINTY_BONUS_RENEWAL_TURNS` turach od ostatniego przyznania (`suzerainty_bonus_wait`, `release_relief_wait`). Rewanż w zakładce Świat bierze powód blokady z `WarManager.declare_block_reason`, a teksty z `ProvinceActions.DECLARE_BLOCK_TEXTS`.
- [ ] **Step 7:** `TEST` — PASS, liczba jak w Stepie 1. `git add CLAUDE.md docs/superpowers/specs/23-playable-core-design.md`, commit `docs: etap 5b w specu i CLAUDE.md (spec 23)`.
- [ ] **Step 8:** Zgłoś użytkownikowi ścieżki zrzutów, faktyczną liczbę testów, wyniki pomiaru, odstępstwa od planu i decyzje otwarte.
