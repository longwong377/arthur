# Design: summary, risks, decisions

## The game on one page

**AD 180. One fort, two sides, eight days.** Romans hold it until fresh troops arrive at sunrise after the eighth night. Britons destroy it before then. Both sides know the count. Nobody knows when the attack will come.

**You are one person.** You eat, work, stand watch and fight beside the same few people. You may start as a fighter, the leader of eight, or the one in command, and you rise or fall from there. You always fight with your own hands.

**Four games working as one**

1. **The fight.** Physical melee. Damage comes from what hit, how fast, at what angle, how sharp it was, and what was in the way. No health bars, no canned finishers, no hidden strength.
2. **The siege.** Over, through, under, inside, hunger, nerve. Every goal has many answers, planned around a table in the world and carried out by people who may fail.
3. **The place.** Build freely from real parts, and strip the fort to save it. Never enough people for everything that must be done tonight.
4. **Surviving, with people.** Everyone has a name, habits, ties and fears. Then you lose some of them.

**One simulation carries all of it:** the same bodies, materials, people and rules serve every mode, both sides, and the computer's fighters.

**What a run feels like:** about 45 minutes a day, six hours in all. Quiet, dread, work, a sound in the dark, violence, silence. Afterwards the ruins, graves, scars and grudges stay, and you can go again, even against the person you used to be.

**How it looks:** very fine voxels, stepped black outlines that fade with distance, bands of light over rich texture, soft air. Never big cubes. **How it sounds:** you could follow a night with your eyes shut.

**What must never happen:** invented strength, faked hits, scripted disasters, enemies from nowhere, a child in danger, sexual violence, the name "Picts", or a feature dropped without the owner's word.

## The five hardest risks

### 1. The fight feels like fighting a ragdoll
Physical fighting can be true and still feel drunk, slow, or random.
- **Plan:** tune by numbers first, then by the owner's hands. Every build tests that true edges cut and flat blades slap, that skill beats clumsiness, and that nobody falls over for nothing. Three control schemes stay switchable until one wins. F8 sends the last seconds of a fight back as text.
- **Now:** the good computer fighter won 156 of 188 decided duels (83%). The target is 90%. **Not known:** how it feels in the hand. Only the owner can say.

### 2. Everything at once, on an ordinary computer
Cut-anywhere bodies, breakable buildings, eighty warriors, and rich light all want the same machine.
- **Plan:** four levels of detail for people, with people raised to a higher level before anyone can touch them. Settled things sleep. Slow work lives in C++. Every picture feature has a level in `quality.json`, and an automatic setting lowers it when a computer struggles. Measure on real machines before adding more.
- **Now:** four fighters at once in the game. **Not known:** speed on a real graphics card. There is none here.

### 3. Building that is free, strong, and quick
Free joints, real loads, moving parts and destruction, in a fort people live in and fight in.
- **Plan:** one part-and-joint system for beams, traps and engines. Loads run through a graph of joints, not through physics for every beam. Parts become physical only when they move, carry a changing load, or break. First test: one gate, one pile of parts, ten different answers.

### 4. A hundred people who are truly people
The people, the place and the war must collide into stories without becoming noise.
- **Plan:** build the smallest honest version of the whole eight days early, with thirty people who eat, sleep, work, fear and remember. Run it thousands of times without a picture. Every outcome must be explainable from its log. Add depth only where a player can see it and act on it.

### 5. One team, everything in scope
The likeliest failure is polishing the sword and never reaching the siege.
- **Plan:** in any three sessions, at least one extends the path from fight, to night, to siege, to all eight days. Nothing is built twice. Bugs that do not block play are logged and time-boxed. `FEATURES.md` keeps the whole promise in view.
- **This session's lesson:** hours went into a mirror-reflection bug. It is now switched off, logged, and waiting its turn.

Close behind: believable recorded speech for everyone, a legal check of the rivals system, and VR that nobody here can wear.

## Decisions

