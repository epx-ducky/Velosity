extends Node
## Streckenwechsel im Menü lädt das Spiel mit der neuen Strecke und wieder zurück: -- --novr --day --solo --test=switch
var main: Node3D
static var step := 0
static var bad := 0


func _ready() -> void:
	var want: String = ["monte_velora", "porto_lumen", "monte_velora"][step]; var t: Track = main.track; var good: bool = t.info.id == want and absf(main.car.position.y - t.point(main.car.s, main.car.x).y) < 0.5
	print("%s %s geladen, %d m, eigenes Licht %s" % ["OK    " if good else "FEHLER", t.info.name, t.length, t.info.licht]); bad += int(not good); step += 1; await get_tree().process_frame
	if step == 3: print("STRECKENWECHSEL ", "FEHLER" if bad else "OK"); get_tree().quit(bad); return
	var to: Dictionary = TrackInfo.find(["monte_velora", "porto_lumen", "monte_velora"][step]); Prefs.put("strecke", to.id); main.menu._switch(to)
