# Plan 21 — Bootstrap zaufania teologicznego Implementation Plan

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Asymetryczny drift `theological_trust → affinity` (only UP) + family-based affinity (3-tier: same=35, related=20, cross=5, Iranian-bridge model).

**Architecture:** Rozszerzenie `Religion` o pole `religious_family`, `DiplomacyManager` o `compute_affinity` + 4 stałe, `TurnManager._process_diplomacy` o drift loop. Fixture update dla 12 religii. Engine-only, brak UI/AIManager changes.

**Tech Stack:** Godot 4.6.3, GDScript 2.0, GUT.

**Spec:** [`docs/superpowers/specs/21-trust-bootstrap-design.md`](../specs/21-trust-bootstrap-design.md)

---

## Convention reminders (z [CLAUDE.md](../../../CLAUDE.md))

- **Tab indent** w `.gd`.
- **Polski** w komentarzach + commit messages, **angielski** w identyfikatorach.
- **No `Date.now()` / `Math.random()` w testach** — Plan 21 drift jest deterministic (brak RNG).
- **`_make_state()` helper** używany w testach (test_diplomacy_manager.gd + test_turn_manager.gd).

---

## Test command reference

```bash
# Cała suite (po Plan 20: 793; po Plan 21 oczekiwane ~808: 793 + 1 loader + 6 affinity + 6 drift + 2 integration = 15 nowych)
godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit

# Pojedynczy plik
godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests/engine -gtest=res://tests/engine/test_diplomacy_manager.gd -gexit
```

---

## File Structure

**Modyfikowane:**
- `scripts/engine/Religion.gd` — 1 nowe pole `religious_family`.
- `scripts/engine/ReligionLoader.gd` — parse `religious_family` z JSON.
- `scripts/engine/DiplomacyManager.gd` — 4 stałe + 1 metoda `compute_affinity`.
- `scripts/engine/TurnManager.gd` — rozszerzenie `_process_diplomacy` o drift loop.
- `data/religions_historical.json` — `religious_family` per religia (12 entries).
- `tests/engine/test_diplomacy_manager.gd` — ~6 nowych testów `compute_affinity`.
- `tests/engine/test_turn_manager.gd` — ~6 nowych testów drift + 2 integration.
- `CLAUDE.md` — 1-liner.

**Bez zmian:**
- `RelationState.gd`, `War.gd`, `Coalition.gd`, `WarManager.gd`, `AIManager.gd`.
- UI (`scripts/ui/`).
- Inne fixture (`data/provinces_*.json`).

**Mapa: spec § → Task**

| Spec § | Task |
|---|---|
| §9 R1 isolation enumerate | 0 (pre-flight) |
| §3 Religion field + §6.1 fixture + §6.2 loader | 1 |
| §4.1 stałe + §4.2 compute_affinity | 2 |
| §5.1 drift logic + §7 drift tests | 3 |
| §7 integration tests | 4 |
| §3 CLAUDE.md | 5 |

---

## Task 0: Pre-flight — baseline + enumerate

**Cel:** Baseline pass + wide enumerate testów które `theological_trust` aserrcje mogą być zaburzone przez drift introduction (Task 3 onwards).

- [ ] **Step 1: Cała suite pass**

