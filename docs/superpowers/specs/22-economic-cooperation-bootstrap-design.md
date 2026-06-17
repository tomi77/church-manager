# Plan 22 — Bootstrap współpracy ekonomicznej (geographic affinity)

> **Spec dla:** Plan 22 — analogiczny do Plan 21, ale dla `RelationState.economic_cooperation`. Pole startuje od `0.0`, a jedyne źródło pasywne to `recognize_suzerainty` (+20 jednorazowo). Próg sojuszu (`ALLIANCE_ECONOMIC_THRESHOLD = 60`) jest praktycznie niedostępny od startu, jeśli player nie zbuduje trust >50 (OR-condition). Plan 22 wprowadza **geographic affinity** — religie sąsiadujące przez prowincje mają niezerowy ekonomiczny baseline.
>
> **W zakresie:**
> 1. 5 nowych stałych w `DiplomacyManager` (3 affinity tiers + drift rate + pairs threshold).
> 2. 1 nowa metoda `compute_economic_affinity(rel_a, rel_b, graph) -> float` w `DiplomacyManager` + 1 helper `_count_adjacent_province_pairs`.
> 3. Rozszerzenie `TurnManager._process_diplomacy` o **asymetryczny drift** `economic_cooperation` w stronę affinity (tylko UP, +0.5/turn), **blokowany dla par w aktywnej wojnie**.
> 4. Update CLAUDE.md cross-reference.
>
> **Wyłączone z zakresu:**
> - **Symetryczny drift** (econ > affinity → decay back) — odrzucone, akcje gracza (suzerainty) muszą być trwałe.
> - **Auto-decay econ podczas wojny** — drift jest po prostu wstrzymany, nie odwrócony. Ekonomia nie spada sama, ale przestaje rosnąć. Aktywne mechanizmy "destruction of trade" (np. potencjalna `casus belli = trade_disruption`) to oddzielny plan.
> - **Trade hubs / kontrola kluczowych prowincji** — odrzucone (mniej dynamiczne; geographic adjacency reaguje na zmiany własności prowincji organicznie).
> - **Cache affinity** — affinity recompute per (relation, turn). Przy obecnych 26 prowincjach koszt jest pomijalny.
> - **Wpływ na AI** — Plan 22 nie modyfikuje `AIManager`. Bootstrap econ pośrednio wpływa na alliance threshold (60), ale Plan 18-20 AI nie inicjuje sojuszy.
> - **UI feedback / event log** — Plan 22 jest engine-only.
> - **Migration save'ów** — istniejące save'y dostają econ drift natychmiast po wczytaniu (działa addytywnie, brak migration steps).

---

## Sekcja 1: Kontekst i motywacja

**Stan przed Plan 22 (po Plan 21 trust bootstrap):**

`RelationState` ma 3 pola "diplomacy values":
- `theological_trust: float = 0.0` (drift do per-pair affinity, Plan 21)
- `economic_cooperation: float = 0.0` (**no drift** — Plan 22 target)
- `military_tension: float = 0.0` (decay −1.0/turn przy pokoju, blokowane podczas wojny)

Mechanizmy zmiany `economic_cooperation`:

| Akcja | Próg | Δecon |
|-------|------|-------|
| `recognize_suzerainty` | trust **> 40** | **+20** (jednorazowo) |
| Natural per-turn growth | — | **brak** |
| Startowy bonus (fixture) | — | **brak** |
| Próg alliance (OR z trust) | econ **> 60** | (gate) |

**Problem rozruchu:**

- `economic_cooperation` nigdy nie rośnie pasywnie — od `0.0` może wzrosnąć tylko gdy player wywoła `recognize_suzerainty` (+20), które wymaga `trust > 40` (samo wymaga player elevation, bo Plan 21 baseline dla same-family to 35).
- Próg sojuszu używa OR: `theological_trust > 50 OR economic_cooperation > 60`. Plan 21 odblokowuje trust path (player może elevate sobór + missionaries do trust 50). Econ path pozostaje niedostępny pasywnie.
- Sojusz dwiema ścieżkami był design intent (spec 03) — "ekonomia jako alternatywa dla teologii". Bez econ bootstrap ścieżka ekonomiczna istnieje tylko nominalnie.

