# Spec 27: Zapis partii

Data: 2026-12-31. Status: projekt użytkownika (miejsca na partie, automatyczny zapis, usuwanie), wykonany na gałęzi `spec-27-save-game`.

## Zasady

- **Trzy miejsca na partie.** Każda partia zapisuje się sama i tylko we własnym miejscu, po każdym ruchu i po każdej turze. Nie ma ręcznego zapisu ani wczytywania wcześniejszych tur, więc pechowego losowania nie da się cofnąć.
- **Ekran startowy:** gdy jest jakaś partia, otwiera się okno „Twoje partie”. Zajęte miejsce ma „Kontynuuj” i „Usuń” (z pytaniem), puste „Nowa gra”. Bez żadnej partii gra od razu pokazuje wybór religii, a partia trafia do pierwszego miejsca. Do okna wraca przycisk „Twoje partie”.
- **Zajętego miejsca nie da się nadpisać:** trzeba je najpierw usunąć.
- **Menu gry:** „Wróć na ekran startowy” i „Wyjdź z gry” nie pytają, gdy partia jest zapisana. Pytają, gdy zapis się nie udał; dopóki się nie udaje, nad mapą stoi ostrzeżenie.
- **Rozstrzygnięta partia** (koniec gry albo klęska gracza) zwalnia miejsce.
- **Uszkodzony albo niezgodny zapis** jest opisany w oknie i można go tylko usunąć.

## Technika

- `SaveManager` zamienia cały `GameState` na słowniki po polach skryptów. Nowe pole zapisuje się samo, a brakujące w starszym zapisie dostaje wartość domyślną. Wspólne obiekty (wojna w propozycji pokoju) zostają wspólne.
- `SaveSlots` trzyma pliki `user://saves/slot_N.save`: suma kontrolna, zapis do pliku tymczasowego i zamiana. Pliki nie zawierają obiektów Godota, więc nie uruchomią kodu.
- W przeglądarce gra działa tylko w jednej karcie (Web Locks w `tools/web/shell.html`), bo każda karta ma własną kopię `user://` i przy zapisie zastąpiłaby partie z drugiej.
- `SaveSlots.FORMAT` podnosi się tylko wtedy, gdy starszych zapisów nie da się wczytać.
- Razem z partią zapisuje się postęp listy „Pierwsze kroki”. Podsumowanie ostatniej tury po wczytaniu się nie pokazuje.