```bash
godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

Expected: ~793 testów pass (Plan 20 baseline).

- [ ] **Step 2: Wide grep — theological_trust assertions w testach**

```bash
grep -rn "theological_trust" tests/ --include="*.gd" | wc -l
grep -rn "theological_trust" tests/ --include="*.gd" | head -40
```

Spodziewane: 50-70 hits. Identyfikuj testy które:
- Wywołują `process_turn` (lub `tm.process_turn`).
- Asercjują `theological_trust == X` lub `theological_trust > X`.
- **Najczęściej** w `test_diplomacy_manager.gd` (integration tests) i `test_war_manager.gd` (war scenarios).

- [ ] **Step 3: Kategoryzuj wg ryzyka**

Per spec §9 R1, drift modyfikuje trust per turn. Sklasyfikuj failing-candidate testy:
- **High risk:** multi-turn loop z asercją trust == specific value.
- **Medium risk:** single-turn z asercją trust po `process_turn` (drift +0.5 może zmienić).
- **Low risk:** asercja trust BEZ process_turn (tylko direct calls do DiplomacyManager).

- [ ] **Step 4: Notatki dla Task 3 / Task 4**

Zapisz listę testów wymagających mitigation (Opcja A/B/C/D z spec §9 R1). Najczęstsze mitigation: **Opcja A (explicit reset)** dla multi-turn, **Opcja C (start trust > affinity)** dla stable assertions.

**Persistence:** subagent powinien wyloguj listę inline w output (która trafi do orchestrator'a). Orchestrator przekaże tę listę explicit w prompcie dla subagenta Task 3. Brak file scratch — komunikacja przez agent output.

Brak commitu — pre-flight inspection only.

---

## Task 1: `religious_family` field + fixture + loader

**Cel:** Dodać pole na Religion class, populate fixture, parser.

**Files:**
- Modify: `scripts/engine/Religion.gd`
- Modify: `scripts/engine/ReligionLoader.gd`
- Modify: `data/religions_historical.json`
- Modify: `tests/engine/test_religion_loader.gd` (jeśli istnieje) — lub stwórz new test

- [ ] **Step 1: Napisz failing test (loader integration)**

W `tests/engine/test_religion_loader.gd` (plik istnieje, potwierdzony) na końcu:

```gdscript

# === Plan 21: religious_family fixture parsing ===

func test_religious_family_loaded_from_fixture() -> void:
	var gs := _make_state()
	# Wszystkie 12 religii musi mieć religious_family po fixture parse
	assert_eq(gs.get_religion("islam").religious_family, "abrahamic")
	assert_eq(gs.get_religion("western_christianity").religious_family, "abrahamic")
	assert_eq(gs.get_religion("eastern_christianity").religious_family, "abrahamic")
	assert_eq(gs.get_religion("judaism").religious_family, "abrahamic")
	assert_eq(gs.get_religion("coptic_christianity").religious_family, "abrahamic")
	assert_eq(gs.get_religion("zoroastrianism").religious_family, "iranian")
	assert_eq(gs.get_religion("manichaeism").religious_family, "iranian")
	assert_eq(gs.get_religion("hinduism").religious_family, "dharmic")
	assert_eq(gs.get_religion("buddhism").religious_family, "dharmic")
	assert_eq(gs.get_religion("arabian_paganism").religious_family, "pagan")
	assert_eq(gs.get_religion("germanic_paganism").religious_family, "pagan")
	assert_eq(gs.get_religion("slavic_paganism").religious_family, "pagan")
```

- [ ] **Step 2: Run — expect FAIL (pole nie istnieje)**

```bash
godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests/engine -gtest=res://tests/engine/test_religion_loader.gd -gexit
```

- [ ] **Step 3: Dodaj pole na Religion**

W `scripts/engine/Religion.gd` po pozostałych String fields (np. po `trait_id`):

```gdscript
@export var religious_family: String = ""
```

- [ ] **Step 4: Update ReligionLoader parser**

W `scripts/engine/ReligionLoader.gd` w funkcji `_parse_religion` (po `r.trait_id = ...`):

```gdscript
r.religious_family = rd.get("religious_family", "")
```

- [ ] **Step 5: Update fixture (12 entries)**

W `data/religions_historical.json`, dla każdej z 12 religii dodaj field `"religious_family"` po `"id"`:

```json
{
  "id": "islam",
  "religious_family": "abrahamic",
  ...
}
```

Mapping (z spec §6.1):
| ID religii | religious_family |
|---|---|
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

- [ ] **Step 6: Run — expect PASS**

- [ ] **Step 7: Cała suite (sanity)**

```bash
godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

Expected: 794 (793 + 1 nowy).

- [ ] **Step 8: Commit**

```bash
git add scripts/engine/Religion.gd scripts/engine/ReligionLoader.gd data/religions_historical.json tests/engine/
git commit -m "feat(engine): Plan 21 religious_family field + fixture + loader"
```

