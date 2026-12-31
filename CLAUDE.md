# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

**religion-manager** — turn-based strategy game about the evolution of religions in the 7th century (7 playable, the ones with provinces; data has 12). Doctrine axes (Dogmatism/Hierarchy/Syncretism/Transcendence), diplomacy (alliances, councils, interdicts, missionaries, vassalage, coalitions), war (casus belli, crusades/jihads), factions, schisms. Built in **Godot 4.8** with **GDScript 2.0**.

User-facing text, comments, commit messages, and specs are in **Polish**. Code identifiers are English.

## Commands

Test runner (GUT — Godot Unit Testing addon at `addons/gut/`):

```bash
# Full suite (currently 2149 tests)
godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit

# Single test file (use res:// absolute path; z -gdir ruszyłby cały katalog)
godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gtest=res://tests/ui/test_map_view.gd -gexit

# Subdirectory only
godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests/engine -gexit
```

No build step — Godot loads from source. Run the editor with `godot --path .` if scenes need re-importing.

### Class cache caveat

Godot resolves `class_name` declarations via `.godot/global_script_class_cache.cfg`, which is gitignored. **After creating a new `class_name` script, headless test runs may fail with "Could not find type X" until the cache is regenerated** — open the project once in the Godot editor (or run `godot --headless --path . --quit`) to refresh it.

## Architecture

### Single source of truth: GameState autoload

`scripts/engine/GameState.gd` is registered as an autoload in `project.godot` (`GameState`). Holds all mutable game data: `current_turn`, `player_religion_id`, `province_graph`, religions dict, `active_wars`, `relations`, `active_coalitions`, `missionary_missions`, `pending_defeat_events`, `pending_peace_offers`, `pending_support_calls`, `pending_coalition_invites`. The UI **only reads** GameState; mutations go through manager classes.

Drugi autoload to `Sounds` (`scripts/ui/Sounds.gd`): efekty dźwiękowe, które trwają przez zmianę sceny.

### Stateless Manager pattern

The engine layer is split into **data classes** (resources/data containers — `Religion`, `Province`, `Faction`, `War`, `RelationState`, `Coalition`, `MissionaryMission`, `Idea`, `DefeatEvent`, `PeaceOffer`, `PreacherMission`, `ProvinceGraph`) and **stateless Manager classes** (`TurnManager`, `WarManager`, `DiplomacyManager`, `DoctrineManager`, `SchismManager`, `VictoryManager`, `PreacherManager`, `ProposalManager`, `SupportManager`, `CoalitionManager`, `TraitManager`, `OwnActionManager`, `DoctrineEffects`, `LandManager`, `DisasterManager`, `PrayerManager`, `CultureManager`, `AidManager`, `SaveManager`). Managers extend `RefCounted`, hold no state, and are instantiated per call (`var wm := WarManager.new()`). They take `state: Node` (GameState) as their first parameter and mutate it (`TraitManager` and `DoctrineEffects` only read).

- `TurnManager.process_turn(state)` rozlicza turę w stałej kolejności; pełna lista kroków jest w `scripts/engine/CLAUDE.md`.
- **Engine constants are tunable knobs** in each manager (`DiplomacyManager.ALLIANCE_PRESTIGE_COST`, `MISSIONARIES_EXCLUSIVITY_BLOCK`, etc.). Tests and UI **reference these constants directly** rather than hardcoding values — when thresholds shift, the dependent code stays correct.

### Szczegóły w podkatalogach

**Przed zmianą przeczytaj plik, którego zakres obejmuje** (narzędzia inne niż Read mogą go nie wczytać same):

- `scripts/engine/CLAUDE.md`: reguły gry według etapów speca 23. Zakres: `scripts/engine/`, `tests/engine/`, `data/provinces_historical.json`, `data/religions_historical.json`, `data/relations_historical.json` oraz teksty UI o akcjach, cechach, zdarzeniach i powodach blokad;
- `scripts/ui/CLAUDE.md`: okna, klawiatura, blokada kliknięć, motywy, koniec gry. Zakres: `scripts/ui/`, `scenes/`, `assets/ui/`, `tests/ui/`;
- `scripts/ui/map/CLAUDE.md`: mapa, warstwy, ludziki, geometria. Zakres: `scripts/ui/map/`, `tools/map/`, `data/map_geometry.json`, sąsiedztwo prowincji, ekran wyboru religii (`StartMenu`) i nowa religia w grze.

Nową regułę dopisuj do pliku najbliżej kodu, nie tutaj.

### Project conventions

- **Indentation: tabs** (normalized 2026-06-07 in commit `1ceecdf`). Godot editor defaults to tabs; mixing with spaces causes editor reformatting churn.
- **Identifier language:** all code identifiers (class names, file names, variables, signal names, religion/trait/faction/doctrine IDs) are English. Polish appears only in user-facing strings (`Label.text`, `display_name` in JSON), comments, commit messages, and `docs/` specs/plans.
- **`class_name` on every UI script** so scenes can type-hint instances.
- **`unique_name_in_owner = true` + `%Name` resolution** for all named child nodes — never use string paths like `get_node("VBox/Header/Label")`.
- **Setters guard with `is_inside_tree()`** before touching `@onready` vars (e.g. `set_province`, `bind_state`). Cache args and re-apply in `_ready()` if needed (pattern: `RelationListItem.gd`, `PressureRow.gd`).
- **Signals use `emit_signal("name", args)`** (string form) rather than `name.emit(args)` — established convention across all UI files.
- **No `Date.now()` / `Math.random()` in tests** when reproducibility matters — pass timestamps or seeds explicitly. Standard for engine tests in this repo.

### Spec-driven workflow

`docs/superpowers/specs/` holds design specs (numbered 01-09: doctrine, war, diplomacy, map, religion profiles, UI, vassalage, diplomacy-war bridge, diplomacy UI). `docs/superpowers/plans/` holds TDD implementation plans (01-09) that decompose specs into bite-sized tasks. Plans drive the **superpowers:writing-plans** and **superpowers:subagent-driven-development** skills — each task in a plan is a discrete TDD cycle (failing test → minimal impl → verify pass → commit), reviewed by spec-compliance + code-quality subagents before being marked complete.

When implementing a new feature, the workflow is: spec → plan → per-task TDD via subagents. Don't shortcut by writing implementation before tests, and don't pollute commits with multiple tasks. Od etapu 9 (decyzja użytkownika, 2026-12-29): plan opisuje cel, zasady i testy zamiast całego kodu, a drobna zmiana bez nowych zasad gry nie potrzebuje specu ani planu, tylko testów i jednej recenzji na końcu. Etap jest ukończony dopiero, gdy mechaniki da się użyć z UI w prawdziwej grze.
