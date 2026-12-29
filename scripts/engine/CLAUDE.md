# Silnik: reguły gry

Przeczytaj przed zmianą w `scripts/engine/` albo w testach silnika. Ogólne zasady są w głównym `CLAUDE.md`.

- **`TurnManager.process_turn(state)`** — orchestrates the end-of-turn pipeline in fixed order: clear `pending_peace_offers`, `pending_condemnations`, `pending_proposals`, `pending_coalition_invites`, refuse unanswered `pending_support_calls`, clear `turn_events` (świeże zdarzenia z `PLAYER_TURN_KINDS` zostają) → idea expiry → NPC own actions → passive pressure → province prestige (holy sites, cecha Umma) → faction tensions → NPC faction responses → schisms → preachers (missions, pressure decay, NPC defence, conversion) → NPC scholar dispatch → NPC preacher dispatch → scholar missions → believer exodus → war weariness decay → peace prestige → active wars → NPC defeat resolution → NPC strikes (attacker, then defender) → NPC peace offers → NPC war declarations → NPC interdicts → NPC coalitions → NPC diplomacy → missionaries → diplomacy → resources → vassal revolts → `state.advance_turn()` → VictoryManager.check. Loaders (`ReligionLoader`, `ProvinceLoader`) parse JSON fixtures from `data/` (e.g. `provinces_historical.json` — 26 provinces with neighbors; shapes live in `map_geometry.json`).

## Zasady wspólne (spec 23)

- etap jest ukończony dopiero, gdy mechaniki da się użyć z UI w prawdziwej grze.
- Napięcie frakcji liczone względem `baseline_axes`; w grze 7 religii z prowincjami.
- Edykt ±5 i sobór ±10 z okna Wiara, jedna akcja na turę; w każdej z 7 religii startowych każdy kierunek zmiany ma przeciwną frakcję.

## Etap 3: wojna gracza

- bramki `WarManager.declare_block_reason` / `attack_block_reason` / `peace_block_reason` są wspólne dla UI, gracza i NPC; jedna wojna na parę religii; pokój traktatowy wymaga zgody (`propose_peace`), wyjątkiem jest klęska przy zmęczeniu 90; propozycje NPC do gracza czekają w `GameState.pending_peace_offers` na odpowiedź w okienku.
- Sojusz, wasalstwo, wspólna koalicja i wyczerpanie którejkolwiek strony wykluczają wypowiedzenie wojny.

## Etap 3b: utrzymanie zwycięstw

- `holy_land` i `zoroastrianism_renaissance` wymagają 20 kolejnych tur; liczniki Cytadeli Pustelniczej i Ziemi Świętych Gajów rosną dopiero z flagą `Religion.homeland_secured` (wygrana wojna albo zdobyta prowincja).

## Etap 3c: liczniki zwycięstw

- postęp zwycięstw w `AlertBar` pochodzi z `VictoryManager.victory_progress_list` (tabela `VICTORY_COUNTERS`).
- Wpis z warunkiem teraz niespełnionym zostaje na liście (`condition_met = false`), za wpisami ze spełnionym.
- Nowy licznik trzeba dopisać: do tej tabeli (ze stałą progu), do wartości domyślnych `victory_progress` w `update_counters`, do `_condition_met`, `victory_rule`, ewaluatora (`evaluate_universal_victory` / `evaluate_unique_victory`) i `GameOverDialog.REASON_LABELS`.

## Etap 4: uczeni i idee

- `DoctrineManager.generate_idea(odbiorca, źródło)` przesuwa odbiorcę w stronę źródła i służy też za prognozę w UI; w słowniku misji uczonych `from_religion_id` to wysyłający, czyli odbiorca.
- Bramka `scholar_block_reason` jest wspólna dla gracza i NPC; idee uczonych i misjonarzy dostarcza `TurnManager._deliver_idea`, a gracz rozstrzyga je przez `decide_idea`.

## Etap 5a: kaznodzieje, okres ochronny