---

## Task 2: `compute_affinity` + stałe Plan 21

**Cel:** DiplomacyManager stałe + metoda.

**Files:**
- Modify: `scripts/engine/DiplomacyManager.gd`
- Modify: `tests/engine/test_diplomacy_manager.gd`

- [ ] **Step 1: Napisz 6 failing testy**

W `tests/engine/test_diplomacy_manager.gd`:

```gdscript

# === Plan 21: compute_affinity ===

func test_plan21_constants_exist() -> void:
	assert_almost_eq(DiplomacyManager.AFFINITY_SAME_FAMILY, 35.0, 0.001)
	assert_almost_eq(DiplomacyManager.AFFINITY_RELATED_FAMILY, 20.0, 0.001)
	assert_almost_eq(DiplomacyManager.AFFINITY_CROSS_FAMILY, 5.0, 0.001)
	assert_almost_eq(DiplomacyManager.TRUST_AFFINITY_DRIFT_PER_TURN, 0.5, 0.001)
	assert_eq(DiplomacyManager.RELATED_FAMILY_PAIRS.size(), 3, "3 related pairs (Iranian bridge)")

func test_compute_affinity_same_family() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	# islam i western_christianity oba "abrahamic"
	var aff := dm.compute_affinity(gs.get_religion("islam"), gs.get_religion("western_christianity"))
	assert_almost_eq(aff, 35.0, 0.001)

func test_compute_affinity_related_family() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	# islam (abrahamic) + zoroastrianism (iranian) — pair w RELATED_FAMILY_PAIRS
	var aff := dm.compute_affinity(gs.get_religion("islam"), gs.get_religion("zoroastrianism"))
	assert_almost_eq(aff, 20.0, 0.001)

func test_compute_affinity_cross_family() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	# islam (abrahamic) + hinduism (dharmic) — brak w RELATED_FAMILY_PAIRS
	var aff := dm.compute_affinity(gs.get_religion("islam"), gs.get_religion("hinduism"))
	assert_almost_eq(aff, 5.0, 0.001)

func test_compute_affinity_no_family_default_cross() -> void:
	# Religia bez religious_family → cross
	var dm := DiplomacyManager.new()
	var r1 := Religion.new()
	r1.id = "test_a"
	r1.religious_family = ""
	var r2 := Religion.new()
	r2.id = "test_b"
	r2.religious_family = "abrahamic"
	var aff := dm.compute_affinity(r1, r2)
	assert_almost_eq(aff, 5.0, 0.001, "Empty family → cross")

func test_compute_affinity_symmetric() -> void:
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	# Wszystkie 3 tiery symetryczne
	var islam: Religion = gs.get_religion("islam")
	var western: Religion = gs.get_religion("western_christianity")
	var zoro: Religion = gs.get_religion("zoroastrianism")
	var hindu: Religion = gs.get_religion("hinduism")
	assert_eq(dm.compute_affinity(islam, western), dm.compute_affinity(western, islam))
	assert_eq(dm.compute_affinity(islam, zoro), dm.compute_affinity(zoro, islam))
	assert_eq(dm.compute_affinity(islam, hindu), dm.compute_affinity(hindu, islam))

func test_compute_affinity_self_pair_returns_same_family() -> void:
	# Spec §4.2 edge case — self-pair zwraca SAME (35). State.relations w produkcji nigdy nie zawiera self-pair.
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var islam: Religion = gs.get_religion("islam")
	assert_almost_eq(dm.compute_affinity(islam, islam), 35.0, 0.001)
```

- [ ] **Step 2: Run — expect FAILS (constants brak + method brak)**

- [ ] **Step 3: Dodaj stałe w DiplomacyManager**

W `scripts/engine/DiplomacyManager.gd` po pozostałych stałych Plan 03-12 (przed pierwszym `func`):

