# Etap 3: wojna gracza — plan wdrożenia

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Gracz wypowiada wojnę sąsiadowi, atakuje, zawiera pokój za zgodą drugiej strony i ponosi skutki klęski, wszystko z UI.

**Architecture:** `WarManager` dostaje bramki z powodem odmowy (`declare_block_reason`, `attack_block_reason`, `peace_block_reason`), wspólne dla UI, gracza i NPC. Propozycja NPC czeka w `GameState.pending_peace_offers`. UI tylko pyta bramki, wywołuje akcje i pokazuje powody.

**Tech Stack:** Godot 4.6 (lokalnie 4.8), GDScript 2.0, GUT.

**Spec:** `docs/superpowers/specs/23-playable-core-design.md`, sekcja „Etap 3”.

## Zasady

- Identyfikatory w kodzie po angielsku (bez polskich słów, także w transliteracji). Istniejących ID nie zmieniaj. Teksty UI i komentarze po polsku.
- Wcięcia tabulatorami. Sygnały przez `emit_signal("name", ...)`. Węzły przez `%Name`.
- Po dodaniu każdego nowego pliku `.gd` (także testu), przed commitem, uruchom `godot --headless --path . --import`; pliki `.uid` commituj.
- Nowy plik testów, który się nie parsuje, GUT po cichu pomija i kończy z „All tests passed!”. W kroku FAIL oczekiwany jest wtedy `SCRIPT ERROR: Parse Error` w logu i niezmieniona liczba skryptów.
- Oczekiwane po zadaniu (skrypty / testy): Task 1: 64 / 921, Task 2: 65 / 927, Task 3: 66 / 935, Task 4: 67 / 947, Task 5: 68 / 953, Task 6: 70 / 965, Task 7: 70 / 970, Task 8: 71 / 977, Task 9: 72 / 978; Taski 10–11 bez zmian. Mniej oznacza pominięty plik.
- Bloki `diff` są względem stanu po poprzednim zadaniu: `-` usuń, `+` dodaj, reszta to kontekst. Bloki innych typów to cała treść pliku.
- `cmux-assets/` jest nieśledzone: nigdy `git add -A`. Nie commituj cudzych zmian z drzewa roboczego.
- Komenda testów (poniżej `TEST`), około 15 s:
  `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`
- Polecenia na pierwszym planie giną po 120 s; dłuższe (Task 11) uruchamiaj w tle z wyjściem do pliku.
- `tests/engine/test_full_game.gd` ma przechodzić **bez zmian** po każdym zadaniu. Jeśli padnie, zatrzymaj się i zgłoś.
- Każdy commit kończ pustą linią i `Co-Authored-By: Claude Sonnet 5.6 <noreply@anthropic.com>`.
- Stan wyjściowy: 63 / 914, wszystkie PASS.
- Poza zakresem: wymuszony sobór i eksterminacja kleru w UI, agresywniejsze AI, relacje startowe, uwagi UI z etapu 2b, warunek „wojna lub prowincja” dla Koptów, kolejność klęski przy równym zmęczeniu, limit Soboru Pokojowego (decyzje otwarte w specu).

---

## Chunk 1: silnik

### Task 1: spór graniczny i jedna bramka wypowiedzenia wojny

`declare_block_reason` jest jedyną bramką dla gracza i NPC. `border_dispute` stoi zawsze na końcu listy CB, więc AI sięga po nie dopiero, gdy nie ma innego. `shares_border` używa `ProvinceGraph.get_neighbors` (symetryczne); surowe `neighbors` w JSON-ie symetryczne nie jest. Sojusz, zależność wasalna i wspólna koalicja blokują wojnę (`treaty_block_reason`) tak samo gracza i NPC. NPC wypowiada wojnę tylko sąsiadowi; gracz bez granicy dostaje ostrzeżenie przy Rewanżu.

**Files:**
- Modify: `scripts/engine/AIManager.gd`
- Modify: `scripts/engine/War.gd`
- Modify: `scripts/engine/WarManager.gd`
- Modify: `scripts/ui/world/ActionPanel.gd`
- Test: `tests/engine/test_ai_manager.gd`
- Test: `tests/engine/test_war_declaration.gd` (nowy)
- Test: `tests/engine/test_war_manager.gd`
- Test: `tests/ui/test_action_panel.gd`

- [ ] **Step 1: testy**

`tests/engine/test_ai_manager.gd`:

```diff
@@ -339,5 +339,5 @@ func test_choose_war_target_returns_empty_when_rng_above_threshold() -> void:
 
 func test_choose_war_target_picks_highest_tension() -> void:
-	# Setup: Islam with 2 eligible targets — Eastern (tension 80) and Western (tension 90).
+	# Setup: Islam with 2 eligible targets — Eastern (tension 80) and Zoroastrianism (tension 90); oba graniczą.
 	# Seeded RNG seed=13 → first randf()=0.0621 (< 0.2) — gate passes.
 	var gs := _make_state()
@@ -346,5 +346,5 @@ func test_choose_war_target_picks_highest_tension() -> void:
 	var dm := DiplomacyManager.new()
 	dm.get_or_create_relation(gs, "islam", "eastern_christianity").military_tension = 80.0
-	dm.get_or_create_relation(gs, "islam", "western_christianity").military_tension = 90.0
+	dm.get_or_create_relation(gs, "islam", "zoroastrianism").military_tension = 90.0
 	var low_rng := RandomNumberGenerator.new()
 	low_rng.seed = 13
@@ -352,18 +352,17 @@ func test_choose_war_target_picks_highest_tension() -> void:
 	var target := ai.choose_war_target(gs, attacker)
 	assert_false(target.is_empty(), "RNG seed=13 (randf=0.062) → gate passes, target chosen")
-	assert_eq(target["defender_id"], "western_christianity", "Higher tension wins (90 vs 80)")
+	assert_eq(target["defender_id"], "zoroastrianism", "Higher tension wins (90 vs 80)")
 	# CB for Islam is nawrocenie_mieczem (A=70>=65, C=30<=40). Other 3 CBs fail.
 	assert_eq(target["cb"], "nawrocenie_mieczem", "Only available CB for Islam axes is nawrocenie_mieczem")
 
-func test_should_declare_war_false_when_no_cb_available() -> void:
-	# Slavic ma profile A=20, B=25 — żaden z 4 standardowych CBs nie pasuje. Defender bez heresy + bez rewanz → no CB.
+func test_should_declare_war_false_without_shared_border() -> void:
+	# Spec 23: sąsiad ma zawsze CB, więc zamiast braku CB sprawdzamy brak granicy mimo dostępnego CB.
 	var gs := _make_state()
-	var attacker: Religion = gs.get_religion("slavic_paganism")
+	var attacker: Religion = gs.get_religion("islam")
 	attacker.prestige = 50
-	var defender: Religion = gs.get_religion("eastern_christianity")
-	var dm := DiplomacyManager.new()
-	dm.get_or_create_relation(gs, "slavic_paganism", "eastern_christianity").military_tension = 80.0
-	var ai := AIManagerScript.new()
-	assert_false(ai.should_declare_war(attacker, defender, gs))
+	var defender: Religion = gs.get_religion("western_christianity")
+	DiplomacyManager.new().get_or_create_relation(gs, "islam", "western_christianity").military_tension = 80.0
+	assert_false(WarManager.new().declarable_casus_belli(attacker, defender, gs).is_empty())
+	assert_false(AIManagerScript.new().should_declare_war(attacker, defender, gs))
 
 # === Plan 20: should_offer_peace ===
```

`tests/engine/test_war_declaration.gd` (nowy plik):

```gdscript
extends GutTest

const GameStateScript := preload("res://scripts/engine/GameState.gd")

func _state(player_id: String = "slavic_paganism") -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	autofree(gs)
	return gs

func test_every_playable_religion_has_a_casus_belli_against_each_neighbor() -> void:
	var gs := _state()
	var wm := WarManager.new()
	for religion: Religion in gs.all_religions():
		var neighbors := 0
		for other: Religion in gs.all_religions():
			if other == religion:
				continue
			var cbs := wm.available_casus_belli(religion, other, gs)
			if wm.shares_border(religion.id, other.id, gs):
				neighbors += 1
				assert_eq(cbs.back(), WarManager.BORDER_DISPUTE_CB, "%s -> %s" % [religion.id, other.id])
			else:
				assert_false(cbs.has(WarManager.BORDER_DISPUTE_CB), "%s -> %s" % [religion.id, other.id])
		assert_gt(neighbors, 0, religion.id + ": brak sąsiadów")

func test_border_dispute_costs_double_and_gives_no_bonus() -> void:
	var gs := _state()
	var player: Religion = gs.get_player_religion()
	var prestige := player.prestige
	var war := WarManager.new().declare_war("slavic_paganism", "eastern_christianity", "border_dispute", gs)
	assert_not_null(war)
	assert_eq(player.prestige, prestige - 2 * WarManager.DECLARE_WAR_PRESTIGE)
	assert_eq(WarManager.CB_BONUS["border_dispute"], 0.0)

func test_declare_refusal_reasons_cost_nothing() -> void:
	var gs := _state()
	var wm := WarManager.new()
	var player: Religion = gs.get_player_religion()
	assert_eq(wm.declare_block_reason("slavic_paganism", "slavic_paganism", "border_dispute", gs), "invalid")
	assert_eq(wm.declare_block_reason("slavic_paganism", "missing", "border_dispute", gs), "invalid")
	assert_eq(wm.declare_block_reason("slavic_paganism", "islam", "border_dispute", gs), "no_casus_belli")
	player.prestige = 2 * WarManager.DECLARE_WAR_PRESTIGE - 1
	assert_eq(wm.declare_block_reason("slavic_paganism", "eastern_christianity", "border_dispute", gs), "prestige")
	assert_null(wm.declare_war("slavic_paganism", "eastern_christianity", "border_dispute", gs))
	assert_eq(player.prestige, 2 * WarManager.DECLARE_WAR_PRESTIGE - 1)
	player.prestige = 100
	player.defeated_at_turn = 1
	assert_eq(wm.declare_block_reason("slavic_paganism", "eastern_christianity", "border_dispute", gs), "game_over")
	player.defeated_at_turn = -1
	gs.game_outcome = GameOutcome.new()
	assert_eq(wm.declare_block_reason("slavic_paganism", "eastern_christianity", "border_dispute", gs), "game_over")

func test_second_war_between_the_same_pair_is_refused_both_ways() -> void:
	var gs := _state()
	var wm := WarManager.new()
	assert_not_null(wm.declare_war("slavic_paganism", "eastern_christianity", "border_dispute", gs))
	assert_eq(wm.declare_block_reason("slavic_paganism", "eastern_christianity", "border_dispute", gs), "at_war")
	assert_null(wm.declare_war("slavic_paganism", "eastern_christianity", "border_dispute", gs))
	assert_null(wm.declare_war("eastern_christianity", "slavic_paganism", "border_dispute", gs))
	assert_eq(gs.active_wars.size(), 1)
	gs.active_wars.clear()
	assert_not_null(wm.declare_war("eastern_christianity", "slavic_paganism", "border_dispute", gs))

func test_npc_skips_a_casus_belli_it_cannot_afford() -> void:
	var gs := _state()
	var attacker: Religion = gs.get_religion("arabian_paganism")
	var defender: Religion = gs.get_religion("islam")
	DiplomacyManager.new().get_or_create_relation(gs, attacker.id, defender.id).military_tension = 80.0
	attacker.prestige = 2 * WarManager.DECLARE_WAR_PRESTIGE - 1
	assert_false(AIManager.new().should_declare_war(attacker, defender, gs))
	attacker.prestige = 2 * WarManager.DECLARE_WAR_PRESTIGE
	assert_true(AIManager.new().should_declare_war(attacker, defender, gs))

func test_treaties_block_war_both_ways() -> void:
	var gs := _state()
	var wm := WarManager.new()
	var slavs: Religion = gs.get_religion("slavic_paganism")
	var east: Religion = gs.get_religion("eastern_christianity")
	var rel := DiplomacyManager.new().get_or_create_relation(gs, slavs.id, east.id)
	var coalition := Coalition.new()
	coalition.members = [slavs.id, east.id]
	for reason: String in ["alliance", "vassal", "coalition"]:
		rel.alliance_active = reason == "alliance"
		slavs.suzerain_id = east.id if reason == "vassal" else ""
		gs.active_coalitions.clear()
		if reason == "coalition":
			gs.active_coalitions.append(coalition)
		assert_eq(wm.declare_block_reason(slavs.id, east.id, "border_dispute", gs), reason)
		assert_eq(wm.declare_block_reason(east.id, slavs.id, "border_dispute", gs), reason)
		assert_null(wm.declare_war(slavs.id, east.id, "border_dispute", gs))
	gs.active_coalitions.clear()
	assert_eq(wm.declare_block_reason(slavs.id, east.id, "border_dispute", gs), "")
```

`tests/engine/test_war_manager.gd`:

```diff
@@ -158,8 +158,9 @@ func test_cb_stlumienie_herezji_NOT_when_defender_is_not_child() -> void:
 
 func test_cb_empty_when_all_axes_neutral() -> void:
+	# Para bez wspólnej granicy: sąsiad ma zawsze border_dispute (spec 23).
 	var wm := WarManagerScript.new()
 	var gs := _make_state()
 	var att: Religion = gs.get_religion("islam")
-	var def: Religion = gs.get_religion("eastern_christianity")
+	var def: Religion = gs.get_religion("western_christianity")
 	_pin_axes(att, 50.0, 50.0, 50.0, 50.0)
 	_pin_axes(def, 50.0, 50.0, 50.0, 50.0)
@@ -811,5 +812,6 @@ func test_declare_war_rewanz_jednorazowy_second_attempt_fails() -> void:
 	assert_eq(att.interdict_grievance_from_id, "", "grievance from_id zerowane po 1. wojnie")
 	assert_eq(att.interdict_grievance_until, 0, "grievance until zerowane po 1. wojnie")
-	# Druga próba — fail (grievance puste, więc Rewanż nie dostępny)
+	# Druga próba po zakończeniu wojny — fail (grievance puste, więc Rewanż nie dostępny)
+	gs.active_wars.clear()
 	var war2 := wm.declare_war("islam", "western_christianity", "rewanz", gs)
 	assert_null(war2, "kolejna wojna Rewanż blokowana — grievance jednorazowe")
```

`tests/ui/test_action_panel.gd`:

```diff
@@ -142,4 +142,19 @@ func test_rewanz_visible_when_grievance_active():
 	assert_true(p.get_node("%RewanzButton").visible)
 
+func test_rewanz_confirmation_warns_only_without_a_shared_border():
+	for target_id: String in ["western_christianity", "eastern_christianity"]:
+		var state := _make_state()
+		add_child_autofree(state)
+		var player: Religion = state.get_player_religion()
+		player.interdict_grievance_from_id = target_id
+		player.interdict_grievance_until = state.current_turn + 5
+		player.axes["C"] = 20.0
+		var p := await _instance(state, target_id)
+		p.get_node("%RewanzButton").emit_signal("pressed")
+		var text: String = p.get_node("%ConfirmDialog").dialog_text
+		assert_string_contains(text, "Rewanż")
+		assert_eq(text.contains("nie macie wspólnej granicy"), target_id == "western_christianity", target_id)
+		p.get_node("%ConfirmDialog").hide()
+
 func test_grievance_box_visible_when_active():
 	var state := _make_state()
```

- [ ] **Step 2:** `TEST` — FAIL: nowy plik się nie parsuje (`SCRIPT ERROR` w logu), 63 / 915, 2 failing (`test_rewanz_confirmation_warns_only_without_a_shared_border`, `test_should_declare_war_false_without_shared_border`).
- [ ] **Step 3: implementacja**

`scripts/engine/AIManager.gd`:

```diff
@@ -92,33 +92,14 @@ func should_declare_war(attacker: Religion, defender: Religion, state: Node) ->
 	if attacker.defeated_at_turn != -1 or defender.defeated_at_turn != -1:
 		return false
-	if attacker.prestige < WarManager.DECLARE_WAR_PRESTIGE:
-		return false
-	# Already at war?
-	for war: War in state.active_wars:
-		if war.state == "ENDED":
-			continue
-		if (war.attacker_id == attacker.id and war.defender_id == defender.id) \
-				or (war.attacker_id == defender.id and war.defender_id == attacker.id):
-			return false
-	# Alliance check.
-	var dm := DiplomacyManager.new()
-	var rel := dm.get_or_create_relation(state, attacker.id, defender.id)
-	if rel.alliance_active:
-		return false
-	# Suzerain/vassal chain.
-	if attacker.suzerain_id == defender.id or defender.suzerain_id == attacker.id:
+	var wm := WarManager.new()
+	# Bez wspólnej granicy nie ma czego atakować (spec 23).
+	if not wm.shares_border(attacker.id, defender.id, state):
 		return false
-	# Same coalition.
-	for coalition: Coalition in state.active_coalitions:
-		if attacker.id in coalition.members and defender.id in coalition.members:
-			return false
+	var rel := DiplomacyManager.new().get_or_create_relation(state, attacker.id, defender.id)
 	# Tension threshold (próg ostry >=).
 	if rel.military_tension < AI_WAR_TENSION_THRESHOLD:
 		return false
-	# CB available.
-	var wm := WarManager.new()
-	if wm.available_casus_belli(attacker, defender, state).is_empty():
-		return false
-	return true
+	# Traktaty, CB, prestiż na jego koszt i brak trwającej wojny tej pary — wspólna bramka z UI.
+	return not wm.declarable_casus_belli(attacker, defender, state).is_empty()
 
 func choose_war_target(state: Node, attacker: Religion) -> Dictionary:
@@ -140,5 +121,5 @@ func choose_war_target(state: Node, attacker: Religion) -> Dictionary:
 	var defender_rel: Religion = state.get_religion(best_target_id)
 	var wm := WarManager.new()
-	var cbs := wm.available_casus_belli(attacker, defender_rel, state)
+	var cbs := wm.declarable_casus_belli(attacker, defender_rel, state)
 	if cbs.is_empty():
 		return {}
```

`scripts/engine/War.gd`:

```diff
@@ -4,5 +4,5 @@ extends Resource
 @export var attacker_id: String = ""
 @export var defender_id: String = ""
-@export var casus_belli: String = ""		# krucjata | dzihad | wojna_sprawiedliwa | nawrocenie_mieczem | stlumienie_herezji
+@export var casus_belli: String = ""		# krucjata | dzihad | wojna_sprawiedliwa | nawrocenie_mieczem | stlumienie_herezji | rewanz | border_dispute
 @export var state: String = "MOBILIZING"	# MOBILIZING | BATTLING | OCCUPYING | ENDED
 @export var turns_in_state: int = 0
```

`scripts/engine/WarManager.gd`:

