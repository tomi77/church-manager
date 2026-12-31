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
const AI_WAR_MIN_WIN_CHANCE := 0.35	# w najlepszym ataku, razem ze wsparciem obu stron (spec 23, etap 7b)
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

# === Spec 23 etap 6b: inicjatywa dyplomatyczna ===
const AI_DIPLOMACY_MIN_PRESTIGE := 50
const AI_DIPLOMACY_CHANCE := 0.2	# na turę: jedna akcja
const AI_ENVOY_MIN_TRUST := 20.0	# NPC wysyła posłów dopiero powyżej: bez tego wojen jest o połowę mniej, a wygrywa Bizancjum (spec 23)
const AI_DIPLOMACY_TENSION := 50.0	# partner: napięcie poniżej; sojusznik: zerwanie od tej wartości; = DiplomacyManager.CONSENT_TENSION_LIMIT, stroić razem
const AI_BREAK_ALLIANCE_CHANCE := 0.2	# na turę i wrogiego sojusznika
const AI_RENOUNCE_TURNS_LEFT := 5	# tyle tur przed porażką przez wasalstwo NPC wypowiada zwierzchnictwo

# === Spec 23 etap 7b: koalicje ===
const AI_COALITION_TENSION := 50.0
const AI_COALITION_MIN_PRESTIGE := 50
const AI_COALITION_CHANCE := 0.2	# na turę, gdy jest przeciw komu

# === Spec 23 etap 8b: własne akcje ===
const AI_OWN_ACTION_MIN_PRESTIGE := 50	# nie dotyczy darmowego Soboru cesarskiego
const AI_OWN_ACTION_CHANCE := 0.25	# na turę, gdy jest powód
const AI_COUNCIL_MIN_DRIFT := 10.0	# o tyle oś musi odejść od początkowej; = DoctrineManager.COUNCIL_MAX_DELTA, stroić razem
const AI_FIRE_PRESSURE := 60.0
const AI_FEAST_TENSION := 40.0

var rng: RandomNumberGenerator

func _init(injected_rng: RandomNumberGenerator = null) -> void:
	if injected_rng != null:
		rng = injected_rng
	else:
		rng = RandomNumberGenerator.new()
		rng.seed = randi()	# ze wspólnego losowania, żeby seed() powtarzał całą partię (testy, tools/balance)

func decide_accept_idea(religion: Religion, idea: Idea) -> bool:
	# Plan 18 §4.1: faction-weighted sum > 0 → accept.
	return net_support(religion, idea.axis, idea.delta) > 0.0

# Σ faction.influence × (pref.direction × sign(delta)) po frakcjach z preferencją na tej osi.
static func net_support(religion: Religion, axis: String, delta: float) -> float:
	var total: float = 0.0
	var shift_direction: int = 1 if delta > 0.0 else -1
	for faction: Faction in religion.factions:
		for pref: Dictionary in faction.axis_preferences:
			if pref.get("axis", "") == axis:
				var pref_dir: int = pref.get("direction", 0)
				total += faction.influence * pref_dir * shift_direction
				break
	return total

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

# Jedna reguła dla napastnika i obrońcy: żywa religia NPC uderza zawsze, gdy trwają walki.
func should_attack_in_war(striker: Religion, war: War) -> bool:
	if striker == null or striker.defeated_at_turn != -1:
		return false
	if war.state != "BATTLING":
		return false
	return true

func choose_attack_target(war: War, striker_id: String, state: Node) -> String:
	# Spec 23: NPC ma te same reguły ataku co gracz — brak dozwolonego celu = brak ataku.
	var targets := WarManager.new().attackable_provinces(war, striker_id, state)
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
	var cb := choose_casus_belli(attacker, defender, state)
	if cb == "":
		return false
	var war := SupportManager.new().forecast(state, attacker.id, defender.id, cb)
	return best_attack_chance(war, state) >= AI_WAR_MIN_WIN_CHANCE

# Powód, z którym NPC wypowie wojnę: pierwszy dostępny; "" = żaden. Jeden wybór dla oceny szans i wypowiedzenia.
func choose_casus_belli(attacker: Religion, defender: Religion, state: Node) -> String:
	var cbs := WarManager.new().declarable_casus_belli(attacker, defender, state)
	return "" if cbs.is_empty() else cbs[0]

