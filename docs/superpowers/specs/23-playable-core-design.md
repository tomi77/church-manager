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

Dla każdej z 7 religii da się rozegrać partię z UI: gracz podejmuje decyzje, może wygrać i przegrać, a bierna gra nie kończy się sama (po etapie 4 nie jest to spełnione dla chrześcijaństwa wschodniego: hegemonia w turach 131–173; po etapie 5b bierne partie kończą się same u wszystkich 7 religii, w turach 48–115; odłożone do strojenia w etapie 9).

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
- Od etapu 7a wygrywa też obrońca, który zaanektował; patrz 7a, pokój i wynik wojny.
- Licznik 20 tur rośnie tylko przy ustawionej fladze.
- Przed etapem 3 gracz mógł zdobyć flagę tylko przez obronę: NPC musiał wypowiedzieć mu wojnę, stoczyć co najmniej jedną bitwę i zakończyć wojnę bez zdobytej prowincji i bez wymuszenia porażki Słowian. Od etapu 3 wystarczy zdobyć prowincję (np. Trację).

## Etap 2b: sobory i edykty

Przeniesione z etapu 4, do wdrożenia przed etapem 3: bez tego gracz prawie nie ma czym przesunąć własnych osi, więc frakcje i schizmy są martwe.

- Zakładka Wiara: edykt (15 prestiżu, jedna oś o ±5) i sobór (30 prestiżu, jedna oś o ±10, napięcie wszystkich frakcji +8).
- Jedna z tych dwóch akcji na turę. Przed kliknięciem widać skutek dla frakcji.
- Każdy z 8 kierunków zmiany ma w każdej z 7 religii co najmniej jedną przeciwną frakcję (lista dodanych preferencji w planie etapu).
- Poza zakresem: edykty i sobory NPC.
- Postęp hegemonii prestiżu w nagłówku; od etapu 3c nagłówek pokazuje tylko najbliższą wygraną rywala i własną (spełniony warunek ma pierwszeństwo przed niespełnionym), a wszystkie rozpoczęte liczniki są w podpowiedzi (patrz niżej).
- **Znany problem — Rozstrzygnięte (etap 3b: warunek jak u Słowian):** „Cytadela Pustelnicza” nie wymaga zdobyczy, więc Koptowie po dwóch soborach (D 90) i kilku koncesjach mogą wygrać około 22. tury. Sprawdzić na grze z wojną; kandydat: warunek „wojna lub prowincja” jak u Słowian.
- **Znany problem (nie tylko skrajny przypadek):** wydawanie prestiżu oddaje Chrześcijaństwu Wschodniemu zwycięstwo `prestige_hegemony`. Jako Chrześcijaństwo Zachodnie: 5–8 soborów na jednej osi wraz z koncesjami, które wywołują, kończy się tak w turach 57–68 (6 z 8 kierunków), 20 edyktów — w turze 57, a wszystkie 4 losowo rozgrywane partie Zachodem — w turach 49–57. Postęp hegemonii widać teraz w podpowiedzi zapowiedzi zwycięstw, a w nagłówku tylko wtedy, gdy jest najbliższym licznikiem swojej strony (spełnione przed niespełnionymi) (patrz wyżej); próg pozostaje bez zmian — decyzja użytkownika. Persepolis miało błędnie `is_holy_site: false`, przez co Zoroastryzm (druga religia w rankingu) nie zyskiwał prestiżu; po poprawce porażka w symulacjach prawie znika (0–3 na 25 partii zamiast 24–25), ale passy po 1/10 nadal zwykle nie da się przerwać.
- **Znany problem:** opis cechy `caesaropapism` w zakładce Wiara obiecuje darmowy sobór; ten efekt nie istnieje (etap 8). Tekst o `popular_council` usunięto w etapie 5b.

## Etap 3: wojna gracza

Od etapu 7a uderzają obie strony; zmienione reguły uderzeń, aneksji i klęski są w sekcji 7a.

- CB `border_dispute` („Spór graniczny”): dostępne wobec każdego sąsiada, bez bonusu do siły, koszt prestiżu 2 × `DECLARE_WAR_PRESTIGE`. AI sięga po nie dopiero, gdy nie ma innego.
- Ta sama para religii prowadzi najwyżej jedną wojnę naraz (w dowolnym kierunku); inaczej zmęczenie się kumuluje i przeciwnik pada bez walki.
- Nie można wypowiedzieć wojny sojusznikowi, patronowi, wasalowi ani partnerowi z tej samej koalicji. Ta sama reguła dla gracza i NPC; gracz widzi powód.
- Nikt, ani gracz, ani NPC, nie może wypowiedzieć wojny wyczerpanemu obrońcy, czyli takiemu, który padłby najpóźniej w turze po mobilizacji, po co najwyżej jednej turze walk (zmęczenie + 3 × (tury mobilizacji + 1) ≥ 90, dziś zmęczenie ≥81). Gracz widzi powód.
- Religia, która nie prowadzi żadnej wojny, traci 1 zmęczenia na turę, najniżej do 0 (spec 02 §4). Po klęsce przy 90 można ją więc znów zaatakować po 10 turach pokoju. Szybciej obniża zmęczenie tylko Sobór Pokojowy; w UI jest dostępny wyłącznie podczas wojny, a NPC go nie zwołuje.
- NPC wypowiada wojnę tylko sąsiadowi i tylko wtedy, gdy sam nie jest tak wyczerpany (od etapu 3b także gracz). Od etapu 7b musi też mieć co najmniej 35% szansy w najlepszym ataku. Gracz może użyć Rewanżu bez wspólnej granicy, ale potwierdzenie ostrzega, że nie zaatakuje żadnej prowincji. Rewanż jest dla gracza osiągalny od etapu 5b.
- Atak: jeden na wojnę na turę, tylko na prowincje sąsiadujące z atakującym. Ta sama zasada dla NPC.
  - Liczą się prowincje posiadane, nie okupowane, więc jedna wojna sięga tylko prowincji przy granicy.
  - Prowincji już okupowanej nie atakuje się ponownie. NPC bez celu przy granicy nie atakuje.
- Okupacja nie zmienia właściciela. Kończy się aneksją, białym pokojem albo klęską; prowincja, która zmieniła właściciela w trakcie wojny (schizma, inna wojna), przestaje być okupowana i nie wraca do okupacji bez nowej bitwy.
- Pokój wymaga zgody drugiej strony, także między NPC. Warunki: biały pokój albo aneksja okupowanych prowincji (żąda jej tylko atakujący). NPC przyjmuje biały pokój przy zmęczeniu >40, a aneksję przy zmęczeniu >60; NPC bez prowincji przyjmuje każdy pokój.
- Po białym pokoju okupowane prowincje zostają u dotychczasowego właściciela.
- Propozycję pokoju od NPC gracz przyjmuje albo odrzuca w okienku. Bez odpowiedzi nie można zakończyć tury; wygaśnięcie propozycji na początku rozliczenia następnej tury to tylko zabezpieczenie w silniku. Propozycja znika też z końcem wojny i gdy żadna z żądanych prowincji nie jest już okupowana. NPC ponawia ją najwcześniej po 5 turach.
- Klęska (zmęczenie ≥90): zwycięski atakujący dostaje okupowane prowincje, przegrany wybiera jedną z 3 teologii klęski (gracz w okienku, NPC automatycznie: opcja z największym poparciem frakcji). Po klęsce atakującego okupacja przepada.
- Gracz nie może zakończyć tury, dopóki nie wybierze teologii klęski. Zdarzenie nie wygasa.
- Pokonany gracz tylko obserwuje, więc jego religią w sprawach pokoju i klęski rządzą reguły NPC (sama też proponuje pokój). Przyciski pokoju i Soboru Pokojowego są wtedy nieaktywne, z widocznym powodem.
- Powody odmowy (wojna, atak, pokój) są widocznym tekstem, nie tylko podpowiedzią. Aneksja zawsze z polityką „nawracaj”.
- Wymuszony sobór i eksterminacja kleru nie wchodzą do UI.

### Decyzje otwarte (pomiar na prototypie etapu 3, 2026-12-24)

- **Wczesne zwycięstwa agresywnego gracza** — **Rozstrzygnięte, wdrożone w etapie 3b** dla `holy_land` i `zoroastrianism_renaissance` (20 kolejnych tur); Słowianie bez zmian. Pomiar etapu 3: agresor wygrywa już w 23. turze zoroastryzmem (`zoroastrianism_renaissance`: trzecia prowincja), chrześcijaństwem wschodnim i Koptami w strategii „holy” (`holy_land`: jedno cudze święte miejsce). Koptowie w strategii zachłannej wygrywają w turach 52–59, Słowianie w 42. turze. Chrześcijaństwo Zachodnie, religie arabskie i islam w pomiarze nigdy nie wygrały jako agresor.
- **„Cytadela Pustelnicza”** — **Rozstrzygnięte, wdrożone w etapie 3b** (wygrana wojna albo zdobyta prowincja). Pomiar etapu 3: wygrywa w 22. turze także wtedy, gdy Koptowie prowadzą wojnę albo są atakowani.
- **Bonus CB działa po obu stronach** (`compute_army_strength`), więc nie zmienia szansy na wygraną; spór graniczny różni się od innych CB tylko kosztem.
- **Upór się opłaca:** przy równym zmęczeniu klęskę sprawdza się najpierw u atakującego. Gracz, który odrzuca każde żądanie atakującego NPC, doprowadza więc do jego klęski i odzyskuje okupowane prowincje.
- **Sobór Pokojowy nie ma limitu na turę** (25 prestiżu, −30 zmęczenia), więc bogaty gracz przetrzyma każdego NPC.
- **Sojusze są wieczne** — **Rozstrzygnięte, wdrożone w etapie 5b** (sojusz można zerwać). Stan z etapu 3: nic nie ustawia `alliance_active = false`, więc po blokadzie wojny z sojusznikiem sojusz za 20 prestiżu wyklucza wojnę na zawsze.
- **Hodowanie klęsk** — **Rozstrzygnięte, wdrożone w etapie 3b** (wyczerpany gracz nie wypowiada wojen); seria klęsk z równoległych wojen zostaje, patrz następny punkt. Stan po etapie 3: wyczerpany gracz nadal może z UI wypowiadać wojny i zbierać klęski, żeby teologiami klęski przesuwać osie doktryny.
- **`WarManager.is_exhausted` nie widzi trwających wojen:** liczy przyrost zmęczenia tylko z nowej wojny, więc religia może zacząć drugą wojnę, którą przegra z wyczerpania. Gracz, który naraz wypowie wojnę wszystkim sąsiadom, dostaje w jednej turze po klęsce od każdego (do 6 u chrześcijaństwa wschodniego), także po etapie 3b.
- **Zmęczony NPC** może wypowiedzieć wojnę i turę później zaproponować pokój.

### Zauważone w UI etapu 3

- Tekst o urazie (Rewanż) widać także wtedy, gdy przycisk jest ukryty. Przeniesione do etapu 5 (załatwione w etapie 5b).
- Sprawdzenie kosztu misji pomija zniżkę z osi B.
- W zakładce Świat przyciski soboru ekumenicznego i misjonarzy potrafią nic nie zrobić bez komunikatu (wojna między parą; napięcie >85).
- Pasek przewijania w panelu prowincji zasłania liczby presji i krawędzie przycisków.
- „→ Dyplomacja” jest ucięta, dopóki się nie przewinie.
- Automatyczne przewinięcie do wyboru CB chowa nazwę prowincji.
- Potwierdzenie interdyktu ma angielskie „Cancel”/„OK” i domyślny styl. („Anuluj” od etapu 5b; styl bez zmian.)
- Przy „Sojusz” zostaje puste miejsce po ikonie.
- Na własnej prowincji nagłówek „Dostępne akcje:” jest pusty.
- Wiersz wojny ma zawsze ikonę 🔥.

## Etap 3b: poprawki po wojnie gracza

Cztery decyzje użytkownika po pomiarze z etapu 3. Bez strojenia progów.

- **Trwałość zwycięstw:** `holy_land` i `zoroastrianism_renaissance` wymagają, by warunek trwał 20 kolejnych tur. Utrata warunku zeruje licznik.
- **„Cytadela Pustelnicza”:** do warunków dochodzi trwała flaga jak u Słowian: wygrana wojna (ta sama definicja) albo posiadanie prowincji spoza Egiptu, Aleksandrii i Abisynii, które Koptowie mają na starcie. Licznik 20 tur rośnie tylko przy ustawionej fladze. Flaga jest wspólna, więc nazywa się `homeland_secured` (dawniej `groves_secured`).
- **Wyczerpany atakujący:** religia ze zmęczeniem ≥81 (ta sama reguła co u obrońcy) nie wypowiada wojny. Reguła jest wspólna dla gracza i NPC; gracz widzi powód. Klęska nie obniża zmęczenia, więc po niej blokada trwa 10–12 tur pokoju, a po kilku wojnach naraz do 20.
- **Okienko klęski gracza** nie pokazuje nagłówka „Ranking końcowy:” ani pustej listy. Ranking zostaje przy zwycięstwie i limicie tur.

### Pomiar po wdrożeniu (kod końcowy etapu 3b, 2026-12-25)

Agresywny gracz, 5 ziaren na scenariusz, limit 200 tur. „Etap 3” to pomiar sprzed poprawek.

| Scenariusz | Etap 3 | Etap 3b |
|---|---|---|
| zoroastryzm, `greedy` i `holy` | `zoroastrianism_renaissance`, 23 | to samo, tura 42; islam wyeliminowany w turze 27 |
| chrześcijaństwo wschodnie, `greedy` i `holy` | `holy_land`, 23 | to samo, tura 42 |
| Koptowie, `holy` | `holy_land`, 23 | to samo, tura 42 |
| Koptowie, `greedy` | `holy_land`, 52–59 | to samo, tury 71–78 |
| Słowianie, `greedy` i `holy` | `slavic_sacred_groves`, 42 | bez zmian, 42 |
| chrześcijaństwo zachodnie, religie arabskie, `greedy` i `holy` | limit tur, wygrywa chrześcijaństwo wschodnie | bez zmian |
| islam, `greedy` | limit tur, wygrywa chrześcijaństwo wschodnie | bez zmian |
| islam, `holy` | limit tur (3/5), wygrywa zoroastryzm w turach 176 i 194 (2/5) | limit tur (3/5), gracz wyeliminowany w turach 180 i 198 (2/5) |
| Koptowie, `citadel_peace` | `coptic_citadel`, 22 | limit tur, wygrywa chrześcijaństwo wschodnie |
| Koptowie, `citadel_war` | `coptic_citadel`, 22 | limit tur, wygrywa chrześcijaństwo wschodnie |
| Koptowie, `citadel_attacked` | `coptic_citadel`, 22 | `coptic_citadel`, 52–59 |
| Koptowie, `citadel_conquest` (koniec wojen po pierwszej zdobyczy) | — | `coptic_citadel`, 42 |

W `citadel_attacked` napięcie sąsiada jest ustawione ręcznie na 100. Pomiar kończy partię w chwili porażki gracza, więc przy eliminacji nie wiadomo, kto wygrałby później.

Hodowanie klęsk: gracz co turę wypowiada każdą dozwoloną wojnę i odrzuca pokój; 100 tur, jedno ziarno. „Przed blokadą” to pomiar na prototypie.

| Religia | Klęski przed blokadą | Klęski po etapie 3b | Największa seria w jednej turze |
|---|---|---|---|
| islam | 17 (przegrana w turze 44) | 15 | 3 |
| chrześcijaństwo zachodnie | 40 | 7 | 2 |
| chrześcijaństwo wschodnie | 71 | 37 | 6 |
| zoroastryzm | 42 | 8 | 2 |
| Koptowie | 35 | 14 | 2 |
| religie arabskie | 33 | 15 | 3 |
| Słowianie | 35 | 7 | 2 |

### Decyzje otwarte

- **Rozstrzygnięte, wdrożone w etapie 3c.** Stan po etapie 3b: nowe liczniki 20 tur (tak jak dotychczasowe liczniki Cytadeli Pustelniczej, Ziemi Świętych Gajów i pozostałych) nie były widoczne w UI; nagłówek pokazywał tylko hegemonię prestiżu. Gracz nie widział więc, że on albo NPC zbliża się do zwycięstwa.
- **Przeniesione do etapu 5** (razem z interdyktami NPC; załatwione w etapie 5b): usterki Rewanżu w zakładce Świat, w tym przepadanie urazy z chwili klęski przed końcem blokady wyczerpania (opis w „Etap 5: żywy świat”).

## Etap 3c: widoczne liczniki zwycięstw

- **Postęp do zwycięstwa:** nagłówek pokazuje najbliższą wygraną rywala („👑 Za 3 tury wygra: `<nazwa>`”, ostrzegawczo) i własną („👑 Za 12 tur wygrasz”). Podpowiedź wymienia wszystkie rozpoczęte liczniki z `N/M`, liczbą tur i warunkiem; kończy się zdaniami „Gra kończy się przy pierwszej wygranej.” i „Utrata warunku zeruje licznik.”. Warunek hegemonii brzmi: „co najmniej 2-krotność prestiżu drugiej religii w rankingu”. Dopisek „(do tego czasu nie może wygrać: okres ochronny po schizmie)” pojawia się tylko wtedy, gdy turę wygranej wyznacza okres ochronny po schizmie, a nie licznik.
- Obejmuje wszystkie zwycięstwa z licznikiem: dominację (3 tury), hegemonię prestiżu (10), Przyjęcie Islamu (15), Świętą Ziemię, Renesans, Cytadelę i Gaje (po 20) oraz Dharmiczną Trwałość (50; Hinduizmu nie ma w grze). Źródłem jest `VictoryManager.victory_progress_list`; UI nie zna warunków ani progów.
- Liczba tur to liczba kliknięć „Zakończ turę” do wygranej, jeśli warunek się utrzyma. Uwzględnia okres ochronny po schizmie. Postęp znika po końcu gry. Pomijane są religie pokonane, religie, które odpadną przed wygraną, i odliczania, które skończyłyby się po turze 200 (limit partii). Totalna schizma celowo nie ukrywa wpisu.
- **Warunek złamany w trakcie tury** nie usuwa wpisu, bo licznik zeruje się dopiero na koniec tury, a `process_turn` może wcześniej przywrócić warunek (np. stłumienie frakcji obniża prestiż hegemona, a święte miejsca go oddają). Napis brzmi wtedy „👑 Może za 3 tury wygra: `<nazwa>`” albo „👑 Może za 12 tur wygrasz”, a podpowiedź dodaje pod warunkiem: „warunek teraz niespełniony; licznik wyzeruje się na koniec tury, jeśli go nie odzyska” (dla gracza: „nie odzyskasz”). Liczba tur zakłada odzyskanie warunku w tej turze.
- **Pierwszeństwo:** osobno dla rywala i dla gracza wpis ze spełnionym warunkiem wygrywa z niespełnionym, także gdy ten ma mniej tur. Niespełniony trafia do nagłówka tylko, gdy ta strona nie ma spełnionego; wszystkie są w podpowiedzi (spełnione najpierw).
- Gdy gracz i najbliższy rywal mają wygrać w tej samej turze i oba warunki są spełnione, nagłówek zapowiada tylko tego, który wygra naprawdę (rozstrzyga alfabetyczna kolejność ID religii). W pozostałych przypadkach pokazuje oba wpisy, bo nie wiadomo, kto odzyska warunek.

### Decyzje otwarte

- **Zwycięstwa bez licznika** religii obecnych w grze nie mają zapowiedzi: Pełen Kalifat (islam), Pentarchia (chrześcijaństwo wschodnie) i Reformacja Apostolska (chrześcijaństwo zachodnie) następują w turze spełnienia warunku.
- **Liczniki porażki** (eliminacja 5 tur, totalna schizma 2, wasalstwo 20) nie są widoczne w UI.
- **Limit 200 tur** nie ma żadnej zapowiedzi.

## Etap 4: uczeni i idee

Zakładka Wiara: wysłanie uczonych, skrzynka idei z przyjęciem i odrzuceniem. Zasady zatwierdzone przez użytkownika mają pierwszeństwo przed specami 01, 03 i 18. Sobory i edykty zostają bez zmian.

### Uczeni

- Wyprawa kosztuje 10 prestiżu (`SCHOLAR_PRESTIGE_COST`), tyle samo dla każdej religii, także NPC i bez zniżki za Hierarchię.
- Cel: dowolna żywa religia. Gracz ma w drodze najwyżej jedną wyprawę; NPC nie mają limitu.
- Powody odmowy są wspólne dla gracza i NPC (`DoctrineManager.scholar_block_reason`), a gracz widzi je jako tekst: brak wyboru, koniec gry albo klęska gracza, wyprawa w drodze, własna religia, cel pokonany, różnica każdej osi poniżej `IDEA_MIN_AXIS_DIFF`, za mało prestiżu. Odmowa nic nie kosztuje.
- NPC, któremu bramka odmówi wylosowanego celu, w tej turze nikogo nie wysyła. Częstość i losowanie celu zostają bez zmian.
- Przed wysłaniem gracz widzi **przewidywaną** oś i wielkość zmiany. Idea powstaje po powrocie (3 tury) z ówczesnych osi, więc może być inna albo nie powstać. Gdy nie powstanie, gracz dostaje komunikat, który sam zamyka; prestiż nie wraca.
- Klęska celu w trakcie wyprawy nie przerywa jej.

### Idee

- `Idea` ma osobno `recipient_id` i `from_religion_id` (źródło). Dla uczonych źródłem jest religia odwiedzana, dla misjonarzy nadawca. Delta przesuwa odbiorcę w stronę źródła.
- Idee od uczonych i misjonarzy idą jedną drogą do odbiorcy: gracz decyduje w skrzynce, NPC od razu (poparcie frakcji). Pokonany odbiorca nie dostaje idei.
- Obie idee z pary misjonarzy powstają z tych samych osi, przed decyzją NPC. Inaczej NPC, przyjmując swoją, osłabiałby albo kasował ideę gracza.
- Dogmatyzm odbiorcy powyżej 70 osłabia o połowę tylko idee od misjonarzy, nie od uczonych.
- Przyjęcie i odrzucenie są darmowe i nie zużywają akcji doktrynalnej tury. Odrzucenie nie ma skutków dla frakcji (inaczej niż w specu 01).
- Przed przyjęciem gracz widzi zmianę osi i frakcje, które się zdenerwują, czyli te, których rozbieżność względem `baseline_axes` wzrośnie. Przyjęcie nie daje jednorazowego skoku napięcia.
- Wielkość zmiany jest ustalana, gdy idea powstaje, i później się nie zmienia.
- Idea czeka dokładnie 5 tur gracza (`IDEA_LIFETIME_TURNS`), potem przepada. Skrzynka pokazuje, ile tur zostało.
- O nowej idei i o powrocie bez idei informuje poza zakładką kropka i liczba na przycisku „Wiara”.
- Przyjęte źródło trafia do `absorbed_idea_sources`, teraz także u uczonych. Listę czytają tylko warunki zwycięstwa Manicheizmu i Buddyzmu, których nie ma w grze.

