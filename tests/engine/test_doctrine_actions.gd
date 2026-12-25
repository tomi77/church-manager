extends GutTest

const GameStateScript := preload("res://scripts/engine/GameState.gd")

func _state(player_id: String = "western_christianity") -> Node:
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	autofree(gs)
	return gs

func test_edict_shifts_by_five_and_charges() -> void:
	var gs := _state()
	var r: Religion = gs.get_player_religion()
	var before := r.get_axis("B")
	var prestige := r.prestige
	assert_true(DoctrineManager.new().perform(gs, r, DoctrineManager.ACTION_EDICT, "B", -1))
	assert_eq(r.get_axis("B"), before - 5.0)
	assert_eq(r.prestige, prestige - DoctrineManager.EDICT_PRESTIGE_COST)

func test_council_shifts_by_ten_and_tenses_every_faction() -> void:
	var gs := _state()
	var r: Religion = gs.get_player_religion()
	var before := r.get_axis("B")
	assert_true(DoctrineManager.new().perform(gs, r, DoctrineManager.ACTION_COUNCIL, "B", -1))
	assert_eq(r.get_axis("B"), before - 10.0)
	for f: Faction in r.factions:
		assert_eq(f.tension, 28.0, f.id)

func test_call_sobor_clamps_delta() -> void:
	var gs := _state()
	var r: Religion = gs.get_player_religion()
	var before := r.get_axis("B")
	DoctrineManager.new().call_sobor(r, "B", -40.0)
	assert_eq(r.get_axis("B"), before - DoctrineManager.COUNCIL_MAX_DELTA)

func test_one_action_per_turn() -> void:
	var gs := _state()
	var r: Religion = gs.get_player_religion()
	var dm := DoctrineManager.new()
	assert_true(dm.perform(gs, r, DoctrineManager.ACTION_EDICT, "B", -1))
	var prestige := r.prestige
	assert_eq(dm.block_reason(gs, r, DoctrineManager.ACTION_COUNCIL, "A", 1), "used")
	assert_false(dm.perform(gs, r, DoctrineManager.ACTION_COUNCIL, "A", 1))
	assert_eq(r.prestige, prestige)
	gs.advance_turn()
	assert_eq(dm.block_reason(gs, r, DoctrineManager.ACTION_COUNCIL, "A", 1), "")

func test_refusals_cost_nothing_and_keep_the_turn_action() -> void:
	var gs := _state()
	var r: Religion = gs.get_player_religion()
	var dm := DoctrineManager.new()
	var prestige := r.prestige
	assert_eq(dm.block_reason(gs, r, DoctrineManager.ACTION_EDICT, "X", 1), "invalid")
	assert_eq(dm.block_reason(gs, r, DoctrineManager.ACTION_EDICT, "A", 0), "invalid")
	assert_eq(dm.block_reason(gs, r, "other", "A", 1), "invalid")
	r.axes["A"] = 100.0
	assert_eq(dm.block_reason(gs, r, DoctrineManager.ACTION_EDICT, "A", 1), "axis_limit")
	assert_false(dm.perform(gs, r, DoctrineManager.ACTION_EDICT, "A", 1))
	assert_eq(r.prestige, prestige)
	r.prestige = DoctrineManager.EDICT_PRESTIGE_COST - 1
	assert_eq(dm.block_reason(gs, r, DoctrineManager.ACTION_EDICT, "B", -1), "prestige")
	r.prestige = 100
	r.defeated_at_turn = 1
	assert_eq(dm.block_reason(gs, r, DoctrineManager.ACTION_EDICT, "B", -1), "game_over")

func test_preview_matches_the_real_outcome() -> void:
	for kind: String in [DoctrineManager.ACTION_EDICT, DoctrineManager.ACTION_COUNCIL]:
		var gs := _state()
		var r: Religion = gs.get_player_religion()
		var dm := DoctrineManager.new()
		var preview := dm.preview(r, kind, "B", -1)
		assert_eq(preview.size(), r.factions.size())
		dm.perform(gs, r, kind, "B", -1)
		for entry: Dictionary in preview:
			var f: Faction = entry["faction"]
			assert_almost_eq(f.tension, float(entry["tension_after"]), 0.001, f.id)
			assert_almost_eq(TurnManager.next_tension(r, f) - f.tension, float(entry["per_turn"]), 0.001, f.id)

func test_preview_does_not_change_state() -> void:
	var gs := _state()
	var r: Religion = gs.get_player_religion()
	var axes := r.axes.duplicate()
	DoctrineManager.new().preview(r, DoctrineManager.ACTION_COUNCIL, "B", -1)
	assert_eq(r.axes, axes)
	assert_eq(r.factions[0].tension, 20.0)

func test_preview_shift_has_no_jolt_and_matches_the_real_outcome() -> void:
	var gs := _state()
	var r: Religion = gs.get_player_religion()
	var preview := DoctrineManager.new().preview_shift(r, "B", -8.0)
	assert_eq(preview.size(), r.factions.size())
	r.shift_axis("B", -8.0)
	for entry: Dictionary in preview:
		var f: Faction = entry["faction"]
		assert_almost_eq(float(entry["tension_after"]), f.tension, 0.001, f.id)
		assert_almost_eq(TurnManager.next_tension(r, f) - f.tension, float(entry["per_turn"]), 0.001, f.id)

func _angered(r: Religion, delta: float) -> Array:
	return DoctrineManager.new().preview_shift(r, "B", delta) \
		.filter(func(entry: Dictionary) -> bool: return entry["angered"]) \
		.map(func(entry: Dictionary) -> String: return entry["faction"].id)

# Zachód startuje z B 80: Papiestwo chce więcej Hierarchii, Reformatorzy mniej.
func test_only_a_shift_away_from_the_baseline_angers() -> void:
	var r: Religion = _state().get_player_religion()
	assert_eq(_angered(r, -8.0), ["papiestwo"])
	assert_eq(_angered(r, 8.0), ["reformatorzy"])
	r.axes["B"] = 90.0
	assert_eq(_angered(r, -8.0), [], "powrót w stronę punktu wyjścia")
	assert_eq(_angered(r, -15.0), ["papiestwo"], "przejście na drugą stronę")