# Szansa napastnika w jego najlepszym ataku; 0 = nie ma czego atakować.
static func best_attack_chance(war: War, state: Node) -> float:
	var wm := WarManager.new()
	var best := 0.0
	for province_id: String in wm.attackable_provinces(war, war.attacker_id, state):
		best = maxf(best, wm.win_chance(war, war.attacker_id, province_id, state))
	return best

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
	return {"defender_id": best_target_id, "cb": choose_casus_belli(attacker, state.get_religion(best_target_id), state)}

# Spec 23 etap 7b: NPC pomaga, chyba że jest zmęczony wojną albo związany z przeciwnikiem. Bez losowania, więc
# prognoza w UI pokazuje to, co NPC naprawdę zrobi.
static func accepts_support_call(state: Node, npc: Religion, enemy_id: String) -> bool:
	return not SupportManager.new().is_tired(npc) and not DiplomacyManager.new().has_bond(state, npc.id, enemy_id)

# Osobno, żeby testy mogły wyłączyć los.
func should_call_coalition() -> bool:
	return rng.randf() < AI_COALITION_CHANCE

# Przeciw komu ta religia może zwołać koalicję: największe napięcie; "" = przeciw nikomu. except_id = nietykalny.
func choose_coalition_target(state: Node, religion: Religion, except_id: String = "") -> String:
	if religion.prestige < AI_COALITION_MIN_PRESTIGE:
		return ""
	var dm := DiplomacyManager.new()
	var cm := CoalitionManager.new()
	var best := ""
	var best_tension := 0.0
	for target: Religion in state.all_religions():
		var rel := dm.find_relation(state, religion.id, target.id)
		if target.id in [religion.id, except_id] or rel == null or rel.military_tension < AI_COALITION_TENSION \
				or rel.military_tension <= best_tension or cm.block_reason(state, religion.id, target.id) != "":
			continue
		best = target.id
		best_tension = rel.military_tension
	return best

static func accepts_coalition(npc: Religion) -> bool:
	return not SupportManager.new().is_tired(npc)

func should_offer_peace(war: War, npc_id: String, state: Node) -> bool:
	# Kto okupuje, od razu żąda aneksji; pozostali i religia już pokonana proszą o biały pokój dopiero ze zmęczenia.
	if war.state == "ENDED":
		return false
	var npc: Religion = state.get_religion(npc_id)
	if npc == null:
		return false
	if not WarManager.new().claimable_provinces(war, npc_id, state).is_empty():
		return true
	if war.attacker_id == npc_id:
		if npc.war_weariness > AI_PEACE_ATTACKER_WEARINESS_GIVE_UP:
			return true
		return false
	elif war.defender_id == npc_id:
		return npc.war_weariness > AI_PEACE_DEFENDER_WEARINESS
	return false

func compose_peace_terms(war: War, npc_id: String, state: Node) -> Dictionary:
	var wm := WarManager.new()
	if not wm.claimable_provinces(war, npc_id, state).is_empty():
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
		if pm.block_reason(state, religion.id, province.id) == "" and not province.is_protected(state.current_turn) \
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

# === Inicjatywa dyplomatyczna (spec 23, etap 6b) ===

# Osobno, żeby testy mogły wyłączyć los.
func should_start_diplomacy() -> bool:
	return rng.randf() < AI_DIPLOMACY_CHANCE

func should_break_alliance() -> bool:
	return rng.randf() < AI_BREAK_ALLIANCE_CHANCE

# {} = nic do zrobienia; inaczej {kind: "patronage" | "alliance" | "council" | "missionaries", to_id, axis}.
# Prośba o patronat nic nie kosztuje, więc nie wymaga prestiżu, i ma pierwszeństwo: zagrożenie nie czeka.
func choose_diplomatic_action(state: Node, religion: Religion) -> Dictionary:
	var patron_id := choose_patron(state, religion)
	if patron_id != "":
		return {"kind": "patronage", "to_id": patron_id, "axis": ""}
	if religion.prestige < AI_DIPLOMACY_MIN_PRESTIGE:
		return {}
	for partner_id: String in diplomatic_partners(state, religion):
		var action := _first_step(state, religion.id, partner_id)
		if not action.is_empty():
			return action
	return {}

