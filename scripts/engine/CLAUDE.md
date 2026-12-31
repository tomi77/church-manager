# Silnik: reguły gry

Przeczytaj przed zmianą w `scripts/engine/` albo w testach silnika. Ogólne zasady są w głównym `CLAUDE.md`.

- **`TurnManager.process_turn(state)`** — orchestrates the end-of-turn pipeline in fixed order: clear `pending_peace_offers`, `pending_condemnations`, `pending_proposals`, `pending_coalition_invites`, refuse unanswered `pending_support_calls`, clear `turn_events` (świeże zdarzenia z `PLAYER_TURN_KINDS` zostają) → idea expiry → NPC own actions → NPC prayers → NPC feasts → NPC disaster aid → passive pressure (z kulturą pogan) → province prestige (holy sites, cecha Umma) → faction tensions → NPC faction responses → schisms → preachers (missions, pressure decay, NPC defence, conversion) → NPC scholar dispatch → NPC preacher dispatch → scholar missions → believer exodus → disasters (losses, spread, new one) → believer growth → temples (prestige, completion) → NPC temples → war weariness decay → peace prestige → active wars → NPC defeat resolution → NPC strikes (attacker, then defender) → NPC peace offers → NPC war declarations → NPC interdicts → NPC coalitions → NPC diplomacy → missionaries → diplomacy → resources → vassal revolts → `state.advance_turn()` → VictoryManager.check. Loaders (`ReligionLoader`, `ProvinceLoader`) parse JSON fixtures from `data/` (e.g. `provinces_historical.json` — 26 provinces with neighbors; shapes live in `map_geometry.json`).

## Zasady wspólne (spec 23)

- Napięcie frakcji liczone względem `baseline_axes`; w grze 7 religii z prowincjami.
- Edykt ±5 i sobór ±10 z okna Wiara, jedna akcja na turę; w każdej z 7 religii startowych każdy kierunek zmiany ma przeciwną frakcję.

## Etap 3: wojna gracza

- bramki `WarManager.declare_block_reason` / `attack_block_reason` / `peace_block_reason` są wspólne dla UI, gracza i NPC; jedna wojna na parę religii; pokój traktatowy wymaga zgody (`propose_peace`), wyjątkiem jest klęska przy zmęczeniu 90; propozycje NPC do gracza czekają w `GameState.pending_peace_offers` na odpowiedź w okienku.
- Sojusz, wasalstwo, wspólna koalicja i wyczerpanie którejkolwiek strony wykluczają wypowiedzenie wojny.

## Etap 3b: utrzymanie zwycięstw

- `holy_land` wymaga wszystkich własnych i trzech cudzych świętych miejsc przez 20 kolejnych tur, tylko na własnych prowincjach. Siedem własnych zwycięstw: „Etap 9b-2” niżej.

## Etap 3c: liczniki zwycięstw

- postęp zwycięstw w `AlertBar` pochodzi z `VictoryManager.victory_progress_list` (tabela `VICTORY_COUNTERS`).
- Wpis z warunkiem teraz niespełnionym zostaje na liście (`condition_met = false`), za wpisami ze spełnionym.
- Nowy licznik trzeba dopisać: do tej tabeli (ze stałą progu), do wartości domyślnych `victory_progress` w `update_counters`, do `_condition_met`, `victory_rule`, ewaluatora (`evaluate_universal_victory` / `evaluate_unique_victory`) i `GameOverDialog.REASON_LABELS`.

## Etap 4: uczeni i idee

- `DoctrineManager.generate_idea(odbiorca, źródło)` przesuwa odbiorcę w stronę źródła i służy też za prognozę w UI; w słowniku misji uczonych `from_religion_id` to wysyłający, czyli odbiorca.
- Bramka `scholar_block_reason` jest wspólna dla gracza i NPC; idee uczonych i misjonarzy dostarcza `TurnManager._deliver_idea`, a gracz rozstrzyga je przez `decide_idea`.

## Etap 5a: kaznodzieje, okres ochronny