→ **Bez econ bootstrap, sojusz przez ekonomię jest design dead code.** Plan 22 odblokowuje organic econ buildup między religiami sąsiadującymi geograficznie (handel wynikający z bliskości terytorialnej).

**Po Plan 22:**

Każda para religii ma per-pair `economic_affinity` (wyliczany z `province_graph` dynamicznie — liczba par sąsiadujących prowincji o różnych właścicielach). `economic_cooperation` driftuje pasywnie w stronę affinity z rate +0.5/turn (asymetrycznie, tylko UP), **blokowany dla par w aktywnej wojnie**.

Po ~60 turach pokoju geographic neighbors (3+ par sąsiednich prowincji) osiągają econ=30. Suzerainty (+20 jednorazowo) dorzuca do 50, a player musi nudge'ować dalej (np. przez Plan 06 tribute, fictional trade treaty w przyszłości) by przekroczyć alliance threshold 60.

**Co bootstrap odblokowuje vs co wymaga player elevation:**

| Sąsiedztwo | Adjacent pairs | Baseline econ | Suzerainty+20 | Alliance gate |
|-----------|---------------|---------------|---------------|---------------|
| Strong border | 3+ | 30 | 50 | ✗ (60 needed) |
| Limited contact | 1–2 | 15 | 35 | ✗ |
| No contact | 0 | 5 | 25 | ✗ |

→ **Plan 22 NIE odblokowuje sojuszu organicznie** — baseline + suzerainty wciąż poniżej 60. Plan 22 aktywuje ścieżkę ekonomiczną jako *realny budżet* (35-50), a nie pozbawia sojuszu znaczenia.

**MVP rationale:** Plan 22 jest small subsystem analogiczny do Plan 21 (1 nowa metoda + rozszerzenie 1 etapu pipeline + 4 stałe). Naprawia drugi design gap (po Plan 21) — econ path do alliance był nominalny.

**Różnice względem Plan 21 (trust):**

| Aspekt | Trust (Plan 21) | Econ (Plan 22) |
|--------|-----------------|----------------|
| Source affinity | `religious_family` (static) | `province_graph` (dynamic) |
| Affinity cap | 35 / 20 / 5 | 30 / 15 / 5 |
| War blocks drift? | **Nie** (trust = doctrinal baseline, niezależny od wojny) | **Tak** (handel rozpada się podczas konfliktu) |
| Affinity recompute | static (z fixture) | per-turn (z graph) |
| Symmetry of pair | symmetric (family) | symmetric (adjacency) |

**Kluczowa różnica:** trust to *strukturalne* podobieństwo doktrynalne, które trwa niezależnie od wojny. Econ to *przepływ* — wymaga otwartych granic. War blocks drift jest historycznym intuicyjnym i mechanicznie spójnym z `PEACE_TENSION_DECAY_PER_TURN` (też blokowane przez wojnę).

---

## Sekcja 2: Cele projektowe

1. **Aktywować ścieżkę ekonomiczną do sojuszu** — bez modyfikacji `ALLIANCE_ECONOMIC_THRESHOLD` ani logiki `declare_alliance`.
2. **Asymetryczny drift do per-pair baseline** — akcje gracza (suzerainty) powyżej baseline są trwałe.
3. **Geographic affinity dynamiczny** — reaguje na zmiany własności prowincji (Plan 09 conquest, Plan 02 wars). Religia podbijająca prowincje sąsiadujące zwiększa baseline ekonomii z nowym sąsiadem.
4. **War blocks drift** — spójne semantycznie z `PEACE_TENSION_DECAY_PER_TURN`. Wojna = no trade.
5. **Engine-only** — żadnych zmian w UI, AIManager, WarManager, fixture.

---

## Sekcja 3: Architektura — co zmienia Plan 22

### Modyfikacje istniejące

**`scripts/engine/DiplomacyManager.gd`:**
- 5 nowych stałych (§4.1).
- 1 nowa metoda public API: `compute_economic_affinity(rel_a, rel_b, graph) -> float` (§4.2).
- 1 prywatny helper: `_count_adjacent_province_pairs(graph, religion_a_id, religion_b_id) -> int` (§4.2).

