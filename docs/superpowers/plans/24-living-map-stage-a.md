# Etap 24a: mapa z terenem i prawdziwymi granicami — plan wdrożenia

Bloki kodu w tym planie to stan sprzed recenzji; późniejsze poprawki są w commitach ecb994f, 2635adc, d884301 i 973986b–559ceb4 oraz w `fix: ostatnie uwagi do mapy 24a`.

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Zakładka Mapa pokazuje ilustrowaną mapę świata z terenem i prawdziwymi kształtami prowincji, którą można przybliżać i przesuwać, a prowincje sąsiadują w zasadach dokładnie tak, jak stykają się na mapie.

**Architecture:** Generator w `tools/map/` przelicza dane Natural Earth na `data/map_geometry.json`. `MapGeometry` wczytuje ten plik raz. `MapView` rysuje z niego warstwy (teren, kolory prowincji, oznaczenia, symbole, miasta) i obsługuje mysz oraz klawiaturę. `MapTab` kładzie panel prowincji nad mapą. Mapa tylko odczytuje `GameState`.

**Tech Stack:** Godot 4.8, GDScript 2.0, GUT, Natural Earth (domena publiczna).

**Spec:** `docs/superpowers/specs/24-living-map-design.md`, „Część 24a”, „Jakość” i „Do strojenia w etapie 9”. Ludziki to plan 24b, ekran wyboru religii 24c.

## Założenia przyjęte przez użytkownika

Użytkownik przyjął sąsiedztwo według listy i wszystkie poniższe punkty zgodnie z rekomendacjami. Tak działa prototyp.

1. **Test podboju pomija Słowian do etapu 9.** `test_war_reachability.gd` sprawdza, że każda religia umie zdobyć prowincję. Słowianom udawało się to w 1 partii na 40, a po zmianie sąsiedztwa w żadnej ze 140. Mają za słabą armię (szansa pierwszej bitwy 23–24%). **Rekomendacja:** pominąć w teście i wzmocnić przy strojeniu. Alternatywa: wzmocnić Słowian już teraz.
2. **Wojen jest więcej:** 7,66 na partię zamiast 4,56, a napastnicy anektują 175 prowincji w 70 partiach zamiast 52. Mediana partii to 62 tury zamiast 58,5. **Rekomendacja:** zostawić do strojenia w etapie 9.
3. **Mapa pokazuje także ziemie spoza gry** (Hiszpania, Brytania, Indie): sam teren, bez koloru, kliknięcie zamyka panel. Cypr należy do Lewantu, Kreta do Konstantynopola, Sycylia i Sardynia do Rzymu.
4. **Z daleka nie widać wszystkich nazw.** Nazwa, która nachodziłaby na inną, znika do przybliżenia. Pierwszeństwo ma wybrana prowincja, potem prowincje gracza.
5. **Ziemie mają własne, jaśniejsze kolory religii,** inne niż w panelach. Schizma ma jaśniejszy odcień religii, od której się oderwała.
6. **Przycisk × stoi obok panelu,** nie w nim, więc układ panelu się nie zmienia.
7. **Święte miejsce to gwiazda przy mieście,** a kształt miasta zależy od religii właściciela.
8. **Panel pojawia się od razu, bez animacji.** Przez 0,4 s po otwarciu jego przyciski nie działają, żeby dwuklik w mapę nie wydał prestiżu.
9. **Oznaczenia leżą pod rysunkami terenu,** więc góra może zasłonić kawałek obwódki. Obwódki wyboru i zagrożenia widać obok siebie przy każdym przybliżeniu.
10. **Dwie schizmy tej samej religii mają ten sam kolor.** Odróżnia je nazwa w panelu.

## Zasady

- Identyfikatory po angielsku, teksty UI, komentarze i commity po polsku z pełnymi znakami. Wcięcia tabulatorami. Węzły przez `%Name`. Sygnały przez `emit_signal("nazwa")`.
- Bloki `diff` są względem stanu po poprzednim zadaniu i pochodzą wprost z gita. Zapisz blok do pliku i nałóż przez `git apply PLIK`. Nowe pliki, także `.uid`, też są w blokach.
- Po dodaniu pliku `.gd` uruchom `godot --headless --path . --import`. Pliki `.uid` z bloków muszą zostać bez zmian.
- Każdy commit kończy się pustą linią i stopką `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`.
- `cmux-assets/` nie trafia do repo. Task 5 zapisuje tam tylko `cmux-assets/spec-24-map-a/`; reszty nie ruszaj.
- **PLIK** oznacza test jednego pliku: `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gtest=res://ŚCIEŻKA -gexit`.
- **TEST** oznacza pełny zestaw. Sześć procesów naraz trwa około 40 s zamiast ponad dwóch minut. Nigdy nie uruchamiaj dwóch zestawów jednocześnie:

```bash
L=/tmp/s24-gut; mkdir -p $L; rm -f $L/*.log; find tests/ui -name 'test_*.gd' | sort | sed 's|^|res://|' > $L/ui.txt; (godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests/engine -gexit > $L/engine.log 2>&1 & for i in 0 1 2 3 4; do T=$(awk "NR%5==$i" $L/ui.txt | paste -sd, -); godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gexit "-gtest=$T" > $L/ui$i.log 2>&1 & done; wait); grep -hE 'SCRIPT ERROR|Parse Error|Failed\]' $L/*.log | sort | uniq -c; cat $L/*.log | awk '/^Scripts/{s+=$2} /^Tests/{t+=$2} /^Passing Tests/{p+=$3} END{print "SUMA skrypty",s,"testy",t,"przechodzi",p}'
```

GUT po cichu pomija plik, który się nie parsuje, więc zawsze porównuj liczbę skryptów i testów z podaną w kroku. Stan wyjściowy: 94 skrypty, 1455 testów.

## Pliki

| Plik | Odpowiedzialność |
|---|---|
| `data/provinces_historical.json` | nowe sąsiedztwo |
| `tools/map/generate_map_geometry.gd` | generator kształtów, uruchamiany ręcznie |
| `data/map_geometry.json` | wynik generatora, jedyne źródło kształtów w grze |
| `scripts/ui/map/MapGeometry.gd` | wczytanie kształtów, prowincja pod punktem, pasy okupacji |
| `scripts/ui/map/MapSymbols.gd` | rysunki gór, drzew, wydm, pól i łodzi jako siatki |
| `scripts/ui/map/MapTerrainLayer.gd` | morze, ląd, pustynie, rzeki, brzegi, szlaki |
| `scripts/ui/map/MapProvinceLayer.gd` | kolory prowincji, okupacja, zagrożenie, wybór |
| `scripts/ui/map/ProvinceNode.gd` | miasto z nazwą, stały rozmiar na ekranie |
| `scripts/ui/map/MapView.gd` | przybliżanie, przesuwanie, wybór, oznaczenia |
| `scripts/ui/map/MapTab.gd` | panel nad mapą, ×, `Esc` |
| `scripts/ui/UIConstants.gd` | kolory ziem |

## Chunk 1: Sąsiedztwo i kształty

### Task 1: Sąsiedztwo zgodne z mapą

**Files:**
- Modify: `data/provinces_historical.json`
- Test: `tests/engine/test_province_loader.gd`, `test_counterattack.gd`, `test_npc_consent.gd`, `test_preachers.gd`, `test_war_support.gd`, `test_war_reachability.gd`, `tests/ui/test_province_actions.gd`

Testy zmieniają się tylko tam, gdzie zakładały stare sąsiedztwo. W `test_counterattack.gd` ziarno długiej wojny jest inne, bo tylko przy niektórych okupują obie strony. W `test_war_reachability.gd` odpadają Słowianie (założenie 1).

- [ ] **Step 1: Zmień testy**

````diff
diff --git a/tests/engine/test_counterattack.gd b/tests/engine/test_counterattack.gd
index 1e83fb1..9a1a6af 100644
--- a/tests/engine/test_counterattack.gd
+++ b/tests/engine/test_counterattack.gd
@@ -15,7 +15,7 @@ func _state(player_id: String = SLAVS) -> Node:
 	autofree(gs)
 	return gs
 
-# Słowianie napadli na Bizancjum; graniczą przez Trację (Bizancjum) i Panonię (Słowianie).
+# Słowianie napadli na Bizancjum; graniczą przez Trację (Bizancjum) oraz Panonię i Kijów (Słowianie).
 func _war(gs: Node, attacker_id: String = SLAVS, defender_id: String = EAST) -> War:
 	var war := War.new()
 	war.attacker_id = attacker_id
@@ -42,8 +42,8 @@ func _rest(gs: Node) -> void:
 func test_the_defender_strikes_across_the_border() -> void:
 	var gs := _state()
 	var war := _war(gs)
-	assert_eq(wm.attackable_provinces(war, EAST, gs), ["panonia"] as Array[String])
-	assert_eq(wm.attack_block_reason(war, EAST, "kijow", gs), "not_adjacent")
+	assert_eq(wm.attackable_provinces(war, EAST, gs), ["panonia", "kijow"] as Array[String])
+	assert_eq(wm.attack_block_reason(war, EAST, "arkona", gs), "not_adjacent")
 	assert_eq(wm.attack_block_reason(war, EAST, "tracja", gs), "invalid_target", "własna, ale nie okupowana")
 	assert_true(_strike(war, EAST, "panonia", gs)["victory"])
 	assert_eq(gs.province_graph.get_province("panonia").owner, SLAVS, "okupacja nie zmienia właściciela")
@@ -101,7 +101,7 @@ func test_own_land_comes_first() -> void:
 	assert_eq(wm.occupier_id(war, gs), "")
 	assert_eq(wm.attack_block_reason(war, EAST, "tracja", gs), "resting", "odbicie to też wygrana")
 	_rest(gs)
-	assert_eq(wm.attackable_provinces(war, EAST, gs), ["panonia"] as Array[String])
+	assert_eq(wm.attackable_provinces(war, EAST, gs), ["panonia", "kijow"] as Array[String])
 
 func test_the_attacker_also_recaptures_first() -> void:
 	var gs := _state()
@@ -176,7 +176,7 @@ func test_at_most_one_side_occupies_in_a_long_war() -> void:
 	var gs := _state()
 	var war := _war(gs)
 	var rng := RandomNumberGenerator.new()
-	rng.seed = 3
+	rng.seed = 8	# przy tym ziarnie okupują obie strony
 	var occupiers := {}
 	for turn in 300:
 		for side_id: String in [SLAVS, EAST]:
diff --git a/tests/engine/test_npc_consent.gd b/tests/engine/test_npc_consent.gd
index 540e33e..2c08a18 100644
--- a/tests/engine/test_npc_consent.gd
+++ b/tests/engine/test_npc_consent.gd
@@ -56,9 +56,8 @@ func test_eleven_of_the_starting_pairs_have_contact() -> void:
 				by_border += 1
 			elif dm.has_contact(gs, a, b):
 				by_one_province.append(dm._pair_key(a, b))
-	assert_eq(by_border, 9)
-	assert_eq(by_one_province.size(), 2)
-	assert_true(by_one_province.has([COPTS, ISLAM]))
+	assert_eq(by_border, 10)
+	assert_eq(by_one_province.size(), 1)
 	assert_true(by_one_province.has([ARABS, ZORO]))
 
 func test_cost_combines_hierarchy_and_missing_contact() -> void:
diff --git a/tests/engine/test_preachers.gd b/tests/engine/test_preachers.gd
index 5636dfb..f4a93b7 100644
--- a/tests/engine/test_preachers.gd
+++ b/tests/engine/test_preachers.gd
@@ -75,7 +75,7 @@ func test_player_has_two_missions_and_an_npc_one() -> void:
 	gs.get_player_religion().prestige = 200
 	assert_true(pm.dispatch(gs, EAST, "egipt"))
 	assert_true(pm.dispatch(gs, EAST, "aleksandria"))
-	assert_eq(pm.block_reason(gs, EAST, "mekka"), "limit")
+	assert_eq(pm.block_reason(gs, EAST, "arabia_polnocna"), "limit")
 	gs.get_religion("coptic_christianity").prestige = 200
 	assert_true(pm.dispatch(gs, "coptic_christianity", "libia"))
 	assert_eq(pm.block_reason(gs, "coptic_christianity", "jemen"), "limit")
diff --git a/tests/engine/test_province_loader.gd b/tests/engine/test_province_loader.gd
index 575ba71..df59b20 100644
--- a/tests/engine/test_province_loader.gd
+++ b/tests/engine/test_province_loader.gd
@@ -10,9 +10,10 @@ func test_loader_mekka_is_holy_site() -> void:
 	assert_not_null(mekka)
 	assert_true(mekka.is_holy_site)
 
-func test_loader_mekka_neighbors_lewant() -> void:
+func test_loader_mekka_neighbors_arabia() -> void:
 	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
-	assert_true(graph.are_neighbors("mekka", "lewant"))
+	assert_true(graph.are_neighbors("mekka", "arabia_polnocna"))
+	assert_false(graph.are_neighbors("mekka", "lewant"), "dzieli je Arabia Północna")
 
 func test_loader_province_has_correct_owner() -> void:
 	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
@@ -94,7 +95,7 @@ func test_loader_loads_italia_polnocna_western_owner_with_germanic_pressure_20()
 	assert_eq(italia.pressure.get("germanic_paganism", 0.0), 20.0)
 	assert_eq(italia.resources.get("food", 0), 3)
 	assert_eq(italia.resources.get("gold", 0), 2)
-	assert_eq(italia.neighbors.size(), 1)
+	assert_eq(italia.neighbors.size(), 4)
 	assert_true("rzym" in italia.neighbors)
 
 func test_loader_loads_tracja_eastern_owner_with_slavic_pressure_25() -> void:
@@ -141,7 +142,7 @@ func test_loader_loads_arkona_with_holy_site_and_slavic_owner() -> void:
 	assert_eq(arkona.pressure.get("slavic_paganism", 0.0), 80.0)
 	assert_eq(arkona.resources.get("food", 0), 1)
 	assert_eq(arkona.resources.get("gold", 0), 2)
-	assert_eq(arkona.neighbors.size(), 1)
+	assert_eq(arkona.neighbors.size(), 3)
 	assert_true("gnieszno" in arkona.neighbors)
 
 func test_loader_loads_gnieszno_slavic_owner_with_germanic_pressure_15() -> void:
diff --git a/tests/engine/test_war_reachability.gd b/tests/engine/test_war_reachability.gd
index c87897d..e54dec3 100644
--- a/tests/engine/test_war_reachability.gd
+++ b/tests/engine/test_war_reachability.gd
@@ -3,11 +3,13 @@ extends GutTest
 # Spec 23 etap 3: każda religia może zdobyć prowincję, używając tylko akcji dostępnych w UI.
 # Od etapu 7a to nie jest pewne: obrońca odbija ziemię, więc liczy się wybór słabszego sąsiada, żądanie aneksji
 # zaraz po wygranej i szczęście. Test sprawdza możliwość: co najmniej jeden seed z MAX_SEEDS.
-# Jest kruchy: Słowianom udaje się dopiero z seedem 20, więc zmiana reguł albo kolejności losowań może go zepsuć
-# bez błędu w kodzie. Wtedy najpierw zmierz trudność podboju na wielu seedach, a dopiero potem zmieniaj MAX_SEEDS.
+# Bez Słowian: mają za słabą armię (szansa bitwy 23–24%) i już przed zmianą sąsiedztwa ze spec 24 podbijali
+# w 1 partii na 40. To sprawa strojenia w etapie 9; wtedy dopisz ich z powrotem do PLAYABLE.
+# Zmiana reguł albo kolejności losowań może zepsuć ten test bez błędu w kodzie. Wtedy najpierw zmierz trudność podboju
+# na wielu seedach, a dopiero potem zmieniaj MAX_SEEDS.
 const GameStateScript := preload("res://scripts/engine/GameState.gd")
 const PLAYABLE: Array[String] = ["islam", "western_christianity", "eastern_christianity",
-	"zoroastrianism", "coptic_christianity", "arabian_paganism", "slavic_paganism"]
+	"zoroastrianism", "coptic_christianity", "arabian_paganism"]
 const MAX_TURNS := 40
 const MAX_SEEDS := 30
 
diff --git a/tests/engine/test_war_support.gd b/tests/engine/test_war_support.gd
index dc259ec..2eb5342 100644
--- a/tests/engine/test_war_support.gd
+++ b/tests/engine/test_war_support.gd
@@ -23,7 +23,7 @@ func _state() -> Node:
 		religion.prestige = 100
 	return gs
 
-# Słowianie napadli Bizancjum, które graniczy z nimi przez Trację i Panonię.
+# Słowianie napadli Bizancjum, które graniczy z nimi przez Trację (Bizancjum) oraz Panonię i Kijów (Słowianie).
 func _war(gs: Node) -> War:
 	var war := War.new()
 	war.attacker_id = SLAVS
@@ -42,7 +42,7 @@ func _tension(gs: Node, a: String, b: String) -> float:
 
 # [kto pomaga, napastnik, obrońca, kontakt z napastnikiem, kontakt z obrońcą]
 func test_a_supporter_without_contact_with_either_side_adds_less() -> void:
-	for row: Array in [[COPTS, ZORO, "islam", false, true], [COPTS, EAST, SLAVS, true, false], [WEST, ZORO, "islam", false, false]]:
+	for row: Array in [[SLAVS, "islam", EAST, false, true], [COPTS, EAST, SLAVS, true, false], [WEST, ZORO, "islam", false, false]]:
 		var gs := _state()
 		var war := _war(gs)
 		war.attacker_id = row[1]
diff --git a/tests/ui/test_province_actions.gd b/tests/ui/test_province_actions.gd
index aa32d4a..34b72cd 100644
--- a/tests/ui/test_province_actions.gd
+++ b/tests/ui/test_province_actions.gd
@@ -43,8 +43,8 @@ func test_diplomacy_button_emits_navigate_signal():
 func test_war_button_disabled_without_neighbor_province():
 	var state := _make_state()
 	add_child_autofree(state)
-	# Persepolis sąsiaduje tylko z persja; islam nie ma żadnej prowincji sąsiadującej z persepolis
-	var pa := await _instance(state, "persepolis")
+	# Islam ma tylko Mezopotamię, a ta nie sąsiaduje z Egiptem.
+	var pa := await _instance(state, "egipt")
 	var btn: Button = pa.get_node("%WarButton")
 	assert_true(btn.visible, "War button must be visible for foreign province")
 	assert_true(btn.disabled, "War button must be disabled without neighbor")
@@ -97,7 +97,7 @@ func test_preach_button_explains_every_refusal():
 	add_child_autofree(state)
 	var player: Religion = state.get_player_religion()
 	player.prestige = 0
-	for row: Array in [["lewant", "prestiżu"], ["persepolis", "sąsiad"]]:
+	for row: Array in [["lewant", "prestiżu"], ["egipt", "sąsiad"]]:
 		var pa := await _instance(state, row[0])
 		assert_true(pa.get_node("%PreachButton").disabled, row[0])
 		assert_string_contains(pa.get_node("%PreachInfoLabel").text, row[1])
````

- [ ] **Step 2:** PLIK `tests/engine/test_province_loader.gd` — FAIL w testach sąsiadów Mekki, Italii Północnej i Arkony.
- [ ] **Step 3: Zmień dane**

