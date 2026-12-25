# Etap 4: uczeni i idee — plan wdrożenia

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Gracz wysyła uczonych z zakładki Wiara, a idee od uczonych i misjonarzy przyjmuje albo odrzuca w skrzynce.

**Architecture:** `DoctrineManager` trzyma całą logikę (prognoza, bramka wysyłania, decyzja, podgląd dla frakcji), `TurnManager` dostarcza idee jedną drogą według odbiorcy, a UI tylko czyta stan i woła managera.

**Tech Stack:** Godot 4.8, GDScript 2.0, GUT.

**Spec:** `docs/superpowers/specs/23-playable-core-design.md`, „Etap 4: uczeni i idee”.

## Zasady

- Identyfikatory w kodzie po angielsku, teksty UI i komentarze po polsku z pełnymi znakami. Wcięcia tabulatorami. Węzły przez `%Name`. Sygnały przez `emit_signal("nazwa")`.
- Bloki `diff` są względem stanu po poprzednim zadaniu: `-` usuń, `+` dodaj, reszta to kontekst. Blok „nowy plik” to cała treść.
- Komenda testów (poniżej `TEST`), około 25 s, z katalogu repo:
  `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`
- Po dodaniu nowego pliku `.gd` uruchom `godot --headless --path . --import` i commituj też jego `.uid`.
- Plik testów, który się nie parsuje, GUT po cichu pomija i kończy z „All tests passed!”. Zawsze porównuj liczbę skryptów i testów.
- **Stan wyjściowy (sprawdzony uruchomieniem): 74 skrypty / 1062 testy, PASS.**
- **Liczby po zadaniach są WYLICZONE, nie sprawdzone.** Kodu gry z tego planu nikt nie uruchamiał:

| Po zadaniu | Skrypty | Testy |
|---|---|---|
| 1 | 75 | 1064 (+2) |
| 2 | 75 | 1067 (+3) |
| 3 | 75 | 1072 (+5) |
| 4 | 75 | 1078 (+6) |
| 5 | 75 | 1080 (+2) |
| 6 | 76 | 1086 (+6) |
| 7 | 77 | 1097 (+11) |
| 8 | 77 | 1099 (+2) |

- Gdy test nie przechodzi, najpierw sprawdź, czy błąd nie jest w teście z planu. Popraw go bez osłabiania asercji i zgłoś różnicę.
- `tests/engine/test_full_game.gd` ma przechodzić **bez zmian** po każdym zadaniu. Jeśli padnie, zatrzymaj się i zgłoś; nie zmieniaj ani testu, ani progów.
- Nie commituj `cmux-assets/` ani `.gitignore`: nigdy `git add -A`, pliki dodawaj po nazwie.
- Skrypty pomiarowe i okna trzymaj w `/tmp`, uruchamiaj w tle z wyjściem do pliku.
- Do commitów dodawaj linię `Co-Authored-By` według instrukcji sesji, która je tworzy.
- Poza zakresem: strojenie balansu, limit misjonarzy, nowe zachowania AI, usterki przycisku misjonarzy w zakładce Świat, sobory i edykty.

## Stan silnika, na którym opiera się plan (sprawdzony w kodzie)

- `generate_idea(a, b)` przesuwa `a` w stronę `b`. U uczonych `a` to wysyłający, więc kierunek jest dobry, ale `from_religion_id` wskazuje odbiorcę zamiast źródła.
- **Pułapka:** w słowniku misji uczonych `from_religion_id` to wysyłający, czyli *odbiorca* idei. W `Idea` to samo pole to *źródło*. Kluczy słownika nie zmieniamy.
- U misjonarzy wywołanie `(source_id, target_id)` daje deltę o złym znaku dla celu misji. Testy tego nie widzą, bo porównują `absf(delta)`.
- `send_missionaries` tworzy dwie misje, najpierw gracz → NPC. Gdyby idee powstawały i były rozstrzygane po kolei, NPC przesunąłby się przed policzeniem idei gracza: przy różnicy 12 zostałoby 8,4, czyli poniżej progu, i gracz nie dostałby nic. Dlatego najpierw powstają obie idee.
- Decyzja NPC zależy od znaku delty, nie od wielkości. Mnożnik Dogmatyzmu musi więc zadziałać przed `accept_idea`, ale samej decyzji nie zmienia.
- Do uczonych mnożnik Dogmatyzmu dziś się nie stosuje i tak zostaje.
- `absorbed_idea_sources` czytają tylko `manichaeism_illumination` i `buddhism_middle_way`. Tych religii nie ma w grze, więc wpis źródła u uczonych nie zmienia dziś żadnej partii.
- Pokonany gracz dostaje dziś idee, bo klęskę sprawdza tylko gałąź NPC.
- Koszt uczonych NPC (prototyp poza repo, 70 partii po 100 tur): żadna partia się nie rozstrzyga i nikt nie zaczyna hegemonii, tak samo jak bez kosztu.

### Testy utrwalające stare znaczenie

| Test | Co utrwala | Zmiana |
|---|---|---|
| `test_doctrine_manager.gd::test_idea_has_correct_fields` | `description` | Task 1: `recipient_id` zamiast opisu |
| `test_doctrine_manager.gd::test_generate_idea_returns_idea_when_axes_differ` | `from_religion_id` = pierwszy argument | Task 1: odbiorca i źródło osobno |
| `test_diplomacy_manager.gd::test_missionary_returns_after_three_turns_spawns_ideas` | obie idee w `pending_ideas` | Task 2: jedna, dla gracza |
| `test_diplomacy_manager.gd::test_missionary_dogmatyzm_reduces_idea_delta` | obie idee w `pending_ideas`, znak ukryty w `absf` | Task 2: idea NPC rozstrzygnięta, znaki jawne |
| `test_diplomacy_manager.gd::test_integration_council_missionaries_coalition_lifecycle` | 2 idee w `pending_ideas` | Task 2: jedna |
| `test_turn_manager.gd::test_holy_site_owner_gains_prestige` | uczeni NPC za darmo, losowe AI | Task 3: AI bez uczonych, inaczej test pada w około 15% przebiegów |

`test_doctrine_manager_idea_sources.gd` i `test_ai_manager.gd` tworzą idee ręcznie, z `from_religion_id` jako źródłem, więc zostają bez zmian.

## Pliki

| Plik | Odpowiedzialność po zmianie |
|---|---|
| `scripts/engine/Idea.gd` | odbiorca, źródło, zmiana osi, ostatnia tura na decyzję; bez tekstu dla gracza |
| `scripts/engine/DoctrineManager.gd` | prognoza i tworzenie idei, bramka i koszt uczonych, decyzje gracza, podgląd dowolnej delty |
| `scripts/engine/TurnManager.gd` | powroty misji, jedna droga dostarczania, wygasanie |
| `scripts/engine/GameState.gd` | `fruitless_returns`: powroty bez idei czekające na zamknięcie |
| `scripts/ui/faith/ScholarPanel.gd` + scena (nowe) | wybór celu, prognoza, wyprawa w drodze |
| `scripts/ui/faith/IdeaCard.gd`, `IdeaInbox.gd` + sceny (nowe) | karta idei; skrzynka i komunikaty o powrocie bez idei |
| `scripts/ui/faith/FaithTab.gd` + scena, `scripts/ui/MainShell.gd` | podpięcie, przewinięcie do nowej idei, krótka blokada kliknięć po decyzji |
| `scripts/ui/TabBar.gd` | kropka i liczba na przycisku „Wiara” |
| `scripts/ui/UIConstants.gd` | opis zmiany osi polską nazwą bieguna |

---

## Chunk 1: silnik

### Task 0: pomiar przed zmianami

Musi być pierwszy, bo później nie ma już starego kodu.

- [ ] **Step 1:** `git status --short` — tylko nieśledzone `cmux-assets/`. `TEST` — 74 / 1062, PASS.
- [ ] **Step 2: skrypt.** Zapisz jako `/tmp/s4-measure.gd` (sprawdzony uruchomieniem na kodzie przed zmianami, 16 s; gałęzi z uczonymi nikt jeszcze nie uruchamiał):

```gdscript
extends SceneTree

# Pomiar etapu 4. Ten sam plik działa na kodzie przed zmianami i po nich:
# nowe funkcje woła przez call(), a tryby z uczonymi pomija, gdy ich nie ma.
const PLAYABLE: Array[String] = ["islam", "western_christianity", "eastern_christianity",
	"zoroastrianism", "coptic_christianity", "arabian_paganism", "slavic_paganism"]
const SEEDS := 10
# Osie wymagane do zwycięstwa: [próg, kierunek].
const GOALS: Dictionary = {
	"arabian_paganism": {
		"A": [VictoryManager.ARABIAN_AXIS_A_REQUIRED, 1], "B": [VictoryManager.ARABIAN_AXIS_B_REQUIRED, 1],
		"C": [VictoryManager.ARABIAN_AXIS_C_MAX, -1], "D": [VictoryManager.ARABIAN_AXIS_D_REQUIRED, 1]},
	"coptic_christianity": {"D": [VictoryManager.COPTIC_AXIS_D_REQUIRED, 1]},
	"slavic_paganism": {"A": [VictoryManager.SLAVIC_AXIS_A_MAX, -1], "B": [VictoryManager.SLAVIC_AXIS_B_MAX, -1]},
}

var dm := DoctrineManager.new()

func _initialize() -> void:
	var has_scholars: bool = dm.has_method("scholar_block_reason")
	print("uczeni gracza: ", has_scholars)
	for player_id: String in PLAYABLE:
		_series(player_id, "passive")
	for player_id: String in GOALS:
		_series(player_id, "doctrine")
		if has_scholars:
			_series(player_id, "scholars")
			_series(player_id, "both")
	if has_scholars:
		_stack()
	quit()

func _new_game(player_id: String) -> Node:
	var gs: Node = load("res://scripts/engine/GameState.gd").new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	return gs

func _shortfall(religion: Religion, axis: String, value: float) -> float:
	var goals: Dictionary = GOALS.get(religion.id, {})
	if not goals.has(axis):
		return 0.0
	return maxf(0.0, (goals[axis][0] - value) * goals[axis][1])

func _axes_met(religion: Religion) -> bool:
	for axis: String in GOALS.get(religion.id, {}):
		if _shortfall(religion, axis, religion.get_axis(axis)) > 0.0:
			return false
	return true

func _gain(religion: Religion, idea: Idea) -> float:
	var value := religion.get_axis(idea.axis)
	return _shortfall(religion, idea.axis, value) - _shortfall(religion, idea.axis, value + idea.delta)

func _scholars(gs: Node, player: Religion) -> void:
	for idea: Idea in gs.pending_ideas.duplicate():
		dm.call("decide_idea", gs, idea, _gain(player, idea) > 0.0)
	var best := ""
	var best_gain := 0.0
	for other: Religion in gs.all_religions():
		if other == player or other.defeated_at_turn != -1:
			continue
		var idea := dm.generate_idea(player.id, other.id, gs)
		if idea != null and _gain(player, idea) > best_gain:
			best = other.id
			best_gain = _gain(player, idea)
	if best != "":
		dm.call("dispatch_scholar", gs, player.id, best)

func _doctrine(gs: Node, player: Religion) -> void:
	var worst := ""
	var missing := 0.0
	for axis: String in GOALS.get(player.id, {}):
		var left := _shortfall(player, axis, player.get_axis(axis))
		if left > missing:
			worst = axis
			missing = left
	if worst == "":
		return
	var kind := DoctrineManager.ACTION_COUNCIL if missing > DoctrineManager.EDICT_MAX_DELTA else DoctrineManager.ACTION_EDICT
	dm.perform(gs, player, kind, worst, GOALS[player.id][worst][1])

func _series(player_id: String, mode: String) -> void:
	var results := {}
	var met_turns: Array[int] = []
	var hegemony := 0
	var prestige := {}
	var final_axes := {}
	for seed_value in range(1, SEEDS + 1):
		seed(seed_value)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var gs := _new_game(player_id)
		var tm := TurnManager.new()
		tm.set_ai_override(AIManager.new(rng))
		var player: Religion = gs.get_player_religion()
		var met := -1
		while not gs.is_game_over() and player.defeated_at_turn == -1:
			if mode != "passive":
				var tense := player.most_tense_faction()
				if tense != null and tense.tension > 40.0:
					SchismManager.new().respond(gs, player, tense, "concession")
			if mode in ["scholars", "both"]:
				_scholars(gs, player)
			if mode in ["doctrine", "both"]:
				_doctrine(gs, player)
			if met == -1 and GOALS.has(player_id) and _axes_met(player):
				met = gs.current_turn
			tm.process_turn(gs)
			for id: String in gs.victory_progress:
				hegemony = maxi(hegemony, gs.victory_progress[id].get("prestige_hegemony_turns", 0))
			if gs.current_turn == 101:
				for religion: Religion in gs.all_religions():
					prestige[religion.id] = prestige.get(religion.id, 0) + religion.prestige
					if GOALS.has(religion.id) and _axes_met(religion):
						final_axes[religion.id] = final_axes.get(religion.id, 0) + 1
		var result: String = "porażka %s" % player.defeated_reason if gs.game_outcome == null \
				else "%s/%s" % [gs.game_outcome.winner_id, gs.game_outcome.reason]
		result += "@%d" % gs.current_turn
		results[result] = results.get(result, 0) + 1
		met_turns.append(met)
		gs.free()
	print("%s | %s | %s | osie od tury %s | hegemonia max %d" % [mode, player_id, results, met_turns, hegemony])
	print("    suma prestiżu w turze 101 (%d ziaren): %s | osie spełnione w turze 101: %s" % [SEEDS, prestige, final_axes])

# Największe przesunięcie jednej osi w jednej turze bez misjonarzy: dwie idee i sobór.
func _stack() -> void:
	for player_id: String in PLAYABLE:
		for target_id: String in PLAYABLE:
			if player_id == target_id:
				continue
			var gs := _new_game(player_id)
			var tm := TurnManager.new()
			tm.set_ai_override(Quiet.new())
			var player: Religion = gs.get_player_religion()
			for i in 6:
				dm.call("dispatch_scholar", gs, player_id, target_id)
				tm.process_turn(gs)
			var before := player.axes.duplicate()
			var ideas: Array = gs.pending_ideas.duplicate()
			for idea: Idea in ideas:
				dm.call("decide_idea", gs, idea, true)
			if not ideas.is_empty():
				dm.perform(gs, player, DoctrineManager.ACTION_COUNCIL, ideas[0].axis, 1 if ideas[0].delta > 0.0 else -1)
				print("kumulacja | %s -> %s | idee %d | oś %s o %.1f" % [player_id, target_id, ideas.size(),
					ideas[0].axis, player.get_axis(ideas[0].axis) - float(before[ideas[0].axis])])
			gs.free()

class Quiet extends AIManager:
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false
	func should_declare_war(_attacker: Religion, _defender: Religion, _state: Node) -> bool:
		return false
```

