extends GutTest

# Całe partie z losowym graczem (spec 23, etapy 8a i 8b): po każdej turze sprawdzamy reguły wsparcia i koalicji
# oraz to, że w prowincji chronionej Świętym Ogniem nie ma obcej presji.
# Gracz korzysta z tych samych bramek co UI. Wynik partii nie jest tu ważny.
const GameStateScript := preload("res://scripts/engine/GameState.gd")
const TURNS := 80
const SEEDS: Array[int] = [7, 8, 9]

var wm := WarManager.new()
var dm := DiplomacyManager.new()
var cm := CoalitionManager.new()
var sm := SupportManager.new()
var pm := PreacherManager.new()
var _rng := RandomNumberGenerator.new()
var _seed := 0	# ziarno trwającej partii, do komunikatu naruszenia
var _broken: Array[String] = []
var _seen := {}	# co się wydarzyło we wszystkich partiach: dowód, że test nie jest pusty

func test_random_games_keep_support_and_coalition_rules() -> void:
	for game_seed: int in SEEDS:
		for player_id: String in VictoryManager.UNIQUE_VICTORIES:
			_play(player_id, game_seed)
	assert_eq(_broken, [] as Array[String])
	for what: String in ["wojna gracza", "uderzenie gracza", "wsparcie sojusznika", "wsparcie koalicji", "koalicja", "odpowiedź na wezwanie", "sojusz gracza", "własna akcja gracza", "Święty Ogień"]:
		assert_true(_seen.has(what), "w żadnej partii nie było: " + what)

func _play(player_id: String, game_seed: int) -> void:
	_seed = game_seed
	var gs: Node = GameStateScript.new()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	RelationLoader.apply_from_file(gs, "res://data/relations_historical.json")
	seed(game_seed)	# WarManager.attack_province używa globalnego randf()
	_rng.seed = game_seed
	var ai_rng := RandomNumberGenerator.new()
	ai_rng.seed = game_seed
	var tm := TurnManager.new()
	tm.set_ai_override(AIManager.new(ai_rng))
	for i in TURNS:
		_answer_everything(gs)
		_act(gs)
		_answer_everything(gs)
		_check(gs)
		tm.process_turn(gs)
		_check(gs)
		if gs.is_game_over() or gs.get_player_religion().defeated_at_turn != -1:
			break
	gs.free()

func _chance(p: float) -> bool:
	return _rng.randf() < p

func _pick(from: Array) -> Variant:
	return from[_rng.randi() % from.size()]

func _answer_everything(gs: Node) -> void:
	for event: DefeatEvent in gs.pending_defeat_events.duplicate():
		if event.religion_id == gs.player_religion_id:
			wm.resolve_defeat(event, _rng.randi() % event.options.size(), gs)
	for offer: PeaceOffer in gs.pending_peace_offers.duplicate():
		wm.answer_peace_offer(offer, _chance(0.4), gs)
	for offer: Dictionary in gs.pending_support_calls.duplicate():
		if sm.answer(gs, offer, sm.can_accept(gs, offer) and _chance(0.6)):
			_seen["odpowiedź na wezwanie"] = true
	for offer: Dictionary in gs.pending_coalition_invites.duplicate():
		cm.answer_invite(gs, offer, _chance(0.6))
	for offer: Dictionary in gs.pending_proposals.duplicate():
		ProposalManager.new().answer(gs, offer, _chance(0.7))
	for offer: Dictionary in gs.pending_condemnations.duplicate():
		dm.answer_condemnation(gs, offer, _chance(0.5))

func _act(gs: Node) -> void:
	var me: String = gs.player_religion_id
	if gs.is_game_over() or gs.get_player_religion().defeated_at_turn != -1:
		return
	for war: War in gs.active_wars.duplicate():
		if not war.has_side(me):
			continue
		var targets := wm.attackable_provinces(war, me, gs)
		if not targets.is_empty() and _chance(0.8):
			wm.attack_province(war, me, _pick(targets), gs)
			_seen["uderzenie gracza"] = true
		if _chance(0.3):
			wm.propose_peace(war, me, wm.annexation_terms(war, gs), gs)
	var others: Array = gs.all_religions().filter(func(r: Religion) -> bool: return r.id != me)
	var other: Religion = _pick(others)
	match _rng.randi() % 11:
		0, 1:
			var reasons := wm.declarable_casus_belli(gs.get_player_religion(), other, gs)
			if not reasons.is_empty() and wm.declare_war(me, other.id, _pick(reasons), gs) != null:
				_seen["wojna gracza"] = true
		2, 3:
			if dm.declare_alliance(gs, me, other.id):
				_seen["sojusz gracza"] = true
		4: dm.break_alliance(gs, me, other.id)
		5: cm.convene(gs, me, other.id)
		6: cm.leave(gs, me, other.id)
		7: dm.proclaim_interdict(gs, me, other.id)
		8: pm.dispatch(gs, me, _pick(gs.province_graph.all_provinces()).id)
		9, 10:
			if _use_own_action(gs):
				_seen["własna akcja gracza"] = true

