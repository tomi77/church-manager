# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

**religion-manager** — turn-based strategy game about the evolution of 12 religions in the 7th century. Doctrine axes (Dogmatism/Hierarchy/Syncretism/Transcendence), diplomacy (alliances, councils, interdicts, missionaries, vassalage, coalitions), war (casus belli, crusades/jihads), factions, schisms. Built in **Godot 4.8** with **GDScript 2.0**.

User-facing text, comments, commit messages, and specs are in **Polish**. Code identifiers are English.

## Commands

Test runner (GUT — Godot Unit Testing addon at `addons/gut/`):

```bash
# Full suite (currently 1185 tests)
godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit

# Single test file (use res:// absolute path — relative names may not be picked up)
godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests/ui -gtest=res://tests/ui/test_map_view.gd -gexit

# Subdirectory only
godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests/engine -gexit
```

No build step — Godot loads from source. Run the editor with `godot --path .` if scenes need re-importing.

### Class cache caveat

Godot resolves `class_name` declarations via `.godot/global_script_class_cache.cfg`, which is gitignored. **After creating a new `class_name` script, headless test runs may fail with "Could not find type X" until the cache is regenerated** — open the project once in the Godot editor (or run `godot --headless --path . --quit`) to refresh it.

## Architecture

### Single source of truth: GameState autoload

`scripts/engine/GameState.gd` is registered as an autoload in `project.godot` (`GameState`). Holds all mutable game data: `current_turn`, `player_religion_id`, `province_graph`, religions dict, `active_wars`, `relations`, `active_coalitions`, `missionary_missions`, `pending_defeat_events`, `pending_peace_offers`. The UI **only reads** GameState; mutations go through manager classes.

### Stateless Manager pattern

The engine layer is split into **data classes** (resources/data containers — `Religion`, `Province`, `Faction`, `War`, `RelationState`, `Coalition`, `MissionaryMission`, `Idea`, `DefeatEvent`, `PeaceOffer`, `PreacherMission`, `ProvinceGraph`) and **stateless Manager classes** (`TurnManager`, `WarManager`, `DiplomacyManager`, `DoctrineManager`, `SchismManager`, `VictoryManager`, `PreacherManager`). Managers extend `RefCounted`, hold no state, and are instantiated per call (`var wm := WarManager.new()`). They take `state: Node` (GameState) as their first parameter and mutate it.

- **`TurnManager.process_turn(state)`** — orchestrates the end-of-turn pipeline in fixed order: clear `pending_peace_offers` → idea expiry → passive pressure → holy site prestige → faction tensions → NPC faction responses → schisms → preachers (missions, pressure decay, NPC defence, conversion) → NPC scholar dispatch → NPC preacher dispatch → scholar missions → believer exodus → war weariness decay → active wars → NPC defeat resolution → NPC attacks → NPC peace offers → NPC war declarations → missionaries → diplomacy → resources → vassal revolts → `state.advance_turn()` → VictoryManager.check. Loaders (`ReligionLoader`, `ProvinceLoader`) parse JSON fixtures from `data/` (e.g. `provinces_historical.json` — 19 provinces with hand-authored `position{x,y}` for map rendering).
- **Engine constants are tunable knobs** in each manager (`DiplomacyManager.ALLIANCE_PRESTIGE_COST`, `MISSIONARIES_EXCLUSIVITY_BLOCK`, etc.). Tests and UI **reference these constants directly** rather than hardcoding values — when thresholds shift, the dependent code stays correct.

### UI architecture