- [ ] **Step 3:** `godot --headless --path . -s /tmp/s4-measure.gd > /tmp/s4-measure-before.log 2>&1`. Zachowaj log do Tasku 9. Wynik zmierzony podczas pisania planu (10 ziaren na wiersz):
  - bierne partie wszystkich 7 religii: limit 200 tur, wygrywa chrześcijaństwo wschodnie, 70/70; hegemonii nikt nie zaczyna;
  - `doctrine`, religie arabskie: 10/10 limit tur, osie islamskie nigdy niespełnione, dwie schizmy;
  - `doctrine`, Koptowie: oś D spełniona od tury 2; Słowianie: osie spełnione od startu;
  - średni prestiż NPC w turze 101 (gracz: islam): zachodnie 755, wschodnie 981, zoroastryzm 611, Koptowie 322, arabskie 312, Słowianie 417.

  Gdy wynik jest inny, zgłoś to przed Taskiem 1.

### Task 1: odbiorca i źródło idei

Zmiana znaczenia argumentów i wywołanie u misjonarzy muszą wejść w jednym commicie.

**Files:**
- Modify: `scripts/engine/Idea.gd`, `scripts/engine/DoctrineManager.gd`, `scripts/engine/TurnManager.gd`
- Test: `tests/engine/test_ideas.gd` (nowy), `tests/engine/test_doctrine_manager.gd`

- [ ] **Step 1: testy.** `tests/engine/test_ideas.gd` (nowy plik):

```gdscript
extends GutTest

# Spec 23 etap 4: uczeni, misjonarze i idee.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const ISLAM := "islam"
const WEST := "western_christianity"

# Bez uczonych NPC i nowych wojen: osie zmieniają tylko badane idee.
class QuietAI extends AIManager:
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false
	func should_declare_war(_attacker: Religion, _defender: Religion, _state: Node) -> bool:
		return false

# Gracz: islam. Islam ma A 50, zachód A 80, pozostałe osie równe, więc idea dotyczy osi A.
func _game() -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(ISLAM, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	_set_a(gs.get_religion(ISLAM), 50.0)
	_set_a(gs.get_religion(WEST), 80.0)
	return gs

# baseline_axes idzie za osiami, żeby nowe osie nie podnosiły napięcia frakcji.
func _set_a(religion: Religion, a: float) -> void:
	religion.axes = {"A": a, "B": 50.0, "C": 50.0, "D": 50.0}
	religion.baseline_axes = religion.axes.duplicate()

# Jedna frakcja, więc wynik decyzji NPC jest pewny.
func _only_faction(religion: Religion, axis: String, direction: int) -> void:
	var faction := Faction.new()
	faction.id = "test"
	faction.influence = 1.0
	faction.axis_preferences = [{"axis": axis, "direction": direction}]
	religion.factions = [faction]

func _turns(gs: Node, count: int) -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(QuietAI.new())
	for i in count:
		tm.process_turn(gs)

func _send_missionaries(gs: Node) -> void:
	var dm := DiplomacyManager.new()
	dm.get_or_create_relation(gs, ISLAM, WEST).theological_trust = 40.0
	assert_true(dm.send_missionaries(gs, ISLAM, WEST))

func _ideas_for(gs: Node, religion_id: String) -> Array:
	return gs.pending_ideas.filter(func(idea: Idea) -> bool: return idea.recipient_id == religion_id)

func test_idea_moves_the_recipient_toward_the_source() -> void:
	var gs := _game()
	var dm := DoctrineManager.new()
	var idea := dm.generate_idea(ISLAM, WEST, gs)
	assert_eq(idea.recipient_id, ISLAM)
	assert_eq(idea.from_religion_id, WEST)
	assert_eq(idea.axis, "A")
	assert_almost_eq(idea.delta, 8.0, 0.001)
	var back := dm.generate_idea(WEST, ISLAM, gs)
	assert_eq(back.recipient_id, WEST)
	assert_eq(back.from_religion_id, ISLAM)
	assert_almost_eq(back.delta, -8.0, 0.001)

func test_missionary_idea_moves_the_player_toward_the_partner() -> void:
	var gs := _game()
	_send_missionaries(gs)
	_turns(gs, DiplomacyManager.MISSIONARIES_TURNS)
	var ideas := _ideas_for(gs, ISLAM)
	assert_eq(ideas.size(), 1)
	if ideas.size() == 1:
		assert_eq(ideas[0].from_religion_id, WEST)
		assert_almost_eq(ideas[0].delta, 8.0, 0.001)
```

W `tests/engine/test_doctrine_manager.gd`:

```diff
 func test_idea_has_correct_fields() -> void:
 	var idea := Idea.new()
+	idea.recipient_id = "western_christianity"
 	idea.from_religion_id = "islam"
 	idea.axis = "A"
 	idea.delta = 5.0
-	idea.description = "Nowa interpretacja"
+	assert_eq(idea.recipient_id, "western_christianity")
 	assert_eq(idea.from_religion_id, "islam")
 	assert_eq(idea.axis, "A")
 	assert_eq(idea.delta, 5.0)
-	assert_eq(idea.description, "Nowa interpretacja")
```

W `test_generate_idea_returns_idea_when_axes_differ`:

```diff
-	assert_eq(idea.from_religion_id, "islam")
+	assert_eq(idea.recipient_id, "islam")
+	assert_eq(idea.from_religion_id, "western_christianity")
```

- [ ] **Step 2:** `TEST` — `test_ideas.gd` i `test_doctrine_manager.gd` nie mają pola `recipient_id`: błąd parsowania albo FAIL. Liczba testów nie może wyjść 1064.
- [ ] **Step 3: implementacja.** `scripts/engine/Idea.gd` (cała treść):

```gdscript
class_name Idea
extends Resource

@export var recipient_id: String = ""		# kogo idea przesuwa i kto o niej decyduje
@export var from_religion_id: String = ""	# źródło, w którego stronę przesuwa się odbiorca
@export var axis: String = ""
@export var delta: float = 0.0
```

`scripts/engine/DoctrineManager.gd`, zastąp całą funkcję `generate_idea`:

```gdscript
# Idea przesuwa odbiorcę w stronę źródła na osi, na której różnią się najbardziej; null = za mała
# różnica. Tylko czyta stan, więc UI używa jej też jako prognozy.
func generate_idea(recipient_id: String, source_id: String, state: Node) -> Idea:
	var recipient: Religion = state.get_religion(recipient_id)
	var source: Religion = state.get_religion(source_id)
	if recipient == null or source == null:
		return null
	var best_axis := ""
	var best_diff := 0.0
	for axis: String in ["A", "B", "C", "D"]:
		var diff := source.get_axis(axis) - recipient.get_axis(axis)
		if absf(diff) > absf(best_diff):
			best_diff = diff
			best_axis = axis
	if absf(best_diff) < IDEA_MIN_AXIS_DIFF:
		return null
	var idea := Idea.new()
	idea.recipient_id = recipient_id
	idea.from_religion_id = source_id
	idea.axis = best_axis
	idea.delta = clampf(best_diff * IDEA_DELTA_FACTOR, -IDEA_MAX_DELTA, IDEA_MAX_DELTA)
	return idea
```

`scripts/engine/TurnManager.gd`, w `_process_missionaries`:

```diff
-		var idea := doctm.generate_idea(mission.source_id, mission.target_id, state)
+		var idea := doctm.generate_idea(mission.target_id, mission.source_id, state)
```

- [ ] **Step 4:** Szukaj `\.description` w `scripts/` i `tests/` (`ctx_search`): żadne trafienie nie może dotyczyć `Idea`. `godot --headless --path . --import`, `TEST` — PASS, 75 / 1064 (wyliczone).
- [ ] **Step 5:** `git add scripts/engine/Idea.gd scripts/engine/DoctrineManager.gd scripts/engine/TurnManager.gd tests/engine/test_ideas.gd tests/engine/test_ideas.gd.uid tests/engine/test_doctrine_manager.gd`, commit `feat: idea ma osobno odbiorcę i źródło (spec 23)`.

### Task 2: jedna droga dostarczania idei

**Files:**
- Modify: `scripts/engine/TurnManager.gd`
- Test: `tests/engine/test_ideas.gd`, `tests/engine/test_diplomacy_manager.gd`

- [ ] **Step 1: testy.** Na końcu `tests/engine/test_ideas.gd` dopisz:

```gdscript
func test_npc_rejects_a_missionary_idea_against_its_factions() -> void:
	var gs := _game()
	var west: Religion = gs.get_religion(WEST)
	_only_faction(west, "A", 1)
	_send_missionaries(gs)
	_turns(gs, DiplomacyManager.MISSIONARIES_TURNS)
	assert_eq(west.get_axis("A"), 80.0)
	assert_eq(west.absorbed_idea_sources.size(), 0)
	assert_eq(gs.pending_ideas.size(), 1, "w skrzynce tylko idea gracza")

func test_scholars_bring_the_npc_an_idea_from_the_visited_religion() -> void:
	var gs := _game()
	var west: Religion = gs.get_religion(WEST)
	_only_faction(west, "A", -1)
	gs.scholar_missions.append({"from_religion_id": WEST, "to_religion_id": ISLAM, "turns_remaining": 1})
	_turns(gs, 1)
	assert_almost_eq(west.get_axis("A"), 72.0, 0.001, "uczonych nie osłabia Dogmatyzm")
	assert_true(west.absorbed_idea_sources.has(ISLAM))
	assert_eq(gs.pending_ideas.size(), 0)

func test_defeated_recipient_gets_no_idea() -> void:
	for recipient_id: String in [ISLAM, WEST]:
		var gs := _game()
		var other_id: String = WEST if recipient_id == ISLAM else ISLAM
		var recipient: Religion = gs.get_religion(recipient_id)
		_only_faction(recipient, "A", 1 if recipient_id == ISLAM else -1)	# żywy NPC by przyjął
		recipient.defeated_at_turn = 1
		gs.scholar_missions.append({"from_religion_id": recipient_id, "to_religion_id": other_id, "turns_remaining": 1})
		var mission := MissionaryMission.new()
		mission.source_id = other_id
		mission.target_id = recipient_id
		mission.turns_remaining = 1
		gs.missionary_missions.append(mission)
		var before := recipient.get_axis("A")
		_turns(gs, 1)
		assert_eq(gs.pending_ideas.size(), 0, recipient_id)
		assert_eq(recipient.get_axis("A"), before, recipient_id)
```

W `tests/engine/test_diplomacy_manager.gd`, na końcu `test_missionary_returns_after_three_turns_spawns_ideas`:

```diff
-	# 2 idee powinny pojawić się w pending_ideas
-	assert_eq(gs.pending_ideas.size(), 2)
+	# W skrzynce jest tylko idea gracza; NPC rozstrzyga swoją od razu (spec 23 etap 4)
+	assert_eq(gs.pending_ideas.size(), 1)
+	assert_eq(gs.pending_ideas[0].recipient_id, "islam")
+	assert_eq(gs.pending_ideas[0].from_religion_id, "western_christianity")
```

Całą funkcję `test_missionary_dogmatyzm_reduces_idea_delta` zastąp:

```gdscript
# Obie idee powstają z tych samych osi: decyzja NPC nie może osłabić idei gracza.
func test_missionary_dogmatyzm_reduces_idea_delta() -> void:
	var gs := _make_state()
	var tm := TurnManagerScript.new()
	# Bez uczonych NPC, którzy mogliby zmienić osie w trakcie misji.
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	var src: Religion = gs.get_religion("islam")
	src.prestige = 30
	_pin_axes(src, 50.0, 50.0, 50.0, 50.0)
	var dst: Religion = gs.get_religion("western_christianity")
	_pin_axes(dst, 80.0, 50.0, 50.0, 50.0)	# Dogmatyzm 80 (>70)
	# Jedyna frakcja popiera spadek Dogmatyzmu, więc NPC przyjmie ideę.
	var mystics := Faction.new()
	mystics.id = "test_mystics"
	mystics.influence = 1.0
	mystics.axis_preferences = [{"axis": "A", "direction": -1}]
	dst.factions = [mystics]
	var dm := DiplomacyManager.new()
	dm.get_or_create_relation(gs, "islam", "western_christianity").theological_trust = 40.0
	dm.send_missionaries(gs, "islam", "western_christianity")
	for i in DiplomacyManager.MISSIONARIES_TURNS:
		tm.process_turn(gs)
	# Różnica 30 × 0,3 = 9, obcięte do 8; u odbiorcy z wysokim Dogmatyzmem połowa.
	assert_almost_eq(dst.get_axis("A"), 76.0, 0.001)
	assert_eq(gs.pending_ideas.size(), 1)
	if gs.pending_ideas.size() == 1:
		assert_eq(gs.pending_ideas[0].recipient_id, "islam")
		assert_almost_eq(gs.pending_ideas[0].delta, 8.0, 0.001, "z osi sprzed decyzji NPC, nie 7,8")
```

W `test_integration_council_missionaries_coalition_lifecycle`:

```diff
-	# 7b. 2 Idee zwrotne w pending_ideas (diff A=15 ≥ IDEA_MIN_AXIS_DIFF=10)
-	assert_eq(gs.pending_ideas.size(), 2, "2 idee powinny powstać z misjonarzy wymiennych")
+	# 7b. Idea gracza w pending_ideas (diff A=15 ≥ IDEA_MIN_AXIS_DIFF=10); NPC rozstrzyga swoją od razu
+	assert_eq(gs.pending_ideas.size(), 1, "idea od misjonarzy trafia do gracza")
```

- [ ] **Step 2:** `TEST` — 5 testów FAIL: trzy zmienione i dwa nowe. Trzeci nowy, `test_scholars_bring_…`, przechodzi od razu, bo ta ścieżka działa już po Tasku 1. W `test_defeated_…` padają oba przypadki.
- [ ] **Step 3: implementacja.** W `scripts/engine/TurnManager.gd` zastąp funkcje `_process_scholar_missions` i `_resolve_idea`:

```gdscript
func _process_scholar_missions(state: Node) -> void:
	var dm := DoctrineManager.new()
	var ai := _get_ai()
	var still_active: Array = []
	for mission: Dictionary in state.scholar_missions:
		mission["turns_remaining"] -= 1
		if mission["turns_remaining"] > 0:
			still_active.append(mission)
			continue
		# W misji from_religion_id to wysyłający, czyli odbiorca idei; źródłem jest cel wyprawy.
		var recipient_id: String = mission["from_religion_id"]
		var source_id: String = mission["to_religion_id"]
		_deliver_idea(dm.generate_idea(recipient_id, source_id, state), recipient_id, source_id, state, dm, ai)
	state.scholar_missions = still_active

# Jedna droga dla uczonych i misjonarzy: gracz decyduje w skrzynce, NPC od razu.
# idea == null oznacza powrót bez idei.
func _deliver_idea(idea: Idea, recipient_id: String, _source_id: String, state: Node, dm: DoctrineManager, ai: AIManager) -> void:
	var recipient: Religion = state.get_religion(recipient_id)
	if recipient == null or recipient.defeated_at_turn != -1:
		return
	if idea == null:
		return
	if recipient_id == state.player_religion_id:
		state.pending_ideas.append(idea)
	elif ai.decide_accept_idea(recipient, idea):
		dm.accept_idea(idea, recipient, state)
```

Zastąp całą funkcję `_process_missionaries`:

```gdscript
func _process_missionaries(state: Node) -> void:
	var doctm := DoctrineManager.new()
	var ai := _get_ai()
	var still_active: Array[MissionaryMission] = []
	var returns: Array[Dictionary] = []
	for mission: MissionaryMission in state.missionary_missions:
		mission.turns_remaining -= 1
		if mission.turns_remaining > 0:
			still_active.append(mission)
			continue
		# Spec 03 sek. 2 „Misjonarze Wymienni”: cel misji to odbiorca obcej idei; jego Dogmatyzm
		# zmniejsza skuteczność, a Ekskluzywizm generuje napięcie u własnej dominującej frakcji.
		# send_missionaries tworzy symetryczną parę misji, więc każda strona jest celem dokładnie raz.
		var target: Religion = state.get_religion(mission.target_id)
		var idea := doctm.generate_idea(mission.target_id, mission.source_id, state)
		if idea != null and target.get_axis("A") > DiplomacyManager.DOGMATYZM_RESISTANCE_THRESHOLD:
			idea.delta *= DiplomacyManager.DOGMATYZM_IDEA_DELTA_MULTIPLIER
		returns.append({"idea": idea, "recipient_id": mission.target_id, "source_id": mission.source_id})
		if target != null and target.get_axis("C") < DiplomacyManager.EKSKLUZYWIZM_FACTION_THRESHOLD:
			var dom := target.dominant_faction()
			if dom != null:
				dom.add_tension(DiplomacyManager.EKSKLUZYWIZM_FACTION_TENSION_BUMP)
	state.missionary_missions = still_active
	# Dopiero gdy powstały wszystkie idee: NPC przyjmuje swoją od razu, a to zmienia osie,
	# z których liczy się idea drugiej strony.
	for entry: Dictionary in returns:
		_deliver_idea(entry["idea"], entry["recipient_id"], entry["source_id"], state, doctm, ai)
```

- [ ] **Step 4:** `TEST` — PASS, 75 / 1067 (wyliczone). `test_full_game.gd` bez zmian.
- [ ] **Step 5:** `git add scripts/engine/TurnManager.gd tests/engine/test_ideas.gd tests/engine/test_diplomacy_manager.gd`, commit `feat: idee uczonych i misjonarzy trafiają do odbiorcy (spec 23)`.

### Task 3: bramka i koszt uczonych

**Files:**
- Modify: `scripts/engine/DoctrineManager.gd`, `scripts/engine/TurnManager.gd`
- Test: `tests/engine/test_ideas.gd`, `tests/engine/test_turn_manager.gd`

- [ ] **Step 1: testy.** Dopisz w `tests/engine/test_ideas.gd`:

```gdscript
# NPC z WEST zawsze chce wysłać uczonych do islamu, pozostali nigdy.
class EagerAI extends AIManager:
	func should_dispatch_scholar(religion: Religion) -> bool:
		return religion.id == "western_christianity"
	func choose_scholar_target(_state: Node, _religion: Religion) -> String:
		return "islam"

func test_scholars_cost_prestige() -> void:
	var gs := _game()
	var player: Religion = gs.get_player_religion()
	player.prestige = DoctrineManager.SCHOLAR_PRESTIGE_COST	# dokładnie tyle wystarcza
	assert_true(DoctrineManager.new().dispatch_scholar(gs, ISLAM, WEST))
	assert_eq(player.prestige, 0)
	assert_eq(gs.scholar_missions.size(), 1)

func test_every_refusal_has_a_reason_and_costs_nothing() -> void:
	var dm := DoctrineManager.new()
	var expected := {"no_target": "invalid", "own": "self", "fallen_target": "target_defeated",
		"fallen_sender": "game_over", "finished": "game_over", "similar": "no_difference", "poor": "prestige"}
	for case: String in expected:
		var gs := _game()
		var player: Religion = gs.get_player_religion()
		var target_id := WEST
		match case:
			"no_target":
				target_id = ""
			"own":
				target_id = ISLAM
			"fallen_target":
				gs.get_religion(WEST).defeated_at_turn = 1
			"fallen_sender":
				player.defeated_at_turn = 1
			"finished":
				gs.game_outcome = GameOutcome.new()
			"similar":
				_set_a(gs.get_religion(WEST), 50.0 + DoctrineManager.IDEA_MIN_AXIS_DIFF - 0.1)
			"poor":
				player.prestige = DoctrineManager.SCHOLAR_PRESTIGE_COST - 1
		var prestige := player.prestige
		assert_eq(dm.scholar_block_reason(gs, player, gs.get_religion(target_id)), expected[case], case)
		assert_false(dm.dispatch_scholar(gs, ISLAM, target_id), case)
		assert_eq(player.prestige, prestige, case)
		assert_eq(gs.scholar_missions.size(), 0, case)
	var edge := _game()
	_set_a(edge.get_religion(WEST), 50.0 + DoctrineManager.IDEA_MIN_AXIS_DIFF)
	assert_eq(dm.scholar_block_reason(edge, edge.get_player_religion(), edge.get_religion(WEST)), "", "próg włącznie")

func test_only_the_player_is_limited_to_one_expedition() -> void:
	var gs := _game()
	var dm := DoctrineManager.new()
	var player: Religion = gs.get_player_religion()
	assert_true(dm.dispatch_scholar(gs, WEST, ISLAM))
	assert_true(dm.dispatch_scholar(gs, WEST, ISLAM), "NPC bez limitu")
	assert_true(dm.dispatch_scholar(gs, ISLAM, WEST), "cudze wyprawy nie blokują gracza")
	var prestige := player.prestige
	assert_eq(dm.scholar_block_reason(gs, player, gs.get_religion("slavic_paganism")), "in_transit")
	assert_false(dm.dispatch_scholar(gs, ISLAM, "slavic_paganism"))
	assert_eq(player.prestige, prestige)
	assert_eq(dm.scholar_mission_of(gs, ISLAM)["to_religion_id"], WEST)

func test_npc_pays_for_scholars() -> void:
	var gs := _game()
	var tm := TurnManager.new()
	tm.set_ai_override(EagerAI.new())
	var west: Religion = gs.get_religion(WEST)
	var prestige := west.prestige
	tm._npc_dispatch_scholars(gs)
	assert_eq(west.prestige, prestige - DoctrineManager.SCHOLAR_PRESTIGE_COST)
	assert_eq(gs.scholar_missions.size(), 1)

func test_npc_does_not_pay_when_the_target_is_blocked() -> void:
	var gs := _game()
	var tm := TurnManager.new()
	tm.set_ai_override(EagerAI.new())
	var west: Religion = gs.get_religion(WEST)
	_set_a(west, 50.0)
	var prestige := west.prestige
	tm._npc_dispatch_scholars(gs)
	assert_eq(west.prestige, prestige)
	assert_eq(gs.scholar_missions.size(), 0)
```

W `tests/engine/test_turn_manager.gd`, przed `test_holy_site_owner_gains_prestige`, i w samym teście:

```diff
+# Uczeni NPC kosztują prestiż i startują losowo.
+class NoScholarAI extends AIManager:
+	func should_dispatch_scholar(_religion: Religion) -> bool:
+		return false
+
 func test_holy_site_owner_gains_prestige() -> void:
 	var tm := TurnManager.new()
+	tm.set_ai_override(NoScholarAI.new())
 	var gs := _make_state()
```

- [ ] **Step 2:** `TEST` — `test_ideas.gd` się nie parsuje (brak `SCHOLAR_PRESTIGE_COST`), więc liczba skryptów spada do 74.
- [ ] **Step 3: implementacja.** `scripts/engine/DoctrineManager.gd`: pod `const SCHOLAR_MISSION_TURNS := 3` dodaj `const SCHOLAR_PRESTIGE_COST := 10`, a funkcję `dispatch_scholar` zastąp:

```gdscript
# Trwająca wyprawa danej religii; {} = żadna.
func scholar_mission_of(state: Node, religion_id: String) -> Dictionary:
	for mission: Dictionary in state.scholar_missions:
		if mission["from_religion_id"] == religion_id:
			return mission
	return {}

# Wspólna bramka gracza i NPC. "" = można wysłać; inaczej "invalid" | "game_over" | "in_transit" |
# "self" | "target_defeated" | "no_difference" | "prestige".
func scholar_block_reason(state: Node, sender: Religion, target: Religion) -> String:
	if sender == null:
		return "invalid"
	if state.is_game_over() or sender.defeated_at_turn != -1:
		return "game_over"
	if sender.id == state.player_religion_id and not scholar_mission_of(state, sender.id).is_empty():
		return "in_transit"
	if target == null:
		return "invalid"
	if target.id == sender.id:
		return "self"
	if target.defeated_at_turn != -1:
		return "target_defeated"
	if generate_idea(sender.id, target.id, state) == null:
		return "no_difference"
	if sender.prestige < SCHOLAR_PRESTIGE_COST:
		return "prestige"
	return ""

func dispatch_scholar(state: Node, from_religion_id: String, to_religion_id: String) -> bool:
	var sender: Religion = state.get_religion(from_religion_id)
	if scholar_block_reason(state, sender, state.get_religion(to_religion_id)) != "":
		return false
	sender.add_prestige(-SCHOLAR_PRESTIGE_COST)
	state.scholar_missions.append({
		"from_religion_id": from_religion_id,
		"to_religion_id": to_religion_id,
		"turns_remaining": SCHOLAR_MISSION_TURNS,
	})
	return true
```

