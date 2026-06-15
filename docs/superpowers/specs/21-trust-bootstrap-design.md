# Plan 21 — Bootstrap zaufania teologicznego

> **Spec dla:** Plan 21 — naprawia design gap, w którym `RelationState.theological_trust` startuje od `0.0`, a wszystkie 3 mechanizmy budowy trust (sobór trust>60, misjonarze trust>30, suzerainty trust>40) są progowo blokowane od startu. Interdykt (jedyna akcja bez progu) trust ZMNIEJSZA.
>
> **W zakresie:**
> 1. Nowe pole `religious_family: String` na `Religion` (default `""`).
> 2. 4 stałe + 1 metoda w `DiplomacyManager`: `compute_affinity(rel_a, rel_b) -> float`.
> 3. Rozszerzenie `TurnManager._process_diplomacy` o **asymetryczny drift** `theological_trust` w stronę `affinity` (tylko UP, +0.5/turn).
> 4. Update fixture `data/religions_historical.json` — `religious_family` dla 12 religii.
>
> **Wyłączone z zakresu:**
> - **`economic_cooperation` bootstrap** — analogiczny problem (default 0.0, jedyne źródło = suzerainty +20), osobny plan później. Trust path do alliance używa OR, więc trust bootstrap wystarcza.
> - **Symetryczny drift** (trust > affinity → decay back) — odrzucone, akcje gracza muszą być trwałe.
> - **AI considerations** — Plan 21 nie modyfikuje `AIManager`. Bootstrap wpływa na Plan 18 missionaries pośrednio (po ~70 turach same-family pairs przekroczą próg >30 organicznie).
> - **UI feedback** — brak event logu dla drift. Plan 21 jest engine-only.
> - **Migration save'ów** — istniejące save'y dostaną default `religious_family = ""` na religiach z fixture loaded fresh, co da affinity=5 dla wszystkiego. Bootstrap nadal działa, ale wolniej.

---

## Sekcja 1: Kontekst i motywacja

**Stan przed Plan 21:**

`RelationState` ma 3 pola "diplomacy values":
- `theological_trust: float = 0.0` (0-100)
- `economic_cooperation: float = 0.0` (0-100)
- `military_tension: float = 0.0` (0-100)

Mechanizmy zmiany `theological_trust` (przez `DiplomacyManager`):

| Akcja | Próg | Δtrust |
|-------|------|--------|
| `call_council` (sobór ekumeniczny) | trust **> 60** | **+15** |
| `send_missionaries` (misjonarze) | trust **> 30** | **+10** |
| `recognize_suzerainty` (suzerainty) | trust **> 40** | (relacja) |
| `proclaim_interdict` (interdykt) | brak | **−25** |
| Natural per-turn growth | — | **brak** |
| Startowy bonus (fixture) | — | **brak** |

**Problem rozruchu:** od domyślnego `trust = 0.0`:
- Sobór zablokowany (wymaga >60).
- Misjonarze zablokowani (wymaga >30).
- Suzerainty zablokowany (wymaga >40).
- Tylko interdykt działa — ale **obniża trust**.

→ **Bez mechanizmu bootstrapu, theological_trust system jest praktycznie martwy.** Gracz nie ma sposobu na zbudowanie zaufania, więc dyplomacja teologiczna (sobór + misjonarze + suzerainty + alliance) jest faktycznie niedostępna.

**Plan 20 vidget pośredni:** NPC declarations dependent na `military_tension >= 70`, niezależnie od trust. Ale Plan 20 użytkownik (user) obserwuje, że "nic się nie dzieje" — bo dyplomacja teologiczna (która mogłaby budować vsions militarne) jest zablokowana.

**Po Plan 21:**

Każda para religii ma per-pair `theological_affinity` (wyliczany z `religious_family`). `theological_trust` driftuje pasywnie w stronę affinity z rate +0.5/turn (asymetrycznie, tylko UP). Akcje gracza (sobór, misjonarze) pozostają trwałymi gainami ponad affinity.

