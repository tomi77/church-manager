# Plan 22 — Bootstrap współpracy ekonomicznej Implementation Plan

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Asymetryczny drift `economic_cooperation → geographic affinity` (only UP, blokowany podczas wojny) + 3-tier baseline z liczby par sąsiadujących prowincji (strong border 3+ → 30, limited 1-2 → 15, no contact → 5).

**Architecture:** `DiplomacyManager` — 5 nowych stałych + `compute_economic_affinity(rel_a, rel_b, graph) -> float` + helper `_count_adjacent_province_pairs`. `TurnManager._process_diplomacy` — econ drift loop **wewnątrz war guard** (Plan 22 dyfferencja od Plan 21 trust drift, który pozostaje POZA war guard). Engine-only, brak fixture/UI/AIManager changes.

**Tech Stack:** Godot 4.6.3, GDScript 2.0, GUT.

**Spec:** [`docs/superpowers/specs/22-economic-cooperation-bootstrap-design.md`](../specs/22-economic-cooperation-bootstrap-design.md)

---

## Convention reminders (z [CLAUDE.md](../../../CLAUDE.md))

- **Tab indent** w `.gd`.
- **Polski** w komentarzach + commit messages, **angielski** w identyfikatorach.
- **No `Date.now()` / `Math.random()` w testach** — Plan 22 drift jest deterministic (brak RNG).
- **`_make_state()` helper** używany w testach (test_diplomacy_manager.gd + test_turn_manager.gd) — `state.province_graph` populated z `provinces_historical.json` automatically.

---

## Test command reference

```bash
# Cała suite (po Plan 21: 809; po Plan 22 oczekiwane ~825: 809 + 8 affinity + 6 drift + 2 integration = 16 nowych)
godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit

# Pojedynczy plik
godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests/engine -gtest=res://tests/engine/test_diplomacy_manager.gd -gexit
```

---

## File Structure

**Modyfikowane:**
- `scripts/engine/DiplomacyManager.gd` — 5 stałych + 1 metoda `compute_economic_affinity` + 1 helper `_count_adjacent_province_pairs`.
- `scripts/engine/TurnManager.gd` — rozszerzenie `_process_diplomacy` o econ drift loop wewnątrz war guard.
- `tests/engine/test_diplomacy_manager.gd` — ~8 nowych testów `compute_economic_affinity` + helper + 2 integration.
- `tests/engine/test_turn_manager.gd` — ~6 nowych testów drift.
- `CLAUDE.md` — 1-liner.

**Bez zmian:**
- `Religion.gd`, `RelationState.gd`, `War.gd`, `Coalition.gd`, `WarManager.gd`, `AIManager.gd`.
- `ProvinceGraph.gd`, `Province.gd`, `ReligionLoader.gd`.
- UI (`scripts/ui/`).
- Fixture (`data/*.json`).

**Mapa: spec § → Task**

| Spec § | Task |
|---|---|
| §8 R1+R2 isolation enumerate | 0 (pre-flight) |
| §4.1 stałe + §4.2 compute_economic_affinity + helper | 1 |
| §5.1 drift logic + §6 drift tests | 2 |
| §6 integration tests | 3 |
| §3 CLAUDE.md | 4 |

---

## Task 0: Pre-flight — baseline + enumerate

**Cel:** Baseline pass + wide enumerate testów które `economic_cooperation` aserrcje mogą być zaburzone przez drift introduction (Task 2 onwards).

- [ ] **Step 1: Cała suite pass**