W `scripts/engine/TurnManager.gd`, `_npc_dispatch_scholars` — tylko komentarz; kolejność losowań musi zostać bez zmian:

```diff
 		if target_id != "":
+			# Odmowa bramki nic nie kosztuje; w tej turze NPC nie szuka innego celu.
 			dm.dispatch_scholar(state, religion.id, target_id)
```

- [ ] **Step 4:** `TEST` — PASS, 75 / 1072 (wyliczone). Część starych testów gra tury z losowym AI, a uczeni NPC teraz kosztują, więc jeden zielony przebieg nie wystarczy. Uruchom 30 razy tylko pliki, które grają tury z losowym AI (w tym `test_holy_site_owner_gains_prestige`), w tle, łącznie około 2 minut:

  ```bash
  E=res://tests/engine; U=res://tests/ui
  FILES=$E/test_turn_manager.gd,$E/test_diplomacy_manager.gd,$E/test_war_manager.gd,$E/test_schism_manager.gd,$E/test_victory_manager_integration.gd,$E/test_defeat_theology.gd,$U/test_factions_tab.gd,$U/test_header.gd,$U/test_main_shell.gd,$U/test_world_tab_integration.gd
  for i in {1..30}; do godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gtest=$FILES -gexit > /tmp/s4-random-$i.log 2>&1; done
  grep -hE "^(Scripts|Tests|Passing Tests|Failing Tests) " /tmp/s4-random-*.log | sort | uniq -c
  grep -l "^Failing Tests" /tmp/s4-random-*.log
  ```

  Oczekiwane: 30 razy 10 skryptów, ta sama liczba testów i żadnego pliku z porażką. Test padający w 15% przebiegów przeszedłby trzy próby w 61% przypadków, a 30 prób w mniej niż 1%. Test padający w 2% przejdzie 30 prób w 55%, więc rzadszej niestabilności to nie wyklucza. Test, który pada tylko czasem, uspokój przez `NoScholarAI` (nie osłabiaj asercji) i zgłoś. Jeśli padnie `test_full_game.gd`, zatrzymaj się i zgłoś.
- [ ] **Step 5:** `git add scripts/engine/DoctrineManager.gd scripts/engine/TurnManager.gd tests/engine/test_ideas.gd tests/engine/test_turn_manager.gd`, commit `feat: bramka i koszt wysłania uczonych (spec 23)`.

### Task 4: decyzja gracza, wygasanie i powrót bez idei

Idea powstaje w `process_turn` przed `advance_turn()`. Utworzona w turze T jest widoczna od T+1, a `expires_turn = T + 5` to ostatnia tura na decyzję (włącznie).

**Files:**
- Modify: `scripts/engine/Idea.gd`, `scripts/engine/GameState.gd`, `scripts/engine/DoctrineManager.gd`, `scripts/engine/TurnManager.gd`
- Test: `tests/engine/test_ideas.gd`, `tests/engine/test_game_state.gd`

- [ ] **Step 1: testy.** Dopisz w `tests/engine/test_ideas.gd`:

```gdscript
# Prawdziwe tury: wysłanie w turze 1, idea w turach 4–8, w turze 9 już jej nie ma.
func test_idea_waits_exactly_five_player_turns() -> void:
	var gs := _game()
	var dm := DoctrineManager.new()
	assert_true(dm.dispatch_scholar(gs, ISLAM, WEST))
	for i in DoctrineManager.SCHOLAR_MISSION_TURNS:
		assert_eq(gs.pending_ideas.size(), 0, "tura %d" % gs.current_turn)
		_turns(gs, 1)
	assert_eq(gs.current_turn, 4)
	for left in range(5, 0, -1):
		assert_eq(gs.pending_ideas.size(), 1, "tura %d" % gs.current_turn)
		if gs.pending_ideas.size() == 1:
			assert_eq(dm.idea_turns_left(gs.pending_ideas[0], gs), left)
		_turns(gs, 1)
	assert_eq(gs.current_turn, 9)
	assert_eq(gs.pending_ideas.size(), 0)
	assert_eq(gs.get_player_religion().get_axis("A"), 50.0, "wygasła idea nic nie zmienia")

func test_idea_can_be_accepted_on_its_last_turn() -> void:
	var gs := _game()
	var dm := DoctrineManager.new()
	dm.dispatch_scholar(gs, ISLAM, WEST)
	_turns(gs, DoctrineManager.SCHOLAR_MISSION_TURNS + DoctrineManager.IDEA_LIFETIME_TURNS - 1)
	assert_eq(gs.current_turn, 8)
	assert_eq(gs.pending_ideas.size(), 1)
	if gs.pending_ideas.size() == 1:
		assert_true(dm.decide_idea(gs, gs.pending_ideas[0], true))
		assert_almost_eq(gs.get_player_religion().get_axis("A"), 58.0, 0.001)
		assert_true(gs.get_player_religion().absorbed_idea_sources.has(WEST))

func test_fruitless_return_is_reported_only_to_the_player() -> void:
	var gs := _game()
	var dm := DoctrineManager.new()
	dm.dispatch_scholar(gs, ISLAM, WEST)
	dm.dispatch_scholar(gs, WEST, ISLAM)
	_set_a(gs.get_religion(WEST), 50.0)	# w trakcie wyprawy różnica zniknęła
	_turns(gs, DoctrineManager.SCHOLAR_MISSION_TURNS)
	assert_eq(gs.pending_ideas.size(), 0)
	assert_eq(gs.fruitless_returns.size(), 1)
	assert_true(gs.fruitless_returns.has(WEST))
	assert_eq(dm.inbox_count(gs, gs.get_player_religion()), 1)
	_turns(gs, 1)
	assert_eq(gs.fruitless_returns.size(), 1, "czeka, aż gracz ją zamknie")
	dm.dismiss_fruitless_return(gs, WEST)
	assert_eq(dm.inbox_count(gs, gs.get_player_religion()), 0)

func _add_idea(gs: Node) -> Idea:
	var idea := DoctrineManager.new().generate_idea(ISLAM, WEST, gs)
	gs.pending_ideas.append(idea)
	return idea

func test_accepting_is_free_and_keeps_the_doctrine_action() -> void:
	var gs := _game()
	var dm := DoctrineManager.new()
	var player: Religion = gs.get_player_religion()
	var prestige := player.prestige
	var idea := _add_idea(gs)
	assert_true(dm.decide_idea(gs, idea, true))
	assert_almost_eq(player.get_axis("A"), 58.0, 0.001)
	assert_eq(player.prestige, prestige)
	assert_eq(dm.block_reason(gs, player, DoctrineManager.ACTION_EDICT, "B", 1), "")
	assert_false(dm.decide_idea(gs, idea, true), "tej samej idei nie da się przyjąć dwa razy")
	assert_almost_eq(player.get_axis("A"), 58.0, 0.001)
	assert_true(dm.decide_idea(gs, _add_idea(gs), false))
	assert_eq(gs.pending_ideas.size(), 0)
	assert_almost_eq(player.get_axis("A"), 58.0, 0.001, "odrzucenie nic nie zmienia")

func test_no_decisions_after_defeat_or_game_over() -> void:
	for finished: bool in [true, false]:
		var gs := _game()
		var dm := DoctrineManager.new()
		var player: Religion = gs.get_player_religion()
		var idea := _add_idea(gs)
		assert_eq(dm.inbox_count(gs, player), 1)
		if finished:
			gs.game_outcome = GameOutcome.new()
		else:
			player.defeated_at_turn = 1
		assert_eq(dm.inbox_count(gs, player), 0)
		assert_false(dm.decide_idea(gs, idea, true))
		assert_eq(player.get_axis("A"), 50.0)
```

W `tests/engine/test_game_state.gd`, po `test_reset_clears_scholar_missions`:

```gdscript
func test_reset_clears_fruitless_returns():
	var gs := _fresh_state()
	gs.fruitless_returns.append("islam")
	gs.reset()
	assert_eq(gs.fruitless_returns.size(), 0)
```

- [ ] **Step 2:** `TEST` — `test_ideas.gd` się nie parsuje, a nowy test w `test_game_state.gd` nie przechodzi.
- [ ] **Step 3: implementacja.** `scripts/engine/Idea.gd`, na końcu:

```gdscript
@export var expires_turn: int = 0			# ostatnia tura na decyzję (włącznie)
```

`scripts/engine/GameState.gd`:

```diff
 var scholar_missions: Array = []  # Untyped: Array[Dictionary] not supported as typed array in GDScript 2.0
+var fruitless_returns: Array[String] = []	# religie, od których gracz nie dostał idei; czekają na zamknięcie komunikatu
```

```diff
 	scholar_missions.clear()
+	fruitless_returns.clear()
```

`scripts/engine/DoctrineManager.gd`: pod `const IDEA_MAX_DELTA := 8.0` dodaj `const IDEA_LIFETIME_TURNS := 5	# tur gracza na decyzję`. W `generate_idea`:

```diff
 	idea.delta = clampf(best_diff * IDEA_DELTA_FACTOR, -IDEA_MAX_DELTA, IDEA_MAX_DELTA)
+	# Powstaje przed advance_turn(), więc gracz widzi ją od następnej tury.
+	idea.expires_turn = state.current_turn + IDEA_LIFETIME_TURNS
 	return idea
```

Na końcu pliku:

```gdscript
# Ile razy można jeszcze zakończyć turę, zanim idea przepadnie; 1 = ostatnia tura na decyzję.
func idea_turns_left(idea: Idea, state: Node) -> int:
	return idea.expires_turn - state.current_turn + 1

func _is_out(state: Node, religion: Religion) -> bool:
	return religion == null or state.is_game_over() or religion.defeated_at_turn != -1

# Idee, o których religia może teraz zdecydować.
func decidable_ideas(state: Node, religion: Religion) -> Array[Idea]:
	var result: Array[Idea] = []
	if _is_out(state, religion):
		return result
	for idea: Idea in state.pending_ideas:
		if idea.recipient_id == religion.id:
			result.append(idea)
	return result

# Co czeka na gracza w skrzynce: idee (Idea), potem powroty bez idei (ID religii).
func inbox_items(state: Node, player: Religion) -> Array:
	var items: Array = []
	if not _is_out(state, player):
		items.append_array(decidable_ideas(state, player))
		items.append_array(state.fruitless_returns)
	return items

func inbox_count(state: Node, player: Religion) -> int:
	return inbox_items(state, player).size()

# Decyzja ze skrzynki. Darmowa i niezależna od akcji doktrynalnej tury.
func decide_idea(state: Node, idea: Idea, accepted: bool) -> bool:
	var recipient: Religion = state.get_religion(idea.recipient_id)
	if not decidable_ideas(state, recipient).has(idea):
		return false
	if accepted:
		accept_idea(idea, recipient, state)
	else:
		reject_idea(idea, state)
	return true

func dismiss_fruitless_return(state: Node, source_id: String) -> void:
	state.fruitless_returns.erase(source_id)
```

`scripts/engine/TurnManager.gd`, w `process_turn`:

```diff
 	state.pending_peace_offers.clear()	# zignorowana propozycja = odrzucona (spec 23)
+	_expire_ideas(state)
```

Przed `_process_scholar_missions`:

```gdscript
# Na początku rozliczenia, przed nowymi ideami: kończy się tura current_turn.
func _expire_ideas(state: Node) -> void:
	for idea: Idea in state.pending_ideas.duplicate():
		if idea.expires_turn <= state.current_turn:
			state.pending_ideas.erase(idea)
```

W `_deliver_idea` zmień nazwę parametru `_source_id` na `source_id` i:

```diff
 	if idea == null:
+		if recipient_id == state.player_religion_id:
+			state.fruitless_returns.append(source_id)
 		return
```

- [ ] **Step 4:** `TEST` — PASS, 75 / 1078 (wyliczone).
- [ ] **Step 5:** `git add scripts/engine/Idea.gd scripts/engine/GameState.gd scripts/engine/DoctrineManager.gd scripts/engine/TurnManager.gd tests/engine/test_ideas.gd tests/engine/test_game_state.gd`, commit `feat: decyzja gracza o idei i jej wygasanie (spec 23)`.

### Task 5: podgląd skutków dowolnej zmiany osi

„Zdenerwuje się” znaczy: rozbieżność frakcji względem `baseline_axes` wzrośnie. Sama preferencja ani dodatnie tempo napięcia nie wystarczą: powrót osi w stronę punktu wyjścia nikogo nie drażni, a napięcie może rosnąć z innego powodu.

