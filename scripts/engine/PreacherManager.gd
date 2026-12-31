class_name PreacherManager
extends RefCounted

# Kaznodzieje, nawrócenie prowincji i obrona przed nim (spec 23, etap 5a).
# Te same reguły dla gracza i NPC.
const PRESTIGE_COST := 20
const MISSION_TURNS := 6
const PRESSURE_PER_TURN := 8.0
const SEND_TENSION := 10.0
const MAX_PLAYER_MISSIONS := 2
const MAX_NPC_MISSIONS := 1
const PRESSURE_DECAY := 2.0
const CONVERSION_PRESSURE := 85.0
const CONVERSION_TURNS := 3
const SUPPRESS_PRESSURE := 25.0
const SUPPRESS_TENSION := 10.0
const DIALOG_PRESSURE := 10.0
const DIALOG_AXIS_C := 2.0
const REACTION_COSTS: Dictionary = {"suppress": 15, "dialog": 5, "ignore": 0}

# === Misje ===

func mission_of(state: Node, source_id: String, province_id: String) -> PreacherMission:
	for mission: PreacherMission in state.preacher_missions:
		if mission.source_id == source_id and mission.province_id == province_id:
			return mission
	return null

# "" = można wysłać; inaczej "culture" (pogańska religia nie wysyła kaznodziejów) | "invalid" | "game_over" | "own" | "not_adjacent" | "at_war" | "alliance"
# | "last_province" | "in_transit" | "limit" | "prestige". Wspólna bramka gracza, AI i UI.
func block_reason(state: Node, source_id: String, province_id: String) -> String:
	if CultureManager.new().has_culture(state.get_religion(source_id)):
		return "culture"
	var reason := _target_block_reason(state, source_id, province_id, 1, "not_adjacent")
	if reason != "":
		return reason
	var in_transit: int = state.preacher_missions.filter(func(mission: PreacherMission) -> bool:
		return mission.source_id == source_id and not mission.is_desert_father).size()
	if in_transit >= mission_limit(state, source_id):
		return "limit"
	return "prestige" if state.get_religion(source_id).prestige < PRESTIGE_COST else ""

# Cel Ojca Pustyni: te same zakazy, ale zamiast wspólnej granicy zasięg ("too_far") i bez limitu misji.
# Koszt i przerwę sprawdza OwnActionManager.
func father_block_reason(state: Node, source_id: String, province_id: String) -> String:
	return _target_block_reason(state, source_id, province_id, OwnActionManager.FATHER_RANGE, "too_far")

func _target_block_reason(state: Node, source_id: String, province_id: String, reach: int, too_far: String) -> String:
	var source: Religion = state.get_religion(source_id)
	var province: Province = state.province_graph.get_province(province_id)
	if source == null or province == null or state.get_religion(province.owner) == null:
		return "invalid"
	if state.is_game_over() or source.defeated_at_turn != -1:
		return "game_over"
	if province.owner == source_id:
		return "own"
	if not state.province_graph.is_within(source_id, province_id, reach):
		return too_far
	if WarManager.new().find_war(source_id, province.owner, state) != null:
		return "at_war"
	if DiplomacyManager.new().get_or_create_relation(state, source_id, province.owner).alliance_active:
		return "alliance"
	if is_last_province(state, province):
		return "last_province"
	if mission_of(state, source_id, province_id) != null:
		return "in_transit"
	return ""

func mission_limit(state: Node, source_id: String) -> int:
	return MAX_PLAYER_MISSIONS if source_id == state.player_religion_id else MAX_NPC_MISSIONS

# Presja, którą kaznodzieje dodają co turę w tej prowincji, gdy nie chroni jej Święty Ogień.
func pressure_per_turn(state: Node, source_id: String, province: Province) -> float:
	var owner: Religion = state.get_religion(province.owner)
	var doctrine := DoctrineEffects.new()
	return PRESSURE_PER_TURN * TraitManager.new().incoming_pressure_factor(owner) \
			* doctrine.incoming_pressure_factor(owner) * doctrine.preacher_factor(state.get_religion(source_id))

func dispatch(state: Node, source_id: String, province_id: String) -> bool:
	if block_reason(state, source_id, province_id) != "":
		return false
	state.get_religion(source_id).add_prestige(-PRESTIGE_COST)
	_start_mission(state, source_id, province_id)
	return true

# Płaci i pilnuje przerwy OwnActionManager.use, jedyna droga do tej misji.
func start_father_mission(state: Node, source_id: String, province_id: String) -> void:
	_start_mission(state, source_id, province_id).is_desert_father = true

