class_name TurnManager
extends RefCounted

const HOLY_SITE_PRESTIGE_PER_TURN := 3
const TENSION_PER_OPPOSED_POINT := 0.2
const TENSION_MAX_GROWTH := 4.0
const TENSION_REST := 20.0
const TENSION_DECAY := 1.0
const BELIEVER_EXODUS_PER_TURN := 5
const NPC_GRACE_TURNS := 20	# do tej tury włącznie NPC nie zaczynają wojen, kaznodziejów ani interdyktów, a przeciw graczowi także koalicji (spec 23)

# Zdarzenia z tury gracza, które pokazuje najbliższe podsumowanie; pozostałe gracz widział od razu (spec 23).
const PLAYER_TURN_KINDS: Array[String] = ["war_prestige", "alliance_made", "alliance_broken", "council_held",
	"vassalage_accepted", "vassalage_renounced", "vassal_released", "support_given", "support_refused",
	"coalition_formed", "coalition_joined", "coalition_left", "coalition_dissolved", "battle_losses", "support_losses", "temple_lost",
	"prayer_heard", "prayer_unheard", "interdict", "condemnation_joined"]

# Plan 18: AI override dla test isolation.
# Produkcja: _get_ai zwraca świeży AIManager (jak inne managery — per-step).
# Testy: set_ai_override pinuje konkretną instancję (np. z seeded RNG lub disabled chance).
var _ai_override: AIManager = null

func set_ai_override(ai: AIManager) -> void:
	_ai_override = ai

func _get_ai() -> AIManager:
	if _ai_override != null:
		return _ai_override
	return AIManager.new()

func process_turn(state: Node) -> void:
	# Spec 12 §5: pokonane religie (defeated_at_turn != -1) wciąż przechodzą cały pipeline
	# — zostają w świecie (mogą mieć prestiż, frakcje, zasoby). VictoryManager.update_counters
	# pomija je w drugim-najwyższym prestiżu i nie próbuje już ustawiać warunków wygranej.
	state.pending_peace_offers.clear()	# zignorowana propozycja = odrzucona (spec 23)
	state.pending_condemnations.clear()
	# Bez odpowiedzi zostają tylko propozycje, których warunki zniknęły, zanim gracz je zobaczył: to nie odmowa.
	state.pending_proposals.clear()
	state.pending_coalition_invites.clear()
	SupportManager.new().refuse_unanswered(state)
	_clear_turn_events(state)
	_expire_ideas(state)
	_npc_use_own_actions(state)
	_npc_pray(state)
	_npc_feast(state)
	_npc_send_aid(state)
	_apply_passive_pressure(state)
	_apply_province_prestige(state)
	_update_faction_tensions(state)
	_npc_respond_factions(state)
	_process_schisms(state)
	PreacherManager.new().process(state, _get_ai())
	_npc_dispatch_scholars(state)
	_npc_dispatch_preachers(state)
	_process_scholar_missions(state)
	_apply_believer_exodus(state)
	DisasterManager.new().process(state, _get_ai())
	var land := LandManager.new()
	land.grow(state)
	land.advance_temples(state)
	_npc_build_temples(state)
	_decay_war_weariness(state)
	_apply_peace_prestige(state)
	_process_active_wars(state)
	_npc_resolve_defeats(state)
	_npc_attack_wars(state)
	_npc_offer_peace(state)
	_npc_declare_wars(state)
	_npc_proclaim_interdicts(state)
	_npc_call_coalitions(state)
	_npc_diplomacy(state)
	_process_missionaries(state)
	_process_diplomacy(state)
	_process_resources(state)
	_process_vassal_revolts(state)
	state.advance_turn()
	# Spec 12 §6: po advance_turn — sprawdzenie zwycięstwa / przegranej / cap turowego
	var events_before: int = state.turn_events.size()
	var vm := VictoryManager.new()
	vm.check(state)
	# Skutki klęsk (rozpad koalicji) należą do zakończonej tury; z numerem nowej wróciłyby w następnym podsumowaniu.
	for event: Dictionary in state.turn_events.slice(events_before):
		event["turn"] = state.current_turn - 1

