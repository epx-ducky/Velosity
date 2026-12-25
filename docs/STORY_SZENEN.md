# Szenen neben der Strecke: Grundsystem

Probeszene: `scripts/story/scenes/k3_umbau.gd`. Start: `scenes/story_scene.tscn -- --teil=k3_umbau`.

## Eine Szene
`extends Szene`, dann `baue()` (Ort, Menschen, Dinge) und `spiel()` (Ablauf mit `await`). Ergebnis in `ergebnis`, es landet im Spielstand.
- `beim(taten, saetze, stups, ziel)`: Gespräch läuft, während der Spieler etwas tut, und stockt, wenn er aufhört. `stups` kommt nach 13 Sekunden Nichtstun.
- `Tat.selbst = true`: Die Szene schaltet `aktiv` selbst, `beim` lässt die Finger davon.
- `woanders`, `dunkel`, `hell`: Ortswechsel nur im Schwarzen, damit in der Brille nichts springt.

## Handgriffe (`scripts/story/buehne/taten.gd`)
`Dreh` (Schraube, Schlüssel, Ratsche), `Zug` (Hebel, Schnur, Pumpe), `Ding` und `Platz` (tragen, ablegen), `Wisch`, `Klopf`, `Knopf`. Brille und Maus laufen über dieselbe `Hand`: am Rechner führt die Maus sie bei gehaltener linker Taste.

## Orte und Menschen
- `tools/orte.py -- --ort=werkstatt --proben=64 --groesse=2048` baut Netz und gebackenes Licht (Blender als Python-Modul). `--ort=dinge` baut die beweglichen Teile, `Ort.teil("ratsche")` holt eins. Am Rechner leuchtet das Hauptlicht echt, auf der Quest kommt es aus `_haupt.webp`.
- Orte im Freien (`wand`): `HIMMEL` gibt Tageslicht und Nebel, Teile mit `eigen="fern"` bleiben ohne gebackenes Licht, `EXTRA["baeume"]`, `["gras"]` und `["zaun"]` setzt `Ort` in Godot dazu.
- `Auto.new(stufe, licht)` stellt das GT3 aus dem Rennen in die Szene. `zerdruecken(punkt, normale)` fährt es gegen eine Mauer, `lenkrad`, `gurte`, `schloss`, `koerper` sind lösbar, `aus()` nimmt den Strom weg. Im Gebackenen steht nur ein Schattenkörper.
- `tools/menschen.py -- --daten=<MakeHuman-Daten>` baut die Figuren. `Mensch`: `take`, `look_to`, `mood`, `reach`, `walk`, `say`.

- Orte: `werkstatt`, `wand`, `feuer`, `transporter`, `halle`, `zimmer`, `box`, `kartplatz`. Mit `art="sonne"` wird eine Lampe zur tiefen Sonne, `HIMMEL["bild"]` nennt einen Eintrag aus `data/licht.json` für den Himmel (die Kartbahn am Abend nimmt `augustabend`).
- `AltesKart.new(farbe, nummer)`: `fahr(punkte, tempo, anhalten, ab)` fährt eine Kurve ab, `fahrer(mensch)` setzt jemanden hinein, `lenkt(mensch)` legt die Hände ans Rad. Die Achse des Lenkrads ist lokal Y.
- `Mensch.helm(netz, masse)` setzt einen Helm auf und blendet die Haare aus, `null` nimmt ihn ab.
- `Band` in `k6_box.gd` ist Noras Lenkradband. Das Finale und `e2_kart` laden es von dort.

## Ende 2: nicht da sein
`Hand.geist` lässt die Hände durch alles hindurch, `Hand.durchsichtig(0.4)` macht sie blass. `Leer` in `e2_box.gd` ist ein Griff ins Leere: Er zählt mit, bewirkt aber nichts. Jede Stelle geht nach einer Frist auch ohne den Spieler weiter.

## Am Bildschirm
Was am Kopf hängt (die Stoppuhr in `e1_zaun.gd`), lässt sich mit der Maus nicht anzielen. `Krone.griff(null)` meldet deshalb die Blickmitte.

## Tests
`scenes/story_scene.tscn --fixed-fps 60 -- --teil=<id> --test=szene` und dazu
- `--auto`: Selbstlauf, `--bilder=5` legt alle 5 Sekunden ein Bild nach `/tmp/b`
- `--robot=maus`: bedient die Szene über Mausweg und Taste
- `--brille --robot=brille`: über Lage und Grifftaste eines simulierten Controllers

- `--kopf=ja` oder `--kopf=nein`: antwortet auf Fragen mit Nicken oder Kopfschütteln
- `--rendering-method gl_compatibility` vor der Szene und `--quest` dahinter zeigen die Grafik der Quest
- `--ab=<s>`, `--ordner=<pfad>` und `--duenn` (weniger Wald, keine Kantenglättung) machen Bilderläufe im Freien auf Softwaregrafik erträglich

PASS heißt: Die Szene kommt bis zum Ende. Auf einer echten Brille lief sie noch nicht.

Falle in GDScript: Steht in einer Zeile `if a: x; if b: y` und darunter `else:`, gehört das `else` zum zweiten `if`.