### Pomiar po wdrożeniu (kod `6b8e17c`, 2026-12-25)

Bez okna, ziarna 1–10 na wiersz, limit 200 tur, bez strojenia. „Przed” to kod sprzed etapu 4 (przed `be1eb2c`). „Koszt 0” to kod po etapie 4 z tymczasowo wyzerowanym `SCHOLAR_PRESTIGE_COST` (zmiana cofnięta). Bierny gracz nie robi nic; w pozostałych trybach bot co turę daje koncesję frakcji o napięciu >40.

| Pytanie | Przed | Po | Koszt 0 |
|---|---|---|---|
| Bierne chrześcijaństwo wschodnie | limit tur, wygrywa gracz (10/10) | **`prestige_hegemony` gracza, 10/10, tury 131–173** | jak przed |
| Bierne chrześcijaństwo zachodnie | limit tur, wygrywa chrześcijaństwo wschodnie | limit tur, 9/10 wschodnie, 1/10 gracz | jak przed |
| Pozostałe 5 biernych religii | limit tur, wygrywa chrześcijaństwo wschodnie | bez zmian | jak przed |
| Najdłuższa hegemonia dowolnej religii w biernych partiach | 0 tur | 10 (gracz: chrześcijaństwo wschodnie), 1 (gracz: islam), 0 (pozostali gracze) | 0 |
| Religie arabskie, osie „Przyjęcia Islamu” | sobory: nigdy | sobory, uczeni, uczeni z soborami: nigdy (po 10/10) | nigdy |
| Religie arabskie, wynik partii | sobory: limit tur | sobory: limit tur; uczeni: 2/10 `prestige_hegemony` NPC wschodniego (tury 155 i 197); uczeni z soborami: 1/10 (tura 187) | zawsze limit tur |
| Koptowie, oś D ≥ 85 | sobory: od tury 2 | sobory, także z uczonymi: od tury 2; sami uczeni: nigdy | jak po |
| Słowianie, A i B ≤ 30 | od tury 1 | od tury 1 | od tury 1 |

Średni prestiż NPC w turze 101 biernych partii (zakres między religiami gracza):

| Religia jako NPC | Przed | Po |
|---|---|---|
| chrześcijaństwo wschodnie | 978–984 | 874–884 |
| chrześcijaństwo zachodnie | 733–755 | 605–638 |
| zoroastryzm | 595–616 | 483–525 |
| Słowianie | 417 | 264 |
| Koptowie | 322–344 | 184–216 |
| religie arabskie | 305–333 | 155–180 |
| islam | 284–300 | 146–161 |

Prestiż biernego gracza się nie zmienia (chrześcijaństwo wschodnie: 1050 przed i po). Przy koszcie 0 wyniki i prestiż we wszystkich biernych partiach są identyczne jak przed etapem 4.

Czego pomiar nie pokazuje:

- **Koptowie i Słowianie:** bot wysyła uczonych tylko wtedy, gdy przewidywana idea zbliża do progu. U Koptów żaden cel tego nie dawał, a Słowianie spełniają osie od początku, więc bot nikogo nie wysłał. Wpływ uczonych na te dwa warunki nie jest zmierzony.
- **Religie arabskie:** „nigdy” dotyczy tego bota. Przyjmuje on idee od razu, kończy prawie bez prestiżu i doprowadza do schizm, a „Przyjęcie Islamu” wymaga kompletu frakcji.

Kumulacja (AI bez uczonych i wojen, gracz przyjmuje dwie idee od uczonych i zwołuje sobór w jednej turze, 40 z 42 par gracz–cel; chrześcijaństwo zachodnie i wschodnie są zbyt podobne, więc w żadną stronę idea nie powstaje): najwięcej **26,0** punktu na jednej osi, najmniej 16,0.

### Decyzje otwarte

- **Hegemonia przez koszt uczonych NPC (niestrojone):** NPC płacą 10 prestiżu za każdą wyprawę, a bierny gracz nie płaci nic. Chrześcijaństwo wschodnie osiąga więc dwukrotność prestiżu drugiej religii bez żadnej akcji gracza i wygrywa przed limitem tur. Jako NPC też czasem tak wygrywa (3 z 20 partii religii arabskich z uczonymi). Przyczyna jest wyodrębniona pomiarem: przy koszcie 0 i reszcie etapu 4 bez zmian nie ma ani jednej tury hegemonii. Wcześniejszy prototyp tego nie wykrył, bo grał tylko 100 tur. Do decyzji: koszt dla NPC, częstość ich wypraw albo próg hegemonii. Decyzja z 25.12.2026: etap 4 scalony bez zmian, sprawa odłożona do strojenia w etapie 9.
- **Kumulacja idei (limitu nie ma):** wyprawa trwa 3 tury, a idea czeka 5, więc gracz może przyjąć w jednej turze dwie idee od uczonych i zwołać sobór: do 8 + 8 + 10 = 26 punktów na jednej osi, co potwierdził pomiar. Misjonarze nie mają limitu, więc każda ich para (10 prestiżu, 8 przy Hierarchii >60) dokłada do 8 punktów; tego pomiar nie obejmuje.
- **Przestrzelenie źródła:** idee czekające razem liczą się od tych samych osi (każda najwyżej 0,3 różnicy), więc cztery przyjęte naraz, albo mniej razem z soborem, mogą przesunąć odbiorcę poza źródło. Pomiar kumulacji: dwie idee z soborem przestrzeliły źródło w 16 z 40 kierunków, czyli zawsze, gdy różnica była mniejsza niż 25. Przy różnicy 10 przesuwają o 16 (6 za źródło, np. islam i zoroastryzm na osi A), przy 15 o 19 (4 za źródło), przy 20 o 22 (2 za źródło).
- **Napięcie na karcie idei:** „Zdenerwuje: Reformatorzy (napięcie +1.2/turę)” to całe tempo wzrostu napięcia frakcji po zmianie, a nie przyrost wywołany ideą. Gdy frakcja już wcześniej się burzyła, liczba zawyża wpływ idei. Sprawdzone w kodzie: `per_turn` w `DoctrineManager.preview_shift`, wyświetlane w `IdeaCard._angered_text`; podgląd soborów i edyktów korzysta z tej samej wartości.
- **Zaokrąglenie na karcie idei:** oś jest pokazana w liczbach całkowitych, a zmiana z dokładnością do 0,1, więc karta potrafi napisać „o 4.5 (oś B: 80 → 76)”. Widziane w prawdziwym oknie, w zwykłej partii.

## Etap 5a: żywy świat

Zatwierdzone 25.12.2026, uzupełnione tego samego dnia o rozstrzygnięcia z planu. Liczby to wartości startowe, bez strojenia; wynik po wdrożeniu jest w „Pomiar po wdrożeniu”.

### Kaznodzieje

- W panelu obcej prowincji sąsiadującej z prowincją gracza jest akcja `Wyślij kaznodziejów` za 20 prestiżu. Nie wymaga zaufania. Dzisiejsza misja wymiany idei zostaje bez zmian.
- Misja trwa 6 tur i dodaje 8 presji na turę. Najwyżej 2 misje gracza w drodze i najwyżej jedna na prowincję z jednej religii.
- Zablokowana wobec religii, z którą trwa wojna albo sojusz.
- Wysłanie podnosi napięcie militarne z właścicielem prowincji o 10.
- Bramka działa przy wysyłaniu: późniejsza wojna albo sojusz nie przerywa misji w drodze. Misja kończy się wcześniej, gdy wysyłający został pokonany albo sam przejął prowincję.
- Przycisk jest ostatni w panelu prowincji, pod `→ Dyplomacja`.

### Nawrócenie

- Presja bierna zatrzymuje się na 50. Powyżej 50 podnoszą ją tylko kaznodzieje.
- Presja powyżej 85 przez 3 kolejne tury zmienia właściciela prowincji. Bez losowania (świadome odstępstwo od spec 04), żeby wynik dało się przewidzieć.
- Bez aktywnej misji presja powyżej 50 spada o 2 na turę.
- Ostatniej prowincji religii nie da się nawrócić. Bramka odmawia też wysłania tam kaznodziejów i podaje powód. Dopóki prowincja jest ostatnia, licznik tur nawrócenia nie rośnie.
- Nawrócona prowincja liczy się jako zdobyta, także dla Słowian i Cytadeli Pustelniczej.
- Przy każdej zmianie właściciela (nawrócenie, aneksja, schizma) presja byłego właściciela spada do najwyżej 50, a liczniki nawrócenia się zerują.
- Religie spoza gry i pokonane nie nawracają i nie są zagrożeniem.
- Misje, spadek presji, obrona NPC i nawrócenie są rozliczane zaraz po schizmach, żeby prognoza schizmy pozostała prawdziwa.

### Obrona

Dostępna dla właściciela, gdy obca presja przekracza 50. Jedna reakcja na prowincję na turę.

| Reakcja | Koszt | Skutek |
|---|---|---|
| `Stłum` | 15 prestiżu | presja −25, misja przerwana, napięcie militarne +10 |
| `Dialoguj` | 5 prestiżu | presja −10, oś C obrońcy o 2 w stronę Synkretyzmu (może zdenerwować frakcję) |
| `Ignoruj` | brak | zamyka ostrzeżenie; przekroczenie 85 kasuje zignorowanie na stałe (także po późniejszym spadku poniżej 85), a spadek do 50 sprawia, że następne przekroczenie 50 ostrzega od nowa |

Reakcja dotyczy najsilniejszej obcej presji. `Ignoruj` nie zużywa reakcji tury.

### NPC

- Te same zasady i koszty co gracz. Najwyżej 1 misja w drodze.
- Wysyłają z szansą 15% na turę przy prestiżu co najmniej 50, do dozwolonej prowincji, w której mają już największą presję. Pokonane nie wysyłają i nie bronią się.
- Bronią się od presji 70, ale reagują tylko z **szansą 25% na turę** (osobno dla każdej zagrożonej prowincji): `Stłum`, jeśli ich stać, inaczej `Dialoguj`. Przy reakcji co turę prawie nie dało się ich nawrócić. Gracza ta szansa nie dotyczy.

### Pierwsze 20 tur

- NPC nie wypowiadają wojen i nie wysyłają kaznodziejów. Gracz może jedno i drugie.
- **Agresja gracza zdejmuje tę ochronę, ale tylko dla zaatakowanej religii.** Od etapu 5b agresją jest też udany interdykt gracza (patrz „Etap 5b”). Gdy gracz wypowie wojnę religii X albo wyśle kaznodziejów do jej prowincji, X może od tej chwili wysyłać kaznodziejów do gracza i wypowiedzieć mu wojnę. Wojna nadal wymaga progu napięcia i pozostałych bramek.
- X nie dostaje swobody wobec nikogo innego, a żadna inna religia nie dostaje jej wcale.
- Zgoda zostaje po końcu wojny i misji, a znika dopiero z nową grą. Religia powstała ze schizmy X jej nie dziedziczy.
- Gracz jest o tym uprzedzany jednym zdaniem przy `Wyślij kaznodziejów` i na liście casus belli. Zdanie widać tylko do tury 20 i tylko dopóki ta religia nie została jeszcze zaatakowana.
- Liczy się tylko udane działanie. Reakcje obronne gracza (`Stłum`, `Dialoguj`) nie są agresją.

### Relacje startowe

- Napięcie militarne, zaufanie teologiczne i współpraca ekonomiczna ze spec 05 §4 w pliku w `data/`, dla 7 grywalnych religii. Pary bez wartości dostają 20/20/20.
- Wartości startowe zostają bez strojenia. Religie powstałe ze schizmy zaczynają bez relacji (0/0/0).
- Dotychczasowe mechanizmy relacji działają bez zmian.

### Podsumowanie tury

- Po `Zakończ turę` jedno okienko z tym, co dotyczy gracza: kaznodzieje na jego ziemi, nawrócenia, wojny i propozycje pokoju, schizmy, powroty uczonych, bunty wasali.
- Osobna krótka sekcja świata: kto komu wypowiedział wojnę, która prowincja zmieniła właściciela, kto się rozpadł.
- Gdy nic się nie wydarzyło, okienko się nie pojawia.
- Okienka decyzji wojennych mają pierwszeństwo. Po końcu gry i po porażce gracza podsumowania nie ma.
- Wymienia też koniec wojny, aneksję i wypędzenie kaznodziejów gracza, ale nie to, co gracz sam zrobił między turami.
- Po każdym `Zakończ turę` kliknięcia i klawisze są ignorowane przez 0,4 s, także po turze bez okienka.

### Testy i pomiar

- Test z etapu 1 zmienia asercję na: żadna bierna partia nie kończy się przed turą 40.
- Przed zmianami i po nich pomiar 7 religii na 200 turach: wyniki, liczba nawróceń, pierwsze wojny.
- Okno 1280x720 jak w poprzednich etapach.

### Pomiar po wdrożeniu (kod `a9a755e`, 2026-12-25; późniejsza zmiana `45ec0b3` dotyczy tylko UI)

Bez okna, ziarna 1–10 na wiersz, limit 200 tur, bez strojenia. „Przed” to kod sprzed etapu 5a. Bierny gracz nie robi nic. Bot „kaznodzieje” co turę tłumi zagrożenia w swoich prowincjach i utrzymuje dozwolone misje. **Żadna z 70 biernych partii nie kończy się przed turą 40** (najkrótsza: 48).

| Bierny gracz | Wynik przed | Tury przed | Wynik po | Tury po (mediana) |
|---|---|---|---|---|
| islam | wschodnie, limit tur 10/10 | 200 | Słowianie 8, zoroastryzm 2 | 48–76 (54,5) |
| chrześcijaństwo zachodnie | limit tur: wschodnie 9, gracz 1 | 200 | zoroastryzm 6, Słowianie 3, Koptowie 1 | 49–74 (54,5) |
| chrześcijaństwo wschodnie | hegemonia gracza 10/10 | 131–173 | Słowianie 6, zoroastryzm 4 | 48–56 (51,5) |
| zoroastryzm | wschodnie, limit tur 10/10 | 200 | Słowianie 9, Koptowie 1 | 52–88 (61,5) |
| Koptowie | wschodnie, limit tur 10/10 | 200 | Słowianie 7, zoroastryzm 2, wschodnie 1 | 49–167 (60,5) |
| religie arabskie | wschodnie, limit tur 10/10 | 200 | Słowianie 7, zoroastryzm 2, wschodnie 1 | 48–95 (56,5) |
| Słowianie | wschodnie, limit tur 10/10 | 200 | zoroastryzm 7, Koptowie 2, wschodnie 1 | 49–111 (80) |

- **Bierny gracz po zmianach nie wygrywa ani razu** (przed: 11 z 70).
- **Czym wygrywają NPC:** Słowianie przez „Ziemię Świętych Gajów” (`slavic_sacred_groves`, 40 z 60 biernych partii, w których są NPC), zoroastryzm przez `zoroastrianism_renaissance` (23 z 60), Koptowie i chrześcijaństwo wschodnie przez `holy_land`.
- **Nawrócenia w biernych partiach:** 401 (przed: 0), czyli 5,7 na partię, pierwsze w turach 28–41. Tracą: chrześcijaństwo wschodnie 246, Koptowie 63, religie arabskie 40, islam 29, zoroastryzm 19, zachodnie 4, Słowianie 0.
- **Pierwsze wojny w biernych partiach:** tury 29–104; w 16 z 70 partii nie ma żadnej (prototyp: 32–71 i 14).
- **Bot „kaznodzieje”:** zdobywa prowincję w 52 z 70 partii (prototyp: 60); islam 0 z 10, pozostali 7–10. Pierwsza wojna przed turą 21 w 68 z 70 partii. Islam odpada w 10 z 10, w turach 20–24 (prototyp: 8). Religie arabskie odpadają w 5 z 10. Przed turą 40 kończy się 25 z 70 partii (prototyp: 22).
- **Średni prestiż NPC w turze 41 biernych partii** (zakres między religiami gracza):

| Religia jako NPC | Przed | Po |
|---|---|---|
| chrześcijaństwo wschodnie | 632–638 | 524–559 |
| chrześcijaństwo zachodnie | 570–580 | 525–535 |
| zoroastryzm | 413–432 | 379–395 |
| Koptowie | 246–260 | 194–218 |
| religie arabskie | 201–206 | 130–155 |
| Słowianie | 183 | 130–159 |
| islam | 254–257 | 185–195 |

  NPC nie wydają więc wszystkiego na misje i tłumienie.
- **Jak często po turze 20 pojawia się podsumowanie** (bierny gracz): od 11% tur (islam) do 42% (chrześcijaństwo wschodnie, gdzie 37% tur ma sprawy gracza). Do tury 20 włącznie ani razu.

Czego pomiar nie pokazuje: balansu przy graczu, który prowadzi wojny, dialoguje, przyjmuje idee albo łagodzi frakcje; oba boty tego nie robią.

### Decyzje otwarte

- **Krótkie partie (do strojenia w etapie 9):** bierna gra kończy się zwykle w turach 48–90, przed zmianami trwała do limitu 200 (chrześcijaństwo wschodnie: 131–173).
- **Islam przy agresywnej grze od tury 1:** startuje z wysokim napięciem wobec sąsiadów i jedną prowincją; bot wysyłający kaznodziejów dostaje wojnę w turach 1–6 i odpada w 10 z 10 partii.
- **Widoczność zagrożenia:** węzeł mapy barwi się dopiero od presji 61, a licznik na zakładce „Mapa” liczy już od presji powyżej 50.
- **Przycisk kaznodziejów przy 1280x720:** po otwarciu panelu z ostrzeżeniem o utracie ochrony przycisk jest poza widokiem i wymaga przewinięcia.
- **Test zależny od liczby klatek:** `test_war_decision_dialog::test_keys_do_nothing_right_after_a_decision` (starszy niż etap 5a) padał przy `--max-fps 15`.
- **Wasal i koalicjant:** bramka kaznodziejów nie sprawdza zależności wasalnej ani koalicji, więc wasal albo koalicjant może nawracać prowincje patrona lub partnera.
- **Koniec misji bez nawrócenia:** misja, której minął czas, nie daje żadnego zdarzenia (wypędzenie przez `Stłum` daje).
- **Dwie religie powyżej 85:** panel prowincji pokazuje tylko silniejszą.

### Poza zakresem

Etap 5b, strojenie balansu, pozostałe progi presji ze spec 04 (kryzys prowincji, ubytek ludności) i wskaźnik presji geograficznej.

## Etap 5b: interdykty, sojusz i wasalstwo

Zakres: pozycje 1–3 i 20 z listy mechanik poniżej oraz sprzątanie UI. Liczby to wartości startowe, strojone na końcu. Hegemonia przez koszt uczonych przeszła do strojenia balansu.

### Interdykty NPC

- Powód: na ziemi NPC działają kaznodzieje danej religii albo NPC zakończył z nią wojnę w ostatnich 10 turach; do tego napięcie z nią co najmniej 50.
- Mając powód i 15 prestiżu, NPC rzuca interdykt z szansą 25% na turę.
- Tę samą religię ten sam autor, gracz i NPC, potępia ponownie najwcześniej po 10 turach: po interdykcie w turze T od tury T+10. Przycisk gracza jest do tego czasu nieaktywny i podaje pierwszą dozwoloną turę. Innych celów limit nie dotyczy.
- NPC nie potępia własnego sojusznika, patrona ani wasala, ani religii, z którą właśnie prowadzi wojnę. Gracza to nie wiąże.
- Religii, która już przegrała, nie może potępić nikt, także gracz; UI podaje powód.
- Przez pierwsze 20 tur (`TurnManager.NPC_GRACE_TURNS`) NPC nie rzucają interdyktów, z wyjątkiem religii sprowokowanej przez gracza, i tylko przeciw niemu.
- Interdykt gracza prowokuje tak samo jak wojna i kaznodzieje: potępiona religia traci wobec niego ochronę pierwszych 20 tur. Okno potwierdzenia ostrzega o tym, dopóki ochrona działa. Dołączenie do cudzego potępienia nie prowokuje.

### Skutki i przyłączanie

- Napięcie +20 i zaufanie teologiczne −25, jak dotąd.
- Wskaźnik zagrożenia potępionego +15 przez 10 tur (od etapu 7b wskaźnika nie ma, a potępienie jest powodem do zwołania koalicji).
- „Dołącz do potępienia”: NPC z napięciem co najmniej 50 z potępionym dołącza sam, chyba że potępiony jest jego sojusznikiem, patronem albo wasalem. Gracz na tych samych warunkach (napięcie co najmniej 50, brak sojuszu, patronatu i wasalstwa z potępionym) dostaje po turze propozycję `Dołącz` / `Nie`.
- Dołączający zyskuje 5 prestiżu i +10 napięcia z potępionym.

### Rewanż

- Potępiony (gracz i NPC) ma przez 10 pełnych tur po turze interdyktu T, czyli do tury T+10 włącznie, CB Rewanż przeciw autorowi interdyktu, bez warunku doktryny (odstępstwo od spec 03, który wymaga Ekskluzywizmu powyżej 70; żadna religia startowa go nie spełnia). Dołączający nie dają Rewanżu.
- Nowy interdykt zastępuje poprzednią urazę.
- NPC używa Rewanżu na zwykłych zasadach wypowiadania wojny: wspólna granica, napięcie co najmniej 70, szansa 20% na turę, pierwszy dostępny CB, a od etapu 7b także co najmniej 35% szansy wygranej w najlepszym ataku. CB z osi doktryn są na liście wcześniej, więc islam i Chrześcijaństwo Zachodnie przy osiach startowych wybiorą nawrócenie mieczem.
- Interdykt przeciw graczowi pokazuje podsumowanie tury.
- Naprawa zakładki Świat:
  - ramka, przycisk i powód blokady wynikają z `WarManager.declare_block_reason`, z tekstami wspólnymi z panelem prowincji (przed etapem 5b przy blokadzie przycisk znikał bez powodu, a ramka nadal pisała, że Rewanż jest dostępny);
  - „dostępne do tury N” pokazuje faktyczną ostatnią turę (`interdict_grievance_until` = T+11 jest granicą wyłączną);
  - tekst nie sugeruje, że blokadę wyczerpania wystarczy przeczekać: trwa dłużej niż okno Rewanżu.

