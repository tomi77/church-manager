# Etap 9d-1: własne ziemie

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development. Plan jest lżejszy (decyzja z 2026-12-29): cel, zasady i testy zamiast całego kodu.

**Cel:** spokojny gracz ma co robić u siebie, pokój jest inwestycją, a bitwy kosztują wiernych.

**Zasady:** spec 23, sekcja „Etap 9d-1: własne ziemie”. Liczby tylko jako stałe w nowym `LandManager`, testy i UI liczą ze stałych.

**Prototyp:** `/tmp/s9d-proto` (`scripts/engine/LandManager.gd` i jego wywołania), docelowe zmienne `P_WRES=600 P_INC=1`. To wzór, nie kod do skopiowania; może zniknąć po restarcie.

**Przed pracą przeczytaj:** `scripts/engine/CLAUDE.md` (etapy 7b, 8b, 9b-2), do zadań 3 i 4 także `scripts/ui/CLAUDE.md` i `scripts/ui/map/CLAUDE.md`.

Każde zadanie: najpierw testy, które nie przechodzą, potem kod, cały zestaw i osobny commit po polsku. Nie osłabiaj testu, który sprawdza coś innego niż zmienioną zasadę; zmienione i usunięte testy wymień w raporcie z powodem.

---

### Zadanie 1: wierni w silniku

**Pliki:** nowy `scripts/engine/LandManager.gd` (bezstanowy, `RefCounted`), `Province.gd`, `ProvinceLoader.gd`, `TurnManager.gd`, `WarManager.gd`; nowy `tests/engine/test_land_growth.gd` i `test_battle_losses.gd`.

- [ ] `Province.base_population` ustawia `ProvinceLoader` z danych startowych. Prowincja bez tej wartości nie rośnie.
- [ ] Wzrost po odpływie wiernych w `process_turn`: 1%, co najmniej 2, do limitu 150%. Prowincja powyżej limitu nie traci nadwyżki. Bez wzrostu, gdy właściciel jest stroną wojny albo w niej pomaga.
- [ ] Straty po każdej bitwie w `WarManager.attack_province`, wspólnie dla gracza i NPC, według tabeli ze specu. Kto pomagał, mówi `SupportManager.helpers`, a ile, `SupportManager.share`; oba trzeba odczytać przed zmianą stanu bitwy.
- [ ] Skąd giną: właściciel prowincji w niej samej, druga strona w sąsiedniej własnej prowincji z największą liczbą wiernych (gdy takiej nie ma, w dowolnej własnej z największą), pomagający w swojej z największą. Dotyczy też odbijania własnej ziemi.
- [ ] Zdarzenie ze stratami religii w bitwie (`record_event`) do podsumowania tury.
- [ ] Zaufanie za wspólną wojnę w rozliczeniu dyplomacji: 2 na turę, raz na parę niezależnie od liczby wspólnych wrogów, do progu sojuszu `ALLIANCE_TRUST_THRESHOLD`; nie obniża wyższego.

**Testy:** wzrost, minimum, limit i jego brak przekroczenia; brak wzrostu strony i pomagającego, powrót po pokoju; wypędzona prowincja (0 wiernych) odrasta; straty każdej roli z tabeli po wygranej i przegranej, także napastnika bez sąsiedniej prowincji; sojusznik traci tylko na ziemi obrońcy, koalicja wszędzie; pomagający z daleka traci połowę; odbicie własnej ziemi; prognoza szans niczego nie zabija; zaufanie stron i pomagających, brak przy wojnie między nimi, zatrzymanie na progu.

### Zadanie 2: świątynie w silniku

**Pliki:** `LandManager.gd`, `Province.gd`, `TurnManager.gd`, `AIManager.gd`, `VictoryManager.gd`; nowy `tests/engine/test_temples.gd`.

- [ ] Jedna bramka `temple_block_reason(state, religion, province_id)` dla gracza, NPC i UI: cudza prowincja, już jest, trwa inna budowa, prestiż, koniec gry albo religia pokonana. W czasie wojny gracz budować może, NPC nie.
- [ ] Koszt 60 i 20 więcej za każdą stojącą świątynię; budowa 5 tur (granica wyłączna jak `action_ready_turn`); zdarzenie po ukończeniu.
- [ ] Skutki: wzrost 2%, limit 200%, 1 prestiżu na turę dla niepokonanej religii.
- [ ] `Province.change_owner` usuwa świątynię i budowę bez zwrotu. Zdarzenie dla gracza, który ją stracił.
- [ ] Hegemonia prestiżu porównuje prestiż powiększony o koszt stojących i budowanych świątyń, po obu stronach porównania, także w opisie i odliczaniu. Siła armii i warunek Zachodu bez zmian.
- [ ] NPC według specu: decyzja w `AIManager` na jego `rng`, żeby testy mogły ją wyłączyć.