- **`MainShell`** (`scripts/ui/MainShell.gd` + `.tscn`) is the root Control. Contains `Header` (player info + End Turn) + `TabBar` + 4 tabs in `ContentArea`: `MapTab` (Plan 09), `FaithTab` (Plan 10), `WorldTab` (diplomacy, Plan 08), `FactionsTab` (Plan 11). Tab IDs are `"map" / "faith" / "world" / "factions"`. Tab visibility flips via `_on_tab_changed`.
- **Cross-tab navigation:** `MapTab` emits `navigate_to_diplomacy(religion_id)` → MainShell switches tab to `"world"` and calls `WorldTab.preselect_religion(id)`.
- **Refresh model:** every component has `bind_state(state)` and `refresh()`. After engine mutations, the chain `state_changed` signal → `MainShell.refresh()` → tab refresh causes a full rerender (no dirty-tracking). MapTab's `ProvinceDetailPanel` additionally refreshes itself on `war_declared` / `missionaries_sent` for immediate feedback.
- **Identifier language:** all code identifiers (class names, file names, variables, signal names, religion/trait/faction/doctrine IDs) are English. Polish appears only in user-facing strings (`Label.text`, `display_name` in JSON), comments, commit messages, and `docs/` specs/plans.
- **End-of-game flow:** `MainShell` instancjonuje `GameOverDialog` (scripts/ui/dialogs/) gdy `state.game_outcome != null` (gra wygrana) lub gracz dostał `defeated_at_turn != -1` (Plan 12). Przycisk End Turn dezaktywuje się przy game_outcome oraz gdy otwarte jest okienko decyzji wojennej (`WarDecisionDialog`). Plan 13 (`docs/superpowers/specs/13-victory-extensions-design.md`) rozszerza Plan 12 o D3 schizma totalna (3 frakcje w fazie 3 przez 2 tury) i 3 unikalne warunki wygranej: Reformacja Apostolska (Chrześcijaństwo Zachodnie), Dharmiczna Trwałość (Hinduizm), Środkowa Droga Globalna (Buddyzm). Plan 14 (`docs/superpowers/specs/14-coptic-citadel-design.md`) dodaje unikalny warunek "Cytadela Pustelnicza" dla Koptyjskiego Kościoła + 4 nowe prowincje (aleksandria, abisynia, libia, karthago). Plan 15 (`docs/superpowers/specs/15-ghost-edges-cleanup-design.md`) zamyka 3 pozostałe ghost edges przez dodanie prowincji jemen, italia_polnocna, tracja. Plan 16 (`docs/superpowers/specs/16-arabian-submission-design.md`) dodaje unikalny warunek "Przyjęcie Islamu" dla Religii Arabskich (doktrynalna mimikra profilu islamskiego: A≥65, B≥60, C≤35, D≥70 + mekka + 3 frakcje, przez 15 tur). Plan 17 (`docs/superpowers/specs/17-slavic-sacred-groves-design.md`) dodaje 7 prowincji Slavic heartland (arkona, gnieszno, morawy, panonia, gardariki, nowogrod, kijow) i unikalny warunek "Ziemia Świętych Gajów" dla Religii Słowiańskich (kontrola wszystkich 7 + A≤30, B≤30 przez 20 tur) — mapa ma teraz 26 prowincji. Plan 18 (`docs/superpowers/specs/18-npc-doctrine-ai-design.md`) — pierwsza implementacja AI: NPC religie dispatchują scholarów i auto-resolve ideas via faction-weighted heuristic. Nowa klasa `AIManager` (stateless, RefCounted, RNG injection dla testów). `TurnManager` ma `set_ai_override` setter dla test isolation. Plan 19 (`docs/superpowers/specs/19-war-ai-attack-design.md`) — pierwsza war AI: NPC atakujący wykonują `attack_province` per turn (cel musi graniczyć z atakującym — sąsiedztwo jest wymagane od spec 23). Brak NPC declarations/peace (Plan 20+). Plan 20 (`docs/superpowers/specs/20-war-ai-declare-peace-design.md`) — NPC proaktywnie deklarują wojny (tension >= 70 + pełne guards) i oferują pokój kontekstowo (attacker: contested OR weariness > 70; defender: weariness > 60). NPC rozstrzyga swoje klęski od spec 23 (`TurnManager._npc_resolve_defeats`); smart CB + forced_council — Plan 21+. Plan 21 (`docs/superpowers/specs/21-trust-bootstrap-design.md`) — bootstrap `theological_trust` przez asymetryczny drift do per-pair `affinity` (3-tier: same=35, related=20, cross=5, Iranian-bridge model). Religia ma nowe pole `religious_family` (4 rodziny: abrahamic, iranian, dharmic, pagan). Drift +0.5/turn aplikowany w `_process_diplomacy`. Bootstrap odblokowuje misjonarzy (>30) organicznie po ~70 turach dla same-family; suzerainty (>40) i sobór (>60) wymagają nadal player action. Plan 22 (`docs/superpowers/specs/22-economic-cooperation-bootstrap-design.md`) — bootstrap `economic_cooperation` przez asymetryczny drift do per-pair geographic affinity (3-tier z liczby par sąsiadujących prowincji: strong border 3+ → 30, limited 1-2 → 15, no contact → 5). Drift +0.5/turn aplikowany w `_process_diplomacy` **wewnątrz war guard** (różnica od Plan 21 trust drift, który pozostaje poza war guard — handel rozpada się podczas wojny, dogmat nie). Bootstrap aktywuje econ-path do alliance threshold (60) jako realny budżet (po suzerainty: 30+20=50), ale sojusz wciąż wymaga player elevation.
- **Map rendering** (`scripts/ui/map/`) uses a node graph: `MapView` is a Control container with two child Control layers (EdgesLayer / NodesLayer, `mouse_filter` IGNORE/PASS). Each `ProvinceNode` is a Polygon2D + Line2D outline + Label + transparent Button "ClickArea" (size: `UIConstants.MAP_NODE_SIZE`). `MapView` scales `MapContent` to fit the available area; node positions are projected in `MapView._spawn_node` (with a few hand nudges per province). Edges are `Line2D` between province centroids. **Note:** `ProvinceNode` extends `Control` (not Node2D) so it nests cleanly inside MapView's Control hierarchy — putting Controls inside Node2D breaks input routing.

### Project conventions