### Zerwanie sojuszu

- Przycisk w zakładce Świat, z potwierdzeniem.
- Zrywający traci 10 prestiżu (nie poniżej zera), napięcie z byłym sojusznikiem +20.
- Bez karencji: wojnę można wypowiedzieć w tej samej turze.

### Wyjście z wasalstwa

- Wasal: `Wypowiedz zwierzchnictwo`, −10 prestiżu (nie poniżej zera), napięcie z patronem +30, bez karencji. Licznik porażki od wasalstwa się zeruje.
- Patron: `Zwolnij wasala`, bez kosztu, napięcie −10.
- W etapie 5b: premia za przyjęcie zwierzchnictwa (+20 prestiżu patrona i +20 współpracy ekonomicznej) oraz spadek napięcia po zwolnieniu należały się raz na parę religii i odnawiały się po 10 turach od tury, w której dany bonus ostatnio przyznano (każdy liczony osobno). Przed odnowieniem przyjęcie i zwolnienie działały, ale bez bonusu, i nie przesuwały terminu. UI mówiło o tym przed kliknięciem. Od etapu 6b zastępuje to 10 tur przerwy w patronacie.
- Obie akcje z potwierdzeniem. NPC nie zrywają sojuszy ani nie zwalniają wasali przed etapem 6.

### Sprzątanie UI

- Z zakładki Wiara znikają akcje progowe doktryn, których nie da się użyć.
- Z nagłówka i panelu prowincji znikają złoto, żywność i zasoby; silnik je zachowuje.

### Testy i sprawdzenie

- Test biernej partii nadal wymaga, żeby żadna nie kończyła się przed turą 40.
- Pomiar 70 partii przed zmianami i po nich, z liczbą interdyktów; bez strojenia progów.
- Okno 1280x720.

### Pomiar po wdrożeniu (kod `d66be65`, 2026-12-26; późniejsze zmiany dotyczą tylko UI)

Bez okna, bierny gracz, ziarna 1–10 na wiersz, limit 200 tur, bez strojenia. „Przed” to kod sprzed etapu 5b. **Żadna z 70 partii nie kończy się przed turą 40** (najkrótsza: 48, tak samo jak przed).

| Bierny gracz | Wynik przed | Tury przed (mediana) | Wynik po | Tury po (mediana) | Interdykty | Wojny przed → po |
|---|---|---|---|---|---|---|
| islam | Słowianie 8, zoroastryzm 2 | 48–76 (54,5) | Słowianie 8, zoroastryzm 1, wschodnie 1 | 48–99 (54,5) | 36 | 10 → 19 |
| chrześcijaństwo zachodnie | zoroastryzm 6, Słowianie 3, Koptowie 1 | 49–74 (54,5) | Słowianie 7, zoroastryzm 3 | 51–86 (60,5) | 85 | 26 → 71 |
| chrześcijaństwo wschodnie | Słowianie 6, zoroastryzm 4 | 48–56 (51,5) | Słowianie 7, zoroastryzm 3 | 48–65 (50,5) | 26 | 7 → 15 |
| zoroastryzm | Słowianie 9, Koptowie 1 | 52–88 (61,5) | Słowianie 9, Koptowie 1 | 51–83 (64) | 65 | 30 → 43 |
| Koptowie | Słowianie 7, zoroastryzm 2, wschodnie 1 | 49–167 (60,5) | Słowianie 7, zoroastryzm 2, wschodnie 1 | 51–93 (59) | 55 | 52 → 47 |
| religie arabskie | Słowianie 7, zoroastryzm 2, wschodnie 1 | 48–95 (56,5) | Słowianie 6, zoroastryzm 3, Koptowie 1 | 48–73 (59) | 57 | 24 → 34 |
| Słowianie | zoroastryzm 7, Koptowie 2, wschodnie 1 | 49–111 (80) | zoroastryzm 8, Koptowie 1, wschodnie 1 | 49–115 (66) | 84 | 21 → 77 |
| **Razem** | Słowianie 40, zoroastryzm 23, Koptowie 4, wschodnie 3 | 48–167 (58) | Słowianie 44, zoroastryzm 20, Koptowie 3, wschodnie 3 | 48–115 (58,5) | 408 | 170 → 306 |

- **Interdykty:** 408, średnio 5,8 na partię (od 0 do 21); w 6 partiach nie ma żadnego. Pierwszy pada w turach 23–74 (mediana 29,5), nigdy przed turą 21.
- **Przeciw biernemu graczowi nie padł żaden.** Gracz nie wysyła kaznodziejów i żaden NPC nie wypowiedział mu wojny, więc w żadnej z 2876 rozliczonych tur po turze 20 nikt nie miał powodu (policzone osobnym przebiegiem tych samych partii).
- **Dołączenia:** 342 między NPC. Gracz dostał 12 propozycji, najwyżej jedną na partię: 6 jako zoroastryzm i 6 jako religie arabskie. To 12 tur z 2876, więc okienko nie jest uciążliwe.
- **Wojny:** 306 zamiast 170, w tym 61 z Rewanżu (w 38 partiach). Hipoteza, niezmierzona: resztę wzrostu daje napięcie z interdyktów i dołączeń.
- **Koalicje:** 5, w pięciu różnych partiach (przed: 0).

Czego pomiar nie pokazuje: jak często NPC potępiają gracza, który wysyła kaznodziejów albo prowadzi wojny. W prawdziwym oknie taki interdykt sprawdzono tylko po ręcznym ustawieniu powodu.

### Rozstrzygnięcia z wdrożenia

- **Potępienie samo nie tworzy koalicji** (nieaktualne od etapu 7b)**:** `evaluate_coalitions` patrzy tylko na religie prowadzące wojnę zaczepną. Potępiony z dwiema takimi wojnami ma wskaźnik 20 + 20 + 15 = 55, więc koalicja może powstać przy dwóch zamiast trzech.
- **Wspólna koalicja nadal blokuje wojnę** po zerwaniu sojuszu i po wyjściu z wasalstwa. Wasal, który dołączył do koalicji za patronem, zostaje w niej po rozstaniu (do etapu 7b; teraz do koalicji wchodzi się tylko przez zwołanie albo zaproszenie).
- **Ramka Rewanżu przy wyczerpaniu** podaje termin raz, w zdaniu „Rewanż i tak wygaśnie po turze N”. Przy innych blokadach termin jest na początku. To poprawka po obejrzeniu okna.
- **Okno potwierdzenia** ma przycisk „Anuluj” zamiast „Cancel”.
- **Do strojenia w etapie 9:**
  - (nieaktualne od etapu 7b: wskaźnika zagrożenia nie ma) +15 zagrożenia podtrzymuje istniejącą koalicję już przy jednej wojnie zaczepnej (20 + 15 = 35, a próg rozpadu to 30);
  - przyjmowanie i zwalnianie wasala daje za darmo +20 prestiżu patrona i +20 ekonomii, od etapu 6b najwyżej raz na 10 tur na parę (`VASSALAGE_REPEAT_TURNS`, liczone od rozstania), o ile bramka `suzerainty_block_reason` pozwala;
  - wypowiedzenie zwierzchnictwa zeruje licznik porażki za 10 prestiżu i +30 napięcia. Od etapu 6b do tego samego patrona można wrócić dopiero po 10 turach, ale do innego od razu.
- **Do etapu 8:** trzy opisy cech w `UIConstants.TRAIT_INFO` nadal mówią o złocie albo żywności, które zniknęły z UI: `diaspora`, `dharma_and_varna` i `blood_and_soil`. W grze widać tylko ostatni (Słowianie), bo dwie pierwsze cechy mają religie spoza gry.
- **Do zrobienia w etapie 6 (decyzja użytkownika):** nie można wypowiedzieć wojny religii, która już przegrała. Przed etapem 6a bramka `WarManager.declare_block_reason` tego nie sprawdzała, więc Rewanż wobec autora, który odpadł, pozostawał dostępny (zrobione w 6a).
- **Akcje progowe doktryn:** `DoctrineManager.available_threshold_actions` i `AXIS_THRESHOLDS` wołają dziś tylko testy; silnik zostawia je celowo.
- **Do sprawdzenia w etapie 9:** w symulacji z losowym, bardzo agresywnym graczem islam przegrał we wszystkich 15 partiach, średnio około tury 13 (prestiż gracza był sztucznie podnoszony, udziału interdyktu nie wydzielono).

### Poza zakresem

Dyplomacja NPC (etap 6), sojusze obronne i kontratak (etap 7), cechy religii (etap 8), zapowiedzi i strojenie (etap 9).

## Etap 6: dyplomacja NPC, zgoda i drobne reguły

Zakres: pozycje 8, 9 i 13 z listy mechanik oraz blokada wojny z religią, która przegrała. Dwa plany: **6a** (zasady i zgoda; korzysta z nich gracz) i **6b** (inicjatywa NPC). Po każdym gra jest grywalna. Liczby to wartości startowe, strojone w etapie 9.

### 6a: zgoda NPC

Zgoda jest deterministyczna. UI przed kliknięciem pokazuje, czy NPC się zgodzi i czego brakuje. Te same bramki obowiązują gracza i NPC.

- **Sojusz:** napięcie poniżej 50, brak wojny między stronami i jedno z trzech: zaufanie co najmniej 50, współpraca ekonomiczna co najmniej 60 albo zaufanie co najmniej 35 przy wspólnym wrogu. Wspólny wróg to trzecia religia, która nie przegrała i z którą obie strony mają napięcie co najmniej 50. Zostaje blokada: Ekskluzywizm proponującego powyżej 80 przy Synkretyzmie partnera powyżej 60.
- **NPC jako wasal:** dotychczasowe warunki (zaufanie powyżej 40, Dogmatyzm klienta poniżej 80, brak innego patrona, brak wojny między stronami), a do tego patron ma co najmniej dwa razy więcej prowincji i klient jest zagrożony przez kogoś innego niż patron: toczy z nim wojnę albo ma z nim napięcie co najmniej 70.
- **NPC jako patron:** dotychczasowe warunki i napięcie z klientem poniżej 50.
- Od etapu 7b sojusz i patronat wymagają też, żeby żadna ze stron nie wspierała wroga drugiej w wojnie ani nie należała do koalicji przeciw niej (kod `opposed`).
- Nikt nie może zostać patronem własnego patrona.
- Gracz sam decyduje o sobie: warunki interesu (przewaga patrona, zagrożenie) dotyczą tylko klienta NPC, a próg napięcia tylko patrona NPC.

### 6a: koszt i kontakt

- Kontakt: wspólna granica albo jedna prowincja pomiędzy. Bez kontaktu sojusz, misjonarze i sobór ekumeniczny kosztują 1,5 raza więcej prestiżu. Dyplomacja działa z każdym (decyzja użytkownika; odstępstwo od spec 04, który bez kontaktu ją blokuje).
- Patronat nie ma kosztu, więc kontakt go nie dotyczy. Koszt interdyktu się nie zmienia.
- Zniżka 20% za Hierarchię powyżej 60 obejmuje też sojusz (spec 03).
- Na starcie kontakt ma 11 z 21 par: 9 przez granicę, 2 przez jedną prowincję (islam–Koptowie, arabskie–zoroastryzm); od etapu 9b-2 jest ich 12, doszły Religie Arabskie i Chrześcijaństwo Wschodnie przez jedną prowincję. Chrześcijaństwo Zachodnie i Słowianie mają kontakt tylko ze Wschodnim.

### 6a: sobór ekumeniczny

- Zwołujący wybiera oś; obie religie przesuwają się na niej ku sobie o 3–8 punktów, każda najwyżej o połowę różnicy. Oś z różnicą mniejszą niż 6 jest niedostępna.
- Progi: zaufanie powyżej 40 (było: powyżej 60) i Synkretyzm zwołującego co najmniej 35 (było: powyżej 40). Dotychczasowa blokada przy wojnie między stronami zostaje.
- Zgoda NPC: napięcie poniżej 50, a jego przesunięcie nie jest wbrew przewadze jego frakcji (wynik ważony wpływami co najmniej 0).
- Zwołujący płaci 30 prestiżu, potem obie strony zyskują po 15. Zaufanie +15 (z dotychczasowym modyfikatorem), napięcie −10.
- Ta sama para najwyżej raz na 10 tur, niezależnie od tego, kto zwołuje.

### 6a: misjonarze

Bez zgody drugiej strony. Najwyżej 3 wymiany w toku na religię (od etapu 6b liczą się tylko wymiany wysłane) i jedna w toku na parę.

### 6a: prestiż za wojnę i pokój

- Atakujący, który zaanektował prowincje: +20 i +10 za każdą prowincję, razem najwyżej 50.
- Obrońca, który po bitwie niczego nie stracił: +20. Definicja wygranej obrony jak przy `homeland_secured`. Od etapu 7a obrońca, który zaanektował, dostaje zamiast tego nagrodę zwycięzcy; patrz 7a, pokój i wynik wojny.
- Strona, która straciła prowincje: −15 (nie poniżej zera).
- Po 10 kolejnych turach bez wojny: +2 na turę, dopóki trwa pokój.
- Podsumowanie tury pokazuje nagrody i straty z wojny.

### 6a: religie, które przegrały

Nie można wypowiedzieć im wojny ani prowadzić z nimi dyplomacji; UI podaje powód. Dotyczy to gracza i NPC.

### 6a: pomiar po wdrożeniu (kod `50f23d2`, 2026-12-26)

Bez okna, bierny gracz, 7 religii × 10 ziaren, limit 200 tur, bez strojenia. „Przed” to kod sprzed etapu 6a. **Żadna z 70 partii nie kończy się przed turą 40** (najkrótsza: 48, tak samo jak przed).

| | Przed | Po |
|---|---|---|
| najwcześniejszy koniec | tura 48 | tura 48 |
| mediana / najpóźniejszy koniec | 58,5 / 115 | 58,5 / 123 |
| Ziemia Świętych Gajów (Słowianie) | 44 | 44 |
| odrodzenie Zoroastryzmu | 20 | 21 |
| Ziemia Święta (Bizancjum / Koptowie) | 3 / 3 | 2 / 3 |
| wojny na partię (rozpoczęte / zakończone) | 4,4 / 3,6 | 4,0 / 3,1 |
| interdykty / koalicje na partię | 5,8 / 0,1 | 5,9 / 0,1 |
| prestiż za wojny na partię (zyski / straty) | – | +58,3 / −17,2 |
| średni prestiż NPC na końcu | 255 | 338 |

Wojny między NPC nie używają jeszcze zgody, więc różnice pochodzą tylko z prestiżu i z blokady wojny z pokonanymi.

### 6a: rozstrzygnięcia z wdrożenia

Decyzje użytkownika (przyjęte 2026-12-26):

- **Wielkość przesunięcia w soborze:** zawsze najwięcej, ile wolno, czyli połowa różnicy, najwyżej 8 (różnica 6 → 3, 16 i więcej → 8). Gracz wybiera tylko oś.
- **Pokój od startu gry:** początek gry liczy się jak początek pokoju, więc od tury 11 premię dostaje każdy, kto nie walczy, także bierny gracz.
- **Klęska obrońcy ze zmęczenia, gdy atakujący niczego nie okupuje:** nikt nic nie dostaje i nie traci. Atakujący ma zapisaną wygraną wojnę (`homeland_secured`), jeśli doszło do bitwy, ale bez aneksji nie ma premii +20.

Przyjęte tam, gdzie spec milczy albo jest nieścisły:

- **Sojusz nie ma osobnej zgody NPC.** Wszystkie jego warunki dotyczą pary, więc obowiązują obie strony, także gdy proponuje NPC, a odpowiada gracz (6b).
- **Napięcie powyżej 85 blokuje sobór tylko wtedy, gdy odpowiada gracz.** NPC odmawia już od 50, a graczowi zostaje dotychczasowa twarda granica.
- **Sobór „raz na 10 tur”:** po soborze w turze T następny od T+10, jak przy interdykcie. Termin trzyma `RelationState.council_turn`, jedno na parę.
- **Klient NPC jest „zagrożony” także wtedy, gdy sam zaczął wojnę.** Religia, która przegrała, nikomu nie zagraża i nie jest wspólnym wrogiem.
- **Pętla patronatu** jest sprawdzana przez cały łańcuch: A nie podda się B, jeśli B podlega A choćby pośrednio. Od etapu 6b religia, która ma patrona, w ogóle nie przyjmuje wasali (`patron_is_vassal`).
- **Misjonarze podczas wojny** pozostają dozwoleni (napięcie do 85).
- **Religie, które przegrały:** zablokowane jest wypowiedzenie wojny, sojusz, sobór, misjonarze, wasalstwo, sobór wasalski i interdykt. Dozwolone zostaje wychodzenie z istniejących więzi (zerwanie sojuszu, wypowiedzenie i zwolnienie) oraz dokończenie trwającej wojny. Kaznodzieje nie są dyplomacją i się nie zmieniają.
- **Utrata prowincji** oznacza aneksję w traktacie. Prowincje nawrócone w trakcie wojny się nie liczą.
- **Prestiż z pokoju zawartego w turze gracza** trafia do najbliższego podsumowania. `process_turn` czyści zdarzenia na początku, ale zdarzenie ma numer tury i świeże `war_prestige` przechodzi przez czyszczenie (od etapu 6b wszystkie rodzaje z `TurnManager.PLAYER_TURN_KINDS`).
- **Przycisk `Wasal: klient` jest widoczny także dla silniejszego gracza.** Dotąd znikał, gdy gracz miał co najmniej 1,5 raza więcej prestiżu niż partner (heurystyka UI ze spec 09, sek. 7). Oba przyciski wasalstwa pozostają ukryte, gdy gracz ma już patrona albo partner jest jego wasalem.
- **Pierwsza premia pokojowa przychodzi w 11. turze pokoju**, po 10 pełnych turach bez wojny. Wojna zakończona w turze 20 → pierwsza premia w rozliczeniu tury 31. Religia ze schizmy w turze 25 → 36. Start gry → 11.
- **Premia +20 za wygraną obronę ma dokładnie te same zasady co `homeland_secured`.** Liczy się tylko wynik tej wojny. Dostaje ją więc także obrońca, który w jej trakcie przegrał grę albo stracił prowincje inaczej niż w jej traktacie (inna wojna, schizma, nawrócenie). Od etapu 7a także obrońca, który zaanektował, dostaje flagę, ale zamiast +20 nagrodę zwycięzcy; patrz 7a, pokój i wynik wojny.
- **Powód blokady soboru wasalskiego i interdyktu** stoi w `%TermsLabel`, jak przy pozostałych akcjach.
- **Otwarty wybór soboru** (oba rodzaje) znika, gdy jego przycisk staje się nieaktywny albo ukryty, także po innej akcji z tego samego panelu. W pozostałych przypadkach zostaje, a prognoza osi się odświeża.

Odstępstwa od planu:

- **Sprawdzanie warunków nie zakłada relacji z osobami trzecimi** (`DiplomacyManager.find_relation`): inaczej samo obejrzenie panelu ruszałoby ich dryf.
- **Kwoty na przyciskach zerwania sojuszu i wypowiedzenia zwierzchnictwa oraz w potwierdzeniu interdyktu** pochodzą ze stałych silnika.
- **Znak sojuszu to 🔗** (przycisk i lista religii) zamiast 🤝, który w oknie rysował się jako puste miejsce.
- **Kolejność biegunów w wyborze osi soboru** jak w zakładce Wiara, pierwszy jest biegun wysoki (np. „Dogmatyzm / Mistycyzm”).
- **Mapa, wojna:** przy religii, która przegrała, powodem jest „Ta religia już przegrała.”, sprawdzane przed sąsiedztwem. Tekst o braku sąsiedztwa nie wymienia nazwy prowincji.
- **Zapis liczb** w powodach, przy zaufaniu (panel i lista) i w prognozie osi: całkowite bez „.0”, ułamki z jednym miejscem, obcinane zamiast zaokrąglanych (49,96 to „49.9”).

### 6b: inicjatywa NPC

- Każdy NPC, który nie przegrał i ma co najmniej 50 prestiżu, ma 20% szansy na turę na jedną akcję dyplomatyczną. Prośba o patronat nie wymaga 50 prestiżu (zob. „6b: rozstrzygnięcia z wdrożenia”).
- Partner: bez sojuszu, bez wojny między stronami, napięcie poniżej 50. Najpierw religia ze wspólnym wrogiem, potem najwyższe zaufanie. Wyjątek: w turze rozstania były wasal i dawny patron, a w turze zerwania byli sojusznicy, nie są dla siebie partnerami (zob. „6b: rozstrzygnięcia z wdrożenia”).
- Pierwszy dostępny krok: sojusz, sobór, misjonarze. Gdy żaden nie jest możliwy, NPC przechodzi do następnego partnera, a nie robi nic dopiero wtedy, gdy z nikim nie ma kroku (zob. „6b: rozstrzygnięcia z wdrożenia”).
- Działa od pierwszej tury; `NPC_GRACE_TURNS` dotyczy tylko wrogich działań.
- NPC słaby i zagrożony (warunki klienta z 6a) prosi o patronat najsilniejszą religię, która spełnia warunki, także gracza.
- NPC wypowiada zwierzchnictwo, gdy zagrożenie minęło albo do porażki przez wasalstwo zostało 5 tur. Robi to na pewno, niezależnie od losu 20% na akcję (zob. „6b: rozstrzygnięcia z wdrożenia”).
- NPC zrywa sojusz z szansą 20% na turę, gdy napięcie z sojusznikiem wynosi co najmniej 50. Kara jak u gracza. To osobny los na każdego takiego sojusznika, niezależny od losu 20% na akcję (zob. „6b: rozstrzygnięcia z wdrożenia”).
- NPC nie zwalniają wasali i nie proponują graczowi zostania ich wasalem.

