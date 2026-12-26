# Etap 6a: zgoda NPC, koszt dyplomacji i prestiż za wojnę — plan wdrożenia

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Gracz widzi przed kliknięciem, czy NPC zgodzi się na sojusz, sobór albo wasalstwo i czego brakuje; wojna i długi pokój dają prestiż, a religii, która przegrała, nikt już nie zaczepia.

**Architecture:** Każda akcja dyplomatyczna ma w bezstanowym `DiplomacyManager` jedną bramkę `*_block_reason` zwracającą kod powodu (`""` = wolno), wspólną dla gracza, NPC i UI. Bramka sprawdza najpierw warunki twarde, a zgodę tylko wtedy, gdy o drugiej stronie nie decyduje gracz (`WarManager.player_decides`); kody zgody mają przedrostek `npc_`. Prestiż za wojnę przyznaje wyłącznie `WarManager._end_war`, przez które przechodzi każdy koniec wojny. Teksty powodów trzyma nowa klasa `DiplomacyTexts`.

**Tech Stack:** Godot 4.8, GDScript 2.0, GUT.

**Spec:** `docs/superpowers/specs/23-playable-core-design.md`, „Etap 6”, podsekcje „6a” oraz „Testy i sprawdzenie”.

## Rozstrzygnięcia i pytania

### Do decyzji użytkownika

Plan działa bez odpowiedzi: przyjęte rozwiązanie jest w kodzie. Zmiana każdego punktu to jedna funkcja albo stała.

1. **Wielkość przesunięcia w soborze.** Spec: „o 3–8 punktów, każda najwyżej o połowę różnicy”, a gracz „wybiera oś”; nie mówi, kto ustala wielkość. Przyjęte: zawsze najwięcej, ile wolno, czyli połowa różnicy, najwyżej 8 (różnica 6 → 3, 16 i więcej → 8). Alternatywa: gracz wybiera wielkość w tych granicach.
2. **Pokój od startu gry.** Spec: „po 10 kolejnych turach bez wojny +2 na turę”. Przyjęte: początek gry liczy się jak początek pokoju, więc od tury 11 premię dostaje każdy, kto nie walczy, także bierny gracz. W pomiarze średni prestiż NPC na końcu partii rośnie z 255 do 338. Alternatywa: premia dopiero po pierwszej zakończonej wojnie.
3. **Klęska obrońcy ze zmęczenia, gdy atakujący niczego nie okupuje.** Spec jej nie wymienia. Przyjęte: nikt nic nie dostaje i nie traci. Atakujący ma wtedy zapisaną wygraną wojnę (`homeland_secured`), ale bez aneksji nie ma premii +20.

### Przyjęte, gdy spec milczy albo jest nieścisły

4. **Kontakt na starcie ma 11 z 21 par, nie 10.** Spec podaje 8 par z granicą i pary islam–wschodnie oraz arabskie–zoroastryzm przez jedną prowincję. W grafie islam graniczy z Bizancjum (`mezopotamia`–`lewant`), więc par z granicą jest 9, a przez jedną prowincję łączą się islam–Koptowie (`mezopotamia`–`lewant`–`egipt`) i Religie Arabskie–Zoroastryzm. Zdanie o Zachodzie i Słowianach jest prawdziwe. Reguła się nie zmienia; spec poprawia Task 10.
5. **Sojusz nie ma osobnej zgody NPC.** Wszystkie jego warunki dotyczą pary, więc obowiązują obie strony, także gdy proponuje NPC, a odpowiada gracz (6b).
6. **Bramka podaje jeden, pierwszy powód.** Przy sojuszu tekst wymienia wszystkie trzy drogi z obecnymi wartościami. Prestiż jest zawsze ostatni, więc jego brak widać dopiero, gdy reszta się zgadza.
7. **Napięcie powyżej 85 blokuje sobór tylko wtedy, gdy odpowiada gracz.** NPC odmawia już od 50, a graczowi zostaje dotychczasowa twarda granica.
8. **Sobór „raz na 10 tur”:** po soborze w turze T następny od T+10, jak przy interdykcie. Termin trzyma nowe pole `RelationState.council_turn`, jedno na parę.
9. **Zaokrąglenie kosztu:** jedno, na końcu: `round(baza × 0,8 × 1,5)`. Sojusz 20 → 16 / 24 / 30, sobór 30 → 24 / 36 / 45, misjonarze 10 → 8 / 12 / 15 (Hierarchia / obie poprawki / brak kontaktu).
10. **Nagroda +15 nie opłaca soboru.** Zwołujący musi mieć cały koszt, zanim sobór się zacznie.
11. **Klient NPC jest „zagrożony” także wtedy, gdy sam zaczął wojnę.** Spec mówi tylko „toczy z nim wojnę”. Religia, która przegrała, nikomu nie zagraża i nie jest wspólnym wrogiem.
12. **Pętla patronatu** jest sprawdzana przez cały łańcuch: A nie podda się B, jeśli B podlega A choćby pośrednio.
13. **Misjonarze podczas wojny** pozostają dozwoleni (napięcie do 85), bo spec tego nie zmienia.
14. **Religie, które przegrały:** zablokowane jest wypowiedzenie wojny, sojusz, sobór, misjonarze, wasalstwo, sobór wasalski i interdykt (ten był już wcześniej). Dozwolone zostaje wychodzenie z istniejących więzi (zerwanie sojuszu, wypowiedzenie i zwolnienie) oraz dokończenie trwającej wojny. Kaznodzieje nie są dyplomacją i się nie zmieniają.
15. **Utrata prowincji** oznacza aneksję w traktacie. Prowincje nawrócone w trakcie wojny się nie liczą.
16. **Prestiż z pokoju zawartego w turze gracza** trafia do najbliższego podsumowania. `process_turn` czyści zdarzenia na początku, więc zdarzenie ma teraz numer tury i świeże `war_prestige` przechodzi przez czyszczenie. Pozostałe zdarzenia znikają jak dotąd.
17. **Podsumowanie pokazuje tylko zmianę prestiżu gracza**, z faktyczną kwotą (przy 4 punktach prestiżu strata wynosi −4). Premii pokojowej nie pokazuje, bo powtarzałaby się co turę.
18. **Przycisk `Wasal: klient` jest widoczny także dla silniejszego gracza.** Dotąd znikał, gdy gracz miał co najmniej 1,5 raza więcej prestiżu niż partner: to heurystyka UI ze specu 09, sek. 7 („gdy gracz silniejszy”), a silnik nigdy jej nie sprawdzał. Kłóci się z regułą 6a „gracz sam decyduje o sobie”, więc Task 8 ją usuwa. Oba przyciski wasalstwa pozostają ukryte, gdy gracz ma już patrona albo partner jest jego wasalem. Zostać wasalem i tak wtedy nie może (`has_patron`, `loop`). Bramka pozwoliłaby natomiast graczowi z patronem przyjąć własnego wasala; UI nadal tego nie oferuje, jak dotąd.
19. **Pierwsza premia pokojowa przychodzi w 11. turze pokoju**, po 10 pełnych turach bez wojny. Wojna zakończona w turze 20 → pierwsza premia w rozliczeniu tury 31. Religia ze schizmy w turze 25 → 36. Start gry → 11.
20. **Premia +20 za wygraną obronę ma dokładnie te same zasady co `homeland_secured`.** Liczy się tylko wynik tej wojny. Dostaje ją więc także obrońca, który w jej trakcie przegrał grę albo stracił prowincje inaczej niż w jej traktacie (inna wojna, schizma, nawrócenie).
21. **Powód blokady soboru wasalskiego i interdyktu** stoi w `%TermsLabel`, jak przy pozostałych akcjach. Panel jest przewijany, a test szerokości 1280 z tymi liniami przechodzi.
22. **Otwarty wybór soboru** (oba rodzaje) znika, gdy jego przycisk staje się nieaktywny albo ukryty, także po innej akcji z tego samego panelu. W pozostałych przypadkach zostaje, a prognoza osi się odświeża.

## Zasady

- Identyfikatory po angielsku, teksty UI, komentarze i commity po polsku z pełnymi znakami. Wcięcia tabulatorami. Węzły przez `%Name`. Sygnały przez `emit_signal("nazwa")`.
- Bloki `diff` są względem stanu po poprzednim zadaniu i pochodzą wprost z gita. Można je zapisać do pliku i nałożyć przez `git apply PLIK` albo wprowadzić ręcznie. „Nowy plik” to cała treść.
- Po dodaniu pliku `.gd` uruchom `godot --headless --path . --import` i commituj też jego `.uid`.
- Plik testów, który się nie parsuje, GUT po cichu pomija. Zawsze porównuj liczbę skryptów i testów.
- **Szybka komenda testów (`TEST`)** jest w Tasku 0. Nigdy dwóch przebiegów naraz: logi są wspólne. Pojedynczy plik: `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gtest=res://tests/engine/PLIK.gd -gexit`.
- **Liczby są ZMIERZONE** na prototypie (kopia repo), pełną suitą po każdym zadaniu:

| Po zadaniu | Skrypty | Testy |
|---|---|---|
| start (`bf2a7ae`) | 81 | 1220 |
| 1 | 81 | 1224 (+4) |
| 2 | 82 | 1231 (+7) |
| 3 | 82 | 1235 (+4) |
| 4 | 83 | 1241 (+6) |
| 5 | 83 | 1248 (+7) |
| 6 | 83 | 1244 (+6, −10) |
| 7 | 83 | 1246 (+2) |
| 8 | 84 | 1253 (+7) |
| 9 | 84 | 1258 (+5) |

- `tests/engine/test_full_game.gd` ma przechodzić **bez zmian**. Jeśli bierna partia kończy się przed turą 40, zatrzymaj się i zgłoś; nie zmieniaj progów.
- Nigdy `git add -A`; pliki dodawaj po nazwie. `cmux-assets/` zostaje poza repo. Bez push.
- Każdy commit kończy się, po pustej linii, linią `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`.
- Poza zakresem: inicjatywa NPC i propozycje dla gracza (6b), sojusze obronne i kontratak (7), cechy religii (8), strojenie (9).

### Co sprawdził prototyp, a czego nie

Sprawdzone na kopii repo (`/tmp/s6a-proto`):
- cały kod z Tasków 1–9: pełna suita zielona po każdym zadaniu, z liczbami z tabeli;
- testy każdego zadania na kodzie sprzed niego: nie przechodzą z powodów podanych w krokach „FAIL”;
- 70 biernych partii przed i po (wyniki w Tasku 10): najwcześniejszy koniec w turze 48, tak samo jak przed zmianami;
- skrypt okna z Tasku 10, ale tylko z `--headless`: wszystkie asercje przeszły.

Niesprawdzone:
- prawdziwe okno 1280x720: brak zrzutów i oceny wyglądu (w trybie `--headless` okno miało wysokość 1280, więc wynik „w oknie” nic nie mówi o wysokości 720);
- użycie bramek przez NPC w rozgrywce. Testy wołają je z NPC po obu stronach, ale kod, który to robi w turze, powstanie w 6b;
- wpływ na balans, gdy gracz aktywnie prowadzi dyplomację.

## Stan silnika, na którym opiera się plan (sprawdzony w kodzie)

- **Drogi zakończenia wojny.** `_end_war` wołają tylko dwie funkcje, obie zaczynają od `if war.state == "ENDED": return`:

| Droga | Wywołanie |
|---|---|
| gracz proponuje, NPC się zgadza | `propose_peace` → `conclude_peace` |
| NPC proponuje NPC | `TurnManager._npc_offer_peace` → `propose_peace` → `conclude_peace` |
| gracz przyjmuje propozycję NPC | `answer_peace_offer` → `conclude_peace` |
| zmęczenie 90 | `TurnManager._process_active_wars` → `force_loss` |

  Aneksja nie jest osobną drogą: wykonuje ją `conclude_peace` albo `force_loss`, zanim zawoła `_end_war`. Dlatego nagrody i `record_war_result` trafiają do `_end_war` i liczą się raz.
- **Dziesięć tur pokoju** nie wymaga nowego pola. `RelationState.war_ended_turn` zapisuje każdy koniec wojny, więc ostatnia wojna religii to największa wartość z jej relacji; bez wojen liczy się `Religion.birth_turn` (0 na starcie, tura schizmy później).
- **Miejsce w `process_turn`:** zaraz po `_decay_war_weariness`, przed `_process_active_wars`, tak samo jak odpoczynek od wojny. Tura, w której wojna się kończy, jest jeszcze turą wojny. Po wojnie zakończonej w turze E pierwsza premia przychodzi w rozliczeniu E+11.
- `send_missionaries` tworzy dwie symetryczne misje, więc liczba wymian religii to liczba misji z jej `source_id`.
- `declare_alliance` nie sprawdzało dotąd wojny, porażki ani trwającego sojuszu, a `recognize_suzerainty` pętli patronatu.
- `ActionPanel` powtarzał progi w parach `_X_available` / `_X_tooltip`. Task 8 je usuwa.

### Istniejące testy do zmiany

Nowa treść jest w blokach podanego zadania.

| Test | Dlaczego | Zadanie |
|---|---|---|
| `test_turn_events.gd::test_wars_provinces_and_schisms_are_recorded` | dochodzą dwa zdarzenia `war_prestige` | 2 |
| `test_diplomacy_manager.gd::test_declare_alliance_success_high_trust` | bez kontaktu sojusz kosztuje 30 | 4 |
| `test_world_tab_integration.gd::test_full_loop_alliance` | koszt 24 zamiast 20 | 4 |
| `test_diplomacy_manager.gd::test_recognize_suzerainty_success`, `test_integration_vassalage_lifecycle` | klient NPC musi być zagrożony | 5 |
| `test_diplomacy_manager.gd::test_suzerainty_plus_drift_unlocks_partial_economy` | klientem zostaje gracz; wcześniejsza dominacja na sztucznej mapie kończyła partię, a bramka odmawia po końcu gry | 5 |
| `test_interdicts.gd::_trusting_pair` (test `test_accepting_and_releasing_in_one_turn_pays_once`) | klient NPC wymaga przewagi patrona i zagrożenia | 5 |
| `test_diplomacy_manager.gd`: 10 testów `test_ecumenical_council_*` | nowa sygnatura i progi; zastępuje je 6 testów w `test_npc_consent.gd` | 6: usunięte |
| `test_ecumenical_council_hierarchia_discount`, `…_synkretyzm_trust_bonus`, `test_integration_council_missionaries_coalition_lifecycle` | nowa sygnatura, koszt i przesunięcie obu stron | 6 |
| `test_action_panel.gd::test_picker_execute_invokes_ecu_council` | koszt i nagroda (6), wybór samej osi (9) | 6, 9 |
| `test_diplomacy_manager.gd::test_send_missionaries_success`, `…_hierarchia_discount` | koszt bez kontaktu | 7 |
| `test_diplomacy_manager.gd::test_bootstrap_unlocks_missionaries_for_same_family` | bramka odmawia po końcu gry (jak wyżej) | 7 |
| `test_action_panel.gd::test_alliance_disabled_when_low_prestige` | prestiż jest teraz ostatnim powodem | 8 |
| `test_action_panel.gd::test_picker_and_confirmation_do_nothing_after_the_game_closes` | nowy wybór osi | 9 |
| `test_world_tab_integration.gd::test_action_panel_stays_inside_1280_in_every_bond` | dochodzi przypadek otwartego wyboru osi | 9 |

## Chunk 1: punkt odniesienia, przegrane religie i prestiż za wojnę

### Task 0: testy i pomiar „przed” (bez commitu)

- [ ] **Step 1:** Upewnij się, że jesteś na gałęzi `spec-23-stage-6a`, a `git status --short` pokazuje najwyżej `cmux-assets/` i ten plan.
- [ ] **Step 2: `TEST`.** Raz: `mkdir -p /tmp/s6a-gut`. Potem, dosłownie, jako jedno polecenie z katalogu repo (`timeout: 200000`); własny skrypt `.sh` jest zablokowany:

```
rm -f /tmp/s6a-gut/*.log; find tests/ui -name 'test_*.gd' | sort | sed 's|^|res://|' > /tmp/s6a-gut/ui.txt; g() { godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gexit "$1" > /tmp/s6a-gut/$2.log 2>&1; echo "$2 exit $?"; }; (g -gdir=res://tests/engine engine & g "-gtest=$(awk 'NR%5==0' /tmp/s6a-gut/ui.txt | paste -sd, -)" ui0 & g "-gtest=$(awk 'NR%5==1' /tmp/s6a-gut/ui.txt | paste -sd, -)" ui1 & g "-gtest=$(awk 'NR%5==2' /tmp/s6a-gut/ui.txt | paste -sd, -)" ui2 & g "-gtest=$(awk 'NR%5==3' /tmp/s6a-gut/ui.txt | paste -sd, -)" ui3 & g "-gtest=$(awk 'NR%5==4' /tmp/s6a-gut/ui.txt | paste -sd, -)" ui4 & wait); grep -hE 'Failing Tests|\[Failed\]|SCRIPT ERROR|Parse Error' /tmp/s6a-gut/*.log; cat /tmp/s6a-gut/*.log | awk '/^Scripts/{s+=$2} /^Tests/{t+=$2} /^Passing Tests/{p+=$3} END{print "SUMA skrypty",s,"testy",t,"przechodzi",p}'
```

  PASS = sześć razy `exit 0`, brak linii o błędach, `przechodzi` równe `testy`, liczby jak w tabeli. Oczekiwane teraz: 81 / 1220.
- [ ] **Step 3: skrypt pomiaru.** Zapisz jako `/tmp/s6a-measure.gd`:

```gdscript
extends SceneTree

# Bierne partie: gracz nic nie robi. Działa na kodzie sprzed etapu 6a i po nim.
const PLAYABLE: Array[String] = ["islam", "western_christianity", "eastern_christianity",
	"zoroastrianism", "coptic_christianity", "arabian_paganism", "slavic_paganism"]
const SEEDS := 10

func _initialize() -> void:
	# Po „--” można podać religie; ziarno jest osobne na partię, więc podział nie zmienia wyników.
	var chosen := OS.get_cmdline_user_args()
	for player_id: String in PLAYABLE:
		if chosen.is_empty() or player_id in chosen:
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
	var rows := {"wojny": [], "zakończone wojny": [], "interdykty": [], "koalicje": [],
		"prestiż za wojny (suma dodatnich)": [], "prestiż za wojny (suma ujemnych)": [],
		"średni prestiż NPC na końcu": []}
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
		var seen_wars := {}
		var seen_coalitions := {}
		while not gs.is_game_over() and player.defeated_at_turn == -1 and gs.current_turn <= 200:
			tm.process_turn(gs)
			for event: Dictionary in gs.turn_events:
				var amount: int = event.get("amount", 0)	# pole od etapu 6a
				match event["kind"]:
					"interdict": counts["interdykty"] += 1
					"war_ended": counts["zakończone wojny"] += 1
					"war_prestige":
						counts["prestiż za wojny (suma %s)" % ("dodatnich" if amount > 0 else "ujemnych")] += amount
			for war: War in gs.active_wars:
				if not seen_wars.has(war):
					seen_wars[war] = true
					counts["wojny"] += 1
			for coalition: Coalition in gs.active_coalitions:
				if not seen_coalitions.has(coalition):
					seen_coalitions[coalition] = true
					counts["koalicje"] += 1
		var total := 0
		var alive := 0
		for religion: Religion in gs.all_religions():
			if religion.id != player_id and religion.defeated_at_turn == -1:
				total += religion.prestige
				alive += 1
		counts["średni prestiż NPC na końcu"] = total / maxi(alive, 1)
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

- [ ] **Step 4: pomiar.** Raz: `mkdir -p /tmp/s6a-before /tmp/s6a-after`. Potem jako jedno polecenie z katalogu repo:

```
(godot --headless --path . -s /tmp/s6a-measure.gd -- islam western_christianity > /tmp/s6a-before/1.log 2>&1 & godot --headless --path . -s /tmp/s6a-measure.gd -- eastern_christianity zoroastrianism > /tmp/s6a-before/2.log 2>&1 & godot --headless --path . -s /tmp/s6a-measure.gd -- coptic_christianity arabian_paganism > /tmp/s6a-before/3.log 2>&1 & godot --headless --path . -s /tmp/s6a-measure.gd -- slavic_paganism > /tmp/s6a-before/4.log 2>&1 & wait); cat /tmp/s6a-before/*.log
```

  Oczekiwane: 7 bloków po 10 partii, brak `SCRIPT ERROR`, wyniki jak w kolumnie „przed” w Tasku 10. Wiersze o prestiżu za wojny są zerowe.

### Task 1: wojna z religią, która przegrała

**Files:** Modify `scripts/engine/WarManager.gd`, `scripts/ui/UIConstants.gd`, `scripts/ui/map/ProvinceActions.gd`, `scripts/ui/world/ActionPanel.gd`; Test `tests/engine/test_war_declaration.gd`, `tests/ui/test_action_panel.gd`, `tests/ui/test_province_war_actions.gd`

Bramka `declare_block_reason` jest wspólna, więc jeden warunek zatrzymuje gracza, NPC i Rewanż. Ramka Rewanżu pokazuje wtedy sam powód, bez terminu.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/engine/test_war_declaration.gd b/tests/engine/test_war_declaration.gd
index 26bd568..d4007ee 100644
--- a/tests/engine/test_war_declaration.gd
+++ b/tests/engine/test_war_declaration.gd
@@ -53,6 +53,32 @@ func test_declare_refusal_reasons_cost_nothing() -> void:
 	gs.game_outcome = GameOutcome.new()
 	assert_eq(wm.declare_block_reason("slavic_paganism", "eastern_christianity", "border_dispute", gs), "game_over")
 
+func test_a_defeated_religion_cannot_be_attacked_by_anyone() -> void:
+	var gs := _state()
+	var wm := WarManager.new()
+	var slavs: Religion = gs.get_religion("slavic_paganism")
+	var east: Religion = gs.get_religion("eastern_christianity")
+	assert_eq(wm.declare_block_reason(slavs.id, east.id, "border_dispute", gs), "")
+	slavs.interdict_grievance_from_id = east.id
+	slavs.interdict_grievance_until = gs.current_turn + 5
+	east.defeated_at_turn = 1
+	for cb: String in ["border_dispute", "rewanz"]:
+		assert_eq(wm.declare_block_reason(slavs.id, east.id, cb, gs), "target_defeated", cb)
+		assert_null(wm.declare_war(slavs.id, east.id, cb, gs), cb)
+	assert_true(wm.declarable_casus_belli(slavs, east, gs).is_empty())
+	assert_eq(wm.declare_block_reason("islam", east.id, "border_dispute", gs), "target_defeated", "NPC")
+	assert_eq(slavs.interdict_grievance_from_id, east.id, "odmowa nie zużywa Rewanżu")
+
+# Trwającą wojnę z religią, która w międzyczasie przegrała, da się zakończyć pokojem.
+func test_a_war_with_a_defeated_religion_can_still_end() -> void:
+	var gs := _state()
+	var wm := WarManager.new()
+	var war := wm.declare_war("slavic_paganism", "eastern_christianity", "border_dispute", gs)
+	gs.get_religion("eastern_christianity").defeated_at_turn = 1
+	gs.get_religion("eastern_christianity").war_weariness = WarManager.ACCEPT_WHITE_PEACE_WEARINESS + 1.0
+	assert_true(wm.propose_peace(war, "slavic_paganism", {}, gs))
+	assert_eq(gs.active_wars.size(), 0)
+
 func test_second_war_between_the_same_pair_is_refused_both_ways() -> void:
 	var gs := _state()
 	var wm := WarManager.new()
diff --git a/tests/ui/test_action_panel.gd b/tests/ui/test_action_panel.gd
index 52455fb..4780e34 100644
--- a/tests/ui/test_action_panel.gd
+++ b/tests/ui/test_action_panel.gd
@@ -427,6 +427,16 @@ func test_blocked_rewanz_stays_visible_with_the_shared_reason():
 		assert_false(box.contains("dostępne do tury"), reason)
 		assert_eq(box.count("po turze 14"), 1, "termin podany raz: " + reason)
 
+func test_rewanz_against_a_defeated_religion_shows_only_the_reason():
+	var state := _grieved_state()
+	var west: Religion = state.get_religion("western_christianity")
+	west.defeated_at_turn = 5
+	var p := await _instance(state, west.id)
+	assert_true(p.get_node("%RewanzButton").disabled)
+	assert_eq(p.get_node("%RewanzButton").tooltip_text, UIConstants.TARGET_DEFEATED_TEXT)
+	assert_eq(p.get_node("%GrievanceLabel").text,
+		"⚠ Interdykt przeciw Tobie, autor: %s.\n%s" % [west.display_name, UIConstants.TARGET_DEFEATED_TEXT])
+
 func test_exhaustion_text_does_not_suggest_waiting():
 	var state := _grieved_state()
 	state.get_player_religion().war_weariness = 85.0
diff --git a/tests/ui/test_province_war_actions.gd b/tests/ui/test_province_war_actions.gd
index ff33372..e991bee 100644
--- a/tests/ui/test_province_war_actions.gd
+++ b/tests/ui/test_province_war_actions.gd
@@ -346,6 +346,13 @@ func test_mission_refusal_is_visible_text() -> void:
 	assert_true(actions.get_node("%MissionReasonLabel").visible)
 	assert_string_contains(actions.get_node("%MissionReasonLabel").text, "zaufanie")
 
+func test_war_on_a_defeated_religion_is_refused_with_a_reason() -> void:
+	var state := _state()
+	state.get_religion("eastern_christianity").defeated_at_turn = 1
+	var actions := await _select(await _shell(state), "tracja")
+	assert_true(actions.get_node("%WarButton").disabled)
+	assert_eq(actions.get_node("%WarReasonLabel").text, UIConstants.TARGET_DEFEATED_TEXT)
+
 func test_defeated_player_cannot_act() -> void:
 	var state := _state()
 	_open_mission(state)
```

- [ ] **Step 2:** Uruchom te trzy pliki — FAIL: `test_a_defeated_religion_cannot_be_attacked_by_anyone`, a oba pliki UI się nie parsują (brak `TARGET_DEFEATED_TEXT`). `test_a_war_with_a_defeated_religion_can_still_end` przechodzi od razu: pilnuje, żeby nowa blokada nie objęła pokoju.
- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/WarManager.gd b/scripts/engine/WarManager.gd
index 7370767..3c5e81e 100644
--- a/scripts/engine/WarManager.gd
+++ b/scripts/engine/WarManager.gd
@@ -144,7 +144,7 @@ func treaty_block_reason(attacker: Religion, defender: Religion, state: Node) ->
 func is_exhausted(religion: Religion) -> bool:
 	return religion.war_weariness + WEARINESS_PER_TURN * (MOBILIZATION_TURNS + 1) >= WEARINESS_FORCED_PEACE
 
-# "" = można wypowiedzieć; inaczej "invalid" | "game_over" | "at_war" | powód z treaty_block_reason
+# "" = można wypowiedzieć; inaczej "invalid" | "game_over" | "target_defeated" | "at_war" | powód z treaty_block_reason
 # | "attacker_exhausted" | "defender_exhausted" | "no_casus_belli" | "prestige".
 func declare_block_reason(attacker_id: String, defender_id: String, cb: String, state: Node) -> String:
 	var attacker: Religion = state.get_religion(attacker_id)
@@ -153,6 +153,8 @@ func declare_block_reason(attacker_id: String, defender_id: String, cb: String,
 		return "invalid"
 	if state.is_game_over() or attacker.defeated_at_turn != -1:
 		return "game_over"
+	if defender.defeated_at_turn != -1:
+		return "target_defeated"
 	if find_war(attacker_id, defender_id, state) != null:
 		return "at_war"
 	var treaty := treaty_block_reason(attacker, defender, state)
diff --git a/scripts/ui/UIConstants.gd b/scripts/ui/UIConstants.gd
index 0c7f03a..4ef6dac 100644
--- a/scripts/ui/UIConstants.gd
+++ b/scripts/ui/UIConstants.gd
@@ -2,6 +2,7 @@ class_name UIConstants
 extends RefCounted
 
 const TENSION_ALERT_THRESHOLD: float = 80.0
+const TARGET_DEFEATED_TEXT: String = "Ta religia już przegrała."
 
 const COLOR_WARS_ACTIVE: Color = Color(1.0, 0.4, 0.4)
 const COLOR_WARS_IDLE: Color = Color(0.7, 0.7, 0.7)
diff --git a/scripts/ui/map/ProvinceActions.gd b/scripts/ui/map/ProvinceActions.gd
index 89383da..84814e4 100644
--- a/scripts/ui/map/ProvinceActions.gd
+++ b/scripts/ui/map/ProvinceActions.gd
@@ -13,6 +13,7 @@ const LAYOUT_SHIFT_GUARD_MSEC: int = 400
 const DEFEATED_TEXT: String = "Twoja religia przegrała: nie możesz już działać."
 const GAME_OVER_TEXT: String = "Gra jest rozstrzygnięta."
 const DECLARE_BLOCK_TEXTS: Dictionary = {
+	"target_defeated": UIConstants.TARGET_DEFEATED_TEXT,
 	"at_war": "Już prowadzicie ze sobą wojnę.",
 	"prestige": "Za mało prestiżu, by wypowiedzieć wojnę.",
 	"attacker_exhausted": "Twoja religia jest zbyt wyczerpana, by zacząć wojnę. Zmęczenie spada co turę, gdy nie prowadzisz żadnej wojny.",
diff --git a/scripts/ui/world/ActionPanel.gd b/scripts/ui/world/ActionPanel.gd
index 2824286..e09c642 100644
--- a/scripts/ui/world/ActionPanel.gd
+++ b/scripts/ui/world/ActionPanel.gd
@@ -142,8 +142,11 @@ func _refresh_grievance(player: Religion, target: Religion) -> void:
 	var blocked := _rewanz_block_text(player, target)
 	var status := "Casus belli Rewanż dostępne do tury %d (jeszcze przez %s)." % [
 		last_turn, UIConstants.turns_text(player.interdict_grievance_until - state.current_turn)]
+	var reason := _rewanz_block_reason(player, target)
+	if reason == "target_defeated":
+		status = blocked	# to się już nie zmieni, więc termin nie ma znaczenia
 	# Przy wyczerpaniu termin jest już w powodzie.
-	if _rewanz_block_reason(player, target) in ["attacker_exhausted", "defender_exhausted"]:
+	elif reason in ["attacker_exhausted", "defender_exhausted"]:
 		status = "Casus belli Rewanż jest teraz zablokowane: %s" % blocked
 	elif blocked != "":
 		status = "Casus belli Rewanż przepada po turze %d, a teraz jest zablokowane: %s" % [last_turn, blocked]
```

- [ ] **Step 4:** `TEST` — PASS, 81 / 1224.
- [ ] **Step 5:** `git add` siedmiu plików z listy, commit `feat: nie można wypowiedzieć wojny religii, która przegrała (spec 23)`.

### Task 2: prestiż za wynik wojny

**Files:** Modify `scripts/engine/WarManager.gd`, `scripts/engine/VictoryManager.gd`, `scripts/engine/GameState.gd`, `scripts/engine/TurnManager.gd`, `scripts/ui/TurnSummary.gd`; Create `tests/engine/test_war_prestige.gd`; Test `tests/engine/test_turn_events.gd`, `tests/ui/test_turn_summary.gd`

`_end_war` przejmuje od obu wywołujących `record_war_result` i dokłada nagrody. Definicję wygranej obrony (`VictoryManager.is_defense_won`) dzielą `homeland_secured` i premia obrońcy.

- [ ] **Step 1: testy**

Nowy plik `tests/engine/test_war_prestige.gd`:

```gdscript
extends GutTest

# Spec 23 etap 6a: prestiż za wynik wojny i za długi pokój.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const SLAVS := "slavic_paganism"
const EAST := "eastern_christianity"

var wm := WarManager.new()

# Bez uczonych, kaznodziejów, wojen i interdyktów NPC: prestiż zmieniają tylko badane reguły i święte miejsca.
class QuietAI extends AIManager:
	func should_dispatch_scholar(_religion: Religion) -> bool:
		return false
	func should_preach(_religion: Religion) -> bool:
		return false
	func choose_war_target(_state: Node, _attacker: Religion, _only_id: String = "") -> Dictionary:
		return {}
	func should_interdict() -> bool:
		return false

func _state(player_id: String = "islam") -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	for religion: Religion in gs.all_religions():
		religion.prestige = 100
	return gs

# Wojna Słowian z Bizancjum; bitwy i okupację ustawia test.
func _war(gs: Node, battles: int, occupied: Array[String] = []) -> War:
	var war := War.new()
	war.attacker_id = SLAVS
	war.defender_id = EAST
	war.state = "BATTLING"
	war.battles_won = battles
	war.contested_provinces = occupied
	gs.active_wars.append(war)
	return war

func _east_provinces(gs: Node, count: int) -> Array[String]:
	var ids: Array[String] = []
	for province: Province in gs.province_graph.provinces_with_owner(EAST):
		if ids.size() < count:
			ids.append(province.id)
	assert_eq(ids.size(), count)
	return ids

func _assert_prestige(gs: Node, slavs: int, east: int, what: String) -> void:
	assert_eq(gs.get_religion(SLAVS).prestige, slavs, what + ": atakujący")
	assert_eq(gs.get_religion(EAST).prestige, east, what + ": obrońca")

func test_annexation_pays_the_attacker_up_to_the_limit_and_costs_the_defender() -> void:
	for row: Array in [[1, 30], [2, 40], [3, 50], [4, 50]]:
		var gs := _state()
		var war := _war(gs, 1, _east_provinces(gs, row[0]))
		assert_true(wm.conclude_peace(war, wm.annexation_terms(war, gs), gs))
		_assert_prestige(gs, 100 + row[1], 85, "prowincje: %d" % row[0])

func test_defender_who_lost_nothing_after_a_battle_gains_prestige() -> void:
	for row: Array in [[0, 100], [1, 120]]:
		var gs := _state()
		var war := _war(gs, row[0], ["tracja"] as Array[String])	# okupacja bez aneksji to nie strata
		assert_true(wm.conclude_peace(war, {}, gs))
		_assert_prestige(gs, 100, row[1], "bitwy: %d" % row[0])
		assert_eq(gs.get_religion(EAST).homeland_secured, row[1] > 100, "ta sama definicja co homeland_secured")

func test_a_collapse_from_exhaustion_pays_like_a_peace() -> void:
	# [kto padł, okupowane, prestiż Słowian, prestiż Bizancjum]
	for row: Array in [[SLAVS, 1, 100, 120], [EAST, 1, 130, 85], [EAST, 0, 100, 100]]:
		var gs := _state()
		wm.force_loss(_war(gs, 1, _east_provinces(gs, row[1])), row[0], gs)
		_assert_prestige(gs, row[2], row[3], str(row))

func test_every_way_to_end_a_war_pays_exactly_once() -> void:
	for way: String in ["conclude_peace", "npc_accepts", "player_accepts", "force_loss", "turn"]:
		var gs := _state(EAST if way == "player_accepts" else "islam")
		var war := _war(gs, 1, ["tracja"] as Array[String])
		var terms := wm.annexation_terms(war, gs)
		match way:
			"conclude_peace":
				wm.conclude_peace(war, terms, gs)
			"npc_accepts":
				gs.get_religion(EAST).war_weariness = WarManager.ACCEPT_ANNEXATION_WEARINESS + 1.0
				assert_true(wm.propose_peace(war, SLAVS, terms, gs))
			"player_accepts":
				assert_true(wm.propose_peace(war, SLAVS, terms, gs))
				_assert_prestige(gs, 100, 100, "sama propozycja nic nie daje")
				assert_true(wm.answer_peace_offer(gs.pending_peace_offers[0], true, gs))
			"force_loss":
				wm.force_loss(war, EAST, gs)
			"turn":
				gs.get_religion(EAST).war_weariness = WarManager.WEARINESS_FORCED_PEACE
				TurnManager.new()._process_active_wars(gs)
		assert_eq(gs.active_wars.size(), 0, way)
		_assert_prestige(gs, 130, 85, way)
		assert_false(wm.conclude_peace(war, terms, gs), way)
		wm.force_loss(war, EAST, gs)
		_assert_prestige(gs, 130, 85, way + ", druga próba")

func test_events_carry_the_real_change() -> void:
	var gs := _state()
	gs.get_religion(EAST).prestige = 4
	var war := _war(gs, 1, ["tracja"] as Array[String])
	wm.conclude_peace(war, wm.annexation_terms(war, gs), gs)
	assert_eq(gs.get_religion(EAST).prestige, 0)
	var amounts := {}
	for event: Dictionary in gs.turn_events:
		if event["kind"] == "war_prestige":
			amounts[event["from_id"]] = event["amount"]
	assert_eq(amounts, {SLAVS: 30, EAST: -4})

# Pokój gracza zapada przed rozliczeniem, które czyści zdarzenia.
func test_prestige_from_the_players_own_turn_reaches_exactly_one_summary() -> void:
	var gs := _state(SLAVS)
	var war := _war(gs, 1, ["tracja"] as Array[String])
	wm.conclude_peace(war, wm.annexation_terms(war, gs), gs)
	var tm := TurnManager.new()
	tm.set_ai_override(QuietAI.new())
	var kinds := func() -> Array: return gs.turn_events.map(func(e: Dictionary) -> String: return e["kind"])
	tm.process_turn(gs)
	assert_eq(kinds.call(), ["war_prestige", "war_prestige"])
	tm.process_turn(gs)
	assert_eq(kinds.call(), [])
```

```diff
diff --git a/tests/engine/test_turn_events.gd b/tests/engine/test_turn_events.gd
index 429ea34..bedc82e 100644
--- a/tests/engine/test_turn_events.gd
+++ b/tests/engine/test_turn_events.gd
@@ -41,6 +41,8 @@ func test_wars_provinces_and_schisms_are_recorded() -> void:
 		["war_declared", SLAVS, EAST, ""],
 		["annexed", EAST, SLAVS, "tracja"],
 		["war_ended", SLAVS, EAST, ""],
+		["war_prestige", SLAVS, EAST, ""],
+		["war_prestige", EAST, SLAVS, ""],
 		["schism", "zoroastrianism", child.id, ""],
 		["converted", EAST, WEST, "karthago"]])
 
diff --git a/tests/ui/test_turn_summary.gd b/tests/ui/test_turn_summary.gd
index 1ff45ba..d60644f 100644
--- a/tests/ui/test_turn_summary.gd
+++ b/tests/ui/test_turn_summary.gd
@@ -128,6 +128,16 @@ func test_every_event_kind_has_a_text() -> void:
 			assert_false(lines[0].contains(kind), kind)
 			assert_false(lines[0].contains("_christianity"), kind)
 
+func test_war_prestige_shows_only_the_players_change() -> void:
+	for won: bool in [true, false]:
+		var state := _state(SLAVS if won else EAST)
+		state.record_event("war_prestige", SLAVS, EAST, "", 30)
+		state.record_event("war_prestige", EAST, SLAVS, "", -15)
+		var summary := TurnSummary.build(state)
+		assert_eq(summary["own"], ["Prestiż za wynik wojny: %s (przeciwnik: %s)." % [
+			"+30" if won else "-15", state.get_religion(EAST if won else SLAVS).display_name]] as Array[String])
+		assert_eq(summary["world"].size(), 0)
+
 # Prowincje przejęte w schizmie nie mają własnych zdarzeń, więc wymienia je linia o schizmie.
 func test_schism_lines_name_the_seceded_provinces() -> void:
 	var state := _state(EAST)
```

- [ ] **Step 2:** `godot --headless --path . --import`, uruchom te trzy pliki — FAIL w ośmiu testach: wszystkie 6 z `test_war_prestige.gd`, `test_wars_provinces_and_schisms_are_recorded`, `test_war_prestige_shows_only_the_players_change`.
- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/GameState.gd b/scripts/engine/GameState.gd
index d9d1fe6..8c1bd91 100644
--- a/scripts/engine/GameState.gd
+++ b/scripts/engine/GameState.gd
@@ -16,7 +16,7 @@ var relations: Array[RelationState] = []
 var active_coalitions: Array[Coalition] = []
 var missionary_missions: Array[MissionaryMission] = []
 var preacher_missions: Array[PreacherMission] = []
-var turn_events: Array[Dictionary] = []	# ostatnie rozliczenie tury: {kind, from_id, to_id, province_id}
+var turn_events: Array[Dictionary] = []	# ostatnie rozliczenie tury: {kind, from_id, to_id, province_id, amount, turn}; „war_prestige” także z tury gracza tuż przed nim
 var provoked_by_player: Dictionary = {}	# religia → true: gracz ją zaatakował (wojna, kaznodzieje, interdykt), więc nie wiąże jej wobec niego NPC_GRACE_TURNS
 
 var game_outcome: GameOutcome = null
@@ -62,8 +62,9 @@ func advance_turn() -> void:
 func is_game_over() -> bool:
 	return game_outcome != null
 
-func record_event(kind: String, from_id: String, to_id: String, province_id: String = "") -> void:
-	turn_events.append({"kind": kind, "from_id": from_id, "to_id": to_id, "province_id": province_id})
+func record_event(kind: String, from_id: String, to_id: String, province_id: String = "", amount: int = 0) -> void:
+	turn_events.append({"kind": kind, "from_id": from_id, "to_id": to_id, "province_id": province_id,
+		"amount": amount, "turn": current_turn})
 
 func reset() -> void:
 	# Zeruje wszystkie pola do stanu sprzed initialize(). Wywoływane przez GameOverDialog
diff --git a/scripts/engine/TurnManager.gd b/scripts/engine/TurnManager.gd
index ba214fc..fc61a0d 100644
--- a/scripts/engine/TurnManager.gd
+++ b/scripts/engine/TurnManager.gd
@@ -28,7 +28,7 @@ func process_turn(state: Node) -> void:
 	# pomija je w drugim-najwyższym prestiżu i nie próbuje już ustawiać warunków wygranej.
 	state.pending_peace_offers.clear()	# zignorowana propozycja = odrzucona (spec 23)
 	state.pending_condemnations.clear()
-	state.turn_events.clear()
+	_clear_turn_events(state)
 	_expire_ideas(state)
 	_apply_passive_pressure(state.province_graph)
 	_apply_holy_site_prestige(state)
@@ -56,6 +56,12 @@ func process_turn(state: Node) -> void:
 	var vm := VictoryManager.new()
 	vm.check(state)
 
+# Gracz zawiera pokój we własnej turze, przed rozliczeniem. Prestiż z takiej wojny czeka na najbliższe
+# podsumowanie; pozostałe skutki gracz widział od razu. Zdarzenia poprzedniego rozliczenia mają starszą turę.
+func _clear_turn_events(state: Node) -> void:
+	state.turn_events.assign(state.turn_events.filter(func(event: Dictionary) -> bool:
+		return event["kind"] == "war_prestige" and event["turn"] == state.current_turn))
+
 func _apply_passive_pressure(graph: ProvinceGraph) -> void:
 	for province: Province in graph.all_provinces():
 		for neighbor_id: String in graph.get_neighbors(province.id):
diff --git a/scripts/engine/VictoryManager.gd b/scripts/engine/VictoryManager.gd
index 60bccad..4760b89 100644
--- a/scripts/engine/VictoryManager.gd
+++ b/scripts/engine/VictoryManager.gd
@@ -243,15 +243,21 @@ func _province_names(province_ids: Array, state: Node) -> String:
 		names.append(id if province == null else province.display_name)
 	return ", ".join(names)
 
+# Wygrana obrona: po bitwie obrońca niczego nie stracił i sam nie padł. Wspólne z prestiżem za wojnę.
+func is_defense_won(war: War, loser_id: String, annexed: int) -> bool:
+	return _was_fought(war) and loser_id != war.defender_id and annexed == 0
+
+func _was_fought(war: War) -> bool:
+	return war.battles_won + war.battles_lost > 0
+
 # Spec 23: wygrana wojna. loser_id == "" przy pokoju bez wymuszonej porażki.
 # Bez bitwy nie liczy się ani obrona, ani wymuszona porażka obrońcy.
 func record_war_result(war: War, loser_id: String, annexed: int, state: Node) -> void:
 	var defender: Religion = state.get_religion(war.defender_id)
-	var fought := war.battles_won + war.battles_lost > 0
-	if defender != null and fought and loser_id != war.defender_id and annexed == 0:
+	if defender != null and is_defense_won(war, loser_id, annexed):
 		defender.homeland_secured = true
 	var attacker: Religion = state.get_religion(war.attacker_id)
-	if attacker != null and loser_id != war.attacker_id and (annexed > 0 or (fought and loser_id == war.defender_id)):
+	if attacker != null and loser_id != war.attacker_id and (annexed > 0 or (_was_fought(war) and loser_id == war.defender_id)):
 		attacker.homeland_secured = true
 
 func _is_in_schism_grace(religion: Religion, state: Node) -> bool:
diff --git a/scripts/engine/WarManager.gd b/scripts/engine/WarManager.gd
index 3c5e81e..bbff5f9 100644
--- a/scripts/engine/WarManager.gd
+++ b/scripts/engine/WarManager.gd
@@ -11,6 +11,13 @@ const DECLARE_WAR_PRESTIGE := 10
 const BORDER_DISPUTE_CB := "border_dispute"
 const BORDER_DISPUTE_COST_MULTIPLIER := 2
 
+# --- Prestiż za wynik wojny (spec 23, etap 6a) ---
+const WIN_PRESTIGE := 20				# atakujący z aneksją…
+const WIN_PRESTIGE_PER_PROVINCE := 10	# …i za każdą prowincję…
+const WIN_PRESTIGE_MAX := 50			# …ale razem najwyżej tyle
+const DEFENSE_PRESTIGE := 20			# obrońca, który po bitwie niczego nie stracił
+const PROVINCE_LOSS_PRESTIGE := 15		# strona, która straciła prowincje
+
 # --- Stałe siły militarnej ---
 const BASE_POPULATION_FACTOR := 0.1
 const BASE_PRESTIGE_FACTOR := 2.0
@@ -331,12 +338,13 @@ func conclude_peace(war: War, terms: Dictionary, state: Node) -> bool:
 		var ce: Dictionary = terms["clergy_extermination"]
 		var faction_id: String = ce.get("faction_id", "")
 		_apply_clergy_extermination(war, faction_id, state)
-	_end_war(war, "WIN" if annexed > 0 else "DRAW", state)
-	VictoryManager.new().record_war_result(war, "", annexed, state)
+	_end_war(war, "WIN" if annexed > 0 else "DRAW", "", annexed, state)
 	return true
 
+# Jedyne miejsce, w którym kończy się wojna, więc nagrody i flagi zwycięstwa liczą się dokładnie raz.
+# loser_id == "" przy pokoju bez wymuszonej porażki.
 # Okupacja nie zmieniała właściciela, więc bez aneksji prowincje po prostu zostają u obrońcy.
-func _end_war(war: War, outcome: String, state: Node) -> void:
+func _end_war(war: War, outcome: String, loser_id: String, annexed: int, state: Node) -> void:
 	war.state = "ENDED"
 	war.outcome = outcome
 	state.active_wars.erase(war)
@@ -345,6 +353,26 @@ func _end_war(war: War, outcome: String, state: Node) -> void:
 		if offer.war == war:
 			state.pending_peace_offers.erase(offer)
 	state.record_event("war_ended", war.attacker_id, war.defender_id)
+	VictoryManager.new().record_war_result(war, loser_id, annexed, state)
+	_award_war_prestige(war, loser_id, annexed, state)
+
+func _award_war_prestige(war: War, loser_id: String, annexed: int, state: Node) -> void:
+	if annexed > 0:
+		_change_war_prestige(war.attacker_id, war.defender_id,
+			mini(WIN_PRESTIGE_MAX, WIN_PRESTIGE + WIN_PRESTIGE_PER_PROVINCE * annexed), state)
+		_change_war_prestige(war.defender_id, war.attacker_id, -PROVINCE_LOSS_PRESTIGE, state)
+	elif VictoryManager.new().is_defense_won(war, loser_id, annexed):
+		_change_war_prestige(war.defender_id, war.attacker_id, DEFENSE_PRESTIGE, state)
+
+# Zdarzenie podaje faktyczną zmianę: prestiż nie spada poniżej zera.
+func _change_war_prestige(religion_id: String, opponent_id: String, delta: int, state: Node) -> void:
+	var religion: Religion = state.get_religion(religion_id)
+	if religion == null:
+		return
+	var before := religion.prestige
+	religion.add_prestige(delta)
+	if religion.prestige != before:
+		state.record_event("war_prestige", religion_id, opponent_id, "", religion.prestige - before)
 
 func _apply_annexation(war: War, province_ids: Array, policy: String, state: Node) -> int:
 	var attacker: Religion = state.get_religion(war.attacker_id)
@@ -395,7 +423,7 @@ func force_loss(war: War, loser_id: String, state: Node) -> void:
 	if loser_id == war.defender_id:
 		lost = occupied_provinces(war, state)
 	var annexed := _apply_annexation(war, lost, "nawracaj", state)
-	_end_war(war, "LOSS", state)
+	_end_war(war, "LOSS", loser_id, annexed, state)
 	var winner_id: String = war.defender_id if loser_id == war.attacker_id else war.attacker_id
 	var ev := DefeatEvent.new()
 	ev.religion_id = loser_id
@@ -404,7 +432,6 @@ func force_loss(war: War, loser_id: String, state: Node) -> void:
 	ev.lost_provinces = lost
 	ev.options = DEFEAT_OPTIONS.duplicate(true)
 	state.pending_defeat_events.append(ev)
-	VictoryManager.new().record_war_result(war, loser_id, annexed, state)
 
 func resolve_defeat(event: DefeatEvent, option_index: int, state: Node) -> void:
 	if option_index < 0 or option_index >= event.options.size():
diff --git a/scripts/ui/TurnSummary.gd b/scripts/ui/TurnSummary.gd
index e646068..d994156 100644
--- a/scripts/ui/TurnSummary.gd
+++ b/scripts/ui/TurnSummary.gd
@@ -38,6 +38,7 @@ static func _text_from_player(event: Dictionary, state: Node) -> String:
 		"scholar_returned", "scholar_fruitless": return _scholar_text(event, other)
 		"interdict": return "Rzucasz interdykt: %s." % other
 		"condemnation_joined": return "Dołączasz do potępienia: %s." % other
+		"war_prestige": return "Prestiż za wynik wojny: %+d (przeciwnik: %s)." % [event["amount"], other]
 	return _unknown_kind(event)
 
 static func _text_to_player(event: Dictionary, state: Node) -> String:
@@ -56,6 +57,7 @@ static func _text_to_player(event: Dictionary, state: Node) -> String:
 		"scholar_returned", "scholar_fruitless": return _scholar_text(event, other)
 		"interdict": return "Interdykt przeciw Tobie, autor: %s. Szczegóły w zakładce Świat." % other
 		"condemnation_joined": return "Do potępienia Twojej religii dołącza: %s." % other
+		"war_prestige": return ""	# prestiż przeciwnika; własna zmiana ma osobne zdarzenie
 	return _unknown_kind(event)
 
 static func _scholar_text(event: Dictionary, target: String) -> String:
```

- [ ] **Step 4:** `TEST` — PASS, 82 / 1231.
- [ ] **Step 5:** `git add` plików z listy oraz `tests/engine/test_war_prestige.gd.uid`, commit `feat: prestiż za wynik wojny (spec 23)`.

## Chunk 2: długi pokój, sojusz i wasalstwo

### Task 3: prestiż za długi pokój

**Files:** Modify `scripts/engine/WarManager.gd`, `scripts/engine/TurnManager.gd`; Test `tests/engine/test_war_prestige.gd`

- [ ] **Step 1: testy**

```diff
diff --git a/tests/engine/test_war_prestige.gd b/tests/engine/test_war_prestige.gd
index 8e7190a..1139416 100644
--- a/tests/engine/test_war_prestige.gd
+++ b/tests/engine/test_war_prestige.gd
@@ -7,7 +7,7 @@ const EAST := "eastern_christianity"
 
 var wm := WarManager.new()
 
-# Bez uczonych, kaznodziejów, wojen i interdyktów NPC: prestiż zmieniają tylko badane reguły i święte miejsca.
+# Bez uczonych, kaznodziejów, wojen i interdyktów NPC: prestiż zmieniają tylko badane reguły.
 class QuietAI extends AIManager:
 	func should_dispatch_scholar(_religion: Religion) -> bool:
 		return false
@@ -111,6 +111,53 @@ func test_events_carry_the_real_change() -> void:
 			amounts[event["from_id"]] = event["amount"]
 	assert_eq(amounts, {SLAVS: 30, EAST: -4})
 
+# === Długi pokój ===
+
+func _gain(gs: Node, religion_id: String, turn: int) -> int:
+	gs.current_turn = turn
+	var before: int = gs.get_religion(religion_id).prestige
+	TurnManager.new()._apply_peace_prestige(gs)
+	return gs.get_religion(religion_id).prestige - before
+
+func test_peace_pays_from_the_eleventh_turn_of_the_game() -> void:
+	var gs := _state()
+	for row: Array in [[1, 0], [10, 0], [11, 2], [12, 2], [50, 2]]:
+		assert_eq(_gain(gs, SLAVS, row[0]), row[1], "tura %d" % row[0])
+	gs.get_religion(SLAVS).defeated_at_turn = 50
+	assert_eq(_gain(gs, SLAVS, 51), 0, "religia, która przegrała, nic nie dostaje")
+
+func test_any_war_restarts_the_count_for_both_sides_only() -> void:
+	var gs := _state()
+	gs.current_turn = 30
+	var war := _war(gs, 0)
+	for id: String in [SLAVS, EAST]:
+		assert_eq(_gain(gs, id, 30), 0, "trwa wojna")
+	assert_eq(_gain(gs, "islam", 30), 2, "cudza wojna nie przeszkadza")
+	wm.conclude_peace(war, {}, gs)	# tura 30 jest jeszcze turą wojny
+	for id: String in [SLAVS, EAST]:
+		assert_eq(_gain(gs, id, 40), 0, "dziesiąta tura pokoju")
+		assert_eq(_gain(gs, id, 41), 2, "jedenasta")
+
+func test_a_religion_born_in_a_schism_counts_from_its_birth() -> void:
+	var gs := _state()
+	gs.get_religion(SLAVS).birth_turn = 25
+	assert_eq(_gain(gs, SLAVS, 35), 0)
+	assert_eq(_gain(gs, SLAVS, 36), 2)
+
+func test_the_turn_pays_for_peace_but_not_in_the_turn_a_war_ends() -> void:
+	var gs := _state()
+	gs.current_turn = 20
+	_war(gs, 1)
+	gs.get_religion(EAST).war_weariness = WarManager.WEARINESS_FORCED_PEACE
+	var tm := TurnManager.new()
+	tm.set_ai_override(QuietAI.new())
+	for province: Province in gs.province_graph.all_provinces():
+		province.is_holy_site = false	# święte miejsca też dają prestiż
+	tm.process_turn(gs)
+	assert_eq(gs.active_wars.size(), 0)
+	assert_eq(gs.get_religion("coptic_christianity").prestige, 100 + WarManager.PEACE_PRESTIGE_PER_TURN)
+	assert_eq(gs.get_religion(SLAVS).prestige, 100, "wojna trwała jeszcze w tej turze")
+
 # Pokój gracza zapada przed rozliczeniem, które czyści zdarzenia.
 func test_prestige_from_the_players_own_turn_reaches_exactly_one_summary() -> void:
 	var gs := _state(SLAVS)
```

- [ ] **Step 2:** Uruchom `test_war_prestige.gd` — FAIL: plik się nie parsuje (brak `PEACE_PRESTIGE_PER_TURN`), GUT zgłasza 0 testów.
- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/TurnManager.gd b/scripts/engine/TurnManager.gd
index fc61a0d..7484f08 100644
--- a/scripts/engine/TurnManager.gd
+++ b/scripts/engine/TurnManager.gd
@@ -41,6 +41,7 @@ func process_turn(state: Node) -> void:
 	_process_scholar_missions(state)
 	_apply_believer_exodus(state)
 	_decay_war_weariness(state)
+	_apply_peace_prestige(state)
 	_process_active_wars(state)
 	_npc_resolve_defeats(state)
 	_npc_attack_wars(state)
@@ -269,6 +270,14 @@ func _decay_war_weariness(state: Node) -> void:
 		if not at_war:
 			religion.war_weariness = maxf(0.0, religion.war_weariness - WarManager.PEACE_WEARINESS_DECAY_PER_TURN)
 
+# Jak odpoczynek: przed rozliczeniem wojen, więc tura, w której wojna się kończy, jest jeszcze turą wojny.
+func _apply_peace_prestige(state: Node) -> void:
+	var wm := WarManager.new()
+	for religion: Religion in state.all_religions():
+		if religion.defeated_at_turn == -1 \
+				and wm.peace_turns(religion, state) > WarManager.PEACE_PRESTIGE_AFTER_TURNS:
+			religion.add_prestige(WarManager.PEACE_PRESTIGE_PER_TURN)
+
 func _process_active_wars(state: Node) -> void:
 	var wm := WarManager.new()
 	# Najpierw przejścia stanów i naliczanie weariness
diff --git a/scripts/engine/WarManager.gd b/scripts/engine/WarManager.gd
index bbff5f9..4e42f0c 100644
--- a/scripts/engine/WarManager.gd
+++ b/scripts/engine/WarManager.gd
@@ -17,6 +17,8 @@ const WIN_PRESTIGE_PER_PROVINCE := 10	# …i za każdą prowincję…
 const WIN_PRESTIGE_MAX := 50			# …ale razem najwyżej tyle
 const DEFENSE_PRESTIGE := 20			# obrońca, który po bitwie niczego nie stracił
 const PROVINCE_LOSS_PRESTIGE := 15		# strona, która straciła prowincje
+const PEACE_PRESTIGE_PER_TURN := 2
+const PEACE_PRESTIGE_AFTER_TURNS := 10	# tyle pełnych tur bez wojny musi minąć przed pierwszą nagrodą
 
 # --- Stałe siły militarnej ---
 const BASE_POPULATION_FACTOR := 0.1
@@ -133,6 +135,18 @@ func find_war(religion_id: String, other_id: String, state: Node) -> War:
 			return war
 	return null
 
+# Która to z kolei tura bez wojny; 0 w trakcie wojny. Liczy od tury po końcu ostatniej wojny,
+# a bez wojen od narodzin religii (od startu gry: tura 1).
+func peace_turns(religion: Religion, state: Node) -> int:
+	for war: War in state.active_wars:
+		if war.state != "ENDED" and religion.id in [war.attacker_id, war.defender_id]:
+			return 0
+	var last_turn := religion.birth_turn
+	for rel: RelationState in state.relations:
+		if religion.id in [rel.religion_a_id, rel.religion_b_id]:
+			last_turn = maxi(last_turn, rel.war_ended_turn)
+	return state.current_turn - last_turn
+
 func declare_cost(cb: String) -> int:
 	return DECLARE_WAR_PRESTIGE * BORDER_DISPUTE_COST_MULTIPLIER if cb == BORDER_DISPUTE_CB else DECLARE_WAR_PRESTIGE
 
```

- [ ] **Step 4:** `TEST` — PASS, 82 / 1235. `test_full_game.gd` bez zmian.
- [ ] **Step 5:** `git add` trzech plików, commit `feat: prestiż za długi pokój (spec 23)`.

### Task 4: kontakt, koszt i bramka sojuszu

**Files:** Modify `scripts/engine/DiplomacyManager.gd`; Create `tests/engine/test_npc_consent.gd`; Test `tests/engine/test_diplomacy_manager.gd`, `tests/ui/test_world_tab_integration.gd`

`_parties_block_reason` to wspólny początek bramek; używa go też istniejąca `interdict_block_reason`. Do Tasku 8 `ActionPanel` ma jeszcze własne warunki, więc przycisk może być aktywny, gdy silnik odmówi. Odmowa niczego nie zmienia ani nie pobiera.

- [ ] **Step 1: testy**

Nowy plik `tests/engine/test_npc_consent.gd`:

```gdscript
extends GutTest

# Spec 23 etap 6a: zgoda NPC, koszt i kontakt, sobór, misjonarze.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const ISLAM := "islam"
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const COPTS := "coptic_christianity"
const ARABS := "arabian_paganism"
const ZORO := "zoroastrianism"
const SLAVS := "slavic_paganism"

var dm := DiplomacyManager.new()

# Osie wszędzie 50 i 1000 prestiżu; relacje ustawia test.
func _state(player_id: String = ISLAM) -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	for religion: Religion in gs.all_religions():
		religion.prestige = 1000
		religion.axes = {"A": 50.0, "B": 50.0, "C": 50.0, "D": 50.0}
	return gs

func _rel(gs: Node, a: String, b: String, trust: float, tension: float = 0.0) -> RelationState:
	var rel := dm.get_or_create_relation(gs, a, b)
	rel.theological_trust = trust
	rel.military_tension = tension
	return rel

func _prestige(gs: Node, id: String) -> int:
	return gs.get_religion(id).prestige

func _add_war(gs: Node, attacker_id: String, defender_id: String) -> War:
	var war := War.new()
	war.attacker_id = attacker_id
	war.defender_id = defender_id
	gs.active_wars.append(war)
	return war

# === Kontakt i koszt ===

func test_eleven_of_the_starting_pairs_have_contact() -> void:
	var gs := _state()
	var religions: Array = gs.all_religions()
	var by_border := 0
	var by_one_province: Array[Array] = []
	for i in religions.size():
		for j in range(i + 1, religions.size()):
			var a: String = religions[i].id
			var b: String = religions[j].id
			assert_eq(dm.has_contact(gs, a, b), dm.has_contact(gs, b, a), "%s, %s" % [a, b])
			if WarManager.new().shares_border(a, b, gs):
				assert_true(dm.has_contact(gs, a, b))
				by_border += 1
			elif dm.has_contact(gs, a, b):
				by_one_province.append(dm._pair_key(a, b))
	assert_eq(by_border, 9)
	assert_eq(by_one_province.size(), 2)
	assert_true(by_one_province.has([COPTS, ISLAM]))
	assert_true(by_one_province.has([ARABS, ZORO]))

func test_cost_combines_hierarchy_and_missing_contact() -> void:
	var gs := _state()
	for row: Array in [[60.0, EAST, 20, 30, 10], [61.0, EAST, 16, 24, 8], [60.0, WEST, 30, 45, 15], [61.0, WEST, 24, 36, 12]]:
		gs.get_religion(ISLAM).axes["B"] = row[0]
		assert_eq(dm.action_cost(gs, DiplomacyManager.ALLIANCE_PRESTIGE_COST, ISLAM, row[1]), row[2], str(row))
		assert_eq(dm.action_cost(gs, DiplomacyManager.COUNCIL_PRESTIGE_COST, ISLAM, row[1]), row[3], str(row))
		assert_eq(dm.action_cost(gs, DiplomacyManager.MISSIONARIES_PRESTIGE_COST, ISLAM, row[1]), row[4], str(row))

# === Sojusz ===

func test_alliance_needs_trust_economy_or_a_common_enemy() -> void:
	# [zaufanie, ekonomia, napięcie islamu i Bizancjum z Koptami, powód]
	for row: Array in [[50.0, 0.0, 0.0, 0.0, ""], [49.9, 0.0, 0.0, 0.0, "closeness"],
			[0.0, 60.0, 0.0, 0.0, ""], [0.0, 59.9, 0.0, 0.0, "closeness"],
			[35.0, 0.0, 50.0, 50.0, ""], [34.9, 0.0, 50.0, 50.0, "closeness"],
			[35.0, 0.0, 49.9, 50.0, "closeness"], [35.0, 0.0, 50.0, 49.9, "closeness"]]:
		var gs := _state()
		_rel(gs, ISLAM, EAST, row[0]).economic_cooperation = row[1]
		_rel(gs, ISLAM, COPTS, 0.0, row[2])
		_rel(gs, EAST, COPTS, 0.0, row[3])
		assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), row[4], "gracz %s" % str(row))
		assert_eq(dm.alliance_block_reason(gs, EAST, ISLAM), row[4], "NPC %s" % str(row))

func test_a_defeated_religion_is_nobodys_common_enemy() -> void:
	var gs := _state()
	_rel(gs, ISLAM, COPTS, 0.0, 80.0)
	_rel(gs, EAST, COPTS, 0.0, 80.0)
	assert_eq(dm.common_enemy(gs, ISLAM, EAST), COPTS)
	gs.get_religion(COPTS).defeated_at_turn = 1
	assert_eq(dm.common_enemy(gs, ISLAM, EAST), "")

func test_alliance_gate_names_the_reason() -> void:
	var gs := _state()
	var rel := _rel(gs, ISLAM, EAST, 80.0, 49.9)
	assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), "")
	assert_eq(dm.alliance_block_reason(gs, ISLAM, ISLAM), "invalid")
	assert_eq(dm.alliance_block_reason(gs, ISLAM, "nobody"), "invalid")
	gs.get_religion(ISLAM).prestige = 19
	assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), "prestige")
	gs.get_religion(ISLAM).axes["C"] = 19.9
	gs.get_religion(EAST).axes["C"] = 60.1
	assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), "exclusivity")
	assert_eq(dm.alliance_block_reason(gs, EAST, ISLAM), "", "liczy się Ekskluzywizm proponującego")
	rel.military_tension = 50.0
	assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), "tension")
	_add_war(gs, EAST, ISLAM)
	assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), "at_war")
	rel.alliance_active = true
	assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), "allied")
	gs.get_religion(EAST).defeated_at_turn = 1
	assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), "target_defeated")
	assert_eq(dm.alliance_block_reason(gs, EAST, ISLAM), "game_over")
	gs.get_religion(EAST).defeated_at_turn = -1
	gs.game_outcome = GameOutcome.new()
	assert_eq(dm.alliance_block_reason(gs, ISLAM, EAST), "game_over")

func test_a_second_alliance_costs_nothing_because_it_is_refused() -> void:
	var gs := _state()
	_rel(gs, ISLAM, WEST, 80.0)
	assert_true(dm.declare_alliance(gs, ISLAM, WEST))
	assert_eq(_prestige(gs, ISLAM), 970, "bez kontaktu 30 zamiast 20")
	assert_false(dm.declare_alliance(gs, ISLAM, WEST))
	assert_false(dm.declare_alliance(gs, WEST, ISLAM))
	assert_eq(_prestige(gs, ISLAM), 970)
	assert_eq(_prestige(gs, WEST), 1000)
```

```diff
diff --git a/tests/engine/test_diplomacy_manager.gd b/tests/engine/test_diplomacy_manager.gd
index 35e5963..c28ecbb 100644
--- a/tests/engine/test_diplomacy_manager.gd
+++ b/tests/engine/test_diplomacy_manager.gd
@@ -144,7 +144,7 @@ func test_declare_alliance_success_high_trust() -> void:
 	var ok := dm.declare_alliance(gs, "islam", "western_christianity")
 	assert_true(ok)
 	assert_true(rel.alliance_active)
-	assert_eq(src.prestige, 30)	 # 50 - 20
+	assert_eq(src.prestige, 20)	 # 50 - 20 × 1,5: islam i Zachód nie mają kontaktu
 	assert_almost_eq(rel.military_tension, 5.0, 0.001)	# 20 - 15
 
 func test_declare_alliance_success_high_economic() -> void:
diff --git a/tests/ui/test_world_tab_integration.gd b/tests/ui/test_world_tab_integration.gd
index 3c14b0b..a62c338 100644
--- a/tests/ui/test_world_tab_integration.gd
+++ b/tests/ui/test_world_tab_integration.gd
@@ -37,9 +37,9 @@ func test_full_loop_alliance():
 	var rel_after := dm.get_or_create_relation(state, "islam", "western_christianity")
 	assert_true(rel_after.alliance_active)
 	# Prestiż spadł
-	assert_eq(state.get_player_religion().prestige, 80)
+	assert_eq(state.get_player_religion().prestige, 76)	# 100 - 20 × 0,8 (Hierarchia) × 1,5 (brak kontaktu)
 	# Header zaktualizowany
-	assert_eq(shell.get_node("%Header").get_node("%PrestigeLabel").text, "⚑ 80")
+	assert_eq(shell.get_node("%Header").get_node("%PrestigeLabel").text, "⚑ 76")
 	# Marker w liście (po refreshu)
 	var list: RelationList = world.get_node("%RelationList")
 	assert_eq(list._items["western_christianity"].marker, "🤝")
```

- [ ] **Step 2:** `godot --headless --path . --import`, uruchom te trzy pliki — FAIL w ośmiu testach: wszystkie 6 z `test_npc_consent.gd`, `test_declare_alliance_success_high_trust`, `test_full_loop_alliance`.
- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/DiplomacyManager.gd b/scripts/engine/DiplomacyManager.gd
index 259fd47..e327070 100644
--- a/scripts/engine/DiplomacyManager.gd
+++ b/scripts/engine/DiplomacyManager.gd
@@ -7,8 +7,12 @@ const INTERDICT_PRESTIGE_COST := 15
 const PEACE_COUNCIL_PRESTIGE_COST := 25
 
 # --- Stałe wskaźników i progów ---
-const ALLIANCE_TRUST_THRESHOLD := 50.0		 # Zaufanie teologiczne >50 OR
-const ALLIANCE_ECONOMIC_THRESHOLD := 60.0	 # Współpraca ekonomiczna >60
+const ALLIANCE_TRUST_THRESHOLD := 50.0		 # zaufanie co najmniej tyle albo…
+const ALLIANCE_ECONOMIC_THRESHOLD := 60.0	 # …współpraca ekonomiczna co najmniej tyle, albo…
+const ALLIANCE_COMMON_ENEMY_TRUST := 35.0	 # …zaufanie co najmniej tyle przy wspólnym wrogu
+const COMMON_ENEMY_TENSION := 50.0			 # wspólny wróg: obie strony mają z nim napięcie co najmniej tyle
+const CONSENT_TENSION_LIMIT := 50.0			 # sojusz i zgoda NPC wymagają napięcia poniżej tej wartości
+const NO_CONTACT_COST_MULTIPLIER := 1.5		 # sojusz, misjonarze i sobór bez kontaktu
 const ALLIANCE_EXCLUSIVITY_BLOCK := 20.0	 # C <20 (Ekskluzywizm >80); blokada sojuszu tylko gdy target Synkretyzm >60 (zob. ALLIANCE_PARTNER_SYNKRETYZM_BLOCK)
 const ALLIANCE_PARTNER_SYNKRETYZM_BLOCK := 60.0	 # partner Synkretyzm >60 → wzmacnia blokadę Ekskluzywizmu
 const COALITION_THREAT_THRESHOLD := 50.0
@@ -159,22 +163,75 @@ func compute_threat_index(state: Node, religion_id: String) -> float:
 		threat += CONDEMNATION_THREAT
 	return clampf(threat, 0.0, THREAT_MAX)
 
-func declare_alliance(state: Node, source_id: String, target_id: String) -> bool:
+# --- Wspólne części bramek (spec 23, etap 6a) ---
+
+# Początek każdej bramki, w której jedna religia zwraca się do drugiej: "" | "invalid" | "game_over" | "target_defeated".
+func _parties_block_reason(state: Node, source_id: String, target_id: String) -> String:
 	var source: Religion = state.get_religion(source_id)
-	if source == null:
-		return false
-	if source.prestige < ALLIANCE_PRESTIGE_COST:
-		return false
-	# Blokada Sojuszu (spec sekcja 3): source Ekskluzywizm >80 (C<20) AND target Synkretyzm >60 (C>60)
 	var target: Religion = state.get_religion(target_id)
-	if target == null:
-		return false
-	if source.get_axis("C") < ALLIANCE_EXCLUSIVITY_BLOCK and target.get_axis("C") > ALLIANCE_PARTNER_SYNKRETYZM_BLOCK:
-		return false
+	if source == null or target == null or source_id == target_id:
+		return "invalid"
+	if state.is_game_over() or source.defeated_at_turn != -1:
+		return "game_over"
+	return "target_defeated" if target.defeated_at_turn != -1 else ""
+
+# Kontakt: wspólna granica albo jedna prowincja pomiędzy.
+func has_contact(state: Node, a_id: String, b_id: String) -> bool:
+	var graph: ProvinceGraph = state.province_graph
+	for province: Province in graph.provinces_with_owner(a_id):
+		for near_id: String in graph.get_neighbors(province.id):
+			if graph.get_province(near_id).owner == b_id:
+				return true
+			for far_id: String in graph.get_neighbors(near_id):
+				if graph.get_province(far_id).owner == b_id:
+					return true
+	return false
+
+# Koszt sojuszu, misjonarzy i soboru: zniżka za Hierarchię, dopłata bez kontaktu.
+func action_cost(state: Node, base_cost: int, source_id: String, target_id: String) -> int:
+	var cost := base_cost * _axis_cost_modifier(state.get_religion(source_id))
+	return roundi(cost if has_contact(state, source_id, target_id) else cost * NO_CONTACT_COST_MULTIPLIER)
+
+# Trzecia religia, z którą obie strony mają wysokie napięcie; "" = żadna.
+func common_enemy(state: Node, a_id: String, b_id: String) -> String:
+	for other: Religion in state.all_religions():
+		if other.id in [a_id, b_id] or other.defeated_at_turn != -1:
+			continue
+		if get_or_create_relation(state, a_id, other.id).military_tension >= COMMON_ENEMY_TENSION \
+				and get_or_create_relation(state, b_id, other.id).military_tension >= COMMON_ENEMY_TENSION:
+			return other.id
+	return ""
+
+# "" = można zawrzeć; inaczej powód z _parties_block_reason | "allied" | "at_war" | "tension" | "exclusivity"
+# | "closeness" | "prestige". Wspólna bramka gracza, NPC i UI. Nie ma osobnej zgody NPC: warunki dotyczą pary,
+# więc NPC zgadza się zawsze, gdy bramka puszcza.
+func alliance_block_reason(state: Node, source_id: String, target_id: String) -> String:
+	var parties := _parties_block_reason(state, source_id, target_id)
+	if parties != "":
+		return parties
+	var source: Religion = state.get_religion(source_id)
 	var rel := get_or_create_relation(state, source_id, target_id)
-	if rel.theological_trust < ALLIANCE_TRUST_THRESHOLD and rel.economic_cooperation < ALLIANCE_ECONOMIC_THRESHOLD:
+	if rel.alliance_active:
+		return "allied"
+	if WarManager.new().find_war(source_id, target_id, state) != null:
+		return "at_war"
+	if rel.military_tension >= CONSENT_TENSION_LIMIT:
+		return "tension"
+	if source.get_axis("C") < ALLIANCE_EXCLUSIVITY_BLOCK \
+			and state.get_religion(target_id).get_axis("C") > ALLIANCE_PARTNER_SYNKRETYZM_BLOCK:
+		return "exclusivity"
+	if rel.theological_trust < ALLIANCE_TRUST_THRESHOLD and rel.economic_cooperation < ALLIANCE_ECONOMIC_THRESHOLD \
+			and (rel.theological_trust < ALLIANCE_COMMON_ENEMY_TRUST or common_enemy(state, source_id, target_id) == ""):
+		return "closeness"
+	if source.prestige < action_cost(state, ALLIANCE_PRESTIGE_COST, source_id, target_id):
+		return "prestige"
+	return ""
+
+func declare_alliance(state: Node, source_id: String, target_id: String) -> bool:
+	if alliance_block_reason(state, source_id, target_id) != "":
 		return false
-	source.add_prestige(-ALLIANCE_PRESTIGE_COST)
+	state.get_religion(source_id).add_prestige(-action_cost(state, ALLIANCE_PRESTIGE_COST, source_id, target_id))
+	var rel := get_or_create_relation(state, source_id, target_id)
 	rel.alliance_active = true
 	rel.military_tension = clampf(rel.military_tension - ALLIANCE_TENSION_DROP, 0.0, 100.0)
 	return true
@@ -194,14 +251,11 @@ func break_alliance(state: Node, source_id: String, target_id: String) -> bool:
 
 # "" = można rzucić; inaczej "invalid" | "game_over" | "target_defeated" | "immune" | "repeat" | "prestige". Wspólna bramka gracza, AI i UI.
 func interdict_block_reason(state: Node, source_id: String, target_id: String) -> String:
+	var parties := _parties_block_reason(state, source_id, target_id)
+	if parties != "":
+		return parties
 	var source: Religion = state.get_religion(source_id)
 	var target: Religion = state.get_religion(target_id)
-	if source == null or target == null or source_id == target_id:
-		return "invalid"
-	if state.is_game_over() or source.defeated_at_turn != -1:
-		return "game_over"
-	if target.defeated_at_turn != -1:
-		return "target_defeated"
 	# Świeży Sobór Ludowy chroni przed interdyktem (Plan 06).
 	if target.interdict_immunity_until > state.current_turn:
 		return "immune"
```

- [ ] **Step 4:** `TEST` — PASS, 83 / 1241.
- [ ] **Step 5:** `git add` plików z listy oraz `tests/engine/test_npc_consent.gd.uid`, commit `feat: bramka sojuszu, kontakt i koszt dyplomacji (spec 23)`.

### Task 5: zgoda na wasalstwo

**Files:** Modify `scripts/engine/DiplomacyManager.gd`; Test `tests/engine/test_npc_consent.gd`, `tests/engine/test_diplomacy_manager.gd`, `tests/engine/test_interdicts.gd`

`is_threatened` jest publiczne, bo w 6b posłuży do prośby o patronat i do jego wypowiedzenia.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/engine/test_diplomacy_manager.gd b/tests/engine/test_diplomacy_manager.gd
index c28ecbb..01bbc90 100644
--- a/tests/engine/test_diplomacy_manager.gd
+++ b/tests/engine/test_diplomacy_manager.gd
@@ -1078,6 +1078,8 @@ func test_recognize_suzerainty_success() -> void:
 	patron.prestige = 0
 	var rel := dm.get_or_create_relation(gs, "judaism", "western_christianity")
 	rel.theological_trust = 45.0  # >40 OK
+	# Klient NPC zgadza się dopiero zagrożony (spec 23 etap 6a).
+	dm.get_or_create_relation(gs, "judaism", "zoroastrianism").military_tension = DiplomacyManager.VASSAL_THREAT_TENSION
 	var ok := dm.recognize_suzerainty(gs, "judaism", "western_christianity")
 	assert_true(ok, "akceptacja przy A<80, trust>40, brak wojny")
 	assert_eq(client.suzerain_id, "western_christianity")
@@ -1542,8 +1544,11 @@ func test_integration_vassalage_lifecycle() -> void:
 	var rel := dm.get_or_create_relation(gs, "judaism", "western_christianity")
 	rel.theological_trust = 60.0
 
-	# 2. Uznanie Zwierzchnictwa
+	# 2. Uznanie Zwierzchnictwa; klient NPC zgadza się dopiero zagrożony (spec 23 etap 6a)
+	var threat := dm.get_or_create_relation(gs, "judaism", "zoroastrianism")
+	threat.military_tension = DiplomacyManager.VASSAL_THREAT_TENSION
 	assert_true(dm.recognize_suzerainty(gs, "judaism", "western_christianity"), "krok 1: uznanie")
+	threat.military_tension = 0.0
 	assert_eq(client.suzerain_id, "western_christianity")
 	assert_eq(patron.prestige, 200 + DiplomacyManager.SUZERAINTY_PATRON_PRESTIGE_GAIN, "patron +20 prestiżu")
 
@@ -2129,7 +2134,10 @@ func test_suzerainty_plus_drift_unlocks_partial_economy() -> void:
 	islam.prestige = 100
 	# Re-pin trust (drift mógł zmienić)
 	rel.theological_trust = 50.0
-	var ok := dm.recognize_suzerainty(gs, "western_christianity", "islam")
+	# Na sztucznej mapie z 6 prowincjami partię zakończyła już dominacja, a bramka odmawia po końcu gry.
+	gs.game_outcome = null
+	# Klientem jest gracz, więc nie obowiązują warunki interesu klienta NPC (spec 23 etap 6a).
+	var ok := dm.recognize_suzerainty(gs, "islam", "western_christianity")
 	assert_true(ok, "Suzerainty powinien przejść (trust>40)")
 	# Suzerainty add'uje +20 → 50
 	assert_almost_eq(rel.economic_cooperation, 50.0, 0.001, "Suzerainty bonus addytywny do drift baseline")
diff --git a/tests/engine/test_interdicts.gd b/tests/engine/test_interdicts.gd
index 7d4c881..3e462f5 100644
--- a/tests/engine/test_interdicts.gd
+++ b/tests/engine/test_interdicts.gd
@@ -402,7 +402,11 @@ func test_patron_releases_only_its_own_vassal_for_free() -> void:
 	assert_eq(_prestige(gs, ISLAM), 1000)
 	assert_false(dm.release_vassal(gs, ISLAM, COPTS))
 
+# Koptowie (NPC) zgadzają się na patronat islamu: ma ponad dwa razy więcej prowincji, a im grożą Religie Arabskie.
 func _trusting_pair(gs: Node) -> RelationState:
+	for province: Province in gs.province_graph.provinces_with_owner(EAST):
+		province.owner = ISLAM
+	_tension(gs, COPTS, "arabian_paganism", DiplomacyManager.VASSAL_THREAT_TENSION)
 	gs.get_religion(COPTS).axes["A"] = 50.0
 	var rel := _tension(gs, ISLAM, COPTS, 50.0)
 	rel.theological_trust = 100.0
diff --git a/tests/engine/test_npc_consent.gd b/tests/engine/test_npc_consent.gd
index 6b10ae0..797641a 100644
--- a/tests/engine/test_npc_consent.gd
+++ b/tests/engine/test_npc_consent.gd
@@ -127,3 +127,91 @@ func test_a_second_alliance_costs_nothing_because_it_is_refused() -> void:
 	assert_false(dm.declare_alliance(gs, WEST, ISLAM))
 	assert_eq(_prestige(gs, ISLAM), 970)
 	assert_eq(_prestige(gs, WEST), 1000)
+
+# === Wasalstwo ===
+
+# Koptowie (3 prowincje) pod patronatem Bizancjum (8), zagrożeni przez Religie Arabskie.
+func _threatened_copts(player_id: String) -> Node:
+	var gs := _state(player_id)
+	_rel(gs, COPTS, EAST, 40.1, 0.0)
+	_rel(gs, COPTS, ARABS, 0.0, 70.0)
+	return gs
+
+func test_npc_accepts_a_patron_only_when_weaker_and_threatened() -> void:
+	var gs := _threatened_copts(ISLAM)
+	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "")
+	var threat := _rel(gs, COPTS, ARABS, 0.0, 69.9)
+	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "npc_threat")
+	_rel(gs, COPTS, EAST, 40.1, 49.0)
+	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "npc_threat", "patron sam nie jest zagrożeniem")
+	var war := _add_war(gs, COPTS, ARABS)
+	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "", "wojna z kimś innym wystarcza, także zaczepna")
+	gs.active_wars.erase(war)
+	threat.military_tension = 90.0
+	gs.get_religion(ARABS).defeated_at_turn = 1
+	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "npc_threat", "przegrana religia nie zagraża")
+
+func test_npc_client_needs_a_patron_twice_as_big() -> void:
+	var gs := _threatened_copts(ISLAM)
+	var east: Array = gs.province_graph.provinces_with_owner(EAST)
+	for i in 2:
+		east[i].owner = WEST
+	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "", "6 do 3")
+	east[2].owner = WEST
+	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "npc_advantage", "5 do 3")
+
+func test_npc_patron_refuses_only_a_hostile_client() -> void:
+	var gs := _threatened_copts(COPTS)
+	var rel := _rel(gs, COPTS, EAST, 40.1, 49.9)
+	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "")
+	rel.military_tension = 50.0
+	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "npc_tension")
+
+func test_the_player_judges_its_own_interest() -> void:
+	# Gracz jako klient: bez przewagi patrona i bez zagrożenia.
+	var gs := _state(EAST)
+	_rel(gs, EAST, COPTS, 40.1, 0.0)
+	assert_eq(dm.suzerainty_block_reason(gs, EAST, COPTS), "")
+	# Gracz jako patron: napięcie go nie wiąże.
+	gs = _threatened_copts(EAST)
+	_rel(gs, COPTS, EAST, 40.1, 90.0)
+	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "")
+	# Pokonany gracz tylko obserwuje, więc nikogo nie przyjmie.
+	gs.get_religion(EAST).defeated_at_turn = 1
+	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "target_defeated")
+
+func test_suzerainty_gate_names_the_hard_reasons() -> void:
+	var gs := _threatened_copts(ISLAM)
+	assert_eq(dm.suzerainty_block_reason(gs, COPTS, COPTS), "invalid")
+	_rel(gs, COPTS, EAST, 40.0)
+	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "trust")
+	gs.get_religion(COPTS).axes["A"] = 80.0
+	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "dogmatism")
+	_add_war(gs, EAST, COPTS)
+	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "at_war")
+	gs.get_religion(COPTS).suzerain_id = ISLAM
+	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "has_patron")
+	gs.game_outcome = GameOutcome.new()
+	assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "game_over")
+
+func test_nobody_becomes_the_patron_of_its_own_patron() -> void:
+	var gs := _threatened_copts(EAST)
+	_rel(gs, EAST, ISLAM, 80.0)
+	gs.get_religion(COPTS).suzerain_id = EAST
+	assert_eq(dm.suzerainty_block_reason(gs, EAST, COPTS), "loop")
+	gs.get_religion(ISLAM).suzerain_id = COPTS
+	assert_eq(dm.suzerainty_block_reason(gs, EAST, ISLAM), "loop", "także przez pośrednika")
+	assert_false(dm.recognize_suzerainty(gs, EAST, ISLAM))
+	assert_eq(gs.get_religion(EAST).suzerain_id, "")
+
+func test_vassal_council_with_a_defeated_vassal_is_refused_but_release_works() -> void:
+	var gs := _state()
+	gs.get_religion(ISLAM).axes["B"] = 80.0
+	gs.get_religion(COPTS).suzerain_id = ISLAM
+	assert_eq(dm.vassal_council_block_reason(gs, ISLAM, COPTS), "")
+	assert_eq(dm.vassal_council_block_reason(gs, ISLAM, EAST), "not_vassal")
+	gs.get_religion(COPTS).defeated_at_turn = 1
+	assert_eq(dm.vassal_council_block_reason(gs, ISLAM, COPTS), "target_defeated")
+	assert_false(dm.vassal_council(gs, ISLAM, COPTS, "A", 5.0))
+	assert_eq(_prestige(gs, ISLAM), 1000)
+	assert_true(dm.release_vassal(gs, ISLAM, COPTS))
```

- [ ] **Step 2:** Uruchom te trzy pliki — FAIL: 7 nowych testów wasalstwa, a `test_diplomacy_manager.gd` i `test_interdicts.gd` się nie parsują (brak `VASSAL_THREAT_TENSION`).
- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/DiplomacyManager.gd b/scripts/engine/DiplomacyManager.gd
index e327070..2742a88 100644
--- a/scripts/engine/DiplomacyManager.gd
+++ b/scripts/engine/DiplomacyManager.gd
@@ -72,6 +72,8 @@ const EKSKLUZYWIZM_FACTION_TENSION_BUMP := 10.0
 # --- Stałe Wasalstwa (Plan 06) ---
 const SUZERAINTY_DOGMATYZM_BLOCK := 80.0	   # A>=80 blokuje uznanie zwierzchnictwa (spec 03 sek.3)
 const SUZERAINTY_TRUST_THRESHOLD := 40.0	   # trust>40 wymagane
+const VASSAL_PROVINCE_RATIO := 2			   # klient NPC: patron ma co najmniej tyle razy więcej prowincji
+const VASSAL_THREAT_TENSION := 70.0		   # klient NPC: takie napięcie z kimś innym niż patron to zagrożenie
 const SUZERAINTY_PATRON_PRESTIGE_GAIN := 20	   # one-time bonus prestiżu patrona
 const SUZERAINTY_ECON_GAIN := 20.0			   # one-time bonus economic_cooperation
 const RENOUNCE_PRESTIGE_LOSS := 10
@@ -571,32 +573,70 @@ func _axis_trust_gain_modifier(religion: Religion) -> float:
 	return 1.0
 
 # --- Akcje wasalstwa (Plan 06) ---
-# Klient inicjuje — kolejność: (client, patron). Asymetryczne z vassal_council.
-func recognize_suzerainty(state: Node, client_id: String, patron_id: String) -> bool:
+
+# Zagrożenie przez kogoś innego niż except_id: trwająca wojna albo wysokie napięcie.
+# Religia, która przegrała, nikomu już nie zagraża.
+func is_threatened(state: Node, religion_id: String, except_id: String = "") -> bool:
+	var wm := WarManager.new()
+	for other: Religion in state.all_religions():
+		if other.id in [religion_id, except_id] or other.defeated_at_turn != -1:
+			continue
+		if wm.find_war(religion_id, other.id, state) != null \
+				or get_or_create_relation(state, religion_id, other.id).military_tension >= VASSAL_THREAT_TENSION:
+			return true
+	return false
+
+# "" = można zawrzeć; inaczej "invalid" | "game_over" | "target_defeated" (któraś ze stron) | "has_patron" | "loop"
+# | "at_war" | "dogmatism" | "trust", a gdy odmawia NPC: "npc_advantage" | "npc_threat" (klient) | "npc_tension" (patron).
+# Kto proponuje, nie ma znaczenia. Gracz o swoją stronę dba sam, więc odmowa dotyczy tylko NPC.
+func suzerainty_block_reason(state: Node, client_id: String, patron_id: String) -> String:
 	var client: Religion = state.get_religion(client_id)
 	var patron: Religion = state.get_religion(patron_id)
-	if client == null or patron == null:
-		return false
-	# Religia nie może być własnym patronem
-	if client_id == patron_id:
-		return false
-	# Klient nie może mieć już patrona (spec 07 sek.2)
+	if client == null or patron == null or client_id == patron_id:
+		return "invalid"
+	if state.is_game_over():
+		return "game_over"
+	if client.defeated_at_turn != -1 or patron.defeated_at_turn != -1:
+		return "target_defeated"
 	if client.suzerain_id != "":
-		return false
-	# Blokada: Dogmatyzm >=80 (spec 03 sek.3 + spec 07 sek.2)
+		return "has_patron"
+	if _is_under(state, patron, client_id):
+		return "loop"
+	var wm := WarManager.new()
+	if wm.find_war(client_id, patron_id, state) != null:
+		return "at_war"
 	if client.get_axis("A") >= SUZERAINTY_DOGMATYZM_BLOCK:
-		return false
+		return "dogmatism"
 	var rel := get_or_create_relation(state, client_id, patron_id)
-	# Blokada: trust <=40 (spec 07 sek.2; próg ostry)
 	if rel.theological_trust <= SUZERAINTY_TRUST_THRESHOLD:
-		return false
-	# Blokada: aktywna wojna między stronami
-	for war: War in state.active_wars:
-		if war.state == "ENDED":
-			continue
-		if (war.attacker_id == client_id and war.defender_id == patron_id) or \
-		   (war.attacker_id == patron_id and war.defender_id == client_id):
+		return "trust"
+	if not wm.player_decides(client_id, state):
+		var graph: ProvinceGraph = state.province_graph
+		if graph.provinces_with_owner(patron_id).size() < VASSAL_PROVINCE_RATIO * graph.provinces_with_owner(client_id).size():
+			return "npc_advantage"
+		if not is_threatened(state, client_id, patron_id):
+			return "npc_threat"
+	if not wm.player_decides(patron_id, state) and rel.military_tension >= CONSENT_TENSION_LIMIT:
+		return "npc_tension"
+	return ""
+
+# Czy religia podlega other_id, także przez innych patronów. Licznik chroni przed pętlą w uszkodzonym stanie.
+func _is_under(state: Node, religion: Religion, other_id: String) -> bool:
+	for i in state.all_religions().size():
+		if religion == null or religion.suzerain_id == "":
 			return false
+		if religion.suzerain_id == other_id:
+			return true
+		religion = state.get_religion(religion.suzerain_id)
+	return false
+
+# Kolejność: (client, patron). Asymetryczne z vassal_council.
+func recognize_suzerainty(state: Node, client_id: String, patron_id: String) -> bool:
+	if suzerainty_block_reason(state, client_id, patron_id) != "":
+		return false
+	var client: Religion = state.get_religion(client_id)
+	var patron: Religion = state.get_religion(patron_id)
+	var rel := get_or_create_relation(state, client_id, patron_id)
 	client.suzerain_id = patron_id
 	if suzerainty_bonus_wait(state, rel) == 0:
 		rel.suzerainty_bonus_turn = state.current_turn
@@ -648,28 +688,28 @@ func _end_vassalage(state: Node, client: Religion) -> void:
 	if state.defeat_progress.has(client.id):
 		state.defeat_progress[client.id]["vassalage_turns"] = 0
 
+# "" = można zwołać; inaczej powód z _parties_block_reason | "not_vassal" | "hierarchy" | "cooldown" | "prestige".
+func vassal_council_block_reason(state: Node, patron_id: String, client_id: String) -> String:
+	var parties := _parties_block_reason(state, patron_id, client_id)
+	if parties != "":
+		return parties
+	if state.get_religion(client_id).suzerain_id != patron_id:
+		return "not_vassal"
+	var patron: Religion = state.get_religion(patron_id)
+	if patron.get_axis("B") <= VASSAL_COUNCIL_HIERARCHIA_THRESHOLD:
+		return "hierarchy"
+	if state.current_turn <= get_or_create_relation(state, patron_id, client_id).vassal_council_cooldown_until:
+		return "cooldown"
+	return "prestige" if patron.prestige < VASSAL_COUNCIL_PRESTIGE_COST else ""
+
 # Patron inicjuje — kolejność: (patron, client). Asymetryczne z recognize_suzerainty.
 func vassal_council(state: Node, patron_id: String, client_id: String, axis: String, delta: float) -> bool:
-	var patron: Religion = state.get_religion(patron_id)
-	var client: Religion = state.get_religion(client_id)
-	if patron == null or client == null:
-		return false
 	# Spec 07 sek.2: bez kierunku ustępstwa akcja nic nie robi
-	if is_zero_approx(delta):
-		return false
-	# Klient musi być wasalem TEGO patrona
-	if client.suzerain_id != patron_id:
-		return false
-	# Blokada: Hierarchia patrona <=75 (spec 03 sek.3: B>75)
-	if patron.get_axis("B") <= VASSAL_COUNCIL_HIERARCHIA_THRESHOLD:
+	if is_zero_approx(delta) or vassal_council_block_reason(state, patron_id, client_id) != "":
 		return false
+	var patron: Religion = state.get_religion(patron_id)
+	var client: Religion = state.get_religion(client_id)
 	var rel := get_or_create_relation(state, patron_id, client_id)
-	# Blokada: cooldown
-	if state.current_turn <= rel.vassal_council_cooldown_until:
-		return false
-	# Blokada: koszt prestiżu
-	if patron.prestige < VASSAL_COUNCIL_PRESTIGE_COST:
-		return false
 	# Delta clampowana z zachowaniem znaku (jak w ecumenical_council)
 	var sign_val := signf(delta)
 	var clamped_abs := clampf(absf(delta), VASSAL_COUNCIL_MIN_AXIS_DELTA, VASSAL_COUNCIL_MAX_AXIS_DELTA)
```

- [ ] **Step 4:** `TEST` — PASS, 83 / 1248.
- [ ] **Step 5:** `git add` czterech plików, commit `feat: zgoda NPC na wasalstwo (spec 23)`.

## Chunk 3: sobór i misjonarze

### Task 6: sobór ekumeniczny

**Files:** Modify `scripts/engine/DiplomacyManager.gd`, `scripts/engine/RelationState.gd`, `scripts/engine/AIManager.gd`, `scripts/ui/world/ActionPanel.gd`; Test `tests/engine/test_npc_consent.gd`, `tests/engine/test_diplomacy_manager.gd`, `tests/ui/test_action_panel.gd`

- `ecumenical_council` traci parametr `delta`: wielkość wynika z `council_shift`.
- `council_block_reason` bez osi odpowiada, czy sobór da się zwołać na którejkolwiek; z osią sprawdza też ją.
- `AIManager.net_support` staje się statyczna i publiczna: tę samą wagę frakcji stosuje już decyzja NPC o ideach.
- Do Tasku 9 zostaje stary wybór z wielkością, której silnik nie używa.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/engine/test_diplomacy_manager.gd b/tests/engine/test_diplomacy_manager.gd
index 01bbc90..4d5d12a 100644
--- a/tests/engine/test_diplomacy_manager.gd
+++ b/tests/engine/test_diplomacy_manager.gd
@@ -534,160 +534,30 @@ func test_axis_trust_gain_modifier_synkretyzm_at_high_threshold() -> void:
 
 # --- Sobór Ekumeniczny ---
 
-func test_ecumenical_council_success() -> void:
+# Reguły soboru i zgodę NPC sprawdza test_npc_consent.gd; tu zostają modyfikatory z osi.
+# Zachód różni się od islamu osią A.
+func _council_state(b: float, c: float) -> Node:
 	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	var src: Religion = gs.get_religion("islam")
-	src.prestige = 50
-	_pin_axes(src, 50.0, 50.0, 50.0, 50.0)	# C=50, Synkretyzm 50 (>40)
-	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
-	rel.theological_trust = 65.0
-	rel.military_tension = 20.0
-	var initial_a := src.get_axis("A")
-	var ok := dm.ecumenical_council(gs, "islam", "western_christianity", "A", 5.0)
-	assert_true(ok)
-	assert_eq(src.prestige, 20)	 # 50 - 30
-	assert_almost_eq(src.get_axis("A"), initial_a + 5.0, 0.001)
-	assert_almost_eq(rel.theological_trust, 80.0, 0.001)  # 65 + 15
-	assert_almost_eq(rel.military_tension, 10.0, 0.001)	 # 20 - 10
-
-func test_ecumenical_council_clamps_delta_to_min() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	var src: Religion = gs.get_religion("islam")
-	src.prestige = 50
-	_pin_axes(src, 50.0, 50.0, 50.0, 50.0)
-	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
-	rel.theological_trust = 65.0
-	var initial_a := src.get_axis("A")
-	var ok := dm.ecumenical_council(gs, "islam", "western_christianity", "A", 1.0)
-	assert_true(ok)
-	assert_almost_eq(src.get_axis("A"), initial_a + 3.0, 0.001)	 # 1.0 → 3.0 (min)
-
-func test_ecumenical_council_clamps_delta_to_max() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	var src: Religion = gs.get_religion("islam")
-	src.prestige = 50
-	_pin_axes(src, 50.0, 50.0, 50.0, 50.0)
-	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
-	rel.theological_trust = 65.0
-	var initial_a := src.get_axis("A")
-	var ok := dm.ecumenical_council(gs, "islam", "western_christianity", "A", 20.0)
-	assert_true(ok)
-	assert_almost_eq(src.get_axis("A"), initial_a + 8.0, 0.001)	 # 20 → 8 (max)
-
-func test_ecumenical_council_negative_delta_preserves_sign() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	var src: Religion = gs.get_religion("islam")
-	src.prestige = 50
-	_pin_axes(src, 50.0, 50.0, 50.0, 50.0)
-	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
-	rel.theological_trust = 65.0
-	var initial_a := src.get_axis("A")
-	var ok := dm.ecumenical_council(gs, "islam", "western_christianity", "A", -5.0)
-	assert_true(ok)
-	assert_almost_eq(src.get_axis("A"), initial_a - 5.0, 0.001)
-
-func test_ecumenical_council_fails_low_trust() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	var src: Religion = gs.get_religion("islam")
-	src.prestige = 50
-	_pin_axes(src, 50.0, 50.0, 50.0, 50.0)
-	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
-	rel.theological_trust = 40.0  # <60
-	var ok := dm.ecumenical_council(gs, "islam", "western_christianity", "A", 5.0)
-	assert_false(ok)
-	assert_eq(src.prestige, 50)
-
-func test_ecumenical_council_fails_low_synkretyzm() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	var src: Religion = gs.get_religion("islam")
-	src.prestige = 50
-	_pin_axes(src, 50.0, 50.0, 30.0, 50.0)	# C=30 → Synkretyzm <40
-	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
-	rel.theological_trust = 65.0
-	var ok := dm.ecumenical_council(gs, "islam", "western_christianity", "A", 5.0)
-	assert_false(ok)
-
-func test_ecumenical_council_fails_high_tension() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
 	var src: Religion = gs.get_religion("islam")
-	src.prestige = 50
-	_pin_axes(src, 50.0, 50.0, 50.0, 50.0)
-	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
-	rel.theological_trust = 65.0
-	rel.military_tension = 90.0	 # >85
-	var ok := dm.ecumenical_council(gs, "islam", "western_christianity", "A", 5.0)
-	assert_false(ok)
-
-func test_ecumenical_council_fails_active_war() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	var src: Religion = gs.get_religion("islam")
-	src.prestige = 50
-	_pin_axes(src, 50.0, 50.0, 50.0, 50.0)
-	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
-	rel.theological_trust = 65.0
-	var war := War.new()
-	war.attacker_id = "islam"
-	war.defender_id = "western_christianity"
-	war.state = "BATTLING"
-	gs.active_wars.append(war)
-	var ok := dm.ecumenical_council(gs, "islam", "western_christianity", "A", 5.0)
-	assert_false(ok)
-
-func test_ecumenical_council_fails_insufficient_prestige() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	var src: Religion = gs.get_religion("islam")
-	src.prestige = 20  # <30
-	_pin_axes(src, 50.0, 50.0, 50.0, 50.0)
-	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
-	rel.theological_trust = 65.0
-	var ok := dm.ecumenical_council(gs, "islam", "western_christianity", "A", 5.0)
-	assert_false(ok)
+	src.prestige = 100
+	_pin_axes(src, 50.0, b, c, 50.0)
+	var dst: Religion = gs.get_religion("western_christianity")
+	_pin_axes(dst, 70.0, 50.0, 50.0, 50.0)
+	dst.factions.clear()	# bez frakcji nikt się nie sprzeciwia
+	DiplomacyManager.new().get_or_create_relation(gs, "islam", "western_christianity").theological_trust = 65.0
+	return gs
 
 func test_ecumenical_council_hierarchia_discount() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	var src: Religion = gs.get_religion("islam")
-	src.prestige = 30
-	_pin_axes(src, 50.0, 70.0, 50.0, 50.0)	# B=70 → Hierarchia, koszt 30*0.8=24
-	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
-	rel.theological_trust = 65.0
-	var ok := dm.ecumenical_council(gs, "islam", "western_christianity", "A", 5.0)
-	assert_true(ok)
-	assert_eq(src.prestige, 6)	# 30 - 24
+	var gs := _council_state(70.0, 50.0)	# B=70 → Hierarchia
+	assert_true(DiplomacyManager.new().ecumenical_council(gs, "islam", "western_christianity", "A"))
+	assert_eq(gs.get_religion("islam").prestige, 79)	# 100 - 30 × 0,8 × 1,5 (brak kontaktu) + 15
 
 func test_ecumenical_council_synkretyzm_trust_bonus() -> void:
-	var gs := _make_state()
+	var gs := _council_state(50.0, 80.0)	# C=80 → Synkretyzm wysoki (1.35x)
 	var dm := DiplomacyManager.new()
-	var src: Religion = gs.get_religion("islam")
-	src.prestige = 50
-	_pin_axes(src, 50.0, 50.0, 80.0, 50.0)	# C=80 → Synkretyzm wysoki (1.35x)
-	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
-	rel.theological_trust = 65.0
-	var ok := dm.ecumenical_council(gs, "islam", "western_christianity", "A", 5.0)
-	assert_true(ok)
+	assert_true(dm.ecumenical_council(gs, "islam", "western_christianity", "A"))
 	# trust gain = 15 * 1.35 = 20.25
-	assert_almost_eq(rel.theological_trust, 65.0 + 20.25, 0.001)
-
-func test_ecumenical_council_fails_zero_delta() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	var src: Religion = gs.get_religion("islam")
-	src.prestige = 50
-	_pin_axes(src, 50.0, 50.0, 50.0, 50.0)
-	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
-	rel.theological_trust = 65.0
-	var ok := dm.ecumenical_council(gs, "islam", "western_christianity", "A", 0.0)
-	assert_false(ok)
-	assert_eq(src.prestige, 50)
+	assert_almost_eq(dm.get_or_create_relation(gs, "islam", "western_christianity").theological_trust, 65.0 + 20.25, 0.001)
 
 # --- Misjonarze Wymienni (akcja) ---
 
@@ -1009,16 +879,18 @@ func test_integration_council_missionaries_coalition_lifecycle() -> void:
 	islam.prestige = 200
 	_pin_axes(islam, 50.0, 50.0, 50.0, 50.0)
 	var chr_zach: Religion = gs.get_religion("western_christianity")
-	# A=70 (NIE Dogmatyzm bo nie >70 strict), różnica A=20 zapewnia generację Idei nawet po Sobór
-	_pin_axes(chr_zach, 70.0, 50.0, 50.0, 50.0)
+	# Sobór zbliża obie strony o 8, więc różnica 30 zostawia 14: dość na ideę od misjonarzy (próg 10)
+	_pin_axes(chr_zach, 80.0, 50.0, 50.0, 50.0)
+	chr_zach.factions.clear()	# bez frakcji nikt się nie sprzeciwia soborowi
 	var rel_islam_chr := dm.get_or_create_relation(gs, "islam", "western_christianity")
 	rel_islam_chr.theological_trust = 65.0
 	rel_islam_chr.military_tension = 20.0
 
-	# 1. Sobór Ekumeniczny: islam shift A +5 (po Sobór: A=55, diff od chr=15 — dalej ≥10 dla Idea)
-	var sobor_ok := dm.ecumenical_council(gs, "islam", "western_christianity", "A", 5.0)
-	assert_true(sobor_ok, "Sobór powinien przejść (trust=65>60, Synkr=50>40, brak wojny)")
-	assert_almost_eq(islam.get_axis("A"), 55.0, 0.001)
+	# 1. Sobór Ekumeniczny: islam A 50 → 58, Zachód 80 → 72
+	var sobor_ok := dm.ecumenical_council(gs, "islam", "western_christianity", "A")
+	assert_true(sobor_ok, "Sobór powinien przejść (zaufanie 65, Synkretyzm 50, brak wojny)")
+	assert_almost_eq(islam.get_axis("A"), 58.0, 0.001)
+	assert_almost_eq(chr_zach.get_axis("A"), 72.0, 0.001)
 	assert_almost_eq(rel_islam_chr.theological_trust, 80.0, 0.001)	# 65 + 15
 
 	# 2. Misjonarze Wymienni: islam ↔ western_christianity (trust=80>30, nie Eksklu, napięcie 10 po Sobór)
@@ -1055,7 +927,7 @@ func test_integration_council_missionaries_coalition_lifecycle() -> void:
 
 	# 7a. Misjonarze wrócili
 	assert_eq(gs.missionary_missions.size(), 0, "misje powinny się zakończyć po 3 turach")
-	# 7b. Idea gracza w pending_ideas (diff A=15 ≥ IDEA_MIN_AXIS_DIFF=10); NPC rozstrzyga swoją od razu
+	# 7b. Idea gracza w pending_ideas (diff A=14 ≥ IDEA_MIN_AXIS_DIFF=10); NPC rozstrzyga swoją od razu
 	assert_eq(gs.pending_ideas.size(), 1, "idea od misjonarzy trafia do gracza")
 	# 7c. Koalicja przeciw islam istnieje
 	assert_eq(gs.active_coalitions.size(), 1, "koalicja powinna powstać przy threat=60")
diff --git a/tests/engine/test_npc_consent.gd b/tests/engine/test_npc_consent.gd
index 797641a..0ef98cc 100644
--- a/tests/engine/test_npc_consent.gd
+++ b/tests/engine/test_npc_consent.gd
@@ -215,3 +215,88 @@ func test_vassal_council_with_a_defeated_vassal_is_refused_but_release_works() -
 	assert_false(dm.vassal_council(gs, ISLAM, COPTS, "A", 5.0))
 	assert_eq(_prestige(gs, ISLAM), 1000)
 	assert_true(dm.release_vassal(gs, ISLAM, COPTS))
+
+# === Sobór ekumeniczny ===
+
+# Islam zwołuje, Bizancjum różni się tylko osią A; jedna frakcja Bizancjum popiera dany kierunek na A.
+func _council_state(gap: float, direction: int = 0) -> Node:
+	var gs := _state()
+	var east: Religion = gs.get_religion(EAST)
+	east.axes["A"] = 50.0 + gap
+	var faction := Faction.new()
+	faction.influence = 1.0
+	if direction != 0:
+		faction.axis_preferences = [{"axis": "A", "direction": direction}]
+	east.factions = [faction]
+	_rel(gs, ISLAM, EAST, 40.1, 20.0)
+	return gs
+
+func test_council_moves_both_sides_toward_each_other() -> void:
+	# [różnica, przesunięcie każdej strony]
+	for row: Array in [[6.0, 3.0], [10.0, 5.0], [16.0, 8.0], [40.0, 8.0], [-10.0, -5.0], [-40.0, -8.0]]:
+		var gs := _council_state(row[0])
+		assert_true(dm.ecumenical_council(gs, ISLAM, EAST, "A"), str(row))
+		assert_almost_eq(gs.get_religion(ISLAM).get_axis("A"), 50.0 + row[1], 0.001, str(row))
+		assert_almost_eq(gs.get_religion(EAST).get_axis("A"), 50.0 + row[0] - row[1], 0.001, str(row))
+	for gap: float in [0.0, 5.9, -5.9]:
+		assert_eq(dm.council_block_reason(_council_state(gap), ISLAM, EAST, "A"), "axis_gap", str(gap))
+
+func test_council_pays_first_and_rewards_both() -> void:
+	var gs := _council_state(20.0)
+	var rel := _rel(gs, ISLAM, EAST, 40.1, 20.0)
+	gs.get_religion(ISLAM).prestige = DiplomacyManager.COUNCIL_PRESTIGE_COST - 1
+	assert_eq(dm.council_block_reason(gs, ISLAM, EAST, "A"), "prestige", "nagroda nie opłaca soboru")
+	gs.get_religion(ISLAM).prestige = DiplomacyManager.COUNCIL_PRESTIGE_COST
+	assert_true(dm.ecumenical_council(gs, ISLAM, EAST, "A"))
+	assert_eq(_prestige(gs, ISLAM), 15)
+	assert_eq(_prestige(gs, EAST), 1015)
+	assert_almost_eq(rel.theological_trust, 55.1, 0.001)
+	assert_almost_eq(rel.military_tension, 10.0, 0.001)
+
+func test_council_repeats_for_the_pair_after_ten_turns() -> void:
+	var gs := _council_state(60.0)
+	gs.current_turn = 30
+	assert_true(dm.ecumenical_council(gs, ISLAM, EAST, "A"))
+	for row: Array in [[30, "repeat"], [39, "repeat"], [40, ""]]:
+		gs.current_turn = row[0]
+		assert_eq(dm.council_block_reason(gs, ISLAM, EAST), row[1], "tura %d" % row[0])
+		assert_eq(dm.council_block_reason(gs, EAST, ISLAM), row[1], "druga strona, tura %d" % row[0])
+
+func test_council_gate_names_the_reason() -> void:
+	var gs := _council_state(20.0)
+	var rel := _rel(gs, ISLAM, EAST, 40.1, 49.9)
+	gs.get_religion(ISLAM).axes["C"] = 35.0
+	assert_eq(dm.council_block_reason(gs, ISLAM, EAST, "A"), "")
+	assert_eq(dm.council_block_reason(gs, ISLAM, EAST, "X"), "invalid")
+	assert_false(dm.ecumenical_council(gs, ISLAM, EAST, ""))
+	rel.military_tension = 50.0
+	assert_eq(dm.council_block_reason(gs, ISLAM, EAST, "A"), "npc_tension")
+	rel.theological_trust = 40.0
+	assert_eq(dm.council_block_reason(gs, ISLAM, EAST, "A"), "trust")
+	gs.get_religion(ISLAM).axes["C"] = 34.9
+	assert_eq(dm.council_block_reason(gs, ISLAM, EAST, "A"), "syncretism")
+	var war := _add_war(gs, EAST, ISLAM)
+	assert_eq(dm.council_block_reason(gs, ISLAM, EAST, "A"), "at_war")
+	gs.active_wars.erase(war)
+	gs.get_religion(EAST).defeated_at_turn = 1
+	assert_eq(dm.council_block_reason(gs, ISLAM, EAST, "A"), "target_defeated")
+
+func test_npc_refuses_a_shift_against_its_factions() -> void:
+	# Bizancjum ma A 70 i zeszłoby w dół.
+	for row: Array in [[-1, ""], [0, ""], [1, "npc_axis"]]:
+		var gs := _council_state(20.0, row[0])
+		assert_eq(dm.council_block_reason(gs, ISLAM, EAST, "A"), row[1], str(row))
+		assert_eq(dm.council_block_reason(gs, ISLAM, EAST), row[1], "bez osi %s" % str(row))
+		# Gdy zwołuje NPC, a decyduje gracz, jego frakcje i napięcie poniżej 85 nie są przeszkodą.
+		gs.player_religion_id = EAST
+		_rel(gs, ISLAM, EAST, 40.1, DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE)
+		assert_eq(dm.council_block_reason(gs, ISLAM, EAST, "A"), "", "gracz %s" % str(row))
+		_rel(gs, ISLAM, EAST, 40.1, DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE + 1.0)
+		assert_eq(dm.council_block_reason(gs, ISLAM, EAST, "A"), "tension")
+
+func test_another_axis_can_still_open_the_council() -> void:
+	var gs := _council_state(20.0, 1)
+	gs.get_religion(EAST).axes["D"] = 80.0
+	assert_eq(dm.council_block_reason(gs, ISLAM, EAST, "A"), "npc_axis")
+	assert_eq(dm.council_block_reason(gs, ISLAM, EAST), "")
+	assert_true(dm.ecumenical_council(gs, ISLAM, EAST, "D"))
diff --git a/tests/ui/test_action_panel.gd b/tests/ui/test_action_panel.gd
index 4780e34..0142734 100644
--- a/tests/ui/test_action_panel.gd
+++ b/tests/ui/test_action_panel.gd
@@ -198,7 +198,8 @@ func test_picker_execute_invokes_ecu_council():
 	var player: Religion = state.get_player_religion()
 	player.prestige = 100
 	player.axes["C"] = 60.0
-	player.axes["B"] = 50.0	 # B≤60 → _axis_cost_modifier=1.0, cost == COUNCIL_PRESTIGE_COST nominalnie
+	player.axes["B"] = 50.0	 # B≤60: bez zniżki
+	state.get_religion("western_christianity").factions.clear()	# nikt się nie sprzeciwia
 	var dm := DiplomacyManager.new()
 	var rel := dm.get_or_create_relation(state, "islam", "western_christianity")
 	rel.theological_trust = 70.0
@@ -207,7 +208,8 @@ func test_picker_execute_invokes_ecu_council():
 	p._picker.get_node("%CButton").emit_signal("pressed")
 	p._picker.get_node("%DeltaPlus5Button").emit_signal("pressed")
 	p._picker.get_node("%ExecuteButton").emit_signal("pressed")
-	assert_eq(player.prestige, 70)	# 100 - 30 (cost nominalny przy B≤60)
+	assert_eq(player.prestige, 70)	# 100 - 30 × 1,5 (brak kontaktu) + 15
+	assert_almost_eq(player.get_axis("C"), 52.0, 0.001)
 
 const ACTION_BUTTONS: Array[String] = [
 	"AllianceButton", "InterdictButton", "MissionariesButton", "EcuCouncilButton",
```

- [ ] **Step 2:** Uruchom te trzy pliki — FAIL: `test_picker_execute_invokes_ecu_council`, a oba pliki silnika się nie parsują (za mało argumentów `ecumenical_council`).
- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/AIManager.gd b/scripts/engine/AIManager.gd
index 553c113..201b05d 100644
--- a/scripts/engine/AIManager.gd
+++ b/scripts/engine/AIManager.gd
@@ -36,10 +36,10 @@ func _init(injected_rng: RandomNumberGenerator = null) -> void:
 
 func decide_accept_idea(religion: Religion, idea: Idea) -> bool:
 	# Plan 18 §4.1: faction-weighted sum > 0 → accept.
-	return _net_support(religion, idea.axis, idea.delta) > 0.0
+	return net_support(religion, idea.axis, idea.delta) > 0.0
 
 # Σ faction.influence × (pref.direction × sign(delta)) po frakcjach z preferencją na tej osi.
-func _net_support(religion: Religion, axis: String, delta: float) -> float:
+static func net_support(religion: Religion, axis: String, delta: float) -> float:
 	var net_support: float = 0.0
 	var shift_direction: int = 1 if delta > 0.0 else -1
 	for faction: Faction in religion.factions:
@@ -55,7 +55,7 @@ func choose_defeat_option(religion: Religion, event: DefeatEvent) -> int:
 	var best := 0
 	var best_support := -INF
 	for i in event.options.size():
-		var support := _net_support(religion, event.options[i]["axis"], event.options[i]["delta"])
+		var support := net_support(religion, event.options[i]["axis"], event.options[i]["delta"])
 		if support > best_support:
 			best = i
 			best_support = support
diff --git a/scripts/engine/DiplomacyManager.gd b/scripts/engine/DiplomacyManager.gd
index 2742a88..a5d95ab 100644
--- a/scripts/engine/DiplomacyManager.gd
+++ b/scripts/engine/DiplomacyManager.gd
@@ -45,11 +45,13 @@ const SYNKRETYZM_TRUST_HIGH_MULTIPLIER := 1.35
 
 # --- Stałe Soboru Ekumenicznego (Plan 05) ---
 const COUNCIL_PRESTIGE_COST := 30
-const COUNCIL_TRUST_THRESHOLD := 60.0		   # trust >60 (próg progowy)
-const COUNCIL_SYNKRETYZM_THRESHOLD := 40.0	   # C>40 → Synkretyzm >40
-const COUNCIL_MIN_AXIS_DELTA := 3.0			   # min |delta| ustępstwa
-const COUNCIL_MAX_AXIS_DELTA := 8.0			   # max |delta| ustępstwa
+const COUNCIL_PRESTIGE_GAIN := 15			   # dla obu stron, po opłaceniu kosztu
+const COUNCIL_TRUST_THRESHOLD := 40.0		   # zaufanie powyżej
+const COUNCIL_SYNKRETYZM_THRESHOLD := 35.0	   # Synkretyzm zwołującego co najmniej
+const COUNCIL_MIN_AXIS_DELTA := 3.0			   # przesunięcie każdej ze stron…
+const COUNCIL_MAX_AXIS_DELTA := 8.0			   # …czyli różnica osi mniejsza niż 2 × minimum niczego nie zbliży
 const COUNCIL_TRUST_GAIN := 15.0
+const COUNCIL_REPEAT_TURNS := 10			   # po soborze w turze T ta sama para znowu od T+10
 const COUNCIL_TENSION_DROP := 10.0
 const BLOCK_TENSION_FOR_DIALOGUE := 85.0	   # napięcie >85 blokuje dialog
 
@@ -480,45 +482,81 @@ func peace_council(state: Node, religion_id: String) -> bool:
 	religion.war_weariness = clampf(religion.war_weariness - PEACE_COUNCIL_WEARINESS_DROP, 0.0, 100.0)
 	return true
 
-func ecumenical_council(state: Node, source_id: String, target_id: String, axis: String, delta: float) -> bool:
-	var source: Religion = state.get_religion(source_id)
+# Ile zwołujący przesunie się na osi ku drugiej stronie, ze znakiem; ta przesunie się o tyle samo naprzeciw.
+# Połowa różnicy, najwyżej COUNCIL_MAX_AXIS_DELTA; 0 = różnica za mała.
+func council_shift(state: Node, source_id: String, target_id: String, axis: String) -> float:
+	var half_gap: float = (state.get_religion(target_id).get_axis(axis) - state.get_religion(source_id).get_axis(axis)) / 2.0
+	if absf(half_gap) < COUNCIL_MIN_AXIS_DELTA:
+		return 0.0
+	return signf(half_gap) * minf(absf(half_gap), COUNCIL_MAX_AXIS_DELTA)
+
+# Sama oś, bez reszty warunków: "" | "invalid" | "axis_gap" | "npc_axis" (frakcje NPC są przeciw).
+func council_axis_block_reason(state: Node, source_id: String, target_id: String, axis: String) -> String:
 	var target: Religion = state.get_religion(target_id)
-	if source == null or target == null:
-		return false
-	# Spec sec.2: brak działania bez wybranego kierunku ustępstwa
-	if is_zero_approx(delta):
-		return false
-	# Blokada: Synkretyzm source ≤40 (spec sec.2 wymaga >40)
-	if source.get_axis("C") <= COUNCIL_SYNKRETYZM_THRESHOLD:
-		return false
+	if not target.axes.has(axis):
+		return "invalid"
+	var shift := council_shift(state, source_id, target_id, axis)
+	if is_zero_approx(shift):
+		return "axis_gap"
+	if not WarManager.new().player_decides(target_id, state) and AIManager.net_support(target, axis, -shift) < 0.0:
+		return "npc_axis"
+	return ""
+
+# "" = można zwołać (NPC się zgodzi albo gracz dostanie propozycję); inaczej powód z _parties_block_reason
+# | "at_war" | "syncretism" | "trust" | "repeat" | "tension" | "npc_tension" | powód z council_axis_block_reason | "prestige".
+# axis == "": czy da się zwołać sobór na którejkolwiek osi.
+func council_block_reason(state: Node, source_id: String, target_id: String, axis: String = "") -> String:
+	var parties := _parties_block_reason(state, source_id, target_id)
+	if parties != "":
+		return parties
+	var source: Religion = state.get_religion(source_id)
 	var rel := get_or_create_relation(state, source_id, target_id)
-	# Blokada: trust ≤60 (spec sec.2 wymaga >60)
+	var wm := WarManager.new()
+	if wm.find_war(source_id, target_id, state) != null:
+		return "at_war"
+	if source.get_axis("C") < COUNCIL_SYNKRETYZM_THRESHOLD:
+		return "syncretism"
 	if rel.theological_trust <= COUNCIL_TRUST_THRESHOLD:
+		return "trust"
+	if rel.council_turn != -1 and state.current_turn < rel.council_turn + COUNCIL_REPEAT_TURNS:
+		return "repeat"
+	if wm.player_decides(target_id, state):
+		if rel.military_tension > BLOCK_TENSION_FOR_DIALOGUE:
+			return "tension"
+	elif rel.military_tension >= CONSENT_TENSION_LIMIT:
+		return "npc_tension"
+	var axis_reason := _any_axis_block_reason(state, source_id, target_id) if axis == "" \
+			else council_axis_block_reason(state, source_id, target_id, axis)
+	if axis_reason != "":
+		return axis_reason
+	return "prestige" if source.prestige < action_cost(state, COUNCIL_PRESTIGE_COST, source_id, target_id) else ""
+
+func _any_axis_block_reason(state: Node, source_id: String, target_id: String) -> String:
+	var result := "axis_gap"
+	for axis: String in state.get_religion(source_id).axes:
+		var reason := council_axis_block_reason(state, source_id, target_id, axis)
+		if reason == "":
+			return ""
+		if reason == "npc_axis":
+			result = reason
+	return result
+
+func ecumenical_council(state: Node, source_id: String, target_id: String, axis: String) -> bool:
+	if axis == "" or council_block_reason(state, source_id, target_id, axis) != "":
 		return false
-	# Blokada: napięcie >85 (spec sec.1)
-	if rel.military_tension > BLOCK_TENSION_FOR_DIALOGUE:
-		return false
-	# Blokada: aktywna wojna między parą
-	for war: War in state.active_wars:
-		if war.state == "ENDED":
-			continue
-		if (war.attacker_id == source_id and war.defender_id == target_id) or \
-		   (war.attacker_id == target_id and war.defender_id == source_id):
-			return false
-	# Koszt z modyfikatorem Hierarchii
-	var cost := int(round(COUNCIL_PRESTIGE_COST * _axis_cost_modifier(source)))
-	if source.prestige < cost:
-		return false
-	# Delta clampowana do [MIN, MAX], znak zachowany
-	var sign_val := signf(delta)
-	var clamped_abs := clampf(absf(delta), COUNCIL_MIN_AXIS_DELTA, COUNCIL_MAX_AXIS_DELTA)
-	var final_delta := clamped_abs * sign_val
-	var gain_modifier := _axis_trust_gain_modifier(source)
-	source.add_prestige(-cost)
-	source.shift_axis(axis, final_delta)
-	var gain := COUNCIL_TRUST_GAIN * gain_modifier
-	rel.theological_trust = clampf(rel.theological_trust + gain, 0.0, 100.0)
+	var source: Religion = state.get_religion(source_id)
+	var target: Religion = state.get_religion(target_id)
+	var rel := get_or_create_relation(state, source_id, target_id)
+	var trust_gain := COUNCIL_TRUST_GAIN * _axis_trust_gain_modifier(source)	# przed przesunięciem osi
+	var shift := council_shift(state, source_id, target_id, axis)
+	source.add_prestige(-action_cost(state, COUNCIL_PRESTIGE_COST, source_id, target_id))
+	source.shift_axis(axis, shift)
+	target.shift_axis(axis, -shift)
+	for religion: Religion in [source, target]:
+		religion.add_prestige(COUNCIL_PRESTIGE_GAIN)
+	rel.theological_trust = clampf(rel.theological_trust + trust_gain, 0.0, 100.0)
 	rel.military_tension = clampf(rel.military_tension - COUNCIL_TENSION_DROP, 0.0, 100.0)
+	rel.council_turn = state.current_turn
 	return true
 
 func send_missionaries(state: Node, source_id: String, target_id: String) -> bool:
diff --git a/scripts/engine/RelationState.gd b/scripts/engine/RelationState.gd
index 2af6124..8b891ef 100644
--- a/scripts/engine/RelationState.gd
+++ b/scripts/engine/RelationState.gd
@@ -9,5 +9,6 @@ extends Resource
 @export var alliance_active: bool = false		 # Sojusz Obronny
 @export var vassal_council_cooldown_until: int = 0	  # anty-spam Soboru Wasalnego (per para)
 @export var war_ended_turn: int = -1			# tura końca ostatniej wojny tej pary; -1 = nie było
+@export var council_turn: int = -1			# tura ostatniego soboru ekumenicznego tej pary, kto by nie zwoływał; -1 = nie było
 @export var suzerainty_bonus_turn: int = -1	# tura ostatniej przyznanej premii za przyjęcie zwierzchnictwa; -1 = nie było
 @export var release_relief_turn: int = -1	# tura ostatniego spadku napięcia po zwolnieniu wasala; -1 = nie było
diff --git a/scripts/ui/world/ActionPanel.gd b/scripts/ui/world/ActionPanel.gd
index e09c642..28fc2ec 100644
--- a/scripts/ui/world/ActionPanel.gd
+++ b/scripts/ui/world/ActionPanel.gd
@@ -393,7 +393,7 @@ func _on_picker_executed(axis: String, delta: float) -> void:
 		return
 	var dm := DiplomacyManager.new()
 	if _pending_action == "sobor_ekum":
-		var _ok := dm.ecumenical_council(state, state.player_religion_id, target_id, axis, delta)
+		var _ok := dm.ecumenical_council(state, state.player_religion_id, target_id, axis)
 	elif _pending_action == "sobor_wasalski":
 		var _ok2 := dm.vassal_council(state, state.player_religion_id, target_id, axis, delta)
 	_pending_action = ""
```

- [ ] **Step 4:** `TEST` — PASS, 83 / 1244 (+6, −10).
- [ ] **Step 5:** `git add` siedmiu plików, commit `feat: sobór ekumeniczny zbliża obie strony (spec 23)`.

### Task 7: limity misjonarzy

**Files:** Modify `scripts/engine/DiplomacyManager.gd`; Test `tests/engine/test_npc_consent.gd`, `tests/engine/test_diplomacy_manager.gd`

- [ ] **Step 1: testy**

```diff
diff --git a/tests/engine/test_diplomacy_manager.gd b/tests/engine/test_diplomacy_manager.gd
index 4d5d12a..5d97724 100644
--- a/tests/engine/test_diplomacy_manager.gd
+++ b/tests/engine/test_diplomacy_manager.gd
@@ -571,7 +571,7 @@ func test_send_missionaries_success() -> void:
 	rel.theological_trust = 40.0
 	var ok := dm.send_missionaries(gs, "islam", "western_christianity")
 	assert_true(ok)
-	assert_eq(src.prestige, 20)	 # 30 - 10
+	assert_eq(src.prestige, 15)	 # 30 - 10 × 1,5 (brak kontaktu)
 	assert_eq(gs.missionary_missions.size(), 2)
 	assert_almost_eq(rel.theological_trust, 50.0, 0.001)  # 40 + 10
 
@@ -648,12 +648,12 @@ func test_send_missionaries_hierarchia_discount() -> void:
 	var dm := DiplomacyManager.new()
 	var src: Religion = gs.get_religion("islam")
 	src.prestige = 30
-	_pin_axes(src, 50.0, 70.0, 50.0, 50.0)	# B=70 → koszt 10*0.8=8
+	_pin_axes(src, 50.0, 70.0, 50.0, 50.0)	# B=70 → koszt 10 × 0,8 × 1,5 (brak kontaktu) = 12
 	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
 	rel.theological_trust = 40.0
 	var ok := dm.send_missionaries(gs, "islam", "western_christianity")
 	assert_true(ok)
-	assert_eq(src.prestige, 22)	 # 30 - 8
+	assert_eq(src.prestige, 18)	 # 30 - 12
 
 func test_send_missionaries_synkretyzm_trust_bonus() -> void:
 	var gs := _make_state()
@@ -1801,8 +1801,7 @@ func test_bootstrap_unlocks_missionaries_for_same_family() -> void:
 	# Explicit pre-check: send_missionaries failuje przed bootstrap (trust=0 ≤ 30)
 	assert_false(dm.send_missionaries(gs, "western_christianity", "islam"),
 		"Pre-bootstrap: misjonarze blokowani trust=0")
-	# send_missionaries early-returns przy trust<=30 PRZED prestige deduction
-	# (DiplomacyManager.gd:360), więc western/islam prestige pozostają 100 — brak potrzeby re-pin.
+	# Odmowa niczego nie pobiera, więc prestiż western/islam pozostaje 100 — brak potrzeby re-pin.
 	# Disable scholar/declare noise dla pozostałych NPC (nie islam, nie western)
 	for r: Religion in gs.all_religions():
 		if r.id != "islam" and r.id != "western_christianity":
@@ -1817,6 +1816,8 @@ func test_bootstrap_unlocks_missionaries_for_same_family() -> void:
 	# Anti-flake: re-pin prestige before send_missionaries (po 70 turach prestige mógł się zmienić)
 	western.prestige = 100
 	islam.prestige = 100
+	# Na sztucznej mapie z 6 prowincjami partię zakończyła już dominacja, a bramka odmawia po końcu gry.
+	gs.game_outcome = null
 	var success := dm.send_missionaries(gs, "western_christianity", "islam")
 	assert_true(success, "Misjonarze unlocked po bootstrap")
 
diff --git a/tests/engine/test_npc_consent.gd b/tests/engine/test_npc_consent.gd
index 0ef98cc..3ab6fd0 100644
--- a/tests/engine/test_npc_consent.gd
+++ b/tests/engine/test_npc_consent.gd
@@ -300,3 +300,45 @@ func test_another_axis_can_still_open_the_council() -> void:
 	assert_eq(dm.council_block_reason(gs, ISLAM, EAST, "A"), "npc_axis")
 	assert_eq(dm.council_block_reason(gs, ISLAM, EAST), "")
 	assert_true(dm.ecumenical_council(gs, ISLAM, EAST, "D"))
+
+# === Misjonarze ===
+
+func test_missionaries_are_limited_per_pair_and_per_religion() -> void:
+	var gs := _state()
+	for religion: Religion in gs.all_religions():
+		for other: Religion in gs.all_religions():
+			if religion.id < other.id:
+				_rel(gs, religion.id, other.id, 60.0)
+	assert_true(dm.send_missionaries(gs, ISLAM, EAST))
+	assert_eq(_prestige(gs, ISLAM), 990)
+	assert_eq(dm.missionaries_block_reason(gs, ISLAM, EAST), "pair_active")
+	assert_eq(dm.missionaries_block_reason(gs, EAST, ISLAM), "pair_active", "ta sama wymiana")
+	assert_false(dm.send_missionaries(gs, ISLAM, EAST))
+	assert_eq(_prestige(gs, ISLAM), 990)
+	# Wymiana, którą zaczął ktoś inny, też zajmuje miejsce.
+	assert_true(dm.send_missionaries(gs, COPTS, ISLAM))
+	assert_true(dm.send_missionaries(gs, ISLAM, ARABS))
+	assert_eq(dm.missionary_exchanges(gs, ISLAM), DiplomacyManager.MISSIONARIES_MAX_EXCHANGES)
+	assert_eq(dm.missionaries_block_reason(gs, ISLAM, ZORO), "limit")
+	assert_eq(dm.missionaries_block_reason(gs, ZORO, ISLAM), "target_limit")
+	assert_eq(dm.missionaries_block_reason(gs, ZORO, SLAVS), "")
+	for i in DiplomacyManager.MISSIONARIES_TURNS:
+		TurnManager.new()._process_missionaries(gs)
+	assert_eq(dm.missionaries_block_reason(gs, ISLAM, EAST), "", "po powrocie miejsca się zwalniają")
+
+func test_missionaries_gate_names_the_reason_and_needs_no_consent() -> void:
+	var gs := _state()
+	var rel := _rel(gs, ISLAM, EAST, 30.1, DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE)
+	assert_eq(dm.missionaries_block_reason(gs, ISLAM, EAST), "", "napięcie 85 to jeszcze nie odmowa")
+	gs.get_religion(ISLAM).prestige = DiplomacyManager.MISSIONARIES_PRESTIGE_COST - 1
+	assert_eq(dm.missionaries_block_reason(gs, ISLAM, EAST), "prestige")
+	rel.theological_trust = 30.0
+	assert_eq(dm.missionaries_block_reason(gs, ISLAM, EAST), "trust")
+	rel.military_tension = 85.1
+	assert_eq(dm.missionaries_block_reason(gs, ISLAM, EAST), "tension")
+	gs.get_religion(ISLAM).axes["C"] = 19.9
+	assert_eq(dm.missionaries_block_reason(gs, ISLAM, EAST), "exclusivity")
+	gs.get_religion(EAST).defeated_at_turn = 1
+	assert_eq(dm.missionaries_block_reason(gs, ISLAM, EAST), "target_defeated")
+	assert_false(dm.send_missionaries(gs, ISLAM, EAST))
+	assert_eq(gs.missionary_missions.size(), 0)
```

- [ ] **Step 2:** Uruchom oba pliki — FAIL: `test_send_missionaries_success`, `test_send_missionaries_hierarchia_discount`, a `test_npc_consent.gd` się nie parsuje (brak `MISSIONARIES_MAX_EXCHANGES`).
- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/DiplomacyManager.gd b/scripts/engine/DiplomacyManager.gd
index a5d95ab..65a9480 100644
--- a/scripts/engine/DiplomacyManager.gd
+++ b/scripts/engine/DiplomacyManager.gd
@@ -59,6 +59,7 @@ const BLOCK_TENSION_FOR_DIALOGUE := 85.0	   # napięcie >85 blokuje dialog
 const MISSIONARIES_PRESTIGE_COST := 10
 const MISSIONARIES_TRUST_THRESHOLD := 30.0
 const MISSIONARIES_TURNS := 3
+const MISSIONARIES_MAX_EXCHANGES := 3		   # tyle wymian w toku na religię, licząc obie strony; jedna na parę
 const MISSIONARIES_TRUST_GAIN := 10.0
 const MISSIONARIES_EXCLUSIVITY_BLOCK := 20.0   # C<20 → Ekskluzywizm>80 source blokuje wysyłkę misjonarzy. Celowo odrębne od ALLIANCE_EXCLUSIVITY_BLOCK — declare_alliance ma węższą blokadę (Task 6: + Synkretyzm partnera).
 
@@ -559,26 +560,41 @@ func ecumenical_council(state: Node, source_id: String, target_id: String, axis:
 	rel.council_turn = state.current_turn
 	return true
 
-func send_missionaries(state: Node, source_id: String, target_id: String) -> bool:
+# Każda wymiana to dwie misje, po jednej w każdą stronę, więc wymiany religii to misje, które sama wysłała.
+func missionary_exchanges(state: Node, religion_id: String) -> int:
+	return state.missionary_missions.filter(
+		func(m: MissionaryMission) -> bool: return m.source_id == religion_id).size()
+
+# "" = można wysłać; inaczej powód z _parties_block_reason | "pair_active" | "limit" (nasz) | "target_limit"
+# | "exclusivity" | "tension" | "trust" | "prestige". Druga strona nie wyraża zgody.
+func missionaries_block_reason(state: Node, source_id: String, target_id: String) -> String:
+	var parties := _parties_block_reason(state, source_id, target_id)
+	if parties != "":
+		return parties
+	for mission: MissionaryMission in state.missionary_missions:
+		if mission.source_id == source_id and mission.target_id == target_id:
+			return "pair_active"
+	if missionary_exchanges(state, source_id) >= MISSIONARIES_MAX_EXCHANGES:
+		return "limit"
+	if missionary_exchanges(state, target_id) >= MISSIONARIES_MAX_EXCHANGES:
+		return "target_limit"
 	var source: Religion = state.get_religion(source_id)
-	var target: Religion = state.get_religion(target_id)
-	if source == null or target == null:
-		return false
-	# Blokada Ekskluzywizm >80 source (C<20, spec sec.3)
 	if source.get_axis("C") < MISSIONARIES_EXCLUSIVITY_BLOCK:
-		return false
+		return "exclusivity"
 	var rel := get_or_create_relation(state, source_id, target_id)
-	# Blokada napięcia >85 (spec sec.1)
 	if rel.military_tension > BLOCK_TENSION_FOR_DIALOGUE:
-		return false
-	# Blokada trust ≤30 (spec sec.2 wymaga >30)
+		return "tension"
 	if rel.theological_trust <= MISSIONARIES_TRUST_THRESHOLD:
+		return "trust"
+	return "prestige" if source.prestige < action_cost(state, MISSIONARIES_PRESTIGE_COST, source_id, target_id) else ""
+
+func send_missionaries(state: Node, source_id: String, target_id: String) -> bool:
+	if missionaries_block_reason(state, source_id, target_id) != "":
 		return false
-	var cost := int(round(MISSIONARIES_PRESTIGE_COST * _axis_cost_modifier(source)))
-	if source.prestige < cost:
-		return false
+	var source: Religion = state.get_religion(source_id)
+	var rel := get_or_create_relation(state, source_id, target_id)
 	var gain_modifier := _axis_trust_gain_modifier(source)
-	source.add_prestige(-cost)
+	source.add_prestige(-action_cost(state, MISSIONARIES_PRESTIGE_COST, source_id, target_id))
 	var m1 := MissionaryMission.new()
 	m1.source_id = source_id
 	m1.target_id = target_id
```

- [ ] **Step 4:** `TEST` — PASS, 83 / 1246.
- [ ] **Step 5:** `git add` trzech plików, commit `feat: limity wymian misjonarzy (spec 23)`.

## Chunk 4: interfejs

### Task 8: warunki i koszty widoczne przed kliknięciem

**Files:** Create `scripts/ui/DiplomacyTexts.gd`, `tests/ui/test_diplomacy_texts.gd`; Modify `scripts/ui/world/ActionPanel.gd`, `scenes/ui/world/ActionPanel.tscn`, `scripts/ui/map/ProvinceActions.gd`; Test `tests/ui/test_action_panel.gd`

- Pod przyciskami stoi `%TermsLabel`: po jednej linii na akcję, także na interdykt i sobór wasalski, „możliwe.” albo powód. Dymek na nieaktywnym przycisku nie wystarcza jako jedyne miejsce.
- Koszt na przyciskach jest liczony, więc uwzględnia Hierarchię i brak kontaktu.
- Panel prowincji bierze powód odmowy misjonarzy z tej samej klasy.
- `Wasal: klient` nie znika już przy przewadze prestiżu gracza (rozstrzygnięcie 18).

- [ ] **Step 1: testy**

Nowy plik `tests/ui/test_diplomacy_texts.gd`:

```gdscript
extends GutTest

# Spec 23 etap 6a: przed kliknięciem widać, czy NPC się zgodzi i czego brakuje.
const ActionPanelScene := preload("res://scenes/ui/world/ActionPanel.tscn")
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const EAST := "eastern_christianity"
const COPTS := "coptic_christianity"
const ARABS := "arabian_paganism"

var dm := DiplomacyManager.new()

func _state() -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize("islam", ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	for religion: Religion in gs.all_religions():
		religion.prestige = 1000
		religion.axes = {"A": 50.0, "B": 50.0, "C": 50.0, "D": 50.0}
		religion.factions.clear()
	return gs

func _panel(state: Node, target_id: String) -> ActionPanel:
	var panel: ActionPanel = ActionPanelScene.instantiate()
	add_child_autofree(panel)
	panel.bind_state(state)
	panel.set_target(target_id)
	return panel

func _terms(panel: ActionPanel) -> String:
	return panel.get_node("%TermsLabel").text

func test_alliance_text_lists_all_three_paths_and_the_common_enemy() -> void:
	var state := _state()
	var rel := dm.get_or_create_relation(state, "islam", EAST)
	rel.theological_trust = 34.0
	rel.economic_cooperation = 12.5
	for id: String in ["islam", EAST]:
		dm.get_or_create_relation(state, id, COPTS).military_tension = 60.0
	assert_eq(DiplomacyTexts.alliance(state, "islam", EAST),
		"Nie zgodzi się: potrzeba zaufania od 50 (jest 34.0), ekonomii od 60 (jest 12.5) albo zaufania od 35 przy wspólnym wrogu (%s)."
			% state.get_religion(COPTS).display_name)
	rel.theological_trust = 35.0
	assert_eq(DiplomacyTexts.alliance(state, "islam", EAST), "")

func test_refusals_of_the_npc_say_what_is_missing() -> void:
	var state := _state()
	var rel := dm.get_or_create_relation(state, COPTS, "islam")
	rel.theological_trust = 60.0
	state.get_religion(COPTS).axes["A"] = 80.0
	rel.military_tension = 50.0
	for text: String in [DiplomacyTexts.alliance(state, "islam", COPTS), DiplomacyTexts.council(state, "islam", COPTS),
			DiplomacyTexts.suzerainty(state, "islam", COPTS)]:
		assert_eq(text, "Nie zgodzi się: napięcie 50.0, a musi być poniżej 50.")
	rel.military_tension = 0.0
	state.get_religion(COPTS).axes["A"] = 50.0
	# islam ma jedną prowincję, Koptowie trzy.
	assert_eq(DiplomacyTexts.suzerainty(state, COPTS, "islam"),
		"Nie zgodzi się: masz za mało prowincji (1, potrzeba 6: 2 razy więcej niż ona).")
	for province: Province in state.province_graph.provinces_with_owner(EAST):
		province.owner = "islam"
	assert_string_contains(DiplomacyTexts.suzerainty(state, COPTS, "islam"), "nikt inny jej nie zagraża")
	dm.get_or_create_relation(state, COPTS, ARABS).military_tension = 70.0
	assert_eq(DiplomacyTexts.suzerainty(state, COPTS, "islam"), "")

func test_defeated_religion_gives_the_same_reason_everywhere() -> void:
	var state := _state()
	state.get_religion(COPTS).suzerain_id = "islam"
	state.get_religion(COPTS).defeated_at_turn = 1
	for text: String in [DiplomacyTexts.alliance(state, "islam", COPTS), DiplomacyTexts.council(state, "islam", COPTS),
			DiplomacyTexts.missionaries(state, "islam", COPTS), DiplomacyTexts.suzerainty(state, "islam", COPTS),
			DiplomacyTexts.vassal_council(state, "islam", COPTS), DiplomacyTexts.interdict(state, "islam", COPTS)]:
		assert_eq(text, UIConstants.TARGET_DEFEATED_TEXT)
	var panel := _panel(state, COPTS)
	for button: String in ["AllianceButton", "EcuCouncilButton", "MissionariesButton", "InterdictButton", "VassalCouncilButton"]:
		assert_true(panel.get_node("%" + button).disabled, button)
	assert_false(panel.get_node("%ReleaseButton").disabled, "wasala, który przegrał, można zwolnić")

func test_panel_shows_terms_and_real_costs_before_the_click() -> void:
	var state := _state()
	state.get_religion(EAST).axes["A"] = 70.0
	dm.get_or_create_relation(state, "islam", EAST).theological_trust = 60.0
	var panel := _panel(state, EAST)
	assert_true(panel.get_node("%TermsLabel").visible)
	for line: String in ["Sojusz: możliwe.", "Sobór: możliwe.", "Misjonarze: możliwe.", "Ty jako wasal: możliwe.",
			"Ty jako patron: Nie zgodzi się: masz za mało prowincji"]:
		assert_string_contains(_terms(panel), line)
	assert_false(_terms(panel).contains("Brak kontaktu"))
	assert_eq(panel.get_node("%AllianceButton").text, "🤝 Sojusz (20⚑)")
	panel.set_target("western_christianity")
	assert_string_contains(_terms(panel), "Brak kontaktu: sojusz, sobór i misjonarze kosztują więcej (×1.5).")
	assert_eq(panel.get_node("%AllianceButton").text, "🤝 Sojusz (30⚑)")
	assert_eq(panel.get_node("%EcuCouncilButton").text, "⚖ Sobór ekum. (45⚑)")
	assert_eq(panel.get_node("%MissionariesButton").text, "📜 Misjonarze (15⚑)")

# O swojej stronie decyduje gracz, więc przewaga prestiżu nie chowa przycisku (tu 1000 do 100).
func test_a_stronger_player_can_still_become_a_vassal() -> void:
	var state := _state()
	state.get_religion(EAST).prestige = 100
	dm.get_or_create_relation(state, "islam", EAST).theological_trust = 60.0
	var panel := _panel(state, EAST)
	var button: Button = panel.get_node("%VassalClientButton")
	assert_true(button.visible)
	assert_false(button.disabled)
	assert_string_contains(_terms(panel), "Ty jako wasal: możliwe.")
	button.emit_signal("pressed")
	assert_eq(state.get_player_religion().suzerain_id, EAST)

func test_interdict_and_vassal_council_reasons_are_visible_text() -> void:
	var state := _state()
	state.get_religion(COPTS).suzerain_id = "islam"
	var panel := _panel(state, COPTS)
	assert_string_contains(_terms(panel), "Sobór wasalski: Wymaga Hierarchii >75")
	assert_string_contains(_terms(panel), "Interdykt: możliwe.")
	state.get_player_religion().axes["B"] = 80.0
	state.get_player_religion().last_interdicts[COPTS] = state.current_turn
	panel.refresh()
	assert_string_contains(_terms(panel), "Sobór wasalski: możliwe.")
	assert_string_contains(_terms(panel), "Interdykt: Tę religię możesz potępić ponownie od tury %d." % (
		state.current_turn + DiplomacyManager.INTERDICT_REPEAT_TURNS))
	assert_eq(panel.get_node("%VassalCouncilButton").text, "⚖↓ Sobór wasalski (30⚑)")
	panel.set_target(EAST)
	assert_false(_terms(panel).contains("Sobór wasalski"), "nie jest naszym wasalem")

func test_a_running_exchange_is_announced() -> void:
	var state := _state()
	dm.get_or_create_relation(state, "islam", EAST).theological_trust = 60.0
	var panel := _panel(state, EAST)
	panel.get_node("%MissionariesButton").emit_signal("pressed")
	assert_true(panel.get_node("%MissionariesButton").disabled)
	assert_string_contains(_terms(panel), "Misjonarze: Wymiana misjonarzy z tą religią już trwa.")
```

```diff
diff --git a/tests/ui/test_action_panel.gd b/tests/ui/test_action_panel.gd
index 0142734..66cfdf0 100644
--- a/tests/ui/test_action_panel.gd
+++ b/tests/ui/test_action_panel.gd
@@ -30,6 +30,7 @@ func test_alliance_disabled_when_low_prestige():
 	var state := _make_state()
 	add_child_autofree(state)
 	state.get_player_religion().prestige = 0
+	DiplomacyManager.new().get_or_create_relation(state, "islam", "western_christianity").theological_trust = 70.0
 	var p := await _instance(state, "western_christianity")
 	assert_true(p.get_node("%AllianceButton").disabled)
 	assert_string_contains(p.get_node("%AllianceButton").tooltip_text, "Brak prestiżu")
```

- [ ] **Step 2:** `godot --headless --path . --import`, uruchom oba pliki — FAIL: `test_diplomacy_texts.gd` się nie parsuje (brak `DiplomacyTexts`), GUT widzi 1 skrypt zamiast 2.
- [ ] **Step 3: kod**

Nowy plik `scripts/ui/DiplomacyTexts.gd`:

```gdscript
class_name DiplomacyTexts
extends RefCounted

# Teksty bramek z DiplomacyManager; wspólne dla zakładki Świat i panelu prowincji.
# Pierwszą religią jest zawsze gracz. "" = akcja dostępna, a NPC się zgodzi.

const UNAVAILABLE: String = "Niedostępne."
const COMMON: Dictionary = {
	"target_defeated": UIConstants.TARGET_DEFEATED_TEXT,
	"at_war": "Toczycie ze sobą wojnę.",
}

static func alliance(state: Node, player_id: String, target_id: String) -> String:
	var dm := DiplomacyManager.new()
	var reason := dm.alliance_block_reason(state, player_id, target_id)
	var rel := dm.get_or_create_relation(state, player_id, target_id)
	match reason:
		"tension":
			return _npc_tension(rel)
		"exclusivity":
			return "Twój Ekskluzywizm jest za wysoki dla religii o takim Synkretyzmie."
		"closeness":
			var enemy: Religion = state.get_religion(dm.common_enemy(state, player_id, target_id))
			return "Nie zgodzi się: potrzeba zaufania od %d (jest %.1f), ekonomii od %d (jest %.1f) albo zaufania od %d przy wspólnym wrogu (%s)." % [
				int(DiplomacyManager.ALLIANCE_TRUST_THRESHOLD), rel.theological_trust,
				int(DiplomacyManager.ALLIANCE_ECONOMIC_THRESHOLD), rel.economic_cooperation,
				int(DiplomacyManager.ALLIANCE_COMMON_ENEMY_TRUST), "brak" if enemy == null else enemy.display_name]
		"prestige":
			return _prestige(dm.action_cost(state, DiplomacyManager.ALLIANCE_PRESTIGE_COST, player_id, target_id))
	return _common(reason)

static func council(state: Node, player_id: String, target_id: String) -> String:
	var dm := DiplomacyManager.new()
	var reason := dm.council_block_reason(state, player_id, target_id)
	var rel := dm.get_or_create_relation(state, player_id, target_id)
	match reason:
		"syncretism":
			return "Twój Synkretyzm jest za niski (%.1f, potrzeba %d)." % [
				state.get_religion(player_id).get_axis("C"), int(DiplomacyManager.COUNCIL_SYNKRETYZM_THRESHOLD)]
		"trust":
			return _trust(rel, DiplomacyManager.COUNCIL_TRUST_THRESHOLD)
		"repeat":
			return "Kolejny sobór z tą religią od tury %d." % (rel.council_turn + DiplomacyManager.COUNCIL_REPEAT_TURNS)
		"npc_tension":
			return _npc_tension(rel)
		"axis_gap":
			return "Na żadnej osi nie różnicie się o co najmniej %d." % int(2.0 * DiplomacyManager.COUNCIL_MIN_AXIS_DELTA)
		"npc_axis":
			return "Nie zgodzi się: jej frakcje są przeciw na każdej osi, na której się różnicie."
		"prestige":
			return _prestige(dm.action_cost(state, DiplomacyManager.COUNCIL_PRESTIGE_COST, player_id, target_id))
	return _common(reason)

# Powód niedostępności jednej osi; reszta warunków jest w council().
static func council_axis(state: Node, player_id: String, target_id: String, axis: String) -> String:
	match DiplomacyManager.new().council_axis_block_reason(state, player_id, target_id, axis):
		"":
			return ""
		"axis_gap":
			return "różnica poniżej %d" % int(2.0 * DiplomacyManager.COUNCIL_MIN_AXIS_DELTA)
		"npc_axis":
			return "jej frakcje są przeciw"
	return UNAVAILABLE

static func missionaries(state: Node, player_id: String, target_id: String) -> String:
	var dm := DiplomacyManager.new()
	var reason := dm.missionaries_block_reason(state, player_id, target_id)
	match reason:
		"pair_active":
			return "Wymiana misjonarzy z tą religią już trwa."
		"limit":
			return "Bierzesz już udział w %d wymianach naraz: to najwięcej, ile można." % DiplomacyManager.MISSIONARIES_MAX_EXCHANGES
		"target_limit":
			return "Ta religia bierze już udział w %d wymianach naraz." % DiplomacyManager.MISSIONARIES_MAX_EXCHANGES
		"exclusivity":
			return "Twój Ekskluzywizm blokuje (Synkretyzm <%d)" % int(DiplomacyManager.MISSIONARIES_EXCLUSIVITY_BLOCK)
		"tension":
			return "Napięcie za wysokie (>%d)" % int(DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE)
		"trust":
			return _trust(dm.get_or_create_relation(state, player_id, target_id), DiplomacyManager.MISSIONARIES_TRUST_THRESHOLD)
		"prestige":
			return _prestige(dm.action_cost(state, DiplomacyManager.MISSIONARIES_PRESTIGE_COST, player_id, target_id))
	return _common(reason)

# Gracz jest jedną ze stron; druga to NPC.
static func suzerainty(state: Node, client_id: String, patron_id: String) -> String:
	var dm := DiplomacyManager.new()
	var reason := dm.suzerainty_block_reason(state, client_id, patron_id)
	var rel := dm.get_or_create_relation(state, client_id, patron_id)
	var graph: ProvinceGraph = state.province_graph
	match reason:
		"has_patron":
			return "Klient ma już patrona."
		"loop":
			return "Patron nie może podlegać własnemu wasalowi."
		"dogmatism":
			return "Dogmatyzm klienta jest za wysoki (≥%d)." % int(DiplomacyManager.SUZERAINTY_DOGMATYZM_BLOCK)
		"trust":
			return _trust(rel, DiplomacyManager.SUZERAINTY_TRUST_THRESHOLD)
		"npc_advantage":
			return "Nie zgodzi się: masz za mało prowincji (%d, potrzeba %d: %d razy więcej niż ona)." % [
				graph.provinces_with_owner(patron_id).size(),
				DiplomacyManager.VASSAL_PROVINCE_RATIO * graph.provinces_with_owner(client_id).size(),
				DiplomacyManager.VASSAL_PROVINCE_RATIO]
		"npc_threat":
			return "Nie zgodzi się: nikt inny jej nie zagraża (wojna albo napięcie od %d)." % int(DiplomacyManager.VASSAL_THREAT_TENSION)
		"npc_tension":
			return _npc_tension(rel)
	return _common(reason)

static func vassal_council(state: Node, player_id: String, client_id: String) -> String:
	var dm := DiplomacyManager.new()
	var reason := dm.vassal_council_block_reason(state, player_id, client_id)
	match reason:
		"hierarchy":
			return "Wymaga Hierarchii >%d" % int(DiplomacyManager.VASSAL_COUNCIL_HIERARCHIA_THRESHOLD)
		"cooldown":
			return "Kolejny sobór wasalski od tury %d." % (
				dm.get_or_create_relation(state, player_id, client_id).vassal_council_cooldown_until + 1)
		"prestige":
			return _prestige(DiplomacyManager.VASSAL_COUNCIL_PRESTIGE_COST)
	return _common(reason)

static func interdict(state: Node, player_id: String, target_id: String) -> String:
	var reason := DiplomacyManager.new().interdict_block_reason(state, player_id, target_id)
	match reason:
		"immune":
			return "Religia odporna na interdykt do tury %d" % (state.get_religion(target_id).interdict_immunity_until - 1)
		"repeat":
			return "Tę religię możesz potępić ponownie od tury %d." % (
				int(state.get_religion(player_id).last_interdicts[target_id]) + DiplomacyManager.INTERDICT_REPEAT_TURNS)
		"prestige":
			return _prestige(DiplomacyManager.INTERDICT_PRESTIGE_COST)
	return _common(reason)

static func _common(reason: String) -> String:
	return "" if reason == "" else COMMON.get(reason, UNAVAILABLE)

static func _prestige(cost: int) -> String:
	return "Brak prestiżu (potrzeba %d)" % cost

static func _trust(rel: RelationState, threshold: float) -> String:
	return "Za małe zaufanie (%.1f, potrzeba ponad %d)." % [rel.theological_trust, int(threshold)]

static func _npc_tension(rel: RelationState) -> String:
	return "Nie zgodzi się: napięcie %.1f, a musi być poniżej %d." % [
		rel.military_tension, int(DiplomacyManager.CONSENT_TENSION_LIMIT)]
```

```diff
diff --git a/scenes/ui/world/ActionPanel.tscn b/scenes/ui/world/ActionPanel.tscn
index 78e8d64..7c63efd 100644
--- a/scenes/ui/world/ActionPanel.tscn
+++ b/scenes/ui/world/ActionPanel.tscn
@@ -66,7 +66,7 @@ columns = 2
 
 [node name="AllianceButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
 unique_name_in_owner = true
-text = "🤝 Sojusz (20⚑)"
+text = "🤝 Sojusz"
 
 [node name="BreakAllianceButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
 unique_name_in_owner = true
@@ -75,15 +75,15 @@ text = "💔 Zerwij sojusz (−10⚑)"
 
 [node name="InterdictButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
 unique_name_in_owner = true
-text = "⛔ Interdykt (15⚑)"
+text = "⛔ Interdykt"
 
 [node name="MissionariesButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
 unique_name_in_owner = true
-text = "📜 Misjonarze (10⚑)"
+text = "📜 Misjonarze"
 
 [node name="EcuCouncilButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
 unique_name_in_owner = true
-text = "⚖ Sobór ekum. (30⚑)"
+text = "⚖ Sobór ekum."
 
 [node name="VassalPatronButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
 unique_name_in_owner = true
@@ -95,7 +95,7 @@ text = "⛰ Wasal: klient"
 
 [node name="VassalCouncilButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
 unique_name_in_owner = true
-text = "⚖↓ Sobór wasalski (30⚑)"
+text = "⚖↓ Sobór wasalski"
 
 [node name="RenounceButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
 unique_name_in_owner = true
@@ -111,6 +111,10 @@ text = "🕊 Zwolnij wasala"
 unique_name_in_owner = true
 text = "⚔ Rewanż"
 
+[node name="TermsLabel" type="Label" parent="IndicatorsHBox/RightCol"]
+unique_name_in_owner = true
+autowrap_mode = 3
+
 [node name="VassalBonusLabel" type="Label" parent="IndicatorsHBox/RightCol"]
 unique_name_in_owner = true
 visible = false
diff --git a/scripts/ui/map/ProvinceActions.gd b/scripts/ui/map/ProvinceActions.gd
index 84814e4..3a37682 100644
--- a/scripts/ui/map/ProvinceActions.gd
+++ b/scripts/ui/map/ProvinceActions.gd
@@ -162,7 +162,7 @@ func _refresh_mission_button(player: Religion, target: Religion) -> void:
 	_mission_btn.disabled = text != ""
 	_mission_reason.text = text
 	_mission_reason.visible = text != ""
-	var cost: int = int(round(DiplomacyManager.MISSIONARIES_PRESTIGE_COST))
+	var cost := DiplomacyManager.new().action_cost(state, DiplomacyManager.MISSIONARIES_PRESTIGE_COST, player.id, target.id)
 	_mission_btn.tooltip_text = text if text != "" \
 			else "Wyślij misjonarza do %s (koszt %d prestiżu)" % [target.display_name, cost]
 
@@ -170,18 +170,8 @@ func _mission_block_text(player: Religion, target: Religion) -> String:
 	var closed := _closed_text(player)
 	if closed != "":
 		return closed
-	var rel: RelationState = DiplomacyManager.new().get_or_create_relation(state, player.id, target.id)
-	var cost: int = int(round(DiplomacyManager.MISSIONARIES_PRESTIGE_COST))
-	var reasons: Array[String] = []
-	if player.get_axis("C") < DiplomacyManager.MISSIONARIES_EXCLUSIVITY_BLOCK:
-		reasons.append("Twój Ekskluzywizm blokuje (Synkretyzm <20)")
-	if rel.theological_trust <= DiplomacyManager.MISSIONARIES_TRUST_THRESHOLD:
-		reasons.append("zaufanie ≤30")
-	if rel.military_tension > DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE:
-		reasons.append("napięcie >85")
-	if player.prestige < cost:
-		reasons.append("prestiż <%d" % cost)
-	return "" if reasons.is_empty() else "Misjonarz niedostępny: " + ", ".join(reasons)
+	var text := DiplomacyTexts.missionaries(state, player.id, target.id)
+	return "" if text == "" else "Misjonarze: " + text
 
 # Wspólne z interdyktem w zakładce Świat. "" = krok nic już nie zmienia: ochrona minęła albo gracz ją zdjął wcześniej.
 static func aggression_warning(game: Node, religion_id: String) -> String:
@@ -276,9 +266,6 @@ func _on_mission_pressed() -> void:
 	if _is_guarded():
 		return
 	var prov: Province = state.province_graph.get_province(province_id)
-	# Silnik nie sprawdza klęski ani końca gry przy misjonarzach.
-	if _closed_text(state.get_player_religion()) != "":
-		return
 	var dm := DiplomacyManager.new()
 	if dm.send_missionaries(state, state.get_player_religion().id, prov.owner):
 		emit_signal("missionaries_sent", prov.owner)
diff --git a/scripts/ui/world/ActionPanel.gd b/scripts/ui/world/ActionPanel.gd
index 28fc2ec..cd96fd6 100644
--- a/scripts/ui/world/ActionPanel.gd
+++ b/scripts/ui/world/ActionPanel.gd
@@ -29,6 +29,7 @@ var _pending_action: String = ""
 @onready var _renounce_btn: Button = %RenounceButton
 @onready var _release_btn: Button = %ReleaseButton
 @onready var _vassal_bonus_label: Label = %VassalBonusLabel
+@onready var _terms_label: Label = %TermsLabel
 @onready var _rewanz_btn: Button = %RewanzButton
 @onready var _closed_label: Label = %ClosedLabel
 @onready var _picker_container: VBoxContainer = %PickerContainer
@@ -188,23 +189,29 @@ func _refresh_buttons(player: Religion, target: Religion, rel: RelationState) ->
 	_break_alliance_btn.visible = rel.alliance_active
 	_break_alliance_btn.disabled = false
 	_break_alliance_btn.tooltip_text = "Wymaga potwierdzenia"
-	_alliance_btn.disabled = not _alliance_available(player, target, rel)
-	_alliance_btn.tooltip_text = _alliance_tooltip(player, target, rel)
-	_interdict_btn.disabled = DiplomacyManager.new().interdict_block_reason(state, player.id, target.id) != ""
-	_interdict_btn.tooltip_text = _interdict_tooltip(player, target)
-	_missionaries_btn.disabled = not _missionaries_available(player, target, rel)
-	_missionaries_btn.tooltip_text = _missionaries_tooltip(player, target, rel)
-	_ecu_council_btn.disabled = not _ecu_council_available(player, target, rel)
-	_ecu_council_btn.tooltip_text = _ecu_council_tooltip(player, target, rel)
-	_vassal_patron_btn.visible = _can_show_vassal_patron(player, target)
-	_vassal_patron_btn.disabled = not _vassal_patron_available(player, target, rel)
-	_vassal_patron_btn.tooltip_text = _vassal_patron_tooltip(player, target, rel)
-	_vassal_client_btn.visible = _can_show_vassal_client(player, target)
-	_vassal_client_btn.disabled = not _vassal_client_available(player, target, rel)
-	_vassal_client_btn.tooltip_text = _vassal_client_tooltip(player, target, rel)
+	var dm := DiplomacyManager.new()
+	var terms: Array[String] = []
+	_refresh_action(_alliance_btn, "🤝 Sojusz", "Sojusz", DiplomacyTexts.alliance(state, player.id, target.id), terms,
+		dm.action_cost(state, DiplomacyManager.ALLIANCE_PRESTIGE_COST, player.id, target.id))
+	_refresh_action(_ecu_council_btn, "⚖ Sobór ekum.", "Sobór", DiplomacyTexts.council(state, player.id, target.id), terms,
+		dm.action_cost(state, DiplomacyManager.COUNCIL_PRESTIGE_COST, player.id, target.id))
+	_refresh_action(_missionaries_btn, "📜 Misjonarze", "Misjonarze", DiplomacyTexts.missionaries(state, player.id, target.id), terms,
+		dm.action_cost(state, DiplomacyManager.MISSIONARIES_PRESTIGE_COST, player.id, target.id))
+	_refresh_action(_interdict_btn, "⛔ Interdykt", "Interdykt", DiplomacyTexts.interdict(state, player.id, target.id), terms,
+		DiplomacyManager.INTERDICT_PRESTIGE_COST)
+	# O zostaniu wasalem decyduje sam gracz, więc jego przewaga nie chowa przycisku.
+	var can_bond := player.suzerain_id == "" and target.suzerain_id != player.id
+	_vassal_patron_btn.visible = can_bond
+	_refresh_action(_vassal_patron_btn, "👑 Wasal: patron", "Ty jako patron", DiplomacyTexts.suzerainty(state, target.id, player.id), terms)
+	_vassal_client_btn.visible = can_bond
+	_refresh_action(_vassal_client_btn, "⛰ Wasal: klient", "Ty jako wasal", DiplomacyTexts.suzerainty(state, player.id, target.id), terms)
 	_vassal_council_btn.visible = target.suzerain_id == player.id
-	_vassal_council_btn.disabled = not _vassal_council_available(player, rel)
-	_vassal_council_btn.tooltip_text = _vassal_council_tooltip(player, rel)
+	_refresh_action(_vassal_council_btn, "⚖↓ Sobór wasalski", "Sobór wasalski", DiplomacyTexts.vassal_council(state, player.id, target.id), terms,
+		DiplomacyManager.VASSAL_COUNCIL_PRESTIGE_COST)
+	if not dm.has_contact(state, player.id, target.id):
+		terms.append("Brak kontaktu: sojusz, sobór i misjonarze kosztują więcej (×%.1f)." % DiplomacyManager.NO_CONTACT_COST_MULTIPLIER)
+	_terms_label.text = "\n".join(terms)
+	_terms_label.visible = _closed_text() == ""
 	_renounce_btn.visible = player.suzerain_id == target.id
 	_release_btn.visible = target.suzerain_id == player.id
 	for button: Button in [_renounce_btn, _release_btn]:
@@ -220,132 +227,13 @@ func _refresh_buttons(player: Religion, target: Religion, rel: RelationState) ->
 	_rewanz_btn.tooltip_text = _rewanz_block_text(player, target) if _rewanz_btn.visible else ""
 	_rewanz_btn.disabled = _rewanz_btn.tooltip_text != ""
 
-# === Warunki dostępności (per spec 09 sek.7) ===
-# UWAGA: progi używają >= (allow at boundary) żeby match z engine (declare_alliance
-# blokuje gdy `trust < 50 AND economy < 60` — przy trust=50.0 engine pozwala).
-func _alliance_available(player: Religion, target: Religion, rel: RelationState) -> bool:
-	if player.prestige < DiplomacyManager.ALLIANCE_PRESTIGE_COST: return false
-	if _in_active_war(player.id, target.id): return false
-	if rel.theological_trust < DiplomacyManager.ALLIANCE_TRUST_THRESHOLD and rel.economic_cooperation < DiplomacyManager.ALLIANCE_ECONOMIC_THRESHOLD: return false
-	if player.get_axis("C") < DiplomacyManager.ALLIANCE_EXCLUSIVITY_BLOCK and target.get_axis("C") > DiplomacyManager.ALLIANCE_PARTNER_SYNKRETYZM_BLOCK: return false
-	return true
-
-func _alliance_tooltip(player: Religion, target: Religion, rel: RelationState) -> String:
-	if player.prestige < DiplomacyManager.ALLIANCE_PRESTIGE_COST:
-		return "Brak prestiżu (potrzeba 20)"
-	if _in_active_war(player.id, target.id):
-		return "Niedostępne podczas wojny"
-	if rel.theological_trust < DiplomacyManager.ALLIANCE_TRUST_THRESHOLD and rel.economic_cooperation < DiplomacyManager.ALLIANCE_ECONOMIC_THRESHOLD:
-		return "Wymaga zaufania ≥50 lub ekonomii ≥60"
-	if player.get_axis("C") < DiplomacyManager.ALLIANCE_EXCLUSIVITY_BLOCK and target.get_axis("C") > DiplomacyManager.ALLIANCE_PARTNER_SYNKRETYZM_BLOCK:
-		return "Zablokowane przez Ekskluzywizm gracza vs Synkretyzm partnera"
-	return "Sojusz (20⚑)"
-
-func _interdict_tooltip(player: Religion, target: Religion) -> String:
-	match DiplomacyManager.new().interdict_block_reason(state, player.id, target.id):
-		"": return "Interdykt (15⚑) — wymaga potwierdzenia"
-		"prestige": return "Brak prestiżu (potrzeba 15)"
-		"target_defeated": return "Ta religia już przegrała."
-		"immune": return "Religia odporna na interdykt do tury %d" % (target.interdict_immunity_until - 1)
-		"repeat": return "Tę religię możesz potępić ponownie od tury %d." % (
-			int(player.last_interdicts[target.id]) + DiplomacyManager.INTERDICT_REPEAT_TURNS)
-	return "Niedostępne."
-
-func _missionaries_available(player: Religion, target: Religion, rel: RelationState) -> bool:
-	if player.prestige < DiplomacyManager.MISSIONARIES_PRESTIGE_COST: return false
-	if rel.theological_trust <= DiplomacyManager.MISSIONARIES_TRUST_THRESHOLD: return false
-	if rel.military_tension > DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE: return false
-	if player.get_axis("C") < DiplomacyManager.MISSIONARIES_EXCLUSIVITY_BLOCK: return false
-	return true
-
-func _missionaries_tooltip(player: Religion, target: Religion, rel: RelationState) -> String:
-	if player.prestige < DiplomacyManager.MISSIONARIES_PRESTIGE_COST:
-		return "Brak prestiżu (potrzeba 10)"
-	if rel.theological_trust <= DiplomacyManager.MISSIONARIES_TRUST_THRESHOLD:
-		return "Wymaga zaufania >30"
-	if rel.military_tension > DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE:
-		return "Napięcie za wysokie (>%d)" % int(DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE)
-	if player.get_axis("C") < DiplomacyManager.MISSIONARIES_EXCLUSIVITY_BLOCK:
-		return "Twój Ekskluzywizm blokuje (Synkretyzm <20)"
-	return "Misjonarze (10⚑)"
-
-func _ecu_council_available(player: Religion, target: Religion, rel: RelationState) -> bool:
-	# Engine ecumenical_council używa: trust ≤60 → block, tension >85 → block, C ≤40 → block.
-	# UI match: trust > 60, tension ≤ 85, C > 40. Koszt: COUNCIL_PRESTIGE_COST modyfikowany
-	# _axis_cost_modifier (B>60 → ×0.8). UI używa nominalnego kosztu (30) — drobne
-	# przeszacowanie 6⚑ gdy gracz ma B>60, ale safe (UI stricter).
-	if player.prestige < DiplomacyManager.COUNCIL_PRESTIGE_COST: return false
-	if rel.theological_trust <= DiplomacyManager.COUNCIL_TRUST_THRESHOLD: return false
-	if rel.military_tension > DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE: return false
-	if player.get_axis("C") <= DiplomacyManager.COUNCIL_SYNKRETYZM_THRESHOLD: return false
-	return true
-
-func _ecu_council_tooltip(player: Religion, target: Religion, rel: RelationState) -> String:
-	if player.prestige < DiplomacyManager.COUNCIL_PRESTIGE_COST:
-		return "Brak prestiżu (potrzeba 30)"
-	if rel.theological_trust <= DiplomacyManager.COUNCIL_TRUST_THRESHOLD:
-		return "Wymaga zaufania >60"
-	if rel.military_tension > DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE:
-		return "Napięcie za wysokie (>85)"
-	if player.get_axis("C") <= DiplomacyManager.COUNCIL_SYNKRETYZM_THRESHOLD:
-		return "Twój Synkretyzm za niski (potrzeba >40)"
-	return "Sobór ekumeniczny (30⚑)"
-
-func _can_show_vassal_patron(player: Religion, target: Religion) -> bool:
-	if player.suzerain_id != "": return false
-	if target.suzerain_id == player.id: return false
-	return true
-
-func _vassal_patron_available(player: Religion, target: Religion, rel: RelationState) -> bool:
-	if not _can_show_vassal_patron(player, target): return false
-	if target.suzerain_id != "": return false
-	if target.get_axis("A") >= DiplomacyManager.SUZERAINTY_DOGMATYZM_BLOCK: return false
-	if rel.theological_trust <= DiplomacyManager.SUZERAINTY_TRUST_THRESHOLD: return false
-	if _in_active_war(player.id, target.id): return false
-	return true
-
-func _vassal_patron_tooltip(player: Religion, target: Religion, rel: RelationState) -> String:
-	if target.suzerain_id != "":
-		return "NPC ma już patrona"
-	if target.get_axis("A") >= DiplomacyManager.SUZERAINTY_DOGMATYZM_BLOCK:
-		return "Dogmatyzm NPC za wysoki (≥80)"
-	if rel.theological_trust <= DiplomacyManager.SUZERAINTY_TRUST_THRESHOLD:
-		return "Wymaga zaufania >40"
-	return "Zaproponuj wasalstwo"
-
-func _can_show_vassal_client(player: Religion, target: Religion) -> bool:
-	if player.suzerain_id != "": return false
-	if target.suzerain_id == player.id: return false
-	return player.prestige < target.prestige * 1.5	# heurystyka UI: gracz słabszy
-
-func _vassal_client_available(player: Religion, target: Religion, rel: RelationState) -> bool:
-	if not _can_show_vassal_client(player, target): return false
-	if player.get_axis("A") >= DiplomacyManager.SUZERAINTY_DOGMATYZM_BLOCK: return false
-	if rel.theological_trust <= DiplomacyManager.SUZERAINTY_TRUST_THRESHOLD: return false
-	if _in_active_war(player.id, target.id): return false
-	return true
-
-func _vassal_client_tooltip(player: Religion, target: Religion, rel: RelationState) -> String:
-	if player.get_axis("A") >= DiplomacyManager.SUZERAINTY_DOGMATYZM_BLOCK:
-		return "Twój Dogmatyzm za wysoki (≥80)"
-	if rel.theological_trust <= DiplomacyManager.SUZERAINTY_TRUST_THRESHOLD:
-		return "Wymaga zaufania >40"
-	return "Wejdź pod patronat"
-
-func _vassal_council_available(player: Religion, rel: RelationState) -> bool:
-	if player.get_axis("B") <= DiplomacyManager.VASSAL_COUNCIL_HIERARCHIA_THRESHOLD: return false
-	if state.current_turn <= rel.vassal_council_cooldown_until: return false
-	if player.prestige < DiplomacyManager.VASSAL_COUNCIL_PRESTIGE_COST: return false
-	return true
-
-func _vassal_council_tooltip(player: Religion, rel: RelationState) -> String:
-	if player.get_axis("B") <= DiplomacyManager.VASSAL_COUNCIL_HIERARCHIA_THRESHOLD:
-		return "Wymaga Hierarchii >75"
-	if state.current_turn <= rel.vassal_council_cooldown_until:
-		return "Cooldown do tury %d" % rel.vassal_council_cooldown_until
-	if player.prestige < DiplomacyManager.VASSAL_COUNCIL_PRESTIGE_COST:
-		return "Brak prestiżu (potrzeba 30)"
-	return "Sobór wasalski (30⚑)"
+# Akcja, której warunki widać przed kliknięciem: koszt na przycisku, odpowiedź NPC albo powód odmowy pod przyciskami.
+func _refresh_action(button: Button, caption: String, term: String, blocked: String, terms: Array[String], cost: int = 0) -> void:
+	button.text = caption if cost == 0 else "%s (%d⚑)" % [caption, cost]
+	button.disabled = blocked != ""
+	button.tooltip_text = blocked
+	if button.visible:
+		terms.append("%s: %s" % [term, blocked if blocked != "" else "możliwe."])
 
 # === Akcje ===
 func _invoke_alliance() -> void:
@@ -473,5 +361,6 @@ func _in_active_war(a: String, b: String) -> bool:
 
 func _hide_all() -> void:
 	_name_label.text = ""
+	_terms_label.visible = false
 	_grievance_box.visible = false
 	_coalition_box.visible = false
```

- [ ] **Step 4:** `godot --headless --path . --import`, `TEST` — PASS, 84 / 1253.
- [ ] **Step 5:** `git add` plików z listy oraz `scripts/ui/DiplomacyTexts.gd.uid` i `tests/ui/test_diplomacy_texts.gd.uid`, commit `feat: warunki i koszty dyplomacji widoczne przed kliknięciem (spec 23)`.

### Task 9: wybór osi soboru z prognozą

**Files:** Create `scripts/ui/world/CouncilAxisPicker.gd`, `scenes/ui/world/CouncilAxisPicker.tscn`; Modify `scripts/ui/world/ActionPanel.gd`, `scenes/ui/world/ActionPanel.tscn`; Test `tests/ui/test_action_panel.gd`, `tests/ui/test_world_tab_integration.gd`

Cztery przyciski pokazują, jak przesuną się obie strony, albo dlaczego oś jest niedostępna; kliknięcie zwołuje sobór. `AxisDeltaPicker` zostaje przy soborze wasalskim.

`_pending_action` służy odtąd tylko oknu potwierdzenia. Otwarty wybór poznaje się po widoczności: `_refresh_open_picker` zamyka go razem z przyciskiem albo odświeża prognozę, więc interdykt potwierdzony lub anulowany przy otwartym wyborze niczego nie rozłącza.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/ui/test_action_panel.gd b/tests/ui/test_action_panel.gd
index 66cfdf0..828bac0 100644
--- a/tests/ui/test_action_panel.gd
+++ b/tests/ui/test_action_panel.gd
@@ -206,12 +206,114 @@ func test_picker_execute_invokes_ecu_council():
 	rel.theological_trust = 70.0
 	var p := await _instance(state, "western_christianity")
 	p.get_node("%EcuCouncilButton").emit_signal("pressed")
-	p._picker.get_node("%CButton").emit_signal("pressed")
-	p._picker.get_node("%DeltaPlus5Button").emit_signal("pressed")
-	p._picker.get_node("%ExecuteButton").emit_signal("pressed")
+	assert_true(p._council_picker.is_visible_in_tree())
+	assert_false(p._picker.is_visible_in_tree())
+	assert_string_contains(p.get_node("%PickerLabel").text, "Płacisz 45 prestiżu, potem obie strony zyskują po 15")
+	p._council_picker.get_node("%CButton").emit_signal("pressed")
+	assert_false(p.get_node("%PickerContainer").visible)
 	assert_eq(player.prestige, 70)	# 100 - 30 × 1,5 (brak kontaktu) + 15
 	assert_almost_eq(player.get_axis("C"), 52.0, 0.001)
 
+func test_council_picker_shows_both_shifts_and_why_an_axis_is_closed():
+	var state := _make_state()
+	add_child_autofree(state)
+	var player: Religion = state.get_player_religion()
+	player.prestige = 100
+	player.axes = {"A": 60.0, "B": 50.0, "C": 50.0, "D": 50.0}
+	var west: Religion = state.get_religion("western_christianity")
+	west.axes = {"A": 73.0, "B": 90.0, "C": 55.9, "D": 80.0}
+	var against := Faction.new()
+	against.influence = 1.0
+	against.axis_preferences = [{"axis": "D", "direction": 1}]
+	west.factions.clear()
+	west.factions.append(against)
+	DiplomacyManager.new().get_or_create_relation(state, "islam", west.id).theological_trust = 70.0
+	var p := await _instance(state, west.id)
+	p.get_node("%EcuCouncilButton").emit_signal("pressed")
+	for row: Array in [["A", "Mistycyzm / Dogmatyzm: Ty 60.0 → 66.5, druga strona 73.0 → 66.5", false],
+			["B", "Równouprawnienie / Hierarchia: Ty 50.0 → 58.0, druga strona 90.0 → 82.0", false],
+			["C", "Ekskluzywizm / Synkretyzm: różnica poniżej 6", true],
+			["D", "Doczesność / Transcendencja: jej frakcje są przeciw", true]]:
+		var button: Button = p._council_picker.get_node("%" + row[0] + "Button")
+		assert_eq(button.text, row[1])
+		assert_eq(button.disabled, row[2], row[0])
+
+func test_open_council_picker_follows_the_state():
+	var state := _ready_to_act_state()
+	state.get_religion("western_christianity").factions.clear()
+	var p := await _instance(state, "western_christianity")
+	p.get_node("%EcuCouncilButton").emit_signal("pressed")
+	state.get_player_religion().axes["A"] = 10.0
+	p.refresh()
+	assert_string_contains(p._council_picker.get_node("%AButton").text, "Ty 10.0 → 18.0")
+	state.get_player_religion().prestige = 0
+	p.refresh()
+	assert_false(p.get_node("%PickerContainer").visible, "wybór znika razem z prawem do soboru")
+
+# Potwierdzenie innej akcji nie może odciąć otwartego wyboru od stanu gry.
+func test_council_picker_closes_after_an_interdict_and_survives_a_cancelled_one():
+	for confirmed: bool in [true, false]:
+		var state := _ready_to_act_state()
+		var west: Religion = state.get_religion("western_christianity")
+		west.factions.clear()
+		west.axes["A"] = 80.0
+		var player: Religion = state.get_player_religion()
+		player.axes["A"] = 50.0
+		var rel := DiplomacyManager.new().get_or_create_relation(state, player.id, west.id)
+		rel.theological_trust = 45.0	# interdykt zbija poniżej progu soboru
+		var p := await _instance(state, west.id)
+		p.get_node("%EcuCouncilButton").emit_signal("pressed")
+		p.get_node("%InterdictButton").emit_signal("pressed")
+		p.get_node("%ConfirmDialog").hide()
+		p.get_node("%ConfirmDialog").emit_signal("confirmed" if confirmed else "canceled")
+		assert_eq(p.get_node("%PickerContainer").visible, not confirmed)
+		if confirmed:
+			continue
+		player.axes["A"] = 10.0
+		p.refresh()
+		assert_string_contains(p._council_picker.get_node("%AButton").text, "Ty 10.0 → 18.0")
+		p._council_picker.get_node("%AButton").emit_signal("pressed")
+		assert_almost_eq(player.get_axis("A"), 18.0, 0.001)
+		assert_false(p.get_node("%PickerContainer").visible)
+
+func _vassal_council_state() -> Node:
+	var state := _ready_to_act_state()
+	state.get_player_religion().axes["B"] = 80.0
+	var west: Religion = state.get_religion("western_christianity")
+	west.suzerain_id = "islam"
+	west.axes["A"] = 50.0
+	return state
+
+func test_vassal_council_picker_closes_with_the_right_to_hold_it():
+	for reason: String in ["release", "prestige"]:
+		var state := _vassal_council_state()
+		var p := await _instance(state, "western_christianity")
+		p.get_node("%VassalCouncilButton").emit_signal("pressed")
+		assert_true(p._picker.is_visible_in_tree(), reason)
+		if reason == "release":
+			p.get_node("%ReleaseButton").emit_signal("pressed")
+			p.get_node("%ConfirmDialog").hide()
+			p.get_node("%ConfirmDialog").emit_signal("confirmed")
+		else:
+			state.get_player_religion().prestige = DiplomacyManager.VASSAL_COUNCIL_PRESTIGE_COST - 1
+			p.refresh()
+		assert_false(p.get_node("%PickerContainer").visible, reason)
+
+func test_vassal_council_works_after_a_cancelled_interdict():
+	var state := _vassal_council_state()
+	var p := await _instance(state, "western_christianity")
+	p.get_node("%VassalCouncilButton").emit_signal("pressed")
+	p._picker.get_node("%AButton").emit_signal("pressed")
+	p._picker.get_node("%DeltaPlus5Button").emit_signal("pressed")
+	p.get_node("%InterdictButton").emit_signal("pressed")
+	p.get_node("%ConfirmDialog").hide()
+	p.get_node("%ConfirmDialog").emit_signal("canceled")
+	p.refresh()
+	assert_true(p._picker.is_visible_in_tree())
+	p._picker.get_node("%ExecuteButton").emit_signal("pressed")
+	assert_almost_eq(state.get_religion("western_christianity").get_axis("A"), 55.0, 0.001)
+	assert_false(p.get_node("%PickerContainer").visible)
+
 const ACTION_BUTTONS: Array[String] = [
 	"AllianceButton", "InterdictButton", "MissionariesButton", "EcuCouncilButton",
 	"VassalPatronButton", "VassalClientButton", "VassalCouncilButton", "RewanzButton",
@@ -292,7 +394,7 @@ func test_picker_and_confirmation_do_nothing_after_the_game_closes():
 			_close(state, reason)
 			watch_signals(p)
 			if action == "sobor_ekum":
-				p._picker.emit_signal("executed", "C", 5.0)
+				p._council_picker.emit_signal("axis_chosen", "C")
 			else:
 				p.get_node("%ConfirmDialog").emit_signal("confirmed")
 			assert_signal_not_emitted(p, "state_changed", label)
diff --git a/tests/ui/test_world_tab_integration.gd b/tests/ui/test_world_tab_integration.gd
index a62c338..7e69848 100644
--- a/tests/ui/test_world_tab_integration.gd
+++ b/tests/ui/test_world_tab_integration.gd
@@ -176,7 +176,7 @@ func test_full_loop_end_turn_advances():
 
 func test_action_panel_stays_inside_1280_in_every_bond():
 	for row: Array in [["vassal", "RenounceButton"], ["patron", "ReleaseButton"],
-			["alliance", "BreakAllianceButton"], ["grievance", "RewanzButton"]]:
+			["alliance", "BreakAllianceButton"], ["grievance", "RewanzButton"], ["council", "PickerContainer"]]:
 		var state := _make_state()
 		add_child_autofree(state)
 		var player: Religion = state.get_player_religion()
@@ -192,6 +192,10 @@ func test_action_panel_stays_inside_1280_in_every_bond():
 				player.interdict_grievance_from_id = west.id
 				player.interdict_grievance_until = state.current_turn + 5
 				player.war_weariness = 85.0	# najdłuższy tekst ramki
+			"council":
+				rel.theological_trust = 45.0	# długi powód przy sojuszu
+				player.axes["C"] = 50.0
+				west.factions.clear()
 		var shell: MainShell = MainShellScene.instantiate()
 		add_child_autofree(shell)
 		shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
@@ -200,6 +204,8 @@ func test_action_panel_stays_inside_1280_in_every_bond():
 		shell.set_current_tab("world")
 		var world: WorldTab = shell.get_node("%WorldTab")
 		world.preselect_religion(west.id)
+		if row[0] == "council":
+			world.get_node("%ActionPanel").get_node("%EcuCouncilButton").emit_signal("pressed")
 		for i in 4:
 			await get_tree().process_frame
 		var panel: ActionPanel = world.get_node("%ActionPanel")
```

- [ ] **Step 2:** Uruchom oba pliki — FAIL w siedmiu testach: `test_picker_execute_invokes_ecu_council`, `test_council_picker_shows_both_shifts_and_why_an_axis_is_closed`, `test_open_council_picker_follows_the_state`, `test_council_picker_closes_after_an_interdict_and_survives_a_cancelled_one`, `test_vassal_council_picker_closes_with_the_right_to_hold_it`, `test_vassal_council_works_after_a_cancelled_interdict`, `test_picker_and_confirmation_do_nothing_after_the_game_closes`.
- [ ] **Step 3: kod**

Nowy plik `scenes/ui/world/CouncilAxisPicker.tscn`:

```ini
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/ui/world/CouncilAxisPicker.gd" id="1"]

[node name="CouncilAxisPicker" type="VBoxContainer"]
script = ExtResource("1")

[node name="AButton" type="Button" parent="."]
unique_name_in_owner = true
autowrap_mode = 3

[node name="BButton" type="Button" parent="."]
unique_name_in_owner = true
autowrap_mode = 3

[node name="CButton" type="Button" parent="."]
unique_name_in_owner = true
autowrap_mode = 3

[node name="DButton" type="Button" parent="."]
unique_name_in_owner = true
autowrap_mode = 3
```

Nowy plik `scripts/ui/world/CouncilAxisPicker.gd`:

```gdscript
class_name CouncilAxisPicker
extends VBoxContainer

# Oś soboru ekumenicznego. Przesunięcie wynika z reguł, więc gracz widzi je przed kliknięciem i wybiera tylko oś.
signal axis_chosen(axis: String)

const AXES: Array[String] = ["A", "B", "C", "D"]

func _ready() -> void:
	for axis: String in AXES:
		_button(axis).pressed.connect(_on_axis_pressed.bind(axis))

func show_axes(state: Node, player_id: String, target_id: String) -> void:
	var player: Religion = state.get_religion(player_id)
	var target: Religion = state.get_religion(target_id)
	var dm := DiplomacyManager.new()
	for axis: String in AXES:
		var blocked := DiplomacyTexts.council_axis(state, player_id, target_id, axis)
		var button := _button(axis)
		button.disabled = blocked != ""
		var poles := "%s / %s" % [UIConstants.AXIS_POLE_NAMES[axis][-1], UIConstants.AXIS_POLE_NAMES[axis][1]]
		if blocked != "":
			button.text = "%s: %s" % [poles, blocked]
			continue
		var shift := dm.council_shift(state, player_id, target_id, axis)
		button.text = "%s: Ty %.1f → %.1f, druga strona %.1f → %.1f" % [poles,
			player.get_axis(axis), player.get_axis(axis) + shift, target.get_axis(axis), target.get_axis(axis) - shift]

func _button(axis: String) -> Button:
	return get_node("%%%sButton" % axis)

func _on_axis_pressed(axis: String) -> void:
	emit_signal("axis_chosen", axis)
```

```diff
diff --git a/scenes/ui/world/ActionPanel.tscn b/scenes/ui/world/ActionPanel.tscn
index 7c63efd..be93e07 100644
--- a/scenes/ui/world/ActionPanel.tscn
+++ b/scenes/ui/world/ActionPanel.tscn
@@ -126,6 +126,7 @@ visible = false
 
 [node name="PickerLabel" type="Label" parent="PickerContainer"]
 unique_name_in_owner = true
+autowrap_mode = 3
 text = "Sobór — wybór:"
 
 [node name="ConfirmDialog" type="ConfirmationDialog" parent="."]
diff --git a/scripts/ui/world/ActionPanel.gd b/scripts/ui/world/ActionPanel.gd
index cd96fd6..1e20e14 100644
--- a/scripts/ui/world/ActionPanel.gd
+++ b/scripts/ui/world/ActionPanel.gd
@@ -4,10 +4,11 @@ extends VBoxContainer
 signal state_changed
 
 const AxisDeltaPickerScene := preload("res://scenes/ui/world/AxisDeltaPicker.tscn")
+const CouncilAxisPickerScene := preload("res://scenes/ui/world/CouncilAxisPicker.tscn")
 
 var state: Node = null
 var target_id: String = ""
-var _pending_action: String = ""
+var _pending_action: String = ""	# akcja czekająca na potwierdzenie; otwarty wybór soboru od niej nie zależy
 
 @onready var _name_label: Label = %TargetNameLabel
 @onready var _subtitle_label: Label = %SubtitleLabel
@@ -36,12 +37,16 @@ var _pending_action: String = ""
 @onready var _picker_label: Label = %PickerLabel
 @onready var _confirm_dialog: ConfirmationDialog = %ConfirmDialog
 
-var _picker: AxisDeltaPicker = null
+var _picker: AxisDeltaPicker = null			# sobór wasalski: oś i wielkość
+var _council_picker: CouncilAxisPicker = null	# sobór ekumeniczny: sama oś
 
 func _ready() -> void:
 	_picker = AxisDeltaPickerScene.instantiate()
 	_picker_container.add_child(_picker)
 	_picker.executed.connect(_on_picker_executed)
+	_council_picker = CouncilAxisPickerScene.instantiate()
+	_picker_container.add_child(_council_picker)
+	_council_picker.axis_chosen.connect(_on_council_axis_chosen)
 	_picker_container.visible = false
 
 	_alliance_btn.pressed.connect(_invoke_alliance)
@@ -94,6 +99,7 @@ func refresh() -> void:
 	_refresh_buttons(player, target, rel)
 	if closed != "":
 		_disable_buttons(closed)
+	_refresh_open_picker()
 
 # "" = gracz może działać; inaczej powód blokady wszystkich akcji.
 func _closed_text() -> String:
@@ -271,20 +277,44 @@ func _invoke_vassal_client() -> void:
 func _show_picker(kind: String) -> void:
 	if _is_closed():
 		return
-	_pending_action = kind
-	_picker.reset()
-	_picker_label.text = "Sobór ekumeniczny — wybór ustępstwa:" if kind == "sobor_ekum" else "Sobór wasalski — wybór ustępstwa:"
+	var ecumenical := kind == "sobor_ekum"
+	_picker.visible = not ecumenical
+	_council_picker.visible = ecumenical
+	if ecumenical:
+		_refresh_council_picker()
+	else:
+		_picker.reset()
+		_picker_label.text = "Sobór wasalski — wybór ustępstwa:"
 	_picker_container.visible = true
 
+func _refresh_council_picker() -> void:
+	_council_picker.show_axes(state, state.player_religion_id, target_id)
+	_picker_label.text = "Sobór ekumeniczny: wybierz oś, na której obie religie zbliżą się do siebie. Płacisz %d prestiżu, potem obie strony zyskują po %d." % [
+		DiplomacyManager.new().action_cost(state, DiplomacyManager.COUNCIL_PRESTIGE_COST, state.player_religion_id, target_id),
+		DiplomacyManager.COUNCIL_PRESTIGE_GAIN]
+
+# Stan mógł się zmienić przy otwartym wyborze (np. interdykt albo zwolnienie wasala z tego samego panelu).
+func _refresh_open_picker() -> void:
+	if not _picker_container.visible:
+		return
+	var button := _ecu_council_btn if _council_picker.visible else _vassal_council_btn
+	if button.disabled or not button.visible:
+		_picker_container.visible = false
+	elif _council_picker.visible:
+		_refresh_council_picker()
+
+func _on_council_axis_chosen(axis: String) -> void:
+	if _is_closed():
+		return
+	var _ok := DiplomacyManager.new().ecumenical_council(state, state.player_religion_id, target_id, axis)
+	_picker_container.visible = false
+	emit_signal("state_changed")
+	refresh()
+
 func _on_picker_executed(axis: String, delta: float) -> void:
 	if _is_closed():
 		return
-	var dm := DiplomacyManager.new()
-	if _pending_action == "sobor_ekum":
-		var _ok := dm.ecumenical_council(state, state.player_religion_id, target_id, axis)
-	elif _pending_action == "sobor_wasalski":
-		var _ok2 := dm.vassal_council(state, state.player_religion_id, target_id, axis, delta)
-	_pending_action = ""
+	var _ok := DiplomacyManager.new().vassal_council(state, state.player_religion_id, target_id, axis, delta)
 	_picker_container.visible = false
 	emit_signal("state_changed")
 	refresh()
```

- [ ] **Step 4:** `godot --headless --path . --import`, `TEST` — PASS, 84 / 1258.
- [ ] **Step 5:** `git add` plików z listy oraz `scripts/ui/world/CouncilAxisPicker.gd.uid`, commit `feat: wybór osi soboru z prognozą dla obu stron (spec 23)`.

## Chunk 5: okno, pomiar i dokumentacja

### Task 10: prawdziwe okno, pomiar „po”, dokumentacja

**Files:** Modify `docs/superpowers/specs/23-playable-core-design.md`, `docs/superpowers/specs/09-diplomacy-ui-design.md`, `CLAUDE.md`

- [ ] **Step 1:** `TEST` 5 razy, jeden po drugim — PASS za każdym razem. Zapisz faktyczną liczbę skryptów i testów.
- [ ] **Step 2: skrypt okna.** Zapisz jako `/tmp/s6a-window.gd`:

```gdscript
extends SceneTree

# Prawdziwe okno, etap 6a. Argument po "--": KATALOG_ZRZUTÓW.
const ISLAM := "islam"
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
	await _start(ISLAM)
	await _terms_and_costs()
	await _council()
	await _defeated_religion()
	await _war_prestige()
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

func _panel() -> Node:
	return shell.get_node("%WorldTab").get_node("%ActionPanel")

func _select(religion_id: String) -> void:
	shell.get_node("%WorldTab").preselect_religion(religion_id)
	await _frames()

func _rel(other_id: String) -> RelationState:
	return DiplomacyManager.new().get_or_create_relation(gs, ISLAM, other_id)

func _show_terms(religion_id: String, shot: String) -> void:
	await _select(religion_id)
	var label: Label = _panel().get_node("%TermsLabel")
	print("--- ", religion_id, "\n", label.text)
	await _in_window(label, "warunki: " + religion_id)
	await _shot(shot)

# Stan startowy: sąsiad i religia bez kontaktu.
func _terms_and_costs() -> void:
	await _click(shell.get_node("%TabBar").get_node("%WorldButton"))
	await _show_terms(EAST, "1-terms-neighbour")
	await _show_terms(WEST, "2-terms-no-contact")
	_expect(_panel().get_node("%TermsLabel").text.contains("Brak kontaktu"), "informacja o braku kontaktu")
	print(_panel().get_node("%AllianceButton").text, " ", _panel().get_node("%EcuCouncilButton").text)

func _council() -> void:
	# STAN WYMUSZONY: warunki soboru z Zachodem, który ma inne osie i nie ma frakcji przeciw.
	var player: Religion = gs.get_player_religion()
	var west: Religion = gs.get_religion(WEST)
	player.prestige = 300
	player.axes["C"] = 50.0
	west.axes = {"A": 40.0, "B": 68.0, "C": 90.0, "D": 55.0}
	_rel(WEST).theological_trust = 45.0
	_rel(WEST).military_tension = 0.0
	west.factions.clear()
	shell.refresh()
	await _select(WEST)
	await _click(_panel().get_node("%EcuCouncilButton"))
	var picker: Node = _panel()._council_picker
	for axis: String in ["A", "B", "C", "D"]:
		var button: Button = picker.get_node("%" + axis + "Button")
		print(button.text)
		await _in_window(button, "oś " + axis)
	await _shot("3-council-picker")
	var before: float = player.get_axis("C")
	await _click(picker.get_node("%CButton"))
	_expect(is_equal_approx(player.get_axis("C"), before + 8.0), "sobór przesunął naszą oś o 8")
	_expect(is_equal_approx(west.get_axis("C"), 82.0), "sobór przesunął oś Zachodu o 8")
	_expect(_panel().get_node("%EcuCouncilButton").disabled, "drugi sobór zablokowany")
	await _show_terms(WEST, "4-after-council")

func _defeated_religion() -> void:
	# STAN WYMUSZONY: Koptowie przegrali.
	gs.get_religion(COPTS).defeated_at_turn = gs.current_turn
	shell.refresh()
	await _show_terms(COPTS, "5-defeated-diplomacy")
	_expect(_panel().get_node("%InterdictButton").disabled, "interdykt na pokonanego zablokowany")
	await _click(shell.get_node("%TabBar").get_node("%MapButton"))
	await _click(shell.get_node("%MapTab").get_node("%MapView").get_node_for_id("egipt").get_node("%ClickArea"))
	await _unlock()
	await _shot("6-defeated-map")

func _war_prestige() -> void:
	# STAN WYMUSZONY: wojna z okupacją, zakończona pokojem z aneksją w turze gracza.
	var war := War.new()
	war.attacker_id = ISLAM
	war.defender_id = EAST
	war.state = "BATTLING"
	war.battles_won = 1
	war.contested_provinces = ["lewant"] as Array[String]
	gs.active_wars.append(war)
	var wm := WarManager.new()
	var before: int = gs.get_player_religion().prestige
	_expect(wm.conclude_peace(war, wm.annexation_terms(war, gs), gs), "pokój z aneksją")
	_expect(gs.get_player_religion().prestige == before + 30, "+30 prestiżu za jedną prowincję")
	shell.refresh()
	await _click(shell.get_node("%Header").get_node("%EndTurnButton"))
	await _unlock()
	var dialog: Node = shell._summary_dialog
	_expect(dialog != null, "podsumowanie tury")
	if dialog != null:
		var text: String = dialog.get_node("%OwnLabel").text
		print(text)
		_expect(text.contains("Prestiż za wynik wojny: +30"), "nagroda w podsumowaniu")
		await _shot("7-summary")
```

- [ ] **Step 3: okno.** W tle, z wyjściem do pliku, **bez** `--headless`: `godot --path . -s /tmp/s6a-window.gd -- "$PWD/cmux-assets/spec-23-stage-6a"`. Oczekiwane: `okno=[P: (0.0, 0.0), S: (1280.0, 720.0)]`, `KONIEC doszedł=true błędy=0`, brak `SCRIPT ERROR` i `WATCHDOG`. W trybie `--headless` skrypt przeszedł na prototypie.

  Obejrzyj wszystkie zrzuty. Sprawdź: teksty po polsku i nieucięte, brak ID w rodzaju `western_christianity`, `%TermsLabel` się zawija i nie wypycha siatki akcji, cztery osie soboru są czytelne, na mapie widać „Ta religia już przegrała.” przy wojnie i misjonarzach. Błąd wyglądu naprawiaj osobnym cyklem test → poprawka → commit. Zrzutów nie commituj.
- [ ] **Step 4: pomiar „po”.** Polecenie z Tasku 0, Step 4, z `/tmp/s6a-after` zamiast `/tmp/s6a-before`. **Tylko raport, bez strojenia.** Prototyp dał (70 partii, 10 ziaren na religię):

| | Przed | Po |
|---|---|---|
| najwcześniejszy koniec | tura 48 | tura 48 |
| mediana / najpóźniejszy koniec | 58,5 / 115 | 58,5 / 123 |
| Ziemia Świętych Gajów (Słowianie) | 44 | 44 |
| odrodzenie Zoroastryzmu | 20 | 21 |
| Ziemia Święta (Bizancjum / Koptowie) | 3 / 3 | 2 / 3 |
| wojny na partię (rozpoczęte / zakończone) | 4,4 / 3,6 | 4,0 / 3,1 |
| interdykty / koalicje na partię | 5,8 / 0,1 | 5,9 / 0,1 |
| prestiż za wojny na partię (zyski / straty) | – | +58,3 / −17,2 |
| średni prestiż NPC na końcu | 255 | 338 |

  Odpowiedz: czy któraś partia kończy się przed turą 40 (jeśli tak, zgłoś to na początku raportu i nie zamykaj etapu); czy wyniki zgadzają się z tabelą, a jeśli nie, co je zmieniło. Wojny między NPC nie używają jeszcze zgody, więc różnice pochodzą tylko z prestiżu i blokady wojny z pokonanymi.
- [ ] **Step 5: spec.** W „6a: koszt i kontakt” zastąp ostatni punkt:

  > - Na starcie kontakt ma 11 z 21 par: 9 przez granicę, 2 przez jedną prowincję (islam–Koptowie, arabskie–zoroastryzm). Chrześcijaństwo Zachodnie i Słowianie mają kontakt tylko ze Wschodnim.

  Po „6a: religie, które przegrały” dodaj `### 6a: pomiar po wdrożeniu` (tabela z faktycznymi wynikami) i `### 6a: rozstrzygnięcia z wdrożenia` (punkty 1–3 z tego planu z decyzją użytkownika, punkty 5, 7, 8, 11–16 i 18–22 oraz odstępstwa). Punkty 19 i 20 przepisz w całości, z przykładami tur.

  W „Strojenie balansu na końcu” dopisz uwagę do etapu 9:

  > - **Wasale a zwycięstwa:** próg „patron ma co najmniej 2 razy więcej prowincji” (`VASSAL_PROVINCE_RATIO`) utrudnia zwycięstwa liczone wasalami. Na starcie Chrześcijaństwo Zachodnie (2 prowincje) spełnia go tylko wobec islamu (1 prowincja), a Reformacja Apostolska wymaga 4 wasali. Sprawdzić, czy ta droga jest osiągalna.

  W „Plany” dopisz „dla 6a: `docs/superpowers/plans/23-playable-core-stage-6a.md`.”

  W `docs/superpowers/specs/09-diplomacy-ui-design.md` przy ukrywaniu `Wasal: klient` u silniejszego gracza (wiersz 6 tabeli akcji i lista „Ukryte” w „Stany niedostępności”) dopisz „(zniesione w spec 23, etap 6a)”.
- [ ] **Step 6: `CLAUDE.md`.** Liczbę w `# Full suite (currently … tests)` zmień na faktyczną. W opisie `process_turn` zmień „war weariness decay → active wars” na „war weariness decay → peace prestige → active wars”, a przy czyszczeniu `turn_events` dopisz „(świeże `war_prestige` zostają)”. Na końcu akapitu „Spec 23” dopisz:

  > Etap 6a: każda akcja dyplomatyczna ma w `DiplomacyManager` jedną bramkę `*_block_reason` (`alliance`, `council`, `missionaries`, `suzerainty`, `vassal_council`, `interdict`), wspólną dla gracza, NPC i UI; kody z przedrostkiem `npc_` to odmowa NPC i pojawiają się tylko, gdy o tej stronie nie decyduje gracz (`WarManager.player_decides`). Teksty powodów są w `DiplomacyTexts`; nowy kod wymaga tam tekstu. Otwarty wybór soboru w `ActionPanel` zależy od widoczności, nie od `_pending_action` (to pole ma tylko okno potwierdzenia). Koszt sojuszu, soboru i misjonarzy liczy `action_cost` (Hierarchia ×0,8, brak kontaktu ×1,5; `has_contact`). Sobór przesuwa obie strony o `council_shift`, para raz na `COUNCIL_REPEAT_TURNS` tur (`RelationState.council_turn`). Religii, która przegrała, nikt nie wypowie wojny (`target_defeated`) ani nie zaproponuje dyplomacji; wyjść z istniejącej więzi można. Prestiż za wojnę i `record_war_result` liczy wyłącznie `WarManager._end_war`; nowa droga zakończenia wojny musi przez nie przejść. Premia za pokój wynika z `RelationState.war_ended_turn` i `Religion.birth_turn` (`peace_turns`). `record_event` ma pola `amount` i `turn`; zdarzenia `war_prestige` z tury gracza przechodzą przez czyszczenie na początku `process_turn`.
- [ ] **Step 7:** `TEST` — PASS, liczba jak w Stepie 1. `git add CLAUDE.md docs/superpowers/specs/23-playable-core-design.md docs/superpowers/specs/09-diplomacy-ui-design.md`, commit `docs: etap 6a w specu i CLAUDE.md (spec 23)`.
- [ ] **Step 8:** Zgłoś użytkownikowi ścieżki zrzutów, liczbę testów, wyniki pomiaru, odstępstwa od planu i pytania 1–3 z sekcji „Do decyzji użytkownika”, jeśli są nadal otwarte.