```diff
@@ -8,4 +8,6 @@ const WEARINESS_PER_TURN := 3.0
 const WEARINESS_FORCED_PEACE := 90.0
 const DECLARE_WAR_PRESTIGE := 10
+const BORDER_DISPUTE_CB := "border_dispute"
+const BORDER_DISPUTE_COST_MULTIPLIER := 2
 
 # --- Stałe siły militarnej ---
@@ -20,4 +22,5 @@ const CB_BONUS: Dictionary = {
 	"stlumienie_herezji": 0.15,
 	"rewanz": 0.15,
+	"border_dispute": 0.0,
 }
 
@@ -94,4 +97,70 @@ func available_casus_belli(attacker: Religion, defender: Religion, state: Node)
 	   and attacker.get_axis("C") < DiplomacyManager.GRIEVANCE_EKSKLUZYWIZM_THRESHOLD:
 		result.append("rewanz")
+	# Zawsze ostatni: AI bierze pierwszy dostępny, a ten jest najdroższy i bez bonusu (spec 23).
+	if state != null and attacker.id != defender.id and shares_border(attacker.id, defender.id, state):
+		result.append(BORDER_DISPUTE_CB)
+	return result
+
+func shares_border(religion_id: String, other_id: String, state: Node) -> bool:
+	for province: Province in state.province_graph.provinces_with_owner(other_id):
+		if borders_province(religion_id, province.id, state):
+			return true
+	return false
+
+# Graf jest symetryczny; surowe Province.neighbors z JSON nie zawsze.
+func borders_province(religion_id: String, province_id: String, state: Node) -> bool:
+	for neighbor_id: String in state.province_graph.get_neighbors(province_id):
+		if state.province_graph.get_province(neighbor_id).owner == religion_id:
+			return true
+	return false
+
+func find_war(religion_id: String, other_id: String, state: Node) -> War:
+	for war: War in state.active_wars:
+		if war.state == "ENDED":
+			continue
+		if (war.attacker_id == religion_id and war.defender_id == other_id) \
+				or (war.attacker_id == other_id and war.defender_id == religion_id):
+			return war
+	return null
+
+func declare_cost(cb: String) -> int:
+	return DECLARE_WAR_PRESTIGE * BORDER_DISPUTE_COST_MULTIPLIER if cb == BORDER_DISPUTE_CB else DECLARE_WAR_PRESTIGE
+
+# Traktat wykluczający wojnę: "" | "alliance" | "vassal" | "coalition" (wspólne dla gracza i NPC).
+func treaty_block_reason(attacker: Religion, defender: Religion, state: Node) -> String:
+	if DiplomacyManager.new().get_or_create_relation(state, attacker.id, defender.id).alliance_active:
+		return "alliance"
+	if attacker.suzerain_id == defender.id or defender.suzerain_id == attacker.id:
+		return "vassal"
+	for coalition: Coalition in state.active_coalitions:
+		if attacker.id in coalition.members and defender.id in coalition.members:
+			return "coalition"
+	return ""
+
+# "" = można wypowiedzieć; inaczej "invalid" | "game_over" | "at_war" | powód z treaty_block_reason
+# | "no_casus_belli" | "prestige".
+func declare_block_reason(attacker_id: String, defender_id: String, cb: String, state: Node) -> String:
+	var attacker: Religion = state.get_religion(attacker_id)
+	var defender: Religion = state.get_religion(defender_id)
+	if attacker == null or defender == null or attacker_id == defender_id:
+		return "invalid"
+	if state.is_game_over() or attacker.defeated_at_turn != -1:
+		return "game_over"
+	if find_war(attacker_id, defender_id, state) != null:
+		return "at_war"
+	var treaty := treaty_block_reason(attacker, defender, state)
+	if treaty != "":
+		return treaty
+	if not available_casus_belli(attacker, defender, state).has(cb):
+		return "no_casus_belli"
+	if attacker.prestige < declare_cost(cb):
+		return "prestige"
+	return ""
+
+func declarable_casus_belli(attacker: Religion, defender: Religion, state: Node) -> Array[String]:
+	var result: Array[String] = []
+	for cb: String in available_casus_belli(attacker, defender, state):
+		if declare_block_reason(attacker.id, defender.id, cb, state) == "":
+			result.append(cb)
 	return result
 
@@ -108,12 +177,7 @@ func _religion_matches_axis_rules(religion: Religion, rules: Array) -> bool:
 func declare_war(attacker_id: String, defender_id: String, cb: String, state: Node) -> War:
 	var attacker: Religion = state.get_religion(attacker_id)
-	var defender: Religion = state.get_religion(defender_id)
-	if attacker == null or defender == null:
-		return null
-	if not available_casus_belli(attacker, defender, state).has(cb):
-		return null
-	if attacker.prestige < DECLARE_WAR_PRESTIGE:
+	if declare_block_reason(attacker_id, defender_id, cb, state) != "":
 		return null
-	attacker.add_prestige(-DECLARE_WAR_PRESTIGE)
+	attacker.add_prestige(-declare_cost(cb))
 	var war := War.new()
 	war.attacker_id = attacker_id
```

`scripts/ui/world/ActionPanel.gd`:

```diff
@@ -267,5 +267,5 @@ func _vassal_council_tooltip(player: Religion, rel: RelationState) -> String:
 func _rewanz_available(player: Religion, target: Religion) -> bool:
 	var wm := WarManager.new()
-	return "rewanz" in wm.available_casus_belli(player, target, state)
+	return "rewanz" in wm.declarable_casus_belli(player, target, state)
 
 # === Akcje ===
@@ -319,4 +319,6 @@ func _request_confirm(kind: String) -> void:
 	elif kind == "rewanz":
 		_confirm_dialog.dialog_text = "Wypowiedzieć wojnę %s z CB Rewanż? Akcja jednorazowa." % name
+		if not WarManager.new().shares_border(state.player_religion_id, target_id, state):
+			_confirm_dialog.dialog_text += "\nUwaga: nie macie wspólnej granicy, więc nie zaatakujesz żadnej prowincji."
 	_confirm_dialog.popup_centered()
 
```

- [ ] **Step 4:** `godot --headless --path . --import`, potem `TEST` — PASS, 64 / 921. `tests/engine/test_full_game.gd` musi przejść bez zmian: gdy nowe CB rozkręci wojny NPC i test padnie, **zatrzymaj się i zgłoś**, nie zmieniaj progów ani testu.
- [ ] **Step 5:** `git add scripts/engine/AIManager.gd scripts/engine/War.gd scripts/engine/WarManager.gd scripts/ui/world/ActionPanel.gd tests/engine/test_ai_manager.gd tests/engine/test_war_declaration.gd* tests/engine/test_war_manager.gd tests/ui/test_action_panel.gd`, commit `feat: spór graniczny i jedna wojna na parę religii (spec 23)`.

### Task 2: atak z jedną bramką i losowością z ziarnem

`attack_block_reason` zwraca "" albo powód: `game_over`, `war_ended`, `mobilizing`, `occupying`, `used`, `invalid_target`, `occupied`, `not_adjacent`. Ta sama metoda decyduje o graczu i o NPC. `AIManager.choose_attack_target` zmienia sygnaturę na `(war, state)`; stara sprawdzała sąsiedztwo tylko w jedną stronę.

**Files:**
- Modify: `scripts/engine/AIManager.gd`
- Modify: `scripts/engine/TurnManager.gd`
- Modify: `scripts/engine/War.gd`
- Modify: `scripts/engine/WarManager.gd`
- Test: `tests/engine/test_ai_manager.gd`
- Test: `tests/engine/test_war_attack.gd` (nowy)
- Test: `tests/engine/test_war_manager.gd`

- [ ] **Step 1: testy**

`tests/engine/test_ai_manager.gd`:

```diff
@@ -186,40 +186,28 @@ func test_should_attack_in_war_returns_false_when_attacker_defeated() -> void:
 	assert_false(ai.should_attack_in_war(rel, war), "Defeated attacker → false")
 
-# === Plan 19: choose_attack_target ===
+# === Plan 19: choose_attack_target (od spec 23 ta sama bramka co gracz) ===
 
-func test_choose_attack_target_picks_border_adjacent_when_available() -> void:
-	# Slavic atakuje Eastern. Tracja jest jedyną Eastern border-adjacent do panonia (Slavic).
+func test_choose_attack_target_picks_only_bordering_province() -> void:
+	# Tracja jest jedyną prowincją Eastern sąsiadującą ze Słowianami (panonia).
 	var gs := _make_state()
-	var attacker: Religion = gs.get_religion("slavic_paganism")
 	var ai := AIManagerScript.new(_seeded_rng(42))
-	var target := ai.choose_attack_target(gs, attacker, "eastern_christianity")
-	assert_eq(target, "tracja", "Tracja border-adjacent do panonia (Slavic)")
+	assert_eq(ai.choose_attack_target(_make_war("slavic_paganism", "eastern_christianity"), gs), "tracja")
 
-func test_choose_attack_target_falls_back_to_random_when_no_border() -> void:
-	# Slavic atakuje Islam (mezopotamia — non-adjacent do Slavic).
+func test_choose_attack_target_empty_when_no_border() -> void:
 	var gs := _make_state()
-	var attacker: Religion = gs.get_religion("slavic_paganism")
 	var ai := AIManagerScript.new(_seeded_rng(42))
-	var target := ai.choose_attack_target(gs, attacker, "islam")
-	assert_eq(target, "mezopotamia", "Fallback: jedyna Islam province")
+	assert_eq(ai.choose_attack_target(_make_war("slavic_paganism", "islam"), gs), "")
 
-func test_choose_attack_target_returns_empty_when_defender_has_no_provinces() -> void:
+func test_choose_attack_target_empty_when_defender_has_no_provinces() -> void:
 	var gs := _make_state()
-	var attacker: Religion = gs.get_religion("slavic_paganism")
-	# Wyzeruj Islam — ma tylko mezopotamia.
 	gs.province_graph.get_province("mezopotamia").owner = ""
 	var ai := AIManagerScript.new(_seeded_rng(42))
-	var target := ai.choose_attack_target(gs, attacker, "islam")
-	assert_eq(target, "", "Defender 0 provinces → empty target")
+	assert_eq(ai.choose_attack_target(_make_war("zoroastrianism", "islam"), gs), "")
 
-func test_choose_attack_target_skips_non_defender_provinces() -> void:
-	# Target MUSI być defender province (eastern_christianity).
+func test_choose_attack_target_skips_occupied_province() -> void:
 	var gs := _make_state()
-	var attacker: Religion = gs.get_religion("slavic_paganism")
-	var ai := AIManagerScript.new(_seeded_rng(42))
-	var target := ai.choose_attack_target(gs, attacker, "eastern_christianity")
-	var target_prov: Province = gs.province_graph.get_province(target)
-	assert_not_null(target_prov)
-	assert_eq(target_prov.owner, "eastern_christianity", "Target = defender province")
+	var war := _make_war("slavic_paganism", "eastern_christianity")
+	war.contested_provinces = ["tracja"]
+	assert_eq(AIManagerScript.new(_seeded_rng(42)).choose_attack_target(war, gs), "")
 
 # === Plan 20: stałe + should_declare_war ===
```

`tests/engine/test_war_attack.gd` (nowy plik):

```gdscript
extends GutTest

const GameStateScript := preload("res://scripts/engine/GameState.gd")

func _state(player_id: String = "slavic_paganism") -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	autofree(gs)
	return gs

func _war(gs: Node, attacker_id: String = "slavic_paganism", defender_id: String = "eastern_christianity") -> War:
	var war := War.new()
	war.attacker_id = attacker_id
	war.defender_id = defender_id
	war.state = "BATTLING"
	gs.active_wars.append(war)
	return war

func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng

func test_only_bordering_enemy_provinces_can_be_attacked() -> void:
	var gs := _state()
	var wm := WarManager.new()
	var war := _war(gs)
	assert_eq(wm.attackable_provinces(war, gs), ["tracja"] as Array[String])
	assert_eq(wm.attack_block_reason(war, "konstantynopol", gs), "not_adjacent")
	assert_eq(wm.attack_block_reason(war, "kijow", gs), "invalid_target")
	assert_eq(wm.attack_block_reason(war, "mekka", gs), "invalid_target")
	assert_eq(wm.attack_block_reason(war, "missing", gs), "invalid_target")

func test_war_state_blocks_attack() -> void:
	var gs := _state()
	var wm := WarManager.new()
	var war := _war(gs)
	for entry: Array in [["MOBILIZING", "mobilizing"], ["OCCUPYING", "occupying"], ["ENDED", "war_ended"]]:
		war.state = entry[0]
		assert_eq(wm.attack_block_reason(war, "tracja", gs), entry[1])
	war.state = "BATTLING"
	gs.get_player_religion().defeated_at_turn = 1
	assert_eq(wm.attack_block_reason(war, "tracja", gs), "game_over")

func test_one_attack_per_war_per_turn() -> void:
	var gs := _state()
	var wm := WarManager.new()
	var war := _war(gs)
	gs.get_religion("eastern_christianity").prestige = 1000000
	assert_eq(wm.attack_province(war, "tracja", gs, _rng(1))["error"], "")
	assert_eq(war.battles_lost, 1)
	assert_eq(wm.attack_province(war, "tracja", gs, _rng(1))["error"], "used")
	assert_eq(war.battles_lost, 1)
	gs.advance_turn()
	assert_eq(wm.attack_block_reason(war, "tracja", gs), "")

func test_occupation_keeps_the_owner_and_is_not_a_springboard() -> void:
	var gs := _state()
	var wm := WarManager.new()
	var war := _war(gs)
	gs.get_player_religion().prestige = 1000000
	assert_true(wm.attack_province(war, "tracja", gs, _rng(1))["victory"])
	assert_eq(gs.province_graph.get_province("tracja").owner, "eastern_christianity")
	assert_eq(wm.occupied_provinces(war, gs), ["tracja"] as Array[String])
	war.state = "BATTLING"
	gs.advance_turn()
	assert_eq(wm.attack_block_reason(war, "tracja", gs), "occupied")
	assert_eq(wm.attack_block_reason(war, "konstantynopol", gs), "not_adjacent")

func test_same_seed_gives_the_same_battle() -> void:
	var results: Array = []
	for i in 2:
		var gs := _state()
		var war := _war(gs)
		var rng := _rng(7)
		var line: Array[bool] = []
		for turn in 10:
			war.state = "BATTLING"
			war.contested_provinces.clear()
			line.append(WarManager.new().attack_province(war, "tracja", gs, rng)["victory"])
			gs.advance_turn()
		results.append(line)
	assert_eq(results[0], results[1])
	assert_true(results[0].has(true) and results[0].has(false), "seed ma dać oba wyniki")

func test_npc_attack_uses_the_injected_rng() -> void:
	var outcomes: Array = []
	for i in 2:
		seed(i)	 # globalny generator nie może mieć wpływu
		var gs := _state("islam")
		var war := _war(gs)
		var tm := TurnManager.new()
		tm.set_ai_override(AIManager.new(_rng(5)))
		var battles: Array[bool] = []	# wynik bitwy w każdej turze, nie tylko suma
		for turn in 12:
			war.state = "BATTLING"
			war.contested_provinces.clear()
			var won := war.battles_won
			tm._npc_attack_wars(gs)
			gs.advance_turn()
			battles.append(war.battles_won > won)
		assert_eq(war.battles_won + war.battles_lost, 12, "jedna bitwa na turę")
		outcomes.append(battles)
	assert_eq(outcomes[0], outcomes[1])
	assert_true(outcomes[0].has(true) and outcomes[0].has(false), "seed ma dać oba wyniki")
```

`tests/engine/test_war_manager.gd`:

```diff
@@ -317,5 +317,5 @@ func test_attack_province_fails_when_not_in_battling_state() -> void:
 	var war := wm.declare_war("islam", "eastern_christianity", "dzihad", gs)
 	# war.state == "MOBILIZING"
-	var result := wm.attack_province(war, "anatolia", gs)
+	var result := wm.attack_province(war, "lewant", gs)
 	assert_eq(result.get("victory", true), false, "atak w MOBILIZING powinien zwracać victory=false")
 	assert_eq(war.battles_won, 0)
@@ -344,6 +344,7 @@ func test_attack_province_victory_when_attacker_dominates() -> void:
 		war.battles_won = 0
 		war.battles_lost = 0
+		war.last_attack_turn = 0
 		war.state = "BATTLING"
-		var result := wm.attack_province(war, "anatolia", gs)
+		var result := wm.attack_province(war, "lewant", gs)
 		if result["victory"]:
 			wins += 1
@@ -370,6 +371,7 @@ func test_attack_province_loss_when_defender_dominates() -> void:
 		war.battles_won = 0
 		war.battles_lost = 0
+		war.last_attack_turn = 0
 		war.state = "BATTLING"
-		var result := wm.attack_province(war, "anatolia", gs)
+		var result := wm.attack_province(war, "lewant", gs)
 		if result["victory"]:
 			wins += 1
@@ -391,9 +393,9 @@ func test_attack_province_victory_changes_state_to_occupying_and_adds_contested(
 	war.state = "BATTLING"
 	gs.active_wars.append(war)
-	var result := wm.attack_province(war, "anatolia", gs)
+	var result := wm.attack_province(war, "lewant", gs)
 	assert_true(result["victory"])
 	assert_eq(war.state, "OCCUPYING")
 	assert_eq(war.turns_in_state, 0)
-	assert_true(war.contested_provinces.has("anatolia"))
+	assert_true(war.contested_provinces.has("lewant"))
 	assert_eq(war.battles_won, 1)
 
@@ -413,5 +415,5 @@ func test_attack_province_loss_keeps_state_battling_and_no_contested() -> void:
 	war.state = "BATTLING"
 	gs.active_wars.append(war)
-	var result := wm.attack_province(war, "anatolia", gs)
+	var result := wm.attack_province(war, "lewant", gs)
 	assert_false(result["victory"])
 	assert_eq(war.state, "BATTLING")
```

- [ ] **Step 2:** `TEST` — FAIL: `test_war_attack.gd` i `test_ai_manager.gd` się nie parsują, więc GUT pomija oba: 63 / 880, 2 testy FAIL w `test_war_manager.gd`.
- [ ] **Step 3: implementacja**

`scripts/engine/AIManager.gd`:

```diff
@@ -68,19 +68,10 @@ func should_attack_in_war(attacker: Religion, war: War) -> bool:
 	return true
 
-func choose_attack_target(state: Node, attacker: Religion, defender_id: String) -> String:
-	# Plan 19 §5.1: border-adjacent preferred, fallback random defender province.
-	var defender_provs: Array[Province] = state.province_graph.provinces_with_owner(defender_id)
-	if defender_provs.is_empty():
+func choose_attack_target(war: War, state: Node) -> String:
+	# Spec 23: NPC ma te same reguły ataku co gracz — brak celu przy granicy = brak ataku.
+	var targets := WarManager.new().attackable_provinces(war, state)
+	if targets.is_empty():
 		return ""
-	var border_candidates: Array[String] = []
-	for d_prov: Province in defender_provs:
-		for neighbor_id: String in d_prov.neighbors:
-			var neighbor: Province = state.province_graph.get_province(neighbor_id)
-			if neighbor != null and neighbor.owner == attacker.id:
-				border_candidates.append(d_prov.id)
-				break  # 1 entry per defender province
-	if not border_candidates.is_empty():
-		return border_candidates[rng.randi() % border_candidates.size()]
-	return defender_provs[rng.randi() % defender_provs.size()].id
+	return targets[rng.randi() % targets.size()]
 
 func should_declare_war(attacker: Religion, defender: Religion, state: Node) -> bool:
```

`scripts/engine/TurnManager.gd`:

```diff
@@ -130,7 +130,7 @@ func _npc_attack_wars(state: Node) -> void:
 		if not ai.should_attack_in_war(attacker, war):
 			continue
-		var target_id: String = ai.choose_attack_target(state, attacker, war.defender_id)
+		var target_id: String = ai.choose_attack_target(war, state)
 		if target_id != "":
-			wm.attack_province(war, target_id, state)
+			wm.attack_province(war, target_id, state, ai.rng)
 
 func _npc_offer_peace(state: Node) -> void:
```

`scripts/engine/War.gd`:

```diff
@@ -10,3 +10,4 @@ extends Resource
 @export var battles_won: int = 0
 @export var battles_lost: int = 0
+@export var last_attack_turn: int = 0		# max jeden atak na wojnę w turze (spec 23)
 @export var outcome: String = ""			# "" | WIN | LOSS | DRAW (po ENDED)
```

`scripts/engine/WarManager.gd`:

```diff
@@ -320,18 +320,59 @@ func resolve_defeat(event: DefeatEvent, option_index: int, state: Node) -> void:
 	state.pending_defeat_events.erase(event)
 
-func attack_province(war: War, province_id: String, state: Node) -> Dictionary:
-	if war.state != "BATTLING":
-		return {"victory": false, "atk_str": 0.0, "def_str": 0.0, "p_win": 0.0, "error": "not_battling"}
+# Prowincje zdobyte w tej wojnie i nadal należące do obrońcy. Okupacja nie zmienia właściciela;
+# prowincja przejęta w schizmie albo innej wojnie przestaje być okupowana (spec 23).
+func occupied_provinces(war: War, state: Node) -> Array[String]:
+	var result: Array[String] = []
+	for province_id: String in war.contested_provinces:
+		var province: Province = state.province_graph.get_province(province_id)
+		if province != null and province.owner == war.defender_id:
+			result.append(province_id)
+	return result
+
+# "" = można atakować; inaczej "game_over" | "war_ended" | "mobilizing" | "occupying" | "used"
+# | "invalid_target" | "occupied" | "not_adjacent". Wspólna bramka gracza, AI i UI.
+func attack_block_reason(war: War, province_id: String, state: Node) -> String:
 	var attacker: Religion = state.get_religion(war.attacker_id)
-	var defender: Religion = state.get_religion(war.defender_id)
+	if state.is_game_over() or (attacker != null and attacker.defeated_at_turn != -1):
+		return "game_over"
+	match war.state:
+		"ENDED": return "war_ended"
+		"MOBILIZING": return "mobilizing"
+		"OCCUPYING": return "occupying"
+	if war.last_attack_turn == state.current_turn:
+		return "used"
 	var target: Province = state.province_graph.get_province(province_id)
-	if attacker == null or defender == null or target == null:
-		return {"victory": false, "atk_str": 0.0, "def_str": 0.0, "p_win": 0.0, "error": "invalid_target"}
-	var atk_str := compute_army_strength(attacker, target, war, state)
-	var def_str := compute_army_strength(defender, target, war, state)
+	if attacker == null or target == null or target.owner != war.defender_id \
+			or state.get_religion(war.defender_id) == null:
+		return "invalid_target"
+	if occupied_provinces(war, state).has(province_id):
+		return "occupied"
+	if not borders_province(war.attacker_id, province_id, state):
+		return "not_adjacent"
+	return ""
+
+func attackable_provinces(war: War, state: Node) -> Array[String]:
+	var result: Array[String] = []
+	for province: Province in state.province_graph.provinces_with_owner(war.defender_id):
+		if attack_block_reason(war, province.id, state) == "":
+			result.append(province.id)
+	return result
+
+func win_chance(war: War, province_id: String, state: Node) -> float:
+	var target: Province = state.province_graph.get_province(province_id)
+	var atk_str := compute_army_strength(state.get_religion(war.attacker_id), target, war, state)
+	var def_str := compute_army_strength(state.get_religion(war.defender_id), target, war, state)
 	var total := atk_str + def_str
-	var p_win := 0.5 if total <= 0.0 else atk_str / total
-	var roll := randf()
+	return 0.5 if total <= 0.0 else atk_str / total
+
+# rng == null: globalny randf(); testy i AI podają własny, seedowany.
+func attack_province(war: War, province_id: String, state: Node, rng: RandomNumberGenerator = null) -> Dictionary:
+	var reason := attack_block_reason(war, province_id, state)
+	if reason != "":
+		return {"victory": false, "p_win": 0.0, "error": reason}
+	var p_win := win_chance(war, province_id, state)
+	var roll := randf() if rng == null else rng.randf()
 	var victory := roll < p_win
+	war.last_attack_turn = state.current_turn
 	if victory:
 		war.battles_won += 1
@@ -342,5 +383,5 @@ func attack_province(war: War, province_id: String, state: Node) -> Dictionary:
 	else:
 		war.battles_lost += 1
-	return {"victory": victory, "atk_str": atk_str, "def_str": def_str, "p_win": p_win}
+	return {"victory": victory, "p_win": p_win, "error": ""}
 
 func _has_holy_war_ally(religion: Religion, state: Node) -> bool:
```

- [ ] **Step 4:** `godot --headless --path . --import`, potem `TEST` — PASS, 65 / 927. 
- [ ] **Step 5:** `git add scripts/engine/AIManager.gd scripts/engine/TurnManager.gd scripts/engine/War.gd scripts/engine/WarManager.gd tests/engine/test_ai_manager.gd tests/engine/test_war_attack.gd* tests/engine/test_war_manager.gd`, commit `feat: jeden atak na turę na sąsiednią prowincję (spec 23)`.

### Task 3: rozliczenie okupacji i flaga Słowian

Okupację zapisuje tylko `War.contested_provinces`; właściciel zmienia się dopiero przy aneksji. Dotąd aneksję wywoływał wyłącznie `TurnManager._npc_offer_peace`, a `force_loss` niczego nie zabierał. `offer_peace` zmienia nazwę na `conclude_peace`, bo kończy wojnę bezwarunkowo; propozycja ze zgodą powstaje w Tasku 4. Prowincja, która w trakcie wojny zmieniła właściciela, znika z `contested_provinces` przy najbliższym rozliczeniu tury, więc bez nowej bitwy nie wraca do okupacji.

**Files:**
- Modify: `scripts/engine/DefeatEvent.gd`
- Modify: `scripts/engine/TurnManager.gd`
- Modify: `scripts/engine/WarManager.gd`
- Test: `tests/engine/test_victory_manager_flags.gd`
- Test: `tests/engine/test_war_manager.gd`
- Test: `tests/engine/test_war_outcome.gd` (nowy)

- [ ] **Step 1: testy**

`tests/engine/test_victory_manager_flags.gd`:

```diff
@@ -617,5 +617,5 @@ func test_slavic_successful_defense_secures_groves() -> void:
 	war.battles_lost = 1
 	gs.active_wars.append(war)
-	WarManager.new().offer_peace(war, {}, gs)
+	WarManager.new().conclude_peace(war, {}, gs)
 	assert_true(gs.get_religion("slavic_paganism").groves_secured)
 
@@ -626,5 +626,5 @@ func test_slavic_peace_without_battle_does_not_secure() -> void:
 	war.defender_id = "slavic_paganism"
 	gs.active_wars.append(war)
-	WarManager.new().offer_peace(war, {}, gs)
+	WarManager.new().conclude_peace(war, {}, gs)
 	assert_false(gs.get_religion("slavic_paganism").groves_secured)
 
@@ -635,5 +635,5 @@ func test_slavic_white_peace_as_attacker_does_not_secure() -> void:
 	war.defender_id = "eastern_christianity"
 	gs.active_wars.append(war)
-	WarManager.new().offer_peace(war, {}, gs)
+	WarManager.new().conclude_peace(war, {}, gs)
 	assert_false(gs.get_religion("slavic_paganism").groves_secured)
 
```

`tests/engine/test_war_manager.gd`:

```diff
@@ -438,5 +438,5 @@ func test_offer_peace_annexation_wypedz_zeros_population_and_changes_owner() ->
 	assert_gt(pop_before, 0)
 	var war := _make_battling_war(gs, "islam", "eastern_christianity", ["anatolia"])
-	var ok := wm.offer_peace(war, {
+	var ok := wm.conclude_peace(war, {
 		"annexation": {"provinces": ["anatolia"], "policy": "wypedz"}
 	}, gs)
@@ -453,5 +453,5 @@ func test_offer_peace_annexation_nawracaj_keeps_population_and_changes_owner() -
 	var pop_before := anatolia.population
 	var war := _make_battling_war(gs, "islam", "eastern_christianity", ["anatolia"])
-	var ok := wm.offer_peace(war, {
+	var ok := wm.conclude_peace(war, {
 		"annexation": {"provinces": ["anatolia"], "policy": "nawracaj"}
 	}, gs)
@@ -469,5 +469,5 @@ func test_offer_peace_annexation_zasymiluj_shifts_attacker_axis_C() -> void:
 	var pop_before := anatolia.population
 	var war := _make_battling_war(gs, "islam", "eastern_christianity", ["anatolia"])
-	var ok := wm.offer_peace(war, {
+	var ok := wm.conclude_peace(war, {
 		"annexation": {"provinces": ["anatolia"], "policy": "zasymiluj"}
 	}, gs)
@@ -485,5 +485,5 @@ func test_offer_peace_annexation_only_contested_provinces() -> void:
 	# war.contested = ["anatolia"]; terms próbuje aneksować ["anatolia", "lewant"]
 	var war := _make_battling_war(gs, "islam", "eastern_christianity", ["anatolia"])
-	var ok := wm.offer_peace(war, {
+	var ok := wm.conclude_peace(war, {
 		"annexation": {"provinces": ["anatolia", "lewant"], "policy": "wypedz"}
 	}, gs)
@@ -496,5 +496,5 @@ func test_offer_peace_empty_terms_ends_war_as_draw() -> void:
 	var gs := _make_state()
 	var war := _make_battling_war(gs, "islam", "eastern_christianity", [])
-	var ok := wm.offer_peace(war, {}, gs)
+	var ok := wm.conclude_peace(war, {}, gs)
 	assert_true(ok)
 	assert_eq(war.state, "ENDED")
@@ -506,5 +506,5 @@ func test_offer_peace_removes_war_from_active_wars() -> void:
 	var war := _make_battling_war(gs, "islam", "eastern_christianity", ["anatolia"])
 	assert_eq(gs.active_wars.size(), 1)
-	wm.offer_peace(war, {"annexation": {"provinces": ["anatolia"], "policy": "nawracaj"}}, gs)
+	wm.conclude_peace(war, {"annexation": {"provinces": ["anatolia"], "policy": "nawracaj"}}, gs)
 	assert_eq(gs.active_wars.size(), 0, "wojna ENDED powinna być usunięta z active_wars")
 
@@ -515,5 +515,5 @@ func test_offer_peace_forced_council_shifts_defender_axis() -> void:
 	_pin_axes(def, 50.0, 50.0, 50.0, 50.0)
 	var war := _make_battling_war(gs, "islam", "eastern_christianity", ["anatolia"])
-	var ok := wm.offer_peace(war, {
+	var ok := wm.conclude_peace(war, {
 		"annexation": {"provinces": ["anatolia"], "policy": "nawracaj"},
 		"forced_council": {"axis": "A", "delta": 8.0}
@@ -528,5 +528,5 @@ func test_offer_peace_forced_council_negative_delta() -> void:
 	_pin_axes(def, 50.0, 50.0, 50.0, 50.0)
 	var war := _make_battling_war(gs, "islam", "eastern_christianity", [])
-	wm.offer_peace(war, {
+	wm.conclude_peace(war, {
 		"forced_council": {"axis": "B", "delta": -10.0}
 	}, gs)
@@ -539,5 +539,5 @@ func test_offer_peace_forced_council_without_annexation_still_works() -> void:
 	_pin_axes(def, 60.0, 60.0, 60.0, 60.0)
 	var war := _make_battling_war(gs, "islam", "eastern_christianity", [])
-	wm.offer_peace(war, {
+	wm.conclude_peace(war, {
 		"forced_council": {"axis": "D", "delta": 5.0}
 	}, gs)
@@ -552,5 +552,5 @@ func test_offer_peace_clergy_extermination_removes_faction() -> void:
 	assert_eq(def.factions.size(), 3)
 	var war := _make_battling_war(gs, "islam", "eastern_christianity", [])
-	wm.offer_peace(war, {
+	wm.conclude_peace(war, {
 		"clergy_extermination": {"faction_id": "hezychazm"}
 	}, gs)
@@ -569,5 +569,5 @@ func test_offer_peace_clergy_extermination_redistributes_influence() -> void:
 	var hez_influence := def.get_faction("hezychazm").influence
 	var war := _make_battling_war(gs, "islam", "eastern_christianity", [])
-	wm.offer_peace(war, {
+	wm.conclude_peace(war, {
 		"clergy_extermination": {"faction_id": "hezychazm"}
 	}, gs)
@@ -582,5 +582,5 @@ func test_offer_peace_clergy_extermination_invalid_faction_noop() -> void:
 	var size_before := def.factions.size()
 	var war := _make_battling_war(gs, "islam", "eastern_christianity", [])
-	wm.offer_peace(war, {
+	wm.conclude_peace(war, {
 		"clergy_extermination": {"faction_id": "nieistnieje"}
 	}, gs)
@@ -596,5 +596,5 @@ func test_offer_peace_clergy_extermination_last_faction_just_removes() -> void:
 	var only_id: String = def.factions[0].id
 	var war := _make_battling_war(gs, "islam", "eastern_christianity", [])
-	wm.offer_peace(war, {
+	wm.conclude_peace(war, {
 		"clergy_extermination": {"faction_id": only_id}
 	}, gs)
```

`tests/engine/test_war_outcome.gd` (nowy plik):

```gdscript
extends GutTest

const GameStateScript := preload("res://scripts/engine/GameState.gd")
const TRACJA_TERMS := {"annexation": {"provinces": ["tracja"], "policy": "nawracaj"}}

func _state(player_id: String = "slavic_paganism") -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	autofree(gs)
	return gs

# Wojna Słowian z Bizancjum po wygranej bitwie o Trację, stoczonej przez silnik.
func _war_with_occupied_tracja(gs: Node) -> War:
	var war := War.new()
	war.attacker_id = "slavic_paganism"
	war.defender_id = "eastern_christianity"
	war.state = "BATTLING"
	gs.active_wars.append(war)
	var slavs: Religion = gs.get_religion("slavic_paganism")
	var prestige := slavs.prestige
	slavs.prestige = 1000000
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	assert_true(WarManager.new().attack_province(war, "tracja", gs, rng)["victory"])
	slavs.prestige = prestige
	return war

func _owner(gs: Node, province_id: String) -> String:
	return gs.province_graph.get_province(province_id).owner

func test_annexation_skips_a_province_lost_to_a_schism() -> void:
	var gs := _state()
	var war := _war_with_occupied_tracja(gs)
	var east: Religion = gs.get_religion("eastern_christianity")
	# Tracja przechodzi do religii potomnej, która nie bierze udziału w wojnie.
	var child := SchismManager.new().trigger_schism(east.get_faction("patriarchowie"), east, gs)
	gs.province_graph.get_province("tracja").owner = child.id
	assert_eq(WarManager.new().occupied_provinces(war, gs).size(), 0)
	WarManager.new().conclude_peace(war, TRACJA_TERMS, gs)
	assert_eq(_owner(gs, "tracja"), child.id)
	assert_eq(war.outcome, "DRAW")

func test_province_lost_and_regained_needs_a_new_battle() -> void:
	var gs := _state()
	var war := _war_with_occupied_tracja(gs)
	var tracja: Province = gs.province_graph.get_province("tracja")
	TurnManager.new()._process_active_wars(gs)
	assert_eq(war.contested_provinces, ["tracja"] as Array[String], "trwająca okupacja zostaje")
	tracja.owner = "islam"
	TurnManager.new()._process_active_wars(gs)
	tracja.owner = "eastern_christianity"
	assert_eq(WarManager.new().occupied_provinces(war, gs).size(), 0)

func test_white_peace_returns_the_occupation() -> void:
	var gs := _state()
	var war := _war_with_occupied_tracja(gs)
	WarManager.new().conclude_peace(war, {}, gs)
	assert_eq(_owner(gs, "tracja"), "eastern_christianity")
	assert_eq(war.outcome, "DRAW")

func test_defender_collapse_gives_the_occupation_to_the_attacker() -> void:
	var gs := _state()
	var war := _war_with_occupied_tracja(gs)
	WarManager.new().force_loss(war, "eastern_christianity", gs)
	assert_eq(_owner(gs, "tracja"), "slavic_paganism")
	assert_eq(gs.pending_defeat_events[0].lost_provinces, ["tracja"] as Array[String])
	assert_eq(gs.active_wars.size(), 0)

func test_attacker_collapse_loses_the_occupation() -> void:
	var gs := _state()
	var war := _war_with_occupied_tracja(gs)
	WarManager.new().force_loss(war, "slavic_paganism", gs)
	assert_eq(_owner(gs, "tracja"), "eastern_christianity")
	assert_false(gs.get_religion("slavic_paganism").groves_secured)

func test_annexation_secures_the_groves() -> void:
	var gs := _state()
	WarManager.new().conclude_peace(_war_with_occupied_tracja(gs), TRACJA_TERMS, gs)
	assert_eq(_owner(gs, "tracja"), "slavic_paganism")
	assert_true(gs.get_religion("slavic_paganism").groves_secured)

func test_defender_collapse_after_a_lost_battle_secures_the_groves() -> void:
	var gs := _state()
	var war := War.new()
	war.attacker_id = "slavic_paganism"
	war.defender_id = "eastern_christianity"
	war.battles_lost = 1	# bitwa bez zdobyczy: liczy się sama wymuszona porażka
	gs.active_wars.append(war)
	WarManager.new().force_loss(war, "eastern_christianity", gs)
	assert_true(gs.get_religion("slavic_paganism").groves_secured)

func test_slavic_defender_losing_a_province_in_collapse_does_not_secure() -> void:
	var gs := _state()
	var war := War.new()
	war.attacker_id = "eastern_christianity"
	war.defender_id = "slavic_paganism"
	war.battles_won = 1
	war.contested_provinces = ["panonia"]
	gs.active_wars.append(war)
	WarManager.new().force_loss(war, "slavic_paganism", gs)
	assert_eq(_owner(gs, "panonia"), "eastern_christianity")
	assert_false(gs.get_religion("slavic_paganism").groves_secured)
```

- [ ] **Step 2:** `TEST` — FAIL: `test_war_manager.gd` się nie parsuje (brak `conclude_peace`): 65 / 867, 9 testów FAIL w `test_war_outcome.gd` i `test_victory_manager_flags.gd`.
- [ ] **Step 3: implementacja**

`scripts/engine/DefeatEvent.gd`:

```diff
@@ -5,3 +5,4 @@ extends Resource
 @export var opponent_id: String = ""
 @export var cb: String = ""
+@export var lost_provinces: Array[String] = []	 # przejęte przez zwycięzcę przy klęsce
 @export var options: Array = []	 # Array[Dictionary]: {label: String, axis: String, delta: float}
```

`scripts/engine/TurnManager.gd`:

```diff
@@ -148,5 +148,5 @@ func _npc_offer_peace(state: Node) -> void:
 			if ai.should_offer_peace(war, war.attacker_id, state):
 				var terms := ai.compose_peace_terms(war, war.attacker_id, state)
-				wm.offer_peace(war, terms, state)
+				wm.conclude_peace(war, terms, state)
 				continue
 		if war.state == "ENDED":
@@ -156,5 +156,5 @@ func _npc_offer_peace(state: Node) -> void:
 			if ai.should_offer_peace(war, war.defender_id, state):
 				var terms := ai.compose_peace_terms(war, war.defender_id, state)
-				wm.offer_peace(war, terms, state)
+				wm.conclude_peace(war, terms, state)
 
 func _npc_declare_wars(state: Node) -> void:
@@ -217,4 +217,6 @@ func _process_active_wars(state: Node) -> void:
 	var still_active: Array[War] = []
 	for war: War in state.active_wars:
+		# Prowincja utracona w trakcie wojny nie wraca do okupacji bez nowej bitwy (spec 23).
+		war.contested_provinces = wm.occupied_provinces(war, state)
 		war.turns_in_state += 1
 		if war.state == "MOBILIZING" and war.turns_in_state >= WarManager.MOBILIZATION_TURNS:
```

`scripts/engine/WarManager.gd`:

```diff
@@ -230,5 +230,6 @@ func compute_army_strength(religion: Religion, target_province: Province, war: W
 	return strength
 
-func offer_peace(war: War, terms: Dictionary, state: Node) -> bool:
+# Kończy wojnę na podanych warunkach, bez pytania drugiej strony (zgodę sprawdza propose_peace).
+func conclude_peace(war: War, terms: Dictionary, state: Node) -> bool:
 	if war.state == "ENDED":
 		return false
@@ -248,19 +249,22 @@ func offer_peace(war: War, terms: Dictionary, state: Node) -> bool:
 		var faction_id: String = ce.get("faction_id", "")
 		_apply_clergy_extermination(war, faction_id, state)
-	war.state = "ENDED"
-	war.outcome = "WIN" if war.contested_provinces.size() > 0 else "DRAW"
-	state.active_wars.erase(war)
+	_end_war(war, "WIN" if annexed > 0 else "DRAW", state)
 	VictoryManager.new().record_war_result(war, "", annexed, state)
 	return true
 
+# Okupacja nie zmieniała właściciela, więc bez aneksji prowincje po prostu zostają u obrońcy.
+func _end_war(war: War, outcome: String, state: Node) -> void:
+	war.state = "ENDED"
+	war.outcome = outcome
+	state.active_wars.erase(war)
+
 func _apply_annexation(war: War, province_ids: Array, policy: String, state: Node) -> int:
 	var attacker: Religion = state.get_religion(war.attacker_id)
 	var taken := 0
+	var occupied := occupied_provinces(war, state)
 	for province_id in province_ids:
-		if not war.contested_provinces.has(province_id):
-			continue  # tylko prowincje faktycznie okupowane
+		if not occupied.has(province_id):
+			continue  # tylko okupowane i nadal należące do obrońcy
 		var province: Province = state.province_graph.get_province(province_id)
-		if province == null:
-			continue
 		province.owner = war.attacker_id
 		taken += 1
@@ -298,7 +302,10 @@ func force_loss(war: War, loser_id: String, state: Node) -> void:
 	if war.state == "ENDED":
 		return
-	war.state = "ENDED"
-	war.outcome = "LOSS"
-	state.active_wars.erase(war)
+	# Spec 23: po klęsce obrońcy atakujący bierze okupację; po klęsce atakującego okupacja przepada.
+	var lost: Array[String] = []
+	if loser_id == war.defender_id:
+		lost = occupied_provinces(war, state)
+	var annexed := _apply_annexation(war, lost, "nawracaj", state)
+	_end_war(war, "LOSS", state)
 	var winner_id: String = war.defender_id if loser_id == war.attacker_id else war.attacker_id
 	var ev := DefeatEvent.new()
@@ -306,7 +313,8 @@ func force_loss(war: War, loser_id: String, state: Node) -> void:
 	ev.opponent_id = winner_id
 	ev.cb = war.casus_belli
+	ev.lost_provinces = lost
 	ev.options = DEFEAT_OPTIONS.duplicate(true)
 	state.pending_defeat_events.append(ev)
-	VictoryManager.new().record_war_result(war, loser_id, 0, state)
+	VictoryManager.new().record_war_result(war, loser_id, annexed, state)
 
 func resolve_defeat(event: DefeatEvent, option_index: int, state: Node) -> void:
```

