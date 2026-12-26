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
| 14.1 the eight kinds of fort | **Five work:** turf and timber on a bog, half-ruined in burned fields, stone on a high moor, the great Wall, a river crossing. **Three are not built yet:** harbour, mountain pass, marching camp |
| 14.1 "Different seeds demand different strategies" | Turf is easy to climb and has poles over the peat for its only firm road. The ruin has a low broken stretch. Stone is high and slow. More to come with drains, tunnels and fire |
| 3.1 "Each world has its own reason ... The wall has holes" | Fire took the stores, fever, men marched south, or the last attack. You can see which: a burned shell, graves, a barrack with made beds |
| 3.4 "when the Britons hold the headquarters" | Every fort has one, with a door on the street. It is where the garrison makes its last stand |
| 5.1 Roman home | So far: walls, gates, headquarters, barrack, granary, workshop, store, graves. **Missing:** towers, stables, hospital, bathhouse, shrine, ditches, artillery |
| 18.1 "Never treat as a rule: stone wall, tower, or brazier ... Roman soldier in a red cloak" | No battlements, no fire baskets on the wall, no red banners. The lamp is a small lantern of horn and bronze |
| 18.5 "Strong foregrounds, clear paths, landmarks, layers of depth, empty space" | One road in, tussocks, boulders or low field walls to creep behind, rows of stakes that shape the ways up, open land beyond |
| 14.1 "Test hundreds automatically" | `lamp_tests game sites:1-61` checks that every place can be walked, that nobody can get in without breaking or climbing something, and that no two are alike |

**Own ideas, kept because they serve the siege:** the wall's height decides which way in is worth trying; rows of stakes leave three lanes, so defenders know where to look and attackers know where they will be expected.

## Building: what the master prompt says, and what was built from it

