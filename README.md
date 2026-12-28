# Relay — composable combat trial

From this checkout on Apple Silicon run `./play.sh` and open http://127.0.0.1:8060.
Requires Python 3.10+ and the project-local Godot 4.8 stable editor. For a fresh
checkout extract the official arm64 editor to .tools/Godot.app and create
.tools/_sc_ for portable editor data. The script accepts the matching standard
TPZ in ~/Downloads or retrieves it from Godot. Serve only web/ with WASM MIME type.
Run `./play.sh native` for offline practice or `./play.sh test` for the smoke test.

## Future sessions

[Start with the project handoff](docs/handoffs/README.md) for endless survival, shareable scores and playtest ideas.

## Combat trial

Click or press 1–3. Seeker shoots the nearest active enemy automatically.
For Railshot and Crescent aim with the mouse and hold left click or Space.
Move with WASD or arrows. P pauses or resumes. R returns to selection.
Survive eight waves over three minutes. Shift dashes in the movement
direction or toward the cursor when stationary. It grants 0.25 seconds of
immunity and recharges in 1.65 seconds. P also shows current run statistics.

The fixed seed gives each weapon the same spawn rolls for comparison.
Enemies telegraph for half a second before activation. Hits grant one second
of immunity. Regular spawning throttles at 110 enemies. Splits can exceed this.

Start with combat.gd. Its step method runs at fixed physics intervals.
Projectiles check the segment traveled each tick to avoid skipping targets.
Crescent uses a dot product to check the angle from the aim direction.
arena.gd projects the cursor onto the combat plane and translates simulation
signals into animations. overlay.gd draws the picker and HUD.

## Damage tuning

Arena exports hunter HP (100) and damage for Seeker (50), Railshot (60)
and Crescent (100). The opening cards show nominal damage. Floating numbers
show HP removed, capped at remaining health. Railshot keeps full piercing
but requires two hits per fresh hunter. Crescent tests enemy centers inside
a 3.9-unit sector. The bright sector freezes at the attack origin for 180 ms
and fades out. Damage resolves once at swing start.

M toggles synthesized effects for the session. Audio cues live in sfx.gd.

## Survival playtest

encounters.gd defines the wave schedule and enemy tuning. Yellow runners
close gaps quickly. Purple brutes resist knockback. Pink chargers commit
to the marked line. Orange artillery targets your position and leaves fire
for three seconds. Green splitters release four small shards on death.

The 56 × 36 arena gives players room to dodge. The fixed-angle camera follows
only when you leave its central zone. Pillars block movement but allow shots
through. Compare corner camping with moving between pillars using Crescent.
Watch whether charge lines and fire remain readable during heavy chains.

B opens the lab. N advances one wave or jumps to the last five seconds
from wave eight. Assisted results are labeled LAB. Chain depth measures
successive triggers along one branch, excluding parallel hits.

## Progression

Collect four green diamonds for the first level, then three more per
threshold. Press 1–3 or click to rank up a boon. The draft pauses combat.
Set draft_seed on Arena to a nonzero value to repeat rolls independently
of the spawn seed. Try Aftershock with Conductor or Discharge with Magnet.
Wave effects require a wave source before they enter the pool.

Combat queues waves with a 100 ms delay and resolves up to 12 per tick.
Only fresh kills and consumed pickups produce waves. Source totals use
actual HP removed. Run ./play.sh test for the four-enemy chain fixture.

## Shared boons and lab

All three starters share 39 boons. At level 2 one of the three offers always
changes the attack pattern or adds lightning. Drafts exclude maxed ranks and
check prerequisites. Each boon has three ranks. B opens the lab after choosing
a weapon. Click to add ranks, G to surround yourself with 20 enemies, C to
clear boons, X to toggle XP drafts and B to resume. Editing a build or spawning
enemies suspends drafts. The lab ignores prerequisites to allow out-of-order
experiments. R starts a fresh trial outside the lab.

Read boons.gd for descriptions and eligibility. Follow attack → launch → strike
in combat.gd. Aim and the base delivery come from the starter. A pattern maps
angles to damage multipliers and sources. Echo replays a pattern once from
the new player position. Each direction can launch an independent Moonwake.
All weapon contacts can arc to distinct enemies. Lightning, waves and weapon
hits apply statuses. Damage ticks don't reapply their own status. Kills from
any source can spread effects and start waves. Resonance repeats each wave
once. Freeze has a per-target cooldown. Damage summaries count actual HP lost.

Try these in the lab with G and B.

- Crescent with Crossfire II, Moonwake III and Chain Lightning I
- Railshot with Freeze, Burn, Thermal Shock and Resonance
- Seeker with Poison, Contagion, Slow and Frostbite

## Browser performance baseline

Press T at starter selection and keep the tab visible for 12 seconds. R exits.
Each four-second stage starts a fresh invulnerable Seeker with Crossfire,
Chain Lightning, Burn, Aftershock and Resonance. Hunters refill each physics
tick with normal spawn warnings after the first kills. Counts include those
warnings. FX is peak sampled 3D effect nodes, excluding 2D rings and numbers.

One local Chromium WebGL 2 run, single-threaded release, included stage setup.
Navigation to arena initialization took 217 ms on reload, excluding first paint.
The uncompressed HTML, JS, pack and WASM total about 32.4 MB.

| Hunters | Mean FPS | p95 frame ms | Peak FX | Kills |
|---|---|---|---|---|
| 100 | 95.0 | 17.9 | 189 | 482 |
| 250 | 23.2 | 175.1 | 258 | 1483 |
| 500 | 4.6 | 294.1 | 252 | 1896 |

Keep the normal spawn threshold at 110 pending further profiling. At 500
active enemies separation can check 124,750 pairs per tick. View cleanup
also scans enemy arrays per node. Time these separately from effect creation
before optimizing. Slow frames limit physics catch-up, so kills per wall-clock
second also depend on simulation throughput.

## Optimized browser results

Two consecutive local runs of T with the same four-second stages.

| Hunters | FPS A / B | p95 ms A / B | Peak FX A / B | Kills A / B |
|---|---|---|---|---|
| 100 | 116.0 / 117.9 | 11.4 / 11.5 | 162 / 165 | 430 / 430 |
| 250 | 90.7 / 119.9 | 16.3 / 13.2 | 219 / 219 | 1588 / 1588 |
| 500 | 76.3 / 119.7 | 17.6 / 14.6 | 246 / 246 | 3133 / 3133 |

Combat.separate uses one-unit cells and checks the eight neighboring cells
plus the current cell. Crowds resolve in a different order, so seeded outcomes
can change. Dense clusters can still take quadratic work. Arena uses MultiMesh
for hunters, shares immutable effect resources and tracks other live views by
key. Overlay batches XP and reuses projected offsets for orthographic rings.
The grid, hunter batches and ring changes alone reached 27.2 FPS at 500.
Treat these as short stress samples. Mixed waves have different costs and
the first 500 run still exceeded the 16.7 ms frame budget at p95.

## GitHub Pages

[Play Relay](https://jackyef.github.io/roguelite-game/)

Run `./deploy-pages.sh --check` to test the release export locally.
Run `./deploy-pages.sh jackyef/roguelite-game` to publish the current working tree
to a dedicated gh-pages branch over SSH. Use a repository you control.
The script builds in a temporary directory and pushes the index files
and .nojekyll. The game pack is downloadable and can be inspected.

In the target repository's Pages settings select deployment from a branch,
gh-pages, root. Subsequent releases use the same command. A push to main
alone does not publish a release. Set GODOT to use an alternative Godot 4.8
executable with matching web templates already installed.
