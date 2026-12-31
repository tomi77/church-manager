class_name DiplomacyTexts
extends RefCounted

# Teksty bramek z DiplomacyManager; wspólne dla okna Świat i panelu prowincji.
# Pierwszą religią jest gracz (wyjątek: `suzerainty`, gdzie kolejność to klient, patron). "" = akcja dostępna, a NPC się zgodzi.

const UNAVAILABLE: String = "Niedostępne."
const COMMON: Dictionary = {
	"target_defeated": UIConstants.TARGET_DEFEATED_TEXT,
	"at_war": "Toczycie ze sobą wojnę.",
	"opposed": "Jedno z Was wspiera wroga drugiego w wojnie albo należy do koalicji przeciw niemu.",
}

# Powody z CoalitionManager.reason; uzupełniają „Powód: …”.
const COALITION_REASONS: Dictionary = {
	"offensive_war": "prowadzi wojnę, którą sam wypowiedział",
	"annexation": "niedawno zabrał ziemię w wojnie, którą sam wypowiedział",
	"condemned": "jest potępiony",
}

# Powody zmiany zaufania (RelationState.last_trust_reason): klucz nazwy z ActionNames; "" = nazwa wspólna.
const TRUST_REASONS: Dictionary = {
	"interdict": "interdict",
	"council": "joint",
	"missionaries": "exchange",
	"legate": "",
	"aid": "",
}

static func trust_reason(reason: String, actor_id: String) -> String:
	if reason == "aid":
		return "pomoc przy kataklizmie"
	var key: String = TRUST_REASONS[reason]
	return "legat papieski" if key == "" else ActionNames.lower(actor_id, key)

static func alliance(state: Node, player_id: String, target_id: String) -> String:
	var dm := DiplomacyManager.new()
	var reason := dm.alliance_block_reason(state, player_id, target_id)
	var rel := dm.get_or_create_relation(state, player_id, target_id)
	match reason:
		"tension":
			return _npc_tension(rel)
		"exclusivity":
			return "Twój Ekskluzywizm jest za wysoki dla religii o takim Synkretyzmie."
		"closeness":
			var enemy: Religion = state.get_religion(dm.common_enemy(state, player_id, target_id))
			return "Nie zgodzi się: potrzeba zaufania od %d (jest %s), gospodarki od %d (jest %s) albo zaufania od %d przy wspólnym wrogu (%s)." % [
				int(DiplomacyManager.ALLIANCE_TRUST_THRESHOLD), UIConstants.format_number(rel.theological_trust),
				int(DiplomacyManager.ALLIANCE_ECONOMIC_THRESHOLD), UIConstants.format_number(rel.economic_cooperation),
				int(DiplomacyManager.ALLIANCE_COMMON_ENEMY_TRUST), "brak" if enemy == null else enemy.display_name]
		"prestige":
			return _prestige(dm.action_cost(state, DiplomacyManager.ALLIANCE_PRESTIGE_COST, player_id, target_id))
	return _common(reason)

static func council(state: Node, player_id: String, target_id: String) -> String:
	var dm := DiplomacyManager.new()
	var reason := dm.council_block_reason(state, player_id, target_id)
	var rel := dm.get_or_create_relation(state, player_id, target_id)
	match reason:
		"syncretism":
			return "Twój Synkretyzm jest za niski (%s, potrzeba %d)." % [
				UIConstants.format_number(state.get_religion(player_id).get_axis("C")), int(DiplomacyManager.COUNCIL_SYNKRETYZM_THRESHOLD)]
		"trust":
			return _trust(rel, DiplomacyManager.COUNCIL_TRUST_THRESHOLD)
		"repeat":
			return "%s z tą religią znowu od tury %d." % [
				ActionNames.word(player_id, "joint"), rel.council_turn + DiplomacyManager.COUNCIL_REPEAT_TURNS]
		"npc_tension":
			return _npc_tension(rel)
		"axis_gap":
			return "Na żadnej osi nie różnicie się o co najmniej %d." % int(2.0 * DiplomacyManager.COUNCIL_MIN_AXIS_DELTA)
		"npc_axis":
			return "Nie zgodzi się: jej frakcje są przeciw na każdej osi, na której różnicie się o co najmniej %d." % int(2.0 * DiplomacyManager.COUNCIL_MIN_AXIS_DELTA)
		"prestige":
			return _prestige(dm.action_cost(state, DiplomacyManager.COUNCIL_PRESTIGE_COST, player_id, target_id))
	return _common(reason)

