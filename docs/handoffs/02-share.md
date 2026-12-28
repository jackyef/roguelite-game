# Share a high score by URL

**Goal** — Copy a link from results. A friend opens the scorecard directly,
sees why the build worked and can start their own run without signing in.
Keep the first version on GitHub Pages with no backend.

## What the recipient sees

Lead with kills and survival time. Show campaign outcome, endless wave if
applicable, total damage, top damage sources, starter, level, boon ranks,
biggest hit and deepest chain. Label lab results clearly. Offer **Play a
new run**. A shared score is self-reported and editable by the sender.
Do not import it into personal bests or imply a verified leaderboard.

## First implementation

1. Extract a result snapshot from the data used by overlay.gd report.
   Sum combat.gd totals for actual damage after overkill capping. Preserve
   longest as chain depth. Copy ranks, history, totals and by_kind by value.
   Share either the 03:00 snapshot or final result. For a local best, track
   campaign kills and endless time separately, excluding assisted runs.
2. Encode a compact versioned payload in the fragment of the current page,
   for example `https://jackyef.github.io/roguelite-game/#run=v1.PAYLOAD`.
   Use stable weapon and boon IDs independent of display names and dictionary
   order. Store integer milliseconds and aggregate ranks. Start with JSON
   encoded as UTF-8 and URL-safe Base64. Target a full link under 2,000
   characters. Drop optional detail before core metrics and never truncate
   the encoded string. Include a rules version for later balance changes.
3. Keep the codec in a renderer-independent script. In the web adapter read
   location.hash via JavaScriptBridge on startup. Preserve the project path.
   Copy on a user gesture and offer selectable text if clipboard access
   fails. Clear the fragment on starting a fresh run. Keep native play working.
4. Treat links as untrusted data. Bound input length before decoding, check
   types, numeric ranges, known IDs, rank limits and version. Render plain
   text only. Bad links should show a short explanation and a way to play.
   Never restore arbitrary combat state from a score.

## Acceptance checks

- Round-trip a loss, victory, endless result, lab run and maximum build.
  Test zero damage, large totals, malformed and oversized payloads, unknown
  versions and renamed boons. Ensure viewing a link cannot change local bests.
- Open a copied URL in a fresh browser context, refresh it, then start a run.
  Verify the displayed numbers against the original results and test the
  clipboard fallback. Test the GitHub Pages subpath as well as localhost.

**Later** — A challenge link could reproduce draft choices by sharing both
seeds and a rules version. Arena defaults run_seed to 42 but randomizes the
draft when draft_seed is zero. Capture the actual seed at run start.
Matching seeds alone cannot reproduce player inputs or guarantee equal scores.
