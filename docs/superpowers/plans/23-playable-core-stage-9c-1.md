# Etap 9c-1: gra tłumaczy, co się dzieje

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development. Plan jest lżejszy (decyzja z 2026-12-29): cel, zasady i testy zamiast całego kodu.

**Cel:** gracz widzi, kto jest silniejszy, czego chcą frakcje, dlaczego zmieniło się zaufanie i co mu grozi, a czynności każdej religii mają pasujące do niej nazwy.

**Zasady:** spec 23, sekcja „Etap 9c: pierwsze tury”. Zasady i liczby gry się nie zmieniają. Teksty biorą liczby ze stałych silnika.

**Przed pracą przeczytaj:** `scripts/engine/CLAUDE.md`, `scripts/ui/CLAUDE.md`, a przy zmianach w `scripts/ui/map/` także `scripts/ui/map/CLAUDE.md`.

Każde zadanie: najpierw testy, które nie przechodzą, potem kod, cały zestaw i osobny commit po polsku. Nie osłabiaj testu, który sprawdza coś innego niż zmieniony tekst; zmienione i usunięte testy wymień w raporcie z powodem.

---

### Zadanie 1: silnik i ostrzeżenia

**Pliki:** `WarManager.gd`, `RelationState.gd`, `DiplomacyManager.gd`, `OwnActionManager.gd`, `VictoryManager.gd`, `TurnSummary.gd`, `AlertBar`, `ActionPanel`, `CBPicker`/`DiplomacyTexts`, `FactionCard`, `ProvinceActions`, `WarDecisionDialog`, `MainShell`; testy w `tests/engine/` i `tests/ui/`.

- [ ] Siła armii bez konkretnej wojny (bez powodu wojny, terenu i pomocników) razem ze składnikami, z jednej metody w `WarManager`. `compute_army_strength` liczy na niej, a jego wyniki się nie zmieniają.
- [ ] Okno Świat i wybór powodu wojny pokazują „Siła armii: Ty X, oni Y”; składniki w dymku.
- [ ] `RelationState` pamięta ostatnią jednorazową zmianę zaufania: ile naprawdę (po obcięciu do 0–100), powód, kto i tura. Zapisują ją interdykt, sobór ekumeniczny, wymiana posłów i legat; dryf i wspólna wojna nie. Zmiana o 0 niczego nie zapisuje.
- [ ] Okno Świat pokazuje tę zmianę przy zaufaniu. Zdarzenie interdyktu niesie spadek zaufania, a podsumowanie tury go podaje, u gracza potępionego i potępiającego. Samo dołączenie do potępienia mówi o zaufaniu tylko wtedy, gdy naprawdę je zmienia.
- [ ] Karta frakcji: zdanie z kierunkiem dla każdej preferencji i ocena, czy obecna doktryna ją drażni, liczona tą samą regułą, która podnosi napięcie w `SchismManager` (wspólna metoda, bez kopiowania warunku).
- [ ] Kaznodzieje: wyjaśnienie blokad przy przycisku. Poganie, którzy ich nie mają, go nie widzą.
- [ ] `AlertBar`: porażka gracza (brak prowincji, długie wasalstwo) z liczbą tur zgodną z tym, kiedy `VictoryManager.check` naprawdę kończy grę, i limit tur z miejscem gracza w rankingu (`compute_ranking`). Kliknięcie przy wasalstwie prowadzi do patrona. Po końcu gry i po klęsce ostrzeżeń nie ma.
- [ ] Okienko klęski: „1 z 2” tylko przy więcej niż jednej klęsce gracza; numer rośnie po decyzji.

**Testy:** siła równa wynikowi `compute_army_strength` bez premii i suma składników zgodna z całością; zapis zmiany przy każdym powodzie, przy obcięciu i brak zapisu przy dryfie; odliczanie sprawdzone rozegraniem tur do porażki i do limitu; pierwsza i ostatnia tura ostrzeżenia; każda frakcja z danych ma zdanie; frakcja zadowolona i drażniona; jedna, dwie i trzy klęski; nowe wiersze mieszczą się w 1280x720 przy wszystkich religiach i komplecie ostrzeżeń.

### Zadanie 2: nazwy czynności

**Pliki:** nowy `scripts/ui/ActionNames.gd` (jedyne miejsce z tabelą) i wszystkie teksty UI z dawnymi nazwami; `SchismManager.gd` (nazwa religii ze schizmy); testy w `tests/ui/`.

- [ ] Tabela nazw po `UIConstants.base_religion`, z odmianą potrzebną w zdaniach. Religia spoza tabeli dostaje nazwy chrześcijańskie.
- [ ] Wszystkie teksty: okna Wiara, Świat i Frakcje, mapa z ludzikami, podsumowanie tury, okienka decyzji, ostrzeżenia, koniec gry, ekran wyboru religii. Nazwa według tego, kto działa.
- [ ] Zdania muszą być poprawne po polsku dla każdej nazwy. Gdy odmiana przeszkadza, przebuduj zdanie, zamiast dodawać kolejny przypadek.
- [ ] Dymek przycisku z własną nazwą mówi, czemu odpowiada. U chrześcijan dopisku nie ma.
- [ ] „Misjonarze” znikają z tekstów gry; kaznodzieje zostają. Identyfikatory, sygnały i nazwy plików bez zmian.
- [ ] Religia ze schizmy u niechrześcijan nazywa się „… (Rozłam)”.

**Testy:** każda religia i każda czynność ma nazwę; przyciski i podsumowanie dla Słowian, Arabów, islamu, Zoroastryzmu i Zachodu, w obu kierunkach (działa gracz, działa NPC); schizma dziedziczy nazwy; przegląd, który nie znajduje „misjonarz” w tekstach UI ani „sobór”, „edykt”, „interdykt” w oknach gracza pogańskiego poza dymkiem i czynnościami chrześcijan; najdłuższe nazwy mieszczą się w 1280x720.

### Zadanie 3: dokumentacja

- [ ] `README.md`: nazwy czynności (tabela), siła armii, ostrzeżenia, „Wymiana posłów” zamiast misjonarzy. Liczby z kodu.
- [ ] Reguły w `scripts/engine/CLAUDE.md` i `scripts/ui/CLAUDE.md` (nowa czynność wymaga wpisu w `ActionNames`), liczba testów w głównym `CLAUDE.md`.

### Na koniec

Zadania 1 i 2 zmieniają te same pliki, więc idą po kolei. Potem jedna recenzja całości (opus), poprawki i cały zestaw testów. Zrzuty z prawdziwej gry: okno Świat z siłą armii i zmianą zaufania, karta frakcji, ostrzeżenia nad mapą, okna Wiara i Świat Słowian z nowymi nazwami. Scalenie i wypchnięcie dopiero na słowo użytkownika.
