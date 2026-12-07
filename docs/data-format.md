# Paceline – Datenformat für foreverline.de

Für die Foreverline-App (Uploader) und den Server. WoW-Addons können nicht ins Internet:
**raus** geht es über die SavedVariables-Datei, **rein** über ein Daten-Addon, das die App schreibt
(Raider.io-Prinzip). Stand: Paceline 0.2.0, `PacelineDB.format = 1`.

## Raus: `Paceline.lua`

Datei: `WTF/Account/<ACCOUNT>/SavedVariables/Paceline.lua`, globale Tabelle `PacelineDB`.
(`PacelineCharDB` pro Charakter enthält nur die ID des aktuellen Runs – für den Upload unwichtig.)

| Feld | Inhalt |
|---|---|
| `format` | Formatversion, aktuell `1`. Steigt bei inkompatiblen Änderungen. |
| `account` | zufällige ID dieses WoW-Accounts (8 Zeichen a–z0–9), gleiche Idee wie `CraftlineDB.account` |
| `locale` | Client-Sprache, z. B. `"deDE"` (Guide-Namen sind in dieser Sprache) |
| `addonVersion` | Paceline-Version beim letzten Login |
| `share` | `false` = der Spieler will **nichts** hochladen → App lädt keinen Run hoch |
| `runs[id]` | alle Runs, auch importierte (s. u.) |

### Welche Runs hochladen

Nur wenn **alle** zutreffen:
- `PacelineDB.share ~= false`
- `run.account == PacelineDB.account` (eigener Account)
- `run.imported` ist `nil` (keine Ghosts von Freunden oder von foreverline.de)
- `run.private` ist `nil` (im Reiter Runs nicht auf privat gestellt)

### Ein Run

| Feld | Inhalt |
|---|---|
| `id` | eindeutig im Account (`Name-Realm-UnixZeit`) |
| `v` | Run-Modell-Version (`1`) |
| `account` | s. o. |
| `char`, `realm` | Charaktername, Realm (Realm kann leer sein) |
| `class`, `race`, `faction` | englische Kürzel: `"WARRIOR"`, `"Orc"`, `"Horde"` (`race`/`faction` erst ab 0.2; ältere Runs: fehlen evtl.) |
| `startLevel`, `level` | Stufe beim Start / höchste erreichte Stufe |
| `time` | aktive Spielzeit des Runs in Sekunden (ohne AFK, Pause, offline) |
| `xp` | gesammelte EP |
| `started` | Startzeit als Text `"YYYY-MM-DD HH:MM"` (lokale Zeit) |
| `startedAt`, `finishedAt` | Unix-Zeit Start / Ende (ab 0.2) |
| `finished` | Text-Datum oder `true`, wenn der Run beendet ist (Höchststufe oder „Neuer Run“) |
| `addon`, `game` | Paceline-Version beim Start, Spiel-Build (`"1.60.1"`) |
| `levels[L]` | Sekunden Run-Zeit beim Erreichen von Stufe L (nur echte Stufenaufstiege, nicht die Startstufe) |
| `segs` | Liste der Abschnitte in Reihenfolge des ersten Betretens |
| `open` | Schlüssel des Abschnitts, in dem die Uhr gerade läuft (oder `nil`) |

### Ein Abschnitt (`segs[i]`) = ein RestedXP-Guide

| Feld | Inhalt |
|---|---|
| `key` | Vergleichsschlüssel: `gid` wenn vorhanden, sonst `rxp` |
| `gid` | Guide-ID von Syncline (GuideMap), **in allen Sprachen gleich**, z. B. `"forever/Horde-01-12_Durotar.lua#1"`. Nur mit Syncline. |
| `rxp` | RestedXP `Gruppe\Name` in der Client-Sprache |
| `label` | Anzeigename des Guides (Client-Sprache) |
| `total` | Anzahl Schritte im Guide |
| `step` | höchster erreichter Schritt |
| `time`, `xp` | Sekunden / EP in diesem Guide (Rückkehr zum Guide zählt weiter) |
| `done` | `true`, wenn der Guide (fast) fertig verlassen wurde – **nur solche zählen für Bestenlisten** |
| `at`, `doneAt` | Unix-Zeit erstes Betreten / fertig (ab 0.2) |
| `marks[step]` | Sekunden im Abschnitt beim ersten Erreichen des Schritts (für den Ghost innerhalb eines Guides; kann groß sein, für Bestenlisten nicht nötig) |

