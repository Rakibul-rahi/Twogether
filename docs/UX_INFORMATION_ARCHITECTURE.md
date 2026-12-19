# UX and information architecture (Dec 2026)

Source: the UX and IA plan the product owner shared on 2026-12-19, compared with the app. Rule: the bottom bar is for **destinations, not features**; detail screens (a letter, an album, a quiz result, the doodle canvas, a game) are reached from a parent and never become tabs.

## The five tabs and the question each answers
| Tab | Question | What is on it now |
|---|---|---|
| Home | How are we doing, and what next? | Greeting and date, one connection card (their mood, their time, countdown to the next visit, days together and the next anniversary), quick actions (love, call, video, doodle, moment), today's question (one card, answered in a sheet over Home), my mood, Sunday's Wrapped card, recent activity (what needs me), the latest moment |
| Moments | What is happening in our lives? | One shared feed, newest first, grouped by day (Today, Yesterday, dates), with each person's name and local time; new moment; react to their moments (tap yours again to take it back); "Show earlier moments" loads 20 more |
| Chat | How do I talk to my partner? | Messages, seen, unsend, mute, call buttons |
| Memories | What do we want to keep? | Our Timeline, Photo Albums, Our Letters (Open When), Our Doodles |
| Together | What can we do together right now? | Play Together (three featured games, "All games"), Connect (daily question, quizzes, send a doodle), Spend time together (Virtual Date Night, Call & Play, Plan our next visit: sets the date the Home countdown shows), Grow together (bucket list, Weekly Wrapped) |

Calls are global: started from Home or Chat, shown on their own screen, and the games open inside the call.

## Decisions (product owner, 2026-12-19)
- Steps 1-3 of the plan are done: Memories as the scrapbook (Albums and Timeline moved from Together), the Together landing with game cards and categories, and the Home reorder.
- **Games stay asynchronous** (played at your own pace, so a partner in another time zone can answer later). Only Draw & Guess and date nights need both of you. No lobby is added to every game.
- **During a video or voice call there is an option to play at the same time**: "Play in sync" (on by default in a call). Each round then waits for the partner's answer before the next one starts, with a "Don't wait" escape for that round. It is a setting of the phone and is not stored; outside a call nothing waits.
- **New games are on hold** (Emoji Decode, 20 Questions, Memory Match, Charades, Guess the Song). Guess the Song would need a licensed music source and probably a new package.
- Doodles: creation can start from Home (quick action) or Together (Send a doodle); the saved result lives in Memories, under Our Doodles.

## Where each screen lives (routes are unchanged)
Sign in, onboarding and pairing: the auth flow. Albums and album viewer: Memories, Photo Albums. Timeline: Memories, Our Timeline. Letters (list, write, read): Memories, Our Letters (the screen is titled "Our Letters"; its "Open When" card is the entry). Doodles list: Memories, Our Doodles (keeps the latest doodle each of you sent, by decision); the canvas opens from Home or Together. Quizzes (hub, play, result): Together, Connect. Games, date nights, bucket list, Wrapped: Together. Settings: from the avatar on Home, outside the bottom bar.

## Roadmap status
| Plan phase | Status |
|---|---|
| P1 Navigation cleanup | Done (Memories and Together reorganised, routes kept) |
| P2 Together foundation | Done (landing, categories, reusable game cards, one session pattern) |
| P3 Initial games | Done (Would You Rather, Couple Trivia, Who Is More Likely To, Finish My Sentence, plus Draw & Guess) |
| P4 Call integration | Built (Play in a call, Join banner, in-call date night, Play in sync); needs a device test on two phones |
| P5 Retention layer | Weekly Wrapped, Virtual Date Night, Bucket List done; daily challenges and shared achievements not started (need a plan and a data model) |

Not done from the plan: call history in Chat ("later"), comments on moments ("later"), a "Brain games" category (no game yet, so the filter is hidden).