**`scripts/engine/TurnManager.gd`:**
- Rozszerzenie `_process_diplomacy` o econ drift loop wewnątrz war guard (§5).

### Brak zmian

- `WarManager.gd`, `War.gd`, `RelationState.gd`, `Coalition.gd`, `Faction.gd`, `MissionaryMission.gd`, `GameState.gd`, `Religion.gd`.
- `AIManager.gd` (Plan 18-20) — bez zmian.
- Inne managery (`DoctrineManager`, `SchismManager`, `VictoryManager`) — bez zmian.
- UI — bez zmian.
- `ProvinceGraph.gd` — bez zmian (używamy istniejących `provinces_with_owner`, `get_neighbors`, `get_province`).
- `ReligionLoader.gd` — bez zmian.
- Wszystkie fixture pliki — bez zmian.

---

## Sekcja 4: DiplomacyManager — nowe stałe i metoda

### 4.1 Stałe Plan 22

Konwencja header'a dopasowana do istniejącego pattern w `DiplomacyManager.gd`:

```gdscript
# --- Stałe economic bootstrap (Plan 22) ---
const ECON_AFFINITY_STRONG_BORDER := 30.0      # 3+ par sąsiednich prowincji
const ECON_AFFINITY_LIMITED_CONTACT := 15.0    # 1-2 pary
const ECON_AFFINITY_NO_CONTACT := 5.0          # 0 par (symboliczny baseline)
const ECON_AFFINITY_DRIFT_PER_TURN := 0.5
const ECON_STRONG_BORDER_PAIRS_THRESHOLD := 3  # próg par dla "strong border"
```

**Wartości — uzasadnienie:**

- `ECON_AFFINITY_STRONG_BORDER = 30` — wystarczająco wysoko by suzerainty (+20) dało 50, ale wciąż poniżej alliance threshold (60). Pozostawia sojuszowi znaczącą inwestycję.
- `ECON_AFFINITY_LIMITED_CONTACT = 15` — pół drogi między no-contact a strong-border. Reflektuje "okazjonalny handel przygraniczny".
- `ECON_AFFINITY_NO_CONTACT = 5` — symboliczny, spójny z `AFFINITY_CROSS_FAMILY` (Plan 21). Religia bez sąsiada w geographic sensie ma minimalny baseline ekonomii.
- `ECON_AFFINITY_DRIFT_PER_TURN = 0.5` — identyczny tempo z Plan 21 trust drift. Same temporal rhythm dyplomacji.
- `ECON_STRONG_BORDER_PAIRS_THRESHOLD = 3` — empiryczny próg dla "to nie przypadek". Z 26 prowincjami na mapie, 3+ sąsiadów oznacza znaczący kontakt.

**Tier breakpoints — uzasadnienie 3-tier:**

3-tier (3+ / 1-2 / 0) jest spójny semantycznie z Plan 21 (same / related / cross). Można rozważyć ciągły model (`affinity = min(30, pairs * 10)`), ale tier system:
- Ma wyraźne plateau (decyzja designowa: 3 sąsiadów to "border", nie liniowe skalowanie).
- Jest łatwiejszy do balansowania (3 wartości, nie krzywa).
- Reflektuje historyczny próg: przygodne kontakty (1-2) vs. realna granica handlowa (3+).

### 4.2 `compute_economic_affinity`

```gdscript
func compute_economic_affinity(rel_a: Religion, rel_b: Religion, graph: ProvinceGraph) -> float:
    # Plan 22 §4.2: returns baseline economic_cooperation for a pair based on
    # adjacent provinces in the graph.
    if rel_a == null or rel_b == null or graph == null:
        return ECON_AFFINITY_NO_CONTACT
    if rel_a.id == rel_b.id:
        return ECON_AFFINITY_NO_CONTACT  # self-pair defensive (nie zachodzi w state.relations)
    var pairs := _count_adjacent_province_pairs(graph, rel_a.id, rel_b.id)
    if pairs >= ECON_STRONG_BORDER_PAIRS_THRESHOLD:
        return ECON_AFFINITY_STRONG_BORDER
    if pairs >= 1:
        return ECON_AFFINITY_LIMITED_CONTACT
    return ECON_AFFINITY_NO_CONTACT


func _count_adjacent_province_pairs(graph: ProvinceGraph, religion_a_id: String, religion_b_id: String) -> int:
    var count := 0
    for p: Province in graph.provinces_with_owner(religion_a_id):
        for neighbor_id: String in graph.get_neighbors(p.id):
            var n: Province = graph.get_province(neighbor_id)
            if n != null and n.owner == religion_b_id:
                count += 1
    return count
```