- **Indentation: tabs** (normalized 2026-06-07 in commit `1ceecdf`). Godot editor defaults to tabs; mixing with spaces causes editor reformatting churn.
- **`class_name` on every UI script** so scenes can type-hint instances.
- **`unique_name_in_owner = true` + `%Name` resolution** for all named child nodes — never use string paths like `get_node("VBox/Header/Label")`.
- **Setters guard with `is_inside_tree()`** before touching `@onready` vars (e.g. `set_province`, `bind_state`). Cache args and re-apply in `_ready()` if needed (pattern: `RelationListItem.gd`, `PressureRow.gd`).
- **Signals use `emit_signal("name", args)`** (string form) rather than `name.emit(args)` — established convention across all UI files.
- **No `Date.now()` / `Math.random()` in tests** when reproducibility matters — pass timestamps or seeds explicitly. Standard for engine tests in this repo.

### Spec-driven workflow

`docs/superpowers/specs/` holds design specs (numbered 01-09: doctrine, war, diplomacy, map, religion profiles, UI, vassalage, diplomacy-war bridge, diplomacy UI). `docs/superpowers/plans/` holds TDD implementation plans (01-09) that decompose specs into bite-sized tasks. Plans drive the **superpowers:writing-plans** and **superpowers:subagent-driven-development** skills — each task in a plan is a discrete TDD cycle (failing test → minimal impl → verify pass → commit), reviewed by spec-compliance + code-quality subagents before being marked complete.

When implementing a new feature, the workflow is: spec → plan → per-task TDD via subagents. Don't shortcut by writing implementation before tests, and don't pollute commits with multiple tasks.

Spec 23: etap jest ukończony dopiero, gdy mechaniki da się użyć z UI w prawdziwej grze. Napięcie frakcji liczone względem `baseline_axes`; w grze 7 religii z prowincjami. Edykt ±5 i sobór ±10 z zakładki Wiara, jedna akcja na turę; w każdej z 7 religii startowych każdy kierunek zmiany ma przeciwną frakcję. Wojna gracza (etap 3): bramki `WarManager.declare_block_reason` / `attack_block_reason` / `peace_block_reason` są wspólne dla UI, gracza i NPC; jedna wojna na parę religii; pokój traktatowy wymaga zgody (`propose_peace`), wyjątkiem jest klęska przy zmęczeniu 90; propozycje NPC do gracza czekają w `GameState.pending_peace_offers` na odpowiedź w okienku. Sojusz, wasalstwo, wspólna koalicja i wyczerpanie którejkolwiek strony wykluczają wypowiedzenie wojny. Etap 3b: `holy_land` i `zoroastrianism_renaissance` wymagają 20 kolejnych tur; liczniki Cytadeli Pustelniczej i Ziemi Świętych Gajów rosną dopiero z flagą `Religion.homeland_secured` (wygrana wojna albo zdobyta prowincja). Do etapu 5 Rewanż jest dla gracza nieosiągalny (brak interdyktów NPC). Etap 3c: postęp zwycięstw w nagłówku pochodzi z `VictoryManager.victory_progress_list` (tabela `VICTORY_COUNTERS`). Wpis z warunkiem teraz niespełnionym zostaje na liście (`condition_met = false`), za wpisami ze spełnionym. Nowy licznik trzeba dopisać: do tej tabeli (ze stałą progu), do wartości domyślnych `victory_progress` w `update_counters`, do `_condition_met`, `victory_rule`, ewaluatora (`evaluate_universal_victory` / `evaluate_unique_victory`) i `GameOverDialog.REASON_LABELS`. Etap 4: `DoctrineManager.generate_idea(odbiorca, źródło)` przesuwa odbiorcę w stronę źródła i służy też za prognozę w UI; w słowniku misji uczonych `from_religion_id` to wysyłający, czyli odbiorca. Bramka `scholar_block_reason` jest wspólna dla gracza i NPC; idee uczonych i misjonarzy dostarcza `TurnManager._deliver_idea`, a gracz rozstrzyga je przez `decide_idea`. Etap 5a: `PreacherManager` trzyma reguły kaznodziejów, nawrócenia i obrony, wspólne dla gracza i NPC (`block_reason`, `react_block_reason`). Rozliczenie idzie po schizmach, żeby prognoza `will_split_next_turn` była prawdziwa. Właściciela prowincji w trakcie gry zmienia tylko `Province.change_owner`. Relacje startowe wczytuje `RelationLoader` ze `StartMenu`; `GameState.initialize` ich nie tworzy. Przez `TurnManager.NPC_GRACE_TURNS` tur NPC nie zaczynają wojen ani misji; religia zaatakowana przez gracza (`GameState.provoked_by_player`) może, ale tylko przeciw niemu. NPC broni zagrożonej prowincji z szansą `AIManager.AI_REACT_CHANCE` na turę. Nowe zdarzenie w podsumowaniu tury: `GameState.record_event` plus tekst w `TurnSummary`.
