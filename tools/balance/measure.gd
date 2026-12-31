extends SceneTree

# Partie z testowym graczem do pomiaru balansu (spec 23, etapy 9b-2, 9d-1, 9d-2, 9e i 11). Uruchamia go measure.py.
# Ręcznie: godot --headless --path . -s res://tools/balance/measure.gd -- TRYB RELIGIA ZIARNO_OD ZIARNO_DO
# Tryby: passive (gracz tylko kończy turę), builder (bierny, ale buduje świątynie), pious (bierny, ale modli się, gdy tylko może),
# both (modli się i buduje), feasting (bierny, ale świętuje, gdy tylko może),
# helping (bierny, ale wysyła pomoc przy każdym cudzym kataklizmie), active (kaznodzieje i wojny),
# goal (dąży do własnego zwycięstwa). Active i goal modlą się i świętują jak NPC; dążące Religie Arabskie nie świętują.
# Jedna partia to wiersz: G|religia gracza|ziarno|zwycięzca|powód|tura|1, gdy to własne zwycięstwo zwycięzcy|
# wierni stron zabici w bitwach|wierni pomagających|świątynie zbudowane|świątynie utracone|
# kataklizmy (z przejściami zarazy)|zmarli w nich|modlitwy|wysłuchane|wierni przywróceni modlitwą (wszystkie religie)|
# wysłane pomoce przy kataklizmach|
# religia:nawrócone prowincje:w tym przez kulturę:święta, po przecinku (schizmy razem jako "schism").

const MODES: Array[String] = ["passive", "builder", "pious", "both", "feasting", "helping", "active", "goal"]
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
var _ai: AIManager	# nowy w każdej partii, żeby jej wynik zależał tylko od ziarna
var _wars := WarManager.new()
var _preachers := PreacherManager.new()
var _prayers := PrayerManager.new()
var _saved_up := false	# Religie Arabskie uzbierały już prestiż w tej partii
# Suma zdarzeń partii, w kolejności kolumn wiersza.
const TALLY_KINDS: Array[String] = ["battle_losses", "support_losses", "temple_built", "temple_lost"]
var _tally := {}
const SCHISMS := "schism"	# wspólna nazwa religii ze schizm w kolumnie nawróceń i świąt
var _spread := {}	# religia -> [nawrócone, w tym przez kulturę, święta]
# Kolumny kataklizmów i modlitwy.
const PRAYER_COLUMNS: Array[String] = ["disasters", "disaster_dead", "prayers", "heard", "restored", "aid"]

# Modlitw NPC silnik nie zapisuje w zdarzeniach, więc podpatrujemy, o co NPC proszą na ratunek.
class RescueWatcher extends AIManager:
	var asked: Array = []	# [religia, straty prowincji, rodzaj kataklizmu] przed modlitwą

	func choose_rescue_province(state: Node, religion: Religion) -> String:
		var id := super(state, religion)
		if id != "":
			var province: Province = state.province_graph.get_province(id)
			asked.append([religion, province.disaster_losses, province.disaster])
		return id

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 4 or not MODES.has(args[0]) or not VictoryManager.UNIQUE_VICTORIES.has(args[1]):
		printerr("użycie: -- passive|builder|pious|both|feasting|helping|active|goal RELIGIA ZIARNO_OD ZIARNO_DO")
		quit(1)
		return
	_gs = root.get_node("GameState")
	for game_seed in range(int(args[2]), int(args[3])):
		_play(args[0], args[1], game_seed)
	quit()

func _play(mode: String, player_id: String, game_seed: int) -> void:
	seed(game_seed * 1000 + hash(player_id) % 997)
	_ai = AIManager.new()
	_gs.reset()
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	_gs.initialize(player_id, ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph), graph)
	RelationLoader.apply_from_file(_gs, "res://data/relations_historical.json")
	_saved_up = false
	for kind: String in TALLY_KINDS + PRAYER_COLUMNS:
		_tally[kind] = 0
	_spread.clear()
	var turns := TurnManager.new()
	var watcher := RescueWatcher.new()
	turns.set_ai_override(watcher)
	while _gs.game_outcome == null and _gs.current_turn < MAX_TURNS:
		var me: Religion = _gs.get_player_religion()
		if mode not in ["passive", "pious", "feasting", "helping"] and me.defeated_at_turn == -1:
			_build_temple(me, "builder" if mode == "both" else mode)
		if mode in ["pious", "both"]:
			_pray_whenever_possible(me)
		elif mode in ["active", "goal"]:
			_pray_like_npc(me)
		if mode in ["active", "goal"] and me.defeated_at_turn == -1:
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
		if mode == "helping":
			for province: Province in _gs.province_graph.all_provinces():
				_tally["aid"] += int(AidManager.new().send(_gs, me, province.id))
		if mode == "feasting":
			_feast_whenever_possible(me)
		elif mode == "active" or (mode == "goal" and me.id != ARABIAN):
			_feast_like_npc(me)
		if mode in ["active", "goal"]:
			_resolve_defeats(player_id)
		turns.process_turn(_gs)
		_count_events(player_id)
		_count_npc_prayers(player_id, watcher)
	var outcome: GameOutcome = _gs.game_outcome
	var winner: String = outcome.winner_id if outcome else "-"
	var reason: String = outcome.reason if outcome else "-"
	var spread: Array = _spread.keys().map(func(id: String) -> String: return "%s:%d:%d:%d" % ([id] + _spread[id]))
	print("G|%s|%d|%s|%s|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%s" % ([player_id, game_seed, winner, reason,
		outcome.end_turn if outcome else MAX_TURNS, int(VictoryManager.UNIQUE_VICTORIES.get(winner, "") == reason)]
		+ (TALLY_KINDS + PRAYER_COLUMNS).map(func(kind: String) -> int: return _tally[kind]) + [",".join(spread)]))

