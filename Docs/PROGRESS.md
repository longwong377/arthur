# Progress

## Play it

| Version | Where |
|---|---|
| **Windows, the real game** | Sent as a file in the session chat. It has no lasting home yet: see `OWNER.md` |
| **Browser, reduced graphics, same rules** | [Last Lamp North](https://claude.ai/artifact/TxKRqa8c5XqtYTKqR79AM8), private to the owner. **It may not start there:** see below. Needs a keyboard and mouse |
| **Linux** | `tools/pack.sh linux`, then run `build/linux/LastLampNorth.x86_64` |

Controls are in `HOW_TO_PLAY.txt`.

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
