class_name TraitManager
extends RefCounted

# Stałe cechy religii (spec 23, etap 8a): takie same dla gracza i NPC. Religia ze schizmy nie ma cechy.
# Reguły w innych managerach pytają tu o premię, a nie o religię, więc prognozy uwzględniają cechy same.
const UMMA := "umma"
const CAESAROPAPISM := "caesaropapism"
const APOSTOLIC_SUCCESSION := "apostolic_succession"
const SASSANIAN_RESURRECTION := "sassanian_resurrection"
const DESERT_MEMORY := "desert_memory"
const TRIBAL_PLURALISM := "tribal_pluralism"
const BLOOD_AND_SOIL := "blood_and_soil"

const UMMA_PRESTIGE_PER_PROVINCE := 1
const CAESAROPAPISM_TENSION_CUT := 0.25	# o tyle wolniej rośnie napięcie frakcji
const APOSTOLIC_VASSAL_PRESTIGE := 5
const SASSANIAN_PROVINCE_LIMIT := 5	# premia do presji działa poniżej tylu prowincji
const SASSANIAN_PRESSURE_FACTOR := 2.0
const PERSEPOLIS_ARMY_BONUS := 0.10
const DESERT_PRESSURE_CUT := 0.25	# o tyle wolniej rośnie obca presja
const BLOOD_STRIKE_CUT := 0.10	# o tyle słabszy jest obcy, który uderza w prowincję tej religii

# Prestiż na turę z cechy; 0 także wtedy, gdy warunek nie jest spełniony.
func prestige_per_turn(state: Node, religion: Religion) -> int:
	if religion.trait_id != UMMA or not _owns(state, religion, VictoryManager.ISLAM_MEKKA_ID):
		return 0
	return UMMA_PRESTIGE_PER_PROVINCE * state.province_graph.provinces_with_owner(religion.id).size()

# Jednorazowy prestiż patrona za nowego wasala.
func vassal_prestige(patron: Religion) -> int:
	var extra := APOSTOLIC_VASSAL_PRESTIGE if patron.trait_id == APOSTOLIC_SUCCESSION else 0
	return DiplomacyManager.SUZERAINTY_PATRON_PRESTIGE_GAIN + extra

# Mnożnik siły kultury pogan.
func culture_factor(religion: Religion) -> float:
	return 1.0 + CultureManager.PLURALISM_BONUS if religion.trait_id == TRIBAL_PLURALISM else 1.0

# Mnożnik wzrostu napięcia frakcji; spadku nie zmienia.
func tension_growth_factor(religion: Religion) -> float:
	return 1.0 - CAESAROPAPISM_TENSION_CUT if religion.trait_id == CAESAROPAPISM else 1.0

# Mnożnik biernej presji, którą religia wywiera na sąsiednie prowincje.
func outgoing_pressure_factor(state: Node, religion: Religion) -> float:
	if religion.trait_id != SASSANIAN_RESURRECTION:
		return 1.0
	var few: bool = state.province_graph.provinces_with_owner(religion.id).size() < SASSANIAN_PROVINCE_LIMIT
	return SASSANIAN_PRESSURE_FACTOR if few else 1.0

# Mnożnik wzrostu obcej presji (sąsiedztwo i kaznodzieje) w prowincjach tej religii.
func incoming_pressure_factor(religion: Religion) -> float:
	return 1.0 - DESERT_PRESSURE_CUT if religion.trait_id == DESERT_MEMORY else 1.0

# Mnożnik siły armii w każdej walce: w ataku, w obronie i przy wsparciu.
func army_factor(state: Node, religion: Religion) -> float:
	var active := religion.trait_id == SASSANIAN_RESURRECTION \
			and _owns(state, religion, VictoryManager.ZOROASTRIANISM_PERSEPOLIS_ID)
	return 1.0 + PERSEPOLIS_ARMY_BONUS if active else 1.0

# Mnożnik siły uderzenia w tę prowincję. Właściciel, który odbija swoją ziemię, nie traci nic.
func strike_factor(state: Node, striker_id: String, target: Province) -> float:
	var owner: Religion = state.get_religion(target.owner)
	var active := owner != null and owner.trait_id == BLOOD_AND_SOIL and owner.id != striker_id
	return 1.0 - BLOOD_STRIKE_CUT if active else 1.0

func _owns(state: Node, religion: Religion, province_id: String) -> bool:
	var province: Province = state.province_graph.get_province(province_id)
	return province != null and province.owner == religion.id
