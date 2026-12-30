extends SceneTree

# Partie z testowym graczem do pomiaru balansu (spec 23, etapy 9b-2 i 11). Uruchamia go measure.py.
# Ręcznie: godot --headless --path . -s res://tools/balance/measure.gd -- TRYB RELIGIA ZIARNO_OD ZIARNO_DO
# Tryby: passive (gracz tylko kończy turę), active (kaznodzieje i wojny), goal (dąży do własnego zwycięstwa).
# Jedna partia to wiersz: G|religia gracza|ziarno|zwycięzca|powód|tura|1, gdy to własne zwycięstwo zwycięzcy.

const MODES: Array[String] = ["passive", "active", "goal"]
const MAX_TURNS := VictoryManager.TURN_LIMIT + 60	# zapas: partia bez wyniku to błąd silnika

# Gracze aktywny i dążący.
const PREACH_MIN_PRESTIGE := 40			# kaznodziei wysyła tylko z zapasem prestiżu
const WAR_MIN_CHANCE := 0.5				# wojnę wypowiada przy takiej szansie bitwy
const ACTIVE_MAX_WEARINESS := 30.0		# nowej wojny aktywny gracz nie zaczyna przy większym zmęczeniu
# Gracz dążący.
const GOAL_MAX_WEARINESS := 15.0		# jest ostrożniejszy: wojny zaczyna tylko prawie wypoczęty
const GOAL_PEACE_WEARINESS := 45.0		# zmęczony prosi o biały pokój, gdy nie ma czego żądać
const GOAL_PREACH_AFTER_TURN := 24		# wcześniej nie nawraca (okres ochronny NPC z zapasem)
const GOAL_NEEDED_MIN_CHANCE := 0.35	# od tej szansy uderza najpierw w potrzebną prowincję
const GOAL_COUNCIL_MIN_GAP := 5.0		# mniejszą lukę w osi domyka edykt
const GOAL_COUNCIL_MIN_PRESTIGE := 50
const GOAL_FACTION_TENSION := 40.0		# od tego napięcia uspokaja frakcję
const GOAL_FACTION_BLOCKS_AT := 45.0	# a od tego nie robi soborów
# Religie Arabskie grają inaczej: najpierw oszczędzają, potem robią serię soborów; nie prowadzą dyplomacji,
# nie nawracają i nie zaczynają wojen.
const ARABIAN := "arabian_paganism"
const ARABIAN_SAVINGS := 450			# przy 350–400 nie wygrywa ani razu (spec 23)
const ARABIAN_FACTION_TENSION := 70.0
# Islam tylko się broni i nawraca: pierwsza wojna zaczepna ściąga na niego koalicję sąsiadów (spec 23).
const DEFENSIVE := "islam"

var _gs: Node
var _ai := AIManager.new()
var _wars := WarManager.new()
var _preachers := PreacherManager.new()
var _saved_up := false	# Religie Arabskie uzbierały już prestiż w tej partii

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 4 or not MODES.has(args[0]) or not VictoryManager.UNIQUE_VICTORIES.has(args[1]):
		printerr("użycie: -- passive|active|goal RELIGIA ZIARNO_OD ZIARNO_DO")
		quit(1)
		return
	_gs = root.get_node("GameState")
	for game_seed in range(int(args[2]), int(args[3])):
		_play(args[0], args[1], game_seed)
	quit()

