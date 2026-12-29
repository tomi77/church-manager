# scripts/engine/DoctrineManager.gd
class_name DoctrineManager
extends RefCounted

const SOBOR_PRESTIGE_COST := 30
const EDICT_PRESTIGE_COST := 15
const EDICT_MAX_DELTA := 5.0
const FACTION_TENSION_FROM_SOBOR := 8.0
const SCHOLAR_MISSION_TURNS := 3
const SCHOLAR_PRESTIGE_COST := 10
const IDEA_MIN_AXIS_DIFF := 10.0
const IDEA_DELTA_FACTOR := 0.3
const IDEA_MAX_DELTA := 8.0
const IDEA_LIFETIME_TURNS := 5	# tur gracza na decyzję
const COUNCIL_MAX_DELTA := 10.0
const ACTION_EDICT := "edict"
const ACTION_COUNCIL := "council"
const ACTION_IMPERIAL_COUNCIL := "imperial_council"	# własna akcja Bizancjum (spec 23, etap 8b)
const IMPERIAL_ANGERED_TENSION := 16.0	# dla frakcji, którym ta zmiana szkodzi; pozostałe jak po zwykłym soborze

# Każda reguła: {"min": X} = oś >= X, {"max": X} = oś <= X. Klucze są wzajemnie wykluczające się.
const AXIS_THRESHOLDS: Dictionary = {
	"A": [
		{"min": 75.0, "actions": ["dogma_canon"]},
		{"max": 25.0, "actions": ["mystical_revelation"]},
	],
	"B": [
		{"min": 75.0, "actions": ["papal_interdicts"]},
		{"max": 25.0, "actions": ["popular_council"]},
	],
	"C": [
		{"min": 75.0, "actions": ["ecumenism", "fusion_rite"]},
		{"max": 25.0, "actions": ["inquisition", "anathema"]},
	],
	# Oś D (Doczesność↔Transcendencja) nie ma akcji progowych w tym PoC — celowe pominięcie.
}

func available_threshold_actions(religion: Religion) -> Array[String]:
	var result: Array[String] = []
	for axis: String in AXIS_THRESHOLDS.keys():
		var value := religion.get_axis(axis)
		for rule: Dictionary in AXIS_THRESHOLDS[axis]:
			if rule.has("min") and value >= rule["min"]:
				for action: String in rule["actions"]:
					result.append(action)
			elif rule.has("max") and value <= rule["max"]:
				for action: String in rule["actions"]:
					result.append(action)
	return result

func call_sobor(religion: Religion, axis: String, delta: float) -> bool:
	if religion.prestige < SOBOR_PRESTIGE_COST:
		return false
	religion.add_prestige(-SOBOR_PRESTIGE_COST)
	religion.shift_axis(axis, clampf(delta, -COUNCIL_MAX_DELTA, COUNCIL_MAX_DELTA))
	for faction: Faction in religion.factions:
		faction.add_tension(FACTION_TENSION_FROM_SOBOR)
	return true

func issue_edict(religion: Religion, axis: String, delta: float) -> bool:
	if religion.prestige < EDICT_PRESTIGE_COST:
		return false
	religion.add_prestige(-EDICT_PRESTIGE_COST)
	var clamped_delta := clampf(delta, -EDICT_MAX_DELTA, EDICT_MAX_DELTA)
	religion.shift_axis(axis, clamped_delta)
	return true

func action_cost(kind: String) -> int:
	match kind:
		ACTION_COUNCIL: return SOBOR_PRESTIGE_COST
		ACTION_IMPERIAL_COUNCIL: return OwnActionManager.COSTS[OwnActionManager.IMPERIAL_COUNCIL]
	return EDICT_PRESTIGE_COST

func action_delta(kind: String) -> float:
	return EDICT_MAX_DELTA if kind == ACTION_EDICT else COUNCIL_MAX_DELTA