**Testy:** każdy powód blokady; koszt rosnący i malejący po stracie świątyni; ukończenie w dobrej turze; utrata przy aneksji, nawróceniu, buncie i schizmie; hegemonia nie rusza tylko dlatego, że inni budują; NPC nie buduje w wojnie, bez zapasu ani przy rzucie powyżej szansy, a Zachód poniżej 600 prestiżu po zapłacie.

### Zadanie 3: wierni i świątynia w interfejsie

**Pliki:** `ProvinceDetailHeader`, `ProvinceActions` (albo własna mała sekcja obok niej), `ProvinceNode`, `Header`, `TurnSummary`, `WarDecisionDialog`, `UIConstants`; testy w `tests/ui/`.

- [ ] Okno prowincji: „Wierni: 230 z 330, +2 na turę”; gdy wzrostu nie ma, powód (wojna, pomoc w wojnie, pełno). Dla cudzych prowincji to samo.
- [ ] Własna prowincja: przycisk budowy z nazwą zależną od religii, kosztem i skutkiem, powodem blokady oraz „Budowa: jeszcze N tur”. Nazwy: Chrześcijaństwo i Koptowie „kościół”, islam „meczet”, Zoroastryzm „świątynia ognia”, Słowianie „święty gaj”, Religie Arabskie „sanktuarium”, pozostałe i religie ze schizmy „świątynia”. Nazwa nie może się mylić ze zwycięstwem „Ziemia Świętych Gajów”.
- [ ] Świątynia widoczna na mapie przy miejscowości, odróżnialna od gwiazdki świętego miejsca i rozpoznawalna przy najmniejszym powiększeniu, w którym widać miejscowości.
- [ ] Górny pasek: suma wiernych gracza i zmiana na turę, w 1280x720 razem z najdłuższą nazwą religii.
- [ ] Podsumowanie tury: straty gracza w bitwach (także jako pomagającego), ukończona i utracona świątynia. Kilka bitew tej samej wojny w jednym wierszu.
- [ ] Wezwanie na pomoc uprzedza, że w bitwach będą ginąć wierni gracza, a jego prowincje przestaną rosnąć.
- [ ] Opis hegemonii prestiżu wspomina o świątyniach, a opis relacji o zaufaniu za wspólną wojnę.

**Testy:** dokładne teksty ze stałych; układ okna prowincji i paska w 1280x720; klawiatura; przycisk blokuje ponowne kliknięcie jak pozostałe akcje.

### Zadanie 4: pomiar i dokumentacja

**Pliki:** `tools/balance/`, `scripts/engine/CLAUDE.md`, `scripts/ui/CLAUDE.md`, `CLAUDE.md`, spec 23.

- [ ] Gracz dążący i aktywny w `measure.gd` budują świątynie; nowy tryb `builder`: bierny gracz, który tylko buduje. `measure.py` podaje straty, świątynie i wygrane gracza we wszystkich trybach.
- [ ] Pomiar gotowego kodu. Cele: mediana biernych 85–115, nikt powyżej 30% biernych, zero błędów, każda religia wygrywa własnym jak w 9b-2, budujący gracz wygrywa nie rzadziej niż bierny (z dokładnością do szumu; w razie wątpliwości `--seeds 100`).
- [ ] Jeśli cel nie wyjdzie, zmieniaj tylko liczby z `LandManager` i zapisz to w specu. Gdy nie wystarczą, zatrzymaj się i zapytaj użytkownika.
- [ ] Reguły w `scripts/engine/CLAUDE.md` i liczba testów w `CLAUDE.md`.

### Na koniec

Jedna recenzja całości (opus), poprawki, cały zestaw testów. Zrzuty z prawdziwej gry: okno własnej prowincji z budową, mapa ze świątynią, górny pasek, podsumowanie tury ze stratami. Scalenie i wypchnięcie dopiero na słowo użytkownika.