# Gracz działa i odpowiada na propozycje we własnej turze, przed rozliczeniem. Zdarzenia poprzedniego rozliczenia
# mają starszą turę.
func _clear_turn_events(state: Node) -> void:
	state.turn_events.assign(state.turn_events.filter(func(event: Dictionary) -> bool:
		return event["kind"] in PLAYER_TURN_KINDS and event["turn"] == state.current_turn))

# Jedna budowa na religię i turę; wybór i los w AIManager, zakazy w LandManager.temple_block_reason.
func _npc_build_temples(state: Node) -> void:
	var ai := _get_ai()
	var wm := WarManager.new()
	for religion: Religion in state.all_religions():
		if wm.player_decides(religion.id, state):
			continue
		var province_id := ai.choose_temple_province(state, religion)
		if province_id != "" and ai.should_build_temple():
			LandManager.new().build_temple(state, religion, province_id)

# Na początku rozliczenia, czyli w tej samej chwili co akcja gracza: premie na kilka tur trwają u obu tak samo długo.
func _npc_use_own_actions(state: Node) -> void:
	var ai := _get_ai()
	for religion: Religion in state.all_religions():
		if religion.id == state.player_religion_id or religion.defeated_at_turn != -1:
			continue
		var held_back := religion.action_id == OwnActionManager.DESERT_FATHER and _is_held_back(state, religion)
		var choice := {} if held_back else ai.choose_own_action(state, religion, _only_target(state))
		if choice.is_empty() or not ai.should_use_own_action():
			continue
		if choice["axis"] != "":
			DoctrineManager.new().perform(state, religion, DoctrineManager.ACTION_IMPERIAL_COUNCIL, choice["axis"], choice["direction"])
		else:
			OwnActionManager.new().use(state, religion, choice["target_id"])

# Na początku rozliczenia, obok własnych akcji: ratunek przed łaską, bo modlitwa jest jedna na turę.
func _npc_pray(state: Node) -> void:
	var ai := _get_ai()
	var prayers := PrayerManager.new()
	for religion: Religion in state.all_religions():
		if religion.id == state.player_religion_id or religion.defeated_at_turn != -1:
			continue
		var province_id := ai.choose_rescue_province(state, religion)
		if province_id != "":
			prayers.pray_rescue(state, religion, province_id, ai.rng)
			continue
		var grace := ai.choose_grace(state, religion)
		if grace == "" or not ai.should_pray_grace():
			continue
		var result := prayers.pray_grace(state, religion, grace, ai.rng)
		if result["heard"] and result["grace"] == PrayerManager.STRENGTH:
			_tell_the_player_about_strength(state, religion)

# Na początku rozliczenia, obok własnych akcji: święto trwa u NPC tyle rozliczeń co u gracza.
func _npc_feast(state: Node) -> void:
	var ai := _get_ai()
	for religion: Religion in state.all_religions():
		if religion.id == state.player_religion_id:
			continue
		var province_id := ai.choose_feast_province(state, religion)
		if province_id != "" and ai.should_feast():
			CultureManager.new().start_feast(state, religion.id, province_id)

# Najwyżej jedna pomoc religii na turę, także dla gracza.
func _npc_send_aid(state: Node) -> void:
	var ai := _get_ai()
	var aid := AidManager.new()
	var struck: Array = state.province_graph.all_provinces().filter(func(p: Province) -> bool: return p.disaster != "")
	for religion: Religion in state.all_religions():
		if religion.id == state.player_religion_id:
			continue
		for province: Province in struck:
			if ai.wants_to_aid(state, religion, province) and ai.should_send_aid():
				aid.send(state, religion, province.id)
				break

