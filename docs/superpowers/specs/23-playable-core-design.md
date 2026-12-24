# Grywalny rdzeń (spec 23)

## Kontekst

Pomiar na prawdziwym silniku (2026-12-24, Godot 4.8, bierne klikanie „End Turn”, 7 religii z prowincjami) dał ten sam wynik w każdym przebiegu:

- tura 19: islam, chrześcijaństwo wschodnie i zoroastryzm przegrywają przez `total_schism`,
- tura 21: wygrywa `slavic_paganism` (`slavic_sacred_groves`), niezależnie od religii gracza.

Przyczyny i braki:

- Frakcja jest „rozbieżna”, dopóki oś nie dojdzie do ≥80 albo ≤20. Napięcie rośnie więc prawie zawsze i nic go nie obniża.
- Słowianie spełniają swój warunek zwycięstwa od startu.
- `SchismManager.trigger_schism` i `respond_*` nie mają wywołań w grze.
- Gracz może wypowiedzieć wojnę, ale nie może atakować ani zawrzeć pokoju.
- Gracz nie może wysłać uczonych ani przyjąć idei.
- Na starcie tylko islam i chrześcijaństwo zachodnie mają dostępne casus belli.

## Cel

Dla każdej z 7 religii da się rozegrać partię z UI: gracz podejmuje decyzje, może wygrać i przegrać, a bierna gra nie kończy się sama.

**Definicja ukończenia etapu:** mechaniki da się użyć z UI w prawdziwej grze. Zielone testy managera nie wystarczą.

## Zakres

- Religie w grze: te, które mają na starcie co najmniej jedną prowincję (islam, chrześcijaństwo zachodnie i wschodnie, zoroastryzm, koptyjski, arabskie, słowiańskie).
- Pozostałe 5 nie trafia do wyboru ani do świata gry. Dane i kod ich warunków zwycięstwa zostają w repo.
- Poza zakresem: nowe warunki zwycięstwa, nowe prowincje, nowe zachowania AI poza wymienionymi tutaj.

## Etap 1: test całej partii

Test headless ładuje dane z `data/`, buduje świat tak jak `StartMenu` i dla każdej z 7 religii rozgrywa 100 tur.

- **Bierny świat** (AI bez wysyłania uczonych): brak `game_outcome`, brak przegranych, brak schizm.
- **Świat z AI** (seedowane RNG): brak `game_outcome` i brak przegranych. Schizmy NPC są dozwolone.

## Etap 2: frakcje, schizmy, Słowianie

### Napięcie frakcji

- `Religion.baseline_axes` zapamiętuje osie z chwili startu gry albo narodzin schizmy. Pusty słownik oznacza brak przesunięcia.
- Dla frakcji `d = Σ max(0, (baseline − obecna) × kierunek)` po jej preferencjach.
- `d > 0`: napięcie rośnie o `min(4, 0,2 × d)` na turę.
- `d = 0`: napięcie przesuwa się o 1 na turę w stronę 20.
- Dotychczasowe jednorazowe źródła napięcia (sobór, misjonarze, sobór wasalny) zostają.

### Reakcje gracza

- W zakładce Frakcje, dla frakcji w fazie ≥1: `Stłum`, `Dialoguj`, `Koncesja`, z efektami z `SchismManager.respond_*`.
- `Stłum` kosztuje 10 prestiżu (`SUPPRESS_PRESTIGE_COST`), `Koncesja` 15; bez wystarczającego prestiżu akcja jest odrzucana i nie zużywa reakcji tury.
- Jedna reakcja na religię na turę.
- NPC raz na turę stosuje `Koncesja` na frakcji o najwyższym napięciu powyżej 65, jeśli ma prestiż.

### Schizma

Następuje, gdy jednocześnie:

- napięcie frakcji ≥85 po 2 kolejnych aktualizacjach tury (gracz ma jedną turę na reakcję),
- wpływ frakcji ≥0,30,
- religia ma co najmniej 2 frakcje i co najmniej 2 prowincje.

Na religię przypada najwyżej jedna schizma na turę.

Skutki:

- Nowa religia przejmuje `max(1, floor(n × wpływ))` z `n` prowincji macierzystej, najpierw nieświęte, w kolejności id.
- Wpływ odłączonej frakcji nie zostaje w macierzystej; pozostałe frakcje są skalowane do sumy 1.
- Nowa religia dziedziczy `religious_family`, ikonę i kolory, ma własne `baseline_axes` i prowadzi ją AI.
- Religia z jedną prowincją nie może się rozpaść. Nadal może przegrać przez `total_schism`.

