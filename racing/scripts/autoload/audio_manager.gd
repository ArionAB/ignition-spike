extends Node
## Singleton pentru sunete. Deocamdata doar API-ul — nu avem inca assets audio.
## Cand adaugam .ogg-uri: le incarcam aici intr-un dictionar si le redam
## printr-un pool de AudioStreamPlayer (mai multe sunete simultan fara taieri).
## Codul de joc apeleaza deja play_sfx(), deci audio-ul se "aprinde" doar de aici.

func play_sfx(_sfx_name: StringName, _pitch: float = 1.0) -> void:
	# TODO: reda sunetul cand avem assets.
	pass