```bash
godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

Expected: ~809 testów pass (Plan 21 baseline).

- [ ] **Step 2: Wide grep — economic_cooperation assertions w testach**

```bash
grep -rn "economic_cooperation" tests/ --include="*.gd"
```

Spodziewane: ~5 hits (analiza pre-plan wskazała low risk). Identyfikuj testy które:
- Wywołują `process_turn` (lub `tm.process_turn`).
- Asercjują `economic_cooperation == X` lub po `process_turn`.

- [ ] **Step 3: Kategoryzuj wg ryzyka**

Per spec §8 R1, drift modyfikuje econ per turn (z war guard). Sklasyfikuj failing-candidate testy:
- **High risk:** multi-turn loop z asercją econ == specific value, gdzie graph zawiera province ownerships dla obu religii.
- **Medium risk:** single-turn z asercją econ po `process_turn`.
- **Low risk:** asercja econ BEZ process_turn (direct DiplomacyManager calls) — drift nie aplikowany.

Dodatkowy lookup — testy iterujące `process_turn` w pętli (potencjalna drift exposure):

```bash
grep -rn "for i in range" tests/engine/ --include="*.gd" -A 2 | grep -B 2 "process_turn" | head -20
```

- [ ] **Step 4: Notatki dla Task 2 / Task 3**

Zapisz listę testów wymagających mitigation (Opcja A/B/C/D z spec §8 R1). Najczęstsze mitigation Plan 22:
- **Opcja B** (empty `state.province_graph = ProvinceGraph.new()`) — preferred dla nowych Plan 22 testów izolacyjnych (spec §8 R3 default).
- **Opcja A** (explicit reset `rel.economic_cooperation = expected`) dla multi-turn legacy testów.
- **Opcja C** (start econ > affinity, np. 50) dla stable assertions.
- **Opcja D** (para w aktywnej wojnie) — war blocks drift, econ stabilny.

**Persistence:** subagent powinien wyloguj listę inline w output. Orchestrator przekaże listę explicit w prompcie dla subagenta Task 2.

Brak commitu — pre-flight inspection only.

---

## Task 1: Stałe Plan 22 + `compute_economic_affinity` + helper

**Cel:** DiplomacyManager stałe + metoda + prywatny helper.

**Files:**
- Modify: `scripts/engine/DiplomacyManager.gd`
- Modify: `tests/engine/test_diplomacy_manager.gd`

- [ ] **Step 1: Napisz 8 failing testów**

W `tests/engine/test_diplomacy_manager.gd` na końcu:

```gdscript

# === Plan 22: compute_economic_affinity ===

func test_plan22_constants_exist() -> void:
	assert_almost_eq(DiplomacyManager.ECON_AFFINITY_STRONG_BORDER, 30.0, 0.001)
	assert_almost_eq(DiplomacyManager.ECON_AFFINITY_LIMITED_CONTACT, 15.0, 0.001)
	assert_almost_eq(DiplomacyManager.ECON_AFFINITY_NO_CONTACT, 5.0, 0.001)
	assert_almost_eq(DiplomacyManager.ECON_AFFINITY_DRIFT_PER_TURN, 0.5, 0.001)
	assert_eq(DiplomacyManager.ECON_STRONG_BORDER_PAIRS_THRESHOLD, 3)

func test_compute_econ_affinity_strong_border() -> void:
	# 3+ par sąsiednich prowincji między religiami → 30
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	# Buduj sztuczny graph: 3 prowincje religion A sąsiadujące z 3 prowincjami religion B
	var graph := ProvinceGraph.new()
	for i in range(3):
		var pa := Province.new()
		pa.id = "a%d" % i
		pa.owner = "islam"
		graph.add_province(pa)
		var pb := Province.new()
		pb.id = "b%d" % i
		pb.owner = "western_christianity"
		graph.add_province(pb)
		graph.add_edge("a%d" % i, "b%d" % i)
	var islam: Religion = gs.get_religion("islam")
	var western: Religion = gs.get_religion("western_christianity")
	var aff := dm.compute_economic_affinity(islam, western, graph)
	assert_almost_eq(aff, 30.0, 0.001)

func test_compute_econ_affinity_limited_contact_one_pair() -> void:
	# 1 para → 15
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var graph := ProvinceGraph.new()
	var pa := Province.new()
	pa.id = "a"
	pa.owner = "islam"
	graph.add_province(pa)
	var pb := Province.new()
	pb.id = "b"
	pb.owner = "western_christianity"
	graph.add_province(pb)
	graph.add_edge("a", "b")
	var islam: Religion = gs.get_religion("islam")
	var western: Religion = gs.get_religion("western_christianity")
	var aff := dm.compute_economic_affinity(islam, western, graph)
	assert_almost_eq(aff, 15.0, 0.001)

func test_compute_econ_affinity_limited_contact_two_pairs() -> void:
	# 2 pary (boundary, wciąż < threshold=3) → 15
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var graph := ProvinceGraph.new()
	for i in range(2):
		var pa := Province.new()
		pa.id = "a%d" % i
		pa.owner = "islam"
		graph.add_province(pa)
		var pb := Province.new()
		pb.id = "b%d" % i
		pb.owner = "western_christianity"
		graph.add_province(pb)
		graph.add_edge("a%d" % i, "b%d" % i)
	var islam: Religion = gs.get_religion("islam")
	var western: Religion = gs.get_religion("western_christianity")
	var aff := dm.compute_economic_affinity(islam, western, graph)
	assert_almost_eq(aff, 15.0, 0.001)

