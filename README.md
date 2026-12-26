# Velosity

VR-Rennspiel für die Meta Quest 2 und PC, gebaut mit Godot 4.8. Stand: vier Formel-Strecken, sieben Gegner mit eigenem Fahrstil, feste Kollisionen, Minikarte, Rundenzeit.

![Nachtrennen, Helmkamera](docs/screenshots/ultra_540_helm.jpg)

**Monte Velora** (fiktiv): Hügelkurs bei Nacht, 4,56 km, 13 Kurven, 35 m Höhenunterschied, bis 6,5 % Steigung.

**Porto Lumen** (fiktiv): enger Stadtkurs am Hafen in der blauen Stunde, 4,1 km, 15 Kurven, Mauern direkt neben der Fahrbahn, ein Tunnel.

![Porto Lumen, Tunnel](docs/screenshots/porto_lumen_tunnel.jpg)

![Porto Lumen, Altstadt](docs/screenshots/porto_lumen_stadt.jpg)

**Nordwald** (fiktiv): schnelle Waldstrecke bei Tag, 6,3 km, 15 Kurven, Kuppen und Holztribünen.

![Nordwald](docs/screenshots/nordwald_wald.jpg)

**Passo Tormenta** (fiktiv): Bergstrecke in der Abendsonne, 4,7 km, 15 Kurven, 93 m Höhenunterschied, Kehren, Felswände, ein Felsentor und ein Wasserfall.

![Passo Tormenta](docs/screenshots/passo_tormenta_felsentor.jpg)

Gewählt wird die Strecke im Menü unter Rennen, Strecke.

## Starten am Mac (Apple Silicon)

`velosity.command` im Finder doppelklicken. Beim ersten Mal lädt das Skript Godot und das OpenXR-Plugin (nur in den Projektordner) und bereitet die Texturen vor. Das Spiel startet im Hauptmenü: Rennen (3, 5 oder 10 Runden), Freies Fahren oder Garage. Vor der ersten Fahrt belegst du die Tasten (Enter übernimmt den Vorschlag). Esc öffnet unterwegs die Pause.

![Hauptmenü](docs/screenshots/menue_1_hauptmenue.jpg)

Im Terminal geht es mit Optionen:

```bash
./velosity.command --autopilot
```

| Option | Wirkung |
|---|---|
| `--autopilot` | Auto fährt selbst |
| `--solo` | ohne Gegner |
| `--strecke=porto_lumen` | Strecke direkt wählen |
| `--wetter=stark` | Wetter direkt wählen: `trocken`, `leicht`, `stark`, `gewitter`, `nebel` |
| `--day` | Abendstimmung statt Nacht (älterer, einfacherer Look) |

Quest-Profil am Mac ansehen:

```bash
sh tools/run.sh --xr-mode off --rendering-method gl_compatibility -- --quest
```

## Steuerung

| | Quest Touch | Tastatur | Gamepad |
|---|---|---|---|
| Gas / Bremse | rechter / linker Trigger | W / S oder Pfeile | RT / LT |
| Lenken | beide Controller frei vor dir halten und wie ein Lenkrad drehen (Einstellungen: auch Stick oder Lenkrad im Auto greifen) | A / D oder Pfeile | linker Stick |
| Hochschalten / Runterschalten | Griff rechts / links | E / Q | RB / LB |
| Heckflügel auf / zu (DRS) | A kurz, änderbar | Leertaste | Y |
| Rückwärts | im Stand im 1. Gang runterschalten | Q | LB |
| Zurück auf die Strecke (Runde ungültig) | B | R | X |
| Neustart in der Startaufstellung | Pause | Rücktaste | |
| Reifen für den Stopp | X | T | Steuerkreuz hoch |
| Sitzposition zentrieren | von selbst beim Losfahren und Aufsetzen, sonst Pause oder Meta-Taste halten | | |
| Autopilot an / aus | Pause | P | |
| Tastenhilfe zeigen | | H | |
| Tasten ändern | | F1 | |
| Pause | Y oder Menütaste | Esc | Start |
| Menü bedienen | zeigen und Trigger, oder Stick, A, B | Pfeiltasten, Enter, Esc oder Maus | Steuerkreuz, A, B |