| Decision | Why |
|---|---|
| Godot 4.8 with Jolt compiled into our own C++ library | Godot runs and exports from here. Owning the physics step gives 120 Hz, exact repeats, and tests without a picture |
| The simulation knows nothing about Godot | Fights, and later whole runs, can be tested by the thousand |
| A person, a barrel and a sword are the same kind of object: voxels with materials | One cutting system for flesh, straw, wood and mail |
| Computer fighters use exactly the player's inputs | Nobody has hidden strength |
| Computer fighters see late, and only what is visible | Being fooled must be possible |
| Voxels are drawn as smooth-shaded stepped surfaces, not cubes | Fine detail without the toy look |
| Full physical light on every material, with the outline and light bands on top | The owner asked for a modern rendering pipeline, and the master prompt says the style never changes. Both hold. Bands are a setting, and 0 is purely physical light |
| Screen shimmer matters more than sharpness | Outlines and textures must not crawl |
| No engine auto-exposure | One bad pixel could turn the whole screen black. Each mood sets its own exposure |
| Rooted things are cut by blades, never shattered | A post should be hacked away |
| A staggered fighter can still cover up | One cut must not lock you out of the fight |
| Fighters may win by armour gaps, bleeding or a stagger | Skill should show in where the blade goes |
| Sounds, skies and surface textures are made by our own code | No licences to clear, and all can be rebuilt |
| Titles, menus and the lamp cursor are our own | The interface in the reference pictures is ignored, as asked |
| All four modelled people are adults | Section 23.5 |

## The eight days without a picture

`native/sim/folk, lore, fray, week, work, war, words, teller, table` and `game/data/{names,traits,places,goods,clans,jobs,builds,plans,week,events}.json`. How to call it is written at the top of `native/sim/week.h`.

| The master prompt says | What was built |
|---|---|
| 3.3: "Nothing is scheduled except the end." | Each leader sets himself an hour from his nature, his plan and luck, and keeps it secret. Nothing else decides when an attack comes |
| 3.4: "Living Romans still hold the fort when the reinforcements arrive" and "the fort is destroyed before they arrive" | Three endings: held, destroyed, and taken but not destroyed in time, which neither side wins. A fallen fort goes on until the eighth morning, unless nobody is left to take it back |
| 4.1: "The sky, hunger, healing, and other people's work run on a faster clock" | One step is one hour. A fight is settled in minutes inside that hour |
| 5.3: "The four things that decide everything" | People, food, materials and morale are counted from real people and real stores. No side has a hidden number |
| 5.4: "Rank decides how much of the place you run" | Every order names who gives it, and is refused in plain words when the rank is too low |
| 6.8: "using only what his side could know" | Commanders plan from beliefs with an age and a source. The data loader refuses a plan that reads the enemy's true state, and a test changes the enemy's real state to see that nobody's mind changes |
| 6.8: "Repeat a trick and he answers it within a day or two" | Each side keeps a wariness for each trick. It rises only when the trick was noticed |
| 13.7: "you carry on as one of your own people" | `heirs()` and `carryOn()`. Never an enemy |
| 14.4: "explain any outcome step by step" | Every line of the log names the earlier lines that caused it, and `explain()` reads them back |
| 15: "It never decides either side's plans" | The storyteller has dice of its own. Stories are data: who can be in one, when it can happen, what people may choose |
| 21.1: "Distant army: crowd with statistical combat" and 23.1: "Long simulations use a fast fight model" | `fray()` settles a fight from people, places and parties in about a millisecond. The real-time night can take its place through `due` and `settle()` |

**Own ideas, and what they improve:** a leader's secret hour (the night: nobody can predict it); seen raiders are chased (the siege: raids cost something); the last night asks for less certainty (the siege: "it has to be now", 3.1).

**Numbers the master prompt leaves open** are in `game/data/week.json`, each with its reason beside it.

## Open questions to settle by playing

- Which control scheme should be the first one a new player meets?
- Are fights the right length? Computer duels last 20 to 40 seconds.
- Is a wound that costs you the fight ten seconds later exciting, or unfair?
