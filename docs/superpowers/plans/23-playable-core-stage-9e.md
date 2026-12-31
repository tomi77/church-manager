# Etap 9e: kultura pogan

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development. Plan jest lżejszy (decyzja z 2026-12-29): cel, zasady i testy zamiast całego kodu.

**Cel:** religie pogańskie nie wysyłają kaznodziejów. Sąsiadów przyciąga ich kultura, a gracz kieruje nią świętem.

**Zasady:** spec 23, sekcja „Etap 9e: kultura pogan”. Liczby tylko jako stałe w `CultureManager`, testy i UI liczą ze stałych.

**Prototyp:** `/tmp/s9e-proto` (`scripts/engine/CultureManager.gd` i jego wywołania), zmienne przyjętego wariantu `P_OVER=0.3 P_REF=7 P_FEAST=3`. To wzór, nie kod do skopiowania; może zniknąć po restarcie.

**Przed pracą przeczytaj:** `scripts/engine/CLAUDE.md` (etapy 5a, 8a, 9b, 9d-1, 9d-2), do zadania 2 także `scripts/ui/CLAUDE.md` i `scripts/ui/map/CLAUDE.md`.

Każde zadanie: najpierw testy, które nie przechodzą, potem kod, cały zestaw i osobny commit po polsku. Nie osłabiaj testu, który sprawdza coś innego niż zmienioną zasadę; zmienione i usunięte testy wymień w raporcie z powodem. Test kaznodziejów, który używa Słowian albo Arabów jako wysyłających, przestaw na religię monoteistyczną.

---

### Zadanie 1: kultura i święto w silniku

**Pliki:** nowy `scripts/engine/CultureManager.gd` (bezstanowy, `RefCounted`), `Province.gd`, `PreacherManager.gd`, `TurnManager.gd`, `TraitManager.gd`, `AIManager.gd`; nowy `tests/engine/test_culture.gd`.

- [ ] Kulturę ma każda religia z `religious_family == "pagan"`, także ze schizmy. Taka religia nie wyśle kaznodziejów: nowy powód `"culture"` w `PreacherManager.block_reason`, wspólny dla gracza, NPC i UI.
- [ ] Jedna metoda zwraca siłę kultury prowincji razem ze składnikami (liczba prowincji, wierni, świątynia, cecha, doktryna, święto); używa jej i rozliczenie, i UI. Prowincja bez `base_population` ma mnożnik wiernych 1.
- [ ] Jedna metoda zwraca łączny przyrost na turę w danej prowincji od wszystkich sąsiednich prowincji religii. Rozliczenie i prognoza w UI dają ten sam wynik, także w turze, w której presja przekracza 50, i niezależnie od kolejności sąsiadów.
- [ ] Do 50 jak dotąd, wyżej tempo 30%. Wojna i sojusz zatrzymują kulturę powyżej 50. Święty Ogień i odporność celu działają jak przy biernej presji.
- [ ] Presja powyżej 50 nie opada, dopóki kultura działa; gdy przestaje (wojna, sojusz, brak wspólnej granicy), opada jak po kaznodziejach. Nawrócenie, obrona i ostrzeżenia bez zmian.
- [ ] `Pluralizm Plemienny`: +50% kultury zamiast dodatkowej misji; `extra_preacher_missions` znika.
- [ ] Święto: stan w `Province` (tura końca), kasuje je zmiana właściciela. Bramka z powodem blokady: koniec gry albo religia pokonana, religia bez kultury, cudza prowincja, brak sąsiedniej prowincji, na którą kultura może działać, trwające święto, prestiż. Nie podnosi napięcia i nie ustawia `provoked_by_player`.
- [ ] NPC świętują na początku rozliczenia, obok własnych akcji, z szansą 20% na turę i gdy zostaje im 60 prestiżu, w prowincji, której święto daje najwięcej. Ostatnich prowincji sąsiadów nie liczą. Decyzja i los w `AIManager`, do wyłączenia w testach.
- [ ] Zdarzenie rozpoczęcia święta. Zdarzenie `converted` pozwala odróżnić nawrócenie przez kulturę od kaznodziejów.

**Testy:** każdy mnożnik osobno i razem, granica 3,5 przy dwóch i jednej prowincji; przejście przez 50; góry i pustynia; wojna i sojusz przed progiem i po nim; brak opadania i jego powrót; prognoza równa rozliczeniu; dokładnie 5 tur święta u gracza i NPC; każdy powód blokady; utrata prowincji w trakcie święta; schizma dziedziczy kulturę; Słowianie i Arabowie nie wysyłają kaznodziejów ani jako gracz, ani jako NPC; pogańska prowincja nadal przyjmuje cudzych kaznodziejów; nawrócenie samą kulturą i brak nawrócenia ostatniej prowincji.

