class_name TraitTexts
extends RefCounted

# Teksty o cesze religii (spec 23, etap 8a). Nazwy i opisy są w UIConstants.TRAIT_INFO.

# Jedna linia do paneli; "" = religia bez cechy (ze schizmy).
static func line(religion: Religion) -> String:
	if not UIConstants.TRAIT_INFO.has(religion.trait_id):
		return ""
	var info: Dictionary = UIConstants.TRAIT_INFO[religion.trait_id]
	return "Cecha: %s. %s" % [info["name"], info["description"]]

# Czy cecha gracza działa w tej chwili.
static func status(state: Node, religion: Religion) -> String:
	var traits := TraitManager.new()
	match religion.trait_id:
		TraitManager.UMMA:
			var gain := traits.prestige_per_turn(state, religion)
			return "Działa: +%d prestiżu na turę." % gain if gain > 0 \
					else "Nie działa: Mekkę ma inna religia (%s)." % _owner_name(state, VictoryManager.ISLAM_MEKKA_ID)
		TraitManager.SASSANIAN_RESURRECTION:
			var owned: int = state.province_graph.provinces_with_owner(religion.id).size()
			var pressure := "Presja: działa" if traits.outgoing_pressure_factor(state, religion) > 1.0 else "Presja: nie działa"
			var army := "Armia: działa, Persepolis jest Twoje." if traits.army_factor(state, religion) > 1.0 \
					else "Armia: nie działa, Persepolis ma inna religia (%s)." % _owner_name(state, VictoryManager.ZOROASTRIANISM_PERSEPOLIS_ID)
			return "%s (Twoje prowincje: %d).\n%s" % [pressure, owned, army]
		TraitManager.TRIBAL_PLURALISM:
			var sent: int = state.preacher_missions.filter(
				func(mission: PreacherMission) -> bool: return mission.source_id == religion.id).size()
			return "Misje w drodze: %d z %d." % [sent, PreacherManager.new().mission_limit(state, religion.id)]
		TraitManager.APOSTOLIC_SUCCESSION:
			return "Nowy wasal da Ci %d prestiżu." % traits.vassal_prestige(religion)
	return "Działa zawsze." if UIConstants.TRAIT_INFO.has(religion.trait_id) else ""

static func _owner_name(state: Node, province_id: String) -> String:
	var province: Province = state.province_graph.get_province(province_id)
	var owner: Religion = null if province == null else state.get_religion(province.owner)
	return "nikt" if owner == null else owner.display_name