**Files:**
- Modify: `scripts/engine/DoctrineManager.gd`
- Test: `tests/engine/test_doctrine_actions.gd`

- [ ] **Step 1: testy.** Dopisz w `tests/engine/test_doctrine_actions.gd`:

```gdscript
func test_preview_shift_has_no_jolt_and_matches_the_real_outcome() -> void:
	var gs := _state()
	var r: Religion = gs.get_player_religion()
	var preview := DoctrineManager.new().preview_shift(r, "B", -8.0)
	assert_eq(preview.size(), r.factions.size())
	r.shift_axis("B", -8.0)
	for entry: Dictionary in preview:
		var f: Faction = entry["faction"]
		assert_almost_eq(float(entry["tension_after"]), f.tension, 0.001, f.id)
		assert_almost_eq(TurnManager.next_tension(r, f) - f.tension, float(entry["per_turn"]), 0.001, f.id)

func _angered(r: Religion, delta: float) -> Array:
	return DoctrineManager.new().preview_shift(r, "B", delta) \
		.filter(func(entry: Dictionary) -> bool: return entry["angered"]) \
		.map(func(entry: Dictionary) -> String: return entry["faction"].id)

# Zachód startuje z B 80: Papiestwo chce więcej Hierarchii, Reformatorzy mniej.
func test_only_a_shift_away_from_the_baseline_angers() -> void:
	var r: Religion = _state().get_player_religion()
	assert_eq(_angered(r, -8.0), ["papiestwo"])
	assert_eq(_angered(r, 8.0), ["reformatorzy"])
	r.axes["B"] = 90.0
	assert_eq(_angered(r, -8.0), [], "powrót w stronę punktu wyjścia")
	assert_eq(_angered(r, -15.0), ["papiestwo"], "przejście na drugą stronę")
```

- [ ] **Step 2:** `TEST` — brak `preview_shift`: oba nowe testy FAIL albo plik się nie parsuje.
- [ ] **Step 3: implementacja.** W `scripts/engine/DoctrineManager.gd` zastąp `preview` z komentarzem nad nią:

```gdscript
# Skutek edyktu albo soboru dla frakcji, bez zmiany stanu.
func preview(religion: Religion, kind: String, axis: String, direction: int) -> Array[Dictionary]:
	return preview_shift(religion, axis, action_delta(kind) * direction,
		FACTION_TENSION_FROM_SOBOR if kind == ACTION_COUNCIL else 0.0)

# Skutek dowolnej zmiany osi: napięcie zaraz po niej, zmiana na turę i czy rozbieżność frakcji
# wzrośnie (angered). jolt = jednorazowy skok napięcia.
func preview_shift(religion: Religion, axis: String, delta: float, jolt: float = 0.0) -> Array[Dictionary]:
	var shifted := religion.axes.duplicate()
	shifted[axis] = clampf(religion.get_axis(axis) + delta, 0.0, 100.0)
	var result: Array[Dictionary] = []
	for faction: Faction in religion.factions:
		var after := clampf(faction.tension + jolt, 0.0, 100.0)
		var opposed := religion.opposed_shift(faction, shifted)
		result.append({
			"faction": faction,
			"tension_after": after,
			"per_turn": TurnManager.tension_step(after, opposed) - after,
			"angered": opposed > religion.opposed_shift(faction) + 0.001,
		})
	return result
```

- [ ] **Step 4:** `TEST` — PASS, 75 / 1080 (wyliczone); dotychczasowe testy `preview` bez zmian.
- [ ] **Step 5:** `git add scripts/engine/DoctrineManager.gd tests/engine/test_doctrine_actions.gd`, commit `feat: podgląd skutków dowolnej zmiany osi (spec 23)`.

## Chunk 2: UI

Pomiar w oknie 1280x720 (sprawdzony na niezmienionym repo): kolumna treści ma 692 px. Makieta całego panelu (nagłówek, 6 religii w 2 kolumnach, w tym „Plemienna Starszyzna (Schizma)”, najdłuższy tekst z odmową, przycisk obok tekstu) kończy się na y = 662, a widoczny obszar na 680. Przycisk pod tekstem dawał 686, a 3 kolumny wymagały 775 px szerokości, więc zostają 2 kolumny i przycisk obok tekstu. Bez przewijania panel mieści się tylko wtedy, gdy skrzynka jest pusta i nie jest wybrany edykt ani sobór; w innych stanach kolumna się przewija. Przycisk „Wiara” z dopiskiem „(12)” zachowuje 132 px.

### Task 6: panel uczonych

**Files:**
- Create: `scripts/ui/faith/ScholarPanel.gd`, `scenes/ui/faith/ScholarPanel.tscn`
- Modify: `scripts/ui/UIConstants.gd`, `scripts/ui/faith/FaithTab.gd`, `scenes/ui/faith/FaithTab.tscn`
- Test: `tests/ui/test_scholar_panel.gd` (nowy)

- [ ] **Step 1: testy.** `tests/ui/test_scholar_panel.gd` (nowy plik):

```gdscript
extends GutTest

const FaithTabScene := preload("res://scenes/ui/faith/FaithTab.tscn")
const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const ISLAM := "islam"
const WEST := "western_christianity"

# Gracz: zachód (D 55). Najbardziej różni się od islamu na osi D (75), więc idea to +6.
func _state() -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(WEST, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	add_child_autofree(gs)
	return gs

func _tab(state: Node) -> FaithTab:
	var host := Control.new()
	host.size = Vector2(1240, 580)
	add_child_autofree(host)
	var t: FaithTab = FaithTabScene.instantiate()
	host.add_child(t)
	await get_tree().process_frame
	t.bind_state(state)
	await get_tree().process_frame
	return t

func _pick(panel: ScholarPanel, religion_id: String) -> void:
	for button: Button in panel.get_node("%Targets").get_children():
		if button.get_meta("religion_id") == religion_id:
			button.pressed.emit()

func _info(panel: ScholarPanel) -> String:
	return (panel.get_node("%InfoLabel") as Label).text

func test_lists_every_other_living_religion() -> void:
	var state := _state()
	state.get_religion("slavic_paganism").defeated_at_turn = 1
	var panel: ScholarPanel = (await _tab(state)).get_node("%ScholarPanel")
	var ids: Array = panel.get_node("%Targets").get_children().map(
		func(button: Button) -> String: return button.get_meta("religion_id"))
	assert_eq(ids.size(), 5)
	assert_false(ids.has(WEST))
	assert_false(ids.has("slavic_paganism"))
	assert_true(panel.get_node("%SendButton").disabled)
	assert_eq(_info(panel), ScholarPanel.BLOCK_TEXTS["invalid"])

func test_forecast_names_the_axis_and_the_size() -> void:
	var panel: ScholarPanel = (await _tab(_state())).get_node("%ScholarPanel")
	_pick(panel, ISLAM)
	assert_false(panel.get_node("%SendButton").disabled)
	assert_string_contains(_info(panel), "Przewidywana zmiana: Transcendencja o 6.0.")
	assert_string_contains(_info(panel), "Idea powstanie dopiero po powrocie, za 3 tury")

func test_sending_pays_and_shows_the_expedition() -> void:
	var state := _state()
	var tab := await _tab(state)
	var panel: ScholarPanel = tab.get_node("%ScholarPanel")
	watch_signals(tab)
	var prestige: int = state.get_player_religion().prestige
	_pick(panel, ISLAM)
	(panel.get_node("%SendButton") as Button).pressed.emit()
	assert_eq(state.get_player_religion().prestige, prestige - DoctrineManager.SCHOLAR_PRESTIGE_COST)
	assert_eq(state.scholar_missions.size(), 1)
	assert_signal_emitted(tab, "state_changed")
	assert_eq(_info(panel), "W drodze: Islam. Uczeni wrócą za 3 tury.")
	assert_false(panel.get_node("%Targets").visible)
	assert_false(panel.get_node("%SendButton").visible)
	state.scholar_missions[0]["turns_remaining"] = 1
	tab.refresh()
	assert_eq(_info(panel), "W drodze: Islam. Uczeni wrócą za 1 turę.")

func test_refusals_are_visible_text() -> void:
	var state := _state()
	var tab := await _tab(state)
	var panel: ScholarPanel = tab.get_node("%ScholarPanel")
	_pick(panel, ISLAM)
	state.get_player_religion().prestige = DoctrineManager.SCHOLAR_PRESTIGE_COST - 1
	tab.refresh()
	assert_true(panel.get_node("%SendButton").disabled)
	assert_string_starts_with(_info(panel), "Za mało prestiżu.\nPrzewidywana zmiana: ")
	state.get_religion(ISLAM).axes = state.get_player_religion().axes.duplicate()
	tab.refresh()
	assert_eq(_info(panel), ScholarPanel.BLOCK_TEXTS["no_difference"])

func test_fallen_target_and_defeated_player() -> void:
	var state := _state()
	var tab := await _tab(state)
	var panel: ScholarPanel = tab.get_node("%ScholarPanel")
	_pick(panel, ISLAM)
	state.get_religion(ISLAM).defeated_at_turn = 1
	tab.refresh()
	assert_eq(panel.get_node("%Targets").get_child_count(), 5)
	assert_eq(_info(panel), ScholarPanel.BLOCK_TEXTS["invalid"], "upadły cel znika z wyboru")
	state.get_player_religion().defeated_at_turn = 1
	tab.refresh()
	assert_eq(_info(panel), ScholarPanel.BLOCK_TEXTS["game_over"])
	assert_false(panel.get_node("%Targets").visible)

func test_fits_the_window_without_scrolling() -> void:
	var state := _state()
	state.get_religion("slavic_paganism").display_name = "Plemienna Starszyzna (Schizma)"
	var shell: MainShell = MainShellScene.instantiate()
	add_child_autofree(shell)
	shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
	shell.size = Vector2(1280, 720)
	shell.bind_state(state)
	shell.set_current_tab("faith")
	var tab: FaithTab = shell.get_node("%FaithTab")
	var panel: ScholarPanel = tab.get_node("%ScholarPanel")
	_pick(panel, ISLAM)
	await get_tree().process_frame
	await get_tree().process_frame
	var scroll: Rect2 = tab.get_node("%Scroll").get_global_rect()
	for node_name: String in ["%Targets", "%SendButton", "%InfoLabel"]:
		assert_true(scroll.encloses(panel.get_node(node_name).get_global_rect()), node_name)
	assert_lte(scroll.end.x, shell.global_position.x + 1280.0)
	assert_lte(shell.get_node("%Header").get_node("%EndTurnButton").get_global_rect().end.x,
		shell.global_position.x + 1280.0)
```

- [ ] **Step 2:** `TEST` — nowy plik się nie parsuje (brak `ScholarPanel`): 75 / 1080.
- [ ] **Step 3: implementacja.** `scripts/ui/UIConstants.gd`, po `turns_text`:

```gdscript
# „Transcendencja o 6.0”: biegun, w którego stronę idzie oś, i wielkość zmiany.
static func axis_shift_text(axis: String, delta: float) -> String:
	return "%s o %.1f" % [AXIS_POLE_NAMES[axis][1 if delta > 0.0 else -1], absf(delta)]
```

`scripts/ui/faith/ScholarPanel.gd` (nowy plik):