- `PreacherManager` trzyma reguły kaznodziejów, nawrócenia i obrony, wspólne dla gracza i NPC (`block_reason`, `react_block_reason`).
- Rozliczenie kaznodziejów idzie po schizmach, żeby prognoza `will_split_next_turn` była prawdziwa.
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
- Koszt sojuszu, soboru i misjonarzy liczy `action_cost` (krańce Hierarchii z `DoctrineEffects`, brak kontaktu ×1,5; `has_contact`).
- Sobór przesuwa obie strony o `council_shift`, para raz na `COUNCIL_REPEAT_TURNS` tur (`RelationState.council_turn`).
- Religii, która przegrała, nikt nie wypowie wojny (`target_defeated`) ani nie zaproponuje dyplomacji; wyjść z istniejącej więzi można.
- Prestiż za wojnę liczy wyłącznie `WarManager._end_war`; nowa droga zakończenia wojny musi przez nie przejść.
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
- Nowe pole `GameState` musi czyścić `reset()`. Do zapisu partii (`SaveManager`, spec 27) trafia samo, ale nową klasę stanu trzeba dopisać do `SaveManager.CLASSES`, a zmiana znaczenia albo typu istniejącego pola psuje zapisy graczy: wtedy podnieś `SaveSlots.FORMAT`.
- `process_turn` na początku opróżnia tylko propozycje ważne do End Turn (`pending_peace_offers`, `pending_condemnations`, `pending_proposals`, od etapu 7b także `pending_coalition_invites`), nigdy terminów (`next_proposal_turn`, `proposal_refused_until`, `coalition_invite_after`); `pending_ideas` wygasają według `expires_turn`, a `pending_defeat_events` czekają na rozstrzygnięcie.
- Każdy koniec patronatu musi przejść przez `DiplomacyManager.end_vassalage` (przerwa `VASSALAGE_REPEAT_TURNS` tur dla pary).
- Religia z patronem nie przyjmuje wasali.
- Limit misjonarzy liczy wymiany według `MissionaryMission.initiator_id`.
- Od etapu 9c-2 zaufanie nie blokuje wymiany posłów: koszt daje `missionaries_cost`, szanse `missionaries_odds`, a wynik (`trusted` / `wary` / `refused`) zostaje w `RelationState.envoy_outcome`. `send_missionaries` zwraca true także przy odmowie. Przerwę po odmowie pamięta `RelationState.envoy_refused_turns` osobno dla każdego wysyłającego, bo `envoy_*` to tylko ostatnia wymiana pary. Od zaufania 50 wynik jest pewny, więc test, który nie bada losu, ustawia co najmniej tyle. NPC wysyła dopiero powyżej `AIManager.AI_ENVOY_MIN_TRUST`; bez tego balans się psuje (pomiar w specu 23).
- Do własnego zwycięstwa liczą się ziemie bezpośrednich, niepokonanych wasali (`VictoryManager.goal_gaps`), nie liczba wasali.
- Nowe zdarzenie w podsumowaniu wymaga tekstu w `TurnSummary._text_from_player` i `_text_to_player`; jeśli powstaje w turze gracza, także wpisu w `PLAYER_TURN_KINDS` (inaczej zniknie przy czyszczeniu); jeśli ma być widoczne między NPC, wpisu w `WORLD_KINDS` i tekstu w `_world_text`.
- Test z całymi turami, który bada więzi albo zaufanie, wyłącza inicjatywę NPC przez `set_ai_override` (wzór: `NoDiplomacyAI` w `test_diplomacy_manager.gd`).

## Etap 7a: uderzenia i okupacja

