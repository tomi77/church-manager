# Etap 8b: własne akcje religii — plan wdrożenia

> **For Claude:** REQUIRED: Use superpowers:subagent-driven-development (if subagents available) or superpowers:executing-plans to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Każda z 7 religii ma jedną własną akcję, z kosztem i przerwą, dostępną dla gracza z UI i używaną przez NPC.

**Architecture:** Bezstanowy `OwnActionManager` ma wspólną bramkę `block_reason` i jedną drogę wykonania `use`. Sobór cesarski jest trzecim rodzajem akcji w `DoctrineManager`, a Ojciec Pustyni wariantem misji w `PreacherManager`. `AIManager` wybiera powód i cel, `TurnManager` wykonuje akcje NPC na początku rozliczenia. Teksty są w `UIConstants.ACTION_INFO` i `OwnActionTexts`.

**Tech Stack:** Godot 4.8, GDScript 2.0, GUT.

**Spec:** `docs/superpowers/specs/23-playable-core-design.md`, sekcje „8b: …”. Gałąź: `spec-23-stage-8b`.

## Założenia (przyjęte przez użytkownika 2026-12-28)

1. **Koszt Wezwania Ummy nie osłabia armii.** Siła armii zależy też od prestiżu, więc bez tego wydane 20 prestiżu przy małym zapasie odbierałoby więcej niż daje premia (przy 50 prestiżu siła spadała o 18%). Dopóki premia działa, armia liczy się tak, jakby ten prestiż nadal był. Koszt i premia zostają zgodne ze specem.
2. **Sobór cesarski ma przycisk obok edyktu i zwykłego soboru,** a nie na karcie akcji, bo wymaga tej samej osi i kierunku. Karta tylko tam odsyła.
3. **Akcje NPC działają na początku rozliczenia tury,** zanim policzy się presja i bitwy. Dzięki temu premie na 5 tur trwają u NPC tyle samo co u gracza.
4. **Sobór cesarski NPC jest bardzo rzadki:** 3 razy na 70 partii. Osie Bizancjum rzadko odchodzą o 10 od początkowych, a NPC rezygnuje też, gdy sobór podniósłby napięcie którejś frakcji do 65. Do strojenia w etapie 9.
5. **Święto Kupały wymaga jakiegokolwiek napięcia,** legat zaufania poniżej 100, a targ sąsiada, z którym współpraca może jeszcze wzrosnąć. Inaczej prestiż przepadłby bez skutku.
6. **NPC nie chroni Świętym Ogniem swojej ostatniej prowincji,** bo i tak nie da się jej nawrócić. Gracz może.
7. **Karta wyboru religii ma ikonę obok nazwy** i nie podaje kosztu akcji. Inaczej nie mieści się w oknie 1280x720. Koszt jest na karcie w zakładce Wiara.
8. **W podsumowaniu tury widać tylko akcje, które dotyczą gracza:** legata, targ, Wezwanie Ummy przeciwnika w wojnie, mnicha i ogień, który usunął presję gracza.
9. **NPC nie wysyłają kaznodziejów ani mnichów do prowincji chronionej ogniem.** Graczowi wolno, ale panel uprzedza, przez ile tur nic nie dadzą.

## Pomiar prototypu (70 biernych partii, 7 religii × 10 ziaren)

| | przed | wszystkie akcje | sam Święty Ogień |
|---|---|---|---|
| mediana końca (najkrótsza, najdłuższa) | 58,5 (48, 153) | 57,5 (47, 200) | 58 (48, 162) |
| wygrane: Zoroastryzm / Koptowie / Słowianie | 20 / 22 / 15 | 26 / 15 / 15 | 26 / 19 / 15 |
| wygrane: Bizancjum / Religie Arabskie / Zachód / islam | 5 / 7 / 0 / 1 | 11 / 3 / 0 / 0 | 5 / 5 / 0 / 0 |
| wojny na partię | 6,6 | 5,8 | 6,1 |
| sojusze na partię | 4,7 | 6,4 | 4,5 |

Użycia akcji przez NPC we wszystkich 70 partiach: targ 225, mnich 165, legat 125, Wezwanie Ummy 48, Święty Ogień 45, Święto Kupały 39, Sobór cesarski 3. Cztery partie trwały do limitu 200 tur (przed zmianą żadna). Żadna akcja nie psuje rozgrywki; balans zostaje do etapu 9.

## Zasady

- Wcięcia: tabulatory. Identyfikatory po angielsku, teksty i komentarze po polsku.
- Diffy nakładaj ręcznie albo przez `git apply`. Linie kontekstu pochodzą z gałęzi `spec-23-stage-8b`.
- Nie zmieniaj liczb balansu.

Pełny zestaw testów (6 procesów naraz, ok. 40 s):

```bash
L=/tmp/s8b-gut; mkdir -p /tmp/s8b-gut; find $L -name '*.log' -delete; find tests/ui -name 'test_*.gd' | sort | sed 's|^|res://|' > $L/ui.txt; (godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests/engine -gexit > $L/engine.log 2>&1 & for i in 0 1 2 3 4; do T=$(awk "NR%5==$i" $L/ui.txt | paste -sd, -); godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gexit "-gtest=$T" > $L/ui$i.log 2>&1 & done; wait); grep -hE 'SCRIPT ERROR|Parse Error|Failed\]' $L/*.log | sort | uniq -c; cat $L/*.log | awk '/^Scripts/{s+=$2} /^Tests/{t+=$2} /^Passing Tests/{p+=$3} END{print "SUMA skrypty",s,"testy",t,"przechodzi",p}'
```

## Zadania

### Task 1: reguły siedmiu akcji

Nowy `OwnActionManager`, pola w `Religion`, `Province` i `PreacherMission`, trzeci rodzaj soboru i misja z zasięgiem 3 kroków. Po utworzeniu pliku z `class_name` odśwież pamięć klas: `godot --headless --path . --import`.

**Files:**
- Modify: `data/religions_historical.json`
- Modify: `scripts/engine/DoctrineManager.gd`
- Create: `scripts/engine/OwnActionManager.gd`
- Modify: `scripts/engine/PreacherManager.gd`
- Modify: `scripts/engine/PreacherMission.gd`
- Modify: `scripts/engine/Province.gd`
- Modify: `scripts/engine/ProvinceGraph.gd`
- Modify: `scripts/engine/Religion.gd`
- Modify: `scripts/engine/ReligionLoader.gd`
- Modify: `scripts/engine/TurnManager.gd`
- Modify: `scripts/engine/WarManager.gd`
- Create: `tests/engine/test_own_actions.gd`

- [ ] **Step 1: Testy**

