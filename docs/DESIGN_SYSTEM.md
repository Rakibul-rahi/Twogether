# Design system — "Afterglow"

Source: the Afterglow UI & Theme Proposal (21 Dec 2026, external design document, not in the repo), adapted to the
app's existing theme code. All tokens live in `lib/core/theme/`; screens never hard-code colours, radii or durations.

## Principles
1. **One accent voice.** Heart pink is the only saturated colour of the neutral look; everything else is plum-tinted neutral.
2. **Warmth over gloss.** No pure black/white in dark mode. Depth from tone and a 1 px hairline, not shadows.
3. **Serif for feeling, sans for action.** Fraunces: display + headline styles (greetings, questions, letters, results).
   Inter: titles, body, buttons, labels, navigation.
4. **Calm density.** 4-pt grid, 20 px gutters, one primary action per screen.
5. **The partner's mood tints the whole app** (backgrounds, cards, buttons, my chat bubbles). This departs from the
   Afterglow spec's "halo/ring only" rule: decided by the product owner 2026-12-22. The neutral look (no mood, and
   every game) follows the one-accent rule.
6. **Quiet motion.** 120 / 200 / 320 ms, curve `Cubic(0.2, 0, 0, 1)`; mood changes blend over 350 ms.

## Tokens (where they live)
| What | File | Notes |
|---|---|---|
| Base colours | `app_colors.dart` | Dark: bg `#0C0718`, surface `#1A1030`, raised `#231640`, high `#2E1E52`, text `#F7F3FF` / `#B7ABC9` / `#857A9B` (meta only). Light: `#FBF8F4`, `#FFFFFF`, `#F4EFF6`, text `#1A1226` / `#5E5470`. Heart `#FF5FA0` (dark fills), `#E8478A` (light fills). |
| Mood colours | `mood_palette.dart` | Keys unchanged (`happy, loved, calm, tired, sad, excited, missing, angry`; allow-listed in the rules). Light swatches are the product palette (pinned in `mood_test.dart`). Dark swatches: the mood accent over the plum layers (5–7 % mixed in). |
| Type | `app_typography.dart` | Display 40/32/26, headline 30/26/21 (Fraunces); title 20/17/14, body 16/14/12, label 14/13/12 (Inter). `overline()` and `tabular` helpers. |
| Radius, motion, spacing | `app_theme.dart` | Radius: badge 10, input/button 16, bubble 20, card 24, hero/sheet 28. |

## Rules
- **Text on the heart is dark plum (`#1A1226`, ~6:1), never white.** White on `#FF5FA0` is 2.8:1 and on `#E8478A` 3.7:1:
  both fail 4.5:1 for 14–15 px labels. `MoodPalette.onAccent` picks the readable one automatically.
- **Loved ≠ brand.** The Loved mood is a rosier `#FF7591` in dark mode so a Loved halo is not mistaken for the accent.
- **Corners stay between 10 and 28.** Exception: the 6 px tail corner of a chat bubble (`AppRadius.bubbleTail`).
- **Cards: hairline, no shadow** (`PremiumCard`, mood picker, album tiles, drawing boards). Dark cards use the
  stronger 14 % line so they still separate on OLED in daylight. Only two glows remain: the primary button's
  accent glow (28 %, blur 24) and the quiz result card. Press: scale 0.98.
- **Button labels are 14 px**, not the spec's 15: two buttons side by side must fit a small phone with large text.
- **Games never take a mood**: they have their own fixed look (`GameTheme` → `MoodPalette.game`): violet canvas, amber
  fills, mint accent text/icons, 28 px corners on every game card; `game_theme_test.dart` pins its colours.
- Contrast is checked by rendering every screen in light/dark under every mood (`app_contrast_test.dart`,
  `game_contrast_test.dart`, `chat_theme_test.dart`).

## Rollout
1. **Theme foundation** (colours, type, radius, motion, component themes) — done on `feature/afterglow-theme`.
2. **Primitives** — done: flat cards with hairlines, `GradientButton` radius 16 (tonal: hairline, no shadow),
   press scale 0.98, the Home daily question and sealed-message notice in the serif headline.