func test_compute_econ_affinity_no_contact() -> void:
	# 0 par → 5
	var dm := DiplomacyManager.new()
	var gs := _make_state()
	var graph := ProvinceGraph.new()
	var pa := Province.new()
	pa.id = "a"
	pa.owner = "islam"
	graph.add_province(pa)
	var pb := Province.new()
	pb.id = "b"
	pb.owner = "western_christianity"
	graph.add_province(pb)
	# BRAK add_edge — bez krawędzi
	var islam: Religion = gs.get_religion("islam")
	var western: Religion = gs.get_religion("western_christianity")
	var aff := dm.compute_economic_affinity(islam, western, graph)
	assert_almost_eq(aff, 5.0, 0.001)

func test_compute_econ_affinity_null_graph() -> void:
	# graph == null → 5 (defensive)
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var islam: Religion = gs.get_religion("islam")
	var western: Religion = gs.get_religion("western_christianity")
	var aff := dm.compute_economic_affinity(islam, western, null)
	assert_almost_eq(aff, 5.0, 0.001)

func test_compute_econ_affinity_self_pair() -> void:
	# Spec §4.2 edge case — self-pair → 5 (defensive divergence od Plan 21 trust=35).
	# Econ = przepływ, nie dziedziczenie — religia "nie handluje sama ze sobą".
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var islam: Religion = gs.get_religion("islam")
	var aff := dm.compute_economic_affinity(islam, islam, gs.province_graph)
	assert_almost_eq(aff, 5.0, 0.001)

func test_compute_econ_affinity_symmetric() -> void:
	# Symetryczność: compute(a, b) == compute(b, a) dla 3 tierów.
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var islam: Religion = gs.get_religion("islam")
	var western: Religion = gs.get_religion("western_christianity")
	var graph_strong := ProvinceGraph.new()
	for i in range(3):
		var pa := Province.new()
		pa.id = "a%d" % i
		pa.owner = "islam"
		graph_strong.add_province(pa)
		var pb := Province.new()
		pb.id = "b%d" % i
		pb.owner = "western_christianity"
		graph_strong.add_province(pb)
		graph_strong.add_edge("a%d" % i, "b%d" % i)
	assert_eq(dm.compute_economic_affinity(islam, western, graph_strong),
		dm.compute_economic_affinity(western, islam, graph_strong))
	# Empty graph (0 par) — also symmetric
	var graph_empty := ProvinceGraph.new()
	assert_eq(dm.compute_economic_affinity(islam, western, graph_empty),
		dm.compute_economic_affinity(western, islam, graph_empty))

func test_count_adjacent_pairs_helper() -> void:
	# Helper bezpośredni — counts dla 0/1/2/3 par bez konwersji do tier.
	# GDScript zezwala na wywołanie metod prefiksowanych `_` z testów.
	var dm := DiplomacyManager.new()
	# 0 par
	var g0 := ProvinceGraph.new()
	var p_a := Province.new(); p_a.id = "a"; p_a.owner = "islam"; g0.add_province(p_a)
	var p_b := Province.new(); p_b.id = "b"; p_b.owner = "western_christianity"; g0.add_province(p_b)
	assert_eq(dm._count_adjacent_province_pairs(g0, "islam", "western_christianity"), 0)
	# 1 para
	g0.add_edge("a", "b")
	assert_eq(dm._count_adjacent_province_pairs(g0, "islam", "western_christianity"), 1)
	# 3 pary
	var g3 := ProvinceGraph.new()
	for i in range(3):
		var pa := Province.new(); pa.id = "a%d" % i; pa.owner = "islam"; g3.add_province(pa)
		var pb := Province.new(); pb.id = "b%d" % i; pb.owner = "western_christianity"; g3.add_province(pb)
		g3.add_edge("a%d" % i, "b%d" % i)
	assert_eq(dm._count_adjacent_province_pairs(g3, "islam", "western_christianity"), 3)
```

- [ ] **Step 2: Run — expect FAILS (stałe + method + helper brak)**

```bash
godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests/engine -gtest=res://tests/engine/test_diplomacy_manager.gd -gexit
```

- [ ] **Step 3: Dodaj 5 stałych w DiplomacyManager**

W `scripts/engine/DiplomacyManager.gd` po stałych Plan 21 (przed pierwszym `func`):

```gdscript

