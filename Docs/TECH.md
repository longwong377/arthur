# Technology

**Raids on the home** (`native/sim/raid.inl`): part of `Night`. `Cast.raid` carries the errand from the week, `night_state().raid` what became of it. Attackers are side `A` (1 at the fort, 0 at the home). `lamp_tests game raid:a-b` runs them; `AIM=0..3` picks burn, steal, kill, free.

**The country** (`land.gdshader`, `place.gd`, op `tree` in `build.cpp`): the land mesh is only the lie of it; the shader paints the same ramps the ground uses. Trees come in three voxel sizes by distance (0.11, 0.2, 0.4 m) and two shapes per kind.

## Shape of the code

| Folder | What it is |
|---|---|
| `native/sim` | The simulation, in C++. Voxels, bodies, blades, wounds, computer fighters, breakage. Knows nothing about Godot |
| `native/ext` | A thin layer that lets Godot run the simulation and read its shapes |
| `native/tests` | Tests of the simulation, with no picture |
| `game` | The Godot 4.8 project: picture, sound, controls, menus |
| `game/data` | Everything tunable: materials, fighters, controls, moods, places, picture levels |
| `tools` | Scripts that make every model, sound, sky and surface, set up the machine, test, and pack builds |

**One step of the world,** 120 times a second: read each person's intent → drive the joints → move Jolt → sweep every blade between its old and new place → pass through shield, cloth, armour and tissue in order, spending energy → remove voxels → see what is still connected → make pieces → bleed, stagger, fall, die → write events for sound, picture and the log.

**Repeatable:** the same seed and inputs give exactly the same fight. A test checks this on every run, on Linux. The Windows and browser builds have not been compared with it yet. Co-op will need that.

### The parts of `native/sim` added since

| File | What it holds |
|---|---|
| `close.inl` | Hilt, fist, brow, teeth, choke, arm break, tackle, leap, and the grips on a weapon |
| `hands.inl`, `heave.inl` | Holds with a real limit of force; lifting and dropping heavy things |
| `pot.inl`, `snare.inl` | Boiling water by the litre; logs on trip lines |
| `works.inl` | What the week built, stood up in the yard with its joints and loads |
| `dread.inl`, `nerve.inl` | Fear, and hero moments, which only work through fear |
| `home.inl` | The Britons' home, from the same seed as the fort |
| `river.inl` | Moving water: buoyancy, drag, wading, drowning, and what floats off. The flat ground slab is split round every dug place (`World::ground`, `Model::pits`) so that people can stand on the bottom |

**One ground.** `build.cpp` (`ground`) and `land.gdshader` use the same noise (`h21`, `n21`) at the same places. Change one and the edge of the made ground shows again.

**A fort's kind and its random numbers.** A new kind is chosen from the seed by a hash of its own, so the older seeds keep their forts. `Gen::joined()` walks the finished plan and lays the place out again if any room or stretch of wall cannot be reached.

## Commands

```bash
tools/setup.sh
```
```bash
tools/test.sh
```
The first installs every tool on a fresh Ubuntu 24.04 machine. The second runs the test suite. `tools/look/` holds small scripts for pictures, script errors and whole nights. `tools/pack.sh` builds the versions to download, and is on hold until the game is finished (owner, 2026-12-25).

Models: `/opt/bpy/bin/python tools/art/things.py game/assets/things` and `tools/art/build_people.sh`. Skies: `python3 tools/sky/make_skies.py 3072`. Surfaces: `tools/art/make_surfaces.py`. Sounds: `tools/audio/make_sounds.py`.

## Versions

Godot 4.8-stable, Jolt 5.5.0, godot-cpp at commit `7d69bf2`, Emscripten 6.0.12, mingw-w64, Blender as a Python library (bpy 5.3.1).

Jolt is compiled into our library with its cross-platform repeatable mode. Godot's own physics is not used by the game.

## Which renderers work in the cloud

There is no graphics card. Pictures are drawn by the processor.

| Renderer | Works here | Used for |
|---|---|---|
| Forward+ (Vulkan, through llvmpipe) | Yes, about 5 to 12 seconds a picture | The desktop game. Every desktop screenshot |
| Compatibility (OpenGL, through llvmpipe) | Yes, about 1 second a picture | The browser version's look |
| WebGL 2 in Chromium | Yes | Testing the real browser build |
| Windows build with a picture | No. Wine has no graphics driver here | Only its simulation and scripts can be tested. The owner has to look |

Speeds measured here say nothing about a player's computer, so they are never reported as such.

## The picture

| Part | Desktop | Browser |
|---|---|---|
| Sky-image light and reflections | Yes | Yes, smaller |
| Physical materials with normal and roughness maps | Yes | Yes, smaller |
| Sun shadows | 4 ranges, soft | 1 range |
| Contact shadows | Yes | No |
| Corner shading, bounce from the screen | Yes, High and up for bounce | No |
| Screen reflections | Yes | No |
| Full global light | Ultra only | No |
| Fog with depth in it | High and up | Painted fog layers |
| Film tone curve, bloom | Yes | Yes |
| Temporal anti-aliasing | Every level | Ordinary anti-aliasing |
| Motion blur from real movement | Medium and up | No |
| Outlines, light bands, voxels | Yes | Yes |

Levels live in `game/data/quality.json`. **Automatic** starts at High, and steps down if the computer cannot keep up.

At High the yard draws about 6.9 million triangles in about 2,000 draw calls. That is heavy, and is the first thing to cut if a real computer struggles.

## Targets

| Target | Value | State |
|---|---|---|
| Physics step | 120 Hz, fixed | Met |
| Mid-range PC | 60 frames a second | Not measured |
| VR | 90 frames a second | Not started |
| From input to movement on screen | Under 100 ms | Movement starts within one physics step. Screen delay not measured |
| Fighters in full detail | 12 | 4 tried |

## Traps we have met

- **A comparison that only knows who comes first is not an order.** `sort_custom` put you first among 30 people and lost you among 160.
- **One collision mesh for a whole place is slow to build.** Big grounds are cut into strips and made on several threads, then joined.
- **Reflection probes run away to white** in the noon and frost scenes on this renderer. Cause unknown. Switched off in `quality.json`. A clean test scene does not show it.
- **Engine auto-exposure** latches onto one bad pixel and blacks out the screen. Not used.
- **`TIME` in a sky shader** makes Godot rebuild all reflections on every frame. We pass our own clock.
- **Leather is soft in the connection test,** so a full ring of it splits a model into separate pieces. Use straw or wood for bindings that must hold.
- **A `//` comment inside a one-line block** swallows the closing brace, or the rest of the work on that line.
- **In GDScript, `if a: if b: x` on one line** takes the `else` below it for itself. Write `if a and b:`.
- **Temporal smoothing cannot be switched back on** in this engine version once it has been off during a game. Every desktop level keeps it on.
- **Match symbol visibility with godot-cpp.** If our extension is built with different settings, the browser build crashes at start with "function signature mismatch".
- **Stiff legs make people sway.** Above about 5 Hz the legs rock the hips of someone standing still. The `idle` test watches for it.
- **Judge skill on fights you have not tuned on.** The same 72 seeds said 92%. Fresh ones said 83%.
- **One ray under the hips finds every crack.** Between two planks it saw the river bed, and a man sank through a sound bridge. A sudden drop is now checked at four points around it.
- **A route planned before falling in the river is useless afterwards.** People plan again when they get into the water, and when they get out.
