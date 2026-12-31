extends Node

var current_turn: int = 1
var player_religion_id: String = ""
var province_graph: ProvinceGraph = null

var _religions: Dictionary = {}
var pending_ideas: Array[Idea] = []
var scholar_missions: Array = []  # Untyped: Array[Dictionary] not supported as typed array in GDScript 2.0
var fruitless_returns: Array[String] = []	# religie, od których gracz nie dostał idei; czekają na zamknięcie komunikatu
var active_wars: Array[War] = []
var pending_defeat_events: Array[DefeatEvent] = []
var pending_peace_offers: Array[PeaceOffer] = []	# od NPC do gracza; ważne do najbliższego End Turn
var pending_condemnations: Array[Dictionary] = []	# {from_id: autor, target_id: potępiony}; do najbliższego End Turn
var pending_support_calls: Array[Dictionary] = []	# wezwania do wsparcia (opis pól w SupportManager); bez odpowiedzi do End Turn = odmowa
var pending_proposals: Array[Dictionary] = []	# sojusz, sobór albo patronat od NPC (opis pól w ProposalManager); do najbliższego End Turn
var pending_coalition_invites: Array[Dictionary] = []	# {from_id: zwołujący, target_id: cel}; do najbliższego End Turn, brak odpowiedzi to nie odmowa
var coalition_invite_after: Dictionary = {}	# cel → tura, od której ktoś znowu może zaprosić gracza przeciw niemu
var next_proposal_turn: int = 0	# wcześniej żaden NPC nie zwróci się do gracza z propozycją
var proposal_refused_until: Dictionary = {}	# religia, której gracz odmówił → tura, od której znowu może proponować
var relations: Array[RelationState] = []
var active_coalitions: Array[Coalition] = []
var missionary_missions: Array[MissionaryMission] = []
var preacher_missions: Array[PreacherMission] = []
# third_id: przeciwnik wspieranego (support_*) albo gracz, gdy należy do tej koalicji (coalition_*); rodzaj kataklizmu
# (disaster_*, temple_lost po trzęsieniu); prowincja, z której przyszła zaraza (plague_spread); łaska (grace_granted); rodzaj
# kataklizmu albo łaska (prayer_*); w innych rodzajach "".
var turn_events: Array[Dictionary] = []	# ostatnie rozliczenie tury: {kind, from_id, to_id, province_id, amount, third_id, turn}; rodzaje z TurnManager.PLAYER_TURN_KINDS także z tury gracza tuż przed nim
var provoked_by_player: Dictionary = {}	# religia → true: gracz ją zaatakował (wojna, kaznodzieje, interdykt), więc nie wiąże jej wobec niego NPC_GRACE_TURNS

var game_outcome: GameOutcome = null
var victory_progress: Dictionary = {}	# religion_id → {nazwa licznika: int}; lista liczników w VictoryManager.VICTORY_COUNTERS (porażki: DEFEAT_COUNTERS)
var defeat_progress: Dictionary = {}	# religion_id → {zero_provinces_turns: int, vassalage_turns: int}

func initialize(player_id: String, religions: Array[Religion], graph: ProvinceGraph) -> void:
	player_religion_id = player_id
	province_graph = graph
	_religions.clear()
	for r: Religion in religions:
		_religions[r.id] = r
	# Po wpisaniu wszystkich religii i grafu — snapshot startowych prowincji per religia
	# (potrzebny dla warunku Ragnarök w spec 12 §4.2) oraz ustawienie ever_owned_province
	# (prereq dla D1/D2 w spec 12 §5).
	for r: Religion in religions:
		var owned: Array[String] = []
		for province in graph.provinces_with_owner(r.id):
			owned.append(province.id)
		r.starting_provinces_snapshot = owned
		r.baseline_axes = r.axes.duplicate()
		if not owned.is_empty():
			r.ever_owned_province = true

func get_player_religion() -> Religion:
	return get_religion(player_religion_id)

func get_religion(religion_id: String) -> Religion:
	return _religions.get(religion_id, null)

func all_religions() -> Array[Religion]:
	var result: Array[Religion] = []
	for r: Religion in _religions.values():
		result.append(r)
	return result

func add_religion(religion: Religion) -> void:
	_religions[religion.id] = religion

func advance_turn() -> void:
	current_turn += 1

func is_game_over() -> bool:
	return game_outcome != null

func record_event(kind: String, from_id: String, to_id: String, province_id: String = "", amount: int = 0,
		third_id: String = "") -> void:
	turn_events.append({"kind": kind, "from_id": from_id, "to_id": to_id, "province_id": province_id,
		"amount": amount, "third_id": third_id, "turn": current_turn})

func reset() -> void:
	# Zeruje wszystkie pola do stanu sprzed initialize(). Wywoływane przez MainShell
	# („Nowa gra” i „Wróć na ekran startowy”) przed change_scene_to_file. Autoload jest persistent w Godot — brak resetu
	# powoduje wyciek stanu między grami.
	#
	# CRITICAL: gdy w przyszłości dojdzie nowe pole do GameState, MUSI tu trafić.
	# Test test_reset_* w tests/engine/test_game_state.gd weryfikuje każde pole osobno.
	current_turn = 1
	player_religion_id = ""
	province_graph = null
	_religions.clear()
	pending_ideas.clear()
	scholar_missions.clear()
	fruitless_returns.clear()
	active_wars.clear()
	pending_defeat_events.clear()
	pending_peace_offers.clear()
	pending_condemnations.clear()
	pending_support_calls.clear()
	pending_proposals.clear()
	pending_coalition_invites.clear()
	coalition_invite_after.clear()
	next_proposal_turn = 0
	proposal_refused_until.clear()
	relations.clear()
	active_coalitions.clear()
	missionary_missions.clear()
	preacher_missions.clear()
	turn_events.clear()
	provoked_by_player.clear()
	game_outcome = null
	victory_progress.clear()
	defeat_progress.clear()