# Gracz słyszy o modlitwie NPC tylko wtedy, gdy ta wzmacnia jego przeciwnika: stronę wojny albo pomagającego.
func _tell_the_player_about_strength(state: Node, religion: Religion) -> void:
	var player: String = state.player_religion_id
	var sm := SupportManager.new()
	if state.get_religion(player).defeated_at_turn != -1 or not state.active_wars.any(
			func(war: War) -> bool:
				if war.state == "ENDED" or not war.has_side(player):
					return false
				var enemy_id := war.other_side(player)
				return enemy_id == religion.id or sm.supporters(war, enemy_id).has(religion.id)):
		return
	state.record_event("grace_granted", religion.id, player, "", 0, PrayerManager.STRENGTH)

func _apply_passive_pressure(state: Node) -> void:
	var graph: ProvinceGraph = state.province_graph
	var traits := TraitManager.new()
	var doctrine := DoctrineEffects.new()
	var culture := CultureManager.new()
	var pushes := {}	# religia → mnożnik presji, którą wywiera
	for religion: Religion in state.all_religions():
		pushes[religion.id] = traits.outgoing_pressure_factor(state, religion)
	for province: Province in graph.all_provinces():
		if province.is_protected(state.current_turn):
			continue
		var owner: Religion = state.get_religion(province.owner)
		var resistance := 1.0 if owner == null \
				else traits.incoming_pressure_factor(owner) * doctrine.incoming_pressure_factor(owner)
		var cultures := {}	# pogańscy sąsiedzi: ich przyrost liczy CultureManager, łącznie na religię
		for neighbor_id: String in graph.get_neighbors(province.id):
			var neighbor := graph.get_province(neighbor_id)
			if neighbor == null or neighbor.owner == province.owner:
				continue
			if culture.has_culture(state.get_religion(neighbor.owner)):
				cultures[neighbor.owner] = true
				continue
			var room := Province.PASSIVE_PRESSURE_CAP - province.get_pressure(neighbor.owner)
			if room > 0.0:
				var delta: float = pressure_delta(province.terrain) * pushes.get(neighbor.owner, 1.0) * resistance
				province.add_pressure(neighbor.owner, minf(room, delta))
		for religion_id: String in cultures:
			province.add_pressure(religion_id, culture.gain_per_turn(state, religion_id, province))

# Uproszczenie PoC: delta na podstawie terenu prowincji odbierającej presję.
# Plan mechaniki.md rozszerzy o populację sąsiada jako mnożnik.
static func pressure_delta(terrain: String) -> float:
	match terrain:
		"mountains": return 1.0
		"desert": return 1.0
		_: return 2.0

# Święte miejsca, cecha Umma i Transcendencja.
func _apply_province_prestige(state: Node) -> void:
	for province: Province in state.province_graph.all_provinces():
		if not province.is_holy_site or province.owner == "":
			continue
		var owner: Religion = state.get_religion(province.owner)
		if owner != null:
			owner.add_prestige(HOLY_SITE_PRESTIGE_PER_TURN)
	var traits := TraitManager.new()
	for religion: Religion in state.all_religions():
		religion.add_prestige(traits.prestige_per_turn(state, religion))
		if religion.defeated_at_turn == -1:
			religion.add_prestige(DoctrineEffects.new().prestige_per_turn(religion))

func _update_faction_tensions(state: Node) -> void:
	for religion: Religion in state.all_religions():
		for faction: Faction in religion.factions:
			faction.tension = next_tension(religion, faction)

# Napięcie po kroku tury, bez zmiany stanu (używa go też prognoza schizmy).
static func next_tension(religion: Religion, faction: Faction) -> float:
	return tension_step(religion, faction.tension, religion.opposed_shift(faction))

# Czy przesunięcie doktryny przeciw frakcji (Religion.opposed_shift) podnosi napięcie; wspólne z kartą frakcji.
static func raises_tension(shift: float) -> bool:
	return shift > 0.0