# Najwięcej prowincji, potem prestiż. Czy NPC jest dość słaby i zagrożony, sprawdza bramka; napięcie sprawdza ona
# tylko w imieniu patrona NPC, więc żeby NPC nie prosił wrogiego gracza, pilnuje tego ten wybór. Były sojusznik czeka do następnej tury.
func choose_patron(state: Node, client: Religion) -> String:
	var dm := DiplomacyManager.new()
	var pm := ProposalManager.new()
	var graph: ProvinceGraph = state.province_graph
	var best: Religion = null
	var best_size := 0
	for patron: Religion in state.all_religions():
		if patron.id == client.id:
			continue
		# Bramka zakłada relację, więc pyta się ją tylko o pary, które już coś łączy.
		var rel := dm.find_relation(state, client.id, patron.id)
		if rel == null or rel.military_tension >= AI_DIPLOMACY_TENSION \
				or rel.alliance_ended_turn == state.current_turn \
				or dm.suzerainty_block_reason(state, client.id, patron.id) != "" \
				or not pm.is_open(state, client.id, patron.id):
			continue
		var size := graph.provinces_with_owner(patron.id).size()
		if best == null or size > best_size or (size == best_size and patron.prestige > best.prestige):
			best = patron
			best_size = size
	return "" if best == null else best.id

# Kandydaci w kolejności: ze wspólnym wrogiem, potem z najwyższym zaufaniem.
func diplomatic_partners(state: Node, religion: Religion) -> Array[String]:
	var dm := DiplomacyManager.new()
	var wm := WarManager.new()
	var found: Array[Dictionary] = []
	for other: Religion in state.all_religions():
		if other.id == religion.id or other.defeated_at_turn != -1:
			continue
		var rel := dm.find_relation(state, religion.id, other.id)
		# W turze rozstania były wasal i dawny patron ani byli sojusznicy nie zabiegają o siebie (napięcie po karze bywa niskie).
		if rel == null or rel.alliance_active or rel.military_tension >= AI_DIPLOMACY_TENSION \
				or state.current_turn in [rel.vassalage_ended_turn, rel.alliance_ended_turn] \
				or wm.find_war(religion.id, other.id, state) != null:
			continue
		found.append({"id": other.id, "trust": rel.theological_trust,
			"common_enemy": dm.common_enemy(state, religion.id, other.id) != ""})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["common_enemy"] != b["common_enemy"]:
			return a["common_enemy"]
		if a["trust"] != b["trust"]:
			return a["trust"] > b["trust"]
		return a["id"] < b["id"])
	var result: Array[String] = []
	result.assign(found.map(func(entry: Dictionary) -> String: return entry["id"]))
	return result

func _first_step(state: Node, source_id: String, target_id: String) -> Dictionary:
	var dm := DiplomacyManager.new()
	if ProposalManager.new().is_open(state, source_id, target_id):
		if dm.alliance_block_reason(state, source_id, target_id) == "":
			return {"kind": "alliance", "to_id": target_id, "axis": ""}
		var axis := choose_council_axis(state, source_id, target_id)
		if axis != "" and dm.council_block_reason(state, source_id, target_id, axis) == "":
			return {"kind": "council", "to_id": target_id, "axis": axis}
	if dm.get_or_create_relation(state, source_id, target_id).theological_trust > AI_ENVOY_MIN_TRUST \
			and dm.missionaries_block_reason(state, source_id, target_id) == "":
		return {"kind": "missionaries", "to_id": target_id, "axis": ""}
	return {}