func _use_own_action(gs: Node) -> bool:
	var player: Religion = gs.get_player_religion()
	if player.action_id == OwnActionManager.IMPERIAL_COUNCIL:
		return DoctrineManager.new().perform(gs, player, DoctrineManager.ACTION_IMPERIAL_COUNCIL, _pick(player.axes.keys()), _pick([-1, 1]))
	var actions := OwnActionManager.new()
	var ids: Array = gs.all_religions().map(func(r: Religion) -> String: return r.id) \
			+ gs.province_graph.all_provinces().map(func(p: Province) -> String: return p.id)
	var targets := ids.filter(func(id: String) -> bool: return actions.block_reason(gs, player, id) == "")
	return not targets.is_empty() and actions.use(gs, player, _pick(targets))

func _expect(ok: bool, gs: Node, what: String) -> void:
	if not ok:
		_broken.append("%s, ziarno %d, tura %d: %s" % [gs.player_religion_id, _seed, gs.current_turn, what])

func _check(gs: Node) -> void:
	for war: War in gs.active_wars:
		var helping: Array[String] = []
		for side_id: String in [war.attacker_id, war.defender_id]:
			for id: String in sm.supporters(war, side_id):
				_expect(not helping.has(id), gs, "%s wspiera obie strony" % id)
				helping.append(id)
				_expect(not war.has_side(id), gs, "%s wspiera we własnej wojnie" % id)
				_expect(gs.get_religion(id).defeated_at_turn == -1, gs, "pokonana religia %s wspiera" % id)
				_expect(not sm.is_tired(gs.get_religion(id)), gs, "zmęczona religia %s wspiera" % id)
		for id: String in war.ally_supporters:
			_seen["wsparcie sojusznika"] = true
			_expect(dm.find_relation(gs, id, war.defender_id).alliance_active, gs, "%s pomaga bez sojuszu" % id)
		for id: String in war.coalition_supporters:
			_seen["wsparcie koalicji"] = true
			_expect(cm.supported_side(gs, war, id) == war.coalition_supporters[id], gs, "%s pomaga bez koalicji" % id)
	for province: Province in gs.province_graph.all_provinces():
		if province.is_protected(gs.current_turn - 1):	# także w ostatniej turze ognia
			_seen["Święty Ogień"] = true
			for id: String in province.pressure:
				_expect(id == province.owner or province.get_pressure(id) == 0.0, gs, "obca presja w chronionej prowincji %s" % province.id)
	var targets: Array[String] = []
	for coalition: Coalition in gs.active_coalitions:
		_seen["koalicja"] = true
		_expect(not targets.has(coalition.target_id), gs, "dwie koalicje przeciw %s" % coalition.target_id)
		targets.append(coalition.target_id)
		_expect(coalition.members.size() >= 2, gs, "koalicja z jednym członkiem")
		_expect(not coalition.members.has(coalition.target_id), gs, "cel koalicji %s jest jej członkiem" % coalition.target_id)
		for war: War in gs.active_wars:
			_expect(not (coalition.members.has(war.attacker_id) and coalition.members.has(war.defender_id)), gs,
				"członkowie koalicji %s i %s walczą ze sobą" % [war.attacker_id, war.defender_id])
		_expect(gs.get_religion(coalition.target_id).defeated_at_turn == -1, gs, "koalicja przeciw pokonanej religii")
		for id: String in coalition.members:
			_expect(coalition.members.count(id) == 1, gs, "%s dwa razy w koalicji" % id)
			_expect(gs.get_religion(id).defeated_at_turn == -1, gs, "pokonana religia %s w koalicji" % id)
			_expect(not dm.has_bond(gs, id, coalition.target_id), gs, "%s ma więź z celem koalicji" % id)
	for offer: Dictionary in gs.pending_support_calls:
		_expect(gs.active_wars.has(offer["war"]), gs, "wezwanie %s do zakończonej wojny" % offer["religion_id"])