# `axes` to osie po zapowiadanej zmianie doktryny; puste = obecne.
static func tension_step(religion: Religion, tension: float, shift: float, axes: Dictionary = {}) -> float:
	if raises_tension(shift):
		var growth := minf(TENSION_MAX_GROWTH, shift * TENSION_PER_OPPOSED_POINT)
		return clampf(tension + growth * TraitManager.new().tension_growth_factor(religion) \
				* DoctrineEffects.new().tension_growth_factor(religion, axes), 0.0, 100.0)
	return move_toward(tension, TENSION_REST, TENSION_DECAY)

# NPC łagodzi koncesją najbardziej napiętą frakcję powyżej progu (przed schizmami).
func _npc_respond_factions(state: Node) -> void:
	var sm := SchismManager.new()
	for religion: Religion in state.all_religions():
		if religion.id == state.player_religion_id or religion.defeated_at_turn != -1:
			continue
		var worst := _npc_response_index(religion.factions.map(func(f: Faction) -> float: return f.tension))
		if worst != -1:
			sm.respond(state, religion, religion.factions[worst], "concession")

# Frakcja, której NPC ustąpi: najbardziej napięta powyżej progu; -1 = żadna.
static func _npc_response_index(tensions: Array) -> int:
	var worst := -1
	for i in tensions.size():
		if tensions[i] > SchismManager.NPC_RESPONSE_TENSION and (worst == -1 or tensions[i] > tensions[worst]):
			worst = i
	return worst

# Napięcia frakcji religii w chwili odpływu wiernych w najbliższym rozliczeniu: po kroku tury, koncesji NPC
# i ewentualnej schizmie.
static func forecast_tensions(state: Node, religion: Religion) -> Array:
	var tensions: Array = religion.factions.map(func(f: Faction) -> float: return next_tension(religion, f))
	if religion.id != state.player_religion_id and religion.defeated_at_turn == -1 \
			and religion.prestige >= SchismManager.KONCESJA_PRESTIGE_COST \
			and religion.last_faction_response_turn != state.current_turn:
		var worst := _npc_response_index(tensions)
		if worst != -1:
			tensions[worst] = maxf(0.0, tensions[worst] - SchismManager.TENSION_REDUCE_KONCESJA)
	var splitting := SchismManager.new().faction_about_to_split(state, religion)
	if splitting != null:
		var index := religion.factions.find(splitting)
		if tensions[index] >= SchismManager.PHASE3_THRESHOLD:
			tensions.remove_at(index)
	return tensions

func _process_schisms(state: Node) -> void:
	SchismManager.new().process_schisms(state)

func _npc_dispatch_scholars(state: Node) -> void:
	# Plan 18 §6.1: per-turn NPC scholar dispatch.
	var ai := _get_ai()
	var dm := DoctrineManager.new()
	for religion: Religion in state.all_religions():
		if religion.id == state.player_religion_id:
			continue
		if not ai.should_dispatch_scholar(religion):
			continue
		var target_id: String = ai.choose_scholar_target(state, religion)
		if target_id != "":
			# Odmowa bramki nic nie kosztuje; w tej turze NPC nie szuka innego celu.
			dm.dispatch_scholar(state, religion.id, target_id)

func _npc_dispatch_preachers(state: Node) -> void:
	var ai := _get_ai()
	var pm := PreacherManager.new()
	for religion: Religion in state.all_religions():
		if religion.id == state.player_religion_id or religion.defeated_at_turn != -1:
			continue
		if _is_held_back(state, religion) or not ai.should_preach(religion):
			continue
		var target_id := ai.choose_preach_target(state, religion, _only_target(state))
		if target_id != "":
			pm.dispatch(state, religion.id, target_id)

func _npc_attack_wars(state: Node) -> void:
	# Spec 23 etap 7a: w każdej wojnie uderza raz na turę każda strona NPC. Najpierw napastnik,
	# więc obrońca może odbić świeżo zajętą prowincję w tym samym rozliczeniu.
	var ai := _get_ai()
	var wm := WarManager.new()
	for war: War in state.active_wars.duplicate():
		if war.state != "BATTLING":
			continue
		for side_id: String in [war.attacker_id, war.defender_id]:
			var striker: Religion = state.get_religion(side_id)
			if side_id == state.player_religion_id or not ai.should_attack_in_war(striker, war):
				continue
			var target_id: String = ai.choose_attack_target(war, side_id, state)
			if target_id != "":
				wm.attack_province(war, side_id, target_id, state, ai.rng)