# "" = dostępne; inaczej "invalid" | "game_over" | "used" | "axis_limit" | "prestige", a dla Soboru cesarskiego
# także "no_action" | "cooldown".
func block_reason(state: Node, religion: Religion, kind: String, axis: String, direction: int) -> String:
	if not [ACTION_EDICT, ACTION_COUNCIL, ACTION_IMPERIAL_COUNCIL].has(kind) or not religion.axes.has(axis) or absi(direction) != 1:
		return "invalid"
	if state.is_game_over() or religion.defeated_at_turn != -1:
		return "game_over"
	if kind == ACTION_IMPERIAL_COUNCIL:
		if religion.action_id != OwnActionManager.IMPERIAL_COUNCIL:
			return "no_action"
		if OwnActionManager.new().cooldown_left(state, religion) > 0:
			return "cooldown"
	if religion.last_doctrine_action_turn == state.current_turn:
		return "used"
	var value := religion.get_axis(axis)
	if (direction > 0 and value >= 100.0) or (direction < 0 and value <= 0.0):
		return "axis_limit"
	if religion.prestige < action_cost(kind):
		return "prestige"
	return ""

func perform(state: Node, religion: Religion, kind: String, axis: String, direction: int) -> bool:
	if block_reason(state, religion, kind, axis, direction) != "":
		return false
	var delta := action_delta(kind) * direction
	var done := true
	match kind:
		ACTION_COUNCIL: done = call_sobor(religion, axis, delta)
		ACTION_EDICT: done = issue_edict(religion, axis, delta)
		ACTION_IMPERIAL_COUNCIL: _hold_imperial_council(state, religion, axis, direction)
	if done:
		religion.last_doctrine_action_turn = state.current_turn
	return done

func _hold_imperial_council(state: Node, religion: Religion, axis: String, direction: int) -> void:
	for entry: Dictionary in preview(religion, ACTION_IMPERIAL_COUNCIL, axis, direction):
		entry["faction"].tension = entry["tension_after"]
	religion.shift_axis(axis, action_delta(ACTION_IMPERIAL_COUNCIL) * direction)
	OwnActionManager.new().pay(state, religion)

# Skutek edyktu albo soboru dla frakcji, bez zmiany stanu.
func preview(religion: Religion, kind: String, axis: String, direction: int) -> Array[Dictionary]:
	return preview_shift(religion, axis, action_delta(kind) * direction,
		0.0 if kind == ACTION_EDICT else FACTION_TENSION_FROM_SOBOR,
		IMPERIAL_ANGERED_TENSION if kind == ACTION_IMPERIAL_COUNCIL else -1.0)

# Skutek dowolnej zmiany osi: napięcie zaraz po niej, zmiana na turę i czy rozbieżność frakcji
# wzrośnie (angered). jolt = jednorazowy skok napięcia; angered_jolt = skok rozgniewanych (-1 = taki sam).
func preview_shift(religion: Religion, axis: String, delta: float, jolt: float = 0.0, angered_jolt: float = -1.0) -> Array[Dictionary]:
	var shifted := religion.axes.duplicate()
	shifted[axis] = clampf(religion.get_axis(axis) + delta, 0.0, 100.0)
	var result: Array[Dictionary] = []
	for faction: Faction in religion.factions:
		var opposed := religion.opposed_shift(faction, shifted)
		var angered := opposed > religion.opposed_shift(faction) + 0.001
		var after := clampf(faction.tension + (angered_jolt if angered and angered_jolt >= 0.0 else jolt), 0.0, 100.0)
		result.append({
			"faction": faction,
			"tension_after": after,
			"per_turn": TurnManager.tension_step(religion, after, opposed, shifted) - after,
			"angered": angered,
		})
	return result

# Trwająca wyprawa danej religii; {} = żadna.
func scholar_mission_of(state: Node, religion_id: String) -> Dictionary:
	for mission: Dictionary in state.scholar_missions:
		if mission["from_religion_id"] == religion_id:
			return mission
	return {}

# Wspólna bramka gracza i NPC. "" = można wysłać; inaczej "invalid" | "game_over" | "in_transit" |
# "self" | "target_defeated" | "no_difference" | "prestige".
func scholar_block_reason(state: Node, sender: Religion, target: Religion) -> String:
	if sender == null:
		return "invalid"
	if state.is_game_over() or sender.defeated_at_turn != -1:
		return "game_over"
	if sender.id == state.player_religion_id and not scholar_mission_of(state, sender.id).is_empty():
		return "in_transit"
	if target == null:
		return "invalid"
	if target.id == sender.id:
		return "self"
	if target.defeated_at_turn != -1:
		return "target_defeated"
	if generate_idea(sender.id, target.id, state) == null:
		return "no_difference"
	if sender.prestige < SCHOLAR_PRESTIGE_COST:
		return "prestige"
	return ""

