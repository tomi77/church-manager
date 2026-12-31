class_name TurnSummary
extends RefCounted

# Teksty podsumowania tury z GameState.turn_events (spec 23, etap 5a).
# {} = nic do pokazania; inaczej {"own": sprawy gracza, "world": reszta świata}.
# Misjonarzy między NPC nie ma na liście: zmieniają tylko zaufanie, a powtarzaliby się co kilka tur.
# Okupacji i odbić między NPC też nie: w długiej wojnie byłyby co turę, a granice zmienia dopiero aneksja.
const WORLD_KINDS: Array[String] = ["war_declared", "annexed", "converted", "schism", "alliance_made", "alliance_broken",
	"council_held", "vassalage_accepted", "vassalage_renounced", "vassal_released", "vassal_revolt",
	"support_given", "support_refused", "support_ended", "coalition_formed", "coalition_left", "coalition_dissolved"]

const LOSS_KINDS: Array[String] = ["battle_losses", "support_losses"]
const DISASTER_KINDS: Array[String] = ["disaster_started", "plague_spread", "disaster_losses", "disaster_ended"]

static func build(state: Node) -> Dictionary:
	var own: Array[String] = []
	var world: Array[String] = []
	var losses := {}	# wojna → {line: wiersz w own, amount, provinces}
	var disasters := {}	# zbiorcze wiersze o kataklizmach, klucz → {line, amount, items}
	for event: Dictionary in state.turn_events:
		if event["kind"] in DISASTER_KINDS:
			_add_disaster(own, world, disasters, event, state)
		elif event["kind"] == CultureManager.FEAST_EVENT:
			_append(own, _feast_text(event, state))
		elif event["kind"] in LOSS_KINDS and event["from_id"] == state.player_religion_id:
			_add_losses(own, losses, event, state)
		elif event["from_id"] == state.player_religion_id:
			_append(own, _text_from_player(event, state))
		elif event["to_id"] == state.player_religion_id:
			_append(own, _text_to_player(event, state))
		elif event["third_id"] == state.player_religion_id:
			_append(own, _text_with_player(event, state))
		elif event["kind"] in WORLD_KINDS:
			_append(world, _world_text(event, state))
	return {} if own.is_empty() and world.is_empty() else {"own": own, "world": world}

# Kilka bitew tej samej wojny (tych samych stron) to jeden wiersz z sumą.
static func _add_losses(lines: Array[String], losses: Dictionary, event: Dictionary, state: Node) -> void:
	var key := [event["kind"], event["to_id"], event["third_id"]]
	if not losses.has(key):
		losses[key] = {"line": lines.size(), "amount": 0, "provinces": []}
		lines.append("")
	var entry: Dictionary = losses[key]
	entry["amount"] += event["amount"]
	if not event["province_id"] in entry["provinces"]:
		entry["provinces"].append(event["province_id"])
	var places := UIConstants.province_names(entry["provinces"], state)
	lines[entry["line"]] = "Straty wiernych w bitwach: %d (przeciwnik: %s; prowincje: %s)." % [
			entry["amount"], _religion(event["to_id"], state), places] if event["kind"] == "battle_losses" \
		else "Straty wiernych za pomoc w wojnie: %d (wspierana strona: %s, przeciwnik: %s; prowincje: %s)." % [
			entry["amount"], _religion(event["to_id"], state), _third(event, state), places]