func _npc_offer_peace(state: Node) -> void:
	# Plan 20 §5.1 + spec 23: propozycja wymaga zgody drugiej strony. Najpierw proponuje okupant, bo biały pokój
	# drugiej strony odebrałby mu aneksję; gdy nikt nie okupuje, najpierw napastnik.
	# active_wars.duplicate() — zawarty pokój usuwa wojnę z tablicy.
	var ai := _get_ai()
	var wm := WarManager.new()
	for war: War in state.active_wars.duplicate():
		var sides: Array[String] = [war.attacker_id, war.defender_id]
		if wm.occupier_id(war, state) == war.defender_id:
			sides.reverse()
		for side_id: String in sides:
			if wm.player_decides(side_id, state) or not ai.should_offer_peace(war, side_id, state):
				continue
			if wm.propose_peace(war, side_id, ai.compose_peace_terms(war, side_id, state), state):
				break

func _npc_declare_wars(state: Node) -> void:
	# Plan 20 §5.2: NPC declarations per turn.
	var ai := _get_ai()
	var wm := WarManager.new()
	for religion: Religion in state.all_religions():
		if religion.id == state.player_religion_id:
			continue
		if religion.defeated_at_turn != -1:
			continue
		if _is_held_back(state, religion):
			continue
		var target := ai.choose_war_target(state, religion, _only_target(state))
		if target.is_empty():
			continue
		wm.declare_war(religion.id, target["defender_id"], target["cb"], state)

func _npc_proclaim_interdicts(state: Node) -> void:
	var ai := _get_ai()
	var dm := DiplomacyManager.new()
	for religion: Religion in state.all_religions():
		if religion.id == state.player_religion_id or religion.defeated_at_turn != -1 or _is_held_back(state, religion):
			continue
		var target_id := ai.choose_interdict_target(state, religion, _only_target(state))
		if target_id != "" and ai.should_interdict():
			dm.proclaim_interdict(state, religion.id, target_id)

# Po wojnach i interdyktach tej tury, bo to one dają powód. Przeciw NPC działa od pierwszej tury; gracza chroni
# NPC_GRACE_TURNS, chyba że sprowokował tę religię.
func _npc_call_coalitions(state: Node) -> void:
	var ai := _get_ai()
	var cm := CoalitionManager.new()
	for religion: Religion in state.all_religions():
		if religion.id == state.player_religion_id or religion.defeated_at_turn != -1:
			continue
		var target_id := ai.choose_coalition_target(state, religion,
			state.player_religion_id if _is_held_back(state, religion) else "")
		if target_id != "" and ai.should_call_coalition():
			cm.convene(state, religion.id, target_id)

# Działa od pierwszej tury: NPC_GRACE_TURNS dotyczy tylko wrogich działań. Po wojnach i interdyktach, żeby NPC nie
# szukał przyjaźni z religią, którą właśnie zaatakował, a zaatakowany od razu mógł prosić o patronat.
func _npc_diplomacy(state: Node) -> void:
	var ai := _get_ai()
	var dm := DiplomacyManager.new()
	for religion: Religion in state.all_religions():
		if religion.id == state.player_religion_id or religion.defeated_at_turn != -1:
			continue
		if ai.should_renounce_suzerainty(state, religion):
			dm.renounce_suzerainty(state, religion.id)
		for ally_id: String in ai.hostile_allies(state, religion):
			if ai.should_break_alliance():
				dm.break_alliance(state, religion.id, ally_id)
		if not ai.should_start_diplomacy():
			continue
		var action := ai.choose_diplomatic_action(state, religion)
		match action.get("kind", ""):
			"": pass
			"missionaries": dm.send_missionaries(state, religion.id, action["to_id"], ai.rng)
			_: ProposalManager.new().submit(state, action["kind"], religion.id, action["to_id"], action["axis"])

