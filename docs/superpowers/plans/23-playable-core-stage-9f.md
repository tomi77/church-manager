# Etap 9f: pomoc przy kataklizmie

**Cel:** gracz i NPC mogą wysłać ludzi do cudzej prowincji z kataklizmem. Zasady i liczby: spec 23, „Etap 9f”.

- [x] **Silnik:** `AidManager`, `Province.aided_by`, krok NPC w `TurnManager` po świętach, zdarzenie `aid_sent`. Testy: ludzie się przenoszą, presja według udziału, obcięcia, Święty Ogień, zakazy, raz na kataklizm, NPC od zaufania powyżej 20.
- [x] **Panel prowincji:** przycisk w `DisasterSection` u obcych, skutek przed kliknięciem, powód blokady, ochrona przed dwuklikiem.
- [x] **Teksty:** podsumowanie tury (tylko pomoc dla gracza), powód zmiany zaufania w oknie Świat.
- [x] **Mapa:** scenka `aid`, grupka idzie z miasta do miasta i nie wraca.
- [x] **Pomiar i dokumenty:** tryb `helping` w `tools/balance`, README, `CLAUDE.md`.
- [ ] **Na końcu:** zrzuty z okna gry, pomiar gotowej gry, jedna recenzja.
