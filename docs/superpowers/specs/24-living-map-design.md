# Spec 24: Żywa mapa

Data: 2026-12-28. Status: projekt zatwierdzony przez użytkownika.

## Cel

Mapa przestaje być schematem z prostokątów i pokazuje świat: teren, prawdziwe kształty prowincji oraz ludziki, które robią to, co naprawdę dzieje się w grze. Zasady gry się nie zmieniają. Mapa tylko odczytuje `GameState`.

## Decyzje użytkownika

| Temat | Decyzja |
|---|---|
| Styl | stara mapa ilustrowana: pergamin, rysowane góry, drzewa i wydmy, figurki jak z manuskryptu; próbka przyjęta |
| Miejsce | mapa na całą zakładkę z wysuwanym panelem prowincji; docelowo mapa jako tło całej gry (runda wyglądu paneli po etapie 8 ze specu 23) |
| Ludziki | stale animowany bieżący stan świata, bez odtwarzania wydarzeń tury |
| Skalowanie | bliżej = więcej szczegółów |
| Wybór religii | ta sama mapa bez podziału na prowincje: kolor, nazwa, teren i ludziki |

Podział na trzy plany: **24a** mapa, **24b** ludziki, **24c** wybór religii. Każdy kończy się zrzutami do oceny użytkownika.

## Podejście

Skrypt narzędziowy przelicza dane Natural Earth (domena publiczna) na jeden plik w repo, `data/map_geometry.json`. Gra czyta tylko ten plik; danych źródłowych w repo nie ma. Rysowanie jest wektorowe, więc obraz jest ostry przy każdym przybliżeniu, a prowincja zmienia kolor od razu po zmianie właściciela.

Odrzucone: jeden duży obraz w tle (rozmywa się przy przybliżaniu, kolory prowincji i tak trzeba rysować osobno).

## Część 24a: mapa

### Dane

- Zasięg: długość od −9° do 64°, szerokość od 5° do 60,5°. Plik zawiera lądy, jeziora z Morzem Kaspijskim, rzeki, pustynie, symbole terenu, kształty prowincji, położenie miast i szlaki.
- Prowincje leżą w prawdziwych miejscach. `position` w `provinces_historical.json` zostaje bez zmian i nie służy już mapie.
- **Granice zgodne z zasadami:** dwie prowincje stykają się tylko wtedy, gdy sąsiadują w `ProvinceGraph`. Pozostałe rozdziela pas ziemi niczyjej albo morze. Sąsiadów, którzy się nie stykają, łączy szlak rysowany kropkami. Test sprawdza obie strony tej reguły.
- Teren symboli pochodzi z obszarów Natural Earth (góry, pustynie), a lasy z szerokości geograficznej. Typ terenu prowincji z zasad jest zawsze widoczny koło jej miasta: `mountains` ma tam góry, `desert` wydmy, `fertile` pola, `plains` łąki z drzewami, `coast` łódź albo przystań.

### Widok

- Warstwy od dołu: morze, ląd, pustynie, kolor prowincji, rzeki i jeziora, granice, szlaki, symbole terenu, miasta z nazwami, oznaczenia, faktura papieru.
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

- Nasuwa się z prawej na mapę po wybraniu prowincji. Zamyka go ×, `Esc` albo kliknięcie w morze lub ziemię niczyją.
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

- **Pokój:** 2–3 scenki na prowincję dobrane do terenu, w kolorach jej religii: rolnik, pasterz, karawana, mnich, łódź. Prowincja, w której trwa walka lub okupacja, ma ich mniej.
- **Wojna:** walka stoi na wspólnej granicy stron, najwyżej w dwóch miejscach na wojnę. Bez wspólnej granicy obie strony mają obozy we własnych prowincjach. W prowincji okupowanej stoi garnizon okupanta. Wspierający (`SupportManager.supporters`) mają żołnierza przy bitwie po swojej stronie.
- **Misjonarze** (`missionary_missions`) wędrują między miastami obu religii i nauczają u celu.
- **Kaznodzieje** (`preacher_missions`) nauczają w swojej prowincji. Im większa presja ich religii, tym więcej słuchaczy ma jej kolor.
- Z daleka widać tylko bitwy, garnizony i nauczających. Scenki pokojowe pojawiają się przy zbliżeniu.
- Najechanie pokazuje krótki opis, np. „Islam atakuje: Lewant”. Kliknięcie otwiera panel prowincji, w której stoi ludzik.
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

- Zmiany zasad, sąsiedztwa i danych prowincji.
- Scenki odtwarzające wydarzenia tury.
- Mapa jako tło całej gry (po etapie 8).
- Muzyka i dźwięki.