# Bramka soboru nie pyta o frakcje zwołującego, więc pilnuje ich ten wybór: oś z największym ich poparciem,
# nigdy wbrew przewadze; przy remisie największe przesunięcie. "" = żadna.
func choose_council_axis(state: Node, source_id: String, target_id: String) -> String:
	var dm := DiplomacyManager.new()
	var source: Religion = state.get_religion(source_id)
	var best := ""
	var best_support := 0.0
	var best_size := 0.0
	for axis: String in source.axes:
		if dm.council_axis_block_reason(state, source_id, target_id, axis) != "":
			continue
		var shift := dm.council_shift(state, source_id, target_id, axis)
		var support := net_support(source, axis, shift)
		if support < 0.0:
			continue
		if best == "" or support > best_support or (support == best_support and absf(shift) > best_size):
			best = axis
			best_support = support
			best_size = absf(shift)
	return best

func should_renounce_suzerainty(state: Node, client: Religion) -> bool:
	if client.suzerain_id == "":
		return false
	var turns: int = state.defeat_progress.get(client.id, {}).get("vassalage_turns", 0)
	return VictoryManager.VASSAL_DEFEAT_TURNS_REQUIRED - turns <= AI_RENOUNCE_TURNS_LEFT \
			or not DiplomacyManager.new().is_threatened(state, client.id, client.suzerain_id)

func hostile_allies(state: Node, religion: Religion) -> Array[String]:
	var result: Array[String] = []
	for rel: RelationState in state.relations:
		if rel.alliance_active and rel.military_tension >= AI_DIPLOMACY_TENSION \
				and religion.id in [rel.religion_a_id, rel.religion_b_id]:
			result.append(rel.religion_b_id if rel.religion_a_id == religion.id else rel.religion_a_id)
	return result

# === Własne akcje (spec 23, etap 8b) ===

# Osobno, żeby testy mogły wyłączyć los.
func should_use_own_action() -> bool:
	return rng.randf() < AI_OWN_ACTION_CHANCE

# {} = nie ma powodu albo nie wolno; inaczej {target_id, axis, direction} (oś i kierunek tylko dla Soboru cesarskiego).
# only_owner_id != "" zawęża cele Ojca Pustyni do prowincji jednej religii.
func choose_own_action(state: Node, religion: Religion, only_owner_id: String = "") -> Dictionary:
	var actions := OwnActionManager.new()
	if actions.ready_block_reason(state, religion) != "":
		return {}
	if religion.action_id == OwnActionManager.IMPERIAL_COUNCIL:
		return _imperial_council_choice(state, religion)
	if religion.prestige < AI_OWN_ACTION_MIN_PRESTIGE:
		return {}
	var target_id := ""
	match religion.action_id:
		OwnActionManager.UMMA_CALL:
			if not state.active_wars.any(func(war: War) -> bool: return war.state == "BATTLING" and war.has_side(religion.id)):
				return {}
		OwnActionManager.PAPAL_LEGATE:
			target_id = _legate_target(state, religion)
		OwnActionManager.SACRED_FIRE:
			target_id = _fire_target(state, religion)
		OwnActionManager.DESERT_FATHER:
			target_id = _father_target(state, religion, only_owner_id)
		OwnActionManager.MECCA_FAIR:
			var dm := DiplomacyManager.new()
			if not actions.fair_partners(state, religion).any(func(id: String) -> bool:
					return not dm.get_or_create_relation(state, religion.id, id).alliance_active):
				return {}
		OwnActionManager.KUPALA_FEAST:
			if not religion.factions.any(func(f: Faction) -> bool: return f.tension > AI_FEAST_TENSION):
				return {}
	if actions.block_reason(state, religion, target_id) != "":
		return {}
	return {"target_id": target_id, "axis": "", "direction": 0}

# Cofa oś, która najdalej odeszła od początkowej, jeśli drażni to frakcje, a skok napięcia po soborze nie zbliży
# żadnej z nich do schizmy.
func _imperial_council_choice(state: Node, religion: Religion) -> Dictionary:
	var doctrine := DoctrineManager.new()
	var kind := DoctrineManager.ACTION_IMPERIAL_COUNCIL
	var best := {}
	var best_drift := 0.0
	for axis: String in religion.baseline_axes:
		var drift := religion.get_axis(axis) - float(religion.baseline_axes[axis])
		var direction := -1 if drift > 0.0 else 1
		if absf(drift) < AI_COUNCIL_MIN_DRIFT or absf(drift) <= best_drift \
				or doctrine.block_reason(state, religion, kind, axis, direction) != "":
			continue
		var opposed := religion.factions.any(func(f: Faction) -> bool:
			return f.axis_preferences.any(func(pref: Dictionary) -> bool:
				return pref.get("axis", "") == axis and pref.get("direction", 0) == direction))
		var calm := doctrine.preview(religion, kind, axis, direction).all(func(entry: Dictionary) -> bool:
			return entry["tension_after"] < SchismManager.NPC_RESPONSE_TENSION)
		if opposed and calm:
			best = {"target_id": "", "axis": axis, "direction": direction}
			best_drift = absf(drift)
	return best