# Przez NPC_GRACE_TURNS tur NPC niczego nie zaczyna, chyba że gracz zaatakował go pierwszy…
func _is_held_back(state: Node, religion: Religion) -> bool:
	return state.current_turn <= NPC_GRACE_TURNS and not state.provoked_by_player.has(religion.id)

# …a wtedy wolno mu działać tylko przeciw graczowi. "" = przeciw każdemu.
func _only_target(state: Node) -> String:
	return state.player_religion_id if state.current_turn <= NPC_GRACE_TURNS else ""

# Na początku rozliczenia, przed nowymi ideami: kończy się tura current_turn.
func _expire_ideas(state: Node) -> void:
	for idea: Idea in state.pending_ideas.duplicate():
		if idea.expires_turn <= state.current_turn:
			state.pending_ideas.erase(idea)

func _process_scholar_missions(state: Node) -> void:
	var dm := DoctrineManager.new()
	var ai := _get_ai()
	var still_active: Array = []
	for mission: Dictionary in state.scholar_missions:
		mission["turns_remaining"] -= 1
		if mission["turns_remaining"] > 0:
			still_active.append(mission)
			continue
		# W misji from_religion_id to wysyłający, czyli odbiorca idei; źródłem jest cel wyprawy.
		var recipient_id: String = mission["from_religion_id"]
		var source_id: String = mission["to_religion_id"]
		var idea := dm.generate_idea(recipient_id, source_id, state)
		if recipient_id == state.player_religion_id:
			state.record_event("scholar_fruitless" if idea == null else "scholar_returned", source_id, recipient_id)
		_deliver_idea(idea, recipient_id, source_id, state, dm, ai)
	state.scholar_missions = still_active

# Jedna droga dla uczonych i misjonarzy: gracz decyduje w skrzynce, NPC od razu.
# idea == null oznacza powrót bez idei.
func _deliver_idea(idea: Idea, recipient_id: String, source_id: String, state: Node, dm: DoctrineManager, ai: AIManager) -> void:
	var recipient: Religion = state.get_religion(recipient_id)
	if recipient == null or recipient.defeated_at_turn != -1:
		return
	if idea == null:
		if recipient_id == state.player_religion_id:
			state.fruitless_returns.append(source_id)
		return
	if recipient_id == state.player_religion_id:
		state.pending_ideas.append(idea)
	elif ai.decide_accept_idea(recipient, idea):
		dm.accept_idea(idea, recipient, state)

func _apply_believer_exodus(state: Node) -> void:
	var land := LandManager.new()
	for religion: Religion in state.all_religions():
		var tensions: Array = religion.factions.map(func(f: Faction) -> float: return f.tension)
		for province: Province in state.province_graph.provinces_with_owner(religion.id):
			province.population = land.population_after_exodus(province.population, tensions)

# Przed naliczeniem zmęczenia: wojna kończąca się w tej turze jeszcze nie daje odpoczynku.
func _decay_war_weariness(state: Node) -> void:
	var sm := SupportManager.new()
	for religion: Religion in state.all_religions():
		var at_war: bool = state.active_wars.any(func(war: War) -> bool:
			return war.attacker_id == religion.id or war.defender_id == religion.id)
		if not at_war and not sm.is_supporting(state, religion.id):
			religion.war_weariness = maxf(0.0, religion.war_weariness - WarManager.PEACE_WEARINESS_DECAY_PER_TURN)

# Przed wypowiedzeniami NPC: wojna zaczęta w tym rozliczeniu nie odbiera premii za tę turę. Tura końca wojny daje peace_turns == 0.
func _apply_peace_prestige(state: Node) -> void:
	var wm := WarManager.new()
	for religion: Religion in state.all_religions():
		if religion.defeated_at_turn == -1 \
				and wm.peace_turns(religion, state) > WarManager.PEACE_PRESTIGE_AFTER_TURNS:
			religion.add_prestige(WarManager.PEACE_PRESTIGE_PER_TURN)