# from_id to właściciel dotkniętej prowincji. Ubytki i końce zbierają się w po jednym wierszu. Z cudzych gracz
# słyszy o początku: o zarazie obok jego ziem wśród swoich spraw, o reszcie w wieściach ze świata.
static func _add_disaster(lines: Array[String], world: Array[String], groups: Dictionary, event: Dictionary, state: Node) -> void:
	var kind: String = event["kind"]
	var province := _province(event, state)
	if event["from_id"] != state.player_religion_id:
		var plague: bool = kind == "plague_spread" \
				or (kind == "disaster_started" and event["third_id"] == DisasterManager.PLAGUE)
		if plague and _next_to_player(event["province_id"], state):
			var near := _group(lines, groups, "near")
			near["items"].append(province)
			lines[near["line"]] = "Zaraza tuż obok Twoich ziem: %s." % ", ".join(near["items"])
		elif kind in ["disaster_started", "plague_spread"]:
			var abroad := _group(world, groups, "abroad")
			abroad["items"].append("%s (%s, %s)" % [province, UIConstants.DISASTER_NAMES[
				DisasterManager.PLAGUE if plague else event["third_id"]], _religion(event["from_id"], state)])
			world[abroad["line"]] = "Kataklizmy: %s." % ", ".join(abroad["items"])
		return
	match kind:
		"disaster_started":
			lines.append("Kataklizm w prowincji %s: %s.%s" % [
				province, UIConstants.DISASTER_NAMES[event["third_id"]], _dead(event["amount"])])
		"plague_spread":
			lines.append("Zaraza przeszła na Twoją ziemię: %s (z prowincji %s).%s" % [
				province, UIConstants.province_names([event["third_id"]], state), _dead(event["amount"])])
		"disaster_losses":
			var losses := _group(lines, groups, kind)
			losses["amount"] += event["amount"]
			losses["items"].append("%s: %s" % [province, UIConstants.DISASTER_NAMES[event["third_id"]]])
			lines[losses["line"]] = "Kataklizmy zabierają wiernych: %d (%s)." % [losses["amount"], ", ".join(losses["items"])]
		"disaster_ended":
			# Straty po trzęsieniu były jednorazowe, więc nie ma czego odwoływać.
			if event["third_id"] == DisasterManager.EARTHQUAKE:
				return
			var ended := _group(lines, groups, kind)
			ended["items"].append("%s (%s)" % [province, UIConstants.DISASTER_NAMES[event["third_id"]]])
			lines[ended["line"]] = "Kataklizm minął: %s." % ", ".join(ended["items"])

# Gracz słyszy tylko o cudzym święcie obok swoich ziem.
static func _feast_text(event: Dictionary, state: Node) -> String:
	if event["from_id"] == state.player_religion_id or not _next_to_player(event["province_id"], state):
		return ""
	return "Tuż obok Twoich ziem święto: %s, %s (%s)." % [
		UIConstants.feast_name(event["from_id"]), _province(event, state), _religion(event["from_id"], state)]

static func _dead(amount: int) -> String:
	return " Zginęło wiernych: %d." % amount if amount > 0 else ""

static func _group(lines: Array[String], groups: Dictionary, key: String) -> Dictionary:
	if not groups.has(key):
		groups[key] = {"line": lines.size(), "amount": 0, "items": []}
		lines.append("")
	return groups[key]

static func _next_to_player(province_id: String, state: Node) -> bool:
	return state.province_graph.get_neighbors(province_id).any(func(id: String) -> bool:
		return state.province_graph.get_province(id).owner == state.player_religion_id)

static func _prayer_text(event: Dictionary, state: Node) -> String:
	var heard: bool = event["kind"] == "prayer_heard"
	var glory := PrayerManager.new().glory(state.get_religion(event["from_id"]))
	if event["province_id"] == "":
		var grace: String = PrayerTexts.GRACE_NAMES[event["third_id"]]
		return "Modlitwa wysłuchana: %s. Prestiż +%d." % [grace, glory] if heard \
				else "Modlitwa o łaskę niewysłuchana (%s)." % grace
	var place := _province(event, state)
	var disaster: String = UIConstants.DISASTER_NAMES[event["third_id"]]
	if not heard:
		return "Modlitwa o ratunek niewysłuchana: %s (%s)." % [place, disaster]
	return "Modlitwa wysłuchana: koniec kataklizmu w prowincji %s (%s).%s Prestiż +%d." % [
		place, disaster, PrayerTexts.restored(event["amount"]), glory]

static func _drop_note(event: Dictionary) -> String:
	return " Presja −%d, napięcie między Wami rośnie." % event["amount"]

static func _trust_note(event: Dictionary) -> String:
	return "" if event["amount"] == 0 else " (zaufanie %+d)" % event["amount"]

static func _append(lines: Array[String], text: String) -> void:
	if text != "":
		lines.append(text)

