# Etap 6b: inicjatywa dyplomatyczna NPC — plan wdrożenia

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** NPC sami zawierają sojusze, zwołują sobory, wysyłają misjonarzy, szukają patrona i wychodzą z więzi, które im szkodzą, a gracz dostaje od nich propozycje w okienku i czyta o ich umowach w podsumowaniu tury.

**Architecture:** `AIManager` tylko wybiera (partner, krok, oś, patron) i losuje przez wstrzyknięty RNG. O tym, co wolno, decydują te same bramki `DiplomacyManager.*_block_reason` co u gracza. Nowy bezstanowy `ProposalManager` rozstrzyga, czy umowa wymaga odpowiedzi gracza: między NPC zawiera ją od razu, a do gracza odkłada w `GameState.pending_proposals`. `TurnManager._npc_diplomacy` łączy jedno z drugim raz na turę. Zdarzenia do podsumowania zapisują same funkcje `DiplomacyManager`, więc nie zależą od tego, kto działał.

**Tech Stack:** Godot 4.8, GDScript 2.0, GUT.

**Spec:** `docs/superpowers/specs/23-playable-core-design.md`, „Etap 6”, podsekcje „6b” oraz „Testy i sprawdzenie”.

## Rozstrzygnięcia i pytania

### Decyzje użytkownika

Użytkownik przyjął wszystkie cztery rozwiązania 2026-12-26. Zmiana każdego punktu to kilka linii.

1. **Co robi NPC, gdy z najlepszym partnerem nic się nie da.** Spec: „najpierw religia ze wspólnym wrogiem, potem najwyższe zaufanie”, a „gdy żaden [krok] nie jest możliwy, NPC nie robi nic”. Przyjęte: NPC przechodzi do następnego kandydata i nie robi nic dopiero wtedy, gdy z nikim nie ma kroku. Alternatywa (jeden partner): NPC może utknąć przy wspólnym wrogu, któremu nie ufa. W pomiarze porównawczym alternatywa dała 11,9 wymiany misjonarzy na partię zamiast 15,0; sojusze (3,7 i 3,9), sobory (1,0 i 1,1) i patronaty (1,5 i 1,4) prawie bez zmian.
2. **Prośba o patronat nie wymaga 50 prestiżu.** Spec wymaga 50 od każdej akcji, ale patronat jest darmowy, a prosi o niego religia słaba. Przyjęte: korzysta z tego samego losu 20% i tej samej jednej akcji na turę, ma pierwszeństwo przed resztą i nie sprawdza prestiżu. Alternatywa: próg 50 także tutaj.
3. **Bunt wasala też zaczyna 10 tur przerwy w patronacie.** Decyzja użytkownika wymienia wypowiedzenie i zwolnienie. Przyjęte: bunt to również rozstanie, inaczej zbuntowany wasal mógłby wrócić do patrona w następnej turze. Alternatywa: przerwa tylko po dwóch wymienionych.
4. **Wasal NPC odchodzi po około 15 turach, także od gracza.** Wynika to z reguły ze specu „do porażki przez wasalstwo zostało 5 tur”. Zmierzone w 70 partiach z graczem, który przyjmuje propozycje: z 64 zakończonych patronatów 60 trwało 15–16 tur, a 4 trwały 2–3 tury (zagrożenie minęło). Od gracza odeszło 8 wasali, w tym 7 po 15–16 turach. Wasal może od razu przejść do innego patrona, a każdy nowy patron dostaje pełną premię (+20 prestiżu, +20 współpracy ekonomicznej). Przyjęte: zostaje zgodnie ze specem, a ewentualna zmiana należy do etapu 9. Okienko prośby o patronat uprzedza, że wasal może odejść.

### Uwagi z recenzji 6a

5. **Filtr zdarzeń.** `TurnManager.PLAYER_TURN_KINDS` wymienia rodzaje, które z tury gracza przechodzą do najbliższego podsumowania: `war_prestige` i sześć rodzajów zmian więzi. Misjonarzy tam nie ma: gracz sam ich wysłał, a dziesiątki takich linii zagłuszyłyby resztę.
6. **Oś soboru NPC** wybiera `AIManager.choose_council_axis`: spośród osi, które przepuszcza bramka, tę z największym poparciem frakcji zwołującego; nigdy oś z poparciem ujemnym; przy remisie większe przesunięcie.
7. **Prognoza soboru** w okienku jest liczona przy każdym otwarciu z bieżących osi, wspólną funkcją z wyborem osi w panelu. Odpowiedź sprawdza bramkę ponownie, a propozycja, której warunki zniknęły, nie otwiera okienka.
8. **Bramki zakładają relację badanej pary**, dlatego przegląd partnerów i patronów pyta najpierw `find_relation` (dotąd `_find_relation`; teraz publiczna, bo woła ją `AIManager`) i pomija pary bez relacji. Pętle idą po religiach, nie po `state.relations`.
9. **Patron, który sam ma patrona:** nie wolno, dla gracza, NPC i UI (kod `patron_is_vassal`). To reguła, którą UI stosowało od początku. W drugą stronę nic się nie zmienia: patron może sam uznać zwierzchnictwo i zachować swoich wasali.
10. **Nowe pola `GameState`** (`pending_proposals`, `next_proposal_turn`, `proposal_refused_until`) czyści `reset()`; `process_turn` czyści tylko `pending_proposals`, bo dwa pozostałe to terminy.

### Przyjęte, gdy spec milczy albo jest nieścisły

11. **Termin propozycji.** Limit i odmowa liczą się od tury, w której propozycja powstała: propozycja w T → następna od kogokolwiek od T+10; od religii, której gracz odmówił, od T+20.
12. **Wygaśnięcie to nie odmowa.** Okienko blokuje End Turn, więc bez odpowiedzi zostaje tylko propozycja, której warunki zniknęły, zanim gracz ją zobaczył. Dodatkowych 10 tur nie nalicza.
13. **Zamknięta kolejka gracza nie zatrzymuje NPC.** Pomija sojusz, sobór i patronat z graczem, ale może wysłać mu misjonarzy albo zwrócić się do innego NPC.
14. **Sojusznicy nie są partnerami** (spec: „bez sojuszu”), więc NPC nie zwołuje soborów i nie wysyła misjonarzy do sojusznika.
15. **Najsilniejszy patron:** najwięcej prowincji, potem prestiż, potem kolejność religii. Bramka i tak mierzy przewagę prowincjami.
16. **Wyjście z więzi nie zajmuje akcji** i nie zależy od losu 20%: wypowiedzenie zwierzchnictwa jest pewne, gdy warunek zachodzi. Zerwanie sojuszu ma osobny los na każdego wrogiego sojusznika. Oba sojusznicze NPC losują niezależnie, więc taki sojusz rozpada się szybciej niż sojusz z graczem. W turze rozstania były wasal i dawny patron NPC nie są dla siebie partnerami (`diplomatic_partners` pomija parę z `vassalage_ended_turn` równym bieżącej turze).
17. **„Zagrożenie minęło”** to zaprzeczenie warunku prośby (`is_threatened` z pominięciem patrona). „Zostało 5 tur” oznacza `vassalage_turns` ≥ 15.
18. **Miejsce w turze:** po wojnach i interdyktach NPC, przed misjonarzami. NPC nie proponuje przyjaźni religii, którą właśnie zaatakował, a zaatakowany może od razu prosić o patronat.
19. **Odnawianie premii za patronat (etap 5b) wypada.** `suzerainty_bonus_turn` i `release_relief_turn` pilnowały, żeby para nie zbierała premii w kółko. Przerwa 10 tur robi to samo, więc premia i spadek napięcia należą się przy każdym patronacie, a pola, funkcje i `%VassalBonusLabel` znikają.
20. **Limit misjonarzy** liczy wymiany według nowego pola `MissionaryMission.initiator_id`. Powód `target_limit` znika, bo pełny limit odbiorcy już nie przeszkadza.
21. **Zmiana prestiżu w okienku pokoju** dotyczy tylko tego okienka, zgodnie ze zdaniem w specu; przyciski pokoju w panelu prowincji się nie zmieniają. Liczba uwzględnia, że prestiż nie spada poniżej zera.
22. **Podsumowanie.** Umowy między NPC trafiają do części „świat”. Misjonarze między NPC nie są pokazywani (14,6 wymiany na partię, a zmieniają tylko zaufanie). Misjonarzy wysłanych do gracza widzi gracz. Bunt wasala między NPC, dotąd niewidoczny, dochodzi do listy.
23. **Teksty zdarzeń** nie odmieniają nazw religii, bo część jest w liczbie mnogiej: „Nowy sojusz: A, B.”, a nie „A zawiera sojusz z B”.

## Zasady

- Identyfikatory po angielsku, teksty UI, komentarze i commity po polsku z pełnymi znakami. Wcięcia tabulatorami. Węzły przez `%Name`. Sygnały przez `emit_signal("nazwa")`.
- Bloki `diff` są względem stanu po poprzednim zadaniu i pochodzą wprost z gita. Można je zapisać do pliku i nałożyć przez `git apply PLIK` albo wprowadzić ręcznie. „Nowy plik” to cała treść.
- Po dodaniu pliku `.gd` uruchom `godot --headless --path . --import` i commituj też jego `.uid`.
- Plik testów, który się nie parsuje, GUT po cichu pomija. Zawsze porównuj liczbę skryptów i testów.
- **Szybka komenda testów (`TEST`)** jest w Tasku 0. Nigdy dwóch przebiegów naraz: logi są wspólne. Pojedynczy plik: `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gtest=res://tests/engine/PLIK.gd -gexit`.
- **Liczby są ZMIERZONE** na prototypie (kopia repo), pełną suitą po każdym zadaniu:

| Po zadaniu | Skrypty | Testy |
|---|---|---|
| start (`a623149`) | 84 | 1259 |
| 1 | 84 | 1260 (+1) |
| 2 | 84 | 1261 (+1) |
| 3 | 84 | 1260 (+2, −3) |
| 4 | 84 | 1262 (+2) |
| 5 | 84 | 1264 (+2) |
| 6 | 84 | 1268 (+4) |
| 7 | 85 | 1280 (+12) |
| 8 | 85 | 1284 (+4) |
| 9 | 86 | 1298 (+14) |
| 10 | 86 | 1309 (+11) |

- `tests/engine/test_full_game.gd` ma przechodzić **bez zmian**. Jeśli bierna partia kończy się przed turą 40, zatrzymaj się i zgłoś; nie zmieniaj progów.
- Nigdy `git add -A`; pliki dodawaj po nazwie. `cmux-assets/` zostaje poza repo. Bez push.
- Każdy commit kończy się, po pustej linii, linią `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`.
- Poza zakresem: sojusze obronne, koalicje i kontratak (7), cechy religii (8), strojenie (9). NPC nie zwalniają wasali i nie proponują graczowi zostania ich wasalem.

### Co sprawdził prototyp, a czego nie

Sprawdzone na kopii repo (`/tmp/s6b-proto`):
- cały kod z Tasków 1–10: pełna suita zielona po każdym zadaniu, z liczbami z tabeli;
- testy każdego zadania na kodzie sprzed niego: nie przechodzą dokładnie te, które podają kroki „FAIL”;
- losowość: pełna suita 5 razy na końcowym kodzie, za każdym razem zielona. Testy silnika z szansami podniesionymi z 20% do 100%: nie przechodzi tylko test samych 20%. Tak znalezione zostały testy z ostatnich wierszy tabeli niżej;
- 70 biernych partii przed i po, a po zmianach także z graczem, który przyjmuje każdą propozycję (wyniki w Tasku 11): najwcześniejszy koniec w turze 48, tak samo jak przed zmianami. Po tym pomiarze zmieniły się tylko teksty okienek i testy;
- długość patronatów w tych samych partiach (osobny skrypt, wyniki w pytaniu 4 i w uwagach do etapu 9);
- skrypt okna z Tasku 11, ale tylko z `--headless`: wszystkie asercje przeszły. NPC sam złożył graczowi propozycję w ciągu pierwszych 10 tur w każdym z odczytanych przebiegów. Rozmiar w pikselach (1280x720) podaje w tym trybie atrapa ekranu, więc niczego nie dowodzi.

Niesprawdzone:
- prawdziwe okno 1280x720: brak zrzutów i oceny wyglądu (w trybie `--headless` okno miało wysokość 1280, więc wynik „w oknie” nic nie mówi o wysokości 720);
- wariant z jednym partnerem (pytanie 1) mierzony był przed zmianą wygasania propozycji; oba porównywane przebiegi pochodzą z tej samej wersji;
- zerwanie wrogiego sojuszu w prawdziwej partii: działa w testach, ale w 70 partiach nie zdarzyło się ani razu;
- wpływ na balans, gdy gracz aktywnie prowadzi dyplomację.

## Stan silnika, na którym opiera się plan (sprawdzony w kodzie)

- **`set_ai_override`** podmienia cały `AIManager` w `TurnManager`; bez niego `_get_ai()` tworzy świeży, losowy. Przycisk End Turn tworzy własny `TurnManager`, więc testy UI z turą są losowe z natury. Dlatego każda losowa decyzja 6b jest osobną metodą (`should_start_diplomacy`, `should_break_alliance`), którą test może wyłączyć.
- `_clear_turn_events` na początku `process_turn` przepuszcza tylko świeże `war_prestige`, więc bez Tasku 6 sojusz z tury gracza znikałby przed podsumowaniem.
- `send_missionaries` tworzy dwie misje, po jednej w każdą stronę, więc do 6a liczba misji z `source_id` obejmowała też wymiany cudze.
- Patronat kończą trzy drogi: `renounce_suzerainty`, `release_vassal` i `TurnManager._process_vassal_revolts`. Task 3 prowadzi je przez jedno `end_vassalage`.
- `MainShell._show_next_war_decision` otwiera okienka w kolejności: klęska, pokój, potępienie. Propozycje dochodzą na końcu. End Turn jest wtedy zablokowany.
- Na starcie sojusz jest możliwy między Zachodem i Bizancjum: zaufanie 40 i wspólny wróg (islam). Gracz jednej z tych religii zwykle dostaje więc propozycję w pierwszych turach.

### Istniejące testy do zmiany

Nowa treść jest w blokach podanego zadania.

| Test | Dlaczego | Zadanie |
|---|---|---|
| `test_npc_consent.gd`: test limitu misjonarzy | limit liczy tylko wysłane; nowa nazwa `test_missionaries_are_limited_per_pair_and_per_sender` | 1 |
| `test_diplomacy_texts.gd::test_a_running_exchange_is_announced` | nowy tekst limitu, bez limitu odbiorcy | 1 |
| `test_interdicts.gd`: `test_accepting_and_releasing_in_one_turn_pays_once`, `test_suzerainty_bonuses_renew_ten_turns_after_they_were_granted`, `test_swapping_patron_and_vassal_does_not_renew_the_bonuses` | powrót w tej samej turze jest niemożliwy; zastępują je dwa testy przerwy | 3 |
| `test_action_panel.gd::test_missing_suzerainty_bonuses_are_announced_before_the_click` | zastępuje go test zapowiedzi przerwy | 3 |
| `test_world_tab_integration.gd::test_action_panel_stays_inside_1280_in_every_bond` | nowe pole zamiast usuniętego | 3 |
| `test_diplomacy_texts.gd::test_refusals_of_the_npc_say_what_is_missing` | nowy powód `patron_is_vassal` | 4 |
| `test_turn_summary.gd::test_every_event_kind_has_a_text` | siedem nowych rodzajów | 6 |
| `test_diplomacy_manager.gd`: `test_integration_vassalage_lifecycle`, `test_integration_vassal_auto_join_in_turn_manager_pipeline` | wasal bez zagrożenia sam wypowiada zwierzchnictwo; test wyłącza inicjatywę NPC | 10 |
| `test_diplomacy_manager.gd`: `test_interdict_recovers_via_drift`, `test_bootstrap_unlocks_missionaries_for_same_family` | testy samego dryfu zaufania, które losowo zmieniałaby dyplomacja NPC | 10 |

## Chunk 1: punkt odniesienia i decyzje po recenzji 6a

### Task 0: testy i pomiar „przed” (bez commitu)

- [ ] **Step 1:** Upewnij się, że jesteś na gałęzi `spec-23-stage-6b`, a `git status --short` pokazuje najwyżej `cmux-assets/`.
- [ ] **Step 2: `TEST`.** Raz: `mkdir -p /tmp/s6b-gut`. Potem, dosłownie, jako jedno polecenie z katalogu repo (`timeout: 200000`); własny skrypt `.sh` jest zablokowany:

```
rm -f /tmp/s6b-gut/*.log; find tests/ui -name 'test_*.gd' | sort | sed 's|^|res://|' > /tmp/s6b-gut/ui.txt; g() { godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gexit "$1" > /tmp/s6b-gut/$2.log 2>&1; echo "$2 exit $?"; }; (g -gdir=res://tests/engine engine & g "-gtest=$(awk 'NR%5==0' /tmp/s6b-gut/ui.txt | paste -sd, -)" ui0 & g "-gtest=$(awk 'NR%5==1' /tmp/s6b-gut/ui.txt | paste -sd, -)" ui1 & g "-gtest=$(awk 'NR%5==2' /tmp/s6b-gut/ui.txt | paste -sd, -)" ui2 & g "-gtest=$(awk 'NR%5==3' /tmp/s6b-gut/ui.txt | paste -sd, -)" ui3 & g "-gtest=$(awk 'NR%5==4' /tmp/s6b-gut/ui.txt | paste -sd, -)" ui4 & wait); grep -hE 'Failing Tests|\[Failed\]|SCRIPT ERROR|Parse Error' /tmp/s6b-gut/*.log; cat /tmp/s6b-gut/*.log | awk '/^Scripts/{s+=$2} /^Tests/{t+=$2} /^Passing Tests/{p+=$3} END{print "SUMA skrypty",s,"testy",t,"przechodzi",p}'
```

  Gdy katalog logów jest pusty (pierwsze uruchomienie), zsh wypisze na początku `no matches found`; to nieszkodliwe, reszta polecenia się wykona.

  PASS = sześć razy `exit 0`, brak linii o błędach, `przechodzi` równe `testy`, liczby jak w tabeli. Oczekiwane teraz: 84 / 1259.
- [ ] **Step 3: skrypt pomiaru.** Zapisz jako `/tmp/s6b-measure.gd` (działa na kodzie przed 6b i po nim):

```gdscript
extends SceneTree

# Bierne partie: gracz nic nie robi. Działa na kodzie sprzed etapu 6b i po nim: dyplomację liczy z różnic stanu.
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
			tm.process_turn(gs)
			counts["tury"] += 1
			for event: Dictionary in gs.turn_events:
				match event["kind"]:
					"interdict": counts["interdykty"] += 1
					"war_ended": counts["zakończone wojny"] += 1
					"vassal_revolt": counts["bunty wasali"] += 1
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

- [ ] **Step 4: zestawienie.** Zapisz jako `/tmp/s6b-stats.py`:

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

- [ ] **Step 5: pomiar.** Raz: `mkdir -p /tmp/s6b-before /tmp/s6b-after /tmp/s6b-accept`. Potem jako jedno polecenie z katalogu repo (`timeout: 600000`), siedem procesów z osobnymi logami:

```
(for r in islam western_christianity eastern_christianity zoroastrianism coptic_christianity arabian_paganism slavic_paganism; do godot --headless --path . -s /tmp/s6b-measure.gd -- $r > /tmp/s6b-before/$r.log 2>&1 & done; wait); python3 /tmp/s6b-stats.py /tmp/s6b-before
```

  Oczekiwane: 70 partii, brak `ERROR`, wyniki jak w kolumnie „przed” w Tasku 11. Sojusze, sobory, wymiany, patronaty i propozycje są zerowe.

### Task 1: limit misjonarzy liczy tylko wysłane

**Files:** Modify `scripts/engine/MissionaryMission.gd`, `scripts/engine/DiplomacyManager.gd`, `scripts/ui/DiplomacyTexts.gd`; Test `tests/engine/test_npc_consent.gd`, `tests/ui/test_diplomacy_texts.gd`

Jedna funkcja `missionary_exchanges` służy bramce, a bramka graczowi, NPC i panelowi.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/engine/test_npc_consent.gd b/tests/engine/test_npc_consent.gd
index 608af56..fb2017b 100644
--- a/tests/engine/test_npc_consent.gd
+++ b/tests/engine/test_npc_consent.gd
@@ -328,29 +328,41 @@ func test_another_axis_can_still_open_the_council() -> void:
 
 # === Misjonarze ===
 
-func test_missionaries_are_limited_per_pair_and_per_religion() -> void:
+func _friendly_world() -> Node:
 	var gs := _state()
 	for religion: Religion in gs.all_religions():
 		for other: Religion in gs.all_religions():
 			if religion.id < other.id:
 				_rel(gs, religion.id, other.id, 60.0)
+	return gs
+
+func test_missionaries_are_limited_per_pair_and_per_sender() -> void:
+	var gs := _friendly_world()
 	assert_true(dm.send_missionaries(gs, ISLAM, EAST))
 	assert_eq(_prestige(gs, ISLAM), 990)
 	assert_eq(dm.missionaries_block_reason(gs, ISLAM, EAST), "pair_active")
 	assert_eq(dm.missionaries_block_reason(gs, EAST, ISLAM), "pair_active", "ta sama wymiana")
 	assert_false(dm.send_missionaries(gs, ISLAM, EAST))
 	assert_eq(_prestige(gs, ISLAM), 990)
-	# Wymiana, którą zaczął ktoś inny, też zajmuje miejsce.
-	assert_true(dm.send_missionaries(gs, COPTS, ISLAM))
+	assert_true(dm.send_missionaries(gs, ISLAM, COPTS))
 	assert_true(dm.send_missionaries(gs, ISLAM, ARABS))
 	assert_eq(dm.missionary_exchanges(gs, ISLAM), DiplomacyManager.MISSIONARIES_MAX_EXCHANGES)
 	assert_eq(dm.missionaries_block_reason(gs, ISLAM, ZORO), "limit")
-	assert_eq(dm.missionaries_block_reason(gs, ZORO, ISLAM), "target_limit")
-	assert_eq(dm.missionaries_block_reason(gs, ZORO, SLAVS), "")
+	assert_eq(dm.missionaries_block_reason(gs, ZORO, ISLAM), "", "wyczerpany limit religii nie broni innym wysyłać do niej")
 	for i in DiplomacyManager.MISSIONARIES_TURNS:
 		TurnManager.new()._process_missionaries(gs)
 	assert_eq(dm.missionaries_block_reason(gs, ISLAM, EAST), "", "po powrocie miejsca się zwalniają")
 
+# Decyzja użytkownika (etap 6b): do limitu liczą się tylko wymiany, które religia sama wysłała.
+func test_received_missionaries_do_not_use_up_the_limit() -> void:
+	var gs := _friendly_world()
+	for sender_id: String in [EAST, COPTS, ARABS]:
+		assert_true(dm.send_missionaries(gs, sender_id, ISLAM), sender_id)
+	assert_eq(dm.missionary_exchanges(gs, ISLAM), 0)
+	assert_eq(dm.missionary_exchanges(gs, EAST), 1)
+	assert_eq(dm.missionaries_block_reason(gs, ISLAM, EAST), "pair_active", "jedna wymiana na parę zostaje")
+	assert_true(dm.send_missionaries(gs, ISLAM, ZORO))
+
 func test_missionaries_gate_names_the_reason_and_needs_no_consent() -> void:
 	var gs := _state()
 	var rel := _rel(gs, ISLAM, EAST, 30.1, DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE)
diff --git a/tests/ui/test_diplomacy_texts.gd b/tests/ui/test_diplomacy_texts.gd
index 32bc49f..b03a13e 100644
--- a/tests/ui/test_diplomacy_texts.gd
+++ b/tests/ui/test_diplomacy_texts.gd
@@ -33,6 +33,7 @@ func _terms(panel: ActionPanel) -> String:
 
 func _add_mission(state: Node, source_id: String, target_id: String) -> void:
 	var mission := MissionaryMission.new()
+	mission.initiator_id = source_id
 	mission.source_id = source_id
 	mission.target_id = target_id
 	state.missionary_missions.append(mission)
@@ -189,12 +190,12 @@ func test_a_running_exchange_is_announced() -> void:
 	panel.get_node("%MissionariesButton").emit_signal("pressed")
 	assert_true(panel.get_node("%MissionariesButton").disabled)
 	assert_string_contains(_terms(panel), "Misjonarze: Wymiana misjonarzy z tą religią już trwa.")
-	# Limit wymian: najpierw cudzy, potem własny (bramka sprawdza własny wcześniej).
+	# Limit obejmuje tylko wymiany wysłane przez gracza.
 	state.missionary_missions.clear()
 	for i in DiplomacyManager.MISSIONARIES_MAX_EXCHANGES:
 		_add_mission(state, EAST, COPTS)
-	assert_eq(DiplomacyTexts.missionaries(state, "islam", EAST), "Ta religia bierze już udział w 3 wymianach naraz.")
+	assert_eq(DiplomacyTexts.missionaries(state, "islam", EAST), "")
 	for i in DiplomacyManager.MISSIONARIES_MAX_EXCHANGES:
 		_add_mission(state, "islam", COPTS)
 	assert_eq(DiplomacyTexts.missionaries(state, "islam", EAST),
-		"Bierzesz już udział w 3 wymianach naraz: to najwięcej, ile można.")
+		"Twoje misje w toku: 3. Więcej naraz nie wyślesz.")
```

