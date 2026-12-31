class_name MapScene
extends RefCounted

# Jedna scenka z ludzikami na mapie. Same dane: tworzy je MapScenes, rysuje MapPeopleLayer.

const TRAVELLING_KINDS: Array[String] = ["missionary", "aid"]	# idą z miasta at do miasta goal
const PEACE_KINDS: Array[String] = ["farmer", "shepherd", "caravan", "monk", "boat"]

var kind: String = ""			# jeden z PEACE_KINDS | battle | camp | garrison | feast | preacher | missionary | aid
var province_id: String = ""	# tę prowincję otwiera kliknięcie
var at := Vector2.ZERO			# punkt mapy
var goal := Vector2.ZERO		# wędrujące: miasto, do którego idą z miasta at
var religion_id: String = ""	# czyje to ludziki; w bitwie strona po lewej
var other_id: String = ""		# w bitwie strona po prawej, u nauczających słuchacze
var helpers: Array[String] = []			# wspierający stronę po lewej
var other_helpers: Array[String] = []	# wspierający stronę po prawej
var converted: int = 0			# preacher: ilu słuchaczy ma już kolor kaznodziei
var description: String = ""
var refused: bool = false		# missionary: gospodarze odprawili poselstwo
var started: float = 0.0		# wędrujące: czas wyjścia i powrotu (pomoc: zniknięcia) według zegara warstwy; −1 = jeszcze nie
var leaving: float = -1.0
var sea: PackedByteArray = []	# wędrujące: czy dany odcinek drogi pokonuje łodzią
var slot: int = 0				# wędrujące: miejsce przy mieście celu, gdy grup jest kilka
var phase: float = 0.0			# przesunięcie animacji, żeby scenki nie ruszały się równo

func is_travelling() -> bool:
	return kind in TRAVELLING_KINDS

# Scenki pokojowe widać dopiero z bliska.
func is_peaceful() -> bool:
	return kind in PEACE_KINDS