- [ ] **Step 4:** `godot --headless --path . --import`, potem `TEST` — PASS, 66 / 935. 
- [ ] **Step 5:** `git add scripts/engine/DefeatEvent.gd scripts/engine/TurnManager.gd scripts/engine/WarManager.gd tests/engine/test_victory_manager_flags.gd tests/engine/test_war_manager.gd tests/engine/test_war_outcome.gd*`, commit `feat: rozliczenie okupacji po pokoju i klęsce (spec 23)`.

### Task 4: pokój za zgodą drugiej strony i propozycje NPC

Cykl życia propozycji NPC do gracza (`GameState.pending_peace_offers`): UI nie pozwala zakończyć tury bez odpowiedzi (Task 8), a zapasowo silnik usuwa propozycję bez odpowiedzi na początku następnego `process_turn`; z końcem wojny usuwa ją `_end_war`, po zmianie właściciela żądanych prowincji unieważnia ją `is_offer_valid`, `reset()` czyści listę. Ponowienie najwcześniej po `PEACE_OFFER_COOLDOWN_TURNS`, inaczej okienko wyskakiwałoby co turę. Religią pokonanego gracza rządzą reguły NPC także po stronie proponującego.

**Files:**
- Modify: `scripts/engine/AIManager.gd`
- Modify: `scripts/engine/GameState.gd`
- Create: `scripts/engine/PeaceOffer.gd`
- Modify: `scripts/engine/TurnManager.gd`
- Modify: `scripts/engine/War.gd`
- Modify: `scripts/engine/WarManager.gd`
- Test: `tests/engine/test_game_state.gd`
- Test: `tests/engine/test_peace_offers.gd` (nowy)
- Test: `tests/engine/test_turn_manager.gd`

- [ ] **Step 1: testy**

`tests/engine/test_game_state.gd`:

```diff
@@ -115,4 +115,10 @@ func test_reset_clears_pending_defeat_events():
 	assert_eq(gs.pending_defeat_events.size(), 0)
 
+func test_reset_clears_pending_peace_offers():
+	var gs := _fresh_state()
+	gs.pending_peace_offers.append(PeaceOffer.new())
+	gs.reset()
+	assert_eq(gs.pending_peace_offers.size(), 0)
+
 func test_reset_clears_relations():
 	var gs := _fresh_state()
```

`tests/engine/test_peace_offers.gd` (nowy plik):

```gdscript
extends GutTest

const GameStateScript := preload("res://scripts/engine/GameState.gd")

# Nie wypowiada nowych wojen i nie atakuje, więc zmienia się tylko zmęczenie.
class IdleAI extends AIManager:
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false
	func should_attack_in_war(_attacker: Religion, _war: War) -> bool:
		return false
	func choose_war_target(_state: Node, _attacker: Religion) -> Dictionary:
		return {}

func _state(player_id: String) -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	autofree(gs)
	return gs

# Słowianie atakują Bizancjum i okupują Trację.
func _war(gs: Node, occupied: bool = true) -> War:
	var war := War.new()
	war.attacker_id = "slavic_paganism"
	war.defender_id = "eastern_christianity"
	war.state = "BATTLING"
	war.battles_won = 1
	if occupied:
		war.contested_provinces = ["tracja"]
	gs.active_wars.append(war)
	return war

func _turn(gs: Node) -> void:
	var tm := TurnManager.new()
	tm.set_ai_override(IdleAI.new())
	tm.process_turn(gs)

func test_npc_accepts_white_peace_above_40_and_annexation_above_60() -> void:
	var gs := _state("slavic_paganism")
	var wm := WarManager.new()
	var war := _war(gs)
	var east: Religion = gs.get_religion("eastern_christianity")
	var annex := wm.annexation_terms(war, gs)
	east.war_weariness = 40.0
	assert_eq(wm.peace_block_reason(war, "slavic_paganism", {}, gs), "refused")
	assert_false(wm.propose_peace(war, "slavic_paganism", {}, gs))
	assert_eq(war.state, "BATTLING")
	east.war_weariness = 41.0
	assert_eq(wm.peace_block_reason(war, "slavic_paganism", {}, gs), "")
	east.war_weariness = 60.0
	assert_eq(wm.peace_block_reason(war, "slavic_paganism", annex, gs), "refused")
	east.war_weariness = 61.0
	assert_true(wm.propose_peace(war, "slavic_paganism", annex, gs))
	assert_eq(gs.province_graph.get_province("tracja").owner, "slavic_paganism")
	assert_eq(gs.active_wars.size(), 0)

func test_only_the_attacker_can_demand_occupied_provinces() -> void:
	var gs := _state("eastern_christianity")
	var wm := WarManager.new()
	var war := _war(gs)
	assert_eq(wm.peace_block_reason(war, "eastern_christianity", wm.annexation_terms(war, gs), gs), "not_attacker")
	assert_eq(wm.peace_block_reason(war, "islam", {}, gs), "invalid")
	war.contested_provinces.clear()
	assert_eq(wm.peace_block_reason(war, "slavic_paganism", wm.annexation_terms(war, gs), gs), "no_occupation")

func test_npc_without_provinces_accepts_any_peace() -> void:
	var gs := _state("slavic_paganism")
	var war := _war(gs, false)
	for province: Province in gs.province_graph.provinces_with_owner("eastern_christianity"):
		province.owner = "islam"
	assert_eq(WarManager.new().peace_block_reason(war, "slavic_paganism", {}, gs), "")

func test_npc_war_continues_until_the_other_npc_consents() -> void:
	var gs := _state("islam")
	var war := _war(gs)
	_turn(gs)
	assert_eq(war.state, "BATTLING", "obrońca nie jest zmęczony")
	gs.get_religion("eastern_christianity").war_weariness = 60.0	# +3 w turze
	_turn(gs)
	assert_eq(war.state, "ENDED")
	assert_eq(gs.province_graph.get_province("tracja").owner, "slavic_paganism")
	assert_eq(gs.pending_peace_offers.size(), 0)

func test_offer_to_the_player_waits_for_the_answer() -> void:
	var gs := _state("eastern_christianity")
	var war := _war(gs)
	_turn(gs)
	assert_eq(gs.pending_peace_offers.size(), 1)
	assert_eq(gs.province_graph.get_province("tracja").owner, "eastern_christianity")
	assert_true(WarManager.new().answer_peace_offer(gs.pending_peace_offers[0], true, gs))
	assert_eq(gs.province_graph.get_province("tracja").owner, "slavic_paganism")
	assert_eq(war.state, "ENDED")
	assert_eq(gs.pending_peace_offers.size(), 0)

func test_rejected_offer_returns_after_the_cooldown() -> void:
	var gs := _state("eastern_christianity")
	var war := _war(gs)
	_turn(gs)
	assert_false(WarManager.new().answer_peace_offer(gs.pending_peace_offers[0], false, gs))
	assert_eq(war.state, "BATTLING")
	for i in WarManager.PEACE_OFFER_COOLDOWN_TURNS - 1:
		_turn(gs)
		assert_eq(gs.pending_peace_offers.size(), 0)
	_turn(gs)
	assert_eq(gs.pending_peace_offers.size(), 1)

func test_ignored_offer_expires_with_the_turn() -> void:
	var gs := _state("eastern_christianity")
	var war := _war(gs)
	_turn(gs)
	assert_eq(gs.pending_peace_offers.size(), 1)
	_turn(gs)
	assert_eq(gs.pending_peace_offers.size(), 0)
	assert_eq(war.state, "BATTLING")
	assert_eq(gs.province_graph.get_province("tracja").owner, "eastern_christianity")

func test_offer_disappears_when_the_war_ends() -> void:
	var gs := _state("eastern_christianity")
	var war := _war(gs)
	_turn(gs)
	WarManager.new().force_loss(war, "slavic_paganism", gs)
	assert_eq(gs.pending_peace_offers.size(), 0)

func test_offer_is_void_when_the_province_changed_owner() -> void:
	var gs := _state("eastern_christianity")
	var war := _war(gs)
	_turn(gs)
	var offer: PeaceOffer = gs.pending_peace_offers[0]
	gs.province_graph.get_province("tracja").owner = "islam"
	assert_false(WarManager.new().is_offer_valid(offer, gs))
	assert_false(WarManager.new().answer_peace_offer(offer, true, gs))
	assert_eq(gs.province_graph.get_province("tracja").owner, "islam")
	assert_eq(war.state, "BATTLING")

func test_defeated_player_as_attacker_proposes_annexation_automatically() -> void:
	var gs := _state("slavic_paganism")
	var war := _war(gs)
	gs.get_religion("eastern_christianity").war_weariness = 60.0	# +3 w turze
	gs.get_player_religion().defeated_at_turn = 1
	_turn(gs)
	assert_eq(war.state, "ENDED")
	assert_eq(gs.province_graph.get_province("tracja").owner, "slavic_paganism")

func test_defeated_player_is_ruled_like_an_npc() -> void:
	var gs := _state("eastern_christianity")
	var war := _war(gs)
	var player: Religion = gs.get_player_religion()
	player.defeated_at_turn = 1
	player.war_weariness = 65.0
	_turn(gs)
	assert_eq(gs.pending_peace_offers.size(), 0)
	assert_eq(war.state, "ENDED")
```

`tests/engine/test_turn_manager.gd`:

```diff
@@ -434,4 +434,5 @@ func test_npc_offers_peace_when_attacker_has_contested() -> void:
 	war.contested_provinces = ["tracja"]
 	gs.active_wars.append(war)
+	gs.get_religion("eastern_christianity").war_weariness = 65.0	# obrońca musi się zgodzić (>60)
 	# Disable scholar noise (Plan 18).
 	for r: Religion in gs.all_religions():
@@ -465,5 +466,8 @@ func test_npc_offers_peace_when_defender_weariness_high() -> void:
 			r.prestige = 0
 	tm.process_turn(gs)
-	assert_eq(war.state, "ENDED", "NPC defender peace when weariness > 60")
+	# Spec 23: atakującym jest gracz, więc propozycja czeka na jego decyzję.
+	assert_eq(war.state, "BATTLING")
+	assert_eq(gs.pending_peace_offers.size(), 1)
+	assert_eq(gs.pending_peace_offers[0].from_id, "slavic_paganism")
 
 # === Plan 20: _npc_declare_wars integration ===
```

- [ ] **Step 2:** `TEST` — FAIL: `test_peace_offers.gd` i `test_game_state.gd` się nie parsują: 65 / 905, 1 test FAIL w `test_turn_manager.gd`.
- [ ] **Step 3: implementacja**

`scripts/engine/AIManager.gd`:

```diff
@@ -125,5 +125,5 @@ func should_offer_peace(war: War, npc_id: String, state: Node) -> bool:
 		return false
 	if war.attacker_id == npc_id:
-		if war.contested_provinces.size() > 0:
+		if WarManager.new().occupied_provinces(war, state).size() > 0:
 			return true
 		if npc.war_weariness > AI_PEACE_ATTACKER_WEARINESS_GIVE_UP:
@@ -136,5 +136,6 @@ func should_offer_peace(war: War, npc_id: String, state: Node) -> bool:
 func compose_peace_terms(war: War, npc_id: String, state: Node) -> Dictionary:
 	# Plan 20 §4.5: terms depend on role + contested status.
-	if war.attacker_id == npc_id and war.contested_provinces.size() > 0:
-		return {"annexation": {"provinces": war.contested_provinces.duplicate(), "policy": "nawracaj"}}
+	var wm := WarManager.new()
+	if war.attacker_id == npc_id and wm.occupied_provinces(war, state).size() > 0:
+		return wm.annexation_terms(war, state)
 	return {}
```

`scripts/engine/GameState.gd`:

```diff
@@ -10,4 +10,5 @@ var scholar_missions: Array = []  # Untyped: Array[Dictionary] not supported as
 var active_wars: Array[War] = []
 var pending_defeat_events: Array[DefeatEvent] = []
+var pending_peace_offers: Array[PeaceOffer] = []	# od NPC do gracza; ważne do najbliższego End Turn
 var relations: Array[RelationState] = []
 var active_coalitions: Array[Coalition] = []
@@ -72,4 +73,5 @@ func reset() -> void:
 	active_wars.clear()
 	pending_defeat_events.clear()
+	pending_peace_offers.clear()
 	relations.clear()
 	active_coalitions.clear()
```

`scripts/engine/PeaceOffer.gd` (nowy plik):

```gdscript
class_name PeaceOffer
extends Resource

# Propozycja pokoju od NPC czekająca na decyzję gracza (spec 23).
@export var war: War = null
@export var from_id: String = ""
@export var terms: Dictionary = {}	 # {} = biały pokój; {"annexation": {...}} = aneksja okupacji
```

`scripts/engine/TurnManager.gd`:

```diff
@@ -26,4 +26,5 @@ func process_turn(state: Node) -> void:
 	# — zostają w świecie (mogą mieć prestiż, frakcje, zasoby). VictoryManager.update_counters
 	# pomija je w drugim-najwyższym prestiżu i nie próbuje już ustawiać warunków wygranej.
+	state.pending_peace_offers.clear()	# zignorowana propozycja = odrzucona (spec 23)
 	_apply_passive_pressure(state.province_graph)
 	_apply_holy_site_prestige(state)
@@ -135,26 +136,14 @@ func _npc_attack_wars(state: Node) -> void:
 
 func _npc_offer_peace(state: Node) -> void:
-	# Plan 20 §5.1: NPC contextually ends wars.
-	# Iteration: attacker first, then defender (deterministic).
-	# active_wars.duplicate() — offer_peace może mutować state.active_wars (erase),
-	# więc iterowanie raw array byłoby niebezpieczne.
+	# Plan 20 §5.1 + spec 23: propozycja wymaga zgody drugiej strony. Najpierw atakujący, potem obrońca.
+	# active_wars.duplicate() — zawarty pokój usuwa wojnę z tablicy.
 	var ai := _get_ai()
 	var wm := WarManager.new()
 	for war: War in state.active_wars.duplicate():
-		if war.state == "ENDED":
-			continue
-		# Attacker NPC
-		if war.attacker_id != state.player_religion_id:
-			if ai.should_offer_peace(war, war.attacker_id, state):
-				var terms := ai.compose_peace_terms(war, war.attacker_id, state)
-				wm.conclude_peace(war, terms, state)
+		for side_id: String in [war.attacker_id, war.defender_id]:
+			if wm.player_decides(side_id, state) or not ai.should_offer_peace(war, side_id, state):
 				continue
-		if war.state == "ENDED":
-			continue
-		# Defender NPC
-		if war.defender_id != state.player_religion_id:
-			if ai.should_offer_peace(war, war.defender_id, state):
-				var terms := ai.compose_peace_terms(war, war.defender_id, state)
-				wm.conclude_peace(war, terms, state)
+			if wm.propose_peace(war, side_id, ai.compose_peace_terms(war, side_id, state), state):
+				break
 
 func _npc_declare_wars(state: Node) -> void:
```

`scripts/engine/War.gd`:

```diff
@@ -11,3 +11,4 @@ extends Resource
 @export var battles_lost: int = 0
 @export var last_attack_turn: int = 0		# max jeden atak na wojnę w turze (spec 23)
+@export var next_peace_offer_turn: int = 0	# NPC nie ponawia propozycji graczowi wcześniej
 @export var outcome: String = ""			# "" | WIN | LOSS | DRAW (po ENDED)
```

`scripts/engine/WarManager.gd`:

```diff
@@ -26,4 +26,7 @@ const CB_BONUS: Dictionary = {
 
 # --- Stałe pokoju ---
+const ACCEPT_WHITE_PEACE_WEARINESS := 40.0	# NPC przyjmuje biały pokój powyżej
+const ACCEPT_ANNEXATION_WEARINESS := 60.0	# NPC oddaje okupowane prowincje powyżej
+const PEACE_OFFER_COOLDOWN_TURNS := 5		# odstęp między propozycjami NPC dla gracza
 const ASYMILACJA_AXIS_C_DELTA := 5.0   # Zasymiluj → atakujący przesuwa C w stronę synkretyzmu
 
@@ -230,4 +233,68 @@ func compute_army_strength(religion: Religion, target_province: Province, war: W
 	return strength
 
+func annexation_terms(war: War, state: Node) -> Dictionary:
+	return {"annexation": {"provinces": occupied_provinces(war, state), "policy": "nawracaj"}}
+
+# Pokonany gracz tylko obserwuje, więc jego religią rządzą reguły NPC.
+func player_decides(religion_id: String, state: Node) -> bool:
+	return religion_id == state.player_religion_id and state.get_religion(religion_id).defeated_at_turn == -1
+
+# "" = można zaproponować (NPC się zgodzi albo gracz dostanie propozycję); inaczej "game_over"
+# | "war_ended" | "invalid" | "not_attacker" | "no_occupation" | "cooldown" | "refused".
+func peace_block_reason(war: War, proposer_id: String, terms: Dictionary, state: Node) -> String:
+	if state.is_game_over():
+		return "game_over"
+	if war.state == "ENDED":
+		return "war_ended"
+	if proposer_id != war.attacker_id and proposer_id != war.defender_id:
+		return "invalid"
+	if terms.has("annexation"):
+		if proposer_id != war.attacker_id:
+			return "not_attacker"
+		if demanded_provinces(war, terms, state).is_empty():
+			return "no_occupation"
+	var other_id := war.defender_id if proposer_id == war.attacker_id else war.attacker_id
+	if player_decides(other_id, state):
+		return "cooldown" if state.current_turn < war.next_peace_offer_turn else ""
+	return "" if _npc_accepts_peace(other_id, terms, state) else "refused"
+
+# Zgoda NPC kończy wojnę od razu; propozycja dla gracza czeka w pending_peace_offers.
+func propose_peace(war: War, proposer_id: String, terms: Dictionary, state: Node) -> bool:
+	if peace_block_reason(war, proposer_id, terms, state) != "":
+		return false
+	var other_id := war.defender_id if proposer_id == war.attacker_id else war.attacker_id
+	if not player_decides(other_id, state):
+		return conclude_peace(war, terms, state)
+	var offer := PeaceOffer.new()
+	offer.war = war
+	offer.from_id = proposer_id
+	offer.terms = terms
+	war.next_peace_offer_turn = state.current_turn + PEACE_OFFER_COOLDOWN_TURNS
+	state.pending_peace_offers.append(offer)
+	return true
+
+# Propozycja traci ważność, gdy wojna się skończyła albo żadna z żądanych prowincji nie jest już okupowana.
+func is_offer_valid(offer: PeaceOffer, state: Node) -> bool:
+	return offer.war.state != "ENDED" \
+			and (not offer.terms.has("annexation") or not demanded_provinces(offer.war, offer.terms, state).is_empty())
+
+func answer_peace_offer(offer: PeaceOffer, accept: bool, state: Node) -> bool:
+	state.pending_peace_offers.erase(offer)
+	if not accept or not is_offer_valid(offer, state):
+		return false
+	return conclude_peace(offer.war, offer.terms, state)
+
+# Żądane prowincje, które nadal są okupowane.
+func demanded_provinces(war: War, terms: Dictionary, state: Node) -> Array[String]:
+	var demanded: Array = terms.get("annexation", {}).get("provinces", [])
+	return occupied_provinces(war, state).filter(func(id: String) -> bool: return demanded.has(id))
+
+func _npc_accepts_peace(npc_id: String, terms: Dictionary, state: Node) -> bool:
+	var npc: Religion = state.get_religion(npc_id)
+	# Strona bez prowincji nie ma o co walczyć (np. wojna z religią podbitą przez kogoś innego).
+	if npc == null or state.province_graph.provinces_with_owner(npc_id).is_empty():
+		return true
+	return npc.war_weariness > (ACCEPT_ANNEXATION_WEARINESS if terms.has("annexation") else ACCEPT_WHITE_PEACE_WEARINESS)
+
 # Kończy wojnę na podanych warunkach, bez pytania drugiej strony (zgodę sprawdza propose_peace).
 func conclude_peace(war: War, terms: Dictionary, state: Node) -> bool:
@@ -258,4 +325,7 @@ func _end_war(war: War, outcome: String, state: Node) -> void:
 	war.outcome = outcome
 	state.active_wars.erase(war)
+	for offer: PeaceOffer in state.pending_peace_offers.duplicate():
+		if offer.war == war:
+			state.pending_peace_offers.erase(offer)
 
 func _apply_annexation(war: War, province_ids: Array, policy: String, state: Node) -> int:
```

