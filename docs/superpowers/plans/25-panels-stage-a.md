# Etap 25a: mapa w tle i okna w stylu księgi — plan wdrożenia

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Mapa wypełnia całe okno gry i jest zawsze widoczna, a Wiara, Świat, Frakcje i prowincja otwierają się jako pergaminowe okna z prawej.

**Architecture:** `MainShell` układa od dołu: `MapTab` na całe okno, nowy `AlertBar` z ostrzeżeniami, `GameWindow` z treścią zakładek i `TopBar` z `Header` i `TabBar`. Mapa zna zasłonięte brzegi (`covered_top`, `covered_right`) i pokazuje wybrane miejsca poza nimi. Dwa motywy mają te same odmiany: jasny dla okien, ciemny dla paska. Zasady gry się nie zmieniają.

**Tech Stack:** Godot 4.8, GDScript 2.0, GUT.

**Spec:** `docs/superpowers/specs/25-panels-design.md`, „Część 25a” i „Sprawdzenie”.

## Do decyzji użytkownika

Spec jest przyjęty. Plan rozstrzyga poniższe szczegóły; tak działa prototyp.

1. **Okno przylega do prawej krawędzi i do paska,** bez odstępu, który miała próbka stylu. Zajmuje połowę szerokości, najmniej 620 i najwięcej 720 px. Pojawia się od razu, bez animacji, tak jak dziś panel prowincji.
2. **Panel prowincji ma 356 px zamiast 330,** bo pasek przewijania dostał odstęp od liczb, a × jest teraz wewnątrz panelu.
3. **Otwarcie okna zamyka prowincję i odwrotnie.** Po zamknięciu okna poprzednia prowincja nie wraca.
4. **Ostrzeżenia, które można kliknąć:** napięta frakcja otwiera Frakcje, zwycięstwo rywala otwiera Świat na tej religii, a zagrożone prowincje pokazują się po kolei, jedna na kliknięcie. Własne zwycięstwo jest samym napisem bez ramki, z podpowiedzią, bo nie ma okna, do którego mogłoby prowadzić.
5. **Długa nazwa religii w pasku jest przycinana** do 300 px; pełna jest w podpowiedzi.
6. **Wiara, Świat i Frakcje mają układ przejściowy i się przewijają.** Wykres osi jest na końcu Wiary. Nowe układy robi 25b.
7. **Ekran wyboru religii** ma ciemne tło i pergaminową kartę; zawartość bez zmian.
8. **Po przejściu z ostrzeżenia albo przyciskiem dyplomacji kliknięcia nie działają przez 0,4 s,** żeby dwuklik nie wydał prestiżu. Otwarcie okna z górnego paska niczego nie blokuje.
9. **Mapa sięga pod ostrzeżenia,** ale pokazane miasto zawsze stoi obok nich.

## Zasady

- Identyfikatory po angielsku, teksty UI, komentarze i commity po polsku z pełnymi znakami. Wcięcia tabulatorami. Węzły przez `%Name`. Sygnały przez `emit_signal("nazwa")`.
- Bloki `diff` są względem stanu po poprzednim zadaniu i pochodzą wprost z gita. Zapisz blok do pliku i nałóż przez `git apply PLIK`. Nowe pliki, także `.uid`, też są w blokach.
- Pliki `.uid` z bloków muszą zostać bez zmian po `--import`.
- Każdy commit kończy się pustą linią i stopką `Co-Authored-By` z instrukcji atrybucji sesji.
- `cmux-assets/` nie trafia do repo. Task 5 zapisuje tam tylko `cmux-assets/spec-25-panels-a/`; reszty nie ruszaj.
- **PLIK** oznacza test jednego pliku: `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gtest=res://ŚCIEŻKA -gexit`.
- **TEST** oznacza pełny zestaw w sześciu procesach naraz (około minuty). Nigdy nie uruchamiaj dwóch zestawów jednocześnie:

```bash
L=/tmp/s25a-gut; mkdir -p /tmp/s25a-gut; find $L -name '*.log' -delete; find tests/ui -name 'test_*.gd' | sort | sed 's|^|res://|' > $L/ui.txt; (godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests/engine -gexit > $L/engine.log 2>&1 & for i in 0 1 2 3 4; do T=$(awk "NR%5==$i" $L/ui.txt | paste -sd, -); godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gexit "-gtest=$T" > $L/ui$i.log 2>&1 & done; wait); grep -hE 'SCRIPT ERROR|Parse Error|Failed\]' $L/*.log | sort | uniq -c; cat $L/*.log | awk '/^Scripts/{s+=$2} /^Tests/{t+=$2} /^Passing Tests/{p+=$3} END{print "SUMA skrypty",s,"testy",t,"przechodzi",p}'
```

GUT po cichu pomija plik, który się nie parsuje, więc zawsze porównuj liczbę skryptów i testów z podaną w kroku. Stan wyjściowy: 104 skrypty, 1661 testów.

## Pliki

| Plik | Odpowiedzialność |
|---|---|
| `assets/ui/manuscript_theme.tres`, `leather_theme.tres` | jasny i ciemny motyw |
| `scripts/ui/map/MapCanvas.gd` | zasłonięte brzegi mapy, `free_room()` |
| `scripts/ui/map/MapTab.gd` | mapa i panel prowincji |
| `scripts/ui/AlertBar.gd`, `.tscn` | ostrzeżenia i dokąd prowadzą |
| `scripts/ui/Header.gd`, `TabBar.gd` | górny pasek |
| `scripts/ui/MainShell.gd`, `.tscn` | układ, otwieranie i zamykanie okien |

## Chunk 1: Styl i miejsce na okna

### Task 1: Styl księgi

Dwa motywy z tymi samymi odmianami: jasny `manuscript_theme.tres` zostaje domyślny, ciemny `leather_theme.tres` dostają później górny pasek, a od razu przyciski na mapie i tytuł ekranu startowego. Kolory wpisane w `UIConstants` były dobrane do ciemnego tła, więc też się zmieniają. Pomocnicza `UIConstants.text_width` przyda się w Tasku 4.

**Files:**
- `assets/ui/leather_theme.tres`
- `assets/ui/manuscript_theme.tres`
- `scenes/ui/StartMenu.tscn`
- `scenes/ui/dialogs/GameOverDialog.tscn`
- `scenes/ui/map/CBPicker.tscn`
- `scenes/ui/map/MapView.tscn`
- `scenes/ui/world/AxisDeltaPicker.tscn`
- `scenes/ui/world/ConflictSection.tscn`
- `scripts/ui/ReligionCard.gd`
- `scripts/ui/UIConstants.gd`
- `scripts/ui/factions/FactionCard.gd`
- `scripts/ui/faith/AxisRadar.gd`
- `scripts/ui/world/AxisDeltaPicker.gd`
- `scripts/ui/world/RelationListItem.gd`
- `tests/ui/test_axis_delta_picker.gd`
- `tests/ui/test_axis_radar.gd`
- `tests/ui/test_faction_card.gd`
- `tests/ui/test_factions_tab.gd`
- `tests/ui/test_game_over_dialog.gd`
- `tests/ui/test_relation_list_item.gd`
- `tests/ui/test_theme_contrast.gd`
- `tests/ui/test_trait_card.gd`

- [ ] **Step 1: Testy.** Nałóż blok:

````diff
diff --git a/tests/ui/test_axis_delta_picker.gd b/tests/ui/test_axis_delta_picker.gd
index 7658e6e..7d39e73 100644
--- a/tests/ui/test_axis_delta_picker.gd
+++ b/tests/ui/test_axis_delta_picker.gd
@@ -44,3 +44,14 @@ func test_reset_clears_selection():
 	p.get_node("%DeltaPlus5Button").emit_signal("pressed")
 	p.reset()
 	assert_true(p.get_node("%ExecuteButton").disabled)
+
+func test_the_choice_is_shown_as_a_pressed_button():
+	var p := await _instance()
+	p.get_node("%AButton").emit_signal("pressed")
+	p.get_node("%CButton").emit_signal("pressed")
+	p.get_node("%DeltaPlus5Button").emit_signal("pressed")
+	assert_false(p.get_node("%AButton").button_pressed)
+	assert_true(p.get_node("%CButton").button_pressed)
+	assert_true(p.get_node("%DeltaPlus5Button").button_pressed)
+	p.reset()
+	assert_false(p.get_node("%CButton").button_pressed)
diff --git a/tests/ui/test_axis_radar.gd b/tests/ui/test_axis_radar.gd
index 3ba6c40..bf308d8 100644
--- a/tests/ui/test_axis_radar.gd
+++ b/tests/ui/test_axis_radar.gd
@@ -41,12 +41,12 @@ func test_radar_value_polygon_has_4_vertices_at_axis_radii():
 	assert_almost_eq(poly.polygon[2].y, 248.0, 0.5)
 	assert_almost_eq(poly.polygon[3].x, 80.0, 0.5)
 
-func test_radar_outline_color_matches_religion_accent():
+func test_radar_outline_has_the_color_of_the_lands():
 	var state := _make_state()
 	add_child_autofree(state)
 	var r := await _instance_radar(state)
 	var outline: Line2D = r.get_node("%ValueOutline")
-	assert_eq(outline.default_color, UIConstants.religion_accent_color("islam"))
+	assert_eq(outline.default_color, UIConstants.map_color("islam"))
 
 func test_radar_value_labels_show_axis_values():
 	var state := _make_state()
diff --git a/tests/ui/test_faction_card.gd b/tests/ui/test_faction_card.gd
index b14be13..005cf6e 100644
--- a/tests/ui/test_faction_card.gd
+++ b/tests/ui/test_faction_card.gd
@@ -156,22 +156,22 @@ func test_card_preferences_skips_unknown_axis():
 	# Z pomijane, A pokazane
 	assert_eq(c.get_node("%PreferencesList").text, "↑ Dogmatyzm")
 
-func test_card_dominant_has_green_border():
+func test_card_dominant_has_gold_border():
 	var f := _make_faction("x", "X", 0.5, 0.0)
 	var c := await _instance_card()
 	c.bind_faction(f, true)
 	var sb: StyleBoxFlat = c.get_theme_stylebox("panel")
-	assert_eq(sb.border_color, Color("3aa83a"))
+	assert_eq(sb.border_color.to_html(false), "9a6c1f")
 	assert_eq(sb.border_width_left, 2)
 	assert_eq(sb.border_width_top, 2)
 
-func test_card_non_dominant_has_dark_bg_no_border():
+func test_card_non_dominant_has_the_plain_panel():
 	var f := _make_faction("x", "X", 0.3, 0.0)
 	var c := await _instance_card()
 	c.bind_faction(f, false)
 	var sb: StyleBoxFlat = c.get_theme_stylebox("panel")
-	assert_eq(sb.bg_color, Color(0.1, 0.1, 0.1))
-	assert_eq(sb.border_width_left, 0)
+	assert_eq(sb, UIConstants.THEME.get_stylebox("panel", "PanelContainer"))
+	assert_eq(sb.border_width_left, 1)
 
 func test_card_handles_influence_zero():
 	var f := _make_faction("x", "X", 0.0, 0.0)
diff --git a/tests/ui/test_factions_tab.gd b/tests/ui/test_factions_tab.gd
index e3df1a8..1274bea 100644
--- a/tests/ui/test_factions_tab.gd
+++ b/tests/ui/test_factions_tab.gd
@@ -112,10 +112,10 @@ func test_tab_marks_dominant_via_engine_helper():
 		if is_dom:
 			dominant_found = true
 			var sb: StyleBoxFlat = card.get_theme_stylebox("panel")
-			assert_eq(sb.border_color, Color("3aa83a"), "Dominant card must have green border")
+			assert_eq(sb.border_color.to_html(false), "9a6c1f", "Dominant card must have gold border")
 		else:
 			var sb: StyleBoxFlat = card.get_theme_stylebox("panel")
-			assert_eq(sb.border_width_left, 0, "Non-dominant card must have no border")
+			assert_ne(sb.border_color.to_html(false), "9a6c1f", "Non-dominant card must not have the gold border")
 	assert_true(dominant_found, "Dominant card not rendered")
 
 func test_tab_refresh_rebuilds_on_faction_removed():
diff --git a/tests/ui/test_game_over_dialog.gd b/tests/ui/test_game_over_dialog.gd
index 768caf9..5f07cad 100644
--- a/tests/ui/test_game_over_dialog.gd
+++ b/tests/ui/test_game_over_dialog.gd
@@ -144,3 +144,17 @@ func test_slavic_sacred_groves_label_contains_polish_religion_name() -> void:
 	assert_true(label.findn("słowiańskie") != -1 or label.findn("slavic") != -1,
 		"etykieta zawiera 'Słowiańskie' lub 'Slavic'")
 	assert_true(label.findn("gaj") != -1, "etykieta zawiera 'Gaj' (Ziemia Świętych Gajów)")
+
+func test_the_frame_is_as_high_as_its_content() -> void:
+	for outcome: bool in [false, true]:
+		var dialog := _instantiate()
+		if outcome:
+			dialog.show_outcome(_make_outcome())
+		else:
+			dialog.show_player_defeat("islam", "elimination")
+		await get_tree().process_frame
+		await get_tree().process_frame
+		var frame: Control = dialog.get_node("%PanelContainer")
+		assert_almost_eq(frame.size.y, frame.get_combined_minimum_size().y, 1.0)
+		assert_eq(frame.size.y < 320.0, not outcome, "wysoka tylko z rankingiem")
+		assert_true(dialog.get_viewport_rect().encloses(frame.get_global_rect()))
diff --git a/tests/ui/test_relation_list_item.gd b/tests/ui/test_relation_list_item.gd
index bcf3ab0..ce1e35a 100644
--- a/tests/ui/test_relation_list_item.gd
+++ b/tests/ui/test_relation_list_item.gd
@@ -54,13 +54,13 @@ func test_click_emits_pressed_with_religion_id():
 	item.get_node("%RowButton").emit_signal("pressed")
 	assert_signal_emitted_with_parameters(item, "pressed", ["zoro"])
 
-func test_set_selected_changes_modulate():
+func test_set_selected_changes_the_panel():
 	var item := await _instance()
 	item.set_data(_make_relation(0, 0, 0), _make_religion("x", "X", "?"), "")
 	item.set_selected(false)
-	var unselected_r: float = item.modulate.r
+	assert_eq(item.theme_type_variation, &"ListItem")
 	item.set_selected(true)
-	assert_gt(item.modulate.r, unselected_r)
+	assert_eq(item.theme_type_variation, &"ListSelected")
 
 func test_null_relation_renders_zero():
 	var item := await _instance()
diff --git a/tests/ui/test_theme_contrast.gd b/tests/ui/test_theme_contrast.gd
new file mode 100644
index 0000000..74cd427
--- /dev/null
+++ b/tests/ui/test_theme_contrast.gd
@@ -0,0 +1,56 @@
+extends GutTest
+
+# Spec 25: napisy muszą być czytelne na swoim tle w obu motywach (pergamin i skóra).
+
+const THEMES := {
+	"pergamin": preload("res://assets/ui/manuscript_theme.tres"),
+	"skóra": preload("res://assets/ui/leather_theme.tres"),
+}
+const TEXT := 4.5
+const LARGE := 3.0	# duże nagłówki i nieaktywne przyciski
+
+func _luminance(color: Color) -> float:
+	var c := color.srgb_to_linear()
+	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
+
+func _ratio(a: Color, b: Color) -> float:
+	var x := _luminance(a)
+	var y := _luminance(b)
+	return (maxf(x, y) + 0.05) / (minf(x, y) + 0.05)
+
+func _check(theme_name: String, what: String, ink: Color, ground: Color, required: float) -> void:
+	assert_gte(_ratio(ink, ground), required, "%s, %s: %.2f" % [theme_name, what, _ratio(ink, ground)])
+
+func test_labels_are_readable_on_every_panel() -> void:
+	for theme_name: String in THEMES:
+		var theme: Theme = THEMES[theme_name]
+		for box: Array in [["panel", "PanelContainer"], ["panel", "SelectedPanel"], ["panel", "ListItem"], ["panel", "ListSelected"],
+				["panel", "MapPanel"], ["panel", "TopBar"], ["panel", "AcceptDialog"]]:
+			var ground: Color = theme.get_stylebox(box[0], box[1]).bg_color
+			for type: String in ["Label", "Caption", "Warning", "Heading", "Title", "Metric"]:
+				var large: bool = type in ["Heading", "Title", "Metric"]
+				_check(theme_name, "%s na %s" % [type, box[1]], theme.get_color("font_color", type), ground, LARGE if large else TEXT)
+		_check(theme_name, "podpowiedź", theme.get_color("font_color", "TooltipLabel"), theme.get_stylebox("panel", "TooltipPanel").bg_color, TEXT)
+
+func test_button_labels_are_readable_in_every_state() -> void:
+	for theme_name: String in THEMES:
+		var theme: Theme = THEMES[theme_name]
+		for type: String in ["Button", "PrimaryButton", "AlertButton"]:
+			for row: Array in [["font_color", "normal"], ["font_hover_color", "hover"], ["font_pressed_color", "pressed"],
+					["font_hover_pressed_color", "pressed"],
+					["font_focus_color", "normal"], ["font_disabled_color", "disabled"]]:
+				assert_true(theme.has_color(row[0], "Button"), "%s: brak %s, silnik weźmie biel" % [theme_name, row[0]])
+				var ink_type := type if theme.has_color(row[0], type) else "Button"
+				var box_type := type if theme.has_stylebox(row[1], type) else "Button"
+				_check(theme_name, "%s %s" % [type, row[1]], theme.get_color(row[0], ink_type),
+					theme.get_stylebox(row[1], box_type).bg_color, LARGE if row[1] == "disabled" else TEXT)
+
+func test_war_count_is_readable_on_the_top_bar() -> void:
+	var ground: Color = THEMES["skóra"].get_stylebox("panel", "TopBar").bg_color
+	for color: Color in [UIConstants.COLOR_WARS_ACTIVE, UIConstants.COLOR_WARS_IDLE]:
+		_check("skóra", "liczba wojen", color, ground, TEXT)
+
+func test_tension_bars_stand_out_from_their_track() -> void:
+	var track: Color = THEMES["pergamin"].get_stylebox("background", "ProgressBar").bg_color
+	for phase: int in UIConstants.FACTION_PHASE_COLORS:
+		assert_gt(_ratio(UIConstants.FACTION_PHASE_COLORS[phase], track), LARGE, "faza %d" % phase)
diff --git a/tests/ui/test_theme_contrast.gd.uid b/tests/ui/test_theme_contrast.gd.uid
new file mode 100644
index 0000000..7319395
--- /dev/null
+++ b/tests/ui/test_theme_contrast.gd.uid
@@ -0,0 +1 @@
+uid://bo2bsmva862l0
diff --git a/tests/ui/test_trait_card.gd b/tests/ui/test_trait_card.gd
index 902674e..1c711a5 100644
--- a/tests/ui/test_trait_card.gd
+++ b/tests/ui/test_trait_card.gd
@@ -86,13 +86,9 @@ func test_card_without_a_trait():
 	assert_eq(c.get_node("%NameLabel").text, "Cecha: brak")
 	assert_eq(c.get_node("%StatusLabel").text, "")
 
-# Spec 10 §2: PanelContainer z subtelnym tłem Color(0.1, 0.1, 0.1).
-func test_card_panel_has_subtle_dark_background():
+func test_card_uses_the_plain_panel_of_the_theme():
 	var c: TraitCard = TraitCardScene.instantiate()
 	add_child_autofree(c)
 	await get_tree().process_frame
 	var style: StyleBox = c.get_theme_stylebox("panel")
-	assert_not_null(style, "TraitCard musi mieć theme_override_styles/panel")
-	assert_true(style is StyleBoxFlat, "panel stylebox powinien być StyleBoxFlat")
-	var flat: StyleBoxFlat = style
-	assert_eq(flat.bg_color, Color(0.1, 0.1, 0.1), "spec 10 §2: tło Color(0.1, 0.1, 0.1)")
+	assert_eq(style, UIConstants.THEME.get_stylebox("panel", "PanelContainer"))
````

- [ ] **Step 2: Uruchom zmienione testy i zobacz, że padają.** Padają testy kolorów, a `test_theme_contrast.gd` się nie parsuje, bo nie ma `leather_theme.tres`; GUT go wtedy pomija.

- [ ] **Step 3: Kod.** Nałóż blok, potem uruchom `godot --headless --path . --import`:

````diff
diff --git a/assets/ui/leather_theme.tres b/assets/ui/leather_theme.tres
new file mode 100644
index 0000000..a1c0c49
--- /dev/null
+++ b/assets/ui/leather_theme.tres
@@ -0,0 +1,420 @@
+[gd_resource type="Theme" load_steps=29 format=3]
+
+[ext_resource type="FontFile" path="res://assets/fonts/Gelasio.ttf" id="gelasio"]
+[ext_resource type="FontFile" path="res://assets/fonts/DejaVuSans.ttf" id="symbols"]
+[ext_resource type="FontFile" path="res://assets/fonts/NotoEmoji.ttf" id="emoji"]
+
+[sub_resource type="StyleBoxFlat" id="panel"]
+bg_color = Color(0.20784, 0.15294, 0.10980, 1)
+border_color = Color(0.41961, 0.32941, 0.21176, 1)
+border_width_left = 1
+content_margin_left = 18.0
+border_width_top = 1
+content_margin_top = 18.0
+border_width_right = 1
+content_margin_right = 18.0
+border_width_bottom = 1
+content_margin_bottom = 18.0
+corner_radius_top_left = 3
+corner_radius_top_right = 3
+corner_radius_bottom_left = 3
+corner_radius_bottom_right = 3
+
+[sub_resource type="StyleBoxFlat" id="selected"]
+bg_color = Color(0.22745, 0.16863, 0.11765, 1)
+border_color = Color(0.22745, 0.65882, 0.22745, 1)
+border_width_left = 2
+content_margin_left = 18.0
+border_width_top = 2
+content_margin_top = 18.0
+border_width_right = 2
+content_margin_right = 18.0
+border_width_bottom = 2
+content_margin_bottom = 18.0
+corner_radius_top_left = 3
+corner_radius_top_right = 3
+corner_radius_bottom_left = 3
+corner_radius_bottom_right = 3
+
+[sub_resource type="StyleBoxFlat" id="button"]
+bg_color = Color(0.29020, 0.20784, 0.14118, 1)
+border_color = Color(0.62745, 0.48627, 0.27059, 1)
+border_width_left = 1
+content_margin_left = 12.0
+border_width_top = 1
+content_margin_top = 6.0
+border_width_right = 1
+content_margin_right = 12.0
+border_width_bottom = 1
+content_margin_bottom = 6.0
+corner_radius_top_left = 3
+corner_radius_top_right = 3
+corner_radius_bottom_left = 3
+corner_radius_bottom_right = 3
+
+[sub_resource type="StyleBoxFlat" id="hover"]
+bg_color = Color(0.36863, 0.27059, 0.18824, 1)
+border_color = Color(0.87843, 0.74118, 0.45490, 1)
+border_width_left = 1
+content_margin_left = 12.0
+border_width_top = 1
+content_margin_top = 6.0
+border_width_right = 1
+content_margin_right = 12.0
+border_width_bottom = 1
+content_margin_bottom = 6.0
+corner_radius_top_left = 3
+corner_radius_top_right = 3
+corner_radius_bottom_left = 3
+corner_radius_bottom_right = 3
+
+[sub_resource type="StyleBoxFlat" id="pressed"]
+bg_color = Color(0.41961, 0.29804, 0.16863, 1)
+border_color = Color(0.90980, 0.78824, 0.52941, 1)
+border_width_left = 2
+content_margin_left = 12.0
+border_width_top = 2
+content_margin_top = 6.0
+border_width_right = 2
+content_margin_right = 12.0
+border_width_bottom = 2
+content_margin_bottom = 6.0
+corner_radius_top_left = 3
+corner_radius_top_right = 3
+corner_radius_bottom_left = 3
+corner_radius_bottom_right = 3
+
+[sub_resource type="StyleBoxFlat" id="disabled"]
+bg_color = Color(0.20784, 0.15294, 0.10980, 1)
+border_color = Color(0.41961, 0.32941, 0.21176, 1)
+border_width_left = 1
+content_margin_left = 12.0
+border_width_top = 1
+content_margin_top = 6.0
+border_width_right = 1
+content_margin_right = 12.0
+border_width_bottom = 1
+content_margin_bottom = 6.0
+corner_radius_top_left = 3
+corner_radius_top_right = 3
+corner_radius_bottom_left = 3
+corner_radius_bottom_right = 3
+
+[sub_resource type="StyleBoxFlat" id="focus"]
+bg_color = Color(0, 0, 0, 0)
+border_color = Color(0.90980, 0.78824, 0.52941, 1)
+border_width_left = 2
+content_margin_left = 0.0
+border_width_top = 2
+content_margin_top = 6.0
+border_width_right = 2
+content_margin_right = 0.0
+border_width_bottom = 2
+content_margin_bottom = 6.0
+draw_center = false
+corner_radius_top_left = 3
+corner_radius_top_right = 3
+corner_radius_bottom_left = 3
+corner_radius_bottom_right = 3
+
+[sub_resource type="StyleBoxFlat" id="track"]
+bg_color = Color(0.12157, 0.08627, 0.06275, 1)
+border_color = Color(0.41961, 0.32941, 0.21176, 1)
+border_width_left = 0
+content_margin_left = 0.0
+border_width_top = 0
+content_margin_top = 6.0
+border_width_right = 0
+content_margin_right = 0.0
+border_width_bottom = 0
+content_margin_bottom = 6.0
+corner_radius_top_left = 3
+corner_radius_top_right = 3
+corner_radius_bottom_left = 3
+corner_radius_bottom_right = 3
+
+[sub_resource type="StyleBoxFlat" id="fill"]
+bg_color = Color(0.71765, 0.58431, 0.36078, 1)
+border_color = Color(0.71765, 0.58431, 0.36078, 1)
+border_width_left = 0
+content_margin_left = 0.0
+border_width_top = 0
+content_margin_top = 6.0
+border_width_right = 0
+content_margin_right = 0.0
+border_width_bottom = 0
+content_margin_bottom = 6.0
+corner_radius_top_left = 3
+corner_radius_top_right = 3
+corner_radius_bottom_left = 3
+corner_radius_bottom_right = 3
+
+[sub_resource type="StyleBoxLine" id="separator"]
+color = Color(0.49020, 0.38824, 0.25098, 1)
+thickness = 1
+
+[sub_resource type="StyleBoxFlat" id="primary"]
+bg_color = Color(0.54902, 0.35294, 0.13333, 1)
+border_color = Color(0.87843, 0.74118, 0.45490, 1)
+border_width_left = 1
+content_margin_left = 12.0
+border_width_top = 1
+content_margin_top = 6.0
+border_width_right = 1
+content_margin_right = 12.0
+border_width_bottom = 1
+content_margin_bottom = 6.0
+corner_radius_top_left = 3
+corner_radius_top_right = 3
+corner_radius_bottom_left = 3
+corner_radius_bottom_right = 3
+
+[sub_resource type="StyleBoxFlat" id="primary_hover"]
+bg_color = Color(0.47843, 0.29412, 0.09412, 1)
+border_color = Color(0.87843, 0.74118, 0.45490, 1)
+border_width_left = 1
+content_margin_left = 12.0
+border_width_top = 1
+content_margin_top = 6.0
+border_width_right = 1
+content_margin_right = 12.0
+border_width_bottom = 1
+content_margin_bottom = 6.0
+corner_radius_top_left = 3
+corner_radius_top_right = 3
+corner_radius_bottom_left = 3
+corner_radius_bottom_right = 3
+
+[sub_resource type="StyleBoxFlat" id="tooltip"]
+bg_color = Color(0.20784, 0.15294, 0.10980, 1)
+border_color = Color(0.78824, 0.65882, 0.40784, 1)
+border_width_left = 1
+content_margin_left = 10.0
+border_width_top = 1
+content_margin_top = 6.0
+border_width_right = 1
+content_margin_right = 10.0
+border_width_bottom = 1
+content_margin_bottom = 6.0
+corner_radius_top_left = 3
+corner_radius_top_right = 3
+corner_radius_bottom_left = 3
+corner_radius_bottom_right = 3
+
+[sub_resource type="FontVariation" id="heading_font"]
+base_font = ExtResource("gelasio")
+fallbacks = Array[Font]([ExtResource("symbols"), ExtResource("emoji")])
+
+[sub_resource type="FontVariation" id="body_font"]
+fallbacks = Array[Font]([ExtResource("symbols"), ExtResource("emoji")])
+
+[sub_resource type="StyleBoxFlat" id="scroll_track"]
+bg_color = Color(0.12157, 0.08627, 0.06275, 1)
+content_margin_left = 6.0
+content_margin_right = 6.0
+content_margin_top = 6.0
+content_margin_bottom = 6.0
+
+[sub_resource type="StyleBoxFlat" id="list_item"]
+bg_color = Color(0.18039, 0.12941, 0.09412, 1)
+content_margin_left = 12.0
+content_margin_right = 12.0
+content_margin_top = 10.0
+content_margin_bottom = 10.0
+border_width_bottom = 1
+border_color = Color(0.41961, 0.32941, 0.21176, 1)
+
+[sub_resource type="StyleBoxFlat" id="list_selected"]
+bg_color = Color(0.29020, 0.20784, 0.14118, 1)
+content_margin_left = 12.0
+content_margin_right = 12.0
+content_margin_top = 10.0
+content_margin_bottom = 10.0
+border_width_left = 3
+border_color = Color(0.90980, 0.78824, 0.52941, 1)
+
+[sub_resource type="StyleBoxFlat" id="window"]
+bg_color = Color(0.18039, 0.12941, 0.09412, 1)
+border_color = Color(0.69020, 0.55294, 0.30588, 1)
+border_width_left = 2
+content_margin_left = 18.0
+content_margin_top = 12.0
+content_margin_right = 18.0
+content_margin_bottom = 14.0
+shadow_color = Color(0, 0, 0, 0.35)
+shadow_size = 8
+
+[sub_resource type="StyleBoxFlat" id="bar"]
+bg_color = Color(0.18039, 0.12941, 0.09412, 1)
+border_color = Color(0.69020, 0.55294, 0.30588, 1)
+border_width_bottom = 2
+content_margin_left = 16.0
+content_margin_top = 6.0
+content_margin_right = 16.0
+content_margin_bottom = 8.0
+
+[sub_resource type="StyleBoxFlat" id="chip"]
+bg_color = Color(0.18039, 0.12941, 0.09412, 1)
+border_color = Color(0.69020, 0.55294, 0.30588, 1)
+border_width_left = 1
+border_width_top = 1
+border_width_right = 1
+border_width_bottom = 1
+content_margin_left = 10.0
+content_margin_top = 4.0
+content_margin_right = 10.0
+content_margin_bottom = 4.0
+corner_radius_top_left = 3
+corner_radius_top_right = 3
+corner_radius_bottom_left = 3
+corner_radius_bottom_right = 3
+
+[sub_resource type="StyleBoxFlat" id="chip_plain"]
+bg_color = Color(0.18039, 0.12941, 0.09412, 0.85)
+border_color = Color(0.69020, 0.55294, 0.30588, 1)
+border_width_left = 0
+border_width_top = 0
+border_width_right = 0
+border_width_bottom = 0
+content_margin_left = 10.0
+content_margin_top = 4.0
+content_margin_right = 10.0
+content_margin_bottom = 4.0
+corner_radius_top_left = 3
+corner_radius_top_right = 3
+corner_radius_bottom_left = 3
+corner_radius_bottom_right = 3
+
+[sub_resource type="StyleBoxFlat" id="chip_hover"]
+bg_color = Color(0.18039, 0.12941, 0.09412, 1)
+border_color = Color(0.69020, 0.55294, 0.30588, 1)
+border_width_left = 2
+border_width_top = 2
+border_width_right = 2
+border_width_bottom = 2
+content_margin_left = 10.0
+content_margin_top = 4.0
+content_margin_right = 10.0
+content_margin_bottom = 4.0
+corner_radius_top_left = 3
+corner_radius_top_right = 3
+corner_radius_bottom_left = 3
+corner_radius_bottom_right = 3
+
+[sub_resource type="StyleBoxFlat" id="popup_frame"]
+bg_color = Color(0.18039, 0.12941, 0.09412, 1)
+border_color = Color(0.69020, 0.55294, 0.30588, 1)
+border_width_left = 1
+border_width_top = 1
+border_width_right = 1
+border_width_bottom = 1
+expand_margin_left = 8.0
+expand_margin_top = 36.0
+expand_margin_right = 8.0
+expand_margin_bottom = 8.0
+
+[sub_resource type="StyleBoxEmpty" id="empty"]
+
+[resource]
+default_font = SubResource("body_font")
+default_font_size = 16
+Label/colors/font_color = Color(0.94118, 0.89020, 0.78431, 1)
+Button/colors/font_color = Color(0.94118, 0.89020, 0.78431, 1)
+CheckButton/colors/font_color = Color(0.94118, 0.89020, 0.78431, 1)
+CheckBox/colors/font_color = Color(0.94118, 0.89020, 0.78431, 1)
+OptionButton/colors/font_color = Color(0.94118, 0.89020, 0.78431, 1)
+RichTextLabel/colors/font_color = Color(0.94118, 0.89020, 0.78431, 1)
+Button/colors/font_hover_color = Color(1.00000, 0.95294, 0.84706, 1)
+Button/colors/font_pressed_color = Color(1.00000, 0.95294, 0.84706, 1)
+Button/colors/font_hover_pressed_color = Color(1.00000, 0.95294, 0.84706, 1)
+Button/colors/font_focus_color = Color(1.00000, 0.95294, 0.84706, 1)
+Button/colors/font_disabled_color = Color(0.65882, 0.58431, 0.47843, 1)
+Button/styles/normal = SubResource("button")
+Button/styles/hover = SubResource("hover")
+Button/styles/pressed = SubResource("pressed")
+Button/styles/disabled = SubResource("disabled")
+Button/styles/focus = SubResource("focus")
+PanelContainer/styles/panel = SubResource("panel")
+Panel/styles/panel = SubResource("panel")
+ScrollContainer/styles/focus = SubResource("focus")
+ProgressBar/styles/background = SubResource("track")
+ProgressBar/styles/fill = SubResource("fill")
+HSeparator/styles/separator = SubResource("separator")
+HSeparator/constants/separation = 12
+VBoxContainer/constants/separation = 10
+HBoxContainer/constants/separation = 12
+GridContainer/constants/h_separation = 16
+GridContainer/constants/v_separation = 16
+MarginContainer/constants/margin_left = 16
+MarginContainer/constants/margin_right = 16
+MarginContainer/constants/margin_top = 16
+MarginContainer/constants/margin_bottom = 16
+VScrollBar/styles/scroll = SubResource("scroll_track")
+VScrollBar/styles/grabber = SubResource("fill")
+VScrollBar/styles/grabber_highlight = SubResource("hover")
+VScrollBar/styles/grabber_pressed = SubResource("pressed")
+HScrollBar/styles/scroll = SubResource("scroll_track")
+HScrollBar/styles/grabber = SubResource("fill")
+HScrollBar/styles/grabber_highlight = SubResource("hover")
+HScrollBar/styles/grabber_pressed = SubResource("pressed")
+Title/base_type = &"Label"
+Title/font_sizes/font_size = 36
+Title/colors/font_color = Color(0.90980, 0.78824, 0.52941, 1)
+Heading/base_type = &"Label"
+Heading/font_sizes/font_size = 22
+Heading/colors/font_color = Color(0.90980, 0.78824, 0.52941, 1)
+Caption/base_type = &"Label"
+Caption/font_sizes/font_size = 13
+Caption/colors/font_color = Color(0.75294, 0.67059, 0.52549, 1)
+Warning/base_type = &"Label"
+Warning/font_sizes/font_size = 15
+Warning/colors/font_color = Color(1.00000, 0.60392, 0.47451, 1)
+Metric/base_type = &"Label"
+Metric/font_sizes/font_size = 32
+Metric/colors/font_color = Color(0.94510, 0.87451, 0.71373, 1)
+MapPanel/base_type = &"PanelContainer"
+MapPanel/styles/panel = SubResource("window")
+TopBar/base_type = &"PanelContainer"
+TopBar/styles/panel = SubResource("bar")
+SelectedPanel/base_type = &"PanelContainer"
+SelectedPanel/styles/panel = SubResource("selected")
+PrimaryButton/base_type = &"Button"
+PrimaryButton/styles/normal = SubResource("primary")
+PrimaryButton/styles/hover = SubResource("primary_hover")
+PrimaryButton/styles/pressed = SubResource("primary_hover")
+PrimaryButton/colors/font_color = Color(1.00000, 0.95294, 0.84706, 1)
+PrimaryButton/colors/font_hover_color = Color(1.00000, 0.95294, 0.84706, 1)
+PrimaryButton/colors/font_pressed_color = Color(1.00000, 0.95294, 0.84706, 1)
+PrimaryButton/colors/font_hover_pressed_color = Color(1.00000, 0.95294, 0.84706, 1)
+PrimaryButton/colors/font_focus_color = Color(1.00000, 0.95294, 0.84706, 1)
+TooltipPanel/styles/panel = SubResource("tooltip")
+TooltipLabel/colors/font_color = Color(0.94118, 0.89020, 0.78431, 1)
+Title/fonts/font = SubResource("heading_font")
+Heading/fonts/font = SubResource("heading_font")
+ListItem/base_type = &"PanelContainer"
+ListItem/styles/panel = SubResource("list_item")
+ListSelected/base_type = &"PanelContainer"
+ListSelected/styles/panel = SubResource("list_selected")
+OverlayButton/base_type = &"Button"
+OverlayButton/styles/normal = SubResource("empty")
+OverlayButton/styles/disabled = SubResource("empty")
+OverlayButton/styles/hover = SubResource("focus")
+OverlayButton/styles/pressed = SubResource("focus")
+OverlayButton/styles/focus = SubResource("focus")
+AlertButton/base_type = &"Button"
+AlertButton/styles/normal = SubResource("chip")
+AlertButton/styles/hover = SubResource("chip_hover")
+AlertButton/styles/pressed = SubResource("chip_hover")
+AlertButton/font_sizes/font_size = 15
+AlertButton/colors/font_color = Color(1.00000, 0.60392, 0.47451, 1)
+AlertButton/colors/font_hover_color = Color(1.00000, 0.60392, 0.47451, 1)
+AlertButton/colors/font_pressed_color = Color(1.00000, 0.60392, 0.47451, 1)
+AlertButton/colors/font_hover_pressed_color = Color(1.00000, 0.60392, 0.47451, 1)
+AlertButton/colors/font_focus_color = Color(1.00000, 0.60392, 0.47451, 1)
+AcceptDialog/styles/panel = SubResource("panel")
+Window/styles/embedded_border = SubResource("popup_frame")
+Window/styles/embedded_unfocused_border = SubResource("popup_frame")
+Window/colors/title_color = Color(0.90980, 0.78824, 0.52941, 1)
+AlertLabel/base_type = &"Label"
+AlertLabel/styles/normal = SubResource("chip_plain")
+AlertLabel/font_sizes/font_size = 15
diff --git a/assets/ui/manuscript_theme.tres b/assets/ui/manuscript_theme.tres
index 8670295..3b8db7b 100644
--- a/assets/ui/manuscript_theme.tres
+++ b/assets/ui/manuscript_theme.tres
@@ -1,38 +1,28 @@
-[gd_resource type="Theme" load_steps=25 format=3]
+[gd_resource type="Theme" load_steps=29 format=3]
 
 [ext_resource type="FontFile" path="res://assets/fonts/Gelasio.ttf" id="gelasio"]
 [ext_resource type="FontFile" path="res://assets/fonts/DejaVuSans.ttf" id="symbols"]
 [ext_resource type="FontFile" path="res://assets/fonts/NotoEmoji.ttf" id="emoji"]
 
 [sub_resource type="StyleBoxFlat" id="panel"]
