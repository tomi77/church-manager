class_name AIManager
extends RefCounted

# Plan 18 — NPC AI doctrine MVP.
# Spec: docs/superpowers/specs/18-npc-doctrine-ai-design.md
# Stateless (pattern jak DiplomacyManager, WarManager). RNG injection dla determinizmu testów.

const AI_SCHOLAR_MIN_PRESTIGE := 50
const AI_SCHOLAR_DISPATCH_CHANCE := 0.15

# === Plan 20: war declarations + peace ===
const AI_WAR_TENSION_THRESHOLD := 70.0
const AI_WAR_DECLARE_CHANCE := 0.2
const AI_PEACE_ATTACKER_WEARINESS_GIVE_UP := 70.0
const AI_PEACE_DEFENDER_WEARINESS := 60.0

# === Spec 23 etap 5a: kaznodzieje ===
const AI_PREACH_MIN_PRESTIGE := 50
const AI_PREACH_CHANCE := 0.15
const AI_DEFEND_PRESSURE := 70.0
const AI_REACT_CHANCE := 0.25	# na zagrożoną prowincję i turę

# === Spec 23 etap 5b: interdykty ===
const AI_INTERDICT_TENSION := 50.0
const AI_INTERDICT_CHANCE := 0.25	# na turę, gdy jest kogo potępić
const AI_INTERDICT_WAR_MEMORY_TURNS := 10

var rng: RandomNumberGenerator

func _init(injected_rng: RandomNumberGenerator = null) -> void:
	if injected_rng != null:
		rng = injected_rng
	else:
		rng = RandomNumberGenerator.new()
		rng.randomize()

func decide_accept_idea(religion: Religion, idea: Idea) -> bool:
	# Plan 18 §4.1: faction-weighted sum > 0 → accept.
	return net_support(religion, idea.axis, idea.delta) > 0.0

# Σ faction.influence × (pref.direction × sign(delta)) po frakcjach z preferencją na tej osi.
static func net_support(religion: Religion, axis: String, delta: float) -> float:
	var net_support: float = 0.0
	var shift_direction: int = 1 if delta > 0.0 else -1
	for faction: Faction in religion.factions:
		for pref: Dictionary in faction.axis_preferences:
			if pref.get("axis", "") == axis:
				var pref_dir: int = pref.get("direction", 0)
				net_support += faction.influence * pref_dir * shift_direction
				break
	return net_support

# Spec 23: teologia klęski z największym poparciem frakcji; przy remisie pierwsza.
func choose_defeat_option(religion: Religion, event: DefeatEvent) -> int:
	var best := 0
	var best_support := -INF
	for i in event.options.size():
		var support := net_support(religion, event.options[i]["axis"], event.options[i]["delta"])
		if support > best_support:
			best = i
			best_support = support
	return best

func should_dispatch_scholar(religion: Religion) -> bool:
	# Plan 18 §5.1: defeated/prestige/RNG gates.
	if religion.defeated_at_turn != -1:
		return false
	if religion.prestige < AI_SCHOLAR_MIN_PRESTIGE:
		return false
	return rng.randf() < AI_SCHOLAR_DISPATCH_CHANCE

func choose_scholar_target(state: Node, religion: Religion) -> String:
	# Plan 18 §5.2: random non-self, non-defeated.
	var candidates: Array[String] = []
	for r: Religion in state.all_religions():
		if r.id == religion.id:
			continue
		if r.defeated_at_turn != -1:
			continue
		candidates.append(r.id)
	if candidates.is_empty():
		return ""
	return candidates[rng.randi() % candidates.size()]

func should_attack_in_war(attacker: Religion, war: War) -> bool:
	# Plan 19 §4.1: gating attacker AI per war.
	# MVP: zawsze true gdy attacker żyje + war.state == BATTLING.
	if attacker == null or attacker.defeated_at_turn != -1:
		return false
	if war.state != "BATTLING":
		return false
	return true

func choose_attack_target(war: War, state: Node) -> String:
	# Spec 23: NPC ma te same reguły ataku co gracz — brak celu przy granicy = brak ataku.
	var targets := WarManager.new().attackable_provinces(war, state)
	if targets.is_empty():
		return ""
	return targets[rng.randi() % targets.size()]

func should_declare_war(attacker: Religion, defender: Religion, state: Node) -> bool:
	# Plan 20 §4.2: pełne guards przed declaration.
	if attacker == null or defender == null:
		return false
	if attacker.id == defender.id:
		return false
	if attacker.defeated_at_turn != -1 or defender.defeated_at_turn != -1:
		return false
	var wm := WarManager.new()
	# Bez wspólnej granicy nie ma czego atakować (spec 23).
	if not wm.shares_border(attacker.id, defender.id, state):
		return false
	var rel := DiplomacyManager.new().get_or_create_relation(state, attacker.id, defender.id)
	# Tension threshold (próg ostry >=).
	if rel.military_tension < AI_WAR_TENSION_THRESHOLD:
		return false
	# Wyczerpanie obu stron, traktaty, CB, prestiż na jego koszt i brak trwającej wojny tej pary — wspólna bramka z UI.
	return not wm.declarable_casus_belli(attacker, defender, state).is_empty()

