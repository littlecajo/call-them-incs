# CallThemIncs — Specification (v0.1)

Minimalist, event-driven Battleground Incoming Callout Addon for **World of Warcraft: Forever** (`Interface: 16001`).

---

## 1. Scope & Supported Battlegrounds (Phase 1)

Das Addon öffnet sich **ausschließlich**, wenn sich der Spieler in einem unterstützten Battleground befindet (sofort beim Betreten, inkl. Vorbereitungsphase vor Toröffnung), und versteckt sich automatisch beim Verlassen.

Initial unterstützte Battlegrounds:
1. **Arathi Basin** (*Arathibecken*)
2. **Darkspear Islands** (*Darkspear-Inseln*)

Alle anderen Battlegrounds (z. B. Warsong Gulch, Alterac Valley) bleiben vorerst ignoriert (Fenster bleibt versteckt), bis sie später ergänzt werden.

---

## 2. UI & Minimalistisches Design

### Layout
Kompakte, horizontale Leiste im dunklen Flat-UI-Stil (1px Border, kein Bloat):

```text
[ INC | 1 | 2 | 3 | 4 | 5 | + ]
```

- **`INC`**: Statisches Label (links, leicht abgesetzt, nicht klickbar).
- **`1`, `2`, `3`, `4`, `5`, `+`**: Gleichmäßig große Buttons.
  - Klick auf `1`–`5` sendet `1`–`5` Angreifer.
  - Klick auf `+` sendet `5+` Angreifer.
- **Kein Extra-Map-Fenster**, keine unnötigen Rahmen/Ornamente.
- **Drag & Drop**: Verschiebbar per Maus-Drag (Shift+Drag oder wenn entsperrt); Position und Skalierung werden in `CallThemIncsDB` (`SavedVariables`) gespeichert.
- **Combat-Safe**: Normale UI-Buttons ohne geschützte Secure-Templates, sodass Klicks und `Show()`/`Hide()` auch im Kampf jederzeit funktionieren.

### Slash-Commands (`/cti` oder `/callthemincs`)
- `/cti lock` — Position sperren / entsperren
- `/cti scale <0.7 - 1.5>` — Skalierung anpassen
- `/cti channel <auto|instance|raid|bg>` — Chat-Channel festlegen oder auf Auto zurücksetzen
- `/cti test` — Fenster außerhalb eines BGs kurz zum Positionieren ein-/ausblenden
- `/cti debug` — Gibt aktuelle `uiMapID`, `GetRealZoneText()`, `GetSubZoneText()`, `GetMinimapZoneText()`, erkannten Channel und Spieler-Koordinaten im lokalen Chat aus (hilfreich zur Kalibrierung in WoW Forever).

---

## 3. Callout-Logik & Chat-Channel

### Chat-Channel-Erkennung (`AUTO`, überschreibbar)
Beim Klick wird automatisch der aktive BG-Chat ermittelt:
1. Falls `IsInGroup(LE_PARTY_CATEGORY_INSTANCE)` aktiv ist → `"INSTANCE_CHAT"` (`/i` bzw. `/bg` in modernen/Forever-Clients)
2. Sonst falls `IsInRaid()` aktiv ist → `"RAID"` (`/ra`)
3. Fallback für ältere/angepasste Server-Konfigurationen → `"BATTLEGROUND"` (falls von API akzeptiert), wenn in Instanz-PvP-Gruppe.

Über `/cti channel` kann dies bei Bedarf fest auf `"RAID"`, `"INSTANCE_CHAT"` oder `"BATTLEGROUND"` gestellt werden.

### Callout-Format
Immer auf **Englisch** (Großbuchstaben für gute Lesbarkeit im Chat):
- **In einer bekannten Base**:
  - `1`–`5`: `INCOMING <N> AT <ENGLISH_BASE>` (z. B. `INCOMING 1 AT CAMP`)
  - `+`: `INCOMING 5+ AT <ENGLISH_BASE>` (z. B. `INCOMING 5+ AT CAMP`)
- **Zwischen zwei Basen** (`GetSubZoneText()` leer oder kein bekannter Base-Name):
  - Nächstgelegene Base per Spieler-Koordinaten (`C_Map.GetPlayerMapPosition`) ermitteln:
  - `INCOMING <N> NEAR <ENGLISH_BASE>` (z. B. `INCOMING 1 NEAR CAMP`)