Sideline-Nebenquest-Guides sind keine eigenen Abschnitte; ihre Zeit zählt im Haupt-Guide.

### Hinweise für Bestenlisten

- **Vergleichbar** sind Abschnitte mit gleichem `gid`. Ohne `gid` nur innerhalb derselben Sprache über
  `rxp` (oder serverseitig über eine eigene Zuordnung `rxp` → Guide).
- **Ganze Runs** (z. B. 1–60) nur, wenn `startLevel` passt und `finished` gesetzt ist bzw. `level` erreicht.
- **Zeit pro Stufe:** `levels[L+1] - levels[L]`.
- **Plausibilität** (die Datei kann man von Hand ändern – nicht verhindern, nur prüfen):
  `time` eines Abschnitts > 0 und ≤ `doneAt - at`; EP/h im üblichen Rahmen; `levels` steigend;
  Summe der Abschnittszeiten ≤ `time` des Runs (+ Rundung). Auffällige Runs ausblenden, nicht löschen.
- Zahlen sind Sekunden mit Nachkommastellen (`GetTime`-Differenzen) → beim Einlesen runden.

## Rein: Daten-Addon `ForeverlineData`

Die App legt `Interface/AddOns/ForeverlineData/` an (TOC + eine Lua-Datei) und schreibt sie neu, wenn
es neue Daten gibt (nur möglich, während WoW nicht läuft bzw. vor dem nächsten `/reload`).
Paceline hat `ForeverlineData` als optionale Abhängigkeit und liest beim Login:

```lua
ForeverlineData = {
    version = 1,
    generated = 1765000000,          -- Unix-Zeit der Daten
    paceline = {
        ghosts = {
            { run = "PCL1^…", board = "Durotar 1-10", rank = 1, player = "Speedy" },
            "PCL1^…",                 -- auch nur der Text geht
        },
    },
    -- andere Addons: eigene Schlüssel (craftline = …, gatherline = …)
}
```

- `run` ist ein Paceline-Export (Format unten). Pro Login ersetzt Paceline alle Runs aus der
  vorherigen Datei (`run.imported == "foreverline"`), Ghost-Auswahl bleibt am selben Run hängen.
- Diese Runs erscheinen im Reiter Runs als „#Rang Bestenliste“ und zählen beim Ghost
  „Bestzeiten inkl. Importe“, **nicht** bei „Bestzeiten“ (nur eigene Runs).
- Ohne App geht es auch von Hand: auf foreverline.de den Export-Text kopieren, im Spiel
  `/pcl import` und einfügen.

## Export-Text (`PCL1`)

Eine Zeile, Felder mit `^` getrennt, `%`-kodiert für `% ^ ; ~ , : |` und Zeilenumbrüche (`%XX`):

```
PCL1^char^realm^class^startLevel^level^time^xp^started^levels^segs^faction^race^finished^locale
levels = "L:sek,L:sek"
segs   = seg;seg   mit seg = key~label~total~time~xp~done(0/1)~marks
marks  = "schritt:sek,…" (höchstens 30, gleichmäßig ausgewählt)
```

Die Felder 12–15 kamen mit 0.2; ältere Paceline-Versionen ignorieren sie, Texte von 0.1 (11 Felder)
werden weiter gelesen. Alle Zahlen ganzzahlig. Der Export enthält **keine** Account-ID.