# --- Stałe economic bootstrap (Plan 22) ---
const ECON_AFFINITY_STRONG_BORDER := 30.0      # 3+ par sąsiednich prowincji
const ECON_AFFINITY_LIMITED_CONTACT := 15.0    # 1-2 pary
const ECON_AFFINITY_NO_CONTACT := 5.0          # 0 par (symboliczny baseline)
const ECON_AFFINITY_DRIFT_PER_TURN := 0.5
const ECON_STRONG_BORDER_PAIRS_THRESHOLD := 3  # próg par dla "strong border"
```

- [ ] **Step 4: Dodaj `compute_economic_affinity` + helper w DiplomacyManager**

Po `compute_affinity` (Plan 21):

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

- [ ] **Step 5: Run — expect PASS**

- [ ] **Step 6: Cała suite (sanity)**

```bash
godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

Expected: ~817 (809 + 8 nowych).

- [ ] **Step 7: Commit**

```bash
git add scripts/engine/DiplomacyManager.gd tests/engine/test_diplomacy_manager.gd
git commit -m "feat(diplomacy): Plan 22 stałe + compute_economic_affinity (geographic 3-tier)"
```

---

## Task 2: Econ drift w `_process_diplomacy` + tests

**Cel:** Asymetryczny drift econ → affinity w pipeline, **wewnątrz war guard** (war blocks drift).

**Files:**
- Modify: `scripts/engine/TurnManager.gd`
- Modify: `tests/engine/test_turn_manager.gd`
- Conditional: inne testy jeśli regresje z Task 0 enumerate (oczekiwane minimalne — pre-plan analiza wskazała 5 hits low risk)

- [ ] **Step 1: Napisz 6 failing testów drift**

W `tests/engine/test_turn_manager.gd` na końcu:

```gdscript

# === Plan 22: economic_cooperation drift ===

func test_econ_drifts_up_to_baseline_strong_border() -> void:
	var tm := TurnManager.new()
	var gs := _make_state()  # player = islam
	var dm := DiplomacyManager.new()
	# Setup graph: 3+ par sąsiadujących prowincji islam ↔ western_christianity → strong border (30)
	var graph := ProvinceGraph.new()
	for i in range(3):
		var pa := Province.new(); pa.id = "a%d" % i; pa.owner = "islam"; graph.add_province(pa)
		var pb := Province.new(); pb.id = "b%d" % i; pb.owner = "western_christianity"; graph.add_province(pb)
		graph.add_edge("a%d" % i, "b%d" % i)
	gs.province_graph = graph
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.economic_cooperation = 0.0
	# Disable NPC noise
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	tm.process_turn(gs)
	# Po 1 turze: drift +0.5
	assert_almost_eq(rel.economic_cooperation, 0.5, 0.001)

func test_econ_drift_caps_at_baseline_no_overshoot() -> void:
	var tm := TurnManager.new()
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	# Setup strong border graph (affinity=30)
	var graph := ProvinceGraph.new()
	for i in range(3):
		var pa := Province.new(); pa.id = "a%d" % i; pa.owner = "islam"; graph.add_province(pa)
		var pb := Province.new(); pb.id = "b%d" % i; pb.owner = "western_christianity"; graph.add_province(pb)
		graph.add_edge("a%d" % i, "b%d" % i)
	gs.province_graph = graph
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.economic_cooperation = 29.7  # affinity=30, drift=0.5 → 30.2 ale minf=30.0
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	tm.process_turn(gs)
	assert_almost_eq(rel.economic_cooperation, 30.0, 0.001, "minf cap zapobiega overshoot 30.2")

func test_econ_drift_lands_exactly_on_baseline() -> void:
	var tm := TurnManager.new()
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var graph := ProvinceGraph.new()
	for i in range(3):
		var pa := Province.new(); pa.id = "a%d" % i; pa.owner = "islam"; graph.add_province(pa)
		var pb := Province.new(); pb.id = "b%d" % i; pb.owner = "western_christianity"; graph.add_province(pb)
		graph.add_edge("a%d" % i, "b%d" % i)
	gs.province_graph = graph
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.economic_cooperation = 29.5  # drift +0.5 → 30.0 exact
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	tm.process_turn(gs)
	assert_almost_eq(rel.economic_cooperation, 30.0, 0.001)

func test_no_econ_drift_when_above_baseline() -> void:
	var tm := TurnManager.new()
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var graph := ProvinceGraph.new()
	for i in range(3):
		var pa := Province.new(); pa.id = "a%d" % i; pa.owner = "islam"; graph.add_province(pa)
		var pb := Province.new(); pb.id = "b%d" % i; pb.owner = "western_christianity"; graph.add_province(pb)
		graph.add_edge("a%d" % i, "b%d" % i)
	gs.province_graph = graph
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.economic_cooperation = 50.0  # above 30
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	tm.process_turn(gs)
	assert_almost_eq(rel.economic_cooperation, 50.0, 0.001, "Above baseline → brak drift")

func test_econ_drift_blocked_during_war() -> void:
	var tm := TurnManager.new()
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	# Setup strong border graph (would drift to 30 w pokoju)
	var graph := ProvinceGraph.new()
	for i in range(3):
		var pa := Province.new(); pa.id = "a%d" % i; pa.owner = "islam"; graph.add_province(pa)
		var pb := Province.new(); pb.id = "b%d" % i; pb.owner = "western_christianity"; graph.add_province(pb)
		graph.add_edge("a%d" % i, "b%d" % i)
	gs.province_graph = graph
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.economic_cooperation = 0.0
	# Setup wojny — drift powinien być blokowany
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
	assert_almost_eq(rel.economic_cooperation, 0.0, 0.001, "War blocks econ drift (differs from trust drift)")

func test_econ_drift_resumes_after_peace() -> void:
	var tm := TurnManager.new()
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	var graph := ProvinceGraph.new()
	for i in range(3):
		var pa := Province.new(); pa.id = "a%d" % i; pa.owner = "islam"; graph.add_province(pa)
		var pb := Province.new(); pb.id = "b%d" % i; pb.owner = "western_christianity"; graph.add_province(pb)
		graph.add_edge("a%d" % i, "b%d" % i)
	gs.province_graph = graph
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.economic_cooperation = 0.0
	# Tura T: wojna → drift blocked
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
	assert_almost_eq(rel.economic_cooperation, 0.0, 0.001, "T: war blocks drift")
	# Tura T+1: pokój (mark war ENDED) → drift resumes
	war.state = "ENDED"
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	tm.process_turn(gs)
	assert_almost_eq(rel.economic_cooperation, 0.5, 0.001, "T+1: peace → drift resumes")
```

