# Velosity

VR-Rennspiel für die Meta Quest 2 und PC, gebaut mit Godot 4.8. Erster Stand: eine Formel-Strecke, ein Auto, freies Fahren gegen die Uhr.

![Start im Cockpit](docs/screenshots/pc_01_start_cockpit.jpg)

**Monte Velora Ring** (fiktiv): 4,56 km, 13 Kurven, 35 m Höhenunterschied, bis 6,5 % Steigung.

## Starten am Mac (Apple Silicon)

```bash
sh tools/setup.sh
```
```bash
sh tools/run.sh --headless --import
```
```bash
sh tools/run.sh --xr-mode off
```

`setup.sh` lädt Godot und das OpenXR-Plugin nur in den Projektordner. Für das Quest-Profil am Mac: `sh tools/run.sh --xr-mode off --rendering-method gl_compatibility -- --quest`. Mit `-- --autopilot` fährt das Auto selbst.

## Steuerung

| | Quest Touch | Tastatur | Gamepad |
|---|---|---|---|
| Gas / Bremse (im Stand: rückwärts) | rechter / linker Trigger | W / S oder Pfeile | RT / LT |
| Lenken | Thumbstick, links oder rechts | A / D oder Pfeile | linker Stick |
| Zurück auf die Strecke (Runde ungültig) | A | R | |
| Neustart in der Startaufstellung | B | Rücktaste | |
| Sitzposition zentrieren | X | | |
| Autopilot an / aus | Y | P | |
| Kamera: Cockpit, Verfolger, Fernsehen | | C | |

Ein Lenkrad ist noch nicht eingebunden. Rundenzeit, Tempo und Gang stehen auf dem Lenkraddisplay.

## Grafikprofile

| | Quest 2 | PC |
|---|---|---|
| Renderer | Compatibility | Mobile |
| Licht | gebacken (Bodenkarte und Eckpunkte) | Echtzeitschatten bis 260 m, danach gebacken |
| Extras | Foveation Stufe 3, dynamisch | Normalmaps, Grasbüschel, Glow, dichtere Bäume |

**DLSS:** Läuft auf der Quest 2 nicht. Es braucht einen PC mit NVIDIA-RTX-Karte und ist hier nicht eingebaut.

## Auf die Quest 2 bringen

1. Entwicklermodus in der Meta-Horizon-App einschalten (Headset-Einstellungen), Headset neu starten.
2. Per USB verbinden und im Headset „USB-Debugging zulassen“ bestätigen.
3. Bauen und installieren:

```bash
sh tools/setup.sh android
```

Danach fehlt noch das Android SDK. Lade die [Command-line Tools](https://developer.android.com/studio#command-line-tools-only), lies und akzeptiere [Googles Lizenz](https://developer.android.com/studio/terms) und trage SDK- und JDK-Pfad (`.tools/jdk/…/Contents/Home`) in den Godot-Editoreinstellungen ein. Das Export-Preset heißt „Quest 2“.

```bash
adb install -r build/velosity-quest2-debug.apk
```

Die App liegt in der Bibliothek unter „Unbekannte Quellen“.

## Strecke ändern

`CORNERS` in `tools/build_track.py` enthält je Kurve Ort, Höhe, Radius und Auslaufzone. Neu bauen (Blender 4.5):

```bash
/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python tools/build_track.py
```

Mit `-- --nobake` geht es in Sekunden, dann bleiben die alten Bodenschatten. `tools/build_assets.py` erzeugt Auto, Bäume und Texturen.

## Prüfen

```bash
sh tools/run.sh --headless --xr-mode off -- --novr --autopilot --test=lap
```

Tastet die ganze Strecke auf Löcher, Stufen und Hindernisse ab, fährt zwei Runden und testet 60 Aufpralle. `--test=shots` (ohne `--headless`) speichert Bilder und Messwerte nach `build/shots`.

Quellen und Lizenzen: [CREDITS.md](CREDITS.md)
