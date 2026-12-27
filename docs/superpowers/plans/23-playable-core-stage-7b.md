# Etap 7b: wsparcie sojuszników i koalicje — plan wdrożenia

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Sojusznicy zaatakowanego i członkowie koalicji dokładają siłę w cudzej wojnie, koalicje zwołuje się świadomie przeciw napastnikom, a gracz i NPC widzą przed wojną tę samą szansę, razem ze wsparciem.

**Architecture:** `War` zapisuje, kto wspiera którą stronę, a `WarManager.win_chance` dolicza ich siłę, więc UI, gracz i NPC mają jedną szansę. Nowy `SupportManager` odpowiada za wezwania, siłę, zmęczenie i koniec wsparcia, a nowy `CoalitionManager` za powód, zwołanie, skład i rozpad koalicji. NPC odpowiadają od razu i bez losowania; gracz odpowiada w okienku po turze (`GameState.pending_support_calls`, `pending_coalition_invites`). `SupportManager.forecast` tworzy tymczasową `War` do oceny przed wypowiedzeniem. Automatyczne koalicje i wskaźnik zagrożenia znikają.

**Tech Stack:** Godot 4.8, GDScript 2.0, GUT.

**Spec:** `docs/superpowers/specs/23-playable-core-design.md`, „Etap 7”, podsekcje „Uwagi z recenzji 7a do planu 7b”, „7b” oraz „Testy i sprawdzenie”.

## Decyzje użytkownika (przyjęte 2026-12-27)

Projekt nie rozstrzygał poniższych punktów. Użytkownik przyjął wszystkie rekomendacje; tak działają plan i prototyp. Najważniejsze są 1–8. Ta sama treść trafia do specu w Tasku 13, ale z inną numeracją.

1. **NPC atakują rzadziej.** Projekt każe NPC zrezygnować z wojny, gdy szansa w najlepszym ataku jest poniżej 35%. Plan stosuje ten próg do każdej wojny NPC, także gdy obrońcy nikt nie wspiera, a szansę liczy po zapłacie za casus belli. Skutek w 70 partiach, ten sam kod z progiem i bez: 4,6 wojny na partię zamiast 4,9, uderzeń napastnika 11,7 zamiast 15,4, a obrońcy anektują 29 prowincji zamiast 65. Najkrótsza partia w obu wariantach trwa 48 tur. **Rekomendacja:** zostawić, NPC przestaje wszczynać wojny bez szans. Alternatywa: próg tylko wtedy, gdy ktoś wspiera obrońcę.
2. **„Wyczerpany wojną” oznacza przy wezwaniach zmęczenie co najmniej 60, a nie 81.** Przy 60 wsparcie i tak się kończy, więc zgoda przy 70 nic by nie dała. Skutek: zmęczony sojusznik odmawia, a to zrywa sojusz (−10 prestiżu, +20 napięcia). Zmęczony gracz ma w okienku tylko `Odmów` i też traci sojusz, a do koalicji nikt go nie zaprasza. **Rekomendacja:** 60. Alternatywa: zmęczony odmawia bez kary, ale to zmiana reguły „odmowa zrywa sojusz”.
3. **Zmęczony może zwołać koalicję tylko przeciw religii, z którą sam toczy wojnę.** Inaczej płaciłby 20 prestiżu za koalicję, z której zaraz by wyleciał. Reguła jest wspólna dla gracza i NPC. Skutek: zwołujący wychodzi z własnej koalicji 15 razy w 70 partiach zamiast 29 w poprzedniej wersji prototypu, a pozostałe przypadki to zwykle ci, którzy zmęczyli się dopiero później. **Rekomendacja:** przyjąć. Zmęczony, który walczy z celem, nadal nie może dołączyć do cudzej koalicji.
4. **Zmęczony członek koalicji, który odmówi, wylatuje z niej z karą −10 prestiżu.** Tak wynika z projektu („odmowa oznacza wyjście z koalicji”). Wyjątek: kto sam walczy z celem, nie jest wzywany do wojen innych członków, więc nie płaci i zostaje, chyba że jest też sojusznikiem zaatakowanego; wtedy odmawia jako sojusznik i płaci tylko za sojusz. **Rekomendacja:** przyjąć. Alternatywa: zmęczonego członka nikt nie wzywa i zostaje on w koalicji bez kary.
5. **Zmęczenie sumuje się po wspieranych wojnach:** +1 na turę za każdą, także obok +3 za własną. Członek walczący z celem wspiera też wojny innych członków. Skutek: kto walczy i pomaga w dwóch wojnach, traci siły w tempie 5 na turę. **Rekomendacja:** przyjąć, pomoc ma kosztować. Alternatywa: walczący z celem nie wspiera innych.
6. **Odmowa kończy pomoc także w innych wojnach tego sojusznika,** bo znika sojusz, z którego wynikała. Pozostałe jego wezwania też znikają, a kara jest jedna. Okienko wymienia te wojny. **Rekomendacja:** przyjąć.
7. **Premia za sojusznika w świętej wojnie znika** (decyzja 12 z 7a). Dostawał ją tylko napastnik, a projekt 7b mówi, że napastnikowi sojusz nie pomaga; obrońcy pomaga już zwykłe wsparcie. Skutek: ta sama pomoc nie liczy się dwa razy, a święta wojna nie ma osobnej premii. **Rekomendacja:** usunąć. Alternatywa: zostawić ją obok wsparcia.
8. **Koalicja rozpada się po 5 turach bez powodu także wtedy, gdy jej członek nadal walczy z celem.** To dosłowne czytanie projektu. Skutek: kto sam napadł na cel, traci pomoc w środku wojny, gdy minie potępienie celu. **Rekomendacja:** zostawić i ocenić w etapie 9. Alternatywa: trwająca wojna członka z celem wstrzymuje licznik.
9. **Do istniejącej koalicji nie można dołączyć z własnej inicjatywy.** Gracz, który nie dostał zaproszenia albo odmówił, widzi tylko, że koalicja działa. **Rekomendacja:** zostawić, projekt zna tylko zaproszenie przy zwołaniu. Alternatywa: przycisk `Dołącz` na tych samych warunkach.
10. **Dołączenie do koalicji to zgoda na jej trwające wojny.** Gracz, który dołącza, od razu wspiera członka walczącego z celem; okienko wymienia, komu pomoże i kto pomoże jemu. **Rekomendacja:** przyjąć. Alternatywa: osobne wezwanie do każdej trwającej wojny.
11. **Sprzeczne role.** **Rekomendacja:** przyjąć całość.
   - NPC związany z obiema stronami (sojusz, patronat, wasalstwo) odmawia i traci sojusz z zaatakowanym; tak każe projekt. Gracz w tej sytuacji sam wybiera.
   - Kto wspiera czyjegoś wroga albo należy do koalicji przeciw niemu, nie zawrze z nim sojuszu ani patronatu. Przycisk pokazuje powód.
   - Do koalicji nie zaprasza się także religii, która walczy z jej członkiem, pomaga jego wrogowi (albo on jej wrogowi), należy do koalicji przeciw niemu albo jest z celem w innej wspólnej koalicji.
   - Wzywa się tylko sojuszników. Patrona i wasala bez sojuszu nikt nie wzywa.
   - Kto wezwany naraz jako sojusznik i członek koalicji odmówi, płaci obie kary (−20 prestiżu razem).
12. **Szczegóły siły i czasu.** Wspierający dokłada 30% własnej siły bez premii terenu. Limit „najwyżej podwaja” liczy się od siły wspieranej strony razem z jej terenem. Kto wycofał się przy zmęczeniu 60, w tej wojnie już nie wraca. Wspierający nie odpoczywa (zwykle zmęczenie spada o 1 na turę). +10 napięcia z przeciwnikiem jest raz na wojnę, także gdy ktoś wróci do niej w innej roli. Aneksja jest powodem koalicji przez 20 tur, licząc turę aneksji. **Rekomendacja:** przyjąć.
13. **Odpowiedzi gracza.** Okienka po turze idą po kolei: klęska, pokój, wezwanie, potępienie, zaproszenie do koalicji, propozycja. `Zakończ turę` jest wtedy zablokowane, więc wezwania nie da się pominąć. Bez okna gry brak odpowiedzi na wezwanie to odmowa, a na zaproszenie nie. O koalicję przeciw tej samej religii gracz jest pytany najwyżej raz na 10 tur. Gdy zgodzić się może tylko gracz, zwołujący płaci dopiero po jego zgodzie. **Rekomendacja:** przyjąć.
14. **Gracz może skończyć pomoc przed czasem tylko przez zerwanie sojuszu albo wyjście z koalicji,** oba z karą. Projekt nie przewiduje innego wyjścia. **Rekomendacja:** zostawić.
15. **Pokonana religia.** Traci także wsparcie, które sama dostawała. Z koalicji odpada bez kary, a koalicja przeciw niej rozpada się od razu. **Pokonany obrońca nadal dostaje prestiż za obronę,** tak jak dziś: projekt odbiera mu tylko ziemię. **Rekomendacja:** przyjąć. Alternatywa: pokonany nie dostaje też prestiżu.
16. **Koalicje NPC przeciw NPC działają od pierwszej tury;** ochrona przez 20 tur dotyczy tylko gracza. Zwołanie koalicji przez gracza nie jest prowokacją. Koszt to zawsze 20 prestiżu, bez zniżki za Hierarchię i bez dopłaty za brak kontaktu. **Rekomendacja:** przyjąć.
17. **Prognoza NPC zakłada, że gracz-sojusznik pomoże,** jeśli nie jest zmęczony. NPC może więc zrezygnować z wojny, w której gracz by odmówił. **Rekomendacja:** przyjąć.
18. **Podsumowania tury są dłuższe:** 30 linii „Na świecie” na partię zamiast 17. Wezwania między NPC widać jako ich wynik (pomoc albo odmowa), bez osobnej linii o samym wezwaniu. **Rekomendacja:** zostawić. Alternatywa: pokazywać wsparcia między NPC tylko w wojnach sąsiadów gracza.

## Zasady

- Identyfikatory po angielsku, teksty UI, komentarze i commity po polsku z pełnymi znakami. Wcięcia tabulatorami. Węzły przez `%Name`. Sygnały przez `emit_signal("nazwa")`.
- Bloki `diff` są względem stanu po poprzednim zadaniu i pochodzą wprost z gita. Zapisz blok do pliku i nałóż przez `git apply PLIK` albo wprowadź ręcznie. Nowe pliki, także `.uid`, też są w blokach `diff`.
- Po dodaniu pliku `.gd` uruchom `godot --headless --path . --import` i commituj też jego `.uid`.
- Plik testów, który się nie parsuje, GUT po cichu pomija. Zawsze porównuj liczbę skryptów i testów.
- **Szansa jest jedna:** `WarManager.win_chance`. Nie licz jej osobno w UI ani w AI.
- **Zgody NPC nie losują** (`accepts_support_call`, `accepts_coalition`), bo UI pokazuje je z góry, a prognoza nie może zużyć losowań.
- **`SupportManager.WEARINESS_LIMIT` (60) to nie `WarManager.is_exhausted` (81).**
- **`forecast` tworzy tymczasową `War`.** Nigdy nie dodawaj jej do `active_wars`. Wywołuj osobno dla każdego casus belli: `War.unpaid_prestige` odejmuje od siły napastnika koszt, którego jeszcze nie zapłacił. W prawdziwej wojnie to pole zostaje zerem.
- Sprawdzanie nowych bramek nie może tworzyć relacji: używaj `find_relation`, nie `get_or_create_relation`. Stare `treaty_block_reason` i `suzerainty_block_reason` nadal je tworzą; zostaw je.
- **Terminy są wyłączne:** `current_turn < początek + N`, jak `condemned_until`.
- **Po okienku potwierdzenia `ActionPanel` przez 400 ms nie przyjmuje kliknięć.** Test, który potem od razu klika, wywołuje `InputGuard.expire(panel)`.
- Trójargumentowe `x if … else …` na literałach tablic daje tablicę bez typu; do `Array[String]` przypisuj przez `.assign(...)`.
- **Szybka komenda testów (`TEST`)** jest w Tasku 0. Nigdy dwóch przebiegów naraz: logi są wspólne. Pojedynczy plik: `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gtest=res://tests/engine/PLIK.gd -gexit`.
- **Liczby są ZMIERZONE** na prototypie, pełnym zestawem po każdym zadaniu:

| Po zadaniu | Skrypty | Testy |
|---|---|---|
| start (`6281326`) | 88 | 1360 |
| 1 | 89 | 1365 (+5) |
| 2 | 89 | 1331 (+4, −38) |
| 3 | 90 | 1345 (+14) |
| 4 | 91 | 1359 (+14) |
| 5 | 91 | 1364 (+5) |
| 6 | 92 | 1380 (+16) |
| 7 | 93 | 1395 (+15) |
| 8 | 94 | 1403 (+8) |
| 9 | 94 | 1413 (+10) |
| 10 | 94 | 1420 (+7) |
| 11 | 94 | 1426 (+6) |

- `tests/engine/test_full_game.gd` i `tests/engine/test_war_reachability.gd` mają przechodzić **bez zmian**. Jeśli któryś nie przechodzi albo bierna partia kończy się przed turą 40, zatrzymaj się i zgłoś; nie zmieniaj testów ani progów.
- Nigdy `git add -A`; pliki dodawaj po nazwie. `cmux-assets/` zostaje poza repo. Bez push.
- Każdy commit kończy się, po pustej linii, linią `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`.
- Poza zakresem: cechy religii (8), zapowiedzi i strojenie (9).

### Co sprawdził prototyp, a czego nie

Sprawdzone na kopii repo:
- bloki `diff` wyjęte z tego pliku nakładają się po kolei na czystą kopię `6281326`, a pełny zestaw jest zielony po każdym zadaniu, z liczbami z tabeli;
- testy każdego zadania na kodzie sprzed niego: nie przechodzą dokładnie te, które podają kroki „FAIL”;
- 25 mutacji silnika i 6 mutacji UI, w tym: sojusznik pomaga wszędzie, brak limitu 100%, wsparcie po zerwaniu sojuszu, wojnie i klęsce, prognoza zostająca w stanie albo bez kosztu wojny, usunięty próg napięcia 70, losowanie 20% i próg 35%, zmęczony zwołujący, granica 20 tur od aneksji w obie strony, brak blokady po `OK`; testy wykrywają każdą;
- 70 biernych partii przed i po oraz 70 z graczem, który przyjmuje wszystko: najkrótsza w każdym pomiarze trwa 48 tur (wyniki w Tasku 13);
- trudność podboju przed i po: prawie bez zmian (Task 13);
- losowy gracz klikający prawdziwe przyciski: 105 partii (15 ziaren na religię), 4852 tury, 303 wojny gracza, 20 wezwań (12 przyjętych), 74 zaproszenia (42 przyjęte), 8 zwołanych koalicji i 10 wyjść; żaden z 1,2 mln warunków spójności nie zawiódł. Skrypt sztucznie podnosił zmęczenie i wymuszał schizmy, żeby częściej trafiać na rzadkie stany, i zerował blokadę podwójnego kliknięcia;
- skrypt okna z Tasku 12 w prawdziwym oknie 1280x720: 0 błędów, wszystkie trzynaście zrzutów obejrzane. Okienka potwierdzenia są tam klikane prawdziwą myszą, dwa razy pod rząd;
- podwójne kliknięcie w `OK` zakładki Świat: przy `Zwołaj koalicję` `OK` leży nad `Wasal: patron`. W sprawdzonych sytuacjach ten przycisk był wtedy nieaktywny, więc bez blokady druga akcja nie ruszyła. Blokada zostaje, bo położenie zależy od długości tekstu, a część przycisków działa bez potwierdzenia.

Niesprawdzone:
- partia rozegrana przez człowieka od początku do końca: losowy gracz klika bez planu, a skrypt okna wymusza sytuacje;
- odrzucone alternatywy z „Decyzje użytkownika” (zmierzono tylko wariant bez progu 35% z punktu 1);
- liczba religii w grze inna niż siedem i rozdzielczość inna niż 1280x720;
- komputer inny niż ten, na którym powstał prototyp.

### Poprawki z recenzji planu (po Tasku 11, przed oknem z Tasku 12)

Plan zatwierdziło dwóch recenzentów. Te drobne uwagi nie są w blokach `diff`, bo nie sprawdził ich prototyp. Wykonaj je jako jedno zadanie TDD z osobnym commitem `fix: uwagi z recenzji planu 7b (spec 23)` i zwykłymi recenzjami; liczba testów wzrośnie ponad 1426, zapisz nową i użyj jej w Tasku 13.

- [ ] Potwierdzenie `Zerwij sojusz` (`ActionPanel._request_confirm`) wymienia wojny, w których skończy się pomoc gracza dla tego sojusznika: `SupportManager.lost_support(state, player_id, target_id, "")`, tak jak w okienku wezwania. Test: linia jest, gdy gracz mu pomaga, i nie ma jej, gdy nie pomaga albo pomaga dalej jako członek koalicji.
- [ ] Okienko wezwania: „wzrośnie najwyżej o 10” zamiast „wzrośnie o 10” (limit napięcia 100, wzrost raz na wojnę). Popraw też asercję testu z Tasku 5.
- [ ] Testy blokady po `OK` dla `_invoke_vassal_patron`, `_on_council_axis_chosen` i `_on_picker_executed`: akcja musi być dozwolona przez silnik, żeby test padał po zamianie `_is_blocked()` na `_is_closed()`.
- [ ] `tests/engine/test_coalition_support.gd`: komentarz „Kto działa przeciw religii, nie może zostać jej sojusznikiem…” przenieś nad `test_opponents_make_no_bonds`.
- [ ] Task 12: dodaj zrzuty stanów, których nikt nie widział w oknie: „Odmowa zakończy też…”, zaproszenie w trakcie wojny gracza z celem, powód `tired`, osobna szansa dla kilku casus belli. Teksty muszą mieścić się w 1280x720.

## Mapa plików

| Plik | Zmiana | Zadanie |
|---|---|---|
| `scripts/engine/SupportManager.gd` (nowy) | siła, zmęczenie, wezwania, koniec wsparcia, prognoza | 3, 4, 5, 7, 8, 9 |
| `scripts/engine/CoalitionManager.gd` (nowy) | powód, bramka, zwołanie, wyjście, rozpad, zaproszenie gracza | 6, 7, 9 |
| `scripts/engine/WarManager.gd` | `claimable_provinces`; wsparcie w `win_chance`; wezwanie w `declare_war`; koniec w `_end_war`; koszt wojny w prognozie | 1, 2, 3, 4, 6, 8 |
| `scripts/engine/War.gd` | `ally_supporters`, `coalition_supporters`, `withdrawn`, `tension_raised`; `unpaid_prestige` | 3, 8 |
| `scripts/engine/Coalition.gd`, `Religion.gd` | `convener_id`, `turns_without_reason`; `offensive_annexation_turn` | 6 |
| `scripts/engine/GameState.gd` | `third_id` w zdarzeniach; `pending_support_calls`, `pending_coalition_invites`, `coalition_invite_after` | 3, 4, 9 |
| `scripts/engine/DiplomacyManager.gd` | bez automatycznych koalicji; kod `opposed`; koniec wsparcia przy zerwaniu sojuszu; `has_bond` nie tworzy relacji | 2, 3, 6, 7 |
| `scripts/engine/AIManager.gd` | pokój pokonanego, zgody, próg 35%, cel koalicji | 1, 4, 6, 8 |
| `scripts/engine/TurnManager.gd`, `VictoryManager.gd` | kolejność tury, zmęczenie wspierających, klęska | 2, 3, 4, 6, 8, 9 |
| `scripts/ui/dialogs/WarDecisionDialog.gd`, `MainShell.gd` | okienka wezwania i zaproszenia | 5, 7, 9 |
| `scripts/ui/TurnSummary.gd` | teksty zdarzeń, także gdy gracz jest trzecią stroną | 3, 4, 6, 9 |
| `scripts/ui/DiplomacyTexts.gd` | powody, zgody, skutki wyjścia, pomoc sojusznika, prognoza wojny | 5, 7, 9, 10, 11 |
| `scripts/ui/world/ActionPanel.gd` i `.tscn` | `Zwołaj koalicję`, `Wystąp z koalicji`, blokada podwójnego kliknięcia, prognoza przy Rewanżu | 10, 11 |
| `scripts/ui/map/CBPicker.gd` i `.tscn`, `ProvinceActions.gd` | prognoza przed wypowiedzeniem wojny | 11 |
| `scripts/ui/world/ConflictSection.gd` | kto wspiera którą stronę; cudze wojny wspierane przez gracza | 11 |

## Stan silnika, na którym opiera się plan (sprawdzony w kodzie)

- Każda droga wypowiedzenia wojny (mapa, Rewanż, NPC, święta wojna) kończy się w `WarManager.declare_war`, a każda droga zakończenia w `WarManager._end_war`. Tam podpięte są wezwanie i koniec wsparcia.
- Sojusz kończy się tylko w `DiplomacyManager.break_alliance`, a klęska religii jest zapisywana tylko w `VictoryManager.check`.
- NPC wypowiadają wojny po bitwach tej samej tury, a mobilizacja trwa 2 tury. Gracz odpowiada na wezwanie po rozliczeniu, więc zawsze przed pierwszym uderzeniem. Pilnuje tego test `test_the_player_answers_before_the_first_strike`.
- `process_turn` najpierw rozstrzyga wezwania bez odpowiedzi, dopiero potem czyści zdarzenia. Odpowiedzi z tury gracza zostają w podsumowaniu dzięki `PLAYER_TURN_KINDS`.
- Jedno wezwanie to jeden słownik z rolami `as_ally` i `as_member`. Gdy zniknie jedna rola, wezwanie zostaje z drugą; gdy zniknie wojna, obie role albo któraś ze stron przegra, wezwanie znika bez kary. Po końcu gry okienek nie ma.
- `ReligionLoader.with_provinces` usuwa religie bez prowincji, więc w testach nie ma np. manicheizmu. Brak kontaktu testuje się Chrześcijaństwem Zachodnim w wojnie Zoroastryzmu z islamem.

### Istniejące testy do zmiany

Nowa treść jest w blokach podanego zadania.

| Test | Dlaczego | Zadanie |
|---|---|---|
| `test_peace_offers.gd::test_defeated_player_as_attacker_proposes_annexation_automatically` | pokonany nie żąda ziemi; teraz `test_defeated_player_demands_no_land` | 1 |
| `test_diplomacy_manager.gd`: 29 testów wskaźnika zagrożenia, automatycznych koalicji i automatycznego dołączania | te reguły znikają; z testu soboru, misjonarzy i koalicji zostaje część bez koalicji | 2 |
| `test_war_manager.gd`: 7 testów premii za sojusznika w świętej wojnie | premia znika; zastępuje je `test_an_ally_in_a_parallel_holy_war_gives_the_attacker_nothing` | 2 |
| `test_turn_manager.gd::test_turn_evaluates_coalitions` | teraz `test_no_coalition_forms_by_itself` | 2 |
| `test_interdicts.gd::test_condemnation_raises_the_threat_for_ten_turns_without_stacking` | wskaźnika nie ma; test bada sam czas potępienia | 2 |
| `test_ai_manager.gd`, `test_defeat_theology.gd`, `test_turn_manager.gd`, `test_war_declaration.gd`: przygotowanie sił | NPC w tych testach miał szansę poniżej 35% i nie wypowiedziałby wojny. Test, który oczekuje wojny, przestałby przechodzić, a test, który oczekuje jej braku (sześć w `test_ai_manager.gd`), przechodziłby z niewłaściwego powodu. Po zmianie usunięcie progu napięcia 70 albo losowania 20% znowu wywraca test | 8 |
| `test_action_panel.gd`: 3 testy, które klikają zaraz po okienku potwierdzenia | blokada podwójnego kliknięcia; testy ją zdejmują przez `InputGuard.expire` | 10 |
| `test_province_war_actions.gd`: punkt kliknięcia w teście dwukliku na casus belli | prognoza przesuwa listę, więc pod poprzednim punktem leży opis, a nie przycisk; test nadal sam sprawdza, że pod kursorem jest przycisk | 11 |

## Chunk 1: punkt odniesienia i porządki

### Task 0: testy i pomiar „przed” (bez commitu)

- [ ] **Step 1:** Upewnij się, że jesteś na gałęzi `spec-23-stage-7b`, a `git status --short` pokazuje najwyżej `cmux-assets/` i ten plan.
- [ ] **Step 2: `TEST`.** Raz: `mkdir -p /tmp/s7b-gut`. Potem, dosłownie, jako jedno polecenie z katalogu repo (limit czasu 600000 ms):

```
rm -f /tmp/s7b-gut/*.log; find tests/ui -name 'test_*.gd' | sort | sed 's|^|res://|' > /tmp/s7b-gut/ui.txt; g() { godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gexit "$1" > /tmp/s7b-gut/$2.log 2>&1; echo "$2 exit $?"; }; (g -gdir=res://tests/engine engine & g "-gtest=$(awk 'NR%5==0' /tmp/s7b-gut/ui.txt | paste -sd, -)" ui0 & g "-gtest=$(awk 'NR%5==1' /tmp/s7b-gut/ui.txt | paste -sd, -)" ui1 & g "-gtest=$(awk 'NR%5==2' /tmp/s7b-gut/ui.txt | paste -sd, -)" ui2 & g "-gtest=$(awk 'NR%5==3' /tmp/s7b-gut/ui.txt | paste -sd, -)" ui3 & g "-gtest=$(awk 'NR%5==4' /tmp/s7b-gut/ui.txt | paste -sd, -)" ui4 & wait); grep -hE 'Failing Tests|\[Failed\]|SCRIPT ERROR|Parse Error' /tmp/s7b-gut/*.log; cat /tmp/s7b-gut/*.log | awk '/^Scripts/{s+=$2} /^Tests/{t+=$2} /^Passing Tests/{p+=$3} END{print "SUMA skrypty",s,"testy",t,"przechodzi",p}'
```

  Gdy katalog logów jest pusty, zsh wypisze na początku `no matches found`; to nieszkodliwe. Natywny Bash bywa przerywany po 120 s; wtedy użyj `ctx_shell` z `timeout_ms`.

  PASS = sześć razy `exit 0`, brak linii o błędach, `przechodzi` równe `testy`, liczby jak w tabeli. Oczekiwane teraz: 88 / 1360.
- [ ] **Step 3: skrypt pomiaru.** Zapisz jako `/tmp/s7b-measure.gd` (działa na kodzie przed 7b i po nim):

```gdscript
extends SceneTree

# Bierne partie: gracz nic nie robi. Działa na kodzie sprzed etapu 7b i po nim (pola z 7b sprawdza przez `in`).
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
			"wsparcia sojuszników", "wsparcia koalicji", "wojny ze wsparciem", "odmowy wsparcia", "wsparcia przerwane zmęczeniem",
			"wyjścia z koalicji", "wyjścia zwołującego z własnej koalicji", "rozpady koalicji", "wezwania gracza", "zaproszenia gracza do koalicji",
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
		var seen_support := {}
		var conveners := {}	# cel → zwołujący działającej koalicji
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
					"support_refused": counts["odmowy wsparcia"] += 1
					"support_ended": counts["wsparcia przerwane zmęczeniem"] += 1
					"coalition_formed": conveners[event["to_id"]] = event["from_id"]
					"coalition_left":
						counts["wyjścia z koalicji"] += 1
						counts["wyjścia zwołującego z własnej koalicji"] += int(conveners.get(event["to_id"], "") == event["from_id"])
					"coalition_dissolved": counts["rozpady koalicji"] += 1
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
			if "pending_support_calls" in gs:	# pole od etapu 7b
				for offer: Dictionary in gs.pending_support_calls.duplicate():
					counts["wezwania gracza"] += 1
					if accept:
						load("res://scripts/engine/SupportManager.gd").new().answer(gs, offer, true)
			if "pending_coalition_invites" in gs:	# pole od etapu 7b
				for offer: Dictionary in gs.pending_coalition_invites.duplicate():
					counts["zaproszenia gracza do koalicji"] += 1
					if accept:
						load("res://scripts/engine/CoalitionManager.gd").new().answer_invite(gs, offer, true)
			for war: War in gs.active_wars:
				if "ally_supporters" in war:	# pole od etapu 7b
					for row: Array in [["wsparcia sojuszników", war.ally_supporters], ["wsparcia koalicji", war.coalition_supporters.keys()]]:
						for id: String in row[1]:
							if not seen_support.has([war, row[0], id]):
								seen_support[[war, row[0], id]] = true
								counts[row[0]] += 1
					if not seen_support.has(war) and not (war.ally_supporters.is_empty() and war.coalition_supporters.is_empty()):
						seen_support[war] = true
						counts["wojny ze wsparciem"] += 1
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

- [ ] **Step 4: statystyki.** Zapisz jako `/tmp/s7b-stats.py`:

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

- [ ] **Step 5: pomiar.** Raz: `mkdir -p /tmp/s7b-before /tmp/s7b-after /tmp/s7b-reach`. Potem jako jedno polecenie z katalogu repo (limit czasu 600000 ms):

```
(for r in islam western_christianity eastern_christianity zoroastrianism coptic_christianity arabian_paganism slavic_paganism; do godot --headless --path . -s /tmp/s7b-measure.gd -- $r > /tmp/s7b-before/$r.log 2>&1 & done; wait); python3 /tmp/s7b-stats.py /tmp/s7b-before
```

  Oczekiwane: 70 partii, brak `ERROR`, wyniki jak w kolumnie „Przed” w Tasku 13. Wsparcia, odmowy i koalicje są zerowe. Świeża kopia repo wymaga najpierw `godot --headless --path . --import`, inaczej skrypt zgłasza brak funkcji `province_names`.

### Task 1: pokonana religia nie bierze ziemi

**Files:** Kod: `scripts/engine/AIManager.gd`, `scripts/engine/WarManager.gd`. Testy: `tests/engine/test_defeated_in_war.gd`, `tests/engine/test_peace_offers.gd`.

`WarManager.claimable_provinces` mówi, które okupowane prowincje strona może dostać: żadnych, gdy już przegrała. Czytają ją żądanie pokoju, przyjęcie oferty, aneksja, klęska z wyczerpania i AI, więc reguła działa także wtedy, gdy o pokoju decyduje gracz.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/engine/test_defeated_in_war.gd b/tests/engine/test_defeated_in_war.gd
new file mode 100644
index 0000000..265d66a
--- /dev/null
+++ b/tests/engine/test_defeated_in_war.gd
@@ -0,0 +1,106 @@
+extends GutTest
+
+# Spec 23 etap 7b: religia, która już przegrała, zawiera tylko biały pokój i nie dostaje ziemi.
+const GameStateScript := preload("res://scripts/engine/GameState.gd")
+const SLAVS := "slavic_paganism"
+const EAST := "eastern_christianity"
+
+var wm := WarManager.new()
+
+class QuietAI extends AIManager:
+	func should_dispatch_scholar(_religion: Religion) -> bool:
+		return false
+	func should_attack_in_war(_striker: Religion, _war: War) -> bool:
+		return false
+	func choose_war_target(_state: Node, _attacker: Religion, _only_id: String = "") -> Dictionary:
+		return {}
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
+# Pokonani Słowianie okupują Trację Bizancjum, raz jako napastnik, raz jako obrońca.
+func _war(gs: Node, slavs_attack: bool) -> War:
+	var war := War.new()
+	war.attacker_id = SLAVS if slavs_attack else EAST
+	war.defender_id = EAST if slavs_attack else SLAVS
+	war.state = "BATTLING"
+	war.battles_won = 1
+	war.taken_by(SLAVS).append("tracja")
+	gs.active_wars.append(war)
+	gs.get_religion(SLAVS).defeated_at_turn = 1
+	return war
+
+func _owner(gs: Node, province_id: String) -> String:
+	return gs.province_graph.get_province(province_id).owner
+
+func _peace(gs: Node, who: AIManager = QuietAI.new()) -> void:
+	var tm := TurnManager.new()
+	tm.set_ai_override(who)
+	tm._npc_offer_peace(gs)
+
+func test_the_defeated_occupier_can_only_make_white_peace() -> void:
+	for slavs_attack: bool in [true, false]:
+		var gs := _state()
+		var war := _war(gs, slavs_attack)
+		var demand := {"annexation": {"provinces": ["tracja"], "policy": "nawracaj"}}
+		assert_eq(wm.occupier_id(war, gs), SLAVS, "okupacja trwa")
+		assert_eq(wm.annexation_terms(war, gs)["annexation"]["provinces"], [] as Array[String])
+		gs.get_religion(EAST).war_weariness = WarManager.ACCEPT_ANNEXATION_WEARINESS + 5.0
+		assert_eq(wm.peace_block_reason(war, SLAVS, demand, gs), "no_occupation")
+		assert_eq(wm.peace_block_reason(war, SLAVS, {}, gs), "")
+		assert_eq(wm.peace_prestige_change(war, demand, SLAVS, gs), 0 if slavs_attack else WarManager.DEFENSE_PRESTIGE,
+			"bez nagrody zdobywcy")
+		# Nawet warunki podane wprost niczego nie zabierają.
+		assert_true(wm.conclude_peace(war, demand, gs))
+		assert_eq(_owner(gs, "tracja"), EAST)
+		assert_eq(war.outcome, "DRAW")
+
+func test_the_defeated_get_no_land_when_the_opponent_falls_from_exhaustion() -> void:
+	for slavs_attack: bool in [true, false]:
+		var gs := _state()
+		wm.force_loss(_war(gs, slavs_attack), EAST, gs)
+		assert_eq(_owner(gs, "tracja"), EAST)
+		assert_eq(gs.pending_defeat_events[0].lost_provinces, [] as Array[String])
+		assert_eq(gs.get_religion(EAST).prestige, 100, "nic nie straciło")
+
+func test_a_defeated_npc_demands_nothing_and_asks_for_white_peace_when_tired() -> void:
+	for slavs_attack: bool in [true, false]:
+		var gs := _state()
+		var war := _war(gs, slavs_attack)
+		gs.get_religion(EAST).war_weariness = WarManager.ACCEPT_ANNEXATION_WEARINESS + 5.0
+		_peace(gs)
+		assert_eq(war.state, "BATTLING", "żywy okupant wziąłby już Trację")
+		gs.get_religion(SLAVS).war_weariness = AIManager.AI_PEACE_ATTACKER_WEARINESS_GIVE_UP + 5.0
+		_peace(gs)
+		assert_eq(war.state, "ENDED")
+		assert_eq(_owner(gs, "tracja"), EAST)
+
+# Klęskę ustala koniec tury, w której NPC zdążył już wysłać żądanie.
+func test_a_demand_is_void_once_the_occupier_is_defeated() -> void:
+	var gs := _state(EAST)
+	var war := _war(gs, true)
+	gs.get_religion(SLAVS).defeated_at_turn = -1
+	assert_true(wm.propose_peace(war, SLAVS, wm.annexation_terms(war, gs), gs))
+	var offer: PeaceOffer = gs.pending_peace_offers[0]
+	assert_true(wm.is_offer_valid(offer, gs))
+	gs.get_religion(SLAVS).defeated_at_turn = 1
+	assert_false(wm.is_offer_valid(offer, gs))
+	assert_false(wm.answer_peace_offer(offer, true, gs))
+	assert_eq(_owner(gs, "tracja"), EAST)
+
+func test_the_defeated_players_religion_follows_the_same_rule() -> void:
+	var gs := _state(SLAVS)
+	var war := _war(gs, true)
+	gs.get_religion(EAST).war_weariness = WarManager.ACCEPT_ANNEXATION_WEARINESS + 5.0
+	_peace(gs)
+	assert_eq(_owner(gs, "tracja"), EAST)
+	assert_eq(war.state, "BATTLING")
+	wm.force_loss(war, EAST, gs)
+	assert_eq(_owner(gs, "tracja"), EAST)
diff --git a/tests/engine/test_defeated_in_war.gd.uid b/tests/engine/test_defeated_in_war.gd.uid
new file mode 100644
index 0000000..0e6df7c
--- /dev/null
+++ b/tests/engine/test_defeated_in_war.gd.uid
@@ -0,0 +1 @@
+uid://vb54bdha4mrc
diff --git a/tests/engine/test_peace_offers.gd b/tests/engine/test_peace_offers.gd
index 8b64a47..dbef4c1 100644
--- a/tests/engine/test_peace_offers.gd
+++ b/tests/engine/test_peace_offers.gd
@@ -180,14 +180,14 @@ func test_offer_is_void_when_the_province_changed_owner() -> void:
 	assert_eq(gs.province_graph.get_province("tracja").owner, "islam")
 	assert_eq(war.state, "BATTLING")
 
-func test_defeated_player_as_attacker_proposes_annexation_automatically() -> void:
+func test_defeated_player_demands_no_land() -> void:
 	var gs := _state("slavic_paganism")
 	var war := _war(gs)
 	gs.get_religion("eastern_christianity").war_weariness = 60.0	# +3 w turze
 	gs.get_player_religion().defeated_at_turn = 1
 	_turn(gs)
-	assert_eq(war.state, "ENDED")
-	assert_eq(gs.province_graph.get_province("tracja").owner, "slavic_paganism")
+	assert_eq(war.state, "BATTLING")
+	assert_eq(gs.province_graph.get_province("tracja").owner, "eastern_christianity")
 
 func test_defeated_player_is_ruled_like_an_npc() -> void:
 	var gs := _state("eastern_christianity")
```

- [ ] **Step 2: FAIL.** `godot --headless --path . --import`, potem oba pliki. Oczekiwane: nie przechodzi 5 testów z `test_defeated_in_war.gd` i `test_defeated_player_demands_no_land`. Powody: lista żądań to `["tracja"]` zamiast pustej, a właścicielem Tracji zostają Słowianie zamiast Chrześcijaństwa Wschodniego. Wojna, którą biały pokój miał dopiero zakończyć, jest już `ENDED`.

- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/AIManager.gd b/scripts/engine/AIManager.gd
index 40245e2..ee3f2a4 100644
--- a/scripts/engine/AIManager.gd
+++ b/scripts/engine/AIManager.gd
@@ -150,13 +150,13 @@ func choose_war_target(state: Node, attacker: Religion, only_id: String = "") ->
 	return {"defender_id": best_target_id, "cb": cbs[0]}
 
 func should_offer_peace(war: War, npc_id: String, state: Node) -> bool:
-	# Kto okupuje, od razu żąda aneksji; pozostali proszą o biały pokój dopiero ze zmęczenia.
+	# Kto okupuje, od razu żąda aneksji; pozostali i religia już pokonana proszą o biały pokój dopiero ze zmęczenia.
 	if war.state == "ENDED":
 		return false
 	var npc: Religion = state.get_religion(npc_id)
 	if npc == null:
 		return false
-	if WarManager.new().occupier_id(war, state) == npc_id:
+	if not WarManager.new().claimable_provinces(war, npc_id, state).is_empty():
 		return true
 	if war.attacker_id == npc_id:
 		if npc.war_weariness > AI_PEACE_ATTACKER_WEARINESS_GIVE_UP:
@@ -168,7 +168,7 @@ func should_offer_peace(war: War, npc_id: String, state: Node) -> bool:
 
 func compose_peace_terms(war: War, npc_id: String, state: Node) -> Dictionary:
 	var wm := WarManager.new()
-	if wm.occupier_id(war, state) == npc_id:
+	if not wm.claimable_provinces(war, npc_id, state).is_empty():
 		return wm.annexation_terms(war, state)
 	return {}
 
diff --git a/scripts/engine/WarManager.gd b/scripts/engine/WarManager.gd
index 5b044e0..cb632a7 100644
--- a/scripts/engine/WarManager.gd
+++ b/scripts/engine/WarManager.gd
@@ -273,7 +273,7 @@ func _holder_id(war: War, province: Province, state: Node) -> String:
 	return province.owner
 
 func annexation_terms(war: War, state: Node) -> Dictionary:
-	return {"annexation": {"provinces": occupied_provinces(war, state), "policy": "nawracaj"}}
+	return {"annexation": {"provinces": claimable_provinces(war, occupier_id(war, state), state), "policy": "nawracaj"}}
 
 # Pokonany gracz tylko obserwuje, więc jego religią rządzą reguły NPC.
 func player_decides(religion_id: String, state: Node) -> bool:
@@ -326,10 +326,10 @@ func answer_peace_offer(offer: PeaceOffer, accept: bool, state: Node) -> bool:
 		return false
 	return conclude_peace(offer.war, offer.terms, state)
 
-# Żądane prowincje, które nadal są okupowane.
+# Żądane prowincje, które okupant nadal może dostać.
 func demanded_provinces(war: War, terms: Dictionary, state: Node) -> Array[String]:
 	var demanded: Array = terms.get("annexation", {}).get("provinces", [])
-	return occupied_provinces(war, state).filter(func(id: String) -> bool: return demanded.has(id))
+	return claimable_provinces(war, occupier_id(war, state), state).filter(func(id: String) -> bool: return demanded.has(id))
 
 func _npc_accepts_peace(npc_id: String, terms: Dictionary, state: Node) -> bool:
 	var npc: Religion = state.get_religion(npc_id)
@@ -404,9 +404,9 @@ func _change_war_prestige(religion_id: String, opponent_id: String, delta: int,
 func _apply_annexation(war: War, taker_id: String, province_ids: Array, policy: String, state: Node) -> int:
 	var taker: Religion = state.get_religion(taker_id)
 	var taken := 0
-	var occupied := provinces_occupied_by(war, taker_id, state)
+	var claimable := claimable_provinces(war, taker_id, state)
 	for province_id in province_ids:
-		if not occupied.has(province_id):
+		if not claimable.has(province_id):
 			continue  # tylko okupowane i nadal należące do przeciwnika
 		var province: Province = state.province_graph.get_province(province_id)
 		province.change_owner(taker_id)
@@ -447,7 +447,7 @@ func force_loss(war: War, loser_id: String, state: Node) -> void:
 		return
 	# Spec 23: zwycięzca bierze to, co okupuje; okupacja pokonanego przepada.
 	var winner_id := war.other_side(loser_id)
-	var lost := provinces_occupied_by(war, winner_id, state)
+	var lost := claimable_provinces(war, winner_id, state)
 	var annexed := _apply_annexation(war, winner_id, lost, "nawracaj", state)
 	_end_war(war, "LOSS", loser_id, winner_id, annexed, state)
 	var ev := DefeatEvent.new()
@@ -476,6 +476,14 @@ func provinces_occupied_by(war: War, side_id: String, state: Node) -> Array[Stri
 		var province: Province = state.province_graph.get_province(province_id)
 		return province != null and province.owner == owner_id)
 
+# Prowincje, które ta strona może dostać po wojnie: okupowane, chyba że sama już przegrała. Pokonana religia
+# zawiera tylko biały pokój i nie bierze ziemi także po klęsce przeciwnika (spec 23, etap 7b).
+func claimable_provinces(war: War, side_id: String, state: Node) -> Array[String]:
+	var side: Religion = state.get_religion(side_id)
+	if side == null or side.defeated_at_turn != -1:
+		return []
+	return provinces_occupied_by(war, side_id, state)
+
 # Kto okupuje w tej wojnie; "" = nikt. Najwyżej jedna strona, bo strona, której ziemię trzyma wróg, może tylko odbijać.
 func occupier_id(war: War, state: Node) -> String:
 	for side_id: String in [war.attacker_id, war.defender_id]:
```

- [ ] **Step 4:** `TEST` — PASS, 89 / 1365.
- [ ] **Step 5: commit.** `git add scripts/engine/AIManager.gd scripts/engine/WarManager.gd tests/engine/test_defeated_in_war.gd tests/engine/test_defeated_in_war.gd.uid tests/engine/test_peace_offers.gd`, commit `feat: pokonana religia zawiera tylko biały pokój i nie dostaje ziemi (spec 23)`.

### Task 2: koalicje nie powstają same

**Files:** Kod: `scripts/engine/DiplomacyManager.gd`, `scripts/engine/Religion.gd`, `scripts/engine/TurnManager.gd`, `scripts/engine/WarManager.gd`. Testy: `tests/engine/test_diplomacy_manager.gd`, `tests/engine/test_interdicts.gd`, `tests/engine/test_turn_manager.gd`, `tests/engine/test_war_manager.gd`.

Znikają `compute_threat_index`, `evaluate_coalitions`, `dissolve_coalitions`, oba `auto_join_*`, ich stałe i testy oraz premia za sojusznika w świętej wojnie (punkt 3 z „Decyzje użytkownika”). Do Taska 6 w grze nie ma koalicji; dotąd w 70 partiach też nie było żadnej.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/engine/test_diplomacy_manager.gd b/tests/engine/test_diplomacy_manager.gd
index caf2309..83a13be 100644
--- a/tests/engine/test_diplomacy_manager.gd
+++ b/tests/engine/test_diplomacy_manager.gd
@@ -89,57 +89,6 @@ func test_get_or_create_relation_symmetric_lookup() -> void:
 	dm.get_or_create_relation(gs, "islam", "hinduism")
 	assert_eq(gs.relations.size(), 2)
 
-func test_threat_index_zero_without_wars() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	var threat := dm.compute_threat_index(gs, "islam")
-	assert_almost_eq(threat, 0.0, 0.001)
-
-func test_threat_index_active_attacker_war() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	var war := War.new()
-	war.attacker_id = "islam"
-	war.defender_id = "western_christianity"
-	war.state = "BATTLING"
-	gs.active_wars.append(war)
-	var threat := dm.compute_threat_index(gs, "islam")
-	assert_almost_eq(threat, 20.0, 0.001)
-
-func test_threat_index_active_defender_war() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	var war := War.new()
-	war.attacker_id = "western_christianity"
-	war.defender_id = "islam"
-	war.state = "BATTLING"
-	gs.active_wars.append(war)
-	var threat := dm.compute_threat_index(gs, "islam")
-	assert_almost_eq(threat, 5.0, 0.001)
-
-func test_threat_index_multiple_wars_clamped() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	for target_id in ["western_christianity", "hinduism", "buddhism", "judaism", "zoroastrianism", "manichaeism"]:
-		var war := War.new()
-		war.attacker_id = "islam"
-		war.defender_id = target_id
-		war.state = "BATTLING"
-		gs.active_wars.append(war)
-	var threat := dm.compute_threat_index(gs, "islam")
-	assert_almost_eq(threat, 100.0, 0.001)	# 6 wojen * 20 = 120, clamp do 100
-
-func test_threat_index_ignores_ended_wars() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	var war := War.new()
-	war.attacker_id = "islam"
-	war.defender_id = "western_christianity"
-	war.state = "ENDED"
-	gs.active_wars.append(war)
-	var threat := dm.compute_threat_index(gs, "islam")
-	assert_almost_eq(threat, 0.0, 0.001)
-
 func _pin_axes(rel: Religion, a: float, b: float, c: float, d: float) -> void:
 	rel.axes["A"] = a
 	rel.axes["B"] = b
@@ -288,127 +237,6 @@ func test_proclaim_interdict_fails_low_prestige() -> void:
 	assert_false(ok)
 	assert_eq(src.prestige, 10)
 
-func _setup_agresor_scenario(gs: Node, agresor: String, ofiary: Array) -> void:
-	for ofiara: String in ofiary:
-		var w := War.new()
-		w.attacker_id = agresor
-		w.defender_id = ofiara
-		w.state = "BATTLING"
-		gs.active_wars.append(w)
-
-func test_evaluate_coalitions_creates_coalition() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	_setup_agresor_scenario(gs, "islam", ["western_christianity", "hinduism", "buddhism"])
-	for member: String in ["judaism", "zoroastrianism", "manichaeism"]:
-		var rel := dm.get_or_create_relation(gs, member, "islam")
-		rel.military_tension = 50.0
-	dm.evaluate_coalitions(gs)
-	assert_eq(gs.active_coalitions.size(), 1)
-	var c: Coalition = gs.active_coalitions[0]
-	assert_eq(c.target_id, "islam")
-	assert_eq(c.members.size(), 3)
-	assert_true("judaism" in c.members)
-	assert_true("zoroastrianism" in c.members)
-	assert_true("manichaeism" in c.members)
-
-func test_evaluate_coalitions_skips_low_threat() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	_setup_agresor_scenario(gs, "islam", ["western_christianity"])
-	var rel := dm.get_or_create_relation(gs, "judaism", "islam")
-	rel.military_tension = 60.0
-	var rel2 := dm.get_or_create_relation(gs, "zoroastrianism", "islam")
-	rel2.military_tension = 60.0
-	dm.evaluate_coalitions(gs)
-	assert_eq(gs.active_coalitions.size(), 0)
-
-func test_evaluate_coalitions_skips_too_few_members() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	_setup_agresor_scenario(gs, "islam", ["western_christianity", "hinduism", "buddhism"])
-	var rel := dm.get_or_create_relation(gs, "judaism", "islam")
-	rel.military_tension = 60.0
-	dm.evaluate_coalitions(gs)
-	assert_eq(gs.active_coalitions.size(), 0)
-
-func test_evaluate_coalitions_does_not_duplicate() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	_setup_agresor_scenario(gs, "islam", ["western_christianity", "hinduism", "buddhism"])
-	for member: String in ["judaism", "zoroastrianism"]:
-		var rel := dm.get_or_create_relation(gs, member, "islam")
-		rel.military_tension = 50.0
-	dm.evaluate_coalitions(gs)
-	dm.evaluate_coalitions(gs)
-	assert_eq(gs.active_coalitions.size(), 1)
-
-func test_evaluate_coalitions_excludes_agresor_and_victims() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	_setup_agresor_scenario(gs, "islam", ["western_christianity", "hinduism", "buddhism"])
-	for victim: String in ["western_christianity", "hinduism", "buddhism"]:
-		var rel := dm.get_or_create_relation(gs, victim, "islam")
-		rel.military_tension = 80.0
-	for member: String in ["judaism", "zoroastrianism"]:
-		var rel := dm.get_or_create_relation(gs, member, "islam")
-		rel.military_tension = 50.0
-	dm.evaluate_coalitions(gs)
-	var c: Coalition = gs.active_coalitions[0]
-	assert_eq(c.members.size(), 2)
-	assert_false("western_christianity" in c.members)
-
-func test_dissolve_coalition_when_threat_drops() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	var c := Coalition.new()
-	c.target_id = "islam"
-	c.members = ["judaism", "zoroastrianism"]
-	gs.active_coalitions.append(c)
-	# Brak wojen → threat=0
-	dm.dissolve_coalitions(gs)
-	assert_eq(gs.active_coalitions.size(), 0)
-
-func test_coalition_persists_when_threat_high() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	_setup_agresor_scenario(gs, "islam", ["western_christianity", "hinduism", "buddhism"])
-	var c := Coalition.new()
-	c.target_id = "islam"
-	c.members = ["judaism", "zoroastrianism"]
-	gs.active_coalitions.append(c)
-	dm.dissolve_coalitions(gs)
-	assert_eq(gs.active_coalitions.size(), 1)
-	assert_eq(c.turns_active, 1)
-
-func test_coalition_dissolves_after_5_turns_without_conflict() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	# Konstrukcja stanu: islam ma 1 ofensywę (threat += 20) + 5 obrony (threat += 25) = 45
-	var w1 := War.new(); w1.attacker_id = "islam"; w1.defender_id = "western_christianity"; w1.state = "BATTLING"
-	gs.active_wars.append(w1)
-	for i in range(5):
-		var wd := War.new(); wd.attacker_id = "buddhism"; wd.defender_id = "islam"; wd.state = "BATTLING"
-		gs.active_wars.append(wd)
-	# threat(islam) = 20 + 5*5 = 45 ≥ 30
-	var c := Coalition.new()
-	c.target_id = "islam"
-	c.members = ["judaism", "zoroastrianism"]
-	gs.active_coalitions.append(c)
-	# Pierwsza iteracja: islam wciąż atakuje → reset turns_without_conflict
-	dm.dissolve_coalitions(gs)
-	assert_eq(gs.active_coalitions.size(), 1)
-	# Usuwamy ofensywną wojnę islamu (został tylko jako defender)
-	gs.active_wars.remove_at(0)
-	# threat = 25, < 30 → natychmiastowy rozpad. Aby utrzymać >30:
-	for i in range(2):
-		var wd := War.new(); wd.attacker_id = "manichaeism"; wd.defender_id = "islam"; wd.state = "BATTLING"
-		gs.active_wars.append(wd)
-	# threat(islam) = 7*5 = 35 ≥ 30, ale islam nie atakuje → turns_without_conflict++
-	for i in range(5):
-		dm.dissolve_coalitions(gs)
-	assert_eq(gs.active_coalitions.size(), 0)
-
 func test_peace_council_reduces_weariness() -> void:
 	var gs := _make_state()
 	var dm := DiplomacyManager.new()
@@ -441,42 +269,6 @@ func test_peace_council_fails_low_prestige() -> void:
 	assert_eq(src.prestige, 20)
 	assert_almost_eq(src.war_weariness, 60.0, 0.001)
 
-func test_integration_coalition_lifecycle() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	var tm := TurnManager.new()
-	var wm := WarManager.new()
-	var islam: Religion = gs.get_religion("islam")
-	_pin_axes(islam, 50.0, 50.0, 20.0, 40.0)  # CB krucjata dostępny (C<25, D<40)
-	islam.prestige = 100
-
-	# 1. Islam wypowiada 3 wojny — agresja → threat=60
-	for ofiara: String in ["western_christianity", "hinduism", "buddhism"]:
-		var war: War = wm.declare_war("islam", ofiara, "krucjata", gs)
-		assert_not_null(war, "declare_war failed for %s" % ofiara)
-
-	# 2. Sąsiedzi mają wysokie napięcie (z declare_war: +20, więc po jednym CB tension=20)
-	# podkręcamy ręcznie żeby przekroczyć próg 40
-	for member: String in ["judaism", "zoroastrianism"]:
-		var rel := dm.get_or_create_relation(gs, member, "islam")
-		rel.military_tension = 50.0
-
-	# 3. Turn 1: TurnManager wywołuje evaluate_coalitions
-	tm.process_turn(gs)
-	assert_eq(gs.active_coalitions.size(), 1, "koalicja powinna powstać")
-	var c: Coalition = gs.active_coalitions[0]
-	assert_eq(c.target_id, "islam")
-	assert_eq(c.members.size(), 2)
-	assert_true("judaism" in c.members)
-	assert_true("zoroastrianism" in c.members)
-
-	# 4. Wszystkie wojny się kończą (czyścimy active_wars) → threat spada do 0
-	gs.active_wars.clear()
-
-	# 5. Turn 2: dissolve_coalitions widzi threat<30 → rozpad
-	tm.process_turn(gs)
-	assert_eq(gs.active_coalitions.size(), 0, "koalicja powinna się rozpaść")
-
 func test_missionary_mission_defaults() -> void:
 	var m: MissionaryMission = MissionaryMissionScript.new()
 	assert_eq(m.source_id, "")
@@ -794,96 +586,9 @@ func test_missionary_exclusivity_bumps_faction_tension() -> void:
 	# → tylko western_christianity's dominant faction (papiestwo) dostaje +10.0
 	assert_almost_eq(dom_after.tension, initial_tension + 10.0, 0.001)
 
-# --- Auto-join sojuszników do koalicji ---
-
-func test_auto_join_adds_ally_of_member() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	# Koalicja przeciw "islam" z member "judaism"
-	var c := Coalition.new()
-	c.target_id = "islam"
-	c.members = ["judaism"]
-	gs.active_coalitions.append(c)
-	# Sojusz między judaism a zoroastrianism
-	var rel := dm.get_or_create_relation(gs, "judaism", "zoroastrianism")
-	rel.alliance_active = true
-	dm.auto_join_allies_to_coalitions(gs)
-	assert_eq(c.members.size(), 2)
-	assert_true("zoroastrianism" in c.members)
-
-func test_auto_join_skips_target() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	var c := Coalition.new()
-	c.target_id = "islam"
-	c.members = ["judaism"]
-	gs.active_coalitions.append(c)
-	# Sojusz judaism z islam (sam target koalicji) — nie powinien być dodany
-	var rel := dm.get_or_create_relation(gs, "judaism", "islam")
-	rel.alliance_active = true
-	dm.auto_join_allies_to_coalitions(gs)
-	assert_eq(c.members.size(), 1)
-	assert_false("islam" in c.members)
-
-func test_auto_join_idempotent() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	var c := Coalition.new()
-	c.target_id = "islam"
-	c.members = ["judaism", "zoroastrianism"]
-	gs.active_coalitions.append(c)
-	var rel := dm.get_or_create_relation(gs, "judaism", "zoroastrianism")
-	rel.alliance_active = true
-	dm.auto_join_allies_to_coalitions(gs)
-	# zoroastrianism już jest członkiem — nie duplikujemy
-	assert_eq(c.members.size(), 2)
+# --- Integration test Plan 05: cykl doktrynalny ---
 
-func test_auto_join_skips_non_alliance() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	var c := Coalition.new()
-	c.target_id = "islam"
-	c.members = ["judaism"]
-	gs.active_coalitions.append(c)
-	# Relacja istnieje, ale alliance_active=false
-	var rel := dm.get_or_create_relation(gs, "judaism", "zoroastrianism")
-	rel.alliance_active = false
-	rel.theological_trust = 90.0  # mimo wysokiego trust — bez sojuszu nie dołącza
-	dm.auto_join_allies_to_coalitions(gs)
-	assert_eq(c.members.size(), 1)
-
-func test_auto_join_runs_in_process_diplomacy() -> void:
-	var gs := _make_state()
-	var tm := TurnManagerScript.new()
-	var dm := DiplomacyManager.new()
-	# Setup koalicji z member judaism, sojusz judaism-zoroastrianism
-	var c := Coalition.new()
-	c.target_id = "islam"
-	c.members = ["judaism"]
-	gs.active_coalitions.append(c)
-	var rel := dm.get_or_create_relation(gs, "judaism", "zoroastrianism")
-	rel.alliance_active = true
-	# Dwie aktywne wojny atakowane przez islam → threat = 2 × 20 = 40 (>30 dissolve, <50 dla nowej koalicji,
-	# ale `_has_active_coalition` blokuje tworzenie kolejnej — istniejąca pre-built coalition zostaje
-	# nietknięta przez evaluate_coalitions, a dissolve nie usuwa jej przy threat>30).
-	var war1 := War.new()
-	war1.attacker_id = "islam"
-	war1.defender_id = "hinduism"
-	war1.state = "BATTLING"
-	gs.active_wars.append(war1)
-	var war2 := War.new()
-	war2.attacker_id = "islam"
-	war2.defender_id = "western_christianity"
-	war2.state = "BATTLING"
-	gs.active_wars.append(war2)
-	tm.process_turn(gs)
-	# Po turze: koalicja nadal aktywna i zoroastrianism dołączył przez auto-join
-	assert_eq(gs.active_coalitions.size(), 1)
-	assert_true("zoroastrianism" in gs.active_coalitions[0].members)
-
-# --- Integration test Plan 05: cykl doktrynalny + koalicja ---
-
-func test_integration_council_missionaries_coalition_lifecycle() -> void:
+func test_integration_council_and_missionaries() -> void:
 	var gs := _make_state()
 	var tm := TurnManagerScript.new()
 	var dm := DiplomacyManager.new()
@@ -916,45 +621,15 @@ func test_integration_council_missionaries_coalition_lifecycle() -> void:
 	assert_eq(gs.missionary_missions.size(), 2)
 	assert_almost_eq(rel_islam_chr.theological_trust, 90.0, 0.001)	# 80 + 10
 
-	# 3. Koalicja: 3 wars przez islam → threat = 3 × 20 = 60 (≥50)
-	for defender: String in ["hinduism", "buddhism", "arabian_paganism"]:
-		var war := War.new()
-		war.attacker_id = "islam"
-		war.defender_id = defender
-		war.state = "BATTLING"
-		gs.active_wars.append(war)
-
-	# 4. Tensions kwalifikujące judaism i manichaeism jako członków koalicji (≥40 vs islam).
-	# Decay: 50.0 - 3 × PEACE_TENSION_DECAY_PER_TURN(1.0) = 47.0, nadal ≥ COALITION_MEMBER_TENSION_THRESHOLD(40.0).
-	var rel_islam_jud := dm.get_or_create_relation(gs, "islam", "judaism")
-	rel_islam_jud.military_tension = 50.0
-	var rel_islam_man := dm.get_or_create_relation(gs, "islam", "manichaeism")
-	rel_islam_man.military_tension = 50.0
-
-	# 5. Auto-join setup: judaism ↔ zoroastrianism alliance, ALE zoroastrianism BEZ tension≥40 vs islam
-	var rel_jud_zoro := dm.get_or_create_relation(gs, "judaism", "zoroastrianism")
-	rel_jud_zoro.alliance_active = true
-	var rel_islam_zoro := dm.get_or_create_relation(gs, "islam", "zoroastrianism")
-	rel_islam_zoro.military_tension = 10.0	# <40 → NIE kwalifikuje przez evaluate_coalitions
-
-	# 6. process_turn × 3 — misjonarze wracają na turze 3, koalicja formuje się na każdej turze
+	# 3. process_turn × 3 — misjonarze wracają na turze 3
 	tm.process_turn(gs)
 	tm.process_turn(gs)
 	tm.process_turn(gs)
 
-	# 7a. Misjonarze wrócili
+	# 4a. Misjonarze wrócili
 	assert_eq(gs.missionary_missions.size(), 0, "misje powinny się zakończyć po 3 turach")
-	# 7b. Idea gracza w pending_ideas (diff A=14 ≥ IDEA_MIN_AXIS_DIFF=10); NPC rozstrzyga swoją od razu
+	# 4b. Idea gracza w pending_ideas (diff A=14 ≥ IDEA_MIN_AXIS_DIFF=10); NPC rozstrzyga swoją od razu
 	assert_eq(gs.pending_ideas.size(), 1, "idea od misjonarzy trafia do gracza")
-	# 7c. Koalicja przeciw islam istnieje
-	assert_eq(gs.active_coalitions.size(), 1, "koalicja powinna powstać przy threat=60")
-	var coalition: Coalition = gs.active_coalitions[0]
-	assert_eq(coalition.target_id, "islam", "koalicja powinna celować w islam (agresor wojen)")
-	# 7d. judaism i manichaeism dołączyli przez evaluate_coalitions (tension≥40)
-	assert_true("judaism" in coalition.members, "judaism kwalifikuje się przez napięcie")
-	assert_true("manichaeism" in coalition.members, "manichaeism kwalifikuje się przez napięcie")
-	# 7e. zoroastrianism dołączył przez auto_join (tension <40, ale sojusz z judaism)
-	assert_true("zoroastrianism" in coalition.members, "zoroastrianism dołączył auto-join przez sojusz z judaism")
 
 # --- recognize_suzerainty (Plan 06) ---
 
@@ -1574,157 +1249,6 @@ func test_proclaim_interdict_does_not_set_grievance_on_immunity_block() -> void:
 	assert_eq(target.interdict_grievance_from_id, "", "grievance NIE ustawione gdy Interdykt zablokowany przez immunity")
 	assert_eq(target.interdict_grievance_until, 0)
 
-# --- auto_join_vassals_to_coalitions (Plan 07) ---
-
-func _make_coalition_against(gs: Node, target_id: String, members: Array[String]) -> Coalition:
-	var c := Coalition.new()
-	c.target_id = target_id
-	c.members = members.duplicate()
-	gs.active_coalitions.append(c)
-	return c
-
-func test_vassal_auto_join_client_follows_patron_in_members() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	var client: Religion = gs.get_religion("judaism")
-	client.suzerain_id = "western_christianity"  # patron = western_christianity
-	var c := _make_coalition_against(gs, "islam", ["western_christianity", "hinduism"] as Array[String])
-	dm.auto_join_vassals_to_coalitions(gs)
-	assert_true("judaism" in c.members, "klient dołączył bo patron jest w members")
-	assert_eq(c.members.size(), 3, "dokładnie 3 członków (poprzedni + klient)")
-
-func test_vassal_auto_join_skips_when_patron_not_in_members() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	var client: Religion = gs.get_religion("judaism")
-	client.suzerain_id = "western_christianity"
-	var c := _make_coalition_against(gs, "islam", ["hinduism", "buddhism"] as Array[String])
-	dm.auto_join_vassals_to_coalitions(gs)
-	assert_false("judaism" in c.members, "patron nie jest w koalicji → klient nie dołącza")
-
-func test_vassal_auto_join_skips_when_client_already_member() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	var client: Religion = gs.get_religion("judaism")
-	client.suzerain_id = "western_christianity"
-	var c := _make_coalition_against(gs, "islam", ["western_christianity", "judaism"] as Array[String])  # klient już jest
-	var members_before: int = c.members.size()
-	dm.auto_join_vassals_to_coalitions(gs)
-	assert_eq(c.members.size(), members_before, "idempotentne — bez duplikatów")
-
-func test_vassal_auto_join_skips_when_client_is_coalition_target() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	var client: Religion = gs.get_religion("judaism")
-	client.suzerain_id = "western_christianity"
-	var c := _make_coalition_against(gs, "judaism", ["western_christianity", "hinduism"] as Array[String])	 # klient JEST target
-	dm.auto_join_vassals_to_coalitions(gs)
-	assert_false("judaism" in c.members, "klient nie może być w members swojej własnej koalicji-target")
-
-func test_vassal_auto_join_skips_when_patron_is_coalition_target() -> void:
-	# Brzegowy przypadek z spec sek.2: jeśli patron jest target_id (poza members),
-	# klient nie zostaje wciągany do members.
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	var client: Religion = gs.get_religion("judaism")
-	client.suzerain_id = "western_christianity"
-	# Patologiczna konfiguracja (normalnie evaluate_coalitions tego nie tworzy):
-	var c := _make_coalition_against(gs, "western_christianity", ["western_christianity", "hinduism"] as Array[String])
-	dm.auto_join_vassals_to_coalitions(gs)
-	assert_false("judaism" in c.members, "klient nie atakuje swojego patrona")
-
-func test_vassal_auto_join_skips_when_patron_null() -> void:
-	# Jeśli suzerain_id wskazuje na nieistniejącą religię, klient nie podąża.
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	var client: Religion = gs.get_religion("judaism")
-	client.suzerain_id = "nieistniejacy_patron"
-	var c := _make_coalition_against(gs, "islam", ["nieistniejacy_patron", "hinduism"] as Array[String])
-	dm.auto_join_vassals_to_coalitions(gs)
-	assert_false("judaism" in c.members, "klient z null patron nie dołącza")
-
-func test_vassal_auto_join_one_level_propagation_only() -> void:
-	# Klient klienta NIE jest dodawany w tej samej turze.
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	var a: Religion = gs.get_religion("judaism")
-	a.suzerain_id = "western_christianity"
-	var b: Religion = gs.get_religion("zoroastrianism")
-	b.suzerain_id = "judaism"
-	var c := _make_coalition_against(gs, "islam", ["western_christianity", "hinduism"] as Array[String])
-	dm.auto_join_vassals_to_coalitions(gs)
-	assert_true("judaism" in c.members, "klient pierwszego poziomu (A) dołącza")
-	assert_false("zoroastrianism" in c.members, "klient drugiego poziomu (B) NIE dołącza w tej samej turze")
-
-func test_vassal_auto_join_no_active_coalitions_noop() -> void:
-	var gs := _make_state()
-	var dm := DiplomacyManager.new()
-	var client: Religion = gs.get_religion("judaism")
-	client.suzerain_id = "western_christianity"
-	# Brak koalicji w state.active_coalitions
-	dm.auto_join_vassals_to_coalitions(gs)
-	assert_eq(gs.active_coalitions.size(), 0, "no-op gdy brak koalicji")
-
-# --- INTEGRATION TEST: Vassal auto-join przez TurnManager (Plan 07) ---
-
-func test_integration_vassal_auto_join_in_turn_manager_pipeline() -> void:
-	# Spec sek.6 (Cykl wasalskie auto-join):
-	# 1. Agresor G atakuje victim V — tworzy się tension, ale koalicja jeszcze nie powstaje (potrzebne threat>=50).
-	# 2. G atakuje też drugą religię — threat=40 (atak)+? Plus military_tension ofiar.
-	# Setup: aggressor "islam" prowadzi 3 ofensywne wojny → threat_index >= 50 (3*20 = 60).
-	# Patron "western_christianity" ma tension >= 40 (ręcznie ustawione) → kwalifikuje się jako member.
-	# Klient "judaism" ma suzerain_id="western_christianity".
-	# Po process_turn, auto_join_vassals_to_coalitions powinno dodać judaism do koalicji wraz z patronem.
-	var gs := _make_state()
-	var tm := _turns_without_npc_diplomacy()
-	var dm := DiplomacyManager.new()
-	var wm := WarManager.new()
-
-	var aggressor: Religion = gs.get_religion("islam")
-	var victim1: Religion = gs.get_religion("hinduism")
-	var victim2: Religion = gs.get_religion("buddhism")
-	var victim3: Religion = gs.get_religion("arabian_paganism")
-	var patron: Religion = gs.get_religion("western_christianity")
-	var client: Religion = gs.get_religion("judaism")
-
-	aggressor.prestige = 1000
-	_pin_axes(aggressor, 50.0, 50.0, 20.0, 30.0)  # Ekskluzywizm + Doczesność → krucjata
-
-	# 3 ofensywne wojny — threat_index = 60 >= COALITION_THREAT_THRESHOLD (50)
-	var w1 := wm.declare_war("islam", "hinduism", "krucjata", gs)
-	var w2 := wm.declare_war("islam", "buddhism", "krucjata", gs)
-	var w3 := wm.declare_war("islam", "arabian_paganism", "krucjata", gs)
-	assert_not_null(w1)
-	assert_not_null(w2)
-	assert_not_null(w3)
-
-	# Patron ma tension >= 40 (kwalifikuje się jako member)
-	var rel_patron_aggressor := dm.get_or_create_relation(gs, "western_christianity", "islam")
-	rel_patron_aggressor.military_tension = 45.0
-
-	# Druga religia spoza wasalstwa ma tension >= 40 (żeby members.size() >= 2 wymagane w evaluate_coalitions)
-	var rel_other_aggressor := dm.get_or_create_relation(gs, "zoroastrianism", "islam")
-	rel_other_aggressor.military_tension = 45.0
-
-	# Klient ma patrona, ale sam ma niskie tension (więc nie kwalifikuje się jako "naturalny" member)
-	var rel_client_aggressor := dm.get_or_create_relation(gs, "judaism", "islam")
-	rel_client_aggressor.military_tension = 10.0  # poniżej progu 40
-	client.suzerain_id = "western_christianity"
-
-	# Process turn — evaluate_coalitions tworzy koalicję, auto_join_vassals dołącza klienta
-	tm.process_turn(gs)
-
-	assert_eq(gs.active_coalitions.size(), 1, "powstała 1 koalicja przeciw islam")
-	var c: Coalition = gs.active_coalitions[0]
-	assert_eq(c.target_id, "islam")
-	assert_true("western_christianity" in c.members, "patron w members (przez tension)")
-	assert_true("judaism" in c.members, "klient w members (przez auto-join wasala)")
-	# Sanity: klient nadal ma niskie własne tension (auto-join działa niezależnie od tego).
-	# Po process_turn military_tension JEST modyfikowany (PEACE_TENSION_DECAY_PER_TURN -1 gdy nie ma wojny pary).
-	# Klient w teście nie ma wojny z aggressorem, więc tension spadnie z 10 do 9 (>= 0, < COALITION_MEMBER_TENSION_THRESHOLD=40).
-	assert_lt(rel_client_aggressor.military_tension, DiplomacyManager.COALITION_MEMBER_TENSION_THRESHOLD,
-			  "klient ma niskie tension — nie wszedłby do koalicji przez własne napięcie")
-
 # === Plan 21: compute_affinity ===
 
 func test_plan21_constants_exist() -> void:
diff --git a/tests/engine/test_interdicts.gd b/tests/engine/test_interdicts.gd
index b5176ba..4e46df9 100644
--- a/tests/engine/test_interdicts.gd
+++ b/tests/engine/test_interdicts.gd
@@ -52,17 +52,15 @@ func test_interdict_gate_names_the_reason() -> void:
 	assert_false(dm.proclaim_interdict(gs, WEST, EAST))
 	assert_eq(gs.get_religion(EAST).interdict_grievance_from_id, "")
 
-func test_condemnation_raises_the_threat_for_ten_turns_without_stacking() -> void:
+func test_condemnation_lasts_ten_turns_from_the_last_interdict() -> void:
 	var gs := _state()
 	gs.current_turn = 30
 	assert_true(dm.proclaim_interdict(gs, WEST, EAST))
+	assert_eq(gs.get_religion(EAST).condemned_until, 40, "rozliczenia tur 30–39")
+	assert_eq(gs.get_religion(WEST).condemned_until, 0)
+	gs.current_turn = 35
 	assert_true(dm.proclaim_interdict(gs, COPTS, EAST))
-	assert_eq(dm.compute_threat_index(gs, EAST), 15.0)
-	assert_eq(dm.compute_threat_index(gs, WEST), 0.0)
-	gs.current_turn = 39
-	assert_eq(dm.compute_threat_index(gs, EAST), 15.0)
-	gs.current_turn = 40
-	assert_eq(dm.compute_threat_index(gs, EAST), 0.0)
+	assert_eq(gs.get_religion(EAST).condemned_until, 45)
 
 func test_the_player_and_npcs_condemn_the_same_religion_once_per_ten_turns() -> void:
 	for source_id: String in [ISLAM, WEST]:
diff --git a/tests/engine/test_turn_manager.gd b/tests/engine/test_turn_manager.gd
index ed2a487..223e30f 100644
--- a/tests/engine/test_turn_manager.gd
+++ b/tests/engine/test_turn_manager.gd
@@ -238,23 +238,21 @@ func test_turn_does_not_decay_tension_during_war() -> void:
 	tm.process_turn(state)
 	assert_almost_eq(rel.military_tension, 20.0, 0.001)
 
-func test_turn_evaluates_coalitions() -> void:
+# Spec 23 etap 7b: koalicję ktoś musi zwołać; same wojny i napięcie jej nie tworzą.
+func test_no_coalition_forms_by_itself() -> void:
 	var state := _make_state()
-	var tm := TurnManager.new()
 	var dm := DiplomacyManager.new()
-	# 3 wojny islamu → threat=60, próg pokonany
-	for ofiara: String in ["western_christianity", "hinduism", "buddhism"]:
-		var w := War.new()
-		w.attacker_id = "islam"
-		w.defender_id = ofiara
-		w.state = "BATTLING"
-		state.active_wars.append(w)
-	for member: String in ["judaism", "zoroastrianism"]:
-		var rel := dm.get_or_create_relation(state, member, "islam")
-		rel.military_tension = 50.0
-	tm.process_turn(state)
-	assert_eq(state.active_coalitions.size(), 1)
-	assert_eq(state.active_coalitions[0].target_id, "islam")
+	for victim_id: String in ["western_christianity", "hinduism", "buddhism"]:
+		var war := War.new()
+		war.attacker_id = "islam"
+		war.defender_id = victim_id
+		war.state = "BATTLING"
+		state.active_wars.append(war)
+	for id: String in ["judaism", "zoroastrianism"]:
+		dm.get_or_create_relation(state, id, "islam").military_tension = 50.0
+		state.get_religion(id).prestige = 0
+	TurnManager.new().process_turn(state)
+	assert_eq(state.active_coalitions.size(), 0)
 
 # === Plan 18: AI override infrastructure ===
 
diff --git a/tests/engine/test_war_manager.gd b/tests/engine/test_war_manager.gd
index 04387cd..1351d42 100644
--- a/tests/engine/test_war_manager.gd
+++ b/tests/engine/test_war_manager.gd
@@ -828,122 +828,6 @@ func test_declare_war_rewanz_jednorazowy_second_attempt_fails() -> void:
 	var war2 := wm.declare_war("islam", "western_christianity", "rewanz", gs)
 	assert_null(war2, "kolejna wojna Rewanż blokowana — grievance jednorazowe")
 
-# --- Bonus HolyWar w święta wojna sojusznicza (Plan 07) ---
-#
-# UWAGA: testy używają CB "dzihad" (D>=70), bo bonus HolyWar wymaga D>65 —
-# CB "krucjata" wymaga D<=40, więc gameplay-owo nigdy nie aktywuje bonusu HolyWar.
-# Defenderzy: "eastern_christianity" (5 prowincji m.in. armenia/lewant) i "zoroastrianism" (persja/persepolis)
-# — religie WŁAŚCICIELE prowincji w danych historycznych. judaism/hinduism/buddhism NIE mają prowincji,
-# więc `provinces_with_owner("judaism")` zwraca []. Target province wybieramy przez get_province("armenia")
-# (mountains, owned by eastern_christianity) — wzorzec z istniejących testów compute_strength_terrain_*.
-
-func _setup_holy_war_alliance(gs: Node, att_id: String, ally_id: String, target_id: String, ally_target_id: String) -> Dictionary:
-	# Tworzy sojusz + 2 wojny dzihad APPENDOWANE do gs.active_wars (wymóg `_has_holy_war_ally`).
-	var dm := DiplomacyManager.new()
-	var rel := dm.get_or_create_relation(gs, att_id, ally_id)
-	rel.alliance_active = true
-	var att_war := _make_war_for(att_id, target_id, "dzihad", gs)
-	var ally_war := _make_war_for(ally_id, ally_target_id, "dzihad", gs)
-	gs.active_wars.append(att_war)
-	gs.active_wars.append(ally_war)
-	return {"att_war": att_war, "ally_war": ally_war}
-
-func test_holy_war_bonus_applies_when_attacker_has_d_high_and_ally_in_dzihad() -> void:
-	var gs := _make_state()
-	var wm := WarManager.new()
-	var att: Religion = gs.get_religion("islam")
-	_pin_axes(att, 50.0, 50.0, 20.0, 70.0)	 # D=70 > 65 → bonus
-	var wars := _setup_holy_war_alliance(gs, "islam", "western_christianity", "eastern_christianity", "zoroastrianism")
-	var att_war: War = wars["att_war"]
-	var target_prov: Province = gs.province_graph.get_province("armenia")  # owned by eastern_christianity
-	var strength_with := wm.compute_army_strength(att, target_prov, att_war, gs)
-	# Sanity baseline: usuń bonus przez zerwanie sojuszu, ponownie zmierz.
-	for rel: RelationState in gs.relations:
-		rel.alliance_active = false
-	var strength_without := wm.compute_army_strength(att, target_prov, att_war, gs)
-	assert_gt(strength_with, strength_without, "bonus HolyWar zwiększa siłę armii")
-
-func test_holy_war_bonus_blocked_when_d_below_threshold() -> void:
-	var gs := _make_state()
-	var wm := WarManager.new()
-	var att: Religion = gs.get_religion("islam")
-	_pin_axes(att, 50.0, 50.0, 20.0, 65.0)	# D=65 → operator > strict, NIE aktywuje +15% (równe progowi)
-	var wars := _setup_holy_war_alliance(gs, "islam", "western_christianity", "eastern_christianity", "zoroastrianism")
-	var target_prov: Province = gs.province_graph.get_province("armenia")
-	var strength_with_d65 := wm.compute_army_strength(att, target_prov, wars["att_war"], gs)
-	_pin_axes(att, 50.0, 50.0, 20.0, 66.0)	# D=66 → bonus aktywny
-	var strength_with_d66 := wm.compute_army_strength(att, target_prov, wars["att_war"], gs)
-	assert_gt(strength_with_d66, strength_with_d65, "bonus tylko przy D>65 (strict, nie >=)")
-
-func test_holy_war_bonus_blocked_without_alliance() -> void:
-	var gs := _make_state()
-	var wm := WarManager.new()
-	var att: Religion = gs.get_religion("islam")
-	_pin_axes(att, 50.0, 50.0, 20.0, 70.0)
-	# Brak alliance_active — wojny istnieją, ale sojusz NIE
-	var att_war := _make_war_for("islam", "eastern_christianity", "dzihad", gs)
-	var ally_war := _make_war_for("western_christianity", "zoroastrianism", "dzihad", gs)
-	gs.active_wars.append(att_war)
-	gs.active_wars.append(ally_war)
-	var target_prov: Province = gs.province_graph.get_province("armenia")
-	var strength_no_alliance := wm.compute_army_strength(att, target_prov, att_war, gs)
-	# Włącz sojusz — siła powinna wzrosnąć
-	var dm := DiplomacyManager.new()
-	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
-	rel.alliance_active = true
-	var strength_with_alliance := wm.compute_army_strength(att, target_prov, att_war, gs)
-	assert_gt(strength_with_alliance, strength_no_alliance, "bonus wymaga aktywnego sojuszu")
-
-func test_holy_war_bonus_blocked_when_ally_not_in_holy_war() -> void:
-	var gs := _make_state()
-	var wm := WarManager.new()
-	var att: Religion = gs.get_religion("islam")
-	_pin_axes(att, 50.0, 50.0, 20.0, 70.0)
-	var dm := DiplomacyManager.new()
-	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
-	rel.alliance_active = true
-	var att_war := _make_war_for("islam", "eastern_christianity", "dzihad", gs)
-	var ally_war := _make_war_for("western_christianity", "zoroastrianism", "wojna_sprawiedliwa", gs)	 # NIE krucjata/dzihad
-	gs.active_wars.append(att_war)
-	gs.active_wars.append(ally_war)
-	var target_prov: Province = gs.province_graph.get_province("armenia")
-	var strength_ally_not_holy := wm.compute_army_strength(att, target_prov, att_war, gs)
-	# Zmień wojnę sojusznika na święta wojnę (przez bezpośrednią referencję, nie indeks)
-	ally_war.casus_belli = "dzihad"
-	var strength_ally_holy := wm.compute_army_strength(att, target_prov, att_war, gs)
-	assert_gt(strength_ally_holy, strength_ally_not_holy, "sojusznik MUSI prowadzić krucjatę/dzihad")
-
-func test_holy_war_bonus_blocked_for_defender_in_holy_war() -> void:
-	# Spec sek.4: bonus tylko dla atakującego. Defender w krucjacie/dzihadzie z D>65 NIE dostaje bonusu.
-	var gs := _make_state()
-	var wm := WarManager.new()
-	var att: Religion = gs.get_religion("islam")
-	var def_with_d_high: Religion = gs.get_religion("eastern_christianity")  # owns provinces — potrzebne dla base
-	_pin_axes(att, 50.0, 50.0, 50.0, 50.0)
-	_pin_axes(def_with_d_high, 50.0, 50.0, 20.0, 70.0)
-	var dm := DiplomacyManager.new()
-	# Sojusz defendera z trzecią religią prowadzącą dzihad
-	var rel := dm.get_or_create_relation(gs, "eastern_christianity", "western_christianity")
-	rel.alliance_active = true
-	var att_war := _make_war_for("islam", "eastern_christianity", "dzihad", gs)
-	var ally_war := _make_war_for("western_christianity", "zoroastrianism", "dzihad", gs)
-	gs.active_wars.append(att_war)
-	gs.active_wars.append(ally_war)
-	var target_prov: Province = gs.province_graph.get_province("armenia")
-	# Mierzymy siłę DEFENDERA (eastern_christianity). Bonus nie powinien aktywować się mimo D=70 i sojusznika w dzihadzie.
-	var def_strength_with_ally := wm.compute_army_strength(def_with_d_high, target_prov, att_war, gs)
-	# Zerwij sojusz i ponownie zmierz — powinno być identyczne (bonus nigdy nie aplikowany)
-	rel.alliance_active = false
-	var def_strength_no_ally := wm.compute_army_strength(def_with_d_high, target_prov, att_war, gs)
-	assert_almost_eq(def_strength_with_ally, def_strength_no_ally, 0.001, "defender nie dostaje bonusu HolyWar")
-
-func test_holy_war_constants() -> void:
-	assert_almost_eq(WarManager.HOLY_WAR_ALLIANCE_AXIS_D_THRESHOLD, 65.0, 0.001)
-	assert_almost_eq(WarManager.HOLY_WAR_ALLIANCE_BONUS, 0.15, 0.001)
-	assert_true("krucjata" in WarManager.HOLY_WAR_CBS)
-	assert_true("dzihad" in WarManager.HOLY_WAR_CBS)
-	assert_eq(WarManager.HOLY_WAR_CBS.size(), 2, "tylko krucjata i dzihad")
-
 # --- INTEGRATION TESTS (Plan 07) ---
 
 const TurnManagerScript := preload("res://scripts/engine/TurnManager.gd")
@@ -994,42 +878,18 @@ func test_integration_interdict_to_rewanz_cycle() -> void:
 	var cbs2 := wm.available_casus_belli(victim, attacker, gs)
 	assert_false("rewanz" in cbs2, "jednorazowy — drugiej próby nie ma")
 
-func test_integration_two_allies_in_parallel_holy_wars_both_get_bonus() -> void:
-	# Spec sek.6 (Cykl święta wojna sojusznicza):
-	# Dwie religie X i Y, obie D=70 (HolyWar D>65 + dzihad D>=70 OK), alliance_active,
-	# deklarują dżihady przeciw różnym defenderom. Obie powinny dostać bonus +15% w swoich battles.
-	# Defenderzy: eastern_christianity (owns 5 prowincji) i coptic_christianity (owns egipt).
+# Spec 23 etap 7b: napastnikowi sojusz nie pomaga, także w świętej wojnie.
+func test_an_ally_in_a_parallel_holy_war_gives_the_attacker_nothing() -> void:
 	var gs := _make_state()
 	var wm := WarManager.new()
-	var dm := DiplomacyManager.new()
-
-	var x: Religion = gs.get_religion("islam")
-	var y: Religion = gs.get_religion("zoroastrianism")
-	_pin_axes(x, 50.0, 50.0, 20.0, 70.0)   # D=70, C=20 (Ekskluzywizm 80) → dzihad OK + HolyWar OK
-	_pin_axes(y, 50.0, 50.0, 20.0, 70.0)   # D=70 → dzihad OK + HolyWar OK
-
-	x.prestige = 100
-	y.prestige = 100
-	var rel := dm.get_or_create_relation(gs, "islam", "zoroastrianism")
+	var rel := DiplomacyManager.new().get_or_create_relation(gs, "islam", "zoroastrianism")
 	rel.alliance_active = true
-
-	var warX := wm.declare_war("islam", "eastern_christianity", "dzihad", gs)
-	var warY := wm.declare_war("zoroastrianism", "coptic_christianity", "dzihad", gs)
-	assert_not_null(warX)
-	assert_not_null(warY)
-
-	# Bonus dla X — atakuje province eastern_christianity (armenia, mountains)
-	var provX: Province = gs.province_graph.get_province("armenia")
-	var strX_with := wm.compute_army_strength(x, provX, warX, gs)
-
-	# Bonus dla Y — atakuje province coptic_christianity (egipt)
-	var provY: Province = gs.province_graph.get_province("egipt")
-	var strY_with := wm.compute_army_strength(y, provY, warY, gs)
-
-	# Zerwij sojusz — siła powinna spaść dla obu
+	for id: String in ["islam", "zoroastrianism"]:
+		_pin_axes(gs.get_religion(id), 50.0, 50.0, 20.0, 70.0)
+		gs.get_religion(id).prestige = 100
+	var war := wm.declare_war("islam", "eastern_christianity", "dzihad", gs)
+	assert_not_null(war)
+	assert_not_null(wm.declare_war("zoroastrianism", "coptic_christianity", "dzihad", gs))
+	var allied := wm.win_chance(war, "islam", "armenia", gs)
 	rel.alliance_active = false
-	var strX_without := wm.compute_army_strength(x, provX, warX, gs)
-	var strY_without := wm.compute_army_strength(y, provY, warY, gs)
-
-	assert_gt(strX_with, strX_without, "X dostaje bonus przy sojuszu w dzihad")
-	assert_gt(strY_with, strY_without, "Y dostaje bonus przy sojuszu w dzihad")
+	assert_eq(wm.win_chance(war, "islam", "armenia", gs), allied)
```

- [ ] **Step 2: FAIL.** Oczekiwane: nie przechodzą tylko `test_no_coalition_forms_by_itself` (1 zamiast 0) i `test_an_ally_in_a_parallel_holy_war_gives_the_attacker_nothing` (szansa 0,134 zamiast 0,148). `test_condemnation_lasts_ten_turns_from_the_last_interdict` i `test_integration_council_and_missionaries` przechodzą od razu: pilnują zachowania, które zostaje.

- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/DiplomacyManager.gd b/scripts/engine/DiplomacyManager.gd
index 3a25375..9e10a9f 100644
--- a/scripts/engine/DiplomacyManager.gd
+++ b/scripts/engine/DiplomacyManager.gd
@@ -15,10 +15,6 @@ const CONSENT_TENSION_LIMIT := 50.0			 # sojusz i zgoda NPC wymagają napięcia
 const NO_CONTACT_COST_MULTIPLIER := 1.5		 # sojusz, misjonarze i sobór bez kontaktu
 const ALLIANCE_EXCLUSIVITY_BLOCK := 20.0	 # C <20 (Ekskluzywizm >80); blokada sojuszu tylko gdy target Synkretyzm >60 (zob. ALLIANCE_PARTNER_SYNKRETYZM_BLOCK)
 const ALLIANCE_PARTNER_SYNKRETYZM_BLOCK := 60.0	 # partner Synkretyzm >60 → wzmacnia blokadę Ekskluzywizmu
-const COALITION_THREAT_THRESHOLD := 50.0
-const COALITION_MEMBER_TENSION_THRESHOLD := 40.0   # NPC kwalifikuje się i akceptuje członkostwo deterministycznie powyżej tego progu
-const COALITION_DISSOLUTION_THREAT := 30.0
-const COALITION_DISSOLUTION_PEACE_TURNS := 5
 const PEACE_TENSION_DECAY_PER_TURN := 1.0	 # zanik military_tension przy pokoju
 
 # --- Stałe efektów akcji ---
@@ -30,11 +26,6 @@ const INTERDICT_TRUST_DECREASE := 25.0		 # Zaufanie teologiczne -25
 const PEACE_COUNCIL_WEARINESS_DROP := 30.0	 # war_weariness -= 30
 const DECLARE_WAR_TENSION_INCREASE := 20.0	 # przy declare_war: military_tension +20
 
-# --- Stałe threat index ---
-const THREAT_PER_ACTIVE_WAR := 20.0			 # każda wojna jako atakujący
-const THREAT_PER_PASSIVE_WAR := 5.0			 # każda wojna jako broniący (mniejszy wkład, bo defensywa)
-const THREAT_MAX := 100.0
-
 # --- Stałe modyfikatorów osi (Plan 05) ---
 const HIERARCHIA_COST_THRESHOLD := 60.0		 # B>60 → tańsze akcje
 const HIERARCHIA_COST_MULTIPLIER := 0.8		 # -20% kosztu prestiżu
@@ -112,7 +103,6 @@ const PEOPLE_COUNCIL_IMMUNITY_TURNS := 5   # uwaga: interdict_block_reason używ
 const GRIEVANCE_WINDOW_TURNS := 10
 
 # --- Potępienie (spec 23, etap 5b) ---
-const CONDEMNATION_THREAT := 15.0
 const CONDEMNATION_TURNS := 10	# rozliczenia tur T..T+9; granica wyłączna
 const CONDEMNATION_JOIN_TENSION := 50.0
 const CONDEMNATION_JOIN_PRESTIGE := 5
@@ -161,20 +151,6 @@ func get_or_create_relation(state: Node, a: String, b: String) -> RelationState:
 	state.relations.append(new_rel)
 	return new_rel
 
-func compute_threat_index(state: Node, religion_id: String) -> float:
-	var threat := 0.0
-	for war: War in state.active_wars:
-		if war.state == "ENDED":
-			continue
-		if war.attacker_id == religion_id:
-			threat += THREAT_PER_ACTIVE_WAR
-		elif war.defender_id == religion_id:
-			threat += THREAT_PER_PASSIVE_WAR
-	var religion: Religion = state.get_religion(religion_id)
-	if religion != null and religion.condemned_until > state.current_turn:
-		threat += CONDEMNATION_THREAT
-	return clampf(threat, 0.0, THREAT_MAX)
-
 # --- Wspólne części bramek (spec 23, etap 6a) ---
 
 # Początek każdej bramki, w której jedna religia zwraca się do drugiej: "" | "invalid" | "game_over" | "target_defeated".
@@ -349,33 +325,6 @@ func answer_condemnation(state: Node, offer: Dictionary, accept: bool) -> bool:
 	state.pending_condemnations.erase(offer)
 	return accept and join_condemnation(state, state.player_religion_id, offer["from_id"], offer["target_id"])
 
-func evaluate_coalitions(state: Node) -> void:
-	var aggressors: Dictionary = {}	 # agresor_id -> Array[String] (ofiary)
-	for war: War in state.active_wars:
-		if war.state == "ENDED":
-			continue
-		if not aggressors.has(war.attacker_id):
-			aggressors[war.attacker_id] = []
-		aggressors[war.attacker_id].append(war.defender_id)
-	for aggressor_id: String in aggressors.keys():
-		if compute_threat_index(state, aggressor_id) < COALITION_THREAT_THRESHOLD:
-			continue
-		if _has_active_coalition(state, aggressor_id):
-			continue
-		var victims: Array = aggressors[aggressor_id]
-		var members: Array[String] = []
-		for religion: Religion in state.all_religions():
-			if religion.id == aggressor_id or religion.id in victims:
-				continue
-			var rel := get_or_create_relation(state, religion.id, aggressor_id)
-			if rel.military_tension >= COALITION_MEMBER_TENSION_THRESHOLD:
-				members.append(religion.id)
-		if members.size() >= 2:
-			var c := Coalition.new()
-			c.target_id = aggressor_id
-			c.members = members
-			state.active_coalitions.append(c)
-
 func compute_affinity(rel_a: Religion, rel_b: Religion) -> float:
 	# Plan 21 §4.2: returns baseline trust affinity for a pair.
 	if rel_a == null or rel_b == null:
@@ -413,78 +362,6 @@ func _count_adjacent_province_pairs(graph: ProvinceGraph, religion_a_id: String,
 				count += 1
 	return count
 
-func _has_active_coalition(state: Node, target_id: String) -> bool:
-	for c: Coalition in state.active_coalitions:
-		if c.target_id == target_id:
-			return true
-	return false
-
-func dissolve_coalitions(state: Node) -> void:
-	var still_active: Array[Coalition] = []
-	for c: Coalition in state.active_coalitions:
-		c.turns_active += 1
-		if compute_threat_index(state, c.target_id) < COALITION_DISSOLUTION_THREAT:
-			continue
-		if _aggressor_has_offensive_war(state, c.target_id):
-			c.turns_without_conflict = 0
-		else:
-			c.turns_without_conflict += 1
-		if c.turns_without_conflict >= COALITION_DISSOLUTION_PEACE_TURNS:
-			continue
-		still_active.append(c)
-	state.active_coalitions = still_active
-
-func auto_join_allies_to_coalitions(state: Node) -> void:
-	for c: Coalition in state.active_coalitions:
-		# Snapshot zapobiega kaskadzie: tylko członkowie z momentu wywołania mogą wciągać nowych sojuszników (1 poziom per plan).
-		var snapshot: Array[String] = []
-		for m: String in c.members:
-			snapshot.append(m)
-		for member_id: String in snapshot:
-			for rel: RelationState in state.relations:
-				if not rel.alliance_active:
-					continue
-				var ally_id := ""
-				if rel.religion_a_id == member_id:
-					ally_id = rel.religion_b_id
-				elif rel.religion_b_id == member_id:
-					ally_id = rel.religion_a_id
-				if ally_id == "" or ally_id == c.target_id or ally_id in c.members:
-					continue
-				c.members.append(ally_id)
-
-func auto_join_vassals_to_coalitions(state: Node) -> void:
-	# Plan 07 sek.2: klient z `suzerain_id` automatycznie dołącza do koalicji, w której jest jego patron.
-	# Snapshot zapobiega kaskadzie: tylko obecni członkowie z momentu wywołania mogą wciągać wasali
-	# (1 poziom propagacji per tura).
-	for c: Coalition in state.active_coalitions:
-		var snapshot: Array[String] = []
-		for m: String in c.members:
-			snapshot.append(m)
-		for member_id: String in snapshot:
-			if member_id == c.target_id:
-				continue
-			for client: Religion in state.all_religions():
-				if client.suzerain_id != member_id:
-					continue
-				if state.get_religion(client.suzerain_id) == null:
-					continue  # patron usunięty z gry — klient osierocony nie podąża
-				if client.suzerain_id == c.target_id:
-					continue  # vetto: klient nie atakuje swojego patrona
-				if client.id == c.target_id:
-					continue  # klient nie jest członkiem swojej własnej koalicji
-				if client.id in c.members:
-					continue  # idempotentność — brak duplikatów
-				c.members.append(client.id)
-
-func _aggressor_has_offensive_war(state: Node, aggressor_id: String) -> bool:
-	for war: War in state.active_wars:
-		if war.state == "ENDED":
-			continue
-		if war.attacker_id == aggressor_id:
-			return true
-	return false
-
 func peace_council(state: Node, religion_id: String) -> bool:
 	var religion: Religion = state.get_religion(religion_id)
 	if religion == null:
diff --git a/scripts/engine/Religion.gd b/scripts/engine/Religion.gd
index f101c0f..30577a7 100644
--- a/scripts/engine/Religion.gd
+++ b/scripts/engine/Religion.gd
@@ -19,7 +19,7 @@ extends Resource
 @export var interdict_immunity_until: int = 0	 # turn numer do którego Interdykt jest blokowany
 @export var interdict_grievance_from_id: String = ""	# ostatnia religia która rzuciła na nas Interdykt (Plan 07)
 @export var interdict_grievance_until: int = 0			# tura do której (wyłącznie) CB Rewanż jest dostępny
-@export var condemned_until: int = 0		# tura, do której (wyłącznie) potępienie podnosi wskaźnik zagrożenia
+@export var condemned_until: int = 0		# tura, do której (wyłącznie) religia jest potępiona interdyktem
 @export var last_interdicts: Dictionary = {}	# potępiona religia → tura naszego ostatniego interdyktu
 @export var defeated_at_turn: int = -1					 # -1 = w grze, inaczej numer tury przegranej
 @export var defeated_reason: String = ""				 # spec 12 §5: zapisany reason gdy defeated_at_turn ustawiony (elimination/long_vassalage)
diff --git a/scripts/engine/TurnManager.gd b/scripts/engine/TurnManager.gd
index 074f4f0..8d4eb14 100644
--- a/scripts/engine/TurnManager.gd
+++ b/scripts/engine/TurnManager.gd
@@ -365,10 +365,6 @@ func _process_diplomacy(state: Node) -> void:
 		var affinity := dm.compute_affinity(rel_a, rel_b)
 		if rel.theological_trust < affinity:
 			rel.theological_trust = minf(affinity, rel.theological_trust + DiplomacyManager.TRUST_AFFINITY_DRIFT_PER_TURN)
-	dm.evaluate_coalitions(state)
-	dm.auto_join_allies_to_coalitions(state)
-	dm.auto_join_vassals_to_coalitions(state)
-	dm.dissolve_coalitions(state)
 
 func _pair_in_active_war(state: Node, a: String, b: String) -> bool:
 	for war: War in state.active_wars:
diff --git a/scripts/engine/WarManager.gd b/scripts/engine/WarManager.gd
index cb632a7..d901a70 100644
--- a/scripts/engine/WarManager.gd
+++ b/scripts/engine/WarManager.gd
@@ -66,13 +66,6 @@ const WEARINESS_PENALTIES: Array = [
 	{"min": 30.0, "penalty": 0.10},
 ]
 
-# --- Bonus świętej wojny sojuszniczej (Plan 07) ---
-# Operator `>` strict, świadomie inny niż AXIS_STRENGTH_MODIFIERS["D"].min=65 z `>=` —
-# bonus aktywny dopiero przy D=66, by nie kumulował się z bazowym +25% na samej granicy.
-const HOLY_WAR_ALLIANCE_AXIS_D_THRESHOLD := 65.0
-const HOLY_WAR_ALLIANCE_BONUS := 0.15
-const HOLY_WAR_CBS: Array = ["krucjata", "dzihad"]
-
 # --- 3 opcje Teologii klęski ---
 const DEFEAT_OPTIONS: Array = [
 	{"label": "Kara za grzechy", "axis": "A", "delta": 5.0},	  # Dogmatyzm
@@ -246,13 +239,6 @@ func compute_army_strength(religion: Religion, target_province: Province, war: W
 			axis_modifier += rule["bonus"]
 		elif rule.has("max") and value <= rule["max"]:
 			axis_modifier += rule["bonus"]
-	# Bonus świętej wojny sojuszniczej (Plan 07).
-	# Tylko atakujący w krucjacie/dzihadzie, z D>65 (strict), mający sojusznika również w świętej wojnie.
-	if religion.id == war.attacker_id \
-	   and war.casus_belli in HOLY_WAR_CBS \
-	   and religion.get_axis("D") > HOLY_WAR_ALLIANCE_AXIS_D_THRESHOLD \
-	   and _has_holy_war_ally(religion, state):
-		axis_modifier += HOLY_WAR_ALLIANCE_BONUS
 	var cb_modifier: float = CB_BONUS.get(war.casus_belli, 0.0)
 	var weariness_penalty := 0.0
 	for rule: Dictionary in WEARINESS_PENALTIES:
@@ -584,23 +570,3 @@ func attack_province(war: War, striker_id: String, province_id: String, state: N
 			war.taken_by(striker_id).append(province_id)
 			state.record_event("occupied", enemy_id, striker_id, province_id)
 	return {"victory": victory, "p_win": p_win, "error": ""}
-
-func _has_holy_war_ally(religion: Religion, state: Node) -> bool:
-	# Plan 07: sprawdza czy religia ma aktywny sojusz z inną religią prowadzącą krucjatę/dżihad jako atakujący.
-	# Sojusznik broniący w krucjacie NIE liczy się — wymagany jest atak.
-	for rel: RelationState in state.relations:
-		if not rel.alliance_active:
-			continue
-		var ally_id := ""
-		if rel.religion_a_id == religion.id:
-			ally_id = rel.religion_b_id
-		elif rel.religion_b_id == religion.id:
-			ally_id = rel.religion_a_id
-		else:
-			continue
-		for war: War in state.active_wars:
-			if war.state == "ENDED":
-				continue
-			if war.attacker_id == ally_id and war.casus_belli in HOLY_WAR_CBS:
-				return true
-	return false
```

- [ ] **Step 4:** `TEST` — PASS, 89 / 1331. `grep -rnE "threat_index|evaluate_coalitions|auto_join|holy_war_ally|HOLY_WAR" scripts tests` — brak wyników.
- [ ] **Step 5: commit.** `git add scripts/engine/DiplomacyManager.gd scripts/engine/Religion.gd scripts/engine/TurnManager.gd scripts/engine/WarManager.gd tests/engine/test_diplomacy_manager.gd tests/engine/test_interdicts.gd tests/engine/test_turn_manager.gd tests/engine/test_war_manager.gd`, commit `refactor: koalicje nie powstają same, koniec wskaźnika zagrożenia (spec 23)`.

## Chunk 2: sojusznicy

### Task 3: siła, zmęczenie i koniec wsparcia

**Files:** Kod: `scripts/engine/DiplomacyManager.gd`, `scripts/engine/GameState.gd`, `scripts/engine/SupportManager.gd`, `scripts/engine/TurnManager.gd`, `scripts/engine/VictoryManager.gd`, `scripts/engine/War.gd`, `scripts/engine/WarManager.gd`, `scripts/ui/TurnSummary.gd`. Testy: `tests/engine/test_war_support.gd`, `tests/ui/test_turn_summary.gd`.

Samo wsparcie, bez wezwań: kto pomaga, jest wpisane w `War`, a `win_chance` dolicza siłę obu stronom przez `_side_strength`. Sojusznik pomaga tylko w walce o ziemię obrońcy, koalicja zawsze. Wsparcie kończy się przy końcu wojny, zerwaniu sojuszu, zmęczeniu 60 i klęsce. Napięcie rośnie raz na wojnę i przeciwnika (`War.tension_raised`), także gdy ktoś wraca w innej roli. `record_event` dostaje `third_id`, bo zdarzenie o wsparciu dotyczy trzech religii.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/engine/test_war_support.gd b/tests/engine/test_war_support.gd
new file mode 100644
index 0000000..3463f2a
--- /dev/null
+++ b/tests/engine/test_war_support.gd
@@ -0,0 +1,238 @@
+extends GutTest
+
+# Spec 23 etap 7b: siła, zmęczenie i koniec wsparcia w wojnie.
+const GameStateScript := preload("res://scripts/engine/GameState.gd")
+const SLAVS := "slavic_paganism"
+const EAST := "eastern_christianity"
+const WEST := "western_christianity"
+const COPTS := "coptic_christianity"
+const ZORO := "zoroastrianism"
+
+var wm := WarManager.new()
+var dm := DiplomacyManager.new()
+var sm := SupportManager.new()
+
+# Gracz to islam, więc wszystkie strony są NPC. Prestiż po 100, bez relacji: te ustawia test.
+func _state() -> Node:
+	var gs: Node = GameStateScript.new()
+	autofree(gs)
+	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
+	gs.initialize("islam", ReligionLoader.with_provinces(
+		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
+	for religion: Religion in gs.all_religions():
+		religion.prestige = 100
+	return gs
+
+# Słowianie napadli Bizancjum, które graniczy z nimi przez Trację i Panonię.
+func _war(gs: Node) -> War:
+	var war := War.new()
+	war.attacker_id = SLAVS
+	war.defender_id = EAST
+	war.casus_belli = "border_dispute"
+	war.state = "BATTLING"
+	gs.active_wars.append(war)
+	return war
+
+func _strength(gs: Node, war: War, id: String, province_id: String = "") -> float:
+	var province: Province = null if province_id == "" else gs.province_graph.get_province(province_id)
+	return wm.compute_army_strength(gs.get_religion(id), province, war, gs)
+
+func _tension(gs: Node, a: String, b: String) -> float:
+	return dm.get_or_create_relation(gs, a, b).military_tension
+
+func test_a_supporter_adds_30_percent_with_contact_and_15_without() -> void:
+	# Koptowie stykają się z islamem, Zachód ani z nim, ani z Zoroastryzmem.
+	for row: Array in [[COPTS, 0.30], [WEST, 0.15]]:
+		var gs := _state()
+		var war := _war(gs)
+		war.attacker_id = ZORO
+		war.defender_id = "islam"
+		var target: String = gs.province_graph.provinces_with_owner("islam")[0].id
+		var own := _strength(gs, war, "islam", target)
+		var enemy := _strength(gs, war, ZORO, target)
+		sm.add(gs, war, row[0], "islam", true)
+		var helped: float = own + row[1] * _strength(gs, war, row[0])
+		assert_almost_eq(wm.win_chance(war, ZORO, target, gs), enemy / (enemy + helped), 0.0001, row[0])
+
+func test_support_at_most_doubles_the_side() -> void:
+	var gs := _state()
+	var war := _war(gs)
+	gs.get_religion(WEST).prestige = 100000
+	sm.add(gs, war, WEST, EAST, true)
+	var own := _strength(gs, war, EAST, "tracja")
+	var enemy := _strength(gs, war, SLAVS, "tracja")
+	assert_almost_eq(wm.win_chance(war, SLAVS, "tracja", gs), enemy / (enemy + 2.0 * own), 0.0001)
+
+# [kto uderza, prowincja, kto ją okupuje, czy sojusznik obrońcy pomaga]
+func test_an_ally_helps_only_with_the_defenders_own_land() -> void:
+	for row: Array in [
+			[SLAVS, "tracja", "", true],	# obrona własnej ziemi
+			[EAST, "tracja", SLAVS, true],	# odbijanie własnej ziemi
+			[EAST, "panonia", "", false],	# zajmowanie ziemi napastnika
+			[SLAVS, "panonia", EAST, false]]:	# utrzymanie zdobyczy
+		var gs := _state()
+		var war := _war(gs)
+		if row[2] != "":
+			war.taken_by(row[2]).append(row[1])
+		assert_eq(wm.attack_block_reason(war, row[0], row[1], gs), "", str(row))
+		var before := wm.win_chance(war, row[0], row[1], gs)
+		sm.add(gs, war, WEST, EAST, true)
+		var after := wm.win_chance(war, row[0], row[1], gs)
+		if not row[3]:
+			assert_eq(after, before, str(row))
+		elif row[0] == EAST:
+			assert_gt(after, before, str(row))
+		else:
+			assert_lt(after, before, str(row))
+
+func test_a_coalition_helps_its_side_in_every_strike() -> void:
+	for side_id: String in [SLAVS, EAST]:
+		for row: Array in [[SLAVS, "tracja", ""], [EAST, "tracja", SLAVS], [EAST, "panonia", ""], [SLAVS, "panonia", EAST]]:
+			var gs := _state()
+			var war := _war(gs)
+			if row[2] != "":
+				war.taken_by(row[2]).append(row[1])
+			var before := wm.win_chance(war, row[0], row[1], gs)
+			sm.add(gs, war, WEST, side_id, false)
+			var after := wm.win_chance(war, row[0], row[1], gs)
+			assert_true(after > before if row[0] == side_id else after < before, "%s wspierane, %s" % [side_id, row])
+
+func test_an_ally_in_the_coalition_helps_once() -> void:
+	var gs := _state()
+	var war := _war(gs)
+	sm.add(gs, war, WEST, EAST, true)
+	var as_ally := wm.win_chance(war, SLAVS, "tracja", gs)
+	var tension := _tension(gs, WEST, SLAVS)
+	sm.add(gs, war, WEST, EAST, false)
+	assert_eq(wm.win_chance(war, SLAVS, "tracja", gs), as_ally)
+	assert_eq(sm.supporters(war, EAST), [WEST] as Array[String])
+	assert_eq(_tension(gs, WEST, SLAVS), tension, "napięcie rośnie raz na wojnę")
+
+func test_the_strike_uses_the_announced_chance() -> void:
+	var gs := _state()
+	var war := _war(gs)
+	sm.add(gs, war, WEST, EAST, true)
+	var announced := wm.win_chance(war, SLAVS, "tracja", gs)
+	assert_eq(wm.attack_province(war, SLAVS, "tracja", gs)["p_win"], announced)
+
+func test_joining_raises_tension_but_is_not_a_war() -> void:
+	var gs := _state()
+	var war := _war(gs)
+	dm.get_or_create_relation(gs, WEST, SLAVS).military_tension = 25.0
+	sm.add(gs, war, WEST, EAST, true)
+	assert_eq(_tension(gs, WEST, SLAVS), 35.0)
+	assert_null(wm.find_war(WEST, SLAVS, gs))
+	assert_eq(gs.turn_events.map(func(e: Dictionary) -> Array: return [e["kind"], e["from_id"], e["to_id"]]),
+		[["support_given", WEST, EAST]])
+
+func test_coming_back_in_another_role_does_not_raise_tension_again() -> void:
+	var gs := _state()
+	var war := _war(gs)
+	dm.get_or_create_relation(gs, WEST, SLAVS).military_tension = 25.0
+	dm.get_or_create_relation(gs, WEST, EAST).alliance_active = true
+	sm.add(gs, war, WEST, EAST, true)
+	assert_true(dm.break_alliance(gs, WEST, EAST))
+	assert_eq(sm.supporters(war, EAST), [] as Array[String])
+	sm.add(gs, war, WEST, EAST, false)
+	assert_eq(sm.supporters(war, EAST), [WEST] as Array[String])
+	assert_eq(_tension(gs, WEST, SLAVS), 35.0, "raz na wojnę")
+	dm.get_or_create_relation(gs, WEST, EAST).military_tension = 25.0
+	war.drop_supporter(WEST)
+	sm.add(gs, war, WEST, SLAVS, false)
+	assert_eq(_tension(gs, WEST, EAST), 35.0, "z drugą stroną osobno")
+	sm.add(gs, _war(gs), WEST, EAST, false)
+	assert_eq(_tension(gs, WEST, SLAVS), 45.0, "nowa wojna liczy się osobno")
+
+# === Zmęczenie ===
+
+class IdleAI extends AIManager:
+	func should_dispatch_scholar(_religion: Religion) -> bool:
+		return false
+	func should_preach(_religion: Religion) -> bool:
+		return false
+	func should_attack_in_war(_striker: Religion, _war: War) -> bool:
+		return false
+	func choose_war_target(_state: Node, _attacker: Religion, _only_id: String = "") -> Dictionary:
+		return {}
+	func should_start_diplomacy() -> bool:
+		return false
+
+func _turn(gs: Node) -> void:
+	var tm := TurnManager.new()
+	tm.set_ai_override(IdleAI.new())
+	tm.process_turn(gs)
+
+func test_a_supporter_tires_by_one_and_does_not_rest() -> void:
+	var gs := _state()
+	var war := _war(gs)
+	for id: String in [WEST, COPTS]:
+		gs.get_religion(id).war_weariness = 20.0
+	sm.add(gs, war, WEST, EAST, true)
+	_turn(gs)
+	assert_eq(gs.get_religion(WEST).war_weariness, 21.0)
+	assert_eq(gs.get_religion(COPTS).war_weariness, 19.0, "reszta odpoczywa")
+	assert_eq(gs.get_religion(EAST).war_weariness, 3.0, "walczący")
+
+func test_support_ends_at_60_without_a_penalty() -> void:
+	var gs := _state()
+	var war := _war(gs)
+	dm.get_or_create_relation(gs, WEST, EAST).alliance_active = true
+	sm.add(gs, war, WEST, EAST, true)
+	gs.get_religion(WEST).war_weariness = 58.0
+	_turn(gs)
+	assert_eq(sm.supporters(war, EAST), [WEST] as Array[String])
+	gs.get_religion(WEST).prestige = 100
+	_turn(gs)
+	assert_eq(sm.supporters(war, EAST), [] as Array[String])
+	assert_true(dm.find_relation(gs, WEST, EAST).alliance_active, "sojusz zostaje")
+	assert_has(gs.turn_events.map(func(e: Dictionary) -> Array: return [e["kind"], e["from_id"], e["to_id"]]),
+		["support_ended", WEST, EAST])
+	assert_gte(gs.get_religion(WEST).prestige, 100, "bez kary")
+
+# === Koniec ===
+
+func test_every_end_of_the_war_ends_the_support() -> void:
+	for how: String in ["peace", "exhaustion"]:
+		var gs := _state()
+		var war := _war(gs)
+		sm.add(gs, war, WEST, EAST, true)
+		sm.add(gs, war, COPTS, SLAVS, false)
+		if how == "peace":
+			wm.conclude_peace(war, {}, gs)
+		else:
+			wm.force_loss(war, SLAVS, gs)
+		assert_eq(sm.supporters(war, EAST) + sm.supporters(war, SLAVS), [] as Array[String], how)
+		assert_false(sm.is_supporting(gs, WEST), how)
+
+func test_breaking_the_alliance_ends_only_the_allied_role() -> void:
+	for breaker_id: String in [WEST, EAST]:
+		var gs := _state()
+		var war := _war(gs)
+		dm.get_or_create_relation(gs, WEST, EAST).alliance_active = true
+		dm.get_or_create_relation(gs, COPTS, EAST).alliance_active = true
+		sm.add(gs, war, WEST, EAST, true)
+		sm.add(gs, war, COPTS, EAST, true)
+		assert_true(dm.break_alliance(gs, breaker_id, EAST if breaker_id == WEST else WEST))
+		assert_eq(sm.supporters(war, EAST), [COPTS] as Array[String], breaker_id)
+	var gs := _state()
+	var war := _war(gs)
+	dm.get_or_create_relation(gs, WEST, EAST).alliance_active = true
+	sm.add(gs, war, WEST, EAST, true)
+	sm.add(gs, war, WEST, EAST, false)
+	assert_true(dm.break_alliance(gs, WEST, EAST))
+	assert_eq(sm.supporters(war, EAST), [WEST] as Array[String], "jako członek koalicji pomaga dalej")
+
+# Klęskę ogłasza VictoryManager na końcu tury.
+func test_a_defeated_religion_neither_gives_nor_gets_support() -> void:
+	for loser_id: String in [WEST, EAST]:
+		var gs := _state()
+		var war := _war(gs)
+		sm.add(gs, war, WEST, EAST, true)
+		sm.add(gs, war, COPTS, SLAVS, false)
+		gs.defeat_progress[loser_id] = {"zero_provinces_turns": VictoryManager.ELIMINATION_TURNS_REQUIRED}
+		for province: Province in gs.province_graph.provinces_with_owner(loser_id):
+			province.change_owner("islam")
+		VictoryManager.new().check(gs)
+		assert_ne(gs.get_religion(loser_id).defeated_at_turn, -1)
+		assert_eq(sm.supporters(war, EAST), [] as Array[String], loser_id)
+		assert_eq(sm.supporters(war, SLAVS), [COPTS] as Array[String], "druga strona ma wsparcie dalej")
diff --git a/tests/engine/test_war_support.gd.uid b/tests/engine/test_war_support.gd.uid
new file mode 100644
index 0000000..0a47bc8
--- /dev/null
+++ b/tests/engine/test_war_support.gd.uid
@@ -0,0 +1 @@
+uid://ttdvfd6lavge
diff --git a/tests/ui/test_turn_summary.gd b/tests/ui/test_turn_summary.gd
index e74323c..5ec0437 100644
--- a/tests/ui/test_turn_summary.gd
+++ b/tests/ui/test_turn_summary.gd
@@ -111,7 +111,8 @@ func test_every_event_kind_has_a_text() -> void:
 	for kind: String in ["war_declared", "war_ended", "annexed", "converted", "schism", "peace_offer",
 			"scholar_returned", "scholar_fruitless", "vassal_revolt", "preachers_sent", "preachers_suppressed",
 			"interdict", "condemnation_joined", "alliance_made", "council_held", "missionaries_sent", "alliance_broken",
-			"vassalage_accepted", "vassalage_renounced", "vassal_released", "occupied", "recaptured"]:
+			"vassalage_accepted", "vassalage_renounced", "vassal_released", "occupied", "recaptured",
+			"support_given", "support_ended"]:
 		for ids: Array in [[EAST, WEST], [WEST, EAST]]:
 			state.turn_events.clear()
 			state.record_event(kind, ids[0], ids[1], "karthago")
@@ -120,6 +121,21 @@ func test_every_event_kind_has_a_text() -> void:
 			assert_false(lines[0].contains(kind), kind)
 			assert_false(lines[0].contains("_christianity"), kind)
 
+# Trzecia strona to przeciwnik wspieranego: gdy jest nim gracz, zdarzenie należy do jego spraw.
+func test_support_names_all_three_sides() -> void:
+	var state := _state(EAST)
+	for kind: String in ["support_given", "support_ended"]:
+		for row: Array in [[EAST, WEST, "islam", "own"], [WEST, EAST, "islam", "own"], [WEST, "islam", EAST, "own"],
+				[WEST, "islam", "slavic_paganism", "world"]]:
+			state.turn_events.clear()
+			state.record_event(kind, row[0], row[1], "", 0, row[2])
+			var summary := TurnSummary.build(state)
+			assert_eq(summary[row[3]].size(), 1, str(row))
+			var line: String = summary[row[3]][0]
+			for id: String in [row[0], row[1]]:
+				if id != EAST:
+					assert_true(line.contains(state.get_religion(id).display_name), "%s: %s" % [kind, line])
+
 func test_war_prestige_shows_only_the_players_change() -> void:
 	for won: bool in [true, false]:
 		var state := _state(SLAVS if won else EAST)
```

- [ ] **Step 2: FAIL.** `godot --headless --path . --import`, potem oba pliki. Oczekiwane: `Parse Error: Identifier "SupportManager" not declared` (GUT pomija cały `test_war_support.gd`, 13 testów), a w `test_turn_summary.gd` nie przechodzą `test_every_event_kind_has_a_text` i `test_support_names_all_three_sides`.

- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/DiplomacyManager.gd b/scripts/engine/DiplomacyManager.gd
index 9e10a9f..9f6c233 100644
--- a/scripts/engine/DiplomacyManager.gd
+++ b/scripts/engine/DiplomacyManager.gd
@@ -240,6 +240,7 @@ func break_alliance(state: Node, source_id: String, target_id: String) -> bool:
 	source.add_prestige(-BREAK_ALLIANCE_PRESTIGE_LOSS)
 	rel.military_tension = clampf(rel.military_tension + BREAK_ALLIANCE_TENSION_INCREASE, 0.0, 100.0)
 	state.record_event("alliance_broken", source_id, target_id)
+	SupportManager.new().end_allied_support(state, source_id, target_id)
 	return true
 
 # "" = można rzucić; inaczej "invalid" | "game_over" | "target_defeated" | "immune" | "repeat" | "prestige". Wspólna bramka gracza, AI i UI.
diff --git a/scripts/engine/GameState.gd b/scripts/engine/GameState.gd
index 8c1a69b..fa4efa5 100644
--- a/scripts/engine/GameState.gd
+++ b/scripts/engine/GameState.gd
@@ -19,7 +19,7 @@ var relations: Array[RelationState] = []
 var active_coalitions: Array[Coalition] = []
 var missionary_missions: Array[MissionaryMission] = []
 var preacher_missions: Array[PreacherMission] = []
-var turn_events: Array[Dictionary] = []	# ostatnie rozliczenie tury: {kind, from_id, to_id, province_id, amount, turn}; rodzaje z TurnManager.PLAYER_TURN_KINDS także z tury gracza tuż przed nim
+var turn_events: Array[Dictionary] = []	# ostatnie rozliczenie tury: {kind, from_id, to_id, province_id, amount, third_id, turn}; rodzaje z TurnManager.PLAYER_TURN_KINDS także z tury gracza tuż przed nim
 var provoked_by_player: Dictionary = {}	# religia → true: gracz ją zaatakował (wojna, kaznodzieje, interdykt), więc nie wiąże jej wobec niego NPC_GRACE_TURNS
 
 var game_outcome: GameOutcome = null
@@ -65,9 +65,10 @@ func advance_turn() -> void:
 func is_game_over() -> bool:
 	return game_outcome != null
 
-func record_event(kind: String, from_id: String, to_id: String, province_id: String = "", amount: int = 0) -> void:
+func record_event(kind: String, from_id: String, to_id: String, province_id: String = "", amount: int = 0,
+		third_id: String = "") -> void:
 	turn_events.append({"kind": kind, "from_id": from_id, "to_id": to_id, "province_id": province_id,
-		"amount": amount, "turn": current_turn})
+		"amount": amount, "third_id": third_id, "turn": current_turn})
 
 func reset() -> void:
 	# Zeruje wszystkie pola do stanu sprzed initialize(). Wywoływane przez GameOverDialog
diff --git a/scripts/engine/SupportManager.gd b/scripts/engine/SupportManager.gd
new file mode 100644
index 0000000..60fcf2f
--- /dev/null
+++ b/scripts/engine/SupportManager.gd
@@ -0,0 +1,96 @@
+class_name SupportManager
+extends RefCounted
+
+# Wsparcie w cudzej wojnie: sojusznicy zaatakowanego i członkowie koalicji (spec 23, etap 7b).
+# Kto komu pomaga, zapisuje War; siłę wsparcia dolicza WarManager.win_chance.
+
+const SHARE := 0.30				# część siły wspierającego
+const SHARE_WITHOUT_CONTACT := 0.15	# gdy nie styka się z żadną z walczących stron
+const MAX_SUPPORT := 1.0		# wsparcie najwyżej podwaja siłę strony
+const WEARINESS_PER_TURN := 1.0
+const WEARINESS_LIMIT := 60.0	# od tego zmęczenia nikt nie wspiera ani nie przyjmuje wezwania
+const TENSION_INCREASE := 10.0	# raz na wojnę, z przeciwnikiem wspieranej strony
+
+# Kto wspiera tę stronę, każdy raz, także gdy jest i sojusznikiem, i członkiem koalicji.
+func supporters(war: War, side_id: String) -> Array[String]:
+	var result: Array[String] = []
+	if side_id == war.defender_id:
+		result.assign(war.ally_supporters)
+	for id: String in war.coalition_supporters:
+		if war.coalition_supporters[id] == side_id and not result.has(id):
+			result.append(id)
+	return result
+
+func is_supporting(state: Node, religion_id: String) -> bool:
+	return state.active_wars.any(func(war: War) -> bool: return war.is_supported_by(religion_id))
+
+func is_tired(religion: Religion) -> bool:
+	return religion.war_weariness >= WEARINESS_LIMIT
+
+# Kto pomaga tej stronie w walce o tę prowincję. Sojusznik tylko na własnej ziemi obrońcy, koalicja wszędzie.
+func helpers(war: War, side_id: String, province: Province) -> Array[String]:
+	return supporters(war, side_id).filter(func(id: String) -> bool:
+		return war.coalition_supporters.has(id) or province.owner == war.defender_id)
+
+# Siła dokładana do `own_strength` tej strony. Teren jej nie zwiększa: dostaje go tylko ten, kto trzyma prowincję.
+func support_strength(war: War, side_id: String, province: Province, own_strength: float, state: Node) -> float:
+	var wm := WarManager.new()
+	var total := 0.0
+	for id: String in helpers(war, side_id, province):
+		total += share(war, id, state) * wm.compute_army_strength(state.get_religion(id), null, war, state)
+	return minf(total, own_strength * MAX_SUPPORT)
+
+func share(war: War, religion_id: String, state: Node) -> float:
+	var dm := DiplomacyManager.new()
+	for side_id: String in [war.attacker_id, war.defender_id]:
+		if dm.has_contact(state, religion_id, side_id):
+			return SHARE
+	return SHARE_WITHOUT_CONTACT
+
+func add(state: Node, war: War, religion_id: String, side_id: String, as_ally: bool) -> void:
+	var is_new := not war.is_supported_by(religion_id)
+	if not as_ally:
+		war.coalition_supporters[religion_id] = side_id
+	elif not war.ally_supporters.has(religion_id):
+		war.ally_supporters.append(religion_id)
+	if not is_new:
+		return
+	var enemy := war.other_side(side_id)
+	state.record_event("support_given", religion_id, side_id, "", 0, enemy)
+	# Kto stracił więź i wrócił do tej wojny w innej roli, drugi raz napięcia nie podnosi.
+	var pair := "%s>%s" % [religion_id, enemy]
+	if war.tension_raised.has(pair):
+		return
+	war.tension_raised.append(pair)
+	var rel := DiplomacyManager.new().get_or_create_relation(state, religion_id, enemy)
+	rel.military_tension = clampf(rel.military_tension + TENSION_INCREASE, 0.0, 100.0)
+
+# Wołane raz na turę, po zmęczeniu walczących. Wyczerpany wycofuje się bez kary i w tej wojnie już nie wraca.
+func tire(state: Node) -> void:
+	for war: War in state.active_wars:
+		for religion: Religion in state.all_religions():
+			if war.is_supported_by(religion.id):
+				religion.war_weariness = clampf(religion.war_weariness + WEARINESS_PER_TURN, 0.0, 100.0)
+	for war: War in state.active_wars:
+		for side_id: String in [war.attacker_id, war.defender_id]:
+			for id: String in supporters(war, side_id):
+				if is_tired(state.get_religion(id)):
+					war.drop_supporter(id)
+					war.withdrawn.append(id)
+					state.record_event("support_ended", id, side_id, "", 0, war.other_side(side_id))
+
+# Zerwany sojusz kończy pomoc sojusznika po obu stronach; pomoc z koalicji zostaje.
+func end_allied_support(state: Node, a_id: String, b_id: String) -> void:
+	for war: War in state.active_wars:
+		if war.defender_id == a_id:
+			war.ally_supporters.erase(b_id)
+		elif war.defender_id == b_id:
+			war.ally_supporters.erase(a_id)
+
+# Pokonana religia nikogo nie wspiera i nikt nie wspiera jej.
+func on_defeat(state: Node, religion_id: String) -> void:
+	for war: War in state.active_wars:
+		war.drop_supporter(religion_id)
+		if war.has_side(religion_id):
+			for id: String in supporters(war, religion_id):
+				war.drop_supporter(id)
diff --git a/scripts/engine/SupportManager.gd.uid b/scripts/engine/SupportManager.gd.uid
new file mode 100644
index 0000000..8ef0657
--- /dev/null
+++ b/scripts/engine/SupportManager.gd.uid
@@ -0,0 +1 @@
+uid://dnfsp68iqotsa
diff --git a/scripts/engine/TurnManager.gd b/scripts/engine/TurnManager.gd
index 8d4eb14..1bf4429 100644
--- a/scripts/engine/TurnManager.gd
+++ b/scripts/engine/TurnManager.gd
@@ -294,10 +294,11 @@ func _apply_believer_exodus(state: Node) -> void:
 
 # Przed naliczeniem zmęczenia: wojna kończąca się w tej turze jeszcze nie daje odpoczynku.
 func _decay_war_weariness(state: Node) -> void:
+	var sm := SupportManager.new()
 	for religion: Religion in state.all_religions():
 		var at_war: bool = state.active_wars.any(func(war: War) -> bool:
 			return war.attacker_id == religion.id or war.defender_id == religion.id)
-		if not at_war:
+		if not at_war and not sm.is_supporting(state, religion.id):
 			religion.war_weariness = maxf(0.0, religion.war_weariness - WarManager.PEACE_WEARINESS_DECAY_PER_TURN)
 
 # Przed wypowiedzeniami NPC: wojna zaczęta w tym rozliczeniu nie odbiera premii za tę turę. Tura końca wojny daje peace_turns == 0.
@@ -326,6 +327,7 @@ func _process_active_wars(state: Node) -> void:
 			defender.war_weariness = clampf(defender.war_weariness + WarManager.WEARINESS_PER_TURN, 0.0, 100.0)
 		still_active.append(war)
 	state.active_wars = still_active
+	SupportManager.new().tire(state)
 	# Drugi przebieg: force_loss dla stron z weariness >= próg.
 	# Tie-break: atakujący sprawdzany pierwszy (elif), więc przy jednoczesnym przekroczeniu
 	# progu obie strony — atakujący przegrywa. Defender'a excess weariness pozostaje
diff --git a/scripts/engine/VictoryManager.gd b/scripts/engine/VictoryManager.gd
index c122293..f136aaa 100644
--- a/scripts/engine/VictoryManager.gd
+++ b/scripts/engine/VictoryManager.gd
@@ -136,6 +136,7 @@ func check(state: Node) -> void:
 		if defeat_reason != "":
 			religion.defeated_at_turn = state.current_turn
 			religion.defeated_reason = defeat_reason
+			SupportManager.new().on_defeat(state, religion.id)
 
 	# Krok 6: turn limit fallback. Gdy ranking pusty (wszyscy pokonani), wciąż ustaw outcome
 	# z pustym winner_id — inaczej TurnManager wpada w nieskończoną pętlę po TURN_LIMIT.
diff --git a/scripts/engine/War.gd b/scripts/engine/War.gd
index baef256..35be4ad 100644
--- a/scripts/engine/War.gd
+++ b/scripts/engine/War.gd
@@ -13,6 +13,10 @@ extends Resource
 @export var last_strike_turn: Dictionary = {}	# strona → tura ostatniego uderzenia; najwyżej jedno na turę (spec 23)
 @export var resting_until: Dictionary = {}	# strona → tura, od której znowu może uderzyć po wygranej
 @export var next_peace_offer_turn: int = 0	# NPC nie ponawia propozycji graczowi wcześniej
+@export var ally_supporters: Array[String] = []	# sojusznicy, którzy pomagają obrońcy (spec 23, etap 7b)
+@export var coalition_supporters: Dictionary = {}	# członek koalicji → wspierana strona wojny
+@export var withdrawn: Array[String] = []	# wspierali, ale wyczerpali się; w tej wojnie już nie wracają
+@export var tension_raised: Array[String] = []	# "wspierający>przeciwnik": pomoc podnosi napięcie raz na wojnę
 @export var outcome: String = ""			# "" | WIN | LOSS | DRAW (po ENDED)
 
 func has_side(religion_id: String) -> bool:
@@ -22,6 +26,13 @@ func has_side(religion_id: String) -> bool:
 func other_side(religion_id: String) -> String:
 	return defender_id if religion_id == attacker_id else attacker_id
 
+func is_supported_by(religion_id: String) -> bool:
+	return ally_supporters.has(religion_id) or coalition_supporters.has(religion_id)
+
+func drop_supporter(religion_id: String) -> void:
+	ally_supporters.erase(religion_id)
+	coalition_supporters.erase(religion_id)
+
 # Lista prowincji zajętych przez tę stronę, do odczytu i zmiany. Może zawierać już nieaktualne;
 # okupację sprawdza WarManager.provinces_occupied_by. Tylko dla strony wojny (has_side).
 func taken_by(religion_id: String) -> Array[String]:
diff --git a/scripts/engine/WarManager.gd b/scripts/engine/WarManager.gd
index d901a70..e7f5ef2 100644
--- a/scripts/engine/WarManager.gd
+++ b/scripts/engine/WarManager.gd
@@ -354,6 +354,8 @@ func _end_war(war: War, outcome: String, loser_id: String, taker_id: String, ann
 	war.state = "ENDED"
 	war.outcome = outcome
 	state.active_wars.erase(war)
+	war.ally_supporters.clear()
+	war.coalition_supporters.clear()
 	DiplomacyManager.new().get_or_create_relation(state, war.attacker_id, war.defender_id).war_ended_turn = state.current_turn
 	for offer: PeaceOffer in state.pending_peace_offers.duplicate():
 		if offer.war == war:
@@ -540,11 +542,16 @@ func recapture_war(religion_id: String, province_id: String, state: Node) -> War
 
 func win_chance(war: War, striker_id: String, province_id: String, state: Node) -> float:
 	var target: Province = state.province_graph.get_province(province_id)
-	var strike := compute_army_strength(state.get_religion(striker_id), target, war, state)
-	var defense := compute_army_strength(state.get_religion(war.other_side(striker_id)), target, war, state)
+	var strike := _side_strength(war, striker_id, target, state)
+	var defense := _side_strength(war, war.other_side(striker_id), target, state)
 	var total := strike + defense
 	return 0.5 if total <= 0.0 else strike / total
 
+# Własna siła strony razem ze wsparciem sojuszników i koalicji.
+func _side_strength(war: War, side_id: String, target: Province, state: Node) -> float:
+	var own := compute_army_strength(state.get_religion(side_id), target, war, state)
+	return own + SupportManager.new().support_strength(war, side_id, target, own, state)
+
 # rng == null: globalny randf(); testy i AI podają własny, seedowany.
 func attack_province(war: War, striker_id: String, province_id: String, state: Node, rng: RandomNumberGenerator = null) -> Dictionary:
 	# Bez tego stara okupacja mogłaby wrócić, gdy okupuje już druga strona.
diff --git a/scripts/ui/TurnSummary.gd b/scripts/ui/TurnSummary.gd
index 645e607..efebf28 100644
--- a/scripts/ui/TurnSummary.gd
+++ b/scripts/ui/TurnSummary.gd
@@ -6,7 +6,8 @@ extends RefCounted
 # Misjonarzy między NPC nie ma na liście: zmieniają tylko zaufanie, a powtarzaliby się co kilka tur.
 # Okupacji i odbić między NPC też nie: w długiej wojnie byłyby co turę, a granice zmienia dopiero aneksja.
 const WORLD_KINDS: Array[String] = ["war_declared", "annexed", "converted", "schism", "alliance_made", "alliance_broken",
-	"council_held", "vassalage_accepted", "vassalage_renounced", "vassal_released", "vassal_revolt"]
+	"council_held", "vassalage_accepted", "vassalage_renounced", "vassal_released", "vassal_revolt",
+	"support_given", "support_ended"]
 
 static func build(state: Node) -> Dictionary:
 	var own: Array[String] = []
@@ -16,6 +17,8 @@ static func build(state: Node) -> Dictionary:
 			_append(own, _text_from_player(event, state))
 		elif event["to_id"] == state.player_religion_id:
 			_append(own, _text_to_player(event, state))
+		elif event["third_id"] == state.player_religion_id:
+			_append(own, _text_against_player(event, state))
 		elif event["kind"] in WORLD_KINDS:
 			_append(world, _world_text(event, state))
 	return {} if own.is_empty() and world.is_empty() else {"own": own, "world": world}
@@ -50,6 +53,8 @@ static func _text_from_player(event: Dictionary, state: Node) -> String:
 		"vassalage_accepted": return "Uznajesz zwierzchnictwo, patron: %s." % other
 		"vassalage_renounced": return "Wypowiadasz zwierzchnictwo, dawny patron: %s." % other
 		"vassal_released": return "Zwalniasz wasala: %s." % other
+		"support_given": return "Wspierasz w wojnie: %s (przeciwnik: %s)." % [other, _third(event, state)]
+		"support_ended": return "Zmęczenie kończy Twoje wsparcie w wojnie: %s (przeciwnik: %s)." % [other, _third(event, state)]
 		"war_prestige": return "Prestiż za wynik wojny: %+d (przeciwnik: %s)." % [event["amount"], other]
 	return _unknown_kind(event)
 
@@ -80,9 +85,20 @@ static func _text_to_player(event: Dictionary, state: Node) -> String:
 		"vassalage_accepted": return "Twój nowy wasal: %s." % other
 		"vassalage_renounced": return "Wasal wypowiada Ci zwierzchnictwo: %s." % other
 		"vassal_released": return "Patron zwalnia Cię z zależności: %s." % other
+		"support_given": return "W wojnie wspiera Cię: %s (przeciwnik: %s)." % [other, _third(event, state)]
+		"support_ended": return "Zmęczony wojną przestaje Cię wspierać: %s (przeciwnik: %s)." % [other, _third(event, state)]
 		"war_prestige": return ""	# prestiż przeciwnika; własna zmiana ma osobne zdarzenie
 	return _unknown_kind(event)
 
+# Gracz jest przeciwnikiem wspieranej strony (third_id).
+static func _text_against_player(event: Dictionary, state: Node) -> String:
+	var helper := _religion(event["from_id"], state)
+	var side := _religion(event["to_id"], state)
+	match event["kind"]:
+		"support_given": return "W wojnie przeciw Tobie pomaga: %s (wspiera: %s)." % [helper, side]
+		"support_ended": return "W wojnie przeciw Tobie przestaje pomagać: %s (dotąd po stronie: %s)." % [helper, side]
+	return _unknown_kind(event)
+
 # Po klęsce i po rozstrzygnięciu gry na mapie nie da się już nic odbić. Tekst jest warunkowy, bo powstaje przed decyzją
 # w okienku pokoju (po aneksji nie ma czego odbijać), a przy umacnianiu odbić da się dopiero później.
 static func _recapture_hint(state: Node) -> String:
@@ -108,6 +124,8 @@ static func _world_text(event: Dictionary, state: Node) -> String:
 		"vassalage_renounced": return "Wypowiedziane zwierzchnictwo, dawny wasal: %s, dawny patron: %s." % [from_name, to_name]
 		"vassal_released": return "Zwolniony wasal: %s, dawny patron: %s." % [to_name, from_name]
 		"vassal_revolt": return "Bunt wasala: %s, dawny patron: %s." % [from_name, to_name]
+		"support_given": return "Wsparcie w wojnie, pomaga: %s, wspierana strona: %s, przeciwnik: %s." % [from_name, to_name, _third(event, state)]
+		"support_ended": return "Koniec wsparcia ze zmęczenia: %s, wspierana strona: %s." % [from_name, to_name]
 		"schism": return "Schizma, %s. Nowa religia: %s.%s" % [from_name, to_name, _seceded(event["to_id"], state)]
 	return _unknown_kind(event)
 
@@ -124,5 +142,8 @@ static func _seceded(child_id: String, state: Node) -> String:
 static func _religion(id: String, state: Node) -> String:
 	return state.get_religion(id).display_name
 
+static func _third(event: Dictionary, state: Node) -> String:
+	return "" if event["third_id"] == "" else _religion(event["third_id"], state)
+
 static func _province(event: Dictionary, state: Node) -> String:
 	return "" if event["province_id"] == "" else UIConstants.province_names([event["province_id"]], state)
```

- [ ] **Step 4:** `TEST` — PASS, 90 / 1345.
- [ ] **Step 5: commit.** `git add scripts/engine/DiplomacyManager.gd scripts/engine/GameState.gd scripts/engine/SupportManager.gd scripts/engine/SupportManager.gd.uid scripts/engine/TurnManager.gd scripts/engine/VictoryManager.gd scripts/engine/War.gd scripts/engine/WarManager.gd scripts/ui/TurnSummary.gd tests/engine/test_war_support.gd tests/engine/test_war_support.gd.uid tests/ui/test_turn_summary.gd`, commit `feat: wsparcie w wojnie: siła, zmęczenie i koniec (spec 23)`.

### Task 4: wezwanie sojuszników

**Files:** Kod: `scripts/engine/AIManager.gd`, `scripts/engine/GameState.gd`, `scripts/engine/SupportManager.gd`, `scripts/engine/TurnManager.gd`, `scripts/engine/WarManager.gd`, `scripts/ui/TurnSummary.gd`. Testy: `tests/engine/test_game_state.gd`, `tests/engine/test_support_calls.gd`, `tests/engine/test_turn_events.gd`, `tests/ui/test_turn_summary.gd`.

`declare_war` wzywa sojuszników zaatakowanego. NPC odpowiada od razu, wezwanie gracza czeka w `pending_support_calls`. Wezwanie bez odpowiedzi to odmowa na początku `process_turn`.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/engine/test_game_state.gd b/tests/engine/test_game_state.gd
index 2bb629d..23198de 100644
--- a/tests/engine/test_game_state.gd
+++ b/tests/engine/test_game_state.gd
@@ -213,6 +213,12 @@ func test_reset_clears_turn_events():
 	gs.reset()
 	assert_eq(gs.turn_events.size(), 0)
 
+func test_reset_clears_pending_support_calls():
+	var gs := _fresh_state()
+	gs.pending_support_calls.append({"war": War.new(), "religion_id": "islam", "side_id": "x", "as_ally": true})
+	gs.reset()
+	assert_eq(gs.pending_support_calls.size(), 0)
+
 func test_reset_clears_pending_condemnations():
 	var gs := _fresh_state()
 	gs.pending_condemnations.append({"from_id": "islam", "target_id": "x"})
diff --git a/tests/engine/test_support_calls.gd b/tests/engine/test_support_calls.gd
new file mode 100644
index 0000000..02f0b68
--- /dev/null
+++ b/tests/engine/test_support_calls.gd
@@ -0,0 +1,223 @@
+extends GutTest
+
+# Spec 23 etap 7b: wezwanie sojuszników zaatakowanego.
+const GameStateScript := preload("res://scripts/engine/GameState.gd")
+const SLAVS := "slavic_paganism"
+const EAST := "eastern_christianity"
+const WEST := "western_christianity"
+const COPTS := "coptic_christianity"
+const ISLAM := "islam"
+
+var wm := WarManager.new()
+var dm := DiplomacyManager.new()
+var sm := SupportManager.new()
+
+func _state(player_id: String = ISLAM) -> Node:
+	var gs: Node = GameStateScript.new()
+	autofree(gs)
+	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
+	gs.initialize(player_id, ReligionLoader.with_provinces(
+		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
+	for religion: Religion in gs.all_religions():
+		religion.prestige = 100
+	return gs
+
+func _ally(gs: Node, a: String, b: String) -> RelationState:
+	var rel := dm.get_or_create_relation(gs, a, b)
+	rel.alliance_active = true
+	return rel
+
+func _declare(gs: Node) -> War:
+	var war := wm.declare_war(SLAVS, EAST, "border_dispute", gs)
+	assert_not_null(war)
+	return war
+
+func _events(gs: Node, kind: String) -> Array:
+	return gs.turn_events.filter(func(e: Dictionary) -> bool: return e["kind"] == kind).map(
+		func(e: Dictionary) -> Array: return [e["from_id"], e["to_id"], e["third_id"]])
+
+func test_only_allies_of_the_attacked_are_called() -> void:
+	var gs := _state()
+	_ally(gs, WEST, EAST)
+	_ally(gs, COPTS, WEST)	# sojusznik sojusznika
+	_ally(gs, "zoroastrianism", SLAVS)	# sojusznik napastnika
+	var war := _declare(gs)
+	assert_eq(sm.supporters(war, EAST), [WEST] as Array[String])
+	assert_eq(sm.supporters(war, SLAVS), [] as Array[String])
+	assert_eq(_events(gs, "support_given"), [[WEST, EAST, SLAVS]])
+
+func test_every_way_of_declaring_a_war_calls_the_allies() -> void:
+	for cb: String in ["border_dispute", "rewanz", "dzihad"]:
+		var gs := _state()
+		var slavs: Religion = gs.get_religion(SLAVS)
+		_ally(gs, WEST, EAST)
+		slavs.interdict_grievance_from_id = EAST
+		slavs.interdict_grievance_until = gs.current_turn + 5
+		slavs.axes = {"A": 50.0, "B": 50.0, "C": 5.0, "D": 95.0}
+		var war := wm.declare_war(SLAVS, EAST, cb, gs)
+		assert_not_null(war, cb)
+		if war != null:
+			assert_eq(sm.supporters(war, EAST), [WEST] as Array[String], cb)
+
+func test_a_tired_or_bound_npc_refuses_and_loses_the_alliance() -> void:
+	for why: String in ["tired", "ally", "vassal", "patron"]:
+		var gs := _state()
+		var rel := _ally(gs, WEST, EAST)
+		var tension := rel.military_tension
+		match why:
+			"tired": gs.get_religion(WEST).war_weariness = SupportManager.WEARINESS_LIMIT
+			"ally": _ally(gs, WEST, SLAVS)
+			"vassal": gs.get_religion(WEST).suzerain_id = SLAVS
+			"patron": gs.get_religion(SLAVS).suzerain_id = WEST
+		var war := _declare(gs)
+		assert_eq(sm.supporters(war, EAST), [] as Array[String], why)
+		assert_false(rel.alliance_active, why)
+		assert_eq(gs.get_religion(WEST).prestige, 100 - DiplomacyManager.BREAK_ALLIANCE_PRESTIGE_LOSS, why)
+		assert_eq(rel.military_tension, tension + DiplomacyManager.BREAK_ALLIANCE_TENSION_INCREASE, why)
+		assert_eq(_events(gs, "support_refused"), [[WEST, EAST, SLAVS]], why)
+
+func test_a_defeated_ally_is_not_called() -> void:
+	var gs := _state()
+	var rel := _ally(gs, WEST, EAST)
+	gs.get_religion(WEST).defeated_at_turn = 1
+	var war := _declare(gs)
+	assert_eq(sm.supporters(war, EAST), [] as Array[String])
+	assert_true(rel.alliance_active, "to nie odmowa")
+
+func test_an_alliance_made_during_the_war_gives_no_help() -> void:
+	var gs := _state()
+	var war := _declare(gs)
+	_ally(gs, WEST, EAST)
+	assert_eq(sm.supporters(war, EAST), [] as Array[String])
+	assert_eq(gs.pending_support_calls.size(), 0)
+
+# === Gracz ===
+
+func _call_to_player(gs: Node) -> Dictionary:
+	_ally(gs, WEST, EAST)
+	var war := _declare(gs)
+	assert_eq(sm.supporters(war, EAST), [] as Array[String], "bez zgody gracza nic")
+	assert_eq(gs.pending_support_calls.size(), 1)
+	assert_eq(_events(gs, "support_called"), [[EAST, WEST, SLAVS]])
+	return gs.pending_support_calls[0]
+
+func test_the_player_decides() -> void:
+	for helps: bool in [true, false]:
+		var gs := _state(WEST)
+		var offer := _call_to_player(gs)
+		assert_true(sm.answer(gs, offer, helps))
+		assert_eq(gs.pending_support_calls.size(), 0)
+		assert_eq(sm.supporters(offer["war"], EAST).size(), 1 if helps else 0)
+		assert_eq(dm.find_relation(gs, WEST, EAST).alliance_active, helps)
+		assert_eq(gs.get_religion(WEST).prestige, 100 if helps else 90)
+		assert_false(sm.answer(gs, offer, helps), "drugi raz nic")
+
+func _second_war(gs: Node) -> War:
+	var war := wm.declare_war(ISLAM, EAST, "border_dispute", gs)
+	assert_not_null(war)
+	return war
+
+func test_refusing_the_second_call_also_ends_the_help_in_the_first_war() -> void:
+	var gs := _state(WEST)
+	var first := _call_to_player(gs)
+	assert_true(sm.answer(gs, first, true))
+	var second := _second_war(gs)
+	assert_eq(sm.supporters(first["war"], EAST), [WEST] as Array[String])
+	assert_true(sm.answer(gs, gs.pending_support_calls[0], false))
+	assert_eq(sm.supporters(first["war"], EAST), [] as Array[String], "nie ma już sojuszu, z którego wynikała pomoc")
+	assert_eq(sm.supporters(second, EAST), [] as Array[String])
+	assert_eq(gs.get_religion(WEST).prestige, 100 - DiplomacyManager.BREAK_ALLIANCE_PRESTIGE_LOSS)
+
+func test_refusing_one_of_two_calls_removes_the_other_with_one_penalty() -> void:
+	var gs := _state(WEST)
+	var first := _call_to_player(gs)
+	_second_war(gs)
+	assert_eq(gs.pending_support_calls.size(), 2)
+	assert_true(sm.answer(gs, first, false))
+	assert_eq(gs.pending_support_calls.size(), 0)
+	assert_eq(gs.get_religion(WEST).prestige, 100 - DiplomacyManager.BREAK_ALLIANCE_PRESTIGE_LOSS)
+	assert_eq(_events(gs, "support_refused"), [[WEST, EAST, SLAVS]])
+
+func test_a_tired_player_can_only_refuse() -> void:
+	var gs := _state(WEST)
+	var offer := _call_to_player(gs)
+	gs.get_religion(WEST).war_weariness = SupportManager.WEARINESS_LIMIT
+	assert_false(sm.can_accept(gs, offer))
+	assert_false(sm.answer(gs, offer, true))
+	assert_eq(gs.pending_support_calls.size(), 1, "wezwanie nadal czeka")
+	assert_true(sm.answer(gs, offer, false))
+
+func test_a_call_without_a_reason_disappears_without_a_penalty() -> void:
+	for how: String in ["peace", "alliance", "defeat", "ally_defeat", "game_over"]:
+		var gs := _state(WEST)
+		var offer := _call_to_player(gs)
+		match how:
+			"peace": wm.conclude_peace(offer["war"], {}, gs)
+			"alliance": dm.break_alliance(gs, EAST, WEST)
+			"defeat":
+				gs.get_religion(WEST).defeated_at_turn = 1
+				sm.on_defeat(gs, WEST)
+			"ally_defeat":
+				gs.get_religion(EAST).defeated_at_turn = 1
+				sm.on_defeat(gs, EAST)
+			"game_over": gs.game_outcome = GameOutcome.new()
+		var prestige: int = gs.get_religion(WEST).prestige
+		assert_false(sm.is_call_valid(gs, offer), how)
+		assert_false(sm.answer(gs, offer, false), how)
+		assert_eq(gs.pending_support_calls.size(), 0, how)
+		assert_eq(gs.get_religion(WEST).prestige, prestige, how)
+
+class IdleAI extends AIManager:
+	func should_dispatch_scholar(_religion: Religion) -> bool:
+		return false
+	func should_preach(_religion: Religion) -> bool:
+		return false
+	func should_attack_in_war(_striker: Religion, _war: War) -> bool:
+		return false
+	func choose_war_target(_state: Node, _attacker: Religion, _only_id: String = "") -> Dictionary:
+		return {}
+	func should_start_diplomacy() -> bool:
+		return false
+
+func _turn(gs: Node) -> void:
+	var tm := TurnManager.new()
+	tm.set_ai_override(IdleAI.new())
+	tm.process_turn(gs)
+
+# UI nie pozwala zakończyć tury bez odpowiedzi; tak kończy się tylko partia bez okienek.
+func test_a_call_left_without_an_answer_counts_as_a_refusal() -> void:
+	var gs := _state(WEST)
+	var offer := _call_to_player(gs)
+	_turn(gs)
+	assert_eq(gs.pending_support_calls.size(), 0)
+	assert_false(dm.find_relation(gs, WEST, EAST).alliance_active)
+	assert_eq(sm.supporters(offer["war"], EAST), [] as Array[String])
+	assert_eq(_events(gs, "support_refused"), [[WEST, EAST, SLAVS]], "widać w podsumowaniu")
+
+class StrikingAI extends IdleAI:
+	func should_attack_in_war(_striker: Religion, _war: War) -> bool:
+		return true
+	func choose_war_target(_state: Node, attacker: Religion, _only_id: String = "") -> Dictionary:
+		return {"defender_id": EAST, "cb": "border_dispute"} if attacker.id == SLAVS else {}
+
+# NPC wypowiada wojnę po bitwach tej tury, więc wezwany gracz odpowiada, zanim padnie pierwsze uderzenie.
+func test_the_player_answers_before_the_first_strike() -> void:
+	var gs := _state(WEST)
+	_ally(gs, WEST, EAST)
+	gs.current_turn = TurnManager.NPC_GRACE_TURNS + 1
+	var tm := TurnManager.new()
+	tm.set_ai_override(StrikingAI.new())
+	tm.process_turn(gs)
+	assert_eq(gs.pending_support_calls.size(), 1)
+	assert_eq(gs.active_wars[0].last_strike_turn, {})
+	assert_true(sm.answer(gs, gs.pending_support_calls[0], true))
+
+func test_answers_from_the_players_turn_survive_until_the_summary() -> void:
+	var gs := _state(SLAVS)
+	_ally(gs, WEST, EAST)
+	_ally(gs, COPTS, EAST)
+	gs.get_religion(COPTS).war_weariness = 70.0
+	_declare(gs)
+	_turn(gs)
+	assert_eq(_events(gs, "support_given"), [[WEST, EAST, SLAVS]])
+	assert_eq(_events(gs, "support_refused"), [[COPTS, EAST, SLAVS]])
diff --git a/tests/engine/test_support_calls.gd.uid b/tests/engine/test_support_calls.gd.uid
new file mode 100644
index 0000000..8a461cb
--- /dev/null
+++ b/tests/engine/test_support_calls.gd.uid
@@ -0,0 +1 @@
+uid://bek0cmq368oe
diff --git a/tests/engine/test_turn_events.gd b/tests/engine/test_turn_events.gd
index 2272f31..f7dd057 100644
--- a/tests/engine/test_turn_events.gd
+++ b/tests/engine/test_turn_events.gd
@@ -125,7 +125,7 @@ func test_the_players_own_diplomacy_waits_for_the_next_summary() -> void:
 	var tm := TurnManager.new()
 	tm.set_ai_override(QuietAI.new())
 	for kind: String in ["alliance_made", "council_held", "alliance_broken", "vassalage_accepted",
-			"vassalage_renounced", "vassal_released"]:
+			"vassalage_renounced", "vassal_released", "support_given", "support_refused"]:
 		gs.turn_events.clear()
 		gs.record_event(kind, "islam", EAST)
 		gs.record_event("missionaries_sent", "islam", EAST)
diff --git a/tests/ui/test_turn_summary.gd b/tests/ui/test_turn_summary.gd
index 5ec0437..4036262 100644
--- a/tests/ui/test_turn_summary.gd
+++ b/tests/ui/test_turn_summary.gd
@@ -112,7 +112,7 @@ func test_every_event_kind_has_a_text() -> void:
 			"scholar_returned", "scholar_fruitless", "vassal_revolt", "preachers_sent", "preachers_suppressed",
 			"interdict", "condemnation_joined", "alliance_made", "council_held", "missionaries_sent", "alliance_broken",
 			"vassalage_accepted", "vassalage_renounced", "vassal_released", "occupied", "recaptured",
-			"support_given", "support_ended"]:
+			"support_called", "support_given", "support_refused", "support_ended"]:
 		for ids: Array in [[EAST, WEST], [WEST, EAST]]:
 			state.turn_events.clear()
 			state.record_event(kind, ids[0], ids[1], "karthago")
@@ -124,7 +124,7 @@ func test_every_event_kind_has_a_text() -> void:
 # Trzecia strona to przeciwnik wspieranego: gdy jest nim gracz, zdarzenie należy do jego spraw.
 func test_support_names_all_three_sides() -> void:
 	var state := _state(EAST)
-	for kind: String in ["support_given", "support_ended"]:
+	for kind: String in ["support_given", "support_refused", "support_ended"]:
 		for row: Array in [[EAST, WEST, "islam", "own"], [WEST, EAST, "islam", "own"], [WEST, "islam", EAST, "own"],
 				[WEST, "islam", "slavic_paganism", "world"]]:
 			state.turn_events.clear()
```

- [ ] **Step 2: FAIL.** `godot --headless --path . --import`, potem pliki z listy. Oczekiwane: nie przechodzi 16 testów: 12 z 13 w `test_support_calls.gd`, `test_reset_clears_pending_support_calls`, `test_the_players_own_diplomacy_waits_for_the_next_summary`, `test_every_event_kind_has_a_text` i `test_support_names_all_three_sides`. Powody: nikt nie wspiera (pusta lista zamiast `["western_christianity"]`) i brak pola `pending_support_calls`. `test_a_defeated_ally_is_not_called` przechodzi od razu, bo jeszcze nikt nikogo nie wzywa.

- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/AIManager.gd b/scripts/engine/AIManager.gd
index ee3f2a4..17cc195 100644
--- a/scripts/engine/AIManager.gd
+++ b/scripts/engine/AIManager.gd
@@ -149,6 +149,11 @@ func choose_war_target(state: Node, attacker: Religion, only_id: String = "") ->
 		return {}
 	return {"defender_id": best_target_id, "cb": cbs[0]}
 
+# Spec 23 etap 7b: NPC pomaga, chyba że jest zmęczony wojną albo związany z przeciwnikiem. Bez losowania, więc
+# prognoza w UI pokazuje to, co NPC naprawdę zrobi.
+static func accepts_support_call(state: Node, npc: Religion, enemy_id: String) -> bool:
+	return not SupportManager.new().is_tired(npc) and not DiplomacyManager.new().has_bond(state, npc.id, enemy_id)
+
 func should_offer_peace(war: War, npc_id: String, state: Node) -> bool:
 	# Kto okupuje, od razu żąda aneksji; pozostali i religia już pokonana proszą o biały pokój dopiero ze zmęczenia.
 	if war.state == "ENDED":
diff --git a/scripts/engine/GameState.gd b/scripts/engine/GameState.gd
index fa4efa5..a7c3f59 100644
--- a/scripts/engine/GameState.gd
+++ b/scripts/engine/GameState.gd
@@ -12,6 +12,7 @@ var active_wars: Array[War] = []
 var pending_defeat_events: Array[DefeatEvent] = []
 var pending_peace_offers: Array[PeaceOffer] = []	# od NPC do gracza; ważne do najbliższego End Turn
 var pending_condemnations: Array[Dictionary] = []	# {from_id: autor, target_id: potępiony}; do najbliższego End Turn
+var pending_support_calls: Array[Dictionary] = []	# wezwania do wsparcia (opis pól w SupportManager); bez odpowiedzi do End Turn = odmowa
 var pending_proposals: Array[Dictionary] = []	# sojusz, sobór albo patronat od NPC (opis pól w ProposalManager); do najbliższego End Turn
 var next_proposal_turn: int = 0	# wcześniej żaden NPC nie zwróci się do gracza z propozycją
 var proposal_refused_until: Dictionary = {}	# religia, której gracz odmówił → tura, od której znowu może proponować
@@ -88,6 +89,7 @@ func reset() -> void:
 	pending_defeat_events.clear()
 	pending_peace_offers.clear()
 	pending_condemnations.clear()
+	pending_support_calls.clear()
 	pending_proposals.clear()
 	next_proposal_turn = 0
 	proposal_refused_until.clear()
diff --git a/scripts/engine/SupportManager.gd b/scripts/engine/SupportManager.gd
index 60fcf2f..a7fa098 100644
--- a/scripts/engine/SupportManager.gd
+++ b/scripts/engine/SupportManager.gd
@@ -3,6 +3,8 @@ extends RefCounted
 
 # Wsparcie w cudzej wojnie: sojusznicy zaatakowanego i członkowie koalicji (spec 23, etap 7b).
 # Kto komu pomaga, zapisuje War; siłę wsparcia dolicza WarManager.win_chance.
+# Wezwanie to słownik {war, religion_id: wezwany, side_id: komu ma pomóc, as_ally}. NPC odpowiada od razu,
+# a do gracza trafia przez GameState.pending_support_calls.
 
 const SHARE := 0.30				# część siły wspierającego
 const SHARE_WITHOUT_CONTACT := 0.15	# gdy nie styka się z żadną z walczących stron
@@ -47,6 +49,70 @@ func share(war: War, religion_id: String, state: Node) -> float:
 			return SHARE
 	return SHARE_WITHOUT_CONTACT
 
+# Kogo wezwać po wypowiedzeniu tej wojny. Tylko odczyt, także dla prognozy przed wypowiedzeniem.
+func callees(state: Node, war: War) -> Array[Dictionary]:
+	var dm := DiplomacyManager.new()
+	var result: Array[Dictionary] = []
+	for religion: Religion in state.all_religions():
+		if religion.defeated_at_turn != -1 or war.has_side(religion.id):
+			continue
+		var rel := dm.find_relation(state, religion.id, war.defender_id)
+		if rel != null and rel.alliance_active:
+			result.append({"war": war, "religion_id": religion.id, "side_id": war.defender_id, "as_ally": true})
+	return result
+
+func call_supporters(state: Node, war: War) -> void:
+	for offer: Dictionary in callees(state, war):
+		var religion: Religion = state.get_religion(offer["religion_id"])
+		if religion.id == state.player_religion_id:
+			state.pending_support_calls.append(offer)
+			state.record_event("support_called", offer["side_id"], religion.id, "", 0, enemy_id(offer))
+		else:
+			_settle(state, offer, AIManager.accepts_support_call(state, religion, enemy_id(offer)))
+
+func enemy_id(offer: Dictionary) -> String:
+	return offer["war"].other_side(offer["side_id"])
+
+# false = wojna, sojusz albo któraś ze stron zniknęły przed odpowiedzią.
+func is_call_valid(state: Node, offer: Dictionary) -> bool:
+	return state.pending_support_calls.has(offer) and not state.is_game_over()
+
+# Zmęczony gracz może tylko odmówić, tak jak NPC.
+func can_accept(state: Node, offer: Dictionary) -> bool:
+	return is_call_valid(state, offer) and not is_tired(state.get_religion(offer["religion_id"]))
+
+func answer(state: Node, offer: Dictionary, accept: bool) -> bool:
+	var valid := is_call_valid(state, offer)
+	if valid and accept and not can_accept(state, offer):
+		return false
+	state.pending_support_calls.erase(offer)
+	if valid:
+		_settle(state, offer, accept)
+	return valid
+
+# Początek rozliczenia tury: wezwanie bez odpowiedzi to odmowa. UI nie pozwala zakończyć tury przed odpowiedzią.
+func refuse_unanswered(state: Node) -> void:
+	for offer: Dictionary in state.pending_support_calls.duplicate():
+		answer(state, offer, false)
+
+func _settle(state: Node, offer: Dictionary, accept: bool) -> void:
+	if accept:
+		add(state, offer["war"], offer["religion_id"], offer["side_id"], true)
+		return
+	state.record_event("support_refused", offer["religion_id"], offer["side_id"], "", 0, enemy_id(offer))
+	DiplomacyManager.new().break_alliance(state, offer["religion_id"], offer["side_id"])
+
+# Usuwa wezwania, które straciły sens: to nie odmowa.
+func _drop_calls(state: Node, is_void: Callable) -> void:
+	state.pending_support_calls.assign(state.pending_support_calls.filter(
+		func(offer: Dictionary) -> bool: return not is_void.call(offer)))
+
+# Każdy koniec wojny (WarManager._end_war).
+func end_war(state: Node, war: War) -> void:
+	war.ally_supporters.clear()
+	war.coalition_supporters.clear()
+	_drop_calls(state, func(offer: Dictionary) -> bool: return offer["war"] == war)
+
 func add(state: Node, war: War, religion_id: String, side_id: String, as_ally: bool) -> void:
 	var is_new := not war.is_supported_by(religion_id)
 	if not as_ally:
@@ -86,6 +152,8 @@ func end_allied_support(state: Node, a_id: String, b_id: String) -> void:
 			war.ally_supporters.erase(b_id)
 		elif war.defender_id == b_id:
 			war.ally_supporters.erase(a_id)
+	_drop_calls(state, func(offer: Dictionary) -> bool:
+		return offer["religion_id"] in [a_id, b_id] and offer["side_id"] in [a_id, b_id])
 
 # Pokonana religia nikogo nie wspiera i nikt nie wspiera jej.
 func on_defeat(state: Node, religion_id: String) -> void:
@@ -94,3 +162,4 @@ func on_defeat(state: Node, religion_id: String) -> void:
 		if war.has_side(religion_id):
 			for id: String in supporters(war, religion_id):
 				war.drop_supporter(id)
+	_drop_calls(state, func(offer: Dictionary) -> bool: return religion_id in [offer["religion_id"], offer["side_id"]])
diff --git a/scripts/engine/TurnManager.gd b/scripts/engine/TurnManager.gd
index 1bf4429..b07dab9 100644
--- a/scripts/engine/TurnManager.gd
+++ b/scripts/engine/TurnManager.gd
@@ -11,7 +11,7 @@ const NPC_GRACE_TURNS := 20	# do tej tury włącznie NPC nie zaczynają wojen, k
 
 # Zdarzenia z tury gracza, które pokazuje najbliższe podsumowanie; pozostałe gracz widział od razu (spec 23).
 const PLAYER_TURN_KINDS: Array[String] = ["war_prestige", "alliance_made", "alliance_broken", "council_held",
-	"vassalage_accepted", "vassalage_renounced", "vassal_released"]
+	"vassalage_accepted", "vassalage_renounced", "vassal_released", "support_given", "support_refused"]
 
 # Plan 18: AI override dla test isolation.
 # Produkcja: _get_ai zwraca świeży AIManager (jak inne managery — per-step).
@@ -34,6 +34,7 @@ func process_turn(state: Node) -> void:
 	state.pending_condemnations.clear()
 	# Bez odpowiedzi zostają tylko propozycje, których warunki zniknęły, zanim gracz je zobaczył: to nie odmowa.
 	state.pending_proposals.clear()
+	SupportManager.new().refuse_unanswered(state)
 	_clear_turn_events(state)
 	_expire_ideas(state)
 	_apply_passive_pressure(state.province_graph)
diff --git a/scripts/engine/WarManager.gd b/scripts/engine/WarManager.gd
index e7f5ef2..066bb29 100644
--- a/scripts/engine/WarManager.gd
+++ b/scripts/engine/WarManager.gd
@@ -223,6 +223,7 @@ func declare_war(attacker_id: String, defender_id: String, cb: String, state: No
 	var rel := dm.get_or_create_relation(state, attacker_id, defender_id)
 	rel.military_tension = clampf(rel.military_tension + DiplomacyManager.DECLARE_WAR_TENSION_INCREASE, 0.0, 100.0)
 	state.record_event("war_declared", attacker_id, defender_id)
+	SupportManager.new().call_supporters(state, war)
 	return war
 
 func compute_army_strength(religion: Religion, target_province: Province, war: War, state: Node) -> float:
@@ -354,8 +355,7 @@ func _end_war(war: War, outcome: String, loser_id: String, taker_id: String, ann
 	war.state = "ENDED"
 	war.outcome = outcome
 	state.active_wars.erase(war)
-	war.ally_supporters.clear()
-	war.coalition_supporters.clear()
+	SupportManager.new().end_war(state, war)
 	DiplomacyManager.new().get_or_create_relation(state, war.attacker_id, war.defender_id).war_ended_turn = state.current_turn
 	for offer: PeaceOffer in state.pending_peace_offers.duplicate():
 		if offer.war == war:
diff --git a/scripts/ui/TurnSummary.gd b/scripts/ui/TurnSummary.gd
index efebf28..2ec2cf3 100644
--- a/scripts/ui/TurnSummary.gd
+++ b/scripts/ui/TurnSummary.gd
@@ -7,7 +7,7 @@ extends RefCounted
 # Okupacji i odbić między NPC też nie: w długiej wojnie byłyby co turę, a granice zmienia dopiero aneksja.
 const WORLD_KINDS: Array[String] = ["war_declared", "annexed", "converted", "schism", "alliance_made", "alliance_broken",
 	"council_held", "vassalage_accepted", "vassalage_renounced", "vassal_released", "vassal_revolt",
-	"support_given", "support_ended"]
+	"support_given", "support_refused", "support_ended"]
 
 static func build(state: Node) -> Dictionary:
 	var own: Array[String] = []
@@ -54,6 +54,8 @@ static func _text_from_player(event: Dictionary, state: Node) -> String:
 		"vassalage_renounced": return "Wypowiadasz zwierzchnictwo, dawny patron: %s." % other
 		"vassal_released": return "Zwalniasz wasala: %s." % other
 		"support_given": return "Wspierasz w wojnie: %s (przeciwnik: %s)." % [other, _third(event, state)]
+		"support_called": return "Wzywasz na pomoc: %s (przeciwnik: %s)." % [other, _third(event, state)]
+		"support_refused": return "Odmawiasz pomocy w wojnie: %s (przeciwnik: %s)." % [other, _third(event, state)]
 		"support_ended": return "Zmęczenie kończy Twoje wsparcie w wojnie: %s (przeciwnik: %s)." % [other, _third(event, state)]
 		"war_prestige": return "Prestiż za wynik wojny: %+d (przeciwnik: %s)." % [event["amount"], other]
 	return _unknown_kind(event)
@@ -86,7 +88,9 @@ static func _text_to_player(event: Dictionary, state: Node) -> String:
 		"vassalage_renounced": return "Wasal wypowiada Ci zwierzchnictwo: %s." % other
 		"vassal_released": return "Patron zwalnia Cię z zależności: %s." % other
 		"support_given": return "W wojnie wspiera Cię: %s (przeciwnik: %s)." % [other, _third(event, state)]
-		"support_ended": return "Zmęczony wojną przestaje Cię wspierać: %s (przeciwnik: %s)." % [other, _third(event, state)]
+		"support_called": return "Wezwanie na pomoc w wojnie: %s (przeciwnik: %s)." % [other, _third(event, state)]
+		"support_refused": return "Odmawia Ci pomocy w wojnie: %s (przeciwnik: %s)." % [other, _third(event, state)]
+		"support_ended": return "Zmęczenie kończy wsparcie dla Ciebie: %s (przeciwnik: %s)." % [other, _third(event, state)]
 		"war_prestige": return ""	# prestiż przeciwnika; własna zmiana ma osobne zdarzenie
 	return _unknown_kind(event)
 
@@ -96,6 +100,7 @@ static func _text_against_player(event: Dictionary, state: Node) -> String:
 	var side := _religion(event["to_id"], state)
 	match event["kind"]:
 		"support_given": return "W wojnie przeciw Tobie pomaga: %s (wspiera: %s)." % [helper, side]
+		"support_refused": return "Odmawia pomocy przeciw Tobie: %s (wezwanie od: %s)." % [helper, side]
 		"support_ended": return "W wojnie przeciw Tobie przestaje pomagać: %s (dotąd po stronie: %s)." % [helper, side]
 	return _unknown_kind(event)
 
@@ -125,6 +130,7 @@ static func _world_text(event: Dictionary, state: Node) -> String:
 		"vassal_released": return "Zwolniony wasal: %s, dawny patron: %s." % [to_name, from_name]
 		"vassal_revolt": return "Bunt wasala: %s, dawny patron: %s." % [from_name, to_name]
 		"support_given": return "Wsparcie w wojnie, pomaga: %s, wspierana strona: %s, przeciwnik: %s." % [from_name, to_name, _third(event, state)]
+		"support_refused": return "Odmowa pomocy w wojnie: %s, wezwanie od: %s, przeciwnik: %s." % [from_name, to_name, _third(event, state)]
 		"support_ended": return "Koniec wsparcia ze zmęczenia: %s, wspierana strona: %s." % [from_name, to_name]
 		"schism": return "Schizma, %s. Nowa religia: %s.%s" % [from_name, to_name, _seceded(event["to_id"], state)]
 	return _unknown_kind(event)
```

- [ ] **Step 4:** `TEST` — PASS, 91 / 1359.
- [ ] **Step 5: commit.** `git add scripts/engine/AIManager.gd scripts/engine/GameState.gd scripts/engine/SupportManager.gd scripts/engine/TurnManager.gd scripts/engine/WarManager.gd scripts/ui/TurnSummary.gd tests/engine/test_game_state.gd tests/engine/test_support_calls.gd tests/engine/test_support_calls.gd.uid tests/engine/test_turn_events.gd tests/ui/test_turn_summary.gd`, commit `feat: wezwanie sojuszników zaatakowanego (spec 23)`.

### Task 5: okienko wezwania

**Files:** Kod: `scripts/engine/SupportManager.gd`, `scripts/ui/DiplomacyTexts.gd`, `scripts/ui/MainShell.gd`, `scripts/ui/dialogs/WarDecisionDialog.gd`. Testy: `tests/ui/test_war_decision_dialog.gd`.

`Pomóż` / `Odmów` z kosztem i skutkiem odmowy. Zmęczony gracz widzi powód i ma tylko `Odmów`. `SupportManager.lost_support` wylicza wojny, w których odmowa zakończy też wcześniejszą pomoc. Okienko nie ma zamknięcia bez wyboru, a `Zakończ turę` jest zablokowane.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/ui/test_war_decision_dialog.gd b/tests/ui/test_war_decision_dialog.gd
index a4f0105..f77cf53 100644
--- a/tests/ui/test_war_decision_dialog.gd
+++ b/tests/ui/test_war_decision_dialog.gd
@@ -615,6 +615,87 @@ func test_an_outdated_proposal_opens_no_dialog() -> void:
 	assert_null(shell._war_dialog)
 	assert_false(shell.is_end_turn_disabled())
 
+# === Spec 23 etap 7b: wezwanie do wsparcia ===
+
+# Napastnik (Słowianie) napada Koptów, sojusznika gracza (Bizancjum).
+func _support_call(state: Node, attacker_id: String = "slavic_paganism") -> War:
+	var rel := DiplomacyManager.new().get_or_create_relation(state, "coptic_christianity", "eastern_christianity")
+	rel.alliance_active = true
+	var war := War.new()
+	war.attacker_id = attacker_id
+	war.defender_id = "coptic_christianity"
+	war.state = "MOBILIZING"
+	state.active_wars.append(war)
+	SupportManager.new().call_supporters(state, war)
+	return war
+
+func test_a_call_says_what_help_and_refusal_mean() -> void:
+	for helps: bool in [true, false]:
+		var state := _state("eastern_christianity")
+		state.get_player_religion().prestige = 100
+		var war := _support_call(state)
+		var shell := await _shell(state)
+		assert_eq(shell._war_dialog.get_node("%TitleLabel").text,
+			"Wezwanie na pomoc: " + state.get_religion("coptic_christianity").display_name)
+		for part: String in [state.get_religion("slavic_paganism").display_name, "30%", "+1 zmęczenia na turę za tę wojnę",
+				"tylko bronić i odbijać ziemie zaatakowanego", "przy zmęczeniu 60",
+				"wzrośnie o 10", "Odmowa zrywa sojusz: −10 prestiżu", "+20"]:
+			assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text, part)
+		assert_false(shell._war_dialog.get_node("%BodyLabel").text.contains("Odmowa zakończy też"))
+		assert_eq(_option(shell, 0).text, "Pomóż")
+		assert_eq(_option(shell, 1).text, "Odmów")
+		assert_true(shell.is_end_turn_disabled())
+		await _assert_dialog_on_screen(shell)
+		_option(shell, 0 if helps else 1).emit_signal("pressed")
+		assert_null(shell._war_dialog)
+		assert_false(shell.is_end_turn_disabled())
+		assert_eq(SupportManager.new().supporters(war, "coptic_christianity").size(), 1 if helps else 0)
+		assert_eq(state.get_player_religion().prestige, 100 if helps else 90)
+
+func test_a_call_warns_that_refusal_ends_earlier_help() -> void:
+	var state := _state("eastern_christianity")
+	var first := _support_call(state)
+	assert_true(SupportManager.new().answer(state, state.pending_support_calls[0], true))
+	_support_call(state, "islam")
+	var shell := await _shell(state)
+	assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text, "Odmowa zakończy też Twoją pomoc w wojnach: %s – %s." % [
+		state.get_religion("slavic_paganism").display_name, state.get_religion("coptic_christianity").display_name])
+	await _assert_dialog_on_screen(shell)
+	_option(shell, 1).emit_signal("pressed")
+	assert_eq(SupportManager.new().supporters(first, "coptic_christianity"), [] as Array[String])
+
+func test_a_tired_player_sees_why_only_refusal_is_left() -> void:
+	var state := _state("eastern_christianity")
+	_support_call(state)
+	state.get_player_religion().war_weariness = 75.0
+	var shell := await _shell(state)
+	assert_true(_option(shell, 0).disabled)
+	assert_false(_option(shell, 1).disabled)
+	assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text, "Twoje zmęczenie wojną to 75")
+	await _settle()
+	assert_eq(shell.get_viewport().gui_get_focus_owner(), _option(shell, 1), "fokus na jedynym aktywnym przycisku")
+
+func test_the_call_comes_after_peace_and_before_the_condemnation() -> void:
+	var state := _state("eastern_christianity")
+	_condemnation(state)
+	_annexation_offer(state)
+	_support_call(state)
+	var shell := await _shell(state)
+	for title: String in ["żąda ziem", "Wezwanie na pomoc", "Potępienie"]:
+		assert_string_contains(shell._war_dialog.get_node("%TitleLabel").text, title)
+		_option(shell, 1).emit_signal("pressed")
+	assert_null(shell._war_dialog)
+	assert_false(shell.is_end_turn_disabled())
+
+# Wezwanie znika razem z wojną, której dotyczyło.
+func test_an_outdated_call_opens_no_dialog() -> void:
+	var state := _state("eastern_christianity")
+	var war := _support_call(state)
+	WarManager.new().conclude_peace(war, {}, state)
+	var shell := await _shell(state)
+	assert_null(shell._war_dialog)
+	assert_false(shell.is_end_turn_disabled())
+
 func test_an_open_proposal_closes_when_the_game_is_decided() -> void:
 	var state := _proposal_state()
 	assert_true(ProposalManager.new().submit(state, "alliance", "coptic_christianity", "eastern_christianity"))
```

- [ ] **Step 2: FAIL.** Oczekiwane: nie przechodzą `test_a_call_says_what_help_and_refusal_mean`, `test_a_call_warns_that_refusal_ends_earlier_help`, `test_a_tired_player_sees_why_only_refusal_is_left` i `test_the_call_comes_after_peace_and_before_the_condemnation` (zamiast wezwania otwiera się `Potępienie: Islam`). `test_an_outdated_call_opens_no_dialog` przechodzi od razu.

- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/SupportManager.gd b/scripts/engine/SupportManager.gd
index a7fa098..d664077 100644
--- a/scripts/engine/SupportManager.gd
+++ b/scripts/engine/SupportManager.gd
@@ -61,6 +61,18 @@ func callees(state: Node, war: War) -> Array[Dictionary]:
 			result.append({"war": war, "religion_id": religion.id, "side_id": war.defender_id, "as_ally": true})
 	return result
 
+# Wojny, w których ta religia przestanie pomagać, gdy straci sojusz z `ally_id` albo miejsce w koalicji przeciw
+# `target_id` ("" = ta więź zostaje). Kto pomaga też w drugiej roli, pomaga dalej.
+func lost_support(state: Node, religion_id: String, ally_id: String, target_id: String) -> Array[War]:
+	var result: Array[War] = []
+	for war: War in state.active_wars:
+		var stays_ally := war.ally_supporters.has(religion_id) and war.defender_id != ally_id
+		var stays_member := war.coalition_supporters.has(religion_id) \
+				and war.other_side(war.coalition_supporters[religion_id]) != target_id
+		if war.is_supported_by(religion_id) and not stays_ally and not stays_member:
+			result.append(war)
+	return result
+
 func call_supporters(state: Node, war: War) -> void:
 	for offer: Dictionary in callees(state, war):
 		var religion: Religion = state.get_religion(offer["religion_id"])
diff --git a/scripts/ui/DiplomacyTexts.gd b/scripts/ui/DiplomacyTexts.gd
index 4cbd887..27d79f3 100644
--- a/scripts/ui/DiplomacyTexts.gd
+++ b/scripts/ui/DiplomacyTexts.gd
@@ -147,6 +147,11 @@ static func interdict(state: Node, player_id: String, target_id: String) -> Stri
 			return _prestige(DiplomacyManager.INTERDICT_PRESTIGE_COST)
 	return _common(reason)
 
+# „napastnik – obrońca” dla każdej wojny.
+static func war_names(state: Node, wars: Array[War]) -> String:
+	return ", ".join(wars.map(func(war: War) -> String: return "%s – %s" % [
+		state.get_religion(war.attacker_id).display_name, state.get_religion(war.defender_id).display_name]))
+
 static func _common(reason: String) -> String:
 	return "" if reason == "" else COMMON.get(reason, UNAVAILABLE)
 
diff --git a/scripts/ui/MainShell.gd b/scripts/ui/MainShell.gd
index a43f42e..aeb97fa 100644
--- a/scripts/ui/MainShell.gd
+++ b/scripts/ui/MainShell.gd
@@ -139,6 +139,10 @@ func _show_next_war_decision(player: Religion) -> void:
 		if WarManager.new().is_offer_valid(offer, state):
 			_open_war_dialog().show_peace_offer(offer)
 			return
+	for offer: Dictionary in state.pending_support_calls:
+		if SupportManager.new().is_call_valid(state, offer):
+			_open_war_dialog().show_support_call(offer)
+			return
 	for offer: Dictionary in state.pending_condemnations:
 		if DiplomacyManager.new().can_join_condemnation(state, player.id, offer["from_id"], offer["target_id"]):
 			_open_war_dialog().show_condemnation(offer)
diff --git a/scripts/ui/dialogs/WarDecisionDialog.gd b/scripts/ui/dialogs/WarDecisionDialog.gd
index 1f7a06d..fb171e9 100644
--- a/scripts/ui/dialogs/WarDecisionDialog.gd
+++ b/scripts/ui/dialogs/WarDecisionDialog.gd
@@ -1,8 +1,8 @@
 class_name WarDecisionDialog
 extends Control
 
-# Okienko decyzji gracza po turze: propozycja pokoju, teologia klęski, dołączenie do potępienia albo propozycja
-# dyplomatyczna NPC (spec 23).
+# Okienko decyzji gracza po turze: propozycja pokoju, teologia klęski, wezwanie sojusznika, dołączenie do potępienia
+# albo propozycja dyplomatyczna NPC (spec 23).
 # Nie ma przycisku zamknięcia: decyzja jest wymagana przed zakończeniem tury.
 signal resolved
 
@@ -57,6 +57,34 @@ func show_defeat(event: DefeatEvent) -> void:
 		_add_option("%s (%s +%d)" % [option["label"], pole, int(absf(delta))],
 			func() -> void: WarManager.new().resolve_defeat(event, i, _state))
 
+# offer z GameState.pending_support_calls.
+func show_support_call(offer: Dictionary) -> void:
+	var sm := SupportManager.new()
+	var player: Religion = _state.get_player_religion()
+	var side: String = _state.get_religion(offer["side_id"]).display_name
+	var enemy: Religion = _state.get_religion(sm.enemy_id(offer))
+	var rel := DiplomacyManager.new().find_relation(_state, player.id, enemy.id)
+	_title.text = "Wezwanie na pomoc: %s" % side
+	var lines: Array[String] = [
+		"Trwa wojna, przeciwnik: %s. Dołożysz %d%% swojej siły, ale sam nie wchodzisz w wojnę." % [
+			enemy.display_name, roundi(sm.share(offer["war"], player.id, _state) * 100.0)],
+		"Jako sojusznik pomagasz tylko bronić i odbijać ziemie zaatakowanego.",
+		"Koszt: +%d zmęczenia na turę za tę wojnę, a napięcie z przeciwnikiem wzrośnie o %d (teraz %s). Pomoc kończy się sama z końcem wojny albo przy zmęczeniu %d." % [
+			int(SupportManager.WEARINESS_PER_TURN), int(SupportManager.TENSION_INCREASE),
+			UIConstants.format_number(0.0 if rel == null else rel.military_tension), int(SupportManager.WEARINESS_LIMIT)],
+		"Odmowa zrywa sojusz: −%d prestiżu, a napięcie między wami +%d." % [
+			DiplomacyManager.BREAK_ALLIANCE_PRESTIGE_LOSS, int(DiplomacyManager.BREAK_ALLIANCE_TENSION_INCREASE)]]
+	var lost := sm.lost_support(_state, player.id, offer["side_id"], "")
+	if not lost.is_empty():
+		lines.append("Odmowa zakończy też Twoją pomoc w wojnach: %s." % DiplomacyTexts.war_names(_state, lost))
+	var can_help := sm.can_accept(_state, offer)
+	if not can_help:
+		lines.append("Twoje zmęczenie wojną to %d: od %d nie można pomagać." % [
+			int(player.war_weariness), int(SupportManager.WEARINESS_LIMIT)])
+	_body.text = "\n".join(lines)
+	_add_option("Pomóż", func() -> void: sm.answer(_state, offer, true)).disabled = not can_help
+	_add_option("Odmów", func() -> void: sm.answer(_state, offer, false))
+
 # offer z GameState.pending_condemnations.
 func show_condemnation(offer: Dictionary) -> void:
 	var dm := DiplomacyManager.new()
@@ -101,12 +129,16 @@ func show_proposal(offer: Dictionary) -> void:
 	_add_option("Odmów", func() -> void: pm.answer(_state, offer, false))
 
 func focus_first_option() -> void:
-	(_options.get_child(0) as Button).grab_focus()
+	for option: Button in _options.get_children():
+		if not option.disabled:
+			option.grab_focus()
+			return
 
-func _add_option(text: String, action: Callable) -> void:
+func _add_option(text: String, action: Callable) -> Button:
 	var btn := Button.new()
 	btn.text = text
 	btn.pressed.connect(func() -> void:
 		action.call()
 		emit_signal("resolved"))
 	_options.add_child(btn)
+	return btn
```

- [ ] **Step 4:** `TEST` — PASS, 91 / 1364.
- [ ] **Step 5: commit.** `git add scripts/engine/SupportManager.gd scripts/ui/DiplomacyTexts.gd scripts/ui/MainShell.gd scripts/ui/dialogs/WarDecisionDialog.gd tests/ui/test_war_decision_dialog.gd`, commit `feat: okienko wezwania na pomoc (spec 23)`.

## Chunk 3: koalicje

### Task 6: zwołanie, skład i rozpad koalicji

**Files:** Kod: `scripts/engine/AIManager.gd`, `scripts/engine/Coalition.gd`, `scripts/engine/CoalitionManager.gd`, `scripts/engine/DiplomacyManager.gd`, `scripts/engine/Religion.gd`, `scripts/engine/TurnManager.gd`, `scripts/engine/VictoryManager.gd`, `scripts/engine/WarManager.gd`, `scripts/ui/TurnSummary.gd`. Testy: `tests/engine/test_coalitions.gd`, `tests/engine/test_turn_events.gd`, `tests/ui/test_turn_summary.gd`.

`CoalitionManager.block_reason` to jedyna bramka zwołania. `willing` wylicza zgody bez losowania. `_end_war` zapisuje `offensive_annexation_turn`, gdy napastnik coś zaanektował. Zmęczony zwołuje tylko przeciw religii, z którą sam walczy (`tired`). Sprawdzanie bramki nie tworzy relacji, dlatego `has_bond` pyta teraz `find_relation`. Koalicja jeszcze nie wspiera w bitwach.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/engine/test_coalitions.gd b/tests/engine/test_coalitions.gd
new file mode 100644
index 0000000..e6f7a65
--- /dev/null
+++ b/tests/engine/test_coalitions.gd
@@ -0,0 +1,233 @@
+extends GutTest
+
+# Spec 23 etap 7b: powód, zwołanie, wyjście i rozpad koalicji.
+const GameStateScript := preload("res://scripts/engine/GameState.gd")
+const SLAVS := "slavic_paganism"
+const EAST := "eastern_christianity"
+const WEST := "western_christianity"
+const COPTS := "coptic_christianity"
+const ZORO := "zoroastrianism"
+const ARABS := "arabian_paganism"
+const ISLAM := "islam"
+
+var wm := WarManager.new()
+var dm := DiplomacyManager.new()
+var cm := CoalitionManager.new()
+
+# Cel to islam, potępiony interdyktem; napięcie 60 mają z nim Bizancjum i Koptowie. Gracz to Zachód.
+func _state(player_id: String = WEST) -> Node:
+	var gs: Node = GameStateScript.new()
+	autofree(gs)
+	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
+	gs.initialize(player_id, ReligionLoader.with_provinces(
+		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
+	gs.current_turn = 30
+	for religion: Religion in gs.all_religions():
+		religion.prestige = 100
+	gs.get_religion(ISLAM).condemned_until = 100
+	_tense(gs, EAST, 60.0)
+	_tense(gs, COPTS, 60.0)
+	return gs
+
+func _tense(gs: Node, id: String, tension: float) -> RelationState:
+	var rel := dm.get_or_create_relation(gs, id, ISLAM)
+	rel.military_tension = tension
+	return rel
+
+func _war(gs: Node, attacker_id: String, defender_id: String) -> War:
+	var war := War.new()
+	war.attacker_id = attacker_id
+	war.defender_id = defender_id
+	war.casus_belli = "border_dispute"
+	war.state = "BATTLING"
+	gs.active_wars.append(war)
+	return war
+
+func _events(gs: Node) -> Array:
+	return gs.turn_events.map(func(e: Dictionary) -> Array: return [e["kind"], e["from_id"], e["to_id"]])
+
+# === Powód ===
+
+func test_only_an_offensive_war_is_a_reason() -> void:
+	var gs := _state()
+	gs.get_religion(ISLAM).condemned_until = 0
+	assert_eq(cm.reason(gs, ISLAM), "")
+	var war := _war(gs, EAST, ISLAM)
+	assert_eq(cm.reason(gs, ISLAM), "", "napadnięty nie daje powodu")
+	war.attacker_id = ISLAM
+	war.defender_id = EAST
+	assert_eq(cm.reason(gs, ISLAM), "offensive_war")
+
+func test_annexation_counts_only_in_a_war_the_target_declared() -> void:
+	for islam_attacks: bool in [true, false]:
+		var gs := _state()
+		var islam: Religion = gs.get_religion(ISLAM)
+		islam.condemned_until = 0
+		var war := _war(gs, ISLAM if islam_attacks else ZORO, ZORO if islam_attacks else ISLAM)
+		var target: Province = gs.province_graph.provinces_with_owner(ZORO)[0]
+		war.taken_by(ISLAM).append(target.id)
+		wm.force_loss(war, ZORO, gs)
+		assert_eq(target.owner, ISLAM)
+		assert_eq(cm.reason(gs, ISLAM), "annexation" if islam_attacks else "")
+		if islam_attacks:
+			gs.current_turn += CoalitionManager.ANNEXATION_MEMORY_TURNS - 1	# ostatnia z 20 tur, razem z turą aneksji
+			assert_eq(cm.reason(gs, ISLAM), "annexation")
+			gs.current_turn += 1
+			assert_eq(cm.reason(gs, ISLAM), "")
+
+func test_winning_without_annexation_is_no_reason() -> void:
+	var gs := _state()
+	gs.get_religion(ISLAM).condemned_until = 0
+	wm.force_loss(_war(gs, ISLAM, ZORO), ZORO, gs)
+	assert_eq(cm.reason(gs, ISLAM), "")
+
+# === Zwołanie ===
+
+func test_convening_costs_prestige_and_gathers_the_willing() -> void:
+	var gs := _state()
+	_tense(gs, ZORO, CoalitionManager.MIN_TENSION)
+	_tense(gs, ARABS, CoalitionManager.MIN_TENSION - 0.5)
+	assert_eq(cm.block_reason(gs, EAST, ISLAM), "")
+	assert_true(cm.convene(gs, EAST, ISLAM))
+	var coalition := cm.find_against(gs, ISLAM)
+	var members := coalition.members.duplicate()
+	members.sort()
+	assert_eq(members, [COPTS, EAST, ZORO] as Array[String])
+	assert_eq(coalition.convener_id, EAST)
+	assert_eq(gs.get_religion(EAST).prestige, 100 - CoalitionManager.PRESTIGE_COST)
+	assert_eq(gs.get_religion(COPTS).prestige, 100, "płaci tylko zwołujący")
+	assert_eq(_events(gs), [["coalition_formed", EAST, ISLAM]])
+
+func test_block_reasons() -> void:
+	for code: String in ["invalid", "game_over", "target_defeated", "bond", "partner", "exists", "tension", "no_reason",
+			"tired", "prestige", "nobody"]:
+		var gs := _state()
+		var target_id := ISLAM
+		match code:
+			"invalid": target_id = EAST
+			"game_over": gs.get_religion(EAST).defeated_at_turn = 1
+			"target_defeated": gs.get_religion(ISLAM).defeated_at_turn = 1
+			"bond": dm.get_or_create_relation(gs, EAST, ISLAM).alliance_active = true
+			"partner": _coalition(gs, ZORO, [EAST, ISLAM])
+			"exists": _coalition(gs, ISLAM, [COPTS, ZORO])
+			"tension": _tense(gs, EAST, CoalitionManager.MIN_TENSION - 1.0)
+			"no_reason": gs.get_religion(ISLAM).condemned_until = 0
+			"tired": gs.get_religion(EAST).war_weariness = SupportManager.WEARINESS_LIMIT
+			"prestige": gs.get_religion(EAST).prestige = CoalitionManager.PRESTIGE_COST - 1
+			"nobody": _tense(gs, COPTS, 0.0)
+		var coalitions: int = gs.active_coalitions.size()
+		var prestige: int = gs.get_religion(EAST).prestige
+		assert_eq(cm.block_reason(gs, EAST, target_id), code)
+		assert_false(cm.convene(gs, EAST, target_id), code)
+		assert_eq(gs.active_coalitions.size(), coalitions, code)
+		assert_eq(gs.get_religion(EAST).prestige, prestige, "bez koalicji nikt nie płaci: " + code)
+
+func test_a_tired_religion_convenes_only_against_its_own_enemy() -> void:
+	for attacker_id: String in [EAST, ISLAM]:
+		var gs := _state()
+		gs.get_religion(EAST).war_weariness = SupportManager.WEARINESS_LIMIT
+		assert_false(cm.convene(gs, EAST, ISLAM))
+		_war(gs, attacker_id, ISLAM if attacker_id == EAST else EAST)
+		assert_eq(cm.block_reason(gs, EAST, ISLAM), "")
+		assert_true(cm.convene(gs, EAST, ISLAM))
+
+func _coalition(gs: Node, target_id: String, members: Array[String]) -> Coalition:
+	var coalition := Coalition.new()
+	coalition.target_id = target_id
+	coalition.convener_id = members[0]
+	coalition.members = members
+	gs.active_coalitions.append(coalition)
+	return coalition
+
+func test_who_is_not_invited() -> void:
+	for why: String in ["ally", "patron", "vassal", "tired", "defeated", "war_with_member", "against_member", "partner"]:
+		var gs := _state()
+		_tense(gs, ZORO, 60.0)
+		var copts: Religion = gs.get_religion(COPTS)
+		match why:
+			"ally": dm.get_or_create_relation(gs, COPTS, ISLAM).alliance_active = true
+			"patron": gs.get_religion(ISLAM).suzerain_id = COPTS
+			"vassal": copts.suzerain_id = ISLAM
+			"tired": copts.war_weariness = SupportManager.WEARINESS_LIMIT
+			"defeated": copts.defeated_at_turn = 1
+			"war_with_member": _war(gs, COPTS, EAST)
+			"against_member": _coalition(gs, EAST, [COPTS, SLAVS])
+			"partner": _coalition(gs, SLAVS, [COPTS, ISLAM])
+		assert_eq(cm.willing(gs, EAST, ISLAM), [ZORO] as Array[String], why)
+
+func test_checking_does_not_create_relations() -> void:
+	var gs := _state()
+	_tense(gs, ZORO, 60.0)
+	var before: int = gs.relations.size()
+	cm.block_reason(gs, ARABS, SLAVS)
+	cm.willing(gs, EAST, ISLAM)
+	assert_eq(gs.relations.size(), before)
+
+func test_partners_cannot_declare_war_on_each_other() -> void:
+	var gs := _state()
+	assert_true(cm.convene(gs, EAST, ISLAM))
+	assert_eq(wm.declare_block_reason(EAST, COPTS, "border_dispute", gs), "coalition")
+	assert_ne(wm.declare_block_reason(EAST, ISLAM, "border_dispute", gs), "coalition")
+
+# === Wyjście i rozpad ===
+
+func test_leaving_costs_prestige_and_two_members_are_the_minimum() -> void:
+	var gs := _state()
+	_tense(gs, ZORO, 60.0)
+	assert_true(cm.convene(gs, EAST, ISLAM))
+	assert_true(cm.leave(gs, EAST, ISLAM))
+	assert_eq(gs.get_religion(EAST).prestige, 100 - CoalitionManager.PRESTIGE_COST - CoalitionManager.LEAVE_PRESTIGE_LOSS)
+	assert_not_null(cm.find_against(gs, ISLAM), "bez zwołującego działa dalej")
+	assert_false(cm.leave(gs, EAST, ISLAM), "drugi raz nic")
+	assert_true(cm.leave(gs, ZORO, ISLAM))
+	assert_null(cm.find_against(gs, ISLAM))
+	assert_eq(_events(gs).slice(1), [["coalition_left", EAST, ISLAM], ["coalition_left", ZORO, ISLAM],
+		["coalition_dissolved", EAST, ISLAM]])
+
+func test_breaking_an_alliance_does_not_remove_from_the_coalition() -> void:
+	var gs := _state()
+	dm.get_or_create_relation(gs, EAST, COPTS).alliance_active = true
+	assert_true(cm.convene(gs, EAST, ISLAM))
+	assert_true(dm.break_alliance(gs, EAST, COPTS))
+	assert_eq(cm.find_against(gs, ISLAM).members.size(), 2)
+
+func test_the_coalition_dissolves_after_five_turns_without_a_reason() -> void:
+	var gs := _state()
+	assert_true(cm.convene(gs, EAST, ISLAM))
+	var islam: Religion = gs.get_religion(ISLAM)
+	islam.condemned_until = 0
+	for i in CoalitionManager.DISSOLUTION_TURNS - 1:
+		cm.process(gs)
+	islam.condemned_until = 100
+	cm.process(gs)	# nowy powód zeruje licznik
+	islam.condemned_until = 0
+	for i in CoalitionManager.DISSOLUTION_TURNS - 1:
+		cm.process(gs)
+	assert_not_null(cm.find_against(gs, ISLAM))
+	cm.process(gs)
+	assert_null(cm.find_against(gs, ISLAM))
+
+func test_the_turn_counts_down_the_coalition() -> void:
+	var gs := _state()
+	assert_true(cm.convene(gs, EAST, ISLAM))
+	gs.get_religion(ISLAM).condemned_until = 0
+	gs.active_wars.clear()
+	TurnManager.new()._process_diplomacy(gs)
+	assert_eq(cm.find_against(gs, ISLAM).turns_without_reason, 1)
+
+func test_defeat_removes_a_member_without_a_penalty_and_ends_a_coalition_against_the_defeated() -> void:
+	for loser_id: String in [COPTS, ISLAM]:
+		var gs := _state()
+		_tense(gs, ZORO, 60.0)
+		assert_true(cm.convene(gs, EAST, ISLAM))
+		gs.defeat_progress[loser_id] = {"zero_provinces_turns": VictoryManager.ELIMINATION_TURNS_REQUIRED}
+		for province: Province in gs.province_graph.provinces_with_owner(loser_id):
+			province.change_owner(SLAVS)
+		VictoryManager.new().check(gs)
+		assert_ne(gs.get_religion(loser_id).defeated_at_turn, -1)
+		assert_eq(gs.get_religion(COPTS).prestige, 100)
+		var coalition := cm.find_against(gs, ISLAM)
+		if loser_id == ISLAM:
+			assert_null(coalition)
+		else:
+			assert_eq(coalition.members, [EAST, ZORO] as Array[String])
diff --git a/tests/engine/test_coalitions.gd.uid b/tests/engine/test_coalitions.gd.uid
new file mode 100644
index 0000000..f78e178
--- /dev/null
+++ b/tests/engine/test_coalitions.gd.uid
@@ -0,0 +1 @@
+uid://btnhr7bxqod0p
diff --git a/tests/engine/test_turn_events.gd b/tests/engine/test_turn_events.gd
index f7dd057..81ef928 100644
--- a/tests/engine/test_turn_events.gd
+++ b/tests/engine/test_turn_events.gd
@@ -125,7 +125,8 @@ func test_the_players_own_diplomacy_waits_for_the_next_summary() -> void:
 	var tm := TurnManager.new()
 	tm.set_ai_override(QuietAI.new())
 	for kind: String in ["alliance_made", "council_held", "alliance_broken", "vassalage_accepted",
-			"vassalage_renounced", "vassal_released", "support_given", "support_refused"]:
+			"vassalage_renounced", "vassal_released", "support_given", "support_refused",
+			"coalition_formed", "coalition_left", "coalition_dissolved"]:
 		gs.turn_events.clear()
 		gs.record_event(kind, "islam", EAST)
 		gs.record_event("missionaries_sent", "islam", EAST)
diff --git a/tests/ui/test_turn_summary.gd b/tests/ui/test_turn_summary.gd
index 4036262..8429679 100644
--- a/tests/ui/test_turn_summary.gd
+++ b/tests/ui/test_turn_summary.gd
@@ -112,7 +112,8 @@ func test_every_event_kind_has_a_text() -> void:
 			"scholar_returned", "scholar_fruitless", "vassal_revolt", "preachers_sent", "preachers_suppressed",
 			"interdict", "condemnation_joined", "alliance_made", "council_held", "missionaries_sent", "alliance_broken",
 			"vassalage_accepted", "vassalage_renounced", "vassal_released", "occupied", "recaptured",
-			"support_called", "support_given", "support_refused", "support_ended"]:
+			"support_called", "support_given", "support_refused", "support_ended",
+			"coalition_formed", "coalition_left", "coalition_dissolved"]:
 		for ids: Array in [[EAST, WEST], [WEST, EAST]]:
 			state.turn_events.clear()
 			state.record_event(kind, ids[0], ids[1], "karthago")
@@ -121,6 +122,31 @@ func test_every_event_kind_has_a_text() -> void:
 			assert_false(lines[0].contains(kind), kind)
 			assert_false(lines[0].contains("_christianity"), kind)
 
+# Koalicja gracza należy do jego spraw, także gdy zwołał ją kto inny; cudza to wiadomość ze świata.
+func test_a_coalition_lists_its_members() -> void:
+	for player_id: String in [EAST, WEST, "islam", "slavic_paganism"]:
+		var state := _state(player_id)
+		var coalition := Coalition.new()
+		coalition.target_id = "islam"
+		coalition.convener_id = WEST
+		coalition.members = [WEST, EAST]
+		state.active_coalitions.append(coalition)
+		var third: String = player_id if player_id in coalition.members else ""
+		state.record_event("coalition_formed", WEST, "islam", "", 0, third)
+		state.record_event("coalition_dissolved", WEST, "islam", "", 0, third)
+		var lines: Array = TurnSummary.build(state)["world" if player_id == "slavic_paganism" else "own"]
+		assert_eq(lines.size(), 2, player_id)
+		for id: String in [WEST, EAST]:
+			assert_string_contains(lines[0], state.get_religion(id).display_name)
+
+# Zwołujący, który wcześniej wyszedł, nie traci już swojej koalicji; third_id to gracz, dopóki do niej należy.
+func test_a_dissolved_coalition_is_the_players_only_while_a_member() -> void:
+	for third: String in [EAST, ""]:
+		var state := _state(EAST)
+		state.record_event("coalition_dissolved", EAST, "islam", "", 0, third)
+		assert_eq(TurnSummary.build(state)["own"], ["Rozpada się %s przeciw: %s." % [
+			"Twoja koalicja" if third == EAST else "zwołana przez Ciebie koalicja", state.get_religion("islam").display_name]])
+
 # Trzecia strona to przeciwnik wspieranego: gdy jest nim gracz, zdarzenie należy do jego spraw.
 func test_support_names_all_three_sides() -> void:
 	var state := _state(EAST)
```

- [ ] **Step 2: FAIL.** `godot --headless --path . --import`, potem pliki z listy. Oczekiwane: `Parse Error: Identifier "CoalitionManager" not declared` (GUT pomija `test_coalitions.gd`, 14 testów) oraz nie przechodzą `test_the_players_own_diplomacy_waits_for_the_next_summary`, `test_every_event_kind_has_a_text`, `test_a_coalition_lists_its_members` i `test_a_dissolved_coalition_is_the_players_only_while_a_member`.

- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/AIManager.gd b/scripts/engine/AIManager.gd
index 17cc195..a53d8fb 100644
--- a/scripts/engine/AIManager.gd
+++ b/scripts/engine/AIManager.gd
@@ -154,6 +154,9 @@ func choose_war_target(state: Node, attacker: Religion, only_id: String = "") ->
 static func accepts_support_call(state: Node, npc: Religion, enemy_id: String) -> bool:
 	return not SupportManager.new().is_tired(npc) and not DiplomacyManager.new().has_bond(state, npc.id, enemy_id)
 
+static func accepts_coalition(npc: Religion) -> bool:
+	return not SupportManager.new().is_tired(npc)
+
 func should_offer_peace(war: War, npc_id: String, state: Node) -> bool:
 	# Kto okupuje, od razu żąda aneksji; pozostali i religia już pokonana proszą o biały pokój dopiero ze zmęczenia.
 	if war.state == "ENDED":
diff --git a/scripts/engine/Coalition.gd b/scripts/engine/Coalition.gd
index 09f87f0..bdd438f 100644
--- a/scripts/engine/Coalition.gd
+++ b/scripts/engine/Coalition.gd
@@ -1,7 +1,8 @@
 class_name Coalition
 extends Resource
 
-@export var target_id: String = ""				 # id religii-agresora, przeciwko któremu koalicja
+@export var target_id: String = ""				 # przeciw komu; nigdy nie jest członkiem
+@export var convener_id: String = ""			 # kto zwołał i zapłacił; może już nie być członkiem
 @export var members: Array[String] = []			 # id religii uczestniczących
 @export var turns_active: int = 0				 # liczba tur od powstania
-@export var turns_without_conflict: int = 0		 # licznik do rozpadu (5 tur bez wojny → koniec)
+@export var turns_without_reason: int = 0		 # tury z rzędu, w których cel nie dał powodu (CoalitionManager)
diff --git a/scripts/engine/CoalitionManager.gd b/scripts/engine/CoalitionManager.gd
new file mode 100644
index 0000000..8f05c97
--- /dev/null
+++ b/scripts/engine/CoalitionManager.gd
@@ -0,0 +1,148 @@
+class_name CoalitionManager
+extends RefCounted
+
+# Koalicje przeciw napastnikom (spec 23, etap 7b). Koalicję zwołuje religia, której cel dał powód;
+# nic nie powstaje samo. Wspólne bramki gracza, NPC i UI.
+
+const PRESTIGE_COST := 20
+const MIN_TENSION := 40.0			# z celem, u zwołującego i u zaproszonych
+const ANNEXATION_MEMORY_TURNS := 20	# tyle tur, licząc turę aneksji, jest ona powodem (granica wyłączna)
+const DISSOLUTION_TURNS := 5		# tyle tur bez powodu rozwiązuje koalicję
+const LEAVE_PRESTIGE_LOSS := 10
+const MIN_MEMBERS := 2
+
+func find_against(state: Node, target_id: String) -> Coalition:
+	for coalition: Coalition in state.active_coalitions:
+		if coalition.target_id == target_id:
+			return coalition
+	return null
+
+# Czy te dwie religie są razem w którejś koalicji.
+func are_partners(state: Node, a_id: String, b_id: String) -> bool:
+	return state.active_coalitions.any(func(c: Coalition) -> bool: return a_id in c.members and b_id in c.members)
+
+# Czy jedna z nich należy do koalicji przeciw drugiej.
+func are_opponents(state: Node, a_id: String, b_id: String) -> bool:
+	return state.active_coalitions.any(func(c: Coalition) -> bool:
+		return (c.target_id == a_id and b_id in c.members) or (c.target_id == b_id and a_id in c.members))
+
+# Powód, który daje cel: "offensive_war" | "annexation" | "condemned"; "" = żaden.
+func reason(state: Node, target_id: String) -> String:
+	if state.active_wars.any(func(war: War) -> bool: return war.attacker_id == target_id):
+		return "offensive_war"
+	var target: Religion = state.get_religion(target_id)
+	if target.offensive_annexation_turn != -1 \
+			and state.current_turn < target.offensive_annexation_turn + ANNEXATION_MEMORY_TURNS:
+		return "annexation"
+	return "condemned" if state.current_turn < target.condemned_until else ""
+
+# "" = można zwołać; inaczej "invalid" | "game_over" | "target_defeated" | "bond" | "partner" | "exists"
+# | "tension" | "no_reason" | "tired" | "prestige" | "nobody".
+func block_reason(state: Node, convener_id: String, target_id: String) -> String:
+	var convener: Religion = state.get_religion(convener_id)
+	var target: Religion = state.get_religion(target_id)
+	if convener == null or target == null or convener_id == target_id:
+		return "invalid"
+	if state.is_game_over() or convener.defeated_at_turn != -1:
+		return "game_over"
+	if target.defeated_at_turn != -1:
+		return "target_defeated"
+	if DiplomacyManager.new().has_bond(state, convener_id, target_id):
+		return "bond"
+	if are_partners(state, convener_id, target_id):
+		return "partner"
+	if find_against(state, target_id) != null:
+		return "exists"
+	if _tension(state, convener_id, target_id) < MIN_TENSION:
+		return "tension"
+	if reason(state, target_id) == "":
+		return "no_reason"
+	# Zmęczony nie pomoże innym, więc może zwołać tylko wtedy, gdy koalicja pomaga jemu.
+	if SupportManager.new().is_tired(convener) and WarManager.new().find_war(convener_id, target_id, state) == null:
+		return "tired"
+	if convener.prestige < PRESTIGE_COST:
+		return "prestige"
+	return "nobody" if willing(state, convener_id, target_id).is_empty() else ""
+
+# NPC, które przyjmą zaproszenie. Bez losowania, więc UI pokazuje to, co się naprawdę stanie.
+func willing(state: Node, convener_id: String, target_id: String) -> Array[String]:
+	var members: Array[String] = [convener_id]
+	for religion: Religion in state.all_religions():
+		if religion.id != state.player_religion_id and can_join(state, religion.id, target_id, members) \
+				and AIManager.accepts_coalition(religion):
+			members.append(religion.id)
+	return members.slice(1)
+
+# Czy tę religię wolno zaprosić do koalicji o takich członkach. O zgodzie decyduje ona sama.
+func can_join(state: Node, religion_id: String, target_id: String, members: Array[String]) -> bool:
+	if religion_id == target_id or religion_id in members or state.get_religion(religion_id).defeated_at_turn != -1:
+		return false
+	if _tension(state, religion_id, target_id) < MIN_TENSION \
+			or DiplomacyManager.new().has_bond(state, religion_id, target_id) or are_partners(state, religion_id, target_id):
+		return false
+	var wm := WarManager.new()
+	return not members.any(func(id: String) -> bool:
+		return wm.find_war(religion_id, id, state) != null or are_opponents(state, religion_id, id))
+
+func convene(state: Node, convener_id: String, target_id: String) -> bool:
+	if block_reason(state, convener_id, target_id) != "":
+		return false
+	var members: Array[String] = [convener_id]
+	members.append_array(willing(state, convener_id, target_id))
+	_form(state, target_id, members)
+	return true
+
+func _form(state: Node, target_id: String, members: Array[String]) -> void:
+	var coalition := Coalition.new()
+	coalition.target_id = target_id
+	coalition.convener_id = members[0]
+	coalition.members = members
+	state.active_coalitions.append(coalition)
+	state.get_religion(members[0]).add_prestige(-PRESTIGE_COST)
+	state.record_event("coalition_formed", members[0], target_id, "", 0, _player_member(state, coalition))
+
+# Wyjście na własne życzenie albo odmowa wsparcia.
+func leave(state: Node, religion_id: String, target_id: String) -> bool:
+	var coalition := find_against(state, target_id)
+	if coalition == null or religion_id not in coalition.members or state.is_game_over() \
+			or state.get_religion(religion_id).defeated_at_turn != -1:
+		return false
+	state.get_religion(religion_id).add_prestige(-LEAVE_PRESTIGE_LOSS)
+	state.record_event("coalition_left", religion_id, target_id)
+	_remove_member(state, coalition, religion_id)
+	return true
+
+func _remove_member(state: Node, coalition: Coalition, religion_id: String) -> void:
+	coalition.members.erase(religion_id)
+	if coalition.members.size() < MIN_MEMBERS:
+		_dissolve(state, coalition)
+
+func _dissolve(state: Node, coalition: Coalition) -> void:
+	state.active_coalitions.erase(coalition)
+	state.record_event("coalition_dissolved", coalition.convener_id, coalition.target_id, "", 0, _player_member(state, coalition))
+
+# Raz na turę.
+func process(state: Node) -> void:
+	for coalition: Coalition in state.active_coalitions.duplicate():
+		coalition.turns_active += 1
+		coalition.turns_without_reason = 0 if reason(state, coalition.target_id) != "" \
+				else coalition.turns_without_reason + 1
+		if coalition.turns_without_reason >= DISSOLUTION_TURNS:
+			_dissolve(state, coalition)
+
+# Pokonana religia odpada z koalicji bez kary, a przeciw niej koalicja nie ma już sensu.
+func on_defeat(state: Node, religion_id: String) -> void:
+	for coalition: Coalition in state.active_coalitions.duplicate():
+		if coalition.target_id == religion_id:
+			_dissolve(state, coalition)
+		elif religion_id in coalition.members:
+			_remove_member(state, coalition, religion_id)
+
+# Dla podsumowania tury: zdarzenie koalicji gracza należy do jego spraw, także gdy zwołał ją kto inny.
+func _player_member(state: Node, coalition: Coalition) -> String:
+	return state.player_religion_id if state.player_religion_id in coalition.members else ""
+
+# Bez relacji nie ma napięcia; get_or_create_relation tworzyłoby relacje od samego sprawdzania.
+func _tension(state: Node, a_id: String, b_id: String) -> float:
+	var rel := DiplomacyManager.new().find_relation(state, a_id, b_id)
+	return 0.0 if rel == null else rel.military_tension
diff --git a/scripts/engine/CoalitionManager.gd.uid b/scripts/engine/CoalitionManager.gd.uid
new file mode 100644
index 0000000..c114fed
--- /dev/null
+++ b/scripts/engine/CoalitionManager.gd.uid
@@ -0,0 +1 @@
+uid://if6woyydbgnw
diff --git a/scripts/engine/DiplomacyManager.gd b/scripts/engine/DiplomacyManager.gd
index 9f6c233..f44ff0f 100644
--- a/scripts/engine/DiplomacyManager.gd
+++ b/scripts/engine/DiplomacyManager.gd
@@ -288,7 +288,8 @@ func proclaim_interdict(state: Node, source_id: String, target_id: String) -> bo
 func has_bond(state: Node, a_id: String, b_id: String) -> bool:
 	if state.get_religion(a_id).suzerain_id == b_id or state.get_religion(b_id).suzerain_id == a_id:
 		return true
-	return get_or_create_relation(state, a_id, b_id).alliance_active
+	var rel := find_relation(state, a_id, b_id)
+	return rel != null and rel.alliance_active
 
 # Religie z powodem, by dołączyć: NPC dołączają od razu, gracz dostaje propozycję.
 func condemnation_joiners(state: Node, from_id: String, target_id: String) -> Array[String]:
diff --git a/scripts/engine/Religion.gd b/scripts/engine/Religion.gd
index 30577a7..7f6cc6a 100644
--- a/scripts/engine/Religion.gd
+++ b/scripts/engine/Religion.gd
@@ -21,6 +21,7 @@ extends Resource
 @export var interdict_grievance_until: int = 0			# tura do której (wyłącznie) CB Rewanż jest dostępny
 @export var condemned_until: int = 0		# tura, do której (wyłącznie) religia jest potępiona interdyktem
 @export var last_interdicts: Dictionary = {}	# potępiona religia → tura naszego ostatniego interdyktu
+@export var offensive_annexation_turn: int = -1	# ostatnia aneksja w wojnie, którą sama wypowiedziała; -1 = nigdy (spec 23)
 @export var defeated_at_turn: int = -1					 # -1 = w grze, inaczej numer tury przegranej
 @export var defeated_reason: String = ""				 # spec 12 §5: zapisany reason gdy defeated_at_turn ustawiony (elimination/long_vassalage)
 @export var birth_turn: int = 0							 # 0 = od startu gry, inaczej numer tury narodzin ze schizmy
diff --git a/scripts/engine/TurnManager.gd b/scripts/engine/TurnManager.gd
index b07dab9..89ffdc3 100644
--- a/scripts/engine/TurnManager.gd
+++ b/scripts/engine/TurnManager.gd
@@ -11,7 +11,8 @@ const NPC_GRACE_TURNS := 20	# do tej tury włącznie NPC nie zaczynają wojen, k
 
 # Zdarzenia z tury gracza, które pokazuje najbliższe podsumowanie; pozostałe gracz widział od razu (spec 23).
 const PLAYER_TURN_KINDS: Array[String] = ["war_prestige", "alliance_made", "alliance_broken", "council_held",
-	"vassalage_accepted", "vassalage_renounced", "vassal_released", "support_given", "support_refused"]
+	"vassalage_accepted", "vassalage_renounced", "vassal_released", "support_given", "support_refused",
+	"coalition_formed", "coalition_left", "coalition_dissolved"]
 
 # Plan 18: AI override dla test isolation.
 # Produkcja: _get_ai zwraca świeży AIManager (jak inne managery — per-step).
@@ -368,6 +369,7 @@ func _process_diplomacy(state: Node) -> void:
 		var affinity := dm.compute_affinity(rel_a, rel_b)
 		if rel.theological_trust < affinity:
 			rel.theological_trust = minf(affinity, rel.theological_trust + DiplomacyManager.TRUST_AFFINITY_DRIFT_PER_TURN)
+	CoalitionManager.new().process(state)
 
 func _pair_in_active_war(state: Node, a: String, b: String) -> bool:
 	for war: War in state.active_wars:
diff --git a/scripts/engine/VictoryManager.gd b/scripts/engine/VictoryManager.gd
index f136aaa..7355dba 100644
--- a/scripts/engine/VictoryManager.gd
+++ b/scripts/engine/VictoryManager.gd
@@ -137,6 +137,7 @@ func check(state: Node) -> void:
 			religion.defeated_at_turn = state.current_turn
 			religion.defeated_reason = defeat_reason
 			SupportManager.new().on_defeat(state, religion.id)
+			CoalitionManager.new().on_defeat(state, religion.id)
 
 	# Krok 6: turn limit fallback. Gdy ranking pusty (wszyscy pokonani), wciąż ustaw outcome
 	# z pustym winner_id — inaczej TurnManager wpada w nieskończoną pętlę po TURN_LIMIT.
diff --git a/scripts/engine/WarManager.gd b/scripts/engine/WarManager.gd
index 066bb29..f7a68af 100644
--- a/scripts/engine/WarManager.gd
+++ b/scripts/engine/WarManager.gd
@@ -361,6 +361,8 @@ func _end_war(war: War, outcome: String, loser_id: String, taker_id: String, ann
 		if offer.war == war:
 			state.pending_peace_offers.erase(offer)
 	state.record_event("war_ended", war.attacker_id, war.defender_id)
+	if annexed > 0 and taker_id == war.attacker_id:
+		state.get_religion(taker_id).offensive_annexation_turn = state.current_turn
 	VictoryManager.new().record_war_result(war, loser_id, taker_id, annexed, state)
 	for side_id: String in [war.attacker_id, war.defender_id]:
 		_change_war_prestige(side_id, war.other_side(side_id), _war_prestige(war, side_id, loser_id, taker_id, annexed), state)
diff --git a/scripts/ui/TurnSummary.gd b/scripts/ui/TurnSummary.gd
index 2ec2cf3..ba1147d 100644
--- a/scripts/ui/TurnSummary.gd
+++ b/scripts/ui/TurnSummary.gd
@@ -7,7 +7,7 @@ extends RefCounted
 # Okupacji i odbić między NPC też nie: w długiej wojnie byłyby co turę, a granice zmienia dopiero aneksja.
 const WORLD_KINDS: Array[String] = ["war_declared", "annexed", "converted", "schism", "alliance_made", "alliance_broken",
 	"council_held", "vassalage_accepted", "vassalage_renounced", "vassal_released", "vassal_revolt",
-	"support_given", "support_refused", "support_ended"]
+	"support_given", "support_refused", "support_ended", "coalition_formed", "coalition_left", "coalition_dissolved"]
 
 static func build(state: Node) -> Dictionary:
 	var own: Array[String] = []
@@ -18,7 +18,7 @@ static func build(state: Node) -> Dictionary:
 		elif event["to_id"] == state.player_religion_id:
 			_append(own, _text_to_player(event, state))
 		elif event["third_id"] == state.player_religion_id:
-			_append(own, _text_against_player(event, state))
+			_append(own, _text_with_player(event, state))
 		elif event["kind"] in WORLD_KINDS:
 			_append(world, _world_text(event, state))
 	return {} if own.is_empty() and world.is_empty() else {"own": own, "world": world}
@@ -54,6 +54,10 @@ static func _text_from_player(event: Dictionary, state: Node) -> String:
 		"vassalage_renounced": return "Wypowiadasz zwierzchnictwo, dawny patron: %s." % other
 		"vassal_released": return "Zwalniasz wasala: %s." % other
 		"support_given": return "Wspierasz w wojnie: %s (przeciwnik: %s)." % [other, _third(event, state)]
+		"coalition_formed": return _coalition_text("Zwołujesz koalicję przeciw: %s" % other, event, state)
+		"coalition_left": return "Występujesz z koalicji przeciw: %s." % other
+		"coalition_dissolved": return "Rozpada się %s przeciw: %s." % [
+			"Twoja koalicja" if event["third_id"] == event["from_id"] else "zwołana przez Ciebie koalicja", other]
 		"support_called": return "Wzywasz na pomoc: %s (przeciwnik: %s)." % [other, _third(event, state)]
 		"support_refused": return "Odmawiasz pomocy w wojnie: %s (przeciwnik: %s)." % [other, _third(event, state)]
 		"support_ended": return "Zmęczenie kończy Twoje wsparcie w wojnie: %s (przeciwnik: %s)." % [other, _third(event, state)]
@@ -88,18 +92,23 @@ static func _text_to_player(event: Dictionary, state: Node) -> String:
 		"vassalage_renounced": return "Wasal wypowiada Ci zwierzchnictwo: %s." % other
 		"vassal_released": return "Patron zwalnia Cię z zależności: %s." % other
 		"support_given": return "W wojnie wspiera Cię: %s (przeciwnik: %s)." % [other, _third(event, state)]
+		"coalition_formed": return _coalition_text("Powstaje koalicja przeciw Tobie, zwołuje: %s" % other, event, state)
+		"coalition_left": return "Z koalicji przeciw Tobie występuje: %s." % other
+		"coalition_dissolved": return "Rozpada się koalicja przeciw Tobie."
 		"support_called": return "Wezwanie na pomoc w wojnie: %s (przeciwnik: %s)." % [other, _third(event, state)]
 		"support_refused": return "Odmawia Ci pomocy w wojnie: %s (przeciwnik: %s)." % [other, _third(event, state)]
 		"support_ended": return "Zmęczenie kończy wsparcie dla Ciebie: %s (przeciwnik: %s)." % [other, _third(event, state)]
 		"war_prestige": return ""	# prestiż przeciwnika; własna zmiana ma osobne zdarzenie
 	return _unknown_kind(event)
 
-# Gracz jest przeciwnikiem wspieranej strony (third_id).
-static func _text_against_player(event: Dictionary, state: Node) -> String:
+# Gracz jest trzecią stroną (third_id): przeciwnikiem wspieranego albo członkiem koalicji.
+static func _text_with_player(event: Dictionary, state: Node) -> String:
 	var helper := _religion(event["from_id"], state)
 	var side := _religion(event["to_id"], state)
 	match event["kind"]:
 		"support_given": return "W wojnie przeciw Tobie pomaga: %s (wspiera: %s)." % [helper, side]
+		"coalition_formed": return _coalition_text("Należysz do nowej koalicji przeciw: %s" % side, event, state)
+		"coalition_dissolved": return "Rozpada się Twoja koalicja przeciw: %s." % side
 		"support_refused": return "Odmawia pomocy przeciw Tobie: %s (wezwanie od: %s)." % [helper, side]
 		"support_ended": return "W wojnie przeciw Tobie przestaje pomagać: %s (dotąd po stronie: %s)." % [helper, side]
 	return _unknown_kind(event)
@@ -129,12 +138,23 @@ static func _world_text(event: Dictionary, state: Node) -> String:
 		"vassalage_renounced": return "Wypowiedziane zwierzchnictwo, dawny wasal: %s, dawny patron: %s." % [from_name, to_name]
 		"vassal_released": return "Zwolniony wasal: %s, dawny patron: %s." % [to_name, from_name]
 		"vassal_revolt": return "Bunt wasala: %s, dawny patron: %s." % [from_name, to_name]
+		"coalition_formed": return _coalition_text("Nowa koalicja przeciw: %s" % to_name, event, state)
+		"coalition_left": return "Z koalicji występuje: %s, cel koalicji: %s." % [from_name, to_name]
+		"coalition_dissolved": return "Rozpada się koalicja przeciw: %s." % to_name
 		"support_given": return "Wsparcie w wojnie, pomaga: %s, wspierana strona: %s, przeciwnik: %s." % [from_name, to_name, _third(event, state)]
 		"support_refused": return "Odmowa pomocy w wojnie: %s, wezwanie od: %s, przeciwnik: %s." % [from_name, to_name, _third(event, state)]
 		"support_ended": return "Koniec wsparcia ze zmęczenia: %s, wspierana strona: %s." % [from_name, to_name]
 		"schism": return "Schizma, %s. Nowa religia: %s.%s" % [from_name, to_name, _seceded(event["to_id"], state)]
 	return _unknown_kind(event)
 
+# Skład bierze z trwającej koalicji; w tej samej turze mogła się już rozpaść.
+static func _coalition_text(text: String, event: Dictionary, state: Node) -> String:
+	var coalition := CoalitionManager.new().find_against(state, event["to_id"])
+	if coalition == null:
+		return text + "."
+	return "%s. Członkowie: %s." % [text, ", ".join(coalition.members.map(
+		func(id: String) -> String: return _religion(id, state)))]
+
 static func _unknown_kind(event: Dictionary) -> String:
 	push_error("TurnSummary: nieznany rodzaj zdarzenia '%s'" % event["kind"])
 	return ""
```

- [ ] **Step 4:** `TEST` — PASS, 92 / 1380.
- [ ] **Step 5: commit.** `git add scripts/engine/AIManager.gd scripts/engine/Coalition.gd scripts/engine/CoalitionManager.gd scripts/engine/CoalitionManager.gd.uid scripts/engine/DiplomacyManager.gd scripts/engine/Religion.gd scripts/engine/TurnManager.gd scripts/engine/VictoryManager.gd scripts/engine/WarManager.gd scripts/ui/TurnSummary.gd tests/engine/test_coalitions.gd tests/engine/test_coalitions.gd.uid tests/engine/test_turn_events.gd tests/ui/test_turn_summary.gd`, commit `feat: koalicje zwoływane przeciw napastnikom (spec 23)`.

### Task 7: koalicja wspiera członków

**Files:** Kod: `scripts/engine/CoalitionManager.gd`, `scripts/engine/DiplomacyManager.gd`, `scripts/engine/SupportManager.gd`, `scripts/ui/DiplomacyTexts.gd`, `scripts/ui/dialogs/WarDecisionDialog.gd`. Testy: `tests/engine/test_coalition_support.gd`, `tests/engine/test_game_state.gd`, `tests/ui/test_war_decision_dialog.gd`.

`supported_side` mówi, którą stronę wspiera koalicja. Nowa wojna wzywa członków, a trwająca dostaje wsparcie od razu po zwołaniu. Religia, która jest i sojusznikiem, i członkiem, dostaje jedno wezwanie. Zmęczonego członka, który sam walczy z celem, nikt nie wzywa. `can_join` pyta `are_opposed`, więc odrzuca też pomagających wrogowi członka. Kod `opposed` nie pozwala na sojusz ani patronat z wrogiem.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/engine/test_coalition_support.gd b/tests/engine/test_coalition_support.gd
new file mode 100644
index 0000000..7f41412
--- /dev/null
+++ b/tests/engine/test_coalition_support.gd
@@ -0,0 +1,201 @@
+extends GutTest
+
+# Spec 23 etap 7b: koalicja w wojnach swoich członków z celem i sprzeczne role.
+const GameStateScript := preload("res://scripts/engine/GameState.gd")
+const SLAVS := "slavic_paganism"
+const EAST := "eastern_christianity"
+const WEST := "western_christianity"
+const COPTS := "coptic_christianity"
+const ISLAM := "islam"
+
+var wm := WarManager.new()
+var dm := DiplomacyManager.new()
+var cm := CoalitionManager.new()
+var sm := SupportManager.new()
+
+# Cel koalicji to Słowianie, potępieni interdyktem; napięcie 60 mają z nimi Bizancjum, Zachód i Koptowie.
+func _state(player_id: String = ISLAM) -> Node:
+	var gs: Node = GameStateScript.new()
+	autofree(gs)
+	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
+	gs.initialize(player_id, ReligionLoader.with_provinces(
+		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
+	for religion: Religion in gs.all_religions():
+		religion.prestige = 100
+	gs.get_religion(SLAVS).condemned_until = 100
+	for id: String in [EAST, WEST, COPTS]:
+		dm.get_or_create_relation(gs, id, SLAVS).military_tension = 60.0
+	return gs
+
+func _convene(gs: Node) -> Coalition:
+	assert_true(cm.convene(gs, EAST, SLAVS))
+	return cm.find_against(gs, SLAVS)
+
+func _sorted(ids: Array[String]) -> Array[String]:
+	ids.sort()
+	return ids
+
+func test_the_coalition_supports_a_member_on_both_sides_of_a_war_with_the_target() -> void:
+	for east_attacks: bool in [true, false]:
+		var gs := _state()
+		_convene(gs)
+		var war := wm.declare_war(EAST if east_attacks else SLAVS, SLAVS if east_attacks else EAST, "border_dispute", gs)
+		assert_not_null(war)
+		assert_eq(_sorted(sm.supporters(war, EAST)), [COPTS, WEST] as Array[String])
+		assert_eq(sm.supporters(war, SLAVS), [] as Array[String])
+
+func test_the_coalition_stays_out_of_other_wars() -> void:
+	var gs := _state()
+	_convene(gs)
+	var war := War.new()
+	war.attacker_id = ISLAM
+	war.defender_id = COPTS
+	assert_eq(sm.callees(gs, war), [] as Array[Dictionary], "islam nie jest celem")
+
+func test_a_running_war_gets_support_as_soon_as_the_coalition_forms() -> void:
+	var gs := _state()
+	var war := wm.declare_war(EAST, SLAVS, "border_dispute", gs)
+	assert_eq(sm.supporters(war, EAST), [] as Array[String], "napastnikowi sojusz nie pomaga, a koalicji jeszcze nie ma")
+	_convene(gs)
+	assert_eq(_sorted(sm.supporters(war, EAST)), [COPTS, WEST] as Array[String])
+
+func test_who_withdrew_from_the_war_does_not_come_back_with_the_coalition() -> void:
+	var gs := _state()
+	var war := wm.declare_war(EAST, SLAVS, "border_dispute", gs)
+	war.withdrawn.append(WEST)
+	_convene(gs)
+	assert_eq(sm.supporters(war, EAST), [COPTS] as Array[String])
+
+func test_refusing_a_call_means_leaving_the_coalition() -> void:
+	var gs := _state()
+	var coalition := _convene(gs)
+	gs.get_religion(WEST).war_weariness = SupportManager.WEARINESS_LIMIT
+	var war := wm.declare_war(SLAVS, EAST, "border_dispute", gs)
+	assert_eq(sm.supporters(war, EAST), [COPTS] as Array[String])
+	assert_eq(_sorted(coalition.members), [COPTS, EAST] as Array[String])
+	assert_eq(gs.get_religion(WEST).prestige, 100 - CoalitionManager.LEAVE_PRESTIGE_LOSS)
+
+func test_a_tired_member_at_war_with_the_target_is_not_called() -> void:
+	for fights: bool in [true, false]:
+		var gs := _state()
+		var coalition := _convene(gs)
+		if fights:
+			var own_war := War.new()
+			own_war.attacker_id = SLAVS
+			own_war.defender_id = WEST
+			own_war.state = "BATTLING"
+			gs.active_wars.append(own_war)
+		gs.get_religion(WEST).war_weariness = SupportManager.WEARINESS_LIMIT
+		var war := wm.declare_war(SLAVS, EAST, "border_dispute", gs)
+		assert_eq(sm.supporters(war, EAST), [COPTS] as Array[String])
+		assert_eq(WEST in coalition.members, fights)
+		assert_eq(gs.get_religion(WEST).prestige, 100 if fights else 100 - CoalitionManager.LEAVE_PRESTIGE_LOSS)
+
+func test_leaving_and_dissolution_end_the_support() -> void:
+	for how: String in ["supporter", "supported", "dissolved"]:
+		var gs := _state()
+		_convene(gs)
+		var war := wm.declare_war(SLAVS, EAST, "border_dispute", gs)
+		match how:
+			"supporter": assert_true(cm.leave(gs, WEST, SLAVS))
+			"supported": assert_true(cm.leave(gs, EAST, SLAVS))
+			"dissolved": cm._dissolve(gs, cm.find_against(gs, SLAVS))
+		assert_eq(sm.supporters(war, EAST), ([COPTS] if how == "supporter" else []) as Array[String], how)
+
+func test_an_ally_who_leaves_the_coalition_still_helps_as_an_ally() -> void:
+	var gs := _state()
+	dm.get_or_create_relation(gs, WEST, EAST).alliance_active = true
+	_convene(gs)
+	var war := wm.declare_war(SLAVS, EAST, "border_dispute", gs)
+	assert_true(war.ally_supporters.has(WEST) and war.coalition_supporters.has(WEST))
+	assert_true(cm.leave(gs, WEST, SLAVS))
+	assert_eq(_sorted(sm.supporters(war, EAST)), [COPTS, WEST] as Array[String])
+	assert_false(war.coalition_supporters.has(WEST))
+
+# Zapowiedź w okienkach ma zgadzać się z tym, co się stanie.
+func test_lost_support_names_the_wars_that_leaving_really_ends() -> void:
+	for allied: bool in [true, false]:
+		var gs := _state()
+		dm.get_or_create_relation(gs, WEST, EAST).alliance_active = allied
+		_convene(gs)
+		var war := wm.declare_war(SLAVS, EAST, "border_dispute", gs)
+		assert_eq(sm.lost_support(gs, WEST, EAST, ""), [] as Array[War], "zostaje rola członka")
+		assert_eq(sm.lost_support(gs, WEST, "", SLAVS), ([] if allied else [war]) as Array[War])
+		assert_eq(sm.lost_support(gs, WEST, EAST, SLAVS), [war] as Array[War])
+
+# === Gracz jako członek ===
+
+func test_a_member_player_is_called_and_the_call_follows_its_roles() -> void:
+	var gs := _state(WEST)
+	dm.get_or_create_relation(gs, WEST, EAST).alliance_active = true
+	var coalition := _convene(gs)
+	coalition.members.append(WEST)
+	var war := wm.declare_war(SLAVS, EAST, "border_dispute", gs)
+	assert_eq(gs.pending_support_calls.size(), 1, "jedno wezwanie na obie role")
+	var offer: Dictionary = gs.pending_support_calls[0]
+	assert_true(offer["as_ally"] and offer["as_member"])
+	assert_true(dm.break_alliance(gs, EAST, WEST))
+	assert_true(sm.is_call_valid(gs, offer), "zostaje rola członka")
+	cm._dissolve(gs, coalition)
+	assert_false(sm.is_call_valid(gs, offer), "żadna rola nie została")
+	assert_eq(gs.pending_support_calls.size(), 0)
+	assert_eq(sm.supporters(war, EAST), [] as Array[String])
+
+func test_a_refusal_in_both_roles_has_both_penalties() -> void:
+	var gs := _state(WEST)
+	dm.get_or_create_relation(gs, WEST, EAST).alliance_active = true
+	var coalition := _convene(gs)
+	coalition.members.append(WEST)
+	wm.declare_war(SLAVS, EAST, "border_dispute", gs)
+	assert_true(sm.answer(gs, gs.pending_support_calls[0], false))
+	assert_eq(gs.get_religion(WEST).prestige, 80)
+	assert_false(dm.find_relation(gs, WEST, EAST).alliance_active)
+	assert_does_not_have(coalition.members, WEST)
+
+# === Sprzeczne role ===
+
+# Kto działa przeciw religii, nie może zostać jej sojusznikiem, wasalem ani patronem.
+func test_who_helps_a_members_enemy_is_not_invited() -> void:
+	for copts_help: bool in [true, false]:
+		var gs := _state()
+		var war := War.new()
+		war.attacker_id = ISLAM
+		war.defender_id = EAST if copts_help else COPTS
+		war.state = "BATTLING"
+		gs.active_wars.append(war)
+		sm.add(gs, war, COPTS if copts_help else EAST, ISLAM, false)
+		assert_eq(cm.willing(gs, EAST, SLAVS), [WEST] as Array[String])
+
+func test_opponents_make_no_bonds() -> void:
+	for how: String in ["coalition", "support"]:
+		var gs := _state()
+		if how == "coalition":
+			_convene(gs)
+		else:
+			var war := War.new()
+			war.attacker_id = SLAVS
+			war.defender_id = EAST
+			gs.active_wars.append(war)
+			sm.add(gs, war, COPTS, EAST, true)
+		for pair: Array in [[COPTS, SLAVS], [SLAVS, COPTS]]:
+			assert_true(sm.are_opposed(gs, pair[0], pair[1]), how)
+			assert_eq(dm.alliance_block_reason(gs, pair[0], pair[1]), "opposed", how)
+			assert_eq(dm.suzerainty_block_reason(gs, pair[0], pair[1]), "opposed", how)
+			assert_eq(DiplomacyTexts.alliance(gs, pair[0], pair[1]), DiplomacyTexts.COMMON["opposed"])
+		assert_false(sm.are_opposed(gs, COPTS, EAST), "po tej samej stronie")
+
+# Cel nie należy do koalicji przeciw sobie, a uczestnik wojny nie jest w niej wspierającym.
+func test_roles_never_overlap() -> void:
+	var gs := _state()
+	var coalition := _convene(gs)
+	assert_does_not_have(coalition.members, SLAVS)
+	var first := wm.declare_war(EAST, SLAVS, "border_dispute", gs)
+	var second := War.new()
+	second.attacker_id = SLAVS
+	second.defender_id = COPTS
+	gs.active_wars.append(second)
+	sm.start_coalition_support(gs, coalition)
+	assert_eq(_sorted(sm.supporters(first, EAST)), [COPTS, WEST] as Array[String], "drugi walczący też pomaga")
+	assert_eq(_sorted(sm.supporters(second, COPTS)), [EAST, WEST] as Array[String])
+	for war: War in [first, second]:
+		assert_false(war.is_supported_by(SLAVS))
diff --git a/tests/engine/test_coalition_support.gd.uid b/tests/engine/test_coalition_support.gd.uid
new file mode 100644
index 0000000..5768fa4
--- /dev/null
+++ b/tests/engine/test_coalition_support.gd.uid
@@ -0,0 +1 @@
+uid://c18467l62sr08
diff --git a/tests/engine/test_game_state.gd b/tests/engine/test_game_state.gd
index 23198de..9ddf0d0 100644
--- a/tests/engine/test_game_state.gd
+++ b/tests/engine/test_game_state.gd
@@ -215,7 +215,7 @@ func test_reset_clears_turn_events():
 
 func test_reset_clears_pending_support_calls():
 	var gs := _fresh_state()
-	gs.pending_support_calls.append({"war": War.new(), "religion_id": "islam", "side_id": "x", "as_ally": true})
+	gs.pending_support_calls.append({"war": War.new(), "religion_id": "islam", "side_id": "x", "as_ally": true, "as_member": false})
 	gs.reset()
 	assert_eq(gs.pending_support_calls.size(), 0)
 
diff --git a/tests/ui/test_war_decision_dialog.gd b/tests/ui/test_war_decision_dialog.gd
index f77cf53..81f13be 100644
--- a/tests/ui/test_war_decision_dialog.gd
+++ b/tests/ui/test_war_decision_dialog.gd
@@ -664,6 +664,29 @@ func test_a_call_warns_that_refusal_ends_earlier_help() -> void:
 	_option(shell, 1).emit_signal("pressed")
 	assert_eq(SupportManager.new().supporters(first, "coptic_christianity"), [] as Array[String])
 
+func _coalition_against_slavs(state: Node) -> void:
+	var coalition := Coalition.new()
+	coalition.target_id = "slavic_paganism"
+	coalition.convener_id = "coptic_christianity"
+	coalition.members = ["coptic_christianity", "eastern_christianity"]
+	state.active_coalitions.append(coalition)
+
+# Kto jest i sojusznikiem, i członkiem koalicji, dostaje jedno wezwanie, a odmowa ma oba skutki.
+func test_a_call_to_an_allied_coalition_member_names_both_penalties() -> void:
+	var state := _state("eastern_christianity")
+	state.get_player_religion().prestige = 100
+	_coalition_against_slavs(state)
+	_support_call(state)
+	var shell := await _shell(state)
+	assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text, "Odmowa zrywa sojusz: −10 prestiżu")
+	assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text,
+		"wyjście z koalicji przeciw: %s, −10 prestiżu" % state.get_religion("slavic_paganism").display_name)
+	assert_false(shell._war_dialog.get_node("%BodyLabel").text.contains("tylko bronić"), "koalicja wspiera też zdobywanie")
+	await _assert_dialog_on_screen(shell)
+	_option(shell, 1).emit_signal("pressed")
+	assert_null(shell._war_dialog)
+	assert_eq(state.get_player_religion().prestige, 80)
+
 func test_a_tired_player_sees_why_only_refusal_is_left() -> void:
 	var state := _state("eastern_christianity")
 	_support_call(state)
```

- [ ] **Step 2: FAIL.** `godot --headless --path . --import`, potem pliki z listy. Oczekiwane: `Parse Error: Cannot get index "opposed"` (GUT pomija `test_coalition_support.gd`, 14 testów) oraz nie przechodzi `test_a_call_to_an_allied_coalition_member_names_both_penalties` (brak linii o wyjściu z koalicji).

- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/CoalitionManager.gd b/scripts/engine/CoalitionManager.gd
index 8f05c97..f2b2d5d 100644
--- a/scripts/engine/CoalitionManager.gd
+++ b/scripts/engine/CoalitionManager.gd
@@ -26,6 +26,16 @@ func are_opponents(state: Node, a_id: String, b_id: String) -> bool:
 	return state.active_coalitions.any(func(c: Coalition) -> bool:
 		return (c.target_id == a_id and b_id in c.members) or (c.target_id == b_id and a_id in c.members))
 
+# Którą stronę tej wojny wspiera koalicja tej religii: członka, gdy walczy z celem koalicji. "" = żadnej.
+func supported_side(state: Node, war: War, religion_id: String) -> String:
+	if war.has_side(religion_id):
+		return ""
+	for side_id: String in [war.attacker_id, war.defender_id]:
+		var coalition := find_against(state, war.other_side(side_id))
+		if coalition != null and side_id in coalition.members and religion_id in coalition.members:
+			return side_id
+	return ""
+
 # Powód, który daje cel: "offensive_war" | "annexation" | "condemned"; "" = żaden.
 func reason(state: Node, target_id: String) -> String:
 	if state.active_wars.any(func(war: War) -> bool: return war.attacker_id == target_id):
@@ -81,8 +91,9 @@ func can_join(state: Node, religion_id: String, target_id: String, members: Arra
 			or DiplomacyManager.new().has_bond(state, religion_id, target_id) or are_partners(state, religion_id, target_id):
 		return false
 	var wm := WarManager.new()
+	var sm := SupportManager.new()
 	return not members.any(func(id: String) -> bool:
-		return wm.find_war(religion_id, id, state) != null or are_opponents(state, religion_id, id))
+		return wm.find_war(religion_id, id, state) != null or sm.are_opposed(state, religion_id, id))
 
 func convene(state: Node, convener_id: String, target_id: String) -> bool:
 	if block_reason(state, convener_id, target_id) != "":
@@ -100,6 +111,7 @@ func _form(state: Node, target_id: String, members: Array[String]) -> void:
 	state.active_coalitions.append(coalition)
 	state.get_religion(members[0]).add_prestige(-PRESTIGE_COST)
 	state.record_event("coalition_formed", members[0], target_id, "", 0, _player_member(state, coalition))
+	SupportManager.new().start_coalition_support(state, coalition)
 
 # Wyjście na własne życzenie albo odmowa wsparcia.
 func leave(state: Node, religion_id: String, target_id: String) -> bool:
@@ -114,11 +126,13 @@ func leave(state: Node, religion_id: String, target_id: String) -> bool:
 
 func _remove_member(state: Node, coalition: Coalition, religion_id: String) -> void:
 	coalition.members.erase(religion_id)
+	SupportManager.new().drop_stale_coalition_support(state)
 	if coalition.members.size() < MIN_MEMBERS:
 		_dissolve(state, coalition)
 
 func _dissolve(state: Node, coalition: Coalition) -> void:
 	state.active_coalitions.erase(coalition)
+	SupportManager.new().drop_stale_coalition_support(state)
 	state.record_event("coalition_dissolved", coalition.convener_id, coalition.target_id, "", 0, _player_member(state, coalition))
 
 # Raz na turę.
diff --git a/scripts/engine/DiplomacyManager.gd b/scripts/engine/DiplomacyManager.gd
index f44ff0f..507fc64 100644
--- a/scripts/engine/DiplomacyManager.gd
+++ b/scripts/engine/DiplomacyManager.gd
@@ -205,6 +205,8 @@ func alliance_block_reason(state: Node, source_id: String, target_id: String) ->
 		return "allied"
 	if WarManager.new().find_war(source_id, target_id, state) != null:
 		return "at_war"
+	if SupportManager.new().are_opposed(state, source_id, target_id):
+		return "opposed"
 	if rel.military_tension >= CONSENT_TENSION_LIMIT:
 		return "tension"
 	if source.get_axis("C") < ALLIANCE_EXCLUSIVITY_BLOCK \
@@ -555,6 +557,8 @@ func suzerainty_block_reason(state: Node, client_id: String, patron_id: String)
 	var wm := WarManager.new()
 	if wm.find_war(client_id, patron_id, state) != null:
 		return "at_war"
+	if SupportManager.new().are_opposed(state, client_id, patron_id):
+		return "opposed"
 	var rel := get_or_create_relation(state, client_id, patron_id)
 	if rel.vassalage_ended_turn != -1 and state.current_turn < rel.vassalage_ended_turn + VASSALAGE_REPEAT_TURNS:
 		return "parted"
diff --git a/scripts/engine/SupportManager.gd b/scripts/engine/SupportManager.gd
index d664077..93cca12 100644
--- a/scripts/engine/SupportManager.gd
+++ b/scripts/engine/SupportManager.gd
@@ -3,8 +3,8 @@ extends RefCounted
 
 # Wsparcie w cudzej wojnie: sojusznicy zaatakowanego i członkowie koalicji (spec 23, etap 7b).
 # Kto komu pomaga, zapisuje War; siłę wsparcia dolicza WarManager.win_chance.
-# Wezwanie to słownik {war, religion_id: wezwany, side_id: komu ma pomóc, as_ally}. NPC odpowiada od razu,
-# a do gracza trafia przez GameState.pending_support_calls.
+# Wezwanie to słownik {war, religion_id: wezwany, side_id: komu ma pomóc, as_ally, as_member (koalicji)}.
+# NPC odpowiada od razu, a do gracza trafia przez GameState.pending_support_calls.
 
 const SHARE := 0.30				# część siły wspierającego
 const SHARE_WITHOUT_CONTACT := 0.15	# gdy nie styka się z żadną z walczących stron
@@ -52,13 +52,22 @@ func share(war: War, religion_id: String, state: Node) -> float:
 # Kogo wezwać po wypowiedzeniu tej wojny. Tylko odczyt, także dla prognozy przed wypowiedzeniem.
 func callees(state: Node, war: War) -> Array[Dictionary]:
 	var dm := DiplomacyManager.new()
+	var cm := CoalitionManager.new()
 	var result: Array[Dictionary] = []
 	for religion: Religion in state.all_religions():
 		if religion.defeated_at_turn != -1 or war.has_side(religion.id):
 			continue
 		var rel := dm.find_relation(state, religion.id, war.defender_id)
-		if rel != null and rel.alliance_active:
-			result.append({"war": war, "religion_id": religion.id, "side_id": war.defender_id, "as_ally": true})
+		var as_ally := rel != null and rel.alliance_active
+		var member_side := cm.supported_side(state, war, religion.id)
+		# Zmęczony członek, który sam walczy z celem, nie jest wzywany, więc nie wylatuje z własnej koalicji.
+		if member_side != "" and is_tired(religion) \
+				and WarManager.new().find_war(religion.id, war.other_side(member_side), state) != null:
+			member_side = ""
+		if as_ally or member_side != "":
+			var side_id := war.defender_id if as_ally else member_side
+			result.append({"war": war, "religion_id": religion.id, "side_id": side_id, "as_ally": as_ally,
+				"as_member": member_side == side_id})
 	return result
 
 # Wojny, w których ta religia przestanie pomagać, gdy straci sojusz z `ally_id` albo miejsce w koalicji przeciw
@@ -108,17 +117,55 @@ func refuse_unanswered(state: Node) -> void:
 		answer(state, offer, false)
 
 func _settle(state: Node, offer: Dictionary, accept: bool) -> void:
-	if accept:
-		add(state, offer["war"], offer["religion_id"], offer["side_id"], true)
-		return
-	state.record_event("support_refused", offer["religion_id"], offer["side_id"], "", 0, enemy_id(offer))
-	DiplomacyManager.new().break_alliance(state, offer["religion_id"], offer["side_id"])
+	var enemy := enemy_id(offer)
+	if not accept:
+		state.record_event("support_refused", offer["religion_id"], offer["side_id"], "", 0, enemy)
+	for as_ally: bool in [true, false]:
+		if not offer["as_ally" if as_ally else "as_member"]:
+			continue
+		if accept:
+			add(state, offer["war"], offer["religion_id"], offer["side_id"], as_ally)
+		elif as_ally:
+			DiplomacyManager.new().break_alliance(state, offer["religion_id"], offer["side_id"])
+		else:
+			CoalitionManager.new().leave(state, offer["religion_id"], enemy)
 
 # Usuwa wezwania, które straciły sens: to nie odmowa.
 func _drop_calls(state: Node, is_void: Callable) -> void:
 	state.pending_support_calls.assign(state.pending_support_calls.filter(
 		func(offer: Dictionary) -> bool: return not is_void.call(offer)))
 
+# Po powstaniu koalicji i po dołączeniu do niej: zgoda na koalicję to zgoda na jej trwające wojny.
+func start_coalition_support(state: Node, coalition: Coalition) -> void:
+	var cm := CoalitionManager.new()
+	for war: War in state.active_wars:
+		for id: String in coalition.members:
+			var side_id := cm.supported_side(state, war, id)
+			if side_id != "" and not war.coalition_supporters.has(id) and not war.withdrawn.has(id) \
+					and not is_tired(state.get_religion(id)):
+				add(state, war, id, side_id, false)
+
+# Po każdym wyjściu z koalicji i po jej rozpadzie: pomoc i wezwania, których nic już nie uzasadnia.
+func drop_stale_coalition_support(state: Node) -> void:
+	var cm := CoalitionManager.new()
+	for war: War in state.active_wars:
+		for id: String in war.coalition_supporters.keys():
+			if cm.supported_side(state, war, id) != war.coalition_supporters[id]:
+				war.coalition_supporters.erase(id)
+	for offer: Dictionary in state.pending_support_calls:
+		if offer["as_member"]:
+			offer["as_member"] = cm.supported_side(state, offer["war"], offer["religion_id"]) == offer["side_id"]
+	_drop_calls(state, _has_no_role)
+
+func _has_no_role(offer: Dictionary) -> bool:
+	return not offer["as_ally"] and not offer["as_member"]
+
+# Czy któraś z tych religii pomaga w wojnie przeciw drugiej albo należy do koalicji przeciw niej.
+func are_opposed(state: Node, a_id: String, b_id: String) -> bool:
+	return CoalitionManager.new().are_opponents(state, a_id, b_id) or state.active_wars.any(func(war: War) -> bool:
+		return (war.has_side(b_id) and a_id in supporters(war, war.other_side(b_id))) \
+				or (war.has_side(a_id) and b_id in supporters(war, war.other_side(a_id))))
+
 # Każdy koniec wojny (WarManager._end_war).
 func end_war(state: Node, war: War) -> void:
 	war.ally_supporters.clear()
@@ -164,8 +211,10 @@ func end_allied_support(state: Node, a_id: String, b_id: String) -> void:
 			war.ally_supporters.erase(b_id)
 		elif war.defender_id == b_id:
 			war.ally_supporters.erase(a_id)
-	_drop_calls(state, func(offer: Dictionary) -> bool:
-		return offer["religion_id"] in [a_id, b_id] and offer["side_id"] in [a_id, b_id])
+	for offer: Dictionary in state.pending_support_calls:
+		if offer["religion_id"] in [a_id, b_id] and offer["side_id"] in [a_id, b_id]:
+			offer["as_ally"] = false
+	_drop_calls(state, _has_no_role)
 
 # Pokonana religia nikogo nie wspiera i nikt nie wspiera jej.
 func on_defeat(state: Node, religion_id: String) -> void:
diff --git a/scripts/ui/DiplomacyTexts.gd b/scripts/ui/DiplomacyTexts.gd
index 27d79f3..1f13574 100644
--- a/scripts/ui/DiplomacyTexts.gd
+++ b/scripts/ui/DiplomacyTexts.gd
@@ -8,6 +8,7 @@ const UNAVAILABLE: String = "Niedostępne."
 const COMMON: Dictionary = {
 	"target_defeated": UIConstants.TARGET_DEFEATED_TEXT,
 	"at_war": "Toczycie ze sobą wojnę.",
+	"opposed": "Jedno z Was wspiera wroga drugiego w wojnie albo należy do koalicji przeciw niemu.",
 }
 
 static func alliance(state: Node, player_id: String, target_id: String) -> String:
diff --git a/scripts/ui/dialogs/WarDecisionDialog.gd b/scripts/ui/dialogs/WarDecisionDialog.gd
index fb171e9..1f880bc 100644
--- a/scripts/ui/dialogs/WarDecisionDialog.gd
+++ b/scripts/ui/dialogs/WarDecisionDialog.gd
@@ -68,13 +68,19 @@ func show_support_call(offer: Dictionary) -> void:
 	var lines: Array[String] = [
 		"Trwa wojna, przeciwnik: %s. Dołożysz %d%% swojej siły, ale sam nie wchodzisz w wojnę." % [
 			enemy.display_name, roundi(sm.share(offer["war"], player.id, _state) * 100.0)],
-		"Jako sojusznik pomagasz tylko bronić i odbijać ziemie zaatakowanego.",
 		"Koszt: +%d zmęczenia na turę za tę wojnę, a napięcie z przeciwnikiem wzrośnie o %d (teraz %s). Pomoc kończy się sama z końcem wojny albo przy zmęczeniu %d." % [
 			int(SupportManager.WEARINESS_PER_TURN), int(SupportManager.TENSION_INCREASE),
-			UIConstants.format_number(0.0 if rel == null else rel.military_tension), int(SupportManager.WEARINESS_LIMIT)],
-		"Odmowa zrywa sojusz: −%d prestiżu, a napięcie między wami +%d." % [
-			DiplomacyManager.BREAK_ALLIANCE_PRESTIGE_LOSS, int(DiplomacyManager.BREAK_ALLIANCE_TENSION_INCREASE)]]
-	var lost := sm.lost_support(_state, player.id, offer["side_id"], "")
+			UIConstants.format_number(0.0 if rel == null else rel.military_tension), int(SupportManager.WEARINESS_LIMIT)]]
+	if not offer["as_member"]:
+		lines.insert(1, "Jako sojusznik pomagasz tylko bronić i odbijać ziemie zaatakowanego.")
+	if offer["as_ally"]:
+		lines.append("Odmowa zrywa sojusz: −%d prestiżu, a napięcie między wami +%d." % [
+			DiplomacyManager.BREAK_ALLIANCE_PRESTIGE_LOSS, int(DiplomacyManager.BREAK_ALLIANCE_TENSION_INCREASE)])
+	if offer["as_member"]:
+		lines.append("Odmowa oznacza wyjście z koalicji przeciw: %s, −%d prestiżu." % [
+			enemy.display_name, CoalitionManager.LEAVE_PRESTIGE_LOSS])
+	var lost := sm.lost_support(_state, player.id, offer["side_id"] if offer["as_ally"] else "",
+		enemy.id if offer["as_member"] else "")
 	if not lost.is_empty():
 		lines.append("Odmowa zakończy też Twoją pomoc w wojnach: %s." % DiplomacyTexts.war_names(_state, lost))
 	var can_help := sm.can_accept(_state, offer)
```

- [ ] **Step 4:** `TEST` — PASS, 93 / 1395.
- [ ] **Step 5: commit.** `git add scripts/engine/CoalitionManager.gd scripts/engine/DiplomacyManager.gd scripts/engine/SupportManager.gd scripts/ui/DiplomacyTexts.gd scripts/ui/dialogs/WarDecisionDialog.gd tests/engine/test_coalition_support.gd tests/engine/test_coalition_support.gd.uid tests/engine/test_game_state.gd tests/ui/test_war_decision_dialog.gd`, commit `feat: koalicja wspiera członków w wojnach z celem (spec 23)`.

### Task 8: NPC zwołuje koalicje i liczy wsparcie przed wojną

**Files:** Kod: `scripts/engine/AIManager.gd`, `scripts/engine/SupportManager.gd`, `scripts/engine/TurnManager.gd`, `scripts/engine/War.gd`, `scripts/engine/WarManager.gd`. Testy: `tests/engine/test_ai_manager.gd`, `tests/engine/test_defeat_theology.gd`, `tests/engine/test_npc_coalitions.gd`, `tests/engine/test_turn_manager.gd`, `tests/engine/test_war_declaration.gd`.

`SupportManager.forecast` buduje tymczasową wojnę z tymi, którzy odpowiedzą, i odejmuje od siły napastnika koszt casus belli. `should_declare_war` rezygnuje poniżej 35%. NPC zwołują koalicje między interdyktami a dyplomacją.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/engine/test_ai_manager.gd b/tests/engine/test_ai_manager.gd
index 9ca124d..4b007dd 100644
--- a/tests/engine/test_ai_manager.gd
+++ b/tests/engine/test_ai_manager.gd
@@ -224,13 +224,13 @@ func test_should_declare_war_true_when_all_conditions_met() -> void:
 	# 1 CB wystarcza dla declare → happy path.
 	var gs := _make_state()
 	var attacker: Religion = gs.get_religion("islam")
-	attacker.prestige = 50
+	attacker.prestige = 500	# dość siły na próg szansy (spec 23, etap 7b)
 	var defender: Religion = gs.get_religion("eastern_christianity")
 	var dm := DiplomacyManager.new()
 	var rel := dm.get_or_create_relation(gs, "islam", "eastern_christianity")
 	rel.military_tension = 80.0
 	var ai := AIManagerScript.new()
-	assert_true(ai.should_declare_war(attacker, defender, gs), "Islam→Eastern: tension 80 + prestige 50 + nawrocenie_mieczem → true")
+	assert_true(ai.should_declare_war(attacker, defender, gs), "Islam→Eastern: tension 80 + prestige 500 + nawrocenie_mieczem → true")
 
 func test_should_declare_war_false_when_self() -> void:
 	var gs := _make_state()
@@ -251,7 +251,7 @@ func test_should_declare_war_false_when_prestige_below_required() -> void:
 func test_should_declare_war_false_when_already_at_war() -> void:
 	var gs := _make_state()
 	var attacker: Religion = gs.get_religion("islam")
-	attacker.prestige = 50
+	attacker.prestige = 500	# bez powodu niżej zaatakowałby (próg szansy z etapu 7b)
 	var defender: Religion = gs.get_religion("eastern_christianity")
 	# Setup existing war.
 	var existing := WarScript.new()
@@ -267,7 +267,7 @@ func test_should_declare_war_false_when_already_at_war() -> void:
 func test_should_declare_war_false_when_allied() -> void:
 	var gs := _make_state()
 	var attacker: Religion = gs.get_religion("islam")
-	attacker.prestige = 50
+	attacker.prestige = 500	# bez powodu niżej zaatakowałby (próg szansy z etapu 7b)
 	var defender: Religion = gs.get_religion("eastern_christianity")
 	var dm := DiplomacyManager.new()
 	var rel := dm.get_or_create_relation(gs, "islam", "eastern_christianity")
@@ -279,7 +279,7 @@ func test_should_declare_war_false_when_allied() -> void:
 func test_should_declare_war_false_when_vassal_relation() -> void:
 	var gs := _make_state()
 	var attacker: Religion = gs.get_religion("islam")
-	attacker.prestige = 50
+	attacker.prestige = 500	# bez powodu niżej zaatakowałby (próg szansy z etapu 7b)
 	var defender: Religion = gs.get_religion("eastern_christianity")
 	defender.suzerain_id = "islam"  # defender is vassal of attacker
 	var dm := DiplomacyManager.new()
@@ -291,7 +291,7 @@ func test_should_declare_war_false_when_same_coalition() -> void:
 	# AC #8: coalition guard. Setup: Islam + Eastern w tej samej coalition.
 	var gs := _make_state()
 	var attacker: Religion = gs.get_religion("islam")
-	attacker.prestige = 50
+	attacker.prestige = 500	# bez powodu niżej zaatakowałby (próg szansy z etapu 7b)
 	var defender: Religion = gs.get_religion("eastern_christianity")
 	var dm := DiplomacyManager.new()
 	dm.get_or_create_relation(gs, "islam", "eastern_christianity").military_tension = 80.0
@@ -304,7 +304,7 @@ func test_should_declare_war_false_when_same_coalition() -> void:
 func test_should_declare_war_false_when_tension_below_threshold() -> void:
 	var gs := _make_state()
 	var attacker: Religion = gs.get_religion("islam")
-	attacker.prestige = 50
+	attacker.prestige = 500	# bez powodu niżej zaatakowałby (próg szansy z etapu 7b)
 	var defender: Religion = gs.get_religion("eastern_christianity")
 	var dm := DiplomacyManager.new()
 	dm.get_or_create_relation(gs, "islam", "eastern_christianity").military_tension = 69.0  # próg ostry 70
@@ -315,7 +315,7 @@ func test_choose_war_target_returns_empty_when_rng_above_threshold() -> void:
 	# Seeded RNG seed=0 → first randf()=0.2023 (>= AI_WAR_DECLARE_CHANCE=0.2) → {} regardless of eligible targets.
 	var gs := _make_state()
 	var attacker: Religion = gs.get_religion("islam")
-	attacker.prestige = 50
+	attacker.prestige = 500	# bez powodu niżej zaatakowałby (próg szansy z etapu 7b)
 	# Setup eligible target (tension 80) — to prove RNG gate blocks even with available target.
 	var dm := DiplomacyManager.new()
 	dm.get_or_create_relation(gs, "islam", "eastern_christianity").military_tension = 80.0
@@ -330,7 +330,7 @@ func test_choose_war_target_picks_highest_tension() -> void:
 	# Seeded RNG seed=13 → first randf()=0.0621 (< 0.2) — gate passes.
 	var gs := _make_state()
 	var attacker: Religion = gs.get_religion("islam")
-	attacker.prestige = 50
+	attacker.prestige = 500	# dość siły na próg szansy (spec 23, etap 7b)
 	var dm := DiplomacyManager.new()
 	dm.get_or_create_relation(gs, "islam", "eastern_christianity").military_tension = 80.0
 	dm.get_or_create_relation(gs, "islam", "zoroastrianism").military_tension = 90.0
diff --git a/tests/engine/test_defeat_theology.gd b/tests/engine/test_defeat_theology.gd
index 23c3a07..2b873d1 100644
--- a/tests/engine/test_defeat_theology.gd
+++ b/tests/engine/test_defeat_theology.gd
@@ -28,6 +28,7 @@ func test_npc_does_not_declare_a_war_it_would_lose_by_exhaustion() -> void:
 	var slavs: Religion = gs.get_religion("slavic_paganism")
 	var east: Religion = gs.get_religion("eastern_christianity")
 	DiplomacyManager.new().get_or_create_relation(gs, slavs.id, east.id).military_tension = 80.0
+	slavs.prestige = 2000	# dość siły na próg szansy mimo zmęczenia (spec 23, etap 7b)
 	var limit := _exhaustion_limit()
 	slavs.war_weariness = limit
 	assert_false(AIManager.new().should_declare_war(slavs, east, gs))
@@ -40,6 +41,7 @@ func test_nobody_declares_war_on_an_exhausted_defender() -> void:
 	var slavs: Religion = gs.get_religion("slavic_paganism")
 	var east: Religion = gs.get_religion("eastern_christianity")
 	DiplomacyManager.new().get_or_create_relation(gs, slavs.id, east.id).military_tension = 80.0
+	slavs.prestige = 2000	# dość siły na próg szansy (spec 23, etap 7b)
 	var limit := _exhaustion_limit()
 	var prestige := slavs.prestige
 	east.war_weariness = limit
diff --git a/tests/engine/test_npc_coalitions.gd b/tests/engine/test_npc_coalitions.gd
new file mode 100644
index 0000000..684486c
--- /dev/null
+++ b/tests/engine/test_npc_coalitions.gd
@@ -0,0 +1,162 @@
+extends GutTest
+
+# Spec 23 etap 7b: NPC zwołuje koalicje i przed wojną liczy wsparcie obrońcy.
+const GameStateScript := preload("res://scripts/engine/GameState.gd")
+const SLAVS := "slavic_paganism"
+const EAST := "eastern_christianity"
+const WEST := "western_christianity"
+const COPTS := "coptic_christianity"
+const ISLAM := "islam"
+
+var wm := WarManager.new()
+var dm := DiplomacyManager.new()
+var cm := CoalitionManager.new()
+var sm := SupportManager.new()
+
+class QuietAI extends AIManager:
+	func should_dispatch_scholar(_religion: Religion) -> bool:
+		return false
+	func should_preach(_religion: Religion) -> bool:
+		return false
+	func should_attack_in_war(_striker: Religion, _war: War) -> bool:
+		return false
+	func choose_war_target(_state: Node, _attacker: Religion, _only_id: String = "") -> Dictionary:
+		return {}
+	func should_interdict() -> bool:
+		return false
+	func should_start_diplomacy() -> bool:
+		return false
+	func should_call_coalition() -> bool:
+		return true
+
+# Cel to Słowianie, potępieni interdyktem.
+func _state(player_id: String = ISLAM) -> Node:
+	var gs: Node = GameStateScript.new()
+	autofree(gs)
+	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
+	gs.initialize(player_id, ReligionLoader.with_provinces(
+		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
+	for religion: Religion in gs.all_religions():
+		religion.prestige = 100
+	gs.get_religion(SLAVS).condemned_until = 100
+	_tense(gs, EAST, 60.0)
+	_tense(gs, COPTS, 45.0)
+	return gs
+
+func _tense(gs: Node, id: String, tension: float) -> void:
+	dm.get_or_create_relation(gs, id, SLAVS).military_tension = tension
+
+func _turn(gs: Node, ai: AIManager = QuietAI.new()) -> void:
+	var tm := TurnManager.new()
+	tm.set_ai_override(ai)
+	tm.process_turn(gs)
+
+func _target(gs: Node, id: String) -> String:
+	return AIManager.new().choose_coalition_target(gs, gs.get_religion(id))
+
+func test_an_npc_convenes_against_the_target_with_the_highest_tension() -> void:
+	var gs := _state()
+	assert_eq(_target(gs, EAST), SLAVS)
+	gs.get_religion(WEST).condemned_until = 100
+	dm.get_or_create_relation(gs, EAST, WEST).military_tension = 70.0
+	dm.get_or_create_relation(gs, COPTS, WEST).military_tension = 45.0
+	assert_eq(_target(gs, EAST), WEST)
+	_turn(gs)
+	assert_eq(cm.find_against(gs, WEST).convener_id, EAST)
+
+func test_what_stops_an_npc() -> void:
+	for why: String in ["tension", "prestige", "reason", "nobody", "chance"]:
+		var gs := _state()
+		match why:
+			"tension": _tense(gs, EAST, AIManager.AI_COALITION_TENSION - 1.0)
+			"prestige": gs.get_religion(EAST).prestige = AIManager.AI_COALITION_MIN_PRESTIGE - 1
+			"reason": gs.get_religion(SLAVS).condemned_until = 0
+			"nobody": _tense(gs, COPTS, 0.0)
+		if why == "chance":
+			var rng := RandomNumberGenerator.new()
+			rng.seed = 1
+			var ai := AIManager.new(rng)
+			var calls := 0
+			for i in 1000:
+				calls += int(ai.should_call_coalition())
+			assert_between(calls, 150, 250, "20% na turę")
+		else:
+			assert_eq(_target(gs, EAST), "", why)
+
+# Koalicja przeciw graczowi (Słowianie) dopiero po okresie ochronnym albo po prowokacji.
+func test_the_player_is_protected_during_the_grace_period() -> void:
+	for row: Array in [[TurnManager.NPC_GRACE_TURNS, false, false], [TurnManager.NPC_GRACE_TURNS, true, true],
+			[TurnManager.NPC_GRACE_TURNS + 1, false, true]]:
+		var gs := _state(SLAVS)
+		gs.current_turn = row[0]
+		if row[1]:
+			gs.provoked_by_player[EAST] = true
+		_turn(gs)
+		assert_eq(cm.find_against(gs, SLAVS) != null, row[2], str(row))
+
+func test_npcs_convene_against_each_other_from_the_first_turn() -> void:
+	var gs := _state()
+	_turn(gs)
+	assert_not_null(cm.find_against(gs, SLAVS))
+
+# === Prognoza przed wojną ===
+
+func _ally(gs: Node, a: String, b: String) -> void:
+	dm.get_or_create_relation(gs, a, b).alliance_active = true
+
+func test_the_forecast_matches_the_war_and_changes_nothing() -> void:
+	for cb: String in ["border_dispute", "rewanz"]:	# różny koszt i premia
+		_assert_forecast_matches(cb)
+
+func _assert_forecast_matches(cb: String) -> void:
+	var gs := _state()
+	gs.get_religion(SLAVS).prestige = 40
+	gs.get_religion(SLAVS).interdict_grievance_from_id = EAST
+	gs.get_religion(SLAVS).interdict_grievance_until = gs.current_turn + 5
+	_ally(gs, WEST, EAST)
+	_ally(gs, COPTS, EAST)
+	gs.get_religion(COPTS).war_weariness = 70.0	# odmówi
+	var relations: int = gs.relations.size()
+	var forecast := sm.forecast(gs, SLAVS, EAST, cb)
+	assert_eq(sm.supporters(forecast, EAST), [WEST] as Array[String])
+	assert_eq(gs.get_religion(SLAVS).prestige, 40)
+	assert_eq(gs.active_wars.size(), 0)
+	assert_eq(gs.relations.size(), relations)
+	assert_eq(gs.turn_events, [] as Array[Dictionary])
+	assert_eq(gs.pending_support_calls.size(), 0)
+	var chance := wm.win_chance(forecast, SLAVS, "tracja", gs)
+	var war := wm.declare_war(SLAVS, EAST, cb, gs)
+	assert_eq(sm.supporters(war, EAST), sm.supporters(forecast, EAST))
+	assert_lt(gs.get_religion(SLAVS).prestige, 40, "koszt zapłacony")
+	assert_almost_eq(wm.win_chance(war, SLAVS, "tracja", gs), chance, 0.0001, cb)
+
+func test_the_forecast_counts_the_coalition_on_both_sides() -> void:
+	var gs := _state()
+	assert_true(cm.convene(gs, EAST, SLAVS))
+	assert_eq(sm.supporters(sm.forecast(gs, EAST, SLAVS, "border_dispute"), EAST), [COPTS] as Array[String])
+	assert_eq(sm.supporters(sm.forecast(gs, SLAVS, EAST, "border_dispute"), EAST), [COPTS] as Array[String])
+
+func test_an_npc_gives_up_a_war_it_would_lose_because_of_the_support() -> void:
+	var gs := _state()
+	gs.get_religion(SLAVS).condemned_until = 0
+	_tense(gs, EAST, 80.0)
+	var slavs: Religion = gs.get_religion(SLAVS)
+	var east: Religion = gs.get_religion(EAST)
+	east.prestige = 0
+	while AIManager.best_attack_chance(sm.forecast(gs, SLAVS, EAST, "border_dispute"), gs) > 0.40:
+		east.prestige += 5
+	assert_true(AIManager.new().should_declare_war(slavs, east, gs))
+	_ally(gs, WEST, EAST)
+	gs.get_religion(WEST).prestige = 1000
+	assert_lt(AIManager.best_attack_chance(sm.forecast(gs, SLAVS, EAST, "border_dispute"), gs),
+		AIManager.AI_WAR_MIN_WIN_CHANCE)
+	assert_false(AIManager.new().should_declare_war(slavs, east, gs))
+
+func test_the_check_uses_no_dice() -> void:
+	var gs := _state()
+	_tense(gs, EAST, 80.0)
+	var rng := RandomNumberGenerator.new()
+	rng.seed = 7
+	var before := rng.state
+	AIManager.new(rng).should_declare_war(gs.get_religion(SLAVS), gs.get_religion(EAST), gs)
+	assert_eq(rng.state, before)
diff --git a/tests/engine/test_npc_coalitions.gd.uid b/tests/engine/test_npc_coalitions.gd.uid
new file mode 100644
index 0000000..8e55976
--- /dev/null
+++ b/tests/engine/test_npc_coalitions.gd.uid
@@ -0,0 +1 @@
+uid://dqghw8i6g1aov
diff --git a/tests/engine/test_turn_manager.gd b/tests/engine/test_turn_manager.gd
index 223e30f..4176199 100644
--- a/tests/engine/test_turn_manager.gd
+++ b/tests/engine/test_turn_manager.gd
@@ -521,6 +521,7 @@ func test_npc_declares_war_when_tension_high() -> void:
 	for r: Religion in gs.all_religions():
 		if r.id != gs.player_religion_id and r.id != "western_christianity":
 			r.prestige = 0
+	gs.get_religion("eastern_christianity").war_weariness = 75.0	# słaby obrońca: próg szansy z etapu 7b
 	var initial_wars: int = gs.active_wars.size()
 	tm.process_turn(gs)
 	# Western should declare war.
diff --git a/tests/engine/test_war_declaration.gd b/tests/engine/test_war_declaration.gd
index d4007ee..b6b18aa 100644
--- a/tests/engine/test_war_declaration.gd
+++ b/tests/engine/test_war_declaration.gd
@@ -95,6 +95,8 @@ func test_npc_skips_a_casus_belli_it_cannot_afford() -> void:
 	var attacker: Religion = gs.get_religion("arabian_paganism")
 	var defender: Religion = gs.get_religion("islam")
 	DiplomacyManager.new().get_or_create_relation(gs, attacker.id, defender.id).military_tension = 80.0
+	defender.prestige = 0	# słaby obrońca: próg szansy tu nie przeszkadza (spec 23, etap 7b)
+	defender.war_weariness = 75.0
 	attacker.prestige = 2 * WarManager.DECLARE_WAR_PRESTIGE - 1
 	assert_false(AIManager.new().should_declare_war(attacker, defender, gs))
 	attacker.prestige = 2 * WarManager.DECLARE_WAR_PRESTIGE
```

- [ ] **Step 2: FAIL.** `godot --headless --path . --import`, potem pliki z listy. Oczekiwane: `Parse Error: Cannot find member "AI_COALITION_TENSION"` (GUT pomija `test_npc_coalitions.gd`, 8 testów). Pozostałe zmienione pliki przechodzą od razu: silniejszy napastnik wypowiada wojnę także według starych reguł. Bez tych zmian testy oczekujące wojny nie przeszłyby po kroku 3, a sześć testów oczekujących jej braku przestałoby badać swoją regułę.

- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/AIManager.gd b/scripts/engine/AIManager.gd
index a53d8fb..b43b952 100644
--- a/scripts/engine/AIManager.gd
+++ b/scripts/engine/AIManager.gd
@@ -11,6 +11,7 @@ const AI_SCHOLAR_DISPATCH_CHANCE := 0.15
 # === Plan 20: war declarations + peace ===
 const AI_WAR_TENSION_THRESHOLD := 70.0
 const AI_WAR_DECLARE_CHANCE := 0.2
+const AI_WAR_MIN_WIN_CHANCE := 0.35	# w najlepszym ataku, razem ze wsparciem obu stron (spec 23, etap 7b)
 const AI_PEACE_ATTACKER_WEARINESS_GIVE_UP := 70.0
 const AI_PEACE_DEFENDER_WEARINESS := 60.0
 
@@ -32,6 +33,11 @@ const AI_DIPLOMACY_TENSION := 50.0	# partner: napięcie poniżej; sojusznik: zer
 const AI_BREAK_ALLIANCE_CHANCE := 0.2	# na turę i wrogiego sojusznika
 const AI_RENOUNCE_TURNS_LEFT := 5	# tyle tur przed porażką przez wasalstwo NPC wypowiada zwierzchnictwo
 
+# === Spec 23 etap 7b: koalicje ===
+const AI_COALITION_TENSION := 50.0
+const AI_COALITION_MIN_PRESTIGE := 50
+const AI_COALITION_CHANCE := 0.2	# na turę, gdy jest przeciw komu
+
 var rng: RandomNumberGenerator
 
 func _init(injected_rng: RandomNumberGenerator = null) -> void:
@@ -121,7 +127,19 @@ func should_declare_war(attacker: Religion, defender: Religion, state: Node) ->
 	if rel.military_tension < AI_WAR_TENSION_THRESHOLD:
 		return false
 	# Wyczerpanie obu stron, traktaty, CB, prestiż na jego koszt i brak trwającej wojny tej pary — wspólna bramka z UI.
-	return not wm.declarable_casus_belli(attacker, defender, state).is_empty()
+	var cbs := wm.declarable_casus_belli(attacker, defender, state)
+	if cbs.is_empty():
+		return false
+	var war := SupportManager.new().forecast(state, attacker.id, defender.id, cbs[0])
+	return best_attack_chance(war, state) >= AI_WAR_MIN_WIN_CHANCE
+
+# Szansa napastnika w jego najlepszym ataku; 0 = nie ma czego atakować.
+static func best_attack_chance(war: War, state: Node) -> float:
+	var wm := WarManager.new()
+	var best := 0.0
+	for province_id: String in wm.attackable_provinces(war, war.attacker_id, state):
+		best = maxf(best, wm.win_chance(war, war.attacker_id, province_id, state))
+	return best
 
 # only_id != "" zawęża wybór do jednej religii.
 func choose_war_target(state: Node, attacker: Religion, only_id: String = "") -> Dictionary:
@@ -154,6 +172,26 @@ func choose_war_target(state: Node, attacker: Religion, only_id: String = "") ->
 static func accepts_support_call(state: Node, npc: Religion, enemy_id: String) -> bool:
 	return not SupportManager.new().is_tired(npc) and not DiplomacyManager.new().has_bond(state, npc.id, enemy_id)
 
+func should_call_coalition() -> bool:
+	return rng.randf() < AI_COALITION_CHANCE
+
+# Przeciw komu ta religia może zwołać koalicję: największe napięcie; "" = przeciw nikomu. except_id = nietykalny.
+func choose_coalition_target(state: Node, religion: Religion, except_id: String = "") -> String:
+	if religion.prestige < AI_COALITION_MIN_PRESTIGE:
+		return ""
+	var dm := DiplomacyManager.new()
+	var cm := CoalitionManager.new()
+	var best := ""
+	var best_tension := 0.0
+	for target: Religion in state.all_religions():
+		var rel := dm.find_relation(state, religion.id, target.id)
+		if target.id in [religion.id, except_id] or rel == null or rel.military_tension < AI_COALITION_TENSION \
+				or rel.military_tension <= best_tension or cm.block_reason(state, religion.id, target.id) != "":
+			continue
+		best = target.id
+		best_tension = rel.military_tension
+	return best
+
 static func accepts_coalition(npc: Religion) -> bool:
 	return not SupportManager.new().is_tired(npc)
 
diff --git a/scripts/engine/SupportManager.gd b/scripts/engine/SupportManager.gd
index 93cca12..0cf81d0 100644
--- a/scripts/engine/SupportManager.gd
+++ b/scripts/engine/SupportManager.gd
@@ -82,6 +82,26 @@ func lost_support(state: Node, religion_id: String, ally_id: String, target_id:
 			result.append(war)
 	return result
 
+# Wojna, której jeszcze nie ma, z tymi, którzy odpowiedzą na wezwanie: do oceny szans przed wypowiedzeniem.
+# Nigdy nie trafia do GameState, nic nie zmienia i nie losuje. Siłę napastnika liczy po zapłacie za to CB.
+# O graczu zakładamy, że pomoże, jeśli może.
+func forecast(state: Node, attacker_id: String, defender_id: String, cb: String) -> War:
+	var war := War.new()
+	war.attacker_id = attacker_id
+	war.defender_id = defender_id
+	war.casus_belli = cb
+	war.unpaid_prestige = WarManager.new().declare_cost(cb)
+	war.state = "BATTLING"
+	for offer: Dictionary in callees(state, war):
+		var religion: Religion = state.get_religion(offer["religion_id"])
+		var helps := not is_tired(religion) if religion.id == state.player_religion_id \
+				else AIManager.accepts_support_call(state, religion, enemy_id(offer))
+		if helps and offer["as_ally"]:
+			war.ally_supporters.append(religion.id)
+		if helps and offer["as_member"]:
+			war.coalition_supporters[religion.id] = offer["side_id"]
+	return war
+
 func call_supporters(state: Node, war: War) -> void:
 	for offer: Dictionary in callees(state, war):
 		var religion: Religion = state.get_religion(offer["religion_id"])
diff --git a/scripts/engine/TurnManager.gd b/scripts/engine/TurnManager.gd
index 89ffdc3..4f23e18 100644
--- a/scripts/engine/TurnManager.gd
+++ b/scripts/engine/TurnManager.gd
@@ -56,6 +56,7 @@ func process_turn(state: Node) -> void:
 	_npc_offer_peace(state)
 	_npc_declare_wars(state)
 	_npc_proclaim_interdicts(state)
+	_npc_call_coalitions(state)
 	_npc_diplomacy(state)
 	_process_missionaries(state)
 	_process_diplomacy(state)
@@ -213,6 +214,19 @@ func _npc_proclaim_interdicts(state: Node) -> void:
 		if target_id != "" and ai.should_interdict():
 			dm.proclaim_interdict(state, religion.id, target_id)
 
+# Po wojnach i interdyktach tej tury, bo to one dają powód. Przeciw NPC działa od pierwszej tury; gracza chroni
+# NPC_GRACE_TURNS, chyba że sprowokował tę religię.
+func _npc_call_coalitions(state: Node) -> void:
+	var ai := _get_ai()
+	var cm := CoalitionManager.new()
+	for religion: Religion in state.all_religions():
+		if religion.id == state.player_religion_id or religion.defeated_at_turn != -1:
+			continue
+		var target_id := ai.choose_coalition_target(state, religion,
+			state.player_religion_id if _is_held_back(state, religion) else "")
+		if target_id != "" and ai.should_call_coalition():
+			cm.convene(state, religion.id, target_id)
+
 # Działa od pierwszej tury: NPC_GRACE_TURNS dotyczy tylko wrogich działań. Po wojnach i interdyktach, żeby NPC nie
 # szukał przyjaźni z religią, którą właśnie zaatakował, a zaatakowany od razu mógł prosić o patronat.
 func _npc_diplomacy(state: Node) -> void:
diff --git a/scripts/engine/War.gd b/scripts/engine/War.gd
index 35be4ad..d66d708 100644
--- a/scripts/engine/War.gd
+++ b/scripts/engine/War.gd
@@ -17,6 +17,7 @@ extends Resource
 @export var coalition_supporters: Dictionary = {}	# członek koalicji → wspierana strona wojny
 @export var withdrawn: Array[String] = []	# wspierali, ale wyczerpali się; w tej wojnie już nie wracają
 @export var tension_raised: Array[String] = []	# "wspierający>przeciwnik": pomoc podnosi napięcie raz na wojnę
+@export var unpaid_prestige: int = 0		# tylko w prognozie: koszt wypowiedzenia, którego napastnik jeszcze nie zapłacił
 @export var outcome: String = ""			# "" | WIN | LOSS | DRAW (po ENDED)
 
 func has_side(religion_id: String) -> bool:
diff --git a/scripts/engine/WarManager.gd b/scripts/engine/WarManager.gd
index f7a68af..0486883 100644
--- a/scripts/engine/WarManager.gd
+++ b/scripts/engine/WarManager.gd
@@ -231,7 +231,8 @@ func compute_army_strength(religion: Religion, target_province: Province, war: W
 	var pop_total := 0
 	for p: Province in owned:
 		pop_total += p.population
-	var base := float(pop_total) * BASE_POPULATION_FACTOR + float(religion.prestige) * BASE_PRESTIGE_FACTOR
+	var prestige := maxi(0, religion.prestige - war.unpaid_prestige) if religion.id == war.attacker_id else religion.prestige
+	var base := float(pop_total) * BASE_POPULATION_FACTOR + float(prestige) * BASE_PRESTIGE_FACTOR
 	var axis_modifier := 0.0
 	for rule: Dictionary in AXIS_STRENGTH_MODIFIERS:
 		var axis: String = rule["axis"]
```

- [ ] **Step 4:** `TEST` — PASS, 94 / 1403. Zwróć uwagę na `test_war_reachability.gd` i `test_full_game.gd`: mają przechodzić bez zmian.
- [ ] **Step 5: commit.** `git add scripts/engine/AIManager.gd scripts/engine/SupportManager.gd scripts/engine/TurnManager.gd scripts/engine/War.gd scripts/engine/WarManager.gd tests/engine/test_ai_manager.gd tests/engine/test_defeat_theology.gd tests/engine/test_npc_coalitions.gd tests/engine/test_npc_coalitions.gd.uid tests/engine/test_turn_manager.gd tests/engine/test_war_declaration.gd`, commit `feat: NPC zwołuje koalicje i liczy wsparcie przed wojną (spec 23)`.

## Chunk 4: gracz i UI

### Task 9: zaproszenie gracza do koalicji

**Files:** Kod: `scripts/engine/CoalitionManager.gd`, `scripts/engine/GameState.gd`, `scripts/engine/SupportManager.gd`, `scripts/engine/TurnManager.gd`, `scripts/ui/DiplomacyTexts.gd`, `scripts/ui/MainShell.gd`, `scripts/ui/TurnSummary.gd`, `scripts/ui/dialogs/WarDecisionDialog.gd`. Testy: `tests/engine/test_game_state.gd`, `tests/engine/test_npc_coalitions.gd`, `tests/engine/test_turn_events.gd`, `tests/ui/test_turn_summary.gd`, `tests/ui/test_war_decision_dialog.gd`.

Zwołana koalicja działa od razu, a gracz może do niej dołączyć z okienka. Gdy zgodzić się może tylko gracz, koalicja powstaje i kosztuje dopiero po jego zgodzie. Ważność zaproszenia jest sprawdzana przed pokazaniem i przy odpowiedzi. Okienko wymienia, komu gracz od razu pomoże i kto pomoże jemu.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/engine/test_game_state.gd b/tests/engine/test_game_state.gd
index 9ddf0d0..38ea129 100644
--- a/tests/engine/test_game_state.gd
+++ b/tests/engine/test_game_state.gd
@@ -225,6 +225,14 @@ func test_reset_clears_pending_condemnations():
 	gs.reset()
 	assert_eq(gs.pending_condemnations.size(), 0)
 
+func test_reset_clears_coalition_invites():
+	var gs := _fresh_state()
+	gs.pending_coalition_invites.append({"from_id": "islam", "target_id": "x"})
+	gs.coalition_invite_after["x"] = 11
+	gs.reset()
+	assert_eq(gs.pending_coalition_invites.size(), 0)
+	assert_eq(gs.coalition_invite_after.size(), 0)
+
 func test_reset_clears_proposals():
 	var gs := _fresh_state()
 	gs.pending_proposals.append({"kind": "alliance", "from_id": "islam", "to_id": "x", "axis": "", "turn": 1})
diff --git a/tests/engine/test_npc_coalitions.gd b/tests/engine/test_npc_coalitions.gd
index 684486c..92a580b 100644
--- a/tests/engine/test_npc_coalitions.gd
+++ b/tests/engine/test_npc_coalitions.gd
@@ -99,6 +99,68 @@ func test_npcs_convene_against_each_other_from_the_first_turn() -> void:
 	_turn(gs)
 	assert_not_null(cm.find_against(gs, SLAVS))
 
+# === Zaproszenie gracza ===
+
+# Gracz to Koptowie: poza nim chętny bywa tylko Zachód.
+func test_the_player_joins_a_coalition_that_already_works() -> void:
+	var gs := _state(COPTS)
+	_tense(gs, WEST, 45.0)
+	assert_true(cm.convene(gs, EAST, SLAVS))
+	var coalition := cm.find_against(gs, SLAVS)
+	assert_eq(coalition.members, [EAST, WEST] as Array[String])
+	var offer: Dictionary = gs.pending_coalition_invites[0]
+	assert_eq(offer, {"from_id": EAST, "target_id": SLAVS})
+	assert_true(cm.answer_invite(gs, offer, true))
+	assert_has(coalition.members, COPTS)
+	assert_eq(gs.pending_coalition_invites.size(), 0)
+	assert_false(cm.answer_invite(gs, offer, true), "drugi raz nic")
+	assert_eq(coalition.members.count(COPTS), 1)
+
+func test_with_only_the_player_willing_the_coalition_waits_for_the_answer() -> void:
+	for accept: bool in [true, false]:
+		var gs := _state(COPTS)
+		assert_true(cm.convene(gs, EAST, SLAVS))
+		assert_null(cm.find_against(gs, SLAVS))
+		assert_eq(gs.get_religion(EAST).prestige, 100, "płaci dopiero po zgodzie")
+		assert_eq(cm.answer_invite(gs, gs.pending_coalition_invites[0], accept), accept)
+		assert_eq(cm.find_against(gs, SLAVS) != null, accept)
+		assert_eq(gs.get_religion(EAST).prestige, 80 if accept else 100)
+
+func test_nobody_asks_the_player_about_the_same_target_again_for_ten_turns() -> void:
+	var gs := _state(COPTS)
+	assert_true(cm.convene(gs, EAST, SLAVS))
+	cm.answer_invite(gs, gs.pending_coalition_invites[0], false)
+	assert_eq(cm.block_reason(gs, EAST, SLAVS), "nobody")
+	gs.current_turn += CoalitionManager.INVITE_INTERVAL_TURNS - 1
+	assert_eq(cm.block_reason(gs, EAST, SLAVS), "nobody")
+	gs.current_turn += 1
+	assert_eq(cm.block_reason(gs, EAST, SLAVS), "")
+
+func test_a_tired_player_is_not_invited() -> void:
+	var gs := _state(COPTS)
+	gs.get_religion(COPTS).war_weariness = SupportManager.WEARINESS_LIMIT
+	assert_eq(cm.block_reason(gs, EAST, SLAVS), "nobody")
+
+func test_an_outdated_invite_does_nothing() -> void:
+	for how: String in ["reason", "prestige", "tension", "defeat", "game_over", "end_turn"]:
+		var gs := _state(COPTS)
+		assert_true(cm.convene(gs, EAST, SLAVS))
+		var offer: Dictionary = gs.pending_coalition_invites[0]
+		match how:
+			"reason": gs.get_religion(SLAVS).condemned_until = 0
+			"prestige": gs.get_religion(EAST).prestige = 0
+			"tension": _tense(gs, COPTS, 0.0)
+			"defeat": gs.get_religion(COPTS).defeated_at_turn = 1
+			"game_over": gs.game_outcome = GameOutcome.new()
+			"end_turn":
+				gs.get_religion(SLAVS).condemned_until = 0
+				_turn(gs)
+				assert_eq(gs.pending_coalition_invites.size(), 0)
+		assert_false(cm.is_invite_valid(gs, offer), how)
+		assert_false(cm.answer_invite(gs, offer, true), how)
+		assert_null(cm.find_against(gs, SLAVS), how)
+		assert_eq(gs.get_religion(COPTS).prestige >= 100, true, "bez kary: " + how)
+
 # === Prognoza przed wojną ===
 
 func _ally(gs: Node, a: String, b: String) -> void:
diff --git a/tests/engine/test_turn_events.gd b/tests/engine/test_turn_events.gd
index 81ef928..7cc5eb8 100644
--- a/tests/engine/test_turn_events.gd
+++ b/tests/engine/test_turn_events.gd
@@ -126,7 +126,7 @@ func test_the_players_own_diplomacy_waits_for_the_next_summary() -> void:
 	tm.set_ai_override(QuietAI.new())
 	for kind: String in ["alliance_made", "council_held", "alliance_broken", "vassalage_accepted",
 			"vassalage_renounced", "vassal_released", "support_given", "support_refused",
-			"coalition_formed", "coalition_left", "coalition_dissolved"]:
+			"coalition_formed", "coalition_joined", "coalition_left", "coalition_dissolved"]:
 		gs.turn_events.clear()
 		gs.record_event(kind, "islam", EAST)
 		gs.record_event("missionaries_sent", "islam", EAST)
diff --git a/tests/ui/test_turn_summary.gd b/tests/ui/test_turn_summary.gd
index 8429679..07005aa 100644
--- a/tests/ui/test_turn_summary.gd
+++ b/tests/ui/test_turn_summary.gd
@@ -113,7 +113,7 @@ func test_every_event_kind_has_a_text() -> void:
 			"interdict", "condemnation_joined", "alliance_made", "council_held", "missionaries_sent", "alliance_broken",
 			"vassalage_accepted", "vassalage_renounced", "vassal_released", "occupied", "recaptured",
 			"support_called", "support_given", "support_refused", "support_ended",
-			"coalition_formed", "coalition_left", "coalition_dissolved"]:
+			"coalition_formed", "coalition_joined", "coalition_left", "coalition_dissolved"]:
 		for ids: Array in [[EAST, WEST], [WEST, EAST]]:
 			state.turn_events.clear()
 			state.record_event(kind, ids[0], ids[1], "karthago")
diff --git a/tests/ui/test_war_decision_dialog.gd b/tests/ui/test_war_decision_dialog.gd
index 81f13be..e854077 100644
--- a/tests/ui/test_war_decision_dialog.gd
+++ b/tests/ui/test_war_decision_dialog.gd
@@ -719,6 +719,95 @@ func test_an_outdated_call_opens_no_dialog() -> void:
 	assert_null(shell._war_dialog)
 	assert_false(shell.is_end_turn_disabled())
 
+# === Spec 23 etap 7b: zaproszenie do koalicji ===
+
+# Koptowie, Zachód i gracz (Bizancjum) mają napięcie 60 ze Słowianami, którzy napadli Koptów.
+func _coalition_invite(state: Node) -> War:
+	var dm := DiplomacyManager.new()
+	for id: String in ["coptic_christianity", "western_christianity", "eastern_christianity"]:
+		dm.get_or_create_relation(state, id, "slavic_paganism").military_tension = 60.0
+	state.get_religion("coptic_christianity").prestige = 100
+	var war := War.new()
+	war.attacker_id = "slavic_paganism"
+	war.defender_id = "coptic_christianity"
+	war.state = "BATTLING"
+	state.active_wars.append(war)
+	assert_true(CoalitionManager.new().convene(state, "coptic_christianity", "slavic_paganism"))
+	return war
+
+func test_joining_or_refusing_a_coalition() -> void:
+	for joins: bool in [true, false]:
+		var state := _state("eastern_christianity")
+		var war := _coalition_invite(state)
+		var before: int = state.get_player_religion().prestige
+		var shell := await _shell(state)
+		assert_eq(shell._war_dialog.get_node("%TitleLabel").text,
+			"Koalicja przeciw: " + state.get_religion("slavic_paganism").display_name)
+		for part: String in ["Zwołuje: " + state.get_religion("coptic_christianity").display_name,
+				state.get_religion("western_christianity").display_name, "Powód: cel prowadzi wojnę",
+				"30% siły (15%", "za każdą wojnę",
+				"w której od razu pomożesz: %s." % state.get_religion("coptic_christianity").display_name, "Odmowa teraz nic nie kosztuje", "−10 prestiżu"]:
+			assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text, part)
+		assert_false(shell._war_dialog.get_node("%BodyLabel").text.contains("pomogą Ci"))
+		assert_eq(_option(shell, 0).text, "Dołącz")
+		assert_eq(_option(shell, 1).text, "Odmów")
+		assert_true(shell.is_end_turn_disabled())
+		await _assert_dialog_on_screen(shell)
+		_option(shell, 0 if joins else 1).emit_signal("pressed")
+		assert_null(shell._war_dialog)
+		assert_false(shell.is_end_turn_disabled())
+		assert_eq(state.get_player_religion().prestige, before)
+		var coalition := CoalitionManager.new().find_against(state, "slavic_paganism")
+		assert_eq("eastern_christianity" in coalition.members, joins)
+		assert_eq(war.is_supported_by("eastern_christianity"), joins)
+
+func test_an_invitation_tells_a_player_at_war_who_will_help() -> void:
+	var state := _state("eastern_christianity")
+	var own_war := War.new()
+	own_war.attacker_id = "slavic_paganism"
+	own_war.defender_id = "eastern_christianity"
+	own_war.state = "BATTLING"
+	state.active_wars.append(own_war)
+	_coalition_invite(state)
+	state.get_religion("coptic_christianity").war_weariness = SupportManager.WEARINESS_LIMIT	# ten nie pomoże
+	var shell := await _shell(state)
+	assert_string_contains(shell._war_dialog.get_node("%BodyLabel").text,
+		"Walczysz już z celem, więc od razu pomogą Ci: %s." % state.get_religion("western_christianity").display_name)
+	await _assert_dialog_on_screen(shell)
+	_option(shell, 0).emit_signal("pressed")
+	assert_eq(SupportManager.new().supporters(own_war, "eastern_christianity"), ["western_christianity"] as Array[String])
+
+# Wszystkie decyzje naraz: każda się pokazuje i żadna nie blokuje następnej.
+func test_all_kinds_of_decisions_come_one_after_another() -> void:
+	var state := _proposal_state()
+	for religion: Religion in state.all_religions():
+		religion.war_weariness = 0.0
+	_condemnation(state)
+	_annexation_offer(state)
+	_support_call(state)
+	_coalition_invite(state)
+	assert_true(ProposalManager.new().submit(state, "council", "coptic_christianity", "eastern_christianity", "A"))
+	_defeat(state)
+	var shell := await _shell(state)
+	for title: String in ["Klęska w wojnie", "żąda ziem", "Wezwanie na pomoc", "Potępienie", "Koalicja przeciw",
+			"Zaproszenie na sobór"]:
+		assert_not_null(shell._war_dialog, title)
+		if shell._war_dialog == null:
+			return
+		assert_string_contains(shell._war_dialog.get_node("%TitleLabel").text, title)
+		assert_true(shell.is_end_turn_disabled())
+		_option(shell, 1).emit_signal("pressed")
+	assert_null(shell._war_dialog)
+	assert_false(shell.is_end_turn_disabled())
+
+func test_an_outdated_invite_opens_no_dialog() -> void:
+	var state := _state("eastern_christianity")
+	_coalition_invite(state)
+	DiplomacyManager.new().get_or_create_relation(state, "eastern_christianity", "slavic_paganism").military_tension = 0.0
+	var shell := await _shell(state)
+	assert_null(shell._war_dialog)
+	assert_false(shell.is_end_turn_disabled())
+
 func test_an_open_proposal_closes_when_the_game_is_decided() -> void:
 	var state := _proposal_state()
 	assert_true(ProposalManager.new().submit(state, "alliance", "coptic_christianity", "eastern_christianity"))
```

- [ ] **Step 2: FAIL.** Oczekiwane: `Parse Error: Cannot find member "INVITE_INTERVAL_TURNS"` (GUT pomija `test_npc_coalitions.gd`, 13 testów) oraz nie przechodzą `test_reset_clears_coalition_invites`, `test_the_players_own_diplomacy_waits_for_the_next_summary`, `test_every_event_kind_has_a_text`, `test_joining_or_refusing_a_coalition`, `test_an_invitation_tells_a_player_at_war_who_will_help` i `test_all_kinds_of_decisions_come_one_after_another`. `test_an_outdated_invite_opens_no_dialog` przechodzi od razu.

- [ ] **Step 3: kod**

```diff
diff --git a/scripts/engine/CoalitionManager.gd b/scripts/engine/CoalitionManager.gd
index f2b2d5d..a83ae92 100644
--- a/scripts/engine/CoalitionManager.gd
+++ b/scripts/engine/CoalitionManager.gd
@@ -10,6 +10,7 @@ const ANNEXATION_MEMORY_TURNS := 20	# tyle tur, licząc turę aneksji, jest ona
 const DISSOLUTION_TURNS := 5		# tyle tur bez powodu rozwiązuje koalicję
 const LEAVE_PRESTIGE_LOSS := 10
 const MIN_MEMBERS := 2
+const INVITE_INTERVAL_TURNS := 10	# tyle tur przerwy między zaproszeniami gracza przeciw temu samemu celowi
 
 func find_against(state: Node, target_id: String) -> Coalition:
 	for coalition: Coalition in state.active_coalitions:
@@ -49,6 +50,13 @@ func reason(state: Node, target_id: String) -> String:
 # "" = można zwołać; inaczej "invalid" | "game_over" | "target_defeated" | "bond" | "partner" | "exists"
 # | "tension" | "no_reason" | "tired" | "prestige" | "nobody".
 func block_reason(state: Node, convener_id: String, target_id: String) -> String:
+	var own := _convener_block_reason(state, convener_id, target_id)
+	if own != "" or not willing(state, convener_id, target_id).is_empty():
+		return own
+	return "" if can_invite_player(state, convener_id, target_id, [convener_id]) else "nobody"
+
+# Wszystko oprócz chętnych.
+func _convener_block_reason(state: Node, convener_id: String, target_id: String) -> String:
 	var convener: Religion = state.get_religion(convener_id)
 	var target: Religion = state.get_religion(target_id)
 	if convener == null or target == null or convener_id == target_id:
@@ -72,7 +80,7 @@ func block_reason(state: Node, convener_id: String, target_id: String) -> String
 		return "tired"
 	if convener.prestige < PRESTIGE_COST:
 		return "prestige"
-	return "nobody" if willing(state, convener_id, target_id).is_empty() else ""
+	return ""
 
 # NPC, które przyjmą zaproszenie. Bez losowania, więc UI pokazuje to, co się naprawdę stanie.
 func willing(state: Node, convener_id: String, target_id: String) -> Array[String]:
@@ -95,12 +103,51 @@ func can_join(state: Node, religion_id: String, target_id: String, members: Arra
 	return not members.any(func(id: String) -> bool:
 		return wm.find_war(religion_id, id, state) != null or sm.are_opposed(state, religion_id, id))
 
+# Zmęczonego gracza nikt nie pyta, tak jak zmęczony NPC nie przyjmuje.
+func can_invite_player(state: Node, convener_id: String, target_id: String, members: Array[String]) -> bool:
+	var player: Religion = state.get_player_religion()
+	return player != null and player.id != convener_id and not SupportManager.new().is_tired(player) \
+			and state.current_turn >= int(state.coalition_invite_after.get(target_id, 0)) \
+			and can_join(state, player.id, target_id, members)
+
+# NPC odpowiadają od razu, gracz w okienku. Gdy zgodzić się może tylko gracz, koalicja czeka na jego odpowiedź.
 func convene(state: Node, convener_id: String, target_id: String) -> bool:
 	if block_reason(state, convener_id, target_id) != "":
 		return false
 	var members: Array[String] = [convener_id]
 	members.append_array(willing(state, convener_id, target_id))
-	_form(state, target_id, members)
+	var asks_player := can_invite_player(state, convener_id, target_id, members)
+	if members.size() >= MIN_MEMBERS:
+		_form(state, target_id, members)
+	if asks_player:
+		state.pending_coalition_invites.append({"from_id": convener_id, "target_id": target_id})
+		state.coalition_invite_after[target_id] = state.current_turn + INVITE_INTERVAL_TURNS
+	return true
+
+# false = powód, zwołujący, cel albo koalicja zniknęły przed odpowiedzią.
+func is_invite_valid(state: Node, offer: Dictionary) -> bool:
+	if not state.pending_coalition_invites.has(offer) or state.is_game_over():
+		return false
+	var coalition := find_against(state, offer["target_id"])
+	if coalition != null:
+		return coalition.convener_id == offer["from_id"] \
+				and can_join(state, state.player_religion_id, offer["target_id"], coalition.members)
+	return _convener_block_reason(state, offer["from_id"], offer["target_id"]) == "" \
+			and can_join(state, state.player_religion_id, offer["target_id"], [offer["from_id"]])
+
+func answer_invite(state: Node, offer: Dictionary, accept: bool) -> bool:
+	var joins := accept and is_invite_valid(state, offer)
+	state.pending_coalition_invites.erase(offer)
+	if not joins:
+		return false
+	var player_id: String = state.player_religion_id
+	var coalition := find_against(state, offer["target_id"])
+	if coalition == null:
+		_form(state, offer["target_id"], [offer["from_id"], player_id])
+		return true
+	coalition.members.append(player_id)
+	state.record_event("coalition_joined", player_id, offer["target_id"])
+	SupportManager.new().start_coalition_support(state, coalition)
 	return true
 
 func _form(state: Node, target_id: String, members: Array[String]) -> void:
diff --git a/scripts/engine/GameState.gd b/scripts/engine/GameState.gd
index a7c3f59..022d454 100644
--- a/scripts/engine/GameState.gd
+++ b/scripts/engine/GameState.gd
@@ -14,6 +14,8 @@ var pending_peace_offers: Array[PeaceOffer] = []	# od NPC do gracza; ważne do n
 var pending_condemnations: Array[Dictionary] = []	# {from_id: autor, target_id: potępiony}; do najbliższego End Turn
 var pending_support_calls: Array[Dictionary] = []	# wezwania do wsparcia (opis pól w SupportManager); bez odpowiedzi do End Turn = odmowa
 var pending_proposals: Array[Dictionary] = []	# sojusz, sobór albo patronat od NPC (opis pól w ProposalManager); do najbliższego End Turn
+var pending_coalition_invites: Array[Dictionary] = []	# {from_id: zwołujący, target_id: cel}; do najbliższego End Turn, brak odpowiedzi to nie odmowa
+var coalition_invite_after: Dictionary = {}	# cel → tura, od której ktoś znowu może zaprosić gracza przeciw niemu
 var next_proposal_turn: int = 0	# wcześniej żaden NPC nie zwróci się do gracza z propozycją
 var proposal_refused_until: Dictionary = {}	# religia, której gracz odmówił → tura, od której znowu może proponować
 var relations: Array[RelationState] = []
@@ -91,6 +93,8 @@ func reset() -> void:
 	pending_condemnations.clear()
 	pending_support_calls.clear()
 	pending_proposals.clear()
+	pending_coalition_invites.clear()
+	coalition_invite_after.clear()
 	next_proposal_turn = 0
 	proposal_refused_until.clear()
 	relations.clear()
diff --git a/scripts/engine/SupportManager.gd b/scripts/engine/SupportManager.gd
index 0cf81d0..2ac5b4d 100644
--- a/scripts/engine/SupportManager.gd
+++ b/scripts/engine/SupportManager.gd
@@ -161,10 +161,13 @@ func start_coalition_support(state: Node, coalition: Coalition) -> void:
 	for war: War in state.active_wars:
 		for id: String in coalition.members:
 			var side_id := cm.supported_side(state, war, id)
-			if side_id != "" and not war.coalition_supporters.has(id) and not war.withdrawn.has(id) \
-					and not is_tired(state.get_religion(id)):
+			if side_id != "" and not war.coalition_supporters.has(id) and is_fit(state, war, id):
 				add(state, war, id, side_id, false)
 
+# Czy ta religia nie jest zbyt zmęczona, żeby zacząć pomagać w trwającej wojnie.
+func is_fit(state: Node, war: War, religion_id: String) -> bool:
+	return not war.withdrawn.has(religion_id) and not is_tired(state.get_religion(religion_id))
+
 # Po każdym wyjściu z koalicji i po jej rozpadzie: pomoc i wezwania, których nic już nie uzasadnia.
 func drop_stale_coalition_support(state: Node) -> void:
 	var cm := CoalitionManager.new()
diff --git a/scripts/engine/TurnManager.gd b/scripts/engine/TurnManager.gd
index 4f23e18..be2b673 100644
--- a/scripts/engine/TurnManager.gd
+++ b/scripts/engine/TurnManager.gd
@@ -12,7 +12,7 @@ const NPC_GRACE_TURNS := 20	# do tej tury włącznie NPC nie zaczynają wojen, k
 # Zdarzenia z tury gracza, które pokazuje najbliższe podsumowanie; pozostałe gracz widział od razu (spec 23).
 const PLAYER_TURN_KINDS: Array[String] = ["war_prestige", "alliance_made", "alliance_broken", "council_held",
 	"vassalage_accepted", "vassalage_renounced", "vassal_released", "support_given", "support_refused",
-	"coalition_formed", "coalition_left", "coalition_dissolved"]
+	"coalition_formed", "coalition_joined", "coalition_left", "coalition_dissolved"]
 
 # Plan 18: AI override dla test isolation.
 # Produkcja: _get_ai zwraca świeży AIManager (jak inne managery — per-step).
@@ -35,6 +35,7 @@ func process_turn(state: Node) -> void:
 	state.pending_condemnations.clear()
 	# Bez odpowiedzi zostają tylko propozycje, których warunki zniknęły, zanim gracz je zobaczył: to nie odmowa.
 	state.pending_proposals.clear()
+	state.pending_coalition_invites.clear()
 	SupportManager.new().refuse_unanswered(state)
 	_clear_turn_events(state)
 	_expire_ideas(state)
diff --git a/scripts/ui/DiplomacyTexts.gd b/scripts/ui/DiplomacyTexts.gd
index 1f13574..8a81e9d 100644
--- a/scripts/ui/DiplomacyTexts.gd
+++ b/scripts/ui/DiplomacyTexts.gd
@@ -11,6 +11,13 @@ const COMMON: Dictionary = {
 	"opposed": "Jedno z Was wspiera wroga drugiego w wojnie albo należy do koalicji przeciw niemu.",
 }
 
+# Powody z CoalitionManager.reason; uzupełniają „Powód: …”.
+const COALITION_REASONS: Dictionary = {
+	"offensive_war": "prowadzi wojnę, którą sam wypowiedział",
+	"annexation": "niedawno zabrał ziemię w wojnie, którą sam wypowiedział",
+	"condemned": "jest potępiony interdyktem",
+}
+
 static func alliance(state: Node, player_id: String, target_id: String) -> String:
 	var dm := DiplomacyManager.new()
 	var reason := dm.alliance_block_reason(state, player_id, target_id)
@@ -148,6 +155,28 @@ static func interdict(state: Node, player_id: String, target_id: String) -> Stri
 			return _prestige(DiplomacyManager.INTERDICT_PRESTIGE_COST)
 	return _common(reason)
 
+# Co dla gracza zmieni od razu koalicja o takich członkach, gdy z jej celem trwa już wojna. "" = nic.
+static func coalition_starts_now(state: Node, target_id: String, members: Array[String]) -> String:
+	var wm := WarManager.new()
+	var sm := SupportManager.new()
+	var player_id: String = state.player_religion_id
+	var own_war := wm.find_war(player_id, target_id, state)
+	var helpers: Array[String] = []
+	var helped: Array[String] = []
+	for id: String in members:
+		if id == player_id:
+			continue
+		if own_war != null and sm.is_fit(state, own_war, id):
+			helpers.append(id)
+		var war := wm.find_war(id, target_id, state)
+		if war != null and sm.is_fit(state, war, player_id):
+			helped.append(id)
+	var text := "" if helpers.is_empty() else "\nWalczysz już z celem, więc od razu pomogą Ci: %s." % names(state, helpers)
+	return text if helped.is_empty() else text + "\nTrwa już wojna z celem, w której od razu pomożesz: %s." % names(state, helped)
+
+static func names(state: Node, ids: Array[String]) -> String:
+	return ", ".join(ids.map(func(id: String) -> String: return state.get_religion(id).display_name))
+
 # „napastnik – obrońca” dla każdej wojny.
 static func war_names(state: Node, wars: Array[War]) -> String:
 	return ", ".join(wars.map(func(war: War) -> String: return "%s – %s" % [
diff --git a/scripts/ui/MainShell.gd b/scripts/ui/MainShell.gd
index aeb97fa..89230d7 100644
--- a/scripts/ui/MainShell.gd
+++ b/scripts/ui/MainShell.gd
@@ -147,6 +147,10 @@ func _show_next_war_decision(player: Religion) -> void:
 		if DiplomacyManager.new().can_join_condemnation(state, player.id, offer["from_id"], offer["target_id"]):
 			_open_war_dialog().show_condemnation(offer)
 			return
+	for offer: Dictionary in state.pending_coalition_invites:
+		if CoalitionManager.new().is_invite_valid(state, offer):
+			_open_war_dialog().show_coalition_invite(offer)
+			return
 	for offer: Dictionary in state.pending_proposals:
 		if ProposalManager.new().block_reason(state, offer) == "":
 			_open_war_dialog().show_proposal(offer)
diff --git a/scripts/ui/TurnSummary.gd b/scripts/ui/TurnSummary.gd
index ba1147d..a8cae2c 100644
--- a/scripts/ui/TurnSummary.gd
+++ b/scripts/ui/TurnSummary.gd
@@ -55,6 +55,7 @@ static func _text_from_player(event: Dictionary, state: Node) -> String:
 		"vassal_released": return "Zwalniasz wasala: %s." % other
 		"support_given": return "Wspierasz w wojnie: %s (przeciwnik: %s)." % [other, _third(event, state)]
 		"coalition_formed": return _coalition_text("Zwołujesz koalicję przeciw: %s" % other, event, state)
+		"coalition_joined": return _coalition_text("Dołączasz do koalicji przeciw: %s" % other, event, state)
 		"coalition_left": return "Występujesz z koalicji przeciw: %s." % other
 		"coalition_dissolved": return "Rozpada się %s przeciw: %s." % [
 			"Twoja koalicja" if event["third_id"] == event["from_id"] else "zwołana przez Ciebie koalicja", other]
@@ -93,6 +94,8 @@ static func _text_to_player(event: Dictionary, state: Node) -> String:
 		"vassal_released": return "Patron zwalnia Cię z zależności: %s." % other
 		"support_given": return "W wojnie wspiera Cię: %s (przeciwnik: %s)." % [other, _third(event, state)]
 		"coalition_formed": return _coalition_text("Powstaje koalicja przeciw Tobie, zwołuje: %s" % other, event, state)
+		# Nie pojawia się w grze: później dołącza tylko gracz, a do koalicji przeciw sobie nie może.
+		"coalition_joined": return "Do koalicji przeciw Tobie dołącza: %s." % other
 		"coalition_left": return "Z koalicji przeciw Tobie występuje: %s." % other
 		"coalition_dissolved": return "Rozpada się koalicja przeciw Tobie."
 		"support_called": return "Wezwanie na pomoc w wojnie: %s (przeciwnik: %s)." % [other, _third(event, state)]
diff --git a/scripts/ui/dialogs/WarDecisionDialog.gd b/scripts/ui/dialogs/WarDecisionDialog.gd
index 1f880bc..96c3f51 100644
--- a/scripts/ui/dialogs/WarDecisionDialog.gd
+++ b/scripts/ui/dialogs/WarDecisionDialog.gd
@@ -1,8 +1,8 @@
 class_name WarDecisionDialog
 extends Control
 
-# Okienko decyzji gracza po turze: propozycja pokoju, teologia klęski, wezwanie sojusznika, dołączenie do potępienia
-# albo propozycja dyplomatyczna NPC (spec 23).
+# Okienko decyzji gracza po turze: propozycja pokoju, teologia klęski, wezwanie do wsparcia, dołączenie do potępienia
+# albo koalicji, propozycja dyplomatyczna NPC (spec 23).
 # Nie ma przycisku zamknięcia: decyzja jest wymagana przed zakończeniem tury.
 signal resolved
 
@@ -102,6 +102,27 @@ func show_condemnation(offer: Dictionary) -> void:
 	_add_option("Dołącz", func() -> void: dm.answer_condemnation(_state, offer, true))
 	_add_option("Nie", func() -> void: dm.answer_condemnation(_state, offer, false))
 
+# offer z GameState.pending_coalition_invites.
+func show_coalition_invite(offer: Dictionary) -> void:
+	var cm := CoalitionManager.new()
+	var target: Religion = _state.get_religion(offer["target_id"])
+	var coalition := cm.find_against(_state, target.id)
+	var members: Array[String] = [offer["from_id"]]
+	if coalition != null:
+		members = coalition.members
+	_title.text = "Koalicja przeciw: %s" % target.display_name
+	var lines: Array[String] = ["Zwołuje: %s. Członkowie: %s." % [_state.get_religion(offer["from_id"]).display_name,
+			DiplomacyTexts.names(_state, members)],
+		"Powód: cel %s." % DiplomacyTexts.COALITION_REASONS[cm.reason(_state, target.id)],
+		"Członkowie wspierają się w wojnach z celem i nie wypowiadają wojen sobie nawzajem. Wsparcie to %d%% siły (%d%% bez kontaktu z walczącymi), +%d zmęczenia na turę za każdą wojnę i +%d napięcia z celem.%s" % [
+			roundi(SupportManager.SHARE * 100.0), roundi(SupportManager.SHARE_WITHOUT_CONTACT * 100.0),
+			int(SupportManager.WEARINESS_PER_TURN), int(SupportManager.TENSION_INCREASE),
+			DiplomacyTexts.coalition_starts_now(_state, target.id, members)]]
+	lines.append("Odmowa teraz nic nie kosztuje. Późniejsze wyjście albo odmowa wsparcia: −%d prestiżu." % CoalitionManager.LEAVE_PRESTIGE_LOSS)
+	_body.text = "\n".join(lines)
+	_add_option("Dołącz", func() -> void: cm.answer_invite(_state, offer, true))
+	_add_option("Odmów", func() -> void: cm.answer_invite(_state, offer, false))
+
 # offer z GameState.pending_proposals. Prognoza soboru liczona teraz, bo osie mogły się zmienić od rozliczenia tury.
 func show_proposal(offer: Dictionary) -> void:
 	var sender_id: String = offer["from_id"]
```

- [ ] **Step 4:** `TEST` — PASS, 94 / 1413.
- [ ] **Step 5: commit.** `git add scripts/engine/CoalitionManager.gd scripts/engine/GameState.gd scripts/engine/SupportManager.gd scripts/engine/TurnManager.gd scripts/ui/DiplomacyTexts.gd scripts/ui/MainShell.gd scripts/ui/TurnSummary.gd scripts/ui/dialogs/WarDecisionDialog.gd tests/engine/test_game_state.gd tests/engine/test_npc_coalitions.gd tests/engine/test_turn_events.gd tests/ui/test_turn_summary.gd tests/ui/test_war_decision_dialog.gd`, commit `feat: zaproszenie gracza do koalicji (spec 23)`.

### Task 10: koalicja i pomoc sojusznika w zakładce Świat

**Files:** Kod: `scenes/ui/world/ActionPanel.tscn`, `scripts/ui/DiplomacyTexts.gd`, `scripts/ui/world/ActionPanel.gd`. Testy: `tests/ui/input_guard.gd`, `tests/ui/test_action_panel.gd`, `tests/ui/test_diplomacy_texts.gd`.

`Zwołaj koalicję` pokazuje powód i kto się zgodzi albo dlaczego się nie da; `Wystąp z koalicji` pokazuje karę i to, które wsparcie naprawdę się skończy. Oba wymagają potwierdzenia. Po okienku potwierdzenia panel przez 400 ms nie przyjmuje kliknięć, bo `OK` leży nad siatką przycisków. Przy sojuszniku widać, czy można na niego liczyć.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/ui/input_guard.gd b/tests/ui/input_guard.gd
index bd788ef..1a5fe2d 100644
--- a/tests/ui/input_guard.gd
+++ b/tests/ui/input_guard.gd
@@ -22,7 +22,7 @@ static func wait_out(shell: MainShell) -> void:
 static func _timer(shell: MainShell) -> Timer:
 	return shell._click_blocker.get_child(0)
 
-# Blokada panelu (ProvinceActions, DefenseActions, ConflictSection). Musi już działać.
+# Blokada panelu (ProvinceActions, DefenseActions, ConflictSection, ActionPanel). Musi już działać.
 static func prolong(panel: Control) -> void:
 	assert(panel._guard_until_msec > 0, "akcja nie włączyła blokady")
 	panel._guard_until_msec = Time.get_ticks_msec() + 600000
diff --git a/tests/ui/test_action_panel.gd b/tests/ui/test_action_panel.gd
index 54f8e4a..a19bcc4 100644
--- a/tests/ui/test_action_panel.gd
+++ b/tests/ui/test_action_panel.gd
@@ -2,6 +2,7 @@ extends GutTest
 
 const ActionPanelScene := preload("res://scenes/ui/world/ActionPanel.tscn")
 const GameStateScript := preload("res://scripts/engine/GameState.gd")
+const InputGuard := preload("res://tests/ui/input_guard.gd")
 const CoalitionScript := preload("res://scripts/engine/Coalition.gd")
 
 func _make_state() -> Node:
@@ -269,6 +270,7 @@ func test_council_picker_closes_after_an_interdict_and_survives_a_cancelled_one(
 		assert_eq(p.get_node("%PickerContainer").visible, not confirmed)
 		if confirmed:
 			continue
+		InputGuard.expire(p)
 		player.axes["A"] = 10.0
 		p.refresh()
 		assert_string_contains(p._council_picker.get_node("%AButton").text, "Ty 10 → 18")
@@ -308,6 +310,7 @@ func test_vassal_council_works_after_a_cancelled_interdict():
 	p.get_node("%InterdictButton").emit_signal("pressed")
 	p.get_node("%ConfirmDialog").hide()
 	p.get_node("%ConfirmDialog").emit_signal("canceled")
+	InputGuard.expire(p)
 	p.refresh()
 	assert_true(p._picker.is_visible_in_tree())
 	p._picker.get_node("%ExecuteButton").emit_signal("pressed")
@@ -606,6 +609,7 @@ func test_the_break_in_patronage_is_announced_before_and_after_the_click():
 	assert_string_contains(dialog.dialog_text, "Do patronatu możecie wrócić od tury 40.")
 	dialog.emit_signal("confirmed")
 	dialog.hide()
+	InputGuard.expire(p)
 	for button: String in ["VassalPatronButton", "VassalClientButton"]:
 		assert_true(p.get_node("%" + button).visible, button)
 		assert_true(p.get_node("%" + button).disabled, button)
diff --git a/tests/ui/test_diplomacy_texts.gd b/tests/ui/test_diplomacy_texts.gd
index 85d8ddd..4625832 100644
--- a/tests/ui/test_diplomacy_texts.gd
+++ b/tests/ui/test_diplomacy_texts.gd
@@ -3,6 +3,7 @@ extends GutTest
 # Spec 23 etap 6a: przed kliknięciem widać, czy NPC się zgodzi i czego brakuje.
 const ActionPanelScene := preload("res://scenes/ui/world/ActionPanel.tscn")
 const GameStateScript := preload("res://scripts/engine/GameState.gd")
+const InputGuard := preload("res://tests/ui/input_guard.gd")
 const EAST := "eastern_christianity"
 const COPTS := "coptic_christianity"
 const ARABS := "arabian_paganism"
@@ -201,3 +202,151 @@ func test_a_running_exchange_is_announced() -> void:
 		_add_mission(state, "islam", COPTS)
 	assert_eq(DiplomacyTexts.missionaries(state, "islam", EAST),
 		"Twoje misje w toku: 3. Więcej naraz nie wyślesz.")
+
+# === Spec 23 etap 7b: koalicje i pomoc sojusznika ===
+
+# Bizancjum jest potępione; islam (gracz) i Koptowie mają z nim napięcie 60.
+func _coalition_state() -> Node:
+	var state := _state()
+	state.get_religion(EAST).condemned_until = 100
+	for id: String in ["islam", COPTS]:
+		dm.get_or_create_relation(state, id, EAST).military_tension = 60.0
+	return state
+
+func test_the_coalition_button_shows_the_reason_and_who_agrees() -> void:
+	var state := _coalition_state()
+	var panel := _panel(state, EAST)
+	var button: Button = panel.get_node("%ConveneButton")
+	assert_eq(button.text, "🔻 Zwołaj koalicję (20⚑)")
+	assert_false(button.disabled)
+	var call_text := "cel jest potępiony interdyktem. Zgodzą się: %s." % state.get_religion(COPTS).display_name
+	assert_string_contains(_terms(panel), "Koalicja: " + call_text)
+	button.emit_signal("pressed")
+	assert_string_contains(panel.get_node("%ConfirmDialog").dialog_text, "Powód: " + call_text)
+	assert_eq(state.active_coalitions.size(), 0, "dopiero po potwierdzeniu")
+	panel._on_confirmed()
+	panel._on_confirmed()	# drugi raz nic
+	assert_eq(state.active_coalitions.size(), 1)
+	assert_eq(state.get_player_religion().prestige, 980)
+	assert_false(button.visible)
+	assert_string_contains(panel.get_node("%CoalitionLabel").text,
+		"Koalicja przeciw: %s\nCzłonkowie (2)" % state.get_religion(EAST).display_name)
+
+func test_leaving_the_coalition_needs_a_confirmation() -> void:
+	var state := _coalition_state()
+	assert_true(CoalitionManager.new().convene(state, "islam", EAST))
+	var panel := _panel(state, EAST)
+	var button: Button = panel.get_node("%LeaveCoalitionButton")
+	assert_true(button.visible)
+	assert_eq(button.text, "🔻 Wystąp z koalicji (−10⚑)")
+	button.emit_signal("pressed")
+	var text: String = panel.get_node("%ConfirmDialog").dialog_text
+	assert_string_contains(text, "Tracisz 10 prestiżu, a koalicja nie pomoże Ci już")
+	assert_string_contains(text, "koalicja się rozpadnie")
+	assert_false(text.contains("Przestaniesz pomagać") or text.contains("stracisz wsparcie"), "nie ma wojny")
+	panel._on_confirmed()
+	assert_null(CoalitionManager.new().find_against(state, EAST))
+	assert_eq(state.get_player_religion().prestige, 970)
+	assert_false(button.visible)
+
+func test_leaving_names_only_the_support_that_really_ends() -> void:
+	for allied: bool in [true, false]:
+		var state := _coalition_state()
+		dm.get_or_create_relation(state, ARABS, EAST).military_tension = 60.0
+		dm.get_or_create_relation(state, "islam", COPTS).alliance_active = allied
+		assert_true(CoalitionManager.new().convene(state, "islam", EAST))
+		for id: String in ["islam", COPTS]:
+			var war := War.new()
+			war.attacker_id = EAST
+			war.defender_id = id
+			war.state = "BATTLING"
+			state.active_wars.append(war)
+			SupportManager.new().call_supporters(state, war)
+		for offer: Dictionary in state.pending_support_calls.duplicate():
+			assert_true(SupportManager.new().answer(state, offer, true))
+		var text := DiplomacyTexts.coalition_leave(state, "islam", EAST)
+		var helpers: Array[String] = [ARABS]
+		if not allied:
+			helpers = [COPTS, ARABS]
+		for id: String in [COPTS, ARABS]:
+			assert_eq(text.get_slice("stracisz wsparcie: ", 1).get_slice("\n", 0).contains(state.get_religion(id).display_name),
+				id in helpers, id)
+		assert_eq(text.contains("Przestaniesz pomagać w wojnach: "), not allied, "sojusznik pomaga dalej")
+		assert_false(text.contains("się rozpadnie"), "zostają dwie religie")
+
+# OK okienka leży nad siatką przycisków, a część z nich działa bez potwierdzenia.
+func test_a_double_click_on_the_dialog_does_not_start_another_action() -> void:
+	for confirms: bool in [true, false]:
+		var state := _coalition_state()
+		var client: Religion = state.get_religion(EAST)
+		state.active_wars.clear()
+		var rel := dm.get_or_create_relation(state, "islam", EAST)
+		rel.military_tension = 40.0
+		rel.theological_trust = 90.0
+		var panel := _panel(state, EAST)
+		var alliance: Button = panel.get_node("%AllianceButton")
+		assert_false(alliance.disabled, alliance.tooltip_text)
+		panel.get_node("%InterdictButton").emit_signal("pressed")
+		panel.get_node("%ConfirmDialog").hide()
+		if confirms:
+			panel._pending_action = ""	# sama blokada, bez skutków interdyktu
+			panel._on_confirmed()
+		else:
+			panel._on_confirm_canceled()
+		InputGuard.prolong(panel)
+		for name: String in ["Alliance", "Missionaries", "VassalPatron", "VassalClient", "EcuCouncil", "Interdict"]:
+			panel.get_node("%" + name + "Button").emit_signal("pressed")
+		assert_false(rel.alliance_active)
+		assert_eq(state.missionary_missions.size(), 0)
+		assert_eq(client.suzerain_id + state.get_player_religion().suzerain_id, "")
+		assert_false(panel.get_node("%PickerContainer").visible)
+		assert_eq(panel._pending_action, "")
+		InputGuard.expire(panel)
+		alliance.emit_signal("pressed")
+		assert_true(rel.alliance_active)
+
+func test_the_guard_works_during_the_refresh_and_is_renewed_after_it() -> void:
+	var panel := _panel(_coalition_state(), EAST)
+	var during_refresh: Array[int] = []
+	panel.state_changed.connect(func() -> void:
+		during_refresh.append(panel._guard_until_msec)
+		panel._guard_until_msec = 0)
+	panel._on_confirmed()
+	assert_gt(during_refresh[0], 0)
+	assert_gt(panel._guard_until_msec, 0)
+
+func test_every_reason_against_a_coalition_has_a_text() -> void:
+	for code: String in ["target_defeated", "bond", "partner", "exists", "tension", "no_reason", "tired",
+			"prestige", "nobody"]:
+		var state := _coalition_state()
+		match code:
+			"target_defeated": state.get_religion(EAST).defeated_at_turn = 1
+			"bond": dm.get_or_create_relation(state, "islam", EAST).alliance_active = true
+			"partner", "exists":
+				var coalition := Coalition.new()
+				coalition.target_id = COPTS if code == "partner" else EAST
+				coalition.members.assign(["islam", EAST] if code == "partner" else [COPTS, ARABS])
+				state.active_coalitions.append(coalition)
+			"tension": dm.get_or_create_relation(state, "islam", EAST).military_tension = 39.0
+			"no_reason": state.get_religion(EAST).condemned_until = 0
+			"tired": state.get_player_religion().war_weariness = 60.0
+			"prestige": state.get_player_religion().prestige = 0
+			"nobody": dm.get_or_create_relation(state, COPTS, EAST).military_tension = 0.0
+		assert_eq(CoalitionManager.new().block_reason(state, "islam", EAST), code)
+		var text := DiplomacyTexts.coalition(state, "islam", EAST)
+		assert_ne(text, "", code)
+		assert_ne(text, DiplomacyTexts.UNAVAILABLE, code)
+		assert_string_contains(_terms(_panel(state, EAST)), "Koalicja: " + text)
+
+func test_an_ally_shows_whether_one_can_count_on_it() -> void:
+	var state := _state()
+	dm.get_or_create_relation(state, "islam", COPTS).alliance_active = true
+	assert_string_contains(_terms(_panel(state, COPTS)), "Pomoc w obronie: możesz na nią liczyć.")
+	dm.get_or_create_relation(state, COPTS, EAST).alliance_active = true
+	assert_string_contains(_terms(_panel(state, COPTS)), "chyba że napadnie Cię ktoś, z kim łączy ją więź (%s)"
+		% state.get_religion(EAST).display_name)
+	state.get_religion(COPTS).war_weariness = 65.0
+	assert_string_contains(_terms(_panel(state, COPTS)), "teraz odmówi, bo jej zmęczenie wojną to 65")
+	state.get_religion(COPTS).defeated_at_turn = 1
+	assert_string_contains(_terms(_panel(state, COPTS)), "Pomoc w obronie: żadnej, bo ta religia już przegrała.")
+	assert_false(_terms(_panel(state, EAST)).contains("Pomoc w obronie"), "tylko przy własnym sojuszniku")
```

- [ ] **Step 2: FAIL.** Oczekiwane: `Parse Error: Static function "coalition()" not found` (GUT pomija `test_diplomacy_texts.gd`, 14 testów) oraz nie przechodzą trzy testy z `test_action_panel.gd`, które zdejmują blokadę: `test_council_picker_closes_after_an_interdict_and_survives_a_cancelled_one`, `test_vassal_council_works_after_a_cancelled_interdict` i `test_the_break_in_patronage_is_announced_before_and_after_the_click` (brak pola `_guard_until_msec`).

- [ ] **Step 3: kod**

```diff
diff --git a/scenes/ui/world/ActionPanel.tscn b/scenes/ui/world/ActionPanel.tscn
index ef0ec30..6c8040c 100644
--- a/scenes/ui/world/ActionPanel.tscn
+++ b/scenes/ui/world/ActionPanel.tscn
@@ -52,6 +52,7 @@ visible = false
 
 [node name="CoalitionLabel" type="Label" parent="IndicatorsHBox/LeftCol/CoalitionBox"]
 unique_name_in_owner = true
+autowrap_mode = 3
 text = "Koalicja"
 
 [node name="RightCol" type="VBoxContainer" parent="IndicatorsHBox"]
@@ -85,6 +86,15 @@ text = "📜 Misjonarze"
 unique_name_in_owner = true
 text = "⚖ Sobór ekum."
 
+[node name="ConveneButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
+unique_name_in_owner = true
+text = "🔻 Zwołaj koalicję"
+
+[node name="LeaveCoalitionButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
+unique_name_in_owner = true
+visible = false
+text = "🔻 Wystąp z koalicji"
+
 [node name="VassalPatronButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
 unique_name_in_owner = true
 text = "👑 Wasal: patron"
diff --git a/scripts/ui/DiplomacyTexts.gd b/scripts/ui/DiplomacyTexts.gd
index 8a81e9d..111cc9f 100644
--- a/scripts/ui/DiplomacyTexts.gd
+++ b/scripts/ui/DiplomacyTexts.gd
@@ -155,6 +155,37 @@ static func interdict(state: Node, player_id: String, target_id: String) -> Stri
 			return _prestige(DiplomacyManager.INTERDICT_PRESTIGE_COST)
 	return _common(reason)
 
+# Zwołującym jest gracz.
+static func coalition(state: Node, player_id: String, target_id: String) -> String:
+	var reason := CoalitionManager.new().block_reason(state, player_id, target_id)
+	match reason:
+		"bond":
+			return "Łączy Was sojusz albo zależność wasalna."
+		"partner":
+			return "Jesteście w tej samej koalicji."
+		"exists":
+			return "Działa już koalicja przeciw tej religii."
+		"tension":
+			return "Za małe napięcie (%s, potrzeba co najmniej %d)." % [UIConstants.format_number(
+				DiplomacyManager.new().get_or_create_relation(state, player_id, target_id).military_tension),
+				int(CoalitionManager.MIN_TENSION)]
+		"no_reason":
+			return "Brak powodu. Daje go religia, która prowadzi wypowiedzianą przez siebie wojnę, w ostatnich %d turach zabrała w takiej wojnie ziemię albo jest potępiona interdyktem." % CoalitionManager.ANNEXATION_MEMORY_TURNS
+		"nobody":
+			return "Nikt się nie zgodzi. Każda inna religia już przegrała, jest zmęczona wojną, ma z celem napięcie poniżej %d, łączy ją z nim sojusz, wasalstwo albo koalicja, walczy z Tobą albo jedno z Was działa przeciw drugiemu (wsparcie wroga, koalicja)." % int(CoalitionManager.MIN_TENSION)
+		"tired":
+			return "Twoje zmęczenie wojną to %d. Od %d możesz zwołać koalicję tylko przeciw religii, z którą sam toczysz wojnę." % [
+				int(state.get_religion(player_id).war_weariness), int(SupportManager.WEARINESS_LIMIT)]
+		"prestige":
+			return _prestige(CoalitionManager.PRESTIGE_COST)
+	return _common(reason)
+
+# Powód i zgody, gdy zwołać można; uzupełnia „Koalicja: …” i „Powód: …”.
+static func coalition_call(state: Node, player_id: String, target_id: String) -> String:
+	var cm := CoalitionManager.new()
+	return "" if cm.block_reason(state, player_id, target_id) != "" else "cel %s. Zgodzą się: %s." % [
+		COALITION_REASONS[cm.reason(state, target_id)], names(state, cm.willing(state, player_id, target_id))]
+
 # Co dla gracza zmieni od razu koalicja o takich członkach, gdy z jej celem trwa już wojna. "" = nic.
 static func coalition_starts_now(state: Node, target_id: String, members: Array[String]) -> String:
 	var wm := WarManager.new()
@@ -174,6 +205,39 @@ static func coalition_starts_now(state: Node, target_id: String, members: Array[
 	var text := "" if helpers.is_empty() else "\nWalczysz już z celem, więc od razu pomogą Ci: %s." % names(state, helpers)
 	return text if helped.is_empty() else text + "\nTrwa już wojna z celem, w której od razu pomożesz: %s." % names(state, helped)
 
+# Co gracz traci, wychodząc z koalicji.
+static func coalition_leave(state: Node, player_id: String, target_id: String) -> String:
+	var lines: Array[String] = ["Tracisz %d prestiżu, a koalicja nie pomoże Ci już w wojnach z tym celem." % CoalitionManager.LEAVE_PRESTIGE_LOSS]
+	var own_war := WarManager.new().find_war(player_id, target_id, state)
+	if own_war != null:
+		var lost_helpers := SupportManager.new().supporters(own_war, player_id).filter(func(id: String) -> bool:
+			return own_war in SupportManager.new().lost_support(state, id, "", target_id))
+		if not lost_helpers.is_empty():
+			lines.append("W trwającej wojnie stracisz wsparcie: %s." % names(state, lost_helpers))
+	var lost := SupportManager.new().lost_support(state, player_id, "", target_id)
+	if not lost.is_empty():
+		lines.append("Przestaniesz pomagać w wojnach: %s." % war_names(state, lost))
+	if CoalitionManager.new().find_against(state, target_id).members.size() == CoalitionManager.MIN_MEMBERS:
+		lines.append("Zostanie w niej jedna religia, więc koalicja się rozpadnie.")
+	return "\n".join(lines)
+
+# Czy sojusznik pomoże graczowi w wojnie, którą ktoś mu wypowie.
+static func ally_help(state: Node, player_id: String, ally_id: String) -> String:
+	var ally: Religion = state.get_religion(ally_id)
+	if ally.defeated_at_turn != -1:
+		return "Pomoc w obronie: żadnej, bo ta religia już przegrała."
+	if SupportManager.new().is_tired(ally):
+		return "Pomoc w obronie: teraz odmówi, bo jej zmęczenie wojną to %d (pomaga poniżej %d)." % [
+			int(ally.war_weariness), int(SupportManager.WEARINESS_LIMIT)]
+	var friends: Array[String] = []
+	for religion: Religion in state.all_religions():
+		if religion.id not in [player_id, ally_id] and religion.defeated_at_turn == -1 \
+				and DiplomacyManager.new().has_bond(state, ally_id, religion.id):
+			friends.append(religion.id)
+	if friends.is_empty():
+		return "Pomoc w obronie: możesz na nią liczyć."
+	return "Pomoc w obronie: możesz na nią liczyć, chyba że napadnie Cię ktoś, z kim łączy ją więź (%s)." % names(state, friends)
+
 static func names(state: Node, ids: Array[String]) -> String:
 	return ", ".join(ids.map(func(id: String) -> String: return state.get_religion(id).display_name))
 
diff --git a/scripts/ui/world/ActionPanel.gd b/scripts/ui/world/ActionPanel.gd
index 1c53730..d04070b 100644
--- a/scripts/ui/world/ActionPanel.gd
+++ b/scripts/ui/world/ActionPanel.gd
@@ -5,10 +5,12 @@ signal state_changed
 
 const AxisDeltaPickerScene := preload("res://scenes/ui/world/AxisDeltaPicker.tscn")
 const CouncilAxisPickerScene := preload("res://scenes/ui/world/CouncilAxisPicker.tscn")
+const ACTION_GUARD_MSEC: int = 400	# drugie kliknięcie podwójnego kliknięcia w okienko nie trafia w przycisk pod nim
 
 var state: Node = null
 var target_id: String = ""
 var _pending_action: String = ""	# akcja czekająca na potwierdzenie; otwarty wybór soboru od niej nie zależy
+var _guard_until_msec: int = 0
 
 @onready var _name_label: Label = %TargetNameLabel
 @onready var _subtitle_label: Label = %SubtitleLabel
@@ -24,6 +26,8 @@ var _pending_action: String = ""	# akcja czekająca na potwierdzenie; otwarty wy
 @onready var _interdict_btn: Button = %InterdictButton
 @onready var _missionaries_btn: Button = %MissionariesButton
 @onready var _ecu_council_btn: Button = %EcuCouncilButton
+@onready var _convene_btn: Button = %ConveneButton
+@onready var _leave_coalition_btn: Button = %LeaveCoalitionButton
 @onready var _vassal_patron_btn: Button = %VassalPatronButton
 @onready var _vassal_client_btn: Button = %VassalClientButton
 @onready var _vassal_council_btn: Button = %VassalCouncilButton
@@ -53,6 +57,8 @@ func _ready() -> void:
 	_interdict_btn.pressed.connect(_request_confirm.bind("interdykt"))
 	_missionaries_btn.pressed.connect(_invoke_missionaries)
 	_ecu_council_btn.pressed.connect(_show_picker.bind("sobor_ekum"))
+	_convene_btn.pressed.connect(_request_confirm.bind("convene"))
+	_leave_coalition_btn.pressed.connect(_request_confirm.bind("leave_coalition"))
 	_vassal_patron_btn.pressed.connect(_invoke_vassal_patron)
 	_vassal_client_btn.pressed.connect(_invoke_vassal_client)
 	_vassal_council_btn.pressed.connect(_show_picker.bind("sobor_wasalski"))
@@ -94,7 +100,7 @@ func refresh() -> void:
 	_subtitle_label.text = _build_subtitle(target, player)
 
 	_refresh_grievance(player, target)
-	_refresh_coalition(player)
+	_refresh_coalition(player, target)
 	_refresh_buttons(player, target, rel)
 	if closed != "":
 		_disable_buttons(closed)
@@ -111,6 +117,12 @@ func _closed_text() -> String:
 func _is_closed() -> bool:
 	return state == null or _closed_text() != ""
 
+func _is_blocked() -> bool:
+	return Time.get_ticks_msec() < _guard_until_msec or _is_closed()
+
+func _guard_next_click() -> void:
+	_guard_until_msec = Time.get_ticks_msec() + ACTION_GUARD_MSEC
+
 func _cancel_pending() -> void:
 	_pending_action = ""
 	_picker_container.visible = false
@@ -118,7 +130,7 @@ func _cancel_pending() -> void:
 
 func _disable_buttons(reason: String) -> void:
 	for button: Button in [_alliance_btn, _break_alliance_btn, _interdict_btn, _missionaries_btn, _ecu_council_btn,
-			_vassal_patron_btn, _vassal_client_btn, _vassal_council_btn, _renounce_btn, _release_btn, _rewanz_btn]:
+			_convene_btn, _leave_coalition_btn, _vassal_patron_btn, _vassal_client_btn, _vassal_council_btn, _renounce_btn, _release_btn, _rewanz_btn]:
 		button.disabled = true
 		button.tooltip_text = reason
 
@@ -174,20 +186,20 @@ func _rewanz_block_text(player: Religion, target: Religion) -> String:
 				ProvinceActions.DECLARE_BLOCK_TEXTS[reason], player.interdict_grievance_until - 1]
 	return ProvinceActions.DECLARE_BLOCK_TEXTS.get(reason, "Niedostępne.")
 
-func _refresh_coalition(player: Religion) -> void:
-	var c: Coalition = null
-	for coalition: Coalition in state.active_coalitions:
-		if coalition.target_id == player.id:
-			c = coalition
-			break
-	_coalition_box.visible = c != null
-	if c != null:
-		var member_names: Array[String] = []
-		for m_id: String in c.members:
-			var r: Religion = state.get_religion(m_id)
-			if r != null:
-				member_names.append(r.display_name)
-		_coalition_label.text = "🔻 Koalicja przeciw nam\nCzłonkowie (%d): %s" % [c.members.size(), ", ".join(member_names)]
+# Koalicję przeciw graczowi widać przy każdej religii, a cudzą tylko przy jej celu.
+func _refresh_coalition(player: Religion, target: Religion) -> void:
+	var lines: Array[String] = []
+	for row: Array in [[player.id, " nam"], [target.id, ": " + target.display_name]]:
+		var c := CoalitionManager.new().find_against(state, row[0])
+		if c == null:
+			continue
+		lines.append("🔻 Koalicja przeciw%s\nCzłonkowie (%d): %s" % [
+			row[1], c.members.size(), DiplomacyTexts.names(state, c.members)])
+		if c.turns_without_reason > 0:
+			lines.append("Cel nie daje już powodu. Do rozpadu: %s." % UIConstants.turns_text(
+				CoalitionManager.DISSOLUTION_TURNS - c.turns_without_reason))
+	_coalition_box.visible = not lines.is_empty()
+	_coalition_label.text = "\n".join(lines)
 
 func _refresh_buttons(player: Religion, target: Religion, rel: RelationState) -> void:
 	_alliance_btn.visible = not rel.alliance_active
@@ -206,6 +218,17 @@ func _refresh_buttons(player: Religion, target: Religion, rel: RelationState) ->
 		dm.action_cost(state, DiplomacyManager.MISSIONARIES_PRESTIGE_COST, player.id, target.id))
 	_refresh_action(_interdict_btn, "⛔ Interdykt", "Interdykt", DiplomacyTexts.interdict(state, player.id, target.id), terms,
 		DiplomacyManager.INTERDICT_PRESTIGE_COST)
+	var coalition := CoalitionManager.new().find_against(state, target.id)
+	var is_member := coalition != null and player.id in coalition.members
+	_leave_coalition_btn.visible = is_member
+	_leave_coalition_btn.text = "🔻 Wystąp z koalicji (−%d⚑)" % CoalitionManager.LEAVE_PRESTIGE_LOSS
+	_leave_coalition_btn.disabled = false
+	_leave_coalition_btn.tooltip_text = "Wymaga potwierdzenia"
+	_convene_btn.visible = not is_member
+	_refresh_action(_convene_btn, "🔻 Zwołaj koalicję", "Koalicja", DiplomacyTexts.coalition(state, player.id, target.id), terms,
+		CoalitionManager.PRESTIGE_COST, DiplomacyTexts.coalition_call(state, player.id, target.id))
+	if rel.alliance_active:
+		terms.append(DiplomacyTexts.ally_help(state, player.id, target.id))
 	# O zostaniu wasalem decyduje sam gracz, więc jego przewaga nie chowa przycisku.
 	var can_bond := player.suzerain_id == "" and target.suzerain_id != player.id
 	_vassal_patron_btn.visible = can_bond
@@ -230,16 +253,17 @@ func _refresh_buttons(player: Religion, target: Religion, rel: RelationState) ->
 	_rewanz_btn.disabled = _rewanz_btn.tooltip_text != ""
 
 # Akcja, której warunki widać przed kliknięciem: koszt na przycisku, odpowiedź NPC albo powód odmowy pod przyciskami.
-func _refresh_action(button: Button, caption: String, term: String, blocked: String, terms: Array[String], cost: int = 0) -> void:
+func _refresh_action(button: Button, caption: String, term: String, blocked: String, terms: Array[String], cost: int = 0,
+		allowed: String = "możliwe.") -> void:
 	button.text = caption if cost == 0 else "%s (%d⚑)" % [caption, cost]
 	button.disabled = blocked != ""
 	button.tooltip_text = blocked
 	if button.visible:
-		terms.append("%s: %s" % [term, blocked if blocked != "" else "możliwe."])
+		terms.append("%s: %s" % [term, blocked if blocked != "" else allowed])
 
 # === Akcje ===
 func _invoke_alliance() -> void:
-	if _is_closed():
+	if _is_blocked():
 		return
 	var dm := DiplomacyManager.new()
 	var _ok := dm.declare_alliance(state, state.player_religion_id, target_id)
@@ -247,7 +271,7 @@ func _invoke_alliance() -> void:
 	refresh()
 
 func _invoke_missionaries() -> void:
-	if _is_closed():
+	if _is_blocked():
 		return
 	var dm := DiplomacyManager.new()
 	var _ok := dm.send_missionaries(state, state.player_religion_id, target_id)
@@ -255,7 +279,7 @@ func _invoke_missionaries() -> void:
 	refresh()
 
 func _invoke_vassal_patron() -> void:
-	if _is_closed():
+	if _is_blocked():
 		return
 	var dm := DiplomacyManager.new()
 	var _ok := dm.recognize_suzerainty(state, target_id, state.player_religion_id)
@@ -263,7 +287,7 @@ func _invoke_vassal_patron() -> void:
 	refresh()
 
 func _invoke_vassal_client() -> void:
-	if _is_closed():
+	if _is_blocked():
 		return
 	var dm := DiplomacyManager.new()
 	var _ok := dm.recognize_suzerainty(state, state.player_religion_id, target_id)
@@ -271,7 +295,7 @@ func _invoke_vassal_client() -> void:
 	refresh()
 
 func _show_picker(kind: String) -> void:
-	if _is_closed():
+	if _is_blocked():
 		return
 	var ecumenical := kind == "sobor_ekum"
 	_picker.visible = not ecumenical
@@ -300,7 +324,7 @@ func _refresh_open_picker() -> void:
 		_refresh_council_picker()
 
 func _on_council_axis_chosen(axis: String) -> void:
-	if _is_closed():
+	if _is_blocked():
 		return
 	var _ok := DiplomacyManager.new().ecumenical_council(state, state.player_religion_id, target_id, axis)
 	_picker_container.visible = false
@@ -308,7 +332,7 @@ func _on_council_axis_chosen(axis: String) -> void:
 	refresh()
 
 func _on_picker_executed(axis: String, delta: float) -> void:
-	if _is_closed():
+	if _is_blocked():
 		return
 	var _ok := DiplomacyManager.new().vassal_council(state, state.player_religion_id, target_id, axis, delta)
 	_picker_container.visible = false
@@ -316,7 +340,7 @@ func _on_picker_executed(axis: String, delta: float) -> void:
 	refresh()
 
 func _request_confirm(kind: String) -> void:
-	if _is_closed():
+	if _is_blocked():
 		return
 	_pending_action = kind
 	var target: Religion = state.get_religion(target_id)
@@ -338,6 +362,15 @@ func _request_confirm(kind: String) -> void:
 	elif kind == "break_alliance":
 		_confirm_dialog.dialog_text = "Zerwać sojusz? Sojusznik: %s.\nTracisz %d prestiżu, a napięcie rośnie o %d." % [
 			name, DiplomacyManager.BREAK_ALLIANCE_PRESTIGE_LOSS, int(DiplomacyManager.BREAK_ALLIANCE_TENSION_INCREASE)]
+	elif kind == "convene":
+		_confirm_dialog.dialog_text = "Zwołać koalicję przeciw: %s? Kosztuje %d prestiżu.\nPowód: %s" % [
+			name, CoalitionManager.PRESTIGE_COST, DiplomacyTexts.coalition_call(state, state.player_religion_id, target_id)]
+		var members: Array[String] = [state.player_religion_id]
+		members.append_array(CoalitionManager.new().willing(state, state.player_religion_id, target_id))
+		_confirm_dialog.dialog_text += DiplomacyTexts.coalition_starts_now(state, target_id, members)
+	elif kind == "leave_coalition":
+		_confirm_dialog.dialog_text = "Wystąpić z koalicji przeciw: %s?\n%s" % [
+			name, DiplomacyTexts.coalition_leave(state, state.player_religion_id, target_id)]
 	elif kind == "renounce":
 		_confirm_dialog.dialog_text = "Wypowiedzieć zwierzchnictwo? Patron: %s.\nTracisz %d prestiżu, a napięcie rośnie o %d.\n%s" % [
 			name, DiplomacyManager.RENOUNCE_PRESTIGE_LOSS, int(DiplomacyManager.RENOUNCE_TENSION_INCREASE), _patronage_break_text()]
@@ -363,15 +396,22 @@ func _on_confirmed() -> void:
 		var _war := wm.declare_war(state.player_religion_id, target_id, "rewanz", state)
 	elif action == "break_alliance":
 		DiplomacyManager.new().break_alliance(state, state.player_religion_id, target_id)
+	elif action == "convene":
+		CoalitionManager.new().convene(state, state.player_religion_id, target_id)
+	elif action == "leave_coalition":
+		CoalitionManager.new().leave(state, state.player_religion_id, target_id)
 	elif action == "renounce":
 		DiplomacyManager.new().renounce_suzerainty(state, state.player_religion_id)
 	elif action == "release":
 		DiplomacyManager.new().release_vassal(state, state.player_religion_id, target_id)
+	_guard_next_click()	# przed sygnałem i ponownie po odświeżeniu, które trwa
 	emit_signal("state_changed")
 	refresh()
+	_guard_next_click()
 
 func _on_confirm_canceled() -> void:
 	_pending_action = ""
+	_guard_next_click()
 
 # === Helpers ===
 func _get_rel() -> RelationState:
```

- [ ] **Step 4:** `TEST` — PASS, 94 / 1420.
- [ ] **Step 5: commit.** `git add scenes/ui/world/ActionPanel.tscn scripts/ui/DiplomacyTexts.gd scripts/ui/world/ActionPanel.gd tests/ui/input_guard.gd tests/ui/test_action_panel.gd tests/ui/test_diplomacy_texts.gd`, commit `feat: koalicja i pomoc sojusznika w zakładce Świat (spec 23)`.

### Task 11: prognoza przed wojną i wspierający w konfliktach

**Files:** Kod: `scenes/ui/map/CBPicker.tscn`, `scripts/ui/DiplomacyTexts.gd`, `scripts/ui/map/CBPicker.gd`, `scripts/ui/map/ProvinceActions.gd`, `scripts/ui/world/ActionPanel.gd`, `scripts/ui/world/ConflictSection.gd`. Testy: `tests/ui/test_conflict_section.gd`, `tests/ui/test_diplomacy_texts.gd`, `tests/ui/test_province_war_actions.gd`.

Wybór casus belli i potwierdzenie Rewanżu pokazują, kto wesprze każdą stronę i jak zmienia to szansę, osobno dla każdego powodu, na który gracza stać. Sekcja konfliktów wymienia wspierających i pokazuje cudze wojny, w których gracz pomaga.

- [ ] **Step 1: testy**

```diff
diff --git a/tests/ui/test_conflict_section.gd b/tests/ui/test_conflict_section.gd
index 7c4e4ec..e3d0b86 100644
--- a/tests/ui/test_conflict_section.gd
+++ b/tests/ui/test_conflict_section.gd
@@ -444,3 +444,35 @@ func test_double_click_on_peace_does_not_end_the_next_war():
 		await get_tree().process_frame
 	await _click_at(viewport, position)
 	assert_eq(state.active_wars.size(), 0, "blokada po akcji mija")
+
+# === Spec 23 etap 7b: wsparcie ===
+
+func _supported_war(state: Node, attacker_id: String, defender_id: String) -> War:
+	var war: War = WarScript.new()
+	war.attacker_id = attacker_id
+	war.defender_id = defender_id
+	war.state = "BATTLING"
+	state.active_wars.append(war)
+	SupportManager.new().add(state, war, "coptic_christianity", defender_id, true)
+	return war
+
+func test_a_war_lists_the_supporters_of_both_sides():
+	for player_defends: bool in [true, false]:
+		var state := _make_state()
+		add_child_autofree(state)
+		_supported_war(state, "zoroastrianism" if player_defends else "islam", "islam" if player_defends else "zoroastrianism")
+		var s := await _instance(state)
+		var details: Label = s.get_node("%ListVBox").get_child(0).find_child("Details", true, false)
+		assert_string_contains(details.text, "%s: %s." % ["Wspierają Cię" if player_defends else "Wspierają przeciwnika",
+			state.get_religion("coptic_christianity").display_name])
+
+func test_a_war_the_player_only_supports_is_visible():
+	var state := _make_state()
+	add_child_autofree(state)
+	var war := _supported_war(state, "slavic_paganism", "eastern_christianity")
+	SupportManager.new().add(state, war, "islam", "eastern_christianity", true)
+	var s := await _instance(state)
+	assert_true(s.visible)
+	var label: Label = s.get_node("%ListVBox").get_child(0)
+	assert_string_contains(label.text, "Wspierasz w wojnie: %s (przeciwnik: %s)" % [
+		state.get_religion("eastern_christianity").display_name, state.get_religion("slavic_paganism").display_name])
diff --git a/tests/ui/test_diplomacy_texts.gd b/tests/ui/test_diplomacy_texts.gd
index 4625832..5316ea5 100644
--- a/tests/ui/test_diplomacy_texts.gd
+++ b/tests/ui/test_diplomacy_texts.gd
@@ -350,3 +350,62 @@ func test_an_ally_shows_whether_one_can_count_on_it() -> void:
 	state.get_religion(COPTS).defeated_at_turn = 1
 	assert_string_contains(_terms(_panel(state, COPTS)), "Pomoc w obronie: żadnej, bo ta religia już przegrała.")
 	assert_false(_terms(_panel(state, EAST)).contains("Pomoc w obronie"), "tylko przy własnym sojuszniku")
+
+# === Prognoza przed wypowiedzeniem wojny ===
+
+func test_the_forecast_names_the_helpers_and_the_change_of_the_chance() -> void:
+	var state := _coalition_state()
+	dm.get_or_create_relation(state, "western_christianity", EAST).alliance_active = true
+	assert_true(CoalitionManager.new().convene(state, "islam", EAST))
+	var before: int = state.relations.size()
+	var text := DiplomacyTexts.war_forecast(state, EAST, ["border_dispute"], "lewant")
+	var sm := SupportManager.new()
+	var wm := WarManager.new()
+	var war := sm.forecast(state, "islam", EAST, "border_dispute")
+	var with_help := roundi(100.0 * wm.win_chance(war, "islam", "lewant", state))
+	sm.end_war(state, war)
+	var alone := roundi(100.0 * wm.win_chance(war, "islam", "lewant", state))
+	assert_eq(text, "Wesprą Cię: %s.\nObrońcę wesprą: %s.\nSzansa ataku dziś: %d%%, bez wsparcia %d%%." % [
+		state.get_religion(COPTS).display_name, state.get_religion("western_christianity").display_name, with_help, alone])
+	assert_eq(state.active_wars.size(), 0)
+	assert_eq(state.relations.size(), before)
+
+func test_a_forecast_without_helpers_shows_one_chance() -> void:
+	var text := DiplomacyTexts.war_forecast(_state(), EAST, ["border_dispute"], "lewant")
+	assert_true(text.begins_with("Obrońcy nikt nie wesprze.\nSzansa ataku dziś: "), text)
+	assert_false(text.contains("bez wsparcia"))
+
+# Prestiż to część siły, więc droższy powód daje mniejszą szansę; zapowiedź ma się zgadzać z pierwszym uderzeniem.
+func test_the_forecast_counts_the_cost_of_each_reason() -> void:
+	var chances: Array[int] = []
+	for cb: String in ["rewanz", "border_dispute"]:
+		var state := _state()
+		var player: Religion = state.get_player_religion()
+		player.prestige = 40
+		player.interdict_grievance_from_id = EAST
+		player.interdict_grievance_until = state.current_turn + 5
+		var both := DiplomacyTexts.war_forecast(state, EAST, ["rewanz", "border_dispute"], "lewant")
+		assert_eq(player.prestige, 40)
+		var war := WarManager.new().declare_war("islam", EAST, cb, state)
+		assert_not_null(war)
+		chances.append(roundi(100.0 * WarManager.new().win_chance(war, "islam", "lewant", state)))
+		assert_string_contains(both, "Szansa ataku dziś (%s): %d%%." % [UIConstants.casus_belli_label(cb), chances[-1]])
+	assert_gt(chances[0], chances[1])
+
+func test_the_forecast_is_shown_before_both_ways_of_declaring_a_war() -> void:
+	var state := _state()
+	dm.get_or_create_relation(state, COPTS, EAST).alliance_active = true
+	var actions: ProvinceActions = load("res://scenes/ui/map/ProvinceActions.tscn").instantiate()
+	add_child_autofree(actions)
+	actions.bind(state, "lewant")
+	actions.get_node("%WarButton").emit_signal("pressed")
+	var shown: String = actions.get_node("%CBPicker").get_node("%ForecastLabel").text
+	assert_eq(shown, DiplomacyTexts.war_forecast(state, EAST,
+		WarManager.new().declarable_casus_belli(state.get_player_religion(), state.get_religion(EAST), state), "lewant"))
+	assert_string_contains(shown, "Obrońcę wesprą: " + state.get_religion(COPTS).display_name)
+	var player: Religion = state.get_player_religion()
+	player.interdict_grievance_from_id = EAST
+	player.interdict_grievance_until = state.current_turn + 5
+	var panel := _panel(state, EAST)
+	panel.get_node("%RewanzButton").emit_signal("pressed")
+	assert_string_contains(panel.get_node("%ConfirmDialog").dialog_text, DiplomacyTexts.war_forecast(state, EAST, ["rewanz"]))
diff --git a/tests/ui/test_province_war_actions.gd b/tests/ui/test_province_war_actions.gd
index 0b45f82..8997995 100644
--- a/tests/ui/test_province_war_actions.gd
+++ b/tests/ui/test_province_war_actions.gd
@@ -79,8 +79,8 @@ func _center(control: Control) -> Vector2:
 # ląduje przycisk misjonarza, dyplomacji albo kaznodziejów.
 const SCROLLED_HEIGHT := 540
 func _double_click_in_picker(actions: ProvinceActions, target: Button, expect_button_underneath: bool) -> void:
-	# Dolna część przycisku: gracz nie celuje w środek.
-	var position := target.get_global_transform() * (target.size * Vector2(0.5, 0.75))
+	# Góra przycisku: gracz nie celuje w środek, a niżej po zamknięciu listy z prognozą leży opis, nie przycisk.
+	var position := target.get_global_transform() * (target.size * Vector2(0.5, 0.1))
 	_push_click(actions.get_viewport(), position)
 	InputGuard.prolong(actions)
 	await _settle()
```

- [ ] **Step 2: FAIL.** Oczekiwane: `Parse Error: Static function "war_forecast()" not found` (GUT pomija `test_diplomacy_texts.gd`, 18 testów) oraz nie przechodzą `test_a_war_lists_the_supporters_of_both_sides` i `test_a_war_the_player_only_supports_is_visible`. `test_province_war_actions.gd` przechodzi także z nowym punktem kliknięcia.

- [ ] **Step 3: kod**

```diff
diff --git a/scenes/ui/map/CBPicker.tscn b/scenes/ui/map/CBPicker.tscn
index 4d0ad1e..c514758 100644
--- a/scenes/ui/map/CBPicker.tscn
+++ b/scenes/ui/map/CBPicker.tscn
@@ -11,6 +11,11 @@ script = ExtResource("1")
 [node name="Header" type="Label" parent="VBox"]
 text = "Wybierz casus belli:"
 
+[node name="ForecastLabel" type="Label" parent="VBox"]
+unique_name_in_owner = true
+autowrap_mode = 3
+theme_type_variation = &"Caption"
+
 [node name="WarningLabel" type="Label" parent="VBox"]
 unique_name_in_owner = true
 visible = false
diff --git a/scripts/ui/DiplomacyTexts.gd b/scripts/ui/DiplomacyTexts.gd
index 111cc9f..af1425d 100644
--- a/scripts/ui/DiplomacyTexts.gd
+++ b/scripts/ui/DiplomacyTexts.gd
@@ -238,6 +238,34 @@ static func ally_help(state: Node, player_id: String, ally_id: String) -> String
 		return "Pomoc w obronie: możesz na nią liczyć."
 	return "Pomoc w obronie: możesz na nią liczyć, chyba że napadnie Cię ktoś, z kim łączy ją więź (%s)." % names(state, friends)
 
+# Kto wesprze którą stronę, gdy gracz wypowie tę wojnę, i jak zmieni to szansę. Szansa liczy się po zapłacie, więc
+# zależy od kosztu i premii powodu; `cbs` to powody, na które gracza stać. province_id: szansa ataku na tę prowincję,
+# "" = w najlepszym ataku. Wojna jest tymczasowa, więc pytanie niczego nie zmienia.
+static func war_forecast(state: Node, defender_id: String, cbs: Array[String], province_id: String = "") -> String:
+	var player_id: String = state.player_religion_id
+	var sm := SupportManager.new()
+	var war := sm.forecast(state, player_id, defender_id, cbs[0])
+	var lines: Array[String] = []
+	var own := sm.supporters(war, player_id)
+	var enemy := sm.supporters(war, defender_id)
+	if not own.is_empty():
+		lines.append("Wesprą Cię: %s." % names(state, own))
+	lines.append("Obrońcę wesprą: %s." % names(state, enemy) if not enemy.is_empty() else "Obrońcy nikt nie wesprze.")
+	for cb: String in cbs:
+		war = sm.forecast(state, player_id, defender_id, cb)
+		var chance := _attack_chance(state, war, province_id)
+		if chance == 0:
+			continue
+		sm.end_war(state, war)
+		lines.append("Szansa ataku dziś%s: %d%%%s." % [
+			"" if cbs.size() == 1 else " (%s)" % UIConstants.casus_belli_label(cb), chance,
+			"" if own.is_empty() and enemy.is_empty() else ", bez wsparcia %d%%" % _attack_chance(state, war, province_id)])
+	return "\n".join(lines)
+
+static func _attack_chance(state: Node, war: War, province_id: String) -> int:
+	return roundi(100.0 * (AIManager.best_attack_chance(war, state) if province_id == ""
+		else WarManager.new().win_chance(war, war.attacker_id, province_id, state)))
+
 static func names(state: Node, ids: Array[String]) -> String:
 	return ", ".join(ids.map(func(id: String) -> String: return state.get_religion(id).display_name))
 
diff --git a/scripts/ui/map/CBPicker.gd b/scripts/ui/map/CBPicker.gd
index 41332af..cdbf8ca 100644
--- a/scripts/ui/map/CBPicker.gd
+++ b/scripts/ui/map/CBPicker.gd
@@ -7,6 +7,7 @@ signal cancelled
 var _defender_id: String = ""
 
 @onready var _list: VBoxContainer = %CBList
+@onready var _forecast: Label = %ForecastLabel
 @onready var _warning: Label = %WarningLabel
 @onready var _cancel: Button = %CancelButton
 
@@ -14,8 +15,9 @@ func _ready() -> void:
 	visible = false
 	_cancel.pressed.connect(_on_cancel)
 
-func open(cbs: Array[String], defender_id: String, prestige: int, warning: String = "") -> void:
+func open(cbs: Array[String], defender_id: String, prestige: int, forecast: String, warning: String = "") -> void:
 	_defender_id = defender_id
+	_forecast.text = forecast
 	_warning.text = warning
 	_warning.visible = warning != ""
 	for c in _list.get_children():
diff --git a/scripts/ui/map/ProvinceActions.gd b/scripts/ui/map/ProvinceActions.gd
index 29227a4..e1523ac 100644
--- a/scripts/ui/map/ProvinceActions.gd
+++ b/scripts/ui/map/ProvinceActions.gd
@@ -248,7 +248,9 @@ func _on_war_pressed() -> void:
 	if _is_guarded() or _closed_text(player) != "":
 		return
 	# Lista także przy jednym CB: pokazuje koszt przed wypowiedzeniem.
-	_cb_picker.open(WarManager.new().available_casus_belli(player, target, state), target.id, player.prestige,
+	var wm := WarManager.new()
+	_cb_picker.open(wm.available_casus_belli(player, target, state), target.id, player.prestige,
+		DiplomacyTexts.war_forecast(state, target.id, wm.declarable_casus_belli(player, target, state), province_id),
 		aggression_warning(state, target.id))
 	await get_tree().process_frame
 	if not is_inside_tree():
diff --git a/scripts/ui/world/ActionPanel.gd b/scripts/ui/world/ActionPanel.gd
index d04070b..49e1898 100644
--- a/scripts/ui/world/ActionPanel.gd
+++ b/scripts/ui/world/ActionPanel.gd
@@ -357,6 +357,7 @@ func _request_confirm(kind: String) -> void:
 			_confirm_dialog.dialog_text += "\n" + warning
 	elif kind == "rewanz":
 		_confirm_dialog.dialog_text = "Wypowiedzieć wojnę %s z CB Rewanż? Akcja jednorazowa." % name
+		_confirm_dialog.dialog_text += "\n" + DiplomacyTexts.war_forecast(state, target_id, ["rewanz"])
 		if not WarManager.new().shares_border(state.player_religion_id, target_id, state):
 			_confirm_dialog.dialog_text += "\nUwaga: nie macie wspólnej granicy, więc nie zaatakujesz żadnej prowincji."
 	elif kind == "break_alliance":
diff --git a/scripts/ui/world/ConflictSection.gd b/scripts/ui/world/ConflictSection.gd
index 562ac8c..00bbd69 100644
--- a/scripts/ui/world/ConflictSection.gd
+++ b/scripts/ui/world/ConflictSection.gd
@@ -40,12 +40,15 @@ func refresh() -> void:
 	var player_id: String = state.player_religion_id
 	var wars := _player_wars(player_id)
 
-	visible = wars.size() > 0
-	_header_label.text = "⚔ Aktywne konflikty (%d)" % wars.size()
+	var supported: Array[War] = state.active_wars.filter(func(war: War) -> bool: return war.is_supported_by(player_id))
+	visible = wars.size() + supported.size() > 0
+	_header_label.text = "⚔ Aktywne konflikty" + (" (%d)" % wars.size() if not wars.is_empty() else "")
 
 	for war: War in wars:
 		var row := _build_row(war, player_id)
 		_list_vbox.add_child(row)
+	for war: War in supported:
+		_list_vbox.add_child(_build_support_label(war, player_id))
 
 func _player_wars(player_id: String) -> Array[War]:
 	var wars: Array[War] = []
@@ -56,6 +59,16 @@ func _player_wars(player_id: String) -> Array[War]:
 			wars.append(war)
 	return wars
 
+# Cudza wojna, w której gracz pomaga: kosztuje zmęczenie, więc ma być widoczna.
+func _build_support_label(war: War, player_id: String) -> Label:
+	var side_id := war.defender_id if player_id in SupportManager.new().supporters(war, war.defender_id) else war.attacker_id
+	var label := Label.new()
+	label.text = "Wspierasz w wojnie: %s (przeciwnik: %s). +%d zmęczenia na turę, koniec przy %d (teraz %d)." % [
+		state.get_religion(side_id).display_name, state.get_religion(war.other_side(side_id)).display_name,
+		int(SupportManager.WEARINESS_PER_TURN), int(SupportManager.WEARINESS_LIMIT), int(state.get_player_religion().war_weariness)]
+	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
+	return label
+
 # Powód, dla którego gracz nie może już użyć żadnego przycisku; "" = może.
 func _closed_text() -> String:
 	if state.get_player_religion().defeated_at_turn != -1:
@@ -102,6 +115,10 @@ func _build_row(war: War, player_id: String) -> HBoxContainer:
 	if not lost.is_empty():
 		lines.append("Okupują Twoje: %s.%s" % [UIConstants.province_names(lost, state),
 			" Dopóki trwa okupacja, możesz je odbijać z mapy." if closed == "" else ""])
+	for side_and_text: Array in [[player_id, "Wspierają Cię"], [other_id, "Wspierają przeciwnika"]]:
+		var helpers := SupportManager.new().supporters(war, side_and_text[0])
+		if not helpers.is_empty():
+			lines.append("%s: %s." % [side_and_text[1], DiplomacyTexts.names(state, helpers)])
 	for side_and_text: Array in [[player_id, "Umacniasz się"], [other_id, "Oni się umacniają"]]:
 		var rest: int = war.resting_until.get(side_and_text[0], 0) - state.current_turn
 		if rest > 0 and closed == "":
```

- [ ] **Step 4:** `TEST` — PASS, 94 / 1426.
- [ ] **Step 5: commit.** `git add scenes/ui/map/CBPicker.tscn scripts/ui/DiplomacyTexts.gd scripts/ui/map/CBPicker.gd scripts/ui/map/ProvinceActions.gd scripts/ui/world/ActionPanel.gd scripts/ui/world/ConflictSection.gd tests/ui/test_conflict_section.gd tests/ui/test_diplomacy_texts.gd tests/ui/test_province_war_actions.gd`, commit `feat: prognoza wsparcia przed wojną i wspierający w konfliktach (spec 23)`.

## Chunk 5: okno, pomiar i dokumentacja

### Task 12: prawdziwe okno 1280x720 (bez commitu)

- [ ] **Step 1:** `TEST` 3 razy, jeden po drugim — PASS za każdym razem.
- [ ] **Step 2: skrypt okna.** Zapisz jako `/tmp/s7b-window.gd`:

```gdscript
extends SceneTree

# Prawdziwe okno, etap 7b. Argument po "--": KATALOG_ZRZUTÓW.
const SLAVS := "slavic_paganism"
const EAST := "eastern_christianity"
const WEST := "western_christianity"
const COPTS := "coptic_christianity"
const ARABS := "arabian_paganism"
const ISLAM := "islam"

var out := ""
var gs: Node
var dm := DiplomacyManager.new()
var cm := CoalitionManager.new()
var sm := SupportManager.new()
var wm := WarManager.new()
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
	for religion: Religion in gs.all_religions():
		religion.prestige = 200
	await _call_to_an_ally()
	await _rewanz_forecast()
	await _coalition_invite()
	await _coalition_in_the_world_tab()
	await _forecast_and_war()
	await _leave_coalition()
	await _summary()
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
	await _mouse(button.get_global_transform_with_canvas() * (button.size / 2.0))
	await _frames()
	if not hit[0]:
		_expect(false, "klik w " + what)

func _mouse(p: Vector2, clicks: int = 1) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = p
	motion.global_position = p
	root.push_input(motion, true)
	await _frames(2)
	for i in 2 * clicks:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = i % 2 == 0
		event.double_click = i == 2
		event.position = p
		event.global_position = p
		root.push_input(event, true)
		await _frames(1)

func _in_view(rect: Rect2i) -> bool:
	return Rect2i(Vector2i.ZERO, Vector2i(root.get_visible_rect().size)).encloses(rect)

# Podwójne kliknięcie myszą w OK (albo Anuluj) okienka potwierdzenia. Żaden przycisk pod nim nie może zadziałać.
func _answer_confirm(panel: Node, confirm: bool) -> void:
	var dialog: ConfirmationDialog = panel.get_node("%ConfirmDialog")
	_expect(dialog.visible and _in_view(Rect2i(dialog.position, dialog.size)), "potwierdzenie w oknie")
	var button := dialog.get_ok_button() if confirm else dialog.get_cancel_button()
	var p := Vector2(dialog.position) + button.get_global_rect().get_center()
	for other: Button in panel.find_children("*Button", "Button", true, false):
		if other.is_visible_in_tree() and other.get_global_rect().has_point(p):
			print("pod kursorem: ", other.text, " aktywny=", not other.disabled)
	var hit := [false]
	(dialog.confirmed if confirm else dialog.canceled).connect(func() -> void: hit[0] = true, CONNECT_ONE_SHOT)
	await _mouse(p, 2)
	await _frames()
	_expect(hit[0] and not dialog.visible, "klik myszą w okienko potwierdzenia")
	_expect(panel._pending_action == "", "podwójny klik nie otwiera kolejnego okienka")
	await _unlock()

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

func _conflicts() -> Node:
	await _click(shell.get_node("%TabBar").get_node("%WorldButton"))
	return shell.get_node("%WorldTab").find_child("ConflictSection", true, false)

func _war_row(section: Node) -> Node:
	return section.get_node("%ListVBox").get_child(0)

func _details(section: Node) -> String:
	return _war_row(section).get_child(0).get_node("Details").text

func _name(id: String) -> String:
	return gs.get_religion(id).display_name

func _tense(id: String, target_id: String, tension: float) -> void:
	dm.get_or_create_relation(gs, id, target_id).military_tension = tension

# Sprawdza okienko decyzji, robi zrzut i klika wybraną odpowiedź prawdziwą myszą.
func _dialog(title: String, parts: Array, option: int, shot: String) -> void:
	shell.refresh()
	await _unlock()
	_expect(shell._war_dialog != null, "okienko: " + title)
	if shell._war_dialog == null:
		return
	var body: Label = shell._war_dialog.get_node("%BodyLabel")
	print(shell._war_dialog.get_node("%TitleLabel").text, "\n", body.text)
	_expect(shell._war_dialog.get_node("%TitleLabel").text == title, "tytuł: " + title)
	for part: String in parts:
		_expect(body.text.contains(part), "treść: " + part)
	await _in_window(body, "treść okienka")
	var options: Array = shell._war_dialog.get_node("%OptionsBox").get_children()
	for button: Button in options:
		await _in_window(button, button.text)
	await _shot(shot)
	await _click(options[option])
	await _unlock()

# Prawdziwe wypowiedzenie wojny; wymuszony jest tylko sojusz i brak ochrony początkowej.
func _call_to_an_ally() -> void:
	dm.get_or_create_relation(gs, EAST, COPTS).alliance_active = true
	var war := wm.declare_war(ISLAM, COPTS, wm.available_casus_belli(gs.get_religion(ISLAM), gs.get_religion(COPTS), gs)[0], gs)
	_expect(war != null, "wojna islamu z Koptami")
	await _dialog("Wezwanie na pomoc: " + _name(COPTS), ["przeciwnik: " + _name(ISLAM), "Odmowa zrywa sojusz"], 0, "1-call")
	_expect(war.is_supported_by(EAST), "gracz wspiera Koptów")
	var section: Node = await _conflicts()
	var label: Label = section.get_node("%ListVBox").get_child(0)
	print(label.text)
	_expect(label.text.contains("Wspierasz w wojnie: " + _name(COPTS)), "sekcja: wspierasz")
	await _in_window(label, "linia o wsparciu")
	await _shot("2-supporting")

# STAN WYMUSZONY: Słowianie są potępieni, a trzy religie mają z nimi napięcie 60.
func _coalition_invite() -> void:
	gs.get_religion(SLAVS).condemned_until = gs.current_turn + 50
	for id: String in [WEST, COPTS, EAST]:
		_tense(id, SLAVS, 60.0)
	_expect(cm.convene(gs, WEST, SLAVS), "Zachód zwołuje koalicję")
	await _dialog("Koalicja przeciw: " + _name(SLAVS), ["Zwołuje: " + _name(WEST), "Powód: cel jest potępiony"], 0, "4-invite")
	_expect(EAST in cm.find_against(gs, SLAVS).members, "gracz w koalicji")

func _select(id: String) -> Node:
	await _click(shell.get_node("%TabBar").get_node("%WorldButton"))
	var world: Node = shell.get_node("%WorldTab")
	world.preselect_religion(id)
	await _frames()
	return world.get_node("%ActionPanel")

func _coalition_in_the_world_tab() -> void:
	var panel: Node = await _select(SLAVS)
	print(panel.get_node("%CoalitionLabel").text)
	_expect(panel.get_node("%CoalitionLabel").text.contains("Koalicja przeciw: %s\nCzłonkowie (3)" % _name(SLAVS)), "skład koalicji")
	await _in_window(panel.get_node("%CoalitionLabel"), "koalicja")
	await _in_window(panel.get_node("%LeaveCoalitionButton"), "Wystąp")
	await _shot("5-coalition-member")
	panel = await _select(COPTS)
	print(panel.get_node("%TermsLabel").text)
	_expect(panel.get_node("%TermsLabel").text.contains("Pomoc w obronie: "), "pomoc sojusznika")
	await _reveal(panel.get_node("%TermsLabel"))
	await _shot("6-ally")
	# STAN WYMUSZONY: napięcie z islamem, który sam wypowiedział wojnę Koptom.
	_tense(EAST, ISLAM, 60.0)
	_tense(COPTS, ISLAM, 60.0)
	_tense(ARABS, ISLAM, 60.0)
	shell.refresh()
	panel = await _select(ISLAM)
	print(panel.get_node("%TermsLabel").text)
	_expect(panel.get_node("%TermsLabel").text.contains("Koalicja: cel prowadzi wojnę"), "powód i chętni")
	var button: Button = panel.get_node("%ConveneButton")
	await _in_window(button, button.text)
	await _shot("7-convene")
	await _click(button)
	var dialog: ConfirmationDialog = panel.get_node("%ConfirmDialog")
	print(dialog.dialog_text)
	_expect(dialog.dialog_text.contains("Powód: cel prowadzi wojnę") and dialog.dialog_text.contains("Zgodzą się: "), "potwierdzenie zwołania")
	await _shot("8-convene-confirm")
	var bonds: String = gs.get_religion(ISLAM).suzerain_id + gs.get_religion(EAST).suzerain_id
	var missions: int = gs.missionary_missions.size()
	await _answer_confirm(panel, true)
	_expect(gs.get_religion(ISLAM).suzerain_id + gs.get_religion(EAST).suzerain_id == bonds
		and gs.missionary_missions.size() == missions, "podwójny klik nie uruchamia innej akcji")
	_expect(cm.find_against(gs, ISLAM) != null, "koalicja przeciw islamowi")

func _forecast_and_war() -> void:
	dm.get_or_create_relation(gs, EAST, SLAVS).military_tension = 60.0
	await _open_province("panonia")
	await _click(_actions().get_node("%WarButton"))
	var picker: Node = _actions().get_node("%CBPicker")
	var forecast: Label = picker.get_node("%ForecastLabel")
	print(forecast.text)
	_expect(forecast.text.contains("Wesprą Cię: ") and forecast.text.contains(", bez wsparcia "), "prognoza wsparcia")
	await _in_window(forecast, "prognoza")
	var choice: Button = picker.get_node("%CBList").get_children().filter(func(b: Node) -> bool: return not b.is_queued_for_deletion())[0]
	await _in_window(choice, choice.text)
	await _shot("9-forecast")
	await _click(choice)
	var war: War = wm.find_war(EAST, SLAVS, gs)
	_expect(war != null and not sm.supporters(war, EAST).is_empty(), "koalicja wspiera gracza")
	await _unlock()
	var section: Node = await _conflicts()
	print(_details(section))
	_expect(_details(section).contains("Wspierają Cię: "), "sekcja: kto wspiera")
	for i in range(1, 4):
		await _in_window(_war_row(section).get_child(i), _war_row(section).get_child(i).text)
	await _shot("10-conflict")

func _leave_coalition() -> void:
	var panel: Node = await _select(SLAVS)
	await _click(panel.get_node("%LeaveCoalitionButton"))
	var text: String = panel.get_node("%ConfirmDialog").dialog_text
	print(text)
	_expect(text.contains("Tracisz 10 prestiżu") and text.contains("stracisz wsparcie: "), "skutki wyjścia")
	await _shot("11-leave-confirm")
	await _answer_confirm(panel, true)
	_expect(EAST not in cm.find_against(gs, SLAVS).members, "gracz poza koalicją")
	_expect(sm.supporters(wm.find_war(EAST, SLAVS, gs), EAST).is_empty(), "koniec wsparcia dla gracza")

# STAN WYMUSZONY: Zachód rzucił na gracza interdykt.
func _rewanz_forecast() -> void:
	var player: Religion = gs.get_religion(EAST)
	player.interdict_grievance_from_id = WEST
	player.interdict_grievance_until = gs.current_turn + 5
	shell.refresh()
	var panel: Node = await _select(WEST)
	await _click(panel.get_node("%RewanzButton"))
	var text: String = panel.get_node("%ConfirmDialog").dialog_text
	print(text)
	_expect(text.contains("Rewanż") and text.contains("Szansa ataku dziś: "), "prognoza przy Rewanżu")
	await _shot("3-rewanz-forecast")
	await _answer_confirm(panel, false)
	_expect(wm.find_war(EAST, WEST, gs) == null, "Anuluj nie wypowiada wojny")
	player.interdict_grievance_from_id = ""

func _summary() -> void:
	await _click(shell.get_node("%Header").get_node("%EndTurnButton"))
	await _unlock()
	for i in 10:
		if shell._war_dialog == null:
			break
		var options: Array = shell._war_dialog.get_node("%OptionsBox").get_children()
		await _click(options[options.size() - 1])
		await _unlock()
	_expect(shell._summary_dialog != null, "podsumowanie tury")
	if shell._summary_dialog == null:
		return
	var own: Label = shell._summary_dialog.get_node("%OwnLabel")
	print(own.text)
	for part: String in ["Dołączasz do koalicji", "Zwołujesz koalicję", "W wojnie wspiera Cię", "Wspierasz w wojnie", "Występujesz z koalicji"]:
		_expect(own.text.contains(part), "podsumowanie: " + part)
	await _in_window(shell._summary_dialog.get_node("%CloseButton"), "Zamknij")
	await _shot("12-summary")
	var world: Label = shell._summary_dialog.get_node("%WorldLabel")
	print("NA ŚWIECIE:\n", world.text)
	_expect(world.text.contains("Nowa koalicja przeciw: %s. Członkowie: " % _name(SLAVS)), "Na świecie: nowa koalicja")
	var scroll := _scroll_of(world)
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	await _frames()
	_expect(scroll.get_global_rect().grow(1.0).encloses(Rect2(world.get_global_rect().end - Vector2(1, 1), Vector2.ZERO)), "ostatnia linia widoczna po przewinięciu")
	await _shot("13-summary-world")
	await _click(shell._summary_dialog.get_node("%CloseButton"))
	await _unlock()
	_expect(not shell.is_end_turn_disabled(), "End Turn znowu działa")
```

- [ ] **Step 3: okno.** W tle, z wyjściem do pliku, **bez** `--headless`: `godot --path . -s /tmp/s7b-window.gd -- "$PWD/cmux-assets/spec-23-stage-7b"`. Oczekiwane: `okno=[P: (0.0, 0.0), S: (1280.0, 720.0)]`, same linie `OK`, na końcu `KONIEC doszedł=true błędy=0`, brak `BŁĄD`, `SCRIPT ERROR` i `WATCHDOG`, trzynaście zrzutów.

  Prawdziwe są wypowiedzenie wojny, wezwanie, zwołanie, dołączenie, wyjście z koalicji, prognoza przy Rewanżu i podsumowanie z przewiniętą częścią „Na świecie” po `Zakończ turę`. Wymuszone są sojusz, potępienie, napięcia, prestiż i prawo do Rewanżu, co zaznaczają komentarze. Wszystkie przyciski, także `OK` i `Anuluj` w okienkach potwierdzenia, klika mysz; okienka potwierdzenia klika dwa razy pod rząd.
- [ ] **Step 4:** Obejrzyj wszystkie trzynaście zrzutów. Sprawdź: teksty po polsku i nieucięte, brak ID w rodzaju `eastern_christianity`, okienka w całości w oknie, prognoza nad przyciskami casus belli. Błąd wyglądu naprawiaj osobnym cyklem test → poprawka → commit. Zrzutów nie commituj.

### Task 13: pomiar „po” i dokumentacja

**Files:** Modify `docs/superpowers/specs/23-playable-core-design.md`, `CLAUDE.md`

- [ ] **Step 1: pomiar „po”.** Polecenie z Tasku 0, Step 5, z `/tmp/s7b-after` zamiast `/tmp/s7b-before` (w obu miejscach). **Tylko raport, bez strojenia.** Prototyp dał (70 partii, 10 ziaren na religię):

| | Przed | Po |
|---|---|---|
| najwcześniejszy koniec | tura 48 | tura 48 |
| mediana / najpóźniejszy koniec | 63 / 129 | 58,5 / 131 |
| Ziemia Świętych Gajów (Słowianie) | 34 | 31 |
| odrodzenie Zoroastryzmu | 23 | 27 |
| Ziemia Święta (Bizancjum / Koptowie / Religie Arabskie / Słowianie) | 8 / 2 / 2 / 1 | 4 / 3 / 0 / 0 |
| dominacja (Bizancjum) / hegemonia prestiżu (Chrześcijaństwo Zachodnie) | 0 / 0 | 2 / 3 |
| wojny na partię (rozpoczęte / zakończone) | 4,7 / 4,0 | 4,6 / 3,9 |
| wojny ze wsparciem na partię | 0 | 3,9 |
| wsparcia na partię (sojusznicy / koalicje) | 0 / 0 | 2,2 / 5,4 |
| odmowy wsparcia na partię | 0 | 1,1 |
| wsparcia przerwane zmęczeniem na partię | 0 | 0,6 |
| koalicje na partię (zwołane / rozpady / wyjścia członków) | 0 / 0 / 0 | 1,6 / 1,2 / 0,3 |
| wyjścia zwołującego z własnej koalicji w 70 partiach | 0 | 15 |
| zaproszenia gracza do koalicji w 70 partiach | 0 | 26 |
| uderzenia napastnika / obrońcy na partię | 16,7 / 16,3 | 11,7 / 16,1 |
| okupacje przez obrońcę na partię | 4,3 | 2,1 |
| odbicia na partię (obrońca / napastnik) | 3,4 / 2,6 | 3,9 / 1,4 |
| aneksje w 70 partiach (napastnik / obrońca) | 47 / 61 | 52 / 29 |
| klęski z wyczerpania w 70 partiach (napastnik / obrońca) | 29 / 46 | 15 / 13 |
| sojusze (zawarte / zerwane) na partię | 3,8 / 0 | 4,3 / 0,9 |
| sobory / patronaty / interdykty na partię | 1,0 / 1,5 / 7,1 | 1,0 / 1,5 / 6,8 |
| linie „Na świecie” w podsumowaniach na partię | 17 | 30 |
| średni prestiż NPC na końcu | 324 | 310 |

  Zmęczenie zwołującego: poprzednia wersja prototypu, bez reguły `tired` i pozostałych poprawek z recenzji, dała 29 wyjść z własnej koalicji i 35 wyjść w ogóle, końcowa 15 i 19.

  Drugi przebieg, z graczem, który przyjmuje każdą propozycję, wezwanie i zaproszenie. Raz: `mkdir -p /tmp/s7b-accept`. Potem:

```
(for r in islam western_christianity eastern_christianity zoroastrianism coptic_christianity arabian_paganism slavic_paganism; do godot --headless --path . -s /tmp/s7b-measure.gd -- $r accept > /tmp/s7b-accept/$r.log 2>&1 & done; wait); python3 /tmp/s7b-stats.py /tmp/s7b-accept
```

  Prototyp dał: mediana 60, najkrótsza 48, 81 wezwań i 28 zaproszeń gracza, 192 wsparcia sojuszników, 395 koalicji, 88 odmów, 129 koalicji zwołanych.

  Odpowiedz: czy któraś partia kończy się przed turą 40 (jeśli tak, zgłoś to na początku raportu i nie zamykaj etapu); czy wyniki zgadzają się z tabelą, a jeśli nie, co je zmieniło.
- [ ] **Step 2: trudność podboju.** Zapisz jako `/tmp/s7b-reach.gd` (strategie A, B i C ze specu, „7a: pomiar po wdrożeniu”, to tu 0, 1 i 2). Raz: `mkdir -p /tmp/s7b-reach`.

```gdscript
extends SceneTree
# Czy gracz zdobywa prowincję: strategia stara (pokój przed uderzeniem) i nowa (także zaraz po wygranej).
func _init() -> void:
	var GS = load("res://scripts/engine/GameState.gd")
	var R = load("res://tests/engine/test_war_reachability.gd")
	for smart in [0, 1, 2]:
		for pid in OS.get_cmdline_user_args():
			var line := []
			for s in range(1, 21):
				var gs = GS.new()
				var graph = ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
				gs.initialize(pid, ReligionLoader.with_provinces(ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
				var rng := RandomNumberGenerator.new()
				rng.seed = s
				var tm := TurnManager.new()
				tm.set_ai_override(AIManager.new(rng))
				var start: int = graph.provinces_with_owner(pid).size()
				var got := -1
				for i in 80:
					_turn(gs, rng, smart)
					if graph.provinces_with_owner(pid).size() > start:
						got = gs.current_turn
						break
					if gs.is_game_over() or gs.get_player_religion().defeated_at_turn != -1:
						got = -gs.current_turn
						break
					tm.process_turn(gs)
				line.append(got)
				gs.free()
			var ok = line.filter(func(x): return x > 0).size()
			print("strategia=%s %s %d/20 %s" % [smart, pid, ok, line])
	quit()

func _turn(gs, rng, smart) -> void:
	var wm := WarManager.new()
	var player: Religion = gs.get_player_religion()
	var fighting := false
	for war: War in gs.active_wars.duplicate():
		if not player.id in [war.attacker_id, war.defender_id]:
			continue
		if war.attacker_id == player.id: fighting = true
		elif not smart: continue
		if wm.propose_peace(war, player.id, wm.annexation_terms(war, gs), gs): continue
		var t := _targets(wm, war, player.id, gs)
		if t.is_empty(): continue
		if smart:
			t.sort_custom(func(a, b): return _chance(wm, war, player.id, a, gs) > _chance(wm, war, player.id, b, gs))
		_attack(wm, war, player.id, t[0], gs, rng)
		if smart: wm.propose_peace(war, player.id, wm.annexation_terms(war, gs), gs)
	if fighting: return
	var best = null
	var best_chance := 0.0
	var best_cb := ""
	for other: Religion in gs.all_religions():
		var cbs := wm.declarable_casus_belli(player, other, gs)
		if not wm.shares_border(player.id, other.id, gs) or cbs.is_empty():
			continue
		if smart < 2:
			wm.declare_war(player.id, other.id, cbs[0], gs)
			return
		var w := War.new()
		w.attacker_id = player.id
		w.defender_id = other.id
		w.casus_belli = cbs[0]
		w.state = "BATTLING"
		for p in _targets(wm, w, player.id, gs):
			var c := _chance(wm, w, player.id, p, gs)
			if c > best_chance:
				best_chance = c
				best = other
				best_cb = cbs[0]
	if best != null:
		wm.declare_war(player.id, best.id, best_cb, gs)

func _targets(wm, war, pid, gs) -> Array:
	return wm.attackable_provinces(war, pid, gs)
func _chance(wm, war, pid, p, gs) -> float:
	return wm.win_chance(war, pid, p, gs)
func _attack(wm, war, pid, p, gs, rng) -> void:
	wm.attack_province(war, pid, p, gs, rng)
```

```
(for r in islam western_christianity eastern_christianity zoroastrianism coptic_christianity arabian_paganism slavic_paganism; do godot --headless --path . -s /tmp/s7b-reach.gd -- $r > /tmp/s7b-reach/$r.log 2>&1 & done; wait); grep -h strategia /tmp/s7b-reach/*.log | cut -c1-60
```

  Prototyp dał (partie z 20 ze zdobytą prowincją):

| Gracz | A przed → po | B przed → po | C przed → po |
|---|---|---|---|
| islam | 0 → 0 | 1 → 1 | 20 → 20 |
| Chrześcijaństwo Zachodnie | 7 → 8 | 13 → 13 | 13 → 13 |
| Chrześcijaństwo Wschodnie | 19 → 19 | 20 → 20 | 20 → 20 |
| Zoroastryzm | 18 → 18 | 20 → 20 | 20 → 20 |
| Koptowie | 1 → 1 | 1 → 1 | 20 → 20 |
| Religie Arabskie | 1 → 2 | 3 → 3 | 5 → 5 |
| Słowianie | 0 → 0 | 1 → 1 | 1 → 1 |

- [ ] **Step 3: spec i `CLAUDE.md`.** Nałóż blok niżej, a potem:
  - w nagłówku „7b: pomiar po wdrożeniu” zamień `KOMMIT` na skrót ostatniego commita z kodem;
  - popraw liczby, które wyszły inaczej, w obu tabelach, w zdaniach pod nimi i w „Uwagach z etapu 7b do etapu 9”;
  - popraw „7b: rozstrzygnięcia z wdrożenia” zgodnie z decyzjami użytkownika i dopisz odstępstwa od planu.

````diff
diff --git a/CLAUDE.md b/CLAUDE.md
index 108ce6c..ea806c2 100644
--- a/CLAUDE.md
+++ b/CLAUDE.md
@@ -13,7 +13,7 @@ User-facing text, comments, commit messages, and specs are in **Polish**. Code i
 Test runner (GUT — Godot Unit Testing addon at `addons/gut/`):
 
 ```bash
-# Full suite (currently 1360 tests)
+# Full suite (currently 1426 tests)
 godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
 
 # Single test file (use res:// absolute path — relative names may not be picked up)
@@ -33,13 +33,13 @@ Godot resolves `class_name` declarations via `.godot/global_script_class_cache.c
 
 ### Single source of truth: GameState autoload
 
-`scripts/engine/GameState.gd` is registered as an autoload in `project.godot` (`GameState`). Holds all mutable game data: `current_turn`, `player_religion_id`, `province_graph`, religions dict, `active_wars`, `relations`, `active_coalitions`, `missionary_missions`, `pending_defeat_events`, `pending_peace_offers`. The UI **only reads** GameState; mutations go through manager classes.
+`scripts/engine/GameState.gd` is registered as an autoload in `project.godot` (`GameState`). Holds all mutable game data: `current_turn`, `player_religion_id`, `province_graph`, religions dict, `active_wars`, `relations`, `active_coalitions`, `missionary_missions`, `pending_defeat_events`, `pending_peace_offers`, `pending_support_calls`, `pending_coalition_invites`. The UI **only reads** GameState; mutations go through manager classes.
 
 ### Stateless Manager pattern
 
-The engine layer is split into **data classes** (resources/data containers — `Religion`, `Province`, `Faction`, `War`, `RelationState`, `Coalition`, `MissionaryMission`, `Idea`, `DefeatEvent`, `PeaceOffer`, `PreacherMission`, `ProvinceGraph`) and **stateless Manager classes** (`TurnManager`, `WarManager`, `DiplomacyManager`, `DoctrineManager`, `SchismManager`, `VictoryManager`, `PreacherManager`, `ProposalManager`). Managers extend `RefCounted`, hold no state, and are instantiated per call (`var wm := WarManager.new()`). They take `state: Node` (GameState) as their first parameter and mutate it.
+The engine layer is split into **data classes** (resources/data containers — `Religion`, `Province`, `Faction`, `War`, `RelationState`, `Coalition`, `MissionaryMission`, `Idea`, `DefeatEvent`, `PeaceOffer`, `PreacherMission`, `ProvinceGraph`) and **stateless Manager classes** (`TurnManager`, `WarManager`, `DiplomacyManager`, `DoctrineManager`, `SchismManager`, `VictoryManager`, `PreacherManager`, `ProposalManager`, `SupportManager`, `CoalitionManager`). Managers extend `RefCounted`, hold no state, and are instantiated per call (`var wm := WarManager.new()`). They take `state: Node` (GameState) as their first parameter and mutate it.
 
-- **`TurnManager.process_turn(state)`** — orchestrates the end-of-turn pipeline in fixed order: clear `pending_peace_offers`, `pending_condemnations`, `pending_proposals` and `turn_events` (świeże zdarzenia z `PLAYER_TURN_KINDS` zostają) → idea expiry → passive pressure → holy site prestige → faction tensions → NPC faction responses → schisms → preachers (missions, pressure decay, NPC defence, conversion) → NPC scholar dispatch → NPC preacher dispatch → scholar missions → believer exodus → war weariness decay → peace prestige → active wars → NPC defeat resolution → NPC strikes (attacker, then defender) → NPC peace offers → NPC war declarations → NPC interdicts → NPC diplomacy → missionaries → diplomacy → resources → vassal revolts → `state.advance_turn()` → VictoryManager.check. Loaders (`ReligionLoader`, `ProvinceLoader`) parse JSON fixtures from `data/` (e.g. `provinces_historical.json` — 19 provinces with hand-authored `position{x,y}` for map rendering).
+- **`TurnManager.process_turn(state)`** — orchestrates the end-of-turn pipeline in fixed order: clear `pending_peace_offers`, `pending_condemnations`, `pending_proposals`, `pending_coalition_invites`, refuse unanswered `pending_support_calls`, clear `turn_events` (świeże zdarzenia z `PLAYER_TURN_KINDS` zostają) → idea expiry → passive pressure → holy site prestige → faction tensions → NPC faction responses → schisms → preachers (missions, pressure decay, NPC defence, conversion) → NPC scholar dispatch → NPC preacher dispatch → scholar missions → believer exodus → war weariness decay → peace prestige → active wars → NPC defeat resolution → NPC strikes (attacker, then defender) → NPC peace offers → NPC war declarations → NPC interdicts → NPC coalitions → NPC diplomacy → missionaries → diplomacy → resources → vassal revolts → `state.advance_turn()` → VictoryManager.check. Loaders (`ReligionLoader`, `ProvinceLoader`) parse JSON fixtures from `data/` (e.g. `provinces_historical.json` — 19 provinces with hand-authored `position{x,y}` for map rendering).
 - **Engine constants are tunable knobs** in each manager (`DiplomacyManager.ALLIANCE_PRESTIGE_COST`, `MISSIONARIES_EXCLUSIVITY_BLOCK`, etc.). Tests and UI **reference these constants directly** rather than hardcoding values — when thresholds shift, the dependent code stays correct.
 
 ### UI architecture
@@ -66,4 +66,4 @@ The engine layer is split into **data classes** (resources/data containers — `
 
 When implementing a new feature, the workflow is: spec → plan → per-task TDD via subagents. Don't shortcut by writing implementation before tests, and don't pollute commits with multiple tasks.
 
-Spec 23: etap jest ukończony dopiero, gdy mechaniki da się użyć z UI w prawdziwej grze. Napięcie frakcji liczone względem `baseline_axes`; w grze 7 religii z prowincjami. Edykt ±5 i sobór ±10 z zakładki Wiara, jedna akcja na turę; w każdej z 7 religii startowych każdy kierunek zmiany ma przeciwną frakcję. Wojna gracza (etap 3): bramki `WarManager.declare_block_reason` / `attack_block_reason` / `peace_block_reason` są wspólne dla UI, gracza i NPC; jedna wojna na parę religii; pokój traktatowy wymaga zgody (`propose_peace`), wyjątkiem jest klęska przy zmęczeniu 90; propozycje NPC do gracza czekają w `GameState.pending_peace_offers` na odpowiedź w okienku. Sojusz, wasalstwo, wspólna koalicja i wyczerpanie którejkolwiek strony wykluczają wypowiedzenie wojny. Etap 3b: `holy_land` i `zoroastrianism_renaissance` wymagają 20 kolejnych tur; liczniki Cytadeli Pustelniczej i Ziemi Świętych Gajów rosną dopiero z flagą `Religion.homeland_secured` (wygrana wojna albo zdobyta prowincja). Etap 3c: postęp zwycięstw w nagłówku pochodzi z `VictoryManager.victory_progress_list` (tabela `VICTORY_COUNTERS`). Wpis z warunkiem teraz niespełnionym zostaje na liście (`condition_met = false`), za wpisami ze spełnionym. Nowy licznik trzeba dopisać: do tej tabeli (ze stałą progu), do wartości domyślnych `victory_progress` w `update_counters`, do `_condition_met`, `victory_rule`, ewaluatora (`evaluate_universal_victory` / `evaluate_unique_victory`) i `GameOverDialog.REASON_LABELS`. Etap 4: `DoctrineManager.generate_idea(odbiorca, źródło)` przesuwa odbiorcę w stronę źródła i służy też za prognozę w UI; w słowniku misji uczonych `from_religion_id` to wysyłający, czyli odbiorca. Bramka `scholar_block_reason` jest wspólna dla gracza i NPC; idee uczonych i misjonarzy dostarcza `TurnManager._deliver_idea`, a gracz rozstrzyga je przez `decide_idea`. Etap 5a: `PreacherManager` trzyma reguły kaznodziejów, nawrócenia i obrony, wspólne dla gracza i NPC (`block_reason`, `react_block_reason`). Rozliczenie idzie po schizmach, żeby prognoza `will_split_next_turn` była prawdziwa. Właściciela prowincji w trakcie gry zmienia tylko `Province.change_owner`. Relacje startowe wczytuje `RelationLoader` ze `StartMenu`; `GameState.initialize` ich nie tworzy. Przez `TurnManager.NPC_GRACE_TURNS` tur NPC nie zaczynają wojen, kaznodziejów ani interdyktów; religia zaatakowana przez gracza (wojna, kaznodzieje, interdykt; `GameState.provoked_by_player`) może, ale tylko przeciw niemu. NPC broni zagrożonej prowincji z szansą `AIManager.AI_REACT_CHANCE` na turę. Nowe zdarzenie w podsumowaniu tury: `GameState.record_event` plus tekst w `TurnSummary`. Etap 5b: `DiplomacyManager` trzyma interdykt i dołączanie do potępienia (`interdict_block_reason`, `can_join_condemnation`), `break_alliance`, `renounce_suzerainty` i `release_vassal`; powód i szansę NPC ustala `AIManager.choose_interdict_target` / `should_interdict`. Propozycja dołączenia dla gracza czeka w `GameState.pending_condemnations` do najbliższego End Turn, w tym samym okienku co pokój. `interdict_grievance_until` i `condemned_until` to granice wyłączne: ostatnia tura to wartość minus 1. Rewanż trwa 10 pełnych tur po turze interdyktu. NPC nie potępia sojusznika, patrona ani wasala (`has_bond`) ani religii, z którą prowadzi wojnę. Tę samą religię ten sam autor, także gracz, potępia raz na `INTERDICT_REPEAT_TURNS` tur. Rewanż w zakładce Świat bierze powód blokady z `WarManager.declare_block_reason`, a teksty z `ProvinceActions.DECLARE_BLOCK_TEXTS`. Etap 6a: każda akcja dyplomatyczna ma w `DiplomacyManager` jedną bramkę `*_block_reason` (`alliance`, `council`, `missionaries`, `suzerainty`, `vassal_council`, `interdict`), wspólną dla gracza, NPC i UI; kody z przedrostkiem `npc_` to odmowa NPC i pojawiają się tylko, gdy o tej stronie nie decyduje gracz (`WarManager.player_decides`). Teksty powodów są w `DiplomacyTexts`; nowy kod wymaga tam tekstu. Otwarty wybór soboru w `ActionPanel` zależy od widoczności, nie od `_pending_action` (to pole ma tylko okno potwierdzenia). Koszt sojuszu, soboru i misjonarzy liczy `action_cost` (Hierarchia ×0,8, brak kontaktu ×1,5; `has_contact`). Sobór przesuwa obie strony o `council_shift`, para raz na `COUNCIL_REPEAT_TURNS` tur (`RelationState.council_turn`). Religii, która przegrała, nikt nie wypowie wojny (`target_defeated`) ani nie zaproponuje dyplomacji; wyjść z istniejącej więzi można. Prestiż za wojnę i `record_war_result` liczy wyłącznie `WarManager._end_war`; nowa droga zakończenia wojny musi przez nie przejść. Premia za pokój wynika z `RelationState.war_ended_turn` i `Religion.birth_turn` (`peace_turns`). `record_event` ma pola `amount` i `turn`; zdarzenia `war_prestige` z tury gracza przechodzą przez czyszczenie na początku `process_turn`, a od etapu 6b wszystkie rodzaje z `TurnManager.PLAYER_TURN_KINDS`. Etap 6b: `TurnManager._npc_diplomacy` działa od pierwszej tury. NPC najpierw wychodzi ze szkodliwych więzi (`AIManager.should_renounce_suzerainty`, `hostile_allies`), potem z szansą `AI_DIPLOMACY_CHANCE` wykonuje jedną akcję z `AIManager.choose_diplomatic_action` (patronat → sojusz → sobór → misjonarze). `AIManager` tylko wybiera; zakaz sprawdza bramka `*_block_reason`. Bramki zakładają relację pary, więc przegląd partnerów pyta najpierw `DiplomacyManager.find_relation`. W turze rozstania w patronacie albo zerwania sojuszu para nie jest dla siebie partnerem (`diplomatic_partners`; `RelationState.vassalage_ended_turn`, `alliance_ended_turn`), a `choose_patron` pomija też religię, z którą napięcie wynosi co najmniej `AI_DIPLOMACY_TENSION`. `VictoryManager._turns_to_defeat` liczy porażkę przez wasalstwo tylko graczowi. Oś soboru NPC wybiera `choose_council_axis`, nigdy wbrew frakcjom zwołującego. Umowy wymagające zgody idą przez `ProposalManager.submit`: między NPC od razu, do gracza przez `GameState.pending_proposals` i okienko. Do gracza trafia najwyżej jedna propozycja na `INTERVAL_TURNS` tur, licząc wszystkie NPC razem; religia, której odmówił, czeka 2 × `INTERVAL_TURNS` tur od swojej propozycji; między NPC limitu nie ma. Wygaśnięcie to nie odmowa. Nowe pole `GameState` musi czyścić `reset()`. `process_turn` na początku opróżnia tylko propozycje ważne do End Turn (`pending_peace_offers`, `pending_condemnations`, `pending_proposals`), nigdy terminów (`next_proposal_turn`, `proposal_refused_until`); `pending_ideas` wygasają według `expires_turn`, a `pending_defeat_events` czekają na rozstrzygnięcie. Każdy koniec patronatu musi przejść przez `DiplomacyManager.end_vassalage` (przerwa `VASSALAGE_REPEAT_TURNS` tur dla pary). Religia z patronem nie przyjmuje wasali. Limit misjonarzy liczy wymiany według `MissionaryMission.initiator_id`. Wasali do zwycięstwa liczy `VictoryManager._vassal_count` (bez pokonanych). Nowe zdarzenie w podsumowaniu wymaga tekstu w `TurnSummary._text_from_player` i `_text_to_player`; jeśli powstaje w turze gracza, także wpisu w `PLAYER_TURN_KINDS` (inaczej zniknie przy czyszczeniu); jeśli ma być widoczne między NPC, wpisu w `WORLD_KINDS` i tekstu w `_world_text`. Test z całymi turami, który bada więzi albo zaufanie, wyłącza inicjatywę NPC przez `set_ai_override` (wzór: `NoDiplomacyAI` w `test_diplomacy_manager.gd`). Etap 7a: w wojnie uderzają obie strony przez jedną bramkę `WarManager.attack_block_reason(war, striker_id, province_id, state)`; `War.last_strike_turn` i `resting_until` są osobne dla każdej strony, a stanu `OCCUPYING` nie ma. Zdobycze napastnika są w `contested_provinces`, obrońcy w `counter_provinces`; czytaj je przez `provinces_occupied_by` i `occupier_id`, bo surowe listy mogą być nieaktualne. Okupuje najwyżej jedna strona: wynika to z powodu `own_land_first` i z `drop_lost_occupations` przed każdym uderzeniem, więc nowa droga zajęcia prowincji musi przejść przez `attack_province`. O pokoju, nagrodzie i `homeland_secured` decyduje to, kto okupuje albo anektował (`taker_id`), nie `attacker_id` (bez aneksji nadal liczą się role); w `_npc_offer_peace` okupant proponuje pierwszy. `battles_won` i `battles_lost` to bitwy wygrane przez napastnika i przez obrońcę, bez względu na to, kto uderzał. W zdarzeniach `occupied`, `recaptured` i `annexed` `from_id` traci, a `to_id` zyskuje. Test z całymi turami, który nie bada bitew, wyłącza je przez `should_attack_in_war` w podstawionym `AIManager`. Test podwójnego kliknięcia używa `tests/ui/input_guard.gd`, a blokadę w UI ustawia się przed sygnałem i ponownie po odświeżeniu.
+Spec 23: etap jest ukończony dopiero, gdy mechaniki da się użyć z UI w prawdziwej grze. Napięcie frakcji liczone względem `baseline_axes`; w grze 7 religii z prowincjami. Edykt ±5 i sobór ±10 z zakładki Wiara, jedna akcja na turę; w każdej z 7 religii startowych każdy kierunek zmiany ma przeciwną frakcję. Wojna gracza (etap 3): bramki `WarManager.declare_block_reason` / `attack_block_reason` / `peace_block_reason` są wspólne dla UI, gracza i NPC; jedna wojna na parę religii; pokój traktatowy wymaga zgody (`propose_peace`), wyjątkiem jest klęska przy zmęczeniu 90; propozycje NPC do gracza czekają w `GameState.pending_peace_offers` na odpowiedź w okienku. Sojusz, wasalstwo, wspólna koalicja i wyczerpanie którejkolwiek strony wykluczają wypowiedzenie wojny. Etap 3b: `holy_land` i `zoroastrianism_renaissance` wymagają 20 kolejnych tur; liczniki Cytadeli Pustelniczej i Ziemi Świętych Gajów rosną dopiero z flagą `Religion.homeland_secured` (wygrana wojna albo zdobyta prowincja). Etap 3c: postęp zwycięstw w nagłówku pochodzi z `VictoryManager.victory_progress_list` (tabela `VICTORY_COUNTERS`). Wpis z warunkiem teraz niespełnionym zostaje na liście (`condition_met = false`), za wpisami ze spełnionym. Nowy licznik trzeba dopisać: do tej tabeli (ze stałą progu), do wartości domyślnych `victory_progress` w `update_counters`, do `_condition_met`, `victory_rule`, ewaluatora (`evaluate_universal_victory` / `evaluate_unique_victory`) i `GameOverDialog.REASON_LABELS`. Etap 4: `DoctrineManager.generate_idea(odbiorca, źródło)` przesuwa odbiorcę w stronę źródła i służy też za prognozę w UI; w słowniku misji uczonych `from_religion_id` to wysyłający, czyli odbiorca. Bramka `scholar_block_reason` jest wspólna dla gracza i NPC; idee uczonych i misjonarzy dostarcza `TurnManager._deliver_idea`, a gracz rozstrzyga je przez `decide_idea`. Etap 5a: `PreacherManager` trzyma reguły kaznodziejów, nawrócenia i obrony, wspólne dla gracza i NPC (`block_reason`, `react_block_reason`). Rozliczenie idzie po schizmach, żeby prognoza `will_split_next_turn` była prawdziwa. Właściciela prowincji w trakcie gry zmienia tylko `Province.change_owner`. Relacje startowe wczytuje `RelationLoader` ze `StartMenu`; `GameState.initialize` ich nie tworzy. Przez `TurnManager.NPC_GRACE_TURNS` tur NPC nie zaczynają wojen, kaznodziejów ani interdyktów; religia zaatakowana przez gracza (wojna, kaznodzieje, interdykt; `GameState.provoked_by_player`) może, ale tylko przeciw niemu. NPC broni zagrożonej prowincji z szansą `AIManager.AI_REACT_CHANCE` na turę. Nowe zdarzenie w podsumowaniu tury: `GameState.record_event` plus tekst w `TurnSummary`. Etap 5b: `DiplomacyManager` trzyma interdykt i dołączanie do potępienia (`interdict_block_reason`, `can_join_condemnation`), `break_alliance`, `renounce_suzerainty` i `release_vassal`; powód i szansę NPC ustala `AIManager.choose_interdict_target` / `should_interdict`. Propozycja dołączenia dla gracza czeka w `GameState.pending_condemnations` do najbliższego End Turn, w tym samym okienku co pokój. `interdict_grievance_until` i `condemned_until` to granice wyłączne: ostatnia tura to wartość minus 1. Rewanż trwa 10 pełnych tur po turze interdyktu. NPC nie potępia sojusznika, patrona ani wasala (`has_bond`) ani religii, z którą prowadzi wojnę. Tę samą religię ten sam autor, także gracz, potępia raz na `INTERDICT_REPEAT_TURNS` tur. Rewanż w zakładce Świat bierze powód blokady z `WarManager.declare_block_reason`, a teksty z `ProvinceActions.DECLARE_BLOCK_TEXTS`. Etap 6a: każda akcja dyplomatyczna ma w `DiplomacyManager` jedną bramkę `*_block_reason` (`alliance`, `council`, `missionaries`, `suzerainty`, `vassal_council`, `interdict`), wspólną dla gracza, NPC i UI; kody z przedrostkiem `npc_` to odmowa NPC i pojawiają się tylko, gdy o tej stronie nie decyduje gracz (`WarManager.player_decides`). Teksty powodów są w `DiplomacyTexts`; nowy kod wymaga tam tekstu. Otwarty wybór soboru w `ActionPanel` zależy od widoczności, nie od `_pending_action` (to pole ma tylko okno potwierdzenia). Koszt sojuszu, soboru i misjonarzy liczy `action_cost` (Hierarchia ×0,8, brak kontaktu ×1,5; `has_contact`). Sobór przesuwa obie strony o `council_shift`, para raz na `COUNCIL_REPEAT_TURNS` tur (`RelationState.council_turn`). Religii, która przegrała, nikt nie wypowie wojny (`target_defeated`) ani nie zaproponuje dyplomacji; wyjść z istniejącej więzi można. Prestiż za wojnę i `record_war_result` liczy wyłącznie `WarManager._end_war`; nowa droga zakończenia wojny musi przez nie przejść. Premia za pokój wynika z `RelationState.war_ended_turn` i `Religion.birth_turn` (`peace_turns`). `record_event` ma pola `amount` i `turn`; zdarzenia `war_prestige` z tury gracza przechodzą przez czyszczenie na początku `process_turn`, a od etapu 6b wszystkie rodzaje z `TurnManager.PLAYER_TURN_KINDS`. Etap 6b: `TurnManager._npc_diplomacy` działa od pierwszej tury. NPC najpierw wychodzi ze szkodliwych więzi (`AIManager.should_renounce_suzerainty`, `hostile_allies`), potem z szansą `AI_DIPLOMACY_CHANCE` wykonuje jedną akcję z `AIManager.choose_diplomatic_action` (patronat → sojusz → sobór → misjonarze). `AIManager` tylko wybiera; zakaz sprawdza bramka `*_block_reason`. Bramki zakładają relację pary, więc przegląd partnerów pyta najpierw `DiplomacyManager.find_relation`. W turze rozstania w patronacie albo zerwania sojuszu para nie jest dla siebie partnerem (`diplomatic_partners`; `RelationState.vassalage_ended_turn`, `alliance_ended_turn`), a `choose_patron` pomija też religię, z którą napięcie wynosi co najmniej `AI_DIPLOMACY_TENSION`. `VictoryManager._turns_to_defeat` liczy porażkę przez wasalstwo tylko graczowi. Oś soboru NPC wybiera `choose_council_axis`, nigdy wbrew frakcjom zwołującego. Umowy wymagające zgody idą przez `ProposalManager.submit`: między NPC od razu, do gracza przez `GameState.pending_proposals` i okienko. Do gracza trafia najwyżej jedna propozycja na `INTERVAL_TURNS` tur, licząc wszystkie NPC razem; religia, której odmówił, czeka 2 × `INTERVAL_TURNS` tur od swojej propozycji; między NPC limitu nie ma. Wygaśnięcie to nie odmowa. Nowe pole `GameState` musi czyścić `reset()`. `process_turn` na początku opróżnia tylko propozycje ważne do End Turn (`pending_peace_offers`, `pending_condemnations`, `pending_proposals`), nigdy terminów (`next_proposal_turn`, `proposal_refused_until`); `pending_ideas` wygasają według `expires_turn`, a `pending_defeat_events` czekają na rozstrzygnięcie. Każdy koniec patronatu musi przejść przez `DiplomacyManager.end_vassalage` (przerwa `VASSALAGE_REPEAT_TURNS` tur dla pary). Religia z patronem nie przyjmuje wasali. Limit misjonarzy liczy wymiany według `MissionaryMission.initiator_id`. Wasali do zwycięstwa liczy `VictoryManager._vassal_count` (bez pokonanych). Nowe zdarzenie w podsumowaniu wymaga tekstu w `TurnSummary._text_from_player` i `_text_to_player`; jeśli powstaje w turze gracza, także wpisu w `PLAYER_TURN_KINDS` (inaczej zniknie przy czyszczeniu); jeśli ma być widoczne między NPC, wpisu w `WORLD_KINDS` i tekstu w `_world_text`. Test z całymi turami, który bada więzi albo zaufanie, wyłącza inicjatywę NPC przez `set_ai_override` (wzór: `NoDiplomacyAI` w `test_diplomacy_manager.gd`). Etap 7a: w wojnie uderzają obie strony przez jedną bramkę `WarManager.attack_block_reason(war, striker_id, province_id, state)`; `War.last_strike_turn` i `resting_until` są osobne dla każdej strony, a stanu `OCCUPYING` nie ma. Zdobycze napastnika są w `contested_provinces`, obrońcy w `counter_provinces`; czytaj je przez `provinces_occupied_by` i `occupier_id`, bo surowe listy mogą być nieaktualne. Okupuje najwyżej jedna strona: wynika to z powodu `own_land_first` i z `drop_lost_occupations` przed każdym uderzeniem, więc nowa droga zajęcia prowincji musi przejść przez `attack_province`. O pokoju, nagrodzie i `homeland_secured` decyduje to, kto okupuje albo anektował (`taker_id`), nie `attacker_id` (bez aneksji nadal liczą się role); w `_npc_offer_peace` okupant proponuje pierwszy. `battles_won` i `battles_lost` to bitwy wygrane przez napastnika i przez obrońcę, bez względu na to, kto uderzał. W zdarzeniach `occupied`, `recaptured` i `annexed` `from_id` traci, a `to_id` zyskuje. Test z całymi turami, który nie bada bitew, wyłącza je przez `should_attack_in_war` w podstawionym `AIManager`. Test podwójnego kliknięcia używa `tests/ui/input_guard.gd`, a blokadę w UI ustawia się przed sygnałem i ponownie po odświeżeniu. Etap 7b: szansę bitwy liczy tylko `WarManager.win_chance`, razem ze wsparciem (`SupportManager.support_strength`); nie licz jej z samego `compute_army_strength`. Kto komu pomaga, zapisuje `War` (`ally_supporters` zawsze po stronie obrońcy, `coalition_supporters` członek → strona); czytaj przez `SupportManager.supporters`. Sojusznik pomaga tylko na własnej ziemi obrońcy, koalicja wszędzie. Każda nowa droga wypowiedzenia wojny musi przejść przez `declare_war` (wzywa sojuszników i koalicję), zakończenia przez `_end_war`, zerwania sojuszu przez `break_alliance`, a wyjścia z koalicji przez `CoalitionManager.leave` albo `on_defeat`; tam kończy się wsparcie i znikają wezwania. Wspierający nie jest stroną wojny (`War.has_side`), dostaje +1 zmęczenia na turę za każdą wspieraną wojnę zamiast odpoczywać i odpada przy `SupportManager.WEARINESS_LIMIT` (60; to nie `is_exhausted`, czyli 81). `SupportManager.forecast` tworzy tymczasową `War` do oceny przed wypowiedzeniem: nigdy nie dodawaj jej do `active_wars`. Twórz ją osobno dla każdego casus belli, bo odejmuje jego koszt (`War.unpaid_prestige`, zero w prawdziwej wojnie). Zgody NPC (`accepts_support_call`, `accepts_coalition`) nie mogą losować, bo UI pokazuje je z góry. Koalicja ma jedną bramkę `CoalitionManager.block_reason`; na jeden cel przypada najwyżej jedna koalicja, a cel nigdy nie jest członkiem; nic nie powstaje samo. Powód daje `reason` (wojna zaczepna, `Religion.offensive_annexation_turn` przez `ANNEXATION_MEMORY_TURNS` tur razem z turą aneksji, `condemned_until`). Zmęczony zwołuje tylko przeciw religii, z którą sam walczy (`tired`), a zmęczonego członka w takiej wojnie nikt nie wzywa. Które wojny przestanie wspierać ten, kto odmówi albo wyjdzie, mówi `SupportManager.lost_support`. Po okienku potwierdzenia `ActionPanel` blokuje kliknięcia na `ACTION_GUARD_MSEC`; test, który potem klika dalej, wywołuje `InputGuard.expire`. Kod `opposed` nie pozwala na sojusz ani patronat między religią a wrogiem, przeciw któremu pomaga. `pending_support_calls` bez odpowiedzi przy End Turn to odmowa, `pending_coalition_invites` nie; ważność przed pokazaniem sprawdzają `is_call_valid` i `is_invite_valid`. Religia pokonana zawiera tylko biały pokój i nie bierze ziemi: czytaj `WarManager.claimable_provinces`, nie `provinces_occupied_by`, gdy chodzi o aneksję. Zdarzenie o trzech religiach używa pola `third_id` i potrzebuje też tekstu w `TurnSummary._text_with_player`. Test z całymi turami, w którym NPC ma wypowiedzieć wojnę, musi dać mu szansę co najmniej `AI_WAR_MIN_WIN_CHANCE`.
diff --git a/docs/superpowers/specs/23-playable-core-design.md b/docs/superpowers/specs/23-playable-core-design.md
index c95e007..d948c0f 100644
--- a/docs/superpowers/specs/23-playable-core-design.md
+++ b/docs/superpowers/specs/23-playable-core-design.md
@@ -411,7 +411,7 @@ Zakres: pozycje 1–3 i 20 z listy mechanik poniżej oraz sprzątanie UI. Liczby
 ### Skutki i przyłączanie
 
 - Napięcie +20 i zaufanie teologiczne −25, jak dotąd.
-- Wskaźnik zagrożenia potępionego +15 przez 10 tur.
+- Wskaźnik zagrożenia potępionego +15 przez 10 tur (od etapu 7b wskaźnika nie ma, a potępienie jest powodem do zwołania koalicji).
 - „Dołącz do potępienia”: NPC z napięciem co najmniej 50 z potępionym dołącza sam, chyba że potępiony jest jego sojusznikiem, patronem albo wasalem. Gracz na tych samych warunkach (napięcie co najmniej 50, brak sojuszu, patronatu i wasalstwa z potępionym) dostaje po turze propozycję `Dołącz` / `Nie`.
 - Dołączający zyskuje 5 prestiżu i +10 napięcia z potępionym.
 
@@ -475,7 +475,7 @@ Czego pomiar nie pokazuje: jak często NPC potępiają gracza, który wysyła ka
 
 ### Rozstrzygnięcia z wdrożenia
 
-- **Potępienie samo nie tworzy koalicji:** `evaluate_coalitions` patrzy tylko na religie prowadzące wojnę zaczepną. Potępiony z dwiema takimi wojnami ma wskaźnik 20 + 20 + 15 = 55, więc koalicja może powstać przy dwóch zamiast trzech.
+- **Potępienie samo nie tworzy koalicji** (nieaktualne od etapu 7b)**:** `evaluate_coalitions` patrzy tylko na religie prowadzące wojnę zaczepną. Potępiony z dwiema takimi wojnami ma wskaźnik 20 + 20 + 15 = 55, więc koalicja może powstać przy dwóch zamiast trzech.
 - **Wspólna koalicja nadal blokuje wojnę** po zerwaniu sojuszu i po wyjściu z wasalstwa. Wasal, który dołączył do koalicji za patronem, zostaje w niej po rozstaniu.
 - **Ramka Rewanżu przy wyczerpaniu** podaje termin raz, w zdaniu „Rewanż i tak wygaśnie po turze N”. Przy innych blokadach termin jest na początku. To poprawka po obejrzeniu okna.
 - **Okno potwierdzenia** ma przycisk „Anuluj” zamiast „Cancel”.
@@ -787,7 +787,7 @@ Decyzje użytkownika (przyjęte wszystkie 2026-12-26):
 9. **Podsumowanie tury** z okupacji i odbić pokazuje tylko te, których wróg dokonał przeciw graczowi; wynik własnego uderzenia gracz widzi od razu w panelu mapy.
 10. **Mapa nie oznacza okupowanych prowincji;** mówią o tym panel prowincji, sekcja konfliktów i podsumowanie.
 11. **Bonus casus belli nic nie daje** (dostają go obie strony). Do etapu 9.
-12. **Premię za sojusznika w świętej wojnie** ma tylko ten, kto wypowiedział wojnę. Do 7b.
+12. **Premię za sojusznika w świętej wojnie** ma tylko ten, kto wypowiedział wojnę. Do 7b (tam usunięta).
 13. **Koalicje i wskaźnik zagrożenia** rozróżniają strony według tego, kto wypowiedział wojnę (wskaźnik: zaczepna +20, obronna +5), i nie widzą kontrataków. Wskaźnik usuwa 7b.
 
 Odstępstwa od planu:
@@ -846,6 +846,72 @@ Odstępstwa od planu:
 - Przed wypowiedzeniem wojny widać, kto wesprze każdą ze stron i jak zmienia to szansę. Przy własnych sojusznikach widać, na kogo można liczyć.
 - Podsumowanie tury pokazuje wezwania, odmowy, zwołania i rozpad koalicji, także między NPC.
 
+### 7b: pomiar po wdrożeniu (kod `KOMMIT`, 2026-12-26)
+
+Bez okna, bierny gracz, 7 religii × 10 ziaren, limit 200 tur, bez strojenia. „Przed” to kod sprzed etapu 7b. **Żadna z 70 partii nie kończy się przed turą 40** (najkrótsza: 48, tak samo jak przed).
+
+| | Przed | Po |
+|---|---|---|
+| najwcześniejszy koniec | tura 48 | tura 48 |
+| mediana / najpóźniejszy koniec | 63 / 129 | 58,5 / 131 |
+| Ziemia Świętych Gajów (Słowianie) | 34 | 31 |
+| odrodzenie Zoroastryzmu | 23 | 27 |
+| Ziemia Święta (Bizancjum / Koptowie / Religie Arabskie / Słowianie) | 8 / 2 / 2 / 1 | 4 / 3 / 0 / 0 |
+| dominacja (Bizancjum) / hegemonia prestiżu (Chrześcijaństwo Zachodnie) | 0 / 0 | 2 / 3 |
+| wojny na partię (rozpoczęte / zakończone) | 4,7 / 4,0 | 4,6 / 3,9 |
+| wojny ze wsparciem na partię | 0 | 3,9 |
+| wsparcia na partię (sojusznicy / koalicje) | 0 / 0 | 2,2 / 5,4 |
+| odmowy wsparcia na partię | 0 | 1,1 |
+| wsparcia przerwane zmęczeniem na partię | 0 | 0,6 |
+| koalicje na partię (zwołane / rozpady / wyjścia członków) | 0 / 0 / 0 | 1,6 / 1,2 / 0,3 |
+| wyjścia zwołującego z własnej koalicji w 70 partiach | 0 | 15 |
+| zaproszenia gracza do koalicji w 70 partiach | 0 | 26 |
+| uderzenia napastnika / obrońcy na partię | 16,7 / 16,3 | 11,7 / 16,1 |
+| okupacje przez obrońcę na partię | 4,3 | 2,1 |
+| odbicia na partię (obrońca / napastnik) | 3,4 / 2,6 | 3,9 / 1,4 |
+| aneksje w 70 partiach (napastnik / obrońca) | 47 / 61 | 52 / 29 |
+| klęski z wyczerpania w 70 partiach (napastnik / obrońca) | 29 / 46 | 15 / 13 |
+| sojusze (zawarte / zerwane) na partię | 3,8 / 0 | 4,3 / 0,9 |
+| sobory / patronaty / interdykty na partię | 1,0 / 1,5 / 7,1 | 1,0 / 1,5 / 6,8 |
+| linie „Na świecie” w podsumowaniach na partię | 17 | 30 |
+| średni prestiż NPC na końcu | 324 | 310 |
+
+Bierny gracz nie zawiera sojuszy, więc nikt go nie wzywa. Gdy gracz przyjmuje każdą propozycję (te same 70 partii), dostaje 81 wezwań i 28 zaproszeń, a najkrótsza partia nadal trwa 48 tur.
+
+**Trudność podboju dla gracza** prawie się nie zmieniła (strategie A, B i C opisuje pomiar 7a; 20 ziaren na religię):
+
+| Gracz | A przed → po | B przed → po | C przed → po |
+|---|---|---|---|
+| islam | 0 → 0 | 1 → 1 | 20 → 20 |
+| Chrześcijaństwo Zachodnie | 7 → 8 | 13 → 13 | 13 → 13 |
+| Chrześcijaństwo Wschodnie | 19 → 19 | 20 → 20 | 20 → 20 |
+| Zoroastryzm | 18 → 18 | 20 → 20 | 20 → 20 |
+| Koptowie | 1 → 1 | 1 → 1 | 20 → 20 |
+| Religie Arabskie | 1 → 2 | 3 → 3 | 5 → 5 |
+| Słowianie | 0 → 0 | 1 → 1 | 1 → 1 |
+
+### 7b: rozstrzygnięcia z wdrożenia
+
+Decyzje przyjęte w planie `docs/superpowers/plans/23-playable-core-stage-7b.md`:
+
+1. **Próg 35% dotyczy każdej wojny wypowiadanej przez NPC,** także gdy obrońcy nikt nie wspiera. Szansę liczy się po zapłacie za casus belli, osobno dla każdego powodu; tę samą liczbę widzi gracz.
+2. **„Wyczerpany wojną” przy wezwaniu i zaproszeniu to zmęczenie co najmniej 60,** czyli próg, przy którym wsparcie i tak się kończy. Zmęczony gracz może tylko odmówić, a do koalicji nikt go nie zaprasza.
+3. **Zmęczony (od 60) może zwołać koalicję tylko przeciw religii, z którą sam toczy wojnę** (kod `tired`), bo tylko wtedy koalicja pomaga jemu. Reguła jest wspólna dla gracza i NPC.
+4. **Zmęczony członek koalicji, który odmawia, wychodzi z niej z karą −10 prestiżu.** Wyjątek: kto sam walczy z celem, nie jest wzywany do wojen innych członków, więc nie płaci i zostaje.
+5. **Zmęczenie sumuje się po wspieranych wojnach:** +1 na turę za każdą, także obok +3 za własną. Członek walczący z celem wspiera też wojny innych członków.
+6. **Odmowa kończy więź, z której wynikała pomoc,** więc sojusznik przestaje pomagać także w innych wojnach tego samego sojusznika, a jego pozostałe wezwania znikają. Kto pomaga też w drugiej roli, pomaga dalej. Kto wezwany naraz jako sojusznik i członek koalicji odmówi, ponosi obie kary.
+7. **Premia za sojusznika w świętej wojnie znika.** Sojusz nie pomaga napastnikowi, a obrońcy pomaga zwykłym wsparciem, więc nic nie liczy się podwójnie.
+8. **Koalicja rozpada się po 5 turach bez powodu** także wtedy, gdy jej członek nadal walczy z celem; wsparcie wtedy ustaje. Aneksja jest powodem przez 20 tur, licząc turę aneksji.
+9. **Do istniejącej koalicji nie można dołączyć z własnej inicjatywy.** Dołączają ci, których zaproszono przy zwołaniu. Dołączenie to zgoda na jej trwające wojny.
+10. **Sprzeczne role:** NPC związany z obiema stronami odmawia, a gracz wybiera. Kto wspiera czyjegoś wroga albo należy do koalicji przeciw niemu, nie zawrze z nim sojuszu ani patronatu (kod `opposed`). Nie zaprasza się religii, która walczy z członkiem koalicji, pomaga jego wrogowi (albo on jej wrogowi), należy do koalicji przeciw niemu albo jest z celem w jednej koalicji. Patrona i wasala nikt nie wzywa.
+11. **Siła wsparcia:** 30% (bez kontaktu 15%) siły wspierającego bez premii terenu, razem najwyżej tyle, ile wynosi siła wspieranej strony z jej terenem. Kto wycofał się ze zmęczenia, w tej wojnie nie wraca. Wspierający nie odpoczywa. +10 napięcia z przeciwnikiem jest raz na wojnę, także gdy ktoś wraca do niej w innej roli.
+12. **Brak odpowiedzi na wezwanie do End Turn to odmowa** (zdarza się tylko bez okna gry), a na zaproszenie do koalicji nie. O koalicję przeciw tej samej religii gracz jest pytany najwyżej raz na 10 tur. Gdy zgodzić się może tylko gracz, zwołujący płaci dopiero po jego zgodzie.
+13. **Gracz może skończyć pomoc przed czasem tylko przez zerwanie sojuszu albo wyjście z koalicji,** oba z karą.
+14. **Pokonana religia** odpada ze wsparcia i z koalicji bez kary, nikt jej już nie wspiera, a koalicja przeciw niej rozpada się od razu. Pokonany obrońca nadal dostaje prestiż za obronę, jak przed etapem 7b.
+15. **NPC zwołują koalicje przeciw sobie od pierwszej tury,** a przeciw graczowi po okresie ochronnym. Zwołanie koalicji przez gracza nie jest prowokacją i kosztuje zawsze 20 prestiżu.
+16. **Prognoza NPC zakłada, że gracz-sojusznik pomoże,** jeśli nie jest zmęczony.
+17. **Podsumowanie tury pokazuje między NPC wynik wezwania** (pomoc albo odmowę), bez osobnej linii o samym wezwaniu.
+
 ### Testy i sprawdzenie
 
 Po każdym planie: 70 biernych partii przed i po, z liczbą kontrataków, a w 7b także wsparć i koalicji, bez strojenia. Żadna partia nie może kończyć się przed turą 40. Okno 1280x720 bez błędów.
@@ -856,6 +922,8 @@ Wojny mogą rzadziej kończyć się zdobyczą, więc partie się wydłużą, a S
 
 Wynik 7a: partie się nie wydłużyły, a Słowianie wygrywają nieco rzadziej (35 z 70 zamiast 40).
 
+Wynik 7b: partie są nieco krótsze (mediana 58,5 zamiast 63), a Słowianie wygrywają nieco rzadziej (31 z 70 zamiast 35).
+
 ### Poza zakresem
 
 Cechy religii (etap 8), zapowiedzi i strojenie (etap 9).
@@ -904,6 +972,14 @@ Uwagi z etapu 7a do etapu 9:
 - **NPC ponawia graczowi propozycję pokoju co 5 tur, osobno w każdej wojnie:** w 37 partiach z końcowej recenzji gracz odrzucił 93 (83 żądania ziem, 10 białych pokojów).
 - **Kilka klęsk naraz** otwiera po kolei osobne okienko na każdą wojnę.
 
+Uwagi z etapu 7b do etapu 9:
+
+- **NPC atakują rzadziej:** z progiem 35% jest 11,7 uderzenia napastnika na partię, a w tym samym kodzie bez progu 15,4 (przed 7b 16,7).
+- **Krótkie koalicje:** średnio 1,6 na partię, z czego 1,2 się rozpada. Koalicja przeciw religii, która zakończyła wojnę bez aneksji, żyje tylko 5 tur.
+- **Zwołujący wychodzi z własnej koalicji** 15 razy w 70 partiach. W 13 z nich zmęczył się dopiero po zwołaniu, w 2 zwołał ją zmęczony, a jego wojna z celem skończyła się przed wezwaniem do cudzej. Nigdy nie dzieje się to wcześniej niż 3 tury po zwołaniu.
+- **NPC zrywają teraz sojusze** (0,9 na partię, przedtem 0), najwyżej 10 w jednej partii. Większość to odmowy pomocy.
+- **Podsumowanie tury jest dłuższe:** 30 linii o świecie na partię zamiast 17.
+
 ## Lista mechanik do decyzji (przegląd speców 01–23, 2026-12-25)
 
 Mechaniki zaprojektowane, których nie da się użyć w grze. Braki sprawdził niezależnie Codex (tylko odczyt, analiza statyczna). Wielkość: M, Ś, D. Kolumna „Decyzja”: `przed strojeniem` albo `wypada`; pusta = nierozstrzygnięta.
@@ -913,7 +989,7 @@ Mechaniki zaprojektowane, których nie da się użyć w grze. Braki sprawdził n
 | 1 | Interdykty NPC i Rewanż gracza (03, 5b) | interdykt rzuca tylko gracz; gracz nie ma jak dostać urazy (załatwione w etapie 5b) | Ś | przed strojeniem | przed strojeniem |
 | 2 | Zerwanie sojuszu (03) | brak; sojusz wyklucza wojnę na zawsze (załatwione w etapie 5b) | M | przed strojeniem | przed strojeniem |
 | 3 | Dobrowolne wyjście z wasalstwa i zwolnienie wasala (04, 07) | tylko automatyczny bunt (załatwione w etapie 5b) | M | przed strojeniem | przed strojeniem |
-| 4 | Sojusz i koalicja, które bronią (02, 03) | tylko zakaz wojny i bonus w świętej wojnie | D | przed strojeniem | przed strojeniem |
+| 4 | Sojusz i koalicja, które bronią (02, 03) | tylko zakaz wojny i bonus w świętej wojnie (załatwione w etapie 7b) | D | przed strojeniem | przed strojeniem |
 | 5 | Kontratak obrońcy (02, 19, 20) | atakuje tylko strona, która wypowiedziała wojnę (załatwione w etapie 7a) | Ś | przed strojeniem | przed strojeniem |
 | 6 | Unikalne cechy 7 religii (05) | sam tekst na karcie | D | przed strojeniem | przed strojeniem |
 | 7 | Zapowiedzi Kalifatu, Pentarchii, Reformacji, porażek i limitu tur (12, 23) | brak | M | przed strojeniem | przed strojeniem |
@@ -949,7 +1025,7 @@ TDD w GUT. Każdy etap dodaje testy silnika, testy UI dla nowych kontrolek i utr
 
 ## Plany
 
-Osobny plan na etap. Plan dla etapów 1–2: `docs/superpowers/plans/23-playable-core-stage-1-2.md`, dla 2b: `docs/superpowers/plans/23-playable-core-stage-2b.md`, dla 3: `docs/superpowers/plans/23-playable-core-stage-3.md`, dla 3b: `docs/superpowers/plans/23-playable-core-stage-3b.md`, dla 3c: `docs/superpowers/plans/23-playable-core-stage-3c.md`, dla 4: `docs/superpowers/plans/23-playable-core-stage-4.md`, dla 5a: `docs/superpowers/plans/23-playable-core-stage-5a.md`, dla 5b: `docs/superpowers/plans/23-playable-core-stage-5b.md`, dla 6a: `docs/superpowers/plans/23-playable-core-stage-6a.md`, dla 6b: `docs/superpowers/plans/23-playable-core-stage-6b.md`, dla 7a: `docs/superpowers/plans/23-playable-core-stage-7a.md`.
+Osobny plan na etap. Plan dla etapów 1–2: `docs/superpowers/plans/23-playable-core-stage-1-2.md`, dla 2b: `docs/superpowers/plans/23-playable-core-stage-2b.md`, dla 3: `docs/superpowers/plans/23-playable-core-stage-3.md`, dla 3b: `docs/superpowers/plans/23-playable-core-stage-3b.md`, dla 3c: `docs/superpowers/plans/23-playable-core-stage-3c.md`, dla 4: `docs/superpowers/plans/23-playable-core-stage-4.md`, dla 5a: `docs/superpowers/plans/23-playable-core-stage-5a.md`, dla 5b: `docs/superpowers/plans/23-playable-core-stage-5b.md`, dla 6a: `docs/superpowers/plans/23-playable-core-stage-6a.md`, dla 6b: `docs/superpowers/plans/23-playable-core-stage-6b.md`, dla 7a: `docs/superpowers/plans/23-playable-core-stage-7a.md`, dla 7b: `docs/superpowers/plans/23-playable-core-stage-7b.md`.
 
 ## Uwagi z wdrożenia etapów 1–2 (do planów kolejnych etapów)
 
````

- [ ] **Step 4:** `TEST` — PASS, 94 / 1426. `git add CLAUDE.md docs/superpowers/specs/23-playable-core-design.md`, commit `docs: etap 7b w specu i CLAUDE.md (spec 23)`.
- [ ] **Step 5:** Zgłoś użytkownikowi ścieżki zrzutów, liczbę testów, wyniki pomiaru, odstępstwa od planu i otwarte punkty z „Decyzje użytkownika”.