# Powód niedostępności jednej osi; reszta warunków jest w council().
static func council_axis(state: Node, player_id: String, target_id: String, axis: String) -> String:
	match DiplomacyManager.new().council_axis_block_reason(state, player_id, target_id, axis):
		"":
			return ""
		"axis_gap":
			return "różnica poniżej %d" % int(2.0 * DiplomacyManager.COUNCIL_MIN_AXIS_DELTA)
		"npc_axis":
			return "jej frakcje są przeciw"
	return UNAVAILABLE

# Oś i przesunięcie obu stron. Pierwszy biegun wysoki, bo liczba rośnie w jego stronę.
static func council_forecast(state: Node, player_id: String, other_id: String, axis: String) -> String:
	var shift := DiplomacyManager.new().council_shift(state, player_id, other_id, axis)
	var own: float = state.get_religion(player_id).get_axis(axis)
	var other: float = state.get_religion(other_id).get_axis(axis)
	return "%s: Ty %s → %s, druga strona %s → %s" % ([axis_poles(axis)]
		+ [own, own + shift, other, other - shift].map(UIConstants.format_number))

static func axis_poles(axis: String) -> String:
	return "%s / %s" % [UIConstants.AXIS_POLE_NAMES[axis][1], UIConstants.AXIS_POLE_NAMES[axis][-1]]

static func missionaries(state: Node, player_id: String, target_id: String) -> String:
	var dm := DiplomacyManager.new()
	var reason := dm.missionaries_block_reason(state, player_id, target_id)
	match reason:
		"pair_active":
			var active := dm.get_or_create_relation(state, player_id, target_id)
			var wary := active.envoy_outcome == "wary" and active.envoy_sender_id == player_id
			return ("Przyjęli podejrzliwie, zaufanie bez zmian. " if wary else "") + ActionNames.word(player_id, "exchange_running")
		"limit":
			return "Twoje trwające wymiany: %d. Więcej naraz nie rozpoczniesz." % DiplomacyManager.MISSIONARIES_MAX_EXCHANGES
		"exclusivity":
			return "Twój Ekskluzywizm blokuje (Synkretyzm <%d)." % int(DiplomacyManager.MISSIONARIES_EXCLUSIVITY_BLOCK)
		"tension":
			return "Napięcie za wysokie (>%d)." % int(DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE)
		"refused":
			return "Odmówili, a napięcie wzrosło o %d. Kolejna próba od tury %d." % [int(DiplomacyManager.MISSIONARIES_REFUSAL_TENSION),
				dm.get_or_create_relation(state, player_id, target_id).envoy_refused_turns[player_id]
					+ DiplomacyManager.MISSIONARIES_RETRY_TURNS]
		"prestige":
			return _prestige(dm.missionaries_cost(state, player_id, target_id))
	return _common(reason)

# Co może się stać po wysłaniu posłów; procenty zawsze sumują się do 100. Dopóki przyjęcie nie jest pewne,
# zaokrąglenie nie może tego udawać: nieufność i odmowa mają wtedy co najmniej po 1%.
static func missionaries_effect(state: Node, player_id: String, target_id: String) -> String:
	var dm := DiplomacyManager.new()
	var odds := dm.missionaries_odds(dm.get_or_create_relation(state, player_id, target_id).theological_trust)
	if odds["trusted"] >= 1.0:
		return "Zaufanie rośnie od razu, a za %s mogą przyjść idee." % UIConstants.turns_text(DiplomacyManager.MISSIONARIES_TURNS)
	var trusted := mini(roundi(odds["trusted"] * 100.0), 98)
	var refused := maxi(roundi(odds["refused"] * 100.0), 1)
	return "Zaufają: %d%%. Przyjmą podejrzliwie, bez zmiany zaufania: %d%%. Odmówią: %d%% (napięcie +%d)." % [
		trusted, 100 - trusted - refused, refused, int(DiplomacyManager.MISSIONARIES_REFUSAL_TENSION)]