Geschaltet wird von Hand, 8 Gänge. Die 15 Punkte am Lenkrad leuchten mit der Drehzahl: 5 grün, 5 gelb, 5 rot. **Am Ende von Gelb hochschalten, wenn Punkt 10 leuchtet.** Rot heißt zu spät, die Leistung fällt, am Begrenzer (9.600 U/min) blinkt alles rot. Gutes Schalten von Hand unterbricht den Schub nur 0,03 s, die Automatik 0,15 s: auf der Runde kostet sie rund 1,5 s (`--test=shift` misst das nach). Runterschalten, das den Motor über 10.000 U/min drehen würde, wird mit einem kurzen Ton verweigert. Werte: `data/drivetrain.json` und `export/unreal/tuning/drivetrain.json`. Die Tastenbelegung liegt im Spielstand (`user://tasten.cfg`) und gilt nach Tastenposition.

**Heckflügel (DRS):** Auf jeder Geraden klappt die obere Klappe des Heckflügels auf, das Auto hat 14 % weniger Luftwiderstand und ist am Ende der langen Geraden rund 13 km/h schneller. In Kurven bleibt er zu, dort verschwindet auch die Anzeige. Erlaubt ist er ab der grünen Linie, ab 100 km/h und mit Vollgas, nie bei Nässe oder Nebel und nicht mit beschädigtem Heckflügel. Am Lenkrad blinkt „DRS“ grün mit einem Piepton (darf auf) und steht dann auf „DRS OFFEN“. Bremsen, Gas wegnehmen oder die Taste schließen ihn, spätestens das Ende der Geraden. Offen fehlt ein Drittel des Abtriebs. Auf Mac und PC siehst du die Klappe im Rückspiegel. Im Rennmenü lässt sich „Unter 1 Sekunde“ einstellen, wie in der Formel 1 bis 2025: höchstens eine Sekunde hinter einem anderen Auto an der weißen Messlinie und erst ab Runde 2. Gegner öffnen immer erst ab Runde 2 und nur auf längeren Geraden, sonst gibt es im dichten Feld zu viele Unfälle. Die Geraden findet das Spiel selbst aus der Ideallinie, Zahlen dazu: `data/drs.json`, Prüfen: `--test=drs`, Bilder: `--test=drs_look`.

**Tasten ändern:** Einstellungen, Tasten belegen (oder F1 während der Fahrt): Zeile auswählen, Enter, neue Taste drücken. Ist sie schon vergeben, tauschen die beiden. In der Brille stellst du den Knopf für den Heckflügel unter Einstellungen, Steuerung ein: A, B, X oder Druck auf einen Stick.

**Schaden:** Harte Treffer brechen Flügel ab (weniger Halt), verbiegen die Aufhängung (das Auto zieht zur Seite und wird langsamer) und beenden im schlimmsten Fall das Rennen. Leichtes Streifen kostet nichts. Ab 180 km/h in die Bande gibt es einen Feuerball, ab 280 km/h fast frontal wird es schwarz. Schaden ist immer an, abschalten lässt er sich nicht. Alle Grenzwerte stehen in `data/damage.json`.

**Rennablauf:** Aufwärmrunde hinter dem Feld (im Menü abschaltbar), das Auto parkt selbst auf dem Startplatz ein, fünf rote Lichter, los, wenn sie ausgehen. Auch die Gegner fahren mit denselben Reifen.

**Reifentemperatur:** Vier Felder auf dem Lenkrad, eines je Rad. Blau ist zu kalt (60 Grad: 82 % Halt), Grün richtig (90 bis 110 Grad), Rot zu heiß. Schlangenlinien, Bremsen und Kurven wärmen. Zahlen: `data/tyres.json`.

