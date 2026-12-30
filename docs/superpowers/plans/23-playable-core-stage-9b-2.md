# Etap 9b-2: własne zwycięstwa i zgrubne strojenie

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development. Plan jest lżejszy (decyzja z 2026-12-29): cel, zasady i testy zamiast całego kodu.

**Cel:** każda religia ma własne zwycięstwo oparte na ziemi, utrzymywane przez 10 tur, a bierna partia trwa około 100 tur bez jednego stałego zwycięzcy.

**Zasady:** spec 23, sekcja „Etap 9b”, części „9b-2: własne zwycięstwa” i „9b-2: zgrubne strojenie” (tabela warunków). Liczby tylko jako stałe w `VictoryManager`, testy i UI liczą ze stałych.

**Prototyp:** `/tmp/s9b-proto7` (nowy start islamu; liczby wyjściowe w kodzie, docelowe przez zmienne `P_SLAV=11 P_ZORO=8 P_ISLAM=4 P_ARAB=0 P_ARABA=0`). To wzór, nie źródło do skopiowania; może zniknąć po restarcie.

**Przed pracą przeczytaj:** `scripts/engine/CLAUDE.md` (etapy 3b, 3c, 6b), a do zadania 2 także `scripts/ui/CLAUDE.md`.

Każde zadanie: najpierw testy, które nie przechodzą, potem kod, cały zestaw i osobny commit po polsku. Test starej liczby popraw, żeby liczył ze stałych. Nie osłabiaj testu, który sprawdza coś innego niż zmienioną zasadę; usunięte testy wymień w raporcie z powodem.

---

### Zadanie 1: warunki zwycięstw w silniku

**Pliki:** `scripts/engine/VictoryManager.gd`, `scripts/engine/Religion.gd`, `scripts/engine/WarManager.gd`; testy `test_victory_manager_*.gd`, `test_victory_progress.gd`, `test_coptic_citadel.gd`, `test_war_outcome.gd`, `test_counter_peace.gd`, `test_war_prestige.gd`, `test_preachers.gd`.

- [x] Jedna stała 10 tur dla siedmiu własnych zwycięstw. Hinduizm (50 tur) i religie spoza gry bez zmian.
- [x] Islam, Zachód i Bizancjum dostają liczniki: wpis w `VICTORY_COUNTERS`, wartość domyślna w `update_counters`, `_condition_met`, ewaluator.
- [x] Wspólna funkcja „ziemie do własnego zwycięstwa”: własne prowincje i prowincje bezpośrednich, niepokonanych wasali. Religia z patronem nie spełnia warunku.
- [x] Liczby razem z wymaganymi prowincjami: islam 4, Zachód 5 (i prestiż 600), Bizancjum pięć wymienionych, Zoroastryzm 8, Koptowie 5, Słowianie 11.
- [x] Religie Arabskie: progi osi i frakcje bez zmian, tylko 10 tur zamiast 15. Mekka może należeć do wasala, a własny patron blokuje licznik jak u innych.
- [x] „Święte miejsca”: stała 3 cudzych miejsc, nadal 20 tur i tylko własne prowincje.
- [x] Usuń `homeland_secured`, `needs_homeland_secured`, `record_war_result` i stałe liczby wasali. `is_defense_won` zostaje, bo liczy z niego prestiż `WarManager`.

**Testy:**
- dla każdej z siedmiu religii: wygrana po 10. turze, brak po 9., utrata jednej wymaganej prowincji zeruje licznik;
- o jedną prowincję za mało nie wystarcza, a prowincja wasala ją uzupełnia, także gdy jest wymienionym miejscem;
- wasal wasala, wasal pokonany i dawny wasal się nie liczą;
- religia z patronem nie nalicza własnego zwycięstwa, choć ma całą ziemię, a po odejściu od patrona zaczyna od zera;
- Słowianie i Koptowie: wygrana wojna bez nowych prowincji nie wystarcza;
- „święte miejsca”: dwa cudze nie wystarczają, trzy tak, miejsce wasala się nie liczy;
- osie Religii Arabskich, Słowian i Koptów na progu i tuż za nim;
- brak wymaganej prowincji na mapie nie wywraca gry.