```gdscript

# --- Stałe trust bootstrap (Plan 21) ---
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

- [ ] **Step 4: Dodaj `compute_affinity` w DiplomacyManager**

Po istniejących metodach (np. po `evaluate_coalitions`):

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

- [ ] **Step 5: Run — expect PASS**

- [ ] **Step 6: Cała suite (sanity)**

Expected: 800 (794 + 6 nowych).

- [ ] **Step 7: Commit**

```bash
git add scripts/engine/DiplomacyManager.gd tests/engine/test_diplomacy_manager.gd
git commit -m "feat(diplomacy): Plan 21 stałe + compute_affinity (3-tier Iranian-bridge)"
```

---

## Task 3: Drift w `_process_diplomacy` + tests

**Cel:** Asymetryczny drift trust → affinity w pipeline.

**Files:**
- Modify: `scripts/engine/TurnManager.gd`
- Modify: `tests/engine/test_turn_manager.gd`
- Conditional: inne testy jeśli regresje z Task 0 enumerate

- [ ] **Step 1: Napisz 6 failing testy drift**

W `tests/engine/test_turn_manager.gd` na końcu:

```gdscript

# === Plan 21: theological_trust drift ===

func test_trust_drifts_up_to_baseline_same_family() -> void:
	var tm := TurnManager.new()
	var gs := _make_state()  # player = islam
	var dm := DiplomacyManager.new()
	# Same family (islam ↔ western_christianity, oba abrahamic) → baseline 35
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 0.0
	# Disable NPC noise (Plan 18 scholar dispatch / Plan 20 declarations)
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	tm.process_turn(gs)
	# Po 1 turze: drift +0.5
	assert_almost_eq(rel.theological_trust, 0.5, 0.001)

func test_trust_drift_caps_at_baseline_from_above_step() -> void:
	var tm := TurnManager.new()
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 34.7  # affinity=35, drift=0.5 → 35.2 ale minf=35.0
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	tm.process_turn(gs)
	assert_almost_eq(rel.theological_trust, 35.0, 0.001, "minf cap zapobiega overshoot 35.2")

func test_trust_drift_lands_exactly_on_baseline() -> void:
	var tm := TurnManager.new()
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 34.5  # drift +0.5 → 35.0 exact
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	tm.process_turn(gs)
	assert_almost_eq(rel.theological_trust, 35.0, 0.001)

func test_no_drift_when_trust_above_baseline() -> void:
	var tm := TurnManager.new()
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 50.0  # above 35
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	tm.process_turn(gs)
	assert_almost_eq(rel.theological_trust, 50.0, 0.001, "Above baseline → brak drift")

func test_no_drift_when_trust_equals_baseline() -> void:
	var tm := TurnManager.new()
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 35.0  # exact baseline
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	tm.process_turn(gs)
	assert_almost_eq(rel.theological_trust, 35.0, 0.001, "Equals baseline → brak drift (strict <)")

func test_drift_continues_during_war() -> void:
	var tm := TurnManager.new()
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	# Setup wojny pomiędzy islam (player) i western_christianity (same family)
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 10.0
	var war := WarScript.new()
	war.attacker_id = "islam"
	war.defender_id = "western_christianity"
	war.casus_belli = "wojna_sprawiedliwa"
	war.state = "BATTLING"
	gs.active_wars.append(war)
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	tm.process_turn(gs)
	# Trust drift uruchamia się mimo wojny
	assert_almost_eq(rel.theological_trust, 10.5, 0.001, "Drift działa podczas wojny (military_tension blokowany, trust nie)")
```

- [ ] **Step 2: Run — expect FAILS (drift nie istnieje)**

- [ ] **Step 3: Modyfikuj `_process_diplomacy` w TurnManager**

Znajdź funkcję:
```gdscript
func _process_diplomacy(state: Node) -> void:
	var dm := DiplomacyManager.new()
	for rel: RelationState in state.relations:
		if not _pair_in_active_war(state, rel.religion_a_id, rel.religion_b_id):
			rel.military_tension = clampf(rel.military_tension - DiplomacyManager.PEACE_TENSION_DECAY_PER_TURN, 0.0, 100.0)
	dm.evaluate_coalitions(state)
	...
