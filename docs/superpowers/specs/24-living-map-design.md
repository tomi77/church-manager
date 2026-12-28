# Spec 24: Żywa mapa

Data: 2026-12-28. Status: projekt zatwierdzony przez użytkownika.

## Cel

Mapa przestaje być schematem z prostokątów i pokazuje świat: teren, prawdziwe kształty prowincji oraz ludziki, które robią to, co naprawdę dzieje się w grze. Mapa tylko odczytuje `GameState`. Jedyna zmiana zasad to sąsiedztwo prowincji, dopasowane do prawdziwej mapy.

## Decyzje użytkownika

| Temat | Decyzja |
|---|---|
| Styl | stara mapa ilustrowana: pergamin, rysowane góry, drzewa i wydmy, figurki jak z manuskryptu; próbka przyjęta |
| Miejsce | mapa na całą zakładkę z wysuwanym panelem prowincji; docelowo mapa jako tło całej gry (runda wyglądu paneli po etapie 8 ze specu 23) |
| Ludziki | stale animowany bieżący stan świata, bez odtwarzania wydarzeń tury |
| Skalowanie | bliżej = więcej szczegółów |
| Granice | prowincje stykają się jak na prawdziwej mapie, bez ziemi niczyjej; sąsiedztwo w zasadach idzie za mapą |
| Wybór religii | ta sama mapa bez podziału na prowincje: kolor, nazwa, teren i ludziki |

Podział na trzy plany: **24a** mapa, **24b** ludziki, **24c** wybór religii. Każdy kończy się zrzutami do oceny użytkownika.

## Podejście

Skrypt narzędziowy przelicza dane Natural Earth (domena publiczna) na jeden plik w repo, `data/map_geometry.json`. Gra czyta tylko ten plik; danych źródłowych w repo nie ma. Rysowanie jest wektorowe, więc obraz jest ostry przy każdym przybliżeniu, a prowincja zmienia kolor od razu po zmianie właściciela.

Odrzucone: jeden duży obraz w tle (rozmywa się przy przybliżaniu, kolory prowincji i tak trzeba rysować osobno).

## Część 24a: mapa

### Dane

- Zasięg: długość od −38° do 86°, szerokość od 10° do 60,5°, żeby cała mapa miała kształt zakładki. Plik zawiera lądy, jeziora z Morzem Kaspijskim, rzeki, pustynie, symbole terenu, kształty prowincji, położenie miast i szlaki.
- Prowincje leżą w prawdziwych miejscach. Drobne wyspy (m.in. Eubea, Rodos) nie należą do nikogo. `position` w `provinces_historical.json` zostaje bez zmian i nie służy już mapie.
- **Granice zgodne z zasadami:** dwie prowincje stykają się wtedy i tylko wtedy, gdy sąsiadują w `ProvinceGraph`. Wyjątkiem są dwa szlaki morskie rysowane kropkami: Rzym – Kartagina i Abisynia – Jemen. Test sprawdza obie strony tej reguły.
- **Sąsiedztwo w zasadach zmienia się tak, żeby zgadzało się z mapą** (zgoda użytkownika 2026-12-28):
  - dochodzi 12 par: Italia Północna z Arkoną, Morawami i Panonią; Tracja – Kijów; Jerozolima z Aleksandrią i Arabią Północną; Mezopotamia z Armenią i Persepolis; Arkona – Morawy; Gniezno – Panonia; Panonia – Kijów; Lewant – Armenia;
  - znikają 3 pary, które dzieli inna prowincja: Mekka – Lewant, Lewant – Egipt, Konstantynopol – Armenia.
- Teren symboli pochodzi z obszarów Natural Earth (góry, pustynie), a lasy z szerokości geograficznej. Typ terenu prowincji z zasad jest zawsze widoczny koło jej miasta: `mountains` ma tam góry, `desert` wydmy, `fertile` pola, `plains` łąki z drzewami, `coast` łódź albo przystań.

### Widok

- Warstwy od dołu: morze, ląd, pustynie, kolor prowincji, najechanie, rzeki i jeziora, granice i oznaczenia, brzegi i szlaki, symbole terenu, faktura papieru, miasta z nazwami.
- Symbole terenu mają dwa zestawy: rzadszy dla widoku z daleka i gęstszy, drobniejszy dla zbliżenia. Przechodzą w siebie płynnie.
- Nazwy i miasta mają stały rozmiar na ekranie, najmniej 11 px. Z daleka, gdy nazwy nachodziłyby na siebie, zostają widoczne tylko te, które się mieszczą; nazwa wybranej prowincji i prowincji gracza ma pierwszeństwo. Wszystkie miasta są widoczne zawsze.
- Miasto ma kształt zależny od religii właściciela.

### Sterowanie

- Kółko myszy i gest na gładziku przybliżają do kursora. Przeciąganie i przewijanie dwoma palcami przesuwają mapę. Klawiatura: `+`, `−` i strzałki, gdy mapa ma fokus.
- Przyciski w rogu mapy: `+`, `−`, **Cała mapa**, **Moje ziemie**.
- Najmniejsze przybliżenie wypełnia zakładkę mapą, największe to 6× większe. Nie da się wyjechać poza mapę.
- Gra zaczyna się widokiem na prowincje gracza. Zwykłe odświeżenie po akcji ani zmiana zakładki nie zmieniają widoku.
- Kliknięcie prowincji wybiera ją i otwiera panel. Przeciągnięcie nie jest kliknięciem. Miasta są przyciskami, więc prowincję da się wybrać z klawiatury.