- `PreacherManager` trzyma reguły kaznodziejów, nawrócenia i obrony, wspólne dla gracza i NPC (`block_reason`, `react_block_reason`).
- Rozliczenie idzie po schizmach, żeby prognoza `will_split_next_turn` była prawdziwa.
- Właściciela prowincji w trakcie gry zmienia tylko `Province.change_owner`.
- Relacje startowe wczytuje `RelationLoader` ze `StartMenu`; `GameState.initialize` ich nie tworzy.
- Przez `TurnManager.NPC_GRACE_TURNS` tur NPC nie zaczynają wojen, kaznodziejów ani interdyktów; religia zaatakowana przez gracza (wojna, kaznodzieje, interdykt; `GameState.provoked_by_player`) może, ale tylko przeciw niemu.
- Koalicje (etap 7b) przeciw innym NPC działają od pierwszej tury; okres ochronny wstrzymuje tylko koalicję przeciw graczowi, chyba że sprowokował zwołującego.
- NPC broni zagrożonej prowincji z szansą `AIManager.AI_REACT_CHANCE` na turę.
- Nowe zdarzenie w podsumowaniu tury: `GameState.record_event` plus tekst w `TurnSummary`.

## Etap 5b: interdykty i więzi

- `DiplomacyManager` trzyma interdykt i dołączanie do potępienia (`interdict_block_reason`, `can_join_condemnation`), `break_alliance`, `renounce_suzerainty` i `release_vassal`; powód i szansę NPC ustala `AIManager.choose_interdict_target` / `should_interdict`.
- Propozycja dołączenia dla gracza czeka w `GameState.pending_condemnations` do najbliższego End Turn, w tym samym okienku co pokój.
- `interdict_grievance_until` i `condemned_until` to granice wyłączne: ostatnia tura to wartość minus 1.
- Rewanż trwa 10 pełnych tur po turze interdyktu.
- NPC nie potępia sojusznika, patrona ani wasala (`has_bond`) ani religii, z którą prowadzi wojnę.
- Tę samą religię ten sam autor, także gracz, potępia raz na `INTERDICT_REPEAT_TURNS` tur.
- Rewanż w oknie Świat bierze powód blokady z `WarManager.declare_block_reason`, a teksty z `ProvinceActions.DECLARE_BLOCK_TEXTS`.

## Etap 6a: bramki dyplomacji, prestiż

- każda akcja dyplomatyczna ma w `DiplomacyManager` jedną bramkę `*_block_reason` (`alliance`, `council`, `missionaries`, `suzerainty`, `vassal_council`, `interdict`), wspólną dla gracza, NPC i UI; kody z przedrostkiem `npc_` to odmowa NPC i pojawiają się tylko, gdy o tej stronie nie decyduje gracz (`WarManager.player_decides`).
- Teksty powodów są w `DiplomacyTexts`; nowy kod wymaga tam tekstu.
- Otwarty wybór soboru w `ActionPanel` zależy od widoczności, nie od `_pending_action` (to pole ma tylko okno potwierdzenia).
- Koszt sojuszu, soboru i misjonarzy liczy `action_cost` (Hierarchia ×0,8, brak kontaktu ×1,5; `has_contact`).
- Sobór przesuwa obie strony o `council_shift`, para raz na `COUNCIL_REPEAT_TURNS` tur (`RelationState.council_turn`).
- Religii, która przegrała, nikt nie wypowie wojny (`target_defeated`) ani nie zaproponuje dyplomacji; wyjść z istniejącej więzi można.
- Prestiż za wojnę i `record_war_result` liczy wyłącznie `WarManager._end_war`; nowa droga zakończenia wojny musi przez nie przejść.
- Premia za pokój wynika z `RelationState.war_ended_turn` i `Religion.birth_turn` (`peace_turns`).
- `record_event` ma pola `amount` i `turn`; zdarzenia `war_prestige` z tury gracza przechodzą przez czyszczenie na początku `process_turn`, a od etapu 6b wszystkie rodzaje z `TurnManager.PLAYER_TURN_KINDS`.

## Etap 6b: dyplomacja NPC, propozycje