### 6b: propozycje dla gracza

- Sojusz, sobór (z osią i przesunięciem) i prośba o patronat, w tym samym okienku co pokój i potępienia: `Przyjmij` / `Odmów`.
- Najwyżej jedna na 10 tur; po odmowie ta sama religia czeka kolejne 10. Odmowa nic nie kosztuje.
- Proponujący płaci dopiero po zgodzie; warunki sprawdza się ponownie przy odpowiedzi. Bez odpowiedzi propozycja wygasa przy najbliższym End Turn.
- Misjonarze NPC nie wymagają zgody; o przyjęciu idei gracz decyduje jak dotąd.
- Podsumowanie tury pokazuje sojusze, sobory, patronaty i zerwania, także między NPC.

### 6b: decyzje użytkownika po recenzji 6a (2026-12-26)

- **Misjonarze:** do limitu 3 wymian w toku liczą się tylko te, które religia sama wysłała (w 6a liczył się udział po obu stronach). Jedna wymiana w toku na parę zostaje.
- **Pokonany wasal nie liczy się patronowi do zwycięstwa** (Pentarchia, Reformacja i każdy inny warunek liczący wasali).
- **Przerwa w patronacie:** po rozstaniu (wypowiedzenie albo zwolnienie) ta sama para może wrócić do patronatu dopiero po 10 turach. Dotyczy NPC i gracza; UI podaje powód. Bunt wasala też zaczyna przerwę (zob. „6b: rozstrzygnięcia z wdrożenia”).
- Okienko pokoju pokazuje zmianę prestiżu przed kliknięciem.

#### Uwagi z recenzji 6a (wszystkie rozstrzygnięte w 6b)

- **Filtr zdarzeń:** `_clear_turn_events` przepuszcza świeże zdarzenia rodzajów z `TurnManager.PLAYER_TURN_KINDS` (przed 6b tylko `war_prestige`).
- **Oś soboru NPC:** bramka nie pyta o frakcje zwołującego, więc oś wybiera `AIManager.choose_council_axis`: największe poparcie frakcji zwołującego, nigdy ujemne, przy remisie większe przesunięcie.
- **Prognoza soboru** w propozycji jest liczona przy otwarciu okienka, a odpowiedź ponownie sprawdza bramkę.
- **Bramki zakładają relację badanej pary,** więc przegląd partnerów i patronów idzie po religiach, pyta najpierw `find_relation` i pomija pary bez relacji.
- **Religia z patronem nie przyjmuje wasali:** gracz, NPC i UI (`patron_is_vassal`).
- **Nowe pola `GameState`:** `reset()` czyści wszystkie trzy, a `process_turn` tylko `pending_proposals`. `next_proposal_turn` i `proposal_refused_until` to terminy i muszą przetrwać turę.

### 6b: pomiar po wdrożeniu (kod `71375a0`, 2026-12-26)

Bez okna, 7 religii × 10 ziaren, limit 200 tur, bez strojenia. „Przed” to kod sprzed etapu 6b. Bierny gracz nie odpowiada na propozycje, więc wygasają. **Żadna z 70 partii nie kończy się przed turą 40**, w żadnym wariancie (najkrótsza: 48, tak samo jak przed).

| | Przed | Po, gracz bierny | Po, gracz przyjmuje propozycje |
|---|---|---|---|
| najwcześniejszy koniec | tura 48 | tura 48 | tura 48 |
| mediana / najpóźniejszy koniec | 58,5 / 123 | 61,5 / 181 | 63 / 181 |
| Ziemia Świętych Gajów (Słowianie) | 44 | 40 | 38 |
| odrodzenie Zoroastryzmu | 21 | 21 | 22 |
| Ziemia Święta (Bizancjum / Koptowie) | 2 / 3 | 6 / 3 | 6 / 3 |
| inne | – | – | 1 (hegemonia prestiżu Zachodu) |
| sojusze na partię | 0 | 3,9 | 5,5 |
| sobory na partię | 0 | 1,1 | 2,0 |
| wymiany misjonarzy na partię | 0 | 14,6 | 10,2 |
| patronaty na partię (najwięcej w jednej) | 0 | 1,5 (13) | 1,6 (13) |
| wypowiedziane patronaty / bunty na partię | 0 / 0 | 0,9 / 0 | 0,9 / 0 |
| zerwane sojusze / porażki przez wasalstwo | 0 / 0 | 0 / 0 | 0 / 0 |
| propozycje dla gracza na partię: sojusz / sobór / patronat | – | 2,5 / 0,7 / 0,2 | 1,4 / 0,8 / 0,2 |
| wojny na partię (rozpoczęte / zakończone) | 4,0 / 3,1 | 5,2 / 4,4 | 5,3 / 4,4 |
| interdykty / koalicje na partię | 5,9 / 0,1 | 7,3 / 0 | 7,1 / 0 |
| średni prestiż NPC na końcu | 338 | 316 | 311 |
| linie o świecie w podsumowaniach na partię | 9,8 | 18,0 | 18,0 |
| tury z samymi wiadomościami o świecie / wszystkie | 7,9 / 61,5 | 12,2 / 66,4 | 12,8 / 66,7 |

Udział w sojuszach, soborach, wymianach i patronatach na partię (gracz bierny): Koptowie 11,2, Chrześcijaństwo Zachodnie 8,7, islam 7,5, Bizancjum 6,7, Słowianie 4,0, Religie Arabskie 4,0, **Zoroastryzm 0**.

Nie zmierzono, jak zmienia się balans, gdy gracz sam prowadzi dyplomację.

Po poprawkach z końcowej recenzji (kod `8d34c46`) pomiar powtórzono w obu wariantach: wyniki wszystkich 140 partii są identyczne, więc tabela się nie zmienia.

### 6b: rozstrzygnięcia z wdrożenia

Decyzje użytkownika (przyjęte 2026-12-26):

- **Gdy z najlepszym partnerem nic się nie da zrobić,** NPC przechodzi do następnego kandydata. Nie robi nic dopiero wtedy, gdy z nikim nie ma kroku.
- **Prośba o patronat nie wymaga 50 prestiżu,** bo jest darmowa, a prosi o nią religia słaba. Korzysta z tego samego losu 20% i tej samej jednej akcji na turę, z pierwszeństwem przed resztą.
- **Bunt wasala też zaczyna 10 tur przerwy w patronacie,** tak jak wypowiedzenie i zwolnienie.
- **Wasal NPC odchodzi po około 15 turach, także od gracza.** Zostaje zgodnie ze specem; ewentualna zmiana należy do etapu 9. Okienko prośby o patronat uprzedza, że wasal może odejść.

Przyjęte tam, gdzie spec milczy albo jest nieścisły:

- **Patron, który sam ma patrona,** nie przyjmuje wasali: gracz, NPC i UI (`patron_is_vassal`). W drugą stronę bez zmian: patron może uznać zwierzchnictwo i zachować swoich wasali.
- **Termin propozycji** liczy się od tury, w której powstała: propozycja w T → następna od kogokolwiek od T+10; od religii, której gracz odmówił, od T+20.
- **Wygaśnięcie to nie odmowa.** Okienko blokuje End Turn, więc bez odpowiedzi zostaje tylko propozycja, której warunki zniknęły, zanim gracz ją zobaczył.
- **Zamknięta kolejka gracza nie zatrzymuje NPC:** może wysłać graczowi misjonarzy albo zwrócić się do innego NPC.
- **Sojusznicy nie są partnerami,** więc NPC nie zwołuje soborów z sojusznikiem i nie wysyła mu misjonarzy.
- **Najsilniejszy patron:** najwięcej prowincji, potem prestiż, potem kolejność religii.
- **Wyjście z więzi nie zajmuje akcji.** Wypowiedzenie zwierzchnictwa jest pewne, gdy warunek zachodzi; zerwanie sojuszu ma osobny los na każdego wrogiego sojusznika. Oba sojusznicze NPC losują niezależnie, więc taki sojusz rozpada się szybciej niż sojusz z graczem.
- **„Zagrożenie minęło”** to zaprzeczenie warunku prośby (`is_threatened` z pominięciem patrona). „Zostało 5 tur” oznacza `vassalage_turns` co najmniej 15.
- **Miejsce w turze:** po wojnach i interdyktach NPC, przed misjonarzami. NPC nie proponuje przyjaźni religii, którą właśnie zaatakował, a zaatakowany może od razu prosić o patronat.
- **Odnawianie premii za patronat (etap 5b) wypada.** To samo robi 10 tur przerwy, więc premia i spadek napięcia należą się przy każdym patronacie.
- **Limit misjonarzy** liczy wymiany według `MissionaryMission.initiator_id`; pełny limit odbiorcy nie przeszkadza.
- **Zmiana prestiżu przy pokoju** jest tylko w okienku propozycji pokoju, nie w panelu prowincji. Uwzględnia, że prestiż nie spada poniżej zera.
- **Podsumowanie:** umowy między NPC i bunt wasala między NPC są w części „Na świecie”. Misjonarze między NPC nie są pokazywani; tych wysłanych do gracza gracz widzi.

Odstępstwa od planu:

- **W turze rozstania w patronacie były wasal i dawny patron nie są dla siebie partnerami:** NPC nie zaproponuje wtedy drugiej stronie sojuszu ani soboru i nie wyśle jej misjonarzy (`AIManager.diplomatic_partners`). Powód: napięcie po rozstaniu bywa nadal poniżej 50, więc NPC mógłby wypowiedzieć zwierzchnictwo i w tej samej turze zabiegać o dawnego patrona. Regułę dodano po pomiarze prototypu, dlatego liczby różnią się nieco od tabeli w planie 6b.
- **Propozycja soboru musi mieć oś;** bez niej jest odrzucana (`ProposalManager.block_reason`). Powód: bramka soboru z pustą osią sprawdza tylko, czy pasuje którakolwiek, więc gracz mógłby dostać zaproszenie, którego nie da się zrealizować. Na pomiar to nie wpływa, bo NPC zawsze podaje oś.
- **Nagłówek pokazuje zbliżające się zwycięstwo wasala NPC** także wtedy, gdy porażka przez wasalstwo wypadałaby wcześniej (`VictoryManager._turns_to_defeat`). Powód: od 6b NPC zawsze wypowiada zwierzchnictwo przed tą porażką, więc filtr ukrywał prawdziwe zagrożenie. Dla gracza filtr zostaje.
- **NPC nie prosi o patronat religii, z którą ma napięcie co najmniej 50** (`AIManager.choose_patron`). Powód: bramka sprawdza napięcie tylko w imieniu patrona NPC, więc NPC mógł zerwać wrogi sojusz z graczem i w tej samej turze prosić go o patronat. Bramki się nie zmieniły.
- **W turze zerwania sojuszu byli sojusznicy czekają z dyplomacją do następnej tury:** żadne NPC nie zaproponuje wtedy drugiej stronie sojuszu, soboru ani patronatu i nie wyśle jej misjonarzy (`RelationState.alliance_ended_turn`). Powód: gracz, który zerwał sojusz, mógł w tej samej turze dostać propozycję nowego.

### Testy i sprawdzenie

- Test biernej partii nadal wymaga, żeby żadna nie kończyła się przed turą 40.
- W 6a i w 6b pomiar 70 partii przed zmianami i po nich, bez strojenia. W 6b także liczba sojuszy, soborów, misji i patronatów.
- Okno 1280x720.

### Znane ograniczenie

Zoroastryzm będzie miał mało dyplomacji: jego zaufanie do innych samo dochodzi najwyżej do 20, a misjonarze wymagają ponad 30. Zmierzone w 6b: w 70 partiach Zoroastryzm nie miał ani jednego sojuszu, soboru, wymiany misjonarzy ani patronatu. Próg ewentualnie zmienić w etapie 9.

### Poza zakresem

Sojusze obronne, koalicje i kontratak (etap 7), cechy religii (etap 8), strojenie (etap 9), trwały element doktrynalny z soboru (pozycja 24, wypada).

## Etap 7: kontratak, sojusze obronne i koalicje

Zakres: pozycje 4 i 5 z listy mechanik. Projekt przyjęty przez użytkownika 2026-12-26. Dwa plany: **7a** (kontratak i pokój), potem **7b** (wsparcie sojuszników i koalicje). Po każdym gra jest grywalna. Liczby to wartości startowe, do strojenia w etapie 9. Reguły są wspólne dla gracza i NPC.

### 7a: kto i w co uderza

- Wojna nadal ma dwie strony i jeden pokój. Mobilizacja trwa 2 tury, jak dotąd.
- Po mobilizacji każda strona ma jedno uderzenie na turę.
- Strona, która wygrała bitwę (także odbijając prowincję), przez 2 tury umacnia się i nie atakuje. Druga strona może w tym czasie uderzać.
- **Najpierw własna ziemia:** dopóki wróg okupuje prowincję danej strony, ta strona może tylko odbijać. Dotyczy napastnika i obrońcy, więc w danej chwili okupuje najwyżej jedna strona.
- **Potem ziemia wroga:** gdy nic własnego nie jest okupowane, strona może zajmować graniczące z nią prowincje przeciwnika.
- Wygrane odbicie zdejmuje okupację. Nie wymaga granicy, żeby religia z jedną prowincją też mogła walczyć.
- Premię za teren ma strona, która trzyma prowincję: właściciel albo okupant.

### 7a: pokój i wynik wojny

- Aneksji może żądać strona, która okupuje. NPC zgadza się na dotychczasowych progach zmęczenia.
- Kto pada z wyczerpania, traci prowincje okupowane przez wroga. Okupacja prowadzona przez przegranego przepada.
- Obrońca, który zaanektował ziemie napastnika, dostaje nagrodę zwycięzcy (20 prestiżu i 10 za prowincję, najwyżej 50) zamiast nagrody za obronę. Napastnik traci 15.
- Taki wynik liczy się jako wygrana wojna, także dla `homeland_secured` (Słowianie, Koptowie).

### 7a: NPC i UI

- NPC jako obrońca odbija i kontratakuje według tych samych reguł co napastnik.
- Na mapie przy prowincji jest `Odbij` albo `Kontratakuj` z szansą wygranej, a gdy się nie da, z powodem.
- Okienko pokoju, sekcja konfliktu i podsumowanie tury obsługują zdobycze obu stron.
- Plan 7a zaczyna się od poprawki testów podwójnego kliknięcia, które zależą od szybkości komputera (wzór: `_settle_under_the_guard` w `test_turn_summary.gd`).

### 7a: pomiar po wdrożeniu (kod `f57e0bb`, 2026-12-26)

Bez okna, bierny gracz, 7 religii × 10 ziaren, limit 200 tur, bez strojenia. „Przed” to kod sprzed etapu 7a. **Żadna z 70 partii nie kończy się przed turą 40** (najkrótsza: 48, tak samo jak przed). Wyniki są zgodne z prototypem z planu.

| | Przed | Po |
|---|---|---|
| najwcześniejszy koniec | tura 48 | tura 48 |
| mediana / najpóźniejszy koniec | 61,5 / 181 | 63 / 129 |
| Ziemia Świętych Gajów (Słowianie) | 40 | 34 |
| odrodzenie Zoroastryzmu | 21 | 23 |
| Ziemia Święta (Bizancjum / Koptowie / Religie Arabskie / Słowianie) | 6 / 3 / 0 / 0 | 8 / 2 / 2 / 1 |
| wojny na partię (rozpoczęte / zakończone) | 5,2 / 4,4 | 4,7 / 4,0 |
| uderzenia napastnika na partię | 8,5 | 16,7 |
| uderzenia obrońcy (kontrataki i próby odbicia) na partię | 0 | 16,3 |
| okupacje przez obrońcę (udane kontrataki) na partię | 0 | 4,3 |
| odbicia na partię (obrońca / napastnik) | 0 / 0 | 3,4 / 2,6 |
| aneksje w 70 partiach (napastnik / obrońca) | 126 / 0 | 47 / 61 |
| klęski z wyczerpania w 70 partiach (napastnik / obrońca) | 70 / 13 | 29 / 46 |
| sojusze / sobory / patronaty na partię | 3,9 / 1,1 / 1,5 | 3,8 / 1,0 / 1,5 |
| interdykty na partię | 7,3 | 7,1 |
| średni prestiż NPC na końcu | 316 | 324 |

Przewidywanie ze „Znanego ryzyka” sprawdziło się częściowo: wojny rzadziej kończą się zdobyczą napastnika, ale partie się nie wydłużyły, a Słowianie wygrywają nieco rzadziej (35 partii zamiast 40, licząc wszystkie ich zwycięstwa).

**Trudność podboju dla gracza.** Tabela pochodzi z prototypu 7a, nie z pomiaru po wdrożeniu. 20 ziaren na religię, najwyżej 80 tur albo do końca gry; sukces to pierwsza zdobyta prowincja.

| Gracz | Przed 7a (A, B i C) | Po, strategia A | Po, strategia B | Po, strategia C |
|---|---|---|---|---|
| islam | 20/20 | 0/20 | 1/20 | 20/20 |
| Chrześcijaństwo Zachodnie | 20/20 | 7/20 | 13/20 | 13/20 |
| Chrześcijaństwo Wschodnie | 20/20 | 19/20 | 20/20 | 20/20 |
| Zoroastryzm | 20/20 | 18/20 | 20/20 | 20/20 |
| Koptowie | 20/20 | 1/20 | 1/20 | 20/20 |
| Religie Arabskie | 20/20 | 1/20 | 3/20 | 5/20 |
| Słowianie | 20/20 | 0/20 | 1/20 | 1/20 |

- **A, naiwna:** wypowiada wojnę pierwszemu sąsiadowi z listy i uderza w pierwszy dozwolony cel. Gdy ktoś napadnie ją samą, nie uderza wcale. Aneksji żąda tylko na początku tury, przed uderzeniem.
- **B:** ta sama wojna co w A, ale uderza w cel z największą szansą, uderza także w wojnach obronnych i żąda aneksji zaraz po wygranej.
- **C:** jak B, a do tego wypowiada wojnę temu sąsiadowi, u którego ma największą szansę.

Różnica A–B nie mówi, która z trzech zmian pomaga; różnica B–C to sam wybór przeciwnika. Nie zmierzono partii, w których gracz prowadzi wojny przez UI.

### 7a: rozstrzygnięcia z wdrożenia

Decyzje użytkownika (przyjęte wszystkie 2026-12-26):

1. **Graczowi dużo trudniej zdobyć prowincję** (tabela wyżej). Zostaje do etapu 9. Test „każda religia może zdobyć prowincję” sprawdza możliwość (co najmniej jedno z 30 ziaren). Jest kruchy: Słowianom udaje się dopiero w ziarnie 20.
2. **Wypowiedzenie wojny może kosztować ziemię, a nawet grę.** Przy równym zmęczeniu pierwszy pada napastnik i traci zajęte przez obrońcę prowincje. Zostaje; gracz może wyjść białym pokojem (punkt 7).
3. **Umacnia się tylko ten, kto wygrał własne uderzenie.** Odparcie ataku nie wstrzymuje obrońcy.
4. **Dwie tury umacniania to tura bitwy i następna:** wygrana w T, następne uderzenie w T+2.
5. **„Najpierw własna ziemia” liczy się osobno w każdej wojnie.** Odbija się w tej wojnie, w której prowincję zajęto.
6. **W rozliczeniu tury najpierw uderza napastnik, potem obrońca.** Gracz uderza w swojej turze, przed NPC.
7. **Okupujący NPC od razu żąda aneksji i nie proponuje białego pokoju,** ale przyjmuje go od gracza powyżej zmęczenia 40. NPC bez prowincji przyjmuje od gracza biały pokój przy każdym zmęczeniu, także gdy sam coś okupuje (reguła „NPC bez prowincji przyjmuje każdy pokój”).
8. **Biały pokój, gdy okupuje obrońca, to wygrana obrona:** obrońca oddaje zajęte prowincje i dostaje 20 prestiżu.
9. **Podsumowanie tury** z okupacji i odbić pokazuje tylko te, których wróg dokonał przeciw graczowi; wynik własnego uderzenia gracz widzi od razu w panelu mapy.
10. **Mapa nie oznacza okupowanych prowincji;** mówią o tym panel prowincji, sekcja konfliktów i podsumowanie.
11. **Bonus casus belli nic nie daje** (dostają go obie strony). Do etapu 9.
12. **Premię za sojusznika w świętej wojnie** ma tylko ten, kto wypowiedział wojnę. Do 7b (tam usunięta).
13. **Koalicje i wskaźnik zagrożenia** rozróżniają strony według tego, kto wypowiedział wojnę (wskaźnik: zaczepna +20, obronna +5), i nie widzą kontrataków. Wskaźnik usunięto w 7b.

Odstępstwa od planu:

- Po nieudanym uderzeniu panel pisze „Atak odparty. Obrona: X.”, a gdy przycisk dotyczy innej wojny niż wynik (także po udanym odbiciu), pokazuje „Okupuje jeszcze: Y.”.
- Tekst o wykorzystanym uderzeniu mówi „w tej wojnie”, bo limit jest osobny dla każdej wojny.
- Podpowiedź w podsumowaniu brzmi „Dopóki trwa okupacja, możesz ją odbijać z mapy.”, bo tekst powstaje przed decyzją w okienku pokoju. Po klęsce i końcu gry jej nie ma.
- W sekcji konfliktów po klęsce i końcu gry nie ma linii o umacnianiu.
- Sekcja konfliktów nie odsyła do przycisku `Odbij`, tylko pisze „Dopóki trwa okupacja, możesz je odbijać z mapy.”, bo gracz może się właśnie umacniać albo już uderzył.
- Dodatkowe testy: remis wyczerpania, prowincja okupowana przez dwóch wrogów (dwa testy silnika, jeden w panelu mapy), dwa żądania tej samej prowincji.

### Uwagi z recenzji 7a do planu 7b

