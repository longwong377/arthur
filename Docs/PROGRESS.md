# Progress

**No builds are made until the game is finished** (owner, 2026-12-25). It is run, looked at and measured here instead. Every world comes from a seed.

## Where it stands, 2026-12-25

### Works, seen or tested

| What | How it was checked |
|---|---|
| **Eight days from a seed, either side,** in the game. A slate shows people, work, stores, building, the enemy as you believe them to be, and tonight. Time runs by the hour | Seen in a picture. The rules alone: 300 weeks, Romans 132, Britons 144, the rest neither |
| **The week walks into the night.** When a fight reaches the fort and you are in it, its own named people stand in the real yard, and what happens to their bodies is what happened | One raid carried through and back without a picture. **No whole week has been played by hand yet** |
| **One night at the fort,** from either side: watch, alarm, walls, gate, ladders, ram, fire, fear | Seeds 60 to 62: two held, one taken |
| **Building by hand and with a crew:** chalk, then timber, joints and loads | 22 checks, and pictures from chalk to barricade |
| **Three kinds of fort** from any seed | Walkable and closed in the seeds tested |
| **Twenty-two different people,** eleven a side, with weapons, shields, horns and masks | Contact sheet: `shots/people.jpg` |
| **The fight:** aim, shields, seizing, dragging, tripping, throwing, seven ways of fighting, practised pairs | Tests below |

### Broken or missing

- **Up to six Romans and eight Britons stand in the yard.** The rest of the battle is reckoned quickly around them.
- **Only fights at the fort can be fought by hand.** Meetings in the open and raids on the Briton camp are reckoned.
- **The quick reckoning has never been checked against the real fight,** which Section 23.1 asks for.
- **Between fights you give orders on the slate.** You cannot yet walk the fort by day, stand a watch in the week, eat with your eight or work with your hands there.
- Five kinds of fort, the Briton home, the village and the valley cannot be visited yet.
- Bows and slings do not shoot.
- What happens after the eighth day is not built. Nor is co-op.
- Horns, the title music and other sounds are placeholders. Nobody speaks.
- Mirror-ball reflections are off: the probe turns white under bright skies.
- Speed on a real graphics card is unknown. A controller and VR are untested.

### Next

1. Your feedback, first.
2. Play a whole week by hand here, and fix what breaks.
3. A day you can walk through: the fort by daylight, with the week's people at their work.
4. Check the quick reckoning against real fights.
5. The Briton home, then the other kinds of fort.

## Session one

### Works

- **The fight.** Two to four people with swords and shields in a yard, as either side. Every hit is worked out from the blade's real path: edge, flat, speed, armour, flesh and bone. People stagger, fall, get up, lose limbs, bleed out and die.
- **A whole small game:** title screen, win, loss with the cause of death, restart, pause, settings, and saved settings.
- **Three control schemes,** changed on the title screen.
- **Four skies:** rainy night, frost at dawn, summer noon, ember dusk.
- **Things to smash:** barrels, crates, stools, pots, and a practice post you can hack away.
- **The rendering upgrade:** light from sky images, physical materials, contact shadows, screen reflections, film tone, bloom, temporal smoothing and motion blur, on every object.
- **Builds for Windows, Linux and the browser.**

### Tested

| Test | Result |
|---|---|
| A true edge cuts, a flat blade slaps, armour stops the same cut | Pass |
| Swings lead with the edge | 72 of 72 |
| Falls and shoves without a body exploding | 1,004 of 1,004 |
| Back on their feet after the falls | 24 of 24 |
| Left alone for 30 seconds, people stand quietly | Pass |
| A skilled computer fighter beats a clumsy one | **Fail.** 156 of 188 decided (83%). The target is 90%. 28 of 216 were undecided after 75 seconds |
| Two clumsy fighters beat a skilled one standing still | Pass. 23 of 36 |
| The same fight twice gives the same result | Pass, on Linux |
| Pictures seen, desktop renderer | All four skies, title, fight |
| Pictures seen, real browser build | Title, starting a fight, moving, swinging. Run on this machine, not on claude.ai |
| Exported Linux build | Seen: title, fight, slow practice, changing the sky, the feedback note |
| Exported Windows build | Starts and closes cleanly without a picture. **Its picture has not been seen** |

### Broken or missing

- **Mirror-ball reflections are off.** The reflection probe turns white in the noon and frost skies. Screen reflections and sky reflections still work.
- **Skill does not win often enough.** I wrote down 92% too early: it came from the same fights I had tuned on. On fresh fights it is 83%.
- **The browser link may refuse to start.** claude.ai's receipt says the owner can load the game's data files. My check of the page was refused them. If so, the page says "It would not start". A home on GitHub Pages would settle it: see `OWNER.md`.
- **Undecided duels:** about one in eight goes past 75 seconds.
- **Speed on a real graphics card is unknown.** High quality draws a lot. It lowers itself if a computer struggles.
- Horns, the title music and other sounds are placeholders. Nobody speaks.
- A controller is supported in code but was never tried.
- The first-person view is rough.

### Next

1. Your feedback, first.
2. Make skill win nine times in ten.
3. The path from fight to night: walls you can climb and fall from, a small group on each side, orders, fire that burns, and fear.
4. Grabs, throws and finishing the fallen.
5. Find why the reflection probe runs away.
6. Speed, once it has run on a real computer.