- `TurnManager._npc_diplomacy` działa od pierwszej tury.
- NPC najpierw wychodzi ze szkodliwych więzi (`AIManager.should_renounce_suzerainty`, `hostile_allies`), potem z szansą `AI_DIPLOMACY_CHANCE` wykonuje jedną akcję z `AIManager.choose_diplomatic_action` (patronat → sojusz → sobór → misjonarze).
- `AIManager` tylko wybiera; zakaz sprawdza bramka `*_block_reason`.
- Bramki zakładają relację pary, więc przegląd partnerów pyta najpierw `DiplomacyManager.find_relation`.
- W turze rozstania w patronacie albo zerwania sojuszu para nie jest dla siebie partnerem (`diplomatic_partners`; `RelationState.vassalage_ended_turn`, `alliance_ended_turn`), a `choose_patron` pomija też religię, z którą napięcie wynosi co najmniej `AI_DIPLOMACY_TENSION`.
- `VictoryManager._turns_to_defeat` liczy porażkę przez wasalstwo tylko graczowi.
- Oś soboru NPC wybiera `choose_council_axis`, nigdy wbrew frakcjom zwołującego.
- Umowy wymagające zgody idą przez `ProposalManager.submit`: między NPC od razu, do gracza przez `GameState.pending_proposals` i okienko.
- Do gracza trafia najwyżej jedna propozycja na `INTERVAL_TURNS` tur, licząc wszystkie NPC razem; religia, której odmówił, czeka 2 × `INTERVAL_TURNS` tur od swojej propozycji; między NPC limitu nie ma.
- Wygaśnięcie to nie odmowa.
- Nowe pole `GameState` musi czyścić `reset()`.
- `process_turn` na początku opróżnia tylko propozycje ważne do End Turn (`pending_peace_offers`, `pending_condemnations`, `pending_proposals`, od etapu 7b także `pending_coalition_invites`), nigdy terminów (`next_proposal_turn`, `proposal_refused_until`, `coalition_invite_after`); `pending_ideas` wygasają według `expires_turn`, a `pending_defeat_events` czekają na rozstrzygnięcie.
- Każdy koniec patronatu musi przejść przez `DiplomacyManager.end_vassalage` (przerwa `VASSALAGE_REPEAT_TURNS` tur dla pary).
- Religia z patronem nie przyjmuje wasali.
- Limit misjonarzy liczy wymiany według `MissionaryMission.initiator_id`.
- Wasali do zwycięstwa liczy `VictoryManager._vassal_count` (bez pokonanych).
- Nowe zdarzenie w podsumowaniu wymaga tekstu w `TurnSummary._text_from_player` i `_text_to_player`; jeśli powstaje w turze gracza, także wpisu w `PLAYER_TURN_KINDS` (inaczej zniknie przy czyszczeniu); jeśli ma być widoczne między NPC, wpisu w `WORLD_KINDS` i tekstu w `_world_text`.
- Test z całymi turami, który bada więzi albo zaufanie, wyłącza inicjatywę NPC przez `set_ai_override` (wzór: `NoDiplomacyAI` w `test_diplomacy_manager.gd`).

## Etap 7a: uderzenia i okupacja

- w wojnie uderzają obie strony przez jedną bramkę `WarManager.attack_block_reason(war, striker_id, province_id, state)`; `War.last_strike_turn` i `resting_until` są osobne dla każdej strony, a stanu `OCCUPYING` nie ma.
- Zdobycze napastnika są w `contested_provinces`, obrońcy w `counter_provinces`; czytaj je przez `provinces_occupied_by` i `occupier_id`, bo surowe listy mogą być nieaktualne.
- Okupuje najwyżej jedna strona: wynika to z powodu `own_land_first` i z `drop_lost_occupations` przed każdym uderzeniem, więc nowa droga zajęcia prowincji musi przejść przez `attack_province`.
- O pokoju, nagrodzie i `homeland_secured` decyduje to, kto okupuje albo anektował (`taker_id`), nie `attacker_id` (bez aneksji nadal liczą się role); w `_npc_offer_peace` okupant proponuje pierwszy.
- `battles_won` i `battles_lost` to bitwy wygrane przez napastnika i przez obrońcę, bez względu na to, kto uderzał.
- W zdarzeniach `occupied`, `recaptured` i `annexed` `from_id` traci, a `to_id` zyskuje.
- Test z całymi turami, który nie bada bitew, wyłącza je przez `should_attack_in_war` w podstawionym `AIManager`.
- Test podwójnego kliknięcia używa `tests/ui/input_guard.gd`, a blokadę w UI ustawia się przed sygnałem i ponownie po odświeżeniu.

## Etap 7b: wsparcie i koalicje

