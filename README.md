# religion-manager

Turowa gra strategiczna o religiach VII wieku: doktryna, frakcje, dyplomacja, wojna i schizmy. Gra jest w budowie, a interfejs jest po polsku.

**Zagraj w przeglądarce:** https://tomi77.github.io/religion-manager/ (ostatnia wydana wersja; `master` bywa nowszy). Partia nie jest zapisywana, więc zamknięcie karty ją kończy.

## O grze

- **7 grywalnych religii:** islam, chrześcijaństwo zachodnie, wschodnie i koptyjskie, zoroastryzm, religie arabskie i słowiańskie. Każda ma własną cechę, akcję i warunek zwycięstwa.
- **Doktryna** na czterech osiach (Dogmatyzm, Hierarchia, Synkretyzm, Transcendencja). Odejście od początkowej doktryny drażni którąś z frakcji, a zaniedbana frakcja może odejść w schizmę.
- **Dyplomacja:** sojusze, sobory, interdykty, misjonarze, patronat i koalicje.
- **Wojna** o prowincje, z casus belli, okupacją i pokojem na warunkach.
- **Nawracanie** prowincji przez kaznodziejów.

W danych jest jeszcze 5 religii (judaizm, manicheizm, hinduizm, buddyzm, religie germańskie). Nie mają prowincji, więc nie da się nimi grać.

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

Projekty zmian są w `docs/superpowers/specs/`, a zasady pracy z kodem w `CLAUDE.md`.