- [ ] **Step 2: Run — expect FAILS (drift nie istnieje)**

- [ ] **Step 3: Modyfikuj `_process_diplomacy` w TurnManager**

Znajdź aktualną funkcję (po Plan 21):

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

Zmień na (rel_a/rel_b lookup wynoszony przed war guard dla współdzielenia z econ drift):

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
		# Plan 21: trust drift działa również podczas wojny (poza war guard, zachowuje semantykę Plan 21)
		var affinity := dm.compute_affinity(rel_a, rel_b)
		if rel.theological_trust < affinity:
			rel.theological_trust = minf(affinity, rel.theological_trust + DiplomacyManager.TRUST_AFFINITY_DRIFT_PER_TURN)
	dm.evaluate_coalitions(state)
	...
```

**KRYTYCZNE:** Plan 21 trust drift pozostaje POZA war guard. Jeśli implementer przeniesie trust drift do środka war guard, **regresja Plan 21 AC#7** (test_drift_continues_during_war pęknie).

- [ ] **Step 4: Run nowych testów Plan 22 — expect PASS**

- [ ] **Step 5: Plan 21 regression check — drift trust w wojnie**

```bash
godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests/engine -gtest=res://tests/engine/test_turn_manager.gd -gexit 2>&1 | grep -E "test_drift_continues_during_war|test_trust_drifts"
```

Expected: pass — Plan 21 trust drift behavior preserved.

- [ ] **Step 6: Cała suite — sprawdź regresje (Task 0 enumerate)**

```bash
godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit 2>&1 | grep -E "Failed|Failing"
```

Per spec §8 R1: testy z `economic_cooperation` assertion po `process_turn` mogą failować. Aplikuj mitigation per Task 0 lista (oczekiwane minimalne, ~5 hits low risk).

- [ ] **Step 7: Re-run całej suite — expect PASS**

Expected: ~823 (817 z Task 1 + 6 drift testów, ewentualnie ±N po mitigation).

- [ ] **Step 8: Commit**

```bash
git add scripts/engine/TurnManager.gd tests/engine/test_turn_manager.gd
git commit -m "feat(engine): Plan 22 econ drift w _process_diplomacy (war blocks drift)"
```

---

## Task 3: Integration tests

**Cel:** End-to-end weryfikacja: suzerainty + drift coexistence + econ/trust drift independence.

**Files:**
- Modify: `tests/engine/test_diplomacy_manager.gd`

- [ ] **Step 1: Napisz 2 integration testy**

W `tests/engine/test_diplomacy_manager.gd`:

```gdscript