### Słowianie

- Do dotychczasowych warunków dochodzi trwała flaga „gaje obronione”.
- Flagę ustawia jedno z dwóch: wygrana wojna albo posiadanie prowincji spoza 7 gajów.
- Wygrana wojna: jako obrońca — koniec wojny, w której doszło do co najmniej jednej bitwy, bez utraty prowincji i bez wymuszonej porażki; jako atakujący — zdobyta prowincja albo wymuszona porażka przeciwnika w wojnie, w której doszło do co najmniej jednej bitwy.
- Licznik 20 tur rośnie tylko przy ustawionej fladze.
- Do końca etapu 3 gracz może zdobyć flagę tylko przez obronę: NPC musi wypowiedzieć mu wojnę, stoczyć co najmniej jedną bitwę i zakończyć wojnę bez zdobytej prowincji i bez wymuszenia porażki Słowian.

## Etap 2b: sobory i edykty

Przeniesione z etapu 4, do wdrożenia przed etapem 3: bez tego gracz prawie nie ma czym przesunąć własnych osi, więc frakcje i schizmy są martwe.

- Zakładka Wiara: edykt (15 prestiżu, jedna oś o ±5) i sobór (30 prestiżu, jedna oś o ±10, napięcie wszystkich frakcji +8).
- Jedna z tych dwóch akcji na turę. Przed kliknięciem widać skutek dla frakcji.
- Każdy z 8 kierunków zmiany ma w każdej z 7 religii co najmniej jedną przeciwną frakcję (lista dodanych preferencji w planie etapu).
- Poza zakresem: edykty i sobory NPC.
- Postęp hegemonii prestiżu w nagłówku: dopóki niepokonana religia ma licznik > 0, widać „👑 Hegemonia: <nazwa> N/10” (ostrzegawczo) albo „👑 Twoja hegemonia: N/10”, z regułą w podpowiedzi. Stoi w jednym wierszu z ostrzeżeniem frakcji. Po końcu gry zostaje tylko przy wygranej przez hegemonię; przy innym końcu znika, bo niedokończony licznik wprowadzałby w błąd.
- **Znany problem, odłożony do etapu 3:** „Cytadela Pustelnicza” nie wymaga zdobyczy, więc Koptowie po dwóch soborach (D 90) i kilku koncesjach mogą wygrać około 22. tury. Sprawdzić na grze z wojną; kandydat: warunek „wojna lub prowincja” jak u Słowian.
- **Znany problem, do etapu 3:** `declare_war` pozwala prowadzić kilka wojen naraz między tą samą parą, więc zmęczenie wojną się kumuluje i przeciwnika można zmusić do porażki bez walki.
- **Znany problem, do etapu 3:** gracz nie może jeszcze atakować, a w biernych partiach nikt nie wypowiadał Słowianom wojny, więc ich zwycięstwo jest do etapu 3 praktycznie nieosiągalne.
- **Znany problem (nie tylko skrajny przypadek):** wydawanie prestiżu oddaje Chrześcijaństwu Wschodniemu zwycięstwo `prestige_hegemony`. Jako Chrześcijaństwo Zachodnie: 5–8 soborów na jednej osi wraz z koncesjami, które wywołują, kończy się tak w turach 57–68 (6 z 8 kierunków), 20 edyktów — w turze 57, a wszystkie 4 losowo rozgrywane partie Zachodem — w turach 49–57. Nagłówek pokazuje teraz postęp hegemonii (patrz wyżej); próg pozostaje bez zmian — decyzja użytkownika. Persepolis miało błędnie `is_holy_site: false`, przez co Zoroastryzm (druga religia w rankingu) nie zyskiwał prestiżu; po poprawce porażka w symulacjach prawie znika (0–3 na 25 partii zamiast 24–25), ale passy po 1/10 nadal zwykle nie da się przerwać.
- **Znany problem:** teksty w zakładce Wiara obiecują darmowy sobór (`caesaropapism`) i sobory o połowę tańsze (`popular_council`); te efekty nie istnieją.

## Etap 3: wojna gracza