# Gracz jest jedną ze stron; druga to NPC.
static func suzerainty(state: Node, client_id: String, patron_id: String) -> String:
	var dm := DiplomacyManager.new()
	var reason := dm.suzerainty_block_reason(state, client_id, patron_id)
	var rel := dm.get_or_create_relation(state, client_id, patron_id)
	var graph: ProvinceGraph = state.province_graph
	match reason:
		"has_patron":
			return "Klient ma już patrona."
		"loop":
			return "Patron nie może podlegać własnemu wasalowi."
		"patron_is_vassal":
			return "Religia, która sama ma patrona, nie może przyjmować wasali."
		"parted":
			return "Po rozstaniu możecie wrócić do patronatu od tury %d." % (
				rel.vassalage_ended_turn + DiplomacyManager.VASSALAGE_REPEAT_TURNS)
		"dogmatism":
			return "Dogmatyzm klienta jest za wysoki (≥%d)." % int(DiplomacyManager.SUZERAINTY_DOGMATYZM_BLOCK)
		"trust":
			return _trust(rel, DiplomacyManager.SUZERAINTY_TRUST_THRESHOLD)
		"npc_advantage":
			return "Nie zgodzi się: masz za mało prowincji (%d, potrzeba %d: %d razy więcej niż ona)." % [
				graph.provinces_with_owner(patron_id).size(),
				DiplomacyManager.VASSAL_PROVINCE_RATIO * graph.provinces_with_owner(client_id).size(),
				DiplomacyManager.VASSAL_PROVINCE_RATIO]
		"npc_threat":
			return "Nie zgodzi się: nikt inny jej nie zagraża (wojna albo napięcie od %d)." % int(DiplomacyManager.VASSAL_THREAT_TENSION)
		"npc_tension":
			return _npc_tension(rel)
	return _common(reason)

static func vassal_council(state: Node, player_id: String, client_id: String) -> String:
	var dm := DiplomacyManager.new()
	var reason := dm.vassal_council_block_reason(state, player_id, client_id)
	match reason:
		"hierarchy":
			return "Wymaga Hierarchii >%d." % int(DiplomacyManager.VASSAL_COUNCIL_HIERARCHIA_THRESHOLD)
		"cooldown":
			return "%s: znowu od tury %d." % [ActionNames.word(player_id, "vassal"),
				dm.get_or_create_relation(state, player_id, client_id).vassal_council_cooldown_until + 1]
		"prestige":
			return _prestige(DiplomacyManager.VASSAL_COUNCIL_PRESTIGE_COST)
	return _common(reason)

static func interdict(state: Node, player_id: String, target_id: String) -> String:
	var reason := DiplomacyManager.new().interdict_block_reason(state, player_id, target_id)
	match reason:
		"immune":
			return "Religia odporna na %s do tury %d." % [
				ActionNames.word(player_id, "interdict_acc"), state.get_religion(target_id).interdict_immunity_until - 1]
		"repeat":
			return "Tę religię możesz potępić ponownie od tury %d." % (
				int(state.get_religion(player_id).last_interdicts[target_id]) + DiplomacyManager.INTERDICT_REPEAT_TURNS)
		"prestige":
			return _prestige(DiplomacyManager.INTERDICT_PRESTIGE_COST)
	return _common(reason)