**Edge cases:**
- Null religia / null graph → `ECON_AFFINITY_NO_CONTACT` (defensive).
- Self-pair (rel_a.id == rel_b.id) → `ECON_AFFINITY_NO_CONTACT` (defensive; `state.relations` w produkcji nigdy nie zawiera self-pairs).
- Religia bez prowincji (zdekapitalizowana — Plan 12 defeat) → `provinces_with_owner` zwraca `[]` → 0 par → `ECON_AFFINITY_NO_CONTACT`. Spójne semantycznie: religia bez terytorium nie prowadzi handlu.
- Symetryczność: `compute_economic_affinity(a, b, graph) == compute_economic_affinity(b, a, graph)` — bo `are_neighbors` jest symmetric, a pętla nad provA × neighbors-of-provA jest sumetryczna względem zamiany A i B.

**Self-pair divergence vs Plan 21:** Plan 21 `compute_affinity` zwraca `AFFINITY_SAME_FAMILY` (35) dla self-pair (defensive — udokumentowane w `DiplomacyManager.gd:217`). Plan 22 wybiera `ECON_AFFINITY_NO_CONTACT` (5) — religia "nie handluje sama ze sobą". Oba defensive (nie zachodzi w `state.relations` produkcji), ale divergence jest celowy: trust to dziedziczenie doktrynalne (sama-religia = max bliskość), econ to przepływ (sama-religia = brak partnerów handlowych). Test `test_compute_econ_affinity_self_pair` dokumentuje to zachowanie.

**Public vs private helper:** `_count_adjacent_province_pairs` jest prywatny (prefix `_`) — public API to `compute_economic_affinity`. Helper rozważałem inline'owany w metodzie głównej, ale wydzielenie ułatwia osobny test count'u (bez konwersji do tier).

**Performance:** dla każdej pary religii iteruje `provinces_with_owner(a) × neighbors(p)`. Przy 26 prowincjach i ~5 sąsiadach średnio = ~130 sprawdzeń per pair. Z 66 parami religii = ~8580 ops/turn. Pomijalne.

**Instance vs static:** instance method (spójność z `compute_affinity` z Plan 21).

---

## Sekcja 5: TurnManager integration

### 5.1 Drift w `_process_diplomacy` (po Plan 21)

Stan obecny `_process_diplomacy` (po Plan 21):

```gdscript
func _process_diplomacy(state: Node) -> void:
    var dm := DiplomacyManager.new()
    for rel: RelationState in state.relations:
        if not _pair_in_active_war(state, rel.religion_a_id, rel.religion_b_id):
            rel.military_tension = clampf(rel.military_tension - DiplomacyManager.PEACE_TENSION_DECAY_PER_TURN, 0.0, 100.0)
        # Plan 21: asymetryczny drift trust → affinity (tylko UP)
        var rel_a: Religion = state.get_religion(rel.religion_a_id)
        var rel_b: Religion = state.get_religion(rel.religion_b_id)
        var affinity := dm.compute_affinity(rel_a, rel_b)
        if rel.theological_trust < affinity:
            rel.theological_trust = minf(affinity, rel.theological_trust + DiplomacyManager.TRUST_AFFINITY_DRIFT_PER_TURN)
    dm.evaluate_coalitions(state)
    ...
```

Plan 22 dodaje econ drift **wewnątrz** war guard:

```gdscript
func _process_diplomacy(state: Node) -> void:
    var dm := DiplomacyManager.new()
    for rel: RelationState in state.relations:
        var rel_a: Religion = state.get_religion(rel.religion_a_id)
        var rel_b: Religion = state.get_religion(rel.religion_b_id)
        if not _pair_in_active_war(state, rel.religion_a_id, rel.religion_b_id):
            rel.military_tension = clampf(rel.military_tension - DiplomacyManager.PEACE_TENSION_DECAY_PER_TURN, 0.0, 100.0)
            # Plan 22: drift econ → affinity (tylko UP, blokowany podczas wojny)
            var econ_affinity := dm.compute_economic_affinity(rel_a, rel_b, state.province_graph)
            if rel.economic_cooperation < econ_affinity:
                rel.economic_cooperation = minf(econ_affinity, rel.economic_cooperation + DiplomacyManager.ECON_AFFINITY_DRIFT_PER_TURN)
        # Plan 21: trust drift działa również podczas wojny (poza war guard)
        var affinity := dm.compute_affinity(rel_a, rel_b)
        if rel.theological_trust < affinity:
            rel.theological_trust = minf(affinity, rel.theological_trust + DiplomacyManager.TRUST_AFFINITY_DRIFT_PER_TURN)
    dm.evaluate_coalitions(state)
    ...
```

**Decyzje:**

- **Econ drift WEWNĄTRZ war guard** — econ przestaje rosnąć podczas wojny, ale nie spada. Spójne z `military_tension` decay (też w war guard).
- **Trust drift POZA war guard** — bez zmiany od Plan 21. Trust to doctrinal baseline, niezależny od wojny.
- **`rel_a` / `rel_b` lookup raz przed war guard** — re-używany przez oba bloki drift (econ wewnątrz, trust poza). DRY.
- **`minf` cap is load-bearing** — analogicznie do Plan 21, blokuje overshoot gdy `affinity - econ < drift_rate`.
- **`state.province_graph` reference** — `GameState` posiada to pole (Plan 09+). Brak null check tutaj (test isolation może mockować poprzez `state.province_graph = null`, ale `compute_economic_affinity` ma null guard).

### 5.2 Brak nowego etapu pipeline

Drift econ jest CZĘŚCIĄ `_process_diplomacy`, nie nowym etapem (analogicznie do Plan 21).

Pipeline order pozostaje:
```
_process_active_wars(state)
_npc_attack_wars(state)         # Plan 19
_npc_offer_peace(state)         # Plan 20
_npc_declare_wars(state)        # Plan 20
_process_missionaries(state)
_process_diplomacy(state)       # Plan 21 trust drift + Plan 22 econ drift
_process_resources(state)
...
```

**Order rationale — econ vs wars:**

Plan 20 `_npc_declare_wars` może wystawić wojnę w tej samej turze. Plan 22 econ drift uruchamia się DOPIERO PO declare. Skutek: jeśli NPC zadeklarował wojnę, war guard FALSY → econ drift NIE aplikowany. Spójne z intencją (wojna blokuje drift od momentu deklaracji).

**Edge case — declare war + offer peace w tej samej turze:** Plan 20 dispatcher uruchamia `_npc_declare_wars` przed `_npc_offer_peace`. Jeśli para skończy wojnę w turze T (offer_peace), to w turze T+1 war guard jest TRUE, drift aplikowany. To poprawne — pokój przywraca drift od następnej tury.

---

## Sekcja 6: Test plan

### Engine — DiplomacyManager (~7 testów)

**`tests/engine/test_diplomacy_manager.gd`** (rozszerzenie):

`compute_economic_affinity`:
- `test_compute_econ_affinity_strong_border` — 3+ par sąsiadujących prowincji → 30.
- `test_compute_econ_affinity_limited_contact` — 1 para sąsiadująca → 15.
- `test_compute_econ_affinity_limited_contact_two_pairs` — 2 pary → 15 (boundary).
- `test_compute_econ_affinity_no_contact` — 0 par sąsiadujących → 5.
- `test_compute_econ_affinity_null_graph` — graph == null → 5 (defensive).
- `test_compute_econ_affinity_self_pair` — `compute_economic_affinity(islam, islam, graph)` → 5 (defensive).
- `test_compute_econ_affinity_symmetric` — `compute(a, b) == compute(b, a)` dla 3 tierów.
- `test_count_adjacent_pairs_helper` — `_count_adjacent_province_pairs` test izolacyjny **bezpośredni** (GDScript zezwala na wywołanie metod prefiksowanych `_` z testów; konwencja repo to akceptuje). Test waliduje counts dla 0/1/2/3+ par bez konwersji do tier — komplementarny do `compute_economic_affinity` testów.

