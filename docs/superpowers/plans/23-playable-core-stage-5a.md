# Etap 5a: żywy świat — plan wdrożenia

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Gracz i NPC nawracają prowincje kaznodziejami i bronią się przed nimi, świat startuje ze skonfliktowanymi relacjami, a po każdej turze gracz widzi, co się stało.

**Architecture:** Nowy bezstanowy `PreacherManager` trzyma wszystkie reguły (bramka, misje, presja, nawrócenie, obrona) wspólne dla gracza i NPC; `TurnManager` woła go raz na turę, zaraz po schizmach. Managery dopisują zdarzenia do `GameState.turn_events`, a UI tylko je czyta i składa z nich podsumowanie.

**Tech Stack:** Godot 4.8, GDScript 2.0, GUT.

**Spec:** `docs/superpowers/specs/23-playable-core-design.md`, „Etap 5a: żywy świat”; relacje startowe: `docs/superpowers/specs/05-religion-profiles-design.md` §4.

## Rozstrzygnięcia

Punkty 1–3, 5–15 i 16 są potwierdzone (25.12.2026) i wpisane do specu; punkt 4 to skutek uboczny do etapu 5b.

Liczby pochodzą z prototypu poza repo (`/tmp/s5a-proto/proto.gd`, 10 ziaren na religię, limit 200 tur). Prototyp to przybliżenie, nie kod z tego planu.

1. **NPC nie wysyłają kaznodziejów przez pierwsze 20 tur**, tak jak nie wypowiadają wojen (jedna stała `NPC_GRACE_TURNS`; gracz może od razu; wyjątek w punkcie 16). Bez tego bierne chrześcijaństwo wschodnie kończyło w turach 31–43 (8 z 10 partii przed 40). Z ochroną i regułą z punktu 2 żadna z 70 biernych partii nie kończy się przed turą 48.
2. **NPC reaguje na kaznodziejów z szansą 25% na turę** (`AI_REACT_CHANCE`, osobny los na każdą zagrożoną prowincję, od presji 70); wybór reakcji i koszty bez zmian. Gracza to nie dotyczy. Przy reakcji co turę bot gracza, który stale trzyma dwie misje, zdobywał prowincję w 9 z 70 partii; przy 25% w 69 z 70, a razem z punktem 16 w 60 z 70.
3. **Napięcia startowe zostają bez zmian.** Same nie wywołają wojny NPC z NPC: najwyższe to 80, spada o 1 na turę, więc w turze 21 zostaje 60, a próg to 70. Te wojny biorą się z +10 za kaznodziejów i `Stłum`. W biernych partiach prototypu pierwsza wypada w turach 32–71, a w 14 z 70 nie ma jej wcale.
4. **Partie robią się krótkie (do etapu 5b).** Bierna gra kończy się w prototypie w turach 48–181, najczęściej 50–90, a przed zmianami trwała do limitu 200 (chrześcijaństwo wschodnie: 131–173). Z botem z punktu 2 przed turą 40 kończy się 22 z 70 partii; test z etapu 1 dotyczy tylko biernych.
5. **Kiedy NPC wysyła (spec nie mówi):** jak uczonych, 15% szansy na turę przy prestiżu co najmniej 50; cel to dozwolona prowincja z największą już presją tej religii, przy remisie pierwsza na liście prowincji.
6. **Ostatnia prowincja:** bramka od razu odmawia wysłania i pokazuje powód. Reguła jest też sprawdzana w chwili nawrócenia, bo prowincja może stać się ostatnią w trakcie misji. Islam startuje z jedną prowincją, więc na początku nie da się go nawracać.
7. **Presja po zmianie właściciela:** presja byłego właściciela spada do najwyżej 50, a liczniki nawrócenia i zignorowane ostrzeżenia się zerują. Bez tego prowincja z własną presją 85 wracałaby do poprzedniego właściciela. Dotyczy nawrócenia, aneksji i schizmy.
8. **Misja w drodze:** wybuch wojny albo sojusz jej nie przerywa (bramka działa przy wysyłaniu). Kończy się, gdy wysyłający został pokonany albo sam przejął prowincję. Gdy prowincję przejmie ktoś trzeci, trwa dalej.
9. **Na co odpowiada reakcja:** na najsilniejszą obcą presję powyżej 50. Religie spoza gry (`judaism`, `germanic_paganism` w danych) i pokonane nie zagrażają i nie nawracają.
10. **`Ignoruj`** jest darmowe i nie zużywa reakcji tury. Gasi licznik na zakładce Mapa, ale `Stłum` i `Dialoguj` zostają dostępne w panelu prowincji. Powyżej 85 przycisku nie ma. Ostrzeżenie wraca, gdy presja przekroczy 85, albo od nowa, gdy najpierw spadnie do 50.
11. **Pokonane religie** nie wysyłają, nie bronią się i nie nawracają.
12. **Religie ze schizmy** zaczynają bez relacji (0/0/0), jak dziś. Wartości z pliku dostaje tylko 7 religii startowych.
13. **Miejsce w turze:** misje, spadek presji, obrona NPC i nawrócenie idą zaraz po schizmach. Dzięki temu prognoza `SchismManager.will_split_next_turn` zostaje prawdziwa bez zmian; pilnuje tego test. Spadek o 2 nie działa w turze, w której misja dodała presję.
14. **Podsumowanie** nie pojawia się po końcu gry ani po porażce gracza. Zawiera też koniec wojny, aneksję i wypędzenie kaznodziejów gracza. Nie wymienia tego, co gracz sam zrobił między turami.
15. **Miejsce przycisku:** `Wyślij kaznodziejów` jest ostatni w panelu, pod `→ Dyplomacja`, bo wtedy test dwukliku nadal ma sens. Przy 1280x720 i kilku paskach presji jest ucięty albo wymaga przewinięcia (wyliczone, nie zmierzone).
16. **Agresja gracza zdejmuje 20-turową ochronę, ale tylko dla zaatakowanej religii i tylko wobec gracza.** Gdy gracz wypowie wojnę religii X albo wyśle kaznodziejów do jej prowincji, X może od razu wysyłać kaznodziejów do gracza i wypowiedzieć mu wojnę (próg napięcia 70 i reszta bramek bez zmian).
    - Zostaje na stałe: także po pokoju, po końcu misji i po zmianie właściciela prowincji. Czyści ją tylko `GameState.reset()`. Od tury 21 nie ma już znaczenia.
    - Gracz jest uprzedzany jednym zdaniem przy `Wyślij kaznodziejów` i na liście casus belli, tylko dopóki to coś zmienia: do tury 20 i dopóki ta religia nie została jeszcze zaatakowana.
    - Nie liczy się próba odrzucona przez bramkę, wojna wypowiedziana przez NPC, `Stłum` ani `Dialoguj`.
    - Religia powstała ze schizmy X nie dziedziczy zgody. Misja gracza, która była już w jej prowincji, też jej nie daje; dopiero nowy atak gracza.
    - **Skutek dla islamu:** startuje z napięciem 65–80 wobec czterech religii i jedną prowincją. W prototypie bot, który od tury 1 wysyła kaznodziejów, dostaje wojnę w turach 1–4 i odpada w 8 z 10 partii, najczęściej w turach 20–25. Bez tego punktu odpadał w 6 z 10, od tury 39.

## Zasady

- Identyfikatory w kodzie po angielsku, teksty UI i komentarze po polsku z pełnymi znakami. Wcięcia tabulatorami. Węzły przez `%Name`. Sygnały przez `emit_signal("nazwa")`.
- Bloki `diff` są względem stanu po poprzednim zadaniu: `-` usuń, `+` dodaj, reszta to kontekst. Blok „nowy plik” to cała treść, „dopisz” oznacza koniec pliku.
- Komenda testów (poniżej `TEST`), około 25 s, z katalogu repo:
  `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`
- Po dodaniu nowego pliku `.gd` uruchom `godot --headless --path . --import` i commituj też jego `.uid`.
- Plik testów, który się nie parsuje, GUT po cichu pomija i kończy z „All tests passed!”. Zawsze porównuj liczbę skryptów i testów.
- **Stan wyjściowy (sprawdzony uruchomieniem): 77 skryptów / 1099 testów, PASS.**
- **Liczby po zadaniach są WYLICZONE, nie sprawdzone.** Kodu gry z tego planu nikt nie uruchamiał:

| Po zadaniu | Skrypty | Testy |
|---|---|---|
| 1 | 78 | 1102 (+3) |
| 2 | 78 | 1106 (+4) |
| 3 | 78 | 1109 (+3) |
| 4 | 79 | 1116 (+7) |
| 5 | 79 | 1122 (+6) |
| 6 | 79 | 1127 (+5) |
| 7 | 79 | 1132 (+5) |
| 8 | 80 | 1136 (+4) |
| 9 | 80 | 1142 (+6) |
| 10 | 81 | 1149 (+7) |
| 11 | 82 | 1156 (+7) |

- Gdy test nie przechodzi, najpierw sprawdź, czy błąd nie jest w teście z planu. Popraw go bez osłabiania asercji i zgłoś różnicę.
- `tests/engine/test_full_game.gd` przechodzi **bez zmian** do Tasku 6 włącznie. Zmienia go tylko Task 7. Jeśli po Tasku 7 bierna partia kończy się przed turą 40, zatrzymaj się i zgłoś; nie zmieniaj progów.
- Nie commituj `cmux-assets/` ani `.gitignore`: nigdy `git add -A`, pliki dodawaj po nazwie.
- Skrypty pomiarowe i okna trzymaj w `/tmp`, uruchamiaj w tle z wyjściem do pliku.
- Do commitów dodawaj linię `Co-Authored-By` według instrukcji sesji, która je tworzy.
- Poza zakresem: etap 5b, strojenie balansu, kryzys prowincji i ubytek ludności przy presji, wskaźnik presji geograficznej, zmiany w wymianie idei przez misjonarzy.

## Stan silnika, na którym opiera się plan (sprawdzony w kodzie)

- `Province.pressure` to słownik religia → 0–100, razem z presją właściciela (50–85 na starcie). `_apply_passive_pressure` dodaje co turę 2 (góry i pustynia: 1) za każdą sąsiednią prowincję innej religii, dziś bez limitu.
- `PressureBars` pomija religie, których nie ma w grze. `ProvinceNode` barwi prowincję od obcej presji 61 i pulsuje powyżej 85, więc mapa sama pokaże zagrożenie.
- Właściciela zmieniają tylko `WarManager._apply_annexation` i `SchismManager._transfer_provinces`.
- `WarManager.occupied_provinces` liczy tylko prowincje należące do obrońcy, więc nawrócona sama wypada z okupacji i z żądań pokojowych.
- `SchismManager._can_split` wymaga co najmniej 2 prowincji. Nawrócenie **przed** `_process_schisms` psułoby prognozę, stąd rozstrzygnięcie 13.
- `VictoryManager._is_homeland_secured` liczy każdą prowincję spoza listy ojczystej, więc nawrócenie otwiera bramkę Słowian i Koptów bez zmian w kodzie. Potrzebny jest tylko test.
- Religia traci grę po 5 turach bez prowincji. Ostatniej nie da się nawrócić, więc samo nawracanie nikogo nie eliminuje.
- `GameState.initialize` nie tworzy relacji, a testy sprawdzają, że lista jest pusta. Relacje startowe ładuje więc osobny loader wołany ze `StartMenu`.
- `Header` tworzy własny `TurnManager` z losowym AI. Test UI, który klika „Zakończ turę”, musi sam zadbać o stan, w którym AI niczego nie zmieni.

### Istniejące testy do zmiany

| Test | Dlaczego | Zmiana |
|---|---|---|
| `test_turn_manager.gd::test_npc_declares_war_when_tension_high` | gra w turze 1 | Task 2: tura 21 |
| `test_peace_offers.gd` (atrapa AI) | `choose_war_target` ma nowy parametr | Task 2: nowa sygnatura |
| `test_full_game.gd` (oba testy) | wymaga nierozstrzygniętej partii i braku schizm | Task 7: „nie przed turą 40”, relacje startowe |
| `test_victory_progress.gd::QuietAI` | prestiż 1000 i tury bliskie 200: NPC wysyłałyby kaznodziejów | Task 7: AI bez kaznodziejów |
| `test_coptic_citadel.gd` | bierni Koptowie straciliby cytadelę po turze 20 | Task 7: AI bez kaznodziejów |
| `test_doctrine_reachability.gd::NoScholarAI` | 45 tur, gracz musi mieć 2 prowincje | Task 7: AI bez kaznodziejów |
| `test_province_war_actions.gd::_double_click_in_picker` | nowy przycisk wydłuża panel, więc pod kursorem ląduje inny | Task 9: sprawdza też `PreachButton` |

`test_war_reachability.gd` gra do 40 tur, ale kończy po pierwszej zdobyczy. Gracz i AI dzielą w nim jeden generator losowy, a Task 2 zmienia kolejność losowań (przez 20 tur wojnę losują tylko NPC zaatakowane przez gracza). Porażka po Tasku 2 oznacza więc inny ciąg losowy: zatrzymaj się i zgłoś. Jeśli padnie dopiero po Tasku 7, wycisz w nim kaznodziejów tak samo i zgłoś to.

## Pliki

| Plik | Odpowiedzialność po zmianie |
|---|---|
| `data/relations_historical.json` (nowy) | relacje startowe ze spec 05 §4 |
| `scripts/engine/RelationLoader.gd` (nowy) | wpisuje relacje startowe do `GameState` |
| `scripts/engine/PreacherMission.gd` (nowy) | dane jednej misji |
| `scripts/engine/PreacherManager.gd` (nowy) | bramka, misje, spadek presji, nawrócenie, obrona, ostrzeżenia |
| `scripts/engine/Province.gd` | licznik nawrócenia, ignorowane ostrzeżenia, ostatnia reakcja, `change_owner` |
| `scripts/engine/AIManager.gd` | czy i gdzie NPC wysyła, jak się broni |
| `scripts/engine/TurnManager.gd` | limit presji biernej, 20 spokojnych tur, nowe kroki, zdarzenia |
| `scripts/engine/GameState.gd` | `provoked_by_player`, `preacher_missions`, `turn_events`, `record_event` |
| `scripts/engine/WarManager.gd`, `SchismManager.gd` | `change_owner` i zdarzenia; `WarManager` zapisuje też agresję gracza |
| `scripts/ui/map/ProvinceActions.gd` + scena | przycisk `Wyślij kaznodziejów`, ostrzeżenie o utracie ochrony |
| `scripts/ui/map/CBPicker.gd` + scena | to samo ostrzeżenie na liście casus belli |
| `scripts/ui/map/DefenseActions.gd` + scena (nowe) | ostrzeżenie i reakcje we własnej prowincji |
| `scripts/ui/map/ProvinceDetailPanel.gd` + scena, `MapTab.gd` | podpięcie |
| `scripts/ui/TabBar.gd` | kropka i liczba zagrożonych prowincji na „Mapa” |
| `scripts/ui/TurnSummary.gd` (nowy) | teksty podsumowania ze zdarzeń |
| `scripts/ui/dialogs/TurnSummaryDialog.gd` + scena (nowe), `scripts/ui/MainShell.gd` | okienko i jego miejsce w kolejce |
| `scripts/ui/UIConstants.gd`, `scripts/ui/faith/IdeaCard.gd` | wspólny tekst „Zdenerwuje: …” |

---

## Chunk 1: relacje i misje

### Task 0: pomiar przed zmianami

Musi być pierwszy, bo później nie ma już starego kodu.

- [ ] **Step 1:** `git status --short` — tylko nieśledzone `cmux-assets/`. `TEST` — 77 / 1099, PASS.
- [ ] **Step 2: skrypt.** Zapisz jako `/tmp/s5a-measure.gd` (sprawdzony uruchomieniem na kodzie przed zmianami; trybu `preach` i gałęzi z nowymi klasami nikt jeszcze nie uruchamiał):

```gdscript
extends SceneTree

# Pomiar etapu 5a. Ten sam plik działa na kodzie przed zmianami i po nich: nowe klasy ładuje
# po ścieżce, a tryb "preach" pomija, gdy ich nie ma.
const PLAYABLE: Array[String] = ["islam", "western_christianity", "eastern_christianity",
	"zoroastrianism", "coptic_christianity", "arabian_paganism", "slavic_paganism"]
const SEEDS := 10
const PREACHERS := "res://scripts/engine/PreacherManager.gd"
const RELATIONS := "res://scripts/engine/RelationLoader.gd"

var preachers: RefCounted = null

func _initialize() -> void:
	if ResourceLoader.exists(PREACHERS):
		preachers = load(PREACHERS).new()
	print("kaznodzieje: ", preachers != null, " | relacje startowe: ", ResourceLoader.exists(RELATIONS))
	for player_id: String in PLAYABLE:
		_series(player_id, "passive")
	if preachers != null:
		for player_id: String in PLAYABLE:
			_series(player_id, "preach")
	quit()

func _new_game(player_id: String) -> Node:
	var gs: Node = load("res://scripts/engine/GameState.gd").new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	if ResourceLoader.exists(RELATIONS):
		load(RELATIONS).call("apply_from_file", gs, "res://data/relations_historical.json")
	return gs

# Bot: broni swoich prowincji i wysyła kaznodziejów tam, gdzie ma już największą presję.
func _preach(gs: Node, player: Religion) -> void:
	for province: Province in gs.province_graph.provinces_with_owner(player.id):
		preachers.call("react", gs, province.id, "suppress")
	while true:
		var best: Province = null
		for province: Province in gs.province_graph.all_provinces():
			if preachers.call("block_reason", gs, player.id, province.id) == "" and (best == null
					or province.get_pressure(player.id) > best.get_pressure(player.id)):
				best = province
		if best == null or not preachers.call("dispatch", gs, player.id, best.id):
			return

func _series(player_id: String, mode: String) -> void:
	var results := {}
	var ends: Array[int] = []
	var first_war: Array[int] = []
	var first_conversion: Array[int] = []
	var gained: Array[int] = []
	var lost: Array[int] = []
	var others: Array[int] = []
	var prestige := {}
	for seed_value in range(1, SEEDS + 1):
		seed(seed_value)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var gs := _new_game(player_id)
		var tm := TurnManager.new()
		tm.set_ai_override(AIManager.new(rng))
		var player: Religion = gs.get_player_religion()
		var war_turn := -1
		var conversion_turn := -1
		var counts := [0, 0, 0]
		while not gs.is_game_over() and player.defeated_at_turn == -1:
			if mode == "preach":
				_preach(gs, player)
			var turn: int = gs.current_turn
			tm.process_turn(gs)
			if war_turn == -1 and not gs.active_wars.is_empty():
				war_turn = turn
			var events: Variant = gs.get("turn_events")	# null przed zmianami
			for event: Dictionary in (events if events != null else []):
				if event["kind"] != "converted":
					continue
				if conversion_turn == -1:
					conversion_turn = turn
				counts[0 if event["to_id"] == player_id else (1 if event["from_id"] == player_id else 2)] += 1
			if gs.current_turn == 41:
				for religion: Religion in gs.all_religions():
					prestige[religion.id] = prestige.get(religion.id, 0) + religion.prestige
		var result: String = "porażka %s" % player.defeated_reason if gs.game_outcome == null \
				else "%s/%s" % [gs.game_outcome.winner_id, gs.game_outcome.reason]
		results[result] = results.get(result, 0) + 1
		ends.append(gs.current_turn)
		first_war.append(war_turn)
		first_conversion.append(conversion_turn)
		gained.append(counts[0])
		lost.append(counts[1])
		others.append(counts[2])
		gs.free()
	print("%s | %s | %s | koniec %s" % [mode, player_id, results, ends])
	print("    1. wojna %s | 1. nawrócenie %s" % [first_war, first_conversion])
	print("    nawrócenia: gracz zyskał %s, stracił %s, NPC-NPC %s" % [gained, lost, others])
	print("    suma prestiżu w turze 41 (partie, które do niej doszły): %s" % [prestige])
```