# Gracz jest stroną from_id: stracił prowincję, rozpadł się, zerwał zależność.
static func _text_from_player(event: Dictionary, state: Node) -> String:
	var other := _religion(event["to_id"], state)
	var province := _province(event, state)
	match event["kind"]:
		"war_declared": return "Zaczynasz wojnę: %s." % other
		"war_ended": return "Koniec wojny: %s." % other
		"annexed": return "Tracisz prowincję w wojnie: %s (przejmuje: %s)." % [province, other]
		"occupied": return "Wróg okupuje Twoją prowincję: %s (%s).%s" % [province, other, _recapture_hint(state)]
		"recaptured": return "Tracisz okupowaną prowincję: %s (odbija: %s)." % [province, other]
		"converted":
			if event["third_id"] == CultureManager.CONVERSION_TAG:
				return "Tracisz prowincję, przyjęła obcą kulturę: %s (przejmuje: %s)." % [province, other]
			return "Tracisz prowincję przez nawrócenie: %s (przejmuje: %s)." % [province, other]
		"schism": return "%s w Twojej religii. Nowa religia: %s.%s" % [
			ActionNames.word(event["from_id"], "schism"), other, _seceded(event["to_id"], state)]
		"peace_offer": return "Proponujesz pokój: %s." % other
		"vassal_revolt": return "Zrywasz zależność wasalną, dawny patron: %s." % other
		"preachers_sent": return "Wysyłasz kaznodziejów: %s." % province
		"preachers_suppressed": return "Wypędzasz obcych kaznodziejów: %s (wysłał: %s)." % [province, other]
		# Dwa teksty tylko dla test_every_event_kind_has_a_text: własną reakcję widać od razu w panelu prowincji.
		"influence_suppressed": return "Tłumisz obce wpływy: %s (%s)." % [province, other]
		"influence_dialog": return "Łagodzisz obce wpływy dialogiem: %s (%s)." % [province, other]
		"scholar_returned", "scholar_fruitless": return _scholar_text(event, state.player_religion_id, other)
		"interdict": return "%s: %s%s." % [ActionNames.word(event["from_id"], "interdict_you_cast"), other, _trust_note(event)]
		# Zdarzenie nie zna autora potępienia, więc słowo jest jedno dla wszystkich religii.
		"condemnation_joined": return "Dołączasz do potępienia: %s." % other
		"alliance_made": return "Zawierasz sojusz: %s." % other
		"alliance_broken": return "Zrywasz sojusz: %s." % other
		"council_held": return "%s z Twoim udziałem: %s." % [ActionNames.word(event["from_id"], "joint"), other]
		"missionaries_sent": return "%s: %s." % [ActionNames.word(event["from_id"], "exchange_you_send"), other]
		# Dwa teksty tylko dla test_every_event_kind_has_a_text: wynik własnej wymiany widać od razu przy przycisku.
		"missionaries_wary": return "%s: %s. Zaufanie bez zmian." % [ActionNames.word(event["from_id"], "exchange_you_send"), other]
		"missionaries_refused": return "%s: %s. Odmowa, napięcie +%d." % [
			ActionNames.word(event["from_id"], "exchange_you_send"), other, event["amount"]]
		"vassalage_accepted": return "Uznajesz zwierzchnictwo, patron: %s." % other
		"vassalage_renounced": return "Wypowiadasz zwierzchnictwo, dawny patron: %s." % other
		"vassal_released": return "Zwalniasz wasala: %s." % other
		"support_given": return "Wspierasz w wojnie: %s (przeciwnik: %s)." % [other, _third(event, state)]
		"coalition_formed": return _coalition_text("Zwołujesz koalicję przeciw: %s" % other, event, state)
		"coalition_joined": return _coalition_text("Dołączasz do koalicji przeciw: %s" % other, event, state)
		"coalition_left": return "Występujesz z koalicji przeciw: %s." % other
		"coalition_dissolved": return "Rozpada się %s przeciw: %s." % [
			"Twoja koalicja" if event["third_id"] == event["from_id"] else "zwołana przez Ciebie koalicja", other]
		"support_called": return "Wzywasz na pomoc: %s (przeciwnik: %s)." % [other, _third(event, state)]
		"support_refused": return "Odmawiasz pomocy w wojnie: %s (przeciwnik: %s)." % [other, _third(event, state)]
		"support_ended": return "Zmęczenie kończy Twoje wsparcie w wojnie: %s (przeciwnik: %s)." % [other, _third(event, state)]
		"umma_call": return "Wezwanie Ummy wzmacnia Twoją armię (przeciwnik: %s)." % other
		"legate_sent": return "Wysyłasz legata: %s (zaufanie %+d)." % [other, event["amount"]]
		"sacred_fire": return "Święty Ogień usuwa z Twojej prowincji obcą presję: %s (%s)." % [province, other]
		"mecca_fair": return "Targ w Mekce, korzysta: %s." % other
		"war_prestige": return "Prestiż za wynik wojny: %+d (przeciwnik: %s)." % [event["amount"], other]
		# Tekst tylko dla test_every_event_kind_has_a_text: skutek własnej pomocy widać od razu w panelu prowincji.
		"aid_sent": return "Wysyłasz pomoc: %s (%s)." % [province, other]
		"temple_built", "temple_lost": return _temple_text(event, state)
		"prayer_heard", "prayer_unheard": return _prayer_text(event, state)
	return _unknown_kind(event)