- [ ] **Step 2:** Uruchom oba pliki — FAIL (27 z 30 przechodzi): `test_missionaries_are_limited_per_pair_and_per_sender`, `test_received_missionaries_do_not_use_up_the_limit`, `test_a_running_exchange_is_announced`.
- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/DiplomacyManager.gd b/scripts/engine/DiplomacyManager.gd
index a0f5f7d..ad2fda0 100644
--- a/scripts/engine/DiplomacyManager.gd
+++ b/scripts/engine/DiplomacyManager.gd
@@ -59,7 +59,7 @@ const BLOCK_TENSION_FOR_DIALOGUE := 85.0	   # napięcie >85 blokuje dialog
 const MISSIONARIES_PRESTIGE_COST := 10
 const MISSIONARIES_TRUST_THRESHOLD := 30.0
 const MISSIONARIES_TURNS := 3
-const MISSIONARIES_MAX_EXCHANGES := 3		   # tyle wymian w toku na religię, licząc obie strony; jedna na parę
+const MISSIONARIES_MAX_EXCHANGES := 3		   # tyle wysłanych wymian w toku na religię; jedna wymiana na parę
 const MISSIONARIES_TRUST_GAIN := 10.0
 const MISSIONARIES_EXCLUSIVITY_BLOCK := 20.0   # C<20 → Ekskluzywizm>80 source blokuje wysyłkę misjonarzy. Celowo odrębne od ALLIANCE_EXCLUSIVITY_BLOCK — declare_alliance ma węższą blokadę (Task 6: + Synkretyzm partnera).
 