func dispatch_scholar(state: Node, from_religion_id: String, to_religion_id: String) -> bool:
	var sender: Religion = state.get_religion(from_religion_id)
	if scholar_block_reason(state, sender, state.get_religion(to_religion_id)) != "":
		return false
	sender.add_prestige(-SCHOLAR_PRESTIGE_COST)
	state.scholar_missions.append({
		"from_religion_id": from_religion_id,
		"to_religion_id": to_religion_id,
		"turns_remaining": SCHOLAR_MISSION_TURNS,
	})
	return true

# Idea przesuwa odbiorcę w stronę źródła na osi, na której różnią się najbardziej; null = za mała
# różnica. Tylko czyta stan, więc UI używa jej też jako prognozy.
func generate_idea(recipient_id: String, source_id: String, state: Node) -> Idea:
	var recipient: Religion = state.get_religion(recipient_id)
	var source: Religion = state.get_religion(source_id)
	if recipient == null or source == null:
		return null
	var best_axis := ""
	var best_diff := 0.0
	for axis: String in ["A", "B", "C", "D"]:
		var diff := source.get_axis(axis) - recipient.get_axis(axis)
		if absf(diff) > absf(best_diff):
			best_diff = diff
			best_axis = axis
	if absf(best_diff) < IDEA_MIN_AXIS_DIFF:
		return null
	var idea := Idea.new()
	idea.recipient_id = recipient_id
	idea.from_religion_id = source_id
	idea.axis = best_axis
	idea.delta = clampf(best_diff * IDEA_DELTA_FACTOR, -IDEA_MAX_DELTA, IDEA_MAX_DELTA)
	# Powstaje przed advance_turn(), więc gracz widzi ją od następnej tury.
	idea.expires_turn = state.current_turn + IDEA_LIFETIME_TURNS
	return idea

func accept_idea(idea: Idea, religion: Religion, state: Node) -> void:
	religion.shift_axis(idea.axis, idea.delta)
	# Spec 12 §8: rejestracja źródła dla warunku Manicheizm Synkretyczna Iluminacja.
	# Guard chroni przed self-source (artefakt edge case) i pustym from_religion_id.
	if idea.from_religion_id != "" and idea.from_religion_id != religion.id:
		if not religion.absorbed_idea_sources.has(idea.from_religion_id):
			religion.absorbed_idea_sources.append(idea.from_religion_id)
	state.pending_ideas.erase(idea)

func reject_idea(idea: Idea, state: Node) -> void:
	state.pending_ideas.erase(idea)

# Ile razy można jeszcze zakończyć turę, zanim idea przepadnie; 1 = ostatnia tura na decyzję.
func idea_turns_left(idea: Idea, state: Node) -> int:
	return idea.expires_turn - state.current_turn + 1

func _is_out(state: Node, religion: Religion) -> bool:
	return religion == null or state.is_game_over() or religion.defeated_at_turn != -1

# Idee, o których religia może teraz zdecydować.
func decidable_ideas(state: Node, religion: Religion) -> Array[Idea]:
	var result: Array[Idea] = []
	if _is_out(state, religion):
		return result
	for idea: Idea in state.pending_ideas:
		if idea.recipient_id == religion.id:
			result.append(idea)
	return result

# Co czeka na gracza w skrzynce: idee (Idea), potem powroty bez idei (ID religii).
func inbox_items(state: Node, player: Religion) -> Array:
	var items: Array = []
	if not _is_out(state, player):
		items.append_array(decidable_ideas(state, player))
		items.append_array(state.fruitless_returns)
	return items

func inbox_count(state: Node, player: Religion) -> int:
	return inbox_items(state, player).size()

# Decyzja ze skrzynki. Darmowa i niezależna od akcji doktrynalnej tury.
func decide_idea(state: Node, idea: Idea, accepted: bool) -> bool:
	var recipient: Religion = state.get_religion(idea.recipient_id)
	if not decidable_ideas(state, recipient).has(idea):
		return false
	if accepted:
		accept_idea(idea, recipient, state)
	else:
		reject_idea(idea, state)
	return true

func dismiss_fruitless_return(state: Node, source_id: String) -> void:
	state.fruitless_returns.erase(source_id)
