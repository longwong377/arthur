# Handoff to the next session, 2026-12-25

Read `CLAUDE.md`, then `PROGRESS.md`, then this page. Delete this page once it is used up. The branch is `claude/intelligent-edison-nb9msr`: commit and push there after every small step, open no pull request.

## What the owner has said about how to work

- Never stop and wait for the owner. Keep running the loop in Section 22. Questions go in `OWNER.md` and block nothing. Owner's feedback goes first.
- Stay on the master prompt: read and quote the governing section before building. Do not copy the reference pictures, or a picture of a milecastle the owner sent in chat (it is not in the repo and must not be).
- Everything comes from a seed. The hand-made first world and its people are gone for good.
- No Windows or browser builds until the game is finished.
- Helper agents may be used when they help. Large multi-agent workflows are off unless the owner asks for them again.
- Save often, in case usage limits run out.
- **Promised to the owner:** once the river fort works, go back to playing whole weeks from start to finish and fix what breaks, before adding more kinds of fort.

## Just finished: the fort at a river crossing

- All 24 river nights run after the last fix ended by themselves, nobody stuck. Romans held 18, Britons took 6 (9 men against 31).
- Fixed on the way: men sank through a sound bridge (the floor ray slipped between two planks); routes are planned again on entering or leaving the water; a ladder the river takes is given up; a gate barred again sends people back to the ladders.
- New, not yet judged by anyone: splash, wading and running-water sounds (made and measured, never listened to), spray, and torn-up foam in `river.gdshader` (changed after the last picture, so look at it).
- Full test suite: 253 passed, 0 failed. (The foam and the helper scripts are not covered by it.)

## Next, in this order

1. A fresh week on a river fort inside Godot: `KIND=river SITE=6 TMO=580 N=25 tools/look/dev.sh "week:1;until:fort;frames:2;live:1;frames:2;hours:3;quit"`. Not done yet. Look at the river by night too.
2. **Whole weeks end to end, both sides:** saving and loading in mid-week with built works, the ending screens, taking over as the heir, every page of the slate, balance of whole weeks and of the harder levels. The quick reckoning is a little kind to the garrison.
3. Then the rest: remaining forts (coast, mountain pass, marching camp); breaking the bridge, chains, fire rafts, damming, ice (6.7); bodies and breaches left by reckoned fights; co-op; what comes after day eight; voices; VR.

## Faults seen and not fixed

- Story lines repeat ("X finds Y in the woods"); "eleven" and "nine" are overused.
- When the heir is hurt, the main assault is reckoned without the player.
- If your job for the day is outside the walls, you still stand in the yard.
- Axe-breaker, knife and thrower won 0 of 16 against mail.
- People go nearly black against the light, and very orange in firelight. Blood on snow is in large squares. Helmets and mail have orange speckles.
- The slate has no areas, standing orders, handing off, appointing, or choice of what an attack is aimed at (7.2).
- The dog-handler has no dogs. The `froze` setting in `river.gdshader` is unused.
- Never looked at in a picture: rainy day, graves, the heir taking over, the end-of-raid and end-of-week screens, choke, leap, tackle, two-handed grip.

## Habits that save time

- Fresh machine: `tools/setup.sh engine native art`. Then build with `native/build.sh tests linux` (allow ten minutes; never two builds at once, never edit sources during one). New assets or a new `class_name` need `cd game && godot --headless --import`.
- `tools/look/dev.sh` plays without a picture, `tools/look/pic.sh <seed>` takes quick pictures. `KIND=wall|home|stone|turf|ruin|river` picks the place.
- Whole nights: `KIND=river V=1 FIELD=12,14 NR=9 NB=31 lamp_tests game night:60-61` (end not included). `V=1` lists everyone every 15 s as side, number, job, place, nerve; `TR=<man> T0=<time>` follows one man. Give every night its own timeout of about 300 s and run four at a time.
- A single command is cut off after ten minutes: run the full suite (`tools/test.sh`) in the background. With other work going on it takes longer than that.
- `game/main.gd` is not in `game/scripts`.
- Every commit needs a `Sections:` line with real section numbers (Section 2 has no subsections: write `2`).
- Not reachable from here: Wikipedia, Historic England, Canmore, roman-britain.co.uk, penelope.uchicago.edu, scarf.scot.