# === Plan 22: integration ===

func test_suzerainty_plus_drift_unlocks_partial_economy() -> void:
	# Strong border → drift do 30 → +20 suzerainty → 50 (< alliance threshold 60, ale meaningful budget)
	var tm := TurnManager.new()
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	# Setup strong border graph
	var graph := ProvinceGraph.new()
	for i in range(3):
		var pa := Province.new(); pa.id = "a%d" % i; pa.owner = "islam"; graph.add_province(pa)
		var pb := Province.new(); pb.id = "b%d" % i; pb.owner = "western_christianity"; graph.add_province(pb)
		graph.add_edge("a%d" % i, "b%d" % i)
	gs.province_graph = graph
	var rel := dm.get_or_create_relation(gs, "islam", "western_christianity")
	rel.economic_cooperation = 0.0
	# Trust bootstrap (Plan 21) niech już zrobi swoje, by suzerainty (>40) był dostępny.
	# Skrót testowy: set trust direct, bo trust drift jest osobny system.
	rel.theological_trust = 50.0
	# Disable NPC noise
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	# Drift przez 60 turn — econ powinno osiągnąć 30
	for i in range(60):
		tm.process_turn(gs)
	# Anti-flake: trust mógł driftować jeśli ustawiony na 50 i affinity > 50 (nie w abrahamic-abrahamic — affinity=35, so trust stable above).
	# Econ powinien być capped na 30 (strong border baseline).
	assert_almost_eq(rel.economic_cooperation, 30.0, 0.001, "Po 60t drift econ at baseline 30")
	# Now apply suzerainty — wymaga prestige + trust > 40. Re-pin prestige.
	var western: Religion = gs.get_religion("western_christianity")
	var islam: Religion = gs.get_religion("islam")
	western.prestige = 100
	islam.prestige = 100
	# Re-pin trust (drift mógł zmienić)
	rel.theological_trust = 50.0
	var ok := dm.recognize_suzerainty(gs, "western_christianity", "islam")
	assert_true(ok, "Suzerainty powinien przejść (trust>40)")
	# Suzerainty add'uje +20 → 50
	assert_almost_eq(rel.economic_cooperation, 50.0, 0.001, "Suzerainty bonus addytywny do drift baseline")

func test_econ_drift_with_trust_drift_independent() -> void:
	# Cross-family (trust affinity=5) ale strong border geographic (econ affinity=30).
	# Drift'ują oba pola w _process_diplomacy niezależnie.
	var tm := TurnManager.new()
	var gs := _make_state()
	var dm := DiplomacyManager.new()
	# islam (abrahamic) ↔ hinduism (dharmic) — cross-family (trust=5)
	# Symuluj strong border geographically (3+ par)
	var graph := ProvinceGraph.new()
	for i in range(3):
		var pa := Province.new(); pa.id = "i%d" % i; pa.owner = "islam"; graph.add_province(pa)
		var pb := Province.new(); pb.id = "h%d" % i; pb.owner = "hinduism"; graph.add_province(pb)
		graph.add_edge("i%d" % i, "h%d" % i)
	gs.province_graph = graph
	var rel := dm.get_or_create_relation(gs, "islam", "hinduism")
	rel.theological_trust = 0.0
	rel.economic_cooperation = 0.0
	for r: Religion in gs.all_religions():
		if r.id != gs.player_religion_id:
			r.prestige = 0
	# Drift przez 60 turn — trust osiągnie 5 (cap), econ osiągnie 30 (cap). NIEZALEŻNIE.
	for i in range(60):
		tm.process_turn(gs)
	assert_almost_eq(rel.theological_trust, 5.0, 0.001, "Trust cross-family cap=5")
	assert_almost_eq(rel.economic_cooperation, 30.0, 0.001, "Econ strong border cap=30")
