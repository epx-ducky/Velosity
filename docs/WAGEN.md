# Fahrzeugklassen: Formel 1, GT3, Formel 2

Eine Szene hat genau eine Klasse. Sie wird vor dem Laden der Rennszene gewählt:

```gdscript
Wagen.waehle("gt3", {"stufe": 2})          # die ersten zwei Umbauten sind eingebaut
Wagen.waehle("gt3", {"teile": ["motor"]})  # genau diese Teile
Wagen.waehle("f1")                         # zurück, auch vor dem Kart
```

Zum Ausprobieren auf der Kommandozeile: `--wagen=gt3 --stufe=0`, `--wagen=f2`.
Alle Zahlen stehen in `data/wagen/<id>.json`, was fehlt, kommt aus `f1.json`.

## Umbauten des GT3 (Reihenfolge von `stufe`)

Gemessen mit dem Autopiloten auf Monte Velora, zweite Runde:

| Stufe | dazu | Folge | Runde |
|---|---|---|---|
| 0 | nichts | qualmt, setzt aus, zieht zur Seite, Bremse wird heiß und lässt nach | 1:52,2 |
| 1 | `bremsen` | hält auf Dauer | 1:52,1 |
| 2 | `motor` | 276 statt 254 km/h, keine Aussetzer | 1:48,3 |
| 3 | `kuehler` | Wasser 93 statt 125 Grad, kein Qualm | 1:47,9 |
| 4 | `fahrwerk` | läuft geradeaus, mehr Halt | 1:45,0 |
| 5 | `fluegel` | mehr Abtrieb | 1:42,5 |
| 6 | `lack` | neuer Teamlack | 1:42,5 |
| 7 | `gewicht` | leichter, schaltet schneller | 1:40,6 |

Formel 2 auf derselben Strecke: 1:28,2.

## Eingriffe für die Regie

- `Vehicle.brake_k`: Bremskraft, 1 normal, 0 Ausfall. `rival.power_k`: Motorleistung eines Gegners.
- `Vehicle.nass` 0 bis 1 (statisch, danach zurücksetzen): weniger Halt für alle, Reifen `regen` verlieren am wenigsten. `car.regen` 0 bis 1: Tropfen, Wischer, Ton.
- `car.care` (`scripts/zustand.gd`): `rauch`, `wasser`, `heiss`. `car.sound.fehlzuendung()`.
- `rival.tail.power(x)`: Lichthof der Rücklichter. Fahrer mit `"team": true` tragen den Lack des eigenen Teams.
- `stoss` in der Wagendatei überschreibt Zahlen aus `data/physics.json`. Der GT3 dreht sich nach einem Stoß weniger weit als ein Formelauto.

## Modelle neu bauen

`tools/build_gt3.py` (Blender als Python-Modul, bpy 4.5), `tools/paint_gt3.py [lack|alt|gegner]`, `tools/paint_f2.py [--gegner]`,
danach die Quest-Gegner: `sh tools/run.sh --headless --xr-mode off -s tools/build_quest.gd -- --nur=gt3|f2`.

## Tests

- `--solo --autopilot --test=klasse --wagen=gt3 --stufe=0`: Messwerte und zwei Runden
- `--test=wagen_fahrt --wagen=gt3 --gegner --regen --sicht=cockpit|aussen|heck`: Bild in voller Fahrt nach `build/fahrt`
- `--test=crash`, `--test=human`, `--test=vr` laufen mit jeder Klasse
- Bekannt: `dodge` und `rear` haben in allen drei Klassen fehlschlagende Fälle. Noch nie in einer echten Brille gefahren.