- szansę bitwy liczy tylko `WarManager.win_chance`, razem ze wsparciem (`SupportManager.support_strength`); nie licz jej z samego `compute_army_strength`.
- Kto komu pomaga, zapisuje `War` (`ally_supporters` zawsze po stronie obrońcy, `coalition_supporters` członek → strona); czytaj przez `SupportManager.supporters`.
- Sojusznik pomaga tylko na własnej ziemi obrońcy, koalicja wszędzie.
- Każda nowa droga wypowiedzenia wojny musi przejść przez `declare_war` (wzywa sojuszników i koalicję), zakończenia przez `_end_war`, zerwania sojuszu przez `break_alliance`, a wyjścia z koalicji przez `CoalitionManager.leave` albo `on_defeat`; tam kończy się wsparcie i znikają wezwania.
- Wspierający nie jest stroną wojny (`War.has_side`), dostaje +1 zmęczenia na turę za każdą wspieraną wojnę zamiast odpoczywać i odpada przy `SupportManager.WEARINESS_LIMIT` (60; to nie `is_exhausted`, czyli 81).
- `SupportManager.forecast` tworzy tymczasową `War` do oceny przed wypowiedzeniem: nigdy nie dodawaj jej do `active_wars`.
- Twórz ją osobno dla każdego casus belli, bo odejmuje jego koszt (`War.unpaid_prestige`, zero w prawdziwej wojnie); premia `CB_BONUS` mnoży siłę wszystkich stron, więc szansy nie zmienia.
- Casus belli NPC wybiera tylko `AIManager.choose_casus_belli`, wspólnie dla oceny szansy i wypowiedzenia.
- Zgody NPC (`accepts_support_call`, `accepts_coalition`) nie mogą losować, bo UI pokazuje je z góry.
- Koalicja ma jedną bramkę `CoalitionManager.block_reason`; na jeden cel przypada najwyżej jedna koalicja, a cel nigdy nie jest członkiem; nic nie powstaje samo.
- Powód daje `reason` (wojna zaczepna, `Religion.offensive_annexation_turn` przez `ANNEXATION_MEMORY_TURNS` tur razem z turą aneksji, `condemned_until`).
- Zmęczony zwołuje tylko przeciw religii, z którą sam walczy (`tired`), a zmęczonego członka, który sam walczy z celem, nikt nie wzywa z tytułu koalicji do wojen innych członków.
- Nowa koalicja i dołączenie do niej włączają pomoc tylko w wojnach z jej celem (`start_coalition_support`).
- Skutki odmowy, wyjścia i zerwania sojuszu dla UI liczą `SupportManager.lost_support` (wojny, w których religia przestanie pomagać), `lost_helpers` (kto przestanie pomagać jej) i `dropped_calls` (które inne wezwania znikną).
- W `ActionPanel` `OK` okienka potwierdzenia jest nieaktywne przez `ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC` (400 ms) po otwarciu, a po potwierdzeniu panel przez tyle samo nie przyjmuje kliknięć; test, który potem klika dalej, wywołuje `InputGuard.expire`.
- Kod `opposed` nie pozwala na sojusz ani patronat, gdy jedna z religii wspiera wroga drugiej w wojnie albo należy do koalicji przeciw niej.
- `pending_support_calls` bez odpowiedzi przy End Turn to odmowa, `pending_coalition_invites` nie; ważność przed pokazaniem sprawdzają `is_call_valid` i `is_invite_valid`.
- Zaproszenie wygasa razem z powodem koalicji, także gdy ona już działa.
- Jeśli w międzyczasie zwołał ją ktoś inny, zostaje ważne, o ile zapraszający do niej należy.
- Klęska którejkolwiek strony wojny usuwa wezwanie bez kary.
- Religia pokonana zawiera tylko biały pokój i nie bierze ziemi: czytaj `WarManager.claimable_provinces`, nie `provinces_occupied_by`, gdy chodzi o aneksję.
- Zdarzenie o trzech religiach używa pola `third_id` i potrzebuje też tekstu w `TurnSummary._text_with_player`.
- Zdarzenia z `VictoryManager.check` należą do zakończonej tury: `check` działa po `advance_turn()`, więc `process_turn` cofa im `turn` o 1; nowe zdarzenie zapisane po `advance_turn()` poza `check` też tego wymaga, inaczej rodzaj z `PLAYER_TURN_KINDS` wróci w następnym podsumowaniu.
- Test z całymi turami, w którym NPC ma wypowiedzieć wojnę, musi dać mu szansę co najmniej `AI_WAR_MIN_WIN_CHANCE`.

## Etap 8a: cechy religii