### Engine — TurnManager (~6 testów)

**`tests/engine/test_turn_manager.gd`** (rozszerzenie):

`_process_diplomacy` econ drift:
- `test_econ_drifts_up_to_baseline_strong_border` — start econ=0, 3+ sąsiadów, po 60 turach → 30.0 (capped).
- `test_econ_drift_caps_at_baseline_no_overshoot` — start econ=29.7, drift +0.5 → minf(30, 30.2) = 30.0.
- `test_econ_drift_lands_exactly_on_baseline` — start econ=29.5, drift +0.5 → 30.0 exact.
- `test_no_econ_drift_when_above_baseline` — start econ=50 (above 30), po process_turn → 50 (no change).
- `test_econ_drift_blocked_during_war` — para w `active_wars`, econ=0, po process_turn → 0 (no drift).
- `test_econ_drift_resumes_after_peace` — para w war turę T → econ=0; peace turę T+1 → econ rośnie do baseline.

### Engine — Integration (~2 testy)

- `test_suzerainty_plus_drift_unlocks_partial_economy` — start econ=0, strong border, drift 60 turn → 30; `recognize_suzerainty` → 50 (test verifies suzerainty add'uje do baseline, nie resetuje).
- `test_econ_drift_with_trust_drift_independent` — para z `religious_family` mismatch (cross trust=5) ale strong border geographic (econ=30). Drift'ują oba pola w `_process_diplomacy` niezależnie. Test asercjuje że oba osiągną swoje baselines.

### Łącznie

~16 testów (8 compute_economic_affinity + 6 drift + 2 integration). Po Plan 22 oczekiwane **~825 testów** (809 po Plan 21 + ~16 nowych).

---

## Sekcja 7: Acceptance criteria

Plan 22 jest gotowy do merge gdy:

1. ✅ 5 stałych Plan 22 w DiplomacyManager (`ECON_AFFINITY_STRONG_BORDER`, `ECON_AFFINITY_LIMITED_CONTACT`, `ECON_AFFINITY_NO_CONTACT`, `ECON_AFFINITY_DRIFT_PER_TURN`, `ECON_STRONG_BORDER_PAIRS_THRESHOLD`).
2. ✅ `compute_economic_affinity(rel_a, rel_b, graph) -> float` zwraca 30/15/5/5 dla strong/limited/no-contact/null.
3. ✅ `_count_adjacent_province_pairs` helper iteruje pary owned-by-A × neighbors poprawnie.
4. ✅ `_process_diplomacy` aplikuje econ drift asymetrycznie (tylko UP do baseline).
5. ✅ Econ drift cap zapobiega overshoot (`minf`).
6. ✅ **Econ drift BLOKOWANY podczas wojny tej pary** (różnica od trust drift Plan 21).
7. ✅ Trust drift z Plan 21 pozostaje POZA war guard (zachowuje semantykę Plan 21 — drift trust działa również podczas wojny).
8. ✅ Pre-existing testy Plan 12-21 pass (brak regresji).
9. ✅ ~16 nowych testów pass.
10. ✅ Cała suite (~825) pass.
11. ✅ CLAUDE.md wzmiankuje Plan 22.
12. ✅ Brak zmian w WarManager.gd, RelationState.gd, AIManager.gd, UI, fixture, Religion.gd, ProvinceGraph.gd, ReligionLoader.gd.

---

## Sekcja 8: Zależności i ryzyka

**Zależności:**
- `Religion.gd`, `RelationState.gd`, `DiplomacyManager.gd`, `TurnManager.gd`, `ProvinceGraph.gd`, `Province.gd` — istnieją.
- `state.province_graph: ProvinceGraph` — istnieje (Plan 09+, `GameState.gd`).
- `state.relations: Array[RelationState]` — istnieje.
- `state.active_wars: Array[War]` + `_pair_in_active_war(state, a, b)` — istnieje (Plan 20).
- Plan 21 drift loop w `_process_diplomacy` — istnieje, Plan 22 dodaje siostrzane loop.

**Ryzyka:**

- **R1: Pre-existing testy z `economic_cooperation` assertion.** Plan 22 drift modyfikuje econ per turn. Testy asercjujące `rel.economic_cooperation == X` po `process_turn` mogą pęknąć jeśli:
  - Test ma province graph z provinces of religion A neighboring religion B.
  - Test wykonuje multi-turn pętlę z asercją econ.

  **Mitigation precision** (analogiczne do Plan 21 R1):
  - **Opcja A — explicit reset:** `rel.economic_cooperation = expected_value` po każdym `process_turn`.
  - **Opcja B — empty graph / no shared owners:** ustawić `state.province_graph = ProvinceGraph.new()` (empty) — wtedy `provinces_with_owner` zwraca `[]`, count=0, affinity=5. Drift wciąż się stosuje, kapuje na 5.
  - **Opcja C — startowy econ > affinity:** test z `econ = 50` → drift nigdy nie aplikuje (`< affinity` falsy).
  - **Opcja D — para w aktywnej wojnie:** war blocks drift, econ stabilny.

  **Default mitigation dla nowych testów Plan 22+:** Opcja C jeśli expected stabilny, Opcja D dla testów wojny, Opcja B dla isolation tests.

- **R2: Pre-flight enumerate (Task 0 mandate).** Przed pierwszym faktycznym kodem Plan 22 wymagana jest pełna lustracja wszystkich testów engine + UI grepujących `economic_cooperation` i `process_turn`. Identyfikacja testów które:
  - Tworzą `RelationState` z econ=0 i wywołują `process_turn` 2+ razy.
  - Asercjują dokładne wartości econ.
  Te testy wymagają mitigation per powyższa lista. **Niska liczba oczekiwana** — econ ma jeden source (suzerainty), więc większość testów albo testuje suzerainty (set explicit econ) albo nie woła `process_turn` w pętli.

- **R3: Graph w testach.** Wiele testów engine nie inicjuje `state.province_graph` (lub używa empty). Wtedy `provinces_with_owner` zwraca `[]` i drift osiąga max 5. Acceptable — testy nie pęknie, dopóki nie asercjują dokładnego econ. **Default mitigation dla nowych Plan 22+ testów izolacyjnych: Opcja B** (empty `state.province_graph = ProvinceGraph.new()`) — minimum boilerplate, deterministic affinity=5.

- **R4: AI considerations.** Plan 18 NPC scholar/missionary dispatch nie używa `economic_cooperation` (tylko trust + prestiż). Plan 20 NPC war decisions używają `military_tension`. Plan 22 nie wpływa na NPC behavior pasywnie. Future plans (NPC declares alliance) byłyby wrażliwe — out of scope.

- **R5: War blocks drift wymaga `_pair_in_active_war` lookup co relation.** Performance: 66 relacji × O(active_wars) = ~mała. Już istniejący lookup z Plan 21 (dla tension decay) — `rel_a`/`rel_b` cache eliminuje duplikację.

- **R6: Edge case — sąsiad zmienia właściciela w turze T.** Plan 09 conquest zmienia `province.owner` w `_process_active_wars`, które uruchamia się PRZED `_process_diplomacy`. Plan 22 affinity recompute w turze T uwzględnia conquest — econ baseline natychmiast się dopasowuje. Spójne (organiczna reakcja na zmiany terytorialne).

**Brak ryzyk struktury:**
- DiplomacyManager rozszerzenie — addytywne (1 metoda + 1 helper + 5 stałych).
- TurnManager rozszerzenie — dodaje ~4 linie wewnątrz war guard, refaktor `rel_a`/`rel_b` lookup do współdzielenia z Plan 21 drift.
- Brak zmian fixture, brak migration.
- Backward compatible — save'y bez zmian, drift działa od pierwszej tury po wczytaniu.
