# Etap 9d-2: kataklizmy i modlitwa

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development. Plan jest lżejszy (decyzja z 2026-12-29): cel, zasady i testy zamiast całego kodu.

**Cel:** świat jest mniej przewidywalny, a gracz może w pokoju i w nieszczęściu prosić o pomoc bóstwa.

**Zasady:** spec 23, sekcja „Etap 9d-2: kataklizmy i modlitwa”. Liczby tylko jako stałe w nowych managerach, testy i UI liczą ze stałych.

**Prototyp:** `/tmp/s9d2-proto` (`scripts/engine/DisasterManager.gd` i jego wywołania), docelowe zmienne `P_GLORYP=20 P_GLORYM=35`. To wzór, nie kod do skopiowania; może zniknąć po restarcie. Różni się od specu: głód i zaraza zabierają wiernych 3 razy zamiast 4.

**Przed pracą przeczytaj:** `scripts/engine/CLAUDE.md` (etapy 8b, 9b-2, 9d-1), do zadania 3 także `scripts/ui/CLAUDE.md` i `scripts/ui/map/CLAUDE.md`.

Każde zadanie: najpierw testy, które nie przechodzą, potem kod, cały zestaw i osobny commit po polsku. Nie osłabiaj testu, który sprawdza coś innego niż zmienioną zasadę; zmienione i usunięte testy wymień w raporcie z powodem.

---

### Zadanie 1: kataklizmy w silniku

**Pliki:** nowy `scripts/engine/DisasterManager.gd` (bezstanowy, `RefCounted`), `Province.gd`, `LandManager.gd`, `TurnManager.gd`, `AIManager.gd`; nowy `tests/engine/test_disasters.gd`.

- [ ] Stan w `Province`: rodzaj kataklizmu, tura końca, dotychczasowe straty, odporność na zarazę. Zmiana właściciela go nie kasuje.
- [ ] Krok w `process_turn` po odpływie wiernych i przed wzrostem: trwające kataklizmy, zakończenia, rozprzestrzenianie zarazy, potem najwyżej jeden nowy. Prowincja zarażona w tym rozliczeniu nie zaraża dalej w tym samym, bez względu na kolejność prowincji.
- [ ] Losowość na `rng` z `AIManager`, a decyzja „czy w tej turze coś wybucha” w osobnej metodzie, żeby istniejące testy i scenariusze mogły ją wyłączyć. Bez globalnego `randf()`.
- [ ] Trzęsienie, głód i zaraza według specu; dolna granica połowy `base_population`. Prowincja bez tej wartości albo bez wiernych nie dostaje kataklizmu.
- [ ] Zburzona świątynia: ta sama ścieżka zdarzenia co utrata (`record_temple_lost`), jej koszt przestaje się liczyć do hegemonii. Budowa w toku zostaje.
- [ ] Głód i zaraza blokują wzrost: nowy powód w `growth_block_reason`. `forecast_change` uwzględnia ubytek od trwającego kataklizmu.
- [ ] Zdarzenia: początek (z rodzajem i zmarłymi), przejście zarazy, straty w turze, koniec.

**Testy:** brak kataklizmu do 10. tury; dokładnie 4 ubytki głodu i zarazy oraz 5 tur na modlitwę po trzęsieniu; dolna granica; odporność i jej koniec; zaraza przechodzi na cudzą prowincję, nie przechodzi na odporną ani dotkniętą; aneksja w trakcie; świątynia zburzona i ocalała; prognoza równa wynikowi rozliczenia.

### Zadanie 2: modlitwa w silniku

**Pliki:** nowy `scripts/engine/PrayerManager.gd`, `Religion.gd`, `LandManager.gd`, `WarManager.gd`, `AIManager.gd`, `TurnManager.gd`; nowy `tests/engine/test_prayers.gd`.

- [ ] Jedna bramka z powodem blokady dla gracza, NPC i UI, osobno dla ratunku i łaski: koniec gry albo religia pokonana, cudza prowincja, brak kataklizmu, już się modlono w tej turze, prestiż, trwająca łaska.
- [ ] Jedna metoda zwraca szansę; używa jej i rzut, i UI. Rzut dostaje `rng` z zewnątrz.
- [ ] Politeizm to `religious_family == "pagan"`, reszta liczy się jak monoteizm. Religia ze schizmy dziedziczy rodzinę, ale nie licznik ani łaskę.
- [ ] Ratunek, przywracanie wiernych, prestiż za cud i zerowanie licznika według specu. Przerwana zaraza też daje odporność.
- [ ] Łaska: wybór politeisty, u monoteisty wynika z sytuacji. Siła działa w ataku, obronie, przy wsparciu i w prognozach szans, razem z Wezwaniem Ummy. Urodzaj podwaja przyrost, nie omija blokad ani limitu, i jest w prognozie.
- [ ] NPC na początku rozliczenia, obok własnych akcji: ratunek w dotkniętej prowincji z największą liczbą wiernych, gdy zostanie im 20 prestiżu; łaska z szansą 20% na turę i zapasem jak przy świątyniach (Zachód 600). Nie modlą się o łaskę, gdy tylko pomagają w cudzej wojnie. Decyzje w `AIManager`, do wyłączenia w testach.
- [ ] Wynik modlitwy NPC widoczny dla gracza tylko wtedy, gdy zmienia coś dla niego (siła przeciwnika w jego wojnie).