Po ~70 turach pasywnego pokoju:
- Same-family pairs (5 abrahamic + 2 iranian + 2 dharmic + 3 pagan = 12 same-family pairs spośród 66) osiągają trust=35 → misjonarze (>30) odblokowane organicznie.
- Related family pairs (po Iranian bridge) osiągają trust=20 — bootstrap częściowy, player nudge wymagany.
- Cross-family (np. islam ↔ hinduism) osiągają trust=5 — wyłącznie player elevation.

**MVP rationale:** Plan 21 to small subsystem (1 nowe pole + 1 nowa metoda + rozszerzenie 1 etapu pipeline). Naprawia konkretny design gap zidentyfikowany przez użytkownika po Plan 20. Nie wprowadza nowych mechanik gry — tylko aktywuje istniejące progi.

---

## Sekcja 2: Cele projektowe

1. **Aktywować istniejące mechanizmy trust** (sobór, misjonarze, suzerainty) — bez modyfikacji ich logiki.
2. **Asymetryczny drift do per-pair baseline** — akcje gracza powyżej baseline są trwałe.
3. **Family-based affinity** — skaluje się automatycznie z dodawanymi religiami (Plans 14-17 dodały 4 nowe religie, mogą być kolejne).
4. **3-tier system** (same/related/cross) — narratywnie bogatsze niż 2-tier, ale prostsze niż per-pair matrix (66 entries).
5. **Iranian bridge model** — zoroastrianism/manichaeism jako historyczne ogniwo Persia ↔ Mediterranean ↔ India.
6. **Engine-only** — żadnych zmian w UI, AIManager, WarManager.

---

## Sekcja 3: Architektura — co zmienia Plan 21

### Modyfikacje istniejące

**`scripts/engine/Religion.gd`:**
- Nowe pole `@export var religious_family: String = ""`.

**`scripts/engine/DiplomacyManager.gd`:**
- 4 nowe stałe (§4.1).
- 1 nowa metoda public API: `compute_affinity(rel_a, rel_b) -> float` (§4.2).

**`scripts/engine/TurnManager.gd`:**
- Rozszerzenie `_process_diplomacy` o trust drift loop (§5).

**`data/religions_historical.json`:**
- `religious_family` per religia (12 religii, §6.1).

**`scripts/engine/ReligionLoader.gd`:**
- Parse `religious_family` z JSON do `Religion.religious_family`.

### Brak zmian

- `WarManager.gd`, `War.gd`, `RelationState.gd`, `Coalition.gd`, `Faction.gd`, `MissionaryMission.gd`, `GameState.gd`.
- `AIManager.gd` (Plan 18-20) — bez zmian.
- Inne managery (`DoctrineManager`, `SchismManager`, `VictoryManager`) — bez zmian.
- UI — bez zmian.
- Inne fixture pliki (`data/provinces_*.json`).

---

## Sekcja 4: DiplomacyManager — nowe stałe i metoda

### 4.1 Stałe Plan 21

```gdscript
# === Plan 21: trust bootstrap ===
const AFFINITY_SAME_FAMILY := 35.0
const AFFINITY_RELATED_FAMILY := 20.0
const AFFINITY_CROSS_FAMILY := 5.0
const TRUST_AFFINITY_DRIFT_PER_TURN := 0.5
const RELATED_FAMILY_PAIRS := [
	["abrahamic", "iranian"],    # monoteistyczny ferment (Sassanid ↔ Bizancjum)
	["iranian", "dharmic"],      # Indo-Iranian roots + Manichaeism syncretism
	["iranian", "pagan"],        # Indo-European common roots (Avesta ↔ Rig Veda)
]
```

**Wartości — uzasadnienie:**