@@ -570,12 +570,12 @@ func ecumenical_council(state: Node, source_id: String, target_id: String, axis:
 	rel.council_turn = state.current_turn
 	return true
 
-# Każda wymiana to dwie misje, po jednej w każdą stronę, więc wymiany religii to misje, które sama wysłała.
+# Wymiany, które zaczęła ta religia. Każda to dwie misje, po jednej w każdą stronę; cudzych nie liczymy.
 func missionary_exchanges(state: Node, religion_id: String) -> int:
-	return state.missionary_missions.filter(
-		func(m: MissionaryMission) -> bool: return m.source_id == religion_id).size()
+	return state.missionary_missions.filter(func(m: MissionaryMission) -> bool:
+		return m.initiator_id == religion_id and m.source_id == religion_id).size()
 
-# "" = można wysłać; inaczej powód z _parties_block_reason | "pair_active" | "limit" (nasz) | "target_limit"
+# "" = można wysłać; inaczej powód z _parties_block_reason | "pair_active" | "limit"
 # | "exclusivity" | "tension" | "trust" | "prestige". Druga strona nie wyraża zgody.
 func missionaries_block_reason(state: Node, source_id: String, target_id: String) -> String:
 	var parties := _parties_block_reason(state, source_id, target_id)
@@ -586,8 +586,6 @@ func missionaries_block_reason(state: Node, source_id: String, target_id: String
 			return "pair_active"
 	if missionary_exchanges(state, source_id) >= MISSIONARIES_MAX_EXCHANGES:
 		return "limit"
-	if missionary_exchanges(state, target_id) >= MISSIONARIES_MAX_EXCHANGES:
-		return "target_limit"
 	var source: Religion = state.get_religion(source_id)
 	if source.get_axis("C") < MISSIONARIES_EXCLUSIVITY_BLOCK:
 		return "exclusivity"
@@ -606,11 +604,13 @@ func send_missionaries(state: Node, source_id: String, target_id: String) -> boo
 	var gain_modifier := _axis_trust_gain_modifier(source)
 	source.add_prestige(-action_cost(state, MISSIONARIES_PRESTIGE_COST, source_id, target_id))
 	var m1 := MissionaryMission.new()
+	m1.initiator_id = source_id
 	m1.source_id = source_id
 	m1.target_id = target_id
 	m1.turns_remaining = MISSIONARIES_TURNS
 	state.missionary_missions.append(m1)
 	var m2 := MissionaryMission.new()
+	m2.initiator_id = source_id
 	m2.source_id = target_id
 	m2.target_id = source_id
 	m2.turns_remaining = MISSIONARIES_TURNS
diff --git a/scripts/engine/MissionaryMission.gd b/scripts/engine/MissionaryMission.gd
index 53f8374..3819710 100644
--- a/scripts/engine/MissionaryMission.gd
+++ b/scripts/engine/MissionaryMission.gd
@@ -1,6 +1,7 @@
 class_name MissionaryMission
 extends Resource
 
+@export var initiator_id: String = ""			# religia, która zaczęła wymianę; obie misje pary mają tę samą
 @export var source_id: String = ""				# religia wysyłająca misjonarza
 @export var target_id: String = ""				# religia przyjmująca misjonarza
 @export var turns_remaining: int = 0			# tury do powrotu (start: 3)
diff --git a/scripts/ui/DiplomacyTexts.gd b/scripts/ui/DiplomacyTexts.gd
index 702391b..59e989b 100644
--- a/scripts/ui/DiplomacyTexts.gd
+++ b/scripts/ui/DiplomacyTexts.gd
@@ -69,9 +69,7 @@ static func missionaries(state: Node, player_id: String, target_id: String) -> S
 		"pair_active":
 			return "Wymiana misjonarzy z tą religią już trwa."
 		"limit":
-			return "Bierzesz już udział w %d wymianach naraz: to najwięcej, ile można." % DiplomacyManager.MISSIONARIES_MAX_EXCHANGES
-		"target_limit":
-			return "Ta religia bierze już udział w %d wymianach naraz." % DiplomacyManager.MISSIONARIES_MAX_EXCHANGES
+			return "Twoje misje w toku: %d. Więcej naraz nie wyślesz." % DiplomacyManager.MISSIONARIES_MAX_EXCHANGES
 		"exclusivity":
 			return "Twój Ekskluzywizm blokuje (Synkretyzm <%d)." % int(DiplomacyManager.MISSIONARIES_EXCLUSIVITY_BLOCK)
 		"tension":
```

- [ ] **Step 4:** `TEST` — PASS, 84 / 1260.
- [ ] **Step 5:** `git add` pięciu plików z listy, commit `feat: limit misjonarzy liczy tylko wysłane wymiany (spec 23)`.

### Task 2: pokonany wasal nie liczy się do zwycięstwa

**Files:** Modify `scripts/engine/VictoryManager.gd`; Test `tests/engine/test_victory_manager_unique.gd`

Wasali liczą dwa warunki: Pentarchia i Reformacja. Oba przechodzą przez `_vassal_count`; nowy warunek liczący wasali ma go użyć.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/engine/test_victory_manager_unique.gd b/tests/engine/test_victory_manager_unique.gd
index cfb2ff2..0b6a656 100644
--- a/tests/engine/test_victory_manager_unique.gd
+++ b/tests/engine/test_victory_manager_unique.gd
@@ -153,6 +153,20 @@ func test_east_christianity_pentarchy_requires_3_simultaneous_vassals():
 	var vm := VictoryManager.new()
 	assert_eq(vm.evaluate_unique_victory(rel, gs), "east_christianity_pentarchy")
 
+# Decyzja użytkownika (etap 6b): wasal, który przegrał, nie liczy się patronowi.
+func test_defeated_vassals_do_not_count_toward_victory():
+	for row: Array in [["eastern_christianity", "east_christianity_pentarchy", ["coptic_christianity", "judaism", "zoroastrianism"]],
+			["western_christianity", "western_reformation", ["coptic_christianity", "judaism", "zoroastrianism", "islam"]]]:
+		var gs := _make_state()
+		var patron: Religion = gs.get_religion(row[0])
+		patron.prestige = VictoryManager.WESTERN_PRESTIGE_REQUIRED
+		for id: String in row[2]:
+			gs.get_religion(id).suzerain_id = patron.id
+		var vm := VictoryManager.new()
+		assert_eq(vm.evaluate_unique_victory(patron, gs), row[1])
+		gs.get_religion("judaism").defeated_at_turn = 5
+		assert_eq(vm.evaluate_unique_victory(patron, gs), "", row[0])
+
 func test_east_christianity_pentarchy_blocked_with_2_vassals():
 	var gs := _make_state()
 	var rel: Religion = gs.get_religion("eastern_christianity")
```

- [ ] **Step 2:** Uruchom plik — FAIL (47 z 48): `test_defeated_vassals_do_not_count_toward_victory`.
- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/VictoryManager.gd b/scripts/engine/VictoryManager.gd
index 4760b89..459a78e 100644
--- a/scripts/engine/VictoryManager.gd
+++ b/scripts/engine/VictoryManager.gd
@@ -526,11 +526,12 @@ func _holds_renaissance_lands(religion: Religion, state: Node) -> bool:
 	return state.province_graph.provinces_with_owner(religion.id).size() >= ZOROASTRIANISM_PROVINCES_REQUIRED
 
 func _east_christianity_pentarchy_satisfied(religion: Religion, state: Node) -> bool:
-	var vassal_count: int = 0
-	for r: Religion in state.all_religions():
-		if r.suzerain_id == religion.id:
-			vassal_count += 1
-	return vassal_count >= EAST_CHRISTIANITY_VASSALS_REQUIRED
+	return _vassal_count(religion, state) >= EAST_CHRISTIANITY_VASSALS_REQUIRED
+
+# Bez wasali, którzy przegrali (spec 23, etap 6b).
+func _vassal_count(religion: Religion, state: Node) -> int:
+	return state.all_religions().filter(func(r: Religion) -> bool:
+		return r.suzerain_id == religion.id and r.defeated_at_turn == -1).size()
 
 func _islam_caliphate_satisfied(religion: Religion, state: Node) -> bool:
 	# Null guard: custom mapy mogą nie zawierać mekki lub jerozolimy.
@@ -560,11 +561,7 @@ func _western_reformation_satisfied(religion: Religion, state: Node) -> bool:
 		return false
 	if religion.prestige < WESTERN_PRESTIGE_REQUIRED:
 		return false
-	var vassal_count: int = 0
-	for r: Religion in state.all_religions():
-		if r.suzerain_id == religion.id:
-			vassal_count += 1
-	return vassal_count >= WESTERN_VASSALS_REQUIRED
+	return _vassal_count(religion, state) >= WESTERN_VASSALS_REQUIRED
 
 func _hindu_dharma_satisfied(religion: Religion, state: Node) -> bool:
 	# Spec 13 §5.2: kontrola ≥ HINDU_PROVINCES_REQUIRED prowincji przez ≥ HINDU_DHARMA_TURNS_REQUIRED kolejnych tur.
```

- [ ] **Step 4:** `TEST` — PASS, 84 / 1261.
- [ ] **Step 5:** `git add` dwóch plików, commit `feat: pokonany wasal nie liczy się do zwycięstwa (spec 23)`.

### Task 3: dziesięć tur przerwy w patronacie

**Files:** Modify `scripts/engine/RelationState.gd`, `scripts/engine/DiplomacyManager.gd`, `scripts/engine/TurnManager.gd`, `scripts/ui/DiplomacyTexts.gd`, `scripts/ui/world/ActionPanel.gd`, `scenes/ui/world/ActionPanel.tscn`; Test `tests/engine/test_interdicts.gd`, `tests/ui/test_action_panel.gd`, `tests/ui/test_world_tab_integration.gd`

Jedno pole na parę, niezależnie od tego, kto był patronem. Powód z numerem tury stoi w `%TermsLabel`, a przerwę zapowiada też okno potwierdzenia.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/engine/test_interdicts.gd b/tests/engine/test_interdicts.gd
index 3e462f5..b5176ba 100644
--- a/tests/engine/test_interdicts.gd
+++ b/tests/engine/test_interdicts.gd
@@ -412,32 +412,43 @@ func _trusting_pair(gs: Node) -> RelationState:
 	rel.theological_trust = 100.0
 	return rel
 
-# Darmowe zwolnienie nie może być źródłem prestiżu, współpracy ani spokoju.
-func test_accepting_and_releasing_in_one_turn_pays_once() -> void:
-	var gs := _state()
-	var rel := _trusting_pair(gs)
-	for i in 3:
-		assert_true(dm.recognize_suzerainty(gs, COPTS, ISLAM), "przyjęcie działa bez premii")
-		assert_true(dm.release_vassal(gs, ISLAM, COPTS), "zwolnienie działa bez spadku napięcia")
-	assert_eq(_prestige(gs, ISLAM), 1000 + DiplomacyManager.SUZERAINTY_PATRON_PRESTIGE_GAIN)
-	assert_eq(rel.economic_cooperation, DiplomacyManager.SUZERAINTY_ECON_GAIN)
-	assert_eq(rel.military_tension, 40.0)
-
-# Cykl bez premii (tury 19 i 29) nie przesuwa terminu.
-func test_suzerainty_bonuses_renew_ten_turns_after_they_were_granted() -> void:
+# Decyzja użytkownika (etap 6b): po rozstaniu w turze T ta sama para wraca do patronatu od T+10.
+# Dzięki temu darmowe zwolnienie nie jest źródłem prestiżu, współpracy ani spokoju.
+func test_a_parted_pair_returns_to_patronage_after_ten_turns() -> void:
+	for how: String in ["release", "renounce", "revolt"]:
+		var gs := _state()
+		var rel := _trusting_pair(gs)
+		gs.get_religion(ISLAM).axes["A"] = 50.0
+		var client: Religion = gs.get_religion(COPTS)
+		gs.current_turn = 30
+		assert_true(dm.recognize_suzerainty(gs, COPTS, ISLAM), how)
+		match how:
+			"release": assert_true(dm.release_vassal(gs, ISLAM, COPTS))
+			"renounce": assert_true(dm.renounce_suzerainty(gs, COPTS))
+			"revolt":
+				client.dominant_faction().tension = 90.0
+				TurnManager.new()._process_vassal_revolts(gs)
+		assert_eq(client.suzerain_id, "", how)
+		assert_eq(rel.vassalage_ended_turn, 30, how)
+		rel.military_tension = 0.0
+		for row: Array in [[30, "parted"], [39, "parted"], [40, ""]]:
+			gs.current_turn = row[0]
+			assert_eq(dm.suzerainty_block_reason(gs, COPTS, ISLAM), row[1], "%s, tura %d" % [how, row[0]])
+			# Zamiana ról nie obchodzi przerwy.
+			var swapped := dm.suzerainty_block_reason(gs, ISLAM, COPTS)
+			assert_eq(swapped, row[1], "%s, zamiana ról, tura %d" % [how, row[0]])
+
+func test_every_patronage_after_the_break_pays_in_full() -> void:
 	var gs := _state()
 	var rel := _trusting_pair(gs)
-	for row: Array in [[10, 0, 1], [19, 1, 1], [20, 0, 2], [29, 1, 2], [30, 0, 3]]:
-		gs.current_turn = row[0]
-		var granted: int = row[2]
-		var what := "tura %d" % row[0]
-		assert_eq(dm.suzerainty_bonus_wait(gs, rel), row[1], what)
-		assert_eq(dm.release_relief_wait(gs, rel), row[1], what)
+	for i: int in [1, 2]:
 		assert_true(dm.recognize_suzerainty(gs, COPTS, ISLAM))
 		assert_true(dm.release_vassal(gs, ISLAM, COPTS))
-		assert_eq(_prestige(gs, ISLAM), 1000 + granted * DiplomacyManager.SUZERAINTY_PATRON_PRESTIGE_GAIN, what)
-		assert_eq(rel.economic_cooperation, granted * DiplomacyManager.SUZERAINTY_ECON_GAIN, what)
-		assert_eq(rel.military_tension, 50.0 - granted * DiplomacyManager.RELEASE_TENSION_DROP, what)
+		assert_false(dm.recognize_suzerainty(gs, COPTS, ISLAM), "w tej samej turze już nie")
+		assert_eq(_prestige(gs, ISLAM), 1000 + i * DiplomacyManager.SUZERAINTY_PATRON_PRESTIGE_GAIN)
+		assert_eq(rel.economic_cooperation, i * DiplomacyManager.SUZERAINTY_ECON_GAIN)
+		assert_eq(rel.military_tension, 50.0 - i * DiplomacyManager.RELEASE_TENSION_DROP)
+		gs.current_turn += DiplomacyManager.VASSALAGE_REPEAT_TURNS
 
 func test_vassalage_cannot_be_ended_after_defeat_or_game_over() -> void:
 	for reason: String in ["defeated", "game_over"]:
@@ -458,25 +469,5 @@ func test_vassalage_cannot_be_ended_after_defeat_or_game_over() -> void:
 			assert_eq(gs.get_religion(client_id).suzerain_id, patron_id, what)
 			assert_eq(gs.defeat_progress[client_id]["vassalage_turns"], 7, what)
 			assert_eq(rel.military_tension, 40.0, what)
-			assert_eq(rel.release_relief_turn, -1, what)
+			assert_eq(rel.vassalage_ended_turn, -1, what)
 			assert_eq(_prestige(gs, ISLAM), 1000, what)
-
-# Liczy się para: zamiana ról patrona i wasala nie daje drugiej premii ani drugiego spadku napięcia.
-func test_swapping_patron_and_vassal_does_not_renew_the_bonuses() -> void:
-	var gs := _state()
-	var rel := _trusting_pair(gs)
-	gs.get_religion(ISLAM).axes["A"] = 50.0
-	var gain := DiplomacyManager.SUZERAINTY_PATRON_PRESTIGE_GAIN
-	# [tura, patron, wasal, prestiż islamu, prestiż Koptów, ile razy przyznano bonusy pary]
-	for row: Array in [
-			[1, ISLAM, COPTS, 1000 + gain, 1000, 1],
-			[1, COPTS, ISLAM, 1000 + gain, 1000, 1],
-			[1 + DiplomacyManager.SUZERAINTY_BONUS_RENEWAL_TURNS, COPTS, ISLAM, 1000 + gain, 1000 + gain, 2]]:
-		var what := "tura %d, patron %s" % [row[0], row[1]]
-		gs.current_turn = row[0]
-		assert_true(dm.recognize_suzerainty(gs, row[2], row[1]), what)
-		assert_true(dm.release_vassal(gs, row[1], row[2]), what)
-		assert_eq(_prestige(gs, ISLAM), row[3], what)
-		assert_eq(_prestige(gs, COPTS), row[4], what)
-		assert_eq(rel.economic_cooperation, row[5] * DiplomacyManager.SUZERAINTY_ECON_GAIN, what)
-		assert_eq(rel.military_tension, 50.0 - row[5] * DiplomacyManager.RELEASE_TENSION_DROP, what)
diff --git a/tests/ui/test_action_panel.gd b/tests/ui/test_action_panel.gd
index ac98e6d..54f8e4a 100644
--- a/tests/ui/test_action_panel.gd
+++ b/tests/ui/test_action_panel.gd
@@ -592,29 +592,29 @@ func test_leaving_vassalage_needs_confirmation():
 		assert_false(p.get_node("%RenounceButton").visible)
 		assert_false(p.get_node("%ReleaseButton").visible)
 
-func test_missing_suzerainty_bonuses_are_announced_before_the_click():
+func test_the_break_in_patronage_is_announced_before_and_after_the_click():
 	var state := _make_state()
 	add_child_autofree(state)
-	var rel := DiplomacyManager.new().get_or_create_relation(state, "islam", "western_christianity")
+	state.current_turn = 30
 	var west: Religion = state.get_religion("western_christianity")
-	var p := await _instance(state, "western_christianity")
-	var label: Label = p.get_node("%VassalBonusLabel")
-	var dialog: ConfirmationDialog = p.get_node("%ConfirmDialog")
-	assert_false(label.visible, "premia czeka na pierwsze przyjęcie")
-	rel.suzerainty_bonus_turn = state.current_turn
-	rel.release_relief_turn = state.current_turn
-	p.refresh()
-	assert_true(label.visible)
-	assert_string_contains(label.text, "za 10 tur")
 	west.suzerain_id = "islam"
-	p.refresh()
-	assert_false(label.visible, "nie ma czego przyjmować")
-	p.get_node("%ReleaseButton").emit_signal("pressed")
-	assert_string_contains(dialog.dialog_text, "napięcie nie spadnie (spadek odnowi się za 10 tur)")
-	state.current_turn += DiplomacyManager.SUZERAINTY_BONUS_RENEWAL_TURNS
+	DiplomacyManager.new().get_or_create_relation(state, "islam", west.id).theological_trust = 60.0
+	var p := await _instance(state, west.id)
+	var dialog: ConfirmationDialog = p.get_node("%ConfirmDialog")
 	p.get_node("%ReleaseButton").emit_signal("pressed")
 	assert_string_contains(dialog.dialog_text, "napięcie spada o 10")
+	assert_string_contains(dialog.dialog_text, "Do patronatu możecie wrócić od tury 40.")
+	dialog.emit_signal("confirmed")
 	dialog.hide()
-	west.suzerain_id = ""
+	for button: String in ["VassalPatronButton", "VassalClientButton"]:
+		assert_true(p.get_node("%" + button).visible, button)
+		assert_true(p.get_node("%" + button).disabled, button)
+		assert_eq(p.get_node("%" + button).tooltip_text, "Po rozstaniu możecie wrócić do patronatu od tury 40.")
+	state.current_turn = 40
 	p.refresh()
-	assert_false(label.visible, "premia się odnowiła")
+	assert_false(p.get_node("%TermsLabel").text.contains("Po rozstaniu"))
+	state.get_player_religion().suzerain_id = west.id
+	p.refresh()
+	p.get_node("%RenounceButton").emit_signal("pressed")
+	assert_string_contains(dialog.dialog_text, "Do patronatu możecie wrócić od tury 50.")
+	dialog.hide()
diff --git a/tests/ui/test_world_tab_integration.gd b/tests/ui/test_world_tab_integration.gd
index dae46b5..fea5a65 100644
--- a/tests/ui/test_world_tab_integration.gd
+++ b/tests/ui/test_world_tab_integration.gd
@@ -187,7 +187,7 @@ func test_action_panel_stays_inside_1280_in_every_bond():
 			"patron": west.suzerain_id = player.id
 			"alliance":
 				rel.alliance_active = true
-				rel.suzerainty_bonus_turn = state.current_turn	# widać też informację o odnowieniu premii
+				rel.vassalage_ended_turn = state.current_turn	# widać też powód blokady patronatu
 			"grievance":
 				player.interdict_grievance_from_id = west.id
 				player.interdict_grievance_until = state.current_turn + 5
```

- [ ] **Step 2:** Uruchom te trzy pliki — FAIL: `test_interdicts.gd` się nie parsuje (brak `VASSALAGE_REPEAT_TURNS`; GUT widzi 2 skrypty zamiast 3), a do tego `test_the_break_in_patronage_is_announced_before_and_after_the_click` i `test_action_panel_stays_inside_1280_in_every_bond` (42 z 44).
- [ ] **Step 3: kod**

```diff
diff --git a/scenes/ui/world/ActionPanel.tscn b/scenes/ui/world/ActionPanel.tscn
index 2c7f216..ef0ec30 100644
--- a/scenes/ui/world/ActionPanel.tscn
+++ b/scenes/ui/world/ActionPanel.tscn
@@ -115,11 +115,6 @@ text = "⚔ Rewanż"
 unique_name_in_owner = true
 autowrap_mode = 3
 
-[node name="VassalBonusLabel" type="Label" parent="IndicatorsHBox/RightCol"]
-unique_name_in_owner = true
-visible = false
-autowrap_mode = 3
-
 [node name="PickerContainer" type="VBoxContainer" parent="."]
 unique_name_in_owner = true
 visible = false
diff --git a/scripts/engine/DiplomacyManager.gd b/scripts/engine/DiplomacyManager.gd
index ad2fda0..4be9be6 100644
--- a/scripts/engine/DiplomacyManager.gd
+++ b/scripts/engine/DiplomacyManager.gd
@@ -82,8 +82,7 @@ const SUZERAINTY_ECON_GAIN := 20.0			   # one-time bonus economic_cooperation
 const RENOUNCE_PRESTIGE_LOSS := 10
 const RENOUNCE_TENSION_INCREASE := 30.0
 const RELEASE_TENSION_DROP := 10.0
-# Premia za przyjęcie i spadek napięcia po zwolnieniu: raz na parę, znowu po tylu turach od ostatniego przyznania.
-const SUZERAINTY_BONUS_RENEWAL_TURNS := 10
+const VASSALAGE_REPEAT_TURNS := 10			   # po rozstaniu w turze T ta sama para znowu od T+10; chroni też przed zbieraniem premii
 
 # --- Stałe ekonomii (Plan 06) ---
 const PASSIVE_INCOME_PER_TURN := 5			   # bazowy dochód zasobów wszystkich religii
@@ -652,7 +651,7 @@ func is_threatened(state: Node, religion_id: String, except_id: String = "") ->
 	return false
 
 # "" = można zawrzeć; inaczej "invalid" | "game_over" | "target_defeated" (któraś ze stron) | "has_patron" | "loop"
-# | "at_war" | "dogmatism" | "trust", a gdy odmawia NPC: "npc_advantage" | "npc_threat" (klient) | "npc_tension" (patron).
+# | "at_war" | "parted" | "dogmatism" | "trust", a gdy odmawia NPC: "npc_advantage" | "npc_threat" (klient) | "npc_tension" (patron).
 # Kto proponuje, nie ma znaczenia. Gracz o swoją stronę dba sam, więc odmowa dotyczy tylko NPC.
 func suzerainty_block_reason(state: Node, client_id: String, patron_id: String) -> String:
 	var client: Religion = state.get_religion(client_id)
@@ -670,9 +669,11 @@ func suzerainty_block_reason(state: Node, client_id: String, patron_id: String)
 	var wm := WarManager.new()
 	if wm.find_war(client_id, patron_id, state) != null:
 		return "at_war"
+	var rel := get_or_create_relation(state, client_id, patron_id)
+	if rel.vassalage_ended_turn != -1 and state.current_turn < rel.vassalage_ended_turn + VASSALAGE_REPEAT_TURNS:
+		return "parted"
 	if client.get_axis("A") >= SUZERAINTY_DOGMATYZM_BLOCK:
 		return "dogmatism"
-	var rel := get_or_create_relation(state, client_id, patron_id)
 	if rel.theological_trust <= SUZERAINTY_TRUST_THRESHOLD:
 		return "trust"
 	if not wm.player_decides(client_id, state):
@@ -703,32 +704,16 @@ func recognize_suzerainty(state: Node, client_id: String, patron_id: String) ->
 	var patron: Religion = state.get_religion(patron_id)
 	var rel := get_or_create_relation(state, client_id, patron_id)
 	client.suzerain_id = patron_id
-	if suzerainty_bonus_wait(state, rel) == 0:
-		rel.suzerainty_bonus_turn = state.current_turn
-		patron.add_prestige(SUZERAINTY_PATRON_PRESTIGE_GAIN)
-		rel.economic_cooperation = clampf(rel.economic_cooperation + SUZERAINTY_ECON_GAIN, 0.0, 100.0)
+	patron.add_prestige(SUZERAINTY_PATRON_PRESTIGE_GAIN)
+	rel.economic_cooperation = clampf(rel.economic_cooperation + SUZERAINTY_ECON_GAIN, 0.0, 100.0)
 	return true
 
-# Za ile tur przyjęcie zwierzchnictwa znowu da premię; 0 = da ją teraz. Wspólne z UI.
-func suzerainty_bonus_wait(state: Node, rel: RelationState) -> int:
-	return _renewal_wait(state, rel.suzerainty_bonus_turn)
-
-# To samo dla spadku napięcia po zwolnieniu wasala.
-func release_relief_wait(state: Node, rel: RelationState) -> int:
-	return _renewal_wait(state, rel.release_relief_turn)
-
-func _renewal_wait(state: Node, granted_turn: int) -> int:
-	if granted_turn == -1:
-		return 0
-	return maxi(0, granted_turn + SUZERAINTY_BONUS_RENEWAL_TURNS - state.current_turn)
-
 # Wasal zrywa sam: płaci prestiżem i napięciem. Bez karencji: wasalstwo od razu przestaje blokować wojnę; inne bramki działają dalej (spec 23).
 func renounce_suzerainty(state: Node, client_id: String) -> bool:
 	var client: Religion = state.get_religion(client_id)
 	if client == null or client.suzerain_id == "" or state.is_game_over() or client.defeated_at_turn != -1:
 		return false
-	var rel := get_or_create_relation(state, client_id, client.suzerain_id)
-	_end_vassalage(state, client)
+	var rel := end_vassalage(state, client)
 	client.add_prestige(-RENOUNCE_PRESTIGE_LOSS)
 	rel.military_tension = clampf(rel.military_tension + RENOUNCE_TENSION_INCREASE, 0.0, 100.0)
 	return true
@@ -740,18 +725,19 @@ func release_vassal(state: Node, patron_id: String, client_id: String) -> bool:
 		return false
 	if state.is_game_over() or patron.defeated_at_turn != -1:
 		return false
-	_end_vassalage(state, client)
-	var rel := get_or_create_relation(state, patron_id, client_id)
-	if release_relief_wait(state, rel) == 0:
-		rel.release_relief_turn = state.current_turn
-		rel.military_tension = clampf(rel.military_tension - RELEASE_TENSION_DROP, 0.0, 100.0)
+	var rel := end_vassalage(state, client)
+	rel.military_tension = clampf(rel.military_tension - RELEASE_TENSION_DROP, 0.0, 100.0)
 	return true
 
-# Licznik zeruje się od razu: powrót pod patronat w tej samej turze zaczyna go od nowa.
-func _end_vassalage(state: Node, client: Religion) -> void:
+# Wspólne dla wypowiedzenia, zwolnienia i buntu: zaczyna przerwę pary i zeruje licznik porażki, bo klient może od razu
+# przejść pod innego patrona. Zwraca relację z dawnym patronem.
+func end_vassalage(state: Node, client: Religion) -> RelationState:
+	var rel := get_or_create_relation(state, client.id, client.suzerain_id)
 	client.suzerain_id = ""
+	rel.vassalage_ended_turn = state.current_turn
 	if state.defeat_progress.has(client.id):
 		state.defeat_progress[client.id]["vassalage_turns"] = 0
+	return rel
 
 # "" = można zwołać; inaczej powód z _parties_block_reason | "not_vassal" | "hierarchy" | "cooldown" | "prestige".
 func vassal_council_block_reason(state: Node, patron_id: String, client_id: String) -> String:
diff --git a/scripts/engine/RelationState.gd b/scripts/engine/RelationState.gd
index 8b891ef..25d9fcc 100644
--- a/scripts/engine/RelationState.gd
+++ b/scripts/engine/RelationState.gd
@@ -10,5 +10,4 @@ extends Resource
 @export var vassal_council_cooldown_until: int = 0	  # anty-spam Soboru Wasalnego (per para)
 @export var war_ended_turn: int = -1			# tura końca ostatniej wojny tej pary; -1 = nie było
 @export var council_turn: int = -1			# tura ostatniego soboru ekumenicznego tej pary, kto by nie zwoływał; -1 = nie było
-@export var suzerainty_bonus_turn: int = -1	# tura ostatniej przyznanej premii za przyjęcie zwierzchnictwa; -1 = nie było
-@export var release_relief_turn: int = -1	# tura ostatniego spadku napięcia po zwolnieniu wasala; -1 = nie było
+@export var vassalage_ended_turn: int = -1	# tura końca ostatniego patronatu w tej parze, kto by nie był patronem; -1 = nie było
diff --git a/scripts/engine/TurnManager.gd b/scripts/engine/TurnManager.gd
index b46a5f4..1af6dea 100644
--- a/scripts/engine/TurnManager.gd
+++ b/scripts/engine/TurnManager.gd
@@ -410,8 +410,7 @@ func _process_vassal_revolts(state: Node) -> void:
 		if dom.tension <= DiplomacyManager.REVOLT_FACTION_TENSION_THRESHOLD:
 			continue
 		var patron_id := client.suzerain_id
-		client.suzerain_id = ""
-		var rel := dm.get_or_create_relation(state, client.id, patron_id)
+		var rel := dm.end_vassalage(state, client)
 		rel.military_tension = clampf(rel.military_tension + DiplomacyManager.REVOLT_TENSION_INCREASE, 0.0, 100.0)
 		dom.add_tension(-DiplomacyManager.REVOLT_TENSION_RELIEF)
 		state.record_event("vassal_revolt", client.id, patron_id)
diff --git a/scripts/ui/DiplomacyTexts.gd b/scripts/ui/DiplomacyTexts.gd
index 59e989b..cbce452 100644
--- a/scripts/ui/DiplomacyTexts.gd
+++ b/scripts/ui/DiplomacyTexts.gd
@@ -91,6 +91,9 @@ static func suzerainty(state: Node, client_id: String, patron_id: String) -> Str
 			return "Klient ma już patrona."
 		"loop":
 			return "Patron nie może podlegać własnemu wasalowi."
+		"parted":
+			return "Po rozstaniu możecie wrócić do patronatu od tury %d." % (
+				rel.vassalage_ended_turn + DiplomacyManager.VASSALAGE_REPEAT_TURNS)
 		"dogmatism":
 			return "Dogmatyzm klienta jest za wysoki (≥%d)." % int(DiplomacyManager.SUZERAINTY_DOGMATYZM_BLOCK)
 		"trust":
diff --git a/scripts/ui/world/ActionPanel.gd b/scripts/ui/world/ActionPanel.gd
index 5e1ff90..1c53730 100644
--- a/scripts/ui/world/ActionPanel.gd
+++ b/scripts/ui/world/ActionPanel.gd
@@ -29,7 +29,6 @@ var _pending_action: String = ""	# akcja czekająca na potwierdzenie; otwarty wy
 @onready var _vassal_council_btn: Button = %VassalCouncilButton
 @onready var _renounce_btn: Button = %RenounceButton
 @onready var _release_btn: Button = %ReleaseButton
-@onready var _vassal_bonus_label: Label = %VassalBonusLabel
 @onready var _terms_label: Label = %TermsLabel
 @onready var _rewanz_btn: Button = %RewanzButton
 @onready var _closed_label: Label = %ClosedLabel
@@ -226,12 +225,6 @@ func _refresh_buttons(player: Religion, target: Religion, rel: RelationState) ->
 	for button: Button in [_renounce_btn, _release_btn]:
 		button.disabled = false
 		button.tooltip_text = "Wymaga potwierdzenia"
-	# Przyjęcie działa od razu po kliknięciu, więc brak premii musi być widać wcześniej.
-	var wait := dm.suzerainty_bonus_wait(state, rel)
-	_vassal_bonus_label.visible = wait > 0 and (_vassal_patron_btn.visible or _vassal_client_btn.visible)
-	_vassal_bonus_label.text = "Wasalstwo z tą religią nie da teraz premii (+%d prestiżu patrona, +%d ekonomii). Premia odnowi się za %s." % [
-		DiplomacyManager.SUZERAINTY_PATRON_PRESTIGE_GAIN, int(DiplomacyManager.SUZERAINTY_ECON_GAIN),
-		UIConstants.turns_text(wait)]
 	_rewanz_btn.visible = _grievance_active(player, target)
 	_rewanz_btn.tooltip_text = _rewanz_block_text(player, target) if _rewanz_btn.visible else ""
 	_rewanz_btn.disabled = _rewanz_btn.tooltip_text != ""
@@ -346,17 +339,17 @@ func _request_confirm(kind: String) -> void:
 		_confirm_dialog.dialog_text = "Zerwać sojusz? Sojusznik: %s.\nTracisz %d prestiżu, a napięcie rośnie o %d." % [
 			name, DiplomacyManager.BREAK_ALLIANCE_PRESTIGE_LOSS, int(DiplomacyManager.BREAK_ALLIANCE_TENSION_INCREASE)]
 	elif kind == "renounce":
-		_confirm_dialog.dialog_text = "Wypowiedzieć zwierzchnictwo? Patron: %s.\nTracisz %d prestiżu, a napięcie rośnie o %d." % [
-			name, DiplomacyManager.RENOUNCE_PRESTIGE_LOSS, int(DiplomacyManager.RENOUNCE_TENSION_INCREASE)]
+		_confirm_dialog.dialog_text = "Wypowiedzieć zwierzchnictwo? Patron: %s.\nTracisz %d prestiżu, a napięcie rośnie o %d.\n%s" % [
+			name, DiplomacyManager.RENOUNCE_PRESTIGE_LOSS, int(DiplomacyManager.RENOUNCE_TENSION_INCREASE), _patronage_break_text()]
 	elif kind == "release":
-		var wait := DiplomacyManager.new().release_relief_wait(state, _get_rel())
-		var relief := "napięcie spada o %d" % int(DiplomacyManager.RELEASE_TENSION_DROP)
-		if wait > 0:
-			relief = "napięcie nie spadnie (spadek odnowi się za %s)" % UIConstants.turns_text(wait)
-		_confirm_dialog.dialog_text = "Zwolnić wasala: %s?\nBez kosztu, %s." % [name, relief]
+		_confirm_dialog.dialog_text = "Zwolnić wasala: %s?\nBez kosztu, napięcie spada o %d.\n%s" % [
+			name, int(DiplomacyManager.RELEASE_TENSION_DROP), _patronage_break_text()]
 	_confirm_dialog.reset_size()
 	_confirm_dialog.popup_centered()
 
+func _patronage_break_text() -> String:
+	return "Do patronatu możecie wrócić od tury %d." % (state.current_turn + DiplomacyManager.VASSALAGE_REPEAT_TURNS)
+
 func _on_confirmed() -> void:
 	if _is_closed():
 		return
```

- [ ] **Step 4:** `TEST` — PASS, 84 / 1260 (+2, −3).
- [ ] **Step 5:** `git add` dziewięciu plików z listy, commit `feat: dziesięć tur przerwy w patronacie po rozstaniu (spec 23)`.

### Task 4: kto ma patrona, sam nim nie zostaje

**Files:** Modify `scripts/engine/DiplomacyManager.gd`, `scripts/ui/DiplomacyTexts.gd`; Test `tests/engine/test_npc_consent.gd`, `tests/ui/test_diplomacy_texts.gd`

`test_a_patron_can_still_become_a_vassal` przechodzi od razu: pilnuje, żeby blokada działała tylko w jedną stronę.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/engine/test_npc_consent.gd b/tests/engine/test_npc_consent.gd
index fb2017b..485f463 100644
--- a/tests/engine/test_npc_consent.gd
+++ b/tests/engine/test_npc_consent.gd
@@ -216,6 +216,23 @@ func test_nobody_becomes_the_patron_of_its_own_patron() -> void:
 	assert_false(dm.recognize_suzerainty(gs, EAST, ISLAM))
 	assert_eq(gs.get_religion(EAST).suzerain_id, "")
 
+# Jedna reguła dla gracza, NPC i UI: kto ma patrona, sam nim nie zostanie.
+func test_a_vassal_cannot_become_a_patron() -> void:
+	for player_id: String in [EAST, COPTS, ISLAM]:
+		var gs := _threatened_copts(player_id)
+		assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "", player_id)
+		gs.get_religion(EAST).suzerain_id = WEST
+		assert_eq(dm.suzerainty_block_reason(gs, COPTS, EAST), "patron_is_vassal", player_id)
+		assert_false(dm.recognize_suzerainty(gs, COPTS, EAST))
+
+# W drugą stronę wolno: patron może sam uznać zwierzchnictwo i zachować swoich wasali.
+func test_a_patron_can_still_become_a_vassal() -> void:
+	var gs := _state(EAST)
+	_rel(gs, EAST, WEST, 40.1)
+	gs.get_religion(COPTS).suzerain_id = EAST
+	assert_true(dm.recognize_suzerainty(gs, EAST, WEST))
+	assert_eq(gs.get_religion(COPTS).suzerain_id, EAST)
+
 func test_vassal_council_with_a_defeated_vassal_is_refused_but_release_works() -> void:
 	var gs := _state()
 	gs.get_religion(ISLAM).axes["B"] = 80.0
diff --git a/tests/ui/test_diplomacy_texts.gd b/tests/ui/test_diplomacy_texts.gd
index b03a13e..85d8ddd 100644
--- a/tests/ui/test_diplomacy_texts.gd
+++ b/tests/ui/test_diplomacy_texts.gd
@@ -78,6 +78,8 @@ func test_refusals_of_the_npc_say_what_is_missing() -> void:
 	assert_eq(DiplomacyTexts.suzerainty(state, COPTS, "islam"), "Dogmatyzm klienta jest za wysoki (≥80).")
 	state.get_religion("islam").suzerain_id = COPTS
 	assert_eq(DiplomacyTexts.suzerainty(state, COPTS, "islam"), "Patron nie może podlegać własnemu wasalowi.")
+	state.get_religion("islam").suzerain_id = EAST
+	assert_eq(DiplomacyTexts.suzerainty(state, COPTS, "islam"), "Religia, która sama ma patrona, nie może przyjmować wasali.")
 	state.get_religion(COPTS).suzerain_id = ARABS
 	assert_eq(DiplomacyTexts.suzerainty(state, COPTS, "islam"), "Klient ma już patrona.")
 
```

- [ ] **Step 2:** Uruchom oba pliki — FAIL (30 z 32): `test_a_vassal_cannot_become_a_patron`, `test_refusals_of_the_npc_say_what_is_missing`.
- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/DiplomacyManager.gd b/scripts/engine/DiplomacyManager.gd
index 4be9be6..a0c058c 100644
--- a/scripts/engine/DiplomacyManager.gd
+++ b/scripts/engine/DiplomacyManager.gd
@@ -651,7 +651,7 @@ func is_threatened(state: Node, religion_id: String, except_id: String = "") ->
 	return false
 
 # "" = można zawrzeć; inaczej "invalid" | "game_over" | "target_defeated" (któraś ze stron) | "has_patron" | "loop"
-# | "at_war" | "parted" | "dogmatism" | "trust", a gdy odmawia NPC: "npc_advantage" | "npc_threat" (klient) | "npc_tension" (patron).
+# | "patron_is_vassal" | "at_war" | "parted" | "dogmatism" | "trust", a gdy odmawia NPC: "npc_advantage" | "npc_threat" (klient) | "npc_tension" (patron).
 # Kto proponuje, nie ma znaczenia. Gracz o swoją stronę dba sam, więc odmowa dotyczy tylko NPC.
 func suzerainty_block_reason(state: Node, client_id: String, patron_id: String) -> String:
 	var client: Religion = state.get_religion(client_id)
@@ -666,6 +666,8 @@ func suzerainty_block_reason(state: Node, client_id: String, patron_id: String)
 		return "has_patron"
 	if _is_under(state, patron, client_id):
 		return "loop"
+	if patron.suzerain_id != "":
+		return "patron_is_vassal"
 	var wm := WarManager.new()
 	if wm.find_war(client_id, patron_id, state) != null:
 		return "at_war"
diff --git a/scripts/ui/DiplomacyTexts.gd b/scripts/ui/DiplomacyTexts.gd
index cbce452..cdd4364 100644
--- a/scripts/ui/DiplomacyTexts.gd
+++ b/scripts/ui/DiplomacyTexts.gd
@@ -91,6 +91,8 @@ static func suzerainty(state: Node, client_id: String, patron_id: String) -> Str
 			return "Klient ma już patrona."
 		"loop":
 			return "Patron nie może podlegać własnemu wasalowi."
+		"patron_is_vassal":
+			return "Religia, która sama ma patrona, nie może przyjmować wasali."
 		"parted":
 			return "Po rozstaniu możecie wrócić do patronatu od tury %d." % (
 				rel.vassalage_ended_turn + DiplomacyManager.VASSALAGE_REPEAT_TURNS)
```

- [ ] **Step 4:** `TEST` — PASS, 84 / 1262.
- [ ] **Step 5:** `git add` czterech plików, commit `feat: religia z patronem nie przyjmuje wasali (spec 23)`.

### Task 5: zmiana prestiżu w okienku pokoju

**Files:** Modify `scripts/engine/WarManager.gd`, `scripts/ui/dialogs/WarDecisionDialog.gd`; Test `tests/engine/test_war_prestige.gd`, `tests/ui/test_war_decision_dialog.gd`

Prognoza i wypłata korzystają z tej samej funkcji `_war_prestige`, więc nie mogą się rozjechać.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/engine/test_war_prestige.gd b/tests/engine/test_war_prestige.gd
index 8f3f4db..29d3b73 100644
--- a/tests/engine/test_war_prestige.gd
+++ b/tests/engine/test_war_prestige.gd
@@ -18,6 +18,28 @@ class QuietAI extends AIManager:
 	func should_interdict() -> bool:
 		return false
 
+# Prognoza w okienku pokoju ma się zgadzać z tym, co naprawdę zrobi pokój.
+func test_the_forecast_equals_what_peace_really_does() -> void:
+	# [prowincje okupowane i żądane, czy była bitwa, prestiż obrońcy przed]
+	for row: Array in [[["tracja"], true, 100], [["tracja", "anatolia"], true, 4], [[], true, 100], [[], false, 100]]:
+		var gs := _state()
+		var war := War.new()
+		war.attacker_id = SLAVS
+		war.defender_id = EAST
+		war.state = "BATTLING"
+		war.battles_won = 1 if row[1] else 0
+		war.contested_provinces.assign(row[0])
+		gs.active_wars.append(war)
+		gs.get_religion(SLAVS).prestige = 100
+		gs.get_religion(EAST).prestige = row[2]
+		var terms: Dictionary = {} if row[0].is_empty() else wm.annexation_terms(war, gs)
+		var forecast := {}
+		for id: String in [SLAVS, EAST]:
+			forecast[id] = wm.peace_prestige_change(war, terms, id, gs)
+		assert_true(wm.conclude_peace(war, terms, gs))
+		assert_eq(gs.get_religion(SLAVS).prestige - 100, forecast[SLAVS], str(row))
+		assert_eq(gs.get_religion(EAST).prestige - row[2], forecast[EAST], str(row))
+
 func _state(player_id: String = "islam") -> Node:
 	var gs: Node = GameStateScript.new()
 	autofree(gs)
diff --git a/tests/ui/test_war_decision_dialog.gd b/tests/ui/test_war_decision_dialog.gd
index 8422e29..25fa9ad 100644
--- a/tests/ui/test_war_decision_dialog.gd
+++ b/tests/ui/test_war_decision_dialog.gd
@@ -61,6 +61,32 @@ func test_accepting_the_offer_hands_over_the_province() -> void:
 	assert_null(shell._war_dialog)
 	assert_false(shell.is_end_turn_disabled())
 
+func test_peace_offer_shows_the_prestige_change_before_the_click() -> void:
+	# [gracz, czy żądają prowincji, tekst, zmiana prestiżu gracza]; Słowianie zawsze atakują, bitwa już była.
+	for row: Array in [
+			["eastern_christianity", true, "Ty -15, oni +30.", -15],
+			["eastern_christianity", false, "Ty +20, oni bez zmian.", 20],
+			["slavic_paganism", false, "Ty bez zmian, oni +20.", 0]]:
+		var state := _state(row[0])
+		var war := War.new()
+		war.attacker_id = "slavic_paganism"
+		war.defender_id = "eastern_christianity"
+		war.state = "BATTLING"
+		war.battles_won = 1
+		war.contested_provinces = ["tracja"]
+		state.active_wars.append(war)
+		var offer := PeaceOffer.new()
+		offer.war = war
+		offer.from_id = war.defender_id if row[0] == war.attacker_id else war.attacker_id
+		offer.terms = WarManager.new().annexation_terms(war, state) if row[1] else {}
+		state.pending_peace_offers.append(offer)
+		state.get_player_religion().prestige = 100
+		var shell := await _shell(state)
+		assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text, "Zmiana prestiżu po pokoju: " + row[2])
+		_option(shell, 0).emit_signal("pressed")
+		assert_eq(war.state, "ENDED")
+		assert_eq(state.get_player_religion().prestige, 100 + row[3], row[2])
+
 func test_rejecting_the_offer_keeps_the_war() -> void:
 	var state := _state("eastern_christianity")
 	var war := _annexation_offer(state)