- **Zajęta ziemia napastnika** (decyzja użytkownika z 2026-12-26): sojusznik nie pomaga obrońcy jej utrzymać, gdy napastnik ją odbija. Sojusz wspiera obronę i odbijanie własnych ziem, a zdobycze wspiera tylko koalicja.
- Powód koalicji „zaanektował w ostatnich 20 turach w wojnie, którą sam wypowiedział” nie ma jeszcze danych: potrzebne pole ustawiane w `WarManager._end_war`, gdy `annexed > 0` i `taker_id == attacker_id` (zrobione w 7b).
- Koniec wsparcia podpiąć w `_end_war`; nowe pola `GameState` czyścić w `reset()`.
- Wsparcie liczyć w `win_chance` / `compute_army_strength`, żeby UI, gracz i NPC widzieli tę samą szansę.
- **Pokonana religia:** dziś religia, która już przegrała, a okupuje cudzą ziemię, nadal żąda aneksji i może ją dostać. Decyzja użytkownika z 2026-12-26: zabronić, taka religia zawiera tylko biały pokój. Do zrobienia na początku 7b (zrobione w 7b). Dwa szczegóły przyjęte przez użytkownika 2026-12-26: pokonana religia nie dostaje ziemi także wtedy, gdy przeciwnik padnie z wyczerpania (prowincje zostają u właściciela); nie wspiera innych w wojnie i nikt jej nie wzywa ani nie zaprasza do koalicji.
- `test_war_reachability.gd` jest kruchy: po zmianie losowań najpierw zmierzyć trudność podboju.

### 7b: wezwanie sojuszników

- Po wypowiedzeniu wojny wezwanie dostaje każdy sojusznik zaatakowanego. Napastnikowi sojusz nie pomaga, a sojusznicy sojusznika nie są wciągani.
- NPC odpowiada od razu: pomaga, chyba że jest wyczerpany wojną albo ma sojusz, patronat lub wasalstwo z napastnikiem. Gracz odpowiada w okienku `Pomóż` / `Odmów` i musi wybrać.
- Odmowa zrywa sojusz z dotychczasową karą (−10 prestiżu, +20 napięcia).
- Sojusznik wspiera obronę i odbijanie własnych ziem obrońcy. Zajmowanie ziem napastnika i utrzymanie ich, gdy ten je odbija, wspiera tylko koalicja.
- Sojusz zawarty w trakcie wojny nie daje pomocy w tej wojnie.

### 7b: wsparcie

- Wspierający dokłada 30% swojej siły militarnej, a bez kontaktu (`has_contact`) z żadną z walczących stron 15%.
- Całe wsparcie najwyżej podwaja siłę wspieranej strony. Kto jest i sojusznikiem, i członkiem koalicji, pomaga raz.
- Zmęczenie wspierającego rośnie o 1 na turę (walczącego o 3). Przy zmęczeniu 60 wsparcie kończy się bez kary.
- Wspierający zyskuje +10 napięcia z przeciwnikiem, ale nie jest z nim w wojnie.
- Wsparcie trwa do końca wojny, do zmęczenia 60 albo do zerwania więzi.

### 7b: koalicja

- Koalicje nie powstają już same. Zwołuje je religia, za 20 prestiżu, przeciw celowi, z którym ma napięcie co najmniej 40 i który dał powód. Wystarczy jeden:
  - prowadzi wojnę zaczepną;
  - w ostatnich 20 turach zaanektował prowincję w wojnie, którą sam wypowiedział;
  - jest potępiony interdyktem.
- Wskaźnik zagrożenia (`compute_threat_index`) służył tylko koalicjom i znika.
- Zaproszenie dostają wszyscy z napięciem co najmniej 40 z celem, oprócz jego sojuszników, patrona i wasali. NPC przyjmuje, jeśli nie jest wyczerpany wojną; gracz decyduje w okienku. Koalicja powstaje, gdy zgodzi się choć jedna religia; zwołujący płaci dopiero wtedy.
- Przeciw jednej religii działa najwyżej jedna koalicja.
- Koalicja wspiera członka zaatakowanego przez cel oraz członka, który sam prowadzi wojnę z celem, także przy zajmowaniu ziem. Jeśli wojna członka z celem już trwa, wsparcie rusza od razu po zwołaniu.
- Odmowa wsparcia albo wystąpienie to wyjście z koalicji i −10 prestiżu. Zerwanie sojuszu nie usuwa z koalicji.
- Członkowie nie mogą wypowiadać wojen sobie nawzajem.
- Koalicja rozpada się, gdy przez 5 tur cel nie daje powodu albo gdy zostaje mniej niż dwóch członków.

### 7b: NPC i UI

- NPC zwołuje koalicję z szansą 20% na turę, gdy cel dał powód, napięcie z nim wynosi co najmniej 50, NPC ma co najmniej 50 prestiżu i jest choć jeden chętny. Przeciw graczowi nie robi tego przez `NPC_GRACE_TURNS` tur, chyba że gracz go sprowokował.
- Zanim NPC wypowie wojnę, liczy wsparcie obrońcy i rezygnuje, gdy szansa w najlepszym ataku jest poniżej 35%.
- `Zwołaj koalicję` w zakładce Świat pokazuje powód i kto się zgodzi.
- Przed wypowiedzeniem wojny widać, kto wesprze każdą ze stron i jak zmienia to szansę. Przy własnych sojusznikach widać, na kogo można liczyć.
- Podsumowanie tury pokazuje wezwania, odmowy, zwołania i rozpad koalicji, także między NPC.

### 7b: pomiar po wdrożeniu (kod `590bb0a`, 2026-12-27)

Bez okna, bierny gracz, 7 religii × 10 ziaren, limit 200 tur, bez strojenia. „Przed” to kod sprzed etapu 7b. **Żadna z 70 partii nie kończy się przed turą 40** (najkrótsza: 48, tak samo jak przed). Partie przebiegają tak samo jak w prototypie z planu. Inna jest tylko liczba rozpadów koalicji (0,9 zamiast 1,2 na partię) i linii o nich w podsumowaniach (razem nadal około 30 linii „Na świecie” na partię), bo prototyp pokazywał rozpad po klęsce w dwóch podsumowaniach z rzędu i pomiar liczył go dwa razy.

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
| koalicje na partię (zwołane / rozpady / wyjścia członków) | 0 / 0 / 0 | 1,6 / 0,9 / 0,3 |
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

Bierny gracz nie zawiera sojuszy, więc nikt go nie wzywa. Gdy gracz przyjmuje każdą propozycję (te same 70 partii), dostaje 81 wezwań i 28 zaproszeń. Mediana to wtedy 60 tur, a najkrótsza partia nadal trwa 48.

**Trudność podboju dla gracza** prawie się nie zmieniła (strategie A, B i C opisuje pomiar 7a; 20 ziaren na religię):

| Gracz | A przed → po | B przed → po | C przed → po |
|---|---|---|---|
| islam | 0 → 0 | 1 → 1 | 20 → 20 |
| Chrześcijaństwo Zachodnie | 7 → 8 | 13 → 13 | 13 → 13 |
| Chrześcijaństwo Wschodnie | 19 → 19 | 20 → 20 | 20 → 20 |
| Zoroastryzm | 18 → 18 | 20 → 20 | 20 → 20 |
| Koptowie | 1 → 1 | 1 → 1 | 20 → 20 |
| Religie Arabskie | 1 → 2 | 3 → 3 | 5 → 5 |
| Słowianie | 0 → 0 | 1 → 1 | 1 → 1 |

### 7b: rozstrzygnięcia z wdrożenia

Decyzje użytkownika (przyjęte wszystkie 2026-12-27; numeracja inna niż w planie `docs/superpowers/plans/23-playable-core-stage-7b.md`):

1. **Próg 35% dotyczy każdej wojny wypowiadanej przez NPC,** także gdy obrońcy nikt nie wspiera. Szansę liczy się po zapłacie za casus belli. NPC ocenia ten powód, z którym wypowie wojnę, a gracz widzi szansę dla każdego dostępnego; liczy ją ta sama funkcja.
2. **„Wyczerpany wojną” przy wezwaniu i zaproszeniu to zmęczenie co najmniej 60,** czyli próg, przy którym wsparcie i tak się kończy. Zmęczony gracz może tylko odmówić, a do koalicji nikt go nie zaprasza.
3. **Zmęczony (od 60) może zwołać koalicję tylko przeciw religii, z którą sam toczy wojnę** (kod `tired`), bo tylko wtedy koalicja pomaga jemu. Reguła jest wspólna dla gracza i NPC.
4. **Zmęczony członek koalicji, który odmawia, wychodzi z niej z karą −10 prestiżu.** Wyjątek: zmęczony, który sam walczy z celem, nie jest wzywany do wojen innych członków, więc nie płaci i zostaje. Jeśli jest też sojusznikiem zaatakowanego, odmawia jako sojusznik i płaci tylko za sojusz.
5. **Zmęczenie sumuje się po wspieranych wojnach:** +1 na turę za każdą, także obok +3 za własną. Członek walczący z celem wspiera też wojny innych członków.
6. **Odmowa kończy więź, z której wynikała pomoc,** więc sojusznik przestaje pomagać także w innych wojnach tego samego sojusznika, a jego pozostałe wezwania znikają. Kto pomaga też w drugiej roli, pomaga dalej. Kto wezwany naraz jako sojusznik i członek koalicji odmówi, ponosi obie kary.
7. **Premia za sojusznika w świętej wojnie znika.** Sojusz nie pomaga napastnikowi, a obrońcy pomaga zwykłym wsparciem, więc nic nie liczy się podwójnie.
8. **Koalicja rozpada się po 5 turach bez powodu** także wtedy, gdy jej członek nadal walczy z celem; wsparcie wtedy ustaje. Aneksja jest powodem przez 20 tur, licząc turę aneksji.
9. **Do istniejącej koalicji nie można dołączyć z własnej inicjatywy.** Dołączają ci, których zaproszono przy zwołaniu. Dołączenie to zgoda na jej trwające wojny, ale tylko te z celem tej koalicji.
10. **Sprzeczne role:** NPC związany z obiema stronami odmawia, a gracz wybiera. Kto wspiera czyjegoś wroga albo należy do koalicji przeciw niemu, nie zawrze z nim sojuszu ani patronatu (kod `opposed`). Nie zaprasza się religii, która walczy z członkiem koalicji, pomaga jego wrogowi (albo on jej wrogowi), należy do koalicji przeciw niemu albo jest z celem w jednej koalicji. Sam patronat nie daje wezwania: patrona i wasala wzywa się tylko wtedy, gdy są też sojusznikami albo członkami koalicji.
11. **Siła wsparcia:** 30% (bez kontaktu 15%) siły wspierającego bez premii terenu, razem najwyżej tyle, ile wynosi siła wspieranej strony z jej terenem. Kto wycofał się ze zmęczenia, w tej wojnie nie wraca. Wspierający nie odpoczywa. +10 napięcia z przeciwnikiem jest raz na wojnę, także gdy ktoś wraca do niej w innej roli.
12. **Brak odpowiedzi na wezwanie do End Turn to odmowa** (zdarza się tylko bez okna gry), a na zaproszenie do koalicji nie. O koalicję przeciw tej samej religii gracz jest pytany najwyżej raz na 10 tur. Gdy zgodzić się może tylko gracz, zwołujący płaci dopiero po jego zgodzie. Zaproszenie wygasa razem z powodem koalicji, także gdy ona już działa. Zostaje ważne, gdy koalicję zwołał w tym czasie ktoś inny, a zapraszający do niej należy.
13. **Gracz może skończyć pomoc przed czasem tylko przez zerwanie sojuszu albo wyjście z koalicji,** oba z karą.
14. **Pokonana religia** odpada ze wsparcia i z koalicji bez kary, nikt jej już nie wspiera, a koalicja przeciw niej rozpada się od razu. Wezwanie do wojny znika bez kary, gdy przegra wezwany albo którakolwiek ze stron, także napastnik. Pokonany obrońca nadal dostaje prestiż za obronę, jak przed etapem 7b.
15. **NPC zwołują koalicje przeciw sobie od pierwszej tury,** a przeciw graczowi po okresie ochronnym albo wcześniej, gdy je sprowokował. Zwołanie koalicji przez gracza nie jest prowokacją i kosztuje zawsze 20 prestiżu.
16. **Prognoza NPC zakłada, że gracz-sojusznik pomoże,** jeśli nie jest zmęczony.
17. **Podsumowanie tury pokazuje między NPC wynik wezwania** (pomoc albo odmowę), bez osobnej linii o samym wezwaniu.

Odstępstwa od planu (z recenzji i sprawdzenia w oknie):

- Rozpad koalicji po klęsce należy do zakończonej tury, więc widać go w jednym podsumowaniu, a nie w dwóch.
- Zaproszenie wygasa razem z powodem także przy działającej koalicji i zostaje ważne, gdy zwołał ją ktoś inny (punkt 12), a klęska napastnika też usuwa wezwanie (punkt 14). Prototyp tego nie robił.
- Nowa koalicja włącza pomoc tylko w wojnach ze swoim celem. W prototypie mogła włączyć członka także do wojny innej koalicji.
- Potwierdzenie `Zerwij sojusz` i okienko wezwania wymieniają wszystko, co się skończy: pomoc gracza w cudzych wojnach i pomoc dla niego w jego wojnach. Okienko wezwania podaje też inne czekające wezwania, które znikną.
- `OK` potwierdzeń w zakładce Świat jest nieaktywne przez 400 ms po otwarciu, żeby podwójne kliknięcie przycisku nie potwierdziło akcji.
- Przy Rewanżu tekst mówi o szansie najlepszego ataku, a szansa zaokrąglona do 0% też jest pokazana.
- Sekcja konfliktów i okienka zaznaczają, kto pomaga tylko w walce o ziemie obrońcy.
- Gracz-członek widzi wśród swoich spraw, kto występuje z jego koalicji.
- Zaproszenie mówi, że bez zgody gracza koalicja nie powstanie, gdy nikt inny się nie zgodził.

### Testy i sprawdzenie

Po każdym planie: 70 biernych partii przed i po, z liczbą kontrataków, a w 7b także wsparć i koalicji, bez strojenia. Żadna partia nie może kończyć się przed turą 40. Okno 1280x720 bez błędów.

### Znane ryzyko

Wojny mogą rzadziej kończyć się zdobyczą, więc partie się wydłużą, a Słowianie częściej wygrają obroną. Wynik pomiaru zapisujemy do etapu 9.

Wynik 7a: partie się nie wydłużyły, a Słowianie wygrywają nieco rzadziej (35 z 70 zamiast 40).

Wynik 7b: partie są nieco krótsze (mediana 58,5 zamiast 63), a Słowianie wygrywają nieco rzadziej (31 z 70 zamiast 35).

### Poza zakresem

Cechy religii (etap 8), zapowiedzi i strojenie (etap 9).

## Etap 8: cechy i akcje religii

Decyzje użytkownika z 2026-12-28. Każda z 7 religii dostaje jedną stałą cechę, która działa sama, i jedną własną akcję. Opisy ze specu 05 są punktem wyjścia; części oparte na mechanikach, których w grze nie ma (złoto, żywność, odporność na synkretyzm, próg Dżihadu), odpadają. Etap dzieli się na 8a (stałe cechy) i 8b (akcje). Liczby są wstępne i dostroi je etap 9.

Gra otwiera się na zakładce Mapa (zrobione w `0e13632`).

### 8a: stałe cechy

| Religia | Cecha (`trait_id`) | Działanie |
|---|---|---|
| Islam | Umma (`umma`) | gdy ma Mekkę: +1 prestiżu na turę za każdą swoją prowincję, razem z Mekką |
| Chrześcijaństwo Wschodnie | Cezaropapizm (`caesaropapism`) | napięcie frakcji rośnie co turę o 25% wolniej; spada jak u innych, a jednorazowe skoki (np. po soborze) są pełne |
| Chrześcijaństwo Zachodnie | Sukcesja Apostolska (`apostolic_succession`) | nowy wasal daje 25 prestiżu zamiast 20 |
| Zoroastryzm | Zmartwychwstanie Saszańskie (`sassanian_resurrection`) | poniżej 5 prowincji podwójna presja z sąsiedztwa; z Persepolis armia silniejsza o 10% w ataku i obronie |
| Koptyjski Kościół | Pamięć Pustynna (`desert_memory`) | obca presja, z sąsiedztwa i od kaznodziejów, rośnie w ich prowincjach o 25% wolniej |
| Religie Arabskie | Pluralizm Plemienny (`tribal_pluralism`) | limit misji kaznodziejów większy o 1 (gracz 3, NPC 2) |
| Religie Słowiańskie | Ziemia i Krew (`blood_and_soil`) | strona, która uderza w prowincję należącą do Słowian, ma siłę mniejszą o 10% |

- Cechy działają tak samo u gracza i NPC. Religie powstałe ze schizmy nie mają cechy.
- Prognozy uwzględniają cechy: szansa bitwy, przewidywane napięcie frakcji, prognoza schizmy i limit misji.
- Pierwotny Pluralizm Plemienny odpadł: misjonarzy i tak ogranicza zaufanie, a nie limit wymian, a schizma plemienna byłaby jedyną wadą wśród cech.

### 8a: UI

- Karta w zakładce Wiara pokazuje opis cechy i jej stan, np. „Działa: +4 prestiżu na turę” albo „Nie działa: Mekkę ma inna religia (Religie Arabskie)”.
- Karta na ekranie wyboru religii pokazuje nazwę i opis cechy.
- Zakładka Świat pokazuje cechę wybranej religii.

### 8a: testy i pomiar

- Do zestawu wchodzi kilka całych partii z losowym graczem, które pilnują niezmienników wsparcia i koalicji.
- 70 biernych partii przed zmianą i po niej. Balans zostaje do etapu 9, chyba że cecha całkiem popsuje rozgrywkę; wtedy decyduje użytkownik.

### 8a: pomiar po wdrożeniu (kod `9456951`, 2026-12-28)

Bez okna, bierny gracz, 7 religii × 10 ziaren, limit 200 tur, bez strojenia. „Przed” to kod `87e0946`. Wynik wersji z planu i po wdrożeniu jest ten sam. Wiersze o nawróceniach i misjach pochodzą z prototypu.

| | Przed | Po |
|---|---|---|
| koniec: najwcześniejszy / mediana / najpóźniejszy | 48 / 62 / 200 | 48 / 58,5 / 153 |
| wygrane: Zoroastryzm / Koptowie / Słowianie | 23 / 15 / 16 | 20 / 22 / 15 |
| wygrane: Bizancjum / Religie Arabskie / Zachód / islam | 10 / 3 / 3 / 0 | 5 / 7 / 0 / 1 |
| wojny na partię | 7,7 | 6,6 |
| koalicje na partię | 1,9 | 1,7 |
| aneksje w 70 partiach (napastnik / obrońca) | 175 / 19 | 110 / 15 |
| nawrócenia w 70 partiach | 446 | 375 |
| prowincje nawrócone Koptom / Słowianom | 31 / 105 | 22 / 58 |
| tury z dwiema misjami Religii Arabskich naraz | 0 | 265 z 4561 |

Do etapu 9:

- Umma nie działa u NPC: islam w żadnej z tych partii nie miał Mekki (przed zmianą miał ją przez 96 tur).
- Koptowie wygrywają częściej (22 z 70), Chrześcijaństwo Zachodnie ani razu, a jego cecha rzadko ma okazję zadziałać (12 nowych wasali w 70 partiach).
- Zoroastryzm prawie zawsze ma mniej niż 5 prowincji i Persepolis, więc obie premie działają niemal stale.
- Teksty cech w `UIConstants.TRAIT_INFO` zakładają całe procenty i całkowity mnożnik presji, a odmiana („2 misje”, „1 misję”) pasuje do obecnych liczb. Po strojeniu trzeba je przejrzeć.
- Opis kaznodziejów w panelu prowincji (`ProvinceActions`) nie ostrzega, że jedna misja przy presji 50 nie nawróci prowincji koptyjskiej (presja dochodzi do 86, potem spada przed 3. turą).

### 8b: własne akcje

Decyzje użytkownika z 2026-12-28. Przerwa N tur: akcja użyta w turze T wraca w turze T+N. Pierwszy raz jest dostępna od początku gry.

| Religia | Akcja | Działanie | Koszt | Przerwa |
|---|---|---|---|---|
| Islam | Wezwanie Ummy | przez 5 tur armia silniejsza o 15% w ataku i obronie, także gdy islam tylko wspiera | 20 | 12 |
| Chrześcijaństwo Wschodnie | Sobór cesarski | sobór (oś o ±10) bez kosztu; przegrane frakcje dostają +16 napięcia, pozostałe +8 | 0 | 10 |
| Chrześcijaństwo Zachodnie | Legat papieski | +15 zaufania z wybraną religią | 20 | 10 |
| Zoroastryzm | Święty Ogień | usuwa całą obcą presję z własnej prowincji i przez 5 tur nie dopuszcza nowej | 20 | 8 |
| Koptyjski Kościół | Ojciec Pustyni | misja kaznodziei w prowincji odległej najwyżej o 3 kroki, poza limitem misji | 25 | 10 |
| Religie Arabskie | Targ w Mekce | mając Mekkę: +15 współpracy gospodarczej z każdym sąsiadem | 20 | 12 |
| Religie Słowiańskie | Święto Kupały | −10 napięcia we wszystkich frakcjach | 20 | 12 |

Pierwotne Wezwanie Ummy (mniejsze zmęczenie wojną) odpadło: to samo robi Sobór Pokojowy, dostępny dla gracza każdej religii.

- Te same reguły dla gracza i NPC. Religie powstałe ze schizmy nie mają akcji.
- Akcja nie zajmuje miejsca edyktu ani soboru. Wyjątkiem jest Sobór cesarski: to akcja doktrynalna tej tury.
- Szansa bitwy od razu uwzględnia Wezwanie Ummy. Siła armii zależy też od prestiżu, więc dopóki premia działa, liczy się tak, jakby wydane 20 prestiżu nadal było; inaczej akcja osłabiałaby armię.
- Święty Ogień: kaznodzieje obecni w prowincji zostają, ale w tym czasie nic nie dodają; licznik nawrócenia się zeruje. Zmiana właściciela prowincji gasi ogień.
- Ojciec Pustyni: obowiązują zakazy zwykłych kaznodziejów poza wspólną granicą i limitem (wojna, sojusz, ostatnia prowincja), a wysłanie podnosi napięcie o 10. Mnicha widać na mapie, a obrońca może go stłumić.
- Legat i Targ pomijają religie pokonane i te, z którymi trwa wojna.

### 8b: NPC