- `AFFINITY_SAME_FAMILY = 35` — powyżej progu misjonarzy (>30). Po pełnym bootstrap same-family unlocks misjonarzy organicznie.
- `AFFINITY_RELATED_FAMILY = 20` — poniżej progu misjonarzy. Player musi nudge'ować (interdykt nie pomoże — obniża trust).
- `AFFINITY_CROSS_FAMILY = 5` — symboliczne. Brak bootstrap.
- `TRUST_AFFINITY_DRIFT_PER_TURN = 0.5` — ~70 turn do osiągnięcia same-family baseline. Spójne z `PEACE_TENSION_DECAY_PER_TURN = 1.0` (tempo dyplomatycznej zmiany).

**Iranian bridge model:**

Manichaeizm (zoroastrianism heretical descendant) literally syncretyzowal Christian, Buddhist i Zoroastrian elementy. Sassanid Empire był głównym contact-zone'em między Bizancjum (abrahamic), India (dharmic) i Indo-European pagan substrate.

Cross-family (baseline 5):
- abrahamic ↔ dharmic — brak historycznego kontaktu w 7. wieku.
- abrahamic ↔ pagan — hostility narrative (Christian/Muslim conquests).
- dharmic ↔ pagan — brak kontaktu.

### 4.2 `compute_affinity`

```gdscript
func compute_affinity(rel_a: Religion, rel_b: Religion) -> float:
	# Plan 21 §4.2: returns baseline trust affinity for a pair.
	if rel_a == null or rel_b == null:
		return AFFINITY_CROSS_FAMILY
	if rel_a.religious_family == "" or rel_b.religious_family == "":
		return AFFINITY_CROSS_FAMILY
	if rel_a.religious_family == rel_b.religious_family:
		return AFFINITY_SAME_FAMILY
	for pair: Array in RELATED_FAMILY_PAIRS:
		if (rel_a.religious_family in pair) and (rel_b.religious_family in pair):
			return AFFINITY_RELATED_FAMILY
	return AFFINITY_CROSS_FAMILY
```

**Edge cases:**
- Null religia → cross (defensive).
- Brak `religious_family` (legacy save) → cross (defensive default).
- Self-pair (religia.id == religia.id) — funkcja nie weryfikuje, ale `_process_diplomacy` iteruje `state.relations`, które nigdy nie zawierają self-pairs.
- Symetryczność: `compute_affinity(a, b) == compute_affinity(b, a)` — sprawdzanie `in pair` jest symmetric.

---

## Sekcja 5: TurnManager integration

### 5.1 Drift w `_process_diplomacy`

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
	dm.auto_join_allies_to_coalitions(state)
	dm.auto_join_vassals_to_coalitions(state)
	dm.dissolve_coalitions(state)
