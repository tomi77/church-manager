# Mapa

Przeczytaj przed zmianą w `scripts/ui/map/`, `data/map_geometry.json`, `tools/map/` albo na ekranie wyboru religii.

- **Map rendering** (`scripts/ui/map/`, spec 24): `MapCanvas` to wspólna podstawa map: widok, mysz, klawisze i warstwy podzielone na obszary (area).
- `MapCanvas` to klasa abstrakcyjna: podklasa musi mieć `refresh`, `area_ids`, `polygons`, `inset`, `area_at`, `_area_name`, `_select` i `_focus_box`, a resztę (np. `owner_of`) nadpisuje w razie potrzeby.
- Dziedziczą z niej `MapView` (gra, obszar = prowincja) i `ReligionMap` (wybór religii, obszar = połączone ziemie religii z `MapGeometry.join`); scena `ReligionMap.tscn` dziedziczy po `MapView.tscn`.
- Warstwy od dołu: `ground` → `fill` → `hover` → `water` → `marks` → `alert` → `coast` → symbole terenu z `MapSymbols` (MultiMesh, zestaw `far` i `near`) → papier → ludziki `MapPeopleLayer` → miasta `ProvinceNode` (w `ReligionMap` nazwy religii); `ground`, `water` i `coast` to `MapTerrainLayer`, a `fill`, `hover`, `marks` i `alert` to `MapProvinceLayer`.
- Zmiana najechania odświeża tylko `%Hover`, bo pełne rysowanie `fill` kosztuje ok. 11 ms.
- Mapa tylko odczytuje stan: `refresh()` zmienia kolory i oznaczenia, a nie widok (`zoom`, `_offset`).
- Wyjątki: nietknięty widok startowy (`at_home`) ustawia się od nowa, gdy urośnie `covered_left`, a gdy `covered_left` zmaleje, pas po liście zostaje (`_left_slack`), dopóki gracz sam nie zsunie mapy. Drugi to zmiana wysokości ostrzeżeń: gdy urosną, setter `alerts_height` zsuwa zasłonięte wybrane miasto pod nie (`_uncover_selected`, tylko przy otwartym panelu prowincji), a gdy zmaleją, `_apply_view` cofa zbędne wysunięcie mapy.
- Zakres przejścia symboli `MapCanvas.NEAR_SYMBOLS_FROM`–`NEAR_SYMBOLS_FULL` jest dobrany do układu 1280x720 i zależy od wysokości górnego paska; pilnuje go `test_wheel_and_buttons_never_stop_between_symbol_sets`.
- Kształty daje `MapGeometry.shared()` z `data/map_geometry.json`; tego pliku nie edytuj ręcznie, robi go `tools/map/generate_map_geometry.gd` z danych Natural Earth (polecenie w nagłówku skryptu). **Prowincje stykają się na mapie wtedy i tylko wtedy, gdy sąsiadują w `provinces_historical.json`;** wyjątkiem są dwa szlaki morskie.
- Zgodności styku z sąsiedztwem pilnuje `test_map_geometry.gd`, więc zmiana sąsiedztwa albo nowa prowincja wymaga punktów w `SEEDS` generatora i nowego pliku.
- `position` w JSON-ie nie służy już mapie.
- Mysz obsługuje `MapCanvas` (przycisk miasta albo nazwy ją przepuszcza i służy klawiaturze); gdy wybrany obszar nie mieści się obok panelu, `reveal` po kliknięciu pilnuje tylko klikniętego miejsca, a z klawiatury ustawia obszar na środku.
- Kolory ziem bierz z `UIConstants.map_color`, nie z `religion_color`.
- Panel prowincji leży nad mapą w `MapTab`; otwiera go `open_province(id)`, zamyka `close_panel()`, a po otwarciu jego przyciski czekają `LAYOUT_SHIFT_GUARD_MSEC` (test, który klika od razu, woła `InputGuard.expire`).
- Ludziki (spec 24b): `MapScenes.build(state)` zamienia stan gry na listę `MapScene` (same dane, bez losowania, więc odświeżenie nikogo nie przestawia), miejsca wylicza raz `MapSpots`, a `MapPeopleLayer` rysuje je siatkami z `MapFigures`.
- Pozycja zależy tylko od scenki i `time`.
- Wymiana posłów to w silniku dwie misje, a na mapie jedna scenka `missionary`: poselstwo inicjatora ze skrzynią darów, bez poświaty, laski i kaptura, które ma tylko `preacher`. Warstwa pamięta trwające poselstwa (`_envoys`): ruszają, gdy się pojawią, są w gościnie do końca wymiany i same wracają, a odprawione (`refused`, z `RelationState.envoy_outcome`) zawracają ze skrzynią. Idą z miasta do miasta i stają obok niego (`_beside_town`, kilka naraz według `slot`).
- Pomoc przy kataklizmie (spec 23, etap 9f) to scenka `aid` z `Province.aided_by`: grupka idzie tą samą drogą co poselstwo (`MapScene.is_travelling`), stoi przy mieście do końca kataklizmu i znika, nigdy nie wraca. Przycisk pomocy jest w `DisasterSection` u obcych.
- Nowy rodzaj scenki wymaga `_draw_<rodzaj>` i wpisu w `HIT`, a pokojowy także w `MapScene.PEACE_KINDS` i `MapScenes.PEACE_BY_TERRAIN`/`PEACE_TEXTS`.
- Ruch działa tylko na widocznej mapie i przy włączonym `MapPeopleLayer.animated` (statyczne; test, który je zmienia, przywraca `true`).
- Warstwa ma ustawiony `canvas_item_set_custom_rect`; bez niego silnik z bliska nie rysuje niczego.
- `MapSpots` pamięta miejsca i suche punkty granic z oceną, ilu walczących stanie na swojej ziemi (`footing`; ta sama ocena wybiera strony bitwy), `land()` zwraca zapamiętaną tablicę, więc jej nie zmieniaj; `peace_alpha` przerysowuje warstwę także bez zmiany wartości, bo od tego zależy przesuwanie mapy przy wyłączonych animacjach.
- Ekran wyboru religii (spec 24c): `StartMenu` pokazuje `ReligionMap` na własnym, tymczasowym stanie (`_preview`) i kartę `ReligionCard`; autoload `GameState` wypełnia dopiero `_start_game`.
- Nowa religia w grze wymaga koloru w `UIConstants.MAP_COLORS`, miejsca nazwy w `ReligionMap.NAME_AT`, wpisu w `VictoryManager.UNIQUE_VICTORIES`, opisu w `victory_rule` i nazwy w `GameOverDialog.REASON_LABELS`. **Note:** `ProvinceNode` extends `Control` (not Node2D) so it nests cleanly inside MapView's Control hierarchy — putting Controls inside Node2D breaks input routing.
- Kultura pogan (spec 23, etap 9e): `CultureSection` w panelu prowincji pokazuje u obcych postęp kultury gracza, a u siebie przycisk święta; liczby bierze z `CultureManager`, teksty z `CultureTexts`. Trwające święto to scenka `feast` (ludzie przy ognisku) z `MapScenes._add_feasts`, widoczna dla wszystkich religii.