- [ ] **Step 3:** `godot --headless --path . -s /tmp/s5a-measure.gd > /tmp/s5a-measure-before.log 2>&1`

  Oczekiwane (wynik autora planu na `a1ecbde`): chrześcijaństwo wschodnie wygrywa `prestige_hegemony` w turach 131–173 (10/10), pozostałe 6 religii dochodzi do limitu 200 tur, zero wojen i nawróceń. Zachowaj log do ostatniego zadania. Bez commitu.

### Task 1: relacje startowe

**Files:**
- Create: `data/relations_historical.json`, `scripts/engine/RelationLoader.gd`
- Modify: `scripts/ui/StartMenu.gd`
- Test: `tests/engine/test_relation_loader.gd` (nowy), `tests/ui/test_start_menu.gd`

- [ ] **Step 1: testy.** Nowy plik `tests/engine/test_relation_loader.gd`:

```gdscript
extends GutTest

const GameStateScript := preload("res://scripts/engine/GameState.gd")
const PATH := "res://data/relations_historical.json"

func _state() -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("islam", ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	RelationLoader.apply_from_file(gs, PATH)
	return gs

func _values(gs: Node, a: String, b: String) -> Array:
	var rel := DiplomacyManager.new().get_or_create_relation(gs, a, b)
	return [rel.military_tension, rel.theological_trust, rel.economic_cooperation]

func test_every_pair_of_the_seven_religions_starts_with_a_relation() -> void:
	var gs := _state()
	assert_eq(gs.relations.size(), 21)
	for rel: RelationState in gs.relations:
		assert_gt(rel.military_tension, 0.0, "%s–%s" % [rel.religion_a_id, rel.religion_b_id])

# Spec 05 §4: [napięcie, zaufanie, współpraca].
func test_values_come_from_spec_05() -> void:
	var gs := _state()
	for row: Array in [
			["islam", "western_christianity", 70.0, 10.0],
			["islam", "eastern_christianity", 65.0, 15.0],
			["islam", "zoroastrianism", 80.0, 5.0],
			["islam", "coptic_christianity", 40.0, 20.0],
			["islam", "arabian_paganism", 75.0, 5.0],
			["western_christianity", "eastern_christianity", 25.0, 40.0],
			["western_christianity", "zoroastrianism", 30.0, 15.0],
			["western_christianity", "coptic_christianity", 20.0, 30.0],
			["western_christianity", "arabian_paganism", 25.0, 10.0],
			["eastern_christianity", "zoroastrianism", 45.0, 20.0],
			["eastern_christianity", "coptic_christianity", 30.0, 20.0],
			["eastern_christianity", "arabian_paganism", 20.0, 10.0],
			["zoroastrianism", "coptic_christianity", 15.0, 15.0],
			["zoroastrianism", "arabian_paganism", 35.0, 10.0],
			["coptic_christianity", "arabian_paganism", 15.0, 15.0],
			["slavic_paganism", "eastern_christianity", 40.0, 15.0],
			["slavic_paganism", "islam", 20.0, 20.0]]:
		assert_eq(_values(gs, row[0], row[1]), [row[2], row[3], 20.0], "%s–%s" % [row[0], row[1]])
```

W `tests/ui/test_start_menu.gd` dopisz (bez klikania „Start”, bo zmieniłoby scenę testów):

```gdscript
func test_new_game_starts_with_historical_relations():
	var m := await _instance_menu()
	m._start_game("islam")
	assert_eq(GameState.player_religion_id, "islam")
	assert_eq(DiplomacyManager.new().get_or_create_relation(GameState, "islam", "zoroastrianism").military_tension, 80.0)
	GameState.reset()
```

- [ ] **Step 2:** `TEST` — FAIL: `test_relation_loader.gd` się nie parsuje (brak `RelationLoader`), w `test_start_menu.gd` brak `_start_game`.
- [ ] **Step 3: dane.** Nowy plik `data/relations_historical.json`:

```json
{
  "default": {"military_tension": 20, "theological_trust": 20, "economic_cooperation": 20},
  "pairs": [
    {"a": "islam", "b": "western_christianity", "military_tension": 70, "theological_trust": 10},
    {"a": "islam", "b": "eastern_christianity", "military_tension": 65, "theological_trust": 15},
    {"a": "islam", "b": "zoroastrianism", "military_tension": 80, "theological_trust": 5},
    {"a": "islam", "b": "coptic_christianity", "military_tension": 40, "theological_trust": 20},
    {"a": "islam", "b": "arabian_paganism", "military_tension": 75, "theological_trust": 5},
    {"a": "western_christianity", "b": "eastern_christianity", "military_tension": 25, "theological_trust": 40},
    {"a": "western_christianity", "b": "zoroastrianism", "military_tension": 30, "theological_trust": 15},
    {"a": "western_christianity", "b": "coptic_christianity", "military_tension": 20, "theological_trust": 30},
    {"a": "western_christianity", "b": "arabian_paganism", "military_tension": 25, "theological_trust": 10},
    {"a": "eastern_christianity", "b": "zoroastrianism", "military_tension": 45, "theological_trust": 20},
    {"a": "eastern_christianity", "b": "coptic_christianity", "military_tension": 30, "theological_trust": 20},
    {"a": "eastern_christianity", "b": "arabian_paganism", "military_tension": 20, "theological_trust": 10},
    {"a": "zoroastrianism", "b": "coptic_christianity", "military_tension": 15, "theological_trust": 15},
    {"a": "zoroastrianism", "b": "arabian_paganism", "military_tension": 35, "theological_trust": 10},
    {"a": "coptic_christianity", "b": "arabian_paganism", "military_tension": 15, "theological_trust": 15},
    {"a": "slavic_paganism", "b": "eastern_christianity", "military_tension": 40, "theological_trust": 15}
  ]
}
```

Nowy plik `scripts/engine/RelationLoader.gd`:

```gdscript
class_name RelationLoader
extends RefCounted

const FIELDS: Array[String] = ["military_tension", "theological_trust", "economic_cooperation"]

# Relacje startowe (spec 05 §4): każda para religii w grze dostaje wartości domyślne, a pary z pliku swoje.
static func apply_from_file(state: Node, path: String) -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		push_error("RelationLoader: cannot read " + path)
		return
	var religions: Array[Religion] = state.all_religions()
	for i in religions.size():
		for j in range(i + 1, religions.size()):
			_apply(state, religions[i].id, religions[j].id, data["default"])
	for pair: Dictionary in data["pairs"]:
		if state.get_religion(pair["a"]) != null and state.get_religion(pair["b"]) != null:
			_apply(state, pair["a"], pair["b"], pair)

static func _apply(state: Node, a: String, b: String, values: Dictionary) -> void:
	var rel := DiplomacyManager.new().get_or_create_relation(state, a, b)
	for field: String in FIELDS:
		if values.has(field):
			rel.set(field, float(values[field]))
```

`scripts/ui/StartMenu.gd`:

```diff
 func _on_start_pressed() -> void:
 	if _selected_id == "":
 		return
-	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
-	GameState.initialize(_selected_id, _load_playable(), graph)
+	_start_game(_selected_id)
 	get_tree().change_scene_to_file("res://scenes/ui/MainShell.tscn")
 
+func _start_game(religion_id: String) -> void:
+	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
+	GameState.initialize(religion_id, _load_playable(), graph)
+	RelationLoader.apply_from_file(GameState, "res://data/relations_historical.json")
+
```

- [ ] **Step 4:** `godot --headless --path . --import`, potem `TEST` — PASS, 78 / 1102 (wyliczone).
- [ ] **Step 5:** `git add data/relations_historical.json scripts/engine/RelationLoader.gd scripts/engine/RelationLoader.gd.uid scripts/ui/StartMenu.gd tests/engine/test_relation_loader.gd tests/engine/test_relation_loader.gd.uid tests/ui/test_start_menu.gd`, commit `feat: relacje startowe ze spec 05 (spec 23)`.

### Task 2: 20 tur bez wojen NPC, chyba że gracz zaatakował

**Files:**
- Modify: `scripts/engine/TurnManager.gd`, `scripts/engine/AIManager.gd`, `scripts/engine/WarManager.gd`, `scripts/engine/GameState.gd`
- Test: `tests/engine/test_turn_manager.gd`, `tests/engine/test_game_state.gd`, `tests/engine/test_peace_offers.gd` (sygnatura w atrapie AI)

Bramka jest w `TurnManager`, nie w `AIManager.should_declare_war`, bo dotyczy momentu gry, a nie oceny pary religii. Testy jednostkowe AI w turze 1 zostają bez zmian.

Agresję gracza pamięta `GameState.provoked_by_player`. Wpis dodaje tylko udane działanie gracza (tu wypowiedzenie wojny, w Tasku 4 wysłanie kaznodziejów), a usuwa go tylko `reset()`. Zaatakowany NPC wybiera w czasie ochrony cel wyłącznie spośród jednej religii: gracza. Filtr musi być w samym wyborze, bo cel o największym napięciu mógłby być kimś innym i odwet by przepadł.

- [ ] **Step 1: testy.** W `tests/engine/test_turn_manager.gd`, `test_npc_declares_war_when_tension_high`:

```diff
 	var tm := TurnManager.new()
 	var gs := _make_state()  # player = islam
+	gs.current_turn = TurnManager.NPC_GRACE_TURNS + 1
 	# Setup eligible target for Western (axes 65/80/35/55).
```

Dopisz:

```gdscript
# === Spec 23 etap 5a ===

class WarlikeAI extends AIManager:
	func choose_war_target(_state: Node, attacker: Religion, _only_id: String = "") -> Dictionary:
		return {"defender_id": "eastern_christianity", "cb": "border_dispute"} \
				if attacker.id == "slavic_paganism" else {}

func test_npcs_declare_no_wars_for_the_first_20_turns() -> void:
	var gs := _make_state()
	gs.get_religion("slavic_paganism").prestige = 100
	var tm := TurnManager.new()
	tm.set_ai_override(WarlikeAI.new())
	gs.current_turn = 20
	tm._npc_declare_wars(gs)
	assert_eq(gs.active_wars.size(), 0)
	gs.current_turn = 21
	tm._npc_declare_wars(gs)
	assert_eq(gs.active_wars.size(), 1)

# Gracz: islam. Zoroastryzm graniczy z nim i ze wschodem, religie arabskie graniczą z islamem.
func test_player_aggression_lets_only_the_attacked_religion_strike_back_early() -> void:
	var gs := _make_state()
	for religion: Religion in gs.all_religions():
		religion.prestige = 100
	var wm := WarManager.new()
	var war := wm.declare_war("islam", "zoroastrianism", WarManager.BORDER_DISPUTE_CB, gs)
	assert_true(wm.conclude_peace(war, {}, gs), "zgoda na odwet przeżywa koniec wojny")
	var dm := DiplomacyManager.new()
	dm.get_or_create_relation(gs, "zoroastrianism", "islam").military_tension = 80.0
	dm.get_or_create_relation(gs, "zoroastrianism", "eastern_christianity").military_tension = 100.0
	dm.get_or_create_relation(gs, "arabian_paganism", "islam").military_tension = 100.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var tm := TurnManager.new()
	tm.set_ai_override(AIManager.new(rng))
	for i in 100:	# szansa 20% na próbę
		tm._npc_declare_wars(gs)
	assert_eq(gs.current_turn, 1)
	assert_eq(gs.active_wars.size(), 1)
	assert_eq(gs.active_wars[0].attacker_id, "zoroastrianism")
	assert_eq(gs.active_wars[0].defender_id, "islam")

func test_only_successful_aggression_of_the_player_counts() -> void:
	var gs := _make_state()
	var wm := WarManager.new()
	gs.get_player_religion().prestige = 0
	assert_null(wm.declare_war("islam", "zoroastrianism", WarManager.BORDER_DISPUTE_CB, gs))
	gs.get_religion("zoroastrianism").prestige = 100
	assert_not_null(wm.declare_war("zoroastrianism", "islam", WarManager.BORDER_DISPUTE_CB, gs))
	assert_true(gs.provoked_by_player.is_empty())
```

W `tests/engine/test_game_state.gd` dopisz:

```gdscript
func test_reset_clears_provoked_by_player():
	var gs := _fresh_state()
	gs.provoked_by_player["islam"] = true
	gs.reset()
	assert_eq(gs.provoked_by_player.size(), 0)
```

`tests/engine/test_peace_offers.gd` — nadpisana metoda musi mieć nową sygnaturę, inaczej plik się nie parsuje:

```diff
-	func choose_war_target(_state: Node, _attacker: Religion) -> Dictionary:
+	func choose_war_target(_state: Node, _attacker: Religion, _only_id: String = "") -> Dictionary:
```

- [ ] **Step 2:** `TEST` — FAIL: brak `NPC_GRACE_TURNS` i `provoked_by_player`; `test_turn_manager.gd` i `test_peace_offers.gd` mogą się nie parsować, więc liczba skryptów spadnie poniżej 78.
- [ ] **Step 3: kod.** `scripts/engine/GameState.gd`:

```diff
 var missionary_missions: Array[MissionaryMission] = []
+var provoked_by_player: Dictionary = {}	# religia → true: gracz ją zaatakował, więc nie wiąże jej wobec niego NPC_GRACE_TURNS
```

```diff
 	missionary_missions.clear()
+	provoked_by_player.clear()
 	game_outcome = null
```

`scripts/engine/WarManager.gd`, `declare_war`:

```diff
 	state.active_wars.append(war)
+	if attacker_id == state.player_religion_id:
+		state.provoked_by_player[defender_id] = true
 	# Plan 07: Rewanż jest jednorazowy — wyzeruj grievance po deklaracji.
```

`scripts/engine/AIManager.gd`:

```diff
-func choose_war_target(state: Node, attacker: Religion) -> Dictionary:
+# only_id != "" zawęża wybór do jednej religii.
+func choose_war_target(state: Node, attacker: Religion, only_id: String = "") -> Dictionary:
```

```diff
 	for defender: Religion in state.all_religions():
+		if only_id != "" and defender.id != only_id:
+			continue
 		if not should_declare_war(attacker, defender, state):
```

`scripts/engine/TurnManager.gd`:

```diff
 const BELIEVER_EXODUS_PER_TURN := 5
+const NPC_GRACE_TURNS := 20	# do tej tury włącznie NPC nie zaczynają wojen ani misji (spec 23)
```

```diff
 		if religion.defeated_at_turn != -1:
 			continue
-		var target := ai.choose_war_target(state, religion)
+		if _is_held_back(state, religion):
+			continue
+		var target := ai.choose_war_target(state, religion, _only_target(state))
 		if target.is_empty():
```

Po `_npc_declare_wars`:

```gdscript
# Przez NPC_GRACE_TURNS tur NPC niczego nie zaczyna, chyba że gracz zaatakował go pierwszy…
func _is_held_back(state: Node, religion: Religion) -> bool:
	return state.current_turn <= NPC_GRACE_TURNS and not state.provoked_by_player.has(religion.id)

# …a wtedy wolno mu działać tylko przeciw graczowi. "" = przeciw każdemu.
func _only_target(state: Node) -> String:
	return state.player_religion_id if state.current_turn <= NPC_GRACE_TURNS else ""
```

- [ ] **Step 4:** `TEST` — PASS, 78 / 1106 (wyliczone).
- [ ] **Step 5:** `git add scripts/engine/TurnManager.gd scripts/engine/AIManager.gd scripts/engine/WarManager.gd scripts/engine/GameState.gd tests/engine/test_turn_manager.gd tests/engine/test_game_state.gd tests/engine/test_peace_offers.gd`, commit `feat: przez 20 tur NPC nie wypowiadają wojen, chyba że gracz zaatakował (spec 23)`.

### Task 3: limit presji biernej i zmiana właściciela

**Files:**
- Modify: `scripts/engine/Province.gd`, `scripts/engine/TurnManager.gd`, `scripts/engine/WarManager.gd`, `scripts/engine/SchismManager.gd`
- Test: `tests/engine/test_province.gd`, `tests/engine/test_turn_manager.gd`

- [ ] **Step 1: testy.** W `tests/engine/test_province.gd` dopisz:

```gdscript
func test_change_owner_caps_old_pressure_and_clears_conversion_state() -> void:
	var p := Province.new()
	p.owner = "islam"
	p.pressure = {"islam": 85.0, "zoroastrianism": 95.0}
	p.conversion_turns = {"zoroastrianism": 3}
	p.ignored_threats = {"zoroastrianism": true}
	p.last_reaction_turn = 7
	p.change_owner("zoroastrianism")
	assert_eq(p.owner, "zoroastrianism")
	assert_eq(p.pressure, {"islam": 50.0, "zoroastrianism": 95.0})
	assert_true(p.conversion_turns.is_empty())
	assert_true(p.ignored_threats.is_empty())
	assert_eq(p.last_reaction_turn, 0, "nowy właściciel może reagować od razu")
```

W `tests/engine/test_turn_manager.gd` dopisz:

```gdscript
func test_passive_pressure_stops_at_50() -> void:
	var gs := _make_state()
	var tracja: Province = gs.province_graph.get_province("tracja")	# jedyny obcy sąsiad: panonia, +2
	tracja.pressure["slavic_paganism"] = 49.0
	TurnManager.new()._apply_passive_pressure(gs.province_graph)
	assert_eq(tracja.get_pressure("slavic_paganism"), 50.0)
	tracja.pressure["slavic_paganism"] = 70.0
	TurnManager.new()._apply_passive_pressure(gs.province_graph)
	assert_eq(tracja.get_pressure("slavic_paganism"), 70.0, "bierna presja ani nie dokłada, ani nie obcina")

func test_annexation_and_schism_cap_the_old_owner_pressure() -> void:
	var gs := _make_state()
	var war := WarScript.new()
	war.attacker_id = "slavic_paganism"
	war.defender_id = "eastern_christianity"
	war.contested_provinces = ["tracja"]
	gs.active_wars.append(war)
	var wm := WarManager.new()
	assert_true(wm.conclude_peace(war, wm.annexation_terms(war, gs), gs))
	assert_eq(gs.province_graph.get_province("tracja").get_pressure("eastern_christianity"), 50.0)
	var parent: Religion = gs.get_religion("zoroastrianism")
	parent.factions[0].influence = 0.5
	var child := SchismManager.new().trigger_schism(parent.factions[0], parent, gs)
	var persja: Province = gs.province_graph.get_province("persja")
	assert_eq(persja.owner, child.id)
	assert_eq(persja.get_pressure("zoroastrianism"), 50.0)
```