# Zwołującym jest gracz.
static func coalition(state: Node, player_id: String, target_id: String) -> String:
	var reason := CoalitionManager.new().block_reason(state, player_id, target_id)
	match reason:
		"bond":
			return "Łączy Was sojusz albo zależność wasalna."
		"partner":
			return "Jesteście w tej samej koalicji."
		"exists":
			return "Działa już koalicja przeciw tej religii."
		"tension":
			return "Za małe napięcie (%s, potrzeba co najmniej %d)." % [UIConstants.format_number(
				DiplomacyManager.new().get_or_create_relation(state, player_id, target_id).military_tension),
				int(CoalitionManager.MIN_TENSION)]
		"no_reason":
			return "Brak powodu: nie prowadzi wojny, którą sama wypowiedziała, nie zabrała ziemi w takiej wojnie od %d tur i nie jest potępiona." % CoalitionManager.ANNEXATION_MEMORY_TURNS
		"nobody":
			return "Nikt się nie zgodzi. Każda inna religia już przegrała, jest zmęczona wojną, ma z celem napięcie poniżej %d, łączy ją z nim sojusz, wasalstwo albo koalicja, walczy z Tobą albo jedno z Was działa przeciw drugiemu (wsparcie wroga, koalicja)." % int(CoalitionManager.MIN_TENSION)
		"tired":
			return "Twoje zmęczenie wojną to %d. Od %d możesz zwołać koalicję tylko przeciw religii, z którą sam toczysz wojnę." % [
				int(state.get_religion(player_id).war_weariness), int(SupportManager.WEARINESS_LIMIT)]
		"prestige":
			return _prestige(CoalitionManager.PRESTIGE_COST)
	return _common(reason)

# Powód i zgody, gdy zwołać można; uzupełnia „Koalicja: …” i „Powód: …”.
static func coalition_call(state: Node, player_id: String, target_id: String) -> String:
	var cm := CoalitionManager.new()
	return "" if cm.block_reason(state, player_id, target_id) != "" else "cel %s. Zgodzą się: %s." % [
		COALITION_REASONS[cm.reason(state, target_id)], names(state, cm.willing(state, player_id, target_id))]

# Co dla gracza zmieni od razu koalicja o takich członkach, gdy z jej celem trwa już wojna. "" = nic.
static func coalition_starts_now(state: Node, target_id: String, members: Array[String]) -> String:
	var wm := WarManager.new()
	var sm := SupportManager.new()
	var player_id: String = state.player_religion_id
	var own_war := wm.find_war(player_id, target_id, state)
	var helpers: Array[String] = []
	var helped: Array[String] = []
	for id: String in members:
		if id == player_id:
			continue
		var name: String = state.get_religion(id).display_name
		# Sojusznik pomaga dotąd tylko bronić ziem zaatakowanego.
		if own_war != null and sm.is_fit(state, own_war, id):
			helpers.append(name + (" (już pomaga; teraz także w ataku)" if own_war.is_supported_by(id) else ""))
		var war := wm.find_war(id, target_id, state)
		if war != null and sm.is_fit(state, war, player_id):
			helped.append(name + (" (już pomagasz; teraz także w ataku)" if war.is_supported_by(player_id) else ""))
	var text := "" if helpers.is_empty() else "\nWalczysz już z celem, więc od razu pomogą Ci: %s." % ", ".join(helpers)
	return text if helped.is_empty() else text + "\nTrwa już wojna z celem, w której od razu pomożesz: %s." % ", ".join(helped)

# Ostrzeżenie o stratach, gdy dołączenie od razu włącza pomoc w trwającej wojnie członka z celem; "" = nie włącza.
# Przy kilku wojnach podaje największy udział.
static func coalition_losses(state: Node, target_id: String, members: Array[String]) -> String:
	var wm := WarManager.new()
	var sm := SupportManager.new()
	var player_id: String = state.player_religion_id
	var share := 0.0
	for id: String in members:
		var war := wm.find_war(id, target_id, state)
		if id != player_id and war != null and sm.is_fit(state, war, player_id):
			share = maxf(share, sm.share(war, player_id, state))
	if share == 0.0:
		return ""
	var loss := LandManager.SIDE_LOSS_RATE * share * 100.0
	return "Pomagając, stracisz w bitwach wiernych: do %s najludniejszej prowincji po przegranej i %s po wygranej, a Twoje prowincje przestaną rosnąć." % [
		UIConstants.exact_percent(loss), UIConstants.exact_percent(loss * LandManager.WINNER_LOSS_FACTOR)]