```gdscript
class_name ScholarPanel
extends VBoxContainer

signal scholar_sent

const BLOCK_TEXTS: Dictionary = {
	"invalid": "Wybierz religię, do której pojadą uczeni.",
	"game_over": "Twoja rozgrywka jest już zakończona.",
	"in_transit": "Uczeni są już w drodze.",
	"self": "To twoja własna religia.",
	"target_defeated": "Ta religia już upadła.",
	"no_difference": "Wasze doktryny są zbyt podobne, więc nie powstałaby nowa idea.",
	"prestige": "Za mało prestiżu.",
}

var state: Node = null
var _target_id: String = ""
var _target_ids: Array[String] = []

@onready var _targets: GridContainer = %Targets
@onready var _send_btn: Button = %SendButton
@onready var _info: Label = %InfoLabel

func _ready() -> void:
	_send_btn.pressed.connect(_on_send_pressed)
	refresh()

func bind_state(s: Node) -> void:
	state = s
	if is_inside_tree():
		refresh()

func refresh() -> void:
	if state == null or state.get_player_religion() == null:
		return
	var player: Religion = state.get_player_religion()
	var dm := DoctrineManager.new()
	_sync_targets(player)
	var target: Religion = state.get_religion(_target_id)
	var reason := dm.scholar_block_reason(state, player, target)
	var can_choose: bool = not reason in ["game_over", "in_transit"]
	_targets.visible = can_choose
	_send_btn.visible = can_choose
	_send_btn.text = "Wyślij uczonych (%d⚑)" % DoctrineManager.SCHOLAR_PRESTIGE_COST
	_send_btn.disabled = reason != ""
	_info.text = _info_text(dm, player, target, reason)

func _info_text(dm: DoctrineManager, player: Religion, target: Religion, reason: String) -> String:
	if reason == "in_transit":
		var mission := dm.scholar_mission_of(state, player.id)
		return "W drodze: %s. Uczeni wrócą za %s." % [
			state.get_religion(mission["to_religion_id"]).display_name,
			UIConstants.turns_text(mission["turns_remaining"])]
	var lines: Array[String] = []
	if reason != "":
		lines.append(BLOCK_TEXTS[reason])
	if reason == "" or reason == "prestige":
		var idea := dm.generate_idea(player.id, target.id, state)
		lines.append("Przewidywana zmiana: %s." % UIConstants.axis_shift_text(idea.axis, idea.delta))
		lines.append("Idea powstanie dopiero po powrocie, za %s: może być inna albo nie powstać wcale."
			% UIConstants.turns_text(DoctrineManager.SCHOLAR_MISSION_TURNS))
	return "\n".join(lines)

# Przyciski powstają od nowa tylko wtedy, gdy zmieni się lista żywych religii.
func _sync_targets(player: Religion) -> void:
	var ids: Array[String] = []
	for religion: Religion in state.all_religions():
		if religion.id != player.id and religion.defeated_at_turn == -1:
			ids.append(religion.id)
	if ids != _target_ids:
		_target_ids = ids
		for child: Node in _targets.get_children():
			_targets.remove_child(child)
			child.queue_free()
		for id: String in ids:
			var btn := Button.new()
			btn.text = state.get_religion(id).display_name
			btn.toggle_mode = true
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.set_meta("religion_id", id)
			btn.pressed.connect(_on_target_pressed.bind(id))
			_targets.add_child(btn)
	if not ids.has(_target_id):
		_target_id = ""
	for btn: Button in _targets.get_children():
		btn.set_pressed_no_signal(btn.get_meta("religion_id") == _target_id)

func _on_target_pressed(religion_id: String) -> void:
	_target_id = religion_id
	refresh()

func _on_send_pressed() -> void:
	if state == null:
		return
	if DoctrineManager.new().dispatch_scholar(state, state.player_religion_id, _target_id):
		refresh()
		emit_signal("scholar_sent")
```

`scenes/ui/faith/ScholarPanel.tscn` (nowy plik):

```
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/ui/faith/ScholarPanel.gd" id="1"]

[node name="ScholarPanel" type="VBoxContainer"]
script = ExtResource("1")

[node name="Heading" type="Label" parent="."]
text = "Uczeni"
theme_type_variation = &"Heading"

[node name="Targets" type="GridContainer" parent="."]
unique_name_in_owner = true
columns = 2

[node name="Footer" type="HBoxContainer" parent="."]

[node name="InfoLabel" type="Label" parent="Footer"]
unique_name_in_owner = true
size_flags_horizontal = 3
autowrap_mode = 3
theme_type_variation = &"Caption"

[node name="SendButton" type="Button" parent="Footer"]
unique_name_in_owner = true
size_flags_vertical = 0
```

`scenes/ui/faith/FaithTab.tscn`:

```diff
-[gd_scene load_steps=6 format=3]
+[gd_scene load_steps=7 format=3]
```

```diff
 [ext_resource type="PackedScene" path="res://scenes/ui/faith/DoctrineActions.tscn" id="5"]
+[ext_resource type="PackedScene" path="res://scenes/ui/faith/ScholarPanel.tscn" id="6"]
```

```diff
 [node name="DoctrineActions" parent="VBox/Scroll/Gutter/Manuscript" instance=ExtResource("5")]
 unique_name_in_owner = true
 
+[node name="ScholarPanel" parent="VBox/Scroll/Gutter/Manuscript" instance=ExtResource("6")]
+unique_name_in_owner = true
+
```

`scripts/ui/faith/FaithTab.gd`:

```diff
 @onready var _doctrine_actions: DoctrineActions = %DoctrineActions
+@onready var _scholar_panel: ScholarPanel = %ScholarPanel
```

W `bind_state` dopisz `_scholar_panel.bind_state(s)`, w `_ready` pod `if state != null:` `_scholar_panel.bind_state(state)`, w `refresh` `_scholar_panel.refresh()`, a na końcu `_ready`:

```gdscript
	_scholar_panel.scholar_sent.connect(_on_doctrine_changed)
```

- [ ] **Step 4:** `godot --headless --path . --import`, `TEST` — PASS, 76 / 1086 (wyliczone).
- [ ] **Step 5:** `git add scripts/ui/UIConstants.gd scripts/ui/faith/ScholarPanel.gd scripts/ui/faith/ScholarPanel.gd.uid scenes/ui/faith/ScholarPanel.tscn scripts/ui/faith/FaithTab.gd scenes/ui/faith/FaithTab.tscn tests/ui/test_scholar_panel.gd tests/ui/test_scholar_panel.gd.uid`, commit `feat: wysyłanie uczonych z zakładki Wiara (spec 23)`.

### Task 7: skrzynka idei

Skrzynka stoi na górze kolumny i znika, gdy jest pusta. Po decyzji pod kursorem ląduje następna karta, więc `MainShell` na chwilę blokuje kliknięcia, tak jak po decyzjach wojennych.

**Files:**
- Create: `scripts/ui/faith/IdeaCard.gd`, `scenes/ui/faith/IdeaCard.tscn`, `scripts/ui/faith/IdeaInbox.gd`, `scenes/ui/faith/IdeaInbox.tscn`
- Modify: `scripts/ui/faith/FaithTab.gd`, `scenes/ui/faith/FaithTab.tscn`, `scripts/ui/MainShell.gd`
- Test: `tests/ui/test_idea_inbox.gd` (nowy)

- [ ] **Step 1: testy.** `tests/ui/test_idea_inbox.gd` (nowy plik):

```gdscript
extends GutTest

const FaithTabScene := preload("res://scenes/ui/faith/FaithTab.tscn")
const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const ISLAM := "islam"
const WEST := "western_christianity"

func _state() -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(WEST, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	add_child_autofree(gs)
	return gs

# Jak w grze: idea powstaje na koniec tury, a gracz widzi ją w następnej.
func _add_ideas(state: Node, count: int = 1, recipient_id: String = WEST, source_id: String = ISLAM) -> void:
	for i in count:
		state.pending_ideas.append(DoctrineManager.new().generate_idea(recipient_id, source_id, state))
	state.advance_turn()

func _tab(state: Node) -> FaithTab:
	var host := Control.new()
	host.size = Vector2(1240, 580)
	add_child_autofree(host)
	var t: FaithTab = FaithTabScene.instantiate()
	host.add_child(t)
	await get_tree().process_frame
	t.bind_state(state)
	await get_tree().process_frame
	return t

func _shell(state: Node) -> MainShell:
	var shell: MainShell = MainShellScene.instantiate()
	add_child_autofree(shell)
	shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
	shell.size = Vector2(1280, 720)
	shell.bind_state(state)
	shell.set_current_tab("faith")
	await get_tree().process_frame
	await get_tree().process_frame
	return shell

func _cards(tab: FaithTab) -> Array:
	return tab.get_node("%IdeaInbox").get_node("%Cards").get_children()

func _press(card: Node, button_name: String) -> void:
	(card.get_node(button_name) as Button).pressed.emit()

func test_empty_inbox_is_hidden() -> void:
	var tab := await _tab(_state())
	assert_false(tab.get_node("%IdeaInbox").visible)

func test_card_describes_the_idea_in_polish() -> void:
	var state := _state()
	_add_ideas(state)
	var tab := await _tab(state)
	assert_true(tab.get_node("%IdeaInbox").visible)
	assert_eq(_cards(tab).size(), 1)
	var card: IdeaCard = _cards(tab)[0]
	assert_eq(card.get_node("%TitleLabel").text, "Źródło idei: Islam")
	var body: String = card.get_node("%BodyLabel").text
	assert_string_contains(body, "Zmiana: Transcendencja o 6.0 (oś D: 55 → 61).")
	# D +6 drażni tylko Reformatorów (Doczesność): 6 × 0,2 = 1,2 na turę.
	assert_string_contains(body, "Zdenerwuje: Reformatorzy (napięcie +1.2/turę).")
	assert_string_contains(body, "Przepadnie za 5 tur.")
	assert_false(body.contains("western_christianity"))
	state.current_turn = state.pending_ideas[0].expires_turn
	tab.refresh()
	assert_string_contains(_cards(tab)[0].get_node("%BodyLabel").text, "Ostatnia tura na decyzję.")

func test_card_says_when_nobody_gets_angry() -> void:
	var state := _state()
	state.get_player_religion().axes["D"] = 40.0	# powrót w stronę wyjściowego 55
	_add_ideas(state)
	var tab := await _tab(state)
	assert_string_contains(_cards(tab)[0].get_node("%BodyLabel").text, "Żadna frakcja się nie zdenerwuje.")

func test_accepting_moves_the_axis_and_keeps_the_doctrine_action() -> void:
	var state := _state()
	_add_ideas(state)
	var tab := await _tab(state)
	watch_signals(tab)
	_press(_cards(tab)[0], "%AcceptButton")
	assert_almost_eq(state.get_player_religion().get_axis("D"), 61.0, 0.001)
	assert_eq(tab.get_node("%AxisRadar").get_node("%ValueLabelD").text, "D: 61")
	assert_signal_emitted(tab, "state_changed")
	assert_false(tab.get_node("%IdeaInbox").visible)
	assert_eq(DoctrineManager.new().block_reason(
		state, state.get_player_religion(), DoctrineManager.ACTION_EDICT, "B", 1), "")

func test_rejecting_only_removes_the_card() -> void:
	var state := _state()
	_add_ideas(state, 2)
	var tab := await _tab(state)
	_press(_cards(tab)[0], "%RejectButton")
	assert_eq(_cards(tab).size(), 1)
	assert_eq(state.get_player_religion().get_axis("D"), 55.0)

func test_only_living_players_ideas_are_shown() -> void:
	var state := _state()
	_add_ideas(state, 1, ISLAM, WEST)
	var tab := await _tab(state)
	assert_false(tab.get_node("%IdeaInbox").visible, "cudza idea")
	_add_ideas(state)
	tab.refresh()
	assert_eq(_cards(tab).size(), 1)
	state.get_player_religion().defeated_at_turn = 1
	tab.refresh()
	assert_false(tab.get_node("%IdeaInbox").visible, "pokonany gracz tylko obserwuje")

func test_fruitless_return_is_explained_until_dismissed() -> void:
	var state := _state()
	state.fruitless_returns.append(ISLAM)
	var tab := await _tab(state)
	assert_true(tab.get_node("%IdeaInbox").visible)
	var row := _cards(tab)[0] as HBoxContainer
	assert_string_contains((row.get_child(0) as Label).text, "Islam: wysłannicy wrócili bez idei")
	(row.get_child(1) as Button).pressed.emit()
	assert_eq(state.fruitless_returns.size(), 0)
	assert_false(tab.get_node("%IdeaInbox").visible)

func test_new_idea_scrolls_the_tab_to_the_top() -> void:
	var state := _state()
	var tab := await _tab(state)
	var scroll: ScrollContainer = tab.get_node("%Scroll")
	scroll.scroll_vertical = 200
	assert_eq(scroll.scroll_vertical, 200, "test wymaga przewinięcia")
	tab.refresh()
	assert_eq(scroll.scroll_vertical, 200, "samo odświeżenie nie przewija")
	_add_ideas(state)
	tab.refresh()
	assert_eq(scroll.scroll_vertical, 0)

class QuietAI extends AIManager:
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false
	func should_declare_war(_attacker: Religion, _defender: Religion, _state: Node) -> bool:
		return false

func _turns(state: Node, count: int) -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(QuietAI.new())
	for i in count:
		tm.process_turn(state)

func _scroll_down(tab: FaithTab) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	tab.get_node("%Scroll").scroll_vertical = 200
	assert_eq(tab.get_node("%Scroll").scroll_vertical, 200, "test wymaga przewinięcia")

# Wyprawy z tur 1 i 6: na koniec tury 8 pierwsza idea przepada, a druga przychodzi.
func test_replaced_item_scrolls_to_the_top_although_the_count_is_the_same() -> void:
	var state := _state()
	var dm := DoctrineManager.new()
	var tab := await _tab(state)
	assert_true(dm.dispatch_scholar(state, WEST, ISLAM))
	_turns(state, 5)
	assert_true(dm.dispatch_scholar(state, WEST, ISLAM))
	_turns(state, 2)
	assert_eq(state.current_turn, 8)
	assert_eq(state.pending_ideas.size(), 1)
	var first: Idea = state.pending_ideas[0]
	tab.refresh()
	await _scroll_down(tab)
	_turns(state, 1)
	assert_eq(state.pending_ideas.size(), 1)
	assert_false(state.pending_ideas.has(first), "to już druga idea")
	tab.refresh()
	assert_eq(tab.get_node("%Scroll").scroll_vertical, 0, "idea za ideę")
	await _scroll_down(tab)
	state.pending_ideas.clear()
	state.fruitless_returns.append(ISLAM)
	tab.refresh()
	assert_eq(tab.get_node("%Scroll").scroll_vertical, 0, "powrót bez idei za ideę")

# Najwyższa kolumna: trzy idee i prognoza edyktu z soborem.
func test_full_inbox_with_a_chosen_council_stays_reachable() -> void:
	var state := _state()
	_add_ideas(state, 3)
	var shell := await _shell(state)
	var tab: FaithTab = shell.get_node("%FaithTab")
	var actions: Node = tab.get_node("%DoctrineActions")
	_press(actions, "%DButton")
	_press(actions, "%UpButton")
	assert_false(actions.get_node("%CouncilButton").disabled)
	assert_string_contains(actions.get_node("%PreviewLabel").text, "sobór")
	await get_tree().process_frame
	await get_tree().process_frame
	var scroll: ScrollContainer = tab.get_node("%Scroll")
	var window := Rect2(shell.global_position, Vector2(1280, 720))
	assert_true(window.encloses(scroll.get_global_rect()))
	assert_true(window.encloses(shell.get_node("%Header").get_node("%EndTurnButton").get_global_rect()))
	var controls: Array = _cards(tab)
	controls.append_array([actions.get_node("%CouncilButton"), actions.get_node("%PreviewLabel"),
		tab.get_node("%ScholarPanel").get_node("%SendButton")])
	for control: Control in controls:
		scroll.ensure_control_visible(control)
		await get_tree().process_frame
		await get_tree().process_frame
		assert_true(scroll.get_global_rect().encloses(control.get_global_rect()), String(control.name))

func test_shell_blocks_clicks_after_a_decision_and_fits_the_window() -> void:
	var state := _state()
	_add_ideas(state, 3)
	var shell := await _shell(state)
	var tab: FaithTab = shell.get_node("%FaithTab")
	var scroll: Rect2 = tab.get_node("%Scroll").get_global_rect()
	assert_lte(scroll.end.x, shell.global_position.x + 1280.0)
	assert_lte(scroll.end.y, shell.global_position.y + 720.0)
	for card: Control in _cards(tab):
		assert_lte(card.get_global_rect().end.x, scroll.end.x)
	var end_turn: Button = shell.get_node("%Header").get_node("%EndTurnButton")
	assert_true(Rect2(shell.global_position, Vector2(1280, 720)).encloses(end_turn.get_global_rect()))
	_press(_cards(tab)[0], "%AcceptButton")
	assert_not_null(shell._click_blocker, "drugie kliknięcie nie trafi w następną kartę")
	await get_tree().create_timer(MainShell.DECISION_CLOSE_GUARD_SEC + 0.2).timeout
	assert_null(shell._click_blocker)
	assert_eq(_cards(tab).size(), 2)
```

