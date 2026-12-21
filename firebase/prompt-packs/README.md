# Game prompt packs

New prompts for the Play games (Would You Rather, Who Is More Likely To, Couple Trivia, Finish My Sentence) and
new Draw & Guess words, published to Firestore `gamePacks/{packId}` so they reach everyone **without an app
update**. The app adds them to the prompts it ships with (`lib/features/play/data/`).

## Files

`packs/<packId>.json`, one per pack:

| File | Content |
|---|---|
| `wyr.json` | `"prompts": { "wr001": { "a": "…", "b": "…" } }` |
| `likely.json` | `"prompts": { "lr001": { "text": "hum while cooking" } }` (finishes "Who is more likely to…") |
| `trivia.json` | `"prompts": { "tr001": { "topic": "favorite tree", "options": ["Oak", "Pine", "Palm", "Willow"] } }` (asked as "What's your *topic*?") |
| `sentence.json` | `"prompts": { "sr001": { "text": "The best part of today was…" } }` (must end with `…`) |
| `draw_easy.json`, `draw_medium.json`, `draw_hard.json` | `"words": ["Kite", "Teapot"]` |

Every file also has `"retired": [...]`: prompt ids (bundled like `w03`, or published) or draw words that new
games should stop using. Bonus (romantic) draw words can't be published.

## Rules (the script enforces them)

- **Only add or retire.** Never reword or delete a published prompt or word: saved games store prompt ids, so
  an old game must still find the same text. To fix one, retire it and add a new id.
- Ids: `wr001`, `lr001`, `tr001`, `sr001`, … counting up. Never reuse an id.
- No repeats of a prompt or word that's already in the app or the pack. Texts ≤ 120 characters (trivia topic
  ≤ 60, options and words ≤ 40), no spaces at the ends; trivia has exactly 4 different options.

## Publishing

```powershell
cd firebase/prompt-packs
npm install                                   # once
node publish.mjs --check                      # validate only (CI runs this)
node publish.mjs --project dev --dry-run      # what would change on dev
node publish.mjs --project dev                # publish to dev, then check in the dev app
node publish.mjs --project prod --dry-run
node publish.mjs --project prod --yes         # publish to prod
```

Credentials: point `GOOGLE_APPLICATION_CREDENTIALS` at a service-account key file for that project, kept
**outside the repo** (never commit it), e.g. `$env:GOOGLE_APPLICATION_CREDENTIALS = "C:\keys\couple-dev.json"`.
The account needs write access to Firestore (the "Cloud Datastore User" role is enough).

Phones pick up a published pack within seconds while the app is open. Cost: about 7 small document reads
each time the app opens, however many prompts there are.
