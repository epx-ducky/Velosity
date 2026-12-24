# Strecken bauen und prüfen

## Bauen
Blender 4.5, vom Projektordner aus. Ohne Blender geht auch `pip install bpy==4.5.18` (Python 3.11) und dann `python tools/build_track.py -- …`.
```
blender -b --factory-startup --python tools/build_track.py -- --strecke=<id> --nobake   # 1 Minute, nur Geometrie
blender -b --factory-startup --python tools/build_track.py -- --strecke=<id>            # mit Licht, auf dem Mac mini 4 bis 8 Minuten
sh tools/run.sh --headless --import
```
Ohne Grafikkarte `--proben=0.33` anhängen, sonst dauert das Licht über eine Stunde.

Eingang: `data/tracks/<id>.json` und `data/licht.json`. Ausgang: `assets/generated/<id>/{track.glb,track.json,groundlight.webp}`. `"fertig": true` gibt eine Strecke im Menü frei. `groundlight.webp.import` von einer fertigen Strecke kopieren, Pfad anpassen, Zeilen `uid`, `path`, `dest_files` weglassen, dann importieren.
Kulissen je Art (`hafen`, `wald`, `pass`) stehen in `tools/kulissen.py`, Bäume und Gras in `tools/build_forest.py`. `tools/check_tracks.py` prüft Verläufe ohne Blender (braucht numpy).
Monte Velora darf sich nicht ändern: nach Umbauten an `build_track.py` mit `--strecke=monte_velora --nobake --ziel=<leerer ordner>` bauen, `track.json` muss gleich sein.

## Eigene Schalter der Bergstrecke
- `felsen`: Felswand (Höhe plus) oder Abhang (minus) ab einem Kurvenscheitel, `seite` 1 rechts, -1 links
- `felsentor`, `wasserfall`: Ort ab Kurvenscheitel, der Wasserfall braucht dort eine Felswand
- `gelaende.stufen`: wie schnell das Geländenetz nach außen gröber wird, 1.08 gibt feine Berge

## Prüfen
`sh tools/run.sh --headless --audio-driver Dummy --xr-mode off -- --novr --day --strecke=<id> --test=<test>`
- `lap` mit `--solo`: 2 Runden Autopilot, Wände, Höhensprünge. Der Prozess beendet sich nach `ERGEBNIS` derzeit auf keiner Strecke von selbst, also mit Zeitlimit starten
- `human --rennen=6`, `rear`, `dodge`, `race --seed=1`, `pit --runden=5 --seed=1`
- `formation`, dafür zusätzlich `--fixed-fps 60` vor `--`
- `menu`, `switch` (Streckenwechsel, immer ohne `--strecke`)
- Bilder: `--windowed --resolution 1920x1080 --audio-driver Dummy -- --novr --strecke=<id> --test=spot --at=0,1400 --cam=helm,cockpit,luft,weit`, Ergebnis in `build/spot`
- Bildrate: `--fullscreen --audio-driver Dummy -- --novr --autopilot --strecke=<id> --test=fps`, Ziel 60 in Full HD

## Gelernt
- Start und Ziel brauchen nachts eigenes helles Licht. Im Tunnel keine Zäune, Lampen abwechselnd links und rechts.
- Unter 14 m Breite reicht der Abstand zum Ausweichen nur, wenn die Gegner 1,4 m neben die Linie dürfen (`Rival._shoulder`). Eine asphaltierte Auslaufzone hilft auch.
- Weiße Flächen überstrahlen bei Tageslicht: `wandfarbe` und `dachfarbe` je Strecke setzen.
- Kopien mit „ 2“ im Namen (Cloud-Abgleich) stören die Klassenliste von Godot, `velosity.command` räumt sie weg.