func _start_mission(state: Node, source_id: String, province_id: String) -> PreacherMission:
	var province: Province = state.province_graph.get_province(province_id)
	var mission := PreacherMission.new()
	mission.source_id = source_id
	mission.province_id = province_id
	mission.turns_remaining = MISSION_TURNS
	state.preacher_missions.append(mission)
	_raise_tension(state, source_id, province.owner, SEND_TENSION)
	state.record_event("preachers_sent", source_id, province.owner, province_id)
	if source_id == state.player_religion_id:
		state.provoked_by_player[province.owner] = true
	return mission

# === Rozliczenie tury ===

# Po schizmach: zmiana właściciela wcześniej psułaby prognozę SchismManager.will_split_next_turn.
func process(state: Node, ai: AIManager) -> void:
	var active := _advance_missions(state)
	for province: Province in state.province_graph.all_provinces():
		_decay_pressure(state, province, active)
		_npc_defend(state, province, ai)
		_advance_conversion(state, province)

# Zwraca klucze par prowincja–religia, którym misja dodała w tej turze presję.
func _advance_missions(state: Node) -> Dictionary:
	var active := {}
	for mission: PreacherMission in state.preacher_missions.duplicate():
		var province: Province = state.province_graph.get_province(mission.province_id)
		if province.owner == mission.source_id or not _is_in_play(state, mission.source_id):
			state.preacher_missions.erase(mission)
			continue
		if not province.is_protected(state.current_turn):
			province.add_pressure(mission.source_id, pressure_per_turn(state, mission.source_id, province))
		active[_key(province.id, mission.source_id)] = true
		mission.turns_remaining -= 1
		if mission.turns_remaining <= 0:
			state.preacher_missions.erase(mission)
	return active

# Powyżej 50 presję trzyma misja albo działająca kultura.
func _decay_pressure(state: Node, province: Province, active: Dictionary) -> void:
	var culture := CultureManager.new()
	for id: String in province.pressure:
		var value := province.get_pressure(id)
		if id != province.owner and value > Province.PASSIVE_PRESSURE_CAP and not active.has(_key(province.id, id)) \
				and not culture.holds(state, id, province):
			province.pressure[id] = maxf(Province.PASSIVE_PRESSURE_CAP, value - PRESSURE_DECAY)
		if province.get_pressure(id) <= Province.PASSIVE_PRESSURE_CAP:
			province.ignored_threats.erase(id)	# następne przekroczenie 50 ostrzega od nowa

func _npc_defend(state: Node, province: Province, ai: AIManager) -> void:
	var threat := top_threat(state, province)
	if threat == "" or province.owner == state.player_religion_id:
		return
	var reaction := ai.choose_province_reaction(state.get_religion(province.owner), province.get_pressure(threat))
	if reaction != "":
		react(state, province.id, reaction)

# Bez losowania: gracz widzi, ile tur zostało. Nawraca tylko najsilniejsza religia.
func _advance_conversion(state: Node, province: Province) -> void:
	var last := is_last_province(state, province)
	for id: String in province.pressure:
		if province.get_pressure(id) > CONVERSION_PRESSURE:
			province.ignored_threats.erase(id)	# ignorowanie obowiązuje tylko do przekroczenia progu
		if id == province.owner or province.get_pressure(id) <= CONVERSION_PRESSURE or not _is_in_play(state, id):
			province.conversion_turns.erase(id)
		elif not last:	# ostatniej prowincji nie da się nawrócić, więc licznik stoi
			province.conversion_turns[id] = province.conversion_turns.get(id, 0) + 1
	var threat := top_threat(state, province)
	if last or threat == "" or province.conversion_turns.get(threat, 0) < CONVERSION_TURNS:
		return
	state.preacher_missions.erase(mission_of(state, threat, province.id))
	var tag := CultureManager.CONVERSION_TAG if CultureManager.new().has_culture(state.get_religion(threat)) else ""
	state.record_event("converted", province.owner, threat, province.id, 0, tag)
	var old_owner := province.owner
	if province.change_owner(threat):
		LandManager.new().record_temple_lost(state, old_owner, province.id)

# Ile razy trzeba zakończyć turę, zanim prowincja zmieni właściciela, jeśli presja się utrzyma.
func turns_to_conversion(province: Province, religion_id: String) -> int:
	return maxi(1, CONVERSION_TURNS - province.conversion_turns.get(religion_id, 0))