````diff
diff --git a/data/provinces_historical.json b/data/provinces_historical.json
index 65b9f76..3521643 100644
--- a/data/provinces_historical.json
+++ b/data/provinces_historical.json
@@ -3,22 +3,22 @@
     {"id": "mekka", "display_name": "Mekka", "owner": "arabian_paganism",
      "pressure": {"arabian_paganism": 80.0}, "population": 200,
      "resources": {"food": 1, "gold": 3}, "terrain": "desert",
-     "neighbors": ["lewant", "jemen", "arabia_polnocna"], "is_holy_site": true,
+     "neighbors": ["jemen", "arabia_polnocna"], "is_holy_site": true,
      "position": {"x": 420, "y": 420}},
     {"id": "lewant", "display_name": "Lewant", "owner": "eastern_christianity",
      "pressure": {"eastern_christianity": 60.0, "islam": 15.0}, "population": 300,
      "resources": {"food": 2, "gold": 2}, "terrain": "coast",
-     "neighbors": ["mekka", "anatolia", "egipt", "jerozolima"], "is_holy_site": false,
+     "neighbors": ["anatolia", "jerozolima", "mezopotamia", "arabia_polnocna", "armenia"], "is_holy_site": false,
      "position": {"x": 360, "y": 280}},
     {"id": "jerozolima", "display_name": "Jerozolima", "owner": "eastern_christianity",
      "pressure": {"eastern_christianity": 70.0, "judaism": 40.0}, "population": 150,
      "resources": {"food": 1, "gold": 2}, "terrain": "plains",
-     "neighbors": ["lewant", "egipt"], "is_holy_site": true,
+     "neighbors": ["lewant", "egipt", "aleksandria", "arabia_polnocna"], "is_holy_site": true,
      "position": {"x": 360, "y": 330}},
     {"id": "egipt", "display_name": "Egipt", "owner": "coptic_christianity",
      "pressure": {"coptic_christianity": 65.0, "islam": 10.0}, "population": 500,
      "resources": {"food": 4, "gold": 2}, "terrain": "fertile",
-     "neighbors": ["lewant", "jerozolima", "libia", "aleksandria", "abisynia"], "is_holy_site": false,
+     "neighbors": ["jerozolima", "libia", "aleksandria", "abisynia"], "is_holy_site": false,
      "position": {"x": 280, "y": 380}},
     {"id": "anatolia", "display_name": "Anatolia", "owner": "eastern_christianity",
      "pressure": {"eastern_christianity": 75.0}, "population": 400,
@@ -38,17 +38,17 @@
     {"id": "persepolis", "display_name": "Persepolis", "owner": "zoroastrianism",
      "pressure": {"zoroastrianism": 80.0}, "population": 300,
      "resources": {"food": 1, "gold": 3}, "terrain": "plains",
-     "neighbors": ["persja"], "is_holy_site": true,
+     "neighbors": ["persja", "mezopotamia"], "is_holy_site": true,
      "position": {"x": 700, "y": 340}},
     {"id": "mezopotamia", "display_name": "Mezopotamia", "owner": "islam",
      "pressure": {"islam": 55.0, "zoroastrianism": 20.0}, "population": 400,
      "resources": {"food": 3, "gold": 2}, "terrain": "fertile",
-     "neighbors": ["persja", "lewant", "arabia_polnocna"], "is_holy_site": false,
+     "neighbors": ["persja", "lewant", "arabia_polnocna", "armenia", "persepolis"], "is_holy_site": false,
      "position": {"x": 500, "y": 280}},
     {"id": "arabia_polnocna", "display_name": "Arabia Północna", "owner": "arabian_paganism",
      "pressure": {"arabian_paganism": 70.0, "islam": 10.0}, "population": 200,
      "resources": {"food": 1, "gold": 2}, "terrain": "desert",
-     "neighbors": ["mekka", "mezopotamia", "lewant"], "is_holy_site": false,
+     "neighbors": ["mekka", "mezopotamia", "lewant", "jerozolima"], "is_holy_site": false,
      "position": {"x": 440, "y": 360}},
     {"id": "rzym", "display_name": "Rzym", "owner": "western_christianity",
      "pressure": {"western_christianity": 85.0}, "population": 350,
@@ -58,12 +58,12 @@
     {"id": "armenia", "display_name": "Armenia", "owner": "eastern_christianity",
      "pressure": {"eastern_christianity": 55.0, "zoroastrianism": 25.0}, "population": 200,
      "resources": {"food": 2, "gold": 1}, "terrain": "mountains",
-     "neighbors": ["anatolia", "persja", "konstantynopol"], "is_holy_site": false,
+     "neighbors": ["anatolia", "persja", "mezopotamia", "lewant"], "is_holy_site": false,
      "position": {"x": 460, "y": 180}},
     {"id": "aleksandria", "display_name": "Aleksandria", "owner": "coptic_christianity",
      "pressure": {"coptic_christianity": 75.0, "eastern_christianity": 15.0}, "population": 400,
      "resources": {"food": 2, "gold": 4}, "terrain": "coast",
-     "neighbors": ["egipt", "libia"], "is_holy_site": true,
+     "neighbors": ["egipt", "libia", "jerozolima"], "is_holy_site": true,
      "position": {"x": 200, "y": 350}},
     {"id": "abisynia", "display_name": "Abisynia", "owner": "coptic_christianity",
      "pressure": {"coptic_christianity": 70.0}, "population": 250,
@@ -88,32 +88,32 @@
     {"id": "italia_polnocna", "display_name": "Italia Północna", "owner": "western_christianity",
      "pressure": {"western_christianity": 60.0, "germanic_paganism": 20.0}, "population": 350,
      "resources": {"food": 3, "gold": 2}, "terrain": "plains",
-     "neighbors": ["rzym"], "is_holy_site": false,
+     "neighbors": ["rzym", "arkona", "morawy", "panonia"], "is_holy_site": false,
      "position": {"x": 100, "y": 135}},
     {"id": "tracja", "display_name": "Tracja", "owner": "eastern_christianity",
      "pressure": {"eastern_christianity": 60.0, "slavic_paganism": 25.0}, "population": 300,
      "resources": {"food": 2, "gold": 1}, "terrain": "plains",
-     "neighbors": ["konstantynopol", "panonia"], "is_holy_site": false,
+     "neighbors": ["konstantynopol", "panonia", "kijow"], "is_holy_site": false,
      "position": {"x": 200, "y": 68}},
     {"id": "arkona", "display_name": "Arkona", "owner": "slavic_paganism",
      "pressure": {"slavic_paganism": 80.0}, "population": 200,
      "resources": {"food": 1, "gold": 2}, "terrain": "coast",
-     "neighbors": ["gnieszno"], "is_holy_site": true,
+     "neighbors": ["gnieszno", "italia_polnocna", "morawy"], "is_holy_site": true,
      "position": {"x": 40, "y": 0}},
     {"id": "gnieszno", "display_name": "Gniezno", "owner": "slavic_paganism",
      "pressure": {"slavic_paganism": 70.0, "germanic_paganism": 15.0}, "population": 280,
      "resources": {"food": 3, "gold": 1}, "terrain": "plains",
-     "neighbors": ["arkona", "morawy", "gardariki"], "is_holy_site": false,
+     "neighbors": ["arkona", "morawy", "gardariki", "panonia"], "is_holy_site": false,
      "position": {"x": 140, "y": 10}},
     {"id": "morawy", "display_name": "Morawy", "owner": "slavic_paganism",
      "pressure": {"slavic_paganism": 65.0, "western_christianity": 15.0}, "population": 230,
      "resources": {"food": 2, "gold": 1}, "terrain": "mountains",
-     "neighbors": ["gnieszno", "panonia"], "is_holy_site": false,
+     "neighbors": ["gnieszno", "panonia", "italia_polnocna", "arkona"], "is_holy_site": false,
      "position": {"x": 140, "y": 70}},
     {"id": "panonia", "display_name": "Panonia", "owner": "slavic_paganism",
      "pressure": {"slavic_paganism": 55.0, "eastern_christianity": 20.0}, "population": 320,
      "resources": {"food": 3, "gold": 2}, "terrain": "plains",
-     "neighbors": ["morawy", "gardariki", "tracja"], "is_holy_site": false,
+     "neighbors": ["morawy", "gardariki", "tracja", "italia_polnocna", "gnieszno", "kijow"], "is_holy_site": false,
      "position": {"x": 260, "y": 10}},
     {"id": "gardariki", "display_name": "Gardariki", "owner": "slavic_paganism",
      "pressure": {"slavic_paganism": 70.0}, "population": 250,
@@ -128,7 +128,7 @@
     {"id": "kijow", "display_name": "Kijów", "owner": "slavic_paganism",
      "pressure": {"slavic_paganism": 65.0}, "population": 300,
      "resources": {"food": 3, "gold": 2}, "terrain": "plains",
-     "neighbors": ["gardariki", "nowogrod"], "is_holy_site": false,
+     "neighbors": ["gardariki", "nowogrod", "tracja", "panonia"], "is_holy_site": false,
      "position": {"x": 520, "y": 30}}
   ]
 }
````

- [ ] **Step 4:** TEST — PASS, 94 skrypty, 1455 testów.
- [ ] **Step 5:** Commit `feat: sąsiedztwo prowincji zgodne z prawdziwą mapą (spec 24a)`.

### Task 2: Kształty prowincji

**Files:**
- Modify: `export_presets.cfg` (generator nie trafia do eksportu)
- Create: `tools/map/generate_map_geometry.gd`, `data/map_geometry.json` (z generatora), `scripts/ui/map/MapGeometry.gd`
- Test: `tests/ui/test_map_geometry.gd`

- [ ] **Step 1: Test i jego uid**

````diff
diff --git a/tests/ui/test_map_geometry.gd b/tests/ui/test_map_geometry.gd
new file mode 100644
index 0000000..3b20fb9
--- /dev/null
+++ b/tests/ui/test_map_geometry.gd
@@ -0,0 +1,87 @@
+extends GutTest
+
+# Mapa i zasady mówią to samo: prowincje stykają się wtedy i tylko wtedy, gdy sąsiadują, poza szlakami morskimi.
+
+const TOUCH_GROW := 0.8
+const TOUCH_MIN_AREA := 5.0		# generator wymaga 6; różnica to zaokrąglenie współrzędnych w pliku
+
+var _graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
+
+func _area(polygon: PackedVector2Array) -> float:
+	var sum := 0.0
+	for i in polygon.size():
+		sum += polygon[i].cross(polygon[(i + 1) % polygon.size()]) * 0.5
+	return absf(sum)
+
+func _touch(a: String, b: String) -> bool:
+	var geometry := MapGeometry.shared()
+	if not geometry.bounds(a).grow(2.0).intersects(geometry.bounds(b)):
+		return false
+	var shared := 0.0
+	for p in geometry.polygons(a):
+		for grown in Geometry2D.offset_polygon(p, TOUCH_GROW):
+			for q in geometry.polygons(b):
+				for common in Geometry2D.intersect_polygons(grown, q):
+					shared += _area(common)
+	return shared > TOUCH_MIN_AREA
+
+func test_every_province_has_a_shape_with_its_town_inside() -> void:
+	var geometry := MapGeometry.shared()
+	assert_eq(geometry.province_ids().size(), _graph.province_count())
+	for p: Province in _graph.all_provinces():
+		assert_true(geometry.has_province(p.id), p.id)
+		assert_eq(geometry.province_at(geometry.town(p.id)), p.id)
+		assert_true(Rect2(Vector2.ZERO, geometry.size).encloses(geometry.bounds(p.id)), p.id)
+
+func test_provinces_touch_only_when_they_are_neighbors() -> void:
+	var routes := MapGeometry.shared().routes
+	var ids: Array = MapGeometry.shared().province_ids()
+	for i in ids.size():
+		for j in range(i + 1, ids.size()):
+			var a: String = ids[i]
+			var b: String = ids[j]
+			var by_sea: bool = routes.has([a, b]) or routes.has([b, a])
+			assert_eq(_touch(a, b) or by_sea, _graph.are_neighbors(a, b), "%s – %s" % [a, b])
+			assert_false(_touch(a, b) and by_sea, "%s – %s: szlak zamiast granicy" % [a, b])
+
+func test_only_two_pairs_are_joined_by_sea() -> void:
+	assert_eq(MapGeometry.shared().routes, [["rzym", "karthago"], ["abisynia", "jemen"]])
+
+func test_open_sea_and_foreign_land_belong_to_nobody() -> void:
+	assert_eq(MapGeometry.shared().province_at(Vector2(200, 600)), "", "Atlantyk")
+	assert_eq(MapGeometry.shared().province_at(Vector2(700, 480)), "", "Hiszpania")
+	for at: Vector2 in [Vector2(1770, 448), Vector2(1760, 496), Vector2(1780, 519)]:
+		assert_eq(MapGeometry.shared().province_at(at), "", "Morze Kaspijskie %s" % at)
+
+func test_every_shape_can_be_filled_with_colour() -> void:
+	var geometry := MapGeometry.shared()
+	var all := {"land": geometry.land, "lakes": geometry.lakes, "deserts": geometry.deserts}
+	for id: String in geometry.province_ids():
+		all[id] = geometry.polygons(id)
+	for key: String in all:
+		for polygon: PackedVector2Array in all[key]:
+			assert_false(Geometry2D.triangulate_polygon(polygon).is_empty(), "%s przy %s" % [key, polygon[0]])
+
+func test_provinces_do_not_overlap() -> void:
+	var geometry := MapGeometry.shared()
+	var ids: Array = geometry.province_ids()
+	for i in ids.size():
+		for j in range(i + 1, ids.size()):
+			var common := 0.0
+			for p in geometry.polygons(ids[i]):
+				for q in geometry.polygons(ids[j]):
+					for c in Geometry2D.intersect_polygons(p, q):
+						common += _area(c)
+			assert_lt(common, 20.0, "%s – %s" % [ids[i], ids[j]])
+
+func test_stripes_and_insets_stay_inside_the_province() -> void:
+	for id: String in ["lewant", "konstantynopol"]:
+		var geometry := MapGeometry.shared()
+		assert_gt(geometry.stripes(id).size(), 3)
+		for line in geometry.stripes(id):
+			if line[0].distance_to(line[-1]) > 1.0:
+				assert_eq(geometry.province_at((line[0] + line[-1]) * 0.5), id, "pas")
+		assert_gt(geometry.inset(id).size(), 0)
+		for ring in geometry.inset(id):
+			for point in ring:
+				assert_eq(geometry.province_at(point), id, "wcięcie")
diff --git a/tests/ui/test_map_geometry.gd.uid b/tests/ui/test_map_geometry.gd.uid
new file mode 100644
index 0000000..163f626
--- /dev/null
+++ b/tests/ui/test_map_geometry.gd.uid
@@ -0,0 +1 @@
+uid://l7vfap8xvakg
````

- [ ] **Step 2:** PLIK `tests/ui/test_map_geometry.gd` — FAIL: brak `MapGeometry` (GUT pomija plik, 0 testów).
- [ ] **Step 3: Generator i odczyt kształtów**

````diff
diff --git a/export_presets.cfg b/export_presets.cfg
index 0d81822..8f1dc33 100644
--- a/export_presets.cfg
+++ b/export_presets.cfg
@@ -5,7 +5,7 @@ platform="Web"
 runnable=true
 export_filter="all_resources"
 include_filter="data/*.json"
-exclude_filter="addons/gut/*, tests/*, docs/*, cmux-assets/*, build/*"
+exclude_filter="addons/gut/*, tests/*, docs/*, tools/*, cmux-assets/*, build/*"
 export_path="build/web/index.html"
 
 [preset.0.options]
diff --git a/scripts/ui/map/MapGeometry.gd b/scripts/ui/map/MapGeometry.gd
new file mode 100644
index 0000000..f3364c8
--- /dev/null
+++ b/scripts/ui/map/MapGeometry.gd
@@ -0,0 +1,108 @@
+class_name MapGeometry
+extends RefCounted
+
+# Kształty mapy z data/map_geometry.json (generator: tools/map/generate_map_geometry.gd).
+# Wczytywane raz i wspólne dla wszystkich widoków; nikt ich nie zmienia.
+
+const PATH := "res://data/map_geometry.json"
+const BAND_INSET := 1.6		# pas koloru wzdłuż granicy leży wewnątrz prowincji
+const STRIPE_STEP := 9.0
+
+var size := Vector2.ZERO
+var land: Array[PackedVector2Array] = []
+var lakes: Array[PackedVector2Array] = []
+var deserts: Array[PackedVector2Array] = []
+var rivers: Array[PackedVector2Array] = []
+var routes: Array = []			# pary sąsiadów bez wspólnej granicy
+var symbols: Dictionary = {}	# zestaw → rodzaj → [x, y, skala, ...]
+
+var _towns: Dictionary = {}
+var _polygons: Dictionary = {}	# prowincja → Array[PackedVector2Array]
+var _bounds: Dictionary = {}
+var _insets: Dictionary = {}
+var _stripes: Dictionary = {}
+
+static var _shared: MapGeometry = null
+
+static func shared() -> MapGeometry:
+	if _shared == null:
+		_shared = MapGeometry.new()
+		_shared._load()
+	return _shared
+
+func province_ids() -> Array:
+	return _polygons.keys()
+
+func has_province(province_id: String) -> bool:
+	return _polygons.has(province_id)
+
+func town(province_id: String) -> Vector2:
+	return _towns[province_id]
+
+func polygons(province_id: String) -> Array[PackedVector2Array]:
+	return _polygons[province_id]
+
+# "" = morze albo ziemia poza grą.
+func province_at(point: Vector2) -> String:
+	for id: String in _polygons:
+		if not _bounds[id].has_point(point):
+			continue
+		for polygon: PackedVector2Array in _polygons[id]:
+			if Geometry2D.is_point_in_polygon(point, polygon):
+				return id
+	return ""
+
+func bounds(province_id: String) -> Rect2:
+	return _bounds[province_id]
+
+# Obrys prowincji odsunięty do środka o by.
+func inset(province_id: String, by: float = BAND_INSET) -> Array[PackedVector2Array]:
+	var key := "%s %.2f" % [province_id, by]
+	if not _insets.has(key):
+		var out: Array[PackedVector2Array] = []
+		for polygon in polygons(province_id):
+			out.append_array(Geometry2D.offset_polygon(polygon, -by))
+		_insets[key] = out
+	return _insets[key]
+
+# Ukośne pasy okupacji przycięte do kształtu prowincji.
+func stripes(province_id: String) -> Array[PackedVector2Array]:
+	if not _stripes.has(province_id):
+		var out: Array[PackedVector2Array] = []
+		var box := bounds(province_id)
+		var x := box.position.x - box.size.y
+		while x < box.end.x:
+			var line := PackedVector2Array([Vector2(x, box.end.y), Vector2(x + box.size.y, box.position.y)])
+			for polygon in polygons(province_id):
+				out.append_array(Geometry2D.intersect_polyline_with_polygon(line, polygon))
+			x += STRIPE_STEP
+		_stripes[province_id] = out
+	return _stripes[province_id]
+
+func _load() -> void:
+	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
+	size = Vector2(data.size[0], data.size[1])
+	land = _unpack(data.land)
+	lakes = _unpack(data.lakes)
+	deserts = _unpack(data.deserts)
+	rivers = _unpack(data.rivers)
+	routes = data.routes
+	symbols = data.symbols
+	for id: String in data.provinces:
+		var entry: Dictionary = data.provinces[id]
+		_towns[id] = Vector2(entry.town[0], entry.town[1])
+		_polygons[id] = _unpack(entry.polygons)
+		var box := Rect2(_polygons[id][0][0], Vector2.ZERO)
+		for polygon: PackedVector2Array in _polygons[id]:
+			for point in polygon:
+				box = box.expand(point)
+		_bounds[id] = box
+
+func _unpack(list: Array) -> Array[PackedVector2Array]:
+	var out: Array[PackedVector2Array] = []
+	for flat: Array in list:
+		var points := PackedVector2Array()
+		for i in range(0, flat.size(), 2):
+			points.append(Vector2(flat[i], flat[i + 1]))
+		out.append(points)
+	return out
diff --git a/scripts/ui/map/MapGeometry.gd.uid b/scripts/ui/map/MapGeometry.gd.uid
new file mode 100644
index 0000000..8216037
--- /dev/null
+++ b/scripts/ui/map/MapGeometry.gd.uid
@@ -0,0 +1 @@
+uid://bc4jareg8heai
diff --git a/tools/map/generate_map_geometry.gd b/tools/map/generate_map_geometry.gd
new file mode 100644
index 0000000..d4c0596
--- /dev/null
+++ b/tools/map/generate_map_geometry.gd
@@ -0,0 +1,439 @@
+extends SceneTree
+
+# Generator data/map_geometry.json (spec 24a). Uruchamiany ręcznie, gra go nie używa:
+#   godot --headless --path . -s res://tools/map/generate_map_geometry.gd -- KATALOG_Z_GEOJSON
+# Dane: Natural Earth (domena publiczna), pliki z NAMES jako .geojson.
+
+const OUT_PATH := "res://data/map_geometry.json"
+const LAND := "ne_50m_land"
+const LAKES := "ne_50m_lakes"
+const RIVERS := "ne_50m_rivers_lake_centerlines"
+const REGIONS := "ne_10m_geography_regions_polys"
+
+const WEST := -38.0
+const EAST := 86.0
+const NORTH := 60.5
+const SOUTH := 10.0
+const UNITS_PER_DEGREE := 20.0
+const LATITUDE_STRETCH := 1.18
+
+const MAX_REACH := 6.2 * UNITS_PER_DEGREE	# promień prowincji wokół punktu
+const WARP := 0.8 * UNITS_PER_DEGREE			# większe falowanie zawija granice i prowincje nachodzą na siebie
+const SEA_LAKE_AREA := 5000.0				# takie jezioro (Morze Kaspijskie) nie należy do prowincji
+const TOUCH_GROW := 0.8
+const TOUCH_MIN_AREA := 6.0
+
+# Punkty prowincji [długość, szerokość]; pierwszy to miasto. Wyspa bez punktu nie należy do nikogo.
+const SEEDS := {
+	"mekka": [[40.2, 21.8], [39.2, 24.6], [43.0, 23.0]],
+	"lewant": [[37.0, 35.2], [36.4, 33.6], [39.6, 35.4], [33.1, 35.0]],
+	"jerozolima": [[35.4, 31.6], [35.2, 30.4], [34.0, 29.4], [33.3, 30.3]],
+	"egipt": [[31.8, 26.5], [33.0, 24.0], [30.0, 27.6], [31.9, 29.9]],
+	"anatolia": [[33.0, 39.0], [35.6, 39.4], [31.6, 37.6]],
+	"konstantynopol": [[28.5, 41.25], [28.4, 38.4], [27.6, 41.6], [24.9, 35.2]],
+	"persja": [[50.5, 35.0], [48.6, 35.6], [54.0, 36.0]],
+	"persepolis": [[53.5, 29.8], [56.0, 29.4]],
+	"mezopotamia": [[44.2, 33.0], [43.0, 35.6], [46.4, 31.2], [47.8, 30.2]],
+	"arabia_polnocna": [[41.5, 27.8], [44.5, 27.6], [39.0, 28.8], [45.8, 28.6]],
+	"rzym": [[13.2, 41.6], [15.8, 40.4], [14.2, 37.5], [9.1, 40.1]],
+	"armenia": [[43.0, 39.8], [40.4, 39.8], [46.0, 40.0], [44.0, 41.6]],
+	"aleksandria": [[29.8, 30.6], [31.7, 31.0], [27.6, 30.4]],
+	"abisynia": [[38.6, 13.6], [38.0, 11.0]],
+	"libia": [[20.5, 30.0], [23.0, 31.0], [16.5, 29.6]],
+	"karthago": [[9.8, 35.4], [8.0, 34.6], [11.6, 32.4]],
+	"jemen": [[45.0, 15.6], [48.0, 16.2], [43.6, 17.4]],
+	"italia_polnocna": [[10.4, 45.2], [8.0, 45.0], [11.6, 44.0], [12.6, 46.0]],
+	"tracja": [[24.6, 42.2], [22.6, 41.0], [22.4, 38.8], [25.6, 43.6]],
+	"arkona": [[13.2, 53.4], [11.4, 53.0], [13.4, 54.5]],
+	"gnieszno": [[18.4, 52.6], [20.6, 52.8], [17.0, 53.6]],
+	"morawy": [[16.8, 49.0], [14.6, 49.8]],
+	"panonia": [[20.6, 46.6], [18.4, 46.4], [23.6, 46.6]],
+	"gardariki": [[27.5, 53.8], [31.0, 54.4], [25.0, 52.4], [24.4, 55.6]],
+	"nowogrod": [[31.2, 58.3], [34.0, 58.0], [28.4, 58.0]],
+	"kijow": [[31.4, 49.8], [34.6, 50.0], [28.6, 49.4], [33.0, 47.6]],
+}
+
+# Symbole: [odstęp, skala]. Rzadszy zestaw widać z daleka, gęstszy po przybliżeniu.
+const SYMBOL_SETS := {"far": [15.0, 0.62], "near": [9.5, 0.34]}
+const TERRAIN_KIND := {"mountains": "mountain", "desert": "dune", "fertile": "field", "plains": "tree", "coast": "boat"}
+
+var _source := ""
+var _land: Array[PackedVector2Array] = []
+var _lakes: Array[PackedVector2Array] = []
+var _mountains: Array[PackedVector2Array] = []
+var _deserts: Array[PackedVector2Array] = []
+var _graph: ProvinceGraph
+var _shapes := {}	# id -> Array[PackedVector2Array]
+var _rng := RandomNumberGenerator.new()
+var _warp := FastNoiseLite.new()
+
+func _initialize() -> void:
+	var args := OS.get_cmdline_user_args()
+	if args.size() != 1:
+		push_error("Podaj katalog z plikami GeoJSON")
+		quit(1)
+		return
+	_source = args[0]
+	_rng.seed = 7
+	_warp.seed = 3
+	_warp.frequency = 0.32
+	_warp.fractal_octaves = 2
+	_graph = ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
+	_load_terrain()
+	_build_shapes()
+	var routes := _routes()
+	var data := {
+		"size": [_world_size().x, _world_size().y],
+		"land": _pack_all(_drawable(_land)), "lakes": _pack_all(_drawable(_lakes)), "deserts": _pack_all(_drawable(_desert_land())),
+		"rivers": _pack_all(_load_lines()),
+		"provinces": {}, "routes": routes, "symbols": _symbols(),
+	}
+	for id: String in _shapes:
+		var town := _town(id)
+		data.provinces[id] = {"town": [_round(town.x), _round(town.y)], "polygons": _pack_all(_drawable(_shapes[id]))}
+	var file := FileAccess.open(OUT_PATH, FileAccess.WRITE)
+	file.store_string(JSON.stringify(data, "", false))
+	file.close()
+	print("zapisano ", OUT_PATH, " szlaki=", routes)
+	quit()
+
+func _world_size() -> Vector2:
+	return _project(EAST, SOUTH)
+
+func _project(lon: float, lat: float) -> Vector2:
+	return Vector2(lon - WEST, (NORTH - lat) * LATITUDE_STRETCH) * UNITS_PER_DEGREE
+
+func _town(id: String) -> Vector2:
+	return _project(SEEDS[id][0][0], SEEDS[id][0][1])
+
+# ---------- dane źródłowe ----------
+
+func _features(file_name: String) -> Array:
+	return JSON.parse_string(FileAccess.get_file_as_string(_source.path_join(file_name + ".geojson"))).features
+
+func _points(ring: Array) -> PackedVector2Array:
+	var out := PackedVector2Array()
+	for c: Array in ring:
+		var v := _project(c[0], c[1])
+		if out.is_empty() or out[-1].distance_to(v) > 1.0:
+			out.append(v)
+	return out
+
+func _frame() -> PackedVector2Array:
+	var s := _world_size()
+	const M := 20.0
+	return PackedVector2Array([Vector2(-M, -M), Vector2(s.x + M, -M), s + Vector2(M, M), Vector2(-M, s.y + M)])
+
+# Zwraca [zewnętrzne, dziury].
+func _load_polygons(file_name: String, feature_class := "") -> Array:
+	var outer: Array[PackedVector2Array] = []
+	var holes: Array[PackedVector2Array] = []
+	for f: Dictionary in _features(file_name):
+		var kind := str(f.properties.get("FEATURECLA", f.properties.get("featurecla", ""))).to_lower()
+		if f.geometry == null or (feature_class != "" and kind != feature_class):
+			continue
+		var groups: Array = [f.geometry.coordinates] if f.geometry.type == "Polygon" else f.geometry.coordinates
+		for rings: Array in groups:
+			for i in rings.size():
+				var ring := _points(rings[i])
+				if ring.size() < 4:
+					continue
+				for c in Geometry2D.intersect_polygons(ring, _frame()):
+					if _area(c) > 3.0:
+						(outer if i == 0 else holes).append(c)
+	return [outer, holes]
+
+func _load_terrain() -> void:
+	var land := _load_polygons(LAND)
+	_land.assign(land[0])
+	_lakes.assign(land[1])	# Morze Kaspijskie jest dziurą w lądzie
+	_lakes.append_array(_load_polygons(LAKES)[0])
+	_mountains.assign(_load_polygons(REGIONS, "range/mtn")[0])
+	_deserts.assign(_load_polygons(REGIONS, "desert")[0])
+
+func _desert_land() -> Array[PackedVector2Array]:
+	var out: Array[PackedVector2Array] = []
+	for d in _deserts:
+		for l in _land:
+			out.append_array(_solid(Geometry2D.intersect_polygons(d, l)))
+	return out
+
+func _load_lines() -> Array[PackedVector2Array]:
+	var out: Array[PackedVector2Array] = []
+	for f: Dictionary in _features(RIVERS):
+		if f.geometry == null:
+			continue
+		var groups: Array = [f.geometry.coordinates] if f.geometry.type == "LineString" else f.geometry.coordinates
+		for line: Array in groups:
+			for c in Geometry2D.intersect_polyline_with_polygon(_points(line), _frame()):
+				if c.size() > 1:
+					out.append(c)
+	return out
+
+# ---------- prowincje ----------
+
+func _build_shapes() -> void:
+	var seeds: Array = []	# [id, punkt]
+	for id: String in SEEDS:
+		for s: Array in SEEDS[id]:
+			seeds.append([id, _project(s[0], s[1])])
+	var scraps: Array[PackedVector2Array] = []
+	for id: String in SEEDS:
+		var parts: Array[PackedVector2Array] = []
+		for s: Array in seeds:
+			if s[0] == id:
+				parts.append(_warped(_cell(s[1], id, seeds)))
+		var merged := _merge(parts)
+		var shapes: Array[PackedVector2Array] = []
+		for m in merged:
+			for l in _land:
+				for c in _dry(_solid(_clip_to_world(Geometry2D.intersect_polygons(m, l))), id):
+					if seeds.any(func(s: Array) -> bool: return s[0] == id and Geometry2D.is_point_in_polygon(s[1], c)):
+						shapes.append(c)
+					else:
+						scraps.append(c)
+		_shapes[id] = shapes
+	for scrap in scraps:
+		_give_to_neighbor(scrap)
+
+# Bez dużych jezior i bez ziem, które zajęły już wcześniejsze prowincje: nic nie nachodzi na siebie.
+func _dry(polygons: Array[PackedVector2Array], id: String) -> Array[PackedVector2Array]:
+	var cutters := _lakes.filter(func(l: PackedVector2Array) -> bool: return _area(l) > SEA_LAKE_AREA)
+	for other: String in _shapes:
+		if other != id:
+			cutters.append_array(_shapes[other])
+	var out := polygons
+	for cutter: PackedVector2Array in cutters:
+		var rest: Array[PackedVector2Array] = []
+		for p in out:
+			rest.append_array(_solid(Geometry2D.clip_polygons(p, cutter)))
+		out = rest
+	return out
+
+# Skrawek lądu odcięty od punktów swojej prowincji dostaje ten, z kim ma najdłuższą granicę. Wyspy zostają niczyje.
+func _give_to_neighbor(scrap: PackedVector2Array) -> void:
+	var best := ""
+	var best_shared := TOUCH_MIN_AREA
+	for id: String in _shapes:
+		var shared := _shared_area([scrap], _shapes[id], TOUCH_GROW)
+		if shared > best_shared:
+			best = id
+			best_shared = shared
+	if best != "":
+		var parts: Array[PackedVector2Array] = _shapes[best].duplicate()
+		parts.append(scrap)
+		_shapes[best] = _merge(parts)
+
+# Komórka Woronoja punktu względem punktów innych prowincji.
+func _cell(at: Vector2, id: String, seeds: Array) -> PackedVector2Array:
+	var poly := PackedVector2Array()
+	for i in 48:
+		poly.append(at + Vector2.from_angle(TAU * i / 48.0) * MAX_REACH)
+	const FAR := 4000.0
+	for s: Array in seeds:
+		if s[0] == id:
+			continue
+		var mid: Vector2 = (at + s[1]) * 0.5
+		var d: Vector2 = (s[1] - at).normalized()
+		var n := d.orthogonal()
+		var half := PackedVector2Array([mid + n * FAR, mid - n * FAR, mid - n * FAR - d * FAR, mid + n * FAR - d * FAR])
+		var cut := Geometry2D.intersect_polygons(poly, half)
+		if not cut.is_empty():
+			poly = cut[0]
+	return poly
+
+# Falowanie zależy tylko od miejsca, więc wspólna granica obu prowincji wygina się tak samo.
+func _warped(poly: PackedVector2Array) -> PackedVector2Array:
+	var out := PackedVector2Array()
+	for i in poly.size():
+		var a := poly[i]
+		var b := poly[(i + 1) % poly.size()]
+		var steps := maxi(1, int(a.distance_to(b) / 4.0))
+		for k in steps:
+			var v := a.lerp(b, float(k) / steps)
+			var q := v / UNITS_PER_DEGREE
+			out.append(v + Vector2(_warp.get_noise_2d(q.x, q.y), _warp.get_noise_2d(q.x + 50, q.y - 90)) * WARP)
+	return out
+
+func _merge(parts: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
+	const JOIN := 0.4	# zakładka, żeby sklejone komórki nie zostawiły szpar
+	var pieces: Array[PackedVector2Array] = []	# pofalowana komórka może przecinać samą siebie i dać kilka kawałków
+	for p in parts:
+		pieces.append_array(_solid(Geometry2D.offset_polygon(p, JOIN)))
+	var out: Array[PackedVector2Array] = []
+	for piece in pieces:
+		var current := piece
+		var rest: Array[PackedVector2Array] = []
+		for o in out:
+			var m := _solid(Geometry2D.merge_polygons(current, o))
+			if m.size() == 1:
+				current = m[0]
+			else:
+				rest.append(o)
+		rest.append(current)
+		out = rest
+	var shrunk: Array[PackedVector2Array] = []
+	for o in out:
+		shrunk.append_array(_solid(Geometry2D.offset_polygon(o, -JOIN)))
+	return shrunk
+
+# Sąsiedzi bez wspólnej granicy dostają szlak. Styk bez sąsiedztwa w zasadach to błąd danych albo punktów.
+func _routes() -> Array:
+	var routes: Array = []
+	var ids: Array = _shapes.keys()
+	for i in ids.size():
+		for j in range(i + 1, ids.size()):
+			var touching := _near(_shapes[ids[i]], _shapes[ids[j]], TOUCH_GROW)
+			var neighbors := _graph.are_neighbors(ids[i], ids[j])
+			if neighbors and not touching:
+				routes.append([ids[i], ids[j]])
+			elif touching and not neighbors:
+				push_error("%s i %s stykają się na mapie, ale nie sąsiadują w zasadach" % [ids[i], ids[j]])
+	return routes
+
+func _near(a: Array, b: Array, grow: float) -> bool:
+	return _shared_area(a, b, grow) > TOUCH_MIN_AREA
+
+func _shared_area(a: Array, b: Array, grow: float) -> float:
+	var shared := 0.0
+	for p: PackedVector2Array in a:
+		for g in Geometry2D.offset_polygon(p, grow):
+			for q: PackedVector2Array in b:
+				for c in Geometry2D.intersect_polygons(g, q):
+					shared += _area(c)
+	return shared
+
+# ---------- symbole ----------
+
+func _symbols() -> Dictionary:
+	var out := {}
+	for set_name: String in SYMBOL_SETS:
+		var step: float = SYMBOL_SETS[set_name][0]
+		var scale: float = SYMBOL_SETS[set_name][1]
+		var kinds := {}
+		var y := 0.0
+		while y < _world_size().y:
+			var x := 0.0
+			while x < _world_size().x:
+				var at := Vector2(x, y) + Vector2(_rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.4, 0.4)) * step
+				x += step
+				var kind := _symbol_at(at, set_name)
+				if kind != "":
+					_put(kinds, kind, at, scale * _rng.randf_range(0.8, 1.2) * (1.25 if kind.begins_with("mountain") else 1.0))
+			y += step * 0.72
+		for id: String in SEEDS:
+			_put_terrain_near_town(kinds, id, scale)
+		for kind: String in kinds:	# bliższe (niższe) zasłaniają dalsze
+			kinds[kind].sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
+			var flat: Array = []
+			for s: Array in kinds[kind]:
+				flat.append_array(s)
+			kinds[kind] = flat
+		out[set_name] = kinds
+	return out
+
+func _put(kinds: Dictionary, kind: String, at: Vector2, scale: float) -> void:
+	kinds.get_or_add(kind, []).append([_round(at.x), _round(at.y), snappedf(scale, 0.01)])
+
+func _symbol_at(at: Vector2, set_name: String) -> String:
+	for id: String in SEEDS:
+		var d := (at - _town(id)).abs()
+		if d.x < 17.0 and d.y < 12.0:
+			return ""
+	if set_name == "near" and not _is_near_provinces(at):
+		return ""
+	if not _inside(_land, at) or _inside(_lakes, at):
+		return ""
+	var lat := NORTH - at.y / (UNITS_PER_DEGREE * LATITUDE_STRETCH)
+	var roll := _rng.randf()
+	if _inside(_mountains, at):
+		return "mountain_snow" if lat > 36.5 else "mountain"
+	if _inside(_deserts, at) or (lat < 31.0 and lat > 16.0):
+		return "dune" if roll < 0.42 else ("palm" if roll < 0.46 else "")
+	if lat > 45.5:
+		if roll > 0.8:
+			return ""
+		return "pine" if lat > 52.0 or roll < 0.24 else "tree"
+	if lat > 34.0:
+		return "cypress" if roll < 0.13 else ("tree" if roll < 0.32 else "")
+	return "palm" if roll < 0.25 else ""
+
+# Gęsty zestaw tylko tam, gdzie gracz przybliża mapę.
+func _is_near_provinces(at: Vector2) -> bool:
+	for id: String in SEEDS:
+		for s: Array in SEEDS[id]:
+			if at.distance_to(_project(s[0], s[1])) < MAX_REACH * 1.35:
+				return true
+	return false
+
+func _put_terrain_near_town(kinds: Dictionary, id: String, scale: float) -> void:
+	var kind: String = TERRAIN_KIND[_graph.get_province(id).terrain]
+	var town := _town(id)
+	var placed := 0
+	for ring in [19.0, 24.0, 30.0, 38.0, 48.0]:
+		for i in 14:
+			var at := town + Vector2.from_angle(TAU * i / 14.0 + 0.2) * Vector2(ring, ring * 0.72)
+			var on_land := _inside(_land, at) and not _inside(_lakes, at)
+			if placed < (2 if kind == "boat" else 5) and on_land == (kind != "boat"):
+				_put(kinds, kind, at, scale * (1.3 if kind == "mountain" else 1.1))
+				placed += 1
+
+# ---------- geometria ----------
+
+func _inside(list: Array[PackedVector2Array], at: Vector2) -> bool:
+	for p in list:
+		if Geometry2D.is_point_in_polygon(at, p):
+			return true
+	return false
+
+func _clip_to_world(polygons: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
+	var s := _world_size()
+	var world := PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)])
+	var out: Array[PackedVector2Array] = []
+	for p in polygons:
+		if not Geometry2D.is_polygon_clockwise(p):
+			out.append_array(Geometry2D.intersect_polygons(p, world))
+	return out
+
+func _solid(polygons: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
+	return polygons.filter(func(p: PackedVector2Array) -> bool:
+		return not Geometry2D.is_polygon_clockwise(p) and _area(p) > 3.0)
+
+func _area(p: PackedVector2Array) -> float:
+	var sum := 0.0
+	for i in p.size():
+		sum += p[i].cross(p[(i + 1) % p.size()])
+	return absf(sum) * 0.5
+
+func _round(v: float) -> float:
+	return snappedf(v, 0.1)
+
+# Obrys, który dotyka sam siebie, nie da się wypełnić kolorem. Zwężenie i rozszerzenie rozcina go w tym miejscu.
+func _drawable(polygons: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
+	var out: Array[PackedVector2Array] = []
+	for p in polygons:
+		var pieces: Array[PackedVector2Array] = [p]
+		for by: float in [0.3, 0.6, 1.0]:
+			if pieces.all(_can_fill):
+				break
+			pieces = []
+			for inner in Geometry2D.offset_polygon(p, -by):
+				pieces.append_array(_solid(Geometry2D.offset_polygon(inner, by)))
+		if not pieces.all(_can_fill):
+			push_error("Kształtu przy %s nie da się wypełnić" % p[0])
+		out.append_array(pieces)
+	return out
+
+func _can_fill(polygon: PackedVector2Array) -> bool:
+	var rounded := PackedVector2Array()
+	for v in polygon:
+		rounded.append(Vector2(_round(v.x), _round(v.y)))
+	return not Geometry2D.triangulate_polygon(rounded).is_empty()
+
+func _pack_all(list: Array) -> Array:
+	return list.map(func(p: PackedVector2Array) -> Array:
+		var flat: Array = []
+		for v in p:
+			flat.append(_round(v.x))
+			flat.append(_round(v.y))
+		return flat)
diff --git a/tools/map/generate_map_geometry.gd.uid b/tools/map/generate_map_geometry.gd.uid
new file mode 100644
index 0000000..13c62f2
--- /dev/null
+++ b/tools/map/generate_map_geometry.gd.uid
@@ -0,0 +1 @@
+uid://cwb6hcw6ftxi6
````

- [ ] **Step 4: Pobierz dane i wygeneruj plik.** Danych źródłowych nie dodawaj do repo.

```bash
mkdir -p /tmp/map-style/src
for n in ne_50m_land ne_50m_lakes ne_50m_rivers_lake_centerlines ne_10m_geography_regions_polys; do [ -s /tmp/map-style/src/$n.geojson ] || curl -sfL -o /tmp/map-style/src/$n.geojson https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson/$n.geojson; done
godot --headless --path . --import
godot --headless --path . -s res://tools/map/generate_map_geometry.gd -- /tmp/map-style/src
shasum data/map_geometry.json
```

Expected: około 10 s, `szlaki=[["rzym", "karthago"], ["abisynia", "jemen"]]`, żadnego `ERROR`. Suma: `ddeca4a10c439c15476e22bf7733f078467235b2`. Inna suma przy braku błędów oznacza, że Natural Earth zmieniło dane; wtedy rozstrzyga test z kroku 5.

- [ ] **Step 5:** PLIK `tests/ui/test_map_geometry.gd` — PASS, 7 testów.
- [ ] **Step 6:** TEST — PASS, 95 skryptów, 1462 testy. Commit `feat: kształty prowincji z danych geograficznych (spec 24a)`.

## Chunk 2: Rysowanie i widok

### Task 3: Symbole i teren

**Files:**
- Create: `scripts/ui/map/MapSymbols.gd`, `scripts/ui/map/MapTerrainLayer.gd`
- Test: `tests/ui/test_map_geometry.gd`

- [ ] **Step 1: Test**

````diff
diff --git a/tests/ui/test_map_geometry.gd b/tests/ui/test_map_geometry.gd
index 3b20fb9..e319263 100644
--- a/tests/ui/test_map_geometry.gd
+++ b/tests/ui/test_map_geometry.gd
@@ -74,6 +74,14 @@ func test_provinces_do_not_overlap() -> void:
 						common += _area(c)
 			assert_lt(common, 20.0, "%s – %s" % [ids[i], ids[j]])
 
+func test_terrain_symbols_exist_for_every_kind() -> void:
+	for set_name: String in ["far", "near"]:
+		for kind: String in MapGeometry.shared().symbols[set_name]:
+			var multimesh := MapSymbols.multimesh(set_name, kind)
+			assert_gt(multimesh.instance_count, 0, kind)
+			assert_eq(multimesh.instance_count * 3, MapGeometry.shared().symbols[set_name][kind].size(), kind)
+			assert_gt(multimesh.mesh.get_surface_count(), 0, kind)
+
 func test_stripes_and_insets_stay_inside_the_province() -> void:
 	for id: String in ["lewant", "konstantynopol"]:
 		var geometry := MapGeometry.shared()
````

- [ ] **Step 2:** PLIK `tests/ui/test_map_geometry.gd` — FAIL: brak `MapSymbols`.
- [ ] **Step 3: Kod**

````diff
diff --git a/scripts/ui/map/MapSymbols.gd b/scripts/ui/map/MapSymbols.gd
new file mode 100644
index 0000000..6147834
--- /dev/null
+++ b/scripts/ui/map/MapSymbols.gd
@@ -0,0 +1,117 @@
+class_name MapSymbols
+extends RefCounted
+
+# Rysunki terenu jako siatki: każdy rodzaj powstaje raz, a mapa powiela go przez MultiMesh.
+# Jednostka to piksel przy skali 1; środek symbolu leży w (0, 0), a podstawa około y = 6.
+
+const INK := Color("3b2c1c")
+
+static var _multimeshes: Dictionary = {}	# "zestaw/rodzaj" → MultiMesh
+
+static func multimesh(set_name: String, kind: String) -> MultiMesh:
+	var key := set_name + "/" + kind
+	if not _multimeshes.has(key):
+		var flat: Array = MapGeometry.shared().symbols[set_name][kind]
+		var mm := MultiMesh.new()
+		mm.mesh = _mesh(kind)
+		mm.instance_count = flat.size() / 3
+		for i in mm.instance_count:
+			var s: float = flat[i * 3 + 2]
+			mm.set_instance_transform_2d(i, Transform2D(0.0, Vector2(s, s), 0.0, Vector2(flat[i * 3], flat[i * 3 + 1])))
+		_multimeshes[key] = mm
+	return _multimeshes[key]
+
+static func _mesh(kind: String) -> ArrayMesh:
+	var p := _Pen.new()
+	match kind:
+		"mountain", "mountain_snow":
+			p.shape([-13, 6, -6, -5, -2, -13, 3, -7, 13, 6], Color("cdb98c"))
+			p.fill([-2, -13, 3, -7, 13, 6, 2, 6, 0, -3], Color("94805a"))
+			if kind == "mountain_snow":
+				p.shape([-5, -7, -2, -13, 2.4, -7.6, 0, -6, -2, -8], Color("f6f1e2"), 0.7)
+			p.line([-13, 6, -6, -5, -2, -13, 3, -7, 13, 6], INK, 1.1)
+		"tree":
+			p.line([0, 6, 0, -1], INK, 1.3)
+			p.disc(Vector2(0, -5), 5.2, Color("7f9150"))
+			p.fill_disc(Vector2(1.6, -3.6), 3.0, Color("627440"))
+		"pine":
+			p.line([0, 6, 0, 0], INK, 1.3)
+			p.shape([-5, 2, 0, -13, 5, 2], Color("5f7a4a"))
+		"cypress":
+			p.line([0, 6, 0, 1], INK, 1.3)
+			p.shape([-2.6, 2, -2, -6, 0, -12, 2, -6, 2.6, 2], Color("64784a"))
+		"palm":
+			p.line([0, 6, 1, -6], Color("7a5a34"), 1.7)
+			for tip: Vector2 in [Vector2(-7, -5), Vector2(-5, -11), Vector2(1, -13), Vector2(7, -11), Vector2(8, -5)]:
+				p.line([1, -7, tip.x, tip.y], Color("5f7a3c"), 1.8)
+		"dune":
+			p.arc(Vector2.ZERO, 9.0, PI * 1.12, PI * 1.75, Color("a37c45"), 1.4)
+			p.arc(Vector2(9, 2), 7.0, PI * 1.15, PI * 1.85, Color("a37c45"), 1.2)
+		"field":
+			for i in 3:
+				p.line([-10, -1 + i * 3.4, 10, -1 + i * 3.4], Color("a37c45"), 1.2)
+				for k in 5:
+					p.line([-9 + k * 4.4, -1 + i * 3.4, -8 + k * 4.4, -5 + i * 3.4], Color("c79a34"), 1.3)
+		"boat":
+			p.shape([-11, 0, 11, 0, 7, 5, -7, 5], Color("8a6236"))
+			p.line([0, 0, 0, -15], INK, 1.2)
+			p.shape([1, -14, 10, -7, 1, -3], Color("f0e4c4"))
+	return p.finish()
+
+# Zbiera trójkąty z kolorami wierzchołków.
+class _Pen:
+	var _points := PackedVector2Array()
+	var _colors := PackedColorArray()
+
+	func shape(flat: Array, color: Color, width := 1.1) -> void:
+		fill(flat, color)
+		line(flat + [flat[0], flat[1]], MapSymbols.INK, width)
+
+	func fill(flat: Array, color: Color) -> void:
+		var points := _unpack(flat)
+		for i in Geometry2D.triangulate_polygon(points):
+			_add(points[i], color)
+
+	func line(flat: Array, color: Color, width: float) -> void:
+		var points := _unpack(flat)
+		for i in points.size() - 1:
+			var side := (points[i + 1] - points[i]).normalized().orthogonal() * width * 0.5
+			for v: Vector2 in [points[i] + side, points[i] - side, points[i + 1] + side,
+					points[i + 1] + side, points[i] - side, points[i + 1] - side]:
+				_add(v, color)
+
+	func arc(center: Vector2, radius: float, from: float, to: float, color: Color, width: float) -> void:
+		var flat: Array = []
+		for i in 9:
+			var v := center + Vector2.from_angle(lerpf(from, to, i / 8.0)) * radius
+			flat.append_array([v.x, v.y])
+		line(flat, color, width)
+
+	func disc(center: Vector2, radius: float, color: Color) -> void:
+		fill_disc(center, radius + 0.8, MapSymbols.INK)
+		fill_disc(center, radius, color)
+
+	func fill_disc(center: Vector2, radius: float, color: Color) -> void:
+		for i in 12:
+			_add(center, color)
+			_add(center + Vector2.from_angle(TAU * i / 12.0) * radius, color)
+			_add(center + Vector2.from_angle(TAU * (i + 1) / 12.0) * radius, color)
+
+	func finish() -> ArrayMesh:
+		var arrays := []
+		arrays.resize(Mesh.ARRAY_MAX)
+		arrays[Mesh.ARRAY_VERTEX] = _points
+		arrays[Mesh.ARRAY_COLOR] = _colors
+		var mesh := ArrayMesh.new()
+		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
+		return mesh
+
+	func _add(v: Vector2, color: Color) -> void:
+		_points.append(v)
+		_colors.append(color)
+
+	func _unpack(flat: Array) -> PackedVector2Array:
+		var out := PackedVector2Array()
+		for i in range(0, flat.size(), 2):
+			out.append(Vector2(flat[i], flat[i + 1]))
+		return out
diff --git a/scripts/ui/map/MapSymbols.gd.uid b/scripts/ui/map/MapSymbols.gd.uid
new file mode 100644
index 0000000..f7aea8e
--- /dev/null
+++ b/scripts/ui/map/MapSymbols.gd.uid
@@ -0,0 +1 @@
+uid://dcvpbxya6r8lp
diff --git a/scripts/ui/map/MapTerrainLayer.gd b/scripts/ui/map/MapTerrainLayer.gd
new file mode 100644
index 0000000..1fda68b
--- /dev/null
+++ b/scripts/ui/map/MapTerrainLayer.gd
@@ -0,0 +1,54 @@
+class_name MapTerrainLayer
+extends Node2D
+
+# Nieruchome warstwy mapy. Każda instancja rysuje jedną część (part), bo między nie wchodzą kolory prowincji.
+
+const SEA := Color("a3b7ae")
+const PAPER := Color("e6d6ab")
+const SAND := Color(0.89, 0.72, 0.42, 0.35)
+const WATER_INK := Color("5b7f83")
+const FOAM := Color(0.93, 0.92, 0.80)
+
+@export_enum("ground", "water", "coast") var part: String = "ground"
+
+var line_scale: float = 1.0:	# odwrotność przybliżenia: linie mają stałą grubość na ekranie
+	set(value):
+		if not is_equal_approx(line_scale, value):
+			line_scale = value
+			queue_redraw()
+
+func _draw() -> void:
+	var geometry := MapGeometry.shared()
+	match part:
+		"ground":
+			draw_rect(Rect2(Vector2.ZERO, geometry.size), SEA)
+			for ring: Vector2 in [Vector2(15, 0.16), Vector2(10, 0.19), Vector2(5, 0.26)]:	# grubość, krycie
+				for polygon in geometry.land:
+					_outline(polygon, Color(FOAM, ring.y), ring.x)
+			for polygon in geometry.land:
+				draw_colored_polygon(polygon, PAPER)
+			for polygon in geometry.deserts:
+				draw_colored_polygon(polygon, SAND)
+		"water":
+			for river in geometry.rivers:
+				draw_polyline(river, WATER_INK, 1.6 * line_scale)
+			for polygon in geometry.lakes:
+				draw_colored_polygon(polygon, SEA)
+				_outline(polygon, MapSymbols.INK, 1.1 * line_scale)
+		"coast":
+			for polygon in geometry.land:
+				_outline(polygon, MapSymbols.INK, 1.6 * line_scale)
+			for pair: Array in geometry.routes:
+				_route(geometry.town(pair[0]), geometry.town(pair[1]))
+
+func _outline(polygon: PackedVector2Array, color: Color, width: float) -> void:
+	var ring := polygon.duplicate()
+	ring.append(polygon[0])
+	draw_polyline(ring, color, width)
+
+func _route(from: Vector2, to: Vector2) -> void:
+	var bend := (from + to) * 0.5 + (to - from).orthogonal() * 0.12
+	var steps := int(from.distance_to(to) / (6.0 * line_scale))	# odstęp stały na ekranie, inaczej z daleka kropki się zlewają
+	for i in range(2, steps - 1):
+		var t := float(i) / steps
+		draw_circle(from.lerp(bend, t).lerp(bend.lerp(to, t), t), 1.5 * line_scale, Color(MapSymbols.INK, 0.75))
diff --git a/scripts/ui/map/MapTerrainLayer.gd.uid b/scripts/ui/map/MapTerrainLayer.gd.uid
new file mode 100644
index 0000000..efb9af0
--- /dev/null
+++ b/scripts/ui/map/MapTerrainLayer.gd.uid
@@ -0,0 +1 @@
+uid://70738mras8do
````

- [ ] **Step 4:** `godot --headless --path . --import`, potem TEST — PASS, 95 skryptów, 1463 testy. Commit `feat: rysunki terenu na mapie (spec 24a)`.

### Task 4: Nowy widok mapy i wysuwany panel

`ProvinceNode`, `MapView` i `MapTab` zależą od siebie, więc wchodzą razem. Kafelki, linie połączeń i ich stałe znikają.

**Files:**
- Create: `scripts/ui/map/MapProvinceLayer.gd`
- Modify: `scripts/ui/map/MapView.gd`, `ProvinceNode.gd`, `MapTab.gd`, ich sceny w `scenes/ui/map/`, `scripts/ui/UIConstants.gd`, `ProvinceActions.gd` i `ProvinceDetailPanel.gd` (blokada dwukliku po otwarciu panelu), `project.godot` (wygładzanie krawędzi 2D)
- Test: `tests/ui/test_map_view.gd`, `test_map_layout.gd`, `test_province_node.gd`, `test_defense_actions.gd`, `test_map_integration.gd`, `test_province_war_actions.gd`

- [ ] **Step 1: Kod**

````diff
diff --git a/project.godot b/project.godot
index 08ee67a..f73b291 100644
--- a/project.godot
+++ b/project.godot
@@ -39,3 +39,7 @@ theme/custom="res://assets/ui/manuscript_theme.tres"
 [editor_plugins]
 
 enabled=PackedStringArray("res://addons/gut/plugin.cfg")
+
+[rendering]
+
+anti_aliasing/quality/msaa_2d=2
diff --git a/scenes/ui/map/MapTab.tscn b/scenes/ui/map/MapTab.tscn
index e044c44..bbe22e7 100644
--- a/scenes/ui/map/MapTab.tscn
+++ b/scenes/ui/map/MapTab.tscn
@@ -4,16 +4,31 @@
 [ext_resource type="PackedScene" path="res://scenes/ui/map/MapView.tscn" id="2"]
 [ext_resource type="PackedScene" path="res://scenes/ui/map/ProvinceDetailPanel.tscn" id="3"]
 
-[node name="MapTab" type="HBoxContainer"]
+[node name="MapTab" type="Control"]
 script = ExtResource("1")
 anchor_right = 1.0
 anchor_bottom = 1.0
 
 [node name="MapView" parent="." instance=ExtResource("2")]
 unique_name_in_owner = true
-size_flags_horizontal = 3
-size_flags_vertical = 3
 
 [node name="DetailPanel" parent="." instance=ExtResource("3")]
 unique_name_in_owner = true
-custom_minimum_size = Vector2(280, 0)
+layout_mode = 1
+anchor_left = 1.0
+anchor_right = 1.0
+anchor_bottom = 1.0
+offset_left = -330.0
+
+[node name="CloseButton" type="Button" parent="."]
+unique_name_in_owner = true
+visible = false
+layout_mode = 1
+anchor_left = 1.0
+anchor_right = 1.0
+offset_left = -376.0
+offset_top = 8.0
+offset_right = -336.0
+offset_bottom = 48.0
+tooltip_text = "Zamknij panel (Esc)"
+text = "×"
diff --git a/scenes/ui/map/MapView.tscn b/scenes/ui/map/MapView.tscn
index 53ca5fc..95ba05e 100644
--- a/scenes/ui/map/MapView.tscn
+++ b/scenes/ui/map/MapView.tscn
@@ -1,33 +1,103 @@
-[gd_scene load_steps=3 format=3]
+[gd_scene load_steps=8 format=3]
 
 [ext_resource type="Script" path="res://scripts/ui/map/MapView.gd" id="1"]
+[ext_resource type="Script" path="res://scripts/ui/map/MapTerrainLayer.gd" id="2"]
+[ext_resource type="Script" path="res://scripts/ui/map/MapProvinceLayer.gd" id="3"]
 
-[ext_resource type="Script" path="res://scripts/ui/ManuscriptBackdrop.gd" id="backdrop"]
+[sub_resource type="FastNoiseLite" id="noise"]
+frequency = 0.012
+fractal_octaves = 5
+
+[sub_resource type="Gradient" id="stain"]
+colors = PackedColorArray(0.35, 0.22, 0.08, 0, 0.35, 0.22, 0.08, 0.26)
+
+[sub_resource type="NoiseTexture2D" id="paper"]
+width = 512
+height = 256
+seamless = true
+noise = SubResource("noise")
+color_ramp = SubResource("stain")
 
 [node name="MapView" type="Control"]
 script = ExtResource("1")
 anchor_right = 1.0
 anchor_bottom = 1.0
+clip_contents = true
+focus_mode = 2
 
-[node name="Backdrop" type="Control" parent="."]
-anchor_right = 1.0
-anchor_bottom = 1.0
+[node name="MapContent" type="Control" parent="."]
+unique_name_in_owner = true
 mouse_filter = 2
-script = ExtResource("backdrop")
-parchment = true
 
-[node name="MapContent" type="Control" parent="."]
+[node name="Ground" type="Node2D" parent="MapContent"]
+script = ExtResource("2")
+
+[node name="Fill" type="Node2D" parent="MapContent"]
 unique_name_in_owner = true
-mouse_filter = 1
+script = ExtResource("3")
 
-[node name="EdgesLayer" type="Control" parent="MapContent"]
+[node name="Water" type="Node2D" parent="MapContent"]
 unique_name_in_owner = true
-anchor_right = 1.0
-anchor_bottom = 1.0
+script = ExtResource("2")
+part = "water"
+
+[node name="Marks" type="Node2D" parent="MapContent"]
+unique_name_in_owner = true
+script = ExtResource("3")
+part = "marks"
+
+[node name="Alert" type="Node2D" parent="MapContent"]
+unique_name_in_owner = true
+script = ExtResource("3")
+part = "alert"
+
+[node name="Coast" type="Node2D" parent="MapContent"]
+unique_name_in_owner = true
+script = ExtResource("2")
+part = "coast"
+
+[node name="FarSymbols" type="Node2D" parent="MapContent"]
+unique_name_in_owner = true
+
+[node name="NearSymbols" type="Node2D" parent="MapContent"]
+unique_name_in_owner = true
+
+[node name="Paper" type="TextureRect" parent="MapContent"]
+offset_right = 2480.0
+offset_bottom = 1192.0
 mouse_filter = 2
+texture = SubResource("paper")
+expand_mode = 1
 
 [node name="NodesLayer" type="Control" parent="MapContent"]
 unique_name_in_owner = true
-anchor_right = 1.0
+mouse_filter = 2
+
+[node name="Controls" type="HBoxContainer" parent="."]
+layout_mode = 1
+anchor_top = 1.0
 anchor_bottom = 1.0
-mouse_filter = 1
+offset_left = 12.0
+offset_top = -52.0
+offset_bottom = -12.0
+theme_override_constants/separation = 6
+
+[node name="ZoomInButton" type="Button" parent="Controls"]
+unique_name_in_owner = true
+custom_minimum_size = Vector2(40, 40)
+tooltip_text = "Przybliż"
+text = "+"
+
+[node name="ZoomOutButton" type="Button" parent="Controls"]
+unique_name_in_owner = true
+custom_minimum_size = Vector2(40, 40)
+tooltip_text = "Oddal"
+text = "−"
+
+[node name="WholeMapButton" type="Button" parent="Controls"]
+unique_name_in_owner = true
+text = "Cała mapa"
+
+[node name="HomeButton" type="Button" parent="Controls"]
+unique_name_in_owner = true
+text = "Moje ziemie"
diff --git a/scenes/ui/map/ProvinceNode.tscn b/scenes/ui/map/ProvinceNode.tscn
index b74936f..e1a9bad 100644
--- a/scenes/ui/map/ProvinceNode.tscn
+++ b/scenes/ui/map/ProvinceNode.tscn
@@ -4,28 +4,26 @@
 
 [node name="ProvinceNode" type="Control"]
 script = ExtResource("1")
-
-[node name="Polygon" type="Polygon2D" parent="."]
-unique_name_in_owner = true
-
-[node name="Outline" type="Line2D" parent="."]
-unique_name_in_owner = true
+custom_minimum_size = Vector2(112, 48)
+mouse_filter = 2
 
 [node name="NameLabel" type="Label" parent="."]
 unique_name_in_owner = true
-offset_right = 60.0
-offset_bottom = 40.0
+offset_left = -20.0
+offset_top = 28.0
+offset_right = 132.0
+offset_bottom = 48.0
+mouse_filter = 2
+theme_override_colors/font_color = Color(0.231, 0.173, 0.11, 1)
+theme_override_colors/font_outline_color = Color(0.953, 0.91, 0.784, 1)
+theme_override_constants/outline_size = 6
+theme_override_font_sizes/font_size = 14
 horizontal_alignment = 1
 vertical_alignment = 1
-text = "?"
-theme_type_variation = &"MapLabel"
-autowrap_mode = 3
-clip_text = true
-mouse_filter = 2
 
 [node name="ClickArea" type="Button" parent="."]
 unique_name_in_owner = true
-offset_right = 60.0
-offset_bottom = 40.0
+offset_right = 112.0
+offset_bottom = 48.0
+mouse_filter = 2
 flat = true
-theme_type_variation = &"OverlayButton"
diff --git a/scripts/ui/UIConstants.gd b/scripts/ui/UIConstants.gd
index e22f81b..a07ed53 100644
--- a/scripts/ui/UIConstants.gd
+++ b/scripts/ui/UIConstants.gd
@@ -34,13 +34,33 @@ const RELIGION_COLORS: Dictionary = {
 const RELIGION_COLOR_DEFAULT: Color = Color(0.3, 0.3, 0.3)
 
 # Mapa: rozmiary i kolory węzłów
-const MAP_NODE_SIZE: Vector2 = Vector2(112, 44)
-const MAP_NODE_OUTLINE_SELECTED: Color = Color(1.0, 1.0, 1.0)
-const MAP_NODE_OUTLINE_DEFAULT: Color = Color("c3a576")
-const MAP_NODE_OUTLINE_WIDTH_SELECTED: float = 3.0
-const MAP_NODE_OUTLINE_WIDTH_DEFAULT: float = 1.0
-const MAP_EDGE_WIDTH: float = 2.0
-const MAP_EDGE_COLOR: Color = Color("8c7957")
+const MAP_NODE_SIZE: Vector2 = Vector2(112, 48)
+
+# Kolory ziem na pergaminie: jaśniejsze niż paleta paneli i wyraźnie różne od siebie.
+const MAP_COLORS: Dictionary = {
+	"islam": Color("2f7a55"),
+	"western_christianity": Color("3a689c"),
+	"eastern_christianity": Color("7a4a86"),
+	"zoroastrianism": Color("b5522f"),
+	"coptic_christianity": Color("4f7a78"),
+	"arabian_paganism": Color("b3803a"),
+	"slavic_paganism": Color("5c8038"),
+}
+
+# Schizma ma jaśniejszy kolor rodzica, żeby dało się ją od niego odróżnić.
+static func map_color(religion_id: String) -> Color:
+	var base := base_religion(religion_id)
+	var color: Color = MAP_COLORS.get(base, religion_color(base))
+	return color if base == religion_id else color.lightened(0.3)
+
+# Id rodzica dla schizmy ("<rodzic>_<frakcja>_schizma"), inaczej to samo id.
+static func base_religion(religion_id: String) -> String:
+	if RELIGION_COLORS.has(religion_id):
+		return religion_id
+	for key: String in RELIGION_COLORS:
+		if religion_id.begins_with(key + "_"):
+			return key
+	return religion_id
 
 static func religion_color(religion_id: String) -> Color:
 	if RELIGION_COLORS.has(religion_id):
@@ -209,7 +229,6 @@ const COLOR_DANGER: Color = Color("ff9a79")
 const COLOR_RADAR_GRID: Color = Color("534b3d")
 const COLOR_RADAR_AXIS: Color = Color("887653")
 const COLOR_MODAL_DIM: Color = Color(0.03, 0.04, 0.03, 0.8)
-const MAP_CANVAS_SIZE: Vector2 = Vector2(1160, 590)
 const CARD_SIZE: Vector2 = Vector2(240, 150)
 const THEME: Theme = preload("res://assets/ui/manuscript_theme.tres")
 
diff --git a/scripts/ui/map/MapProvinceLayer.gd b/scripts/ui/map/MapProvinceLayer.gd
new file mode 100644
index 0000000..bed5a3d
--- /dev/null
+++ b/scripts/ui/map/MapProvinceLayer.gd
@@ -0,0 +1,65 @@
+class_name MapProvinceLayer
+extends Node2D
+
+# Kolory prowincji i oznaczenia stanu. „fill” leży pod rzekami, „marks” nad nimi, „alert” pulsuje osobno.
+
+@export_enum("fill", "marks", "alert") var part: String = "fill"
+
+const SELECTED_WIDTH := 5.5
+const THREAT_WIDTH := 4.5
+
+var map: MapView = null
+var line_scale: float = 1.0:
+	set(value):
+		if not is_equal_approx(line_scale, value):
+			line_scale = value
+			queue_redraw()
+
+func _draw() -> void:
+	if map == null or map.state == null:
+		return
+	var geometry := MapGeometry.shared()
+	var ids := map.province_ids()
+	match part:
+		"fill":
+			for id: String in ids:
+				_draw_fill(geometry, id)
+		"marks":	# osobne przebiegi, żeby granica sąsiada nie przecięła obwódki
+			for id: String in ids:
+				for polygon in geometry.polygons(id):
+					_outline(polygon, Color(MapSymbols.INK, 0.8), 1.2 * line_scale)
+			for id: String in ids:
+				if map.threat_level(id) == "subtle":
+					_draw_threat(geometry, id, 0.7)
+			if map.selected_id in ids:
+				for polygon in geometry.polygons(map.selected_id):
+					_outline(polygon, MapSymbols.INK, SELECTED_WIDTH * line_scale)
+					_outline(polygon, Color("fff6d8"), 3.2 * line_scale)
+		"alert":
+			for id: String in ids:
+				if map.threat_level(id) == "alert":
+					_draw_threat(geometry, id, 0.95)
+
+func _draw_fill(geometry: MapGeometry, id: String) -> void:
+	var color := UIConstants.map_color(map.owner_of(id))
+	for polygon in geometry.polygons(id):
+		draw_colored_polygon(polygon, Color(color, 0.42 if id == map.hovered_id else 0.27))
+	for ring in geometry.inset(id):
+		_outline(ring, Color(color, 0.5), MapGeometry.BAND_INSET * 2.0)
+	var occupier := map.occupier_of(id)
+	if occupier != "":
+		for line in geometry.stripes(id):
+			draw_polyline(line, Color(UIConstants.map_color(occupier), 0.72), 3.2)
+
+func _draw_threat(geometry: MapGeometry, id: String, alpha: float) -> void:
+	for ring in geometry.inset(id, threat_inset(line_scale)):
+		_outline(ring, Color(UIConstants.map_color(map.threat_of(id)), alpha), THREAT_WIDTH * line_scale)
+
+# Zagrożenie zaczyna się za obwódką wyboru, więc obie widać naraz przy każdym przybliżeniu.
+static func threat_inset(scale_: float) -> float:
+	return (SELECTED_WIDTH + THREAT_WIDTH) * 0.5 * scale_
+
+func _outline(polygon: PackedVector2Array, color: Color, width: float) -> void:
+	var ring := polygon.duplicate()
+	ring.append(polygon[0])
+	draw_polyline(ring, color, width)
diff --git a/scripts/ui/map/MapProvinceLayer.gd.uid b/scripts/ui/map/MapProvinceLayer.gd.uid
new file mode 100644
index 0000000..ef9e112
--- /dev/null
+++ b/scripts/ui/map/MapProvinceLayer.gd.uid
@@ -0,0 +1 @@
+uid://mbi7gblko71
diff --git a/scripts/ui/map/MapTab.gd b/scripts/ui/map/MapTab.gd
index b4ec564..05888b9 100644
--- a/scripts/ui/map/MapTab.gd
+++ b/scripts/ui/map/MapTab.gd
@@ -1,5 +1,5 @@
 class_name MapTab
-extends HBoxContainer
+extends Control
 
 signal navigate_to_diplomacy(religion_id: String)
 signal state_changed
@@ -9,9 +9,12 @@ var state: Node = null
 
 @onready var _map_view: MapView = %MapView
 @onready var _detail_panel: ProvinceDetailPanel = %DetailPanel
+@onready var _close_button: Button = %CloseButton
 
 func _ready() -> void:
 	_map_view.province_selected.connect(_on_province_selected)
+	_map_view.selection_cleared.connect(close_panel)
+	_close_button.pressed.connect(close_panel)
 	_detail_panel.navigate_to_diplomacy.connect(_on_navigate)
 	_detail_panel.war_declared.connect(func(_defender_id: String, _cb: String): emit_signal("state_changed"))
 	_detail_panel.province_attacked.connect(func(_province_id: String): emit_signal("state_changed"))
@@ -33,6 +36,24 @@ func refresh() -> void:
 
 func _on_province_selected(province_id: String) -> void:
 	_detail_panel.set_province(province_id)
+	_close_button.visible = true
+	_map_view.covered_right = _detail_panel.size.x
+	_map_view.reveal(province_id)
+
+func close_panel() -> void:
+	_detail_panel.clear()
+	_close_button.visible = false
+	_map_view.covered_right = 0.0
+	_map_view.set_selected_id("")
+	if _map_view.get_focus_mode_with_override() != Control.FOCUS_NONE:
+		_map_view.grab_focus()	# fokus był na × albo w panelu
+
+# Okienka MainShell wyłączają fokus pod sobą; wtedy Esc nie należy do mapy.
+func _unhandled_key_input(event: InputEvent) -> void:
+	if event.is_action_pressed("ui_cancel") and is_visible_in_tree() and _detail_panel.visible \
+			and _map_view.get_focus_mode_with_override() != Control.FOCUS_NONE:
+		close_panel()
+		get_viewport().set_input_as_handled()
 
 # Najpierw odświeżenie, żeby blokada wejścia z MainShell leżała nad nowym układem.
 func _on_province_defended(_province_id: String) -> void:
diff --git a/scripts/ui/map/MapView.gd b/scripts/ui/map/MapView.gd
index f616724..b000ef5 100644
--- a/scripts/ui/map/MapView.gd
+++ b/scripts/ui/map/MapView.gd
@@ -1,23 +1,64 @@
 class_name MapView
 extends Control
 
+# Mapa świata: warstwy w MapContent, przybliżanie i przesuwanie, wybór prowincji (spec 24a).
+# Tylko odczytuje stan gry. Odświeżenie zmienia kolory i oznaczenia, nigdy widoku.
+
 signal province_selected(province_id: String)
+signal selection_cleared
 
 const ProvinceNodeScene := preload("res://scenes/ui/map/ProvinceNode.tscn")
+const MAX_ZOOM_RATIO := 6.0		# względem widoku całej mapy
+const ZOOM_STEP := 1.25
+const WHEEL_STEP := 1.12
+const PAN_STEP := 60.0			# strzałki, w pikselach
+const DRAG_THRESHOLD := 6.0		# mniejszy ruch to nadal kliknięcie
+const NEAR_SYMBOLS_FROM := 2.0	# krotność widoku całej mapy: początek i koniec przejścia między zestawami symboli
+const NEAR_SYMBOLS_FULL := 2.9
+const HOME_MARGIN := 60.0
+const FOCUS_MARGIN := 72.0		# mieści też przycisk × obok panelu
+const TOWN_HIT := Rect2(-18, -16, 36, 30)
 
 var state: Node = null
-var _nodes: Dictionary = {}		  # id -> ProvinceNode
-var _edges: Dictionary = {}		  # "a|b" -> Line2D (a<b lexicographically)
-var _selected_id: String = ""
-var _content_bounds := Rect2()
-const MAP_PADDING := 16.0
-
-@onready var _map_content: Control = %MapContent
-@onready var _edges_layer: Control = %EdgesLayer
+var selected_id: String = ""
+var hovered_id: String = ""
+var zoom: float = 1.0
+var covered_right: float = 0.0:	# szerokość panelu, który zasłania prawy brzeg
+	set(value):
+		covered_right = value
+		if not _nodes.is_empty():
+			_apply_view()
+
+var _nodes: Dictionary = {}		# id → ProvinceNode
+var _occupiers: Dictionary = {}	# prowincja → okupant
+var _offset := Vector2.ZERO		# punkt mapy w lewym górnym rogu widoku
+var _view_owner: String = ""	# religia, dla której ustawiono widok startowy
+var _pressed_at := Vector2.INF
+var _dragging: bool = false
+var _pulse: Tween = null
+
+@onready var _content: Control = %MapContent
+@onready var _fill: MapProvinceLayer = %Fill
+@onready var _marks: MapProvinceLayer = %Marks
+@onready var _alert: MapProvinceLayer = %Alert
+@onready var _water: MapTerrainLayer = %Water
+@onready var _coast: MapTerrainLayer = %Coast
+@onready var _far_symbols: Node2D = %FarSymbols
+@onready var _near_symbols: Node2D = %NearSymbols
 @onready var _nodes_layer: Control = %NodesLayer
 
 func _ready() -> void:
-	resized.connect(_fit_map)
+	for layer: MapProvinceLayer in [_fill, _marks, _alert]:
+		layer.map = self
+	_add_symbols(_far_symbols, "far")
+	_add_symbols(_near_symbols, "near")
+	%ZoomInButton.pressed.connect(func() -> void: zoom_at(size * 0.5, ZOOM_STEP))
+	%ZoomOutButton.pressed.connect(func() -> void: zoom_at(size * 0.5, 1.0 / ZOOM_STEP))
+	%WholeMapButton.pressed.connect(show_whole_map)
+	%HomeButton.pressed.connect(show_home)
+	resized.connect(_on_resized)
+	mouse_exited.connect(_set_hovered.bind(""))
+	visibility_changed.connect(_on_visibility_changed)
 	if state != null:
 		refresh()
 
@@ -27,43 +68,38 @@ func bind_state(s: Node) -> void:
 		refresh()
 
 func refresh() -> void:
-	_clear_all()
-	if state == null:
+	if state == null or state.province_graph == null:
 		return
-	var graph: ProvinceGraph = state.province_graph
-	if graph == null:
-		return
-	for p: Province in graph.all_provinces():
-		_spawn_node(p)
-	for p: Province in graph.all_provinces():
-		for n_id: String in graph.get_neighbors(p.id):
-			_ensure_edge(p.id, n_id)
-	_update_content_bounds()
-	_fit_map()
-
-func _update_content_bounds() -> void:
-	_content_bounds = Rect2()
-	var first := true
-	for pn: ProvinceNode in _nodes.values():
-		var bounds := Rect2(pn.position, pn.size)
-		_content_bounds = bounds if first else _content_bounds.merge(bounds)
-		first = false
-	if not first:
-		_content_bounds = _content_bounds.grow(MAP_PADDING)
-
-func _fit_map() -> void:
-	if _content_bounds.size.x <= 0.0 or _content_bounds.size.y <= 0.0:
-		return
-	var fit_scale := minf(size.x / _content_bounds.size.x, size.y / _content_bounds.size.y)
-	_map_content.scale = Vector2.ONE * fit_scale
-	_map_content.position = (size - _content_bounds.size * fit_scale) * 0.5 - _content_bounds.position * fit_scale
+	_occupiers = _find_occupiers()
+	for p: Province in state.province_graph.all_provinces():
+		if not MapGeometry.shared().has_province(p.id):
+			continue	# prowincje z testów nie mają kształtu
+		if not _nodes.has(p.id):
+			_spawn_node(p.id)
+		_nodes[p.id].set_province(p)
+		_nodes[p.id].set_selected(p.id == selected_id)
+	for layer: MapProvinceLayer in [_fill, _marks, _alert]:
+		layer.queue_redraw()
+	_update_pulse()
+	_ensure_home_view()
+	_update_names()
 
-func set_selected_id(id: String) -> void:
-	if _selected_id != "" and _nodes.has(_selected_id):
-		_nodes[_selected_id].set_selected(false)
-	_selected_id = id
-	if id != "" and _nodes.has(id):
-		_nodes[id].set_selected(true)
+# ---------- odczyt dla warstw i testów ----------
+
+func province_ids() -> Array:
+	return _nodes.keys()
+
+func owner_of(id: String) -> String:
+	return _nodes[id].province.owner
+
+func occupier_of(id: String) -> String:
+	return _occupiers.get(id, "")
+
+func threat_of(id: String) -> String:
+	return _nodes[id].max_foreign_pressure().id
+
+func threat_level(id: String) -> String:
+	return _nodes[id].pressure_alert_state()
 
 func get_node_for_id(id: String) -> ProvinceNode:
 	return _nodes.get(id, null)
@@ -71,53 +107,256 @@ func get_node_for_id(id: String) -> ProvinceNode:
 func get_node_count() -> int:
 	return _nodes.size()
 
-func has_edge(a: String, b: String) -> bool:
-	return _edges.has(_edge_key(a, b))
-
-func _spawn_node(p: Province) -> void:
-	var pn: ProvinceNode = ProvinceNodeScene.instantiate()
-	_nodes_layer.add_child(pn)
-	pn.set_province(p)
-	# Projekcja dotyczy tylko widoku; dane prowincji pozostają niezmienione.
-	pn.position = Vector2(p.position.x * 1.45 + 20, (p.position.y + 40) * 0.86 + 24)
-	if p.id == "tracja":
-		pn.position += Vector2(35, 0)
-	elif p.id == "konstantynopol":
-		pn.position += Vector2(0, 22)
-	elif p.id == "jerozolima":
-		pn.position += Vector2(0, 6)
-	elif p.id == "arabia_polnocna":
-		pn.position += Vector2(30, 0)
-	pn.set_selected(p.id == _selected_id)
-	pn.pressed.connect(_on_node_pressed)
-	_nodes[p.id] = pn
-
-func _ensure_edge(a: String, b: String) -> void:
-	var key := _edge_key(a, b)
-	if _edges.has(key):
-		return
-	if not _nodes.has(a) or not _nodes.has(b):
-		return
-	var line := Line2D.new()
-	line.width = UIConstants.MAP_EDGE_WIDTH
-	line.default_color = UIConstants.MAP_EDGE_COLOR
-	var ca: Vector2 = _nodes[a].position + UIConstants.MAP_NODE_SIZE * 0.5
-	var cb: Vector2 = _nodes[b].position + UIConstants.MAP_NODE_SIZE * 0.5
-	line.points = PackedVector2Array([ca, cb])
-	_edges_layer.add_child(line)
-	_edges[key] = line
-
-func _edge_key(a: String, b: String) -> String:
-	return (a + "|" + b) if a < b else (b + "|" + a)
-
-func _clear_all() -> void:
-	for c in _nodes_layer.get_children():
-		c.queue_free()
-	for c in _edges_layer.get_children():
-		c.queue_free()
-	_nodes.clear()
-	_edges.clear()
+func _find_occupiers() -> Dictionary:
+	var out := {}
+	var wm := WarManager.new()
+	for war: War in state.active_wars:
+		if war.state == "ENDED":
+			continue
+		for side: String in [war.attacker_id, war.defender_id]:
+			for id: String in wm.provinces_occupied_by(war, side, state):
+				out[id] = side
+	return out
+
+# ---------- wybór ----------
+
+func set_selected_id(id: String) -> void:
+	selected_id = id
+	for node_id: String in _nodes:
+		_nodes[node_id].set_selected(node_id == id)
+	_marks.queue_redraw()
+	_update_names()
 
 func _on_node_pressed(province_id: String) -> void:
 	set_selected_id(province_id)
 	emit_signal("province_selected", province_id)
+
+# Prowincja pod punktem widoku; miasto wygrywa z ziemią sąsiada, na którą nachodzi.
+func province_at(point: Vector2) -> String:
+	for id: String in _nodes:
+		if TOWN_HIT.has_point(point - to_view(MapGeometry.shared().town(id))):
+			return id
+	var found := MapGeometry.shared().province_at(to_map(point))
+	return found if _nodes.has(found) else ""
+
+func _set_hovered(id: String) -> void:
+	if hovered_id != id:
+		hovered_id = id
+		_fill.queue_redraw()
+
+func _get_tooltip(at: Vector2) -> String:
+	var id := province_at(at)
+	return "" if id == "" else _nodes[id].province.display_name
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
+func show_home() -> void:
+	var box := Rect2()
+	for id: String in _nodes:
+		if owner_of(id) == state.player_religion_id:
+			var land := MapGeometry.shared().bounds(id)
+			box = box.merge(land) if box.has_area() else land
+	if not box.has_area():
+		show_whole_map()
+		return
+	var room := Vector2(size.x - covered_right, size.y)
+	var usable := (room - Vector2.ONE * HOME_MARGIN * 2.0).max(Vector2.ONE)
+	zoom = clampf(minf(usable.x / box.size.x, usable.y / box.size.y), min_zoom(), min_zoom() * MAX_ZOOM_RATIO * 0.5)
+	_offset = box.get_center() - room * 0.5 / zoom
+	_apply_view()
+
+# Odsuwa mapę, gdy miasto leży pod panelem albo przy samym brzegu.
+func reveal(id: String) -> void:
+	if not _nodes.has(id):
+		return
+	var at := to_view(MapGeometry.shared().town(id))
+	var room := Rect2(Vector2.ZERO, Vector2(size.x - covered_right, size.y)).grow(-FOCUS_MARGIN).abs()
+	pan(at.clamp(room.position, room.end) - at)
+
+func _ensure_home_view() -> void:
+	if size.x > 0.0 and size.y > 0.0 and _view_owner != state.player_religion_id:
+		_view_owner = state.player_religion_id
+		show_home()
+
+func _on_resized() -> void:
+	if state == null or _nodes.is_empty() or size.x <= 0.0 or size.y <= 0.0:
+		return
+	if _view_owner == "":
+		_ensure_home_view()
+	else:
+		zoom_at(size * 0.5, 1.0)
+
+func _apply_view() -> void:
+	# Pod panelem może być pusto, inaczej z daleka nie dałoby się wysunąć spod niego wschodnich prowincji.
+	var room := Vector2(size.x - covered_right, size.y)
+	_offset = _offset.clamp(Vector2.ZERO, (MapGeometry.shared().size - room / zoom).max(Vector2.ZERO))
+	_content.scale = Vector2.ONE * zoom
+	_content.position = -_offset * zoom
+	# Grubość linii zmienia się skokami, żeby nie rysować mapy od nowa przy każdym ruchu kółka.
+	var line_scale := 1.0 / pow(1.5, roundf(log(zoom) / log(1.5)))
+	for layer: Node2D in [_water, _coast, _fill, _marks, _alert]:
+		layer.line_scale = line_scale
+	var near := smoothstep(NEAR_SYMBOLS_FROM, NEAR_SYMBOLS_FULL, zoom / min_zoom())
+	_far_symbols.modulate.a = 1.0 - near
+	_far_symbols.visible = near < 1.0
+	_near_symbols.modulate.a = near
+	_near_symbols.visible = near > 0.0
+	for id: String in _nodes:
+		_nodes[id].place(MapGeometry.shared().town(id), zoom)
+	_update_names()
+
+# Nazwy nie nachodzą na siebie: najpierw wybrana, potem prowincje gracza, potem reszta.
+func _update_names() -> void:
+	var order: Array = _nodes.keys()
+	var rank := func(id: String) -> int:
+		return 0 if id == selected_id else (1 if owner_of(id) == state.player_religion_id else 2)
+	order.sort_custom(func(a: String, b: String) -> bool:
+		return a < b if rank.call(a) == rank.call(b) else rank.call(a) < rank.call(b))
+	var towns := {}
+	for id: String in order:
+		var at := to_view(MapGeometry.shared().town(id))
+		towns[id] = Rect2(TOWN_HIT.position + at, TOWN_HIT.size)
+	var taken: Array[Rect2] = []
+	for id: String in order:
+		var node: ProvinceNode = _nodes[id]
+		var rect := node.name_rect()
+		rect.position += to_view(MapGeometry.shared().town(id))
+		var free := not taken.any(func(other: Rect2) -> bool: return other.intersects(rect.grow(1.0)))
+		for other: String in towns:	# nazwa nie wchodzi też na cudze miasto
+			free = free and (other == id or not towns[other].intersects(rect))
+		node.name_visible = free or id == selected_id
+		if node.name_visible:
+			taken.append(rect)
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
+				_pressed_at = event.position
+				_dragging = false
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
+	_update_pulse()
+
+func _click(at: Vector2) -> void:
+	var id := province_at(at)
+	if id != "":
+		_on_node_pressed(id)
+	elif selected_id != "":
+		emit_signal("selection_cleared")
+
+func _on_mouse_motion(event: InputEventMouseMotion) -> void:
+	if _pressed_at == Vector2.INF:
+		_set_hovered(province_at(event.position))
+	elif _dragging:
+		pan(event.relative)
+	elif event.position.distance_to(_pressed_at) > DRAG_THRESHOLD:
+		_dragging = true
+		mouse_default_cursor_shape = Control.CURSOR_DRAG
+		_set_hovered("")
+		pan(event.position - _pressed_at)
+
+func _on_key(event: InputEventKey) -> void:
+	match event.keycode:
+		KEY_PLUS, KEY_EQUAL, KEY_KP_ADD:
+			zoom_at(size * 0.5, ZOOM_STEP)
+		KEY_MINUS, KEY_KP_SUBTRACT:
+			zoom_at(size * 0.5, 1.0 / ZOOM_STEP)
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
+# ---------- budowa ----------
+
+func _spawn_node(id: String) -> void:
+	var node: ProvinceNode = ProvinceNodeScene.instantiate()
+	_nodes_layer.add_child(node)
+	node.place(MapGeometry.shared().town(id), zoom)
+	node.pressed.connect(_on_node_pressed)
+	node.get_node("%ClickArea").focus_entered.connect(reveal.bind(id))	# Tab nie trafia na niewidoczne miasto
+	_nodes[id] = node
+
+func _add_symbols(layer: Node2D, set_name: String) -> void:
+	for kind: String in MapGeometry.shared().symbols[set_name]:
+		var instance := MultiMeshInstance2D.new()
+		instance.multimesh = MapSymbols.multimesh(set_name, kind)
+		layer.add_child(instance)
+
+func _update_pulse() -> void:
+	var needed: bool = is_visible_in_tree() \
+			and _nodes.keys().any(func(id: String) -> bool: return threat_level(id) == "alert")
+	if needed and _pulse == null and DisplayServer.get_name() != "headless":
+		_pulse = create_tween().set_loops()
+		_pulse.tween_property(_alert, "modulate:a", 0.25, 0.6)
+		_pulse.tween_property(_alert, "modulate:a", 1.0, 0.6)
+	elif not needed and _pulse != null:
+		_pulse.kill()
+		_pulse = null
+		_alert.modulate.a = 1.0
diff --git a/scripts/ui/map/ProvinceActions.gd b/scripts/ui/map/ProvinceActions.gd
index e1523ac..f62d9e7 100644
--- a/scripts/ui/map/ProvinceActions.gd
+++ b/scripts/ui/map/ProvinceActions.gd
@@ -290,6 +290,10 @@ func _on_attack_pressed() -> void:
 	if result["error"] == "":
 		_guard_next_click()
 
+# Panel otwiera się nad mapą, więc drugie kliknięcie dwukliku w prowincję mogłoby trafić w przycisk.
+func guard_clicks() -> void:
+	_guard_next_click()
+
 # Przed sygnałem, bo blokada ma działać już podczas odświeżania, i po nim, bo dopiero wtedy są nowe przyciski.
 func _guard_next_click() -> void:
 	_guard_until_msec = Time.get_ticks_msec() + LAYOUT_SHIFT_GUARD_MSEC
diff --git a/scripts/ui/map/ProvinceDetailPanel.gd b/scripts/ui/map/ProvinceDetailPanel.gd
index 18726d1..0525f4a 100644
--- a/scripts/ui/map/ProvinceDetailPanel.gd
+++ b/scripts/ui/map/ProvinceDetailPanel.gd
@@ -44,6 +44,7 @@ func set_province(province_id: String) -> void:
 	_scroll.scroll_vertical = 0
 	if not visible:
 		_defense.guard_clicks()
+		_actions.guard_clicks()
 	visible = true
 
 func clear() -> void:
diff --git a/scripts/ui/map/ProvinceNode.gd b/scripts/ui/map/ProvinceNode.gd
index 7f027d4..123b70f 100644
--- a/scripts/ui/map/ProvinceNode.gd
+++ b/scripts/ui/map/ProvinceNode.gd
@@ -1,26 +1,30 @@
 class_name ProvinceNode
 extends Control
 
+# Miasto prowincji: budowle religii właściciela, nazwa i przycisk dla klawiatury.
+# Rozmiar na ekranie jest stały; mysz obsługuje MapView, bo to samo miejsce służy też do przeciągania.
+
 signal pressed(province_id: String)
 
+const PRESSURE_SUBTLE_MIN: float = 61.0
+const PRESSURE_ALERT_MIN: float = 85.0
+const ICON_CENTER := Vector2(56, 15)
+
 var province: Province = null
 var is_selected: bool = false
-var _alert_tween: Tween = null
+var name_visible: bool = true:
+	set(value):
+		name_visible = value
+		if is_inside_tree():
+			_name_label.visible = value
 
-@onready var _polygon: Polygon2D = %Polygon
-@onready var _outline: Line2D = %Outline
 @onready var _name_label: Label = %NameLabel
 @onready var _click_area: Button = %ClickArea
 
 func _ready() -> void:
-	var extent := UIConstants.MAP_NODE_SIZE
-	custom_minimum_size = extent
-	_polygon.polygon = PackedVector2Array([Vector2.ZERO, Vector2(extent.x, 0), extent, Vector2(0, extent.y)])
-	_outline.points = PackedVector2Array([Vector2.ZERO, Vector2(extent.x, 0), extent, Vector2(0, extent.y), Vector2.ZERO])
-	_name_label.size = extent - Vector2(8, 4)
-	_name_label.position = Vector2(4, 2)
-	_click_area.size = extent
+	size = UIConstants.MAP_NODE_SIZE
 	_click_area.pressed.connect(_on_click_pressed)
+	_name_label.visible = name_visible
 	if province != null:
 		_refresh()
 
@@ -32,68 +36,110 @@ func set_province(p: Province) -> void:
 func set_selected(sel: bool) -> void:
 	is_selected = sel
 	if is_inside_tree():
-		_refresh_outline()
+		queue_redraw()
+
+# Ustawia miasto w punkcie mapy tak, żeby po przeskalowaniu mapy zachowało rozmiar na ekranie.
+func place(town: Vector2, zoom: float) -> void:
+	scale = Vector2.ONE / zoom
+	position = town - ICON_CENTER / zoom
+
+# Prostokąt nazwy względem punktu miasta, w pikselach ekranu.
+func name_rect() -> Rect2:
+	var width := _name_label.get_minimum_size().x
+	return Rect2(Vector2(-width * 0.5, _name_label.position.y - ICON_CENTER.y), Vector2(width, _name_label.size.y))
 
 func _refresh() -> void:
-	if province == null:
-		return
-	position = province.position
 	_name_label.text = province.display_name
-	_click_area.tooltip_text = province.display_name
-	_polygon.color = UIConstants.religion_color(province.owner)
-	_refresh_outline()
-	_apply_pressure_visual()
-
-func _refresh_outline() -> void:
-	_outline.default_color = UIConstants.MAP_NODE_OUTLINE_SELECTED if is_selected else UIConstants.MAP_NODE_OUTLINE_DEFAULT
-	_outline.width = UIConstants.MAP_NODE_OUTLINE_WIDTH_SELECTED if is_selected else UIConstants.MAP_NODE_OUTLINE_WIDTH_DEFAULT
+	_click_area.accessibility_name = province.display_name
+	queue_redraw()
 
 func _on_click_pressed() -> void:
 	if province != null:
 		emit_signal("pressed", province.id)
 
-const PRESSURE_SUBTLE_MIN: float = 61.0
-const PRESSURE_ALERT_MIN: float = 85.0
+# ---------- presja ----------
 
-func _max_foreign_pressure() -> Dictionary:
+func max_foreign_pressure() -> Dictionary:
+	var best := {"id": "", "value": 0.0}
 	if province == null:
-		return {"id": "", "value": 0.0}
-	var max_val := 0.0
-	var max_id := ""
+		return best
 	for rid: String in province.pressure:
-		if rid == province.owner:
-			continue
-		var v: float = float(province.pressure[rid])
-		if v > max_val:
-			max_val = v
-			max_id = rid
-	return {"id": max_id, "value": max_val}
+		var value := float(province.pressure[rid])
+		if rid != province.owner and value > best.value:
+			best = {"id": rid, "value": value}
+	return best
 
 func pressure_alert_state() -> String:
-	var max_val: float = _max_foreign_pressure().value
-	if max_val > PRESSURE_ALERT_MIN:
+	var value: float = max_foreign_pressure().value
+	if value > PRESSURE_ALERT_MIN:
 		return "alert"
-	if max_val >= PRESSURE_SUBTLE_MIN:
-		return "subtle"
-	return "none"
-
-func _apply_pressure_visual() -> void:
-	if _alert_tween != null:
-		_alert_tween.kill()
-		_alert_tween = null
-	var max_foreign := _max_foreign_pressure()
-	var s := pressure_alert_state()
-	if s == "none":
-		modulate = Color.WHITE
+	return "subtle" if value >= PRESSURE_SUBTLE_MIN else "none"
+
+# ---------- rysunek ----------
+
+func _draw() -> void:
+	if province == null:
 		return
-	var foreign_color: Color = UIConstants.religion_color(max_foreign.id)
-	if s == "subtle":
-		modulate = Color.WHITE.lerp(foreign_color.lightened(0.4), 0.3)
-	elif s == "alert":
-		if not OS.has_feature("headless"):
-			_start_alert_tween(foreign_color)
-
-func _start_alert_tween(target_color: Color) -> void:
-	_alert_tween = create_tween().set_loops()
-	_alert_tween.tween_property(self, "modulate", target_color.lightened(0.3), 0.5)
-	_alert_tween.tween_property(self, "modulate", Color.WHITE, 0.5)
+	var color := UIConstants.map_color(province.owner)
+	var religion := UIConstants.base_religion(province.owner)
+	draw_circle(ICON_CENTER, 17.0, Color(MapTerrainLayer.PAPER, 0.85 if is_selected else 0.6), true, -1.0, true)
+	draw_set_transform(ICON_CENTER, 0.0, Vector2.ONE * 1.15)
+	if religion == "slavic_paganism":
+		_draw_grove(color)
+	else:
+		_draw_town(religion, color)
+	draw_set_transform(Vector2.ZERO)
+	if province.is_holy_site:
+		_draw_star(ICON_CENTER + Vector2(18, -7))
+
+func _draw_grove(color: Color) -> void:
+	for x: float in [-8.0, 0.0, 8.0]:
+		_shape([x - 1.8, 8, x - 1.8, -4, x, -8, x + 1.8, -4, x + 1.8, 8], Color("a07a4c"))
+	draw_circle(Vector2(0, -10), 4.4, color, true, -1.0, true)
+	draw_arc(Vector2(0, -10), 4.4, 0, TAU, 20, MapSymbols.INK, 1.0, true)
+
+func _draw_town(religion: String, color: Color) -> void:
+	var wall := Color("efe3c3")
+	for h: Vector2 in [Vector2(-13, 1), Vector2(8, 2)]:
+		_shape([h.x, 8, h.x, h.y, h.x + 5, h.y, h.x + 5, 8], wall)
+		_shape([h.x - 1, h.y, h.x + 2.5, h.y - 4, h.x + 6, h.y], color.lightened(0.2))
+	_shape([-6, 8, -6, -2, 6, -2, 6, 8], wall)
+	match religion:
+		"western_christianity":
+			_shape([-7, -2, 0, -10, 7, -2], color)
+			_cross(Vector2(0, -10))
+		"zoroastrianism":
+			_shape([-7, -2, -5, -5, 5, -5, 7, -2], color)
+			_shape([-3, -5, -2, -10, 0, -14, 2.4, -9, 3, -5], Color("e8a03a"))
+		"arabian_paganism":
+			_shape([-7, -2, -7, -6, 7, -6, 7, -2], color)
+		_:
+			var dome: Array = []
+			for i in 13:
+				var v := Vector2(0, -2) + Vector2.from_angle(PI + PI * i / 12.0) * 6.2
+				dome.append_array([v.x, v.y])
+			_shape(dome, color)
+			if religion == "islam":
+				draw_arc(Vector2(0, -11.5), 2.4, 0.6, TAU - 0.6, 14, MapSymbols.INK, 1.5, true)
+			else:
+				_cross(Vector2(0, -8))
+	_shape([-1.8, 8, -1.8, 3, 1.8, 3, 1.8, 8], Color("6b4b2c"))
+
+func _draw_star(at: Vector2) -> void:
+	var star: Array = []
+	for i in 10:
+		var v := at + Vector2.from_angle(-PI / 2 + TAU * i / 10.0) * (6.5 if i % 2 == 0 else 2.8)
+		star.append_array([v.x, v.y])
+	_shape(star, Color("f2c230"))
+
+func _cross(base: Vector2) -> void:
+	draw_line(base, base + Vector2(0, -6), MapSymbols.INK, 1.4, true)
+	draw_line(base + Vector2(-2, -4), base + Vector2(2, -4), MapSymbols.INK, 1.4, true)
+
+func _shape(flat: Array, fill: Color) -> void:
+	var points := PackedVector2Array()
+	for i in range(0, flat.size(), 2):
+		points.append(Vector2(flat[i], flat[i + 1]))
+	draw_colored_polygon(points, fill)
+	points.append(points[0])
+	draw_polyline(points, MapSymbols.INK, 1.0, true)
````

## Chunk 3: Testy widoku, okno i dokumentacja

Dalszy ciąg Tasku 4. Krok 1 i 2 możesz wykonać w odwrotnej kolejności, żeby zobaczyć testy na czerwono przed kodem. Czerwony wynik to także `SCRIPT ERROR: Parse Error` i mniejsza liczba testów, bo nowe testy używają metod, których stara mapa nie ma.

- [ ] **Step 2: Testy**

````diff
diff --git a/tests/ui/test_defense_actions.gd b/tests/ui/test_defense_actions.gd
index 6c60fba..8f67e05 100644
--- a/tests/ui/test_defense_actions.gd
+++ b/tests/ui/test_defense_actions.gd
@@ -216,8 +216,7 @@ func test_selecting_a_province_scrolls_the_panel_to_the_top() -> void:
 	assert_gt(scroll.get_v_scroll_bar().max_value, scroll.get_v_scroll_bar().page, "ten panel też się przewija")
 	assert_eq(scroll.scroll_vertical, 0)
 
-# Pierwsze kliknięcie dwukliku w mapę otwiera panel; przy persji i persepolis płatna reakcja
-# ląduje wtedy pod kursorem.
+# Pierwsze kliknięcie dwukliku w mapę otwiera panel, a płatna reakcja może wtedy wylądować pod kursorem.
 func test_reaction_waits_after_the_panel_opens() -> void:
 	var state := _state(20.0)
 	state.player_religion_id = "zoroastrianism"
@@ -225,21 +224,21 @@ func test_reaction_waits_after_the_panel_opens() -> void:
 	var province: Province = state.province_graph.get_province("persja")
 	province.pressure[EAST] = 80.0
 	var shell := await _viewport_shell(state)
-	var area: Rect2 = shell.get_node("%MapTab").get_node("%MapView").get_node_for_id("persja") \
-			.get_node("%ClickArea").get_global_rect()
+	var tab: MapTab = shell.get_node("%MapTab")
+	var map: MapView = tab.get_node("%MapView")
 	var defense: DefenseActions = _detail(shell).get_node("%Defense")
-	var position := area.get_center()
+	# Miasto trafia dokładnie tam, gdzie otwarty panel ma płatną reakcję.
+	await _select(shell, "persja")
+	var position: Vector2 = defense.get_node("%SuppressButton").get_global_rect().get_center()
+	tab.close_panel()
+	map.zoom_at(map.size * 0.5, 2.0)
+	map.pan(position - map.global_position - map.to_view(MapGeometry.shared().town("persja")))
+	await _settle()
+	assert_eq(map.province_at(position - map.global_position), "persja")
 	await _click_at(shell.get_viewport(), position, 0)
 	InputGuard.prolong(defense)
 	await _settle()
-	# Punkt mapy, który po otwarciu panelu przykryła płatna reakcja.
-	for button_name: String in ["%SuppressButton", "%DialogButton"]:
-		var overlap := area.intersection(defense.get_node(button_name).get_global_rect())
-		if overlap.has_area():
-			position = overlap.get_center()
-			break
-	assert_true(["%SuppressButton", "%DialogButton"].any(
-		func(n: String) -> bool: return defense.get_node(n).get_global_rect().has_point(position)),
+	assert_true(defense.get_node("%SuppressButton").get_global_rect().has_point(position),
 		"test ma sens tylko, gdy pod kursorem jest płatna reakcja")
 	await _click_at(shell.get_viewport(), position)
 	assert_eq(state.get_player_religion().prestige, 100)
diff --git a/tests/ui/test_map_integration.gd b/tests/ui/test_map_integration.gd
index dcd9dba..547574c 100644
--- a/tests/ui/test_map_integration.gd
+++ b/tests/ui/test_map_integration.gd
@@ -1,5 +1,7 @@
 extends GutTest
 
+const InputGuard := preload("res://tests/ui/input_guard.gd")
+
 const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
 const GameStateScript := preload("res://scripts/engine/GameState.gd")
 
@@ -41,6 +43,7 @@ func test_navigate_switches_to_world_tab():
 	await get_tree().process_frame
 	var panel = mapa_tab.get_node("%DetailPanel")
 	var actions = panel.get_node("%Actions")
+	InputGuard.expire(actions)
 	actions.get_node("%DiplomacyButton").emit_signal("pressed")
 	var tab_bar = shell.get_node("%TabBar")
 	assert_eq(tab_bar.current_tab, "world")
@@ -64,6 +67,7 @@ func test_missionaries_action_advances_engine_state():
 	lewant_node.get_node("%ClickArea").emit_signal("pressed")
 	var panel = mapa_tab.get_node("%DetailPanel")
 	var actions = panel.get_node("%Actions")
+	InputGuard.expire(actions)
 	var mission_btn: Button = actions.get_node("%MissionButton")
 	if mission_btn.disabled:
 		pending("Missionary gating prevents test; verify gating logic separately")
diff --git a/tests/ui/test_map_layout.gd b/tests/ui/test_map_layout.gd
index 9cd7828..c7cb48e 100644
--- a/tests/ui/test_map_layout.gd
+++ b/tests/ui/test_map_layout.gd
@@ -1,76 +1,145 @@
 extends GutTest
 
+# Zakładka Mapa w prawdziwym układzie okna: mapa na całą szerokość, panel wysuwany nad nią.
+
 const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
 const GameStateScript := preload("res://scripts/engine/GameState.gd")
+const InputGuard := preload("res://tests/ui/input_guard.gd")
+
+var _tab: MapTab
+var _map: MapView
+var _panel: ProvinceDetailPanel
 
 func _settle() -> void:
-	for i in range(4):
+	for i in 4:
 		await get_tree().process_frame
 
-func _click(viewport: SubViewport, button: Button) -> void:
-	var center := button.get_global_transform() * (button.size * 0.5)
-	var motion := InputEventMouseMotion.new()
-	motion.position = center
-	viewport.push_input(motion, true)
-	for down in [true, false]:
-		var event := InputEventMouseButton.new()
-		event.position = center
-		event.button_index = MOUSE_BUTTON_LEFT
-		event.pressed = down
-		viewport.push_input(event, true)
-	await _settle()
-
-func _assert_layout(map: MapView, graph: ProvinceGraph) -> void:
-	var area := map.get_global_rect()
-	var bounds := Rect2()
-	var rectangles: Array[Rect2] = []
-	for province: Province in graph.all_provinces():
-		var tile := map.get_node_for_id(province.id)
-		var rect := tile.get_global_rect()
-		assert_true(area.encloses(rect.grow(1.0)), province.id + ": cały kafelek z obrysem w mapie")
-		for previous in rectangles:
-			assert_false(rect.grow(1.0).intersects(previous), province.id + ": brak nakładania")
-		bounds = rect if rectangles.is_empty() else bounds.merge(rect)
-		rectangles.append(rect)
-		var label: Label = tile.get_node("%NameLabel")
-		assert_eq(label.get_visible_line_count(), label.get_line_count(), province.id + ": pełna nazwa")
-		assert_true(Rect2(Vector2.ZERO, tile.size).encloses(Rect2(label.position, label.size)), province.id + ": etykieta w kafelku")
-		var transform := tile.get_global_transform()
-		assert_almost_eq(transform.x.length(), transform.y.length(), 0.001, "Jednakowa skala osi")
-		assert_gte(label.get_theme_font_size("font_size") * transform.x.length(), 10.0, "Czytelny rozmiar tekstu")
-	assert_almost_eq(bounds.get_center().x, area.get_center().x, 0.1, "Mapa wycentrowana w poziomie")
-	assert_almost_eq(bounds.get_center().y, area.get_center().y, 0.1, "Mapa wycentrowana w pionie")
-
-func test_map_fits_and_receives_clicks_after_panel_toggle_and_resize():
+func _shell(extent: Vector2i) -> MainShell:
 	var viewport := SubViewport.new()
-	viewport.size = Vector2i(1280, 720)
-	viewport.disable_3d = true
+	viewport.size = extent
 	add_child_autofree(viewport)
 	var state := GameStateScript.new()
 	add_child_autofree(state)
-	state.initialize("coptic_christianity", ReligionLoader.load_from_file("res://data/religions_historical.json"), ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json"))
+	state.initialize("coptic_christianity", ReligionLoader.load_from_file("res://data/religions_historical.json"),
+		ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json"))
 	var shell: MainShell = MainShellScene.instantiate()
 	viewport.add_child(shell)
 	shell.bind_state(state)
 	shell.set_current_tab("map")
 	await _settle()
-	var tab: MapTab = shell.get_node("%MapTab")
-	var map: MapView = tab.get_node("%MapView")
-	var panel: ProvinceDetailPanel = tab.get_node("%DetailPanel")
-	for extent in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1280, 720)]:
-		viewport.size = extent
-		await _settle()
-		for show_panel in [false, true]:
-			panel.visible = show_panel
-			await _settle()
-			_assert_layout(map, state.province_graph)
-			assert_true(tab.get_global_rect().encloses(map.get_global_rect()), "Mapa w dostępnym obszarze")
-			assert_eq(map.find_children("*", "ScrollBar", true, false).size(), 0, "Brak pasków przewijania mapy")
-			for id in ["aleksandria", "persja", "persepolis", "morawy", "italia_polnocna", "tracja"]:
-				await _click(viewport, map.get_node_for_id(id).get_node("%ClickArea"))
-				assert_eq(panel.current_province_id, id, "Trafienie po przeskalowaniu: " + id)
-				assert_true(map.get_node_for_id(id).is_selected)
-			_assert_layout(map, state.province_graph)
-			shell.refresh()
-			await _settle()
-			_assert_layout(map, state.province_graph)
+	_tab = shell.get_node("%MapTab")
+	_map = _tab.get_node("%MapView")
+	_panel = _tab.get_node("%DetailPanel")
+	return shell
+
+func _click(at: Vector2) -> void:
+	for down in [true, false]:
+		var event := InputEventMouseButton.new()
+		event.position = at
+		event.button_index = MOUSE_BUTTON_LEFT
+		event.pressed = down
+		_tab.get_viewport().push_input(event, true)
+	await _settle()
+
+func _escape() -> void:
+	var event := InputEventKey.new()
+	event.keycode = KEY_ESCAPE
+	event.pressed = true
+	_tab.get_viewport().push_input(event, true)
+	await _settle()
+
+func _town(id: String) -> Vector2:
+	return _map.global_position + _map.to_view(MapGeometry.shared().town(id))
+
+func test_the_map_fills_the_tab_and_the_panel_slides_over_it() -> void:
+	for extent: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 900)]:
+		await _shell(extent)
+		assert_eq(_map.get_global_rect(), _tab.get_global_rect())
+		assert_false(_panel.visible)
+		assert_false(_tab.get_node("%CloseButton").visible)
+		await _click(_town("egipt"))
+		assert_eq(_panel.current_province_id, "egipt")
+		assert_eq(_map.get_global_rect(), _tab.get_global_rect(), "panel nie zwęża mapy")
+		assert_true(_tab.get_global_rect().grow(1.0).encloses(_panel.get_global_rect()))
+		assert_lt(_town("egipt").x, _panel.get_global_rect().position.x, "wybrane miasto nie chowa się pod panelem")
+		var close: Rect2 = _tab.get_node("%CloseButton").get_global_rect()
+		assert_false(close.intersects(_panel.get_global_rect()))
+
+func test_the_panel_closes_with_the_button_escape_and_the_sea() -> void:
+	await _shell(Vector2i(1280, 720))
+	for way: String in ["button", "escape", "sea"]:
+		await _click(_town("egipt"))
+		assert_true(_panel.visible, way)
+		match way:
+			"button":
+				await _click(_tab.get_node("%CloseButton").get_global_rect().get_center())
+			"escape":
+				await _escape()
+			"sea":
+				_map.show_whole_map()
+				await _click(_map.global_position + _map.to_view(Vector2(200, 600)))
+		assert_false(_panel.visible, way)
+		assert_false(_tab.get_node("%CloseButton").visible, way)
+		assert_eq(_map.selected_id, "", way)
+		assert_eq(_map.covered_right, 0.0, way)
+
+func test_every_selected_town_stays_clear_of_the_panel_on_the_whole_map() -> void:
+	await _shell(Vector2i(1280, 720))
+	for id: String in _map.province_ids():
+		_map.show_whole_map()
+		_map.get_node_for_id(id).get_node("%ClickArea").emit_signal("pressed")
+		await get_tree().process_frame
+		var town := Rect2(MapView.TOWN_HIT.position + _town(id), MapView.TOWN_HIT.size)
+		assert_lt(town.end.x, _panel.get_global_rect().position.x, id)
+		assert_false(town.intersects(_tab.get_node("%CloseButton").get_global_rect()), "%s pod ×" % id)
+	_tab.get_node("%MapView").get_node_for_id("persepolis").get_node("%ClickArea").emit_signal("pressed")
+	_map.show_whole_map()
+	assert_lt(_town("persepolis").x, _panel.get_global_rect().position.x, "Cała mapa przy otwartym panelu")
+	_tab.close_panel()
+	var world := Rect2(_map.to_view(Vector2.ZERO), MapGeometry.shared().size * _map.zoom).grow(0.5)
+	assert_true(world.encloses(Rect2(Vector2.ZERO, _map.size)), "po zamknięciu nie zostaje pusty pas")
+
+func test_opening_the_panel_guards_the_actions_against_a_double_click() -> void:
+	await _shell(Vector2i(1280, 720))
+	await _click(_town("jerozolima"))
+	var actions: ProvinceActions = _panel.get_node("%Actions")
+	InputGuard.prolong(actions)
+	watch_signals(actions)
+	_tab.state.get_player_religion().prestige = 1000
+	for name_: String in ["%WarButton", "%MissionButton", "%PreachButton", "%DiplomacyButton"]:
+		actions.get_node(name_).emit_signal("pressed")
+	assert_false(actions.get_node("%CBPicker").visible)
+	for signal_name: String in ["missionaries_sent", "preachers_sent", "navigate_to_diplomacy"]:
+		assert_signal_not_emitted(actions, signal_name)
+
+func test_clicks_and_wheel_on_the_panel_do_not_reach_the_map() -> void:
+	await _shell(Vector2i(1280, 720))
+	await _click(_town("egipt"))
+	var zoom := _map.zoom
+	var at := _panel.get_global_rect().end - Vector2(60, 40)
+	var wheel := InputEventMouseButton.new()
+	wheel.position = at
+	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
+	wheel.pressed = true
+	_tab.get_viewport().push_input(wheel, true)
+	await _click(at)
+	assert_eq(_map.zoom, zoom)
+	assert_eq(_panel.current_province_id, "egipt")
+
+func test_changing_the_tab_keeps_the_view_and_the_selection() -> void:
+	var shell := await _shell(Vector2i(1280, 720))
+	await _click(_town("egipt"))
+	var town := _town("egipt")
+	shell.set_current_tab("faith")
+	shell.set_current_tab("map")
+	shell.refresh()
+	await _settle()
+	assert_almost_eq(_town("egipt"), town, Vector2.ONE * 0.1)
+	assert_eq(_panel.current_province_id, "egipt")
+
+func test_escape_under_a_dialog_does_not_close_the_panel() -> void:
+	var shell := await _shell(Vector2i(1280, 720))
+	await _click(_town("egipt"))
+	shell.get_node("VBox").focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED	# tak robi MainShell pod okienkiem
+	await _escape()
+	assert_true(_panel.visible)
diff --git a/tests/ui/test_map_view.gd b/tests/ui/test_map_view.gd
index 58a7743..94987c5 100644
--- a/tests/ui/test_map_view.gd
+++ b/tests/ui/test_map_view.gd
@@ -2,51 +2,298 @@ extends GutTest
 
 const MapViewScene := preload("res://scenes/ui/map/MapView.tscn")
 const GameStateScript := preload("res://scripts/engine/GameState.gd")
+const EAST := "eastern_christianity"
 
-func _make_state() -> Node:
+func _make_state(player_id: String = "islam") -> Node:
 	var gs: Node = GameStateScript.new()
-	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
-	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
-	gs.initialize("islam", religions, graph)
+	add_child_autofree(gs)
+	gs.initialize(player_id, ReligionLoader.load_from_file("res://data/religions_historical.json"),
+		ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json"))
 	return gs
 
-func _instance_view(state: Node) -> MapView:
-	var mv: MapView = MapViewScene.instantiate()
-	add_child_autofree(mv)
+func _view(state: Node, extent := Vector2(1232, 578)) -> MapView:
+	var viewport := SubViewport.new()
+	viewport.size = Vector2i(extent)
+	add_child_autofree(viewport)
+	var map: MapView = MapViewScene.instantiate()
+	viewport.add_child(map)
+	map.bind_state(state)
 	await get_tree().process_frame
-	mv.bind_state(state)
-	return mv
+	await get_tree().process_frame
+	return map
 
-func test_view_renders_26_province_nodes():
-	var state := _make_state()
-	add_child_autofree(state)
-	var mv := await _instance_view(state)
-	assert_eq(mv.get_node_count(), 26)
+func _town(map: MapView, id: String) -> Vector2:
+	return map.to_view(MapGeometry.shared().town(id))
+
+func _button(map: MapView, at: Vector2, down: bool, index := MOUSE_BUTTON_LEFT) -> void:
+	var event := InputEventMouseButton.new()
+	event.position = at
+	event.button_index = index
+	event.pressed = down
+	map.get_viewport().push_input(event, true)
+
+func _move(map: MapView, at: Vector2, relative := Vector2.ZERO) -> void:
+	var event := InputEventMouseMotion.new()
+	event.position = at
+	event.relative = relative
+	map.get_viewport().push_input(event, true)
+
+func _key(map: MapView, code: Key, down := true) -> void:
+	var event := InputEventKey.new()
+	event.keycode = code
+	event.pressed = down
+	map.get_viewport().push_input(event, true)
+
+func _click(map: MapView, at: Vector2) -> void:
+	_move(map, at)
+	_button(map, at, true)
+	_button(map, at, false)
+
+# ---------- prowincje ----------
+
+func test_view_shows_26_provinces() -> void:
+	assert_eq((await _view(_make_state())).get_node_count(), 26)
+
+func test_a_click_on_land_or_town_selects_the_province() -> void:
+	var map := await _view(_make_state())
+	watch_signals(map)
+	_click(map, _town(map, "mezopotamia"))
+	assert_signal_emitted_with_parameters(map, "province_selected", ["mezopotamia"])
+	assert_true(map.get_node_for_id("mezopotamia").is_selected)
+	var land := _town(map, "lewant") + Vector2(0, 40)	# poza rysunkiem miasta
+	assert_eq(map.province_at(land), "lewant")
+	_click(map, land)
+	assert_signal_emitted_with_parameters(map, "province_selected", ["lewant"])
+	assert_false(map.get_node_for_id("mezopotamia").is_selected)
+
+func test_the_keyboard_can_select_a_town() -> void:
+	var map := await _view(_make_state())
+	watch_signals(map)
+	map.get_node_for_id("mekka").get_node("%ClickArea").grab_focus()
+	for down: bool in [true, false]:
+		_key(map, KEY_ENTER, down)
+	assert_signal_emitted_with_parameters(map, "province_selected", ["mekka"])
+
+func test_a_click_on_the_sea_clears_only_an_existing_selection() -> void:
+	var map := await _view(_make_state())
+	map.show_whole_map()
+	var sea := map.to_view(Vector2(200, 600))
+	watch_signals(map)
+	_click(map, sea)
+	assert_signal_not_emitted(map, "selection_cleared")
+	map.set_selected_id("mekka")
+	_click(map, sea)
+	assert_signal_emitted(map, "selection_cleared")
+
+func test_dragging_moves_the_map_and_selects_nothing() -> void:
+	var map := await _view(_make_state())
+	watch_signals(map)
+	var from := _town(map, "mezopotamia")
+	_button(map, from, true)
+	_move(map, from + Vector2(4, 0), Vector2(4, 0))
+	assert_almost_eq(_town(map, "mezopotamia"), from, Vector2.ONE * 0.01, "drżenie ręki to nie przeciąganie")
+	_move(map, from + Vector2(-50, 0), Vector2(-54, 0))
+	_move(map, from + Vector2(-80, 0), Vector2(-30, 0))
+	_button(map, from + Vector2(-80, 0), false)
+	assert_almost_eq(_town(map, "mezopotamia"), from + Vector2(-80, 0), Vector2.ONE * 0.1)
+	assert_signal_not_emitted(map, "province_selected")
+
+func test_hover_marks_the_province_under_the_cursor() -> void:
+	var map := await _view(_make_state())
+	map.get_viewport().notification(Node.NOTIFICATION_VP_MOUSE_ENTER)	# bez tego osobny viewport nie śledzi kursora
+	_move(map, _town(map, "mezopotamia"))
+	assert_eq(map.hovered_id, "mezopotamia")
+	assert_eq(map._get_tooltip(_town(map, "mezopotamia")), "Mezopotamia")
+
+# ---------- widok ----------
+
+func test_zoom_keeps_the_point_under_the_cursor() -> void:
+	var map := await _view(_make_state())
+	var at := _town(map, "mezopotamia")
+	var before := map.zoom
+	_button(map, at, true, MOUSE_BUTTON_WHEEL_UP)
+	assert_gt(map.zoom, before)
+	assert_almost_eq(_town(map, "mezopotamia"), at, Vector2.ONE * 0.1)
+	_button(map, at, true, MOUSE_BUTTON_WHEEL_DOWN)
+	assert_almost_eq(map.zoom, before, 0.001, "kółko w dół oddala")
 
-func test_view_renders_edges_between_valid_neighbors():
+func test_trackpad_gestures_zoom_and_pan() -> void:
+	var map := await _view(_make_state())
+	var at := _town(map, "mezopotamia")
+	var before := map.zoom
+	var pinch := InputEventMagnifyGesture.new()
+	pinch.position = at
+	pinch.factor = 1.3
+	map.get_viewport().push_input(pinch, true)
+	assert_almost_eq(map.zoom, before * 1.3, 0.001)
+	assert_almost_eq(_town(map, "mezopotamia"), at, Vector2.ONE * 0.1)
+	var swipe := InputEventPanGesture.new()
+	swipe.position = at
+	swipe.delta = Vector2(2, 1)
+	map.get_viewport().push_input(swipe, true)
+	assert_lt(_town(map, "mezopotamia").x, at.x)
+	assert_lt(_town(map, "mezopotamia").y, at.y)
+
+func test_zoom_and_pan_stay_within_the_map() -> void:
+	for extent: Vector2 in [Vector2(1232, 578), Vector2(1552, 758), Vector2(500, 900)]:
+		var map := await _view(_make_state(), extent)
+		for factor: float in [0.001, 1000.0]:
+			map.zoom_at(Vector2(10, 10), factor)
+			for by: Vector2 in [Vector2(1e6, 1e6), Vector2(-1e6, -1e6)]:
+				map.pan(by)
+				var world := Rect2(map.to_view(Vector2.ZERO), MapGeometry.shared().size * map.zoom).grow(0.5)
+				assert_true(world.encloses(Rect2(Vector2.ZERO, map.size)), "%s ×%s" % [extent, factor])
+		assert_almost_eq(map.zoom / map.min_zoom(), MapView.MAX_ZOOM_RATIO, 0.01)
+
+func test_the_game_starts_at_the_players_provinces() -> void:
+	for player_id: String in UIConstants.MAP_COLORS:
+		var state := _make_state(player_id)
+		var map := await _view(state)
+		for p: Province in state.province_graph.provinces_with_owner(player_id):
+			assert_true(Rect2(Vector2.ZERO, map.size).has_point(_town(map, p.id)), p.id)
+		assert_gt(map.zoom, map.min_zoom() * 1.1, "%s: to nie widok całej mapy" % player_id)
+
+func test_refresh_and_resize_keep_the_view() -> void:
+	var map := await _view(_make_state())
+	map.zoom_at(Vector2(300, 200), 1.7)
+	var town := _town(map, "mekka")
+	map.refresh()
+	assert_eq(_town(map, "mekka"), town)
+	var zoom := map.zoom
+	map.size += Vector2(10, 0)
+	assert_eq(map.zoom, zoom)
+	map.show_whole_map()
+	map.size = Vector2(1600, 900)
+	assert_almost_eq(map.zoom, map.min_zoom(), 0.001)
+	var world := Rect2(map.to_view(Vector2.ZERO), MapGeometry.shared().size * map.zoom).grow(0.5)
+	assert_true(world.encloses(Rect2(Vector2.ZERO, map.size)), "większe okno nie odsłania pustki")
+
+func test_reveal_moves_a_covered_town_out_of_the_panel() -> void:
+	var map := await _view(_make_state())
+	map.covered_right = 330.0
+	map.pan(Vector2(map.size.x - 100.0, 200) - _town(map, "mezopotamia"))
+	map.reveal("mezopotamia")
+	assert_lte(_town(map, "mezopotamia").x, map.size.x - 330.0)
+
+func test_the_focused_town_is_always_on_screen() -> void:
+	var map := await _view(_make_state())
+	map.zoom_at(Vector2.ZERO, 1000.0)
+	for id: String in ["jemen", "nowogrod", "karthago"]:
+		map.get_node_for_id(id).get_node("%ClickArea").grab_focus()
+		assert_true(Rect2(Vector2.ZERO, map.size).has_point(_town(map, id)), id)
+
+func test_leaving_the_tab_ends_dragging() -> void:
+	var map := await _view(_make_state())
+	var from := _town(map, "mezopotamia")
+	_button(map, from, true)
+	_move(map, from + Vector2(-50, 0), Vector2(-50, 0))
+	map.hide()
+	map.show()
+	var town := _town(map, "mezopotamia")
+	_move(map, from + Vector2(-90, 0), Vector2(-40, 0))
+	assert_eq(_town(map, "mezopotamia"), town)
+
+func test_buttons_and_keys_change_the_view() -> void:
+	var map := await _view(_make_state())
+	var home := map.zoom
+	map.get_node("%WholeMapButton").emit_signal("pressed")
+	assert_almost_eq(map.zoom, map.min_zoom(), 0.001)
+	map.get_node("%ZoomInButton").emit_signal("pressed")
+	assert_almost_eq(map.zoom, map.min_zoom() * MapView.ZOOM_STEP, 0.001)
+	map.get_node("%ZoomOutButton").emit_signal("pressed")
+	assert_almost_eq(map.zoom, map.min_zoom(), 0.001)
+	map.get_node("%HomeButton").emit_signal("pressed")
+	assert_almost_eq(map.zoom, home, 0.001)
+	map.grab_focus()
+	map.show_whole_map()
+	map.zoom_at(map.size * 0.5, 3.0)
+	var steps := {KEY_RIGHT: Vector2.LEFT, KEY_LEFT: Vector2.RIGHT, KEY_DOWN: Vector2.UP, KEY_UP: Vector2.DOWN}
+	for code: Key in steps:
+		var town := _town(map, "mezopotamia")
+		_key(map, code)
+		assert_almost_eq(_town(map, "mezopotamia"), town + steps[code] * MapView.PAN_STEP, Vector2.ONE * 0.1)
+	var zoom := map.zoom
+	_key(map, KEY_EQUAL)
+	assert_almost_eq(map.zoom, zoom * MapView.ZOOM_STEP, 0.001)
+	_key(map, KEY_MINUS)
+	assert_almost_eq(map.zoom, zoom, 0.001)
+
+func test_closer_view_shows_the_denser_terrain() -> void:
+	var map := await _view(_make_state())
+	map.show_whole_map()
+	assert_true(map.get_node("%FarSymbols").visible)
+	assert_false(map.get_node("%NearSymbols").visible)
+	map.zoom_at(map.size * 0.5, 4.0)
+	assert_false(map.get_node("%FarSymbols").visible)
+	assert_true(map.get_node("%NearSymbols").visible)
+
+func test_visible_names_do_not_overlap_and_the_selected_one_stays() -> void:
+	var map := await _view(_make_state())
+	map.show_whole_map()
+	map.set_selected_id("gnieszno")
+	assert_true(map.get_node_for_id("gnieszno").name_visible)
+	var shown: Array[Rect2] = []
+	for id: String in map.province_ids():
+		var node := map.get_node_for_id(id)
+		if node.name_visible:
+			var rect := node.name_rect()
+			rect.position += _town(map, id)
+			assert_false(shown.any(func(o: Rect2) -> bool: return o.intersects(rect)), id)
+			shown.append(rect)
+	assert_gt(shown.size(), 10)
+	var label: Label = map.get_node_for_id("mekka").get_node("%NameLabel")
+	assert_gte(label.get_theme_font_size("font_size"), 11)
+
+# ---------- oznaczenia ----------
+
+func test_occupation_names_the_occupier_and_ends_with_the_war() -> void:
 	var state := _make_state()
-	add_child_autofree(state)
-	var mv := await _instance_view(state)
-	assert_true(mv.has_edge("mekka", "lewant"))
-	assert_true(mv.has_edge("mekka", "arabia_polnocna"))
-	assert_true(mv.has_edge("mekka", "jemen"), "Po Plan 15 mekka↔jemen to valid edge")
+	var war := War.new()
+	war.attacker_id = "islam"
+	war.defender_id = EAST
+	war.state = "BATTLING"
+	war.contested_provinces = ["lewant", "mezopotamia"]	# własna ziemia napastnika to wpis nieaktualny
+	state.active_wars.append(war)
+	var map := await _view(state)
+	assert_eq(map.occupier_of("lewant"), "islam")
+	assert_eq(map.occupier_of("mezopotamia"), "")
+	war.contested_provinces.clear()
+	war.counter_provinces = ["mezopotamia"]
+	map.refresh()
+	assert_eq(map.occupier_of("lewant"), "")
+	assert_eq(map.occupier_of("mezopotamia"), EAST)
+	war.state = "ENDED"
+	map.refresh()
+	assert_eq(map.occupier_of("mezopotamia"), "")
 
-func test_view_emits_province_selected_on_node_click():
+func test_threat_comes_from_the_strongest_foreign_pressure() -> void:
 	var state := _make_state()
-	add_child_autofree(state)
-	var mv := await _instance_view(state)
-	watch_signals(mv)
-	var mekka_node: ProvinceNode = mv.get_node_for_id("mekka")
-	mekka_node.get_node("%ClickArea").emit_signal("pressed")
-	assert_signal_emitted_with_parameters(mv, "province_selected", ["mekka"])
-	assert_true(mekka_node.is_selected)
-
-func test_view_selection_clears_previous():
+	var province: Province = state.province_graph.get_province("egipt")
+	province.pressure = {"coptic_christianity": 99.0, EAST: 70.0, "islam": 90.0}
+	var map := await _view(state)
+	assert_eq(map.threat_level("egipt"), "alert")
+	assert_eq(map.threat_of("egipt"), "islam")
+
+func test_the_threat_ring_starts_behind_the_selection_ring() -> void:
+	for line_scale: float in [0.2, 1.0, 2.25]:
+		var threat_edge := MapProvinceLayer.threat_inset(line_scale) - MapProvinceLayer.THREAT_WIDTH * 0.5 * line_scale
+		assert_gte(threat_edge + 0.001, MapProvinceLayer.SELECTED_WIDTH * 0.5 * line_scale)
+	var map := await _view(_make_state())
+	map.show_whole_map()
+	for id: String in map.province_ids():
+		var inset := MapProvinceLayer.threat_inset(map.get_node("%Marks").line_scale)
+		assert_gt(MapGeometry.shared().inset(id, inset).size(), 0, "%s: obwódka mieści się z daleka" % id)
+
+func test_a_new_owner_changes_the_town_after_refresh() -> void:
 	var state := _make_state()
-	add_child_autofree(state)
-	var mv := await _instance_view(state)
-	mv.set_selected_id("mekka")
-	assert_true(mv.get_node_for_id("mekka").is_selected)
-	mv.set_selected_id("lewant")
-	assert_false(mv.get_node_for_id("mekka").is_selected)
-	assert_true(mv.get_node_for_id("lewant").is_selected)
+	var map := await _view(state)
+	state.province_graph.get_province("lewant").change_owner("islam")
+	await get_tree().process_frame
+	var drawn := {}
+	var parts := {"ziemia": map.get_node("%Fill"), "miasto": map.get_node_for_id("lewant")}
+	for part: String in parts:
+		parts[part].draw.connect(func() -> void: drawn[part] = true)
+	map.refresh()
+	await get_tree().process_frame
+	assert_eq(map.owner_of("lewant"), "islam")
+	assert_eq(drawn.size(), 2, "ziemia i miasto rysują się od nowa: %s" % drawn)
diff --git a/tests/ui/test_province_node.gd b/tests/ui/test_province_node.gd
index 9cc0f5e..21a3574 100644
--- a/tests/ui/test_province_node.gd
+++ b/tests/ui/test_province_node.gd
@@ -2,54 +2,39 @@ extends GutTest
 
 const ProvinceNodeScene := preload("res://scenes/ui/map/ProvinceNode.tscn")
 
-func _make_province(id: String, owner: String, display: String, pos: Vector2) -> Province:
+func _instance_node(owner: String = "islam") -> ProvinceNode:
 	var p := Province.new()
-	p.id = id
+	p.id = "mekka"
 	p.owner = owner
-	p.display_name = display
-	p.position = pos
-	p.neighbors = []
-	return p
-
-func _instance_node(prov: Province) -> ProvinceNode:
+	p.display_name = "Mekka"
 	var pn: ProvinceNode = ProvinceNodeScene.instantiate()
 	add_child_autofree(pn)
+	pn.set_province(p)
 	await get_tree().process_frame
-	pn.set_province(prov)
 	return pn
 
-func test_node_renders_display_name():
-	var prov := _make_province("mekka", "arabian_paganism", "Mekka", Vector2(420, 420))
-	var pn := await _instance_node(prov)
-	assert_eq(pn.get_node("%NameLabel").text, "Mekka")
-
-func test_node_position_set_from_province():
-	var prov := _make_province("mekka", "arabian_paganism", "Mekka", Vector2(420, 420))
-	var pn := await _instance_node(prov)
-	assert_eq(pn.position, Vector2(420, 420))
-
-func test_node_color_from_religion_palette():
-	var prov := _make_province("mekka", "islam", "Mekka", Vector2(420, 420))
-	var pn := await _instance_node(prov)
-	var poly: Polygon2D = pn.get_node("%Polygon")
-	assert_eq(poly.color, UIConstants.RELIGION_COLORS["islam"])
+func test_node_renders_display_name() -> void:
+	assert_eq((await _instance_node()).get_node("%NameLabel").text, "Mekka")
 
-func test_node_click_emits_pressed():
-	var prov := _make_province("mekka", "islam", "Mekka", Vector2(420, 420))
-	var pn := await _instance_node(prov)
+func test_the_button_emits_pressed() -> void:
+	var pn := await _instance_node()
 	watch_signals(pn)
 	pn.get_node("%ClickArea").emit_signal("pressed")
 	assert_signal_emitted_with_parameters(pn, "pressed", ["mekka"])
 
-func test_node_selection_toggles_outline():
-	var prov := _make_province("mekka", "islam", "Mekka", Vector2(420, 420))
-	var pn := await _instance_node(prov)
-	var outline: Line2D = pn.get_node("%Outline")
-	pn.set_selected(true)
-	assert_true(pn.is_selected)
-	assert_eq(outline.width, UIConstants.MAP_NODE_OUTLINE_WIDTH_SELECTED)
-	assert_eq(outline.default_color, UIConstants.MAP_NODE_OUTLINE_SELECTED)
-	pn.set_selected(false)
-	assert_false(pn.is_selected)
-	assert_eq(outline.width, UIConstants.MAP_NODE_OUTLINE_WIDTH_DEFAULT)
-	assert_eq(outline.default_color, UIConstants.MAP_NODE_OUTLINE_DEFAULT)
+func test_place_keeps_the_town_in_place_and_its_size_on_screen() -> void:
+	var pn := await _instance_node()
+	for zoom: float in [0.5, 1.0, 3.0]:
+		pn.place(Vector2(700, 300), zoom)
+		assert_almost_eq(pn.position + ProvinceNode.ICON_CENTER * pn.scale, Vector2(700, 300), Vector2.ONE * 0.01)
+		assert_almost_eq(pn.scale.x * zoom, 1.0, 0.001)
+
+func test_every_religion_and_a_schism_can_be_drawn() -> void:
+	for religion: String in UIConstants.MAP_COLORS.keys() + ["islam_sunni_schizma", "unknown"]:
+		var pn := await _instance_node(religion)
+		assert_true(pn.is_inside_tree(), religion)
+
+func test_a_schism_differs_from_its_parent_on_the_map() -> void:
+	assert_eq(UIConstants.map_color("islam"), UIConstants.MAP_COLORS["islam"])
+	assert_ne(UIConstants.map_color("islam_sunni_schizma"), UIConstants.map_color("islam"))
+	assert_eq(UIConstants.base_religion("islam_sunni_schizma"), "islam")
diff --git a/tests/ui/test_province_war_actions.gd b/tests/ui/test_province_war_actions.gd
index 8997995..00cd007 100644
--- a/tests/ui/test_province_war_actions.gd
+++ b/tests/ui/test_province_war_actions.gd
@@ -27,7 +27,9 @@ func _select(shell: MainShell, province_id: String) -> ProvinceActions:
 	var tab: MapTab = shell.get_node("%MapTab")
 	tab.get_node("%MapView").get_node_for_id(province_id).get_node("%ClickArea").emit_signal("pressed")
 	await get_tree().process_frame
-	return tab.get_node("%DetailPanel").get_node("%Actions")
+	var actions: ProvinceActions = tab.get_node("%DetailPanel").get_node("%Actions")
+	InputGuard.expire(actions)	# otwarcie panelu blokuje kliknięcia (test_map_layout.gd)
+	return actions
 
 func _press(actions: ProvinceActions, button: String) -> void:
 	actions.get_node("%" + button).emit_signal("pressed")
````

- [ ] **Step 3:** `godot --headless --path . --import`, potem TEST — PASS, 95 skryptów, 1486 testów.
- [ ] **Step 4:** `grep -rn 'has_edge\|MAP_EDGE\|MAP_NODE_OUTLINE\|MAP_CANVAS_SIZE' scripts tests scenes` — pusto. Commit `feat: ilustrowana mapa z przybliżaniem i wysuwanym panelem (spec 24a)`.

### Task 5: Prawdziwe okno i dokumentacja

**Files:**
- Modify: `CLAUDE.md`
- Poza repo: `/tmp/s24-check.gd`, zrzuty w `cmux-assets/spec-24-map-a/`

- [ ] **Step 1: Zapisz skrypt** jako `/tmp/s24-check.gd`:

````gdscript
extends SceneTree
# Spec 24a: prawdziwe okno, prawdziwe zdarzenia myszy i klawiatury, zrzuty i płynność.
# godot --path . -s /tmp/s24-check.gd -- KATALOG_ZRZUTOW SZEROKOSC WYSOKOSC

var _dir := ""
var _tag := ""
var _errors := 0
var _shell: Control
var _tab: MapTab
var _map: MapView
var _panel: Control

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

func _button(at: Vector2, down: bool, index := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = index
	event.pressed = down
	root.push_input(event, true)

# Bez puszczenia kółka następne kliknięcie trafia w element spod kółka.
func _wheel(at: Vector2) -> void:
	_button(at, true, MOUSE_BUTTON_WHEEL_UP)
	_button(at, false, MOUSE_BUTTON_WHEEL_UP)

func _move(at: Vector2, relative := Vector2.ZERO) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.relative = relative
	root.push_input(event, true)

func _click(at: Vector2) -> void:
	_move(at)
	_button(at, true)
	_button(at, false)
	await _frames(3)

func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)
	await _frames(3)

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
	print(_tag, " ", label, ": średnio ", roundi(1e6 * times.size() / sum), " kl/s, 95% klatek do ",
		times[int(times.size() * 0.95)] / 1000.0, " ms, najgorsza ", times[-1] / 1000.0, " ms")
	_check(1e6 * times.size() / sum >= 60.0, label + " poniżej 60 kl/s")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)

func run(extent: Vector2i) -> void:
	await _frames(2)
	root.size = extent
	var gs: Node = load("res://scripts/engine/GameState.gd").new()
	root.add_child(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("eastern_christianity", ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	graph.get_province("anatolia").pressure["islam"] = 90.0
	graph.get_province("egipt").pressure["eastern_christianity"] = 70.0
	graph.get_province("lewant").pressure["zoroastrianism"] = 70.0
	var war := WarManager.new().declare_war("islam", "eastern_christianity", "border_dispute", gs)
	war.contested_provinces.append("lewant")
	var start := Time.get_ticks_msec()
	_shell = load("res://scenes/ui/MainShell.tscn").instantiate()
	root.add_child(_shell)
	_shell.bind_state(gs)
	_shell.set_current_tab("map")
	await _frames(1)
	print(_tag, " wczytanie ", Time.get_ticks_msec() - start, " ms")
	await _frames(20)
	_tab = _shell.get_node("%MapTab")
	_map = _tab.get_node("%MapView")
	_panel = _tab.get_node("%DetailPanel")
	_check(_map.get_global_rect() == _tab.get_global_rect(), "mapa nie wypełnia zakładki")
	_check(not _panel.visible, "panel otwarty na starcie")
	await _shot("1-start")

	await _click(_town("armenia"))
	_check(_panel.visible and _panel.current_province_id == "armenia", "kliknięcie nie otwiera panelu")
	_check(_town("armenia").x < _panel.global_position.x, "miasto pod panelem")
	await _shot("2-panel")
	var zoom := _map.zoom
	_wheel(_panel.get_global_rect().get_center())
	await _frames(2)
	_check(_map.zoom == zoom, "kółko na panelu przybliża mapę")
	await _click(_tab.get_node("%CloseButton").get_global_rect().get_center())
	_check(not _panel.visible, "× nie zamyka panelu")

	await _click(_town("anatolia"))
	_check(_panel.visible, "panel Anatolii się nie otworzył")
	await _key(KEY_ESCAPE)
	_check(not _panel.visible, "Esc nie zamyka panelu")

	var from := _town("lewant")
	_button(from, true)
	_move(from + Vector2(-30, 0), Vector2(-30, 0))
	_move(from + Vector2(-60, 0), Vector2(-30, 0))
	_button(from + Vector2(-60, 0), false)
	await _frames(2)
	_check(not _panel.visible, "przeciągnięcie wybrało prowincję")
	_check(_town("lewant").distance_to(from + Vector2(-60, 0)) < 1.0, "mapa nie podąża za kursorem")

	var before := _town("lewant")
	_wheel(before)
	await _frames(2)
	_check(_map.zoom > zoom and _town("lewant").distance_to(before) < 1.0, "kółko nie przybliża do kursora")

	await _click(_tab.get_node("%MapView").get_node("%WholeMapButton").get_global_rect().get_center())
	_check(is_equal_approx(_map.zoom, _map.min_zoom()), "Cała mapa nie działa")
	await _shot("3-cala")
	await _click(_town("lewant"))
	await _shot("5-trzy-oznaczenia")
	await _key(KEY_ESCAPE)
	await _click(_town("persepolis"))
	_check(_panel.visible, "panel Persepolis się nie otworzył")
	_check(_town("persepolis").x < _panel.global_position.x, "z daleka Persepolis pod panelem")
	await _key(KEY_ESCAPE)
	await _click(_town("egipt"))
	_check(_panel.visible, "panel Egiptu się nie otworzył")
	await _click(_map.global_position + _map.to_view(Vector2(200, 600)))
	_check(not _panel.visible, "kliknięcie w morze nie zamyka panelu")
	await _fps("cała mapa, przesuwanie", func(i: int) -> void: _map.pan(Vector2(0, 4 if i % 20 < 10 else -4)))	# w poziomie nie ma zapasu
	await _fps("przybliżanie", func(i: int) -> void: _map.zoom_at(_map.size * 0.5, 1.02 if i < 75 else 1.0 / 1.02))
	_map.show_whole_map()
	_map.zoom_at(_map.to_view(MapGeometry.shared().town("mezopotamia")), 4.6)
	await _shot("4-blisko")
	await _fps("blisko, przesuwanie", func(i: int) -> void: _map.pan(Vector2(8 if i % 40 < 20 else -8, 0)))
	print(_tag, " KONIEC, błędów: ", _errors)
	quit(mini(_errors, 1))
````

- [ ] **Step 2: Uruchom w obu rozmiarach,** po kolei, bez innych testów w tle:

```bash
for s in "1280 720" "1600 900"; do (godot --path . -s /tmp/s24-check.gd -- "$PWD/cmux-assets/spec-24-map-a" ${=s} > /tmp/s24-check-${s%% *}.log 2>&1 & P=$!; for i in {1..30}; do kill -0 $P 2>/dev/null || break; sleep 1; done; kill $P 2>/dev/null); done; grep -hE 'BŁĄD|ERROR|kl/s|KONIEC' /tmp/s24-check-*.log
```

Expected: dwa razy `KONIEC, błędów: 0`, wszędzie ponad 60 kl/s (prototyp: 110–120). Brak linii `KONIEC` to błąd, nie sukces.

- [ ] **Step 3: Obejrzyj wszystkie 10 zrzutów.** Mają być widoczne: teren, pasy okupacji na Lewancie, zielona obwódka zagrożenia Anatolii (pulsuje, więc na części zrzutów jest blada), gwiazdy świętych miejsc, na zrzucie 5 trzy oznaczenia Lewantu naraz (okupacja, zagrożenie, wybór), panel Armenii z × obok, czytelne nazwy bez nakładania. Kształtu i kolorów oznaczeń nie pilnuje żaden test, więc ta kontrola jest jedyna.
- [ ] **Step 4: Dokumentacja**

````diff
diff --git a/CLAUDE.md b/CLAUDE.md
index 5c4ea8f..53761ca 100644
--- a/CLAUDE.md
+++ b/CLAUDE.md
@@ -13,7 +13,7 @@ User-facing text, comments, commit messages, and specs are in **Polish**. Code i
 Test runner (GUT — Godot Unit Testing addon at `addons/gut/`):
 
 ```bash
-# Full suite (currently 1455 tests)
+# Full suite (currently 1486 tests)
 godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
 
 # Single test file (use res:// absolute path — relative names may not be picked up)
@@ -39,7 +39,7 @@ Godot resolves `class_name` declarations via `.godot/global_script_class_cache.c
 
 The engine layer is split into **data classes** (resources/data containers — `Religion`, `Province`, `Faction`, `War`, `RelationState`, `Coalition`, `MissionaryMission`, `Idea`, `DefeatEvent`, `PeaceOffer`, `PreacherMission`, `ProvinceGraph`) and **stateless Manager classes** (`TurnManager`, `WarManager`, `DiplomacyManager`, `DoctrineManager`, `SchismManager`, `VictoryManager`, `PreacherManager`, `ProposalManager`, `SupportManager`, `CoalitionManager`). Managers extend `RefCounted`, hold no state, and are instantiated per call (`var wm := WarManager.new()`). They take `state: Node` (GameState) as their first parameter and mutate it.
 
-- **`TurnManager.process_turn(state)`** — orchestrates the end-of-turn pipeline in fixed order: clear `pending_peace_offers`, `pending_condemnations`, `pending_proposals`, `pending_coalition_invites`, refuse unanswered `pending_support_calls`, clear `turn_events` (świeże zdarzenia z `PLAYER_TURN_KINDS` zostają) → idea expiry → passive pressure → holy site prestige → faction tensions → NPC faction responses → schisms → preachers (missions, pressure decay, NPC defence, conversion) → NPC scholar dispatch → NPC preacher dispatch → scholar missions → believer exodus → war weariness decay → peace prestige → active wars → NPC defeat resolution → NPC strikes (attacker, then defender) → NPC peace offers → NPC war declarations → NPC interdicts → NPC coalitions → NPC diplomacy → missionaries → diplomacy → resources → vassal revolts → `state.advance_turn()` → VictoryManager.check. Loaders (`ReligionLoader`, `ProvinceLoader`) parse JSON fixtures from `data/` (e.g. `provinces_historical.json` — 19 provinces with hand-authored `position{x,y}` for map rendering).
+- **`TurnManager.process_turn(state)`** — orchestrates the end-of-turn pipeline in fixed order: clear `pending_peace_offers`, `pending_condemnations`, `pending_proposals`, `pending_coalition_invites`, refuse unanswered `pending_support_calls`, clear `turn_events` (świeże zdarzenia z `PLAYER_TURN_KINDS` zostają) → idea expiry → passive pressure → holy site prestige → faction tensions → NPC faction responses → schisms → preachers (missions, pressure decay, NPC defence, conversion) → NPC scholar dispatch → NPC preacher dispatch → scholar missions → believer exodus → war weariness decay → peace prestige → active wars → NPC defeat resolution → NPC strikes (attacker, then defender) → NPC peace offers → NPC war declarations → NPC interdicts → NPC coalitions → NPC diplomacy → missionaries → diplomacy → resources → vassal revolts → `state.advance_turn()` → VictoryManager.check. Loaders (`ReligionLoader`, `ProvinceLoader`) parse JSON fixtures from `data/` (e.g. `provinces_historical.json` — 26 provinces with neighbors; shapes live in `map_geometry.json`).
 - **Engine constants are tunable knobs** in each manager (`DiplomacyManager.ALLIANCE_PRESTIGE_COST`, `MISSIONARIES_EXCLUSIVITY_BLOCK`, etc.). Tests and UI **reference these constants directly** rather than hardcoding values — when thresholds shift, the dependent code stays correct.
 
 ### UI architecture
@@ -49,7 +49,7 @@ The engine layer is split into **data classes** (resources/data containers — `
 - **Refresh model:** every component has `bind_state(state)` and `refresh()`. After engine mutations, the chain `state_changed` signal → `MainShell.refresh()` → tab refresh causes a full rerender (no dirty-tracking). MapTab's `ProvinceDetailPanel` additionally refreshes itself on `war_declared` / `missionaries_sent` for immediate feedback.
 - **Identifier language:** all code identifiers (class names, file names, variables, signal names, religion/trait/faction/doctrine IDs) are English. Polish appears only in user-facing strings (`Label.text`, `display_name` in JSON), comments, commit messages, and `docs/` specs/plans.
 - **End-of-game flow:** `MainShell` instancjonuje `GameOverDialog` (scripts/ui/dialogs/) gdy `state.game_outcome != null` (gra wygrana) lub gracz dostał `defeated_at_turn != -1` (Plan 12). Przycisk End Turn dezaktywuje się przy game_outcome oraz gdy otwarte jest okienko decyzji wojennej (`WarDecisionDialog`). Plan 13 (`docs/superpowers/specs/13-victory-extensions-design.md`) rozszerza Plan 12 o D3 schizma totalna (3 frakcje w fazie 3 przez 2 tury) i 3 unikalne warunki wygranej: Reformacja Apostolska (Chrześcijaństwo Zachodnie), Dharmiczna Trwałość (Hinduizm), Środkowa Droga Globalna (Buddyzm). Plan 14 (`docs/superpowers/specs/14-coptic-citadel-design.md`) dodaje unikalny warunek "Cytadela Pustelnicza" dla Koptyjskiego Kościoła + 4 nowe prowincje (aleksandria, abisynia, libia, karthago). Plan 15 (`docs/superpowers/specs/15-ghost-edges-cleanup-design.md`) zamyka 3 pozostałe ghost edges przez dodanie prowincji jemen, italia_polnocna, tracja. Plan 16 (`docs/superpowers/specs/16-arabian-submission-design.md`) dodaje unikalny warunek "Przyjęcie Islamu" dla Religii Arabskich (doktrynalna mimikra profilu islamskiego: A≥65, B≥60, C≤35, D≥70 + mekka + 3 frakcje, przez 15 tur). Plan 17 (`docs/superpowers/specs/17-slavic-sacred-groves-design.md`) dodaje 7 prowincji Slavic heartland (arkona, gnieszno, morawy, panonia, gardariki, nowogrod, kijow) i unikalny warunek "Ziemia Świętych Gajów" dla Religii Słowiańskich (kontrola wszystkich 7 + A≤30, B≤30 przez 20 tur) — mapa ma teraz 26 prowincji. Plan 18 (`docs/superpowers/specs/18-npc-doctrine-ai-design.md`) — pierwsza implementacja AI: NPC religie dispatchują scholarów i auto-resolve ideas via faction-weighted heuristic. Nowa klasa `AIManager` (stateless, RefCounted, RNG injection dla testów). `TurnManager` ma `set_ai_override` setter dla test isolation. Plan 19 (`docs/superpowers/specs/19-war-ai-attack-design.md`) — pierwsza war AI: NPC atakujący wykonują `attack_province` per turn (cel musi graniczyć z atakującym — sąsiedztwo jest wymagane od spec 23; od etapu 7a uderza też obrońca, a odbicie własnej prowincji nie wymaga granicy). Brak NPC declarations/peace (Plan 20+). Plan 20 (`docs/superpowers/specs/20-war-ai-declare-peace-design.md`) — NPC proaktywnie deklarują wojny (tension >= 70 + pełne guards, od etapu 7b także szansa co najmniej `AI_WAR_MIN_WIN_CHANCE` w najlepszym ataku) i oferują pokój kontekstowo (attacker: contested OR weariness > 70; defender: weariness > 60; od etapu 7a okupant, także obrońca, żąda aneksji od razu i proponuje pierwszy). NPC rozstrzyga swoje klęski od spec 23 (`TurnManager._npc_resolve_defeats`); smart CB + forced_council — Plan 21+. Plan 21 (`docs/superpowers/specs/21-trust-bootstrap-design.md`) — bootstrap `theological_trust` przez asymetryczny drift do per-pair `affinity` (3-tier: same=35, related=20, cross=5, Iranian-bridge model). Religia ma nowe pole `religious_family` (4 rodziny: abrahamic, iranian, dharmic, pagan). Drift +0.5/turn aplikowany w `_process_diplomacy`. Bootstrap odblokowuje misjonarzy (>30) organicznie po ~70 turach dla same-family; suzerainty i sobór wymagają zaufania >40, a od etapu 6b (spec 23) NPC inicjują je same. Plan 22 (`docs/superpowers/specs/22-economic-cooperation-bootstrap-design.md`) — bootstrap `economic_cooperation` przez asymetryczny drift do per-pair geographic affinity (3-tier z liczby par sąsiadujących prowincji: strong border 3+ → 30, limited 1-2 → 15, no contact → 5). Drift +0.5/turn aplikowany w `_process_diplomacy` **wewnątrz war guard** (różnica od Plan 21 trust drift, który pozostaje poza war guard — handel rozpada się podczas wojny, dogmat nie). Bootstrap aktywuje econ-path do alliance threshold (60) jako realny budżet (po suzerainty: 30+20=50), a od etapu 6b (spec 23) sojusz mogą zawrzeć także same NPC.
-- **Map rendering** (`scripts/ui/map/`) uses a node graph: `MapView` is a Control container with two child Control layers (EdgesLayer / NodesLayer, `mouse_filter` IGNORE/PASS). Each `ProvinceNode` is a Polygon2D + Line2D outline + Label + transparent Button "ClickArea" (size: `UIConstants.MAP_NODE_SIZE`). `MapView` scales `MapContent` to fit the available area; node positions are projected in `MapView._spawn_node` (with a few hand nudges per province). Edges are `Line2D` between province centroids. **Note:** `ProvinceNode` extends `Control` (not Node2D) so it nests cleanly inside MapView's Control hierarchy — putting Controls inside Node2D breaks input routing.
+- **Map rendering** (`scripts/ui/map/`, spec 24): `MapView` (Control) ma warstwy od dołu: `ground` → `fill` → `water` → `marks` → `alert` → `coast` → symbole terenu z `MapSymbols` (MultiMesh, zestaw `far` i `near`) → papier → miasta `ProvinceNode`; `ground`, `water` i `coast` to `MapTerrainLayer`, a `fill`, `marks` i `alert` to `MapProvinceLayer`. Mapa tylko odczytuje stan: `refresh()` zmienia kolory i oznaczenia, nigdy widoku (`zoom`, `_offset`). Kształty daje `MapGeometry.shared()` z `data/map_geometry.json`; tego pliku nie edytuj ręcznie, robi go `tools/map/generate_map_geometry.gd` z danych Natural Earth (polecenie w nagłówku skryptu). **Prowincje stykają się na mapie wtedy i tylko wtedy, gdy sąsiadują w `provinces_historical.json`;** wyjątkiem są dwa szlaki morskie. Pilnuje tego `test_map_geometry.gd`, więc zmiana sąsiedztwa albo nowa prowincja wymaga punktów w `SEEDS` generatora i nowego pliku. `position` w JSON-ie nie służy już mapie. Mysz obsługuje `MapView` (przycisk miasta `ClickArea` ją przepuszcza i służy klawiaturze). Kolory ziem bierz z `UIConstants.map_color`, nie z `religion_color`. Panel prowincji leży nad mapą w `MapTab`; zamyka go `close_panel()`, a po otwarciu jego przyciski czekają `LAYOUT_SHIFT_GUARD_MSEC` (test, który klika od razu, woła `InputGuard.expire`). **Note:** `ProvinceNode` extends `Control` (not Node2D) so it nests cleanly inside MapView's Control hierarchy — putting Controls inside Node2D breaks input routing.
 
 ### Project conventions
 
````

- [ ] **Step 5:** TEST — PASS, 95 / 1486. Commit `docs: mapa ze specu 24a w CLAUDE.md`.
- [ ] **Step 6:** Zgłoś użytkownikowi ścieżki zrzutów, liczbę testów, płynność i odstępstwa od planu.