### Panel prowincji

- Nasuwa się z prawej na mapę po wybraniu prowincji. Zamyka go ×, `Esc` albo kliknięcie w morze lub ziemię spoza gry.
- Gdy wybrana prowincja znalazłaby się pod panelem, mapa przesuwa się tak, żeby była widoczna.
- Kliknięcia i przewijanie na panelu nie trafiają w mapę.

### Oznaczenia

- **Okupacja:** ukośne pasy w kolorze okupanta na całej prowincji (`WarManager.provinces_occupied_by`).
- **Zagrożenie nawróceniem:** obwódka w kolorze religii o największej obcej presji, progi jak dotąd (61 i 85); powyżej 85 pulsuje.
- **Święte miejsce:** złota gwiazda przy mieście.
- **Wybrana prowincja:** jasna, grubsza obwódka.
- **Najechana prowincja:** delikatne rozjaśnienie i podpowiedź z nazwą.
- Oznaczenia nakładają się, nie zastępują: okupowana, zagrożona i wybrana prowincja pokazuje wszystkie trzy.

## Część 24b: ludziki

- **Pokój:** 2–3 scenki na prowincję dobrane do terenu, w kolorach jej religii: rolnik, pasterz, karawana, mnich, łódź. Prowincja, w której trwa walka lub okupacja, ma jedną, a w małej ustępują też miejsca misjom.
- **Wojna:** walka stoi na wspólnej granicy stron, najwyżej w dwóch miejscach na wojnę. Szlak morski to nie granica. Bez wspólnej granicy obie strony mają obozy we własnych prowincjach. Walka najpierw stoi przy prowincjach, których nikt jeszcze nie zajął. W prowincji okupowanej stoi garnizon okupanta. Wspierający (`SupportManager.supporters`) mają żołnierza przy bitwie po swojej stronie.
- **Misjonarze** (`missionary_missions`) wędrują od miasta swojej religii do ziemi drugiej, tam nauczają i wracają, a na morzu płyną łodzią. Widać ich także z daleka.
- **Kaznodzieje** (`preacher_missions`) nauczają w swojej prowincji. Im większa presja ich religii, tym więcej słuchaczy ma jej kolor.
- Z daleka widać tylko bitwy, obozy, garnizony i nauczających. Scenki pokojowe pojawiają się przy zbliżeniu.
- Najechanie pokazuje krótki opis, np. „Islam atakuje: Lewant”. Kliknięcie otwiera panel prowincji, w której stoi ludzik, a przy bitwie panel prowincji obrońcy.
- Rozstawienie jest stałe dla danego stanu gry: odświeżenie nie przestawia ludzików.
- Animacje stoją, gdy mapa jest niewidoczna. Przełącznik **Animacje** w rogu mapy je wyłącza; wtedy ludziki stoją, ale są widoczne.

## Część 24c: wybór religii

- Ta sama mapa. Prowincje jednej religii tworzą jeden obszar bez granic w środku, z jej kolorem i dużą nazwą. Teren i scenki pokojowe jak w grze.
- Najechanie podświetla ziemie religii. Kliknięcie otwiera kartę: symbol, nazwa, liczba prowincji, warunek własnego zwycięstwa i przycisk **Rozpocznij grę**.
- Religie są też dostępne z klawiatury.

## Jakość

- Cel: 60 klatek na sekundę w oknie 1600×900 na komputerze użytkownika (Apple M1), także podczas przesuwania i przybliżania.
- Kształty i siatki symboli wczytują się raz na uruchomienie gry i są wspólne dla wszystkich widoków.
- Każda część ma testy oraz skrypt sprawdzający prawdziwe okno 1280×720 i 1600×900.

## Poza zakresem

- Zmiany zasad i danych prowincji inne niż sąsiedztwo.
- Scenki odtwarzające wydarzenia tury.
- Mapa jako tło całej gry (po etapie 8).
- Muzyka i dźwięki.

## Do strojenia w etapie 9 (spec 23)

Pomiar przed zmianą sąsiedztwa i po niej, 70 partii z biernym graczem:

| | przed | po |
|---|---|---|
| Mediana długości partii (tury) | 58,5 | 62 |
| Najkrótsza i najdłuższa partia | 48 i 131 | 48 i 200 |
| Wojny na partię | 4,56 | 7,66 |
| Aneksje napastników | 52 | 175 |
| Aneksje obrońców | 29 | 19 |

- Więcej granic to więcej wojen, a napastnicy częściej biorą ziemię.
- **Słowianie prawie nie mogą podbijać.** Szansa ich pierwszej bitwy to 23–24%. Podbili prowincję w 1 partii na 40 przed zmianą i w żadnej ze 140 po niej, więc to słabość starsza niż ta zmiana. Do czasu strojenia `test_war_reachability.gd` pomija Słowian.