Section 7.1, in `native/sim/frame.*` (the loads), `works.*` (timbers in the world, the crew) and `game/scripts/builder.gd` (the player's hands).

| Master prompt 7.1 | Built |
|---|---|
| "Cut them to any length, set them at any angle, and join them with pegs, notches, nails, rope, or mortar. Each joint has real strength" | Posts, beams, poles, planks and stakes, at any length and angle. Pegs, nails, rope, notches, a post dug into the earth, or simply laid on top. Each joint can be pulled, sheared or turned apart. **Missing:** mortar, stone, turf, clay, hides, woven branches, thatch, doors and wheels as parts |
| "Weight travels down to the ground" | Every timber is a beam in a frame solved for bending, push and pull. People standing on it, leaning on it and hitting it are loads. The worst joint or timber breaks first, then the rest is worked out again |
| "Good framing stands for years, and bad work creaks, sags, and falls" | A long beam pegged at one end comes down. A shorter one with a brace stays. **Missing:** the sound of creaking, sagging you can see |
| "Chalk marks and creaking show what's under strain, with a clearer optional view" | In build mode, strokes appear across any timber above 40% of what it can bear: bone, then ochre, then red |
| "Helpful snapping makes clean work easy. Turn it off to place anything anywhere" | Ends, thirds and middles of timbers, level, upright, 5 cm lengths. One key turns it all off |
| "Placing a beam takes seconds" | Two clicks: one end, the other end |
| "Your people build with you. Do the clever part, show them the rest, and they carry, dig, and finish it" | Chalk is the order. Whoever is "with me" fetches the nearest timber long enough, saws it, carries it with a mate if it is heavy, raises it and fixes it. They wait for what must stand first, and say so when it will not hold |
| "Their skill, tiredness, and mood show in the result" | Skill sets how fast and how strong the joint is, breath sets the speed. **Missing:** mood |
| "Tear the fort apart to save it" | Any timber somebody raised can be taken down again. **Missing:** the fort's own buildings |
| "Moving parts" | **Not built yet** |

**Decisions**

- **Plans are orders, not magic.** Nothing appears. If nobody brings the timber, the chalk stays chalk.
- **You can lend a hand** like anybody else: take one end, and your people follow you.
- **Struck while drawing, you are back in the fight at once.** The chalk is dropped.
- **A post in the ground gives before it goes.** Hard blows loosen it first. Own idea, marked Invented: it keeps one stray knock from ending a barricade, and lets a ram win by patience.
- **Joint and timber strengths are our estimates** for green oak, ash and alder worked by hand. They need an expert's eye: see `OWNER.md`.

## People on their feet

Section 9: "Muscles drive a physical skeleton that balances, stumbles, braces, and catches itself." It balanced well enough in a duel and badly on an errand. Three tests now guard it: `turns` (80 turns on flat ground), `stroll` (six people walk a fort for a minute) and `walls:6` (down the stairs). The falls that were left were traced and were not trips over rubble: people walked off the side of a stair, or were shoved off the wall by a friend coming the other way.

- **A stair has an edge.** People keep to the middle of it. **Open:** somebody who steps aside at its foot can still end up beside it and try to climb its flank.
- **Meeting on the wall.** Section 6.7: "Hook a leg and tip him over" is for enemies. Friends pass each other on their own right, and keep off each other's heels. **Open:** a stair is too narrow for this, and two who meet there can still knock each other down. Own idea: it serves the people and the siege, because the wall walk is where both meet.
- **An edge comes first.** Somebody being carried towards a drop steps back before anything else. **Open:** in fort 61 (stone) a stretch of the wall walk near the north-east corner, about 1 m by 0.3 m, loses its floor during the night, and a man drops into it. It is whole when the night begins. The cause is not known yet.
- **Climbing, Section 6.1:** "Ladders, ropes, hooks, a climb in the rain". A climber's hips must clear the highest thing in the way, not only the floor behind it, and with one shoulder against a merlon he feels his way across to the gap. He hauls himself up; he is not thrown up.

**A leg taken from under him.** Section 8.3: "Throw, trip, tackle, choke, break joints, headbutt, bite, gouge, and stomp. Leverage and footing decide it." The strength that keeps a trunk upright is braced against two legs, so it goes when one of them is taken. While a leg is gone (`Foot::gone`), the trunk has only its own strength, less of it reaches the ground, and his weight and his own speed carry him past the foot he has left, by the same rule as a pull in `lever()`. Standing well, he shakes. Dragged as well, he is thrown. Running, he tips over with balance to spare. A foot he was about to land on counts for as much as he is moving. Nothing decides that he falls: his feet do. The one who trips has to work for it: he sinks on the leg he stands on and sends his hip after the foot, or it passes in front of the shin. `hands` in the tests guards all of this. The strength, the sink (9 cm) and the turn of the hip are our estimates.

## Who is here tonight

`game/data/fighters.json` says who there is; `musterRoll()` in `native/sim/night.cpp` draws the garrison and the war band from the night's seed. Tests: `roll`, `kit`, `everyone`.

| The master prompt says | What was built |
|---|---|
| 11.2: "Each kind changes how you must fight, and you can tell them apart by outline and sound. Different kinds turn up in different runs." | Twenty-two kinds, eleven a side. Whoever has had the fewest turns comes next, never like the last two, and someone who fights in a way nobody here does yet is likelier |
| 11.2, the two lists of fighters | Each person has a way of fighting from `styles.json`: the legionary closes and steps on you, the giant throws people, the stalker waits for an opening |
| 13.1: "Everyone is a named person with a face" | A recorded name from `names.json`, of the right people, that nobody else has that night. Syrian names for the archer, Dacian and Thracian for the Dacian |
| 13.1, the leaders | The officer leads the fort and the war leader leads the band, always, so rank can be seen. The player who starts in command looks like it |
| 5.1: "a few others such as the commander, surgeon, smith, and cook" | One in six of the garrison is a helper: surgeon, smith or brewer. They start in bed, not on the wall. None of them is ever in a war band |
| 6.1: "a climb in the rain" and 11.2: "Climbers" | Whoever climbs for a living goes over the wall with bare hands instead of carrying the ram. Heavy axes go to the ram |
| 10: "composite bows, slings" | **Not shooting yet.** The archer fights with a short sword (`sidearm`) until bows work |

**Own ideas:** the brewer lays hands on people like a giant does, because she throws drunks out for a living (the people); the oath-man fights like a shield man and has more nerve than anyone, which is how "don't stop when they should" was read (the fight).

**Not finished:** getting over a bare wall by hand ends in a fall off the inner edge of the walk for about 3 people in 22, and not always the same ones, so the test `everyone` fails on that line (ladder and gate: 22 of 22). Long axes and the falx are swung with one hand. Two people of the same kind have the same body, which can show in garrisons of ten or more and war bands of nine or more (the night is six against eight). The dog-handler has no dog, and nobody throws a javelin.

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
| 15: "at least 200 small, 80 medium, and 25 large kinds, changing with the people, place, weather, and side" | Stories live in `events.json` and the files its `more` list names: the garrison, the clans, and the larger ones for both. The same thing never happens to one side in two stories: where two said the same, one went |
| 21.1: "Distant army: crowd with statistical combat" and 23.1: "Long simulations use a fast fight model" | `fray()` settles a fight from people, places and parties in about a millisecond. The real-time night can take its place through `due` and `settle()` |

**Own ideas, and what they improve:** a leader's secret hour (the night: nobody can predict it); seen raiders are chased (the siege: raids cost something); the last night asks for less certainty (the siege: "it has to be now", 3.1).

**Numbers the master prompt leaves open** are in `game/data/week.json`, each with its reason beside it.

## The day on foot (sections 4.1, 4.3, 7.2, 13.1, 13.2, 17.4)

| The master prompt says | What was built |
|---|---|
| 4.1: "Each of the eight days takes about 45 minutes" | An hour of the week is 105 seconds in the yard. An hour spent asleep or settled in goes much faster. Those speeds are own numbers, to tune by playing |
| 4.1: "Everyone else keeps working too" | The week decides who is where and what they do. Everyone in the fort walks there and does it with their hands: hammering, carrying, digging, stirring, mending, tending, standing guard. Those outside leave through a gate and come back through it |
| 4.3: "Settle in to let slow time drift past" | One key. Moving, or anything serious, ends it |
| 4.3: "the game picks up at whatever wakes you, or at morning" | Sleep at any bed. Heavy news or an attack wakes you |
| 4.3: "cold hands, wet clothes, and heavy eyes. You can fall asleep standing up" | On watch in the dark without enough sleep, your eyelids close over the picture. Walking, turning and talk hold it off. Stand still for about half a minute and you sleep on your feet: wake within five seconds and nobody knows; later, whoever saw it may tell. Hours run from the slate still leave it to chance. Cold hands and wet clothes do not get in the way yet |
| 7.2: "A fighter manages himself" | Stand where work is being done and lend a hand: it becomes your work for the hour |
| 17.4: "People talk about what really happened" and "Lines are short, human, and specific" | `talk.json` holds the words. A line is used only when it is true of that person at that moment: a wound, a fear, a rival, a memory, something overheard. The pressing things come first, and nobody repeats themselves until they have run out |
| 7.6: the place people move through | Forts this small have no house of their own yet for a hospital, a bath, a workshop or a stable. Until they do, that work shares other places. This is a gap, not a decision |
| 6.10 and 21.1: "Major assault: 40 to 120" people | At most ten Romans and twelve Britons stand in the yard at once. As they fall or run, the next come: Romans from their beds once the alarm is up, Britons from the dark. The attackers call it off when they have lost about as many as people will bear |

**Own ideas, and what they improve:** blades at rest never hurt a friend (the fight: accidents nobody caused are not a story); news reaches you by word of mouth from whoever is nearest (the people).

## The Briton home and their day (sections 5.2, 6.2, 14.1, 3.4, 4.1)

| The master prompt says | What was built |
|---|---|
| 14.1: "It creates the land, the fort, the clans' homes, both peoples" | `makeSite(seed, "home:…")` makes the Britons' ground from the same seed as the fort. Only one kind so far: a hillfort whose old bank has a new palisade, with the clans' camp below it. A plan where somebody's work cannot be walked to is thrown away and drawn again |
| 5.2: "a hillfort or lake village with farms, forest camps" | Hall, houses, granaries on posts, smithy, pens, washing. The other seven kinds in 14.1 are not started |
| 6.2: "a model of the fort made of sticks, stones, and mud beside the fire" | It stands by the great fire and copies the real fort of that seed. It cannot be used yet, and shows more than the scouts have seen. Both are gaps |
| 5.2: "Give their homes, jokes, work, and rivalries the same care" | Britons have their own lines in `talk.json`. What is common to everybody is shared |
| 21.1: people move between levels of detail | A camp holds up to 160. At most 27 stand in the flesh by day: you, your band, the leaders, then somebody at every kind of work. The rest are somewhere else as far as the eye goes |
| 4.1: "Britons choose… or stay home and guard your own people" | When your people go to the fort you go too, unless you say on the slate that you are staying. Those you eat with like you a little less for it. Over 60 weeks: about five fights a week with you in them, the first after about a day |
| 3.4: "If the fort falls early, it isn't over yet" | Once they hold it, the Britons plan nothing against the fort. They break and burn it, and go through the woods for the last of the garrison. Over 100 weeks it is 26 hours from the fall to the end |
| 7.6: "Give the hillfort and village the same memory" | Scars and graves are kept for each ground separately and saved together. Benches do not yet go into the ram |

**Own ideas, and what they improve:** the bank's two ends overlap, so whoever comes in is led along under the palisade (the siege: a place to defend); each clan has its own post by its shelter (the people: you know whose fire you are at); painted walls and bull skulls on the gate (the look).

### Rome comes in the night too (sections 4.1, 6.3, 6.7, 14.5)

> "Go in, burn something, steal someone, scare them, watch and learn, or stay home and guard your own people, because Rome comes in the night too" (4.1)
> "**Strike out.** Burn their engines, bring in supplies, hit their camp, or kill the one leader holding the clans together." (6.3)
> "Charge downhill into the ditch | Cut the water, climb the forgotten side | Roll logs, use crooked gateways" (6.7, the hillfort)
> "Burn a siege camp before it's ready" and "Break prisoners out of the fort" (14.5)

- When the week sends Romans into the camp, that night is fought by hand from either side. It is the same night, bodies and rules as at the fort (rule 3 of Section 2). `native/sim/raid.inl` holds only the two minds that differ: the raider and the woken camp.
- **Raiders** start at the edge of the trees and do what the week sent them for: burn, steal, free or kill. If what they want lies deep inside, they look for a place where the bank can be climbed and nobody is posted. Loot slows whoever carries it. They leave the way they came.
- **The camp** has a few people awake at posts and the rest in bed. Somebody asks "Is that you?" before anybody shouts. Then the horn, people half dressed, a hunt behind every hut, and hands to put out the fire.
- What was burned, taken and freed, and who died, goes back into the week.
- **Not there yet:** prisoners in the pit are not bodies you can lead out by the hand, no dogs, nobody can be taken alive, and cattle cannot be driven through the camp.

### The country round about (sections 14.2, 18.5, 18.6)

> "**Never accept** ... empty terrain, repeated tiles" (18.6). "If anyone says Minecraft or Roblox, it has failed" (18.2).

- Trees grow from a rule: a trunk that wanders, boughs that fork, leaves where twigs end. Five kinds, each its own outline. In frost and snow only the pines keep their leaves.
- The land past the made ground wears the same grass, moss, mud and water as the ground underfoot. The moor has heather and boulders, the bog pools and reeds, the farmland small ridged plots. Sources in `HISTORY.md` 5.3.
- **Own idea:** the ridged plots stand among open rough grass rather than hedged fields, because that is what the finds describe. It serves the place: an ambush can lie in a furrow later on.

## The new moves (sections 8.1 to 8.3, 11.2, 13.2)

- "Grip limbs, hair, armor, straps, shields, ledges, and weapons, including his" (8.3): `hands.inl` seizes, drags, trips, throws and stomps. Leverage and footing decide it.
- "Each kind changes how you must fight" (11.2): seven ways of fighting in `styles.json`. A test tells them apart by what they do, not by name.
- "Every pair should develop its own habits" (13.2): two people who have practised read each other's cues. Two of them beat one stronger man more often than two strangers do. Equal pairs against each other show no gain yet, which falls short of 13.2.
- "Separate inputs for grab, kick or shove, and changing edge or grip" and "hold to aim the point, release to drive it in" (8.1): the player now has all of them. One key is the right foot: it kicks, stamps on whoever lies there, or takes the leg of whoever you hold. Right button during your own blow takes it back, which is the feint.
- "If an enemy is wearing it, you can take it off his body" (8.6): anyone can take up a fallen weapon or shield, the same one with its notches. A disarmed fighter goes for what lies near. Armour cannot be taken off yet.
- "Learning prompts until you've learned them" (19): `lessons.json` shows one thing at a time, when it would help, and stops once you have done it a few times. The page "What your hands can do" lists everything.
- People and things are checked to be one connected piece as made (`lamp_tests whole`). Before that, a loose boot sole or belt knife counted as a severed part of the body and killed its owner.

## Bows, slings, javelins and throws (sections 8.1, 8.2, 8.3, 10, 11.2, 2)

- "Bows, slings, and throws: hold to aim, release to loose." (8.1) With a bow or sling in the hands, the attack button draws and letting go sends it; the thrust key does the same. G held and let go throws whatever is in the right hand. X changes between the shooting weapon and the blade. Right button, or guard, lets the string down unshot.
- "Everyone plays by the same rules." (2) A shot is a real thing with weight, a point and drag. It passes through shield, cloth, armour and flesh by the same steps as a blade (21.3), sticks, drops or is taken up again. Bots draw, tire and miss with the same arms.
- "Archers who never miss a lit target" (11.2): not a rule in the code. An archer's error grows with darkness, haste and lack of skill, so a lit target at a sensible distance is nearly always hit.
- "Shields splinter, trap weapons, and grow heavy with javelins." (10) A javelin that sticks stays, and its weight hangs on the arm that holds the shield.
- They hold back "from fear, lack of space, or worry about hitting a friend" (11.1): nobody looses while one of their own stands in the line of the shot.
- "Help reads your intent for aim" (8.1): help allows for the fall of the shot, so it goes where you look. It can be turned off in the settings, and then you aim above the target yourself. A small aiming mark is there for those who want it, and is off (19: nothing on the screen in a fight by default).
- The camera comes up behind the drawing hand and narrows its view while you aim (own idea, for the fight: you see along the shaft and lose sight of the flanks).
- "Impossible saves: bat a knife from the air, or catch a spear and send it back." (8.2) A guarding or swinging blade that meets a missile knocks it aside, and an empty left hand that is grabbing at the right moment closes on it. "One spear can take two men if they stand badly" (8.3): what still has speed after the first body goes on. Neither has been seen in a picture yet.
- "Light pushes it back, so Britons put lights out and Romans keep them burning." (12.1) The great lamp stands on an iron let into the walk. Only a hand or a blade puts it out; attackers who reach it do, and a Roman can light it again unless the iron is cut through. Darkness wears nerve away more slowly than it did: a garrison used to run from a wall nobody had reached.
- Not there yet: arrows that are fire arrows (6.5), a Roman slinger with whistling lead (10; the sound is made, nobody carries it).

## The place remembers (sections 7.6, 2, 13.6, 7.2)

- "Every burn, patch, bloodstain, and rebuilt corner stays for as long as you play in that world." (7.6) When you leave the ground, the week writes down how it differs from the fort as the seed made it: voxels gone, charred, mended or stained, doors, loose things, built timber, and the dead with their wounds. When the ground is raised again, that is laid back. The fort itself is never saved, only the changes.
- "Nothing vanishes" (14.3) has two exceptions, both own ideas to keep a yard usable: splinters nobody could name are swept up, and gear left lying is gathered after 20 hours. Ladders left leaning are laid flat.
- A roof stands as whole as the week says it is. Straw that burnt and was mended shows lighter.
- What broke in a fight you fought is what you saw break. The quick reckoning no longer adds its own damage to it.
- "Absence stays" (13.6): the unburied lie where they fell. Each Roman buried gets a mound and a marker by the road outside the south gate. The attackers share one long mound. This is Invented; see HISTORY.md.
- "You can lift the camera over your fort or camp and run it from there" and "One button puts you back in your own body." (7.2) The slate hangs over the living yard. Hours you let pass are seen to pass, and holding L puts the slate aside.

**Not there yet:** people killed in fights that were only reckoned leave no bodies in the yard. A second wall, stakes and traps ordered on the slate do not stand in it. Walls cannot be breached in a fight.

## Open questions to settle by playing

- Which control scheme should be the first one a new player meets?
- Are fights the right length? Computer duels last 20 to 40 seconds.
- Is a wound that costs you the fight ten seconds later exciting, or unfair?

## The command view (sections 7.2, 19, 5.3, 5.4, 4.1, 6.2, 6.3)

- "It shows only what your people know." (7.2) Every figure comes from `LampWeek.read(what, side)`. A belief about the enemy carries who said it and how old it is; talk without a witness is marked "only talk".
- "Alone, you can slow or pause time there." (7.2) Time stands still until you ask for an hour, for the hours until something needs you, or for the hours until dusk.
- "clear, quick, and calm, with jobs, areas, stores, and people a click or two away" (19). Six leaves on one slate; what waits for an answer and what just happened never leave the screen. Areas are not on it yet.
- "The four things that decide everything" (5.3) stand at the top: people, food, materials, morale.
- "Rank decides how much of the place you run" (5.4). The view offers everything and the simulation refuses in plain words. Someone who is not in command speaks up for a plan, offers to go, or takes their own eight.
- Own idea: the eight days are scratches on the slate, as "Romans scratch the days into the wall" (3.1), and the hours are lamplit or woad blue. It helps running the place and the night: you see how much light is left without reading.

## Stones from the wall (sections 6.1, 6.7, 2.2, 2.3)

- "Push ladders, cut ropes, stones, boiling water, spears in the gap" (6.1). "Drop stones, tip braziers" (6.7). Heaps of river boulders, 9 kg each, lie on the walk beside each ladder place and by the gate, in every fort.
- "Everything is a real object with weight, material, and consequences" (2.2). A stone is bent for, lifted by arms with a limit, and tires whoever holds it. Sword and shield are hung on the body first and taken back after. What it does comes from mass and speed at the point of contact: from the wall it kills through a bare head, a helmet or a raised shield takes much of it, a man on a ladder loses his hold, and a metre to the side it does nothing.
- "Everyone plays by the same rules" (2, rule 3). The player (use key: lift, let fall; attack: throw it outward) and the garrison call the same functions. A defender with nobody in reach, who has seen or heard someone at the foot, goes for a stone. One who stands alone at an empty ladder kicks it away instead. Someone holding a stone when a Briton gets over throws it at him.
- Own idea: by the next morning the stones are back on the wall, like the arrows. Somebody hauls them; it is not a chore on the slate yet. It serves the siege.

## Boiling pots and the log on a trip line (sections 6.1, 7.1, 7.2, 2.3, 14.3)

- "Push ladders, cut ropes, stones, boiling water, spears in the gap" (6.1). "Hinges, axles, pulleys, levers, counterweights, ropes, latches, and trip lines all work" and "Build drop gates, swinging logs, trapdoors" (7.1). Both hang where the slate's order put them: "up pots" and "up trap" on a wall.
- **The pot** turns on two lugs in an iron fork over the face of the wall, coals under it. A man pushes the rim with the strength he has; the water leaves when the lip is lower than the water, falls, cools slowly, and scalds by litres and heat. Friend or enemy, climber or standing: "Whatever you can do to the world, others can do too" (14.3). It puts out fires where it lands. Emptied, it is empty for that night.
- **The trap** is a 32 kg log on two arms under a crossbeam, drawn back over the walk. The cord runs along the sill of a gap where a ladder may come. Any foot on the sill lets it go. It can be drawn back by one man in about three seconds of hauling. The garrison does not stand under it and does not drop stones there, but in tests Romans stepped on their own cord twice in ten nights. That stays: "People make it worse" (7.7).
- **The archers' platform** ("raised platforms", 7.1; "up platform" on a wall) is timber like any other, with joints that can fail, half a metre above the walk. From the walk, the breastwork hides a man at the foot of the wall until he is about 14 m out. From the boards he is in sight from under 5 m. That is the whole advantage; nothing is added to the shot. An archer or slinger near a free platform goes up onto it once the alarm is given. It leaves him in plain sight.
- **Those below look up** ("They're as good as you are", 11.1). Someone who sees arms go up over the edge raises the shield overhead, or gets out from under if they carry none. Skill and light decide whether they notice in time.
- What is left at dawn goes back into the week: a fork or crossbeam knocked down has to be ordered again.
- Own idea: in a single night outside a week, some garrisons had the time to put them up. It makes one night differ from the next.

## Too close for the edge, and hero moments (sections 8.2, 8.3, 8.5, 11.1)

- "Half-swording, pommel strikes, murder strokes, shield punches, and rim strikes" (8.2). One key changes the grip: one hand, both hands, or a sword turned over with the hands on the blade. Too near for the edge, the same attack lands with the hilt or the fist. Nothing is chosen from a list: distance and grip decide.
- "Throw, trip, tackle, choke, break joints, headbutt, bite, gouge, and stomp. Leverage and footing decide it" (8.3). While two men hold each other, the attack key does what the place of the hold allows. A choke takes about four seconds and leaves a man out, not dead; teeth in the hand break it. An iron helmet hurts the brow that meets it.
- "The leap: sprint, jump, and drive the blade down past the collarbone. Mistime it and you land on his spear" (8.2). Jump at a run. The force is the falling body's; no bonus is added.
- "You gain no damage, armor, or speed. They move because they're truly afraid" (8.5). Clean fighting in danger makes sound fall away, then makes the nearest falter, then makes a line step back. It is fear in their minds and nothing in your hands. One bad hit ends it.
- How many stand in the yard from each side now follows the real numbers of the week, 22 at most. With equal teams, a siege of 73 against 19 was fought as an even match (23.1, "If the two disagree, fix the fast one": here the full fight was the one at fault).

## A fort on the great Wall (sections 14.1, 6.1, 6.7, 18.1, 18.5)

- "Fort on the great Wall" (14.1). Measurements are in `HISTORY.md` 4.6c. The owner's picture of a milecastle was looked at for the general idea only: a small fort that is part of a wall going over the hills. Nothing was laid out from it, and it is not in the repository.
- The fort's north side is the Wall itself, so its northern corners are square and the southern ones round. The curtain is thinner than the fort's wall, and the step where they meet shows, as it does in the ground.
- "Different seeds demand different strategies, not only different scenery" (14.1). One ladder can go to the curtain beside the fort, where fewer eyes are. From there only one narrow way leads into the fort.
- On some seeds the Wall rides a crag that falls away to the north. On others it has its ditch, with the bank beyond. Turrets stand in the line, and some were pulled down.
- **Changed from history, on purpose:** turrets stand nearer than the 494 m measured, because the whole country is drawn within 260 m. The gate is 2.8 m wide, not the narrowed 1.2 m, so that a ram has a gate to break. The walk and parapet on the curtain are debated.
- Drawn only: beyond the playable ground nobody can climb or break it.
- "Generated places must look composed by hand" (14.1). The made ground and the drawn country now use the same sums for grass, moss, mud and water, so no edge shows, and the roads go on over the hills.

## The ditch, and what a slope costs (sections 14.1, 6.7, 7.1, 2)

- "Forts follow real Roman logic, then get bent by terrain, repairs, collapse, shortage, and stubborn commanders" (14.1). Most forts now have a ditch across the front, dug out of the ground people stand on, with a causeway at the gate. Half-ruined forts have a shallow, silted one or none. On a crag the Wall has none, because the real one was left out there (`HISTORY.md` 4.6c).
- 1.25 to 1.35 m deep and about 4 m wide: smaller than the measured 2.75 by 8.2 m, because the ground in front of these small forts is only 17 m deep. It runs across the front only.
- "Everyone plays by the same rules" (2, rule 3). Going uphill now costs speed and breath, on a bank or a stair, for anybody. Before this, a sprint out of a ditch cost nothing.
- What it does to a night: ladders and men still arrive, a little spread out and shorter of breath, and a few trip.

## A fort at a river crossing (sections 14.1, 6.7, 14.3)

- "River crossing and bridge" is one of the forts named in 14.1. About one seed in four gets one. What a crossing looked like is in `HISTORY.md` 4.6c. Red sandstone walls and tiled roofs are ours (**Invented** for this place), so that it cannot be taken for the other forts.
- "River | Let the current take his shield" (6.7). The river is water with a bed, a level and a current (`river.inl`). Whoever wades is slow, short of breath and easily unbalanced. The current pulls hardest on a shield. Wood floats off, iron sinks. A head kept under water drowns, whoever it belongs to.
- **The bridge has no rail** (own idea; it improves the fight, Section 0 rule 2): a shove or a hook on the bridge puts a man in the river.
- The Britons lie up on the far bank. The ram has to come over the bridge. The ladders go through the ford, or over the bridge when that is quicker.
- Not there yet from 6.7: breaking the bridge, chains across the water, fire rafts, damming the river and letting it go. The bridge is one solid piece, not timbers that can be pulled up. Ice on the river in winter is not there either.

## Beginning a week, and running all of it from the slate (sections 3.2, 3.6, 14.1, 16.1, 7.2, 6.2, 6.4)

- "You also choose your rank at the start: a fighter, the leader of eight, or in command" (3.2). "Who you are", "Your rank", "Size", "Death", "Storyteller" and "Difficulty" are the settings of 16.1. All of them now stand on one page before the first morning, with the season, the reason the fort is weak, the kind of fort and the seed. "Take a random world, type a seed, or choose each part" (14.1): a word works as a seed too.
- "New players are pointed to the new arrival" and "start as the leader of eight" (3.2), so those come first. The page remembers your last choice.
- "Standing orders", "Areas", "Hand off what bores you" (7.2) are on the Work page. "Set orders ahead of time: 'When the horn sounds twice, take the gate'" (6.4). Appointing and sending away are on a person's card. An attack or a raid can be aimed at a wall, a gate, a building or a person somebody has seen (6.2).
- "Players who mainly want to fight should never be forced to manage" (7.2). Whoever comes to command finds everything but the nights in other hands, and takes back what they want.
- "Longer trips skip the empty road unless something happens on it" (14.2). When your work is beyond the walls, or you are hiding in the woods after the fort has fallen, the screen goes dark, says where you are and with whom, and the hours run until you are back. The country itself cannot be walked yet, so this is a stand-in, not the finished feature.
- Being hurt no longer keeps a Briton player out of the great attack if they can walk. A Roman who cannot stand sees the night through the hands of someone who can, and is told whose.

## After the eighth day (sections 3.4, 3.5, 3.7, 14.6, 21.2)

- "When it's over, you see what became of everyone" (3.4). The slate opens on it: you first, then those who stood beside you, the rest, and the enemies you had a name for. Each has how they ended and one thing the week wrote down about them.
- "Leave", "Stay" and "Start again as a new arrival" (3.5) are on one page, with "Fight your own legacy": come to the other side as somebody new, or as one of those who were there all along (own idea for that last one: the document says survivor or new arrival, and this is its survivor).
- "Weeks, months, or years pass. You choose what gets repaired and built, who trains". Three lengths of time and two things to see to first. The numbers are in `week.json`, "after". Building freely between two eight days (7.1, "Room to go big") and choosing who is buried where are **not made yet**.
- "Then something leaves the fort weak again". The reason is never the same twice running. It may cost people, but never anyone who shares your squad or is close to you, because "Your own people never die as a line in a report" (13.6).
- "Every scar, ruin, grave, grudge, and friendship is still there." People keep their number, name, face, bonds, memories, skills and scars. Broken walls are built up column by column in new stone that can be told from the old.
- The outcomes follow the table in 3.5. If the Britons burned the fort, Rome builds another nearby, higher and thicker, from a new seed, and the survivors serve in it. Their iron and engines are the Britons', and one more clan joins. The burned ground is kept in the save. It cannot be visited yet.
- "The planning table, your companions, and their orders still depend on what this side has learned": each side keeps its own beliefs as hearsay, and stays wary of tricks that were used on it.
- "Keep the completed run intact" (21.2). A finished week goes into the Chronicle as its own file, which nothing writes to again. Whoever goes on does so in a new file. A week that is still being lived is never written over by starting another.
- **Not made yet:** your old self fighting by your own habits (11.1). The old self is there, with the same body, gear and wounds, but fights by the ordinary rules.

## The time-lapse (sections 7.6, 3.4, 21.2)

- "Offer a short, skippable time-lapse from fixed viewpoints, taking in every dawn and the final scene" (7.6). "See how the place changed" stands on the slate when the week is over, and in every finished week opened from the Chronicle. It can be left at any moment.
- "Reconstruct the time-lapse from recorded states. A second physics run could produce a different history" (21.2). At every sunrise and at the end the week writes down how the ground stands (the same scars a save keeps) and where everybody is. Playback lays that ground again and photographs it. No fight is run twice. Ground that nobody touched since an earlier sunrise is only referred to, not written again.
- "Show repairs, salvage, damage, and where people lived" (7.6). Two sunrises are compared, and the lines say what is different. The people in the picture are those who were there that morning. The view goes to the spot where most has changed.
- "Let players stop on a change and see what caused it" (7.6). Stop, and each change can be picked. Under it stands the line of the week's own book that caused it, and what caused that. If the book does not say, the page says so.
- "For places behind enemy lines, use only views your side actually saw" (7.6). A Briton sees his home, then the fort from outside, and only on the mornings when somebody of theirs had been to look in the last day, with the first morning to compare with. What cannot be seen from outside is not mentioned.
- "Show someone their first morning and their last from the same spot" (7.6). It always ends with those two.
- "A quiet week can leave the roof whole" (7.6). Then it says that nothing has changed.
- Own ideas, to make the above usable: the row of tally strokes to go to any day, the ring round the change you picked, going to another spot by hand, and showing a week that ended in the dark in the first light after it (the page says so).
- A gate that broke in a fight nobody stood in is only a number in the week. Here it is broken open when that number says so.
- **Not made yet:** the pictures are still, so fire and rain do not move in them. A wall that was damaged in a counted fight is named, but its stones are not missing in the picture, because the week does not know which stones. The enemy's works outside the fort are not shown. A week from before this was built has no sunrises to show.

## Heavy blows (sections 9, 10, 8.2, 11.2)

- "Mail stops cuts but passes blunt force. Plate deflects, dents, and splits" (10), "Bones break where the force lands ... Blunt weapons cave in helmets" (9). Until now everything a blade spent on iron or wood was lost, so an axe could split a helmet and leave the head inside unhurt. Now half of it goes on into the body behind. Below a certain weight it bruises; above it, ribs, arms, legs and skulls break. It is the same sum for every weapon and everybody (rule 3 of Section 2).
- A heavy blow on a shield drives it against the arm that holds it. For up to half a second he is behind nothing, and his forearm can break. This is what the "Shield-breakers with heavy axes" of 11.2 are for.
- The long axe was held halfway up, and reached less far than a sword. It is held nearer the end now: 0.81 m from the hand, against 0.77 m for the cavalry sword. These sizes are **invented**: no such axe is known from here.
- Whoever has the longer weapon uses it: he keeps the other at the end of it, strikes as he steps in, and gives ground when he is too near.
- Measured, equal skill, against mail and a shield, 12 fights each: long axe 0 or 1 won before, 3 now. A climber with a short axe and nothing else still wins none, which is right: he is not there to fight soldiers face to face.

## More people on their feet (sections 6.10, 21.1, 21.2, 21.5)

- "Major assault: 40 to 120" (6.10). The yard held 22 at once, and the rest came as those fell. It now holds as many as the machine can carry: 22 to 60 by the number of processor cores, or up to 90 if the player asks for it in Settings.
- "Move slow systems to C++ before simplifying them" (21.2), and look for waste before that: a blade used to be tried against everything in the fort. It now looks only at what is near it, from a map in squares of two metres.
- The physics may use up to four more cores. The same night comes out the same to the last decimal with none, one or three of them.
- Cost of one step of 1/120 s here, first 15 seconds of a night: 120 people 22.7 ms before, 16.3 ms after the map, 8.8 ms with three helpers. 60 people 3.4 ms. Real time allows 8.3 ms.
- The reckoning against real storms (`match:1-9`, `ROOM=60`): 8 weeks, reckoned 26% taken, Romans dead 42%, Britons dead 32%; fought 1 of 8 taken, 34% and 36%. With 22 on their feet the same weeks gave 3 of 9 taken. No retuning needed on this many.
- **Not done:** the third and fourth levels of 21.1 (500 in a simpler body, 5,000 as a crowd). Beyond about 100 they are needed.

## Your old self fights as you fought (sections 11.1, 3.5, 21.2, 23.1)

- "Remember habits that distinguish one player from another ... Keep separate observations for different weapons, injuries, and company. When the game takes that person over, let those habits guide the same decisions any fighter makes."
- Whoever you are is watched while you fight (`native/sim/self.inl`). What is kept, for each kind of weapon, whole or hurt, alone or in company: how far off you begin a blow; thrust or cut; high or low; how often you show a blow and take it back, and whether a high one shown means a low one after; kicks and shoves; which way you go round after boards or blades have met; whether you go in when a friend goes down. Newer fights count for more.
- It is kept in the week's save by person, goes with the place into later runs, and is given back to that person in any fight in the yard. It changes choices only. No strength, no speed, no skill.
- They are not told who you are: "They have to read you from scratch."
- Test `self`: a fighter with ways of his own is watched, a stranger as good as he is gets what was seen, and is watched too. The first's stranger cuts, shows high and goes low in half his feints (5% for anybody else) and goes round to one side; the second's thrusts every time and goes round to the other.

## The ninth morning (sections 3.3, 3.4, 23.1)

- "The reinforcements arrive at sunrise after the eighth night. Keep that promise." "Hold one building with twelve people until the horns sound."
- Until now this was one line on the slate. Now a horn sounds on the south road at first frost light, and a column comes up it in the same bodies as everybody else (`game/scripts/relief.gd`). A Roman on their own feet goes to look for themselves; the bar comes off the south gate; the officer is told how many are left, and says so. Anyone else, a Briton in the trees above all, sees it from beside the road. Any key ends it, and then comes the page with what became of everyone.
- Only when all eight nights are over. If the clans went home early or the fort is gone, the week ends as it did.
- Own idea: the officer's words. They change with how many are alive.
- Sixteen men and an officer are what you see come round the bend. The country beyond the made ground is only drawn, so those who walk there are drawn at its height.

## In their hands (sections 13.8, 5.5, 12.2)

- "**You can be taken too.** You wake among the enemy, disarmed and watched. Work, listen, make a friend, steal a tool, escape, or wait for the people who may come for you."
- Until now a prisoner had only the slate for the rest of the week. Now you walk on foot in the real camp or the real fort, among the same people at the same work, with nothing in your hands (`game/scripts/day.gd`, `native/sim/captive.cpp`).
- **Watched** is what somebody awake can see: distance, which way they face, what stands between, the dark, and whether you go low. Nothing is hidden and nobody knows by magic. When one is sure, they shout, and those nearest who are awake run at you.
- **Work:** show them you will work, and by day nobody wonders at you walking about, until you get near the edge.
- **Listen:** without their tongue it is only noise (5.5). With it you hear what is true and what they mean to do tonight, and your side learns it if you get home.
- **Steal a tool:** a knife from the smithy, the stores or the pens, when nobody is looking. Seen with one, they no longer want you back alive.
- **Escape:** past the last of their ground on your own feet. While you are on your own feet the week no longer rolls dice for you; on the slate it still does.
- **Wait:** raids to free prisoners were in the week already, and exchanges too.
- "**Disarmed**" is something you can see: whoever is held has lost helmet, mail, belt, blade, cloak, torc and mask, and is dirty. It is the same person with the same face, built from the same recipe with those pieces left out (`tools/art/cast.py`, `taken`).
- Own idea: how long they look for you, and the beating when you are dragged back. A beating wounds.
- Not done: befriending a guard, being tied, being questioned, your people carrying you out by hand.
- Found on the way: a Briton on foot at home was told the Romans' news. Now each side hears its own.

## Water by night (sections 14.2, 18.3)

- "Night is truly dark and always readable." The river was only black. Dark water is seen by what it mirrors, so at night it now carries the colour of the low sky in long broken steps, and the moon where you look towards it. By day the ordinary mirror does this and nothing is added.

## Walking back to the burned fort (sections 3.5, 7.6, 14.2, 14.5)

- "A burned fort stays a ruin until someone rebuilds it." "Battlefields from earlier fights, including your own, with the bones and gear still there."
- From the Work page, by day: two hours there and two back, so it costs the better part of an afternoon. One of your own band comes along. The ground is raised from its own seed with everything that was left on it (`game/scripts/ruin.gd`), and what you move there stays moved.
- Read a marker and it says who lies there and how they died. What your companion says is counted, not written.
- Own idea: after two months somebody has put the unburied under one mound. There are no bones to show yet, and fresh bodies a year later would be a lie.
- Not done: gear and stone to bring home, and anybody else living there ("somebody's fresh fire").

## The region: one country round the fort (sections 14.1, 14.2, 18.5, 21.2)

- "One seamless region about three to four kilometers across, with the fort, the village, and the nearest Briton home a few minutes apart. Longer trips skip the empty road unless something happens on it. Everything can be reached and returned from within a day." (14.2)
- "It creates the land, the fort, the clans' homes, both peoples, and the history between them." (14.1) "Generated places must look composed by hand, with landmarks, framing, and empty space."
- **One sum for the ground.** `native/sim/region.cpp` answers "how high is it here" for the drawn country, for the ground people stand on, for trees, grass and roads. Before this the hills were drawn and could not be walked on.
- 3584 m on a side. The fort is at the origin. The village lies on the south road, the home beyond the river to the north, the dead fort on high ground, the war camp out of sight between. Roads are found over the ground, going round what is steep, so they look walked and not ruled.
- Drawn in squares that split as you come near (28 m with 1 m steps up to the whole country in one). Stood on in 64 m tiles laid only under people.
- Own idea: the river lies between the fort and the home, so every road between the two sides has a crossing on it. It gives patrols and raids a place where they must pass (6.7).
- Water finds the lowest ground: no land lies under the level of the river except its own bed. `lamp_tests country` checks it.

## The village outside the south gate (sections 13.10, 14.1, 14.2)

- "Outside the fort is a village of traders, brewers, smiths, and families." (13.10) "One seamless region ... with the fort, the village, and the nearest Briton home a few minutes apart." (14.2)
- `native/sim/village.inl`, kind `village:<fort kind>`, from the fort's own seed: up to ten plots along the south road, a brewhouse, shops, a smith, families, a garden nobody works, and on some seeds houses already burnt. It is built with the fort's own house and the fort's own materials, so each kind of fort has its own village.
- Stands on the region's own ground. There is no slab under it.

## Out of the gate on your own feet (sections 4.1, 6.9, 7.3, 13.10, 14.2, 14.5)

- "There are always reasons to leave the walls, and it's always a risk. It's real, not a mission board." (14.5) "Longer trips skip the empty road unless something happens on it. Everything can be reached and returned from within a day." (14.2) "You're trapped on the wrong side of the wall until morning." (6.9)
- By day the south gate stands open. The road can be walked all the way (a minute and a half to the village), or F at the gate goes to wherever your work is. The skipped road takes week time at 3 m/s, and everything that happens in those hours happens.
- **The week knows where you are** (`Week::feet`). Your own work is only done where you stand. Walking out while on watch leaves the post empty and is a crime somebody may report. A raid on the village, or a meeting on the road, finds you if you are there.
- **The village's people are the week's own**, by name, at the work it gives them. They get bodies only when you are within about 130 m (21.1), standing where their hour has them. People who arrive later come from the road, and people who leave go over the hill.
- **The bell.** A fight at the fort while you are out stops the week. Run for the gate (F, or walk in) and you are in it. Stay, and after 40 seconds it is over and you hear how it went.
- **Their camp** cannot be walked up to unseen in the open: smoke at 190 m, whistles at 120 m, taken at 70 m. *Own idea*, standing in until the camp stands on its site and can be crept up on (12.2, 13.8).
- Work out there (wood, timber, roots, hunting, scouting, fishing, talking, trading) starts with F at its own place. Hands move at it, but no tree falls yet (14.3).
- Nobody can run for ever: when breath is gone a sprint becomes a walk until about a third is back (8.4 "Exhaustion slows swings, ruins balance"). Before this, breath went far below nothing and the runner fell over and over.

## It breaks out round you (sections 6.9, 13.10, 14.5, 14.4)

- "When an attack starts they run, hide, freeze, fight, loot, or go back for someone. They get in the way of your swing and your arrows." "Spare them, free them, rob them, take them, or kill them." "A village you protected warns you." (13.10) "It's real, not a mission board." (14.5) "They know only what they saw or were told." (11.1)
- **No other ground and no dark moment.** A raid on the village, or two parties meeting in the same wood, starts where you stand, among the bodies that are there already (`Night::breakOut`, `native/sim/open.inl`). When it is over the same day goes on over the same ground (`settleDown`), with the dead where they fell.
- The Britons walk in from the side of their camp, if that way is dry. Nobody knows until somebody sees them. By day people see about twice as far as at night.
- Soldiers who were at other work have their swords on. They go for somebody close, wait for enough company, and take the four orders.
- The villagers, one by one: run for the fort, hide in a house, stand frozen and then run, or fight for their own door. Most raiders walk past them. One in five hard men does not.
- Raiders fight whoever stands up to them, then empty the houses, and some of them lead people off with a rope on. Kill the one who holds the rope, or put him down, and that person is free.
- What the week is told is what the bodies did (`from_open`): who died and by whom, who was led off, how much was carried out. The share of the food that goes is the share of them who got away with their arms full. *Own idea:* the village thinks better of you by a quarter when you drive them off.
- Walk about 100 m away with nobody near you and you are out of it. It goes on behind you, and the week reckons the rest.
- Fire: a raid that is only reckoned may burn a house. One you stand in does not, because nobody there lights one yet.

## The land looks like land (sections 18.2, 18.4, 18.6, 14.2)

- "Never accept ... empty terrain, repeated tiles, default lighting" (18.6). "One wind moves cloaks, crests, hair, rope, grass, trees" (18.4).
- The earth, the blades that stand on it and the ground inside a fort take their colour from the same sum, so none of them shows where it ends. Heather is painted only where heather grows.
- Which plants grow is part of each country in `site.cpp` ("flora"): kind, how many to a square metre, size of patch, how wet it likes it. Close by, every blade is there. Further off there are fewer and broader ones.
- Age is not in the voxels but worked out on them: rain streaks, lichen, moss at the foot, splash on plaster. No two walls are the same sheet.
- Open ground and grass carry no ink. Whatever stands in front owns the line.