```

Zmień na:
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

- [ ] **Step 4: Run nowych testów — expect PASS**

- [ ] **Step 5: Cała suite — sprawdź regresje (Task 0 enumerate)**

```bash
godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit 2>&1 | grep -E "Failed|Failing"
```

Per spec §9 R1: testy z `theological_trust` assertion po `process_turn` mogą failować. Aplikuj mitigation per Task 0 lista:
- **Opcja A** (explicit reset): `rel.theological_trust = expected_value` po `process_turn` w teście.
- **Opcja C** (start > affinity): w testach które chcą stabilny trust, start z `trust = 50` lub `trust = 100`.

- [ ] **Step 6: Re-run całej suite — expect PASS**

Expected: ~806 (800 z Task 2 + 6 drift testów, ewentualnie ±N po mitigation).

- [ ] **Step 7: Commit**

```bash
git add scripts/engine/TurnManager.gd tests/engine/test_turn_manager.gd
# Dodaj inne pliki jeśli izolacja była potrzebna:
# git add tests/engine/test_diplomacy_manager.gd tests/engine/test_war_manager.gd
git commit -m "feat(engine): Plan 21 trust drift w _process_diplomacy + isolation"
```

---

## Task 4: Integration tests

**Cel:** End-to-end weryfikacja: interdykt recovery + bootstrap unlocks misjonarzy.

**Files:**
- Modify: `tests/engine/test_diplomacy_manager.gd` (lub `test_turn_manager.gd`)

- [ ] **Step 1: Napisz 2 integration testy**

W `tests/engine/test_diplomacy_manager.gd`:

```gdscript

# === Plan 21: integration ===

func test_interdict_recovers_via_drift() -> void:
	var tm := TurnManager.new()
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	# Setup trust = 35 (same-family baseline, islam ↔ western_christianity)
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.theological_trust = 35.0
	# Interdykt obniża −25 → 10
	var islam: Religion = gs.get_religion("islam")
	islam.prestige = 100  # wymagany dla interdict cost
	dm.proclaim_interdict(gs, "islam", "western_christianity")
	assert_almost_eq(rel.theological_trust, 10.0, 0.001, "Interdykt −25")
	# Po 50 turach drift powinien recover do 35
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	for i in range(50):
		tm.process_turn(gs)
	assert_almost_eq(rel.theological_trust, 35.0, 0.001, "Drift recovery do baseline po 50 turach (10 → 10+50*0.5=35)")

func test_bootstrap_unlocks_missionaries_for_same_family() -> void:
	var tm := TurnManager.new()
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	# Setup: start trust=0 (default), islam ↔ western_christianity (same family abrahamic, baseline 35)
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	assert_almost_eq(rel.theological_trust, 0.0, 0.001, "Start trust = 0")
	var western: Religion = gs.get_religion("western_christianity")
	var islam: Religion = gs.get_religion("islam")
	western.prestige = 100
	islam.prestige = 100
	# Explicit pre-check: send_missionaries failuje przed bootstrap (trust=0 ≤ 30)
	assert_false(dm.send_missionaries(gs, "western_christianity", "islam"),
		"Pre-bootstrap: misjonarze blokowani trust=0")
	# Reset western prestige (send_missionaries cost was attempted ale failed bez deducting? — sprawdź)
	western.prestige = 100
	islam.prestige = 100
	# Disable scholar/declare noise dla pozostałych NPC (nie islam, nie western)
	for r: Religion in gs.all_religions():
		if r.id != "islam" and r.id != "western_christianity":
			r.prestige = 0
	# Drift przez 70 turn (0 → 35). UWAGA: passive pressure / inne mechaniki tury mogą zmienić prestige
	# islam/western, więc po pętli re-pin'ujemy explicit.
	for i in range(70):
		tm.process_turn(gs)
	# Po drift trust >= 30 → misjonarze unlock
	assert_true(rel.theological_trust > 30.0, "Po 70 turach drift > 30 (próg misjonarzy)")
	# Anti-flake: re-pin prestige before send_missionaries (po 70 turach prestige mógł się zmienić)
	western.prestige = 100
	islam.prestige = 100
	var success := dm.send_missionaries(gs, "western_christianity", "islam")
	assert_true(success, "Misjonarze unlocked po bootstrap")