# Co gracz traci, wychodząc z koalicji.
static func coalition_leave(state: Node, player_id: String, target_id: String) -> String:
	var lines: Array[String] = ["Tracisz %d prestiżu, a koalicja nie pomoże Ci już w wojnach z tym celem." % CoalitionManager.LEAVE_PRESTIGE_LOSS]
	var own_war := WarManager.new().find_war(player_id, target_id, state)
	if own_war != null:
		var leaving := SupportManager.new().lost_helpers(own_war, player_id, "", target_id)
		if not leaving.is_empty():
			lines.append("W trwającej wojnie stracisz wsparcie: %s." % names(state, leaving))
		# Bez koalicji zostaje rola sojusznika, a ten pomaga tylko w walce o ziemie zaatakowanego.
		var staying := SupportManager.new().supporters(own_war, player_id).filter(
			func(id: String) -> bool: return id not in leaving)
		if not staying.is_empty():
			lines.append("Tylko w walce o Twoje ziemie pomogą Ci nadal: %s." % names(state, staying))
	var lost := SupportManager.new().lost_support(state, player_id, "", target_id)
	if not lost.is_empty():
		lines.append("Przestaniesz pomagać w wojnach: %s." % war_names(state, lost))
	var kept: Array[War] = state.active_wars.filter(func(war: War) -> bool:
		return war.attacker_id == target_id and war.ally_supporters.has(player_id))
	if not kept.is_empty():
		lines.append("Tylko w walce o ziemie zaatakowanego pomożesz nadal w wojnach: %s." % war_names(state, kept))
	if CoalitionManager.new().find_against(state, target_id).members.size() == CoalitionManager.MIN_MEMBERS:
		lines.append("Zostanie w niej jedna religia, więc koalicja się rozpadnie.")
	return "\n".join(lines)

# Co gracz traci, zrywając sojusz. Pomoc kończy się po obu stronach, chyba że wynika też z koalicji.
static func alliance_break(state: Node, player_id: String, ally_id: String) -> String:
	var lines: Array[String] = ["Tracisz %d prestiżu, a napięcie rośnie o %d." % [
		DiplomacyManager.BREAK_ALLIANCE_PRESTIGE_LOSS, int(DiplomacyManager.BREAK_ALLIANCE_TENSION_INCREASE)]]
	var lost := SupportManager.new().lost_support(state, player_id, ally_id, "")
	if not lost.is_empty():
		lines.append("Przestaniesz pomagać w wojnach: %s." % war_names(state, lost))
	var help := lost_help(state, player_id, ally_id, "")
	if help != "":
		lines.append("Stracisz wsparcie w swoich wojnach: %s." % help)
	return "\n".join(lines)

# Wojny gracza, w których straci pomoc razem z sojuszem z `ally_id` albo miejscem w koalicji przeciw `target_id`
# ("" = ta więź zostaje), i kto przestanie pomagać; "" = żadna.
static func lost_help(state: Node, player_id: String, ally_id: String, target_id: String) -> String:
	var parts: Array[String] = []
	for war: War in state.active_wars:
		if not war.has_side(player_id):
			continue
		var lost := SupportManager.new().lost_helpers(war, player_id, ally_id, target_id)
		if not lost.is_empty():
			parts.append("%s (%s)" % [war_names(state, [war]), names(state, lost)])
	return ", ".join(parts)