- [ ] **Step 2:** `TEST` — nowy plik się nie parsuje (brak `IdeaCard`): 76 / 1086.
- [ ] **Step 3: implementacja.** `scripts/ui/faith/IdeaCard.gd` (nowy plik):

```gdscript
class_name IdeaCard
extends PanelContainer

signal decided(accepted: bool)

@onready var _title: Label = %TitleLabel
@onready var _body: Label = %BodyLabel
@onready var _accept_btn: Button = %AcceptButton
@onready var _reject_btn: Button = %RejectButton

func _ready() -> void:
	_accept_btn.pressed.connect(func() -> void: emit_signal("decided", true))
	_reject_btn.pressed.connect(func() -> void: emit_signal("decided", false))

# Po dodaniu do drzewa.
func show_idea(idea: Idea, state: Node) -> void:
	var player: Religion = state.get_religion(idea.recipient_id)
	var dm := DoctrineManager.new()
	_title.text = "Źródło idei: %s" % state.get_religion(idea.from_religion_id).display_name
	var value := player.get_axis(idea.axis)
	var turns_left := dm.idea_turns_left(idea, state)
	_body.text = "\n".join([
		"Zmiana: %s (oś %s: %d → %d)." % [UIConstants.axis_shift_text(idea.axis, idea.delta), idea.axis,
			roundi(value), roundi(clampf(value + idea.delta, 0.0, 100.0))],
		_angered_text(dm.preview_shift(player, idea.axis, idea.delta)),
		"Ostatnia tura na decyzję." if turns_left <= 1 else "Przepadnie za %s." % UIConstants.turns_text(turns_left),
	])

func _angered_text(preview: Array[Dictionary]) -> String:
	var names: Array[String] = []
	for entry: Dictionary in preview:
		if entry["angered"]:
			names.append("%s (napięcie %+.1f/turę)" % [entry["faction"].display_name, entry["per_turn"]])
	return "Żadna frakcja się nie zdenerwuje." if names.is_empty() else "Zdenerwuje: %s." % ", ".join(names)
```

`scenes/ui/faith/IdeaCard.tscn` (nowy plik):

```
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/ui/faith/IdeaCard.gd" id="1"]

[node name="IdeaCard" type="PanelContainer"]
script = ExtResource("1")
theme_type_variation = &"ListItem"

[node name="Box" type="VBoxContainer" parent="."]

[node name="TitleLabel" type="Label" parent="Box"]
unique_name_in_owner = true
autowrap_mode = 3

[node name="BodyLabel" type="Label" parent="Box"]
unique_name_in_owner = true
autowrap_mode = 3
theme_type_variation = &"Caption"

[node name="Buttons" type="HBoxContainer" parent="Box"]

[node name="AcceptButton" type="Button" parent="Box/Buttons"]
unique_name_in_owner = true
size_flags_horizontal = 3
text = "Przyjmij"

[node name="RejectButton" type="Button" parent="Box/Buttons"]
unique_name_in_owner = true
size_flags_horizontal = 3
text = "Odrzuć"
```

`scripts/ui/faith/IdeaInbox.gd` (nowy plik):

```gdscript
class_name IdeaInbox
extends VBoxContainer

signal inbox_changed

const IdeaCardScene := preload("res://scenes/ui/faith/IdeaCard.tscn")

var state: Node = null

@onready var _cards: VBoxContainer = %Cards

func _ready() -> void:
	refresh()

func bind_state(s: Node) -> void:
	state = s
	if is_inside_tree():
		refresh()

func refresh() -> void:
	for child: Node in _cards.get_children():
		_cards.remove_child(child)
		child.queue_free()
	var player: Religion = null if state == null else state.get_player_religion()
	var dm := DoctrineManager.new()
	visible = player != null and dm.inbox_count(state, player) > 0
	if not visible:
		return
	for idea: Idea in dm.decidable_ideas(state, player):
		var card: IdeaCard = IdeaCardScene.instantiate()
		_cards.add_child(card)
		card.show_idea(idea, state)
		card.decided.connect(_on_decided.bind(idea))
	for source_id: String in state.fruitless_returns:
		_add_fruitless_return(source_id)

func _add_fruitless_return(source_id: String) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "%s: wysłannicy wrócili bez idei, bo wasze doktryny są już zbyt podobne." \
			% state.get_religion(source_id).display_name
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.theme_type_variation = &"Caption"
	row.add_child(label)
	var btn := Button.new()
	btn.text = "Rozumiem"
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(_on_dismissed.bind(source_id))
	row.add_child(btn)
	_cards.add_child(row)

func _on_decided(accepted: bool, idea: Idea) -> void:
	if DoctrineManager.new().decide_idea(state, idea, accepted):
		refresh()
		emit_signal("inbox_changed")

func _on_dismissed(source_id: String) -> void:
	DoctrineManager.new().dismiss_fruitless_return(state, source_id)
	refresh()
	emit_signal("inbox_changed")
```

`scenes/ui/faith/IdeaInbox.tscn` (nowy plik):

```
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/ui/faith/IdeaInbox.gd" id="1"]

[node name="IdeaInbox" type="VBoxContainer"]
script = ExtResource("1")

[node name="Heading" type="Label" parent="."]
text = "Wieści od wysłanników"
theme_type_variation = &"Heading"

[node name="Cards" type="VBoxContainer" parent="."]
unique_name_in_owner = true
```

`scenes/ui/faith/FaithTab.tscn` (`load_steps=7` → `load_steps=8`):

```diff
 [ext_resource type="PackedScene" path="res://scenes/ui/faith/ScholarPanel.tscn" id="6"]
+[ext_resource type="PackedScene" path="res://scenes/ui/faith/IdeaInbox.tscn" id="7"]
```

```diff
 [node name="Manuscript" type="VBoxContainer" parent="VBox/Scroll/Gutter"]
 
+[node name="IdeaInbox" parent="VBox/Scroll/Gutter/Manuscript" instance=ExtResource("7")]
+unique_name_in_owner = true
+
 [node name="DoctrineHeading" type="Label" parent="VBox/Scroll/Gutter/Manuscript"]
```

`scripts/ui/faith/FaithTab.gd` (cała treść):

```gdscript
class_name FaithTab
extends Control

signal state_changed
signal idea_decided

var state: Node = null
var _seen_items: Array = []	# zawartość skrzynki przy poprzednim odświeżeniu

@onready var _axis_radar: AxisRadar = %AxisRadar
@onready var _trait_card: TraitCard = %TraitCard
@onready var _doctrine_list: DoctrineList = %DoctrineList
@onready var _doctrine_actions: DoctrineActions = %DoctrineActions
@onready var _scholar_panel: ScholarPanel = %ScholarPanel
@onready var _idea_inbox: IdeaInbox = %IdeaInbox
@onready var _scroll: ScrollContainer = %Scroll

func bind_state(s: Node) -> void:
	state = s
	if is_inside_tree():
		_bind_children()

func _ready() -> void:
	if state != null:
		_bind_children()
	_doctrine_actions.doctrine_changed.connect(_on_doctrine_changed)
	_scholar_panel.scholar_sent.connect(_on_doctrine_changed)
	_idea_inbox.inbox_changed.connect(_on_inbox_changed)

func _bind_children() -> void:
	_axis_radar.bind_state(state)
	_trait_card.bind_state(state)
	_doctrine_list.bind_state(state)
	_doctrine_actions.bind_state(state)
	_scholar_panel.bind_state(state)
	_idea_inbox.bind_state(state)

func _on_doctrine_changed() -> void:
	refresh()
	emit_signal("state_changed")

func _on_inbox_changed() -> void:
	_on_doctrine_changed()
	emit_signal("idea_decided")

func refresh() -> void:
	if state == null:
		return
	_axis_radar.refresh()
	_trait_card.refresh()
	_doctrine_list.refresh()
	_doctrine_actions.refresh()
	_scholar_panel.refresh()
	_idea_inbox.refresh()
	# Zakładka pamięta przewinięcie, a skrzynka jest na górze, więc nowa idea byłaby poza ekranem.
	# Sama liczba nie wystarczy: w jednej turze jedna idea może przepaść, a druga przyjść.
	var items := DoctrineManager.new().inbox_items(state, state.get_player_religion())
	for item: Variant in items:
		if items.count(item) > _seen_items.count(item):
			_scroll.scroll_vertical = 0
			break
	_seen_items = items
```

`scripts/ui/MainShell.gd`, w `_ready`:

```diff
 	_faith_tab.state_changed.connect(_on_world_state_changed)
+	# Pod kursorem ląduje następna idea, a decyzji nie da się cofnąć.
+	_faith_tab.idea_decided.connect(_block_input_briefly)
```

- [ ] **Step 4:** `godot --headless --path . --import`, `TEST` — PASS, 77 / 1097 (wyliczone). W logu nie może być nowych `ERROR` ani `SCRIPT ERROR` z `IdeaInbox`, `IdeaCard` lub `FaithTab`: karta jest usuwana w trakcie sygnału własnego przycisku.
- [ ] **Step 5:** `git add scripts/ui/faith/IdeaCard.gd scripts/ui/faith/IdeaCard.gd.uid scenes/ui/faith/IdeaCard.tscn scripts/ui/faith/IdeaInbox.gd scripts/ui/faith/IdeaInbox.gd.uid scenes/ui/faith/IdeaInbox.tscn scripts/ui/faith/FaithTab.gd scenes/ui/faith/FaithTab.tscn scripts/ui/MainShell.gd tests/ui/test_idea_inbox.gd tests/ui/test_idea_inbox.gd.uid`, commit `feat: skrzynka idei w zakładce Wiara (spec 23)`.

### Task 8: sygnał poza zakładką Wiara

Wiersz ostrzeżeń w nagłówku jest już wypełniony i zmierzony w etapie 3c, więc sygnał trafia na przycisk zakładki.

**Files:**
- Modify: `scripts/ui/TabBar.gd`
- Test: `tests/ui/test_tab_bar.gd`

- [ ] **Step 1: testy.** Dopisz w `tests/ui/test_tab_bar.gd`:

```gdscript
func test_faith_tab_counts_waiting_ideas():
	var state := _make_state()
	add_child_autofree(state)
	var tb := await _instance_tab_bar(state)
	var button: Button = tb.get_node("%FaithButton")
	assert_eq(button.text, UITabBar.LABELS["faith"])
	var width := button.get_combined_minimum_size().x
	var idea := DoctrineManager.new().generate_idea("islam", "western_christianity", state)
	state.pending_ideas.append(idea)
	state.fruitless_returns.append("zoroastrianism")
	tb.refresh()
	assert_eq(button.text, UITabBar.LABELS["faith"] + " (2)")
	assert_eq(button.get_combined_minimum_size().x, width, "licznik nie poszerza przycisku")
	assert_true(tb.get_node("%FaithDot").visible)
	DoctrineManager.new().decide_idea(state, idea, false)
	DoctrineManager.new().dismiss_fruitless_return(state, "zoroastrianism")
	tb.refresh()
	assert_eq(button.text, UITabBar.LABELS["faith"])
	assert_false(tb.get_node("%FaithDot").visible)

func test_faith_tab_is_quiet_for_a_defeated_player():
	var state := _make_state()
	add_child_autofree(state)
	state.pending_ideas.append(DoctrineManager.new().generate_idea("islam", "western_christianity", state))
	state.get_player_religion().defeated_at_turn = 1
	var tb := await _instance_tab_bar(state)
	assert_eq(tb.get_node("%FaithButton").text, UITabBar.LABELS["faith"])
	assert_false(tb.get_node("%FaithDot").visible)
```

- [ ] **Step 2:** `TEST` — FAIL w `test_faith_tab_counts_waiting_ideas`. Drugi test przechodzi od razu; pilnuje, by implementacja go nie zepsuła.
- [ ] **Step 3: implementacja.** `scripts/ui/TabBar.gd`:

```diff
 func refresh() -> void:
 	_refresh_active()
 	_refresh_dots()
+	var waiting := _waiting_ideas()
+	_buttons["faith"].text = LABELS["faith"] + (" (%d)" % waiting if waiting > 0 else "")
```

```diff
 func _should_alert(tab_id: String) -> bool:
 	if state == null:
 		return false
 	var player: Religion = state.get_player_religion()
 	if player == null:
 		return false
-	if tab_id == "world":
+	if tab_id == "faith":
+		return _waiting_ideas() > 0
+	elif tab_id == "world":
```

Po `_should_alert`:

```gdscript
func _waiting_ideas() -> int:
	return 0 if state == null else DoctrineManager.new().inbox_count(state, state.get_player_religion())
```

- [ ] **Step 4:** `TEST` — PASS, 77 / 1099 (wyliczone).
- [ ] **Step 5:** `git add scripts/ui/TabBar.gd tests/ui/test_tab_bar.gd`, commit `feat: liczba czekających idei na przycisku zakładki Wiara (spec 23)`.

## Chunk 3: okno, pomiar i dokumentacja

### Task 9: prawdziwe okno, pomiar po zmianach, dokumentacja

**Files:**
- Modify: `docs/superpowers/specs/23-playable-core-design.md`, `CLAUDE.md`

- [ ] **Step 1:** `TEST` — PASS, potem pętla z Tasku 3, Step 4 (30 razy tylko pliki z losowym AI), bez porażek. Zapisz faktyczną liczbę skryptów i testów z `TEST`.
- [ ] **Step 2: skrypt okna.** Zapisz jako `/tmp/s4-window.gd`:

```gdscript
extends SceneTree

# Prawdziwe okno, etap 4. Argumenty po "--": KATALOG_ZRZUTÓW scholar | missionary.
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
	await _start("western_christianity")
	match scenario:
		"scholar":
			await _scholar()
		"missionary":
			await _missionary()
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
	var what := String(button.name)
	var hit := [false]
	button.pressed.connect(func() -> void: hit[0] = true, CONNECT_ONE_SHOT)
	var p := _center(button)
	_move(p)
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

func _tab_button(node_name: String) -> Button:
	return shell.get_node("%TabBar").get_node(node_name)

func _faith(node_name: String) -> Control:
	return shell.get_node("%FaithTab").get_node(node_name)

func _in_window(control: Control, what: String) -> void:
	_expect(control.is_visible_in_tree() and root.get_visible_rect().encloses(control.get_global_rect()), what)

func _end_turns(count: int) -> void:
	for i in count:
		var button: Button = shell.get_node("%Header").get_node("%EndTurnButton")
		_in_window(button, "Zakończ turę w oknie, tura %d" % gs.current_turn)
		var turn: int = gs.current_turn
		await _click(button)
		_expect(gs.current_turn == turn + 1, "tura %d" % (turn + 1))

func _send_to(religion_id: String) -> void:
	var panel: Control = _faith("%ScholarPanel")
	for button: Button in panel.get_node("%Targets").get_children():
		if button.get_meta("religion_id") == religion_id:
			await _click(button)
	print(panel.get_node("%InfoLabel").text)

func _first_card() -> Control:
	return _faith("%IdeaInbox").get_node("%Cards").get_child(0)

# Przyjmuje pierwszą ideę prawdziwym kliknięciem i sprawdza oś.
func _accept_first() -> void:
	var idea: Idea = gs.pending_ideas[0]
	var player: Religion = gs.get_player_religion()
	var before := player.get_axis(idea.axis)
	print(_first_card().get_node("%BodyLabel").text)
	await _click(_first_card().get_node("%AcceptButton"))
	_expect(is_equal_approx(player.get_axis(idea.axis), clampf(before + idea.delta, 0.0, 100.0)),
		"oś %s: %.1f → %.1f" % [idea.axis, before, player.get_axis(idea.axis)])
	await create_timer(0.6).timeout	# krótka blokada kliknięć po decyzji

# Bez wymuszania stanu: AI i osie są takie jak w zwykłej partii.
func _scholar() -> void:
	await _click(_tab_button("%FaithButton"))
	await _shot("1-start")
	await _send_to("islam")
	for node_name: String in ["%Targets", "%SendButton", "%InfoLabel"]:
		_in_window(_faith("%ScholarPanel").get_node(node_name), node_name + " w oknie bez przewijania")
	await _shot("2-forecast")
	var prestige: int = gs.get_player_religion().prestige
	await _click(_faith("%ScholarPanel").get_node("%SendButton"))
	_expect(gs.get_player_religion().prestige == prestige - DoctrineManager.SCHOLAR_PRESTIGE_COST, "koszt 10")
	await _shot("3-in-transit")
	await _click(_tab_button("%MapButton"))
	await _end_turns(DoctrineManager.SCHOLAR_MISSION_TURNS)
	_expect(gs.pending_ideas.size() == 1, "idea po 3 turach")
	_expect(_tab_button("%FaithButton").text.ends_with("(1)"), "liczba na zakładce")
	await _shot("4-signal-on-map")
	await _click(_tab_button("%FaithButton"))
	_in_window(_first_card(), "karta w oknie")
	await _shot("5-inbox")
	await _accept_first()
	await _shot("6-accepted")
	# Druga wyprawa: nikt nie decyduje, idea przepada po 5 turach.
	await _send_to("islam")
	await _click(_faith("%ScholarPanel").get_node("%SendButton"))
	await _end_turns(DoctrineManager.SCHOLAR_MISSION_TURNS + DoctrineManager.IDEA_LIFETIME_TURNS - 1)
	_expect(gs.pending_ideas.size() == 1, "ostatnia tura: idea jeszcze czeka")
	await _shot("7-last-turn")
	await _end_turns(1)
	_expect(gs.pending_ideas.is_empty(), "idea przepadła")
	# STAN WYMUSZONY: cel upodobnił się w trakcie wyprawy.
	await _send_to("islam")
	await _click(_faith("%ScholarPanel").get_node("%SendButton"))
	await _end_turns(DoctrineManager.SCHOLAR_MISSION_TURNS - 1)
	gs.get_religion("islam").axes = gs.get_player_religion().axes.duplicate()
	await _end_turns(1)
	_expect(gs.fruitless_returns.size() == 1, "powrót bez idei")
	await _shot("8-fruitless")
	await _click(_first_card().get_child(1))
	_expect(gs.fruitless_returns.is_empty(), "komunikat zamknięty")
	finished = true

# STAN WYMUSZONY: tylko zaufanie (w grze rośnie powyżej progu po ok. 70 turach); resztę robi klikanie.
func _missionary() -> void:
	DiplomacyManager.new().get_or_create_relation(gs, "western_christianity", "islam").theological_trust = 40.0
	await _click(_tab_button("%WorldButton"))
	shell.get_node("%WorldTab").preselect_religion("islam")
	await _frames()
	await _click(shell.get_node("%WorldTab").get_node("%ActionPanel").get_node("%MissionariesButton"))
	_expect(gs.missionary_missions.size() == 2, "misjonarze wysłani")
	await _end_turns(DiplomacyManager.MISSIONARIES_TURNS)
	_expect(gs.pending_ideas.size() == 1 and gs.pending_ideas[0].recipient_id == "western_christianity", "tylko idea gracza")
	await _click(_tab_button("%FaithButton"))
	await _shot("1-inbox")
	await _accept_first()
	await _shot("2-accepted")
	finished = true
```

- [ ] **Step 3: okno.** Uruchom kolejno w tle, z wyjściem do pliku, **bez** `--headless`:
  - `godot --path . -s /tmp/s4-window.gd -- "$PWD/cmux-assets/spec-23-stage-4" scholar`
  - `godot --path . -s /tmp/s4-window.gd -- "$PWD/cmux-assets/spec-23-stage-4" missionary`

  Oczekiwane: `okno=[P: (0.0, 0.0), S: (1280.0, 720.0)]`, `KONIEC … doszedł=true błędy=0`, brak `SCRIPT ERROR` i `WATCHDOG`. Skryptu nie uruchamiano; przy błędzie najpierw sprawdź sam skrypt.

  AI jest losowe: islam może w trakcie wyprawy zmienić osie i idea nie musi być równa prognozie. Skrypt porównuje oś z faktyczną ideą, nie z prognozą.

  Obejrzyj wszystkie 10 zrzutów. Sprawdź: teksty po polsku i nieucięte, brak ID w rodzaju `western_christianity`, kropka i „(1)” na zakładce Wiara przy otwartej Mapie, karta idei i „Zakończ turę” w całości w oknie. Błąd wyglądu naprawiaj osobnym cyklem test → poprawka → commit. Zrzutów nie commituj.
- [ ] **Step 4: pomiar po zmianach.** `godot --headless --path . -s /tmp/s4-measure.gd > /tmp/s4-measure-after.log 2>&1`, potem porównaj z `/tmp/s4-measure-before.log`. **Tylko raport, bez strojenia.** Odpowiedz na pytania:
  1. Religie arabskie: czy i w której turze uczeni (`scholars`) albo uczeni z soborami (`both`) spełniają osie „Przyjęcia Islamu” i czy dają zwycięstwo; porównaj z `doctrine`. Przewidywanie do obalenia: sami uczeni nie wystarczą, jeśli idee są przyjmowane od razu. Próg leży 5 punktów od startowych osi islamu, idea powstaje przy różnicy co najmniej 10 i skraca ją najwyżej o 30%, więc zostaje co najmniej 7.
  2. Koptowie (oś D ≥ 85) i Słowianie (A, B ≤ 30): czy uczeni przyspieszają albo psują warunek.
  3. Bierne partie 7 religii: czy nadal nic się nie rozstrzyga przed limitem 200 tur.
  4. Prestiż NPC w turze 101 i najdłuższa hegemonia: przed i po.
  5. Wiersze `kumulacja`: największe przesunięcie osi w jednej turze. Granica bez misjonarzy to 8 + 8 + 10 = 26.

  Jeśli bierna partia kończy się przed turą 200 albo ktoś zaczyna hegemonię, zgłoś to osobno, na początku raportu.
- [ ] **Step 5: spec.** W „Etap 4” przed „### Decyzje otwarte” wstaw podsekcję `### Pomiar po wdrożeniu` z tabelą przed/po dla pięciu pytań (liczby z logów, 10 ziaren na wiersz). Popraw opis, jeśli wdrożenie odbiegło od planu.
- [ ] **Step 6: `CLAUDE.md`.** Liczbę w `# Full suite (currently … tests)` zmień na faktyczną ze Stepu 1. Na końcu akapitu „Spec 23” dopisz:

  > Etap 4: `DoctrineManager.generate_idea(odbiorca, źródło)` przesuwa odbiorcę w stronę źródła i służy też za prognozę w UI; w słowniku misji uczonych `from_religion_id` to wysyłający, czyli odbiorca. Bramka `scholar_block_reason` jest wspólna dla gracza i NPC; idee uczonych i misjonarzy dostarcza `TurnManager._deliver_idea`, a gracz rozstrzyga je przez `decide_idea`.
- [ ] **Step 7:** `TEST` — PASS, liczba jak w Stepie 1. `git add CLAUDE.md docs/superpowers/specs/23-playable-core-design.md`, commit `docs: etap 4 w specu i CLAUDE.md (spec 23)`.
- [ ] **Step 8:** zgłoś użytkownikowi ścieżki zrzutów, faktyczną liczbę testów, wyniki pomiaru, odstępstwa od planu i decyzje otwarte ze specu (kumulacja idei, przestrzelenie źródła).