- [ ] **Step 2:** `TEST` — FAIL: brak `conversion_turns` i `change_owner`; presja 51; presja byłego właściciela 60.
- [ ] **Step 3: kod.** `scripts/engine/Province.gd`:

```diff
 extends Resource
 
+const PASSIVE_PRESSURE_CAP := 50.0	# wyżej podnoszą presję tylko kaznodzieje (spec 23)
+
 @export var id: String = ""
```

```diff
 @export var position: Vector2 = Vector2.ZERO
+@export var conversion_turns: Dictionary = {}	# religia → kolejne tury z presją powyżej progu nawrócenia
+@export var ignored_threats: Dictionary = {}	# religia → true: gracz zamknął ostrzeżenie
+@export var last_reaction_turn: int = 0		# jedna reakcja obronna na turę
```

Na końcu pliku:

```gdscript
# Jedyna droga zmiany właściciela w trakcie gry. Presja byłego właściciela spada do limitu biernej,
# żeby prowincja nie wróciła do niego sama.
func change_owner(new_owner: String) -> void:
	pressure[owner] = minf(get_pressure(owner), PASSIVE_PRESSURE_CAP)
	owner = new_owner
	conversion_turns.clear()
	ignored_threats.clear()
	last_reaction_turn = 0
```

`scripts/engine/TurnManager.gd`:

```diff
-			var delta := _pressure_delta(province.terrain)
-			province.add_pressure(neighbor.owner, delta)
+			var room := Province.PASSIVE_PRESSURE_CAP - province.get_pressure(neighbor.owner)
+			if room > 0.0:
+				province.add_pressure(neighbor.owner, minf(room, _pressure_delta(province.terrain)))
```

`scripts/engine/WarManager.gd`, `_apply_annexation`:

```diff
-		province.owner = war.attacker_id
+		province.change_owner(war.attacker_id)
```

`scripts/engine/SchismManager.gd`, `_transfer_provinces`:

```diff
-		owned[i].owner = child.id
+		owned[i].change_owner(child.id)
```

- [ ] **Step 4:** `TEST` — PASS, 78 / 1109 (wyliczone).
- [ ] **Step 5:** `git add scripts/engine/Province.gd scripts/engine/TurnManager.gd scripts/engine/WarManager.gd scripts/engine/SchismManager.gd tests/engine/test_province.gd tests/engine/test_turn_manager.gd`, commit `feat: presja bierna do 50, wspólna zmiana właściciela prowincji (spec 23)`.

### Task 4: misje kaznodziejów

**Files:**
- Create: `scripts/engine/PreacherMission.gd`, `scripts/engine/PreacherManager.gd`
- Modify: `scripts/engine/GameState.gd`, `scripts/engine/TurnManager.gd`
- Test: `tests/engine/test_preachers.gd` (nowy), `tests/engine/test_game_state.gd`

- [ ] **Step 1: testy.** Nowy plik `tests/engine/test_preachers.gd`:

```gdscript
extends GutTest

# Spec 23 etap 5a: kaznodzieje, nawrócenie i obrona.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const EAST := "eastern_christianity"
const WEST := "western_christianity"

var pm: PreacherManager

func before_each() -> void:
	pm = PreacherManager.new()

func _state(player_id: String) -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	return gs

func _province(gs: Node, id: String) -> Province:
	return gs.province_graph.get_province(id)

func _tension(gs: Node, a: String, b: String) -> float:
	return DiplomacyManager.new().get_or_create_relation(gs, a, b).military_tension

func _advance(gs: Node) -> void:
	pm.process(gs)

# === Wysyłanie ===

func test_dispatch_costs_prestige_and_raises_tension() -> void:
	var gs := _state(WEST)
	var player: Religion = gs.get_player_religion()
	player.prestige = 50
	assert_true(pm.dispatch(gs, WEST, "karthago"))
	assert_eq(player.prestige, 30)
	assert_eq(_tension(gs, WEST, EAST), 10.0)
	var mission := pm.mission_of(gs, WEST, "karthago")
	assert_eq(mission.turns_remaining, 6)
	assert_eq(gs.provoked_by_player, {EAST: true}, "właściciel może odpowiedzieć przed turą 21")
	assert_false(pm.dispatch(gs, WEST, "karthago"), "druga misja w tej samej prowincji")
	assert_eq(player.prestige, 30, "odmowa nic nie kosztuje")

func test_gate_names_every_reason() -> void:
	var gs := _state(WEST)
	var player: Religion = gs.get_player_religion()
	assert_eq(pm.block_reason(gs, WEST, "karthago"), "", "zaufanie 0 nie przeszkadza")
	assert_eq(pm.block_reason(gs, WEST, "atlantis"), "invalid")
	assert_eq(pm.block_reason(gs, WEST, "rzym"), "own")
	assert_eq(pm.block_reason(gs, WEST, "tracja"), "not_adjacent")
	player.prestige = 19
	assert_eq(pm.block_reason(gs, WEST, "karthago"), "prestige")
	var rel := DiplomacyManager.new().get_or_create_relation(gs, WEST, EAST)
	rel.alliance_active = true
	assert_eq(pm.block_reason(gs, WEST, "karthago"), "alliance")
	rel.alliance_active = false
	var war := War.new()
	war.attacker_id = EAST
	war.defender_id = WEST
	gs.active_wars.append(war)
	assert_eq(pm.block_reason(gs, WEST, "karthago"), "at_war")
	player.defeated_at_turn = 3
	assert_eq(pm.block_reason(gs, WEST, "karthago"), "game_over")
	# Islam ma jedną prowincję.
	assert_eq(pm.block_reason(gs, EAST, "mezopotamia"), "last_province")

func test_player_has_two_missions_and_an_npc_one() -> void:
	var gs := _state(EAST)
	gs.get_player_religion().prestige = 200
	assert_true(pm.dispatch(gs, EAST, "egipt"))
	assert_true(pm.dispatch(gs, EAST, "aleksandria"))
	assert_eq(pm.block_reason(gs, EAST, "mekka"), "limit")
	gs.get_religion("coptic_christianity").prestige = 200
	assert_true(pm.dispatch(gs, "coptic_christianity", "libia"))
	assert_eq(pm.block_reason(gs, "coptic_christianity", "jemen"), "limit")

# === Presja ===

func test_mission_adds_8_for_6_turns_also_above_the_passive_cap() -> void:
	var gs := _state(WEST)
	assert_true(pm.dispatch(gs, WEST, "karthago"))
	var karthago := _province(gs, "karthago")
	for turn in range(1, 7):
		_advance(gs)
		assert_eq(karthago.get_pressure(WEST), 20.0 + 8.0 * turn)
	assert_eq(gs.preacher_missions.size(), 0)
	_advance(gs)
	assert_eq(karthago.get_pressure(WEST), 66.0, "bez misji spada o 2")

func test_pressure_without_a_mission_falls_to_50_and_stays() -> void:
	var gs := _state(WEST)
	var karthago := _province(gs, "karthago")
	karthago.pressure[WEST] = 53.0
	for expected: float in [51.0, 50.0, 50.0]:
		_advance(gs)
		assert_eq(karthago.get_pressure(WEST), expected)
	assert_eq(karthago.get_pressure(EAST), 55.0, "presja właściciela nie spada")

func test_mission_ends_when_the_sender_owns_the_province_or_is_defeated() -> void:
	var gs := _state(WEST)
	assert_true(pm.dispatch(gs, WEST, "karthago"))
	_province(gs, "karthago").change_owner(WEST)
	_advance(gs)
	assert_eq(gs.preacher_missions.size(), 0)
	var other := _state(WEST)
	assert_true(pm.dispatch(other, WEST, "karthago"))
	other.get_player_religion().defeated_at_turn = 1
	_advance(other)
	assert_eq(other.preacher_missions.size(), 0)
	assert_eq(_province(other, "karthago").get_pressure(WEST), 20.0)
```

W `tests/engine/test_game_state.gd` dopisz:

```gdscript
func test_reset_clears_preacher_missions():
	var gs := _fresh_state()
	gs.preacher_missions.append(PreacherMission.new())
	gs.reset()
	assert_eq(gs.preacher_missions.size(), 0)
```

- [ ] **Step 2:** `TEST` — FAIL: oba pliki się nie parsują (brak klas), liczba skryptów spada do 77.
- [ ] **Step 3: kod.** Nowy plik `scripts/engine/PreacherMission.gd`:

```gdscript
class_name PreacherMission
extends Resource

# Kaznodzieje w jednej prowincji; nie mylić z MissionaryMission (wymiana idei między religiami).
@export var source_id: String = ""
@export var province_id: String = ""
@export var turns_remaining: int = 0
```

Nowy plik `scripts/engine/PreacherManager.gd`:

```gdscript
class_name PreacherManager
extends RefCounted

# Kaznodzieje, nawrócenie prowincji i obrona przed nim (spec 23, etap 5a).
# Te same reguły dla gracza i NPC.
const PRESTIGE_COST := 20
const MISSION_TURNS := 6
const PRESSURE_PER_TURN := 8.0
const SEND_TENSION := 10.0
const MAX_PLAYER_MISSIONS := 2
const MAX_NPC_MISSIONS := 1
const PRESSURE_DECAY := 2.0

# === Misje ===

func mission_of(state: Node, source_id: String, province_id: String) -> PreacherMission:
	for mission: PreacherMission in state.preacher_missions:
		if mission.source_id == source_id and mission.province_id == province_id:
			return mission
	return null

# "" = można wysłać; inaczej "invalid" | "game_over" | "own" | "not_adjacent" | "at_war" | "alliance"
# | "last_province" | "in_transit" | "limit" | "prestige". Wspólna bramka gracza, AI i UI.
func block_reason(state: Node, source_id: String, province_id: String) -> String:
	var source: Religion = state.get_religion(source_id)
	var province: Province = state.province_graph.get_province(province_id)
	if source == null or province == null or state.get_religion(province.owner) == null:
		return "invalid"
	if state.is_game_over() or source.defeated_at_turn != -1:
		return "game_over"
	if province.owner == source_id:
		return "own"
	var wm := WarManager.new()
	if not wm.borders_province(source_id, province_id, state):
		return "not_adjacent"
	if wm.find_war(source_id, province.owner, state) != null:
		return "at_war"
	if DiplomacyManager.new().get_or_create_relation(state, source_id, province.owner).alliance_active:
		return "alliance"
	if is_last_province(state, province):
		return "last_province"
	if mission_of(state, source_id, province_id) != null:
		return "in_transit"
	var in_transit: int = state.preacher_missions.filter(
		func(mission: PreacherMission) -> bool: return mission.source_id == source_id).size()
	if in_transit >= mission_limit(state, source_id):
		return "limit"
	if source.prestige < PRESTIGE_COST:
		return "prestige"
	return ""

func mission_limit(state: Node, source_id: String) -> int:
	return MAX_PLAYER_MISSIONS if source_id == state.player_religion_id else MAX_NPC_MISSIONS

func dispatch(state: Node, source_id: String, province_id: String) -> bool:
	if block_reason(state, source_id, province_id) != "":
		return false
	var province: Province = state.province_graph.get_province(province_id)
	state.get_religion(source_id).add_prestige(-PRESTIGE_COST)
	var mission := PreacherMission.new()
	mission.source_id = source_id
	mission.province_id = province_id
	mission.turns_remaining = MISSION_TURNS
	state.preacher_missions.append(mission)
	_raise_tension(state, source_id, province.owner, SEND_TENSION)
	if source_id == state.player_religion_id:
		state.provoked_by_player[province.owner] = true
	return true

# === Rozliczenie tury ===

# Po schizmach: zmiana właściciela wcześniej psułaby prognozę SchismManager.will_split_next_turn.
func process(state: Node) -> void:
	var active := _advance_missions(state)
	for province: Province in state.province_graph.all_provinces():
		_decay_pressure(province, active)

# Zwraca klucze par prowincja–religia, którym misja dodała w tej turze presję.
func _advance_missions(state: Node) -> Dictionary:
	var active := {}
	for mission: PreacherMission in state.preacher_missions.duplicate():
		var province: Province = state.province_graph.get_province(mission.province_id)
		if province.owner == mission.source_id or not _is_in_play(state, mission.source_id):
			state.preacher_missions.erase(mission)
			continue
		province.add_pressure(mission.source_id, PRESSURE_PER_TURN)
		active[_key(province.id, mission.source_id)] = true
		mission.turns_remaining -= 1
		if mission.turns_remaining <= 0:
			state.preacher_missions.erase(mission)
	return active

func _decay_pressure(province: Province, active: Dictionary) -> void:
	for id: String in province.pressure:
		var value := province.get_pressure(id)
		if id != province.owner and value > Province.PASSIVE_PRESSURE_CAP and not active.has(_key(province.id, id)):
			province.pressure[id] = maxf(Province.PASSIVE_PRESSURE_CAP, value - PRESSURE_DECAY)

func _key(province_id: String, religion_id: String) -> String:
	return province_id + "|" + religion_id

# Dane mapy mają też presję religii, których nie ma w grze.
func _is_in_play(state: Node, religion_id: String) -> bool:
	var religion: Religion = state.get_religion(religion_id)
	return religion != null and religion.defeated_at_turn == -1

func is_last_province(state: Node, province: Province) -> bool:
	return state.province_graph.provinces_with_owner(province.owner).size() < 2

func _raise_tension(state: Node, a: String, b: String, amount: float) -> void:
	var rel := DiplomacyManager.new().get_or_create_relation(state, a, b)
	rel.military_tension = clampf(rel.military_tension + amount, 0.0, 100.0)
```

`scripts/engine/GameState.gd`:

```diff
 var missionary_missions: Array[MissionaryMission] = []
+var preacher_missions: Array[PreacherMission] = []
```

```diff
 	missionary_missions.clear()
+	preacher_missions.clear()
 	provoked_by_player.clear()
```

`scripts/engine/TurnManager.gd`, `process_turn`:

```diff
 	_process_schisms(state)
+	PreacherManager.new().process(state)
 	_npc_dispatch_scholars(state)
```

- [ ] **Step 4:** `godot --headless --path . --import`, potem `TEST` — PASS, 79 / 1116 (wyliczone).
- [ ] **Step 5:** `git add scripts/engine/PreacherMission.gd scripts/engine/PreacherMission.gd.uid scripts/engine/PreacherManager.gd scripts/engine/PreacherManager.gd.uid scripts/engine/GameState.gd scripts/engine/TurnManager.gd tests/engine/test_preachers.gd tests/engine/test_preachers.gd.uid tests/engine/test_game_state.gd`, commit `feat: misje kaznodziejów i spadek presji powyżej 50 (spec 23)`.

## Chunk 2: nawrócenie, obrona, NPC i zdarzenia

### Task 5: nawrócenie

**Files:**
- Modify: `scripts/engine/PreacherManager.gd`
- Test: `tests/engine/test_preachers.gd`

- [ ] **Step 1: testy.** W `tests/engine/test_preachers.gd` dopisz:

```gdscript
# === Nawrócenie ===

# O jedną turę od nawrócenia. Bez misji presja spada do 98, czyli nadal powyżej progu.
func _ripen(gs: Node, province_id: String, source_id: String) -> void:
	_province(gs, province_id).pressure[source_id] = 100.0
	_province(gs, province_id).conversion_turns[source_id] = PreacherManager.CONVERSION_TURNS - 1

func test_three_consecutive_turns_above_85_convert_the_province() -> void:
	var gs := _state(WEST)
	assert_true(pm.dispatch(gs, WEST, "karthago"))
	var karthago := _province(gs, "karthago")
	karthago.pressure[WEST] = 77.0
	_advance(gs)
	assert_eq(karthago.get_pressure(WEST), 85.0)
	assert_true(karthago.conversion_turns.is_empty(), "równo 85 się nie liczy")
	_advance(gs)
	assert_eq(karthago.conversion_turns[WEST], 1)
	karthago.pressure[WEST] = 70.0
	_advance(gs)
	assert_true(karthago.conversion_turns.is_empty(), "przerwa zeruje licznik")
	karthago.pressure[WEST] = 80.0
	for turns_left: int in [2, 1]:
		_advance(gs)
		assert_eq(karthago.owner, EAST)
		assert_eq(pm.turns_to_conversion(karthago, WEST), turns_left)
	assert_eq(gs.preacher_missions.size(), 1)
	_advance(gs)
	assert_eq(karthago.owner, WEST)
	assert_eq(gs.preacher_missions.size(), 0)

func test_last_province_is_never_converted() -> void:
	var gs := _state(EAST)
	_ripen(gs, "mezopotamia", EAST)
	_advance(gs)
	assert_eq(_province(gs, "mezopotamia").owner, "islam")

func test_defeated_and_absent_religions_do_not_convert() -> void:
	var gs := _state("islam")
	_ripen(gs, "karthago", WEST)
	gs.get_religion(WEST).defeated_at_turn = 1
	_ripen(gs, "jerozolima", "judaism")
	_advance(gs)
	assert_eq(_province(gs, "karthago").owner, EAST)
	assert_eq(_province(gs, "jerozolima").owner, EAST)

func test_converted_province_counts_as_a_conquest() -> void:
	for row: Array in [["slavic_paganism", "tracja"], ["coptic_christianity", "libia"]]:
		var gs := _state(row[0])
		_ripen(gs, row[1], row[0])
		_advance(gs)
		VictoryManager.new().update_counters(gs)
		assert_true(gs.get_player_religion().homeland_secured, row[0])

func test_converted_province_leaves_the_occupation() -> void:
	var gs := _state("islam")
	var war := War.new()
	war.attacker_id = "slavic_paganism"
	war.defender_id = EAST
	war.contested_provinces = ["karthago"]
	gs.active_wars.append(war)
	_ripen(gs, "karthago", WEST)
	_advance(gs)
	assert_true(WarManager.new().occupied_provinces(war, gs).is_empty())

class NoScholarAI extends AIManager:
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false

# Zoroastryzm ma dwie prowincje; nawrócenie przed schizmami zostawiłoby jedną i odwołało rozłam.
func test_schism_forecast_holds_in_a_turn_with_a_conversion_due() -> void:
	var gs := _state("zoroastrianism")
	var player: Religion = gs.get_player_religion()
	player.factions[0].influence = 0.5
	player.factions[0].tension = 95.0
	player.factions[0].turns_in_phase3 = 1
	_ripen(gs, "persja", "islam")
	assert_true(SchismManager.new().will_split_next_turn(gs, player, player.factions[0]))
	var tm := TurnManager.new()
	tm.set_ai_override(NoScholarAI.new())
	tm.process_turn(gs)
	assert_true(gs.all_religions().any(
		func(r: Religion) -> bool: return r.parent_religion_id == "zoroastrianism"))
```