static func _text_to_player(event: Dictionary, state: Node) -> String:
	var other := _religion(event["from_id"], state)
	var province := _province(event, state)
	match event["kind"]:
		"war_declared": return "Nowa wojna przeciw Tobie: %s." % other
		"war_ended": return "Koniec wojny: %s." % other
		"annexed": return "Zdobywasz prowincję w wojnie: %s (tracący: %s)." % [province, other]
		# Te dwa teksty nie pojawiają się w grze: gracz uderza tylko w swojej turze, a te zdarzenia znikają przed
		# rozliczeniem. Są dla test_every_event_kind_has_a_text, który wymaga tekstu dla obu stron.
		"occupied": return "Okupujesz prowincję: %s (właściciel: %s)." % [province, other]
		"recaptured": return "Odbijasz prowincję: %s (okupował: %s)." % [province, other]
		"converted":
			if event["third_id"] == CultureManager.CONVERSION_TAG:
				return "Prowincja sama przyjmuje Twoją wiarę: %s (tracący: %s)." % [province, other]
			return "Zdobywasz prowincję przez nawrócenie: %s (tracący: %s)." % [province, other]
		"schism": return "Odłączasz się od: %s." % other
		"peace_offer": return "Propozycja pokoju: %s." % other
		"vassal_revolt": return "Bunt wasala, koniec zależności od Ciebie: %s." % other
		"preachers_sent": return "Obcy kaznodzieje na Twojej ziemi: %s (wysyła: %s)." % [province, other]
		"preachers_suppressed": return "Twoi kaznodzieje wypędzeni: %s (właściciel: %s).%s" % [province, other, _drop_note(event)]
		"influence_suppressed": return "Właściciel tłumi Twoje wpływy: %s (%s).%s" % [province, other, _drop_note(event)]
		"influence_dialog": return "Właściciel osłabia Twoje wpływy dialogiem: %s (%s). Presja −%d." % [
			province, other, event["amount"]]
		"scholar_returned", "scholar_fruitless": return _scholar_text(event, state.player_religion_id, other)
		"interdict": return "%s przeciw Tobie, autor: %s%s. Szczegóły w oknie Świat." % [
			ActionNames.word(event["from_id"], "interdict"), other, _trust_note(event)]
		"condemnation_joined": return "Do potępienia Twojej religii dołącza: %s." % other
		"alliance_made": return "Zawierasz sojusz: %s." % other
		"alliance_broken": return "Sojusz z Tobą zrywa: %s." % other
		"council_held": return "%s z Twoim udziałem: %s." % [ActionNames.word(event["from_id"], "joint"), other]
		"missionaries_sent": return "%s: %s." % [ActionNames.word(event["from_id"], "exchange_arrive"), other]
		"missionaries_wary": return "%s: %s. Twoi wierni są podejrzliwi, zaufanie bez zmian." % [
			ActionNames.word(event["from_id"], "exchange_arrive"), other]
		"missionaries_refused": return "%s: %s. Twoi wierni ich odsyłają, napięcie +%d." % [
			ActionNames.word(event["from_id"], "exchange_arrive"), other, event["amount"]]
		"vassalage_accepted": return "Twój nowy wasal: %s." % other
		"vassalage_renounced": return "Wasal wypowiada Ci zwierzchnictwo: %s." % other
		"vassal_released": return "Patron zwalnia Cię z zależności: %s." % other
		"support_given": return "W wojnie wspiera Cię: %s (przeciwnik: %s)." % [other, _third(event, state)]
		"coalition_formed": return _coalition_text("Powstaje koalicja przeciw Tobie, zwołuje: %s" % other, event, state)
		# Nie pojawia się w grze: później dołącza tylko gracz, a do koalicji przeciw sobie nie może.
		"coalition_joined": return "Do koalicji przeciw Tobie dołącza: %s." % other
		"coalition_left": return "Z koalicji przeciw Tobie występuje: %s." % other
		"coalition_dissolved": return "Rozpada się koalicja przeciw Tobie."
		"support_called": return "Wezwanie na pomoc w wojnie: %s (przeciwnik: %s)." % [other, _third(event, state)]
		"support_refused": return "Odmawia Ci pomocy w wojnie: %s (przeciwnik: %s)." % [other, _third(event, state)]
		"support_ended": return "Zmęczenie kończy wsparcie dla Ciebie: %s (przeciwnik: %s)." % [other, _third(event, state)]
		# NPC działa na początku rozliczenia, więc w podsumowaniu pierwsza tura premii i ochrony już minęła.
		"umma_call": return "Wezwanie Ummy: armia przeciwnika jest silniejsza o %d%% jeszcze przez %s (%s)." % [
			roundi(OwnActionManager.UMMA_ARMY_BONUS * 100), UIConstants.turns_text(OwnActionManager.UMMA_TURNS - 1), other]
		# NPC modli się na początku rozliczenia, więc pierwsza tura łaski już minęła (jak przy Wezwaniu Ummy).
		"grace_granted": return "Cud: armia przeciwnika jest silniejsza o %d%% jeszcze przez %s (%s)." % [
			roundi(PrayerManager.new().strength_bonus(state.get_religion(event["from_id"])) * 100),
			UIConstants.turns_text(PrayerManager.STRENGTH_TURNS - 1), other]
		"legate_sent": return "Przybywa do Ciebie legat papieski: %s (zaufanie %+d)." % [other, event["amount"]]
		"sacred_fire": return "Święty Ogień usuwa Twoją presję i jeszcze przez %s nie dopuszcza nowej: %s (%s)." % [
			UIConstants.turns_text(OwnActionManager.FIRE_TURNS - 1), province, other]
		"mecca_fair": return "Targ w Mekce: współpraca gospodarcza rośnie o %d (%s)." % [event["amount"], other]
		"aid_sent": return "Pomoc po kataklizmie: %s, przybywa wiernych: %d (przysyła: %s).%s" % [
			province, event["amount"], other, " Z nimi rośnie presja tej religii." if event["third_id"] == AidManager.PRESSURE_TAG else ""]
		"war_prestige": return ""	# prestiż przeciwnika; własna zmiana ma osobne zdarzenie
		"battle_losses", "support_losses": return ""	# gracz czyta tylko o swoich stratach
		"temple_built", "temple_lost": return ""	# świątynie nie mają drugiej strony
	return _unknown_kind(event)