- w wojnie uderzają obie strony przez jedną bramkę `WarManager.attack_block_reason(war, striker_id, province_id, state)`; `War.last_strike_turn` i `resting_until` są osobne dla każdej strony, a stanu `OCCUPYING` nie ma.
- Zdobycze napastnika są w `contested_provinces`, obrońcy w `counter_provinces`; czytaj je przez `provinces_occupied_by` i `occupier_id`, bo surowe listy mogą być nieaktualne.
- Okupuje najwyżej jedna strona: wynika to z powodu `own_land_first` i z `drop_lost_occupations` przed każdym uderzeniem, więc nowa droga zajęcia prowincji musi przejść przez `attack_province`.
- O pokoju i nagrodzie decyduje to, kto okupuje albo anektował (`taker_id`), nie `attacker_id` (bez aneksji nadal liczą się role); w `_npc_offer_peace` okupant proponuje pierwszy.
- `battles_won` i `battles_lost` to bitwy wygrane przez napastnika i przez obrońcę, bez względu na to, kto uderzał.
- W zdarzeniach `occupied`, `recaptured` i `annexed` `from_id` traci, a `to_id` zyskuje.
- Test z całymi turami, który nie bada bitew, wyłącza je przez `should_attack_in_war` w podstawionym `AIManager`.

## Etap 7b: wsparcie i koalicje

- szansę bitwy liczy tylko `WarManager.win_chance`, razem ze wsparciem (`SupportManager.support_strength`); nie licz jej z samego `compute_army_strength`.
- Kto komu pomaga, zapisuje `War` (`ally_supporters` zawsze po stronie obrońcy, `coalition_supporters` członek → strona); czytaj przez `SupportManager.supporters`.
- Sojusznik pomaga tylko na własnej ziemi obrońcy, koalicja wszędzie.
- Każda nowa droga wypowiedzenia wojny musi przejść przez `declare_war` (wzywa sojuszników i koalicję), zakończenia przez `_end_war`, zerwania sojuszu przez `break_alliance`, a wyjścia z koalicji przez `CoalitionManager.leave` albo `on_defeat`; tam kończy się wsparcie i znikają wezwania.
- Wspierający nie jest stroną wojny (`War.has_side`), dostaje +1 zmęczenia na turę za każdą wspieraną wojnę zamiast odpoczywać i odpada przy `SupportManager.WEARINESS_LIMIT` (60; to nie `is_exhausted`, czyli 81 w środku osi D, a przy jej krańcach inaczej).
- `SupportManager.forecast` tworzy tymczasową `War` do oceny przed wypowiedzeniem: nigdy nie dodawaj jej do `active_wars`.
- Tymczasową `War` z `forecast` twórz osobno dla każdego casus belli, bo odejmuje jego koszt (`War.unpaid_prestige`, zero w prawdziwej wojnie); premia `CB_BONUS` wzmacnia tylko napastnika (`war.attacker_id`), w ataku i w obronie zajętej ziemi, więc szansa zależy od powodu.
- Casus belli NPC wybiera tylko `AIManager.choose_casus_belli`, wspólnie dla oceny szansy i wypowiedzenia.
- Zgody NPC (`accepts_support_call`, `accepts_coalition`) nie mogą losować, bo UI pokazuje je z góry.
- Koalicja ma jedną bramkę `CoalitionManager.block_reason`; na jeden cel przypada najwyżej jedna koalicja, a cel nigdy nie jest członkiem; nic nie powstaje samo.
- Powód daje `reason` (wojna zaczepna, `Religion.offensive_annexation_turn` przez `ANNEXATION_MEMORY_TURNS` tur razem z turą aneksji, `condemned_until`).
- Zmęczony zwołuje tylko przeciw religii, z którą sam walczy (`tired`), a zmęczonego członka, który sam walczy z celem, nikt nie wzywa z tytułu koalicji do wojen innych członków.
- Nowa koalicja i dołączenie do niej włączają pomoc tylko w wojnach z jej celem (`start_coalition_support`).
- Skutki odmowy, wyjścia i zerwania sojuszu dla UI liczą `SupportManager.lost_support` (wojny, w których religia przestanie pomagać), `lost_helpers` (kto przestanie pomagać jej) i `dropped_calls` (które inne wezwania znikną).
- Kod `opposed` nie pozwala na sojusz ani patronat, gdy jedna z religii wspiera wroga drugiej w wojnie albo należy do koalicji przeciw niej.
- `pending_support_calls` bez odpowiedzi przy End Turn to odmowa, `pending_coalition_invites` nie; ważność przed pokazaniem sprawdzają `is_call_valid` i `is_invite_valid`.
- Zaproszenie wygasa razem z powodem koalicji, także gdy ona już działa.
- Jeśli w międzyczasie koalicję zwołał ktoś inny, zaproszenie zostaje ważne, o ile zapraszający do niej należy.
- Klęska którejkolwiek strony wojny usuwa wezwanie bez kary.
- Religia pokonana zawiera tylko biały pokój i nie bierze ziemi: czytaj `WarManager.claimable_provinces`, nie `provinces_occupied_by`, gdy chodzi o aneksję.
- Zdarzenie o trzech religiach używa pola `third_id` i potrzebuje też tekstu w `TurnSummary._text_with_player`.
- Zdarzenia z `VictoryManager.check` należą do zakończonej tury: `check` działa po `advance_turn()`, więc `process_turn` cofa im `turn` o 1; nowe zdarzenie zapisane po `advance_turn()` poza `check` też tego wymaga, inaczej rodzaj z `PLAYER_TURN_KINDS` wróci w następnym podsumowaniu.
- Test z całymi turami, w którym NPC ma wypowiedzieć wojnę, musi dać mu szansę co najmniej `AI_WAR_MIN_WIN_CHANCE`.

