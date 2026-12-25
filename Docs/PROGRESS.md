# Progress

## Play it

| Version | Where |
|---|---|
| **Windows, the real game** | Sent as a file in the session chat. It has no lasting home yet: see `OWNER.md` |
| **Browser, reduced graphics, same rules** | (link added after publishing) (private to the owner). Needs a keyboard and mouse |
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
| Falls and shoves without a body exploding | 1,011 of 1,011 |
| Back on their feet within five seconds | 23 of 24 |
| A skilled computer fighter beats a clumsy one | 58 of 63 decided (92%). 9 undecided after 75 seconds |
| Two clumsy fighters beat a skilled one standing still | 5 of 8 |
| The same fight twice gives the same result | Pass, on Linux |
| Pictures seen, desktop renderer | All four skies, title, fight |
| Pictures seen, real browser build | Title, starting a fight, moving, swinging |
| Exported Linux build | Seen: title and fight |
| Exported Windows build | Starts and closes cleanly without a picture. **Its picture has not been seen** |

### Broken or missing

- **Mirror-ball reflections are off.** The reflection probe turns white in the noon and frost skies. Screen reflections and sky reflections still work.
- **One person in 24 is slow to get up.**
- **Undecided duels:** about one in eight goes past 75 seconds.
- **Speed on a real graphics card is unknown.** High quality draws a lot. It lowers itself if a computer struggles.
- Horns, the title music and other sounds are placeholders. Nobody speaks.
- A controller is supported in code but was never tried.
- The first-person view is rough.

### Next

1. Your feedback, first.
2. The path from fight to night: walls you can climb and fall from, a small group on each side, orders, fire that burns, and fear.
3. Grabs, throws and finishing the fallen.
4. Find why the reflection probe runs away.
5. Speed, once it has run on a real computer.
