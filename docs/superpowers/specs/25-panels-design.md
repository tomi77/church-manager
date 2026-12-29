# Spec 25: Panele jako okna nad mapą

Data: 2026-12-28. Status: projekt zatwierdzony przez użytkownika. Wdrożenie: 25a scalone do `master`, 25b wdrożone na gałęzi `spec-25-panels-b`.

## Cel

Mapa staje się tłem całej gry, a zakładki oknami nad nią, w stylu pasującym do pergaminowej mapy. Zasady gry się nie zmieniają.

## Decyzje użytkownika

| Temat | Decyzja |
|---|---|
| Układ | mapa wypełnia całe okno gry, nad nią wąski górny pasek |
| Okna | wysuwane z prawej, na około połowę ekranu, jedno naraz |
| Styl | „księga”: ciemny pasek jak skórzana oprawa, okna pergaminowe |
| Wiara | suwaki osi zamiast wykresu i przycisków, dwie karty |

Podział na dwa plany: **25a** powłoka, okna i styl; **25b** nowe układy Świata, Wiary i Frakcji.

## Układ

- **Mapa** wypełnia całe okno i cały czas żyje, także pod otwartym oknem. Zakładka „Mapa” znika; całą mapę odsłania zamknięcie okna.
- **Górny pasek:** religia, tura, prestiż, wojny, przyciski Wiara, Świat i Frakcje oraz „Zakończ turę”. Licznik idei i kropki ostrzeżeń zostają na przyciskach. Pasek ma zostawić miejsce na przyszłe menu gry (zmiana języka, zakończenie partii); samo menu nie należy do tego specu.
- **Ostrzeżenia** (napięta frakcja, zwycięstwo rywala, własne zwycięstwo, zagrożone prowincje) są w wąskim pasku pod górnym i tylko wtedy, gdy jest o czym mówić. Kliknięcie prowadzi do właściwego okna albo prowincji.
- **Okna** zamyka ×, `Esc` albo ponowne kliknięcie przycisku. Po „Zakończ turę” okno zostaje otwarte. Kliknięcia i przewijanie na oknie i na pasku nie trafiają w mapę.
- Gdy wybrane miejsce znalazłoby się pod oknem albo paskiem, mapa przesuwa się tak, żeby było widoczne.

## Okna

- **Prowincja:** ta sama treść co dziś, w węższym oknie. Kliknięcie prowincji zastępuje nim otwarte okno, a otwarcie innego okna zamyka prowincję.
- **Świat (25b):** religie jako przyciski u góry, pod nimi szczegóły wybranej: paski Zaufanie, Gospodarka i Napięcie z pełnymi nazwami i najbliższym progiem, akcje podzielone na dostępne i niedostępne, powód blokady przy przycisku. Trwające wojny i konflikty na górze. Wybrana religia ma podświetlone ziemie na mapie. Gdy Świat jest otwarty, kliknięcie obcej ziemi wybiera jej religię, a nie prowincję.
- **Wiara (25b):** karty „Doktryna” oraz „Uczeni i idee (liczba)”. Na pierwszej cecha, własna akcja, cztery suwaki osi z nazwami obu końców, edykt, sobór i reakcja frakcji. Suwak pokazuje położenie osi, położenie początkowe (`baseline_axes`) i, po wyborze kierunku, położenie po zmianie. W typowej sytuacji nic się nie przewija w oknie 1280x720.
- **Frakcje (25b):** trzy karty jedna pod drugą: wpływ, napięcie, preferencje i dzisiejsze akcje.
- **Pozostałe:** okienka decyzji, podsumowanie tury, koniec gry i karta wyboru religii dostają styl księgi bez zmiany treści.

## Poprawki przy okazji (25b)

- Sojusz, misjonarze i wasalstwo w `ActionPanel` włączają ochronę przed przypadkowym drugim kliknięciem, tak jak legat.
- Legat i „Zwolnij wasala” mają różne ikony.
- Pasek przewijania nie dotyka liczb ani krawędzi przycisków.
- Okienko potwierdzenia w Świecie wygląda jak pozostałe okienka decyzji: przyciemnione tło, przyciski na całą szerokość, nazwa akcji zamiast „OK”.
- Nazwa prowincji jest tytułem jej okna, a × na ekranie wyboru religii leży wewnątrz karty.
- Ikony przy terenie, wiernych i świętym miejscu są w jednym stylu i jednej szerokości.
- Karta dominującej frakcji mówi to napisem, a nie tylko ramką.

Z recenzji 25a:

- Ochronę przed drugim kliknięciem dostają też oba sobory w `ActionPanel`.
- Teksty mówią o oknach, nie o zakładkach (`ProvinceActions`, `OwnActionTexts`, `TurnSummary`).
- Fokus nie przepada po zamknięciu okienka końca gry, po obronie prowincji ani po decyzji o idei.
- Przy otwartej prowincji Tab z paska prowadzi prosto do × jej panelu, a nie przez wszystkie miasta.
- Lista religii w Świecie nie łamie nazw na trzy wiersze i nie ma drugiego paska przewijania.
- Podświetlenie ziem wybranej religii: `reveal` i `_uncover_selected` zakładają dziś, że wybór to prowincja z otwartym panelem; trzeba je przejrzeć.
- Ostrzeżenie o własnym zwycięstwie jest za blade nad terenem.
- `UIConstants.religion_accent_color` nie ma już użycia poza testami: użyć w nowym układzie albo usunąć.

## Część 25a

Mapa w tle, górny pasek, pasek ostrzeżeń, otwieranie i zamykanie okien, styl księgi wszędzie. Obecna treść zakładek trafia do okien prawie bez zmian, więc Wiara i Świat jeszcze się przewijają.

## Sprawdzenie

- Testy powłoki: otwieranie, zamykanie, klawiatura, kliknięcia nieprzechodzące na mapę, pasek ostrzeżeń.
- Kontrast tekstu na jego tle: co najmniej 4,5:1 dla zwykłego tekstu i 3:1 dla dużych nagłówków oraz nieaktywnych przycisków.
- Prawdziwe okno 1280x720 i 1600x900 bez błędów, zrzuty do oceny użytkownika.
- Płynność co najmniej 60 klatek na sekundę z otwartym oknem.

## Poza zakresem

Zmiana języka oraz zakończenie partii z powrotem na ekran startowy: zgłoszone przez użytkownika 2026-12-28, do zaplanowania osobno.

## Ustalenia i znane usterki 25b

Ustalenia:

- Otwarcie okna Świat i zmiana wybranej religii przesuwają mapę tylko wtedy, gdy nie widać żadnego miasta tej religii. Zmiana rozmiaru okna gry nie przesuwa mapy na religię.
- Przy otwartym oknie Świat kliknięcie własnej ziemi otwiera prowincję i zamyka okno.
- Przyciski religii mają krótkie nazwy, a ich miary są w podpowiedzi.
- Świat może się przewijać, a Frakcje przy kilku napiętych frakcjach.
- Nowa idea otwiera stronę „Uczeni i idee”. Z dwóch stron okna Wiara bez przewijania ma być tylko „Doktryna”.
- Teren i wierni są opisani słowami; ikona (★) została przy świętym mieście.
- Po zamknięciu okienka potwierdzenia cała gra przez 0,4 s nie przyjmuje kliknięć.

Usterki zostawione:

- Pola `accent_color` w danych i silniku UI nie czyta; usunięcie wymaga zmian w `scripts/engine`.
- Napięcie 39,5–39,9 widać jako „40”, ale bez przycisków odpowiedzi.
- Po zamknięciu okienka końca gry przy otwartej prowincji fokus trafia na mapę.