## Etap 8a: cechy religii

- stałe cechy religii (`Religion.trait_id`) liczy wyłącznie `TraitManager`; reguły w innych managerach pytają go o premię albo mnożnik, a nie o identyfikator religii, więc prognozy (`win_chance`, `next_tension`, `preview_shift`, `mission_limit`, `pressure_per_turn`) uwzględniają cechy same.
- skutki krańców doktryny (od 65 i do 35 włącznie) liczy wyłącznie `DoctrineEffects` i mnożą się z cechami. Zmęczenie strony wojny to `WarManager.weariness_per_turn`, nie sama stała; `pressure_per_turn` potrzebuje też religii wysyłającej. Religie startują na krańcach, więc test innej reguły ustawia osie na 50 albo liczy z mnożnika;
- Tekst w UI nie może cytować samej stałej, którą zmienia cecha albo doktryna: limit misji to `mission_limit`, presja kaznodziejów `pressure_per_turn`, premia patrona `vassal_prestige`.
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

## Etap 9b-2: własne zwycięstwa

- Siedem własnych zwycięstw idzie przez `VICTORY_COUNTERS` i jedną stałą `UNIQUE_VICTORY_TURNS_REQUIRED` (10 tur). Warunki to ziemia (wymienione prowincje i łączna liczba), u części religii także osie, prestiż albo frakcje; wygrana wojna ani liczba wasali nic nie dają.
- Religia z patronem nie nalicza własnego zwycięstwa; po odejściu od patrona zaczyna od zera.
- Warunki siedmiu własnych zwycięstw stoją w `VictoryManager.UNIQUE_GOALS`, a `goal_gaps` mówi, czego brakuje; liczy tym licznik i samouczek. Zmiana warunku to wpis w tabeli (nowy rodzaj warunku także w `goal_gaps`, `victory_rule` i `TutorialTexts.missing_text`).
- Islam zaczyna w Arabii Północnej, Mezopotamia należy do Zoroastryzmu. Test, który potrzebuje dawnego układu, woła `tests/old_start.gd`.
- Po zmianie liczb albo zachowania NPC zmierz balans: `python3 tools/balance/measure.py passive pious builder both active goal` (350 partii na tryb, około minuty każdy). Cele są w specu 23, „9b-2: zgrubne strojenie”, ostatni pomiar w „Etap 9d-2”. Ziarno wyznacza całą partię: ten sam kod daje ten sam odcisk, a losowość w silniku musi pochodzić z `AIManager.rng` albo globalnego `randf()`, nigdy z `randomize()`. Pomiar odniesienia: spec 23, „Pomiar odniesienia do etapu 11”. Po zmianie zasad wynik nadal waha się o ok. 2,5 punktu procentowego, więc wariantów różniących się o mniej nie porównuj bez `--seeds 100`; medianę blisko granicy celu rozstrzygaj na `--seeds 200` (waha się o kilka tur).

