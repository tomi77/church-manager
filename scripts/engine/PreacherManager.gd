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

# === Misje ===

func mission_of(state: Node, source_id: String, province_id: String) -> PreacherMission:
	for mission: PreacherMission in state.preacher_missions:
		if mission.source_id == source_id and mission.province_id == province_id:
			return mission
	return null

# "" = można wysłać; inaczej "invalid" | "game_over" | "own" | "not_adjacent" | "at_war" | "alliance"
# | "last_province" | "in_transit" | "limit" | "prestige". Wspólna bramka gracza, AI i UI.
func block_reason(state: Node, source_id: String, province_id: String) -> String:
	var source: Religion = state.get_religion(source_id)
	var province: Province = state.province_graph.get_province(province_id)
	if source == null or province == null or state.get_religion(province.owner) == null:
		return "invalid"
	if state.is_game_over() or source.defeated_at_turn != -1:
		return "game_over"
	if province.owner == source_id:
		return "own"
	var wm := WarManager.new()
	if not wm.borders_province(source_id, province_id, state):
		return "not_adjacent"
	if wm.find_war(source_id, province.owner, state) != null:
		return "at_war"
	if DiplomacyManager.new().get_or_create_relation(state, source_id, province.owner).alliance_active:
		return "alliance"
	if is_last_province(state, province):
		return "last_province"
	if mission_of(state, source_id, province_id) != null:
		return "in_transit"
	var in_transit: int = state.preacher_missions.filter(
		func(mission: PreacherMission) -> bool: return mission.source_id == source_id).size()
	if in_transit >= mission_limit(state, source_id):
		return "limit"
	if source.prestige < PRESTIGE_COST:
		return "prestige"
	return ""

func mission_limit(state: Node, source_id: String) -> int:
	return MAX_PLAYER_MISSIONS if source_id == state.player_religion_id else MAX_NPC_MISSIONS

func dispatch(state: Node, source_id: String, province_id: String) -> bool:
	if block_reason(state, source_id, province_id) != "":
		return false
	var province: Province = state.province_graph.get_province(province_id)
	state.get_religion(source_id).add_prestige(-PRESTIGE_COST)
	var mission := PreacherMission.new()
	mission.source_id = source_id
	mission.province_id = province_id
	mission.turns_remaining = MISSION_TURNS
	state.preacher_missions.append(mission)
	_raise_tension(state, source_id, province.owner, SEND_TENSION)
	if source_id == state.player_religion_id:
		state.provoked_by_player[province.owner] = true
	return true

# === Rozliczenie tury ===

# Po schizmach: zmiana właściciela wcześniej psułaby prognozę SchismManager.will_split_next_turn.
func process(state: Node) -> void:
	var active := _advance_missions(state)
	for province: Province in state.province_graph.all_provinces():
		_decay_pressure(province, active)
		_advance_conversion(state, province)

# Zwraca klucze par prowincja–religia, którym misja dodała w tej turze presję.
func _advance_missions(state: Node) -> Dictionary:
	var active := {}
	for mission: PreacherMission in state.preacher_missions.duplicate():
		var province: Province = state.province_graph.get_province(mission.province_id)
		if province.owner == mission.source_id or not _is_in_play(state, mission.source_id):
			state.preacher_missions.erase(mission)
			continue
		province.add_pressure(mission.source_id, PRESSURE_PER_TURN)
		active[_key(province.id, mission.source_id)] = true
		mission.turns_remaining -= 1
		if mission.turns_remaining <= 0:
			state.preacher_missions.erase(mission)
	return active

func _decay_pressure(province: Province, active: Dictionary) -> void:
	for id: String in province.pressure:
		var value := province.get_pressure(id)
		if id != province.owner and value > Province.PASSIVE_PRESSURE_CAP and not active.has(_key(province.id, id)):
			province.pressure[id] = maxf(Province.PASSIVE_PRESSURE_CAP, value - PRESSURE_DECAY)

# Bez losowania: gracz widzi, ile tur zostało. Nawraca tylko najsilniejsza religia.
func _advance_conversion(state: Node, province: Province) -> void:
	for id: String in province.pressure:
		if id != province.owner and province.get_pressure(id) > CONVERSION_PRESSURE and _is_in_play(state, id):
			province.conversion_turns[id] = province.conversion_turns.get(id, 0) + 1
		else:
			province.conversion_turns.erase(id)
	var threat := top_threat(state, province)
	if threat == "" or province.conversion_turns.get(threat, 0) < CONVERSION_TURNS or is_last_province(state, province):
		return
	state.preacher_missions.erase(mission_of(state, threat, province.id))
	province.change_owner(threat)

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
