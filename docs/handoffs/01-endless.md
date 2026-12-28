# Continue after the campaign

**Goal** — Let players keep a great build for as long as they can survive.
A death at 04:12 should still feel like a campaign victory.

## First playable checkpoint

At 03:00 freeze combat and save the campaign result. Offer **Continue
endless** and **Finish run** on the victory screen. Keep R for restart.
Continue with the same HP, boons, XP, positions, hazards and queued effects.
Give a short ready countdown before simulation resumes. Show total survival
time counting up and the current endless wave. On death or voluntary finish,
show the full run alongside the saved campaign milestone.

## Implementation notes

- In combat.gd, step currently clamps elapsed to E.DURATION and sets won.
  Separate the one-time milestone from whether simulation is running.
  Suggested states are campaign, victory choice, endless and finished.
  Keep pause and draft handling independent. Review arena.gd input and
  physics guards, overlay.gd report and HUD, and lab skip_phase together.
- Keep elapsed monotonic. Burn ticks, freeze cooldowns, echoes and queued
  shockwaves use absolute deadlines. Resetting elapsed breaks these.
- Derive endless wave and time within it from elapsed minus 180. Keep
  campaign table indices bounded. Simply removing the win check would
  advance phase beyond the eight entries in E.GROUPS and E.TITLES.
- Start with 30-second waves rotating the final three encounter patterns.
  Increase pressure gradually with shorter spawn intervals down to a floor,
  then modest HP growth. Preserve breaks, warning times and the 110 regular
  spawn threshold. Splitter children can exceed it. Tune with real runs.
- Combat.roll currently returns if fewer than three boons qualify. Offer
  remaining valid ranks and fill empty slots with repeatable rewards such
  as healing or bonus score. Keep repeatable rewards out of boon history.
  The report displays only 40 picks today. Switch to rank totals with
  optional history pages for long runs.

## Done when

- Extend smoke.gd survival to test both victory choices, crossing the boundary
  once, paused time, a pending effect across 03:00, an exhausted draft pool,
  several endless cycles, death and a clean restart. Assert the original
  snapshot stays unchanged as damage increases.
- In the browser use B, then N eight times, then B to test the last five
  seconds. Also finish one unassisted run. Verify loss of focus during the
  victory choice cannot resume combat.
- Run a 15-minute soak. Track frame times, loose XP, pending waves and
  memory growth. The four-second hunter benchmark cannot cover accumulation.

**Playtest question** — When a build dominates at 03:00, how long until
the player has to make a meaningful movement or upgrade decision again?