## Etap 9d-1: własne ziemie

- `LandManager` ma wszystkie liczby i zasady: wzrost wiernych, limit, straty w bitwach, świątynie i zaufanie za wspólną wojnę. UI niczego nie liczy samo.
- Zmianę liczby wiernych pokazuj przez `LandManager.forecast_change`, nie `growth_per_turn`: odpływ (frakcja w fazie 2) działa przed wzrostem.
- `Province.base_population` ustawia `ProvinceLoader`; prowincja bez tej wartości nie rośnie (także w testach, które tworzą `Province` ręcznie).
- Straty rozlicza `WarManager.attack_province` przed zmianą stanu bitwy, bo pomagający i ich udział zależą od właściciela i okupacji.
- `Province.change_owner` zabiera świątynię i budowę i zwraca `true`, gdy było co stracić; wołający zapisuje to przez `record_temple_lost`.
- Hegemonia porównuje `LandManager.renown` (prestiż i koszt świątyń). Siła armii, własne zwycięstwo Zachodu i ranking po limicie tur liczą sam prestiż.
- NPC budują tylko w pokoju i z zapasem (`AIManager.choose_temple_province`); gracz może budować zawsze. Test, który liczy prestiż NPC po `process_turn`, musi wyłączyć `should_build_temple`.

## Etap 9d-2: kataklizmy i modlitwa

- `DisasterManager` ma liczby i przebieg kataklizmów, `PrayerManager` bramki, szansę, skutki i łaski. Rzut i UI biorą szansę z tej samej metody `chance`, a liczbę przywróconych z `restorable` (nie przekracza limitu wiernych).
- Głód i zaraza: pierwszy ubytek w turze wybuchu, razem `LASTING_TURNS`; gracz może się modlić po każdym poza ostatnim. Po trzęsieniu stan `disaster` trwa jeszcze `EARTHQUAKE_PRAYER_TURNS` tur tylko po to, żeby dało się modlić.
- Kataklizm należy do prowincji, nie do właściciela: `change_owner` go nie kasuje.
- Losowanie idzie przez `AIManager` (`should_strike_disaster`, `should_pray_grace`). Test na wiele tur, który liczy wiernych albo prestiż, musi je wyłączyć (`CalmAI`); przez pierwsze `QUIET_TURNS` tur kataklizmów i tak nie ma.
- Politeizm to `religious_family == "pagan"`. Schizma nie dziedziczy licznika niewysłuchanych ani łaski.
- Zdarzenia `prayer_heard`/`prayer_unheard` powstają tylko dla gracza. Z modlitw NPC gracz widzi tylko siłę przeciwnika w swojej wojnie (`grace_granted`); wymodlonej, zanim wojna z nim wybuchła, nie widać.

## Etap 9e: kultura pogan i święto

- `CultureManager` ma liczby i zasady: kto ma kulturę (`religious_family == "pagan"`, także schizmy), siłę ze składnikami (`strength`), przyrost (`gain_per_turn`), powód zatrzymania (`stop_reason`) i święto. Rozliczenie, AI i UI liczą tymi samymi metodami.
- Pogańska religia nie wysyła kaznodziejów (`PreacherManager.block_reason` = "culture") i nie dodaje biernej presji: jej przyrost liczy `_apply_passive_pressure` przez `gain_per_turn`, raz na parę prowincja–religia, ze wszystkich sąsiednich prowincji razem.
- Do 50 przyrost idzie w pełnym tempie, nadwyżka w `OVER_CAP_RATE`. `stop_reason` ("no_border", "no_believers", "war", "alliance", "early" i inne) zatrzymuje tylko część powyżej 50 i wtedy `PreacherManager` pozwala presji opadać. Święty Ogień zatrzymuje przyrost, ale nie podtrzymuje ani nie zrzuca presji.
- Przez `NPC_GRACE_TURNS` tur kultura NPC zatrzymuje się na ziemiach gracza na 50 (`stop_reason` = "early"), chyba że gracz sprowokował tę religię (`provoked_by_player`). Ziem NPC, kultury gracza i samych świąt to nie dotyczy.
- Zdarzenie `converted` z kultury ma `third_id == CONVERSION_TAG`; o kulturze decyduje religia, która wygrała, nie to, skąd przyszła presja.
- Święto to `Province.festival_until`; `change_owner` je kasuje, jedno naraz w religii. NPC wybiera prowincję w `AIManager.choose_feast_province`, los w `should_feast`. Test, który po `process_turn` sprawdza prestiż, presję albo listę zdarzeń, musi wyłączyć `should_feast`.

