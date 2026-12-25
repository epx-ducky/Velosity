# Story "Windschatten": Aufbau und Schnittstellen

Handlung: das Dokument "Windschatten". Hier steht nur, wie die Teile zusammenhängen.

## Regeln von Veloy
- Immer aus den eigenen Augen. Keine Außenkamera, kein Kamerawechsel.
- Nie "weiter, weiter, weiter": Kein Satz wartet auf einen Klick. Der Spieler fährt, schraubt, hält, reicht oder rollt neben jemandem her, und das Gespräch läuft dabei. Antworten sind Taten: Nicken, Kopfschütteln, Klopfen, schneller oder langsamer fahren. Nichts tun ist auch eine Antwort.
- So realistisch wie möglich, kein Schalter für Schaden oder Automatik.

## Ablauf
`data/story/ablauf.json` ist die Reihenfolge. `StoryBook` (`scripts/story/book.gd`) hält in `StoryBook.now` den laufenden Teil, speichert den Kontrollpunkt und wechselt die Szene:

| art | Szene | Inhalt |
| --- | --- | --- |
| kart | `scenes/story.tscn` | `chapter1.gd`, eine Funktion je Teil |
| szene | `scenes/story_scene.tscn` | `scripts/story/scenes/<id>.gd` |
| fahrt | `scenes/main.tscn` | die normale Rennwelt, `scripts/story/drives.gd` führt Regie |

Einen Teil direkt starten: Hauptszene des Teils mit `-- --teil=<id>`. Fehlt die Datei einer Szene, wird sie übersprungen.

## Eine Szene neben der Strecke
```gdscript
extends Node3D
signal finished(result: Dictionary)          # result landet im Spielstand
func setup(ctx: Dictionary) -> void: ...     # Raum aufbauen
func start() -> void: ...                    # Ablauf, am Ende finished.emit({...})
```
`ctx.say.call("id", person)` spricht einen Satz (mit `await` bis zum Ende). Ohne Figur kommt er über Funk oder Telefon. `ctx.talk.gesture()` gibt 1 für Nicken, -1 für Kopfschütteln, 0 für nichts. `ctx.talk.knock_back()` wartet auf zwei Klopfer. `ctx.ui`: `goal`, `hint`, `card`, `dark`. `ctx.memory.call("name", sonst)` liest den Spielstand. Kamera, Kopf und Hände gehören der Szene. In der Brille (`ctx.vr`) hängt die Szene `ctx.ui` selbst in einen SubViewport, `StoryHeadset` zeigt, wie. Setzt `ctx.talk.head`, damit Nicken erkannt wird. In Tests ist `ctx.talk.fast` wahr.

## Sätze und Stimmen
Jede Datei `data/story/*.json` mit `"saetze": {"id": ["Sprecher", "Text"]}` wird geladen. Die Stimme liegt unter `assets/audio/story/<id>.ogg`, gebaut mit `tools/build_voices.py`. Ohne Datei läuft nur der Untertitel.

## Figuren
`Person.new(kleidung, größe, kopf)` (`scripts/story/person.gd`): Kopf aus `heads.glb` (`tools/build_heads.py`) oder Helm, Haltungen `stand/lean/watch/reach`, `look_to`, `say()`.

## Kart
`Kart` erbt von `Vehicle`, eigene Kollisionskästen über `boxes`, `nose`, `edge`. `KartField` rechnet Zusammenstöße. Die Rennwagen bleiben unberührt.

## Fahrten (Kapitel 2 bis 6)

`scripts/story/drives.gd`: je Teil eine Funktion mit der Kennung aus `ablauf.json`, sie läuft in der normalen Rennwelt (`main.tscn`). Funktexte in `data/story/fahrten.json`, Starterfeld in `data/story/fahrer.json` (Elias steht immer am Ende). Totalschaden mitten im Teil: schwarz, dann ab dem Kontrollpunkt. `talk.cut(id)` ruft dazwischen und bricht alles andere ab.

Finale: gemessen wird 1,15 s lang ab dem Ruf "Gelb", ob du auf dem Gas bleibst (`k6_finale`). Mehr als 60 % der Zeit Gas: Ende 1, sonst Ende 2. Kein Hinweis, keine Auswahl.

Falle in GDScript: Nach `if a: x; if b: y` gehört alles hinter dem zweiten Doppelpunkt zum inneren `if`, auch ein `else` in der nächsten Zeile.

Test ohne Bild: `--headless --fixed-fps 60 res://scenes/main.tscn -- --novr --teil=k6_finale --test=story_drive --schnell [--kurz] [--ab=2300] [--lupfen]`. `--kurz` fährt nur eine Runde, `--ab` setzt alle nach vorn, `--lupfen` geht im Finale vom Gas.

Stimmen: `tools/build_voices.py <Ordner mit piper-Modellen> [Kennungen]` erzeugt ohne Kennung nur, was noch fehlt.
