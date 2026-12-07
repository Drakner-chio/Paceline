# Paceline

WoW-Forever-Addon: Leveling-Splits pro **RestedXP-Guide**, wie bei einem Speedrun. Jeder Guide ist ein Abschnitt mit eigener Zeit, EP und EP/h. Paceline vergleicht live mit einem **Ghost** – deinen Bestzeiten, deinem letzten Run oder dem Run eines Freundes – und zeigt in der Gruppe über [Syncline](https://github.com/Drakner-chio/syncline), wer wo steht.

Sieht aus wie Syncline und Sideline und übernimmt den Look von **EllesmereUI**, **ElvUI** oder dem **RestedXP-Theme**. Minimap-Button, Eintrag im Addon-Menü der Minimap und eine Einstellungsseite (*Optionen → AddOns → Paceline*).

Optional: **RestedXP Guides** (ohne werden nur Stufen gemessen), **Syncline** (ab 0.22) für die Gruppe und sprachunabhängige Guide-Schlüssel, **Sideline** (Nebenquest-Guides zählen für den Haupt-Guide).

## Was es kann

**Split-Timer** – kleines Fenster: aktueller Guide und Schritt, Zeit im Guide, Abstand zum Ghost (grün schneller, rot langsamer), Run-Zeit und EP/h. Verschieben mit der Maus, Rechtsklick öffnet das Fenster.

**Live** – alle Guides des Runs mit Zeit, Abstand pro Guide und aufsummiert; neue Bestzeiten in Gold. Darunter die Zeit pro Stufe. Innerhalb eines Guides vergleicht Paceline Schritt für Schritt (wann der Ghost denselben Schritt erreicht hat).

**Ghost** – *Bestzeiten* (schnellster fertiger Durchgang jedes Guides aus deinen anderen Runs), *Bestzeiten inkl. Importe* (auch Runs von Freunden und foreverline.de), *letzter Run* oder ein bestimmter Run aus dem Reiter Runs.

**Runs** – alle Runs aller Charaktere. Als Ghost wählen, als Text exportieren (Strg+C) und bei Freunden importieren, löschen.

**foreverline.de** – Mit der Foreverline-App kommen deine Runs in die Bestenlisten auf foreverline.de, und Ghosts von dort landen im Spiel (Daten-Addon `ForeverlineData`). Teilen lässt sich abschalten, einzelne Runs auf privat stellen. Format für App und Server: [`docs/data-format.md`](docs/data-format.md).

**Gruppe (mit Syncline)** – Karte im Syncline-Gruppenfenster und eigener Reiter: Guide, Zeit, Schritt, Abstand und EP/h jedes Mitglieds mit Paceline.

Die Uhr läuft nur, solange du eingeloggt bist; bei AFK, Pause oder Ladebildschirmen bleibt sie stehen. Mit Erreichen der Höchststufe endet der Run.

## Befehle
- `/paceline` oder `/pcl` – Fenster öffnen/schließen
- `/pcl timer` – Split-Timer an/aus
- `/pcl pause` – Pause/Weiter
- `/pcl neu` (`new`) – Fenster zum Starten eines neuen Runs
- `/pcl import` – Run eines Freundes einfügen
- `/pcl minimap` · `/pcl look` · `/pcl optionen` · `/pcl version`

## Entwicklung
- Tests: `pip install lupa` und `python3 tests/run_tests.py` (laufen auch per GitHub Action)
- Paket bauen: `python3 tools/package.py`
- Release: Actions → Release → Version eingeben (beta/alpha = Testversion)

MIT-Lizenz.
