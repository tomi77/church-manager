# Menu gry i zakończenie partii — plan wdrożenia

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Gracz może w każdej chwili zakończyć partię, wrócić do wyboru religii albo wyjść z gry.

**Architecture:** `GameMenu` to okienko z dwiema stronami (menu i pytanie), które tylko wysyła sygnały. `MainShell` decyduje, kiedy wolno je otworzyć, i traktuje je jak pozostałe okienka: wyłącza fokus pod spodem i blokuje drugie kliknięcie. Zakończenie partii idzie tą samą drogą co „Nowa gra”. Zasady gry się nie zmieniają.

**Tech Stack:** Godot 4.8, GDScript 2.0, GUT.

**Spec:** `docs/superpowers/specs/26-game-menu-design.md`.

## Założenia

1. **„☰” jest ostatnim przyciskiem paska** także dla klawiatury: Tab z „Zakończ turę” idzie na „☰”, a dopiero stamtąd do otwartego okna. To jedno naciśnięcie więcej niż dziś.
2. **Nieaktywny „Zakończ turę” wypada z drogi Tab zawsze,** a nie tylko przy otwartym oknie.
3. **„Anuluj” wraca do menu,** nie od razu do gry.
4. **Pokonany gracz, który tylko obserwuje partię, kończy ją bez pytania,** tak jak dziś przez „Nowa gra”.

## Zasady

- Identyfikatory po angielsku, teksty UI, komentarze i commity po polsku z pełnymi znakami. Wcięcia tabulatorami. Węzły przez `%Name`. Sygnały przez `emit_signal("nazwa")`.
- Bloki `diff` są względem stanu po poprzednim zadaniu i pochodzą wprost z gita. Zapisz blok do pliku i nałóż przez `git apply PLIK`. Nowe pliki, także `.uid`, też są w blokach i mają zostać bez zmian po `--import`.
- Każdy commit kończy się pustą linią i stopką `Co-Authored-By` z instrukcji atrybucji sesji.
- `cmux-assets/` nie trafia do repo.
- **TEST** oznacza pełny zestaw w sześciu procesach naraz. Nigdy nie uruchamiaj dwóch zestawów jednocześnie:

```bash
L=/tmp/s26-gut; mkdir -p /tmp/s26-gut; find $L -name '*.log' -delete; find tests/ui -name 'test_*.gd' | sort | sed 's|^|res://|' > $L/ui.txt; (godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests/engine -gexit > $L/engine.log 2>&1 & for i in 0 1 2 3 4; do T=$(awk "NR%5==$i" $L/ui.txt | paste -sd, -); godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gexit "-gtest=$T" > $L/ui$i.log 2>&1 & done; wait); grep -hE 'SCRIPT ERROR|Parse Error|Failed\]' $L/*.log | sort | uniq -c; cat $L/*.log | awk '/^Scripts/{s+=$2} /^Tests/{t+=$2} /^Passing Tests/{p+=$3} END{print "SUMA skrypty",s,"testy",t,"przechodzi",p}'
```

GUT po cichu pomija plik, który się nie parsuje, więc zawsze porównuj liczbę skryptów i testów z podaną w kroku. Stan wyjściowy: 105 skryptów, 1707 testów.

## Pliki

| Plik | Odpowiedzialność |
|---|---|
| `scripts/ui/dialogs/GameMenu.gd`, `.tscn` | dwie strony okienka, pytanie, Esc w okienku |
| `scripts/ui/MainShell.gd` | kiedy menu wolno otworzyć, fokus, blokada kliknięć, zakończenie i wyjście |
| `scripts/ui/Header.gd`, `.tscn` | przycisk „☰” i droga klawiatury po pasku |
| `scripts/ui/map/MapCanvas.gd`, `MapTab.gd` | `release_press`: mapa zapomina wciśnięty przycisk myszy |
| `scripts/ui/StartMenu.gd`, `.tscn` | „Wyjdź z gry” na ekranie startowym |

## Chunk 1: całość

### Task 1: Menu gry

**Files:**
- `scenes/ui/Header.tscn`
- `scenes/ui/dialogs/GameMenu.tscn`
- `scripts/ui/Header.gd`
- `scripts/ui/MainShell.gd`
- `scripts/ui/dialogs/GameMenu.gd`
- `scripts/ui/dialogs/GameMenu.gd.uid`
- `scripts/ui/map/MapCanvas.gd`
- `scripts/ui/map/MapTab.gd`
- `tests/ui/test_game_menu.gd`
- `tests/ui/test_game_menu.gd.uid`
- `tests/ui/test_header.gd`
- `tests/ui/test_map_layout.gd`

- [ ] **Step 1: Nałóż testy**