-bg_color = Color(0.1, 0.1, 0.1, 1)
-border_color = Color(0.38824, 0.32941, 0.23137, 1)
-border_width_left = 0
+bg_color = Color(0.94510, 0.89412, 0.76078, 1)
+border_color = Color(0.69020, 0.60392, 0.42353, 1)
+border_width_left = 1
 content_margin_left = 18.0
-border_width_top = 0
+border_width_top = 1
 content_margin_top = 18.0
-border_width_right = 0
+border_width_right = 1
 content_margin_right = 18.0
-border_width_bottom = 0
+border_width_bottom = 1
 content_margin_bottom = 18.0
 corner_radius_top_left = 3
 corner_radius_top_right = 3
 corner_radius_bottom_left = 3
 corner_radius_bottom_right = 3
 
-[sub_resource type="StyleBoxFlat" id="map_panel"]
-bg_color = Color(0.1, 0.1, 0.1, 1)
-content_margin_left = 18.0
-content_margin_top = 18.0
-content_margin_right = 18.0
-content_margin_bottom = 18.0
-expand_margin_top = 2.0
-expand_margin_right = 2.0
-expand_margin_bottom = 2.0
-
 [sub_resource type="StyleBoxFlat" id="selected"]
-bg_color = Color(0.14118, 0.1451, 0.11765, 1)
-border_color = Color(0.22745098039215686, 0.6588235294117647, 0.22745098039215686, 1)
+bg_color = Color(0.95294, 0.90196, 0.77647, 1)
+border_color = Color(0.60392, 0.42353, 0.12157, 1)
 border_width_left = 2
 content_margin_left = 18.0
 border_width_top = 2
@@ -40,15 +30,15 @@ content_margin_top = 18.0
 border_width_right = 2
 content_margin_right = 18.0
 border_width_bottom = 2
-content_margin_bottom = 9.0
+content_margin_bottom = 18.0
 corner_radius_top_left = 3
 corner_radius_top_right = 3
 corner_radius_bottom_left = 3
 corner_radius_bottom_right = 3
 
 [sub_resource type="StyleBoxFlat" id="button"]
-bg_color = Color(0.18824, 0.17255, 0.1451, 1)
-border_color = Color(0.47059, 0.38824, 0.26667, 1)
+bg_color = Color(0.86275, 0.77255, 0.57255, 1)
+border_color = Color(0.54118, 0.40392, 0.21569, 1)
 border_width_left = 1
 content_margin_left = 12.0
 border_width_top = 1
@@ -63,8 +53,8 @@ corner_radius_bottom_left = 3
 corner_radius_bottom_right = 3
 
 [sub_resource type="StyleBoxFlat" id="hover"]
-bg_color = Color(0.28235, 0.25098, 0.19216, 1)
-border_color = Color(0.78824, 0.66667, 0.40784, 1)
+bg_color = Color(0.90980, 0.82745, 0.62745, 1)
+border_color = Color(0.35294, 0.22745, 0.10196, 1)
 border_width_left = 1
 content_margin_left = 12.0
 border_width_top = 1
@@ -79,8 +69,8 @@ corner_radius_bottom_left = 3
 corner_radius_bottom_right = 3
 
 [sub_resource type="StyleBoxFlat" id="pressed"]
-bg_color = Color(0.37647, 0.31373, 0.22353, 1)
-border_color = Color(0.87451, 0.78431, 0.55686, 1)
+bg_color = Color(0.81176, 0.68235, 0.42353, 1)
+border_color = Color(0.35294, 0.22745, 0.10196, 1)
 border_width_left = 2
 content_margin_left = 12.0
 border_width_top = 2
@@ -95,8 +85,8 @@ corner_radius_bottom_left = 3
 corner_radius_bottom_right = 3
 
 [sub_resource type="StyleBoxFlat" id="disabled"]
-bg_color = Color(0.14118, 0.13725, 0.12549, 1)
-border_color = Color(0.31765, 0.2902, 0.24314, 1)
+bg_color = Color(0.90196, 0.83922, 0.68235, 1)
+border_color = Color(0.69020, 0.60392, 0.42353, 1)
 border_width_left = 1
 content_margin_left = 12.0
 border_width_top = 1
@@ -112,7 +102,7 @@ corner_radius_bottom_right = 3
 
 [sub_resource type="StyleBoxFlat" id="focus"]
 bg_color = Color(0, 0, 0, 0)
-border_color = Color(0.8902, 0.76471, 0.49412, 1)
+border_color = Color(0.47843, 0.18431, 0.10980, 1)
 border_width_left = 2
 content_margin_left = 0.0
 border_width_top = 2
@@ -128,15 +118,15 @@ corner_radius_bottom_left = 3
 corner_radius_bottom_right = 3
 
 [sub_resource type="StyleBoxFlat" id="track"]
-bg_color = Color(0.21176, 0.19216, 0.15686, 1)
-border_color = Color(0.21176, 0.19216, 0.15686, 1)
-border_width_left = 0
+bg_color = Color(0.97255, 0.93333, 0.83922, 1)
+border_color = Color(0.54118, 0.40392, 0.21569, 1)
+border_width_left = 1
 content_margin_left = 0.0
-border_width_top = 0
+border_width_top = 1
 content_margin_top = 6.0
-border_width_right = 0
+border_width_right = 1
 content_margin_right = 0.0
-border_width_bottom = 0
+border_width_bottom = 1
 content_margin_bottom = 6.0
 corner_radius_top_left = 3
 corner_radius_top_right = 3
@@ -144,8 +134,8 @@ corner_radius_bottom_left = 3
 corner_radius_bottom_right = 3
 
 [sub_resource type="StyleBoxFlat" id="fill"]
-bg_color = Color(0.71765, 0.60784, 0.36863, 1)
-border_color = Color(0.71765, 0.60784, 0.36863, 1)
+bg_color = Color(0.60392, 0.45490, 0.18824, 1)
+border_color = Color(0.60392, 0.45490, 0.18824, 1)
 border_width_left = 0
 content_margin_left = 0.0
 border_width_top = 0
@@ -160,12 +150,28 @@ corner_radius_bottom_left = 3
 corner_radius_bottom_right = 3
 
 [sub_resource type="StyleBoxLine" id="separator"]
-color = Color(0.39, 0.33, 0.23, 1)
+color = Color(0.69020, 0.60392, 0.42353, 1)
 thickness = 1
 
 [sub_resource type="StyleBoxFlat" id="primary"]
-bg_color = Color(0.44706, 0.33333, 0.16863, 1)
-border_color = Color(0.83529, 0.72157, 0.45882, 1)
+bg_color = Color(0.54902, 0.35294, 0.13333, 1)
+border_color = Color(0.35294, 0.22745, 0.10196, 1)
+border_width_left = 1
+content_margin_left = 12.0
+border_width_top = 1
+content_margin_top = 6.0
+border_width_right = 1
+content_margin_right = 12.0
+border_width_bottom = 1
+content_margin_bottom = 6.0
+corner_radius_top_left = 3
+corner_radius_top_right = 3
+corner_radius_bottom_left = 3
+corner_radius_bottom_right = 3
+
+[sub_resource type="StyleBoxFlat" id="primary_hover"]
+bg_color = Color(0.47843, 0.29412, 0.09412, 1)
+border_color = Color(0.35294, 0.22745, 0.10196, 1)
 border_width_left = 1
 content_margin_left = 12.0
 border_width_top = 1
@@ -180,8 +186,8 @@ corner_radius_bottom_left = 3
 corner_radius_bottom_right = 3
 
 [sub_resource type="StyleBoxFlat" id="tooltip"]
-bg_color = Color(0.14118, 0.12941, 0.10588, 1)
-border_color = Color(0.78824, 0.66667, 0.40784, 1)
+bg_color = Color(0.96078, 0.91765, 0.81569, 1)
+border_color = Color(0.41961, 0.29020, 0.14902, 1)
 border_width_left = 1
 content_margin_left = 10.0
 border_width_top = 1
@@ -203,45 +209,126 @@ fallbacks = Array[Font]([ExtResource("symbols"), ExtResource("emoji")])
 fallbacks = Array[Font]([ExtResource("symbols"), ExtResource("emoji")])
 
 [sub_resource type="StyleBoxFlat" id="scroll_track"]
-bg_color = Color(0.21, 0.19, 0.16, 1)
+bg_color = Color(0.86275, 0.78824, 0.60392, 1)
 content_margin_left = 6.0
 content_margin_right = 6.0
 content_margin_top = 6.0
 content_margin_bottom = 6.0
 
 [sub_resource type="StyleBoxFlat" id="list_item"]
-bg_color = Color(0.1, 0.1, 0.1, 1)
+bg_color = Color(0.92549, 0.86275, 0.71373, 1)
 content_margin_left = 12.0
 content_margin_right = 12.0
 content_margin_top = 10.0
 content_margin_bottom = 10.0
 border_width_bottom = 1
-border_color = Color(0.32, 0.28, 0.20, 1)
+border_color = Color(0.69020, 0.60392, 0.42353, 1)
 
 [sub_resource type="StyleBoxFlat" id="list_selected"]
-bg_color = Color(0.19, 0.17, 0.13, 1)
+bg_color = Color(0.90196, 0.82745, 0.63529, 1)
 content_margin_left = 12.0
 content_margin_right = 12.0
 content_margin_top = 10.0
 content_margin_bottom = 10.0
 border_width_left = 3
-border_color = Color(0.83, 0.72, 0.46, 1)
+border_color = Color(0.47843, 0.18431, 0.10980, 1)
+
+[sub_resource type="StyleBoxFlat" id="window"]
+bg_color = Color(0.92549, 0.86275, 0.71373, 1)
+border_color = Color(0.41961, 0.29020, 0.14902, 1)
+border_width_left = 2
+content_margin_left = 18.0
+content_margin_top = 12.0
+content_margin_right = 18.0
+content_margin_bottom = 14.0
+shadow_color = Color(0, 0, 0, 0.35)
+shadow_size = 8
+
+[sub_resource type="StyleBoxFlat" id="bar"]
+bg_color = Color(0.92549, 0.86275, 0.71373, 1)
+border_color = Color(0.41961, 0.29020, 0.14902, 1)
+border_width_bottom = 2
+content_margin_left = 16.0
+content_margin_top = 6.0
+content_margin_right = 16.0
+content_margin_bottom = 8.0
+
+[sub_resource type="StyleBoxFlat" id="chip"]
+bg_color = Color(0.92549, 0.86275, 0.71373, 1)
+border_color = Color(0.41961, 0.29020, 0.14902, 1)
+border_width_left = 1
+border_width_top = 1
+border_width_right = 1
+border_width_bottom = 1
+content_margin_left = 10.0
+content_margin_top = 4.0
+content_margin_right = 10.0
+content_margin_bottom = 4.0
+corner_radius_top_left = 3
+corner_radius_top_right = 3
+corner_radius_bottom_left = 3
+corner_radius_bottom_right = 3
+
+[sub_resource type="StyleBoxFlat" id="chip_plain"]
+bg_color = Color(0.92549, 0.86275, 0.71373, 0.85)
+border_color = Color(0.41961, 0.29020, 0.14902, 1)
+border_width_left = 0
+border_width_top = 0
+border_width_right = 0
+border_width_bottom = 0
+content_margin_left = 10.0
+content_margin_top = 4.0
+content_margin_right = 10.0
+content_margin_bottom = 4.0
+corner_radius_top_left = 3
+corner_radius_top_right = 3
+corner_radius_bottom_left = 3
+corner_radius_bottom_right = 3
+
+[sub_resource type="StyleBoxFlat" id="chip_hover"]
+bg_color = Color(0.92549, 0.86275, 0.71373, 1)
+border_color = Color(0.41961, 0.29020, 0.14902, 1)
+border_width_left = 2
+border_width_top = 2
+border_width_right = 2
+border_width_bottom = 2
+content_margin_left = 10.0
+content_margin_top = 4.0
+content_margin_right = 10.0
+content_margin_bottom = 4.0
+corner_radius_top_left = 3
+corner_radius_top_right = 3
+corner_radius_bottom_left = 3
+corner_radius_bottom_right = 3
+
+[sub_resource type="StyleBoxFlat" id="popup_frame"]
+bg_color = Color(0.18039, 0.12941, 0.09412, 1)
+border_color = Color(0.41961, 0.29020, 0.14902, 1)
+border_width_left = 1
+border_width_top = 1
+border_width_right = 1
+border_width_bottom = 1
+expand_margin_left = 8.0
+expand_margin_top = 36.0
+expand_margin_right = 8.0
+expand_margin_bottom = 8.0
 
 [sub_resource type="StyleBoxEmpty" id="empty"]
 
 [resource]
 default_font = SubResource("body_font")
 default_font_size = 16
-Label/colors/font_color = Color(0.93725, 0.8902, 0.78824, 1)
-Button/colors/font_color = Color(0.93725, 0.8902, 0.78824, 1)
-CheckButton/colors/font_color = Color(0.93725, 0.8902, 0.78824, 1)
-CheckBox/colors/font_color = Color(0.93725, 0.8902, 0.78824, 1)
-OptionButton/colors/font_color = Color(0.93725, 0.8902, 0.78824, 1)
-RichTextLabel/colors/font_color = Color(0.93725, 0.8902, 0.78824, 1)
-Button/colors/font_hover_color = Color(1.0, 0.94902, 0.83922, 1)
-Button/colors/font_pressed_color = Color(1.0, 0.94902, 0.83922, 1)
-Button/colors/font_focus_color = Color(1.0, 0.94902, 0.83922, 1)
-Button/colors/font_disabled_color = Color(0.65098, 0.61176, 0.53725, 1)
+Label/colors/font_color = Color(0.20784, 0.13725, 0.05882, 1)
+Button/colors/font_color = Color(0.20784, 0.13725, 0.05882, 1)
+CheckButton/colors/font_color = Color(0.20784, 0.13725, 0.05882, 1)
+CheckBox/colors/font_color = Color(0.20784, 0.13725, 0.05882, 1)
+OptionButton/colors/font_color = Color(0.20784, 0.13725, 0.05882, 1)
+RichTextLabel/colors/font_color = Color(0.20784, 0.13725, 0.05882, 1)
+Button/colors/font_hover_color = Color(0.16471, 0.10196, 0.03137, 1)
+Button/colors/font_pressed_color = Color(0.16471, 0.10196, 0.03137, 1)
+Button/colors/font_hover_pressed_color = Color(0.16471, 0.10196, 0.03137, 1)
+Button/colors/font_focus_color = Color(0.16471, 0.10196, 0.03137, 1)
+Button/colors/font_disabled_color = Color(0.46667, 0.37647, 0.23922, 1)
 Button/styles/normal = SubResource("button")
 Button/styles/hover = SubResource("hover")
 Button/styles/pressed = SubResource("pressed")
@@ -249,6 +336,7 @@ Button/styles/disabled = SubResource("disabled")
 Button/styles/focus = SubResource("focus")
 PanelContainer/styles/panel = SubResource("panel")
 Panel/styles/panel = SubResource("panel")
+ScrollContainer/styles/focus = SubResource("focus")
 ProgressBar/styles/background = SubResource("track")
 ProgressBar/styles/fill = SubResource("fill")
 HSeparator/styles/separator = SubResource("separator")
@@ -271,27 +359,36 @@ HScrollBar/styles/grabber_highlight = SubResource("hover")
 HScrollBar/styles/grabber_pressed = SubResource("pressed")
 Title/base_type = &"Label"
 Title/font_sizes/font_size = 36
-Title/colors/font_color = Color(0.89804, 0.79216, 0.56863, 1)
+Title/colors/font_color = Color(0.47843, 0.18431, 0.10980, 1)
 Heading/base_type = &"Label"
 Heading/font_sizes/font_size = 22
-Heading/colors/font_color = Color(0.89804, 0.79216, 0.56863, 1)
+Heading/colors/font_color = Color(0.47843, 0.18431, 0.10980, 1)
 Caption/base_type = &"Label"
 Caption/font_sizes/font_size = 13
-Caption/colors/font_color = Color(0.73725, 0.68627, 0.58824, 1)
+Caption/colors/font_color = Color(0.42745, 0.32941, 0.20000, 1)
 Warning/base_type = &"Label"
 Warning/font_sizes/font_size = 15
-Warning/colors/font_color = Color(1.0, 0.60392, 0.47451, 1)
+Warning/colors/font_color = Color(0.61176, 0.18431, 0.08627, 1)
 Metric/base_type = &"Label"
 Metric/font_sizes/font_size = 32
-Metric/colors/font_color = Color(0.9451, 0.87451, 0.71373, 1)
+Metric/colors/font_color = Color(0.29020, 0.18431, 0.07059, 1)
 MapPanel/base_type = &"PanelContainer"
-MapPanel/styles/panel = SubResource("map_panel")
+MapPanel/styles/panel = SubResource("window")
+TopBar/base_type = &"PanelContainer"
+TopBar/styles/panel = SubResource("bar")
 SelectedPanel/base_type = &"PanelContainer"
 SelectedPanel/styles/panel = SubResource("selected")
 PrimaryButton/base_type = &"Button"
 PrimaryButton/styles/normal = SubResource("primary")
+PrimaryButton/styles/hover = SubResource("primary_hover")
+PrimaryButton/styles/pressed = SubResource("primary_hover")
+PrimaryButton/colors/font_color = Color(1.00000, 0.95294, 0.84706, 1)
+PrimaryButton/colors/font_hover_color = Color(1.00000, 0.95294, 0.84706, 1)
+PrimaryButton/colors/font_pressed_color = Color(1.00000, 0.95294, 0.84706, 1)
+PrimaryButton/colors/font_hover_pressed_color = Color(1.00000, 0.95294, 0.84706, 1)
+PrimaryButton/colors/font_focus_color = Color(1.00000, 0.95294, 0.84706, 1)
 TooltipPanel/styles/panel = SubResource("tooltip")
-TooltipLabel/colors/font_color = Color(0.93725, 0.8902, 0.78824, 1)
+TooltipLabel/colors/font_color = Color(0.20784, 0.13725, 0.05882, 1)
 Title/fonts/font = SubResource("heading_font")
 Heading/fonts/font = SubResource("heading_font")
 ListItem/base_type = &"PanelContainer"
@@ -304,3 +401,20 @@ OverlayButton/styles/disabled = SubResource("empty")
 OverlayButton/styles/hover = SubResource("focus")
 OverlayButton/styles/pressed = SubResource("focus")
 OverlayButton/styles/focus = SubResource("focus")
+AlertButton/base_type = &"Button"
+AlertButton/styles/normal = SubResource("chip")
+AlertButton/styles/hover = SubResource("chip_hover")
+AlertButton/styles/pressed = SubResource("chip_hover")
+AlertButton/font_sizes/font_size = 15
+AlertButton/colors/font_color = Color(0.61176, 0.18431, 0.08627, 1)
+AlertButton/colors/font_hover_color = Color(0.61176, 0.18431, 0.08627, 1)
+AlertButton/colors/font_pressed_color = Color(0.61176, 0.18431, 0.08627, 1)
+AlertButton/colors/font_hover_pressed_color = Color(0.61176, 0.18431, 0.08627, 1)
+AlertButton/colors/font_focus_color = Color(0.61176, 0.18431, 0.08627, 1)
+AcceptDialog/styles/panel = SubResource("panel")
+Window/styles/embedded_border = SubResource("popup_frame")
+Window/styles/embedded_unfocused_border = SubResource("popup_frame")
+Window/colors/title_color = Color(0.90980, 0.78824, 0.52941, 1)
+AlertLabel/base_type = &"Label"
+AlertLabel/styles/normal = SubResource("chip_plain")
+AlertLabel/font_sizes/font_size = 15
diff --git a/scenes/ui/StartMenu.tscn b/scenes/ui/StartMenu.tscn
index 6d71096..ef8560f 100644
--- a/scenes/ui/StartMenu.tscn
+++ b/scenes/ui/StartMenu.tscn
@@ -1,10 +1,12 @@
-[gd_scene load_steps=5 format=3]
+[gd_scene load_steps=6 format=3]
 
 [ext_resource type="Script" path="res://scripts/ui/StartMenu.gd" id="1"]
 [ext_resource type="Script" path="res://scripts/ui/ManuscriptBackdrop.gd" id="2"]
 [ext_resource type="PackedScene" path="res://scenes/ui/map/ReligionMap.tscn" id="3"]
 [ext_resource type="PackedScene" path="res://scenes/ui/ReligionCard.tscn" id="4"]
 
+[ext_resource type="Theme" path="res://assets/ui/leather_theme.tres" id="5"]
+
 [node name="StartMenu" type="Control"]
 script = ExtResource("1")
 anchor_right = 1.0
@@ -26,11 +28,13 @@ offset_bottom = -24.0
 theme_override_constants/separation = 4
 
 [node name="TitleLabel" type="Label" parent="VBox"]
+theme = ExtResource("5")
 text = "Religion Manager"
 theme_type_variation = &"Title"
 horizontal_alignment = 1
 
 [node name="SubtitleLabel" type="Label" parent="VBox"]
+theme = ExtResource("5")
 text = "Wybierz religię, którą poprowadzisz przez VII wiek"
 horizontal_alignment = 1
 
@@ -62,3 +66,4 @@ offset_right = -336.0
 offset_bottom = 48.0
 tooltip_text = "Zamknij kartę (Esc)"
 text = "×"
+theme_override_font_sizes/font_size = 22
diff --git a/scenes/ui/dialogs/GameOverDialog.tscn b/scenes/ui/dialogs/GameOverDialog.tscn
index 8cbc94b..9da3571 100644
--- a/scenes/ui/dialogs/GameOverDialog.tscn
+++ b/scenes/ui/dialogs/GameOverDialog.tscn
@@ -14,15 +14,14 @@ anchor_right = 1.0
 anchor_bottom = 1.0
 
 [node name="PanelContainer" type="PanelContainer" parent="."]
+unique_name_in_owner = true
 anchor_left = 0.5
 anchor_top = 0.5
 anchor_right = 0.5
 anchor_bottom = 0.5
-offset_left = -320.0
-offset_top = -240.0
-offset_right = 320.0
-offset_bottom = 240.0
-custom_minimum_size = Vector2(640, 480)
+grow_horizontal = 2
+grow_vertical = 2
+custom_minimum_size = Vector2(640, 0)
 
 [node name="MarginContainer" type="MarginContainer" parent="PanelContainer"]
 
@@ -56,6 +55,7 @@ text = "Ranking końcowy:"
 [node name="RankingScroll" type="ScrollContainer" parent="PanelContainer/MarginContainer/MainBox"]
 unique_name_in_owner = true
 size_flags_vertical = 3
+custom_minimum_size = Vector2(0, 220)
 horizontal_scroll_mode = 0
 
 [node name="RankingList" type="VBoxContainer" parent="PanelContainer/MarginContainer/MainBox/RankingScroll"]
diff --git a/scenes/ui/map/CBPicker.tscn b/scenes/ui/map/CBPicker.tscn
index c514758..71114a5 100644
--- a/scenes/ui/map/CBPicker.tscn
+++ b/scenes/ui/map/CBPicker.tscn
@@ -20,7 +20,7 @@ theme_type_variation = &"Caption"
 unique_name_in_owner = true
 visible = false
 autowrap_mode = 3
-theme_type_variation = &"Caption"
+theme_type_variation = &"Warning"
 
 [node name="CBList" type="VBoxContainer" parent="VBox"]
 unique_name_in_owner = true
diff --git a/scenes/ui/map/MapView.tscn b/scenes/ui/map/MapView.tscn
index 19fcb44..71b1342 100644
--- a/scenes/ui/map/MapView.tscn
+++ b/scenes/ui/map/MapView.tscn
@@ -1,10 +1,12 @@
-[gd_scene load_steps=9 format=3]
+[gd_scene load_steps=10 format=3]
 
 [ext_resource type="Script" path="res://scripts/ui/map/MapView.gd" id="1"]
 [ext_resource type="Script" path="res://scripts/ui/map/MapTerrainLayer.gd" id="2"]
 [ext_resource type="Script" path="res://scripts/ui/map/MapProvinceLayer.gd" id="3"]
 [ext_resource type="Script" path="res://scripts/ui/map/MapPeopleLayer.gd" id="4"]
 
+[ext_resource type="Theme" path="res://assets/ui/leather_theme.tres" id="5"]
+
 [sub_resource type="FastNoiseLite" id="noise"]
 frequency = 0.012
 fractal_octaves = 5
@@ -84,6 +86,7 @@ unique_name_in_owner = true
 mouse_filter = 2
 
 [node name="Controls" type="HBoxContainer" parent="."]
+theme = ExtResource("5")
 layout_mode = 1
 anchor_top = 1.0
 anchor_bottom = 1.0
diff --git a/scenes/ui/world/AxisDeltaPicker.tscn b/scenes/ui/world/AxisDeltaPicker.tscn
index 5eba032..13a34bf 100644
--- a/scenes/ui/world/AxisDeltaPicker.tscn
+++ b/scenes/ui/world/AxisDeltaPicker.tscn
@@ -2,50 +2,59 @@
 
 [ext_resource type="Script" path="res://scripts/ui/world/AxisDeltaPicker.gd" id="1"]
 
-[node name="AxisDeltaPicker" type="HBoxContainer"]
+[node name="AxisDeltaPicker" type="VBoxContainer"]
 script = ExtResource("1")
 
-[node name="AxisLabel" type="Label" parent="."]
+[node name="AxisRow" type="HBoxContainer" parent="."]
+
+[node name="AxisLabel" type="Label" parent="AxisRow"]
 text = "Oś:"
 
-[node name="AButton" type="Button" parent="."]
+[node name="AButton" type="Button" parent="AxisRow"]
+toggle_mode = true
 unique_name_in_owner = true
 text = "A"
 
-[node name="BButton" type="Button" parent="."]
+[node name="BButton" type="Button" parent="AxisRow"]
+toggle_mode = true
 unique_name_in_owner = true
 text = "B"
 
-[node name="CButton" type="Button" parent="."]
+[node name="CButton" type="Button" parent="AxisRow"]
+toggle_mode = true
 unique_name_in_owner = true
 text = "C"
 
-[node name="DButton" type="Button" parent="."]
+[node name="DButton" type="Button" parent="AxisRow"]
+toggle_mode = true
 unique_name_in_owner = true
 text = "D"
 
-[node name="DeltaLabel" type="Label" parent="."]
+[node name="DeltaRow" type="HBoxContainer" parent="."]
+
+[node name="DeltaLabel" type="Label" parent="DeltaRow"]
 text = "Δ:"
 
-[node name="DeltaMinus8Button" type="Button" parent="."]
+[node name="DeltaMinus8Button" type="Button" parent="DeltaRow"]
+toggle_mode = true
 unique_name_in_owner = true
 text = "−8"
 
-[node name="DeltaMinus5Button" type="Button" parent="."]
+[node name="DeltaMinus5Button" type="Button" parent="DeltaRow"]
+toggle_mode = true
 unique_name_in_owner = true
 text = "−5"
 
-[node name="DeltaPlus5Button" type="Button" parent="."]
+[node name="DeltaPlus5Button" type="Button" parent="DeltaRow"]
+toggle_mode = true
 unique_name_in_owner = true
 text = "+5"
 
-[node name="DeltaPlus8Button" type="Button" parent="."]
+[node name="DeltaPlus8Button" type="Button" parent="DeltaRow"]
+toggle_mode = true
 unique_name_in_owner = true
 text = "+8"
 
-[node name="Spacer" type="Control" parent="."]
-size_flags_horizontal = 3
-
 [node name="ExecuteButton" type="Button" parent="."]
 unique_name_in_owner = true
 text = "Wykonaj"
diff --git a/scenes/ui/world/ConflictSection.tscn b/scenes/ui/world/ConflictSection.tscn
index 66bc6ad..72362c9 100644
--- a/scenes/ui/world/ConflictSection.tscn
+++ b/scenes/ui/world/ConflictSection.tscn
@@ -5,7 +5,6 @@
 [node name="ConflictSection" type="VBoxContainer"]
 script = ExtResource("1")
 visible = false
-modulate = Color(1, 0.95, 0.95, 1)
 
 [node name="HeaderLabel" type="Label" parent="."]
 unique_name_in_owner = true
diff --git a/scripts/ui/ReligionCard.gd b/scripts/ui/ReligionCard.gd
index c869b5c..144bb5a 100644
--- a/scripts/ui/ReligionCard.gd
+++ b/scripts/ui/ReligionCard.gd
@@ -16,7 +16,7 @@ func _ready() -> void:
 func show_religion(religion: Religion, state: Node) -> void:
 	religion_id = religion.id
 	%IconLabel.text = religion.icon
-	%IconLabel.add_theme_color_override("font_color", UIConstants.religion_accent_color(religion.id).lightened(0.25))
+	%IconLabel.add_theme_color_override("font_color", UIConstants.map_color(religion.id))
 	%NameLabel.text = religion.display_name
 	var names: Array[String] = []
 	for province: Province in state.province_graph.provinces_with_owner(religion.id):
diff --git a/scripts/ui/UIConstants.gd b/scripts/ui/UIConstants.gd
index aafa0a4..5e93844 100644
--- a/scripts/ui/UIConstants.gd
+++ b/scripts/ui/UIConstants.gd
@@ -6,16 +6,9 @@ const TARGET_DEFEATED_TEXT: String = "Ta religia już przegrała."
 
 const COLOR_WARS_ACTIVE: Color = Color(1.0, 0.4, 0.4)
 const COLOR_WARS_IDLE: Color = Color(0.7, 0.7, 0.7)
-
 const COLOR_TAB_ACTIVE: Color = Color(1.0, 1.0, 1.0)
 const COLOR_TAB_INACTIVE: Color = Color(0.88, 0.88, 0.88)
 
