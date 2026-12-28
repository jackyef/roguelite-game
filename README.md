# Relay — starting boon trial

From this checkout on Apple Silicon run `./play.sh` and open http://127.0.0.1:8060.
Requires Python 3.10+ and the project-local Godot 4.8 stable editor. For a fresh
checkout extract the official arm64 editor to .tools/Godot.app and create
.tools/_sc_ for portable editor data. The script accepts the matching standard
TPZ in ~/Downloads or retrieves it from Godot. Serve only web/ with WASM MIME type.
Run `./play.sh native` for offline practice or `./play.sh test` for the smoke test.

## Combat trial

Click or press 1–3. Seeker shoots the nearest active enemy automatically.
For Railshot and Crescent aim with the mouse and hold left click or Space.
Move with WASD or arrows. P pauses or resumes. R returns to selection.
Survive as long as possible. There is no victory timer yet.

The fixed seed gives each weapon the same spawn rolls for comparison.
Enemies telegraph for half a second before activation. Hits grant one second
of immunity. Spawn pressure rises over time with a temporary cap of 80.

Start with combat.gd. Its step method runs at fixed physics intervals.
Projectiles check the segment traveled each tick to avoid skipping targets.
Crescent uses a dot product to check the angle from the aim direction.
arena.gd projects the cursor onto the combat plane and translates simulation
signals into animations. overlay.gd draws the picker and HUD.
Next test whether lining up piercing shots and risking close sweeps feel
worthwhile compared with automatic targeting before adding XP and boons.

## Damage tuning

Arena exports hunter HP (100) and damage for Seeker (50), Railshot (60)
and Crescent (100). The opening cards show nominal damage. Floating numbers
show HP removed, capped at remaining health. Railshot keeps full piercing
but requires two hits per fresh hunter. Crescent tests enemy centers inside
a 3.9-unit sector. The bright sector freezes at the attack origin for 180 ms
and fades out. Damage resolves once at swing start.

M toggles synthesized effects for the session. Audio cues live in sfx.gd.

## Playtest backlog

Test the pacing of XP pickups and the three random choices at each level.
Defer further camping changes until the build system is playable.

- Try a larger arena. Keep the camera angle fixed and pan when the player
  approaches the viewport edge. Test aiming during camera movement.
- Try a ranged enemy that telegraphs a fire projectile and leaves a temporary
  burning patch on impact. Give players a chance to dodge or kill the shooter.
- Test ranged enemies against a stationary Crescent build.
  Check whether a stationary Crescent build still dominates and whether moving
  feels rewarding. A bigger arena alone still has defensible corners.

## Progression

Collect four green diamonds for the first level, then three more per
threshold. Press 1–3 or click to rank up a boon. The draft pauses combat.
Set draft_seed on Arena to a nonzero value to repeat rolls independently
of the spawn seed. Try Aftershock with Conductor or Discharge with Magnet.
Wave effects require a wave source before they enter the pool.

Combat queues waves with a 100 ms delay and resolves up to 12 per tick.
Only fresh kills and consumed pickups produce waves. Source totals use
actual HP removed. Run ./play.sh test for the four-enemy chain fixture.