```

- [ ] **Step 2: Run nowych testów — expect PASS**

- [ ] **Step 3: Cała suite (sanity)**

Expected: ~825 (809 baseline + 8 Task 1 affinity/helper + 6 Task 2 drift + 2 Task 3 integration = 16 nowych).

- [ ] **Step 4: Commit**

```bash
git add tests/engine/test_diplomacy_manager.gd
git commit -m "test(diplomacy): Plan 22 integration — suzerainty+drift, econ/trust independence"
```

---

## Task 4: CLAUDE.md cross-reference

**Cel:** 1-liner Plan 22 po Plan 21.

**Files:**
- Modify: `CLAUDE.md`

- [ ] **Step 1: Sprawdź stan**

```bash
grep -n "Plan 21\|Plan 22" CLAUDE.md
```

- [ ] **Step 2: Dopisz 1-liner po Plan 21**

```
Plan 22 (`docs/superpowers/specs/22-economic-cooperation-bootstrap-design.md`) — bootstrap `economic_cooperation` przez asymetryczny drift do per-pair geographic affinity (3-tier z liczby par sąsiadujących prowincji: strong border 3+ → 30, limited 1-2 → 15, no contact → 5). Drift +0.5/turn aplikowany w `_process_diplomacy` **wewnątrz war guard** (różnica od Plan 21 trust drift, który pozostaje poza war guard — handel rozpada się podczas wojny, dogmat nie). Bootstrap aktywuje econ-path do alliance threshold (60) jako realny budżet (po suzerainty: 30+20=50), ale sojusz wciąż wymaga player elevation.
```

- [ ] **Step 3: Sanity grep**

```bash
grep -F "22-economic-cooperation-bootstrap-design.md" CLAUDE.md
```

Expected: 1 linia.

- [ ] **Step 4: Cała suite (sanity)**

Expected: ~825 testów pass.

- [ ] **Step 5: Commit**

```bash
git add CLAUDE.md
git commit -m "docs: cross-reference do spec 22 (economic cooperation bootstrap)"
```

---

## Po wszystkich taskach

- [ ] **Final review**: dispatch `superpowers:code-reviewer` na pełen branch (spec + plan + ~4 implementation commits). Reviewer sprawdza:
  - Spec compliance (12 acceptance criteria z §7).
  - Code quality (tab indent, AIManager NIE modyfikowany, drift logic correctness).
  - **KRYTYCZNE — Plan 21 trust drift behavior preserved** (drift trust podczas wojny działa nadal).
  - Test coverage (~16 nowych + warunkowe izolacje).
  - Brak regresji (~825 pass).
  - Architektura — `compute_economic_affinity` API spójne z Plan 21 `compute_affinity`.

- [ ] **Po approval**: push do origin/master.

---

## Acceptance Criteria (z spec §7)

Plan 22 jest gotowy do merge gdy:

1. ✅ 5 stałych Plan 22 w DiplomacyManager (`ECON_AFFINITY_STRONG_BORDER`, `ECON_AFFINITY_LIMITED_CONTACT`, `ECON_AFFINITY_NO_CONTACT`, `ECON_AFFINITY_DRIFT_PER_TURN`, `ECON_STRONG_BORDER_PAIRS_THRESHOLD`).
2. ✅ `compute_economic_affinity(rel_a, rel_b, graph) -> float` zwraca 30/15/5/5 dla strong/limited/no-contact/null.
3. ✅ `_count_adjacent_province_pairs` helper iteruje pary owned-by-A × neighbors poprawnie.
4. ✅ `_process_diplomacy` aplikuje econ drift asymetrycznie (tylko UP do baseline).
5. ✅ Econ drift cap zapobiega overshoot (`minf`).
6. ✅ **Econ drift BLOKOWANY podczas wojny tej pary** (różnica od trust drift Plan 21).
7. ✅ Trust drift z Plan 21 pozostaje POZA war guard (zachowuje semantykę Plan 21 — drift trust działa również podczas wojny).
8. ✅ Pre-existing testy Plan 12-21 pass (warunkowa izolacja Task 0+2).
9. ✅ ~16 nowych testów pass (8 affinity/helper + 6 drift + 2 integration).
10. ✅ Cała suite (~825) pass.
11. ✅ CLAUDE.md wzmiankuje Plan 22.
12. ✅ Brak zmian w WarManager.gd, RelationState.gd, AIManager.gd, UI, fixture, Religion.gd, ProvinceGraph.gd, ReligionLoader.gd.
