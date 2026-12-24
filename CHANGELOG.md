# Changelog

## 0.2.0-beta3 – 2026-12-24

- The addon now shows up in its own category in the AddOn list, together with the author's other addons.

## 0.2.0-beta2 – 2026-12-21

- The tooltip in the Runs tab says "XP" on English clients (it said "EP").
- Smaller wording fixes in the German texts.

## 0.2.0-beta1 – 2026-12-07

- Internal changes for our group's companion tools. Nothing changes for you in the game.
- **New ghost "Best times incl. imports":** "Best times" now only uses your own runs; imported runs (from friends) count in the new choice.
- The export text also carries faction, race, "finished" and language (older texts still work).

## 0.1.0-beta2 – 2026-12-05

- **Fixed:** `RXP.lua:25: bad argument #2 (base out of range)` on every tick. RestedXP returns more than one value for the step, and Paceline took the second one as the number base, so the clock never ran in beta1.
- An error in guide detection no longer stops the clock (the error is still reported).

## 0.1.0 – 2026-12-04

First version.

- **Splits per RestedXP guide:** time, XP and XP/h per guide; Sideline side-quest guides count towards the main guide
- **Ghost:** best times, last run or a chosen run; step-by-step comparison within a guide
- **Split timer** (small, movable) and a window with the tabs Live, Runs and Group
- **Time per level**
- **Export/import** of runs as text, to race against friends
- **Group via Syncline:** a card in the group window with the progress of every member who has Paceline
- The clock pauses when AFK, on manual pause and on loading screens; a run ends at max level
- Same look as Syncline/Sideline (EllesmereUI, ElvUI, RestedXP theme), minimap button, addon compartment entry, settings page