func _play(mode: String, player_id: String, game_seed: int) -> void:
	seed(game_seed * 1000 + hash(player_id) % 997)
	_gs.reset()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	_gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	RelationLoader.apply_from_file(_gs, "res://data/relations_historical.json")
	_saved_up = false
	var turns := TurnManager.new()
	while _gs.game_outcome == null and _gs.current_turn < MAX_TURNS:
		var me: Religion = _gs.get_player_religion()
		if mode != "passive" and me.defeated_at_turn == -1:
			var goal := mode == "goal"
			if goal:
				_tend_faith(me)
				if me.id != ARABIAN:
					_use_diplomacy(me)
			if not goal or me.id != ARABIAN:
				_preach(me, goal)
				if not goal or me.id != DEFENSIVE:
					_start_war(me, goal)
			_fight(me, goal)
		if mode != "passive":
			_resolve_defeats(player_id)
		turns.process_turn(_gs)
	var outcome: GameOutcome = _gs.game_outcome
	var winner: String = outcome.winner_id if outcome else "-"
	var reason: String = outcome.reason if outcome else "-"
	print("G|%s|%d|%s|%s|%d|%d" % [player_id, game_seed, winner, reason,
		outcome.end_turn if outcome else MAX_TURNS, int(VictoryManager.UNIQUE_VICTORIES.get(winner, "") == reason)])

# Klęski gracza czekają na jego wybór (silnik rozstrzyga tylko NPC), więc wybiera tak jak NPC.
func _resolve_defeats(player_id: String) -> void:
	for event: DefeatEvent in _gs.pending_defeat_events.duplicate():
		if event.religion_id == player_id:
			_wars.resolve_defeat(event, _ai.choose_defeat_option(_gs.get_religion(player_id), event), _gs)

# Prowincje, o które dążący gracz walczy najpierw.
func _needed_ids(religion_id: String) -> Array:
	match religion_id:
		"islam":
			return [VictoryManager.ISLAM_MEKKA_ID, VictoryManager.ISLAM_JERUSALEM_ID]
		"western_christianity":
			return [VictoryManager.WESTERN_ROME_ID]
		"eastern_christianity":
			return VictoryManager.EAST_CHRISTIANITY_IDS
		"zoroastrianism":
			return [VictoryManager.ZOROASTRIANISM_PERSEPOLIS_ID]
		"coptic_christianity":
			return VictoryManager.COPTIC_CITADEL_IDS
		"arabian_paganism":
			return [VictoryManager.ARABIAN_MEKKA_ID]
		"slavic_paganism":
			return VictoryManager.SLAVIC_SACRED_GROVES_IDS
	return []

# Progi osi z warunków zwycięstwa: [oś, próg, kierunek].
func _axis_goals(religion_id: String) -> Array:
	match religion_id:
		"coptic_christianity":
			return [["D", VictoryManager.COPTIC_AXIS_D_REQUIRED, 1]]
		"arabian_paganism":
			return [["A", VictoryManager.ARABIAN_AXIS_A_REQUIRED, 1], ["B", VictoryManager.ARABIAN_AXIS_B_REQUIRED, 1],
				["C", VictoryManager.ARABIAN_AXIS_C_MAX, -1], ["D", VictoryManager.ARABIAN_AXIS_D_REQUIRED, 1]]
		"slavic_paganism":
			return [["A", VictoryManager.SLAVIC_AXIS_A_MAX, -1], ["B", VictoryManager.SLAVIC_AXIS_B_MAX, -1]]
	return []

# Uspokaja najbardziej napiętą frakcję, potem robi sobór albo edykt w stronę brakującej osi.
func _tend_faith(me: Religion) -> void:
	var calm_from := ARABIAN_FACTION_TENSION if me.id == ARABIAN else GOAL_FACTION_TENSION
	var worst: Faction = null
	for faction: Faction in me.factions:
		if faction.tension >= calm_from and (worst == null or faction.tension > worst.tension):
			worst = faction
	if worst != null:
		var schisms := SchismManager.new()
		if not schisms.respond(_gs, me, worst, "concession"):
			schisms.respond(_gs, me, worst, "suppress")
		if me.id != ARABIAN and worst.tension >= GOAL_FACTION_BLOCKS_AT:
			return
	if me.id == ARABIAN and not _saved_up:
		if me.prestige < ARABIAN_SAVINGS:
			return
		_saved_up = true
	for goal: Array in _axis_goals(me.id):
		var gap: float = (goal[1] - me.get_axis(goal[0])) * goal[2]
		if gap <= 0.0:
			continue
		var kind := "council" if gap > GOAL_COUNCIL_MIN_GAP and me.prestige >= GOAL_COUNCIL_MIN_PRESTIGE else "edict"
		if DoctrineManager.new().perform(_gs, me, kind, goal[0], goal[2]):
			return

