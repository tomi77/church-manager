# religion-manager

Turowa gra strategiczna o religiach VII wieku. Prowadzisz jedną z siedmiu religii: ustalasz doktrynę, pilnujesz frakcji, przeciągasz sąsiadów na swoją wiarę, zawierasz sojusze i toczysz wojny. Gra jest w budowie, a interfejs jest po polsku.

**Zagraj w przeglądarce:** https://tomi77.github.io/religion-manager/

Partia zapisuje się sama po każdym ruchu, na Twoim komputerze (w przeglądarce w jej pamięci). Wyczyszczenie danych strony albo tryb prywatny ją skasuje.

> Ten opis dotyczy najnowszego kodu. Wersja w przeglądarce bywa starsza, więc część zasad i liczb może się w niej różnić.

## Spis treści

- [Zasady w skrócie](#zasady-w-skrócie)
- [Religie](#religie)
- [Nazwy czynności](#nazwy-czynności)
- [Jak wygrać i jak przegrać](#jak-wygrać-i-jak-przegrać)
- [Prestiż](#prestiż)
- [Doktryna](#doktryna)
- [Frakcje i schizmy](#frakcje-i-schizmy)
- [Własne ziemie](#własne-ziemie)
- [Kataklizmy i modlitwa](#kataklizmy-i-modlitwa)
- [Nawracanie](#nawracanie)
- [Dyplomacja](#dyplomacja)
- [Wojna](#wojna)
- [Koalicje i pomoc w wojnie](#koalicje-i-pomoc-w-wojnie)
- [Jak grają przeciwnicy](#jak-grają-przeciwnicy)
- [Mapa: wszystkie prowincje](#mapa-wszystkie-prowincje)
- [Sterowanie](#sterowanie)
- [Uruchomienie ze źródeł](#uruchomienie-ze-źródeł)

## Zasady w skrócie

- Wybierasz religię na mapie. Pozostałymi sześcioma kieruje komputer według tych samych zasad.
- W swojej turze robisz, co chcesz i na co Cię stać, a potem klikasz „Zakończ turę”. Wtedy działają przeciwnicy i rozlicza się cały świat. Po ważnych wydarzeniach zobaczysz podsumowanie, a po spokojnej turze krótki napis ze zmianą prestiżu i wiernych.
- Prawie wszystko kosztuje **prestiż** (⚑), główną walutę gry.
- Przez **pierwsze 20 tur** przeciwnicy nie zaczynają wojen, nie wysyłają kaznodziejów i nie rzucają interdyktów. Jeśli zaatakujesz któregoś pierwszy (wojną, kaznodziejami albo interdyktem), ten może odpowiedzieć od razu. Kultura pogan działa od pierwszej tury, ale w tym czasie nie nawróci Twoich ziem.
- Wygrywa ten, kto pierwszy spełni jeden z warunków zwycięstwa. Jeśli do tury 199 włącznie nikt nie wygra, decyduje prestiż.

**Na początek:** sprawdź własne zwycięstwo swojej religii, bo wskazuje, których prowincji potrzebujesz. W spokojnych turach buduj świątynie i poprawiaj relacje, a na cudze ziemie wysyłaj kaznodziejów. Słowianie i Arabowie zamiast tego przyciągają sąsiadów [kulturą](#kultura-pogan) i urządzają święta. Wojna się opłaca, gdy masz przewagę i nie jesteś zmęczony.

## Religie

### Stan na początku gry

| Religia | Prowincje | Wierni | Prestiż | Dogmatyzm | Hierarchia | Synkretyzm | Transcendencja |
|---|---|---|---|---|---|---|---|
| ☪ Islam | 1 | 200 | 300 | 70 | 65 | 30 | 75 |
| ✝ Chrześcijaństwo Zachodnie | 2 | 700 | 500 | 65 | 80 | 35 | 55 |
| ✝ Chrześcijaństwo Wschodnie | 8 | 2450 | 450 | 60 | 75 | 40 | 60 |
| ☥ Koptyjski Kościół | 3 | 1150 | 200 | 55 | 50 | 35 | 70 |
| 🔥 Zoroastryzm | 3 | 1150 | 350 | 60 | 70 | 30 | 70 |
| 🌙 Religie Arabskie | 2 | 450 | 150 | 25 | 30 | 55 | 45 |
| 🌿 Religie Słowiańskie | 7 | 1800 | 120 | 20 | 25 | 65 | 55 |

Doktryna ma skalę od 0 do 100. Co z niej wynika, opisuje rozdział [Doktryna](#doktryna).

### Cechy

Cecha działa stale i nic nie kosztuje.

| Religia | Cecha | Działanie |
|---|---|---|
| Islam | Umma | Gdy ma Mekkę: +1 ⚑ na turę za każdą swoją prowincję. |
| Chrześcijaństwo Zachodnie | Sukcesja Apostolska | Za nowego wasala dostaje 25 ⚑ zamiast 20. |
| Chrześcijaństwo Wschodnie | Cezaropapizm | Napięcie frakcji rośnie co turę o 25% wolniej. |
| Koptyjski Kościół | Pamięć Pustynna | Obca presja rośnie w jego prowincjach o 25% wolniej. |
| Zoroastryzm | Zmartwychwstanie Saszańskie | Poniżej 5 prowincji: dwa razy silniejsza presja z sąsiedztwa. Z Persepolis: armia silniejsza o 10%. |
| Religie Arabskie | Pluralizm Plemienny | [Kultura](#kultura-pogan) przyciąga sąsiadów o 50% mocniej. |
| Religie Słowiańskie | Ziemia i Krew | Kto atakuje ich prowincję, jest słabszy o 10%. |

### Własne akcje

| Religia | Akcja | Koszt | Przerwa | Działanie |
|---|---|---|---|---|
| Islam | Wezwanie Ummy | 20 ⚑ | 12 tur | Armia silniejsza o 15% przez 5 tur. |
| Chrześcijaństwo Zachodnie | Legat papieski | 20 ⚑ | 10 tur | +15 zaufania wybranej religii. |
| Chrześcijaństwo Wschodnie | Sobór cesarski | 0 ⚑ | 10 tur | Przesuwa oś doktryny o 10. Napięcie rozgniewanych frakcji rośnie o 16, pozostałych o 8. Zajmuje akcję doktrynalną tury. |
| Koptyjski Kościół | Ojciec Pustyni | 25 ⚑ | 10 tur | Kaznodzieja o zasięgu do 3 prowincji od własnych ziem, poza limitem misji. |
| Zoroastryzm | Święty Ogień | 20 ⚑ | 8 tur | Usuwa obcą presję z własnej prowincji i chroni ją przez 5 tur. |
| Religie Arabskie | Targ w Mekce | 20 ⚑ | 12 tur | Gdy mają Mekkę: +15 współpracy gospodarczej z każdym sąsiadem, z którym nie walczą. |
| Religie Słowiańskie | Święto Kupały | 20 ⚑ | 12 tur | Napięcie wszystkich frakcji spada o 10. |

W danych jest jeszcze pięć religii: judaizm, manicheizm, hinduizm, buddyzm i religie germańskie. Nie mają prowincji, więc nie biorą udziału w grze.

## Nazwy czynności

Te same czynności nazywają się u różnych religii inaczej. Zasady i koszty są identyczne.

| Chrześcijanie i Koptowie | Słowianie | Religie Arabskie | Islam | Zoroastryzm |
|---|---|---|---|---|
| Edykt | Zmiana obyczaju | Zmiana obyczaju | Fatwa | Orędzie magów |
| Sobór | Wiec | Rada plemion | Szura | Rada magów |
| Sobór ekumeniczny | Wspólny wiec | Wspólna rada | Wspólna narada | Wspólna narada |
| Sobór wasalski | Wiec wasalski | Rada wasalska | Szura wasalska | Rada wasalska |
| Sobór Pokojowy | Wiec pokojowy | Rada pokojowa | Szura pokojowa | Rada pokojowa |
| Wymiana posłów | Goście z darami | Goście z darami | Wymiana posłów | Wymiana posłów |
| Interdykt | Klątwa | Klątwa | Potępienie | Potępienie |
| Uczeni | Żercy | Wieszczowie | Uczeni | Magowie |
| Schizma | Rozłam | Rozłam | Rozłam | Rozłam |

- Nazwa zależy od tego, **kto działa**: Zachód rzuca na Słowian interdykt, a Słowianie na Zachód klątwę. Przy schizmie liczy się religia, która się dzieli.
- Religia ze schizmy używa nazw macierzystej. W grze dymek przycisku z własną nazwą mówi, czemu odpowiada, np. „Działa jak sobór.”.
- „Sobór cesarski” to osobna własna akcja Bizancjum.
- Dalej ten opis używa nazw chrześcijańskich, gdy mówi o wszystkich religiach.

## Jak wygrać i jak przegrać

### Własne zwycięstwo

Każda religia ma swój cel. Trzeba spełniać go przez **10 kolejnych tur**, a przerwa zeruje licznik.

| Religia | Zwycięstwo | Warunek |
|---|---|---|
| Islam | Pełen Kalifat | Mekka i Jerozolima, razem co najmniej 4 prowincje |
| Chrześcijaństwo Zachodnie | Reformacja Apostolska | Rzym, razem co najmniej 5 prowincji, prestiż co najmniej 600 |
| Chrześcijaństwo Wschodnie | Pentarchia | Konstantynopol, Lewant, Jerozolima, Aleksandria i Rzym |
| Koptyjski Kościół | Cytadela Pustelnicza | Aleksandria, Egipt i Abisynia, razem co najmniej 5 prowincji; Transcendencja co najmniej 85; komplet frakcji, każda z napięciem poniżej 50 |
| Zoroastryzm | Renesans Saszański | Persepolis, razem co najmniej 8 prowincji |
| Religie Arabskie | Przyjęcie Islamu | Mekka; Dogmatyzm co najmniej 65, Hierarchia co najmniej 60, Synkretyzm najwyżej 35, Transcendencja co najmniej 70; komplet trzech frakcji |
| Religie Słowiańskie | Ziemia Świętych Gajów | Wszystkie 7 prowincji startowych, razem co najmniej 11; Dogmatyzm i Hierarchia najwyżej 30 |

Do prowincji liczą się też ziemie Twoich wasali. Religia, która sama ma patrona, nie nalicza własnego zwycięstwa.

### Zwycięstwa dostępne dla każdego

| Zwycięstwo | Warunek | Jak długo |
|---|---|---|
| Dominacja terytorialna | co najmniej połowa prowincji (13 z 26) | 3 tury |
| Hegemonia prestiżu | co najmniej dwa razy więcej prestiżu niż druga religia; obu dolicza się koszt ich świątyń | 10 tur |
| Święta Ziemia | wszystkie własne święte miejsca i co najmniej 3 cudze | 20 tur |
| Koniec ery | najwyższy prestiż po turze 199 (bez kosztu świątyń) | – |

**Własne święte miejsca:** islam ma Mekkę i Jerozolimę, Zachód Rzym i Jerozolimę, Bizancjum Konstantynopol i Jerozolimę, Koptowie Aleksandrię, Zoroastryzm Persepolis, Arabowie Mekkę, a Słowianie Arkonę.

### Przegrana

- **Eliminacja:** 5 kolejnych tur bez żadnej prowincji.
- **Totalna schizma:** wszystkie trzy frakcje z napięciem co najmniej 85 przez 2 tury.
- **Długi wasal:** 20 kolejnych tur pod cudzym patronatem.

Po przegranej możesz dalej oglądać, jak toczy się gra.

U religii innych niż chrześcijańskie totalna schizma nazywa się „Totalny Rozłam”.

### Ostrzeżenia nad mapą

- **Porażka przez brak prowincji albo długie wasalstwo:** gdy licznik biegnie, widać, za ile tur przegrasz i dlaczego. Pokazuje się tylko bliższa z tych porażek i tylko wtedy, gdy wypada przed końcem gry. Kliknięcie ostrzeżenia o wasalstwie prowadzi do patrona.
- **Limit tur:** od tury 180 (20 tur przed końcem) widać, za ile tur koniec, że wygra najwyższy prestiż i które masz miejsce.
- **Totalna schizma** nie ma odliczania. Przed schizmą ostrzega napis o frakcjach.

## Prestiż

| Skąd | Ile |
|---|---|
| Święte miejsce (★ na [liście prowincji](#mapa-wszystkie-prowincje)) | +3 na turę |
| Świątynia | +1 na turę |
| Transcendencja co najmniej 65 | +2 na turę |
| Transcendencja najwyżej 35 | −2 na turę |
| Więcej niż 10 tur bez własnej wojny | +2 na turę |
| Wygrana wojna z aneksją | +20 i po 10 za prowincję, razem najwyżej 50 |
| Obrona bez strat i bez aneksji, jeśli doszło do bitwy | +20 |
| Utrata prowincji w wojnie | −15 |
| Nowy wasal | +20 |
| Sobór ekumeniczny | +15 dla obu stron |
| Wysłuchana modlitwa | +20 politeiści, +35 pozostali |
| Dołączenie do cudzego interdyktu | +5 |

Prestiż wzmacnia też armię.

## Doktryna

Doktryna to cztery osie. Skutki działają tylko **na krańcach**: od 65 w górę albo od 35 w dół. Środek jest neutralny.

| Oś | Wysoka (co najmniej 65) | Niska (najwyżej 35) |
|---|---|---|
| Mistycyzm ↔ **Dogmatyzm** | obca presja −25%, ale własni kaznodzieje (u pogan kultura) też −25% | obca presja +25%, własni kaznodzieje (u pogan kultura) +25% |
| Równouprawnienie ↔ **Hierarchia** | sojusz, wymiana posłów i sobór ekumeniczny tańsze o 20%, ale napięcie frakcji rośnie o 25% szybciej | dyplomacja droższa o 20%, napięcie rośnie o 25% wolniej |
| Ekskluzywizm ↔ **Synkretyzm** | sobór ekumeniczny i wymiana posłów dają o 20% więcej zaufania, ale armia słabsza o 15% | o 20% mniej zaufania, armia silniejsza o 15% |
| Doczesność ↔ **Transcendencja** | +2 ⚑ na turę, ale zmęczenie wojną rośnie o 25% szybciej | −2 ⚑ na turę, zmęczenie rośnie o 25% wolniej |

### Jak zmienić doktrynę

| Sposób | Koszt | Skutek |
|---|---|---|
| Edykt | 15 ⚑ | oś o 5 |
| Sobór | 30 ⚑ | oś o 10, napięcie każdej frakcji +8 |
| Uczeni | 10 ⚑ | po 3 turach przywożą ideę od wybranej religii |

- Na turę przypada **jeden** edykt albo sobór.
- **Idea** przesuwa Cię w stronę tamtej religii na osi, na której różnicie się najbardziej: o 30% różnicy, najwyżej o 8. Różnica musi wynosić co najmniej 10. Na decyzję masz 5 tur.
- W drodze może być jedna wyprawa uczonych naraz.

## Frakcje i schizmy

Każda religia ma trzy frakcje. Frakcja pilnuje, żeby doktryna nie odeszła od **początkowej** w stronę przeciwną do jej poglądów.

Karta frakcji mówi, co ją zadowoli, np. „Zadowoli ich: więcej Hierarchii, mniej Synkretyzmu”, i czy obecna doktryna ją drażni, czyli czy napięcie rośnie.

- Gdy odchodzi, napięcie frakcji rośnie co turę o 0,2 za każdy punkt odejścia, najwyżej o 4.
- Gdy frakcja nie ma powodów do gniewu, napięcie zmienia się o 1 na turę w stronę 20.

| Napięcie | Co się dzieje |
|---|---|
| poniżej 40 | spokój |
| od 40 | ruch heretycki: ostrzeżenie, można już reagować |
| od 65 | odpływ: każda prowincja traci 5 wiernych na turę |
| od 85 | w drugiej turze z rzędu frakcja odchodzi w **schizmę** |

W schizmie odchodzi tylko frakcja z wpływami co najmniej 30%, a religia musi mieć co najmniej 2 frakcje i 2 prowincje. Nowa religia zabiera część prowincji według wpływów frakcji (co najmniej jedną), dostaje 50 ⚑ i przez 10 tur nie może wygrać. Nie ma cechy ani własnej akcji. Nazywa się jak frakcja z dopiskiem „(Schizma)”, a u religii niechrześcijańskich „(Rozłam)”.

**Reakcja na frakcję** (jedna na turę, od napięcia 40):

| Reakcja | Koszt | Skutek |
|---|---|---|
| Stłum | 10 ⚑ | napięcie −15, wpływy −10 punktów procentowych |
| Dialoguj | 0 ⚑ | napięcie −8, doktryna przesuwa się o 3 w stronę frakcji |
| Koncesja | 15 ⚑ | napięcie −20 |

### Frakcje wszystkich religii

| Religia | Frakcja | Wpływy | Czego pilnuje |
|---|---|---|---|
| Islam | Ulema | 40% | Dogmatyzm, Hierarchia, Synkretyzm |
| Islam | Sufici | 30% | Mistycyzm, Transcendencja, Równouprawnienie |
| Islam | Wojownicy Wiary | 30% | Ekskluzywizm, Doczesność |
| Zachód | Papiestwo | 40% | Hierarchia, Dogmatyzm, Ekskluzywizm |
| Zachód | Zakonnicy | 35% | Transcendencja, Mistycyzm, Synkretyzm |
| Zachód | Reformatorzy | 25% | Równouprawnienie, Doczesność |
| Bizancjum | Patriarchowie | 45% | Hierarchia, Dogmatyzm, Ekskluzywizm |
| Bizancjum | Hezychazm | 30% | Mistycyzm, Transcendencja, Równouprawnienie |
| Bizancjum | Cesarze-Teologowie | 25% | Hierarchia, Doczesność, Synkretyzm |
| Koptowie | Papież Aleksandryjski | 40% | Hierarchia, Dogmatyzm, Ekskluzywizm |
| Koptowie | Ojcowie Pustyni | 40% | Transcendencja, Mistycyzm |
| Koptowie | Wierni Egipscy | 20% | Równouprawnienie, Synkretyzm, Doczesność |
| Zoroastryzm | Magi Wielcy | 45% | Hierarchia, Dogmatyzm, Ekskluzywizm, Doczesność |
| Zoroastryzm | Kapłani Ognia | 35% | Transcendencja, Dogmatyzm |
| Zoroastryzm | Zurwanizm | 20% | Mistycyzm, Synkretyzm, Równouprawnienie |
| Arabowie | Strażnicy Kaaby | 40% | Synkretyzm, Równouprawnienie, Transcendencja |
| Arabowie | Kapłani Plemienni | 35% | Równouprawnienie, Ekskluzywizm, Dogmatyzm |
| Arabowie | Kupcy i Wędrowcy | 25% | Synkretyzm, Doczesność, Hierarchia, Mistycyzm |
| Słowianie | Wolchwi | 45% | Transcendencja, Mistycyzm, Ekskluzywizm |
| Słowianie | Plemienna Starszyzna | 35% | Równouprawnienie, Dogmatyzm |
| Słowianie | Herosi Ziemi | 20% | Doczesność, Synkretyzm, Hierarchia |

## Własne ziemie

- **Wierni przybywają w pokoju:** 1% na turę w każdej prowincji, co najmniej 2, do 150% stanu z początku gry.
- **Wzrost staje,** gdy prowadzisz wojnę, pomagasz w cudzej albo w prowincji panuje głód lub zaraza.
- **Od wiernych zależy siła armii,** a u pogan także siła kultury.

**Świątynia** (kościół, meczet, sanktuarium, święty gaj albo świątynia ognia):

- Kosztuje 60 ⚑ i o 20 ⚑ więcej za każdą, która już stoi. Budowa trwa 5 tur, jedna naraz.
- Podnosi w prowincji wzrost do 2% na turę, a limit do 200%.
- Daje 1 ⚑ na turę i zwiększa szansę modlitwy.
- Przepada, gdy prowincja zmieni właściciela.

## Kataklizmy i modlitwa

### Kataklizmy

Od 11. tury w każdej turze jest 25% szansy na jeden kataklizm w całym świecie.

| Kataklizm | Skutek |
|---|---|
| Trzęsienie ziemi | od razu −10% wiernych, 25% szansy na zburzenie świątyni |
| Głód | 4 tury po −2% wiernych, bez wzrostu |
| Zaraza | 4 tury po −4% wiernych, bez wzrostu; co turę 15% szansy, że przejdzie do sąsiedniej prowincji, także cudzej |

Po zarazie prowincja jest na nią odporna przez 20 tur. Kataklizm nie zabierze wiernych poniżej połowy stanu z początku gry.

Podsumowanie tury wymienia też kataklizmy u innych religii, a dymek nad miastem mówi, co się w nim dzieje i jak długo jeszcze.

### Pomoc przy kataklizmie

W panelu cudzej prowincji z kataklizmem możesz wysłać pomoc: 50 swoich wiernych, bez kosztu w prestiżu.

- **Ludzie naprawdę się przenoszą:** ubywa ich w Twojej najbliższej prowincji, którą na to stać (musi w niej zostać co najmniej połowa stanu z początku gry i nie może jej okupować wróg), a przybywa na miejscu, na stałe.
- **Twoja presja rośnie** o udział przybyszów wśród mieszkańców, najwyżej o 15. W prowincji z 350 wiernymi to +12,5. Święty Ogień tej presji nie dopuszcza.
- **Zaufanie +8, napięcie −10.** Nikt nie odmawia, ale kataklizm trwa tyle samo. Przybysze nie zmniejszają zwrotu strat po modlitwie.
- Raz na kataklizm i nie w czasie wojny z tą religią.
- Przeciwnicy też pomagają, sobie i Tobie. Wtedy to ich presja rośnie u Ciebie.

### Modlitwa

Kosztuje 15 ⚑, jedna na turę. Możesz prosić o ratunek dla dotkniętej prowincji albo o łaskę dla całej religii.

| | Politeiści (Słowianie, Arabowie) | Pozostali |
|---|---|---|
| Szansa podstawowa | 50% | 25% |
| Prestiż za wysłuchaną modlitwę | 20 ⚑ | 35 ⚑ |
| Ratunek przy głodzie i zarazie | kończy kataklizm | kończy i przywraca połowę strat |
| Ratunek po trzęsieniu (do 5 tur) | przywraca ćwierć strat | przywraca połowę strat |
| Łaska siły | armia +10% przez 5 tur | armia +20% przez 5 tur |
| Łaska urodzaju | podwójny wzrost wiernych przez 5 tur | podwójny wzrost przez 10 tur |

- **Szansę zwiększa** każda niewysłuchana modlitwa (+15 punktów procentowych, aż do wysłuchanej) i świątynie: +20 przy ratunku, jeśli stoi w tej prowincji, a przy łasce +5 za każdą, najwyżej +20.
- **Politeiści wybierają łaskę:** o siłę Słowianie proszą Peruna, a Arabowie Hubala, o urodzaj Mokosz i Al-Lat, a o ratunek Welesa i Manat.
- **Pozostali** dostają to, co wynika z sytuacji: w wojnie siłę, w pokoju urodzaj.
- Nowej łaski nie wyprosisz, dopóki trwa poprzednia.

## Nawracanie

Każda prowincja ma presję obcych religii od 0 do 100. Gdy presja przekracza **85 przez 3 kolejne tury**, prowincja zmienia wiarę i właściciela (przejmuje ją religia z największą presją). Ostatniej prowincji religii nie da się nawrócić.

Religie dzielą się tu na dwie grupy: **pogańskie** (Słowianie, Arabowie i religie powstałe z nich w schizmie) przyciągają sąsiadów kulturą, a wszystkie pozostałe wysyłają kaznodziejów.

### Sąsiedztwo i kaznodzieje

- **Sąsiedztwo:** każda sąsiednia prowincja innej, niepogańskiej religii dodaje 2 na turę, a w górach i na pustyni 1. Tak presja urośnie najwyżej do 50.
- **Kaznodzieje:** 20 ⚑, 6 tur po 8 punktów presji, bez limitu 50. Napięcie z właścicielem rośnie o 10. Możesz prowadzić dwie misje naraz, a przeciwnicy po jednej.
- **Po odejściu kaznodziejów** presja powyżej 50 spada o 2 na turę.

Kaznodziejów wyślesz tylko do prowincji graniczącej z Twoją. Nie wyślesz ich do sojusznika, do religii, z którą jesteś w wojnie, ani do ostatniej prowincji religii. Religie pogańskie nie wysyłają ich wcale. Sojusze między innymi religiami nie przeszkadzają: blokuje tylko Twój sojusz z właścicielem albo wojna z nim.

### Kultura pogan

Kultura działa sama i nic nie kosztuje. Każda Twoja prowincja przyciąga wiernych z każdej sąsiedniej obcej prowincji, a siły kilku Twoich prowincji się dodają.

**Podstawa** to 2 punkty presji na turę, a gdy przyciągana prowincja to góry albo pustynia, 1 punkt. Mnożą ją:

| Od czego zależy | Mnożnik |
|---|---|
| Liczba Twoich prowincji | 7 podzielone przez ich liczbę, najwyżej 3,5 (mała kultura jest silniejsza) |
| Wierni w przyciągającej prowincji | stosunek obecnych do stanu z początku gry |
| Świątynia w przyciągającej prowincji | ×1,5 |
| Pluralizm Plemienny (Religie Arabskie) | ×1,5 |
| Dogmatyzm na krańcu | niski ×1,25, wysoki ×0,75 |
| Święto w przyciągającej prowincji | ×3 |
| Odporność celu (jego Dogmatyzm i Pamięć Pustynna) | tak samo jak wobec innej presji |

- **Do 50** presja rośnie w pełnym tempie, a **powyżej 50** wolniej: liczy się 27% przyrostu.
- **Powyżej 50 kultura staje,** gdy z właścicielem prowincji walczysz albo masz sojusz, gdy tracisz z nią wspólną granicę albo gdy w żadnej z Twoich sąsiednich prowincji nie ma wiernych. Presja spada wtedy o 2 na turę do 50. Do 50 wojna i sojusz nie przeszkadzają.
- **Święty Ogień** nie wpuszcza do prowincji żadnej nowej presji.
- **Ostatnia prowincja** religii może zbierać presję, ale nie zmieni wiary.
- **Przez pierwsze 20 tur** kultura przeciwnika zatrzymuje się na Twoich ziemiach na 50, chyba że zaatakujesz go pierwszy.

### Święto pogan

Religia pogańska może urządzić święto we własnej prowincji (Słowianie: Dożynki, Arabowie: Święto plemion).

- Kosztuje **20 ⚑** i przez **5 tur** mnoży kulturę tej prowincji przez 3.
- Naraz może trwać jedno święto w religii.
- Nie da się go zacząć, gdy żadnemu sąsiadowi nic by nie dało.
- Nie podnosi napięcia i nie znosi okresu ochronnego.
- Kończy się, gdy prowincja zmieni właściciela.

To coś innego niż Święto Kupały, czyli własna akcja Słowian.

### Obrona

**Obrona własnej prowincji** działa tak samo na kaznodziejów i na kulturę (od presji powyżej 50, raz na turę w prowincji):

| Reakcja | Koszt | Skutek |
|---|---|---|
| Stłum | 15 ⚑ | presja −25, koniec misji kaznodziejów (jeśli trwa), napięcie z tą religią +10 |
| Dialoguj | 5 ⚑ | presja −10, Synkretyzm +2 |

Ostrzeżenie nad mapą po reakcji milknie do następnej tury, a „Wycisz ostrzeżenie” wyłącza je na dłużej. Powyżej 85 jest zawsze.

Przeciwnicy bronią się tak samo, od presji 70. Gdy obniżą Twoją presję, powie o tym podsumowanie tury, a kulturę pogan także panel prowincji.

## Dyplomacja

Każdą parę religii opisują trzy liczby od 0 do 100:

- **Napięcie:** wrogość. W pokoju spada o 1 na turę.
- **Zaufanie:** samo rośnie o 0,5 na turę, ale tylko do 35 w tej samej rodzinie religii, do 20 w spokrewnionej i do 5 w obcej. Rodziny to abrahamowa (islam i trzy Kościoły), irańska (Zoroastryzm) i pogańska. Irańska jest spokrewniona z obiema.
- **Współpraca gospodarcza:** na starcie 20. Bez wojny rośnie o 0,5 na turę, do 30 przy długiej granicy (co najmniej 3 pary sąsiednich prowincji), do 15 przy krótkiej i do 5 bez granicy.

Okno Świat pokazuje przy zaufaniu **ostatnią jednorazową zmianę**: ile, z jakiego powodu (interdykt, sobór ekumeniczny, wymiana posłów, legat papieski albo pomoc przy kataklizmie), kto i w której turze. Powolny wzrost i zaufanie za wspólną wojnę się w niej nie liczą, a zmiana mniejsza niż 0,1 się nie pokazuje. Przy interdykcie, który rzucasz albo który spada na Ciebie, spadek zaufania podaje też podsumowanie tury.

### Relacje na początku gry (napięcie / zaufanie)

|  | Islam | Zachód | Bizancjum | Koptowie | Zoroastryzm | Arabowie | Słowianie |
|---|---|---|---|---|---|---|---|
| **Islam** | – | 70 / 10 | 65 / 15 | 40 / 20 | 80 / 5 | 75 / 5 | 20 / 20 |
| **Zachód** | 70 / 10 | – | 25 / 40 | 20 / 30 | 30 / 15 | 25 / 10 | 20 / 20 |
| **Bizancjum** | 65 / 15 | 25 / 40 | – | 30 / 20 | 45 / 20 | 20 / 10 | 40 / 15 |
| **Koptowie** | 40 / 20 | 20 / 30 | 30 / 20 | – | 15 / 15 | 15 / 15 | 20 / 20 |
| **Zoroastryzm** | 80 / 5 | 30 / 15 | 45 / 20 | 15 / 15 | – | 35 / 10 | 20 / 20 |
| **Arabowie** | 75 / 5 | 25 / 10 | 20 / 10 | 15 / 15 | 35 / 10 | – | 20 / 20 |
| **Słowianie** | 20 / 20 | 20 / 20 | 40 / 15 | 20 / 20 | 20 / 20 | 20 / 20 | – |

### Akcje

| Akcja | Koszt | Warunki | Skutek |
|---|---|---|---|
| Sojusz | 20 ⚑* | napięcie poniżej 50 oraz: zaufanie co najmniej 50, współpraca co najmniej 60 albo zaufanie co najmniej 35 i wspólny wróg | napięcie −15; brak wojny między wami; sojusznik jest wzywany, gdy ktoś Cię zaatakuje |
| Wymiana posłów | od 10 ⚑*, zależnie od zaufania | napięcie najwyżej 85, Synkretyzm co najmniej 20 | zaufanie +10 od razu, jeśli druga strona zaufa ([szanse](#wymiana-posłów)); po 3 turach każda strona może dostać ideę; najwyżej 3 wymiany naraz |
| Sobór ekumeniczny | 30 ⚑* | zaufanie powyżej 40, Synkretyzm co najmniej 35, różnica na osi co najmniej 6, napięcie poniżej 50 | obie strony zbliżają się na osi (każda najwyżej o 8); zaufanie +15, napięcie −10, po +15 ⚑; ta sama para co 10 tur |
| Interdykt | 15 ⚑ | tę samą religię raz na 10 tur | napięcie +20, zaufanie −25; cel jest potępiony przez 10 tur |
| Patronat | 0 ⚑ | zaufanie powyżej 40, Dogmatyzm wasala poniżej 80 | patron: +20 ⚑; współpraca +20; brak wojny między wami |
| Sobór wasalski | 30 ⚑ | jesteś patronem, Hierarchia powyżej 75 | przesuwa oś wasala o 3–8, napięcie jego najsilniejszej frakcji +15; przerwa 5 tur |

\* O połowę drożej, gdy nie macie kontaktu (wspólnej granicy albo jednej prowincji pomiędzy). Hierarchia zmienia ten koszt o 20%.

#### Wymiana posłów

Posłów (u pogan gości z darami) można wysłać przy każdym zaufaniu. To podstawowy sposób, żeby je budować. Im jest niższe, tym drożej i tym większe ryzyko:

| Zaufanie | Koszt* | Zaufają: zaufanie +10 | Podejrzliwi: zaufanie bez zmian, wymiana trwa | Odmówią: napięcie +5, koszt przepada |
|---|---|---|---|---|
| 5 | 23 ⚑ | 42% | 29% | 29% |
| 20 | 15 ⚑ | 61% | 19% | 20% |
| 30 | 10 ⚑ | 74% | 13% | 13% |
| 50 i więcej | 10 ⚑ | 100% | – | – |

- Poniżej 30 każdy brakujący punkt zaufania podnosi koszt o 0,5 ⚑. Szansa na zaufanie to 35% i 1,3 punktu procentowego za każdy punkt.
- \* Jak przy innych akcjach koszt zmieniają jeszcze Hierarchia (20%) i brak kontaktu (o połowę drożej). Słowianie mają na starcie niską Hierarchię, więc przy zaufaniu 20 płacą 18 ⚑.
- Po odmowie możesz spróbować znowu po 3 turach. Gra pokazuje koszt i szanse przed kliknięciem, a wynik od razu.
- Posłów od przeciwników Twoi wierni przyjmują według tych samych szans. Komputer wysyła ich dopiero przy zaufaniu powyżej 20.

#### Pozostałe zasady

- **Wspólny wróg** to religia, z którą obie strony mają napięcie co najmniej 50.
- **Zerwanie sojuszu:** −10 ⚑, napięcie +20.
- **Do interdyktu** dołączają religie, które mają z potępionym napięcie co najmniej 50. Każda dostaje 5 ⚑, a jej napięcie z nim rośnie o 10. Potępiony przez 10 tur może wypowiedzieć autorowi wojnę z powodem „Rewanż”.
- **Komputer przyjmie Twój patronat,** gdy masz co najmniej dwa razy więcej prowincji, a on czuje się zagrożony: z kimś walczy albo ma z kimś napięcie co najmniej 70.
- **Koniec patronatu:** wasal może go wypowiedzieć (−10 ⚑, napięcie +30), a patron uwolnić wasala (napięcie −10). Gdy napięcie najsilniejszej frakcji wasala przekroczy 80, wybucha bunt. Ta sama para może wrócić do patronatu po 10 turach.

## Wojna

### Powody wojny

Wypowiedzenie kosztuje 10 ⚑, a przy sporze granicznym 20 ⚑. Podnosi napięcie o 20. Powód wzmacnia armię **napastnika** do końca wojny.

| Powód | Warunek | Premia |
|---|---|---|
| Dżihad | Synkretyzm najwyżej 25, Transcendencja co najmniej 70 | +40% |
| Krucjata | Synkretyzm najwyżej 25, Transcendencja najwyżej 40 | +30% |
| Wojna sprawiedliwa | Hierarchia co najmniej 60, Transcendencja najwyżej 50 | +20% |
| Rewanż | cel rzucił na Ciebie interdykt w ostatnich 10 turach | +15% |
| Stłumienie herezji | cel powstał w schizmie z Twojej religii | +15% |
| Nawrócenie mieczem | Synkretyzm najwyżej 40, Dogmatyzm co najmniej 65 | +10% |
| Spór graniczny | wspólna granica | brak |

Wojny nie wypowiesz sojusznikowi, patronowi, wasalowi ani członkowi tej samej koalicji, ani wtedy, gdy któraś ze stron jest zbyt wyczerpana.

### Siła armii i szansa

**Siła = 0,3 × wszyscy wierni + 0,5 × prestiż**, a potem mnożą ją:

- powód wojny (tylko napastnik),
- Synkretyzm na krańcu: ±15%,
- cecha, własna akcja i łaska siły,
- zmęczenie: od 30 −10%, od 55 −20%, od 75 −30%,
- teren, dla strony, która trzyma prowincję: góry +15%, pustynia +10%, żyzne ziemie +5%.

**Szansa na wygraną = Twoja siła ÷ suma sił obu stron**, razem z pomocą sojuszników i koalicji. Gra pokazuje ją przy ataku.

**Siłę obu stron** („Siła armii: Ty 420, oni 610”) widać w oknie Świat przy wybranej religii i przy wyborze powodu wojny. W dymku widać, ile siły pochodzi z wiernych i z prestiżu, a ile dodaje albo odejmuje doktryna, zmęczenie i premie (cecha, własna akcja, łaska siły). Ta liczba nie obejmuje pomocników, terenu ani premii za powód wojny, bo te uwzględnia dopiero szansa ataku.

### Przebieg

1. **Mobilizacja** trwa 2 tury.
2. **Atak:** każda strona może uderzyć raz na turę w sąsiednią prowincję przeciwnika. Zwycięzca zajmuje ją, a następny raz uderza dopiero w drugiej turze po bitwie.
3. **Okupacja** nie zmienia właściciela. Kto stracił prowincję, musi ją najpierw odbić, zanim zaatakuje cudzą.
4. **Pokój:** biały, czyli bez zmian, albo z aneksją okupowanych prowincji. Komputer przyjmie biały pokój, gdy jego zmęczenie przekracza 40, a oddanie ziem powyżej 60.

**W każdej bitwie giną wierni:** przegrany traci 10% wiernych jednej prowincji, a zwycięzca 5%. Obrońca traci ich w atakowanej prowincji, a napastnik w najludniejszej własnej obok niej.

### Zmęczenie wojną

- Rośnie o 3 na turę każdej wojny (na krańcach Transcendencji o 25% szybciej albo wolniej), a w pokoju spada o 1.
- **Sobór Pokojowy** (25 ⚑) zmniejsza je o 30.
- **Przy 90 przegrywasz wojnę.** Przeciwnik dostaje wszystko, co okupuje, a Ty wybierasz, jak wytłumaczyć klęskę wiernym: „Kara za grzechy” (Dogmatyzm +5), „Wola niezbadana” (Dogmatyzm −8) albo „Reformujemy się” (Hierarchia −6). Przy kilku klęskach naraz decydujesz o każdej osobno, a tytuł okienka je numeruje („1 z 2”).

## Koalicje i pomoc w wojnie

- **Sojusznicy** zaatakowanego są wzywani na pomoc. Pomagają tylko w walce o jego własne ziemie.
- **Koalicja** pomaga swoim członkom w każdej bitwie z jej celem.
- **Siła pomocy:** 30% armii pomagającego, a bez kontaktu z walczącymi 15%. Pomoc najwyżej podwaja siłę strony.
- **Koszt pomocy:** +1 zmęczenia na turę, jednorazowo +10 napięcia z przeciwnikiem, brak wzrostu wiernych i zabici w bitwach (3% wiernych jednej prowincji po przegranej, 1,5% po wygranej; bez kontaktu połowa tego). Przy zmęczeniu 60 pomagający się wycofuje.
- **Odmowa:** sojusznik zrywa w ten sposób sojusz, a członek koalicji z niej wychodzi. Każde kosztuje 10 ⚑.
- **Wspólna wojna buduje zaufanie:** +2 na turę między walczącymi z tym samym wrogiem, do 50.

**Zwołanie koalicji** kosztuje 20 ⚑ i wymaga napięcia z celem co najmniej 40. Cel musi też dać powód:

- prowadzi wojnę, którą sam wypowiedział,
- w ostatnich 20 turach zaanektował ziemie w takiej wojnie,
- jest potępiony interdyktem.

Zaproszenie przyjmują religie, które też mają z celem napięcie co najmniej 40 i nie są zmęczone. Koalicja rozpada się po 5 turach bez powodu albo gdy zostanie w niej mniej niż 2 członków.

## Jak grają przeciwnicy

Komputer płaci tyle samo co Ty i ma te same zakazy. Najważniejsze progi:

| Decyzja | Kiedy |
|---|---|
| Wojna | wspólna granica, napięcie co najmniej 70 i szansa w najlepszym ataku co najmniej 35%; wtedy 20% na turę |
| Kaznodzieje | tylko religie niepogańskie; co najmniej 50 ⚑; 15% na turę |
| Święto | tylko religie pogańskie; co najmniej 80 ⚑, czyli koszt i 60 zapasu, gdy sąsiadom coś da; 20% na turę, także w pierwszych 20 turach |
| Obrona przed nawróceniem | presja co najmniej 70; 25% na turę |
| Interdykt | napięcie co najmniej 50 oraz Twoi kaznodzieje na jego ziemi albo wojna w ostatnich 10 turach; 25% na turę |
| Koalicja | napięcie co najmniej 50 i powód; 20% na turę |
| Świątynia | w pokoju i z zapasem prestiżu; 20% na turę |
| Pomoc przy kataklizmie | zaufanie do właściciela powyżej 20; 25% na turę dla każdej takiej prowincji, najwyżej jedna pomoc na turę |
| Frakcje | koncesja, gdy napięcie przekracza 65 |

Propozycje sojuszu, soboru i patronatu dostajesz najwyżej raz na 10 tur.

## Mapa: wszystkie prowincje

★ oznacza święte miejsce. Wierni to stan na początku gry.

| Prowincja | Właściciel | Teren | Wierni | Sąsiedzi |
|---|---|---|---|---|
| Arabia Północna | Islam | pustynia | 200 | Jerozolima, Lewant, Mekka, Mezopotamia |
| Rzym ★ | Zachód | równiny | 350 | Italia Północna, Kartagina |
| Italia Północna | Zachód | równiny | 350 | Arkona, Morawy, Panonia, Rzym |
| Lewant | Bizancjum | wybrzeże | 300 | Anatolia, Arabia Północna, Armenia, Jerozolima, Mezopotamia |
| Jerozolima ★ | Bizancjum | równiny | 150 | Aleksandria, Arabia Północna, Egipt, Lewant |
| Anatolia | Bizancjum | równiny | 400 | Armenia, Konstantynopol, Lewant |
| Konstantynopol ★ | Bizancjum | wybrzeże | 600 | Anatolia, Tracja |
| Armenia | Bizancjum | góry | 200 | Anatolia, Lewant, Mezopotamia, Persja |
| Libia | Bizancjum | pustynia | 200 | Aleksandria, Egipt, Kartagina |
| Kartagina | Bizancjum | wybrzeże | 300 | Libia, Rzym |
| Tracja | Bizancjum | równiny | 300 | Kijów, Konstantynopol, Panonia |
| Egipt | Koptowie | żyzne | 500 | Abisynia, Aleksandria, Jerozolima, Libia |
| Aleksandria ★ | Koptowie | wybrzeże | 400 | Egipt, Jerozolima, Libia |
| Abisynia | Koptowie | góry | 250 | Egipt, Jemen |
| Persja | Zoroastryzm | równiny | 450 | Armenia, Mezopotamia, Persepolis |
| Persepolis ★ | Zoroastryzm | równiny | 300 | Mezopotamia, Persja |
| Mezopotamia | Zoroastryzm | żyzne | 400 | Arabia Północna, Armenia, Lewant, Persepolis, Persja |
| Mekka ★ | Arabowie | pustynia | 200 | Arabia Północna, Jemen |
| Jemen | Arabowie | góry | 250 | Abisynia, Mekka |
| Arkona ★ | Słowianie | wybrzeże | 200 | Gniezno, Italia Północna, Morawy |
| Gniezno | Słowianie | równiny | 280 | Arkona, Gardariki, Morawy, Panonia |
| Morawy | Słowianie | góry | 230 | Arkona, Gniezno, Italia Północna, Panonia |
| Panonia | Słowianie | równiny | 320 | Gardariki, Gniezno, Italia Północna, Kijów, Morawy, Tracja |
| Gardariki | Słowianie | równiny | 250 | Gniezno, Kijów, Nowogród, Panonia |
| Nowogród | Słowianie | wybrzeże | 220 | Gardariki, Kijów |
| Kijów | Słowianie | równiny | 300 | Gardariki, Nowogród, Panonia, Tracja |

## Sterowanie

- **Mapa:** przeciąganie myszą albo strzałki przesuwają, kółko myszy albo klawisze `+` i `-` przybliżają. Kliknij prowincję, żeby zobaczyć szczegóły i akcje.
- **Zakładki:** Wiara (doktryna, uczeni, własna akcja, modlitwa), Świat (dyplomacja i wojny), Frakcje.
- **Esc:** zamyka otwarte okno, a gdy nic nie jest otwarte, pokazuje menu gry.
- **Menu gry** (Esc albo „☰”): „Pierwsze kroki”, powrót na ekran startowy, wyjście (nie w przeglądarce), głośność i wyciszenie.
- **Twoje partie:** są trzy miejsca, a każda partia zapisuje się sama i tylko w swoim. Na ekranie startowym można ją kontynuować albo usunąć. Wcześniejszej tury nie da się wczytać, a po zwycięstwie albo porażce miejsce się zwalnia.

### Samouczek

- **Okno powitalne** w pierwszej turze mówi, kim jesteś, czego brakuje Ci do własnego zwycięstwa i co Ci zagraża.
- **Lista „Pierwsze kroki”** nad mapą to 5–6 zadań bez nagród, w dowolnej kolejności; kliknięcie prowadzi na miejsce. Można ją zwinąć, zamknąć i otworzyć z menu gry.
- Pole **„Nie pokazuj w następnych partiach”** w oknie powitalnym wyłącza w kolejnych partiach okno i samoczynne pojawianie się listy. Lista zostaje w menu gry.

### Dźwięki i ustawienia

- Krótkie efekty, bez muzyki: kliknięcie, koniec tury, wypowiedzenie wojny (i dołączenie do cudzej), wygrana i przegrana bitwa, nawrócenie, kataklizm, zwycięstwo i porażka.
- Po turze słychać jeden dźwięk, najważniejszy dla Ciebie: koniec gry, wojna przeciw Tobie, kataklizm u Ciebie, nawrócenie z Twoim udziałem, a w ciszy koniec tury.
- Głośność na start to 70%. Ustawienia zapisują się na Twoim komputerze (w przeglądarce w jej pamięci). Przeglądarka może milczeć do pierwszego kliknięcia.

## Uruchomienie ze źródeł

Potrzebny jest Godot 4.8.

```bash
godot --headless --path . --import   # raz, po pobraniu repozytorium
godot --path .
```

Testy:

```bash
godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

Projekty zmian są w `docs/superpowers/specs/`, a zasady pracy z kodem w `CLAUDE.md`. Liczby z tego opisu są stałymi w `scripts/engine/`, a dane startowe leżą w `data/`.

Licencja: GPL-3.0.
