# Etap 9c-2: samouczek i dźwięki

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development. Plan jest lżejszy (decyzja z 2026-12-29): cel, zasady i testy zamiast całego kodu.

**Cel:** nowy gracz od pierwszej tury wie, kim jest, jak wygrać i co może zrobić, a gra odzywa się przy ważnych zdarzeniach.

**Zasady:** spec 23, sekcje „9c-2: samouczek” i „9c-2: dźwięki”. Wymiana posłów zależna od zaufania jest już gotowa (`2308ec1`). Zasady i liczby gry się nie zmieniają. Teksty biorą liczby ze stałych silnika.

**Przed pracą przeczytaj:** `scripts/ui/CLAUDE.md`, `scripts/engine/CLAUDE.md`, a przy `scripts/ui/map/` także `scripts/ui/map/CLAUDE.md`.

Każde zadanie: najpierw testy, które nie przechodzą, potem kod, cały zestaw i osobny commit po polsku. Identyfikatory po angielsku.

---

### Zadanie 1: zapisywane ustawienia

**Pliki:** nowy `scripts/ui/UserSettings.gd` (`ConfigFile` w `user://settings.cfg`), test w `tests/ui/`.

- [ ] Trzy wartości: `show_welcome` (domyślnie tak), `volume` (0–100, domyślnie 70), `muted` (domyślnie nie). Brak pliku, uszkodzony plik i wartość złego typu albo spoza zakresu dają wartości domyślne, bez błędu.
- [ ] Ścieżkę da się podmienić. **Żaden test nie czyta ani nie zapisuje prawdziwych ustawień gracza.** Istniejące testy `MainShell` nie mogą dostać niespodziewanego okna powitalnego.

### Zadanie 2: samouczek

**Pliki:** nowe `scripts/ui/TutorialTexts.gd` (zadania i teksty według religii), `scripts/ui/dialogs/WelcomeDialog.gd`, `scripts/ui/map/FirstSteps.gd` ze scenami; `MainShell`, `GameMenu`, `StartMenu`; testy w `tests/ui/`.

- [ ] **Okno powitalne** tylko przy nowej partii w pierwszej turze i gdy `show_welcome`: religia, liczba prowincji, cecha; własny cel (`VictoryManager.victory_rule`) i czego brakuje teraz, liczone ze stanu gry; ochrona przez `NPC_GRACE_TURNS` tur, że kończy ją własny atak, oraz sposoby przegranej. Pole „Nie pokazuj w następnych partiach” i przycisk „Zaczynamy”. Okienko podlega zasadom z `scripts/ui/CLAUDE.md`: `_open_menu`, `_update_keyboard_lock`, blokada drugiego kliknięcia, Esc zamyka.
- [ ] **Zadania** według tabeli ze specu. Każde ma nazwę (przez `ActionNames`, `temple_names`, `feast_name`), koszt policzony przez silnik i jedno zdanie po co. Kaznodzieje ostrzegają, że to kończy ochronę u właściciela (`ProvinceActions.aggression_text`).
- [ ] **Cel zadania** wybierany ze stanu gry: prowincja do zwycięstwa to pierwsza brakująca wymagana, a gdy wszystkie wymagane są własne, obca przy granicy z najmniejszą liczbą wiernych. Świątynia, święto i kaznodzieje prowadzą tam, gdzie silnik pozwala tę akcję wykonać (`*_block_reason`), a gdy brakuje tylko prestiżu, tam, gdzie będzie można. Gdy takiego miejsca nie ma, zadanie mówi dlaczego i nie prowadzi donikąd.
- [ ] **Odhaczanie:** po wykonaniu, nie po kliknięciu. Obejrzenie prowincji i okna Frakcje liczy się po otwarciu; reszta z faktów w stanie gry (świątynia, `envoy_sender_id`, misja kaznodziejów, święto, zmiana doktryny). Raz odhaczone zostaje. Działa też wtedy, gdy gracz zrobił to bez listy.
- [ ] **Lista na mapie:** nie zasłania ostrzeżeń, przycisków mapy ani panelu prowincji i mieści się w 1280x720; przy otwartym oknie albo prowincji zwija się lub chowa. Można ją zwinąć i zamknąć. Po wykonaniu wszystkiego znika. Wchodzi w kolejność Tab bez psucia obecnej drogi po pasku. Przejście do zadania idzie przez `MainShell._go_to`.
- [ ] **Menu gry:** „Pierwsze kroki” otwiera listę ponownie z zachowanym postępem, także gdy wszystko jest zrobione. Po klęsce i po końcu gry listy i tej pozycji nie ma.

