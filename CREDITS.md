# Quellen

Alle fremden Grafiken stammen von [Poly Haven](https://polyhaven.com) und stehen unter [CC0](https://polyhaven.com/license).

| Datei in `assets/textures` | Quelle |
|---|---|
| `sky.hdr` | https://polyhaven.com/a/quarry_04_puresky (4K HDR) |
| `night_sky.hdr` | https://polyhaven.com/a/belfast_sunset_puresky (2K HDR, im Spiel abgedunkelt) |
| `sandy_gravel_*` | https://polyhaven.com/a/sandy_gravel |
| `concrete_floor_02_*` | https://polyhaven.com/a/concrete_floor_02 |
| `asphalt_track_*` | https://polyhaven.com/a/asphalt_track (2K) |
| `leafy_grass_*` | https://polyhaven.com/a/leafy_grass (2K) |
| `gravel_floor_02_*` | https://polyhaven.com/a/gravel_floor_02 (2K) |

## Schrift

[Barlow Condensed](https://github.com/jpt/barlow), Copyright 2017 The Barlow Project Authors, unter der [SIL Open Font License 1.1](https://openfontlicense.org), Lizenztext in `assets/fonts/OFL.txt`.

## Ton

Abgerufen am 24.12.2026, bearbeitet mit `tools/build_audio.py` (geschnitten, auf feste Drehzahl gezogen, zu Loops geschlossen, gemischt).

| Verwendung | Aufnahme | Urheber | Lizenz |
|---|---|---|---|
| `engine_*.wav`, Hörprobe: Ferrari-V12 | [Ferrari 250 GTO, Engine Sound](https://commons.wikimedia.org/wiki/File:Ferrari_250_GTO,_Engine_Sound.ogg) | Provo rossi | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `passby_f1_v8_*.wav`: Formel-1-V8, Melbourne 2012 | [Freesound 150337](https://freesound.org/s/150337/) | Ears68 | CC0 |
| `tyre_squeal_loop*.wav` | [Freesound 71737](https://freesound.org/s/71737/), [71738](https://freesound.org/s/71738/) | audible-edge | CC0 |
| `impact_light.wav`, `impact_heavy.wav` | [Freesound 332058](https://freesound.org/s/332058/), [726486](https://freesound.org/s/726486/) | qubodup, JoMungus | CC0 |
| `wind_loop`, `kerb_loop`, `crackle`, `explosion` | selbst erzeugt | | |
| `story/*.ogg`, Männerstimmen (Computerstimme) | [Thorsten-Voice](https://github.com/thorstenMueller/Thorsten-Voice), gesprochen mit piper | Thorsten Müller | CC0 |
| `story/*.ogg`, Frauen- und Kinderstimmen (Computerstimme) | [dataset-voice-kerstin](https://github.com/rhasspy/dataset-voice-kerstin), gesprochen mit piper | Kerstin | CC0 |
| `story/`: Musik, Summen, Regen, Klopfen, Kartmotor | selbst erzeugt | | |
| `story/`: Ratsche, Ablegen, Metall, Wischen, Schritt, Knopf, Pedal, Werkstatt | selbst erzeugt (`tools/build_story_sounds.py`) | | |

Die Menschen in `assets/generated/menschen` baut `tools/menschen.py` aus Körper-, Gesichts- und Kleidungsdaten von [MakeHuman](https://www.makehumancommunity.org) (CC0), Rennanzüge und Beschriftung sind selbst erzeugt. Orte in `assets/generated/orte`: `tools/orte.py`.

Alles in `assets/generated` erzeugen die Skripte `tools/build_*.py` selbst: Strecke, Auto, Bäume, Zuschauer, Werbung, Motorsound. Alle Namen, Marken und Designs sind erfunden.

Werkzeuge, nicht im Repository enthalten: [Godot 4.8](https://godotengine.org) (MIT), [godot_openxr_vendors 5.2.1](https://github.com/GodotVR/godot_openxr_vendors) (MIT; die Hersteller-Loader haben eigene Lizenzen, siehe Plugin-Ordner), Blender (GPL).