# Pierwszy partner, u którego legat przekroczy próg soboru albo sojuszu; "" = żaden.
func _legate_target(state: Node, religion: Religion) -> String:
	var dm := DiplomacyManager.new()
	var actions := OwnActionManager.new()
	for id: String in diplomatic_partners(state, religion):
		var before := dm.get_or_create_relation(state, religion.id, id).theological_trust
		var after := actions.legate_trust(state, religion, id)
		if (before <= DiplomacyManager.COUNCIL_TRUST_THRESHOLD and after > DiplomacyManager.COUNCIL_TRUST_THRESHOLD) \
				or (before < DiplomacyManager.ALLIANCE_TRUST_THRESHOLD and after >= DiplomacyManager.ALLIANCE_TRUST_THRESHOLD):
			return id
	return ""

# Własna prowincja z najsilniejszą obcą presją; ostatniej nie da się nawrócić, więc jej nie chroni.
func _fire_target(state: Node, religion: Religion) -> String:
	var pm := PreacherManager.new()
	var best := ""
	var best_pressure := AI_FIRE_PRESSURE
	for province: Province in state.province_graph.provinces_with_owner(religion.id):
		var pressure := province.get_pressure(pm.top_threat(state, province))
		if pressure > best_pressure and not pm.is_last_province(state, province):
			best = province.id
			best_pressure = pressure
	return best

func _father_target(state: Node, religion: Religion, only_owner_id: String) -> String:
	var pm := PreacherManager.new()
	var best: Province = null
	for province: Province in state.province_graph.all_provinces():
		if (only_owner_id == "" or province.owner == only_owner_id) \
				and pm.father_block_reason(state, religion.id, province.id) == "" \
				and not province.is_protected(state.current_turn) \
				and (best == null or province.get_pressure(religion.id) > best.get_pressure(religion.id)):
			best = province
	return "" if best == null else best.id

# === Spec 23 etap 9d-1: świątynie ===

# "" = religia nie ma gdzie albo nie powinna budować: tylko w pokoju i z zapasem prestiżu ponad koszt.
func choose_temple_province(state: Node, religion: Religion) -> String:
	var land := LandManager.new()
	if SupportManager.new().is_supporting(state, religion.id) or state.active_wars.any(
			func(war: War) -> bool: return war.state != "ENDED" and war.has_side(religion.id)):
		return ""
	# Zachód nie wydaje prestiżu, którego wymaga jego własne zwycięstwo.
	var reserve := VictoryManager.WESTERN_PRESTIGE_REQUIRED if religion.id == "western_christianity" \
			else LandManager.NPC_TEMPLE_RESERVE
	if religion.prestige - land.temple_cost(state, religion.id) < reserve:
		return ""
	var best: Province = null
	for province: Province in state.province_graph.provinces_with_owner(religion.id):
		if land.temple_block_reason(state, religion, province.id) == "" \
				and (best == null or province.population > best.population):
			best = province
	return "" if best == null else best.id

func should_build_temple() -> bool:
	return rng.randf() < LandManager.NPC_TEMPLE_CHANCE

# === Spec 23 etap 9e: święto pogan ===

