class_name OwnActionManager
extends RefCounted

# Własne akcje religii (spec 23, etap 8b): te same reguły dla gracza i NPC. Religia ze schizmy nie ma akcji.
# Sobór cesarski wykonuje DoctrineManager (rodzaj ACTION_IMPERIAL_COUNCIL), bo to akcja doktrynalna; tu są jego przerwa i koszt.
const UMMA_CALL := "umma_call"
const IMPERIAL_COUNCIL := "imperial_council"
const PAPAL_LEGATE := "papal_legate"
const SACRED_FIRE := "sacred_fire"
const DESERT_FATHER := "desert_father"
const MECCA_FAIR := "mecca_fair"
const KUPALA_FEAST := "kupala_feast"

const COSTS: Dictionary = {UMMA_CALL: 20, IMPERIAL_COUNCIL: 0, PAPAL_LEGATE: 20, SACRED_FIRE: 20, DESERT_FATHER: 25,
	MECCA_FAIR: 20, KUPALA_FEAST: 20}
# Akcja użyta w turze T wraca w turze T + przerwa.
const COOLDOWNS: Dictionary = {UMMA_CALL: 12, IMPERIAL_COUNCIL: 10, PAPAL_LEGATE: 10, SACRED_FIRE: 8, DESERT_FATHER: 10,
	MECCA_FAIR: 12, KUPALA_FEAST: 12}

const UMMA_ARMY_BONUS := 0.15
const UMMA_TURNS := 5
const LEGATE_TRUST := 15.0
const FIRE_TURNS := 5
const FATHER_RANGE := 3	# w krokach od najbliższej własnej prowincji
const FAIR_ECONOMY := 15.0
const KUPALA_RELIEF := 10.0

func cost(religion: Religion) -> int:
	return COSTS.get(religion.action_id, 0)

# Ile razy trzeba jeszcze zakończyć turę; 0 = przerwa minęła.
func cooldown_left(state: Node, religion: Religion) -> int:
	return maxi(0, religion.action_ready_turn - state.current_turn)

# Warunki wspólne, bez celu: "" | "no_action" | "game_over" | "cooldown" | "prestige".
func ready_block_reason(state: Node, religion: Religion) -> String:
	if religion == null or not COSTS.has(religion.action_id):
		return "no_action"
	if state.is_game_over() or religion.defeated_at_turn != -1:
		return "game_over"
	if cooldown_left(state, religion) > 0:
		return "cooldown"
	return "prestige" if religion.prestige < cost(religion) else ""

# target_id: religia (legat), prowincja (ogień, mnich) albo "". Poza warunkami wspólnymi: "invalid" | "target_defeated"
# | "at_war" | "full" | "not_own" | "no_mecca" | "no_partners" | "calm" | powody z PreacherManager.father_block_reason.
func block_reason(state: Node, religion: Religion, target_id: String = "") -> String:
	var reason := ready_block_reason(state, religion)
	if reason != "":
		return reason
	match religion.action_id:
		PAPAL_LEGATE:
			return _legate_block_reason(state, religion, target_id)
		SACRED_FIRE:
			var province: Province = state.province_graph.get_province(target_id)
			return "" if province != null and province.owner == religion.id else "not_own"
		DESERT_FATHER:
			return PreacherManager.new().father_block_reason(state, religion.id, target_id)
		MECCA_FAIR:
			if not _has_mecca(state, religion):
				return "no_mecca"
			return "no_partners" if fair_partners(state, religion).is_empty() else ""
		KUPALA_FEAST:
			return "" if religion.factions.any(func(f: Faction) -> bool: return f.tension > 0.0) else "calm"
		IMPERIAL_COUNCIL:
			return "invalid"	# wymaga osi: DoctrineManager.block_reason
	return ""