- [ ] **Step 2:** `TEST` — FAIL: brak `CONVERSION_TURNS` i `turns_to_conversion`, plik się nie parsuje.
- [ ] **Step 3: kod.** `scripts/engine/PreacherManager.gd`:

```diff
 const PRESSURE_DECAY := 2.0
+const CONVERSION_PRESSURE := 85.0
+const CONVERSION_TURNS := 3
```

```diff
 	for province: Province in state.province_graph.all_provinces():
 		_decay_pressure(province, active)
+		_advance_conversion(state, province)
```

Po `_decay_pressure`:

```gdscript
# Bez losowania: gracz widzi, ile tur zostało. Nawraca tylko najsilniejsza religia.
func _advance_conversion(state: Node, province: Province) -> void:
	for id: String in province.pressure:
		if id != province.owner and province.get_pressure(id) > CONVERSION_PRESSURE and _is_in_play(state, id):
			province.conversion_turns[id] = province.conversion_turns.get(id, 0) + 1
		else:
			province.conversion_turns.erase(id)
	var threat := top_threat(state, province)
	if threat == "" or province.conversion_turns.get(threat, 0) < CONVERSION_TURNS or is_last_province(state, province):
		return
	state.preacher_missions.erase(mission_of(state, threat, province.id))
	province.change_owner(threat)

# Ile razy trzeba zakończyć turę, zanim prowincja zmieni właściciela, jeśli presja się utrzyma.
func turns_to_conversion(province: Province, religion_id: String) -> int:
	return maxi(1, CONVERSION_TURNS - province.conversion_turns.get(religion_id, 0))

# Najsilniejsza obca religia z presją powyżej 50 ("" = żadna); przy remisie mniejsze ID.
func top_threat(state: Node, province: Province) -> String:
	var best := ""
	for id: String in province.pressure:
		var value := province.get_pressure(id)
		if id == province.owner or value <= Province.PASSIVE_PRESSURE_CAP or not _is_in_play(state, id):
			continue
		var best_value := province.get_pressure(best)
		if best == "" or value > best_value or (value == best_value and id < best):
			best = id
	return best
```

`erase(null)` na liście misji nic nie robi, więc brak misji nie wymaga osobnej gałęzi.

- [ ] **Step 4:** `TEST` — PASS, 79 / 1122 (wyliczone).
- [ ] **Step 5:** `git add scripts/engine/PreacherManager.gd tests/engine/test_preachers.gd`, commit `feat: nawrócenie prowincji po 3 turach presji powyżej 85 (spec 23)`.

### Task 6: obrona

**Files:**
- Modify: `scripts/engine/PreacherManager.gd`
- Test: `tests/engine/test_preachers.gd`

- [ ] **Step 1: testy.** W `tests/engine/test_preachers.gd` dopisz:

```gdscript
# === Obrona ===

# Gracz: chrześcijaństwo wschodnie, zachód wywiera presję na Kartaginę i ma tam misję.
func _under_pressure(pressure: float) -> Node:
	var gs := _state(EAST)
	assert_true(pm.dispatch(gs, WEST, "karthago"))
	_province(gs, "karthago").pressure[WEST] = pressure
	gs.get_player_religion().prestige = 100
	return gs

func test_suppress_lowers_pressure_and_ends_the_mission() -> void:
	var gs := _under_pressure(80.0)
	assert_true(pm.react(gs, "karthago", "suppress"))
	assert_eq(gs.get_player_religion().prestige, 85)
	assert_eq(_province(gs, "karthago").get_pressure(WEST), 55.0)
	assert_eq(gs.preacher_missions.size(), 0)
	assert_eq(_tension(gs, EAST, WEST), 20.0, "10 za wysłanie i 10 za stłumienie")

func test_dialog_lowers_pressure_and_shifts_axis_c() -> void:
	var gs := _under_pressure(80.0)
	var player: Religion = gs.get_player_religion()
	var before := player.get_axis("C")
	assert_true(pm.react(gs, "karthago", "dialog"))
	assert_eq(player.prestige, 95)
	assert_eq(_province(gs, "karthago").get_pressure(WEST), 70.0)
	assert_eq(player.get_axis("C"), before + 2.0)
	assert_eq(gs.preacher_missions.size(), 1, "dialog nie przerywa misji")
	assert_eq(_tension(gs, EAST, WEST), 10.0)

func test_reaction_limits() -> void:
	var gs := _under_pressure(90.0)
	var player: Religion = gs.get_player_religion()
	player.prestige = 14
	assert_eq(pm.react_block_reason(gs, "karthago", "suppress"), "prestige")
	assert_true(pm.react(gs, "karthago", "dialog"))
	assert_eq(pm.react_block_reason(gs, "karthago", "dialog"), "used")
	assert_false(pm.react(gs, "karthago", "dialog"))
	gs.current_turn += 1
	assert_eq(pm.react_block_reason(gs, "karthago", "dialog"), "")
	_province(gs, "karthago").pressure[WEST] = 50.0
	assert_eq(pm.react_block_reason(gs, "karthago", "dialog"), "no_threat")
	_province(gs, "karthago").pressure[WEST] = 60.0
	player.defeated_at_turn = 1
	assert_eq(pm.react_block_reason(gs, "karthago", "dialog"), "game_over")

func test_ignore_closes_the_warning_until_85() -> void:
	var gs := _under_pressure(60.0)
	var karthago := _province(gs, "karthago")
	assert_eq(pm.warnings(gs, gs.get_player_religion()), [karthago] as Array[Province])
	assert_true(pm.react(gs, "karthago", "ignore"))
	assert_eq(gs.get_player_religion().prestige, 100)
	assert_true(pm.warnings(gs, gs.get_player_religion()).is_empty())
	assert_eq(pm.react_block_reason(gs, "karthago", "ignore"), "cannot_ignore")
	assert_eq(pm.react_block_reason(gs, "karthago", "suppress"), "", "ignorowanie nie zużywa reakcji")
	karthago.pressure[WEST] = 85.0
	assert_false(pm.needs_attention(gs, karthago))
	karthago.pressure[WEST] = 86.0
	assert_true(pm.needs_attention(gs, karthago))
	assert_eq(pm.react_block_reason(gs, "karthago", "ignore"), "cannot_ignore")
	# Zagrożenie minęło, więc następne ostrzega od nowa.
	gs.preacher_missions.clear()
	karthago.pressure[WEST] = 51.0
	_advance(gs)
	karthago.pressure[WEST] = 60.0
	assert_true(pm.needs_attention(gs, karthago))

func test_threat_is_the_strongest_religion_in_play() -> void:
	var gs := _state(EAST)
	var lewant := _province(gs, "lewant")
	lewant.pressure["judaism"] = 95.0
	lewant.pressure["islam"] = 60.0
	lewant.pressure["arabian_paganism"] = 70.0
	assert_eq(pm.top_threat(gs, lewant), "arabian_paganism")
	lewant.pressure["islam"] = 70.0
	assert_eq(pm.top_threat(gs, lewant), "arabian_paganism", "remis: mniejsze ID")
	gs.get_religion("arabian_paganism").defeated_at_turn = 1
	assert_eq(pm.top_threat(gs, lewant), "islam")
```

- [ ] **Step 2:** `TEST` — FAIL: brak `react`, `react_block_reason`, `warnings`, `needs_attention`.
- [ ] **Step 3: kod.** `scripts/engine/PreacherManager.gd`:

```diff
 const CONVERSION_TURNS := 3
+const SUPPRESS_PRESSURE := 25.0
+const SUPPRESS_TENSION := 10.0
+const DIALOG_PRESSURE := 10.0
+const DIALOG_AXIS_C := 2.0
+const REACTION_COSTS: Dictionary = {"suppress": 15, "dialog": 5, "ignore": 0}
```

```diff
 func _decay_pressure(province: Province, active: Dictionary) -> void:
 	for id: String in province.pressure:
 		var value := province.get_pressure(id)
 		if id != province.owner and value > Province.PASSIVE_PRESSURE_CAP and not active.has(_key(province.id, id)):
 			province.pressure[id] = maxf(Province.PASSIVE_PRESSURE_CAP, value - PRESSURE_DECAY)
+		if province.get_pressure(id) <= Province.PASSIVE_PRESSURE_CAP:
+			province.ignored_threats.erase(id)	# następne przekroczenie 50 ostrzega od nowa
```

Przed `func _key`:

```gdscript
# === Obrona ===

# "" = można; inaczej "invalid" | "game_over" | "no_threat" | "cannot_ignore" | "used" | "prestige".
func react_block_reason(state: Node, province_id: String, reaction: String) -> String:
	var province: Province = state.province_graph.get_province(province_id)
	if province == null or not REACTION_COSTS.has(reaction):
		return "invalid"
	var owner: Religion = state.get_religion(province.owner)
	if owner == null:
		return "invalid"
	if state.is_game_over() or owner.defeated_at_turn != -1:
		return "game_over"
	var threat := top_threat(state, province)
	if threat == "":
		return "no_threat"
	if reaction == "ignore":
		var closable: bool = needs_attention(state, province) and province.get_pressure(threat) <= CONVERSION_PRESSURE
		return "" if closable else "cannot_ignore"
	if province.last_reaction_turn == state.current_turn:
		return "used"
	if owner.prestige < REACTION_COSTS[reaction]:
		return "prestige"
	return ""

# reaction: "suppress" | "dialog" | "ignore"; dotyczy najsilniejszego zagrożenia.
func react(state: Node, province_id: String, reaction: String) -> bool:
	if react_block_reason(state, province_id, reaction) != "":
		return false
	var province: Province = state.province_graph.get_province(province_id)
	var threat := top_threat(state, province)
	if reaction == "ignore":
		province.ignored_threats[threat] = true
		return true
	var owner: Religion = state.get_religion(province.owner)
	owner.add_prestige(-REACTION_COSTS[reaction])
	province.last_reaction_turn = state.current_turn
	if reaction == "dialog":
		province.add_pressure(threat, -DIALOG_PRESSURE)
		owner.shift_axis("C", DIALOG_AXIS_C)
		return true
	province.add_pressure(threat, -SUPPRESS_PRESSURE)
	_raise_tension(state, owner.id, threat, SUPPRESS_TENSION)
	var mission := mission_of(state, threat, province_id)
	if mission != null:
		state.preacher_missions.erase(mission)
	return true

# Czy ostrzegać właściciela; zignorowane zagrożenie wraca powyżej progu nawrócenia.
func needs_attention(state: Node, province: Province) -> bool:
	var threat := top_threat(state, province)
	return threat != "" and (not province.ignored_threats.has(threat)
			or province.get_pressure(threat) > CONVERSION_PRESSURE)

# Prowincje religii, o których trzeba ostrzec; pokonany gracz tylko obserwuje.
func warnings(state: Node, religion: Religion) -> Array[Province]:
	var result: Array[Province] = []
	if religion == null or religion.defeated_at_turn != -1 or state.is_game_over():
		return result
	for province: Province in state.province_graph.provinces_with_owner(religion.id):
		if needs_attention(state, province):
			result.append(province)
	return result
```

- [ ] **Step 4:** `TEST` — PASS, 79 / 1127 (wyliczone).
- [ ] **Step 5:** `git add scripts/engine/PreacherManager.gd tests/engine/test_preachers.gd`, commit `feat: obrona prowincji przed nawróceniem (spec 23)`.

### Task 7: NPC wysyłają i bronią się

**Files:**
- Modify: `scripts/engine/AIManager.gd`, `scripts/engine/PreacherManager.gd`, `scripts/engine/TurnManager.gd`
- Test: `tests/engine/test_preachers.gd`, `tests/engine/test_full_game.gd`, `tests/engine/test_victory_progress.gd`, `tests/engine/test_coptic_citadel.gd`, `tests/engine/test_doctrine_reachability.gd`

- [ ] **Step 1: testy.** W `tests/engine/test_preachers.gd` `process` dostaje AI. AI bez obrony zostawia testy z Tasków 4–5 bez zmian:

```diff
+# NPC się nie bronią, więc testy widzą samą presję.
+class PassiveOwnersAI extends AIManager:
+	func choose_province_reaction(_religion: Religion, _pressure: float) -> String:
+		return ""
+
 func _advance(gs: Node) -> void:
-	pm.process(gs)
+	pm.process(gs, PassiveOwnersAI.new())
```

W tym samym pliku dopisz:

```gdscript
# === NPC ===

# Reaguje zawsze, więc test widzi samą regułę wyboru, bez losowania.
class AlertAI extends AIManager:
	func should_react() -> bool:
		return true

func test_npc_defends_from_70() -> void:
	# Presja po spadku o 2, prestiż przed → presja i prestiż po.
	for row: Array in [[71.0, 100, 69.0, 100], [72.0, 100, 45.0, 85], [80.0, 15, 53.0, 0], [80.0, 14, 68.0, 9], [80.0, 4, 78.0, 4]]:
		var gs := _state("islam")
		_province(gs, "karthago").pressure[WEST] = row[0]
		gs.get_religion(EAST).prestige = row[1]
		pm.process(gs, AlertAI.new())
		assert_eq(_province(gs, "karthago").get_pressure(WEST), row[2], str(row))
		assert_eq(gs.get_religion(EAST).prestige, row[3], str(row))

func test_npc_reacts_with_a_25_percent_chance() -> void:
	var east: Religion = _state("islam").get_religion(EAST)
	east.prestige = 100
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var reference := RandomNumberGenerator.new()
	reference.seed = 1
	var ai := AIManager.new(rng)
	var reactions := 0
	for i in 100:
		var expected := "suppress" if reference.randf() < 0.25 else ""
		assert_eq(ai.choose_province_reaction(east, 80.0), expected)
		reactions += int(expected != "")
	assert_between(reactions, 1, 99, "próba obejmuje oba wyniki")

class EagerPreacherAI extends AIManager:
	func should_preach(_religion: Religion) -> bool:
		return true

func test_npcs_send_preachers_only_after_the_grace_turns() -> void:
	var gs := _state("islam")
	var tm := TurnManager.new()
	tm.set_ai_override(EagerPreacherAI.new())
	gs.current_turn = TurnManager.NPC_GRACE_TURNS
	tm._npc_dispatch_preachers(gs)
	assert_eq(gs.preacher_missions.size(), 0)
	gs.current_turn += 1
	tm._npc_dispatch_preachers(gs)
	tm._npc_dispatch_preachers(gs)
	var sources: Array = gs.preacher_missions.map(func(m: PreacherMission) -> String: return m.source_id)
	sources.sort()
	assert_eq(sources, ["arabian_paganism", "coptic_christianity", EAST, "slavic_paganism", WEST, "zoroastrianism"],
		"po jednej misji na NPC, bez gracza")

func test_npc_attacked_by_the_player_sends_early_but_only_to_the_player() -> void:
	var gs := _state(WEST)
	assert_true(pm.dispatch(gs, WEST, "karthago"))
	_province(gs, "egipt").pressure[EAST] = 90.0	# najlepszy cel, ale nie u gracza
	var tm := TurnManager.new()
	tm.set_ai_override(EagerPreacherAI.new())
	tm._npc_dispatch_preachers(gs)
	assert_eq(gs.current_turn, 1)
	assert_eq(gs.preacher_missions.size(), 2, "misja gracza i odpowiedź wschodu, nikt inny")
	assert_eq(gs.preacher_missions[1].source_id, EAST)
	assert_eq(_province(gs, gs.preacher_missions[1].province_id).owner, WEST)

func test_npc_aims_where_its_pressure_is_highest() -> void:
	var gs := _state("islam")
	var ai := AIManager.new()
	var east: Religion = gs.get_religion(EAST)
	assert_eq(ai.choose_preach_target(gs, east), "panonia")
	_province(gs, "egipt").pressure[EAST] = 30.0
	assert_eq(ai.choose_preach_target(gs, east), "egipt")
	east.prestige = AIManager.AI_PREACH_MIN_PRESTIGE - 1
	for i in 50:
		assert_false(ai.should_preach(east))
```

`tests/engine/test_full_game.gd` — zmiana asercji ze specu:

```diff
-# Spec 23 etap 1: bierna partia nie może rozstrzygać się sama.
+# Spec 23 etap 5a: bierna partia może się rozstrzygnąć, ale nie przed turą 40.
 const GameStateScript := preload("res://scripts/engine/GameState.gd")
 const TURNS := 100
+const EARLIEST_END_TURN := 40
```

```diff
 	gs.initialize(player_id, religions, graph)
+	RelationLoader.apply_from_file(gs, "res://data/relations_historical.json")
 	autofree(gs)
```

Od `_assert_undecided` do końca pliku zastąp przez:

```gdscript
func _assert_not_decided_early(gs: Node, label: String) -> void:
	if gs.game_outcome != null:
		assert_gte(gs.game_outcome.end_turn, EARLIEST_END_TURN, "%s: %s/%s" % [
			label, gs.game_outcome.winner_id, gs.game_outcome.reason])
	else:
		assert_eq(gs.current_turn, TURNS + 1, label)
	var player: Religion = gs.get_player_religion()
	if player.defeated_at_turn != -1:
		assert_gte(player.defeated_at_turn, EARLIEST_END_TURN, "%s: porażka %s" % [label, player.defeated_reason])

func test_passive_game_without_scholars_is_not_decided_before_turn_40() -> void:
	for player_id: String in PLAYABLE:
		var gs := _new_game(player_id)
		_play(gs, NoScholarAI.new(_seeded_rng(1)))
		_assert_not_decided_early(gs, player_id)

func test_passive_game_is_not_decided_before_turn_40() -> void:
	for seed_value: int in [1, 2, 3]:
		for player_id: String in PLAYABLE:
			var gs := _new_game(player_id)
			_play(gs, AIManager.new(_seeded_rng(seed_value)))
			_assert_not_decided_early(gs, "%s seed=%d" % [player_id, seed_value])
```

AI bez kaznodziejów w testach, które mierzą co innego. `tests/engine/test_victory_progress.gd`:

```diff
 	func should_declare_war(_attacker: Religion, _defender: Religion, _state: Node) -> bool:
 		return false
+	func should_preach(_religion: Religion) -> bool:
+		return false
```

`tests/engine/test_doctrine_reachability.gd`:

```diff
 class NoScholarAI extends AIManager:
 	func should_dispatch_scholar(_religion: Religion) -> bool:
 		return false
+	func should_preach(_religion: Religion) -> bool:
+		return false	# utracone prowincje zablokowałyby schizmę
```