```

- [ ] **Step 2:** Uruchom oba pliki — FAIL (32 z 34): `test_the_forecast_equals_what_peace_really_does`, `test_peace_offer_shows_the_prestige_change_before_the_click`.
- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/WarManager.gd b/scripts/engine/WarManager.gd
index 4e42f0c..6b54d58 100644
--- a/scripts/engine/WarManager.gd
+++ b/scripts/engine/WarManager.gd
@@ -371,12 +371,21 @@ func _end_war(war: War, outcome: String, loser_id: String, annexed: int, state:
 	_award_war_prestige(war, loser_id, annexed, state)
 
 func _award_war_prestige(war: War, loser_id: String, annexed: int, state: Node) -> void:
+	_change_war_prestige(war.attacker_id, war.defender_id, _war_prestige(war, war.attacker_id, loser_id, annexed), state)
+	_change_war_prestige(war.defender_id, war.attacker_id, _war_prestige(war, war.defender_id, loser_id, annexed), state)
+
+# Nagroda albo strata jednej strony za wynik wojny.
+func _war_prestige(war: War, religion_id: String, loser_id: String, annexed: int) -> int:
+	if religion_id == war.attacker_id:
+		return 0 if annexed == 0 else mini(WIN_PRESTIGE_MAX, WIN_PRESTIGE + WIN_PRESTIGE_PER_PROVINCE * annexed)
 	if annexed > 0:
-		_change_war_prestige(war.attacker_id, war.defender_id,
-			mini(WIN_PRESTIGE_MAX, WIN_PRESTIGE + WIN_PRESTIGE_PER_PROVINCE * annexed), state)
-		_change_war_prestige(war.defender_id, war.attacker_id, -PROVINCE_LOSS_PRESTIGE, state)
-	elif VictoryManager.new().is_defense_won(war, loser_id, annexed):
-		_change_war_prestige(war.defender_id, war.attacker_id, DEFENSE_PRESTIGE, state)
+		return -PROVINCE_LOSS_PRESTIGE
+	return DEFENSE_PRESTIGE if VictoryManager.new().is_defense_won(war, loser_id, annexed) else 0
+
+# Prognoza dla UI: o ile zmieni się prestiż tej strony, jeśli pokój na tych warunkach stanie teraz.
+func peace_prestige_change(war: War, terms: Dictionary, religion_id: String, state: Node) -> int:
+	var delta := _war_prestige(war, religion_id, "", demanded_provinces(war, terms, state).size())
+	return maxi(delta, -state.get_religion(religion_id).prestige)
 
 # Zdarzenie podaje faktyczną zmianę: prestiż nie spada poniżej zera.
 func _change_war_prestige(religion_id: String, opponent_id: String, delta: int, state: Node) -> void:
diff --git a/scripts/ui/dialogs/WarDecisionDialog.gd b/scripts/ui/dialogs/WarDecisionDialog.gd
index a4628cf..6887d18 100644
--- a/scripts/ui/dialogs/WarDecisionDialog.gd
+++ b/scripts/ui/dialogs/WarDecisionDialog.gd
@@ -32,6 +32,9 @@ func show_peace_offer(offer: PeaceOffer) -> void:
 			lines.append("Granice się nie zmienią.")
 		else:
 			lines.append("Okupowane prowincje wrócą do właściciela: %s." % UIConstants.province_names(occupied, _state))
+	lines.append("Zmiana prestiżu po pokoju: Ty %s, oni %s." % [player.id, sender.id].map(func(id: String) -> String:
+		var delta := wm.peace_prestige_change(offer.war, offer.terms, id, _state)
+		return "bez zmian" if delta == 0 else "%+d" % delta))
 	lines.append("Zmęczenie wojną: Ty %d, oni %d. Klęska przy %d." % [
 		int(player.war_weariness), int(sender.war_weariness), int(WarManager.WEARINESS_FORCED_PEACE)])
 	_body.text = "\n".join(lines)
```

- [ ] **Step 4:** `TEST` — PASS, 84 / 1264.
- [ ] **Step 5:** `git add` czterech plików, commit `feat: okienko pokoju pokazuje zmianę prestiżu (spec 23)`.

## Chunk 2: zdarzenia i propozycje

### Task 6: umowy w podsumowaniu tury

**Files:** Modify `scripts/engine/DiplomacyManager.gd`, `scripts/engine/TurnManager.gd`, `scripts/engine/GameState.gd`, `scripts/ui/TurnSummary.gd`; Test `tests/engine/test_turn_events.gd`, `tests/ui/test_turn_summary.gd`

W `vassalage_accepted` i `vassalage_renounced` pierwszy jest wasal, w `vassal_released` patron.

Tekst „Wysyłasz misjonarzy: …” jest w `TurnSummary` tylko dla kompletu: zdarzenie powstaje w turze gracza, a filtr `PLAYER_TURN_KINDS` je usuwa, więc gracz go nie zobaczy.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/engine/test_turn_events.gd b/tests/engine/test_turn_events.gd
index bedc82e..66a12db 100644
--- a/tests/engine/test_turn_events.gd
+++ b/tests/engine/test_turn_events.gd
@@ -87,3 +87,50 @@ func test_each_turn_starts_with_an_empty_list() -> void:
 	tm.set_ai_override(QuietAI.new())
 	tm.process_turn(gs)
 	assert_eq(_events(gs), [], "akcje gracza sprzed tury nie trafiają do podsumowania")
+
+# Spec 23 etap 6b: każda zmiana więzi zostawia zdarzenie, kto by jej nie dokonał; odmowa niczego nie zapisuje.
+func test_diplomacy_is_recorded() -> void:
+	var gs := _state("islam")
+	var dm := DiplomacyManager.new()
+	for id: String in [EAST, WEST, SLAVS]:
+		var religion: Religion = gs.get_religion(id)
+		religion.prestige = 1000
+		religion.axes = {"A": 50.0, "B": 50.0, "C": 50.0, "D": 50.0}
+		religion.factions.clear()
+	gs.get_religion(WEST).axes["A"] = 70.0
+	dm.get_or_create_relation(gs, EAST, WEST).theological_trust = 80.0
+	dm.get_or_create_relation(gs, WEST, SLAVS).military_tension = 80.0	# zagrożenie, więc Zachód szuka patrona
+	assert_false(dm.declare_alliance(gs, EAST, SLAVS))
+	assert_true(dm.declare_alliance(gs, EAST, WEST))
+	assert_true(dm.ecumenical_council(gs, WEST, EAST, "A"))
+	assert_true(dm.send_missionaries(gs, EAST, WEST))
+	assert_true(dm.break_alliance(gs, WEST, EAST))
+	assert_true(dm.recognize_suzerainty(gs, WEST, EAST))
+	assert_true(dm.renounce_suzerainty(gs, WEST))
+	assert_false(dm.renounce_suzerainty(gs, WEST))
+	gs.get_religion(SLAVS).suzerain_id = EAST
+	assert_true(dm.release_vassal(gs, EAST, SLAVS))
+	assert_eq(_events(gs), [
+		["alliance_made", EAST, WEST, ""],
+		["council_held", WEST, EAST, ""],
+		["missionaries_sent", EAST, WEST, ""],
+		["alliance_broken", WEST, EAST, ""],
+		["vassalage_accepted", WEST, EAST, ""],
+		["vassalage_renounced", WEST, EAST, ""],
+		["vassal_released", EAST, SLAVS, ""]])
+
+# Dyplomacja z tury gracza trafia do najbliższego podsumowania, a potem znika.
+func test_the_players_own_diplomacy_waits_for_the_next_summary() -> void:
+	var gs := _state("islam")
+	var tm := TurnManager.new()
+	tm.set_ai_override(QuietAI.new())
+	for kind: String in ["alliance_made", "council_held", "alliance_broken", "vassalage_accepted",
+			"vassalage_renounced", "vassal_released"]:
+		gs.turn_events.clear()
+		gs.record_event(kind, "islam", EAST)
+		gs.record_event("missionaries_sent", "islam", EAST)
+		tm._clear_turn_events(gs)
+		assert_eq(_events(gs), [[kind, "islam", EAST, ""]], "bez własnych misjonarzy: " + kind)
+		gs.advance_turn()
+		tm._clear_turn_events(gs)
+		assert_eq(_events(gs), [], kind)
diff --git a/tests/ui/test_turn_summary.gd b/tests/ui/test_turn_summary.gd
index d60644f..a54dde8 100644
--- a/tests/ui/test_turn_summary.gd
+++ b/tests/ui/test_turn_summary.gd
@@ -119,7 +119,8 @@ func test_every_event_kind_has_a_text() -> void:
 	var state := _state(EAST)
 	for kind: String in ["war_declared", "war_ended", "annexed", "converted", "schism", "peace_offer",
 			"scholar_returned", "scholar_fruitless", "vassal_revolt", "preachers_sent", "preachers_suppressed",
-			"interdict", "condemnation_joined"]:
+			"interdict", "condemnation_joined", "alliance_made", "council_held", "missionaries_sent", "alliance_broken",
+			"vassalage_accepted", "vassalage_renounced", "vassal_released"]:
 		for ids: Array in [[EAST, WEST], [WEST, EAST]]:
 			state.turn_events.clear()
 			state.record_event(kind, ids[0], ids[1], "karthago")
@@ -409,3 +410,32 @@ func test_interdict_against_the_player_is_reported_with_its_supporters() -> void
 	assert_true(dm.proclaim_interdict(state, WEST, "islam"))
 	assert_eq(state.turn_events.size(), 2)
 	assert_true(TurnSummary.build(state).is_empty(), "cudze interdykty nie trafiają do podsumowania")
+
+# Spec 23 etap 6b: więzi między NPC widać, a ich misjonarzy nie.
+func test_diplomacy_between_npcs_is_world_news() -> void:
+	var state := _state(EAST)
+	for kind: String in ["alliance_made", "council_held", "missionaries_sent", "alliance_broken", "vassalage_accepted",
+			"vassalage_renounced", "vassal_released", "vassal_revolt"]:
+		state.record_event(kind, "islam", WEST)
+	var a: String = state.get_religion("islam").display_name
+	var b: String = state.get_religion(WEST).display_name
+	assert_eq(TurnSummary.build(state)["world"], [
+		"Nowy sojusz: %s, %s." % [a, b],
+		"Sobór ekumeniczny: %s, %s." % [a, b],
+		"Zerwany sojusz, zrywa: %s, dawny sojusznik: %s." % [a, b],
+		"Nowy wasal: %s, patron: %s." % [a, b],
+		"Wypowiedziane zwierzchnictwo, dawny wasal: %s, dawny patron: %s." % [a, b],
+		"Zwolniony wasal: %s, dawny patron: %s." % [b, a],
+		"Bunt wasala: %s, dawny patron: %s." % [a, b]] as Array[String])
+
+func test_the_player_reads_who_acted() -> void:
+	var state := _state(EAST)
+	var west: String = state.get_religion(WEST).display_name
+	for row: Array in [["alliance_broken", "Zrywasz sojusz: %s.", "Sojusz z Tobą zrywa: %s."],
+			["vassalage_accepted", "Uznajesz zwierzchnictwo, patron: %s.", "Twój nowy wasal: %s."],
+			["vassalage_renounced", "Wypowiadasz zwierzchnictwo, dawny patron: %s.", "Wasal wypowiada Ci zwierzchnictwo: %s."],
+			["missionaries_sent", "Wysyłasz misjonarzy: %s.", "Obcy misjonarze zaczynają z Tobą wymianę: %s."]]:
+		state.turn_events.clear()
+		state.record_event(row[0], EAST, WEST)
+		state.record_event(row[0], WEST, EAST)
+		assert_eq(TurnSummary.build(state)["own"], [row[1] % west, row[2] % west] as Array[String])
```

- [ ] **Step 2:** Uruchom oba pliki — FAIL (23 z 28): `test_diplomacy_is_recorded`, `test_the_players_own_diplomacy_waits_for_the_next_summary`, `test_every_event_kind_has_a_text`, `test_diplomacy_between_npcs_is_world_news`, `test_the_player_reads_who_acted`.
- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/DiplomacyManager.gd b/scripts/engine/DiplomacyManager.gd
index a0c058c..a2dee29 100644
--- a/scripts/engine/DiplomacyManager.gd
+++ b/scripts/engine/DiplomacyManager.gd
@@ -248,6 +248,7 @@ func declare_alliance(state: Node, source_id: String, target_id: String) -> bool
 	var rel := get_or_create_relation(state, source_id, target_id)
 	rel.alliance_active = true
 	rel.military_tension = clampf(rel.military_tension - ALLIANCE_TENSION_DROP, 0.0, 100.0)
+	state.record_event("alliance_made", source_id, target_id)
 	return true
 
 # Bez karencji: sojusz od razu przestaje blokować wojnę; inne bramki działają dalej (spec 23).
@@ -261,6 +262,7 @@ func break_alliance(state: Node, source_id: String, target_id: String) -> bool:
 	rel.alliance_active = false
 	source.add_prestige(-BREAK_ALLIANCE_PRESTIGE_LOSS)
 	rel.military_tension = clampf(rel.military_tension + BREAK_ALLIANCE_TENSION_INCREASE, 0.0, 100.0)
+	state.record_event("alliance_broken", source_id, target_id)
 	return true
 
 # "" = można rzucić; inaczej "invalid" | "game_over" | "target_defeated" | "immune" | "repeat" | "prestige". Wspólna bramka gracza, AI i UI.
@@ -567,6 +569,7 @@ func ecumenical_council(state: Node, source_id: String, target_id: String, axis:
 	rel.theological_trust = clampf(rel.theological_trust + trust_gain, 0.0, 100.0)
 	rel.military_tension = clampf(rel.military_tension - COUNCIL_TENSION_DROP, 0.0, 100.0)
 	rel.council_turn = state.current_turn
+	state.record_event("council_held", source_id, target_id)
 	return true
 
 # Wymiany, które zaczęła ta religia. Każda to dwie misje, po jednej w każdą stronę; cudzych nie liczymy.
@@ -616,6 +619,7 @@ func send_missionaries(state: Node, source_id: String, target_id: String) -> boo
 	state.missionary_missions.append(m2)
 	var gain := MISSIONARIES_TRUST_GAIN * gain_modifier
 	rel.theological_trust = clampf(rel.theological_trust + gain, 0.0, 100.0)
+	state.record_event("missionaries_sent", source_id, target_id)
 	return true
 
 # --- Helpery modyfikatorów osi (Plan 05) ---
@@ -708,6 +712,7 @@ func recognize_suzerainty(state: Node, client_id: String, patron_id: String) ->
 	client.suzerain_id = patron_id
 	patron.add_prestige(SUZERAINTY_PATRON_PRESTIGE_GAIN)
 	rel.economic_cooperation = clampf(rel.economic_cooperation + SUZERAINTY_ECON_GAIN, 0.0, 100.0)
+	state.record_event("vassalage_accepted", client_id, patron_id)
 	return true
 
 # Wasal zrywa sam: płaci prestiżem i napięciem. Bez karencji: wasalstwo od razu przestaje blokować wojnę; inne bramki działają dalej (spec 23).
@@ -715,9 +720,11 @@ func renounce_suzerainty(state: Node, client_id: String) -> bool:
 	var client: Religion = state.get_religion(client_id)
 	if client == null or client.suzerain_id == "" or state.is_game_over() or client.defeated_at_turn != -1:
 		return false
+	var patron_id := client.suzerain_id
 	var rel := end_vassalage(state, client)
 	client.add_prestige(-RENOUNCE_PRESTIGE_LOSS)
 	rel.military_tension = clampf(rel.military_tension + RENOUNCE_TENSION_INCREASE, 0.0, 100.0)
+	state.record_event("vassalage_renounced", client_id, patron_id)
 	return true
 
 func release_vassal(state: Node, patron_id: String, client_id: String) -> bool:
@@ -729,6 +736,7 @@ func release_vassal(state: Node, patron_id: String, client_id: String) -> bool:
 		return false
 	var rel := end_vassalage(state, client)
 	rel.military_tension = clampf(rel.military_tension - RELEASE_TENSION_DROP, 0.0, 100.0)
+	state.record_event("vassal_released", patron_id, client_id)
 	return true
 
 # Wspólne dla wypowiedzenia, zwolnienia i buntu: zaczyna przerwę pary i zeruje licznik porażki, bo klient może od razu
diff --git a/scripts/engine/GameState.gd b/scripts/engine/GameState.gd
index 8c1bd91..9302337 100644
--- a/scripts/engine/GameState.gd
+++ b/scripts/engine/GameState.gd
@@ -16,7 +16,7 @@ var relations: Array[RelationState] = []
 var active_coalitions: Array[Coalition] = []
 var missionary_missions: Array[MissionaryMission] = []
 var preacher_missions: Array[PreacherMission] = []
-var turn_events: Array[Dictionary] = []	# ostatnie rozliczenie tury: {kind, from_id, to_id, province_id, amount, turn}; „war_prestige” także z tury gracza tuż przed nim
+var turn_events: Array[Dictionary] = []	# ostatnie rozliczenie tury: {kind, from_id, to_id, province_id, amount, turn}; rodzaje z TurnManager.PLAYER_TURN_KINDS także z tury gracza tuż przed nim
 var provoked_by_player: Dictionary = {}	# religia → true: gracz ją zaatakował (wojna, kaznodzieje, interdykt), więc nie wiąże jej wobec niego NPC_GRACE_TURNS
 
 var game_outcome: GameOutcome = null
diff --git a/scripts/engine/TurnManager.gd b/scripts/engine/TurnManager.gd
index 1af6dea..f383975 100644
--- a/scripts/engine/TurnManager.gd
+++ b/scripts/engine/TurnManager.gd
@@ -9,6 +9,10 @@ const TENSION_DECAY := 1.0
 const BELIEVER_EXODUS_PER_TURN := 5
 const NPC_GRACE_TURNS := 20	# do tej tury włącznie NPC nie zaczynają wojen, misji ani interdyktów (spec 23)
 
+# Zdarzenia z tury gracza, które pokazuje najbliższe podsumowanie; pozostałe gracz widział od razu (spec 23).
+const PLAYER_TURN_KINDS: Array[String] = ["war_prestige", "alliance_made", "alliance_broken", "council_held",
+	"vassalage_accepted", "vassalage_renounced", "vassal_released"]
+
 # Plan 18: AI override dla test isolation.
 # Produkcja: _get_ai zwraca świeży AIManager (jak inne managery — per-step).
 # Testy: set_ai_override pinuje konkretną instancję (np. z seeded RNG lub disabled chance).
@@ -57,11 +61,11 @@ func process_turn(state: Node) -> void:
 	var vm := VictoryManager.new()
 	vm.check(state)
 
-# Gracz zawiera pokój we własnej turze, przed rozliczeniem. Prestiż z takiej wojny czeka na najbliższe
-# podsumowanie; pozostałe skutki gracz widział od razu. Zdarzenia poprzedniego rozliczenia mają starszą turę.
+# Gracz działa i odpowiada na propozycje we własnej turze, przed rozliczeniem. Zdarzenia poprzedniego rozliczenia
+# mają starszą turę.
 func _clear_turn_events(state: Node) -> void:
 	state.turn_events.assign(state.turn_events.filter(func(event: Dictionary) -> bool:
-		return event["kind"] == "war_prestige" and event["turn"] == state.current_turn))
+		return event["kind"] in PLAYER_TURN_KINDS and event["turn"] == state.current_turn))
 
 func _apply_passive_pressure(graph: ProvinceGraph) -> void:
 	for province: Province in graph.all_provinces():
diff --git a/scripts/ui/TurnSummary.gd b/scripts/ui/TurnSummary.gd
index d994156..ed5b48c 100644
--- a/scripts/ui/TurnSummary.gd
+++ b/scripts/ui/TurnSummary.gd
@@ -3,7 +3,9 @@ extends RefCounted
 
 # Teksty podsumowania tury z GameState.turn_events (spec 23, etap 5a).
 # {} = nic do pokazania; inaczej {"own": sprawy gracza, "world": reszta świata}.
-const WORLD_KINDS: Array[String] = ["war_declared", "annexed", "converted", "schism"]
+# Misjonarzy między NPC nie ma na liście: zmieniają tylko zaufanie, a powtarzaliby się co kilka tur.
+const WORLD_KINDS: Array[String] = ["war_declared", "annexed", "converted", "schism", "alliance_made", "alliance_broken",
+	"council_held", "vassalage_accepted", "vassalage_renounced", "vassal_released", "vassal_revolt"]
 
 static func build(state: Node) -> Dictionary:
 	var own: Array[String] = []
@@ -38,6 +40,13 @@ static func _text_from_player(event: Dictionary, state: Node) -> String:
 		"scholar_returned", "scholar_fruitless": return _scholar_text(event, other)
 		"interdict": return "Rzucasz interdykt: %s." % other
 		"condemnation_joined": return "Dołączasz do potępienia: %s." % other
+		"alliance_made": return "Zawierasz sojusz: %s." % other
+		"alliance_broken": return "Zrywasz sojusz: %s." % other
+		"council_held": return "Sobór ekumeniczny z Twoim udziałem: %s." % other
+		"missionaries_sent": return "Wysyłasz misjonarzy: %s." % other
+		"vassalage_accepted": return "Uznajesz zwierzchnictwo, patron: %s." % other
+		"vassalage_renounced": return "Wypowiadasz zwierzchnictwo, dawny patron: %s." % other
+		"vassal_released": return "Zwalniasz wasala: %s." % other
 		"war_prestige": return "Prestiż za wynik wojny: %+d (przeciwnik: %s)." % [event["amount"], other]
 	return _unknown_kind(event)
 
@@ -57,6 +66,13 @@ static func _text_to_player(event: Dictionary, state: Node) -> String:
 		"scholar_returned", "scholar_fruitless": return _scholar_text(event, other)
 		"interdict": return "Interdykt przeciw Tobie, autor: %s. Szczegóły w zakładce Świat." % other
 		"condemnation_joined": return "Do potępienia Twojej religii dołącza: %s." % other
+		"alliance_made": return "Zawierasz sojusz: %s." % other
+		"alliance_broken": return "Sojusz z Tobą zrywa: %s." % other
+		"council_held": return "Sobór ekumeniczny z Twoim udziałem: %s." % other
+		"missionaries_sent": return "Obcy misjonarze zaczynają z Tobą wymianę: %s." % other
+		"vassalage_accepted": return "Twój nowy wasal: %s." % other
+		"vassalage_renounced": return "Wasal wypowiada Ci zwierzchnictwo: %s." % other
+		"vassal_released": return "Patron zwalnia Cię z zależności: %s." % other
 		"war_prestige": return ""	# prestiż przeciwnika; własna zmiana ma osobne zdarzenie
 	return _unknown_kind(event)
 
@@ -72,6 +88,13 @@ static func _world_text(event: Dictionary, state: Node) -> String:
 		"war_declared": return "Nowa wojna: %s → %s." % [from_name, to_name]
 		"annexed": return "Aneksja, %s: %s → %s." % [_province(event, state), from_name, to_name]
 		"converted": return "Nawrócenie, %s: %s → %s." % [_province(event, state), from_name, to_name]
+		"alliance_made": return "Nowy sojusz: %s, %s." % [from_name, to_name]
+		"alliance_broken": return "Zerwany sojusz, zrywa: %s, dawny sojusznik: %s." % [from_name, to_name]
+		"council_held": return "Sobór ekumeniczny: %s, %s." % [from_name, to_name]
+		"vassalage_accepted": return "Nowy wasal: %s, patron: %s." % [from_name, to_name]
+		"vassalage_renounced": return "Wypowiedziane zwierzchnictwo, dawny wasal: %s, dawny patron: %s." % [from_name, to_name]
+		"vassal_released": return "Zwolniony wasal: %s, dawny patron: %s." % [to_name, from_name]
+		"vassal_revolt": return "Bunt wasala: %s, dawny patron: %s." % [from_name, to_name]
 		"schism": return "Schizma, %s. Nowa religia: %s.%s" % [from_name, to_name, _seceded(event["to_id"], state)]
 	return _unknown_kind(event)
 
```

