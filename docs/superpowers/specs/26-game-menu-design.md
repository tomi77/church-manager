# Spec 26: Menu gry i zakończenie partii

Data: 2026-12-29. Status: projekt zatwierdzony przez użytkownika, scalony do `master`. Uzupełnienie z etapu 9a: wersja webowa nie ma przycisków „Wyjdź z gry” (`GameMenu.quit_available`), bo zamknięcie gry w przeglądarce zostawia kartę z martwym obrazem. Dotyczy to wszystkich wzmianek o tym przycisku niżej.

## Cel

Partię da się zakończyć w każdej chwili i wrócić do wyboru religii bez zamykania programu. Dziś prowadzi tam tylko „Nowa gra” w okienku końca gry albo klęski, a po jego zamknięciu nie ma już żadnej drogi.

## Decyzje użytkownika

| Temat | Decyzja |
|---|---|
| Wejście | menu gry pod przyciskiem „☰” i pod `Esc` |
| Zapis partii | później, jako osobny etap po strojeniu |

## Menu gry

- Przycisk „☰” stoi na końcu górnego paska, za „Zakończ turę”. Klawiaturą dochodzi się do niego Tabem i strzałkami. Działa także wtedy, gdy „Zakończ turę” jest nieaktywne.
- Okienko na środku z przyciemnioną mapą ma przyciski „Wróć do gry” (domyślnie zaznaczony), „Zakończ partię” i „Wyjdź z gry”.
- `Esc` najpierw zamyka to, co otwarte: potwierdzenie, okno, prowincję. Dopiero gdy nic nie jest otwarte, pokazuje menu. W menu `Esc` wraca do gry, a na pytaniu cofa do menu.
- Menu nie otwiera się, gdy na ekranie jest okienko decyzji, podsumowania tury albo końca gry, ani w czasie krótkiej blokady kliknięć.
- Po powrocie do gry fokus wraca tam, gdzie był przed otwarciem menu.

## Potwierdzenie

- „Zakończ partię” i „Wyjdź z gry” pytają w tym samym okienku: „Partia przepadnie, bo gra jej nie zapisuje.” Do wyboru są „Anuluj” (domyślnie zaznaczone) i przycisk z nazwą czynności.
- Pytania nie ma, gdy partia jest rozstrzygnięta albo religia gracza została pokonana.
- Po zmianie treści okienka i po jego zamknięciu działa ta sama krótka blokada kliknięć co po innych okienkach, więc dwuklik ani podwójny Enter niczego nie zakończy.

## Po zakończeniu partii

Gra czyści stan i otwiera mapę wyboru religii, tą samą drogą co „Nowa gra”. Rankingu nie pokazuje, bo przerwana partia nie ma zwycięzcy.

## Inne ekrany

- Ekran startowy ma w prawym górnym rogu przycisk „Wyjdź z gry”, bez pytania.
- Okienko końca gry się nie zmienia. Po „Zamknij” na start prowadzi menu.
- Zamknięcie okna przyciskiem systemowym działa od razu, bez pytania.

## Sprawdzenie

- Testy: kolejność `Esc`, blokada menu pod okienkami, potwierdzenie i jego brak po końcu gry, dwuklik, klawiatura na pasku, pasek w 1280x720.
- Po zakończeniu partii każde pole `GameState` ma wartość początkową.
- Prawdziwe okno 1280x720 i 1600x900: partia → menu → zakończenie → druga partia inną religią, bez błędów.

## Poza zakresem

- **Zapis partii** i „Kontynuuj” na ekranie startowym: osobny etap, najlepiej po strojeniu, gdy stan gry przestanie się zmieniać. Zniknie wtedy ostrzeżenie o utracie partii.
- **Wybór języka** (polski i angielski): osobny etap; przełącznik trafi do tego menu.