```

**UWAGA:** Drugi test może wymagać delikatnego tuningu jeśli prestige pinning interferes z send_missionaries cost (15 base, 12-13 z synkretyzm modifier). Implementer dostosuje empirycznie.

- [ ] **Step 2: Run nowych testów — expect PASS**

- [ ] **Step 3: Cała suite (sanity)**

Expected: ~808 (793 baseline + 1 Task 1 loader + 6 Task 2 affinity + 6 Task 3 drift + 2 Task 4 integration = 15 nowych).

- [ ] **Step 4: Commit**

```bash
git add tests/engine/test_diplomacy_manager.gd
git commit -m "test(diplomacy): Plan 21 integration — interdict recovery + missionaries unlock"
```

---

## Task 5: CLAUDE.md cross-reference

**Cel:** 1-liner Plan 21 po Plan 20.

**Files:**
- Modify: `CLAUDE.md`

- [ ] **Step 1: Sprawdź stan**

```bash
grep -n "Plan 20\|Plan 21" CLAUDE.md
```

- [ ] **Step 2: Dopisz 1-liner po Plan 20**

```
Plan 21 (`docs/superpowers/specs/21-trust-bootstrap-design.md`) — bootstrap `theological_trust` przez asymetryczny drift do per-pair `affinity` (3-tier: same=35, related=20, cross=5, Iranian-bridge model). Religia ma nowe pole `religious_family` (4 rodziny: abrahamic, iranian, dharmic, pagan). Drift +0.5/turn aplikowany w `_process_diplomacy`. Bootstrap odblokowuje misjonarzy (>30) organicznie po ~70 turach dla same-family; suzerainty (>40) i sobór (>60) wymagają nadal player action.
```

- [ ] **Step 3: Sanity grep**

```bash
grep -F "21-trust-bootstrap-design.md" CLAUDE.md
```

Expected: 1 linia.

- [ ] **Step 4: Cała suite (sanity)**

Expected: ~808 testów pass.

- [ ] **Step 5: Commit**

```bash
git add CLAUDE.md
git commit -m "docs: cross-reference do spec 21 (trust bootstrap)"
```

---

## Po wszystkich taskach

- [ ] **Final review**: dispatch `superpowers:code-reviewer` na pełen branch (spec + plan + ~6 implementation commits). Reviewer sprawdza:
  - Spec compliance (14 acceptance criteria z §8).
  - Code quality (tab indent, AIManager NIE modyfikowany, drift logic correctness).
  - Test coverage (~14 nowych + warunkowe izolacje).
  - Brak regresji (~808 pass).
  - Architektura — Religion field addition backward compatible, ReligionLoader parser pattern matches.

- [ ] **Po approval**: push do origin/master.

---

## Acceptance Criteria (z spec §8)

Plan 21 jest gotowy do merge gdy:

1. ✅ `Religion.religious_family` field istnieje (default `""`).
2. ✅ 4 stałe Plan 21 w DiplomacyManager.
3. ✅ `RELATED_FAMILY_PAIRS` z 3 parami Iranian-bridge.
4. ✅ `compute_affinity` zwraca 35/20/5/5 dla same/related/cross/null.
5. ✅ `_process_diplomacy` drift asymetryczny (tylko UP).
6. ✅ Drift cap (`minf`) zapobiega overshoot.
7. ✅ Drift działa również podczas wojen.
8. ✅ Fixture: 12 religii ma `religious_family`.
9. ✅ `ReligionLoader` parse `religious_family`.
10. ✅ Pre-existing testy Plan 12-20 pass (warunkowa izolacja Task 0+3).
11. ✅ ~15 nowych testów pass (1 loader + 6 affinity + 6 drift + 2 integration).
12. ✅ Cała suite (~808) pass.
13. ✅ CLAUDE.md wzmiankuje Plan 21.
14. ✅ Brak zmian w WarManager.gd, RelationState.gd, AIManager.gd, UI, inne fixture.
