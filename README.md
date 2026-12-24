# Velosity

VR-Rennspiel für die Meta Quest 2 und PC, gebaut mit Godot 4.8. Stand: eine Formel-Strecke bei Nacht, ein Auto, drei einfache Gegner, Rundenzeit.

![Nachtrennen, Helmkamera](docs/screenshots/ultra_540_helm.jpg)

**Monte Velora Ring** (fiktiv): 4,56 km, 13 Kurven, 35 m Höhenunterschied, bis 6,5 % Steigung.

## Starten am Mac (Apple Silicon)

`velosity.command` im Finder doppelklicken. Beim ersten Mal lädt das Skript Godot und das OpenXR-Plugin (nur in den Projektordner) und bereitet die Texturen vor. Esc beendet das Spiel.

Im Terminal geht es mit Optionen:

```bash
./velosity.command --autopilot
```

| Option | Wirkung |
|---|---|
| `--autopilot` | Auto fährt selbst |
| `--solo` | ohne Gegner |
| `--day` | Abendstimmung statt Nacht (älterer, einfacherer Look) |

Quest-Profil am Mac ansehen:

```bash
sh tools/run.sh --xr-mode off --rendering-method gl_compatibility -- --quest
```

## Steuerung

| | Quest Touch | Tastatur | Gamepad |
|---|---|---|---|
| Gas / Bremse (im Stand: rückwärts) | rechter / linker Trigger | W / S oder Pfeile | RT / LT |
| Lenken | Thumbstick, links oder rechts | A / D oder Pfeile | linker Stick |
| Zurück auf die Strecke (Runde ungültig) | A | R | |
| Neustart in der Startaufstellung | B | Rücktaste | |
| Sitzposition zentrieren | X | | |
| Autopilot an / aus | Y | P | |
| Tastenhilfe zeigen | | H | |
| Kamera: Cockpit, Helm, Verfolger, Fernsehen | | C | |
| Beenden | | Esc | |

Ein Lenkrad ist noch nicht eingebunden. Rundenzeit, Tempo und Gang stehen auf dem Lenkraddisplay.

## Grafikprofile

| | Quest 2 | Ultra (Mac, PC) |
|---|---|---|
| Renderer | Compatibility | Forward+ |
| Szene | Abend, noch nicht im Nacht-Look | Nacht unter 84 Flutlichtmasten |
| Licht | gebacken (Bodenkarte und Eckpunkte) | Echtzeitlicht und Schatten |
| Extras | Foveation Stufe 3, dynamisch | Spiegelungen auf dem Asphalt (SSR), SSAO, Nebel im Licht, Bewegungsunschärfe, echte Rückspiegel |

**Gemessen auf einem Mac mini (M4 Pro, 16 GPU-Kerne):** Ultra, Vollbild 1920 × 1080 ohne Hochskalierung, drei Gegner, 40 Sekunden Fahrt: im Schnitt 74 FPS, 1-%-Wert 68 FPS. Für die Quest 2 gibt es noch keine Messung auf dem Gerät.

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

Mit `-- --nobake` geht es in Sekunden, dann bleiben die alten Bodenschatten. `tools/build_car.py` erzeugt das Auto (`-- --mesh` oder `-- --paint` nur einen Teil), `tools/build_detail.py` Risse, Reifen und Palmen, `tools/build_assets.py` Bäume, Zuschauer und Werbung.

## Prüfen

```bash
sh tools/run.sh --headless --xr-mode off -- --novr --autopilot --test=lap
```

Tastet die ganze Strecke auf Löcher, Stufen und Hindernisse ab, fährt zwei Runden und testet 60 Aufpralle. Weitere Tests: `--test=input` prüft die Tastatur. Ohne `--headless`: `--test=fps` misst die Bildrate, `--test=spot --at=480,540 --cam=helm,nah,cockpit` speichert Bilder nach `build/spot`.

Quellen und Lizenzen: [CREDITS.md](CREDITS.md)

## Unreal
Auto, Strecke und Ton für den Umstieg auf Unreal liegen in [export/unreal](export/unreal/README.md).