- [ ] **Step 4:** `godot --headless --path . --import`, potem `TEST` — PASS, 67 / 947. Godot musi znać nową klasę `PeaceOffer`: przed testem uruchom `godot --headless --path . --import`.
- [ ] **Step 5:** `git add scripts/engine/AIManager.gd scripts/engine/GameState.gd scripts/engine/PeaceOffer.gd* scripts/engine/TurnManager.gd scripts/engine/War.gd scripts/engine/WarManager.gd tests/engine/test_game_state.gd tests/engine/test_peace_offers.gd* tests/engine/test_turn_manager.gd`, commit `feat: pokój wymaga zgody drugiej strony (spec 23)`.

### Task 5: teologia klęski NPC, wyczerpane strony i spadek zmęczenia

Dotąd `resolve_defeat` nie miał żadnego wywołania, więc klęska nie miała skutku teologicznego. NPC (oraz religia pokonanego gracza) wybiera opcję z największym poparciem frakcji. Zdarzenie gracza czeka w `pending_defeat_events`, aż wybierze je w okienku (Task 8); silnik tury nie blokuje. Nikt (gracz ani NPC) nie wypowiada wojny obrońcy, który padłby z wyczerpania do końca mobilizacji: powód `defender_exhausted` ze wspólnej bramki `declare_block_reason`, tekst w UI dochodzi w Tasku 6. NPC nie zaczyna też wojny, gdy sam jest tak wyczerpany. Religia bez żadnej wojny traci 1 zmęczenia na turę (`PEACE_WEARINESS_DECAY_PER_TURN`, spec 02 §4), więc wyczerpanie nie chroni na stałe; tura, w której wojna się kończy, jeszcze nie daje odpoczynku.

**Files:**
- Modify: `scripts/engine/AIManager.gd`
- Modify: `scripts/engine/TurnManager.gd`
- Modify: `scripts/engine/WarManager.gd`
- Test: `tests/engine/test_defeat_theology.gd` (nowy)

- [ ] **Step 1: testy**

`tests/engine/test_defeat_theology.gd` (nowy plik):

```gdscript
extends GutTest

const GameStateScript := preload("res://scripts/engine/GameState.gd")

func _state(player_id: String) -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	autofree(gs)
	return gs

# Atakujący dochodzi do progu klęski w najbliższej turze.
func _collapsing_attacker(gs: Node, attacker_id: String, defender_id: String) -> void:
	var war := War.new()
	war.attacker_id = attacker_id
	war.defender_id = defender_id
	gs.active_wars.append(war)
	gs.get_religion(attacker_id).war_weariness = WarManager.WEARINESS_FORCED_PEACE

func test_npc_does_not_declare_a_war_it_would_lose_by_exhaustion() -> void:
	var gs := _state("islam")
	var slavs: Religion = gs.get_religion("slavic_paganism")
	var east: Religion = gs.get_religion("eastern_christianity")
	DiplomacyManager.new().get_or_create_relation(gs, slavs.id, east.id).military_tension = 80.0
	var limit := WarManager.WEARINESS_FORCED_PEACE \
			- WarManager.WEARINESS_PER_TURN * (WarManager.MOBILIZATION_TURNS + 1)
	slavs.war_weariness = limit
	assert_false(AIManager.new().should_declare_war(slavs, east, gs))
	slavs.war_weariness = limit - 1.0
	assert_true(AIManager.new().should_declare_war(slavs, east, gs))

func test_nobody_declares_war_on_an_exhausted_defender() -> void:
	var gs := _state("slavic_paganism")
	var wm := WarManager.new()
	var slavs: Religion = gs.get_religion("slavic_paganism")
	var east: Religion = gs.get_religion("eastern_christianity")
	DiplomacyManager.new().get_or_create_relation(gs, slavs.id, east.id).military_tension = 80.0
	var limit := WarManager.WEARINESS_FORCED_PEACE \
			- WarManager.WEARINESS_PER_TURN * (WarManager.MOBILIZATION_TURNS + 1)
	var prestige := slavs.prestige
	east.war_weariness = limit
	assert_eq(wm.declare_block_reason(slavs.id, east.id, "border_dispute", gs), "defender_exhausted")
	assert_null(wm.declare_war(slavs.id, east.id, "border_dispute", gs))
	assert_eq(slavs.prestige, prestige)
	assert_false(AIManager.new().should_declare_war(slavs, east, gs))
	east.war_weariness = limit - 1.0
	assert_true(AIManager.new().should_declare_war(slavs, east, gs))
	assert_not_null(wm.declare_war(slavs.id, east.id, "border_dispute", gs))

func test_weariness_decays_only_without_any_war() -> void:
	var gs := _state("islam")
	var war := War.new()
	war.attacker_id = "slavic_paganism"
	war.defender_id = "eastern_christianity"
	gs.active_wars.append(war)
	for religion: Religion in gs.all_religions():
		religion.war_weariness = 10.0
	gs.get_religion("coptic_christianity").war_weariness = WarManager.PEACE_WEARINESS_DECAY_PER_TURN / 2.0
	TurnManager.new().process_turn(gs)
	assert_eq(gs.get_player_religion().war_weariness, 10.0 - WarManager.PEACE_WEARINESS_DECAY_PER_TURN)
	assert_eq(gs.get_religion("coptic_christianity").war_weariness, 0.0, "nie spada poniżej zera")
	for id: String in ["slavic_paganism", "eastern_christianity"]:
		assert_eq(gs.get_religion(id).war_weariness, 10.0 + WarManager.WEARINESS_PER_TURN, id)

func test_option_with_most_faction_support_wins() -> void:
	var gs := _state("islam")
	var event := DefeatEvent.new()
	event.options = WarManager.DEFEAT_OPTIONS.duplicate(true)
	var religion: Religion = gs.get_religion("western_christianity")
	religion.factions.clear()
	var faction := Faction.new()
	faction.influence = 1.0
	faction.axis_preferences = [{"axis": "B", "direction": -1}]
	religion.factions.append(faction)
	assert_eq(AIManager.new().choose_defeat_option(religion, event), 2)
	faction.axis_preferences = [{"axis": "A", "direction": -1}]
	assert_eq(AIManager.new().choose_defeat_option(religion, event), 1)
	faction.axis_preferences = []
	assert_eq(AIManager.new().choose_defeat_option(religion, event), 0, "remis: pierwsza")

func test_npc_resolves_its_defeat_in_the_same_turn() -> void:
	var gs := _state("islam")
	_collapsing_attacker(gs, "slavic_paganism", "eastern_christianity")
	var axes: Dictionary = gs.get_religion("slavic_paganism").axes.duplicate()
	TurnManager.new()._process_active_wars(gs)
	assert_eq(gs.pending_defeat_events.size(), 1)
	TurnManager.new()._npc_resolve_defeats(gs)
	assert_eq(gs.pending_defeat_events.size(), 0)
	assert_ne(gs.get_religion("slavic_paganism").axes, axes)

func test_player_defeat_waits_for_the_choice_across_turns() -> void:
	var gs := _state("islam")
	_collapsing_attacker(gs, "islam", "eastern_christianity")
	var axes: Dictionary = gs.get_player_religion().axes.duplicate()
	TurnManager.new().process_turn(gs)
	TurnManager.new().process_turn(gs)
	assert_eq(gs.pending_defeat_events.size(), 1)
	assert_eq(gs.get_player_religion().axes, axes)
	WarManager.new().resolve_defeat(gs.pending_defeat_events[0], 2, gs)
	assert_eq(gs.pending_defeat_events.size(), 0)
	assert_eq(gs.get_player_religion().get_axis("B"), float(axes["B"]) - 6.0)
```

- [ ] **Step 2:** `TEST` — FAIL: nowy plik się nie parsuje (brak `PEACE_WEARINESS_DECAY_PER_TURN`; `SCRIPT ERROR` w logu), więc GUT go pomija: nadal 67 / 947, bez FAIL.
- [ ] **Step 3: implementacja**

`scripts/engine/AIManager.gd`:

```diff
@@ -26,15 +26,28 @@ func _init(injected_rng: RandomNumberGenerator = null) -> void:
 func decide_accept_idea(religion: Religion, idea: Idea) -> bool:
 	# Plan 18 §4.1: faction-weighted sum > 0 → accept.
-	# sign_match = pref.direction × sign(idea.delta).
-	# net_support = Σ faction.influence × sign_match.
+	return _net_support(religion, idea.axis, idea.delta) > 0.0
+
+# Σ faction.influence × (pref.direction × sign(delta)) po frakcjach z preferencją na tej osi.
+func _net_support(religion: Religion, axis: String, delta: float) -> float:
 	var net_support: float = 0.0
-	var shift_direction: int = 1 if idea.delta > 0.0 else -1
+	var shift_direction: int = 1 if delta > 0.0 else -1
 	for faction: Faction in religion.factions:
 		for pref: Dictionary in faction.axis_preferences:
-			if pref.get("axis", "") == idea.axis:
+			if pref.get("axis", "") == axis:
 				var pref_dir: int = pref.get("direction", 0)
 				net_support += faction.influence * pref_dir * shift_direction
 				break
-	return net_support > 0.0
+	return net_support
+
+# Spec 23: teologia klęski z największym poparciem frakcji; przy remisie pierwsza.
+func choose_defeat_option(religion: Religion, event: DefeatEvent) -> int:
+	var best := 0
+	var best_support := -INF
+	for i in event.options.size():
+		var support := _net_support(religion, event.options[i]["axis"], event.options[i]["delta"])
+		if support > best_support:
+			best = i
+			best_support = support
+	return best
 
 func should_dispatch_scholar(religion: Religion) -> bool:
@@ -84,4 +97,7 @@ func should_declare_war(attacker: Religion, defender: Religion, state: Node) ->
 		return false
 	var wm := WarManager.new()
+	# Wyczerpany NPC sam nie zaczyna wojny; wyczerpanego obrońcę odrzuca wspólna bramka (spec 23).
+	if wm.is_exhausted(attacker):
+		return false
 	# Bez wspólnej granicy nie ma czego atakować (spec 23).
 	if not wm.shares_border(attacker.id, defender.id, state):
```

`scripts/engine/TurnManager.gd`:

```diff
@@ -35,5 +35,7 @@ func process_turn(state: Node) -> void:
 	_process_scholar_missions(state)
 	_apply_believer_exodus(state)
+	_decay_war_weariness(state)
 	_process_active_wars(state)
+	_npc_resolve_defeats(state)
 	_npc_attack_wars(state)
 	_npc_offer_peace(state)
@@ -201,4 +203,12 @@ func _apply_believer_exodus(state: Node) -> void:
 			province.population = maxi(0, province.population - BELIEVER_EXODUS_PER_TURN)
 
+# Przed naliczeniem zmęczenia: wojna kończąca się w tej turze jeszcze nie daje odpoczynku.
+func _decay_war_weariness(state: Node) -> void:
+	for religion: Religion in state.all_religions():
+		var at_war: bool = state.active_wars.any(func(war: War) -> bool:
+			return war.attacker_id == religion.id or war.defender_id == religion.id)
+		if not at_war:
+			religion.war_weariness = maxf(0.0, religion.war_weariness - WarManager.PEACE_WEARINESS_DECAY_PER_TURN)
+
 func _process_active_wars(state: Node) -> void:
 	var wm := WarManager.new()
@@ -239,4 +249,12 @@ func _process_active_wars(state: Node) -> void:
 		wm.force_loss(entry["war"], entry["loser_id"], state)
 
+# Zdarzenie gracza czeka na jego wybór (UI nie pozwala zakończyć tury); NPC wybiera od razu.
+func _npc_resolve_defeats(state: Node) -> void:
+	var ai := _get_ai()
+	var wm := WarManager.new()
+	for event: DefeatEvent in state.pending_defeat_events.duplicate():
+		if not wm.player_decides(event.religion_id, state):
+			wm.resolve_defeat(event, ai.choose_defeat_option(state.get_religion(event.religion_id), event), state)
+
 func _process_diplomacy(state: Node) -> void:
 	var dm := DiplomacyManager.new()
```

`scripts/engine/WarManager.gd`:

```diff
@@ -7,4 +7,5 @@ const OCCUPATION_TURNS := 2
 const WEARINESS_PER_TURN := 3.0
 const WEARINESS_FORCED_PEACE := 90.0
+const PEACE_WEARINESS_DECAY_PER_TURN := 1.0	# religia bez żadnej wojny (spec 02 §4)
 const DECLARE_WAR_PRESTIGE := 10
 const BORDER_DISPUTE_CB := "border_dispute"
@@ -141,6 +142,10 @@ func treaty_block_reason(attacker: Religion, defender: Religion, state: Node) ->
 	return ""
 
+# Czy religia padłaby z wyczerpania do końca mobilizacji nowej wojny, zanim dojdzie do bitwy.
+func is_exhausted(religion: Religion) -> bool:
+	return religion.war_weariness + WEARINESS_PER_TURN * (MOBILIZATION_TURNS + 1) >= WEARINESS_FORCED_PEACE
+
 # "" = można wypowiedzieć; inaczej "invalid" | "game_over" | "at_war" | powód z treaty_block_reason
-# | "no_casus_belli" | "prestige".
+# | "defender_exhausted" | "no_casus_belli" | "prestige".
 func declare_block_reason(attacker_id: String, defender_id: String, cb: String, state: Node) -> String:
 	var attacker: Religion = state.get_religion(attacker_id)
@@ -155,4 +160,6 @@ func declare_block_reason(attacker_id: String, defender_id: String, cb: String,
 	if treaty != "":
 		return treaty
+	if is_exhausted(defender):
+		return "defender_exhausted"
 	if not available_casus_belli(attacker, defender, state).has(cb):
 		return "no_casus_belli"
```

- [ ] **Step 4:** `godot --headless --path . --import`, potem `TEST` — PASS, 68 / 953. 
- [ ] **Step 5:** `git add scripts/engine/AIManager.gd scripts/engine/TurnManager.gd scripts/engine/WarManager.gd tests/engine/test_defeat_theology.gd*`, commit `feat: teologia klęski NPC i zmęczenie wojną (spec 23)`.

## Chunk 2: UI

### Task 6: mapa: wybór CB, atak i widoczny powód odmowy

Okno wyboru CB otwiera się zawsze, także przy jednym CB, bo koszty się różnią. Powód odmowy, także traktat i wyczerpany obrońca, jest tekstem w `WarReasonLabel`. Każde odświeżenie zamyka listę CB, a wynik ataku znika razem z wojną.

**Files:**
- Modify: `scenes/ui/map/ProvinceActions.tscn`
- Modify: `scripts/ui/UIConstants.gd`
- Modify: `scripts/ui/map/CBPicker.gd`
- Modify: `scripts/ui/map/MapTab.gd`
- Modify: `scripts/ui/map/ProvinceActions.gd`
- Modify: `scripts/ui/map/ProvinceDetailPanel.gd`
- Test: `tests/ui/test_casus_belli_labels.gd` (nowy)
- Test: `tests/ui/test_province_war_actions.gd` (nowy)

- [ ] **Step 1: testy**

`tests/ui/test_casus_belli_labels.gd` (nowy plik):

```gdscript
extends GutTest

func test_every_casus_belli_has_a_polish_label() -> void:
	var labelled: Array = UIConstants.CASUS_BELLI_LABELS.keys()
	var known: Array = WarManager.CB_BONUS.keys()
	labelled.sort()
	known.sort()
	assert_eq(labelled, known)
```

`tests/ui/test_province_war_actions.gd` (nowy plik):

```gdscript
extends GutTest

const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")

func _state(player_id: String = "slavic_paganism") -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	add_child_autofree(gs)
	return gs

func _shell(state: Node) -> MainShell:
	var shell: MainShell = MainShellScene.instantiate()
	shell.state = state
	add_child_autofree(shell)
	shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
	shell.size = Vector2(1280, 720)
	await get_tree().process_frame
	shell.bind_state(state)
	shell.set_current_tab("map")
	return shell

func _select(shell: MainShell, province_id: String) -> ProvinceActions:
	var tab: MapTab = shell.get_node("%MapTab")
	tab.get_node("%MapView").get_node_for_id(province_id).get_node("%ClickArea").emit_signal("pressed")
	await get_tree().process_frame
	return tab.get_node("%DetailPanel").get_node("%Actions")

func _press(actions: ProvinceActions, button: String) -> void:
	actions.get_node("%" + button).emit_signal("pressed")
	await get_tree().process_frame
	await get_tree().process_frame

func _picker_buttons(actions: ProvinceActions) -> Array:
	return actions.get_node("%CBPicker").get_node("%CBList").get_children().filter(
		func(b: Node) -> bool: return not b.is_queued_for_deletion())

func test_picker_shows_name_and_cost_and_declares() -> void:
	var state := _state()
	var actions := await _select(await _shell(state), "tracja")
	assert_false(actions.get_node("%WarButton").disabled)
	await _press(actions, "WarButton")
	var buttons := _picker_buttons(actions)
	assert_eq(buttons.size(), 1)
	assert_eq(buttons[0].text, "⚔ Spór graniczny (20⚑)")
	assert_eq(state.active_wars.size(), 0, "samo otwarcie listy nie wypowiada wojny")
	buttons[0].emit_signal("pressed")
	assert_eq(state.active_wars.size(), 1)
	assert_false(actions.get_node("%WarButton").visible)
	assert_true(actions.get_node("%AttackButton").visible)
	assert_true(actions.get_node("%AttackButton").disabled)
	assert_eq(actions.get_node("%WarReasonLabel").text, "Mobilizacja. Tury do ataku: 2.")

func test_picker_blocks_a_casus_belli_the_player_cannot_afford() -> void:
	var state := _state("zoroastrianism")
	state.get_player_religion().axes["A"] = 70.0	# nawrócenie mieczem (10) obok sporu (20)
	state.get_player_religion().prestige = 15
	var actions := await _select(await _shell(state), "mezopotamia")
	await _press(actions, "WarButton")
	var buttons := _picker_buttons(actions)
	assert_eq(buttons.size(), 2)
	assert_false(buttons[0].disabled)
	assert_true(buttons[1].disabled)
	assert_string_contains(buttons[1].text, "za mało prestiżu")

func test_picker_closes_when_another_province_is_selected() -> void:
	var shell := await _shell(_state())
	var actions := await _select(shell, "tracja")
	await _press(actions, "WarButton")
	assert_true(actions.get_node("%CBPicker").visible)
	await _select(shell, "konstantynopol")
	assert_false(actions.get_node("%CBPicker").visible)

func test_picker_closes_on_refresh() -> void:
	var shell := await _shell(_state())
	var actions := await _select(shell, "tracja")
	await _press(actions, "WarButton")
	assert_true(actions.get_node("%CBPicker").visible)
	shell.refresh()
	assert_false(actions.get_node("%CBPicker").visible)

func test_picker_is_on_screen_at_1280x720() -> void:
	var actions := await _select(await _shell(_state("coptic_christianity")), "jerozolima")
	await _press(actions, "WarButton")
	var picker: Control = actions.get_node("%CBPicker")
	assert_true(picker.visible)
	assert_gt(picker.size.y, 0.0)
	assert_gte(picker.get_global_rect().position.y, 0.0)
	assert_lte(picker.get_global_rect().end.y, 720.0)
	assert_lte(picker.get_global_rect().end.x, 1280.0)

func test_refusal_reasons_are_visible_text() -> void:
	var state := _state()
	var shell := await _shell(state)
	var actions := await _select(shell, "konstantynopol")
	assert_true(actions.get_node("%WarButton").disabled)
	assert_true(actions.get_node("%WarReasonLabel").visible)
	assert_string_contains(actions.get_node("%WarReasonLabel").text, "Brak sąsiedztwa")
	state.get_player_religion().prestige = 0
	actions = await _select(shell, "tracja")
	assert_eq(actions.get_node("%WarReasonLabel").text, "Za mało prestiżu, by wypowiedzieć wojnę.")
	actions = await _select(shell, "kijow")
	assert_false(actions.get_node("%WarReasonLabel").visible)

func test_treaty_refusal_is_visible_text() -> void:
	var state := _state()
	var rel := DiplomacyManager.new().get_or_create_relation(state, "slavic_paganism", "eastern_christianity")
	rel.alliance_active = true
	var actions := await _select(await _shell(state), "tracja")
	assert_true(actions.get_node("%WarButton").disabled)
	assert_string_contains(actions.get_node("%WarReasonLabel").text, "sojusz")
	rel.alliance_active = false
	state.get_player_religion().suzerain_id = "eastern_christianity"
	actions.refresh()
	assert_string_contains(actions.get_node("%WarReasonLabel").text, "wasal")

func test_exhausted_defender_refusal_is_visible_text() -> void:
	var state := _state()
	state.get_religion("eastern_christianity").war_weariness = WarManager.WEARINESS_FORCED_PEACE - 1.0
	var actions := await _select(await _shell(state), "tracja")
	assert_true(actions.get_node("%WarButton").disabled)
	assert_true(actions.get_node("%WarReasonLabel").visible)
	assert_string_contains(actions.get_node("%WarReasonLabel").text, "wyczerpany")

func test_attack_result_disappears_with_the_war() -> void:
	var state := _state()
	var wm := WarManager.new()
	var war := wm.declare_war("slavic_paganism", "eastern_christianity", "border_dispute", state)
	war.state = "BATTLING"
	state.get_player_religion().prestige = 100000000
	var actions := await _select(await _shell(state), "tracja")
	await _press(actions, "AttackButton")
	assert_string_contains(actions.get_node("%WarReasonLabel").text, "Zwycięstwo!")
	wm.conclude_peace(war, {}, state)
	actions.refresh()
	assert_false(actions.get_node("%WarReasonLabel").visible)

func test_attack_button_fights_once_and_reports_the_result() -> void:
	var state := _state()
	var war := WarManager.new().declare_war("slavic_paganism", "eastern_christianity", "border_dispute", state)
	war.state = "BATTLING"
	state.get_player_religion().prestige = 100000000
	var shell := await _shell(state)
	var actions := await _select(shell, "tracja")
	assert_eq(actions.get_node("%AttackButton").text, "⚔ Atakuj (szansa 100%)")
	watch_signals(shell.get_node("%MapTab"))
	await _press(actions, "AttackButton")
	assert_eq(war.battles_won, 1)
	assert_signal_emitted(shell.get_node("%MapTab"), "state_changed")
	assert_true(actions.get_node("%AttackButton").disabled)
	assert_eq(actions.get_node("%WarReasonLabel").text,
		"Zwycięstwo! Okupujesz: Tracja.\nWojsko utrwala okupację. Tury do kolejnego ataku: 2.")

func test_defender_sees_who_attacks() -> void:
	var state := _state()
	assert_not_null(WarManager.new().declare_war("eastern_christianity", "slavic_paganism", "border_dispute", state))
	var actions := await _select(await _shell(state), "tracja")
	assert_false(actions.get_node("%WarButton").visible)
	assert_false(actions.get_node("%AttackButton").visible)
	assert_string_contains(actions.get_node("%WarReasonLabel").text, "Bronisz się")
```

