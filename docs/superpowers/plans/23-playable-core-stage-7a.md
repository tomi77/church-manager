# Etap 7a: kontratak i pokój — plan wdrożenia

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** W każdej wojnie uderzają obie strony: zaatakowany odbija swoje prowincje i zajmuje ziemię napastnika, a pokój, wyczerpanie i nagrody działają tak samo w obie strony, dla gracza i dla NPC.

**Architecture:** `War` pamięta osobno dla każdej strony ostatnie uderzenie, koniec umacniania i zajęte prowincje, a stan `OCCUPYING` znika. `WarManager.attack_block_reason(war, strona, prowincja, state)` jest jedyną bramką uderzenia dla gracza, NPC i UI; reguła „najpierw własna ziemia” w tej bramce sprawia, że okupuje najwyżej jedna strona (`occupier_id`). Pokój, klęska, prestiż i `homeland_secured` pytają, kto okupuje, a nie kto zaczął wojnę.

**Tech Stack:** Godot 4.8, GDScript 2.0, GUT.

**Spec:** `docs/superpowers/specs/23-playable-core-design.md`, „Etap 7”, podsekcje „7a” oraz „Testy i sprawdzenie”. Sojusznicy i koalicje (7b) mają osobny plan.

## Decyzje użytkownika

Użytkownik przyjął wszystkie rozwiązania 2026-12-26. Każdy punkt opisuje przyjęte rozwiązanie. Najważniejsze są 1–3.

1. **Graczowi dużo trudniej zdobyć prowincję, a Słowianom i Religiom Arabskim prawie się to nie udaje.** To skutek reguł z projektu, nie błąd. NPC oddaje ziemię dopiero przy zmęczeniu powyżej 60, czyli po około 20 turach wojny, a przez ten czas może ją co turę odbijać. Sprawdzone osobnym skryptem: 20 ziaren na religię, najwyżej 80 tur albo do końca gry, sukces to pierwsza zdobyta prowincja.

   | Gracz | Przed 7a (A, B i C) | Po, strategia A | Po, strategia B | Po, strategia C |
   |---|---|---|---|---|
   | islam | 20/20 | 0/20 | 1/20 | 20/20 |
   | Chrześcijaństwo Zachodnie | 20/20 | 7/20 | 13/20 | 13/20 |
   | Chrześcijaństwo Wschodnie | 20/20 | 19/20 | 20/20 | 20/20 |
   | Zoroastryzm | 20/20 | 18/20 | 20/20 | 20/20 |
   | Koptowie | 20/20 | 1/20 | 1/20 | 20/20 |
   | Religie Arabskie | 20/20 | 1/20 | 3/20 | 5/20 |
   | Słowianie | 20/20 | 0/20 | 1/20 | 1/20 |

   - **A, naiwna:** wypowiada wojnę pierwszemu sąsiadowi z listy i uderza w pierwszy dozwolony cel. Gdy ktoś napadnie ją samą, nie uderza wcale. Aneksji żąda tylko na początku tury, przed uderzeniem, czyli najwcześniej turę po wygranej, gdy NPC mógł już odbić prowincję.
   - **B:** ta sama wojna co w A, ale trzy zmiany naraz: uderza w cel z największą szansą, uderza także w wojnach obronnych i żąda aneksji zaraz po wygranej.
   - **C:** jak B, a do tego wypowiada wojnę temu sąsiadowi, u którego ma największą szansę.

   Różnica A–B nie mówi więc, która z trzech zmian pomaga; różnica B–C to sam wybór przeciwnika. Koptom i islamowi pomaga właśnie on.

   Przyjęte: zostaje do etapu 9, bo projekt zakazuje strojenia w 7a. Test z etapu 3 „każda religia może zdobyć prowincję” sprawdza odtąd możliwość (co najmniej jedno z 30 ziaren), a nie pewność. **Ten test jest kruchy:** Słowianom udaje się dopiero w ziarnie 20, więc zmiana reguł albo kolejności losowań (np. w 7b) może go zepsuć bez błędu w kodzie. Mówi o tym komentarz w teście. Alternatywa: już teraz obniżyć `ACCEPT_ANNEXATION_WEARINESS` albo wydłużyć umacnianie.
2. **Wypowiedzenie wojny może teraz kosztować ziemię, a nawet całą grę.** W 70 biernych partiach napastnik anektował 47 prowincji, a obrońca 61. Przy równym zmęczeniu pierwszy pada napastnik (reguła z wcześniejszych etapów). Dotąd tracił tylko okupację, teraz także prowincje zajęte przez obrońcę. Religia z jedną prowincją (islam) może tak stracić wszystko i przegrać grę; w pomiarze z punktu 1 islam ze strategią A odpadł tak w 17 z 20 partii, najczęściej w turze 35. Gracz ma wyjście: okupujący NPC przyjmuje biały pokój już powyżej zmęczenia 40 (punkt 7), a wtedy zajęta ziemia wraca do gracza. Przyjęte: zostaje. Alternatywa: przy remisie pada strona, której ziemię okupuje wróg.
3. **Umacnia się tylko ten, kto wygrał własne uderzenie.** Projekt mówi „strona, która wygrała bitwę”, a obrona to też wygrana bitwa. Przyjęte: odparcie ataku nie wstrzymuje obrońcy. Inaczej słabszy mógłby beznadziejnymi atakami co turę blokować silniejszego. Alternatywa: umacnianie po każdej wygranej bitwie.
4. **Dwie tury umacniania to tura bitwy i następna.** Wygrana w turze T, następne uderzenie w T+2, tak samo jak dotąd przy okupacji. Alternatywa: dwie pełne tury po bitwie (T+3).
5. **„Najpierw własna ziemia” liczy się osobno w każdej wojnie.** Prowincja okupowana w wojnie z A nie zabrania zajmować ziem B. Odbija się ją w tej wojnie, w której została zajęta. Alternatywa: zakaz obejmujący wszystkie wojny, który zamroziłby religię walczącą na dwa fronty.
6. **W rozliczeniu tury najpierw uderza napastnik, potem obrońca.** NPC może więc odbić prowincję w tym samym rozliczeniu, w którym ją stracił. Gracz uderza w swojej turze, przed NPC. Alternatywa: losowa kolejność.
7. **Okupujący NPC od razu żąda aneksji i dopóki okupuje, nie proponuje białego pokoju**, nawet bardzo zmęczony. Tak działał dotąd napastnik; teraz także obrońca. Przyjmuje go jednak od gracza na zwykłym progu, powyżej zmęczenia 40, choć traci wtedy zdobycz. Gracz, któremu NPC zajął ziemię, może ją więc odzyskać białym pokojem, zanim sam padnie, w roli napastnika i obrońcy. Między NPC to się nie zdarza: okupant proponuje pierwszy, a NPC prosi o biały pokój dopiero przy zmęczeniu (powyżej 60 obrońca, powyżej 70 napastnik), przy którym zgadza się już na aneksję. Alternatywa: okupujący NPC odmawia białego pokoju albo ma wyższy próg.
8. **Biały pokój, gdy okupuje obrońca, to wygrana obrona:** obrońca oddaje zajęte prowincje i dostaje zwykłe 20 prestiżu. Projekt mówi tylko o aneksji.
9. **Podsumowanie tury** dostaje linie o okupacji i odbiciu, ale tylko dotyczące gracza. Między NPC byłyby niemal co turę, a granice zmienia dopiero aneksja (tę widać). Odparte uderzenia wroga nie mają linii; widać je w sekcji konfliktów jako wygrane bitwy.
10. **Mapa nie oznacza okupowanych prowincji.** Projekt wymaga tylko przycisku z szansą albo powodem. O okupacji mówi panel prowincji, sekcja konfliktów i podsumowanie. Alternatywa: znak na prowincji (mała praca, osobne zadanie).

### Sprzeczności kodu z zamysłem, których ten plan nie rusza

11. **Bonus casus belli nic nie daje.** `compute_army_strength` dodaje `CB_BONUS` obu stronom, więc w `win_chance` się skraca. Było tak przed 7a. Poprawka zmieniłaby wszystkie szanse, dlatego należy do etapu 9.
12. **Premię za sojusznika w świętej wojnie** dostaje tylko ten, kto wypowiedział wojnę, także teraz, gdy obrońca sam atakuje. Do rozstrzygnięcia przy sojusznikach w 7b.
13. **Koalicje i wskaźnik zagrożenia** nadal patrzą tylko na `attacker_id`. Projekt 7b usuwa wskaźnik, więc 7a go nie poprawia.

## Zasady

- Identyfikatory po angielsku, teksty UI, komentarze i commity po polsku z pełnymi znakami. Wcięcia tabulatorami. Węzły przez `%Name`. Sygnały przez `emit_signal("nazwa")`.
- Bloki `diff` są względem stanu po poprzednim zadaniu i pochodzą wprost z gita. Zapisz blok do pliku i nałóż przez `git apply PLIK` albo wprowadź ręcznie. Nowe pliki też są w blokach `diff`.
- Po dodaniu pliku `.gd` uruchom `godot --headless --path . --import` i commituj też jego `.uid`.
- Plik testów, który się nie parsuje, GUT po cichu pomija. Zawsze porównuj liczbę skryptów i testów.
- **Szybka komenda testów (`TEST`)** jest w Tasku 0. Nigdy dwóch przebiegów naraz: logi są wspólne. Pojedynczy plik: `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gtest=res://tests/engine/PLIK.gd -gexit`.
- **Liczby są ZMIERZONE** na prototypie, pełnym zestawem po każdym zadaniu:

| Po zadaniu | Skrypty | Testy |
|---|---|---|
| start (`e10bc47`) | 86 | 1312 |
| 1 | 86 | 1313 (+1) |
| 2 | 87 | 1325 (+13, −1) |
| 3 | 87 | 1326 (+1) |
| 4 | 88 | 1333 (+7) |
| 5 | 88 | 1342 (+10, −1) |
| 6 | 88 | 1348 (+7, −1) |
| 7 | 88 | 1351 (+4, −1) |
| 8 | 88 | 1355 (+4) |

- `tests/engine/test_full_game.gd` ma przechodzić **bez zmian**. Jeśli bierna partia kończy się przed turą 40, zatrzymaj się i zgłoś; nie zmieniaj progów.
- Nigdy `git add -A`; pliki dodawaj po nazwie. `cmux-assets/` zostaje poza repo. Bez push.
- Każdy commit kończy się, po pustej linii, linią `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`.
- Poza zakresem: pomoc sojuszników i koalicje (7b), cechy religii (8), strojenie (9).

### Co sprawdził prototyp, a czego nie

Sprawdzone na kopii repo:
- bloki `diff` wyjęte z tego pliku nakładają się po kolei na czystą kopię `e10bc47`, a pełny zestaw jest zielony po każdym zadaniu, z liczbami z tabeli;
- testy każdego zadania na kodzie sprzed niego: nie przechodzą dokładnie te, które podają kroki „FAIL”;
- pełny zestaw kilka razy na końcowym kodzie, za każdym razem zielony;
- mutacje: testy wykrywają propozycję pokoju zawsze od napastnika, odwróconą kolejność uderzeń, brak każdej z obu części blokady przy `Odbij` i podpowiedź odbicia po klęsce;
- testy blokad przy 8 i 4 klatkach na sekundę: przed Taskiem 1 nie przechodzi kilka, na końcowym kodzie przechodzą wszystkie;
- 70 biernych partii przed i po (wyniki w Tasku 10): najkrótsza 48 tur w obu pomiarach;
- skrypt okna z Tasku 9 w prawdziwym oknie 1280x720: 0 błędów, wszystkie dziewięć zrzutów obejrzane.

Niesprawdzone:
- partie, w których gracz aktywnie prowadzi wojny przez UI (punkt 1 mierzy skrypt grający akcjami silnika);
- komputer inny niż ten, na którym powstał prototyp.

## Mapa plików

| Plik | Zmiana | Zadanie |
|---|---|---|
| `tests/ui/input_guard.gd` (nowy) | wspólne zatrzymywanie i przeczekiwanie blokad klikania w testach | 1 |
| `scripts/engine/War.gd` | `counter_provinces`, `last_strike_turn`, `resting_until`, `has_side`, `other_side`, `taken_by`; bez `last_attack_turn` i `OCCUPYING` | 2 |
| `scripts/engine/WarManager.gd` | uderzenia obu stron, teren, pokój, klęska, prestiż, zdarzenia | 2, 3, 4, 8 |
| `scripts/engine/VictoryManager.gd` | `record_war_result` z tym, kto anektował | 4 |
| `scripts/engine/TurnManager.gd` | koniec stanu `OCCUPYING`; uderzenia obu stron NPC | 2, 5 |
| `scripts/engine/AIManager.gd` | cel dla podanej strony; pokój według tego, kto okupuje | 2, 5 |
| `scripts/ui/map/ProvinceActions.gd` | blokada po odświeżeniu; `Kontratakuj` i `Odbij` | 1, 2, 6 |
| `scripts/ui/map/ProvinceDetailPanel.gd` | nagłówek akcji także przy odbiciu | 6 |
| `scripts/ui/world/ConflictSection.gd` | aneksja, okupacja i umacnianie dla obu stron | 2, 7 |
| `scripts/ui/dialogs/WarDecisionDialog.gd` | biały pokój mówi, czyje prowincje wracają | 8 |
| `scripts/ui/TurnSummary.gd` | teksty `occupied` i `recaptured` | 8 |
| `tests/engine/test_counterattack.gd` (nowy) | reguły uderzeń obu stron i „okupuje najwyżej jedna strona” | 2, 3, 8 |
| `tests/engine/test_counter_peace.gd` (nowy) | pokój i klęska, gdy okupuje obrońca | 4, 5 |

## Stan silnika, na którym opiera się plan (sprawdzony w kodzie)

- `contested_provinces` zostaje listą zdobyczy napastnika, a `counter_provinces` jest drugą, dla obrońcy. Jedna wspólna lista z okupantem wyliczanym z właściciela myliłaby się, gdy prowincja nawróci się w trakcie wojny na wiarę przeciwnika.
- Prowincja może zmienić właściciela w środku wojny (schizma, nawrócenie, inna wojna). Listy czyści `drop_lost_occupations`: co turę w `_process_active_wars` i przed każdym uderzeniem. Bez drugiego miejsca prowincja, która wróciła do właściciela, dałaby dwóch okupantów naraz.
- `battles_won` i `battles_lost` to nadal bitwy wygrane przez napastnika i przez obrońcę, bez względu na to, kto uderzał. `VictoryManager._was_fought` i nagroda za obronę zależą tylko od ich sumy.
- `_apply_forced_council` i `_apply_clergy_extermination` wołają tylko testy, więc zostają bez zmian.
- `RelationState`, sojusze i koalicje nie czytają pól wojny, które się zmieniają.

### Istniejące testy do zmiany

Nowa treść jest w blokach podanego zadania.

| Test | Dlaczego | Zadanie |
|---|---|---|
| testy podwójnego kliknięcia i klawiatury w `test_province_war_actions.gd`, `test_defense_actions.gd`, `test_war_decision_dialog.gd`, `test_main_shell_game_over.gd`, `test_turn_summary.gd`, `test_idea_inbox.gd` | ścigały się z zegarem | 1 |
| `test_war_attack.gd`, `test_war_manager.gd`, `test_war_outcome.gd`, `test_war_reachability.gd`, `test_ai_manager.gd`: wywołania ataku | nowy argument: strona, która uderza | 2 |
| `test_turn_manager.gd::test_process_turn_occupying_war_returns_to_battling_after_2_turns` | stan `OCCUPYING` znika; zastępuje go `test_the_winner_rests_while_the_other_side_may_strike` | 2 |
| `test_war_manager.gd`: cztery testy `test_compute_strength_*` z Mezopotamią jako celem | islam był napastnikiem we własnej prowincji; cel to teraz Lewant, bez premii terenu | 3 |
| `test_peace_offers.gd::test_only_the_attacker_can_demand_occupied_provinces` | żąda ten, kto okupuje; kod `not_attacker` znika | 4 |
| `test_turn_manager.gd::test_npc_does_not_attack_when_player_is_attacker` | obrońca NPC teraz uderza | 5 |
| `test_defeat_theology.gd::test_player_cannot_farm_defeats_one_after_another` | kontratak zabierał graczowi jedyną prowincję; test bada samo wyczerpanie | 5 |
| `test_war_reachability.gd::test_every_religion_can_conquer_a_province` | zdobycz jest możliwa, ale nie pewna (punkt 1) | 5 |
| `test_province_war_actions.gd::test_defender_sees_who_attacks` | zastępują go testy kontrataku i odbicia | 6 |
| `test_conflict_section.gd::test_defender_has_no_annexation_button` | obrońca ma ten przycisk | 7 |

## Chunk 1: punkt odniesienia i testy zależne od zegara

### Task 0: testy i pomiar „przed” (bez commitu)

- [ ] **Step 1:** Upewnij się, że jesteś na gałęzi `spec-23-stage-7a`, a `git status --short` pokazuje najwyżej `cmux-assets/` i ten plan.
- [ ] **Step 2: `TEST`.** Raz: `mkdir -p /tmp/s7a-gut`. Potem, dosłownie, jako jedno polecenie z katalogu repo (`timeout: 400000`):

```
rm -f /tmp/s7a-gut/*.log; find tests/ui -name 'test_*.gd' | sort | sed 's|^|res://|' > /tmp/s7a-gut/ui.txt; g() { godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gexit "$1" > /tmp/s7a-gut/$2.log 2>&1; echo "$2 exit $?"; }; (g -gdir=res://tests/engine engine & g "-gtest=$(awk 'NR%5==0' /tmp/s7a-gut/ui.txt | paste -sd, -)" ui0 & g "-gtest=$(awk 'NR%5==1' /tmp/s7a-gut/ui.txt | paste -sd, -)" ui1 & g "-gtest=$(awk 'NR%5==2' /tmp/s7a-gut/ui.txt | paste -sd, -)" ui2 & g "-gtest=$(awk 'NR%5==3' /tmp/s7a-gut/ui.txt | paste -sd, -)" ui3 & g "-gtest=$(awk 'NR%5==4' /tmp/s7a-gut/ui.txt | paste -sd, -)" ui4 & wait); grep -hE 'Failing Tests|\[Failed\]|SCRIPT ERROR|Parse Error' /tmp/s7a-gut/*.log; cat /tmp/s7a-gut/*.log | awk '/^Scripts/{s+=$2} /^Tests/{t+=$2} /^Passing Tests/{p+=$3} END{print "SUMA skrypty",s,"testy",t,"przechodzi",p}'
```

  Gdy katalog logów jest pusty, zsh wypisze na początku `no matches found`; to nieszkodliwe.

  PASS = sześć razy `exit 0`, brak linii o błędach, `przechodzi` równe `testy`, liczby jak w tabeli. Oczekiwane teraz: 86 / 1312.
- [ ] **Step 3: skrypt pomiaru.** Zapisz jako `/tmp/s7a-measure.gd` (działa na kodzie przed 7a i po nim):

```gdscript
extends SceneTree

# Bierne partie: gracz nic nie robi. Działa na kodzie sprzed etapu 7a i po nim; przed nim obrońca nie uderza.
# Argumenty po „--”: religie; „accept” = gracz przyjmuje każdą propozycję zamiast je ignorować.
const PLAYABLE: Array[String] = ["islam", "western_christianity", "eastern_christianity",
	"zoroastrianism", "coptic_christianity", "arabian_paganism", "slavic_paganism"]
const SEEDS := 10

func _initialize() -> void:
	# Ziarno jest osobne na partię, więc podział na procesy nie zmienia wyników.
	var chosen := OS.get_cmdline_user_args()
	var accept := "accept" in chosen
	for player_id: String in PLAYABLE:
		if player_id in chosen:
			_series(player_id, accept)
	quit()

func _new_game(player_id: String) -> Node:
	var gs: Node = load("res://scripts/engine/GameState.gd").new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	RelationLoader.apply_from_file(gs, "res://data/relations_historical.json")
	return gs

func _pair(rel: RelationState) -> String:
	return "%s+%s" % [rel.religion_a_id, rel.religion_b_id]

func _series(player_id: String, accept: bool) -> void:
	var results := {}
	var ends: Array[int] = []
	var by_religion := {}	# udział religii w sojuszach, soborach, wymianach i patronatach
	var rows := {}
	for key: String in ["wojny", "zakończone wojny", "interdykty", "koalicje", "sojusze", "sobory", "wymiany misjonarzy",
			"patronaty", "zerwane sojusze", "wypowiedziane patronaty", "bunty wasali", "porażki przez wasalstwo",
			"propozycje: sojusz", "propozycje: sobór", "propozycje: patronat",
			"uderzenia napastnika", "uderzenia obrońcy", "odbicia przez napastnika", "odbicia przez obrońcę",
			"okupacje obrońcy", "aneksje napastnika", "aneksje obrońcy", "klęski napastnika", "klęski obrońcy",
			"linie o świecie", "tury tylko z liniami o świecie", "tury", "średni prestiż NPC na końcu"]:
		rows[key] = []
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
		var seen_missions := {}
		var allied := {}
		var councils := {}
		var patrons := {}
		var join := func(key: String, ids: Array) -> void:
			counts[key] += 1
			for id: String in ids:
				by_religion[id] = by_religion.get(id, 0) + 1
		while not gs.is_game_over() and player.defeated_at_turn == -1 and gs.current_turn <= 200:
			var turn: int = gs.current_turn
			var defenders := {}	# para stron → obrońca, z wojen trwających przed rozliczeniem
			for war: War in gs.active_wars:
				defenders[[war.attacker_id, war.defender_id]] = war.defender_id
				defenders[[war.defender_id, war.attacker_id]] = war.defender_id
			tm.process_turn(gs)
			counts["tury"] += 1
			for event: Dictionary in gs.turn_events:
				match event["kind"]:
					"interdict": counts["interdykty"] += 1
					"war_ended": counts["zakończone wojny"] += 1
					"vassal_revolt": counts["bunty wasali"] += 1
				# W zdarzeniach o prowincjach to_id to strona, która zyskała.
				var by_defender: bool = defenders.get([event["from_id"], event["to_id"]], "") == event["to_id"]
				match event["kind"]:
					"recaptured": counts["odbicia przez obrońcę" if by_defender else "odbicia przez napastnika"] += 1
					"occupied": counts["okupacje obrońcy"] += int(by_defender)
					"annexed": counts["aneksje obrońcy" if by_defender else "aneksje napastnika"] += 1
			var summary := TurnSummary.build(gs)
			if not summary.is_empty():
				counts["linie o świecie"] += summary["world"].size()
				counts["tury tylko z liniami o świecie"] += int(summary["own"].is_empty())
			if "pending_proposals" in gs:	# pole od etapu 6b
				for offer: Dictionary in gs.pending_proposals.duplicate():
					counts["propozycje: %s" % {"alliance": "sojusz", "council": "sobór", "patronage": "patronat"}[offer["kind"]]] += 1
					if accept:
						load("res://scripts/engine/ProposalManager.gd").new().answer(gs, offer, true)
			for war: War in gs.active_wars:
				if not seen_wars.has(war):
					seen_wars[war] = true
					counts["wojny"] += 1
			for war: War in seen_wars:
				if "last_strike_turn" in war:	# pole od etapu 7a
					counts["uderzenia napastnika"] += int(war.last_strike_turn.get(war.attacker_id, 0) == turn)
					counts["uderzenia obrońcy"] += int(war.last_strike_turn.get(war.defender_id, 0) == turn)
				else:
					counts["uderzenia napastnika"] += int(war.last_attack_turn == turn)
				if war.outcome == "LOSS" and seen_wars[war]:
					seen_wars[war] = false
					var attacker_fell: bool = gs.get_religion(war.attacker_id).war_weariness >= WarManager.WEARINESS_FORCED_PEACE
					counts["klęski napastnika" if attacker_fell else "klęski obrońcy"] += 1
			for coalition: Coalition in gs.active_coalitions:
				if not seen_coalitions.has(coalition):
					seen_coalitions[coalition] = true
					counts["koalicje"] += 1
			for rel: RelationState in gs.relations:
				var sides := [rel.religion_a_id, rel.religion_b_id]
				if rel.alliance_active and not allied.get(_pair(rel), false):
					join.call("sojusze", sides)
				elif not rel.alliance_active and allied.get(_pair(rel), false):
					counts["zerwane sojusze"] += 1
				allied[_pair(rel)] = rel.alliance_active
				if rel.council_turn != councils.get(_pair(rel), -1):
					join.call("sobory", sides)
				councils[_pair(rel)] = rel.council_turn
			for i in gs.missionary_missions.size():
				var mission: MissionaryMission = gs.missionary_missions[i]
				if not seen_missions.has(mission):
					seen_missions[mission] = true
					if i % 2 == 0:	# wymiana to dwie misje, zawsze obok siebie
						join.call("wymiany misjonarzy", [mission.source_id, mission.target_id])
			for religion: Religion in gs.all_religions():
				var before: String = patrons.get(religion.id, "")
				if religion.suzerain_id != before:
					if before != "":
						counts["wypowiedziane patronaty"] += 1
					if religion.suzerain_id != "":
						join.call("patronaty", [religion.id, religion.suzerain_id])
				patrons[religion.id] = religion.suzerain_id
				if religion.defeated_reason == "long_vassalage" and religion.defeated_at_turn == turn + 1:
					counts["porażki przez wasalstwo"] += 1
		counts["wypowiedziane patronaty"] -= counts["bunty wasali"]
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
	print("    @udział: %s" % by_religion)
```

- [ ] **Step 4: statystyki.** Zapisz jako `/tmp/s7a-stats.py`:

```python
import ast, glob, re, sys, statistics as st
for d in sys.argv[1:]:
    rows, ends, wins, part = {}, [], {}, {}
    for f in sorted(glob.glob(f'{d}/*.log')):
        for line in open(f):
            if 'ERROR' in line:
                print(f, line.strip())
            m = re.match(r'(\w+) \| (\{.*\}) \| koniec (\[.*\])', line)
            if m:
                e = ast.literal_eval(m[3]); ends += e
                for k, v in ast.literal_eval(m[2]).items():
                    wins[k] = wins.get(k, 0) + v
            m = re.match(r'    @udział: (\{.*\})', line)
            if m:
                for k, v in ast.literal_eval(m[1]).items():
                    part[k] = part.get(k, 0) + v
                continue
            m = re.match(r'    (.+): (\[.*\])', line)
            if m:
                rows.setdefault(m[1], []).extend(ast.literal_eval(m[2]))
    print('==', d, 'partii', len(ends), 'mediana', st.median(ends), 'min', min(ends), 'max', max(ends))
    print('  ', dict(sorted(wins.items(), key=lambda x: -x[1])))
    for k, v in rows.items():
        print('   ', k, 'suma', sum(v), 'średnio', round(sum(v) / len(v), 2), 'max', max(v))
    print('    udział na partię', {k: round(v / max(len(ends), 1), 1) for k, v in part.items()})
```

- [ ] **Step 5: pomiar.** Raz: `mkdir -p /tmp/s7a-before /tmp/s7a-after`. Potem jako jedno polecenie z katalogu repo (`timeout: 600000`):

```
(for r in islam western_christianity eastern_christianity zoroastrianism coptic_christianity arabian_paganism slavic_paganism; do godot --headless --path . -s /tmp/s7a-measure.gd -- $r > /tmp/s7a-before/$r.log 2>&1 & done; wait); python3 /tmp/s7a-stats.py /tmp/s7a-before
```

  Oczekiwane: 70 partii, brak `ERROR`, wyniki jak w kolumnie „Przed” w Tasku 10. Uderzenia, odbicia i aneksje obrońcy są zerowe.

### Task 1: testy blokad nie zależą od zegara

**Files:** Create `tests/ui/input_guard.gd`; Modify `scripts/ui/map/ProvinceActions.gd`; Test `tests/ui/test_province_war_actions.gd`, `test_defense_actions.gd`, `test_war_decision_dialog.gd`, `test_main_shell_game_over.gd`, `test_turn_summary.gd`, `test_idea_inbox.gd`