# Czy sojusznik pomoże graczowi w wojnie, którą ktoś mu wypowie.
static func ally_help(state: Node, player_id: String, ally_id: String) -> String:
	var ally: Religion = state.get_religion(ally_id)
	if ally.defeated_at_turn != -1:
		return "Pomoc w obronie: żadnej, bo ta religia już przegrała."
	if SupportManager.new().is_tired(ally):
		return "Pomoc w obronie: teraz odmówi, bo jej zmęczenie wojną to %d (pomaga poniżej %d)." % [
			int(ally.war_weariness), int(SupportManager.WEARINESS_LIMIT)]
	var friends: Array[String] = []
	for religion: Religion in state.all_religions():
		if religion.id not in [player_id, ally_id] and religion.defeated_at_turn == -1 \
				and not AIManager.accepts_support_call(state, ally, religion.id):
			friends.append(religion.id)
	if friends.is_empty():
		return "Pomoc w obronie: możesz na nią liczyć."
	return "Pomoc w obronie: możesz na nią liczyć, chyba że napadnie Cię ktoś, z kim łączy ją więź (%s)." % names(state, friends)

# Kto wesprze którą stronę, gdy gracz wypowie tę wojnę, i jak zmieni to szansę.
# Szansa różni się między powodami: premia wzmacnia tylko napastnika, a siła liczy się po zapłacie kosztu.
# `cbs` to powody, na które gracza stać; bez nich wynik to "". province_id: szansa ataku na tę prowincję,
# "" = w najlepszym ataku. Wojna jest tymczasowa, więc pytanie niczego nie zmienia.
static func war_forecast(state: Node, defender_id: String, cbs: Array[String], province_id: String = "") -> String:
	if cbs.is_empty():
		return ""
	var player_id: String = state.player_religion_id
	var sm := SupportManager.new()
	var war := sm.forecast(state, player_id, defender_id, cbs[0])
	var lines: Array[String] = [army_strength(state, defender_id)]
	var own := sm.supporters(war, player_id)
	var enemy := sm.supporters(war, defender_id)
	if not own.is_empty():
		lines.append("Wesprą Cię: %s." % names(state, own))
	lines.append("Obrońcę wesprą: %s." % names(state, enemy) if not enemy.is_empty() else "Obrońcy nikt nie wesprze.")
	if province_id == "" and WarManager.new().attackable_provinces(war, player_id, state).is_empty():
		return "\n".join(lines)	# nie ma czego atakować
	var supported := not own.is_empty() or not enemy.is_empty()
	var title := "Szansa najlepszego ataku dziś" if province_id == "" else "Szansa ataku dziś"
	if cbs.size() > 1:
		lines.append(title + (" (w nawiasie bez wsparcia):" if supported else ":"))
	for cb: String in cbs:
		war = sm.forecast(state, player_id, defender_id, cb)
		var chance := _attack_chance(state, war, province_id)
		sm.end_war(state, war)	# zdejmuje wsparcie z tymczasowej wojny, żeby policzyć szansę bez niego
		var alone := _attack_chance(state, war, province_id)
		if cbs.size() > 1:
			lines.append("%s: %d%%%s" % [UIConstants.casus_belli_label(cb), chance, " (%d%%)" % alone if supported else ""])
		else:
			lines.append("%s: %d%%%s." % [title, chance, ", bez wsparcia %d%%" % alone if supported else ""])
	return "\n".join(lines)

static func _attack_chance(state: Node, war: War, province_id: String) -> int:
	return roundi(100.0 * (AIManager.best_attack_chance(war, state) if province_id == ""
		else WarManager.new().win_chance(war, war.attacker_id, province_id, state)))

static func names(state: Node, ids: Array[String]) -> String:
	return ", ".join(ids.map(func(id: String) -> String: return state.get_religion(id).display_name))

# Siła armii obu stron bez konkretnej wojny (spec 23, etap 9c-1).
static func army_strength(state: Node, other_id: String) -> String:
	var wm := WarManager.new()
	return "Siła armii: Ty %d, oni %d" % [state.player_religion_id, other_id].map(func(id: String) -> int:
		return roundi(wm.army_breakdown(state.get_religion(id), state)["total"]))

# Składniki do dymku przy sile armii; w każdym wierszu sumują się do pokazanej siły.
static func army_breakdown(state: Node, other_id: String) -> String:
	return "%s\n%s\nBez pomocników, terenu i premii za powód wojny: te liczy szansa ataku." % [
		_army_parts("Ty", state, state.player_religion_id), _army_parts("Oni", state, other_id)]