# only_id != "" zawęża wybór do jednej religii.
func choose_war_target(state: Node, attacker: Religion, only_id: String = "") -> Dictionary:
	# Plan 20 §4.3: RNG gate first (anti-spam), then highest-tension eligible target.
	if rng.randf() >= AI_WAR_DECLARE_CHANCE:
		return {}
	var best_target_id: String = ""
	var best_tension: float = -1.0
	var dm := DiplomacyManager.new()
	for defender: Religion in state.all_religions():
		if only_id != "" and defender.id != only_id:
			continue
		if not should_declare_war(attacker, defender, state):
			continue
		var rel := dm.get_or_create_relation(state, attacker.id, defender.id)
		if rel.military_tension > best_tension:
			best_tension = rel.military_tension
			best_target_id = defender.id
	if best_target_id == "":
		return {}
	var defender_rel: Religion = state.get_religion(best_target_id)
	var wm := WarManager.new()
	var cbs := wm.declarable_casus_belli(attacker, defender_rel, state)
	if cbs.is_empty():
		return {}
	return {"defender_id": best_target_id, "cb": cbs[0]}

func should_offer_peace(war: War, npc_id: String, state: Node) -> bool:
	# Plan 20 §4.4: per-role peace decision.
	if war.state == "ENDED":
		return false
	var npc: Religion = state.get_religion(npc_id)
	if npc == null:
		return false
	if war.attacker_id == npc_id:
		if WarManager.new().occupied_provinces(war, state).size() > 0:
			return true
		if npc.war_weariness > AI_PEACE_ATTACKER_WEARINESS_GIVE_UP:
			return true
		return false
	elif war.defender_id == npc_id:
		return npc.war_weariness > AI_PEACE_DEFENDER_WEARINESS
	return false

func compose_peace_terms(war: War, npc_id: String, state: Node) -> Dictionary:
	# Plan 20 §4.5: terms depend on role + contested status.
	var wm := WarManager.new()
	if war.attacker_id == npc_id and wm.occupied_provinces(war, state).size() > 0:
		return wm.annexation_terms(war, state)
	return {}

func should_preach(religion: Religion) -> bool:
	return religion.prestige >= AI_PREACH_MIN_PRESTIGE and rng.randf() < AI_PREACH_CHANCE

# Dozwolona prowincja, w której religia ma już największą presję; "" = żadna.
# only_owner_id != "" zawęża wybór do prowincji jednej religii.
func choose_preach_target(state: Node, religion: Religion, only_owner_id: String = "") -> String:
	var pm := PreacherManager.new()
	var best: Province = null
	for province: Province in state.province_graph.all_provinces():
		if only_owner_id != "" and province.owner != only_owner_id:
			continue
		if pm.block_reason(state, religion.id, province.id) == "" \
				and (best == null or province.get_pressure(religion.id) > best.get_pressure(religion.id)):
			best = province
	return "" if best == null else best.id

# Osobno, żeby testy mogły wyłączyć los.
func should_react() -> bool:
	return rng.randf() < AI_REACT_CHANCE

# "" = bez reakcji. Gdy nie stać na wybraną, PreacherManager.react odmówi.
func choose_province_reaction(religion: Religion, pressure: float) -> String:
	if pressure < AI_DEFEND_PRESSURE or not should_react():
		return ""
	return "suppress" if religion.prestige >= PreacherManager.REACTION_COSTS["suppress"] else "dialog"

# Osobno, żeby testy mogły wyłączyć los.
func should_interdict() -> bool:
	return rng.randf() < AI_INTERDICT_CHANCE

# Kaznodzieje tej religii na naszej ziemi albo niedawno zakończona z nią wojna.
func has_interdict_reason(state: Node, religion: Religion, target: Religion) -> bool:
	var rel := DiplomacyManager.new().get_or_create_relation(state, religion.id, target.id)
	if rel.military_tension < AI_INTERDICT_TENSION:
		return false
	if rel.war_ended_turn != -1 and state.current_turn - rel.war_ended_turn <= AI_INTERDICT_WAR_MEMORY_TURNS:
		return true
	return state.preacher_missions.any(func(mission: PreacherMission) -> bool:
		return mission.source_id == target.id \
				and state.province_graph.get_province(mission.province_id).owner == religion.id)

# Dozwolony cel z największym napięciem; "" = żaden. only_id != "" zawęża wybór do jednej religii.
func choose_interdict_target(state: Node, religion: Religion, only_id: String = "") -> String:
	var dm := DiplomacyManager.new()
	var best := ""
	var best_tension := -1.0
	for target: Religion in state.all_religions():
		if target.id == religion.id or (only_id != "" and target.id != only_id):
			continue
		if dm.interdict_block_reason(state, religion.id, target.id) != "" \
				or dm.has_bond(state, religion.id, target.id) \
				or WarManager.new().find_war(religion.id, target.id, state) != null \
				or not has_interdict_reason(state, religion, target):
			continue
		var tension := dm.get_or_create_relation(state, religion.id, target.id).military_tension
		if tension > best_tension:
			best = target.id
			best_tension = tension
	return best