NPC używa akcji z szansą 25% na turę, gdy ma powód i co najmniej 50 prestiżu (Sobór cesarski jest darmowy, więc progu nie ma). Koptowie wysyłają mnichów dopiero po `NPC_GRACE_TURNS`, jak zwykłych kaznodziejów; pozostałe akcje działają od początku.

| Religia | Powód |
|---|---|
| Islam | prowadzi wojnę, w której mobilizacja się skończyła |
| Chrześcijaństwo Wschodnie | oś odeszła od początkowej o co najmniej 10 i drażni frakcje; sobór cofa ją w stronę początkowej |
| Chrześcijaństwo Zachodnie | jest religia bez wojny i z niskim napięciem, której zaufanie po legacie przekroczy próg soboru albo sojuszu |
| Zoroastryzm | obca presja we własnej prowincji powyżej 60; wybiera najbardziej zagrożoną |
| Koptyjski Kościół | w zasięgu jest dozwolona prowincja; wybiera tę z największą własną presją |
| Religie Arabskie | mają Mekkę i sąsiada bez wojny i bez sojuszu |
| Religie Słowiańskie | napięcie którejś frakcji powyżej 40 |

### 8b: UI

- Karta akcji w zakładce Wiara, pod kartą cechy: opis, koszt i stan (gotowa, za ile tur, ile tur premii zostało). Akcje bez celu mają przycisk na karcie. Akcje z celem mają na niej przycisk, który przenosi do zakładki z celem.
- Legat ma przycisk w zakładce Świat przy wybranej religii, a Święty Ogień i Ojciec Pustyni w panelu prowincji. Panel pokazuje też, że prowincja jest chroniona.
- Przed użyciem widać skutek, a gdy akcja jest niedostępna, powód.
- Ekran wyboru religii pokazuje nazwę i opis akcji. Akcje NPC, które dotyczą gracza, są w podsumowaniu tury.

### 8b: testy i pomiar

- Test każdej akcji i każdej reguły NPC; losowy gracz w testach całych partii używa akcji.
- 70 biernych partii przed zmianą i po niej, a Święty Ogień dodatkowo osobno. Balans zostaje do etapu 9, chyba że akcja całkiem popsuje rozgrywkę; wtedy decyduje użytkownik.

### 8b: pomiar po wdrożeniu (kod `acb8a5f`, 2026-12-28)

Bez okna, bierny gracz, 7 religii × 10 ziaren, limit 200 tur, bez strojenia. „Przed” to kod `5a14447`. Wynik wersji z planu i po wdrożeniu jest ten sam. Kolumna „sam Święty Ogień” pochodzi z prototypu.

| | Przed | Po | Sam Święty Ogień |
|---|---|---|---|
| koniec: najwcześniejszy / mediana / najpóźniejszy | 48 / 58,5 / 153 | 47 / 57,5 / 200 | 48 / 58 / 162 |
| wygrane: Zoroastryzm / Koptowie / Słowianie | 20 / 22 / 15 | 26 / 15 / 15 | 26 / 19 / 15 |
| wygrane: Bizancjum / Religie Arabskie / Zachód / islam | 5 / 7 / 0 / 1 | 11 / 3 / 0 / 0 | 5 / 5 / 0 / 0 |
| wojny na partię | 6,6 | 5,8 | 6,1 |
| sojusze na partię | 4,7 | 6,4 | 4,5 |

Użycia przez NPC w 70 partiach: targ 225, mnich 165, legat 125, Wezwanie Ummy 48, Święty Ogień 45, Święto Kupały 39, Sobór cesarski 3.

Do etapu 9:

- Sobór cesarski NPC prawie nie występuje, bo osie Bizancjum rzadko odchodzą o 10 od początkowych.
- Zoroastryzm wygrywa najczęściej (26 z 70), a sam Święty Ogień wystarcza do tego wyniku.
- Zachód i islam nie wygrały ani razu.
- Cztery partie trwały do limitu 200 tur (przed etapem żadna). Są wliczone w wygrane: Zoroastryzm 2, Koptowie 1, Bizancjum 1.
- Odmiana w `UIConstants.ACTION_INFO` i `OwnActionTexts` („3 kroki”) pasuje do obecnych liczb. Po strojeniu trzeba ją przejrzeć.
- Do rundy wyglądu paneli: w `ActionPanel` sojusz, misjonarze i wasalstwo nie włączają blokady kliknięcia po użyciu (legat już tak), a legat i „Zwolnij wasala” mają tę samą ikonę.

## Etapy 9–11: podział po recenzji projektu (decyzja z 2026-12-29)

Zastępuje pierwotny etap 9 (ogłoszenia i samo strojenie). Testy z ludźmi są po naprawie podstaw, żeby testerzy nie zgłaszali znanych błędów.

| Etap | Zakres |
|---|---|
| 9a. Porządki | „Wyjdź z gry” ukryte w przeglądarce, README, podział `CLAUDE.md` |
| 9b. Podstawy | wpływ prestiżu na siłę armii, casus belli bez wpływu na szansę, korzyść i koszt krańców doktryny, warunki zwycięstwa, na końcu zgrubne strojenie |
| 9d. Własne ziemie | przed 9c: co robić u siebie bez ataku na sąsiadów, zmiany liczby wiernych, zaufanie za wspólną wojnę |
| 9e. Pogaństwo | przed 9c: kultura, która sama przyciąga sąsiadów, zamiast kaznodziejów |
| 9c. Pierwsze tury | brakujące ogłoszenia (pozycja 7 listy mechanik), krótkie wprowadzenie, podstawowe dźwięki, siła armii i suma wiernych na widoku, wyjaśnienia frakcji i spadków zaufania |
| 10. Testy z ludźmi | wersja 0.3.0 w przeglądarce, 3–5 osób, lista pytań |
| 11. Po testach | dokładne strojenie, uproszczenie albo usunięcie reguł, których gracze nie zauważają (w tym koalicji) |

Potem zapis partii i język angielski. Pozycje „wypada” wracają do rozważenia po etapie 11. Uwagi „do etapu 9” w całym specu dzielą się tak:

- **9b:** te, które dotyczą podstaw z tabeli (siła armii, casus belli, doktryna, warunki zwycięstwa, długość partii);
- **9c:** znane usterki UI, żeby nie trafiły do testerów: brak blokady kliknięcia po sojuszu, misjonarzach i wasalstwie, wyjście ze zwierzchnictwa bez potwierdzenia, kilka okienek klęski po kolei;
- **11:** pozostałe.

Uwaga gracza z 2026-12-30: wszystkie religie działają na szkielecie wziętym ze skodyfikowanych monoteizmów, a zdecentralizowane pogaństwo było innym systemem. Dotyczy Słowian i Religii Arabskich:

- **9c, same teksty:** własne nazwy czynności zamiast kościelnych, np. „wiec” zamiast soboru i „zmiana obyczaju” zamiast edyktu. Zasady bez zmian; nazwy do ustalenia w projekcie 9c.
- **11, do rozważenia po testach:** odmienne zasady pogaństwa, np. brak schizm, za to luźno związane prowincje, które łatwiej odpadają i łatwiej wchłaniają obce kulty. To nowa mechanika, więc wymaga decyzji i ponownego strojenia.

Uwagi drugiego gracza z 2026-12-30 (wersja 0.3.0). Wszystkie do **9c**, tylko interfejs i teksty, bez zmiany zasad:

- **Orientacja w grze:** „ciężko się połapać”; razem z wcześniejszą uwagą o braku samouczka potwierdza potrzebę krótkiego wprowadzenia.
- **Siła armii:** gra ją liczy, ale nie pokazuje. Porównanie „Ty i przeciwnik” ma być widoczne przed wypowiedzeniem wojny.
- **Suma wiernych religii:** dziś widać tylko wiernych pojedynczej prowincji, a od sumy zależy siła armii.
- **Frakcje:** strzałki na karcie nie mają wyjaśnienia. Napisać wprost, jaka zmiana doktryny zadowoli frakcję.
- **Przyczyna spadku zaufania:** gracz powiązał spadek z przyjęciem idei, choć zaufanie obniża tylko interdykt. Przy każdym spadku podać powód i sprawcę.
- **Kaznodzieje i sojusze:** gracz uznał, że sojusz dwóch sąsiadów blokuje jego kaznodziejów. Napisać, co ich naprawdę blokuje (własny sojusz albo wojna z właścicielem prowincji) i że sojusznicy pomagają tylko w wojnie.

Siódma uwaga, o liczniku Słowian ruszającym dopiero po zdobyczy, znika razem z tym warunkiem w 9b-2.

**Nowa kolejność (decyzja użytkownika z 2026-12-30): 9d → 9e → 9c → 10 → 11.** Samouczek i ogłoszenia powstają po zmianie zasad. Powodem są uwagi trzeciego gracza, który chce też testować kolejne wersje:

- **Własne ziemie:** kto nie chce atakować sąsiadów w pierwszych turach, nie ma co robić (gra wciąga do około 9. tury). Liczba wiernych w prowincji dziś nigdy nie rośnie, a od 9b-1 zależy od niej głównie siła armii. Do 9d.
- **Wspólna wojna** przeciw jednemu wrogowi nie podnosi zaufania. Do 9d.
- **Słowianie:** politeiści nie wysyłali kaznodziejów, ich kultura sama przyciągała sąsiadów. Do 9e, zastępuje punkt „odmienne zasady pogaństwa” z etapu 11.
- **Nowe religie** (gracz proponuje Celtów albo ludy stepowe): po etapie 11. Do VII wieku lepiej pasują ludy stepowe.

Decyzje użytkownika do 9d (2026-12-30), dwie części scalane osobno:

- **9d-1:** wierni przybywają w pokoju, a giną w bitwach (przegrany traci więcej; obrońca w atakowanej prowincji, napastnik w tej, z której uderzył); u walczących wzrost się zatrzymuje. Do tego akcja na własnej prowincji i zaufanie za wspólną wojnę.
- **9d-2:** losowe kataklizmy i modlitwa, która zastępuje opiekę nad wiernymi (decyzja z 2026-12-30). Projekt w sekcji „Etap 9d-2”.

## Etap 9b: podstawy balansu (decyzje z 2026-12-29)

Dwie części, każda scalana osobno: **9b-1** (armia, powód wojny, doktryna) i **9b-2** (własne zwycięstwa, zgrubne strojenie). Liczby są punktem wyjścia do strojenia, zasady są ustalone.

### 9b-1: siła armii

- Siła = 30% wiernych + połowa prestiżu (dziś 10% i dwukrotność). Dalej działają doktryna, cechy, własne akcje, zmęczenie i teren.
- Powód: na starcie prestiż dawał od 57% siły (Słowianie) do 93% (islam, Zachód), więc podbój prawie nie wzmacniał, a wydatki na dyplomację osłabiały armię.

### 9b-1: powód wojny

- Premia `CB_BONUS` działa tylko dla napastnika, przez całą wojnę: gdy uderza i gdy broni zajętej ziemi. Obrońca i wspierający obu stron jej nie dostają.
- Spór graniczny nadal nie daje premii i kosztuje dwa razy więcej.
- Prognoza przed wypowiedzeniem i szansa na mapie liczą się z tą premią same, bo używają `win_chance`.

### 9b-1: krańce doktryny

Kraniec to wartość osi co najmniej 65 albo najwyżej 35. Skutki są lustrzane, środek jest neutralny.

| Oś | Od 65 w górę | Od 35 w dół |
|---|---|---|
| A Dogmatyzm | obca presja −25%, presja własnych kaznodziejów −25% | presja własnych kaznodziejów +25%, obca presja +25% |
| B Hierarchia | koszt dyplomacji −20%, napięcie frakcji rośnie o 25% szybciej | napięcie rośnie o 25% wolniej, koszt dyplomacji +20% |
| C Synkretyzm | przyrost zaufania z akcji +20%, siła armii −15% | siła armii +15%, przyrost zaufania −20% |
| D Transcendencja | +2 prestiżu na turę, zmęczenie wojną rośnie o 25% szybciej | zmęczenie rośnie o 25% wolniej, −2 prestiżu na turę (nie poniżej zera) |

- Zastępują `AXIS_STRENGTH_MODIFIERS` oraz premie Hierarchii i Synkretyzmu w `DiplomacyManager`. Mnożą się z cechami religii.
- „Obca presja” to sąsiedztwo i kaznodzieje. Kaznodziejów dotyczą naraz doktryna wysyłającego i właściciela prowincji.
- Przyrost zaufania dotyczy misjonarzy i soboru ekumenicznego. Legat papieski daje stałą wartość.
- Zmęczenie: tylko strony wojny, nie wspierający.
- Progi akcji, sojuszy, soborów i powodów wojny zostają bez zmian.
- Wszystkie mnożniki daje jedna klasa silnika, a UI bierze z niej opisy, więc liczby w tekstach zgadzają się z zasadami.
- **UI:** przy każdym suwaku w oknie „Wiara” widać, co daje obecne położenie, a po wybraniu kierunku także to, co zmieni edykt i sobór. Na pasku są zaznaczone progi 35 i 65.

### 9b: pomiar prototypów (2026-12-29)

Po 350 partii na wariant (7 religii × 50). NPC losują bez ustalonego ziarna, więc każdy pomiar wychodzi trochę inaczej. Pierwsza wersja tabeli miała tylko po 70 partii i była za mało dokładna (ten sam kod dał medianę 57, a potem 53,5), dlatego w strojeniu mierzymy co najmniej 350. „Aktywny” gracz to prosty automat: wysyła kaznodziejów, wypowiada wojnę przy szansie od 50% i uderza tam, gdzie szansa jest największa.

| Wariant | Mediana, bierny | Mediana, aktywny | „Święte miejsca” kończą (bierny / aktywny) |
|---|---|---|---|
| kod przed 9b | 52 | 49 | 159 / 163 |
| 9b-1 (wdrożone) | 54 | 50 | 152 / 135 |
| 9b-1 + nowe własne zwycięstwa | 59 | 52 | 195 / 216 |
| to samo bez „świętych miejsc” | 75,5 | 78,5 | 0 / 0 |

- **Wspólne zwycięstwo „święte miejsca” kończy 40–60% partii**, najczęściej wygrywają nim Koptowie po zdobyciu Jerozolimy. Bez jego zmiany cel około 100 tur jest poza zasięgiem. **Rozstrzygnięte 2026-12-29:** utrudniamy je w 9b-2 (niżej).
- Zachód zaczyna wygrywać własnym zwycięstwem (22 z 350 biernych partii). Islam nie wygrał własnym ani razu.
- Bez „świętych miejsc” najczęściej wygrywają Słowianie (157 z 350 biernych partii), czyli ponad cel 30%.

### 9b-2: własne zwycięstwa

Każde trzeba utrzymać przez 10 kolejnych tur.

| Religia | Warunki |
|---|---|
| Islam | Mekka, Jerozolima, razem 4 prowincje |
| Chrześcijaństwo Zachodnie | Rzym, razem 5 prowincji, prestiż co najmniej 600 |
| Chrześcijaństwo Wschodnie | Konstantynopol, Lewant, Jerozolima, Aleksandria, Rzym |
| Zoroastryzm | Persepolis, razem 8 prowincji |
| Koptyjski Kościół | Aleksandria, Egipt, Abisynia i 2 inne prowincje, Transcendencja od 85, trzy frakcje z napięciem poniżej 50 |
| Religie Słowiańskie | siedem świętych gajów i 4 inne prowincje (razem 11), Dogmatyzm i Hierarchia najwyżej 30 |
| Religie Arabskie | bez zmian warunków (dziś 15 tur) |

- Prowincje bezpośrednich wasali liczą się patronowi, także święte miejsca. Dopóki religia jest wasalem, jej własne zwycięstwo się nie nalicza, więc nikt nie wygrywa ziemią, którą liczy patron.
- „Inne prowincje” u Słowian i Koptów zastępują warunek wygranej wojny albo zdobytej prowincji (`homeland_secured`). Sama wygrana wojna już nie wystarcza.
- Wspólne zwycięstwo „święte miejsca” (`holy_land`) wymaga wszystkich własnych świętych miejsc i co najmniej trzech cudzych zamiast jednego, nadal przez 20 tur (decyzja użytkownika z 2026-12-29). Pomiar to potwierdził: kończy tak 0–2 z 350 biernych partii, przy dwóch cudzych 14.
- Dominacja, hegemonia i przegrane bez zmian. Zwycięstwa wspólne liczą tylko własne prowincje.

### 9b-2: zgrubne strojenie

Po 350 partii na wariant. Cele:

- mediana końca biernych partii około tury 100;
- żadna religia nie wygrywa więcej niż 30% partii;
- każda religia wygrywa własnym zwycięstwem choć raz, a jeśli NPC tego nie potrafi, robi to prosty aktywny gracz.

Najpierw obniżamy liczby. Zmiana zachowania NPC wymaga decyzji użytkownika.

**Pomiar z 2026-12-30** (prototyp, liczby z tabeli wyżej). „Dążący” gracz to automat, który robi sobory w stronę wymaganych osi, uspokaja frakcje, prowadzi dyplomację i walczy najpierw o potrzebne prowincje.

| Bierny gracz | Mediana | Najczęstszy zwycięzca |
|---|---|---|
| dawny start, liczby wyjściowe z 2026-12-29 | 77 | Słowianie 46% |
| dawny start, Słowianie 11 prowincji, Zoroastryzm 6 | 97 | Słowianie 27% |
| nowy start islamu, liczby z tabeli (dwa pomiary prototypu) | 104 i 105 | Zachód 29% i 30% |
| **gotowy kod** (dwa pomiary) | 104 i 105 | Zachód 29% i 28% |

- Gotowy kod mierzy `tools/balance/measure.py`: 350 partii na tryb, bez błędów skryptu. Liczb z tabeli nie trzeba było zmieniać, ale Zachód jest na granicy celu 30%.
- **Do etapu 11:** cel 30% dotyczy biernego gracza. Gdy gracz ciągle prowadzi wojny i nawraca, mediana to 115, a Zachód i Zoroastryzm wygrywają po około 32% partii. Bizancjum w rękach dążącego gracza nie wygrało własnym ani razu na 50 partii, choć jako NPC wygrywa (11–14 z 350 biernych).
- **Dokładność:** przy 350 partiach udział zwycięzcy waha się o około 2,5 punktu procentowego, a wyniki pojedynczej religii (50 partii) jeszcze mocniej. Do dokładnego strojenia w etapie 11 używaj `--seeds 200` albo więcej.
- **Do decyzji w etapie 11:** pokonany patron nadal blokuje wasalowi własne zwycięstwo, dopóki ten nie wypowie zwierzchnictwa.
- Własnym zwycięstwem wygrywają jako NPC Zachód, Słowianie, Zoroastryzm i Bizancjum, a w rękach dążącego gracza także islam (4–10 z 50), Koptowie (kilka z 50) i Religie Arabskie.
- Religie Arabskie zostają przy dotychczasowych progach. Dążący gracz wygrywa nimi 42–43 z 50 partii w turze 86–96, ale tylko gdy najpierw uzbiera co najmniej 450 prestiżu; przy 350–400 nie wygrywa ani razu. Niższe progi dawały wygraną już w turze 42–75.
- Zoroastryzm w rękach dążącego gracza wygrywa około 36 z 50 partii. Zostawione do etapu 11, bo jako NPC mieści się w celu.

### 9b-2: start islamu (decyzja użytkownika z 2026-12-30)

- Uboczny skutek: Arabia Północna to jedyna prowincja islamu, więc nie da się jej nawrócić, i Religie Arabskie na starcie nie mają jak użyć drugiej misji ze swojej cechy. Do obejrzenia w etapie 11.
- Islam zaczyna w Arabii Północnej, a Mezopotamia należy do Zoroastryzmu. Religiom Arabskim zostają Mekka i Jemen. Liczby startowych prowincji: islam 1, Zoroastryzm 3, Religie Arabskie 2.
- Powód historyczny (uwaga gracza): islam powstał w Mekce i Medynie, a Mezopotamia była perska do około 636–638 roku. Arabia Północna jest na mapie najbliższym odpowiednikiem okolic Medyny.
- Powód w grze: z Mezopotamii islam wygrywał własnym zwycięstwem najwyżej 1 z 50 partii.

## Etap 9d-1: własne ziemie (projekt przyjęty 2026-12-30)

Cel: spokojny gracz ma co robić u siebie, pokój jest inwestycją, a wojna kosztuje coś trwałego. Liczby są punktem wyjścia do pomiaru, zasady są ustalone. Cele pomiaru jak w 9b-2: mediana biernych około 100 tur, nikt powyżej 30%.

**1. Wzrost w pokoju**
- Prowincja zyskuje co turę 1% wiernych, co najmniej 2.
- Limit to 150% wiernych ze startu gry.
- Religia, która prowadzi wojnę albo wspiera kogoś w wojnie, nie rośnie nigdzie.

**2. Straty w bitwach**

| Kto | Po przegranej bitwie | Po wygranej |
|---|---|---|
| strona wojny | 10% | 5% |
| pomagający ze wspólną granicą | 3% | 1,5% |
| pomagający z daleka | 1,5% | 0,75% |

- Straty pomagającego to strata strony razy jego udział w sile (`SupportManager.SHARE`, `SHARE_WITHOUT_CONTACT`). Tracą tylko ci, którzy pomagali w tej bitwie.
- Obrońca traci wiernych w atakowanej prowincji, napastnik w sąsiadującej z nią własnej prowincji, w której ma ich najwięcej, a pomagający w swojej prowincji z największą liczbą wiernych. Procent liczy się od tej prowincji.
- Pomoc sojusznika nie zmniejsza strat strony wojny.
- Podsumowanie tury podaje straty, a wezwanie na pomoc uprzedza o nich.

**3. Świątynia**
- Pierwsza kosztuje 60 prestiżu, każda kolejna o 20 więcej. Budowa trwa 5 tur, jedna naraz na religię, jedna na prowincję.
- Gotowa daje prowincji wzrost 2% zamiast 1% i limit 200% zamiast 150%, a religii 1 prestiżu na turę (decyzja z 2026-12-30, po pomiarze).
- Koszt stojących i budowanych świątyń liczy się do „hegemonii prestiżu” tak, jakby nie został wydany, u wszystkich porównywanych religii. Do siły armii i warunku 600 prestiżu Zachodu się nie liczy.
- Przepada, gdy prowincja zmieni właściciela.
- Widać ją na mapie. Nazwa zależy od religii (świątynia, kościół, meczet, święty gaj, świątynia ognia), działanie jest to samo.
- NPC też budują: tylko w pokoju, z szansą 20% na turę, w prowincji z największą liczbą wiernych i z zapasem 60 prestiżu ponad koszt. Zachód zachowuje zapas 600, bo tyle wymaga jego własne zwycięstwo.