func _process_active_wars(state: Node) -> void:
	var wm := WarManager.new()
	# Najpierw przejścia stanów i naliczanie weariness
	var still_active: Array[War] = []
	for war: War in state.active_wars:
		wm.drop_lost_occupations(war, state)
		war.turns_in_state += 1
		if war.state == "MOBILIZING" and war.turns_in_state >= WarManager.MOBILIZATION_TURNS:
			war.state = "BATTLING"
			war.turns_in_state = 0
		var attacker: Religion = state.get_religion(war.attacker_id)
		var defender: Religion = state.get_religion(war.defender_id)
		if attacker != null:
			attacker.war_weariness = clampf(attacker.war_weariness + wm.weariness_per_turn(attacker), 0.0, 100.0)
		if defender != null:
			defender.war_weariness = clampf(defender.war_weariness + wm.weariness_per_turn(defender), 0.0, 100.0)
		still_active.append(war)
	state.active_wars = still_active
	SupportManager.new().tire(state)
	# Drugi przebieg: force_loss dla stron z weariness >= próg.
	# Tie-break: atakujący sprawdzany pierwszy (elif), więc przy jednoczesnym przekroczeniu
	# progu obie strony — atakujący przegrywa. Defender'a excess weariness pozostaje
	# i wyzwoli force_loss w kolejnej turze, jeśli wojna by trwała (a nie trwa, bo wojna
	# właśnie się skończyła force_loss atakującego).
	var to_force: Array = []
	for war: War in state.active_wars:
		var attacker: Religion = state.get_religion(war.attacker_id)
		var defender: Religion = state.get_religion(war.defender_id)
		if attacker != null and attacker.war_weariness >= WarManager.WEARINESS_FORCED_PEACE:
			to_force.append({"war": war, "loser_id": war.attacker_id})
		elif defender != null and defender.war_weariness >= WarManager.WEARINESS_FORCED_PEACE:
			to_force.append({"war": war, "loser_id": war.defender_id})
	for entry: Dictionary in to_force:
		wm.force_loss(entry["war"], entry["loser_id"], state)

# Zdarzenie gracza czeka na jego wybór (UI nie pozwala zakończyć tury); NPC wybiera od razu.
func _npc_resolve_defeats(state: Node) -> void:
	var ai := _get_ai()
	var wm := WarManager.new()
	for event: DefeatEvent in state.pending_defeat_events.duplicate():
		if not wm.player_decides(event.religion_id, state):
			wm.resolve_defeat(event, ai.choose_defeat_option(state.get_religion(event.religion_id), event), state)

func _process_diplomacy(state: Node) -> void:
	var dm := DiplomacyManager.new()
	for rel: RelationState in state.relations:
		var rel_a: Religion = state.get_religion(rel.religion_a_id)
		var rel_b: Religion = state.get_religion(rel.religion_b_id)
		if not _pair_in_active_war(state, rel.religion_a_id, rel.religion_b_id):
			rel.military_tension = clampf(rel.military_tension - DiplomacyManager.PEACE_TENSION_DECAY_PER_TURN, 0.0, 100.0)
			# Plan 22: drift econ → affinity (tylko UP, blokowany podczas wojny)
			var econ_affinity := dm.compute_economic_affinity(rel_a, rel_b, state.province_graph)
			if rel.economic_cooperation < econ_affinity:
				rel.economic_cooperation = minf(econ_affinity, rel.economic_cooperation + DiplomacyManager.ECON_AFFINITY_DRIFT_PER_TURN)
		# Plan 21: trust drift działa również podczas wojny (poza war guard, zachowuje semantykę Plan 21)
		var affinity := dm.compute_affinity(rel_a, rel_b)
		if rel.theological_trust < affinity:
			rel.theological_trust = minf(affinity, rel.theological_trust + DiplomacyManager.TRUST_AFFINITY_DRIFT_PER_TURN)
	LandManager.new().build_comrade_trust(state)
	CoalitionManager.new().process(state)

