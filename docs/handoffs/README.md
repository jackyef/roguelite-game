# Relay session handoff

Relay is a desktop browser roguelite in Godot 4.8 with typed GDScript.
[Play the current release](https://jackyef.github.io/roguelite-game/).
The exported game runs single-threaded in WebGL 2 on static hosting.

## Where to resume

The playable slice has three starters, shared stackable boons, eight waves
over three minutes, a dash, a boon lab and a damage report. **The following
features are planned.** The two goals come from the player. Specific controls,
numbers and designs below are proposals to playtest.

1. [Continue into endless survival](01-endless.md). Preserve the campaign win.
2. [Share a high score by URL](02-share.md). Capture the campaign result
   separately so a long run still has a comparable three-minute score.
3. [Choose one experiment](03-experiments.md) after reviewing playtest feedback.

Both priorities need a frozen copy of the result. Whichever comes first,
extract the report data once and reuse it. Keep the snapshot independent of
scene nodes and mutable combat arrays. Avoid building a replay engine.

## Working agreement

- Preserve spectacular builds. Challenge the player with readable threats,
  positioning and choices. Check corner camping with Crescent and hands-off
  Seeker play before changing damage.
- Keep simulation in combat.gd, encounter tuning in encounters.gd and boon
  data in boons.gd. Arena handles input and 3D presentation. Overlay draws
  the HUD and handles lab controls. Explain one key design choice per step.
- Read the [project README](../../README.md) for setup and benchmarks.
  Run `./play.sh test`, then `./play.sh` and test the browser export.
  B opens the lab after starter selection. N skips waves. T on the starter
  screen benchmarks 100, 250 and 500 hunters. R resets outside the lab.
- At each checkpoint record what changed, browser evidence and the next
  playtest question here. Stop for feedback before expanding scope.
  Publishing is manual. Deploy only when requested.
