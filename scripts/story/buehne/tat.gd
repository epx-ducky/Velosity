class_name Tat extends Node3D
## Etwas, das der Spieler mit der Hand tut. Der Spieler (Spieler) sucht die nächste Tat, die Hand greift zu, solange gedrückt ist läuft halte().
## Brille und Maus nutzen denselben Weg: Am Bildschirm bewegt die Maus eine gedachte Hand.

signal fertig
signal schritt(wert: float) ## bei jedem Fortschritt
signal gegriffen
signal losgelassen

var aktiv := false: set = _set_aktiv ## nur aktive Taten sind zu greifen
var wert := 0.0 ## Fortschritt 0 bis 1
var getan := false
var weite := 0.16 ## Greifweite in der Brille, m
var fern := 2.1 ## Greifweite am Bildschirm vom Auge
var hinweis := "" ## kurzer Text am Bildschirm und in der Brille, wie es geht
var hand: Hand = null ## hält gerade
var fest := true ## Bildschirm: Blick steht still, solange gehalten wird
var griff_form := 0.75 ## wie weit sich die Finger schließen
var stumm := false ## kein Leuchtpunkt
var punkt: MeshInstance3D
func _enter_tree() -> void: add_to_group("tat")
var dauer := false ## wird lange festgehalten, bis die Szene weitergeht
var selbst := false ## beim() lässt aktiv in Ruhe, die Szene schaltet selbst
var wahl := false ## Nebensache, muss nicht getan werden


func _set_aktiv(a: bool) -> void: aktiv = a; if not a and hand: hand.lass()
## Wo die Hand zufasst, im Weltraum. -z = Finger, -y = Handfläche
func griff(_h: Hand) -> Transform3D: return global_transform
func nimm(_h: Hand) -> void: pass
func halte(_h: Hand, _delta: float) -> void: pass
func lass(_h: Hand) -> void: pass
## Wohin die Hand sichtbar gehört, während sie hält
func sitz(h: Hand) -> Transform3D: return griff(h)
## Selbstlauf für Tests: Lage der Hand nach t Sekunden seit dem Zugreifen
func probe(_t: float) -> Vector3: return griff(null).origin


func weiter(w: float) -> void:
	w = clampf(w, 0.0, 1.0); if absf(w - wert) < 0.0001: return
	if w > wert: Szene.fleiss = 1.0
	wert = w; schritt.emit(wert)
	if wert >= 0.999 and not getan: getan = true; fertig.emit()


func neu() -> void: wert = 0.0; getan = false


static func ton(an: Node, n: String, db := 0.0, hoehe := 1.0) -> void:
	var st := StoryTalk.sound(n); if st == null or not an.is_inside_tree(): return
	var p := AudioStreamPlayer3D.new(); p.stream = st; p.volume_db = db; p.pitch_scale = hoehe * randf_range(0.95, 1.05); p.bus = "Effekte"; p.unit_size = 3.0; an.add_child(p); p.play(); p.finished.connect(p.queue_free)