- [ ] **Step 2:** `TEST` — FAIL: `test_casus_belli_labels.gd` się nie parsuje (brak `CASUS_BELLI_LABELS`): 69 / 964, wszystkie 11 testów z `test_province_war_actions.gd` FAIL.
- [ ] **Step 3: implementacja**

`scenes/ui/map/ProvinceActions.tscn` (cała nowa treść):

```ini
[gd_scene load_steps=3 format=3]

[ext_resource type="Script" path="res://scripts/ui/map/ProvinceActions.gd" id="1"]
[ext_resource type="PackedScene" path="res://scenes/ui/map/CBPicker.tscn" id="2"]

[node name="ProvinceActions" type="VBoxContainer"]
script = ExtResource("1")

[node name="WarButton" type="Button" parent="."]
unique_name_in_owner = true
text = "⚔ Wypowiedz wojnę"

[node name="AttackButton" type="Button" parent="."]
unique_name_in_owner = true
visible = false
text = "⚔ Atakuj"

[node name="WarReasonLabel" type="Label" parent="."]
unique_name_in_owner = true
visible = false
autowrap_mode = 3
theme_type_variation = &"Caption"

[node name="CBPicker" parent="." instance=ExtResource("2")]
unique_name_in_owner = true

[node name="MissionButton" type="Button" parent="."]
unique_name_in_owner = true
text = "📜 Wyślij misjonarza"

[node name="DiplomacyButton" type="Button" parent="."]
unique_name_in_owner = true
text = "🌍 → Dyplomacja"
```

`scripts/ui/UIConstants.gd`:

```diff
@@ -198,4 +198,18 @@ const AXIS_POLE_NAMES: Dictionary = {
 }
 
+# Nazwy casus belli; parytet z WarManager.CB_BONUS (tests/ui/test_casus_belli_labels.gd).
+const CASUS_BELLI_LABELS: Dictionary = {
+	"krucjata": "Krucjata",
+	"dzihad": "Dżihad",
+	"wojna_sprawiedliwa": "Wojna sprawiedliwa",
+	"nawrocenie_mieczem": "Nawrócenie mieczem",
+	"stlumienie_herezji": "Stłumienie herezji",
+	"rewanz": "Rewanż",
+	"border_dispute": "Spór graniczny",
+}
+
+static func casus_belli_label(cb: String) -> String:
+	return CASUS_BELLI_LABELS.get(cb, cb)
+
 # Wspólne tokeny oprawy i geometrii interfejsu.
 const COLOR_INK: Color = Color("171d1b")
```

`scripts/ui/map/CBPicker.gd` (cała nowa treść):

```gdscript
class_name CBPicker
extends PanelContainer

signal cb_chosen(cb: String, defender_id: String)
signal cancelled

var _defender_id: String = ""

@onready var _list: VBoxContainer = %CBList
@onready var _cancel: Button = %CancelButton

func _ready() -> void:
	visible = false
	_cancel.pressed.connect(_on_cancel)

func open(cbs: Array[String], defender_id: String, prestige: int) -> void:
	_defender_id = defender_id
	for c in _list.get_children():
		c.queue_free()
	for cb: String in cbs:
		var btn := Button.new()
		var cost := WarManager.new().declare_cost(cb)
		btn.text = "⚔ %s (%d⚑)" % [UIConstants.casus_belli_label(cb), cost]
		btn.disabled = cost > prestige
		if btn.disabled:
			btn.text += " — za mało prestiżu"
		btn.pressed.connect(_on_cb_pressed.bind(cb))
		_list.add_child(btn)
	visible = true

func close() -> void:
	visible = false

func _on_cb_pressed(cb: String) -> void:
	close()
	emit_signal("cb_chosen", cb, _defender_id)

func _on_cancel() -> void:
	close()
	emit_signal("cancelled")
```

`scripts/ui/map/MapTab.gd`:

```diff
@@ -14,4 +14,5 @@ func _ready() -> void:
 	_detail_panel.navigate_to_diplomacy.connect(_on_navigate)
 	_detail_panel.war_declared.connect(func(_defender_id: String, _cb: String): emit_signal("state_changed"))
+	_detail_panel.province_attacked.connect(func(_province_id: String): emit_signal("state_changed"))
 	_detail_panel.missionaries_sent.connect(func(_target_id: String): emit_signal("state_changed"))
 
```

`scripts/ui/map/ProvinceActions.gd` (cała nowa treść):

```gdscript
class_name ProvinceActions
extends VBoxContainer

signal navigate_to_diplomacy(religion_id: String)
signal war_declared(defender_id: String, cb: String)
signal province_attacked(province_id: String)
signal missionaries_sent(target_id: String)

const DECLARE_BLOCK_TEXTS: Dictionary = {
	"game_over": "Gra jest rozstrzygnięta.",
	"prestige": "Za mało prestiżu, by wypowiedzieć wojnę.",
	"defender_exhausted": "Przeciwnik jest wyczerpany wojną: poddałby się przed pierwszą bitwą, bez zdobyczy dla Ciebie.",
	"alliance": "Łączy Was sojusz: nie możesz wypowiedzieć wojny sojusznikowi.",
	"vassal": "Łączy Was zależność wasalna: wojna między patronem a wasalem jest niemożliwa.",
	"coalition": "Jesteście w tej samej koalicji: nie możesz wypowiedzieć wojny partnerowi.",
}
const ATTACK_BLOCK_TEXTS: Dictionary = {
	"game_over": "Gra jest rozstrzygnięta.",
	"used": "W tej turze już atakowano w tej wojnie.",
	"occupied": "Prowincja jest już okupowana. Przejmiesz ją w traktacie pokojowym (zakładka Świat).",
	"not_adjacent": "Żadna Twoja prowincja nie sąsiaduje z tą prowincją.",
	"invalid_target": "Ta prowincja nie należy do przeciwnika.",
}

var state: Node = null
var province_id: String = ""
var _attack_result: String = ""
var _attack_result_war: War = null

@onready var _war_btn: Button = %WarButton
@onready var _attack_btn: Button = %AttackButton
@onready var _war_reason: Label = %WarReasonLabel
@onready var _mission_btn: Button = %MissionButton
@onready var _diplomacy_btn: Button = %DiplomacyButton
@onready var _cb_picker: CBPicker = %CBPicker

func _ready() -> void:
	_war_btn.pressed.connect(_on_war_pressed)
	_mission_btn.pressed.connect(_on_mission_pressed)
	_diplomacy_btn.pressed.connect(_on_diplomacy_pressed)
	_attack_btn.pressed.connect(_on_attack_pressed)
	_cb_picker.cb_chosen.connect(_on_cb_chosen)
	_cb_picker.cancelled.connect(_on_cb_cancelled)
	if state != null and province_id != "":
		refresh()

func bind(s: Node, pid: String) -> void:
	state = s
	province_id = pid
	_attack_result = ""
	if is_inside_tree():
		refresh()

func refresh() -> void:
	_cb_picker.close()	# lista mogła dotyczyć innej prowincji albo nieaktualnego prestiżu i CB
	if state == null or province_id == "":
		return
	var prov: Province = state.province_graph.get_province(province_id)
	if prov == null:
		return
	var player: Religion = state.get_player_religion()
	var owner_id := prov.owner
	var is_player_owned := owner_id == player.id

	if is_player_owned:
		_war_btn.visible = false
		_attack_btn.visible = false
		_war_reason.visible = false
		_mission_btn.visible = false
		_diplomacy_btn.visible = false
		return

	_mission_btn.visible = true
	_diplomacy_btn.visible = true

	var target: Religion = state.get_religion(owner_id)
	_refresh_war(player, target, prov)
	_refresh_mission_button(player, target)
	_diplomacy_btn.disabled = false
	_diplomacy_btn.tooltip_text = "Otwórz panel dyplomacji dla religii %s" % target.display_name

func _refresh_war(player: Religion, target: Religion, prov: Province) -> void:
	var wm := WarManager.new()
	var war := wm.find_war(player.id, target.id, state)
	_war_btn.visible = war == null
	_attack_btn.visible = war != null and war.attacker_id == player.id
	var text := ""
	if war == null:
		text = _declare_block_text(wm, player, target, prov)
		_war_btn.disabled = text != ""
	else:
		if war.attacker_id == player.id:
			text = _attack_block_text(wm, war)
			_attack_btn.disabled = text != ""
			_attack_btn.text = "⚔ Atakuj" if _attack_btn.disabled \
					else "⚔ Atakuj (szansa %d%%)" % roundi(wm.win_chance(war, prov.id, state) * 100.0)
		else:
			text = "Bronisz się: wojnę prowadzi %s. O pokój poprosisz w zakładce Świat." % target.display_name
	# Wynik ataku tylko w tej samej turze i dopóki trwa ta sama wojna.
	if _attack_result != "" and war != null and war == _attack_result_war \
			and war.last_attack_turn == state.current_turn:
		text = (_attack_result + "\n" + text).strip_edges()
	_war_reason.text = text
	_war_reason.visible = text != ""

func _declare_block_text(wm: WarManager, player: Religion, target: Religion, prov: Province) -> String:
	if not wm.borders_province(player.id, prov.id, state):
		return "Brak sąsiedztwa: żadna Twoja prowincja nie sąsiaduje z %s." % prov.display_name
	if not wm.declarable_casus_belli(player, target, state).is_empty():
		return ""
	# Sąsiad ma zawsze co najmniej spór graniczny, więc zostaje powód ogólny.
	return DECLARE_BLOCK_TEXTS.get(
		wm.declare_block_reason(player.id, target.id, WarManager.BORDER_DISPUTE_CB, state), "Niedostępne.")

func _attack_block_text(wm: WarManager, war: War) -> String:
	var reason := wm.attack_block_reason(war, province_id, state)
	match reason:
		"":
			return ""
		"mobilizing":
			return "Mobilizacja. Tury do ataku: %d." % (WarManager.MOBILIZATION_TURNS - war.turns_in_state)
		"occupying":
			return "Wojsko utrwala okupację. Tury do kolejnego ataku: %d." % (WarManager.OCCUPATION_TURNS - war.turns_in_state)
	return ATTACK_BLOCK_TEXTS.get(reason, "Niedostępne.")

func _refresh_mission_button(player: Religion, target: Religion) -> void:
	var dm := DiplomacyManager.new()
	var ekskluzywizm_ok := player.get_axis("C") >= DiplomacyManager.MISSIONARIES_EXCLUSIVITY_BLOCK
	var rel: RelationState = dm.get_or_create_relation(state, player.id, target.id)
	var trust_ok := rel.theological_trust > DiplomacyManager.MISSIONARIES_TRUST_THRESHOLD
	var tension_ok := rel.military_tension <= DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE
	var cost: int = int(round(DiplomacyManager.MISSIONARIES_PRESTIGE_COST))
	var prestige_ok := player.prestige >= cost
	var enabled := ekskluzywizm_ok and trust_ok and tension_ok and prestige_ok
	_mission_btn.disabled = not enabled
	if not enabled:
		var reasons: Array[String] = []
		if not ekskluzywizm_ok: reasons.append("Twój Ekskluzywizm blokuje (Synkretyzm <20)")
		if not trust_ok: reasons.append("trust ≤30")
		if not tension_ok: reasons.append("napięcie >85")
		if not prestige_ok: reasons.append("prestiż <%d" % cost)
		_mission_btn.tooltip_text = "Niedostępne: " + ", ".join(reasons)
	else:
		_mission_btn.tooltip_text = "Wyślij misjonarza do %s (koszt %d prestiżu)" % [target.display_name, cost]

func _on_war_pressed() -> void:
	var prov: Province = state.province_graph.get_province(province_id)
	var player: Religion = state.get_player_religion()
	var target: Religion = state.get_religion(prov.owner)
	# Lista także przy jednym CB: pokazuje koszt przed wypowiedzeniem.
	_cb_picker.open(WarManager.new().available_casus_belli(player, target, state), target.id, player.prestige)
	await get_tree().process_frame
	_scroll_to_picker()

func _scroll_to_picker() -> void:
	var node := get_parent()
	while node != null and not node is ScrollContainer:
		node = node.get_parent()
	if node != null and _cb_picker.visible:
		(node as ScrollContainer).ensure_control_visible(_cb_picker)

func _on_attack_pressed() -> void:
	var wm := WarManager.new()
	var prov: Province = state.province_graph.get_province(province_id)
	var war := wm.find_war(state.player_religion_id, prov.owner, state)
	if war == null:
		return
	var result := wm.attack_province(war, province_id, state)
	if result["error"] == "":
		_attack_result = "Zwycięstwo! Okupujesz: %s." % prov.display_name if result["victory"] else "Atak odparty."
		_attack_result_war = war
		emit_signal("province_attacked", province_id)
	refresh()

func _on_cb_chosen(cb: String, defender_id: String) -> void:
	_execute_war(defender_id, cb)

func _on_cb_cancelled() -> void:
	if state != null and province_id != "":
		refresh()

func _execute_war(defender_id: String, cb: String) -> void:
	var wm := WarManager.new()
	var war := wm.declare_war(state.get_player_religion().id, defender_id, cb, state)
	if war != null:
		emit_signal("war_declared", defender_id, cb)
		refresh()

func _on_mission_pressed() -> void:
	var prov: Province = state.province_graph.get_province(province_id)
	var dm := DiplomacyManager.new()
	if dm.send_missionaries(state, state.get_player_religion().id, prov.owner):
		emit_signal("missionaries_sent", prov.owner)
		refresh()

func _on_diplomacy_pressed() -> void:
	var prov: Province = state.province_graph.get_province(province_id)
	if prov != null:
		emit_signal("navigate_to_diplomacy", prov.owner)
```

`scripts/ui/map/ProvinceDetailPanel.gd`:

```diff
@@ -4,4 +4,5 @@ extends PanelContainer
 signal navigate_to_diplomacy(religion_id: String)
 signal war_declared(defender_id: String, cb: String)
+signal province_attacked(province_id: String)
 signal missionaries_sent(target_id: String)
 
@@ -17,4 +18,5 @@ func _ready() -> void:
 	_actions.navigate_to_diplomacy.connect(_on_navigate)
 	_actions.war_declared.connect(_on_war)
+	_actions.province_attacked.connect(_on_attack)
 	_actions.missionaries_sent.connect(_on_missionaries)
 
@@ -48,4 +50,8 @@ func _on_war(defender_id: String, cb: String) -> void:
 	refresh()
 
+func _on_attack(province_id: String) -> void:
+	emit_signal("province_attacked", province_id)
+	refresh()
+
 func _on_missionaries(target_id: String) -> void:
 	emit_signal("missionaries_sent", target_id)
```

- [ ] **Step 4:** `godot --headless --path . --import`, potem `TEST` — PASS, 70 / 965. 
- [ ] **Step 5:** `git add scenes/ui/map/ProvinceActions.tscn scripts/ui/UIConstants.gd scripts/ui/map/CBPicker.gd scripts/ui/map/MapTab.gd scripts/ui/map/ProvinceActions.gd scripts/ui/map/ProvinceDetailPanel.gd tests/ui/test_casus_belli_labels.gd* tests/ui/test_province_war_actions.gd*`, commit `feat: atak z mapy i wybór casus belli z kosztem (spec 23)`.

### Task 7: zakładka Świat: propozycja pokoju

Układ wiersza: opis i powód (0), sobór pokojowy (1), „Biały pokój” (2), „Pokój z aneksją” (3, tylko atakujący). Pokonany gracz ma wszystkie trzy nieaktywne, z powodem w tekście; blokada jest w UI, bo `peace_block_reason` obsługuje też jego religię rządzoną regułami NPC.

**Files:**
- Modify: `scripts/ui/UIConstants.gd`
- Modify: `scripts/ui/world/ConflictSection.gd`
- Test: `tests/ui/test_conflict_section.gd`

- [ ] **Step 1: testy**

`tests/ui/test_conflict_section.gd`:

```diff
@@ -107,2 +107,82 @@ func test_peace_council_emits_state_changed():
 	btn.emit_signal("pressed")
 	assert_signal_emitted(s, "state_changed")
+
+# === Spec 23 etap 3: pokój ===
+
+func _war(state: Node, attacker_id: String = "islam", defender_id: String = "zoroastrianism") -> War:
+	var war: War = WarScript.new()
+	war.attacker_id = attacker_id
+	war.defender_id = defender_id
+	war.casus_belli = "border_dispute"
+	war.state = "BATTLING"
+	state.active_wars.append(war)
+	return war
+
+func _row(s: ConflictSection) -> HBoxContainer:
+	return s.get_node("%ListVBox").get_child(0)
+
+func _details(s: ConflictSection) -> String:
+	return _row(s).get_child(0).get_node("Details").text
+
+func test_peace_refusals_are_visible_text():
+	var state := _make_state()
+	add_child_autofree(state)
+	_war(state)
+	var s := await _instance(state)
+	assert_eq(_row(s).get_child_count(), 4)
+	assert_eq(_row(s).get_child(2).text, "Biały pokój")
+	assert_true(_row(s).get_child(2).disabled)
+	assert_true(_row(s).get_child(3).disabled)
+	assert_string_contains(_details(s), "Biały pokój: odmówią, dopóki ich zmęczenie nie przekroczy 40.")
+	assert_string_contains(_details(s), "Pokój z aneksją: najpierw zdobądź prowincję")
+	assert_string_contains(_row(s).get_child(0).get_child(0).text, "Spór graniczny")
+
+func test_annexation_button_takes_the_occupied_province():
+	var state := _make_state()
+	add_child_autofree(state)
+	var war := _war(state)
+	war.contested_provinces = ["persja"]
+	state.get_religion("zoroastrianism").war_weariness = 61.0
+	var s := await _instance(state)
+	assert_string_contains(_details(s), "Okupowane: Persja")
+	watch_signals(s)
+	_row(s).get_child(3).emit_signal("pressed")
+	assert_eq(state.province_graph.get_province("persja").owner, "islam")
+	assert_signal_emitted(s, "state_changed")
+	assert_false(s.visible)
+
+func test_white_peace_button_ends_the_war_without_annexation():
+	var state := _make_state()
+	add_child_autofree(state)
+	var war := _war(state)
+	war.contested_provinces = ["persja"]
+	state.get_religion("zoroastrianism").war_weariness = 41.0
+	var s := await _instance(state)
+	assert_true(_row(s).get_child(3).disabled)
+	_row(s).get_child(2).emit_signal("pressed")
+	assert_eq(state.active_wars.size(), 0)
+	assert_eq(state.province_graph.get_province("persja").owner, "zoroastrianism")
+
+func test_defender_has_no_annexation_button():
+	var state := _make_state()
+	add_child_autofree(state)
+	_war(state, "zoroastrianism", "islam")
+	var s := await _instance(state)
+	assert_eq(_row(s).get_child_count(), 3)
+
+func test_defeated_player_cannot_decide_about_war():
+	var state := _make_state()
+	add_child_autofree(state)
+	var war := _war(state)
+	war.contested_provinces = ["persja"]
+	state.get_religion("zoroastrianism").war_weariness = 61.0
+	state.get_player_religion().prestige = 100
+	var s := await _instance(state)
+	for i in [1, 2, 3]:
+		assert_false(_row(s).get_child(i).disabled, "przed klęską: %d" % i)
+	state.get_player_religion().defeated_at_turn = 1
+	s.refresh()
+	await get_tree().process_frame
+	for i in [1, 2, 3]:
+		assert_true(_row(s).get_child(i).disabled, "po klęsce: %d" % i)
+	assert_string_contains(_details(s), "Twoja religia została pokonana")
```