## Etap 9c-1: gra tłumaczy, co się dzieje

- Nazwy czynności zależą od religii, która działa (`scripts/ui/ActionNames.gd`, jedyne miejsce z tabelą). Nowa czynność albo nowy tekst z nazwą czynności idzie przez `ActionNames` z identyfikatorem działającej religii; nie wpisuj nazwy na stałe. `SchismManager` bierze stąd „Schizma” / „Rozłam” do nazwy nowej religii: to świadomy i jedyny wyjątek od reguły, że silnik nie sięga do `scripts/ui/`, bo `ActionNames` to czysta tabela bez scen i stanu.
- W kodzie zostają identyfikatory `missionaries`, `council` i `interdict`; w grze to „Wymiana posłów” (nie „misjonarze”) i nazwy z tabeli.
- Jednorazową zmianę zaufania rób przez `RelationState.change_trust(delta, powód, kto, tura)`: zwraca faktyczną zmianę po obcięciu i zapamiętuje ją dla okna Świat (zmiana o 0 niczego nie zapisuje). Nowy powód wymaga wpisu w `DiplomacyTexts.TRUST_REASONS`. Dryf i zaufanie za wspólną wojnę zapisują `theological_trust` bez niej.
- Siłę armii poza konkretną bitwą bierz tylko z `WarManager.army_breakdown` (składniki sumują się do `total`); liczy z tych samych czynników co `compute_army_strength`, więc nowy mnożnik dodaj w `_army_factors` i `_army_power`.
- Czy przesunięcie doktryny drażni frakcję, mówi `TurnManager.raises_tension`, wspólnie dla rozliczenia i karty frakcji.
- Ostrzeżenia o porażce i limicie tur czytają `VictoryManager.defeat_countdowns`, `turns_to_limit` i `rank_of`; liczby tur muszą zgadzać się z tym, kiedy `check` kończy grę. `defeat_countdowns` podaje tylko najbliższą porażkę i pomija te, które wypadłyby po limicie tur. Nowy licznik porażki w `DEFEAT_COUNTERS` wymaga też tekstu w `AlertBar._refresh_defeat` (totalnej schizmy tam nie ma, bo jej odliczanie jest niepewne).

## Etap 9f: pomoc przy kataklizmie

- `AidManager` ma liczby, bramkę (`block_reason`), skąd idą ludzie (`source`) i skutek po obcięciu (`effect`); `send`, NPC i UI liczą tymi samymi metodami. Suma wiernych świata się nie zmienia, a pomoc może przekroczyć limit wzrostu prowincji.
- Kto pomógł, pamięta `Province.aided_by` (religia → prowincja, z której przyszli); zeruje je początek i koniec kataklizmu, a zmiana właściciela nie.
- NPC: warunek w `AIManager.wants_to_aid`, los w `should_send_aid`. Pomoc nie jest atakiem, więc nie znosi ochrony początku gry.

## Historia planów 13–22

Opisy z chwili wdrożenia, miejscami uzupełnione o późniejsze zmiany. Gdy coś kłóci się z etapami wyżej, obowiązują etapy. Plan 12 to podstawowe warunki zwycięstwa i porażki (`docs/superpowers/specs/12-victory-conditions-design.md`).

