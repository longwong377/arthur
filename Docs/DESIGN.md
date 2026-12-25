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

## Forts from seeds: what the master prompt says, and what was built from it

The first fort copied the reference pictures. The owner stopped it. This is the replacement (`native/sim/site.cpp`), line by line.

| Master prompt | Built |
|---|---|
| 14.1 "The same seed always starts the same way" | One number makes one plan, word for word, for the picture, the bodies and the minds. A test compares two runs |
| 14.1 "Forts follow real Roman logic, then get bent by terrain, repairs, collapse, shortage" | Round corners, a street from the north gate to the headquarters, a barrack and a store on either side, a clear way round inside the wall. Then the gate sits off centre, the stairs move, the hole in the wall is stopped with stakes, and a door or a wagon's side fills a gap in the breastwork |
| 14.1 the eight kinds of fort | **Three work:** turf and timber on a bog, half-ruined in burned fields, stone on a high moor. **Five are not built yet:** the great Wall, river crossing, harbour, mountain pass, marching camp |
| 14.1 "Different seeds demand different strategies" | Turf is easy to climb and has poles over the peat for its only firm road. The ruin has a low broken stretch. Stone is high and slow. More to come with drains, tunnels and fire |
| 3.1 "Each world has its own reason ... The wall has holes" | Fire took the stores, fever, men marched south, or the last attack. You can see which: a burned shell, graves, a barrack with made beds |
| 3.4 "when the Britons hold the headquarters" | Every fort has one, with a door on the street. It is where the garrison makes its last stand |
| 5.1 Roman home | So far: walls, gates, headquarters, barrack, granary, workshop, store, graves. **Missing:** towers, stables, hospital, bathhouse, shrine, ditches, artillery |
| 18.1 "Never treat as a rule: stone wall, tower, or brazier ... Roman soldier in a red cloak" | No battlements, no fire baskets on the wall, no red banners. The lamp is a small lantern of horn and bronze |
| 18.5 "Strong foregrounds, clear paths, landmarks, layers of depth, empty space" | One road in, tussocks, boulders or low field walls to creep behind, rows of stakes that shape the ways up, open land beyond |
| 14.1 "Test hundreds automatically" | `lamp_tests game sites:1-61` checks that every place can be walked, that nobody can get in without breaking or climbing something, and that no two are alike |

**Own ideas, kept because they serve the siege:** the wall's height decides which way in is worth trying; rows of stakes leave three lanes, so defenders know where to look and attackers know where they will be expected.

## Open questions to settle by playing

- Which control scheme should be the first one a new player meets?
- Are fights the right length? Computer duels last 20 to 40 seconds.
- Is a wound that costs you the fight ten seconds later exciting, or unfair?
