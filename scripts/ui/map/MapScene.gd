class_name MapScene
extends RefCounted

# Jedna scenka z ludzikami na mapie. Same dane: tworzy je MapScenes, rysuje MapPeopleLayer.

const PEACE_KINDS: Array[String] = ["farmer", "shepherd", "caravan", "monk", "boat"]

var kind: String = ""			# jeden z PEACE_KINDS | battle | camp | garrison | feast | preacher | missionary
var province_id: String = ""	# tę prowincję otwiera kliknięcie
var at := Vector2.ZERO			# punkt mapy
var goal := Vector2.ZERO		# missionary: miasto, do którego idzie z miasta at
var religion_id: String = ""	# czyje to ludziki; w bitwie strona po lewej
var other_id: String = ""		# w bitwie strona po prawej, u nauczających słuchacze
var helpers: Array[String] = []			# wspierający stronę po lewej
var other_helpers: Array[String] = []	# wspierający stronę po prawej
var converted: int = 0			# preacher: ilu słuchaczy ma już kolor kaznodziei
var description: String = ""
var refused: bool = false		# missionary: gospodarze odprawili poselstwo
var started: float = 0.0		# missionary: czas wyjścia i powrotu według zegara warstwy; −1 = jeszcze nie wraca
var leaving: float = -1.0
var sea: PackedByteArray = []	# missionary: czy dany odcinek drogi pokonuje łodzią
var slot: int = 0				# missionary: miejsce przy mieście celu, gdy poselstw jest kilka
var phase: float = 0.0			# przesunięcie animacji, żeby scenki nie ruszały się równo

# Scenki pokojowe widać dopiero z bliska.
func is_peaceful() -> bool:
	return kind in PEACE_KINDS