- [ ] **Step 4:** `TEST` — PASS, 84 / 1268.
- [ ] **Step 5:** `git add` sześciu plików, commit `feat: umowy dyplomatyczne w podsumowaniu tury (spec 23)`.

### Task 7: propozycje w silniku

**Files:** Create `scripts/engine/ProposalManager.gd`, `tests/engine/test_proposals.gd`; Modify `scripts/engine/GameState.gd`, `scripts/engine/TurnManager.gd`; Test `tests/engine/test_game_state.gd`

- [ ] **Step 1: testy**

Nowy plik `tests/engine/test_proposals.gd`:

```gdscript
extends GutTest

# Spec 23 etap 6b: propozycje dyplomatyczne NPC dla gracza.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const ISLAM := "islam"
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const COPTS := "coptic_christianity"
const ARABS := "arabian_paganism"

var pm := ProposalManager.new()
var dm := DiplomacyManager.new()

# Gracz to Bizancjum. Bizancjum ma A 70, reszta po 50, więc sobór jest możliwy na osi A.
func _state() -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(EAST, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	for religion: Religion in gs.all_religions():
		religion.prestige = 1000
		religion.axes = {"A": 50.0, "B": 50.0, "C": 50.0, "D": 50.0}
		religion.factions.clear()
		if religion.id != EAST:
			_rel(gs, religion.id, EAST).theological_trust = 60.0
	gs.get_player_religion().axes["A"] = 70.0
	_rel(gs, COPTS, ARABS).military_tension = DiplomacyManager.VASSAL_THREAT_TENSION
	gs.current_turn = 30
	return gs

func _rel(gs: Node, a: String, b: String) -> RelationState:
	return dm.get_or_create_relation(gs, a, b)

func test_a_proposal_waits_for_the_player_and_costs_nothing_yet() -> void:
	var gs := _state()
	assert_true(pm.submit(gs, "alliance", COPTS, EAST))
	assert_eq(gs.pending_proposals, [
		{"kind": "alliance", "from_id": COPTS, "to_id": EAST, "axis": "", "turn": 30}] as Array[Dictionary])
	assert_false(_rel(gs, COPTS, EAST).alliance_active)
	assert_eq(gs.get_religion(COPTS).prestige, 1000)

func test_npcs_agree_at_once() -> void:
	var gs := _state()
	_rel(gs, COPTS, WEST).theological_trust = 60.0
	assert_true(pm.submit(gs, "alliance", COPTS, WEST))
	assert_true(_rel(gs, COPTS, WEST).alliance_active)
	assert_eq(gs.pending_proposals.size(), 0)
	assert_eq(gs.next_proposal_turn, 0, "umowy między NPC nie zajmują kolejki gracza")

func test_accepting_does_what_the_proposal_says() -> void:
	for kind: String in ["alliance", "council", "patronage"]:
		var gs := _state()
		assert_true(pm.submit(gs, kind, COPTS, EAST, "A" if kind == "council" else ""), kind)
		gs.current_turn = 31
		assert_true(pm.answer(gs, gs.pending_proposals[0], true), kind)
		assert_eq(gs.pending_proposals.size(), 0)
		match kind:
			"alliance":
				assert_true(_rel(gs, COPTS, EAST).alliance_active)
				assert_eq(gs.get_religion(COPTS).prestige, 980, "płaci proponujący")
				assert_eq(gs.get_player_religion().prestige, 1000)
			"council":
				assert_eq(gs.get_player_religion().get_axis("A"), 62.0)
				assert_eq(gs.get_religion(COPTS).get_axis("A"), 58.0)
				assert_eq(gs.get_religion(COPTS).prestige, 985)
				assert_eq(gs.get_player_religion().prestige, 1015)
			"patronage":
				assert_eq(gs.get_religion(COPTS).suzerain_id, EAST)
				assert_eq(gs.get_player_religion().prestige, 1020)

func test_refusing_costs_nothing() -> void:
	var gs := _state()
	assert_true(pm.submit(gs, "alliance", COPTS, EAST))
	var offer: Dictionary = gs.pending_proposals[0]
	assert_false(pm.answer(gs, offer, false))
	assert_eq(gs.pending_proposals.size(), 0)
	assert_eq(gs.get_religion(COPTS).prestige, 1000)
	assert_eq(gs.get_player_religion().prestige, 1000)
	assert_false(_rel(gs, COPTS, EAST).alliance_active)
	assert_false(pm.answer(gs, offer, true), "odpowiada się raz")
	assert_false(_rel(gs, COPTS, EAST).alliance_active)

func test_the_gate_is_checked_again_at_the_answer() -> void:
	var gs := _state()
	assert_true(pm.submit(gs, "council", COPTS, EAST, "A"))
	var offer: Dictionary = gs.pending_proposals[0]
	assert_eq(pm.block_reason(gs, offer), "")
	gs.get_player_religion().axes["A"] = 52.0
	assert_eq(pm.block_reason(gs, offer), "axis_gap")
	assert_false(pm.answer(gs, offer, true))
	assert_eq(gs.pending_proposals.size(), 0)
	assert_eq(gs.get_religion(COPTS).prestige, 1000)

func test_a_proposer_who_lost_in_the_meantime_makes_no_deal() -> void:
	for kind: String in ["alliance", "council", "patronage"]:
		var gs := _state()
		assert_true(pm.submit(gs, kind, COPTS, EAST, "A" if kind == "council" else ""), kind)
		gs.get_religion(COPTS).defeated_at_turn = 30
		var offer: Dictionary = gs.pending_proposals[0]
		assert_eq(pm.block_reason(gs, offer), "target_defeated" if kind == "patronage" else "game_over", kind)
		assert_false(pm.answer(gs, offer, true), kind)
		assert_false(_rel(gs, COPTS, EAST).alliance_active)
		assert_eq(gs.get_religion(COPTS).suzerain_id, "")
		assert_eq(gs.get_player_religion().prestige, 1000, kind)

func test_a_proposer_who_can_no_longer_pay_makes_no_deal() -> void:
	for kind: String in ["alliance", "council"]:
		var gs := _state()
		assert_true(pm.submit(gs, kind, COPTS, EAST, "A" if kind == "council" else ""), kind)
		gs.get_religion(COPTS).prestige = 10
		var offer: Dictionary = gs.pending_proposals[0]
		assert_eq(pm.block_reason(gs, offer), "prestige", kind)
		assert_false(pm.answer(gs, offer, true), kind)
		assert_false(_rel(gs, COPTS, EAST).alliance_active)
		assert_eq(gs.get_religion(COPTS).prestige, 10, kind)
		assert_eq(gs.get_player_religion().prestige, 1000, kind)

func test_an_impossible_proposal_is_not_made() -> void:
	var gs := _state()
	_rel(gs, COPTS, EAST).theological_trust = 10.0
	for kind: String in ["alliance", "council", "patronage"]:
		assert_false(pm.submit(gs, kind, COPTS, EAST, "A"), kind)
	assert_eq(gs.pending_proposals.size(), 0)
	assert_eq(gs.next_proposal_turn, 0)

# Propozycja w turze 30: następna od kogokolwiek od 40, od religii, której odmówiono, od 50.
func test_one_proposal_per_ten_turns_and_twenty_after_a_refusal() -> void:
	for refuse: bool in [true, false]:
		var gs := _state()
		assert_true(pm.submit(gs, "alliance", COPTS, EAST))
		assert_false(pm.submit(gs, "alliance", WEST, EAST), "najwyżej jedna naraz")
		gs.current_turn = 31
		pm.answer(gs, gs.pending_proposals[0], not refuse)
		dm.break_alliance(gs, EAST, COPTS)
		_rel(gs, COPTS, EAST).military_tension = 0.0
		for row: Array in [[39, false, false], [40, true, not refuse], [49, true, not refuse], [50, true, true]]:
			gs.current_turn = row[0]
			assert_eq(pm.is_open(gs, WEST, EAST), row[1], "inna religia, tura %d" % row[0])
			assert_eq(pm.is_open(gs, COPTS, EAST), row[2], "ta sama religia, tura %d, odmowa %s" % [row[0], refuse])
			assert_true(pm.is_open(gs, COPTS, WEST), "limit dotyczy tylko gracza")

func test_an_unanswered_proposal_expires_and_is_not_a_refusal() -> void:
	var gs := _state()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var tm := TurnManager.new()
	tm.set_ai_override(AIManager.new(rng))
	assert_true(pm.submit(gs, "alliance", COPTS, EAST))
	gs.current_turn = 31
	tm.process_turn(gs)
	assert_false(_rel(gs, COPTS, EAST).alliance_active)
	assert_eq(gs.pending_proposals.size(), 0)
	gs.current_turn = 40
	assert_true(pm.is_open(gs, COPTS, EAST))

# Pokonany gracz tylko obserwuje; bramka odmawia, bo przegrał.
func test_a_defeated_player_gets_no_proposals() -> void:
	var gs := _state()
	gs.get_player_religion().defeated_at_turn = 29
	assert_false(pm.submit(gs, "alliance", COPTS, EAST))
	assert_eq(gs.pending_proposals.size(), 0)
```

```diff
diff --git a/tests/engine/test_game_state.gd b/tests/engine/test_game_state.gd
index bb00199..2bb629d 100644
--- a/tests/engine/test_game_state.gd
+++ b/tests/engine/test_game_state.gd
@@ -218,3 +218,13 @@ func test_reset_clears_pending_condemnations():
 	gs.pending_condemnations.append({"from_id": "islam", "target_id": "x"})
 	gs.reset()
 	assert_eq(gs.pending_condemnations.size(), 0)
+
+func test_reset_clears_proposals():
+	var gs := _fresh_state()
+	gs.pending_proposals.append({"kind": "alliance", "from_id": "islam", "to_id": "x", "axis": "", "turn": 1})
+	gs.next_proposal_turn = 11
+	gs.proposal_refused_until["islam"] = 21
+	gs.reset()
+	assert_eq(gs.pending_proposals.size(), 0)
+	assert_eq(gs.next_proposal_turn, 0)
+	assert_eq(gs.proposal_refused_until.size(), 0)
```

- [ ] **Step 2:** `godot --headless --path . --import`, uruchom oba pliki — FAIL: `test_proposals.gd` się nie parsuje (brak `ProposalManager`; GUT widzi 1 skrypt zamiast 2), a do tego `test_reset_clears_proposals` (36 z 37).
- [ ] **Step 3: kod**

Nowy plik `scripts/engine/ProposalManager.gd`:

```gdscript
class_name ProposalManager
extends RefCounted

# Propozycje NPC (spec 23, etap 6b): sojusz, sobór i prośba o patronat. Drugi NPC zgadza się od razu, bo zgodę sprawdza
# bramka z DiplomacyManager. Do gracza propozycja trafia przez GameState.pending_proposals i czeka na odpowiedź
# w okienku do najbliższego End Turn.
# Propozycja: {kind: "alliance" | "council" | "patronage", from_id, to_id, axis (tylko sobór), turn}.
# Przy "patronage" from_id prosi, żeby to_id zostało jego patronem.

# Po propozycji w turze T następna od kogokolwiek od T+10, a od religii, której gracz odmówił, od T+20.
const INTERVAL_TURNS := 10

# Czy wolno teraz zwrócić się do to_id. Limit chroni tylko gracza.
func is_open(state: Node, from_id: String, to_id: String) -> bool:
	if not WarManager.new().player_decides(to_id, state):
		return true
	return state.current_turn >= state.next_proposal_turn \
			and state.current_turn >= int(state.proposal_refused_until.get(from_id, 0))

# "" = nadal możliwa; inaczej powód ze wspólnej bramki danej akcji.
func block_reason(state: Node, offer: Dictionary) -> String:
	var dm := DiplomacyManager.new()
	match offer["kind"]:
		"alliance": return dm.alliance_block_reason(state, offer["from_id"], offer["to_id"])
		"council": return dm.council_block_reason(state, offer["from_id"], offer["to_id"], offer["axis"])
		"patronage": return dm.suzerainty_block_reason(state, offer["from_id"], offer["to_id"])
	return "invalid"

func submit(state: Node, kind: String, from_id: String, to_id: String, axis: String = "") -> bool:
	var offer := {"kind": kind, "from_id": from_id, "to_id": to_id, "axis": axis, "turn": state.current_turn}
	if block_reason(state, offer) != "" or not is_open(state, from_id, to_id):
		return false
	if not WarManager.new().player_decides(to_id, state):
		return _conclude(state, offer)
	state.next_proposal_turn = state.current_turn + INTERVAL_TURNS
	state.pending_proposals.append(offer)
	return true

# Zgoda zawiera umowę, jeśli bramka nadal puszcza; dopiero wtedy proponujący płaci.
func answer(state: Node, offer: Dictionary, accept: bool) -> bool:
	if not state.pending_proposals.has(offer):
		return false
	state.pending_proposals.erase(offer)
	if not accept:
		state.proposal_refused_until[offer["from_id"]] = int(offer["turn"]) + 2 * INTERVAL_TURNS
		return false
	return _conclude(state, offer)

# Każda z tych funkcji sama sprawdza swoją bramkę i pobiera koszt od proponującego.
func _conclude(state: Node, offer: Dictionary) -> bool:
	var dm := DiplomacyManager.new()
	match offer["kind"]:
		"alliance": return dm.declare_alliance(state, offer["from_id"], offer["to_id"])
		"council": return dm.ecumenical_council(state, offer["from_id"], offer["to_id"], offer["axis"])
		"patronage": return dm.recognize_suzerainty(state, offer["from_id"], offer["to_id"])
	return false
```

```diff
diff --git a/scripts/engine/GameState.gd b/scripts/engine/GameState.gd
index 9302337..8c1a69b 100644
--- a/scripts/engine/GameState.gd
+++ b/scripts/engine/GameState.gd
@@ -12,6 +12,9 @@ var active_wars: Array[War] = []
 var pending_defeat_events: Array[DefeatEvent] = []
 var pending_peace_offers: Array[PeaceOffer] = []	# od NPC do gracza; ważne do najbliższego End Turn
 var pending_condemnations: Array[Dictionary] = []	# {from_id: autor, target_id: potępiony}; do najbliższego End Turn
+var pending_proposals: Array[Dictionary] = []	# sojusz, sobór albo patronat od NPC (opis pól w ProposalManager); do najbliższego End Turn
+var next_proposal_turn: int = 0	# wcześniej żaden NPC nie zwróci się do gracza z propozycją
+var proposal_refused_until: Dictionary = {}	# religia, której gracz odmówił → tura, od której znowu może proponować
 var relations: Array[RelationState] = []
 var active_coalitions: Array[Coalition] = []
 var missionary_missions: Array[MissionaryMission] = []
@@ -84,6 +87,9 @@ func reset() -> void:
 	pending_defeat_events.clear()
 	pending_peace_offers.clear()
 	pending_condemnations.clear()
+	pending_proposals.clear()
+	next_proposal_turn = 0
+	proposal_refused_until.clear()
 	relations.clear()
 	active_coalitions.clear()
 	missionary_missions.clear()
diff --git a/scripts/engine/TurnManager.gd b/scripts/engine/TurnManager.gd
index f383975..84e1ffc 100644
--- a/scripts/engine/TurnManager.gd
+++ b/scripts/engine/TurnManager.gd
@@ -32,6 +32,8 @@ func process_turn(state: Node) -> void:
 	# pomija je w drugim-najwyższym prestiżu i nie próbuje już ustawiać warunków wygranej.
 	state.pending_peace_offers.clear()	# zignorowana propozycja = odrzucona (spec 23)
 	state.pending_condemnations.clear()
+	# Bez odpowiedzi zostają tylko propozycje, których warunki zniknęły, zanim gracz je zobaczył: to nie odmowa.
+	state.pending_proposals.clear()
 	_clear_turn_events(state)
 	_expire_ideas(state)
 	_apply_passive_pressure(state.province_graph)
```

- [ ] **Step 4:** `godot --headless --path . --import`, `TEST` — PASS, 85 / 1280.
- [ ] **Step 5:** `git add` plików z listy oraz `scripts/engine/ProposalManager.gd.uid` i `tests/engine/test_proposals.gd.uid`, commit `feat: propozycje dyplomatyczne dla gracza (spec 23)`.

### Task 8: okienko propozycji

**Files:** Modify `scripts/ui/dialogs/WarDecisionDialog.gd`, `scripts/ui/MainShell.gd`, `scripts/ui/DiplomacyTexts.gd`, `scripts/ui/world/CouncilAxisPicker.gd`; Test `tests/ui/test_war_decision_dialog.gd`

Linia prognozy osi przechodzi z `CouncilAxisPicker` do `DiplomacyTexts.council_forecast`; istniejące testy wyboru osi pilnują, że tekst się nie zmienił. `test_an_outdated_proposal_opens_no_dialog` przechodzi od razu, bo okienka jeszcze nie ma.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/ui/test_war_decision_dialog.gd b/tests/ui/test_war_decision_dialog.gd
index 25fa9ad..9855c60 100644
--- a/tests/ui/test_war_decision_dialog.gd
+++ b/tests/ui/test_war_decision_dialog.gd
@@ -468,3 +468,77 @@ func test_outdated_condemnation_opens_no_dialog() -> void:
 	var shell := await _shell(state)
 	assert_null(shell._war_dialog)
 	assert_false(shell.is_end_turn_disabled())