### Zadanie 2: opisy dla gracza

**Pliki:** `VictoryManager.victory_rule`, `scripts/ui/ReligionCard.gd`, w razie potrzeby `scripts/ui/AlertBar.gd`; `tests/engine/test_victory_progress.gd`, `tests/ui/test_start_menu.gd`, `tests/ui/test_alert_bar.gd`.

- [x] `victory_rule` podaje nowe warunki ze stałych: wymienione prowincje, „razem co najmniej N prowincji”, osie, prestiż, a dla „świętych miejsc” liczbę cudzych.
- [x] Karta religii przy wyborze: „Utrzymaj to przez 10 kolejnych tur.” oraz zdanie, że ziemie wasali się liczą, a religia z patronem nie wygra własnym zwycięstwem. Znika zdanie o wygranej wojnie.
- [x] Pasek ostrzeżeń pokazuje odliczanie także dla islamu, Zachodu i Bizancjum, gracza i rywala.

**Testy:** dokładne teksty reguł ze stałych; karta każdej z siedmiu religii mieści się w oknie 1280x720; odliczanie w pasku zgadza się z turą prawdziwej wygranej dla nowych liczników.

### Zadanie 3: start islamu w Arabii Północnej

**Pliki:** `data/provinces_historical.json`; testy, które zakładają dawnych właścicieli (`grep -rlE 'mezopotamia|arabia_polnocna' tests`), w razie potrzeby `scripts/ui/map/ReligionMap.gd` (`NAME_AT`).

- [x] Arabia Północna: właściciel islam, presja tylko islamu, 80. Mezopotamia: właściciel Zoroastryzm, presja tylko Zoroastryzmu, 80. Sąsiedztwo, ludność i relacje startowe bez zmian.
- [x] Nazwy islamu, Zoroastryzmu i Religii Arabskich leżą na ich ziemiach na ekranie wyboru i się nie nakładają.
- [x] Sprawdź teksty, które wymieniają prowincje startowe albo sąsiadów tych religii.

**Testy:** startowi właściciele (islam 1, Zoroastryzm 3, Religie Arabskie 2 prowincje); islam graniczy z Mekką i Jerozolimą. Test, który potrzebuje dawnego układu, ustawia go sam; nie zmieniaj tego, co sprawdza.

### Zadanie 4: narzędzie pomiaru i pomiar końcowy

**Pliki:** nowe `tools/balance/measure.gd` i `tools/balance/measure.py`; `CLAUDE.md`, `scripts/engine/CLAUDE.md`, spec 23.

- [x] Uporządkowana wersja `/tmp/s9b-keep/measure3.gd` i `sweep3.py`: tryby bierny, aktywny i dążący do własnego zwycięstwa, 350 partii w kilku procesach naraz, bez zmiennych `P_*`. Potrzebne też w etapie 11.
- [x] Pomiar gotowego kodu w trzech trybach. Cele: mediana biernych 85–115, żadna religia ponad 30% biernych partii, zero błędów skryptu, każda religia wygrywa własnym choć raz jako NPC albo w rękach dążącego gracza.
- [x] Jeśli cel nie wyjdzie, zmieniaj tylko liczby z zadania 1 i zapisz to w specu. Gdy liczby nie wystarczą, zatrzymaj się i zapytaj użytkownika.
- [x] Zaktualizuj reguły w `scripts/engine/CLAUDE.md` (etap 3b, 6b, 7a: koniec `homeland_secured` i zwycięstw liczonych wasalami) i liczbę testów w `CLAUDE.md`.

### Na koniec

Jedna recenzja całości (opus), poprawki, cały zestaw testów. Zrzuty z prawdziwej gry: ekran wyboru z nowym startem islamu, karta religii i pasek z odliczaniem nowego zwycięstwa. Scalenie i wypchnięcie dopiero na słowo użytkownika.