**Testy:** każda z 7 religii ma 5–6 zadań, zgodnych z tabelą; każde zadanie u każdej religii w pierwszej turze prowadzi do istniejącego, dozwolonego miejsca i stać na nie gracza z prestiżem startowym (każde z osobna); przejście i odhaczenie każdego zadania rozegrane w `MainShell`; czego brakuje do celu na starcie i po zmianie właściciela prowincji; pole „Nie pokazuj” działa w następnej partii; mysz, klawiatura i dwuklik; 1280x720 przy wszystkich religiach i komplecie ostrzeżeń.

### Zadanie 3: dźwięki

**Pliki:** `tools/audio/generate_sounds.py` (sama biblioteka standardowa Pythona, stałe ziarno), pliki WAV w `assets/audio/`, nowy autoload `Sounds` (`scripts/ui/Sounds.gd`), `GameMenu`, `MainShell`; testy w `tests/ui/`.

- [ ] Dziewięć plików: kliknięcie, koniec tury, wojna, wygrana bitwa, przegrana bitwa, nawrócenie, kataklizm, zwycięstwo, porażka. Mono, 22 050 Hz, 16 bitów, bez trzasków na początku i końcu, podobna głośność, razem poniżej 1 MB. Drugie uruchomienie skryptu daje te same pliki.
- [ ] Autoload, bo dźwięk ma przetrwać zmianę sceny. Kliknięcie obejmuje każdy przycisk gry, także dodany później, bez wpisów w poszczególnych oknach; nieaktywny przycisk milczy.
- [ ] Po turze gra najwyżej jeden dźwięk zdarzenia, najważniejszy dla gracza: koniec gry, wojna przeciw graczowi, kataklizm u gracza, nawrócenie z udziałem gracza, a w ciszy zwykły koniec tury. Własne wypowiedzenie wojny i własna bitwa grają od razu. Dźwięk akcji zastępuje kliknięcie, zamiast na nie nachodzić.
- [ ] Menu gry: suwak głośności i wyciszenie, działają od razu i zapisują się. Suwak obsługuje klawiaturę i po puszczeniu gra próbkę.
- [ ] W przeglądarce brak dźwięku przed pierwszym kliknięciem jest normalny i nie może dawać błędu. Pliki trafiają do eksportu (nie leżą w wykluczonych katalogach).

**Testy:** każdy rodzaj zdarzenia wybiera właściwy dźwięk i właściwe pierwszeństwo; cudze wojny i nawrócenia nie grają; kliknięcie przycisku dodanego w trakcie gry; wyciszenie i głośność zero; ustawienia wracają po ponownym wczytaniu; parametry i rozmiar plików.

### Zadanie 4: dokumentacja

- [ ] `README.md`: samouczek, dźwięki i ustawienia w „Sterowanie”; „Partia nie jest zapisywana” zostaje, ale ustawienia już tak.
- [ ] Reguły w `scripts/ui/CLAUDE.md` (nowa religia albo akcja wymaga wpisu w `TutorialTexts`, nowe zdarzenie decyzji o dźwięku, testy nie dotykają ustawień gracza), autoload i liczba testów w głównym `CLAUDE.md`.

### Na koniec

Zadania idą po kolei, bo 2 i 3 zmieniają te same pliki. Potem jedna recenzja całości (opus), poprawki i cały zestaw testów. Zrzuty z prawdziwej gry w 1280x720: okno powitalne i lista u Słowian, islamu i Koptów, menu z głośnością. Próbny eksport do przeglądarki sprawdza, czy dźwięki i ustawienia działają na stronie. Scalenie i wypchnięcie dopiero na słowo użytkownika.