func _pair_in_active_war(state: Node, a: String, b: String) -> bool:
	for war: War in state.active_wars:
		if war.state == "ENDED":
			continue
		if (war.attacker_id == a and war.defender_id == b) or (war.attacker_id == b and war.defender_id == a):
			return true
	return false

func _process_missionaries(state: Node) -> void:
	var doctm := DoctrineManager.new()
	var ai := _get_ai()
	var still_active: Array[MissionaryMission] = []
	var returns: Array[Dictionary] = []
	for mission: MissionaryMission in state.missionary_missions:
		mission.turns_remaining -= 1
		if mission.turns_remaining > 0:
			still_active.append(mission)
			continue
		# Spec 03 sek. 2 „Misjonarze Wymienni”: cel misji to odbiorca obcej idei; jego Dogmatyzm
		# zmniejsza skuteczność, a Ekskluzywizm generuje napięcie u własnej dominującej frakcji.
		# send_missionaries tworzy symetryczną parę misji, więc każda strona jest celem dokładnie raz.
		var target: Religion = state.get_religion(mission.target_id)
		var idea := doctm.generate_idea(mission.target_id, mission.source_id, state)
		if idea != null and target.get_axis("A") > DiplomacyManager.DOGMATYZM_RESISTANCE_THRESHOLD:
			idea.delta *= DiplomacyManager.DOGMATYZM_IDEA_DELTA_MULTIPLIER
		returns.append({"idea": idea, "recipient_id": mission.target_id, "source_id": mission.source_id})
		if target != null and target.get_axis("C") < DiplomacyManager.EKSKLUZYWIZM_FACTION_THRESHOLD:
			var dom := target.dominant_faction()
			if dom != null:
				dom.add_tension(DiplomacyManager.EKSKLUZYWIZM_FACTION_TENSION_BUMP)
	state.missionary_missions = still_active
	# Dopiero gdy powstały wszystkie idee: NPC przyjmuje swoją od razu, a to zmienia osie,
	# z których liczy się idea drugiej strony.
	for entry: Dictionary in returns:
		_deliver_idea(entry["idea"], entry["recipient_id"], entry["source_id"], state, doctm, ai)

func _process_resources(state: Node) -> void:
	# Najpierw passive income wszystkim, potem trybut klient → patron.
	# Spec 07 sek.3: ta kolejność gwarantuje że klient zaczyna turę z +PASSIVE-TRIBUTE netto,
	# nie wpada w nędzę nawet jeśli zaczyna z 0 zasobami.
	for religion: Religion in state.all_religions():
		religion.resources += DiplomacyManager.PASSIVE_INCOME_PER_TURN
	for client: Religion in state.all_religions():
		if client.suzerain_id == "":
			continue
		var patron: Religion = state.get_religion(client.suzerain_id)
		if patron == null:
			continue
		var amount: int = mini(DiplomacyManager.TRIBUTE_PER_TURN, client.resources)
		client.resources -= amount
		patron.resources += amount

func _process_vassal_revolts(state: Node) -> void:
	# Spec 07 sek.3: gdy dominująca frakcja klienta ma tension > 80, klient zrywa.
	# Bunt skutkuje: utratą patrona, wzrostem napięcia militarnego klient↔patron,
	# ulgą frakcji (rozładowanie energii społecznej po wyzwoleniu).
	var dm := DiplomacyManager.new()
	for client: Religion in state.all_religions():
		if client.suzerain_id == "":
			continue
		var dom: Faction = client.dominant_faction()
		if dom == null:
			continue
		if dom.tension <= DiplomacyManager.REVOLT_FACTION_TENSION_THRESHOLD:
			continue
		var patron_id := client.suzerain_id
		var rel := dm.end_vassalage(state, client)
		rel.military_tension = clampf(rel.military_tension + DiplomacyManager.REVOLT_TENSION_INCREASE, 0.0, 100.0)
		dom.add_tension(-DiplomacyManager.REVOLT_TENSION_RELIEF)
		state.record_event("vassal_revolt", client.id, patron_id)