# Dyplomacja i własna akcja tak, jak wybrałby je NPC.
func _use_diplomacy(me: Religion) -> void:
	var act: Dictionary = _ai.choose_diplomatic_action(_gs, me)
	var kind: String = act.get("kind", "")
	if kind == "missionaries":
		DiplomacyManager.new().send_missionaries(_gs, me.id, act["to_id"])
	elif kind != "" and kind != "patronage":
		ProposalManager.new().submit(_gs, kind, me.id, act["to_id"], act["axis"])
	var own: Dictionary = _ai.choose_own_action(_gs, me)
	if not own.is_empty() and me.action_id != OwnActionManager.IMPERIAL_COUNCIL:
		OwnActionManager.new().use(_gs, me, own["target_id"])

func _preach(me: Religion, goal: bool) -> void:
	if me.prestige < PREACH_MIN_PRESTIGE or (goal and _gs.current_turn <= GOAL_PREACH_AFTER_TURN):
		return
	var target: String = _ai.choose_preach_target(_gs, me)
	if target != "":
		_preachers.dispatch(_gs, me.id, target)

# Jedna wojna naraz, z pierwszym sąsiadem dającym dość szans; dążący zaczyna od tych, którzy mają potrzebne ziemie.
func _start_war(me: Religion, goal: bool) -> void:
	if _gs.active_wars.any(func(war: War) -> bool: return war.has_side(me.id)):
		return
	if me.war_weariness >= (GOAL_MAX_WEARINESS if goal else ACTIVE_MAX_WEARINESS):
		return
	var foes: Array = _gs.all_religions()
	if goal:
		foes.sort_custom(func(x: Religion, y: Religion) -> bool: return _needed_from(me.id, x.id) > _needed_from(me.id, y.id))
	for foe: Religion in foes:
		if foe.id == me.id or not _wars.shares_border(me.id, foe.id, _gs):
			continue
		for reason: String in _wars.declarable_casus_belli(me, foe, _gs):
			var forecast := SupportManager.new().forecast(_gs, me.id, foe.id, reason)
			if _ai.best_attack_chance(forecast, _gs) >= WAR_MIN_CHANCE:
				_wars.declare_war(me.id, foe.id, reason, _gs)
				return

func _needed_from(player_id: String, other_id: String) -> int:
	return _needed_ids(player_id).filter(func(id: String) -> bool:
		var province: Province = _gs.province_graph.get_province(id)
		return province != null and province.owner == other_id).size()

# Uderza tam, gdzie szansa jest największa, a potem rozważa pokój.
func _fight(me: Religion, goal: bool) -> void:
	var needed := _needed_ids(me.id)
	for war: War in _gs.active_wars.duplicate():
		if not war.has_side(me.id):
			continue
		var best := ""
		var best_score := 0.0
		for id: String in _wars.attackable_provinces(war, me.id, _gs):
			var score: float = _wars.win_chance(war, me.id, id, _gs)
			if goal and score >= GOAL_NEEDED_MIN_CHANCE and needed.has(id):
				score += 1.0	# przed każdą niepotrzebną
			if score > best_score:
				best_score = score
				best = id
		if best != "":
			_wars.attack_province(war, me.id, best, _gs)
		if goal and me.war_weariness > GOAL_PEACE_WEARINESS and _wars.claimable_provinces(war, me.id, _gs).is_empty():
			_wars.propose_peace(war, me.id, {}, _gs)
		elif _ai.should_offer_peace(war, me.id, _gs):
			_wars.propose_peace(war, me.id, _ai.compose_peace_terms(war, me.id, _gs), _gs)