````diff
diff --git a/tests/engine/test_own_actions.gd b/tests/engine/test_own_actions.gd
new file mode 100644
index 0000000..12b9683
--- /dev/null
+++ b/tests/engine/test_own_actions.gd
@@ -0,0 +1,338 @@
+extends GutTest
+
+const GameStateScript := preload("res://scripts/engine/GameState.gd")
+const ISLAM := "islam"
+const EAST := "eastern_christianity"
+const WEST := "western_christianity"
+const ZORO := "zoroastrianism"
+const COPTS := "coptic_christianity"
+const ARABS := "arabian_paganism"
+const SLAVS := "slavic_paganism"
+
+var actions := OwnActionManager.new()
+var dm := DiplomacyManager.new()
+var pm := PreacherManager.new()
+
+func _state(player_id: String = ISLAM) -> Node:
+	var gs: Node = autofree(GameStateScript.new())
+	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
+	gs.initialize(player_id, ReligionLoader.with_provinces(
+		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
+	for religion: Religion in gs.all_religions():
+		religion.prestige = 200
+	return gs
+
+func _province(gs: Node, id: String) -> Province:
+	return gs.province_graph.get_province(id)
+
+func _war(gs: Node, attacker_id: String, defender_id: String) -> War:
+	var war := War.new()
+	war.attacker_id = attacker_id
+	war.defender_id = defender_id
+	war.state = "BATTLING"
+	gs.active_wars.append(war)
+	return war
+
+# === Wspólne ===
+
+func test_every_playable_religion_has_its_own_action() -> void:
+	var gs := _state()
+	var seen: Array[String] = []
+	for id: String in VictoryManager.UNIQUE_VICTORIES:
+		var action_id: String = gs.get_religion(id).action_id
+		assert_true(OwnActionManager.COSTS.has(action_id) and OwnActionManager.COOLDOWNS.has(action_id), id)
+		assert_false(seen.has(action_id), id)
+		seen.append(action_id)
+	assert_eq(seen.size(), OwnActionManager.COSTS.size())
+
+func test_schism_religion_has_no_action() -> void:
+	var gs := _state()
+	var east: Religion = gs.get_religion(EAST)
+	var born := SchismManager.new().trigger_schism(east.dominant_faction(), east, gs)
+	assert_eq(actions.block_reason(gs, born), "no_action")
+	assert_false(actions.use(gs, born))
+
+func test_action_costs_prestige_and_comes_back_after_the_break() -> void:
+	var gs := _state()
+	gs.current_turn = 10
+	var slavs: Religion = gs.get_religion(SLAVS)
+	assert_true(actions.use(gs, slavs))
+	assert_eq(slavs.prestige, 200 - OwnActionManager.COSTS[slavs.action_id])
+	var pause: int = OwnActionManager.COOLDOWNS[slavs.action_id]
+	assert_eq(actions.cooldown_left(gs, slavs), pause)
+	gs.current_turn = 10 + pause - 1
+	assert_eq(actions.block_reason(gs, slavs), "cooldown")
+	assert_false(actions.use(gs, slavs))
+	gs.current_turn = 10 + pause
+	assert_eq(actions.block_reason(gs, slavs), "")
+
+func test_common_blocks() -> void:
+	var gs := _state()
+	var slavs: Religion = gs.get_religion(SLAVS)
+	slavs.prestige = actions.cost(slavs) - 1
+	assert_eq(actions.block_reason(gs, slavs), "prestige")
+	slavs.prestige = 200
+	slavs.defeated_at_turn = 3
+	assert_eq(actions.block_reason(gs, slavs), "game_over")
+	slavs.defeated_at_turn = -1
+	gs.game_outcome = GameOutcome.new()
+	assert_eq(actions.block_reason(gs, slavs), "game_over")
+
+# === Islam ===
+
+func test_umma_call_strengthens_the_army_for_a_few_turns() -> void:
+	var gs := _state()
+	var islam: Religion = gs.get_religion(ISLAM)
+	var war := _war(gs, ISLAM, ZORO)
+	var wm := WarManager.new()
+	var chance := wm.win_chance(war, ISLAM, "persepolis", gs)
+	var target := _province(gs, "persepolis")
+	islam.prestige = 50
+	var before := wm.compute_army_strength(islam, target, war, gs)
+	assert_true(actions.use(gs, islam))
+	assert_almost_eq(wm.compute_army_strength(islam, target, war, gs) / before, 1.0 + OwnActionManager.UMMA_ARMY_BONUS, 0.001,
+		"koszt nie osłabia armii, także przy małym prestiżu")
+	islam.prestige = 200 - OwnActionManager.COSTS[OwnActionManager.UMMA_CALL]
+	var strong := wm.compute_army_strength(islam, target, war, gs)
+	assert_gt(wm.win_chance(war, ISLAM, "persepolis", gs), chance)
+	gs.current_turn += OwnActionManager.UMMA_TURNS - 1
+	assert_eq(wm.compute_army_strength(islam, target, war, gs), strong, "ostatnia tura premii")
+	gs.current_turn += 1
+	islam.prestige = 200
+	assert_almost_eq(strong / wm.compute_army_strength(islam, target, war, gs), 1.0 + OwnActionManager.UMMA_ARMY_BONUS, 0.001)
+
+func test_umma_call_is_reported_to_every_opponent() -> void:
+	var gs := _state()
+	_war(gs, ISLAM, ZORO)
+	_war(gs, EAST, ISLAM)
+	_war(gs, EAST, ZORO)
+	actions.use(gs, gs.get_religion(ISLAM))
+	assert_eq(gs.turn_events.map(func(e: Dictionary) -> Array: return [e["kind"], e["from_id"], e["to_id"]]),
+		[["umma_call", ISLAM, ZORO], ["umma_call", ISLAM, EAST]])
+
+func test_umma_call_is_reported_to_the_enemy_of_a_supported_side() -> void:
+	var gs := _state()
+	var war := _war(gs, EAST, ZORO)
+	war.coalition_supporters[ISLAM] = ZORO
+	actions.use(gs, gs.get_religion(ISLAM))
+	assert_eq(gs.turn_events.map(func(e: Dictionary) -> String: return e["to_id"]), [EAST])
+
+# === Chrześcijaństwo Wschodnie ===
+
+func _imperial(gs: Node, axis: String, direction: int) -> bool:
+	return DoctrineManager.new().perform(gs, gs.get_religion(EAST), DoctrineManager.ACTION_IMPERIAL_COUNCIL, axis, direction)
+
+func test_imperial_council_is_free_and_angers_the_losers_twice_as_much() -> void:
+	var gs := _state()
+	var east: Religion = gs.get_religion(EAST)
+	var pref: Dictionary = east.dominant_faction().axis_preferences[0]
+	var axis: String = pref["axis"]
+	var before := east.get_axis(axis)
+	for faction: Faction in east.factions:
+		faction.tension = 20.0
+	var preview := DoctrineManager.new().preview(east, DoctrineManager.ACTION_IMPERIAL_COUNCIL, axis, -pref["direction"])
+	assert_true(_imperial(gs, axis, -pref["direction"]))
+	assert_eq(east.prestige, 200)
+	assert_eq(east.get_axis(axis), before - DoctrineManager.COUNCIL_MAX_DELTA * pref["direction"])
+	var losers := 0
+	for entry: Dictionary in preview:
+		var faction: Faction = entry["faction"]
+		assert_eq(faction.tension, entry["tension_after"], "prognoza = skutek")
+		assert_eq(faction.tension, 20.0 + (DoctrineManager.IMPERIAL_ANGERED_TENSION if entry["angered"] \
+				else DoctrineManager.FACTION_TENSION_FROM_SOBOR))
+		losers += int(entry["angered"])
+	assert_between(losers, 1, east.factions.size() - 1)
+
+func test_imperial_council_takes_the_doctrine_action_of_the_turn() -> void:
+	var gs := _state()
+	var east: Religion = gs.get_religion(EAST)
+	var doctrine := DoctrineManager.new()
+	assert_true(_imperial(gs, "A", -1))
+	assert_eq(doctrine.block_reason(gs, east, DoctrineManager.ACTION_EDICT, "B", -1), "used")
+	gs.current_turn += 1
+	assert_eq(doctrine.block_reason(gs, east, DoctrineManager.ACTION_IMPERIAL_COUNCIL, "B", -1), "cooldown")
+	assert_eq(doctrine.block_reason(gs, east, DoctrineManager.ACTION_COUNCIL, "B", -1), "")
+	gs.current_turn = 1 + OwnActionManager.COOLDOWNS[OwnActionManager.IMPERIAL_COUNCIL]
+	assert_eq(doctrine.block_reason(gs, east, DoctrineManager.ACTION_IMPERIAL_COUNCIL, "B", -1), "")
+
+func test_only_the_east_holds_an_imperial_council() -> void:
+	var gs := _state()
+	assert_eq(DoctrineManager.new().block_reason(gs, gs.get_religion(WEST), DoctrineManager.ACTION_IMPERIAL_COUNCIL, "A", 1), "no_action")
+	assert_false(actions.use(gs, gs.get_religion(EAST)), "bez osi się nie da")
+	assert_eq(gs.get_religion(EAST).action_ready_turn, 0)
+
+# === Chrześcijaństwo Zachodnie ===
+
+func test_legate_raises_trust() -> void:
+	var gs := _state()
+	var west: Religion = gs.get_religion(WEST)
+	var rel := dm.get_or_create_relation(gs, WEST, COPTS)
+	rel.theological_trust = 30.0
+	assert_true(actions.use(gs, west, COPTS))
+	assert_eq(rel.theological_trust, 30.0 + OwnActionManager.LEGATE_TRUST)
+	assert_eq(gs.turn_events[-1]["kind"], "legate_sent")
+	assert_eq(gs.turn_events[-1]["amount"], int(OwnActionManager.LEGATE_TRUST))
+
+func test_legate_blocks() -> void:
+	var gs := _state()
+	var west: Religion = gs.get_religion(WEST)
+	assert_eq(actions.block_reason(gs, west), "invalid")
+	assert_eq(actions.block_reason(gs, west, WEST), "invalid")
+	var rel := dm.get_or_create_relation(gs, WEST, COPTS)
+	rel.theological_trust = 95.0
+	assert_eq(actions.legate_trust(gs, west, COPTS), 100.0)
+	rel.theological_trust = 100.0
+	assert_eq(actions.block_reason(gs, west, COPTS), "full")
+	_war(gs, COPTS, WEST)
+	assert_eq(actions.block_reason(gs, west, COPTS), "at_war")
+	gs.get_religion(EAST).defeated_at_turn = 2
+	assert_eq(actions.block_reason(gs, west, EAST), "target_defeated")
+
+# === Zoroastryzm ===
+
+func test_sacred_fire_clears_foreign_pressure_and_keeps_it_out() -> void:
+	var gs := _state(COPTS)
+	var province := _province(gs, "persepolis")
+	province.pressure = {ZORO: 60.0, ISLAM: 90.0, "judaism": 10.0}
+	province.conversion_turns = {ISLAM: 2}
+	var mission := PreacherMission.new()
+	mission.source_id = ISLAM
+	mission.province_id = "persepolis"
+	mission.turns_remaining = 20
+	gs.preacher_missions.append(mission)
+	assert_true(actions.use(gs, gs.get_religion(ZORO), "persepolis"))
+	assert_eq(province.pressure, {ZORO: 60.0, ISLAM: 0.0, "judaism": 0.0})
+	assert_true(province.conversion_turns.is_empty())
+	assert_eq(gs.turn_events.size(), 1, "tylko religie w grze")
+	assert_eq(gs.turn_events[0]["to_id"], ISLAM)
+	var tm := TurnManager.new()
+	var ai := AIManager.new()
+	for i in OwnActionManager.FIRE_TURNS:
+		tm._apply_passive_pressure(gs)
+		pm.process(gs, ai)
+		assert_eq(province.get_pressure(ISLAM), 0.0, "tura %d" % (i + 1))
+		gs.advance_turn()
+	assert_true(gs.preacher_missions.has(mission), "kaznodzieje zostają")
+	tm._apply_passive_pressure(gs)
+	pm.process(gs, ai)
+	assert_gt(province.get_pressure(ISLAM), PreacherManager.PRESSURE_PER_TURN - 1.0)
+
+func test_sacred_fire_burns_only_at_home_and_dies_with_a_new_owner() -> void:
+	var gs := _state()
+	var zoro: Religion = gs.get_religion(ZORO)
+	for id: String in ["", "mekka"]:
+		assert_eq(actions.block_reason(gs, zoro, id), "not_own")
+	actions.use(gs, zoro, "persepolis")
+	assert_true(_province(gs, "persepolis").is_protected(gs.current_turn))
+	_province(gs, "persepolis").change_owner(ISLAM)
+	assert_false(_province(gs, "persepolis").is_protected(gs.current_turn))
+
+# === Koptyjski Kościół ===
+
+func test_distance_in_steps() -> void:
+	var gs := _state()
+	var graph: ProvinceGraph = gs.province_graph
+	for province: Province in graph.all_provinces():
+		assert_eq(graph.is_within(COPTS, province.id, 0), province.owner == COPTS, province.id)
+		assert_eq(graph.is_within(COPTS, province.id, 1),
+			province.owner == COPTS or WarManager.new().borders_province(COPTS, province.id, gs), province.id)
+	assert_false(graph.is_within(COPTS, "nowogrod", OwnActionManager.FATHER_RANGE))
+
+func test_desert_father_reaches_beyond_the_border_and_the_mission_limit() -> void:
+	var gs := _state(COPTS)
+	var copts: Religion = gs.get_religion(COPTS)
+	var graph: ProvinceGraph = gs.province_graph
+	var far := ""
+	for province: Province in graph.all_provinces():
+		if graph.is_within(COPTS, province.id, 3) and not graph.is_within(COPTS, province.id, 2) \
+				and not pm.is_last_province(gs, province):
+			far = province.id
+	assert_ne(far, "")
+	assert_eq(pm.block_reason(gs, COPTS, far), "not_adjacent")
+	var near: Array = graph.all_provinces().filter(func(p: Province) -> bool: return pm.block_reason(gs, COPTS, p.id) == "")
+	for i in PreacherManager.MAX_PLAYER_MISSIONS:
+		assert_true(pm.dispatch(gs, COPTS, near[i].id))
+	copts.prestige = 200
+	var rel := dm.get_or_create_relation(gs, COPTS, _province(gs, far).owner)
+	var tension := rel.military_tension
+	assert_true(actions.use(gs, copts, far))
+	assert_eq(copts.prestige, 200 - OwnActionManager.COSTS[OwnActionManager.DESERT_FATHER], "bez kosztu zwykłej misji")
+	var mission := pm.mission_of(gs, COPTS, far)
+	assert_eq(mission.turns_remaining, PreacherManager.MISSION_TURNS)
+	assert_eq(gs.turn_events[-1]["kind"], "preachers_sent")
+	assert_true(gs.provoked_by_player.has(_province(gs, far).owner))
+	assert_eq(rel.military_tension, tension + PreacherManager.SEND_TENSION)
+
+func test_desert_father_does_not_use_up_the_mission_limit() -> void:
+	var gs := _state(ISLAM)
+	assert_true(actions.use(gs, gs.get_religion(COPTS), "jerozolima"))
+	assert_eq(pm.block_reason(gs, COPTS, "abisynia"), "own" if _province(gs, "abisynia").owner == COPTS else "")
+	var allowed: Array = gs.province_graph.all_provinces().filter(
+		func(p: Province) -> bool: return pm.block_reason(gs, COPTS, p.id) == "")
+	assert_false(allowed.is_empty())
+
+func test_desert_father_obeys_preacher_bans() -> void:
+	var gs := _state(COPTS)
+	var copts: Religion = gs.get_religion(COPTS)
+	assert_eq(actions.block_reason(gs, copts, "nowogrod"), "too_far")
+	assert_eq(actions.block_reason(gs, copts, "aleksandria"), "own")
+	assert_eq(actions.block_reason(gs, copts, ""), "invalid")
+	var owner := _province(gs, "jerozolima").owner
+	var rel := dm.get_or_create_relation(gs, COPTS, owner)
+	rel.alliance_active = true
+	assert_eq(actions.block_reason(gs, copts, "jerozolima"), "alliance")
+	rel.alliance_active = false
+	var war := _war(gs, COPTS, owner)
+	assert_eq(actions.block_reason(gs, copts, "jerozolima"), "at_war")
+	gs.active_wars.erase(war)
+	assert_true(pm.dispatch(gs, COPTS, "jerozolima"))
+	assert_eq(actions.block_reason(gs, copts, "jerozolima"), "in_transit")
+
+# === Religie Arabskie ===
+
+func test_mecca_fair_helps_all_peaceful_neighbours() -> void:
+	var gs := _state()
+	var arabs: Religion = gs.get_religion(ARABS)
+	var partners := actions.fair_partners(gs, arabs)
+	assert_gt(partners.size(), 1)
+	assert_false(partners.has(SLAVS))
+	_war(gs, partners[0], ARABS)
+	assert_true(actions.use(gs, arabs))
+	for id: String in partners:
+		var expected := 0.0 if id == partners[0] else OwnActionManager.FAIR_ECONOMY
+		assert_eq(dm.get_or_create_relation(gs, ARABS, id).economic_cooperation, expected, id)
+	assert_eq(gs.turn_events.map(func(e: Dictionary) -> Array: return [e["kind"], e["to_id"]]),
+		partners.slice(1).map(func(id: String) -> Array: return ["mecca_fair", id]))
+
+func test_mecca_fair_needs_mecca_and_partners() -> void:
+	var gs := _state()
+	var arabs: Religion = gs.get_religion(ARABS)
+	var partners := actions.fair_partners(gs, arabs)
+	for id: String in partners:
+		dm.get_or_create_relation(gs, ARABS, id).economic_cooperation = 100.0
+	assert_eq(actions.block_reason(gs, arabs), "no_partners", "współpraca nie może wzrosnąć")
+	for id: String in partners:
+		dm.get_or_create_relation(gs, ARABS, id).economic_cooperation = 0.0
+		gs.get_religion(id).defeated_at_turn = 1
+	assert_eq(actions.block_reason(gs, arabs), "no_partners")
+	_province(gs, "mekka").owner = ISLAM
+	assert_eq(actions.block_reason(gs, arabs), "no_mecca")
+
+# === Religie Słowiańskie ===
+
+func test_kupala_feast_calms_every_faction() -> void:
+	var gs := _state()
+	var slavs: Religion = gs.get_religion(SLAVS)
+	var start: Array[float] = [50.0, 30.0, 4.0]
+	for i in 3:
+		slavs.factions[i].tension = start[i]
+	assert_true(actions.use(gs, slavs))
+	for i in 3:
+		assert_eq(slavs.factions[i].tension, maxf(0.0, start[i] - OwnActionManager.KUPALA_RELIEF))
+
+func test_kupala_feast_needs_any_tension() -> void:
+	var gs := _state()
+	var slavs: Religion = gs.get_religion(SLAVS)
+	for faction: Faction in slavs.factions:
+		faction.tension = 0.0
+	assert_eq(actions.block_reason(gs, slavs), "calm")
diff --git a/tests/engine/test_own_actions.gd.uid b/tests/engine/test_own_actions.gd.uid
new file mode 100644
index 0000000..4a8f2ae
--- /dev/null
+++ b/tests/engine/test_own_actions.gd.uid
@@ -0,0 +1 @@
+uid://dj8yfvkwu6nxv
````

- [ ] **Step 2: Uruchom testy**

Run: `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gexit "-gtest=res://tests/engine/test_own_actions.gd"`
Expected: FAIL (brak klas, funkcji albo węzłów)

- [ ] **Step 3: Zmiana**

````diff
diff --git a/data/religions_historical.json b/data/religions_historical.json
index caf926e..c1e1076 100644
--- a/data/religions_historical.json
+++ b/data/religions_historical.json
@@ -11,6 +11,7 @@
       "color": "#285544",
       "accent_color": "#5aaa5a",
       "trait_id": "umma",
+      "action_id": "umma_call",
       "factions": [
         {"id": "ulama", "display_name": "Ulema", "influence_start": 0.40, "tension_start": 20.0,
          "axis_preferences": [{"axis": "A", "direction": 1}, {"axis": "B", "direction": 1}, {"axis": "C", "direction": 1}]},
@@ -31,6 +32,7 @@
       "color": "#305778",
       "accent_color": "#83b8e3",
       "trait_id": "apostolic_succession",
+      "action_id": "papal_legate",
       "factions": [
         {"id": "papiestwo", "display_name": "Papiestwo", "influence_start": 0.40, "tension_start": 20.0,
          "axis_preferences": [{"axis": "B", "direction": 1}, {"axis": "A", "direction": 1}, {"axis": "C", "direction": -1}]},
@@ -51,6 +53,7 @@
       "color": "#683e65",
       "accent_color": "#d59ac7",
       "trait_id": "caesaropapism",
+      "action_id": "imperial_council",
       "factions": [
         {"id": "patriarchowie", "display_name": "Patriarchowie", "influence_start": 0.45, "tension_start": 20.0,
          "axis_preferences": [{"axis": "B", "direction": 1}, {"axis": "A", "direction": 1}, {"axis": "C", "direction": -1}]},
@@ -91,6 +94,7 @@
       "color": "#884b2d",
       "accent_color": "#cc7a1a",
       "trait_id": "sassanian_resurrection",
+      "action_id": "sacred_fire",
       "factions": [
         {"id": "magi_wielcy", "display_name": "Magi Wielcy", "influence_start": 0.45, "tension_start": 20.0,
          "axis_preferences": [{"axis": "B", "direction": 1}, {"axis": "A", "direction": 1}, {"axis": "C", "direction": -1}, {"axis": "D", "direction": -1}]},
@@ -111,6 +115,7 @@
       "color": "#4c6056",
       "accent_color": "#4aaa6a",
       "trait_id": "desert_memory",
+      "action_id": "desert_father",
       "factions": [
         {"id": "papież_aleksandryjski", "display_name": "Papież Aleksandryjski", "influence_start": 0.40, "tension_start": 20.0,
          "axis_preferences": [{"axis": "B", "direction": 1}, {"axis": "A", "direction": 1}, {"axis": "C", "direction": -1}]},
@@ -151,6 +156,7 @@
       "color": "#80633b",
       "accent_color": "#dd9922",
       "trait_id": "tribal_pluralism",
+      "action_id": "mecca_fair",
       "factions": [
         {"id": "straznicy_kaaby", "display_name": "Strażnicy Kaaby", "influence_start": 0.40, "tension_start": 20.0,
          "axis_preferences": [{"axis": "C", "direction": 1}, {"axis": "B", "direction": -1}, {"axis": "D", "direction": 1}]},
@@ -231,6 +237,7 @@
       "color": "#3b6140",
       "accent_color": "#55bb88",
       "trait_id": "blood_and_soil",
+      "action_id": "kupala_feast",
       "factions": [
         {"id": "wolchwi", "display_name": "Wolchwi", "influence_start": 0.45, "tension_start": 20.0,
          "axis_preferences": [{"axis": "D", "direction": 1}, {"axis": "A", "direction": -1}, {"axis": "C", "direction": -1}]},
diff --git a/scripts/engine/DoctrineManager.gd b/scripts/engine/DoctrineManager.gd
index 158f044..e4bf3ef 100644
--- a/scripts/engine/DoctrineManager.gd
+++ b/scripts/engine/DoctrineManager.gd
@@ -15,6 +15,8 @@ const IDEA_LIFETIME_TURNS := 5	# tur gracza na decyzję
 const COUNCIL_MAX_DELTA := 10.0
 const ACTION_EDICT := "edict"
 const ACTION_COUNCIL := "council"
+const ACTION_IMPERIAL_COUNCIL := "imperial_council"	# własna akcja Bizancjum (spec 23, etap 8b)
+const IMPERIAL_ANGERED_TENSION := 16.0	# dla frakcji, którym ta zmiana szkodzi; pozostałe jak po zwykłym soborze
 
 # Każda reguła: {"min": X} = oś >= X, {"max": X} = oś <= X. Klucze są wzajemnie wykluczające się.
 const AXIS_THRESHOLDS: Dictionary = {
@@ -64,17 +66,26 @@ func issue_edict(religion: Religion, axis: String, delta: float) -> bool:
 	return true
 
 func action_cost(kind: String) -> int:
-	return SOBOR_PRESTIGE_COST if kind == ACTION_COUNCIL else EDICT_PRESTIGE_COST
+	match kind:
+		ACTION_COUNCIL: return SOBOR_PRESTIGE_COST
+		ACTION_IMPERIAL_COUNCIL: return OwnActionManager.COSTS[OwnActionManager.IMPERIAL_COUNCIL]
+	return EDICT_PRESTIGE_COST
 
 func action_delta(kind: String) -> float:
-	return COUNCIL_MAX_DELTA if kind == ACTION_COUNCIL else EDICT_MAX_DELTA
+	return EDICT_MAX_DELTA if kind == ACTION_EDICT else COUNCIL_MAX_DELTA
 
-# "" = dostępne; inaczej "invalid" | "game_over" | "used" | "axis_limit" | "prestige".
+# "" = dostępne; inaczej "invalid" | "game_over" | "used" | "axis_limit" | "prestige", a dla Soboru cesarskiego
+# także "no_action" | "cooldown".
 func block_reason(state: Node, religion: Religion, kind: String, axis: String, direction: int) -> String:
-	if not [ACTION_EDICT, ACTION_COUNCIL].has(kind) or not religion.axes.has(axis) or absi(direction) != 1:
+	if not [ACTION_EDICT, ACTION_COUNCIL, ACTION_IMPERIAL_COUNCIL].has(kind) or not religion.axes.has(axis) or absi(direction) != 1:
 		return "invalid"
 	if state.is_game_over() or religion.defeated_at_turn != -1:
 		return "game_over"
+	if kind == ACTION_IMPERIAL_COUNCIL:
+		if religion.action_id != OwnActionManager.IMPERIAL_COUNCIL:
+			return "no_action"
+		if OwnActionManager.new().cooldown_left(state, religion) > 0:
+			return "cooldown"
 	if religion.last_doctrine_action_turn == state.current_turn:
 		return "used"
 	var value := religion.get_axis(axis)
@@ -88,31 +99,42 @@ func perform(state: Node, religion: Religion, kind: String, axis: String, direct
 	if block_reason(state, religion, kind, axis, direction) != "":
 		return false
 	var delta := action_delta(kind) * direction
-	var done := call_sobor(religion, axis, delta) if kind == ACTION_COUNCIL \
-			else issue_edict(religion, axis, delta)
+	var done := true
+	match kind:
+		ACTION_COUNCIL: done = call_sobor(religion, axis, delta)
+		ACTION_EDICT: done = issue_edict(religion, axis, delta)
+		ACTION_IMPERIAL_COUNCIL: _hold_imperial_council(state, religion, axis, direction)
 	if done:
 		religion.last_doctrine_action_turn = state.current_turn
 	return done
 
+func _hold_imperial_council(state: Node, religion: Religion, axis: String, direction: int) -> void:
+	for entry: Dictionary in preview(religion, ACTION_IMPERIAL_COUNCIL, axis, direction):
+		entry["faction"].tension = entry["tension_after"]
+	religion.shift_axis(axis, action_delta(ACTION_IMPERIAL_COUNCIL) * direction)
+	OwnActionManager.new().pay(state, religion)
+
 # Skutek edyktu albo soboru dla frakcji, bez zmiany stanu.
 func preview(religion: Religion, kind: String, axis: String, direction: int) -> Array[Dictionary]:
 	return preview_shift(religion, axis, action_delta(kind) * direction,
-		FACTION_TENSION_FROM_SOBOR if kind == ACTION_COUNCIL else 0.0)
+		0.0 if kind == ACTION_EDICT else FACTION_TENSION_FROM_SOBOR,
+		IMPERIAL_ANGERED_TENSION if kind == ACTION_IMPERIAL_COUNCIL else -1.0)
 
 # Skutek dowolnej zmiany osi: napięcie zaraz po niej, zmiana na turę i czy rozbieżność frakcji
-# wzrośnie (angered). jolt = jednorazowy skok napięcia.
-func preview_shift(religion: Religion, axis: String, delta: float, jolt: float = 0.0) -> Array[Dictionary]:
+# wzrośnie (angered). jolt = jednorazowy skok napięcia; angered_jolt = skok rozgniewanych (-1 = taki sam).
+func preview_shift(religion: Religion, axis: String, delta: float, jolt: float = 0.0, angered_jolt: float = -1.0) -> Array[Dictionary]:
 	var shifted := religion.axes.duplicate()
 	shifted[axis] = clampf(religion.get_axis(axis) + delta, 0.0, 100.0)
 	var result: Array[Dictionary] = []
 	for faction: Faction in religion.factions:
-		var after := clampf(faction.tension + jolt, 0.0, 100.0)
 		var opposed := religion.opposed_shift(faction, shifted)
+		var angered := opposed > religion.opposed_shift(faction) + 0.001
+		var after := clampf(faction.tension + (angered_jolt if angered and angered_jolt >= 0.0 else jolt), 0.0, 100.0)
 		result.append({
 			"faction": faction,
 			"tension_after": after,
 			"per_turn": TurnManager.tension_step(religion, after, opposed) - after,
-			"angered": opposed > religion.opposed_shift(faction) + 0.001,
+			"angered": angered,
 		})
 	return result
 
diff --git a/scripts/engine/OwnActionManager.gd b/scripts/engine/OwnActionManager.gd
new file mode 100644
index 0000000..c9a6483
--- /dev/null
+++ b/scripts/engine/OwnActionManager.gd
@@ -0,0 +1,162 @@
+class_name OwnActionManager
+extends RefCounted
+
+# Własne akcje religii (spec 23, etap 8b): te same reguły dla gracza i NPC. Religia ze schizmy nie ma akcji.
+# Sobór cesarski wykonuje DoctrineManager (rodzaj ACTION_IMPERIAL_COUNCIL), bo to akcja doktrynalna; tu są jego przerwa i koszt.
+const UMMA_CALL := "umma_call"
+const IMPERIAL_COUNCIL := "imperial_council"
+const PAPAL_LEGATE := "papal_legate"
+const SACRED_FIRE := "sacred_fire"
+const DESERT_FATHER := "desert_father"
+const MECCA_FAIR := "mecca_fair"
+const KUPALA_FEAST := "kupala_feast"
+
+const COSTS: Dictionary = {UMMA_CALL: 20, IMPERIAL_COUNCIL: 0, PAPAL_LEGATE: 20, SACRED_FIRE: 20, DESERT_FATHER: 25,
+	MECCA_FAIR: 20, KUPALA_FEAST: 20}
+# Akcja użyta w turze T wraca w turze T + przerwa.
+const COOLDOWNS: Dictionary = {UMMA_CALL: 12, IMPERIAL_COUNCIL: 10, PAPAL_LEGATE: 10, SACRED_FIRE: 8, DESERT_FATHER: 10,
+	MECCA_FAIR: 12, KUPALA_FEAST: 12}
+
+const UMMA_ARMY_BONUS := 0.15
+const UMMA_TURNS := 5
+const LEGATE_TRUST := 15.0
+const FIRE_TURNS := 5
+const FATHER_RANGE := 3	# w krokach od najbliższej własnej prowincji
+const FAIR_ECONOMY := 15.0
+const KUPALA_RELIEF := 10.0
+
+func cost(religion: Religion) -> int:
+	return COSTS.get(religion.action_id, 0)
+
+# Ile razy trzeba jeszcze zakończyć turę; 0 = przerwa minęła.
+func cooldown_left(state: Node, religion: Religion) -> int:
+	return maxi(0, religion.action_ready_turn - state.current_turn)
+
+# Warunki wspólne, bez celu: "" | "no_action" | "game_over" | "cooldown" | "prestige".
+func ready_block_reason(state: Node, religion: Religion) -> String:
+	if religion == null or not COSTS.has(religion.action_id):
+		return "no_action"
+	if state.is_game_over() or religion.defeated_at_turn != -1:
+		return "game_over"
+	if cooldown_left(state, religion) > 0:
+		return "cooldown"
+	return "prestige" if religion.prestige < cost(religion) else ""
+
+# target_id: religia (legat), prowincja (ogień, mnich) albo "". Poza warunkami wspólnymi: "invalid" | "target_defeated"
+# | "at_war" | "full" | "not_own" | "no_mecca" | "no_partners" | "calm" | powody z PreacherManager.father_block_reason.
+func block_reason(state: Node, religion: Religion, target_id: String = "") -> String:
+	var reason := ready_block_reason(state, religion)
+	if reason != "":
+		return reason
+	match religion.action_id:
+		PAPAL_LEGATE:
+			return _legate_block_reason(state, religion, target_id)
+		SACRED_FIRE:
+			var province: Province = state.province_graph.get_province(target_id)
+			return "" if province != null and province.owner == religion.id else "not_own"
+		DESERT_FATHER:
+			return PreacherManager.new().father_block_reason(state, religion.id, target_id)
+		MECCA_FAIR:
+			if not _has_mecca(state, religion):
+				return "no_mecca"
+			return "no_partners" if fair_partners(state, religion).is_empty() else ""
+		KUPALA_FEAST:
+			return "" if religion.factions.any(func(f: Faction) -> bool: return f.tension > 0.0) else "calm"
+		IMPERIAL_COUNCIL:
+			return "invalid"	# wymaga osi: DoctrineManager.block_reason
+	return ""
+
+func use(state: Node, religion: Religion, target_id: String = "") -> bool:
+	if block_reason(state, religion, target_id) != "":
+		return false
+	pay(state, religion)
+	match religion.action_id:
+		UMMA_CALL:
+			religion.army_bonus_until = state.current_turn + UMMA_TURNS
+			for enemy_id: String in _army_opponents(state, religion.id):
+				state.record_event("umma_call", religion.id, enemy_id)
+		PAPAL_LEGATE:
+			var rel := DiplomacyManager.new().get_or_create_relation(state, religion.id, target_id)
+			var before := rel.theological_trust
+			rel.theological_trust = legate_trust(state, religion, target_id)
+			state.record_event("legate_sent", religion.id, target_id, "", roundi(rel.theological_trust - before))
+		SACRED_FIRE:
+			_light_fire(state, religion, state.province_graph.get_province(target_id))
+		DESERT_FATHER:
+			PreacherManager.new().start_father_mission(state, religion.id, target_id)
+		MECCA_FAIR:
+			for partner_id: String in fair_partners(state, religion):
+				var rel := DiplomacyManager.new().get_or_create_relation(state, religion.id, partner_id)
+				rel.economic_cooperation = minf(100.0, rel.economic_cooperation + FAIR_ECONOMY)
+				state.record_event("mecca_fair", religion.id, partner_id)
+		KUPALA_FEAST:
+			for faction: Faction in religion.factions:
+				faction.add_tension(-KUPALA_RELIEF)
+	return true
+
+# Koszt i przerwa; osobno, bo Sobór cesarski płaci przez DoctrineManager.
+func pay(state: Node, religion: Religion) -> void:
+	religion.add_prestige(-cost(religion))
+	religion.action_ready_turn = state.current_turn + COOLDOWNS[religion.action_id]
+
+# Mnożnik siły armii z Wezwania Ummy, w ataku, w obronie i przy wsparciu.
+func army_factor(state: Node, religion: Religion) -> float:
+	return 1.0 + UMMA_ARMY_BONUS if state.current_turn < religion.army_bonus_until else 1.0
+
+# Siła armii zależy od prestiżu, więc sam koszt Wezwania Ummy osłabiałby ją bardziej, niż wzmacnia premia.
+# Dopóki premia działa, armia liczy się tak, jakby ten prestiż nadal był.
+func army_prestige(state: Node, religion: Religion) -> int:
+	return COSTS[UMMA_CALL] if state.current_turn < religion.army_bonus_until else 0
+
+# Zaufanie po wysłaniu legata.
+func legate_trust(state: Node, religion: Religion, target_id: String) -> float:
+	return minf(100.0, DiplomacyManager.new().get_or_create_relation(state, religion.id, target_id).theological_trust + LEGATE_TRUST)
+
+# Sąsiedzi, którym targ coś da; współpraca nie rośnie powyżej 100.
+func fair_partners(state: Node, religion: Religion) -> Array[String]:
+	var wm := WarManager.new()
+	var dm := DiplomacyManager.new()
+	var result: Array[String] = []
+	for other: Religion in state.all_religions():
+		if other.id != religion.id and other.defeated_at_turn == -1 and wm.shares_border(religion.id, other.id, state) \
+				and wm.find_war(religion.id, other.id, state) == null \
+				and dm.get_or_create_relation(state, religion.id, other.id).economic_cooperation < 100.0:
+			result.append(other.id)
+	return result
+
+func _legate_block_reason(state: Node, religion: Religion, target_id: String) -> String:
+	var target: Religion = state.get_religion(target_id)
+	if target == null or target.id == religion.id:
+		return "invalid"
+	if target.defeated_at_turn != -1:
+		return "target_defeated"
+	if WarManager.new().find_war(religion.id, target_id, state) != null:
+		return "at_war"
+	var rel := DiplomacyManager.new().get_or_create_relation(state, religion.id, target_id)
+	return "full" if rel.theological_trust >= 100.0 else ""
+
+# Wszyscy, przeciw którym walczy armia tej religii, także gdy tylko kogoś wspiera.
+func _army_opponents(state: Node, religion_id: String) -> Array[String]:
+	var sm := SupportManager.new()
+	var result: Array[String] = []
+	for war: War in state.active_wars:
+		for side_id: String in [war.attacker_id, war.defender_id]:
+			var enemy_id := war.other_side(side_id)
+			if (side_id == religion_id or sm.supporters(war, side_id).has(religion_id)) and not result.has(enemy_id):
+				result.append(enemy_id)
+	return result
+
+func _light_fire(state: Node, religion: Religion, province: Province) -> void:
+	for id: String in province.pressure:
+		if id == religion.id:
+			continue
+		if province.get_pressure(id) > 0.0 and state.get_religion(id) != null:
+			state.record_event("sacred_fire", religion.id, id, province.id)
+		province.pressure[id] = 0.0
+	province.conversion_turns.clear()
+	province.ignored_threats.clear()
+	province.protected_until = state.current_turn + FIRE_TURNS
+
+func _has_mecca(state: Node, religion: Religion) -> bool:
+	var mecca: Province = state.province_graph.get_province(VictoryManager.ISLAM_MEKKA_ID)
+	return mecca != null and mecca.owner == religion.id
diff --git a/scripts/engine/OwnActionManager.gd.uid b/scripts/engine/OwnActionManager.gd.uid
new file mode 100644
index 0000000..b8c43e8
--- /dev/null
+++ b/scripts/engine/OwnActionManager.gd.uid
@@ -0,0 +1 @@
+uid://dae3isbh62rk6
diff --git a/scripts/engine/PreacherManager.gd b/scripts/engine/PreacherManager.gd
index 3518db0..9801010 100644
--- a/scripts/engine/PreacherManager.gd
+++ b/scripts/engine/PreacherManager.gd
@@ -29,6 +29,21 @@ func mission_of(state: Node, source_id: String, province_id: String) -> Preacher
 # "" = można wysłać; inaczej "invalid" | "game_over" | "own" | "not_adjacent" | "at_war" | "alliance"
 # | "last_province" | "in_transit" | "limit" | "prestige". Wspólna bramka gracza, AI i UI.
 func block_reason(state: Node, source_id: String, province_id: String) -> String:
+	var reason := _target_block_reason(state, source_id, province_id, 1, "not_adjacent")
+	if reason != "":
+		return reason
+	var in_transit: int = state.preacher_missions.filter(func(mission: PreacherMission) -> bool:
+		return mission.source_id == source_id and not mission.is_desert_father).size()
+	if in_transit >= mission_limit(state, source_id):
+		return "limit"
+	return "prestige" if state.get_religion(source_id).prestige < PRESTIGE_COST else ""
+
+# Cel Ojca Pustyni: te same zakazy, ale zamiast wspólnej granicy zasięg ("too_far") i bez limitu misji.
+# Koszt i przerwę sprawdza OwnActionManager.
+func father_block_reason(state: Node, source_id: String, province_id: String) -> String:
+	return _target_block_reason(state, source_id, province_id, OwnActionManager.FATHER_RANGE, "too_far")
+
+func _target_block_reason(state: Node, source_id: String, province_id: String, reach: int, too_far: String) -> String:
 	var source: Religion = state.get_religion(source_id)
 	var province: Province = state.province_graph.get_province(province_id)
 	if source == null or province == null or state.get_religion(province.owner) == null:
@@ -37,10 +52,9 @@ func block_reason(state: Node, source_id: String, province_id: String) -> String
 		return "game_over"
 	if province.owner == source_id:
 		return "own"
-	var wm := WarManager.new()
-	if not wm.borders_province(source_id, province_id, state):
-		return "not_adjacent"
-	if wm.find_war(source_id, province.owner, state) != null:
+	if not state.province_graph.is_within(source_id, province_id, reach):
+		return too_far
+	if WarManager.new().find_war(source_id, province.owner, state) != null:
 		return "at_war"
 	if DiplomacyManager.new().get_or_create_relation(state, source_id, province.owner).alliance_active:
 		return "alliance"
@@ -48,27 +62,29 @@ func block_reason(state: Node, source_id: String, province_id: String) -> String
 		return "last_province"
 	if mission_of(state, source_id, province_id) != null:
 		return "in_transit"
-	var in_transit: int = state.preacher_missions.filter(
-		func(mission: PreacherMission) -> bool: return mission.source_id == source_id).size()
-	if in_transit >= mission_limit(state, source_id):
-		return "limit"
-	if source.prestige < PRESTIGE_COST:
-		return "prestige"
 	return ""
 
 func mission_limit(state: Node, source_id: String) -> int:
 	var base := MAX_PLAYER_MISSIONS if source_id == state.player_religion_id else MAX_NPC_MISSIONS
 	return base + TraitManager.new().extra_preacher_missions(state.get_religion(source_id))
 
-# Presja, którą kaznodzieje dodają co turę w tej prowincji.
+# Presja, którą kaznodzieje dodają co turę w tej prowincji, gdy nie chroni jej Święty Ogień.
 func pressure_per_turn(state: Node, province: Province) -> float:
 	return PRESSURE_PER_TURN * TraitManager.new().incoming_pressure_factor(state.get_religion(province.owner))
 
 func dispatch(state: Node, source_id: String, province_id: String) -> bool:
 	if block_reason(state, source_id, province_id) != "":
 		return false
-	var province: Province = state.province_graph.get_province(province_id)
 	state.get_religion(source_id).add_prestige(-PRESTIGE_COST)
+	_start_mission(state, source_id, province_id)
+	return true
+
+# Płaci i pilnuje przerwy OwnActionManager.use, jedyna droga do tej misji.
+func start_father_mission(state: Node, source_id: String, province_id: String) -> void:
+	_start_mission(state, source_id, province_id).is_desert_father = true
+
+func _start_mission(state: Node, source_id: String, province_id: String) -> PreacherMission:
+	var province: Province = state.province_graph.get_province(province_id)
 	var mission := PreacherMission.new()
 	mission.source_id = source_id
 	mission.province_id = province_id
@@ -78,7 +94,7 @@ func dispatch(state: Node, source_id: String, province_id: String) -> bool:
 	state.record_event("preachers_sent", source_id, province.owner, province_id)
 	if source_id == state.player_religion_id:
 		state.provoked_by_player[province.owner] = true
-	return true
+	return mission
 
 # === Rozliczenie tury ===
 
@@ -98,7 +114,8 @@ func _advance_missions(state: Node) -> Dictionary:
 		if province.owner == mission.source_id or not _is_in_play(state, mission.source_id):
 			state.preacher_missions.erase(mission)
 			continue
-		province.add_pressure(mission.source_id, pressure_per_turn(state, province))
+		if not province.is_protected(state.current_turn):
+			province.add_pressure(mission.source_id, pressure_per_turn(state, province))
 		active[_key(province.id, mission.source_id)] = true
 		mission.turns_remaining -= 1
 		if mission.turns_remaining <= 0:
diff --git a/scripts/engine/PreacherMission.gd b/scripts/engine/PreacherMission.gd
index 7ac7fde..abdfcc0 100644
--- a/scripts/engine/PreacherMission.gd
+++ b/scripts/engine/PreacherMission.gd
@@ -5,3 +5,4 @@ extends Resource
 @export var source_id: String = ""
 @export var province_id: String = ""
 @export var turns_remaining: int = 0
+@export var is_desert_father: bool = false	# własna akcja Koptów; nie liczy się do limitu misji
diff --git a/scripts/engine/Province.gd b/scripts/engine/Province.gd
index 331cd6b..f892925 100644
--- a/scripts/engine/Province.gd
+++ b/scripts/engine/Province.gd
@@ -16,10 +16,14 @@ const PASSIVE_PRESSURE_CAP := 50.0	# wyżej podnoszą presję tylko kaznodzieje
 @export var conversion_turns: Dictionary = {}	# religia → kolejne tury z presją powyżej progu nawrócenia
 @export var ignored_threats: Dictionary = {}	# religia → true: gracz zamknął ostrzeżenie
 @export var last_reaction_turn: int = 0		# jedna reakcja obronna na turę
+@export var protected_until: int = 0	# tura, do której (wyłącznie) Święty Ogień nie dopuszcza obcej presji
 
 func get_pressure(religion_id: String) -> float:
 	return pressure.get(religion_id, 0.0)
 
+func is_protected(turn: int) -> bool:
+	return turn < protected_until
+
 func add_pressure(religion_id: String, delta: float) -> void:
 	var current := get_pressure(religion_id)
 	pressure[religion_id] = clampf(current + delta, 0.0, 100.0)
@@ -43,3 +47,4 @@ func change_owner(new_owner: String) -> void:
 	conversion_turns.clear()
 	ignored_threats.clear()
 	last_reaction_turn = 0
+	protected_until = 0
diff --git a/scripts/engine/ProvinceGraph.gd b/scripts/engine/ProvinceGraph.gd
index 929d2b4..c1c1fe0 100644
--- a/scripts/engine/ProvinceGraph.gd
+++ b/scripts/engine/ProvinceGraph.gd
@@ -41,6 +41,22 @@ func provinces_with_owner(owner_id: String) -> Array[Province]:
 			result.append(p)
 	return result
 
+# Czy prowincja leży najwyżej o tyle kroków od którejś prowincji tego właściciela.
+func is_within(owner_id: String, province_id: String, steps: int) -> bool:
+	var reached := {province_id: true}
+	var edge: Array[String] = [province_id]
+	for i in steps + 1:
+		var next: Array[String] = []
+		for id: String in edge:
+			if get_province(id).owner == owner_id:
+				return true
+			for neighbor_id: String in get_neighbors(id):
+				if not reached.has(neighbor_id):
+					reached[neighbor_id] = true
+					next.append(neighbor_id)
+		edge = next
+	return false
+
 func border_provinces(owner_id: String) -> Array[String]:
 	var result: Array[String] = []
 	for p: Province in provinces_with_owner(owner_id):
diff --git a/scripts/engine/Religion.gd b/scripts/engine/Religion.gd
index 7f6cc6a..feedfa9 100644
--- a/scripts/engine/Religion.gd
+++ b/scripts/engine/Religion.gd
@@ -9,6 +9,9 @@ extends Resource
 @export var holy_sites: Array[String] = []
 @export var factions: Array[Faction] = []
 @export var trait_id: String = ""
+@export var action_id: String = ""	# własna akcja; stałe w OwnActionManager
+@export var action_ready_turn: int = 0	# od tej tury własna akcja jest znowu dostępna
+@export var army_bonus_until: int = 0	# tura, do której (wyłącznie) działa Wezwanie Ummy
 @export var religious_family: String = ""
 @export var color: String = "#ffffff"
 @export var accent_color: String = "#ffffff"
diff --git a/scripts/engine/ReligionLoader.gd b/scripts/engine/ReligionLoader.gd
index e992b08..9d12069 100644
--- a/scripts/engine/ReligionLoader.gd
+++ b/scripts/engine/ReligionLoader.gd
@@ -40,6 +40,7 @@ static func _parse_religion(rd: Dictionary) -> Religion:
 	r.color = rd.get("color", "#ffffff")
 	r.accent_color = rd.get("accent_color", "#ffffff")
 	r.trait_id = rd.get("trait_id", "")
+	r.action_id = rd.get("action_id", "")
 	r.religious_family = rd.get("religious_family", "")
 	for fd: Dictionary in rd.get("factions", []):
 		r.factions.append(_parse_faction(fd))
diff --git a/scripts/engine/TurnManager.gd b/scripts/engine/TurnManager.gd
index 27acedd..cd51875 100644
--- a/scripts/engine/TurnManager.gd
+++ b/scripts/engine/TurnManager.gd
@@ -85,6 +85,8 @@ func _apply_passive_pressure(state: Node) -> void:
 	for religion: Religion in state.all_religions():
 		pushes[religion.id] = traits.outgoing_pressure_factor(state, religion)
 	for province: Province in graph.all_provinces():
+		if province.is_protected(state.current_turn):
+			continue
 		var owner: Religion = state.get_religion(province.owner)
 		var resistance := 1.0 if owner == null else traits.incoming_pressure_factor(owner)
 		for neighbor_id: String in graph.get_neighbors(province.id):
diff --git a/scripts/engine/WarManager.gd b/scripts/engine/WarManager.gd
index 323a142..c04a891 100644
--- a/scripts/engine/WarManager.gd
+++ b/scripts/engine/WarManager.gd
@@ -232,6 +232,7 @@ func compute_army_strength(religion: Religion, target_province: Province, war: W
 	for p: Province in owned:
 		pop_total += p.population
 	var prestige := maxi(0, religion.prestige - war.unpaid_prestige) if religion.id == war.attacker_id else religion.prestige
+	prestige += OwnActionManager.new().army_prestige(state, religion)
 	var base := float(pop_total) * BASE_POPULATION_FACTOR + float(prestige) * BASE_PRESTIGE_FACTOR
 	var axis_modifier := 0.0
 	for rule: Dictionary in AXIS_STRENGTH_MODIFIERS:
@@ -248,7 +249,7 @@ func compute_army_strength(religion: Religion, target_province: Province, war: W
 			weariness_penalty = rule["penalty"]
 			break  # WEARINESS_PENALTIES posortowane od max do min
 	var strength := base * (1.0 + axis_modifier) * (1.0 + cb_modifier) * (1.0 - weariness_penalty)
-	strength *= TraitManager.new().army_factor(state, religion)
+	strength *= TraitManager.new().army_factor(state, religion) * OwnActionManager.new().army_factor(state, religion)
 	# Teren pomaga stronie, która trzyma prowincję: właścicielowi albo okupantowi (spec 23)
 	if target_province != null and religion.id == _holder_id(war, target_province, state):
 		var terrain_bonus: float = TERRAIN_DEFENDER_MODIFIERS.get(target_province.terrain, 0.0)
````

- [ ] **Step 4: Uruchom testy ponownie**

To samo polecenie. Expected: PASS, bez `SCRIPT ERROR`. Potem pełny zestaw (polecenie niżej): bez błędów.

- [ ] **Step 5: Commit**

`feat: własne akcje religii, reguły (spec 23, etap 8b)` (z linią Co-Authored-By; dodaj też nowe pliki `.uid`)

### Task 2: NPC, zdarzenia i całe partie

NPC wybierają akcję w `AIManager.choose_own_action`, wykonuje ją `TurnManager._npc_use_own_actions`. Teksty zdarzeń wchodzą razem z NPC, bo `TurnSummary` zgłasza błąd przy nieznanym rodzaju. Cztery starsze testy wyłączają własne akcje NPC, bo badają zaufanie, prestiż albo listę zdarzeń.

**Files:**
- Modify: `scripts/engine/AIManager.gd`
- Modify: `scripts/engine/TurnManager.gd`
- Modify: `scripts/ui/TurnSummary.gd`
- Modify: `tests/engine/test_diplomacy_manager.gd`
- Modify: `tests/engine/test_own_actions.gd`
- Modify: `tests/engine/test_random_games.gd`
- Modify: `tests/engine/test_turn_events.gd`
- Modify: `tests/engine/test_turn_manager.gd`
- Modify: `tests/engine/test_war_prestige.gd`
- Modify: `tests/ui/test_turn_summary.gd`

- [ ] **Step 1: Testy**

````diff
diff --git a/tests/engine/test_diplomacy_manager.gd b/tests/engine/test_diplomacy_manager.gd
index 3d4be60..a7c7438 100644
--- a/tests/engine/test_diplomacy_manager.gd
+++ b/tests/engine/test_diplomacy_manager.gd
@@ -15,6 +15,8 @@ class NoDiplomacyAI extends AIManager:
 		return false
 	func should_renounce_suzerainty(_state: Node, _client: Religion) -> bool:
 		return false
+	func should_use_own_action() -> bool:	# legat i targ też zmieniają zaufanie i współpracę
+		return false
 
 func _turns_without_npc_diplomacy() -> TurnManager:
 	var tm := TurnManager.new()
diff --git a/tests/engine/test_own_actions.gd b/tests/engine/test_own_actions.gd
index 12b9683..1e1abd1 100644
--- a/tests/engine/test_own_actions.gd
+++ b/tests/engine/test_own_actions.gd
@@ -336,3 +336,159 @@ func test_kupala_feast_needs_any_tension() -> void:
 	for faction: Faction in slavs.factions:
 		faction.tension = 0.0
 	assert_eq(actions.block_reason(gs, slavs), "calm")
+
+# === NPC ===
+
+class EagerAI extends AIManager:
+	var eager := true
+	func should_use_own_action() -> bool:
+		return eager
+
+func _npc_turn(gs: Node, eager: bool = true) -> void:
+	var tm := TurnManager.new()
+	var ai := EagerAI.new()
+	ai.eager = eager
+	tm.set_ai_override(ai)
+	tm._npc_use_own_actions(gs)
+
+func _choice(gs: Node, id: String) -> Dictionary:
+	return AIManager.new().choose_own_action(gs, gs.get_religion(id))
+
+func test_npc_needs_a_reason_prestige_and_luck() -> void:
+	var gs := _state()
+	var slavs: Religion = gs.get_religion(SLAVS)
+	slavs.factions[0].tension = AIManager.AI_FEAST_TENSION
+	assert_eq(_choice(gs, SLAVS), {})
+	slavs.factions[0].tension += 1.0
+	assert_ne(_choice(gs, SLAVS), {})
+	slavs.prestige = AIManager.AI_OWN_ACTION_MIN_PRESTIGE - 1
+	assert_eq(_choice(gs, SLAVS), {})
+	slavs.prestige = AIManager.AI_OWN_ACTION_MIN_PRESTIGE
+	_npc_turn(gs, false)
+	assert_eq(slavs.action_ready_turn, 0)
+	_npc_turn(gs)
+	assert_eq(slavs.action_ready_turn, 1 + OwnActionManager.COOLDOWNS[OwnActionManager.KUPALA_FEAST])
+	assert_eq(_choice(gs, SLAVS), {}, "przerwa")
+
+func test_npc_never_acts_for_the_player_or_a_defeated_religion() -> void:
+	var gs := _state(SLAVS)
+	gs.get_religion(SLAVS).factions[0].tension = 60.0
+	_war(gs, ISLAM, ZORO)
+	gs.get_religion(ISLAM).defeated_at_turn = 1
+	_npc_turn(gs)
+	assert_eq(gs.get_religion(SLAVS).action_ready_turn, 0)
+	assert_eq(gs.get_religion(ISLAM).action_ready_turn, 0)
+
+func test_npc_islam_calls_the_umma_once_it_can_fight() -> void:
+	var gs := _state(WEST)
+	assert_eq(_choice(gs, ISLAM), {})
+	var war := _war(gs, ZORO, ISLAM)
+	war.state = "MOBILIZING"
+	assert_eq(_choice(gs, ISLAM), {})
+	war.state = "BATTLING"
+	_npc_turn(gs)
+	assert_gt(gs.get_religion(ISLAM).army_bonus_until, gs.current_turn)
+
+func test_npc_east_brings_a_drifted_axis_back() -> void:
+	var gs := _state(WEST)
+	var east: Religion = gs.get_religion(EAST)
+	assert_eq(_choice(gs, EAST), {})
+	var pref: Dictionary = east.dominant_faction().axis_preferences[0]
+	var axis: String = pref["axis"]
+	var start: float = east.baseline_axes[axis]
+	east.axes[axis] = start - (AIManager.AI_COUNCIL_MIN_DRIFT - 1.0) * pref["direction"]
+	assert_eq(_choice(gs, EAST), {}, "za małe odejście")
+	east.axes[axis] = start - AIManager.AI_COUNCIL_MIN_DRIFT * pref["direction"]
+	east.factions[0].tension = SchismManager.NPC_RESPONSE_TENSION
+	assert_eq(_choice(gs, EAST), {}, "sobór zbliżyłby schizmę")
+	east.factions[0].tension = 20.0
+	east.prestige = 0
+	_npc_turn(gs)
+	assert_eq(east.get_axis(axis), start, "darmowy, więc bez progu prestiżu")
+
+func test_npc_east_picks_the_axis_that_drifted_most() -> void:
+	var gs := _state(WEST)
+	var east: Religion = gs.get_religion(EAST)
+	for order: Array in [["A", "B"], ["B", "A"]]:
+		for i in 2:
+			var axis: String = order[i]
+			var toward: int = 0
+			for faction: Faction in east.factions:
+				for pref: Dictionary in faction.axis_preferences:
+					if pref["axis"] == axis:
+						toward = pref["direction"]
+			east.axes[axis] = east.baseline_axes[axis] - (15.0 - 5.0 * i) * toward
+		assert_eq(_choice(gs, EAST).get("axis", ""), order[0])
+
+func test_npc_preachers_skip_a_protected_province() -> void:
+	var gs := _state(WEST)
+	var ai := AIManager.new()
+	for province: Province in gs.province_graph.all_provinces():
+		province.protected_until = gs.current_turn + 1
+	assert_eq(ai.choose_preach_target(gs, gs.get_religion(COPTS)), "")
+	assert_eq(_choice(gs, COPTS), {})
+	_province(gs, "jerozolima").protected_until = 0
+	assert_eq(ai.choose_preach_target(gs, gs.get_religion(COPTS)), "jerozolima")
+	assert_eq(_choice(gs, COPTS)["target_id"], "jerozolima")
+
+func test_npc_west_sends_a_legate_where_it_opens_a_treaty() -> void:
+	var gs := _state(ISLAM)
+	for other: Religion in gs.all_religions():
+		if other.id != WEST:
+			dm.get_or_create_relation(gs, WEST, other.id).theological_trust = 10.0
+	assert_eq(_choice(gs, WEST), {}, "10 + 15 nie przekracza progu")
+	var rel := dm.get_or_create_relation(gs, WEST, COPTS)
+	for row: Array in [[26.0, true], [25.0, false], [42.0, true], [34.0, true], [60.0, false]]:
+		rel.theological_trust = row[0]
+		assert_eq(_choice(gs, WEST).get("target_id", "") == COPTS, row[1], str(row[0]))
+	rel.theological_trust = 30.0
+	rel.military_tension = AIManager.AI_DIPLOMACY_TENSION
+	assert_eq(_choice(gs, WEST), {}, "wrogość")
+
+func test_npc_zoroastrians_guard_the_most_endangered_province() -> void:
+	var gs := _state(WEST)
+	assert_eq(gs.province_graph.provinces_with_owner(ZORO).size(), 2)
+	for province: Province in gs.province_graph.provinces_with_owner(ZORO):
+		province.pressure = {ISLAM: AIManager.AI_FIRE_PRESSURE}
+	assert_eq(_choice(gs, ZORO), {})
+	_province(gs, "persepolis").pressure[ISLAM] = AIManager.AI_FIRE_PRESSURE + 5.0
+	assert_eq(_choice(gs, ZORO)["target_id"], "persepolis")
+	for province: Province in gs.province_graph.provinces_with_owner(ZORO):
+		if province.id != "persepolis":
+			province.owner = ISLAM
+	assert_eq(_choice(gs, ZORO), {}, "ostatniej prowincji nie da się nawrócić")
+
+func test_npc_copts_send_a_monk_after_the_grace_period() -> void:
+	var gs := _state(WEST)
+	_province(gs, "jerozolima").pressure[COPTS] = 40.0
+	_npc_turn(gs)
+	assert_true(gs.preacher_missions.is_empty())
+	gs.current_turn = TurnManager.NPC_GRACE_TURNS + 1
+	_npc_turn(gs)
+	assert_not_null(pm.mission_of(gs, COPTS, "jerozolima"))
+
+func test_provoked_copts_send_a_monk_only_to_the_player() -> void:
+	var gs := _state(EAST)
+	_province(gs, "mekka").pressure[COPTS] = 45.0	# lepszy cel, ale nie gracza
+	gs.provoked_by_player[COPTS] = true
+	_npc_turn(gs)
+	assert_eq(gs.preacher_missions.size(), 1)
+	assert_eq(_province(gs, gs.preacher_missions[0].province_id).owner, EAST)
+
+func test_npc_arabs_hold_the_fair_until_everyone_is_an_ally() -> void:
+	var gs := _state(WEST)
+	assert_ne(_choice(gs, ARABS), {})
+	for id: String in actions.fair_partners(gs, gs.get_religion(ARABS)):
+		dm.get_or_create_relation(gs, ARABS, id).alliance_active = true
+	assert_eq(_choice(gs, ARABS), {})
+
+func test_npc_acts_before_the_rest_of_the_turn() -> void:
+	var gs := _state(WEST)
+	var province := _province(gs, "persepolis")
+	province.pressure = {ISLAM: 95.0}
+	province.conversion_turns = {ISLAM: PreacherManager.CONVERSION_TURNS - 1}
+	var tm := TurnManager.new()
+	tm.set_ai_override(EagerAI.new())
+	tm.process_turn(gs)
+	assert_eq(province.owner, ZORO, "ogień zdążył przed nawróceniem")
+	assert_eq(province.get_pressure(ISLAM), 0.0)
diff --git a/tests/engine/test_random_games.gd b/tests/engine/test_random_games.gd
index 126a484..96b5d78 100644
--- a/tests/engine/test_random_games.gd
+++ b/tests/engine/test_random_games.gd
@@ -21,7 +21,7 @@ func test_random_games_keep_support_and_coalition_rules() -> void:
 		for player_id: String in VictoryManager.UNIQUE_VICTORIES:
 			_play(player_id, game_seed)
 	assert_eq(_broken, [] as Array[String])
-	for what: String in ["wojna gracza", "uderzenie gracza", "wsparcie sojusznika", "wsparcie koalicji", "koalicja", "odpowiedź na wezwanie", "sojusz gracza"]:
+	for what: String in ["wojna gracza", "uderzenie gracza", "wsparcie sojusznika", "wsparcie koalicji", "koalicja", "odpowiedź na wezwanie", "sojusz gracza", "własna akcja gracza"]:
 		assert_true(_seen.has(what), "w żadnej partii nie było: " + what)
 
 func _play(player_id: String, game_seed: int) -> void:
@@ -85,7 +85,7 @@ func _act(gs: Node) -> void:
 			wm.propose_peace(war, me, wm.annexation_terms(war, gs), gs)
 	var others: Array = gs.all_religions().filter(func(r: Religion) -> bool: return r.id != me)
 	var other: Religion = _pick(others)
-	match _rng.randi() % 9:
+	match _rng.randi() % 11:
 		0, 1:
 			var reasons := wm.declarable_casus_belli(gs.get_player_religion(), other, gs)
 			if not reasons.is_empty() and wm.declare_war(me, other.id, _pick(reasons), gs) != null:
@@ -98,6 +98,19 @@ func _act(gs: Node) -> void:
 		6: cm.leave(gs, me, other.id)
 		7: dm.proclaim_interdict(gs, me, other.id)
 		8: pm.dispatch(gs, me, _pick(gs.province_graph.all_provinces()).id)
+		9, 10:
+			if _use_own_action(gs):
+				_seen["własna akcja gracza"] = true
+
+func _use_own_action(gs: Node) -> bool:
+	var player: Religion = gs.get_player_religion()
+	if player.action_id == OwnActionManager.IMPERIAL_COUNCIL:
+		return DoctrineManager.new().perform(gs, player, DoctrineManager.ACTION_IMPERIAL_COUNCIL, _pick(player.axes.keys()), _pick([-1, 1]))
+	var actions := OwnActionManager.new()
+	var ids: Array = gs.all_religions().map(func(r: Religion) -> String: return r.id) \
+			+ gs.province_graph.all_provinces().map(func(p: Province) -> String: return p.id)
+	var targets := ids.filter(func(id: String) -> bool: return actions.block_reason(gs, player, id) == "")
+	return not targets.is_empty() and actions.use(gs, player, _pick(targets))
 
 func _expect(ok: bool, gs: Node, what: String) -> void:
 	if not ok:
@@ -119,6 +132,10 @@ func _check(gs: Node) -> void:
 		for id: String in war.coalition_supporters:
 			_seen["wsparcie koalicji"] = true
 			_expect(cm.supported_side(gs, war, id) == war.coalition_supporters[id], gs, "%s pomaga bez koalicji" % id)
+	for province: Province in gs.province_graph.all_provinces():
+		if province.is_protected(gs.current_turn - 1):	# także w ostatniej turze ognia
+			for id: String in province.pressure:
+				_expect(id == province.owner or province.get_pressure(id) == 0.0, gs, "obca presja w chronionej prowincji %s" % province.id)
 	var targets: Array[String] = []
 	for coalition: Coalition in gs.active_coalitions:
 		_seen["koalicja"] = true
diff --git a/tests/engine/test_turn_events.gd b/tests/engine/test_turn_events.gd
index 7cc5eb8..ed276bf 100644
--- a/tests/engine/test_turn_events.gd
+++ b/tests/engine/test_turn_events.gd
@@ -7,6 +7,8 @@ const WEST := "western_christianity"
 const SLAVS := "slavic_paganism"
 
 class QuietAI extends AIManager:
+	func should_use_own_action() -> bool:
+		return false
 	func should_dispatch_scholar(_religion: Religion) -> bool:
 		return false
 	func choose_province_reaction(_religion: Religion, _pressure: float) -> String:
diff --git a/tests/engine/test_turn_manager.gd b/tests/engine/test_turn_manager.gd
index 8eeff78..045d5c0 100644
--- a/tests/engine/test_turn_manager.gd
+++ b/tests/engine/test_turn_manager.gd
@@ -44,8 +44,10 @@ func test_passive_pressure_foreign_religion_increases_on_border_province() -> vo
 	tm.process_turn(gs)
 	assert_gt(persja.get_pressure("islam"), initial_islam)
 
-# Uczeni NPC kosztują prestiż i startują losowo.
+# Uczeni i własne akcje NPC kosztują prestiż i zależą od losu.
 class NoScholarAI extends AIManager:
+	func should_use_own_action() -> bool:
+		return false
 	func should_dispatch_scholar(_religion: Religion) -> bool:
 		return false
 
diff --git a/tests/engine/test_war_prestige.gd b/tests/engine/test_war_prestige.gd
index 29d3b73..54a3401 100644
--- a/tests/engine/test_war_prestige.gd
+++ b/tests/engine/test_war_prestige.gd
@@ -7,8 +7,10 @@ const EAST := "eastern_christianity"
 
 var wm := WarManager.new()
 
-# Bez uczonych, kaznodziejów, wojen i interdyktów NPC: prestiż zmieniają tylko badane reguły.
+# Bez uczonych, kaznodziejów, wojen, interdyktów i własnych akcji NPC: prestiż zmieniają tylko badane reguły.
 class QuietAI extends AIManager:
+	func should_use_own_action() -> bool:
+		return false
 	func should_dispatch_scholar(_religion: Religion) -> bool:
 		return false
 	func should_preach(_religion: Religion) -> bool:
diff --git a/tests/ui/test_turn_summary.gd b/tests/ui/test_turn_summary.gd
index 3b51f57..e913353 100644
--- a/tests/ui/test_turn_summary.gd
+++ b/tests/ui/test_turn_summary.gd
@@ -113,7 +113,8 @@ func test_every_event_kind_has_a_text() -> void:
 			"interdict", "condemnation_joined", "alliance_made", "council_held", "missionaries_sent", "alliance_broken",
 			"vassalage_accepted", "vassalage_renounced", "vassal_released", "occupied", "recaptured",
 			"support_called", "support_given", "support_refused", "support_ended",
-			"coalition_formed", "coalition_joined", "coalition_left", "coalition_dissolved"]:
+			"coalition_formed", "coalition_joined", "coalition_left", "coalition_dissolved",
+			"umma_call", "legate_sent", "sacred_fire", "mecca_fair"]:
 		for ids: Array in [[EAST, WEST], [WEST, EAST]]:
 			state.turn_events.clear()
 			state.record_event(kind, ids[0], ids[1], "karthago")
@@ -492,3 +493,32 @@ func test_occupation_lines_concern_only_the_player() -> void:
 	state.get_player_religion().defeated_at_turn = -1
 	state.game_outcome = GameOutcome.new()
 	assert_eq(TurnSummary.build(state)["own"][0], occupied, "po końcu gry")
+
+class EagerAI extends AIManager:
+	func should_use_own_action() -> bool:
+		return true
+
+# NPC działa na początku rozliczenia, więc gracz czyta o premii, gdy jedna tura już minęła.
+func test_npc_bonuses_are_counted_from_the_turn_the_player_reads_about_them() -> void:
+	var gs: Node = GameStateScript.new()
+	add_child_autofree(gs)
+	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
+	gs.initialize("eastern_christianity", ReligionLoader.with_provinces(
+		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
+	for religion: Religion in gs.all_religions():
+		religion.prestige = 100
+	var war := War.new()
+	war.attacker_id = "eastern_christianity"
+	war.defender_id = "islam"
+	war.state = "BATTLING"
+	gs.active_wars.append(war)
+	var persepolis: Province = graph.get_province("persepolis")
+	persepolis.pressure["eastern_christianity"] = 80.0
+	var tm := TurnManager.new()
+	tm.set_ai_override(EagerAI.new())
+	tm.process_turn(gs)
+	var texts := str(TurnSummary.build(gs))
+	assert_string_contains(texts, "silniejsza o 15%% jeszcze przez %s" % UIConstants.turns_text(
+		gs.get_religion("islam").army_bonus_until - gs.current_turn))
+	assert_string_contains(texts, "usuwa Twoją presję i jeszcze przez %s" % UIConstants.turns_text(
+		persepolis.protected_until - gs.current_turn))
````

- [ ] **Step 2: Uruchom testy**

Run: `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gexit "-gtest=res://tests/engine/test_own_actions.gd,res://tests/engine/test_random_games.gd,res://tests/ui/test_turn_summary.gd,res://tests/engine/test_diplomacy_manager.gd,res://tests/engine/test_turn_events.gd,res://tests/engine/test_war_prestige.gd,res://tests/engine/test_turn_manager.gd"`
Expected: FAIL (brak klas, funkcji albo węzłów)

- [ ] **Step 3: Zmiana**

````diff
diff --git a/scripts/engine/AIManager.gd b/scripts/engine/AIManager.gd
index 54770ef..f3b7169 100644
--- a/scripts/engine/AIManager.gd
+++ b/scripts/engine/AIManager.gd
@@ -38,6 +38,13 @@ const AI_COALITION_TENSION := 50.0
 const AI_COALITION_MIN_PRESTIGE := 50
 const AI_COALITION_CHANCE := 0.2	# na turę, gdy jest przeciw komu
 
+# === Spec 23 etap 8b: własne akcje ===
+const AI_OWN_ACTION_MIN_PRESTIGE := 50	# nie dotyczy darmowego Soboru cesarskiego
+const AI_OWN_ACTION_CHANCE := 0.25	# na turę, gdy jest powód
+const AI_COUNCIL_MIN_DRIFT := 10.0	# o tyle oś musi odejść od początkowej; = DoctrineManager.COUNCIL_MAX_DELTA, stroić razem
+const AI_FIRE_PRESSURE := 60.0
+const AI_FEAST_TENSION := 40.0
+
 var rng: RandomNumberGenerator
 
 func _init(injected_rng: RandomNumberGenerator = null) -> void:
@@ -230,7 +237,7 @@ func choose_preach_target(state: Node, religion: Religion, only_owner_id: String
 	for province: Province in state.province_graph.all_provinces():
 		if only_owner_id != "" and province.owner != only_owner_id:
 			continue
-		if pm.block_reason(state, religion.id, province.id) == "" \
+		if pm.block_reason(state, religion.id, province.id) == "" and not province.is_protected(state.current_turn) \
 				and (best == null or province.get_pressure(religion.id) > best.get_pressure(religion.id)):
 			best = province
 	return "" if best == null else best.id
@@ -399,3 +406,100 @@ func hostile_allies(state: Node, religion: Religion) -> Array[String]:
 				and religion.id in [rel.religion_a_id, rel.religion_b_id]:
 			result.append(rel.religion_b_id if rel.religion_a_id == religion.id else rel.religion_a_id)
 	return result
+
+# === Własne akcje (spec 23, etap 8b) ===
+
+# Osobno, żeby testy mogły wyłączyć los.
+func should_use_own_action() -> bool:
+	return rng.randf() < AI_OWN_ACTION_CHANCE
+
+# {} = nie ma powodu albo nie wolno; inaczej {target_id, axis, direction} (oś i kierunek tylko dla Soboru cesarskiego).
+# only_owner_id != "" zawęża cele Ojca Pustyni do prowincji jednej religii.
+func choose_own_action(state: Node, religion: Religion, only_owner_id: String = "") -> Dictionary:
+	var actions := OwnActionManager.new()
+	if actions.ready_block_reason(state, religion) != "":
+		return {}
+	if religion.action_id == OwnActionManager.IMPERIAL_COUNCIL:
+		return _imperial_council_choice(state, religion)
+	if religion.prestige < AI_OWN_ACTION_MIN_PRESTIGE:
+		return {}
+	var target_id := ""
+	match religion.action_id:
+		OwnActionManager.UMMA_CALL:
+			if not state.active_wars.any(func(war: War) -> bool: return war.state == "BATTLING" and war.has_side(religion.id)):
+				return {}
+		OwnActionManager.PAPAL_LEGATE:
+			target_id = _legate_target(state, religion)
+		OwnActionManager.SACRED_FIRE:
+			target_id = _fire_target(state, religion)
+		OwnActionManager.DESERT_FATHER:
+			target_id = _father_target(state, religion, only_owner_id)
+		OwnActionManager.MECCA_FAIR:
+			var dm := DiplomacyManager.new()
+			if not actions.fair_partners(state, religion).any(func(id: String) -> bool:
+					return not dm.get_or_create_relation(state, religion.id, id).alliance_active):
+				return {}
+		OwnActionManager.KUPALA_FEAST:
+			if not religion.factions.any(func(f: Faction) -> bool: return f.tension > AI_FEAST_TENSION):
+				return {}
+	if actions.block_reason(state, religion, target_id) != "":
+		return {}
+	return {"target_id": target_id, "axis": "", "direction": 0}
+
+# Cofa oś, która najdalej odeszła od początkowej, jeśli drażni to frakcje, a skok napięcia po soborze nie zbliży
+# żadnej z nich do schizmy.
+func _imperial_council_choice(state: Node, religion: Religion) -> Dictionary:
+	var doctrine := DoctrineManager.new()
+	var kind := DoctrineManager.ACTION_IMPERIAL_COUNCIL
+	var best := {}
+	var best_drift := 0.0
+	for axis: String in religion.baseline_axes:
+		var drift := religion.get_axis(axis) - float(religion.baseline_axes[axis])
+		var direction := -1 if drift > 0.0 else 1
+		if absf(drift) < AI_COUNCIL_MIN_DRIFT or absf(drift) <= best_drift \
+				or doctrine.block_reason(state, religion, kind, axis, direction) != "":
+			continue
+		var opposed := religion.factions.any(func(f: Faction) -> bool:
+			return f.axis_preferences.any(func(pref: Dictionary) -> bool:
+				return pref.get("axis", "") == axis and pref.get("direction", 0) == direction))
+		var calm := doctrine.preview(religion, kind, axis, direction).all(func(entry: Dictionary) -> bool:
+			return entry["tension_after"] < SchismManager.NPC_RESPONSE_TENSION)
+		if opposed and calm:
+			best = {"target_id": "", "axis": axis, "direction": direction}
+			best_drift = absf(drift)
+	return best
+
+# Pierwszy partner, u którego legat przekroczy próg soboru albo sojuszu; "" = żaden.
+func _legate_target(state: Node, religion: Religion) -> String:
+	var dm := DiplomacyManager.new()
+	var actions := OwnActionManager.new()
+	for id: String in diplomatic_partners(state, religion):
+		var before := dm.get_or_create_relation(state, religion.id, id).theological_trust
+		var after := actions.legate_trust(state, religion, id)
+		if (before <= DiplomacyManager.COUNCIL_TRUST_THRESHOLD and after > DiplomacyManager.COUNCIL_TRUST_THRESHOLD) \
+				or (before < DiplomacyManager.ALLIANCE_TRUST_THRESHOLD and after >= DiplomacyManager.ALLIANCE_TRUST_THRESHOLD):
+			return id
+	return ""
+
+# Własna prowincja z najsilniejszą obcą presją; ostatniej nie da się nawrócić, więc jej nie chroni.
+func _fire_target(state: Node, religion: Religion) -> String:
+	var pm := PreacherManager.new()
+	var best := ""
+	var best_pressure := AI_FIRE_PRESSURE
+	for province: Province in state.province_graph.provinces_with_owner(religion.id):
+		var pressure := province.get_pressure(pm.top_threat(state, province))
+		if pressure > best_pressure and not pm.is_last_province(state, province):
+			best = province.id
+			best_pressure = pressure
+	return best
+
+func _father_target(state: Node, religion: Religion, only_owner_id: String) -> String:
+	var pm := PreacherManager.new()
+	var best: Province = null
+	for province: Province in state.province_graph.all_provinces():
+		if (only_owner_id == "" or province.owner == only_owner_id) \
+				and pm.father_block_reason(state, religion.id, province.id) == "" \
+				and not province.is_protected(state.current_turn) \
+				and (best == null or province.get_pressure(religion.id) > best.get_pressure(religion.id)):
+			best = province
+	return "" if best == null else best.id
diff --git a/scripts/engine/TurnManager.gd b/scripts/engine/TurnManager.gd
index cd51875..f12c1ec 100644
--- a/scripts/engine/TurnManager.gd
+++ b/scripts/engine/TurnManager.gd
@@ -39,6 +39,7 @@ func process_turn(state: Node) -> void:
 	SupportManager.new().refuse_unanswered(state)
 	_clear_turn_events(state)
 	_expire_ideas(state)
+	_npc_use_own_actions(state)
 	_apply_passive_pressure(state)
 	_apply_province_prestige(state)
 	_update_faction_tensions(state)
@@ -78,6 +79,21 @@ func _clear_turn_events(state: Node) -> void:
 	state.turn_events.assign(state.turn_events.filter(func(event: Dictionary) -> bool:
 		return event["kind"] in PLAYER_TURN_KINDS and event["turn"] == state.current_turn))
 
+# Na początku rozliczenia, czyli w tej samej chwili co akcja gracza: premie na kilka tur trwają u obu tak samo długo.
+func _npc_use_own_actions(state: Node) -> void:
+	var ai := _get_ai()
+	for religion: Religion in state.all_religions():
+		if religion.id == state.player_religion_id or religion.defeated_at_turn != -1:
+			continue
+		var held_back := religion.action_id == OwnActionManager.DESERT_FATHER and _is_held_back(state, religion)
+		var choice := {} if held_back else ai.choose_own_action(state, religion, _only_target(state))
+		if choice.is_empty() or not ai.should_use_own_action():
+			continue
+		if choice["axis"] != "":
+			DoctrineManager.new().perform(state, religion, DoctrineManager.ACTION_IMPERIAL_COUNCIL, choice["axis"], choice["direction"])
+		else:
+			OwnActionManager.new().use(state, religion, choice["target_id"])
+
 func _apply_passive_pressure(state: Node) -> void:
 	var graph: ProvinceGraph = state.province_graph
 	var traits := TraitManager.new()
diff --git a/scripts/ui/TurnSummary.gd b/scripts/ui/TurnSummary.gd
index c6568ab..5f02162 100644
--- a/scripts/ui/TurnSummary.gd
+++ b/scripts/ui/TurnSummary.gd
@@ -62,6 +62,10 @@ static func _text_from_player(event: Dictionary, state: Node) -> String:
 		"support_called": return "Wzywasz na pomoc: %s (przeciwnik: %s)." % [other, _third(event, state)]
 		"support_refused": return "Odmawiasz pomocy w wojnie: %s (przeciwnik: %s)." % [other, _third(event, state)]
 		"support_ended": return "Zmęczenie kończy Twoje wsparcie w wojnie: %s (przeciwnik: %s)." % [other, _third(event, state)]
+		"umma_call": return "Wezwanie Ummy wzmacnia Twoją armię (przeciwnik: %s)." % other
+		"legate_sent": return "Wysyłasz legata: %s (zaufanie %+d)." % [other, event["amount"]]
+		"sacred_fire": return "Święty Ogień usuwa z Twojej prowincji obcą presję: %s (%s)." % [province, other]
+		"mecca_fair": return "Targ w Mekce, korzysta: %s." % other
 		"war_prestige": return "Prestiż za wynik wojny: %+d (przeciwnik: %s)." % [event["amount"], other]
 	return _unknown_kind(event)
 
@@ -101,6 +105,13 @@ static func _text_to_player(event: Dictionary, state: Node) -> String:
 		"support_called": return "Wezwanie na pomoc w wojnie: %s (przeciwnik: %s)." % [other, _third(event, state)]
 		"support_refused": return "Odmawia Ci pomocy w wojnie: %s (przeciwnik: %s)." % [other, _third(event, state)]
 		"support_ended": return "Zmęczenie kończy wsparcie dla Ciebie: %s (przeciwnik: %s)." % [other, _third(event, state)]
+		# NPC działa na początku rozliczenia, więc w podsumowaniu pierwsza tura premii i ochrony już minęła.
+		"umma_call": return "Wezwanie Ummy: armia przeciwnika jest silniejsza o %d%% jeszcze przez %s (%s)." % [
+			roundi(OwnActionManager.UMMA_ARMY_BONUS * 100), UIConstants.turns_text(OwnActionManager.UMMA_TURNS - 1), other]
+		"legate_sent": return "Przybywa do Ciebie legat papieski: %s (zaufanie %+d)." % [other, event["amount"]]
+		"sacred_fire": return "Święty Ogień usuwa Twoją presję i jeszcze przez %s nie dopuszcza nowej: %s (%s)." % [
+			UIConstants.turns_text(OwnActionManager.FIRE_TURNS - 1), province, other]
+		"mecca_fair": return "Targ w Mekce: współpraca gospodarcza rośnie o %d (%s)." % [int(OwnActionManager.FAIR_ECONOMY), other]
 		"war_prestige": return ""	# prestiż przeciwnika; własna zmiana ma osobne zdarzenie
 	return _unknown_kind(event)
 
````

- [ ] **Step 4: Uruchom testy ponownie**

To samo polecenie. Expected: PASS, bez `SCRIPT ERROR`. Potem pełny zestaw (polecenie niżej): bez błędów.

- [ ] **Step 5: Commit**

`feat: NPC używają własnych akcji (spec 23, etap 8b)` (z linią Co-Authored-By; dodaj też nowe pliki `.uid`)

### Task 3: zakładka Wiara i karta wyboru religii

Karta akcji pod kartą cechy, przycisk Soboru cesarskiego i opis akcji na ekranie wyboru. Przyciski „Przejdź do…” prowadzą do zakładek, w których akcja dostanie przycisk w następnym zadaniu.

**Files:**
- Modify: `scenes/ui/ReligionCard.tscn`
- Modify: `scenes/ui/faith/DoctrineActions.tscn`
- Modify: `scenes/ui/faith/FaithTab.tscn`
- Create: `scenes/ui/faith/OwnActionCard.tscn`
- Modify: `scripts/ui/MainShell.gd`
- Create: `scripts/ui/OwnActionTexts.gd`
- Modify: `scripts/ui/ReligionCard.gd`
- Modify: `scripts/ui/UIConstants.gd`
- Modify: `scripts/ui/faith/DoctrineActions.gd`
- Modify: `scripts/ui/faith/FaithTab.gd`
- Create: `scripts/ui/faith/OwnActionCard.gd`
- Create: `tests/ui/test_own_action_card.gd`
- Modify: `tests/ui/test_start_menu.gd`

- [ ] **Step 1: Testy**

````diff
diff --git a/tests/ui/test_own_action_card.gd b/tests/ui/test_own_action_card.gd
new file mode 100644
index 0000000..34f103d
--- /dev/null
+++ b/tests/ui/test_own_action_card.gd
@@ -0,0 +1,118 @@
+extends GutTest
+
+const GameStateScript := preload("res://scripts/engine/GameState.gd")
+const FaithTabScene := preload("res://scenes/ui/faith/FaithTab.tscn")
+const MainShellScene := preload("res://scenes/ui/MainShell.tscn")
+const EAST := "eastern_christianity"
+const WEST := "western_christianity"
+const ZORO := "zoroastrianism"
+const COPTS := "coptic_christianity"
+const ARABS := "arabian_paganism"
+const SLAVS := "slavic_paganism"
+
+func _state(player_id: String) -> Node:
+	var gs: Node = GameStateScript.new()
+	add_child_autofree(gs)
+	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
+	gs.initialize(player_id, ReligionLoader.with_provinces(
+		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
+	gs.get_player_religion().prestige = 100
+	return gs
+
+func _show(scene: PackedScene, gs: Node) -> Control:
+	var node: Control = scene.instantiate()
+	add_child_autofree(node)
+	await get_tree().process_frame
+	node.bind_state(gs)
+	return node
+
+func _card(gs: Node) -> OwnActionCard:
+	return (await _show(FaithTabScene, gs)).get_node("%OwnActionCard")
+
+func _text(node: Node, label: String) -> String:
+	return node.get_node("%" + label).text
+
+# === Teksty ===
+
+func test_every_action_has_a_name_and_a_description() -> void:
+	assert_eq(UIConstants.ACTION_INFO.size(), OwnActionManager.COSTS.size())
+	for id: String in OwnActionManager.COSTS:
+		assert_ne(UIConstants.ACTION_INFO[id]["name"], "", id)
+		assert_false(UIConstants.ACTION_INFO[id]["description"].contains("%d"), id)
+
+func test_every_block_reason_has_a_text() -> void:
+	var gs := _state(SLAVS)
+	for reason: String in ["game_over", "cooldown", "prestige", "target_defeated", "at_war", "full", "no_mecca", "no_partners",
+			"calm", "own", "alliance", "last_province", "in_transit", "too_far"]:
+		assert_ne(OwnActionTexts.block_text(gs, gs.get_player_religion(), reason), "Niedostępne.", reason)
+
+# === Karta w zakładce Wiara ===
+
+func test_card_uses_an_action_without_a_target() -> void:
+	var gs := _state(SLAVS)
+	for faction: Faction in gs.get_player_religion().factions:
+		faction.tension = 30.0
+	var tab: FaithTab = await _show(FaithTabScene, gs)
+	var card: OwnActionCard = tab.get_node("%OwnActionCard")
+	assert_eq(_text(card, "NameLabel"), "Własna akcja: Święto Kupały")
+	assert_eq(_text(card, "DescriptionLabel"), "Napięcie wszystkich frakcji spada o 10. Koszt 20 prestiżu, co 12 tur.")
+	assert_string_contains(_text(card, "StatusLabel"), "30→20")
+	var button: Button = card.get_node("%UseButton")
+	assert_eq(button.text, "Święto Kupały (20⚑)")
+	watch_signals(tab)
+	button.pressed.emit()
+	assert_signal_emitted(tab, "state_changed")
+	assert_eq(gs.get_player_religion().prestige, 80)
+	assert_true(button.disabled)
+	assert_eq(_text(card, "StatusLabel"), "Następne użycie za 12 tur.")
+
+func test_card_says_why_the_action_is_unavailable() -> void:
+	var gs := _state(ARABS)
+	var card := await _card(gs)
+	assert_string_contains(_text(card, "StatusLabel"), "Gotowa. Skorzystają: ")
+	gs.province_graph.get_province("mekka").owner = COPTS
+	card.refresh()
+	assert_eq(_text(card, "StatusLabel"), "Mekka nie należy do Ciebie.")
+	assert_true(card.get_node("%UseButton").disabled)
+
+func test_card_counts_down_the_umma_bonus() -> void:
+	var gs := _state("islam")
+	var card := await _card(gs)
+	assert_string_contains(_text(card, "StatusLabel"), "Nie prowadzisz teraz wojny")
+	card.get_node("%UseButton").pressed.emit()
+	assert_eq(_text(card, "StatusLabel"), "Armia jest silniejsza jeszcze przez 5 tur.\nNastępne użycie za 12 tur.")
+
+func test_card_hidden_without_an_action() -> void:
+	var gs := _state(SLAVS)
+	gs.get_player_religion().action_id = ""
+	assert_false((await _card(gs)).visible)
+
+func test_card_leads_to_the_tab_with_the_target() -> void:
+	for row: Array in [[WEST, "world"], [ZORO, "map"], [COPTS, "map"]]:
+		var shell: MainShell = await _show(MainShellScene, _state(row[0]))
+		shell.set_current_tab("faith")
+		shell.find_child("OwnActionCard", true, false).get_node("%UseButton").pressed.emit()
+		assert_eq(shell.get_node("%TabBar").current_tab, row[1], row[0])
+
+# === Sobór cesarski ===
+
+func test_imperial_council_button_sits_with_the_other_doctrine_actions() -> void:
+	var gs := _state(EAST)
+	var tab: FaithTab = await _show(FaithTabScene, gs)
+	assert_false(tab.get_node("%OwnActionCard").get_node("%UseButton").visible)
+	var doctrine: DoctrineActions = tab.get_node("%DoctrineActions")
+	var button: Button = doctrine.get_node("%ImperialCouncilButton")
+	assert_true(button.visible)
+	assert_true(button.disabled, "nie wybrano osi")
+	doctrine.get_node("%AButton").pressed.emit()
+	doctrine.get_node("%DownButton").pressed.emit()
+	assert_false(button.disabled)
+	for entry: Dictionary in DoctrineManager.new().preview(gs.get_player_religion(), DoctrineManager.ACTION_IMPERIAL_COUNCIL, "A", -1):
+		assert_string_contains(_text(doctrine, "PreviewLabel"), "cesarski %d→%d" % [
+			roundi(entry["faction"].tension), roundi(entry["tension_after"])])
+	var before: float = gs.get_player_religion().get_axis("A")
+	button.pressed.emit()
+	assert_eq(gs.get_player_religion().get_axis("A"), before - DoctrineManager.COUNCIL_MAX_DELTA)
+	assert_eq(gs.get_player_religion().prestige, 100)
+	assert_true(button.disabled)
+	assert_false((await _show(FaithTabScene, _state(WEST))).get_node("%DoctrineActions").get_node("%ImperialCouncilButton").visible)
diff --git a/tests/ui/test_own_action_card.gd.uid b/tests/ui/test_own_action_card.gd.uid
new file mode 100644
index 0000000..373ad8c
--- /dev/null
+++ b/tests/ui/test_own_action_card.gd.uid
@@ -0,0 +1 @@
+uid://cu28pdbfycn84
diff --git a/tests/ui/test_start_menu.gd b/tests/ui/test_start_menu.gd
index 910b330..35a9571 100644
--- a/tests/ui/test_start_menu.gd
+++ b/tests/ui/test_start_menu.gd
@@ -145,6 +145,11 @@ func test_the_card_describes_the_trait() -> void:
 	_map(m)._select("coptic_christianity")
 	assert_eq(_text(m, "TraitLabel"), "Cecha: Pamięć Pustynna. Obca presja w prowincjach tej religii rośnie o 25% wolniej.")
 
+func test_the_card_describes_the_own_action() -> void:
+	var m := await _instance_menu()
+	_map(m)._select("slavic_paganism")
+	assert_eq(_text(m, "ActionLabel"), "Akcja: Święto Kupały. Napięcie wszystkich frakcji spada o 10.")
+
 func test_every_card_fits_in_the_smallest_window() -> void:
 	var m := await _instance_menu()
 	for id: String in _map(m).area_ids():
````

- [ ] **Step 2: Uruchom testy**

Run: `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gexit "-gtest=res://tests/ui/test_own_action_card.gd,res://tests/ui/test_start_menu.gd,res://tests/ui/test_doctrine_actions.gd,res://tests/ui/test_faith_tab.gd"`
Expected: FAIL (brak klas, funkcji albo węzłów)

- [ ] **Step 3: Zmiana**

````diff
diff --git a/scenes/ui/ReligionCard.tscn b/scenes/ui/ReligionCard.tscn
index 201727c..2a0353c 100644
--- a/scenes/ui/ReligionCard.tscn
+++ b/scenes/ui/ReligionCard.tscn
@@ -10,15 +10,18 @@ script = ExtResource("1")
 
 [node name="VBox" type="VBoxContainer" parent="."]
 
-[node name="IconLabel" type="Label" parent="VBox"]
+[node name="Title" type="HBoxContainer" parent="VBox"]
+
+[node name="IconLabel" type="Label" parent="VBox/Title"]
 unique_name_in_owner = true
-theme_override_font_sizes/font_size = 36
+theme_override_font_sizes/font_size = 28
 horizontal_alignment = 1
 
-[node name="NameLabel" type="Label" parent="VBox"]
+[node name="NameLabel" type="Label" parent="VBox/Title"]
 unique_name_in_owner = true
+size_flags_horizontal = 3
 theme_type_variation = &"Heading"
-horizontal_alignment = 1
+vertical_alignment = 1
 autowrap_mode = 2
 
 [node name="Separator1" type="HSeparator" parent="VBox"]
@@ -36,6 +39,11 @@ unique_name_in_owner = true
 theme_type_variation = &"Caption"
 autowrap_mode = 2
 
+[node name="ActionLabel" type="Label" parent="VBox"]
+unique_name_in_owner = true
+theme_type_variation = &"Caption"
+autowrap_mode = 2
+
 [node name="Separator2" type="HSeparator" parent="VBox"]
 
 [node name="VictoryTitleLabel" type="Label" parent="VBox"]
diff --git a/scenes/ui/faith/DoctrineActions.tscn b/scenes/ui/faith/DoctrineActions.tscn
index 49b1d44..c636db0 100644
--- a/scenes/ui/faith/DoctrineActions.tscn
+++ b/scenes/ui/faith/DoctrineActions.tscn
@@ -53,6 +53,10 @@ size_flags_horizontal = 3
 unique_name_in_owner = true
 size_flags_horizontal = 3
 
+[node name="ImperialCouncilButton" type="Button" parent="."]
+unique_name_in_owner = true
+visible = false
+
 [node name="PreviewLabel" type="Label" parent="."]
 unique_name_in_owner = true
 autowrap_mode = 3
diff --git a/scenes/ui/faith/FaithTab.tscn b/scenes/ui/faith/FaithTab.tscn
index 3e7c5a3..b7dbdeb 100644
--- a/scenes/ui/faith/FaithTab.tscn
+++ b/scenes/ui/faith/FaithTab.tscn
@@ -1,4 +1,4 @@
-[gd_scene load_steps=7 format=3]
+[gd_scene load_steps=8 format=3]
 
 [ext_resource type="Script" path="res://scripts/ui/faith/FaithTab.gd" id="1"]
 [ext_resource type="PackedScene" path="res://scenes/ui/faith/AxisRadar.tscn" id="2"]
@@ -6,6 +6,7 @@
 [ext_resource type="PackedScene" path="res://scenes/ui/faith/DoctrineActions.tscn" id="5"]
 [ext_resource type="PackedScene" path="res://scenes/ui/faith/ScholarPanel.tscn" id="6"]
 [ext_resource type="PackedScene" path="res://scenes/ui/faith/IdeaInbox.tscn" id="7"]
+[ext_resource type="PackedScene" path="res://scenes/ui/faith/OwnActionCard.tscn" id="8"]
 
 [node name="FaithTab" type="Control"]
 script = ExtResource("1")
@@ -55,3 +56,7 @@ unique_name_in_owner = true
 [node name="TraitCard" parent="VBox/Scroll/Gutter/Manuscript" instance=ExtResource("3")]
 unique_name_in_owner = true
 size_flags_horizontal = 3
+
+[node name="OwnActionCard" parent="VBox/Scroll/Gutter/Manuscript" instance=ExtResource("8")]
+unique_name_in_owner = true
+size_flags_horizontal = 3
diff --git a/scenes/ui/faith/OwnActionCard.tscn b/scenes/ui/faith/OwnActionCard.tscn
new file mode 100644
index 0000000..c601b3b
--- /dev/null
+++ b/scenes/ui/faith/OwnActionCard.tscn
@@ -0,0 +1,26 @@
+[gd_scene load_steps=2 format=3]
+
+[ext_resource type="Script" path="res://scripts/ui/faith/OwnActionCard.gd" id="1"]
+
+[node name="OwnActionCard" type="PanelContainer"]
+script = ExtResource("1")
+
+[node name="VBox" type="VBoxContainer" parent="."]
+
+[node name="NameLabel" type="Label" parent="VBox"]
+unique_name_in_owner = true
+theme_type_variation = &"Heading"
+autowrap_mode = 3
+
+[node name="DescriptionLabel" type="Label" parent="VBox"]
+unique_name_in_owner = true
+autowrap_mode = 3
+theme_type_variation = &"Caption"
+
+[node name="StatusLabel" type="Label" parent="VBox"]
+unique_name_in_owner = true
+autowrap_mode = 3
+
+[node name="UseButton" type="Button" parent="VBox"]
+unique_name_in_owner = true
+size_flags_horizontal = 0
diff --git a/scripts/ui/MainShell.gd b/scripts/ui/MainShell.gd
index 89230d7..fa283eb 100644
--- a/scripts/ui/MainShell.gd
+++ b/scripts/ui/MainShell.gd
@@ -39,6 +39,7 @@ func _ready() -> void:
 	_faith_tab.state_changed.connect(_on_world_state_changed)
 	# Pod kursorem ląduje następna idea, a decyzji nie da się cofnąć.
 	_faith_tab.idea_decided.connect(_block_input_briefly)
+	_faith_tab.tab_requested.connect(set_current_tab)
 	_factions_tab.state_changed.connect(_on_world_state_changed)
 	if _world_tab.has_signal("state_changed"):
 		_world_tab.state_changed.connect(_on_world_state_changed)
diff --git a/scripts/ui/OwnActionTexts.gd b/scripts/ui/OwnActionTexts.gd
new file mode 100644
index 0000000..e94bbf9
--- /dev/null
+++ b/scripts/ui/OwnActionTexts.gd
@@ -0,0 +1,97 @@
+class_name OwnActionTexts
+extends RefCounted
+
+# Teksty o własnej akcji religii (spec 23, etap 8b). Nazwy i opisy są w UIConstants.ACTION_INFO.
+
+const BLOCK_TEXTS: Dictionary = {
+	"prestige": "Za mało prestiżu.",
+	"target_defeated": UIConstants.TARGET_DEFEATED_TEXT,
+	"at_war": "Toczycie ze sobą wojnę.",
+	"full": "Zaufanie jest już najwyższe.",
+	"no_mecca": "Mekka nie należy do Ciebie.",
+	"no_partners": "Nie masz sąsiada, z którym trwa pokój, a współpraca może jeszcze wzrosnąć.",
+	"calm": "Żadna frakcja nie czuje napięcia.",
+	"own": "To Twoja prowincja.",
+	"alliance": "Łączy Was sojusz: nie możesz nawracać ziem sojusznika.",
+	"last_province": "To ostatnia prowincja tej religii: nie da się jej nawrócić.",
+	"in_transit": "Twoi kaznodzieje już tu nauczają.",
+}
+
+# Nazwa akcji; "" = religia bez akcji (ze schizmy).
+static func action_name(religion: Religion) -> String:
+	return UIConstants.ACTION_INFO.get(religion.action_id, {}).get("name", "")
+
+# Jedna linia na kartę wyboru religii; bez ceny, bo karta musi zmieścić się w najmniejszym oknie.
+static func line(religion: Religion) -> String:
+	var name := action_name(religion)
+	return "" if name == "" else "Akcja: %s. %s" % [name, UIConstants.ACTION_INFO[religion.action_id]["description"]]
+
+static func price(religion: Religion) -> String:
+	var cost := OwnActionManager.new().cost(religion)
+	return "%s, co %s." % ["Bez kosztu" if cost == 0 else "Koszt %d prestiżu" % cost,
+		UIConstants.turns_text(OwnActionManager.COOLDOWNS[religion.action_id])]
+
+# Czy gracz może teraz użyć akcji; powodów, które zależą od celu, tu nie ma.
+static func status(state: Node, religion: Religion) -> String:
+	var actions := OwnActionManager.new()
+	var lines: Array[String] = []
+	if religion.army_bonus_until > state.current_turn:
+		lines.append("Armia jest silniejsza jeszcze przez %s." % UIConstants.turns_text(religion.army_bonus_until - state.current_turn))
+	for province: Province in state.province_graph.provinces_with_owner(religion.id):
+		if province.is_protected(state.current_turn):
+			lines.append(protection(province, state))
+	var reason := actions.ready_block_reason(state, religion)
+	if reason == "" and religion.action_id in [OwnActionManager.MECCA_FAIR, OwnActionManager.KUPALA_FEAST]:
+		reason = actions.block_reason(state, religion)
+	if reason == "" and religion.action_id == OwnActionManager.IMPERIAL_COUNCIL \
+			and religion.last_doctrine_action_turn == state.current_turn:
+		lines.append("Od następnej tury: w tej doktryna była już zmieniana.")
+	else:
+		lines.append(_ready_text(state, religion) if reason == "" else block_text(state, religion, reason))
+	return "\n".join(lines)
+
+static func block_text(state: Node, religion: Religion, reason: String) -> String:
+	match reason:
+		"":
+			return ""
+		"game_over":
+			return ProvinceActions.DEFEATED_TEXT if religion.defeated_at_turn != -1 else ProvinceActions.GAME_OVER_TEXT
+		"cooldown":
+			return "Następne użycie za %s." % UIConstants.turns_text(OwnActionManager.new().cooldown_left(state, religion))
+		"too_far":
+			return "Za daleko: mnich dotrze najwyżej %d kroki od Twoich ziem." % OwnActionManager.FATHER_RANGE
+	return BLOCK_TEXTS.get(reason, "Niedostępne.")
+
+# Stan ochrony prowincji; "" = brak.
+static func protection(province: Province, state: Node) -> String:
+	if not province.is_protected(state.current_turn):
+		return ""
+	return "Święty Ogień chroni prowincję %s jeszcze przez %s." % [
+		province.display_name, UIConstants.turns_text(province.protected_until - state.current_turn)]
+
+# Dopisek do prognozy kaznodziejów w chronionej prowincji; "" = brak ochrony.
+static func protection_delay(province: Province, state: Node) -> String:
+	if not province.is_protected(state.current_turn):
+		return ""
+	return " Bez skutku jeszcze przez %s: prowincję chroni Święty Ogień." % UIConstants.turns_text(
+		mini(province.protected_until - state.current_turn, PreacherManager.MISSION_TURNS))
+
+static func _ready_text(state: Node, religion: Religion) -> String:
+	match religion.action_id:
+		OwnActionManager.UMMA_CALL:
+			var at_war: bool = state.active_wars.any(func(war: War) -> bool: return war.has_side(religion.id))
+			return "Gotowa." if at_war else "Gotowa. Nie prowadzisz teraz wojny, więc premia może się zmarnować."
+		OwnActionManager.IMPERIAL_COUNCIL:
+			return "Gotowa. Wybierz oś i kierunek wyżej, w części „Tradycja i doktryna”."
+		OwnActionManager.PAPAL_LEGATE:
+			return "Gotowa. Wybierz religię w zakładce Świat."
+		OwnActionManager.SACRED_FIRE:
+			return "Gotowa. Wybierz swoją prowincję na mapie."
+		OwnActionManager.DESERT_FATHER:
+			return "Gotowa. Wybierz obcą prowincję na mapie."
+		OwnActionManager.MECCA_FAIR:
+			return "Gotowa. Skorzystają: %s." % DiplomacyTexts.names(state, OwnActionManager.new().fair_partners(state, religion))
+		OwnActionManager.KUPALA_FEAST:
+			return "Gotowa. Napięcie: %s." % ", ".join(religion.factions.map(func(f: Faction) -> String:
+				return "%s %d→%d" % [f.display_name, roundi(f.tension), roundi(maxf(0.0, f.tension - OwnActionManager.KUPALA_RELIEF))]))
+	return "Gotowa."
diff --git a/scripts/ui/OwnActionTexts.gd.uid b/scripts/ui/OwnActionTexts.gd.uid
new file mode 100644
index 0000000..baed0d0
--- /dev/null
+++ b/scripts/ui/OwnActionTexts.gd.uid
@@ -0,0 +1 @@
+uid://bh4dcyvbqdpd3
diff --git a/scripts/ui/ReligionCard.gd b/scripts/ui/ReligionCard.gd
index b2c8bb2..c869b5c 100644
--- a/scripts/ui/ReligionCard.gd
+++ b/scripts/ui/ReligionCard.gd
@@ -24,6 +24,7 @@ func show_religion(religion: Religion, state: Node) -> void:
 	%ProvincesLabel.text = "Prowincje: %d" % names.size()
 	%ProvinceNamesLabel.text = ", ".join(names)
 	%TraitLabel.text = TraitTexts.line(religion)
+	%ActionLabel.text = OwnActionTexts.line(religion)
 	var reason: String = VictoryManager.UNIQUE_VICTORIES[religion.id]
 	%VictoryNameLabel.text = GameOverDialog.reason_name(reason)
 	%VictoryRuleLabel.text = _rule_text(religion, reason, state)
diff --git a/scripts/ui/UIConstants.gd b/scripts/ui/UIConstants.gd
index b3b0ae1..aafa0a4 100644
--- a/scripts/ui/UIConstants.gd
+++ b/scripts/ui/UIConstants.gd
@@ -124,6 +124,40 @@ const TRAIT_INFO: Dictionary = {
 	},
 }
 
+# Własne akcje religii (spec 23, etap 8b). Liczby pochodzą z OwnActionManager; koszt i przerwę dopisuje OwnActionTexts.
+const ACTION_INFO: Dictionary = {
+	OwnActionManager.UMMA_CALL: {
+		"name": "Wezwanie Ummy",
+		"description": "Przez %d tur armia jest silniejsza o %d%% w ataku i w obronie." % [
+			OwnActionManager.UMMA_TURNS, OwnActionManager.UMMA_ARMY_BONUS * 100],
+	},
+	OwnActionManager.IMPERIAL_COUNCIL: {
+		"name": "Sobór cesarski",
+		"description": "Przesuwa oś o %d bez kosztu. Napięcie rozgniewanych frakcji rośnie o %d, a pozostałych o %d." % [
+			DoctrineManager.COUNCIL_MAX_DELTA, DoctrineManager.IMPERIAL_ANGERED_TENSION, DoctrineManager.FACTION_TENSION_FROM_SOBOR],
+	},
+	OwnActionManager.PAPAL_LEGATE: {
+		"name": "Legat papieski",
+		"description": "Podnosi zaufanie wybranej religii o %d." % OwnActionManager.LEGATE_TRUST,
+	},
+	OwnActionManager.SACRED_FIRE: {
+		"name": "Święty Ogień",
+		"description": "Usuwa obcą presję z własnej prowincji i przez %d tur nie dopuszcza nowej." % OwnActionManager.FIRE_TURNS,
+	},
+	OwnActionManager.DESERT_FATHER: {
+		"name": "Ojciec Pustyni",
+		"description": "Mnich naucza jak kaznodzieja, ale do %d kroków od ziem tej religii i poza limitem misji." % OwnActionManager.FATHER_RANGE,
+	},
+	OwnActionManager.MECCA_FAIR: {
+		"name": "Targ w Mekce",
+		"description": "Gdy religia ma Mekkę: współpraca gospodarcza z każdym sąsiadem, z którym nie ma wojny, rośnie o %d." % OwnActionManager.FAIR_ECONOMY,
+	},
+	OwnActionManager.KUPALA_FEAST: {
+		"name": "Święto Kupały",
+		"description": "Napięcie wszystkich frakcji spada o %d." % OwnActionManager.KUPALA_RELIEF,
+	},
+}
+
 # Faction phase colors — keys 0..3 muszą pokrywać wartości SchismManager.get_phase()
 # Test parytetu: tests/ui/test_faction_phase_parity.gd
 const FACTION_PHASE_COLORS: Dictionary = {
diff --git a/scripts/ui/faith/DoctrineActions.gd b/scripts/ui/faith/DoctrineActions.gd
index 64ce2e1..1b9e533 100644
--- a/scripts/ui/faith/DoctrineActions.gd
+++ b/scripts/ui/faith/DoctrineActions.gd
@@ -6,6 +6,7 @@ signal doctrine_changed
 const BLOCK_TEXTS: Dictionary = {
 	"invalid": "Wybierz oś i kierunek.",
 	"game_over": "Twoja rozgrywka jest już zakończona.",
+	"cooldown": "Przerwa po poprzednim jeszcze trwa.",
 	"used": "W tej turze doktryna była już zmieniana.",
 	"axis_limit": "Oś jest już na skraju.",
 	"prestige": "Za mało prestiżu.",
@@ -20,6 +21,7 @@ var _direction: int = 0
 @onready var _down_btn: Button = %DownButton
 @onready var _edict_btn: Button = %EdictButton
 @onready var _council_btn: Button = %CouncilButton
+@onready var _imperial_btn: Button = %ImperialCouncilButton	# własna akcja, tylko Chrześcijaństwo Wschodnie
 @onready var _preview_label: Label = %PreviewLabel
 
 func _ready() -> void:
@@ -31,6 +33,7 @@ func _ready() -> void:
 	_down_btn.pressed.connect(_on_direction_pressed.bind(-1))
 	_edict_btn.pressed.connect(_on_action_pressed.bind(DoctrineManager.ACTION_EDICT))
 	_council_btn.pressed.connect(_on_action_pressed.bind(DoctrineManager.ACTION_COUNCIL))
+	_imperial_btn.pressed.connect(_on_action_pressed.bind(DoctrineManager.ACTION_IMPERIAL_COUNCIL))
 	refresh()
 
 func bind_state(s: Node) -> void:
@@ -53,6 +56,8 @@ func refresh() -> void:
 	var dm := DoctrineManager.new()
 	_refresh_action(dm, religion, _edict_btn, DoctrineManager.ACTION_EDICT, "Edykt")
 	_refresh_action(dm, religion, _council_btn, DoctrineManager.ACTION_COUNCIL, "Sobór")
+	_imperial_btn.visible = religion.action_id == OwnActionManager.IMPERIAL_COUNCIL
+	_refresh_action(dm, religion, _imperial_btn, DoctrineManager.ACTION_IMPERIAL_COUNCIL, "Sobór cesarski")
 	_preview_label.text = _preview_text(dm, religion)
 
 func _refresh_action(dm: DoctrineManager, religion: Religion, btn: Button, kind: String, label: String) -> void:
@@ -80,12 +85,21 @@ func _preview_text(dm: DoctrineManager, religion: Religion) -> String:
 		lines.append("Edykt: %s" % BLOCK_TEXTS[edict_reason])
 	if council_reason != "":
 		lines.append("Sobór: %s" % BLOCK_TEXTS[council_reason])
+	var imperial: Array[Dictionary] = []
+	if _imperial_btn.visible:
+		var imperial_reason := dm.block_reason(state, religion, DoctrineManager.ACTION_IMPERIAL_COUNCIL, _axis, _direction)
+		if imperial_reason == "":
+			imperial = dm.preview(religion, DoctrineManager.ACTION_IMPERIAL_COUNCIL, _axis, _direction)
+		else:
+			lines.append("Sobór cesarski: %s" % OwnActionTexts.block_text(state, religion, imperial_reason))
 	lines.append("Napięcie frakcji:")
 	for i in edict.size():
 		var faction: Faction = edict[i]["faction"]
 		lines.append("%s: edykt %+.1f/turę · sobór %d→%d, potem %+.1f/turę" % [
 			faction.display_name, edict[i]["per_turn"],
 			roundi(faction.tension), roundi(council[i]["tension_after"]), council[i]["per_turn"]])
+		if not imperial.is_empty():
+			lines[-1] += " · cesarski %d→%d" % [roundi(faction.tension), roundi(imperial[i]["tension_after"])]
 	return "\n".join(lines)
 
 func _on_axis_pressed(axis: String) -> void:
diff --git a/scripts/ui/faith/FaithTab.gd b/scripts/ui/faith/FaithTab.gd
index cff2303..aaafd97 100644
--- a/scripts/ui/faith/FaithTab.gd
+++ b/scripts/ui/faith/FaithTab.gd
@@ -3,12 +3,14 @@ extends Control
 
 signal state_changed
 signal idea_decided
+signal tab_requested(tab_id: String)	# cel własnej akcji wybiera się w innej zakładce
 
 var state: Node = null
 var _seen_items: Array = []	# zawartość skrzynki przy poprzednim odświeżeniu
 
 @onready var _axis_radar: AxisRadar = %AxisRadar
 @onready var _trait_card: TraitCard = %TraitCard
+@onready var _own_action: OwnActionCard = %OwnActionCard
 @onready var _doctrine_actions: DoctrineActions = %DoctrineActions
 @onready var _scholar_panel: ScholarPanel = %ScholarPanel
 @onready var _idea_inbox: IdeaInbox = %IdeaInbox
@@ -23,12 +25,15 @@ func _ready() -> void:
 	if state != null:
 		_bind_children()
 	_doctrine_actions.doctrine_changed.connect(_on_doctrine_changed)
+	_own_action.action_used.connect(_on_doctrine_changed)
+	_own_action.target_requested.connect(func(tab_id: String) -> void: emit_signal("tab_requested", tab_id))
 	_scholar_panel.scholar_sent.connect(_on_doctrine_changed)
 	_idea_inbox.inbox_changed.connect(_on_inbox_changed)
 
 func _bind_children() -> void:
 	_axis_radar.bind_state(state)
 	_trait_card.bind_state(state)
+	_own_action.bind_state(state)
 	_doctrine_actions.bind_state(state)
 	_scholar_panel.bind_state(state)
 	_idea_inbox.bind_state(state)
@@ -46,6 +51,7 @@ func refresh() -> void:
 		return
 	_axis_radar.refresh()
 	_trait_card.refresh()
+	_own_action.refresh()
 	_doctrine_actions.refresh()
 	_scholar_panel.refresh()
 	_idea_inbox.refresh()
diff --git a/scripts/ui/faith/OwnActionCard.gd b/scripts/ui/faith/OwnActionCard.gd
new file mode 100644
index 0000000..063c5d2
--- /dev/null
+++ b/scripts/ui/faith/OwnActionCard.gd
@@ -0,0 +1,53 @@
+class_name OwnActionCard
+extends PanelContainer
+
+# Własna akcja religii gracza (spec 23, etap 8b): opis, stan i przycisk. Akcja z celem tylko przenosi do zakładki,
+# w której się go wybiera, a Sobór cesarski ma przycisk w DoctrineActions.
+signal action_used
+signal target_requested(tab_id: String)
+
+const TARGET_TABS: Dictionary = {
+	OwnActionManager.PAPAL_LEGATE: ["world", "Przejdź do zakładki Świat"],
+	OwnActionManager.SACRED_FIRE: ["map", "Przejdź do mapy"],
+	OwnActionManager.DESERT_FATHER: ["map", "Przejdź do mapy"],
+}
+
+var state: Node = null
+
+@onready var _name_label: Label = %NameLabel
+@onready var _description_label: Label = %DescriptionLabel
+@onready var _status_label: Label = %StatusLabel
+@onready var _use_btn: Button = %UseButton
+
+func _ready() -> void:
+	_use_btn.pressed.connect(_on_use_pressed)
+	refresh()
+
+func bind_state(s: Node) -> void:
+	state = s
+	if is_inside_tree():
+		refresh()
+
+func refresh() -> void:
+	var religion: Religion = null if state == null else state.get_player_religion()
+	visible = religion != null and OwnActionTexts.action_name(religion) != ""
+	if not visible:
+		return
+	_name_label.text = "Własna akcja: " + OwnActionTexts.action_name(religion)
+	_description_label.text = "%s %s" % [UIConstants.ACTION_INFO[religion.action_id]["description"], OwnActionTexts.price(religion)]
+	_status_label.text = OwnActionTexts.status(state, religion)
+	_use_btn.visible = religion.action_id != OwnActionManager.IMPERIAL_COUNCIL
+	if TARGET_TABS.has(religion.action_id):
+		_use_btn.text = TARGET_TABS[religion.action_id][1]
+		_use_btn.disabled = OwnActionManager.new().ready_block_reason(state, religion) != ""
+	else:
+		_use_btn.text = "%s (%d⚑)" % [OwnActionTexts.action_name(religion), OwnActionManager.new().cost(religion)]
+		_use_btn.disabled = OwnActionManager.new().block_reason(state, religion) != ""
+
+func _on_use_pressed() -> void:
+	var religion: Religion = state.get_player_religion()
+	if TARGET_TABS.has(religion.action_id):
+		emit_signal("target_requested", TARGET_TABS[religion.action_id][0])
+	elif OwnActionManager.new().use(state, religion):
+		refresh()
+		emit_signal("action_used")
diff --git a/scripts/ui/faith/OwnActionCard.gd.uid b/scripts/ui/faith/OwnActionCard.gd.uid
new file mode 100644
index 0000000..7a8ca32
--- /dev/null
+++ b/scripts/ui/faith/OwnActionCard.gd.uid
@@ -0,0 +1 @@
+uid://cam362cyt2ckb
````

- [ ] **Step 4: Uruchom testy ponownie**

To samo polecenie. Expected: PASS, bez `SCRIPT ERROR`. Potem pełny zestaw (polecenie niżej): bez błędów.

- [ ] **Step 5: Commit**

`feat: karta własnej akcji i Sobór cesarski w UI (spec 23, etap 8b)` (z linią Co-Authored-By; dodaj też nowe pliki `.uid`)

### Task 4: przyciski przy celu: Świat i mapa

Legat w `ActionPanel`, Święty Ogień i Ojciec Pustyni w `ProvinceActions`, informacja o ochronie w `ProvinceDetailPanel`.

**Files:**
- Modify: `scenes/ui/map/ProvinceActions.tscn`
- Modify: `scenes/ui/map/ProvinceDetailPanel.tscn`
- Modify: `scenes/ui/world/ActionPanel.tscn`
- Modify: `scripts/ui/map/MapTab.gd`
- Modify: `scripts/ui/map/ProvinceActions.gd`
- Modify: `scripts/ui/map/ProvinceDetailPanel.gd`
- Modify: `scripts/ui/world/ActionPanel.gd`
- Create: `tests/ui/test_own_action_targets.gd`

- [ ] **Step 1: Testy**

````diff
diff --git a/tests/ui/test_own_action_targets.gd b/tests/ui/test_own_action_targets.gd
new file mode 100644
index 0000000..5a2f6c5
--- /dev/null
+++ b/tests/ui/test_own_action_targets.gd
@@ -0,0 +1,121 @@
+extends GutTest
+
+const GameStateScript := preload("res://scripts/engine/GameState.gd")
+const ActionPanelScene := preload("res://scenes/ui/world/ActionPanel.tscn")
+const DetailPanelScene := preload("res://scenes/ui/map/ProvinceDetailPanel.tscn")
+const InputGuard := preload("res://tests/ui/input_guard.gd")
+const EAST := "eastern_christianity"
+const WEST := "western_christianity"
+const ZORO := "zoroastrianism"
+const COPTS := "coptic_christianity"
+
+func _state(player_id: String) -> Node:
+	var gs: Node = GameStateScript.new()
+	add_child_autofree(gs)
+	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
+	gs.initialize(player_id, ReligionLoader.with_provinces(
+		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
+	gs.get_player_religion().prestige = 100
+	return gs
+
+func _show(scene: PackedScene, gs: Node) -> Control:
+	var node: Control = scene.instantiate()
+	add_child_autofree(node)
+	await get_tree().process_frame
+	node.bind_state(gs)
+	return node
+
+func _text(node: Node, label: String) -> String:
+	return node.get_node("%" + label).text
+
+# === Legat ===
+
+func test_legate_button_in_the_world_tab() -> void:
+	var gs := _state(WEST)
+	var rel := DiplomacyManager.new().get_or_create_relation(gs, WEST, COPTS)
+	rel.theological_trust = 30.0
+	var panel: ActionPanel = await _show(ActionPanelScene, gs)
+	panel.set_target(COPTS)
+	var button: Button = panel.get_node("%LegateButton")
+	assert_true(button.visible)
+	assert_false(button.disabled)
+	assert_string_contains(_text(panel, "TermsLabel"), "zaufanie 30 → 45")
+	watch_signals(panel)
+	panel._guard_until_msec = 1
+	InputGuard.prolong(panel)
+	button.pressed.emit()
+	assert_eq(rel.theological_trust, 30.0, "drugi klik z dwukliku")
+	InputGuard.expire(panel)
+	button.pressed.emit()
+	assert_eq(rel.theological_trust, 45.0)
+	assert_signal_emitted(panel, "state_changed")
+	assert_true(button.disabled)
+
+func test_legate_button_belongs_to_the_west() -> void:
+	var panel: ActionPanel = await _show(ActionPanelScene, _state(EAST))
+	panel.set_target(COPTS)
+	assert_false(panel.get_node("%LegateButton").visible)
+
+# === Panel prowincji ===
+
+func test_sacred_fire_button_in_own_province() -> void:
+	var gs := _state(ZORO)
+	var province: Province = gs.province_graph.get_province("persepolis")
+	province.pressure["islam"] = 40.0
+	var panel: ProvinceDetailPanel = await _show(DetailPanelScene, gs)
+	panel.set_province("persepolis")
+	var actions: ProvinceActions = panel.get_node("%Actions")
+	var button: Button = actions.get_node("%OwnActionButton")
+	assert_true(button.is_visible_in_tree())
+	assert_false(panel.get_node("%ProtectionLabel").visible)
+	watch_signals(panel)
+	InputGuard.prolong(actions)
+	button.pressed.emit()
+	assert_eq(province.get_pressure("islam"), 40.0, "drugi klik z dwukliku")
+	InputGuard.expire(actions)
+	button.pressed.emit()
+	assert_signal_emitted_with_parameters(panel, "own_action_used", ["persepolis"])
+	assert_eq(province.get_pressure("islam"), 0.0)
+	assert_eq(_text(panel, "ProtectionLabel"), "Święty Ogień chroni prowincję %s jeszcze przez 5 tur." % province.display_name)
+	assert_true(button.disabled)
+	panel.set_province("mezopotamia")
+	assert_false(button.visible, "ogień tylko u siebie")
+
+func test_desert_father_button_in_a_foreign_province() -> void:
+	var gs := _state(COPTS)
+	var panel: ProvinceDetailPanel = await _show(DetailPanelScene, gs)
+	panel.set_province("mezopotamia")
+	var actions: ProvinceActions = panel.get_node("%Actions")
+	var button: Button = actions.get_node("%OwnActionButton")
+	assert_true(button.visible)
+	assert_true(OwnActionManager.new().block_reason(gs, gs.get_player_religion(), "mezopotamia") in ["last_province"])
+	assert_true(button.disabled)
+	gs.province_graph.get_province("lewant").protected_until = gs.current_turn + 2
+	panel.set_province("lewant")
+	assert_string_contains(_text(actions, "OwnActionInfoLabel"), "Bez skutku jeszcze przez 2 tury")
+	panel.set_province("jerozolima")
+	assert_false(_text(actions, "PreachInfoLabel").contains("Święty Ogień"))
+	gs.province_graph.get_province("jerozolima").protected_until = gs.current_turn + 2
+	panel.set_province("jerozolima")
+	assert_string_contains(_text(actions, "PreachInfoLabel"), "Bez skutku jeszcze przez 2 tury")
+	gs.province_graph.get_province("lewant").protected_until = 0
+	panel.set_province("lewant")
+	assert_false(button.disabled)
+	assert_string_contains(_text(actions, "OwnActionInfoLabel"), "przez 6 tur")
+	InputGuard.expire(actions)
+	button.pressed.emit()
+	assert_not_null(PreacherManager.new().mission_of(gs, COPTS, "lewant"))
+	panel.set_province("nowogrod")
+	assert_true(button.disabled)
+	panel.set_province("egipt")
+	assert_false(button.visible)
+
+func test_map_tab_reports_an_own_action() -> void:
+	var gs := _state(ZORO)
+	var tab: MapTab = await _show(preload("res://scenes/ui/map/MapTab.tscn"), gs)
+	var panel: ProvinceDetailPanel = tab.get_node("%DetailPanel")
+	panel.set_province("persepolis")
+	watch_signals(tab)
+	InputGuard.expire(panel.get_node("%Actions"))
+	panel.get_node("%Actions").get_node("%OwnActionButton").pressed.emit()
+	assert_signal_emitted(tab, "state_changed")
diff --git a/tests/ui/test_own_action_targets.gd.uid b/tests/ui/test_own_action_targets.gd.uid
new file mode 100644
index 0000000..223bdbf
--- /dev/null
+++ b/tests/ui/test_own_action_targets.gd.uid
@@ -0,0 +1 @@
+uid://blism4kies8jr
````

- [ ] **Step 2: Uruchom testy**

Run: `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gexit "-gtest=res://tests/ui/test_own_action_targets.gd,res://tests/ui/test_action_panel.gd,res://tests/ui/test_province_actions.gd,res://tests/ui/test_province_detail_panel.gd"`
Expected: FAIL (brak klas, funkcji albo węzłów)

- [ ] **Step 3: Zmiana**

````diff
diff --git a/scenes/ui/map/ProvinceActions.tscn b/scenes/ui/map/ProvinceActions.tscn
index 069948e..0a149c0 100644
--- a/scenes/ui/map/ProvinceActions.tscn
+++ b/scenes/ui/map/ProvinceActions.tscn
@@ -46,3 +46,13 @@ theme_type_variation = &"Caption"
 [node name="PreachButton" type="Button" parent="."]
 unique_name_in_owner = true
 text = "📖 Wyślij kaznodziejów"
+
+[node name="OwnActionInfoLabel" type="Label" parent="."]
+unique_name_in_owner = true
+visible = false
+autowrap_mode = 3
+theme_type_variation = &"Caption"
+
+[node name="OwnActionButton" type="Button" parent="."]
+unique_name_in_owner = true
+visible = false
diff --git a/scenes/ui/map/ProvinceDetailPanel.tscn b/scenes/ui/map/ProvinceDetailPanel.tscn
index 45105b7..f3ffbf8 100644
--- a/scenes/ui/map/ProvinceDetailPanel.tscn
+++ b/scenes/ui/map/ProvinceDetailPanel.tscn
@@ -32,6 +32,11 @@ unique_name_in_owner = true
 [node name="PressureTitle" type="Label" parent="Scroll/VBox"]
 text = "Presja religijna:"
 
+[node name="ProtectionLabel" type="Label" parent="Scroll/VBox"]
+unique_name_in_owner = true
+visible = false
+autowrap_mode = 3
+
 [node name="Pressure" parent="Scroll/VBox" instance=ExtResource("3")]
 unique_name_in_owner = true
 
diff --git a/scenes/ui/world/ActionPanel.tscn b/scenes/ui/world/ActionPanel.tscn
index 088d1c6..26b5d9b 100644
--- a/scenes/ui/world/ActionPanel.tscn
+++ b/scenes/ui/world/ActionPanel.tscn
@@ -91,6 +91,11 @@ text = "📜 Misjonarze"
 unique_name_in_owner = true
 text = "⚖ Sobór ekum."
 
+[node name="LegateButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
+unique_name_in_owner = true
+visible = false
+text = "🕊 Legat papieski"
+
 [node name="ConveneButton" type="Button" parent="IndicatorsHBox/RightCol/ActionsGrid"]
 unique_name_in_owner = true
 text = "🔻 Zwołaj koalicję"
diff --git a/scripts/ui/map/MapTab.gd b/scripts/ui/map/MapTab.gd
index 05888b9..119cd55 100644
--- a/scripts/ui/map/MapTab.gd
+++ b/scripts/ui/map/MapTab.gd
@@ -20,6 +20,7 @@ func _ready() -> void:
 	_detail_panel.province_attacked.connect(func(_province_id: String): emit_signal("state_changed"))
 	_detail_panel.missionaries_sent.connect(func(_target_id: String): emit_signal("state_changed"))
 	_detail_panel.preachers_sent.connect(func(_province_id: String): emit_signal("state_changed"))
+	_detail_panel.own_action_used.connect(func(_province_id: String): emit_signal("state_changed"))
 	_detail_panel.province_defended.connect(_on_province_defended)
 
 func bind_state(s: Node) -> void:
diff --git a/scripts/ui/map/ProvinceActions.gd b/scripts/ui/map/ProvinceActions.gd
index efc951f..1644c41 100644
--- a/scripts/ui/map/ProvinceActions.gd
+++ b/scripts/ui/map/ProvinceActions.gd
@@ -6,6 +6,7 @@ signal war_declared(defender_id: String, cb: String)
 signal province_attacked(province_id: String)
 signal missionaries_sent(target_id: String)
 signal preachers_sent(province_id: String)
+signal own_action_used(province_id: String)
 
 # Po zamknięciu listy CB i po wysłaniu kaznodziejów panel zmienia wysokość i inne
 # przyciski przeskakują pod kursor, więc drugie kliknięcie dwukliku nie może w nie trafić.
@@ -50,6 +51,8 @@ var _guard_until_msec: int = 0
 @onready var _mission_reason: Label = %MissionReasonLabel
 @onready var _preach_btn: Button = %PreachButton
 @onready var _preach_info: Label = %PreachInfoLabel
+@onready var _own_btn: Button = %OwnActionButton	# Święty Ogień albo Ojciec Pustyni
+@onready var _own_info: Label = %OwnActionInfoLabel
 @onready var _diplomacy_btn: Button = %DiplomacyButton
 @onready var _cb_picker: CBPicker = %CBPicker
 
@@ -57,6 +60,7 @@ func _ready() -> void:
 	_war_btn.pressed.connect(_on_war_pressed)
 	_mission_btn.pressed.connect(_on_mission_pressed)
 	_preach_btn.pressed.connect(_on_preach_pressed)
+	_own_btn.pressed.connect(_on_own_action_pressed)
 	_diplomacy_btn.pressed.connect(_on_diplomacy_pressed)
 	_attack_btn.pressed.connect(_on_attack_pressed)
 	_cb_picker.cb_chosen.connect(_on_cb_chosen)
@@ -84,6 +88,7 @@ func refresh() -> void:
 
 	_preach_btn.visible = not is_player_owned
 	_preach_info.visible = not is_player_owned
+	_refresh_own_action(player, prov)
 	if is_player_owned:
 		_refresh_recapture(player, prov)
 		_mission_btn.visible = false
@@ -101,9 +106,10 @@ func refresh() -> void:
 	_diplomacy_btn.disabled = false
 	_diplomacy_btn.tooltip_text = "Otwórz panel dyplomacji dla religii %s" % target.display_name
 
-# Czy panel ma co pokazać pod nagłówkiem akcji; we własnej prowincji tylko przy okupacji albo zaraz po jej odbiciu.
+# Czy panel ma co pokazać pod nagłówkiem akcji; we własnej prowincji tylko przy okupacji, zaraz po jej odbiciu
+# i gdy gracz ma Święty Ogień.
 func has_content() -> bool:
-	return _diplomacy_btn.visible or _attack_btn.visible
+	return _diplomacy_btn.visible or _attack_btn.visible or _own_btn.visible
 
 # "" = gracz może działać; inaczej powód blokady wszystkich akcji na mapie.
 func _closed_text(player: Religion) -> String:
@@ -234,6 +240,7 @@ func _refresh_preach_button(player: Religion, target: Religion) -> void:
 				UIConstants.format_number(pm.pressure_per_turn(state, state.province_graph.get_province(province_id))),
 				UIConstants.turns_text(PreacherManager.MISSION_TURNS), int(PreacherManager.SEND_TENSION),
 				PreacherManager.CONVERSION_TURNS, int(PreacherManager.CONVERSION_PRESSURE)]
+			_preach_info.text += OwnActionTexts.protection_delay(state.province_graph.get_province(province_id), state)
 			# Ostrzeżenie na początku opisu, który stoi nad przyciskiem.
 			_preach_info.text = (aggression_warning(state, target.id) + "\n" + _preach_info.text).strip_edges()
 		"game_over":
@@ -243,6 +250,30 @@ func _refresh_preach_button(player: Religion, target: Religion) -> void:
 		_:
 			_preach_info.text = PREACH_BLOCK_TEXTS.get(reason, "Niedostępne.")
 
+# Własna akcja z celem na mapie: Święty Ogień u siebie, Ojciec Pustyni u obcych.
+func _refresh_own_action(player: Religion, prov: Province) -> void:
+	var at_home := prov.owner == player.id
+	_own_btn.visible = player.action_id == (OwnActionManager.SACRED_FIRE if at_home else OwnActionManager.DESERT_FATHER)
+	_own_info.visible = _own_btn.visible
+	if not _own_btn.visible:
+		return
+	var actions := OwnActionManager.new()
+	var reason := actions.block_reason(state, player, prov.id)
+	_own_btn.disabled = reason != ""
+	_own_btn.text = "%s %s (%d⚑)" % ["🔥" if at_home else "🏜", OwnActionTexts.action_name(player), actions.cost(player)]
+	var pause := "Następny raz za %s." % UIConstants.turns_text(OwnActionManager.COOLDOWNS[player.action_id])
+	if reason != "":
+		_own_info.text = "%s: %s" % [OwnActionTexts.action_name(player), OwnActionTexts.block_text(state, player, reason)]
+	elif at_home:
+		_own_info.text = "Usuwa całą obcą presję i przez %s nie dopuszcza nowej. %s" % [
+			UIConstants.turns_text(OwnActionManager.FIRE_TURNS), pause]
+	else:
+		_own_info.text = "%s\nPresja +%s na turę przez %s, napięcie z właścicielem +%d. %s" % [
+			aggression_warning(state, prov.owner),
+			UIConstants.format_number(PreacherManager.new().pressure_per_turn(state, prov)),
+			UIConstants.turns_text(PreacherManager.MISSION_TURNS), int(PreacherManager.SEND_TENSION), pause]
+		_own_info.text = (_own_info.text + OwnActionTexts.protection_delay(prov, state)).strip_edges()
+
 func _on_war_pressed() -> void:
 	var prov: Province = state.province_graph.get_province(province_id)
 	var player: Religion = state.get_player_religion()
@@ -338,6 +369,15 @@ func _on_preach_pressed() -> void:
 		refresh()
 		_guard_next_click()
 
+func _on_own_action_pressed() -> void:
+	if _is_guarded():
+		return
+	if OwnActionManager.new().use(state, state.get_player_religion(), province_id):
+		_guard_next_click()
+		emit_signal("own_action_used", province_id)
+		refresh()
+		_guard_next_click()
+
 func _on_diplomacy_pressed() -> void:
 	if _is_guarded():
 		return
diff --git a/scripts/ui/map/ProvinceDetailPanel.gd b/scripts/ui/map/ProvinceDetailPanel.gd
index 0525f4a..6fcf852 100644
--- a/scripts/ui/map/ProvinceDetailPanel.gd
+++ b/scripts/ui/map/ProvinceDetailPanel.gd
@@ -7,12 +7,14 @@ signal province_attacked(province_id: String)
 signal missionaries_sent(target_id: String)
 signal preachers_sent(province_id: String)
 signal province_defended(province_id: String)
+signal own_action_used(province_id: String)
 
 var state: Node = null
 var current_province_id: String = ""
 
 @onready var _header: ProvinceDetailHeader = %Header
 @onready var _pressure: PressureBars = %Pressure
+@onready var _protection: Label = %ProtectionLabel
 @onready var _actions: ProvinceActions = %Actions
 @onready var _defense: DefenseActions = %Defense
 @onready var _scroll: ScrollContainer = %Scroll
@@ -26,6 +28,7 @@ func _ready() -> void:
 	_actions.province_attacked.connect(_on_attack)
 	_actions.missionaries_sent.connect(_on_missionaries)
 	_actions.preachers_sent.connect(_on_preachers)
+	_actions.own_action_used.connect(_on_own_action)
 	_defense.reacted.connect(_on_defended)
 
 func bind_state(s: Node) -> void:
@@ -40,6 +43,7 @@ func set_province(province_id: String) -> void:
 	_actions.bind(state, province_id)
 	_defense.bind(state, province_id)
 	_refresh_actions_heading()
+	_refresh_protection()
 	# Przewinięcie z poprzedniej prowincji mogłoby ukryć ostrzeżenie.
 	_scroll.scroll_vertical = 0
 	if not visible:
@@ -58,6 +62,13 @@ func refresh() -> void:
 		_actions.refresh()
 		_defense.refresh()
 		_refresh_actions_heading()
+		_refresh_protection()
+
+# Dotyczy też obcej prowincji: kaznodzieje nic tam teraz nie dodadzą.
+func _refresh_protection() -> void:
+	var province: Province = state.province_graph.get_province(current_province_id)
+	_protection.text = "" if province == null else OwnActionTexts.protection(province, state)
+	_protection.visible = _protection.text != ""
 
 # We własnej prowincji ProvinceActions pokazuje najwyżej odbicie spod okupacji.
 func _refresh_actions_heading() -> void:
@@ -85,6 +96,10 @@ func _on_preachers(province_id: String) -> void:
 	emit_signal("preachers_sent", province_id)
 	refresh()
 
+func _on_own_action(province_id: String) -> void:
+	emit_signal("own_action_used", province_id)
+	refresh()
+
 func _on_defended(province_id: String) -> void:
 	emit_signal("province_defended", province_id)
 	refresh()
diff --git a/scripts/ui/world/ActionPanel.gd b/scripts/ui/world/ActionPanel.gd
index b89fe7e..d58a6dd 100644
--- a/scripts/ui/world/ActionPanel.gd
+++ b/scripts/ui/world/ActionPanel.gd
@@ -26,6 +26,7 @@ var _guard_until_msec: int = 0
 @onready var _interdict_btn: Button = %InterdictButton
 @onready var _missionaries_btn: Button = %MissionariesButton
 @onready var _ecu_council_btn: Button = %EcuCouncilButton
+@onready var _legate_btn: Button = %LegateButton	# własna akcja, tylko Chrześcijaństwo Zachodnie
 @onready var _convene_btn: Button = %ConveneButton
 @onready var _leave_coalition_btn: Button = %LeaveCoalitionButton
 @onready var _vassal_patron_btn: Button = %VassalPatronButton
@@ -58,6 +59,7 @@ func _ready() -> void:
 	_interdict_btn.pressed.connect(_request_confirm.bind("interdykt"))
 	_missionaries_btn.pressed.connect(_invoke_missionaries)
 	_ecu_council_btn.pressed.connect(_show_picker.bind("sobor_ekum"))
+	_legate_btn.pressed.connect(_invoke_legate)
 	_convene_btn.pressed.connect(_request_confirm.bind("convene"))
 	_leave_coalition_btn.pressed.connect(_request_confirm.bind("leave_coalition"))
 	_vassal_patron_btn.pressed.connect(_invoke_vassal_patron)
@@ -151,7 +153,7 @@ func _cancel_pending() -> void:
 
 func _disable_buttons(reason: String) -> void:
 	for button: Button in [_alliance_btn, _break_alliance_btn, _interdict_btn, _missionaries_btn, _ecu_council_btn,
-			_convene_btn, _leave_coalition_btn, _vassal_patron_btn, _vassal_client_btn, _vassal_council_btn, _renounce_btn, _release_btn, _rewanz_btn]:
+			_legate_btn, _convene_btn, _leave_coalition_btn, _vassal_patron_btn, _vassal_client_btn, _vassal_council_btn, _renounce_btn, _release_btn, _rewanz_btn]:
 		button.disabled = true
 		button.tooltip_text = reason
 
@@ -240,6 +242,9 @@ func _refresh_buttons(player: Religion, target: Religion, rel: RelationState) ->
 		dm.action_cost(state, DiplomacyManager.MISSIONARIES_PRESTIGE_COST, player.id, target.id))
 	_refresh_action(_interdict_btn, "⛔ Interdykt", "Interdykt", DiplomacyTexts.interdict(state, player.id, target.id), terms,
 		DiplomacyManager.INTERDICT_PRESTIGE_COST)
+	_legate_btn.visible = player.action_id == OwnActionManager.PAPAL_LEGATE
+	if _legate_btn.visible:
+		_refresh_legate(player, target, rel, terms)
 	var coalition := CoalitionManager.new().find_against(state, target.id)
 	var is_member := coalition != null and player.id in coalition.members
 	_leave_coalition_btn.visible = is_member
@@ -274,6 +279,14 @@ func _refresh_buttons(player: Religion, target: Religion, rel: RelationState) ->
 	_rewanz_btn.tooltip_text = _rewanz_block_text(player, target) if _rewanz_btn.visible else ""
 	_rewanz_btn.disabled = _rewanz_btn.tooltip_text != ""
 
+func _refresh_legate(player: Religion, target: Religion, rel: RelationState, terms: Array[String]) -> void:
+	var actions := OwnActionManager.new()
+	_refresh_action(_legate_btn, "🕊 Legat papieski", "Legat papieski",
+		OwnActionTexts.block_text(state, player, actions.block_reason(state, player, target.id)), terms, actions.cost(player),
+		"zaufanie %s → %s, następny za %s." % [UIConstants.format_number(rel.theological_trust),
+			UIConstants.format_number(actions.legate_trust(state, player, target.id)),
+			UIConstants.turns_text(OwnActionManager.COOLDOWNS[OwnActionManager.PAPAL_LEGATE])])
+
 # Akcja, której warunki widać przed kliknięciem: koszt na przycisku, odpowiedź NPC albo powód odmowy pod przyciskami.
 func _refresh_action(button: Button, caption: String, term: String, blocked: String, terms: Array[String], cost: int = 0,
 		allowed: String = "możliwe.") -> void:
@@ -300,6 +313,13 @@ func _invoke_missionaries() -> void:
 	emit_signal("state_changed")
 	refresh()
 
+func _invoke_legate() -> void:
+	if _is_blocked():
+		return
+	var _ok := OwnActionManager.new().use(state, state.get_player_religion(), target_id)
+	emit_signal("state_changed")
+	refresh()
+
 func _invoke_vassal_patron() -> void:
 	if _is_blocked():
 		return
````

- [ ] **Step 4: Uruchom testy ponownie**

To samo polecenie. Expected: PASS, bez `SCRIPT ERROR`. Potem pełny zestaw (polecenie niżej): bez błędów.

- [ ] **Step 5: Commit**

`feat: legat, Święty Ogień i Ojciec Pustyni w UI (spec 23, etap 8b)` (z linią Co-Authored-By; dodaj też nowe pliki `.uid`)

### Task 5: CLAUDE.md

Zasady dla następnych zmian.

**Files:**
- Modify: `CLAUDE.md`

- [ ] **Step 1: Zmiana**

````diff
diff --git a/CLAUDE.md b/CLAUDE.md
index 0db1407..ac12d76 100644
--- a/CLAUDE.md
+++ b/CLAUDE.md
@@ -37,9 +37,9 @@ Godot resolves `class_name` declarations via `.godot/global_script_class_cache.c
 
 ### Stateless Manager pattern
 
-The engine layer is split into **data classes** (resources/data containers — `Religion`, `Province`, `Faction`, `War`, `RelationState`, `Coalition`, `MissionaryMission`, `Idea`, `DefeatEvent`, `PeaceOffer`, `PreacherMission`, `ProvinceGraph`) and **stateless Manager classes** (`TurnManager`, `WarManager`, `DiplomacyManager`, `DoctrineManager`, `SchismManager`, `VictoryManager`, `PreacherManager`, `ProposalManager`, `SupportManager`, `CoalitionManager`, `TraitManager`). Managers extend `RefCounted`, hold no state, and are instantiated per call (`var wm := WarManager.new()`). They take `state: Node` (GameState) as their first parameter and mutate it (`TraitManager` only reads).
+The engine layer is split into **data classes** (resources/data containers — `Religion`, `Province`, `Faction`, `War`, `RelationState`, `Coalition`, `MissionaryMission`, `Idea`, `DefeatEvent`, `PeaceOffer`, `PreacherMission`, `ProvinceGraph`) and **stateless Manager classes** (`TurnManager`, `WarManager`, `DiplomacyManager`, `DoctrineManager`, `SchismManager`, `VictoryManager`, `PreacherManager`, `ProposalManager`, `SupportManager`, `CoalitionManager`, `TraitManager`, `OwnActionManager`). Managers extend `RefCounted`, hold no state, and are instantiated per call (`var wm := WarManager.new()`). They take `state: Node` (GameState) as their first parameter and mutate it (`TraitManager` only reads).
 
-- **`TurnManager.process_turn(state)`** — orchestrates the end-of-turn pipeline in fixed order: clear `pending_peace_offers`, `pending_condemnations`, `pending_proposals`, `pending_coalition_invites`, refuse unanswered `pending_support_calls`, clear `turn_events` (świeże zdarzenia z `PLAYER_TURN_KINDS` zostają) → idea expiry → passive pressure → province prestige (holy sites, cecha Umma) → faction tensions → NPC faction responses → schisms → preachers (missions, pressure decay, NPC defence, conversion) → NPC scholar dispatch → NPC preacher dispatch → scholar missions → believer exodus → war weariness decay → peace prestige → active wars → NPC defeat resolution → NPC strikes (attacker, then defender) → NPC peace offers → NPC war declarations → NPC interdicts → NPC coalitions → NPC diplomacy → missionaries → diplomacy → resources → vassal revolts → `state.advance_turn()` → VictoryManager.check. Loaders (`ReligionLoader`, `ProvinceLoader`) parse JSON fixtures from `data/` (e.g. `provinces_historical.json` — 26 provinces with neighbors; shapes live in `map_geometry.json`).
+- **`TurnManager.process_turn(state)`** — orchestrates the end-of-turn pipeline in fixed order: clear `pending_peace_offers`, `pending_condemnations`, `pending_proposals`, `pending_coalition_invites`, refuse unanswered `pending_support_calls`, clear `turn_events` (świeże zdarzenia z `PLAYER_TURN_KINDS` zostają) → idea expiry → NPC own actions → passive pressure → province prestige (holy sites, cecha Umma) → faction tensions → NPC faction responses → schisms → preachers (missions, pressure decay, NPC defence, conversion) → NPC scholar dispatch → NPC preacher dispatch → scholar missions → believer exodus → war weariness decay → peace prestige → active wars → NPC defeat resolution → NPC strikes (attacker, then defender) → NPC peace offers → NPC war declarations → NPC interdicts → NPC coalitions → NPC diplomacy → missionaries → diplomacy → resources → vassal revolts → `state.advance_turn()` → VictoryManager.check. Loaders (`ReligionLoader`, `ProvinceLoader`) parse JSON fixtures from `data/` (e.g. `provinces_historical.json` — 26 provinces with neighbors; shapes live in `map_geometry.json`).
 - **Engine constants are tunable knobs** in each manager (`DiplomacyManager.ALLIANCE_PRESTIGE_COST`, `MISSIONARIES_EXCLUSIVITY_BLOCK`, etc.). Tests and UI **reference these constants directly** rather than hardcoding values — when thresholds shift, the dependent code stays correct.
 
 ### UI architecture
@@ -66,4 +66,4 @@ The engine layer is split into **data classes** (resources/data containers — `
 
 When implementing a new feature, the workflow is: spec → plan → per-task TDD via subagents. Don't shortcut by writing implementation before tests, and don't pollute commits with multiple tasks.
 
-Spec 23: etap jest ukończony dopiero, gdy mechaniki da się użyć z UI w prawdziwej grze. Napięcie frakcji liczone względem `baseline_axes`; w grze 7 religii z prowincjami. Edykt ±5 i sobór ±10 z zakładki Wiara, jedna akcja na turę; w każdej z 7 religii startowych każdy kierunek zmiany ma przeciwną frakcję. Wojna gracza (etap 3): bramki `WarManager.declare_block_reason` / `attack_block_reason` / `peace_block_reason` są wspólne dla UI, gracza i NPC; jedna wojna na parę religii; pokój traktatowy wymaga zgody (`propose_peace`), wyjątkiem jest klęska przy zmęczeniu 90; propozycje NPC do gracza czekają w `GameState.pending_peace_offers` na odpowiedź w okienku. Sojusz, wasalstwo, wspólna koalicja i wyczerpanie którejkolwiek strony wykluczają wypowiedzenie wojny. Etap 3b: `holy_land` i `zoroastrianism_renaissance` wymagają 20 kolejnych tur; liczniki Cytadeli Pustelniczej i Ziemi Świętych Gajów rosną dopiero z flagą `Religion.homeland_secured` (wygrana wojna albo zdobyta prowincja). Etap 3c: postęp zwycięstw w nagłówku pochodzi z `VictoryManager.victory_progress_list` (tabela `VICTORY_COUNTERS`). Wpis z warunkiem teraz niespełnionym zostaje na liście (`condition_met = false`), za wpisami ze spełnionym. Nowy licznik trzeba dopisać: do tej tabeli (ze stałą progu), do wartości domyślnych `victory_progress` w `update_counters`, do `_condition_met`, `victory_rule`, ewaluatora (`evaluate_universal_victory` / `evaluate_unique_victory`) i `GameOverDialog.REASON_LABELS`. Etap 4: `DoctrineManager.generate_idea(odbiorca, źródło)` przesuwa odbiorcę w stronę źródła i służy też za prognozę w UI; w słowniku misji uczonych `from_religion_id` to wysyłający, czyli odbiorca. Bramka `scholar_block_reason` jest wspólna dla gracza i NPC; idee uczonych i misjonarzy dostarcza `TurnManager._deliver_idea`, a gracz rozstrzyga je przez `decide_idea`. Etap 5a: `PreacherManager` trzyma reguły kaznodziejów, nawrócenia i obrony, wspólne dla gracza i NPC (`block_reason`, `react_block_reason`). Rozliczenie idzie po schizmach, żeby prognoza `will_split_next_turn` była prawdziwa. Właściciela prowincji w trakcie gry zmienia tylko `Province.change_owner`. Relacje startowe wczytuje `RelationLoader` ze `StartMenu`; `GameState.initialize` ich nie tworzy. Przez `TurnManager.NPC_GRACE_TURNS` tur NPC nie zaczynają wojen, kaznodziejów ani interdyktów; religia zaatakowana przez gracza (wojna, kaznodzieje, interdykt; `GameState.provoked_by_player`) może, ale tylko przeciw niemu. Koalicje (etap 7b) przeciw innym NPC działają od pierwszej tury; okres ochronny wstrzymuje tylko koalicję przeciw graczowi, chyba że sprowokował zwołującego. NPC broni zagrożonej prowincji z szansą `AIManager.AI_REACT_CHANCE` na turę. Nowe zdarzenie w podsumowaniu tury: `GameState.record_event` plus tekst w `TurnSummary`. Etap 5b: `DiplomacyManager` trzyma interdykt i dołączanie do potępienia (`interdict_block_reason`, `can_join_condemnation`), `break_alliance`, `renounce_suzerainty` i `release_vassal`; powód i szansę NPC ustala `AIManager.choose_interdict_target` / `should_interdict`. Propozycja dołączenia dla gracza czeka w `GameState.pending_condemnations` do najbliższego End Turn, w tym samym okienku co pokój. `interdict_grievance_until` i `condemned_until` to granice wyłączne: ostatnia tura to wartość minus 1. Rewanż trwa 10 pełnych tur po turze interdyktu. NPC nie potępia sojusznika, patrona ani wasala (`has_bond`) ani religii, z którą prowadzi wojnę. Tę samą religię ten sam autor, także gracz, potępia raz na `INTERDICT_REPEAT_TURNS` tur. Rewanż w zakładce Świat bierze powód blokady z `WarManager.declare_block_reason`, a teksty z `ProvinceActions.DECLARE_BLOCK_TEXTS`. Etap 6a: każda akcja dyplomatyczna ma w `DiplomacyManager` jedną bramkę `*_block_reason` (`alliance`, `council`, `missionaries`, `suzerainty`, `vassal_council`, `interdict`), wspólną dla gracza, NPC i UI; kody z przedrostkiem `npc_` to odmowa NPC i pojawiają się tylko, gdy o tej stronie nie decyduje gracz (`WarManager.player_decides`). Teksty powodów są w `DiplomacyTexts`; nowy kod wymaga tam tekstu. Otwarty wybór soboru w `ActionPanel` zależy od widoczności, nie od `_pending_action` (to pole ma tylko okno potwierdzenia). Koszt sojuszu, soboru i misjonarzy liczy `action_cost` (Hierarchia ×0,8, brak kontaktu ×1,5; `has_contact`). Sobór przesuwa obie strony o `council_shift`, para raz na `COUNCIL_REPEAT_TURNS` tur (`RelationState.council_turn`). Religii, która przegrała, nikt nie wypowie wojny (`target_defeated`) ani nie zaproponuje dyplomacji; wyjść z istniejącej więzi można. Prestiż za wojnę i `record_war_result` liczy wyłącznie `WarManager._end_war`; nowa droga zakończenia wojny musi przez nie przejść. Premia za pokój wynika z `RelationState.war_ended_turn` i `Religion.birth_turn` (`peace_turns`). `record_event` ma pola `amount` i `turn`; zdarzenia `war_prestige` z tury gracza przechodzą przez czyszczenie na początku `process_turn`, a od etapu 6b wszystkie rodzaje z `TurnManager.PLAYER_TURN_KINDS`. Etap 6b: `TurnManager._npc_diplomacy` działa od pierwszej tury. NPC najpierw wychodzi ze szkodliwych więzi (`AIManager.should_renounce_suzerainty`, `hostile_allies`), potem z szansą `AI_DIPLOMACY_CHANCE` wykonuje jedną akcję z `AIManager.choose_diplomatic_action` (patronat → sojusz → sobór → misjonarze). `AIManager` tylko wybiera; zakaz sprawdza bramka `*_block_reason`. Bramki zakładają relację pary, więc przegląd partnerów pyta najpierw `DiplomacyManager.find_relation`. W turze rozstania w patronacie albo zerwania sojuszu para nie jest dla siebie partnerem (`diplomatic_partners`; `RelationState.vassalage_ended_turn`, `alliance_ended_turn`), a `choose_patron` pomija też religię, z którą napięcie wynosi co najmniej `AI_DIPLOMACY_TENSION`. `VictoryManager._turns_to_defeat` liczy porażkę przez wasalstwo tylko graczowi. Oś soboru NPC wybiera `choose_council_axis`, nigdy wbrew frakcjom zwołującego. Umowy wymagające zgody idą przez `ProposalManager.submit`: między NPC od razu, do gracza przez `GameState.pending_proposals` i okienko. Do gracza trafia najwyżej jedna propozycja na `INTERVAL_TURNS` tur, licząc wszystkie NPC razem; religia, której odmówił, czeka 2 × `INTERVAL_TURNS` tur od swojej propozycji; między NPC limitu nie ma. Wygaśnięcie to nie odmowa. Nowe pole `GameState` musi czyścić `reset()`. `process_turn` na początku opróżnia tylko propozycje ważne do End Turn (`pending_peace_offers`, `pending_condemnations`, `pending_proposals`, od etapu 7b także `pending_coalition_invites`), nigdy terminów (`next_proposal_turn`, `proposal_refused_until`, `coalition_invite_after`); `pending_ideas` wygasają według `expires_turn`, a `pending_defeat_events` czekają na rozstrzygnięcie. Każdy koniec patronatu musi przejść przez `DiplomacyManager.end_vassalage` (przerwa `VASSALAGE_REPEAT_TURNS` tur dla pary). Religia z patronem nie przyjmuje wasali. Limit misjonarzy liczy wymiany według `MissionaryMission.initiator_id`. Wasali do zwycięstwa liczy `VictoryManager._vassal_count` (bez pokonanych). Nowe zdarzenie w podsumowaniu wymaga tekstu w `TurnSummary._text_from_player` i `_text_to_player`; jeśli powstaje w turze gracza, także wpisu w `PLAYER_TURN_KINDS` (inaczej zniknie przy czyszczeniu); jeśli ma być widoczne między NPC, wpisu w `WORLD_KINDS` i tekstu w `_world_text`. Test z całymi turami, który bada więzi albo zaufanie, wyłącza inicjatywę NPC przez `set_ai_override` (wzór: `NoDiplomacyAI` w `test_diplomacy_manager.gd`). Etap 7a: w wojnie uderzają obie strony przez jedną bramkę `WarManager.attack_block_reason(war, striker_id, province_id, state)`; `War.last_strike_turn` i `resting_until` są osobne dla każdej strony, a stanu `OCCUPYING` nie ma. Zdobycze napastnika są w `contested_provinces`, obrońcy w `counter_provinces`; czytaj je przez `provinces_occupied_by` i `occupier_id`, bo surowe listy mogą być nieaktualne. Okupuje najwyżej jedna strona: wynika to z powodu `own_land_first` i z `drop_lost_occupations` przed każdym uderzeniem, więc nowa droga zajęcia prowincji musi przejść przez `attack_province`. O pokoju, nagrodzie i `homeland_secured` decyduje to, kto okupuje albo anektował (`taker_id`), nie `attacker_id` (bez aneksji nadal liczą się role); w `_npc_offer_peace` okupant proponuje pierwszy. `battles_won` i `battles_lost` to bitwy wygrane przez napastnika i przez obrońcę, bez względu na to, kto uderzał. W zdarzeniach `occupied`, `recaptured` i `annexed` `from_id` traci, a `to_id` zyskuje. Test z całymi turami, który nie bada bitew, wyłącza je przez `should_attack_in_war` w podstawionym `AIManager`. Test podwójnego kliknięcia używa `tests/ui/input_guard.gd`, a blokadę w UI ustawia się przed sygnałem i ponownie po odświeżeniu. Etap 7b: szansę bitwy liczy tylko `WarManager.win_chance`, razem ze wsparciem (`SupportManager.support_strength`); nie licz jej z samego `compute_army_strength`. Kto komu pomaga, zapisuje `War` (`ally_supporters` zawsze po stronie obrońcy, `coalition_supporters` członek → strona); czytaj przez `SupportManager.supporters`. Sojusznik pomaga tylko na własnej ziemi obrońcy, koalicja wszędzie. Każda nowa droga wypowiedzenia wojny musi przejść przez `declare_war` (wzywa sojuszników i koalicję), zakończenia przez `_end_war`, zerwania sojuszu przez `break_alliance`, a wyjścia z koalicji przez `CoalitionManager.leave` albo `on_defeat`; tam kończy się wsparcie i znikają wezwania. Wspierający nie jest stroną wojny (`War.has_side`), dostaje +1 zmęczenia na turę za każdą wspieraną wojnę zamiast odpoczywać i odpada przy `SupportManager.WEARINESS_LIMIT` (60; to nie `is_exhausted`, czyli 81). `SupportManager.forecast` tworzy tymczasową `War` do oceny przed wypowiedzeniem: nigdy nie dodawaj jej do `active_wars`. Twórz ją osobno dla każdego casus belli, bo odejmuje jego koszt (`War.unpaid_prestige`, zero w prawdziwej wojnie); premia `CB_BONUS` mnoży siłę wszystkich stron, więc szansy nie zmienia. Casus belli NPC wybiera tylko `AIManager.choose_casus_belli`, wspólnie dla oceny szansy i wypowiedzenia. Zgody NPC (`accepts_support_call`, `accepts_coalition`) nie mogą losować, bo UI pokazuje je z góry. Koalicja ma jedną bramkę `CoalitionManager.block_reason`; na jeden cel przypada najwyżej jedna koalicja, a cel nigdy nie jest członkiem; nic nie powstaje samo. Powód daje `reason` (wojna zaczepna, `Religion.offensive_annexation_turn` przez `ANNEXATION_MEMORY_TURNS` tur razem z turą aneksji, `condemned_until`). Zmęczony zwołuje tylko przeciw religii, z którą sam walczy (`tired`), a zmęczonego członka, który sam walczy z celem, nikt nie wzywa z tytułu koalicji do wojen innych członków. Nowa koalicja i dołączenie do niej włączają pomoc tylko w wojnach z jej celem (`start_coalition_support`). Skutki odmowy, wyjścia i zerwania sojuszu dla UI liczą `SupportManager.lost_support` (wojny, w których religia przestanie pomagać), `lost_helpers` (kto przestanie pomagać jej) i `dropped_calls` (które inne wezwania znikną). W `ActionPanel` `OK` okienka potwierdzenia jest nieaktywne przez `ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC` (400 ms) po otwarciu, a po potwierdzeniu panel przez tyle samo nie przyjmuje kliknięć; test, który potem klika dalej, wywołuje `InputGuard.expire`. Kod `opposed` nie pozwala na sojusz ani patronat, gdy jedna z religii wspiera wroga drugiej w wojnie albo należy do koalicji przeciw niej. `pending_support_calls` bez odpowiedzi przy End Turn to odmowa, `pending_coalition_invites` nie; ważność przed pokazaniem sprawdzają `is_call_valid` i `is_invite_valid`. Zaproszenie wygasa razem z powodem koalicji, także gdy ona już działa. Jeśli w międzyczasie zwołał ją ktoś inny, zostaje ważne, o ile zapraszający do niej należy. Klęska którejkolwiek strony wojny usuwa wezwanie bez kary. Religia pokonana zawiera tylko biały pokój i nie bierze ziemi: czytaj `WarManager.claimable_provinces`, nie `provinces_occupied_by`, gdy chodzi o aneksję. Zdarzenie o trzech religiach używa pola `third_id` i potrzebuje też tekstu w `TurnSummary._text_with_player`. Zdarzenia z `VictoryManager.check` należą do zakończonej tury: `check` działa po `advance_turn()`, więc `process_turn` cofa im `turn` o 1; nowe zdarzenie zapisane po `advance_turn()` poza `check` też tego wymaga, inaczej rodzaj z `PLAYER_TURN_KINDS` wróci w następnym podsumowaniu. Test z całymi turami, w którym NPC ma wypowiedzieć wojnę, musi dać mu szansę co najmniej `AI_WAR_MIN_WIN_CHANCE`. Etap 8a: stałe cechy religii (`Religion.trait_id`) liczy wyłącznie `TraitManager`; reguły w innych managerach pytają go o premię albo mnożnik, a nie o identyfikator religii, więc prognozy (`win_chance`, `next_tension`, `preview_shift`, `mission_limit`, `pressure_per_turn`) uwzględniają cechy same. Tekst w UI nie może cytować samej stałej, którą zmienia cecha: limit misji to `mission_limit`, presja kaznodziejów `pressure_per_turn`, premia patrona `vassal_prestige`. Wzrost napięcia co turę liczy tylko `tension_step(religion, …)`; jednorazowych skoków (`Faction.add_tension`, np. po soborze) Cezaropapizm nie zmniejsza. Osłabienie z „Ziemi i Krwi” dotyczy uderzającego (`strike_factor` w `win_chance`), nigdy właściciela, który odbija swoją ziemię. Religia ze schizmy nie ma cechy. Nazwa i opis są w `UIConstants.TRAIT_INFO`, stan cechy gracza w `TraitTexts.status`; nowa cecha wymaga wpisu w `TRAIT_INFO`, a cecha z warunkiem albo licznikiem także gałęzi w `TraitTexts.status` (bez niej karta pokaże fałszywe „Działa zawsze.”). `test_random_games.gd` rozgrywa całe partie z losowym graczem każdą religią na trzech ziarnach i pilnuje reguł wsparcia i koalicji; gdy po zmianie liczb padnie asercja „w żadnej partii nie było…”, dobierz inne ziarna albo dodaj kolejne, nie usuwaj jej.
+Spec 23: etap jest ukończony dopiero, gdy mechaniki da się użyć z UI w prawdziwej grze. Napięcie frakcji liczone względem `baseline_axes`; w grze 7 religii z prowincjami. Edykt ±5 i sobór ±10 z zakładki Wiara, jedna akcja na turę; w każdej z 7 religii startowych każdy kierunek zmiany ma przeciwną frakcję. Wojna gracza (etap 3): bramki `WarManager.declare_block_reason` / `attack_block_reason` / `peace_block_reason` są wspólne dla UI, gracza i NPC; jedna wojna na parę religii; pokój traktatowy wymaga zgody (`propose_peace`), wyjątkiem jest klęska przy zmęczeniu 90; propozycje NPC do gracza czekają w `GameState.pending_peace_offers` na odpowiedź w okienku. Sojusz, wasalstwo, wspólna koalicja i wyczerpanie którejkolwiek strony wykluczają wypowiedzenie wojny. Etap 3b: `holy_land` i `zoroastrianism_renaissance` wymagają 20 kolejnych tur; liczniki Cytadeli Pustelniczej i Ziemi Świętych Gajów rosną dopiero z flagą `Religion.homeland_secured` (wygrana wojna albo zdobyta prowincja). Etap 3c: postęp zwycięstw w nagłówku pochodzi z `VictoryManager.victory_progress_list` (tabela `VICTORY_COUNTERS`). Wpis z warunkiem teraz niespełnionym zostaje na liście (`condition_met = false`), za wpisami ze spełnionym. Nowy licznik trzeba dopisać: do tej tabeli (ze stałą progu), do wartości domyślnych `victory_progress` w `update_counters`, do `_condition_met`, `victory_rule`, ewaluatora (`evaluate_universal_victory` / `evaluate_unique_victory`) i `GameOverDialog.REASON_LABELS`. Etap 4: `DoctrineManager.generate_idea(odbiorca, źródło)` przesuwa odbiorcę w stronę źródła i służy też za prognozę w UI; w słowniku misji uczonych `from_religion_id` to wysyłający, czyli odbiorca. Bramka `scholar_block_reason` jest wspólna dla gracza i NPC; idee uczonych i misjonarzy dostarcza `TurnManager._deliver_idea`, a gracz rozstrzyga je przez `decide_idea`. Etap 5a: `PreacherManager` trzyma reguły kaznodziejów, nawrócenia i obrony, wspólne dla gracza i NPC (`block_reason`, `react_block_reason`). Rozliczenie idzie po schizmach, żeby prognoza `will_split_next_turn` była prawdziwa. Właściciela prowincji w trakcie gry zmienia tylko `Province.change_owner`. Relacje startowe wczytuje `RelationLoader` ze `StartMenu`; `GameState.initialize` ich nie tworzy. Przez `TurnManager.NPC_GRACE_TURNS` tur NPC nie zaczynają wojen, kaznodziejów ani interdyktów; religia zaatakowana przez gracza (wojna, kaznodzieje, interdykt; `GameState.provoked_by_player`) może, ale tylko przeciw niemu. Koalicje (etap 7b) przeciw innym NPC działają od pierwszej tury; okres ochronny wstrzymuje tylko koalicję przeciw graczowi, chyba że sprowokował zwołującego. NPC broni zagrożonej prowincji z szansą `AIManager.AI_REACT_CHANCE` na turę. Nowe zdarzenie w podsumowaniu tury: `GameState.record_event` plus tekst w `TurnSummary`. Etap 5b: `DiplomacyManager` trzyma interdykt i dołączanie do potępienia (`interdict_block_reason`, `can_join_condemnation`), `break_alliance`, `renounce_suzerainty` i `release_vassal`; powód i szansę NPC ustala `AIManager.choose_interdict_target` / `should_interdict`. Propozycja dołączenia dla gracza czeka w `GameState.pending_condemnations` do najbliższego End Turn, w tym samym okienku co pokój. `interdict_grievance_until` i `condemned_until` to granice wyłączne: ostatnia tura to wartość minus 1. Rewanż trwa 10 pełnych tur po turze interdyktu. NPC nie potępia sojusznika, patrona ani wasala (`has_bond`) ani religii, z którą prowadzi wojnę. Tę samą religię ten sam autor, także gracz, potępia raz na `INTERDICT_REPEAT_TURNS` tur. Rewanż w zakładce Świat bierze powód blokady z `WarManager.declare_block_reason`, a teksty z `ProvinceActions.DECLARE_BLOCK_TEXTS`. Etap 6a: każda akcja dyplomatyczna ma w `DiplomacyManager` jedną bramkę `*_block_reason` (`alliance`, `council`, `missionaries`, `suzerainty`, `vassal_council`, `interdict`), wspólną dla gracza, NPC i UI; kody z przedrostkiem `npc_` to odmowa NPC i pojawiają się tylko, gdy o tej stronie nie decyduje gracz (`WarManager.player_decides`). Teksty powodów są w `DiplomacyTexts`; nowy kod wymaga tam tekstu. Otwarty wybór soboru w `ActionPanel` zależy od widoczności, nie od `_pending_action` (to pole ma tylko okno potwierdzenia). Koszt sojuszu, soboru i misjonarzy liczy `action_cost` (Hierarchia ×0,8, brak kontaktu ×1,5; `has_contact`). Sobór przesuwa obie strony o `council_shift`, para raz na `COUNCIL_REPEAT_TURNS` tur (`RelationState.council_turn`). Religii, która przegrała, nikt nie wypowie wojny (`target_defeated`) ani nie zaproponuje dyplomacji; wyjść z istniejącej więzi można. Prestiż za wojnę i `record_war_result` liczy wyłącznie `WarManager._end_war`; nowa droga zakończenia wojny musi przez nie przejść. Premia za pokój wynika z `RelationState.war_ended_turn` i `Religion.birth_turn` (`peace_turns`). `record_event` ma pola `amount` i `turn`; zdarzenia `war_prestige` z tury gracza przechodzą przez czyszczenie na początku `process_turn`, a od etapu 6b wszystkie rodzaje z `TurnManager.PLAYER_TURN_KINDS`. Etap 6b: `TurnManager._npc_diplomacy` działa od pierwszej tury. NPC najpierw wychodzi ze szkodliwych więzi (`AIManager.should_renounce_suzerainty`, `hostile_allies`), potem z szansą `AI_DIPLOMACY_CHANCE` wykonuje jedną akcję z `AIManager.choose_diplomatic_action` (patronat → sojusz → sobór → misjonarze). `AIManager` tylko wybiera; zakaz sprawdza bramka `*_block_reason`. Bramki zakładają relację pary, więc przegląd partnerów pyta najpierw `DiplomacyManager.find_relation`. W turze rozstania w patronacie albo zerwania sojuszu para nie jest dla siebie partnerem (`diplomatic_partners`; `RelationState.vassalage_ended_turn`, `alliance_ended_turn`), a `choose_patron` pomija też religię, z którą napięcie wynosi co najmniej `AI_DIPLOMACY_TENSION`. `VictoryManager._turns_to_defeat` liczy porażkę przez wasalstwo tylko graczowi. Oś soboru NPC wybiera `choose_council_axis`, nigdy wbrew frakcjom zwołującego. Umowy wymagające zgody idą przez `ProposalManager.submit`: między NPC od razu, do gracza przez `GameState.pending_proposals` i okienko. Do gracza trafia najwyżej jedna propozycja na `INTERVAL_TURNS` tur, licząc wszystkie NPC razem; religia, której odmówił, czeka 2 × `INTERVAL_TURNS` tur od swojej propozycji; między NPC limitu nie ma. Wygaśnięcie to nie odmowa. Nowe pole `GameState` musi czyścić `reset()`. `process_turn` na początku opróżnia tylko propozycje ważne do End Turn (`pending_peace_offers`, `pending_condemnations`, `pending_proposals`, od etapu 7b także `pending_coalition_invites`), nigdy terminów (`next_proposal_turn`, `proposal_refused_until`, `coalition_invite_after`); `pending_ideas` wygasają według `expires_turn`, a `pending_defeat_events` czekają na rozstrzygnięcie. Każdy koniec patronatu musi przejść przez `DiplomacyManager.end_vassalage` (przerwa `VASSALAGE_REPEAT_TURNS` tur dla pary). Religia z patronem nie przyjmuje wasali. Limit misjonarzy liczy wymiany według `MissionaryMission.initiator_id`. Wasali do zwycięstwa liczy `VictoryManager._vassal_count` (bez pokonanych). Nowe zdarzenie w podsumowaniu wymaga tekstu w `TurnSummary._text_from_player` i `_text_to_player`; jeśli powstaje w turze gracza, także wpisu w `PLAYER_TURN_KINDS` (inaczej zniknie przy czyszczeniu); jeśli ma być widoczne między NPC, wpisu w `WORLD_KINDS` i tekstu w `_world_text`. Test z całymi turami, który bada więzi albo zaufanie, wyłącza inicjatywę NPC przez `set_ai_override` (wzór: `NoDiplomacyAI` w `test_diplomacy_manager.gd`). Etap 7a: w wojnie uderzają obie strony przez jedną bramkę `WarManager.attack_block_reason(war, striker_id, province_id, state)`; `War.last_strike_turn` i `resting_until` są osobne dla każdej strony, a stanu `OCCUPYING` nie ma. Zdobycze napastnika są w `contested_provinces`, obrońcy w `counter_provinces`; czytaj je przez `provinces_occupied_by` i `occupier_id`, bo surowe listy mogą być nieaktualne. Okupuje najwyżej jedna strona: wynika to z powodu `own_land_first` i z `drop_lost_occupations` przed każdym uderzeniem, więc nowa droga zajęcia prowincji musi przejść przez `attack_province`. O pokoju, nagrodzie i `homeland_secured` decyduje to, kto okupuje albo anektował (`taker_id`), nie `attacker_id` (bez aneksji nadal liczą się role); w `_npc_offer_peace` okupant proponuje pierwszy. `battles_won` i `battles_lost` to bitwy wygrane przez napastnika i przez obrońcę, bez względu na to, kto uderzał. W zdarzeniach `occupied`, `recaptured` i `annexed` `from_id` traci, a `to_id` zyskuje. Test z całymi turami, który nie bada bitew, wyłącza je przez `should_attack_in_war` w podstawionym `AIManager`. Test podwójnego kliknięcia używa `tests/ui/input_guard.gd`, a blokadę w UI ustawia się przed sygnałem i ponownie po odświeżeniu. Etap 7b: szansę bitwy liczy tylko `WarManager.win_chance`, razem ze wsparciem (`SupportManager.support_strength`); nie licz jej z samego `compute_army_strength`. Kto komu pomaga, zapisuje `War` (`ally_supporters` zawsze po stronie obrońcy, `coalition_supporters` członek → strona); czytaj przez `SupportManager.supporters`. Sojusznik pomaga tylko na własnej ziemi obrońcy, koalicja wszędzie. Każda nowa droga wypowiedzenia wojny musi przejść przez `declare_war` (wzywa sojuszników i koalicję), zakończenia przez `_end_war`, zerwania sojuszu przez `break_alliance`, a wyjścia z koalicji przez `CoalitionManager.leave` albo `on_defeat`; tam kończy się wsparcie i znikają wezwania. Wspierający nie jest stroną wojny (`War.has_side`), dostaje +1 zmęczenia na turę za każdą wspieraną wojnę zamiast odpoczywać i odpada przy `SupportManager.WEARINESS_LIMIT` (60; to nie `is_exhausted`, czyli 81). `SupportManager.forecast` tworzy tymczasową `War` do oceny przed wypowiedzeniem: nigdy nie dodawaj jej do `active_wars`. Twórz ją osobno dla każdego casus belli, bo odejmuje jego koszt (`War.unpaid_prestige`, zero w prawdziwej wojnie); premia `CB_BONUS` mnoży siłę wszystkich stron, więc szansy nie zmienia. Casus belli NPC wybiera tylko `AIManager.choose_casus_belli`, wspólnie dla oceny szansy i wypowiedzenia. Zgody NPC (`accepts_support_call`, `accepts_coalition`) nie mogą losować, bo UI pokazuje je z góry. Koalicja ma jedną bramkę `CoalitionManager.block_reason`; na jeden cel przypada najwyżej jedna koalicja, a cel nigdy nie jest członkiem; nic nie powstaje samo. Powód daje `reason` (wojna zaczepna, `Religion.offensive_annexation_turn` przez `ANNEXATION_MEMORY_TURNS` tur razem z turą aneksji, `condemned_until`). Zmęczony zwołuje tylko przeciw religii, z którą sam walczy (`tired`), a zmęczonego członka, który sam walczy z celem, nikt nie wzywa z tytułu koalicji do wojen innych członków. Nowa koalicja i dołączenie do niej włączają pomoc tylko w wojnach z jej celem (`start_coalition_support`). Skutki odmowy, wyjścia i zerwania sojuszu dla UI liczą `SupportManager.lost_support` (wojny, w których religia przestanie pomagać), `lost_helpers` (kto przestanie pomagać jej) i `dropped_calls` (które inne wezwania znikną). W `ActionPanel` `OK` okienka potwierdzenia jest nieaktywne przez `ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC` (400 ms) po otwarciu, a po potwierdzeniu panel przez tyle samo nie przyjmuje kliknięć; test, który potem klika dalej, wywołuje `InputGuard.expire`. Kod `opposed` nie pozwala na sojusz ani patronat, gdy jedna z religii wspiera wroga drugiej w wojnie albo należy do koalicji przeciw niej. `pending_support_calls` bez odpowiedzi przy End Turn to odmowa, `pending_coalition_invites` nie; ważność przed pokazaniem sprawdzają `is_call_valid` i `is_invite_valid`. Zaproszenie wygasa razem z powodem koalicji, także gdy ona już działa. Jeśli w międzyczasie zwołał ją ktoś inny, zostaje ważne, o ile zapraszający do niej należy. Klęska którejkolwiek strony wojny usuwa wezwanie bez kary. Religia pokonana zawiera tylko biały pokój i nie bierze ziemi: czytaj `WarManager.claimable_provinces`, nie `provinces_occupied_by`, gdy chodzi o aneksję. Zdarzenie o trzech religiach używa pola `third_id` i potrzebuje też tekstu w `TurnSummary._text_with_player`. Zdarzenia z `VictoryManager.check` należą do zakończonej tury: `check` działa po `advance_turn()`, więc `process_turn` cofa im `turn` o 1; nowe zdarzenie zapisane po `advance_turn()` poza `check` też tego wymaga, inaczej rodzaj z `PLAYER_TURN_KINDS` wróci w następnym podsumowaniu. Test z całymi turami, w którym NPC ma wypowiedzieć wojnę, musi dać mu szansę co najmniej `AI_WAR_MIN_WIN_CHANCE`. Etap 8a: stałe cechy religii (`Religion.trait_id`) liczy wyłącznie `TraitManager`; reguły w innych managerach pytają go o premię albo mnożnik, a nie o identyfikator religii, więc prognozy (`win_chance`, `next_tension`, `preview_shift`, `mission_limit`, `pressure_per_turn`) uwzględniają cechy same. Tekst w UI nie może cytować samej stałej, którą zmienia cecha: limit misji to `mission_limit`, presja kaznodziejów `pressure_per_turn`, premia patrona `vassal_prestige`. Wzrost napięcia co turę liczy tylko `tension_step(religion, …)`; jednorazowych skoków (`Faction.add_tension`, np. po soborze) Cezaropapizm nie zmniejsza. Osłabienie z „Ziemi i Krwi” dotyczy uderzającego (`strike_factor` w `win_chance`), nigdy właściciela, który odbija swoją ziemię. Religia ze schizmy nie ma cechy. Nazwa i opis są w `UIConstants.TRAIT_INFO`, stan cechy gracza w `TraitTexts.status`; nowa cecha wymaga wpisu w `TRAIT_INFO`, a cecha z warunkiem albo licznikiem także gałęzi w `TraitTexts.status` (bez niej karta pokaże fałszywe „Działa zawsze.”). `test_random_games.gd` rozgrywa całe partie z losowym graczem każdą religią na trzech ziarnach i pilnuje reguł wsparcia i koalicji; gdy po zmianie liczb padnie asercja „w żadnej partii nie było…”, dobierz inne ziarna albo dodaj kolejne, nie usuwaj jej. Etap 8b: własną akcję religii (`Religion.action_id`; religia ze schizmy jej nie ma) wykonuje tylko `OwnActionManager.use`, wspólnie dla gracza i NPC; bramką jest `block_reason(state, religion, target_id)`, a koszty i przerwy są w `COSTS` i `COOLDOWNS`. Wyjątek: Sobór cesarski idzie przez `DoctrineManager.perform` z `ACTION_IMPERIAL_COUNCIL`, bo zajmuje akcję doktrynalną tury. `action_ready_turn`, `army_bonus_until` i `Province.protected_until` to granice wyłączne. Każda nowa droga dodawania presji musi pominąć prowincję z `is_protected`. Siła armii zależy od prestiżu, więc koszt Wezwania Ummy oddaje jej `army_prestige`, dopóki działa premia. Misja Ojca Pustyni (`PreacherMission.is_desert_father`) nie liczy się do limitu misji. NPC działają na początku `process_turn` (`_npc_use_own_actions`), żeby premie trwały u nich tyle co u gracza; powód i cel wybiera `AIManager.choose_own_action`, los `should_use_own_action`. Test z całymi turami, który bada zaufanie, współpracę, presję albo prestiż NPC, wyłącza akcje przez `should_use_own_action`. Nowa akcja wymaga wpisu w `UIConstants.ACTION_INFO`, tekstów powodów w `OwnActionTexts.BLOCK_TEXTS`, gałęzi w `_ready_text`, a akcja z celem także wpisu w `OwnActionCard.TARGET_TABS`. Karta wyboru religii ledwie mieści się w oknie 1280x720, więc dłuższy opis cechy albo akcji może ją przepełnić (pilnuje tego `test_every_card_fits_in_the_smallest_window`).
````

- [ ] **Step 2: Commit**

`docs: własne akcje w CLAUDE.md` (z linią Co-Authored-By; dodaj też nowe pliki `.uid`)

### Task 6: Sprawdzenie końcowe

- [ ] **Step 1:** Pełny zestaw testów. Expected: 104 skrypty, 1655 z 1655, bez `SCRIPT ERROR`. Zaktualizuj liczbę testów w `CLAUDE.md`.
- [ ] **Step 2:** Prawdziwe okno w 1280x720 i 1600x900: karta wyboru, karta akcji i użycie akcji każdą z 7 religii. Skrypt `/tmp/s8b-check.gd` (argumenty: katalog zrzutów, szerokość, wysokość); jeśli go nie ma, napisz podobny. Expected: `błędy: 0`. Zrzuty do `cmux-assets/spec-23-stage-8b/`; kilka obejrzyj.
- [ ] **Step 3:** 70 biernych partii (`/tmp/s8b-measure.gd`, po jednym procesie na religię) i porównanie z tabelą na początku planu.
- [ ] **Step 4:** Do specu 23 dopisz „8b: pomiar po wdrożeniu” z commitem, tabelą i uwagami do etapu 9 (rzadki Sobór cesarski, przewaga Zoroastryzmu). Commit: `docs: pomiar etapu 8b`.