**4. Zaufanie za wspólną wojnę**
- Dwie religie walczące z tym samym wrogiem, jako strona albo pomagający, zyskują do siebie 2 punkty zaufania na turę, najwyżej do 50 (próg sojuszu).
- Nie działa, gdy te dwie religie walczą też ze sobą.

**5. Interfejs**
- Okno prowincji: „Wierni: 230 z 330, +2 na turę”, a gdy wzrostu nie ma, powód.
- Suma wiernych religii na górnym pasku (przeniesione z 9c).

NPC, decydując o pomocy w wojnie, nie biorą strat pod uwagę. Pomiar pokazał, że się przez to nie wykrwawiają.

**Pomiar prototypu z 2026-12-30** (bierny gracz):

| Wariant | Partie | Mediana | Najczęstszy zwycięzca |
|---|---|---|---|
| dzisiejsze zasady | 175 | 104 | Zachód 31% |
| wzrost, straty, zaufanie | 175 | 104 | Bizancjum 25% |
| ze świątyniami, bez poprawek | 350 | 70 | Bizancjum 19% |
| koszt liczony do hegemonii, zapas Zachodu | 350 | 102 | Zachód 25% |
| **do tego 1 prestiżu na turę** | 350 | 116 | Słowianie 29% |

- Bez poprawek NPC wydawały prestiż na świątynie, a ten, kto nie budował, szybko wygrywał hegemonią.
- Bez prestiżu ze świątyni bierny gracz, który budował, wygrywał rzadziej (26% partii) niż ten, który nie robił nic (36%). Z prestiżem jest 23% do 21–23%, a hegemonią kończy się 9% partii zamiast 31%.
- W partii ginie średnio około 2700 wiernych stron wojen i 500 wiernych pomagających.
- Mediana 116 jest tuż nad celem 85–115. Najpierw stroimy koszt świątyni i tempo wzrostu.
- **Do etapu 11:** gdy gracz dużo walczy albo dąży do celu i buduje, Zoroastryzm wygrywa 38–39% partii (bez prestiżu ze świątyń około 31%).

**Pomiar gotowego kodu z 2026-12-30** (liczby bez zmian względem projektu, zero błędów):

| Gracz | Partie | Mediana | Najczęstszy zwycięzca | Gracz wygrywa |
|---|---|---|---|---|
| bierny | 1400 | 111–112 | Słowianie 28,5% | 21% |
| bierny, tylko buduje | 350 | 121 | Słowianie 24%, Zoroastryzm 24% | 24% |
| wojujący | 350 | 102 | Zoroastryzm 35% | 6% |
| dążący do celu | 350 | 93 | Zoroastryzm 44% | 38% |

- Pierwszy pomiar biernych dał Słowianom 32%, następne 30% i 26% (700 partii). Niższy limit wiernych (130% i 160%), droższa świątynia i wolniejszy wzrost dały 26–29%, czyli różnicę w granicach szumu, więc liczby zostały.
- **Do etapu 11:** Zoroastryzm w partiach z wojującym albo dążącym graczem. Dążący gracz wygrywa nim 44 z 50 partii, a bez niego często kończy hegemonią. Ranking po 200 turach liczy sam prestiż, więc budowanie pod koniec gry szkodzi; do rozważenia, czy ma liczyć koszt świątyń.

## Etap 9d-2: kataklizmy i modlitwa (projekt przyjęty 2026-12-30)

Cel: świat jest mniej przewidywalny, a gracz ma w pokoju jeszcze jedną decyzję. Liczby są punktem wyjścia do pomiaru, zasady są ustalone. Cele pomiaru jak w 9b-2: mediana biernych około 100 tur, nikt powyżej 30%. W grze mówimy „kataklizm”, bo „klęska” oznacza przegraną wojnę.

**1. Kataklizmy**
- Co turę 25% szans na jeden kataklizm w losowej prowincji świata, przez pierwsze 10 tur żadnego. Każda prowincja jest tak samo narażona.
- **Trzęsienie ziemi:** od razu 10% wiernych, z szansą 25% burzy świątynię.
- **Głód:** 4 tury po 2% wiernych, bez przyrostu. Pierwszy ubytek od razu, w turze wybuchu (tak samo przy zarazie).
- **Zaraza:** 4 tury po 4% wiernych, bez przyrostu; co turę 15% szans, że przejdzie do jednej sąsiedniej prowincji, także cudzej. Potem prowincja jest odporna przez 20 tur.
- Kataklizm nie zmniejsza liczby wiernych poniżej połowy stanu ze startu gry. Trwa dalej, gdy prowincja zmieni właściciela.

**2. Modlitwa o ratunek** (przycisk w oknie własnej prowincji)
- Kosztuje 15 prestiżu. Jedna modlitwa na turę w całej religii, razem z modlitwą o łaskę. Wynik jest znany od razu.
- Szansa: politeizm 50%, monoteizm 25% (Zoroastryzm liczy się jak monoteizm). Stojąca świątynia w tej prowincji dodaje 20 punktów, a każda niewysłuchana modlitwa 15. Po wysłuchanej licznik wraca do zera.
- Wysłuchana modlitwa, także o łaskę, przynosi prestiż, bo cud rozsławia religię: 20 u politeistów, 35 u monoteistów (decyzja z 2026-12-30, po pomiarze).
- Kończy głód albo zarazę. Monoteistom przywraca też połowę strat z tego kataklizmu.
- Po trzęsieniu ziemi modlić się można przez 5 tur: wraca ćwierć strat, u monoteistów połowa.

**3. Modlitwa o łaskę** (karta w zakładce Wiara)
- Ten sam koszt, limit i szansa, ale każda stojąca świątynia dodaje 5 punktów, najwyżej 20.
- Siła w bitwie: przez 5 tur armia +10%, u monoteistów +20%.
- Urodzaj: podwójny przyrost wiernych przez 5 tur, u monoteistów przez 10.
- Politeista wybiera bóstwo: Słowianie Peruna (bitwa), Mokosz (urodzaj), a o ratunek proszą Welesa; Religie Arabskie Hubala, Al-Lat i Manat. Monoteista dostaje to, co wynika z sytuacji: w wojnie (także gdy tylko w niej pomaga) siłę, w pokoju urodzaj.
- Nowej łaski nie można wyprosić, dopóki trwa poprzednia.

**4. NPC** modlą się najpierw o ratunek, a o łaskę tylko z zapasem prestiżu, tak jak przy świątyniach.

**5. Interfejs:** znak kataklizmu na mapie; w oknie prowincji czas do końca, ubytek i szansa przed kliknięciem; w podsumowaniu tury kataklizmy, liczba zmarłych i wynik modlitwy.

**Pomiar prototypu z 2026-12-30** (zero błędów):

| Gracz | Partie | Mediana | Najczęstszy zwycięzca | Gracz wygrywa |
|---|---|---|---|---|
| bierny, cud bez prestiżu | 175 | 102 | Bizancjum 29% | 41% |
| modlący się, cud bez prestiżu | 175 | 127 | Zoroastryzm 31% | 18% |
| **bierny** | 350 | 114,5 | Słowianie 27% | 23% |
| **modlący się** | 350 | 114 | Słowianie 28% | 18% |
| **modlący się i budujący** | 350 | 111 | Zoroastryzm 27% | 20% |
| **wojujący** | 350 | 102 | Zoroastryzm 43% | 8% |
| **dążący do celu** | 350 | 99 | Zoroastryzm 44% | 33% |

- Pogrubione wiersze mają prestiż za cud. Bez niego NPC wydawały prestiż na modlitwy, a gracz, który nie robił nic, wygrywał hegemonią, tak jak wcześniej przy świątyniach.
- Na partię biernego przypada około 29 kataklizmów i 750 zmarłych (w bitwach około 2800), a modlitwy przywracają około 240.
- W prototypie głód i zaraza zabierały wiernych 3 razy, nie 4, więc gotowy kod trzeba zmierzyć od nowa.
- Wezwania Ummy osobno nie zmierzono. Premie się łączą, a Wezwanie w odróżnieniu od modlitwy działa zawsze.
- **Do etapu 11 (decyzja z 2026-12-30):** Zoroastryzm przy wojującym graczu wygrywa 43% partii, przed 9d-2 było 35%.

**Pomiar gotowego kodu z 2026-12-30** (liczby bez zmian względem projektu, zero błędów):

| Gracz | Partie | Mediana | Najczęstszy zwycięzca | Gracz wygrywa |
|---|---|---|---|---|
| bierny | 1400 | 111,5 | Słowianie 27% | 19% |
| modlący się | 700 | 116 | Zoroastryzm 26% | 18% |
| modlący się i budujący | 700 | 111 | Słowianie 27% | 21% |
| wojujący | 350 | 108,5 | Zoroastryzm 43% | 9% |
| dążący do celu | 350 | 98 | Zoroastryzm 45% | 34% |

- Tylko pomiar biernego powstał po poprawkach z recenzji. Modlącego się powtórzono po nich na 350 partiach: mediana 114, gracz wygrywa 24%.
- Na partię biernego przypada 29 kataklizmów i około 1030 zmarłych (w bitwach około 3300), modlitwy przywracają około 290.
- Modlitwa nie zwiększa szans na zwycięstwo. Większy prestiż za cud (25/40) prawie nic nie zmienił i podniósł Słowian do 28–30%, a niższy koszt (10) do 34%, więc liczby zostały.
- **Do etapu 11:** Bizancjum w rękach dążącego gracza wygrywa własnym zwycięstwem tylko 2 z 200 partii (w 9b-2: 0 z 50), choć jako NPC robi to regularnie.
- Przywróceni wierni nie przekraczają limitu prowincji (poprawka po recenzji).

## Etap 9e: kultura pogan (projekt przyjęty 2026-12-30)

Cel: religie pogańskie rozchodzą się inaczej niż monoteizmy. Nie wysyłają kaznodziejów, sąsiadów przyciąga ich kultura (uwagi dwóch graczy z 2026-12-30). Liczby przyjęte 2026-12-30 po pomiarze prototypu (niżej). Cele pomiaru jak w 9b-2: mediana biernych około 100 tur, nikt powyżej 30%.

**1. Kultura** (każda religia z rodziny `pagan`: Słowianie, Religie Arabskie i ich schizmy; tak samo gracz i NPC)
- Pogańska religia nie może wysłać kaznodziejów.
- Do 50 punktów presja rośnie jak bierna: 2 na turę od każdej sąsiedniej prowincji, 1 w górach i na pustyni, razy siła kultury tej prowincji (punkt 2) i odporność celu.
- Powyżej 50 rośnie dalej, w tempie 27% (w projekcie 30%, zmienione po pomiarze gotowej gry), i nie opada, dopóki kultura działa. Nawrócenie bez zmian: powyżej 85 przez 3 tury, nigdy ostatnia prowincja.
- Powyżej 50 kultura nie działa na sojusznika ani na przeciwnika w wojnie; presja opada wtedy do 50, tak jak po odejściu kaznodziejów.

**2. Siła kultury prowincji** (mnożniki)
- Liczba prowincji religii: 7 podzielone przez tę liczbę, najwyżej 3,5 (pomysł użytkownika z 2026-12-30: rozległa kultura jest niejednolita, więc słabsza).
- Wierni: obecna liczba podzielona przez stan ze startu gry.
- Stojąca świątynia: +50%.
- Plemienny pluralizm: +50% (zamiast dodatkowej misji kaznodziejów).
- Oś A: niski Dogmatyzm +25%, wysoki −25%, tak jak u kaznodziejów.

**3. Święto** (przycisk w oknie własnej prowincji granicznej)
- Kosztuje 20 prestiżu, trwa 5 tur i potraja kulturę tej prowincji. Jedno naraz w całej religii.
- Nie podnosi napięcia i nie kończy początkowego okresu pokoju.
- NPC świętują, gdy po zapłacie zostaje im zapas prestiżu.

**4. Obrona** bez zmian: stłumienie wpływów (−25) albo dialog (−10).

**5. Interfejs:** w oknie obcej prowincji postęp kultury i z czego wynika; w oknie własnej granicznej przycisk święta; na mapie ludziki przy ognisku; w podsumowaniu tury prowincja, która sama przyjęła wiarę.

**Pomiar prototypu z 2026-12-30** (zero błędów, w nawiasie liczba partii):

| Wariant | Mediana biernych | Słowianie | Zoroastryzm | Dążący Słowianie | Dążący Arabowie |
|---|---|---|---|---|---|
| zasady sprzed 9e (175) | 109 | 27% | 22% | 8 z 50 | 34 z 50 |
| pierwszy projekt: tempo 50%, bez liczby prowincji, święto ×2 (175) | 101 | 44% | 25% | – | – |
| tempo 30%, pluralizm ×6, święto ×2 (350) | 104 | 31% | 25% | 1 z 50 | 17 z 50 |
| tempo 30%, liczba prowincji, święto ×2 (350) | 114 | 27% | 30% | 5 z 50 | 20 z 50 |
| tempo 30%, liczba prowincji, święto znosi spowolnienie (175) | 97 | 47% | 20% | 6 z 50 | 27 z 50 |
| **przyjęte: tempo 30%, liczba prowincji, święto ×3** (175) | 104 | 28% | 33% | 8 z 50 | 22 z 50 |

- Bez premii za małą liczbę prowincji Arabowie prawie nie nawracali (0,26 prowincji na partię), a z nią 1,17. Słowianie nawracają 1,56, przed 9e 1,17.
- Wojujący poganin wygrywa 6 ze 100 partii (zmierzone ze świętem ×2), przed 9e 2 ze 100.
- **Do etapu 11:** Arabowie dążący do celu wygrywają rzadziej niż przed 9e, przyczyna nieznana.

**Pomiar gotowej gry z 2026-12-31** (zero błędów skryptu)

Bierny gracz, dobór tempa powyżej 50 (po 1400 partii):

| Tempo | Mediana | Słowianie | Zoroastryzm |
|---|---|---|---|
| 30% | 105 | 33% | 27% |
| **27% (przyjęte)** | 113 | 29,8% | 26% |
| 25% | 119 | 24% | 28% |

Rzadsze święta NPC (10% na turę) nie pomogły: Słowianie 34% (700 partii).

Pozostałe tryby z tempem 27% (po 350 partii, w nawiasie wygrane gracza z 50 partii daną religią):

| Gracz | Mediana | Najczęstszy zwycięzca | Gracz wygrywa |
|---|---|---|---|
| bierny, ale świętuje | 115,5 | Zoroastryzm 38% | 18% |
| wojujący | 103 | Zoroastryzm 45% | 7% (Słowianie 6, Arabowie 7) |
| dążący do celu | 94,5 | Zoroastryzm 45% | 22% (Słowianie 6, Arabowie 22) |

- **Kultura na początku gry (decyzja użytkownika z 2026-12-31):** przez pierwsze 20 tur kultura NPC zatrzymuje się na ziemiach gracza na 50, chyba że gracz zaatakuje tę religię pierwszy. Bez tego bierny gracz tracił pierwszą prowincję już około 14–25 tury (6 partii na religię), przed 9e około 27–46. Pomiar z ochroną (1400 biernych partii): mediana 111, Słowianie 29%, Zoroastryzm 26%. Pozostałe tryby zmierzono bez ochrony.

## Etap 9c: pierwsze tury (projekt 9c-1 przyjęty 2026-12-31)

Zasady gry się nie zmieniają, więc etap nie wymaga prototypu ani strojenia. Dwie części:

- **9c-1. Gra tłumaczy, co się dzieje:** opisana niżej.
- **9c-2. Samouczek i dźwięki:** osobny projekt po 9c-1, bo samouczek ma opisywać gotowe okna. Przyjęta forma: krótkie okno na początku (kim jesteś, jak wygrasz, co Ci zagraża), potem na mapie lista „Pierwsze kroki” z 5–6 zadaniami dobranymi do religii. Kliknięcie prowadzi we właściwe miejsce, wykonane zadanie się odhacza, listę można zamknąć i otworzyć ponownie z menu gry.

Przegląd kodu z 2026-12-31: odliczanie do zwycięstw, szansa najlepszego ataku z listą pomocników, suma wiernych, potwierdzenie wyjścia ze zwierzchnictwa oraz blokada kliknięcia po sojuszu, wymianie i wasalstwie już działają.

### 9c-1: co widzi gracz

1. **Siła armii.** Okno Świat przy każdej religii: „Siła armii: Ty 420, oni 610”, a w dymku składniki (wierni, prestiż, doktryna, zmęczenie, premie). To samo przy szansie ataku przed wypowiedzeniem wojny. Bez pomocników, terenu i premii za powód wojny, bo te są już w szansie ataku.
2. **Frakcje.** Zdanie zamiast samych strzałek, np. „Zadowoli ich: więcej Hierarchii, mniej Synkretyzmu”, i informacja, czy obecna doktryna ich drażni.
3. **Zmiany zaufania.** Podsumowanie tury podaje przy interdykcie, o ile spadło zaufanie. W oknie Świat przy zaufaniu widać ostatnią jednorazową zmianę: ile, dlaczego, kto i w której turze. Powolny dryf i zaufanie za wspólną wojnę się tu nie liczą. Relacja zapamiętuje tę zmianę; to jedyny dodatek w silniku.
4. **Kaznodzieje.** Przy przycisku: sojusze między innymi religiami nie przeszkadzają, blokuje tylko własny sojusz albo wojna z właścicielem.
5. **Ostrzeżenia nad mapą.** Zbliżająca się porażka gracza przez brak prowincji albo zbyt długie wasalstwo, z liczbą tur i przyczyną. Od 20 tur przed limitem: za ile koniec gry, że wygrywa najwyższy prestiż, i miejsce gracza. Totalna schizma zostaje przy ostrzeżeniu o frakcjach, bo jej odliczanie jest niepewne.
6. **Kilka klęsk naraz.** Tytuł okienka mówi „1 z 2”. Decyzje zostają osobne, bo każda zmienia doktrynę.
7. **Nazwy czynności** według tabeli.

### Nazwy czynności

| Chrześcijanie i Koptowie | Słowianie | Religie Arabskie | Islam | Zoroastryzm |
|---|---|---|---|---|
| Edykt | Zmiana obyczaju | Zmiana obyczaju | Fatwa | Orędzie magów |
| Sobór | Wiec | Rada plemion | Szura | Rada magów |
| Sobór ekumeniczny | Wspólny wiec | Wspólna rada | Wspólna narada | Wspólna narada |
| Wymiana posłów (dawniej Misjonarze) | Goście z darami | Goście z darami | Wymiana posłów | Wymiana posłów |
| Interdykt | Klątwa | Klątwa | Potępienie | Potępienie |
| Uczeni | Żercy | Wieszczowie | Uczeni | Magowie |
| Schizma | Rozłam | Rozłam | Rozłam | Rozłam |

- Zasady i koszty są te same. Dymek przycisku podaje, czemu nazwa odpowiada („działa jak sobór”).
- Nazwa zależy od tego, kto działa: interdykt Zachodu wobec Słowian to interdykt, a Słowian wobec Zachodu klątwa. Przy schizmie liczy się religia, która się dzieli.
- Religia ze schizmy używa nazw macierzystej.
- „Misjonarze” znikają z całej gry, bo mylili się z kaznodziejami, którzy nawracają.
- Sobór Pokojowy i sobór wasalski biorą nazwę od soboru, np. „Wiec pokojowy”. „Sobór cesarski” to własna akcja Bizancjum i zostaje.
- Identyfikatory w kodzie się nie zmieniają.

### 9c-2: wymiana posłów zależna od zaufania (przyjęte 2026-12-31)

Powód: Słowianie zaczynają z zaufaniem 15–20, wymiana wymagała ponad 30, a zaufanie do religii spoza rodziny samo nie rośnie powyżej 5 (irańskiej 20). Poza wspólną wojną nie było więc żadnej drogi do dyplomacji.

- Zaufanie nie blokuje wymiany. Poniżej 30 koszt rośnie o 0,5 za każdy brakujący punkt (przy 20: 15, przy 5: 23), potem mnożniki kontaktu i Hierarchii jak dotąd.
- Szansa, że druga strona zaufa: 35% + 1,3 punktu procentowego za punkt zaufania, od 50 pewna. Reszta po połowie: przyjmą podejrzliwie (wymiana trwa, zaufanie bez zmian) albo odmówią (koszt przepada, napięcie +5, wysyłający czeka 3 tury).
- Gracz widzi koszt i szanse przed kliknięciem, wynik od razu. Posłów do gracza rozstrzygają te same szanse, bez pytania.
- NPC wysyła posłów dopiero przy zaufaniu powyżej 20.

Pomiar na prototypie (bierny gracz 350 partii, dążący 210): dziś mediana 115,5, najczęściej Słowianie 26%, przy dążącym Zoroastryzm 46%. Bez ostrożności NPC Bizancjum 40% przy biernym, a wojen 13 zamiast 20 na partię. Z progiem 20 mediana 118, Bizancjum 26%, przy dążącym Zoroastryzm 28%.

Gotowy kod: bierny gracz (700 partii) mediana 117, Bizancjum 24%, Słowianie 23%, Zoroastryzm 20%; dążący (210 partii) mediana 98, Zoroastryzm 34%. Słowianie w rękach dążącego gracza 0 z 30 (wcześniej 2 z 30); do etapu 11, razem z medianą tuż ponad celem.

### 9c-2: samouczek (przyjęty 2026-12-31)