-const COLOR_LIST_ITEM_SELECTED: Color = Color(1.1, 1.1, 1.1)
-const COLOR_LIST_ITEM_DEFAULT: Color = Color(1.0, 1.0, 1.0)
-
-const COLOR_PICKER_SELECTED: Color = Color(0.4, 1.0, 0.4)
-const COLOR_PICKER_UNSELECTED: Color = Color(0.7, 0.7, 0.7)
-
 # Paleta religii (spec 06, sekcja 3): kolory w panelach. Ziemie na mapie mają MAP_COLORS.
 const RELIGION_COLORS: Dictionary = {
 	"islam": Color("285544"),
@@ -161,10 +154,10 @@ const ACTION_INFO: Dictionary = {
 # Faction phase colors — keys 0..3 muszą pokrywać wartości SchismManager.get_phase()
 # Test parytetu: tests/ui/test_faction_phase_parity.gd
 const FACTION_PHASE_COLORS: Dictionary = {
-	0: Color(0.3, 0.7, 0.3),	# zielony — spokój (<40)
-	1: Color(0.85, 0.7, 0.15),	# żółty — ruch heretycki (40..64)
-	2: Color(0.95, 0.55, 0.1),	# pomarańczowy — odpływ wiernych (65..84)
-	3: Color(0.85, 0.2, 0.2),	# czerwony — pełna schizma (>=85)
+	0: Color("3f7d3a"),	# zielony — spokój (<40)
+	1: Color("a67a00"),	# żółty — ruch heretycki (40..64)
+	2: Color("b8500c"),	# pomarańczowy — odpływ wiernych (65..84)
+	3: Color("a8281c"),	# czerwony — pełna schizma (>=85)
 }
 
 # Etykiety faz — kapitalizacja: wielka pierwsza litera, fraza po dwukropku z małej.
@@ -230,17 +223,22 @@ static func angered_text(preview: Array[Dictionary]) -> String:
 	return "Żadna frakcja się nie zdenerwuje." if names.is_empty() else "Zdenerwuje: %s." % ", ".join(names)
 
 # Wspólne tokeny oprawy i geometrii interfejsu.
-const COLOR_INK: Color = Color("171d1b")
+const COLOR_INK: Color = Color("211811")
 const COLOR_PARCHMENT: Color = Color("cbbb97")
 const COLOR_ORNAMENT: Color = Color("887653")
 const COLOR_GOLD: Color = Color("d5b875")
 const COLOR_MUTED: Color = Color("b9ae98")
 const COLOR_DANGER: Color = Color("ff9a79")
-const COLOR_RADAR_GRID: Color = Color("534b3d")
-const COLOR_RADAR_AXIS: Color = Color("887653")
-const COLOR_MODAL_DIM: Color = Color(0.03, 0.04, 0.03, 0.8)
+const COLOR_RADAR_GRID: Color = Color("b09a6c")
+const COLOR_RADAR_AXIS: Color = Color("8a6737")
+const COLOR_MODAL_DIM: Color = Color(0.06, 0.04, 0.02, 0.78)
 const THEME: Theme = preload("res://assets/ui/manuscript_theme.tres")
 
+# Szerokość napisu w jednym wierszu, bez marginesów kontrolki (Label albo Button).
+static func text_width(control: Control) -> float:
+	return ceilf(control.get_theme_font("font").get_string_size(
+		control.text, HORIZONTAL_ALIGNMENT_LEFT, -1, control.get_theme_font_size("font_size")).x) + 1.0
+
 static func tension_style(phase: int) -> StyleBoxFlat:
 	var style: StyleBoxFlat = THEME.get_stylebox("fill", "ProgressBar").duplicate()
 	style.bg_color = FACTION_PHASE_COLORS.get(phase, COLOR_MUTED)
diff --git a/scripts/ui/factions/FactionCard.gd b/scripts/ui/factions/FactionCard.gd
index bc107ea..88285a3 100644
--- a/scripts/ui/factions/FactionCard.gd
+++ b/scripts/ui/factions/FactionCard.gd
@@ -82,6 +82,7 @@ func _apply_phase() -> void:
 	var sm := SchismManager.new()
 	var phase: int = sm.get_phase(_faction)
 	_phase_label.text = UIConstants.FACTION_PHASE_LABELS.get(phase, "")
+	_phase_label.theme_type_variation = &"Warning" if phase >= 2 else &"Caption"
 	_tension_bar.add_theme_stylebox_override("fill", UIConstants.tension_style(phase))
 
 func _apply_preferences() -> void:
diff --git a/scripts/ui/faith/AxisRadar.gd b/scripts/ui/faith/AxisRadar.gd
index 61dd83f..71f44e9 100644
--- a/scripts/ui/faith/AxisRadar.gd
+++ b/scripts/ui/faith/AxisRadar.gd
@@ -36,7 +36,7 @@ func refresh() -> void:
 	_value_polygon.polygon = PackedVector2Array(vertices)
 	_value_polygon.color = _with_alpha(UIConstants.religion_color(religion.id), 0.4)
 	_value_outline.points = PackedVector2Array(vertices + [vertices[0]])
-	_value_outline.default_color = UIConstants.religion_accent_color(religion.id)
+	_value_outline.default_color = UIConstants.map_color(religion.id)
 	_label_a.text = "A: " + str(int(round(religion.get_axis("A"))))
 	_label_b.text = "B: " + str(int(round(religion.get_axis("B"))))
 	_label_c.text = "C: " + str(int(round(religion.get_axis("C"))))
diff --git a/scripts/ui/world/AxisDeltaPicker.gd b/scripts/ui/world/AxisDeltaPicker.gd
index 65cd444..422a199 100644
--- a/scripts/ui/world/AxisDeltaPicker.gd
+++ b/scripts/ui/world/AxisDeltaPicker.gd
@@ -1,5 +1,5 @@
 class_name AxisDeltaPicker
-extends HBoxContainer
+extends VBoxContainer
 
 signal executed(axis: String, delta: float)
 
@@ -49,13 +49,13 @@ func _on_delta_pressed(delta: float) -> void:
 func _refresh_axis_buttons() -> void:
 	for axis: String in AXES:
 		var btn: Button = get_node("%%%sButton" % axis)
-		btn.modulate = UIConstants.COLOR_PICKER_SELECTED if axis == _selected_axis else UIConstants.COLOR_PICKER_UNSELECTED
+		btn.set_pressed_no_signal(axis == _selected_axis)
 
 func _refresh_delta_buttons() -> void:
 	for delta: float in DELTAS:
 		var key: String = _delta_key(delta)
 		var btn: Button = get_node("%%%sButton" % key)
-		btn.modulate = UIConstants.COLOR_PICKER_SELECTED if delta == _selected_delta else UIConstants.COLOR_PICKER_UNSELECTED
+		btn.set_pressed_no_signal(delta == _selected_delta)
 
 func _refresh_execute_state() -> void:
 	_execute_btn.disabled = _selected_axis == "" or _selected_delta == 0.0
diff --git a/scripts/ui/world/RelationListItem.gd b/scripts/ui/world/RelationListItem.gd
index b1547cd..f9d4814 100644
--- a/scripts/ui/world/RelationListItem.gd
+++ b/scripts/ui/world/RelationListItem.gd
@@ -47,7 +47,6 @@ func _refresh() -> void:
 
 func _refresh_selection() -> void:
 	theme_type_variation = &"ListSelected" if is_selected else &"ListItem"
-	modulate = UIConstants.COLOR_LIST_ITEM_SELECTED if is_selected else UIConstants.COLOR_LIST_ITEM_DEFAULT
 
 func _on_pressed() -> void:
 	emit_signal("pressed", religion.id if religion != null else "")
````

- [ ] **Step 4: TEST.** Oczekiwane: 105 skryptów, 1665 testów, wszystkie przechodzą, brak `SCRIPT ERROR`.

- [ ] **Step 5: Commit** (tylko pliki z listy razem z ich `.uid`): `feat(ui): styl księgi — pergaminowe okna i ciemna oprawa (etap 25a)`

### Task 2: Mapa omija górny pasek

`covered_top` działa tak jak `covered_right`: mapa rysuje się na całym oknie, ale pokazane miejsca i brzeg świata liczą się od dolnej krawędzi paska. Domyślne 0 niczego nie zmienia, także w `ReligionMap`.

**Files:**
- `scripts/ui/map/MapCanvas.gd`
- `scripts/ui/map/MapView.gd`
- `tests/ui/test_map_view.gd`

- [ ] **Step 1: Testy.** Nałóż blok:

````diff
diff --git a/tests/ui/test_map_view.gd b/tests/ui/test_map_view.gd
index 92e535e..8697f6b 100644
--- a/tests/ui/test_map_view.gd
+++ b/tests/ui/test_map_view.gd
@@ -379,3 +379,20 @@ func test_a_new_owner_changes_the_town_after_refresh() -> void:
 	await get_tree().process_frame
 	assert_eq(map.owner_of("lewant"), "islam")
 	assert_eq(drawn.size(), 2, "ziemia i miasto rysują się od nowa: %s" % drawn)
+
+# Górny pasek gry leży nad mapą: niczego ważnego pod nim nie ma, a mapa sięga do krawędzi okna.
+func test_a_covered_top_keeps_the_map_in_the_free_room() -> void:
+	var state := _make_state()
+	var map := await _view(state, Vector2(1280, 720))
+	var zoom := map.min_zoom()
+	map.covered_top = 50.0
+	assert_lte(map.min_zoom(), zoom)
+	map.show_whole_map()
+	assert_almost_eq(map.to_view(MapGeometry.shared().size * 0.5), Vector2(640, 385), Vector2.ONE)
+	for id: String in map.province_ids():
+		map.zoom_at(map.size * 0.5, 100.0)
+		map.pan(Vector2(100000, 100000))
+		map.reveal(id)
+		assert_true(map.free_room().has_point(map.to_view(MapGeometry.shared().town(id))), id)
+	map.pan(Vector2(100000, 100000))
+	assert_almost_eq(map.to_view(Vector2.ZERO), Vector2(0, 50), Vector2.ONE * 0.1, "brzeg mapy kończy się pod paskiem")
````

- [ ] **Step 2: Uruchom zmienione testy i zobacz, że padają.** `test_a_covered_top_keeps_the_map_in_the_free_room` pada, bo nie ma `covered_top`.

- [ ] **Step 3: Kod.** Nałóż blok, potem uruchom `godot --headless --path . --import`:

````diff
diff --git a/scripts/ui/map/MapCanvas.gd b/scripts/ui/map/MapCanvas.gd
index 68cf449..303e7ef 100644
--- a/scripts/ui/map/MapCanvas.gd
+++ b/scripts/ui/map/MapCanvas.gd
@@ -25,11 +25,22 @@ var state: Node = null
 var selected_id: String = ""
 var hovered_id: String = ""
 var zoom: float = 1.0
-var covered_right: float = 0.0:	# szerokość panelu, który zasłania prawy brzeg
+var covered_right: float = 0.0:	# szerokość okna, które zasłania prawy brzeg
 	set(value):
 		covered_right = value
 		if not area_ids().is_empty():
 			_apply_view()
+var covered_top: float = 0.0:	# wysokość paska, który zasłania górny brzeg
+	set(value):
+		covered_top = value
+		if not area_ids().is_empty():
+			zoom_at(size * 0.5, 1.0)	# zmienia się najmniejsze przybliżenie
+
+var alerts_height: float = 0.0:	# ostrzeżenia pod paskiem: mapa sięga pod nie, ale da się ją spod nich wysunąć
+	set(value):
+		alerts_height = value
+		if not area_ids().is_empty():
+			_apply_view()
 
 var fill_alpha: float = 0.27	# krycie koloru właściciela na terenie
 
@@ -67,6 +78,10 @@ func _ready() -> void:
 	if state != null:
 		refresh()
 
+# Tło pod brzegiem świata, widoczne po wysunięciu mapy spod panelu albo ostrzeżeń.
+func _draw() -> void:
+	draw_rect(Rect2(Vector2.ZERO, size), MapTerrainLayer.SEA)
+
 func bind_state(s: Node) -> void:
 	state = s
 	if is_inside_tree():
@@ -139,7 +154,11 @@ func to_map(point: Vector2) -> Vector2:
 
 func min_zoom() -> float:
 	var world := MapGeometry.shared().size
-	return maxf(maxf(size.x / world.x, size.y / world.y), 0.01)
+	return maxf(maxf(size.x / world.x, (size.y - covered_top) / world.y), 0.01)
+
+# Część widoku, której nic nie zasłania.
+func free_room() -> Rect2:
+	return Rect2(0.0, covered_top, size.x - covered_right, size.y - covered_top)
 
 func zoom_at(point: Vector2, factor: float) -> void:
 	var anchor := to_map(point)
@@ -153,7 +172,8 @@ func pan(by: Vector2) -> void:
 
 func show_whole_map() -> void:
 	zoom = min_zoom()
-	_offset = (MapGeometry.shared().size - size / zoom) * 0.5
+	var room := Rect2(0.0, covered_top, size.x, size.y - covered_top)
+	_offset = MapGeometry.shared().size * 0.5 - room.get_center() / zoom
 	_apply_view()
 	if covered_right > 0.0:
 		reveal(selected_id)
@@ -164,7 +184,7 @@ func reveal(id: String) -> void:
 		return
 	var box := _focus_box(id)
 	var at := to_view(box.position)
-	var room := Rect2(Vector2.ZERO, Vector2(size.x - covered_right, size.y)).grow(-FOCUS_MARGIN).abs()
+	var room := free_room().grow_side(SIDE_TOP, -alerts_height).grow(-FOCUS_MARGIN).abs()
 	var slack := room.size - box.size * zoom	# ujemny: obszar się nie mieści
 	var last := room.position + slack.max(Vector2.ZERO)
 	var by := at.clamp(room.position, last) - at
@@ -184,9 +204,12 @@ func _on_resized() -> void:
 		reveal(selected_id)
 
 func _apply_view() -> void:
-	# Pod panelem może być pusto, inaczej z daleka nie dałoby się wysunąć spod niego wschodnich obszarów.
-	var room := Vector2(size.x - covered_right, size.y)
-	_offset = _offset.clamp(Vector2.ZERO, (MapGeometry.shared().size - room / zoom).max(Vector2.ZERO))
+	# Pod oknem i paskiem może być pusto, inaczej z daleka nie dałoby się wysunąć spod nich obszarów.
+	var room := free_room()
+	# Spod ostrzeżeń mapę wysuwa się tylko dla miasta obok panelu; po jego zamknięciu nie zostaje pusty pas.
+	var slack := alerts_height if covered_right > 0.0 else 0.0
+	var first := -(room.position + Vector2(0.0, slack)) / zoom
+	_offset = _offset.clamp(first, (MapGeometry.shared().size - room.end / zoom).max(first))
 	_content.scale = Vector2.ONE * zoom
 	_content.position = -_offset * zoom
 	# Grubość linii zmienia się skokami, żeby nie rysować mapy od nowa przy każdym ruchu kółka.
@@ -238,7 +261,7 @@ func _on_mouse_button(event: InputEventMouseButton) -> void:
 					_click(event.position)
 			accept_event()
 
-# Przeciąganie przerwane zmianą zakładki nie może trwać po powrocie.
+# Przeciąganie przerwane ukryciem mapy nie może trwać po powrocie.
 func _on_visibility_changed() -> void:
 	_pressed_at = Vector2.INF
 	_dragging = false
diff --git a/scripts/ui/map/MapView.gd b/scripts/ui/map/MapView.gd
index 35b7f15..faf82c3 100644
--- a/scripts/ui/map/MapView.gd
+++ b/scripts/ui/map/MapView.gd
@@ -141,10 +141,10 @@ func show_home() -> void:
 	if not box.has_area():
 		show_whole_map()
 		return
-	var room := Vector2(size.x - covered_right, size.y)
-	var usable := (room - Vector2.ONE * HOME_MARGIN * 2.0).max(Vector2.ONE)
+	var room := free_room()
+	var usable := (room.size - Vector2.ONE * HOME_MARGIN * 2.0).max(Vector2.ONE)
 	zoom = clampf(minf(usable.x / box.size.x, usable.y / box.size.y), min_zoom(), min_zoom() * MAX_ZOOM_RATIO * 0.5)
-	_offset = box.get_center() - room * 0.5 / zoom
+	_offset = box.get_center() - room.get_center() / zoom
 	_apply_view()
 
 func _ensure_home_view() -> void:
````

- [ ] **Step 4: TEST.** Oczekiwane: 105 skryptów, 1666 testów, wszystkie przechodzą, brak `SCRIPT ERROR`.

- [ ] **Step 5: Commit** (tylko pliki z listy razem z ich `.uid`): `feat(ui): mapa omija pasek na górze okna (etap 25a)`

### Task 3: Treść w połowie okna

Zakładki będą miały około 600 px szerokości. To układ przejściowy, który 25b zastąpi: przyciski wojny schodzą pod opis, akcje w Świecie są w jednej kolumnie, wykres osi trafia na koniec Wiary, a karty frakcji stoją jedna pod drugą.

**Files:**
- `scenes/ui/factions/FactionsTab.tscn`
- `scenes/ui/faith/FaithTab.tscn`
- `scenes/ui/world/ActionPanel.tscn`
- `scenes/ui/world/RelationList.tscn`
- `scenes/ui/world/WorldTab.tscn`
- `scripts/ui/factions/FactionsTab.gd`
- `scripts/ui/world/ConflictSection.gd`
- `tests/ui/test_conflict_section.gd`
- `tests/ui/test_war_decision_dialog.gd`
- `tests/ui/test_world_tab_integration.gd`

- [ ] **Step 1: Testy.** Nałóż blok:

````diff
diff --git a/tests/ui/test_conflict_section.gd b/tests/ui/test_conflict_section.gd
index 1fe6626..55f8e67 100644
--- a/tests/ui/test_conflict_section.gd
+++ b/tests/ui/test_conflict_section.gd
@@ -74,8 +74,8 @@ func test_peace_council_button_disabled_when_low_prestige():
 	war.state = "BATTLING"
 	state.active_wars.append(war)
 	var s := await _instance(state)
-	var row: HBoxContainer = s.get_node("%ListVBox").get_child(0)
-	var btn: Button = row.get_child(1)
+	var row: VBoxContainer = s.get_node("%ListVBox").get_child(0)
+	var btn: Button = row.get_child(1).get_child(0)
 	assert_true(btn.disabled)
 
 func test_peace_council_button_enabled_when_prestige_sufficient():
@@ -88,8 +88,8 @@ func test_peace_council_button_enabled_when_prestige_sufficient():
 	war.state = "BATTLING"
 	state.active_wars.append(war)
 	var s := await _instance(state)
-	var row: HBoxContainer = s.get_node("%ListVBox").get_child(0)
-	var btn: Button = row.get_child(1)
+	var row: VBoxContainer = s.get_node("%ListVBox").get_child(0)
+	var btn: Button = row.get_child(1).get_child(0)
 	assert_false(btn.disabled)
 
 func test_peace_council_emits_state_changed():
@@ -104,8 +104,8 @@ func test_peace_council_emits_state_changed():
 	state.active_wars.append(war)
 	var s := await _instance(state)
 	watch_signals(s)
-	var row: HBoxContainer = s.get_node("%ListVBox").get_child(0)
-	var btn: Button = row.get_child(1)
+	var row: VBoxContainer = s.get_node("%ListVBox").get_child(0)
+	var btn: Button = row.get_child(1).get_child(0)
 	btn.emit_signal("pressed")
 	assert_signal_emitted(s, "state_changed")
 
@@ -120,7 +120,11 @@ func _war(state: Node, attacker_id: String = "islam", defender_id: String = "zor
 	state.active_wars.append(war)
 	return war
 
-func _row(s: ConflictSection) -> HBoxContainer:
+# 0 = Sobór Pokojowy, 1 = biały pokój, 2 = pokój z aneksją
+func _button(s: ConflictSection, index: int) -> Button:
+	return _row(s).get_child(1).get_child(index)
+
+func _row(s: ConflictSection) -> VBoxContainer:
 	return s.get_node("%ListVBox").get_child(0)
 
 func _details(s: ConflictSection) -> String:
@@ -131,10 +135,10 @@ func test_peace_refusals_are_visible_text():
 	add_child_autofree(state)
 	_war(state)
 	var s := await _instance(state)
-	assert_eq(_row(s).get_child_count(), 4)
-	assert_eq(_row(s).get_child(2).text, "Biały pokój")
-	assert_true(_row(s).get_child(2).disabled)
-	assert_true(_row(s).get_child(3).disabled)
+	assert_eq(_row(s).get_child(1).get_child_count(), 3)
+	assert_eq(_button(s, 1).text, "Biały pokój")
+	assert_true(_button(s, 1).disabled)
+	assert_true(_button(s, 2).disabled)
 	assert_string_contains(_details(s), "Biały pokój: odmówią, dopóki ich zmęczenie nie przekroczy 40.")
 	assert_string_contains(_details(s), "Pokój z aneksją: najpierw zdobądź prowincję")
 	assert_string_contains(_row(s).get_child(0).get_child(0).text, "Spór graniczny")
@@ -148,7 +152,7 @@ func test_annexation_button_takes_the_occupied_province():
 	var s := await _instance(state)
 	assert_string_contains(_details(s), "Okupujesz: Persja")
 	watch_signals(s)
-	_row(s).get_child(3).emit_signal("pressed")
+	_button(s, 2).emit_signal("pressed")
 	assert_eq(state.province_graph.get_province("persja").owner, "islam")
 	assert_signal_emitted(s, "state_changed")
 	assert_false(s.visible)
@@ -160,8 +164,8 @@ func test_white_peace_button_ends_the_war_without_annexation():
 	war.contested_provinces = ["persja"]
 	state.get_religion("zoroastrianism").war_weariness = 41.0
 	var s := await _instance(state)
-	assert_true(_row(s).get_child(3).disabled)
-	_row(s).get_child(2).emit_signal("pressed")
+	assert_true(_button(s, 2).disabled)
+	_button(s, 1).emit_signal("pressed")
 	assert_eq(state.active_wars.size(), 0)
 	assert_eq(state.province_graph.get_province("persja").owner, "zoroastrianism")
 
@@ -170,15 +174,15 @@ func test_defender_annexes_what_it_occupies():
 	add_child_autofree(state)
 	var war := _war(state, "zoroastrianism", "islam")
 	var s := await _instance(state)
-	assert_eq(_row(s).get_child(3).text, "Pokój z aneksją")
-	assert_true(_row(s).get_child(3).disabled)
+	assert_eq(_button(s, 2).text, "Pokój z aneksją")
+	assert_true(_button(s, 2).disabled)
 	assert_string_contains(_details(s), "Pokój z aneksją: najpierw zdobądź prowincję (mapa → Kontratakuj).")
 	war.counter_provinces = ["persja"]
 	state.get_religion("zoroastrianism").war_weariness = 61.0
 	s.refresh()
 	await get_tree().process_frame
 	assert_string_contains(_details(s), "Okupujesz: Persja")
-	_row(s).get_child(3).emit_signal("pressed")
+	_button(s, 2).emit_signal("pressed")
 	assert_eq(state.province_graph.get_province("persja").owner, "islam")
 
 func test_own_occupied_land_is_named_with_the_way_out():
@@ -190,7 +194,7 @@ func test_own_occupied_land_is_named_with_the_way_out():
 		var s := await _instance(state)
 		assert_string_contains(_details(s), "Okupują Twoje: Mezopotamia. Dopóki trwa okupacja, możesz je odbijać z mapy.")
 		assert_false(_details(s).contains("Okupujesz"))
-		assert_true(_row(s).get_child(3).disabled, "cudzej okupacji nie da się zaanektować")
+		assert_true(_button(s, 2).disabled, "cudzej okupacji nie da się zaanektować")
 		assert_string_contains(_details(s), "Pokój z aneksją: najpierw odbij własne prowincje.")
 
 func test_nobody_is_told_to_recapture_when_it_is_too_late():
@@ -239,8 +243,8 @@ func _open_war_state() -> Node:
 
 func _assert_nobody_can_act(state: Node, s: ConflictSection) -> void:
 	for i in [1, 2, 3]:
-		assert_true(_row(s).get_child(i).disabled, "zablokowany: %d" % i)
-		_row(s).get_child(i).emit_signal("pressed")
+		assert_true(_button(s, i - 1).disabled, "zablokowany: %d" % i)
+		_button(s, i - 1).emit_signal("pressed")
 	assert_eq(state.active_wars.size(), 1)
 	assert_eq(state.get_player_religion().prestige, 100)
 
@@ -248,7 +252,7 @@ func test_defeated_player_cannot_decide_about_war():
 	var state := _open_war_state()
 	var s := await _instance(state)
 	for i in [1, 2, 3]:
-		assert_false(_row(s).get_child(i).disabled, "przed klęską: %d" % i)
+		assert_false(_button(s, i - 1).disabled, "przed klęską: %d" % i)
 	state.get_player_religion().defeated_at_turn = 1
 	s.refresh()
 	await get_tree().process_frame
@@ -310,7 +314,7 @@ func test_double_click_on_the_council_costs_one_council():
 	var shell := await _world_shell(state)
 	var viewport := shell.get_viewport()
 	var s: ConflictSection = shell.find_child("ConflictSection", true, false)
-	var council: Button = _row(s).get_child(1)
+	var council: Button = _button(s, 0)
 	var position := council.get_global_transform() * (council.size * 0.5)
 	# Każde odświeżenie listy udaje, że trwało dłużej niż blokada: musi zostać ustawiona jeszcze raz, po ostatnim.
 	var during_refresh: Array[int] = []
@@ -325,7 +329,7 @@ func test_double_click_on_the_council_costs_one_council():
 	assert_gt(during_refresh.size(), 0)
 	assert_gt(during_refresh.max(), 0, "blokada działa już w trakcie odświeżania")
 	InputGuard.prolong(s)
-	assert_true(_row(s).get_child(1).get_global_rect().has_point(position),
+	assert_true(_button(s, 0).get_global_rect().has_point(position),
 		"test ma sens tylko, gdy pod kursorem jest nadal Sobór")
 	await _click_at(viewport, position)
 	assert_eq(state.get_player_religion().prestige, 75)
@@ -364,7 +368,7 @@ func test_council_label_shows_its_cost():
 	add_child_autofree(state)
 	_war(state)
 	var s := await _instance(state)
-	assert_eq(_row(s).get_child(1).text, "Sobór Pokojowy (%d⚑)" % DiplomacyManager.PEACE_COUNCIL_PRESTIGE_COST)
+	assert_eq(_button(s, 0).text, "Sobór Pokojowy (%d⚑)" % DiplomacyManager.PEACE_COUNCIL_PRESTIGE_COST)
 
 # === Wiele wojen: lista się przewija, relacje zostają na ekranie ===
 
@@ -426,11 +430,11 @@ func test_double_click_on_peace_does_not_end_the_next_war():
 	var shell := await _world_shell(state)
 	var viewport := shell.get_viewport()
 	var s: ConflictSection = shell.find_child("ConflictSection", true, false)
-	var first: Button = _row(s).get_child(2)
+	var first: Button = _button(s, 1)
 	var position := first.get_global_transform() * (first.size * 0.5)
 	await _click_at(viewport, position)
 	assert_eq(state.active_wars.size(), 1)
-	var next: Button = _row(s).get_child(2)
+	var next: Button = _button(s, 1)
 	assert_true(next.get_global_rect().has_point(position),
 		"test ma sens tylko, gdy pod kursorem jest przycisk drugiej wojny")
 	assert_false(next.disabled)
diff --git a/tests/ui/test_war_decision_dialog.gd b/tests/ui/test_war_decision_dialog.gd
index 59477cc..e4519ca 100644
--- a/tests/ui/test_war_decision_dialog.gd
+++ b/tests/ui/test_war_decision_dialog.gd
@@ -493,8 +493,9 @@ func test_end_turn_and_war_controls_fit_1280x720() -> void:
 	assert_eq(rows.size(), 3, "wiersz na każdą wojnę")
 	for row: Node in rows:
 		assert_true(row.is_visible_in_tree())
-		for i in range(1, 4):
-			assert_true(Rect2(0, 0, 1280, 720).encloses(row.get_child(i).get_global_rect()), row.get_child(i).text)
+		for button: Button in row.get_child(1).get_children():
+			var rect := button.get_global_rect()
+			assert_true(rect.position.x >= 0.0 and rect.end.x <= 1280.0, button.text)
 
 # Zachód potępia islam, a gracz (Bizancjum) ma z islamem napięcie 60.
 func _condemnation(state: Node) -> RelationState:
diff --git a/tests/ui/test_world_tab_integration.gd b/tests/ui/test_world_tab_integration.gd
index fea5a65..8ac4f76 100644
--- a/tests/ui/test_world_tab_integration.gd
+++ b/tests/ui/test_world_tab_integration.gd
@@ -156,8 +156,8 @@ func test_full_loop_peace_council_ends_war():
 	var conflict: ConflictSection = world.get_node("%ConflictSection")
 	assert_true(conflict.visible)
 
-	var row: HBoxContainer = conflict.get_node("%ListVBox").get_child(0)
-	var peace_btn: Button = row.get_child(1)
+	var row: VBoxContainer = conflict.get_node("%ListVBox").get_child(0)
+	var peace_btn: Button = row.get_child(1).get_child(0)
 	peace_btn.emit_signal("pressed")
 
 	# Weariness zmalał per spec 04 sek.4
@@ -176,7 +176,7 @@ func test_full_loop_end_turn_advances():
 
 func test_action_panel_stays_inside_1280_in_every_bond():
 	for row: Array in [["vassal", "RenounceButton"], ["patron", "ReleaseButton"],
-			["alliance", "BreakAllianceButton"], ["grievance", "RewanzButton"], ["council", "PickerContainer"]]:
+			["alliance", "BreakAllianceButton"], ["grievance", "RewanzButton"], ["council", "PickerContainer"], ["vassal_council", "PickerContainer"]]:
 		var state := _make_state()
 		add_child_autofree(state)
 		var player: Religion = state.get_player_religion()
@@ -184,7 +184,7 @@ func test_action_panel_stays_inside_1280_in_every_bond():
 		var rel := DiplomacyManager.new().get_or_create_relation(state, player.id, west.id)
 		match row[0]:
 			"vassal": player.suzerain_id = west.id
-			"patron": west.suzerain_id = player.id
+			"patron", "vassal_council": west.suzerain_id = player.id
 			"alliance":
 				rel.alliance_active = true
 				rel.vassalage_ended_turn = state.current_turn	# widać też powód blokady patronatu
@@ -206,6 +206,10 @@ func test_action_panel_stays_inside_1280_in_every_bond():
 		world.preselect_religion(west.id)
 		if row[0] == "council":
 			world.get_node("%ActionPanel").get_node("%EcuCouncilButton").emit_signal("pressed")
+		if row[0] == "vassal_council":
+			player.prestige = 1000
+			world.get_node("%ActionPanel").refresh()
+			world.get_node("%ActionPanel").get_node("%VassalCouncilButton").emit_signal("pressed")
 		for i in 4:
 			await get_tree().process_frame
 		var panel: ActionPanel = world.get_node("%ActionPanel")
````

- [ ] **Step 2: Uruchom zmienione testy i zobacz, że padają.** Padają testy wierszy wojny, bo przyciski są jeszcze obok opisu.

- [ ] **Step 3: Kod.** Nałóż blok, potem uruchom `godot --headless --path . --import`:

````diff
diff --git a/scenes/ui/factions/FactionsTab.tscn b/scenes/ui/factions/FactionsTab.tscn
index 2b9fb53..3bef9c6 100644
--- a/scenes/ui/factions/FactionsTab.tscn
+++ b/scenes/ui/factions/FactionsTab.tscn
@@ -7,11 +7,18 @@ script = ExtResource("1")
 anchor_right = 1.0
 anchor_bottom = 1.0
 
-[node name="MarginContainer" type="MarginContainer" parent="."]
+[node name="Scroll" type="ScrollContainer" parent="."]
 anchor_right = 1.0
 anchor_bottom = 1.0
+horizontal_scroll_mode = 0
 
-[node name="CardsContainer" type="HBoxContainer" parent="MarginContainer"]
+[node name="Gutter" type="MarginContainer" parent="Scroll"]
+size_flags_horizontal = 3
+theme_override_constants/margin_left = 0
+theme_override_constants/margin_top = 0
+theme_override_constants/margin_right = 16
+theme_override_constants/margin_bottom = 0
+
+[node name="CardsContainer" type="VBoxContainer" parent="Scroll/Gutter"]
 unique_name_in_owner = true
 size_flags_horizontal = 3
-size_flags_vertical = 3
diff --git a/scenes/ui/faith/FaithTab.tscn b/scenes/ui/faith/FaithTab.tscn
index b7dbdeb..43085b3 100644
--- a/scenes/ui/faith/FaithTab.tscn
+++ b/scenes/ui/faith/FaithTab.tscn
@@ -16,14 +16,6 @@ anchor_bottom = 1.0
 [node name="VBox" type="HBoxContainer" parent="."]
 anchor_right = 1.0
 anchor_bottom = 1.0
-offset_left = 20.0
-offset_top = 20.0
-offset_right = -20.0
-offset_bottom = -20.0
-
-[node name="AxisRadar" parent="VBox" instance=ExtResource("2")]
-unique_name_in_owner = true
-size_flags_horizontal = 4
 
 [node name="Scroll" type="ScrollContainer" parent="VBox"]
 unique_name_in_owner = true
@@ -60,3 +52,7 @@ size_flags_horizontal = 3
 [node name="OwnActionCard" parent="VBox/Scroll/Gutter/Manuscript" instance=ExtResource("8")]
 unique_name_in_owner = true
 size_flags_horizontal = 3
+
+[node name="AxisRadar" parent="VBox/Scroll/Gutter/Manuscript" instance=ExtResource("2")]
+unique_name_in_owner = true
+size_flags_horizontal = 4
diff --git a/scenes/ui/world/ActionPanel.tscn b/scenes/ui/world/ActionPanel.tscn
index 26b5d9b..5cbae3d 100644
--- a/scenes/ui/world/ActionPanel.tscn
+++ b/scenes/ui/world/ActionPanel.tscn
@@ -68,7 +68,7 @@ text = "Dostępne akcje"
 theme_type_variation = &"Heading"
 
 [node name="ActionsGrid" type="GridContainer" parent="IndicatorsHBox/RightCol"]
-columns = 2
+columns = 1
 
 [node name="AllianceButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
 unique_name_in_owner = true
diff --git a/scenes/ui/world/RelationList.tscn b/scenes/ui/world/RelationList.tscn
index 96c2e62..f58747e 100644
--- a/scenes/ui/world/RelationList.tscn
+++ b/scenes/ui/world/RelationList.tscn
@@ -4,7 +4,7 @@
 
 [node name="RelationList" type="ScrollContainer"]
 script = ExtResource("1")
-custom_minimum_size = Vector2(380, 0)
+custom_minimum_size = Vector2(160, 0)
 
 [node name="ItemsVBox" type="VBoxContainer" parent="."]
 unique_name_in_owner = true
diff --git a/scenes/ui/world/WorldTab.tscn b/scenes/ui/world/WorldTab.tscn
index 55ef028..11ce4d2 100644
--- a/scenes/ui/world/WorldTab.tscn
+++ b/scenes/ui/world/WorldTab.tscn
@@ -21,7 +21,7 @@ unique_name_in_owner = true
 size_flags_vertical = 3
 
 [node name="ListPanel" type="PanelContainer" parent="VBox/MasterDetail"]
-custom_minimum_size = Vector2(420, 0)
+custom_minimum_size = Vector2(200, 0)
 
 [node name="RelationList" parent="VBox/MasterDetail/ListPanel" instance=ExtResource("3")]
 unique_name_in_owner = true
diff --git a/scripts/ui/factions/FactionsTab.gd b/scripts/ui/factions/FactionsTab.gd
index 8562550..13b8ec2 100644
--- a/scripts/ui/factions/FactionsTab.gd
+++ b/scripts/ui/factions/FactionsTab.gd
@@ -5,7 +5,7 @@ signal state_changed
 
 const FactionCardScene := preload("res://scenes/ui/factions/FactionCard.tscn")
 
-@onready var _cards_container: HBoxContainer = %CardsContainer
+@onready var _cards_container: VBoxContainer = %CardsContainer
 
 var state: Node = null
 
diff --git a/scripts/ui/world/ConflictSection.gd b/scripts/ui/world/ConflictSection.gd
index bd1023d..e1274b6 100644
--- a/scripts/ui/world/ConflictSection.gd
+++ b/scripts/ui/world/ConflictSection.gd
@@ -75,8 +75,9 @@ func _closed_text() -> String:
 		return "Gra jest rozstrzygnięta."
 	return ""
 
-func _build_row(war: War, player_id: String) -> HBoxContainer:
-	var row := HBoxContainer.new()
+func _build_row(war: War, player_id: String) -> VBoxContainer:
+	var row := VBoxContainer.new()
+	var buttons := HBoxContainer.new()
 	var is_attacker := war.attacker_id == player_id
 	var other_id := war.other_side(player_id)
 	var other: Religion = state.get_religion(other_id)
@@ -84,8 +85,8 @@ func _build_row(war: War, player_id: String) -> HBoxContainer:
 	var wm := WarManager.new()
 
 	var info := VBoxContainer.new()
-	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
 	row.add_child(info)
+	row.add_child(buttons)
 	var title := Label.new()
 	title.text = "🔥 %s · %s · %s · %s" % [
 		other.display_name,
@@ -100,7 +101,7 @@ func _build_row(war: War, player_id: String) -> HBoxContainer:
 
 	var closed := _closed_text()
 	var council_cost := DiplomacyManager.PEACE_COUNCIL_PRESTIGE_COST
-	var council := _add_button(row, "Sobór Pokojowy (%d⚑)" % council_cost, _on_peace_council_pressed.bind(war))
+	var council := _add_button(buttons, "Sobór Pokojowy (%d⚑)" % council_cost, _on_peace_council_pressed.bind(war))
 	council.disabled = closed != "" or player.prestige < council_cost
 
 	var lines: Array[String] = ["Bitwy wygrane: Ty %d, oni %d · zmęczenie: Ty %d, oni %d" % [
@@ -129,8 +130,8 @@ func _build_row(war: War, player_id: String) -> HBoxContainer:
 		lines.append(closed)
 	elif council.disabled:
 		lines.append("Sobór Pokojowy: potrzeba %d prestiżu, masz %d." % [council_cost, player.prestige])
-	_add_peace_button(row, wm, war, "Biały pokój", {}, lines, closed != "")
-	_add_peace_button(row, wm, war, "Pokój z aneksją", wm.annexation_terms(war, state), lines, closed != "")
+	_add_peace_button(buttons, wm, war, "Biały pokój", {}, lines, closed != "")
+	_add_peace_button(buttons, wm, war, "Pokój z aneksją", wm.annexation_terms(war, state), lines, closed != "")
 
 	var details := Label.new()
 	details.name = "Details"
@@ -140,17 +141,16 @@ func _build_row(war: War, player_id: String) -> HBoxContainer:
 	info.add_child(details)
 	return row
 
-func _add_button(row: HBoxContainer, text: String, action: Callable) -> Button:
+func _add_button(buttons: HBoxContainer, text: String, action: Callable) -> Button:
 	var btn := Button.new()
 	btn.text = text
-	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
 	btn.pressed.connect(action)
-	row.add_child(btn)
+	buttons.add_child(btn)
 	return btn
 
 # Powód odmowy trafia do widocznych szczegółów wojny, nie tylko do podpowiedzi.
-func _add_peace_button(row: HBoxContainer, wm: WarManager, war: War, text: String, terms: Dictionary, lines: Array[String], closed: bool) -> void:
-	var btn := _add_button(row, text, _on_peace_pressed.bind(war, terms))
+func _add_peace_button(buttons: HBoxContainer, wm: WarManager, war: War, text: String, terms: Dictionary, lines: Array[String], closed: bool) -> void:
+	var btn := _add_button(buttons, text, _on_peace_pressed.bind(war, terms))
 	var reason := wm.peace_block_reason(war, state.player_religion_id, terms, state)
 	btn.disabled = closed or reason != ""
 	if btn.disabled and not closed:	# po klęsce lub końcu gry jeden wspólny powód zamiast osobnych
````

- [ ] **Step 4: TEST.** Oczekiwane: 105 skryptów, 1666 testów, wszystkie przechodzą, brak `SCRIPT ERROR`.

- [ ] **Step 5: Commit** (tylko pliki z listy razem z ich `.uid`): `feat(ui): treść zakładek mieści się w połowie okna (etap 25a)`

## Chunk 2: Powłoka

### Task 4: Mapa w tle, górny pasek, okna i ostrzeżenia

Najważniejsza zmiana. `MainShell` układa mapę pod spodem, `TopBar` u góry i `GameWindow` z prawej. Ostrzeżenia wychodzą z `Header` do nowego `AlertBar`, a testy ostrzeżeń z `test_header.gd` do `test_alert_bar.gd`. Zmiany zależą od siebie, dlatego są w jednym zadaniu.

**Files:**
- `scenes/ui/AlertBar.tscn`
- `scenes/ui/Header.tscn`
- `scenes/ui/MainShell.tscn`
- `scenes/ui/TabBar.tscn`
- `scenes/ui/map/MapTab.tscn`
- `scenes/ui/map/ProvinceDetailPanel.tscn`
- `scripts/ui/AlertBar.gd`
- `scripts/ui/Header.gd`
- `scripts/ui/MainShell.gd`
- `scripts/ui/TabBar.gd`
- `scripts/ui/UIConstants.gd`
- `scripts/ui/map/MapTab.gd`
- `tests/ui/test_alert_bar.gd`
- `tests/ui/test_defense_actions.gd`
- `tests/ui/test_header.gd`
- `tests/ui/test_main_shell.gd`
- `tests/ui/test_map_layout.gd`
- `tests/ui/test_province_war_actions.gd`
- `tests/ui/test_tab_bar.gd`
- `tests/ui/test_war_decision_dialog.gd`

- [ ] **Step 1: Testy.** Nałóż blok:

````diff
diff --git a/tests/ui/test_alert_bar.gd b/tests/ui/test_alert_bar.gd
new file mode 100644
index 0000000..6dea4e2
--- /dev/null
+++ b/tests/ui/test_alert_bar.gd
@@ -0,0 +1,440 @@
+extends GutTest
+
+# Ostrzeżenia pod górnym paskiem (spec 25): frakcje, zagrożone prowincje i postęp do zwycięstwa.
+
+const AlertBarScene := preload("res://scenes/ui/AlertBar.tscn")
+const GameStateScript := preload("res://scripts/engine/GameState.gd")
+
+func _make_state() -> Node:
+	var gs: Node = GameStateScript.new()
+	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
+	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
+	gs.initialize("islam", religions, graph)
+	return gs
+
+func _instance_bar(state: Node) -> AlertBar:
+	var bar: AlertBar = AlertBarScene.instantiate()
+	add_child_autofree(bar)
+	bar.size = Vector2(1200, 80)
+	await get_tree().process_frame
+	bar.bind_state(state)
+	return bar
+
+func test_faction_alert_visible_when_tension_over_80():
+	var state := _make_state()
+	add_child_autofree(state)
+	var player: Religion = state.get_player_religion()
+	player.factions[0].tension = 85.0
+	player.factions[0].influence = 50.0	 # dominant
+	var bar := await _instance_bar(state)
+	assert_true(bar.get_node("%FactionAlert").visible)
+
+func test_faction_alert_hidden_when_low_tension():
+	var state := _make_state()
+	add_child_autofree(state)
+	var bar := await _instance_bar(state)
+	assert_false(bar.get_node("%FactionAlert").visible)
+
+func test_alerts_non_dominant_faction_with_display_name():
+	var state := _make_state()
+	add_child_autofree(state)
+	state.get_player_religion().get_faction("sufis").tension = 90.0
+	var bar := await _instance_bar(state)
+	var alert: Button = bar.get_node("%FactionAlert")
+	assert_true(alert.visible)
+	assert_eq(alert.text, "⚠ Frakcja Sufici: napięcie 90")
+
+# sufis po turze ostrzegawczej, islam ma dwie prowincje: rozłam możliwy.
+func _make_sufis_imminent(state: Node, tension: float) -> void:
+	var sufis: Faction = state.get_player_religion().get_faction("sufis")
+	sufis.tension = tension
+	sufis.turns_in_phase3 = 1
+	var i := 0
+	for prov: Province in state.province_graph.all_provinces():
+		prov.owner = "islam" if i < 2 else "zoroastrianism"
+		i += 1
+
+func test_alert_prefers_splitting_faction_over_more_tense():
+	var state := _make_state()
+	add_child_autofree(state)
+	_make_sufis_imminent(state, 90.0)
+	state.get_player_religion().get_faction("ulama").tension = 99.0
+	var bar := await _instance_bar(state)
+	assert_eq(bar.get_node("%FactionAlert").text, "⚠ Sufici: schizma w następnej turze!")
+	TurnManager.new().process_turn(state)
+	assert_null(state.get_player_religion().get_faction("sufis"))
+
+func test_alert_no_schism_text_when_tension_will_decay():
+	var state := _make_state()
+	add_child_autofree(state)
+	_make_sufis_imminent(state, 85.5)
+	var bar := await _instance_bar(state)
+	assert_eq(bar.get_node("%FactionAlert").text, "⚠ Frakcja Sufici: napięcie 85")
+
+func test_alert_picks_most_tense_faction():
+	var state := _make_state()
+	add_child_autofree(state)
+	var player: Religion = state.get_player_religion()
+	player.get_faction("ulama").tension = 85.0
+	player.get_faction("sufis").tension = 95.0
+	var bar := await _instance_bar(state)
+	assert_eq(bar.get_node("%FactionAlert").text, "⚠ Frakcja Sufici: napięcie 95")
+
+# --- Postęp do zwycięstwa (spec 23 etap 3c) ---
+
+const EAST := "eastern_christianity"
+
+func _set_counter(state: Node, religion_id: String, counter: String, turns: int) -> void:
+	if not state.victory_progress.has(religion_id):
+		state.victory_progress[religion_id] = {}
+	state.victory_progress[religion_id][counter] = turns
+
+func _required(counter: String) -> int:
+	for entry: Dictionary in VictoryManager.VICTORY_COUNTERS:
+		if entry["counter"] == counter:
+			return entry["required"]
+	return 0
+
+# Licznik, któremu brakuje `left` tur do wygranej, niezależnie od progu.
+func _set_left(state: Node, religion_id: String, counter: String, left: int) -> void:
+	_set_counter(state, religion_id, counter, _required(counter) - left)
+
+func _bar_for(state: Node) -> AlertBar:
+	add_child_autofree(state)
+	return await _instance_bar(state)
+
+func test_victory_progress_hidden_without_counters() -> void:
+	var state := _make_state()
+	_set_counter(state, EAST, "prestige_hegemony_turns", 0)
+	var bar := await _bar_for(state)
+	assert_false(bar.get_node("%RivalVictory").visible)
+	assert_false(bar.get_node("%OwnVictory").visible)
+
+func test_shows_rival_progress_as_warning() -> void:
+	var state := _make_state()
+	state.get_religion(EAST).prestige = 100000
+	_set_left(state, EAST, "prestige_hegemony_turns", 3)
+	var bar := await _bar_for(state)
+	var label: Button = bar.get_node("%RivalVictory")
+	assert_true(label.visible)
+	assert_eq(label.text, "👑 Za 3 tury wygra: %s" % state.get_religion(EAST).display_name)
+	assert_eq(label.theme_type_variation, &"AlertButton")
+	assert_ne(label.mouse_filter, Control.MOUSE_FILTER_IGNORE, "tooltip musi działać")
+	assert_false(bar.get_node("%OwnVictory").visible)
+
+func test_shows_own_progress_without_warning() -> void:
+	var state := _make_state()
+	state.get_player_religion().prestige = 100000
+	_set_left(state, "islam", "prestige_hegemony_turns", 5)
+	var bar := await _bar_for(state)
+	var label: Label = bar.get_node("%OwnVictory")
+	assert_true(label.visible)
+	assert_eq(label.text, "👑 Za 5 tur wygrasz")
+	assert_eq(label.theme_type_variation, &"AlertLabel")
+	assert_ne(label.mouse_filter, Control.MOUSE_FILTER_IGNORE, "tooltip musi działać")
+	assert_false(bar.get_node("%RivalVictory").visible)
+
+# Lista oznacza warunki niespełnione, więc testy ustawiają też prowincje i prestiż.
+func _islam_owns_the_rest(state: Node) -> void:
+	for province: Province in state.province_graph.all_provinces():
+		if province.id != "konstantynopol" and not VictoryManager.SLAVIC_SACRED_GROVES_IDS.has(province.id):
+			province.owner = "islam"
+
+# Najszersza nazwa religii, jaka może powstać w grze: „Plemienna Starszyzna (Schizma)”.
+func _slavic_schism(state: Node, birth_turn: int) -> Religion:
+	var slavs: Religion = state.get_religion("slavic_paganism")
+	state.current_turn = birth_turn
+	var child := SchismManager.new().trigger_schism(slavs.get_faction("plemienna_starszyzna"), slavs, state)
+	child.prestige = 100000
+	return child
+
+func _many_counters_state() -> Node:
+	var state := _make_state()
+	_islam_owns_the_rest(state)
+	state.get_religion(EAST).prestige = 100000
+	state.get_religion("slavic_paganism").homeland_secured = true
+	_set_left(state, EAST, "prestige_hegemony_turns", 4)
+	_set_left(state, "slavic_paganism", "slavic_sacred_groves_turns", 1)
+	_set_left(state, "islam", "holy_land_turns", 15)
+	_set_left(state, "islam", "domination_turns", 2)
+	return state
+
+func test_picks_the_nearest_rival_and_the_nearest_own_victory() -> void:
+	var state := _many_counters_state()
+	var bar := await _bar_for(state)
+	assert_eq(bar.get_node("%RivalVictory").text,
+		"👑 Za 1 turę wygra: %s" % state.get_religion("slavic_paganism").display_name)
+	assert_eq(bar.get_node("%OwnVictory").text, "👑 Za 2 tury wygrasz")
+
+func test_tooltip_lists_every_progress_with_its_rule() -> void:
+	var state := _many_counters_state()
+	var bar := await _bar_for(state)
+	var tooltip: String = bar.get_node("%RivalVictory").tooltip_text
+	assert_eq(bar.get_node("%OwnVictory").tooltip_text, tooltip)
+	var east_name: String = state.get_religion(EAST).display_name
+	for expected: Array in [
+			[east_name + ": Hegemonia prestiżu", "prestige_hegemony_turns", 4],
+			[state.get_religion("slavic_paganism").display_name + ": Ziemia Świętych Gajów", "slavic_sacred_groves_turns", 1],
+			["Ty: Dominacja terytorialna", "domination_turns", 2],
+			["Ty: Święta Ziemia", "holy_land_turns", 15]]:
+		var required := _required(expected[1])
+		assert_string_contains(tooltip, "%s %d/%d, za %s" % [
+			expected[0], required - expected[2], required, UIConstants.turns_text(expected[2])])
+	var entries := VictoryManager.new().victory_progress_list(state)
+	assert_eq(entries.size(), 4)
+	for entry: Dictionary in entries:
+		assert_string_contains(tooltip, entry["rule"])
+	assert_false(tooltip.contains("wygra pierwszy z listy"), "bez remisu")
+	assert_string_contains(tooltip, "Gra kończy się przy pierwszej wygranej.")
+	assert_string_ends_with(tooltip, "Utrata warunku zeruje licznik.")
+
+func test_victory_progress_follows_changes_and_disappears() -> void:
+	var state := _make_state()
+	state.get_religion(EAST).prestige = 100000
+	_set_counter(state, EAST, "prestige_hegemony_turns", 5)
+	var bar := await _bar_for(state)
+	assert_true(bar.get_node("%RivalVictory").visible)
+	state.get_religion(EAST).prestige = 0
+	_set_counter(state, EAST, "prestige_hegemony_turns", 0)
+	state.get_player_religion().prestige = 100000
+	_set_left(state, "islam", "prestige_hegemony_turns", 9)
+	bar.refresh()
+	assert_false(bar.get_node("%RivalVictory").visible)
+	assert_eq(bar.get_node("%OwnVictory").text, "👑 Za 9 tur wygrasz")
+	_set_counter(state, "islam", "prestige_hegemony_turns", 0)
+	bar.refresh()
+	assert_false(bar.get_node("%OwnVictory").visible)
+
+const RIVAL_UNMET_NOTE := "warunek teraz niespełniony; licznik wyzeruje się na koniec tury, jeśli go nie odzyska."
+const OWN_UNMET_NOTE := "warunek teraz niespełniony; licznik wyzeruje się na koniec tury, jeśli go nie odzyskasz."
+
+# Akcje gracza i decyzje wojenne odświeżają nagłówek bez process_turn, więc licznik jeszcze stoi.
+func test_marks_progress_broken_during_the_turn() -> void:
+	var state := _make_state()
+	state.get_religion(EAST).prestige = 100000
+	_set_left(state, EAST, "prestige_hegemony_turns", 3)
+	var bar := await _bar_for(state)
+	var label: Button = bar.get_node("%RivalVictory")
+	assert_false(label.tooltip_text.contains("niespełniony"))
+	state.get_religion(EAST).prestige = 0
+	bar.refresh()
+	assert_true(label.visible)
+	assert_eq(label.text, "👑 Może za 3 tury wygra: %s" % state.get_religion(EAST).display_name)
+	assert_string_contains(label.tooltip_text, RIVAL_UNMET_NOTE)
+
+func test_marks_own_broken_progress() -> void:
+	var state := _make_state()
+	_set_left(state, "islam", "prestige_hegemony_turns", 1)
+	state.get_player_religion().prestige = 0
+	var bar := await _bar_for(state)
+	var label: Label = bar.get_node("%OwnVictory")
+	assert_true(label.visible)
+	assert_eq(label.text, "👑 Może za 1 turę wygrasz")
+	assert_string_contains(label.tooltip_text, OWN_UNMET_NOTE)
+
+# Niespełniony licznik z mniejszą liczbą tur nie zasłania spełnionego zagrożenia.
+func test_prefers_a_met_rival_over_a_nearer_unmet_one() -> void:
+	var state := _make_state()
+	state.get_religion(EAST).prestige = 100000
+	_set_left(state, EAST, "prestige_hegemony_turns", 9)
+	_set_left(state, "western_christianity", "holy_land_turns", 1)
+	var bar := await _bar_for(state)
+	var label: Button = bar.get_node("%RivalVictory")
+	assert_eq(label.text, "👑 Za 9 tur wygra: %s" % state.get_religion(EAST).display_name)
+	assert_string_contains(label.tooltip_text, GameOverDialog.reason_name("holy_land"))
+
+func test_prefers_a_met_own_victory_over_a_nearer_unmet_one() -> void:
+	var state := _make_state()
+	state.get_player_religion().prestige = 100000
+	_set_left(state, "islam", "prestige_hegemony_turns", 9)
+	_set_left(state, "islam", "holy_land_turns", 1)
+	var bar := await _bar_for(state)
+	assert_eq(bar.get_node("%OwnVictory").text, "👑 Za 9 tur wygrasz")
+
+# Remis tłumi napis tylko między dwoma spełnionymi.
+func test_shows_both_on_a_tie_between_met_and_unmet() -> void:
+	var state := _make_state()
+	state.get_player_religion().prestige = 100000
+	_set_left(state, "islam", "prestige_hegemony_turns", 2)
+	_set_left(state, EAST, "holy_land_turns", 2)
+	var bar := await _bar_for(state)
+	assert_eq(bar.get_node("%OwnVictory").text, "👑 Za 2 tury wygrasz")
+	assert_eq(bar.get_node("%RivalVictory").text,
+		"👑 Może za 2 tury wygra: %s" % state.get_religion(EAST).display_name)
+	assert_true(bar.get_node("%RivalVictory").visible)
+	assert_false(bar.get_node("%OwnVictory").tooltip_text.contains("wygra pierwszy z listy"))
+
+# Oba niespełnione: wygra ten, kto odzyska warunek, więc żaden nie znika (ID rywala przed i po islamie).
+func test_shows_both_on_an_unmet_tie() -> void:
+	for rival_id: String in [EAST, "western_christianity"]:
+		var state := _make_state()
+		_set_left(state, "islam", "holy_land_turns", 2)
+		_set_left(state, rival_id, "holy_land_turns", 2)
+		var bar := await _bar_for(state)
+		assert_true(bar.get_node("%RivalVictory").visible, rival_id)
+		assert_true(bar.get_node("%OwnVictory").visible, rival_id)
+		assert_false(bar.get_node("%OwnVictory").tooltip_text.contains("wygra pierwszy z listy"), rival_id)
+
+# W jednej turze wygra tylko mniejsze ID: eastern_christianity < islam < slavic_paganism.
+func test_promises_only_one_winner_on_a_tie() -> void:
+	var state := _many_counters_state()
+	_set_left(state, "slavic_paganism", "slavic_sacred_groves_turns", 2)
+	var bar := await _bar_for(state)
+	assert_eq(bar.get_node("%OwnVictory").text, "👑 Za 2 tury wygrasz")
+	assert_false(bar.get_node("%RivalVictory").visible)
+	assert_string_contains(bar.get_node("%OwnVictory").tooltip_text, "wygra pierwszy z listy")
+	_set_left(state, EAST, "prestige_hegemony_turns", 2)
+	bar.refresh()
+	assert_eq(bar.get_node("%RivalVictory").text, "👑 Za 2 tury wygra: %s" % state.get_religion(EAST).display_name)
+	assert_true(bar.get_node("%RivalVictory").visible)
+	assert_false(bar.get_node("%OwnVictory").visible)
+
+func test_tooltip_explains_the_schism_grace() -> void:
+	var state := _make_state()
+	var child := _slavic_schism(state, 1)
+	_set_left(state, child.id, "prestige_hegemony_turns", 5)
+	var bar := await _bar_for(state)
+	var label: Button = bar.get_node("%RivalVictory")
+	var grace := UIConstants.turns_text(VictoryManager.SCHISM_GRACE_TURNS)
+	assert_eq(label.text, "👑 Za %s wygra: %s" % [grace, child.display_name])
+	assert_string_contains(label.tooltip_text, "za %s (do tego czasu nie może wygrać: okres ochronny po schizmie)" % grace)
+	state.current_turn = child.birth_turn + VictoryManager.SCHISM_GRACE_TURNS
+	bar.refresh()
+	assert_eq(label.text, "👑 Za 5 tur wygra: %s" % child.display_name)
+	assert_false(label.tooltip_text.contains("okres ochronny"))
+
+func test_victory_progress_ignores_defeated_religion() -> void:
+	var state := _make_state()
+	state.get_religion(EAST).prestige = 100000
+	_set_counter(state, EAST, "prestige_hegemony_turns", 6)
+	var bar := await _bar_for(state)
+	assert_true(bar.get_node("%RivalVictory").visible)
+	state.get_religion(EAST).defeated_at_turn = 4
+	bar.refresh()
+	assert_false(bar.get_node("%RivalVictory").visible)
+
+func test_victory_progress_hidden_after_any_game_end() -> void:
+	for reason: String in ["prestige_hegemony", "islam_caliphate", "turn_limit"]:
+		var state := _many_counters_state()
+		assert_eq(VictoryManager.new().victory_progress_list(state).size(), 4)
+		var outcome := GameOutcome.new()
+		outcome.winner_id = EAST
+		outcome.reason = reason
+		state.game_outcome = outcome
+		var bar := await _bar_for(state)
+		assert_false(bar.get_node("%RivalVictory").visible, reason)
+		assert_false(bar.get_node("%OwnVictory").visible, reason)
+
+# Liczba na ekranie = liczba kliknięć „Zakończ turę” do końca gry.
+func test_countdown_matches_end_turn_clicks() -> void:
+	var state := _make_state()
+	state.get_religion(EAST).prestige = 100000
+	add_child_autofree(state)
+	var shell: MainShell = load("res://scenes/ui/MainShell.tscn").instantiate()
+	add_child_autofree(shell)
+	shell.bind_state(state)
+	var label: Button = shell.get_node("%AlertBar").get_node("%RivalVictory")
+	var button: Button = shell.get_node("%Header").get_node("%EndTurnButton")
+	button.emit_signal("pressed")
+	for left in range(VictoryManager.PRESTIGE_HEGEMONY_TURNS_REQUIRED - 1, 0, -1):
+		assert_null(state.game_outcome, "zostało %d" % left)
+		assert_string_starts_with(label.text, "👑 Za %s wygra: " % UIConstants.turns_text(left))
+		button.emit_signal("pressed")
+	assert_not_null(state.game_outcome)
+	if state.game_outcome != null:
+		assert_eq(state.game_outcome.winner_id, EAST)
+	assert_false(label.visible)
+
+func test_turns_text_uses_polish_plural() -> void:
+	var expected := {1: "1 turę", 2: "2 tury", 4: "4 tury", 5: "5 tur", 11: "11 tur", 12: "12 tur",
+		14: "14 tur", 19: "19 tur", 21: "21 tur", 22: "22 tury", 49: "49 tur"}
+	for n: int in expected:
+		assert_eq(UIConstants.turns_text(n), expected[n])
+
+func test_threatened_provinces_are_counted_and_named() -> void:
+	var state := _make_state()
+	var bar := await _bar_for(state)
+	var alert: Button = bar.get_node("%ThreatAlert")
+	assert_false(alert.visible)
+	state.province_graph.get_province("mezopotamia").pressure["zoroastrianism"] = 60.0
+	bar.refresh()
+	assert_true(alert.visible)
+	assert_eq(alert.text, "⚠ Zagrożone prowincje: 1")
+	assert_string_contains(alert.tooltip_text, "Mezopotamia")
+	state.get_player_religion().defeated_at_turn = 1
+	bar.refresh()
+	assert_false(alert.visible)
+
+func test_every_alert_leads_to_the_place_where_it_can_be_handled() -> void:
+	var state := _make_state()
+	for id: String in ["lewant", "persja"]:
+		state.province_graph.get_province(id).owner = "islam"
+		state.province_graph.get_province(id).pressure["zoroastrianism"] = 90.0
+	state.get_player_religion().get_faction("sufis").tension = 90.0
+	state.get_religion(EAST).prestige = 100000
+	_set_left(state, EAST, "prestige_hegemony_turns", 3)
+	var bar := await _bar_for(state)
+	watch_signals(bar)
+	bar.get_node("%FactionAlert").emit_signal("pressed")
+	assert_signal_emitted_with_parameters(bar, "tab_requested", ["factions"])
+	bar.get_node("%RivalVictory").emit_signal("pressed")
+	assert_signal_emitted_with_parameters(bar, "religion_requested", [EAST])
+	var shown: Array[String] = []
+	for i in 3:
+		bar.get_node("%ThreatAlert").emit_signal("pressed")
+		shown.append(get_signal_parameters(bar, "province_requested")[0])
+	assert_ne(shown[0], shown[1], "drugie kliknięcie pokazuje następną")
+	assert_eq(shown[2], shown[0], "potem od początku")
+
+# Otwarte okno zostawia połowę szerokości; nic się nie nakłada, a za długi napis jest przycinany.
+func test_all_alerts_fit_next_to_an_open_window() -> void:
+	for long: bool in [false, true]:
+		var state := _make_state()
+		add_child_autofree(state)
+		_islam_owns_the_rest(state)
+		var rival := _slavic_schism(state, 100)
+		state.current_turn = 120
+		var faction: Faction = state.get_player_religion().get_faction("sufis")
+		faction.display_name = "Plemienna Starszyzna"
+		if long:
+			faction.display_name = "Cesarze-Teologowie ".repeat(10)
+			rival.display_name = "Plemienna Starszyzna ".repeat(10)
+		faction.tension = 90.0
+		faction.turns_in_phase3 = 1
+		state.province_graph.get_province("lewant").pressure["zoroastrianism"] = 90.0
+		_set_left(state, rival.id, "prestige_hegemony_turns", 9)
+		_set_left(state, "islam", "holy_land_turns", 19)
+		var shell: MainShell = load("res://scenes/ui/MainShell.tscn").instantiate()
+		add_child_autofree(shell)
+		shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
+		shell.size = Vector2(1280, 720)
+		shell.bind_state(state)
+		shell.set_current_tab("world")
+		for i in 4:
+			await get_tree().process_frame
+		var bar: AlertBar = shell.get_node("%AlertBar")
+		var taken: Array[Rect2] = []
+		for name_: String in ["%FactionAlert", "%ThreatAlert", "%RivalVictory", "%OwnVictory"]:
+			var chip: Control = bar.get_node(name_)
+			assert_true(chip.visible, name_)
+			var rect := chip.get_global_rect()
+			assert_lte(rect.end.x, shell.get_node("%GameWindow").global_position.x, "%s pod oknem" % name_)
+			assert_gte(rect.position.y, shell.get_node("%TopBar").get_global_rect().end.y, "%s pod paskiem" % name_)
+			assert_false(taken.any(func(other: Rect2) -> bool: return other.intersects(rect)), name_)
+			taken.append(rect)
+			if not long:
+				assert_gte(chip.size.x, UIConstants.text_width(chip), "%s przycięty" % name_)
+		assert_string_starts_with(bar.get_node("%RivalVictory").text, "👑 Za 9 tur wygra: ")
+		if long:
+			for name_: String in ["%FactionAlert", "%RivalVictory"]:
+				assert_gt(bar.get_node(name_).size.x, 300.0, "%s czytelny mimo przycięcia" % name_)
+		assert_eq(bar.get_node("%FactionAlert").tooltip_text, bar.get_node("%FactionAlert").text, "pełna nazwa w podpowiedzi")
+		rival.prestige = 0
+		state.province_graph.get_province("jerozolima").owner = EAST
+		shell.refresh()
+		await get_tree().process_frame
+		assert_eq(bar.get_node("%OwnVictory").text, "👑 Może za 19 tur wygrasz")
+		assert_string_starts_with(bar.get_node("%RivalVictory").text, "👑 Może za 9 tur wygra: ")
+		for name_: String in ["%RivalVictory", "%OwnVictory"]:
+			assert_lte(bar.get_node(name_).get_global_rect().end.x, shell.get_node("%GameWindow").global_position.x, name_)
+		assert_almost_eq(bar.needed_height(), bar.get_combined_minimum_size().y, 0.5, "wyliczona wysokość wierszy")
diff --git a/tests/ui/test_alert_bar.gd.uid b/tests/ui/test_alert_bar.gd.uid
new file mode 100644
index 0000000..1de5c6b
--- /dev/null
+++ b/tests/ui/test_alert_bar.gd.uid
@@ -0,0 +1 @@
+uid://dnqrk1h3f6tur
diff --git a/tests/ui/test_defense_actions.gd b/tests/ui/test_defense_actions.gd
index 8f67e05..dda28e3 100644
--- a/tests/ui/test_defense_actions.gd
+++ b/tests/ui/test_defense_actions.gd
@@ -178,11 +178,11 @@ func test_reaction_from_the_map_refreshes_the_shell_and_fits_1280x720() -> void:
 	for button_name: String in ["%SuppressButton", "%DialogButton", "%IgnoreButton"]:
 		var rect: Rect2 = defense.get_node(button_name).get_global_rect()
 		assert_true(Rect2(0, 0, 1280, 720).encloses(rect), "%s: %s" % [button_name, rect])
-	var map_button: Button = shell.get_node("%TabBar").get_node("%MapButton")
-	assert_string_ends_with(map_button.text, "(1)")
+	var alert: Button = shell.get_node("%AlertBar").get_node("%ThreatAlert")
+	assert_string_ends_with(alert.text, ": 1")
 	await _wait_out_the_guard()
 	defense.get_node("%IgnoreButton").emit_signal("pressed")
-	assert_eq(map_button.text, UITabBar.LABELS["map"], "reakcja odświeża całą powłokę")
+	assert_false(alert.visible, "reakcja odświeża całą powłokę")
 
 # Najdłuższe opisy: misja i odliczanie. Opis z kosztami nie może być ucięty przez przewijany panel.
 func test_warning_and_buttons_are_not_clipped_and_do_not_widen_the_panel() -> void:
@@ -206,7 +206,7 @@ func test_warning_and_buttons_are_not_clipped_and_do_not_widen_the_panel() -> vo
 # Przewinięcie z poprzedniej prowincji mogłoby ukryć opis nad przyciskami.
 func test_selecting_a_province_scrolls_the_panel_to_the_top() -> void:
 	var state := _state(80.0)
-	var shell := await _viewport_shell(state, 420)
+	var shell := await _viewport_shell(state, 320)
 	await _select(shell, "tracja")
 	var scroll: ScrollContainer = _detail(shell).get_node("%Scroll")
 	scroll.scroll_vertical = 100000
diff --git a/tests/ui/test_header.gd b/tests/ui/test_header.gd
index e2ebe06..5c62838 100644
--- a/tests/ui/test_header.gd
+++ b/tests/ui/test_header.gd
@@ -58,21 +58,6 @@ func test_header_wars_label_gray_when_no_active():
 	assert_eq(h.get_node("%WarsLabel").text, "⚔ brak wojen")
 	assert_lt(h.get_node("%WarsLabel").modulate.r, 1.0)
 
-func test_header_faction_alert_visible_when_tension_over_80():
-	var state := _make_state()
-	add_child_autofree(state)
-	var player: Religion = state.get_player_religion()
-	player.factions[0].tension = 85.0
-	player.factions[0].influence = 50.0	 # dominant
-	var h := await _instance_header(state)
-	assert_true(h.get_node("%FactionAlertLabel").visible)
-
-func test_header_faction_alert_hidden_when_low_tension():
-	var state := _make_state()
-	add_child_autofree(state)
-	var h := await _instance_header(state)
-	assert_false(h.get_node("%FactionAlertLabel").visible)
-
 func test_header_end_turn_button_emits_signal():
 	var state := _make_state()
 	add_child_autofree(state)
@@ -89,356 +74,6 @@ func test_header_end_turn_advances_turn():
 	h.get_node("%EndTurnButton").emit_signal("pressed")
 	assert_eq(state.current_turn, initial_turn + 1)
 
-func test_header_alerts_non_dominant_faction_with_display_name():
-	var state := _make_state()
-	add_child_autofree(state)
-	state.get_player_religion().get_faction("sufis").tension = 90.0
-	var h := await _instance_header(state)
-	var alert: Label = h.get_node("%FactionAlertLabel")
-	assert_true(alert.visible)
-	assert_eq(alert.text, "⚠ Frakcja Sufici: napięcie 90")
-
-# sufis po turze ostrzegawczej, islam ma dwie prowincje: rozłam możliwy.
-func _make_sufis_imminent(state: Node, tension: float) -> void:
-	var sufis: Faction = state.get_player_religion().get_faction("sufis")
-	sufis.tension = tension
-	sufis.turns_in_phase3 = 1
-	var i := 0
-	for prov: Province in state.province_graph.all_provinces():
-		prov.owner = "islam" if i < 2 else "zoroastrianism"
-		i += 1
-
-func test_header_alert_prefers_splitting_faction_over_more_tense():
-	var state := _make_state()
-	add_child_autofree(state)
-	_make_sufis_imminent(state, 90.0)
-	state.get_player_religion().get_faction("ulama").tension = 99.0
-	var h := await _instance_header(state)
-	assert_eq(h.get_node("%FactionAlertLabel").text, "⚠ Sufici: schizma w następnej turze!")
-	TurnManager.new().process_turn(state)
-	assert_null(state.get_player_religion().get_faction("sufis"))
-
-func test_header_alert_no_schism_text_when_tension_will_decay():
-	var state := _make_state()
-	add_child_autofree(state)
-	_make_sufis_imminent(state, 85.5)
-	var h := await _instance_header(state)
-	assert_eq(h.get_node("%FactionAlertLabel").text, "⚠ Frakcja Sufici: napięcie 85")
-
-# Późna gra w Cesarstwie: długa nazwa frakcji nie może wypchnąć przycisku poza 1280 px.
-func _assert_header_fits_viewport(faction_name: String) -> void:
-	var state: Node = GameStateScript.new()
-	state.initialize("eastern_christianity",
-		ReligionLoader.load_from_file("res://data/religions_historical.json"),
-		ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json"))
-	add_child_autofree(state)
-	state.current_turn = 120
-	var player: Religion = state.get_player_religion()
-	player.prestige = 1170
-	var faction: Faction = player.get_faction("cesarze_teologowie")
-	faction.display_name = faction_name
-	faction.influence = 0.4
-	faction.tension = 90.0
-	faction.turns_in_phase3 = 1
-	var h := await _instance_header(state)
-	h.size = Vector2(1280, 32)
-	await get_tree().process_frame
-	await get_tree().process_frame
-	var alert: Label = h.get_node("%FactionAlertLabel")
-	var button: Button = h.get_node("%EndTurnButton")
-	assert_lte(h.get_combined_minimum_size().x, 1280.0, "minimum nagłówka")
-	assert_lte(button.position.x + button.size.x, 1280.0, "przycisk w oknie")
-	assert_gt(alert.size.x, 100.0, "ostrzeżenie widoczne")
-	var full := "⚠ %s: schizma w następnej turze!" % faction_name
-	assert_eq(alert.text, full)
-	assert_eq(alert.tooltip_text, full)
-	assert_ne(alert.mouse_filter, Control.MOUSE_FILTER_IGNORE, "tooltip musi działać")
-
-func test_header_fits_viewport_with_late_game_schism_warning():
-	await _assert_header_fits_viewport("Cesarze-Teologowie")
-
-func test_header_fits_viewport_with_very_long_faction_name():
-	await _assert_header_fits_viewport("Cesarze-Teologowie ".repeat(10))
-
-func test_header_alert_picks_most_tense_faction():
-	var state := _make_state()
-	add_child_autofree(state)
-	var player: Religion = state.get_player_religion()
-	player.get_faction("ulama").tension = 85.0
-	player.get_faction("sufis").tension = 95.0
-	var h := await _instance_header(state)
-	assert_eq(h.get_node("%FactionAlertLabel").text, "⚠ Frakcja Sufici: napięcie 95")
-
-# --- Postęp do zwycięstwa (spec 23 etap 3c) ---
-
-const EAST := "eastern_christianity"
-
-func _set_counter(state: Node, religion_id: String, counter: String, turns: int) -> void:
-	if not state.victory_progress.has(religion_id):
-		state.victory_progress[religion_id] = {}
-	state.victory_progress[religion_id][counter] = turns
-
-func _required(counter: String) -> int:
-	for entry: Dictionary in VictoryManager.VICTORY_COUNTERS:
-		if entry["counter"] == counter:
-			return entry["required"]
-	return 0
-
-# Licznik, któremu brakuje `left` tur do wygranej, niezależnie od progu.
-func _set_left(state: Node, religion_id: String, counter: String, left: int) -> void:
-	_set_counter(state, religion_id, counter, _required(counter) - left)
-
-func _header_for(state: Node) -> Header:
-	add_child_autofree(state)
-	return await _instance_header(state)
-
-func test_turns_text_uses_polish_plural() -> void:
-	var expected := {1: "1 turę", 2: "2 tury", 4: "4 tury", 5: "5 tur", 11: "11 tur", 12: "12 tur",
-		14: "14 tur", 19: "19 tur", 21: "21 tur", 22: "22 tury", 49: "49 tur"}
-	for n: int in expected:
-		assert_eq(UIConstants.turns_text(n), expected[n])
-
-func test_header_victory_progress_hidden_without_counters() -> void:
-	var state := _make_state()
-	_set_counter(state, EAST, "prestige_hegemony_turns", 0)
-	var h := await _header_for(state)
-	assert_false(h.get_node("%RivalVictoryLabel").visible)
-	assert_false(h.get_node("%OwnVictoryLabel").visible)
-	assert_true(h.get_node("%Spacer").visible)
-
-func test_header_shows_rival_progress_as_warning() -> void:
-	var state := _make_state()
-	state.get_religion(EAST).prestige = 100000
-	_set_left(state, EAST, "prestige_hegemony_turns", 3)
-	var h := await _header_for(state)
-	var label: Label = h.get_node("%RivalVictoryLabel")
-	assert_true(label.visible)
-	assert_eq(label.text, "👑 Za 3 tury wygra: %s" % state.get_religion(EAST).display_name)
-	assert_eq(label.theme_type_variation, &"Warning")
-	assert_ne(label.mouse_filter, Control.MOUSE_FILTER_IGNORE, "tooltip musi działać")
-	assert_false(h.get_node("%OwnVictoryLabel").visible)
-
-func test_header_shows_own_progress_without_warning() -> void:
-	var state := _make_state()
-	state.get_player_religion().prestige = 100000
-	_set_left(state, "islam", "prestige_hegemony_turns", 5)
-	var h := await _header_for(state)
-	var label: Label = h.get_node("%OwnVictoryLabel")
-	assert_true(label.visible)
-	assert_eq(label.text, "👑 Za 5 tur wygrasz")
-	assert_eq(label.theme_type_variation, &"")
-	assert_true(h.get_node("%Spacer").visible, "sam własny postęp nie wypełnia wiersza")
-	assert_ne(label.mouse_filter, Control.MOUSE_FILTER_IGNORE, "tooltip musi działać")
-	assert_false(h.get_node("%RivalVictoryLabel").visible)
-
-# Lista oznacza warunki niespełnione, więc testy ustawiają też prowincje i prestiż.
-func _islam_owns_the_rest(state: Node) -> void:
-	for province: Province in state.province_graph.all_provinces():
-		if province.id != "konstantynopol" and not VictoryManager.SLAVIC_SACRED_GROVES_IDS.has(province.id):
-			province.owner = "islam"
-
-# Najszersza nazwa religii, jaka może powstać w grze: „Plemienna Starszyzna (Schizma)”.
-func _slavic_schism(state: Node, birth_turn: int) -> Religion:
-	var slavs: Religion = state.get_religion("slavic_paganism")
-	state.current_turn = birth_turn
-	var child := SchismManager.new().trigger_schism(slavs.get_faction("plemienna_starszyzna"), slavs, state)
-	child.prestige = 100000
-	return child
-
-func _many_counters_state() -> Node:
-	var state := _make_state()
-	_islam_owns_the_rest(state)
-	state.get_religion(EAST).prestige = 100000
-	state.get_religion("slavic_paganism").homeland_secured = true
-	_set_left(state, EAST, "prestige_hegemony_turns", 4)
-	_set_left(state, "slavic_paganism", "slavic_sacred_groves_turns", 1)
-	_set_left(state, "islam", "holy_land_turns", 15)
-	_set_left(state, "islam", "domination_turns", 2)
-	return state
-
-func test_header_picks_the_nearest_rival_and_the_nearest_own_victory() -> void:
-	var state := _many_counters_state()
-	var h := await _header_for(state)
-	assert_eq(h.get_node("%RivalVictoryLabel").text,
-		"👑 Za 1 turę wygra: %s" % state.get_religion("slavic_paganism").display_name)
-	assert_eq(h.get_node("%OwnVictoryLabel").text, "👑 Za 2 tury wygrasz")
-
-func test_header_tooltip_lists_every_progress_with_its_rule() -> void:
-	var state := _many_counters_state()
-	var h := await _header_for(state)
-	var tooltip: String = h.get_node("%RivalVictoryLabel").tooltip_text
-	assert_eq(h.get_node("%OwnVictoryLabel").tooltip_text, tooltip)
-	var east_name: String = state.get_religion(EAST).display_name
-	for expected: Array in [
-			[east_name + ": Hegemonia prestiżu", "prestige_hegemony_turns", 4],
-			[state.get_religion("slavic_paganism").display_name + ": Ziemia Świętych Gajów", "slavic_sacred_groves_turns", 1],
-			["Ty: Dominacja terytorialna", "domination_turns", 2],
-			["Ty: Święta Ziemia", "holy_land_turns", 15]]:
-		var required := _required(expected[1])
-		assert_string_contains(tooltip, "%s %d/%d, za %s" % [
-			expected[0], required - expected[2], required, UIConstants.turns_text(expected[2])])
-	var entries := VictoryManager.new().victory_progress_list(state)
-	assert_eq(entries.size(), 4)
-	for entry: Dictionary in entries:
-		assert_string_contains(tooltip, entry["rule"])
-	assert_false(tooltip.contains("wygra pierwszy z listy"), "bez remisu")
-	assert_string_contains(tooltip, "Gra kończy się przy pierwszej wygranej.")
-	assert_string_ends_with(tooltip, "Utrata warunku zeruje licznik.")
-
-func test_header_victory_progress_follows_changes_and_disappears() -> void:
-	var state := _make_state()
-	state.get_religion(EAST).prestige = 100000
-	_set_counter(state, EAST, "prestige_hegemony_turns", 5)
-	var h := await _header_for(state)
-	assert_true(h.get_node("%RivalVictoryLabel").visible)
-	state.get_religion(EAST).prestige = 0
-	_set_counter(state, EAST, "prestige_hegemony_turns", 0)
-	state.get_player_religion().prestige = 100000
-	_set_left(state, "islam", "prestige_hegemony_turns", 9)
-	h.refresh()
-	assert_false(h.get_node("%RivalVictoryLabel").visible)
-	assert_eq(h.get_node("%OwnVictoryLabel").text, "👑 Za 9 tur wygrasz")
-	_set_counter(state, "islam", "prestige_hegemony_turns", 0)
-	h.refresh()
-	assert_false(h.get_node("%OwnVictoryLabel").visible)
-
-const RIVAL_UNMET_NOTE := "warunek teraz niespełniony; licznik wyzeruje się na koniec tury, jeśli go nie odzyska."
-const OWN_UNMET_NOTE := "warunek teraz niespełniony; licznik wyzeruje się na koniec tury, jeśli go nie odzyskasz."
-
-# Akcje gracza i decyzje wojenne odświeżają nagłówek bez process_turn, więc licznik jeszcze stoi.
-func test_header_marks_progress_broken_during_the_turn() -> void:
-	var state := _make_state()
-	state.get_religion(EAST).prestige = 100000
-	_set_left(state, EAST, "prestige_hegemony_turns", 3)
-	var h := await _header_for(state)
-	var label: Label = h.get_node("%RivalVictoryLabel")
-	assert_false(label.tooltip_text.contains("niespełniony"))
-	state.get_religion(EAST).prestige = 0
-	h.refresh()
-	assert_true(label.visible)
-	assert_eq(label.text, "👑 Może za 3 tury wygra: %s" % state.get_religion(EAST).display_name)
-	assert_string_contains(label.tooltip_text, RIVAL_UNMET_NOTE)
-
-func test_header_marks_own_broken_progress() -> void:
-	var state := _make_state()
-	_set_left(state, "islam", "prestige_hegemony_turns", 1)
-	state.get_player_religion().prestige = 0
-	var h := await _header_for(state)
-	var label: Label = h.get_node("%OwnVictoryLabel")
-	assert_true(label.visible)
-	assert_eq(label.text, "👑 Może za 1 turę wygrasz")
-	assert_string_contains(label.tooltip_text, OWN_UNMET_NOTE)
-
-# Niespełniony licznik z mniejszą liczbą tur nie zasłania spełnionego zagrożenia.
-func test_header_prefers_a_met_rival_over_a_nearer_unmet_one() -> void:
-	var state := _make_state()
-	state.get_religion(EAST).prestige = 100000
-	_set_left(state, EAST, "prestige_hegemony_turns", 9)
-	_set_left(state, "western_christianity", "holy_land_turns", 1)
-	var h := await _header_for(state)
-	var label: Label = h.get_node("%RivalVictoryLabel")
-	assert_eq(label.text, "👑 Za 9 tur wygra: %s" % state.get_religion(EAST).display_name)
-	assert_string_contains(label.tooltip_text, GameOverDialog.reason_name("holy_land"))
-
-func test_header_prefers_a_met_own_victory_over_a_nearer_unmet_one() -> void:
-	var state := _make_state()
-	state.get_player_religion().prestige = 100000
-	_set_left(state, "islam", "prestige_hegemony_turns", 9)
-	_set_left(state, "islam", "holy_land_turns", 1)
-	var h := await _header_for(state)
-	assert_eq(h.get_node("%OwnVictoryLabel").text, "👑 Za 9 tur wygrasz")
-
-# Remis tłumi napis tylko między dwoma spełnionymi.
-func test_header_shows_both_on_a_tie_between_met_and_unmet() -> void:
-	var state := _make_state()
-	state.get_player_religion().prestige = 100000
-	_set_left(state, "islam", "prestige_hegemony_turns", 2)
-	_set_left(state, EAST, "holy_land_turns", 2)
-	var h := await _header_for(state)
-	assert_eq(h.get_node("%OwnVictoryLabel").text, "👑 Za 2 tury wygrasz")
-	assert_eq(h.get_node("%RivalVictoryLabel").text,
-		"👑 Może za 2 tury wygra: %s" % state.get_religion(EAST).display_name)
-	assert_true(h.get_node("%RivalVictoryLabel").visible)
-	assert_false(h.get_node("%OwnVictoryLabel").tooltip_text.contains("wygra pierwszy z listy"))
-
-# Oba niespełnione: wygra ten, kto odzyska warunek, więc żaden nie znika (ID rywala przed i po islamie).
-func test_header_shows_both_on_an_unmet_tie() -> void:
-	for rival_id: String in [EAST, "western_christianity"]:
-		var state := _make_state()
-		_set_left(state, "islam", "holy_land_turns", 2)
-		_set_left(state, rival_id, "holy_land_turns", 2)
-		var h := await _header_for(state)
-		assert_true(h.get_node("%RivalVictoryLabel").visible, rival_id)
-		assert_true(h.get_node("%OwnVictoryLabel").visible, rival_id)
-		assert_false(h.get_node("%OwnVictoryLabel").tooltip_text.contains("wygra pierwszy z listy"), rival_id)
-
-# W jednej turze wygra tylko mniejsze ID: eastern_christianity < islam < slavic_paganism.
-func test_header_promises_only_one_winner_on_a_tie() -> void:
-	var state := _many_counters_state()
-	_set_left(state, "slavic_paganism", "slavic_sacred_groves_turns", 2)
-	var h := await _header_for(state)
-	assert_eq(h.get_node("%OwnVictoryLabel").text, "👑 Za 2 tury wygrasz")
-	assert_false(h.get_node("%RivalVictoryLabel").visible)
-	assert_string_contains(h.get_node("%OwnVictoryLabel").tooltip_text, "wygra pierwszy z listy")
-	_set_left(state, EAST, "prestige_hegemony_turns", 2)
-	h.refresh()
-	assert_eq(h.get_node("%RivalVictoryLabel").text, "👑 Za 2 tury wygra: %s" % state.get_religion(EAST).display_name)
-	assert_true(h.get_node("%RivalVictoryLabel").visible)
-	assert_false(h.get_node("%OwnVictoryLabel").visible)
-
-func test_header_tooltip_explains_the_schism_grace() -> void:
-	var state := _make_state()
-	var child := _slavic_schism(state, 1)
-	_set_left(state, child.id, "prestige_hegemony_turns", 5)
-	var h := await _header_for(state)
-	var label: Label = h.get_node("%RivalVictoryLabel")
-	var grace := UIConstants.turns_text(VictoryManager.SCHISM_GRACE_TURNS)
-	assert_eq(label.text, "👑 Za %s wygra: %s" % [grace, child.display_name])
-	assert_string_contains(label.tooltip_text, "za %s (do tego czasu nie może wygrać: okres ochronny po schizmie)" % grace)
-	state.current_turn = child.birth_turn + VictoryManager.SCHISM_GRACE_TURNS
-	h.refresh()
-	assert_eq(label.text, "👑 Za 5 tur wygra: %s" % child.display_name)
-	assert_false(label.tooltip_text.contains("okres ochronny"))
-
-func test_header_victory_progress_ignores_defeated_religion() -> void:
-	var state := _make_state()
-	state.get_religion(EAST).prestige = 100000
-	_set_counter(state, EAST, "prestige_hegemony_turns", 6)
-	var h := await _header_for(state)
-	assert_true(h.get_node("%RivalVictoryLabel").visible)
-	state.get_religion(EAST).defeated_at_turn = 4
-	h.refresh()
-	assert_false(h.get_node("%RivalVictoryLabel").visible)
-
-func test_header_victory_progress_hidden_after_any_game_end() -> void:
-	for reason: String in ["prestige_hegemony", "islam_caliphate", "turn_limit"]:
-		var state := _many_counters_state()
-		assert_eq(VictoryManager.new().victory_progress_list(state).size(), 4)
-		var outcome := GameOutcome.new()
-		outcome.winner_id = EAST
-		outcome.reason = reason
-		state.game_outcome = outcome
-		var h := await _header_for(state)
-		assert_false(h.get_node("%RivalVictoryLabel").visible, reason)
-		assert_false(h.get_node("%OwnVictoryLabel").visible, reason)
-
-# Liczba na ekranie = liczba kliknięć „Zakończ turę” do końca gry.
-func test_header_countdown_matches_end_turn_clicks() -> void:
-	var state := _make_state()
-	state.get_religion(EAST).prestige = 100000
-	var h := await _header_for(state)
-	var label: Label = h.get_node("%RivalVictoryLabel")
-	var button: Button = h.get_node("%EndTurnButton")
-	button.emit_signal("pressed")
-	for left in range(VictoryManager.PRESTIGE_HEGEMONY_TURNS_REQUIRED - 1, 0, -1):
-		assert_null(state.game_outcome, "zostało %d" % left)
-		assert_string_starts_with(label.text, "👑 Za %s wygra: " % UIConstants.turns_text(left))
-		button.emit_signal("pressed")
-	assert_not_null(state.game_outcome)
-	if state.game_outcome != null:
-		assert_eq(state.game_outcome.winner_id, EAST)
-	assert_false(label.visible)
-
 func test_header_shows_no_resources_or_food() -> void:
 	var state := _make_state()
 	add_child_autofree(state)
@@ -446,77 +81,35 @@ func test_header_shows_no_resources_or_food() -> void:
 	for label: Label in h.find_children("*", "Label", true, false):
 		assert_false(label.text.contains("📦") or label.text.contains("🌾"), str(label.name))
 
-# Prawdziwy MainShell (marginesy 24 px) w 1280x720: ostrzeżenie frakcji, rywal i własny postęp naraz.
-func _assert_all_alerts_fit(faction_name: String, rival_name: String = "", unmet: bool = false) -> Header:
-	var state := _make_state()
-	add_child_autofree(state)
-	# Komplet świętych miejsc, a przy okazji dwie prowincje, których wymaga rozłam.
-	_islam_owns_the_rest(state)
-	var rival_religion := _slavic_schism(state, 100)
-	if rival_name != "":
-		rival_religion.display_name = rival_name
-	state.current_turn = 120
-	state.get_player_religion().prestige = 1170
-	var faction: Faction = state.get_player_religion().get_faction("sufis")
-	faction.display_name = faction_name
-	faction.tension = 90.0
-	faction.turns_in_phase3 = 1
-	_set_left(state, rival_religion.id, "prestige_hegemony_turns", 9)
-	_set_left(state, "islam", "holy_land_turns", 19)
-	if unmet:
-		# Rywal bez przewagi prestiżu, gracz bez świętych miejsc.
-		rival_religion.prestige = 0
-		for province: Province in state.province_graph.provinces_with_owner("islam"):
-			if province.is_holy_site:
-				province.owner = "zoroastrianism"
-	var shell: MainShell = load("res://scenes/ui/MainShell.tscn").instantiate()
-	add_child_autofree(shell)
-	shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
-	shell.size = Vector2(1280, 720)
-	shell.bind_state(state)
-	await get_tree().process_frame
-	await get_tree().process_frame
-	var h: Header = shell.get_node("%Header")
-	var alert: Label = h.get_node("%FactionAlertLabel")
-	var rival: Label = h.get_node("%RivalVictoryLabel")
-	var own: Label = h.get_node("%OwnVictoryLabel")
-	var button: Button = h.get_node("%EndTurnButton")
-	for label: Label in [alert, rival, own]:
-		assert_true(label.visible, label.name)
-	assert_false(h.get_node("%Spacer").visible)
-	assert_lte(button.get_global_rect().end.x, shell.global_position.x + 1280.0, "przycisk w oknie")
-	assert_gt(alert.size.x, 300.0, "ostrzeżenie frakcji czytelne")
-	assert_gt(rival.size.x, 300.0, "rywal czytelny")
-	assert_lte(alert.get_global_rect().end.x, rival.global_position.x, "bez nakładania")
-	assert_lte(rival.get_global_rect().end.x, own.global_position.x, "bez nakładania")
-	assert_lte(own.get_global_rect().end.x, button.global_position.x, "własny postęp przed przyciskiem")
-	return h
-
-func _text_width(label: Label) -> float:
-	return label.get_theme_font("font").get_string_size(
-		label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
-
-func test_header_fits_all_alerts_with_the_longest_real_names() -> void:
-	var h := await _assert_all_alerts_fit("Plemienna Starszyzna")
-	assert_eq(h.get_node("%RivalVictoryLabel").text, "👑 Za 9 tur wygra: Plemienna Starszyzna (Schizma)")
-	assert_eq(h.get_node("%FactionAlertLabel").text, "⚠ Plemienna Starszyzna: schizma w następnej turze!")
-	for label_name: String in ["%FactionAlertLabel", "%RivalVictoryLabel", "%OwnVictoryLabel"]:
-		var label: Label = h.get_node(label_name)
-		assert_lte(_text_width(label), label.size.x, label_name + " nie jest przycięty")
-
-func test_header_fits_unmet_progress_with_the_longest_real_names() -> void:
-	var h := await _assert_all_alerts_fit("Plemienna Starszyzna", "", true)
-	assert_eq(h.get_node("%RivalVictoryLabel").text, "👑 Może za 9 tur wygra: Plemienna Starszyzna (Schizma)")
-	assert_eq(h.get_node("%OwnVictoryLabel").text, "👑 Może za 19 tur wygrasz")
-	for label_name: String in ["%FactionAlertLabel", "%RivalVictoryLabel", "%OwnVictoryLabel"]:
-		var label: Label = h.get_node(label_name)
-		assert_lte(_text_width(label), label.size.x, label_name + " nie jest przycięty")
-
-func test_header_fits_unmet_progress_with_absurdly_long_names() -> void:
-	var h := await _assert_all_alerts_fit("Cesarze-Teologowie ".repeat(10), "Plemienna Starszyzna ".repeat(10), true)
-	assert_string_starts_with(h.get_node("%RivalVictoryLabel").text, "👑 Może za 9 tur wygra: ")
-
-# Liczba tur stoi na początku, więc przycięcie długiej nazwy jej nie zasłoni.
-func test_header_fits_all_alerts_with_absurdly_long_names() -> void:
-	var h := await _assert_all_alerts_fit("Cesarze-Teologowie ".repeat(10), "Plemienna Starszyzna ".repeat(10))
-	assert_string_starts_with(h.get_node("%RivalVictoryLabel").text, "👑 Za 9 tur wygra: ")
+# Najdłuższa nazwa religii, czterocyfrowe liczby i liczniki na przyciskach mieszczą się w 1280 px.
+func test_top_bar_fits_the_smallest_window() -> void:
+	for name_: String in ["Plemienna Starszyzna (Schizma)", "Cesarze-Teologowie ".repeat(10)]:
+		var state := _make_state()
+		add_child_autofree(state)
+		state.current_turn = 199
+		var player: Religion = state.get_player_religion()
+		player.display_name = name_
+		player.prestige = 12345
+		for i in 12:
+			state.fruitless_returns.append("zoroastrianism")
+		for enemy: String in ["zoroastrianism", "eastern_christianity"]:
+			var war := War.new()
+			war.attacker_id = "islam"
+			war.defender_id = enemy
+			war.state = "BATTLING"
+			state.active_wars.append(war)
+		player.factions[0].tension = 90.0
+		player.interdict_grievance_from_id = "zoroastrianism"
+		player.interdict_grievance_until = 300
+		var shell: MainShell = load("res://scenes/ui/MainShell.tscn").instantiate()
+		add_child_autofree(shell)
+		shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
+		shell.size = Vector2(1280, 720)
+		shell.bind_state(state)
+		for i in 3:
+			await get_tree().process_frame
+		assert_lte(shell.get_node("%TopBar").get_combined_minimum_size().x, 1280.0, name_)
+		var h: Header = shell.get_node("%Header")
+		assert_lte(h.get_node("%WarsLabel").get_global_rect().end.x, shell.get_node("%TabBar").global_position.x, name_)
+		assert_lte(h.get_node("%EndTurnButton").get_global_rect().end.x, shell.global_position.x + 1280.0, name_)
+		assert_eq(h.get_node("%NameLabel").tooltip_text, name_)
diff --git a/tests/ui/test_main_shell.gd b/tests/ui/test_main_shell.gd
index efc78c7..0afd0e8 100644
--- a/tests/ui/test_main_shell.gd
+++ b/tests/ui/test_main_shell.gd
@@ -73,13 +73,17 @@ func test_main_shell_renders_map_view_in_map_tab():
 	assert_true(mapa_tab.visible)
 	assert_eq(mapa_tab.get_node("%MapView").get_node_count(), 26)
 
-func test_main_shell_hides_map_view_in_other_tabs():
+func test_the_map_stays_visible_under_every_window():
 	var state := _make_state()
 	add_child_autofree(state)
 	var shell := await _instance_shell(state)
-	shell.get_node("%TabBar").set_current_tab("world")
-	var map_view = shell.get_node("%MapTab")
-	assert_false(map_view.visible)
+	for tab: String in UITabBar.TABS:
+		shell.get_node("%TabBar").set_current_tab(tab)
+		assert_true(shell.get_node("%MapTab").visible, tab)
+		assert_true(shell.get_node("%GameWindow").visible, tab)
+		assert_eq(shell.get_node("%WindowTitle").text, MainShell.WINDOW_TITLES[tab])
+	shell.set_current_tab(UITabBar.MAP)
+	assert_false(shell.get_node("%GameWindow").visible)
 
 func test_shell_end_turn_refreshes():
 	var state := _make_state()
diff --git a/tests/ui/test_map_layout.gd b/tests/ui/test_map_layout.gd
index e93801f..0cce29a 100644
--- a/tests/ui/test_map_layout.gd
+++ b/tests/ui/test_map_layout.gd
@@ -53,17 +53,19 @@ func _town(id: String) -> Vector2:
 
 func test_the_map_fills_the_tab_and_the_panel_slides_over_it() -> void:
 	for extent: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 900)]:
-		await _shell(extent)
-		assert_eq(_map.get_global_rect(), _tab.get_global_rect())
+		var shell := await _shell(extent)
+		assert_eq(_map.get_global_rect(), Rect2(Vector2.ZERO, extent))
 		assert_false(_panel.visible)
-		assert_false(_tab.get_node("%CloseButton").visible)
+		assert_false(_tab.get_node("%CloseButton").is_visible_in_tree())
 		await _click(_town("egipt"))
 		assert_eq(_panel.current_province_id, "egipt")
 		assert_eq(_map.get_global_rect(), _tab.get_global_rect(), "panel nie zwęża mapy")
 		assert_true(_tab.get_global_rect().grow(1.0).encloses(_panel.get_global_rect()))
 		assert_lt(_town("egipt").x, _panel.get_global_rect().position.x, "wybrane miasto nie chowa się pod panelem")
 		var close: Rect2 = _tab.get_node("%CloseButton").get_global_rect()
-		assert_false(close.intersects(_panel.get_global_rect()))
+		assert_true(_panel.get_global_rect().encloses(close))
+		var bar: Rect2 = shell.get_node("%TopBar").get_global_rect()
+		assert_almost_eq(_panel.global_position.y, bar.end.y, 0.5, "panel zaczyna się pod paskiem")
 
 func test_the_panel_closes_with_the_button_escape_and_the_sea() -> void:
 	await _shell(Vector2i(1280, 720))
@@ -79,7 +81,7 @@ func test_the_panel_closes_with_the_button_escape_and_the_sea() -> void:
 				_map.show_whole_map()
 				await _click(_map.global_position + _map.to_view(Vector2(200, 600)))
 		assert_false(_panel.visible, way)
-		assert_false(_tab.get_node("%CloseButton").visible, way)
+		assert_false(_tab.get_node("%CloseButton").is_visible_in_tree(), way)
 		assert_eq(_map.selected_id, "", way)
 		assert_eq(_map.covered_right, 0.0, way)
 
@@ -97,7 +99,7 @@ func test_every_selected_town_stays_clear_of_the_panel_on_the_whole_map() -> voi
 	assert_lt(_town("persepolis").x, _panel.get_global_rect().position.x, "Cała mapa przy otwartym panelu")
 	_tab.close_panel()
 	var world := Rect2(_map.to_view(Vector2.ZERO), MapGeometry.shared().size * _map.zoom).grow(0.5)
-	assert_true(world.encloses(Rect2(Vector2.ZERO, _map.size)), "po zamknięciu nie zostaje pusty pas")
+	assert_true(world.encloses(_map.free_room()), "po zamknięciu nie zostaje pusty pas")
 
 func test_narrowing_the_window_keeps_the_selected_town_clear_of_the_panel() -> void:
 	await _shell(Vector2i(1720, 720))
@@ -153,23 +155,205 @@ func test_clicks_and_wheel_on_the_panel_do_not_reach_the_map() -> void:
 	assert_eq(_map.zoom, zoom)
 	assert_eq(_panel.current_province_id, "egipt")
 
-func test_changing_the_tab_keeps_the_view_and_the_selection() -> void:
+func test_a_window_replaces_the_province_and_keeps_the_view() -> void:
 	var shell := await _shell(Vector2i(1280, 720))
+	var window: Control = shell.get_node("%GameWindow")
 	await _click(_town("egipt"))
 	var town := _town("egipt")
-	assert_eq(_map.selected_id, "egipt")
 	shell.set_current_tab("faith")
-	shell.set_current_tab("map")
-	shell.refresh()
 	await _settle()
-	assert_almost_eq(_town("egipt"), town, Vector2.ONE * 0.1)
+	assert_false(_panel.visible)
+	assert_eq(_map.selected_id, "")
+	assert_eq(_map.covered_right, window.size.x)
+	assert_almost_eq(_town("egipt"), town, Vector2.ONE * 0.1, "okno nie przesuwa mapy")
+	_map.show_home()
+	await _click(_town("egipt"))
+	assert_false(window.visible, "prowincja zastępuje okno")
+	assert_eq(shell.get_node("%TabBar").current_tab, UITabBar.MAP)
+	assert_eq(_panel.current_province_id, "egipt")
+	assert_eq(_map.covered_right, _panel.size.x)
+
+func test_a_window_lies_between_the_bar_and_the_edges() -> void:
+	for extent: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(2560, 1440)]:
+		var shell := await _shell(extent)
+		var window: Control = shell.get_node("%GameWindow")
+		for tab: String in UITabBar.TABS:
+			shell.set_current_tab(tab)
+			await _settle()
+			var rect := window.get_global_rect()
+			assert_almost_eq(rect.end, Vector2(extent), Vector2.ONE, tab)
+			assert_almost_eq(rect.position.y, shell.get_node("%TopBar").get_global_rect().end.y, 0.5, tab)
+			assert_almost_eq(rect.size.x, clampf(extent.x * 0.5, MainShell.WINDOW_MIN_WIDTH, MainShell.WINDOW_MAX_WIDTH), 0.5, tab)
+
+func test_a_window_closes_with_the_button_escape_and_its_tab() -> void:
+	var shell := await _shell(Vector2i(1280, 720))
+	var window: Control = shell.get_node("%GameWindow")
+	var tab_button: Button = shell.get_node("%TabBar").get_node("%WorldButton")
+	for way: String in ["button", "escape", "tab"]:
+		await _click(tab_button.get_global_rect().get_center())
+		assert_true(window.visible, way)
+		match way:
+			"button":
+				await _click(shell.get_node("%WindowCloseButton").get_global_rect().get_center())
+			"escape":
+				await _escape()
+			"tab":
+				await _click(tab_button.get_global_rect().get_center())
+		assert_false(window.visible, way)
+		assert_eq(_map.covered_right, 0.0, way)
+		assert_true(tab_button.has_focus(), way)
+
+# Tab z klawiatury prowadzi z przycisku do okna, a nie przez miasta na mapie.
+func test_the_keyboard_goes_from_the_tab_to_its_window() -> void:
+	var shell := await _shell(Vector2i(1280, 720))
+	var tab_button: Button = shell.get_node("%TabBar").get_node("%FaithButton")
+	shell.set_current_tab("faith")
+	assert_eq(tab_button.find_next_valid_focus(), shell.get_node("%WindowCloseButton"))
+	shell.set_current_tab(UITabBar.MAP)
+	assert_ne(tab_button.find_next_valid_focus(), shell.get_node("%WindowCloseButton"))
+
+func test_clicks_on_a_window_do_not_reach_the_map() -> void:
+	var shell := await _shell(Vector2i(1280, 720))
+	shell.set_current_tab("factions")
+	await _settle()
+	watch_signals(_map)
+	var rect: Rect2 = shell.get_node("%GameWindow").get_global_rect()
+	for at: Vector2 in [rect.position + Vector2(8, 8), rect.get_center(), rect.end - Vector2(60, 8)]:
+		await _click(at)
+	assert_signal_not_emitted(_map, "province_selected")
+	assert_signal_not_emitted(_map, "selection_cleared")
+	assert_true(shell.get_node("%GameWindow").visible)
+
+func test_an_alert_opens_the_threatened_province_and_the_rival() -> void:
+	var shell := await _shell(Vector2i(1280, 720))
+	shell.get_node("%AlertBar").emit_signal("province_requested", "egipt")
+	await _settle()
 	assert_eq(_panel.current_province_id, "egipt")
 	assert_eq(_map.selected_id, "egipt")
-	assert_true(_map.get_node_for_id("egipt").is_selected)
+	shell.get_node("%AlertBar").emit_signal("religion_requested", "islam")
+	await _settle()
+	assert_false(_panel.visible)
+	assert_true(shell.get_node("%WorldTab").is_visible_in_tree())
+	assert_eq(shell.get_node("%WorldTab").get_node("%ActionPanel").target_id, "islam")
 
-func test_escape_under_a_dialog_does_not_close_the_panel() -> void:
+func test_end_turn_keeps_the_window_open() -> void:
+	var shell := await _shell(Vector2i(1280, 720))
+	shell.set_current_tab("world")
+	shell.get_node("%Header").get_node("%EndTurnButton").emit_signal("pressed")
+	await _settle()
+	assert_true(shell.get_node("%GameWindow").visible)
+	assert_true(shell.get_node("%WorldTab").visible)
+
+func _set_focus(shell: MainShell, usable: bool) -> void:
+	for child: Node in shell.get_children():
+		if child is Control:
+			child.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED if usable else Control.FOCUS_BEHAVIOR_DISABLED
+
+func test_escape_under_a_dialog_does_not_close_the_panel_or_the_window() -> void:
 	var shell := await _shell(Vector2i(1280, 720))
 	await _click(_town("egipt"))
-	shell.get_node("VBox").focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED	# tak robi MainShell pod okienkiem
+	_set_focus(shell, false)	# tak robi MainShell pod okienkiem
 	await _escape()
 	assert_true(_panel.visible)
+	_set_focus(shell, true)
+	shell.set_current_tab("faith")
+	_set_focus(shell, false)
+	await _escape()
+	assert_true(shell.get_node("%GameWindow").visible)
+
+# Pod przyciskiem dyplomacji pojawia się okno Świat, a w nim akcje, które od razu kosztują.
+func test_a_double_click_on_diplomacy_spends_nothing() -> void:
+	var shell := await _shell(Vector2i(1280, 720), "western_christianity")
+	var actions: ProvinceActions = _panel.get_node("%Actions")
+	for id: String in ["anatolia", "persja", "egipt"]:
+		_tab.open_province(id)
+		await _settle()
+		InputGuard.expire(actions)
+		var prestige: int = _tab.state.get_player_religion().prestige
+		var at: Vector2 = actions.get_node("%DiplomacyButton").get_global_rect().get_center()
+		_press(at)
+		InputGuard.hold(shell)
+		_press(at)
+		await _settle()
+		assert_true(shell.get_node("%WorldTab").is_visible_in_tree(), id)
+		assert_eq(_tab.state.get_player_religion().prestige, prestige, id)
+		await InputGuard.wait_out(shell)
+		assert_true(shell.get_node("%WindowCloseButton").has_focus(), "fokus idzie do okna, nie na mapę")
+		shell.set_current_tab(UITabBar.MAP)
+
+func _press(at: Vector2) -> void:
+	for down in [true, false]:
+		var event := InputEventMouseButton.new()
+		event.position = at
+		event.button_index = MOUSE_BUTTON_LEFT
+		event.pressed = down
+		_tab.get_viewport().push_input(event, true)
+
+func test_the_first_tab_key_stays_on_the_bar() -> void:
+	var shell := await _shell(Vector2i(1280, 720))
+	var focused := _tab.get_viewport().gui_get_focus_owner()
+	assert_true(shell.get_node("%TopBar").is_ancestor_of(focused))
+	assert_true(shell.get_node("%TopBar").is_ancestor_of(focused.find_next_valid_focus()))
+
+func test_escape_leaves_the_focus_on_end_turn() -> void:
+	var shell := await _shell(Vector2i(1280, 720))
+	shell.set_current_tab("world")
+	var button: Button = shell.get_node("%Header").get_node("%EndTurnButton")
+	button.grab_focus()
+	await _escape()
+	assert_false(shell.get_node("%GameWindow").visible)
+	assert_true(button.has_focus())
+
+func test_a_selected_town_stays_clear_of_the_alerts() -> void:
+	var shell := await _shell(Vector2i(1280, 720), "islam")
+	var state: Node = _tab.state
+	var player: Religion = state.get_player_religion()
+	player.factions[0].tension = 90.0
+	player.factions[0].display_name = "Plemienna Starszyzna z bardzo długą nazwą"
+	state.province_graph.get_province("mezopotamia").pressure["zoroastrianism"] = 90.0
+	state.get_religion("eastern_christianity").prestige = 100000
+	state.victory_progress["eastern_christianity"] = {"prestige_hegemony_turns": 2}
+	shell.refresh()
+	await _settle()
+	var alerts: AlertBar = shell.get_node("%AlertBar")
+	for id: String in _map.province_ids():
+		_tab.close_panel()	# bez panelu ostrzeżenia mają inny układ
+		await _settle()
+		_map.show_whole_map()
+		_tab.open_province(id)
+		await _settle()
+		var town := Rect2(MapView.TOWN_HIT.position + _town(id), MapView.TOWN_HIT.size)
+		assert_false(town.intersects(alerts.get_global_rect()), id)
+		_tab.close_panel()
+		assert_lte(_map.to_view(Vector2.ZERO).y, shell.get_node("%TopBar").size.y + 0.5, "%s: pusty pas nad mapą" % id)
+		_tab.open_province(id)
+		await _settle()
+	assert_gt(alerts.size.y, 60.0, "ostrzeżenia zajmują kilka wierszy, inaczej test sprawdza mało")
+
+func test_a_double_click_on_threatened_provinces_shows_the_first() -> void:
+	var shell := await _shell(Vector2i(1280, 720), "islam")
+	for id: String in ["lewant", "persja"]:
+		var province: Province = _tab.state.province_graph.get_province(id)
+		province.owner = "islam"
+		province.pressure["zoroastrianism"] = 90.0
+	shell.refresh()
+	await _settle()
+	var alerts: AlertBar = shell.get_node("%AlertBar")
+	watch_signals(alerts)
+	var at: Vector2 = alerts.get_node("%ThreatAlert").get_global_rect().get_center()
+	_press(at)
+	InputGuard.hold(shell)
+	_press(at)
+	assert_signal_emit_count(alerts, "province_requested", 1)
+	await InputGuard.wait_out(shell)
+	assert_true(alerts.get_node("%ThreatAlert").has_focus(), "następny Enter pokazuje kolejną")
+
+func test_the_shortcuts_in_faith_guard_the_click_and_move_the_focus() -> void:
+	var shell := await _shell(Vector2i(1280, 720))
+	for row: Array in [["world", "%WindowCloseButton"], ["map", "%TabBar/%FaithButton"]]:
+		shell.set_current_tab("faith")
+		shell.get_node("%FaithTab").emit_signal("tab_requested", row[0])
+		InputGuard.hold(shell)
+		await InputGuard.wait_out(shell)
+		assert_eq(shell.get_node("%TabBar").current_tab, row[0])
+		assert_true(shell.get_node(row[1]).has_focus(), row[0])
diff --git a/tests/ui/test_province_war_actions.gd b/tests/ui/test_province_war_actions.gd
index 268d861..b3c64de 100644
--- a/tests/ui/test_province_war_actions.gd
+++ b/tests/ui/test_province_war_actions.gd
@@ -151,7 +151,7 @@ func test_opening_the_picker_scrolls_it_into_view() -> void:
 	var shell := await _viewport_shell(_two_casus_belli_state())
 	var actions := await _select(shell, "mezopotamia")
 	await _settle()
-	var scroll: ScrollContainer = shell.get_node("%MapTab").get_node("%DetailPanel").get_node("Scroll")
+	var scroll: ScrollContainer = shell.get_node("%MapTab").get_node("%DetailPanel").get_node("%Scroll")
 	await _press(actions, "WarButton")
 	await _settle()
 	var picker: Control = actions.get_node("%CBPicker")
@@ -502,7 +502,7 @@ func test_preach_warning_fits_the_panel_at_1280x720() -> void:
 	var info: Label = actions.get_node("%PreachInfoLabel")
 	var button: Button = actions.get_node("%PreachButton")
 	assert_string_contains(info.text, ProvinceActions.AGGRESSION_WARNING)
-	var scroll: ScrollContainer = shell.get_node("%MapTab").get_node("%DetailPanel").get_node("Scroll")
+	var scroll: ScrollContainer = shell.get_node("%MapTab").get_node("%DetailPanel").get_node("%Scroll")
 	scroll.ensure_control_visible(button)
 	await _settle()
 	var area := scroll.get_global_rect().grow(1.0)
@@ -516,10 +516,10 @@ func test_double_click_on_preach_does_not_hit_another_button() -> void:
 		var state := _state()
 		state.current_turn = turn
 		_open_mission(state)
-		var shell := await _viewport_shell(state)
+		var shell := await _viewport_shell(state, 560)
 		var actions := await _select(shell, "tracja")
 		await _settle()
-		var scroll: ScrollContainer = shell.get_node("%MapTab").get_node("%DetailPanel").get_node("Scroll")
+		var scroll: ScrollContainer = shell.get_node("%MapTab").get_node("%DetailPanel").get_node("%Scroll")
 		scroll.scroll_vertical = 100000
 		await _settle()
 		assert_gt(scroll.scroll_vertical, 0, "przypadek wymaga przewinięcia")
diff --git a/tests/ui/test_tab_bar.gd b/tests/ui/test_tab_bar.gd
index 34af5a7..4cc6c99 100644
--- a/tests/ui/test_tab_bar.gd
+++ b/tests/ui/test_tab_bar.gd
@@ -24,23 +24,24 @@ func test_default_current_tab_is_map():
 	var tb := await _instance_tab_bar(state)
 	assert_eq(tb.current_tab, "map")
 
-func test_clicking_mapa_changes_current_tab():
+func test_clicking_a_button_opens_its_window_and_clicking_again_closes_it():
 	var state := _make_state()
 	add_child_autofree(state)
 	var tb := await _instance_tab_bar(state)
-	tb.set_current_tab("world")
 	watch_signals(tb)
-	tb.get_node("%MapButton").emit_signal("pressed")
-	assert_eq(tb.current_tab, "map")
-	assert_signal_emitted_with_parameters(tb, "tab_changed", ["map"])
+	for expected: String in ["world", UITabBar.MAP]:
+		tb.get_node("%WorldButton").emit_signal("pressed")
+		assert_eq(tb.current_tab, expected)
+		assert_signal_emitted_with_parameters(tb, "tab_changed", [expected])
+		assert_eq(tb.get_node("%WorldButton").button_pressed, expected == "world")
 
-func test_active_tab_has_full_modulate():
+func test_active_tab_is_pressed():
 	var state := _make_state()
 	add_child_autofree(state)
 	var tb := await _instance_tab_bar(state)
 	tb.set_current_tab("world")
-	assert_almost_eq(tb.get_node("%WorldButton").modulate.r, 1.0, 0.01)
-	assert_lt(tb.get_node("%MapButton").modulate.r, 1.0)
+	assert_true(tb.get_node("%WorldButton").button_pressed)
+	assert_false(tb.get_node("%FaithButton").button_pressed)
 
 func test_swiat_alert_dot_when_coalition_against_player():
 	var state := _make_state()
@@ -76,7 +77,6 @@ func test_no_alert_dots_when_calm_state():
 	var tb := await _instance_tab_bar(state)
 	assert_false(tb.get_node("%WorldDot").visible)
 	assert_false(tb.get_node("%FactionsDot").visible)
-	assert_false(tb.get_node("%MapDot").visible)
 	assert_false(tb.get_node("%FaithDot").visible)
 
 func test_frakcje_alert_dot_for_non_dominant_faction():
@@ -106,23 +106,6 @@ func test_faith_tab_counts_waiting_ideas():
 	assert_eq(button.text, UITabBar.LABELS["faith"])
 	assert_false(tb.get_node("%FaithDot").visible)
 
-func test_map_tab_counts_threatened_provinces():
-	var state := _make_state()
-	add_child_autofree(state)
-	var tb := await _instance_tab_bar(state)
-	var button: Button = tb.get_node("%MapButton")
-	var width := button.get_combined_minimum_size().x
-	assert_eq(button.text, UITabBar.LABELS["map"])
-	state.province_graph.get_province("mezopotamia").pressure["zoroastrianism"] = 60.0
-	tb.refresh()
-	assert_eq(button.text, UITabBar.LABELS["map"] + " (1)")
-	assert_eq(button.get_combined_minimum_size().x, width, "licznik nie poszerza przycisku")
-	assert_true(tb.get_node("%MapDot").visible)
-	state.get_player_religion().defeated_at_turn = 1
-	tb.refresh()
-	assert_eq(button.text, UITabBar.LABELS["map"])
-	assert_false(tb.get_node("%MapDot").visible)
-
 func test_faith_tab_is_quiet_for_a_defeated_player():
 	var state := _make_state()
 	add_child_autofree(state)
@@ -131,3 +114,15 @@ func test_faith_tab_is_quiet_for_a_defeated_player():
 	var tb := await _instance_tab_bar(state)
 	assert_eq(tb.get_node("%FaithButton").text, UITabBar.LABELS["faith"])
 	assert_false(tb.get_node("%FaithDot").visible)
+
+func test_a_dot_sits_on_its_button_and_moves_nothing():
+	var state := _make_state()
+	add_child_autofree(state)
+	var tb := await _instance_tab_bar(state)
+	var button: Button = tb.get_node("%FactionsButton")
+	var place := button.get_global_rect()
+	var dot: Control = tb.get_node("%FactionsDot")
+	dot.visible = true
+	await get_tree().process_frame
+	assert_eq(button.get_global_rect(), place)
+	assert_true(place.encloses(dot.get_global_rect()))
diff --git a/tests/ui/test_war_decision_dialog.gd b/tests/ui/test_war_decision_dialog.gd
index e4519ca..9959328 100644
--- a/tests/ui/test_war_decision_dialog.gd
+++ b/tests/ui/test_war_decision_dialog.gd
@@ -282,12 +282,15 @@ func test_double_click_does_not_hit_the_map_underneath() -> void:
 	_defeat(state)
 	var shell := await _viewport_shell(state)
 	var map_view: MapView = shell.get_node("%MapTab").get_node("%MapView")
+	var alerts := shell.get_node("%AlertBar").get_children().map(func(c: Control) -> Rect2: return c.get_global_rect() if c.visible else Rect2())
 	var position := Vector2.INF
 	for option: Button in shell._war_dialog.get_node("%OptionsBox").get_children():
 		for province: Province in state.province_graph.all_provinces():
 			var area: Button = map_view.get_node_for_id(province.id).get_node("%ClickArea")
 			var overlap := option.get_global_rect().intersection(area.get_global_rect())
-			if position == Vector2.INF and overlap.has_area():
+			if position == Vector2.INF and overlap.has_area() and not alerts.any(
+					func(rect: Rect2) -> bool: return rect.intersects(overlap)) \
+					and map_view.province_at(overlap.get_center() - map_view.global_position) != "":
 				position = overlap.get_center()
 	assert_ne(position, Vector2.INF, "test ma sens tylko, gdy pod opcją leży prowincja")
 	watch_signals(map_view)
````

- [ ] **Step 2: Uruchom zmienione testy i zobacz, że padają.** `test_alert_bar.gd` się nie parsuje, bo nie ma `AlertBar`, a testy powłoki padają.

- [ ] **Step 3: Kod.** Nałóż blok, potem uruchom `godot --headless --path . --import`:

````diff
diff --git a/scenes/ui/AlertBar.tscn b/scenes/ui/AlertBar.tscn
new file mode 100644
index 0000000..62c3b90
--- /dev/null
+++ b/scenes/ui/AlertBar.tscn
@@ -0,0 +1,41 @@
+[gd_scene load_steps=2 format=3]
+
+[ext_resource type="Script" path="res://scripts/ui/AlertBar.gd" id="1"]
+
+[node name="AlertBar" type="HFlowContainer"]
+script = ExtResource("1")
+mouse_filter = 2
+theme_override_constants/h_separation = 8
+theme_override_constants/v_separation = 6
+
+[node name="FactionAlert" type="Button" parent="."]
+unique_name_in_owner = true
+visible = false
+theme_type_variation = &"AlertButton"
+clip_text = true
+text_overrun_behavior = 3
+alignment = 0
+
+[node name="ThreatAlert" type="Button" parent="."]
+unique_name_in_owner = true
+visible = false
+theme_type_variation = &"AlertButton"
+clip_text = true
+text_overrun_behavior = 3
+alignment = 0
+
+[node name="RivalVictory" type="Button" parent="."]
+unique_name_in_owner = true
+visible = false
+theme_type_variation = &"AlertButton"
+clip_text = true
+text_overrun_behavior = 3
+alignment = 0
+
+[node name="OwnVictory" type="Label" parent="."]
+unique_name_in_owner = true
+visible = false
+theme_type_variation = &"AlertLabel"
+clip_text = true
+text_overrun_behavior = 3
+mouse_filter = 1
diff --git a/scenes/ui/Header.tscn b/scenes/ui/Header.tscn
index dc39852..d5b11a3 100644
--- a/scenes/ui/Header.tscn
+++ b/scenes/ui/Header.tscn
@@ -6,69 +6,37 @@
 script = ExtResource("1")
 custom_minimum_size = Vector2(0, 32)
 
-[node name="Info" type="VBoxContainer" parent="."]
+[node name="Stats" type="HBoxContainer" parent="."]
 size_flags_horizontal = 3
 
-[node name="Stats" type="HBoxContainer" parent="Info"]
-
-[node name="IconLabel" type="Label" parent="Info/Stats"]
+[node name="IconLabel" type="Label" parent="Stats"]
 unique_name_in_owner = true
 text = "?"
 
-[node name="NameLabel" type="Label" parent="Info/Stats"]
+[node name="NameLabel" type="Label" parent="Stats"]
 unique_name_in_owner = true
 text = "Religia"
-
-[node name="TurnLabel" type="Label" parent="Info/Stats"]
-unique_name_in_owner = true
-text = "Tura ?"
-
-[node name="PrestigeLabel" type="Label" parent="Info/Stats"]
-unique_name_in_owner = true
-text = "⚑ ?"
-
-[node name="WarsLabel" type="Label" parent="Info/Stats"]
-unique_name_in_owner = true
-text = "⚔ ?"
-
-[node name="Alerts" type="HBoxContainer" parent="Info"]
-
-[node name="FactionAlertLabel" type="Label" parent="Info/Alerts"]
-unique_name_in_owner = true
-visible = false
-text = "⚠ Frakcja"
-theme_type_variation = &"Warning"
-; Wypełnia wolne miejsce i się przycina, żeby nie wypychać przycisku poza okno.
-size_flags_horizontal = 3
+theme_type_variation = &"Heading"
+theme_override_font_sizes/font_size = 18
 clip_text = true
 text_overrun_behavior = 3
 mouse_filter = 1
 
-; Obok ostrzeżenia frakcji, w tym samym wierszu; te same ustawienia przycinania.
-[node name="RivalVictoryLabel" type="Label" parent="Info/Alerts"]
+[node name="TurnLabel" type="Label" parent="Stats"]
 unique_name_in_owner = true
-visible = false
-text = "👑 Rywal"
-theme_type_variation = &"Warning"
-size_flags_horizontal = 3
-clip_text = true
-text_overrun_behavior = 3
-mouse_filter = 1
+text = "Tura ?"
 
-; Krótki napis o ograniczonej długości, więc bez przycinania.
-[node name="OwnVictoryLabel" type="Label" parent="Info/Alerts"]
+[node name="PrestigeLabel" type="Label" parent="Stats"]
 unique_name_in_owner = true
-visible = false
-text = "👑 Ty"
-mouse_filter = 1
+text = "⚑ ?"
 
-[node name="Spacer" type="Control" parent="Info/Alerts"]
+[node name="WarsLabel" type="Label" parent="Stats"]
 unique_name_in_owner = true
-size_flags_horizontal = 3
+text = "⚔ ?"
 
 [node name="EndTurnButton" type="Button" parent="."]
 unique_name_in_owner = true
 text = "Zakończ turę →"
 theme_type_variation = &"PrimaryButton"
 size_flags_vertical = 4
-custom_minimum_size = Vector2(170, 44)
+custom_minimum_size = Vector2(160, 38)
diff --git a/scenes/ui/MainShell.tscn b/scenes/ui/MainShell.tscn
index f0aeb28..a88c657 100644
--- a/scenes/ui/MainShell.tscn
+++ b/scenes/ui/MainShell.tscn
@@ -1,56 +1,85 @@
-[gd_scene load_steps=9 format=3]
+[gd_scene load_steps=11 format=3]
 
 [ext_resource type="Script" path="res://scripts/ui/MainShell.gd" id="1"]
 [ext_resource type="PackedScene" path="res://scenes/ui/Header.tscn" id="2"]
 [ext_resource type="PackedScene" path="res://scenes/ui/TabBar.tscn" id="3"]
+[ext_resource type="PackedScene" path="res://scenes/ui/AlertBar.tscn" id="4"]
 [ext_resource type="PackedScene" path="res://scenes/ui/world/WorldTab.tscn" id="5"]
 [ext_resource type="PackedScene" path="res://scenes/ui/map/MapTab.tscn" id="6"]
 [ext_resource type="PackedScene" path="res://scenes/ui/faith/FaithTab.tscn" id="7"]
 [ext_resource type="PackedScene" path="res://scenes/ui/factions/FactionsTab.tscn" id="8"]
-
-[ext_resource type="Script" path="res://scripts/ui/ManuscriptBackdrop.gd" id="backdrop"]
+[ext_resource type="Theme" path="res://assets/ui/leather_theme.tres" id="10"]
 
 [node name="MainShell" type="Control"]
 script = ExtResource("1")
 anchor_right = 1.0
 anchor_bottom = 1.0
 
-[node name="Backdrop" type="Control" parent="."]
+[node name="MapTab" parent="." instance=ExtResource("6")]
+unique_name_in_owner = true
+layout_mode = 1
+
+[node name="AlertBar" parent="." instance=ExtResource("4")]
+unique_name_in_owner = true
+layout_mode = 1
 anchor_right = 1.0
-anchor_bottom = 1.0
-mouse_filter = 2
-script = ExtResource("backdrop")
+offset_left = 12.0
+offset_right = -12.0
 
-[node name="VBox" type="VBoxContainer" parent="."]
+[node name="GameWindow" type="PanelContainer" parent="."]
+unique_name_in_owner = true
+visible = false
+layout_mode = 1
+anchor_left = 1.0
 anchor_right = 1.0
 anchor_bottom = 1.0
-offset_left = 24.0
-offset_right = -24.0
-offset_top = 16.0
-offset_bottom = -20.0
+theme_type_variation = &"MapPanel"
 
-[node name="Header" parent="VBox" instance=ExtResource("2")]
-unique_name_in_owner = true
+[node name="Frame" type="VBoxContainer" parent="GameWindow"]
 
-[node name="TabBar" parent="VBox" instance=ExtResource("3")]
-unique_name_in_owner = true
+[node name="TitleRow" type="HBoxContainer" parent="GameWindow/Frame"]
 
-[node name="ContentArea" type="Control" parent="VBox"]
+[node name="WindowTitle" type="Label" parent="GameWindow/Frame/TitleRow"]
 unique_name_in_owner = true
 size_flags_horizontal = 3
-size_flags_vertical = 3
+theme_type_variation = &"Heading"
+theme_override_font_sizes/font_size = 26
 
-[node name="MapTab" parent="VBox/ContentArea" instance=ExtResource("6")]
+[node name="WindowCloseButton" type="Button" parent="GameWindow/Frame/TitleRow"]
 unique_name_in_owner = true
+custom_minimum_size = Vector2(36, 32)
+tooltip_text = "Zamknij okno (Esc)"
+text = "×"
+theme_override_font_sizes/font_size = 22
 
-[node name="FaithTab" parent="VBox/ContentArea" instance=ExtResource("7")]
+[node name="ContentArea" type="Control" parent="GameWindow/Frame"]
+size_flags_vertical = 3
+clip_contents = true
+
+[node name="FaithTab" parent="GameWindow/Frame/ContentArea" instance=ExtResource("7")]
 unique_name_in_owner = true
 visible = false
+layout_mode = 1
 
-[node name="WorldTab" parent="VBox/ContentArea" instance=ExtResource("5")]
+[node name="WorldTab" parent="GameWindow/Frame/ContentArea" instance=ExtResource("5")]
 unique_name_in_owner = true
 visible = false
+layout_mode = 1
 
-[node name="FactionsTab" parent="VBox/ContentArea" instance=ExtResource("8")]
+[node name="FactionsTab" parent="GameWindow/Frame/ContentArea" instance=ExtResource("8")]
 unique_name_in_owner = true
 visible = false
+layout_mode = 1
+
+[node name="TopBar" type="PanelContainer" parent="."]
+unique_name_in_owner = true
+layout_mode = 1
+anchor_right = 1.0
+theme = ExtResource("10")
+theme_type_variation = &"TopBar"
+
+[node name="Header" parent="TopBar" instance=ExtResource("2")]
+unique_name_in_owner = true
+
+[node name="TabBar" parent="TopBar/Header" index="1" instance=ExtResource("3")]
+unique_name_in_owner = true
diff --git a/scenes/ui/TabBar.tscn b/scenes/ui/TabBar.tscn
index 3c9da8d..d8c71c3 100644
--- a/scenes/ui/TabBar.tscn
+++ b/scenes/ui/TabBar.tscn
@@ -6,46 +6,50 @@
 script = ExtResource("1")
 custom_minimum_size = Vector2(0, 36)
 
-[node name="MapaContainer" type="HBoxContainer" parent="."]
-
-[node name="MapButton" type="Button" parent="MapaContainer"]
-unique_name_in_owner = true
-text = "🗺 Mapa"
-
-[node name="MapDot" type="ColorRect" parent="MapaContainer"]
-unique_name_in_owner = true
-visible = false
-custom_minimum_size = Vector2(6, 6)
-
-[node name="WiaraContainer" type="HBoxContainer" parent="."]
-
-[node name="FaithButton" type="Button" parent="WiaraContainer"]
+[node name="FaithButton" type="Button" parent="."]
 unique_name_in_owner = true
 text = "🕌 Wiara"
 
-[node name="FaithDot" type="ColorRect" parent="WiaraContainer"]
+[node name="FaithDot" type="ColorRect" parent="FaithButton"]
 unique_name_in_owner = true
 visible = false
-custom_minimum_size = Vector2(6, 6)
+mouse_filter = 2
+layout_mode = 1
+anchor_left = 1.0
+anchor_right = 1.0
+offset_left = -14.0
+offset_top = 6.0
+offset_right = -6.0
+offset_bottom = 14.0
 
-[node name="SwiatContainer" type="HBoxContainer" parent="."]
-
-[node name="WorldButton" type="Button" parent="SwiatContainer"]
+[node name="WorldButton" type="Button" parent="."]
 unique_name_in_owner = true
 text = "🌍 Świat"
 
-[node name="WorldDot" type="ColorRect" parent="SwiatContainer"]
+[node name="WorldDot" type="ColorRect" parent="WorldButton"]
 unique_name_in_owner = true
 visible = false
-custom_minimum_size = Vector2(6, 6)
-
-[node name="FrakcjeContainer" type="HBoxContainer" parent="."]
+mouse_filter = 2
+layout_mode = 1
+anchor_left = 1.0
+anchor_right = 1.0
+offset_left = -14.0
+offset_top = 6.0
+offset_right = -6.0
+offset_bottom = 14.0
 
-[node name="FactionsButton" type="Button" parent="FrakcjeContainer"]
+[node name="FactionsButton" type="Button" parent="."]
 unique_name_in_owner = true
 text = "👥 Frakcje"
 
-[node name="FactionsDot" type="ColorRect" parent="FrakcjeContainer"]
+[node name="FactionsDot" type="ColorRect" parent="FactionsButton"]
 unique_name_in_owner = true
 visible = false
-custom_minimum_size = Vector2(6, 6)
+mouse_filter = 2
+layout_mode = 1
+anchor_left = 1.0
+anchor_right = 1.0
+offset_left = -14.0
+offset_top = 6.0
+offset_right = -6.0
+offset_bottom = 14.0
diff --git a/scenes/ui/map/MapTab.tscn b/scenes/ui/map/MapTab.tscn
index 53e06df..e20ca38 100644
--- a/scenes/ui/map/MapTab.tscn
+++ b/scenes/ui/map/MapTab.tscn
@@ -19,18 +19,12 @@ layout_mode = 1
 anchor_left = 1.0
 anchor_right = 1.0
 anchor_bottom = 1.0
-offset_left = -330.0
+offset_left = -356.0
 theme_type_variation = &"MapPanel"
 
-[node name="CloseButton" type="Button" parent="."]
+[node name="CloseButton" type="Button" parent="DetailPanel/Frame/TitleRow"]
 unique_name_in_owner = true
-visible = false
-layout_mode = 1
-anchor_left = 1.0
-anchor_right = 1.0
-offset_left = -376.0
-offset_top = 8.0
-offset_right = -336.0
-offset_bottom = 48.0
-tooltip_text = "Zamknij panel (Esc)"
+custom_minimum_size = Vector2(36, 32)
+tooltip_text = "Zamknij okno (Esc)"
 text = "×"
+theme_override_font_sizes/font_size = 22
diff --git a/scenes/ui/map/ProvinceDetailPanel.tscn b/scenes/ui/map/ProvinceDetailPanel.tscn
index f3ffbf8..ce04431 100644
--- a/scenes/ui/map/ProvinceDetailPanel.tscn
+++ b/scenes/ui/map/ProvinceDetailPanel.tscn
@@ -11,41 +11,57 @@ custom_minimum_size = Vector2(330, 0)
 visible = false
 script = ExtResource("1")
 
-[node name="Scroll" type="ScrollContainer" parent="."]
+[node name="Frame" type="VBoxContainer" parent="."]
+
+[node name="TitleRow" type="HBoxContainer" parent="Frame"]
+
+[node name="TitleLabel" type="Label" parent="Frame/TitleRow"]
+size_flags_horizontal = 3
+theme_type_variation = &"Caption"
+text = "Prowincja"
+
+[node name="Scroll" type="ScrollContainer" parent="Frame"]
 unique_name_in_owner = true
 horizontal_scroll_mode = 0
 vertical_scroll_mode = 4
 size_flags_horizontal = 3
 size_flags_vertical = 3
 
-[node name="VBox" type="VBoxContainer" parent="Scroll"]
+[node name="Gutter" type="MarginContainer" parent="Frame/Scroll"]
+size_flags_horizontal = 3
+theme_override_constants/margin_left = 0
+theme_override_constants/margin_top = 0
+theme_override_constants/margin_right = 12
+theme_override_constants/margin_bottom = 0
+
+[node name="VBox" type="VBoxContainer" parent="Frame/Scroll/Gutter"]
 size_flags_horizontal = 3
 
-[node name="Header" parent="Scroll/VBox" instance=ExtResource("2")]
+[node name="Header" parent="Frame/Scroll/Gutter/VBox" instance=ExtResource("2")]
 unique_name_in_owner = true
 
-[node name="Defense" parent="Scroll/VBox" instance=ExtResource("5")]
+[node name="Defense" parent="Frame/Scroll/Gutter/VBox" instance=ExtResource("5")]
 unique_name_in_owner = true
 
-[node name="Separator1" type="HSeparator" parent="Scroll/VBox"]
+[node name="Separator1" type="HSeparator" parent="Frame/Scroll/Gutter/VBox"]
 
-[node name="PressureTitle" type="Label" parent="Scroll/VBox"]
+[node name="PressureTitle" type="Label" parent="Frame/Scroll/Gutter/VBox"]
 text = "Presja religijna:"
 
-[node name="ProtectionLabel" type="Label" parent="Scroll/VBox"]
+[node name="ProtectionLabel" type="Label" parent="Frame/Scroll/Gutter/VBox"]
 unique_name_in_owner = true
 visible = false
 autowrap_mode = 3
 
-[node name="Pressure" parent="Scroll/VBox" instance=ExtResource("3")]
+[node name="Pressure" parent="Frame/Scroll/Gutter/VBox" instance=ExtResource("3")]
 unique_name_in_owner = true
 
-[node name="ActionsSeparator" type="HSeparator" parent="Scroll/VBox"]
+[node name="ActionsSeparator" type="HSeparator" parent="Frame/Scroll/Gutter/VBox"]
 unique_name_in_owner = true
 
-[node name="ActionsTitle" type="Label" parent="Scroll/VBox"]
+[node name="ActionsTitle" type="Label" parent="Frame/Scroll/Gutter/VBox"]
 unique_name_in_owner = true
 text = "Dostępne akcje:"
 
-[node name="Actions" parent="Scroll/VBox" instance=ExtResource("4")]
+[node name="Actions" parent="Frame/Scroll/Gutter/VBox" instance=ExtResource("4")]
 unique_name_in_owner = true
diff --git a/scripts/ui/AlertBar.gd b/scripts/ui/AlertBar.gd
new file mode 100644
index 0000000..8c12faa
--- /dev/null
+++ b/scripts/ui/AlertBar.gd
@@ -0,0 +1,154 @@
+class_name AlertBar
+extends HFlowContainer
+
+# Ostrzeżenia pod górnym paskiem (spec 25): widać tylko te, o których jest co powiedzieć.
+# Kliknięcie prowadzi tam, gdzie można coś z tym zrobić.
+
+signal tab_requested(tab_id: String)
+signal religion_requested(religion_id: String)
+signal province_requested(province_id: String)
+
+var state: Node = null
+var _rival_id: String = ""
+var _threatened: Array[Province] = []
+var _room: float = INF	# ile miejsca zostawia otwarte okno
+var _shown_province: String = ""	# następne kliknięcie pokazuje kolejną zagrożoną prowincję
+
+@onready var _faction_alert: Button = %FactionAlert
+@onready var _threat_alert: Button = %ThreatAlert
+@onready var _rival_victory: Button = %RivalVictory
+@onready var _own_victory: Label = %OwnVictory
+
+func _ready() -> void:
+	_faction_alert.pressed.connect(func() -> void: emit_signal("tab_requested", "factions"))
+	_rival_victory.pressed.connect(func() -> void: emit_signal("religion_requested", _rival_id))
+	_threat_alert.pressed.connect(_on_threat_pressed)
+
+func bind_state(s: Node) -> void:
+	state = s
+	refresh()
+
+func refresh() -> void:
+	if state == null:
+		return
+	var player: Religion = state.get_player_religion()
+	if player == null:
+		return
+	_refresh_faction(player)
+	_refresh_threats(player)
+	_refresh_victory_progress(player)
+	_fit()
+
+func _refresh_faction(player: Religion) -> void:
+	var splitting := SchismManager.new().faction_about_to_split(state, player)
+	var worst := player.most_tense_faction()
+	_faction_alert.visible = true
+	if splitting != null:
+		_faction_alert.text = "⚠ %s: schizma w następnej turze!" % splitting.display_name
+	elif worst != null and worst.tension > UIConstants.TENSION_ALERT_THRESHOLD:
+		_faction_alert.text = "⚠ Frakcja %s: napięcie %d" % [worst.display_name, int(worst.tension)]
+	else:
+		_faction_alert.visible = false
+	_faction_alert.tooltip_text = _faction_alert.text
+
+func _refresh_threats(player: Religion) -> void:
+	_threatened = PreacherManager.new().warnings(state, player)
+	_threat_alert.visible = not _threatened.is_empty()
+	_threat_alert.text = "⚠ Zagrożone prowincje: %d" % _threatened.size()
+	_threat_alert.tooltip_text = "Obca religia może nawrócić: %s." % ", ".join(
+		_threatened.map(func(province: Province) -> String: return province.display_name))
+
+func _on_threat_pressed() -> void:
+	var ids := _threatened.map(func(province: Province) -> String: return province.id)
+	_shown_province = ids[(ids.find(_shown_province) + 1) % ids.size()]
+	emit_signal("province_requested", _shown_province)
+
+# Szerokość podaje MainShell: z własnej nie da się jej odczytać, bo za długi napis sam by ją rozepchnął.
+func fit_to(width: float) -> void:
+	_room = width
+	_fit()
+
+# Napis zajmuje tyle, ile potrzebuje, ale nigdy więcej niż cały wiersz; wtedy jest przycinany.
+func _fit() -> void:
+	for control: Control in [_faction_alert, _threat_alert, _rival_victory, _own_victory]:
+		var margins := control.get_theme_stylebox("normal").get_minimum_size().x
+		control.custom_minimum_size.x = minf(UIConstants.text_width(control) + margins, _room)
+
+# Wysokość wierszy w obecnym miejscu; 0 = brak ostrzeżeń. Liczona od razu, bo kontener układa się dopiero po klatce.
+func needed_height() -> float:
+	var gap := get_theme_constant("h_separation")
+	var row_gap := get_theme_constant("v_separation")
+	var total := 0.0
+	var row := 0.0
+	var x := 0.0
+	for control: Control in [_faction_alert, _threat_alert, _rival_victory, _own_victory]:
+		if not control.visible:
+			continue
+		var needed := control.get_combined_minimum_size()
+		if x > 0.0 and x + gap + needed.x > _room:
+			total += row + row_gap
+			row = 0.0
+			x = 0.0
+		x += needed.x + (gap if x > 0.0 else 0)
+		row = maxf(row, needed.y)
+	return total + row
+
+# Spec 23 etap 3c: najbliższe zwycięstwo rywala i gracza, spełnione przed niespełnionymi;
+# reszta w podpowiedzi.
+# Warunki i liczby pochodzą z VictoryManager.
+func _refresh_victory_progress(player: Religion) -> void:
+	var entries := VictoryManager.new().victory_progress_list(state)
+	var rival: Dictionary = {}
+	var own: Dictionary = {}
+	for entry: Dictionary in entries:	# pierwszy wpis każdej strony ma pierwszeństwo
+		if entry["religion_id"] == player.id:
+			if own.is_empty():
+				own = entry
+		elif rival.is_empty():
+			rival = entry
+	# W tej samej turze wygra tylko pierwszy z listy; nie zapowiadaj wygranej obu. Dotyczy to tylko
+	# dwóch spełnionych: inaczej nie wiadomo, kto odzyska warunek, więc zostają oba.
+	if not own.is_empty() and not rival.is_empty() and own["turns_left"] == rival["turns_left"] \
+			and own["condition_met"] and rival["condition_met"]:
+		if entries.find(own) < entries.find(rival):
+			rival = {}
+		else:
+			own = {}
+	_rival_victory.visible = not rival.is_empty()
+	if not rival.is_empty():
+		# Liczba na początku, bo długa nazwa jest przycinana od końca.
+		_rival_victory.text = "👑 %s %s wygra: %s" % [_countdown_prefix(rival),
+			UIConstants.turns_text(rival["turns_left"]), state.get_religion(rival["religion_id"]).display_name]
+	_own_victory.visible = not own.is_empty()
+	if not own.is_empty():
+		_own_victory.text = "👑 %s %s wygrasz" % [_countdown_prefix(own), UIConstants.turns_text(own["turns_left"])]
+	var tooltip := _victory_tooltip(entries, player)
+	_rival_victory.tooltip_text = tooltip
+	_own_victory.tooltip_text = tooltip
+	_rival_id = rival.get("religion_id", "")
+
+# „Może” oznacza warunek teraz niespełniony; krótko, bo dłuższy napis przycina nazwę rywala.
+func _countdown_prefix(entry: Dictionary) -> String:
+	return "Za" if entry["condition_met"] else "Może za"
+
+func _victory_tooltip(entries: Array[Dictionary], player: Religion) -> String:
+	var lines: Array[String] = ["Kto wygra, jeśli utrzyma warunek:"]
+	for entry: Dictionary in entries:
+		var who: String = "Ty" if entry["religion_id"] == player.id \
+				else state.get_religion(entry["religion_id"]).display_name
+		var grace: String = " (do tego czasu nie może wygrać: okres ochronny po schizmie)" if entry["in_grace"] else ""
+		lines.append("• %s: %s %d/%d, za %s%s" % [who, GameOverDialog.reason_name(entry["reason"]),
+			entry["turns"], entry["required"], UIConstants.turns_text(entry["turns_left"]), grace])
+		lines.append("   Warunek: %s." % entry["rule"])
+		if not entry["condition_met"]:
+			lines.append("   Uwaga: warunek teraz niespełniony; licznik wyzeruje się na koniec tury, jeśli go nie %s."
+					% ("odzyskasz" if entry["religion_id"] == player.id else "odzyska"))
+	for entry: Dictionary in entries:
+		# Kolejność listy rozstrzyga remis tylko między spełnionymi.
+		if entry["turns_left"] == entries[0]["turns_left"] and entry["religion_id"] != entries[0]["religion_id"] \
+				and entry["condition_met"] and entries[0]["condition_met"]:
+			lines.append("Przy tej samej liczbie tur wygra pierwszy z listy.")
+			break
+	lines.append("Gra kończy się przy pierwszej wygranej.")
+	lines.append("Utrata warunku zeruje licznik.")
+	return "\n".join(lines)
diff --git a/scripts/ui/AlertBar.gd.uid b/scripts/ui/AlertBar.gd.uid
new file mode 100644
index 0000000..4f7974a
--- /dev/null
+++ b/scripts/ui/AlertBar.gd.uid
@@ -0,0 +1 @@
+uid://cvgn0s5m6e2cc
diff --git a/scripts/ui/Header.gd b/scripts/ui/Header.gd
index e818118..3ec6a63 100644
--- a/scripts/ui/Header.gd
+++ b/scripts/ui/Header.gd
@@ -3,16 +3,14 @@ extends HBoxContainer
 
 signal turn_ended
 
+const NAME_MAX_WIDTH := 300.0	# dłuższa nazwa jest przycinana, żeby zmieściły się przyciski okien
+
 @onready var _icon: Label = %IconLabel
 @onready var _name: Label = %NameLabel
 @onready var _turn: Label = %TurnLabel
 @onready var _prestige: Label = %PrestigeLabel
 @onready var _wars: Label = %WarsLabel
-@onready var _faction_alert: Label = %FactionAlertLabel
-@onready var _rival_victory: Label = %RivalVictoryLabel
-@onready var _own_victory: Label = %OwnVictoryLabel
 @onready var _end_turn_btn: Button = %EndTurnButton
-@onready var _spacer: Control = %Spacer
 
 var state: Node = null
 
@@ -31,6 +29,8 @@ func refresh() -> void:
 		return
 	_icon.text = player.icon
 	_name.text = player.display_name
+	_name.tooltip_text = player.display_name
+	_name.custom_minimum_size.x = minf(UIConstants.text_width(_name), NAME_MAX_WIDTH)
 	_turn.text = "Tura %d" % state.current_turn
 	_prestige.text = "⚑ %d" % player.prestige
 
@@ -38,80 +38,6 @@ func refresh() -> void:
 	_wars.text = "⚔ " + _wars_label(active_wars)
 	_wars.modulate = UIConstants.COLOR_WARS_ACTIVE if active_wars > 0 else UIConstants.COLOR_WARS_IDLE
 
-	var splitting := SchismManager.new().faction_about_to_split(state, player)
-	var worst := player.most_tense_faction()
-	if splitting != null:
-		_faction_alert.text = "⚠ %s: schizma w następnej turze!" % splitting.display_name
-		_faction_alert.visible = true
-	elif worst != null and worst.tension > UIConstants.TENSION_ALERT_THRESHOLD:
-		_faction_alert.text = "⚠ Frakcja %s: napięcie %d" % [worst.display_name, int(worst.tension)]
-		_faction_alert.visible = true
-	else:
-		_faction_alert.visible = false
-	_faction_alert.tooltip_text = _faction_alert.text
-	_refresh_victory_progress(player)
-	# Ostrzeżenie frakcji i rywal same wypełniają wolne miejsce zamiast odstępu.
-	_spacer.visible = not (_faction_alert.visible or _rival_victory.visible)
-
-# Spec 23 etap 3c: najbliższe zwycięstwo rywala i gracza, spełnione przed niespełnionymi;
-# reszta w podpowiedzi.
-# Warunki i liczby pochodzą z VictoryManager.
-func _refresh_victory_progress(player: Religion) -> void:
-	var entries := VictoryManager.new().victory_progress_list(state)
-	var rival: Dictionary = {}
-	var own: Dictionary = {}
-	for entry: Dictionary in entries:	# pierwszy wpis każdej strony ma pierwszeństwo
-		if entry["religion_id"] == player.id:
-			if own.is_empty():
-				own = entry
-		elif rival.is_empty():
-			rival = entry
-	# W tej samej turze wygra tylko pierwszy z listy; nie zapowiadaj wygranej obu. Dotyczy to tylko
-	# dwóch spełnionych: inaczej nie wiadomo, kto odzyska warunek, więc zostają oba.
-	if not own.is_empty() and not rival.is_empty() and own["turns_left"] == rival["turns_left"] \
-			and own["condition_met"] and rival["condition_met"]:
-		if entries.find(own) < entries.find(rival):
-			rival = {}
-		else:
-			own = {}
-	_rival_victory.visible = not rival.is_empty()
-	if not rival.is_empty():
-		# Liczba na początku, bo długa nazwa jest przycinana od końca.
-		_rival_victory.text = "👑 %s %s wygra: %s" % [_countdown_prefix(rival),
-			UIConstants.turns_text(rival["turns_left"]), state.get_religion(rival["religion_id"]).display_name]
-	_own_victory.visible = not own.is_empty()
-	if not own.is_empty():
-		_own_victory.text = "👑 %s %s wygrasz" % [_countdown_prefix(own), UIConstants.turns_text(own["turns_left"])]
-	var tooltip := _victory_tooltip(entries, player)
-	_rival_victory.tooltip_text = tooltip
-	_own_victory.tooltip_text = tooltip
-
-# „Może” oznacza warunek teraz niespełniony; krótko, bo dłuższy napis przycina nazwę rywala.
-func _countdown_prefix(entry: Dictionary) -> String:
-	return "Za" if entry["condition_met"] else "Może za"
-
-func _victory_tooltip(entries: Array[Dictionary], player: Religion) -> String:
-	var lines: Array[String] = ["Kto wygra, jeśli utrzyma warunek:"]
-	for entry: Dictionary in entries:
-		var who: String = "Ty" if entry["religion_id"] == player.id \
-				else state.get_religion(entry["religion_id"]).display_name
-		var grace: String = " (do tego czasu nie może wygrać: okres ochronny po schizmie)" if entry["in_grace"] else ""
-		lines.append("• %s: %s %d/%d, za %s%s" % [who, GameOverDialog.reason_name(entry["reason"]),
-			entry["turns"], entry["required"], UIConstants.turns_text(entry["turns_left"]), grace])
-		lines.append("   Warunek: %s." % entry["rule"])
-		if not entry["condition_met"]:
-			lines.append("   Uwaga: warunek teraz niespełniony; licznik wyzeruje się na koniec tury, jeśli go nie %s."
-					% ("odzyskasz" if entry["religion_id"] == player.id else "odzyska"))
-	for entry: Dictionary in entries:
-		# Kolejność listy rozstrzyga remis tylko między spełnionymi.
-		if entry["turns_left"] == entries[0]["turns_left"] and entry["religion_id"] != entries[0]["religion_id"] \
-				and entry["condition_met"] and entries[0]["condition_met"]:
-			lines.append("Przy tej samej liczbie tur wygra pierwszy z listy.")
-			break
-	lines.append("Gra kończy się przy pierwszej wygranej.")
-	lines.append("Utrata warunku zeruje licznik.")
-	return "\n".join(lines)
-
 func _count_active_wars(player_id: String) -> int:
 	var n := 0
 	for war: War in state.active_wars:
diff --git a/scripts/ui/MainShell.gd b/scripts/ui/MainShell.gd
index fa283eb..501aa4a 100644
--- a/scripts/ui/MainShell.gd
+++ b/scripts/ui/MainShell.gd
@@ -7,10 +7,19 @@ const TurnSummaryDialogScene := preload("res://scenes/ui/dialogs/TurnSummaryDial
 # Po decyzji pod kursorem ląduje następne okienko albo przycisk zakładki, a po turze
 # okienko dostaje fokus, więc drugie kliknięcie ani drugi Enter nie mogą w nie trafić.
 const DECISION_CLOSE_GUARD_SEC: float = 0.4
+# Okno zajmuje około połowy ekranu; na szerokim nie rośnie bez końca, żeby wiersze dało się czytać.
+const WINDOW_MIN_WIDTH: float = 620.0
+const WINDOW_MAX_WIDTH: float = 720.0
+const WINDOW_TITLES: Dictionary = {"faith": "Wiara", "world": "Świat", "factions": "Frakcje"}
+const ALERT_MARGIN: float = 12.0
 
 @onready var _header: Header = %Header
 @onready var _tab_bar: UITabBar = %TabBar
-@onready var _content := %ContentArea
+@onready var _alert_bar: AlertBar = %AlertBar
+@onready var _top_bar: PanelContainer = %TopBar
+@onready var _window: PanelContainer = %GameWindow
+@onready var _window_title: Label = %WindowTitle
+@onready var _window_close: Button = %WindowCloseButton
 @onready var _map_tab: MapTab = %MapTab
 @onready var _faith_tab: FaithTab = %FaithTab
 @onready var _world_tab: Control = %WorldTab
@@ -28,9 +37,21 @@ var _pending_summary: Dictionary = {}	# czeka, aż gracz rozstrzygnie decyzje wo
 var _click_blocker: Control = null
 # „Zakończ turę” miał fokus: oddać go po blokadzie za ostatnim okienkiem tury.
 var _refocus_end_turn: bool = false
+var _focus_after_guard: Control = null	# dokąd wraca fokus po przejściu do okna albo prowincji
+var _focus_ring: bool = false	# przed przejściem ramka fokusu była widoczna, czyli gracz używa klawiatury
 
 func _ready() -> void:
 	_tab_bar.tab_changed.connect(_on_tab_changed)
+	_window_close.pressed.connect(_close_window)
+	_alert_bar.tab_requested.connect(func(id: String) -> void: _go_to(set_current_tab.bind(id), _window_close))
+	_alert_bar.religion_requested.connect(_on_navigate_to_diplomacy)
+	_alert_bar.province_requested.connect(func(id: String) -> void:
+		_go_to(_map_tab.open_province.bind(id), _alert_bar.get_node("%ThreatAlert")))
+	_map_tab.province_opened.connect(func() -> void: set_current_tab(UITabBar.MAP))
+	_map_tab.province_closed.connect(_place_alerts)
+	_top_bar.resized.connect(_place)
+	resized.connect(_place)
+	_place()
 	_map_tab.navigate_to_diplomacy.connect(_on_navigate_to_diplomacy)
 	_map_tab.state_changed.connect(_on_world_state_changed)
 	# Po reakcji przyciski przeskakują, a obok płatnych leży darmowe Ignoruj.
@@ -39,11 +60,13 @@ func _ready() -> void:
 	_faith_tab.state_changed.connect(_on_world_state_changed)
 	# Pod kursorem ląduje następna idea, a decyzji nie da się cofnąć.
 	_faith_tab.idea_decided.connect(_block_input_briefly)
-	_faith_tab.tab_requested.connect(set_current_tab)
+	_faith_tab.tab_requested.connect(func(id: String) -> void:
+		_go_to(set_current_tab.bind(id), _window_close if id != UITabBar.MAP else _tab_bar.get_node("%FaithButton")))
 	_factions_tab.state_changed.connect(_on_world_state_changed)
 	if _world_tab.has_signal("state_changed"):
 		_world_tab.state_changed.connect(_on_world_state_changed)
 	_on_tab_changed(_tab_bar.current_tab)
+	_tab_bar.focus_tab(UITabBar.TABS[0])	# pierwszy Tab ma iść po pasku, a nie przez wszystkie miasta
 	# Live mode: StartMenu inicjalizuje autoload GameState i zmienia scenę.
 	# Sami podpinamy autoload, bo nikt inny nas nie spina. Testy nadpisują własnym state.
 	if state == null and GameState.player_religion_id != "":
@@ -53,6 +76,7 @@ func bind_state(s: Node) -> void:
 	state = s
 	_header.bind_state(s)
 	_tab_bar.bind_state(s)
+	_alert_bar.bind_state(s)
 	_map_tab.bind_state(s)
 	_faith_tab.bind_state(s)
 	_factions_tab.bind_state(s)
@@ -63,6 +87,8 @@ func bind_state(s: Node) -> void:
 func refresh() -> void:
 	_header.refresh()
 	_tab_bar.refresh()
+	_alert_bar.refresh()
+	_place_alerts()
 	if _map_tab.has_method("refresh"):
 		_map_tab.refresh()
 	_faith_tab.refresh()
@@ -217,11 +243,15 @@ func _on_input_guard_timeout() -> void:
 	_restore_focus()
 
 func _restore_focus() -> void:
-	if not _refocus_end_turn or _war_dialog != null or _summary_dialog != null:
+	if _war_dialog != null or _summary_dialog != null:
 		return
-	_refocus_end_turn = false
 	if _active_dialog == null:
-		_header.focus_end_turn()
+		if _refocus_end_turn:
+			_header.focus_end_turn()
+		elif _focus_after_guard != null and _focus_after_guard.is_visible_in_tree():
+			_focus_after_guard.grab_focus(not _focus_ring)
+	_refocus_end_turn = false
+	_focus_after_guard = null
 
 func _show_outcome_dialog(outcome: GameOutcome) -> void:
 	_close_game_over_dialog()
@@ -271,10 +301,54 @@ func is_end_turn_disabled() -> bool:
 	return _header.is_end_turn_disabled()
 
 func _on_tab_changed(tab_id: String) -> void:
-	_map_tab.visible = tab_id == "map"
+	var opened: bool = tab_id != UITabBar.MAP
 	_faith_tab.visible = tab_id == "faith"
 	_world_tab.visible = tab_id == "world"
 	_factions_tab.visible = tab_id == "factions"
+	_window.visible = opened
+	_window_title.text = WINDOW_TITLES.get(tab_id, "")
+	_tab_bar.set_next_focus(_window_close if opened else null)
+	if opened and _map_tab.has_open_province():
+		_map_tab.close_panel()
+	_cover_map()
+
+# ---------- układ: mapa pod spodem, pasek u góry, okno z prawej ----------
+
+func _place() -> void:
+	var top := _top_bar.size.y
+	_map_tab.set_covered_top(top)
+	_alert_bar.offset_top = top + ALERT_MARGIN
+	_window.offset_top = top
+	_window.offset_left = -clampf(size.x * 0.5, WINDOW_MIN_WIDTH, WINDOW_MAX_WIDTH)
+	_cover_map()
+
+func _cover_map() -> void:
+	if not _map_tab.has_open_province():
+		_map_tab.set_covered_right(-_window.offset_left if _window.visible else 0.0)
+	_place_alerts()
+
+# Ostrzeżenia zostają na odsłoniętej części mapy.
+func _place_alerts() -> void:
+	_alert_bar.fit_to(size.x - _map_tab.covered_right() - 2.0 * ALERT_MARGIN)
+	_alert_bar.offset_right = -_map_tab.covered_right() - ALERT_MARGIN
+	var height := _alert_bar.needed_height()
+	_map_tab.set_alerts_height(height + 2.0 * ALERT_MARGIN if height > 0.0 else 0.0)
+
+func _close_window() -> void:
+	var closed: String = _tab_bar.current_tab
+	var focused := get_viewport().gui_get_focus_owner()
+	var ring := focused != null and focused.has_focus(true)
+	var focus_lost := focused != null and _window.is_ancestor_of(focused)	# fokus był na × albo w oknie
+	set_current_tab(UITabBar.MAP)
+	if closed != UITabBar.MAP and focus_lost:
+		_tab_bar.focus_tab(closed, not ring)
+
+# Pod okienkiem i w czasie blokady fokus jest wyłączony; wtedy Esc nie należy do okna.
+func _unhandled_key_input(event: InputEvent) -> void:
+	if event.is_action_pressed("ui_cancel") and _window.visible \
+			and _window_close.get_focus_mode_with_override() != Control.FOCUS_NONE:
+		_close_window()
+		get_viewport().set_input_as_handled()
 
 func _on_turn_ended() -> void:
 	# Przed refresh(): tekst opisuje samą turę, bez tego, co gracz zrobi potem.
@@ -288,9 +362,17 @@ func _on_world_state_changed() -> void:
 	refresh()
 
 func _on_navigate_to_diplomacy(religion_id: String) -> void:
-	_tab_bar.set_current_tab("world")
-	if _world_tab.has_method("preselect_religion"):
-		_world_tab.preselect_religion(religion_id)
+	_go_to(func() -> void:
+		_tab_bar.set_current_tab("world")
+		_world_tab.preselect_religion(religion_id), _window_close)
+
+# Nowa treść ląduje pod kursorem, więc drugi klik dwukliku nie może w nią trafić (akcje kosztują prestiż).
+func _go_to(open: Callable, focus: Control) -> void:
+	var focused := get_viewport().gui_get_focus_owner()
+	_focus_ring = focused != null and focused.has_focus(true)
+	open.call()
+	_focus_after_guard = focus
+	_block_input_briefly()
 
 func set_current_tab(tab_id: String) -> void:
 	_tab_bar.set_current_tab(tab_id)
diff --git a/scripts/ui/TabBar.gd b/scripts/ui/TabBar.gd
index 8a9cf58..e93a5fa 100644
--- a/scripts/ui/TabBar.gd
+++ b/scripts/ui/TabBar.gd
@@ -3,20 +3,20 @@ extends HBoxContainer
 
 signal tab_changed(tab_id: String)
 
-const TABS := ["map", "faith", "world", "factions"]
-const LABELS := {"map": "🗺 Mapa", "faith": "🕌 Wiara", "world": "🌍 Świat", "factions": "👥 Frakcje"}
+# „map” oznacza samą mapę, bez otwartego okna; nie ma własnego przycisku.
+const MAP := "map"
+const TABS := ["faith", "world", "factions"]
+const LABELS := {"faith": "🕌 Wiara", "world": "🌍 Świat", "factions": "👥 Frakcje"}
 
 var current_tab: String = "map"
 var state: Node = null
 
 @onready var _buttons := {
-	"map": %MapButton,
 	"faith": %FaithButton,
 	"world": %WorldButton,
 	"factions": %FactionsButton,
 }
 @onready var _dots := {
-	"map": %MapDot,
 	"faith": %FaithDot,
 	"world": %WorldDot,
 	"factions": %FactionsDot,
@@ -27,10 +27,9 @@ func _ready() -> void:
 		var btn: Button = _buttons[tab_id]
 		btn.text = LABELS[tab_id]
 		btn.toggle_mode = true
-		btn.custom_minimum_size = Vector2(132, 42)
+		btn.custom_minimum_size = Vector2(116, 38)
 		btn.pressed.connect(_on_tab_pressed.bind(tab_id))
 		_dots[tab_id].color = UIConstants.COLOR_DANGER
-		_dots[tab_id].size_flags_vertical = Control.SIZE_SHRINK_CENTER
 	_refresh_active()
 
 func bind_state(s: Node) -> void:
@@ -38,7 +37,7 @@ func bind_state(s: Node) -> void:
 	refresh()
 
 func set_current_tab(tab_id: String) -> void:
-	if not tab_id in TABS:
+	if tab_id != MAP and not tab_id in TABS:
 		return
 	current_tab = tab_id
 	_refresh_active()
@@ -48,16 +47,13 @@ func refresh() -> void:
 	_refresh_active()
 	_refresh_dots()
 	_show_count("faith", _waiting_ideas())
-	_show_count("map", _threatened_provinces())
 
 func _show_count(tab_id: String, count: int) -> void:
 	_buttons[tab_id].text = LABELS[tab_id] + (" (%d)" % count if count > 0 else "")
 
 func _refresh_active() -> void:
 	for tab_id: String in TABS:
-		var btn: Button = _buttons[tab_id]
-		btn.set_pressed_no_signal(tab_id == current_tab)
-		btn.modulate = UIConstants.COLOR_TAB_ACTIVE if tab_id == current_tab else UIConstants.COLOR_TAB_INACTIVE
+		_buttons[tab_id].set_pressed_no_signal(tab_id == current_tab)
 
 func _refresh_dots() -> void:
 	for tab_id: String in TABS:
@@ -71,8 +67,6 @@ func _should_alert(tab_id: String) -> bool:
 		return false
 	if tab_id == "faith":
 		return _waiting_ideas() > 0
-	elif tab_id == "map":
-		return _threatened_provinces() > 0
 	elif tab_id == "world":
 		# Alert gdy koalicja przeciw graczowi LUB grievance window aktywne
 		for c: Coalition in state.active_coalitions:
@@ -91,8 +85,14 @@ func _should_alert(tab_id: String) -> bool:
 func _waiting_ideas() -> int:
 	return 0 if state == null else DoctrineManager.new().inbox_count(state, state.get_player_religion())
 
-func _threatened_provinces() -> int:
-	return 0 if state == null else PreacherManager.new().warnings(state, state.get_player_religion()).size()
-
+# Ponowne kliknięcie zamyka okno.
 func _on_tab_pressed(tab_id: String) -> void:
-	set_current_tab(tab_id)
+	set_current_tab(MAP if tab_id == current_tab else tab_id)
+
+# Tab z klawiatury ma iść z przycisku prosto do otwartego okna, a nie przez wszystkie miasta mapy.
+func set_next_focus(control: Control) -> void:
+	for button: Button in _buttons.values():
+		button.focus_next = button.get_path_to(control) if control != null else NodePath()
+
+func focus_tab(tab_id: String, hide_ring: bool = true) -> void:
+	_buttons[tab_id].grab_focus(hide_ring)
diff --git a/scripts/ui/UIConstants.gd b/scripts/ui/UIConstants.gd
index 5e93844..dab398c 100644
--- a/scripts/ui/UIConstants.gd
+++ b/scripts/ui/UIConstants.gd
@@ -6,8 +6,6 @@ const TARGET_DEFEATED_TEXT: String = "Ta religia już przegrała."
 
 const COLOR_WARS_ACTIVE: Color = Color(1.0, 0.4, 0.4)
 const COLOR_WARS_IDLE: Color = Color(0.7, 0.7, 0.7)
-const COLOR_TAB_ACTIVE: Color = Color(1.0, 1.0, 1.0)
-const COLOR_TAB_INACTIVE: Color = Color(0.88, 0.88, 0.88)
 
 # Paleta religii (spec 06, sekcja 3): kolory w panelach. Ziemie na mapie mają MAP_COLORS.
 const RELIGION_COLORS: Dictionary = {
diff --git a/scripts/ui/map/MapTab.gd b/scripts/ui/map/MapTab.gd
index 119cd55..0750602 100644
--- a/scripts/ui/map/MapTab.gd
+++ b/scripts/ui/map/MapTab.gd
@@ -4,6 +4,8 @@ extends Control
 signal navigate_to_diplomacy(religion_id: String)
 signal state_changed
 signal province_defended
+signal province_opened
+signal province_closed
 
 var state: Node = null
 
@@ -35,19 +37,46 @@ func refresh() -> void:
 	if _detail_panel.current_province_id != "":
 		_detail_panel.refresh()
 
+# Pasek na górze gry leży nad mapą i nad panelem prowincji.
+func set_covered_top(height: float) -> void:
+	_map_view.covered_top = height
+	_detail_panel.offset_top = height
+
+# Szerokość okna MainShell nad mapą; panel prowincji ustawia ją sam.
+func set_covered_right(width: float) -> void:
+	_map_view.covered_right = width
+
+func set_alerts_height(height: float) -> void:
+	_map_view.alerts_height = height
+
+func covered_right() -> float:
+	return _map_view.covered_right
+
+func has_open_province() -> bool:
+	return _detail_panel.visible
+
+func open_province(province_id: String) -> void:
+	_map_view.set_selected_id(province_id)
+	_on_province_selected(province_id)
+
+func selected_province() -> String:
+	return _detail_panel.current_province_id
+
 func _on_province_selected(province_id: String) -> void:
 	_detail_panel.set_province(province_id)
-	_close_button.visible = true
 	_map_view.covered_right = _detail_panel.size.x
+	emit_signal("province_opened")	# MainShell układa ostrzeżenia, zanim mapa pokaże miasto
 	_map_view.reveal(province_id)
 
 func close_panel() -> void:
+	var focused := get_viewport().gui_get_focus_owner()
+	var focus_lost := focused != null and _detail_panel.is_ancestor_of(focused)	# fokus był na × albo w panelu
 	_detail_panel.clear()
-	_close_button.visible = false
 	_map_view.covered_right = 0.0
 	_map_view.set_selected_id("")
-	if _map_view.get_focus_mode_with_override() != Control.FOCUS_NONE:
-		_map_view.grab_focus()	# fokus był na × albo w panelu
+	if focus_lost and _map_view.get_focus_mode_with_override() != Control.FOCUS_NONE:
+		_map_view.grab_focus()
+	emit_signal("province_closed")
 
 # Okienka MainShell wyłączają fokus pod sobą; wtedy Esc nie należy do mapy.
 func _unhandled_key_input(event: InputEvent) -> void:
````

- [ ] **Step 4: TEST.** Oczekiwane: 106 skryptów, 1678 testów, wszystkie przechodzą, brak `SCRIPT ERROR`.

- [ ] **Step 5: Commit** (tylko pliki z listy razem z ich `.uid`): `feat(ui): mapa w tle, górny pasek, okna i ostrzeżenia (etap 25a)`

## Chunk 3: Prawdziwe okno i dokumentacja

### Task 5: Prawdziwe okno i CLAUDE.md

**Files:**
- Modify: `CLAUDE.md`
- Poza repo: `/tmp/s25a-check.gd`, zrzuty w `cmux-assets/spec-25-panels-a/`

- [ ] **Step 1: Skrypt.** Zapisz do `/tmp/s25a-check.gd`:

````gdscript
extends SceneTree
# Etap 25a: prawdziwe okno. godot --path . -s /tmp/s25a-check.gd -- KATALOG SZEROKOŚĆ WYSOKOŚĆ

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
	create_timer(55.0).timeout.connect(func() -> void:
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
	_expect(map_tab.selected_province() in ["lewant", "tracja"], "ostrzeżenie nie otworzyło prowincji")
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
godot --path . -s /tmp/s25a-check.gd -- "$PWD/cmux-assets/spec-25-panels-a" 1280 720
godot --path . -s /tmp/s25a-check.gd -- "$PWD/cmux-assets/spec-25-panels-a" 1600 900
```

Oczekiwane: dwa razy `błędy: 0`, brak `SCRIPT ERROR`, każdy pomiar co najmniej 60 kl./s (prototyp: co najmniej 117 na ekranie 120 Hz), 32 zrzuty.

- [ ] **Step 3: Obejrzyj wszystkie zrzuty.** Sprawdź: tekst jest czytelny na swoim tle, nic nie wystaje poza okno, ostrzeżenia nie wchodzą pod okno, wybrana prowincja jest widoczna obok panelu. Uwagi opisz w raporcie.

- [ ] **Step 4: Dokumentacja.** Nałóż blok:

````diff
diff --git a/CLAUDE.md b/CLAUDE.md
index 99f3ffb..7f978ab 100644
--- a/CLAUDE.md
+++ b/CLAUDE.md
@@ -13,7 +13,7 @@ User-facing text, comments, commit messages, and specs are in **Polish**. Code i
 Test runner (GUT — Godot Unit Testing addon at `addons/gut/`):
 
 ```bash
-# Full suite (currently 1661 tests)
+# Full suite (currently 1678 tests)
 godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
 
 # Single test file (use res:// absolute path — relative names may not be picked up)
@@ -44,12 +44,15 @@ The engine layer is split into **data classes** (resources/data containers — `
 
 ### UI architecture
 
-- **`MainShell`** (`scripts/ui/MainShell.gd` + `.tscn`) is the root Control. Contains `Header` (player info + End Turn) + `TabBar` + 4 tabs in `ContentArea`: `MapTab` (Plan 09), `FaithTab` (Plan 10), `WorldTab` (diplomacy, Plan 08), `FactionsTab` (Plan 11). Tab IDs are `"map" / "faith" / "world" / "factions"`. Tab visibility flips via `_on_tab_changed`.
-- **Cross-tab navigation:** `MapTab` emits `navigate_to_diplomacy(religion_id)` → MainShell switches tab to `"world"` and calls `WorldTab.preselect_religion(id)`.
+- **`MainShell`** (`scripts/ui/MainShell.gd` + `.tscn`, spec 25) is the root Control. Od dołu: `MapTab` na całe okno (zawsze widoczny), `AlertBar` (ostrzeżenia), `GameWindow` z prawej (jedno okno naraz: `FaithTab`, `WorldTab` albo `FactionsTab`), `TopBar` z `Header` i `TabBar`, a nad nimi okienka. Tab IDs: `"faith" / "world" / "factions"`, a `"map"` (`UITabBar.MAP`) znaczy „żadne okno nie jest otwarte” i nie ma przycisku. Otwieranie i zamykanie idzie zawsze przez `set_current_tab`; okno i panel prowincji wykluczają się nawzajem (`MapTab.province_opened`).
+- **Miejsce na mapie:** to, co leży nad mapą, zgłasza jej zasłonięty brzeg przez `MapTab.set_covered_top` / `set_covered_right`; `MapCanvas.free_room()` to część widoku, której nic nie zasłania. Nowy pasek albo okno nad mapą też musi to zrobić, inaczej `reveal` pokaże miejsce pod nim.
+- **Ostrzeżenia:** `AlertBar` pokazuje tylko to, o czym jest co powiedzieć, a kliknięcie prowadzi do okna, religii albo prowincji (własne zwycięstwo to sam napis). Szerokość podaje mu `MainShell` przez `fit_to`, a mapa dostaje wysokość wierszy przez `set_alerts_height`, żeby pokazane miasto nie zostało pod nimi. Przejście, które podkłada nową treść pod kursor, musi iść przez `MainShell._go_to` (krótka blokada kliknięć i fokus w oknie).
+- **Styl „księga”:** są dwa motywy z tymi samymi odmianami: jasny `assets/ui/manuscript_theme.tres` (domyślny, okna) i ciemny `leather_theme.tres` (górny pasek, przyciski na mapie, tytuł ekranu startowego). Nowy kolor tekstu albo tła dopisz do `test_theme_contrast.gd` (co najmniej 4,5:1, a 3:1 dla dużych nagłówków i nieaktywnych przycisków). Nie wpisuj kolorów pod ciemne tło na stałe w komponentach.
+- **Cross-tab navigation:** `MapTab` emits `navigate_to_diplomacy(religion_id)` → MainShell opens the `"world"` window and calls `WorldTab.preselect_religion(id)`.
 - **Refresh model:** every component has `bind_state(state)` and `refresh()`. After engine mutations, the chain `state_changed` signal → `MainShell.refresh()` → tab refresh causes a full rerender (no dirty-tracking). MapTab's `ProvinceDetailPanel` additionally refreshes itself on `war_declared` / `missionaries_sent` for immediate feedback.
 - **Identifier language:** all code identifiers (class names, file names, variables, signal names, religion/trait/faction/doctrine IDs) are English. Polish appears only in user-facing strings (`Label.text`, `display_name` in JSON), comments, commit messages, and `docs/` specs/plans.
 - **End-of-game flow:** `MainShell` instancjonuje `GameOverDialog` (scripts/ui/dialogs/) gdy `state.game_outcome != null` (gra wygrana) lub gracz dostał `defeated_at_turn != -1` (Plan 12). Przycisk End Turn dezaktywuje się przy game_outcome oraz gdy otwarte jest okienko decyzji wojennej (`WarDecisionDialog`). Plan 13 (`docs/superpowers/specs/13-victory-extensions-design.md`) rozszerza Plan 12 o D3 schizma totalna (3 frakcje w fazie 3 przez 2 tury) i 3 unikalne warunki wygranej: Reformacja Apostolska (Chrześcijaństwo Zachodnie), Dharmiczna Trwałość (Hinduizm), Środkowa Droga Globalna (Buddyzm). Plan 14 (`docs/superpowers/specs/14-coptic-citadel-design.md`) dodaje unikalny warunek "Cytadela Pustelnicza" dla Koptyjskiego Kościoła + 4 nowe prowincje (aleksandria, abisynia, libia, karthago). Plan 15 (`docs/superpowers/specs/15-ghost-edges-cleanup-design.md`) zamyka 3 pozostałe ghost edges przez dodanie prowincji jemen, italia_polnocna, tracja. Plan 16 (`docs/superpowers/specs/16-arabian-submission-design.md`) dodaje unikalny warunek "Przyjęcie Islamu" dla Religii Arabskich (doktrynalna mimikra profilu islamskiego: A≥65, B≥60, C≤35, D≥70 + mekka + 3 frakcje, przez 15 tur). Plan 17 (`docs/superpowers/specs/17-slavic-sacred-groves-design.md`) dodaje 7 prowincji Slavic heartland (arkona, gnieszno, morawy, panonia, gardariki, nowogrod, kijow) i unikalny warunek "Ziemia Świętych Gajów" dla Religii Słowiańskich (kontrola wszystkich 7 + A≤30, B≤30 przez 20 tur) — mapa ma teraz 26 prowincji. Plan 18 (`docs/superpowers/specs/18-npc-doctrine-ai-design.md`) — pierwsza implementacja AI: NPC religie dispatchują scholarów i auto-resolve ideas via faction-weighted heuristic. Nowa klasa `AIManager` (stateless, RefCounted, RNG injection dla testów). `TurnManager` ma `set_ai_override` setter dla test isolation. Plan 19 (`docs/superpowers/specs/19-war-ai-attack-design.md`) — pierwsza war AI: NPC atakujący wykonują `attack_province` per turn (cel musi graniczyć z atakującym — sąsiedztwo jest wymagane od spec 23; od etapu 7a uderza też obrońca, a odbicie własnej prowincji nie wymaga granicy). Brak NPC declarations/peace (Plan 20+). Plan 20 (`docs/superpowers/specs/20-war-ai-declare-peace-design.md`) — NPC proaktywnie deklarują wojny (tension >= 70 + pełne guards, od etapu 7b także szansa co najmniej `AI_WAR_MIN_WIN_CHANCE` w najlepszym ataku) i oferują pokój kontekstowo (attacker: contested OR weariness > 70; defender: weariness > 60; od etapu 7a okupant, także obrońca, żąda aneksji od razu i proponuje pierwszy). NPC rozstrzyga swoje klęski od spec 23 (`TurnManager._npc_resolve_defeats`); smart CB + forced_council — Plan 21+. Plan 21 (`docs/superpowers/specs/21-trust-bootstrap-design.md`) — bootstrap `theological_trust` przez asymetryczny drift do per-pair `affinity` (3-tier: same=35, related=20, cross=5, Iranian-bridge model). Religia ma nowe pole `religious_family` (4 rodziny: abrahamic, iranian, dharmic, pagan). Drift +0.5/turn aplikowany w `_process_diplomacy`. Bootstrap odblokowuje misjonarzy (>30) organicznie po ~70 turach dla same-family; suzerainty i sobór wymagają zaufania >40, a od etapu 6b (spec 23) NPC inicjują je same. Plan 22 (`docs/superpowers/specs/22-economic-cooperation-bootstrap-design.md`) — bootstrap `economic_cooperation` przez asymetryczny drift do per-pair geographic affinity (3-tier z liczby par sąsiadujących prowincji: strong border 3+ → 30, limited 1-2 → 15, no contact → 5). Drift +0.5/turn aplikowany w `_process_diplomacy` **wewnątrz war guard** (różnica od Plan 21 trust drift, który pozostaje poza war guard — handel rozpada się podczas wojny, dogmat nie). Bootstrap aktywuje econ-path do alliance threshold (60) jako realny budżet (po suzerainty: 30+20=50), a od etapu 6b (spec 23) sojusz mogą zawrzeć także same NPC.
-- **Map rendering** (`scripts/ui/map/`, spec 24): `MapCanvas` to wspólna podstawa map: widok, mysz, klawisze i warstwy podzielone na obszary (area). To klasa abstrakcyjna: podklasa musi mieć `refresh`, `area_ids`, `polygons`, `inset`, `area_at`, `_area_name`, `_select` i `_focus_box`, a resztę (np. `owner_of`) nadpisuje w razie potrzeby. Dziedziczą z niej `MapView` (gra, obszar = prowincja) i `ReligionMap` (wybór religii, obszar = połączone ziemie religii z `MapGeometry.join`); scena `ReligionMap.tscn` dziedziczy po `MapView.tscn`. Warstwy od dołu: `ground` → `fill` → `hover` → `water` → `marks` → `alert` → `coast` → symbole terenu z `MapSymbols` (MultiMesh, zestaw `far` i `near`) → papier → ludziki `MapPeopleLayer` → miasta `ProvinceNode` (w `ReligionMap` nazwy religii); `ground`, `water` i `coast` to `MapTerrainLayer`, a `fill`, `hover`, `marks` i `alert` to `MapProvinceLayer`. Zmiana najechania odświeża tylko `%Hover`, bo pełne rysowanie `fill` kosztuje ok. 11 ms. Mapa tylko odczytuje stan: `refresh()` zmienia kolory i oznaczenia, nigdy widoku (`zoom`, `_offset`). Kształty daje `MapGeometry.shared()` z `data/map_geometry.json`; tego pliku nie edytuj ręcznie, robi go `tools/map/generate_map_geometry.gd` z danych Natural Earth (polecenie w nagłówku skryptu). **Prowincje stykają się na mapie wtedy i tylko wtedy, gdy sąsiadują w `provinces_historical.json`;** wyjątkiem są dwa szlaki morskie. Pilnuje tego `test_map_geometry.gd`, więc zmiana sąsiedztwa albo nowa prowincja wymaga punktów w `SEEDS` generatora i nowego pliku. `position` w JSON-ie nie służy już mapie. Mysz obsługuje `MapCanvas` (przycisk miasta albo nazwy ją przepuszcza i służy klawiaturze); gdy wybrany obszar nie mieści się obok panelu, `reveal` po kliknięciu pilnuje tylko klikniętego miejsca, a z klawiatury ustawia obszar na środku. Kolory ziem bierz z `UIConstants.map_color`, nie z `religion_color`. Panel prowincji leży nad mapą w `MapTab`; zamyka go `close_panel()`, a po otwarciu jego przyciski czekają `LAYOUT_SHIFT_GUARD_MSEC` (test, który klika od razu, woła `InputGuard.expire`). Ludziki (spec 24b): `MapScenes.build(state)` zamienia stan gry na listę `MapScene` (same dane, bez losowania, więc odświeżenie nikogo nie przestawia), miejsca wylicza raz `MapSpots`, a `MapPeopleLayer` rysuje je siatkami z `MapFigures`. Pozycja zależy tylko od scenki i `time`. Nowy rodzaj scenki wymaga `_draw_<rodzaj>` i wpisu w `HIT`, a pokojowy także w `MapScene.PEACE_KINDS` i `MapScenes.PEACE_BY_TERRAIN`/`PEACE_TEXTS`. Ruch działa tylko na widocznej mapie i przy włączonym `MapPeopleLayer.animated` (statyczne; test, który je zmienia, przywraca `true`). Warstwa ma ustawiony `canvas_item_set_custom_rect`; bez niego silnik z bliska nie rysuje niczego. `MapSpots` pamięta miejsca i suche punkty granic z oceną, ilu walczących stanie na swojej ziemi (`footing`; ta sama ocena wybiera strony bitwy), `land()` zwraca zapamiętaną tablicę, więc jej nie zmieniaj; `peace_alpha` przerysowuje warstwę także bez zmiany wartości, bo od tego zależy przesuwanie mapy przy wyłączonych animacjach. Ekran wyboru religii (spec 24c): `StartMenu` pokazuje `ReligionMap` na własnym, tymczasowym stanie (`_preview`) i kartę `ReligionCard`; autoload `GameState` wypełnia dopiero `_start_game`. Nowa religia w grze wymaga koloru w `UIConstants.MAP_COLORS`, miejsca nazwy w `ReligionMap.NAME_AT`, wpisu w `VictoryManager.UNIQUE_VICTORIES`, opisu w `victory_rule` i nazwy w `GameOverDialog.REASON_LABELS`. **Note:** `ProvinceNode` extends `Control` (not Node2D) so it nests cleanly inside MapView's Control hierarchy — putting Controls inside Node2D breaks input routing.
+- **Map rendering** (`scripts/ui/map/`, spec 24): `MapCanvas` to wspólna podstawa map: widok, mysz, klawisze i warstwy podzielone na obszary (area). To klasa abstrakcyjna: podklasa musi mieć `refresh`, `area_ids`, `polygons`, `inset`, `area_at`, `_area_name`, `_select` i `_focus_box`, a resztę (np. `owner_of`) nadpisuje w razie potrzeby. Dziedziczą z niej `MapView` (gra, obszar = prowincja) i `ReligionMap` (wybór religii, obszar = połączone ziemie religii z `MapGeometry.join`); scena `ReligionMap.tscn` dziedziczy po `MapView.tscn`. Warstwy od dołu: `ground` → `fill` → `hover` → `water` → `marks` → `alert` → `coast` → symbole terenu z `MapSymbols` (MultiMesh, zestaw `far` i `near`) → papier → ludziki `MapPeopleLayer` → miasta `ProvinceNode` (w `ReligionMap` nazwy religii); `ground`, `water` i `coast` to `MapTerrainLayer`, a `fill`, `hover`, `marks` i `alert` to `MapProvinceLayer`. Zmiana najechania odświeża tylko `%Hover`, bo pełne rysowanie `fill` kosztuje ok. 11 ms. Mapa tylko odczytuje stan: `refresh()` zmienia kolory i oznaczenia, nigdy widoku (`zoom`, `_offset`). Kształty daje `MapGeometry.shared()` z `data/map_geometry.json`; tego pliku nie edytuj ręcznie, robi go `tools/map/generate_map_geometry.gd` z danych Natural Earth (polecenie w nagłówku skryptu). **Prowincje stykają się na mapie wtedy i tylko wtedy, gdy sąsiadują w `provinces_historical.json`;** wyjątkiem są dwa szlaki morskie. Pilnuje tego `test_map_geometry.gd`, więc zmiana sąsiedztwa albo nowa prowincja wymaga punktów w `SEEDS` generatora i nowego pliku. `position` w JSON-ie nie służy już mapie. Mysz obsługuje `MapCanvas` (przycisk miasta albo nazwy ją przepuszcza i służy klawiaturze); gdy wybrany obszar nie mieści się obok panelu, `reveal` po kliknięciu pilnuje tylko klikniętego miejsca, a z klawiatury ustawia obszar na środku. Kolory ziem bierz z `UIConstants.map_color`, nie z `religion_color`. Panel prowincji leży nad mapą w `MapTab`; otwiera go `open_province(id)`, zamyka `close_panel()`, a po otwarciu jego przyciski czekają `LAYOUT_SHIFT_GUARD_MSEC` (test, który klika od razu, woła `InputGuard.expire`). Ludziki (spec 24b): `MapScenes.build(state)` zamienia stan gry na listę `MapScene` (same dane, bez losowania, więc odświeżenie nikogo nie przestawia), miejsca wylicza raz `MapSpots`, a `MapPeopleLayer` rysuje je siatkami z `MapFigures`. Pozycja zależy tylko od scenki i `time`. Nowy rodzaj scenki wymaga `_draw_<rodzaj>` i wpisu w `HIT`, a pokojowy także w `MapScene.PEACE_KINDS` i `MapScenes.PEACE_BY_TERRAIN`/`PEACE_TEXTS`. Ruch działa tylko na widocznej mapie i przy włączonym `MapPeopleLayer.animated` (statyczne; test, który je zmienia, przywraca `true`). Warstwa ma ustawiony `canvas_item_set_custom_rect`; bez niego silnik z bliska nie rysuje niczego. `MapSpots` pamięta miejsca i suche punkty granic z oceną, ilu walczących stanie na swojej ziemi (`footing`; ta sama ocena wybiera strony bitwy), `land()` zwraca zapamiętaną tablicę, więc jej nie zmieniaj; `peace_alpha` przerysowuje warstwę także bez zmiany wartości, bo od tego zależy przesuwanie mapy przy wyłączonych animacjach. Ekran wyboru religii (spec 24c): `StartMenu` pokazuje `ReligionMap` na własnym, tymczasowym stanie (`_preview`) i kartę `ReligionCard`; autoload `GameState` wypełnia dopiero `_start_game`. Nowa religia w grze wymaga koloru w `UIConstants.MAP_COLORS`, miejsca nazwy w `ReligionMap.NAME_AT`, wpisu w `VictoryManager.UNIQUE_VICTORIES`, opisu w `victory_rule` i nazwy w `GameOverDialog.REASON_LABELS`. **Note:** `ProvinceNode` extends `Control` (not Node2D) so it nests cleanly inside MapView's Control hierarchy — putting Controls inside Node2D breaks input routing.
 
 ### Project conventions
 
@@ -66,4 +69,4 @@ The engine layer is split into **data classes** (resources/data containers — `
 
 When implementing a new feature, the workflow is: spec → plan → per-task TDD via subagents. Don't shortcut by writing implementation before tests, and don't pollute commits with multiple tasks.
 
-Spec 23: etap jest ukończony dopiero, gdy mechaniki da się użyć z UI w prawdziwej grze. Napięcie frakcji liczone względem `baseline_axes`; w grze 7 religii z prowincjami. Edykt ±5 i sobór ±10 z zakładki Wiara, jedna akcja na turę; w każdej z 7 religii startowych każdy kierunek zmiany ma przeciwną frakcję. Wojna gracza (etap 3): bramki `WarManager.declare_block_reason` / `attack_block_reason` / `peace_block_reason` są wspólne dla UI, gracza i NPC; jedna wojna na parę religii; pokój traktatowy wymaga zgody (`propose_peace`), wyjątkiem jest klęska przy zmęczeniu 90; propozycje NPC do gracza czekają w `GameState.pending_peace_offers` na odpowiedź w okienku. Sojusz, wasalstwo, wspólna koalicja i wyczerpanie którejkolwiek strony wykluczają wypowiedzenie wojny. Etap 3b: `holy_land` i `zoroastrianism_renaissance` wymagają 20 kolejnych tur; liczniki Cytadeli Pustelniczej i Ziemi Świętych Gajów rosną dopiero z flagą `Religion.homeland_secured` (wygrana wojna albo zdobyta prowincja). Etap 3c: postęp zwycięstw w nagłówku pochodzi z `VictoryManager.victory_progress_list` (tabela `VICTORY_COUNTERS`). Wpis z warunkiem teraz niespełnionym zostaje na liście (`condition_met = false`), za wpisami ze spełnionym. Nowy licznik trzeba dopisać: do tej tabeli (ze stałą progu), do wartości domyślnych `victory_progress` w `update_counters`, do `_condition_met`, `victory_rule`, ewaluatora (`evaluate_universal_victory` / `evaluate_unique_victory`) i `GameOverDialog.REASON_LABELS`. Etap 4: `DoctrineManager.generate_idea(odbiorca, źródło)` przesuwa odbiorcę w stronę źródła i służy też za prognozę w UI; w słowniku misji uczonych `from_religion_id` to wysyłający, czyli odbiorca. Bramka `scholar_block_reason` jest wspólna dla gracza i NPC; idee uczonych i misjonarzy dostarcza `TurnManager._deliver_idea`, a gracz rozstrzyga je przez `decide_idea`. Etap 5a: `PreacherManager` trzyma reguły kaznodziejów, nawrócenia i obrony, wspólne dla gracza i NPC (`block_reason`, `react_block_reason`). Rozliczenie idzie po schizmach, żeby prognoza `will_split_next_turn` była prawdziwa. Właściciela prowincji w trakcie gry zmienia tylko `Province.change_owner`. Relacje startowe wczytuje `RelationLoader` ze `StartMenu`; `GameState.initialize` ich nie tworzy. Przez `TurnManager.NPC_GRACE_TURNS` tur NPC nie zaczynają wojen, kaznodziejów ani interdyktów; religia zaatakowana przez gracza (wojna, kaznodzieje, interdykt; `GameState.provoked_by_player`) może, ale tylko przeciw niemu. Koalicje (etap 7b) przeciw innym NPC działają od pierwszej tury; okres ochronny wstrzymuje tylko koalicję przeciw graczowi, chyba że sprowokował zwołującego. NPC broni zagrożonej prowincji z szansą `AIManager.AI_REACT_CHANCE` na turę. Nowe zdarzenie w podsumowaniu tury: `GameState.record_event` plus tekst w `TurnSummary`. Etap 5b: `DiplomacyManager` trzyma interdykt i dołączanie do potępienia (`interdict_block_reason`, `can_join_condemnation`), `break_alliance`, `renounce_suzerainty` i `release_vassal`; powód i szansę NPC ustala `AIManager.choose_interdict_target` / `should_interdict`. Propozycja dołączenia dla gracza czeka w `GameState.pending_condemnations` do najbliższego End Turn, w tym samym okienku co pokój. `interdict_grievance_until` i `condemned_until` to granice wyłączne: ostatnia tura to wartość minus 1. Rewanż trwa 10 pełnych tur po turze interdyktu. NPC nie potępia sojusznika, patrona ani wasala (`has_bond`) ani religii, z którą prowadzi wojnę. Tę samą religię ten sam autor, także gracz, potępia raz na `INTERDICT_REPEAT_TURNS` tur. Rewanż w zakładce Świat bierze powód blokady z `WarManager.declare_block_reason`, a teksty z `ProvinceActions.DECLARE_BLOCK_TEXTS`. Etap 6a: każda akcja dyplomatyczna ma w `DiplomacyManager` jedną bramkę `*_block_reason` (`alliance`, `council`, `missionaries`, `suzerainty`, `vassal_council`, `interdict`), wspólną dla gracza, NPC i UI; kody z przedrostkiem `npc_` to odmowa NPC i pojawiają się tylko, gdy o tej stronie nie decyduje gracz (`WarManager.player_decides`). Teksty powodów są w `DiplomacyTexts`; nowy kod wymaga tam tekstu. Otwarty wybór soboru w `ActionPanel` zależy od widoczności, nie od `_pending_action` (to pole ma tylko okno potwierdzenia). Koszt sojuszu, soboru i misjonarzy liczy `action_cost` (Hierarchia ×0,8, brak kontaktu ×1,5; `has_contact`). Sobór przesuwa obie strony o `council_shift`, para raz na `COUNCIL_REPEAT_TURNS` tur (`RelationState.council_turn`). Religii, która przegrała, nikt nie wypowie wojny (`target_defeated`) ani nie zaproponuje dyplomacji; wyjść z istniejącej więzi można. Prestiż za wojnę i `record_war_result` liczy wyłącznie `WarManager._end_war`; nowa droga zakończenia wojny musi przez nie przejść. Premia za pokój wynika z `RelationState.war_ended_turn` i `Religion.birth_turn` (`peace_turns`). `record_event` ma pola `amount` i `turn`; zdarzenia `war_prestige` z tury gracza przechodzą przez czyszczenie na początku `process_turn`, a od etapu 6b wszystkie rodzaje z `TurnManager.PLAYER_TURN_KINDS`. Etap 6b: `TurnManager._npc_diplomacy` działa od pierwszej tury. NPC najpierw wychodzi ze szkodliwych więzi (`AIManager.should_renounce_suzerainty`, `hostile_allies`), potem z szansą `AI_DIPLOMACY_CHANCE` wykonuje jedną akcję z `AIManager.choose_diplomatic_action` (patronat → sojusz → sobór → misjonarze). `AIManager` tylko wybiera; zakaz sprawdza bramka `*_block_reason`. Bramki zakładają relację pary, więc przegląd partnerów pyta najpierw `DiplomacyManager.find_relation`. W turze rozstania w patronacie albo zerwania sojuszu para nie jest dla siebie partnerem (`diplomatic_partners`; `RelationState.vassalage_ended_turn`, `alliance_ended_turn`), a `choose_patron` pomija też religię, z którą napięcie wynosi co najmniej `AI_DIPLOMACY_TENSION`. `VictoryManager._turns_to_defeat` liczy porażkę przez wasalstwo tylko graczowi. Oś soboru NPC wybiera `choose_council_axis`, nigdy wbrew frakcjom zwołującego. Umowy wymagające zgody idą przez `ProposalManager.submit`: między NPC od razu, do gracza przez `GameState.pending_proposals` i okienko. Do gracza trafia najwyżej jedna propozycja na `INTERVAL_TURNS` tur, licząc wszystkie NPC razem; religia, której odmówił, czeka 2 × `INTERVAL_TURNS` tur od swojej propozycji; między NPC limitu nie ma. Wygaśnięcie to nie odmowa. Nowe pole `GameState` musi czyścić `reset()`. `process_turn` na początku opróżnia tylko propozycje ważne do End Turn (`pending_peace_offers`, `pending_condemnations`, `pending_proposals`, od etapu 7b także `pending_coalition_invites`), nigdy terminów (`next_proposal_turn`, `proposal_refused_until`, `coalition_invite_after`); `pending_ideas` wygasają według `expires_turn`, a `pending_defeat_events` czekają na rozstrzygnięcie. Każdy koniec patronatu musi przejść przez `DiplomacyManager.end_vassalage` (przerwa `VASSALAGE_REPEAT_TURNS` tur dla pary). Religia z patronem nie przyjmuje wasali. Limit misjonarzy liczy wymiany według `MissionaryMission.initiator_id`. Wasali do zwycięstwa liczy `VictoryManager._vassal_count` (bez pokonanych). Nowe zdarzenie w podsumowaniu wymaga tekstu w `TurnSummary._text_from_player` i `_text_to_player`; jeśli powstaje w turze gracza, także wpisu w `PLAYER_TURN_KINDS` (inaczej zniknie przy czyszczeniu); jeśli ma być widoczne między NPC, wpisu w `WORLD_KINDS` i tekstu w `_world_text`. Test z całymi turami, który bada więzi albo zaufanie, wyłącza inicjatywę NPC przez `set_ai_override` (wzór: `NoDiplomacyAI` w `test_diplomacy_manager.gd`). Etap 7a: w wojnie uderzają obie strony przez jedną bramkę `WarManager.attack_block_reason(war, striker_id, province_id, state)`; `War.last_strike_turn` i `resting_until` są osobne dla każdej strony, a stanu `OCCUPYING` nie ma. Zdobycze napastnika są w `contested_provinces`, obrońcy w `counter_provinces`; czytaj je przez `provinces_occupied_by` i `occupier_id`, bo surowe listy mogą być nieaktualne. Okupuje najwyżej jedna strona: wynika to z powodu `own_land_first` i z `drop_lost_occupations` przed każdym uderzeniem, więc nowa droga zajęcia prowincji musi przejść przez `attack_province`. O pokoju, nagrodzie i `homeland_secured` decyduje to, kto okupuje albo anektował (`taker_id`), nie `attacker_id` (bez aneksji nadal liczą się role); w `_npc_offer_peace` okupant proponuje pierwszy. `battles_won` i `battles_lost` to bitwy wygrane przez napastnika i przez obrońcę, bez względu na to, kto uderzał. W zdarzeniach `occupied`, `recaptured` i `annexed` `from_id` traci, a `to_id` zyskuje. Test z całymi turami, który nie bada bitew, wyłącza je przez `should_attack_in_war` w podstawionym `AIManager`. Test podwójnego kliknięcia używa `tests/ui/input_guard.gd`, a blokadę w UI ustawia się przed sygnałem i ponownie po odświeżeniu. Etap 7b: szansę bitwy liczy tylko `WarManager.win_chance`, razem ze wsparciem (`SupportManager.support_strength`); nie licz jej z samego `compute_army_strength`. Kto komu pomaga, zapisuje `War` (`ally_supporters` zawsze po stronie obrońcy, `coalition_supporters` członek → strona); czytaj przez `SupportManager.supporters`. Sojusznik pomaga tylko na własnej ziemi obrońcy, koalicja wszędzie. Każda nowa droga wypowiedzenia wojny musi przejść przez `declare_war` (wzywa sojuszników i koalicję), zakończenia przez `_end_war`, zerwania sojuszu przez `break_alliance`, a wyjścia z koalicji przez `CoalitionManager.leave` albo `on_defeat`; tam kończy się wsparcie i znikają wezwania. Wspierający nie jest stroną wojny (`War.has_side`), dostaje +1 zmęczenia na turę za każdą wspieraną wojnę zamiast odpoczywać i odpada przy `SupportManager.WEARINESS_LIMIT` (60; to nie `is_exhausted`, czyli 81). `SupportManager.forecast` tworzy tymczasową `War` do oceny przed wypowiedzeniem: nigdy nie dodawaj jej do `active_wars`. Twórz ją osobno dla każdego casus belli, bo odejmuje jego koszt (`War.unpaid_prestige`, zero w prawdziwej wojnie); premia `CB_BONUS` mnoży siłę wszystkich stron, więc szansy nie zmienia. Casus belli NPC wybiera tylko `AIManager.choose_casus_belli`, wspólnie dla oceny szansy i wypowiedzenia. Zgody NPC (`accepts_support_call`, `accepts_coalition`) nie mogą losować, bo UI pokazuje je z góry. Koalicja ma jedną bramkę `CoalitionManager.block_reason`; na jeden cel przypada najwyżej jedna koalicja, a cel nigdy nie jest członkiem; nic nie powstaje samo. Powód daje `reason` (wojna zaczepna, `Religion.offensive_annexation_turn` przez `ANNEXATION_MEMORY_TURNS` tur razem z turą aneksji, `condemned_until`). Zmęczony zwołuje tylko przeciw religii, z którą sam walczy (`tired`), a zmęczonego członka, który sam walczy z celem, nikt nie wzywa z tytułu koalicji do wojen innych członków. Nowa koalicja i dołączenie do niej włączają pomoc tylko w wojnach z jej celem (`start_coalition_support`). Skutki odmowy, wyjścia i zerwania sojuszu dla UI liczą `SupportManager.lost_support` (wojny, w których religia przestanie pomagać), `lost_helpers` (kto przestanie pomagać jej) i `dropped_calls` (które inne wezwania znikną). W `ActionPanel` `OK` okienka potwierdzenia jest nieaktywne przez `ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC` (400 ms) po otwarciu, a po potwierdzeniu panel przez tyle samo nie przyjmuje kliknięć; test, który potem klika dalej, wywołuje `InputGuard.expire`. Kod `opposed` nie pozwala na sojusz ani patronat, gdy jedna z religii wspiera wroga drugiej w wojnie albo należy do koalicji przeciw niej. `pending_support_calls` bez odpowiedzi przy End Turn to odmowa, `pending_coalition_invites` nie; ważność przed pokazaniem sprawdzają `is_call_valid` i `is_invite_valid`. Zaproszenie wygasa razem z powodem koalicji, także gdy ona już działa. Jeśli w międzyczasie zwołał ją ktoś inny, zostaje ważne, o ile zapraszający do niej należy. Klęska którejkolwiek strony wojny usuwa wezwanie bez kary. Religia pokonana zawiera tylko biały pokój i nie bierze ziemi: czytaj `WarManager.claimable_provinces`, nie `provinces_occupied_by`, gdy chodzi o aneksję. Zdarzenie o trzech religiach używa pola `third_id` i potrzebuje też tekstu w `TurnSummary._text_with_player`. Zdarzenia z `VictoryManager.check` należą do zakończonej tury: `check` działa po `advance_turn()`, więc `process_turn` cofa im `turn` o 1; nowe zdarzenie zapisane po `advance_turn()` poza `check` też tego wymaga, inaczej rodzaj z `PLAYER_TURN_KINDS` wróci w następnym podsumowaniu. Test z całymi turami, w którym NPC ma wypowiedzieć wojnę, musi dać mu szansę co najmniej `AI_WAR_MIN_WIN_CHANCE`. Etap 8a: stałe cechy religii (`Religion.trait_id`) liczy wyłącznie `TraitManager`; reguły w innych managerach pytają go o premię albo mnożnik, a nie o identyfikator religii, więc prognozy (`win_chance`, `next_tension`, `preview_shift`, `mission_limit`, `pressure_per_turn`) uwzględniają cechy same. Tekst w UI nie może cytować samej stałej, którą zmienia cecha: limit misji to `mission_limit`, presja kaznodziejów `pressure_per_turn`, premia patrona `vassal_prestige`. Wzrost napięcia co turę liczy tylko `tension_step(religion, …)`; jednorazowych skoków (`Faction.add_tension`, np. po soborze) Cezaropapizm nie zmniejsza. Osłabienie z „Ziemi i Krwi” dotyczy uderzającego (`strike_factor` w `win_chance`), nigdy właściciela, który odbija swoją ziemię. Religia ze schizmy nie ma cechy. Nazwa i opis są w `UIConstants.TRAIT_INFO`, stan cechy gracza w `TraitTexts.status`; nowa cecha wymaga wpisu w `TRAIT_INFO`, a cecha z warunkiem albo licznikiem także gałęzi w `TraitTexts.status` (bez niej karta pokaże fałszywe „Działa zawsze.”). `test_random_games.gd` rozgrywa całe partie z losowym graczem każdą religią na trzech ziarnach i pilnuje reguł wsparcia i koalicji; gdy po zmianie liczb padnie asercja „w żadnej partii nie było…”, dobierz inne ziarna albo dodaj kolejne, nie usuwaj jej. Etap 8b: własną akcję religii (`Religion.action_id`; religia ze schizmy jej nie ma) wykonuje tylko `OwnActionManager.use`, wspólnie dla gracza i NPC; bramką jest `block_reason(state, religion, target_id)`, a koszty i przerwy są w `COSTS` i `COOLDOWNS`. Wyjątek: Sobór cesarski idzie przez `DoctrineManager.perform` z `ACTION_IMPERIAL_COUNCIL`, bo zajmuje akcję doktrynalną tury; jego bramką jest `DoctrineManager.block_reason`. `action_ready_turn`, `army_bonus_until` i `Province.protected_until` to granice wyłączne. Każda nowa droga dodawania presji musi pominąć prowincję z `is_protected`. Siła armii zależy od prestiżu, więc koszt Wezwania Ummy oddaje jej `army_prestige`, dopóki działa premia. Misja Ojca Pustyni (`PreacherMission.is_desert_father`) nie liczy się do limitu misji. NPC działają na początku `process_turn` (`_npc_use_own_actions`), żeby premie trwały u nich tyle co u gracza; powód i cel wybiera `AIManager.choose_own_action`, los `should_use_own_action`. Test z całymi turami, który bada zaufanie, współpracę, presję, prestiż, napięcie frakcji, osie albo bitwy NPC, wyłącza akcje przez `should_use_own_action`. Nowa akcja wymaga `action_id` w `data/religions_historical.json`, wpisów w `COSTS`, `COOLDOWNS` i `UIConstants.ACTION_INFO`, gałęzi w `OwnActionManager.block_reason` i `use` (bez nich `use` pobiera koszt i nic nie robi) oraz w `AIManager.choose_own_action` (bez niej NPC używa akcji bez powodu), tekstów powodów w `OwnActionTexts.BLOCK_TEXTS` i gałęzi w `_ready_text`. Akcja bez celu z własnym powodem blokady trafia też do listy w `OwnActionTexts.status`. Akcja z celem wymaga wpisu w `OwnActionCard.TARGET_TABS` i przycisku w docelowej zakładce. Akcja zaczepna wobec innej religii musi w `_npc_use_own_actions` respektować `_is_held_back` i `_only_target` (dziś robi to tylko Ojciec Pustyni). Karta wyboru religii ledwie mieści się w oknie 1280x720, więc dłuższy opis cechy albo akcji może ją przepełnić (pilnuje tego `test_every_card_fits_in_the_smallest_window`).
+Spec 23: etap jest ukończony dopiero, gdy mechaniki da się użyć z UI w prawdziwej grze. Napięcie frakcji liczone względem `baseline_axes`; w grze 7 religii z prowincjami. Edykt ±5 i sobór ±10 z zakładki Wiara, jedna akcja na turę; w każdej z 7 religii startowych każdy kierunek zmiany ma przeciwną frakcję. Wojna gracza (etap 3): bramki `WarManager.declare_block_reason` / `attack_block_reason` / `peace_block_reason` są wspólne dla UI, gracza i NPC; jedna wojna na parę religii; pokój traktatowy wymaga zgody (`propose_peace`), wyjątkiem jest klęska przy zmęczeniu 90; propozycje NPC do gracza czekają w `GameState.pending_peace_offers` na odpowiedź w okienku. Sojusz, wasalstwo, wspólna koalicja i wyczerpanie którejkolwiek strony wykluczają wypowiedzenie wojny. Etap 3b: `holy_land` i `zoroastrianism_renaissance` wymagają 20 kolejnych tur; liczniki Cytadeli Pustelniczej i Ziemi Świętych Gajów rosną dopiero z flagą `Religion.homeland_secured` (wygrana wojna albo zdobyta prowincja). Etap 3c: postęp zwycięstw w `AlertBar` pochodzi z `VictoryManager.victory_progress_list` (tabela `VICTORY_COUNTERS`). Wpis z warunkiem teraz niespełnionym zostaje na liście (`condition_met = false`), za wpisami ze spełnionym. Nowy licznik trzeba dopisać: do tej tabeli (ze stałą progu), do wartości domyślnych `victory_progress` w `update_counters`, do `_condition_met`, `victory_rule`, ewaluatora (`evaluate_universal_victory` / `evaluate_unique_victory`) i `GameOverDialog.REASON_LABELS`. Etap 4: `DoctrineManager.generate_idea(odbiorca, źródło)` przesuwa odbiorcę w stronę źródła i służy też za prognozę w UI; w słowniku misji uczonych `from_religion_id` to wysyłający, czyli odbiorca. Bramka `scholar_block_reason` jest wspólna dla gracza i NPC; idee uczonych i misjonarzy dostarcza `TurnManager._deliver_idea`, a gracz rozstrzyga je przez `decide_idea`. Etap 5a: `PreacherManager` trzyma reguły kaznodziejów, nawrócenia i obrony, wspólne dla gracza i NPC (`block_reason`, `react_block_reason`). Rozliczenie idzie po schizmach, żeby prognoza `will_split_next_turn` była prawdziwa. Właściciela prowincji w trakcie gry zmienia tylko `Province.change_owner`. Relacje startowe wczytuje `RelationLoader` ze `StartMenu`; `GameState.initialize` ich nie tworzy. Przez `TurnManager.NPC_GRACE_TURNS` tur NPC nie zaczynają wojen, kaznodziejów ani interdyktów; religia zaatakowana przez gracza (wojna, kaznodzieje, interdykt; `GameState.provoked_by_player`) może, ale tylko przeciw niemu. Koalicje (etap 7b) przeciw innym NPC działają od pierwszej tury; okres ochronny wstrzymuje tylko koalicję przeciw graczowi, chyba że sprowokował zwołującego. NPC broni zagrożonej prowincji z szansą `AIManager.AI_REACT_CHANCE` na turę. Nowe zdarzenie w podsumowaniu tury: `GameState.record_event` plus tekst w `TurnSummary`. Etap 5b: `DiplomacyManager` trzyma interdykt i dołączanie do potępienia (`interdict_block_reason`, `can_join_condemnation`), `break_alliance`, `renounce_suzerainty` i `release_vassal`; powód i szansę NPC ustala `AIManager.choose_interdict_target` / `should_interdict`. Propozycja dołączenia dla gracza czeka w `GameState.pending_condemnations` do najbliższego End Turn, w tym samym okienku co pokój. `interdict_grievance_until` i `condemned_until` to granice wyłączne: ostatnia tura to wartość minus 1. Rewanż trwa 10 pełnych tur po turze interdyktu. NPC nie potępia sojusznika, patrona ani wasala (`has_bond`) ani religii, z którą prowadzi wojnę. Tę samą religię ten sam autor, także gracz, potępia raz na `INTERDICT_REPEAT_TURNS` tur. Rewanż w zakładce Świat bierze powód blokady z `WarManager.declare_block_reason`, a teksty z `ProvinceActions.DECLARE_BLOCK_TEXTS`. Etap 6a: każda akcja dyplomatyczna ma w `DiplomacyManager` jedną bramkę `*_block_reason` (`alliance`, `council`, `missionaries`, `suzerainty`, `vassal_council`, `interdict`), wspólną dla gracza, NPC i UI; kody z przedrostkiem `npc_` to odmowa NPC i pojawiają się tylko, gdy o tej stronie nie decyduje gracz (`WarManager.player_decides`). Teksty powodów są w `DiplomacyTexts`; nowy kod wymaga tam tekstu. Otwarty wybór soboru w `ActionPanel` zależy od widoczności, nie od `_pending_action` (to pole ma tylko okno potwierdzenia). Koszt sojuszu, soboru i misjonarzy liczy `action_cost` (Hierarchia ×0,8, brak kontaktu ×1,5; `has_contact`). Sobór przesuwa obie strony o `council_shift`, para raz na `COUNCIL_REPEAT_TURNS` tur (`RelationState.council_turn`). Religii, która przegrała, nikt nie wypowie wojny (`target_defeated`) ani nie zaproponuje dyplomacji; wyjść z istniejącej więzi można. Prestiż za wojnę i `record_war_result` liczy wyłącznie `WarManager._end_war`; nowa droga zakończenia wojny musi przez nie przejść. Premia za pokój wynika z `RelationState.war_ended_turn` i `Religion.birth_turn` (`peace_turns`). `record_event` ma pola `amount` i `turn`; zdarzenia `war_prestige` z tury gracza przechodzą przez czyszczenie na początku `process_turn`, a od etapu 6b wszystkie rodzaje z `TurnManager.PLAYER_TURN_KINDS`. Etap 6b: `TurnManager._npc_diplomacy` działa od pierwszej tury. NPC najpierw wychodzi ze szkodliwych więzi (`AIManager.should_renounce_suzerainty`, `hostile_allies`), potem z szansą `AI_DIPLOMACY_CHANCE` wykonuje jedną akcję z `AIManager.choose_diplomatic_action` (patronat → sojusz → sobór → misjonarze). `AIManager` tylko wybiera; zakaz sprawdza bramka `*_block_reason`. Bramki zakładają relację pary, więc przegląd partnerów pyta najpierw `DiplomacyManager.find_relation`. W turze rozstania w patronacie albo zerwania sojuszu para nie jest dla siebie partnerem (`diplomatic_partners`; `RelationState.vassalage_ended_turn`, `alliance_ended_turn`), a `choose_patron` pomija też religię, z którą napięcie wynosi co najmniej `AI_DIPLOMACY_TENSION`. `VictoryManager._turns_to_defeat` liczy porażkę przez wasalstwo tylko graczowi. Oś soboru NPC wybiera `choose_council_axis`, nigdy wbrew frakcjom zwołującego. Umowy wymagające zgody idą przez `ProposalManager.submit`: między NPC od razu, do gracza przez `GameState.pending_proposals` i okienko. Do gracza trafia najwyżej jedna propozycja na `INTERVAL_TURNS` tur, licząc wszystkie NPC razem; religia, której odmówił, czeka 2 × `INTERVAL_TURNS` tur od swojej propozycji; między NPC limitu nie ma. Wygaśnięcie to nie odmowa. Nowe pole `GameState` musi czyścić `reset()`. `process_turn` na początku opróżnia tylko propozycje ważne do End Turn (`pending_peace_offers`, `pending_condemnations`, `pending_proposals`, od etapu 7b także `pending_coalition_invites`), nigdy terminów (`next_proposal_turn`, `proposal_refused_until`, `coalition_invite_after`); `pending_ideas` wygasają według `expires_turn`, a `pending_defeat_events` czekają na rozstrzygnięcie. Każdy koniec patronatu musi przejść przez `DiplomacyManager.end_vassalage` (przerwa `VASSALAGE_REPEAT_TURNS` tur dla pary). Religia z patronem nie przyjmuje wasali. Limit misjonarzy liczy wymiany według `MissionaryMission.initiator_id`. Wasali do zwycięstwa liczy `VictoryManager._vassal_count` (bez pokonanych). Nowe zdarzenie w podsumowaniu wymaga tekstu w `TurnSummary._text_from_player` i `_text_to_player`; jeśli powstaje w turze gracza, także wpisu w `PLAYER_TURN_KINDS` (inaczej zniknie przy czyszczeniu); jeśli ma być widoczne między NPC, wpisu w `WORLD_KINDS` i tekstu w `_world_text`. Test z całymi turami, który bada więzi albo zaufanie, wyłącza inicjatywę NPC przez `set_ai_override` (wzór: `NoDiplomacyAI` w `test_diplomacy_manager.gd`). Etap 7a: w wojnie uderzają obie strony przez jedną bramkę `WarManager.attack_block_reason(war, striker_id, province_id, state)`; `War.last_strike_turn` i `resting_until` są osobne dla każdej strony, a stanu `OCCUPYING` nie ma. Zdobycze napastnika są w `contested_provinces`, obrońcy w `counter_provinces`; czytaj je przez `provinces_occupied_by` i `occupier_id`, bo surowe listy mogą być nieaktualne. Okupuje najwyżej jedna strona: wynika to z powodu `own_land_first` i z `drop_lost_occupations` przed każdym uderzeniem, więc nowa droga zajęcia prowincji musi przejść przez `attack_province`. O pokoju, nagrodzie i `homeland_secured` decyduje to, kto okupuje albo anektował (`taker_id`), nie `attacker_id` (bez aneksji nadal liczą się role); w `_npc_offer_peace` okupant proponuje pierwszy. `battles_won` i `battles_lost` to bitwy wygrane przez napastnika i przez obrońcę, bez względu na to, kto uderzał. W zdarzeniach `occupied`, `recaptured` i `annexed` `from_id` traci, a `to_id` zyskuje. Test z całymi turami, który nie bada bitew, wyłącza je przez `should_attack_in_war` w podstawionym `AIManager`. Test podwójnego kliknięcia używa `tests/ui/input_guard.gd`, a blokadę w UI ustawia się przed sygnałem i ponownie po odświeżeniu. Etap 7b: szansę bitwy liczy tylko `WarManager.win_chance`, razem ze wsparciem (`SupportManager.support_strength`); nie licz jej z samego `compute_army_strength`. Kto komu pomaga, zapisuje `War` (`ally_supporters` zawsze po stronie obrońcy, `coalition_supporters` członek → strona); czytaj przez `SupportManager.supporters`. Sojusznik pomaga tylko na własnej ziemi obrońcy, koalicja wszędzie. Każda nowa droga wypowiedzenia wojny musi przejść przez `declare_war` (wzywa sojuszników i koalicję), zakończenia przez `_end_war`, zerwania sojuszu przez `break_alliance`, a wyjścia z koalicji przez `CoalitionManager.leave` albo `on_defeat`; tam kończy się wsparcie i znikają wezwania. Wspierający nie jest stroną wojny (`War.has_side`), dostaje +1 zmęczenia na turę za każdą wspieraną wojnę zamiast odpoczywać i odpada przy `SupportManager.WEARINESS_LIMIT` (60; to nie `is_exhausted`, czyli 81). `SupportManager.forecast` tworzy tymczasową `War` do oceny przed wypowiedzeniem: nigdy nie dodawaj jej do `active_wars`. Twórz ją osobno dla każdego casus belli, bo odejmuje jego koszt (`War.unpaid_prestige`, zero w prawdziwej wojnie); premia `CB_BONUS` mnoży siłę wszystkich stron, więc szansy nie zmienia. Casus belli NPC wybiera tylko `AIManager.choose_casus_belli`, wspólnie dla oceny szansy i wypowiedzenia. Zgody NPC (`accepts_support_call`, `accepts_coalition`) nie mogą losować, bo UI pokazuje je z góry. Koalicja ma jedną bramkę `CoalitionManager.block_reason`; na jeden cel przypada najwyżej jedna koalicja, a cel nigdy nie jest członkiem; nic nie powstaje samo. Powód daje `reason` (wojna zaczepna, `Religion.offensive_annexation_turn` przez `ANNEXATION_MEMORY_TURNS` tur razem z turą aneksji, `condemned_until`). Zmęczony zwołuje tylko przeciw religii, z którą sam walczy (`tired`), a zmęczonego członka, który sam walczy z celem, nikt nie wzywa z tytułu koalicji do wojen innych członków. Nowa koalicja i dołączenie do niej włączają pomoc tylko w wojnach z jej celem (`start_coalition_support`). Skutki odmowy, wyjścia i zerwania sojuszu dla UI liczą `SupportManager.lost_support` (wojny, w których religia przestanie pomagać), `lost_helpers` (kto przestanie pomagać jej) i `dropped_calls` (które inne wezwania znikną). W `ActionPanel` `OK` okienka potwierdzenia jest nieaktywne przez `ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC` (400 ms) po otwarciu, a po potwierdzeniu panel przez tyle samo nie przyjmuje kliknięć; test, który potem klika dalej, wywołuje `InputGuard.expire`. Kod `opposed` nie pozwala na sojusz ani patronat, gdy jedna z religii wspiera wroga drugiej w wojnie albo należy do koalicji przeciw niej. `pending_support_calls` bez odpowiedzi przy End Turn to odmowa, `pending_coalition_invites` nie; ważność przed pokazaniem sprawdzają `is_call_valid` i `is_invite_valid`. Zaproszenie wygasa razem z powodem koalicji, także gdy ona już działa. Jeśli w międzyczasie zwołał ją ktoś inny, zostaje ważne, o ile zapraszający do niej należy. Klęska którejkolwiek strony wojny usuwa wezwanie bez kary. Religia pokonana zawiera tylko biały pokój i nie bierze ziemi: czytaj `WarManager.claimable_provinces`, nie `provinces_occupied_by`, gdy chodzi o aneksję. Zdarzenie o trzech religiach używa pola `third_id` i potrzebuje też tekstu w `TurnSummary._text_with_player`. Zdarzenia z `VictoryManager.check` należą do zakończonej tury: `check` działa po `advance_turn()`, więc `process_turn` cofa im `turn` o 1; nowe zdarzenie zapisane po `advance_turn()` poza `check` też tego wymaga, inaczej rodzaj z `PLAYER_TURN_KINDS` wróci w następnym podsumowaniu. Test z całymi turami, w którym NPC ma wypowiedzieć wojnę, musi dać mu szansę co najmniej `AI_WAR_MIN_WIN_CHANCE`. Etap 8a: stałe cechy religii (`Religion.trait_id`) liczy wyłącznie `TraitManager`; reguły w innych managerach pytają go o premię albo mnożnik, a nie o identyfikator religii, więc prognozy (`win_chance`, `next_tension`, `preview_shift`, `mission_limit`, `pressure_per_turn`) uwzględniają cechy same. Tekst w UI nie może cytować samej stałej, którą zmienia cecha: limit misji to `mission_limit`, presja kaznodziejów `pressure_per_turn`, premia patrona `vassal_prestige`. Wzrost napięcia co turę liczy tylko `tension_step(religion, …)`; jednorazowych skoków (`Faction.add_tension`, np. po soborze) Cezaropapizm nie zmniejsza. Osłabienie z „Ziemi i Krwi” dotyczy uderzającego (`strike_factor` w `win_chance`), nigdy właściciela, który odbija swoją ziemię. Religia ze schizmy nie ma cechy. Nazwa i opis są w `UIConstants.TRAIT_INFO`, stan cechy gracza w `TraitTexts.status`; nowa cecha wymaga wpisu w `TRAIT_INFO`, a cecha z warunkiem albo licznikiem także gałęzi w `TraitTexts.status` (bez niej karta pokaże fałszywe „Działa zawsze.”). `test_random_games.gd` rozgrywa całe partie z losowym graczem każdą religią na trzech ziarnach i pilnuje reguł wsparcia i koalicji; gdy po zmianie liczb padnie asercja „w żadnej partii nie było…”, dobierz inne ziarna albo dodaj kolejne, nie usuwaj jej. Etap 8b: własną akcję religii (`Religion.action_id`; religia ze schizmy jej nie ma) wykonuje tylko `OwnActionManager.use`, wspólnie dla gracza i NPC; bramką jest `block_reason(state, religion, target_id)`, a koszty i przerwy są w `COSTS` i `COOLDOWNS`. Wyjątek: Sobór cesarski idzie przez `DoctrineManager.perform` z `ACTION_IMPERIAL_COUNCIL`, bo zajmuje akcję doktrynalną tury; jego bramką jest `DoctrineManager.block_reason`. `action_ready_turn`, `army_bonus_until` i `Province.protected_until` to granice wyłączne. Każda nowa droga dodawania presji musi pominąć prowincję z `is_protected`. Siła armii zależy od prestiżu, więc koszt Wezwania Ummy oddaje jej `army_prestige`, dopóki działa premia. Misja Ojca Pustyni (`PreacherMission.is_desert_father`) nie liczy się do limitu misji. NPC działają na początku `process_turn` (`_npc_use_own_actions`), żeby premie trwały u nich tyle co u gracza; powód i cel wybiera `AIManager.choose_own_action`, los `should_use_own_action`. Test z całymi turami, który bada zaufanie, współpracę, presję, prestiż, napięcie frakcji, osie albo bitwy NPC, wyłącza akcje przez `should_use_own_action`. Nowa akcja wymaga `action_id` w `data/religions_historical.json`, wpisów w `COSTS`, `COOLDOWNS` i `UIConstants.ACTION_INFO`, gałęzi w `OwnActionManager.block_reason` i `use` (bez nich `use` pobiera koszt i nic nie robi) oraz w `AIManager.choose_own_action` (bez niej NPC używa akcji bez powodu), tekstów powodów w `OwnActionTexts.BLOCK_TEXTS` i gałęzi w `_ready_text`. Akcja bez celu z własnym powodem blokady trafia też do listy w `OwnActionTexts.status`. Akcja z celem wymaga wpisu w `OwnActionCard.TARGET_TABS` i przycisku w docelowej zakładce. Akcja zaczepna wobec innej religii musi w `_npc_use_own_actions` respektować `_is_held_back` i `_only_target` (dziś robi to tylko Ojciec Pustyni). Karta wyboru religii ledwie mieści się w oknie 1280x720, więc dłuższy opis cechy albo akcji może ją przepełnić (pilnuje tego `test_every_card_fits_in_the_smallest_window`).
````

- [ ] **Step 5: TEST.** Oczekiwane: 106 skryptów, 1678 testów, wszystkie przechodzą.

- [ ] **Step 6: Commit** (tylko `CLAUDE.md`): `docs: mapa w tle i okna w CLAUDE.md`
