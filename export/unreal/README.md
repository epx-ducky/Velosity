# Inhalte für Unreal

Erzeugt aus den Quellen in `tools/`, geprüft durch Rückimport in Blender. **In Unreal selbst noch nicht importiert.** Alle Namen und Designs sind erfunden. Quellen und Lizenzen: [CREDITS.md](../../CREDITS.md).

## Maßstab und Achsen
- Zahlen in CSV und JSON: Unreal-Welt, **1 Einheit = 1 cm**, X vorn (Strecke: Osten), Y rechts (Strecke: Süden), Z oben, Gier in Grad.
- FBX aus Blender in Metern mit Einheit in der Datei. Beim Import **Convert Scene** und **Convert Scene Unit** an, **Force Front XAxis** aus, Import Uniform Scale 1.
- Kontrolle: Das Rad ist 72 cm hoch, die Fahrbahn 14 m breit.

## Auto (`car/`)
- Elf Teile `SM_Car_*`: Karosserie, vier Räder, Lenkrad, zwei Schaltwippen, Helm, zwei Arme. Jedes hat den Drehpunkt im eigenen Ursprung (Rad: Nabe, Lenkrad: Lenkachse, Helm: Hals). Lage im Auto: `car_parts.json`. Räder drehen um Y, das Lenkrad um seine eigene X-Achse. Die Schaltwippen hängen am Lenkrad (`ort_im_lenkrad`) und drehen beim Ziehen etwa 12 Grad um ihre Z-Achse.
- Leuchten am Lenkrad: eigener Platz `M_LED`. Der Index steht im Vertex-Farbkanal Rot (Rot × 32, gerundet): 0 bis 14 Schaltpunkte von links, 15 bis 17 links, 18 bis 20 rechts. Farben und Schaltregel: `tuning/drivetrain.json`. Die Anzeige ist die Fläche `M_Screen` (11,7 × 6,3 cm), Inhalt per Widget.
- `SM_Car_X.fbx` ist LOD0 mit Kollision, `_LOD1` und `_LOD2` im Static Mesh Editor als LOD 1 und 2 laden.
- Kollision: Körper heißen `UCX_<Netz>_NN`, Unreal übernimmt sie beim Import. **Auto Generate Collision** aus. Die Karosserie hat acht Körper (Liste in `car_parts.json`).
- Texturen je Gruppe `Body`, `Cockpit`, `Wheels`: `BaseColor` (sRGB), `Normal` (DirectX, Kompression Normalmap), `ORM` (sRGB aus, Masks): R Verdeckung, G Rauheit, B Metall, **Alpha Klarlack**.
- Material `M_Car_*`: Shading Model Clear Coat, Alpha der ORM auf Clear Coat, Roughness 0,06. Eigene Plätze: `M_Mirror`, `M_Screen`, `M_LED`, `M_TailLight`, `M_Glass`, `M_Visor`.
- Gegner: gleiche Netze, gleiche `Normal` und `ORM`, nur `T_Rival1..3_*_BaseColor` tauschen.

## Strecke (`track/`)
- `SM_Track_00..13`: Abschnitte von etwa 330 m. `SM_Terrain`, `SM_City`, `SM_Landmarks` dazu. Alle Teile bei (0, 0, 0) absetzen, **Transform Vertex to Absolute** an lassen, **Combine Meshes** aus.
- Fahrbahn: Collision Complexity auf **Use Complex Collision As Simple**.
- `SM_WallCollision`: 1.251 lückenlose Körper für Mauern, Leitplanken und Boxenmauer, 4 m hoch. Im Spiel unsichtbar, Kollision BlockAll. **One Convex Hull per UCX** an.
- Materialien heißen `M_Asphalt`, `M_Kerb`, `M_Grass` und so weiter. UV0: Meter quer und längs beim Belag. UV1 und Vertexfarbe: Daten der bisherigen Shader. Bilder für Werbung, Zaun, Publikum und Bäume liegen in `assets/generated`, Materialien müssen in Unreal neu gebaut werden.
- `SM_Trees`, `SM_Palms`: Einzelbäume zum Verteilen als Instanzen.

| Datei | Inhalt |
|---|---|
| `centerline.csv` | alle 2 m: Ort, Gier, Steigung, Querneigung, halbe Breite, Abstand zu Mauer und Auslauf, Belag, Kerbs |
| `racing_line.csv` | Ideallinie mit Querabstand (rechts positiv) und Krümmung |
| `light_masts.csv` | 84 Flutlichter, Ort der Lampe, Gier zur Strecke |
| `grandstands.csv` | 10 Tribünen, vordere Mitte, Länge, Tiefe, Reihen |
| `trees.csv`, `palms.csv` | Ort, Gier, Größe; Kind bei Bäumen 0 Laub, 1 Nadel; bei Palmen die Nummer des Netzes |
| `start_grid.csv` | 20 Startplätze |
| `track_info.json` | Länge, Start, Boxenmauer, Kurven, Bedeutung der Beläge |

Die CSV haben als erste Spalte `Name` und passen damit für Data Tables.

## Ton (`audio/`)
- WAV, 48 kHz, 16 Bit, mono. `engine_last_*` unter Gas, `engine_schub_*` ohne Gas, Zahl = Drehzahl je Minute, Tabelle in `engine_loops.csv`.
- Mischung in MetaSounds: Tonhöhe = Drehzahl / Drehzahl der Datei, zwischen zwei Nachbarn mit gleicher Leistung überblenden, Last und Schub über das Gaspedal. Tauglich von etwa 4.000 bis 10.000 je Minute.
- Wiederholen: alles mit `loop` im Namen und alle `engine_*`. `kerb_loop` hat 24 Schläge je Sekunde.
- **`engine_b_last_*` und `engine_b_schub_*` sind die gewünschte Fassung** (tiefer und rauer, aus `tools/build_engine_b.py`), gleiche Drehzahlen und Längen wie `engine_*`. Hörprobe: `docs/audio/motor-b2.mp3`.
- Der Motor ist ein Ferrari-250-GTO-V12, kein Formel-1-Motor. `passby_f1_v8_*` sind echte Formel-1-V8 von 2012, mit Publikum.

## Garage und Meisterschaft (`tuning/`)
- `parts.csv`: sechs Teilegruppen mit je vier Ausbaustufen. Stufen einer Gruppe werden aufaddiert und zu `basis` in `garage.json` gezählt.
- `races.csv`: zwölf Rennen mit Runden, Gegnerzahl, Startplatz und Rundenzeiten der Gegner. Jeder Sieg bringt zwei Ausbauten, nach zwölf Siegen ist alles frei.
- `garage.json`: Startwerte, Regler für Flügel und Übersetzung, Regeln, Lackierung, Beispielwerte.
- Die Rundenzeiten sind gerechnet, nicht gefahren. Nach der ersten Testfahrt in Unreal abgleichen, dann `MARGIN` in `tools/build_tuning.py` anpassen.

## Neu erzeugen
```
tools/build_audio.py     tools/export_car.py     tools/export_track.py     tools/check_unreal.py     tools/build_tuning.py
```
Der Aufruf steht jeweils oben in der Datei.