- [ ] **Step 2:** `TEST` — FAIL: 70 / 970, 5 nowych testów FAIL.
- [ ] **Step 3: implementacja**

`scripts/ui/UIConstants.gd`:

```diff
@@ -212,4 +212,10 @@ static func casus_belli_label(cb: String) -> String:
 	return CASUS_BELLI_LABELS.get(cb, cb)
 
+static func province_names(province_ids: Array, state: Node) -> String:
+	var names: Array[String] = []
+	for id: String in province_ids:
+		names.append(state.province_graph.get_province(id).display_name)
+	return ", ".join(names)
+
 # Wspólne tokeny oprawy i geometrii interfejsu.
 const COLOR_INK: Color = Color("171d1b")
```

`scripts/ui/world/ConflictSection.gd` (cała nowa treść):

```gdscript
class_name ConflictSection
extends VBoxContainer

signal state_changed

const WAR_STATE_TEXTS: Dictionary = {
	"MOBILIZING": "mobilizacja",
	"BATTLING": "walki",
	"OCCUPYING": "utrwalanie okupacji",
}

var state: Node = null

@onready var _header_label: Label = %HeaderLabel
@onready var _list_vbox: VBoxContainer = %ListVBox

func bind_state(s: Node) -> void:
	state = s
	refresh()

func refresh() -> void:
	if state == null:
		return
	for child in _list_vbox.get_children():
		child.queue_free()

	var player_id: String = state.player_religion_id
	var wars := _player_wars(player_id)

	visible = wars.size() > 0
	_header_label.text = "⚔ Aktywne konflikty (%d)" % wars.size()

	for war: War in wars:
		var row := _build_row(war, player_id)
		_list_vbox.add_child(row)

func _player_wars(player_id: String) -> Array[War]:
	var wars: Array[War] = []
	for war: War in state.active_wars:
		if war.state == "ENDED":
			continue
		if war.attacker_id == player_id or war.defender_id == player_id:
			wars.append(war)
	return wars

func _build_row(war: War, player_id: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var is_attacker := war.attacker_id == player_id
	var other_id: String = war.defender_id if is_attacker else war.attacker_id
	var other: Religion = state.get_religion(other_id)
	var player: Religion = state.get_player_religion()
	var wm := WarManager.new()

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	var title := Label.new()
	title.text = "🔥 %s · %s · %s · %s" % [
		other.display_name,
		"atakujesz" if is_attacker else "bronisz się",
		UIConstants.casus_belli_label(war.casus_belli),
		WAR_STATE_TEXTS.get(war.state, war.state),
	]
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.tooltip_text = title.text
	info.add_child(title)

	var council := _add_button(row, "Sobór Pokojowy (25⚑)", _on_peace_council_pressed.bind(war))
	var defeated := player.defeated_at_turn != -1
	council.disabled = defeated or player.prestige < DiplomacyManager.PEACE_COUNCIL_PRESTIGE_COST

	var lines: Array[String] = ["Bitwy wygrane przez atakującego: %d z %d · zmęczenie: Ty %d, oni %d" % [
		war.battles_won, war.battles_won + war.battles_lost, int(player.war_weariness), int(other.war_weariness)]]
	var occupied := wm.occupied_provinces(war, state)
	if not occupied.is_empty():
		lines.append("Okupowane: " + UIConstants.province_names(occupied, state))
	if defeated:
		lines.append("Twoja religia została pokonana: o wojnie i pokoju nie decydujesz już Ty.")
	_add_peace_button(row, wm, war, "Biały pokój", {}, lines, defeated)
	if is_attacker:
		_add_peace_button(row, wm, war, "Pokój z aneksją", wm.annexation_terms(war, state), lines, defeated)

	var details := Label.new()
	details.name = "Details"
	details.text = "\n".join(lines)
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.theme_type_variation = &"Caption"
	info.add_child(details)
	return row

func _add_button(row: HBoxContainer, text: String, action: Callable) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(action)
	row.add_child(btn)
	return btn

# Powód odmowy trafia do widocznych szczegółów wojny, nie tylko do podpowiedzi.
func _add_peace_button(row: HBoxContainer, wm: WarManager, war: War, text: String, terms: Dictionary, lines: Array[String], defeated: bool) -> void:
	var btn := _add_button(row, text, _on_peace_pressed.bind(war, terms))
	var reason := wm.peace_block_reason(war, state.player_religion_id, terms, state)
	btn.disabled = defeated or reason != ""
	if btn.disabled and not defeated:	# po klęsce jeden wspólny powód zamiast osobnych
		lines.append("%s: %s" % [text, _peace_block_text(reason, terms)])

func _peace_block_text(reason: String, terms: Dictionary) -> String:
	match reason:
		"refused":
			return "odmówią, dopóki ich zmęczenie nie przekroczy %d." % int(
				WarManager.ACCEPT_ANNEXATION_WEARINESS if terms.has("annexation") else WarManager.ACCEPT_WHITE_PEACE_WEARINESS)
		"no_occupation":
			return "najpierw zdobądź prowincję (mapa → Atakuj)."
		"game_over":
			return "gra jest rozstrzygnięta."
	return "niedostępne."

func _on_peace_pressed(war: War, terms: Dictionary) -> void:
	if WarManager.new().propose_peace(war, state.player_religion_id, terms, state):
		emit_signal("state_changed")
	refresh()

func _on_peace_council_pressed(_war: War) -> void:
	var dm := DiplomacyManager.new()
	var ok := dm.peace_council(state, state.player_religion_id)
	if ok:
		emit_signal("state_changed")
	refresh()
```

- [ ] **Step 4:** `godot --headless --path . --import`, potem `TEST` — PASS, 70 / 970. 
- [ ] **Step 5:** `git add scripts/ui/UIConstants.gd scripts/ui/world/ConflictSection.gd tests/ui/test_conflict_section.gd`, commit `feat: propozycja pokoju w zakładce Świat (spec 23)`.

### Task 8: okienko propozycji pokoju i klęski

Kolejność w `MainShell`: koniec gry, klęska gracza, teologia klęski, propozycja pokoju. Okienko nie ma zamknięcia bez wyboru, a „Zakończ turę” jest wtedy nieaktywne. Test rozmiaru pilnuje, że „Zakończ turę” i przyciski wojny mieszczą się w 1280x720.

**Files:**
- Create: `scenes/ui/dialogs/WarDecisionDialog.tscn`
- Modify: `scripts/ui/MainShell.gd`
- Create: `scripts/ui/dialogs/WarDecisionDialog.gd`
- Test: `tests/ui/test_war_decision_dialog.gd` (nowy)

- [ ] **Step 1: testy**

`tests/ui/test_war_decision_dialog.gd` (nowy plik):

```gdscript
extends GutTest

const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")

func _state(player_id: String) -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	add_child_autofree(gs)
	return gs

func _shell(state: Node) -> MainShell:
	var shell: MainShell = MainShellScene.instantiate()
	shell.state = state
	add_child_autofree(shell)
	shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
	shell.size = Vector2(1280, 720)
	await get_tree().process_frame
	shell.bind_state(state)
	await get_tree().process_frame
	return shell

# Słowianie okupują Trację i żądają jej od gracza (Bizancjum).
func _annexation_offer(state: Node) -> War:
	var war := War.new()
	war.attacker_id = "slavic_paganism"
	war.defender_id = "eastern_christianity"
	war.state = "BATTLING"
	war.battles_won = 1
	war.contested_provinces = ["tracja"]
	state.active_wars.append(war)
	var wm := WarManager.new()
	assert_true(wm.propose_peace(war, "slavic_paganism", wm.annexation_terms(war, state), state))
	return war

func _defeat(state: Node) -> void:
	var war := War.new()
	war.attacker_id = state.player_religion_id
	war.defender_id = "slavic_paganism"
	state.active_wars.append(war)
	WarManager.new().force_loss(war, state.player_religion_id, state)

func _option(shell: MainShell, index: int) -> Button:
	return shell._war_dialog.get_node("%OptionsBox").get_child(index)

func test_no_decision_no_dialog() -> void:
	var shell := await _shell(_state("eastern_christianity"))
	assert_null(shell._war_dialog)
	assert_false(shell.is_end_turn_disabled())

func test_accepting_the_offer_hands_over_the_province() -> void:
	var state := _state("eastern_christianity")
	_annexation_offer(state)
	var shell := await _shell(state)
	assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text, "Oddasz: Tracja.")
	assert_true(shell.is_end_turn_disabled())
	_option(shell, 0).emit_signal("pressed")
	assert_eq(state.province_graph.get_province("tracja").owner, "slavic_paganism")
	assert_null(shell._war_dialog)
	assert_false(shell.is_end_turn_disabled())

func test_rejecting_the_offer_keeps_the_war() -> void:
	var state := _state("eastern_christianity")
	var war := _annexation_offer(state)
	var shell := await _shell(state)
	_option(shell, 1).emit_signal("pressed")
	assert_eq(war.state, "BATTLING")
	assert_eq(state.pending_peace_offers.size(), 0)
	assert_null(shell._war_dialog)

func test_defeat_requires_a_choice_before_end_turn() -> void:
	var state := _state("eastern_christianity")
	_defeat(state)
	var shell := await _shell(state)
	assert_true(shell.is_end_turn_disabled())
	assert_eq(shell._war_dialog.get_node("%OptionsBox").get_child_count(), 3)
	assert_eq(_option(shell, 1).text, "Wola niezbadana (Mistycyzm +8)")
	var before: float = state.get_player_religion().get_axis("A")
	_option(shell, 1).emit_signal("pressed")
	assert_eq(state.get_player_religion().get_axis("A"), before - 8.0)
	assert_false(shell.is_end_turn_disabled())

func test_decisions_come_one_at_a_time_defeat_first() -> void:
	var state := _state("eastern_christianity")
	_annexation_offer(state)
	_defeat(state)
	var shell := await _shell(state)
	assert_string_contains(shell._war_dialog.get_node("%TitleLabel").text, "Klęska")
	_option(shell, 0).emit_signal("pressed")
	assert_string_contains(shell._war_dialog.get_node("%TitleLabel").text, "żąda ziem")
	assert_true(shell.is_end_turn_disabled())
	_option(shell, 0).emit_signal("pressed")
	assert_null(shell._war_dialog)
	assert_false(shell.is_end_turn_disabled())

func test_game_over_wins_over_pending_decisions() -> void:
	var state := _state("eastern_christianity")
	_defeat(state)
	state.game_outcome = GameOutcome.new()
	var shell := await _shell(state)
	assert_null(shell._war_dialog)
	assert_eq(shell.get_active_game_over_dialog_count(), 1)
	assert_true(shell.is_end_turn_disabled())

func test_end_turn_and_war_controls_fit_1280x720() -> void:
	var state := _state("western_christianity")
	var player: Religion = state.get_player_religion()
	player.get_faction("papiestwo").tension = 90.0
	for other_id: String in ["eastern_christianity", "coptic_christianity", "arabian_paganism"]:
		var war := War.new()
		war.attacker_id = player.id
		war.defender_id = other_id
		war.casus_belli = "nawrocenie_mieczem"
		war.contested_provinces.append(state.province_graph.provinces_with_owner(other_id)[0].id)
		state.active_wars.append(war)
	var shell := await _shell(state)
	for tab: String in ["map", "world"]:
		shell.set_current_tab(tab)
		if tab == "map":
			shell.get_node("%MapTab").get_node("%MapView").get_node_for_id("karthago").get_node("%ClickArea").emit_signal("pressed")
		await get_tree().process_frame
		await get_tree().process_frame
		var end_turn: Rect2 = shell.get_node("%Header").get_node("%EndTurnButton").get_global_rect()
		assert_true(Rect2(0, 0, 1280, 720).encloses(end_turn), "%s: %s" % [tab, end_turn])
	var rows: Array = shell.get_node("%WorldTab").get_node("%ConflictSection").get_node("%ListVBox").get_children().filter(
		func(r: Node) -> bool: return not r.is_queued_for_deletion())
	assert_eq(rows.size(), 3, "wiersz na każdą wojnę")
	for row: Node in rows:
		assert_true(row.is_visible_in_tree())
		for i in range(1, 4):
			assert_true(Rect2(0, 0, 1280, 720).encloses(row.get_child(i).get_global_rect()), row.get_child(i).text)
```

- [ ] **Step 2:** `TEST` — FAIL: 71 / 977, 6 z 7 nowych testów FAIL (brak `_war_dialog`; test rozmiaru 1280x720 przechodzi od razu).
- [ ] **Step 3: implementacja**

`scenes/ui/dialogs/WarDecisionDialog.tscn` (nowy plik):

```ini
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/ui/dialogs/WarDecisionDialog.gd" id="1"]

[node name="WarDecisionDialog" type="Control"]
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
custom_minimum_size = Vector2(600, 0)

[node name="Box" type="VBoxContainer" parent="Center/Panel"]

[node name="TitleLabel" type="Label" parent="Center/Panel/Box"]
unique_name_in_owner = true
theme_type_variation = &"Heading"
autowrap_mode = 3

[node name="BodyLabel" type="Label" parent="Center/Panel/Box"]
unique_name_in_owner = true
autowrap_mode = 3

[node name="OptionsBox" type="VBoxContainer" parent="Center/Panel/Box"]
unique_name_in_owner = true
```

`scripts/ui/MainShell.gd`:

```diff
@@ -3,4 +3,5 @@ extends Control
 
 const GameOverDialogScene := preload("res://scenes/ui/dialogs/GameOverDialog.tscn")
+const WarDecisionDialogScene := preload("res://scenes/ui/dialogs/WarDecisionDialog.tscn")
 
 @onready var _header: Header = %Header
@@ -18,4 +19,5 @@ var _shown_outcome_modal: bool = false
 var _shown_defeat_modal: bool = false
 var _active_dialog: GameOverDialog = null
+var _war_dialog: WarDecisionDialog = null
 
 func _ready() -> void:
@@ -55,4 +57,5 @@ func refresh() -> void:
 		_world_tab.refresh()
 	_refresh_game_over_state()
+	_refresh_war_decision()
 
 func _refresh_game_over_state() -> void:
@@ -72,4 +75,37 @@ func _refresh_game_over_state() -> void:
 			_show_player_defeat_dialog(player)
 
+# Jedna decyzja naraz; End Turn wraca dopiero po ostatniej (spec 23).
+func _refresh_war_decision() -> void:
+	if state == null:
+		return
+	if _war_dialog == null:
+		_show_next_war_decision()
+	_header.set_end_turn_enabled(state.game_outcome == null and _war_dialog == null)
+
+func _show_next_war_decision() -> void:
+	var player: Religion = state.get_player_religion()
+	if state.game_outcome != null or player == null or player.defeated_at_turn != -1:
+		return
+	for event: DefeatEvent in state.pending_defeat_events:
+		if event.religion_id == player.id:
+			_open_war_dialog().show_defeat(event)
+			return
+	for offer: PeaceOffer in state.pending_peace_offers:
+		if WarManager.new().is_offer_valid(offer, state):
+			_open_war_dialog().show_peace_offer(offer)
+			return
+
+func _open_war_dialog() -> WarDecisionDialog:
+	_war_dialog = WarDecisionDialogScene.instantiate()
+	add_child(_war_dialog)
+	_war_dialog.bind_state(state)
+	_war_dialog.resolved.connect(_on_war_decision_resolved)
+	return _war_dialog
+
+func _on_war_decision_resolved() -> void:
+	_war_dialog.queue_free()
+	_war_dialog = null
+	refresh()
+
 func _show_outcome_dialog(outcome: GameOutcome) -> void:
 	_active_dialog = GameOverDialogScene.instantiate()
```

`scripts/ui/dialogs/WarDecisionDialog.gd` (nowy plik):

```gdscript
class_name WarDecisionDialog
extends Control

# Okienko decyzji wojennej gracza: propozycja pokoju od NPC albo teologia klęski (spec 23).
# Nie ma przycisku zamknięcia: decyzja jest wymagana przed zakończeniem tury.
signal resolved

var _state: Node = null

@onready var _title: Label = %TitleLabel
@onready var _body: Label = %BodyLabel
@onready var _options: VBoxContainer = %OptionsBox

func _ready() -> void:
	%BackgroundDim.color = UIConstants.COLOR_MODAL_DIM

func bind_state(s: Node) -> void:
	_state = s

func show_peace_offer(offer: PeaceOffer) -> void:
	var wm := WarManager.new()
	var sender: Religion = _state.get_religion(offer.from_id)
	var player: Religion = _state.get_player_religion()
	var lines: Array[String] = []
	if offer.terms.has("annexation"):
		_title.text = "%s żąda ziem za pokój" % sender.display_name
		lines.append("Oddasz: %s." % UIConstants.province_names(wm.demanded_provinces(offer.war, offer.terms, _state), _state))
	else:
		_title.text = "%s proponuje biały pokój" % sender.display_name
		var occupied := wm.occupied_provinces(offer.war, _state)
		if occupied.is_empty():
			lines.append("Granice się nie zmienią.")
		else:
			lines.append("Okupowane prowincje wrócą do właściciela: %s." % UIConstants.province_names(occupied, _state))
	lines.append("Zmęczenie wojną: Ty %d, oni %d. Klęska przy %d." % [
		int(player.war_weariness), int(sender.war_weariness), int(WarManager.WEARINESS_FORCED_PEACE)])
	_body.text = "\n".join(lines)
	_add_option("Przyjmij", func() -> void: wm.answer_peace_offer(offer, true, _state))
	_add_option("Odrzuć — walczymy dalej", func() -> void: wm.answer_peace_offer(offer, false, _state))

func show_defeat(event: DefeatEvent) -> void:
	var opponent: Religion = _state.get_religion(event.opponent_id)
	_title.text = "Klęska w wojnie: %s" % opponent.display_name
	_body.text = "Wierni są wyczerpani i pytają, dlaczego przegraliśmy. Odpowiedź zmieni doktrynę."
	if not event.lost_provinces.is_empty():
		_body.text = "Utracone prowincje: %s.\n%s" % [UIConstants.province_names(event.lost_provinces, _state), _body.text]
	for i in event.options.size():
		var option: Dictionary = event.options[i]
		var delta: float = option["delta"]
		var pole: String = UIConstants.AXIS_POLE_NAMES[option["axis"]][1 if delta > 0.0 else -1]
		_add_option("%s (%s +%d)" % [option["label"], pole, int(absf(delta))],
			func() -> void: WarManager.new().resolve_defeat(event, i, _state))

func _add_option(text: String, action: Callable) -> void:
	var btn := Button.new()
	btn.text = text
	btn.pressed.connect(func() -> void:
		action.call()
		emit_signal("resolved"))
	_options.add_child(btn)
```

- [ ] **Step 4:** `godot --headless --path . --import`, potem `TEST` — PASS, 71 / 977. Godot musi znać nową klasę `WarDecisionDialog`: przed testem uruchom `godot --headless --path . --import`.
- [ ] **Step 5:** `git add scenes/ui/dialogs/WarDecisionDialog.tscn scripts/ui/MainShell.gd scripts/ui/dialogs/WarDecisionDialog.gd* tests/ui/test_war_decision_dialog.gd*`, commit `feat: okienko pokoju i teologii klęski (spec 23)`.

## Chunk 3: osiągalność, pomiar, prawdziwe okno

### Task 9: każda religia może zdobyć prowincję

Test charakteryzujący: powinien przejść od razu, bo mechanika już jest. Jeśli padnie, to błąd z Tasków 1–4: napraw kod, nie test.