- stałe cechy religii (`Religion.trait_id`) liczy wyłącznie `TraitManager`; reguły w innych managerach pytają go o premię albo mnożnik, a nie o identyfikator religii, więc prognozy (`win_chance`, `next_tension`, `preview_shift`, `mission_limit`, `pressure_per_turn`) uwzględniają cechy same.
- Tekst w UI nie może cytować samej stałej, którą zmienia cecha: limit misji to `mission_limit`, presja kaznodziejów `pressure_per_turn`, premia patrona `vassal_prestige`.
- Wzrost napięcia co turę liczy tylko `tension_step(religion, …)`; jednorazowych skoków (`Faction.add_tension`, np. po soborze) Cezaropapizm nie zmniejsza.
- Osłabienie z „Ziemi i Krwi” dotyczy uderzającego (`strike_factor` w `win_chance`), nigdy właściciela, który odbija swoją ziemię.
- Religia ze schizmy nie ma cechy.
- Nazwa i opis są w `UIConstants.TRAIT_INFO`, stan cechy gracza w `TraitTexts.status`; nowa cecha wymaga wpisu w `TRAIT_INFO`, a cecha z warunkiem albo licznikiem także gałęzi w `TraitTexts.status` (bez niej karta pokaże fałszywe „Działa zawsze.”).
- `test_random_games.gd` rozgrywa całe partie z losowym graczem każdą religią na trzech ziarnach i pilnuje reguł wsparcia i koalicji; gdy po zmianie liczb padnie asercja „w żadnej partii nie było…”, dobierz inne ziarna albo dodaj kolejne, nie usuwaj jej.

## Etap 8b: własne akcje

- własną akcję religii (`Religion.action_id`; religia ze schizmy jej nie ma) wykonuje tylko `OwnActionManager.use`, wspólnie dla gracza i NPC; bramką jest `block_reason(state, religion, target_id)`, a koszty i przerwy są w `COSTS` i `COOLDOWNS`.
- Wyjątek: Sobór cesarski idzie przez `DoctrineManager.perform` z `ACTION_IMPERIAL_COUNCIL`, bo zajmuje akcję doktrynalną tury; jego bramką jest `DoctrineManager.block_reason`.
- `action_ready_turn`, `army_bonus_until` i `Province.protected_until` to granice wyłączne.
- Każda nowa droga dodawania presji musi pominąć prowincję z `is_protected`.
- Siła armii zależy od prestiżu, więc koszt Wezwania Ummy oddaje jej `army_prestige`, dopóki działa premia.
- Misja Ojca Pustyni (`PreacherMission.is_desert_father`) nie liczy się do limitu misji.
- NPC działają na początku `process_turn` (`_npc_use_own_actions`), żeby premie trwały u nich tyle co u gracza; powód i cel wybiera `AIManager.choose_own_action`, los `should_use_own_action`.
- Test z całymi turami, który bada zaufanie, współpracę, presję, prestiż, napięcie frakcji, osie albo bitwy NPC, wyłącza akcje przez `should_use_own_action`.
- Nowa akcja wymaga `action_id` w `data/religions_historical.json`, wpisów w `COSTS`, `COOLDOWNS` i `UIConstants.ACTION_INFO`, gałęzi w `OwnActionManager.block_reason` i `use` (bez nich `use` pobiera koszt i nic nie robi) oraz w `AIManager.choose_own_action` (bez niej NPC używa akcji bez powodu), tekstów powodów w `OwnActionTexts.BLOCK_TEXTS` i gałęzi w `_ready_text`.
- Akcja bez celu z własnym powodem blokady trafia też do listy w `OwnActionTexts.status`.
- Akcja z celem wymaga wpisu w `OwnActionCard.TARGET_TABS` i przycisku w docelowym oknie.
- Akcja zaczepna wobec innej religii musi w `_npc_use_own_actions` respektować `_is_held_back` i `_only_target` (dziś robi to tylko Ojciec Pustyni).
- Karta wyboru religii ledwie mieści się w oknie 1280x720, więc dłuższy opis cechy albo akcji może ją przepełnić (pilnuje tego `test_every_card_fits_in_the_smallest_window`).

## Historia planów 13–22

Stan z chwili wdrożenia; późniejsze etapy speca 23 mają pierwszeństwo.

