# Etap 9b-1: siła armii, powód wojny, krańce doktryny

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development. Plan jest lżejszy (decyzja z 2026-12-29): cel, zasady i testy zamiast całego kodu.

**Cel:** armia zależy głównie od wiernych, powód wojny daje przewagę napastnikowi, a każdy kraniec doktryny ma korzyść i koszt widoczne w oknie „Wiara”.

**Zasady:** spec 23, sekcja „Etap 9b”, część 9b-1 (tabela krańców, wzór siły). Liczby i progi tylko jako stałe.

**Prototyp:** `/tmp/s9b-proto` (silnik działa, bez UI i testów). To wzór, nie źródło do skopiowania bez testów; może zniknąć po restarcie.

**Przed pracą przeczytaj:** `scripts/engine/CLAUDE.md`, a do zadania 3 także `scripts/ui/CLAUDE.md`.

Każde zadanie: najpierw testy, które nie przechodzą, potem kod, potem cały zestaw i osobny commit po polsku. Test, który sprawdzał starą liczbę, popraw tak, żeby liczył ze stałych. Nie osłabiaj testu, który sprawdza coś innego niż zmienioną zasadę.

---

### Zadanie 1: siła armii i powód wojny

**Pliki:** `scripts/engine/WarManager.gd`, `tests/engine/test_war_manager.gd` i testy zależne od siły.

- [ ] `BASE_POPULATION_FACTOR` = 0,3, `BASE_PRESTIGE_FACTOR` = 0,5.
- [ ] `CB_BONUS` tylko dla religii równej `war.attacker_id`.

**Testy:**
- siła rośnie o 0,3 za wiernego i 0,5 za punkt prestiżu;
- przy tym samym układzie dżihad daje napastnikowi większą szansę niż spór graniczny, w uderzeniu i w obronie zajętej prowincji;
- ta sama premia nie zmienia siły obrońcy ani wspierającego (obu stron);
- `SupportManager.forecast` pokazuje tę samą szansę co prawdziwa wojna z tym powodem;
- koszt wypowiedzenia nadal obniża prognozę (`unpaid_prestige`), a „Wezwanie Ummy” nadal nie osłabia armii o swój koszt (`army_prestige`).

### Zadanie 2: krańce doktryny w silniku

**Pliki:** nowy `scripts/engine/DoctrineEffects.gd`; zmiany w `WarManager`, `TurnManager`, `PreacherManager`, `DiplomacyManager`; wywołania `pressure_per_turn` w `scripts/ui/map/ProvinceActions.gd`; nowy `tests/engine/test_doctrine_effects.gd`.

- [ ] Bezstanowa klasa `DoctrineEffects`: progi `HIGH` 65 i `LOW` 35 (włącznie), stałe skutków, po jednej funkcji na skutek.
- [ ] Usuń `AXIS_STRENGTH_MODIFIERS` oraz stałe `HIERARCHIA_COST_*` i `SYNKRETYZM_TRUST_*`.
- [ ] `PreacherManager.pressure_per_turn` dostaje też religię wysyłającą.
- [ ] Zmęczenie strony wojny liczy jedna funkcja `WarManager.weariness_per_turn(religion)`, używana także przez blokadę wyczerpania. Wspierający męczą się bez zmian.
- [ ] Prestiż z osi D dostają tylko niepokonani; nie spada poniżej zera.

**Testy:**
- dla każdej z czterech osi: 64 i 36 nic nie zmieniają, 65 i 35 działają, a oba kierunki są lustrzane;
- skutek widać w prawdziwej turze: obca presja z sąsiedztwa i od kaznodziejów, napięcie, zmęczenie, prestiż;
- cechy mnożą się z doktryną (Cezaropapizm z Hierarchią, Pamięć Pustyni z Dogmatyzmem);
- spadek napięcia nie zależy od doktryny;
- koszt pokazany w UI jest równy pobranemu przy obu krańcach Hierarchii;
- progi akcji i powodów wojny (`CB_AXIS_REQUIREMENTS`, `AXIS_THRESHOLDS`) bez zmian.

### Zadanie 3: skutki krańców w oknie „Wiara”

**Pliki:** `scripts/ui/faith/AxisSlider.gd`, `scenes/ui/faith/AxisSlider.tscn`, `scripts/ui/faith/DoctrineActions.gd`, nowy `scripts/ui/DoctrineTexts.gd`, testy w `tests/ui/`.

- [ ] Na pasku kreski progów 35 i 65, odróżnialne od środka i od położenia początkowego.
- [ ] Pod osią jedna krótka linia: co daje obecne położenie. W środku: „Bez skutków. Działają od 65 i do 35.”
- [ ] Po wybraniu kierunku linia mówi, czy edykt albo sobór przekroczy próg i co wtedy zyskasz i stracisz.
- [ ] Podpowiedź paska wymienia skutki obu krańców. Teksty biorą liczby ze stałych `DoctrineEffects`, a skutki uboczne zapisują znakiem i słowem, nie samym kolorem.

**Testy:**
- tekst każdego krańca zawiera wartości ze stałych;
- przekroczenie progu przez edykt, tylko przez sobór i przez żadne z nich;
- wyjście z krańca do środka też jest opisane;
- okno mieści się w 1280x720 dla wszystkich siedmiu religii i każdego wybranego kierunku.

### Zadanie 4: sprawdzenie całości i dokumentacja

- [ ] Pełny zestaw testów.
- [ ] Pomiar 70 biernych i 70 aktywnych partii (`/tmp/s9b-keep/measure.py ŚCIEŻKA passive|active 10`) i porównanie z tabelą w specu. Wynik ma być zbliżony do prototypu; większą różnicę wyjaśnij.
- [ ] Prawdziwe okno 1280x720 i 1600x900: okno „Wiara” z wyborem kierunku, wypowiedzenie wojny z dwoma powodami. Zrzuty do `cmux-assets/spec-23-stage-9b/`.
- [ ] `scripts/engine/CLAUDE.md` i `scripts/ui/CLAUDE.md`: nowe reguły; popraw zdanie, że premia za powód wojny się skraca. Liczba testów w głównym `CLAUDE.md`. Status w specu.
- [ ] Jedna recenzja końcowa całej gałęzi.

## Znane skutki, których nie naprawiamy tutaj

- NPC bierze pierwszy dostępny powód wojny, a nie najsilniejszy, i zmienia doktrynę bez patrzenia na krańce. Oceniamy to w strojeniu 9b-2.
- Rozkład zwycięzców się przesunie; warunki zwycięstwa zmienia dopiero 9b-2.