- CB `spor_graniczny`: dostępne wobec każdego sąsiada, bez bonusu do siły, koszt prestiżu 2 × `DECLARE_WAR_PRESTIGE`.
- Atak: jeden na wojnę na turę, tylko na prowincje sąsiadujące z atakującym. Ta sama zasada dla NPC.
- Pokój wymaga zgody drugiej strony. Warunki: biały pokój albo aneksja okupowanych prowincji. NPC przyjmuje biały pokój przy zmęczeniu >40, a aneksję przy zmęczeniu >60.
- Propozycję pokoju od NPC gracz przyjmuje albo odrzuca w okienku.
- Klęska (zmęczenie ≥90): zwycięski atakujący dostaje okupowane prowincje, przegrany wybiera jedną z 3 teologii klęski (gracz w okienku, NPC automatycznie).
- Wymuszony sobór i eksterminacja kleru nie wchodzą do UI.

## Etap 4: uczeni i idee

- Zakładka Wiara: wysłanie uczonych, skrzynka idei z przyjęciem i odrzuceniem.
- `Idea` ma osobno `recipient_id` i `from_religion_id` (źródło). Dla uczonych źródłem jest religia odwiedzana; dla misjonarzy nadawca. Delta przesuwa odbiorcę w stronę źródła.

## Etap 5: żywy świat

- Relacje startowe ze spec 05 §4 wczytywane z danych.
- Prowincję może nawrócić tylko presja od misjonarzy. Presja bierna zatrzymuje się na 50.
- Po turze pojawia się podsumowanie zdarzeń.
- Test z etapu 1 zmienia asercję na: żadna bierna partia nie kończy się przed turą 40.

## Testy

TDD w GUT. Każdy etap dodaje testy silnika, testy UI dla nowych kontrolek i utrzymuje zielony pełny zestaw.

## Plany

Osobny plan na etap. Plan dla etapów 1–2: `docs/superpowers/plans/23-playable-core-stage-1-2.md`, dla 2b: `docs/superpowers/plans/23-playable-core-stage-2b.md`. Plany 3–5 powstają po wdrożeniu poprzednich.

## Uwagi z wdrożenia etapów 1–2 (do planów kolejnych etapów)

- Etap 3: `WarManager._apply_annexation` nie sprawdza aktualnego właściciela — po schizmie może zabrać prowincję religii potomnej, która nie bierze udziału w wojnie.
- Etap 3: brak testów flagi `groves_secured` dla aneksji i dla `force_loss` po bitwie; NPC obrońca kończący wojnę białym pokojem z wyczerpania dostaje flagę, jeśli w wojnie była bitwa.
- Etap 3/5: prowincja przejęta w schizmie zachowuje presję macierzy; `data/provinces_historical.json` ma presję religii spoza gry (`judaism`, `germanic_paganism`) — nawracanie przez presję musi je ignorować.
- Etap 3/5: prognoza schizmy w UI (`SchismManager.will_split_next_turn`) zakłada, że przed `_process_schisms` nic nie zmienia prowincji, wpływów ani osi gracza; np. nawracanie przez presję w `_apply_passive_pressure` trzeba uwzględnić w prognozie.
- Zakładka Wiara pamięta przewinięcie, więc po powrocie przyciski akcji mogą być poza ekranem.
- Po jednej reakcji przyciski drugiej frakcji szarzeją bez widocznego powodu.
- `Dialoguj` przesuwa tylko pierwszą preferencję, więc często nie dotyczy osi, o którą frakcja ma pretensje; nowe preferencje to nasiliły.
- Religia powstała ze schizmy odbiega od macierzystej na 3–4 osiach zamiast 1–2.

### Decyzje otwarte

- Gdy dwie frakcje mogą się odłączyć, ostrzeżenie dostaje tylko pierwsza, a po reakcji przenosi się na drugą, gdy reakcja tury jest już zużyta; jedna zmiana osi może dać kaskadę schizm; brak ostrzeżenia na karcie przed porażką `total_schism`.
- `Stłum` obniża wpływ bez przeskalowania pozostałych frakcji, więc 1–2 użycia (po 10 prestiżu) nadal trwale blokują schizmę; `Stłum` jest też tańsze w przeliczeniu na punkt napięcia niż `Koncesja`.
- NPC z prestiżem prawie nigdy nie dochodzi do schizmy (koncesja daje -20 napięcia przy wzroście najwyżej +4 na turę).
- Wasale NPC praktycznie przestają się buntować, a bierny gracz-wasal nie ma buntu przed porażką za długie wasalstwo.

### UI (starsze lub poza zakresem)

- Brak komunikatu po schizmie.
- `MapView._spawn_node` ma ręczne przesunięcia czterech prowincji; docelowo w danych.
- End Turn pozostaje aktywny po porażce gracza.