**Wetter:** Im Menü unter Rennen wählst du Trocken, Leichter Regen, Starker Regen, Gewitter oder Nebel, auf jeder Strecke. Im Nassen spiegelt der Asphalt, hinter jedem Auto steht eine Gischtfahne, und dicht dahinter siehst du fast nichts. Auf dem Visier sammelt sich Wasser, im Stand und hinter anderen Autos am meisten, und der Fahrtwind drückt es beim Beschleunigen nach außen weg. Das rote Rücklicht blinkt auf Regenreifen und bei Nebel dauernd (vier Mal je Sekunde, wie in der Formel 1) und beim Bremsen in jeder Wetterlage schnell. Slicks rutschen im Nassen: Intermediates passen bei leichtem, Regenreifen bei starkem Regen, auf trockener Strecke verschleißen beide sehr schnell. Der Autopilot braucht im Starkregen etwa 15 % länger für eine Runde. Zahlen: `data/wetter.json` und `nass` in `data/pit.json`.

**Boxenstopp:** Die Boxengasse liegt rechts neben Start und Ziel (blau auf der Karte). Vor der roten Linie bremst dein Auto von selbst auf Tempo 80, eine Taste dafür gibt es nicht. Nur wer viel zu schnell hineinfährt, bekommt noch 5 Sekunden Strafe. Das Auto parkt selbst in deiner Box ein, nach 2,5 Sekunden sind neue Reifen drauf, neue Flügel dauern 4 Sekunden länger. Mit T wählst du vorher die Sorte: weich, mittel oder hart. Bei 5 und 10 Runden lohnt sich ein Stopp. Zahlen: `data/pit.json`.

![Radwechsel](docs/screenshots/boxenstopp.jpg)

![Startampel](docs/screenshots/start_ampel.jpg)

![Rad ab, Flügel ab](docs/screenshots/schaden_rad_ab.jpg)

In den Einstellungen lassen sich Grafik (Ultra, Hoch, Mittel), Lautstärken und **Motorsound** wählen, der Sound wird dabei kurz angespielt. Standard ist B2 (Loops). E erscheint nur, wenn eigene, lizenzierte Sounds in `private_audio/` liegen, auf der Quest kopiert sie `sh tools/quest_motor_e.sh` per Kabel in den Ordner der App; der Ordner wird nie veröffentlicht. Beim Start wählen: `-- --motor=E`. **Tempogefühl** (aus, normal, stark) regelt, wie stark Sichtfeld und Zittern mit dem Tempo wachsen, in der Brille regelt **Vibration** die Controller. In der Brille zittert das Cockpit, der Horizont bleibt gerade.

Ein Lenkrad ist noch nicht eingebunden. Rundenzeit, Tempo und Gang stehen auf dem Lenkraddisplay.

**Hände und Lenkrad:** Die Arme haben Schulter, Ellbogen und Handgelenk, die Hände sitzen fest am Griff, der Zeigefinger zieht die Schaltwippe (`scripts/driver_arms.gd`). Das sichtbare Lenkrad dreht bis 55 Grad in langsamen und bis 24 Grad in schnellen Kurven und folgt weich, das Fahrmodell lenkt davon unabhängig. Prüfen: `sh tools/quiet_test.sh 120 arms`, Bilder ohne Strecke: `tests/arms_look.gd`.

## Grafikprofile

| | Quest 2 | Ultra (Mac, PC) |
|---|---|---|
| Renderer | Compatibility | Forward+ |
| Szene | gleiche Stimmung wie Ultra, Autos und Strecke vereinfacht | Nacht unter 84 Flutlichtmasten |
| Licht | gebacken (Bodenkarte und Eckpunkte) | Echtzeitlicht und Schatten |
| Extras | Foveation Stufe 3, dynamisch | Spiegelungen auf dem Asphalt (SSR), SSAO, Nebel im Licht, Bewegungsunschärfe, echte Rückspiegel |

**Mit acht Autos (Mac mini M4 Pro, Fenster 1920 × 1080, Ultra):** im Schnitt 72 FPS, 1-%-Wert 66 FPS. **Ältere Messung mit drei Gegnern:** Ultra, Vollbild 1920 × 1080 ohne Hochskalierung, drei Gegner, 40 Sekunden Fahrt: im Schnitt 74 FPS, 1-%-Wert 68 FPS. Für die Quest 2 gibt es noch keine Messung auf dem Gerät.