```

**Decyzje:**

- **Drift uruchamiany niezależnie od `_pair_in_active_war`** — wojna nie zatrzymuje drift'u zaufania, tylko tension decay. Wojny wewnątrz tej samej rodziny religijnej (np. krucjata WC vs EC) nadal "leczą się" pasywnie po peace, jeśli trust spadł przez interdict-spam pre-war.
- **`minf` zapobiega overshoot** — jeśli `trust = 34.7` i `drift = 0.5`, `trust + drift = 35.2` ale `minf(35.0, 35.2) = 35.0`. Asymetryczny cap.
- **`if rel.theological_trust < affinity` guard** — gdy trust >= affinity, brak modyfikacji. Akcje gracza powyżej affinity są trwałe.

### 5.2 Brak nowego etapu pipeline

Drift jest CZĘŚCIĄ `_process_diplomacy`, nie nowym etapem. To minimalna zmiana architekturalna — `_process_diplomacy` już iteruje `state.relations`, więc dodajemy tylko drift logic w tej samej pętli.

Pipeline order pozostaje:
```
_process_active_wars(state)
_npc_attack_wars(state)         # Plan 19
_npc_offer_peace(state)         # Plan 20
_npc_declare_wars(state)        # Plan 20
_process_missionaries(state)
_process_diplomacy(state)       # Plan 21: trust drift dodany tutaj
_process_resources(state)
...
```

---

## Sekcja 6: Fixture changes

### 6.1 `data/religions_historical.json`

Dodać pole `religious_family` per religia (12 religii):

| Religia | `religious_family` |
|---------|---------------------|
| islam | abrahamic |
| western_christianity | abrahamic |
| eastern_christianity | abrahamic |
| judaism | abrahamic |
| coptic_christianity | abrahamic |
| zoroastrianism | iranian |
| manichaeism | iranian |
| hinduism | dharmic |
| buddhism | dharmic |
| arabian_paganism | pagan |
| germanic_paganism | pagan |
| slavic_paganism | pagan |

### 6.2 `ReligionLoader.gd`

Dodać parse `religious_family` z JSON do `Religion.religious_family`:
```gdscript
religion.religious_family = data.get("religious_family", "")
```

**Backward compatible:** jeśli pole nie istnieje w JSON, default `""`. `compute_affinity` zwraca wtedy `AFFINITY_CROSS_FAMILY`.

---

## Sekcja 7: Test plan

### Engine — DiplomacyManager (~5 testów)

**`tests/engine/test_diplomacy_manager.gd`** (rozszerzenie):

`compute_affinity`:
- `test_compute_affinity_same_family` — islam + western_christianity (oba abrahamic) → 35.
- `test_compute_affinity_related_family` — islam + zoroastrianism (abrahamic + iranian) → 20.
- `test_compute_affinity_cross_family` — islam + hinduism (abrahamic + dharmic) → 5.
- `test_compute_affinity_no_family_default_cross` — religia bez `religious_family` → 5.
- `test_compute_affinity_symmetric` — `compute_affinity(a, b) == compute_affinity(b, a)` dla wszystkich 3 tierów.

### Engine — TurnManager (~5 testów)

**`tests/engine/test_turn_manager.gd`** (rozszerzenie):

`_process_diplomacy` drift:
- `test_trust_drifts_up_to_baseline_same_family` — start trust=0, po 1 turze → 0.5 (drift), po 70 turach → 35.0 (capped).
- `test_trust_drift_caps_at_baseline` — start trust=34.7, drift +0.5 → minf(35.0, 35.2) = 35.0.
- `test_no_drift_when_trust_above_baseline` — start trust=50 (above 35), po process_turn → 50 (no change).
- `test_no_drift_when_trust_equals_baseline` — start trust=35, po process_turn → 35.
- `test_drift_continues_during_war` — para w `active_wars`, drift wciąż aplikowany (tylko tension blocked).

### Engine — Integration (~2 testy)

- `test_interdict_recovers_via_drift` — interdykt drops trust −25 → drift recovers w czasie do baseline.
- `test_bootstrap_unlocks_missionaries_for_same_family` — start trust=0 (same-family), proces 70 turn, then `send_missionaries` succeeds (trust > 30).

### Łącznie

~12 testów. Po Plan 21 oczekiwane **~805 testów** (793 z Plan 20 + 12 nowych).

---

## Sekcja 8: Acceptance criteria

Plan 21 jest gotowy do merge gdy:

1. ✅ `Religion.religious_family` field istnieje (default `""`).
2. ✅ 4 stałe Plan 21 w DiplomacyManager (`AFFINITY_SAME_FAMILY`, `AFFINITY_RELATED_FAMILY`, `AFFINITY_CROSS_FAMILY`, `TRUST_AFFINITY_DRIFT_PER_TURN`).
3. ✅ `RELATED_FAMILY_PAIRS` const z 3 parami Iranian-bridge model.
4. ✅ `compute_affinity(rel_a, rel_b)` zwraca 35/20/5/5 dla same/related/cross/null.
5. ✅ `_process_diplomacy` aplikuje drift asymetrycznie (tylko UP do baseline).
6. ✅ Drift cap zapobiega overshoot (`minf`).
7. ✅ Drift działa również podczas wojen (tylko tension blocked, nie trust).
8. ✅ Fixture: 12 religii ma `religious_family` w `data/religions_historical.json`.
9. ✅ `ReligionLoader` parse `religious_family` z JSON.
10. ✅ Pre-existing testy Plan 12-20 pass (brak regresji — drift dodaje wartość, nie zmienia istniejących mechanizmów).
11. ✅ ~12 nowych testów pass.
12. ✅ Cała suite (~805) pass.
13. ✅ CLAUDE.md wzmiankuje Plan 21.
14. ✅ Brak zmian w WarManager.gd, RelationState.gd, AIManager.gd, UI, inne fixture.

---

## Sekcja 9: Zależności i ryzyka

**Zależności:**
- `Religion.gd`, `RelationState.gd`, `DiplomacyManager.gd`, `TurnManager.gd`, `ReligionLoader.gd` — istnieją.
- `state.relations: Array[RelationState]` — istnieje (Plan 03+).
- `data/religions_historical.json` — 12 religii.
- `Religion.get_axis`, `Religion.add_prestige` itd. — bez zmian, używamy istniejących getters.

**Ryzyka:**

- **R1: Pre-existing testy z `theological_trust` assertion.** Plan 21 drift modyfikuje trust per turn. Testy asercjujące `rel.theological_trust == X` po `process_turn` mogą pęknąć jeśli:
  - Para w teście ma `religious_family` mismatch z assertion.
  - Test wykonuje multi-turn pętle z asercją trust.

  **Mitigation:** Task 0 pre-flight — wide grep `theological_trust` w testach. Najczęstsze mitigation: explicit reset trust po `process_turn` (`rel.theological_trust = expected_value`) lub pinowanie `religious_family = ""` na test religii (→ cross affinity=5, drift słaby).

- **R2: Bootstrap zmienia AI flow.** Plan 18 missionaries dispatch (NPC) wymaga `trust > 30`. Po ~70 turach same-family pairs spełnia ten warunek pasywnie → NPC zaczynają wymieniać misjonarzy spontanicznie. To może zmienić balans Plan 18 testów (jeśli oczekują "brak misji"). **Mitigation:** Plan 18 testy używają `prestige=0` lub `prestige<50` dla isolation — drift nie ma tu wpływu (Plan 18 prestige gate wcześniej).

- **R3: Drift podczas wojny — design intent czy bug?** Spec mówi drift działa również w war. Argument: trust to długoterminowa relacja teologiczna, wojna to konflikt polityczny, nie zmienia faktu że WC i EC mają wspólne pochodzenie. Test `test_drift_continues_during_war` enforces. **Acceptable.**

- **R4: Fixture migration dla starych save'ów.** Save'y zapisane przed Plan 21 nie mają `religious_family` na Religion. Po wczytaniu i fresh fixture parse → default `""` → cross affinity. Bootstrap nadal działa, ale wszystkie pary są "cross" (baseline 5). **Acceptable** — gracze starszych save'ów dostają wolniejszy bootstrap, ale system nie pęka.

- **R5: 3-tier model bardziej opiniowany niż 2-tier.** `RELATED_FAMILY_PAIRS = [[abrahamic, iranian], [iranian, dharmic], [iranian, pagan]]` reflektuje konkretną interpretację historyczną (Iranian bridge). Inni mogą wybrać inne pairs (np. dodać `[pagan, dharmic]` polytheistic kinship). **Acceptable** — easy to tune (jedna stała const, brak data migration).

**Brak ryzyk struktury:**
- DiplomacyManager rozszerzenie — addytywne (1 metoda + 4 stałe).
- TurnManager rozszerzenie — dodaje 4 linie w istniejącej pętli.
- Religion field — addytywne (default `""`, backward compatible).
- Fixture update — addytywne (nowe pole, parser ma `.get(..., default)`).