Drugie kliknięcie w teście musi trafić w czas blokady (0,4 s), a klatki na obciążonym komputerze trwają dłużej. Pomocnik zatrzymuje blokadę, zanim test odda pierwszą klatkę, i czeka na jej faktyczny koniec. Przy okazji wychodzi błąd w grze: `ProvinceActions` ustawia blokadę tylko przed odświeżeniem, więc wolne odświeżenie ją zjada (ta sama wada co w commicie `d1c3658`).

- [ ] **Step 1: testy**

```diff
diff --git a/tests/ui/input_guard.gd b/tests/ui/input_guard.gd
new file mode 100644
index 0000000..6b0f50b
--- /dev/null
+++ b/tests/ui/input_guard.gd
@@ -0,0 +1,29 @@
+extends RefCounted
+
+# Klatki testu trwają dłużej na obciążonym komputerze, więc drugie kliknięcie nie może ścigać się z zegarem.
+# Zatrzymanie trzeba wywołać przed pierwszym await po akcji, która włączyła blokadę.
+
+# Blokada całego ekranu po turze, decyzji albo reakcji (MainShell).
+static func hold(shell: MainShell) -> void:
+	_timer(shell).paused = true
+
+# Czeka na samo zdjęcie blokady, a nie przez stały czas; jeszcze jedna klatka usuwa ją z drzewa.
+static func wait_out(shell: MainShell) -> void:
+	if shell._click_blocker != null:	# przy niskim FPS mogła już minąć
+		_timer(shell).paused = false
+	for i in 10000:
+		if shell._click_blocker == null:
+			break
+		await shell.get_tree().process_frame
+	await shell.get_tree().process_frame
+
+static func _timer(shell: MainShell) -> Timer:
+	return shell._click_blocker.get_child(0)
+
+# Blokada panelu prowincji (ProvinceActions, DefenseActions). Musi już działać.
+static func prolong(panel: Control) -> void:
+	assert(panel._guard_until_msec > 0, "akcja nie włączyła blokady")
+	panel._guard_until_msec = Time.get_ticks_msec() + 600000
+
+static func expire(panel: Control) -> void:
+	panel._guard_until_msec = 0
diff --git a/tests/ui/test_defense_actions.gd b/tests/ui/test_defense_actions.gd
index e7d1bc0..6c60fba 100644
--- a/tests/ui/test_defense_actions.gd
+++ b/tests/ui/test_defense_actions.gd
@@ -3,6 +3,7 @@ extends GutTest
 const DefenseScene := preload("res://scenes/ui/map/DefenseActions.tscn")
 const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
 const GameStateScript := preload("res://scripts/engine/GameState.gd")
+const InputGuard := preload("res://tests/ui/input_guard.gd")
 const EAST := "eastern_christianity"
 const WEST := "western_christianity"
 const COPTS := "coptic_christianity"
@@ -56,7 +57,7 @@ func _select(shell: MainShell, province_id: String) -> DefenseActions:
 func _wait_out_the_guard() -> void:
 	await get_tree().create_timer(ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC / 1000.0 + 0.1).timeout
 
-# frames: w czasie blokady jedna klatka, żeby seria kliknięć zmieściła się w niej także przy niskim FPS.
+# frames = 0: bez klatek, żeby test zdążył przytrzymać blokadę, zanim minie.
 func _click_at(viewport: Viewport, position: Vector2, frames: int = 4) -> void:
 	var motion := InputEventMouseMotion.new()
 	motion.position = position
@@ -70,13 +71,16 @@ func _click_at(viewport: Viewport, position: Vector2, frames: int = 4) -> void:
 	for i in range(frames):
 		await get_tree().process_frame
 
-func _key(viewport: Viewport, keycode: Key) -> void:
+func _push_key(viewport: Viewport, keycode: Key) -> void:
 	for down in [true, false]:
 		var event := InputEventKey.new()
 		event.keycode = keycode
 		event.physical_keycode = keycode
 		event.pressed = down
 		viewport.push_input(event, true)
+
+func _key(viewport: Viewport, keycode: Key) -> void:
+	_push_key(viewport, keycode)
 	await _settle()
 
 func _center(control: Control) -> Vector2:
@@ -225,8 +229,9 @@ func test_reaction_waits_after_the_panel_opens() -> void:
 			.get_node("%ClickArea").get_global_rect()
 	var defense: DefenseActions = _detail(shell).get_node("%Defense")
 	var position := area.get_center()
-	# Dwie klatki na układ panelu, potem po jednej: całość musi się zmieścić w blokadzie.
-	await _click_at(shell.get_viewport(), position, 2)
+	await _click_at(shell.get_viewport(), position, 0)
+	InputGuard.prolong(defense)
+	await _settle()
 	# Punkt mapy, który po otwarciu panelu przykryła płatna reakcja.
 	for button_name: String in ["%SuppressButton", "%DialogButton"]:
 		var overlap := area.intersection(defense.get_node(button_name).get_global_rect())
@@ -236,13 +241,13 @@ func test_reaction_waits_after_the_panel_opens() -> void:
 	assert_true(["%SuppressButton", "%DialogButton"].any(
 		func(n: String) -> bool: return defense.get_node(n).get_global_rect().has_point(position)),
 		"test ma sens tylko, gdy pod kursorem jest płatna reakcja")
-	await _click_at(shell.get_viewport(), position, 1)
+	await _click_at(shell.get_viewport(), position)
 	assert_eq(state.get_player_religion().prestige, 100)
 	assert_eq(province.last_reaction_turn, Province.new().last_reaction_turn)
 	# Darmowe Ignoruj też czeka: dwuklik nie może zgasić ostrzeżenia.
 	defense.get_node("%IgnoreButton").emit_signal("pressed")
 	assert_eq(province.ignored_threats.size(), 0)
-	await _wait_out_the_guard()
+	InputGuard.expire(defense)
 	await _click_at(shell.get_viewport(), position)
 	assert_eq(province.last_reaction_turn, state.current_turn, "blokada mija")
 
@@ -259,21 +264,23 @@ func test_double_click_after_a_reaction_hits_nothing() -> void:
 		var defense := await _select(shell, "karthago")
 		await _wait_out_the_guard()
 		var position := _center(defense.get_node(row[0]))
-		await _click_at(shell.get_viewport(), position, 1)
+		await _click_at(shell.get_viewport(), position, 0)
+		InputGuard.hold(shell)
+		await _settle()
 		assert_eq(state.get_player_religion().prestige, row[2], row[0])
 		assert_eq(province.ignored_threats.size(), row[3], row[0])
-		await _click_at(shell.get_viewport(), position, 1)
+		await _click_at(shell.get_viewport(), position)
 		# Niezależnie od układu: także w przycisk, który mógłby wylądować pod kursorem.
 		for button_name: String in ["%SuppressButton", "%DialogButton", "%IgnoreButton"]:
 			var button: Button = defense.get_node(button_name)
 			if button.is_visible_in_tree():
-				await _click_at(shell.get_viewport(), _center(button), 1)
-		await _click_at(shell.get_viewport(), _center(shell.get_node("%TabBar").get_node("%WorldButton")), 1)
+				await _click_at(shell.get_viewport(), _center(button))
+		await _click_at(shell.get_viewport(), _center(shell.get_node("%TabBar").get_node("%WorldButton")))
 		assert_eq(state.get_player_religion().prestige, row[2], row[0])
 		assert_eq(province.ignored_threats.size(), row[3], row[0])
 		assert_eq(shell.get_node("%TabBar").current_tab, "map", row[0])
 		assert_eq(state.current_turn, 1, row[0])
-		await get_tree().create_timer(MainShell.DECISION_CLOSE_GUARD_SEC + 0.1).timeout
+		await InputGuard.wait_out(shell)
 		await _click_at(shell.get_viewport(), _center(shell.get_node("%TabBar").get_node("%WorldButton")))
 		assert_eq(shell.get_node("%TabBar").current_tab, "world", "blokada mija")
 
@@ -286,7 +293,9 @@ func test_double_enter_after_a_reaction_does_nothing_more() -> void:
 		var defense := await _select(shell, "karthago")
 		await _wait_out_the_guard()
 		defense.get_node(row[0]).grab_focus()
-		await _key(shell.get_viewport(), KEY_ENTER)
+		_push_key(shell.get_viewport(), KEY_ENTER)
+		InputGuard.hold(shell)
+		await _settle()
 		assert_eq(state.get_player_religion().prestige, row[2], row[0])
 		assert_null(shell.get_viewport().gui_get_focus_owner(), row[0])
 		# W czasie blokady żaden przycisk reakcji nie przyjmie fokusu.
diff --git a/tests/ui/test_idea_inbox.gd b/tests/ui/test_idea_inbox.gd
index 5bda1a2..20f358a 100644
--- a/tests/ui/test_idea_inbox.gd
+++ b/tests/ui/test_idea_inbox.gd
@@ -3,6 +3,7 @@ extends GutTest
 const FaithTabScene := preload("res://scenes/ui/faith/FaithTab.tscn")
 const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
 const GameStateScript := preload("res://scripts/engine/GameState.gd")
+const InputGuard := preload("res://tests/ui/input_guard.gd")
 const ISLAM := "islam"
 const WEST := "western_christianity"
 
@@ -225,6 +226,6 @@ func test_shell_blocks_clicks_after_a_decision_and_fits_the_window() -> void:
 	assert_true(Rect2(shell.global_position, Vector2(1280, 720)).encloses(end_turn.get_global_rect()))
 	_press(_cards(tab)[0], "%AcceptButton")
 	assert_not_null(shell._click_blocker, "drugie kliknięcie nie trafi w następną kartę")
-	await get_tree().create_timer(MainShell.DECISION_CLOSE_GUARD_SEC + 0.2).timeout
+	await InputGuard.wait_out(shell)
 	assert_null(shell._click_blocker)
 	assert_eq(_cards(tab).size(), 2)
diff --git a/tests/ui/test_main_shell_game_over.gd b/tests/ui/test_main_shell_game_over.gd
index 0bb7f3e..0621267 100644
--- a/tests/ui/test_main_shell_game_over.gd
+++ b/tests/ui/test_main_shell_game_over.gd
@@ -2,6 +2,7 @@ extends GutTest
 
 const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
 const GameStateScript := preload("res://scripts/engine/GameState.gd")
+const InputGuard := preload("res://tests/ui/input_guard.gd")
 
 func _make_state() -> Node:
 	var gs: Node = GameStateScript.new()
@@ -110,13 +111,17 @@ func _settle() -> void:
 	for i in range(4):
 		await get_tree().process_frame
 
-func _key(viewport: Viewport, keycode: Key) -> void:
+# Bez klatek, żeby test zdążył przytrzymać blokadę, zanim minie.
+func _push_key(viewport: Viewport, keycode: Key) -> void:
 	for down in [true, false]:
 		var event := InputEventKey.new()
 		event.keycode = keycode
 		event.physical_keycode = keycode
 		event.pressed = down
 		viewport.push_input(event, true)
+
+func _key(viewport: Viewport, keycode: Key) -> void:
+	_push_key(viewport, keycode)
 	await get_tree().process_frame
 
 func _end_turn_button(shell: MainShell) -> Button:
@@ -172,14 +177,16 @@ func test_second_enter_after_end_turn_does_not_answer_the_defeat_dialog():
 	var shell := await _viewport_shell(gs)
 	var viewport := shell.get_viewport()
 	_end_turn_button(shell).grab_focus()
-	await _key(viewport, KEY_ENTER)
+	_push_key(viewport, KEY_ENTER)
+	InputGuard.hold(shell)
+	await get_tree().process_frame
 	assert_eq(gs.current_turn, 2)
 	assert_eq(shell.get_active_game_over_dialog_count(), 1, "tura kończy się klęską")
 	await _key(viewport, KEY_ENTER)
 	await _key(viewport, KEY_SPACE)
 	assert_eq(shell.get_active_game_over_dialog_count(), 1)
 	assert_eq(gs.current_turn, 2)
-	await get_tree().create_timer(MainShell.DECISION_CLOSE_GUARD_SEC + 0.1).timeout
+	await InputGuard.wait_out(shell)
 	assert_eq(viewport.gui_get_focus_owner(), _dialog_button(shell, "CloseButton"))
 
 func test_outcome_dialog_replaces_the_defeat_dialog():
diff --git a/tests/ui/test_province_war_actions.gd b/tests/ui/test_province_war_actions.gd
index 9bcca2d..8d7c438 100644
--- a/tests/ui/test_province_war_actions.gd
+++ b/tests/ui/test_province_war_actions.gd
@@ -2,6 +2,7 @@ extends GutTest
 
 const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
 const GameStateScript := preload("res://scripts/engine/GameState.gd")
+const InputGuard := preload("res://tests/ui/input_guard.gd")
 
 func _state(player_id: String = "slavic_paganism") -> Node:
 	var gs: Node = GameStateScript.new()
@@ -55,7 +56,8 @@ func _viewport_shell(state: Node, height: int = 720) -> MainShell:
 	await _settle()
 	return shell
 
-func _click_at(viewport: Viewport, position: Vector2) -> void:
+# Bez klatek, żeby test zdążył przytrzymać blokadę, zanim minie.
+func _push_click(viewport: Viewport, position: Vector2) -> void:
 	var motion := InputEventMouseMotion.new()
 	motion.position = position
 	viewport.push_input(motion, true)
@@ -65,6 +67,9 @@ func _click_at(viewport: Viewport, position: Vector2) -> void:
 		event.button_index = MOUSE_BUTTON_LEFT
 		event.pressed = down
 		viewport.push_input(event, true)
+
+func _click_at(viewport: Viewport, position: Vector2) -> void:
+	_push_click(viewport, position)
 	await _settle()
 
 func _center(control: Control) -> Vector2:
@@ -76,7 +81,9 @@ const SCROLLED_HEIGHT := 540
 func _double_click_in_picker(actions: ProvinceActions, target: Button, expect_button_underneath: bool) -> void:
 	# Dolna część przycisku: gracz nie celuje w środek.
 	var position := target.get_global_transform() * (target.size * Vector2(0.5, 0.75))
-	await _click_at(actions.get_viewport(), position)
+	_push_click(actions.get_viewport(), position)
+	InputGuard.prolong(actions)
+	await _settle()
 	assert_false(actions.get_node("%CBPicker").visible, "pierwsze kliknięcie zamyka listę")
 	var mission: Button = actions.get_node("%MissionButton")
 	var diplomacy: Button = actions.get_node("%DiplomacyButton")
@@ -117,7 +124,7 @@ func test_double_click_on_cancel_does_not_hit_the_button_underneath() -> void:
 	# Po „Anuluj” pod kursorem ląduje opis kaznodziejów, nie przycisk (żadna wysokość okna tego nie zmienia).
 	await _double_click_in_picker(actions, actions.get_node("%CBPicker").get_node("%CancelButton"), false)
 	assert_eq(state.missionary_missions.size(), 0)
-	await get_tree().create_timer(0.5).timeout
+	InputGuard.expire(actions)
 	await _press(actions, "MissionButton")
 	assert_eq(state.missionary_missions.size(), 2, "blokada po zamknięciu listy mija")
 
@@ -434,7 +441,9 @@ func test_double_click_on_preach_does_not_hit_another_button() -> void:
 		assert_false(actions.get_node("%MissionButton").disabled)
 		var position := _center(actions.get_node("%PreachButton"))
 		watch_signals(actions)
-		await _click_at(actions.get_viewport(), position)
+		_push_click(actions.get_viewport(), position)
+		InputGuard.prolong(actions)
+		await _settle()
 		assert_signal_emitted(actions, "preachers_sent")
 		await _click_at(actions.get_viewport(), position)
 		assert_eq(state.preacher_missions.size(), 1, "tura %d" % turn)
@@ -446,3 +455,24 @@ func test_double_click_on_preach_does_not_hit_another_button() -> void:
 		assert_false(actions.get_node("%CBPicker").visible, "tura %d" % turn)
 		actions.get_node("%DiplomacyButton").emit_signal("pressed")
 		assert_signal_not_emitted(actions, "navigate_to_diplomacy")
+
+# Sygnał odświeża całą powłokę. Test udaje, że trwało to dłużej niż blokada: musi zostać ustawiona jeszcze raz, po nim.
+func _outlast_guard(actions: ProvinceActions, during_refresh: Array[int]) -> void:
+	during_refresh.append(actions._guard_until_msec)
+	actions._guard_until_msec = 0
+
+func test_the_guard_covers_the_refresh_and_starts_again_after_it() -> void:
+	for signal_name: String in ["war_declared", "preachers_sent"]:
+		var state := _state()
+		state.get_player_religion().prestige = 1000
+		var actions := await _select(await _shell(state), "tracja")
+		var during_refresh: Array[int] = []
+		if signal_name == "war_declared":
+			actions.war_declared.connect(func(_id: String, _cb: String) -> void: _outlast_guard(actions, during_refresh))
+			actions._on_cb_chosen(WarManager.BORDER_DISPUTE_CB, "eastern_christianity")
+		else:
+			actions.preachers_sent.connect(func(_id: String) -> void: _outlast_guard(actions, during_refresh))
+			actions.get_node("%PreachButton").emit_signal("pressed")
+		assert_eq(during_refresh.size(), 1, signal_name)
+		assert_gt(during_refresh.max(), 0, signal_name + ": blokada działa już w trakcie odświeżania")
+		assert_gt(actions._guard_until_msec, 0, signal_name + ": blokada liczy się od końca odświeżenia")
diff --git a/tests/ui/test_turn_summary.gd b/tests/ui/test_turn_summary.gd
index 95ce1c4..eb1b2f9 100644
--- a/tests/ui/test_turn_summary.gd
+++ b/tests/ui/test_turn_summary.gd
@@ -2,6 +2,7 @@ extends GutTest
 
 const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
 const GameStateScript := preload("res://scripts/engine/GameState.gd")
+const InputGuard := preload("res://tests/ui/input_guard.gd")
 const EAST := "eastern_christianity"
 const WEST := "western_christianity"
 const SLAVS := "slavic_paganism"
@@ -60,9 +61,6 @@ func _end_turn(shell: MainShell) -> void:
 	_end_turn_button(shell).emit_signal("pressed")
 	await _settle()
 
-func _wait_out_the_guard() -> void:
-	await get_tree().create_timer(MainShell.DECISION_CLOSE_GUARD_SEC + 0.1).timeout
-
 # Bez await: dwa wywołania pod rząd mieszczą się w blokadzie przy dowolnym FPS.
 func _click(viewport: Viewport, position: Vector2) -> void:
 	var motion := InputEventMouseMotion.new()
@@ -83,13 +81,6 @@ func _key(viewport: Viewport, keycode: Key) -> void:
 		event.pressed = down
 		viewport.push_input(event, true)
 
-# Układ okienka wymaga klatek; na ten czas blokada stoi, żeby nie minęła przy niskim FPS.
-func _settle_under_the_guard(shell: MainShell) -> void:
-	var timer: Timer = shell._click_blocker.get_child(0)
-	timer.paused = true
-	await _settle()
-	timer.paused = false
-
 func _close_button(shell: MainShell) -> Button:
 	return shell._summary_dialog.get_node("%CloseButton")
 
@@ -266,7 +257,7 @@ func test_second_enter_does_not_close_the_summary_or_end_the_turn() -> void:
 	_key(viewport, KEY_ENTER)
 	_key(viewport, KEY_SPACE)
 	assert_not_null(shell._summary_dialog)
-	await _wait_out_the_guard()
+	await InputGuard.wait_out(shell)
 	assert_eq(viewport.gui_get_focus_owner(), _close_button(shell))
 	_key(viewport, KEY_ENTER)
 	assert_null(shell._summary_dialog)
@@ -288,7 +279,7 @@ func test_double_click_on_a_quiet_turn_ends_one_turn() -> void:
 	_click(shell.get_viewport(), position)
 	_click(shell.get_viewport(), position)
 	assert_eq(state.current_turn, 2)
-	await _wait_out_the_guard()
+	await InputGuard.wait_out(shell)
 	_click(shell.get_viewport(), position)
 	assert_eq(state.current_turn, 3, "blokada mija")
 
@@ -301,7 +292,7 @@ func test_double_enter_on_a_quiet_turn_ends_one_turn() -> void:
 	_key(viewport, KEY_ENTER)
 	_key(viewport, KEY_ENTER)
 	assert_eq(state.current_turn, 2)
-	await _wait_out_the_guard()
+	await InputGuard.wait_out(shell)
 	assert_eq(viewport.gui_get_focus_owner(), _end_turn_button(shell))
 	_key(viewport, KEY_ENTER)
 	assert_eq(state.current_turn, 3)
@@ -316,15 +307,15 @@ func test_focus_returns_to_end_turn_after_the_last_dialog() -> void:
 		_key(viewport, KEY_ENTER)
 		if with_decision:
 			assert_not_null(shell._war_dialog)
-			await _wait_out_the_guard()
+			await InputGuard.wait_out(shell)
 			_key(viewport, KEY_ENTER)
 			assert_null(shell._war_dialog)
 		assert_not_null(shell._summary_dialog)
-		await _wait_out_the_guard()
+		await InputGuard.wait_out(shell)
 		assert_eq(viewport.gui_get_focus_owner(), _close_button(shell))
 		_key(viewport, KEY_ENTER)
 		assert_null(shell._summary_dialog)
-		await _wait_out_the_guard()
+		await InputGuard.wait_out(shell)
 		assert_eq(viewport.gui_get_focus_owner(), _end_turn_button(shell), "decyzja: %s" % with_decision)
 
 func test_long_summary_scrolls_with_the_keyboard() -> void:
@@ -334,7 +325,7 @@ func test_long_summary_scrolls_with_the_keyboard() -> void:
 	for i in range(30):
 		state.record_event("war_declared", SLAVS, EAST)
 	shell._on_turn_ended()
-	await _wait_out_the_guard()
+	await InputGuard.wait_out(shell)
 	await _settle()
 	var scroll: ScrollContainer = shell._summary_dialog.get_node("Center/Panel/Box/Scroll")
 	assert_eq(viewport.gui_get_focus_owner(), _close_button(shell), "domyślnie Dalej")
@@ -366,15 +357,16 @@ func test_double_click_on_a_war_decision_does_not_close_the_summary() -> void:
 	var state := _offer_due()
 	var shell := await _shell(state)
 	await _end_turn(shell)
-	await _wait_out_the_guard()
+	await InputGuard.wait_out(shell)
 	var option: Button = shell._war_dialog.get_node("%OptionsBox").get_child(1)
 	_click(shell.get_viewport(), option.get_global_rect().get_center())
 	assert_not_null(shell._summary_dialog)
-	await _settle_under_the_guard(shell)
+	InputGuard.hold(shell)
+	await _settle()
 	_click(shell.get_viewport(), _close_button(shell).get_global_rect().get_center())
 	_key(shell.get_viewport(), KEY_ENTER)
 	assert_not_null(shell._summary_dialog)
-	await _wait_out_the_guard()
+	await InputGuard.wait_out(shell)
 	_click(shell.get_viewport(), _close_button(shell).get_global_rect().get_center())
 	assert_null(shell._summary_dialog, "blokada mija")
 
@@ -383,7 +375,7 @@ func test_double_click_on_close_does_not_hit_what_is_underneath() -> void:
 	var shell := await _shell(state)
 	shell.set_current_tab("map")
 	await _end_turn(shell)
-	await _wait_out_the_guard()
+	await InputGuard.wait_out(shell)
 	_click(shell.get_viewport(), _close_button(shell).get_global_rect().get_center())
 	assert_null(shell._summary_dialog)
 	var world_tab: Button = shell.get_node("%TabBar").get_node("%WorldButton")
@@ -391,7 +383,7 @@ func test_double_click_on_close_does_not_hit_what_is_underneath() -> void:
 	_click(shell.get_viewport(), _end_turn_button(shell).get_global_rect().get_center())
 	assert_eq(shell.get_node("%TabBar").current_tab, "map")
 	assert_eq(state.current_turn, 2)
-	await _wait_out_the_guard()
+	await InputGuard.wait_out(shell)
 	_click(shell.get_viewport(), world_tab.get_global_rect().get_center())
 	assert_eq(shell.get_node("%TabBar").current_tab, "world", "blokada mija")
 
diff --git a/tests/ui/test_war_decision_dialog.gd b/tests/ui/test_war_decision_dialog.gd
index af8c47f..1dcd2b7 100644
--- a/tests/ui/test_war_decision_dialog.gd
+++ b/tests/ui/test_war_decision_dialog.gd
@@ -2,6 +2,7 @@ extends GutTest
 
 const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
 const GameStateScript := preload("res://scripts/engine/GameState.gd")
+const InputGuard := preload("res://tests/ui/input_guard.gd")
 
 func _state(player_id: String) -> Node:
 	var gs: Node = GameStateScript.new()
@@ -177,7 +178,8 @@ func _viewport_shell(state: Node) -> MainShell:
 	await _settle()
 	return shell
 
-func _click_at(viewport: Viewport, position: Vector2) -> void:
+# Bez klatek, żeby test zdążył przytrzymać blokadę, zanim minie.
+func _push_click(viewport: Viewport, position: Vector2) -> void:
 	var motion := InputEventMouseMotion.new()
 	motion.position = position
 	viewport.push_input(motion, true)
@@ -187,6 +189,9 @@ func _click_at(viewport: Viewport, position: Vector2) -> void:
 		event.button_index = MOUSE_BUTTON_LEFT
 		event.pressed = down
 		viewport.push_input(event, true)
+
+func _click_at(viewport: Viewport, position: Vector2) -> void:
+	_push_click(viewport, position)
 	await _settle()
 
 func test_double_click_does_not_answer_the_next_decision() -> void:
@@ -196,13 +201,15 @@ func test_double_click_does_not_answer_the_next_decision() -> void:
 	var shell := await _viewport_shell(state)
 	var before: float = state.get_player_religion().get_axis("A")
 	var position := _option(shell, 1).get_global_rect().get_center()
-	await _click_at(shell.get_viewport(), position)
+	_push_click(shell.get_viewport(), position)
+	InputGuard.hold(shell)
+	await _settle()
 	assert_eq(state.pending_defeat_events.size(), 1, "pierwsze kliknięcie rozstrzyga pierwszą klęskę")
 	assert_true(_option(shell, 1).get_global_rect().has_point(position), "ten sam przycisk w następnym okienku")
 	await _click_at(shell.get_viewport(), position)
 	assert_eq(state.pending_defeat_events.size(), 1)
 	assert_eq(state.get_player_religion().get_axis("A"), before - 8.0)
-	await get_tree().create_timer(MainShell.DECISION_CLOSE_GUARD_SEC + 0.1).timeout
+	await InputGuard.wait_out(shell)
 	await _click_at(shell.get_viewport(), position)
 	assert_eq(state.pending_defeat_events.size(), 0, "blokada mija")
 
@@ -220,15 +227,17 @@ func test_double_click_does_not_hit_the_map_underneath() -> void:
 				position = overlap.get_center()
 	assert_ne(position, Vector2.INF, "test ma sens tylko, gdy pod opcją leży prowincja")
 	watch_signals(map_view)
-	await _click_at(shell.get_viewport(), position)
+	_push_click(shell.get_viewport(), position)
+	InputGuard.hold(shell)
+	await _settle()
 	assert_null(shell._war_dialog)
 	await _click_at(shell.get_viewport(), position)
 	assert_signal_not_emitted(map_view, "province_selected")
-	await get_tree().create_timer(MainShell.DECISION_CLOSE_GUARD_SEC + 0.1).timeout
+	await InputGuard.wait_out(shell)
 	await _click_at(shell.get_viewport(), position)
 	assert_signal_emitted(map_view, "province_selected")
 
-func _key(viewport: Viewport, keycode: Key, shift: bool = false) -> void:
+func _push_key(viewport: Viewport, keycode: Key, shift: bool = false) -> void:
 	for down in [true, false]:
 		var event := InputEventKey.new()
 		event.keycode = keycode
@@ -236,6 +245,9 @@ func _key(viewport: Viewport, keycode: Key, shift: bool = false) -> void:
 		event.shift_pressed = shift
 		event.pressed = down
 		viewport.push_input(event, true)
+
+func _key(viewport: Viewport, keycode: Key, shift: bool = false) -> void:
+	_push_key(viewport, keycode, shift)
 	await get_tree().process_frame
 
 func _focusable_behind(shell: MainShell) -> Array[String]:
@@ -287,13 +299,14 @@ func test_keys_do_nothing_right_after_a_decision() -> void:
 	_defeat(state)
 	var shell := await _viewport_shell(state)
 	var viewport := shell.get_viewport()
-	await _key(viewport, KEY_ENTER)
+	_push_key(viewport, KEY_ENTER)
+	InputGuard.hold(shell)
 	assert_eq(state.pending_defeat_events.size(), 1)
 	for keycode: Key in [KEY_ENTER, KEY_SPACE, KEY_TAB, KEY_ENTER, KEY_DOWN, KEY_SPACE]:
 		await _key(viewport, keycode)
 	assert_eq(state.pending_defeat_events.size(), 1, "następne okienko nie przyjmuje klawiszy od razu")
 	assert_null(viewport.gui_get_focus_owner())
-	await get_tree().create_timer(MainShell.DECISION_CLOSE_GUARD_SEC + 0.1).timeout
+	await InputGuard.wait_out(shell)
 	assert_eq(viewport.gui_get_focus_owner(), _option(shell, 0))
 	await _key(viewport, KEY_ENTER)
 	assert_eq(state.pending_defeat_events.size(), 0)
@@ -303,13 +316,15 @@ func test_end_turn_takes_keys_again_after_the_last_decision() -> void:
 	_defeat(state)
 	var shell := await _viewport_shell(state)
 	var viewport := shell.get_viewport()
-	await _key(viewport, KEY_ENTER)
+	_push_key(viewport, KEY_ENTER)
+	InputGuard.hold(shell)
+	await get_tree().process_frame
 	assert_eq(_focusable_behind(shell), [] as Array[String], "blokada po decyzji")
 	for keycode: Key in [KEY_TAB, KEY_ENTER, KEY_SPACE]:
 		await _key(viewport, keycode)
 	assert_null(viewport.gui_get_focus_owner())
 	assert_eq(state.current_turn, 1)
-	await get_tree().create_timer(MainShell.DECISION_CLOSE_GUARD_SEC + 0.1).timeout
+	await InputGuard.wait_out(shell)
 	var end_turn: Button = shell.get_node("%Header").get_node("%EndTurnButton")
 	end_turn.grab_focus()
 	await _key(viewport, KEY_ENTER)
@@ -329,14 +344,16 @@ func test_second_enter_after_end_turn_does_not_accept_the_offer() -> void:
 	var viewport := shell.get_viewport()
 	var end_turn: Button = shell.get_node("%Header").get_node("%EndTurnButton")
 	end_turn.grab_focus()
-	await _key(viewport, KEY_ENTER)
+	_push_key(viewport, KEY_ENTER)
+	InputGuard.hold(shell)
+	await get_tree().process_frame
 	assert_eq(state.current_turn, 2)
 	assert_not_null(shell._war_dialog, "tura kończy się propozycją")
 	await _key(viewport, KEY_ENTER)
 	await _key(viewport, KEY_SPACE)
 	assert_eq(state.pending_peace_offers.size(), 1)
 	assert_eq(state.province_graph.get_province("tracja").owner, "eastern_christianity")
-	await get_tree().create_timer(MainShell.DECISION_CLOSE_GUARD_SEC + 0.1).timeout
+	await InputGuard.wait_out(shell)
 	assert_eq(viewport.gui_get_focus_owner(), _option(shell, 0))
 
 # Po przyjęciu pierwszej propozycji druga żąda już cudzej prowincji.
```

