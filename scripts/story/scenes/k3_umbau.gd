extends Szene
func baue() -> void:
	ort = Ort.new("werkstatt", ctx.quest); add_child(ort); sp.stell(Vector3(.75, 0, -2.75), PI, 1.66); mensch("elias", ort.punkt("elias"), PI * 1.2, "stand"); mensch("mila", Vector3(1.9, 0, .6), PI * .4, "arme")
func spiel() -> void: ui.darkness = 0.0; await warte(999.0)
