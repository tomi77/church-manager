# Etap 25b: nowe układy okien Świat, Wiara i Frakcje — plan wdrożenia

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Okna Świat, Wiara i Frakcje mają układ dopasowany do połowy ekranu: widać, co można zrobić, co to zmieni i dlaczego reszta jest niedostępna.

**Architecture:** Każda akcja w `ActionPanel` ma wiersz z przyciskiem i opisem, a wiersze dzielą się na dostępne i niedostępne. `MapView` wyróżnia ziemie religii wybranej w oknie Świat i oddaje mu kliknięcia w obce ziemie. `FaithTab` ma dwie strony, a kierunek zmiany doktryny wybiera się na czterech `AxisSlider`. `MainShell` pilnuje fokusu i blokady drugiego kliknięcia. Zasady gry się nie zmieniają.

**Tech Stack:** Godot 4.8, GDScript 2.0, GUT.

**Spec:** `docs/superpowers/specs/25-panels-design.md`, „Część 25b” i „Sprawdzenie”.

## Do decyzji użytkownika

Spec jest przyjęty. Plan rozstrzyga poniższe szczegóły; tak działa prototyp.

1. **Otwarcie okna Świat przesuwa mapę,** gdy nie widać żadnego miasta wybranej religii. Gdy któreś widać, mapa stoi.
2. **Własna ziemia przy otwartym oknie Świat** otwiera prowincję, a okno się zamyka. Obca ziemia tylko zmienia wybraną religię.
3. **Przyciski religii mają krótkie nazwy:** Zachód, Bizancjum, Koptowie, Arabowie, Słowianie. Zaufanie, gospodarka i napięcie każdej religii są w podpowiedzi jej przycisku, bo na liście nie ma już na nie miejsca.
4. **Okno Świat nadal się przewija,** gdy trwa wojna albo jest dużo niedostępnych akcji. Dostępne są zawsze wyżej.
5. **Wykres osi znika,** zastępują go suwaki. Przyciski edyktu i soborów podają liczby, np. „Edykt 75→70 (15⚑)”, a prognoza frakcji jest tabelą.
6. **Nowa idea sama przełącza okno Wiara** na „Uczeni i idee”.
7. **Frakcje mieszczą się bez przewijania,** gdy najwyżej jedna jest napięta. Przy trzech napiętych okno się przewija.
8. **W panelu prowincji teren i wierni są opisani słowami** („Teren: pustynia”) zamiast ikon w różnych stylach. Skutek akcji stoi nad przyciskiem, a powód blokady pod nim.
9. **Po okienku potwierdzenia cała gra nie przyjmuje kliknięć przez krótką chwilę,** bo okienko leży nad mapą i nad innymi przyciskami.

## Zasady

- Identyfikatory po angielsku, teksty UI, komentarze i commity po polsku z pełnymi znakami. Wcięcia tabulatorami. Węzły przez `%Name`. Sygnały przez `emit_signal("nazwa")`.
- Bloki `diff` są względem stanu po poprzednim zadaniu i pochodzą wprost z gita. Zapisz blok do pliku i nałóż przez `git apply PLIK`. Nowe pliki, także `.uid`, też są w blokach.
- Pliki `.uid` z bloków muszą zostać bez zmian po `--import`.
- Każdy commit kończy się pustą linią i stopką `Co-Authored-By` z instrukcji atrybucji sesji.
- `cmux-assets/` nie trafia do repo. Task 6 zapisuje tam tylko `cmux-assets/spec-25-panels-b/`; reszty nie ruszaj.
- **PLIK** oznacza test jednego pliku: `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gtest=res://ŚCIEŻKA -gexit`.
- **TEST** oznacza pełny zestaw w sześciu procesach naraz (około minuty). Nigdy nie uruchamiaj dwóch zestawów jednocześnie:

```bash
L=/tmp/s25b-gut; mkdir -p /tmp/s25b-gut; find $L -name '*.log' -delete; find tests/ui -name 'test_*.gd' | sort | sed 's|^|res://|' > $L/ui.txt; (godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests/engine -gexit > $L/engine.log 2>&1 & for i in 0 1 2 3 4; do T=$(awk "NR%5==$i" $L/ui.txt | paste -sd, -); godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gexit "-gtest=$T" > $L/ui$i.log 2>&1 & done; wait); grep -hE 'SCRIPT ERROR|Parse Error|Failed\]' $L/*.log | sort | uniq -c; cat $L/*.log | awk '/^Scripts/{s+=$2} /^Tests/{t+=$2} /^Passing Tests/{p+=$3} END{print "SUMA skrypty",s,"testy",t,"przechodzi",p}'
```

GUT po cichu pomija plik, który się nie parsuje, więc zawsze porównuj liczbę skryptów i testów z podaną w kroku. Stan wyjściowy: 106 skryptów, 1687 testów (Task 3 usuwa plik testów wykresu osi).

## Pliki

| Plik | Odpowiedzialność |
|---|---|
| `scripts/ui/world/ActionPanel.gd`, `.tscn` | wiersze akcji, podział na grupy, potwierdzenia |
| `scripts/ui/world/RelationBar.gd`, `RelationList.gd`, `RelationListItem.gd` | paski miar z progami i przyciski religii |
| `scripts/ui/dialogs/ConfirmPopup.gd`, `.tscn` | okienko potwierdzenia w stylu gry |
| `scripts/ui/map/MapView.gd`, `MapProvinceLayer.gd` | obrys ziem religii i wybór religii na mapie |
| `scripts/ui/faith/AxisSlider.gd`, `DoctrineActions.gd`, `FaithTab.gd` | suwaki osi, prognoza, dwie strony |
| `scripts/ui/factions/FactionCard.gd`, `FactionsTab.gd` | karty frakcji i skutki odpowiedzi |
| `scripts/ui/MainShell.gd` | połączenie okna z mapą, fokus i blokada kliknięć |

## Chunk 1: Świat

### Task 1: Układ okna Świat

Religie są siatką przycisków, trzy miary relacji paskami z najbliższym progiem, a każda akcja ma wiersz: przycisk i obok skutek albo powód blokady. Wiersze dzielą się na „Dostępne” i „Niedostępne” przez `move_child`, więc fokus zostaje. Wszystkie akcje kończą się przez `_finish`, który blokuje drugie kliknięcie. `ConfirmPopup` zastępuje systemowe okno potwierdzenia.

**Files:**
- `scenes/ui/dialogs/ConfirmPopup.tscn`
- `scenes/ui/world/ActionPanel.tscn`
- `scenes/ui/world/RelationBar.tscn`
- `scenes/ui/world/RelationList.tscn`
- `scenes/ui/world/RelationListItem.tscn`
- `scenes/ui/world/WorldTab.tscn`
- `scripts/ui/DiplomacyTexts.gd`
- `scripts/ui/UIConstants.gd`
- `scripts/ui/dialogs/ConfirmPopup.gd`
- `scripts/ui/world/ActionPanel.gd`
- `scripts/ui/world/ConflictSection.gd`
- `scripts/ui/world/RelationBar.gd`
- `scripts/ui/world/RelationList.gd`
- `scripts/ui/world/RelationListItem.gd`
- `scripts/ui/world/WorldTab.gd`
- `tests/ui/test_action_panel.gd`
- `tests/ui/test_conflict_section.gd`
- `tests/ui/test_diplomacy_texts.gd`
- `tests/ui/test_own_action_targets.gd`
- `tests/ui/test_relation_list.gd`
- `tests/ui/test_relation_list_item.gd`
- `tests/ui/test_world_tab.gd`
- `tests/ui/test_world_tab_integration.gd`

- [ ] **Step 1: Testy.** Nałóż blok:

````diff
diff --git a/tests/ui/test_action_panel.gd b/tests/ui/test_action_panel.gd
index a4c4830..e874edd 100644
--- a/tests/ui/test_action_panel.gd
+++ b/tests/ui/test_action_panel.gd
@@ -114,7 +114,7 @@ func test_the_second_click_of_a_double_click_does_not_confirm():
 	for i in 4:
 		await get_tree().process_frame
 	_push_click(viewport, p.get_node("%InterdictButton").get_global_rect().get_center())
-	var dialog: ConfirmationDialog = p.get_node("%ConfirmDialog")
+	var dialog: ConfirmPopup = p.get_node("%ConfirmDialog")
 	var timer: Timer = p._ok_guard
 	timer.paused = true	# drugie kliknięcie nie może ścigać się z zegarem
 	assert_true(dialog.visible)
@@ -522,10 +522,11 @@ func test_interdict_confirmation_warns_about_lost_protection_only_while_it_matte
 		state.current_turn = row[0]
 		state.provoked_by_player = {"western_christianity": true} if row[1] else {}
 		p.get_node("%InterdictButton").emit_signal("pressed")
-		var dialog: ConfirmationDialog = p.get_node("%ConfirmDialog")
+		var dialog: ConfirmPopup = p.get_node("%ConfirmDialog")
 		assert_eq(dialog.dialog_text.contains(ProvinceActions.AGGRESSION_WARNING), row[2], str(row))
 		await get_tree().process_frame
-		assert_true(dialog.size.x <= 1280 and dialog.size.y <= 720, "okno %s" % dialog.size)
+		var box: Vector2 = dialog.get_node("Center/Panel").size
+		assert_true(box.x <= 1280 and box.y <= 720, "okienko %s" % box)
 		dialog.hide()
 
 # Uraza wobec Zachodu do tury 15 (wyłącznie); trwa tura 10.
@@ -655,7 +656,7 @@ func test_the_break_in_patronage_is_announced_before_and_after_the_click():
 	west.suzerain_id = "islam"
 	DiplomacyManager.new().get_or_create_relation(state, "islam", west.id).theological_trust = 60.0
 	var p := await _instance(state, west.id)
-	var dialog: ConfirmationDialog = p.get_node("%ConfirmDialog")
+	var dialog: ConfirmPopup = p.get_node("%ConfirmDialog")
 	p.get_node("%ReleaseButton").emit_signal("pressed")
 	assert_string_contains(dialog.dialog_text, "napięcie spada o 10")
 	assert_string_contains(dialog.dialog_text, "Do patronatu możecie wrócić od tury 40.")
@@ -668,7 +669,7 @@ func test_the_break_in_patronage_is_announced_before_and_after_the_click():
 		assert_eq(p.get_node("%" + button).tooltip_text, "Po rozstaniu możecie wrócić do patronatu od tury 40.")
 	state.current_turn = 40
 	p.refresh()
-	assert_false(p.get_node("%TermsLabel").text.contains("Po rozstaniu"))
+	assert_false(p.get_node("%VassalPatronButton").tooltip_text.contains("Po rozstaniu"))
 	state.get_player_religion().suzerain_id = west.id
 	p.refresh()
 	p.get_node("%RenounceButton").emit_signal("pressed")
@@ -684,3 +685,107 @@ func test_panel_shows_the_trait_of_the_selected_religion() -> void:
 	state.get_religion("eastern_christianity").trait_id = ""
 	panel.refresh()
 	assert_false(label.visible, "religia ze schizmy nie ma cechy")
+
+func _rows(p: ActionPanel) -> Array:
+	return p.get_node("%Rows").get_children().filter(func(row: Control) -> bool: return row.visible)
+
+# Najpierw to, co można zrobić; obok każdego przycisku skutek albo powód blokady.
+func test_actions_are_split_into_available_and_blocked_with_a_text_each() -> void:
+	var state := _ready_to_act_state()
+	var p := await _instance(state, "western_christianity")
+	for prestige: int in [1000, 0]:
+		state.get_player_religion().prestige = prestige
+		p.refresh()
+		var rows := _rows(p)
+		var blocked := false
+		var counts := [0, 0]
+		assert_eq(rows[0], p.get_node("%AvailableLabel"))
+		for row: Control in rows.slice(1):
+			if row == p.get_node("%BlockedLabel"):
+				blocked = true
+				continue
+			var button: Button = row.get_child(0)
+			counts[int(blocked)] += 1
+			assert_eq(button.disabled, blocked, button.name)
+			assert_ne(row.get_child(1).text, "", button.name)
+			if blocked:
+				assert_eq(row.get_child(1).text, button.tooltip_text)
+		assert_gt(counts[0], 0)
+		assert_gt(counts[1], 0)
+
+func test_a_row_that_changes_groups_keeps_the_focus() -> void:
+	var state := _ready_to_act_state()
+	var p := await _instance(state, "western_christianity")
+	var button: Button = p.get_node("%InterdictButton")
+	button.grab_focus()
+	state.get_player_religion().prestige = 0
+	p.refresh()
+	assert_true(button.disabled)
+	assert_true(button.has_focus())
+
+func test_bars_show_the_value_and_the_nearest_threshold() -> void:
+	var state := _make_state()
+	add_child_autofree(state)
+	var rel := DiplomacyManager.new().get_or_create_relation(state, "islam", "western_christianity")
+	var p := await _instance(state, "western_christianity")
+	for row: Array in [[15.0, "misjonarze: ponad 30"], [35.0, "sobór: ponad 40"], [45.0, "sojusz: od 50"], [80.0, "sojusz: od 50"]]:
+		rel.theological_trust = row[0]
+		p.refresh()
+		assert_eq(p.get_node("%TrustBar").get_node("%Bar").value, row[0])
+		assert_eq(p.get_node("%TrustBar").get_node("%MarkLabel").text, row[1])
+	for row: Array in [[10.0, "sojusz: poniżej 50"], [90.0, "rozmowy: do 85"]]:
+		rel.military_tension = row[0]
+		p.refresh()
+		assert_eq(p.get_node("%TensionBar").get_node("%MarkLabel").text, row[1])
+	assert_eq(p.get_node("%EconomyBar").get_node("%MarkLabel").text, "sojusz: od 60")
+
+# Drugi klik dwukliku: wiersze przeszły między grupami, więc pod kursorem może leżeć inna akcja.
+func test_every_immediate_action_guards_the_next_click() -> void:
+	for action: String in ["AllianceButton", "MissionariesButton", "VassalPatronButton", "VassalClientButton", "council", "vassal_council"]:
+		var state := _vassal_council_state() if action == "vassal_council" else _ready_to_act_state()
+		var west: Religion = state.get_religion("western_christianity")
+		west.factions.clear()
+		west.axes = {"A": 40.0, "B": 50.0, "C": 50.0, "D": 50.0}
+		if action == "VassalPatronButton":
+			for province: Province in state.province_graph.provinces_with_owner("eastern_christianity"):
+				province.owner = "islam"
+			DiplomacyManager.new().get_or_create_relation(state, west.id, "slavic_paganism").military_tension = 80.0
+		var p := await _instance(state, west.id)
+		match action:
+			"council":
+				p.get_node("%EcuCouncilButton").pressed.emit()
+				p._council_picker.get_node("%AButton").pressed.emit()
+			"vassal_council":
+				p.get_node("%VassalCouncilButton").pressed.emit()
+				p._picker.executed.emit("A", 5.0)
+			_:
+				assert_false(p.get_node("%" + action).disabled, action)
+				p.get_node("%" + action).pressed.emit()
+		InputGuard.prolong(p)
+		var prestige: int = state.get_player_religion().prestige
+		p.get_node("%InterdictButton").pressed.emit()
+		assert_false(p.get_node("%ConfirmDialog").visible, action)
+		assert_eq(state.get_player_religion().prestige, prestige, action)
+
+func test_confirmation_names_the_action_covers_the_game_and_closes_with_escape() -> void:
+	var state := _ready_to_act_state()
+	var viewport := SubViewport.new()
+	viewport.size = Vector2i(1280, 720)
+	viewport.gui_embed_subwindows = true
+	add_child_autofree(viewport)
+	var p: ActionPanel = ActionPanelScene.instantiate()
+	viewport.add_child(p)
+	p.bind_state(state)
+	p.set_target("western_christianity")
+	var dialog: ConfirmPopup = p.get_node("%ConfirmDialog")
+	for row: Array in [["InterdictButton", "Rzuć interdykt"], ["RewanzButton", "Wypowiedz wojnę"]]:
+		InputGuard.expire(p)
+		p.get_node("%" + row[0]).pressed.emit()
+		assert_eq(dialog.get_ok_button().text, row[1])
+		assert_eq(Rect2i(dialog.position, dialog.size), Rect2i(0, 0, 1280, 720))
+		var event := InputEventKey.new()
+		event.keycode = KEY_ESCAPE
+		event.pressed = true
+		dialog.push_input(event)
+		assert_false(dialog.visible)
+	assert_eq(state.get_player_religion().prestige, 1000)
diff --git a/tests/ui/test_conflict_section.gd b/tests/ui/test_conflict_section.gd
index 55f8e67..c7b9a73 100644
--- a/tests/ui/test_conflict_section.gd
+++ b/tests/ui/test_conflict_section.gd
@@ -386,10 +386,9 @@ func _scroll(s: ConflictSection) -> ScrollContainer:
 
 func test_six_wars_leave_room_for_relations():
 	var shell := await _world_shell(_many_wars_state(6))
-	var detail: Control = shell.find_child("MasterDetail", true, false)
-	var rect := detail.get_global_rect()
+	var rect: Rect2 = shell.find_child("RelationList", true, false).get_global_rect()
 	assert_true(Rect2(0, 0, 1280, 720).encloses(rect), str(rect))
-	assert_gte(rect.size.y, 200.0)
+	assert_gte(720.0 - rect.position.y, 200.0)
 	var scroll := _scroll(shell.find_child("ConflictSection", true, false))
 	assert_not_null(scroll)
 	if scroll == null:
diff --git a/tests/ui/test_diplomacy_texts.gd b/tests/ui/test_diplomacy_texts.gd
index 5d2a424..d21ee33 100644
--- a/tests/ui/test_diplomacy_texts.gd
+++ b/tests/ui/test_diplomacy_texts.gd
@@ -32,6 +32,11 @@ func _panel(state: Node, target_id: String) -> ActionPanel:
 func _terms(panel: ActionPanel) -> String:
 	return panel.get_node("%TermsLabel").text
 
+# Skutek albo powód blokady obok przycisku.
+func _info(panel: ActionPanel, action: String) -> String:
+	var button: Button = panel.get_node("%%%sButton" % action)
+	return button.get_parent().get_child(1).text if button.visible else ""
+
 func _add_mission(state: Node, source_id: String, target_id: String) -> void:
 	var mission := MissionaryMission.new()
 	mission.initiator_id = source_id
@@ -47,12 +52,12 @@ func test_alliance_text_lists_all_three_paths_and_the_common_enemy() -> void:
 	for id: String in ["islam", EAST]:
 		dm.get_or_create_relation(state, id, COPTS).military_tension = 60.0
 	assert_eq(DiplomacyTexts.alliance(state, "islam", EAST),
-		"Nie zgodzi się: potrzeba zaufania od 50 (jest 34), ekonomii od 60 (jest 12.5) albo zaufania od 35 przy wspólnym wrogu (%s)."
+		"Nie zgodzi się: potrzeba zaufania od 50 (jest 34), gospodarki od 60 (jest 12.5) albo zaufania od 35 przy wspólnym wrogu (%s)."
 			% state.get_religion(COPTS).display_name)
 	# Obcinamy zamiast zaokrąglać, żeby wartość pod progiem nie wyglądała na spełniającą go.
 	rel.theological_trust = 34.9
 	rel.economic_cooperation = 59.96
-	assert_string_contains(DiplomacyTexts.alliance(state, "islam", EAST), "(jest 34.9), ekonomii od 60 (jest 59.9)")
+	assert_string_contains(DiplomacyTexts.alliance(state, "islam", EAST), "(jest 34.9), gospodarki od 60 (jest 59.9)")
 	rel.theological_trust = 35.0
 	assert_eq(DiplomacyTexts.alliance(state, "islam", EAST), "")
 
@@ -129,17 +134,17 @@ func test_panel_shows_terms_and_real_costs_before_the_click() -> void:
 	state.get_religion(EAST).axes["A"] = 70.0
 	dm.get_or_create_relation(state, "islam", EAST).theological_trust = 60.0
 	var panel := _panel(state, EAST)
-	assert_true(panel.get_node("%TermsLabel").visible)
-	for line: String in ["Sojusz: możliwe.", "Sobór: możliwe.", "Misjonarze: możliwe.", "Ty jako wasal: możliwe.",
-			"Ty jako patron: Nie zgodzi się: masz za mało prowincji"]:
-		assert_string_contains(_terms(panel), line)
-	assert_false(_terms(panel).contains("Brak kontaktu"))
+	for row: Array in [["Alliance", "Zgodzi się. Napięcie spada o 15."], ["EcuCouncil", "Zgodzi się. "],
+			["Missionaries", "Zaufanie wzrośnie za 3 tury."], ["VassalClient", "Ta religia zostaje Twoim patronem"],
+			["VassalPatron", "Nie zgodzi się: masz za mało prowincji"]]:
+		assert_string_starts_with(_info(panel, row[0]), row[1])
+	assert_false(panel.get_node("%TermsLabel").visible, "w kontakcie nie ma uwagi o cenach")
 	assert_eq(panel.get_node("%AllianceButton").text, "🔗 Sojusz (20⚑)")
-	assert_eq(panel.get_node("%TrustLabel").text, "Zaufanie 60")
+	assert_eq(panel.get_node("%TrustBar").get_node("%ValueLabel").text, "60")
 	dm.get_or_create_relation(state, "islam", EAST).theological_trust = 49.96
 	panel.refresh()
-	assert_eq(panel.get_node("%TrustLabel").text, "Zaufanie 49.9")
-	assert_string_contains(_terms(panel), "(jest 49.9)")
+	assert_eq(panel.get_node("%TrustBar").get_node("%ValueLabel").text, "49.9")
+	assert_string_contains(_info(panel, "Alliance"), "(jest 49.9)")
 	dm.get_or_create_relation(state, "islam", EAST).theological_trust = 60.0
 	panel.set_target("western_christianity")
 	assert_string_contains(_terms(panel), "Brak kontaktu: sojusz, sobór i misjonarze kosztują więcej (×1.5).")
@@ -161,7 +166,7 @@ func test_a_stronger_player_can_still_become_a_vassal() -> void:
 	var button: Button = panel.get_node("%VassalClientButton")
 	assert_true(button.visible)
 	assert_false(button.disabled)
-	assert_string_contains(_terms(panel), "Ty jako wasal: możliwe.")
+	assert_string_contains(_info(panel, "VassalClient"), "Ta religia zostaje Twoim patronem")
 	button.emit_signal("pressed")
 	assert_eq(state.get_player_religion().suzerain_id, EAST)
 
@@ -169,17 +174,17 @@ func test_interdict_and_vassal_council_reasons_are_visible_text() -> void:
 	var state := _state()
 	state.get_religion(COPTS).suzerain_id = "islam"
 	var panel := _panel(state, COPTS)
-	assert_string_contains(_terms(panel), "Sobór wasalski: Wymaga Hierarchii >75.")
-	assert_string_contains(_terms(panel), "Interdykt: możliwe.")
+	assert_string_contains(_info(panel, "VassalCouncil"), "Wymaga Hierarchii >75.")
+	assert_string_contains(_info(panel, "Interdict"), "Zaufanie spada o 25, a napięcie rośnie o 20.")
 	state.get_player_religion().axes["B"] = 80.0
 	state.get_player_religion().last_interdicts[COPTS] = state.current_turn
 	panel.refresh()
-	assert_string_contains(_terms(panel), "Sobór wasalski: możliwe.")
-	assert_string_contains(_terms(panel), "Interdykt: Tę religię możesz potępić ponownie od tury %d." % (
+	assert_string_contains(_info(panel, "VassalCouncil"), "Przesuwasz wybraną oś wasala.")
+	assert_string_contains(_info(panel, "Interdict"), "Tę religię możesz potępić ponownie od tury %d." % (
 		state.current_turn + DiplomacyManager.INTERDICT_REPEAT_TURNS))
 	assert_eq(panel.get_node("%VassalCouncilButton").text, "⚖↓ Sobór wasalski (30⚑)")
 	panel.set_target(EAST)
-	assert_false(_terms(panel).contains("Sobór wasalski"), "nie jest naszym wasalem")
+	assert_false(panel.get_node("%VassalCouncilButton").is_visible_in_tree(), "nie jest naszym wasalem")
 	dm.get_or_create_relation(state, "islam", COPTS).vassal_council_cooldown_until = 5
 	state.current_turn = 5
 	assert_eq(DiplomacyTexts.vassal_council(state, "islam", COPTS), "Kolejny sobór wasalski od tury 6.")
@@ -192,7 +197,7 @@ func test_a_running_exchange_is_announced() -> void:
 	var panel := _panel(state, EAST)
 	panel.get_node("%MissionariesButton").emit_signal("pressed")
 	assert_true(panel.get_node("%MissionariesButton").disabled)
-	assert_string_contains(_terms(panel), "Misjonarze: Wymiana misjonarzy z tą religią już trwa.")
+	assert_string_contains(_info(panel, "Missionaries"), "Wymiana misjonarzy z tą religią już trwa.")
 	# Limit obejmuje tylko wymiany wysłane przez gracza.
 	state.missionary_missions.clear()
 	for i in DiplomacyManager.MISSIONARIES_MAX_EXCHANGES:
@@ -220,7 +225,7 @@ func test_the_coalition_button_shows_the_reason_and_who_agrees() -> void:
 	assert_eq(button.text, "🔻 Zwołaj koalicję (20⚑)")
 	assert_false(button.disabled)
 	var call_text := "cel jest potępiony interdyktem. Zgodzą się: %s." % state.get_religion(COPTS).display_name
-	assert_string_contains(_terms(panel), "Koalicja: " + call_text)
+	assert_string_contains(_info(panel, "Convene"), call_text.left(1).to_upper() + call_text.substr(1))
 	button.emit_signal("pressed")
 	assert_string_contains(panel.get_node("%ConfirmDialog").dialog_text, "Powód: " + call_text)
 	assert_eq(state.active_coalitions.size(), 0, "dopiero po potwierdzeniu")
@@ -454,7 +459,7 @@ func test_every_reason_against_a_coalition_has_a_text() -> void:
 		var text := DiplomacyTexts.coalition(state, "islam", EAST)
 		assert_ne(text, "", code)
 		assert_ne(text, DiplomacyTexts.UNAVAILABLE, code)
-		assert_string_contains(_terms(_panel(state, EAST)), "Koalicja: " + text)
+		assert_string_contains(_info(_panel(state, EAST), "Convene"), text)
 
 func test_an_ally_shows_whether_one_can_count_on_it() -> void:
 	var state := _state()
diff --git a/tests/ui/test_own_action_targets.gd b/tests/ui/test_own_action_targets.gd
index d7d344d..be65195 100644
--- a/tests/ui/test_own_action_targets.gd
+++ b/tests/ui/test_own_action_targets.gd
@@ -28,6 +28,9 @@ func _show(scene: PackedScene, gs: Node) -> Control:
 func _text(node: Node, label: String) -> String:
 	return node.get_node("%" + label).text
 
+func _info(button: Button) -> String:
+	return button.get_parent().get_child(1).text
+
 # === Legat ===
 
 func test_legate_button_in_the_world_tab() -> void:
@@ -39,7 +42,7 @@ func test_legate_button_in_the_world_tab() -> void:
 	var button: Button = panel.get_node("%LegateButton")
 	assert_true(button.visible)
 	assert_false(button.disabled)
-	assert_string_contains(_text(panel, "TermsLabel"), "zaufanie 30 → 45")
+	assert_string_contains(_info(button), "Zaufanie 30 → 45")
 	watch_signals(panel)
 	panel._guard_until_msec = 1
 	InputGuard.prolong(panel)
@@ -50,7 +53,7 @@ func test_legate_button_in_the_world_tab() -> void:
 	assert_eq(rel.theological_trust, 45.0)
 	assert_signal_emitted(panel, "state_changed")
 	assert_true(button.disabled)
-	assert_string_contains(_text(panel, "TermsLabel"), "Legat papieski: Następne użycie za 10 tur.")
+	assert_string_contains(_info(button), "Następne użycie za 10 tur.")
 	assert_eq(button.tooltip_text, "Następne użycie za 10 tur.")
 	InputGuard.prolong(panel)
 	panel.get_node("%MissionariesButton").pressed.emit()
diff --git a/tests/ui/test_relation_list.gd b/tests/ui/test_relation_list.gd
index cfc070d..1c293b2 100644
--- a/tests/ui/test_relation_list.gd
+++ b/tests/ui/test_relation_list.gd
@@ -99,5 +99,23 @@ func test_war_sorted_first():
 	war.state = "BATTLING"
 	state.active_wars.append(war)
 	var l := await _instance_list(state)
-	var first_child: RelationListItem = l.get_node("%ItemsVBox").get_child(0)
+	var first_child: RelationListItem = l.get_child(0)
 	assert_eq(first_child.religion.id, "zoroastrianism")
+
+func test_every_marker_has_a_description() -> void:
+	for marker: String in ["⚔", "●", "🔗", "↑👑", "⛰", "⚠"]:
+		assert_true(RelationListItem.MARKER_TEXTS.has(marker), marker)
+
+func test_refresh_keeps_the_buttons_and_the_focus() -> void:
+	var state := _make_state()
+	add_child_autofree(state)
+	var l := await _instance_list(state)
+	var item: RelationListItem = l._items["zoroastrianism"]
+	item.grab_focus()
+	var war: War = WarScript.new()
+	war.attacker_id = "islam"
+	war.defender_id = "zoroastrianism"
+	state.active_wars.append(war)
+	l.refresh()
+	assert_eq(l.get_child(0), item, "wojna na początku")
+	assert_true(item.has_focus())
diff --git a/tests/ui/test_relation_list_item.gd b/tests/ui/test_relation_list_item.gd
index ce1e35a..28cfe95 100644
--- a/tests/ui/test_relation_list_item.gd
+++ b/tests/ui/test_relation_list_item.gd
@@ -1,77 +1,36 @@
 extends GutTest
 
 const ItemScene := preload("res://scenes/ui/world/RelationListItem.tscn")
-const ReligionScript := preload("res://scripts/engine/Religion.gd")
-const RelationStateScript := preload("res://scripts/engine/RelationState.gd")
 
-func _make_religion(id: String, name: String, icon: String) -> Religion:
-	var r: Religion = ReligionScript.new()
+func _religion(id: String, display_name: String, icon: String) -> Religion:
+	var r := Religion.new()
 	r.id = id
-	r.display_name = name
+	r.display_name = display_name
 	r.icon = icon
 	return r
 
-func _make_relation(z: float, e: float, n: float) -> RelationState:
-	var rel: RelationState = RelationStateScript.new()
-	rel.theological_trust = z
-	rel.economic_cooperation = e
-	rel.military_tension = n
-	return rel
-
 func _instance() -> RelationListItem:
 	var item: RelationListItem = ItemScene.instantiate()
 	add_child_autofree(item)
-	await get_tree().process_frame
 	return item
 
-func test_renders_name_and_icon():
-	var item := await _instance()
-	var r := _make_religion("chr_zach", "Chr. Zachodnie", "✝")
-	item.set_data(_make_relation(0, 0, 0), r, "")
-	var text: String = item.get_node("%NameLabel").text
-	assert_string_contains(text, "Chr. Zachodnie")
-	assert_string_contains(text, "✝")
-
-func test_renders_zen_values():
-	var item := await _instance()
-	item.set_data(_make_relation(65.0, 40.0, 35.0), _make_religion("x", "X", "?"), "")
-	assert_eq(item.get_node("%ZLabel").text, "Z 65")
-	assert_eq(item.get_node("%ELabel").text, "E 40")
-	assert_eq(item.get_node("%NLabel").text, "N 35")
-	# Ten sam zapis co w powodach: obcięcie, nie zaokrąglenie.
-	item.set_data(_make_relation(49.96, 0, 0), _make_religion("x", "X", "?"), "")
-	assert_eq(item.get_node("%ZLabel").text, "Z 49.9")
-
-func test_renders_marker():
-	var item := await _instance()
-	item.set_data(_make_relation(0, 0, 0), _make_religion("x", "X", "?"), "🔗")
-	assert_eq(item.get_node("%MarkerLabel").text, "🔗")
-
-func test_click_emits_pressed_with_religion_id():
-	var item := await _instance()
-	item.set_data(_make_relation(0, 0, 0), _make_religion("zoro", "Zoroastryzm", "🔥"), "")
+func test_shows_a_short_name_with_the_full_one_in_the_tooltip() -> void:
+	var item := _instance()
+	item.set_data(_religion("western_christianity", "Chrześcijaństwo Zachodnie", "✝"), "⚔")
+	assert_eq(item.text, "✝ Zachód ⚔")
+	assert_eq(item.tooltip_text, "Chrześcijaństwo Zachodnie: wojna z Tobą")
+	item.set_data(_religion("schism_1", "Sufici (Schizma)", "☪"), "")
+	assert_eq(item.text, "☪ Sufici (Schizma)")
+	assert_eq(item.tooltip_text, "Sufici (Schizma)")
+
+func test_click_reports_the_religion_and_never_unselects() -> void:
+	var item := _instance()
+	item.set_data(_religion("zoro", "Zoroastryzm", "🔥"), "")
 	watch_signals(item)
-	item.get_node("%RowButton").emit_signal("pressed")
-	assert_signal_emitted_with_parameters(item, "pressed", ["zoro"])
-
-func test_set_selected_changes_the_panel():
-	var item := await _instance()
-	item.set_data(_make_relation(0, 0, 0), _make_religion("x", "X", "?"), "")
-	item.set_selected(false)
-	assert_eq(item.theme_type_variation, &"ListItem")
-	item.set_selected(true)
-	assert_eq(item.theme_type_variation, &"ListSelected")
-
-func test_null_relation_renders_zero():
-	var item := await _instance()
-	item.set_data(null, _make_religion("x", "X", "?"), "")
-	assert_eq(item.get_node("%ZLabel").text, "Z 0")
-
-# Regresja: PanelContainer > Button > HBox(anchors) kolapsowal do 0 wysokosci,
-# wiersze nakladaly sie w VBox listy. Wymuszamy ze min_size.y > 0 po set_data.
-func test_item_has_nonzero_minimum_height():
-	var item := await _instance()
-	item.set_data(_make_relation(0, 0, 0), _make_religion("islam", "Islam", "☪"), "")
-	await get_tree().process_frame
-	assert_gt(item.get_combined_minimum_size().y, 0.0,
-		"RelationListItem must propagate label min_size to PanelContainer")
+	for selected: bool in [false, true]:
+		item.set_selected(selected)
+		item.button_pressed = not selected	# tak zmienia go kliknięcie
+		item.pressed.emit()
+		assert_eq(item.button_pressed, selected)
+	assert_signal_emit_count(item, "chosen", 2)
+	assert_signal_emitted_with_parameters(item, "chosen", ["zoro"])
diff --git a/tests/ui/test_world_tab.gd b/tests/ui/test_world_tab.gd
index 7b46a2e..7c01224 100644
--- a/tests/ui/test_world_tab.gd
+++ b/tests/ui/test_world_tab.gd
@@ -44,26 +44,33 @@ func test_action_state_change_emits_state_changed_up():
 	t.get_node("%ActionPanel").get_node("%AllianceButton").emit_signal("pressed")
 	assert_signal_emitted(t, "state_changed")
 
-func test_long_numbers_do_not_bring_a_horizontal_scrollbar_to_the_list():
+# Sześć religii i długa nazwa ze schizmy mieszczą się bez paska i bez wychodzenia za okno.
+func test_the_religions_fit_the_narrow_window() -> void:
 	var state := _make_state()
 	add_child_autofree(state)
-	var war := War.new()
-	war.attacker_id = "islam"
-	war.defender_id = "western_christianity"
-	war.state = "BATTLING"
-	state.active_wars.append(war)
-	var rel := DiplomacyManager.new().get_or_create_relation(state, "islam", "western_christianity")
-	rel.theological_trust = 35.5
-	rel.economic_cooperation = 30.0
-	rel.military_tension = 100.0
+	state.get_religion("slavic_paganism").display_name = "Plemienna Starszyzna (Schizma)"
 	var t := await _instance(state)
 	t.set_anchors_preset(Control.PRESET_TOP_LEFT)
-	t.size = Vector2(580, 720)
+	t.size = Vector2(580, 600)
 	for i in 4:
 		await get_tree().process_frame
-	var list: RelationList = t.get_node("%RelationList")
-	var bar := list.get_v_scroll_bar()
-	assert_true(bar.visible, "test ma sens tylko z pionowym paskiem")
-	assert_false(list.get_h_scroll_bar().visible)
-	var row: RelationListItem = list._items["western_christianity"]
-	assert_lte(row.get_global_rect().end.x, list.get_global_rect().end.x - bar.size.x)
+	var scroll: ScrollContainer = t.get_node("%Scroll")
+	assert_false(scroll.get_h_scroll_bar().visible)
+	for item: Control in t.get_node("%RelationList").get_children():
+		assert_lte(item.get_global_rect().end.x, scroll.get_v_scroll_bar().global_position.x - 4.0, item.name)
+
+func test_a_religion_chosen_elsewhere_is_shown_from_its_name() -> void:
+	var state := _make_state()
+	add_child_autofree(state)
+	var t := await _instance(state)
+	t.set_anchors_preset(Control.PRESET_TOP_LEFT)
+	t.size = Vector2(580, 400)
+	await get_tree().process_frame
+	await get_tree().process_frame
+	var scroll: ScrollContainer = t.get_node("%Scroll")
+	scroll.scroll_vertical = 1000
+	assert_gt(scroll.scroll_vertical, 200, "test wymaga przewinięcia")
+	t.preselect_religion("western_christianity")
+	await get_tree().process_frame
+	await get_tree().process_frame
+	assert_true(scroll.get_global_rect().encloses(t.get_node("%ActionPanel").get_node("%Bars").get_global_rect()))
diff --git a/tests/ui/test_world_tab_integration.gd b/tests/ui/test_world_tab_integration.gd
index 1686e6d..ee43e7d 100644
--- a/tests/ui/test_world_tab_integration.gd
+++ b/tests/ui/test_world_tab_integration.gd
@@ -213,7 +213,7 @@ func test_action_panel_stays_inside_the_window_in_every_bond():
 		for i in 4:
 			await get_tree().process_frame
 		var panel: ActionPanel = world.get_node("%ActionPanel")
-		var scroll: ScrollContainer = world.get_node("VBox/MasterDetail/ActionScroll")
+		var scroll: ScrollContainer = world.get_node("%Scroll")
 		var content: Control = world.get_parent()
 		assert_true(panel.get_node("%" + row[1]).is_visible_in_tree(), row[0])
 		assert_lte(scroll.get_global_rect().end.x, content.get_global_rect().end.x, row[0])
````

- [ ] **Step 2: Uruchom zmienione testy i zobacz, że padają.** Nie parsują się `test_action_panel.gd`, `test_relation_list.gd` i `test_relation_list_item.gd`, więc GUT je pomija; w pozostałych plikach padają testy układu okna.

- [ ] **Step 3: Kod.** Nałóż blok, potem uruchom `godot --headless --path . --import`:

````diff
diff --git a/scenes/ui/dialogs/ConfirmPopup.tscn b/scenes/ui/dialogs/ConfirmPopup.tscn
new file mode 100644
index 0000000..9f84ea5
--- /dev/null
+++ b/scenes/ui/dialogs/ConfirmPopup.tscn
@@ -0,0 +1,39 @@
+[gd_scene load_steps=2 format=3]
+
+[ext_resource type="Script" path="res://scripts/ui/dialogs/ConfirmPopup.gd" id="1"]
+
+[node name="ConfirmPopup" type="Window"]
+script = ExtResource("1")
+visible = false
+transparent = true
+transparent_bg = true
+borderless = true
+transient = true
+exclusive = true
+wrap_controls = false
+
+[node name="BackgroundDim" type="ColorRect" parent="."]
+unique_name_in_owner = true
+anchor_right = 1.0
+anchor_bottom = 1.0
+
+[node name="Center" type="CenterContainer" parent="."]
+anchor_right = 1.0
+anchor_bottom = 1.0
+
+[node name="Panel" type="PanelContainer" parent="Center"]
+custom_minimum_size = Vector2(600, 0)
+
+[node name="Box" type="VBoxContainer" parent="Center/Panel"]
+theme_override_constants/separation = 10
+
+[node name="BodyLabel" type="Label" parent="Center/Panel/Box"]
+unique_name_in_owner = true
+autowrap_mode = 3
+
+[node name="OkButton" type="Button" parent="Center/Panel/Box"]
+unique_name_in_owner = true
+
+[node name="CancelButton" type="Button" parent="Center/Panel/Box"]
+unique_name_in_owner = true
+text = "Anuluj"
diff --git a/scenes/ui/world/ActionPanel.tscn b/scenes/ui/world/ActionPanel.tscn
index 5cbae3d..932be6a 100644
--- a/scenes/ui/world/ActionPanel.tscn
+++ b/scenes/ui/world/ActionPanel.tscn
@@ -1,18 +1,17 @@
-[gd_scene load_steps=2 format=3]
+[gd_scene load_steps=4 format=3]
 
 [ext_resource type="Script" path="res://scripts/ui/world/ActionPanel.gd" id="1"]
+[ext_resource type="PackedScene" path="res://scenes/ui/world/RelationBar.tscn" id="2"]
+[ext_resource type="PackedScene" path="res://scenes/ui/dialogs/ConfirmPopup.tscn" id="3"]
 
 [node name="ActionPanel" type="VBoxContainer"]
 script = ExtResource("1")
+theme_override_constants/separation = 8
 
 [node name="TargetNameLabel" type="Label" parent="."]
+unique_name_in_owner = true
 theme_type_variation = &"Heading"
 autowrap_mode = 3
-unique_name_in_owner = true
-text = "?"
-
-[node name="SubtitleLabel" type="Label" parent="."]
-unique_name_in_owner = true
 text = "?"
 
 [node name="TraitLabel" type="Label" parent="."]
@@ -25,114 +24,286 @@ unique_name_in_owner = true
 visible = false
 autowrap_mode = 3
 
-[node name="IndicatorsHBox" type="VBoxContainer" parent="."]
-
-[node name="LeftCol" type="VBoxContainer" parent="IndicatorsHBox"]
-size_flags_horizontal = 3
+[node name="Bars" type="VBoxContainer" parent="."]
+unique_name_in_owner = true
+theme_override_constants/separation = 2
 
-[node name="TrustLabel" type="Label" parent="IndicatorsHBox/LeftCol"]
+[node name="TrustBar" parent="Bars" instance=ExtResource("2")]
 unique_name_in_owner = true
-text = "Zaufanie ?"
+title = "Zaufanie"
+fill_color = Color(0.30980, 0.49020, 0.29020, 1)
 
-[node name="EconLabel" type="Label" parent="IndicatorsHBox/LeftCol"]
+[node name="EconomyBar" parent="Bars" instance=ExtResource("2")]
 unique_name_in_owner = true
-text = "Ekonomia ?"
+title = "Gospodarka"
+fill_color = Color(0.62745, 0.47843, 0.17255, 1)
 
-[node name="TensionLabel" type="Label" parent="IndicatorsHBox/LeftCol"]
+[node name="TensionBar" parent="Bars" instance=ExtResource("2")]
 unique_name_in_owner = true
-text = "Napięcie ?"
+title = "Napięcie"
+fill_color = Color(0.65882, 0.26275, 0.16471, 1)
 
-[node name="GrievanceBox" type="PanelContainer" parent="IndicatorsHBox/LeftCol"]
+[node name="GrievanceBox" type="PanelContainer" parent="."]
 unique_name_in_owner = true
 visible = false
 
-[node name="GrievanceLabel" type="Label" parent="IndicatorsHBox/LeftCol/GrievanceBox"]
+[node name="GrievanceLabel" type="Label" parent="GrievanceBox"]
 unique_name_in_owner = true
 autowrap_mode = 3
 text = "Interdykt"
 
-[node name="CoalitionBox" type="PanelContainer" parent="IndicatorsHBox/LeftCol"]
+[node name="CoalitionBox" type="PanelContainer" parent="."]
 unique_name_in_owner = true
 visible = false
 
-[node name="CoalitionLabel" type="Label" parent="IndicatorsHBox/LeftCol/CoalitionBox"]
+[node name="CoalitionLabel" type="Label" parent="CoalitionBox"]
 unique_name_in_owner = true
 autowrap_mode = 3
 text = "Koalicja"
 
-[node name="RightCol" type="VBoxContainer" parent="IndicatorsHBox"]
-size_flags_horizontal = 3
+[node name="Rows" type="VBoxContainer" parent="."]
+unique_name_in_owner = true
+theme_override_constants/separation = 6
 
-[node name="ActionsLabel" type="Label" parent="IndicatorsHBox/RightCol"]
-text = "Dostępne akcje"
+[node name="AvailableLabel" type="Label" parent="Rows"]
+unique_name_in_owner = true
 theme_type_variation = &"Heading"
+theme_override_font_sizes/font_size = 17
+text = "Dostępne"
 
-[node name="ActionsGrid" type="GridContainer" parent="IndicatorsHBox/RightCol"]
-columns = 1
+[node name="BlockedLabel" type="Label" parent="Rows"]
+unique_name_in_owner = true
+theme_type_variation = &"Heading"
+theme_override_font_sizes/font_size = 17
+text = "Niedostępne"
+
+[node name="RewanzRow" type="HBoxContainer" parent="Rows"]
+theme_override_constants/separation = 10
 
-[node name="AllianceButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
+[node name="RewanzButton" type="Button" parent="Rows/RewanzRow"]
 unique_name_in_owner = true
-text = "🔗 Sojusz"
+custom_minimum_size = Vector2(210, 0)
+size_flags_vertical = 0
+alignment = 0
+
+[node name="RewanzInfo" type="Label" parent="Rows/RewanzRow"]
+size_flags_horizontal = 3
+size_flags_vertical = 4
+theme_type_variation = &"Caption"
+theme_override_font_sizes/font_size = 14
+autowrap_mode = 3
 
-[node name="BreakAllianceButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
+[node name="AllianceRow" type="HBoxContainer" parent="Rows"]
+theme_override_constants/separation = 10
+
+[node name="AllianceButton" type="Button" parent="Rows/AllianceRow"]
 unique_name_in_owner = true
-visible = false
-text = "💔 Zerwij sojusz"
+custom_minimum_size = Vector2(210, 0)
+size_flags_vertical = 0
+alignment = 0
 
-[node name="InterdictButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
+[node name="AllianceInfo" type="Label" parent="Rows/AllianceRow"]
+size_flags_horizontal = 3
+size_flags_vertical = 4
+theme_type_variation = &"Caption"
+theme_override_font_sizes/font_size = 14
+autowrap_mode = 3
+
+[node name="MissionariesRow" type="HBoxContainer" parent="Rows"]
+theme_override_constants/separation = 10
+
+[node name="MissionariesButton" type="Button" parent="Rows/MissionariesRow"]
 unique_name_in_owner = true
-text = "⛔ Interdykt"
+custom_minimum_size = Vector2(210, 0)
+size_flags_vertical = 0
+alignment = 0
+
+[node name="MissionariesInfo" type="Label" parent="Rows/MissionariesRow"]
+size_flags_horizontal = 3
+size_flags_vertical = 4
+theme_type_variation = &"Caption"
+theme_override_font_sizes/font_size = 14
+autowrap_mode = 3
 
-[node name="MissionariesButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
+[node name="EcuCouncilRow" type="HBoxContainer" parent="Rows"]
+theme_override_constants/separation = 10
+
+[node name="EcuCouncilButton" type="Button" parent="Rows/EcuCouncilRow"]
 unique_name_in_owner = true
-text = "📜 Misjonarze"
+custom_minimum_size = Vector2(210, 0)
+size_flags_vertical = 0
+alignment = 0
+
+[node name="EcuCouncilInfo" type="Label" parent="Rows/EcuCouncilRow"]
+size_flags_horizontal = 3
+size_flags_vertical = 4
+theme_type_variation = &"Caption"
+theme_override_font_sizes/font_size = 14
+autowrap_mode = 3
 
-[node name="EcuCouncilButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
+[node name="LegateRow" type="HBoxContainer" parent="Rows"]
+theme_override_constants/separation = 10
+
+[node name="LegateButton" type="Button" parent="Rows/LegateRow"]
 unique_name_in_owner = true
-text = "⚖ Sobór ekum."
+custom_minimum_size = Vector2(210, 0)
+size_flags_vertical = 0
+alignment = 0
+
+[node name="LegateInfo" type="Label" parent="Rows/LegateRow"]
+size_flags_horizontal = 3
+size_flags_vertical = 4
+theme_type_variation = &"Caption"
+theme_override_font_sizes/font_size = 14
+autowrap_mode = 3
+
+[node name="InterdictRow" type="HBoxContainer" parent="Rows"]
+theme_override_constants/separation = 10
 
-[node name="LegateButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
+[node name="InterdictButton" type="Button" parent="Rows/InterdictRow"]
 unique_name_in_owner = true
-visible = false
-text = "🕊 Legat papieski"
+custom_minimum_size = Vector2(210, 0)
+size_flags_vertical = 0
+alignment = 0
+
+[node name="InterdictInfo" type="Label" parent="Rows/InterdictRow"]
+size_flags_horizontal = 3
+size_flags_vertical = 4
+theme_type_variation = &"Caption"
+theme_override_font_sizes/font_size = 14
+autowrap_mode = 3
 
-[node name="ConveneButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
+[node name="ConveneRow" type="HBoxContainer" parent="Rows"]
+theme_override_constants/separation = 10
+
+[node name="ConveneButton" type="Button" parent="Rows/ConveneRow"]
 unique_name_in_owner = true
-text = "🔻 Zwołaj koalicję"
+custom_minimum_size = Vector2(210, 0)
+size_flags_vertical = 0
+alignment = 0
+
+[node name="ConveneInfo" type="Label" parent="Rows/ConveneRow"]
+size_flags_horizontal = 3
+size_flags_vertical = 4
+theme_type_variation = &"Caption"
+theme_override_font_sizes/font_size = 14
+autowrap_mode = 3
+
+[node name="VassalPatronRow" type="HBoxContainer" parent="Rows"]
+theme_override_constants/separation = 10
 
-[node name="LeaveCoalitionButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
+[node name="VassalPatronButton" type="Button" parent="Rows/VassalPatronRow"]
 unique_name_in_owner = true
-visible = false
-text = "🔻 Wystąp z koalicji"
+custom_minimum_size = Vector2(210, 0)
+size_flags_vertical = 0
+alignment = 0
+
+[node name="VassalPatronInfo" type="Label" parent="Rows/VassalPatronRow"]
+size_flags_horizontal = 3
+size_flags_vertical = 4
+theme_type_variation = &"Caption"
+theme_override_font_sizes/font_size = 14
+autowrap_mode = 3
 
-[node name="VassalPatronButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
+[node name="VassalClientRow" type="HBoxContainer" parent="Rows"]
+theme_override_constants/separation = 10
+
+[node name="VassalClientButton" type="Button" parent="Rows/VassalClientRow"]
 unique_name_in_owner = true
-text = "👑 Wasal: patron"
+custom_minimum_size = Vector2(210, 0)
+size_flags_vertical = 0
+alignment = 0
+
+[node name="VassalClientInfo" type="Label" parent="Rows/VassalClientRow"]
+size_flags_horizontal = 3
+size_flags_vertical = 4
+theme_type_variation = &"Caption"
+theme_override_font_sizes/font_size = 14
+autowrap_mode = 3
+
+[node name="VassalCouncilRow" type="HBoxContainer" parent="Rows"]
+theme_override_constants/separation = 10
 
-[node name="VassalClientButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
+[node name="VassalCouncilButton" type="Button" parent="Rows/VassalCouncilRow"]
 unique_name_in_owner = true
-text = "⛰ Wasal: klient"
+custom_minimum_size = Vector2(210, 0)
+size_flags_vertical = 0
+alignment = 0
+
+[node name="VassalCouncilInfo" type="Label" parent="Rows/VassalCouncilRow"]
+size_flags_horizontal = 3
+size_flags_vertical = 4
+theme_type_variation = &"Caption"
+theme_override_font_sizes/font_size = 14
+autowrap_mode = 3
+
+[node name="BreakAllianceRow" type="HBoxContainer" parent="Rows"]
+theme_override_constants/separation = 10
 
-[node name="VassalCouncilButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
+[node name="BreakAllianceButton" type="Button" parent="Rows/BreakAllianceRow"]
 unique_name_in_owner = true
-text = "⚖↓ Sobór wasalski"
+custom_minimum_size = Vector2(210, 0)
+size_flags_vertical = 0
+alignment = 0
 
-[node name="RenounceButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
+[node name="BreakAllianceInfo" type="Label" parent="Rows/BreakAllianceRow"]
+size_flags_horizontal = 3
+size_flags_vertical = 4
+theme_type_variation = &"Caption"
+theme_override_font_sizes/font_size = 14
+autowrap_mode = 3
+
+[node name="LeaveCoalitionRow" type="HBoxContainer" parent="Rows"]
+theme_override_constants/separation = 10
+
+[node name="LeaveCoalitionButton" type="Button" parent="Rows/LeaveCoalitionRow"]
 unique_name_in_owner = true
-visible = false
-text = "⛓ Wypowiedz zwierzchnictwo"
+custom_minimum_size = Vector2(210, 0)
+size_flags_vertical = 0
+alignment = 0
+
+[node name="LeaveCoalitionInfo" type="Label" parent="Rows/LeaveCoalitionRow"]
+size_flags_horizontal = 3
+size_flags_vertical = 4
+theme_type_variation = &"Caption"
+theme_override_font_sizes/font_size = 14
+autowrap_mode = 3
+
+[node name="RenounceRow" type="HBoxContainer" parent="Rows"]
+theme_override_constants/separation = 10
 
-[node name="ReleaseButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
+[node name="RenounceButton" type="Button" parent="Rows/RenounceRow"]
 unique_name_in_owner = true
-visible = false
-text = "🕊 Zwolnij wasala"
+custom_minimum_size = Vector2(210, 0)
+size_flags_vertical = 0
+alignment = 0
+
+[node name="RenounceInfo" type="Label" parent="Rows/RenounceRow"]
+size_flags_horizontal = 3
+size_flags_vertical = 4
+theme_type_variation = &"Caption"
+theme_override_font_sizes/font_size = 14
+autowrap_mode = 3
+
+[node name="ReleaseRow" type="HBoxContainer" parent="Rows"]
+theme_override_constants/separation = 10
 
-[node name="RewanzButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
+[node name="ReleaseButton" type="Button" parent="Rows/ReleaseRow"]
 unique_name_in_owner = true
-text = "⚔ Rewanż"
+custom_minimum_size = Vector2(210, 0)
+size_flags_vertical = 0
+alignment = 0
 
-[node name="TermsLabel" type="Label" parent="IndicatorsHBox/RightCol"]
+[node name="ReleaseInfo" type="Label" parent="Rows/ReleaseRow"]
+size_flags_horizontal = 3
+size_flags_vertical = 4
+theme_type_variation = &"Caption"
+theme_override_font_sizes/font_size = 14
+autowrap_mode = 3
+
+[node name="TermsLabel" type="Label" parent="."]
 unique_name_in_owner = true
+theme_type_variation = &"Caption"
 autowrap_mode = 3
 
 [node name="PickerContainer" type="VBoxContainer" parent="."]
@@ -144,10 +315,5 @@ unique_name_in_owner = true
 autowrap_mode = 3
 text = "Sobór — wybór:"
 
-[node name="ConfirmDialog" type="ConfirmationDialog" parent="."]
+[node name="ConfirmDialog" parent="." instance=ExtResource("3")]
 unique_name_in_owner = true
-dialog_text = "?"
-dialog_autowrap = true
-min_size = Vector2i(560, 0)
-title = "Potwierdź"
-cancel_button_text = "Anuluj"
diff --git a/scenes/ui/world/RelationBar.tscn b/scenes/ui/world/RelationBar.tscn
new file mode 100644
index 0000000..1a40188
--- /dev/null
+++ b/scenes/ui/world/RelationBar.tscn
@@ -0,0 +1,28 @@
+[gd_scene load_steps=2 format=3]
+
+[ext_resource type="Script" path="res://scripts/ui/world/RelationBar.gd" id="1"]
+
+[node name="RelationBar" type="HBoxContainer"]
+script = ExtResource("1")
+theme_override_constants/separation = 10
+
+[node name="TitleLabel" type="Label" parent="."]
+unique_name_in_owner = true
+custom_minimum_size = Vector2(100, 0)
+
+[node name="Bar" type="ProgressBar" parent="."]
+unique_name_in_owner = true
+custom_minimum_size = Vector2(120, 12)
+size_flags_horizontal = 3
+size_flags_vertical = 4
+show_percentage = false
+
+[node name="ValueLabel" type="Label" parent="."]
+unique_name_in_owner = true
+custom_minimum_size = Vector2(40, 0)
+horizontal_alignment = 2
+
+[node name="MarkLabel" type="Label" parent="."]
+unique_name_in_owner = true
+custom_minimum_size = Vector2(150, 0)
+theme_type_variation = &"Caption"
diff --git a/scenes/ui/world/RelationList.tscn b/scenes/ui/world/RelationList.tscn
index a7b6617..ba902e8 100644
--- a/scenes/ui/world/RelationList.tscn
+++ b/scenes/ui/world/RelationList.tscn
@@ -2,12 +2,8 @@
 
 [ext_resource type="Script" path="res://scripts/ui/world/RelationList.gd" id="1"]
 
-[node name="RelationList" type="ScrollContainer"]
+[node name="RelationList" type="GridContainer"]
 script = ExtResource("1")
-custom_minimum_size = Vector2(160, 0)
-horizontal_scroll_mode = 0
-
-[node name="ItemsVBox" type="VBoxContainer" parent="."]
-unique_name_in_owner = true
-size_flags_horizontal = 3
-size_flags_vertical = 3
+theme_override_constants/h_separation = 8
+theme_override_constants/v_separation = 8
+columns = 3
diff --git a/scenes/ui/world/RelationListItem.tscn b/scenes/ui/world/RelationListItem.tscn
index dc36eba..74ef09e 100644
--- a/scenes/ui/world/RelationListItem.tscn
+++ b/scenes/ui/world/RelationListItem.tscn
@@ -2,41 +2,10 @@
 
 [ext_resource type="Script" path="res://scripts/ui/world/RelationListItem.gd" id="1"]
 
-[node name="RelationListItem" type="PanelContainer"]
+[node name="RelationListItem" type="Button"]
 script = ExtResource("1")
-
-[node name="HBox" type="VBoxContainer" parent="."]
-mouse_filter = 2
-
-[node name="NameLabel" type="Label" parent="HBox"]
-unique_name_in_owner = true
 size_flags_horizontal = 3
-text = "?"
-autowrap_mode = 3
-
-[node name="Metrics" type="HBoxContainer" parent="HBox"]
-
-[node name="ZLabel" type="Label" parent="HBox/Metrics"]
-theme_type_variation = &"Caption"
-unique_name_in_owner = true
-text = "Z ?"
-
-[node name="ELabel" type="Label" parent="HBox/Metrics"]
-theme_type_variation = &"Caption"
-unique_name_in_owner = true
-text = "E ?"
-
-[node name="NLabel" type="Label" parent="HBox/Metrics"]
-theme_type_variation = &"Caption"
-unique_name_in_owner = true
-text = "N ?"
-
-[node name="MarkerLabel" type="Label" parent="HBox/Metrics"]
-theme_type_variation = &"Caption"
-unique_name_in_owner = true
-text = ""
-
-[node name="RowButton" type="Button" parent="."]
-unique_name_in_owner = true
-flat = true
-theme_type_variation = &"OverlayButton"
+custom_minimum_size = Vector2(120, 0)
+toggle_mode = true
+clip_text = true
+text_overrun_behavior = 3
diff --git a/scenes/ui/world/WorldTab.tscn b/scenes/ui/world/WorldTab.tscn
index 11ce4d2..a16b440 100644
--- a/scenes/ui/world/WorldTab.tscn
+++ b/scenes/ui/world/WorldTab.tscn
@@ -10,29 +10,27 @@ script = ExtResource("1")
 anchor_right = 1.0
 anchor_bottom = 1.0
 
-[node name="VBox" type="VBoxContainer" parent="."]
+[node name="Scroll" type="ScrollContainer" parent="."]
+unique_name_in_owner = true
 anchor_right = 1.0
 anchor_bottom = 1.0
+horizontal_scroll_mode = 0
 
-[node name="ConflictSection" parent="VBox" instance=ExtResource("2")]
-unique_name_in_owner = true
-
-[node name="MasterDetail" type="HSplitContainer" parent="VBox"]
-size_flags_vertical = 3
+[node name="Margin" type="MarginContainer" parent="Scroll"]
+size_flags_horizontal = 3
+theme_override_constants/margin_right = 14
 
-[node name="ListPanel" type="PanelContainer" parent="VBox/MasterDetail"]
-custom_minimum_size = Vector2(200, 0)
+[node name="VBox" type="VBoxContainer" parent="Scroll/Margin"]
+theme_override_constants/separation = 10
 
-[node name="RelationList" parent="VBox/MasterDetail/ListPanel" instance=ExtResource("3")]
+[node name="ConflictSection" parent="Scroll/Margin/VBox" instance=ExtResource("2")]
 unique_name_in_owner = true
+visible = false
 
-[node name="ActionScroll" type="ScrollContainer" parent="VBox/MasterDetail"]
-size_flags_horizontal = 3
-horizontal_scroll_mode = 0
+[node name="RelationList" parent="Scroll/Margin/VBox" instance=ExtResource("3")]
+unique_name_in_owner = true
 
-[node name="ActionFrame" type="PanelContainer" parent="VBox/MasterDetail/ActionScroll"]
-size_flags_horizontal = 3
-size_flags_vertical = 3
+[node name="Separator" type="HSeparator" parent="Scroll/Margin/VBox"]
 
-[node name="ActionPanel" parent="VBox/MasterDetail/ActionScroll/ActionFrame" instance=ExtResource("4")]
+[node name="ActionPanel" parent="Scroll/Margin/VBox" instance=ExtResource("4")]
 unique_name_in_owner = true
diff --git a/scripts/ui/DiplomacyTexts.gd b/scripts/ui/DiplomacyTexts.gd
index e31788f..f478738 100644
--- a/scripts/ui/DiplomacyTexts.gd
+++ b/scripts/ui/DiplomacyTexts.gd
@@ -29,7 +29,7 @@ static func alliance(state: Node, player_id: String, target_id: String) -> Strin
 			return "Twój Ekskluzywizm jest za wysoki dla religii o takim Synkretyzmie."
 		"closeness":
 			var enemy: Religion = state.get_religion(dm.common_enemy(state, player_id, target_id))
-			return "Nie zgodzi się: potrzeba zaufania od %d (jest %s), ekonomii od %d (jest %s) albo zaufania od %d przy wspólnym wrogu (%s)." % [
+			return "Nie zgodzi się: potrzeba zaufania od %d (jest %s), gospodarki od %d (jest %s) albo zaufania od %d przy wspólnym wrogu (%s)." % [
 				int(DiplomacyManager.ALLIANCE_TRUST_THRESHOLD), UIConstants.format_number(rel.theological_trust),
 				int(DiplomacyManager.ALLIANCE_ECONOMIC_THRESHOLD), UIConstants.format_number(rel.economic_cooperation),
 				int(DiplomacyManager.ALLIANCE_COMMON_ENEMY_TRUST), "brak" if enemy == null else enemy.display_name]
@@ -70,7 +70,7 @@ static func council_axis(state: Node, player_id: String, target_id: String, axis
 			return "jej frakcje są przeciw"
 	return UNAVAILABLE
 
-# Oś i przesunięcie obu stron. Jak w zakładce Wiara: pierwszy biegun wysoki, bo liczba rośnie w jego stronę.
+# Oś i przesunięcie obu stron. Pierwszy biegun wysoki, bo liczba rośnie w jego stronę.
 static func council_forecast(state: Node, player_id: String, other_id: String, axis: String) -> String:
 	var shift := DiplomacyManager.new().council_shift(state, player_id, other_id, axis)
 	var own: float = state.get_religion(player_id).get_axis(axis)
@@ -170,7 +170,7 @@ static func coalition(state: Node, player_id: String, target_id: String) -> Stri
 				DiplomacyManager.new().get_or_create_relation(state, player_id, target_id).military_tension),
 				int(CoalitionManager.MIN_TENSION)]
 		"no_reason":
-			return "Brak powodu. Daje go religia, która prowadzi wypowiedzianą przez siebie wojnę, w ostatnich %d turach zabrała w takiej wojnie ziemię albo jest potępiona interdyktem." % CoalitionManager.ANNEXATION_MEMORY_TURNS
+			return "Brak powodu: nie prowadzi wojny, którą sama wypowiedziała, nie zabrała w takiej ziemi od %d tur i nie jest potępiona." % CoalitionManager.ANNEXATION_MEMORY_TURNS
 		"nobody":
 			return "Nikt się nie zgodzi. Każda inna religia już przegrała, jest zmęczona wojną, ma z celem napięcie poniżej %d, łączy ją z nim sojusz, wasalstwo albo koalicja, walczy z Tobą albo jedno z Was działa przeciw drugiemu (wsparcie wroga, koalicja)." % int(CoalitionManager.MIN_TENSION)
 		"tired":
@@ -329,3 +329,18 @@ static func _trust(rel: RelationState, threshold: float) -> String:
 static func _npc_tension(rel: RelationState) -> String:
 	return "Nie zgodzi się: napięcie %s, a musi być poniżej %d." % [
 		UIConstants.format_number(rel.military_tension), int(DiplomacyManager.CONSENT_TENSION_LIMIT)]
+
+# Najbliższy próg miary relacji: {"at": próg, "text": co się przy nim zmienia}.
+static func trust_mark(value: float) -> Dictionary:
+	for row: Array in [[DiplomacyManager.MISSIONARIES_TRUST_THRESHOLD, "misjonarze"], [DiplomacyManager.COUNCIL_TRUST_THRESHOLD, "sobór"]]:
+		if value <= row[0]:
+			return {"at": row[0], "text": "%s: ponad %d" % [row[1], int(row[0])]}
+	return {"at": DiplomacyManager.ALLIANCE_TRUST_THRESHOLD, "text": "sojusz: od %d" % int(DiplomacyManager.ALLIANCE_TRUST_THRESHOLD)}
+
+static func economy_mark() -> Dictionary:
+	return {"at": DiplomacyManager.ALLIANCE_ECONOMIC_THRESHOLD, "text": "sojusz: od %d" % int(DiplomacyManager.ALLIANCE_ECONOMIC_THRESHOLD)}
+
+static func tension_mark(value: float) -> Dictionary:
+	if value > DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE:
+		return {"at": DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE, "text": "rozmowy: do %d" % int(DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE)}
+	return {"at": DiplomacyManager.CONSENT_TENSION_LIMIT, "text": "sojusz: poniżej %d" % int(DiplomacyManager.CONSENT_TENSION_LIMIT)}
diff --git a/scripts/ui/UIConstants.gd b/scripts/ui/UIConstants.gd
index dab398c..092a296 100644
--- a/scripts/ui/UIConstants.gd
+++ b/scripts/ui/UIConstants.gd
@@ -83,6 +83,18 @@ static func religion_accent_color(religion_id: String) -> Color:
 	return RELIGION_ACCENT_COLOR_DEFAULT
 
 # Cechy religii w grze (spec 23, etap 8a). Liczby pochodzą z TraitManager.
+# Nazwy na przyciski, na których pełna się nie mieści; religia ze schizmy ma tylko pełną.
+const SHORT_NAMES: Dictionary = {
+	"western_christianity": "Zachód",
+	"eastern_christianity": "Bizancjum",
+	"coptic_christianity": "Koptowie",
+	"arabian_paganism": "Arabowie",
+	"slavic_paganism": "Słowianie",
+}
+
+static func short_name(religion: Religion) -> String:
+	return SHORT_NAMES.get(religion.id, religion.display_name)
+
 const TRAIT_INFO: Dictionary = {
 	TraitManager.UMMA: {
 		"name": "Umma",
diff --git a/scripts/ui/dialogs/ConfirmPopup.gd b/scripts/ui/dialogs/ConfirmPopup.gd
new file mode 100644
index 0000000..e6db3f1
--- /dev/null
+++ b/scripts/ui/dialogs/ConfirmPopup.gd
@@ -0,0 +1,45 @@
+class_name ConfirmPopup
+extends Window
+
+# Potwierdzenie akcji w stylu pozostałych okienek decyzji: przyciemnione tło i szerokie przyciski z nazwą akcji.
+# To Window, więc samo zatrzymuje mysz i klawisze całej gry, gdziekolwiek w drzewie leży.
+signal confirmed
+signal canceled
+
+var dialog_text: String:
+	get: return _body.text
+	set(value): _body.text = value
+
+@onready var _body: Label = %BodyLabel
+@onready var _ok: Button = %OkButton
+@onready var _cancel: Button = %CancelButton
+
+func _ready() -> void:
+	%BackgroundDim.color = UIConstants.COLOR_MODAL_DIM
+	_ok.pressed.connect(_close.bind("confirmed"))
+	_cancel.pressed.connect(_close.bind("canceled"))
+	get_parent().get_viewport().size_changed.connect(_fit)
+
+func ask(action_name: String) -> void:
+	_ok.text = action_name
+	_fit()
+	popup()
+
+func get_ok_button() -> Button:
+	return _ok
+
+func get_cancel_button() -> Button:
+	return _cancel
+
+func _fit() -> void:
+	position = Vector2i.ZERO
+	size = Vector2i(get_parent().get_viewport().get_visible_rect().size.ceil())
+
+func _close(result: String) -> void:
+	hide()
+	emit_signal(result)
+
+func _input(event: InputEvent) -> void:
+	if visible and event.is_action_pressed("ui_cancel"):
+		set_input_as_handled()
+		_close("canceled")
diff --git a/scripts/ui/dialogs/ConfirmPopup.gd.uid b/scripts/ui/dialogs/ConfirmPopup.gd.uid
new file mode 100644
index 0000000..af808d4
--- /dev/null
+++ b/scripts/ui/dialogs/ConfirmPopup.gd.uid
@@ -0,0 +1 @@
+uid://dv3bsc8tnk0it
diff --git a/scripts/ui/world/ActionPanel.gd b/scripts/ui/world/ActionPanel.gd
index 4ff33b7..dc8d090 100644
--- a/scripts/ui/world/ActionPanel.gd
+++ b/scripts/ui/world/ActionPanel.gd
@@ -6,17 +6,28 @@ signal state_changed
 const AxisDeltaPickerScene := preload("res://scenes/ui/world/AxisDeltaPicker.tscn")
 const CouncilAxisPickerScene := preload("res://scenes/ui/world/CouncilAxisPicker.tscn")
 
+# Przycisk potwierdzenia nazywa akcję, zamiast mówić „OK”.
+const CONFIRM_NAMES: Dictionary = {
+	"interdykt": "Rzuć interdykt",
+	"rewanz": "Wypowiedz wojnę",
+	"break_alliance": "Zerwij sojusz",
+	"convene": "Zwołaj koalicję",
+	"leave_coalition": "Wystąp z koalicji",
+	"renounce": "Wypowiedz zwierzchnictwo",
+	"release": "Zwolnij wasala",
+}
+
 var state: Node = null
 var target_id: String = ""
 var _pending_action: String = ""	# akcja czekająca na potwierdzenie; otwarty wybór soboru od niej nie zależy
 var _guard_until_msec: int = 0
 
 @onready var _name_label: Label = %TargetNameLabel
-@onready var _subtitle_label: Label = %SubtitleLabel
 @onready var _trait_label: Label = %TraitLabel
-@onready var _trust_label: Label = %TrustLabel
-@onready var _econ_label: Label = %EconLabel
-@onready var _tension_label: Label = %TensionLabel
+@onready var _bars: VBoxContainer = %Bars
+@onready var _rows: VBoxContainer = %Rows
+@onready var _available_label: Label = %AvailableLabel
+@onready var _blocked_label: Label = %BlockedLabel
 @onready var _grievance_box: PanelContainer = %GrievanceBox
 @onready var _grievance_label: Label = %GrievanceLabel
 @onready var _coalition_box: PanelContainer = %CoalitionBox
@@ -39,13 +50,16 @@ var _guard_until_msec: int = 0
 @onready var _closed_label: Label = %ClosedLabel
 @onready var _picker_container: VBoxContainer = %PickerContainer
 @onready var _picker_label: Label = %PickerLabel
-@onready var _confirm_dialog: ConfirmationDialog = %ConfirmDialog
+@onready var _confirm_dialog: ConfirmPopup = %ConfirmDialog
 
 var _picker: AxisDeltaPicker = null			# sobór wasalski: oś i wielkość
 var _council_picker: CouncilAxisPicker = null	# sobór ekumeniczny: sama oś
+var _order: Dictionary = {}		# wiersz → miejsce ze sceny; wiersze wędrują między grupami
 var _ok_guard: Timer = null	# do końca OK okienka potwierdzenia jest nieaktywne
 
 func _ready() -> void:
+	for row: Node in _rows.get_children():
+		_order[row] = _order.size()
 	_picker = AxisDeltaPickerScene.instantiate()
 	_picker_container.add_child(_picker)
 	_picker.executed.connect(_on_picker_executed)
@@ -99,12 +113,13 @@ func refresh() -> void:
 		_hide_all()
 		return
 
-	_name_label.text = "%s %s" % [target.icon, target.display_name]
+	_bars.visible = true
+	_rows.visible = true
+	_name_label.text = "%s %s · %s" % [target.icon, target.display_name, _build_subtitle(target, player)]
 	var rel := _get_rel()
-	_trust_label.text = "Zaufanie %s" % UIConstants.format_number(rel.theological_trust)
-	_econ_label.text = "Ekonomia %d" % int(rel.economic_cooperation)
-	_tension_label.text = "Napięcie %d" % int(rel.military_tension)
-	_subtitle_label.text = _build_subtitle(target, player)
+	(%TrustBar as RelationBar).show_value(rel.theological_trust, DiplomacyTexts.trust_mark(rel.theological_trust))
+	(%EconomyBar as RelationBar).show_value(rel.economic_cooperation, DiplomacyTexts.economy_mark())
+	(%TensionBar as RelationBar).show_value(rel.military_tension, DiplomacyTexts.tension_mark(rel.military_tension))
 	_trait_label.text = TraitTexts.line(target)
 	_trait_label.visible = _trait_label.text != ""
 
@@ -113,6 +128,7 @@ func refresh() -> void:
 	_refresh_buttons(player, target, rel)
 	if closed != "":
 		_disable_buttons(closed)
+	_sort_rows()
 	_refresh_open_picker()
 
 # "" = gracz może działać; inaczej powód blokady wszystkich akcji.
@@ -133,10 +149,9 @@ func _is_blocked() -> bool:
 func _guard_next_click() -> void:
 	_guard_until_msec = Time.get_ticks_msec() + ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC
 
-# Okienko otwiera się nad przyciskami, więc drugie kliknięcie w przycisk nie może trafić w jego OK.
-func _open_confirm() -> void:
-	_confirm_dialog.reset_size()
-	_confirm_dialog.popup_centered()
+# Okienko otwiera się nad przyciskami, więc drugie kliknięcie w przycisk nie może trafić w jego potwierdzenie.
+func _open_confirm(action_name: String) -> void:
+	_confirm_dialog.ask(action_name)
 	_confirm_dialog.get_ok_button().disabled = true
 	_ok_guard.start(ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC / 1000.0)
 
@@ -152,10 +167,37 @@ func _cancel_pending() -> void:
 	_confirm_dialog.hide()
 
 func _disable_buttons(reason: String) -> void:
-	for button: Button in [_alliance_btn, _break_alliance_btn, _interdict_btn, _missionaries_btn, _ecu_council_btn,
-			_legate_btn, _convene_btn, _leave_coalition_btn, _vassal_patron_btn, _vassal_client_btn, _vassal_council_btn, _renounce_btn, _release_btn, _rewanz_btn]:
-		button.disabled = true
-		button.tooltip_text = reason
+	for row: Node in _rows.get_children():
+		if row is HBoxContainer:
+			_set_row(row.get_child(0), reason, "")
+			row.get_child(1).text = ""	# powód jest już raz nad przyciskami
+
+# Wiersz akcji: przycisk, a obok niego skutek albo powód blokady.
+func _set_row(button: Button, blocked: String, effect: String) -> void:
+	button.disabled = blocked != ""
+	button.tooltip_text = blocked
+	(button.get_parent().get_child(1) as Label).text = blocked if blocked != "" else effect
+
+# Najpierw to, co można zrobić. Przestawienie wiersza nie zabiera fokusu przyciskowi.
+func _sort_rows() -> void:
+	var groups: Array = [[], []]
+	for row: Node in _rows.get_children():
+		if row is HBoxContainer:
+			var button: Button = row.get_child(0)
+			row.visible = button.visible
+			if button.visible:
+				groups[1 if button.disabled else 0].append(row)
+	var at := 0
+	for i in 2:
+		var heading: Label = [_available_label, _blocked_label][i]
+		heading.visible = not groups[i].is_empty()
+		for node: Node in [heading] + _in_order(groups[i]):
+			_rows.move_child(node, at)
+			at += 1
+
+func _in_order(rows: Array) -> Array:
+	rows.sort_custom(func(a: Node, b: Node) -> bool: return _order[a] < _order[b])
+	return rows
 
 func _build_subtitle(target: Religion, player: Religion) -> String:
 	var parts: Array[String] = []
@@ -226,120 +268,112 @@ func _refresh_coalition(player: Religion, target: Religion) -> void:
 	_coalition_label.text = "\n".join(lines)
 
 func _refresh_buttons(player: Religion, target: Religion, rel: RelationState) -> void:
-	_alliance_btn.visible = not rel.alliance_active
-	_break_alliance_btn.visible = rel.alliance_active
-	_break_alliance_btn.text = "💔 Zerwij sojusz (−%d⚑)" % DiplomacyManager.BREAK_ALLIANCE_PRESTIGE_LOSS
-	_renounce_btn.text = "⛓ Wypowiedz zwierzchnictwo (−%d⚑)" % DiplomacyManager.RENOUNCE_PRESTIGE_LOSS
-	_break_alliance_btn.disabled = false
-	_break_alliance_btn.tooltip_text = "Wymaga potwierdzenia"
 	var dm := DiplomacyManager.new()
-	var terms: Array[String] = []
-	_refresh_action(_alliance_btn, "🔗 Sojusz", "Sojusz", DiplomacyTexts.alliance(state, player.id, target.id), terms,
+	var notes: Array[String] = []
+	_alliance_btn.visible = not rel.alliance_active
+	_refresh_action(_alliance_btn, "🔗 Sojusz", DiplomacyTexts.alliance(state, player.id, target.id),
+		"Zgodzi się. Napięcie spada o %d." % int(DiplomacyManager.ALLIANCE_TENSION_DROP),
 		dm.action_cost(state, DiplomacyManager.ALLIANCE_PRESTIGE_COST, player.id, target.id))
-	_refresh_action(_ecu_council_btn, "⚖ Sobór ekum.", "Sobór", DiplomacyTexts.council(state, player.id, target.id), terms,
+	_refresh_action(_ecu_council_btn, "⚖ Sobór ekum.", DiplomacyTexts.council(state, player.id, target.id),
+		"Zgodzi się. Zbliżacie się na wybranej osi, a zaufanie rośnie.",
 		dm.action_cost(state, DiplomacyManager.COUNCIL_PRESTIGE_COST, player.id, target.id))
-	_refresh_action(_missionaries_btn, "📜 Misjonarze", "Misjonarze", DiplomacyTexts.missionaries(state, player.id, target.id), terms,
+	_refresh_action(_missionaries_btn, "📜 Misjonarze", DiplomacyTexts.missionaries(state, player.id, target.id),
+		"Zaufanie wzrośnie za %s." % UIConstants.turns_text(DiplomacyManager.MISSIONARIES_TURNS),
 		dm.action_cost(state, DiplomacyManager.MISSIONARIES_PRESTIGE_COST, player.id, target.id))
-	_refresh_action(_interdict_btn, "⛔ Interdykt", "Interdykt", DiplomacyTexts.interdict(state, player.id, target.id), terms,
+	_refresh_action(_interdict_btn, "⛔ Interdykt", DiplomacyTexts.interdict(state, player.id, target.id),
+		"Zaufanie spada o %d, a napięcie rośnie o %d." % [
+			int(DiplomacyManager.INTERDICT_TRUST_DECREASE), int(DiplomacyManager.INTERDICT_TENSION_INCREASE)],
 		DiplomacyManager.INTERDICT_PRESTIGE_COST)
 	_legate_btn.visible = player.action_id == OwnActionManager.PAPAL_LEGATE
 	if _legate_btn.visible:
-		_refresh_legate(player, target, rel, terms)
+		_refresh_legate(player, target, rel)
 	var coalition := CoalitionManager.new().find_against(state, target.id)
 	var is_member := coalition != null and player.id in coalition.members
-	_leave_coalition_btn.visible = is_member
-	_leave_coalition_btn.text = "🔻 Wystąp z koalicji (−%d⚑)" % CoalitionManager.LEAVE_PRESTIGE_LOSS
-	_leave_coalition_btn.disabled = false
-	_leave_coalition_btn.tooltip_text = "Wymaga potwierdzenia"
 	_convene_btn.visible = not is_member
-	_refresh_action(_convene_btn, "🔻 Zwołaj koalicję", "Koalicja", DiplomacyTexts.coalition(state, player.id, target.id), terms,
-		CoalitionManager.PRESTIGE_COST, DiplomacyTexts.coalition_call(state, player.id, target.id))
-	if rel.alliance_active:
-		terms.append(DiplomacyTexts.ally_help(state, player.id, target.id))
+	_refresh_action(_convene_btn, "🔻 Zwołaj koalicję", DiplomacyTexts.coalition(state, player.id, target.id),
+		_sentence(DiplomacyTexts.coalition_call(state, player.id, target.id)), CoalitionManager.PRESTIGE_COST)
 	# O zostaniu wasalem decyduje sam gracz, więc jego przewaga nie chowa przycisku.
 	var can_bond := player.suzerain_id == "" and target.suzerain_id != player.id
 	_vassal_patron_btn.visible = can_bond
-	_refresh_action(_vassal_patron_btn, "👑 Wasal: patron", "Ty jako patron", DiplomacyTexts.suzerainty(state, target.id, player.id), terms)
+	_refresh_action(_vassal_patron_btn, "👑 Przyjmij wasala", DiplomacyTexts.suzerainty(state, target.id, player.id),
+		"Zgodzi się. Zostaje Twoim wasalem, a Ty zyskujesz %d prestiżu." % TraitManager.new().vassal_prestige(player))
 	_vassal_client_btn.visible = can_bond
-	_refresh_action(_vassal_client_btn, "⛰ Wasal: klient", "Ty jako wasal", DiplomacyTexts.suzerainty(state, player.id, target.id), terms)
+	_refresh_action(_vassal_client_btn, "⛰ Zostań wasalem", DiplomacyTexts.suzerainty(state, player.id, target.id),
+		"Ta religia zostaje Twoim patronem i dostaje od Ciebie trybut.")
 	_vassal_council_btn.visible = target.suzerain_id == player.id
-	_refresh_action(_vassal_council_btn, "⚖↓ Sobór wasalski", "Sobór wasalski", DiplomacyTexts.vassal_council(state, player.id, target.id), terms,
-		DiplomacyManager.VASSAL_COUNCIL_PRESTIGE_COST)
-	if not dm.has_contact(state, player.id, target.id):
-		var pricier := "sobór i misjonarze" if rel.alliance_active else "sojusz, sobór i misjonarze"
-		terms.append("Brak kontaktu: %s kosztują więcej (×%.1f)." % [pricier, DiplomacyManager.NO_CONTACT_COST_MULTIPLIER])
-	_terms_label.text = "\n".join(terms)
-	_terms_label.visible = _closed_text() == ""
+	_refresh_action(_vassal_council_btn, "⚖↓ Sobór wasalski", DiplomacyTexts.vassal_council(state, player.id, target.id),
+		"Przesuwasz wybraną oś wasala.", DiplomacyManager.VASSAL_COUNCIL_PRESTIGE_COST)
+
+	# Wyjścia z więzi zawsze można użyć; skutki rozwija okienko potwierdzenia.
+	_break_alliance_btn.visible = rel.alliance_active
+	_refresh_action(_break_alliance_btn, "💔 Zerwij sojusz (−%d⚑)" % DiplomacyManager.BREAK_ALLIANCE_PRESTIGE_LOSS, "",
+		"Napięcie rośnie o %d." % int(DiplomacyManager.BREAK_ALLIANCE_TENSION_INCREASE))
+	_leave_coalition_btn.visible = is_member
+	_refresh_action(_leave_coalition_btn, "🔻 Wystąp z koalicji (−%d⚑)" % CoalitionManager.LEAVE_PRESTIGE_LOSS, "",
+		"Kończy się Twoja pomoc w wojnach koalicji.")
 	_renounce_btn.visible = player.suzerain_id == target.id
+	_refresh_action(_renounce_btn, "⛓ Wypowiedz zwierzchnictwo (−%d⚑)" % DiplomacyManager.RENOUNCE_PRESTIGE_LOSS, "",
+		"Napięcie rośnie o %d." % int(DiplomacyManager.RENOUNCE_TENSION_INCREASE))
 	_release_btn.visible = target.suzerain_id == player.id
-	for button: Button in [_renounce_btn, _release_btn]:
-		button.disabled = false
-		button.tooltip_text = "Wymaga potwierdzenia"
+	_refresh_action(_release_btn, "🔓 Zwolnij wasala", "",
+		"Bez kosztu. Napięcie spada o %d." % int(DiplomacyManager.RELEASE_TENSION_DROP))
 	_rewanz_btn.visible = _grievance_active(player, target)
-	_rewanz_btn.tooltip_text = _rewanz_block_text(player, target) if _rewanz_btn.visible else ""
-	_rewanz_btn.disabled = _rewanz_btn.tooltip_text != ""
+	_refresh_action(_rewanz_btn, "⚔ Rewanż", _rewanz_block_text(player, target) if _rewanz_btn.visible else "",
+		"Wypowiadasz wojnę.", WarManager.new().declare_cost("rewanz"))
+
+	if rel.alliance_active:
+		notes.append(DiplomacyTexts.ally_help(state, player.id, target.id))
+	if not dm.has_contact(state, player.id, target.id):
+		var pricier := "sobór i misjonarze" if rel.alliance_active else "sojusz, sobór i misjonarze"
+		notes.append("Brak kontaktu: %s kosztują więcej (×%.1f)." % [pricier, DiplomacyManager.NO_CONTACT_COST_MULTIPLIER])
+	_terms_label.text = "\n".join(notes)
+	_terms_label.visible = _closed_text() == "" and not notes.is_empty()
 
-func _refresh_legate(player: Religion, target: Religion, rel: RelationState, terms: Array[String]) -> void:
+func _sentence(text: String) -> String:
+	return text.left(1).to_upper() + text.substr(1)
+
+func _refresh_legate(player: Religion, target: Religion, rel: RelationState) -> void:
 	var actions := OwnActionManager.new()
-	_refresh_action(_legate_btn, "🕊 Legat papieski", "Legat papieski",
-		OwnActionTexts.block_text(state, player, actions.block_reason(state, player, target.id)), terms, actions.cost(player),
-		"zaufanie %s → %s, następny za %s." % [UIConstants.format_number(rel.theological_trust),
+	_refresh_action(_legate_btn, "🕊 Legat papieski",
+		OwnActionTexts.block_text(state, player, actions.block_reason(state, player, target.id)),
+		"Zaufanie %s → %s, następny za %s." % [UIConstants.format_number(rel.theological_trust),
 			UIConstants.format_number(actions.legate_trust(state, player, target.id)),
-			UIConstants.turns_text(OwnActionManager.COOLDOWNS[OwnActionManager.PAPAL_LEGATE])])
+			UIConstants.turns_text(OwnActionManager.COOLDOWNS[OwnActionManager.PAPAL_LEGATE])], actions.cost(player))
 
-# Akcja, której warunki widać przed kliknięciem: koszt na przycisku, odpowiedź NPC albo powód odmowy pod przyciskami.
-func _refresh_action(button: Button, caption: String, term: String, blocked: String, terms: Array[String], cost: int = 0,
-		allowed: String = "możliwe.") -> void:
+func _refresh_action(button: Button, caption: String, blocked: String, effect: String, cost: int = 0) -> void:
 	button.text = caption if cost == 0 else "%s (%d⚑)" % [caption, cost]
-	button.disabled = blocked != ""
-	button.tooltip_text = blocked
-	if button.visible:
-		terms.append("%s: %s" % [term, blocked if blocked != "" else allowed])
+	_set_row(button, blocked, effect)
 
 # === Akcje ===
 func _invoke_alliance() -> void:
-	if _is_blocked():
-		return
-	var dm := DiplomacyManager.new()
-	var _ok := dm.declare_alliance(state, state.player_religion_id, target_id)
-	emit_signal("state_changed")
-	refresh()
+	if not _is_blocked():
+		_finish(DiplomacyManager.new().declare_alliance(state, state.player_religion_id, target_id))
 
 func _invoke_missionaries() -> void:
-	if _is_blocked():
-		return
-	var dm := DiplomacyManager.new()
-	var _ok := dm.send_missionaries(state, state.player_religion_id, target_id)
-	emit_signal("state_changed")
-	refresh()
+	if not _is_blocked():
+		_finish(DiplomacyManager.new().send_missionaries(state, state.player_religion_id, target_id))
 
 func _invoke_legate() -> void:
-	if _is_blocked():
-		return
-	if not OwnActionManager.new().use(state, state.get_player_religion(), target_id):
-		refresh()
-		return
-	# Teksty pod przyciskami się skracają i przewinięty panel się dosuwa, więc drugi klik mógłby trafić w inny przycisk.
-	_guard_next_click()
-	emit_signal("state_changed")
-	refresh()
-	_guard_next_click()
+	if not _is_blocked():
+		_finish(OwnActionManager.new().use(state, state.get_player_religion(), target_id))
 
 func _invoke_vassal_patron() -> void:
-	if _is_blocked():
-		return
-	var dm := DiplomacyManager.new()
-	var _ok := dm.recognize_suzerainty(state, target_id, state.player_religion_id)
-	emit_signal("state_changed")
-	refresh()
+	if not _is_blocked():
+		_finish(DiplomacyManager.new().recognize_suzerainty(state, target_id, state.player_religion_id))
 
 func _invoke_vassal_client() -> void:
-	if _is_blocked():
-		return
-	var dm := DiplomacyManager.new()
-	var _ok := dm.recognize_suzerainty(state, state.player_religion_id, target_id)
-	emit_signal("state_changed")
+	if not _is_blocked():
+		_finish(DiplomacyManager.new().recognize_suzerainty(state, state.player_religion_id, target_id))
+
+# Wiersze przechodzą między grupami, więc drugi klik dwukliku trafiłby w inną akcję.
+# Blokada działa już podczas sygnału, a czas liczy się od końca odświeżenia.
+func _finish(ok: bool) -> void:
+	if ok:
+		_guard_next_click()
+		emit_signal("state_changed")
 	refresh()
+	if ok:
+		_guard_next_click()
 
 func _show_picker(kind: String) -> void:
 	if _is_blocked():
@@ -373,18 +407,16 @@ func _refresh_open_picker() -> void:
 func _on_council_axis_chosen(axis: String) -> void:
 	if _is_blocked():
 		return
-	var _ok := DiplomacyManager.new().ecumenical_council(state, state.player_religion_id, target_id, axis)
+	var ok := DiplomacyManager.new().ecumenical_council(state, state.player_religion_id, target_id, axis)
 	_picker_container.visible = false
-	emit_signal("state_changed")
-	refresh()
+	_finish(ok)
 
 func _on_picker_executed(axis: String, delta: float) -> void:
 	if _is_blocked():
 		return
-	var _ok := DiplomacyManager.new().vassal_council(state, state.player_religion_id, target_id, axis, delta)
+	var ok := DiplomacyManager.new().vassal_council(state, state.player_religion_id, target_id, axis, delta)
 	_picker_container.visible = false
-	emit_signal("state_changed")
-	refresh()
+	_finish(ok)
 
 func _request_confirm(kind: String) -> void:
 	if _is_blocked():
@@ -426,7 +458,7 @@ func _request_confirm(kind: String) -> void:
 	elif kind == "release":
 		_confirm_dialog.dialog_text = "Zwolnić wasala: %s?\nBez kosztu, napięcie spada o %d.\n%s" % [
 			name, int(DiplomacyManager.RELEASE_TENSION_DROP), _patronage_break_text()]
-	_open_confirm()
+	_open_confirm(CONFIRM_NAMES[kind])
 
 func _patronage_break_text() -> String:
 	return "Do patronatu możecie wrócić od tury %d." % (state.current_turn + DiplomacyManager.VASSALAGE_REPEAT_TURNS)
@@ -452,10 +484,7 @@ func _on_confirmed() -> void:
 		DiplomacyManager.new().renounce_suzerainty(state, state.player_religion_id)
 	elif action == "release":
 		DiplomacyManager.new().release_vassal(state, state.player_religion_id, target_id)
-	_guard_next_click()	# przed sygnałem i ponownie po odświeżeniu, które trwa
-	emit_signal("state_changed")
-	refresh()
-	_guard_next_click()
+	_finish(true)
 
 func _on_confirm_canceled() -> void:
 	_pending_action = ""
@@ -478,5 +507,7 @@ func _hide_all() -> void:
 	_name_label.text = ""
 	_trait_label.visible = false
 	_terms_label.visible = false
+	_bars.visible = false
+	_rows.visible = false
 	_grievance_box.visible = false
 	_coalition_box.visible = false
diff --git a/scripts/ui/world/ConflictSection.gd b/scripts/ui/world/ConflictSection.gd
index e1274b6..3816ca8 100644
--- a/scripts/ui/world/ConflictSection.gd
+++ b/scripts/ui/world/ConflictSection.gd
@@ -32,6 +32,7 @@ func refresh() -> void:
 	if state == null:
 		return
 	for child in _list_vbox.get_children():
+		_list_vbox.remove_child(child)	# od razu, żeby okno wiedziało, że wciśnięty przycisk oddał fokus
 		child.queue_free()
 
 	var player_id: String = state.player_religion_id
@@ -88,8 +89,8 @@ func _build_row(war: War, player_id: String) -> VBoxContainer:
 	row.add_child(info)
 	row.add_child(buttons)
 	var title := Label.new()
-	title.text = "🔥 %s · %s · %s · %s" % [
-		other.display_name,
+	title.text = "%s %s · %s · %s · %s" % [
+		other.icon, other.display_name,
 		"atakujesz" if is_attacker else "bronisz się",
 		UIConstants.casus_belli_label(war.casus_belli),
 		WAR_STATE_TEXTS.get(war.state, war.state),
diff --git a/scripts/ui/world/RelationBar.gd b/scripts/ui/world/RelationBar.gd
new file mode 100644
index 0000000..22678d7
--- /dev/null
+++ b/scripts/ui/world/RelationBar.gd
@@ -0,0 +1,30 @@
+class_name RelationBar
+extends HBoxContainer
+
+# Jedna miara relacji (zaufanie, gospodarka, napięcie): nazwa, pasek z kreską najbliższego progu, liczba i opis progu.
+
+@export var title: String = ""
+@export var fill_color: Color = Color.WHITE
+
+var _mark: float = -1.0
+
+@onready var _bar: ProgressBar = %Bar
+
+func _ready() -> void:
+	(%TitleLabel as Label).text = title
+	var fill := _bar.get_theme_stylebox("fill").duplicate() as StyleBoxFlat
+	fill.bg_color = fill_color
+	_bar.add_theme_stylebox_override("fill", fill)
+	_bar.draw.connect(_draw_mark)
+
+# mark: {"at": próg, "text": opis}, z DiplomacyTexts.
+func show_value(value: float, mark: Dictionary) -> void:
+	_bar.value = value
+	(%ValueLabel as Label).text = UIConstants.format_number(value)
+	(%MarkLabel as Label).text = mark["text"]
+	_mark = mark["at"]
+	_bar.queue_redraw()
+
+func _draw_mark() -> void:
+	var x := _bar.size.x * _mark / 100.0
+	_bar.draw_line(Vector2(x, -3.0), Vector2(x, _bar.size.y + 3.0), UIConstants.COLOR_INK, 2.0)
diff --git a/scripts/ui/world/RelationBar.gd.uid b/scripts/ui/world/RelationBar.gd.uid
new file mode 100644
index 0000000..60d06eb
--- /dev/null
+++ b/scripts/ui/world/RelationBar.gd.uid
@@ -0,0 +1 @@
+uid://wbisyyn6ujdv
diff --git a/scripts/ui/world/RelationList.gd b/scripts/ui/world/RelationList.gd
index cc8830c..fa3a628 100644
--- a/scripts/ui/world/RelationList.gd
+++ b/scripts/ui/world/RelationList.gd
@@ -1,5 +1,7 @@
 class_name RelationList
-extends ScrollContainer
+extends GridContainer
+
+# Religie jako przyciski u góry okna Świat; szczegóły wybranej pokazuje ActionPanel.
 
 signal religion_selected(id: String)
 
@@ -9,8 +11,6 @@ var state: Node = null
 var _selected_id: String = ""
 var _items: Dictionary = {}
 
-@onready var _vbox: VBoxContainer = %ItemsVBox
-
 func bind_state(s: Node) -> void:
 	state = s
 	refresh()
@@ -23,10 +23,6 @@ func set_selected(id: String) -> void:
 func refresh() -> void:
 	if state == null:
 		return
-	for child in _vbox.get_children():
-		child.queue_free()
-	_items.clear()
-
 	var player_id: String = state.player_religion_id
 	var others: Array[Religion] = []
 	for r: Religion in state.all_religions():
@@ -36,15 +32,22 @@ func refresh() -> void:
 	others.sort_custom(func(a: Religion, b: Religion) -> bool:
 		return _sort_key(a) < _sort_key(b))
 
-	for r: Religion in others:
-		var rel := _get_relation(r.id)
-		var marker := _compute_marker(r)
-		var item: RelationListItem = RelationListItemScene.instantiate()
-		_vbox.add_child(item)
-		item.set_data(rel, r, marker)
-		item.set_selected(r.id == _selected_id)
-		item.pressed.connect(_on_item_pressed)
-		_items[r.id] = item
+	# Przyciski zostają te same, żeby odświeżenie nie zabierało fokusu.
+	var ids := others.map(func(r: Religion) -> String: return r.id)
+	for id: String in _items.keys():
+		if not ids.has(id):
+			_items[id].queue_free()
+			_items.erase(id)
+	for i in others.size():
+		var r := others[i]
+		if not _items.has(r.id):
+			var item: RelationListItem = RelationListItemScene.instantiate()
+			add_child(item)
+			item.chosen.connect(_on_item_pressed)
+			_items[r.id] = item
+		_items[r.id].set_data(r, _compute_marker(r))
+		_items[r.id].set_selected(r.id == _selected_id)
+		move_child(_items[r.id], i)
 
 func _get_relation(other_id: String) -> RelationState:
 	var dm := DiplomacyManager.new()
diff --git a/scripts/ui/world/RelationListItem.gd b/scripts/ui/world/RelationListItem.gd
index f9d4814..e991be2 100644
--- a/scripts/ui/world/RelationListItem.gd
+++ b/scripts/ui/world/RelationListItem.gd
@@ -1,52 +1,37 @@
 class_name RelationListItem
-extends PanelContainer
+extends Button
 
-signal pressed(religion_id: String)
+signal chosen(religion_id: String)
+
+const MARKER_TEXTS: Dictionary = {
+	"⚔": "wojna z Tobą",
+	"●": "w koalicji przeciw Tobie",
+	"🔗": "sojusz",
+	"↑👑": "Twój wasal",
+	"⛰": "Twój patron",
+	"⚠": "potępiła Cię interdyktem",
+}
 
 var religion: Religion = null
-var relation: RelationState = null
 var marker: String = ""
 var is_selected: bool = false
 
-@onready var _btn: Button = %RowButton
-@onready var _name_label: Label = %NameLabel
-@onready var _z_label: Label = %ZLabel
-@onready var _e_label: Label = %ELabel
-@onready var _n_label: Label = %NLabel
-@onready var _marker_label: Label = %MarkerLabel
-
 func _ready() -> void:
-	_btn.pressed.connect(_on_pressed)
+	pressed.connect(_on_pressed)
 
-func set_data(rel: RelationState, r: Religion, marker_text: String) -> void:
+func set_data(r: Religion, marker_text: String) -> void:
 	religion = r
-	relation = rel
 	marker = marker_text
-	if is_inside_tree():
-		_refresh()
+	text = "%s %s %s" % [r.icon, UIConstants.short_name(r), marker]
+	text = text.strip_edges()
+	tooltip_text = r.display_name
+	if marker != "":
+		tooltip_text += ": " + MARKER_TEXTS[marker]
 
 func set_selected(sel: bool) -> void:
 	is_selected = sel
-	if is_inside_tree():
-		_refresh_selection()
-
-func _refresh() -> void:
-	if religion == null:
-		return
-	_name_label.text = "%s %s" % [religion.icon, religion.display_name]
-	if relation != null:
-		_z_label.text = "Z %s" % UIConstants.format_number(relation.theological_trust)
-		_e_label.text = "E %d" % int(relation.economic_cooperation)
-		_n_label.text = "N %d" % int(relation.military_tension)
-	else:
-		_z_label.text = "Z 0"
-		_e_label.text = "E 0"
-		_n_label.text = "N 0"
-	_marker_label.text = marker
-	_refresh_selection()
-
-func _refresh_selection() -> void:
-	theme_type_variation = &"ListSelected" if is_selected else &"ListItem"
+	set_pressed_no_signal(sel)
 
 func _on_pressed() -> void:
-	emit_signal("pressed", religion.id if religion != null else "")
+	set_pressed_no_signal(is_selected)	# ponowne kliknięcie nie odznacza wybranej religii
+	emit_signal("chosen", religion.id if religion != null else "")
diff --git a/scripts/ui/world/WorldTab.gd b/scripts/ui/world/WorldTab.gd
index 5cf10ea..ddcd29e 100644
--- a/scripts/ui/world/WorldTab.gd
+++ b/scripts/ui/world/WorldTab.gd
@@ -5,6 +5,7 @@ signal state_changed
 
 var state: Node = null
 
+@onready var _scroll: ScrollContainer = %Scroll
 @onready var _conflict: ConflictSection = %ConflictSection
 @onready var _list: RelationList = %RelationList
 @onready var _action_panel: ActionPanel = %ActionPanel
@@ -47,8 +48,14 @@ func preselect_religion(religion_id: String) -> void:
 		return
 	if state.get_religion(religion_id) == null:
 		return
-	_list.set_selected(religion_id)
-	_action_panel.set_target(religion_id)
+	_on_religion_selected(religion_id)
+	_show_selected.call_deferred()
+
+# Wybór spoza okna (mapa, ostrzeżenie): jej nazwa i paski mają być widoczne, choćby okno było przewinięte.
+func _show_selected() -> void:
+	var bars: Control = _action_panel.get_node("%Bars")
+	if not _scroll.get_global_rect().encloses(bars.get_global_rect()):
+		_scroll.scroll_vertical = int(_list.position.y)
 
 func _on_state_changed() -> void:
 	refresh()
````

- [ ] **Step 4: TEST.** Oczekiwane: 106 skryptów, 1690 testów, wszystkie przechodzą, brak `SCRIPT ERROR`.

- [ ] **Step 5: Commit** (tylko pliki z listy razem z ich `.uid`): `feat(ui): nowy układ okna Świat (etap 25b)`

### Task 2: Religia wybrana w oknie i na mapie

Okno Świat i mapa wskazują tę samą religię. Jej ziemie mają obrys, a mapa przesuwa się tylko wtedy, gdy nie widać żadnego jej miasta. Kliknięcie obcej ziemi przy otwartym oknie zmienia religię.

**Files:**
- `scripts/ui/MainShell.gd`
- `scripts/ui/map/MapCanvas.gd`
- `scripts/ui/map/MapProvinceLayer.gd`
- `scripts/ui/map/MapTab.gd`
- `scripts/ui/map/MapView.gd`
- `scripts/ui/world/WorldTab.gd`
- `tests/ui/test_map_layout.gd`

- [ ] **Step 1: Testy.** Nałóż blok:

````diff
diff --git a/tests/ui/test_map_layout.gd b/tests/ui/test_map_layout.gd
index dfe480b..90721e8 100644
--- a/tests/ui/test_map_layout.gd
+++ b/tests/ui/test_map_layout.gd
@@ -314,6 +314,7 @@ func test_clicks_and_wheel_on_a_window_and_the_bar_do_not_reach_the_map() -> voi
 	for tab: String in ["faith", "world", "factions"]:
 		shell.set_current_tab(tab)
 		await _settle()
+		_view_before = [_map.zoom, _map.to_view(Vector2.ZERO)]	# okno Świat samo przesuwa mapę na wybraną religię
 		for scroll: ScrollContainer in shell.get_node("%GameWindow").find_children("*", "ScrollContainer", true, false):
 			if not scroll.is_visible_in_tree():
 				continue
@@ -530,3 +531,77 @@ func test_the_game_starts_with_the_view_of_my_lands() -> void:
 	_map.show_home()
 	assert_eq(_map.zoom, zoom)
 	assert_eq(_map._offset, offset)
+
+# Okno Świat i mapa wskazują tę samą religię; obca ziemia ją zmienia, własna otwiera prowincję.
+func test_the_world_window_and_the_map_choose_the_same_religion() -> void:
+	var shell := await _shell(Vector2i(1280, 720))
+	var panel: ActionPanel = shell.get_node("%WorldTab").get_node("%ActionPanel")
+	assert_true(_map.religion_outline.is_empty())
+	_map.reveal("arkona")
+	shell.set_current_tab("world")
+	await _settle()
+	var towns := _map._nodes.keys().filter(func(id: String) -> bool: return _map.owner_of(id) == panel.target_id)
+	assert_true(towns.any(func(id: String) -> bool: return _map.free_room().has_point(_town(id) - _map.global_position)),
+		"otwarcie okna pokazuje ziemie wybranej religii")
+	shell.get_node("%WorldTab").preselect_religion("western_christianity")
+	assert_eq(_map.shown_religion, "western_christianity")
+	assert_false(_map.religion_outline.is_empty())
+	_map.reveal("konstantynopol")
+	await _click(_town("konstantynopol"))
+	assert_eq(panel.target_id, "eastern_christianity")
+	assert_eq(_map.shown_religion, "eastern_christianity")
+	assert_true(shell.get_node("%WorldTab").get_node("%RelationList")._items["eastern_christianity"].is_selected)
+	assert_true(shell.get_node("%GameWindow").visible)
+	assert_false(_panel.visible, "prowincja się nie otwiera")
+	assert_eq(_map.selected_id, "")
+	_map.reveal("egipt")
+	await _click(_town("egipt"))
+	assert_true(_panel.visible, "własna ziemia otwiera prowincję")
+	assert_eq(_map.shown_religion, "", "okno Świat się zamknęło")
+	assert_true(_map.religion_outline.is_empty())
+	_map.reveal("rzym")
+	await _click(_town("rzym"))
+	assert_eq(_panel.current_province_id, "rzym", "bez okna Świat obca prowincja otwiera się jak zwykle")
+
+func test_the_outline_follows_the_owners_and_only_the_world_window_shows_it() -> void:
+	var shell := await _shell(Vector2i(1280, 720))
+	shell.set_current_tab("faith")
+	assert_true(_map.religion_outline.is_empty())
+	shell.set_current_tab("world")
+	shell.get_node("%WorldTab").preselect_religion("western_christianity")
+	var before := _map.religion_outline.duplicate()
+	shell.refresh()
+	assert_eq(_map.religion_outline, before)
+	_tab.state.province_graph.get_province("rzym").owner = "islam"
+	shell.refresh()
+	assert_ne(_map.religion_outline, before)
+	for province: Province in _tab.state.province_graph.provinces_with_owner("western_christianity"):
+		province.owner = "islam"
+	shell.refresh()
+	assert_true(_map.religion_outline.is_empty(), "religia bez ziem")
+
+func test_the_map_moves_only_to_lands_out_of_sight() -> void:
+	var shell := await _shell(Vector2i(1280, 720), "western_christianity")
+	var world: WorldTab = shell.get_node("%WorldTab")
+	_map.zoom_at(_map.size * 0.5, 2.0)
+	shell.set_current_tab("world")
+	await _settle()
+	for id: String in ["islam", "slavic_paganism", "coptic_christianity"]:
+		world.get_node("%RelationList")._items[id].pressed.emit()
+		var towns: Array = _map.province_ids().filter(func(p: String) -> bool: return _map.owner_of(p) == id)
+		assert_true(towns.any(func(p: String) -> bool: return _map.free_room().has_point(_town(p) - _map.global_position)), id)
+	var seen := _map._offset
+	world.get_node("%RelationList")._items["coptic_christianity"].pressed.emit()
+	assert_eq(_map._offset, seen)
+
+func test_going_to_diplomacy_keeps_the_province_in_sight() -> void:
+	var shell := await _shell(Vector2i(1280, 720))
+	shell.get_node("%WorldTab").preselect_religion("islam")
+	_map.zoom_at(_map.size * 0.5, 2.0)
+	_tab.open_province("tracja")
+	await _settle()
+	_map.reveal("tracja")
+	_tab.emit_signal("navigate_to_diplomacy", "eastern_christianity")
+	await _settle()
+	assert_eq(_map.shown_religion, "eastern_christianity")
+	assert_true(_map.free_room().has_point(_town("tracja") - _map.global_position), "mapa nie idzie najpierw do islamu")
````

- [ ] **Step 2: Uruchom zmienione testy i zobacz, że padają.** `test_map_layout.gd` się nie parsuje, bo nie ma `religion_outline` ani `shown_religion`; GUT pomija cały plik.

- [ ] **Step 3: Kod.** Nałóż blok, potem uruchom `godot --headless --path . --import`:

````diff
diff --git a/scripts/ui/MainShell.gd b/scripts/ui/MainShell.gd
index 2139c62..ba7f309 100644
--- a/scripts/ui/MainShell.gd
+++ b/scripts/ui/MainShell.gd
@@ -22,7 +22,7 @@ const ALERT_MARGIN: float = 12.0
 @onready var _window_close: Button = %WindowCloseButton
 @onready var _map_tab: MapTab = %MapTab
 @onready var _faith_tab: FaithTab = %FaithTab
-@onready var _world_tab: Control = %WorldTab
+@onready var _world_tab: WorldTab = %WorldTab
 @onready var _factions_tab: FactionsTab = %FactionsTab
 
 var state: Node = null
@@ -49,6 +49,8 @@ func _ready() -> void:
 		_go_to(_map_tab.open_province.bind(id), _alert_bar.get_node("%ThreatAlert")))
 	_map_tab.province_opened.connect(func() -> void: set_current_tab(UITabBar.MAP))
 	_map_tab.province_closed.connect(_place_alerts)
+	_map_tab.religion_picked.connect(func(id: String) -> void: _world_tab.preselect_religion(id))
+	_world_tab.religion_shown.connect(_on_religion_shown)
 	_top_bar.resized.connect(_place)
 	resized.connect(_place)
 	_place()
@@ -309,9 +311,17 @@ func _on_tab_changed(tab_id: String) -> void:
 	_window.visible = opened
 	_window_title.text = WINDOW_TITLES.get(tab_id, "")
 	_wire_keyboard()
+	_map_tab.show_religion(_world_tab.shown_religion() if _world_tab.visible else "")
 	if opened and _map_tab.has_open_province():
 		_map_tab.close_panel()
 	_cover_map()
+	if _world_tab.visible:
+		_map_tab.reveal_religion(_world_tab.shown_religion())
+
+func _on_religion_shown(religion_id: String) -> void:
+	if _world_tab.visible:
+		_map_tab.show_religion(religion_id)
+		_map_tab.reveal_religion(religion_id)
 
 # Wołane po każdej zmianie okna i stanu „Zakończ turę”.
 func _wire_keyboard() -> void:
@@ -368,8 +378,8 @@ func _on_world_state_changed() -> void:
 
 func _on_navigate_to_diplomacy(religion_id: String) -> void:
 	_go_to(func() -> void:
-		_tab_bar.set_current_tab("world")
-		_world_tab.preselect_religion(religion_id), _window_close)
+		_world_tab.preselect_religion(religion_id)	# przed otwarciem, bo ono przesuwa mapę na wybraną religię
+		_tab_bar.set_current_tab("world"), _window_close)
 
 # Nowa treść ląduje pod kursorem, więc drugi klik dwukliku nie może w nią trafić (akcje kosztują prestiż).
 func _go_to(open: Callable, focus: Control) -> void:
diff --git a/scripts/ui/map/MapCanvas.gd b/scripts/ui/map/MapCanvas.gd
index c848779..fe0d720 100644
--- a/scripts/ui/map/MapCanvas.gd
+++ b/scripts/ui/map/MapCanvas.gd
@@ -26,6 +26,7 @@ const ALERT_CLEARANCE := 20.0	# miasto wystaje 16 px nad swój punkt
 var state: Node = null
 var selected_id: String = ""
 var hovered_id: String = ""
+var religion_outline: Array[PackedVector2Array] = []	# obrys wyróżnionych ziem, rysowany jak wybrany obszar
 var zoom: float = 1.0
 var covered_right: float = 0.0:	# szerokość okna, które zasłania prawy brzeg
 	set(value):
diff --git a/scripts/ui/map/MapProvinceLayer.gd b/scripts/ui/map/MapProvinceLayer.gd
index 87adbc7..b8356db 100644
--- a/scripts/ui/map/MapProvinceLayer.gd
+++ b/scripts/ui/map/MapProvinceLayer.gd
@@ -36,6 +36,9 @@ func _draw() -> void:
 			for id: String in ids:
 				if map.threat_level(id) == "subtle":
 					_draw_threat(id, 0.7)
+			for polygon in map.religion_outline:
+				MapTerrainLayer.outline(self, polygon, MapSymbols.INK, SELECTED_WIDTH * line_scale)
+				MapTerrainLayer.outline(self, polygon, HIGHLIGHT, 3.2 * line_scale)
 			if map.selected_id in ids:
 				for polygon in map.polygons(map.selected_id):
 					MapTerrainLayer.outline(self, polygon, MapSymbols.INK, SELECTED_WIDTH * line_scale)
diff --git a/scripts/ui/map/MapTab.gd b/scripts/ui/map/MapTab.gd
index a4e4d30..4331827 100644
--- a/scripts/ui/map/MapTab.gd
+++ b/scripts/ui/map/MapTab.gd
@@ -6,6 +6,7 @@ signal state_changed
 signal province_defended
 signal province_opened
 signal province_closed
+signal religion_picked(religion_id: String)
 
 var state: Node = null
 
@@ -16,6 +17,7 @@ var state: Node = null
 func _ready() -> void:
 	_map_view.province_selected.connect(_on_province_selected)
 	_map_view.selection_cleared.connect(close_panel)
+	_map_view.religion_picked.connect(func(id: String) -> void: emit_signal("religion_picked", id))
 	_close_button.pressed.connect(close_panel)
 	_detail_panel.navigate_to_diplomacy.connect(_on_navigate)
 	_detail_panel.war_declared.connect(func(_defender_id: String, _cb: String): emit_signal("state_changed"))
@@ -46,6 +48,13 @@ func set_covered_top(height: float) -> void:
 func set_covered_right(width: float) -> void:
 	_map_view.covered_right = width
 
+# Religia wybrana w oknie Świat; "" = okno zamknięte.
+func show_religion(religion_id: String) -> void:
+	_map_view.show_religion(religion_id)
+
+func reveal_religion(religion_id: String) -> void:
+	_map_view.reveal_religion(religion_id)
+
 func set_alerts_height(height: float) -> void:
 	_map_view.alerts_height = height
 
diff --git a/scripts/ui/map/MapView.gd b/scripts/ui/map/MapView.gd
index faf82c3..e31fe98 100644
--- a/scripts/ui/map/MapView.gd
+++ b/scripts/ui/map/MapView.gd
@@ -4,6 +4,7 @@ extends MapCanvas
 # Mapa świata w grze: prowincje, miasta i ich oznaczenia (spec 24a).
 # Tylko odczytuje stan gry. Odświeżenie zmienia kolory i oznaczenia, nigdy widoku.
 
+signal religion_picked(religion_id: String)
 signal province_selected(province_id: String)
 
 const ProvinceNodeScene := preload("res://scenes/ui/map/ProvinceNode.tscn")
@@ -14,6 +15,8 @@ var _nodes: Dictionary = {}		# id → ProvinceNode
 var _occupiers: Dictionary = {}	# prowincja → okupant
 var _view_owner: String = ""	# religia, dla której ustawiono widok startowy
 var _pulse: Tween = null
+var shown_religion: String = ""	# wybrana w oknie Świat; "" = okno zamknięte
+var _outlined: Array = []	# prowincje, z których powstał jej obrys
 
 func _ready() -> void:
 	super()
@@ -33,6 +36,7 @@ func refresh() -> void:
 	for layer: MapProvinceLayer in [_fill, _hover, _marks, _alert]:
 		layer.queue_redraw()
 	_people.set_scenes(MapScenes.build(state))
+	_refresh_outline()
 	_update_pulse()
 	_ensure_home_view()
 	_update_names()
@@ -80,6 +84,42 @@ func _find_occupiers() -> Dictionary:
 				out[id] = side
 	return out
 
+# ---------- religia wybrana w oknie Świat ----------
+
+# Obrys obejmuje całe ziemie religii, bez granic między jej prowincjami.
+func show_religion(religion_id: String) -> void:
+	shown_religion = religion_id
+	_refresh_outline()
+
+func _refresh_outline() -> void:
+	var ids: Array = [] if shown_religion == "" else _nodes.keys().filter(
+		func(id: String) -> bool: return owner_of(id) == shown_religion)
+	if ids == _outlined:
+		return
+	_outlined = ids
+	var pieces: Array[PackedVector2Array] = []
+	for id: String in ids:
+		pieces.append_array(polygons(id))
+	religion_outline = MapGeometry.join(pieces) if not pieces.is_empty() else pieces
+	_marks.queue_redraw()
+
+# Przesuwa mapę tylko wtedy, gdy nie widać żadnego miasta tej religii.
+func reveal_religion(religion_id: String) -> void:
+	var room := free_room()
+	var nearest := ""
+	var best := INF
+	for id: String in _nodes:
+		if owner_of(id) != religion_id:
+			continue
+		var at := to_view(MapGeometry.shared().town(id))
+		if room.has_point(at):
+			return
+		var distance := at.distance_to(room.get_center())
+		if distance < best:
+			best = distance
+			nearest = id
+	reveal(nearest)
+
 # ---------- wybór ----------
 
 func set_selected_id(id: String) -> void:
@@ -90,6 +130,10 @@ func set_selected_id(id: String) -> void:
 	_update_names()
 
 func _select(province_id: String) -> void:
+	# Przy otwartym oknie Świat obca ziemia wskazuje swoją religię, a własna otwiera się jak zwykle.
+	if shown_religion != "" and owner_of(province_id) != state.player_religion_id:
+		emit_signal("religion_picked", owner_of(province_id))
+		return
 	set_selected_id(province_id)
 	emit_signal("province_selected", province_id)
 
diff --git a/scripts/ui/world/WorldTab.gd b/scripts/ui/world/WorldTab.gd
index ddcd29e..c346554 100644
--- a/scripts/ui/world/WorldTab.gd
+++ b/scripts/ui/world/WorldTab.gd
@@ -2,6 +2,7 @@ class_name WorldTab
 extends Control
 
 signal state_changed
+signal religion_shown(religion_id: String)
 
 var state: Node = null
 
@@ -42,6 +43,10 @@ func _auto_select_first() -> void:
 func _on_religion_selected(id: String) -> void:
 	_list.set_selected(id)
 	_action_panel.set_target(id)
+	emit_signal("religion_shown", id)
+
+func shown_religion() -> String:
+	return _action_panel.target_id
 
 func preselect_religion(religion_id: String) -> void:
 	if state == null:
````

- [ ] **Step 4: TEST.** Oczekiwane: 106 skryptów, 1694 testów, wszystkie przechodzą, brak `SCRIPT ERROR`.

- [ ] **Step 5: Commit** (tylko pliki z listy razem z ich `.uid`): `feat(ui): ziemie wybranej religii na mapie (etap 25b)`

## Chunk 2: Wiara i Frakcje

### Task 3: Suwaki osi i dwie strony okna Wiara

Cztery `AxisSlider` zastępują wykres i osiem przycisków wyboru. Prognoza jest tabelą `%Forecast`, a `%PreviewLabel` niesie tylko powody i podpowiedzi. Uczeni i idee mają osobną stronę. `AxisRadar` i jego testy znikają.

**Files:**
- `scenes/ui/faith/AxisRadar.tscn`
- `scenes/ui/faith/AxisSlider.tscn`
- `scenes/ui/faith/DoctrineActions.tscn`
- `scenes/ui/faith/FaithTab.tscn`
- `scenes/ui/faith/OwnActionCard.tscn`
- `scenes/ui/faith/TraitCard.tscn`
- `scenes/ui/world/WorldTab.tscn`
- `scripts/ui/OwnActionTexts.gd`
- `scripts/ui/UIConstants.gd`
- `scripts/ui/faith/AxisRadar.gd`
- `scripts/ui/faith/AxisSlider.gd`
- `scripts/ui/faith/DoctrineActions.gd`
- `scripts/ui/faith/FaithTab.gd`
- `scripts/ui/faith/IdeaCard.gd`
- `scripts/ui/faith/OwnActionCard.gd`
- `tests/ui/test_axis_radar.gd`
- `tests/ui/test_doctrine_actions.gd`
- `tests/ui/test_faith_tab.gd`
- `tests/ui/test_idea_inbox.gd`
- `tests/ui/test_main_shell.gd`
- `tests/ui/test_own_action_card.gd`
- `tests/ui/test_scholar_panel.gd`
- `tests/ui/test_theme_contrast.gd`
- `tests/ui/test_trait_card.gd`

- [ ] **Step 1: Testy.** Nałóż blok:

````diff
diff --git a/tests/ui/test_axis_radar.gd b/tests/ui/test_axis_radar.gd
deleted file mode 100644
index bf308d8..0000000
--- a/tests/ui/test_axis_radar.gd
+++ /dev/null
@@ -1,79 +0,0 @@
-extends GutTest
-
-const AxisRadarScene := preload("res://scenes/ui/faith/AxisRadar.tscn")
-const GameStateScript := preload("res://scripts/engine/GameState.gd")
-
-func _make_state() -> Node:
-	var gs: Node = GameStateScript.new()
-	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
-	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
-	gs.initialize("islam", religions, graph)
-	return gs
-
-func _instance_radar(state: Node) -> AxisRadar:
-	var r: AxisRadar = AxisRadarScene.instantiate()
-	add_child_autofree(r)
-	await get_tree().process_frame
-	r.bind_state(state)
-	return r
-
-func test_radar_renders_without_state():
-	var r: AxisRadar = AxisRadarScene.instantiate()
-	add_child_autofree(r)
-	await get_tree().process_frame
-	# Brak crasha gdy state == null
-	assert_not_null(r)
-
-func test_radar_value_polygon_has_4_vertices_at_axis_radii():
-	var state := _make_state()
-	add_child_autofree(state)
-	var r := await _instance_radar(state)
-	var poly: Polygon2D = r.get_node("%ValuePolygon")
-	assert_eq(poly.polygon.size(), 4)
-	# Islam: A=70, B=65, C=30, D=75 (z religions_historical.json)
-	# A (góra)  → (200, 200 - 70/100*160) = (200, 88)
-	# B (prawo) → (200 + 65/100*160, 200) = (304, 200)
-	# C (dół)   → (200, 200 + 30/100*160) = (200, 248)
-	# D (lewo)  → (200 - 75/100*160, 200) = (80, 200)
-	assert_almost_eq(poly.polygon[0].x, 200.0, 0.5)
-	assert_almost_eq(poly.polygon[0].y, 88.0, 0.5)
-	assert_almost_eq(poly.polygon[1].x, 304.0, 0.5)
-	assert_almost_eq(poly.polygon[2].y, 248.0, 0.5)
-	assert_almost_eq(poly.polygon[3].x, 80.0, 0.5)
-
-func test_radar_outline_has_the_color_of_the_lands():
-	var state := _make_state()
-	add_child_autofree(state)
-	var r := await _instance_radar(state)
-	var outline: Line2D = r.get_node("%ValueOutline")
-	assert_eq(outline.default_color, UIConstants.map_color("islam"))
-
-func test_radar_value_labels_show_axis_values():
-	var state := _make_state()
-	add_child_autofree(state)
-	var r := await _instance_radar(state)
-	assert_eq(r.get_node("%ValueLabelA").text, "A: 70")
-	assert_eq(r.get_node("%ValueLabelB").text, "B: 65")
-	assert_eq(r.get_node("%ValueLabelC").text, "C: 30")
-	assert_eq(r.get_node("%ValueLabelD").text, "D: 75")
-
-func test_radar_refresh_updates_polygon_on_axis_change():
-	var state := _make_state()
-	add_child_autofree(state)
-	var r := await _instance_radar(state)
-	state.get_player_religion().axes["A"] = 100.0
-	r.refresh()
-	var poly: Polygon2D = r.get_node("%ValuePolygon")
-	# A=100 → (200, 200 - 160) = (200, 40)
-	assert_almost_eq(poly.polygon[0].y, 40.0, 0.5)
-	assert_eq(r.get_node("%ValueLabelA").text, "A: 100")
-
-func test_radar_handles_zero_axis_value():
-	var state := _make_state()
-	add_child_autofree(state)
-	state.get_player_religion().axes["A"] = 0.0
-	var r := await _instance_radar(state)
-	var poly: Polygon2D = r.get_node("%ValuePolygon")
-	# A=0 → (200, 200) (centrum)
-	assert_almost_eq(poly.polygon[0].x, 200.0, 0.5)
-	assert_almost_eq(poly.polygon[0].y, 200.0, 0.5)
diff --git a/tests/ui/test_axis_radar.gd.uid b/tests/ui/test_axis_radar.gd.uid
deleted file mode 100644
index 822e27b..0000000
--- a/tests/ui/test_axis_radar.gd.uid
+++ /dev/null
@@ -1 +0,0 @@
-uid://tnaciuelrmf5
diff --git a/tests/ui/test_doctrine_actions.gd b/tests/ui/test_doctrine_actions.gd
index e4c9fa6..1233f15 100644
--- a/tests/ui/test_doctrine_actions.gd
+++ b/tests/ui/test_doctrine_actions.gd
@@ -27,6 +27,12 @@ func _tab(state: Node) -> FaithTab:
 func _pick(actions: DoctrineActions, button: String) -> void:
 	(actions.get_node("%" + button) as Button).pressed.emit()
 
+func _slider(actions: DoctrineActions, axis: String) -> AxisSlider:
+	return actions.get_node("%%%sSlider" % axis)
+
+func _choose(actions: DoctrineActions, axis: String, direction: int) -> void:
+	(_slider(actions, axis).get_node("%RightButton" if direction == 1 else "%LeftButton") as Button).pressed.emit()
+
 func test_nothing_selected_disables_actions() -> void:
 	var t := await _tab(_state())
 	var actions: DoctrineActions = t.get_node("%DoctrineActions")
@@ -36,13 +42,17 @@ func test_nothing_selected_disables_actions() -> void:
 func test_selection_shows_direction_names_and_preview() -> void:
 	var t := await _tab(_state())
 	var actions: DoctrineActions = t.get_node("%DoctrineActions")
-	_pick(actions, "BButton")
-	_pick(actions, "DownButton")
-	assert_eq(actions.get_node("%DownButton").text, "Równouprawnienie")
-	var preview: String = actions.get_node("%PreviewLabel").text
+	_choose(actions, "B", -1)
+	assert_eq(_slider(actions, "B").get_node("%LowLabel").text, "Równouprawnienie")
+	assert_eq(_slider(actions, "B").get_node("%HighLabel").text, "Hierarchia")
+	assert_true(_slider(actions, "B").get_node("%LeftButton").button_pressed)
+	var preview := _forecast(actions)
 	assert_string_contains(preview, "Papiestwo")
 	assert_string_contains(preview, "20→28")
 	assert_false(actions.get_node("%CouncilButton").disabled)
+	var value := roundi(t.state.get_player_religion().get_axis("B"))
+	assert_eq(actions.get_node("%EdictButton").text, "Edykt %d→%d (15⚑)" % [value, value - 5])
+	assert_eq(actions.get_node("%CouncilButton").text, "Sobór %d→%d (30⚑)" % [value, value - 10])
 
 func test_council_button_changes_axis_and_blocks_the_turn() -> void:
 	var state := _state()
@@ -50,14 +60,13 @@ func test_council_button_changes_axis_and_blocks_the_turn() -> void:
 	var actions: DoctrineActions = t.get_node("%DoctrineActions")
 	watch_signals(t)
 	var before: float = state.get_player_religion().get_axis("B")
-	_pick(actions, "BButton")
-	_pick(actions, "DownButton")
+	_choose(actions, "B", -1)
 	_pick(actions, "CouncilButton")
 	assert_eq(state.get_player_religion().get_axis("B"), before - 10.0)
 	assert_signal_emitted(t, "state_changed")
 	assert_true(actions.get_node("%EdictButton").disabled)
 	assert_eq(actions.get_node("%EdictButton").tooltip_text, "W tej turze doktryna była już zmieniana.")
-	assert_eq(t.get_node("%AxisRadar").get_node("%ValueLabelB").text, "B: %d" % int(before - 10.0))
+	assert_eq(_slider(actions, "B").get_node("%ValueLabel").text, str(roundi(before - 10.0)))
 
 func test_shell_refreshes_header_after_action() -> void:
 	var state := _state()
@@ -69,14 +78,12 @@ func test_shell_refreshes_header_after_action() -> void:
 	var header: Header = shell.get_node("%Header")
 	var before: String = header.get_node("%PrestigeLabel").text
 	var actions: DoctrineActions = shell.get_node("%FaithTab").get_node("%DoctrineActions")
-	_pick(actions, "BButton")
-	_pick(actions, "DownButton")
+	_choose(actions, "B", -1)
 	_pick(actions, "EdictButton")
 	assert_ne(header.get_node("%PrestigeLabel").text, before)
 
 func test_content_clears_the_scrollbar() -> void:
 	var t := await _tab(_state())
-	t.get_node("%AxisRadar").visible = false	# jego 480 px wysokości rozpycha rząd
 	(t.get_parent() as Control).size = Vector2(1240, 200)
 	await get_tree().process_frame
 	await get_tree().process_frame
@@ -85,6 +92,9 @@ func test_content_clears_the_scrollbar() -> void:
 	var card: Control = t.get_node("%TraitCard")
 	assert_lt(card.get_global_rect().end.x, bar.get_global_rect().position.x - 8.0)
 
+func _forecast(actions: Node) -> String:
+	return "|".join(actions.get_node("%Forecast").get_children().map(func(cell: Label) -> String: return cell.text))
+
 func _preview(actions: DoctrineActions) -> String:
 	return (actions.get_node("%PreviewLabel") as Label).text
 
@@ -92,25 +102,27 @@ func test_used_turn_shows_reason_instead_of_forecast() -> void:
 	var state := _state()
 	var t := await _tab(state)
 	var actions: DoctrineActions = t.get_node("%DoctrineActions")
-	_pick(actions, "BButton")
-	_pick(actions, "DownButton")
-	assert_string_starts_with(_preview(actions), "Napięcie frakcji:\n")
+	_choose(actions, "B", -1)
+	assert_string_starts_with(_forecast(actions), "Napięcie frakcji|Edykt|Sobór|")
 	_pick(actions, "CouncilButton")
 	assert_eq(_preview(actions), "W tej turze doktryna była już zmieniana.")
+	assert_eq(_forecast(actions), "")
+	assert_false(_slider(actions, "B").get_node("%Track").tooltip_text.contains("Po edykcie"), "suwak niczego już nie zapowiada")
+	assert_eq(actions.get_node("%EdictButton").text, "Edykt ±5 (15⚑)")
+	assert_true(_slider(actions, "B").get_node("%LeftButton").disabled)
 	state.advance_turn()
 	t.refresh()
 	assert_false(actions.get_node("%EdictButton").disabled)
 	assert_false(actions.get_node("%CouncilButton").disabled)
-	assert_string_starts_with(_preview(actions), "Napięcie frakcji:\n")
+	assert_string_starts_with(_forecast(actions), "Napięcie frakcji|Edykt|Sobór|")
 
 func test_unaffordable_council_is_named_next_to_the_forecast() -> void:
 	var state := _state()
 	state.get_player_religion().prestige = DoctrineManager.SOBOR_PRESTIGE_COST - 1
 	var t := await _tab(state)
 	var actions: DoctrineActions = t.get_node("%DoctrineActions")
-	_pick(actions, "BButton")
-	_pick(actions, "DownButton")
-	assert_string_starts_with(_preview(actions), "Sobór: Za mało prestiżu.\nNapięcie frakcji:\n")
+	_choose(actions, "B", -1)
+	assert_eq(_preview(actions), "Sobór: Za mało prestiżu.")
 	assert_false(_preview(actions).contains("Edykt:"))
 
 func test_axis_limit_shows_reason_without_forecast() -> void:
@@ -118,9 +130,10 @@ func test_axis_limit_shows_reason_without_forecast() -> void:
 	state.get_player_religion().axes["B"] = 0.0
 	var t := await _tab(state)
 	var actions: DoctrineActions = t.get_node("%DoctrineActions")
-	_pick(actions, "BButton")
-	_pick(actions, "DownButton")
+	_choose(actions, "B", -1)
 	assert_eq(_preview(actions), "Oś jest już na skraju.")
+	assert_eq(actions.get_node("%EdictButton").text, "Edykt ±5 (15⚑)")
+	assert_eq(_forecast(actions), "")
 
 func test_defeated_player_sees_game_over_without_selection() -> void:
 	var state := _state()
@@ -129,3 +142,34 @@ func test_defeated_player_sees_game_over_without_selection() -> void:
 	state.get_player_religion().defeated_at_turn = 1
 	t.refresh()
 	assert_eq(_preview(actions), "Twoja rozgrywka jest już zakończona.")
+
+func test_slider_shows_now_the_start_and_both_changes() -> void:
+	var state := _state()
+	var west: Religion = state.get_player_religion()
+	west.axes["B"] = 97.0
+	west.baseline_axes["B"] = 80.0
+	var t := await _tab(state)
+	var actions: DoctrineActions = t.get_node("%DoctrineActions")
+	var track: Control = _slider(actions, "B").get_node("%Track")
+	assert_eq(track.tooltip_text, "Teraz 97, na początku 80.")
+	_choose(actions, "B", 1)
+	assert_eq(track.tooltip_text, "Teraz 97, na początku 80. Po edykcie 100, po soborze 100.", "oś kończy się na 100")
+	_choose(actions, "B", -1)
+	assert_eq(track.tooltip_text, "Teraz 97, na początku 80. Po edykcie 92, po soborze 87.")
+
+func test_only_one_direction_is_chosen_and_a_second_press_takes_it_back() -> void:
+	var t := await _tab(_state())
+	var actions: DoctrineActions = t.get_node("%DoctrineActions")
+	_choose(actions, "B", -1)
+	_choose(actions, "D", 1)
+	var pressed: Array = []
+	for axis: String in DoctrineActions.AXES:
+		for button: String in ["%LeftButton", "%RightButton"]:
+			if (_slider(actions, axis).get_node(button) as Button).button_pressed:
+				pressed.append(axis + button)
+	assert_eq(pressed, ["D%RightButton"])
+	assert_false(_slider(actions, "B").get_node("%Track").tooltip_text.contains("Po edykcie"))
+	_choose(actions, "D", 1)
+	assert_false(_slider(actions, "D").get_node("%RightButton").button_pressed)
+	assert_true(actions.get_node("%EdictButton").disabled)
+	assert_string_starts_with(_preview(actions), "Strzałką przy osi wybierz kierunek")
diff --git a/tests/ui/test_faith_tab.gd b/tests/ui/test_faith_tab.gd
index 58b00bf..f0fa6f9 100644
--- a/tests/ui/test_faith_tab.gd
+++ b/tests/ui/test_faith_tab.gd
@@ -27,7 +27,7 @@ func test_tab_renders_child_components_without_doctrine_actions_list():
 	var state := _make_state()
 	add_child_autofree(state)
 	var t := await _instance_tab(state)
-	assert_not_null(t.get_node("%AxisRadar"))
+	assert_not_null(t.get_node("%DoctrineActions"))
 	assert_not_null(t.get_node("%TraitCard"))
 	assert_eq(t.find_children("DoctrineList", "", true, false).size(), 0)
 
@@ -35,7 +35,7 @@ func test_tab_propagates_state_to_children():
 	var state := _make_state()
 	add_child_autofree(state)
 	var t := await _instance_tab(state)
-	assert_eq(t.get_node("%AxisRadar").state, state)
+	assert_eq(t.get_node("%DoctrineActions").state, state)
 	assert_eq(t.get_node("%TraitCard").state, state)
 
 func test_tab_refresh_propagates_to_children():
@@ -45,8 +45,7 @@ func test_tab_refresh_propagates_to_children():
 	# Mutuj os i sprawdz, ze refresh dociera
 	state.get_player_religion().axes["A"] = 100.0
 	t.refresh()
-	var radar: AxisRadar = t.get_node("%AxisRadar")
-	assert_eq(radar.get_node("%ValueLabelA").text, "A: 100")
+	assert_eq(t.get_node("%DoctrineActions").get_node("%ASlider").get_node("%ValueLabel").text, "100")
 
 func test_tab_refresh_no_op_when_state_null():
 	var t: FaithTab = FaithTabScene.instantiate()
@@ -54,3 +53,37 @@ func test_tab_refresh_no_op_when_state_null():
 	await get_tree().process_frame
 	t.refresh()  # Bez crasha
 	assert_null(t.state)
+
+func test_two_pages_and_one_visible_at_a_time() -> void:
+	var state := _make_state()
+	add_child_autofree(state)
+	var t := await _instance_tab(state)
+	for row: Array in [["%DoctrineButton", true], ["%ScholarsButton", false], ["%ScholarsButton", false], ["%DoctrineButton", true]]:
+		(t.get_node(row[0]) as Button).pressed.emit()
+		assert_eq(t.get_node("%DoctrinePage").visible, row[1])
+		assert_eq(t.get_node("%ScholarsPage").visible, not row[1])
+		assert_eq(t.get_node("%DoctrineButton").button_pressed, row[1])
+		assert_eq(t.get_node("%ScholarsButton").button_pressed, not row[1])
+
+# Spec 25: przy 1280x720 strona „Doktryna” mieści się bez przewijania, także z prognozą.
+func test_doctrine_page_fits_the_smallest_window_for_every_religion() -> void:
+	var state := _make_state()
+	add_child_autofree(state)
+	var ids: Array = state.all_religions().map(func(r: Religion) -> String: return r.id).filter(
+		func(id: String) -> bool: return not state.province_graph.provinces_with_owner(id).is_empty())
+	assert_eq(ids.size(), 7)
+	for id: String in ids:
+		state.player_religion_id = id
+		var shell: MainShell = preload("res://scenes/ui/MainShell.tscn").instantiate()
+		add_child(shell)
+		shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
+		shell.size = Vector2(1280, 720)
+		shell.bind_state(state)
+		shell.set_current_tab("faith")
+		var t: FaithTab = shell.get_node("%FaithTab")
+		t.get_node("%DoctrineActions").get_node("%BSlider").choose(-1)
+		for i in 4:
+			await get_tree().process_frame
+		var bar: VScrollBar = t.get_node("%Scroll").get_v_scroll_bar()
+		assert_lte(bar.max_value, bar.page, id)
+		shell.free()
diff --git a/tests/ui/test_idea_inbox.gd b/tests/ui/test_idea_inbox.gd
index 20f358a..f8dd51d 100644
--- a/tests/ui/test_idea_inbox.gd
+++ b/tests/ui/test_idea_inbox.gd
@@ -32,10 +32,9 @@ func _tab(state: Node) -> FaithTab:
 	await get_tree().process_frame
 	return t
 
-# Niskie okno, żeby zawartość dała się przewinąć; radar rozpychałby rząd do 480 px.
+# Niskie okno, żeby zawartość dała się przewinąć.
 func _short_tab(state: Node) -> FaithTab:
 	var t := await _tab(state)
-	t.get_node("%AxisRadar").visible = false
 	(t.get_parent() as Control).size = Vector2(1240, 200)
 	await get_tree().process_frame
 	await get_tree().process_frame
@@ -71,7 +70,7 @@ func test_card_describes_the_idea_in_polish() -> void:
 	var card: IdeaCard = _cards(tab)[0]
 	assert_eq(card.get_node("%TitleLabel").text, "Źródło idei: Islam")
 	var body: String = card.get_node("%BodyLabel").text
-	assert_string_contains(body, "Zmiana: Transcendencja o 6.0 (oś D: 55 → 61).")
+	assert_string_contains(body, "Zmiana: Transcendencja o 6.0 (55 → 61).")
 	# D +6 drażni tylko Reformatorów (Doczesność): 6 × 0,2 = 1,2 na turę.
 	assert_string_contains(body, "Zdenerwuje: Reformatorzy (napięcie +1.2/turę).")
 	assert_string_contains(body, "Przepadnie za 5 tur.")
@@ -94,7 +93,7 @@ func test_accepting_moves_the_axis_and_keeps_the_doctrine_action() -> void:
 	watch_signals(tab)
 	_press(_cards(tab)[0], "%AcceptButton")
 	assert_almost_eq(state.get_player_religion().get_axis("D"), 61.0, 0.001)
-	assert_eq(tab.get_node("%AxisRadar").get_node("%ValueLabelD").text, "D: 61")
+	assert_eq(tab.get_node("%DoctrineActions").get_node("%DSlider").get_node("%ValueLabel").text, "61")
 	assert_signal_emitted(tab, "state_changed")
 	assert_false(tab.get_node("%IdeaInbox").visible)
 	assert_eq(DoctrineManager.new().block_reason(
@@ -131,17 +130,24 @@ func test_fruitless_return_is_explained_until_dismissed() -> void:
 	assert_eq(state.fruitless_returns.size(), 0)
 	assert_false(tab.get_node("%IdeaInbox").visible)
 
-func test_new_idea_scrolls_the_tab_to_the_top() -> void:
+func test_new_idea_opens_its_page_from_the_top() -> void:
 	var state := _state()
 	var tab := await _short_tab(state)
-	var scroll: ScrollContainer = tab.get_node("%Scroll")
-	scroll.scroll_vertical = 200
-	assert_eq(scroll.scroll_vertical, 200, "test wymaga przewinięcia")
+	var button: Button = tab.get_node("%ScholarsButton")
+	assert_eq(button.text, "Uczeni i idee")
+	tab.get_node("%Scroll").scroll_vertical = 100
+	assert_eq(tab.get_node("%Scroll").scroll_vertical, 100, "test wymaga przewinięcia")
 	tab.refresh()
-	assert_eq(scroll.scroll_vertical, 200, "samo odświeżenie nie przewija")
-	_add_ideas(state)
+	assert_eq(tab.page, FaithTab.Page.DOCTRINE, "samo odświeżenie nie zmienia strony")
+	assert_eq(tab.get_node("%Scroll").scroll_vertical, 100)
+	_add_ideas(state, 2)
+	tab.refresh()
+	assert_eq(tab.page, FaithTab.Page.SCHOLARS)
+	assert_eq(tab.get_node("%Scroll").scroll_vertical, 0)
+	assert_eq(button.text, "Uczeni i idee (2)")
+	tab.show_page(FaithTab.Page.DOCTRINE)
 	tab.refresh()
-	assert_eq(scroll.scroll_vertical, 0)
+	assert_eq(tab.page, FaithTab.Page.DOCTRINE, "ta sama idea nie wraca na wierzch")
 
 class QuietAI extends AIManager:
 	func should_dispatch_scholar(_religion: Religion) -> bool:
@@ -155,14 +161,8 @@ func _turns(state: Node, count: int) -> void:
 	for i in count:
 		tm.process_turn(state)
 
-func _scroll_down(tab: FaithTab) -> void:
-	await get_tree().process_frame
-	await get_tree().process_frame
-	tab.get_node("%Scroll").scroll_vertical = 200
-	assert_eq(tab.get_node("%Scroll").scroll_vertical, 200, "test wymaga przewinięcia")
-
 # Wyprawy z tur 1 i 6: na koniec tury 8 pierwsza idea przepada, a druga przychodzi.
-func test_replaced_item_scrolls_to_the_top_although_the_count_is_the_same() -> void:
+func test_replaced_item_opens_the_page_although_the_count_is_the_same() -> void:
 	var state := _state()
 	var dm := DoctrineManager.new()
 	var tab := await _short_tab(state)
@@ -174,43 +174,47 @@ func test_replaced_item_scrolls_to_the_top_although_the_count_is_the_same() -> v
 	assert_eq(state.pending_ideas.size(), 1)
 	var first: Idea = state.pending_ideas[0]
 	tab.refresh()
-	await _scroll_down(tab)
+	tab.show_page(FaithTab.Page.DOCTRINE)
 	_turns(state, 1)
 	assert_eq(state.pending_ideas.size(), 1)
 	assert_false(state.pending_ideas.has(first), "to już druga idea")
 	tab.refresh()
-	assert_eq(tab.get_node("%Scroll").scroll_vertical, 0, "idea za ideę")
-	await _scroll_down(tab)
+	assert_eq(tab.page, FaithTab.Page.SCHOLARS, "idea za ideę")
+	tab.show_page(FaithTab.Page.DOCTRINE)
 	state.pending_ideas.clear()
 	state.fruitless_returns.append(ISLAM)
 	tab.refresh()
-	assert_eq(tab.get_node("%Scroll").scroll_vertical, 0, "powrót bez idei za ideę")
+	assert_eq(tab.page, FaithTab.Page.SCHOLARS, "powrót bez idei za ideę")
 
-# Najwyższa kolumna: trzy idee i prognoza edyktu z soborem.
+# Najwyższe strony: trzy idee z wyborem uczonych i prognoza edyktu z soborem.
 func test_full_inbox_with_a_chosen_council_stays_reachable() -> void:
 	var state := _state()
 	_add_ideas(state, 3)
 	var shell := await _shell(state)
 	var tab: FaithTab = shell.get_node("%FaithTab")
 	var actions: Node = tab.get_node("%DoctrineActions")
-	_press(actions, "%DButton")
-	_press(actions, "%UpButton")
+	actions.get_node("%DSlider").choose(1)
 	assert_false(actions.get_node("%CouncilButton").disabled)
-	assert_string_contains(actions.get_node("%PreviewLabel").text, "sobór")
+	assert_true(actions.get_node("%Forecast").get_child_count() > 0)
 	await get_tree().process_frame
 	await get_tree().process_frame
 	var scroll: ScrollContainer = tab.get_node("%Scroll")
 	var window := Rect2(shell.global_position, Vector2(1280, 720))
 	assert_true(window.encloses(scroll.get_global_rect()))
 	assert_true(window.encloses(shell.get_node("%Header").get_node("%EndTurnButton").get_global_rect()))
-	var controls: Array = _cards(tab)
-	controls.append_array([actions.get_node("%CouncilButton"), actions.get_node("%PreviewLabel"),
-		tab.get_node("%ScholarPanel").get_node("%SendButton")])
-	for control: Control in controls:
-		scroll.ensure_control_visible(control)
+	var pages := {
+		FaithTab.Page.SCHOLARS: _cards(tab) + [tab.get_node("%ScholarPanel").get_node("%SendButton")],
+		FaithTab.Page.DOCTRINE: [actions.get_node("%CouncilButton"), actions.get_node("%Forecast")],
+	}
+	for page: int in pages:
+		tab.show_page(page)
 		await get_tree().process_frame
 		await get_tree().process_frame
-		assert_true(scroll.get_global_rect().encloses(control.get_global_rect()), String(control.name))
+		for control: Control in pages[page]:
+			scroll.ensure_control_visible(control)
+			await get_tree().process_frame
+			await get_tree().process_frame
+			assert_true(scroll.get_global_rect().encloses(control.get_global_rect()), String(control.name))
 
 func test_shell_blocks_clicks_after_a_decision_and_fits_the_window() -> void:
 	var state := _state()
diff --git a/tests/ui/test_main_shell.gd b/tests/ui/test_main_shell.gd
index 0afd0e8..6f5dedb 100644
--- a/tests/ui/test_main_shell.gd
+++ b/tests/ui/test_main_shell.gd
@@ -140,5 +140,5 @@ func test_shell_auto_binds_to_initialized_gamestate_autoload():
 	assert_eq(s.state, GameState)
 	var wiara: FaithTab = s.get_node("%FaithTab")
 	assert_eq(wiara.state, GameState)
-	# Etykiety osi pokazują wartości Islamu (A=70), nie zera.
-	assert_eq(wiara.get_node("%AxisRadar").get_node("%ValueLabelA").text, "A: 70")
+	# Suwaki osi pokazują wartości Islamu (A=70), nie zera.
+	assert_eq(wiara.get_node("%DoctrineActions").get_node("%ASlider").get_node("%ValueLabel").text, "70")
diff --git a/tests/ui/test_own_action_card.gd b/tests/ui/test_own_action_card.gd
index 11fbd83..a8949b1 100644
--- a/tests/ui/test_own_action_card.gd
+++ b/tests/ui/test_own_action_card.gd
@@ -125,12 +125,12 @@ func test_imperial_council_button_sits_with_the_other_doctrine_actions() -> void
 	var button: Button = doctrine.get_node("%ImperialCouncilButton")
 	assert_true(button.visible)
 	assert_true(button.disabled, "nie wybrano osi")
-	doctrine.get_node("%AButton").pressed.emit()
-	doctrine.get_node("%DownButton").pressed.emit()
+	doctrine.get_node("%ASlider").choose(-1)
 	assert_false(button.disabled)
 	for entry: Dictionary in DoctrineManager.new().preview(gs.get_player_religion(), DoctrineManager.ACTION_IMPERIAL_COUNCIL, "A", -1):
-		assert_string_contains(_text(doctrine, "PreviewLabel"), "cesarski %d→%d" % [
-			roundi(entry["faction"].tension), roundi(entry["tension_after"])])
+		assert_true(doctrine.get_node("%Forecast").get_children().any(func(cell: Label) -> bool:
+			return cell.text.begins_with("%d→%d, potem" % [roundi(entry["faction"].tension), roundi(entry["tension_after"])])))
+	assert_eq(doctrine.get_node("%Forecast").columns, 4, "kolumna Soboru cesarskiego")
 	var before: float = gs.get_player_religion().get_axis("A")
 	button.pressed.emit()
 	assert_eq(gs.get_player_religion().get_axis("A"), before - DoctrineManager.COUNCIL_MAX_DELTA)
diff --git a/tests/ui/test_scholar_panel.gd b/tests/ui/test_scholar_panel.gd
index 2c7ac31..0400d03 100644
--- a/tests/ui/test_scholar_panel.gd
+++ b/tests/ui/test_scholar_panel.gd
@@ -108,6 +108,7 @@ func test_fits_the_window_without_scrolling() -> void:
 	shell.bind_state(state)
 	shell.set_current_tab("faith")
 	var tab: FaithTab = shell.get_node("%FaithTab")
+	tab.show_page(FaithTab.Page.SCHOLARS)
 	var panel: ScholarPanel = tab.get_node("%ScholarPanel")
 	_pick(panel, ISLAM)
 	await get_tree().process_frame
diff --git a/tests/ui/test_theme_contrast.gd b/tests/ui/test_theme_contrast.gd
index a96a0bb..fc4098c 100644
--- a/tests/ui/test_theme_contrast.gd
+++ b/tests/ui/test_theme_contrast.gd
@@ -50,6 +50,11 @@ func test_war_count_is_readable_on_the_top_bar() -> void:
 	for color: Color in [UIConstants.COLOR_WARS_ACTIVE, UIConstants.COLOR_WARS_IDLE]:
 		_check("skóra", "liczba wojen", color, ground, TEXT)
 
+func test_forecast_colors_are_readable_in_the_window() -> void:
+	for color: Color in [UIConstants.COLOR_AXIS_CHANGE, UIConstants.COLOR_CALMER]:
+		_check("pergamin", "prognoza", color, UIConstants.COLOR_WINDOW, TEXT)
+	assert_gte(_ratio(UIConstants.COLOR_AXIS_LINE, UIConstants.COLOR_WINDOW), LARGE, "oś")
+
 func test_tension_bars_stand_out_from_their_track() -> void:
 	var track: Color = THEMES["pergamin"].get_stylebox("background", "ProgressBar").bg_color
 	for phase: int in UIConstants.FACTION_PHASE_COLORS:
diff --git a/tests/ui/test_trait_card.gd b/tests/ui/test_trait_card.gd
index 1c711a5..aca367d 100644
--- a/tests/ui/test_trait_card.gd
+++ b/tests/ui/test_trait_card.gd
@@ -86,9 +86,9 @@ func test_card_without_a_trait():
 	assert_eq(c.get_node("%NameLabel").text, "Cecha: brak")
 	assert_eq(c.get_node("%StatusLabel").text, "")
 
-func test_card_uses_the_plain_panel_of_the_theme():
+# Karta leży wprost na pergaminie okna, bez ramki w ramce.
+func test_card_has_no_frame_of_its_own():
 	var c: TraitCard = TraitCardScene.instantiate()
 	add_child_autofree(c)
 	await get_tree().process_frame
-	var style: StyleBox = c.get_theme_stylebox("panel")
-	assert_eq(style, UIConstants.THEME.get_stylebox("panel", "PanelContainer"))
+	assert_is(c.get_theme_stylebox("panel"), StyleBoxEmpty)
````

- [ ] **Step 2: Uruchom zmienione testy i zobacz, że padają.** Nie parsują się `test_doctrine_actions.gd`, `test_idea_inbox.gd`, `test_scholar_panel.gd` i `test_theme_contrast.gd`, a w pozostałych padają testy okna Wiara.

- [ ] **Step 3: Kod.** Nałóż blok, potem uruchom `godot --headless --path . --import`:

````diff
diff --git a/scenes/ui/faith/AxisRadar.tscn b/scenes/ui/faith/AxisRadar.tscn
deleted file mode 100644
index b8a7b69..0000000
--- a/scenes/ui/faith/AxisRadar.tscn
+++ /dev/null
@@ -1,112 +0,0 @@
-[gd_scene load_steps=2 format=3]
-
-[ext_resource type="Script" path="res://scripts/ui/faith/AxisRadar.gd" id="1"]
-
-[node name="AxisRadar" type="Control"]
-script = ExtResource("1")
-custom_minimum_size = Vector2(460, 480)
-
-[node name="RadarArea" type="Control" parent="."]
-unique_name_in_owner = true
-custom_minimum_size = Vector2(400, 400)
-mouse_filter = 2
-
-[node name="GridPolygon25" type="Line2D" parent="RadarArea"]
-unique_name_in_owner = true
-points = PackedVector2Array(200, 160, 240, 200, 200, 240, 160, 200, 200, 160)
-width = 1.0
-
-[node name="GridPolygon50" type="Line2D" parent="RadarArea"]
-unique_name_in_owner = true
-points = PackedVector2Array(200, 120, 280, 200, 200, 280, 120, 200, 200, 120)
-width = 1.0
-
-[node name="GridPolygon75" type="Line2D" parent="RadarArea"]
-unique_name_in_owner = true
-points = PackedVector2Array(200, 80, 320, 200, 200, 320, 80, 200, 200, 80)
-width = 1.0
-
-[node name="AxisLineA" type="Line2D" parent="RadarArea"]
-points = PackedVector2Array(200, 200, 200, 40)
-width = 1.0
-
-[node name="AxisLineB" type="Line2D" parent="RadarArea"]
-points = PackedVector2Array(200, 200, 360, 200)
-width = 1.0
-
-[node name="AxisLineC" type="Line2D" parent="RadarArea"]
-points = PackedVector2Array(200, 200, 200, 360)
-width = 1.0
-
-[node name="AxisLineD" type="Line2D" parent="RadarArea"]
-points = PackedVector2Array(200, 200, 40, 200)
-width = 1.0
-
-[node name="ValuePolygon" type="Polygon2D" parent="RadarArea"]
-unique_name_in_owner = true
-color = Color(1, 1, 1, 0.4)
-
-[node name="ValueOutline" type="Line2D" parent="RadarArea"]
-unique_name_in_owner = true
-width = 2.0
-
-[node name="AxisLabelA" type="Label" parent="RadarArea"]
-offset_left = 175.0
-offset_top = 10.0
-offset_right = 225.0
-offset_bottom = 30.0
-text = "Dogmatyzm"
-horizontal_alignment = 1
-
-[node name="AxisLabelB" type="Label" parent="RadarArea"]
-offset_left = 330.0
-offset_top = 222.0
-offset_right = 455.0
-offset_bottom = 244.0
-text = "Hierarchia"
-
-[node name="AxisLabelC" type="Label" parent="RadarArea"]
-offset_left = 170.0
-offset_top = 370.0
-offset_right = 230.0
-offset_bottom = 390.0
-text = "Synkretyzm"
-horizontal_alignment = 1
-
-[node name="AxisLabelD" type="Label" parent="RadarArea"]
-offset_left = 0.0
-offset_top = 222.0
-offset_right = 125.0
-offset_bottom = 244.0
-text = "Transcendencja"
-
-[node name="ValueTable" type="HBoxContainer" parent="."]
-offset_top = 410.0
-offset_right = 400.0
-offset_bottom = 460.0
-alignment = 1
-
-[node name="ValueLabelA" type="Label" parent="ValueTable"]
-unique_name_in_owner = true
-text = "A: 0"
-
-[node name="Sep1" type="Label" parent="ValueTable"]
-text = "  ·  "
-
-[node name="ValueLabelB" type="Label" parent="ValueTable"]
-unique_name_in_owner = true
-text = "B: 0"
-
-[node name="Sep2" type="Label" parent="ValueTable"]
-text = "  ·  "
-
-[node name="ValueLabelC" type="Label" parent="ValueTable"]
-unique_name_in_owner = true
-text = "C: 0"
-
-[node name="Sep3" type="Label" parent="ValueTable"]
-text = "  ·  "
-
-[node name="ValueLabelD" type="Label" parent="ValueTable"]
-unique_name_in_owner = true
-text = "D: 0"
diff --git a/scenes/ui/faith/AxisSlider.tscn b/scenes/ui/faith/AxisSlider.tscn
new file mode 100644
index 0000000..ac65336
--- /dev/null
+++ b/scenes/ui/faith/AxisSlider.tscn
@@ -0,0 +1,39 @@
+[gd_scene load_steps=2 format=3]
+
+[ext_resource type="Script" path="res://scripts/ui/faith/AxisSlider.gd" id="1"]
+
+[node name="AxisSlider" type="HBoxContainer"]
+theme_override_constants/separation = 6
+script = ExtResource("1")
+
+[node name="LowLabel" type="Label" parent="."]
+unique_name_in_owner = true
+custom_minimum_size = Vector2(142, 0)
+theme_override_font_sizes/font_size = 15
+horizontal_alignment = 2
+
+[node name="LeftButton" type="Button" parent="."]
+unique_name_in_owner = true
+toggle_mode = true
+text = "◀"
+
+[node name="Track" type="Control" parent="."]
+unique_name_in_owner = true
+custom_minimum_size = Vector2(100, 24)
+size_flags_horizontal = 3
+size_flags_vertical = 4
+
+[node name="RightButton" type="Button" parent="."]
+unique_name_in_owner = true
+toggle_mode = true
+text = "▶"
+
+[node name="HighLabel" type="Label" parent="."]
+unique_name_in_owner = true
+custom_minimum_size = Vector2(118, 0)
+theme_override_font_sizes/font_size = 15
+
+[node name="ValueLabel" type="Label" parent="."]
+unique_name_in_owner = true
+custom_minimum_size = Vector2(28, 0)
+horizontal_alignment = 2
diff --git a/scenes/ui/faith/DoctrineActions.tscn b/scenes/ui/faith/DoctrineActions.tscn
index c636db0..7a7ad3a 100644
--- a/scenes/ui/faith/DoctrineActions.tscn
+++ b/scenes/ui/faith/DoctrineActions.tscn
@@ -1,59 +1,39 @@
-[gd_scene load_steps=2 format=3]
+[gd_scene load_steps=3 format=3]
 
 [ext_resource type="Script" path="res://scripts/ui/faith/DoctrineActions.gd" id="1"]
+[ext_resource type="PackedScene" path="res://scenes/ui/faith/AxisSlider.tscn" id="2"]
 
 [node name="DoctrineActions" type="VBoxContainer"]
 script = ExtResource("1")
+theme_override_constants/separation = 4
 
-[node name="Axes" type="GridContainer" parent="."]
-columns = 2
+[node name="LegendLabel" type="Label" parent="."]
+theme_type_variation = &"Caption"
+text = "●  teraz     |  na początku gry     ○  po edykcie     ◆  po soborze"
 
-[node name="AButton" type="Button" parent="Axes"]
+[node name="ASlider" parent="." instance=ExtResource("2")]
 unique_name_in_owner = true
-size_flags_horizontal = 3
-toggle_mode = true
 
-[node name="BButton" type="Button" parent="Axes"]
+[node name="BSlider" parent="." instance=ExtResource("2")]
 unique_name_in_owner = true
-size_flags_horizontal = 3
-toggle_mode = true
 
-[node name="CButton" type="Button" parent="Axes"]
+[node name="CSlider" parent="." instance=ExtResource("2")]
 unique_name_in_owner = true
-size_flags_horizontal = 3
-toggle_mode = true
 
-[node name="DButton" type="Button" parent="Axes"]
+[node name="DSlider" parent="." instance=ExtResource("2")]
 unique_name_in_owner = true
-size_flags_horizontal = 3
-toggle_mode = true
-
-[node name="Directions" type="HBoxContainer" parent="."]
 
-[node name="DirectionLabel" type="Label" parent="Directions"]
-text = "W stronę:"
-
-[node name="UpButton" type="Button" parent="Directions"]
-unique_name_in_owner = true
-size_flags_horizontal = 3
-toggle_mode = true
-
-[node name="DownButton" type="Button" parent="Directions"]
-unique_name_in_owner = true
-size_flags_horizontal = 3
-toggle_mode = true
-
-[node name="Actions" type="HBoxContainer" parent="."]
+[node name="Actions" type="HFlowContainer" parent="."]
+theme_override_constants/h_separation = 8
+theme_override_constants/v_separation = 6
 
 [node name="EdictButton" type="Button" parent="Actions"]
 unique_name_in_owner = true
-size_flags_horizontal = 3
 
 [node name="CouncilButton" type="Button" parent="Actions"]
 unique_name_in_owner = true
-size_flags_horizontal = 3
 
-[node name="ImperialCouncilButton" type="Button" parent="."]
+[node name="ImperialCouncilButton" type="Button" parent="Actions"]
 unique_name_in_owner = true
 visible = false
 
@@ -61,3 +41,8 @@ visible = false
 unique_name_in_owner = true
 autowrap_mode = 3
 theme_type_variation = &"Caption"
+
+[node name="Forecast" type="GridContainer" parent="."]
+unique_name_in_owner = true
+theme_override_constants/h_separation = 22
+theme_override_constants/v_separation = 2
diff --git a/scenes/ui/faith/FaithTab.tscn b/scenes/ui/faith/FaithTab.tscn
index 43085b3..d7f28b8 100644
--- a/scenes/ui/faith/FaithTab.tscn
+++ b/scenes/ui/faith/FaithTab.tscn
@@ -1,7 +1,6 @@
-[gd_scene load_steps=8 format=3]
+[gd_scene load_steps=7 format=3]
 
 [ext_resource type="Script" path="res://scripts/ui/faith/FaithTab.gd" id="1"]
-[ext_resource type="PackedScene" path="res://scenes/ui/faith/AxisRadar.tscn" id="2"]
 [ext_resource type="PackedScene" path="res://scenes/ui/faith/TraitCard.tscn" id="3"]
 [ext_resource type="PackedScene" path="res://scenes/ui/faith/DoctrineActions.tscn" id="5"]
 [ext_resource type="PackedScene" path="res://scenes/ui/faith/ScholarPanel.tscn" id="6"]
@@ -13,9 +12,23 @@ script = ExtResource("1")
 anchor_right = 1.0
 anchor_bottom = 1.0
 
-[node name="VBox" type="HBoxContainer" parent="."]
+[node name="VBox" type="VBoxContainer" parent="."]
 anchor_right = 1.0
 anchor_bottom = 1.0
+theme_override_constants/separation = 8
+
+[node name="Pages" type="HBoxContainer" parent="VBox"]
+theme_override_constants/separation = 8
+
+[node name="DoctrineButton" type="Button" parent="VBox/Pages"]
+unique_name_in_owner = true
+toggle_mode = true
+text = "Doktryna"
+
+[node name="ScholarsButton" type="Button" parent="VBox/Pages"]
+unique_name_in_owner = true
+toggle_mode = true
+text = "Uczeni i idee"
 
 [node name="Scroll" type="ScrollContainer" parent="VBox"]
 unique_name_in_owner = true
@@ -30,29 +43,26 @@ theme_override_constants/margin_top = 0
 theme_override_constants/margin_right = 16
 theme_override_constants/margin_bottom = 0
 
-[node name="Manuscript" type="VBoxContainer" parent="VBox/Scroll/Gutter"]
-
-[node name="IdeaInbox" parent="VBox/Scroll/Gutter/Manuscript" instance=ExtResource("7")]
+[node name="DoctrinePage" type="VBoxContainer" parent="VBox/Scroll/Gutter"]
 unique_name_in_owner = true
+theme_override_constants/separation = 3
 
-[node name="DoctrineHeading" type="Label" parent="VBox/Scroll/Gutter/Manuscript"]
-text = "Tradycja i doktryna"
-theme_type_variation = &"Heading"
+[node name="TraitCard" parent="VBox/Scroll/Gutter/DoctrinePage" instance=ExtResource("3")]
+unique_name_in_owner = true
 
-[node name="DoctrineActions" parent="VBox/Scroll/Gutter/Manuscript" instance=ExtResource("5")]
+[node name="OwnActionCard" parent="VBox/Scroll/Gutter/DoctrinePage" instance=ExtResource("8")]
 unique_name_in_owner = true
 
-[node name="ScholarPanel" parent="VBox/Scroll/Gutter/Manuscript" instance=ExtResource("6")]
+[node name="Separator" type="HSeparator" parent="VBox/Scroll/Gutter/DoctrinePage"]
+
+[node name="DoctrineActions" parent="VBox/Scroll/Gutter/DoctrinePage" instance=ExtResource("5")]
 unique_name_in_owner = true
 
-[node name="TraitCard" parent="VBox/Scroll/Gutter/Manuscript" instance=ExtResource("3")]
+[node name="ScholarsPage" type="VBoxContainer" parent="VBox/Scroll/Gutter"]
 unique_name_in_owner = true
-size_flags_horizontal = 3
 
-[node name="OwnActionCard" parent="VBox/Scroll/Gutter/Manuscript" instance=ExtResource("8")]
+[node name="IdeaInbox" parent="VBox/Scroll/Gutter/ScholarsPage" instance=ExtResource("7")]
 unique_name_in_owner = true
-size_flags_horizontal = 3
 
-[node name="AxisRadar" parent="VBox/Scroll/Gutter/Manuscript" instance=ExtResource("2")]
+[node name="ScholarPanel" parent="VBox/Scroll/Gutter/ScholarsPage" instance=ExtResource("6")]
 unique_name_in_owner = true
-size_flags_horizontal = 4
diff --git a/scenes/ui/faith/OwnActionCard.tscn b/scenes/ui/faith/OwnActionCard.tscn
index c601b3b..b844369 100644
--- a/scenes/ui/faith/OwnActionCard.tscn
+++ b/scenes/ui/faith/OwnActionCard.tscn
@@ -1,16 +1,29 @@
-[gd_scene load_steps=2 format=3]
+[gd_scene load_steps=3 format=3]
 
 [ext_resource type="Script" path="res://scripts/ui/faith/OwnActionCard.gd" id="1"]
 
+[sub_resource type="StyleBoxEmpty" id="plain"]
+
 [node name="OwnActionCard" type="PanelContainer"]
 script = ExtResource("1")
+theme_override_styles/panel = SubResource("plain")
 
 [node name="VBox" type="VBoxContainer" parent="."]
+theme_override_constants/separation = 2
+
+[node name="Title" type="HBoxContainer" parent="VBox"]
 
-[node name="NameLabel" type="Label" parent="VBox"]
+[node name="NameLabel" type="Label" parent="VBox/Title"]
 unique_name_in_owner = true
 theme_type_variation = &"Heading"
+theme_override_font_sizes/font_size = 18
 autowrap_mode = 3
+size_flags_horizontal = 3
+size_flags_vertical = 4
+
+[node name="UseButton" type="Button" parent="VBox/Title"]
+unique_name_in_owner = true
+size_flags_horizontal = 0
 
 [node name="DescriptionLabel" type="Label" parent="VBox"]
 unique_name_in_owner = true
@@ -20,7 +33,3 @@ theme_type_variation = &"Caption"
 [node name="StatusLabel" type="Label" parent="VBox"]
 unique_name_in_owner = true
 autowrap_mode = 3
-
-[node name="UseButton" type="Button" parent="VBox"]
-unique_name_in_owner = true
-size_flags_horizontal = 0
diff --git a/scenes/ui/faith/TraitCard.tscn b/scenes/ui/faith/TraitCard.tscn
index c45cecf..bd4bd5e 100644
--- a/scenes/ui/faith/TraitCard.tscn
+++ b/scenes/ui/faith/TraitCard.tscn
@@ -1,17 +1,21 @@
-[gd_scene load_steps=2 format=3]
+[gd_scene load_steps=3 format=3]
 
 [ext_resource type="Script" path="res://scripts/ui/faith/TraitCard.gd" id="1"]
 
+[sub_resource type="StyleBoxEmpty" id="plain"]
+
 [node name="TraitCard" type="PanelContainer"]
 script = ExtResource("1")
-custom_minimum_size = Vector2(0, 80)
+theme_override_styles/panel = SubResource("plain")
 
 [node name="VBox" type="VBoxContainer" parent="."]
+theme_override_constants/separation = 2
 
 [node name="NameLabel" type="Label" parent="VBox"]
 unique_name_in_owner = true
 text = "(brak)"
 theme_type_variation = &"Heading"
+theme_override_font_sizes/font_size = 18
 
 [node name="DescriptionLabel" type="Label" parent="VBox"]
 unique_name_in_owner = true
diff --git a/scenes/ui/world/WorldTab.tscn b/scenes/ui/world/WorldTab.tscn
index a16b440..854977c 100644
--- a/scenes/ui/world/WorldTab.tscn
+++ b/scenes/ui/world/WorldTab.tscn
@@ -18,7 +18,10 @@ horizontal_scroll_mode = 0
 
 [node name="Margin" type="MarginContainer" parent="Scroll"]
 size_flags_horizontal = 3
+theme_override_constants/margin_left = 0
+theme_override_constants/margin_top = 0
 theme_override_constants/margin_right = 14
+theme_override_constants/margin_bottom = 0
 
 [node name="VBox" type="VBoxContainer" parent="Scroll/Margin"]
 theme_override_constants/separation = 10
diff --git a/scripts/ui/OwnActionTexts.gd b/scripts/ui/OwnActionTexts.gd
index 270f464..deb5ce6 100644
--- a/scripts/ui/OwnActionTexts.gd
+++ b/scripts/ui/OwnActionTexts.gd
@@ -83,7 +83,7 @@ static func _ready_text(state: Node, religion: Religion) -> String:
 				return war.has_side(religion.id) or war.is_supported_by(religion.id))
 			return "Gotowa." if fights else "Gotowa. Nie prowadzisz teraz wojny, więc premia może się zmarnować."
 		OwnActionManager.IMPERIAL_COUNCIL:
-			return "Gotowa. Wybierz oś i kierunek wyżej, w części „Tradycja i doktryna”."
+			return "Gotowa. Wybierz niżej kierunek na jednej z osi."
 		OwnActionManager.PAPAL_LEGATE:
 			return "Gotowa. Wybierz religię w zakładce Świat."
 		OwnActionManager.SACRED_FIRE:
diff --git a/scripts/ui/UIConstants.gd b/scripts/ui/UIConstants.gd
index 092a296..82c2815 100644
--- a/scripts/ui/UIConstants.gd
+++ b/scripts/ui/UIConstants.gd
@@ -239,8 +239,10 @@ const COLOR_ORNAMENT: Color = Color("887653")
 const COLOR_GOLD: Color = Color("d5b875")
 const COLOR_MUTED: Color = Color("b9ae98")
 const COLOR_DANGER: Color = Color("ff9a79")
-const COLOR_RADAR_GRID: Color = Color("b09a6c")
-const COLOR_RADAR_AXIS: Color = Color("8a6737")
+const COLOR_AXIS_LINE: Color = Color("8a6737")
+const COLOR_AXIS_CHANGE: Color = Color("9c2f16")
+const COLOR_CALMER: Color = Color("2f6430")
+const COLOR_WINDOW: Color = Color("ecdcb6")
 const COLOR_MODAL_DIM: Color = Color(0.06, 0.04, 0.02, 0.78)
 const THEME: Theme = preload("res://assets/ui/manuscript_theme.tres")
 
diff --git a/scripts/ui/faith/AxisRadar.gd b/scripts/ui/faith/AxisRadar.gd
deleted file mode 100644
index 71f44e9..0000000
--- a/scripts/ui/faith/AxisRadar.gd
+++ /dev/null
@@ -1,58 +0,0 @@
-class_name AxisRadar
-extends Control
-
-const CENTER: Vector2 = Vector2(200, 200)
-const MAX_RADIUS: float = 160.0
-
-var state: Node = null
-
-@onready var _value_polygon: Polygon2D = %ValuePolygon
-@onready var _value_outline: Line2D = %ValueOutline
-@onready var _label_a: Label = %ValueLabelA
-@onready var _label_b: Label = %ValueLabelB
-@onready var _label_c: Label = %ValueLabelC
-@onready var _label_d: Label = %ValueLabelD
-
-func bind_state(s: Node) -> void:
-	state = s
-	if not is_inside_tree():
-		return
-	refresh()
-
-func _ready() -> void:
-	for child in %RadarArea.get_children():
-		if child is Line2D and child != _value_outline:
-			child.default_color = UIConstants.COLOR_RADAR_GRID if child.name.begins_with("Grid") else UIConstants.COLOR_RADAR_AXIS
-	if state != null:
-		refresh()
-
-func refresh() -> void:
-	if state == null:
-		return
-	var religion: Religion = state.get_player_religion()
-	if religion == null:
-		return
-	var vertices := _compute_vertices(religion.axes)
-	_value_polygon.polygon = PackedVector2Array(vertices)
-	_value_polygon.color = _with_alpha(UIConstants.religion_color(religion.id), 0.4)
-	_value_outline.points = PackedVector2Array(vertices + [vertices[0]])
-	_value_outline.default_color = UIConstants.map_color(religion.id)
-	_label_a.text = "A: " + str(int(round(religion.get_axis("A"))))
-	_label_b.text = "B: " + str(int(round(religion.get_axis("B"))))
-	_label_c.text = "C: " + str(int(round(religion.get_axis("C"))))
-	_label_d.text = "D: " + str(int(round(religion.get_axis("D"))))
-
-func _compute_vertices(axes: Dictionary) -> Array[Vector2]:
-	var ra: float = axes.get("A", 0.0) / 100.0 * MAX_RADIUS
-	var rb: float = axes.get("B", 0.0) / 100.0 * MAX_RADIUS
-	var rc: float = axes.get("C", 0.0) / 100.0 * MAX_RADIUS
-	var rd: float = axes.get("D", 0.0) / 100.0 * MAX_RADIUS
-	return [
-		CENTER + Vector2(0, -ra),	# A — góra
-		CENTER + Vector2(rb, 0),	# B — prawo
-		CENTER + Vector2(0, rc),	# C — dół
-		CENTER + Vector2(-rd, 0),	# D — lewo
-	]
-
-func _with_alpha(c: Color, a: float) -> Color:
-	return Color(c.r, c.g, c.b, a)
diff --git a/scripts/ui/faith/AxisRadar.gd.uid b/scripts/ui/faith/AxisRadar.gd.uid
deleted file mode 100644
index b55502b..0000000
--- a/scripts/ui/faith/AxisRadar.gd.uid
+++ /dev/null
@@ -1 +0,0 @@
-uid://crlv8o6x31pon
diff --git a/scripts/ui/faith/AxisSlider.gd b/scripts/ui/faith/AxisSlider.gd
new file mode 100644
index 0000000..8507135
--- /dev/null
+++ b/scripts/ui/faith/AxisSlider.gd
@@ -0,0 +1,73 @@
+class_name AxisSlider
+extends HBoxContainer
+
+# Jedna oś doktryny: nazwy obu końców, strzałki wyboru kierunku i pasek z położeniem.
+# Na pasku: koło = teraz, kreska = na początku gry (od niej frakcje liczą niezadowolenie),
+# kółko i romb = położenie po edykcie i po soborze w wybranym kierunku, szara kreska = środek osi.
+signal direction_chosen(direction: int)	# 0 = wybór cofnięty
+
+const DOT_RADIUS := 5.0
+
+var _value: float = 50.0
+var _baseline: float = 50.0
+var _after: Array[float] = []
+var _direction: int = 0
+
+@onready var _left: Button = %LeftButton
+@onready var _right: Button = %RightButton
+@onready var _track: Control = %Track
+
+func _ready() -> void:
+	_left.pressed.connect(choose.bind(-1))
+	_right.pressed.connect(choose.bind(1))
+	_track.draw.connect(_draw_track)
+
+func set_poles(low: String, high: String) -> void:
+	(%LowLabel as Label).text = low
+	(%HighLabel as Label).text = high
+	_left.tooltip_text = "W stronę: " + low
+	_right.tooltip_text = "W stronę: " + high
+	_left.accessibility_name = _left.tooltip_text
+	_right.accessibility_name = _right.tooltip_text
+
+# Ponowne wskazanie tego samego kierunku cofa wybór.
+func choose(direction: int) -> void:
+	emit_signal("direction_chosen", 0 if direction == _direction else direction)
+
+# after: położenia po edykcie i po soborze; puste, gdy na tej osi nic nie wybrano.
+func show_axis(value: float, baseline: float, direction: int, after: Array[float]) -> void:
+	_value = value
+	_baseline = baseline
+	_direction = direction
+	_after = after
+	_left.set_pressed_no_signal(direction == -1)
+	_right.set_pressed_no_signal(direction == 1)
+	(%ValueLabel as Label).text = str(roundi(value))
+	_track.tooltip_text = "Teraz %d, na początku %d." % [roundi(value), roundi(baseline)]
+	if not after.is_empty():
+		_track.tooltip_text += " Po edykcie %d, po soborze %d." % [roundi(after[0]), roundi(after[1])]
+	_track.queue_redraw()
+
+# Gdy w tej turze niczego już nie da się zmienić, strzałki nie przyjmują wyboru.
+func set_locked(locked: bool) -> void:
+	_left.disabled = locked
+	_right.disabled = locked
+
+func _x(value: float) -> float:
+	return DOT_RADIUS + (_track.size.x - 2.0 * DOT_RADIUS) * value / 100.0
+
+func _draw_track() -> void:
+	var y := _track.size.y * 0.5
+	var ink := UIConstants.COLOR_INK
+	_track.draw_line(Vector2(_x(0.0), y), Vector2(_x(100.0), y), UIConstants.COLOR_AXIS_LINE, 2.0)
+	_track.draw_line(Vector2(_x(50.0), y - 5.0), Vector2(_x(50.0), y + 5.0), UIConstants.COLOR_AXIS_LINE, 2.0)
+	_track.draw_line(Vector2(_x(_baseline), y - 11.0), Vector2(_x(_baseline), y + 11.0), ink, 2.0)
+	for value: float in _after:
+		_track.draw_line(Vector2(_x(_value), y), Vector2(_x(value), y), UIConstants.COLOR_AXIS_CHANGE, 3.0)
+	if not _after.is_empty():
+		var council := Vector2(_x(_after[1]), y)
+		var diamond := PackedVector2Array([council + Vector2(0, -7), council + Vector2(7, 0), council + Vector2(0, 7), council + Vector2(-7, 0)])
+		_track.draw_colored_polygon(diamond, UIConstants.COLOR_AXIS_CHANGE)
+		_track.draw_circle(Vector2(_x(_after[0]), y), 4.0, UIConstants.COLOR_WINDOW)
+		_track.draw_arc(Vector2(_x(_after[0]), y), 4.0, 0.0, TAU, 20, UIConstants.COLOR_AXIS_CHANGE, 2.0, true)
+	_track.draw_circle(Vector2(_x(_value), y), DOT_RADIUS, ink, true, -1.0, true)
diff --git a/scripts/ui/faith/AxisSlider.gd.uid b/scripts/ui/faith/AxisSlider.gd.uid
new file mode 100644
index 0000000..fcc8319
--- /dev/null
+++ b/scripts/ui/faith/AxisSlider.gd.uid
@@ -0,0 +1 @@
+uid://dr12khoyk5f6q
diff --git a/scripts/ui/faith/DoctrineActions.gd b/scripts/ui/faith/DoctrineActions.gd
index 6134e34..4ce66d3 100644
--- a/scripts/ui/faith/DoctrineActions.gd
+++ b/scripts/ui/faith/DoctrineActions.gd
@@ -4,7 +4,7 @@ extends VBoxContainer
 signal doctrine_changed
 
 const BLOCK_TEXTS: Dictionary = {
-	"invalid": "Wybierz oś i kierunek.",
+	"invalid": "Strzałką przy osi wybierz kierunek zmiany.",
 	"game_over": "Twoja rozgrywka jest już zakończona.",
 	"used": "W tej turze doktryna była już zmieniana.",
 	"axis_limit": "Oś jest już na skraju.",
@@ -16,20 +16,17 @@ var state: Node = null
 var _axis: String = ""
 var _direction: int = 0
 
-@onready var _up_btn: Button = %UpButton
-@onready var _down_btn: Button = %DownButton
 @onready var _edict_btn: Button = %EdictButton
 @onready var _council_btn: Button = %CouncilButton
 @onready var _imperial_btn: Button = %ImperialCouncilButton	# własna akcja, tylko Chrześcijaństwo Wschodnie
-@onready var _preview_label: Label = %PreviewLabel
+@onready var _preview_label: Label = %PreviewLabel	# powody i podpowiedzi; sama prognoza jest w tabeli
+@onready var _forecast: GridContainer = %Forecast
 
 func _ready() -> void:
 	for axis: String in AXES:
-		var btn: Button = get_node("%%%sButton" % axis)
-		btn.text = "%s / %s" % [UIConstants.AXIS_POLE_NAMES[axis][1], UIConstants.AXIS_POLE_NAMES[axis][-1]]
-		btn.pressed.connect(_on_axis_pressed.bind(axis))
-	_up_btn.pressed.connect(_on_direction_pressed.bind(1))
-	_down_btn.pressed.connect(_on_direction_pressed.bind(-1))
+		var slider := _slider(axis)
+		slider.set_poles(UIConstants.AXIS_POLE_NAMES[axis][-1], UIConstants.AXIS_POLE_NAMES[axis][1])
+		slider.direction_chosen.connect(_on_direction_chosen.bind(axis))
 	_edict_btn.pressed.connect(_on_action_pressed.bind(DoctrineManager.ACTION_EDICT))
 	_council_btn.pressed.connect(_on_action_pressed.bind(DoctrineManager.ACTION_COUNCIL))
 	_imperial_btn.pressed.connect(_on_action_pressed.bind(DoctrineManager.ACTION_IMPERIAL_COUNCIL))
@@ -41,38 +38,59 @@ func bind_state(s: Node) -> void:
 		refresh()
 
 func refresh() -> void:
-	for axis: String in AXES:
-		(get_node("%%%sButton" % axis) as Button).set_pressed_no_signal(axis == _axis)
-	_up_btn.set_pressed_no_signal(_direction == 1)
-	_down_btn.set_pressed_no_signal(_direction == -1)
-	_up_btn.disabled = _axis == ""
-	_down_btn.disabled = _axis == ""
-	_up_btn.text = "—" if _axis == "" else UIConstants.AXIS_POLE_NAMES[_axis][1]
-	_down_btn.text = "—" if _axis == "" else UIConstants.AXIS_POLE_NAMES[_axis][-1]
 	if state == null or state.get_player_religion() == null:
 		return
 	var religion: Religion = state.get_player_religion()
 	var dm := DoctrineManager.new()
+	for axis: String in AXES:
+		_refresh_slider(dm, religion, axis)
 	_refresh_action(dm, religion, _edict_btn, DoctrineManager.ACTION_EDICT, "Edykt")
 	_refresh_action(dm, religion, _council_btn, DoctrineManager.ACTION_COUNCIL, "Sobór")
 	_imperial_btn.visible = religion.action_id == OwnActionManager.IMPERIAL_COUNCIL
 	_refresh_action(dm, religion, _imperial_btn, DoctrineManager.ACTION_IMPERIAL_COUNCIL, "Sobór cesarski")
+	_clear_forecast()
 	_preview_label.text = _preview_text(dm, religion)
+	_preview_label.visible = _preview_label.text != ""
+
+func _slider(axis: String) -> AxisSlider:
+	return get_node("%%%sSlider" % axis)
+
+func _refresh_slider(dm: DoctrineManager, religion: Religion, axis: String) -> void:
+	var value := religion.get_axis(axis)
+	var direction := _direction if axis == _axis and _closed_reason(dm, religion) == "" else 0
+	var after: Array[float] = []
+	if direction != 0:
+		for kind: String in [DoctrineManager.ACTION_EDICT, DoctrineManager.ACTION_COUNCIL]:
+			after.append(_after(dm, value, kind))
+	_slider(axis).set_locked(_closed_reason(dm, religion) != "")
+	_slider(axis).show_axis(value, religion.baseline_axes.get(axis, value), direction, after)
+
+func _after(dm: DoctrineManager, value: float, kind: String) -> float:
+	return clampf(value + dm.action_delta(kind) * _direction, 0.0, 100.0)
 
 func _refresh_action(dm: DoctrineManager, religion: Religion, btn: Button, kind: String, label: String) -> void:
-	btn.text = "%s ±%d (%d⚑)" % [label, int(dm.action_delta(kind)), dm.action_cost(kind)]
+	var change := "±%d" % int(dm.action_delta(kind))
+	if _axis != "" and _closed_reason(dm, religion) == "":
+		var value := religion.get_axis(_axis)
+		if _after(dm, value, kind) != value:	# na skraju osi nie ma dokąd iść
+			change = "%d→%d" % [roundi(value), roundi(_after(dm, value, kind))]
+	btn.text = "%s %s (%d⚑)" % [label, change, dm.action_cost(kind)]
 	var reason := dm.block_reason(state, religion, kind, _axis, _direction)
 	btn.disabled = reason != ""
 	# Przerwa dotyczy tylko Soboru cesarskiego, a jej liczbę tur zna tekst własnej akcji.
 	btn.tooltip_text = OwnActionTexts.block_text(state, religion, reason) if reason == "cooldown" else BLOCK_TEXTS.get(reason, "")
 
+# Powód, przez który w tej turze nie da się już zmienić żadnej osi. Próbne argumenty, bo nie zależy od wyboru.
+func _closed_reason(dm: DoctrineManager, religion: Religion) -> String:
+	var reason := dm.block_reason(state, religion, DoctrineManager.ACTION_EDICT, AXES[0], 1)
+	return reason if reason in ["game_over", "used"] else ""
+
 func _preview_text(dm: DoctrineManager, religion: Religion) -> String:
-	# Próbne argumenty: "game_over" i "used" nie zależą od wyboru, więc widać je od razu.
-	var blocked := dm.block_reason(state, religion, DoctrineManager.ACTION_EDICT, AXES[0], 1)
-	if blocked == "game_over" or blocked == "used":
-		return BLOCK_TEXTS[blocked]
+	var closed := _closed_reason(dm, religion)
+	if closed != "":
+		return BLOCK_TEXTS[closed]
 	if _axis == "" or _direction == 0:
-		return "Wybierz oś i kierunek, aby zobaczyć reakcję frakcji."
+		return "Strzałką przy osi wybierz kierunek zmiany, a zobaczysz reakcję frakcji."
 	var edict_reason := dm.block_reason(state, religion, DoctrineManager.ACTION_EDICT, _axis, _direction)
 	var council_reason := dm.block_reason(state, religion, DoctrineManager.ACTION_COUNCIL, _axis, _direction)
 	# Skraj osi dotyczy obu akcji, więc nie ma czego prognozować.
@@ -92,21 +110,44 @@ func _preview_text(dm: DoctrineManager, religion: Religion) -> String:
 			imperial = dm.preview(religion, DoctrineManager.ACTION_IMPERIAL_COUNCIL, _axis, _direction)
 		else:
 			lines.append("Sobór cesarski: %s" % OwnActionTexts.block_text(state, religion, imperial_reason))
-	lines.append("Napięcie frakcji:")
+	_fill_forecast(edict, council, imperial)
+	return "\n".join(lines)
+
+func _clear_forecast() -> void:
+	for cell: Node in _forecast.get_children():
+		_forecast.remove_child(cell)
+		cell.queue_free()
+
+# Wiersz na frakcję, kolumna na akcję: edykt zmienia tylko tempo, sobór także od razu dodaje napięcia.
+func _fill_forecast(edict: Array[Dictionary], council: Array[Dictionary], imperial: Array[Dictionary]) -> void:
+	var titles: Array[String] = ["Napięcie frakcji", "Edykt", "Sobór"]
+	if not imperial.is_empty():
+		titles.append("Sobór cesarski")
+	_forecast.columns = titles.size()
+	for title: String in titles:
+		_add_cell(title, 0.0)
 	for i in edict.size():
 		var faction: Faction = edict[i]["faction"]
-		lines.append("%s: edykt %+.1f/turę · sobór %d→%d, potem %+.1f/turę" % [
-			faction.display_name, edict[i]["per_turn"],
-			roundi(faction.tension), roundi(council[i]["tension_after"]), council[i]["per_turn"]])
-		if not imperial.is_empty():
-			lines[-1] += " · cesarski %d→%d" % [roundi(faction.tension), roundi(imperial[i]["tension_after"])]
-	return "\n".join(lines)
+		_add_cell(faction.display_name, 0.0)
+		_add_cell(_pace(edict[i]["per_turn"]), edict[i]["per_turn"])
+		for preview: Array[Dictionary] in [council, imperial]:
+			if not preview.is_empty():
+				_add_cell("%d→%d, potem %s" % [roundi(faction.tension), roundi(preview[i]["tension_after"]), _pace(preview[i]["per_turn"])], preview[i]["per_turn"])
 
-func _on_axis_pressed(axis: String) -> void:
-	_axis = axis
-	refresh()
+func _pace(per_turn: float) -> String:
+	return "bez zmian" if absf(per_turn) < 0.05 else "%+.1f/turę" % per_turn
+
+# Czerwień: napięcie będzie rosło, zieleń: będzie spadało.
+func _add_cell(text: String, per_turn: float) -> void:
+	var cell := Label.new()
+	cell.theme_type_variation = &"Caption"
+	cell.text = text
+	if absf(per_turn) >= 0.05:
+		cell.add_theme_color_override("font_color", UIConstants.COLOR_AXIS_CHANGE if per_turn > 0.0 else UIConstants.COLOR_CALMER)
+	_forecast.add_child(cell)
 
-func _on_direction_pressed(direction: int) -> void:
+func _on_direction_chosen(direction: int, axis: String) -> void:
+	_axis = axis if direction != 0 else ""
 	_direction = direction
 	refresh()
 
diff --git a/scripts/ui/faith/FaithTab.gd b/scripts/ui/faith/FaithTab.gd
index aaafd97..de6ca7b 100644
--- a/scripts/ui/faith/FaithTab.gd
+++ b/scripts/ui/faith/FaithTab.gd
@@ -3,18 +3,22 @@ extends Control
 
 signal state_changed
 signal idea_decided
-signal tab_requested(tab_id: String)	# cel własnej akcji wybiera się w innej zakładce
+signal tab_requested(tab_id: String)	# cel własnej akcji wybiera się w innym oknie albo na mapie
+
+enum Page { DOCTRINE, SCHOLARS }
 
 var state: Node = null
+var page: int = Page.DOCTRINE
 var _seen_items: Array = []	# zawartość skrzynki przy poprzednim odświeżeniu
 
-@onready var _axis_radar: AxisRadar = %AxisRadar
 @onready var _trait_card: TraitCard = %TraitCard
 @onready var _own_action: OwnActionCard = %OwnActionCard
 @onready var _doctrine_actions: DoctrineActions = %DoctrineActions
 @onready var _scholar_panel: ScholarPanel = %ScholarPanel
 @onready var _idea_inbox: IdeaInbox = %IdeaInbox
 @onready var _scroll: ScrollContainer = %Scroll
+@onready var _page_buttons: Array[Button] = [%DoctrineButton, %ScholarsButton]
+@onready var _pages: Array[Control] = [%DoctrinePage, %ScholarsPage]
 
 func bind_state(s: Node) -> void:
 	state = s
@@ -22,6 +26,9 @@ func bind_state(s: Node) -> void:
 		_bind_children()
 
 func _ready() -> void:
+	for i in _page_buttons.size():
+		_page_buttons[i].pressed.connect(show_page.bind(i))
+	show_page(page)
 	if state != null:
 		_bind_children()
 	_doctrine_actions.doctrine_changed.connect(_on_doctrine_changed)
@@ -31,7 +38,6 @@ func _ready() -> void:
 	_idea_inbox.inbox_changed.connect(_on_inbox_changed)
 
 func _bind_children() -> void:
-	_axis_radar.bind_state(state)
 	_trait_card.bind_state(state)
 	_own_action.bind_state(state)
 	_doctrine_actions.bind_state(state)
@@ -49,17 +55,25 @@ func _on_inbox_changed() -> void:
 func refresh() -> void:
 	if state == null:
 		return
-	_axis_radar.refresh()
 	_trait_card.refresh()
 	_own_action.refresh()
 	_doctrine_actions.refresh()
 	_scholar_panel.refresh()
 	_idea_inbox.refresh()
-	# Zakładka pamięta przewinięcie, a skrzynka jest na górze, więc nowa idea byłaby poza ekranem.
+	var count := DoctrineManager.new().inbox_count(state, state.get_player_religion())
+	_page_buttons[Page.SCHOLARS].text = "Uczeni i idee" + (" (%d)" % count if count > 0 else "")
+	# Nowa idea sama odsłania swoją kartę, bo przepada po kilku turach.
 	# Sama liczba nie wystarczy: w jednej turze jedna idea może przepaść, a druga przyjść.
 	var items := DoctrineManager.new().inbox_items(state, state.get_player_religion())
 	for item: Variant in items:
 		if items.count(item) > _seen_items.count(item):
-			_scroll.scroll_vertical = 0
+			show_page(Page.SCHOLARS)
 			break
 	_seen_items = items
+
+func show_page(index: int) -> void:
+	page = index
+	for i in _pages.size():
+		_pages[i].visible = i == index
+		_page_buttons[i].set_pressed_no_signal(i == index)
+	_scroll.scroll_vertical = 0
diff --git a/scripts/ui/faith/IdeaCard.gd b/scripts/ui/faith/IdeaCard.gd
index b293669..8de1219 100644
--- a/scripts/ui/faith/IdeaCard.gd
+++ b/scripts/ui/faith/IdeaCard.gd
@@ -20,7 +20,7 @@ func show_idea(idea: Idea, state: Node) -> void:
 	var value := player.get_axis(idea.axis)
 	var turns_left := dm.idea_turns_left(idea, state)
 	_body.text = "\n".join([
-		"Zmiana: %s (oś %s: %d → %d)." % [UIConstants.axis_shift_text(idea.axis, idea.delta), idea.axis,
+		"Zmiana: %s (%d → %d)." % [UIConstants.axis_shift_text(idea.axis, idea.delta),
 			roundi(value), roundi(clampf(value + idea.delta, 0.0, 100.0))],
 		UIConstants.angered_text(dm.preview_shift(player, idea.axis, idea.delta)),
 		"Ostatnia tura na decyzję." if turns_left <= 1 else "Przepadnie za %s." % UIConstants.turns_text(turns_left),
diff --git a/scripts/ui/faith/OwnActionCard.gd b/scripts/ui/faith/OwnActionCard.gd
index 063c5d2..e4f39a8 100644
--- a/scripts/ui/faith/OwnActionCard.gd
+++ b/scripts/ui/faith/OwnActionCard.gd
@@ -1,13 +1,13 @@
 class_name OwnActionCard
 extends PanelContainer
 
-# Własna akcja religii gracza (spec 23, etap 8b): opis, stan i przycisk. Akcja z celem tylko przenosi do zakładki,
-# w której się go wybiera, a Sobór cesarski ma przycisk w DoctrineActions.
+# Własna akcja religii gracza (spec 23, etap 8b): opis, stan i przycisk. Akcja z celem tylko przenosi tam,
+# gdzie się go wybiera, a Sobór cesarski ma przycisk w DoctrineActions.
 signal action_used
 signal target_requested(tab_id: String)
 
 const TARGET_TABS: Dictionary = {
-	OwnActionManager.PAPAL_LEGATE: ["world", "Przejdź do zakładki Świat"],
+	OwnActionManager.PAPAL_LEGATE: ["world", "Przejdź do okna Świat"],
 	OwnActionManager.SACRED_FIRE: ["map", "Przejdź do mapy"],
 	OwnActionManager.DESERT_FATHER: ["map", "Przejdź do mapy"],
 }
````

- [ ] **Step 4: TEST.** Oczekiwane: 105 skryptów, 1693 testów, wszystkie przechodzą, brak `SCRIPT ERROR`.

- [ ] **Step 5: Commit** (tylko pliki z listy razem z ich `.uid`): `feat(ui): suwaki osi i dwie strony okna Wiara (etap 25b)`

### Task 4: Karty frakcji

Zwarty układ karty, skutki odpowiedzi raz nad kartami, a karta należy do frakcji, nie do miejsca na liście.

**Files:**
- `scenes/ui/factions/FactionCard.tscn`
- `scenes/ui/factions/FactionsTab.tscn`
- `scripts/ui/factions/FactionCard.gd`
- `scripts/ui/factions/FactionsTab.gd`
- `tests/ui/test_faction_card.gd`
- `tests/ui/test_factions_tab.gd`

- [ ] **Step 1: Testy.** Nałóż blok:

````diff
diff --git a/tests/ui/test_faction_card.gd b/tests/ui/test_faction_card.gd
index fc19a0c..3ef613c 100644
--- a/tests/ui/test_faction_card.gd
+++ b/tests/ui/test_faction_card.gd
@@ -61,7 +61,7 @@ func test_card_tension_value_shows_rounded_int():
 	var f := _make_faction("x", "X", 0.3, 35.7)
 	var c := await _instance_card()
 	c.bind_faction(f, false)
-	assert_eq(c.get_node("%TensionValue").text, "napięcie 36")
+	assert_eq(c.get_node("%TensionValue").text, "36")
 	assert_almost_eq(c.get_node("%TensionBar").value, 35.7, 0.01)
 
 func test_card_phase_label_uses_schism_manager_phase_zero():
@@ -171,6 +171,9 @@ func test_card_dominant_has_gold_border():
 	assert_eq(sb.border_color.to_html(false), "9a6c1f")
 	assert_eq(sb.border_width_left, 2)
 	assert_eq(sb.border_width_top, 2)
+	assert_true(c.get_node("%DominantLabel").visible, "nie tylko kolor ramki")
+	c.bind_faction(f, false)
+	assert_false(c.get_node("%DominantLabel").visible)
 
 func test_card_non_dominant_has_the_plain_panel():
 	var f := _make_faction("x", "X", 0.3, 0.0)
@@ -190,14 +193,14 @@ func test_card_handles_tension_zero():
 	var f := _make_faction("x", "X", 0.3, 0.0)
 	var c := await _instance_card()
 	c.bind_faction(f, false)
-	assert_eq(c.get_node("%TensionValue").text, "napięcie 0")
+	assert_eq(c.get_node("%TensionValue").text, "0")
 	assert_eq(c.get_node("%PhaseLabel").text, UIConstants.FACTION_PHASE_LABELS[0])
 
 func test_card_handles_tension_max():
 	var f := _make_faction("x", "X", 0.3, 100.0)
 	var c := await _instance_card()
 	c.bind_faction(f, false)
-	assert_eq(c.get_node("%TensionValue").text, "napięcie 100")
+	assert_eq(c.get_node("%TensionValue").text, "100")
 	assert_eq(c.get_node("%PhaseLabel").text, UIConstants.FACTION_PHASE_LABELS[3])
 
 func test_card_bind_before_inside_tree_deferred_to_ready():
diff --git a/tests/ui/test_factions_tab.gd b/tests/ui/test_factions_tab.gd
index 1274bea..b720c8e 100644
--- a/tests/ui/test_factions_tab.gd
+++ b/tests/ui/test_factions_tab.gd
@@ -315,3 +315,59 @@ func test_schism_warning_disappears_after_tension_lowered():
 	_card(t, "Sufici").get_node("%SuppressButton").emit_signal("pressed")
 	await get_tree().process_frame
 	assert_false(_warning(t, "Sufici").visible)
+
+func test_window_names_the_effects_and_then_why_there_is_no_answer() -> void:
+	var state := _make_state("islam")
+	add_child_autofree(state)
+	var rel: Religion = state.get_player_religion()
+	rel.prestige = SchismManager.SUPPRESS_PRESTIGE_COST
+	rel.get_faction("ulama").tension = 60.0
+	var t := await _instance_tab(state)
+	var card: FactionCard = _cards(t)[0]
+	var info: Label = t.get_node("%InfoLabel")
+	assert_string_contains(info.text, "Stłum (napięcie −15, wpływ −10%)")
+	assert_string_contains(info.text, "Na wyszarzone brakuje prestiżu.")
+	card.get_node("%DialogButton").grab_focus()
+	card.get_node("%DialogButton").pressed.emit()
+	assert_eq(info.text, "W tej turze była już odpowiedź na żądania frakcji.")
+	assert_true(card.get_node("%DialogButton").has_focus(), "odświeżenie nie zabiera fokusu")
+	rel.defeated_at_turn = 1
+	t.refresh()
+	assert_eq(info.text, "Twoja rozgrywka jest już zakończona.")
+	rel.get_faction("ulama").tension = 0.0
+	t.refresh()
+	assert_eq(info.text, "Twoja rozgrywka jest już zakończona.")
+	rel.defeated_at_turn = -1
+	t.refresh()
+	assert_eq(info.text, "Odpowiedzieć możesz frakcji o napięciu od 40. Teraz panuje spokój.")
+
+func test_cards_follow_their_factions_when_the_order_changes() -> void:
+	var state := _make_state("islam")
+	add_child_autofree(state)
+	var rel: Religion = state.get_player_religion()
+	rel.get_faction("ulama").tension = 60.0
+	var t := await _instance_tab(state)
+	var card: FactionCard = _cards(t)[0]
+	var button: Button = card.get_node("%DialogButton")
+	button.grab_focus()
+	rel.get_faction("ulama").influence = 0.1
+	t.refresh()
+	assert_eq(_cards(t)[2], card)
+	assert_eq(card.get_node("%NameLabel").text, "Ulema")
+	assert_true(button.has_focus())
+
+# Spec 25: trzy karty, w tym jedna z odpowiedziami, mieszczą się w najmniejszym oknie.
+func test_three_cards_fit_the_smallest_window() -> void:
+	var state := _make_state("eastern_christianity")
+	add_child_autofree(state)
+	state.get_player_religion().factions[1].tension = 70.0
+	var shell: MainShell = preload("res://scenes/ui/MainShell.tscn").instantiate()
+	add_child_autofree(shell)
+	shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
+	shell.size = Vector2(1280, 720)
+	shell.bind_state(state)
+	shell.set_current_tab("factions")
+	for i in 4:
+		await get_tree().process_frame
+	var bar: VScrollBar = shell.get_node("%FactionsTab").get_node("Scroll").get_v_scroll_bar()
+	assert_lte(bar.max_value, bar.page)
````

- [ ] **Step 2: Uruchom zmienione testy i zobacz, że padają.** Padają m.in. `test_cards_follow_their_factions_when_the_order_changes` i `test_three_cards_fit_the_smallest_window`.

- [ ] **Step 3: Kod.** Nałóż blok, potem uruchom `godot --headless --path . --import`:

````diff
diff --git a/scenes/ui/factions/FactionCard.tscn b/scenes/ui/factions/FactionCard.tscn
index 86b4710..aca84cc 100644
--- a/scenes/ui/factions/FactionCard.tscn
+++ b/scenes/ui/factions/FactionCard.tscn
@@ -7,14 +7,38 @@ script = ExtResource("1")
 size_flags_horizontal = 3
 
 [node name="VBox" type="VBoxContainer" parent="."]
+theme_override_constants/separation = 5
 
-[node name="NameLabel" type="Label" parent="VBox"]
+[node name="Title" type="HBoxContainer" parent="VBox"]
+
+[node name="NameLabel" type="Label" parent="VBox/Title"]
 autowrap_mode = 3
 unique_name_in_owner = true
+size_flags_horizontal = 3
 text = "(brak)"
 theme_type_variation = &"Heading"
 
-[node name="PhaseLabel" type="Label" parent="VBox"]
+[node name="InfluenceLabel" type="Label" parent="VBox/Title"]
+unique_name_in_owner = true
+text = "wpływ"
+theme_type_variation = &"Caption"
+
+[node name="InfluenceValue" type="Label" parent="VBox/Title"]
+unique_name_in_owner = true
+text = "0%"
+theme_type_variation = &"Metric"
+theme_override_font_sizes/font_size = 24
+
+[node name="State" type="HBoxContainer" parent="VBox"]
+theme_override_constants/separation = 14
+
+[node name="DominantLabel" type="Label" parent="VBox/State"]
+unique_name_in_owner = true
+visible = false
+text = "★ Frakcja dominująca"
+theme_override_font_sizes/font_size = 15
+
+[node name="PhaseLabel" type="Label" parent="VBox/State"]
 unique_name_in_owner = true
 text = ""
 theme_type_variation = &"Caption"
@@ -26,55 +50,61 @@ visible = false
 text = "Schizma w następnej turze!"
 theme_type_variation = &"Warning"
 
-[node name="Separator1" type="HSeparator" parent="VBox"]
-
-[node name="InfluenceValue" type="Label" parent="VBox"]
-unique_name_in_owner = true
-text = "0%"
-theme_type_variation = &"Metric"
+[node name="Tension" type="HBoxContainer" parent="VBox"]
+theme_override_constants/separation = 10
 
-[node name="InfluenceLabel" type="Label" parent="VBox"]
-unique_name_in_owner = true
-text = "wpływ"
-theme_type_variation = &"Caption"
+[node name="TensionLabel" type="Label" parent="VBox/Tension"]
+custom_minimum_size = Vector2(76, 0)
+text = "Napięcie"
 
-[node name="TensionBar" type="ProgressBar" parent="VBox"]
+[node name="TensionBar" type="ProgressBar" parent="VBox/Tension"]
 unique_name_in_owner = true
-custom_minimum_size = Vector2(0, 8)
+custom_minimum_size = Vector2(0, 12)
+size_flags_horizontal = 3
+size_flags_vertical = 4
 max_value = 100.0
 value = 0.0
 show_percentage = false
 
-[node name="TensionValue" type="Label" parent="VBox"]
+[node name="TensionValue" type="Label" parent="VBox/Tension"]
 unique_name_in_owner = true
-text = "napięcie 0"
-theme_type_variation = &"Caption"
+custom_minimum_size = Vector2(34, 0)
+text = "0"
+horizontal_alignment = 2
 
-[node name="Separator2" type="HSeparator" parent="VBox"]
+[node name="Preferences" type="HBoxContainer" parent="VBox"]
+theme_override_constants/separation = 10
 
-[node name="PreferencesLabel" type="Label" parent="VBox"]
+[node name="PreferencesLabel" type="Label" parent="VBox/Preferences"]
 unique_name_in_owner = true
-text = "preferencje"
-theme_type_variation = &"Caption"
+custom_minimum_size = Vector2(76, 0)
+text = "Dąży do"
 
-[node name="PreferencesList" type="Label" parent="VBox"]
+[node name="PreferencesList" type="Label" parent="VBox/Preferences"]
 autowrap_mode = 3
 unique_name_in_owner = true
+size_flags_horizontal = 3
 text = ""
-theme_type_variation = &"Caption"
 
 [node name="Responses" type="VBoxContainer" parent="VBox"]
 unique_name_in_owner = true
 visible = false
+theme_override_constants/separation = 4
+
+[node name="Buttons" type="HBoxContainer" parent="VBox/Responses"]
+theme_override_constants/separation = 8
 
-[node name="SuppressButton" type="Button" parent="VBox/Responses"]
+[node name="SuppressButton" type="Button" parent="VBox/Responses/Buttons"]
 unique_name_in_owner = true
+size_flags_horizontal = 3
 text = "Stłum"
 
-[node name="DialogButton" type="Button" parent="VBox/Responses"]
+[node name="DialogButton" type="Button" parent="VBox/Responses/Buttons"]
 unique_name_in_owner = true
+size_flags_horizontal = 3
 text = "Dialoguj"
 
-[node name="ConcessionButton" type="Button" parent="VBox/Responses"]
+[node name="ConcessionButton" type="Button" parent="VBox/Responses/Buttons"]
 unique_name_in_owner = true
+size_flags_horizontal = 3
 text = "Koncesja"
diff --git a/scenes/ui/factions/FactionsTab.tscn b/scenes/ui/factions/FactionsTab.tscn
index 3bef9c6..ed4e66d 100644
--- a/scenes/ui/factions/FactionsTab.tscn
+++ b/scenes/ui/factions/FactionsTab.tscn
@@ -19,6 +19,15 @@ theme_override_constants/margin_top = 0
 theme_override_constants/margin_right = 16
 theme_override_constants/margin_bottom = 0
 
-[node name="CardsContainer" type="VBoxContainer" parent="Scroll/Gutter"]
+[node name="VBox" type="VBoxContainer" parent="Scroll/Gutter"]
+size_flags_horizontal = 3
+
+[node name="InfoLabel" type="Label" parent="Scroll/Gutter/VBox"]
+unique_name_in_owner = true
+visible = false
+autowrap_mode = 3
+theme_type_variation = &"Caption"
+
+[node name="CardsContainer" type="VBoxContainer" parent="Scroll/Gutter/VBox"]
 unique_name_in_owner = true
 size_flags_horizontal = 3
diff --git a/scripts/ui/factions/FactionCard.gd b/scripts/ui/factions/FactionCard.gd
index 88285a3..3e99598 100644
--- a/scripts/ui/factions/FactionCard.gd
+++ b/scripts/ui/factions/FactionCard.gd
@@ -4,6 +4,7 @@ extends PanelContainer
 signal response_chosen(faction_id: String, action: String)
 
 @onready var _name_label: Label = %NameLabel
+@onready var _dominant_label: Label = %DominantLabel
 @onready var _phase_label: Label = %PhaseLabel
 @onready var _schism_warning: Label = %SchismWarningLabel
 @onready var _influence_value: Label = %InfluenceValue
@@ -56,7 +57,7 @@ func refresh() -> void:
 	_name_label.text = _faction.display_name
 	_influence_value.text = "%d%%" % clampi(int(round(_faction.influence * 100.0)), 0, 100)
 	_tension_bar.value = _faction.tension
-	_tension_value.text = "napięcie %d" % int(round(_faction.tension))
+	_tension_value.text = str(roundi(_faction.tension))
 	_apply_phase()
 	_schism_warning.visible = _schism_imminent
 	_apply_preferences()
@@ -71,11 +72,14 @@ func _apply_responses() -> void:
 	_suppress_btn.disabled = not _can_respond or _prestige < SchismManager.SUPPRESS_PRESTIGE_COST
 	_dialog_btn.disabled = not _can_respond
 	_concession_btn.disabled = not _can_respond or _prestige < SchismManager.KONCESJA_PRESTIGE_COST
-	_suppress_btn.tooltip_text = "Napięcie -%d, wpływ frakcji -%d%%, koszt %d prestiżu" % [
+	_suppress_btn.text = "Stłum (%d⚑)" % SchismManager.SUPPRESS_PRESTIGE_COST
+	_concession_btn.text = "Koncesja (%d⚑)" % SchismManager.KONCESJA_PRESTIGE_COST
+	_suppress_btn.tooltip_text = "Napięcie −%d, wpływ frakcji −%d%%, koszt %d prestiżu" % [
 		int(SchismManager.TENSION_REDUCE_STLUM), int(SchismManager.INFLUENCE_REDUCE_STLUM * 100.0),
 		SchismManager.SUPPRESS_PRESTIGE_COST]
-	_dialog_btn.tooltip_text = "Napięcie -%d, oś przesuwa się ku frakcji" % int(SchismManager.TENSION_REDUCE_DIALOGUJ)
-	_concession_btn.tooltip_text = "Napięcie -%d, koszt %d prestiżu" % [
+	_dialog_btn.tooltip_text = "Napięcie −%d, a doktryna przesuwa się ku frakcji o %d" % [
+		int(SchismManager.TENSION_REDUCE_DIALOGUJ), int(SchismManager.AXIS_CONCESSION_DIALOGUJ)]
+	_concession_btn.tooltip_text = "Napięcie −%d, koszt %d prestiżu" % [
 		int(SchismManager.TENSION_REDUCE_KONCESJA), SchismManager.KONCESJA_PRESTIGE_COST]
 
 func _apply_phase() -> void:
@@ -101,4 +105,5 @@ func _apply_preferences() -> void:
 	_preferences_list.text = " · ".join(parts)
 
 func _apply_style() -> void:
+	_dominant_label.visible = _is_dominant
 	theme_type_variation = &"SelectedPanel" if _is_dominant else &"PanelContainer"
diff --git a/scripts/ui/factions/FactionsTab.gd b/scripts/ui/factions/FactionsTab.gd
index 13b8ec2..c5e200b 100644
--- a/scripts/ui/factions/FactionsTab.gd
+++ b/scripts/ui/factions/FactionsTab.gd
@@ -6,8 +6,10 @@ signal state_changed
 const FactionCardScene := preload("res://scenes/ui/factions/FactionCard.tscn")
 
 @onready var _cards_container: VBoxContainer = %CardsContainer
+@onready var _info: Label = %InfoLabel
 
 var state: Node = null
+var _cards: Dictionary = {}	# id frakcji → FactionCard
 
 func bind_state(s: Node) -> void:
 	state = s
@@ -21,25 +23,54 @@ func _ready() -> void:
 func refresh() -> void:
 	if not is_inside_tree():
 		return
-	# Niszczymy stare karty i odbudowujemy — obsluguje 0/1/2/3/4+ frakcji bez zalozen,
-	# schizmy usuwajace frakcje, oraz przyszle trait'y mogace tworzyc nowe frakcje
-	# (tribal_pluralism).
-	for child in _cards_container.get_children():
-		child.queue_free()
-	if state == null:
-		return
-	var religion: Religion = state.get_player_religion()
+	var religion: Religion = null if state == null else state.get_player_religion()
+	var factions: Array = [] if religion == null else _sort_factions_stable(religion.factions)
+	_sync_cards(factions)
+	_refresh_info(religion)
+	for i in factions.size():
+		var faction: Faction = factions[i]
+		var card: FactionCard = _cards[faction.id]
+		card.bind_faction(faction, faction == religion.dominant_faction())
+		card.set_response_state(_can_player_respond(religion, faction), religion.prestige)
+		card.set_schism_warning(SchismManager.new().will_split_next_turn(state, religion, faction))
+
+# Karta należy do frakcji, a nie do miejsca: po odpowiedzi kolejność się zmienia, a fokus zostaje na tej samej frakcji.
+func _sync_cards(factions: Array) -> void:
+	var ids := factions.map(func(faction: Faction) -> String: return faction.id)
+	for id: String in _cards.keys():
+		if id not in ids:
+			_cards_container.remove_child(_cards[id])
+			_cards[id].queue_free()
+			_cards.erase(id)
+	for i in ids.size():
+		if not _cards.has(ids[i]):
+			var card: FactionCard = FactionCardScene.instantiate()
+			_cards_container.add_child(card)
+			card.response_chosen.connect(_on_response_chosen)
+			_cards[ids[i]] = card
+		_cards_container.move_child(_cards[ids[i]], i)
+
+# Skutki odpowiedzi stoją raz nad kartami, bo podpowiedzi przycisków nie widać z klawiatury.
+func _refresh_info(religion: Religion) -> void:
+	var tense: Array = [] if religion == null else religion.factions.filter(
+		func(faction: Faction) -> bool: return SchismManager.new().get_phase(faction) >= 1)
+	_info.visible = religion != null
 	if religion == null:
 		return
-	var dominant: Faction = religion.dominant_faction()
-	var sorted_factions: Array = _sort_factions_stable(religion.factions)
-	for f: Faction in sorted_factions:
-		var card: FactionCard = FactionCardScene.instantiate()
-		_cards_container.add_child(card)
-		card.bind_faction(f, f == dominant)
-		card.set_response_state(_can_player_respond(religion, f), religion.prestige)
-		card.set_schism_warning(SchismManager.new().will_split_next_turn(state, religion, f))
-		card.response_chosen.connect(_on_response_chosen)
+	if state.is_game_over() or religion.defeated_at_turn != -1:
+		_info.text = "Twoja rozgrywka jest już zakończona."
+	elif tense.is_empty():
+		_info.text = "Odpowiedzieć możesz frakcji o napięciu od %d. Teraz panuje spokój." % int(SchismManager.PHASE1_THRESHOLD)
+	elif not _can_player_respond(religion, tense[0]):
+		_info.text = "W tej turze była już odpowiedź na żądania frakcji."
+	else:
+		_info.text = "Raz na turę, frakcji o napięciu od %d: Stłum (napięcie −%d, wpływ −%d%%), Dialoguj (napięcie −%d, doktryna o %d ku frakcji) albo Koncesja (napięcie −%d)." % [
+			int(SchismManager.PHASE1_THRESHOLD),
+			int(SchismManager.TENSION_REDUCE_STLUM), int(SchismManager.INFLUENCE_REDUCE_STLUM * 100.0),
+			int(SchismManager.TENSION_REDUCE_DIALOGUJ), int(SchismManager.AXIS_CONCESSION_DIALOGUJ),
+			int(SchismManager.TENSION_REDUCE_KONCESJA)]
+		if religion.prestige < SchismManager.KONCESJA_PRESTIGE_COST:
+			_info.text += " Na wyszarzone brakuje prestiżu."
 
 # Po zakończeniu gry lub przegranej gracz nie reaguje już na frakcje.
 func _can_player_respond(religion: Religion, faction: Faction) -> bool:
````

- [ ] **Step 4: TEST.** Oczekiwane: 105 skryptów, 1696 testów, wszystkie przechodzą, brak `SCRIPT ERROR`.

- [ ] **Step 5: Commit** (tylko pliki z listy razem z ich `.uid`): `feat(ui): czytelniejsze karty frakcji (etap 25b)`

## Chunk 3: Poprawki, prawdziwe okno i dokumentacja

### Task 5: Fokus, ochrona kliknięć i drobne poprawki

Fokus klawiatury zostaje w oknie, gdy akcja chowa swój przycisk. Po okienku potwierdzenia blokada obejmuje całą grę. Do tego tytuł i opisy panelu prowincji, × wewnątrz karty wyboru religii, kryjące tło ostrzeżeń i teksty „okno” zamiast „zakładka”.

**Files:**
- `assets/ui/manuscript_theme.tres`
- `scenes/ui/StartMenu.tscn`
- `scenes/ui/map/ProvinceDetailHeader.tscn`
- `scenes/ui/map/ProvinceDetailPanel.tscn`
- `scripts/ui/AlertBar.gd`
- `scripts/ui/DiplomacyTexts.gd`
- `scripts/ui/MainShell.gd`
- `scripts/ui/OwnActionTexts.gd`
- `scripts/ui/StartMenu.gd`
- `scripts/ui/TurnSummary.gd`
- `scripts/ui/UIConstants.gd`
- `scripts/ui/dialogs/ConfirmPopup.gd`
- `scripts/ui/dialogs/WarDecisionDialog.gd`
- `scripts/ui/faith/FaithTab.gd`
- `scripts/ui/map/MapTab.gd`
- `scripts/ui/map/ProvinceActions.gd`
- `scripts/ui/map/ProvinceDetailHeader.gd`
- `scripts/ui/map/ProvinceDetailPanel.gd`
- `scripts/ui/world/ActionPanel.gd`
- `scripts/ui/world/RelationList.gd`
- `scripts/ui/world/RelationListItem.gd`
- `scripts/ui/world/WorldTab.gd`
- `tests/engine/test_schism_manager.gd`
- `tests/ui/test_alert_bar.gd`
- `tests/ui/test_doctrine_info_parity.gd`
- `tests/ui/test_main_shell_game_over.gd`
- `tests/ui/test_map_layout.gd`
- `tests/ui/test_province_actions.gd`
- `tests/ui/test_province_detail_header.gd`
- `tests/ui/test_province_detail_panel.gd`
- `tests/ui/test_relation_list_item.gd`
- `tests/ui/test_start_menu.gd`
- `tests/ui/test_theme_contrast.gd`
- `tests/ui/test_turn_summary.gd`

- [ ] **Step 1: Testy.** Nałóż blok:

````diff
diff --git a/tests/engine/test_schism_manager.gd b/tests/engine/test_schism_manager.gd
index 0ea1e8e..0db973d 100644
--- a/tests/engine/test_schism_manager.gd
+++ b/tests/engine/test_schism_manager.gd
@@ -298,7 +298,6 @@ func test_turn_pipeline_runs_after_schism_and_child_shares_parent_color() -> voi
 	assert_true(gs.victory_progress.has(new_id))
 	assert_true(gs.defeat_progress.has(new_id))
 	assert_eq(UIConstants.religion_color(new_id), UIConstants.religion_color(rel.id))
-	assert_eq(UIConstants.religion_accent_color(new_id), UIConstants.religion_accent_color(rel.id))
 
 func test_schism_does_not_leave_stale_counter_on_skipped_faction() -> void:
 	var gs := _make_state()
diff --git a/tests/ui/test_alert_bar.gd b/tests/ui/test_alert_bar.gd
index 567ccba..df395eb 100644
--- a/tests/ui/test_alert_bar.gd
+++ b/tests/ui/test_alert_bar.gd
@@ -129,7 +129,7 @@ func test_shows_own_progress_without_warning() -> void:
 	var bar := await _bar_for(state)
 	var label: Label = bar.get_node("%OwnVictory")
 	assert_true(label.visible)
-	assert_eq(label.text, "👑 Za 5 tur wygrasz")
+	assert_eq(label.text, "👑 Wygrasz za 5 tur")
 	assert_eq(label.theme_type_variation, &"AlertLabel")
 	assert_ne(label.mouse_filter, Control.MOUSE_FILTER_IGNORE, "tooltip musi działać")
 	assert_false(bar.get_node("%RivalVictory").visible)
@@ -164,7 +164,7 @@ func test_picks_the_nearest_rival_and_the_nearest_own_victory() -> void:
 	var bar := await _bar_for(state)
 	assert_eq(bar.get_node("%RivalVictory").text,
 		"👑 Za 1 turę wygra: %s" % state.get_religion("slavic_paganism").display_name)
-	assert_eq(bar.get_node("%OwnVictory").text, "👑 Za 2 tury wygrasz")
+	assert_eq(bar.get_node("%OwnVictory").text, "👑 Wygrasz za 2 tury")
 
 func test_tooltip_lists_every_progress_with_its_rule() -> void:
 	var state := _many_counters_state()
@@ -200,7 +200,7 @@ func test_victory_progress_follows_changes_and_disappears() -> void:
 	_set_left(state, "islam", "prestige_hegemony_turns", 9)
 	bar.refresh()
 	assert_false(bar.get_node("%RivalVictory").visible)
-	assert_eq(bar.get_node("%OwnVictory").text, "👑 Za 9 tur wygrasz")
+	assert_eq(bar.get_node("%OwnVictory").text, "👑 Wygrasz za 9 tur")
 	_set_counter(state, "islam", "prestige_hegemony_turns", 0)
 	bar.refresh()
 	assert_false(bar.get_node("%OwnVictory").visible)
@@ -229,7 +229,7 @@ func test_marks_own_broken_progress() -> void:
 	var bar := await _bar_for(state)
 	var label: Label = bar.get_node("%OwnVictory")
 	assert_true(label.visible)
-	assert_eq(label.text, "👑 Może za 1 turę wygrasz")
+	assert_eq(label.text, "👑 Możesz wygrać za 1 turę")
 	assert_string_contains(label.tooltip_text, OWN_UNMET_NOTE)
 
 # Niespełniony licznik z mniejszą liczbą tur nie zasłania spełnionego zagrożenia.
@@ -249,7 +249,7 @@ func test_prefers_a_met_own_victory_over_a_nearer_unmet_one() -> void:
 	_set_left(state, "islam", "prestige_hegemony_turns", 9)
 	_set_left(state, "islam", "holy_land_turns", 1)
 	var bar := await _bar_for(state)
-	assert_eq(bar.get_node("%OwnVictory").text, "👑 Za 9 tur wygrasz")
+	assert_eq(bar.get_node("%OwnVictory").text, "👑 Wygrasz za 9 tur")
 
 # Remis tłumi napis tylko między dwoma spełnionymi.
 func test_shows_both_on_a_tie_between_met_and_unmet() -> void:
@@ -258,7 +258,7 @@ func test_shows_both_on_a_tie_between_met_and_unmet() -> void:
 	_set_left(state, "islam", "prestige_hegemony_turns", 2)
 	_set_left(state, EAST, "holy_land_turns", 2)
 	var bar := await _bar_for(state)
-	assert_eq(bar.get_node("%OwnVictory").text, "👑 Za 2 tury wygrasz")
+	assert_eq(bar.get_node("%OwnVictory").text, "👑 Wygrasz za 2 tury")
 	assert_eq(bar.get_node("%RivalVictory").text,
 		"👑 Może za 2 tury wygra: %s" % state.get_religion(EAST).display_name)
 	assert_true(bar.get_node("%RivalVictory").visible)
@@ -280,7 +280,7 @@ func test_promises_only_one_winner_on_a_tie() -> void:
 	var state := _many_counters_state()
 	_set_left(state, "slavic_paganism", "slavic_sacred_groves_turns", 2)
 	var bar := await _bar_for(state)
-	assert_eq(bar.get_node("%OwnVictory").text, "👑 Za 2 tury wygrasz")
+	assert_eq(bar.get_node("%OwnVictory").text, "👑 Wygrasz za 2 tury")
 	assert_false(bar.get_node("%RivalVictory").visible)
 	assert_string_contains(bar.get_node("%OwnVictory").tooltip_text, "wygra pierwszy z listy")
 	_set_left(state, EAST, "prestige_hegemony_turns", 2)
@@ -433,7 +433,7 @@ func test_all_alerts_fit_next_to_an_open_window() -> void:
 		state.province_graph.get_province("jerozolima").owner = EAST
 		shell.refresh()
 		await get_tree().process_frame
-		assert_eq(bar.get_node("%OwnVictory").text, "👑 Może za 19 tur wygrasz")
+		assert_eq(bar.get_node("%OwnVictory").text, "👑 Możesz wygrać za 19 tur")
 		assert_string_starts_with(bar.get_node("%RivalVictory").text, "👑 Może za 9 tur wygra: ")
 		for name_: String in ["%RivalVictory", "%OwnVictory"]:
 			assert_lte(bar.get_node(name_).get_global_rect().end.x, shell.get_node("%GameWindow").global_position.x, name_)
diff --git a/tests/ui/test_doctrine_info_parity.gd b/tests/ui/test_doctrine_info_parity.gd
index 6b9f13c..0b12a77 100644
--- a/tests/ui/test_doctrine_info_parity.gd
+++ b/tests/ui/test_doctrine_info_parity.gd
@@ -11,27 +11,13 @@ func test_trait_info_has_entries_for_all_religions_in_the_game():
 		assert_ne(info.get("name", ""), "", r.trait_id + ": missing name")
 		assert_ne(info.get("description", ""), "", r.trait_id + ": missing description")
 
-func test_religion_accent_color_returns_color_for_known_id():
-	var c := UIConstants.religion_accent_color("islam")
-	assert_typeof(c, TYPE_COLOR)
-
-func test_religion_accent_color_returns_default_for_unknown_id():
-	var c := UIConstants.religion_accent_color("nonexistent")
-	assert_eq(c, UIConstants.RELIGION_ACCENT_COLOR_DEFAULT)
-
-func test_religion_accent_colors_cover_all_historical_religions():
-	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
-	for r: Religion in religions:
-		assert_true(UIConstants.RELIGION_ACCENT_COLORS.has(r.id),
-			"RELIGION_ACCENT_COLORS missing entry for religion_id: " + r.id)
-
 func test_religion_colors_cover_all_historical_religions():
 	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
 	for r: Religion in religions:
 		assert_true(UIConstants.RELIGION_COLORS.has(r.id),
 			"RELIGION_COLORS missing entry for religion_id: " + r.id)
 
-# Parity: hex w JSON (Religion.color / accent_color) musi zgadzać się z Color w UIConstants.
+# Parity: hex w JSON (Religion.color) musi zgadzać się z Color w UIConstants.
 # Dryf między JSON a stałą = artyści zmieniają w jednym miejscu, render w drugim.
 func test_religion_colors_match_json_hex():
 	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
@@ -39,10 +25,3 @@ func test_religion_colors_match_json_hex():
 		var json_hex: String = r.color.to_lower().trim_prefix("#")
 		var const_hex: String = UIConstants.RELIGION_COLORS[r.id].to_html(false).to_lower()
 		assert_eq(const_hex, json_hex, r.id + ": RELIGION_COLORS vs JSON color mismatch")
-
-func test_religion_accent_colors_match_json_hex():
-	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
-	for r: Religion in religions:
-		var json_hex: String = r.accent_color.to_lower().trim_prefix("#")
-		var const_hex: String = UIConstants.RELIGION_ACCENT_COLORS[r.id].to_html(false).to_lower()
-		assert_eq(const_hex, json_hex, r.id + ": RELIGION_ACCENT_COLORS vs JSON accent_color mismatch")
diff --git a/tests/ui/test_main_shell_game_over.gd b/tests/ui/test_main_shell_game_over.gd
index 0621267..cbee142 100644
--- a/tests/ui/test_main_shell_game_over.gd
+++ b/tests/ui/test_main_shell_game_over.gd
@@ -162,7 +162,9 @@ func test_dialog_is_keyboard_usable_and_closing_it_unlocks_the_shell():
 	await _key(viewport, KEY_ENTER)
 	await _settle()
 	assert_eq(shell.get_active_game_over_dialog_count(), 0)
-	assert_null(viewport.gui_get_focus_owner(), "kolejny Enter nie może od razu zakończyć tury")
+	assert_eq(viewport.gui_get_focus_owner(), shell.get_node("%MapTab").get_node("%MapView"))
+	await _key(viewport, KEY_ENTER)
+	assert_eq(gs.current_turn, 1, "kolejny Enter nie może od razu zakończyć tury")
 	_end_turn_button(shell).grab_focus()
 	await _key(viewport, KEY_ENTER)
 	assert_eq(gs.current_turn, 2)
diff --git a/tests/ui/test_map_layout.gd b/tests/ui/test_map_layout.gd
index 90721e8..433920d 100644
--- a/tests/ui/test_map_layout.gd
+++ b/tests/ui/test_map_layout.gd
@@ -605,3 +605,118 @@ func test_going_to_diplomacy_keeps_the_province_in_sight() -> void:
 	await _settle()
 	assert_eq(_map.shown_religion, "eastern_christianity")
 	assert_true(_map.free_room().has_point(_town("tracja") - _map.global_position), "mapa nie idzie najpierw do islamu")
+
+# Otwarta prowincja jest dla klawiatury tym samym, co otwarte okno: z paska wchodzi się od razu na jej ×.
+func test_tab_goes_from_the_bar_to_the_open_province() -> void:
+	var shell := await _shell(Vector2i(1280, 720))
+	var end_turn: Button = shell.get_node("%Header").get_node("%EndTurnButton")
+	_tab.open_province("aleksandria")
+	await _settle()
+	assert_eq(_panel.get_node("%TitleLabel").text, "Aleksandria")
+	end_turn.grab_focus()
+	assert_eq(_key(KEY_TAB), _tab.close_button())
+	assert_eq(_key(KEY_TAB, true), end_turn)
+	_tab.close_panel()
+	assert_ne(end_turn.find_next_valid_focus(), _tab.close_button())
+
+# Przycisk, który był wciśnięty, znika razem z decyzją; fokus zostaje w tym samym oknie.
+func test_the_focus_stays_in_the_window_after_a_decision() -> void:
+	var shell := await _shell(Vector2i(1280, 720))
+	_tab.open_province("aleksandria")
+	await _settle()
+	_tab.emit_signal("province_defended")
+	await InputGuard.wait_out(shell)
+	assert_true(_tab.close_button().has_focus())
+	var state: Node = _tab.state
+	state.pending_ideas.append(DoctrineManager.new().generate_idea(state.player_religion_id, "islam", state))
+	state.advance_turn()
+	shell.set_current_tab("faith")
+	shell.refresh()
+	var faith: FaithTab = shell.get_node("%FaithTab")
+	var card: Node = faith.get_node("%IdeaInbox").get_node("%Cards").get_child(0)
+	card.get_node("%RejectButton").grab_focus()
+	_key(KEY_ENTER)
+	assert_true(state.pending_ideas.is_empty(), "Enter odrzucił ideę")
+	await InputGuard.wait_out(shell)
+	assert_true(faith.get_node("%ScholarsButton").has_focus(true), "z widoczną ramką")
+
+func test_the_keyboard_stays_in_the_window_when_an_action_hides_its_button() -> void:
+	var shell := await _shell(Vector2i(1280, 720))
+	var state: Node = _tab.state
+	var close: Button = shell.get_node("%WindowCloseButton")
+	state.get_player_religion().factions[0].tension = 45.0
+	shell.set_current_tab("factions")
+	shell.refresh()
+	await _settle()
+	shell.get_node("%FactionsTab").find_child("SuppressButton", true, false).grab_focus()
+	_key(KEY_ENTER)
+	await _settle()
+	assert_eq(state.get_player_religion().factions[0].tension, 30.0)
+	assert_true(close.has_focus(true))
+	var rel: RelationState = DiplomacyManager.new().get_or_create_relation(state, state.player_religion_id, "western_christianity")
+	rel.theological_trust = 80.0
+	rel.military_tension = 0.0
+	shell.set_current_tab("world")
+	shell.get_node("%WorldTab").preselect_religion("western_christianity")
+	await _settle()
+	var alliance: Button = shell.get_node("%WorldTab").get_node("%ActionPanel").get_node("%AllianceButton")
+	assert_false(alliance.disabled)
+	alliance.grab_focus()
+	_key(KEY_ENTER)
+	await _settle()
+	assert_true(rel.alliance_active)
+	assert_true(close.has_focus(true))
+	var war := War.new()
+	war.attacker_id = "islam"
+	war.defender_id = state.player_religion_id
+	war.state = "BATTLING"
+	state.active_wars.append(war)
+	state.get_player_religion().prestige = 100
+	shell.refresh()
+	await _settle()
+	var council: Button = shell.get_node("%WorldTab").get_node("%ConflictSection").find_children("*", "Button", true, false)[0]
+	assert_string_starts_with(council.text, "Sobór Pokojowy")
+	council.grab_focus()
+	_key(KEY_ENTER)
+	await _settle()
+	assert_true(state.active_wars.size() == 1 and close.has_focus(true), "wojna trwa, a wiersz jest nowy")
+
+func test_a_confirmation_by_key_brings_back_the_focus_ring() -> void:
+	var shell := await _shell(Vector2i(1280, 720))
+	shell.set_current_tab("world")
+	await _settle()
+	var panel: ActionPanel = shell.get_node("%WorldTab").get_node("%ActionPanel")
+	panel.get_node("%InterdictButton").grab_focus()
+	panel.get_node("%InterdictButton").pressed.emit()	# otwarte myszą
+	var popup: ConfirmPopup = panel.get_node("%ConfirmDialog")
+	var escape := InputEventKey.new()
+	escape.keycode = KEY_ESCAPE
+	escape.pressed = true
+	popup.push_input(escape)
+	assert_false(popup.visible)
+	await InputGuard.wait_out(shell)
+	assert_true(panel.get_node("%InterdictButton").has_focus(true))
+
+# Okienko leży nad całą grą, więc po nim blokada obejmuje wszystko, nie tylko przyciski akcji.
+func test_nothing_takes_the_second_click_after_a_confirmation() -> void:
+	var shell := await _shell(Vector2i(1280, 720))
+	shell.set_current_tab("world")
+	await _settle()
+	var panel: ActionPanel = shell.get_node("%WorldTab").get_node("%ActionPanel")
+	for button: String in ["get_ok_button", "get_cancel_button"]:
+		panel.get_node("%InterdictButton").pressed.emit()
+		var popup: ConfirmPopup = panel.get_node("%ConfirmDialog")
+		popup.call(button).pressed.emit()
+		InputGuard.hold(shell)
+		var target := panel.target_id
+		var item: Control = shell.get_node("%WorldTab").get_node("%RelationList").get_child(3)
+		assert_ne(item.religion.id, target)
+		await _click(item.get_global_rect().get_center())
+		assert_eq(panel.target_id, target, button)
+		await InputGuard.wait_out(shell)
+		InputGuard.expire(panel)
+		await _click(item.get_global_rect().get_center())
+		assert_ne(panel.target_id, target, "po blokadzie klik działa")
+		shell.get_node("%WorldTab").preselect_religion(target)
+		_tab.state.get_player_religion().last_interdicts.clear()
+		panel.refresh()
diff --git a/tests/ui/test_province_actions.gd b/tests/ui/test_province_actions.gd
index b6352e8..6b739cc 100644
--- a/tests/ui/test_province_actions.gd
+++ b/tests/ui/test_province_actions.gd
@@ -92,6 +92,16 @@ func test_preach_button_sends_and_shows_the_mission():
 	assert_true(btn.disabled)
 	assert_string_contains(pa.get_node("%PreachInfoLabel").text, "jeszcze przez 6 tur")
 
+func test_effects_stand_above_the_button_and_reasons_below() -> void:
+	var state := _make_state()
+	add_child_autofree(state)
+	for foreign: String in ["lewant", "rzym"]:	# z granicą i bez niej
+		var pa := await _instance(state, foreign)
+		var button: Button = pa.get_node("%PreachButton")
+		for i in 2:	# odświeżenie nie przestawia ich na przemian
+			pa.refresh()
+			assert_eq(pa.get_node("%PreachInfoLabel").get_index() - button.get_index(), 1 if button.disabled else -1, foreign)
+
 func test_preach_button_explains_every_refusal():
 	var state := _make_state()
 	add_child_autofree(state)
diff --git a/tests/ui/test_province_detail_header.gd b/tests/ui/test_province_detail_header.gd
index ff074f4..9901dae 100644
--- a/tests/ui/test_province_detail_header.gd
+++ b/tests/ui/test_province_detail_header.gd
@@ -17,12 +17,6 @@ func _instance(state: Node, province_id: String) -> ProvinceDetailHeader:
 	h.bind(state, province_id)
 	return h
 
-func test_header_renders_province_name():
-	var state := _make_state()
-	add_child_autofree(state)
-	var h := await _instance(state, "mekka")
-	assert_eq(h.get_node("%NameLabel").text, "Mekka")
-
 func test_header_renders_owner_religion():
 	var state := _make_state()
 	add_child_autofree(state)
@@ -44,17 +38,18 @@ func test_header_hides_holy_site_badge_when_false():
 	var h := await _instance(state, "lewant")
 	assert_false(h.get_node("%HolySiteLabel").visible)
 
+# Wiersze opisują się słowami: symbole miały różne style i szerokości.
 func test_header_renders_terrain():
 	var state := _make_state()
 	add_child_autofree(state)
 	var h := await _instance(state, "mekka")  # terrain=desert
-	assert_string_contains(h.get_node("%TerrainLabel").text, "pustynia")
+	assert_eq(h.get_node("%TerrainLabel").text, "Teren: pustynia")
 
 func test_header_renders_population():
 	var state := _make_state()
 	add_child_autofree(state)
 	var h := await _instance(state, "mekka")  # population=200
-	assert_eq(h.get_node("%PopulationLabel").text, "👥 200")
+	assert_eq(h.get_node("%PopulationLabel").text, "Wierni: 200")
 
 func test_header_shows_no_gold_or_food():
 	var state := _make_state()
diff --git a/tests/ui/test_province_detail_panel.gd b/tests/ui/test_province_detail_panel.gd
index 9944c75..0afebd0 100644
--- a/tests/ui/test_province_detail_panel.gd
+++ b/tests/ui/test_province_detail_panel.gd
@@ -70,7 +70,7 @@ func test_panel_relays_missionaries_sent_signal():
 	actions.emit_signal("missionaries_sent", "eastern_christianity")
 	assert_signal_emitted_with_parameters(p, "missionaries_sent", ["eastern_christianity"])
 
-# Własna prowincja nie ma akcji, więc sam nagłówek „Dostępne akcje:” wisiałby nad pustką.
+# Własna prowincja nie ma akcji, więc sam nagłówek „Akcje:” wisiałby nad pustką.
 func test_actions_heading_hidden_for_own_province():
 	var state := _make_state()
 	add_child_autofree(state)
diff --git a/tests/ui/test_relation_list_item.gd b/tests/ui/test_relation_list_item.gd
index 28cfe95..1e62ab7 100644
--- a/tests/ui/test_relation_list_item.gd
+++ b/tests/ui/test_relation_list_item.gd
@@ -22,6 +22,12 @@ func test_shows_a_short_name_with_the_full_one_in_the_tooltip() -> void:
 	item.set_data(_religion("schism_1", "Sufici (Schizma)", "☪"), "")
 	assert_eq(item.text, "☪ Sufici (Schizma)")
 	assert_eq(item.tooltip_text, "Sufici (Schizma)")
+	var rel := RelationState.new()
+	rel.theological_trust = 15.5
+	rel.economic_cooperation = 20.0
+	rel.military_tension = 85.0
+	item.set_data(_religion("schism_1", "Sufici (Schizma)", "☪"), "", rel)
+	assert_string_ends_with(item.tooltip_text, "\nZaufanie 15.5, gospodarka 20, napięcie 85")
 
 func test_click_reports_the_religion_and_never_unselects() -> void:
 	var item := _instance()
diff --git a/tests/ui/test_start_menu.gd b/tests/ui/test_start_menu.gd
index 35a9571..bb621b8 100644
--- a/tests/ui/test_start_menu.gd
+++ b/tests/ui/test_start_menu.gd
@@ -56,7 +56,7 @@ func test_the_map_shows_7_playable_religions_and_no_card() -> void:
 	var m := await _instance_menu()
 	assert_eq(_map(m).area_ids().size(), 7)
 	assert_false(_card(m).visible)
-	assert_false(m.get_node("%CloseButton").visible)
+	assert_false(m.get_node("%CloseButton").is_visible_in_tree())
 
 func test_people_move_from_the_start() -> void:
 	var m := await _instance_menu()
@@ -172,7 +172,7 @@ func test_the_card_closes_with_escape_button_and_sea() -> void:
 		assert_true(_card(m).visible)
 		ways[way].call()
 		assert_false(_card(m).visible, way)
-		assert_false(m.get_node("%CloseButton").visible, way)
+		assert_false(m.get_node("%CloseButton").is_visible_in_tree(), way)
 		assert_eq(_map(m).selected_id, "", way)
 		assert_eq(_map(m).covered_right, 0.0, way)
 		assert_eq(m.get_viewport().gui_get_focus_owner(), _map(m), way)
@@ -230,3 +230,10 @@ func test_new_game_starts_with_historical_relations() -> void:
 	m._start_game("islam")
 	assert_eq(GameState.player_religion_id, "islam")
 	assert_eq(DiplomacyManager.new().get_or_create_relation(GameState, "islam", "zoroastrianism").military_tension, 80.0)
+
+func test_the_close_button_lies_inside_the_card() -> void:
+	var m := await _instance_menu()
+	_map(m)._select("western_christianity")
+	await get_tree().process_frame
+	await get_tree().process_frame
+	assert_true(m.get_node("%Card").get_global_rect().encloses(m.get_node("%CloseButton").get_global_rect()))
diff --git a/tests/ui/test_theme_contrast.gd b/tests/ui/test_theme_contrast.gd
index fc4098c..ab75283 100644
--- a/tests/ui/test_theme_contrast.gd
+++ b/tests/ui/test_theme_contrast.gd
@@ -50,6 +50,10 @@ func test_war_count_is_readable_on_the_top_bar() -> void:
 	for color: Color in [UIConstants.COLOR_WARS_ACTIVE, UIConstants.COLOR_WARS_IDLE]:
 		_check("skóra", "liczba wojen", color, ground, TEXT)
 
+func test_labels_over_the_map_do_not_let_it_through() -> void:
+	for type: String in ["AlertButton", "AlertLabel"]:
+		assert_eq(THEMES["pergamin"].get_stylebox("normal", type).bg_color.a, 1.0, type)
+
 func test_forecast_colors_are_readable_in_the_window() -> void:
 	for color: Color in [UIConstants.COLOR_AXIS_CHANGE, UIConstants.COLOR_CALMER]:
 		_check("pergamin", "prognoza", color, UIConstants.COLOR_WINDOW, TEXT)
diff --git a/tests/ui/test_turn_summary.gd b/tests/ui/test_turn_summary.gd
index b08ba1b..f1bb739 100644
--- a/tests/ui/test_turn_summary.gd
+++ b/tests/ui/test_turn_summary.gd
@@ -438,7 +438,7 @@ func test_interdict_against_the_player_is_reported_with_its_supporters() -> void
 	assert_true(dm.proclaim_interdict(state, WEST, EAST))
 	var summary := TurnSummary.build(state)
 	assert_eq(summary["own"], [
-		"Interdykt przeciw Tobie, autor: %s. Szczegóły w zakładce Świat." % state.get_religion(WEST).display_name,
+		"Interdykt przeciw Tobie, autor: %s. Szczegóły w oknie Świat." % state.get_religion(WEST).display_name,
 		"Do potępienia Twojej religii dołącza: %s." % state.get_religion(SLAVS).display_name] as Array[String])
 	state.turn_events.clear()
 	dm.get_or_create_relation(state, SLAVS, "islam").military_tension = 60.0
````

- [ ] **Step 2: Uruchom zmienione testy i zobacz, że padają.** `test_relation_list_item.gd` się nie parsuje, a padają m.in. `test_nothing_takes_the_second_click_after_a_confirmation` i `test_the_keyboard_stays_in_the_window_when_an_action_hides_its_button`.

- [ ] **Step 3: Kod.** Nałóż blok, potem uruchom `godot --headless --path . --import`:

````diff
diff --git a/assets/ui/manuscript_theme.tres b/assets/ui/manuscript_theme.tres
index 3b8db7b..034d975 100644
--- a/assets/ui/manuscript_theme.tres
+++ b/assets/ui/manuscript_theme.tres
@@ -270,7 +270,7 @@ corner_radius_bottom_left = 3
 corner_radius_bottom_right = 3
 
 [sub_resource type="StyleBoxFlat" id="chip_plain"]
-bg_color = Color(0.92549, 0.86275, 0.71373, 0.85)
+bg_color = Color(0.92549, 0.86275, 0.71373, 1)
 border_color = Color(0.41961, 0.29020, 0.14902, 1)
 border_width_left = 0
 border_width_top = 0
diff --git a/scenes/ui/StartMenu.tscn b/scenes/ui/StartMenu.tscn
index ef8560f..572ac39 100644
--- a/scenes/ui/StartMenu.tscn
+++ b/scenes/ui/StartMenu.tscn
@@ -54,16 +54,10 @@ anchor_right = 1.0
 anchor_bottom = 1.0
 offset_left = -330.0
 
-[node name="CloseButton" type="Button" parent="VBox/MapArea"]
+[node name="CloseButton" type="Button" parent="VBox/MapArea/Card/VBox/Title"]
 unique_name_in_owner = true
-visible = false
-layout_mode = 1
-anchor_left = 1.0
-anchor_right = 1.0
-offset_left = -376.0
-offset_top = 8.0
-offset_right = -336.0
-offset_bottom = 48.0
+custom_minimum_size = Vector2(36, 32)
+size_flags_vertical = 0
 tooltip_text = "Zamknij kartę (Esc)"
 text = "×"
 theme_override_font_sizes/font_size = 22
diff --git a/scenes/ui/map/ProvinceDetailHeader.tscn b/scenes/ui/map/ProvinceDetailHeader.tscn
index 2aace58..c3c8b89 100644
--- a/scenes/ui/map/ProvinceDetailHeader.tscn
+++ b/scenes/ui/map/ProvinceDetailHeader.tscn
@@ -7,35 +7,14 @@ script = ExtResource("1")
 
 [node name="TopRow" type="VBoxContainer" parent="."]
 
-[node name="NameLabel" type="Label" parent="TopRow"]
-autowrap_mode = 3
-theme_type_variation = &"Heading"
-unique_name_in_owner = true
-text = ""
-
-[node name="Separator1" type="Label" parent="TopRow"]
-autowrap_mode = 3
-text = " · "
-visible = false
-
 [node name="OwnerLabel" type="Label" parent="TopRow"]
 autowrap_mode = 3
 unique_name_in_owner = true
 
-[node name="Separator2" type="Label" parent="TopRow"]
-autowrap_mode = 3
-text = " · "
-visible = false
-
 [node name="TerrainLabel" type="Label" parent="TopRow"]
 autowrap_mode = 3
 unique_name_in_owner = true
 
-[node name="Separator3" type="Label" parent="TopRow"]
-autowrap_mode = 3
-text = " · "
-visible = false
-
 [node name="HolySiteLabel" type="Label" parent="TopRow"]
 autowrap_mode = 3
 unique_name_in_owner = true
diff --git a/scenes/ui/map/ProvinceDetailPanel.tscn b/scenes/ui/map/ProvinceDetailPanel.tscn
index ce04431..674893f 100644
--- a/scenes/ui/map/ProvinceDetailPanel.tscn
+++ b/scenes/ui/map/ProvinceDetailPanel.tscn
@@ -16,9 +16,11 @@ script = ExtResource("1")
 [node name="TitleRow" type="HBoxContainer" parent="Frame"]
 
 [node name="TitleLabel" type="Label" parent="Frame/TitleRow"]
+unique_name_in_owner = true
 size_flags_horizontal = 3
-theme_type_variation = &"Caption"
-text = "Prowincja"
+autowrap_mode = 3
+theme_type_variation = &"Heading"
+theme_override_font_sizes/font_size = 26
 
 [node name="Scroll" type="ScrollContainer" parent="Frame"]
 unique_name_in_owner = true
@@ -61,7 +63,7 @@ unique_name_in_owner = true
 
 [node name="ActionsTitle" type="Label" parent="Frame/Scroll/Gutter/VBox"]
 unique_name_in_owner = true
-text = "Dostępne akcje:"
+text = "Akcje:"
 
 [node name="Actions" parent="Frame/Scroll/Gutter/VBox" instance=ExtResource("4")]
 unique_name_in_owner = true
diff --git a/scripts/ui/AlertBar.gd b/scripts/ui/AlertBar.gd
index 8c12faa..6ad941c 100644
--- a/scripts/ui/AlertBar.gd
+++ b/scripts/ui/AlertBar.gd
@@ -121,7 +121,7 @@ func _refresh_victory_progress(player: Religion) -> void:
 			UIConstants.turns_text(rival["turns_left"]), state.get_religion(rival["religion_id"]).display_name]
 	_own_victory.visible = not own.is_empty()
 	if not own.is_empty():
-		_own_victory.text = "👑 %s %s wygrasz" % [_countdown_prefix(own), UIConstants.turns_text(own["turns_left"])]
+		_own_victory.text = "👑 %s za %s" % ["Wygrasz" if own["condition_met"] else "Możesz wygrać", UIConstants.turns_text(own["turns_left"])]
 	var tooltip := _victory_tooltip(entries, player)
 	_rival_victory.tooltip_text = tooltip
 	_own_victory.tooltip_text = tooltip
diff --git a/scripts/ui/DiplomacyTexts.gd b/scripts/ui/DiplomacyTexts.gd
index f478738..83c81f0 100644
--- a/scripts/ui/DiplomacyTexts.gd
+++ b/scripts/ui/DiplomacyTexts.gd
@@ -1,7 +1,7 @@
 class_name DiplomacyTexts
 extends RefCounted
 
-# Teksty bramek z DiplomacyManager; wspólne dla zakładki Świat i panelu prowincji.
+# Teksty bramek z DiplomacyManager; wspólne dla okna Świat i panelu prowincji.
 # Pierwszą religią jest gracz (wyjątek: `suzerainty`, gdzie kolejność to klient, patron). "" = akcja dostępna, a NPC się zgodzi.
 
 const UNAVAILABLE: String = "Niedostępne."
diff --git a/scripts/ui/MainShell.gd b/scripts/ui/MainShell.gd
index ba7f309..738106c 100644
--- a/scripts/ui/MainShell.gd
+++ b/scripts/ui/MainShell.gd
@@ -4,7 +4,7 @@ extends Control
 const GameOverDialogScene := preload("res://scenes/ui/dialogs/GameOverDialog.tscn")
 const WarDecisionDialogScene := preload("res://scenes/ui/dialogs/WarDecisionDialog.tscn")
 const TurnSummaryDialogScene := preload("res://scenes/ui/dialogs/TurnSummaryDialog.tscn")
-# Po decyzji pod kursorem ląduje następne okienko albo przycisk zakładki, a po turze
+# Po decyzji pod kursorem ląduje następne okienko albo przycisk okna, a po turze
 # okienko dostaje fokus, więc drugie kliknięcie ani drugi Enter nie mogą w nie trafić.
 const DECISION_CLOSE_GUARD_SEC: float = 0.4
 # Okno zajmuje około połowy ekranu; na szerokim nie rośnie bez końca, żeby wiersze dało się czytać.
@@ -39,6 +39,7 @@ var _click_blocker: Control = null
 var _refocus_end_turn: bool = false
 var _focus_after_guard: Control = null	# dokąd wraca fokus po przejściu do okna albo prowincji
 var _focus_ring: bool = false	# przed przejściem ramka fokusu była widoczna, czyli gracz używa klawiatury
+var _keyboard_used: bool = false	# ostatnio wciśnięto klawisz, a nie przycisk myszy
 
 func _ready() -> void:
 	_tab_bar.tab_changed.connect(_on_tab_changed)
@@ -47,9 +48,10 @@ func _ready() -> void:
 	_alert_bar.religion_requested.connect(_on_navigate_to_diplomacy)
 	_alert_bar.province_requested.connect(func(id: String) -> void:
 		_go_to(_map_tab.open_province.bind(id), _alert_bar.get_node("%ThreatAlert")))
-	_map_tab.province_opened.connect(func() -> void: set_current_tab(UITabBar.MAP))
-	_map_tab.province_closed.connect(_place_alerts)
+	_map_tab.province_opened.connect(_on_province_opened)
+	_map_tab.province_closed.connect(_on_province_closed)
 	_map_tab.religion_picked.connect(func(id: String) -> void: _world_tab.preselect_religion(id))
+	_world_tab.confirm_closed.connect(_on_confirm_closed)
 	_world_tab.religion_shown.connect(_on_religion_shown)
 	_top_bar.resized.connect(_place)
 	resized.connect(_place)
@@ -57,11 +59,11 @@ func _ready() -> void:
 	_map_tab.navigate_to_diplomacy.connect(_on_navigate_to_diplomacy)
 	_map_tab.state_changed.connect(_on_world_state_changed)
 	# Po reakcji przyciski przeskakują, a obok płatnych leży darmowe Ignoruj.
-	_map_tab.province_defended.connect(_block_input_briefly)
+	_map_tab.province_defended.connect(func() -> void: _block_input_to(_map_tab.close_button()))
 	_header.turn_ended.connect(_on_turn_ended)
 	_faith_tab.state_changed.connect(_on_world_state_changed)
 	# Pod kursorem ląduje następna idea, a decyzji nie da się cofnąć.
-	_faith_tab.idea_decided.connect(_block_input_briefly)
+	_faith_tab.idea_decided.connect(func() -> void: _block_input_to(_faith_tab.page_button()))
 	_faith_tab.tab_requested.connect(func(id: String) -> void:
 		_go_to(set_current_tab.bind(id), _window_close if id != UITabBar.MAP else _tab_bar.get_node("%FaithButton")))
 	_factions_tab.state_changed.connect(_on_world_state_changed)
@@ -290,6 +292,7 @@ func _close_game_over_dialog() -> void:
 func _on_dialog_closed() -> void:
 	_close_game_over_dialog()
 	_update_keyboard_lock()
+	_map_tab.focus_map()	# nie na przycisku: kolejny Enter nie może niczego uruchomić
 
 # Test helpers — publiczne by testy mogły inspekcjonować stan modalu.
 
@@ -325,7 +328,10 @@ func _on_religion_shown(religion_id: String) -> void:
 
 # Wołane po każdej zmianie okna i stanu „Zakończ turę”.
 func _wire_keyboard() -> void:
-	_header.wire_keyboard(_tab_bar.buttons(), _window_close if _window.visible else null)
+	var close: Button = _window_close if _window.visible else null
+	if _map_tab.has_open_province():
+		close = _map_tab.close_button()
+	_header.wire_keyboard(_tab_bar.buttons(), close)
 
 # ---------- układ: mapa pod spodem, pasek u góry, okno z prawej ----------
 
@@ -358,6 +364,11 @@ func _close_window() -> void:
 	if closed != UITabBar.MAP and focus_lost:
 		_tab_bar.focus_tab(closed, not ring)
 
+# Tylko do ramki fokusu: przycisk, który był wciśnięty, zwykle już nie istnieje, gdy trzeba ją odtworzyć.
+func _input(event: InputEvent) -> void:
+	if (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed():
+		_keyboard_used = event is InputEventKey
+
 # Pod okienkiem i w czasie blokady fokus jest wyłączony; wtedy Esc nie należy do okna.
 func _unhandled_key_input(event: InputEvent) -> void:
 	if event.is_action_pressed("ui_cancel") and _window.visible \
@@ -375,6 +386,19 @@ func _on_turn_ended() -> void:
 
 func _on_world_state_changed() -> void:
 	refresh()
+	_keep_focus_in_window.call_deferred()	# po odświeżeniu samego okna, które może schować wciśnięty przycisk
+
+# Akcja schowała swój przycisk: klawiatura zostaje w oknie, zamiast wrócić na mapę.
+func _keep_focus_in_window() -> void:
+	if _keyboard_used and _window.visible and _click_blocker == null and _active_dialog == null \
+			and get_viewport().gui_get_focus_owner() == null \
+			and _window_close.get_focus_mode_with_override() != Control.FOCUS_NONE:
+		_window_close.grab_focus()
+
+func _on_confirm_closed(by_key: bool) -> void:
+	_keyboard_used = by_key
+	var focused := get_viewport().gui_get_focus_owner()	# może już należeć do okienka, które otworzyła sama akcja
+	_block_input_to(focused if focused != null and _window.is_ancestor_of(focused) else _window_close)
 
 func _on_navigate_to_diplomacy(religion_id: String) -> void:
 	_go_to(func() -> void:
@@ -389,5 +413,19 @@ func _go_to(open: Callable, focus: Control) -> void:
 	_focus_after_guard = focus
 	_block_input_briefly()
 
+# Kliknięty przycisk właśnie zniknął albo zmienił treść, więc fokus wraca na bezpieczny przycisk obok.
+func _block_input_to(focus: Control) -> void:
+	_focus_ring = _keyboard_used
+	_focus_after_guard = focus
+	_block_input_briefly()
+
+func _on_province_opened() -> void:
+	set_current_tab(UITabBar.MAP)
+	_wire_keyboard()
+
+func _on_province_closed() -> void:
+	_wire_keyboard()
+	_place_alerts()
+
 func set_current_tab(tab_id: String) -> void:
 	_tab_bar.set_current_tab(tab_id)
diff --git a/scripts/ui/OwnActionTexts.gd b/scripts/ui/OwnActionTexts.gd
index deb5ce6..15e01e5 100644
--- a/scripts/ui/OwnActionTexts.gd
+++ b/scripts/ui/OwnActionTexts.gd
@@ -85,7 +85,7 @@ static func _ready_text(state: Node, religion: Religion) -> String:
 		OwnActionManager.IMPERIAL_COUNCIL:
 			return "Gotowa. Wybierz niżej kierunek na jednej z osi."
 		OwnActionManager.PAPAL_LEGATE:
-			return "Gotowa. Wybierz religię w zakładce Świat."
+			return "Gotowa. Wybierz religię w oknie Świat."
 		OwnActionManager.SACRED_FIRE:
 			return "Gotowa. Wybierz swoją prowincję na mapie."
 		OwnActionManager.DESERT_FATHER:
diff --git a/scripts/ui/StartMenu.gd b/scripts/ui/StartMenu.gd
index 5ed6637..c2b2a2c 100644
--- a/scripts/ui/StartMenu.gd
+++ b/scripts/ui/StartMenu.gd
@@ -35,7 +35,6 @@ func _load_playable(graph: ProvinceGraph) -> Array[Religion]:
 func _on_religion_selected(religion_id: String) -> void:
 	var by_keyboard := get_viewport().gui_get_focus_owner() is Button
 	_card.show_religion(_preview.get_religion(religion_id), _preview)
-	_close_button.visible = true
 	_map.covered_right = _card.size.x
 	_map.reveal(religion_id)
 	if by_keyboard:
@@ -44,7 +43,6 @@ func _on_religion_selected(religion_id: String) -> void:
 
 func close_card() -> void:
 	_card.clear()
-	_close_button.visible = false
 	_map.covered_right = 0.0
 	_map.set_selected_id("")
 	_map.grab_focus()
diff --git a/scripts/ui/TurnSummary.gd b/scripts/ui/TurnSummary.gd
index 327255c..ce77ed6 100644
--- a/scripts/ui/TurnSummary.gd
+++ b/scripts/ui/TurnSummary.gd
@@ -87,7 +87,7 @@ static func _text_to_player(event: Dictionary, state: Node) -> String:
 		"preachers_sent": return "Obcy kaznodzieje na Twojej ziemi: %s (wysyła: %s)." % [province, other]
 		"preachers_suppressed": return "Twoi kaznodzieje wypędzeni: %s (właściciel: %s)." % [province, other]
 		"scholar_returned", "scholar_fruitless": return _scholar_text(event, other)
-		"interdict": return "Interdykt przeciw Tobie, autor: %s. Szczegóły w zakładce Świat." % other
+		"interdict": return "Interdykt przeciw Tobie, autor: %s. Szczegóły w oknie Świat." % other
 		"condemnation_joined": return "Do potępienia Twojej religii dołącza: %s." % other
 		"alliance_made": return "Zawierasz sojusz: %s." % other
 		"alliance_broken": return "Sojusz z Tobą zrywa: %s." % other
@@ -136,7 +136,7 @@ static func _recapture_hint(state: Node) -> String:
 
 static func _scholar_text(event: Dictionary, target: String) -> String:
 	if event["kind"] == "scholar_returned":
-		return "Uczeni wrócili z ideą: %s. Decyzja czeka w zakładce Wiara." % target
+		return "Uczeni wrócili z ideą: %s. Decyzja czeka w oknie Wiara." % target
 	return "Uczeni wrócili bez idei: %s." % target
 
 static func _world_text(event: Dictionary, state: Node) -> String:
diff --git a/scripts/ui/UIConstants.gd b/scripts/ui/UIConstants.gd
index 82c2815..fa6269d 100644
--- a/scripts/ui/UIConstants.gd
+++ b/scripts/ui/UIConstants.gd
@@ -57,32 +57,6 @@ static func religion_color(religion_id: String) -> Color:
 	# Schizma dziedziczy kolor rodzica.
 	return RELIGION_COLORS.get(base_religion(religion_id), RELIGION_COLOR_DEFAULT)
 
-# Kolory akcentu religii (per spec 06 sekcja 3 — outline radaru, obrysy, akcenty)
-const RELIGION_ACCENT_COLORS: Dictionary = {
-	"islam": Color("5aaa5a"),
-	"western_christianity": Color("83b8e3"),
-	"eastern_christianity": Color("d59ac7"),
-	"judaism": Color("bbaa00"),
-	"zoroastrianism": Color("cc7a1a"),
-	"coptic_christianity": Color("4aaa6a"),
-	"manichaeism": Color("cc55cc"),
-	"arabian_paganism": Color("dd9922"),
-	"hinduism": Color("ee5533"),
-	"buddhism": Color("33bbcc"),
-	"germanic_paganism": Color("88cc44"),
-	"slavic_paganism": Color("55bb88"),
-}
-const RELIGION_ACCENT_COLOR_DEFAULT: Color = Color(0.7, 0.7, 0.7)
-
-static func religion_accent_color(religion_id: String) -> Color:
-	if RELIGION_ACCENT_COLORS.has(religion_id):
-		return RELIGION_ACCENT_COLORS[religion_id]
-	for key: String in RELIGION_ACCENT_COLORS:
-		if religion_id.begins_with(key + "_"):
-			return RELIGION_ACCENT_COLORS[key]
-	return RELIGION_ACCENT_COLOR_DEFAULT
-
-# Cechy religii w grze (spec 23, etap 8a). Liczby pochodzą z TraitManager.
 # Nazwy na przyciski, na których pełna się nie mieści; religia ze schizmy ma tylko pełną.
 const SHORT_NAMES: Dictionary = {
 	"western_christianity": "Zachód",
@@ -95,6 +69,7 @@ const SHORT_NAMES: Dictionary = {
 static func short_name(religion: Religion) -> String:
 	return SHORT_NAMES.get(religion.id, religion.display_name)
 
+# Cechy religii w grze (spec 23, etap 8a). Liczby pochodzą z TraitManager.
 const TRAIT_INFO: Dictionary = {
 	TraitManager.UMMA: {
 		"name": "Umma",
diff --git a/scripts/ui/dialogs/ConfirmPopup.gd b/scripts/ui/dialogs/ConfirmPopup.gd
index e6db3f1..9cc244c 100644
--- a/scripts/ui/dialogs/ConfirmPopup.gd
+++ b/scripts/ui/dialogs/ConfirmPopup.gd
@@ -10,6 +10,8 @@ var dialog_text: String:
 	get: return _body.text
 	set(value): _body.text = value
 
+var closed_by_key: bool = false	# okienko ma własne wejście, więc gra sama nie wie, czym je zamknięto
+
 @onready var _body: Label = %BodyLabel
 @onready var _ok: Button = %OkButton
 @onready var _cancel: Button = %CancelButton
@@ -40,6 +42,8 @@ func _close(result: String) -> void:
 	emit_signal(result)
 
 func _input(event: InputEvent) -> void:
+	if (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed():
+		closed_by_key = event is InputEventKey
 	if visible and event.is_action_pressed("ui_cancel"):
 		set_input_as_handled()
 		_close("canceled")
diff --git a/scripts/ui/dialogs/WarDecisionDialog.gd b/scripts/ui/dialogs/WarDecisionDialog.gd
index 2929b86..3e4654f 100644
--- a/scripts/ui/dialogs/WarDecisionDialog.gd
+++ b/scripts/ui/dialogs/WarDecisionDialog.gd
@@ -156,7 +156,7 @@ func show_proposal(offer: Dictionary) -> void:
 				"Koszt ponosi druga strona. Odmowa nic nie kosztuje."]
 		"patronage":
 			_title.text = "Prośba o patronat: %s" % sender
-			lines = ["Ta religia czuje się zagrożona i chce zostać Twoim wasalem. Zyskasz +%d prestiżu i +%d współpracy ekonomicznej, a wojna między wami będzie wykluczona. %s" % [
+			lines = ["Ta religia czuje się zagrożona i chce zostać Twoim wasalem. Zyskasz +%d prestiżu i +%d współpracy gospodarczej, a wojna między wami będzie wykluczona. %s" % [
 					TraitManager.new().vassal_prestige(_state.get_player_religion()), int(DiplomacyManager.SUZERAINTY_ECON_GAIN), relation],
 				"Wasal może później wypowiedzieć zwierzchnictwo; napięcie między wami wzrośnie wtedy o %d." % int(DiplomacyManager.RENOUNCE_TENSION_INCREASE),
 				"Odmowa nic nie kosztuje."]
diff --git a/scripts/ui/faith/FaithTab.gd b/scripts/ui/faith/FaithTab.gd
index de6ca7b..da2c823 100644
--- a/scripts/ui/faith/FaithTab.gd
+++ b/scripts/ui/faith/FaithTab.gd
@@ -71,6 +71,9 @@ func refresh() -> void:
 			break
 	_seen_items = items
 
+func page_button() -> Button:
+	return _page_buttons[page]
+
 func show_page(index: int) -> void:
 	page = index
 	for i in _pages.size():
diff --git a/scripts/ui/map/MapTab.gd b/scripts/ui/map/MapTab.gd
index 4331827..8499cb6 100644
--- a/scripts/ui/map/MapTab.gd
+++ b/scripts/ui/map/MapTab.gd
@@ -61,6 +61,12 @@ func set_alerts_height(height: float) -> void:
 func covered_right() -> float:
 	return _map_view.covered_right
 
+func close_button() -> Button:
+	return _close_button
+
+func focus_map() -> void:
+	_map_view.grab_focus()
+
 func has_open_province() -> bool:
 	return _detail_panel.visible
 
diff --git a/scripts/ui/map/ProvinceActions.gd b/scripts/ui/map/ProvinceActions.gd
index 1644c41..8eac4fd 100644
--- a/scripts/ui/map/ProvinceActions.gd
+++ b/scripts/ui/map/ProvinceActions.gd
@@ -25,7 +25,7 @@ const DECLARE_BLOCK_TEXTS: Dictionary = {
 }
 const ATTACK_BLOCK_TEXTS: Dictionary = {
 	"used": "Twoje wojsko już uderzyło w tej wojnie. Kolejne uderzenie w następnej turze.",
-	"occupied": "Prowincja jest już okupowana. Przejmiesz ją w traktacie pokojowym (zakładka Świat).",
+	"occupied": "Prowincja jest już okupowana. Przejmiesz ją w traktacie pokojowym (okno Świat).",
 	"not_adjacent": "Żadna Twoja prowincja nie sąsiaduje z tą prowincją.",
 	"invalid_target": "Ta prowincja nie należy do przeciwnika.",
 }
@@ -89,6 +89,7 @@ func refresh() -> void:
 	_preach_btn.visible = not is_player_owned
 	_preach_info.visible = not is_player_owned
 	_refresh_own_action(player, prov)
+	_place_info(_own_info, _own_btn)
 	if is_player_owned:
 		_refresh_recapture(player, prov)
 		_mission_btn.visible = false
@@ -103,6 +104,7 @@ func refresh() -> void:
 	_refresh_war(player, target, prov)
 	_refresh_mission_button(player, target)
 	_refresh_preach_button(player, target)
+	_place_info(_preach_info, _preach_btn)
 	_diplomacy_btn.disabled = false
 	_diplomacy_btn.tooltip_text = "Otwórz panel dyplomacji dla religii %s" % target.display_name
 
@@ -214,14 +216,19 @@ func _mission_block_text(player: Religion, target: Religion) -> String:
 	if closed != "":
 		return closed
 	var text := DiplomacyTexts.missionaries(state, player.id, target.id)
-	return "" if text == "" else "Misjonarze: " + text
+	return "" if text == "" else "Misjonarze: " + text.left(1).to_lower() + text.substr(1)
 
-# Wspólne z interdyktem w zakładce Świat. "" = krok nic już nie zmienia: ochrona minęła albo gracz ją zdjął wcześniej.
+# Wspólne z interdyktem w oknie Świat. "" = krok nic już nie zmienia: ochrona minęła albo gracz ją zdjął wcześniej.
 static func aggression_warning(game: Node, religion_id: String) -> String:
 	var protected: bool = game.current_turn <= TurnManager.NPC_GRACE_TURNS \
 			and not game.provoked_by_player.has(religion_id)
 	return AGGRESSION_WARNING if protected else ""
 
+# Skutek i ostrzeżenie stoją nad przyciskiem, żeby przeczytać je przed kliknięciem; powód blokady pod nim, jak u reszty.
+func _place_info(info: Label, button: Button) -> void:
+	var at := button.get_index() - (1 if info.get_index() < button.get_index() else 0)
+	move_child(info, at + 1 if button.disabled else at)
+
 func _refresh_preach_button(player: Religion, target: Religion) -> void:
 	var pm := PreacherManager.new()
 	var reason := pm.block_reason(state, player.id, province_id)
diff --git a/scripts/ui/map/ProvinceDetailHeader.gd b/scripts/ui/map/ProvinceDetailHeader.gd
index 45d2576..c0ad9a8 100644
--- a/scripts/ui/map/ProvinceDetailHeader.gd
+++ b/scripts/ui/map/ProvinceDetailHeader.gd
@@ -2,17 +2,16 @@ class_name ProvinceDetailHeader
 extends VBoxContainer
 
 const TERRAIN_LABELS: Dictionary = {
-	"plains": "🏞 równina",
-	"mountains": "⛰ góry",
-	"desert": "🏜 pustynia",
-	"coast": "🌊 wybrzeże",
-	"fertile": "🌾 żyzne",
+	"plains": "równina",
+	"mountains": "góry",
+	"desert": "pustynia",
+	"coast": "wybrzeże",
+	"fertile": "żyzne ziemie",
 }
 
 var state: Node = null
 var province_id: String = ""
 
-@onready var _name: Label = %NameLabel
 @onready var _owner: Label = %OwnerLabel
 @onready var _terrain: Label = %TerrainLabel
 @onready var _holy_site: Label = %HolySiteLabel
@@ -30,13 +29,12 @@ func refresh() -> void:
 	var prov: Province = state.province_graph.get_province(province_id)
 	if prov == null:
 		return
-	_name.text = prov.display_name
 	var owner: Religion = state.get_religion(prov.owner)
 	if owner != null:
 		_owner.text = "%s %s" % [owner.icon, owner.display_name]
 	else:
 		_owner.text = prov.owner
-	_terrain.text = TERRAIN_LABELS.get(prov.terrain, prov.terrain)
+	_terrain.text = "Teren: %s" % TERRAIN_LABELS.get(prov.terrain, prov.terrain)
 	_holy_site.visible = prov.is_holy_site
 	_holy_site.text = "★ Święte Miasto"
-	_population.text = "👥 %d" % prov.population
+	_population.text = "Wierni: %d" % prov.population
diff --git a/scripts/ui/map/ProvinceDetailPanel.gd b/scripts/ui/map/ProvinceDetailPanel.gd
index bb185ef..ec18f58 100644
--- a/scripts/ui/map/ProvinceDetailPanel.gd
+++ b/scripts/ui/map/ProvinceDetailPanel.gd
@@ -12,6 +12,7 @@ signal own_action_used(province_id: String)
 var state: Node = null
 var current_province_id: String = ""
 
+@onready var _title: Label = %TitleLabel
 @onready var _header: ProvinceDetailHeader = %Header
 @onready var _pressure: PressureBars = %Pressure
 @onready var _protection: Label = %ProtectionLabel
@@ -38,6 +39,8 @@ func set_province(province_id: String) -> void:
 	current_province_id = province_id
 	if state == null:
 		return
+	var province: Province = state.province_graph.get_province(province_id)
+	_title.text = "" if province == null else province.display_name
 	_header.bind(state, province_id)
 	_pressure.bind(state, province_id)
 	_actions.bind(state, province_id)
diff --git a/scripts/ui/world/ActionPanel.gd b/scripts/ui/world/ActionPanel.gd
index dc8d090..f6c94e1 100644
--- a/scripts/ui/world/ActionPanel.gd
+++ b/scripts/ui/world/ActionPanel.gd
@@ -2,6 +2,7 @@ class_name ActionPanel
 extends VBoxContainer
 
 signal state_changed
+signal confirm_closed(by_key: bool)	# okienko zniknęło; pod kursorem może być dowolna część gry
 
 const AxisDeltaPickerScene := preload("res://scenes/ui/world/AxisDeltaPicker.tscn")
 const CouncilAxisPickerScene := preload("res://scenes/ui/world/CouncilAxisPicker.tscn")
@@ -464,6 +465,10 @@ func _patronage_break_text() -> String:
 	return "Do patronatu możecie wrócić od tury %d." % (state.current_turn + DiplomacyManager.VASSALAGE_REPEAT_TURNS)
 
 func _on_confirmed() -> void:
+	_execute_pending()
+	emit_signal("confirm_closed", _confirm_dialog.closed_by_key)
+
+func _execute_pending() -> void:
 	if _is_closed():
 		return
 	var action: String = _pending_action
@@ -489,6 +494,7 @@ func _on_confirmed() -> void:
 func _on_confirm_canceled() -> void:
 	_pending_action = ""
 	_guard_next_click()
+	emit_signal("confirm_closed", _confirm_dialog.closed_by_key)
 
 # === Helpers ===
 func _get_rel() -> RelationState:
diff --git a/scripts/ui/world/RelationList.gd b/scripts/ui/world/RelationList.gd
index fa3a628..b0b400d 100644
--- a/scripts/ui/world/RelationList.gd
+++ b/scripts/ui/world/RelationList.gd
@@ -45,7 +45,7 @@ func refresh() -> void:
 			add_child(item)
 			item.chosen.connect(_on_item_pressed)
 			_items[r.id] = item
-		_items[r.id].set_data(r, _compute_marker(r))
+		_items[r.id].set_data(r, _compute_marker(r), _get_relation(r.id))
 		_items[r.id].set_selected(r.id == _selected_id)
 		move_child(_items[r.id], i)
 
@@ -73,7 +73,7 @@ func _sort_key(r: Religion) -> String:
 	var player: Religion = state.get_player_religion()
 	if player != null and player.suzerain_id == r.id:
 		return "4_" + r.id
-	return "5_" + r.display_name
+	return "5_" + UIConstants.short_name(r)
 
 func _compute_marker(r: Religion) -> String:
 	var player_id: String = state.player_religion_id
diff --git a/scripts/ui/world/RelationListItem.gd b/scripts/ui/world/RelationListItem.gd
index e991be2..37ddee2 100644
--- a/scripts/ui/world/RelationListItem.gd
+++ b/scripts/ui/world/RelationListItem.gd
@@ -19,7 +19,8 @@ var is_selected: bool = false
 func _ready() -> void:
 	pressed.connect(_on_pressed)
 
-func set_data(r: Religion, marker_text: String) -> void:
+# Podpowiedź ma też miary relacji, żeby porównać religie bez otwierania każdej.
+func set_data(r: Religion, marker_text: String, rel: RelationState = null) -> void:
 	religion = r
 	marker = marker_text
 	text = "%s %s %s" % [r.icon, UIConstants.short_name(r), marker]
@@ -27,6 +28,8 @@ func set_data(r: Religion, marker_text: String) -> void:
 	tooltip_text = r.display_name
 	if marker != "":
 		tooltip_text += ": " + MARKER_TEXTS[marker]
+	if rel != null:
+		tooltip_text += "\nZaufanie %s, gospodarka %s, napięcie %s" % [rel.theological_trust, rel.economic_cooperation, rel.military_tension].map(UIConstants.format_number)
 
 func set_selected(sel: bool) -> void:
 	is_selected = sel
diff --git a/scripts/ui/world/WorldTab.gd b/scripts/ui/world/WorldTab.gd
index c346554..19454c0 100644
--- a/scripts/ui/world/WorldTab.gd
+++ b/scripts/ui/world/WorldTab.gd
@@ -2,6 +2,7 @@ class_name WorldTab
 extends Control
 
 signal state_changed
+signal confirm_closed(by_key: bool)
 signal religion_shown(religion_id: String)
 
 var state: Node = null
@@ -14,6 +15,7 @@ var state: Node = null
 func _ready() -> void:
 	_list.religion_selected.connect(_on_religion_selected)
 	_action_panel.state_changed.connect(_on_state_changed)
+	_action_panel.confirm_closed.connect(func(by_key: bool) -> void: emit_signal("confirm_closed", by_key))
 	_conflict.state_changed.connect(_on_state_changed)
 
 func bind_state(s: Node) -> void:
````

- [ ] **Step 4: TEST.** Oczekiwane: 105 skryptów, 1699 testów, wszystkie przechodzą, brak `SCRIPT ERROR`.

- [ ] **Step 5: Commit** (tylko pliki z listy razem z ich `.uid`): `fix(ui): fokus, ochrona kliknięć i drobne poprawki okien (etap 25b)`

### Task 6: Prawdziwe okno i CLAUDE.md

**Files:**
- Modify: `CLAUDE.md`
- Poza repo: `/tmp/s25b-check.gd`, zrzuty w `cmux-assets/spec-25-panels-b/`

- [ ] **Step 1: Skrypt.** Zapisz do `/tmp/s25b-check.gd`:

````gdscript
extends SceneTree
# Etap 25b: prawdziwe okno. godot --path . -s /tmp/s25b-check.gd -- KATALOG SZEROKOŚĆ WYSOKOŚĆ

var _dir := ""
var _tag := ""
var _errors := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_dir = args[0]
	_tag = "%sx%s" % [args[1], args[2]]
	DirAccess.make_dir_recursive_absolute(_dir)
	_run(Vector2i(int(args[1]), int(args[2])))

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _expect(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		print("BŁĄD ", _tag, ": ", what)

func _shot(name_: String) -> void:
	await _frames(6)
	root.get_texture().get_image().save_png(_dir.path_join("%s-%s.png" % [_tag, name_]))

func _click_at(at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
	await _frames(4)

# Po przejściu do innego okna kliknięcia są przez chwilę zablokowane, więc każde czeka na koniec blokady.
func _click(control: Control) -> void:
	await _click_at(control.get_global_rect().get_center())
	await create_timer(0.5).timeout

func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)
	await _frames(4)

func _fps(what: String) -> void:
	var start := Time.get_ticks_usec()
	await _frames(150)
	var fps := 150.0 * 1e6 / (Time.get_ticks_usec() - start)
	print(_tag, " ", what, ": ", roundi(fps), " kl./s")
	_expect(fps >= 60.0, "za wolno: " + what)

func _run(extent: Vector2i) -> void:
	create_timer(58.0).timeout.connect(func() -> void:
		print("BŁĄD ", _tag, ": sprawdzenie nie dobiegło końca")
		quit(1))
	await _frames(2)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.size = extent
	change_scene_to_file("res://scenes/Main.tscn")
	await _frames(5)
	var menu: Control = current_scene.get_node("StartMenu")
	await _shot("1-wybor")
	menu.get_node("%ReligionMap")._select("eastern_christianity")
	await create_timer(0.5).timeout
	await _shot("2-karta")
	await _click(menu.get_node("%Card").get_node("%StartButton"))
	await _frames(10)
	var gs: Node = root.get_node("GameState")
	var shell: Control = current_scene
	var tabs: Control = shell.get_node("%TabBar")
	var map_tab: Control = shell.get_node("%MapTab")
	var map: Control = map_tab.get_node("%MapView")
	var window: Control = shell.get_node("%GameWindow")
	_expect(map.size == root.get_visible_rect().size, "mapa nie wypełnia okna: %s" % map.size)
	await _shot("3-mapa")
	await _fps("sama mapa")
	map.show_whole_map()
	await _shot("4-cala-mapa")
	map.show_home()
	for row: Array in [["%FaithButton", "wiara"], ["%WorldButton", "swiat"], ["%FactionsButton", "frakcje"]]:
		await _click(tabs.get_node(row[0]))
		_expect(window.visible and map_tab.visible, "okno: " + row[1])
		_expect(root.get_visible_rect().grow(3).encloses(window.get_global_rect()), "okno poza ekranem: " + row[1])
		for node: Node in window.find_children("*", "Control", true, false):
			var c := node as Control
			if c.is_visible_in_tree() and (c is Button or c is Label) and c.size.x > 0 and c.get_global_rect().end.x > root.get_visible_rect().size.x + 1:
				_expect(false, "%s wystaje: %s %s" % [row[1], c.name, c.get_global_rect()])
		await _shot("5-" + row[1])
	await _fps("mapa z oknem")
	# Świat i mapa wybierają tę samą religię.
	await _click(tabs.get_node("%WorldButton"))
	var world: Control = shell.get_node("%WorldTab")
	await _click(world.get_node("%RelationList")._items["islam"])
	_expect(map.shown_religion == "islam" and not map.religion_outline.is_empty(), "brak obrysu islamu")
	await _shot("5-swiat-islam")
	await _fps("mapa z obrysem religii")
	map.reveal("aleksandria")
	await _click_at(map.global_position + map.to_view(load("res://scripts/ui/map/MapGeometry.gd").shared().town("aleksandria")))
	_expect(world.get_node("%ActionPanel").target_id == "coptic_christianity" and window.visible, "klik w ziemię nie wybrał Koptów")
	await _shot("5-swiat-koptowie-z-mapy")
	# Wiara: wybór kierunku i druga strona.
	await _click(tabs.get_node("%FaithButton"))
	var faith: Control = shell.get_node("%FaithTab")
	await _click(faith.get_node("%DoctrineActions").get_node("%BSlider").get_node("%LeftButton"))
	_expect(not faith.get_node("%DoctrineActions").get_node("%EdictButton").disabled, "strzałka nie wybrała kierunku")
	await _shot("5-wiara-kierunek")
	await _click(faith.get_node("%ScholarsButton"))
	_expect(faith.get_node("%ScholarsPage").visible, "druga strona Wiary")
	await _click(faith.get_node("%ScholarPanel").get_node("%Targets").get_child(1))
	await _shot("5-wiara-uczeni")
	map.show_home()
	var zoom: float = map.zoom
	await _click_at(window.get_global_rect().end - Vector2(60, 30))
	_expect(map.zoom == zoom and window.visible, "klik w okno trafił w mapę")
	await _key(KEY_ESCAPE)
	_expect(not window.visible, "Esc nie zamknął okna")
	await _click(tabs.get_node("%WorldButton"))
	await _click(tabs.get_node("%WorldButton"))
	_expect(not window.visible, "ponowne kliknięcie nie zamknęło okna")
	await _click(tabs.get_node("%WorldButton"))
	await _click(shell.get_node("%WindowCloseButton"))
	_expect(not window.visible, "× nie zamknął okna")
	map.show_home()
	await _frames(3)
	await _click(tabs.get_node("%FaithButton"))
	map._select("lewant")
	await _frames(5)
	_expect(not window.visible and map_tab.has_open_province(), "prowincja nie zastąpiła okna")
	await create_timer(0.5).timeout
	await _shot("6-prowincja-wlasna")
	map._select("persepolis")
	await create_timer(0.5).timeout
	await _shot("7-prowincja-obca")
	# Wszystkie ostrzeżenia naraz.
	var player: Object = gs.get_player_religion()
	player.factions[1].tension = 90.0
	gs.province_graph.get_province("lewant").pressure["islam"] = 80.0
	gs.province_graph.get_province("tracja").pressure["slavic_paganism"] = 80.0
	gs.get_religion("islam").prestige = 100000
	gs.victory_progress["islam"] = {"prestige_hegemony_turns": 5}
	gs.victory_progress["eastern_christianity"] = {"holy_land_turns": 5}
	shell.refresh()
	await _shot("8-ostrzezenia-prowincja")
	var alerts: Control = shell.get_node("%AlertBar")
	await _click(alerts.get_node("%ThreatAlert"))
	_expect(map.selected_id in ["lewant", "tracja"], "ostrzeżenie nie otworzyło prowincji")
	await _click(alerts.get_node("%RivalVictory"))
	_expect(tabs.current_tab == "world" and shell.get_node("%WorldTab").get_node("%ActionPanel").target_id == "islam", "rywal nie otworzył Świata")
	await _shot("8-ostrzezenia-swiat")
	await _click(alerts.get_node("%FactionAlert"))
	_expect(tabs.current_tab == "factions", "frakcja nie otworzyła Frakcji")
	await _shot("8-ostrzezenia-frakcje")
	gs.get_religion("islam").prestige = 60
	player.factions[1].tension = 20.0
	gs.victory_progress.clear()
	player.prestige = 300
	# Potwierdzenie i okienka.
	shell.get_node("%WorldTab").preselect_religion("islam")
	shell.set_current_tab("world")
	shell.refresh()
	shell.get_node("%WorldTab").get_node("%ActionPanel").get_node("%InterdictButton").emit_signal("pressed")
	await _shot("9-potwierdzenie")
	shell.get_node("%WorldTab").get_node("%ActionPanel").get_node("%ConfirmDialog").hide()
	var enemy_war: Object = load("res://scripts/engine/WarManager.gd").new().declare_war("islam", "eastern_christianity", "border_dispute", gs)
	print("wojna: ", enemy_war != null)
	shell.refresh()
	await _shot("9-swiat-wojna")
	await _click(shell.get_node("%Header").get_node("%EndTurnButton"))
	await _frames(5)
	await _shot("10-po-turze")
	_expect(tabs.current_tab == "world", "tura zamknęła okno")
	for i in 3:
		await create_timer(0.5).timeout
		if shell._summary_dialog != null:
			await _click(shell._summary_dialog.get_node("%CloseButton"))
	gs.game_outcome = load("res://scripts/engine/GameOutcome.gd").new()
	gs.game_outcome.winner_id = "islam"
	gs.game_outcome.reason = "domination"
	shell.refresh()
	await _shot("11-koniec")
	print("KONIEC ", _tag, " błędy: ", _errors)
	quit(1 if _errors else 0)
````

- [ ] **Step 2: Uruchom w dwóch rozmiarach, jeden po drugim** (to prawdziwe okna, nie zasłaniaj ich):

```bash
godot --path . -s /tmp/s25b-check.gd -- "$PWD/cmux-assets/spec-25-panels-b" 1280 720
godot --path . -s /tmp/s25b-check.gd -- "$PWD/cmux-assets/spec-25-panels-b" 1600 900
```

Oczekiwane: dwa razy `błędy: 0`, brak `SCRIPT ERROR`, każdy pomiar co najmniej 60 kl./s (prototyp: zwykle ponad 118; najniższy pomiar 68 w 1600x900), 40 zrzutów.

- [ ] **Step 3: Obejrzyj wszystkie zrzuty.** Sprawdź: tekst jest czytelny na swoim tle, nic nie wystaje poza okno, ostrzeżenia nie wchodzą pod okno, wybrana prowincja jest widoczna obok panelu, a ziemie religii wybranej w oknie Świat są obrysowane. Uwagi opisz w raporcie.

- [ ] **Step 4: Dokumentacja.** Nałóż blok:

````diff
diff --git a/CLAUDE.md b/CLAUDE.md
index 885e941..baf0c4a 100644
--- a/CLAUDE.md
+++ b/CLAUDE.md
@@ -13,7 +13,7 @@ User-facing text, comments, commit messages, and specs are in **Polish**. Code i
 Test runner (GUT — Godot Unit Testing addon at `addons/gut/`):
 
 ```bash
-# Full suite (currently 1687 tests)
+# Full suite (currently 1699 tests)
 godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
 
 # Single test file (use res:// absolute path — relative names may not be picked up)
@@ -45,10 +45,14 @@ The engine layer is split into **data classes** (resources/data containers — `
 ### UI architecture
 
 - **`MainShell`** (`scripts/ui/MainShell.gd` + `.tscn`, spec 25) is the root Control. Od dołu: `MapTab` na całe okno (zawsze widoczny), `AlertBar` (ostrzeżenia), `GameWindow` z prawej (jedno okno naraz: `FaithTab`, `WorldTab` albo `FactionsTab`), `TopBar` z `Header` i `TabBar`, a nad nimi okienka. Tab IDs: `"faith" / "world" / "factions"`, a `"map"` (`UITabBar.MAP`) znaczy „żadne okno nie jest otwarte” i nie ma przycisku. Otwieranie i zamykanie idzie zawsze przez `set_current_tab`; okno i panel prowincji wykluczają się nawzajem (`MapTab.province_opened`).
-- **Klawiatura na pasku:** `Header.wire_keyboard` (woła go `MainShell._wire_keyboard` po zmianie okna i stanu „Zakończ turę”) ustawia kolejność Tab: Wiara → Świat → Frakcje → „Zakończ turę” → × otwartego okna → treść okna → Wiara, a Shift+Tab z × wraca na „Zakończ turę”. Strzałki lewo/prawo chodzą po tych czterech przyciskach i stają na końcach. Nieaktywny „Zakończ turę” wypada z drogi strzałek, a przy otwartym oknie także z drogi Tab; wtedy do × prowadzi „Frakcje”.
+- **Klawiatura na pasku:** `Header.wire_keyboard` (woła go `MainShell._wire_keyboard` po zmianie okna i stanu „Zakończ turę”) ustawia kolejność Tab: Wiara → Świat → Frakcje → „Zakończ turę” → × otwartego okna → treść okna → Wiara, a Shift+Tab z × wraca na „Zakończ turę”. Strzałki lewo/prawo chodzą po tych czterech przyciskach i stają na końcach. Nieaktywny „Zakończ turę” wypada z drogi strzałek, a przy otwartym oknie także z drogi Tab; wtedy do × prowadzi „Frakcje”. Otwarta prowincja liczy się tak samo jak okno: Tab z paska prowadzi na jej ×.
 - **Miejsce na mapie:** to, co leży nad mapą, zgłasza jej zasłonięty brzeg przez `MapTab.set_covered_top` / `set_covered_right`; `MapCanvas.free_room()` to część widoku, której nic nie zasłania. Nowy pasek albo okno nad mapą też musi to zrobić, inaczej `reveal` pokaże miejsce pod nim.
 - **Ostrzeżenia:** `AlertBar` pokazuje tylko to, o czym jest co powiedzieć, a kliknięcie prowadzi do okna, religii albo prowincji (własne zwycięstwo to sam napis). Szerokość podaje mu `MainShell` przez `fit_to`, a mapa dostaje wysokość wierszy przez `set_alerts_height`, żeby pokazane miasto nie zostało pod nimi. Przejście, które podkłada nową treść pod kursor, musi iść przez `MainShell._go_to` (krótka blokada kliknięć i fokus w oknie).
 - **Styl „księga”:** są dwa motywy z tymi samymi odmianami: jasny `assets/ui/manuscript_theme.tres` (domyślny, okna) i ciemny `leather_theme.tres` (górny pasek, przyciski na mapie, tytuł ekranu startowego). Nowy kolor tekstu albo tła dopisz do `test_theme_contrast.gd` (co najmniej 4,5:1, a 3:1 dla dużych nagłówków i nieaktywnych przycisków). Nie wpisuj kolorów pod ciemne tło na stałe w komponentach.
+- **Okno Świat** (spec 25b): `ActionPanel` ma po jednym wierszu na akcję (`XRow` = `%XButton` i opis obok: skutek albo powód blokady), a `_sort_rows` dzieli je na „Dostępne” i „Niedostępne” przez `move_child`, więc fokus zostaje. Nowa akcja wymaga wiersza w scenie i `_set_row`, a jej obsługa musi kończyć się przez `_finish(ok)` (blokada drugiego kliknięcia przed sygnałem i po odświeżeniu, bo wiersze zmieniają miejsce). Potwierdzenie to `ConfirmPopup`: przycisk nosi nazwę akcji z `CONFIRM_NAMES`. Przyciski religii mają krótkie nazwy z `UIConstants.SHORT_NAMES`. Przy otwartym oknie `MapView.shown_religion` wyróżnia obrysem ziemie wybranej religii (samo otwarcie okna też je odsłania), a kliknięcie obcej ziemi zmienia religię (`religion_picked`) zamiast otwierać prowincję; własna ziemia otwiera się jak zwykle. Test, który klika obce prowincje na mapie, najpierw zamyka okno Świat.
+- **Okno Wiara:** dwie strony, `FaithTab.show_page(Page.DOCTRINE / Page.SCHOLARS)`; nowa idea sama odsłania stronę „Uczeni i idee”. Prognoza frakcji to tabela `%Forecast`, a `%PreviewLabel` niesie tylko powody i podpowiedzi. Kierunek zmiany wybiera się strzałkami `AxisSlider` (w teście `%BSlider.choose(-1)`; ponowny wybór cofa). Strona „Doktryna” ma mieścić się w 1280x720 bez przewijania u wszystkich religii (`test_doctrine_page_fits_the_smallest_window_for_every_religion`), więc dłuższy opis cechy albo akcji może ją przepełnić.
+- **Okno Frakcje:** karty zostają między odświeżeniami (`_sync_cards`), a skutki odpowiedzi stoją raz nad nimi. Karta należy do frakcji (`_cards` po id), więc zmiana kolejności nie przenosi fokusu.
+- **Fokus po akcji:** gdy decyzja usuwa wciśnięty przycisk, `MainShell._block_input_to` oddaje fokus bezpiecznemu przyciskowi w tym samym oknie (idee, obrona prowincji, okienko potwierdzenia), a po pozostałych akcjach w oknach pilnuje tego `_keep_focus_in_window`. Blokada po `ConfirmPopup` obejmuje całą grę, więc test, który potem klika dalej, woła `InputGuard.wait_out`.
 - **Cross-tab navigation:** `MapTab` emits `navigate_to_diplomacy(religion_id)` → MainShell opens the `"world"` window and calls `WorldTab.preselect_religion(id)`.
 - **Refresh model:** every component has `bind_state(state)` and `refresh()`. After engine mutations, the chain `state_changed` signal → `MainShell.refresh()` → tab refresh causes a full rerender (no dirty-tracking). MapTab's `ProvinceDetailPanel` additionally refreshes itself on `war_declared` / `missionaries_sent` for immediate feedback.
 - **Identifier language:** all code identifiers (class names, file names, variables, signal names, religion/trait/faction/doctrine IDs) are English. Polish appears only in user-facing strings (`Label.text`, `display_name` in JSON), comments, commit messages, and `docs/` specs/plans.
@@ -70,4 +74,4 @@ The engine layer is split into **data classes** (resources/data containers — `
 
 When implementing a new feature, the workflow is: spec → plan → per-task TDD via subagents. Don't shortcut by writing implementation before tests, and don't pollute commits with multiple tasks.
 
-Spec 23: etap jest ukończony dopiero, gdy mechaniki da się użyć z UI w prawdziwej grze. Napięcie frakcji liczone względem `baseline_axes`; w grze 7 religii z prowincjami. Edykt ±5 i sobór ±10 z zakładki Wiara, jedna akcja na turę; w każdej z 7 religii startowych każdy kierunek zmiany ma przeciwną frakcję. Wojna gracza (etap 3): bramki `WarManager.declare_block_reason` / `attack_block_reason` / `peace_block_reason` są wspólne dla UI, gracza i NPC; jedna wojna na parę religii; pokój traktatowy wymaga zgody (`propose_peace`), wyjątkiem jest klęska przy zmęczeniu 90; propozycje NPC do gracza czekają w `GameState.pending_peace_offers` na odpowiedź w okienku. Sojusz, wasalstwo, wspólna koalicja i wyczerpanie którejkolwiek strony wykluczają wypowiedzenie wojny. Etap 3b: `holy_land` i `zoroastrianism_renaissance` wymagają 20 kolejnych tur; liczniki Cytadeli Pustelniczej i Ziemi Świętych Gajów rosną dopiero z flagą `Religion.homeland_secured` (wygrana wojna albo zdobyta prowincja). Etap 3c: postęp zwycięstw w `AlertBar` pochodzi z `VictoryManager.victory_progress_list` (tabela `VICTORY_COUNTERS`). Wpis z warunkiem teraz niespełnionym zostaje na liście (`condition_met = false`), za wpisami ze spełnionym. Nowy licznik trzeba dopisać: do tej tabeli (ze stałą progu), do wartości domyślnych `victory_progress` w `update_counters`, do `_condition_met`, `victory_rule`, ewaluatora (`evaluate_universal_victory` / `evaluate_unique_victory`) i `GameOverDialog.REASON_LABELS`. Etap 4: `DoctrineManager.generate_idea(odbiorca, źródło)` przesuwa odbiorcę w stronę źródła i służy też za prognozę w UI; w słowniku misji uczonych `from_religion_id` to wysyłający, czyli odbiorca. Bramka `scholar_block_reason` jest wspólna dla gracza i NPC; idee uczonych i misjonarzy dostarcza `TurnManager._deliver_idea`, a gracz rozstrzyga je przez `decide_idea`. Etap 5a: `PreacherManager` trzyma reguły kaznodziejów, nawrócenia i obrony, wspólne dla gracza i NPC (`block_reason`, `react_block_reason`). Rozliczenie idzie po schizmach, żeby prognoza `will_split_next_turn` była prawdziwa. Właściciela prowincji w trakcie gry zmienia tylko `Province.change_owner`. Relacje startowe wczytuje `RelationLoader` ze `StartMenu`; `GameState.initialize` ich nie tworzy. Przez `TurnManager.NPC_GRACE_TURNS` tur NPC nie zaczynają wojen, kaznodziejów ani interdyktów; religia zaatakowana przez gracza (wojna, kaznodzieje, interdykt; `GameState.provoked_by_player`) może, ale tylko przeciw niemu. Koalicje (etap 7b) przeciw innym NPC działają od pierwszej tury; okres ochronny wstrzymuje tylko koalicję przeciw graczowi, chyba że sprowokował zwołującego. NPC broni zagrożonej prowincji z szansą `AIManager.AI_REACT_CHANCE` na turę. Nowe zdarzenie w podsumowaniu tury: `GameState.record_event` plus tekst w `TurnSummary`. Etap 5b: `DiplomacyManager` trzyma interdykt i dołączanie do potępienia (`interdict_block_reason`, `can_join_condemnation`), `break_alliance`, `renounce_suzerainty` i `release_vassal`; powód i szansę NPC ustala `AIManager.choose_interdict_target` / `should_interdict`. Propozycja dołączenia dla gracza czeka w `GameState.pending_condemnations` do najbliższego End Turn, w tym samym okienku co pokój. `interdict_grievance_until` i `condemned_until` to granice wyłączne: ostatnia tura to wartość minus 1. Rewanż trwa 10 pełnych tur po turze interdyktu. NPC nie potępia sojusznika, patrona ani wasala (`has_bond`) ani religii, z którą prowadzi wojnę. Tę samą religię ten sam autor, także gracz, potępia raz na `INTERDICT_REPEAT_TURNS` tur. Rewanż w zakładce Świat bierze powód blokady z `WarManager.declare_block_reason`, a teksty z `ProvinceActions.DECLARE_BLOCK_TEXTS`. Etap 6a: każda akcja dyplomatyczna ma w `DiplomacyManager` jedną bramkę `*_block_reason` (`alliance`, `council`, `missionaries`, `suzerainty`, `vassal_council`, `interdict`), wspólną dla gracza, NPC i UI; kody z przedrostkiem `npc_` to odmowa NPC i pojawiają się tylko, gdy o tej stronie nie decyduje gracz (`WarManager.player_decides`). Teksty powodów są w `DiplomacyTexts`; nowy kod wymaga tam tekstu. Otwarty wybór soboru w `ActionPanel` zależy od widoczności, nie od `_pending_action` (to pole ma tylko okno potwierdzenia). Koszt sojuszu, soboru i misjonarzy liczy `action_cost` (Hierarchia ×0,8, brak kontaktu ×1,5; `has_contact`). Sobór przesuwa obie strony o `council_shift`, para raz na `COUNCIL_REPEAT_TURNS` tur (`RelationState.council_turn`). Religii, która przegrała, nikt nie wypowie wojny (`target_defeated`) ani nie zaproponuje dyplomacji; wyjść z istniejącej więzi można. Prestiż za wojnę i `record_war_result` liczy wyłącznie `WarManager._end_war`; nowa droga zakończenia wojny musi przez nie przejść. Premia za pokój wynika z `RelationState.war_ended_turn` i `Religion.birth_turn` (`peace_turns`). `record_event` ma pola `amount` i `turn`; zdarzenia `war_prestige` z tury gracza przechodzą przez czyszczenie na początku `process_turn`, a od etapu 6b wszystkie rodzaje z `TurnManager.PLAYER_TURN_KINDS`. Etap 6b: `TurnManager._npc_diplomacy` działa od pierwszej tury. NPC najpierw wychodzi ze szkodliwych więzi (`AIManager.should_renounce_suzerainty`, `hostile_allies`), potem z szansą `AI_DIPLOMACY_CHANCE` wykonuje jedną akcję z `AIManager.choose_diplomatic_action` (patronat → sojusz → sobór → misjonarze). `AIManager` tylko wybiera; zakaz sprawdza bramka `*_block_reason`. Bramki zakładają relację pary, więc przegląd partnerów pyta najpierw `DiplomacyManager.find_relation`. W turze rozstania w patronacie albo zerwania sojuszu para nie jest dla siebie partnerem (`diplomatic_partners`; `RelationState.vassalage_ended_turn`, `alliance_ended_turn`), a `choose_patron` pomija też religię, z którą napięcie wynosi co najmniej `AI_DIPLOMACY_TENSION`. `VictoryManager._turns_to_defeat` liczy porażkę przez wasalstwo tylko graczowi. Oś soboru NPC wybiera `choose_council_axis`, nigdy wbrew frakcjom zwołującego. Umowy wymagające zgody idą przez `ProposalManager.submit`: między NPC od razu, do gracza przez `GameState.pending_proposals` i okienko. Do gracza trafia najwyżej jedna propozycja na `INTERVAL_TURNS` tur, licząc wszystkie NPC razem; religia, której odmówił, czeka 2 × `INTERVAL_TURNS` tur od swojej propozycji; między NPC limitu nie ma. Wygaśnięcie to nie odmowa. Nowe pole `GameState` musi czyścić `reset()`. `process_turn` na początku opróżnia tylko propozycje ważne do End Turn (`pending_peace_offers`, `pending_condemnations`, `pending_proposals`, od etapu 7b także `pending_coalition_invites`), nigdy terminów (`next_proposal_turn`, `proposal_refused_until`, `coalition_invite_after`); `pending_ideas` wygasają według `expires_turn`, a `pending_defeat_events` czekają na rozstrzygnięcie. Każdy koniec patronatu musi przejść przez `DiplomacyManager.end_vassalage` (przerwa `VASSALAGE_REPEAT_TURNS` tur dla pary). Religia z patronem nie przyjmuje wasali. Limit misjonarzy liczy wymiany według `MissionaryMission.initiator_id`. Wasali do zwycięstwa liczy `VictoryManager._vassal_count` (bez pokonanych). Nowe zdarzenie w podsumowaniu wymaga tekstu w `TurnSummary._text_from_player` i `_text_to_player`; jeśli powstaje w turze gracza, także wpisu w `PLAYER_TURN_KINDS` (inaczej zniknie przy czyszczeniu); jeśli ma być widoczne między NPC, wpisu w `WORLD_KINDS` i tekstu w `_world_text`. Test z całymi turami, który bada więzi albo zaufanie, wyłącza inicjatywę NPC przez `set_ai_override` (wzór: `NoDiplomacyAI` w `test_diplomacy_manager.gd`). Etap 7a: w wojnie uderzają obie strony przez jedną bramkę `WarManager.attack_block_reason(war, striker_id, province_id, state)`; `War.last_strike_turn` i `resting_until` są osobne dla każdej strony, a stanu `OCCUPYING` nie ma. Zdobycze napastnika są w `contested_provinces`, obrońcy w `counter_provinces`; czytaj je przez `provinces_occupied_by` i `occupier_id`, bo surowe listy mogą być nieaktualne. Okupuje najwyżej jedna strona: wynika to z powodu `own_land_first` i z `drop_lost_occupations` przed każdym uderzeniem, więc nowa droga zajęcia prowincji musi przejść przez `attack_province`. O pokoju, nagrodzie i `homeland_secured` decyduje to, kto okupuje albo anektował (`taker_id`), nie `attacker_id` (bez aneksji nadal liczą się role); w `_npc_offer_peace` okupant proponuje pierwszy. `battles_won` i `battles_lost` to bitwy wygrane przez napastnika i przez obrońcę, bez względu na to, kto uderzał. W zdarzeniach `occupied`, `recaptured` i `annexed` `from_id` traci, a `to_id` zyskuje. Test z całymi turami, który nie bada bitew, wyłącza je przez `should_attack_in_war` w podstawionym `AIManager`. Test podwójnego kliknięcia używa `tests/ui/input_guard.gd`, a blokadę w UI ustawia się przed sygnałem i ponownie po odświeżeniu. Etap 7b: szansę bitwy liczy tylko `WarManager.win_chance`, razem ze wsparciem (`SupportManager.support_strength`); nie licz jej z samego `compute_army_strength`. Kto komu pomaga, zapisuje `War` (`ally_supporters` zawsze po stronie obrońcy, `coalition_supporters` członek → strona); czytaj przez `SupportManager.supporters`. Sojusznik pomaga tylko na własnej ziemi obrońcy, koalicja wszędzie. Każda nowa droga wypowiedzenia wojny musi przejść przez `declare_war` (wzywa sojuszników i koalicję), zakończenia przez `_end_war`, zerwania sojuszu przez `break_alliance`, a wyjścia z koalicji przez `CoalitionManager.leave` albo `on_defeat`; tam kończy się wsparcie i znikają wezwania. Wspierający nie jest stroną wojny (`War.has_side`), dostaje +1 zmęczenia na turę za każdą wspieraną wojnę zamiast odpoczywać i odpada przy `SupportManager.WEARINESS_LIMIT` (60; to nie `is_exhausted`, czyli 81). `SupportManager.forecast` tworzy tymczasową `War` do oceny przed wypowiedzeniem: nigdy nie dodawaj jej do `active_wars`. Twórz ją osobno dla każdego casus belli, bo odejmuje jego koszt (`War.unpaid_prestige`, zero w prawdziwej wojnie); premia `CB_BONUS` mnoży siłę wszystkich stron, więc szansy nie zmienia. Casus belli NPC wybiera tylko `AIManager.choose_casus_belli`, wspólnie dla oceny szansy i wypowiedzenia. Zgody NPC (`accepts_support_call`, `accepts_coalition`) nie mogą losować, bo UI pokazuje je z góry. Koalicja ma jedną bramkę `CoalitionManager.block_reason`; na jeden cel przypada najwyżej jedna koalicja, a cel nigdy nie jest członkiem; nic nie powstaje samo. Powód daje `reason` (wojna zaczepna, `Religion.offensive_annexation_turn` przez `ANNEXATION_MEMORY_TURNS` tur razem z turą aneksji, `condemned_until`). Zmęczony zwołuje tylko przeciw religii, z którą sam walczy (`tired`), a zmęczonego członka, który sam walczy z celem, nikt nie wzywa z tytułu koalicji do wojen innych członków. Nowa koalicja i dołączenie do niej włączają pomoc tylko w wojnach z jej celem (`start_coalition_support`). Skutki odmowy, wyjścia i zerwania sojuszu dla UI liczą `SupportManager.lost_support` (wojny, w których religia przestanie pomagać), `lost_helpers` (kto przestanie pomagać jej) i `dropped_calls` (które inne wezwania znikną). W `ActionPanel` `OK` okienka potwierdzenia jest nieaktywne przez `ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC` (400 ms) po otwarciu, a po potwierdzeniu panel przez tyle samo nie przyjmuje kliknięć; test, który potem klika dalej, wywołuje `InputGuard.expire`. Kod `opposed` nie pozwala na sojusz ani patronat, gdy jedna z religii wspiera wroga drugiej w wojnie albo należy do koalicji przeciw niej. `pending_support_calls` bez odpowiedzi przy End Turn to odmowa, `pending_coalition_invites` nie; ważność przed pokazaniem sprawdzają `is_call_valid` i `is_invite_valid`. Zaproszenie wygasa razem z powodem koalicji, także gdy ona już działa. Jeśli w międzyczasie zwołał ją ktoś inny, zostaje ważne, o ile zapraszający do niej należy. Klęska którejkolwiek strony wojny usuwa wezwanie bez kary. Religia pokonana zawiera tylko biały pokój i nie bierze ziemi: czytaj `WarManager.claimable_provinces`, nie `provinces_occupied_by`, gdy chodzi o aneksję. Zdarzenie o trzech religiach używa pola `third_id` i potrzebuje też tekstu w `TurnSummary._text_with_player`. Zdarzenia z `VictoryManager.check` należą do zakończonej tury: `check` działa po `advance_turn()`, więc `process_turn` cofa im `turn` o 1; nowe zdarzenie zapisane po `advance_turn()` poza `check` też tego wymaga, inaczej rodzaj z `PLAYER_TURN_KINDS` wróci w następnym podsumowaniu. Test z całymi turami, w którym NPC ma wypowiedzieć wojnę, musi dać mu szansę co najmniej `AI_WAR_MIN_WIN_CHANCE`. Etap 8a: stałe cechy religii (`Religion.trait_id`) liczy wyłącznie `TraitManager`; reguły w innych managerach pytają go o premię albo mnożnik, a nie o identyfikator religii, więc prognozy (`win_chance`, `next_tension`, `preview_shift`, `mission_limit`, `pressure_per_turn`) uwzględniają cechy same. Tekst w UI nie może cytować samej stałej, którą zmienia cecha: limit misji to `mission_limit`, presja kaznodziejów `pressure_per_turn`, premia patrona `vassal_prestige`. Wzrost napięcia co turę liczy tylko `tension_step(religion, …)`; jednorazowych skoków (`Faction.add_tension`, np. po soborze) Cezaropapizm nie zmniejsza. Osłabienie z „Ziemi i Krwi” dotyczy uderzającego (`strike_factor` w `win_chance`), nigdy właściciela, który odbija swoją ziemię. Religia ze schizmy nie ma cechy. Nazwa i opis są w `UIConstants.TRAIT_INFO`, stan cechy gracza w `TraitTexts.status`; nowa cecha wymaga wpisu w `TRAIT_INFO`, a cecha z warunkiem albo licznikiem także gałęzi w `TraitTexts.status` (bez niej karta pokaże fałszywe „Działa zawsze.”). `test_random_games.gd` rozgrywa całe partie z losowym graczem każdą religią na trzech ziarnach i pilnuje reguł wsparcia i koalicji; gdy po zmianie liczb padnie asercja „w żadnej partii nie było…”, dobierz inne ziarna albo dodaj kolejne, nie usuwaj jej. Etap 8b: własną akcję religii (`Religion.action_id`; religia ze schizmy jej nie ma) wykonuje tylko `OwnActionManager.use`, wspólnie dla gracza i NPC; bramką jest `block_reason(state, religion, target_id)`, a koszty i przerwy są w `COSTS` i `COOLDOWNS`. Wyjątek: Sobór cesarski idzie przez `DoctrineManager.perform` z `ACTION_IMPERIAL_COUNCIL`, bo zajmuje akcję doktrynalną tury; jego bramką jest `DoctrineManager.block_reason`. `action_ready_turn`, `army_bonus_until` i `Province.protected_until` to granice wyłączne. Każda nowa droga dodawania presji musi pominąć prowincję z `is_protected`. Siła armii zależy od prestiżu, więc koszt Wezwania Ummy oddaje jej `army_prestige`, dopóki działa premia. Misja Ojca Pustyni (`PreacherMission.is_desert_father`) nie liczy się do limitu misji. NPC działają na początku `process_turn` (`_npc_use_own_actions`), żeby premie trwały u nich tyle co u gracza; powód i cel wybiera `AIManager.choose_own_action`, los `should_use_own_action`. Test z całymi turami, który bada zaufanie, współpracę, presję, prestiż, napięcie frakcji, osie albo bitwy NPC, wyłącza akcje przez `should_use_own_action`. Nowa akcja wymaga `action_id` w `data/religions_historical.json`, wpisów w `COSTS`, `COOLDOWNS` i `UIConstants.ACTION_INFO`, gałęzi w `OwnActionManager.block_reason` i `use` (bez nich `use` pobiera koszt i nic nie robi) oraz w `AIManager.choose_own_action` (bez niej NPC używa akcji bez powodu), tekstów powodów w `OwnActionTexts.BLOCK_TEXTS` i gałęzi w `_ready_text`. Akcja bez celu z własnym powodem blokady trafia też do listy w `OwnActionTexts.status`. Akcja z celem wymaga wpisu w `OwnActionCard.TARGET_TABS` i przycisku w docelowej zakładce. Akcja zaczepna wobec innej religii musi w `_npc_use_own_actions` respektować `_is_held_back` i `_only_target` (dziś robi to tylko Ojciec Pustyni). Karta wyboru religii ledwie mieści się w oknie 1280x720, więc dłuższy opis cechy albo akcji może ją przepełnić (pilnuje tego `test_every_card_fits_in_the_smallest_window`).
+Spec 23: etap jest ukończony dopiero, gdy mechaniki da się użyć z UI w prawdziwej grze. Napięcie frakcji liczone względem `baseline_axes`; w grze 7 religii z prowincjami. Edykt ±5 i sobór ±10 z okna Wiara, jedna akcja na turę; w każdej z 7 religii startowych każdy kierunek zmiany ma przeciwną frakcję. Wojna gracza (etap 3): bramki `WarManager.declare_block_reason` / `attack_block_reason` / `peace_block_reason` są wspólne dla UI, gracza i NPC; jedna wojna na parę religii; pokój traktatowy wymaga zgody (`propose_peace`), wyjątkiem jest klęska przy zmęczeniu 90; propozycje NPC do gracza czekają w `GameState.pending_peace_offers` na odpowiedź w okienku. Sojusz, wasalstwo, wspólna koalicja i wyczerpanie którejkolwiek strony wykluczają wypowiedzenie wojny. Etap 3b: `holy_land` i `zoroastrianism_renaissance` wymagają 20 kolejnych tur; liczniki Cytadeli Pustelniczej i Ziemi Świętych Gajów rosną dopiero z flagą `Religion.homeland_secured` (wygrana wojna albo zdobyta prowincja). Etap 3c: postęp zwycięstw w `AlertBar` pochodzi z `VictoryManager.victory_progress_list` (tabela `VICTORY_COUNTERS`). Wpis z warunkiem teraz niespełnionym zostaje na liście (`condition_met = false`), za wpisami ze spełnionym. Nowy licznik trzeba dopisać: do tej tabeli (ze stałą progu), do wartości domyślnych `victory_progress` w `update_counters`, do `_condition_met`, `victory_rule`, ewaluatora (`evaluate_universal_victory` / `evaluate_unique_victory`) i `GameOverDialog.REASON_LABELS`. Etap 4: `DoctrineManager.generate_idea(odbiorca, źródło)` przesuwa odbiorcę w stronę źródła i służy też za prognozę w UI; w słowniku misji uczonych `from_religion_id` to wysyłający, czyli odbiorca. Bramka `scholar_block_reason` jest wspólna dla gracza i NPC; idee uczonych i misjonarzy dostarcza `TurnManager._deliver_idea`, a gracz rozstrzyga je przez `decide_idea`. Etap 5a: `PreacherManager` trzyma reguły kaznodziejów, nawrócenia i obrony, wspólne dla gracza i NPC (`block_reason`, `react_block_reason`). Rozliczenie idzie po schizmach, żeby prognoza `will_split_next_turn` była prawdziwa. Właściciela prowincji w trakcie gry zmienia tylko `Province.change_owner`. Relacje startowe wczytuje `RelationLoader` ze `StartMenu`; `GameState.initialize` ich nie tworzy. Przez `TurnManager.NPC_GRACE_TURNS` tur NPC nie zaczynają wojen, kaznodziejów ani interdyktów; religia zaatakowana przez gracza (wojna, kaznodzieje, interdykt; `GameState.provoked_by_player`) może, ale tylko przeciw niemu. Koalicje (etap 7b) przeciw innym NPC działają od pierwszej tury; okres ochronny wstrzymuje tylko koalicję przeciw graczowi, chyba że sprowokował zwołującego. NPC broni zagrożonej prowincji z szansą `AIManager.AI_REACT_CHANCE` na turę. Nowe zdarzenie w podsumowaniu tury: `GameState.record_event` plus tekst w `TurnSummary`. Etap 5b: `DiplomacyManager` trzyma interdykt i dołączanie do potępienia (`interdict_block_reason`, `can_join_condemnation`), `break_alliance`, `renounce_suzerainty` i `release_vassal`; powód i szansę NPC ustala `AIManager.choose_interdict_target` / `should_interdict`. Propozycja dołączenia dla gracza czeka w `GameState.pending_condemnations` do najbliższego End Turn, w tym samym okienku co pokój. `interdict_grievance_until` i `condemned_until` to granice wyłączne: ostatnia tura to wartość minus 1. Rewanż trwa 10 pełnych tur po turze interdyktu. NPC nie potępia sojusznika, patrona ani wasala (`has_bond`) ani religii, z którą prowadzi wojnę. Tę samą religię ten sam autor, także gracz, potępia raz na `INTERDICT_REPEAT_TURNS` tur. Rewanż w oknie Świat bierze powód blokady z `WarManager.declare_block_reason`, a teksty z `ProvinceActions.DECLARE_BLOCK_TEXTS`. Etap 6a: każda akcja dyplomatyczna ma w `DiplomacyManager` jedną bramkę `*_block_reason` (`alliance`, `council`, `missionaries`, `suzerainty`, `vassal_council`, `interdict`), wspólną dla gracza, NPC i UI; kody z przedrostkiem `npc_` to odmowa NPC i pojawiają się tylko, gdy o tej stronie nie decyduje gracz (`WarManager.player_decides`). Teksty powodów są w `DiplomacyTexts`; nowy kod wymaga tam tekstu. Otwarty wybór soboru w `ActionPanel` zależy od widoczności, nie od `_pending_action` (to pole ma tylko okno potwierdzenia). Koszt sojuszu, soboru i misjonarzy liczy `action_cost` (Hierarchia ×0,8, brak kontaktu ×1,5; `has_contact`). Sobór przesuwa obie strony o `council_shift`, para raz na `COUNCIL_REPEAT_TURNS` tur (`RelationState.council_turn`). Religii, która przegrała, nikt nie wypowie wojny (`target_defeated`) ani nie zaproponuje dyplomacji; wyjść z istniejącej więzi można. Prestiż za wojnę i `record_war_result` liczy wyłącznie `WarManager._end_war`; nowa droga zakończenia wojny musi przez nie przejść. Premia za pokój wynika z `RelationState.war_ended_turn` i `Religion.birth_turn` (`peace_turns`). `record_event` ma pola `amount` i `turn`; zdarzenia `war_prestige` z tury gracza przechodzą przez czyszczenie na początku `process_turn`, a od etapu 6b wszystkie rodzaje z `TurnManager.PLAYER_TURN_KINDS`. Etap 6b: `TurnManager._npc_diplomacy` działa od pierwszej tury. NPC najpierw wychodzi ze szkodliwych więzi (`AIManager.should_renounce_suzerainty`, `hostile_allies`), potem z szansą `AI_DIPLOMACY_CHANCE` wykonuje jedną akcję z `AIManager.choose_diplomatic_action` (patronat → sojusz → sobór → misjonarze). `AIManager` tylko wybiera; zakaz sprawdza bramka `*_block_reason`. Bramki zakładają relację pary, więc przegląd partnerów pyta najpierw `DiplomacyManager.find_relation`. W turze rozstania w patronacie albo zerwania sojuszu para nie jest dla siebie partnerem (`diplomatic_partners`; `RelationState.vassalage_ended_turn`, `alliance_ended_turn`), a `choose_patron` pomija też religię, z którą napięcie wynosi co najmniej `AI_DIPLOMACY_TENSION`. `VictoryManager._turns_to_defeat` liczy porażkę przez wasalstwo tylko graczowi. Oś soboru NPC wybiera `choose_council_axis`, nigdy wbrew frakcjom zwołującego. Umowy wymagające zgody idą przez `ProposalManager.submit`: między NPC od razu, do gracza przez `GameState.pending_proposals` i okienko. Do gracza trafia najwyżej jedna propozycja na `INTERVAL_TURNS` tur, licząc wszystkie NPC razem; religia, której odmówił, czeka 2 × `INTERVAL_TURNS` tur od swojej propozycji; między NPC limitu nie ma. Wygaśnięcie to nie odmowa. Nowe pole `GameState` musi czyścić `reset()`. `process_turn` na początku opróżnia tylko propozycje ważne do End Turn (`pending_peace_offers`, `pending_condemnations`, `pending_proposals`, od etapu 7b także `pending_coalition_invites`), nigdy terminów (`next_proposal_turn`, `proposal_refused_until`, `coalition_invite_after`); `pending_ideas` wygasają według `expires_turn`, a `pending_defeat_events` czekają na rozstrzygnięcie. Każdy koniec patronatu musi przejść przez `DiplomacyManager.end_vassalage` (przerwa `VASSALAGE_REPEAT_TURNS` tur dla pary). Religia z patronem nie przyjmuje wasali. Limit misjonarzy liczy wymiany według `MissionaryMission.initiator_id`. Wasali do zwycięstwa liczy `VictoryManager._vassal_count` (bez pokonanych). Nowe zdarzenie w podsumowaniu wymaga tekstu w `TurnSummary._text_from_player` i `_text_to_player`; jeśli powstaje w turze gracza, także wpisu w `PLAYER_TURN_KINDS` (inaczej zniknie przy czyszczeniu); jeśli ma być widoczne między NPC, wpisu w `WORLD_KINDS` i tekstu w `_world_text`. Test z całymi turami, który bada więzi albo zaufanie, wyłącza inicjatywę NPC przez `set_ai_override` (wzór: `NoDiplomacyAI` w `test_diplomacy_manager.gd`). Etap 7a: w wojnie uderzają obie strony przez jedną bramkę `WarManager.attack_block_reason(war, striker_id, province_id, state)`; `War.last_strike_turn` i `resting_until` są osobne dla każdej strony, a stanu `OCCUPYING` nie ma. Zdobycze napastnika są w `contested_provinces`, obrońcy w `counter_provinces`; czytaj je przez `provinces_occupied_by` i `occupier_id`, bo surowe listy mogą być nieaktualne. Okupuje najwyżej jedna strona: wynika to z powodu `own_land_first` i z `drop_lost_occupations` przed każdym uderzeniem, więc nowa droga zajęcia prowincji musi przejść przez `attack_province`. O pokoju, nagrodzie i `homeland_secured` decyduje to, kto okupuje albo anektował (`taker_id`), nie `attacker_id` (bez aneksji nadal liczą się role); w `_npc_offer_peace` okupant proponuje pierwszy. `battles_won` i `battles_lost` to bitwy wygrane przez napastnika i przez obrońcę, bez względu na to, kto uderzał. W zdarzeniach `occupied`, `recaptured` i `annexed` `from_id` traci, a `to_id` zyskuje. Test z całymi turami, który nie bada bitew, wyłącza je przez `should_attack_in_war` w podstawionym `AIManager`. Test podwójnego kliknięcia używa `tests/ui/input_guard.gd`, a blokadę w UI ustawia się przed sygnałem i ponownie po odświeżeniu. Etap 7b: szansę bitwy liczy tylko `WarManager.win_chance`, razem ze wsparciem (`SupportManager.support_strength`); nie licz jej z samego `compute_army_strength`. Kto komu pomaga, zapisuje `War` (`ally_supporters` zawsze po stronie obrońcy, `coalition_supporters` członek → strona); czytaj przez `SupportManager.supporters`. Sojusznik pomaga tylko na własnej ziemi obrońcy, koalicja wszędzie. Każda nowa droga wypowiedzenia wojny musi przejść przez `declare_war` (wzywa sojuszników i koalicję), zakończenia przez `_end_war`, zerwania sojuszu przez `break_alliance`, a wyjścia z koalicji przez `CoalitionManager.leave` albo `on_defeat`; tam kończy się wsparcie i znikają wezwania. Wspierający nie jest stroną wojny (`War.has_side`), dostaje +1 zmęczenia na turę za każdą wspieraną wojnę zamiast odpoczywać i odpada przy `SupportManager.WEARINESS_LIMIT` (60; to nie `is_exhausted`, czyli 81). `SupportManager.forecast` tworzy tymczasową `War` do oceny przed wypowiedzeniem: nigdy nie dodawaj jej do `active_wars`. Twórz ją osobno dla każdego casus belli, bo odejmuje jego koszt (`War.unpaid_prestige`, zero w prawdziwej wojnie); premia `CB_BONUS` mnoży siłę wszystkich stron, więc szansy nie zmienia. Casus belli NPC wybiera tylko `AIManager.choose_casus_belli`, wspólnie dla oceny szansy i wypowiedzenia. Zgody NPC (`accepts_support_call`, `accepts_coalition`) nie mogą losować, bo UI pokazuje je z góry. Koalicja ma jedną bramkę `CoalitionManager.block_reason`; na jeden cel przypada najwyżej jedna koalicja, a cel nigdy nie jest członkiem; nic nie powstaje samo. Powód daje `reason` (wojna zaczepna, `Religion.offensive_annexation_turn` przez `ANNEXATION_MEMORY_TURNS` tur razem z turą aneksji, `condemned_until`). Zmęczony zwołuje tylko przeciw religii, z którą sam walczy (`tired`), a zmęczonego członka, który sam walczy z celem, nikt nie wzywa z tytułu koalicji do wojen innych członków. Nowa koalicja i dołączenie do niej włączają pomoc tylko w wojnach z jej celem (`start_coalition_support`). Skutki odmowy, wyjścia i zerwania sojuszu dla UI liczą `SupportManager.lost_support` (wojny, w których religia przestanie pomagać), `lost_helpers` (kto przestanie pomagać jej) i `dropped_calls` (które inne wezwania znikną). W `ActionPanel` `OK` okienka potwierdzenia jest nieaktywne przez `ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC` (400 ms) po otwarciu, a po potwierdzeniu panel przez tyle samo nie przyjmuje kliknięć; test, który potem klika dalej, wywołuje `InputGuard.expire`. Kod `opposed` nie pozwala na sojusz ani patronat, gdy jedna z religii wspiera wroga drugiej w wojnie albo należy do koalicji przeciw niej. `pending_support_calls` bez odpowiedzi przy End Turn to odmowa, `pending_coalition_invites` nie; ważność przed pokazaniem sprawdzają `is_call_valid` i `is_invite_valid`. Zaproszenie wygasa razem z powodem koalicji, także gdy ona już działa. Jeśli w międzyczasie zwołał ją ktoś inny, zostaje ważne, o ile zapraszający do niej należy. Klęska którejkolwiek strony wojny usuwa wezwanie bez kary. Religia pokonana zawiera tylko biały pokój i nie bierze ziemi: czytaj `WarManager.claimable_provinces`, nie `provinces_occupied_by`, gdy chodzi o aneksję. Zdarzenie o trzech religiach używa pola `third_id` i potrzebuje też tekstu w `TurnSummary._text_with_player`. Zdarzenia z `VictoryManager.check` należą do zakończonej tury: `check` działa po `advance_turn()`, więc `process_turn` cofa im `turn` o 1; nowe zdarzenie zapisane po `advance_turn()` poza `check` też tego wymaga, inaczej rodzaj z `PLAYER_TURN_KINDS` wróci w następnym podsumowaniu. Test z całymi turami, w którym NPC ma wypowiedzieć wojnę, musi dać mu szansę co najmniej `AI_WAR_MIN_WIN_CHANCE`. Etap 8a: stałe cechy religii (`Religion.trait_id`) liczy wyłącznie `TraitManager`; reguły w innych managerach pytają go o premię albo mnożnik, a nie o identyfikator religii, więc prognozy (`win_chance`, `next_tension`, `preview_shift`, `mission_limit`, `pressure_per_turn`) uwzględniają cechy same. Tekst w UI nie może cytować samej stałej, którą zmienia cecha: limit misji to `mission_limit`, presja kaznodziejów `pressure_per_turn`, premia patrona `vassal_prestige`. Wzrost napięcia co turę liczy tylko `tension_step(religion, …)`; jednorazowych skoków (`Faction.add_tension`, np. po soborze) Cezaropapizm nie zmniejsza. Osłabienie z „Ziemi i Krwi” dotyczy uderzającego (`strike_factor` w `win_chance`), nigdy właściciela, który odbija swoją ziemię. Religia ze schizmy nie ma cechy. Nazwa i opis są w `UIConstants.TRAIT_INFO`, stan cechy gracza w `TraitTexts.status`; nowa cecha wymaga wpisu w `TRAIT_INFO`, a cecha z warunkiem albo licznikiem także gałęzi w `TraitTexts.status` (bez niej karta pokaże fałszywe „Działa zawsze.”). `test_random_games.gd` rozgrywa całe partie z losowym graczem każdą religią na trzech ziarnach i pilnuje reguł wsparcia i koalicji; gdy po zmianie liczb padnie asercja „w żadnej partii nie było…”, dobierz inne ziarna albo dodaj kolejne, nie usuwaj jej. Etap 8b: własną akcję religii (`Religion.action_id`; religia ze schizmy jej nie ma) wykonuje tylko `OwnActionManager.use`, wspólnie dla gracza i NPC; bramką jest `block_reason(state, religion, target_id)`, a koszty i przerwy są w `COSTS` i `COOLDOWNS`. Wyjątek: Sobór cesarski idzie przez `DoctrineManager.perform` z `ACTION_IMPERIAL_COUNCIL`, bo zajmuje akcję doktrynalną tury; jego bramką jest `DoctrineManager.block_reason`. `action_ready_turn`, `army_bonus_until` i `Province.protected_until` to granice wyłączne. Każda nowa droga dodawania presji musi pominąć prowincję z `is_protected`. Siła armii zależy od prestiżu, więc koszt Wezwania Ummy oddaje jej `army_prestige`, dopóki działa premia. Misja Ojca Pustyni (`PreacherMission.is_desert_father`) nie liczy się do limitu misji. NPC działają na początku `process_turn` (`_npc_use_own_actions`), żeby premie trwały u nich tyle co u gracza; powód i cel wybiera `AIManager.choose_own_action`, los `should_use_own_action`. Test z całymi turami, który bada zaufanie, współpracę, presję, prestiż, napięcie frakcji, osie albo bitwy NPC, wyłącza akcje przez `should_use_own_action`. Nowa akcja wymaga `action_id` w `data/religions_historical.json`, wpisów w `COSTS`, `COOLDOWNS` i `UIConstants.ACTION_INFO`, gałęzi w `OwnActionManager.block_reason` i `use` (bez nich `use` pobiera koszt i nic nie robi) oraz w `AIManager.choose_own_action` (bez niej NPC używa akcji bez powodu), tekstów powodów w `OwnActionTexts.BLOCK_TEXTS` i gałęzi w `_ready_text`. Akcja bez celu z własnym powodem blokady trafia też do listy w `OwnActionTexts.status`. Akcja z celem wymaga wpisu w `OwnActionCard.TARGET_TABS` i przycisku w docelowym oknie. Akcja zaczepna wobec innej religii musi w `_npc_use_own_actions` respektować `_is_held_back` i `_only_target` (dziś robi to tylko Ojciec Pustyni). Karta wyboru religii ledwie mieści się w oknie 1280x720, więc dłuższy opis cechy albo akcji może ją przepełnić (pilnuje tego `test_every_card_fits_in_the_smallest_window`).
````

- [ ] **Step 5: TEST.** Oczekiwane: 105 skryptów, 1699 testów, wszystkie przechodzą.

- [ ] **Step 6: Commit** (tylko `CLAUDE.md`): `docs: nowe układy okien w CLAUDE.md`