- [ ] **Step 2: FAIL.** `godot --headless --path . --import`, potem pliki z listy wyżej. Oczekiwane: nie przechodzi tylko `test_the_guard_covers_the_refresh_and_starts_again_after_it` (po jednej asercji „blokada liczy się od końca odświeżenia” dla wojny i kaznodziejów). Pozostałe zmiany przechodzą, bo dotyczą samych testów.
- [ ] **Step 3: kod**

```diff
diff --git a/scripts/ui/map/ProvinceActions.gd b/scripts/ui/map/ProvinceActions.gd
index 2c4bc3c..3ad023a 100644
--- a/scripts/ui/map/ProvinceActions.gd
+++ b/scripts/ui/map/ProvinceActions.gd
@@ -243,6 +243,7 @@ func _on_attack_pressed() -> void:
 		emit_signal("province_attacked", province_id)
 	refresh()
 
+# Przed sygnałem, bo blokada ma działać już podczas odświeżania, i po nim, bo dopiero wtedy są nowe przyciski.
 func _guard_next_click() -> void:
 	_guard_until_msec = Time.get_ticks_msec() + LAYOUT_SHIFT_GUARD_MSEC
 
@@ -252,11 +253,12 @@ func _is_guarded() -> bool:
 func _on_cb_chosen(cb: String, defender_id: String) -> void:
 	_guard_next_click()
 	_execute_war(defender_id, cb)
+	_guard_next_click()
 
 func _on_cb_cancelled() -> void:
-	_guard_next_click()
 	if state != null and province_id != "":
 		refresh()
+	_guard_next_click()
 
 func _execute_war(defender_id: String, cb: String) -> void:
 	var wm := WarManager.new()
@@ -281,6 +283,7 @@ func _on_preach_pressed() -> void:
 		_guard_next_click()
 		emit_signal("preachers_sent", province_id)
 		refresh()
+		_guard_next_click()
 
 func _on_diplomacy_pressed() -> void:
 	if _is_guarded():
```

- [ ] **Step 4:** `TEST` — PASS, 86 / 1313.
- [ ] **Step 5: wolny komputer.** Te same sześć plików z `--max-fps 8`, po jednym: `godot --headless --max-fps 8 --path . -s res://addons/gut/gut_cmdln.gd -gtest=res://tests/ui/PLIK.gd -gexit`. Oczekiwane: PASS każdego. Na kodzie sprzed zadania nie przechodzi tak kilka testów w czterech plikach (które dokładnie, zależy od przebiegu). Prototyp: po zadaniu wszystkie przechodzą przy 8 i przy 4 klatkach na sekundę.
- [ ] **Step 6: commit.** `git add tests/ui/input_guard.gd tests/ui/input_guard.gd.uid tests/ui/test_province_war_actions.gd tests/ui/test_defense_actions.gd tests/ui/test_war_decision_dialog.gd tests/ui/test_main_shell_game_over.gd tests/ui/test_turn_summary.gd tests/ui/test_idea_inbox.gd scripts/ui/map/ProvinceActions.gd`, commit `fix: testy podwójnego kliknięcia nie zależą od szybkości komputera (spec 23)`.

## Chunk 2: uderzenia obu stron

### Task 2: każda strona ma własne uderzenie

**Files:** Create `tests/engine/test_counterattack.gd`; Modify `scripts/engine/War.gd`, `WarManager.gd`, `TurnManager.gd`, `AIManager.gd`, `scripts/ui/map/ProvinceActions.gd`, `scripts/ui/world/ConflictSection.gd`; Test `tests/engine/test_war_attack.gd`, `test_war_manager.gd`, `test_war_outcome.gd`, `test_war_reachability.gd`, `test_ai_manager.gd`, `test_turn_manager.gd`, `tests/ui/test_province_war_actions.gd`

Silnik pozwala uderzać obu stronom, ale NPC i UI na razie używają tylko napastnika, więc gra zachowuje się jak dotąd. `resting_until` trzyma pierwszą turę, w której wolno uderzyć: wygrana w T daje T+2, tak samo jak dawne `OCCUPYING`. Zmiana w `ProvinceActions` i `ConflictSection` to tylko nowe pola.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/engine/test_ai_manager.gd b/tests/engine/test_ai_manager.gd
index 66a9798..cb3e3da 100644
--- a/tests/engine/test_ai_manager.gd
+++ b/tests/engine/test_ai_manager.gd
@@ -173,7 +173,7 @@ func test_should_attack_in_war_returns_false_when_not_battling() -> void:
 	var gs := _make_state()
 	var rel: Religion = gs.get_religion("slavic_paganism")
 	var ai := AIManagerScript.new()
-	for non_battling: String in ["MOBILIZING", "OCCUPYING", "ENDED"]:
+	for non_battling: String in ["MOBILIZING", "ENDED"]:
 		var war := _make_war("slavic_paganism", "eastern_christianity", non_battling)
 		assert_false(ai.should_attack_in_war(rel, war), "state %s → false" % non_battling)
 
@@ -191,24 +191,24 @@ func test_choose_attack_target_picks_only_bordering_province() -> void:
 	# Tracja jest jedyną prowincją Eastern sąsiadującą ze Słowianami (panonia).
 	var gs := _make_state()
 	var ai := AIManagerScript.new(_seeded_rng(42))
-	assert_eq(ai.choose_attack_target(_make_war("slavic_paganism", "eastern_christianity"), gs), "tracja")
+	assert_eq(ai.choose_attack_target(_make_war("slavic_paganism", "eastern_christianity"), "slavic_paganism", gs), "tracja")
 
 func test_choose_attack_target_empty_when_no_border() -> void:
 	var gs := _make_state()
 	var ai := AIManagerScript.new(_seeded_rng(42))
-	assert_eq(ai.choose_attack_target(_make_war("slavic_paganism", "islam"), gs), "")
+	assert_eq(ai.choose_attack_target(_make_war("slavic_paganism", "islam"), "slavic_paganism", gs), "")
 
 func test_choose_attack_target_empty_when_defender_has_no_provinces() -> void:
 	var gs := _make_state()
 	gs.province_graph.get_province("mezopotamia").owner = ""
 	var ai := AIManagerScript.new(_seeded_rng(42))
-	assert_eq(ai.choose_attack_target(_make_war("zoroastrianism", "islam"), gs), "")
+	assert_eq(ai.choose_attack_target(_make_war("zoroastrianism", "islam"), "zoroastrianism", gs), "")
 
 func test_choose_attack_target_skips_occupied_province() -> void:
 	var gs := _make_state()
 	var war := _make_war("slavic_paganism", "eastern_christianity")
 	war.contested_provinces = ["tracja"]
-	assert_eq(AIManagerScript.new(_seeded_rng(42)).choose_attack_target(war, gs), "")
+	assert_eq(AIManagerScript.new(_seeded_rng(42)).choose_attack_target(war, "slavic_paganism", gs), "")
 
 # === Plan 20: stałe + should_declare_war ===
 