+
+# === Spec 23 etap 6b: propozycje NPC ===
+
+# Gracz to Bizancjum z A 70; pozostali mają osie 50 i zaufanie 60 do gracza, a Koptom ktoś zagraża.
+func _proposal_state() -> Node:
+	var state := _state("eastern_christianity")
+	var dm := DiplomacyManager.new()
+	for religion: Religion in state.all_religions():
+		religion.prestige = 1000
+		religion.axes = {"A": 50.0, "B": 50.0, "C": 50.0, "D": 50.0}
+		religion.factions.clear()
+		if religion.id != "eastern_christianity":
+			dm.get_or_create_relation(state, religion.id, "eastern_christianity").theological_trust = 60.0
+	state.get_player_religion().axes["A"] = 70.0
+	dm.get_or_create_relation(state, "coptic_christianity", "arabian_paganism").military_tension = 70.0
+	return state
+
+func test_each_proposal_says_what_it_changes_and_waits_for_the_answer() -> void:
+	var copts := "coptic_christianity"
+	for row: Array in [
+			["alliance", "", "Propozycja sojuszu: ", ["wyklucza wojnę", "obniża napięcie o 15", "Koszt ponosi druga strona"]],
+			["council", "A", "Zaproszenie na sobór: ", ["Dogmatyzm / Mistycyzm: Ty 70 → 62, druga strona 50 → 58",
+				"po 15 prestiżu", "Koszt ponosi druga strona"]],
+			["patronage", "", "Prośba o patronat: ", ["+20 prestiżu",
+				"Wasal może później wypowiedzieć zwierzchnictwo; napięcie między wami wzrośnie wtedy o 30."]]]:
+		for accept: bool in [true, false]:
+			var state := _proposal_state()
+			assert_true(ProposalManager.new().submit(state, row[0], copts, "eastern_christianity", row[1]), row[0])
+			var before: int = state.get_player_religion().prestige
+			var shell := await _shell(state)
+			assert_eq(shell._war_dialog.get_node("%TitleLabel").text, row[2] + state.get_religion(copts).display_name)
+			for part: String in row[3] + ["Odmowa nic nie kosztuje."]:
+				assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text, part)
+			assert_eq(_option(shell, 0).text, "Przyjmij")
+			assert_eq(_option(shell, 1).text, "Odmów")
+			assert_true(shell.is_end_turn_disabled())
+			await _assert_dialog_on_screen(shell)
+			_option(shell, 0 if accept else 1).emit_signal("pressed")
+			assert_null(shell._war_dialog)
+			assert_false(shell.is_end_turn_disabled())
+			var rel := DiplomacyManager.new().get_or_create_relation(state, copts, "eastern_christianity")
+			var done: bool = {"alliance": rel.alliance_active, "council": rel.council_turn != -1,
+				"patronage": state.get_religion(copts).suzerain_id == "eastern_christianity"}[row[0]]
+			assert_eq(done, accept, row[0])
+			if not accept:
+				assert_eq(state.get_player_religion().prestige, before)
+
+func test_the_proposal_comes_after_the_condemnation() -> void:
+	var state := _proposal_state()
+	_condemnation(state)
+	assert_true(ProposalManager.new().submit(state, "alliance", "coptic_christianity", "eastern_christianity"))
+	var shell := await _shell(state)
+	assert_string_contains(shell._war_dialog.get_node("%TitleLabel").text, "Potępienie")
+	_option(shell, 1).emit_signal("pressed")
+	assert_string_contains(shell._war_dialog.get_node("%TitleLabel").text, "Propozycja sojuszu")
+
+func test_an_outdated_proposal_opens_no_dialog() -> void:
+	var state := _proposal_state()
+	assert_true(ProposalManager.new().submit(state, "alliance", "coptic_christianity", "eastern_christianity"))
+	DiplomacyManager.new().get_or_create_relation(state, "coptic_christianity", "eastern_christianity").military_tension = 50.0
+	var shell := await _shell(state)
+	assert_null(shell._war_dialog)
+	assert_false(shell.is_end_turn_disabled())
+
+func test_an_open_proposal_closes_when_the_game_is_decided() -> void:
+	var state := _proposal_state()
+	assert_true(ProposalManager.new().submit(state, "alliance", "coptic_christianity", "eastern_christianity"))
+	var shell := await _shell(state)
+	assert_not_null(shell._war_dialog)
+	state.game_outcome = GameOutcome.new()
+	shell.refresh()
+	assert_null(shell._war_dialog)
+	assert_true(shell.is_end_turn_disabled())
+	assert_false(DiplomacyManager.new().get_or_create_relation(state, "coptic_christianity", "eastern_christianity").alliance_active)
```

- [ ] **Step 2:** Uruchom plik — FAIL (24 z 27): `test_each_proposal_says_what_it_changes_and_waits_for_the_answer`, `test_the_proposal_comes_after_the_condemnation`, `test_an_open_proposal_closes_when_the_game_is_decided`.
- [ ] **Step 3: kod**

```diff
diff --git a/scripts/ui/DiplomacyTexts.gd b/scripts/ui/DiplomacyTexts.gd
index cdd4364..4cbd887 100644
--- a/scripts/ui/DiplomacyTexts.gd
+++ b/scripts/ui/DiplomacyTexts.gd
@@ -62,6 +62,17 @@ static func council_axis(state: Node, player_id: String, target_id: String, axis
 			return "jej frakcje są przeciw"
 	return UNAVAILABLE
 
+# Oś i przesunięcie obu stron. Jak w zakładce Wiara: pierwszy biegun wysoki, bo liczba rośnie w jego stronę.
+static func council_forecast(state: Node, player_id: String, other_id: String, axis: String) -> String:
+	var shift := DiplomacyManager.new().council_shift(state, player_id, other_id, axis)
+	var own: float = state.get_religion(player_id).get_axis(axis)
+	var other: float = state.get_religion(other_id).get_axis(axis)
+	return "%s: Ty %s → %s, druga strona %s → %s" % ([axis_poles(axis)]
+		+ [own, own + shift, other, other - shift].map(UIConstants.format_number))
+
+static func axis_poles(axis: String) -> String:
+	return "%s / %s" % [UIConstants.AXIS_POLE_NAMES[axis][1], UIConstants.AXIS_POLE_NAMES[axis][-1]]
+
 static func missionaries(state: Node, player_id: String, target_id: String) -> String:
 	var dm := DiplomacyManager.new()
 	var reason := dm.missionaries_block_reason(state, player_id, target_id)
diff --git a/scripts/ui/MainShell.gd b/scripts/ui/MainShell.gd
index 64ca247..a43f42e 100644
--- a/scripts/ui/MainShell.gd
+++ b/scripts/ui/MainShell.gd
@@ -143,6 +143,10 @@ func _show_next_war_decision(player: Religion) -> void:
 		if DiplomacyManager.new().can_join_condemnation(state, player.id, offer["from_id"], offer["target_id"]):
 			_open_war_dialog().show_condemnation(offer)
 			return
+	for offer: Dictionary in state.pending_proposals:
+		if ProposalManager.new().block_reason(state, offer) == "":
+			_open_war_dialog().show_proposal(offer)
+			return
 
 func _open_war_dialog() -> WarDecisionDialog:
 	_war_dialog = WarDecisionDialogScene.instantiate()
diff --git a/scripts/ui/dialogs/WarDecisionDialog.gd b/scripts/ui/dialogs/WarDecisionDialog.gd
index 6887d18..68e04d3 100644
--- a/scripts/ui/dialogs/WarDecisionDialog.gd
+++ b/scripts/ui/dialogs/WarDecisionDialog.gd
@@ -1,7 +1,8 @@
 class_name WarDecisionDialog
 extends Control
 
-# Okienko decyzji gracza po turze: propozycja pokoju, teologia klęski albo dołączenie do potępienia (spec 23).
+# Okienko decyzji gracza po turze: propozycja pokoju, teologia klęski, dołączenie do potępienia albo propozycja
+# dyplomatyczna NPC (spec 23).
 # Nie ma przycisku zamknięcia: decyzja jest wymagana przed zakończeniem tury.
 signal resolved
 
@@ -65,6 +66,38 @@ func show_condemnation(offer: Dictionary) -> void:
 	_add_option("Dołącz", func() -> void: dm.answer_condemnation(_state, offer, true))
 	_add_option("Nie", func() -> void: dm.answer_condemnation(_state, offer, false))
 
+# offer z GameState.pending_proposals. Prognoza soboru liczona teraz, bo osie mogły się zmienić od rozliczenia tury.
+func show_proposal(offer: Dictionary) -> void:
+	var sender_id: String = offer["from_id"]
+	var sender: String = _state.get_religion(sender_id).display_name
+	var rel := DiplomacyManager.new().get_or_create_relation(_state, _state.player_religion_id, sender_id)
+	var relation := "Teraz zaufanie %s, napięcie %s." % [
+		UIConstants.format_number(rel.theological_trust), UIConstants.format_number(rel.military_tension)]
+	var lines: Array[String] = []
+	match offer["kind"]:
+		"alliance":
+			_title.text = "Propozycja sojuszu: %s" % sender
+			lines = ["Sojusz wyklucza wojnę między wami i obniża napięcie o %d. %s" % [
+					int(DiplomacyManager.ALLIANCE_TENSION_DROP), relation],
+				"Koszt ponosi druga strona. Odmowa nic nie kosztuje."]
+		"council":
+			_title.text = "Zaproszenie na sobór: %s" % sender
+			lines = [DiplomacyTexts.council_forecast(_state, _state.player_religion_id, sender_id, offer["axis"]),
+				"Obie strony zyskają po %d prestiżu, zaufanie wzrośnie co najmniej o %d, a napięcie spadnie o %d. %s" % [
+					DiplomacyManager.COUNCIL_PRESTIGE_GAIN, int(DiplomacyManager.COUNCIL_TRUST_GAIN),
+					int(DiplomacyManager.COUNCIL_TENSION_DROP), relation],
+				"Koszt ponosi druga strona. Odmowa nic nie kosztuje."]
+		"patronage":
+			_title.text = "Prośba o patronat: %s" % sender
+			lines = ["Ta religia czuje się zagrożona i chce zostać Twoim wasalem. Zyskasz +%d prestiżu i +%d współpracy ekonomicznej, a wojna między wami będzie wykluczona. %s" % [
+					DiplomacyManager.SUZERAINTY_PATRON_PRESTIGE_GAIN, int(DiplomacyManager.SUZERAINTY_ECON_GAIN), relation],
+				"Wasal może później wypowiedzieć zwierzchnictwo; napięcie między wami wzrośnie wtedy o %d." % int(DiplomacyManager.RENOUNCE_TENSION_INCREASE),
+				"Odmowa nic nie kosztuje."]
+	_body.text = "\n".join(lines)
+	var pm := ProposalManager.new()
+	_add_option("Przyjmij", func() -> void: pm.answer(_state, offer, true))
+	_add_option("Odmów", func() -> void: pm.answer(_state, offer, false))
+
 func focus_first_option() -> void:
 	(_options.get_child(0) as Button).grab_focus()
 
diff --git a/scripts/ui/world/CouncilAxisPicker.gd b/scripts/ui/world/CouncilAxisPicker.gd
index 19fa43b..a6e1bcd 100644
--- a/scripts/ui/world/CouncilAxisPicker.gd
+++ b/scripts/ui/world/CouncilAxisPicker.gd
@@ -11,22 +11,12 @@ func _ready() -> void:
 		_button(axis).pressed.connect(_on_axis_pressed.bind(axis))
 
 func show_axes(state: Node, player_id: String, target_id: String) -> void:
-	var player: Religion = state.get_religion(player_id)
-	var target: Religion = state.get_religion(target_id)
-	var dm := DiplomacyManager.new()
 	for axis: String in AXES:
 		var blocked := DiplomacyTexts.council_axis(state, player_id, target_id, axis)
 		var button := _button(axis)
 		button.disabled = blocked != ""
-		# Jak w zakładce Wiara: pierwszy biegun wysoki, bo liczba rośnie w jego stronę.
-		var poles := "%s / %s" % [UIConstants.AXIS_POLE_NAMES[axis][1], UIConstants.AXIS_POLE_NAMES[axis][-1]]
-		if blocked != "":
-			button.text = "%s: %s" % [poles, blocked]
-			continue
-		var shift := dm.council_shift(state, player_id, target_id, axis)
-		var values: Array = [player.get_axis(axis), player.get_axis(axis) + shift,
-			target.get_axis(axis), target.get_axis(axis) - shift].map(UIConstants.format_number)
-		button.text = "%s: Ty %s → %s, druga strona %s → %s" % ([poles] + values)
+		button.text = DiplomacyTexts.council_forecast(state, player_id, target_id, axis) if blocked == "" \
+				else "%s: %s" % [DiplomacyTexts.axis_poles(axis), blocked]
 
 func _button(axis: String) -> Button:
 	return get_node("%%%sButton" % axis)
```

- [ ] **Step 4:** `TEST` — PASS, 85 / 1284.
- [ ] **Step 5:** `git add` pięciu plików, commit `feat: okienko propozycji dyplomatycznych NPC (spec 23)`.

## Chunk 3: inicjatywa NPC

### Task 9: wybór akcji

**Files:** Modify `scripts/engine/AIManager.gd`, `scripts/engine/DiplomacyManager.gd`; Create `tests/engine/test_npc_initiative.gd`

`AIManager` niczego nie zmienia w stanie; zwraca akcję jako słownik. W `DiplomacyManager` zmienia się tylko nazwa `_find_relation` → `find_relation`.

- [ ] **Step 1: testy**

Nowy plik `tests/engine/test_npc_initiative.gd`:

```gdscript
extends GutTest

# Spec 23 etap 6b: NPC sami prowadzą dyplomację.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const ISLAM := "islam"
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const COPTS := "coptic_christianity"
const ARABS := "arabian_paganism"
const ZORO := "zoroastrianism"
const SLAVS := "slavic_paganism"

var ai := AIManager.new()
var dm := DiplomacyManager.new()

# Osie wszędzie 50, bez frakcji, 1000 prestiżu i bez relacji: te ustawia test. Gracz to islam.
func _state(player_id: String = ISLAM) -> Node:
	var gs: Node = GameStateScript.new()
	autofree(gs)
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	for religion: Religion in gs.all_religions():
		religion.prestige = 1000
		religion.axes = {"A": 50.0, "B": 50.0, "C": 50.0, "D": 50.0}
		religion.factions.clear()
	return gs

func _rel(gs: Node, a: String, b: String, trust: float, tension: float = 0.0) -> RelationState:
	var rel := dm.get_or_create_relation(gs, a, b)
	rel.theological_trust = trust
	rel.military_tension = tension
	return rel

func _add_war(gs: Node, attacker_id: String, defender_id: String) -> War:
	var war := War.new()
	war.attacker_id = attacker_id
	war.defender_id = defender_id
	gs.active_wars.append(war)
	return war

func _faction(religion: Religion, axis: String, direction: int, influence: float = 1.0) -> void:
	var faction := Faction.new()
	faction.influence = influence
	faction.axis_preferences = [{"axis": axis, "direction": direction}]
	religion.factions.append(faction)

func _partners(gs: Node, id: String) -> Array[String]:
	return ai.diplomatic_partners(gs, gs.get_religion(id))

func _action(gs: Node, id: String) -> Dictionary:
	return ai.choose_diplomatic_action(gs, gs.get_religion(id))

# === Partner ===

func test_partners_go_from_a_common_enemy_through_the_highest_trust() -> void:
	var gs := _state()
	_rel(gs, EAST, WEST, 10.0)
	_rel(gs, EAST, COPTS, 60.0)
	_rel(gs, EAST, SLAVS, 30.0)
	_rel(gs, EAST, ARABS, 0.0, 50.0)
	assert_eq(_partners(gs, EAST), [COPTS, SLAVS, WEST] as Array[String])
	_rel(gs, WEST, ARABS, 0.0, 50.0)
	assert_eq(_partners(gs, EAST), [WEST, COPTS, SLAVS] as Array[String], "wspólny wróg przed zaufaniem")

func test_allies_enemies_and_the_defeated_are_not_partners() -> void:
	var gs := _state()
	_rel(gs, EAST, WEST, 60.0).alliance_active = true
	_rel(gs, EAST, SLAVS, 60.0, 50.0)
	_rel(gs, EAST, ARABS, 60.0, 49.9)
	_rel(gs, EAST, COPTS, 60.0)
	_rel(gs, EAST, ZORO, 60.0)
	_add_war(gs, COPTS, EAST)
	gs.get_religion(ZORO).defeated_at_turn = 1
	assert_eq(_partners(gs, EAST), [ARABS] as Array[String])

func test_looking_for_a_partner_creates_no_relations() -> void:
	var gs := _state()
	_rel(gs, EAST, WEST, 0.0)
	assert_eq(_action(gs, EAST), {})
	assert_eq(_action(gs, SLAVS), {})
	assert_eq(gs.relations.size(), 1)

# === Krok ===

func test_the_first_available_step_is_alliance_then_council_then_missionaries() -> void:
	var gs := _state()
	var rel := _rel(gs, EAST, WEST, 50.0)
	gs.get_religion(WEST).axes["B"] = 70.0
	assert_eq(_action(gs, EAST), {"kind": "alliance", "to_id": WEST, "axis": ""})
	rel.theological_trust = 45.0
	assert_eq(_action(gs, EAST), {"kind": "council", "to_id": WEST, "axis": "B"})
	rel.council_turn = gs.current_turn
	assert_eq(_action(gs, EAST), {"kind": "missionaries", "to_id": WEST, "axis": ""})
	rel.theological_trust = 30.0
	assert_eq(_action(gs, EAST), {})

func test_the_next_partner_gets_a_chance_when_the_first_has_no_step() -> void:
	var gs := _state()
	_rel(gs, EAST, WEST, 5.0)
	_rel(gs, EAST, ARABS, 0.0, 60.0)
	_rel(gs, WEST, ARABS, 0.0, 60.0)
	_rel(gs, EAST, COPTS, 35.0)
	assert_eq(_partners(gs, EAST), [WEST, COPTS] as Array[String])
	assert_eq(_action(gs, EAST), {"kind": "missionaries", "to_id": COPTS, "axis": ""})

func test_an_npc_below_50_prestige_starts_nothing() -> void:
	var gs := _state()
	_rel(gs, EAST, WEST, 80.0)
	gs.get_religion(EAST).prestige = 49
	assert_eq(_action(gs, EAST), {})
	gs.get_religion(EAST).prestige = 50
	assert_eq(_action(gs, EAST)["kind"], "alliance")

# Limit propozycji zamyka drogę do gracza, ale misjonarze nie wymagają jego zgody.
func test_with_a_closed_queue_the_player_gets_only_missionaries() -> void:
	var gs := _state(WEST)
	_rel(gs, EAST, WEST, 80.0)
	assert_eq(_action(gs, EAST)["kind"], "alliance")
	gs.next_proposal_turn = gs.current_turn + 1
	assert_eq(_action(gs, EAST), {"kind": "missionaries", "to_id": WEST, "axis": ""})

# === Oś soboru ===

func test_the_council_axis_suits_the_factions_of_the_convener() -> void:
	var gs := _state()
	var east: Religion = gs.get_religion(EAST)
	gs.get_religion(WEST).axes = {"A": 80.0, "B": 60.0, "C": 50.0, "D": 20.0}
	_rel(gs, EAST, WEST, 45.0)
	assert_eq(ai.choose_council_axis(gs, EAST, WEST), "A", "bez frakcji: największe przesunięcie, przy remisie pierwsza oś")
	_faction(east, "A", -1)
	assert_eq(ai.choose_council_axis(gs, EAST, WEST), "D", "oś wbrew frakcjom odpada")
	_faction(east, "B", 1, 0.5)
	assert_eq(ai.choose_council_axis(gs, EAST, WEST), "B", "poparcie przed wielkością przesunięcia")
	_faction(gs.get_religion(WEST), "B", 1)
	assert_eq(ai.choose_council_axis(gs, EAST, WEST), "D", "partner NPC też ma swoje frakcje")
	_faction(east, "D", 1)
	assert_eq(ai.choose_council_axis(gs, EAST, WEST), "", "C się nie różni")
	assert_eq(_action(gs, EAST)["kind"], "missionaries")

# === Patronat ===

# Koptowie (3 prowincje) boją się Religii Arabskich; Bizancjum ma 8 prowincji, Słowianie 7, islam 1.
func _threatened_copts(player_id: String = ISLAM) -> Node:
	var gs := _state(player_id)
	_rel(gs, COPTS, ARABS, 0.0, 70.0)
	_rel(gs, COPTS, EAST, 45.0)
	_rel(gs, COPTS, SLAVS, 45.0)
	return gs

func test_a_threatened_npc_asks_the_strongest_eligible_patron_first() -> void:
	for player_id: String in [ISLAM, EAST]:
		var gs := _threatened_copts(player_id)
		gs.get_religion(COPTS).prestige = 0
		assert_eq(_action(gs, COPTS), {"kind": "patronage", "to_id": EAST, "axis": ""}, "gracz %s; prośba jest darmowa" % player_id)
		_rel(gs, COPTS, EAST, 40.0)
		assert_eq(_action(gs, COPTS), {"kind": "patronage", "to_id": SLAVS, "axis": ""}, "za małe zaufanie do Bizancjum")

func test_without_a_threat_or_with_a_patron_nobody_is_asked() -> void:
	var gs := _threatened_copts()
	_rel(gs, COPTS, ARABS, 0.0, 69.9)
	assert_eq(_action(gs, COPTS)["kind"], "missionaries")
	_rel(gs, COPTS, ARABS, 0.0, 70.0)
	gs.get_religion(COPTS).suzerain_id = SLAVS
	assert_eq(_action(gs, COPTS)["kind"], "missionaries")

func test_the_next_patron_is_asked_when_the_player_has_a_closed_queue() -> void:
	var gs := _threatened_copts(EAST)
	gs.next_proposal_turn = gs.current_turn + 1
	assert_eq(_action(gs, COPTS)["to_id"], SLAVS)

# === Wyjście z więzi ===

func test_a_vassal_leaves_when_the_threat_is_over_or_defeat_is_five_turns_away() -> void:
	var gs := _threatened_copts()
	var copts: Religion = gs.get_religion(COPTS)
	assert_false(ai.should_renounce_suzerainty(gs, copts), "bez patrona")
	copts.suzerain_id = EAST
	assert_false(ai.should_renounce_suzerainty(gs, copts))
	for row: Array in [[14, false], [15, true]]:
		gs.defeat_progress[COPTS] = {"vassalage_turns": row[0]}
		assert_eq(ai.should_renounce_suzerainty(gs, copts), row[1], "%d tur wasalstwa" % row[0])
	gs.defeat_progress.clear()
	_rel(gs, COPTS, ARABS, 0.0, 69.9)
	assert_true(ai.should_renounce_suzerainty(gs, copts))
	_rel(gs, COPTS, EAST, 45.0, 90.0)
	assert_true(ai.should_renounce_suzerainty(gs, copts), "patron nie chroni przed samym sobą")

func test_hostile_allies_are_listed_from_tension_50() -> void:
	var gs := _state()
	_rel(gs, EAST, WEST, 0.0, 50.0).alliance_active = true
	_rel(gs, EAST, SLAVS, 0.0, 49.9).alliance_active = true
	_rel(gs, EAST, COPTS, 0.0, 90.0)
	assert_eq(ai.hostile_allies(gs, gs.get_religion(EAST)), [WEST] as Array[String])
	assert_eq(ai.hostile_allies(gs, gs.get_religion(WEST)), [EAST] as Array[String])

func test_both_chances_are_20_percent() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var reference := RandomNumberGenerator.new()
	reference.seed = 1
	var seeded := AIManager.new(rng)
	var hits := 0
	for i in 100:
		var expected := reference.randf() < 0.2
		assert_eq(seeded.should_start_diplomacy(), expected)
		hits += int(expected)
		assert_eq(seeded.should_break_alliance(), reference.randf() < 0.2)
	assert_between(hits, 1, 99, "próba obejmuje oba wyniki")
```

- [ ] **Step 2:** `godot --headless --path . --import`, uruchom plik — FAIL: wszystkie 14 testów (brak metod w `AIManager`).
- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/AIManager.gd b/scripts/engine/AIManager.gd
index 4fe7cbe..581c3a0 100644
--- a/scripts/engine/AIManager.gd
+++ b/scripts/engine/AIManager.gd
@@ -25,6 +25,13 @@ const AI_INTERDICT_TENSION := 50.0
 const AI_INTERDICT_CHANCE := 0.25	# na turę, gdy jest kogo potępić
 const AI_INTERDICT_WAR_MEMORY_TURNS := 10
 
+# === Spec 23 etap 6b: inicjatywa dyplomatyczna ===
+const AI_DIPLOMACY_MIN_PRESTIGE := 50
+const AI_DIPLOMACY_CHANCE := 0.2	# na turę: jedna akcja
+const AI_DIPLOMACY_TENSION := 50.0	# partner: napięcie poniżej; sojusznik: zerwanie od tej wartości
+const AI_BREAK_ALLIANCE_CHANCE := 0.2	# na turę i wrogiego sojusznika
+const AI_RENOUNCE_TURNS_LEFT := 5	# tyle tur przed porażką przez wasalstwo NPC wypowiada zwierzchnictwo
+
 var rng: RandomNumberGenerator
 
 func _init(injected_rng: RandomNumberGenerator = null) -> void:
@@ -226,3 +233,117 @@ func choose_interdict_target(state: Node, religion: Religion, only_id: String =
 			best = target.id
 			best_tension = tension
 	return best
+
+# === Inicjatywa dyplomatyczna (spec 23, etap 6b) ===
+
+# Osobno, żeby testy mogły wyłączyć los.
+func should_start_diplomacy() -> bool:
+	return rng.randf() < AI_DIPLOMACY_CHANCE
+
+func should_break_alliance() -> bool:
+	return rng.randf() < AI_BREAK_ALLIANCE_CHANCE
+
+# {} = nic do zrobienia; inaczej {kind: "patronage" | "alliance" | "council" | "missionaries", to_id, axis}.
+# Prośba o patronat nic nie kosztuje, więc nie wymaga prestiżu, i ma pierwszeństwo: zagrożenie nie czeka.
+func choose_diplomatic_action(state: Node, religion: Religion) -> Dictionary:
+	var patron_id := choose_patron(state, religion)
+	if patron_id != "":
+		return {"kind": "patronage", "to_id": patron_id, "axis": ""}
+	if religion.prestige < AI_DIPLOMACY_MIN_PRESTIGE:
+		return {}
+	for partner_id: String in diplomatic_partners(state, religion):
+		var action := _first_step(state, religion.id, partner_id)
+		if not action.is_empty():
+			return action
+	return {}
+
+# Najwięcej prowincji, potem prestiż. Czy NPC jest dość słaby i zagrożony, sprawdza bramka.
+func choose_patron(state: Node, client: Religion) -> String:
+	var dm := DiplomacyManager.new()
+	var pm := ProposalManager.new()
+	var graph: ProvinceGraph = state.province_graph
+	var best: Religion = null
+	var best_size := 0
+	for patron: Religion in state.all_religions():
+		# Bramka zakłada relację, więc pyta się ją tylko o pary, które już coś łączy.
+		if patron.id == client.id or dm.find_relation(state, client.id, patron.id) == null \
+				or dm.suzerainty_block_reason(state, client.id, patron.id) != "" \
+				or not pm.is_open(state, client.id, patron.id):
+			continue
+		var size := graph.provinces_with_owner(patron.id).size()
+		if best == null or size > best_size or (size == best_size and patron.prestige > best.prestige):
+			best = patron
+			best_size = size
+	return "" if best == null else best.id
+
+# Kandydaci w kolejności: ze wspólnym wrogiem, potem z najwyższym zaufaniem.
+func diplomatic_partners(state: Node, religion: Religion) -> Array[String]:
+	var dm := DiplomacyManager.new()
+	var wm := WarManager.new()
+	var found: Array[Dictionary] = []
+	for other: Religion in state.all_religions():
+		if other.id == religion.id or other.defeated_at_turn != -1:
+			continue
+		var rel := dm.find_relation(state, religion.id, other.id)
+		if rel == null or rel.alliance_active or rel.military_tension >= AI_DIPLOMACY_TENSION \
+				or wm.find_war(religion.id, other.id, state) != null:
+			continue
+		found.append({"id": other.id, "trust": rel.theological_trust,
+			"common_enemy": dm.common_enemy(state, religion.id, other.id) != ""})
+	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
+		if a["common_enemy"] != b["common_enemy"]:
+			return a["common_enemy"]
+		if a["trust"] != b["trust"]:
+			return a["trust"] > b["trust"]
+		return a["id"] < b["id"])
+	var result: Array[String] = []
+	result.assign(found.map(func(entry: Dictionary) -> String: return entry["id"]))
+	return result
+
+func _first_step(state: Node, source_id: String, target_id: String) -> Dictionary:
+	var dm := DiplomacyManager.new()
+	if ProposalManager.new().is_open(state, source_id, target_id):
+		if dm.alliance_block_reason(state, source_id, target_id) == "":
+			return {"kind": "alliance", "to_id": target_id, "axis": ""}
+		var axis := choose_council_axis(state, source_id, target_id)
+		if axis != "" and dm.council_block_reason(state, source_id, target_id, axis) == "":
+			return {"kind": "council", "to_id": target_id, "axis": axis}
+	if dm.missionaries_block_reason(state, source_id, target_id) == "":
+		return {"kind": "missionaries", "to_id": target_id, "axis": ""}
+	return {}
+
+# Bramka soboru nie pyta o frakcje zwołującego, więc pilnuje ich ten wybór: oś z największym ich poparciem,
+# nigdy wbrew przewadze; przy remisie największe przesunięcie. "" = żadna.
+func choose_council_axis(state: Node, source_id: String, target_id: String) -> String:
+	var dm := DiplomacyManager.new()
+	var source: Religion = state.get_religion(source_id)
+	var best := ""
+	var best_support := 0.0
+	var best_size := 0.0
+	for axis: String in source.axes:
+		if dm.council_axis_block_reason(state, source_id, target_id, axis) != "":
+			continue
+		var shift := dm.council_shift(state, source_id, target_id, axis)
+		var support := net_support(source, axis, shift)
+		if support < 0.0:
+			continue
+		if best == "" or support > best_support or (support == best_support and absf(shift) > best_size):
+			best = axis
+			best_support = support
+			best_size = absf(shift)
+	return best
+
+func should_renounce_suzerainty(state: Node, client: Religion) -> bool:
+	if client.suzerain_id == "":
+		return false
+	var turns: int = state.defeat_progress.get(client.id, {}).get("vassalage_turns", 0)
+	return VictoryManager.VASSAL_DEFEAT_TURNS_REQUIRED - turns <= AI_RENOUNCE_TURNS_LEFT \
+			or not DiplomacyManager.new().is_threatened(state, client.id, client.suzerain_id)
+
+func hostile_allies(state: Node, religion: Religion) -> Array[String]:
+	var result: Array[String] = []
+	for rel: RelationState in state.relations:
+		if rel.alliance_active and rel.military_tension >= AI_DIPLOMACY_TENSION \
+				and religion.id in [rel.religion_a_id, rel.religion_b_id]:
+			result.append(rel.religion_b_id if rel.religion_a_id == religion.id else rel.religion_a_id)
+	return result
diff --git a/scripts/engine/DiplomacyManager.gd b/scripts/engine/DiplomacyManager.gd
index a2dee29..a1e3392 100644
--- a/scripts/engine/DiplomacyManager.gd
+++ b/scripts/engine/DiplomacyManager.gd
@@ -143,7 +143,7 @@ func _pair_key(a: String, b: String) -> Array:
 	return pair
 
 # Sam odczyt; null = pary jeszcze nic nie łączy. Do przeglądania osób trzecich: samo sprawdzenie nie może zakładać im relacji, bo ruszyłby ich dryf.
-func _find_relation(state: Node, a: String, b: String) -> RelationState:
+func find_relation(state: Node, a: String, b: String) -> RelationState:
 	var key := _pair_key(a, b)
 	for rel: RelationState in state.relations:
 		if rel.religion_a_id == key[0] and rel.religion_b_id == key[1]:
@@ -151,7 +151,7 @@ func _find_relation(state: Node, a: String, b: String) -> RelationState:
 	return null
 
 func get_or_create_relation(state: Node, a: String, b: String) -> RelationState:
-	var found := _find_relation(state, a, b)
+	var found := find_relation(state, a, b)
 	if found != null:
 		return found
 	var key := _pair_key(a, b)
@@ -209,8 +209,8 @@ func common_enemy(state: Node, a_id: String, b_id: String) -> String:
 	for other: Religion in state.all_religions():
 		if other.id in [a_id, b_id] or other.defeated_at_turn != -1:
 			continue
-		var with_a := _find_relation(state, a_id, other.id)
-		var with_b := _find_relation(state, b_id, other.id)
+		var with_a := find_relation(state, a_id, other.id)
+		var with_b := find_relation(state, b_id, other.id)
 		if with_a != null and with_a.military_tension >= COMMON_ENEMY_TENSION \
 				and with_b != null and with_b.military_tension >= COMMON_ENEMY_TENSION:
 			return other.id
@@ -648,7 +648,7 @@ func is_threatened(state: Node, religion_id: String, except_id: String = "") ->
 	for other: Religion in state.all_religions():
 		if other.id in [religion_id, except_id] or other.defeated_at_turn != -1:
 			continue
-		var rel := _find_relation(state, religion_id, other.id)
+		var rel := find_relation(state, religion_id, other.id)
 		if wm.find_war(religion_id, other.id, state) != null \
 				or (rel != null and rel.military_tension >= VASSAL_THREAT_TENSION):
 			return true
```

- [ ] **Step 4:** `TEST` — PASS, 86 / 1298.
- [ ] **Step 5:** `git add` trzech plików oraz `tests/engine/test_npc_initiative.gd.uid`, commit `feat: NPC wybiera partnera, krok i patrona (spec 23)`.

### Task 10: dyplomacja NPC w turze

**Files:** Modify `scripts/engine/TurnManager.gd`; Test `tests/engine/test_npc_initiative.gd`, `tests/engine/test_diplomacy_manager.gd`

Cztery testy w `test_diplomacy_manager.gd` dostają `NoDiplomacyAI`. Przechodzą także przed zmianą kodu; bez tej poprawki dwa z nich nie przechodziłyby po niej nigdy, a dwa losowo.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/engine/test_diplomacy_manager.gd b/tests/engine/test_diplomacy_manager.gd
index e059c9e..a260b7d 100644
--- a/tests/engine/test_diplomacy_manager.gd
+++ b/tests/engine/test_diplomacy_manager.gd
@@ -7,6 +7,20 @@ const DiplomacyManagerScript := preload("res://scripts/engine/DiplomacyManager.g
 const MissionaryMissionScript := preload("res://scripts/engine/MissionaryMission.gd")
 const TurnManagerScript := preload("res://scripts/engine/TurnManager.gd")
 
+# Inicjatywa NPC (spec 23 etap 6b) zmienia zaufanie i więzi, więc testy dryfu i cyklu wasalstwa ją wyłączają.
+class NoDiplomacyAI extends AIManager:
+	func should_start_diplomacy() -> bool:
+		return false
+	func should_break_alliance() -> bool:
+		return false
+	func should_renounce_suzerainty(_state: Node, _client: Religion) -> bool:
+		return false
+
+func _turns_without_npc_diplomacy() -> TurnManager:
+	var tm := TurnManager.new()
+	tm.set_ai_override(NoDiplomacyAI.new())
+	return tm
+
 func _make_state() -> Node:
 	var gs: Node = GameStateScript.new()
 	var religions := ReligionLoader.load_from_file("res://data/religions_historical.json")
@@ -1391,7 +1405,7 @@ func test_integration_vassalage_lifecycle() -> void:
 	# Cykl: uznanie zwierzchnictwa → trybut (5 tur) → vassal_council × 4 z cooldownem → auto-bunt.
 	var gs := _make_state()
 	var dm := DiplomacyManager.new()
-	var tm := TurnManagerScript.new()
+	var tm := _turns_without_npc_diplomacy()
 
 	var client: Religion = gs.get_religion("judaism")
 	var patron: Religion = gs.get_religion("western_christianity")
@@ -1661,7 +1675,7 @@ func test_integration_vassal_auto_join_in_turn_manager_pipeline() -> void:
 	# Klient "judaism" ma suzerain_id="western_christianity".
 	# Po process_turn, auto_join_vassals_to_coalitions powinno dodać judaism do koalicji wraz z patronem.
 	var gs := _make_state()
-	var tm := TurnManagerScript.new()
+	var tm := _turns_without_npc_diplomacy()
 	var dm := DiplomacyManager.new()
 	var wm := WarManager.new()
 
@@ -1774,7 +1788,7 @@ func test_compute_affinity_self_pair_returns_same_family() -> void:
 # === Plan 21: integration ===
 
 func test_interdict_recovers_via_drift() -> void:
-	var tm := TurnManager.new()
+	var tm := _turns_without_npc_diplomacy()
 	var gs := _make_state()
 	var dm := DiplomacyManager.new()
 	# Setup trust = 35 (same-family baseline, islam ↔ western_christianity)
@@ -1794,7 +1808,7 @@ func test_interdict_recovers_via_drift() -> void:
 	assert_almost_eq(rel.theological_trust, 35.0, 0.001, "Drift recovery do baseline po 50 turach (10 → 10+50*0.5=35)")
 
 func test_bootstrap_unlocks_missionaries_for_same_family() -> void:
-	var tm := TurnManager.new()
+	var tm := _turns_without_npc_diplomacy()
 	var gs := _make_state()
 	var dm := DiplomacyManager.new()
 	# Setup: start trust=0 (default), islam ↔ western_christianity (same family abrahamic, baseline 35)
diff --git a/tests/engine/test_npc_initiative.gd b/tests/engine/test_npc_initiative.gd
index b55682d..d3eb388 100644
--- a/tests/engine/test_npc_initiative.gd
+++ b/tests/engine/test_npc_initiative.gd
@@ -207,3 +207,118 @@ func test_both_chances_are_20_percent() -> void:
 		hits += int(expected)
 		assert_eq(seeded.should_break_alliance(), reference.randf() < 0.2)
 	assert_between(hits, 1, 99, "próba obejmuje oba wyniki")
+
+# === Tura ===
+
+# Zawsze próbuje i zawsze zrywa; uczeni nie zabierają prestiżu, a wojen i interdyktów w pierwszych turach nie ma.
+class EagerDiplomatAI extends AIManager:
+	func should_start_diplomacy() -> bool:
+		return true
+	func should_break_alliance() -> bool:
+		return true
+	func should_dispatch_scholar(_religion: Religion) -> bool:
+		return false
+
+class IdleDiplomatAI extends EagerDiplomatAI:
+	func should_start_diplomacy() -> bool:
+		return false
+
+func _turns(diplomat: AIManager = EagerDiplomatAI.new()) -> TurnManager:
+	var tm := TurnManager.new()
+	tm.set_ai_override(diplomat)
+	return tm
+
+# Tylko podana religia ma prestiż na inicjatywę.
+func _only(gs: Node, id: String) -> void:
+	for religion: Religion in gs.all_religions():
+		religion.prestige = 1000 if religion.id == id else 0
+
+func _kinds(gs: Node) -> Array:
+	return gs.turn_events.map(func(e: Dictionary) -> Array: return [e["kind"], e["from_id"], e["to_id"]])
+
+func test_npcs_make_deals_from_the_first_turn() -> void:
+	var gs := _state()
+	assert_eq(gs.current_turn, 1)
+	_rel(gs, EAST, WEST, 60.0)
+	_only(gs, EAST)
+	_turns().process_turn(gs)
+	assert_true(dm.find_relation(gs, EAST, WEST).alliance_active)
+	assert_has(_kinds(gs), ["alliance_made", EAST, WEST])
+
+func test_an_npc_does_one_thing_per_turn() -> void:
+	var gs := _state()
+	_rel(gs, EAST, WEST, 60.0)
+	_rel(gs, EAST, COPTS, 60.0)
+	_only(gs, EAST)
+	_turns()._npc_diplomacy(gs)
+	assert_eq(_kinds(gs), [["alliance_made", EAST, COPTS]])
+
+func test_without_a_lucky_roll_nothing_starts() -> void:
+	var gs := _state()
+	_rel(gs, EAST, WEST, 60.0)
+	_turns(IdleDiplomatAI.new())._npc_diplomacy(gs)
+	assert_eq(_kinds(gs), [])
+
+func test_the_player_and_the_defeated_start_nothing() -> void:
+	var gs := _state(EAST)
+	_rel(gs, EAST, WEST, 60.0)
+	gs.get_religion(WEST).defeated_at_turn = 1
+	_rel(gs, EAST, SLAVS, 0.0, 60.0).alliance_active = true
+	_only(gs, EAST)
+	gs.get_religion(SLAVS).defeated_at_turn = 1
+	_turns()._npc_diplomacy(gs)
+	assert_eq(_kinds(gs), [])
+	assert_true(dm.find_relation(gs, EAST, SLAVS).alliance_active, "sojusze gracza zrywa tylko gracz")
+
+func test_missionaries_reach_the_player_without_a_question() -> void:
+	var gs := _state()
+	_rel(gs, EAST, ISLAM, 35.0)
+	_only(gs, EAST)
+	_turns()._npc_diplomacy(gs)
+	assert_eq(_kinds(gs), [["missionaries_sent", EAST, ISLAM]])
+	assert_eq(gs.pending_proposals.size(), 0)
+
+func test_an_alliance_with_the_player_waits_for_the_answer() -> void:
+	var gs := _state()
+	_rel(gs, EAST, ISLAM, 60.0)
+	_only(gs, EAST)
+	_turns().process_turn(gs)
+	assert_eq(gs.pending_proposals.size(), 1, "propozycja z tej tury czeka na gracza")
+	assert_eq(gs.pending_proposals[0]["kind"], "alliance")
+	assert_false(dm.find_relation(gs, EAST, ISLAM).alliance_active)
+
+func test_a_threatened_npc_becomes_a_vassal() -> void:
+	var gs := _threatened_copts()
+	_only(gs, COPTS)
+	gs.get_religion(COPTS).prestige = 0
+	_turns()._npc_diplomacy(gs)
+	assert_eq(gs.get_religion(COPTS).suzerain_id, EAST)
+	assert_eq(_kinds(gs), [["vassalage_accepted", COPTS, EAST]])
+
+func test_a_vassal_leaves_without_a_roll_and_waits_ten_turns() -> void:
+	var gs := _threatened_copts()
+	var copts: Religion = gs.get_religion(COPTS)
+	copts.suzerain_id = EAST
+	gs.defeat_progress[COPTS] = {"vassalage_turns": 15}
+	_turns(IdleDiplomatAI.new())._npc_diplomacy(gs)
+	assert_eq(_kinds(gs), [["vassalage_renounced", COPTS, EAST]])
+	assert_eq(ai.choose_patron(gs, copts), SLAVS, "przerwa dotyczy tylko dawnego patrona")
+
+func test_a_hostile_alliance_is_broken_also_with_the_player() -> void:
+	# Zrywa pierwsza strona, która nie jest graczem; druga nie ma już czego zrywać.
+	for row: Array in [[ISLAM, WEST, EAST], [WEST, EAST, WEST]]:
+		var gs := _state(row[0])
+		_rel(gs, EAST, WEST, 0.0, 50.0).alliance_active = true
+		_turns(IdleDiplomatAI.new())._npc_diplomacy(gs)
+		assert_false(dm.find_relation(gs, EAST, WEST).alliance_active)
+		assert_eq(_kinds(gs), [["alliance_broken", row[1], row[2]]])
+
+func test_a_schism_religion_without_relations_does_nothing() -> void:
+	var gs := _state()
+	_faction(gs.get_religion(EAST), "A", 1, 0.5)
+	var child: Religion = SchismManager.new().trigger_schism(gs.get_religion(EAST).factions[0], gs.get_religion(EAST), gs)
+	_only(gs, child.id)
+	gs.turn_events.clear()
+	_turns()._npc_diplomacy(gs)
+	assert_eq(_kinds(gs), [])
+	assert_eq(gs.relations.size(), 0, "samo rozejrzenie się nie zakłada relacji")
```

- [ ] **Step 2:** Uruchom oba pliki — FAIL (153 z 163): dziesięć nowych testów z sekcji „Tura” w `test_npc_initiative.gd`.
- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/TurnManager.gd b/scripts/engine/TurnManager.gd
index 84e1ffc..cb172c7 100644
--- a/scripts/engine/TurnManager.gd
+++ b/scripts/engine/TurnManager.gd
@@ -7,7 +7,7 @@ const TENSION_MAX_GROWTH := 4.0
 const TENSION_REST := 20.0
 const TENSION_DECAY := 1.0
 const BELIEVER_EXODUS_PER_TURN := 5
-const NPC_GRACE_TURNS := 20	# do tej tury włącznie NPC nie zaczynają wojen, misji ani interdyktów (spec 23)
+const NPC_GRACE_TURNS := 20	# do tej tury włącznie NPC nie zaczynają wojen, kaznodziejów ani interdyktów (spec 23)
 
 # Zdarzenia z tury gracza, które pokazuje najbliższe podsumowanie; pozostałe gracz widział od razu (spec 23).
 const PLAYER_TURN_KINDS: Array[String] = ["war_prestige", "alliance_made", "alliance_broken", "council_held",
@@ -54,6 +54,7 @@ func process_turn(state: Node) -> void:
 	_npc_offer_peace(state)
 	_npc_declare_wars(state)
 	_npc_proclaim_interdicts(state)
+	_npc_diplomacy(state)
 	_process_missionaries(state)
 	_process_diplomacy(state)
 	_process_resources(state)
@@ -208,6 +209,27 @@ func _npc_proclaim_interdicts(state: Node) -> void:
 		if target_id != "" and ai.should_interdict():
 			dm.proclaim_interdict(state, religion.id, target_id)
 
+# Działa od pierwszej tury: NPC_GRACE_TURNS dotyczy tylko wrogich działań. Po wojnach i interdyktach, żeby NPC nie
+# szukał przyjaźni z religią, którą właśnie zaatakował, a zaatakowany od razu mógł prosić o patronat.
+func _npc_diplomacy(state: Node) -> void:
+	var ai := _get_ai()
+	var dm := DiplomacyManager.new()
+	for religion: Religion in state.all_religions():
+		if religion.id == state.player_religion_id or religion.defeated_at_turn != -1:
+			continue
+		if ai.should_renounce_suzerainty(state, religion):
+			dm.renounce_suzerainty(state, religion.id)
+		for ally_id: String in ai.hostile_allies(state, religion):
+			if ai.should_break_alliance():
+				dm.break_alliance(state, religion.id, ally_id)
+		if not ai.should_start_diplomacy():
+			continue
+		var action := ai.choose_diplomatic_action(state, religion)
+		match action.get("kind", ""):
+			"": pass
+			"missionaries": dm.send_missionaries(state, religion.id, action["to_id"])
+			_: ProposalManager.new().submit(state, action["kind"], religion.id, action["to_id"], action["axis"])
+
 # Przez NPC_GRACE_TURNS tur NPC niczego nie zaczyna, chyba że gracz zaatakował go pierwszy…
 func _is_held_back(state: Node, religion: Religion) -> bool:
 	return state.current_turn <= NPC_GRACE_TURNS and not state.provoked_by_player.has(religion.id)
```

- [ ] **Step 4:** `TEST` — PASS, 86 / 1308. `test_full_game.gd` bez zmian.
- [ ] **Step 5: losowość.** Zmień chwilowo w `AIManager.gd` obie szanse (`AI_DIPLOMACY_CHANCE`, `AI_BREAK_ALLIANCE_CHANCE`) na `1.0` i uruchom `TEST`: nie przechodzi tylko `test_both_chances_are_20_percent`. Przywróć `0.2` i sprawdź to przez `git diff scripts/engine/AIManager.gd` (pusty). Jeśli padł inny test, zależy od dyplomacji NPC: daj mu AI z wyłączoną inicjatywą, nie osłabiaj asercji.
- [ ] **Step 6:** `git add` trzech plików, commit `feat: NPC prowadzą dyplomację w swojej turze (spec 23)`.

## Chunk 4: okno, pomiar i dokumentacja

### Task 11: prawdziwe okno, pomiar „po”, dokumentacja

**Files:** Modify `docs/superpowers/specs/23-playable-core-design.md`, `CLAUDE.md`

- [ ] **Step 1:** `TEST` 5 razy, jeden po drugim — PASS za każdym razem. Zapisz faktyczną liczbę skryptów i testów.
- [ ] **Step 2: skrypt okna.** Zapisz jako `/tmp/s6b-window.gd`:

```gdscript
extends SceneTree

# Prawdziwe okno, etap 6b. Argument po "--": KATALOG_ZRZUTÓW.
const SLAVS := "slavic_paganism"
const ARABS := "arabian_paganism"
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
	await _start(EAST)
	await _natural_proposal()
	await _forced_proposals()
	await _peace_prestige()
	await _patronage_terms()
	await _panel_texts()
	await _world_news()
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

func _panel() -> Node:
	return shell.get_node("%WorldTab").get_node("%ActionPanel")

func _select(religion_id: String) -> void:
	shell.get_node("%WorldTab").preselect_religion(religion_id)
	await _frames()

func _rel(a: String, b: String) -> RelationState:
	return DiplomacyManager.new().get_or_create_relation(gs, a, b)

# Zamyka wszystko, co wyskoczyło po turze: podsumowanie przyciskiem, okienka wojenne drugą opcją (bez zgody).
func _close_dialogs() -> void:
	for i in 12:
		await _unlock()
		if shell._summary_dialog != null:
			await _click(shell._summary_dialog.get_node("%CloseButton"))
		elif shell._war_dialog != null:
			var options: Array = shell._war_dialog.get_node("%OptionsBox").get_children()
			await _click(options[options.size() - 1])
		else:
			return
	_expect(false, "okienka się zamykają")

# Bez wymuszania stanu: gramy, aż jakiś NPC sam coś zaproponuje.
func _natural_proposal() -> void:
	for i in 40:
		await _click(shell.get_node("%Header").get_node("%EndTurnButton"))
		await _unlock()
		for j in 6:
			if gs.pending_proposals.is_empty() or shell._war_dialog == null or _is_proposal():
				break
			var options: Array = shell._war_dialog.get_node("%OptionsBox").get_children()
			await _click(options[options.size() - 1])
			await _unlock()
		if shell._war_dialog != null and _is_proposal():
			print("tura ", gs.current_turn, ": ", gs.pending_proposals[0])
			print(shell._war_dialog.get_node("%TitleLabel").text, "\n", shell._war_dialog.get_node("%BodyLabel").text)
			await _shot("1-natural-proposal")
			await _answer(0)
			_expect(gs.pending_proposals.is_empty(), "propozycja rozstrzygnięta")
			await _close_dialogs()
			return
		await _close_dialogs()
	_expect(false, "NPC złożył propozycję w 40 turach")

func _is_proposal() -> bool:
	var title: String = shell._war_dialog.get_node("%TitleLabel").text
	return ["Propozycja sojuszu", "Zaproszenie na sobór", "Prośba o patronat"].any(
		func(start: String) -> bool: return title.begins_with(start))

func _answer(index: int) -> void:
	await _unlock()
	await _click(shell._war_dialog.get_node("%OptionsBox").get_child(index))

# STAN WYMUSZONY: Koptowie zagrożeni, ufają Bizancjum, a osie pozwalają na sobór.
func _forced_proposals() -> void:
	var player: Religion = gs.get_player_religion()
	var copts: Religion = gs.get_religion(COPTS)
	gs.active_wars.clear()
	gs.active_coalitions.clear()
	copts.factions.clear()
	copts.axes = {"A": 50.0, "B": 50.0, "C": 50.0, "D": 50.0}
	player.axes["A"] = 70.0
	copts.suzerain_id = ""
	_rel(COPTS, EAST).alliance_active = false
	_rel(COPTS, EAST).council_turn = -1
	_rel(COPTS, EAST).vassalage_ended_turn = -1
	_rel(COPTS, ARABS).military_tension = 75.0
	for row: Array in [["alliance", "", 1], ["council", "A", 0], ["patronage", "", 0]]:
		copts.prestige = 300
		_rel(COPTS, EAST).theological_trust = 60.0
		_rel(COPTS, EAST).military_tension = 0.0
		gs.next_proposal_turn = 0
		gs.proposal_refused_until.clear()
		_expect(ProposalManager.new().submit(gs, row[0], COPTS, EAST, row[1]), "propozycja " + row[0])
		shell.refresh()
		await _unlock()
		_expect(shell._war_dialog != null, "okienko " + row[0])
		if shell._war_dialog == null:
			continue
		print(shell._war_dialog.get_node("%TitleLabel").text, "\n", shell._war_dialog.get_node("%BodyLabel").text)
		await _dialog_in_window(row[0])
		await _shot("2-" + row[0])
		await _answer(row[2])
		await _unlock()
	_expect(not _rel(COPTS, EAST).alliance_active, "odmowa: bez sojuszu")
	_expect(is_equal_approx(player.get_axis("A"), 62.0), "sobór przesunął naszą oś o 8")
	_expect(copts.suzerain_id == EAST, "Koptowie są wasalem gracza")

func _dialog_in_window(what: String) -> void:
	await _in_window(shell._war_dialog.get_node("%BodyLabel"), "treść " + what)
	for button: Button in shell._war_dialog.get_node("%OptionsBox").get_children():
		await _in_window(button, button.text)

# STAN WYMUSZONY: Słowianie okupują Trację i proponują pokój.
func _peace_prestige() -> void:
	var war := War.new()
	war.attacker_id = SLAVS
	war.defender_id = EAST
	war.state = "BATTLING"
	war.battles_won = 1
	war.contested_provinces = ["tracja"] as Array[String]
	gs.active_wars.append(war)
	var offer := PeaceOffer.new()
	offer.war = war
	offer.from_id = SLAVS
	offer.terms = WarManager.new().annexation_terms(war, gs)
	gs.pending_peace_offers.append(offer)
	gs.get_player_religion().prestige = 100
	shell.refresh()
	await _unlock()
	_expect(shell._war_dialog != null, "okienko pokoju")
	if shell._war_dialog == null:
		return
	var text: String = shell._war_dialog.get_node("%BodyLabel").text
	print(text)
	_expect(text.contains("Zmiana prestiżu po pokoju: Ty -15, oni +30."), "prognoza prestiżu")
	await _dialog_in_window("pokój")
	await _shot("3-peace-prestige")
	await _answer(0)
	_expect(gs.get_player_religion().prestige == 85, "prestiż zgodny z prognozą")
	await _unlock()

func _patronage_terms() -> void:
	await _click(shell.get_node("%TabBar").get_node("%WorldButton"))
	await _select(COPTS)
	await _click(_panel().get_node("%ReleaseButton"))
	await _shot("4-release-confirmation")
	var confirm: ConfirmationDialog = _panel().get_node("%ConfirmDialog")
	print(confirm.dialog_text)
	_expect(confirm.dialog_text.contains("możecie wrócić od tury"), "przerwa w patronacie w potwierdzeniu")
	confirm.hide()
	_expect(DiplomacyManager.new().release_vassal(gs, EAST, COPTS), "zwolnienie wasala")
	shell.refresh()
	await _select(COPTS)
	var label: Label = _panel().get_node("%TermsLabel")
	print(label.text)
	_expect(label.text.contains("Po rozstaniu możecie wrócić do patronatu od tury"), "powód przerwy w patronacie")
	await _in_window(label, "warunki")
	await _shot("5-parted")

# STAN WYMUSZONY: Religie Arabskie mają patrona, gracz ma trzy wysłane wymiany, a z Zachodem da się zwołać sobór.
func _panel_texts() -> void:
	var label: Label = _panel().get_node("%TermsLabel")
	var player: Religion = gs.get_player_religion()
	var arabs: Religion = gs.get_religion(ARABS)
	player.suzerain_id = ""
	player.prestige = 300
	arabs.suzerain_id = ISLAM
	gs.active_wars.clear()
	gs.missionary_missions.clear()
	for id: String in [WEST, SLAVS, COPTS]:
		_rel(EAST, id).theological_trust = 60.0
		_rel(EAST, id).military_tension = 0.0
		_expect(DiplomacyManager.new().send_missionaries(gs, EAST, id), "misjonarze: " + id)
	shell.refresh()
	await _select(ARABS)
	print(label.text)
	_expect(label.text.contains("Ty jako wasal: Religia, która sama ma patrona, nie może przyjmować wasali."), "powód: patron ma patrona")
	_expect(label.text.contains("Misjonarze: Twoje misje w toku: 3. Więcej naraz nie wyślesz."), "powód: limit misjonarzy")
	await _in_window(label, "warunki z patronem i limitem")
	await _shot("6-patron-and-limit")
	arabs.suzerain_id = ""

	var west: Religion = gs.get_religion(WEST)
	player.axes = {"A": 70.0, "B": 60.0, "C": 50.0, "D": 50.0}
	west.axes = {"A": 40.0, "B": 62.0, "C": 90.0, "D": 58.0}
	west.factions.clear()
	_rel(EAST, WEST).council_turn = -1
	shell.refresh()
	await _select(WEST)
	await _click(_panel().get_node("%EcuCouncilButton"))
	var picker: Node = _panel()._council_picker
	_expect(picker.is_visible_in_tree(), "wybór osi otwarty")
	for axis: String in ["A", "B", "C", "D"]:
		var button: Button = picker.get_node("%" + axis + "Button")
		print(button.text)
		await _in_window(button, "oś " + axis)
	_expect(picker.get_node("%AButton").text == "Dogmatyzm / Mistycyzm: Ty 70 → 62, druga strona 40 → 48", "prognoza osi A")
	_expect(picker.get_node("%BButton").disabled, "oś B za blisko")
	await _shot("7-council-picker")

# STAN WYMUSZONY: po jednym zdarzeniu każdego rodzaju. Sześć rodzajów z tury gracza przechodzi przez prawdziwy End Turn.
# Bunt i misjonarze NPC powstają tylko w rozliczeniu, więc dochodzą po nim, a podsumowanie otwiera się drugi raz.
func _world_news() -> void:
	var west: String = gs.get_religion(WEST).display_name
	var islam: String = gs.get_religion(ISLAM).display_name
	var world: Array[String] = [
		"Nowy sojusz: %s, %s." % [islam, west],
		"Zerwany sojusz, zrywa: %s, dawny sojusznik: %s." % [islam, west],
		"Sobór ekumeniczny: %s, %s." % [islam, west],
		"Nowy wasal: %s, patron: %s." % [islam, west],
		"Wypowiedziane zwierzchnictwo, dawny wasal: %s, dawny patron: %s." % [islam, west],
		"Zwolniony wasal: %s, dawny patron: %s." % [west, islam],
		"Bunt wasala: %s, dawny patron: %s." % [islam, west]]
	for kind: String in ["alliance_made", "alliance_broken", "council_held", "vassalage_accepted",
			"vassalage_renounced", "vassal_released"]:
		gs.record_event(kind, ISLAM, WEST)
	await _click(shell.get_node("%Header").get_node("%EndTurnButton"))
	await _unlock()
	while shell._war_dialog != null:
		await _answer(shell._war_dialog.get_node("%OptionsBox").get_child_count() - 1)
		await _unlock()
	_expect(shell._summary_dialog != null, "podsumowanie po End Turn")
	if shell._summary_dialog == null:
		return
	for line: String in world.slice(0, 6):
		_expect(shell._summary_dialog.get_node("%WorldLabel").text.contains(line), "po End Turn: " + line)
	await _click(shell._summary_dialog.get_node("%CloseButton"))
	await _unlock()
	gs.record_event("vassal_revolt", ISLAM, WEST)
	gs.record_event("missionaries_sent", WEST, EAST)
	shell._pending_summary = TurnSummary.build(gs)
	shell.refresh()
	await _unlock()
	var dialog: Node = shell._summary_dialog
	_expect(dialog != null, "podsumowanie ze wszystkimi rodzajami")
	if dialog == null:
		return
	var own: Label = dialog.get_node("%OwnLabel")
	var label: Label = dialog.get_node("%WorldLabel")
	print(own.text, "\n--- świat\n", label.text)
	_expect(own.text.contains("Obcy misjonarze zaczynają z Tobą wymianę: %s." % west), "misjonarze NPC u gracza")
	for line: String in world:
		_expect(label.text.contains(line), "wiadomość: " + line)
	await _shot("8-summary-top")
	# Lista bywa wyższa niż obszar przewijania, więc sprawdzamy jej koniec: ostatnia linia musi być osiągalna.
	var scroll: ScrollContainer = dialog.get_node("%Scroll")
	print("obszar=", scroll.size.y, " świat=", label.size.y)
	await _in_window(label, "wiadomości o świecie")
	await _shot("9-summary-bottom")
```

- [ ] **Step 3: okno.** W tle, z wyjściem do pliku, **bez** `--headless`: `godot --path . -s /tmp/s6b-window.gd -- "$PWD/cmux-assets/spec-23-stage-6b"`. Oczekiwane: `okno=[P: (0.0, 0.0), S: (1280.0, 720.0)] piksele=(1280, 720)`, `KONIEC doszedł=true błędy=0`, brak `SCRIPT ERROR` i `WATCHDOG` (błąd skryptu przerywa jedną scenę, a licznik błędów go nie widzi). Liczą się oba rozmiary: projekt skaluje zawartość (`canvas_items` + `expand`) i domyślnie otwiera okno 1600x900, więc samo logiczne 1280x720 nie dowodzi rozmiaru okna. Na ekranie Retina piksele mogą być podwojone; zapisz to w raporcie.

  Pierwsza scena gra prawdziwe tury, aż NPC sam coś zaproponuje. Pozostałe wymuszają stan, co zaznaczają komentarze: trzy propozycje, okienko pokoju, przerwa w patronacie, powody „patron ma patrona” i „limit misjonarzy”, wybór osi soboru, podsumowanie ze wszystkimi rodzajami zdarzeń.

  Obejrzyj wszystkie zrzuty. Sprawdź: teksty po polsku i nieucięte, brak ID w rodzaju `western_christianity`, treść soboru i patronatu się zawija, przyciski `Przyjmij` / `Odmów` są w oknie. Podsumowanie ma dwa zrzuty, bo lista jest wyższa niż jej obszar (300 px): `8-summary-top` pokazuje górę, `9-summary-bottom` listę „Na świecie” po przewinięciu; razem mają pokazać wszystkie siedem wiadomości. Błąd wyglądu naprawiaj osobnym cyklem test → poprawka → commit. Zrzutów nie commituj.
- [ ] **Step 4: pomiar „po”.** Polecenie z Tasku 0, Step 5, z `/tmp/s6b-after` zamiast `/tmp/s6b-before` (w obu miejscach). Potem drugi raz z `/tmp/s6b-accept` i słowem `accept` po `$r`. **Tylko raport, bez strojenia.** Prototyp dał (70 partii, 10 ziaren na religię):

| | Przed | Po, gracz bierny | Po, gracz przyjmuje propozycje |
|---|---|---|---|
| najwcześniejszy koniec | tura 48 | tura 48 | tura 48 |
| mediana / najpóźniejszy koniec | 58,5 / 123 | 61,5 / 181 | 63 / 181 |
| Ziemia Świętych Gajów (Słowianie) | 44 | 40 | 38 |
| odrodzenie Zoroastryzmu | 21 | 21 | 23 |
| Ziemia Święta (Bizancjum / Koptowie) | 2 / 3 | 5 / 3 | 5 / 3 |
| inne | – | 1 (dominacja Bizancjum) | 1 (hegemonia prestiżu Zachodu) |
| sojusze na partię | 0 | 3,9 | 5,5 |
| sobory na partię | 0 | 1,1 | 2,0 |
| wymiany misjonarzy na partię | 0 | 14,6 | 10,2 |
| patronaty na partię (najwięcej w jednej) | 0 | 1,4 (13) | 1,5 (13) |
| wypowiedziane patronaty / bunty | 0 / 0 | 0,9 / 0 | 0,9 / 0 |
| zerwane sojusze / porażki przez wasalstwo | 0 / 0 | 0 / 0 | 0 / 0 |
| propozycje dla gracza: sojusz / sobór / patronat | – | 2,5 / 0,7 / 0,2 | 1,4 / 0,8 / 0,2 |
| wojny na partię (rozpoczęte / zakończone) | 4,0 / 3,1 | 5,2 / 4,4 | 5,3 / 4,4 |
| interdykty / koalicje na partię | 5,9 / 0,1 | 7,2 / 0 | 7,1 / 0 |
| średni prestiż NPC na końcu | 338 | 317 | 313 |
| linie o świecie w podsumowaniach na partię | 9,8 | 18,1 | 18,1 |
| tury z samymi wiadomościami o świecie / wszystkie | 7,9 / 61,5 | 12,3 / 67,1 | 12,8 / 67,5 |

  Udział w sojuszach, soborach, wymianach i patronatach na partię (gracz bierny): Koptowie 11,1, Zachód 8,7, islam 7,5, Bizancjum 6,7, Słowianie 4,0, Religie Arabskie 4,0, **Zoroastryzm 0**.

  Bierny gracz w tym pomiarze nie odpowiada na propozycje; wygasają. Odpowiedz: czy któraś partia kończy się przed turą 40 (jeśli tak, zgłoś to na początku raportu i nie zamykaj etapu); czy wyniki zgadzają się z tabelą, a jeśli nie, co je zmieniło.
- [ ] **Step 5: spec.**
  - W „6a: misjonarze” zmień nawias na „(od etapu 6b liczą się tylko wymiany wysłane)”.
  - W „Etap 5b”, „Rozstrzygnięcia z wdrożenia”, punkt „Do strojenia w etapie 9”, zastąp dwa ostatnie podpunkty (o przyjmowaniu i zwalnianiu wasala oraz o wypowiedzeniu zwierzchnictwa):

  > - przyjmowanie i zwalnianie wasala daje za darmo +20 prestiżu patrona i +20 ekonomii, od etapu 6b najwyżej raz na 10 tur na parę (`VASSALAGE_REPEAT_TURNS`, liczone od rozstania), o ile bramka `suzerainty_block_reason` pozwala;
  > - wypowiedzenie zwierzchnictwa zeruje licznik porażki za 10 prestiżu i +30 napięcia. Od etapu 6b do tego samego patrona można wrócić dopiero po 10 turach, ale do innego od razu.

  - W „Znane ograniczenie” dopisz: „Zmierzone w 6b: w 70 partiach Zoroastryzm nie miał ani jednego sojuszu, soboru, wymiany misjonarzy ani patronatu.” (z faktycznym wynikiem).
  - W „Lista mechanik do decyzji” w kolumnie „Stan” wierszy 8, 9 i 13 dopisz „(załatwione w etapie 6)”.
  - W sekcji „Etap 5b”, przy regule odnawiania premii za zwierzchnictwo, dopisz: „Od etapu 6b zastępuje ją 10 tur przerwy w patronacie.”
  - W „6a: rozstrzygnięcia z wdrożenia” zmień `DiplomacyManager._find_relation` na `DiplomacyManager.find_relation`.
  - Po podsekcjach 6b dodaj `### 6b: pomiar po wdrożeniu` (tabela i udział religii z faktycznymi wynikami) i `### 6b: rozstrzygnięcia z wdrożenia` (punkty 1–4 z tego planu z decyzją użytkownika, punkty 9 i 11–22 oraz odstępstwa).
  - W „Strojenie balansu na końcu” dopisz:

  > - **Zoroastryzm nie prowadzi dyplomacji** (0 umów w 70 partiach): zaufanie dochodzi najwyżej do 20, a najniższy próg wynosi ponad 30.
  > - **NPC nie zrywają sojuszy:** ani razu w 70 partiach, więc ta reguła jest na razie martwa. Koalicje, dotąd rzadkie (7 w 70 partiach), zniknęły.
  > - **Wasal NPC odchodzi po około 15 turach.** W 70 partiach (gracz przyjmuje propozycje) z 64 zakończonych patronatów 60 trwało 15–16 tur, a 4 trwały 2–3 tury. Z tych 60 wasali 59 było nadal zagrożonych, więc przyczyną jest reguła „5 tur przed porażką”, a nie próg napięcia 70. Dłużej trwały tylko patronaty nad wasalami, którzy już przegrali. Wasal krąży między patronami (do 13 patronatów w jednej partii), a każdy nowy patron dostaje pełną premię.
  > - **Zwycięstwa liczone wasalami:** Pentarchia wymaga 3 wasali naraz, a Reformacja 4, i to niepokonanych. Skoro wasal NPC zostaje najwyżej około 16 tur, wszystkich trzeba zebrać w tym czasie. W pomiarze żaden patron nie miał naraz więcej niż jednego. Możliwości: późniejszy próg wypowiedzenia, brak licznika porażki u wasala NPC albo niższe wymagania obu zwycięstw.

  - W „Plany” dopisz „dla 6b: `docs/superpowers/plans/23-playable-core-stage-6b.md`.”
- [ ] **Step 6: `CLAUDE.md`.**
  - Liczbę w `# Full suite (currently … tests)` zmień na faktyczną.
  - Do listy klas `Manager` dopisz `ProposalManager`.
  - W opisie `process_turn`: do czyszczonych pól dopisz `pending_proposals`; „(świeże `war_prestige` zostają)” zmień na „(świeże zdarzenia z `PLAYER_TURN_KINDS` zostają)”; „NPC interdicts → missionaries” zmień na „NPC interdicts → NPC diplomacy → missionaries”.
  - W akapicie „Etap 5a” zmień „NPC nie zaczynają wojen, misji ani interdyktów” na „NPC nie zaczynają wojen, kaznodziejów ani interdyktów”: misje dyplomatyczne działają od pierwszej tury.
  - W akapicie „Etap 5b” usuń zdanie o premii za przyjęcie zwierzchnictwa odnawianej po `SUZERAINTY_BONUS_RENEWAL_TURNS` turach (stałej i obu funkcji `*_wait` już nie ma).
  - W akapicie „Etap 6a” zdanie o zdarzeniach `war_prestige` przechodzących przez czyszczenie zakończ słowami „a od etapu 6b wszystkie rodzaje z `TurnManager.PLAYER_TURN_KINDS`”.
  - Na końcu akapitu „Spec 23” dopisz:

  > Etap 6b: `TurnManager._npc_diplomacy` działa od pierwszej tury. NPC najpierw wychodzi ze szkodliwych więzi (`AIManager.should_renounce_suzerainty`, `hostile_allies`), potem z szansą `AI_DIPLOMACY_CHANCE` wykonuje jedną akcję z `AIManager.choose_diplomatic_action` (patronat → sojusz → sobór → misjonarze). `AIManager` tylko wybiera; zakaz sprawdza bramka `*_block_reason`. Bramki zakładają relację pary, więc przegląd partnerów pyta najpierw `DiplomacyManager.find_relation`. Oś soboru NPC wybiera `choose_council_axis`, nigdy wbrew frakcjom zwołującego. Umowy wymagające zgody idą przez `ProposalManager.submit`: między NPC od razu, do gracza przez `GameState.pending_proposals` i okienko; najwyżej jedna na `INTERVAL_TURNS` tur, po odmowie ta sama religia po dwukrotności. Wygaśnięcie to nie odmowa. Każdy koniec patronatu musi przejść przez `DiplomacyManager.end_vassalage` (przerwa `VASSALAGE_REPEAT_TURNS` tur dla pary). Religia z patronem nie przyjmuje wasali. Limit misjonarzy liczy wymiany według `MissionaryMission.initiator_id`. Wasali do zwycięstwa liczy `VictoryManager._vassal_count` (bez pokonanych). Zdarzenie z tury gracza, które ma trafić do podsumowania, wymaga wpisu w `PLAYER_TURN_KINDS`, a między NPC także w `TurnSummary.WORLD_KINDS`. Test z całymi turami, który bada więzi albo zaufanie, wyłącza inicjatywę NPC przez `set_ai_override` (wzór: `NoDiplomacyAI` w `test_diplomacy_manager.gd`).
- [ ] **Step 7:** `TEST` — PASS, liczba jak w Stepie 1. `git add CLAUDE.md docs/superpowers/specs/23-playable-core-design.md`, commit `docs: etap 6b w specu i CLAUDE.md (spec 23)`.
- [ ] **Step 8:** Zgłoś użytkownikowi ścieżki zrzutów, liczbę testów, wyniki pomiaru, odstępstwa od planu i pytania 1–4 z sekcji „Do decyzji użytkownika”, jeśli są nadal otwarte.