`tests/engine/test_coptic_citadel.gd`:

```diff
 var gs: Node
 var tm: TurnManager
 
+# Bierni Koptowie straciliby prowincje cytadeli, a test dotyczy bramki wojny.
+class NoPreacherAI extends AIManager:
+	func should_preach(_religion: Religion) -> bool:
+		return false
+
```

```diff
-	tm.set_ai_override(AIManager.new(rng))
+	tm.set_ai_override(NoPreacherAI.new(rng))
```

- [ ] **Step 2:** `TEST` — FAIL: `process` nie przyjmuje AI, brak `should_preach`, `choose_preach_target`, `_npc_dispatch_preachers`.
- [ ] **Step 3: kod.** `scripts/engine/AIManager.gd`:

```diff
 const AI_PEACE_DEFENDER_WEARINESS := 60.0
+
+# === Spec 23 etap 5a: kaznodzieje ===
+const AI_PREACH_MIN_PRESTIGE := 50
+const AI_PREACH_CHANCE := 0.15
+const AI_DEFEND_PRESSURE := 70.0
+const AI_REACT_CHANCE := 0.25	# na zagrożoną prowincję i turę
```

Na końcu pliku:

```gdscript
func should_preach(religion: Religion) -> bool:
	return religion.prestige >= AI_PREACH_MIN_PRESTIGE and rng.randf() < AI_PREACH_CHANCE

# Dozwolona prowincja, w której religia ma już największą presję; "" = żadna.
# only_owner_id != "" zawęża wybór do prowincji jednej religii.
func choose_preach_target(state: Node, religion: Religion, only_owner_id: String = "") -> String:
	var pm := PreacherManager.new()
	var best: Province = null
	for province: Province in state.province_graph.all_provinces():
		if only_owner_id != "" and province.owner != only_owner_id:
			continue
		if pm.block_reason(state, religion.id, province.id) == "" \
				and (best == null or province.get_pressure(religion.id) > best.get_pressure(religion.id)):
			best = province
	return "" if best == null else best.id

# Osobno, żeby testy mogły wyłączyć los.
func should_react() -> bool:
	return rng.randf() < AI_REACT_CHANCE

# "" = bez reakcji. Gdy nie stać na wybraną, PreacherManager.react odmówi.
func choose_province_reaction(religion: Religion, pressure: float) -> String:
	if pressure < AI_DEFEND_PRESSURE or not should_react():
		return ""
	return "suppress" if religion.prestige >= PreacherManager.REACTION_COSTS["suppress"] else "dialog"
```

`scripts/engine/PreacherManager.gd`:

```diff
-func process(state: Node) -> void:
+func process(state: Node, ai: AIManager) -> void:
 	var active := _advance_missions(state)
 	for province: Province in state.province_graph.all_provinces():
 		_decay_pressure(province, active)
+		_npc_defend(state, province, ai)
 		_advance_conversion(state, province)
```

Po `_decay_pressure`:

```gdscript
func _npc_defend(state: Node, province: Province, ai: AIManager) -> void:
	var threat := top_threat(state, province)
	if threat == "" or province.owner == state.player_religion_id:
		return
	var reaction := ai.choose_province_reaction(state.get_religion(province.owner), province.get_pressure(threat))
	if reaction != "":
		react(state, province.id, reaction)
```

`scripts/engine/TurnManager.gd`:

```diff
 	_process_schisms(state)
-	PreacherManager.new().process(state)
+	PreacherManager.new().process(state, _get_ai())
 	_npc_dispatch_scholars(state)
+	_npc_dispatch_preachers(state)
```

Po `_npc_dispatch_scholars`:

```gdscript
func _npc_dispatch_preachers(state: Node) -> void:
	var ai := _get_ai()
	var pm := PreacherManager.new()
	for religion: Religion in state.all_religions():
		if religion.id == state.player_religion_id or religion.defeated_at_turn != -1:
			continue
		if _is_held_back(state, religion) or not ai.should_preach(religion):
			continue
		var target_id := ai.choose_preach_target(state, religion, _only_target(state))
		if target_id != "":
			pm.dispatch(state, religion.id, target_id)
```

- [ ] **Step 4:** `TEST` — PASS, 79 / 1132 (wyliczone). Losowe AI bez ziarna działa w części testów, więc puść `TEST` 5 razy i zgłoś każdą porażkę.
- [ ] **Step 5:** `git add scripts/engine/AIManager.gd scripts/engine/PreacherManager.gd scripts/engine/TurnManager.gd tests/engine/test_preachers.gd tests/engine/test_full_game.gd tests/engine/test_victory_progress.gd tests/engine/test_coptic_citadel.gd tests/engine/test_doctrine_reachability.gd`, commit `feat: NPC wysyłają kaznodziejów i bronią prowincji (spec 23)`.

### Task 8: zdarzenia tury

**Files:**
- Modify: `scripts/engine/GameState.gd`, `scripts/engine/TurnManager.gd`, `scripts/engine/WarManager.gd`, `scripts/engine/SchismManager.gd`, `scripts/engine/PreacherManager.gd`
- Test: `tests/engine/test_turn_events.gd` (nowy), `tests/engine/test_game_state.gd`

Zdarzenie to słownik `{"kind", "from_id", "to_id", "province_id"}`:

| `kind` | `from_id` | `to_id` | prowincja |
|---|---|---|---|
| `war_declared`, `war_ended` | atakujący | obrońca | – |
| `annexed`, `converted` | poprzedni właściciel | nowy właściciel | tak |
| `schism` | macierz | nowa religia | – |
| `peace_offer` | proponujący NPC | gracz | – |
| `scholar_returned`, `scholar_fruitless` | cel wyprawy | gracz | – |
| `vassal_revolt` | były wasal | były patron | – |
| `preachers_sent` | wysyłający | właściciel | tak |
| `preachers_suppressed` | właściciel | wysyłający | tak |

- [ ] **Step 1: testy.** Nowy plik `tests/engine/test_turn_events.gd`:

```gdscript
extends GutTest

# Spec 23 etap 5a: zdarzenia, z których UI składa podsumowanie tury.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const SLAVS := "slavic_paganism"

class QuietAI extends AIManager:
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false
	func choose_province_reaction(_religion: Religion, _pressure: float) -> String:
		return ""

func _state(player_id: String) -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	return gs

func _events(gs: Node) -> Array:
	return gs.turn_events.map(func(e: Dictionary) -> Array:
		return [e["kind"], e["from_id"], e["to_id"], e["province_id"]])

func test_wars_provinces_and_schisms_are_recorded() -> void:
	var gs := _state("islam")
	var wm := WarManager.new()
	var war := wm.declare_war(SLAVS, EAST, WarManager.BORDER_DISPUTE_CB, gs)
	war.contested_provinces = ["tracja"]
	wm.conclude_peace(war, wm.annexation_terms(war, gs), gs)
	var parent: Religion = gs.get_religion("zoroastrianism")
	parent.factions[0].influence = 0.5
	var child := SchismManager.new().trigger_schism(parent.factions[0], parent, gs)
	var karthago: Province = gs.province_graph.get_province("karthago")
	karthago.pressure[WEST] = 100.0
	karthago.conversion_turns[WEST] = PreacherManager.CONVERSION_TURNS - 1
	PreacherManager.new().process(gs, QuietAI.new())
	assert_eq(_events(gs), [
		["war_declared", SLAVS, EAST, ""],
		["annexed", EAST, SLAVS, "tracja"],
		["war_ended", SLAVS, EAST, ""],
		["schism", "zoroastrianism", child.id, ""],
		["converted", EAST, WEST, "karthago"]])

func test_events_addressed_to_the_player_are_recorded() -> void:
	var gs := _state(EAST)
	var war := War.new()
	war.attacker_id = SLAVS
	war.defender_id = EAST
	war.state = "BATTLING"
	gs.active_wars.append(war)
	assert_true(WarManager.new().propose_peace(war, SLAVS, {}, gs))
	var tm := TurnManager.new()
	tm.set_ai_override(QuietAI.new())
	for target_id: String in ["islam", EAST]:	# do samego siebie: brak różnicy, więc powrót bez idei
		gs.scholar_missions.append({"from_religion_id": EAST, "to_religion_id": target_id, "turns_remaining": 1})
	tm._process_scholar_missions(gs)
	var client: Religion = gs.get_religion("islam")
	client.suzerain_id = EAST
	client.dominant_faction().tension = 90.0
	tm._process_vassal_revolts(gs)
	var pm := PreacherManager.new()
	assert_true(pm.dispatch(gs, WEST, "karthago"))
	gs.province_graph.get_province("karthago").pressure[WEST] = 60.0
	assert_true(pm.react(gs, "karthago", "suppress"))
	assert_eq(_events(gs), [
		["peace_offer", SLAVS, EAST, ""],
		["scholar_returned", "islam", EAST, ""],
		["scholar_fruitless", EAST, EAST, ""],
		["vassal_revolt", "islam", EAST, ""],
		["preachers_sent", WEST, EAST, "karthago"],
		["preachers_suppressed", EAST, WEST, "karthago"]])

func test_each_turn_starts_with_an_empty_list() -> void:
	var gs := _state("islam")
	gs.record_event("war_declared", "islam", EAST)
	var tm := TurnManager.new()
	tm.set_ai_override(QuietAI.new())
	tm.process_turn(gs)
	assert_eq(_events(gs), [], "akcje gracza sprzed tury nie trafiają do podsumowania")
```

W `tests/engine/test_game_state.gd` dopisz:

```gdscript
func test_reset_clears_turn_events():
	var gs := _fresh_state()
	gs.record_event("schism", "islam", "x")
	gs.reset()
	assert_eq(gs.turn_events.size(), 0)
```

- [ ] **Step 2:** `TEST` — FAIL: brak `turn_events` i `record_event`.
- [ ] **Step 3: kod.** `scripts/engine/GameState.gd`:

```diff
 var preacher_missions: Array[PreacherMission] = []
+var turn_events: Array[Dictionary] = []	# ostatnie rozliczenie tury: {kind, from_id, to_id, province_id}
```

```diff
 func is_game_over() -> bool:
 	return game_outcome != null
 
+func record_event(kind: String, from_id: String, to_id: String, province_id: String = "") -> void:
+	turn_events.append({"kind": kind, "from_id": from_id, "to_id": to_id, "province_id": province_id})
+
 func reset() -> void:
```

```diff
 	preacher_missions.clear()
+	turn_events.clear()
 	provoked_by_player.clear()
```

`scripts/engine/TurnManager.gd`:

```diff
 	state.pending_peace_offers.clear()	# zignorowana propozycja = odrzucona (spec 23)
+	state.turn_events.clear()
 	_expire_ideas(state)
```

```diff
 		var source_id: String = mission["to_religion_id"]
-		_deliver_idea(dm.generate_idea(recipient_id, source_id, state), recipient_id, source_id, state, dm, ai)
+		var idea := dm.generate_idea(recipient_id, source_id, state)
+		if recipient_id == state.player_religion_id:
+			state.record_event("scholar_fruitless" if idea == null else "scholar_returned", source_id, recipient_id)
+		_deliver_idea(idea, recipient_id, source_id, state, dm, ai)
```

```diff
 		dom.add_tension(-DiplomacyManager.REVOLT_TENSION_RELIEF)
+		state.record_event("vassal_revolt", client.id, patron_id)
```

`scripts/engine/WarManager.gd` — `declare_war`, `propose_peace`, `_end_war`, `_apply_annexation`:

```diff
 	rel.military_tension = clampf(rel.military_tension + DiplomacyManager.DECLARE_WAR_TENSION_INCREASE, 0.0, 100.0)
+	state.record_event("war_declared", attacker_id, defender_id)
 	return war
```

```diff
 	state.pending_peace_offers.append(offer)
+	state.record_event("peace_offer", proposer_id, other_id)
 	return true
```

```diff
 		if offer.war == war:
 			state.pending_peace_offers.erase(offer)
+	state.record_event("war_ended", war.attacker_id, war.defender_id)
```

```diff
 		province.change_owner(war.attacker_id)
+		state.record_event("annexed", war.defender_id, war.attacker_id, province_id)
 		taken += 1
```

`scripts/engine/SchismManager.gd`, `trigger_schism`:

```diff
 	_transfer_provinces(religion, new_rel, faction.influence, state)
+	state.record_event("schism", religion.id, new_rel.id)
 	faction.influence = 1.0
```

`scripts/engine/PreacherManager.gd` — `dispatch`, `_advance_conversion`, `react`:

```diff
 	_raise_tension(state, source_id, province.owner, SEND_TENSION)
+	state.record_event("preachers_sent", source_id, province.owner, province_id)
 	if source_id == state.player_religion_id:
```

```diff
 	state.preacher_missions.erase(mission_of(state, threat, province.id))
+	state.record_event("converted", province.owner, threat, province.id)
 	province.change_owner(threat)
```

```diff
 	if mission != null:
 		state.preacher_missions.erase(mission)
+		state.record_event("preachers_suppressed", owner.id, threat, province_id)
 	return true
```

- [ ] **Step 4:** `godot --headless --path . --import`, potem `TEST` — PASS, 80 / 1136 (wyliczone).
- [ ] **Step 5:** `git add scripts/engine/GameState.gd scripts/engine/TurnManager.gd scripts/engine/WarManager.gd scripts/engine/SchismManager.gd scripts/engine/PreacherManager.gd tests/engine/test_turn_events.gd tests/engine/test_turn_events.gd.uid tests/engine/test_game_state.gd`, commit `feat: lista zdarzeń tury dla podsumowania (spec 23)`.

## Chunk 3: UI

### Task 9: akcja `Wyślij kaznodziejów`

**Files:**
- Modify: `scripts/ui/map/ProvinceActions.gd`, `scenes/ui/map/ProvinceActions.tscn`, `scripts/ui/map/CBPicker.gd`, `scenes/ui/map/CBPicker.tscn`, `scripts/ui/map/ProvinceDetailPanel.gd`, `scripts/ui/map/MapTab.gd`
- Test: `tests/ui/test_province_actions.gd`, `tests/ui/test_province_war_actions.gd`

- [ ] **Step 1: testy.** W `tests/ui/test_province_actions.gd` dopisz (gracz: islam, sąsiad: Lewant):

```gdscript
func test_preach_button_sends_and_shows_the_mission():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 50
	var pa := await _instance(state, "lewant")
	var btn: Button = pa.get_node("%PreachButton")
	assert_true(btn.visible)
	assert_false(btn.disabled, "zaufanie 0 nie przeszkadza")
	assert_string_contains(pa.get_node("%PreachInfoLabel").text, "Koszt 20 prestiżu")
	watch_signals(pa)
	btn.emit_signal("pressed")
	assert_signal_emitted_with_parameters(pa, "preachers_sent", ["lewant"])
	assert_eq(state.get_player_religion().prestige, 30)
	assert_true(btn.disabled)
	assert_string_contains(pa.get_node("%PreachInfoLabel").text, "jeszcze przez 6 tur")

func test_preach_button_explains_every_refusal():
	var state := _make_state()
	add_child_autofree(state)
	var player: Religion = state.get_player_religion()
	player.prestige = 0
	for row: Array in [["lewant", "prestiżu"], ["persepolis", "sąsiad"]]:
		var pa := await _instance(state, row[0])
		assert_true(pa.get_node("%PreachButton").disabled, row[0])
		assert_string_contains(pa.get_node("%PreachInfoLabel").text, row[1])
	player.defeated_at_turn = 1
	var defeated := await _instance(state, "lewant")
	assert_eq(defeated.get_node("%PreachInfoLabel").text, ProvinceActions.DEFEATED_TEXT)
	for reason: String in ["at_war", "alliance", "last_province", "limit"]:
		assert_true(ProvinceActions.PREACH_BLOCK_TEXTS.has(reason), reason)

func test_preach_button_hidden_on_own_province():
	var state := _make_state()
	add_child_autofree(state)
	var pa := await _instance(state, "mezopotamia")
	assert_false(pa.get_node("%PreachButton").visible)
	assert_false(pa.get_node("%PreachInfoLabel").visible)

func test_preach_warns_about_lost_protection_only_while_it_matters():
	var state := _make_state()
	add_child_autofree(state)
	state.get_player_religion().prestige = 100
	var pa := await _instance(state, "lewant")
	var info: Label = pa.get_node("%PreachInfoLabel")
	# Tura, czy wschód był już atakowany → czy ostrzegać.
	for row: Array in [[1, false, true], [TurnManager.NPC_GRACE_TURNS, false, true],
			[TurnManager.NPC_GRACE_TURNS + 1, false, false], [1, true, false]]:
		state.current_turn = row[0]
		state.provoked_by_player = {"eastern_christianity": true} if row[1] else {}
		pa.refresh()
		assert_false(pa.get_node("%PreachButton").disabled)
		assert_eq(info.text.contains(ProvinceActions.AGGRESSION_WARNING), row[2], str(row))
```

W `tests/ui/test_province_war_actions.gd` dopisz:

```gdscript
func test_picker_warns_about_lost_protection_only_while_it_matters() -> void:
	var state := _state()
	var actions := await _select(await _shell(state), "tracja")
	var warning: Label = actions.get_node("%CBPicker").get_node("%WarningLabel")
	for row: Array in [[1, false, true], [TurnManager.NPC_GRACE_TURNS, false, true],
			[TurnManager.NPC_GRACE_TURNS + 1, false, false], [1, true, false]]:
		state.current_turn = row[0]
		state.provoked_by_player = {"eastern_christianity": true} if row[1] else {}
		actions.refresh()
		await _press(actions, "WarButton")
		assert_true(actions.get_node("%CBPicker").visible)
		assert_eq(warning.visible, row[2], str(row))
		if row[2]:
			assert_eq(warning.text, ProvinceActions.AGGRESSION_WARNING)

# Przycisk i ostrzeżenie widać razem, po przewinięciu panelu.
func test_preach_warning_fits_the_panel_at_1280x720() -> void:
	var shell := await _viewport_shell(_state())
	var actions := await _select(shell, "tracja")
	await _settle()
	var info: Label = actions.get_node("%PreachInfoLabel")
	assert_string_contains(info.text, ProvinceActions.AGGRESSION_WARNING)
	var scroll: ScrollContainer = shell.get_node("%MapTab").get_node("%DetailPanel").get_node("Scroll")
	scroll.ensure_control_visible(info)
	await _settle()
	var area := scroll.get_global_rect().grow(1.0)
	assert_true(area.encloses(info.get_global_rect()), str(info.get_global_rect()))
	assert_true(area.encloses(actions.get_node("%PreachButton").get_global_rect()))
	assert_true(Rect2(0, 0, 1280, 720).encloses(info.get_global_rect()))
```

W `test_picker_is_on_screen_at_1280x720` lista ma już ostrzeżenie:

```diff
 	await _press(actions, "WarButton")
+	await _settle()
 	var picker: Control = actions.get_node("%CBPicker")
 	assert_true(picker.visible)
+	assert_true(picker.get_node("%WarningLabel").visible)
```