**Files:**
- Test: `tests/engine/test_war_reachability.gd` (nowy)

- [ ] **Step 1: test**

```gdscript
extends GutTest

# Spec 23 etap 3: każda religia może zdobyć prowincję, używając tylko akcji dostępnych w UI.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const PLAYABLE: Array[String] = ["islam", "western_christianity", "eastern_christianity",
	"zoroastrianism", "coptic_christianity", "arabian_paganism", "slavic_paganism"]
const MAX_TURNS := 40

func _new_game(player_id: String) -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	autofree(gs)
	return gs

func _player_turn(gs: Node, rng: RandomNumberGenerator) -> void:
	var wm := WarManager.new()
	var player: Religion = gs.get_player_religion()
	var fighting := false
	for war: War in gs.active_wars.duplicate():
		if war.attacker_id != player.id:
			continue
		fighting = true
		if wm.propose_peace(war, player.id, wm.annexation_terms(war, gs), gs):
			continue
		var targets := wm.attackable_provinces(war, gs)
		if not targets.is_empty():
			wm.attack_province(war, targets[0], gs, rng)
	if fighting:
		return
	for other: Religion in gs.all_religions():
		var cbs := wm.declarable_casus_belli(player, other, gs)
		if wm.shares_border(player.id, other.id, gs) and not cbs.is_empty():
			wm.declare_war(player.id, other.id, cbs[0], gs)
			return

func test_every_religion_can_conquer_a_province() -> void:
	for player_id: String in PLAYABLE:
		var gs := _new_game(player_id)
		var rng := RandomNumberGenerator.new()
		rng.seed = 1
		var tm := TurnManager.new()
		tm.set_ai_override(AIManager.new(rng))
		var start: int = gs.province_graph.provinces_with_owner(player_id).size()
		for i in MAX_TURNS:
			_player_turn(gs, rng)
			if gs.province_graph.provinces_with_owner(player_id).size() > start:
				break
			tm.process_turn(gs)
		assert_gt(gs.province_graph.provinces_with_owner(player_id).size(), start, player_id)
		gut.p("%s: pierwsza zdobycz w turze %d" % [player_id, gs.current_turn])
```

- [ ] **Step 2: sprawdź, że test wykrywa regresję.** W `WarManager.attack_block_reason` wstaw tymczasowo `return "not_adjacent"` jako pierwszą linię, uruchom `TEST` (nowy test FAIL dla 7 religii, obok testów ataku), cofnij i potwierdź pustym `git diff scripts/`.
- [ ] **Step 3:** `godot --headless --path . --import`, potem `TEST` — PASS, 72 / 978.
- [ ] **Step 4:** `git add tests/engine/test_war_reachability.gd*`, commit `test: każda religia może zdobyć prowincję (spec 23)`.

### Task 10: pomiar agresywnego gracza (bez strojenia)

Niczego nie commituje. Tryby: `greedy` (najlepsza szansa na wygraną), `holy` (najpierw cudze święte miejsca), `citadel_*` (szybki plan Koptów: pokój, własna wojna, najazd sąsiada). Po 5 ziaren, do 200 tur.

- [ ] **Step 1:** zapisz jako `/tmp/s3-aggressor.gd`:

```gdscript
extends SceneTree

# Pomiar etapu 3: agresywny gracz (tylko akcje dostępne w UI) i szybki plan Koptów.
const PLAYABLE: Array[String] = ["islam", "western_christianity", "eastern_christianity",
	"zoroastrianism", "coptic_christianity", "arabian_paganism", "slavic_paganism"]
const SEEDS := 5
const MAX_OWN_WEARINESS := 72.0
const MAX_ENEMY_WEARINESS := 78.0

var wm := WarManager.new()
var ai: AIManager

func _initialize() -> void:
	for mode: String in ["greedy", "holy"]:
		for player_id: String in PLAYABLE:
			for seed_value in range(1, SEEDS + 1):
				_play(player_id, seed_value, mode)
	for variant: String in ["peace", "war", "attacked"]:
		for seed_value in range(1, SEEDS + 1):
			_play("coptic_christianity", seed_value, "citadel_" + variant)
	quit()

func _new_game(player_id: String, seed_value: int) -> Node:
	seed(seed_value)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	ai = AIManager.new(rng)
	var gs: Node = load("res://scripts/engine/GameState.gd").new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	return gs

func _play(player_id: String, seed_value: int, mode: String) -> void:
	var gs := _new_game(player_id, seed_value)
	var tm := TurnManager.new()
	tm.set_ai_override(ai)
	var player: Religion = gs.get_player_religion()
	var log_line: Array[String] = []
	var owned: int = gs.province_graph.provinces_with_owner(player_id).size()
	if mode == "citadel_attacked":
		# Jedyny ręcznie ustawiony stan: sąsiad ma dość napięcia, żeby zaatakować.
		DiplomacyManager.new().get_or_create_relation(gs, "coptic_christianity", "eastern_christianity").military_tension = 100.0
	while not gs.is_game_over() and player.defeated_at_turn == -1:
		_decisions(gs, player)
		if mode.begins_with("citadel"):
			_doctrine_to_citadel(gs, player)
		_factions(gs, player)
		if mode in ["greedy", "holy", "citadel_war"]:
			_war_turn(gs, player, mode)
		tm.process_turn(gs)
		var now: int = gs.province_graph.provinces_with_owner(player_id).size()
		if now != owned:
			log_line.append("t%d:%d" % [gs.current_turn, now])
			owned = now
	var defeated: Array[String] = []
	for r: Religion in gs.all_religions():
		if r.defeated_at_turn != -1:
			defeated.append("%s/%s@%d" % [r.id, r.defeated_reason, r.defeated_at_turn])
	var end: String = "PRZEGRANA %s" % player.defeated_reason if gs.game_outcome == null \
			else "%s %s" % [gs.game_outcome.winner_id, gs.game_outcome.reason]
	print("%s|%s|%d|%s|%d|zmęczenie %d|%s|przegrani: %s" % [mode, player_id, seed_value, end, gs.current_turn,
		int(player.war_weariness), " ".join(log_line), ", ".join(defeated)])
	gs.free()

func _decisions(gs: Node, player: Religion) -> void:
	for event: DefeatEvent in gs.pending_defeat_events.duplicate():
		if event.religion_id == player.id:
			wm.resolve_defeat(event, ai.choose_defeat_option(player, event), gs)
	for offer: PeaceOffer in gs.pending_peace_offers.duplicate():
		var gives_nothing := offer.terms.is_empty() and wm.occupied_provinces(offer.war, gs).is_empty()
		wm.answer_peace_offer(offer, gives_nothing, gs)

func _factions(gs: Node, player: Religion) -> void:
	var worst := player.most_tense_faction()
	if worst != null and worst.tension > 40.0:
		SchismManager.new().respond(gs, player, worst, "concession")

func _doctrine_to_citadel(gs: Node, player: Religion) -> void:
	if player.get_axis("D") < VictoryManager.COPTIC_AXIS_D_REQUIRED:
		DoctrineManager.new().perform(gs, player, DoctrineManager.ACTION_COUNCIL, "D", 1)

func _war_turn(gs: Node, player: Religion, mode: String) -> void:
	var fighting := false
	for war: War in gs.active_wars.duplicate():
		if war.attacker_id != player.id:
			if wm.propose_peace(war, player.id, {}, gs):
				continue
			continue
		fighting = true
		var targets := wm.attackable_provinces(war, gs)
		var wants := wm.annexation_terms(war, gs)
		if targets.is_empty() or player.war_weariness > 60.0 or mode == "holy":
			if wm.propose_peace(war, player.id, wants, gs):
				continue
		if player.war_weariness > 75.0:
			if wm.occupied_provinces(war, gs).is_empty() and wm.propose_peace(war, player.id, {}, gs):
				continue
			DiplomacyManager.new().peace_council(gs, player.id)
		if not targets.is_empty():
			wm.attack_province(war, _best_target(gs, war, targets, player, mode), gs, ai.rng)
	if fighting:
		return
	if player.war_weariness > MAX_OWN_WEARINESS:
		if player.prestige > 60:
			DiplomacyManager.new().peace_council(gs, player.id)
		return
	var best := {}
	for other: Religion in gs.all_religions():
		# Bardziej zmęczony przeciwnik padnie w czasie mobilizacji, bez bitwy i bez zdobyczy.
		if other == player or other.war_weariness > MAX_ENEMY_WEARINESS:
			continue
		for cb: String in wm.declarable_casus_belli(player, other, gs):
			var trial := War.new()
			trial.attacker_id = player.id
			trial.defender_id = other.id
			trial.casus_belli = cb
			trial.state = "BATTLING"
			var targets := wm.attackable_provinces(trial, gs)
			if targets.is_empty():
				continue
			var target := _best_target(gs, trial, targets, player, mode)
			var score := _score(gs, trial, target, player, mode)
			if score > best.get("score", -1.0):
				best = {"score": score, "other": other.id, "cb": cb}
	if not best.is_empty():
		wm.declare_war(player.id, best["other"], best["cb"], gs)

# "holy": cel dający zwycięstwo jedną aneksją (cudze święte miejsce) przed innymi.
func _score(gs: Node, war: War, province_id: String, player: Religion, mode: String) -> float:
	var province: Province = gs.province_graph.get_province(province_id)
	var bonus := 1.0 if mode == "holy" and province.is_holy_site and not player.holy_sites.has(province_id) else 0.0
	return bonus + wm.win_chance(war, province_id, gs)

func _best_target(gs: Node, war: War, targets: Array[String], player: Religion, mode: String) -> String:
	var best := targets[0]
	for id: String in targets:
		if _score(gs, war, id, player, mode) > _score(gs, war, best, player, mode):
			best = id
	return best
```

- [ ] **Step 2:** `godot --headless --path . -s /tmp/s3-aggressor.gd` (około 10 s). Każda linia: tryb, religia, ziarno, zwycięzca i powód, tura, zmęczenie gracza, zmiany liczby prowincji, pokonani.
- [ ] **Step 3: porównaj z pomiarem na prototypie** (te same tryby i ziarna):

| Religia | `greedy` | `holy` |
|---|---|---|
| zoroastrianism | wygrywa `zoroastrianism_renaissance`, tura 23 (5/5) | to samo |
| eastern_christianity | wygrywa `holy_land`, tura 23 (5/5) | to samo |
| coptic_christianity | wygrywa `holy_land`, tury 52–59 (5/5) | wygrywa `holy_land`, tura 23 (5/5) |
| slavic_paganism | wygrywa `slavic_sacred_groves`, tura 42 (5/5) | to samo |
| western_christianity | limit tur, wygrywa eastern_christianity (5/5) | to samo |
| islam | limit tur, wygrywa eastern_christianity (5/5) | limit tur, wygrywa eastern_christianity (3/5); wygrywa zoroastrianism `zoroastrianism_renaissance`, tury 176 i 194 (2/5) |
| arabian_paganism | limit tur, wygrywa eastern_christianity (5/5); islam wyeliminowany w turze 56 | to samo |

„Cytadela Pustelnicza” Koptów: tura 22 we wszystkich trzech wariantach (15/15). `domination` nie wystąpiła ani razu. W `citadel_attacked` napięcie sąsiada jest ustawione ręcznie na 100.

- [ ] **Step 4: ZATRZYMAJ SIĘ i zgłoś użytkownikowi** tabelę (religia, zwycięzca, powód, tura, eliminacje) i decyzje do podjęcia: wczesne `holy_land` i `zoroastrianism_renaissance` po jednej aneksji, `slavic_sacred_groves`, warunek „wojna lub prowincja” dla Koptów, klęska atakującego przy równym zmęczeniu, Sobór Pokojowy bez limitu na turę. Nie zmieniaj progów, warunków zwycięstwa ani danych.

### Task 11: prawdziwe okno i dokumentacja

**Files:**
- Modify: `CLAUDE.md`

- [ ] **Step 1:** zapisz jako `/tmp/s3-window.gd`:

```gdscript
extends SceneTree

# Scenariusze prawdziwego okna, etap 3. Argument po "--": conquest | defeat | invaded.
# Stan gry zmieniają wyłącznie kliknięcia; skrypt tylko go czyta.
const OUT := "/Users/tomaszrup/Projects/github.com/tomi77/church-manager/cmux-assets/spec-23-stage-3/"

var scenario := "conquest"
var gs: Node
var shell: Node
var failures := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		scenario = args[0]
	_run()

func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > 240000:
		print("WATCHDOG")
		quit(3)
	return false

func _frames(n: int = 4) -> void:
	for i in n:
		await process_frame

func _shot(name: String) -> void:
	_move(Vector2(640, 715))
	await _frames()
	if DisplayServer.get_name() == "headless":
		print("SHOT (pominięty) ", name)
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(OUT)
	root.get_texture().get_image().save_png(OUT + scenario + "-" + name + ".png")
	print("SHOT ", name)

func _move(p: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = p
	event.global_position = p
	root.push_input(event, true)

func _button(p: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = p
	event.global_position = p
	root.push_input(event, true)

# Prawdziwe kliknięcie; brak trafienia (zasłonięty albo poza oknem przycisk) to błąd.
func _click(button: BaseButton) -> void:
	var label: String = button.name
	if button is Button:
		label = "%s '%s'" % [button.name, button.text]
	var hit := [false]
	var mark := func() -> void: hit[0] = true
	button.pressed.connect(mark)
	# get_global_transform_with_canvas uwzględnia skalę mapy; okienko dodaje swoje położenie.
	var p: Vector2 = button.get_global_transform_with_canvas() * (button.size / 2.0)
	if button.get_window() != root:
		p += Vector2(button.get_window().position)
	_move(p)
	await _frames(2)
	_button(p, true)
	await _frames(1)
	_button(p, false)
	await _frames()
	if not hit[0]:
		failures += 1
		print("NIETRAFIONE ", label, " w ", p)
	if is_instance_valid(button) and button.pressed.is_connected(mark):
		button.pressed.disconnect(mark)

func _status(label: String) -> void:
	var player: Religion = gs.get_player_religion()
	var wars: Array[String] = []
	for war: War in gs.active_wars:
		wars.append("%s->%s %s okup=%s oni=%d" % [war.attacker_id, war.defender_id, war.state,
			war.contested_provinces, int(gs.get_religion(war.defender_id).war_weariness)])
	print("%s | tura %d prestiż %d zmęczenie %d prowincji %d | %s" % [label, gs.current_turn, player.prestige,
		int(player.war_weariness), gs.province_graph.provinces_with_owner(player.id).size(), "; ".join(wars)])

func _tab(name: String) -> void:
	await _click(shell.get_node("%TabBar").get_node("%" + name + "Button"))

func _select(province_id: String) -> ProvinceActions:
	await _tab("Map")
	await _click(shell.get_node("%MapTab").get_node("%MapView").get_node_for_id(province_id).get_node("%ClickArea"))
	return shell.get_node("%MapTab").get_node("%DetailPanel").get_node("%Actions")

func _option(index: int) -> void:
	await _click(shell._war_dialog.get_node("%OptionsBox").get_child(index))

func _end_turn() -> void:
	await _click(shell.get_node("%Header").get_node("%EndTurnButton"))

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

func _run() -> void:
	match scenario:
		"invaded":
			await _invaded()
		_:
			await _attacker_story()
	print("KONIEC ", scenario, " nietrafione=", failures)
	quit(1 if failures > 0 else 0)

func _attacker_story() -> void:
	await _start("islam")
	var actions := await _select("konstantynopol")
	await _shot("1-reason-no-border")
	actions = await _select("persja")
	await _click(actions.get_node("%WarButton"))
	await _shot("2-picker")
	await _click(actions.get_node("%CBPicker").get_node("%CBList").get_child(0))
	_status("wojna")
	await _shot("3-mobilization")
	await _end_turn()
	await _end_turn()
	var offer_seen := false
	for i in 45:
		if shell._war_dialog != null:
			var is_defeat: bool = not gs.pending_defeat_events.is_empty()
			_status("okienko: klęska" if is_defeat else "okienko: propozycja")
			if is_defeat:
				await _shot("7-defeat")
				await _option(1)
				_status("po wyborze teologii")
				await _shot("8-after-defeat")
				return
			if not offer_seen:
				await _shot("5-npc-offer")
			offer_seen = true
			await _option(1)
		if gs.active_wars.is_empty():
			print("Wojna skończyła się bez okienka")
			return
		actions = await _select("persja")
		if not actions.get_node("%AttackButton").disabled:
			await _click(actions.get_node("%AttackButton"))
			_status("atak")
			await _shot("4-attack")
		if scenario == "conquest" and offer_seen:
			await _tab("World")
			await _shot("6-peace-buttons")
			var row: Node = shell.get_node("%WorldTab").get_node("%ConflictSection").get_node("%ListVBox").get_child(0)
			var annex: Button = row.get_child(3)
			if not annex.disabled:
				await _click(annex)
				_status("po aneksji")
				await _select("persja")
				await _shot("7-annexed")
				return
		await _end_turn()

# Bizancjum atakuje gracza po serii interdyktów; żadnego ręcznego ustawiania napięcia.
func _invaded() -> void:
	await _start("western_christianity")
	for i in 60:
		if shell._war_dialog != null:
			_status("okienko")
			await _shot("2-npc-demand" if gs.pending_defeat_events.is_empty() else "2-defeat")
			await _option(0)
			_status("po przyjęciu")
			await _shot("3-after")
			return
		var rel := DiplomacyManager.new().get_or_create_relation(gs, "western_christianity", "eastern_christianity")
		if gs.active_wars.is_empty() and rel.military_tension < 75.0:
			await _tab("World")
			await _click(shell.get_node("%WorldTab").get_node("%RelationList")._items["eastern_christianity"].get_node("%RowButton"))
			var panel: ActionPanel = shell.get_node("%WorldTab").get_node("%ActionPanel")
			while rel.military_tension < 75.0 and not panel.get_node("%InterdictButton").disabled:
				await _click(panel.get_node("%InterdictButton"))
				await _click((panel.get_node("%ConfirmDialog") as ConfirmationDialog).get_ok_button())
			_status("interdykty, napięcie %d" % int(rel.military_tension))
			await _shot("1-interdicts")
		await _end_turn()
		_status("tura")
```

- [ ] **Step 2:** uruchom kolejno, każdy w tle, z wyjściem do pliku, **bez** `--headless`:
  - `godot --path . -s /tmp/s3-window.gd -- conquest`: brak granicy (powód tekstem), okno CB, wojna, atak, propozycja NPC (około 22. tury), odrzucenie, pokój z aneksją, Persja należy do gracza.
  - `godot --path . -s /tmp/s3-window.gd -- defeat`: gracz odrzuca propozycje, około 31. tury okienko klęski, wybór teologii.
  - `godot --path . -s /tmp/s3-window.gd -- invaded`: seria interdyktów kliknięta w UI doprowadza do wojny wypowiedzianej przez NPC i żądania aneksji.

  Walka jest losowa bez ziarna, więc tury mogą się różnić. Oczekiwane: `KONIEC … nietrafione=0`, kod wyjścia 0, brak `SCRIPT ERROR` i `WATCHDOG`. Skrypt zwraca 0 także wtedy, gdy scenariusz nie dojdzie do końca, więc sprawdź obecność ostatniego zrzutu: `conquest-7-annexed`, `defeat-8-after-defeat`, `invaded-3-after`. Gdy go brak, uruchom ponownie i opisz przyczynę.
- [ ] **Step 3: obejrzyj każdy zrzut** w `cmux-assets/spec-23-stage-3/`: rozmiar okna 1280x720 (linia `okno=`), „Zakończ turę” na ekranie, powody odmowy widoczne jako tekst, okna CB i okienka mieszczą się i nic nie jest ucięte. Błąd wyglądu naprawiaj osobnym cyklem test → poprawka → commit.
- [ ] **Step 4: `CLAUDE.md`.** Zmień `currently 914 tests` na `currently 978 tests`, a na końcu akapitu „Spec 23” dopisz:

  > Wojna gracza (etap 3): bramki `WarManager.declare_block_reason` / `attack_block_reason` / `peace_block_reason` są wspólne dla UI, gracza i NPC; jedna wojna na parę religii; pokój wymaga zgody (`propose_peace`), propozycje NPC do gracza czekają w `GameState.pending_peace_offers` na odpowiedź w okienku. Sojusz, wasalstwo, wspólna koalicja i wyczerpany obrońca wykluczają wypowiedzenie wojny.

- [ ] **Step 5:** `TEST` — PASS, 72 / 978. `git add CLAUDE.md`, commit `docs: wojna gracza w CLAUDE.md (spec 23)`.