diff --git a/tests/engine/test_counterattack.gd b/tests/engine/test_counterattack.gd
new file mode 100644
index 0000000..3892fa1
--- /dev/null
+++ b/tests/engine/test_counterattack.gd
@@ -0,0 +1,184 @@
+extends GutTest
+
+# Spec 23 etap 7a: w wojnie uderzają obie strony, według tych samych reguł.
+const GameStateScript := preload("res://scripts/engine/GameState.gd")
+const SLAVS := "slavic_paganism"
+const EAST := "eastern_christianity"
+
+var wm := WarManager.new()
+
+func _state(player_id: String = SLAVS) -> Node:
+	var gs: Node = GameStateScript.new()
+	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
+	gs.initialize(player_id, ReligionLoader.with_provinces(
+		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
+	autofree(gs)
+	return gs
+
+# Słowianie napadli na Bizancjum; graniczą przez Trację (Bizancjum) i Panonię (Słowianie).
+func _war(gs: Node, attacker_id: String = SLAVS, defender_id: String = EAST) -> War:
+	var war := War.new()
+	war.attacker_id = attacker_id
+	war.defender_id = defender_id
+	war.state = "BATTLING"
+	gs.active_wars.append(war)
+	return war
+
+# Uderzenie o znanym wyniku: na czas bitwy jedna ze stron ma przygniatającą przewagę.
+func _strike(war: War, striker_id: String, province_id: String, gs: Node, wins: bool = true) -> Dictionary:
+	var strong: Religion = gs.get_religion(striker_id if wins else war.other_side(striker_id))
+	var prestige := strong.prestige
+	strong.prestige = 100000000
+	var rng := RandomNumberGenerator.new()
+	rng.seed = 1
+	var result := wm.attack_province(war, striker_id, province_id, gs, rng)
+	strong.prestige = prestige
+	return result
+
+func _rest(gs: Node) -> void:
+	for i in WarManager.OCCUPATION_TURNS:
+		gs.advance_turn()
+
+func test_the_defender_strikes_across_the_border() -> void:
+	var gs := _state()
+	var war := _war(gs)
+	assert_eq(wm.attackable_provinces(war, EAST, gs), ["panonia"] as Array[String])
+	assert_eq(wm.attack_block_reason(war, EAST, "kijow", gs), "not_adjacent")
+	assert_eq(wm.attack_block_reason(war, EAST, "tracja", gs), "invalid_target", "własna, ale nie okupowana")
+	assert_true(_strike(war, EAST, "panonia", gs)["victory"])
+	assert_eq(gs.province_graph.get_province("panonia").owner, SLAVS, "okupacja nie zmienia właściciela")
+	assert_eq(wm.occupier_id(war, gs), EAST)
+	assert_eq(wm.occupied_provinces(war, gs), ["panonia"] as Array[String])
+
+func test_a_religion_outside_the_war_cannot_strike() -> void:
+	var gs := _state()
+	assert_eq(wm.attack_block_reason(_war(gs), "islam", "tracja", gs), "invalid_target")
+
+func test_each_side_has_its_own_strike_in_a_turn() -> void:
+	var gs := _state()
+	var war := _war(gs)
+	assert_eq(_strike(war, SLAVS, "tracja", gs, false)["error"], "")
+	assert_eq(wm.attack_block_reason(war, SLAVS, "tracja", gs), "used")
+	assert_eq(_strike(war, EAST, "panonia", gs, false)["error"], "")
+	assert_eq(wm.attack_block_reason(war, EAST, "panonia", gs), "used")
+	gs.advance_turn()
+	assert_eq(wm.attack_block_reason(war, SLAVS, "tracja", gs), "")
+	assert_eq(wm.attack_block_reason(war, EAST, "panonia", gs), "")
+
+func test_battles_are_counted_for_the_side_that_won_them() -> void:
+	var gs := _state()
+	var war := _war(gs)
+	_strike(war, SLAVS, "tracja", gs, false)
+	_strike(war, EAST, "panonia", gs, false)
+	assert_eq([war.battles_won, war.battles_lost], [1, 1], "odparcie uderzenia to wygrana bitwa")
+	gs.advance_turn()
+	_strike(war, EAST, "panonia", gs)
+	assert_eq([war.battles_won, war.battles_lost], [1, 2])
+
+func test_the_winner_rests_while_the_other_side_may_strike() -> void:
+	var gs := _state()
+	var war := _war(gs)
+	_strike(war, SLAVS, "tracja", gs)
+	assert_eq(wm.attack_block_reason(war, EAST, "tracja", gs), "", "druga strona nie czeka")
+	for i in WarManager.OCCUPATION_TURNS:
+		assert_eq(wm.attack_block_reason(war, SLAVS, "tracja", gs), "resting", "tura %d" % i)
+		gs.advance_turn()
+	assert_ne(wm.attack_block_reason(war, SLAVS, "tracja", gs), "resting")
+
+func test_a_repelled_strike_rests_nobody() -> void:
+	var gs := _state()
+	var war := _war(gs)
+	_strike(war, SLAVS, "tracja", gs, false)
+	assert_eq(war.resting_until, {})
+
+func test_own_land_comes_first() -> void:
+	var gs := _state()
+	var war := _war(gs)
+	_strike(war, SLAVS, "tracja", gs)
+	assert_eq(wm.attack_block_reason(war, EAST, "panonia", gs), "own_land_first")
+	assert_eq(wm.attackable_provinces(war, EAST, gs), ["tracja"] as Array[String])
+	assert_true(_strike(war, EAST, "tracja", gs)["victory"])
+	assert_eq(wm.occupier_id(war, gs), "")
+	assert_eq(wm.attack_block_reason(war, EAST, "tracja", gs), "resting", "odbicie to też wygrana")
+	_rest(gs)
+	assert_eq(wm.attackable_provinces(war, EAST, gs), ["panonia"] as Array[String])
+
+func test_the_attacker_also_recaptures_first() -> void:
+	var gs := _state()
+	var war := _war(gs)
+	_strike(war, EAST, "panonia", gs)
+	assert_eq(wm.attack_block_reason(war, SLAVS, "tracja", gs), "own_land_first")
+	assert_eq(wm.attackable_provinces(war, SLAVS, gs), ["panonia"] as Array[String])
+
+func test_a_recapture_needs_no_border() -> void:
+	var gs := _state()
+	var war := _war(gs)
+	war.contested_provinces = ["konstantynopol"]
+	gs.province_graph.get_province("tracja").owner = "islam"
+	assert_false(wm.shares_border(SLAVS, EAST, gs))
+	assert_eq(wm.attackable_provinces(war, EAST, gs), ["konstantynopol"] as Array[String])
+
+func test_own_land_occupied_in_another_war_does_not_matter() -> void:
+	var gs := _state()
+	var war := _war(gs)
+	var other := _war(gs, "islam", EAST)
+	other.contested_provinces = ["lewant"]
+	assert_eq(wm.attack_block_reason(war, EAST, "panonia", gs), "")
+	assert_eq(wm.attack_block_reason(war, EAST, "lewant", gs), "invalid_target", "odbija się w tej wojnie, w której zajęto")
+	assert_eq(wm.recapture_war(EAST, "lewant", gs), other)
+	assert_null(wm.recapture_war(EAST, "tracja", gs))
+	assert_null(wm.recapture_war("islam", "lewant", gs), "okupant nie odbija")
+
+func test_recapture_picks_the_war_where_a_strike_is_possible() -> void:
+	var gs := _state()
+	var first := _war(gs)
+	var second := _war(gs, "islam", EAST)
+	first.contested_provinces = ["tracja"]
+	second.contested_provinces = ["tracja"]
+	assert_eq(wm.recapture_war(EAST, "tracja", gs), first)
+	first.last_strike_turn[EAST] = gs.current_turn
+	assert_eq(wm.recapture_war(EAST, "tracja", gs), second)
+	second.last_strike_turn[EAST] = gs.current_turn
+	assert_eq(wm.recapture_war(EAST, "tracja", gs), first, "powód blokady z pierwszej wojny")
+
+# Prowincja może zmienić właściciela w trakcie wojny; stara okupacja nie może wtedy wrócić obok nowej.
+func test_at_most_one_side_occupies_after_a_province_changes_hands() -> void:
+	for way: String in ["schism", "conversion", "other_war"]:
+		var gs := _state()
+		var war := _war(gs)
+		_strike(war, SLAVS, "tracja", gs)
+		var tracja: Province = gs.province_graph.get_province("tracja")
+		match way:
+			"schism":
+				var east: Religion = gs.get_religion(EAST)
+				tracja.change_owner(SchismManager.new().trigger_schism(east.get_faction("patriarchowie"), east, gs).id)
+			"conversion":
+				tracja.change_owner(SLAVS)
+			"other_war":
+				var other := _war(gs, "islam", EAST)
+				other.contested_provinces = ["tracja"]
+				wm.conclude_peace(other, wm.annexation_terms(other, gs), gs)
+				assert_eq(tracja.owner, "islam")
+		gs.province_graph.get_province("gardariki").owner = EAST	# granica także bez Tracji
+		assert_eq(wm.occupier_id(war, gs), "", way)
+		assert_eq(wm.attack_block_reason(war, EAST, "panonia", gs), "", way + ": nie ma czego odbijać")
+		assert_true(_strike(war, EAST, "panonia", gs)["victory"], way)
+		tracja.change_owner(EAST)
+		assert_eq(wm.provinces_occupied_by(war, SLAVS, gs), [] as Array[String], way + ": stara okupacja nie wraca")
+		assert_eq(wm.occupier_id(war, gs), EAST, way)
+
+func test_at_most_one_side_occupies_in_a_long_war() -> void:
+	var gs := _state()
+	var war := _war(gs)
+	var rng := RandomNumberGenerator.new()
+	rng.seed = 3
+	var occupiers := {}
+	for turn in 300:
+		for side_id: String in [SLAVS, EAST]:
+			var targets := wm.attackable_provinces(war, side_id, gs)
+			if not targets.is_empty():
+				wm.attack_province(war, side_id, targets[rng.randi_range(0, targets.size() - 1)], gs, rng)
+			assert_true(war.contested_provinces.is_empty() or war.counter_provinces.is_empty(), "tura %d" % turn)
+			occupiers[wm.occupier_id(war, gs)] = true
+		gs.advance_turn()
+	assert_eq(occupiers.size(), 3, "okupowała każda ze stron i był czas bez okupacji")
diff --git a/tests/engine/test_turn_manager.gd b/tests/engine/test_turn_manager.gd
index 4387d8e..97096fd 100644
--- a/tests/engine/test_turn_manager.gd
+++ b/tests/engine/test_turn_manager.gd
@@ -177,23 +177,6 @@ func test_process_turn_mobilizing_war_transitions_to_battling_after_2_turns() ->
 	assert_eq(war.state, "BATTLING")
 	assert_eq(war.turns_in_state, 0)
 
-func test_process_turn_occupying_war_returns_to_battling_after_2_turns() -> void:
-	var tm := TurnManager.new()
-	var gs := _make_state()
-	var war := War.new()
-	war.attacker_id = "islam"
-	war.defender_id = "eastern_christianity"
-	war.casus_belli = "dzihad"
-	war.state = "OCCUPYING"
-	war.turns_in_state = 0
-	gs.active_wars.append(war)
-	tm.process_turn(gs)
-	assert_eq(war.state, "OCCUPYING")
-	assert_eq(war.turns_in_state, 1)
-	tm.process_turn(gs)
-	assert_eq(war.state, "BATTLING")
-	assert_eq(war.turns_in_state, 0)
-
 func test_process_turn_increments_war_weariness_for_both_sides() -> void:
 	var tm := TurnManager.new()
 	var gs := _make_state()
diff --git a/tests/engine/test_war_attack.gd b/tests/engine/test_war_attack.gd
index 3d5e3c1..76d780a 100644
--- a/tests/engine/test_war_attack.gd
+++ b/tests/engine/test_war_attack.gd
@@ -27,47 +27,47 @@ func test_only_bordering_enemy_provinces_can_be_attacked() -> void:
 	var gs := _state()
 	var wm := WarManager.new()
 	var war := _war(gs)
-	assert_eq(wm.attackable_provinces(war, gs), ["tracja"] as Array[String])
-	assert_eq(wm.attack_block_reason(war, "konstantynopol", gs), "not_adjacent")
-	assert_eq(wm.attack_block_reason(war, "kijow", gs), "invalid_target")
-	assert_eq(wm.attack_block_reason(war, "mekka", gs), "invalid_target")
-	assert_eq(wm.attack_block_reason(war, "missing", gs), "invalid_target")
+	assert_eq(wm.attackable_provinces(war, "slavic_paganism", gs), ["tracja"] as Array[String])
+	assert_eq(wm.attack_block_reason(war, "slavic_paganism", "konstantynopol", gs), "not_adjacent")
+	assert_eq(wm.attack_block_reason(war, "slavic_paganism", "kijow", gs), "invalid_target")
+	assert_eq(wm.attack_block_reason(war, "slavic_paganism", "mekka", gs), "invalid_target")
+	assert_eq(wm.attack_block_reason(war, "slavic_paganism", "missing", gs), "invalid_target")
 
 func test_war_state_blocks_attack() -> void:
 	var gs := _state()
 	var wm := WarManager.new()
 	var war := _war(gs)
-	for entry: Array in [["MOBILIZING", "mobilizing"], ["OCCUPYING", "occupying"], ["ENDED", "war_ended"]]:
+	for entry: Array in [["MOBILIZING", "mobilizing"], ["ENDED", "war_ended"]]:
 		war.state = entry[0]
-		assert_eq(wm.attack_block_reason(war, "tracja", gs), entry[1])
+		assert_eq(wm.attack_block_reason(war, "slavic_paganism", "tracja", gs), entry[1])
 	war.state = "BATTLING"
 	gs.get_player_religion().defeated_at_turn = 1
-	assert_eq(wm.attack_block_reason(war, "tracja", gs), "game_over")
+	assert_eq(wm.attack_block_reason(war, "slavic_paganism", "tracja", gs), "game_over")
 
 func test_one_attack_per_war_per_turn() -> void:
 	var gs := _state()
 	var wm := WarManager.new()
 	var war := _war(gs)
 	gs.get_religion("eastern_christianity").prestige = 1000000
-	assert_eq(wm.attack_province(war, "tracja", gs, _rng(1))["error"], "")
+	assert_eq(wm.attack_province(war, "slavic_paganism", "tracja", gs, _rng(1))["error"], "")
 	assert_eq(war.battles_lost, 1)
-	assert_eq(wm.attack_province(war, "tracja", gs, _rng(1))["error"], "used")
+	assert_eq(wm.attack_province(war, "slavic_paganism", "tracja", gs, _rng(1))["error"], "used")
 	assert_eq(war.battles_lost, 1)
 	gs.advance_turn()
-	assert_eq(wm.attack_block_reason(war, "tracja", gs), "")
+	assert_eq(wm.attack_block_reason(war, "slavic_paganism", "tracja", gs), "")
 
 func test_occupation_keeps_the_owner_and_is_not_a_springboard() -> void:
 	var gs := _state()
 	var wm := WarManager.new()
 	var war := _war(gs)
 	gs.get_player_religion().prestige = 1000000
-	assert_true(wm.attack_province(war, "tracja", gs, _rng(1))["victory"])
+	assert_true(wm.attack_province(war, "slavic_paganism", "tracja", gs, _rng(1))["victory"])
 	assert_eq(gs.province_graph.get_province("tracja").owner, "eastern_christianity")
 	assert_eq(wm.occupied_provinces(war, gs), ["tracja"] as Array[String])
-	war.state = "BATTLING"
-	gs.advance_turn()
-	assert_eq(wm.attack_block_reason(war, "tracja", gs), "occupied")
-	assert_eq(wm.attack_block_reason(war, "konstantynopol", gs), "not_adjacent")
+	for i in WarManager.OCCUPATION_TURNS:
+		gs.advance_turn()
+	assert_eq(wm.attack_block_reason(war, "slavic_paganism", "tracja", gs), "occupied")
+	assert_eq(wm.attack_block_reason(war, "slavic_paganism", "konstantynopol", gs), "not_adjacent")
 
 func test_same_seed_gives_the_same_battle() -> void:
 	var results: Array = []
@@ -77,9 +77,9 @@ func test_same_seed_gives_the_same_battle() -> void:
 		var rng := _rng(7)
 		var line: Array[bool] = []
 		for turn in 10:
-			war.state = "BATTLING"
+			war.resting_until.clear()
 			war.contested_provinces.clear()
-			line.append(WarManager.new().attack_province(war, "tracja", gs, rng)["victory"])
+			line.append(WarManager.new().attack_province(war, "slavic_paganism", "tracja", gs, rng)["victory"])
 			gs.advance_turn()
 		results.append(line)
 	assert_eq(results[0], results[1])
@@ -95,7 +95,7 @@ func test_npc_attack_uses_the_injected_rng() -> void:
 		tm.set_ai_override(AIManager.new(_rng(5)))
 		var battles: Array[bool] = []	# wynik bitwy w każdej turze, nie tylko suma
 		for turn in 12:
-			war.state = "BATTLING"
+			war.resting_until.clear()
 			war.contested_provinces.clear()
 			var won := war.battles_won
 			tm._npc_attack_wars(gs)
diff --git a/tests/engine/test_war_manager.gd b/tests/engine/test_war_manager.gd
index 76ee5a5..4385574 100644
--- a/tests/engine/test_war_manager.gd
+++ b/tests/engine/test_war_manager.gd
@@ -316,7 +316,7 @@ func test_attack_province_fails_when_not_in_battling_state() -> void:
 	att.prestige = 100
 	var war := wm.declare_war("islam", "eastern_christianity", "dzihad", gs)
 	# war.state == "MOBILIZING"
-	var result := wm.attack_province(war, "lewant", gs)
+	var result := wm.attack_province(war, "islam", "lewant", gs)
 	assert_eq(result.get("victory", true), false, "atak w MOBILIZING powinien zwracać victory=false")
 	assert_eq(war.battles_won, 0)
 	assert_eq(war.battles_lost, 0)
@@ -343,9 +343,9 @@ func test_attack_province_victory_when_attacker_dominates() -> void:
 		war.contested_provinces.clear()	 # reset między próbami
 		war.battles_won = 0
 		war.battles_lost = 0
-		war.last_attack_turn = 0
-		war.state = "BATTLING"
-		var result := wm.attack_province(war, "lewant", gs)
+		war.last_strike_turn.clear()
+		war.resting_until.clear()
+		var result := wm.attack_province(war, "islam", "lewant", gs)
 		if result["victory"]:
 			wins += 1
 	assert_gte(wins, 95, "przy przewadze atakującego 100000:0 powinno być ≥95%% zwycięstw, było %d" % wins)
@@ -370,14 +370,14 @@ func test_attack_province_loss_when_defender_dominates() -> void:
 		war.contested_provinces.clear()
 		war.battles_won = 0
 		war.battles_lost = 0
-		war.last_attack_turn = 0
-		war.state = "BATTLING"
-		var result := wm.attack_province(war, "lewant", gs)
+		war.last_strike_turn.clear()
+		war.resting_until.clear()
+		var result := wm.attack_province(war, "islam", "lewant", gs)
 		if result["victory"]:
 			wins += 1
 	assert_lte(wins, 5, "przy przewadze broniącego 100000:0 powinno być ≤5%% zwycięstw, było %d" % wins)
 
-func test_attack_province_victory_changes_state_to_occupying_and_adds_contested() -> void:
+func test_attack_province_victory_rests_the_winner_and_adds_contested() -> void:
 	var wm := WarManagerScript.new()
 	var gs := _make_state()
 	var att: Religion = gs.get_religion("islam")
@@ -392,10 +392,10 @@ func test_attack_province_victory_changes_state_to_occupying_and_adds_contested(
 	war.casus_belli = ""
 	war.state = "BATTLING"
 	gs.active_wars.append(war)
-	var result := wm.attack_province(war, "lewant", gs)
+	var result := wm.attack_province(war, "islam", "lewant", gs)
 	assert_true(result["victory"])
-	assert_eq(war.state, "OCCUPYING")
-	assert_eq(war.turns_in_state, 0)
+	assert_eq(war.state, "BATTLING")
+	assert_eq(war.resting_until, {"islam": gs.current_turn + WarManager.OCCUPATION_TURNS})
 	assert_true(war.contested_provinces.has("lewant"))
 	assert_eq(war.battles_won, 1)
 
@@ -414,7 +414,7 @@ func test_attack_province_loss_keeps_state_battling_and_no_contested() -> void:
 	war.casus_belli = ""
 	war.state = "BATTLING"
 	gs.active_wars.append(war)
-	var result := wm.attack_province(war, "lewant", gs)
+	var result := wm.attack_province(war, "islam", "lewant", gs)
 	assert_false(result["victory"])
 	assert_eq(war.state, "BATTLING")
 	assert_eq(war.contested_provinces.size(), 0)
diff --git a/tests/engine/test_war_outcome.gd b/tests/engine/test_war_outcome.gd
index f479aa2..0d38b4a 100644
--- a/tests/engine/test_war_outcome.gd
+++ b/tests/engine/test_war_outcome.gd
@@ -23,7 +23,7 @@ func _war_with_occupied_tracja(gs: Node) -> War:
 	slavs.prestige = 1000000
 	var rng := RandomNumberGenerator.new()
 	rng.seed = 1
-	assert_true(WarManager.new().attack_province(war, "tracja", gs, rng)["victory"])
+	assert_true(WarManager.new().attack_province(war, "slavic_paganism", "tracja", gs, rng)["victory"])
 	slavs.prestige = prestige
 	return war
 
diff --git a/tests/engine/test_war_reachability.gd b/tests/engine/test_war_reachability.gd
index 10409dc..9bac9d5 100644
--- a/tests/engine/test_war_reachability.gd
+++ b/tests/engine/test_war_reachability.gd
@@ -24,9 +24,9 @@ func _player_turn(gs: Node, rng: RandomNumberGenerator) -> void:
 		fighting = true
 		if wm.propose_peace(war, player.id, wm.annexation_terms(war, gs), gs):
 			continue
-		var targets := wm.attackable_provinces(war, gs)
+		var targets := wm.attackable_provinces(war, player.id, gs)
 		if not targets.is_empty():
-			wm.attack_province(war, targets[0], gs, rng)
+			wm.attack_province(war, player.id, targets[0], gs, rng)
 	if fighting:
 		return
 	for other: Religion in gs.all_religions():
diff --git a/tests/ui/test_province_war_actions.gd b/tests/ui/test_province_war_actions.gd
index 8d7c438..79adb67 100644
--- a/tests/ui/test_province_war_actions.gd
+++ b/tests/ui/test_province_war_actions.gd
@@ -329,7 +329,7 @@ func test_attack_button_fights_once_and_reports_the_result() -> void:
 	assert_signal_emitted(shell.get_node("%MapTab"), "state_changed")
 	assert_true(actions.get_node("%AttackButton").disabled)
 	assert_eq(actions.get_node("%WarReasonLabel").text,
-		"Zwycięstwo! Okupujesz: Tracja.\nWojsko utrwala okupację. Tury do kolejnego ataku: 2.")
+		"Zwycięstwo! Okupujesz: Tracja.\nWojsko umacnia się po wygranej. Tury do kolejnego ataku: 2.")
 
 func test_defender_sees_who_attacks() -> void:
 	var state := _state()
```

- [ ] **Step 2: FAIL.** `godot --headless --path . --import`, potem zmienione pliki. Oczekiwane: `SCRIPT ERROR: Parse Error: Too many arguments…` w sześciu plikach (`test_counterattack.gd`, `test_war_attack.gd`, `test_war_manager.gd`, `test_war_outcome.gd`, `test_war_reachability.gd`, `test_ai_manager.gd`), więc GUT ich nie uruchamia; w `test_province_war_actions.gd` nie przechodzi `test_attack_button_fights_once_and_reports_the_result`. `test_turn_manager.gd` przechodzi: ubył w nim tylko test.
- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/AIManager.gd b/scripts/engine/AIManager.gd
index 7ae2808..1041d79 100644
--- a/scripts/engine/AIManager.gd
+++ b/scripts/engine/AIManager.gd
@@ -98,9 +98,9 @@ func should_attack_in_war(attacker: Religion, war: War) -> bool:
 		return false
 	return true
 
-func choose_attack_target(war: War, state: Node) -> String:
-	# Spec 23: NPC ma te same reguły ataku co gracz — brak celu przy granicy = brak ataku.
-	var targets := WarManager.new().attackable_provinces(war, state)
+func choose_attack_target(war: War, striker_id: String, state: Node) -> String:
+	# Spec 23: NPC ma te same reguły ataku co gracz — brak dozwolonego celu = brak ataku.
+	var targets := WarManager.new().attackable_provinces(war, striker_id, state)
 	if targets.is_empty():
 		return ""
 	return targets[rng.randi() % targets.size()]
diff --git a/scripts/engine/TurnManager.gd b/scripts/engine/TurnManager.gd
index cb172c7..b9195f1 100644
--- a/scripts/engine/TurnManager.gd
+++ b/scripts/engine/TurnManager.gd
@@ -167,9 +167,9 @@ func _npc_attack_wars(state: Node) -> void:
 			continue
 		if not ai.should_attack_in_war(attacker, war):
 			continue
-		var target_id: String = ai.choose_attack_target(war, state)
+		var target_id: String = ai.choose_attack_target(war, war.attacker_id, state)
 		if target_id != "":
-			wm.attack_province(war, target_id, state, ai.rng)
+			wm.attack_province(war, war.attacker_id, target_id, state, ai.rng)
 
 func _npc_offer_peace(state: Node) -> void:
 	# Plan 20 §5.1 + spec 23: propozycja wymaga zgody drugiej strony. Najpierw atakujący, potem obrońca.
@@ -311,15 +311,11 @@ func _process_active_wars(state: Node) -> void:
 	# Najpierw przejścia stanów i naliczanie weariness
 	var still_active: Array[War] = []
 	for war: War in state.active_wars:
-		# Prowincja utracona w trakcie wojny nie wraca do okupacji bez nowej bitwy (spec 23).
-		war.contested_provinces = wm.occupied_provinces(war, state)
+		wm.drop_lost_occupations(war, state)
 		war.turns_in_state += 1
 		if war.state == "MOBILIZING" and war.turns_in_state >= WarManager.MOBILIZATION_TURNS:
 			war.state = "BATTLING"
 			war.turns_in_state = 0
-		elif war.state == "OCCUPYING" and war.turns_in_state >= WarManager.OCCUPATION_TURNS:
-			war.state = "BATTLING"
-			war.turns_in_state = 0
 		var attacker: Religion = state.get_religion(war.attacker_id)
 		var defender: Religion = state.get_religion(war.defender_id)
 		if attacker != null:
diff --git a/scripts/engine/War.gd b/scripts/engine/War.gd
index 532ff4c..ecaae6c 100644
--- a/scripts/engine/War.gd
+++ b/scripts/engine/War.gd
@@ -4,11 +4,24 @@ extends Resource
 @export var attacker_id: String = ""
 @export var defender_id: String = ""
 @export var casus_belli: String = ""		# krucjata | dzihad | wojna_sprawiedliwa | nawrocenie_mieczem | stlumienie_herezji | rewanz | border_dispute
-@export var state: String = "MOBILIZING"	# MOBILIZING | BATTLING | OCCUPYING | ENDED
+@export var state: String = "MOBILIZING"	# MOBILIZING | BATTLING | ENDED
 @export var turns_in_state: int = 0
-@export var contested_provinces: Array[String] = []
-@export var battles_won: int = 0
-@export var battles_lost: int = 0
-@export var last_attack_turn: int = 0		# max jeden atak na wojnę w turze (spec 23)
+@export var contested_provinces: Array[String] = []	# zajęte przez napastnika
+@export var counter_provinces: Array[String] = []	# zajęte przez obrońcę
+@export var battles_won: int = 0			# wygrane przez napastnika, także gdy odparł uderzenie
+@export var battles_lost: int = 0			# wygrane przez obrońcę, także gdy odparł uderzenie
+@export var last_strike_turn: Dictionary = {}	# strona → tura ostatniego uderzenia; najwyżej jedno na turę (spec 23)
+@export var resting_until: Dictionary = {}	# strona → tura, od której znowu może uderzyć po wygranej
 @export var next_peace_offer_turn: int = 0	# NPC nie ponawia propozycji graczowi wcześniej
 @export var outcome: String = ""			# "" | WIN | LOSS | DRAW (po ENDED)
+
+func has_side(religion_id: String) -> bool:
+	return religion_id in [attacker_id, defender_id]
+
+func other_side(religion_id: String) -> String:
+	return defender_id if religion_id == attacker_id else attacker_id
+
+# Lista prowincji zajętych przez tę stronę, do odczytu i zmiany. Może zawierać już nieaktualne;
+# okupację sprawdza WarManager.provinces_occupied_by.
+func taken_by(religion_id: String) -> Array[String]:
+	return contested_provinces if religion_id == attacker_id else counter_provinces
diff --git a/scripts/engine/WarManager.gd b/scripts/engine/WarManager.gd
index 6b54d58..fb8f127 100644
--- a/scripts/engine/WarManager.gd
+++ b/scripts/engine/WarManager.gd
@@ -3,7 +3,7 @@ extends RefCounted
 
 # --- Stałe wojny ---
 const MOBILIZATION_TURNS := 2
-const OCCUPATION_TURNS := 2
+const OCCUPATION_TURNS := 2	# zwycięzca uderzenia umacnia się: w turze bitwy i w następnej
 const WEARINESS_PER_TURN := 3.0
 const WEARINESS_FORCED_PEACE := 90.0
 const PEACE_WEARINESS_DECAY_PER_TURN := 1.0	# religia bez żadnej wojny (spec 02 §4)
@@ -466,69 +466,110 @@ func resolve_defeat(event: DefeatEvent, option_index: int, state: Node) -> void:
 	religion.shift_axis(option.get("axis", ""), option.get("delta", 0.0))
 	state.pending_defeat_events.erase(event)
 
-# Prowincje zdobyte w tej wojnie i nadal należące do obrońcy. Okupacja nie zmienia właściciela;
-# prowincja przejęta w schizmie albo innej wojnie przestaje być okupowana (spec 23).
-func occupied_provinces(war: War, state: Node) -> Array[String]:
-	var result: Array[String] = []
-	for province_id: String in war.contested_provinces:
+# Prowincje przeciwnika, które ta strona zajęła w tej wojnie. Okupacja nie zmienia właściciela;
+# prowincja przejęta w schizmie, nawróceniu albo innej wojnie przestaje być okupowana (spec 23).
+func provinces_occupied_by(war: War, side_id: String, state: Node) -> Array[String]:
+	var owner_id := war.other_side(side_id)
+	return war.taken_by(side_id).filter(func(province_id: String) -> bool:
 		var province: Province = state.province_graph.get_province(province_id)
-		if province != null and province.owner == war.defender_id:
-			result.append(province_id)
-	return result
+		return province != null and province.owner == owner_id)
 
-# "" = można atakować; inaczej "game_over" | "war_ended" | "mobilizing" | "occupying" | "used"
-# | "invalid_target" | "occupied" | "not_adjacent". Wspólna bramka gracza, AI i UI.
-func attack_block_reason(war: War, province_id: String, state: Node) -> String:
-	var attacker: Religion = state.get_religion(war.attacker_id)
-	if state.is_game_over() or (attacker != null and attacker.defeated_at_turn != -1):
+# Kto okupuje w tej wojnie; "" = nikt. Najwyżej jedna strona, bo strona, której ziemię trzyma wróg, może tylko odbijać.
+func occupier_id(war: War, state: Node) -> String:
+	for side_id: String in [war.attacker_id, war.defender_id]:
+		if not provinces_occupied_by(war, side_id, state).is_empty():
+			return side_id
+	return ""
+
+# Wszystkie prowincje okupowane w tej wojnie; kto je trzyma, mówi occupier_id.
+func occupied_provinces(war: War, state: Node) -> Array[String]:
+	return provinces_occupied_by(war, war.attacker_id, state) + provinces_occupied_by(war, war.defender_id, state)
+
+# Prowincja utracona przez właściciela nie wraca do okupacji bez nowej bitwy, nawet gdy ten ją odzyska.
+func drop_lost_occupations(war: War, state: Node) -> void:
+	war.contested_provinces = provinces_occupied_by(war, war.attacker_id, state)
+	war.counter_provinces = provinces_occupied_by(war, war.defender_id, state)
+
+# "" = ta strona może uderzyć; inaczej "game_over" | "war_ended" | "mobilizing" | "resting" | "used"
+# | "invalid_target" | "occupied" | "own_land_first" | "not_adjacent". Wspólna bramka gracza, AI i UI.
+# Własna prowincja jest celem tylko pod okupacją (odbicie, bez wymogu granicy).
+func attack_block_reason(war: War, striker_id: String, province_id: String, state: Node) -> String:
+	var striker: Religion = state.get_religion(striker_id)
+	if state.is_game_over() or (striker != null and striker.defeated_at_turn != -1):
 		return "game_over"
 	match war.state:
 		"ENDED": return "war_ended"
 		"MOBILIZING": return "mobilizing"
-		"OCCUPYING": return "occupying"
-	if war.last_attack_turn == state.current_turn:
+	if state.current_turn < war.resting_until.get(striker_id, 0):
+		return "resting"
+	if war.last_strike_turn.get(striker_id, 0) == state.current_turn:
 		return "used"
+	var enemy_id := war.other_side(striker_id)
 	var target: Province = state.province_graph.get_province(province_id)
-	if attacker == null or target == null or target.owner != war.defender_id \
-			or state.get_religion(war.defender_id) == null:
+	if striker == null or not war.has_side(striker_id) or target == null or state.get_religion(enemy_id) == null:
+		return "invalid_target"
+	var lost := provinces_occupied_by(war, enemy_id, state)
+	if target.owner == striker_id:
+		return "" if lost.has(province_id) else "invalid_target"
+	if target.owner != enemy_id:
 		return "invalid_target"
-	if occupied_provinces(war, state).has(province_id):
+	if provinces_occupied_by(war, striker_id, state).has(province_id):
 		return "occupied"
-	if not borders_province(war.attacker_id, province_id, state):
+	if not lost.is_empty():
+		return "own_land_first"
+	if not borders_province(striker_id, province_id, state):
 		return "not_adjacent"
 	return ""
 
-func attackable_provinces(war: War, state: Node) -> Array[String]:
+func attackable_provinces(war: War, striker_id: String, state: Node) -> Array[String]:
 	var result: Array[String] = []
-	for province: Province in state.province_graph.provinces_with_owner(war.defender_id):
-		if attack_block_reason(war, province.id, state) == "":
-			result.append(province.id)
+	for owner_id: String in [war.other_side(striker_id), striker_id]:
+		for province: Province in state.province_graph.provinces_with_owner(owner_id):
+			if attack_block_reason(war, striker_id, province.id, state) == "":
+				result.append(province.id)
 	return result
 
-func win_chance(war: War, province_id: String, state: Node) -> float:
+# Wojna, w której przeciwnik okupuje tę prowincję tej religii; przy kilku najpierw ta, w której można uderzyć już teraz.
+func recapture_war(religion_id: String, province_id: String, state: Node) -> War:
+	var found: War = null
+	for war: War in state.active_wars:
+		if war.state == "ENDED" or not war.has_side(religion_id) \
+				or not provinces_occupied_by(war, war.other_side(religion_id), state).has(province_id):
+			continue
+		if attack_block_reason(war, religion_id, province_id, state) == "":
+			return war
+		if found == null:
+			found = war
+	return found
+
+func win_chance(war: War, striker_id: String, province_id: String, state: Node) -> float:
 	var target: Province = state.province_graph.get_province(province_id)
-	var atk_str := compute_army_strength(state.get_religion(war.attacker_id), target, war, state)
-	var def_str := compute_army_strength(state.get_religion(war.defender_id), target, war, state)
-	var total := atk_str + def_str
-	return 0.5 if total <= 0.0 else atk_str / total
+	var strike := compute_army_strength(state.get_religion(striker_id), target, war, state)
+	var defense := compute_army_strength(state.get_religion(war.other_side(striker_id)), target, war, state)
+	var total := strike + defense
+	return 0.5 if total <= 0.0 else strike / total
 
 # rng == null: globalny randf(); testy i AI podają własny, seedowany.
-func attack_province(war: War, province_id: String, state: Node, rng: RandomNumberGenerator = null) -> Dictionary:
-	var reason := attack_block_reason(war, province_id, state)
+func attack_province(war: War, striker_id: String, province_id: String, state: Node, rng: RandomNumberGenerator = null) -> Dictionary:
+	# Bez tego stara okupacja mogłaby wrócić, gdy okupuje już druga strona.
+	drop_lost_occupations(war, state)
+	var reason := attack_block_reason(war, striker_id, province_id, state)
 	if reason != "":
 		return {"victory": false, "p_win": 0.0, "error": reason}
-	var p_win := win_chance(war, province_id, state)
+	var p_win := win_chance(war, striker_id, province_id, state)
 	var roll := randf() if rng == null else rng.randf()
 	var victory := roll < p_win
-	war.last_attack_turn = state.current_turn
-	if victory:
+	war.last_strike_turn[striker_id] = state.current_turn
+	if victory == (striker_id == war.attacker_id):
 		war.battles_won += 1
-		if not war.contested_provinces.has(province_id):
-			war.contested_provinces.append(province_id)
-		war.state = "OCCUPYING"
-		war.turns_in_state = 0
 	else:
 		war.battles_lost += 1
+	if victory:
+		war.resting_until[striker_id] = state.current_turn + OCCUPATION_TURNS
+		if state.province_graph.get_province(province_id).owner == striker_id:
+			war.taken_by(war.other_side(striker_id)).erase(province_id)
+		else:
+			war.taken_by(striker_id).append(province_id)
 	return {"victory": victory, "p_win": p_win, "error": ""}
 
 func _has_holy_war_ally(religion: Religion, state: Node) -> bool:
diff --git a/scripts/ui/map/ProvinceActions.gd b/scripts/ui/map/ProvinceActions.gd
index 3ad023a..f21c0cb 100644
--- a/scripts/ui/map/ProvinceActions.gd
+++ b/scripts/ui/map/ProvinceActions.gd
@@ -127,12 +127,12 @@ func _refresh_war(player: Religion, target: Religion, prov: Province) -> void:
 		text = _attack_block_text(wm, war)
 		_attack_btn.disabled = text != ""
 		_attack_btn.text = "⚔ Atakuj" if _attack_btn.disabled \
-				else "⚔ Atakuj (szansa %d%%)" % roundi(wm.win_chance(war, prov.id, state) * 100.0)
+				else "⚔ Atakuj (szansa %d%%)" % roundi(wm.win_chance(war, player.id, prov.id, state) * 100.0)
 	else:
 		text = "Bronisz się: wojnę prowadzi %s. O pokój poprosisz w zakładce Świat." % target.display_name
 	# Wynik ataku tylko w tej samej turze i dopóki trwa ta sama wojna.
 	if _attack_result != "" and war != null and war == _attack_result_war \
-			and war.last_attack_turn == state.current_turn:
+			and war.last_strike_turn.get(player.id, 0) == state.current_turn:
 		text = (_attack_result + "\n" + text).strip_edges()
 	_war_reason.text = text
 	_war_reason.visible = text != ""
@@ -150,14 +150,16 @@ func _declare_block_text(wm: WarManager, player: Religion, target: Religion, pro
 		wm.declare_block_reason(player.id, target.id, WarManager.BORDER_DISPUTE_CB, state), "Niedostępne.")
 
 func _attack_block_text(wm: WarManager, war: War) -> String:
-	var reason := wm.attack_block_reason(war, province_id, state)
+	var player_id: String = state.player_religion_id
+	var reason := wm.attack_block_reason(war, player_id, province_id, state)
 	match reason:
 		"":
 			return ""
 		"mobilizing":
 			return "Mobilizacja. Tury do ataku: %d." % (WarManager.MOBILIZATION_TURNS - war.turns_in_state)
-		"occupying":
-			return "Wojsko utrwala okupację. Tury do kolejnego ataku: %d." % (WarManager.OCCUPATION_TURNS - war.turns_in_state)
+		"resting":
+			return "Wojsko umacnia się po wygranej. Tury do kolejnego ataku: %d." % (
+				war.resting_until[player_id] - state.current_turn)
 	return ATTACK_BLOCK_TEXTS.get(reason, "Niedostępne.")
 
 func _refresh_mission_button(player: Religion, target: Religion) -> void:
@@ -236,7 +238,7 @@ func _on_attack_pressed() -> void:
 	var war := wm.find_war(state.player_religion_id, prov.owner, state)
 	if war == null:
 		return
-	var result := wm.attack_province(war, province_id, state)
+	var result := wm.attack_province(war, state.player_religion_id, province_id, state)
 	if result["error"] == "":
 		_attack_result = "Zwycięstwo! Okupujesz: %s." % prov.display_name if result["victory"] else "Atak odparty."
 		_attack_result_war = war
diff --git a/scripts/ui/world/ConflictSection.gd b/scripts/ui/world/ConflictSection.gd
index 2c58e90..df1bf9a 100644
--- a/scripts/ui/world/ConflictSection.gd
+++ b/scripts/ui/world/ConflictSection.gd
@@ -6,7 +6,6 @@ signal state_changed
 const WAR_STATE_TEXTS: Dictionary = {
 	"MOBILIZING": "mobilizacja",
 	"BATTLING": "walki",
-	"OCCUPYING": "utrwalanie okupacji",
 }
 # Po udanej akcji wiersze przebudowują się i przesuwają pod kursorem, więc drugie
 # kliknięcie dwukliku nie może zakończyć kolejnej wojny ani zwołać drugiego soboru.
```

- [ ] **Step 4:** `TEST` — PASS, 87 / 1325.
- [ ] **Step 5: nikt nie używa starych nazw.** `grep -rnE "last_attack_turn|OCCUPYING|\"occupying\"" scripts tests` — brak wyników.
- [ ] **Step 6: commit.** `git add` plików z „Files” oraz `tests/engine/test_counterattack.gd.uid`, commit `feat: w wojnie może uderzać każda ze stron (spec 23)`.

### Task 3: teren pomaga temu, kto trzyma prowincję

**Files:** Modify `scripts/engine/WarManager.gd`; Test `tests/engine/test_counterattack.gd`, `tests/engine/test_war_manager.gd`

- [ ] **Step 1: testy**

```diff
diff --git a/tests/engine/test_counterattack.gd b/tests/engine/test_counterattack.gd
index 3892fa1..eda3b8d 100644
--- a/tests/engine/test_counterattack.gd
+++ b/tests/engine/test_counterattack.gd
@@ -182,3 +182,25 @@ func test_at_most_one_side_occupies_in_a_long_war() -> void:
 			occupiers[wm.occupier_id(war, gs)] = true
 		gs.advance_turn()
 	assert_eq(occupiers.size(), 3, "okupowała każda ze stron i był czas bez okupacji")
+
+# Premia terenu jest po stronie, która trzyma prowincję, niezależnie od tego, kto zaczął wojnę.
+func test_terrain_helps_whoever_holds_the_province() -> void:
+	var gs := _state()
+	gs.province_graph.get_province("panonia").terrain = "mountains"
+	gs.province_graph.get_province("tracja").terrain = "desert"
+	var war := _war(gs)
+	var panonia: Province = gs.province_graph.get_province("panonia")
+	var tracja: Province = gs.province_graph.get_province("tracja")
+	var east: Religion = gs.get_religion(EAST)
+	var slavs: Religion = gs.get_religion(SLAVS)
+	var east_base := wm.compute_army_strength(east, null, war, gs)
+	var slavs_base := wm.compute_army_strength(slavs, null, war, gs)
+	# [prowincja, okupujący napastnik, premia Słowian, premia Bizancjum]
+	for row: Array in [[panonia, false, 1.15, 1.0], [tracja, false, 1.0, 1.10], [tracja, true, 1.10, 1.0]]:
+		war.contested_provinces.assign(["tracja"] if row[1] else [])
+		assert_almost_eq(wm.compute_army_strength(slavs, row[0], war, gs), slavs_base * row[2], 0.01, str(row))
+		assert_almost_eq(wm.compute_army_strength(east, row[0], war, gs), east_base * row[3], 0.01, str(row))
+	war.contested_provinces.clear()
+	war.counter_provinces = ["panonia"]
+	assert_almost_eq(wm.compute_army_strength(east, panonia, war, gs), east_base * 1.15, 0.01, "obrońca jako okupant")
+	assert_almost_eq(wm.compute_army_strength(slavs, panonia, war, gs), slavs_base, 0.01, "właściciel odbija bez premii")
diff --git a/tests/engine/test_war_manager.gd b/tests/engine/test_war_manager.gd
index 4385574..219c85f 100644
--- a/tests/engine/test_war_manager.gd
+++ b/tests/engine/test_war_manager.gd
@@ -229,8 +229,8 @@ func test_compute_strength_base_no_modifiers() -> void:
 	_pin_axes(rel, 50.0, 50.0, 50.0, 50.0)
 	rel.prestige = 300
 	rel.war_weariness = 0.0
-	# islam vladnie mezopotamia (pop=400) wg JSON
-	var target: Province = gs.province_graph.get_province("mezopotamia")
+	# islam ma mezopotamia (pop=400) wg JSON; celem jest cudza prowincja bez premii terenu
+	var target: Province = gs.province_graph.get_province("lewant")
 	var war := _make_war_for("islam", "eastern_christianity", "wojna_sprawiedliwa", gs)
 	war.casus_belli = ""  # neutralne CB żeby wyłączyć bonus
 	# Baza: 400 * 0.1 + 300 * 2.0 = 40 + 600 = 640
@@ -244,7 +244,7 @@ func test_compute_strength_with_dogmatyzm_modifier() -> void:
 	_pin_axes(rel, 70.0, 50.0, 50.0, 50.0)	# Dogmatyzm >60 → +0.15
 	rel.prestige = 300
 	rel.war_weariness = 0.0
-	var target: Province = gs.province_graph.get_province("mezopotamia")
+	var target: Province = gs.province_graph.get_province("lewant")
 	var war := _make_war_for("islam", "eastern_christianity", "", gs)
 	# 640 * 1.15 = 736
 	var strength := wm.compute_army_strength(rel, target, war, gs)
@@ -257,7 +257,7 @@ func test_compute_strength_with_cb_bonus() -> void:
 	_pin_axes(rel, 50.0, 50.0, 50.0, 50.0)
 	rel.prestige = 300
 	rel.war_weariness = 0.0
-	var target: Province = gs.province_graph.get_province("mezopotamia")
+	var target: Province = gs.province_graph.get_province("lewant")
 	var war := _make_war_for("islam", "eastern_christianity", "dzihad", gs)  # +0.40
 	# 640 * 1.40 = 896
 	var strength := wm.compute_army_strength(rel, target, war, gs)
@@ -270,13 +270,13 @@ func test_compute_strength_with_weariness_penalty() -> void:
 	_pin_axes(rel, 50.0, 50.0, 50.0, 50.0)
 	rel.prestige = 300
 	rel.war_weariness = 60.0  # >55 → -0.20
-	var target: Province = gs.province_graph.get_province("mezopotamia")
+	var target: Province = gs.province_graph.get_province("lewant")
 	var war := _make_war_for("islam", "eastern_christianity", "", gs)
 	# 640 * 0.80 = 512
 	var strength := wm.compute_army_strength(rel, target, war, gs)
 	assert_almost_eq(strength, 512.0, 0.5)
 
-func test_compute_strength_terrain_modifier_only_for_defender() -> void:
+func test_compute_strength_terrain_modifier_for_the_owner() -> void:
 	var wm := WarManagerScript.new()
 	var gs := _make_state()
 	var rel: Religion = gs.get_religion("eastern_christianity")
@@ -289,12 +289,12 @@ func test_compute_strength_terrain_modifier_only_for_defender() -> void:
 	# Suma populacji eastern_christianity (Plan 15): lewant(300) + jerozolima(150) + anatolia(400)
 	# + konstantynopol(600) + armenia(200) + libia(200) + karthago(300) + tracja(300) = 2450
 	# Baza: 2450 * 0.1 + 100 * 2.0 = 245 + 200 = 445
-	# Modyfikator terenu (mountains): +0.15 dla broniącego
+	# Modyfikator terenu (mountains): +0.15 dla właściciela
 	# 445 * 1.15 = 511.75
 	var strength := wm.compute_army_strength(rel, target, war, gs)
 	assert_almost_eq(strength, 511.75, 0.5)
 
-func test_compute_strength_terrain_modifier_skipped_for_attacker() -> void:
+func test_compute_strength_terrain_modifier_skipped_for_the_striker() -> void:
 	var wm := WarManagerScript.new()
 	var gs := _make_state()
 	var rel: Religion = gs.get_religion("islam")
```

- [ ] **Step 2: FAIL.** Oczekiwane: nie przechodzi tylko `test_terrain_helps_whoever_holds_the_province`.
- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/WarManager.gd b/scripts/engine/WarManager.gd
index fb8f127..55eef10 100644
--- a/scripts/engine/WarManager.gd
+++ b/scripts/engine/WarManager.gd
@@ -260,12 +260,18 @@ func compute_army_strength(religion: Religion, target_province: Province, war: W
 			weariness_penalty = rule["penalty"]
 			break  # WEARINESS_PENALTIES posortowane od max do min
 	var strength := base * (1.0 + axis_modifier) * (1.0 + cb_modifier) * (1.0 - weariness_penalty)
-	# Modyfikator terenu tylko dla broniącego
-	if religion.id == war.defender_id and target_province != null:
+	# Teren pomaga stronie, która trzyma prowincję: właścicielowi albo okupantowi (spec 23)
+	if target_province != null and religion.id == _holder_id(war, target_province, state):
 		var terrain_bonus: float = TERRAIN_DEFENDER_MODIFIERS.get(target_province.terrain, 0.0)
 		strength *= (1.0 + terrain_bonus)
 	return strength
 
+func _holder_id(war: War, province: Province, state: Node) -> String:
+	for side_id: String in [war.attacker_id, war.defender_id]:
+		if provinces_occupied_by(war, side_id, state).has(province.id):
+			return side_id
+	return province.owner
+
 func annexation_terms(war: War, state: Node) -> Dictionary:
 	return {"annexation": {"provinces": occupied_provinces(war, state), "policy": "nawracaj"}}
 
```

- [ ] **Step 4:** `TEST` — PASS, 87 / 1326.
- [ ] **Step 5: commit.** `git add scripts/engine/WarManager.gd tests/engine/test_counterattack.gd tests/engine/test_war_manager.gd`, commit `feat: premia terenu dla strony, która trzyma prowincję (spec 23)`.

## Chunk 3: wynik wojny i NPC

### Task 4: pokój i wyczerpanie w obie strony

**Files:** Create `tests/engine/test_counter_peace.gd`; Modify `scripts/engine/WarManager.gd`, `scripts/engine/VictoryManager.gd`; Test `tests/engine/test_peace_offers.gd`

`_end_war` dostaje `taker_id`, czyli tego, kto anektował. Liczy się tylko przy `annexed > 0`.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/engine/test_counter_peace.gd b/tests/engine/test_counter_peace.gd
new file mode 100644
index 0000000..2f668d8
--- /dev/null
+++ b/tests/engine/test_counter_peace.gd
@@ -0,0 +1,96 @@
+extends GutTest
+
+# Spec 23 etap 7a: pokój i wyczerpanie, gdy okupuje obrońca.
+const GameStateScript := preload("res://scripts/engine/GameState.gd")
+const SLAVS := "slavic_paganism"
+const EAST := "eastern_christianity"
+
+var wm := WarManager.new()
+
+func _state(player_id: String = "islam") -> Node:
+	var gs: Node = GameStateScript.new()
+	autofree(gs)
+	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
+	gs.initialize(player_id, ReligionLoader.with_provinces(
+		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
+	for religion: Religion in gs.all_religions():
+		religion.prestige = 100
+	return gs
+
+# Obrońca okupuje podane prowincje napastnika po wygranych bitwach.
+func _war(gs: Node, occupied: Array[String], attacker_id: String = SLAVS, defender_id: String = EAST) -> War:
+	var war := War.new()
+	war.attacker_id = attacker_id
+	war.defender_id = defender_id
+	war.state = "BATTLING"
+	war.battles_lost = maxi(1, occupied.size())
+	war.counter_provinces = occupied
+	gs.active_wars.append(war)
+	return war
+
+func _owner(gs: Node, province_id: String) -> String:
+	return gs.province_graph.get_province(province_id).owner
+
+func _prestige(gs: Node) -> Array[int]:
+	return [gs.get_religion(SLAVS).prestige, gs.get_religion(EAST).prestige]
+
+func test_the_defender_annexes_and_gets_the_winners_prestige() -> void:
+	# [okupowane, nagroda obrońcy]
+	for row: Array in [[["panonia"], 30], [["panonia", "morawy"], 40], [["panonia", "morawy", "gardariki", "kijow"], 50]]:
+		var gs := _state()
+		var occupied: Array[String] = []
+		occupied.assign(row[0])
+		var war := _war(gs, occupied)
+		var terms := wm.annexation_terms(war, gs)
+		var forecast: Array[int] = [wm.peace_prestige_change(war, terms, SLAVS, gs), wm.peace_prestige_change(war, terms, EAST, gs)]
+		assert_eq(forecast, [-WarManager.PROVINCE_LOSS_PRESTIGE, row[1]] as Array[int], str(row))
+		assert_true(wm.conclude_peace(war, terms, gs))
+		for id: String in occupied:
+			assert_eq(_owner(gs, id), EAST)
+		assert_eq(_prestige(gs), [100 + forecast[0], 100 + forecast[1]] as Array[int], "nagroda zwycięzcy zamiast nagrody za obronę")
+		assert_eq(war.outcome, "WIN")
+
+func test_the_annexation_event_names_who_lost_and_who_gained() -> void:
+	var gs := _state()
+	wm.conclude_peace(_war(gs, ["panonia"]), {"annexation": {"provinces": ["panonia"], "policy": "nawracaj"}}, gs)
+	var event: Dictionary = gs.turn_events.filter(func(e: Dictionary) -> bool: return e["kind"] == "annexed")[0]
+	assert_eq([event["from_id"], event["to_id"], event["province_id"]], [SLAVS, EAST, "panonia"])
+
+func test_assimilation_shifts_the_religion_that_annexed() -> void:
+	var gs := _state()
+	var before: Array[float] = [gs.get_religion(SLAVS).get_axis("C"), gs.get_religion(EAST).get_axis("C")]
+	wm.conclude_peace(_war(gs, ["panonia"]), {"annexation": {"provinces": ["panonia"], "policy": "zasymiluj"}}, gs)
+	assert_eq(gs.get_religion(SLAVS).get_axis("C"), before[0])
+	assert_eq(gs.get_religion(EAST).get_axis("C"), before[1] + WarManager.ASYMILACJA_AXIS_C_DELTA)
+
+func test_white_peace_with_an_occupying_defender_is_a_won_defence() -> void:
+	var gs := _state()
+	wm.conclude_peace(_war(gs, ["panonia"]), {}, gs)
+	assert_eq(_owner(gs, "panonia"), SLAVS)
+	assert_eq(_prestige(gs), [100, 100 + WarManager.DEFENSE_PRESTIGE] as Array[int])
+
+func test_an_exhausted_attacker_loses_what_the_defender_occupies() -> void:
+	var gs := _state()
+	wm.force_loss(_war(gs, ["panonia"]), SLAVS, gs)
+	assert_eq(_owner(gs, "panonia"), EAST)
+	assert_eq(gs.pending_defeat_events[0].religion_id, SLAVS)
+	assert_eq(gs.pending_defeat_events[0].lost_provinces, ["panonia"] as Array[String])
+	assert_eq(_prestige(gs), [100 - WarManager.PROVINCE_LOSS_PRESTIGE, 130] as Array[int])
+
+func test_an_exhausted_defender_loses_its_occupation() -> void:
+	var gs := _state()
+	wm.force_loss(_war(gs, ["panonia"]), EAST, gs)
+	assert_eq(_owner(gs, "panonia"), SLAVS)
+	assert_eq(gs.pending_defeat_events[0].lost_provinces, [] as Array[String])
+	assert_eq(_prestige(gs), [100, 100] as Array[int])
+
+# Słowianie jako obrońca: aneksja to wygrana wojna; jako napastnik, który stracił ziemię, niczego nie wygrali.
+func test_a_counter_annexation_secures_the_homeland_of_the_winner_only() -> void:
+	var gs := _state()
+	wm.conclude_peace(_war(gs, ["tracja"], EAST, SLAVS), {"annexation": {"provinces": ["tracja"], "policy": "nawracaj"}}, gs)
+	assert_true(gs.get_religion(SLAVS).homeland_secured)
+	assert_false(gs.get_religion(EAST).homeland_secured)
+	gs = _state()
+	wm.conclude_peace(_war(gs, ["panonia"]), {"annexation": {"provinces": ["panonia"], "policy": "nawracaj"}}, gs)
+	assert_false(gs.get_religion(SLAVS).homeland_secured)
+	assert_true(gs.get_religion(EAST).homeland_secured)
diff --git a/tests/engine/test_peace_offers.gd b/tests/engine/test_peace_offers.gd
index c49c8bd..8b64a47 100644
--- a/tests/engine/test_peace_offers.gd
+++ b/tests/engine/test_peace_offers.gd
@@ -55,14 +55,21 @@ func test_npc_accepts_white_peace_above_40_and_annexation_above_60() -> void:
 	assert_eq(gs.province_graph.get_province("tracja").owner, "slavic_paganism")
 	assert_eq(gs.active_wars.size(), 0)
 
-func test_only_the_attacker_can_demand_occupied_provinces() -> void:
+func test_only_the_occupying_side_can_demand_provinces() -> void:
 	var gs := _state("eastern_christianity")
 	var wm := WarManager.new()
 	var war := _war(gs)
-	assert_eq(wm.peace_block_reason(war, "eastern_christianity", wm.annexation_terms(war, gs), gs), "not_attacker")
+	assert_eq(wm.peace_block_reason(war, "eastern_christianity", wm.annexation_terms(war, gs), gs), "no_occupation")
 	assert_eq(wm.peace_block_reason(war, "islam", {}, gs), "invalid")
 	war.contested_provinces.clear()
 	assert_eq(wm.peace_block_reason(war, "slavic_paganism", wm.annexation_terms(war, gs), gs), "no_occupation")
+	war.counter_provinces = ["panonia"]
+	var annex := wm.annexation_terms(war, gs)
+	assert_eq(wm.peace_block_reason(war, "slavic_paganism", annex, gs), "no_occupation", "okupuje obrońca")
+	gs.get_religion("slavic_paganism").war_weariness = 60.0
+	assert_eq(wm.peace_block_reason(war, "eastern_christianity", annex, gs), "refused", "ten sam próg co dla obrońcy")
+	gs.get_religion("slavic_paganism").war_weariness = 61.0
+	assert_eq(wm.peace_block_reason(war, "eastern_christianity", annex, gs), "")
 
 func test_npc_without_provinces_accepts_any_peace() -> void:
 	var gs := _state("slavic_paganism")
```

- [ ] **Step 2: FAIL.** `godot --headless --path . --import`, potem oba pliki. Oczekiwane: nie przechodzą `test_only_the_occupying_side_can_demand_provinces` oraz sześć z siedmiu testów `test_counter_peace.gd`; przechodzi tylko `test_white_peace_with_an_occupying_defender_is_a_won_defence`.
- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/VictoryManager.gd b/scripts/engine/VictoryManager.gd
index 13b6cc4..21cc939 100644
--- a/scripts/engine/VictoryManager.gd
+++ b/scripts/engine/VictoryManager.gd
@@ -255,14 +255,18 @@ func _was_fought(war: War) -> bool:
 	return war.battles_won + war.battles_lost > 0
 
 # Spec 23: wygrana wojna. loser_id == "" przy pokoju bez wymuszonej porażki.
-# Bez bitwy nie liczy się ani obrona, ani wymuszona porażka obrońcy.
-func record_war_result(war: War, loser_id: String, annexed: int, state: Node) -> void:
-	var defender: Religion = state.get_religion(war.defender_id)
-	if defender != null and is_defense_won(war, loser_id, annexed):
-		defender.homeland_secured = true
-	var attacker: Religion = state.get_religion(war.attacker_id)
-	if attacker != null and loser_id != war.attacker_id and (annexed > 0 or (_was_fought(war) and loser_id == war.defender_id)):
-		attacker.homeland_secured = true
+# Wygrywa ten, kto anektował; bez aneksji obrońca, który nie padł, albo napastnik po klęsce obrońcy (oba po bitwie).
+func record_war_result(war: War, loser_id: String, taker_id: String, annexed: int, state: Node) -> void:
+	var winner_id := ""
+	if annexed > 0:
+		winner_id = taker_id
+	elif is_defense_won(war, loser_id, annexed):
+		winner_id = war.defender_id
+	elif _was_fought(war) and loser_id == war.defender_id:
+		winner_id = war.attacker_id
+	var winner: Religion = state.get_religion(winner_id)
+	if winner != null:
+		winner.homeland_secured = true
 
 func _is_in_schism_grace(religion: Religion, state: Node) -> bool:
 	return religion.parent_religion_id != "" \
diff --git a/scripts/engine/WarManager.gd b/scripts/engine/WarManager.gd
index 55eef10..20d4de7 100644
--- a/scripts/engine/WarManager.gd
+++ b/scripts/engine/WarManager.gd
@@ -280,7 +280,7 @@ func player_decides(religion_id: String, state: Node) -> bool:
 	return religion_id == state.player_religion_id and state.get_religion(religion_id).defeated_at_turn == -1
 
 # "" = można zaproponować (NPC się zgodzi albo gracz dostanie propozycję); inaczej "game_over"
-# | "war_ended" | "invalid" | "not_attacker" | "no_occupation" | "cooldown" | "refused".
+# | "war_ended" | "invalid" | "no_occupation" | "cooldown" | "refused".
 func peace_block_reason(war: War, proposer_id: String, terms: Dictionary, state: Node) -> String:
 	if state.is_game_over():
 		return "game_over"
@@ -288,12 +288,11 @@ func peace_block_reason(war: War, proposer_id: String, terms: Dictionary, state:
 		return "war_ended"
 	if proposer_id != war.attacker_id and proposer_id != war.defender_id:
 		return "invalid"
-	if terms.has("annexation"):
-		if proposer_id != war.attacker_id:
-			return "not_attacker"
-		if demanded_provinces(war, terms, state).is_empty():
-			return "no_occupation"
-	var other_id := war.defender_id if proposer_id == war.attacker_id else war.attacker_id
+	# Prowincji może żądać tylko strona, która je okupuje, więc to ona będzie nowym właścicielem.
+	if terms.has("annexation") and (proposer_id != occupier_id(war, state) \
+			or demanded_provinces(war, terms, state).is_empty()):
+		return "no_occupation"
+	var other_id := war.other_side(proposer_id)
 	if player_decides(other_id, state):
 		return "cooldown" if state.current_turn < war.next_peace_offer_turn else ""
 	return "" if _npc_accepts_peace(other_id, terms, state) else "refused"
@@ -302,7 +301,7 @@ func peace_block_reason(war: War, proposer_id: String, terms: Dictionary, state:
 func propose_peace(war: War, proposer_id: String, terms: Dictionary, state: Node) -> bool:
 	if peace_block_reason(war, proposer_id, terms, state) != "":
 		return false
-	var other_id := war.defender_id if proposer_id == war.attacker_id else war.attacker_id
+	var other_id := war.other_side(proposer_id)
 	if not player_decides(other_id, state):
 		return conclude_peace(war, terms, state)
 	var offer := PeaceOffer.new()
@@ -344,11 +343,12 @@ func conclude_peace(war: War, terms: Dictionary, state: Node) -> bool:
 	if war.state == "ENDED":
 		return false
 	var annexed := 0
+	var taker_id := occupier_id(war, state)
 	if terms.has("annexation"):
 		var ann: Dictionary = terms["annexation"]
 		var provinces: Array = ann.get("provinces", [])
 		var policy: String = ann.get("policy", "nawracaj")
-		annexed = _apply_annexation(war, provinces, policy, state)
+		annexed = _apply_annexation(war, taker_id, provinces, policy, state)
 	if terms.has("forced_council"):
 		var fc: Dictionary = terms["forced_council"]
 		var axis: String = fc.get("axis", "")
@@ -358,13 +358,13 @@ func conclude_peace(war: War, terms: Dictionary, state: Node) -> bool:
 		var ce: Dictionary = terms["clergy_extermination"]
 		var faction_id: String = ce.get("faction_id", "")
 		_apply_clergy_extermination(war, faction_id, state)
-	_end_war(war, "WIN" if annexed > 0 else "DRAW", "", annexed, state)
+	_end_war(war, "WIN" if annexed > 0 else "DRAW", "", taker_id, annexed, state)
 	return true
 
 # Jedyne miejsce, w którym kończy się wojna, więc nagrody i flagi zwycięstwa liczą się dokładnie raz.
-# loser_id == "" przy pokoju bez wymuszonej porażki.
-# Okupacja nie zmieniała właściciela, więc bez aneksji prowincje po prostu zostają u obrońcy.
-func _end_war(war: War, outcome: String, loser_id: String, annexed: int, state: Node) -> void:
+# loser_id == "" przy pokoju bez wymuszonej porażki; taker_id liczy się tylko przy annexed > 0.
+# Okupacja nie zmieniała właściciela, więc bez aneksji prowincje po prostu zostają u niego.
+func _end_war(war: War, outcome: String, loser_id: String, taker_id: String, annexed: int, state: Node) -> void:
 	war.state = "ENDED"
 	war.outcome = outcome
 	state.active_wars.erase(war)
@@ -373,24 +373,22 @@ func _end_war(war: War, outcome: String, loser_id: String, annexed: int, state:
 		if offer.war == war:
 			state.pending_peace_offers.erase(offer)
 	state.record_event("war_ended", war.attacker_id, war.defender_id)
-	VictoryManager.new().record_war_result(war, loser_id, annexed, state)
-	_award_war_prestige(war, loser_id, annexed, state)
-
-func _award_war_prestige(war: War, loser_id: String, annexed: int, state: Node) -> void:
-	_change_war_prestige(war.attacker_id, war.defender_id, _war_prestige(war, war.attacker_id, loser_id, annexed), state)
-	_change_war_prestige(war.defender_id, war.attacker_id, _war_prestige(war, war.defender_id, loser_id, annexed), state)
+	VictoryManager.new().record_war_result(war, loser_id, taker_id, annexed, state)
+	for side_id: String in [war.attacker_id, war.defender_id]:
+		_change_war_prestige(side_id, war.other_side(side_id), _war_prestige(war, side_id, loser_id, taker_id, annexed), state)
 
-# Nagroda albo strata jednej strony za wynik wojny.
-func _war_prestige(war: War, religion_id: String, loser_id: String, annexed: int) -> int:
-	if religion_id == war.attacker_id:
-		return 0 if annexed == 0 else mini(WIN_PRESTIGE_MAX, WIN_PRESTIGE + WIN_PRESTIGE_PER_PROVINCE * annexed)
+# Nagroda albo strata jednej strony za wynik wojny. Zdobywca dostaje nagrodę za zwycięstwo w obu rolach;
+# nagroda za obronę jest dla obrońcy, który nic nie stracił i nic nie zdobył.
+func _war_prestige(war: War, religion_id: String, loser_id: String, taker_id: String, annexed: int) -> int:
 	if annexed > 0:
-		return -PROVINCE_LOSS_PRESTIGE
-	return DEFENSE_PRESTIGE if VictoryManager.new().is_defense_won(war, loser_id, annexed) else 0
+		return mini(WIN_PRESTIGE_MAX, WIN_PRESTIGE + WIN_PRESTIGE_PER_PROVINCE * annexed) if religion_id == taker_id \
+				else -PROVINCE_LOSS_PRESTIGE
+	return DEFENSE_PRESTIGE if religion_id == war.defender_id \
+			and VictoryManager.new().is_defense_won(war, loser_id, annexed) else 0
 
 # Prognoza dla UI: o ile zmieni się prestiż tej strony, jeśli pokój na tych warunkach stanie teraz.
 func peace_prestige_change(war: War, terms: Dictionary, religion_id: String, state: Node) -> int:
-	var delta := _war_prestige(war, religion_id, "", demanded_provinces(war, terms, state).size())
+	var delta := _war_prestige(war, religion_id, "", occupier_id(war, state), demanded_provinces(war, terms, state).size())
 	return maxi(delta, -state.get_religion(religion_id).prestige)
 
 # Zdarzenie podaje faktyczną zmianę: prestiż nie spada poniżej zera.
@@ -403,16 +401,16 @@ func _change_war_prestige(religion_id: String, opponent_id: String, delta: int,
 	if religion.prestige != before:
 		state.record_event("war_prestige", religion_id, opponent_id, "", religion.prestige - before)
 
-func _apply_annexation(war: War, province_ids: Array, policy: String, state: Node) -> int:
-	var attacker: Religion = state.get_religion(war.attacker_id)
+func _apply_annexation(war: War, taker_id: String, province_ids: Array, policy: String, state: Node) -> int:
+	var taker: Religion = state.get_religion(taker_id)
 	var taken := 0
-	var occupied := occupied_provinces(war, state)
+	var occupied := provinces_occupied_by(war, taker_id, state)
 	for province_id in province_ids:
 		if not occupied.has(province_id):
-			continue  # tylko okupowane i nadal należące do obrońcy
+			continue  # tylko okupowane i nadal należące do przeciwnika
 		var province: Province = state.province_graph.get_province(province_id)
-		province.change_owner(war.attacker_id)
-		state.record_event("annexed", war.defender_id, war.attacker_id, province_id)
+		province.change_owner(taker_id)
+		state.record_event("annexed", war.other_side(taker_id), taker_id, province_id)
 		taken += 1
 		match policy:
 			"wypedz":
@@ -420,8 +418,8 @@ func _apply_annexation(war: War, province_ids: Array, policy: String, state: Nod
 			"nawracaj":
 				pass  # zostaje populacja i pressure
 			"zasymiluj":
-				if attacker != null:
-					attacker.shift_axis("C", ASYMILACJA_AXIS_C_DELTA)
+				if taker != null:
+					taker.shift_axis("C", ASYMILACJA_AXIS_C_DELTA)
 	return taken
 
 func _apply_forced_council(war: War, axis: String, delta: float, state: Node) -> void:
@@ -447,13 +445,11 @@ func _apply_clergy_extermination(war: War, faction_id: String, state: Node) -> v
 func force_loss(war: War, loser_id: String, state: Node) -> void:
 	if war.state == "ENDED":
 		return
-	# Spec 23: po klęsce obrońcy atakujący bierze okupację; po klęsce atakującego okupacja przepada.
-	var lost: Array[String] = []
-	if loser_id == war.defender_id:
-		lost = occupied_provinces(war, state)
-	var annexed := _apply_annexation(war, lost, "nawracaj", state)
-	_end_war(war, "LOSS", loser_id, annexed, state)
-	var winner_id: String = war.defender_id if loser_id == war.attacker_id else war.attacker_id
+	# Spec 23: zwycięzca bierze to, co okupuje; okupacja pokonanego przepada.
+	var winner_id := war.other_side(loser_id)
+	var lost := provinces_occupied_by(war, winner_id, state)
+	var annexed := _apply_annexation(war, winner_id, lost, "nawracaj", state)
+	_end_war(war, "LOSS", loser_id, winner_id, annexed, state)
 	var ev := DefeatEvent.new()
 	ev.religion_id = loser_id
 	ev.opponent_id = winner_id
```

- [ ] **Step 4:** `TEST` — PASS, 88 / 1333. `grep -rn not_attacker scripts tests` — brak wyników.
- [ ] **Step 5: commit.** `git add scripts/engine/WarManager.gd scripts/engine/VictoryManager.gd tests/engine/test_peace_offers.gd tests/engine/test_counter_peace.gd tests/engine/test_counter_peace.gd.uid`, commit `feat: aneksja i nagroda zwycięzcy także dla obrońcy (spec 23)`.

### Task 5: NPC odbija i kontratakuje

**Files:** Modify `scripts/engine/TurnManager.gd`, `scripts/engine/AIManager.gd`; Test `tests/engine/test_ai_manager.gd`, `test_turn_manager.gd`, `test_war_attack.gd`, `test_counter_peace.gd`, `test_defeat_theology.gd`, `test_war_reachability.gd`

Od tego zadania zmienia się przebieg prawdziwych partii. Pokój proponuje najpierw okupant: gdyby zaczynał napastnik, jego biały pokój zabierałby aneksję obrońcy, który okupuje i ma zmęczenie powyżej 40.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/engine/test_ai_manager.gd b/tests/engine/test_ai_manager.gd
index cb3e3da..9ca124d 100644
--- a/tests/engine/test_ai_manager.gd
+++ b/tests/engine/test_ai_manager.gd
@@ -435,3 +435,25 @@ func test_compose_peace_terms_empty_when_no_contested() -> void:
 	var ai := AIManagerScript.new()
 	assert_eq(ai.compose_peace_terms(war, "islam", gs), {}, "Attacker no contested → empty")
 	assert_eq(ai.compose_peace_terms(war, "eastern_christianity", gs), {}, "Defender → empty")
+
+# === Spec 23 etap 7a: pokój zależy od tego, kto okupuje, nie od roli ===
+
+func test_an_occupying_defender_demands_annexation_at_once() -> void:
+	var gs := _make_state()
+	var ai := AIManagerScript.new()
+	var war := _make_war("islam", "eastern_christianity", "BATTLING")
+	war.counter_provinces = ["mezopotamia"]
+	gs.get_religion("eastern_christianity").war_weariness = 0.0
+	assert_true(ai.should_offer_peace(war, "eastern_christianity", gs))
+	assert_eq(ai.compose_peace_terms(war, "eastern_christianity", gs)["annexation"]["provinces"], ["mezopotamia"] as Array[String])
+
+func test_an_attacker_whose_land_is_occupied_only_asks_for_white_peace() -> void:
+	var gs := _make_state()
+	var ai := AIManagerScript.new()
+	var war := _make_war("islam", "eastern_christianity", "BATTLING")
+	war.counter_provinces = ["mezopotamia"]
+	gs.get_religion("islam").war_weariness = 70.0
+	assert_false(ai.should_offer_peace(war, "islam", gs), "cudza okupacja nie jest zdobyczą")
+	gs.get_religion("islam").war_weariness = 71.0
+	assert_true(ai.should_offer_peace(war, "islam", gs))
+	assert_eq(ai.compose_peace_terms(war, "islam", gs), {})
diff --git a/tests/engine/test_counter_peace.gd b/tests/engine/test_counter_peace.gd
index 2f668d8..b504db0 100644
--- a/tests/engine/test_counter_peace.gd
+++ b/tests/engine/test_counter_peace.gd
@@ -94,3 +94,63 @@ func test_a_counter_annexation_secures_the_homeland_of_the_winner_only() -> void
 	wm.conclude_peace(_war(gs, ["panonia"]), {"annexation": {"provinces": ["panonia"], "policy": "nawracaj"}}, gs)
 	assert_false(gs.get_religion(SLAVS).homeland_secured)
 	assert_true(gs.get_religion(EAST).homeland_secured)
+
+class QuietAI extends AIManager:
+	func should_dispatch_scholar(_religion: Religion) -> bool:
+		return false
+	func should_attack_in_war(_striker: Religion, _war: War) -> bool:
+		return false
+	func choose_war_target(_state: Node, _attacker: Religion, _only_id: String = "") -> Dictionary:
+		return {}
+
+# Od okupacji do zmiany właściciela w prawdziwym rozliczeniu tury, bez udziału gracza.
+func test_npc_defender_annexes_when_the_attacker_gets_tired() -> void:
+	var gs := _state()
+	var war := _war(gs, ["panonia"])
+	var tm := TurnManager.new()
+	tm.set_ai_override(QuietAI.new())
+	tm.process_turn(gs)
+	assert_eq(war.state, "BATTLING", "napastnik nie jest zmęczony")
+	gs.get_religion(SLAVS).war_weariness = WarManager.ACCEPT_ANNEXATION_WEARINESS	# w turze jeszcze urośnie
+	tm.process_turn(gs)
+	assert_eq(war.state, "ENDED")
+	assert_eq(_owner(gs, "panonia"), EAST)
+
+# Oba warunki naraz: napastnik chce już białego pokoju, a obrońca by go przyjął. Pierwszeństwo ma okupant.
+func test_the_occupier_proposes_before_the_other_side_can_ask_for_white_peace() -> void:
+	var gs := _state()
+	var war := _war(gs, ["panonia"])
+	gs.get_religion(SLAVS).war_weariness = AIManager.AI_PEACE_ATTACKER_WEARINESS_GIVE_UP + 5.0
+	gs.get_religion(EAST).war_weariness = WarManager.ACCEPT_WHITE_PEACE_WEARINESS + 5.0
+	assert_eq(wm.peace_block_reason(war, SLAVS, {}, gs), "", "biały pokój też byłby możliwy")
+	var tm := TurnManager.new()
+	tm.set_ai_override(QuietAI.new())
+	tm._npc_offer_peace(gs)
+	assert_eq(war.state, "ENDED")
+	assert_eq(_owner(gs, "panonia"), EAST)
+
+func test_an_npc_defender_offers_the_player_peace_with_annexation() -> void:
+	var gs := _state(SLAVS)
+	var war := _war(gs, ["panonia"])
+	var tm := TurnManager.new()
+	tm.set_ai_override(QuietAI.new())
+	tm.process_turn(gs)
+	assert_eq(gs.pending_peace_offers.size(), 1)
+	assert_eq(gs.pending_peace_offers[0].from_id, EAST)
+	assert_eq(_owner(gs, "panonia"), SLAVS, "czeka na odpowiedź")
+	assert_true(wm.answer_peace_offer(gs.pending_peace_offers[0], true, gs))
+	assert_eq(_owner(gs, "panonia"), EAST)
+	assert_eq(war.state, "ENDED")
+
+# Gracz może odbić ziemię, zanim odpowie; żądanie traci wtedy ważność.
+func test_a_recapture_voids_the_demand() -> void:
+	var gs := _state(SLAVS)
+	var war := _war(gs, ["panonia"])
+	assert_true(wm.propose_peace(war, EAST, wm.annexation_terms(war, gs), gs))
+	gs.get_religion(SLAVS).prestige = 100000000
+	var rng := RandomNumberGenerator.new()
+	rng.seed = 1
+	assert_true(wm.attack_province(war, SLAVS, "panonia", gs, rng)["victory"])
+	assert_false(wm.answer_peace_offer(gs.pending_peace_offers[0], true, gs))
+	assert_eq(_owner(gs, "panonia"), SLAVS)
+	assert_eq(war.state, "BATTLING")
diff --git a/tests/engine/test_defeat_theology.gd b/tests/engine/test_defeat_theology.gd
index ab4754c..23c3a07 100644
--- a/tests/engine/test_defeat_theology.gd
+++ b/tests/engine/test_defeat_theology.gd
@@ -51,6 +51,11 @@ func test_nobody_declares_war_on_an_exhausted_defender() -> void:
 	assert_true(AIManager.new().should_declare_war(slavs, east, gs))
 	assert_not_null(wm.declare_war(slavs.id, east.id, "border_dispute", gs))
 
+# Bada same klęski z wyczerpania, bez utraty ziemi w kontrataku.
+class NoStrikesAI extends AIManager:
+	func should_attack_in_war(_striker: Religion, _war: War) -> bool:
+		return false
+
 # Cała pętla przez silnik tury: wojna, klęska, teologia klęski, próba następnej wojny.
 func test_player_cannot_farm_defeats_one_after_another() -> void:
 	var gs := _state("islam")
@@ -59,7 +64,7 @@ func test_player_cannot_farm_defeats_one_after_another() -> void:
 	var turns := TurnManager.new()
 	var rng := RandomNumberGenerator.new()
 	rng.seed = 1
-	turns.set_ai_override(AIManager.new(rng))
+	turns.set_ai_override(NoStrikesAI.new(rng))
 	player.war_weariness = _exhaustion_limit() - 1.0
 	assert_not_null(wm.declare_war("islam", "zoroastrianism", "border_dispute", gs), "tuż pod progiem wolno")
 	for _i in range(WarManager.MOBILIZATION_TURNS + 2):
diff --git a/tests/engine/test_turn_manager.gd b/tests/engine/test_turn_manager.gd
index 97096fd..58470f7 100644
--- a/tests/engine/test_turn_manager.gd
+++ b/tests/engine/test_turn_manager.gd
@@ -376,19 +376,60 @@ func test_npc_attacker_attacks_during_battling_state() -> void:
 	var after_battles: int = war.battles_won + war.battles_lost
 	assert_gt(after_battles, initial_battles, "NPC attacker wykonał >=1 attack")
 
-func test_npc_does_not_attack_when_player_is_attacker() -> void:
+func test_npc_defender_strikes_back_but_nobody_strikes_for_the_player() -> void:
+	# Gracz (islam) jest w obu wojnach: raz napada, raz się broni. Mezopotamia graniczy z Lewantem.
+	for player_attacks: bool in [true, false]:
+		var tm := TurnManager.new()
+		tm.set_ai_override(AIManager.new(RandomNumberGenerator.new()))
+		var gs := _make_state()
+		var war := _make_npc_attacker_war(gs, "islam" if player_attacks else "eastern_christianity",
+			"eastern_christianity" if player_attacks else "islam")
+		tm._npc_attack_wars(gs)
+		assert_eq(war.battles_won + war.battles_lost, 1, "jedna bitwa, NPC")
+		assert_eq(war.last_strike_turn, {"eastern_christianity": gs.current_turn})
+
+func test_both_npc_sides_strike_in_one_turn() -> void:
+	var gs := _make_state()
+	var war := _make_npc_attacker_war(gs, "slavic_paganism", "eastern_christianity")
+	for id: String in ["slavic_paganism", "eastern_christianity"]:
+		gs.get_religion(id).prestige = 1000000
+	var tm := TurnManager.new()
+	tm.set_ai_override(AIManager.new(RandomNumberGenerator.new()))
+	tm._npc_attack_wars(gs)
+	assert_eq(war.battles_won + war.battles_lost, 2)
+	assert_eq(war.last_strike_turn.size(), 2)
+
+class OrderAI extends AIManager:
+	var asked: Array[String] = []
+	func should_attack_in_war(striker: Religion, _war: War) -> bool:
+		asked.append(striker.id)
+		return false
+
+# Od kolejności zależy, czy obrońca może odbić prowincję w rozliczeniu, w którym ją stracił.
+func test_the_attacker_strikes_before_the_defender() -> void:
+	var gs := _make_state()
+	_make_npc_attacker_war(gs, "slavic_paganism", "eastern_christianity")
+	_make_npc_attacker_war(gs, "eastern_christianity", "zoroastrianism")
+	var ai := OrderAI.new()
 	var tm := TurnManager.new()
-	var gs := _make_state()  # player = islam
-	# Player (islam) atakuje Eastern. NPC powinno skipnąć tę wojnę.
+	tm.set_ai_override(ai)
+	tm._npc_attack_wars(gs)
+	assert_eq(ai.asked, ["slavic_paganism", "eastern_christianity", "eastern_christianity", "zoroastrianism"] as Array[String])
+
+func test_npc_defender_recaptures_before_it_counterattacks() -> void:
+	var gs := _make_state()
 	var war := _make_npc_attacker_war(gs, "islam", "eastern_christianity")
-	# Pin NPC prestige=0 by isolation.
-	for r: Religion in gs.all_religions():
-		if r.id != gs.player_religion_id:
-			r.prestige = 0
-	var initial_battles: int = war.battles_won + war.battles_lost
-	tm.process_turn(gs)
-	var after_battles: int = war.battles_won + war.battles_lost
-	assert_eq(after_battles, initial_battles, "Player attacker -> AI skip -> no battles")
+	war.contested_provinces = ["lewant"]
+	gs.get_religion("eastern_christianity").prestige = 100000000
+	var tm := TurnManager.new()
+	tm.set_ai_override(AIManager.new(RandomNumberGenerator.new()))
+	tm._npc_attack_wars(gs)
+	assert_eq(war.contested_provinces, [] as Array[String])
+	assert_eq(war.counter_provinces, [] as Array[String], "najpierw odbicie")
+	for i in WarManager.OCCUPATION_TURNS:
+		gs.advance_turn()
+		tm._npc_attack_wars(gs)
+	assert_eq(war.counter_provinces, ["mezopotamia"] as Array[String], "po umocnieniu kontratak")
 
 func test_npc_does_not_attack_during_mobilizing_state() -> void:
 	var tm := TurnManager.new()
diff --git a/tests/engine/test_war_attack.gd b/tests/engine/test_war_attack.gd
index 76d780a..29ba3d5 100644
--- a/tests/engine/test_war_attack.gd
+++ b/tests/engine/test_war_attack.gd
@@ -98,6 +98,7 @@ func test_npc_attack_uses_the_injected_rng() -> void:
 			war.resting_until.clear()
 			war.contested_provinces.clear()
 			var won := war.battles_won
+			war.last_strike_turn["eastern_christianity"] = gs.current_turn	# badamy tylko napastnika
 			tm._npc_attack_wars(gs)
 			gs.advance_turn()
 			battles.append(war.battles_won > won)
diff --git a/tests/engine/test_war_reachability.gd b/tests/engine/test_war_reachability.gd
index 9bac9d5..c87897d 100644
--- a/tests/engine/test_war_reachability.gd
+++ b/tests/engine/test_war_reachability.gd
@@ -1,10 +1,15 @@
 extends GutTest
 
 # Spec 23 etap 3: każda religia może zdobyć prowincję, używając tylko akcji dostępnych w UI.
+# Od etapu 7a to nie jest pewne: obrońca odbija ziemię, więc liczy się wybór słabszego sąsiada, żądanie aneksji
+# zaraz po wygranej i szczęście. Test sprawdza możliwość: co najmniej jeden seed z MAX_SEEDS.
+# Jest kruchy: Słowianom udaje się dopiero z seedem 20, więc zmiana reguł albo kolejności losowań może go zepsuć
+# bez błędu w kodzie. Wtedy najpierw zmierz trudność podboju na wielu seedach, a dopiero potem zmieniaj MAX_SEEDS.
 const GameStateScript := preload("res://scripts/engine/GameState.gd")
 const PLAYABLE: Array[String] = ["islam", "western_christianity", "eastern_christianity",
 	"zoroastrianism", "coptic_christianity", "arabian_paganism", "slavic_paganism"]
 const MAX_TURNS := 40
+const MAX_SEEDS := 30
 
 func _new_game(player_id: String) -> Node:
 	var gs: Node = GameStateScript.new()
@@ -14,39 +19,70 @@ func _new_game(player_id: String) -> Node:
 	autofree(gs)
 	return gs
 
+# Napastnik i obrońca: uderza tam, gdzie ma największą szansę, i od razu żąda okupowanych prowincji.
 func _player_turn(gs: Node, rng: RandomNumberGenerator) -> void:
 	var wm := WarManager.new()
 	var player: Religion = gs.get_player_religion()
-	var fighting := false
+	var attacking := false
 	for war: War in gs.active_wars.duplicate():
-		if war.attacker_id != player.id:
+		if not war.has_side(player.id):
 			continue
-		fighting = true
+		attacking = attacking or war.attacker_id == player.id
 		if wm.propose_peace(war, player.id, wm.annexation_terms(war, gs), gs):
 			continue
-		var targets := wm.attackable_provinces(war, player.id, gs)
-		if not targets.is_empty():
-			wm.attack_province(war, player.id, targets[0], gs, rng)
-	if fighting:
+		var target_id := _best_target(war, gs)
+		if target_id != "":
+			wm.attack_province(war, player.id, target_id, gs, rng)
+			wm.propose_peace(war, player.id, wm.annexation_terms(war, gs), gs)
+	if attacking:
 		return
+	var best_war: War = null
+	var best_chance := 0.0
 	for other: Religion in gs.all_religions():
 		var cbs := wm.declarable_casus_belli(player, other, gs)
-		if wm.shares_border(player.id, other.id, gs) and not cbs.is_empty():
-			wm.declare_war(player.id, other.id, cbs[0], gs)
-			return
+		if cbs.is_empty() or not wm.shares_border(player.id, other.id, gs):
+			continue
+		var war := War.new()	# tylko do oceny szans
+		war.attacker_id = player.id
+		war.defender_id = other.id
+		war.casus_belli = cbs[0]
+		war.state = "BATTLING"
+		var target_id := _best_target(war, gs)
+		if target_id != "" and wm.win_chance(war, player.id, target_id, gs) > best_chance:
+			best_chance = wm.win_chance(war, player.id, target_id, gs)
+			best_war = war
+	if best_war != null:
+		wm.declare_war(player.id, best_war.defender_id, best_war.casus_belli, gs)
+
+func _best_target(war: War, gs: Node) -> String:
+	var wm := WarManager.new()
+	var player_id: String = gs.player_religion_id
+	var best := ""
+	for id: String in wm.attackable_provinces(war, player_id, gs):
+		if best == "" or wm.win_chance(war, player_id, id, gs) > wm.win_chance(war, player_id, best, gs):
+			best = id
+	return best
+
+func _turn_of_first_conquest(player_id: String, seed_value: int) -> int:
+	var gs := _new_game(player_id)
+	var rng := RandomNumberGenerator.new()
+	rng.seed = seed_value
+	var tm := TurnManager.new()
+	tm.set_ai_override(AIManager.new(rng))
+	var start: int = gs.province_graph.provinces_with_owner(player_id).size()
+	for i in MAX_TURNS:
+		_player_turn(gs, rng)
+		if gs.province_graph.provinces_with_owner(player_id).size() > start:
+			return gs.current_turn
+		tm.process_turn(gs)
+	return 0
 
 func test_every_religion_can_conquer_a_province() -> void:
 	for player_id: String in PLAYABLE:
-		var gs := _new_game(player_id)
-		var rng := RandomNumberGenerator.new()
-		rng.seed = 1
-		var tm := TurnManager.new()
-		tm.set_ai_override(AIManager.new(rng))
-		var start: int = gs.province_graph.provinces_with_owner(player_id).size()
-		for i in MAX_TURNS:
-			_player_turn(gs, rng)
-			if gs.province_graph.provinces_with_owner(player_id).size() > start:
-				break
-			tm.process_turn(gs)
-		assert_gt(gs.province_graph.provinces_with_owner(player_id).size(), start, player_id)
-		gut.p("%s: pierwsza zdobycz w turze %d" % [player_id, gs.current_turn])
+		var turn := 0
+		var seed_value := 0
+		while turn == 0 and seed_value < MAX_SEEDS:
+			seed_value += 1
+			turn = _turn_of_first_conquest(player_id, seed_value)
+		assert_gt(turn, 0, player_id)
+		gut.p("%s: pierwsza zdobycz w turze %d (seed %d)" % [player_id, turn, seed_value])
```

- [ ] **Step 2: FAIL.** Oczekiwane: nie przechodzą `test_an_occupying_defender_demands_annexation_at_once`, `test_an_attacker_whose_land_is_occupied_only_asks_for_white_peace`, `test_npc_defender_strikes_back_but_nobody_strikes_for_the_player`, `test_both_npc_sides_strike_in_one_turn`, `test_npc_defender_recaptures_before_it_counterattacks`, `test_npc_defender_annexes_when_the_attacker_gets_tired`, `test_an_npc_defender_offers_the_player_peace_with_annexation`, `test_the_occupier_proposes_before_the_other_side_can_ask_for_white_peace`, `test_the_attacker_strikes_before_the_defender`.

  Zmiany w `test_war_attack.gd`, `test_defeat_theology.gd` i `test_war_reachability.gd` przechodzą też na starym kodzie; bez nich dwa ostatnie pliki nie przeszłyby po Stepie 3.
- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/AIManager.gd b/scripts/engine/AIManager.gd
index 1041d79..40245e2 100644
--- a/scripts/engine/AIManager.gd
+++ b/scripts/engine/AIManager.gd
@@ -89,10 +89,9 @@ func choose_scholar_target(state: Node, religion: Religion) -> String:
 		return ""
 	return candidates[rng.randi() % candidates.size()]
 
-func should_attack_in_war(attacker: Religion, war: War) -> bool:
-	# Plan 19 §4.1: gating attacker AI per war.
-	# MVP: zawsze true gdy attacker żyje + war.state == BATTLING.
-	if attacker == null or attacker.defeated_at_turn != -1:
+# Jedna reguła dla napastnika i obrońcy: żywa religia NPC uderza zawsze, gdy trwają walki.
+func should_attack_in_war(striker: Religion, war: War) -> bool:
+	if striker == null or striker.defeated_at_turn != -1:
 		return false
 	if war.state != "BATTLING":
 		return false
@@ -151,15 +150,15 @@ func choose_war_target(state: Node, attacker: Religion, only_id: String = "") ->
 	return {"defender_id": best_target_id, "cb": cbs[0]}
 
 func should_offer_peace(war: War, npc_id: String, state: Node) -> bool:
-	# Plan 20 §4.4: per-role peace decision.
+	# Kto okupuje, od razu żąda aneksji; pozostali proszą o biały pokój dopiero ze zmęczenia.
 	if war.state == "ENDED":
 		return false
 	var npc: Religion = state.get_religion(npc_id)
 	if npc == null:
 		return false
+	if WarManager.new().occupier_id(war, state) == npc_id:
+		return true
 	if war.attacker_id == npc_id:
-		if WarManager.new().occupied_provinces(war, state).size() > 0:
-			return true
 		if npc.war_weariness > AI_PEACE_ATTACKER_WEARINESS_GIVE_UP:
 			return true
 		return false
@@ -168,9 +167,8 @@ func should_offer_peace(war: War, npc_id: String, state: Node) -> bool:
 	return false
 
 func compose_peace_terms(war: War, npc_id: String, state: Node) -> Dictionary:
-	# Plan 20 §4.5: terms depend on role + contested status.
 	var wm := WarManager.new()
-	if war.attacker_id == npc_id and wm.occupied_provinces(war, state).size() > 0:
+	if wm.occupier_id(war, state) == npc_id:
 		return wm.annexation_terms(war, state)
 	return {}
 
diff --git a/scripts/engine/TurnManager.gd b/scripts/engine/TurnManager.gd
index b9195f1..074f4f0 100644
--- a/scripts/engine/TurnManager.gd
+++ b/scripts/engine/TurnManager.gd
@@ -154,30 +154,32 @@ func _npc_dispatch_preachers(state: Node) -> void:
 			pm.dispatch(state, religion.id, target_id)
 
 func _npc_attack_wars(state: Node) -> void:
-	# Plan 19 §6.1: NPC attacker performs 1 attack per war per turn (gdy BATTLING).
+	# Spec 23 etap 7a: w każdej wojnie uderza raz na turę każda strona NPC. Najpierw napastnik,
+	# więc obrońca może odbić świeżo zajętą prowincję w tym samym rozliczeniu.
 	var ai := _get_ai()
 	var wm := WarManager.new()
 	for war: War in state.active_wars.duplicate():
 		if war.state != "BATTLING":
 			continue
-		if war.attacker_id == state.player_religion_id:
-			continue
-		var attacker: Religion = state.get_religion(war.attacker_id)
-		if attacker == null:
-			continue
-		if not ai.should_attack_in_war(attacker, war):
-			continue
-		var target_id: String = ai.choose_attack_target(war, war.attacker_id, state)
-		if target_id != "":
-			wm.attack_province(war, war.attacker_id, target_id, state, ai.rng)
+		for side_id: String in [war.attacker_id, war.defender_id]:
+			var striker: Religion = state.get_religion(side_id)
+			if side_id == state.player_religion_id or not ai.should_attack_in_war(striker, war):
+				continue
+			var target_id: String = ai.choose_attack_target(war, side_id, state)
+			if target_id != "":
+				wm.attack_province(war, side_id, target_id, state, ai.rng)
 
 func _npc_offer_peace(state: Node) -> void:
-	# Plan 20 §5.1 + spec 23: propozycja wymaga zgody drugiej strony. Najpierw atakujący, potem obrońca.
+	# Plan 20 §5.1 + spec 23: propozycja wymaga zgody drugiej strony. Najpierw proponuje okupant, bo biały pokój
+	# drugiej strony odebrałby mu aneksję; gdy nikt nie okupuje, najpierw napastnik.
 	# active_wars.duplicate() — zawarty pokój usuwa wojnę z tablicy.
 	var ai := _get_ai()
 	var wm := WarManager.new()
 	for war: War in state.active_wars.duplicate():
-		for side_id: String in [war.attacker_id, war.defender_id]:
+		var sides: Array[String] = [war.attacker_id, war.defender_id]
+		if wm.occupier_id(war, state) == war.defender_id:
+			sides.reverse()
+		for side_id: String in sides:
 			if wm.player_decides(side_id, state) or not ai.should_offer_peace(war, side_id, state):
 				continue
 			if wm.propose_peace(war, side_id, ai.compose_peace_terms(war, side_id, state), state):
```

- [ ] **Step 4:** `TEST` — PASS, 88 / 1342. Jeśli `test_full_game.gd` nie przechodzi, zatrzymaj się i zgłoś.
- [ ] **Step 5: commit.** `git add` plików z „Files”, commit `feat: zaatakowany NPC odbija prowincje i kontratakuje (spec 23)`.

## Chunk 4: UI

### Task 6: `Odbij` i `Kontratakuj` na mapie

**Files:** Modify `scripts/ui/map/ProvinceActions.gd`, `scripts/ui/map/ProvinceDetailPanel.gd`; Test `tests/ui/test_province_war_actions.gd`

Panel własnej prowincji był dotąd pusty, a nagłówek „Dostępne akcje” ukryty. Teraz oba pojawiają się przy okupacji. Gdy prowincję zajęto w dwóch wojnach, `recapture_war` wybiera tę, w której można uderzyć. Po wygranej w pierwszej przycisk od razu dotyczy drugiej, dlatego uderzenie włącza blokadę dwukliku.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/ui/test_province_war_actions.gd b/tests/ui/test_province_war_actions.gd
index 79adb67..d3638e3 100644
--- a/tests/ui/test_province_war_actions.gd
+++ b/tests/ui/test_province_war_actions.gd
@@ -331,13 +331,96 @@ func test_attack_button_fights_once_and_reports_the_result() -> void:
 	assert_eq(actions.get_node("%WarReasonLabel").text,
 		"Zwycięstwo! Okupujesz: Tracja.\nWojsko umacnia się po wygranej. Tury do kolejnego ataku: 2.")
 
-func test_defender_sees_who_attacks() -> void:
+# Bizancjum napadło na gracza (Słowianie); wojska obu stron są już w polu.
+func _defensive_war(state: Node) -> War:
+	var war := WarManager.new().declare_war("eastern_christianity", "slavic_paganism", "border_dispute", state)
+	war.state = "BATTLING"
+	return war
+
+func test_defender_counterattacks_from_the_map() -> void:
 	var state := _state()
-	assert_not_null(WarManager.new().declare_war("eastern_christianity", "slavic_paganism", "border_dispute", state))
+	var war := _defensive_war(state)
+	state.get_player_religion().prestige = 100000000
 	var actions := await _select(await _shell(state), "tracja")
 	assert_false(actions.get_node("%WarButton").visible)
-	assert_false(actions.get_node("%AttackButton").visible)
-	assert_string_contains(actions.get_node("%WarReasonLabel").text, "Bronisz się")
+	assert_eq(actions.get_node("%AttackButton").text, "⚔ Kontratakuj (szansa 100%)")
+	await _press(actions, "AttackButton")
+	assert_eq(war.counter_provinces, ["tracja"] as Array[String])
+	assert_true(actions.get_node("%AttackButton").disabled)
+	assert_eq(actions.get_node("%WarReasonLabel").text,
+		"Zwycięstwo! Okupujesz: Tracja.\nWojsko umacnia się po wygranej. Tury do kolejnego ataku: 2.")
+
+func test_strike_refusals_are_visible_text() -> void:
+	var state := _state()
+	var war := _defensive_war(state)
+	var actions := await _select(await _shell(state), "tracja")
+	war.contested_provinces = ["panonia"]
+	# [stan wojny, kto już uderzył, początek powodu]
+	for row: Array in [["MOBILIZING", "", "Mobilizacja."], ["BATTLING", "slavic_paganism", "Twoje wojsko już uderzyło"],
+			["BATTLING", "eastern_christianity", "Najpierw odbij własne prowincje: Panonia."]]:
+		war.state = row[0]
+		war.last_strike_turn = {row[1]: state.current_turn}
+		actions.refresh()
+		assert_true(actions.get_node("%AttackButton").disabled, str(row))
+		assert_eq(actions.get_node("%AttackButton").text, "⚔ Kontratakuj", str(row))
+		assert_string_starts_with(actions.get_node("%WarReasonLabel").text, row[2])
+
+func test_own_occupied_province_can_be_recaptured() -> void:
+	for player_attacks: bool in [true, false]:
+		var state := _state()
+		var war: War
+		if player_attacks:
+			war = WarManager.new().declare_war("slavic_paganism", "eastern_christianity", "border_dispute", state)
+			war.state = "BATTLING"
+		else:
+			war = _defensive_war(state)
+		war.taken_by("eastern_christianity").append("panonia")
+		state.get_player_religion().prestige = 100000000
+		var shell := await _shell(state)
+		var actions := await _select(shell, "panonia")
+		var panel: ProvinceDetailPanel = shell.get_node("%MapTab").get_node("%DetailPanel")
+		var button: Button = actions.get_node("%AttackButton")
+		assert_true(panel.get_node("%ActionsTitle").visible)
+		assert_eq(button.text, "⚔ Odbij (szansa 100%)")
+		assert_false(button.disabled)
+		assert_eq(actions.get_node("%WarReasonLabel").text, "Okupuje: %s." % state.get_religion("eastern_christianity").display_name)
+		for other: String in ["%WarButton", "%MissionButton", "%DiplomacyButton", "%PreachButton"]:
+			assert_false(actions.get_node(other).visible, other)
+		await _press(actions, "AttackButton")
+		assert_eq(WarManager.new().occupier_id(war, state), "")
+		assert_true(button.visible, "zostaje, więc nic nie przeskakuje pod kursorem")
+		assert_true(button.disabled)
+		assert_eq(actions.get_node("%WarReasonLabel").text, "Zwycięstwo! Odbita prowincja: Panonia.")
+		assert_true(panel.get_node("%ActionsTitle").visible)
+		state.advance_turn()
+		panel.refresh()
+		assert_false(button.visible)
+		assert_false(actions.get_node("%WarReasonLabel").visible)
+		assert_false(panel.get_node("%ActionsTitle").visible, "zwykła własna prowincja nie ma akcji")
+
+func test_a_failed_recapture_says_why_there_is_no_second_try() -> void:
+	var state := _state()
+	var war := _defensive_war(state)
+	war.contested_provinces = ["panonia"]
+	state.get_religion("eastern_christianity").prestige = 100000000
+	var actions := await _select(await _shell(state), "panonia")
+	await _press(actions, "AttackButton")
+	assert_eq(war.battles_won, 1)
+	assert_true(actions.get_node("%AttackButton").disabled)
+	assert_eq(actions.get_node("%AttackButton").text, "⚔ Odbij")
+	assert_eq(actions.get_node("%WarReasonLabel").text, "Atak odparty.\nOkupuje: %s.\nTwoje wojsko już uderzyło w tej turze." \
+		% state.get_religion("eastern_christianity").display_name)
+
+func test_defeated_player_cannot_recapture() -> void:
+	var state := _state()
+	var war := _defensive_war(state)
+	war.contested_provinces = ["panonia"]
+	state.get_player_religion().defeated_at_turn = 1
+	var actions := await _select(await _shell(state), "panonia")
+	assert_true(actions.get_node("%AttackButton").disabled)
+	assert_string_contains(actions.get_node("%WarReasonLabel").text, "przegrała")
+	await _press(actions, "AttackButton")
+	assert_eq(war.battles_won + war.battles_lost, 0)
 
 # Relacja, w której misjonarza można wysłać; warunki psują dopiero poszczególne testy.
 func _open_mission(state: Node) -> RelationState:
@@ -476,3 +559,53 @@ func test_the_guard_covers_the_refresh_and_starts_again_after_it() -> void:
 		assert_eq(during_refresh.size(), 1, signal_name)
 		assert_gt(during_refresh.max(), 0, signal_name + ": blokada działa już w trakcie odświeżania")
 		assert_gt(actions._guard_until_msec, 0, signal_name + ": blokada liczy się od końca odświeżenia")
+
+func test_a_recapture_result_stays_when_another_enemy_still_holds_the_province() -> void:
+	var state := _state()
+	var first := _defensive_war(state)
+	first.contested_provinces = ["panonia"]
+	var second := War.new()
+	second.attacker_id = "islam"
+	second.defender_id = "slavic_paganism"
+	second.state = "BATTLING"
+	second.contested_provinces = ["panonia"]
+	state.active_wars.append(second)
+	state.get_player_religion().prestige = 100000000
+	var actions := await _select(await _shell(state), "panonia")
+	await _press(actions, "AttackButton")
+	assert_eq(first.contested_provinces, [] as Array[String])
+	assert_false(actions.get_node("%AttackButton").disabled, "druga wojna ma własne uderzenie")
+	assert_eq(actions.get_node("%WarReasonLabel").text, "Zwycięstwo! Odbita prowincja: Panonia.\nOkupuje: %s." \
+		% state.get_religion("islam").display_name)
+
+func test_double_click_on_recapture_strikes_in_one_war_only() -> void:
+	var state := _state()
+	var first := _defensive_war(state)
+	first.contested_provinces = ["panonia"]
+	var second := War.new()
+	second.attacker_id = "islam"
+	second.defender_id = "slavic_paganism"
+	second.state = "BATTLING"
+	second.contested_provinces = ["panonia"]
+	state.active_wars.append(second)
+	state.get_player_religion().prestige = 100000000
+	var actions := await _select(await _viewport_shell(state), "panonia")
+	await _settle()
+	var button: Button = actions.get_node("%AttackButton")
+	var position := _center(button)
+	# Odświeżenie trwa dłużej niż blokada: musi zostać ustawiona jeszcze raz, po nim.
+	var during_refresh: Array[int] = []
+	actions.province_attacked.connect(func(_id: String) -> void: _outlast_guard(actions, during_refresh))
+	_push_click(actions.get_viewport(), position)
+	assert_gt(during_refresh.max(), 0, "blokada działa już w trakcie odświeżania")
+	assert_gt(actions._guard_until_msec, 0, "blokada liczy się od końca odświeżenia")
+	InputGuard.prolong(actions)
+	await _settle()
+	assert_eq(first.contested_provinces, [] as Array[String])
+	assert_true(button.get_global_rect().has_point(position), "test ma sens tylko, gdy przycisk jest nadal pod kursorem")
+	assert_false(button.disabled)
+	await _click_at(actions.get_viewport(), position)
+	assert_eq(second.contested_provinces, ["panonia"] as Array[String], "drugie kliknięcie dwukliku")
+	InputGuard.expire(actions)
+	await _click_at(actions.get_viewport(), position)
+	assert_eq(second.contested_provinces, [] as Array[String], "blokada mija")
```

- [ ] **Step 2: FAIL.** Oczekiwane: nie przechodzą `test_defender_counterattacks_from_the_map`, `test_strike_refusals_are_visible_text`, `test_own_occupied_province_can_be_recaptured`, `test_a_failed_recapture_says_why_there_is_no_second_try`, `test_defeated_player_cannot_recapture`, `test_a_recapture_result_stays_when_another_enemy_still_holds_the_province`, `test_double_click_on_recapture_strikes_in_one_war_only`.
- [ ] **Step 3: kod**

```diff
diff --git a/scripts/ui/map/ProvinceActions.gd b/scripts/ui/map/ProvinceActions.gd
index f21c0cb..9e0d009 100644
--- a/scripts/ui/map/ProvinceActions.gd
+++ b/scripts/ui/map/ProvinceActions.gd
@@ -23,7 +23,7 @@ const DECLARE_BLOCK_TEXTS: Dictionary = {
 	"coalition": "Jesteście w tej samej koalicji: nie możesz wypowiedzieć wojny partnerowi.",
 }
 const ATTACK_BLOCK_TEXTS: Dictionary = {
-	"used": "W tej turze już atakowano w tej wojnie.",
+	"used": "Twoje wojsko już uderzyło w tej turze.",
 	"occupied": "Prowincja jest już okupowana. Przejmiesz ją w traktacie pokojowym (zakładka Świat).",
 	"not_adjacent": "Żadna Twoja prowincja nie sąsiaduje z tą prowincją.",
 	"invalid_target": "Ta prowincja nie należy do przeciwnika.",
@@ -86,9 +86,7 @@ func refresh() -> void:
 	_preach_btn.visible = not is_player_owned
 	_preach_info.visible = not is_player_owned
 	if is_player_owned:
-		_war_btn.visible = false
-		_attack_btn.visible = false
-		_war_reason.visible = false
+		_refresh_recapture(player, prov)
 		_mission_btn.visible = false
 		_mission_reason.visible = false
 		_diplomacy_btn.visible = false
@@ -104,6 +102,10 @@ func refresh() -> void:
 	_diplomacy_btn.disabled = false
 	_diplomacy_btn.tooltip_text = "Otwórz panel dyplomacji dla religii %s" % target.display_name
 
+# Czy panel ma co pokazać pod nagłówkiem akcji; we własnej prowincji tylko przy okupacji albo zaraz po jej odbiciu.
+func has_content() -> bool:
+	return _diplomacy_btn.visible or _attack_btn.visible
+
 # "" = gracz może działać; inaczej powód blokady wszystkich akcji na mapie.
 func _closed_text(player: Religion) -> String:
 	if player.defeated_at_turn != -1:
@@ -114,28 +116,53 @@ func _refresh_war(player: Religion, target: Religion, prov: Province) -> void:
 	var wm := WarManager.new()
 	var war := wm.find_war(player.id, target.id, state)
 	_war_btn.visible = war == null
-	_attack_btn.visible = war != null and war.attacker_id == player.id
+	_attack_btn.visible = war != null
 	var text := _closed_text(player)
-	if text != "":
-		_war_btn.disabled = true
-		_attack_btn.disabled = true
-		_attack_btn.text = "⚔ Atakuj"
-	elif war == null:
-		text = _declare_block_text(wm, player, target, prov)
+	if war != null:
+		text = _refresh_strike(wm, war, prov, "⚔ Atakuj" if war.attacker_id == player.id else "⚔ Kontratakuj")
+	else:
+		if text == "":
+			text = _declare_block_text(wm, player, target, prov)
 		_war_btn.disabled = text != ""
-	elif war.attacker_id == player.id:
+	_show_war_text([_fresh_result(), text])
+
+# Własna prowincja: jedyną akcją wojenną jest odbicie. Po wygranej nieaktywny przycisk zostaje do końca tury
+# obok wyniku, więc nic nie przeskakuje pod kursorem.
+func _refresh_recapture(player: Religion, prov: Province) -> void:
+	var wm := WarManager.new()
+	var war := wm.recapture_war(player.id, prov.id, state)
+	var result := _fresh_result()
+	_war_btn.visible = false
+	_attack_btn.visible = war != null or result != ""
+	if war == null:
+		_attack_btn.disabled = true
+		_attack_btn.text = "⚔ Odbij"
+		_show_war_text([result])
+		return
+	var block_text := _refresh_strike(wm, war, prov, "⚔ Odbij")
+	_show_war_text([result, "Okupuje: %s." % state.get_religion(war.other_side(player.id)).display_name, block_text])
+
+# Ustawia przycisk uderzenia i zwraca powód blokady ("" = można uderzyć).
+func _refresh_strike(wm: WarManager, war: War, prov: Province, label: String) -> String:
+	var player: Religion = state.get_player_religion()
+	var text := _closed_text(player)
+	if text == "":
 		text = _attack_block_text(wm, war)
-		_attack_btn.disabled = text != ""
-		_attack_btn.text = "⚔ Atakuj" if _attack_btn.disabled \
-				else "⚔ Atakuj (szansa %d%%)" % roundi(wm.win_chance(war, player.id, prov.id, state) * 100.0)
-	else:
-		text = "Bronisz się: wojnę prowadzi %s. O pokój poprosisz w zakładce Świat." % target.display_name
-	# Wynik ataku tylko w tej samej turze i dopóki trwa ta sama wojna.
-	if _attack_result != "" and war != null and war == _attack_result_war \
-			and war.last_strike_turn.get(player.id, 0) == state.current_turn:
-		text = (_attack_result + "\n" + text).strip_edges()
-	_war_reason.text = text
-	_war_reason.visible = text != ""
+	_attack_btn.disabled = text != ""
+	_attack_btn.text = label if text != "" \
+			else "%s (szansa %d%%)" % [label, roundi(wm.win_chance(war, player.id, prov.id, state) * 100.0)]
+	return text
+
+# Wynik uderzenia tylko w tej samej turze i dopóki trwa ta sama wojna.
+func _fresh_result() -> String:
+	var war := _attack_result_war
+	var fresh: bool = _attack_result != "" and war.state != "ENDED" \
+			and war.last_strike_turn.get(state.player_religion_id, 0) == state.current_turn
+	return _attack_result if fresh else ""
+
+func _show_war_text(lines: Array[String]) -> void:
+	_war_reason.text = "\n".join(lines.filter(func(line: String) -> bool: return line != ""))
+	_war_reason.visible = _war_reason.text != ""
 
 func _declare_block_text(wm: WarManager, player: Religion, target: Religion, prov: Province) -> String:
 	# Pokonanemu nie pomoże sąsiedztwo, więc to sprawdzamy najpierw.
@@ -160,6 +187,9 @@ func _attack_block_text(wm: WarManager, war: War) -> String:
 		"resting":
 			return "Wojsko umacnia się po wygranej. Tury do kolejnego ataku: %d." % (
 				war.resting_until[player_id] - state.current_turn)
+		"own_land_first":
+			return "Najpierw odbij własne prowincje: %s." % UIConstants.province_names(
+				wm.provinces_occupied_by(war, war.other_side(player_id), state), state)
 	return ATTACK_BLOCK_TEXTS.get(reason, "Niedostępne.")
 
 func _refresh_mission_button(player: Religion, target: Religion) -> void:
@@ -232,18 +262,27 @@ func _scroll_to_picker() -> void:
 	if node != null and _cb_picker.visible:
 		(node as ScrollContainer).ensure_control_visible(_cb_picker)
 
+# Prowincję mogą okupować dwaj wrogowie naraz: bez blokady dwuklik uderzyłby od razu w obu wojnach.
 func _on_attack_pressed() -> void:
+	if _is_guarded():
+		return
 	var wm := WarManager.new()
 	var prov: Province = state.province_graph.get_province(province_id)
-	var war := wm.find_war(state.player_religion_id, prov.owner, state)
+	var player_id: String = state.player_religion_id
+	var is_own := prov.owner == player_id
+	var war := wm.recapture_war(player_id, province_id, state) if is_own else wm.find_war(player_id, prov.owner, state)
 	if war == null:
 		return
-	var result := wm.attack_province(war, state.player_religion_id, province_id, state)
+	var result := wm.attack_province(war, player_id, province_id, state)
 	if result["error"] == "":
-		_attack_result = "Zwycięstwo! Okupujesz: %s." % prov.display_name if result["victory"] else "Atak odparty."
+		var won_text := "Zwycięstwo! Odbita prowincja: %s." if is_own else "Zwycięstwo! Okupujesz: %s."
+		_attack_result = won_text % prov.display_name if result["victory"] else "Atak odparty."
 		_attack_result_war = war
+		_guard_next_click()
 		emit_signal("province_attacked", province_id)
 	refresh()
+	if result["error"] == "":
+		_guard_next_click()
 
 # Przed sygnałem, bo blokada ma działać już podczas odświeżania, i po nim, bo dopiero wtedy są nowe przyciski.
 func _guard_next_click() -> void:
diff --git a/scripts/ui/map/ProvinceDetailPanel.gd b/scripts/ui/map/ProvinceDetailPanel.gd
index 95aacb0..18726d1 100644
--- a/scripts/ui/map/ProvinceDetailPanel.gd
+++ b/scripts/ui/map/ProvinceDetailPanel.gd
@@ -58,10 +58,10 @@ func refresh() -> void:
 		_defense.refresh()
 		_refresh_actions_heading()
 
-# We własnej prowincji ProvinceActions chowa wszystkie przyciski.
+# We własnej prowincji ProvinceActions pokazuje najwyżej odbicie spod okupacji.
 func _refresh_actions_heading() -> void:
 	var province: Province = state.province_graph.get_province(current_province_id)
-	var has_actions: bool = province != null and province.owner != state.player_religion_id
+	var has_actions: bool = province != null and _actions.has_content()
 	_actions_separator.visible = has_actions
 	_actions_title.visible = has_actions
 
```

- [ ] **Step 4:** `TEST` — PASS, 88 / 1348.
- [ ] **Step 5: commit.** `git add scripts/ui/map/ProvinceActions.gd scripts/ui/map/ProvinceDetailPanel.gd tests/ui/test_province_war_actions.gd`, commit `feat: Odbij i Kontratakuj na mapie (spec 23)`.

### Task 7: sekcja konfliktów dla obu stron

**Files:** Modify `scripts/ui/world/ConflictSection.gd`; Test `tests/ui/test_conflict_section.gd`

Po klęsce albo końcu gry sekcja nadal mówi, co jest okupowane, ale nie podpowiada odbicia.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/ui/test_conflict_section.gd b/tests/ui/test_conflict_section.gd
index e7451c1..ba5e10c 100644
--- a/tests/ui/test_conflict_section.gd
+++ b/tests/ui/test_conflict_section.gd
@@ -145,7 +145,7 @@ func test_annexation_button_takes_the_occupied_province():
 	war.contested_provinces = ["persja"]
 	state.get_religion("zoroastrianism").war_weariness = 61.0
 	var s := await _instance(state)
-	assert_string_contains(_details(s), "Okupowane: Persja")
+	assert_string_contains(_details(s), "Okupujesz: Persja")
 	watch_signals(s)
 	_row(s).get_child(3).emit_signal("pressed")
 	assert_eq(state.province_graph.get_province("persja").owner, "islam")
@@ -164,12 +164,63 @@ func test_white_peace_button_ends_the_war_without_annexation():
 	assert_eq(state.active_wars.size(), 0)
 	assert_eq(state.province_graph.get_province("persja").owner, "zoroastrianism")
 
-func test_defender_has_no_annexation_button():
+func test_defender_annexes_what_it_occupies():
 	var state := _make_state()
 	add_child_autofree(state)
-	_war(state, "zoroastrianism", "islam")
+	var war := _war(state, "zoroastrianism", "islam")
 	var s := await _instance(state)
-	assert_eq(_row(s).get_child_count(), 3)
+	assert_eq(_row(s).get_child(3).text, "Pokój z aneksją")
+	assert_true(_row(s).get_child(3).disabled)
+	assert_string_contains(_details(s), "Pokój z aneksją: najpierw zdobądź prowincję (mapa → Kontratakuj).")
+	war.counter_provinces = ["persja"]
+	state.get_religion("zoroastrianism").war_weariness = 61.0
+	s.refresh()
+	await get_tree().process_frame
+	assert_string_contains(_details(s), "Okupujesz: Persja")
+	_row(s).get_child(3).emit_signal("pressed")
+	assert_eq(state.province_graph.get_province("persja").owner, "islam")
+
+func test_own_occupied_land_is_named_with_the_way_out():
+	for player_attacks: bool in [true, false]:
+		var state := _make_state()
+		add_child_autofree(state)
+		var war := _war(state) if player_attacks else _war(state, "zoroastrianism", "islam")
+		war.taken_by("zoroastrianism").append("mezopotamia")
+		var s := await _instance(state)
+		assert_string_contains(_details(s), "Okupują Twoje: Mezopotamia. Możesz je odbić (mapa → Odbij).")
+		assert_false(_details(s).contains("Okupujesz"))
+		assert_true(_row(s).get_child(3).disabled, "cudzej okupacji nie da się zaanektować")
+		assert_string_contains(_details(s), "Pokój z aneksją: najpierw odbij własne prowincje.")
+
+func test_nobody_is_told_to_recapture_when_it_is_too_late():
+	for defeated: bool in [true, false]:
+		var state := _make_state()
+		add_child_autofree(state)
+		_war(state, "zoroastrianism", "islam").contested_provinces = ["mezopotamia"]
+		if defeated:
+			state.get_player_religion().defeated_at_turn = 1
+		else:
+			state.game_outcome = GameOutcome.new()
+		var s := await _instance(state)
+		assert_string_contains(_details(s), "Okupują Twoje: Mezopotamia.")
+		assert_false(_details(s).contains("odbić"), _details(s))
+
+func test_battles_and_rest_are_shown_for_the_right_side():
+	for player_attacks: bool in [true, false]:
+		var state := _make_state()
+		add_child_autofree(state)
+		var war := _war(state) if player_attacks else _war(state, "zoroastrianism", "islam")
+		war.battles_won = 3 if player_attacks else 1
+		war.battles_lost = 1 if player_attacks else 3
+		war.resting_until = {"islam": state.current_turn + 2, "zoroastrianism": state.current_turn + 1}
+		var s := await _instance(state)
+		assert_string_contains(_details(s), "Bitwy wygrane: Ty 3, oni 1 ")
+		assert_string_contains(_details(s), "Umacniasz się po wygranej jeszcze przez 2 tury.")
+		assert_string_contains(_details(s), "Oni umacniają się po wygranej jeszcze przez 1 turę.")
+		state.current_turn += 2
+		s.refresh()
+		await get_tree().process_frame
+		assert_false(_details(s).contains("po wygranej"))
 
 # Wojna, w której każdy z trzech przycisków pokoju jest aktywny.
 func _open_war_state() -> Node:
```

- [ ] **Step 2: FAIL.** Oczekiwane: nie przechodzą `test_annexation_button_takes_the_occupied_province`, `test_defender_annexes_what_it_occupies`, `test_own_occupied_land_is_named_with_the_way_out`, `test_battles_and_rest_are_shown_for_the_right_side`, `test_nobody_is_told_to_recapture_when_it_is_too_late`.
- [ ] **Step 3: kod**

```diff
diff --git a/scripts/ui/world/ConflictSection.gd b/scripts/ui/world/ConflictSection.gd
index df1bf9a..781096d 100644
--- a/scripts/ui/world/ConflictSection.gd
+++ b/scripts/ui/world/ConflictSection.gd
@@ -67,7 +67,7 @@ func _closed_text() -> String:
 func _build_row(war: War, player_id: String) -> HBoxContainer:
 	var row := HBoxContainer.new()
 	var is_attacker := war.attacker_id == player_id
-	var other_id: String = war.defender_id if is_attacker else war.attacker_id
+	var other_id := war.other_side(player_id)
 	var other: Religion = state.get_religion(other_id)
 	var player: Religion = state.get_player_religion()
 	var wm := WarManager.new()
@@ -92,18 +92,26 @@ func _build_row(war: War, player_id: String) -> HBoxContainer:
 	var council := _add_button(row, "Sobór Pokojowy (%d⚑)" % council_cost, _on_peace_council_pressed.bind(war))
 	council.disabled = closed != "" or player.prestige < council_cost
 
-	var lines: Array[String] = ["Bitwy wygrane przez atakującego: %d z %d · zmęczenie: Ty %d, oni %d" % [
-		war.battles_won, war.battles_won + war.battles_lost, int(player.war_weariness), int(other.war_weariness)]]
-	var occupied := wm.occupied_provinces(war, state)
-	if not occupied.is_empty():
-		lines.append("Okupowane: " + UIConstants.province_names(occupied, state))
+	var lines: Array[String] = ["Bitwy wygrane: Ty %d, oni %d · zmęczenie: Ty %d, oni %d" % [
+		war.battles_won if is_attacker else war.battles_lost, war.battles_lost if is_attacker else war.battles_won,
+		int(player.war_weariness), int(other.war_weariness)]]
+	var gained := wm.provinces_occupied_by(war, player_id, state)
+	if not gained.is_empty():
+		lines.append("Okupujesz: " + UIConstants.province_names(gained, state))
+	var lost := wm.provinces_occupied_by(war, other_id, state)
+	if not lost.is_empty():
+		lines.append("Okupują Twoje: %s.%s" % [UIConstants.province_names(lost, state),
+			" Możesz je odbić (mapa → Odbij)." if closed == "" else ""])
+	for row_text: Array in [[player_id, "Umacniasz się"], [other_id, "Oni umacniają się"]]:
+		var rest: int = war.resting_until.get(row_text[0], 0) - state.current_turn
+		if rest > 0:
+			lines.append("%s po wygranej jeszcze przez %s." % [row_text[1], UIConstants.turns_text(rest)])
 	if closed != "":
 		lines.append(closed)
 	elif council.disabled:
 		lines.append("Sobór Pokojowy: potrzeba %d prestiżu, masz %d." % [council_cost, player.prestige])
 	_add_peace_button(row, wm, war, "Biały pokój", {}, lines, closed != "")
-	if is_attacker:
-		_add_peace_button(row, wm, war, "Pokój z aneksją", wm.annexation_terms(war, state), lines, closed != "")
+	_add_peace_button(row, wm, war, "Pokój z aneksją", wm.annexation_terms(war, state), lines, closed != "")
 
 	var details := Label.new()
 	details.name = "Details"
@@ -127,15 +135,18 @@ func _add_peace_button(row: HBoxContainer, wm: WarManager, war: War, text: Strin
 	var reason := wm.peace_block_reason(war, state.player_religion_id, terms, state)
 	btn.disabled = closed or reason != ""
 	if btn.disabled and not closed:	# po klęsce lub końcu gry jeden wspólny powód zamiast osobnych
-		lines.append("%s: %s" % [text, _peace_block_text(reason, terms)])
+		lines.append("%s: %s" % [text, _peace_block_text(reason, war, terms)])
 
-func _peace_block_text(reason: String, terms: Dictionary) -> String:
+func _peace_block_text(reason: String, war: War, terms: Dictionary) -> String:
 	match reason:
 		"refused":
 			return "odmówią, dopóki ich zmęczenie nie przekroczy %d." % int(
 				WarManager.ACCEPT_ANNEXATION_WEARINESS if terms.has("annexation") else WarManager.ACCEPT_WHITE_PEACE_WEARINESS)
 		"no_occupation":
-			return "najpierw zdobądź prowincję (mapa → Atakuj)."
+			if WarManager.new().occupier_id(war, state) != "":
+				return "najpierw odbij własne prowincje."
+			return "najpierw zdobądź prowincję (mapa → %s)." % (
+				"Atakuj" if war.attacker_id == state.player_religion_id else "Kontratakuj")
 	return "niedostępne."
 
 # Silnik nie sprawdza klęski proponującego pokój, a przy soborze także końca gry.
```

- [ ] **Step 4:** `TEST` — PASS, 88 / 1351.
- [ ] **Step 5: commit.** `git add scripts/ui/world/ConflictSection.gd tests/ui/test_conflict_section.gd`, commit `feat: sekcja konfliktów pokazuje zdobycze obu stron (spec 23)`.

### Task 8: podsumowanie tury i okienko pokoju

**Files:** Modify `scripts/engine/WarManager.gd`, `scripts/ui/TurnSummary.gd`, `scripts/ui/dialogs/WarDecisionDialog.gd`; Test `tests/engine/test_counterattack.gd`, `tests/ui/test_turn_summary.gd`, `tests/ui/test_war_decision_dialog.gd`

W zdarzeniach `occupied` i `recaptured`, tak jak w `annexed`, `from_id` traci, a `to_id` zyskuje. Nie trafiają do `PLAYER_TURN_KINDS`: wynik własnego uderzenia gracz widzi od razu w panelu.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/engine/test_counterattack.gd b/tests/engine/test_counterattack.gd
index eda3b8d..409a695 100644
--- a/tests/engine/test_counterattack.gd
+++ b/tests/engine/test_counterattack.gd
@@ -204,3 +204,16 @@ func test_terrain_helps_whoever_holds_the_province() -> void:
 	war.counter_provinces = ["panonia"]
 	assert_almost_eq(wm.compute_army_strength(east, panonia, war, gs), east_base * 1.15, 0.01, "obrońca jako okupant")
 	assert_almost_eq(wm.compute_army_strength(slavs, panonia, war, gs), slavs_base, 0.01, "właściciel odbija bez premii")
+
+# from_id to strona, która straciła, to_id ta, która zyskała, także przy odbiciu.
+func test_won_strikes_are_recorded_for_the_turn_summary() -> void:
+	var gs := _state()
+	var war := _war(gs)
+	_strike(war, SLAVS, "tracja", gs, false)
+	assert_eq(gs.turn_events, [], "odparte uderzenie niczego nie zmienia")
+	gs.advance_turn()
+	_strike(war, SLAVS, "tracja", gs)
+	_strike(war, EAST, "tracja", gs)
+	var seen: Array = gs.turn_events.map(func(e: Dictionary) -> Array:
+		return [e["kind"], e["from_id"], e["to_id"], e["province_id"]])
+	assert_eq(seen, [["occupied", EAST, SLAVS, "tracja"], ["recaptured", SLAVS, EAST, "tracja"]])
diff --git a/tests/ui/test_turn_summary.gd b/tests/ui/test_turn_summary.gd
index eb1b2f9..4bf2fee 100644
--- a/tests/ui/test_turn_summary.gd
+++ b/tests/ui/test_turn_summary.gd
@@ -111,7 +111,7 @@ func test_every_event_kind_has_a_text() -> void:
 	for kind: String in ["war_declared", "war_ended", "annexed", "converted", "schism", "peace_offer",
 			"scholar_returned", "scholar_fruitless", "vassal_revolt", "preachers_sent", "preachers_suppressed",
 			"interdict", "condemnation_joined", "alliance_made", "council_held", "missionaries_sent", "alliance_broken",
-			"vassalage_accepted", "vassalage_renounced", "vassal_released"]:
+			"vassalage_accepted", "vassalage_renounced", "vassal_released", "occupied", "recaptured"]:
 		for ids: Array in [[EAST, WEST], [WEST, EAST]]:
 			state.turn_events.clear()
 			state.record_event(kind, ids[0], ids[1], "karthago")
@@ -432,3 +432,14 @@ func test_the_player_reads_who_acted() -> void:
 		state.record_event(row[0], EAST, WEST)
 		state.record_event(row[0], WEST, EAST)
 		assert_eq(TurnSummary.build(state)["own"], [row[1] % west, row[2] % west] as Array[String])
+
+func test_occupation_lines_concern_only_the_player() -> void:
+	var state := _state(EAST)
+	var slavs: String = state.get_religion(SLAVS).display_name
+	state.record_event("occupied", EAST, SLAVS, "tracja")
+	state.record_event("recaptured", EAST, SLAVS, "panonia")
+	state.record_event("occupied", "zoroastrianism", "islam", "persja")
+	var summary := TurnSummary.build(state)
+	assert_eq(summary["own"], ["Wróg okupuje Twoją prowincję: Tracja (%s). Możesz ją odbić z mapy." % slavs,
+		"Tracisz okupowaną prowincję: Panonia (odbija: %s)." % slavs] as Array[String])
+	assert_eq(summary["world"], [] as Array[String])
diff --git a/tests/ui/test_war_decision_dialog.gd b/tests/ui/test_war_decision_dialog.gd
index 1dcd2b7..b9ed3b8 100644
--- a/tests/ui/test_war_decision_dialog.gd
+++ b/tests/ui/test_war_decision_dialog.gd
@@ -88,6 +88,47 @@ func test_peace_offer_shows_the_prestige_change_before_the_click() -> void:
 		assert_eq(war.state, "ENDED")
 		assert_eq(state.get_player_religion().prestige, 100 + row[3], row[2])
 
+# Zyski obu stron: kto okupuje, zależy od przebiegu wojny, nie od tego, kto ją zaczął.
+func test_white_peace_says_whose_provinces_go_back() -> void:
+	# [gracz, kto okupuje, prowincja, tekst]
+	for row: Array in [
+			["slavic_paganism", "slavic_paganism", "tracja", "Oddasz okupowane prowincje: Tracja."],
+			["slavic_paganism", "eastern_christianity", "panonia", "Odzyskasz okupowane prowincje: Panonia."],
+			["eastern_christianity", "eastern_christianity", "panonia", "Oddasz okupowane prowincje: Panonia."],
+			["eastern_christianity", "slavic_paganism", "tracja", "Odzyskasz okupowane prowincje: Tracja."]]:
+		var state := _state(row[0])
+		var war := War.new()
+		war.attacker_id = "slavic_paganism"
+		war.defender_id = "eastern_christianity"
+		war.state = "BATTLING"
+		war.taken_by(row[1]).append(row[2])
+		state.active_wars.append(war)
+		var offer := PeaceOffer.new()
+		offer.war = war
+		offer.from_id = war.other_side(row[0])
+		state.pending_peace_offers.append(offer)
+		var shell := await _shell(state)
+		assert_string_starts_with(shell._war_dialog.get_node("%BodyLabel").text, row[3])
+
+func test_a_defender_demands_land_from_the_attacking_player() -> void:
+	var state := _state("slavic_paganism")
+	var war := War.new()
+	war.attacker_id = "slavic_paganism"
+	war.defender_id = "eastern_christianity"
+	war.state = "BATTLING"
+	war.battles_lost = 1
+	war.counter_provinces = ["panonia"]
+	state.active_wars.append(war)
+	state.get_player_religion().prestige = 100
+	var wm := WarManager.new()
+	assert_true(wm.propose_peace(war, "eastern_christianity", wm.annexation_terms(war, state), state))
+	var shell := await _shell(state)
+	var body: String = shell._war_dialog.get_node("%BodyLabel").text
+	assert_string_starts_with(body, "Oddasz: Panonia.")
+	assert_string_contains(body, "Zmiana prestiżu po pokoju: Ty -15, oni +30.")
+	_option(shell, 0).emit_signal("pressed")
+	assert_eq(state.province_graph.get_province("panonia").owner, "eastern_christianity")
+
 func test_rejecting_the_offer_keeps_the_war() -> void:
 	var state := _state("eastern_christianity")
 	var war := _annexation_offer(state)
```

- [ ] **Step 2: FAIL.** Oczekiwane: nie przechodzą `test_won_strikes_are_recorded_for_the_turn_summary`, `test_every_event_kind_has_a_text`, `test_occupation_lines_concern_only_the_player`, `test_white_peace_says_whose_provinces_go_back`.
- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/WarManager.gd b/scripts/engine/WarManager.gd
index 20d4de7..bdecac0 100644
--- a/scripts/engine/WarManager.gd
+++ b/scripts/engine/WarManager.gd
@@ -567,11 +567,14 @@ func attack_province(war: War, striker_id: String, province_id: String, state: N
 	else:
 		war.battles_lost += 1
 	if victory:
+		var enemy_id := war.other_side(striker_id)
 		war.resting_until[striker_id] = state.current_turn + OCCUPATION_TURNS
 		if state.province_graph.get_province(province_id).owner == striker_id:
-			war.taken_by(war.other_side(striker_id)).erase(province_id)
+			war.taken_by(enemy_id).erase(province_id)
+			state.record_event("recaptured", enemy_id, striker_id, province_id)
 		else:
 			war.taken_by(striker_id).append(province_id)
+			state.record_event("occupied", enemy_id, striker_id, province_id)
 	return {"victory": victory, "p_win": p_win, "error": ""}
 
 func _has_holy_war_ally(religion: Religion, state: Node) -> bool:
diff --git a/scripts/ui/TurnSummary.gd b/scripts/ui/TurnSummary.gd
index ed5b48c..3b8e8f7 100644
--- a/scripts/ui/TurnSummary.gd
+++ b/scripts/ui/TurnSummary.gd
@@ -4,6 +4,7 @@ extends RefCounted
 # Teksty podsumowania tury z GameState.turn_events (spec 23, etap 5a).
 # {} = nic do pokazania; inaczej {"own": sprawy gracza, "world": reszta świata}.
 # Misjonarzy między NPC nie ma na liście: zmieniają tylko zaufanie, a powtarzaliby się co kilka tur.
+# Okupacji i odbić między NPC też nie: w długiej wojnie byłyby co turę, a granice zmienia dopiero aneksja.
 const WORLD_KINDS: Array[String] = ["war_declared", "annexed", "converted", "schism", "alliance_made", "alliance_broken",
 	"council_held", "vassalage_accepted", "vassalage_renounced", "vassal_released", "vassal_revolt"]
 
@@ -31,6 +32,8 @@ static func _text_from_player(event: Dictionary, state: Node) -> String:
 		"war_declared": return "Zaczynasz wojnę: %s." % other
 		"war_ended": return "Koniec wojny: %s." % other
 		"annexed": return "Tracisz prowincję w wojnie: %s (przejmuje: %s)." % [province, other]
+		"occupied": return "Wróg okupuje Twoją prowincję: %s (%s). Możesz ją odbić z mapy." % [province, other]
+		"recaptured": return "Tracisz okupowaną prowincję: %s (odbija: %s)." % [province, other]
 		"converted": return "Tracisz prowincję przez nawrócenie: %s (przejmuje: %s)." % [province, other]
 		"schism": return "Schizma w Twojej religii. Nowa religia: %s.%s" % [other, _seceded(event["to_id"], state)]
 		"peace_offer": return "Proponujesz pokój: %s." % other
@@ -57,6 +60,10 @@ static func _text_to_player(event: Dictionary, state: Node) -> String:
 		"war_declared": return "Nowa wojna przeciw Tobie: %s." % other
 		"war_ended": return "Koniec wojny: %s." % other
 		"annexed": return "Zdobywasz prowincję w wojnie: %s (tracący: %s)." % [province, other]
+		# Te dwa teksty nie pojawiają się w grze: gracz uderza tylko w swojej turze, a te zdarzenia znikają przed
+		# rozliczeniem. Są dla test_every_event_kind_has_a_text, który wymaga tekstu dla obu stron.
+		"occupied": return "Okupujesz prowincję: %s (właściciel: %s)." % [province, other]
+		"recaptured": return "Odbijasz prowincję: %s (okupował: %s)." % [province, other]
 		"converted": return "Zdobywasz prowincję przez nawrócenie: %s (tracący: %s)." % [province, other]
 		"schism": return "Odłączasz się od: %s." % other
 		"peace_offer": return "Propozycja pokoju: %s." % other
diff --git a/scripts/ui/dialogs/WarDecisionDialog.gd b/scripts/ui/dialogs/WarDecisionDialog.gd
index 68e04d3..1f7a06d 100644
--- a/scripts/ui/dialogs/WarDecisionDialog.gd
+++ b/scripts/ui/dialogs/WarDecisionDialog.gd
@@ -32,7 +32,9 @@ func show_peace_offer(offer: PeaceOffer) -> void:
 		if occupied.is_empty():
 			lines.append("Granice się nie zmienią.")
 		else:
-			lines.append("Okupowane prowincje wrócą do właściciela: %s." % UIConstants.province_names(occupied, _state))
+			lines.append("%s okupowane prowincje: %s." % [
+				"Oddasz" if wm.occupier_id(offer.war, _state) == player.id else "Odzyskasz",
+				UIConstants.province_names(occupied, _state)])
 	lines.append("Zmiana prestiżu po pokoju: Ty %s, oni %s." % [player.id, sender.id].map(func(id: String) -> String:
 		var delta := wm.peace_prestige_change(offer.war, offer.terms, id, _state)
 		return "bez zmian" if delta == 0 else "%+d" % delta))
```

- [ ] **Step 4:** `TEST` — PASS, 88 / 1355.
- [ ] **Step 5: commit.** `git add` plików z „Files”, commit `feat: okupacja i odbicie w podsumowaniu tury (spec 23)`.

## Chunk 5: okno, pomiar i dokumentacja

### Task 9: prawdziwe okno 1280x720 (bez commitu)

- [ ] **Step 1:** `TEST` 3 razy, jeden po drugim — PASS za każdym razem.
- [ ] **Step 2: skrypt okna.** Zapisz jako `/tmp/s7a-window.gd`:

```gdscript
extends SceneTree

# Prawdziwe okno, etap 7a. Argument po "--": KATALOG_ZRZUTÓW.
const SLAVS := "slavic_paganism"
const EAST := "eastern_christianity"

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
	await _start(SLAVS)
	await _attack_as_the_attacker()
	await _enemy_occupies_after_end_turn()
	await _recapture()
	await _counterattack_and_annex()
	await _demand_from_an_npc_defender()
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
	# Rozmiar logiczny nie dowodzi rozmiaru okna: projekt skaluje zawartość (canvas_items + expand).
	print("okno=", root.get_visible_rect(), " piksele=", DisplayServer.window_get_size(), " gracz=", gs.player_religion_id)

func _actions() -> Node:
	return shell.get_node("%MapTab").get_node("%DetailPanel").get_node("%Actions")

func _open_province(province_id: String) -> void:
	await _click(shell.get_node("%TabBar").get_node("%MapButton"))
	await _click(shell.get_node("%MapTab").get_node("%MapView").get_node_for_id(province_id).get_node("%ClickArea"))
	await _unlock()

# Sprawdza przycisk uderzenia i tekst pod nim.
func _expect_strike(button_start: String, text_part: String, enabled: bool) -> void:
	var button: Button = _actions().get_node("%AttackButton")
	var label: Label = _actions().get_node("%WarReasonLabel")
	print("[", button.text, "] ", label.text)
	_expect(button.text.begins_with(button_start) and button.disabled != enabled, "przycisk: " + button_start)
	_expect(label.text.contains(text_part) if text_part != "" else label.text == "", "tekst: " + text_part)
	await _in_window(button, button_start)
	if label.visible:
		await _in_window(label, "powód")

func _conflicts() -> Node:
	await _click(shell.get_node("%TabBar").get_node("%WorldButton"))
	return shell.get_node("%WorldTab").find_child("ConflictSection", true, false)

func _war_row(section: Node) -> Node:
	return section.get_node("%ListVBox").get_child(0)

func _details(section: Node) -> String:
	return _war_row(section).get_child(0).get_node("Details").text

func _new_war(attacker_id: String, defender_id: String) -> War:
	gs.active_wars.clear()
	gs.pending_peace_offers.clear()
	var war := War.new()
	war.attacker_id = attacker_id
	war.defender_id = defender_id
	war.casus_belli = "border_dispute"
	war.state = "BATTLING"
	gs.active_wars.append(war)
	return war

func _strength(player_prestige: int, enemy_prestige: int) -> void:
	gs.get_player_religion().prestige = player_prestige
	gs.get_religion(EAST).prestige = enemy_prestige

# STAN WYMUSZONY: wojna już po mobilizacji, a gracz ma przygniatającą przewagę.
func _attack_as_the_attacker() -> void:
	_new_war(SLAVS, EAST)
	_strength(100000000, 0)
	shell.refresh()
	await _open_province("tracja")
	await _expect_strike("⚔ Atakuj (szansa 100%)", "", true)
	await _click(_actions().get_node("%AttackButton"))
	await _expect_strike("⚔ Atakuj", "Zwycięstwo! Okupujesz: Tracja.\nWojsko umacnia się po wygranej.", false)
	await _shot("1-attack-won")
	var section: Node = await _conflicts()
	print(_details(section))
	_expect(_details(section).contains("Okupujesz: Tracja"), "sekcja: okupujesz")
	_expect(_details(section).contains("Umacniasz się po wygranej jeszcze przez 2 tury."), "sekcja: umacnianie")
	for i in range(1, 4):
		await _in_window(_war_row(section).get_child(i), _war_row(section).get_child(i).text)
	await _shot("2-conflict-attacker")

# Wróg uderza w prawdziwym rozliczeniu tury; wymuszona jest tylko wojna i przewaga.
func _enemy_occupies_after_end_turn() -> void:
	_new_war(EAST, SLAVS)
	_strength(0, 100000000)
	shell.refresh()
	await _unlock()
	await _click(shell.get_node("%Header").get_node("%EndTurnButton"))
	await _unlock()
	_expect(shell._war_dialog != null, "żądanie ziem po turze")
	while shell._war_dialog != null:
		print(shell._war_dialog.get_node("%TitleLabel").text, "\n", shell._war_dialog.get_node("%BodyLabel").text)
		var options: Array = shell._war_dialog.get_node("%OptionsBox").get_children()
		await _click(options[options.size() - 1])
		await _unlock()
	_expect(shell._summary_dialog != null, "podsumowanie tury")
	if shell._summary_dialog == null:
		return
	var own: Label = shell._summary_dialog.get_node("%OwnLabel")
	print(own.text)
	_expect(own.text.contains("Wróg okupuje Twoją prowincję: Panonia"), "podsumowanie: okupacja")
	await _shot("3-summary-occupied")
	await _click(shell._summary_dialog.get_node("%CloseButton"))
	await _unlock()

func _recapture() -> void:
	_strength(100000000, 0)
	shell.refresh()
	await _open_province("tracja")
	await _expect_strike("⚔ Kontratakuj", "Najpierw odbij własne prowincje: Panonia.", false)
	await _shot("4-own-land-first")
	await _open_province("panonia")
	await _expect_strike("⚔ Odbij (szansa 100%)", "Okupuje: ", true)
	_expect(shell.get_node("%MapTab").get_node("%DetailPanel").get_node("%ActionsTitle").is_visible_in_tree(), "nagłówek akcji")
	await _shot("5-recapture")
	await _click(_actions().get_node("%AttackButton"))
	await _expect_strike("⚔ Odbij", "Zwycięstwo! Odbita prowincja: Panonia.", false)
	await _shot("6-recaptured")

# STAN WYMUSZONY: czas umacniania minął, a przeciwnik jest zmęczony.
func _counterattack_and_annex() -> void:
	var war: War = gs.active_wars.filter(func(w: War) -> bool: return w.defender_id == SLAVS and w.attacker_id == EAST)[0]
	await _open_province("tracja")
	await _expect_strike("⚔ Kontratakuj", "Tury do kolejnego ataku: 2.", false)
	war.resting_until.clear()
	war.last_strike_turn.clear()
	shell.refresh()
	await _expect_strike("⚔ Kontratakuj (szansa 100%)", "", true)
	await _shot("7-counterattack")
	await _click(_actions().get_node("%AttackButton"))
	_expect(war.counter_provinces == (["tracja"] as Array[String]), "obrońca okupuje Trację")
	gs.get_religion(EAST).war_weariness = 61.0
	shell.refresh()
	var section: Node = await _conflicts()
	print(_details(section))
	await _shot("8-conflict-defender")
	await _click(_war_row(section).get_child(3))
	_expect(gs.province_graph.get_province("tracja").owner == SLAVS, "obrońca anektuje Trację")
	_expect(war.state == "ENDED", "wojna zakończona")
	await _unlock()

# STAN WYMUSZONY: gracz napadł, a obrońca NPC okupuje jego Panonię i żąda jej za pokój.
func _demand_from_an_npc_defender() -> void:
	gs.province_graph.get_province("tracja").change_owner(EAST)
	var war := _new_war(SLAVS, EAST)
	war.battles_lost = 1
	war.counter_provinces = ["panonia"] as Array[String]
	_strength(100, 100)
	var wm := WarManager.new()
	_expect(wm.propose_peace(war, EAST, wm.annexation_terms(war, gs), gs), "propozycja obrońcy")
	shell.refresh()
	await _unlock()
	_expect(shell._war_dialog != null, "okienko żądania")
	if shell._war_dialog == null:
		return
	var body: Label = shell._war_dialog.get_node("%BodyLabel")
	print(shell._war_dialog.get_node("%TitleLabel").text, "\n", body.text)
	_expect(body.text.contains("Oddasz: Panonia."), "czego żądają")
	_expect(body.text.contains("Ty -15, oni +30."), "prognoza prestiżu")
	await _in_window(body, "treść żądania")
	for button: Button in shell._war_dialog.get_node("%OptionsBox").get_children():
		await _in_window(button, button.text)
	await _shot("9-defender-demands")
	await _click(shell._war_dialog.get_node("%OptionsBox").get_child(0))
	_expect(gs.province_graph.get_province("panonia").owner == EAST, "Panonia oddana")
	_expect(gs.get_player_religion().prestige == 85, "prestiż zgodny z prognozą")
```

- [ ] **Step 3: okno.** W tle, z wyjściem do pliku, **bez** `--headless`: `godot --path . -s /tmp/s7a-window.gd -- "$PWD/cmux-assets/spec-23-stage-7a"`. Oczekiwane: `okno=[P: (0.0, 0.0), S: (1280.0, 720.0)] piksele=(1280, 720)`, `KONIEC doszedł=true błędy=0`, brak `SCRIPT ERROR` i `WATCHDOG` (błąd skryptu przerywa jedną scenę, a licznik błędów go nie widzi). Na ekranie Retina piksele mogą być podwojone; zapisz to w raporcie.

  Uderzenie wroga i podsumowanie idą przez prawdziwe `Zakończ turę`. Wymuszone są wojna, przewaga sił, koniec umacniania i zmęczenie, co zaznaczają komentarze.
- [ ] **Step 4:** Obejrzyj wszystkie dziewięć zrzutów. Sprawdź: teksty po polsku i nieucięte, brak ID w rodzaju `eastern_christianity`, w sekcji konfliktów trzy przyciski obok opisu, pod mapą i panelem nic nie wychodzi poza okno. Błąd wyglądu naprawiaj osobnym cyklem test → poprawka → commit. Zrzutów nie commituj.

### Task 10: pomiar „po” i dokumentacja

**Files:** Modify `docs/superpowers/specs/23-playable-core-design.md`, `CLAUDE.md`

- [ ] **Step 1: pomiar „po”.** Polecenie z Tasku 0, Step 5, z `/tmp/s7a-after` zamiast `/tmp/s7a-before` (w obu miejscach). **Tylko raport, bez strojenia.** Prototyp dał (70 partii, 10 ziaren na religię):

| | Przed | Po |
|---|---|---|
| najwcześniejszy koniec | tura 48 | tura 48 |
| mediana / najpóźniejszy koniec | 61,5 / 181 | 63 / 129 |
| Ziemia Świętych Gajów (Słowianie) | 40 | 34 |
| odrodzenie Zoroastryzmu | 21 | 23 |
| Ziemia Święta (Bizancjum / Koptowie / Religie Arabskie / Słowianie) | 6 / 3 / 0 / 0 | 8 / 2 / 2 / 1 |
| wojny na partię (rozpoczęte / zakończone) | 5,2 / 4,4 | 4,7 / 4,0 |
| uderzenia napastnika na partię | 8,5 | 16,7 |
| uderzenia obrońcy (kontrataki i próby odbicia) na partię | 0 | 16,3 |
| okupacje przez obrońcę (udane kontrataki) na partię | 0 | 4,3 |
| odbicia na partię (obrońca / napastnik) | 0 / 0 | 3,4 / 2,6 |
| aneksje w 70 partiach (napastnik / obrońca) | 126 / 0 | 47 / 61 |
| klęski z wyczerpania w 70 partiach (napastnik / obrońca) | 70 / 13 | 29 / 46 |
| sojusze / sobory / patronaty na partię | 3,9 / 1,1 / 1,5 | 3,8 / 1,0 / 1,5 |
| interdykty na partię | 7,3 | 7,1 |
| średni prestiż NPC na końcu | 316 | 324 |

  Przewidywanie z projektu sprawdziło się częściowo: wojny rzadziej kończą się zdobyczą napastnika, ale partie się nie wydłużyły, a Słowianie wygrywają nie częściej, lecz nieco rzadziej (35 partii zamiast 40, licząc wszystkie ich zwycięstwa). Odpowiedz: czy któraś partia kończy się przed turą 40 (jeśli tak, zgłoś to na początku raportu i nie zamykaj etapu); czy wyniki zgadzają się z tabelą, a jeśli nie, co je zmieniło.
- [ ] **Step 2: spec.**
  - Po podsekcji „7a: NPC i UI” dodaj `### 7a: pomiar po wdrożeniu` (tabela wyżej z faktycznymi wynikami i tabela z punktu 1) oraz `### 7a: rozstrzygnięcia z wdrożenia` (punkty 1–13 z „Do decyzji użytkownika” z decyzją użytkownika oraz odstępstwa).
  - W „Znane ryzyko” dopisz: „Wynik 7a: partie się nie wydłużyły, a Słowianie wygrywają nieco rzadziej (35 z 70 zamiast 40).” (z faktycznym wynikiem).
  - W „Strojenie balansu na końcu” dopisz akapit „Uwagi z etapu 7a do etapu 9:”

  > - **Zdobycie prowincji przez gracza.** Słowianom i Religiom Arabskim rzadko się udaje, bo NPC odbija ziemię przez około 20 tur, zanim zmęczenie pozwoli mu ją oddać. Do rozważenia: `ACCEPT_ANNEXATION_WEARINESS`, `OCCUPATION_TURNS`, `WEARINESS_PER_TURN`.
  > - **Remis zmęczenia:** pierwszy pada napastnik i traci zajęte przez obrońcę prowincje. Religia z jedną prowincją może tak przegrać grę.
  > - **Bonus casus belli** dostają obie strony, więc na szansę wygranej nie wpływa.

  - W „Lista mechanik do decyzji” w kolumnie „Stan” wiersza 5 dopisz „(załatwione w etapie 7a)”.
  - W „Plany” dopisz „dla 7a: `docs/superpowers/plans/23-playable-core-stage-7a.md`.”
- [ ] **Step 3: `CLAUDE.md`.**
  - Liczbę w `# Full suite (currently … tests)` zmień na faktyczną (1355).
  - W opisie `process_turn` zmień „NPC attacks” na „NPC strikes (attacker, then defender)”.
  - Na końcu akapitu „Spec 23” dopisz:

  > Etap 7a: w wojnie uderzają obie strony przez jedną bramkę `WarManager.attack_block_reason(war, striker_id, province_id, state)`; `War.last_strike_turn` i `resting_until` są osobne dla każdej strony, a stanu `OCCUPYING` nie ma. Zdobycze napastnika są w `contested_provinces`, obrońcy w `counter_provinces`; czytaj je przez `provinces_occupied_by` i `occupier_id`, bo surowe listy mogą być nieaktualne. Okupuje najwyżej jedna strona: wynika to z powodu `own_land_first` i z `drop_lost_occupations` przed każdym uderzeniem, więc nowa droga zajęcia prowincji musi przejść przez `attack_province`. O pokoju, nagrodzie i `homeland_secured` decyduje to, kto okupuje albo anektował (`taker_id`), nie `attacker_id`; w `_npc_offer_peace` okupant proponuje pierwszy. `battles_won` i `battles_lost` to bitwy wygrane przez napastnika i przez obrońcę, bez względu na to, kto uderzał. W zdarzeniach `occupied`, `recaptured` i `annexed` `from_id` traci, a `to_id` zyskuje. Test z całymi turami, który nie bada bitew, wyłącza je przez `should_attack_in_war` w podstawionym `AIManager`. Test podwójnego kliknięcia używa `tests/ui/input_guard.gd`, a blokadę w UI ustawia się przed sygnałem i ponownie po odświeżeniu.

- [ ] **Step 4:** `TEST` — PASS, 88 / 1355. `git add CLAUDE.md docs/superpowers/specs/23-playable-core-design.md`, commit `docs: etap 7a w specu i CLAUDE.md (spec 23)`.
- [ ] **Step 5:** Zgłoś użytkownikowi ścieżki zrzutów, liczbę testów, wyniki pomiaru, odstępstwa od planu i otwarte punkty z „Do decyzji użytkownika”.
