# Etap 8a: stałe cechy religii — plan wdrożenia

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Każda z 7 religii ma jedną działającą stałą cechę, taką samą dla gracza i NPC, widoczną w UI.

**Architecture:** Bezstanowy `TraitManager` zna wszystkie cechy i zwraca premie albo mnożniki. Istniejące reguły (tura, bitwa, kaznodzieje, wasalstwo) pytają go w jednym miejscu każda, więc prognozy liczą to samo co gra. Teksty są w `UIConstants.TRAIT_INFO` i `TraitTexts`.

**Tech Stack:** Godot 4.8, GDScript 2.0, GUT.

**Spec:** `docs/superpowers/specs/23-playable-core-design.md`, sekcja „Etap 8”. Gałąź: `spec-23-stage-8`.

## Założenia (przyjęte przez użytkownika 2026-12-28)

1. **Umma rzadko działa u NPC.** W 70 biernych partiach z cechami islam ani razu nie zdobył Mekki. Cecha jest więc na razie głównie dla gracza; poprawa należy do strojenia w etapie 9.
2. **Pamięć Pustynna zatrzymuje pojedynczą misję.** Zaczynając od presji 50, jedna misja kaznodziejów nie nawróci już prowincji koptyjskiej.
3. **Ziemia i Krew osłabia całą stronę uderzającą,** razem ze wspierającymi. Właściciel, który odbija swoją ziemię, nie traci nic.
4. **Premia z Persepolis działa także, gdy Zoroastryzm tylko wspiera** kogoś w cudzej wojnie, bo wzmacnia jego armię.
5. **Opisy cech pięciu religii spoza gry znikają z kodu.** Zostają w specu 05.
6. **Ikona na karcie wyboru religii jest mniejsza** (36 zamiast 64), żeby karta z cechą mieściła się w oknie 1280x720.

7. **Cezaropapizm spowalnia tylko wzrost co turę.** Jednorazowe skoki, np. +8 po soborze, zostają pełne. Tak samo pokazuje to prognoza.

## Pomiar prototypu (70 biernych partii, 7 religii × 10 ziaren)

| | przed | po |
|---|---|---|
| mediana końca (najkrótsza, najdłuższa) | 62 (48, 200) | 58,5 (48, 153) |
| wygrane: Zoroastryzm / Koptowie / Słowianie | 23 / 15 / 16 | 20 / 22 / 15 |
| wygrane: Bizancjum / Religie Arabskie / Zachód / islam | 10 / 3 / 3 / 0 | 5 / 7 / 0 / 1 |
| nawrócenia | 446 | 375 |
| prowincje nawrócone Koptom / Słowianom | 31 / 105 | 22 / 58 |
| wojny na partię | 7,7 | 6,6 |

Tury z dwiema misjami Religii Arabskich naraz: 265 na 4561. Żadna cecha nie psuje rozgrywki; balans zostaje do etapu 9.

## Zasady

- Wcięcia: tabulatory. Identyfikatory po angielsku, teksty i komentarze po polsku.
- Diffy nakładaj ręcznie albo przez `git apply`. Linie kontekstu pochodzą z gałęzi `spec-23-stage-8`.
- Nie zmieniaj liczb balansu.

Pełny zestaw testów (6 procesów naraz, ok. 40 s):

```bash
L=/tmp/s8-gut; mkdir -p /tmp/s8-gut; find $L -name '*.log' -delete; find tests/ui -name 'test_*.gd' | sort | sed 's|^|res://|' > $L/ui.txt; (godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests/engine -gexit > $L/engine.log 2>&1 & for i in 0 1 2 3 4; do T=$(awk "NR%5==$i" $L/ui.txt | paste -sd, -); godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gexit "-gtest=$T" > $L/ui$i.log 2>&1 & done; wait); grep -hE 'SCRIPT ERROR|Parse Error|Failed\]' $L/*.log | sort | uniq -c; cat $L/*.log | awk '/^Scripts/{s+=$2} /^Tests/{t+=$2} /^Passing Tests/{p+=$3} END{print "SUMA skrypty",s,"testy",t,"przechodzi",p}'
```

## Zadania

### Task 1: Umma, Sukcesja Apostolska i Pluralizm Plemienny

Nowy `TraitManager` i trzy cechy, które zmieniają tylko prestiż i limit misji. Po utworzeniu pliku z `class_name` odśwież pamięć klas: `godot --headless --path . --import`.

**Files:**
- Modify: `scripts/engine/DiplomacyManager.gd`
- Modify: `scripts/engine/PreacherManager.gd`
- Create: `scripts/engine/TraitManager.gd`
- Modify: `scripts/engine/TurnManager.gd`
- Modify: `tests/engine/test_diplomacy_manager.gd`
- Modify: `tests/engine/test_preachers.gd`
- Create: `tests/engine/test_traits.gd`

- [ ] **Step 1: Testy**

````diff
diff --git a/tests/engine/test_diplomacy_manager.gd b/tests/engine/test_diplomacy_manager.gd
index b862a1f..3d4be60 100644
--- a/tests/engine/test_diplomacy_manager.gd
+++ b/tests/engine/test_diplomacy_manager.gd
@@ -647,7 +647,7 @@ func test_recognize_suzerainty_success() -> void:
 	var ok := dm.recognize_suzerainty(gs, "judaism", "western_christianity")
 	assert_true(ok, "akceptacja przy A<80, trust>40, brak wojny")
 	assert_eq(client.suzerain_id, "western_christianity")
-	assert_eq(patron.prestige, DiplomacyManager.SUZERAINTY_PATRON_PRESTIGE_GAIN)
+	assert_eq(patron.prestige, TraitManager.new().vassal_prestige(patron))
 	assert_almost_eq(rel.economic_cooperation, DiplomacyManager.SUZERAINTY_ECON_GAIN, 0.001)
 
 func test_recognize_suzerainty_blocked_dogmatyzm() -> void:
@@ -1118,7 +1118,7 @@ func test_integration_vassalage_lifecycle() -> void:
 	assert_true(dm.recognize_suzerainty(gs, "judaism", "western_christianity"), "krok 1: uznanie")
 	threat.military_tension = 0.0
 	assert_eq(client.suzerain_id, "western_christianity")
-	assert_eq(patron.prestige, 200 + DiplomacyManager.SUZERAINTY_PATRON_PRESTIGE_GAIN, "patron +20 prestiżu")
+	assert_eq(patron.prestige, 200 + TraitManager.new().vassal_prestige(patron), "premia patrona")
 
 	# 3. Sobór Wasalny × 4 (każdy +15 tension dominującej frakcji = 60 łącznie; nadal < 80, brak buntu na tym etapie)
 	#	 Cooldown 5 tur — między każdym wywołaniem przewijamy 6 tur procesem TurnManager.
diff --git a/tests/engine/test_preachers.gd b/tests/engine/test_preachers.gd
index f4a93b7..32720cf 100644
--- a/tests/engine/test_preachers.gd
+++ b/tests/engine/test_preachers.gd
@@ -405,8 +405,8 @@ func test_npcs_send_preachers_only_after_the_grace_turns() -> void:
 	tm._npc_dispatch_preachers(gs)
 	var sources: Array = gs.preacher_missions.map(func(m: PreacherMission) -> String: return m.source_id)
 	sources.sort()
-	assert_eq(sources, ["arabian_paganism", "coptic_christianity", EAST, "slavic_paganism", WEST, "zoroastrianism"],
-		"po jednej misji na NPC, bez gracza")
+	assert_eq(sources, ["arabian_paganism", "arabian_paganism", "coptic_christianity", EAST, "slavic_paganism", WEST,
+		"zoroastrianism"], "po jednej misji na NPC, dwie Religii Arabskich (cecha), bez gracza")
 
 func test_npc_attacked_by_the_player_sends_early_but_only_to_the_player() -> void:
 	var gs := _state(WEST)