1. **Okno powitalne:** kim jesteś (religia, liczba prowincji, cecha), jak wygrasz (własny cel i czego brakuje), co Ci zagraża (20 tur ochrony, przegrane). Pole „Nie pokazuj w następnych partiach” zapisywane w `user://`. Wyłącza ono w następnych partiach także samoczynne pojawianie się listy „Pierwsze kroki”; lista zostaje w menu gry z postępem liczonym od początku partii, a w partii, w której pole zaznaczono, się pokazuje.
2. **Lista „Pierwsze kroki”** na mapie, 5–6 zadań bez nagród, w dowolnej kolejności, z kosztem i jednym zdaniem po co:
   - obejrzyj prowincję potrzebną do zwycięstwa (wszyscy oprócz Arabów) → prowincja na mapie,
   - sprawdź, czego chcą frakcje (wszyscy) → okno Frakcje,
   - zbuduj świątynię (wszyscy) → własna prowincja,
   - wyślij posłów albo gości z darami (wszyscy) → okno Świat,
   - wyślij kaznodziejów (wszyscy oprócz pogan) → obca prowincja przy granicy, z ostrzeżeniem, że to kończy ochronę u jej właściciela,
   - urządź święto (Słowianie, Arabowie) → własna prowincja przy granicy,
   - zmień doktrynę pod swój cel (Arabowie, Koptowie) → okno Wiara.
3. Lista znika po wykonaniu wszystkiego, można ją zwinąć, zamknąć i otworzyć ponownie z menu gry.

### 9c-2: dźwięki (przyjęte 2026-12-31)

Krótkie efekty bez muzyki, wygenerowane własnym skryptem, więc bez cudzej licencji: kliknięcie, koniec tury, wypowiedzenie wojny, wygrana i przegrana bitwa, nawrócenie, kataklizm, koniec gry (zwycięstwo i porażka to dwa warianty). W menu gry: głośność i wyciszenie, zapisywane razem z ustawieniem okna powitalnego.

## Etap 9f: pomoc przy kataklizmie (projekt przyjęty 2026-12-31)

Pomysł użytkownika: wysłani ludzie naprawdę ubywają u wysyłającego, zostają na miejscu i zwiększają presję jego religii.

- **Akcja „Wyślij pomoc”** w panelu cudzej prowincji z trwającym kataklizmem. Bez kosztu w prestiżu, raz na kataklizm i religię, nie w czasie wojny z właścicielem.
- **Ludzie:** 50 wiernych z najbliższej własnej prowincji, którą na to stać (zostaje co najmniej połowa stanu ze startu, prowincja nie jest okupowana). Tylu samo przybywa u celu, na stałe.
- **Presja** wysyłającego u celu rośnie o udział przybyszów w liczbie mieszkańców po przybyciu, najwyżej o 15. Prowincja chroniona Świętym Ogniem nie przyjmuje presji.
- **Zaufanie +8, napięcie −10.** Odmowy nie ma. Kataklizm trwa tyle samo.
- **NPC** też pomagają, sobie i graczowi; podsumowanie tury mówi, kto i ilu przysłał.
- **Mapa:** grupka ludzi idzie do miasta celu i tam zostaje.

NPC pomaga, gdy ufa właścicielowi powyżej 20, z szansą 25% na turę i prowincję, najwyżej raz na turę i nie w ostatnim rozliczeniu kataklizmu.

**Pomiar na prototypie** (350 partii na wersję, zero błędów; liczby przyjęte 2026-12-31):

| Wersja | Mediana | Najczęstszy zwycięzca | Gracz wygrywa | Wojny na partię |
|---|---|---|---|---|
| bez pomocy, bierny | 119 | Słowianie 25% | 25% | 19,5 |
| pomagają tylko NPC | 114 | Słowianie 25% | 26% | 20,1 |
| bierny gracz też pomaga | 112 | Bizancjum 25% | 26% | 19,8 |
| NPC dopiero od zaufania 35 | 122 | Bizancjum 26% | 26% | 19,9 |
| bez pomocy, dążący | 100 | Zoroastryzm 33% | 25% | 20,2 |
| dążący gracz pomaga | 102,5 | Zoroastryzm 34% | 29% | 19,6 |

Wojen nie ubywa, Słowianie nie są za mocni. Do etapu 11: Bizancjum przy dążącym graczu 24% zamiast 17%.

**Gotowa gra** (350 partii na tryb, zero błędów): bierny mediana 117, Bizancjum 26%; bierny, który pomaga, 114,5, Bizancjum 26%; wojujący 114,5, Zoroastryzm 33%; dążący 103, Zoroastryzm 31%, Bizancjum 22%. Pomocy na partię: 14, z pomagającym graczem 31.

### Pomiar odniesienia do etapu 11 (2026-12-31)

Od tego pomiaru ziarno wyznacza całą partię, więc ten sam kod daje te same wyniki (ten sam odcisk). Wcześniejsze tabele powstały bez tego. Po 350 partii, zero błędów:

| Gracz | Mediana końca | Najczęstszy zwycięzca | Gracz wygrywa | Odcisk |
|---|---|---|---|---|
| bierny | 117 | Słowianie 26% | 23% | `6c5c8ecca4ca` |
| dążący do celu | 100,5 | Zoroastryzm 33% | 28% | `ce2fea25a67b` |

Dążący gracz wygrywa na 50 partii: Zoroastryzm 32, Arabowie 29, Zachód 21, Koptowie 8, Islam 3, Bizancjum 3, Słowianie 2.

## Strojenie balansu na końcu (decyzja z 2026-12-25)

Zmiana z 2026-12-29: stroimy dwa razy, zgrubnie na końcu 9b i dokładnie w 11, po testach z ludźmi. Ogłoszenia (pozycja 7) powstają w 9c, po zgrubnym strojeniu.

Pierwotna decyzja: progi i liczby stroimy raz, po zamknięciu listy mechanik niżej. Do tego czasu znany stan: bierne partie kończą się z medianą około tury 58, zwykle wygraną Słowian albo Zoroastryzmu. Cel strojenia: NPC wygrywa z biernym graczem około tury 100.

Punkt wyjścia (70 biernych partii, 7 religii × 10 ziaren, symulacje bez zmian w repo, kod `a19c2fe`):

| Wariant | Słowianie | Zoroastryzm | Pozostali | Mediana końca |
|---|---|---|---|---|
| obecny kod | 40 | 23 | 7 | 58 |
| Słowianie bez kaznodziejów | 0 | 46 | 24 | 85 |
| żaden NPC bez kaznodziejów | 0 | 0 | 70 (Chrześcijaństwo Wschodnie 69, z tego 60 limit tur) | 200 |
| liczniki unikalne od tury 80 | 42 | 8 | 20 | 100 |

Warunek „wojna lub prowincja” Słowianie spełnili w 53 partiach obecnego kodu, w tym w 50 przez nawrócenie Tracji (najwcześniej tura 28). Czy nawrócona prowincja ma spełniać ten warunek, rozstrzygamy przy strojeniu.

Do strojenia trafia też hegemonia przez koszt uczonych (przeniesiona z etapu 5b).

Uwagi z etapu 6a do etapu 9:

- **Wasale a zwycięstwa:** próg „patron ma co najmniej 2 razy więcej prowincji” (`VASSAL_PROVINCE_RATIO`) utrudnia zwycięstwa liczone wasalami. Na starcie Chrześcijaństwo Zachodnie (2 prowincje) spełnia go tylko wobec islamu (1 prowincja), a Reformacja Apostolska wymaga 4 wasali. Sprawdzić, czy ta droga jest osiągalna.
- **`Wasal: klient` bez potwierdzenia:** przycisk działa od jednego kliknięcia, choć wyjście ze zwierzchnictwa kosztuje 10 prestiżu (i podnosi napięcie o 30). Rozważyć okno potwierdzenia.
- **Krótkie wojny o jedną prowincję dają więcej prestiżu niż jedna duża.** Przy koszcie wypowiedzenia 10: 4 wojny w 8 tur to +80 netto dla atakującego i −60 dla obrońcy, a jedna o 4 prowincje to +40 i −15, bo po pokoju nie ma rozejmu. Możliwości: rozejm albo premia +20 raz na parę na N tur.
- **Premia pokojowa podnosi średni prestiż NPC z 255 do 338:** zmierzyć ponownie hegemonię i próg 600 (`WESTERN_PRESTIGE_REQUIRED`) przy aktywnym graczu.

Uwagi z etapu 6b do etapu 9:

- **Zoroastryzm nie prowadzi dyplomacji** (0 umów w 70 partiach): zaufanie dochodzi najwyżej do 20, a najniższy próg wynosi ponad 30.
- **NPC nie zrywają sojuszy:** ani razu w 70 partiach, więc ta reguła jest na razie martwa. Koalicje, dotąd rzadkie (7 w 70 partiach), zniknęły. (Stan po 6b. Od etapu 7b sojusze zrywa głównie odmowa pomocy, a koalicje zwołują NPC; zob. uwagi z etapu 7b.)
- **Wasal NPC odchodzi po około 15 turach.** W 70 partiach (gracz przyjmuje propozycje) z 65 zakończonych patronatów 60 trwało 15–16 tur, a 5 krócej (2–12 tur, zagrożenie minęło). Z tych 60 wasali 59 było nadal zagrożonych, więc przyczyną jest reguła „5 tur przed porażką”, a nie próg napięcia 70. Dłużej trwały tylko patronaty nad wasalami, którzy już przegrali. Od gracza odeszło 8 wasali, w tym 6 po 16 turach. Wasal krąży między patronami (do 13 patronatów w jednej partii), a każdy nowy patron dostaje pełną premię.
- **Zwycięstwa liczone wasalami:** Pentarchia wymaga 3 wasali naraz, a Reformacja 4, i to niepokonanych. Skoro wasal NPC zostaje najwyżej około 16 tur, wszystkich trzeba zebrać w tym czasie. W pomiarze żaden patron nie miał naraz więcej niż jednego. Możliwości: późniejszy próg wypowiedzenia, brak licznika porażki u wasala NPC albo niższe wymagania obu zwycięstw.
- **Patronat i bunt w jednym rozliczeniu:** `suzerainty_block_reason` nie patrzy na napięcie frakcji, a `_process_vassal_revolts` działa po `_npc_diplomacy`. NPC z dominującą frakcją powyżej 80 może więc zostać wasalem i od razu się zbuntować; patron zatrzymuje premię (+20 prestiżu, +20 współpracy ekonomicznej). Ustalone z kodu; w pomiarze nie było żadnego buntu.
- **Zerwanie sojuszu z pokonanym:** `AIManager.hostile_allies` i `break_alliance` nie sprawdzają, czy sojusznik już przegrał, więc NPC może zapłacić 10 prestiżu za zerwanie martwego sojuszu. Ustalone z kodu; w pomiarze nie wystąpiło.
- **Dwa progi napięcia 50 stroić razem:** `AIManager.AI_DIPLOMACY_TENSION` (wybór partnera i zerwanie sojuszu) i `DiplomacyManager.CONSENT_TENSION_LIMIT` (zgoda na sojusz, sobór i patronat). Gdy pierwszy będzie niższy, NPC zerwie sojusz przy napięciu, przy którym zgadza się na nowy; gdy wyższy, będzie wybierać partnerów, z którymi sojusz jest niemożliwy.

Uwagi z etapu 7a do etapu 9:

- **Zdobycie prowincji przez gracza.** Słowianom i Religiom Arabskim rzadko się udaje, bo NPC odbija ziemię przez około 20 tur, zanim zmęczenie pozwoli mu ją oddać. Do rozważenia: `ACCEPT_ANNEXATION_WEARINESS`, `OCCUPATION_TURNS`, `WEARINESS_PER_TURN`.
- **Remis zmęczenia:** pierwszy pada napastnik i traci zajęte przez obrońcę prowincje. Religia z jedną prowincją może tak przegrać grę.
- **Gracz klikający losowo** nie zaanektował niczego w 37 partiach, choć wygrał 141 uderzeń (pomiar z końcowej recenzji, bez sztucznego podnoszenia zmęczenia, schizm i nawróceń).
- **NPC wybiera cel uderzenia losowo,** a nie według szansy.
- **NPC ponawia graczowi propozycję pokoju co 5 tur, osobno w każdej wojnie:** w 37 partiach z końcowej recenzji gracz odrzucił 93 (83 żądania ziem, 10 białych pokojów).
- **Kilka klęsk naraz** otwiera po kolei osobne okienko na każdą wojnę.

Uwagi z etapu 7b do etapu 9:

- **NPC atakują rzadziej:** z progiem 35% jest 11,7 uderzenia napastnika na partię, a w tym samym kodzie bez progu 15,4 (wariant bez progu zmierzył tylko prototyp; przed 7b 16,7).
- **Premia casus belli nie wpływa na szansę** (błąd starszy niż 7b): `WarManager.CB_BONUS` mnoży siłę obu stron i wspierających, więc się skraca. Powody różnią się tylko kosztem i warunkami. Poprawka (premia tylko dla napastnika) zmienia balans i działanie progu 35%, więc wymaga decyzji użytkownika.
- **Przerwa 10 tur na zaproszenia do koalicji** liczy się od wysłania, a nie od pokazania. Zaproszenie, które wygasło, zanim gracz je zobaczył, też ją zaczyna.
- **Krótkie koalicje:** średnio 1,6 na partię, z czego 0,9 się rozpada. Koalicja przeciw religii, która zakończyła wojnę bez aneksji i nie jest potępiona, rozpada się po 5 turach.
- **Zwołujący wychodzi z własnej koalicji** 15 razy w 70 partiach. W 13 z nich zmęczył się dopiero po zwołaniu, w 2 zwołał ją zmęczony, a jego wojna z celem skończyła się przed wezwaniem do cudzej. Nigdy nie dzieje się to wcześniej niż 3 tury po zwołaniu (przyczyny i terminy z prototypu).
- **NPC zrywają teraz sojusze** (0,9 na partię, przedtem 0), najwyżej 10 w jednej partii. Większość to odmowy pomocy.
- **Podsumowanie tury jest dłuższe:** 30 linii o świecie na partię zamiast 17.
- **Pomoc przeciw partnerowi z koalicji** (do decyzji użytkownika): NPC pomaga sojusznikowi także wtedy, gdy napastnik jest z tym NPC w jednej koalicji. Zostaje z nim w koalicji i nadal go w niej wspiera. Jest to zgodne z regułą wezwania, która wymienia tylko sojusz, patronat i wasalstwo, ale w odwrotnej kolejności `CoalitionManager.can_join` na to nie pozwala: kto już pomaga przeciw członkowi, nie dołączy do jego koalicji. Możliwa poprawka: `are_partners` w `AIManager.accepts_support_call`.

Uwaga z etapu 7b do etapu 8:

- **Test całych partii:** dodać do zestawu mały test z losowym graczem i niezmiennikami wsparcia i koalicji. W etapie 7b sprawdzały to tylko jednorazowe sondy.

## Lista mechanik do decyzji (przegląd speców 01–23, 2026-12-25)

Mechaniki zaprojektowane, których nie da się użyć w grze. Braki sprawdził niezależnie Codex (tylko odczyt, analiza statyczna). Wielkość: M, Ś, D. Kolumna „Decyzja”: `przed strojeniem` albo `wypada`; pusta = nierozstrzygnięta.

| # | Mechanika (spec) | Stan | Wielkość | Propozycja | Decyzja |
|---|---|---|---|---|---|
| 1 | Interdykty NPC i Rewanż gracza (03, 5b) | interdykt rzuca tylko gracz; gracz nie ma jak dostać urazy (załatwione w etapie 5b) | Ś | przed strojeniem | przed strojeniem |
| 2 | Zerwanie sojuszu (03) | brak; sojusz wyklucza wojnę na zawsze (załatwione w etapie 5b) | M | przed strojeniem | przed strojeniem |
| 3 | Dobrowolne wyjście z wasalstwa i zwolnienie wasala (04, 07) | tylko automatyczny bunt (załatwione w etapie 5b) | M | przed strojeniem | przed strojeniem |
| 4 | Sojusz i koalicja, które bronią (02, 03) | tylko zakaz wojny i bonus w świętej wojnie (załatwione w etapie 7b) | D | przed strojeniem | przed strojeniem |
| 5 | Kontratak obrońcy (02, 19, 20) | atakuje tylko strona, która wypowiedziała wojnę (załatwione w etapie 7a) | Ś | przed strojeniem | przed strojeniem |
| 6 | Unikalne cechy 7 religii (05) | sam tekst na karcie | D | przed strojeniem | przed strojeniem |
| 7 | Zapowiedzi Kalifatu, Pentarchii, Reformacji, porażek i limitu tur (12, 23) | brak | M | przed strojeniem | przed strojeniem |
| 8 | NPC prowadzą dyplomację: sojusze, sobory, misje, patronat (03) | inicjuje tylko gracz (załatwione w etapie 6) | D | do decyzji | przed strojeniem |
| 9 | Zgoda drugiej strony na sojusz i wasalstwo (03) | klik gracza działa od razu (załatwione w etapie 6) | Ś | do decyzji (razem z 8) | przed strojeniem |
| 10 | Akcje progowe doktryn: Inkwizycja, Klątwa, Kanon, Sobór Ludowy i inne (01, 06) | brak aktywacji; lista usunięta z UI w etapie 5b | D | do decyzji | wypada |
| 11 | Gospodarka: zasoby, złoto, żywność, wzrost ludności, Sojusz Handlowy, trybut w pokoju (02, 03, 04) | zasoby płyną tylko w trybucie wasali; złoto i żywność są wyświetlane (wyświetlanie załatwione w etapie 5b: liczby zniknęły z UI) | D | do decyzji | wypada |
| 12 | Edykty i sobory NPC (23) | tylko gracz | Ś | do decyzji | wypada |
| 13 | Drobne reguły dyplomacji: wspólna granica, prestiż za wojnę i pokój, limit misji, pełny sobór ekumeniczny (03, 04, 05) | brak lub częściowo (załatwione w etapie 6) | Ś | do decyzji | przed strojeniem |
| 14 | Frakcje: żądania, reakcje na wojnę, ciągnięcie osi, weto soboru wobec wojny, wchłonięcie schizmy (01, 02, 06) | brak | Ś | wypada | wypada |
| 15 | Wielka Krucjata i Dżihad, obowiązkowe wojny, wymuszony sobór i unia w pokoju, odrębne zasady CB (02) | brak; zwykłe CB z bonusem | D | wypada | wypada |
| 16 | Zdarzenia losowe: kryzysy i objawienia (01) | brak | D | wypada | wypada |
| 17 | Mapa: neutralne prowincje, kryzys przy presji >70, dryf doktryny od sąsiadów, edykt izolacjonistyczny, mapa proceduralna (04) | brak | D | wypada | wypada |
| 18 | Układ mobilny (06, 09) | brak | D | wypada | wypada |
| 19 | Pięć religii spoza gry: cechy i zwycięstwa (05, 12, 13) | poza grą od etapu 1 | D | wypada | wypada |
| 20 | „Dołącz do potępienia” (03, 07, 08) | brak (załatwione w etapie 5b) | M | z interdyktami | przed strojeniem (etap 5b) |
| 21 | Bunt wasala jako nowa schizma (03) | brak | M | wypada | wypada |
| 22 | Status „Zależna” na mapie (04) | brak | M | wypada | wypada |
| 23 | „Teologia utraty” po nawróceniu prowincji (04) | brak | M | wypada | wypada |
| 24 | Trwałe elementy doktrynalne z idei (01) | idea tylko przesuwa oś | Ś | wypada | wypada |
| 25 | Ciągłe bonusy osi (01) | tylko progi | M | wypada | wypada |
| 26 | „Rośnie / słabnie” na karcie frakcji (11) | brak | M | wypada | wypada |

„Wypada” znaczy: poza pierwszą wersją. Te pozycje wracają do rozważenia po etapie 11; dodanie którejś może wymagać częściowego ponownego strojenia.

Decyzja użytkownika (2026-12-25): przed strojeniem robimy 1–9 i 13, pozostałe wypadają z pierwszej wersji. Skoro 10 i 11 wypadają, teksty w UI obiecujące akcje progowe i liczby zasobów bez znaczenia w nagłówku trzeba usunąć (mała praca, przed strojeniem) (załatwione w etapie 5b; zostały opisy cech, etap 8).

Pozycje nie zawierają otwartych decyzji o regułach zapisanych przy poszczególnych etapach (np. Sobór Pokojowy bez limitu na turę, dwie religie powyżej 85 w panelu); te rozstrzygamy przy strojeniu.

## Testy

TDD w GUT. Każdy etap dodaje testy silnika, testy UI dla nowych kontrolek i utrzymuje zielony pełny zestaw.

## Plany

Osobny plan na etap. Plan dla etapów 1–2: `docs/superpowers/plans/23-playable-core-stage-1-2.md`, dla 2b: `docs/superpowers/plans/23-playable-core-stage-2b.md`, dla 3: `docs/superpowers/plans/23-playable-core-stage-3.md`, dla 3b: `docs/superpowers/plans/23-playable-core-stage-3b.md`, dla 3c: `docs/superpowers/plans/23-playable-core-stage-3c.md`, dla 4: `docs/superpowers/plans/23-playable-core-stage-4.md`, dla 5a: `docs/superpowers/plans/23-playable-core-stage-5a.md`, dla 5b: `docs/superpowers/plans/23-playable-core-stage-5b.md`, dla 6a: `docs/superpowers/plans/23-playable-core-stage-6a.md`, dla 6b: `docs/superpowers/plans/23-playable-core-stage-6b.md`, dla 7a: `docs/superpowers/plans/23-playable-core-stage-7a.md`, dla 7b: `docs/superpowers/plans/23-playable-core-stage-7b.md`, dla 8a: `docs/superpowers/plans/23-playable-core-stage-8a.md`, dla 8b: `docs/superpowers/plans/23-playable-core-stage-8b.md`.

## Uwagi z wdrożenia etapów 1–2 (do planów kolejnych etapów)

- NPC obrońca kończący wojnę białym pokojem z wyczerpania dostaje flagę `groves_secured` (od etapu 3b `homeland_secured`), jeśli w wojnie była bitwa (zgodnie z definicją wygranej obrony, także gdy przegrał bitwę, a prowincja wróciła po pokoju).
- **(Załatwione w etapie 5a.)** Etap 3/5: prowincja przejęta w schizmie zachowuje presję macierzy; `data/provinces_historical.json` ma presję religii spoza gry (`judaism`, `germanic_paganism`) — nawracanie przez presję musi je ignorować.
- **(Załatwione w etapie 5a.)** Etap 3/5: prognoza schizmy w UI (`SchismManager.will_split_next_turn`) zakłada, że przed `_process_schisms` nic nie zmienia prowincji, wpływów ani osi gracza; np. nawracanie przez presję w `_apply_passive_pressure` trzeba uwzględnić w prognozie.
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