- **Fallback** (falls weder bekannte Base noch Koordinaten verfügbar):
  - Falls unbekannte Subzone vorhanden: `INCOMING <N> AT <SUBZONE_UPPER>` (Client-Sprache als Fallback)
  - Falls komplett leer: `INCOMING <N>`

---

## 4. Mini-DB & Lokalisierung

### Prinzip
Eine schlanke Lua-Lookup-Tabelle (`Database.lua`) normalisiert den lokalen Subzonen-Namen (Kleinschreibung, Trimmen, optional führende deutsche Artikel `der/die/das ` entfernen) und mappt ihn auf den exakten englischen Base-Namen.

### Initiale Mappings

#### Arathi Basin (`uiMapID`: `1461` / `93`, Zone: `Arathi Basin` / `Arathibecken`)
| Englisch (Output) | Bekannte Subzonen-Namen (EN / DE) |
|---|---|
| `STABLES` | `stables`, `die ställe`, `ställe`, `stall` |
| `BLACKSMITH` | `blacksmith`, `die schmiede`, `schmiede` |
| `LUMBER MILL` | `lumber mill`, `das sägewerk`, `sägewerk` |
| `GOLD MINE` | `gold mine`, `die goldmine`, `goldmine`, `mine` |
| `FARM` | `farm`, `der hof`, `hof` |

#### Darkspear Islands (Zone: `Darkspear Islands` / `Darkspear-Inseln` / `Die Darkspear-Inseln`)
| Englisch (Output) | Bekannte Subzonen-Namen (EN / DE) |
|---|---|
| `SHIPWRECK COVE` | `shipwreck cove`, `die schiffbruchbucht`, `schiffbruchbucht`, `schiffbruchgrotte`, `schiffswrackbucht` |
| `ABANDONED TOWER` | `abandoned tower`, `verlassener turm`, `der verlassene turm` |
| `RUINS` | `ruins`, `ruinen`, `die ruinen` |
| `CAMP` | `camp`, `lager`, `das lager` |

### Koordinaten für `NEAR <BASE>`
1. **Dynamisches Pre-Fetching**: Beim Betreten des BGs versucht das Addon einmalig, POI-Koordinaten über `C_AreaPoiInfo.GetAreaPOIForMap(mapID)` auszulesen und mit der Mini-DB abzugleichen.
2. **Statischer Fallback**: Falls `C_AreaPoiInfo` im Forever-Client für das BG keine Basis-POIs liefert, greift eine kompakte statische `[x, y]`-Koordinaten-Tabelle pro BG (für Darkspear Islands ggf. einmalig via `/cti debug` im Match feinjustierbar).

---

## 5. Performance & Architektur

- **Kein `OnUpdate`-Polling**: Reiner Event-basierter Ansatz (`PLAYER_ENTERING_WORLD`, `ZONE_CHANGED_NEW_AREA`, `ZONE_CHANGED`, `MINIMAP_ZONE_CHANGED`).
- **Keine externen Libraries**: Kein Ace3/LibStub-Overhead; reines, modulares Lua.
- **Dateistruktur** in `Interface\AddOns\CallThemIncs\`:
  - `CallThemIncs.toc` (`## Interface: 16001`)
  - `Database.lua` — BG-Definitionen, Subzonen-Mappings (DE/EN → EN) & Fallback-Koordinaten
  - `Core.lua` — Event-Handling, BG-Erkennung, Base/Nearest-Resolution, Chat-Dispatch & Slash-Commands
  - `UI.lua` — Minimalistische Flat-UI-Leiste, Drag/Lock/Scale-Logik

---

## 6. Offene Punkte vor Implementierung

1. **Darkspear `uiMapID` & exakte Client-Strings**: Da die exakte numerische `uiMapID` von Darkspear Islands und etwaige weitere deutsche Subzonen-Schreibweisen in WoW Forever nicht öffentlich dokumentiert sind, erkennt das Addon Darkspear initial über den Zonen-Namen (inkl. Teilmatch auf `"darkspear"`) und bietet `/cti debug` zum schnellen Ablesen der exakten Ingame-Werte.
2. **Darkspear-Basis-Koordinaten**: Falls `C_AreaPoiInfo` in Darkspear keine POI-Koordinaten liefert, müssten die 4 `[x, y]`-Koordinaten einmalig im BG per `/cti debug` abgelesen und in `Database.lua` eingetragen werden.
