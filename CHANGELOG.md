# Changelog

## 0.1.0-beta2 – 2026-12-05

- **Fehler behoben:** `RXP.lua:25: bad argument #2 (base out of range)` bei jedem Tick. RestedXP liefert beim Schritt mehr als einen Wert zurück; Paceline nahm den zweiten als Zahlenbasis. Dadurch lief die Uhr in beta1 gar nicht.
- Ein Fehler in der Guide-Erkennung hält die Uhr nicht mehr an (der Fehler wird trotzdem gemeldet).

## 0.1.0 – 2026-12-04

Erste Version.

- **Splits pro RestedXP-Guide:** Zeit, EP und EP/h je Guide; Sideline-Nebenquest-Guides zählen für den Haupt-Guide
- **Ghost:** Bestzeiten, letzter Run oder ein bestimmter Run; Vergleich Schritt für Schritt innerhalb eines Guides
- **Split-Timer** (klein, verschiebbar) und Fenster mit den Reitern Live, Runs und Gruppe
- **Zeit pro Stufe**
- **Export/Import** von Runs als Text, um gegen Freunde zu fahren
- **Gruppe über Syncline:** Karte im Gruppenfenster, Stand aller Mitglieder mit Paceline
- Uhr pausiert bei AFK, manueller Pause und Ladebildschirmen; Run endet auf Höchststufe
- Look wie Syncline/Sideline (EllesmereUI, ElvUI, RestedXP-Theme), Minimap-Button, Addon-Menü, Einstellungsseite