**Testy:** każdy powód blokady; szansa ze świątynią, limitem świątyń i licznikiem, nie więcej niż 100%; jedna modlitwa na turę łącznie; każdy skutek u politeisty i monoteisty; koniec łaski w dobrej turze; prestiż za cud; NPC z zapasem i bez.

### Zadanie 3: interfejs

**Pliki:** nowa sekcja w panelu prowincji obok `TempleSection`, nowa karta w `FaithTab` obok `OwnActionCard`, `ProvinceNode`, `ProvinceDetailHeader`, `TurnSummary`, `UIConstants`; testy w `tests/ui/`.

- [ ] Panel własnej prowincji z kataklizmem: rodzaj, ile jeszcze potrwa, ubytek na turę, przycisk modlitwy z kosztem i szansą, skutek, powód blokady. Bez kataklizmu sekcja jest ukryta. U obcych tylko opis.
- [ ] Karta „Modlitwa” w zakładce Wiara: politeista ma przycisk na każde bóstwo ze skutkiem, monoteista jeden przycisk i zdanie, co teraz da cud. Szansa, z czego się składa, koszt, trwająca łaska i ile jeszcze tur.
- [ ] Imiona: Perun, Mokosz, Weles u Słowian; Hubal, Al-Lat, Manat w Religiach Arabskich; pogańska religia ze schizmy bierze je od macierzystej. U monoteistów „Bóg”, w islamie „Allah”, w Zoroastryzmie „Ahura Mazda”.
- [ ] Wynik modlitwy widać od razu po kliknięciu, także nieudanej („Szansa następnej wzrosła do 65%”).
- [ ] Znak kataklizmu na mapie przy miejscowości, inny dla każdego rodzaju, niezasłaniający świątyni ani gwiazdki. Trzęsienie widać, dopóki można się o nie modlić.
- [ ] Podsumowanie tury: kataklizmy u gracza ze zmarłymi, przejście zarazy na jego ziemię, zburzona świątynia (inny tekst niż utrata prowincji) i koniec. Cudzych nie wymienia, chyba że zaraza jest w prowincji obok.
- [ ] W tekstach „kataklizm”, nigdy „klęska”.

**Testy:** dokładne teksty ze stałych, odmiana liczb; układ panelu prowincji (świątynia, kataklizm i ostrzeżenie o presji naraz) i zakładki Wiara w 1280x720; klawiatura; ochrona przed dwuklikiem jak w `TempleSection`.

### Zadanie 4: pomiar i dokumentacja

**Pliki:** `tools/balance/`, `scripts/engine/CLAUDE.md`, `scripts/ui/CLAUDE.md`, `CLAUDE.md`, spec 23.

- [ ] Nowe tryby `measure.gd`: `pious` (bierny, tylko się modli) i `both` (modli się i buduje). Aktywny i dążący modlą się jak NPC. Kolumny: kataklizmy, zmarli, modlitwy, wysłuchane.
- [ ] Pomiar gotowego kodu. Cele: mediana biernych 85–115, nikt powyżej 30% biernych, zero błędów, każda religia wygrywa własnym jak w 9b-2, modlący się gracz wygrywa nie rzadziej niż bierny (z dokładnością do szumu; w razie wątpliwości `--seeds 100`).
- [ ] Jeśli cel nie wyjdzie, zmieniaj tylko liczby kataklizmów i modlitwy i zapisz to w specu. Gdy nie wystarczą, zatrzymaj się i zapytaj użytkownika. Zoroastryzmu przy wojującym i dążącym graczu nie stroimy (etap 11).
- [ ] Reguły w obu `CLAUDE.md` podkatalogów i liczba testów w głównym.

### Na koniec

Jedna recenzja całości (opus), poprawki, cały zestaw testów. Zrzuty z prawdziwej gry: prowincja z zarazą i modlitwą, mapa z każdym znakiem, karta modlitwy u Słowian i w islamie, podsumowanie tury. Scalenie i wypchnięcie dopiero na słowo użytkownika.