# Zaokrąglamy sumy narastająco, żeby zaokrąglone składniki dawały zaokrągloną całość.
static func _army_parts(who: String, state: Node, religion_id: String) -> String:
	var parts := WarManager.new().army_breakdown(state.get_religion(religion_id), state)
	var sum := 0.0
	var shown: Array[int] = []
	for key: String in ["population", "prestige", "doctrine", "weariness", "bonus"]:
		var before := roundi(sum)
		sum += parts[key]
		shown.append((roundi(parts["total"]) if key == "bonus" else roundi(sum)) - before)
	return "%s: %d = z wiernych %d, z prestiżu %d, z doktryny %+d, ze zmęczenia %+d, z premii %+d" % (
		[who, roundi(parts["total"])] + shown)

# „” = w tej relacji nie było jeszcze jednorazowej zmiany zaufania albo na ekranie wyszłaby jako zero.
static func trust_change(state: Node, rel: RelationState) -> String:
	if rel.last_trust_turn < 0 or UIConstants.format_number(absf(rel.last_trust_change)) == "0":
		return ""
	var actor := "Ty" if rel.last_trust_actor_id == state.player_religion_id \
			else String(state.get_religion(rel.last_trust_actor_id).display_name)
	return "Ostatnia zmiana: %s%s (%s, autor: %s, tura %d)." % [
		"+" if rel.last_trust_change > 0.0 else "−", UIConstants.format_number(absf(rel.last_trust_change)),
		trust_reason(rel.last_trust_reason, rel.last_trust_actor_id), actor, rel.last_trust_turn]

# „napastnik – obrońca” dla każdej wojny.
static func war_names(state: Node, wars: Array[War]) -> String:
	return ", ".join(wars.map(func(war: War) -> String: return "%s – %s" % [
		state.get_religion(war.attacker_id).display_name, state.get_religion(war.defender_id).display_name]))

static func _common(reason: String) -> String:
	return "" if reason == "" else COMMON.get(reason, UNAVAILABLE)

static func _prestige(cost: int) -> String:
	return "Brak prestiżu (potrzeba %d)." % cost

static func _trust(rel: RelationState, threshold: float) -> String:
	return "Za małe zaufanie (%s, potrzeba ponad %d)." % [UIConstants.format_number(rel.theological_trust), int(threshold)]

static func _npc_tension(rel: RelationState) -> String:
	return "Nie zgodzi się: napięcie %s, a musi być poniżej %d." % [
		UIConstants.format_number(rel.military_tension), int(DiplomacyManager.CONSENT_TENSION_LIMIT)]

# Najbliższy próg miary relacji: {"at": próg, "text": co się przy nim zmienia}.
static func trust_mark(value: float, player_id: String) -> Dictionary:
	var council := DiplomacyManager.COUNCIL_TRUST_THRESHOLD
	if value <= council:
		return {"at": council, "text": "%s: ponad %d" % [ActionNames.word(player_id, "joint_brief"), int(council)]}
	return {"at": DiplomacyManager.ALLIANCE_TRUST_THRESHOLD, "text": "sojusz: od %d" % int(DiplomacyManager.ALLIANCE_TRUST_THRESHOLD)}

static func economy_mark() -> Dictionary:
	return {"at": DiplomacyManager.ALLIANCE_ECONOMIC_THRESHOLD, "text": "sojusz: od %d" % int(DiplomacyManager.ALLIANCE_ECONOMIC_THRESHOLD)}

static func tension_mark(value: float) -> Dictionary:
	if value > DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE:
		return {"at": DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE, "text": "rozmowy: do %d" % int(DiplomacyManager.BLOCK_TENSION_FOR_DIALOGUE)}
	return {"at": DiplomacyManager.CONSENT_TENSION_LIMIT, "text": "sojusz: poniżej %d" % int(DiplomacyManager.CONSENT_TENSION_LIMIT)}