func _count_events(player_id: String) -> void:
	for event: Dictionary in _gs.turn_events:
		if event["kind"] == "converted":
			var row := _spread_row(event["to_id"])
			row[0] += 1
			row[1] += int(event["third_id"] == CultureManager.CONVERSION_TAG)
		# Święto gracza liczy _feast, bo jego zdarzenie nie przetrwa czyszczenia na początku rozliczenia.
		elif event["kind"] == CultureManager.FEAST_EVENT and event["from_id"] != player_id:
			_spread_row(event["from_id"])[2] += 1
		if _tally.has(event["kind"]):
			_tally[event["kind"]] += event["amount"] if event["kind"].ends_with("_losses") else 1
		# Pomoc gracza liczy _play, bo jej zdarzenie nie przetrwa czyszczenia na początku rozliczenia.
		if event["kind"] == "aid_sent":
			_tally["aid"] += 1
		if event["kind"] in ["disaster_started", "plague_spread"]:
			_tally["disasters"] += 1
			_tally["disaster_dead"] += event["amount"]
		elif event["kind"] == "disaster_losses":
			_tally["disaster_dead"] += event["amount"]

func _spread_row(religion_id: String) -> Array:
	var religion: Religion = _gs.get_religion(religion_id)
	var key := SCHISMS if religion != null and religion.parent_religion_id != "" else religion_id
	if not _spread.has(key):
		_spread[key] = [0, 0, 0]
	return _spread[key]

# Świętujący bierny gracz robi to, gdy tylko może: prowincję wybiera silnik jak dla NPC, ale bez zapasu
# prestiżu i bez losu.
func _feast_whenever_possible(me: Religion) -> void:
	var prestige := me.prestige
	me.prestige += CultureManager.NPC_FEAST_RESERVE	# tylko na czas wyboru, żeby zapas nie blokował
	var province_id := _ai.choose_feast_province(_gs, me)
	me.prestige = prestige
	_feast(me, province_id)

# Aktywny i dążący gracz świętują tak jak NPC (TurnManager._npc_feast); religia bez kultury nie ma gdzie.
func _feast_like_npc(me: Religion) -> void:
	var province_id := _ai.choose_feast_province(_gs, me)
	if province_id != "" and _ai.should_feast():
		_feast(me, province_id)

func _feast(me: Religion, province_id: String) -> void:
	if province_id != "" and CultureManager.new().start_feast(_gs, me.id, province_id):
		_spread_row(me.id)[2] += 1

# Po rozliczeniu: kto się w nim modlił i czy został wysłuchany (wtedy licznik niewysłuchanych jest zerem).
func _count_npc_prayers(player_id: String, watcher: RescueWatcher) -> void:
	for religion: Religion in _gs.all_religions():
		if religion.id != player_id and religion.last_prayer_turn == _gs.current_turn - 1:
			_tally["prayers"] += 1
			_tally["heard"] += int(religion.unheard_prayers == 0)
	for asked: Array in watcher.asked:
		var religion: Religion = asked[0]
		if religion.unheard_prayers == 0:
			_tally["restored"] += roundi(asked[1] * _prayers.restore_share(religion, asked[2]))
	watcher.asked.clear()

# Modlący się gracz prosi, gdy tylko może: najpierw o ratunek dla najludniejszej dotkniętej prowincji,
# a gdy nie ma kogo ratować, o łaskę (bez zapasu prestiżu i bez losu).
func _pray_whenever_possible(me: Religion) -> void:
	var worst: Province = null
	for province: Province in _gs.province_graph.provinces_with_owner(me.id):
		if _prayers.rescue_block_reason(_gs, me, province.id) == "" \
				and (worst == null or province.population > worst.population):
			worst = province
	if worst != null:
		_count_prayer(_prayers.pray_rescue(_gs, me, worst.id, _ai.rng))
	elif _prayers.grace_block_reason(_gs, me) == "":
		_count_prayer(_prayers.pray_grace(_gs, me, _prayers.situational_grace(_gs, me), _ai.rng))

# Aktywny i dążący gracz modlą się tak jak NPC (TurnManager._npc_pray).
func _pray_like_npc(me: Religion) -> void:
	var province_id := _ai.choose_rescue_province(_gs, me)
	if province_id != "":
		_count_prayer(_prayers.pray_rescue(_gs, me, province_id, _ai.rng))
		return
	var grace := _ai.choose_grace(_gs, me)
	if grace != "" and _ai.should_pray_grace():
		_count_prayer(_prayers.pray_grace(_gs, me, grace, _ai.rng))

func _count_prayer(result: Dictionary) -> void:
	if result["ok"]:
		_tally["prayers"] += 1
		_tally["heard"] += int(result["heard"])
		_tally["restored"] += result["restored"]

# Budujący stawia świątynię, gdy tylko może, w najludniejszej prowincji. Aktywny i dążący robią to jak NPC:
# w pokoju i z zapasem; dążące Religie Arabskie nie ruszają oszczędności na sobory.
func _build_temple(me: Religion, mode: String) -> void:
	var land := LandManager.new()
	var target := ""
	if mode == "builder":
		var own: Array = _gs.province_graph.provinces_with_owner(me.id)
		own.sort_custom(func(x: Province, y: Province) -> bool: return x.population > y.population)
		for province: Province in own:
			if land.temple_block_reason(_gs, me, province.id) == "":
				target = province.id
				break
	elif mode == "active" or me.id != ARABIAN or me.prestige - land.temple_cost(_gs, me.id) >= ARABIAN_SAVINGS:
		target = _ai.choose_temple_province(_gs, me)
	if target != "":
		land.build_temple(_gs, me, target)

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
