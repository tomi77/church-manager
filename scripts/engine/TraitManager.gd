class_name TraitManager
extends RefCounted

# Stałe cechy religii (spec 23, etap 8a): takie same dla gracza i NPC. Religia ze schizmy nie ma cechy.
# Reguły w innych managerach pytają tu o premię, a nie o religię, więc prognozy uwzględniają cechy same.
const UMMA := "umma"
const APOSTOLIC_SUCCESSION := "apostolic_succession"
const TRIBAL_PLURALISM := "tribal_pluralism"

const UMMA_PRESTIGE_PER_PROVINCE := 1
const APOSTOLIC_VASSAL_PRESTIGE := 5
const PLURALISM_EXTRA_MISSIONS := 1

# Prestiż na turę z cechy; 0 także wtedy, gdy warunek nie jest spełniony.
func prestige_per_turn(state: Node, religion: Religion) -> int:
	if religion.trait_id != UMMA or not _owns(state, religion, VictoryManager.ISLAM_MEKKA_ID):
		return 0
	return UMMA_PRESTIGE_PER_PROVINCE * state.province_graph.provinces_with_owner(religion.id).size()

# Jednorazowy prestiż patrona za nowego wasala.
func vassal_prestige(patron: Religion) -> int:
	var extra := APOSTOLIC_VASSAL_PRESTIGE if patron.trait_id == APOSTOLIC_SUCCESSION else 0
	return DiplomacyManager.SUZERAINTY_PATRON_PRESTIGE_GAIN + extra

func extra_preacher_missions(religion: Religion) -> int:
	return PLURALISM_EXTRA_MISSIONS if religion.trait_id == TRIBAL_PLURALISM else 0

func _owns(state: Node, religion: Religion, province_id: String) -> bool:
	var province: Province = state.province_graph.get_province(province_id)
	return province != null and province.owner == religion.id