3. **Mood system** — done: the full tint stays; cards that carry a person's mood (Home hero, my mood card, the
   sealed-message card) get a wash from the top-right corner (`PremiumCard(cornerWash: true)`) instead of an even
   tint; an avatar glows only when its person has shared a mood; the breathing avatar holds still under reduced
   motion. Ring + icon badge in the person's own mood colour are unchanged.
4. **Chat & Moments** — done: bubbles 20 px with a 6 px tail corner, max 78 % wide, no shadow; mine keep the mood
   fill (contrast-checked by `chat_theme_test.dart`), theirs the raised surface + hairline. Composer field rounded
   like the bubbles, hint "Message Sara…". `PremiumCard` draws its hairline on top, so edge-to-edge photos in
   Moments cards keep it; the video placeholder is a shade off the card.
5. **Navigation + banners** — done: the tab bar floats (8 px from the sides, 64 high, radius 24, hairline, soft
   shadow) and is solid, not frosted (a full-width blur over scrolling lists is too costly on low-end phones); the
   side rail from 600 dp is unchanged. Both top banners share `BannerSurface`: frosted raised surface (24 px blur),
   radius 18, hairline, the icon in an accent disc; the love note is in the serif and its heart holds still under
   reduced motion.
6. **Quiz result ring** — done: 160 px, 8 px stroke, filling over 1.4 s (one step under reduced motion) with a sweep
   from the result's colour toward the heart; answer rows say "Matched" / "Different" beside the icon (under the
   question at big text sizes) and appear 90 ms apart.
7. **Fixed game theme** — done: violet canvas (dark `#150A30`→`#1B0A4B`, light lavender `#F4F0FF`), amber fills
   (`#FFC46B` dark / `#F2A93B` light, plum text), mint accents (`#7FD6C2` / `#1F7A68`), violet corner glow, 64 px
   option tiles.
8. **Light theme and accessibility** — done: every animation now respects reduced motion (the last one was the card
   fade-in); text up to 2× was already handled (`GentleTextScale`, layout tests at 2× on phone and tablet); new
   Settings switch "Vibrate and play a sound for love" (on by default, `loveAlertEnabledProvider`); light mode
   checked on Home, Chat, Moments, Albums, Settings, Sign in, quiz result and games.
   Bangla: Noto Serif Bengali and Noto Sans Bengali are bundled (approved by the product owner, ~1.45 MB, SIL OFL)
   as the fallbacks of Fraunces and Inter, so Bengali text keeps the serif/sans pairing; `bengali_font_test.dart`.
9. **Screen mockups** (PO's 4-screen mockup, 2026-12-22) — done: no-mood look has a soft pink glow at the top of
   every screen and white text on a deep heart-pink fill (`heartFill` → `heartFillDeep`, ≥ 4:1; the mockup's
   lighter pink with white text would fail it); tab bar without a pill, the picked tab in the accent with a dot
   above; serif page titles (26 px on the main tabs, 21 px elsewhere so headers with buttons fit at 2× text);
   `IconTile` (tinted rounded square) on Home's next-visit row, Memories' letters/doodles and game cards; game
   cards get pill tags and a round play button and keep the fixed pink on the Together tab (still mood-free,
   violet once inside a game); hairlines in the Home card and around Chat's day label, under Chat's header.
   The PO re-confirmed **full mood tint**: with a mood set, these layouts take the mood's colours.
10. **Home layout** (PO's second Home mockup, structure only, colours unchanged) — done: small "You & Sara" over a
   plain "Home"; a bigger serif greeting; the partner card is avatar + name + one line (their time, mood or
   awake/asleep, last active) with the next visit as a pill ("23 days" / "Set visit"), then three numbers: days
   together, days to the anniversary, and the **day streak** (days in a row you both answered the daily question,
   `questionStreakProvider`, one query of up to 60 question docs, the same as Wrapped's); five round quick actions
   (Send love tinted), three per row at big text; the question card's action is a small accent pill; my mood is a
   compact row (orb, "Feeling calm", "Tap to change"). The big countdown number moved into the pill.
