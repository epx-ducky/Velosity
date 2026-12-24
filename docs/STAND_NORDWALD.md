# Stand der Strecken Nordwald und Passo Tormenta (24.12.2026)

Beide sind im Menü gesperrt. Freigeben: in `data/tracks/<id>.json` vor `"beschreibung"` die Zeile `"fertig": true,` einfügen. Fahren zum Testen geht trotzdem mit `--strecke=<id>`.

## Nordwald
Fertig: Verlauf, Boxengasse, Leitplanken, Hütten, Tribünen, 62.329 Bäume, Licht und Schatten gebacken, Bäume mit Nadel- und Blattzweigen, Fernbilder, Grashalme.
Geprüft: Runde 1:41,6 / 1:37,9 ohne Kontakt, Box, Rennen Startwert 1 und 2 (je 7 von 7 im Ziel), Ausweichen, Start, Menü.
Fehlt: Bilder nach dem letzten Backen ansehen (Cockpit und Totale), Bildrate ohne zweites laufendes Spiel messen (daneben: Monte Velora 44, Nordwald 41 Bilder je Sekunde), Bilder `docs/screenshots/nordwald_*.jpg`, README, Freigabe.

## Passo Tormenta
Fertig: Verlauf und Kulisse im Code (`kulissen.py`, `pass`), Licht `sonnenuntergang`, Boden, Blumenwiesen. Die gebauten Dateien liegen nicht im Repo, sie sind noch ohne Licht.
Fehlt: Höhensprung von 0,26 m bei s = 767 m (steilster Weg 26 %), zwei Gegner fallen bei etwa 1.520 m aus, quer stehendes Auto nach einer Kurve wird 2-mal berührt und nur 32 von 35 kommen vorbei. Danach backen, Bilder, alle Prüfungen.

## Strecke bauen
Blender 4.5, vom Projektordner aus:
```
blender -b --factory-startup --python tools/build_track.py -- --strecke=<id> --nobake   # 1 bis 2 Minuten, nur Geometrie
blender -b --factory-startup --python tools/build_track.py -- --strecke=<id>            # mit Licht, auf dem Mac mini 4 bis 8 Minuten
sh tools/run.sh --headless --import
```
Eingang: `data/tracks/<id>.json` und `data/licht.json`. Ausgang: `assets/generated/<id>/{track.glb,track.json,groundlight.webp}`. `groundlight.webp.import` von einer fertigen Strecke kopieren, Pfad anpassen, Zeilen `uid`, `path`, `dest_files` weglassen, dann importieren.
Kulissen je Art (`hafen`, `wald`, `pass`) stehen in `tools/kulissen.py`, Bäume und Gras in `tools/build_forest.py`. `tools/check_tracks.py` prüft Verläufe ohne Blender (braucht numpy).
Monte Velora darf sich nicht ändern: nach Umbauten an `build_track.py` mit `--strecke=monte_velora --nobake --ziel=<leerer ordner>` bauen, `track.json` muss gleich sein.

## Prüfen
`sh tools/run.sh --headless --xr-mode off -- --novr --day --strecke=<id> --test=<test>`
- `lap` mit `--solo`: 2 Runden Autopilot, Wände, Höhensprünge
- `pit --runden=5 --seed=1`, `race --seed=1` und `--seed=2`, `dodge`
- `formation`, dafür zusätzlich `--fixed-fps 60` vor `--`
- `menu`, `switch` (Streckenwechsel)
- Bilder: `--windowed --resolution 1920x1080 --audio-driver Dummy -- --novr --strecke=<id> --test=spot --at=0,1400 --cam=helm,cockpit,luft,weit`, Ergebnis in `build/spot`
- Bildrate: `--fullscreen --audio-driver Dummy -- --novr --autopilot --strecke=<id> --test=fps`, Ziel 60 in Full HD

## Gelernt bei Porto Lumen
- Start und Ziel brauchen eigenes helles Licht, sonst ist die Gerade zu dunkel.
- Im Tunnel keine Zäune, Lampen abwechselnd links und rechts.
- Unter 14 m Breite reicht der Abstand zum Ausweichen nur, wenn die Gegner 1,4 m neben die Linie dürfen (`Rival._shoulder`).
- Weiße Flächen überstrahlen bei Tageslicht: `wandfarbe` und `dachfarbe` je Strecke setzen.
- Kopien mit „ 2“ im Namen (Cloud-Abgleich) stören die Klassenliste von Godot, `velosity.command` räumt sie weg.