diff --git a/tests/engine/test_traits.gd b/tests/engine/test_traits.gd
new file mode 100644
index 0000000..1c40dfe
--- /dev/null
+++ b/tests/engine/test_traits.gd
@@ -0,0 +1,76 @@
+extends GutTest
+
+const GameStateScript := preload("res://scripts/engine/GameState.gd")
+const ISLAM := "islam"
+const EAST := "eastern_christianity"
+const WEST := "western_christianity"
+const ZORO := "zoroastrianism"
+const COPTS := "coptic_christianity"
+const ARABS := "arabian_paganism"
+const SLAVS := "slavic_paganism"
+
+var traits := TraitManager.new()
+
+func _state(player_id: String = ISLAM) -> Node:
+	var gs: Node = autofree(GameStateScript.new())
+	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
+	gs.initialize(player_id, ReligionLoader.with_provinces(
+		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
+	return gs
+
+func _province(gs: Node, id: String) -> Province:
+	return gs.province_graph.get_province(id)
+
+func test_umma_pays_per_province_only_with_mecca() -> void:
+	var gs := _state()
+	var islam: Religion = gs.get_religion(ISLAM)
+	assert_eq(traits.prestige_per_turn(gs, islam), 0, "Mekka należy do Religii Arabskich")
+	_province(gs, "mekka").owner = ISLAM
+	assert_eq(traits.prestige_per_turn(gs, islam), 2 * TraitManager.UMMA_PRESTIGE_PER_PROVINCE)
+	assert_eq(traits.prestige_per_turn(gs, gs.get_religion(ARABS)), 0)
+
+func test_umma_prestige_is_added_every_turn() -> void:
+	var gains: Array[int] = []
+	for with_trait: bool in [true, false]:
+		var gs := _state()
+		_province(gs, "mekka").owner = ISLAM
+		var islam: Religion = gs.get_religion(ISLAM)
+		if not with_trait:
+			islam.trait_id = ""
+		islam.prestige = 100
+		TurnManager.new()._apply_province_prestige(gs)
+		gains.append(islam.prestige - 100)
+	assert_eq(gains, [TurnManager.HOLY_SITE_PRESTIGE_PER_TURN + 2, TurnManager.HOLY_SITE_PRESTIGE_PER_TURN])
+
+func test_west_gets_more_prestige_for_a_new_vassal() -> void:
+	for row: Array in [[WEST, 25], [EAST, 20]]:
+		var gs := _state(COPTS)	# gracz jest klientem, więc zgoda NPC dotyczy tylko patrona
+		var dm := DiplomacyManager.new()
+		var rel := dm.get_or_create_relation(gs, COPTS, row[0])
+		rel.theological_trust = 90.0
+		rel.military_tension = 0.0
+		var patron: Religion = gs.get_religion(row[0])
+		patron.prestige = 100
+		assert_true(dm.recognize_suzerainty(gs, COPTS, row[0]), row[0])
+		assert_eq(patron.prestige, 100 + row[1], row[0])
+
+func test_arabs_can_run_one_more_preacher_mission() -> void:
+	var pm := PreacherManager.new()
+	var as_player := _state(ARABS)
+	assert_eq(pm.mission_limit(as_player, ARABS), PreacherManager.MAX_PLAYER_MISSIONS + 1)
+	assert_eq(pm.mission_limit(as_player, ISLAM), PreacherManager.MAX_NPC_MISSIONS)
+	assert_eq(pm.mission_limit(_state(ISLAM), ARABS), PreacherManager.MAX_NPC_MISSIONS + 1)
+
+func test_arabian_npc_sends_a_second_mission() -> void:
+	var gs := _state(WEST)
+	var pm := PreacherManager.new()
+	gs.get_religion(ARABS).prestige = 200
+	assert_true(pm.dispatch(gs, ARABS, "lewant"))
+	assert_true(pm.dispatch(gs, ARABS, "jerozolima"))
+	assert_eq(pm.block_reason(gs, ARABS, "abisynia"), "limit")
+
+func test_schism_religion_has_no_trait() -> void:
+	var gs := _state()
+	var east: Religion = gs.get_religion(EAST)
+	var born := SchismManager.new().trigger_schism(east.dominant_faction(), east, gs)
+	assert_eq(born.trait_id, "")
````

- [ ] **Step 2: Uruchom testy**

Run: `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gexit "-gtest=res://tests/engine/test_traits.gd,res://tests/engine/test_diplomacy_manager.gd,res://tests/engine/test_preachers.gd"`
Expected: FAIL (brak funkcji albo stare liczby)

- [ ] **Step 3: Zmiana**

````diff
diff --git a/scripts/engine/DiplomacyManager.gd b/scripts/engine/DiplomacyManager.gd
index 41cc952..b12315d 100644
--- a/scripts/engine/DiplomacyManager.gd
+++ b/scripts/engine/DiplomacyManager.gd
@@ -594,7 +594,7 @@ func recognize_suzerainty(state: Node, client_id: String, patron_id: String) ->
 	var patron: Religion = state.get_religion(patron_id)
 	var rel := get_or_create_relation(state, client_id, patron_id)
 	client.suzerain_id = patron_id
-	patron.add_prestige(SUZERAINTY_PATRON_PRESTIGE_GAIN)
+	patron.add_prestige(TraitManager.new().vassal_prestige(patron))
 	rel.economic_cooperation = clampf(rel.economic_cooperation + SUZERAINTY_ECON_GAIN, 0.0, 100.0)
 	state.record_event("vassalage_accepted", client_id, patron_id)
 	return true
diff --git a/scripts/engine/PreacherManager.gd b/scripts/engine/PreacherManager.gd
index 0f00d24..c7de6dc 100644
--- a/scripts/engine/PreacherManager.gd
+++ b/scripts/engine/PreacherManager.gd
@@ -57,7 +57,8 @@ func block_reason(state: Node, source_id: String, province_id: String) -> String
 	return ""
 
 func mission_limit(state: Node, source_id: String) -> int:
-	return MAX_PLAYER_MISSIONS if source_id == state.player_religion_id else MAX_NPC_MISSIONS
+	var base := MAX_PLAYER_MISSIONS if source_id == state.player_religion_id else MAX_NPC_MISSIONS
+	return base + TraitManager.new().extra_preacher_missions(state.get_religion(source_id))
 
 func dispatch(state: Node, source_id: String, province_id: String) -> bool:
 	if block_reason(state, source_id, province_id) != "":
diff --git a/scripts/engine/TraitManager.gd b/scripts/engine/TraitManager.gd
new file mode 100644
index 0000000..dd436b4
--- /dev/null
+++ b/scripts/engine/TraitManager.gd
@@ -0,0 +1,30 @@
+class_name TraitManager
+extends RefCounted
+
+# Stałe cechy religii (spec 23, etap 8a): takie same dla gracza i NPC. Religia ze schizmy nie ma cechy.
+# Reguły w innych managerach pytają tu o premię, a nie o religię, więc prognozy uwzględniają cechy same.
+const UMMA := "umma"
+const APOSTOLIC_SUCCESSION := "apostolic_succession"
+const TRIBAL_PLURALISM := "tribal_pluralism"
+
+const UMMA_PRESTIGE_PER_PROVINCE := 1
+const APOSTOLIC_VASSAL_PRESTIGE := 5
+const PLURALISM_EXTRA_MISSIONS := 1
+
+# Prestiż na turę z cechy; 0 także wtedy, gdy warunek nie jest spełniony.
+func prestige_per_turn(state: Node, religion: Religion) -> int:
+	if religion.trait_id != UMMA or not _owns(state, religion, VictoryManager.ISLAM_MEKKA_ID):
+		return 0
+	return UMMA_PRESTIGE_PER_PROVINCE * state.province_graph.provinces_with_owner(religion.id).size()
+
+# Jednorazowy prestiż patrona za nowego wasala.
+func vassal_prestige(patron: Religion) -> int:
+	var extra := APOSTOLIC_VASSAL_PRESTIGE if patron.trait_id == APOSTOLIC_SUCCESSION else 0
+	return DiplomacyManager.SUZERAINTY_PATRON_PRESTIGE_GAIN + extra
+
+func extra_preacher_missions(religion: Religion) -> int:
+	return PLURALISM_EXTRA_MISSIONS if religion.trait_id == TRIBAL_PLURALISM else 0
+
+func _owns(state: Node, religion: Religion, province_id: String) -> bool:
+	var province: Province = state.province_graph.get_province(province_id)
+	return province != null and province.owner == religion.id
diff --git a/scripts/engine/TurnManager.gd b/scripts/engine/TurnManager.gd
index ab34b11..1e5c608 100644
--- a/scripts/engine/TurnManager.gd
+++ b/scripts/engine/TurnManager.gd
@@ -40,7 +40,7 @@ func process_turn(state: Node) -> void:
 	_clear_turn_events(state)
 	_expire_ideas(state)
 	_apply_passive_pressure(state.province_graph)
-	_apply_holy_site_prestige(state)
+	_apply_province_prestige(state)
 	_update_faction_tensions(state)
 	_npc_respond_factions(state)
 	_process_schisms(state)
@@ -96,13 +96,17 @@ func _pressure_delta(terrain: String) -> float:
 		"desert": return 1.0
 		_: return 2.0
 
-func _apply_holy_site_prestige(state: Node) -> void:
+# Święte miejsca i cecha Umma.
+func _apply_province_prestige(state: Node) -> void:
 	for province: Province in state.province_graph.all_provinces():
 		if not province.is_holy_site or province.owner == "":
 			continue
 		var owner: Religion = state.get_religion(province.owner)
 		if owner != null:
 			owner.add_prestige(HOLY_SITE_PRESTIGE_PER_TURN)
+	var traits := TraitManager.new()
+	for religion: Religion in state.all_religions():
+		religion.add_prestige(traits.prestige_per_turn(state, religion))
 
 func _update_faction_tensions(state: Node) -> void:
 	for religion: Religion in state.all_religions():
````

- [ ] **Step 4: Uruchom testy ponownie**

To samo polecenie. Expected: PASS, bez `SCRIPT ERROR`. Potem pełny zestaw (polecenie niżej): bez błędów.

- [ ] **Step 5: Commit**

`feat: cechy Umma, Sukcesja Apostolska i Pluralizm Plemienny (spec 23, etap 8a)` (z linią Co-Authored-By; dodaj też nowe pliki `.uid`)

### Task 2: Cezaropapizm, Pamięć Pustynna i presja Zoroastryzmu

`_apply_passive_pressure` dostaje cały stan zamiast grafu, a `tension_step` religię, żeby prognoza doktryny liczyła tak samo jak tura.

**Files:**
- Modify: `scripts/engine/DoctrineManager.gd`
- Modify: `scripts/engine/PreacherManager.gd`
- Modify: `scripts/engine/TraitManager.gd`
- Modify: `scripts/engine/TurnManager.gd`
- Modify: `tests/engine/test_preachers.gd`
- Modify: `tests/engine/test_schism_manager.gd`
- Modify: `tests/engine/test_traits.gd`
- Modify: `tests/engine/test_turn_manager.gd`

- [ ] **Step 1: Testy**

````diff
diff --git a/tests/engine/test_preachers.gd b/tests/engine/test_preachers.gd
index 32720cf..847e14c 100644
--- a/tests/engine/test_preachers.gd
+++ b/tests/engine/test_preachers.gd
@@ -80,14 +80,15 @@ func test_player_has_two_missions_and_an_npc_one() -> void:
 	assert_true(pm.dispatch(gs, "coptic_christianity", "libia"))
 	assert_eq(pm.block_reason(gs, "coptic_christianity", "jemen"), "limit")
 	assert_eq(gs.provoked_by_player, {"coptic_christianity": true}, "wysłanie przez NPC nie prowokuje")
-	# Dwie misje kończą się w tej samej turze i obie dostają pełne +48.
+	# Dwie misje kończą się w tej samej turze i obie dają presję przez wszystkie tury.
 	# Niska presja startowa: bez limitu 100 i bez nawrócenia.
 	_province(gs, "egipt").pressure[EAST] = 0.0
 	_province(gs, "aleksandria").pressure[EAST] = 0.0
 	for turn in PreacherManager.MISSION_TURNS:
 		_advance(gs)
-	assert_eq(_province(gs, "egipt").get_pressure(EAST), 48.0)
-	assert_eq(_province(gs, "aleksandria").get_pressure(EAST), 48.0)
+	for id: String in ["egipt", "aleksandria"]:
+		assert_eq(_province(gs, id).get_pressure(EAST),
+			PreacherManager.MISSION_TURNS * pm.pressure_per_turn(gs, _province(gs, id)), id)
 	assert_eq(gs.preacher_missions.size(), 0)
 
 # === Presja ===
diff --git a/tests/engine/test_schism_manager.gd b/tests/engine/test_schism_manager.gd
index 34c89e4..0ea1e8e 100644
--- a/tests/engine/test_schism_manager.gd
+++ b/tests/engine/test_schism_manager.gd
@@ -367,7 +367,7 @@ func test_next_tension_predicts_turn_without_mutating() -> void:
 	var faction := _make_imminent(gs)
 	_oppose(gs, faction)
 	var rel: Religion = gs.get_religion("eastern_christianity")
-	assert_almost_eq(TurnManager.next_tension(rel, faction), 94.0, 0.001)
+	assert_almost_eq(TurnManager.next_tension(rel, faction), 93.0, 0.001, "+4 zmniejszone o cechę Cezaropapizm")
 	assert_almost_eq(faction.tension, 90.0, 0.001)
 
 func test_forecast_matches_turn() -> void:
diff --git a/tests/engine/test_traits.gd b/tests/engine/test_traits.gd
index 1c40dfe..f4a5cd9 100644
--- a/tests/engine/test_traits.gd
+++ b/tests/engine/test_traits.gd
@@ -74,3 +74,67 @@ func test_schism_religion_has_no_trait() -> void:
 	var east: Religion = gs.get_religion(EAST)
 	var born := SchismManager.new().trigger_schism(east.dominant_faction(), east, gs)
 	assert_eq(born.trait_id, "")
+
+func test_eastern_factions_get_angry_slower_but_calm_down_as_usual() -> void:
+	var gs := _state()
+	for row: Array in [[EAST, 0.75], [WEST, 1.0]]:
+		var religion: Religion = gs.get_religion(row[0])
+		var faction := religion.dominant_faction()
+		var pref: Dictionary = faction.axis_preferences[0]
+		faction.tension = 40.0
+		religion.shift_axis(pref["axis"], -10.0 * pref["direction"])
+		assert_almost_eq(TurnManager.next_tension(religion, faction) - 40.0,
+			10.0 * TurnManager.TENSION_PER_OPPOSED_POINT * row[1], 0.001, row[0])
+		religion.axes = religion.baseline_axes.duplicate()
+		assert_eq(TurnManager.next_tension(religion, faction), 40.0 - TurnManager.TENSION_DECAY, row[0])
+
+func test_doctrine_forecast_matches_the_slower_growth() -> void:
+	var gs := _state(EAST)
+	var east: Religion = gs.get_religion(EAST)
+	var pref: Dictionary = east.dominant_faction().axis_preferences[0]
+	var delta: float = -10.0 * pref["direction"]
+	var preview := DoctrineManager.new().preview_shift(east, pref["axis"], delta)
+	east.shift_axis(pref["axis"], delta)
+	for row: Dictionary in preview:
+		var faction: Faction = row["faction"]
+		assert_almost_eq(row["per_turn"], TurnManager.next_tension(east, faction) - faction.tension, 0.001, faction.id)
+
+func test_small_zoroastrianism_presses_its_neighbours_twice_as_hard() -> void:
+	# Mezopotamia graniczy z Persją i Persepolis: 2 punkty z każdej strony.
+	for row: Array in [[[], 8.0], [["kijow", "gardariki", "nowogrod"], 4.0]]:
+		var gs := _state()
+		for id: String in row[0]:
+			_province(gs, id).owner = ZORO
+		var target := _province(gs, "mezopotamia")
+		target.pressure.clear()
+		TurnManager.new()._apply_passive_pressure(gs)
+		assert_eq(target.get_pressure(ZORO), row[1], "dodatkowe prowincje: %d" % row[0].size())
+
+func test_coptic_provinces_resist_foreign_pressure() -> void:
+	var gs := _state()
+	var egypt := _province(gs, "abisynia")
+	egypt.terrain = "plains"
+	egypt.pressure.clear()
+	TurnManager.new()._apply_passive_pressure(gs)
+	assert_eq(egypt.get_pressure(ARABS), 1.5)
+	var pm := PreacherManager.new()
+	assert_eq(pm.pressure_per_turn(gs, egypt), PreacherManager.PRESSURE_PER_TURN * 0.75)
+	assert_eq(pm.pressure_per_turn(gs, _province(gs, "jemen")), PreacherManager.PRESSURE_PER_TURN)
+	gs.get_religion(ARABS).prestige = 100
+	assert_true(pm.dispatch(gs, ARABS, "abisynia"))
+	egypt.pressure[ARABS] = 50.0
+	pm.process(gs, AIManager.new())
+	assert_eq(egypt.get_pressure(ARABS), 56.0)
+
+func test_one_mission_does_not_convert_a_coptic_province() -> void:
+	for row: Array in [["", true], [TraitManager.DESERT_MEMORY, false]]:
+		var gs := _state(COPTS)	# gracz się nie broni
+		gs.get_religion(COPTS).trait_id = row[0]
+		gs.get_religion(ARABS).prestige = 100
+		var target := _province(gs, "abisynia")
+		target.pressure[ARABS] = Province.PASSIVE_PRESSURE_CAP
+		var pm := PreacherManager.new()
+		assert_true(pm.dispatch(gs, ARABS, "abisynia"))
+		for i in 12:
+			pm.process(gs, AIManager.new())
+		assert_eq(target.owner == ARABS, row[1], "cecha: %s" % row[0])
diff --git a/tests/engine/test_turn_manager.gd b/tests/engine/test_turn_manager.gd
index 2350133..8eeff78 100644
--- a/tests/engine/test_turn_manager.gd
+++ b/tests/engine/test_turn_manager.gd
@@ -832,10 +832,10 @@ func test_passive_pressure_stops_at_50() -> void:
 	var gs := _make_state()
 	var tracja: Province = gs.province_graph.get_province("tracja")	# obcy sąsiedzi: panonia i kijow, po +2
 	tracja.pressure["slavic_paganism"] = 49.0
-	TurnManager.new()._apply_passive_pressure(gs.province_graph)
+	TurnManager.new()._apply_passive_pressure(gs)
 	assert_eq(tracja.get_pressure("slavic_paganism"), 50.0)
 	tracja.pressure["slavic_paganism"] = 70.0
-	TurnManager.new()._apply_passive_pressure(gs.province_graph)
+	TurnManager.new()._apply_passive_pressure(gs)
 	assert_eq(tracja.get_pressure("slavic_paganism"), 70.0, "bierna presja ani nie dokłada, ani nie obcina")
 
 func test_annexation_and_schism_cap_the_old_owner_pressure() -> void:
````

- [ ] **Step 2: Uruchom testy**

Run: `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gexit "-gtest=res://tests/engine/test_traits.gd,res://tests/engine/test_schism_manager.gd,res://tests/engine/test_preachers.gd,res://tests/engine/test_turn_manager.gd"`
Expected: FAIL (brak funkcji albo stare liczby)

- [ ] **Step 3: Zmiana**

````diff
diff --git a/scripts/engine/DoctrineManager.gd b/scripts/engine/DoctrineManager.gd
index 6030d53..158f044 100644
--- a/scripts/engine/DoctrineManager.gd
+++ b/scripts/engine/DoctrineManager.gd
@@ -111,7 +111,7 @@ func preview_shift(religion: Religion, axis: String, delta: float, jolt: float =
 		result.append({
 			"faction": faction,
 			"tension_after": after,
-			"per_turn": TurnManager.tension_step(after, opposed) - after,
+			"per_turn": TurnManager.tension_step(religion, after, opposed) - after,
 			"angered": opposed > religion.opposed_shift(faction) + 0.001,
 		})
 	return result
diff --git a/scripts/engine/PreacherManager.gd b/scripts/engine/PreacherManager.gd
index c7de6dc..3518db0 100644
--- a/scripts/engine/PreacherManager.gd
+++ b/scripts/engine/PreacherManager.gd
@@ -60,6 +60,10 @@ func mission_limit(state: Node, source_id: String) -> int:
 	var base := MAX_PLAYER_MISSIONS if source_id == state.player_religion_id else MAX_NPC_MISSIONS
 	return base + TraitManager.new().extra_preacher_missions(state.get_religion(source_id))
 
+# Presja, którą kaznodzieje dodają co turę w tej prowincji.
+func pressure_per_turn(state: Node, province: Province) -> float:
+	return PRESSURE_PER_TURN * TraitManager.new().incoming_pressure_factor(state.get_religion(province.owner))
+
 func dispatch(state: Node, source_id: String, province_id: String) -> bool:
 	if block_reason(state, source_id, province_id) != "":
 		return false
@@ -94,7 +98,7 @@ func _advance_missions(state: Node) -> Dictionary:
 		if province.owner == mission.source_id or not _is_in_play(state, mission.source_id):
 			state.preacher_missions.erase(mission)
 			continue
-		province.add_pressure(mission.source_id, PRESSURE_PER_TURN)
+		province.add_pressure(mission.source_id, pressure_per_turn(state, province))
 		active[_key(province.id, mission.source_id)] = true
 		mission.turns_remaining -= 1
 		if mission.turns_remaining <= 0:
diff --git a/scripts/engine/TraitManager.gd b/scripts/engine/TraitManager.gd
index dd436b4..918fa72 100644
--- a/scripts/engine/TraitManager.gd
+++ b/scripts/engine/TraitManager.gd
@@ -4,11 +4,18 @@ extends RefCounted
 # Stałe cechy religii (spec 23, etap 8a): takie same dla gracza i NPC. Religia ze schizmy nie ma cechy.
 # Reguły w innych managerach pytają tu o premię, a nie o religię, więc prognozy uwzględniają cechy same.
 const UMMA := "umma"
+const CAESAROPAPISM := "caesaropapism"
 const APOSTOLIC_SUCCESSION := "apostolic_succession"
+const SASSANIAN_RESURRECTION := "sassanian_resurrection"
+const DESERT_MEMORY := "desert_memory"
 const TRIBAL_PLURALISM := "tribal_pluralism"
 
 const UMMA_PRESTIGE_PER_PROVINCE := 1
+const CAESAROPAPISM_TENSION_CUT := 0.25	# o tyle wolniej rośnie napięcie frakcji
 const APOSTOLIC_VASSAL_PRESTIGE := 5
+const SASSANIAN_PROVINCE_LIMIT := 5	# premia do presji działa poniżej tylu prowincji
+const SASSANIAN_PRESSURE_FACTOR := 2.0
+const DESERT_PRESSURE_CUT := 0.25	# o tyle wolniej rośnie obca presja
 const PLURALISM_EXTRA_MISSIONS := 1
 
 # Prestiż na turę z cechy; 0 także wtedy, gdy warunek nie jest spełniony.
@@ -25,6 +32,19 @@ func vassal_prestige(patron: Religion) -> int:
 func extra_preacher_missions(religion: Religion) -> int:
 	return PLURALISM_EXTRA_MISSIONS if religion.trait_id == TRIBAL_PLURALISM else 0
 
+# Mnożnik wzrostu napięcia frakcji; spadku nie zmienia.
+func tension_growth_factor(religion: Religion) -> float:
+	return 1.0 - CAESAROPAPISM_TENSION_CUT if religion.trait_id == CAESAROPAPISM else 1.0
+
+# Mnożnik biernej presji, którą religia wywiera na sąsiednie prowincje.
+func outgoing_pressure_factor(state: Node, religion: Religion) -> float:
+	var few: bool = state.province_graph.provinces_with_owner(religion.id).size() < SASSANIAN_PROVINCE_LIMIT
+	return SASSANIAN_PRESSURE_FACTOR if religion.trait_id == SASSANIAN_RESURRECTION and few else 1.0
+
+# Mnożnik wzrostu obcej presji (sąsiedztwo i kaznodzieje) w prowincjach tej religii.
+func incoming_pressure_factor(religion: Religion) -> float:
+	return 1.0 - DESERT_PRESSURE_CUT if religion.trait_id == DESERT_MEMORY else 1.0
+
 func _owns(state: Node, religion: Religion, province_id: String) -> bool:
 	var province: Province = state.province_graph.get_province(province_id)
 	return province != null and province.owner == religion.id
diff --git a/scripts/engine/TurnManager.gd b/scripts/engine/TurnManager.gd
index 1e5c608..27acedd 100644
--- a/scripts/engine/TurnManager.gd
+++ b/scripts/engine/TurnManager.gd
@@ -39,7 +39,7 @@ func process_turn(state: Node) -> void:
 	SupportManager.new().refuse_unanswered(state)
 	_clear_turn_events(state)
 	_expire_ideas(state)
-	_apply_passive_pressure(state.province_graph)
+	_apply_passive_pressure(state)
 	_apply_province_prestige(state)
 	_update_faction_tensions(state)
 	_npc_respond_factions(state)
@@ -78,15 +78,23 @@ func _clear_turn_events(state: Node) -> void:
 	state.turn_events.assign(state.turn_events.filter(func(event: Dictionary) -> bool:
 		return event["kind"] in PLAYER_TURN_KINDS and event["turn"] == state.current_turn))
 
-func _apply_passive_pressure(graph: ProvinceGraph) -> void:
+func _apply_passive_pressure(state: Node) -> void:
+	var graph: ProvinceGraph = state.province_graph
+	var traits := TraitManager.new()
+	var pushes := {}	# religia → mnożnik presji, którą wywiera
+	for religion: Religion in state.all_religions():
+		pushes[religion.id] = traits.outgoing_pressure_factor(state, religion)
 	for province: Province in graph.all_provinces():
+		var owner: Religion = state.get_religion(province.owner)
+		var resistance := 1.0 if owner == null else traits.incoming_pressure_factor(owner)
 		for neighbor_id: String in graph.get_neighbors(province.id):
 			var neighbor := graph.get_province(neighbor_id)
 			if neighbor == null or neighbor.owner == province.owner:
 				continue
 			var room := Province.PASSIVE_PRESSURE_CAP - province.get_pressure(neighbor.owner)
 			if room > 0.0:
-				province.add_pressure(neighbor.owner, minf(room, _pressure_delta(province.terrain)))
+				var delta: float = _pressure_delta(province.terrain) * pushes.get(neighbor.owner, 1.0) * resistance
+				province.add_pressure(neighbor.owner, minf(room, delta))
 
 # Uproszczenie PoC: delta na podstawie terenu prowincji odbierającej presję.
 # Plan mechaniki.md rozszerzy o populację sąsiada jako mnożnik.
@@ -115,11 +123,12 @@ func _update_faction_tensions(state: Node) -> void:
 
 # Napięcie po kroku tury, bez zmiany stanu (używa go też prognoza schizmy).
 static func next_tension(religion: Religion, faction: Faction) -> float:
-	return tension_step(faction.tension, religion.opposed_shift(faction))
+	return tension_step(religion, faction.tension, religion.opposed_shift(faction))
 
-static func tension_step(tension: float, shift: float) -> float:
+static func tension_step(religion: Religion, tension: float, shift: float) -> float:
 	if shift > 0.0:
-		return clampf(tension + minf(TENSION_MAX_GROWTH, shift * TENSION_PER_OPPOSED_POINT), 0.0, 100.0)
+		var growth := minf(TENSION_MAX_GROWTH, shift * TENSION_PER_OPPOSED_POINT)
+		return clampf(tension + growth * TraitManager.new().tension_growth_factor(religion), 0.0, 100.0)
 	return move_toward(tension, TENSION_REST, TENSION_DECAY)
 
 # NPC łagodzi koncesją najbardziej napiętą frakcję powyżej progu (przed schizmami).
````

- [ ] **Step 4: Uruchom testy ponownie**

To samo polecenie. Expected: PASS, bez `SCRIPT ERROR`. Potem pełny zestaw (polecenie niżej): bez błędów.

- [ ] **Step 5: Commit**

`feat: cechy Cezaropapizm, Pamięć Pustynna i presja Zoroastryzmu (spec 23, etap 8a)` (z linią Co-Authored-By; dodaj też nowe pliki `.uid`)

### Task 3: siła armii: Persepolis oraz Ziemia i Krew

Obie premie działają w `win_chance`, więc szansa na przycisku, próg 35% u NPC i sama bitwa liczą to samo.

**Files:**
- Modify: `scripts/engine/TraitManager.gd`
- Modify: `scripts/engine/WarManager.gd`
- Modify: `tests/engine/test_traits.gd`
- Modify: `tests/engine/test_war_support.gd`

- [ ] **Step 1: Testy**

````diff
diff --git a/tests/engine/test_traits.gd b/tests/engine/test_traits.gd
index f4a5cd9..2719a2c 100644
--- a/tests/engine/test_traits.gd
+++ b/tests/engine/test_traits.gd
@@ -138,3 +138,68 @@ func test_one_mission_does_not_convert_a_coptic_province() -> void:
 		for i in 12:
 			pm.process(gs, AIManager.new())
 		assert_eq(target.owner == ARABS, row[1], "cecha: %s" % row[0])
+
+func _war(attacker_id: String, defender_id: String) -> War:
+	var war := War.new()
+	war.attacker_id = attacker_id
+	war.defender_id = defender_id
+	war.casus_belli = WarManager.BORDER_DISPUTE_CB
+	war.state = "BATTLING"
+	return war
+
+# Szansa z cechą i bez niej przy tej samej wojnie.
+func _chances(gs: Node, war: War, striker_id: String, province_id: String, trait_owner: String) -> Array[float]:
+	var wm := WarManager.new()
+	var with_trait := wm.win_chance(war, striker_id, province_id, gs)
+	gs.get_religion(trait_owner).trait_id = ""
+	return [with_trait, wm.win_chance(war, striker_id, province_id, gs)]
+
+# Szansa po przemnożeniu siły uderzającego przez factor.
+func _scaled(chance: float, factor: float) -> float:
+	return chance * factor / (chance * factor + 1.0 - chance)
+
+func test_persepolis_strengthens_zoroastrian_army_in_attack_and_defence() -> void:
+	var gs := _state()
+	var chances := _chances(gs, _war(ZORO, ISLAM), ZORO, "mezopotamia", ZORO)
+	assert_almost_eq(chances[0], _scaled(chances[1], 1.1), 0.0001, "atak")
+	gs = _state()
+	chances = _chances(gs, _war(ISLAM, ZORO), ISLAM, "persja", ZORO)
+	assert_almost_eq(chances[0], _scaled(chances[1], 1.0 / 1.1), 0.0001, "obrona")
+	gs = _state()
+	_province(gs, "persepolis").owner = ISLAM
+	chances = _chances(gs, _war(ZORO, ISLAM), ZORO, "mezopotamia", ZORO)
+	assert_eq(chances[0], chances[1], "bez Persepolis")
+
+func test_strikes_on_slavic_land_are_weaker() -> void:
+	var gs := _state()
+	var chances := _chances(gs, _war(EAST, SLAVS), EAST, "panonia", SLAVS)
+	assert_almost_eq(chances[0], _scaled(chances[1], 0.9), 0.0001)
+
+func test_slavs_get_nothing_when_they_strike() -> void:
+	var gs := _state()
+	var chances := _chances(gs, _war(SLAVS, EAST), SLAVS, "tracja", SLAVS)
+	assert_eq(chances[0], chances[1], "atak na cudzą ziemię")
+	gs = _state()
+	var war := _war(EAST, SLAVS)
+	war.contested_provinces.append("panonia")
+	chances = _chances(gs, war, SLAVS, "panonia", SLAVS)
+	assert_eq(chances[0], chances[1], "odbicie własnej prowincji")
+
+func test_slavic_land_weakens_the_helpers_of_the_striker_too() -> void:
+	var gs := _state()
+	var war := _war(EAST, SLAVS)
+	war.coalition_supporters[COPTS] = EAST
+	var alone := WarManager.new().win_chance(_war(EAST, SLAVS), EAST, "panonia", gs)
+	var chances := _chances(gs, war, EAST, "panonia", SLAVS)
+	assert_gt(chances[0], alone, "Koptowie pomagają")
+	assert_almost_eq(chances[0], _scaled(chances[1], 0.9), 0.0001)
+
+func test_persepolis_strengthens_zoroastrian_help_in_a_foreign_war() -> void:
+	var gs := _state()
+	var war := _war(ISLAM, EAST)
+	war.ally_supporters.append(ZORO)
+	var sm := SupportManager.new()
+	var target := _province(gs, "lewant")
+	var with_trait := sm.support_strength(war, EAST, target, 1000000.0, gs)	# wysoko nad limitem MAX_SUPPORT
+	gs.get_religion(ZORO).trait_id = ""
+	assert_almost_eq(with_trait, 1.1 * sm.support_strength(war, EAST, target, 1000000.0, gs), 0.001)
diff --git a/tests/engine/test_war_support.gd b/tests/engine/test_war_support.gd
index 2eb5342..63595e7 100644
--- a/tests/engine/test_war_support.gd
+++ b/tests/engine/test_war_support.gd
@@ -51,7 +51,8 @@ func test_a_supporter_without_contact_with_either_side_adds_less() -> void:
 		assert_eq(dm.has_contact(gs, row[0], row[2]), row[4], str(row))
 		var target: String = gs.province_graph.provinces_with_owner(row[2])[0].id
 		var own := _strength(gs, war, row[2], target)
-		var enemy := _strength(gs, war, row[1], target)
+		var enemy := _strength(gs, war, row[1], target) \
+				* TraitManager.new().strike_factor(gs, row[1], gs.province_graph.get_province(target))
 		sm.add(gs, war, row[0], row[2], true)
 		var share := SupportManager.SHARE if row[3] or row[4] else SupportManager.SHARE_WITHOUT_CONTACT
 		var helped: float = own + share * _strength(gs, war, row[0])
````

- [ ] **Step 2: Uruchom testy**

Run: `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gexit "-gtest=res://tests/engine/test_traits.gd,res://tests/engine/test_war_support.gd"`
Expected: FAIL (brak funkcji albo stare liczby)

- [ ] **Step 3: Zmiana**

````diff
diff --git a/scripts/engine/TraitManager.gd b/scripts/engine/TraitManager.gd
index 918fa72..613fdf3 100644
--- a/scripts/engine/TraitManager.gd
+++ b/scripts/engine/TraitManager.gd
@@ -9,14 +9,17 @@ const APOSTOLIC_SUCCESSION := "apostolic_succession"
 const SASSANIAN_RESURRECTION := "sassanian_resurrection"
 const DESERT_MEMORY := "desert_memory"
 const TRIBAL_PLURALISM := "tribal_pluralism"
+const BLOOD_AND_SOIL := "blood_and_soil"
 
 const UMMA_PRESTIGE_PER_PROVINCE := 1
 const CAESAROPAPISM_TENSION_CUT := 0.25	# o tyle wolniej rośnie napięcie frakcji
 const APOSTOLIC_VASSAL_PRESTIGE := 5
 const SASSANIAN_PROVINCE_LIMIT := 5	# premia do presji działa poniżej tylu prowincji
 const SASSANIAN_PRESSURE_FACTOR := 2.0
+const PERSEPOLIS_ARMY_BONUS := 0.10
 const DESERT_PRESSURE_CUT := 0.25	# o tyle wolniej rośnie obca presja
 const PLURALISM_EXTRA_MISSIONS := 1
+const BLOOD_STRIKE_CUT := 0.10	# o tyle słabszy jest obcy, który uderza w prowincję tej religii
 
 # Prestiż na turę z cechy; 0 także wtedy, gdy warunek nie jest spełniony.
 func prestige_per_turn(state: Node, religion: Religion) -> int:
@@ -45,6 +48,18 @@ func outgoing_pressure_factor(state: Node, religion: Religion) -> float:
 func incoming_pressure_factor(religion: Religion) -> float:
 	return 1.0 - DESERT_PRESSURE_CUT if religion.trait_id == DESERT_MEMORY else 1.0
 
+# Mnożnik siły armii w każdej walce: w ataku, w obronie i przy wsparciu.
+func army_factor(state: Node, religion: Religion) -> float:
+	var active := religion.trait_id == SASSANIAN_RESURRECTION \
+			and _owns(state, religion, VictoryManager.ZOROASTRIANISM_PERSEPOLIS_ID)
+	return 1.0 + PERSEPOLIS_ARMY_BONUS if active else 1.0
+
+# Mnożnik siły uderzenia w tę prowincję. Właściciel, który odbija swoją ziemię, nie traci nic.
+func strike_factor(state: Node, striker_id: String, target: Province) -> float:
+	var owner: Religion = state.get_religion(target.owner)
+	var active := owner != null and owner.trait_id == BLOOD_AND_SOIL and owner.id != striker_id
+	return 1.0 - BLOOD_STRIKE_CUT if active else 1.0
+
 func _owns(state: Node, religion: Religion, province_id: String) -> bool:
 	var province: Province = state.province_graph.get_province(province_id)
 	return province != null and province.owner == religion.id
diff --git a/scripts/engine/WarManager.gd b/scripts/engine/WarManager.gd
index 95e92b3..323a142 100644
--- a/scripts/engine/WarManager.gd
+++ b/scripts/engine/WarManager.gd
@@ -248,6 +248,7 @@ func compute_army_strength(religion: Religion, target_province: Province, war: W
 			weariness_penalty = rule["penalty"]
 			break  # WEARINESS_PENALTIES posortowane od max do min
 	var strength := base * (1.0 + axis_modifier) * (1.0 + cb_modifier) * (1.0 - weariness_penalty)
+	strength *= TraitManager.new().army_factor(state, religion)
 	# Teren pomaga stronie, która trzyma prowincję: właścicielowi albo okupantowi (spec 23)
 	if target_province != null and religion.id == _holder_id(war, target_province, state):
 		var terrain_bonus: float = TERRAIN_DEFENDER_MODIFIERS.get(target_province.terrain, 0.0)
@@ -546,7 +547,8 @@ func recapture_war(religion_id: String, province_id: String, state: Node) -> War
 
 func win_chance(war: War, striker_id: String, province_id: String, state: Node) -> float:
 	var target: Province = state.province_graph.get_province(province_id)
-	var strike := _side_strength(war, striker_id, target, state)
+	var strike := _side_strength(war, striker_id, target, state) \
+			* TraitManager.new().strike_factor(state, striker_id, target)
 	var defense := _side_strength(war, war.other_side(striker_id), target, state)
 	var total := strike + defense
 	return 0.5 if total <= 0.0 else strike / total
````

- [ ] **Step 4: Uruchom testy ponownie**

To samo polecenie. Expected: PASS, bez `SCRIPT ERROR`. Potem pełny zestaw (polecenie niżej): bez błędów.

- [ ] **Step 5: Commit**

`feat: cechy wpływają na siłę armii (spec 23, etap 8a)` (z linią Co-Authored-By; dodaj też nowe pliki `.uid`)

### Task 4: cechy w UI

Karta w zakładce Wiara, karta wyboru religii, zakładka Świat i trzy teksty, które cytowały stałe zmieniane teraz przez cechy. Opisy pięciu religii spoza gry znikają z `TRAIT_INFO` (zostają w specu 05).

**Files:**
- Modify: `scenes/ui/ReligionCard.tscn`
- Modify: `scenes/ui/faith/TraitCard.tscn`
- Modify: `scenes/ui/world/ActionPanel.tscn`
- Modify: `scripts/ui/ReligionCard.gd`
- Create: `scripts/ui/TraitTexts.gd`
- Modify: `scripts/ui/UIConstants.gd`
- Modify: `scripts/ui/dialogs/WarDecisionDialog.gd`
- Modify: `scripts/ui/faith/TraitCard.gd`
- Modify: `scripts/ui/map/ProvinceActions.gd`
- Modify: `scripts/ui/world/ActionPanel.gd`
- Modify: `tests/ui/test_action_panel.gd`
- Modify: `tests/ui/test_doctrine_info_parity.gd`
- Modify: `tests/ui/test_province_actions.gd`
- Modify: `tests/ui/test_start_menu.gd`
- Modify: `tests/ui/test_trait_card.gd`
- Modify: `tests/ui/test_war_decision_dialog.gd`

- [ ] **Step 1: Testy**

````diff
diff --git a/tests/ui/test_action_panel.gd b/tests/ui/test_action_panel.gd
index 4f02a89..a4c4830 100644
--- a/tests/ui/test_action_panel.gd
+++ b/tests/ui/test_action_panel.gd
@@ -674,3 +674,13 @@ func test_the_break_in_patronage_is_announced_before_and_after_the_click():
 	p.get_node("%RenounceButton").emit_signal("pressed")
 	assert_string_contains(dialog.dialog_text, "Do patronatu możecie wrócić od tury 50.")
 	dialog.hide()
+
+func test_panel_shows_the_trait_of_the_selected_religion() -> void:
+	var state := _make_state()
+	add_child_autofree(state)
+	var panel := await _instance(state, "eastern_christianity")
+	var label: Label = panel.get_node("%TraitLabel")
+	assert_eq(label.text, "Cecha: Cezaropapizm. Napięcie frakcji tej religii rośnie co turę o 25% wolniej.")
+	state.get_religion("eastern_christianity").trait_id = ""
+	panel.refresh()
+	assert_false(label.visible, "religia ze schizmy nie ma cechy")
diff --git a/tests/ui/test_doctrine_info_parity.gd b/tests/ui/test_doctrine_info_parity.gd
index 49d3e9f..6b9f13c 100644
--- a/tests/ui/test_doctrine_info_parity.gd
+++ b/tests/ui/test_doctrine_info_parity.gd
@@ -1,7 +1,9 @@
 extends GutTest
 
-func test_trait_info_has_entries_for_all_historical_religions():
-	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
+func test_trait_info_has_entries_for_all_religions_in_the_game():
+	var religions := ReligionLoader.with_provinces(ReligionLoader.load_from_file("res://data/religions_historical.json"),
+		ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json"))
+	assert_eq(religions.size(), UIConstants.TRAIT_INFO.size())
 	for r: Religion in religions:
 		assert_true(UIConstants.TRAIT_INFO.has(r.trait_id),
 			"TRAIT_INFO missing entry for trait_id: " + r.trait_id)
diff --git a/tests/ui/test_province_actions.gd b/tests/ui/test_province_actions.gd
index 34b72cd..b6352e8 100644
--- a/tests/ui/test_province_actions.gd
+++ b/tests/ui/test_province_actions.gd
@@ -121,7 +121,7 @@ func test_preach_button_explains_every_refusal():
 		mission.province_id = id
 		state.preacher_missions.append(mission)
 	pa_lewant.refresh()
-	assert_eq(info.text, ProvinceActions.PREACH_BLOCK_TEXTS["limit"])
+	assert_eq(info.text, "Masz już %d misje w drodze." % PreacherManager.MAX_PLAYER_MISSIONS)
 	for province: Province in state.province_graph.provinces_with_owner("eastern_christianity"):
 		if province.id != "lewant":
 			province.owner = "islam"
@@ -172,3 +172,17 @@ func test_preach_warns_about_lost_protection_only_while_it_matters():
 		pa.refresh()
 		assert_false(pa.get_node("%PreachButton").disabled)
 		assert_eq(info.text.contains(ProvinceActions.AGGRESSION_WARNING), row[2], str(row))
+
+# Cecha religii zmienia limit misji i presję, więc teksty nie mogą cytować samych stałych (spec 23, etap 8a).
+func test_preaching_texts_follow_the_traits() -> void:
+	var state := _make_state()
+	add_child_autofree(state)
+	state.player_religion_id = "arabian_paganism"
+	state.get_player_religion().prestige = 500
+	var actions := await _instance(state, "abisynia")
+	assert_string_contains(actions.get_node("%PreachInfoLabel").text, "Presja +6 na turę")
+	state.province_graph.get_province("persja").owner = "islam"	# Mezopotamia nie jest już ostatnią prowincją islamu
+	for id: String in ["lewant", "jerozolima", "mezopotamia"]:
+		assert_true(PreacherManager.new().dispatch(state, "arabian_paganism", id), id)
+	actions.refresh()
+	assert_eq(actions.get_node("%PreachInfoLabel").text, "Masz już 3 misje w drodze.")
diff --git a/tests/ui/test_start_menu.gd b/tests/ui/test_start_menu.gd
index a956293..910b330 100644
--- a/tests/ui/test_start_menu.gd
+++ b/tests/ui/test_start_menu.gd
@@ -140,6 +140,11 @@ func test_another_religion_replaces_the_card() -> void:
 	assert_eq(_text(m, "VictoryNameLabel"), "Pełen Kalifat")
 	assert_eq(_text(m, "VictoryRuleLabel"), "Mekka, Jerozolima i liczba prowincji co najmniej 5.")
 
+func test_the_card_describes_the_trait() -> void:
+	var m := await _instance_menu()
+	_map(m)._select("coptic_christianity")
+	assert_eq(_text(m, "TraitLabel"), "Cecha: Pamięć Pustynna. Obca presja w prowincjach tej religii rośnie o 25% wolniej.")
+
 func test_every_card_fits_in_the_smallest_window() -> void:
 	var m := await _instance_menu()
 	for id: String in _map(m).area_ids():
diff --git a/tests/ui/test_trait_card.gd b/tests/ui/test_trait_card.gd
index 2fdaadd..ab9b30a 100644
--- a/tests/ui/test_trait_card.gd
+++ b/tests/ui/test_trait_card.gd
@@ -23,35 +23,63 @@ func test_card_renders_without_state():
 	await get_tree().process_frame
 	assert_not_null(c)
 
-func test_card_shows_islam_umma_trait():
+func test_card_shows_the_trait_of_every_religion_in_the_game():
+	for id: String in VictoryManager.UNIQUE_VICTORIES:
+		var state := _make_state(id)
+		autofree(state)
+		var c := await _instance_card(state)
+		var info: Dictionary = UIConstants.TRAIT_INFO[state.get_player_religion().trait_id]
+		assert_eq(c.get_node("%NameLabel").text, "Cecha: " + info["name"], id)
+		assert_eq(c.get_node("%DescriptionLabel").text, info["description"], id)
+		assert_ne(c.get_node("%StatusLabel").text, "", id)
+
+func test_descriptions_show_the_numbers_of_the_rules():
+	var texts := {
+		"umma": "+1 prestiżu", "caesaropapism": "o 25% wolniej", "apostolic_succession": "o 5 prestiżu",
+		"desert_memory": "o 25% wolniej", "tribal_pluralism": "o 1 misję", "blood_and_soil": "o 10%.",
+		"sassanian_resurrection": "Poniżej 5 prowincji: 2 razy silniejsza presja z sąsiedztwa (bez kaznodziejów). Z Persepolis: armia silniejsza o 10%.",
+	}
+	for id: String in texts:
+		assert_string_contains(UIConstants.TRAIT_INFO[id]["description"], texts[id])
+
+func _status(state: Node) -> String:
+	return TraitTexts.status(state, state.get_player_religion())
+
+func test_umma_status_depends_on_mecca():
 	var state := _make_state("islam")
-	add_child_autofree(state)
-	var c := await _instance_card(state)
-	assert_eq(c.get_node("%NameLabel").text, "Umma")
-	assert_string_contains(c.get_node("%DescriptionLabel").text, "Dżihadu")
+	autofree(state)
+	assert_eq(_status(state), "Nie działa: Mekkę ma inna religia (Religie Arabskie).")
+	state.province_graph.get_province("mekka").owner = "islam"
+	assert_eq(_status(state), "Działa: +2 prestiżu na turę.")
 
-func test_card_shows_western_christianity_sukcesja_trait():
+func test_sassanian_status_has_two_parts():
+	var state := _make_state("zoroastrianism")
+	autofree(state)
+	assert_eq(_status(state), "Presja: działa (Twoje prowincje: 2).\nArmia: działa, Persepolis jest Twoje.")
+	for id: String in ["kijow", "gardariki", "nowogrod", "panonia"]:
+		state.province_graph.get_province(id).owner = "zoroastrianism"
+	state.province_graph.get_province("persepolis").owner = "islam"
+	assert_eq(_status(state), "Presja: nie działa (Twoje prowincje: 5).\nArmia: nie działa, Persepolis ma inna religia (Islam).")
+
+func test_apostolic_status_names_the_whole_bonus():
 	var state := _make_state("western_christianity")
-	add_child_autofree(state)
-	var c := await _instance_card(state)
-	assert_eq(c.get_node("%NameLabel").text, "Sukcesja Apostolska")
-	assert_string_contains(c.get_node("%DescriptionLabel").text, "Synkretyzm")
+	autofree(state)
+	assert_eq(_status(state), "Nowy wasal da Ci 25 prestiżu.")
 
-func test_card_handles_unknown_trait_id():
-	var state := _make_state("islam")
-	add_child_autofree(state)
-	state.get_player_religion().trait_id = "nieznany_trait"
-	var c := await _instance_card(state)
-	# Fallback gdy trait_id nie istnieje w TRAIT_INFO — brak crasha
-	assert_not_null(c.get_node("%NameLabel"))
+func test_pluralism_status_counts_missions():
+	var state := _make_state("arabian_paganism")
+	autofree(state)
+	assert_true(PreacherManager.new().dispatch(state, "arabian_paganism", "lewant"))
+	assert_eq(_status(state), "Misje w drodze: 1 z 3.")
 
-func test_card_refresh_after_trait_change():
+func test_card_without_a_trait():
 	var state := _make_state("islam")
-	add_child_autofree(state)
+	autofree(state)
 	var c := await _instance_card(state)
-	state.get_player_religion().trait_id = "diaspora"
+	state.get_player_religion().trait_id = ""
 	c.refresh()
-	assert_eq(c.get_node("%NameLabel").text, "Diaspora")
+	assert_eq(c.get_node("%NameLabel").text, "Cecha: brak")
+	assert_eq(c.get_node("%StatusLabel").text, "")
 
 # Spec 10 §2: PanelContainer z subtelnym tłem Color(0.1, 0.1, 0.1).
 func test_card_panel_has_subtle_dark_background():
diff --git a/tests/ui/test_war_decision_dialog.gd b/tests/ui/test_war_decision_dialog.gd
index 168a901..59477cc 100644
--- a/tests/ui/test_war_decision_dialog.gd
+++ b/tests/ui/test_war_decision_dialog.gd
@@ -598,6 +598,17 @@ func test_each_proposal_says_what_it_changes_and_waits_for_the_answer() -> void:
 			if not accept:
 				assert_eq(state.get_player_religion().prestige, before)
 
+func test_the_west_sees_its_bigger_patron_bonus() -> void:
+	var state := _proposal_state()
+	var west := "western_christianity"
+	state.player_religion_id = west
+	for province: Province in state.province_graph.provinces_with_owner("eastern_christianity"):
+		province.owner = west	# patron musi mieć dwa razy więcej prowincji niż klient
+	DiplomacyManager.new().get_or_create_relation(state, "coptic_christianity", west).theological_trust = 60.0
+	assert_true(ProposalManager.new().submit(state, "patronage", "coptic_christianity", west))
+	var shell := await _shell(state)
+	assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text, "+25 prestiżu")
+
 func test_the_proposal_comes_after_the_condemnation() -> void:
 	var state := _proposal_state()
 	_condemnation(state)
````

- [ ] **Step 2: Uruchom testy**

Run: `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gexit "-gtest=res://tests/ui/test_trait_card.gd,res://tests/ui/test_doctrine_info_parity.gd,res://tests/ui/test_province_actions.gd,res://tests/ui/test_start_menu.gd,res://tests/ui/test_action_panel.gd"`
Expected: FAIL (brak funkcji albo stare liczby)

- [ ] **Step 3: Zmiana**

````diff
diff --git a/scenes/ui/ReligionCard.tscn b/scenes/ui/ReligionCard.tscn
index 5f85521..201727c 100644
--- a/scenes/ui/ReligionCard.tscn
+++ b/scenes/ui/ReligionCard.tscn
@@ -12,7 +12,7 @@ script = ExtResource("1")
 
 [node name="IconLabel" type="Label" parent="VBox"]
 unique_name_in_owner = true
-theme_override_font_sizes/font_size = 64
+theme_override_font_sizes/font_size = 36
 horizontal_alignment = 1
 
 [node name="NameLabel" type="Label" parent="VBox"]
@@ -31,6 +31,11 @@ unique_name_in_owner = true
 theme_type_variation = &"Caption"
 autowrap_mode = 2
 
+[node name="TraitLabel" type="Label" parent="VBox"]
+unique_name_in_owner = true
+theme_type_variation = &"Caption"
+autowrap_mode = 2
+
 [node name="Separator2" type="HSeparator" parent="VBox"]
 
 [node name="VictoryTitleLabel" type="Label" parent="VBox"]
diff --git a/scenes/ui/faith/TraitCard.tscn b/scenes/ui/faith/TraitCard.tscn
index 809ad5c..c45cecf 100644
--- a/scenes/ui/faith/TraitCard.tscn
+++ b/scenes/ui/faith/TraitCard.tscn
@@ -18,3 +18,8 @@ unique_name_in_owner = true
 text = ""
 autowrap_mode = 3
 theme_type_variation = &"Caption"
+
+[node name="StatusLabel" type="Label" parent="VBox"]
+unique_name_in_owner = true
+text = ""
+autowrap_mode = 3
diff --git a/scenes/ui/world/ActionPanel.tscn b/scenes/ui/world/ActionPanel.tscn
index 6c8040c..088d1c6 100644
--- a/scenes/ui/world/ActionPanel.tscn
+++ b/scenes/ui/world/ActionPanel.tscn
@@ -15,6 +15,11 @@ text = "?"
 unique_name_in_owner = true
 text = "?"
 
+[node name="TraitLabel" type="Label" parent="."]
+unique_name_in_owner = true
+autowrap_mode = 3
+theme_type_variation = &"Caption"
+
 [node name="ClosedLabel" type="Label" parent="."]
 unique_name_in_owner = true
 visible = false
diff --git a/scripts/ui/ReligionCard.gd b/scripts/ui/ReligionCard.gd
index 1a8cce8..b2c8bb2 100644
--- a/scripts/ui/ReligionCard.gd
+++ b/scripts/ui/ReligionCard.gd
@@ -23,6 +23,7 @@ func show_religion(religion: Religion, state: Node) -> void:
 		names.append(province.display_name)
 	%ProvincesLabel.text = "Prowincje: %d" % names.size()
 	%ProvinceNamesLabel.text = ", ".join(names)
+	%TraitLabel.text = TraitTexts.line(religion)
 	var reason: String = VictoryManager.UNIQUE_VICTORIES[religion.id]
 	%VictoryNameLabel.text = GameOverDialog.reason_name(reason)
 	%VictoryRuleLabel.text = _rule_text(religion, reason, state)
diff --git a/scripts/ui/TraitTexts.gd b/scripts/ui/TraitTexts.gd
new file mode 100644
index 0000000..913fd49
--- /dev/null
+++ b/scripts/ui/TraitTexts.gd
@@ -0,0 +1,38 @@
+class_name TraitTexts
+extends RefCounted
+
+# Teksty o cesze religii (spec 23, etap 8a). Nazwy i opisy są w UIConstants.TRAIT_INFO.
+
+# Jedna linia do paneli; "" = religia bez cechy (ze schizmy).
+static func line(religion: Religion) -> String:
+	if not UIConstants.TRAIT_INFO.has(religion.trait_id):
+		return ""
+	var info: Dictionary = UIConstants.TRAIT_INFO[religion.trait_id]
+	return "Cecha: %s. %s" % [info["name"], info["description"]]
+
+# Czy cecha gracza działa w tej chwili.
+static func status(state: Node, religion: Religion) -> String:
+	var traits := TraitManager.new()
+	match religion.trait_id:
+		TraitManager.UMMA:
+			var gain := traits.prestige_per_turn(state, religion)
+			return "Działa: +%d prestiżu na turę." % gain if gain > 0 \
+					else "Nie działa: Mekkę ma inna religia (%s)." % _owner_name(state, VictoryManager.ISLAM_MEKKA_ID)
+		TraitManager.SASSANIAN_RESURRECTION:
+			var owned: int = state.province_graph.provinces_with_owner(religion.id).size()
+			var pressure := "Presja: działa" if traits.outgoing_pressure_factor(state, religion) > 1.0 else "Presja: nie działa"
+			var army := "Armia: działa, Persepolis jest Twoje." if traits.army_factor(state, religion) > 1.0 \
+					else "Armia: nie działa, Persepolis ma inna religia (%s)." % _owner_name(state, VictoryManager.ZOROASTRIANISM_PERSEPOLIS_ID)
+			return "%s (Twoje prowincje: %d).\n%s" % [pressure, owned, army]
+		TraitManager.TRIBAL_PLURALISM:
+			var sent: int = state.preacher_missions.filter(
+				func(mission: PreacherMission) -> bool: return mission.source_id == religion.id).size()
+			return "Misje w drodze: %d z %d." % [sent, PreacherManager.new().mission_limit(state, religion.id)]
+		TraitManager.APOSTOLIC_SUCCESSION:
+			return "Nowy wasal da Ci %d prestiżu." % traits.vassal_prestige(religion)
+	return "Działa zawsze." if UIConstants.TRAIT_INFO.has(religion.trait_id) else ""
+
+static func _owner_name(state: Node, province_id: String) -> String:
+	var province: Province = state.province_graph.get_province(province_id)
+	var owner: Religion = null if province == null else state.get_religion(province.owner)
+	return "nikt" if owner == null else owner.display_name
diff --git a/scripts/ui/UIConstants.gd b/scripts/ui/UIConstants.gd
index 281f045..42297a6 100644
--- a/scripts/ui/UIConstants.gd
+++ b/scripts/ui/UIConstants.gd
@@ -92,54 +92,36 @@ static func religion_accent_color(religion_id: String) -> Color:
 	return RELIGION_ACCENT_COLOR_DEFAULT
 
 # Trait info — 12 wpisów, wiernie zsumaryzowane z 05-religion-profiles-design.md
+# Cechy religii w grze (spec 23, etap 8a). Liczby pochodzą z TraitManager.
 const TRAIT_INFO: Dictionary = {
-	"umma": {
+	TraitManager.UMMA: {
 		"name": "Umma",
-		"description": "Próg CB Dżihadu obniżony o dodatkowe −5 (łącznie −15). Kontrola Mekki: każda prowincja Islamu globalnie +1 prestiż/turę.",
+		"description": "Gdy religia ma Mekkę, zyskuje co turę +%d prestiżu za każdą swoją prowincję." % TraitManager.UMMA_PRESTIGE_PER_PROVINCE,
 	},
-	"caesaropapism": {
+	TraitManager.CAESAROPAPISM: {
 		"name": "Cezaropapizm",
-		"description": "Cesarz może zwołać Sobór raz na epokę za darmo. Napięcie przegranej frakcji ×2.",
+		"description": "Napięcie frakcji tej religii rośnie co turę o %d%% wolniej." % (TraitManager.CAESAROPAPISM_TENSION_CUT * 100),
 	},
-	"apostolic_succession": {
+	TraitManager.APOSTOLIC_SUCCESSION: {
 		"name": "Sukcesja Apostolska",
-		"description": "Klienci uznający Rzym jako patrona: −10% odporności na Synkretyzm. Rzym zyskuje +5 prestiżu za każde nowe Uznanie.",
+		"description": "Każdy nowy wasal daje tej religii o %d prestiżu więcej niż innym." % TraitManager.APOSTOLIC_VASSAL_PRESTIGE,
 	},
-	"diaspora": {
-		"name": "Diaspora",
-		"description": "Prowincje utracone nadal generują +1 prestiż/turę. Synagogi w obcych prowincjach (10 złota): +0.5 presji/turę.",
-	},
-	"sassanian_resurrection": {
+	TraitManager.SASSANIAN_RESURRECTION: {
 		"name": "Zmartwychwstanie Saszańskie",
-		"description": "Przy <5 prowincjach: pasywna presja sąsiedzka ×2. Kontrola persepolis: +10% Modyfikator CB we wszystkich kampaniach.",
+		"description": "Poniżej %d prowincji: %d razy silniejsza presja z sąsiedztwa (bez kaznodziejów). Z Persepolis: armia silniejsza o %d%%." % [
+			TraitManager.SASSANIAN_PROVINCE_LIMIT, TraitManager.SASSANIAN_PRESSURE_FACTOR, TraitManager.PERSEPOLIS_ARMY_BONUS * 100],
 	},
-	"desert_memory": {
+	TraitManager.DESERT_MEMORY: {
 		"name": "Pamięć Pustynna",
-		"description": "Akcja [Ojciec Pustyni] (15 prestiżu): mnich do prowincji w odległości do 3 kroków grafu. Po 5 turach +20 presji jednorazowo.",
-	},
-	"radical_syncretism": {
-		"name": "Synkretyzm Radykalny",
-		"description": "Akcja [Zaakceptuj Ideę] bez kosztu prestiżu. Może absorbować doktryny od 2 religii naraz. +5 napięcia Wybranych.",
+		"description": "Obca presja w prowincjach tej religii rośnie o %d%% wolniej." % (TraitManager.DESERT_PRESSURE_CUT * 100),
 	},
-	"tribal_pluralism": {
+	TraitManager.TRIBAL_PLURALISM: {
 		"name": "Pluralizm Plemienny",
-		"description": "Misjonarze bez limitu liczby. 40% szansy „schizmy plemiennej\" przy każdym zdobyciu nowej prowincji.",
-	},
-	"dharma_and_varna": {
-		"name": "Dharma i Varna",
-		"description": "Immunizacja na obowiązkowe CB doktrynalne. Prowincja kontrolowana 10+ tur: +2 żywność. Konwersja przez najeźdźcę: +20% kosztu presji.",
-	},
-	"middle_way": {
-		"name": "Środkowa Droga",
-		"description": "Immunizacja na obowiązkowe CB doktrynalne. Akcja [Dharma-Yatra] (25 prestiżu): pielgrzymi przez do 5 kroków grafu.",
-	},
-	"ragnarok": {
-		"name": "Ragnarök",
-		"description": "Po utracie >50% prowincji startowych: tryb [Zmierzch Bogów] — Modyfikator CB +20%, zmęczenie wojenne narasta 50% wolniej.",
+		"description": "Kaznodzieje tej religii mogą prowadzić o %d misję więcej naraz." % TraitManager.PLURALISM_EXTRA_MISSIONS,
 	},
-	"blood_and_soil": {
+	TraitManager.BLOOD_AND_SOIL: {
 		"name": "Ziemia i Krew",
-		"description": "Prowincje góry/pustynia/żyzne: +1 żywność extra. Atak na słowiańską prowincję: dodatkowe −10% siły najeźdźcy.",
+		"description": "Kto atakuje prowincję tej religii, walczy z siłą mniejszą o %d%%." % (TraitManager.BLOOD_STRIKE_CUT * 100),
 	},
 }
 
diff --git a/scripts/ui/dialogs/WarDecisionDialog.gd b/scripts/ui/dialogs/WarDecisionDialog.gd
index 6f39e7e..2929b86 100644
--- a/scripts/ui/dialogs/WarDecisionDialog.gd
+++ b/scripts/ui/dialogs/WarDecisionDialog.gd
@@ -157,7 +157,7 @@ func show_proposal(offer: Dictionary) -> void:
 		"patronage":
 			_title.text = "Prośba o patronat: %s" % sender
 			lines = ["Ta religia czuje się zagrożona i chce zostać Twoim wasalem. Zyskasz +%d prestiżu i +%d współpracy ekonomicznej, a wojna między wami będzie wykluczona. %s" % [
-					DiplomacyManager.SUZERAINTY_PATRON_PRESTIGE_GAIN, int(DiplomacyManager.SUZERAINTY_ECON_GAIN), relation],
+					TraitManager.new().vassal_prestige(_state.get_player_religion()), int(DiplomacyManager.SUZERAINTY_ECON_GAIN), relation],
 				"Wasal może później wypowiedzieć zwierzchnictwo; napięcie między wami wzrośnie wtedy o %d." % int(DiplomacyManager.RENOUNCE_TENSION_INCREASE),
 				"Odmowa nic nie kosztuje."]
 	_body.text = "\n".join(lines)
diff --git a/scripts/ui/faith/TraitCard.gd b/scripts/ui/faith/TraitCard.gd
index 210321a..12d4ec7 100644
--- a/scripts/ui/faith/TraitCard.gd
+++ b/scripts/ui/faith/TraitCard.gd
@@ -5,6 +5,7 @@ var state: Node = null
 
 @onready var _name_label: Label = %NameLabel
 @onready var _description_label: Label = %DescriptionLabel
+@onready var _status_label: Label = %StatusLabel
 
 func bind_state(s: Node) -> void:
 	state = s
@@ -23,5 +24,6 @@ func refresh() -> void:
 	if religion == null:
 		return
 	var info: Dictionary = UIConstants.TRAIT_INFO.get(religion.trait_id, {})
-	_name_label.text = info.get("name", "(nieznany trait)")
+	_name_label.text = "Cecha: " + info.get("name", "brak")
 	_description_label.text = info.get("description", "")
+	_status_label.text = TraitTexts.status(state, religion)
diff --git a/scripts/ui/map/ProvinceActions.gd b/scripts/ui/map/ProvinceActions.gd
index f62d9e7..efc951f 100644
--- a/scripts/ui/map/ProvinceActions.gd
+++ b/scripts/ui/map/ProvinceActions.gd
@@ -33,7 +33,6 @@ const PREACH_BLOCK_TEXTS: Dictionary = {
 	"at_war": "Trwa wojna z właścicielem: kaznodzieje nie przejdą.",
 	"alliance": "Łączy Was sojusz: nie możesz nawracać ziem sojusznika.",
 	"last_province": "To ostatnia prowincja tej religii: nie da się jej nawrócić.",
-	"limit": "Masz już %d misje w drodze." % PreacherManager.MAX_PLAYER_MISSIONS,
 	"prestige": "Za mało prestiżu: kaznodzieje kosztują %d." % PreacherManager.PRESTIGE_COST,
 }
 const AGGRESSION_WARNING: String = "⚠ Ten krok znosi ochronę początkową: ta religia będzie mogła już przed turą %d wysyłać do Ciebie kaznodziejów, rzucać interdykty i wypowiedzieć Ci wojnę." % (TurnManager.NPC_GRACE_TURNS + 1)
@@ -230,14 +229,17 @@ func _refresh_preach_button(player: Religion, target: Religion) -> void:
 		return
 	match reason:
 		"":
-			_preach_info.text = "Koszt %d prestiżu. Presja +%d na turę przez %s, napięcie z właścicielem +%d. Prowincja przejdzie do Ciebie po %d turach z presją powyżej %d." % [
-				PreacherManager.PRESTIGE_COST, int(PreacherManager.PRESSURE_PER_TURN),
+			_preach_info.text = "Koszt %d prestiżu. Presja +%s na turę przez %s, napięcie z właścicielem +%d. Prowincja przejdzie do Ciebie po %d turach z presją powyżej %d." % [
+				PreacherManager.PRESTIGE_COST,
+				UIConstants.format_number(pm.pressure_per_turn(state, state.province_graph.get_province(province_id))),
 				UIConstants.turns_text(PreacherManager.MISSION_TURNS), int(PreacherManager.SEND_TENSION),
 				PreacherManager.CONVERSION_TURNS, int(PreacherManager.CONVERSION_PRESSURE)]
 			# Ostrzeżenie na początku opisu, który stoi nad przyciskiem.
 			_preach_info.text = (aggression_warning(state, target.id) + "\n" + _preach_info.text).strip_edges()
 		"game_over":
 			_preach_info.text = _closed_text(player)
+		"limit":
+			_preach_info.text = "Masz już %d misje w drodze." % pm.mission_limit(state, player.id)
 		_:
 			_preach_info.text = PREACH_BLOCK_TEXTS.get(reason, "Niedostępne.")
 
diff --git a/scripts/ui/world/ActionPanel.gd b/scripts/ui/world/ActionPanel.gd
index 377bbc7..c85d890 100644
--- a/scripts/ui/world/ActionPanel.gd
+++ b/scripts/ui/world/ActionPanel.gd
@@ -13,6 +13,7 @@ var _guard_until_msec: int = 0
 
 @onready var _name_label: Label = %TargetNameLabel
 @onready var _subtitle_label: Label = %SubtitleLabel
+@onready var _trait_label: Label = %TraitLabel
 @onready var _trust_label: Label = %TrustLabel
 @onready var _econ_label: Label = %EconLabel
 @onready var _tension_label: Label = %TensionLabel
@@ -102,6 +103,8 @@ func refresh() -> void:
 	_econ_label.text = "Ekonomia %d" % int(rel.economic_cooperation)
 	_tension_label.text = "Napięcie %d" % int(rel.military_tension)
 	_subtitle_label.text = _build_subtitle(target, player)
+	_trait_label.text = TraitTexts.line(target)
+	_trait_label.visible = _trait_label.text != ""
 
 	_refresh_grievance(player, target)
 	_refresh_coalition(player, target)
````

- [ ] **Step 4: Uruchom testy ponownie**

To samo polecenie. Expected: PASS, bez `SCRIPT ERROR`. Potem pełny zestaw (polecenie niżej): bez błędów.

- [ ] **Step 5: Commit**

`feat: cechy religii w UI (spec 23, etap 8a)` (z linią Co-Authored-By; dodaj też nowe pliki `.uid`)

### Task 5: całe partie z losowym graczem

Sam test, bez zmian w kodzie gry. Ma przejść od razu; żeby sprawdzić, że coś łapie, usuń na próbę wywołanie `SupportManager.end_allied_support` w `DiplomacyManager.break_alliance`, zobacz błąd i cofnij zmianę (`git diff` pusty poza nowym testem).

**Files:**
- Create: `tests/engine/test_random_games.gd`

- [ ] **Step 1: Testy**

````diff
diff --git a/tests/engine/test_random_games.gd b/tests/engine/test_random_games.gd
new file mode 100644
index 0000000..c8e33e6
--- /dev/null
+++ b/tests/engine/test_random_games.gd
@@ -0,0 +1,126 @@
+extends GutTest
+
+# Całe partie z losowym graczem (spec 23, etap 8a): po każdej turze sprawdzamy reguły wsparcia i koalicji.
+# Gracz korzysta z tych samych bramek co UI. Wynik partii nie jest tu ważny.
+const GameStateScript := preload("res://scripts/engine/GameState.gd")
+const TURNS := 80
+
+var wm := WarManager.new()
+var dm := DiplomacyManager.new()
+var cm := CoalitionManager.new()
+var sm := SupportManager.new()
+var pm := PreacherManager.new()
+var _rng := RandomNumberGenerator.new()
+var _broken: Array[String] = []
+var _seen := {}	# co się wydarzyło we wszystkich partiach: dowód, że test nie jest pusty
+
+func test_random_games_keep_support_and_coalition_rules() -> void:
+	for player_id: String in VictoryManager.UNIQUE_VICTORIES:
+		_play(player_id)
+	assert_eq(_broken, [] as Array[String])
+	for what: String in ["wojna gracza", "uderzenie gracza", "wsparcie", "koalicja", "odpowiedź na wezwanie", "sojusz gracza"]:
+		assert_true(_seen.has(what), "w żadnej partii nie było: " + what)
+
+func _play(player_id: String) -> void:
+	var gs: Node = GameStateScript.new()
+	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
+	gs.initialize(player_id, ReligionLoader.with_provinces(
+		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
+	RelationLoader.apply_from_file(gs, "res://data/relations_historical.json")
+	seed(7)	# WarManager.attack_province używa globalnego randf()
+	_rng.seed = 7
+	var ai_rng := RandomNumberGenerator.new()
+	ai_rng.seed = 7
+	var tm := TurnManager.new()
+	tm.set_ai_override(AIManager.new(ai_rng))
+	for i in TURNS:
+		_answer_everything(gs)
+		_act(gs)
+		_answer_everything(gs)
+		_check(gs)
+		tm.process_turn(gs)
+		_check(gs)
+		if gs.is_game_over() or gs.get_player_religion().defeated_at_turn != -1:
+			break
+	gs.free()
+
+func _chance(p: float) -> bool:
+	return _rng.randf() < p
+
+func _pick(from: Array) -> Variant:
+	return from[_rng.randi() % from.size()]
+
+func _answer_everything(gs: Node) -> void:
+	for event: DefeatEvent in gs.pending_defeat_events.duplicate():
+		if event.religion_id == gs.player_religion_id:
+			wm.resolve_defeat(event, _rng.randi() % event.options.size(), gs)
+	for offer: PeaceOffer in gs.pending_peace_offers.duplicate():
+		wm.answer_peace_offer(offer, _chance(0.4), gs)
+	for offer: Dictionary in gs.pending_support_calls.duplicate():
+		if sm.answer(gs, offer, sm.can_accept(gs, offer) and _chance(0.6)):
+			_seen["odpowiedź na wezwanie"] = true
+	for offer: Dictionary in gs.pending_coalition_invites.duplicate():
+		cm.answer_invite(gs, offer, _chance(0.6))
+	for offer: Dictionary in gs.pending_proposals.duplicate():
+		ProposalManager.new().answer(gs, offer, _chance(0.7))
+	for offer: Dictionary in gs.pending_condemnations.duplicate():
+		dm.answer_condemnation(gs, offer, _chance(0.5))
+
+func _act(gs: Node) -> void:
+	var me: String = gs.player_religion_id
+	if gs.is_game_over() or gs.get_player_religion().defeated_at_turn != -1:
+		return
+	for war: War in gs.active_wars.duplicate():
+		if not war.has_side(me):
+			continue
+		var targets := wm.attackable_provinces(war, me, gs)
+		if not targets.is_empty() and _chance(0.8):
+			wm.attack_province(war, me, _pick(targets), gs)
+			_seen["uderzenie gracza"] = true
+		if _chance(0.3):
+			wm.propose_peace(war, me, wm.annexation_terms(war, gs), gs)
+	var others: Array = gs.all_religions().filter(func(r: Religion) -> bool: return r.id != me)
+	var other: Religion = _pick(others)
+	match _rng.randi() % 9:
+		0, 1:
+			var reasons := wm.declarable_casus_belli(gs.get_player_religion(), other, gs)
+			if not reasons.is_empty() and wm.declare_war(me, other.id, _pick(reasons), gs) != null:
+				_seen["wojna gracza"] = true
+		2, 3:
+			if dm.declare_alliance(gs, me, other.id):
+				_seen["sojusz gracza"] = true
+		4: dm.break_alliance(gs, me, other.id)
+		5: cm.convene(gs, me, other.id)
+		6: cm.leave(gs, me, other.id)
+		7: dm.proclaim_interdict(gs, me, other.id)
+		8: pm.dispatch(gs, me, _pick(gs.province_graph.all_provinces()).id)
+
+func _expect(ok: bool, gs: Node, what: String) -> void:
+	if not ok:
+		_broken.append("%s, tura %d: %s" % [gs.player_religion_id, gs.current_turn, what])
+
+func _check(gs: Node) -> void:
+	for war: War in gs.active_wars:
+		var helping: Array[String] = []
+		for side_id: String in [war.attacker_id, war.defender_id]:
+			for id: String in sm.supporters(war, side_id):
+				_seen["wsparcie"] = true
+				_expect(not helping.has(id), gs, "%s wspiera obie strony" % id)
+				helping.append(id)
+				_expect(not war.has_side(id), gs, "%s wspiera we własnej wojnie" % id)
+				_expect(gs.get_religion(id).defeated_at_turn == -1, gs, "pokonana religia %s wspiera" % id)
+		for id: String in war.ally_supporters:
+			_expect(dm.find_relation(gs, id, war.defender_id).alliance_active, gs, "%s pomaga bez sojuszu" % id)
+		for id: String in war.coalition_supporters:
+			_expect(cm.supported_side(gs, war, id) == war.coalition_supporters[id], gs, "%s pomaga bez koalicji" % id)
+	var targets: Array[String] = []
+	for coalition: Coalition in gs.active_coalitions:
+		_seen["koalicja"] = true
+		_expect(not targets.has(coalition.target_id), gs, "dwie koalicje przeciw %s" % coalition.target_id)
+		targets.append(coalition.target_id)
+		_expect(coalition.members.size() >= 2, gs, "koalicja z jednym członkiem")
+		_expect(gs.get_religion(coalition.target_id).defeated_at_turn == -1, gs, "koalicja przeciw pokonanej religii")
+		for id: String in coalition.members:
+			_expect(coalition.members.count(id) == 1, gs, "%s dwa razy w koalicji" % id)
+			_expect(gs.get_religion(id).defeated_at_turn == -1, gs, "pokonana religia %s w koalicji" % id)
+			_expect(not dm.has_bond(gs, id, coalition.target_id), gs, "%s ma więź z celem koalicji" % id)
````

- [ ] **Step 2: Uruchom testy**

Run: `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gexit "-gtest=res://tests/engine/test_random_games.gd"`
Expected: PASS

- [ ] **Step 3: Commit**

`test: całe partie z losowym graczem (spec 23, etap 8a)` (z linią Co-Authored-By; dodaj też nowe pliki `.uid`)

### Task 6: CLAUDE.md

Zasady dla następnych zmian.

**Files:**
- Modify: `CLAUDE.md`

- [ ] **Step 1: Zmiana**

````diff
diff --git a/CLAUDE.md b/CLAUDE.md
index 6532b88..73c6042 100644
--- a/CLAUDE.md
+++ b/CLAUDE.md
@@ -13,7 +13,7 @@ User-facing text, comments, commit messages, and specs are in **Polish**. Code i
 Test runner (GUT — Godot Unit Testing addon at `addons/gut/`):
 
 ```bash
-# Full suite (currently 1582 tests)
+# Full suite (currently 1606 tests)
 godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
 
 # Single test file (use res:// absolute path — relative names may not be picked up)
@@ -37,9 +37,9 @@ Godot resolves `class_name` declarations via `.godot/global_script_class_cache.c
 
 ### Stateless Manager pattern
 
-The engine layer is split into **data classes** (resources/data containers — `Religion`, `Province`, `Faction`, `War`, `RelationState`, `Coalition`, `MissionaryMission`, `Idea`, `DefeatEvent`, `PeaceOffer`, `PreacherMission`, `ProvinceGraph`) and **stateless Manager classes** (`TurnManager`, `WarManager`, `DiplomacyManager`, `DoctrineManager`, `SchismManager`, `VictoryManager`, `PreacherManager`, `ProposalManager`, `SupportManager`, `CoalitionManager`). Managers extend `RefCounted`, hold no state, and are instantiated per call (`var wm := WarManager.new()`). They take `state: Node` (GameState) as their first parameter and mutate it.
+The engine layer is split into **data classes** (resources/data containers — `Religion`, `Province`, `Faction`, `War`, `RelationState`, `Coalition`, `MissionaryMission`, `Idea`, `DefeatEvent`, `PeaceOffer`, `PreacherMission`, `ProvinceGraph`) and **stateless Manager classes** (`TurnManager`, `WarManager`, `DiplomacyManager`, `DoctrineManager`, `SchismManager`, `VictoryManager`, `PreacherManager`, `ProposalManager`, `SupportManager`, `CoalitionManager`, `TraitManager`). Managers extend `RefCounted`, hold no state, and are instantiated per call (`var wm := WarManager.new()`). They take `state: Node` (GameState) as their first parameter and mutate it.
 
-- **`TurnManager.process_turn(state)`** — orchestrates the end-of-turn pipeline in fixed order: clear `pending_peace_offers`, `pending_condemnations`, `pending_proposals`, `pending_coalition_invites`, refuse unanswered `pending_support_calls`, clear `turn_events` (świeże zdarzenia z `PLAYER_TURN_KINDS` zostają) → idea expiry → passive pressure → holy site prestige → faction tensions → NPC faction responses → schisms → preachers (missions, pressure decay, NPC defence, conversion) → NPC scholar dispatch → NPC preacher dispatch → scholar missions → believer exodus → war weariness decay → peace prestige → active wars → NPC defeat resolution → NPC strikes (attacker, then defender) → NPC peace offers → NPC war declarations → NPC interdicts → NPC coalitions → NPC diplomacy → missionaries → diplomacy → resources → vassal revolts → `state.advance_turn()` → VictoryManager.check. Loaders (`ReligionLoader`, `ProvinceLoader`) parse JSON fixtures from `data/` (e.g. `provinces_historical.json` — 26 provinces with neighbors; shapes live in `map_geometry.json`).
+- **`TurnManager.process_turn(state)`** — orchestrates the end-of-turn pipeline in fixed order: clear `pending_peace_offers`, `pending_condemnations`, `pending_proposals`, `pending_coalition_invites`, refuse unanswered `pending_support_calls`, clear `turn_events` (świeże zdarzenia z `PLAYER_TURN_KINDS` zostają) → idea expiry → passive pressure → province prestige (holy sites, cecha Umma) → faction tensions → NPC faction responses → schisms → preachers (missions, pressure decay, NPC defence, conversion) → NPC scholar dispatch → NPC preacher dispatch → scholar missions → believer exodus → war weariness decay → peace prestige → active wars → NPC defeat resolution → NPC strikes (attacker, then defender) → NPC peace offers → NPC war declarations → NPC interdicts → NPC coalitions → NPC diplomacy → missionaries → diplomacy → resources → vassal revolts → `state.advance_turn()` → VictoryManager.check. Loaders (`ReligionLoader`, `ProvinceLoader`) parse JSON fixtures from `data/` (e.g. `provinces_historical.json` — 26 provinces with neighbors; shapes live in `map_geometry.json`).
 - **Engine constants are tunable knobs** in each manager (`DiplomacyManager.ALLIANCE_PRESTIGE_COST`, `MISSIONARIES_EXCLUSIVITY_BLOCK`, etc.). Tests and UI **reference these constants directly** rather than hardcoding values — when thresholds shift, the dependent code stays correct.
 
 ### UI architecture
@@ -66,4 +66,4 @@ The engine layer is split into **data classes** (resources/data containers — `
 
 When implementing a new feature, the workflow is: spec → plan → per-task TDD via subagents. Don't shortcut by writing implementation before tests, and don't pollute commits with multiple tasks.
 
-Spec 23: etap jest ukończony dopiero, gdy mechaniki da się użyć z UI w prawdziwej grze. Napięcie frakcji liczone względem `baseline_axes`; w grze 7 religii z prowincjami. Edykt ±5 i sobór ±10 z zakładki Wiara, jedna akcja na turę; w każdej z 7 religii startowych każdy kierunek zmiany ma przeciwną frakcję. Wojna gracza (etap 3): bramki `WarManager.declare_block_reason` / `attack_block_reason` / `peace_block_reason` są wspólne dla UI, gracza i NPC; jedna wojna na parę religii; pokój traktatowy wymaga zgody (`propose_peace`), wyjątkiem jest klęska przy zmęczeniu 90; propozycje NPC do gracza czekają w `GameState.pending_peace_offers` na odpowiedź w okienku. Sojusz, wasalstwo, wspólna koalicja i wyczerpanie którejkolwiek strony wykluczają wypowiedzenie wojny. Etap 3b: `holy_land` i `zoroastrianism_renaissance` wymagają 20 kolejnych tur; liczniki Cytadeli Pustelniczej i Ziemi Świętych Gajów rosną dopiero z flagą `Religion.homeland_secured` (wygrana wojna albo zdobyta prowincja). Etap 3c: postęp zwycięstw w nagłówku pochodzi z `VictoryManager.victory_progress_list` (tabela `VICTORY_COUNTERS`). Wpis z warunkiem teraz niespełnionym zostaje na liście (`condition_met = false`), za wpisami ze spełnionym. Nowy licznik trzeba dopisać: do tej tabeli (ze stałą progu), do wartości domyślnych `victory_progress` w `update_counters`, do `_condition_met`, `victory_rule`, ewaluatora (`evaluate_universal_victory` / `evaluate_unique_victory`) i `GameOverDialog.REASON_LABELS`. Etap 4: `DoctrineManager.generate_idea(odbiorca, źródło)` przesuwa odbiorcę w stronę źródła i służy też za prognozę w UI; w słowniku misji uczonych `from_religion_id` to wysyłający, czyli odbiorca. Bramka `scholar_block_reason` jest wspólna dla gracza i NPC; idee uczonych i misjonarzy dostarcza `TurnManager._deliver_idea`, a gracz rozstrzyga je przez `decide_idea`. Etap 5a: `PreacherManager` trzyma reguły kaznodziejów, nawrócenia i obrony, wspólne dla gracza i NPC (`block_reason`, `react_block_reason`). Rozliczenie idzie po schizmach, żeby prognoza `will_split_next_turn` była prawdziwa. Właściciela prowincji w trakcie gry zmienia tylko `Province.change_owner`. Relacje startowe wczytuje `RelationLoader` ze `StartMenu`; `GameState.initialize` ich nie tworzy. Przez `TurnManager.NPC_GRACE_TURNS` tur NPC nie zaczynają wojen, kaznodziejów ani interdyktów; religia zaatakowana przez gracza (wojna, kaznodzieje, interdykt; `GameState.provoked_by_player`) może, ale tylko przeciw niemu. Koalicje (etap 7b) przeciw innym NPC działają od pierwszej tury; okres ochronny wstrzymuje tylko koalicję przeciw graczowi, chyba że sprowokował zwołującego. NPC broni zagrożonej prowincji z szansą `AIManager.AI_REACT_CHANCE` na turę. Nowe zdarzenie w podsumowaniu tury: `GameState.record_event` plus tekst w `TurnSummary`. Etap 5b: `DiplomacyManager` trzyma interdykt i dołączanie do potępienia (`interdict_block_reason`, `can_join_condemnation`), `break_alliance`, `renounce_suzerainty` i `release_vassal`; powód i szansę NPC ustala `AIManager.choose_interdict_target` / `should_interdict`. Propozycja dołączenia dla gracza czeka w `GameState.pending_condemnations` do najbliższego End Turn, w tym samym okienku co pokój. `interdict_grievance_until` i `condemned_until` to granice wyłączne: ostatnia tura to wartość minus 1. Rewanż trwa 10 pełnych tur po turze interdyktu. NPC nie potępia sojusznika, patrona ani wasala (`has_bond`) ani religii, z którą prowadzi wojnę. Tę samą religię ten sam autor, także gracz, potępia raz na `INTERDICT_REPEAT_TURNS` tur. Rewanż w zakładce Świat bierze powód blokady z `WarManager.declare_block_reason`, a teksty z `ProvinceActions.DECLARE_BLOCK_TEXTS`. Etap 6a: każda akcja dyplomatyczna ma w `DiplomacyManager` jedną bramkę `*_block_reason` (`alliance`, `council`, `missionaries`, `suzerainty`, `vassal_council`, `interdict`), wspólną dla gracza, NPC i UI; kody z przedrostkiem `npc_` to odmowa NPC i pojawiają się tylko, gdy o tej stronie nie decyduje gracz (`WarManager.player_decides`). Teksty powodów są w `DiplomacyTexts`; nowy kod wymaga tam tekstu. Otwarty wybór soboru w `ActionPanel` zależy od widoczności, nie od `_pending_action` (to pole ma tylko okno potwierdzenia). Koszt sojuszu, soboru i misjonarzy liczy `action_cost` (Hierarchia ×0,8, brak kontaktu ×1,5; `has_contact`). Sobór przesuwa obie strony o `council_shift`, para raz na `COUNCIL_REPEAT_TURNS` tur (`RelationState.council_turn`). Religii, która przegrała, nikt nie wypowie wojny (`target_defeated`) ani nie zaproponuje dyplomacji; wyjść z istniejącej więzi można. Prestiż za wojnę i `record_war_result` liczy wyłącznie `WarManager._end_war`; nowa droga zakończenia wojny musi przez nie przejść. Premia za pokój wynika z `RelationState.war_ended_turn` i `Religion.birth_turn` (`peace_turns`). `record_event` ma pola `amount` i `turn`; zdarzenia `war_prestige` z tury gracza przechodzą przez czyszczenie na początku `process_turn`, a od etapu 6b wszystkie rodzaje z `TurnManager.PLAYER_TURN_KINDS`. Etap 6b: `TurnManager._npc_diplomacy` działa od pierwszej tury. NPC najpierw wychodzi ze szkodliwych więzi (`AIManager.should_renounce_suzerainty`, `hostile_allies`), potem z szansą `AI_DIPLOMACY_CHANCE` wykonuje jedną akcję z `AIManager.choose_diplomatic_action` (patronat → sojusz → sobór → misjonarze). `AIManager` tylko wybiera; zakaz sprawdza bramka `*_block_reason`. Bramki zakładają relację pary, więc przegląd partnerów pyta najpierw `DiplomacyManager.find_relation`. W turze rozstania w patronacie albo zerwania sojuszu para nie jest dla siebie partnerem (`diplomatic_partners`; `RelationState.vassalage_ended_turn`, `alliance_ended_turn`), a `choose_patron` pomija też religię, z którą napięcie wynosi co najmniej `AI_DIPLOMACY_TENSION`. `VictoryManager._turns_to_defeat` liczy porażkę przez wasalstwo tylko graczowi. Oś soboru NPC wybiera `choose_council_axis`, nigdy wbrew frakcjom zwołującego. Umowy wymagające zgody idą przez `ProposalManager.submit`: między NPC od razu, do gracza przez `GameState.pending_proposals` i okienko. Do gracza trafia najwyżej jedna propozycja na `INTERVAL_TURNS` tur, licząc wszystkie NPC razem; religia, której odmówił, czeka 2 × `INTERVAL_TURNS` tur od swojej propozycji; między NPC limitu nie ma. Wygaśnięcie to nie odmowa. Nowe pole `GameState` musi czyścić `reset()`. `process_turn` na początku opróżnia tylko propozycje ważne do End Turn (`pending_peace_offers`, `pending_condemnations`, `pending_proposals`, od etapu 7b także `pending_coalition_invites`), nigdy terminów (`next_proposal_turn`, `proposal_refused_until`, `coalition_invite_after`); `pending_ideas` wygasają według `expires_turn`, a `pending_defeat_events` czekają na rozstrzygnięcie. Każdy koniec patronatu musi przejść przez `DiplomacyManager.end_vassalage` (przerwa `VASSALAGE_REPEAT_TURNS` tur dla pary). Religia z patronem nie przyjmuje wasali. Limit misjonarzy liczy wymiany według `MissionaryMission.initiator_id`. Wasali do zwycięstwa liczy `VictoryManager._vassal_count` (bez pokonanych). Nowe zdarzenie w podsumowaniu wymaga tekstu w `TurnSummary._text_from_player` i `_text_to_player`; jeśli powstaje w turze gracza, także wpisu w `PLAYER_TURN_KINDS` (inaczej zniknie przy czyszczeniu); jeśli ma być widoczne między NPC, wpisu w `WORLD_KINDS` i tekstu w `_world_text`. Test z całymi turami, który bada więzi albo zaufanie, wyłącza inicjatywę NPC przez `set_ai_override` (wzór: `NoDiplomacyAI` w `test_diplomacy_manager.gd`). Etap 7a: w wojnie uderzają obie strony przez jedną bramkę `WarManager.attack_block_reason(war, striker_id, province_id, state)`; `War.last_strike_turn` i `resting_until` są osobne dla każdej strony, a stanu `OCCUPYING` nie ma. Zdobycze napastnika są w `contested_provinces`, obrońcy w `counter_provinces`; czytaj je przez `provinces_occupied_by` i `occupier_id`, bo surowe listy mogą być nieaktualne. Okupuje najwyżej jedna strona: wynika to z powodu `own_land_first` i z `drop_lost_occupations` przed każdym uderzeniem, więc nowa droga zajęcia prowincji musi przejść przez `attack_province`. O pokoju, nagrodzie i `homeland_secured` decyduje to, kto okupuje albo anektował (`taker_id`), nie `attacker_id` (bez aneksji nadal liczą się role); w `_npc_offer_peace` okupant proponuje pierwszy. `battles_won` i `battles_lost` to bitwy wygrane przez napastnika i przez obrońcę, bez względu na to, kto uderzał. W zdarzeniach `occupied`, `recaptured` i `annexed` `from_id` traci, a `to_id` zyskuje. Test z całymi turami, który nie bada bitew, wyłącza je przez `should_attack_in_war` w podstawionym `AIManager`. Test podwójnego kliknięcia używa `tests/ui/input_guard.gd`, a blokadę w UI ustawia się przed sygnałem i ponownie po odświeżeniu. Etap 7b: szansę bitwy liczy tylko `WarManager.win_chance`, razem ze wsparciem (`SupportManager.support_strength`); nie licz jej z samego `compute_army_strength`. Kto komu pomaga, zapisuje `War` (`ally_supporters` zawsze po stronie obrońcy, `coalition_supporters` członek → strona); czytaj przez `SupportManager.supporters`. Sojusznik pomaga tylko na własnej ziemi obrońcy, koalicja wszędzie. Każda nowa droga wypowiedzenia wojny musi przejść przez `declare_war` (wzywa sojuszników i koalicję), zakończenia przez `_end_war`, zerwania sojuszu przez `break_alliance`, a wyjścia z koalicji przez `CoalitionManager.leave` albo `on_defeat`; tam kończy się wsparcie i znikają wezwania. Wspierający nie jest stroną wojny (`War.has_side`), dostaje +1 zmęczenia na turę za każdą wspieraną wojnę zamiast odpoczywać i odpada przy `SupportManager.WEARINESS_LIMIT` (60; to nie `is_exhausted`, czyli 81). `SupportManager.forecast` tworzy tymczasową `War` do oceny przed wypowiedzeniem: nigdy nie dodawaj jej do `active_wars`. Twórz ją osobno dla każdego casus belli, bo odejmuje jego koszt (`War.unpaid_prestige`, zero w prawdziwej wojnie); premia `CB_BONUS` mnoży siłę wszystkich stron, więc szansy nie zmienia. Casus belli NPC wybiera tylko `AIManager.choose_casus_belli`, wspólnie dla oceny szansy i wypowiedzenia. Zgody NPC (`accepts_support_call`, `accepts_coalition`) nie mogą losować, bo UI pokazuje je z góry. Koalicja ma jedną bramkę `CoalitionManager.block_reason`; na jeden cel przypada najwyżej jedna koalicja, a cel nigdy nie jest członkiem; nic nie powstaje samo. Powód daje `reason` (wojna zaczepna, `Religion.offensive_annexation_turn` przez `ANNEXATION_MEMORY_TURNS` tur razem z turą aneksji, `condemned_until`). Zmęczony zwołuje tylko przeciw religii, z którą sam walczy (`tired`), a zmęczonego członka, który sam walczy z celem, nikt nie wzywa z tytułu koalicji do wojen innych członków. Nowa koalicja i dołączenie do niej włączają pomoc tylko w wojnach z jej celem (`start_coalition_support`). Skutki odmowy, wyjścia i zerwania sojuszu dla UI liczą `SupportManager.lost_support` (wojny, w których religia przestanie pomagać), `lost_helpers` (kto przestanie pomagać jej) i `dropped_calls` (które inne wezwania znikną). W `ActionPanel` `OK` okienka potwierdzenia jest nieaktywne przez `ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC` (400 ms) po otwarciu, a po potwierdzeniu panel przez tyle samo nie przyjmuje kliknięć; test, który potem klika dalej, wywołuje `InputGuard.expire`. Kod `opposed` nie pozwala na sojusz ani patronat, gdy jedna z religii wspiera wroga drugiej w wojnie albo należy do koalicji przeciw niej. `pending_support_calls` bez odpowiedzi przy End Turn to odmowa, `pending_coalition_invites` nie; ważność przed pokazaniem sprawdzają `is_call_valid` i `is_invite_valid`. Zaproszenie wygasa razem z powodem koalicji, także gdy ona już działa. Jeśli w międzyczasie zwołał ją ktoś inny, zostaje ważne, o ile zapraszający do niej należy. Klęska którejkolwiek strony wojny usuwa wezwanie bez kary. Religia pokonana zawiera tylko biały pokój i nie bierze ziemi: czytaj `WarManager.claimable_provinces`, nie `provinces_occupied_by`, gdy chodzi o aneksję. Zdarzenie o trzech religiach używa pola `third_id` i potrzebuje też tekstu w `TurnSummary._text_with_player`. Zdarzenia z `VictoryManager.check` należą do zakończonej tury: `check` działa po `advance_turn()`, więc `process_turn` cofa im `turn` o 1; nowe zdarzenie zapisane po `advance_turn()` poza `check` też tego wymaga, inaczej rodzaj z `PLAYER_TURN_KINDS` wróci w następnym podsumowaniu. Test z całymi turami, w którym NPC ma wypowiedzieć wojnę, musi dać mu szansę co najmniej `AI_WAR_MIN_WIN_CHANCE`.
+Spec 23: etap jest ukończony dopiero, gdy mechaniki da się użyć z UI w prawdziwej grze. Napięcie frakcji liczone względem `baseline_axes`; w grze 7 religii z prowincjami. Edykt ±5 i sobór ±10 z zakładki Wiara, jedna akcja na turę; w każdej z 7 religii startowych każdy kierunek zmiany ma przeciwną frakcję. Wojna gracza (etap 3): bramki `WarManager.declare_block_reason` / `attack_block_reason` / `peace_block_reason` są wspólne dla UI, gracza i NPC; jedna wojna na parę religii; pokój traktatowy wymaga zgody (`propose_peace`), wyjątkiem jest klęska przy zmęczeniu 90; propozycje NPC do gracza czekają w `GameState.pending_peace_offers` na odpowiedź w okienku. Sojusz, wasalstwo, wspólna koalicja i wyczerpanie którejkolwiek strony wykluczają wypowiedzenie wojny. Etap 3b: `holy_land` i `zoroastrianism_renaissance` wymagają 20 kolejnych tur; liczniki Cytadeli Pustelniczej i Ziemi Świętych Gajów rosną dopiero z flagą `Religion.homeland_secured` (wygrana wojna albo zdobyta prowincja). Etap 3c: postęp zwycięstw w nagłówku pochodzi z `VictoryManager.victory_progress_list` (tabela `VICTORY_COUNTERS`). Wpis z warunkiem teraz niespełnionym zostaje na liście (`condition_met = false`), za wpisami ze spełnionym. Nowy licznik trzeba dopisać: do tej tabeli (ze stałą progu), do wartości domyślnych `victory_progress` w `update_counters`, do `_condition_met`, `victory_rule`, ewaluatora (`evaluate_universal_victory` / `evaluate_unique_victory`) i `GameOverDialog.REASON_LABELS`. Etap 4: `DoctrineManager.generate_idea(odbiorca, źródło)` przesuwa odbiorcę w stronę źródła i służy też za prognozę w UI; w słowniku misji uczonych `from_religion_id` to wysyłający, czyli odbiorca. Bramka `scholar_block_reason` jest wspólna dla gracza i NPC; idee uczonych i misjonarzy dostarcza `TurnManager._deliver_idea`, a gracz rozstrzyga je przez `decide_idea`. Etap 5a: `PreacherManager` trzyma reguły kaznodziejów, nawrócenia i obrony, wspólne dla gracza i NPC (`block_reason`, `react_block_reason`). Rozliczenie idzie po schizmach, żeby prognoza `will_split_next_turn` była prawdziwa. Właściciela prowincji w trakcie gry zmienia tylko `Province.change_owner`. Relacje startowe wczytuje `RelationLoader` ze `StartMenu`; `GameState.initialize` ich nie tworzy. Przez `TurnManager.NPC_GRACE_TURNS` tur NPC nie zaczynają wojen, kaznodziejów ani interdyktów; religia zaatakowana przez gracza (wojna, kaznodzieje, interdykt; `GameState.provoked_by_player`) może, ale tylko przeciw niemu. Koalicje (etap 7b) przeciw innym NPC działają od pierwszej tury; okres ochronny wstrzymuje tylko koalicję przeciw graczowi, chyba że sprowokował zwołującego. NPC broni zagrożonej prowincji z szansą `AIManager.AI_REACT_CHANCE` na turę. Nowe zdarzenie w podsumowaniu tury: `GameState.record_event` plus tekst w `TurnSummary`. Etap 5b: `DiplomacyManager` trzyma interdykt i dołączanie do potępienia (`interdict_block_reason`, `can_join_condemnation`), `break_alliance`, `renounce_suzerainty` i `release_vassal`; powód i szansę NPC ustala `AIManager.choose_interdict_target` / `should_interdict`. Propozycja dołączenia dla gracza czeka w `GameState.pending_condemnations` do najbliższego End Turn, w tym samym okienku co pokój. `interdict_grievance_until` i `condemned_until` to granice wyłączne: ostatnia tura to wartość minus 1. Rewanż trwa 10 pełnych tur po turze interdyktu. NPC nie potępia sojusznika, patrona ani wasala (`has_bond`) ani religii, z którą prowadzi wojnę. Tę samą religię ten sam autor, także gracz, potępia raz na `INTERDICT_REPEAT_TURNS` tur. Rewanż w zakładce Świat bierze powód blokady z `WarManager.declare_block_reason`, a teksty z `ProvinceActions.DECLARE_BLOCK_TEXTS`. Etap 6a: każda akcja dyplomatyczna ma w `DiplomacyManager` jedną bramkę `*_block_reason` (`alliance`, `council`, `missionaries`, `suzerainty`, `vassal_council`, `interdict`), wspólną dla gracza, NPC i UI; kody z przedrostkiem `npc_` to odmowa NPC i pojawiają się tylko, gdy o tej stronie nie decyduje gracz (`WarManager.player_decides`). Teksty powodów są w `DiplomacyTexts`; nowy kod wymaga tam tekstu. Otwarty wybór soboru w `ActionPanel` zależy od widoczności, nie od `_pending_action` (to pole ma tylko okno potwierdzenia). Koszt sojuszu, soboru i misjonarzy liczy `action_cost` (Hierarchia ×0,8, brak kontaktu ×1,5; `has_contact`). Sobór przesuwa obie strony o `council_shift`, para raz na `COUNCIL_REPEAT_TURNS` tur (`RelationState.council_turn`). Religii, która przegrała, nikt nie wypowie wojny (`target_defeated`) ani nie zaproponuje dyplomacji; wyjść z istniejącej więzi można. Prestiż za wojnę i `record_war_result` liczy wyłącznie `WarManager._end_war`; nowa droga zakończenia wojny musi przez nie przejść. Premia za pokój wynika z `RelationState.war_ended_turn` i `Religion.birth_turn` (`peace_turns`). `record_event` ma pola `amount` i `turn`; zdarzenia `war_prestige` z tury gracza przechodzą przez czyszczenie na początku `process_turn`, a od etapu 6b wszystkie rodzaje z `TurnManager.PLAYER_TURN_KINDS`. Etap 6b: `TurnManager._npc_diplomacy` działa od pierwszej tury. NPC najpierw wychodzi ze szkodliwych więzi (`AIManager.should_renounce_suzerainty`, `hostile_allies`), potem z szansą `AI_DIPLOMACY_CHANCE` wykonuje jedną akcję z `AIManager.choose_diplomatic_action` (patronat → sojusz → sobór → misjonarze). `AIManager` tylko wybiera; zakaz sprawdza bramka `*_block_reason`. Bramki zakładają relację pary, więc przegląd partnerów pyta najpierw `DiplomacyManager.find_relation`. W turze rozstania w patronacie albo zerwania sojuszu para nie jest dla siebie partnerem (`diplomatic_partners`; `RelationState.vassalage_ended_turn`, `alliance_ended_turn`), a `choose_patron` pomija też religię, z którą napięcie wynosi co najmniej `AI_DIPLOMACY_TENSION`. `VictoryManager._turns_to_defeat` liczy porażkę przez wasalstwo tylko graczowi. Oś soboru NPC wybiera `choose_council_axis`, nigdy wbrew frakcjom zwołującego. Umowy wymagające zgody idą przez `ProposalManager.submit`: między NPC od razu, do gracza przez `GameState.pending_proposals` i okienko. Do gracza trafia najwyżej jedna propozycja na `INTERVAL_TURNS` tur, licząc wszystkie NPC razem; religia, której odmówił, czeka 2 × `INTERVAL_TURNS` tur od swojej propozycji; między NPC limitu nie ma. Wygaśnięcie to nie odmowa. Nowe pole `GameState` musi czyścić `reset()`. `process_turn` na początku opróżnia tylko propozycje ważne do End Turn (`pending_peace_offers`, `pending_condemnations`, `pending_proposals`, od etapu 7b także `pending_coalition_invites`), nigdy terminów (`next_proposal_turn`, `proposal_refused_until`, `coalition_invite_after`); `pending_ideas` wygasają według `expires_turn`, a `pending_defeat_events` czekają na rozstrzygnięcie. Każdy koniec patronatu musi przejść przez `DiplomacyManager.end_vassalage` (przerwa `VASSALAGE_REPEAT_TURNS` tur dla pary). Religia z patronem nie przyjmuje wasali. Limit misjonarzy liczy wymiany według `MissionaryMission.initiator_id`. Wasali do zwycięstwa liczy `VictoryManager._vassal_count` (bez pokonanych). Nowe zdarzenie w podsumowaniu wymaga tekstu w `TurnSummary._text_from_player` i `_text_to_player`; jeśli powstaje w turze gracza, także wpisu w `PLAYER_TURN_KINDS` (inaczej zniknie przy czyszczeniu); jeśli ma być widoczne między NPC, wpisu w `WORLD_KINDS` i tekstu w `_world_text`. Test z całymi turami, który bada więzi albo zaufanie, wyłącza inicjatywę NPC przez `set_ai_override` (wzór: `NoDiplomacyAI` w `test_diplomacy_manager.gd`). Etap 7a: w wojnie uderzają obie strony przez jedną bramkę `WarManager.attack_block_reason(war, striker_id, province_id, state)`; `War.last_strike_turn` i `resting_until` są osobne dla każdej strony, a stanu `OCCUPYING` nie ma. Zdobycze napastnika są w `contested_provinces`, obrońcy w `counter_provinces`; czytaj je przez `provinces_occupied_by` i `occupier_id`, bo surowe listy mogą być nieaktualne. Okupuje najwyżej jedna strona: wynika to z powodu `own_land_first` i z `drop_lost_occupations` przed każdym uderzeniem, więc nowa droga zajęcia prowincji musi przejść przez `attack_province`. O pokoju, nagrodzie i `homeland_secured` decyduje to, kto okupuje albo anektował (`taker_id`), nie `attacker_id` (bez aneksji nadal liczą się role); w `_npc_offer_peace` okupant proponuje pierwszy. `battles_won` i `battles_lost` to bitwy wygrane przez napastnika i przez obrońcę, bez względu na to, kto uderzał. W zdarzeniach `occupied`, `recaptured` i `annexed` `from_id` traci, a `to_id` zyskuje. Test z całymi turami, który nie bada bitew, wyłącza je przez `should_attack_in_war` w podstawionym `AIManager`. Test podwójnego kliknięcia używa `tests/ui/input_guard.gd`, a blokadę w UI ustawia się przed sygnałem i ponownie po odświeżeniu. Etap 7b: szansę bitwy liczy tylko `WarManager.win_chance`, razem ze wsparciem (`SupportManager.support_strength`); nie licz jej z samego `compute_army_strength`. Kto komu pomaga, zapisuje `War` (`ally_supporters` zawsze po stronie obrońcy, `coalition_supporters` członek → strona); czytaj przez `SupportManager.supporters`. Sojusznik pomaga tylko na własnej ziemi obrońcy, koalicja wszędzie. Każda nowa droga wypowiedzenia wojny musi przejść przez `declare_war` (wzywa sojuszników i koalicję), zakończenia przez `_end_war`, zerwania sojuszu przez `break_alliance`, a wyjścia z koalicji przez `CoalitionManager.leave` albo `on_defeat`; tam kończy się wsparcie i znikają wezwania. Wspierający nie jest stroną wojny (`War.has_side`), dostaje +1 zmęczenia na turę za każdą wspieraną wojnę zamiast odpoczywać i odpada przy `SupportManager.WEARINESS_LIMIT` (60; to nie `is_exhausted`, czyli 81). `SupportManager.forecast` tworzy tymczasową `War` do oceny przed wypowiedzeniem: nigdy nie dodawaj jej do `active_wars`. Twórz ją osobno dla każdego casus belli, bo odejmuje jego koszt (`War.unpaid_prestige`, zero w prawdziwej wojnie); premia `CB_BONUS` mnoży siłę wszystkich stron, więc szansy nie zmienia. Casus belli NPC wybiera tylko `AIManager.choose_casus_belli`, wspólnie dla oceny szansy i wypowiedzenia. Zgody NPC (`accepts_support_call`, `accepts_coalition`) nie mogą losować, bo UI pokazuje je z góry. Koalicja ma jedną bramkę `CoalitionManager.block_reason`; na jeden cel przypada najwyżej jedna koalicja, a cel nigdy nie jest członkiem; nic nie powstaje samo. Powód daje `reason` (wojna zaczepna, `Religion.offensive_annexation_turn` przez `ANNEXATION_MEMORY_TURNS` tur razem z turą aneksji, `condemned_until`). Zmęczony zwołuje tylko przeciw religii, z którą sam walczy (`tired`), a zmęczonego członka, który sam walczy z celem, nikt nie wzywa z tytułu koalicji do wojen innych członków. Nowa koalicja i dołączenie do niej włączają pomoc tylko w wojnach z jej celem (`start_coalition_support`). Skutki odmowy, wyjścia i zerwania sojuszu dla UI liczą `SupportManager.lost_support` (wojny, w których religia przestanie pomagać), `lost_helpers` (kto przestanie pomagać jej) i `dropped_calls` (które inne wezwania znikną). W `ActionPanel` `OK` okienka potwierdzenia jest nieaktywne przez `ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC` (400 ms) po otwarciu, a po potwierdzeniu panel przez tyle samo nie przyjmuje kliknięć; test, który potem klika dalej, wywołuje `InputGuard.expire`. Kod `opposed` nie pozwala na sojusz ani patronat, gdy jedna z religii wspiera wroga drugiej w wojnie albo należy do koalicji przeciw niej. `pending_support_calls` bez odpowiedzi przy End Turn to odmowa, `pending_coalition_invites` nie; ważność przed pokazaniem sprawdzają `is_call_valid` i `is_invite_valid`. Zaproszenie wygasa razem z powodem koalicji, także gdy ona już działa. Jeśli w międzyczasie zwołał ją ktoś inny, zostaje ważne, o ile zapraszający do niej należy. Klęska którejkolwiek strony wojny usuwa wezwanie bez kary. Religia pokonana zawiera tylko biały pokój i nie bierze ziemi: czytaj `WarManager.claimable_provinces`, nie `provinces_occupied_by`, gdy chodzi o aneksję. Zdarzenie o trzech religiach używa pola `third_id` i potrzebuje też tekstu w `TurnSummary._text_with_player`. Zdarzenia z `VictoryManager.check` należą do zakończonej tury: `check` działa po `advance_turn()`, więc `process_turn` cofa im `turn` o 1; nowe zdarzenie zapisane po `advance_turn()` poza `check` też tego wymaga, inaczej rodzaj z `PLAYER_TURN_KINDS` wróci w następnym podsumowaniu. Test z całymi turami, w którym NPC ma wypowiedzieć wojnę, musi dać mu szansę co najmniej `AI_WAR_MIN_WIN_CHANCE`. Etap 8a: stałe cechy religii (`Religion.trait_id`) liczy wyłącznie `TraitManager`; reguły w innych managerach pytają go o premię albo mnożnik, a nie o identyfikator religii, więc prognozy (`win_chance`, `next_tension`, `preview_shift`, `mission_limit`, `pressure_per_turn`) uwzględniają cechy same. Tekst w UI nie może cytować samej stałej, którą zmienia cecha: limit misji to `mission_limit`, presja kaznodziejów `pressure_per_turn`, premia patrona `vassal_prestige`. Wzrost napięcia co turę liczy tylko `tension_step(religion, …)`; jednorazowych skoków (`Faction.add_tension`, np. po soborze) Cezaropapizm nie zmniejsza. Osłabienie z „Ziemi i Krwi” dotyczy uderzającego (`strike_factor` w `win_chance`), nigdy właściciela, który odbija swoją ziemię. Religia ze schizmy nie ma cechy. Nazwa i opis są w `UIConstants.TRAIT_INFO`, stan cechy gracza w `TraitTexts.status`; nowa cecha wymaga obu. `test_random_games.gd` rozgrywa całe partie z losowym graczem i pilnuje reguł wsparcia i koalicji.
````

- [ ] **Step 2: Commit**

`docs: cechy religii w CLAUDE.md` (z linią Co-Authored-By; dodaj też nowe pliki `.uid`)

### Task 7: Sprawdzenie końcowe

- [ ] **Step 1:** Pełny zestaw testów. Expected: 101 skryptów, 1606 z 1606, bez `SCRIPT ERROR`.
- [ ] **Step 2:** Prawdziwe okno w 1280x720 i 1600x900: karta wyboru i zakładka Wiara dla każdej z 7 religii, zakładka Świat. Skrypt `/tmp/s8-check.gd` (argumenty: katalog zrzutów, szerokość, wysokość); jeśli go nie ma, napisz podobny. Expected: `błędy: 0`. Zrzuty do `cmux-assets/spec-23-stage-8a/`; kilka obejrzyj.
- [ ] **Step 3:** 70 biernych partii (`/tmp/s24-measure.gd`, po jednym procesie na religię) i porównanie z tabelą na początku planu.
- [ ] **Step 4:** Do specu 23 dopisz „8a: pomiar po wdrożeniu” z commitem, tabelą i uwagami do etapu 9 (Umma u NPC), a w sekcji „Plany” ścieżkę tego planu. Commit: `docs: pomiar etapu 8a`.