### Zadanie 2: interfejs

**Pliki:** nowa sekcja w panelu prowincji obok `TempleSection`, `ProvinceActions`, `ProvinceDetailPanel`, `DefenseActions`, `MapScenes` i `MapPeopleLayer`, `TurnSummary`, `TraitTexts`, `DoctrineTexts`, `UIConstants`; testy w `tests/ui/`.

- [ ] Obca prowincja przy granicy, gracz pogański: zamiast przycisku kaznodziejów „Twoja kultura: 62 z 85, +4 na turę” i składniki, np. „10 prowincji: ×0,7”. Gdy kultura stoi, powód (wojna, sojusz, ostatnia prowincja) i czy presja opada.
- [ ] Własna prowincja graniczna: przycisk święta z kosztem, skutkiem w liczbach dla każdej sąsiedniej prowincji i powodem blokady; trwające święto i ile jeszcze tur. Bez obcych sąsiadów sekcja jest ukryta.
- [ ] Nazwa święta: „Dożynki” u Słowian, „Święto plemion” w Religiach Arabskich, religia ze schizmy bierze ją od macierzystej. Nie może się mylić z własną akcją „Noc Kupały”.
- [ ] Ostrzeżenie na własnej prowincji zagrożonej przez kulturę mówi o kulturze, a nie o kaznodziejach. Tekst „Stłum” nie obiecuje wypędzenia kaznodziejów, gdy ich nie ma.
- [ ] Mapa: ludziki przy ognisku w prowincji ze świętem, u gracza i NPC.
- [ ] Podsumowanie tury: prowincja, która sama przyjęła wiarę gracza, i prowincja gracza, która przyjęła cudzą kulturę; obce święto tylko w prowincji obok ziem gracza.
- [ ] Opis Pluralizmu Plemiennego, osi Dogmatyzmu i stan cechy (`TraitTexts`) mówią pogańskiemu graczowi o kulturze. Karta religii na ekranie wyboru też nie obiecuje kaznodziejów.

**Testy:** dokładne teksty ze stałych, odmiana liczb; liczby w UI równe wynikowi następnego rozliczenia; układ panelu w 1280x720, gdy świątynia, kataklizm, święto i ostrzeżenie są naraz; klawiatura; ochrona przed dwuklikiem jak w `TempleSection`; gracz monoteistyczny widzi to co dotąd.

### Zadanie 3: pomiar i dokumentacja

**Pliki:** `tools/balance/`, `scripts/engine/CLAUDE.md`, `scripts/ui/CLAUDE.md`, `scripts/ui/map/CLAUDE.md`, `CLAUDE.md`, spec 23.

- [ ] Aktywny i dążący gracz pogański świętuje jak NPC, ale dążące Religie Arabskie nie, bo oszczędzają na sobory. Kolumny: nawrócenia i święta z podziałem na religie, liczone razem ze schizmami pod osobną nazwą.
- [ ] Pomiar gotowego kodu: bierny `--seeds 200` (1400 partii), pozostałe tryby po 350. Cele: mediana biernych 85–115, nikt powyżej 30% biernych, zero błędów, Słowianie i Arabowie wygrywają własnym przy dążącym graczu.
- [ ] Jeśli cel nie wyjdzie, zmieniaj tylko liczby kultury i święta i zapisz to w specu. Gdy nie wystarczą, zatrzymaj się i zapytaj użytkownika. Zoroastryzmu przy wojującym i dążącym graczu nie stroimy (etap 11).
- [ ] Reguły w `CLAUDE.md` podkatalogów i liczba testów w głównym.
- [ ] `README.md` (pełny opis zasad dla graczy): rozdziały „Nawracanie”, „Cechy”, „Doktryna”, „Jak grają przeciwnicy” i skrót na początku; usunąć zapowiedź „W przygotowaniu”. Liczby ze stałych.

### Na koniec

Jedna recenzja całości (opus), poprawki, cały zestaw testów. Zrzuty z prawdziwej gry: obca prowincja z postępem kultury, własna ze świętem, mapa z ogniskiem, podsumowanie tury z nawróceniem. Scalenie i wypchnięcie dopiero na słowo użytkownika.