# Gracz jest trzecią stroną (third_id): przeciwnikiem wspieranego albo członkiem koalicji.
static func _text_with_player(event: Dictionary, state: Node) -> String:
	var helper := _religion(event["from_id"], state)
	var side := _religion(event["to_id"], state)
	match event["kind"]:
		"support_losses": return ""	# straty cudzego pomagającego
		"support_given": return "W wojnie przeciw Tobie pomaga: %s (wspiera: %s)." % [helper, side]
		"coalition_formed": return _coalition_text("Należysz do nowej koalicji przeciw: %s" % side, event, state)
		"coalition_left": return "Z Twojej koalicji przeciw: %s występuje: %s." % [side, helper]
		"coalition_dissolved": return "Rozpada się Twoja koalicja przeciw: %s." % side
		"support_refused": return "Odmawia pomocy przeciw Tobie: %s (wezwanie od: %s)." % [helper, side]
		"support_ended": return "W wojnie przeciw Tobie przestaje pomagać: %s (dotąd po stronie: %s)." % [helper, side]
	return _unknown_kind(event)

# Po klęsce i po rozstrzygnięciu gry na mapie nie da się już nic odbić. Tekst jest warunkowy, bo powstaje przed decyzją
# w okienku pokoju (po aneksji nie ma czego odbijać), a przy umacnianiu odbić da się dopiero później.
static func _recapture_hint(state: Node) -> String:
	var closed: bool = state.is_game_over() or state.get_player_religion().defeated_at_turn != -1
	return "" if closed else " Dopóki trwa okupacja, możesz ją odbijać z mapy."

static func _temple_text(event: Dictionary, state: Node) -> String:
	var names := UIConstants.temple_names(event["from_id"])
	if event["third_id"] == DisasterManager.EARTHQUAKE:
		return "%s %s przez trzęsienie ziemi: %s." % [
			UIConstants.capitalized(names["name"]), names["ruined"], _province(event, state)]
	return "%s %s: %s." % [UIConstants.capitalized(names["name"]),
		names["done" if event["kind"] == "temple_built" else "lost"], _province(event, state)]