````diff
diff --git a/tests/ui/test_game_menu.gd b/tests/ui/test_game_menu.gd
new file mode 100644
index 0000000..07095ed
--- /dev/null
+++ b/tests/ui/test_game_menu.gd
@@ -0,0 +1,245 @@
+extends GutTest
+
+# Menu gry (spec 26): Esc i „☰”, potwierdzenie, powrót na ekran startowy.
+
+const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
+const GameStateScript := preload("res://scripts/engine/GameState.gd")
+const InputGuard := preload("res://tests/ui/input_guard.gd")
+
+# Prawdziwa powłoka, tylko bez zmiany sceny i bez zamykania programu.
+class QuietShell extends MainShell:
+	var starts: int = 0
+	var quits: int = 0
+
+	func _open_start_screen() -> void:
+		starts += 1
+
+	func _quit_game() -> void:
+		quits += 1
+
+var _shell: QuietShell
+var _state: Node
+
+func before_each() -> void:
+	var viewport := SubViewport.new()
+	viewport.size = Vector2i(1280, 720)
+	add_child_autofree(viewport)
+	_state = GameStateScript.new()
+	add_child_autofree(_state)
+	_state.initialize("islam", ReligionLoader.load_from_file("res://data/religions_historical.json"),
+		ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json"))
+	var scene: Control = MainShellScene.instantiate()
+	scene.set_script(QuietShell)
+	_shell = scene
+	viewport.add_child(_shell)
+	_shell.bind_state(_state)
+	await _settle()
+
+func _settle() -> void:
+	for i in 4:
+		await get_tree().process_frame
+
+func _key(code: Key) -> void:
+	for down: bool in [true, false]:
+		var event := InputEventKey.new()
+		event.keycode = code
+		event.pressed = down
+		_shell.get_viewport().push_input(event, true)
+
+func _click(button: Control) -> void:
+	_click_at(button.get_global_rect().get_center())
+
+func _click_at(at: Vector2) -> void:
+	for down: bool in [true, false]:
+		var event := InputEventMouseButton.new()
+		event.position = at
+		event.button_index = MOUSE_BUTTON_LEFT
+		event.pressed = down
+		_shell.get_viewport().push_input(event, true)
+
+func _bar_button(name_: String) -> Button:
+	return _shell.get_node("%Header").get_node("%" + name_)
+
+func _button(name_: String) -> Button:
+	return _shell._menu.get_node("%" + name_)
+
+func _focused() -> Control:
+	return _shell.get_viewport().gui_get_focus_owner()
+
+func _open() -> void:
+	_click(_bar_button("GameMenuButton"))
+	await _settle()
+
+# Klika przycisk menu i czeka, aż nowa treść okienka przyjmie kliknięcia.
+func _ask(name_: String) -> void:
+	_click(_button(name_))
+	await InputGuard.wait_out(_shell)
+
+func test_the_bar_button_opens_the_menu_with_resume_focused() -> void:
+	await _open()
+	assert_not_null(_shell._menu)
+	assert_eq(_focused(), _button("ResumeButton"))
+	assert_false(_button("CancelButton").is_visible_in_tree())
+
+func test_escape_first_closes_what_is_open_and_then_shows_the_menu() -> void:
+	var map_tab: MapTab = _shell.get_node("%MapTab")
+	_shell.set_current_tab("faith")
+	_key(KEY_ESCAPE)
+	assert_false(_shell.get_node("%GameWindow").visible)
+	assert_null(_shell._menu)
+	map_tab.open_province("mekka")
+	_key(KEY_ESCAPE)
+	assert_false(map_tab.has_open_province())
+	assert_null(_shell._menu)
+	_key(KEY_ESCAPE)
+	assert_not_null(_shell._menu)
+
+func test_escape_goes_back_from_the_question_and_then_to_the_game() -> void:
+	_bar_button("EndTurnButton").grab_focus()
+	_key(KEY_ESCAPE)
+	await _ask("EndGameButton")
+	_key(KEY_ESCAPE)
+	assert_true(_button("ResumeButton").is_visible_in_tree())
+	_key(KEY_ESCAPE)
+	assert_not_null(_shell._menu, "w czasie blokady Esc nie działa")
+	await InputGuard.wait_out(_shell)
+	assert_eq(_focused(), _button("ResumeButton"))
+	_key(KEY_ESCAPE)
+	assert_null(_shell._menu)
+	await InputGuard.wait_out(_shell)
+	assert_eq(_focused(), _bar_button("EndTurnButton"), "fokus wraca tam, gdzie był")
+	assert_eq(_shell.starts + _shell.quits, 0)
+
+func test_both_ways_out_ask_first() -> void:
+	for way: Array in [["EndGameButton", "Zakończ partię"], ["QuitButton", "Wyjdź z gry"]]:
+		await _open()
+		await _ask(way[0])
+		assert_eq(_focused(), _button("CancelButton"), way[1])
+		assert_eq(_button("ConfirmButton").text, way[1])
+		assert_eq(_shell.starts + _shell.quits, 0, way[1])
+		await _ask("CancelButton")
+		assert_eq(_focused(), _button("ResumeButton"), way[1])
+		_click(_button("ResumeButton"))
+		await InputGuard.wait_out(_shell)
+		assert_null(_shell._menu)
+
+func test_quit_closes_the_program_and_keeps_the_game() -> void:
+	await _open()
+	await _ask("QuitButton")
+	_click(_button("ConfirmButton"))
+	assert_eq([_shell.quits, _shell.starts], [1, 0])
+	assert_eq(_state.player_religion_id, "islam")
+
+func test_ending_the_game_clears_the_whole_state() -> void:
+	_bar_button("EndTurnButton").emit_signal("pressed")
+	await InputGuard.wait_out(_shell)
+	if _shell._summary_dialog != null:
+		_shell._on_summary_closed()
+		await InputGuard.wait_out(_shell)
+	_shell._close_war_dialog()
+	assert_eq(_state.current_turn, 2)
+	_state.next_proposal_turn = 9	# tych pól jedna tura nie rusza
+	_state.proposal_refused_until["zoroastrianism"] = 9
+	_state.coalition_invite_after["zoroastrianism"] = 9
+	_state.provoked_by_player["zoroastrianism"] = true
+	await _open()
+	await _ask("EndGameButton")
+	_click(_button("ConfirmButton"))
+	assert_eq([_shell.quits, _shell.starts], [0, 1])
+	var fresh: Node = autofree(GameStateScript.new())
+	for property: Dictionary in fresh.get_property_list():
+		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
+			assert_eq(_state.get(property["name"]), fresh.get(property["name"]), property["name"])
+
+func test_a_double_click_or_double_enter_never_ends_the_game() -> void:
+	await _open()
+	var at := _button("EndGameButton").get_global_rect().get_center()
+	_click_at(at)
+	InputGuard.hold(_shell)
+	await _settle()
+	for name_: String in ["ConfirmButton", "CancelButton"]:	# gdziekolwiek wypadnie drugi klik
+		_click(_button(name_))
+	_key(KEY_ENTER)
+	assert_true(_button("ConfirmButton").is_visible_in_tree())
+	assert_eq(_shell.starts, 0)
+
+func test_a_double_click_on_resume_does_not_reach_the_map() -> void:
+	await _open()
+	var at := _button("ResumeButton").get_global_rect().get_center()
+	_click_at(at)
+	InputGuard.hold(_shell)
+	_click_at(at)
+	await _settle()
+	assert_null(_shell._menu)
+	assert_false(_shell.get_node("%MapTab").has_open_province())
+
+func test_a_mouse_button_held_while_the_menu_opens_does_not_click_the_map() -> void:
+	var map: MapView = _shell.get_node("%MapTab").get_node("%MapView")
+	map.reveal("mekka")
+	var at := map.global_position + map.to_view(MapGeometry.shared().town("mekka"))
+	for held: bool in [false, true]:	# bez Esc to samo kliknięcie otwiera prowincję
+		for down: bool in [true, false]:
+			var event := InputEventMouseButton.new()
+			event.position = at
+			event.button_index = MOUSE_BUTTON_LEFT
+			event.pressed = down
+			_shell.get_viewport().push_input(event, true)
+			if down and held:
+				_key(KEY_ESCAPE)
+				assert_not_null(_shell._menu)
+		assert_eq(_shell.get_node("%MapTab").has_open_province(), not held)
+		_shell.get_node("%MapTab").close_panel()
+		await InputGuard.wait_out(_shell)
+
+func test_a_decided_game_ends_without_a_question() -> void:
+	for case: String in ["wygrana", "klęska"]:
+		if case == "klęska":
+			_state.game_outcome = null
+			_state.get_player_religion().defeated_at_turn = 5
+		else:
+			_state.game_outcome = GameOutcome.new()
+		_shell.refresh()
+		await _settle()
+		_key(KEY_ESCAPE)
+		_click(_bar_button("GameMenuButton"))
+		_shell._open_menu()
+		assert_null(_shell._menu, "%s: pod okienkiem końca gry menu się nie otwiera" % case)
+		_shell._active_dialog.press_close()
+		await _settle()
+		await _open()
+		_click(_button("QuitButton"))
+		assert_eq(_shell.quits, 1, case)
+		_shell.quits = 0
+		_key(KEY_ESCAPE)
+		await InputGuard.wait_out(_shell)
+	await _open()
+	_click(_button("EndGameButton"))
+	assert_eq(_shell.starts, 1)
+
+func test_the_menu_does_not_open_under_a_decision_a_summary_or_the_guard() -> void:
+	_shell._block_input_briefly()
+	InputGuard.hold(_shell)
+	_key(KEY_ESCAPE)
+	_shell._open_menu()
+	assert_null(_shell._menu, "blokada")
+	await InputGuard.wait_out(_shell)
+	_shell._pending_summary = {"own": ["Coś się stało."], "world": []}
+	_shell.refresh()
+	assert_not_null(_shell._summary_dialog)
+	_key(KEY_ESCAPE)
+	_shell._open_menu()
+	assert_null(_shell._menu, "podsumowanie tury")
+	_shell._on_summary_closed()
+	await InputGuard.wait_out(_shell)
+	_state.pending_condemnations.append({"from_id": "zoroastrianism", "target_id": "eastern_christianity"})
+	_shell._open_war_dialog().show_condemnation(_state.pending_condemnations[0])
+	_shell._update_keyboard_lock()
+	_key(KEY_ESCAPE)
+	_shell._open_menu()
+	assert_null(_shell._menu, "decyzja")
+
+func test_the_keyboard_stays_in_the_menu() -> void:
+	await _open()
+	for code: Key in [KEY_TAB, KEY_TAB, KEY_TAB, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
+		_key(code)
+		assert_true(_shell._menu.is_ancestor_of(_focused()), OS.get_keycode_string(code))
diff --git a/tests/ui/test_game_menu.gd.uid b/tests/ui/test_game_menu.gd.uid
new file mode 100644
index 0000000..6145e96
--- /dev/null
+++ b/tests/ui/test_game_menu.gd.uid
@@ -0,0 +1 @@
+uid://dldjefsaf3t0r
diff --git a/tests/ui/test_header.gd b/tests/ui/test_header.gd
index 5c62838..0df1d97 100644
--- a/tests/ui/test_header.gd
+++ b/tests/ui/test_header.gd
@@ -111,5 +111,5 @@ func test_top_bar_fits_the_smallest_window() -> void:
 		assert_lte(shell.get_node("%TopBar").get_combined_minimum_size().x, 1280.0, name_)
 		var h: Header = shell.get_node("%Header")
 		assert_lte(h.get_node("%WarsLabel").get_global_rect().end.x, shell.get_node("%TabBar").global_position.x, name_)
-		assert_lte(h.get_node("%EndTurnButton").get_global_rect().end.x, shell.global_position.x + 1280.0, name_)
+		assert_lte(h.get_node("%GameMenuButton").get_global_rect().end.x, shell.global_position.x + 1280.0, name_)
 		assert_eq(h.get_node("%NameLabel").tooltip_text, name_)
diff --git a/tests/ui/test_map_layout.gd b/tests/ui/test_map_layout.gd
index 57fb414..d1007b9 100644
--- a/tests/ui/test_map_layout.gd
+++ b/tests/ui/test_map_layout.gd
@@ -208,9 +208,11 @@ func test_the_keyboard_goes_from_the_bar_to_the_window() -> void:
 	var shell := await _shell(Vector2i(1280, 720))
 	var end_turn: Button = shell.get_node("%Header").get_node("%EndTurnButton")
 	shell.set_current_tab("faith")
-	assert_eq(end_turn.find_next_valid_focus(), shell.get_node("%WindowCloseButton"))
+	var menu: Button = shell.get_node("%Header").get_node("%GameMenuButton")
+	assert_eq(end_turn.find_next_valid_focus(), menu)
+	assert_eq(menu.find_next_valid_focus(), shell.get_node("%WindowCloseButton"))
 	shell.set_current_tab(UITabBar.MAP)
-	assert_ne(end_turn.find_next_valid_focus(), shell.get_node("%WindowCloseButton"))
+	assert_ne(menu.find_next_valid_focus(), shell.get_node("%WindowCloseButton"))
 
 func _key(code: Key, shift := false) -> Control:
 	for down in [true, false]:
@@ -221,12 +223,13 @@ func _key(code: Key, shift := false) -> Control:
 		_tab.get_viewport().push_input(event, true)
 	return _tab.get_viewport().gui_get_focus_owner()
 
-# Wiara, Świat, Frakcje, Zakończ turę.
+# Wiara, Świat, Frakcje, Zakończ turę, ☰.
 func _bar(shell: MainShell) -> Array[Control]:
 	var row: Array[Control] = []
 	for path: String in ["%FaithButton", "%WorldButton", "%FactionsButton"]:
 		row.append(shell.get_node("%TabBar").get_node(path))
-	row.append(shell.get_node("%Header").get_node("%EndTurnButton"))
+	for path: String in ["%EndTurnButton", "%GameMenuButton"]:
+		row.append(shell.get_node("%Header").get_node(path))
 	return row
 
 # Tab od Wiary aż z powrotem do niej; oddaje odwiedzone kontrolki po kolei.
@@ -266,9 +269,9 @@ func test_arrows_walk_the_bar_and_stop_at_its_ends() -> void:
 		shell.set_current_tab(tab)
 		await _settle()
 		row[0].grab_focus()
-		for i: int in [1, 2, 3, 3]:
+		for i: int in [1, 2, 3, 4, 4]:
 			assert_eq(_key(KEY_RIGHT), row[i], "%s: w prawo" % tab)
-		for i: int in [2, 1, 0, 0]:
+		for i: int in [3, 2, 1, 0, 0]:
 			assert_eq(_key(KEY_LEFT), row[i], "%s: w lewo" % tab)
 
 # Po końcu gry „Zakończ turę” jest nieaktywny, a okna nadal można przeglądać.
@@ -283,13 +286,21 @@ func test_a_disabled_end_turn_does_not_cut_off_the_window() -> void:
 		if child is GameOverDialog:
 			child.emit_signal("closed")
 	assert_true(shell.is_end_turn_disabled())
-	var row := _bar(shell).slice(0, 3)
+	var row := _bar(shell)
+	var end_turn: Control = row.pop_at(3)
 	for tab: String in UITabBar.TABS:
 		shell.set_current_tab(tab)
 		await _settle()
 		_assert_round(shell, row, tab)
-	row[2].grab_focus()
-	assert_eq(_key(KEY_RIGHT), row[2], "w prawo nie ma dokąd")
+	for tab: String in [UITabBar.MAP, "faith"]:
+		shell.set_current_tab(tab)
+		row[2].grab_focus()
+		assert_eq(_key(KEY_RIGHT), row[3], "w prawo omija nieaktywny przycisk")
+		assert_eq(_key(KEY_LEFT), row[2])
+		assert_eq(_key(KEY_TAB), row[3])
+		assert_eq(_key(KEY_TAB, true), row[2])
+		end_turn.grab_focus()
+		assert_eq(_key(KEY_TAB), row[3], "fokus mógł zostać na nieaktywnym")
 
 var _view_before: Array = []
 
@@ -626,15 +637,15 @@ func test_going_to_diplomacy_keeps_the_province_in_sight() -> void:
 # Otwarta prowincja jest dla klawiatury tym samym, co otwarte okno: z paska wchodzi się od razu na jej ×.
 func test_tab_goes_from_the_bar_to_the_open_province() -> void:
 	var shell := await _shell(Vector2i(1280, 720))
-	var end_turn: Button = shell.get_node("%Header").get_node("%EndTurnButton")
+	var menu: Button = shell.get_node("%Header").get_node("%GameMenuButton")
 	_tab.open_province("aleksandria")
 	await _settle()
 	assert_eq(_panel.get_node("%TitleLabel").text, "Aleksandria")
-	end_turn.grab_focus()
+	menu.grab_focus()
 	assert_eq(_key(KEY_TAB), _tab.close_button())
-	assert_eq(_key(KEY_TAB, true), end_turn)
+	assert_eq(_key(KEY_TAB, true), menu)
 	_tab.close_panel()
-	assert_ne(end_turn.find_next_valid_focus(), _tab.close_button())
+	assert_ne(menu.find_next_valid_focus(), _tab.close_button())
 
 # Przycisk, który był wciśnięty, znika razem z decyzją; fokus zostaje w tym samym oknie.
 func test_the_focus_stays_in_the_window_after_a_decision() -> void:
````

- [ ] **Step 2: Sprawdź, że nie przechodzą**

Run: `godot --headless --path . --import`, potem `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gtest=res://tests/ui/test_game_menu.gd -gexit`
Expected: błędy, bo `MainShell` nie ma `_menu`, a pasek przycisku `%GameMenuButton`.

- [ ] **Step 3: Nałóż kod**

````diff
diff --git a/scenes/ui/Header.tscn b/scenes/ui/Header.tscn
index d5b11a3..942a0be 100644
--- a/scenes/ui/Header.tscn
+++ b/scenes/ui/Header.tscn
@@ -40,3 +40,10 @@ text = "Zakończ turę →"
 theme_type_variation = &"PrimaryButton"
 size_flags_vertical = 4
 custom_minimum_size = Vector2(160, 38)
+
+[node name="GameMenuButton" type="Button" parent="."]
+unique_name_in_owner = true
+text = "☰"
+tooltip_text = "Menu gry (Esc)"
+size_flags_vertical = 4
+custom_minimum_size = Vector2(44, 38)
diff --git a/scenes/ui/dialogs/GameMenu.tscn b/scenes/ui/dialogs/GameMenu.tscn
new file mode 100644
index 0000000..b330dd5
--- /dev/null
+++ b/scenes/ui/dialogs/GameMenu.tscn
@@ -0,0 +1,60 @@
+[gd_scene load_steps=2 format=3]
+
+[ext_resource type="Script" path="res://scripts/ui/dialogs/GameMenu.gd" id="1"]
+
+[node name="GameMenu" type="Control"]
+script = ExtResource("1")
+anchor_right = 1.0
+anchor_bottom = 1.0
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
+custom_minimum_size = Vector2(420, 0)
+
+[node name="MenuPage" type="VBoxContainer" parent="Center/Panel"]
+unique_name_in_owner = true
+theme_override_constants/separation = 10
+
+[node name="MenuTitle" type="Label" parent="Center/Panel/MenuPage"]
+theme_type_variation = &"Heading"
+text = "Menu gry"
+
+[node name="ResumeButton" type="Button" parent="Center/Panel/MenuPage"]
+unique_name_in_owner = true
+text = "Wróć do gry"
+theme_type_variation = &"PrimaryButton"
+
+[node name="EndGameButton" type="Button" parent="Center/Panel/MenuPage"]
+unique_name_in_owner = true
+text = "Zakończ partię"
+
+[node name="QuitButton" type="Button" parent="Center/Panel/MenuPage"]
+unique_name_in_owner = true
+text = "Wyjdź z gry"
+
+[node name="ConfirmPage" type="VBoxContainer" parent="Center/Panel"]
+unique_name_in_owner = true
+theme_override_constants/separation = 10
+
+[node name="ConfirmTitle" type="Label" parent="Center/Panel/ConfirmPage"]
+unique_name_in_owner = true
+theme_type_variation = &"Heading"
+
+[node name="ConfirmBody" type="Label" parent="Center/Panel/ConfirmPage"]
+text = "Partia przepadnie, bo gra jej nie zapisuje."
+autowrap_mode = 3
+
+[node name="ConfirmButton" type="Button" parent="Center/Panel/ConfirmPage"]
+unique_name_in_owner = true
+
+[node name="CancelButton" type="Button" parent="Center/Panel/ConfirmPage"]
+unique_name_in_owner = true
+text = "Anuluj"
diff --git a/scripts/ui/Header.gd b/scripts/ui/Header.gd
index b96f18a..6460fe3 100644
--- a/scripts/ui/Header.gd
+++ b/scripts/ui/Header.gd
@@ -2,6 +2,7 @@ class_name Header
 extends HBoxContainer
 
 signal turn_ended
+signal menu_requested
 
 const NAME_MAX_WIDTH := 300.0	# dłuższa nazwa jest przycinana, żeby zmieściły się przyciski okien
 
@@ -11,11 +12,13 @@ const NAME_MAX_WIDTH := 300.0	# dłuższa nazwa jest przycinana, żeby zmieści
 @onready var _prestige: Label = %PrestigeLabel
 @onready var _wars: Label = %WarsLabel
 @onready var _end_turn_btn: Button = %EndTurnButton
+@onready var _menu_btn: Button = %GameMenuButton
 
 var state: Node = null
 
 func _ready() -> void:
 	_end_turn_btn.pressed.connect(_on_end_turn_pressed)
+	_menu_btn.pressed.connect(func() -> void: emit_signal("menu_requested"))
 
 func bind_state(s: Node) -> void:
 	state = s
@@ -69,24 +72,29 @@ func set_end_turn_enabled(enabled: bool) -> void:
 func is_end_turn_disabled() -> bool:
 	return _end_turn_btn.disabled if is_inside_tree() else false
 
-# Klawiatura na pasku (spec 25). Strzałki chodzą po przyciskach okien i „Zakończ turę”, a nie na mapę.
-# Przy otwartym oknie Tab z końca paska prowadzi prosto do niego, a nie przez wszystkie miasta mapy;
-# nieaktywny „Zakończ turę” wypada z tej drogi. window_close == null: żadne okno nie jest otwarte.
+# Klawiatura na pasku (spec 25). Strzałki chodzą po przyciskach okien, „Zakończ turę” i „☰”, a nie na mapę.
+# Przy otwartym oknie Tab z „☰” prowadzi prosto do niego, a nie przez wszystkie miasta mapy;
+# nieaktywny „Zakończ turę” wypada z drogi. window_close == null: żadne okno nie jest otwarte.
 func wire_keyboard(tab_buttons: Array[Button], window_close: Control) -> void:
 	var row := tab_buttons.duplicate()
-	row.append(_end_turn_btn)
-	var last: Button = tab_buttons[-1] if _end_turn_btn.disabled else _end_turn_btn
-	var end := row.find(last)
+	if not _end_turn_btn.disabled:
+		row.append(_end_turn_btn)
+	row.append(_menu_btn)
 	for i in row.size():
 		var button: Button = row[i]
+		var next: Button = row[mini(i + 1, row.size() - 1)]
 		button.focus_neighbor_left = button.get_path_to(row[maxi(i - 1, 0)])
-		button.focus_neighbor_right = button.get_path_to(row[i + 1] if i < end else button)
-		button.focus_next = NodePath()
+		button.focus_neighbor_right = button.get_path_to(next)
+		button.focus_next = button.get_path_to(next) if next != button else NodePath()
+	_menu_btn.focus_previous = _menu_btn.get_path_to(row[-2])
+	if _end_turn_btn.disabled:	# fokus mógł na nim zostać
+		_end_turn_btn.focus_neighbor_left = _end_turn_btn.get_path_to(tab_buttons[-1])
+		_end_turn_btn.focus_neighbor_right = _end_turn_btn.get_path_to(_menu_btn)
+		_end_turn_btn.focus_next = _end_turn_btn.get_path_to(_menu_btn)
 	if window_close == null:
 		return
-	last.focus_next = last.get_path_to(window_close)
-	_end_turn_btn.focus_next = _end_turn_btn.get_path_to(window_close)	# fokus mógł na nim zostać
-	window_close.focus_previous = window_close.get_path_to(last)
+	_menu_btn.focus_next = _menu_btn.get_path_to(window_close)
+	window_close.focus_previous = window_close.get_path_to(_menu_btn)
 
 # Polish plural: 0 → brak, 1 → wojna, 2-4 (except 12-14) → wojny, else → wojen.
 func _wars_label(n: int) -> String:
diff --git a/scripts/ui/MainShell.gd b/scripts/ui/MainShell.gd
index 92e3956..11da1ae 100644
--- a/scripts/ui/MainShell.gd
+++ b/scripts/ui/MainShell.gd
@@ -4,6 +4,7 @@ extends Control
 const GameOverDialogScene := preload("res://scenes/ui/dialogs/GameOverDialog.tscn")
 const WarDecisionDialogScene := preload("res://scenes/ui/dialogs/WarDecisionDialog.tscn")
 const TurnSummaryDialogScene := preload("res://scenes/ui/dialogs/TurnSummaryDialog.tscn")
+const GameMenuScene := preload("res://scenes/ui/dialogs/GameMenu.tscn")
 # Po decyzji pod kursorem ląduje następne okienko albo przycisk okna, a po turze
 # okienko dostaje fokus, więc drugie kliknięcie ani drugi Enter nie mogą w nie trafić.
 const DECISION_CLOSE_GUARD_SEC: float = 0.4
@@ -33,6 +34,8 @@ var _shown_defeat_modal: bool = false
 var _active_dialog: GameOverDialog = null
 var _war_dialog: WarDecisionDialog = null
 var _summary_dialog: TurnSummaryDialog = null
+var _menu: GameMenu = null
+var _focus_before_menu: Control = null
 var _pending_summary: Dictionary = {}	# czeka, aż gracz rozstrzygnie decyzje wojenne
 var _click_blocker: Control = null
 # „Zakończ turę” miał fokus: oddać go po blokadzie za ostatnim okienkiem tury.
@@ -61,6 +64,7 @@ func _ready() -> void:
 	# Po reakcji przyciski przeskakują, a obok płatnych leży darmowe Ignoruj.
 	_map_tab.province_defended.connect(func() -> void: _block_input_to(_map_tab.close_button()))
 	_header.turn_ended.connect(_on_turn_ended)
+	_header.menu_requested.connect(_open_menu)
 	_faith_tab.state_changed.connect(_on_world_state_changed)
 	# Pod kursorem ląduje następna idea, a decyzji nie da się cofnąć.
 	_faith_tab.idea_decided.connect(func() -> void: _block_input_to(_faith_tab.page_button()))
@@ -124,8 +128,7 @@ func _refresh_war_decision() -> void:
 		return
 	var player: Religion = state.get_player_religion()
 	# Po końcu gry i po klęsce gracz niczego już nie rozstrzyga, także w otwartym okienku.
-	var closed: bool = state.game_outcome != null or player == null or player.defeated_at_turn != -1
-	if closed:
+	if _is_decided():
 		_close_war_dialog()
 		_close_summary_dialog()
 		_pending_summary = {}
@@ -137,12 +140,17 @@ func _refresh_war_decision() -> void:
 	_wire_keyboard()
 	_update_keyboard_lock()
 
+# Partia skończona albo religia gracza pokonana.
+func _is_decided() -> bool:
+	var player: Religion = state.get_player_religion()
+	return state.game_outcome != null or player == null or player.defeated_at_turn != -1
+
 # Przyciemnienie zatrzymuje tylko mysz, więc wszystko pod okienkiem traci też fokus.
 # W czasie krótkiej blokady klawisze nie trafiają nigdzie, także w nowe okienko.
 func _update_keyboard_lock() -> void:
 	var modal: Control = _active_dialog if _active_dialog != null else _war_dialog
 	if modal == null:
-		modal = _summary_dialog
+		modal = _summary_dialog if _summary_dialog != null else _menu
 	for child: Node in get_children():
 		var control := child as Control
 		if control == null or control == _click_blocker:
@@ -159,8 +167,10 @@ func _update_keyboard_lock() -> void:
 		_active_dialog.focus_default_button()
 	elif _war_dialog != null:
 		_war_dialog.focus_first_option()
-	else:
+	elif _summary_dialog != null:
 		_summary_dialog.focus_close_button()
+	else:
+		_menu.focus_default_button()
 
 func _show_next_war_decision(player: Religion) -> void:
 	for event: DefeatEvent in state.pending_defeat_events:
@@ -282,8 +292,36 @@ func _show_player_defeat_dialog(player: Religion) -> void:
 func _on_new_game_pressed() -> void:
 	if state != null and state.has_method("reset"):
 		state.reset()
+	_open_start_screen()
+
+func _open_start_screen() -> void:
 	get_tree().change_scene_to_file("res://scenes/Main.tscn")
 
+func _quit_game() -> void:
+	get_tree().quit()
+
+# ---------- menu gry (spec 26) ----------
+
+func _open_menu() -> void:
+	if state == null or _click_blocker != null or _active_dialog != null or _war_dialog != null \
+			or _summary_dialog != null or _menu != null:
+		return
+	_focus_before_menu = get_viewport().gui_get_focus_owner()
+	_map_tab.release_press()	# Esc przy wciśniętym przycisku: puszczenie nie otworzy prowincji pod menu
+	_menu = GameMenuScene.instantiate()
+	_menu.needs_confirmation = not _is_decided()
+	add_child(_menu)
+	_menu.resumed.connect(_close_menu)
+	_menu.page_changed.connect(_block_input_briefly)
+	_menu.end_game_chosen.connect(_on_new_game_pressed)
+	_menu.quit_chosen.connect(_quit_game)
+	_update_keyboard_lock()
+
+func _close_menu() -> void:
+	_menu.queue_free()
+	_menu = null
+	_block_input_to(_focus_before_menu)	# pod „Wróć do gry” leży mapa
+
 func _close_game_over_dialog() -> void:
 	if _active_dialog != null:
 		_active_dialog.queue_free()
@@ -374,11 +412,16 @@ func _input(event: InputEvent) -> void:
 		_keyboard_used = event is InputEventKey
 
 # Pod okienkiem i w czasie blokady fokus jest wyłączony; wtedy Esc nie należy do okna.
+# Otwartą prowincję zamyka wcześniej MapTab, więc menu pokazuje się dopiero, gdy nic nie jest otwarte.
 func _unhandled_key_input(event: InputEvent) -> void:
-	if event.is_action_pressed("ui_cancel") and _window.visible \
-			and _window_close.get_focus_mode_with_override() != Control.FOCUS_NONE:
+	if not event.is_action_pressed("ui_cancel") \
+			or _window_close.get_focus_mode_with_override() == Control.FOCUS_NONE:
+		return
+	if _window.visible:
 		_close_window()
-		get_viewport().set_input_as_handled()
+	else:
+		_open_menu()
+	get_viewport().set_input_as_handled()
 
 func _on_turn_ended() -> void:
 	# Przed refresh(): tekst opisuje samą turę, bez tego, co gracz zrobi potem.
diff --git a/scripts/ui/dialogs/GameMenu.gd b/scripts/ui/dialogs/GameMenu.gd
new file mode 100644
index 0000000..d78cc5d
--- /dev/null
+++ b/scripts/ui/dialogs/GameMenu.gd
@@ -0,0 +1,57 @@
+class_name GameMenu
+extends Control
+
+# Menu gry: powrót, zakończenie partii i wyjście (spec 26). Pyta w tym samym okienku, bo partii nie da się odzyskać.
+
+signal resumed
+signal page_changed	# pod kursorem leżą teraz inne przyciski
+signal end_game_chosen
+signal quit_chosen
+
+var needs_confirmation: bool = true	# rozstrzygnięta partia nie ma czego stracić
+
+var _chosen: String = ""	# sygnał, który wyśle przycisk potwierdzenia
+
+@onready var _menu_page: Control = %MenuPage
+@onready var _confirm_page: Control = %ConfirmPage
+@onready var _confirm_title: Label = %ConfirmTitle
+@onready var _confirm: Button = %ConfirmButton
+@onready var _cancel: Button = %CancelButton
+@onready var _resume: Button = %ResumeButton
+
+func _ready() -> void:
+	%BackgroundDim.color = UIConstants.COLOR_MODAL_DIM
+	_resume.pressed.connect(func() -> void: emit_signal("resumed"))
+	%EndGameButton.pressed.connect(_choose.bind("end_game_chosen", "Zakończyć partię?", %EndGameButton.text))
+	%QuitButton.pressed.connect(_choose.bind("quit_chosen", "Wyjść z gry?", %QuitButton.text))
+	_confirm.pressed.connect(func() -> void: emit_signal(_chosen))
+	_cancel.pressed.connect(_show_page.bind(_menu_page))
+	_menu_page.visible = true
+	_confirm_page.visible = false
+
+func focus_default_button() -> void:
+	(_cancel if _confirm_page.visible else _resume).grab_focus()
+
+func _choose(signal_name: String, question: String, action_name: String) -> void:
+	if not needs_confirmation:
+		emit_signal(signal_name)
+		return
+	_chosen = signal_name
+	_confirm_title.text = question
+	_confirm.text = action_name
+	_show_page(_confirm_page)
+
+func _show_page(page: Control) -> void:
+	_menu_page.visible = page == _menu_page
+	_confirm_page.visible = page == _confirm_page
+	emit_signal("page_changed")
+
+# W czasie blokady kliknięć MainShell wyłącza fokus; wtedy Esc też nie działa.
+func _unhandled_key_input(event: InputEvent) -> void:
+	if not event.is_action_pressed("ui_cancel") or _resume.get_focus_mode_with_override() == Control.FOCUS_NONE:
+		return
+	get_viewport().set_input_as_handled()
+	if _confirm_page.visible:
+		_show_page(_menu_page)
+	else:
+		emit_signal("resumed")
diff --git a/scripts/ui/dialogs/GameMenu.gd.uid b/scripts/ui/dialogs/GameMenu.gd.uid
new file mode 100644
index 0000000..4836dff
--- /dev/null
+++ b/scripts/ui/dialogs/GameMenu.gd.uid
@@ -0,0 +1 @@
+uid://b1fqbf0hb7c3m
diff --git a/scripts/ui/map/MapCanvas.gd b/scripts/ui/map/MapCanvas.gd
index fe0d720..e4f3614 100644
--- a/scripts/ui/map/MapCanvas.gd
+++ b/scripts/ui/map/MapCanvas.gd
@@ -278,6 +278,10 @@ func _on_mouse_button(event: InputEventMouseButton) -> void:
 
 # Przeciąganie przerwane ukryciem mapy nie może trwać po powrocie.
 func _on_visibility_changed() -> void:
+	release_press()
+
+# Zapomina wciśnięty przycisk myszy: jego puszczenie nie będzie już kliknięciem ani końcem przeciągania.
+func release_press() -> void:
 	_pressed_at = Vector2.INF
 	_dragging = false
 	mouse_default_cursor_shape = Control.CURSOR_ARROW
diff --git a/scripts/ui/map/MapTab.gd b/scripts/ui/map/MapTab.gd
index 8499cb6..6b09930 100644
--- a/scripts/ui/map/MapTab.gd
+++ b/scripts/ui/map/MapTab.gd
@@ -64,6 +64,9 @@ func covered_right() -> float:
 func close_button() -> Button:
 	return _close_button
 
+func release_press() -> void:
+	_map_view.release_press()
+
 func focus_map() -> void:
 	_map_view.grab_focus()
 
````

- [ ] **Step 4: Sprawdź, że przechodzą**

Run: `godot --headless --path . --import`, potem równolegle:
- `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gtest=res://tests/ui/test_game_menu.gd -gexit` → 12/12
- `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gtest=res://tests/ui/test_map_layout.gd -gexit` → 39/39
- `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gtest=res://tests/ui/test_header.gd -gexit` → 9/9
- `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gtest=res://tests/ui/test_main_shell_game_over.gd -gexit` → 12/12

- [ ] **Step 5: TEST**

Expected: 106 skryptów, 1719 testów, wszystkie przechodzą, brak linii o błędach.

- [ ] **Step 6: Commit**

`git add` plików z listy; `feat(ui): menu gry i zakończenie partii (spec 26)`

### Task 2: „Wyjdź z gry” na ekranie startowym

**Files:**
- `scenes/ui/StartMenu.tscn`
- `scripts/ui/StartMenu.gd`
- `tests/ui/test_start_menu.gd`

- [ ] **Step 1: Nałóż test**

````diff
diff --git a/tests/ui/test_start_menu.gd b/tests/ui/test_start_menu.gd
index bb621b8..774cc7c 100644
--- a/tests/ui/test_start_menu.gd
+++ b/tests/ui/test_start_menu.gd
@@ -6,10 +6,14 @@ const InputGuard := preload("res://tests/ui/input_guard.gd")
 # Prawdziwy ekran, tylko bez zmiany sceny na końcu.
 class QuietMenu extends StartMenu:
 	var opened: int = 0
+	var quits: int = 0
 
 	func _open_game() -> void:
 		opened += 1
 
+	func _quit_game() -> void:
+		quits += 1
+
 func after_each() -> void:
 	GameState.reset()
 
@@ -237,3 +241,14 @@ func test_the_close_button_lies_inside_the_card() -> void:
 	await get_tree().process_frame
 	await get_tree().process_frame
 	assert_true(m.get_node("%Card").get_global_rect().encloses(m.get_node("%CloseButton").get_global_rect()))
+
+func test_the_quit_button_leaves_the_game_and_stays_clear_of_the_card() -> void:
+	var m := await _instance_menu()
+	var quit: Button = m.get_node("%QuitButton")
+	_click_name(m, "islam")
+	await get_tree().process_frame
+	assert_true(_card(m).visible)
+	assert_false(quit.get_global_rect().intersects(_card(m).get_global_rect()))
+	assert_true(Rect2(0, 0, 1280, 720).encloses(quit.get_global_rect()))
+	_click(m, quit.get_global_rect().get_center())
+	assert_eq(m.quits, 1)
````

- [ ] **Step 2: Sprawdź, że nie przechodzi**

Run: `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gtest=res://tests/ui/test_start_menu.gd -gexit`
Expected: błąd w `test_the_quit_button_leaves_the_game_and_stays_clear_of_the_card`, bo nie ma `%QuitButton`.

- [ ] **Step 3: Nałóż kod**

````diff
diff --git a/scenes/ui/StartMenu.tscn b/scenes/ui/StartMenu.tscn
index 572ac39..0b9f366 100644
--- a/scenes/ui/StartMenu.tscn
+++ b/scenes/ui/StartMenu.tscn
@@ -54,6 +54,18 @@ anchor_right = 1.0
 anchor_bottom = 1.0
 offset_left = -330.0
 
+[node name="QuitButton" type="Button" parent="."]
+unique_name_in_owner = true
+layout_mode = 1
+anchor_left = 1.0
+anchor_right = 1.0
+offset_left = -164.0
+offset_top = 20.0
+offset_right = -24.0
+offset_bottom = 58.0
+theme = ExtResource("5")
+text = "Wyjdź z gry"
+
 [node name="CloseButton" type="Button" parent="VBox/MapArea/Card/VBox/Title"]
 unique_name_in_owner = true
 custom_minimum_size = Vector2(36, 32)
diff --git a/scripts/ui/StartMenu.gd b/scripts/ui/StartMenu.gd
index c2b2a2c..56fa4b2 100644
--- a/scripts/ui/StartMenu.gd
+++ b/scripts/ui/StartMenu.gd
@@ -21,6 +21,7 @@ func _ready() -> void:
 	_map.religion_selected.connect(_on_religion_selected)
 	_map.selection_cleared.connect(close_card)
 	_close_button.pressed.connect(close_card)
+	%QuitButton.pressed.connect(_quit_game)	# bez pytania: nie ma tu czego stracić
 	_card.start_pressed.connect(_on_start_pressed)
 	_map.bind_state(_preview)
 	_map.grab_focus()	# Tab przechodzi stąd po nazwach religii
@@ -59,6 +60,9 @@ func _on_start_pressed() -> void:
 func _open_game() -> void:
 	get_tree().change_scene_to_file("res://scenes/ui/MainShell.tscn")
 
+func _quit_game() -> void:
+	get_tree().quit()
+
 func _start_game(religion_id: String) -> void:
 	var graph := _load_graph()
 	GameState.initialize(religion_id, _load_playable(graph), graph)
````

- [ ] **Step 4: Sprawdź, że przechodzi**

Run: `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gtest=res://tests/ui/test_start_menu.gd -gexit`
Expected: 21/21.

- [ ] **Step 5: TEST**

Expected: 106 skryptów, 1720 testów, wszystkie przechodzą.

- [ ] **Step 6: Commit**

`git add` plików z listy; `feat(ui): wyjście z gry na ekranie startowym (spec 26)`

### Task 3: Prawdziwe okno i dokumentacja

**Files:**
- `CLAUDE.md`
- `docs/superpowers/specs/25-panels-design.md`

- [ ] **Step 1: Zapisz skrypt sprawdzający** jako `/tmp/s26-window.gd` (poza repo):

````gdscript
extends SceneTree
# Spec 26: prawdziwe okno. godot --path . -s /tmp/s26-check.gd -- KATALOG SZEROKOŚĆ WYSOKOŚĆ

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

func _click(control: Control) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = control.get_global_rect().get_center()
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
	await _ready_for_input()

# Kliknięcia i klawisze czekają na koniec blokady, a nie na sam zegar.
func _ready_for_input() -> void:
	await create_timer(0.1).timeout
	for i in 2000:
		if not (current_scene is Control) or current_scene.get("_click_blocker") == null:
			break
		await process_frame
	await _frames(4)

func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)
	await _ready_for_input()

func _start(id: String) -> Control:
	var menu: Control = current_scene.get_node("StartMenu")
	menu.get_node("%ReligionMap")._select(id)
	await create_timer(0.55).timeout
	await _shot("start-" + id)
	await _click(menu.get_node("%Card").get_node("%StartButton"))
	await _frames(10)
	var gs: Node = root.get_node("GameState")
	_expect(gs.player_religion_id == id and gs.current_turn == 1, "nowa partia nie zaczyna się od zera: " + id)
	return current_scene

func _run(extent: Vector2i) -> void:
	create_timer(58.0).timeout.connect(func() -> void:
		print("BŁĄD ", _tag, ": sprawdzenie nie dobiegło końca")
		quit(1))
	await _frames(2)
	root.size = extent
	change_scene_to_file("res://scenes/Main.tscn")
	await _frames(5)
	await _shot("start")
	var gs: Node = root.get_node("GameState")
	var shell: Control = await _start("islam")
	var header: Control = shell.get_node("%Header")
	await _shot("gra")
	for i in 3:
		for j in 6:	# decyzje i podsumowanie po turze
			if shell._war_dialog != null:
				shell._war_dialog.queue_free()
				shell._war_dialog = null
				for list: Array in [gs.pending_defeat_events, gs.pending_peace_offers, gs.pending_support_calls,
						gs.pending_condemnations, gs.pending_coalition_invites, gs.pending_proposals]:
					list.clear()
				shell.refresh()
			elif shell._summary_dialog != null:
				await _click(shell._summary_dialog.get_node("%CloseButton"))
		if i < 2:
			await _click(header.get_node("%EndTurnButton"))
	_expect(gs.current_turn == 3, "tura: %d" % gs.current_turn)
	await _click(shell.get_node("%TabBar").get_node("%WorldButton"))
	_expect(shell.get_node("%GameWindow").visible, "okno Świat się nie otworzyło")
	await _key(KEY_ESCAPE)
	_expect(shell._menu == null and not shell.get_node("%GameWindow").visible, "Esc przy otwartym oknie otworzył menu")
	await _key(KEY_ESCAPE)
	_expect(shell._menu != null, "Esc nie otworzył menu")
	await _shot("menu")
	await _click(shell._menu.get_node("%QuitButton"))
	await _shot("pytanie-wyjscie")
	await _click(shell._menu.get_node("%CancelButton"))
	await _click(shell._menu.get_node("%ResumeButton"))
	_expect(shell._menu == null, "menu nie zniknęło")
	await _click(header.get_node("%GameMenuButton"))
	await _click(shell._menu.get_node("%EndGameButton"))
	await _shot("pytanie-koniec")
	await _click(shell._menu.get_node("%ConfirmButton"))
	await _frames(10)
	_expect(current_scene.has_node("StartMenu"), "nie wróciliśmy na start")
	_expect(gs.player_religion_id == "" and gs.current_turn == 1, "stan nie został wyczyszczony")
	await _shot("start-po-partii")
	shell = await _start("slavic_paganism")
	# Po wygranej i „Zamknij” menu nadal działa, bez pytania.
	gs.game_outcome = load("res://scripts/engine/GameOutcome.gd").new()
	gs.game_outcome.winner_id = "islam"
	gs.game_outcome.reason = "domination"
	shell.refresh()
	await _ready_for_input()
	await _click(shell._active_dialog.get_node("%CloseButton"))
	await _shot("po-koncu-gry")
	await _click(shell.get_node("%Header").get_node("%GameMenuButton"))
	await _click(shell._menu.get_node("%EndGameButton"))
	await _frames(10)
	_expect(current_scene.has_node("StartMenu"), "po końcu gry nie wróciliśmy na start")
	# Na końcu prawdziwe wyjście przyciskiem ekranu startowego.
	print("KONIEC ", _tag, " błędy: ", _errors)
	await _click(current_scene.get_node("StartMenu").get_node("%QuitButton"))
	print("BŁĄD ", _tag, ": „Wyjdź z gry” nie zamknęło programu")
````

- [ ] **Step 2: Uruchom go w obu rozmiarach naraz**

```bash
for s in "1280 720" "1600 900"; do godot --path . -s /tmp/s26-window.gd -- "$PWD/cmux-assets/spec-26-end-game" ${=s} 2>&1 | grep -E 'BŁĄD|KONIEC|ERROR|at:' & done; wait
```

Expected: dwie linie `KONIEC … błędy: 0` i nic więcej. Obejrzyj zrzuty: menu, oba pytania, pasek i ekran startowy z kartą. Nic nie może wystawać ani zachodzić na siebie.

- [ ] **Step 3: Nałóż zmiany w dokumentacji**

````diff
diff --git a/CLAUDE.md b/CLAUDE.md
index 273ad85..ccd9fbf 100644
--- a/CLAUDE.md
+++ b/CLAUDE.md
@@ -13,7 +13,7 @@ User-facing text, comments, commit messages, and specs are in **Polish**. Code i
 Test runner (GUT — Godot Unit Testing addon at `addons/gut/`):
 
 ```bash
-# Full suite (currently 1707 tests)
+# Full suite (currently 1720 tests)
 godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
 
 # Single test file (use res:// absolute path — relative names may not be picked up)
@@ -45,7 +45,8 @@ The engine layer is split into **data classes** (resources/data containers — `
 ### UI architecture
 
 - **`MainShell`** (`scripts/ui/MainShell.gd` + `.tscn`, spec 25) is the root Control. Od dołu: `MapTab` na całe okno (zawsze widoczny), `AlertBar` (ostrzeżenia), `GameWindow` z prawej (jedno okno naraz: `FaithTab`, `WorldTab` albo `FactionsTab`), `TopBar` z `Header` i `TabBar`, a nad nimi okienka. Tab IDs: `"faith" / "world" / "factions"`, a `"map"` (`UITabBar.MAP`) znaczy „żadne okno nie jest otwarte” i nie ma przycisku. Otwieranie i zamykanie idzie zawsze przez `set_current_tab`; okno i panel prowincji wykluczają się nawzajem (`MapTab.province_opened`).
-- **Klawiatura na pasku:** `Header.wire_keyboard` (woła go `MainShell._wire_keyboard` po zmianie okna i stanu „Zakończ turę”) ustawia kolejność Tab: Wiara → Świat → Frakcje → „Zakończ turę” → × otwartego okna → treść okna → Wiara, a Shift+Tab z × wraca na „Zakończ turę”. Strzałki lewo/prawo chodzą po tych czterech przyciskach i stają na końcach. Nieaktywny „Zakończ turę” wypada z drogi strzałek, a przy otwartym oknie także z drogi Tab; wtedy do × prowadzi „Frakcje”. Otwarta prowincja liczy się tak samo jak okno: Tab z paska prowadzi na jej ×.
+- **Klawiatura na pasku:** `Header.wire_keyboard` (woła go `MainShell._wire_keyboard` po zmianie okna i stanu „Zakończ turę”) ustawia kolejność Tab: Wiara → Świat → Frakcje → „Zakończ turę” → „☰” → × otwartego okna → treść okna → Wiara, a Shift+Tab z × wraca na „☰”. Strzałki lewo/prawo chodzą po tych pięciu przyciskach i stają na końcach. Nieaktywny „Zakończ turę” wypada z drogi strzałek i Tab. Otwarta prowincja liczy się tak samo jak okno: Tab z paska prowadzi na jej ×.
+- **Menu gry** (spec 26): `GameMenu` otwiera „☰” (`Header.menu_requested`) albo Esc, gdy nic innego nie jest otwarte (`MainShell._unhandled_key_input`; prowincję zamyka wcześniej `MapTab`). Nowe okienko na całą grę trzeba dopisać do warunku w `MainShell._open_menu` i do `_update_keyboard_lock`. Zakończenie partii i „Nowa gra” idą jedną drogą: `state.reset()`, potem `_open_start_screen`. `test_ending_the_game_clears_the_whole_state` porównuje każde pole `GameState` ze świeżym, więc nowe pole bez wpisu w `reset()` wykryje, o ile test zmieni jego wartość. Test, który kończy partię albo wychodzi z gry, podstawia skrypt z własnym `_open_start_screen` i `_quit_game` (wzór: `QuietShell` w `test_game_menu.gd`).
 - **Miejsce na mapie:** to, co leży nad mapą, zgłasza jej zasłonięty brzeg przez `MapTab.set_covered_top` / `set_covered_right`; `MapCanvas.free_room()` to część widoku, której nic nie zasłania. Nowy pasek albo okno nad mapą też musi to zrobić, inaczej `reveal` pokaże miejsce pod nim.
 - **Ostrzeżenia:** `AlertBar` pokazuje tylko to, o czym jest co powiedzieć, a kliknięcie prowadzi do okna, religii albo prowincji (własne zwycięstwo to sam napis). Szerokość podaje mu `MainShell` przez `fit_to`, a mapa dostaje wysokość wierszy przez `set_alerts_height`, żeby pokazane miasto nie zostało pod nimi. Przejście, które podkłada nową treść pod kursor, musi iść przez `MainShell._go_to` (krótka blokada kliknięć i fokus w oknie).
 - **Styl „księga”:** są dwa motywy z tymi samymi odmianami: jasny `assets/ui/manuscript_theme.tres` (domyślny, okna) i ciemny `leather_theme.tres` (górny pasek, przyciski na mapie, tytuł ekranu startowego). Nowy kolor tekstu albo tła dopisz do `test_theme_contrast.gd` (co najmniej 4,5:1, a 3:1 dla dużych nagłówków i nieaktywnych przycisków). Nie wpisuj kolorów pod ciemne tło na stałe w komponentach.
diff --git a/docs/superpowers/specs/25-panels-design.md b/docs/superpowers/specs/25-panels-design.md
index a82085e..a4b8bfc 100644
--- a/docs/superpowers/specs/25-panels-design.md
+++ b/docs/superpowers/specs/25-panels-design.md
@@ -1,6 +1,6 @@
 # Spec 25: Panele jako okna nad mapą
 
-Data: 2026-12-28. Status: projekt zatwierdzony przez użytkownika. Wdrożenie: 25a scalone do `master`, 25b wdrożone na gałęzi `spec-25-panels-b`.
+Data: 2026-12-28. Status: projekt zatwierdzony przez użytkownika. Wdrożenie: 25a i 25b scalone do `master`.
 
 ## Cel
 
@@ -67,7 +67,7 @@ Mapa w tle, górny pasek, pasek ostrzeżeń, otwieranie i zamykanie okien, styl
 
 ## Poza zakresem
 
-Zmiana języka oraz zakończenie partii z powrotem na ekran startowy: zgłoszone przez użytkownika 2026-12-28, do zaplanowania osobno.
+Zmiana języka (do zaplanowania osobno) oraz zakończenie partii z powrotem na ekran startowy (spec 26): zgłoszone przez użytkownika 2026-12-28.
 
 ## Ustalenia i znane usterki 25b
 
````

- [ ] **Step 4: Commit**

`git add CLAUDE.md docs/superpowers/specs/25-panels-design.md`; `docs: menu gry w CLAUDE.md, status specu 25`