- Plan 13 (`docs/superpowers/specs/13-victory-extensions-design.md`) rozszerza Plan 12 o D3 schizma totalna (3 frakcje w fazie 3 przez 2 tury) i 3 unikalne warunki wygranej: Reformacja Apostolska (Chrześcijaństwo Zachodnie), Dharmiczna Trwałość (Hinduizm), Środkowa Droga Globalna (Buddyzm).
- Plan 14 (`docs/superpowers/specs/14-coptic-citadel-design.md`) dodaje unikalny warunek "Cytadela Pustelnicza" dla Koptyjskiego Kościoła + 4 nowe prowincje (aleksandria, abisynia, libia, karthago).
- Plan 15 (`docs/superpowers/specs/15-ghost-edges-cleanup-design.md`) zamyka 3 pozostałe ghost edges przez dodanie prowincji jemen, italia_polnocna, tracja.
- Plan 16 (`docs/superpowers/specs/16-arabian-submission-design.md`) dodaje unikalny warunek "Przyjęcie Islamu" dla Religii Arabskich (doktrynalna mimikra profilu islamskiego: A≥65, B≥60, C≤35, D≥70 + mekka + 3 frakcje, przez 15 tur).
- Plan 17 (`docs/superpowers/specs/17-slavic-sacred-groves-design.md`) dodaje 7 prowincji Slavic heartland (arkona, gnieszno, morawy, panonia, gardariki, nowogrod, kijow) i unikalny warunek "Ziemia Świętych Gajów" dla Religii Słowiańskich (warunki od etapu 9b-2 inne, zob. niżej) — mapa ma teraz 26 prowincji.
- Plan 18 (`docs/superpowers/specs/18-npc-doctrine-ai-design.md`) — pierwsza implementacja AI: NPC religie dispatchują scholarów i auto-resolve ideas via faction-weighted heuristic.
- Nowa klasa `AIManager` (stateless, RefCounted, RNG injection dla testów).
- `TurnManager` ma `set_ai_override` setter dla test isolation.
- Plan 19 (`docs/superpowers/specs/19-war-ai-attack-design.md`) — pierwsza war AI: NPC atakujący wykonują `attack_province` per turn (cel musi graniczyć z atakującym — sąsiedztwo jest wymagane od spec 23; od etapu 7a uderza też obrońca, a odbicie własnej prowincji nie wymaga granicy).
- Plan 20 (`docs/superpowers/specs/20-war-ai-declare-peace-design.md`) — NPC proaktywnie deklarują wojny (tension >= 70 + pełne guards, od etapu 7b także szansa co najmniej `AI_WAR_MIN_WIN_CHANCE` w najlepszym ataku) i oferują pokój kontekstowo (attacker: contested OR weariness > 70; defender: weariness > 60; od etapu 7a okupant, także obrońca, żąda aneksji od razu i proponuje pierwszy).
- NPC rozstrzyga swoje klęski od spec 23 (`TurnManager._npc_resolve_defeats`); smart CB + forced_council — Plan 21+.
- Plan 21 (`docs/superpowers/specs/21-trust-bootstrap-design.md`) — bootstrap `theological_trust` przez asymetryczny drift do per-pair `affinity` (3-tier: same=35, related=20, cross=5, Iranian-bridge model).
- Religia ma nowe pole `religious_family` (4 rodziny: abrahamic, iranian, dharmic, pagan).
- Drift zaufania: +0.5/turn, aplikowany w `_process_diplomacy`.
- Bootstrap odblokowuje misjonarzy (>30) organicznie po ~70 turach dla same-family; suzerainty i sobór wymagają zaufania >40, a od etapu 6b (spec 23) NPC inicjują je same.
- Plan 22 (`docs/superpowers/specs/22-economic-cooperation-bootstrap-design.md`) — bootstrap `economic_cooperation` przez asymetryczny drift do per-pair geographic affinity (3-tier z liczby par sąsiadujących prowincji: strong border 3+ → 30, limited 1-2 → 15, no contact → 5).
- Drift współpracy gospodarczej: +0.5/turn, aplikowany w `_process_diplomacy` **wewnątrz war guard** (różnica od Plan 21 trust drift, który pozostaje poza war guard — handel rozpada się podczas wojny, dogmat nie).
- Bootstrap aktywuje econ-path do alliance threshold (60) jako realny budżet (po suzerainty: 30+20=50), a od etapu 6b (spec 23) sojusz mogą zawrzeć także same NPC.
