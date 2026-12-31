class_name CultureTexts
extends RefCounted

# Teksty o kulturze pogan i święcie (spec 23, etap 9e). Liczby liczy CultureManager.

# Przyrost na turę: zaokrąglony do 0,1, ale nigdy „+0”, gdy coś przybywa.
static func gain(value: float) -> String:
	return "0" if value <= 0.0 else "+" + _decimal(maxf(0.1, snappedf(value, 0.1)))

# Mnożnik siły: „×0,7”.
static func factor(value: float) -> String:
	return "×" + _decimal(value)

# Presja jak w paskach: obcięta, nie zaokrąglona.
static func pressure(value: float) -> String:
	return UIConstants.format_number(value).replace(".", ",")

static func _decimal(value: float) -> String:
	return ("%.2f" % value).rstrip("0").rstrip(".").replace(".", ",")

static func provinces(n: int) -> String:
	if n == 1:
		return "1 prowincja"
	var teen: bool = n % 100 >= 12 and n % 100 <= 14
	return "%d %s" % [n, "prowincje" if n % 10 >= 2 and n % 10 <= 4 and not teen else "prowincji"]

# Z czego wynika przyrost w obcej prowincji; tylko mnożniki różne od 1. Wspólne osobno, różne przy źródłach.
static func factor_lines(state: Node, religion_id: String, target: Province) -> Array[String]:
	var culture := CultureManager.new()
	var religion: Religion = state.get_religion(religion_id)
	var common: Array[String] = []
	var own: Array[String] = []
	for id: String in state.province_graph.get_neighbors(target.id):
		var source: Province = state.province_graph.get_province(id)
		if source == null or source.owner != religion_id:
			continue
		var parts := culture.strength(state, source)
		if common.is_empty():
			if _differs(parts["size"]):
				common.append("%s %s" % [provinces(parts["provinces"]), factor(parts["size"])])
			if _differs(parts["trait"]):
				common.append("%s %s" % [UIConstants.TRAIT_INFO[religion.trait_id]["name"], factor(parts["trait"])])
			if _differs(parts["doctrine"]):
				common.append("%s %s" % [UIConstants.AXIS_POLE_NAMES["A"][DoctrineEffects.pole(religion.get_axis("A"))],
					factor(parts["doctrine"])])
		var local: Array[String] = []
		for row: Array in [["wierni", "believers"], ["świątynia", "temple"], ["święto", "feast"]]:
			if _differs(parts[row[1]]):
				local.append("%s %s" % [row[0], factor(parts[row[1]])])
		if not local.is_empty():
			own.append("%s: %s." % [source.display_name, ", ".join(local)])
	var lines: Array[String] = []
	if not common.is_empty():
		lines.append("Siła: %s." % ", ".join(common))
	lines.append_array(own)
	var owner: Religion = state.get_religion(target.owner)
	if owner != null:
		var resistance := TraitManager.new().incoming_pressure_factor(owner) \
				* DoctrineEffects.new().incoming_pressure_factor(owner)
		if _differs(resistance):
			lines.append("Odporność celu: %s." % factor(resistance))
	return lines

static func _differs(value: float) -> bool:
	return not is_equal_approx(snappedf(value, 0.01), 1.0)

# Dlaczego kultura stoi albo nie przejdzie dalej niż 50; "" = działa bez przeszkód.
static func stop_text(state: Node, religion_id: String, target: Province) -> String:
	var reason := CultureManager.new().stop_reason(state, religion_id, target)
	var value := target.get_pressure(religion_id)
	var cap := int(Province.PASSIVE_PRESSURE_CAP)
	var decay := "presja opada o %d na turę do %d" % [int(PreacherManager.PRESSURE_DECAY), cap]
	var text := ""
	match reason:
		"war", "alliance":
			var name := "Wojna" if reason == "war" else "Sojusz"
			if value > cap:
				text = "%s zatrzymuje kulturę: %s." % [name, decay]
			elif value == cap:
				text = "%s zatrzymuje kulturę na %d." % [name, cap]
			else:
				text = "%s: powyżej %d kultura nie przejdzie." % [name, cap]
		"no_border":
			text = "Brak wspólnej granicy: %s." % decay if value > cap else "Brak wspólnej granicy."
		"no_believers":
			text = "Brak wiernych po sąsiedzku: %s." % decay if value > cap else "Brak wiernych po sąsiedzku."
		"early":
			text = "Do tury %d chroni Cię początek gry: kultura zatrzyma się na %d." % [TurnManager.NPC_GRACE_TURNS, cap]
	if not target.is_protected(state.current_turn):
		return text
	# Pod Świętym Ogniem nic nie przybywa, ale zatrzymana kultura i tak traci presję powyżej 50.
	return "Chroni ją Święty Ogień." + (" " + text if value > cap and text != "" else "")

# „+4 na turę” albo „stoi”.
static func rate(value: float) -> String:
	return "%s na turę" % gain(value) if value > 0.0 else "stoi"

# Skąd różnica 0 w skutku święta w prowincji source.
static func unchanged_reason(state: Node, religion_id: String, source: Province, target: Province) -> String:
	if target.is_protected(state.current_turn):
		return "Święty Ogień"
	if CultureManager.new().strength(state, source)["believers"] <= 0.0:
		return "brak wiernych"
	match CultureManager.new().stop_reason(state, religion_id, target):
		"war":
			return "wojna"
		"alliance":
			return "sojusz"
	return "pełna presja"
