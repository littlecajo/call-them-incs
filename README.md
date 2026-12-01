# CallThemIncs (v1.0.0)

Minimalistisches Battleground-Callout-Addon für **WoW: Forever** (`Interface: 16001`).

## Features
- Öffnet sich automatisch beim Betreten von **Arathi Basin** (*Arathibecken*) und **Darkspear Islands** (*Darkspear-Inseln*) — inkl. Vorbereitungsphase.
- Kompakte Flat-UI-Leiste: `[ INC | 1 | 2 | 3 | 4 | 5 | + ]` (`+` sendet `5+`).
- Callouts immer auf Englisch (`INCOMING 1 AT CAMP`), zwischen Basen automatisch mit nächstgelegener Base (`INCOMING 1 NEAR CAMP`), Fallback auf Client-Subzone.
- Automatische Chat-Channel-Erkennung (`INSTANCE_CHAT` / `RAID` / `PARTY`), überschreibbar.
- Event-getrieben (kein `OnUpdate`-Polling).

## Slash-Commands (`/cti` oder `/callthemincs`)
- `/cti test` — Leiste außerhalb eines BGs zum Positionieren ein-/ausblenden
- `/cti lock` — Position sperren / entsperren (bei gesperrter Leiste geht Shift+Drag)
- `/cti scale <0.7 - 1.5>` — Skalierung anpassen
- `/cti channel <auto|instance|raid|bg>` — Chat-Channel festlegen
- `/cti dev` — `CAP`-Button für Ingame-Datenerfassung ein-/ausblenden
- `/cti cap [label]` — Aktuellen Snapshot manuell ins `devLog` schreiben
- `/cti debug` — Aktuelle Map/Zone/Base/Channel-Infos im Chat ausgeben

## Darkspear-Daten ingame erfassen (Alpha)
1. `/cti dev` eingeben (blendet den `CAP`-Button rechts ein).
2. Im Darkspear-BG nacheinander an jede der 4 Basen (**Lager**, **Ruinen**, **Verlassener Turm**, **Schiffbruchbucht**) laufen und jeweils **`CAP`** klicken.
3. Nach dem Match `/reload` ausführen, damit WoW die Daten speichert.
4. Den `devLog`-Eintrag aus `WTF\Account\<ACCOUNT>\SavedVariables\CallThemIncs.lua` auslesen und in `Database.lua` übernehmen.