# Uczeni są zawsze gracza.
static func _scholar_text(event: Dictionary, player_id: String, target: String) -> String:
	var scholars := ActionNames.word(player_id, "scholars")
	if event["kind"] == "scholar_returned":
		return "%s wrócili z ideą: %s. Decyzja czeka w oknie Wiara." % [scholars, target]
	return "%s wrócili bez idei: %s." % [scholars, target]

static func _world_text(event: Dictionary, state: Node) -> String:
	var from_name := _religion(event["from_id"], state)
	var to_name := _religion(event["to_id"], state)
	match event["kind"]:
		"war_declared": return "Nowa wojna: %s → %s." % [from_name, to_name]
		"annexed": return "Aneksja, %s: %s → %s." % [_province(event, state), from_name, to_name]
		"converted": return "Nawrócenie, %s: %s → %s." % [_province(event, state), from_name, to_name]
		"alliance_made": return "Nowy sojusz: %s, %s." % [from_name, to_name]
		"alliance_broken": return "Zerwany sojusz, zrywa: %s, dawny sojusznik: %s." % [from_name, to_name]
		"council_held": return "%s: %s, %s." % [ActionNames.word(event["from_id"], "joint"), from_name, to_name]
		"vassalage_accepted": return "Nowy wasal: %s, patron: %s." % [from_name, to_name]
		"vassalage_renounced": return "Wypowiedziane zwierzchnictwo, dawny wasal: %s, dawny patron: %s." % [from_name, to_name]
		"vassal_released": return "Zwolniony wasal: %s, dawny patron: %s." % [to_name, from_name]
		"vassal_revolt": return "Bunt wasala: %s, dawny patron: %s." % [from_name, to_name]
		"coalition_formed": return _coalition_text("Nowa koalicja przeciw: %s" % to_name, event, state)
		"coalition_left": return "Z koalicji występuje: %s, cel koalicji: %s." % [from_name, to_name]
		"coalition_dissolved": return "Rozpada się koalicja przeciw: %s." % to_name
		"support_given": return "Wsparcie w wojnie, pomaga: %s, wspierana strona: %s, przeciwnik: %s." % [from_name, to_name, _third(event, state)]
		"support_refused": return "Odmowa pomocy w wojnie: %s, wezwanie od: %s, przeciwnik: %s." % [from_name, to_name, _third(event, state)]
		"support_ended": return "Koniec wsparcia ze zmęczenia: %s, wspierana strona: %s, przeciwnik: %s." % [from_name, to_name, _third(event, state)]
		"schism": return "%s, %s. Nowa religia: %s.%s" % [
			ActionNames.word(event["from_id"], "schism"), from_name, to_name, _seceded(event["to_id"], state)]
	return _unknown_kind(event)

# Skład bierze z trwającej koalicji; w tej samej turze mogła się już rozpaść.
static func _coalition_text(text: String, event: Dictionary, state: Node) -> String:
	var coalition := CoalitionManager.new().find_against(state, event["to_id"])
	if coalition == null:
		return text + "."
	return "%s. Członkowie: %s." % [text, ", ".join(coalition.members.map(
		func(id: String) -> String: return _religion(id, state)))]

static func _unknown_kind(event: Dictionary) -> String:
	push_error("TurnSummary: nieznany rodzaj zdarzenia '%s'" % event["kind"])
	return ""

# Prowincje przejęte w schizmie nie mają osobnych zdarzeń.
static func _seceded(child_id: String, state: Node) -> String:
	var ids: Array = state.province_graph.provinces_with_owner(child_id).map(
		func(p: Province) -> String: return p.id)
	return "" if ids.is_empty() else " Jej prowincje: %s." % UIConstants.province_names(ids, state)

# "" = zdarzenie bez drugiej strony (świątynie).
static func _religion(id: String, state: Node) -> String:
	return "" if id == "" else state.get_religion(id).display_name

static func _third(event: Dictionary, state: Node) -> String:
	return "" if event["third_id"] == "" else _religion(event["third_id"], state)

static func _province(event: Dictionary, state: Node) -> String:
	return "" if event["province_id"] == "" else UIConstants.province_names([event["province_id"]], state)