# Prowincja, której święto daje najwięcej: im bliżej nawrócenia sąsiad i im silniejsza kultura, tym więcej.
# Ostatnie prowincje sąsiadów się nie liczą. "" = nie ma gdzie albo po zapłacie nie zostałby zapas.
func choose_feast_province(state: Node, religion: Religion) -> String:
	var culture := CultureManager.new()
	if not culture.has_culture(religion) or religion.prestige - CultureManager.FEAST_COST < CultureManager.NPC_FEAST_RESERVE:
		return ""
	var preachers := PreacherManager.new()
	var best := ""
	var best_score := 0.0
	for province: Province in state.province_graph.provinces_with_owner(religion.id):
		if culture.feast_block_reason(state, religion.id, province.id) != "":
			continue
		var weight := 0.0
		for effect: Dictionary in culture.feast_effect(state, province.id):
			var target: Province = state.province_graph.get_province(effect["province_id"])
			if effect["after"] > effect["before"] and culture.holds(state, religion.id, target) \
					and not preachers.is_last_province(state, target):
				weight += 1.0 + target.get_pressure(religion.id) / 100.0
		var score: float = weight * culture.strength(state, province)["total"]
		if score > best_score:
			best_score = score
			best = province.id
	return best

# Osobno, żeby testy mogły wyłączyć los.
func should_feast() -> bool:
	return rng.randf() < CultureManager.NPC_FEAST_CHANCE

# === Spec 23 etap 9f: pomoc przy kataklizmie ===

# W ostatnim rozliczeniu kataklizmu już nie: ludzie doszliby po wszystkim, a mapa by ich nie pokazała.
func wants_to_aid(state: Node, religion: Religion, province: Province) -> bool:
	return state.current_turn < province.disaster_end_turn and AidManager.new().block_reason(state, religion, province.id) == "" and DiplomacyManager.new() \
			.get_or_create_relation(state, religion.id, province.owner).theological_trust > AidManager.NPC_MIN_TRUST

func should_send_aid() -> bool:
	return rng.randf() < AidManager.NPC_CHANCE

# === Spec 23 etap 9d-2: kataklizmy ===
# Losy kataklizmów są osobnymi metodami, żeby testy i scenariusze mogły je wyłączyć albo ustawić.

func should_strike_disaster() -> bool:
	return rng.randf() < DisasterManager.CHANCE

func choose_disaster_province(provinces: Array) -> Province:
	return null if provinces.is_empty() else provinces[rng.randi() % provinces.size()]

func choose_disaster_kind() -> String:
	return DisasterManager.KINDS[rng.randi() % DisasterManager.KINDS.size()]

func should_destroy_temple() -> bool:
	return rng.randf() < DisasterManager.EARTHQUAKE_TEMPLE_CHANCE

func should_spread_plague() -> bool:
	return rng.randf() < DisasterManager.PLAGUE_SPREAD_CHANCE

func choose_spread_target(targets: Array) -> Province:
	return targets[rng.randi() % targets.size()]

# === Spec 23 etap 9d-2: modlitwa ===

# "" = nie ma gdzie albo po zapłacie nie zostałby zapas; inaczej dotknięta prowincja z największą liczbą wiernych.
func choose_rescue_province(state: Node, religion: Religion) -> String:
	if religion.prestige - PrayerManager.COST < PrayerManager.NPC_RESCUE_RESERVE:
		return ""
	var prayers := PrayerManager.new()
	var best: Province = null
	for province: Province in state.province_graph.provinces_with_owner(religion.id):
		if prayers.rescue_block_reason(state, religion, province.id) == "" \
				and (best == null or province.population > best.population):
			best = province
	return "" if best == null else best.id

# O co NPC by poprosił: "" = o nic. Zapas jak przy świątyniach; kto tylko pomaga w cudzej wojnie, nie prosi.
func choose_grace(state: Node, religion: Religion) -> String:
	var reserve := VictoryManager.WESTERN_PRESTIGE_REQUIRED if religion.id == "western_christianity" \
			else LandManager.NPC_TEMPLE_RESERVE
	var prayers := PrayerManager.new()
	if religion.prestige - PrayerManager.COST < reserve or prayers.grace_block_reason(state, religion) != "":
		return ""
	if state.active_wars.any(func(war: War) -> bool: return war.state != "ENDED" and war.has_side(religion.id)):
		return PrayerManager.STRENGTH
	return "" if SupportManager.new().is_supporting(state, religion.id) else PrayerManager.HARVEST

func should_pray_grace() -> bool:
	return rng.randf() < PrayerManager.NPC_GRACE_CHANCE