func use(state: Node, religion: Religion, target_id: String = "") -> bool:
	if block_reason(state, religion, target_id) != "":
		return false
	pay(state, religion)
	match religion.action_id:
		UMMA_CALL:
			religion.army_bonus_until = state.current_turn + UMMA_TURNS
			for enemy_id: String in _army_opponents(state, religion.id):
				state.record_event("umma_call", religion.id, enemy_id)
		PAPAL_LEGATE:
			var rel := DiplomacyManager.new().get_or_create_relation(state, religion.id, target_id)
			var before := rel.theological_trust
			rel.theological_trust = legate_trust(state, religion, target_id)
			state.record_event("legate_sent", religion.id, target_id, "", roundi(rel.theological_trust - before))
		SACRED_FIRE:
			_light_fire(state, religion, state.province_graph.get_province(target_id))
		DESERT_FATHER:
			PreacherManager.new().start_father_mission(state, religion.id, target_id)
		MECCA_FAIR:
			for partner_id: String in fair_partners(state, religion):
				var rel := DiplomacyManager.new().get_or_create_relation(state, religion.id, partner_id)
				var before := rel.economic_cooperation
				rel.economic_cooperation = minf(100.0, before + FAIR_ECONOMY)
				state.record_event("mecca_fair", religion.id, partner_id, "", roundi(rel.economic_cooperation - before))
		KUPALA_FEAST:
			for faction: Faction in religion.factions:
				faction.add_tension(-KUPALA_RELIEF)
	return true

# Koszt i przerwa; osobno, bo Sobór cesarski płaci przez DoctrineManager.
func pay(state: Node, religion: Religion) -> void:
	religion.add_prestige(-cost(religion))
	religion.action_ready_turn = state.current_turn + COOLDOWNS[religion.action_id]

# Mnożnik siły armii z Wezwania Ummy, w ataku, w obronie i przy wsparciu.
func army_factor(state: Node, religion: Religion) -> float:
	return 1.0 + UMMA_ARMY_BONUS if state.current_turn < religion.army_bonus_until else 1.0

# Siła armii zależy od prestiżu, więc sam koszt Wezwania Ummy osłabiałby ją bardziej, niż wzmacnia premia.
# Dopóki premia działa, armia liczy się tak, jakby ten prestiż nadal był.
func army_prestige(state: Node, religion: Religion) -> int:
	return COSTS[UMMA_CALL] if state.current_turn < religion.army_bonus_until else 0

# Zaufanie po wysłaniu legata.
func legate_trust(state: Node, religion: Religion, target_id: String) -> float:
	return minf(100.0, DiplomacyManager.new().get_or_create_relation(state, religion.id, target_id).theological_trust + LEGATE_TRUST)

# Sąsiedzi, którym targ coś da; współpraca nie rośnie powyżej 100.
func fair_partners(state: Node, religion: Religion) -> Array[String]:
	var wm := WarManager.new()
	var dm := DiplomacyManager.new()
	var result: Array[String] = []
	for other: Religion in state.all_religions():
		if other.id == religion.id or other.defeated_at_turn != -1 or not wm.shares_border(religion.id, other.id, state) \
				or wm.find_war(religion.id, other.id, state) != null:
			continue
		# Sam odczyt nie tworzy relacji (UI pyta co odświeżenie); brak relacji = współpraca może wzrosnąć
		var rel := dm.find_relation(state, religion.id, other.id)
		if rel == null or rel.economic_cooperation < 100.0:
			result.append(other.id)
	return result

func _legate_block_reason(state: Node, religion: Religion, target_id: String) -> String:
	var target: Religion = state.get_religion(target_id)
	if target == null or target.id == religion.id:
		return "invalid"
	if target.defeated_at_turn != -1:
		return "target_defeated"
	if WarManager.new().find_war(religion.id, target_id, state) != null:
		return "at_war"
	var rel := DiplomacyManager.new().get_or_create_relation(state, religion.id, target_id)
	return "full" if rel.theological_trust >= 100.0 else ""

# Wszyscy, przeciw którym walczy armia tej religii, także gdy tylko kogoś wspiera.
func _army_opponents(state: Node, religion_id: String) -> Array[String]:
	var sm := SupportManager.new()
	var result: Array[String] = []
	for war: War in state.active_wars:
		for side_id: String in [war.attacker_id, war.defender_id]:
			var enemy_id := war.other_side(side_id)
			if (side_id == religion_id or sm.supporters(war, side_id).has(religion_id)) and not result.has(enemy_id):
				result.append(enemy_id)
	return result

func _light_fire(state: Node, religion: Religion, province: Province) -> void:
	for id: String in province.pressure:
		if id == religion.id:
			continue
		if province.get_pressure(id) > 0.0 and state.get_religion(id) != null:
			state.record_event("sacred_fire", religion.id, id, province.id)
		province.pressure[id] = 0.0
	province.conversion_turns.clear()
	province.ignored_threats.clear()
	province.protected_until = state.current_turn + FIRE_TURNS

func _has_mecca(state: Node, religion: Religion) -> bool:
	var mecca: Province = state.province_graph.get_province(VictoryManager.ISLAM_MEKKA_ID)
	return mecca != null and mecca.owner == religion.id