- Plan 13 (`docs/superpowers/specs/13-victory-extensions-design.md`) rozszerza Plan 12 o D3 schizma totalna (3 frakcje w fazie 3 przez 2 tury) i 3 unikalne warunki wygranej: Reformacja Apostolska (Chrześcijaństwo Zachodnie), Dharmiczna Trwałość (Hinduizm), Środkowa Droga Globalna (Buddyzm).
- Plan 14 (`docs/superpowers/specs/14-coptic-citadel-design.md`) dodaje unikalny warunek "Cytadela Pustelnicza" dla Koptyjskiego Kościoła + 4 nowe prowincje (aleksandria, abisynia, libia, karthago).
- Plan 15 (`docs/superpowers/specs/15-ghost-edges-cleanup-design.md`) zamyka 3 pozostałe ghost edges przez dodanie prowincji jemen, italia_polnocna, tracja.
- Plan 16 (`docs/superpowers/specs/16-arabian-submission-design.md`) dodaje unikalny warunek "Przyjęcie Islamu" dla Religii Arabskich (doktrynalna mimikra profilu islamskiego: A≥65, B≥60, C≤35, D≥70 + mekka + 3 frakcje, przez 15 tur).
- Plan 17 (`docs/superpowers/specs/17-slavic-sacred-groves-design.md`) dodaje 7 prowincji Slavic heartland (arkona, gnieszno, morawy, panonia, gardariki, nowogrod, kijow) i unikalny warunek "Ziemia Świętych Gajów" dla Religii Słowiańskich (kontrola wszystkich 7 + A≤30, B≤30 przez 20 tur) — mapa ma teraz 26 prowincji.
- Plan 18 (`docs/superpowers/specs/18-npc-doctrine-ai-design.md`) — pierwsza implementacja AI: NPC religie dispatchują scholarów i auto-resolve ideas via faction-weighted heuristic.
- Nowa klasa `AIManager` (stateless, RefCounted, RNG injection dla testów).
- `TurnManager` ma `set_ai_override` setter dla test isolation.
- Plan 19 (`docs/superpowers/specs/19-war-ai-attack-design.md`) — pierwsza war AI: NPC atakujący wykonują `attack_province` per turn (cel musi graniczyć z atakującym — sąsiedztwo jest wymagane od spec 23; od etapu 7a uderza też obrońca, a odbicie własnej prowincji nie wymaga granicy).
- Brak NPC declarations/peace (Plan 20+).
- Plan 20 (`docs/superpowers/specs/20-war-ai-declare-peace-design.md`) — NPC proaktywnie deklarują wojny (tension >= 70 + pełne guards, od etapu 7b także szansa co najmniej `AI_WAR_MIN_WIN_CHANCE` w najlepszym ataku) i oferują pokój kontekstowo (attacker: contested OR weariness > 70; defender: weariness > 60; od etapu 7a okupant, także obrońca, żąda aneksji od razu i proponuje pierwszy).
- NPC rozstrzyga swoje klęski od spec 23 (`TurnManager._npc_resolve_defeats`); smart CB + forced_council — Plan 21+.
- Plan 21 (`docs/superpowers/specs/21-trust-bootstrap-design.md`) — bootstrap `theological_trust` przez asymetryczny drift do per-pair `affinity` (3-tier: same=35, related=20, cross=5, Iranian-bridge model).
- Religia ma nowe pole `religious_family` (4 rodziny: abrahamic, iranian, dharmic, pagan).
- Drift +0.5/turn aplikowany w `_process_diplomacy`.
- Bootstrap odblokowuje misjonarzy (>30) organicznie po ~70 turach dla same-family; suzerainty i sobór wymagają zaufania >40, a od etapu 6b (spec 23) NPC inicjują je same.
- Plan 22 (`docs/superpowers/specs/22-economic-cooperation-bootstrap-design.md`) — bootstrap `economic_cooperation` przez asymetryczny drift do per-pair geographic affinity (3-tier z liczby par sąsiadujących prowincji: strong border 3+ → 30, limited 1-2 → 15, no contact → 5).
- Drift +0.5/turn aplikowany w `_process_diplomacy` **wewnątrz war guard** (różnica od Plan 21 trust drift, który pozostaje poza war guard — handel rozpada się podczas wojny, dogmat nie).
- Bootstrap aktywuje econ-path do alliance threshold (60) jako realny budżet (po suzerainty: 30+20=50), a od etapu 6b (spec 23) sojusz mogą zawrzeć także same NPC.