W obu testach dwukliku ustaw turę bez ostrzeżeń. Blokada kliknięć od nich nie zależy, a wysokości zostają przewidywalne:

```diff
 	var state := _state()
+	state.current_turn = TurnManager.NPC_GRACE_TURNS + 1
 	_open_mission(state)
 	var actions := await _select(await _viewport_shell(state, SCROLLED_HEIGHT), "tracja")
```

W tym samym pliku rozszerz `_double_click_in_picker`. Dłuższy panel nie dosuwa się już po zamknięciu listy, więc pod kursorem ląduje (wyliczone) `DiplomacyButton` po wyborze CB i `PreachButton` po „Anuluj”:

```diff
-	var position := target.get_global_transform() * (target.size * Vector2(0.5, 0.8))
+	var position := target.get_global_transform() * (target.size * Vector2(0.5, 0.75))
```

```diff
 	var diplomacy: Button = actions.get_node("%DiplomacyButton")
-	assert_true(mission.get_global_rect().has_point(position) or diplomacy.get_global_rect().has_point(position),
+	var preach: Button = actions.get_node("%PreachButton")
+	assert_true([mission, diplomacy, preach].any(
+		func(b: Button) -> bool: return not b.disabled and b.get_global_rect().has_point(position)),
 		"test ma sens tylko, gdy pod kursorem jest przycisk akcji")
```

```diff
 	assert_signal_not_emitted(actions, "navigate_to_diplomacy")
+	assert_signal_not_emitted(actions, "preachers_sent")
```

- [ ] **Step 2:** `TEST` — FAIL: brak `PREACH_BLOCK_TEXTS` i `AGGRESSION_WARNING`, oba pliki testów się nie parsują, więc liczba skryptów spada do 78.
- [ ] **Step 3: kod.** `scenes/ui/map/ProvinceActions.tscn`, na końcu pliku (po `DiplomacyButton`):

```

[node name="PreachButton" type="Button" parent="."]
unique_name_in_owner = true
text = "📖 Wyślij kaznodziejów"

[node name="PreachInfoLabel" type="Label" parent="."]
unique_name_in_owner = true
autowrap_mode = 3
theme_type_variation = &"Caption"
```

`scenes/ui/map/CBPicker.tscn`, po `Header`:

```diff
 text = "Wybierz casus belli:"
 
+[node name="WarningLabel" type="Label" parent="VBox"]
+unique_name_in_owner = true
+visible = false
+autowrap_mode = 3
+theme_type_variation = &"Caption"
+
 [node name="CBList" type="VBoxContainer" parent="VBox"]
```

`scripts/ui/map/CBPicker.gd`:

```diff
 @onready var _list: VBoxContainer = %CBList
+@onready var _warning: Label = %WarningLabel
```

```diff
-func open(cbs: Array[String], defender_id: String, prestige: int) -> void:
+func open(cbs: Array[String], defender_id: String, prestige: int, warning: String = "") -> void:
 	_defender_id = defender_id
+	_warning.text = warning
+	_warning.visible = warning != ""
```

`scripts/ui/map/ProvinceActions.gd`:

```diff
 signal missionaries_sent(target_id: String)
+signal preachers_sent(province_id: String)
```

```diff
 	"invalid_target": "Ta prowincja nie należy do przeciwnika.",
 }
+const PREACH_BLOCK_TEXTS: Dictionary = {
+	"not_adjacent": "Kaznodzieje dotrą tylko do prowincji sąsiadującej z Twoją.",
+	"at_war": "Trwa wojna z właścicielem: kaznodzieje nie przejdą.",
+	"alliance": "Łączy Was sojusz: nie możesz nawracać ziem sojusznika.",
+	"last_province": "To ostatnia prowincja tej religii: nie da się jej nawrócić.",
+	"limit": "Masz już %d misje w drodze." % PreacherManager.MAX_PLAYER_MISSIONS,
+	"prestige": "Za mało prestiżu: kaznodzieje kosztują %d." % PreacherManager.PRESTIGE_COST,
+}
+const AGGRESSION_WARNING: String = "⚠ Ten atak znosi ochronę początkową: ta religia będzie mogła już przed turą %d wysyłać do Ciebie kaznodziejów i wypowiedzieć Ci wojnę." % (TurnManager.NPC_GRACE_TURNS + 1)
```

```diff
 @onready var _mission_reason: Label = %MissionReasonLabel
+@onready var _preach_btn: Button = %PreachButton
+@onready var _preach_info: Label = %PreachInfoLabel
```

```diff
 	_mission_btn.pressed.connect(_on_mission_pressed)
+	_preach_btn.pressed.connect(_on_preach_pressed)
```

```diff
 	var is_player_owned := owner_id == player.id
 
+	_preach_btn.visible = not is_player_owned
+	_preach_info.visible = not is_player_owned
 	if is_player_owned:
```

```diff
 	_refresh_mission_button(player, target)
+	_refresh_preach_button(player, target)
```

`_on_war_pressed` — druga klatka jest dla zawijanego ostrzeżenia, które dopiero po ułożeniu zna swoją wysokość:

```diff
-	_cb_picker.open(WarManager.new().available_casus_belli(player, target, state), target.id, player.prestige)
+	_cb_picker.open(WarManager.new().available_casus_belli(player, target, state), target.id, player.prestige,
+		_aggression_warning(target))
 	await get_tree().process_frame
+	await get_tree().process_frame
 	_scroll_to_picker()
```

Po `_mission_block_text`:

```gdscript
# "" = atak nic już nie zmienia: ochrona minęła albo ta religia została wcześniej zaatakowana.
func _aggression_warning(target: Religion) -> String:
	var protected: bool = state.current_turn <= TurnManager.NPC_GRACE_TURNS \
			and not state.provoked_by_player.has(target.id)
	return AGGRESSION_WARNING if protected else ""

func _refresh_preach_button(player: Religion, target: Religion) -> void:
	var pm := PreacherManager.new()
	var reason := pm.block_reason(state, player.id, province_id)
	_preach_btn.disabled = reason != ""
	match reason:
		"":
			_preach_info.text = "Koszt %d prestiżu. Presja +%d na turę przez %s, napięcie z właścicielem +%d. Prowincja przejdzie do Ciebie po %d turach z presją powyżej %d." % [
				PreacherManager.PRESTIGE_COST, int(PreacherManager.PRESSURE_PER_TURN),
				UIConstants.turns_text(PreacherManager.MISSION_TURNS), int(PreacherManager.SEND_TENSION),
				PreacherManager.CONVERSION_TURNS, int(PreacherManager.CONVERSION_PRESSURE)]
			# Ostrzeżenie pierwsze, zaraz pod przyciskiem.
			_preach_info.text = (_aggression_warning(target) + "\n" + _preach_info.text).strip_edges()
		"game_over":
			_preach_info.text = _closed_text(player)
		"in_transit":
			_preach_info.text = "Twoi kaznodzieje działają tu jeszcze przez %s." % UIConstants.turns_text(
				pm.mission_of(state, player.id, province_id).turns_remaining)
		_:
			_preach_info.text = PREACH_BLOCK_TEXTS.get(reason, "Niedostępne.")
```

Po `_on_mission_pressed`:

```gdscript
func _on_preach_pressed() -> void:
	if _is_guarded():
		return
	if PreacherManager.new().dispatch(state, state.player_religion_id, province_id):
		emit_signal("preachers_sent", province_id)
		refresh()
```

`scripts/ui/map/ProvinceDetailPanel.gd`:

```diff
 signal missionaries_sent(target_id: String)
+signal preachers_sent(province_id: String)
```

```diff
 	_actions.missionaries_sent.connect(_on_missionaries)
+	_actions.preachers_sent.connect(_on_preachers)
```

Na końcu pliku:

```gdscript
func _on_preachers(province_id: String) -> void:
	emit_signal("preachers_sent", province_id)
	refresh()
```

`scripts/ui/map/MapTab.gd`:

```diff
 	_detail_panel.missionaries_sent.connect(func(_target_id: String): emit_signal("state_changed"))
+	_detail_panel.preachers_sent.connect(func(_province_id: String): emit_signal("state_changed"))
```

- [ ] **Step 4:** `TEST` — PASS, 80 / 1142 (wyliczone). Jeśli test dwukliku padnie na „pod kursorem jest przycisk akcji”, popraw tylko punkt kliknięcia, nie asercję. Oba testy powinny przechodzić przy mnożniku od około 0,66 do 0,83 (oszacowane, nie zmierzone); jeśli wysokości wyjdą inne, zmierz je i wybierz środek faktycznego zakresu.
- [ ] **Step 5:** `git add scripts/ui/map/ProvinceActions.gd scenes/ui/map/ProvinceActions.tscn scripts/ui/map/CBPicker.gd scenes/ui/map/CBPicker.tscn scripts/ui/map/ProvinceDetailPanel.gd scripts/ui/map/MapTab.gd tests/ui/test_province_actions.gd tests/ui/test_province_war_actions.gd`, commit `feat: wysyłanie kaznodziejów z panelu prowincji (spec 23)`.

### Task 10: ostrzeżenie i obrona

**Files:**
- Create: `scripts/ui/map/DefenseActions.gd`, `scenes/ui/map/DefenseActions.tscn`
- Modify: `scripts/ui/map/ProvinceDetailPanel.gd`, `scenes/ui/map/ProvinceDetailPanel.tscn`, `scripts/ui/map/MapTab.gd`, `scripts/ui/TabBar.gd`, `scripts/ui/UIConstants.gd`, `scripts/ui/faith/IdeaCard.gd`
- Test: `tests/ui/test_defense_actions.gd` (nowy), `tests/ui/test_tab_bar.gd`

- [ ] **Step 1: testy.** Nowy plik `tests/ui/test_defense_actions.gd`:

```gdscript
extends GutTest

const DefenseScene := preload("res://scenes/ui/map/DefenseActions.tscn")
const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const EAST := "eastern_christianity"
const WEST := "western_christianity"

# Gracz: chrześcijaństwo wschodnie; zachód wywiera presję na Kartaginę.
func _state(pressure: float) -> Node:
	var gs: Node = GameStateScript.new()
	add_child_autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(EAST, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	graph.get_province("karthago").pressure[WEST] = pressure
	return gs

func _panel(state: Node, province_id: String = "karthago") -> DefenseActions:
	var panel: DefenseActions = DefenseScene.instantiate()
	add_child_autofree(panel)
	panel.bind(state, province_id)
	return panel

func test_hidden_without_a_threat_and_on_foreign_provinces() -> void:
	assert_false(_panel(_state(50.0)).visible)
	assert_true(_panel(_state(51.0)).visible)
	var state := _state(51.0)
	state.province_graph.get_province("egipt").pressure[EAST] = 80.0
	assert_false(_panel(state, "egipt").visible)

func test_warning_shows_the_threat_the_countdown_and_angered_factions() -> void:
	var state := _state(90.0)
	var info: Label = _panel(state).get_node("%InfoLabel")
	var west_name: String = state.get_religion(WEST).display_name
	assert_string_contains(info.text, "%s: presja 90." % west_name)
	assert_string_contains(info.text, "Nawrócenie za 3 tury")
	var preview := DoctrineManager.new().preview_shift(state.get_player_religion(), "C", PreacherManager.DIALOG_AXIS_C)
	assert_string_contains(info.text, UIConstants.angered_text(preview))
	state.province_graph.get_province("karthago").pressure[WEST] = 70.0
	assert_false(_panel(state).get_node("%InfoLabel").text.contains("Nawrócenie za"))

func test_foreign_preachers_are_visible_before_the_warning() -> void:
	var state := _state(20.0)
	assert_true(PreacherManager.new().dispatch(state, WEST, "karthago"))
	var panel := _panel(state)
	assert_true(panel.visible)
	assert_string_contains(panel.get_node("%InfoLabel").text, "jeszcze przez 6 tur")
	assert_false(panel.get_node("%SuppressButton").visible)
	# Własna misja w prowincji, którą gracz w międzyczasie przejął.
	state.get_player_religion().prestige = 100
	assert_true(PreacherManager.new().dispatch(state, EAST, "egipt"))
	state.province_graph.get_province("egipt").change_owner(EAST)
	assert_false(_panel(state, "egipt").visible, "własna misja to nie obcy kaznodzieje")

func test_buttons_react_and_signal() -> void:
	for row: Array in [["%SuppressButton", 85, 35.0], ["%DialogButton", 95, 50.0], ["%IgnoreButton", 100, 60.0]]:
		var state := _state(60.0)
		state.get_player_religion().prestige = 100
		var panel := _panel(state)
		watch_signals(panel)
		panel.get_node(row[0]).emit_signal("pressed")
		assert_signal_emitted_with_parameters(panel, "reacted", ["karthago"])
		assert_eq(state.get_player_religion().prestige, row[1], row[0])
		assert_eq(state.province_graph.get_province("karthago").get_pressure(WEST), row[2], row[0])

func test_refusals_have_visible_reasons() -> void:
	var state := _state(80.0)
	state.get_player_religion().prestige = 5
	var panel := _panel(state)
	assert_true(panel.get_node("%SuppressButton").disabled)
	assert_false(panel.get_node("%DialogButton").disabled)
	assert_eq(panel.get_node("%ReasonLabel").text, "Za mało prestiżu na: Stłum.")
	panel.get_node("%DialogButton").emit_signal("pressed")
	assert_true(panel.get_node("%DialogButton").disabled)
	assert_eq(panel.get_node("%ReasonLabel").text, "W tej turze już reagowano w tej prowincji.")
	panel.get_node("%IgnoreButton").emit_signal("pressed")
	assert_false(panel.get_node("%IgnoreButton").visible, "ostrzeżenie już zamknięte")

func test_reaction_from_the_map_refreshes_the_shell_and_fits_1280x720() -> void:
	var state := _state(80.0)
	state.get_player_religion().prestige = 100
	var shell: MainShell = MainShellScene.instantiate()
	shell.state = state
	add_child_autofree(shell)
	shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
	shell.size = Vector2(1280, 720)
	shell.bind_state(state)
	shell.set_current_tab("map")
	await get_tree().process_frame
	shell.get_node("%MapTab").get_node("%MapView").get_node_for_id("karthago").get_node("%ClickArea").emit_signal("pressed")
	await get_tree().process_frame
	await get_tree().process_frame
	var defense: DefenseActions = shell.get_node("%MapTab").get_node("%DetailPanel").get_node("%Defense")
	for button_name: String in ["%SuppressButton", "%DialogButton", "%IgnoreButton"]:
		var rect: Rect2 = defense.get_node(button_name).get_global_rect()
		assert_true(Rect2(0, 0, 1280, 720).encloses(rect), "%s: %s" % [button_name, rect])
	var map_button: Button = shell.get_node("%TabBar").get_node("%MapButton")
	assert_string_ends_with(map_button.text, "(1)")
	defense.get_node("%IgnoreButton").emit_signal("pressed")
	assert_eq(map_button.text, UITabBar.LABELS["map"], "reakcja odświeża całą powłokę")
```

W `tests/ui/test_tab_bar.gd` dopisz:

```gdscript
func test_map_tab_counts_threatened_provinces():
	var state := _make_state()
	add_child_autofree(state)
	var tb := await _instance_tab_bar(state)
	var button: Button = tb.get_node("%MapButton")
	var width := button.get_combined_minimum_size().x
	assert_eq(button.text, UITabBar.LABELS["map"])
	state.province_graph.get_province("mezopotamia").pressure["zoroastrianism"] = 60.0
	tb.refresh()
	assert_eq(button.text, UITabBar.LABELS["map"] + " (1)")
	assert_eq(button.get_combined_minimum_size().x, width, "licznik nie poszerza przycisku")
	assert_true(tb.get_node("%MapDot").visible)
	state.get_player_religion().defeated_at_turn = 1
	tb.refresh()
	assert_eq(button.text, UITabBar.LABELS["map"])
	assert_false(tb.get_node("%MapDot").visible)
```

- [ ] **Step 2:** `TEST` — FAIL: brak sceny i klasy `DefenseActions`, licznika na zakładce.
- [ ] **Step 3: kod.** Nowy plik `scenes/ui/map/DefenseActions.tscn`:

```
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/ui/map/DefenseActions.gd" id="1"]

[node name="DefenseActions" type="VBoxContainer"]
visible = false
script = ExtResource("1")

[node name="InfoLabel" type="Label" parent="."]
unique_name_in_owner = true
autowrap_mode = 3
theme_type_variation = &"Caption"

[node name="SuppressButton" type="Button" parent="."]
unique_name_in_owner = true

[node name="DialogButton" type="Button" parent="."]
unique_name_in_owner = true

[node name="IgnoreButton" type="Button" parent="."]
unique_name_in_owner = true
text = "Ignoruj ostrzeżenie"

[node name="ReasonLabel" type="Label" parent="."]
unique_name_in_owner = true
visible = false
autowrap_mode = 3
theme_type_variation = &"Caption"
```

Nowy plik `scripts/ui/map/DefenseActions.gd`:

```gdscript
class_name DefenseActions
extends VBoxContainer

# Własna prowincja: obcy kaznodzieje, zagrożenie nawróceniem i reakcje (spec 23, etap 5a).
signal reacted(province_id: String)

const NAMES: Dictionary = {"suppress": "Stłum", "dialog": "Dialoguj"}

var state: Node = null
var province_id: String = ""

@onready var _info: Label = %InfoLabel
@onready var _reason: Label = %ReasonLabel
@onready var _buttons := {"suppress": %SuppressButton, "dialog": %DialogButton, "ignore": %IgnoreButton}

func _ready() -> void:
	# Krótko: dłuższy tekst poszerzyłby panel i przeskalował mapę.
	_buttons["suppress"].text = "Stłum: presja −%d (%d⚑)" % [
		int(PreacherManager.SUPPRESS_PRESSURE), PreacherManager.REACTION_COSTS["suppress"]]
	_buttons["dialog"].text = "Dialoguj: presja −%d (%d⚑)" % [
		int(PreacherManager.DIALOG_PRESSURE), PreacherManager.REACTION_COSTS["dialog"]]
	for reaction: String in _buttons:
		_buttons[reaction].pressed.connect(_on_pressed.bind(reaction))
	refresh()

func bind(s: Node, pid: String) -> void:
	state = s
	province_id = pid
	if is_inside_tree():
		refresh()

func refresh() -> void:
	visible = false
	if state == null or province_id == "":
		return
	var province: Province = state.province_graph.get_province(province_id)
	if province == null or province.owner != state.player_religion_id:
		return
	var pm := PreacherManager.new()
	var threat := pm.top_threat(state, province)
	var lines: Array[String] = []
	for mission: PreacherMission in state.preacher_missions:
		# Własna misja może trwać w prowincji świeżo zdobytej traktatem.
		if mission.province_id == province_id and mission.source_id != state.player_religion_id:
			lines.append("Obcy kaznodzieje: %s, jeszcze przez %s." % [
				state.get_religion(mission.source_id).display_name, UIConstants.turns_text(mission.turns_remaining)])
	if threat != "":
		lines.append_array(_threat_lines(pm, province, threat))
	_info.text = "\n".join(lines)
	visible = not lines.is_empty()
	_refresh_buttons(pm, threat != "")

func _threat_lines(pm: PreacherManager, province: Province, threat: String) -> Array[String]:
	var pressure := province.get_pressure(threat)
	var lines: Array[String] = ["⚠ %s: presja %d." % [state.get_religion(threat).display_name, roundi(pressure)]]
	if pm.is_last_province(state, province):
		lines.append("To Twoja ostatnia prowincja: nie da się jej nawrócić.")
	elif pressure > PreacherManager.CONVERSION_PRESSURE:
		lines.append("Nawrócenie za %s, jeśli presja zostanie powyżej %d." % [
			UIConstants.turns_text(pm.turns_to_conversion(province, threat)), int(PreacherManager.CONVERSION_PRESSURE)])
	lines.append("Stłum przerywa misję, a napięcie militarne rośnie o %d." % int(PreacherManager.SUPPRESS_TENSION))
	lines.append("Dialoguj: %s. %s" % [UIConstants.axis_shift_text("C", PreacherManager.DIALOG_AXIS_C),
		UIConstants.angered_text(DoctrineManager.new().preview_shift(
			state.get_player_religion(), "C", PreacherManager.DIALOG_AXIS_C))])
	return lines

func _refresh_buttons(pm: PreacherManager, threatened: bool) -> void:
	var reasons: Array[String] = []
	for reaction: String in _buttons:
		var blocked := pm.react_block_reason(state, province_id, reaction)
		_buttons[reaction].visible = threatened and (reaction != "ignore" or blocked == "")
		_buttons[reaction].disabled = blocked != ""
		var text := _reason_text(blocked, reaction)
		if reaction != "ignore" and text != "" and not reasons.has(text):
			reasons.append(text)
	_reason.text = "\n".join(reasons)
	_reason.visible = threatened and not reasons.is_empty()

func _reason_text(blocked: String, reaction: String) -> String:
	match blocked:
		"used":
			return "W tej turze już reagowano w tej prowincji."
		"prestige":
			return "Za mało prestiżu na: %s." % NAMES[reaction]
		"game_over":
			return ProvinceActions.DEFEATED_TEXT if state.get_player_religion().defeated_at_turn != -1 \
					else ProvinceActions.GAME_OVER_TEXT
	return ""

func _on_pressed(reaction: String) -> void:
	if PreacherManager.new().react(state, province_id, reaction):
		emit_signal("reacted", province_id)
		refresh()
```

`scripts/ui/UIConstants.gd`, po `axis_shift_text`:

```gdscript
# Skutek zmiany osi dla frakcji; preview z DoctrineManager.preview_shift.
static func angered_text(preview: Array[Dictionary]) -> String:
	var names: Array[String] = []
	for entry: Dictionary in preview:
		if entry["angered"]:
			names.append("%s (napięcie %+.1f/turę)" % [entry["faction"].display_name, entry["per_turn"]])
	return "Żadna frakcja się nie zdenerwuje." if names.is_empty() else "Zdenerwuje: %s." % ", ".join(names)
```

`scripts/ui/faith/IdeaCard.gd` — użyj wspólnej funkcji i usuń prywatną:

```diff
-		_angered_text(dm.preview_shift(player, idea.axis, idea.delta)),
+		UIConstants.angered_text(dm.preview_shift(player, idea.axis, idea.delta)),
```

```diff
-func _angered_text(preview: Array[Dictionary]) -> String:
-	var names: Array[String] = []
-	for entry: Dictionary in preview:
-		if entry["angered"]:
-			names.append("%s (napięcie %+.1f/turę)" % [entry["faction"].display_name, entry["per_turn"]])
-	return "Żadna frakcja się nie zdenerwuje." if names.is_empty() else "Zdenerwuje: %s." % ", ".join(names)
```

`scenes/ui/map/ProvinceDetailPanel.tscn`:

```diff
-[gd_scene load_steps=5 format=3]
+[gd_scene load_steps=6 format=3]
```

```diff
 [ext_resource type="PackedScene" path="res://scenes/ui/map/ProvinceActions.tscn" id="4"]
+[ext_resource type="PackedScene" path="res://scenes/ui/map/DefenseActions.tscn" id="5"]
```

Ostrzeżenie stoi zaraz pod nagłówkiem: pod paskami presji przyciski wypadłyby poza okno 720 px (wyliczone).

```diff
 [node name="Header" parent="Scroll/VBox" instance=ExtResource("2")]
 unique_name_in_owner = true
 
+[node name="Defense" parent="Scroll/VBox" instance=ExtResource("5")]
+unique_name_in_owner = true
+
 [node name="Separator1" type="HSeparator" parent="Scroll/VBox"]
```

`scripts/ui/map/ProvinceDetailPanel.gd`:

```diff
 signal preachers_sent(province_id: String)
+signal province_defended(province_id: String)
```

```diff
 @onready var _actions: ProvinceActions = %Actions
+@onready var _defense: DefenseActions = %Defense
```

```diff
 	_actions.preachers_sent.connect(_on_preachers)
+	_defense.reacted.connect(_on_defended)
```

```diff
 	_actions.bind(state, province_id)
+	_defense.bind(state, province_id)
 	visible = true
```

```diff
 		_actions.refresh()
+		_defense.refresh()
```

Na końcu pliku:

```gdscript
func _on_defended(province_id: String) -> void:
	emit_signal("province_defended", province_id)
	refresh()
```

`scripts/ui/map/MapTab.gd`:

```diff
 	_detail_panel.preachers_sent.connect(func(_province_id: String): emit_signal("state_changed"))
+	_detail_panel.province_defended.connect(func(_province_id: String): emit_signal("state_changed"))
```

`scripts/ui/TabBar.gd`:

```diff
 	_refresh_dots()
-	var waiting := _waiting_ideas()
-	_buttons["faith"].text = LABELS["faith"] + (" (%d)" % waiting if waiting > 0 else "")
+	_show_count("faith", _waiting_ideas())
+	_show_count("map", _threatened_provinces())
+
+func _show_count(tab_id: String, count: int) -> void:
+	_buttons[tab_id].text = LABELS[tab_id] + (" (%d)" % count if count > 0 else "")
```

```diff
 	if tab_id == "faith":
 		return _waiting_ideas() > 0
+	elif tab_id == "map":
+		return _threatened_provinces() > 0
 	elif tab_id == "world":
```

Po `_waiting_ideas`:

```gdscript
func _threatened_provinces() -> int:
	return 0 if state == null else PreacherManager.new().warnings(state, state.get_player_religion()).size()
```

- [ ] **Step 4:** `godot --headless --path . --import`, potem `TEST` — PASS, 81 / 1149 (wyliczone).
- [ ] **Step 5:** `git add scripts/ui/map/DefenseActions.gd scripts/ui/map/DefenseActions.gd.uid scenes/ui/map/DefenseActions.tscn scripts/ui/map/ProvinceDetailPanel.gd scenes/ui/map/ProvinceDetailPanel.tscn scripts/ui/map/MapTab.gd scripts/ui/TabBar.gd scripts/ui/UIConstants.gd scripts/ui/faith/IdeaCard.gd tests/ui/test_defense_actions.gd tests/ui/test_defense_actions.gd.uid tests/ui/test_tab_bar.gd`, commit `feat: ostrzeżenie o nawróceniu i reakcje w panelu prowincji (spec 23)`.

### Task 11: podsumowanie tury

**Files:**
- Create: `scripts/ui/TurnSummary.gd`, `scripts/ui/dialogs/TurnSummaryDialog.gd`, `scenes/ui/dialogs/TurnSummaryDialog.tscn`
- Modify: `scripts/ui/MainShell.gd`
- Test: `tests/ui/test_turn_summary.gd` (nowy)

- [ ] **Step 1: testy.** Nowy plik `tests/ui/test_turn_summary.gd`:

```gdscript
extends GutTest

const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const SLAVS := "slavic_paganism"

func _state(player_id: String) -> Node:
	var gs: Node = GameStateScript.new()
	add_child_autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	return gs

# Kartagina przejdzie do gracza przy najbliższym końcu tury. Obrońca bez prestiżu może najwyżej
# prowadzić dialog (100 − 10), więc losowe AI nie zmieni wyniku.
func _conversion_due() -> Node:
	var state := _state(WEST)
	assert_true(PreacherManager.new().dispatch(state, WEST, "karthago"))
	var karthago: Province = state.province_graph.get_province("karthago")
	karthago.pressure[WEST] = 100.0
	karthago.conversion_turns[WEST] = PreacherManager.CONVERSION_TURNS - 1
	state.get_religion(EAST).prestige = 0
	return state

func _settle() -> void:
	for i in range(4):
		await get_tree().process_frame

func _shell(state: Node) -> MainShell:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.disable_3d = true
	add_child_autofree(viewport)
	var shell: MainShell = MainShellScene.instantiate()
	shell.state = state
	viewport.add_child(shell)
	shell.bind_state(state)
	await _settle()
	return shell

func _end_turn(shell: MainShell) -> void:
	shell.get_node("%Header").get_node("%EndTurnButton").emit_signal("pressed")
	await _settle()

func test_events_are_split_between_the_player_and_the_world() -> void:
	var state := _state(EAST)
	var name_of := func(id: String) -> String: return state.get_religion(id).display_name
	state.record_event("preachers_sent", WEST, EAST, "karthago")
	state.record_event("converted", EAST, WEST, "karthago")
	state.record_event("war_declared", SLAVS, EAST)
	state.record_event("war_declared", "islam", "zoroastrianism")
	state.record_event("annexed", "zoroastrianism", "islam", "persja")
	state.record_event("preachers_sent", WEST, SLAVS, "morawy")
	var summary := TurnSummary.build(state)
	assert_eq(summary["own"], [
		"Obcy kaznodzieje na Twojej ziemi: Kartagina (wysyła: %s)." % name_of.call(WEST),
		"Tracisz prowincję przez nawrócenie: Kartagina (przejmuje: %s)." % name_of.call(WEST),
		"Nowa wojna przeciw Tobie: %s." % name_of.call(SLAVS)] as Array[String])
	assert_eq(summary["world"], [
		"Nowa wojna: %s → %s." % [name_of.call("islam"), name_of.call("zoroastrianism")],
		"Aneksja, Persja: %s → %s." % [name_of.call("zoroastrianism"), name_of.call("islam")]] as Array[String],
		"cudze misje nie trafiają do podsumowania")

func test_every_event_kind_has_a_text() -> void:
	var state := _state(EAST)
	for kind: String in ["war_declared", "war_ended", "annexed", "converted", "schism", "peace_offer",
			"scholar_returned", "scholar_fruitless", "vassal_revolt", "preachers_sent", "preachers_suppressed"]:
		for ids: Array in [[EAST, WEST], [WEST, EAST]]:
			state.turn_events.clear()
			state.record_event(kind, ids[0], ids[1], "karthago")
			var lines: Array = TurnSummary.build(state)["own"]
			assert_eq(lines.size(), 1)
			assert_false(lines[0].contains(kind), kind)
			assert_false(lines[0].contains("_christianity"), kind)

func test_quiet_turn_opens_no_dialog() -> void:
	var state := _state(WEST)
	assert_true(TurnSummary.build(state).is_empty())
	var shell := await _shell(state)
	await _end_turn(shell)
	assert_eq(state.current_turn, 2)
	assert_null(shell._summary_dialog)
	assert_false(shell.is_end_turn_disabled())

func test_dialog_opens_after_the_turn_and_blocks_the_next_one() -> void:
	var state := _conversion_due()
	var shell := await _shell(state)
	await _end_turn(shell)
	assert_eq(state.province_graph.get_province("karthago").owner, WEST)
	assert_string_contains(shell._summary_dialog.get_node("%OwnLabel").text, "Zdobywasz prowincję przez nawrócenie: Kartagina")
	assert_false(shell._summary_dialog.get_node("%WorldBox").visible)
	assert_true(shell.is_end_turn_disabled())
	var panel: Control = shell._summary_dialog.get_node("Center/Panel")
	assert_true(Rect2(0, 0, 1280, 720).encloses(panel.get_global_rect()))
	shell.refresh()
	shell._summary_dialog.get_node("%CloseButton").emit_signal("pressed")
	assert_null(shell._summary_dialog)
	assert_false(shell.is_end_turn_disabled())
	shell.refresh()
	assert_null(shell._summary_dialog, "zamknięte podsumowanie nie wraca")

func test_war_decision_comes_first() -> void:
	var state := _conversion_due()
	var war := War.new()
	war.attacker_id = WEST
	war.defender_id = SLAVS
	state.active_wars.append(war)
	state.get_player_religion().war_weariness = 89.0	# ta tura kończy się klęską gracza
	var shell := await _shell(state)
	await _end_turn(shell)
	assert_not_null(shell._war_dialog)
	assert_null(shell._summary_dialog)
	shell._war_dialog.get_node("%OptionsBox").get_child(0).emit_signal("pressed")
	assert_null(shell._war_dialog)
	assert_string_contains(shell._summary_dialog.get_node("%OwnLabel").text, "Koniec wojny")

func test_game_over_and_defeat_show_no_summary() -> void:
	for over: bool in [true, false]:
		var state := _state(WEST)
		var shell := await _shell(state)
		state.record_event("war_declared", EAST, WEST)
		if over:
			state.game_outcome = GameOutcome.new()
		else:
			state.get_player_religion().defeated_at_turn = 1
		shell._on_turn_ended()
		assert_null(shell._summary_dialog)
		assert_eq(shell.get_active_game_over_dialog_count(), 1)

func _key(viewport: Viewport, keycode: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = down
		viewport.push_input(event, true)
	await get_tree().process_frame

func test_second_enter_does_not_close_the_summary_or_end_the_turn() -> void:
	var state := _conversion_due()
	var shell := await _shell(state)
	var viewport := shell.get_viewport()
	shell.get_node("%Header").get_node("%EndTurnButton").grab_focus()
	await _key(viewport, KEY_ENTER)
	assert_not_null(shell._summary_dialog)
	await _key(viewport, KEY_ENTER)
	assert_not_null(shell._summary_dialog)
	await get_tree().create_timer(MainShell.DECISION_CLOSE_GUARD_SEC + 0.1).timeout
	assert_eq(viewport.gui_get_focus_owner(), shell._summary_dialog.get_node("%CloseButton"))
	await _key(viewport, KEY_ENTER)
	assert_null(shell._summary_dialog)
	assert_eq(state.current_turn, 2)
```

- [ ] **Step 2:** `TEST` — FAIL: brak `TurnSummary` i `_summary_dialog`, plik się nie parsuje.
- [ ] **Step 3: kod.** Nowy plik `scripts/ui/TurnSummary.gd`:

```gdscript
class_name TurnSummary
extends RefCounted

# Teksty podsumowania tury z GameState.turn_events (spec 23, etap 5a).
# {} = nic do pokazania; inaczej {"own": sprawy gracza, "world": reszta świata}.
const WORLD_KINDS: Array[String] = ["war_declared", "annexed", "converted", "schism"]

static func build(state: Node) -> Dictionary:
	var own: Array[String] = []
	var world: Array[String] = []
	for event: Dictionary in state.turn_events:
		if event["from_id"] == state.player_religion_id:
			own.append(_text_from_player(event, state))
		elif event["to_id"] == state.player_religion_id:
			own.append(_text_to_player(event, state))
		elif event["kind"] in WORLD_KINDS:
			world.append(_world_text(event, state))
	return {} if own.is_empty() and world.is_empty() else {"own": own, "world": world}

# Gracz jest stroną from_id: stracił prowincję, rozpadł się, zerwał zależność.
static func _text_from_player(event: Dictionary, state: Node) -> String:
	var other := _religion(event["to_id"], state)
	var province := _province(event, state)
	match event["kind"]:
		"war_declared": return "Zaczynasz wojnę: %s." % other
		"war_ended": return "Koniec wojny: %s." % other
		"annexed": return "Tracisz prowincję w wojnie: %s (przejmuje: %s)." % [province, other]
		"converted": return "Tracisz prowincję przez nawrócenie: %s (przejmuje: %s)." % [province, other]
		"schism": return "Schizma w Twojej religii. Nowa religia: %s.%s" % [other, _seceded(event["to_id"], state)]
		"peace_offer": return "Proponujesz pokój: %s." % other
		"vassal_revolt": return "Zrywasz zależność wasalną, dawny patron: %s." % other
		"preachers_sent": return "Wysyłasz kaznodziejów: %s." % province
		"preachers_suppressed": return "Wypędzasz obcych kaznodziejów: %s (wysłał: %s)." % [province, other]
	return _scholar_text(event, other)

static func _text_to_player(event: Dictionary, state: Node) -> String:
	var other := _religion(event["from_id"], state)
	var province := _province(event, state)
	match event["kind"]:
		"war_declared": return "Nowa wojna przeciw Tobie: %s." % other
		"war_ended": return "Koniec wojny: %s." % other
		"annexed": return "Zdobywasz prowincję w wojnie: %s (tracący: %s)." % [province, other]
		"converted": return "Zdobywasz prowincję przez nawrócenie: %s (tracący: %s)." % [province, other]
		"schism": return "Odłączasz się od: %s." % other
		"peace_offer": return "Propozycja pokoju: %s." % other
		"vassal_revolt": return "Bunt wasala, koniec zależności od Ciebie: %s." % other
		"preachers_sent": return "Obcy kaznodzieje na Twojej ziemi: %s (wysyła: %s)." % [province, other]
		"preachers_suppressed": return "Twoi kaznodzieje wypędzeni: %s (właściciel: %s)." % [province, other]
	return _scholar_text(event, other)

static func _scholar_text(event: Dictionary, target: String) -> String:
	if event["kind"] == "scholar_returned":
		return "Uczeni wrócili z ideą: %s. Decyzja czeka w zakładce Wiara." % target
	return "Uczeni wrócili bez idei: %s." % target

static func _world_text(event: Dictionary, state: Node) -> String:
	var from_name := _religion(event["from_id"], state)
	var to_name := _religion(event["to_id"], state)
	match event["kind"]:
		"war_declared": return "Nowa wojna: %s → %s." % [from_name, to_name]
		"annexed": return "Aneksja, %s: %s → %s." % [_province(event, state), from_name, to_name]
		"converted": return "Nawrócenie, %s: %s → %s." % [_province(event, state), from_name, to_name]
	return "Schizma, %s. Nowa religia: %s.%s" % [from_name, to_name, _seceded(event["to_id"], state)]

static func _seceded(child_id: String, state: Node) -> String:
	var ids: Array = state.province_graph.provinces_with_owner(child_id).map(
		func(p: Province) -> String: return p.id)
	return "" if ids.is_empty() else " Jej prowincje: %s." % UIConstants.province_names(ids, state)

static func _religion(id: String, state: Node) -> String:
	return state.get_religion(id).display_name

static func _province(event: Dictionary, state: Node) -> String:
	return "" if event["province_id"] == "" else UIConstants.province_names([event["province_id"]], state)
```