# Najsilniejsza obca religia z presją powyżej 50 ("" = żadna); przy remisie mniejsze ID.
func top_threat(state: Node, province: Province) -> String:
	var best := ""
	for id: String in province.pressure:
		var value := province.get_pressure(id)
		if id == province.owner or value <= Province.PASSIVE_PRESSURE_CAP or not _is_in_play(state, id):
			continue
		var best_value := province.get_pressure(best)
		if best == "" or value > best_value or (value == best_value and id < best):
			best = id
	return best

# === Obrona ===

# "" = można; inaczej "invalid" | "game_over" | "no_threat" | "cannot_ignore" | "used" | "prestige".
func react_block_reason(state: Node, province_id: String, reaction: String) -> String:
	var province: Province = state.province_graph.get_province(province_id)
	if province == null or not REACTION_COSTS.has(reaction):
		return "invalid"
	var owner: Religion = state.get_religion(province.owner)
	if owner == null:
		return "invalid"
	if state.is_game_over() or owner.defeated_at_turn != -1:
		return "game_over"
	var threat := top_threat(state, province)
	if threat == "":
		return "no_threat"
	if reaction == "ignore":
		var closable: bool = needs_attention(state, province) and province.get_pressure(threat) <= CONVERSION_PRESSURE
		return "" if closable else "cannot_ignore"
	if province.last_reaction_turn == state.current_turn:
		return "used"
	if owner.prestige < REACTION_COSTS[reaction]:
		return "prestige"
	return ""

# reaction: "suppress" | "dialog" | "ignore"; dotyczy najsilniejszego zagrożenia.
func react(state: Node, province_id: String, reaction: String) -> bool:
	if react_block_reason(state, province_id, reaction) != "":
		return false
	var province: Province = state.province_graph.get_province(province_id)
	var threat := top_threat(state, province)
	if reaction == "ignore":
		province.ignored_threats[threat] = true
		return true
	var owner: Religion = state.get_religion(province.owner)
	owner.add_prestige(-REACTION_COSTS[reaction])
	province.last_reaction_turn = state.current_turn
	province.last_reaction = reaction
	province.last_reaction_target = threat
	var before := province.get_pressure(threat)
	if reaction == "dialog":
		province.add_pressure(threat, -DIALOG_PRESSURE)
		owner.shift_axis("C", DIALOG_AXIS_C)
		state.record_event("influence_dialog", owner.id, threat, province_id, roundi(before - province.get_pressure(threat)))
		return true
	province.add_pressure(threat, -SUPPRESS_PRESSURE)
	var drop := roundi(before - province.get_pressure(threat))
	_raise_tension(state, owner.id, threat, SUPPRESS_TENSION)
	var mission := mission_of(state, threat, province_id)
	if mission != null:
		state.preacher_missions.erase(mission)
	state.record_event("influence_suppressed" if mission == null else "preachers_suppressed", owner.id, threat, province_id, drop)
	return true

# Czy ostrzegać właściciela. Po reakcji cisza do końca tury, bo drugiej i tak nie ma; wyciszone zagrożenie milczy
# dłużej. Powyżej progu nawrócenia ostrzeżenie jest zawsze.
func needs_attention(state: Node, province: Province) -> bool:
	var threat := top_threat(state, province)
	if threat == "":
		return false
	return province.get_pressure(threat) > CONVERSION_PRESSURE \
			or not (province.ignored_threats.has(threat) or province.last_reaction_turn == state.current_turn)

# Prowincje religii, o których trzeba ostrzec; pokonany gracz tylko obserwuje.
func warnings(state: Node, religion: Religion) -> Array[Province]:
	var result: Array[Province] = []
	if religion == null or religion.defeated_at_turn != -1 or state.is_game_over():
		return result
	for province: Province in state.province_graph.provinces_with_owner(religion.id):
		if needs_attention(state, province):
			result.append(province)
	return result

func _key(province_id: String, religion_id: String) -> String:
	return province_id + "|" + religion_id

# Dane mapy mają też presję religii, których nie ma w grze.
func _is_in_play(state: Node, religion_id: String) -> bool:
	var religion: Religion = state.get_religion(religion_id)
	return religion != null and religion.defeated_at_turn == -1

func is_last_province(state: Node, province: Province) -> bool:
	return state.province_graph.provinces_with_owner(province.owner).size() < 2

func _raise_tension(state: Node, a: String, b: String, amount: float) -> void:
	var rel := DiplomacyManager.new().get_or_create_relation(state, a, b)
	rel.military_tension = clampf(rel.military_tension + amount, 0.0, 100.0)