**DLSS:** Läuft auf der Quest 2 nicht. Es braucht einen PC mit NVIDIA-RTX-Karte und ist hier nicht eingebaut.

## Auf dem Mac rechnen, in der Quest spielen

`sh tools/brille_einrichten.sh` baut einmalig die OpenXR-Laufzeit [OXRSys](https://github.com/demonixis/OXRSys) (MPL-2.0) nach `.tools/oxrsys`, danach startet `brille.command` das Spiel. Auf der Brille muss der OXRSys-Client im selben Stand installiert sein. Am schnellsten geht es am USB-Kabel, sonst über WLAN. Der Ton kommt aus dem Mac.

Es gilt die starke Mac-Grafik mit eigenen Stufen (`GRADES` in `scripts/world.gd`): Läuft es nicht mit 72 Bildern, fallen erst Effekte weg und zuletzt die Bildgröße. Einstellungen zum Stream stehen in `tools/oxrsys.toml`. Zwei Augen ohne Headset prüfen: `--xr-mode on -- --brille --test=vr_stereo --stufen=3`.

## Auf die Quest 2 bringen

1. Entwicklermodus in der Meta-Horizon-App einschalten (Headset-Einstellungen), Headset neu starten.
2. Per USB verbinden und im Headset „USB-Debugging zulassen“ bestätigen.
3. Bauen und installieren:

```bash
sh tools/setup.sh android
```

Danach fehlt noch das Android SDK. Lade die [Command-line Tools](https://developer.android.com/studio#command-line-tools-only), lies und akzeptiere [Googles Lizenz](https://developer.android.com/studio/terms) und trage SDK- und JDK-Pfad (`.tools/jdk/…/Contents/Home`) in den Godot-Editoreinstellungen ein. Das Export-Preset heißt „Quest 2“. In `android/build/*.gradle` muss die Zeile mit `central.sonatype.com` weg, wenn der Host nicht erreichbar ist.

Vorher bei neuen Strecken `python3 tools/build_quest_light.py [strecke]` und bei neuen Auto-, Mechaniker- oder Palmenmodellen `sh tools/run.sh --headless --xr-mode off -s tools/build_quest.gd` laufen lassen, danach importieren.

```bash
adb install -r build/velosity-quest2.apk
```

Die App liegt in der Bibliothek unter „Unbekannte Quellen“.

**Brille ohne Headset ansehen:** `-- --quest --brille` zeigt den Blick des Fahrers und die Tafeln am Bildschirm. `--test=vr` spielt Menü, Garage, Start und Schaltung mit vorgetäuschten Controllern durch, `--test=vr_look --schirm=home,pause,ampel` speichert Bilder nach `build/vr`, `--headless … --test=cpu` misst die Rechenzeit je Bild. Alles für die Brille steht in `scripts/vr.gd`. Die echte Bildrate zeigt die Pausenseite in der Brille. `--solo --test=vr_drive` misst Lenkung, Trigger und Schalten mit den Controllern, `--test=vr_look --schirm=feuer` mit `--fixed-fps 30` zeigt den Feuerball aus dem Cockpit. Gelenkt wird mit dem Stick (ruhig, normal, direkt) oder mit den Händen, umstellbar unter Pause. Läuft es länger unter 66 Bildern je Sekunde, vereinfacht die Brille selbst die Ferne, die Pausenseite zeigt das an.

## Garage

![Garage](docs/screenshots/garage_teile.jpg)

Upgrades sind unbegrenzt: Alle 24 Stufen (sechs Teile mit je vier Stufen) lassen sich sofort einbauen. Mit `"unbegrenzt": false` in `data/tuning.json` bringt stattdessen jeder Rennsieg zwei Upgrades. Flügel, Übersetzung, Farben, Muster und Startnummer sind von Anfang an frei. Der Startwagen fährt wie das bisherige Auto, die Gegner bekommen immer denselben Ausbau wie dein Auto (nur deine Regler nicht), damit Start und Geraden gleich schnell sind. Die Stufe „Leicht“ bis „Schwer“ ändert nur Kurventempo und Bremspunkte. Alle Zahlen, Namen und Farben stehen in `data/tuning.json`, der Spielstand in `user://garage.cfg`. Nach Änderungen `python3 tools/build_tuning.py` (Werte für Unreal) laufen lassen. `tools/build_logos.py` löst Schriftzüge und Startnummer aus der Lackierung.

`--test=garage` prüft Spielstand, Freischalten, Rundenzeiten und Menü (`--nur=werte` oder `--nur=menue` nur einen Teil). Bei Tests setzt `--siege=12` ein voll getuntes Auto und ebenso ausgebaute Gegner. Bilder ohne Strecke: `godot --path . --xr-mode off -s tests/garage_look.gd -- --test=bilder`, sie landen in `build/garage`.

## Strecke ändern

`data/tracks/<name>.json` enthält je Kurve Ort, Höhe, Radius und Auslaufzone, dazu Tribünen, Lampen, Gelände, Wald und Kulisse. Das Licht steht in `data/licht.json`, die Kulissen (Hafen, Wald, Pass) baut `tools/kulissen.py`. Einzelheiten und Prüfungen: [docs/STRECKEN.md](docs/STRECKEN.md). Neu bauen (Blender 4.5), das Ergebnis landet in `assets/generated/<name>/`:

```bash
/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python tools/build_track.py -- --strecke=porto_lumen
```

Mit `--nobake` geht es in Sekunden, dann bleiben die alten Bodenschatten. `tools/build_crew.py` baut die Mechaniker, `tools/build_car.py` erzeugt das Auto (`-- --mesh` oder `-- --paint` nur einen Teil), `tools/build_detail.py` Risse, Reifen und Palmen, `tools/build_assets.py` Bäume, Zuschauer und Werbung.

## Prüfen

```bash
sh tools/run.sh --headless --xr-mode off -- --novr --autopilot --test=lap
```

Tastet die ganze Strecke auf Löcher, Stufen und Hindernisse ab, fährt zwei Runden und testet 60 Aufpralle. Weitere Tests: `--solo --test=damage` prüft die Schadensstufen, `--solo --test=tyres` die Reifentemperatur, `--test=weather` alle Wetterlagen, `--test=visor --wetter=stark` das Wasser auf dem Visier (mit `--bilder` als Bilder in `build/visor`), `--test=pit` Boxenstopp und Verschleiß, `--fixed-fps 60` mit `--test=formation` Aufwärmrunde und Start, `--test=dodge` prüft, ob Gegner deinem Auto ausweichen, `--test=crash` prüft Zusammenstöße und Dreher (Zahlen in `data/physics.json`), `--test=race` fährt ein Rennen im Zeitraffer und zählt Überholungen und Berührungen (Fahrer in `data/drivers.json`), `--test=menu` spielt das Menü durch (mit `--bilder` und ohne `--headless` jeden Schirm als Bild nach `build/menu`), `--test=finish` fährt mit `--fixed-fps 60` und `--autopilot` ein ganzes Rennen bis zum Ergebnis, `--test=input` prüft die Tastatur, `--test=gears` Getriebe, Schaltleuchten und Belegung (mit `--json` schreibt er `drivetrain.json`). Ohne `--headless`: `--test=cockpit` speichert Cockpit- und Menübilder, `--test=fps` misst die Bildrate, `--test=spot --at=480,540 --cam=helm,nah,cockpit` speichert Bilder nach `build/spot`. `--solo --test=rush` misst Sichtfeld, Zittern, Wind und Vibration bei 60, 180 und 320 km/h (für die Brille mit `--quest --brille`).

Quellen und Lizenzen: [CREDITS.md](CREDITS.md)

## Unreal
Auto, Strecke und Ton für den Umstieg auf Unreal liegen in [export/unreal](export/unreal/README.md).