Nowy plik `scripts/ui/dialogs/TurnSummaryDialog.gd`:

```gdscript
class_name TurnSummaryDialog
extends Control

signal closed

@onready var _title: Label = %TitleLabel
@onready var _own: Label = %OwnLabel
@onready var _world_box: VBoxContainer = %WorldBox
@onready var _world: Label = %WorldLabel
@onready var _close_btn: Button = %CloseButton

func _ready() -> void:
	%BackgroundDim.color = UIConstants.COLOR_MODAL_DIM
	_close_btn.pressed.connect(func() -> void: emit_signal("closed"))

# Po dodaniu do drzewa; summary z TurnSummary.build, turn = tura, która się skończyła.
func show_summary(summary: Dictionary, turn: int) -> void:
	_title.text = "Podsumowanie tury %d" % turn
	_own.text = "\n".join(summary["own"])
	_own.visible = not summary["own"].is_empty()
	_world.text = "\n".join(summary["world"])
	_world_box.visible = not summary["world"].is_empty()

func focus_close_button() -> void:
	_close_btn.grab_focus()
```

Nowy plik `scenes/ui/dialogs/TurnSummaryDialog.tscn`:

```
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/ui/dialogs/TurnSummaryDialog.gd" id="1"]

[node name="TurnSummaryDialog" type="Control"]
script = ExtResource("1")
anchor_right = 1.0
anchor_bottom = 1.0

[node name="BackgroundDim" type="ColorRect" parent="."]
unique_name_in_owner = true
anchor_right = 1.0
anchor_bottom = 1.0

[node name="Center" type="CenterContainer" parent="."]
anchor_right = 1.0
anchor_bottom = 1.0

[node name="Panel" type="PanelContainer" parent="Center"]
custom_minimum_size = Vector2(640, 420)

[node name="Box" type="VBoxContainer" parent="Center/Panel"]

[node name="TitleLabel" type="Label" parent="Center/Panel/Box"]
unique_name_in_owner = true
theme_type_variation = &"Heading"

[node name="Scroll" type="ScrollContainer" parent="Center/Panel/Box"]
size_flags_vertical = 3
horizontal_scroll_mode = 0

[node name="Lists" type="VBoxContainer" parent="Center/Panel/Box/Scroll"]
size_flags_horizontal = 3

[node name="OwnLabel" type="Label" parent="Center/Panel/Box/Scroll/Lists"]
unique_name_in_owner = true
autowrap_mode = 3

[node name="WorldBox" type="VBoxContainer" parent="Center/Panel/Box/Scroll/Lists"]
unique_name_in_owner = true

[node name="Separator" type="HSeparator" parent="Center/Panel/Box/Scroll/Lists/WorldBox"]

[node name="WorldTitle" type="Label" parent="Center/Panel/Box/Scroll/Lists/WorldBox"]
text = "Na świecie:"

[node name="WorldLabel" type="Label" parent="Center/Panel/Box/Scroll/Lists/WorldBox"]
unique_name_in_owner = true
autowrap_mode = 3
theme_type_variation = &"Caption"

[node name="CloseButton" type="Button" parent="Center/Panel/Box"]
unique_name_in_owner = true
text = "Dalej"
theme_type_variation = &"PrimaryButton"
```

`scripts/ui/MainShell.gd`:

```diff
 const WarDecisionDialogScene := preload("res://scenes/ui/dialogs/WarDecisionDialog.tscn")
+const TurnSummaryDialogScene := preload("res://scenes/ui/dialogs/TurnSummaryDialog.tscn")
```

```diff
 var _war_dialog: WarDecisionDialog = null
+var _summary_dialog: TurnSummaryDialog = null
+var _pending_summary: Dictionary = {}	# czeka, aż gracz rozstrzygnie decyzje wojenne
 var _click_blocker: Control = null
```

```diff
-# Jedna decyzja naraz; End Turn wraca dopiero po ostatniej (spec 23).
+# Jedna decyzja naraz, potem podsumowanie tury; End Turn wraca dopiero po nich (spec 23).
 func _refresh_war_decision() -> void:
```

```diff
 	if closed:
 		_close_war_dialog()
+		_close_summary_dialog()
+		_pending_summary = {}
 	elif _war_dialog == null:
 		_show_next_war_decision(player)
-	_header.set_end_turn_enabled(state.game_outcome == null and _war_dialog == null)
+		if _war_dialog == null and not _pending_summary.is_empty():
+			_open_summary_dialog()
+	_header.set_end_turn_enabled(state.game_outcome == null and _war_dialog == null and _summary_dialog == null)
 	_update_keyboard_lock()
```

```diff
 	var modal: Control = _active_dialog if _active_dialog != null else _war_dialog
+	if modal == null:
+		modal = _summary_dialog
```

```diff
 	if _active_dialog != null:
 		_active_dialog.focus_default_button()
-	else:
+	elif _war_dialog != null:
 		_war_dialog.focus_first_option()
+	else:
+		_summary_dialog.focus_close_button()
```

Po `_on_war_decision_resolved`:

```gdscript
func _open_summary_dialog() -> void:
	_summary_dialog = TurnSummaryDialogScene.instantiate()
	add_child(_summary_dialog)
	_summary_dialog.show_summary(_pending_summary, state.current_turn - 1)
	_summary_dialog.closed.connect(_on_summary_closed)
	_pending_summary = {}

func _close_summary_dialog() -> void:
	if _summary_dialog != null:
		_summary_dialog.queue_free()
		_summary_dialog = null

func _on_summary_closed() -> void:
	_close_summary_dialog()
	refresh()
	_block_input_briefly()
```

```diff
 func _on_turn_ended() -> void:
+	_pending_summary = TurnSummary.build(state)
 	refresh()
 	# Pod otwartym okienkiem nie da się zakończyć tury, więc każde tutaj jest nowe.
-	if _war_dialog != null or _active_dialog != null:
+	if _war_dialog != null or _active_dialog != null or _summary_dialog != null:
 		_block_input_briefly()
```

- [ ] **Step 4:** `godot --headless --path . --import`, potem `TEST` — PASS, 82 / 1156 (wyliczone).
- [ ] **Step 5:** `git add scripts/ui/TurnSummary.gd scripts/ui/TurnSummary.gd.uid scripts/ui/dialogs/TurnSummaryDialog.gd scripts/ui/dialogs/TurnSummaryDialog.gd.uid scenes/ui/dialogs/TurnSummaryDialog.tscn scripts/ui/MainShell.gd tests/ui/test_turn_summary.gd tests/ui/test_turn_summary.gd.uid`, commit `feat: podsumowanie tury (spec 23)`.

## Chunk 4: okno, pomiar i dokumentacja

### Task 12: prawdziwe okno, pomiar po zmianach, dokumentacja

**Files:**
- Modify: `docs/superpowers/specs/23-playable-core-design.md`, `CLAUDE.md`

- [ ] **Step 1:** `TEST` 5 razy — PASS za każdym razem. Zapisz faktyczną liczbę skryptów i testów.
- [ ] **Step 2: skrypt okna.** Zapisz jako `/tmp/s5a-window.gd`:

```gdscript
extends SceneTree

# Prawdziwe okno, etap 5a. Argumenty po "--": KATALOG_ZRZUTÓW preach | defend.
var out := ""
var scenario := ""
var gs: Node
var shell: Node
var failures := 0
var finished := false
var summaries := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	scenario = args[1]
	_run()

func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > 400000:
		print("WATCHDOG")
		quit(3)
	return false

func _run() -> void:
	match scenario:
		"preach":
			await _start("western_christianity")
			await _preach()
		"defend":
			await _start("eastern_christianity")
			await _defend()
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
	var what := String(button.name)
	var hit := [false]
	button.pressed.connect(func() -> void: hit[0] = true, CONNECT_ONE_SHOT)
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
		_expect(false, "klik w %s" % what)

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
	_expect(gs.relations.size() >= 21, "relacje startowe wczytane")

func _in_window(control: Control, what: String) -> void:
	_expect(control.is_visible_in_tree() and root.get_visible_rect().encloses(control.get_global_rect()), what)

func _tab(node_name: String) -> void:
	await _click(shell.get_node("%TabBar").get_node(node_name))

func _select(province_id: String) -> void:
	await _click(shell.get_node("%MapTab").get_node("%MapView").get_node_for_id(province_id).get_node("%ClickArea"))

func _panel(section: String) -> Node:
	return shell.get_node("%MapTab").get_node("%DetailPanel").get_node(section)

# Zamyka kliknięciami wszystko, co otworzyła tura: najpierw decyzje wojenne, potem podsumowanie.
func _close_dialogs() -> void:
	for i in 10:
		await create_timer(0.5).timeout	# krótka blokada kliknięć
		if _is_closed():
			return
		if shell._war_dialog != null:
			await _click(shell._war_dialog.get_node("%OptionsBox").get_child(-1))
		elif shell._summary_dialog != null:
			summaries += 1
			print("--- podsumowanie, tura ", gs.current_turn - 1)
			print(shell._summary_dialog.get_node("%OwnLabel").text)
			print(shell._summary_dialog.get_node("%WorldLabel").text)
			_in_window(shell._summary_dialog.get_node("%CloseButton"), "przycisk podsumowania w oknie")
			if summaries <= 3:
				await _shot("summary-%d" % summaries)
			await _click(shell._summary_dialog.get_node("%CloseButton"))
		else:
			return

# Koniec partii, klęska gracza albo ich okienko: dalsze klikanie nie ma sensu.
func _is_closed() -> bool:
	return gs.is_game_over() or gs.get_player_religion().defeated_at_turn != -1 or shell._active_dialog != null

# false = partia się skończyła, scenariusz ma się przerwać.
func _end_turn() -> bool:
	var turn: int = gs.current_turn
	await _click(shell.get_node("%Header").get_node("%EndTurnButton"))
	_expect(gs.current_turn == turn + 1, "tura %d" % (turn + 1))
	await _close_dialogs()
	if _is_closed():
		_expect(false, "partia skończona w turze %d, klęska gracza: %s" % [
			gs.current_turn, gs.get_player_religion().defeated_reason])
		await _shot("closed")
		return false
	return true

# Lista casus belli Kartaginy: czy ostrzega i czy mieści się w oknie.
func _check_war_list(warns: bool, shot: String) -> void:
	await _click(_panel("%Actions").get_node("%WarButton"))
	var picker: Control = _panel("%Actions").get_node("%CBPicker")
	_in_window(picker, "lista casus belli w oknie")
	_expect(picker.get_node("%WarningLabel").visible == warns, "ostrzeżenie na liście: %s" % warns)
	await _shot(shot)
	await _click(picker.get_node("%CancelButton"))
	await create_timer(0.5).timeout	# blokada po zamknięciu listy

func _preach() -> void:
	await _tab("%WorldButton")
	await _shot("1-starting-relations")
	await _tab("%MapButton")
	await _select("karthago")
	await _check_war_list(true, "2-war-list-warning")
	var button: Button = _panel("%Actions").get_node("%PreachButton")
	var info: Label = _panel("%Actions").get_node("%PreachInfoLabel")
	print(info.text)
	_expect(info.text.contains("ochronę początkową"), "ostrzeżenie przy kaznodziejach")
	await _reveal(info)
	_in_window(button, "przycisk kaznodziejów w oknie")
	_in_window(info, "ostrzeżenie przy kaznodziejach w oknie")
	await _shot("2-available")
	var prestige: int = gs.get_player_religion().prestige
	await _click(button)
	_expect(gs.get_player_religion().prestige == prestige - PreacherManager.PRESTIGE_COST, "koszt 20")
	_expect(button.disabled, "druga misja zablokowana")
	await _shot("3-in-transit")
	await _check_war_list(false, "3-war-list-no-warning")
	if not await _end_turn():
		return
	# Zaatakowany wschód może już odpowiedzieć własną misją, więc nie liczymy wszystkich.
	_expect(PreacherManager.new().mission_of(gs, "western_christianity", "karthago") != null, "misja trwa")
	# STAN WYMUSZONY: presja tuż przed nawróceniem i obrońca bez prestiżu. Resztę robi tura.
	var karthago: Province = gs.province_graph.get_province("karthago")
	karthago.pressure["western_christianity"] = 100.0
	karthago.conversion_turns["western_christianity"] = PreacherManager.CONVERSION_TURNS - 1
	gs.get_religion("eastern_christianity").prestige = 0
	if not await _end_turn():
		return
	_expect(karthago.owner == "western_christianity", "Kartagina nawrócona")
	_expect(summaries > 0, "podsumowanie pokazane")
	await _shot("4-converted")
	finished = true

# Bez wymuszania stanu: NPC same wysyłają kaznodziejów po 20 turach.
func _defend() -> void:
	await _tab("%MapButton")
	var pm := PreacherManager.new()
	while gs.current_turn < 60 and pm.warnings(gs, gs.get_player_religion()).is_empty():
		if not await _end_turn():
			return
	var warnings := pm.warnings(gs, gs.get_player_religion())
	_expect(not warnings.is_empty(), "zagrożenie w turze %d" % gs.current_turn)
	if warnings.is_empty():
		return
	var province: Province = warnings[0]
	_expect(shell.get_node("%TabBar").get_node("%MapButton").text.ends_with("(%d)" % warnings.size()), "liczba na zakładce")
	await _select(province.id)
	print(_panel("%Defense").get_node("%InfoLabel").text)
	for node_name: String in ["%SuppressButton", "%DialogButton"]:
		_in_window(_panel("%Defense").get_node(node_name), node_name + " w oknie")
	await _shot("1-warning")
	var threat := pm.top_threat(gs, province)
	var before := province.get_pressure(threat)
	await _click(_panel("%Defense").get_node("%SuppressButton"))
	_expect(is_equal_approx(province.get_pressure(threat), before - PreacherManager.SUPPRESS_PRESSURE), "presja −25")
	_expect(pm.mission_of(gs, threat, province.id) == null, "misja przerwana")
	await _shot("2-suppressed")
	if not await _end_turn():
		return
	finished = true
```

- [ ] **Step 3: okno.** Uruchom kolejno w tle, z wyjściem do pliku, **bez** `--headless`:
  - `godot --path . -s /tmp/s5a-window.gd -- "$PWD/cmux-assets/spec-23-stage-5a" preach`
  - `godot --path . -s /tmp/s5a-window.gd -- "$PWD/cmux-assets/spec-23-stage-5a" defend`

  Oczekiwane: `okno=[P: (0.0, 0.0), S: (1280.0, 720.0)]`, `KONIEC … doszedł=true błędy=0`, brak `SCRIPT ERROR` i `WATCHDOG`. Skryptu nie uruchamiano; przy błędzie najpierw sprawdź sam skrypt.

  Obejrzyj wszystkie zrzuty. Sprawdź: teksty po polsku i nieucięte, brak ID w rodzaju `western_christianity`, oba przyciski misji (misjonarz i kaznodzieje) da się odróżnić, ostrzeżenie o utracie ochrony całe i czytelne w obu miejscach (`2-available`, `2-war-list-warning`) i nieobecne po wysłaniu (`3-war-list-no-warning`), licznik na „Mapa”, podsumowanie czytelne. Oceń z wydruku, jak często okienko przerywa grę; jeśli w większości tur, zgłoś to. Błąd wyglądu naprawiaj osobnym cyklem test → poprawka → commit. Zrzutów nie commituj.
- [ ] **Step 4: pomiar po zmianach.** `godot --headless --path . -s /tmp/s5a-measure.gd > /tmp/s5a-measure-after.log 2>&1`, potem porównaj z `/tmp/s5a-measure-before.log`. **Tylko raport, bez strojenia.** Odpowiedz na pytania:
  1. Czy któraś z 70 biernych partii kończy się przed turą 40. Jeśli tak, zgłoś to na początku raportu i nie zamykaj etapu.
  2. Wyniki i tury końca przed i po, dla 7 religii.
  3. Nawrócenia: ile, od której tury, kto traci. Ile zdobywa bot `preach` (prototyp: prowincja w 60 z 70 partii).
  4. Pierwsze wojny (prototyp: tury 32–71 w biernych partiach). Przy bocie `preach` także przed turą 21: islam odpada w 8 z 10 partii, zwykle w turach 20–25.
  5. Prestiż w turze 41 przed i po: czy NPC wydają wszystko na misje i tłumienie.
- [ ] **Step 5: spec.** W „Etap 5a” przed „### Poza zakresem” wstaw `### Pomiar po wdrożeniu` z tabelą przed/po (10 ziaren na wiersz) i `### Decyzje otwarte` z rozstrzygnięciem 4 i skutkiem dla islamu z 16, jeśli nadal aktualne. Potwierdzone rozstrzygnięcia są już w specu; popraw tylko to, co wyszło inaczej. W „Uwagi z wdrożenia etapów 1–2” oznacz jako załatwione: presję religii spoza gry i prognozę schizmy.
- [ ] **Step 6: `CLAUDE.md`.** Liczbę w `# Full suite (currently … tests)` zmień na faktyczną ze Stepu 1. W opisie `TurnManager.process_turn` po „schisms” dopisz „→ preachers (missions, pressure decay, NPC defence, conversion)”, a po „NPC scholar dispatch” dopisz „→ NPC preacher dispatch”. Na końcu akapitu „Spec 23” dopisz:

  > Etap 5a: `PreacherManager` trzyma reguły kaznodziejów, nawrócenia i obrony, wspólne dla gracza i NPC (`block_reason`, `react_block_reason`). Rozliczenie idzie po schizmach, żeby prognoza `will_split_next_turn` była prawdziwa. Właściciela prowincji w trakcie gry zmienia tylko `Province.change_owner`. Relacje startowe wczytuje `RelationLoader` ze `StartMenu`; `GameState.initialize` ich nie tworzy. Przez `TurnManager.NPC_GRACE_TURNS` tur NPC nie zaczynają wojen ani misji; religia zaatakowana przez gracza (`GameState.provoked_by_player`) może, ale tylko przeciw niemu. NPC broni zagrożonej prowincji z szansą `AIManager.AI_REACT_CHANCE` na turę. Nowe zdarzenie w podsumowaniu tury: `GameState.record_event` plus tekst w `TurnSummary`.
- [ ] **Step 7:** `TEST` — PASS, liczba jak w Stepie 1. `git add CLAUDE.md docs/superpowers/specs/23-playable-core-design.md`, commit `docs: etap 5a w specu i CLAUDE.md (spec 23)`.
- [ ] **Step 8:** zgłoś użytkownikowi ścieżki zrzutów, faktyczną liczbę testów, wyniki pomiaru, odstępstwa od planu i decyzje otwarte.
