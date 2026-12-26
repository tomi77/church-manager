class_name ProposalManager
extends RefCounted

# Propozycje NPC (spec 23, etap 6b): sojusz, sobór i prośba o patronat. Drugi NPC zgadza się od razu, bo zgodę sprawdza
# bramka z DiplomacyManager. Do gracza propozycja trafia przez GameState.pending_proposals i czeka na odpowiedź
# w okienku do najbliższego End Turn.
# Propozycja: {kind: "alliance" | "council" | "patronage", from_id, to_id, axis (tylko sobór), turn}.
# Przy "patronage" from_id prosi, żeby to_id zostało jego patronem.

# Po propozycji w turze T następna od kogokolwiek od T+10, a od religii, której gracz odmówił, od T+20.
const INTERVAL_TURNS := 10

# Czy wolno teraz zwrócić się do to_id. Limit chroni tylko gracza.
func is_open(state: Node, from_id: String, to_id: String) -> bool:
	if not WarManager.new().player_decides(to_id, state):
		return true
	return state.current_turn >= state.next_proposal_turn \
			and state.current_turn >= int(state.proposal_refused_until.get(from_id, 0))

# "" = nadal możliwa; inaczej powód ze wspólnej bramki danej akcji.
func block_reason(state: Node, offer: Dictionary) -> String:
	var dm := DiplomacyManager.new()
	match offer["kind"]:
		"alliance": return dm.alliance_block_reason(state, offer["from_id"], offer["to_id"])
		"council":
			# Bramka z pustą osią pyta o dowolną oś, a propozycja musi mieć konkretną.
			if offer["axis"] == "":
				return "invalid"
			return dm.council_block_reason(state, offer["from_id"], offer["to_id"], offer["axis"])
		"patronage": return dm.suzerainty_block_reason(state, offer["from_id"], offer["to_id"])
	return "invalid"

func submit(state: Node, kind: String, from_id: String, to_id: String, axis: String = "") -> bool:
	var offer := {"kind": kind, "from_id": from_id, "to_id": to_id, "axis": axis, "turn": state.current_turn}
	if block_reason(state, offer) != "" or not is_open(state, from_id, to_id):
		return false
	if not WarManager.new().player_decides(to_id, state):
		return _conclude(state, offer)
	state.next_proposal_turn = state.current_turn + INTERVAL_TURNS
	state.pending_proposals.append(offer)
	return true

# Zgoda zawiera umowę, jeśli bramka nadal puszcza; dopiero wtedy proponujący płaci.
func answer(state: Node, offer: Dictionary, accept: bool) -> bool:
	if not state.pending_proposals.has(offer):
		return false
	state.pending_proposals.erase(offer)
	if not accept:
		state.proposal_refused_until[offer["from_id"]] = int(offer["turn"]) + 2 * INTERVAL_TURNS
		return false
	return _conclude(state, offer)

# Każda z tych funkcji sama sprawdza swoją bramkę i pobiera koszt od proponującego.
func _conclude(state: Node, offer: Dictionary) -> bool:
	var dm := DiplomacyManager.new()
	match offer["kind"]:
		"alliance": return dm.declare_alliance(state, offer["from_id"], offer["to_id"])
		"council": return dm.ecumenical_council(state, offer["from_id"], offer["to_id"], offer["axis"])
		"patronage": return dm.recognize_suzerainty(state, offer["from_id"], offer["to_id"])
	return false
