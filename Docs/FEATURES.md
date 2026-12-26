# Features

Every feature in the master prompt, with an honest status. Nothing leaves this list without the owner's approval.

| Status | Meaning |
|---|---|
| **Working** | Runs in the game, and was tested or seen working |
| **Partial** | Some of it works. The note says what is missing |
| **Not started** | In scope, nothing playable yet |
| **Postponed** | Approved to wait by the owner (Section 23.6). Only the owner can change these two |

Numbers in brackets are master prompt sections. Last checked: session one, except the rows that say "Rules only": those are the headless eight days (`native/sim/week.h`), which run and are tested without a picture and cannot be played yet.

## Postponed

| Feature | Status | What stays in the current game |
|---|---|---|
| Ranked duels [23.6] | **Postponed** | Unranked online and AI duels, practice, replay study, challenges during the siege. Aim and edge help will be off in ranked play |
| Gladiatorial arena [16.3, 23.6]: pits, a crowd that rewards skill, style and brutality, traps, giant blades, beasts, out-of-history weapons | **Postponed** | Training yard, duels, endless horde last stands, creative mode, all siege combat |

## The fight [8]

| Feature | Status | Notes |
|---|---|---|
| Close third person showing footing, wounds, stance | Working | |
| Complete first-person view | Partial | A first-person camera exists (V). Not tuned, body not checked from inside |
| Held attack steers the whole swing: line, depth, rotation, redirection at a cost | Partial | "Steered blade" scheme. Feel needs the owner's hands |
| Tap for a simple cut along your last motion | Working | |
| Thrust on its own input, hold to aim, release to drive | Partial | Thrust works; hold-to-aim missing |
| Spear: tapping attack also thrusts | Not started | Spear models exist, not in the cast yet |
| Guard steers shield or off hand; last pressed is steered | Partial | Guard is steered; the "other hand keeps its place" rule is not checked |
| Bows, slings, throws: hold to aim, release to loose | Working | Bow, sling, javelin, spear and anything else in the hand, for you and for the bots. Seen in pictures. A thrown blade tumbles, and cuts if it comes round edge first |
| Separate inputs for grab, kick or shove, change edge or grip | Partial | Kick and shield bash only |
| Soft focus, never a lock-on | Working | |
| Three or more switchable control schemes | Working | Steered blade, Drawn strokes, Simple |
| Help that reads intent, eases off as you improve, can be fixed at any level | Partial | The Simple scheme helps; nothing adapts yet |
| Win a fight within ten minutes as a beginner | Partial | Bots suggest it is possible. Needs real players |
| Response under 100 ms | Partial | Body starts moving on the next 120 Hz step. End-to-end screen delay not measured on real hardware |
| Controller | Partial | Coded, never tried with a real pad |
| Mouse and keyboard | Working | Remapping missing |
| VR: whole game, hands move weapons, weight, two-handed grip, shield, bow, throw, grab, shove | Not started | The simulation takes hand targets, so the path is open. **Untested in VR** |
| VR command view as a model you reach into | Not started | |
| VR comfort options | Not started | |
| Cuts, thrusts, parries, clashes | Working | Real contact between real shapes |
| Feints, ripostes, binds | Partial | Swings can be broken off and answered. Binds are not a skill yet |
| Edge matters: flat slaps, true edge cuts | Working | Automatic test, every build |
| Half-swording, pommel strikes, murder strokes, rim strikes | Partial | Hilt, pommel, half-sword grip and reversed sword work. Shield rim strikes not told apart from the boss |
| Shield punches | Working | R |
| Stolen momentum: bounce powers the next strike | Not started | |
| Real tells: hips, feet, shoulders, breath, eyes; no icons | Partial | Bodies wind up physically. Eyes and breath do not show yet |
| Real feints sold by weight | Partial | |
| No invincible dodges; skidding blades | Working | There is no dodge button. Blades glance off armour by angle |
| Breath timing: strike breathing out, staggered breathing in | Partial | Breath runs out and slows you. Timing missing |
| Use the crowd: enemies in each other's way and swings | Working | Everyone's blade hits everyone |
| Impossible saves: bat a knife, catch a spear | Partial | In the simulation; no pictures yet |
| The leap | Working | Sprint and jump, blade down. Tested: through mail 5 of 5. Not felt by a player |
| Grips: limbs, hair, armour, straps, shields, ledges, weapons | Partial | Arms, weapons, shields, bodies, necks. No hair or straps |
| Throws, trips, tackles, chokes, joint breaks, headbutt, bite, gouge, stomp | Partial | Trip, throw, tackle, choke, headbutt, bite, gouge, arm break. No stomp of its own. Not felt by a player |
| Kick people off walls, down stairs, into fires, onto spikes, through ice | Partial | Kicks move bodies; the yard has no drops, and fire does not burn people yet |
| Finishers never canned | Partial | Nothing is canned. Finishing the fallen needs grabs |
| One spear through two men | Not started | |
| Rare slow motion with an off switch | Partial | T slows time by hand |
| X-ray views in replays, training, wound care | Not started | |
| Fighting on ground you changed (beams, doorways, missing stairs) | Partial | Barricades stand in the way and break under blows. No missing stairs yet |
| Impact pause matched to energy, restrained camera, wet crunch | Partial | In. Needs tuning by ear and hand |
| Exhaustion slows swings, ruins balance, shakes hands | Partial | Slower and weaker. No visible shaking |
| Silence after a kill | Partial | |
| Hero moments: quiet, hesitation, stepping back [8.5] | Partial | Quiet, hesitation and stepping back work in the simulation. Not yet looked at in the game |
| Skill from teachers, sparring, masters' moves [8.6] | Not started | |
| Body grows: strength, wind, reach, scars, lost fingers | Not started | |
| Gear progression, and take what an enemy wears | Not started | |
| Mixed fighting styles (8 Roman, 8 Briton) | Partial | Seven styles for bots, learned by the week; the player mixes by gear |

## Bodies, wounds, gore [9]

| Feature | Status | Notes |
|---|---|---|
| Always-active ragdolls that balance, stumble, catch themselves, get up | Working | 1,000+ falls tested without an explosion. |
| Layers: cloth, armour, skin, fat, muscle, bone, organs | Working | About 1 cm voxels inside, finer surface |
| Tendons and vessels | Partial | Main arteries matter. Tendons missing |
| Free cutting: the blade removes exactly what it passes through | Working | |
| Weak swings stop partway | Working | |
| Weapons lodge in bone until kicked free | Not started | Blades stop, then slide out |
| Partial and full decapitation, hanging limbs, rolling heads | Partial | Severing works, pieces keep their armour. Hanging by a strip not checked |
| Full disembowelment | Not started | Organs exist but are rigid |
| Broken bones, through the skin, caved helmets, jaws, teeth | Not started | |
| Impaling and pinning | Not started | |
| Severed parts are real objects | Working | Kickable. Carrying and throwing need grabs |
| Blood pulses, weakens, runs, pools, soaks, freezes, steams, slicks, trails, stays on you | Partial | Flow, spurts, stains on bodies and ground. No pooling, freezing, slicking, or washing |
| Injuries change behaviour: dropped weapons, buckling, collapse | Partial | Wounded arms weaken, weapons drop, blood loss collapses |
| Switch hands, crawl, clutch, beg, panic, play dead, berserk, last stab | Not started | |
| You suffer all of it too | Working | Same body code |
| Wound care: clean, stitch, burn, splint, amputate; infection | Not started | |
| Permanent scars, missing eye, hook hand | Not started | |
| Bodies pile, block doors, freeze, sink, are hidden, dragged, burned, buried, used as shields | Partial | They stay and block. The rest is missing |

## Weapons, armour, objects [10]

| Feature | Status | Notes |
|---|---|---|
| Real mass, balance, edges | Working | |
| Stiffness: chip, bend, snap, and broken pieces that work | Not started | |
| Weapon histories, notches, owners, reforging | Not started | |
| Armour as separate layers, gaps, wear | Partial | Mail and banded armour block by material and have gaps. No dents, no loose straps |
| Mail stops cuts but passes blunt force | Partial | |
| Crushed helmets that blind | Not started | |
| Shields splinter, trap weapons, grow heavy with javelins | Partial | They are cut and splinter. Arrows and javelins stick in them and weigh on the arm. A blade is not trapped yet |
| Cloth tears, soaks, freezes, burns, can be grabbed | Partial | Cuts and looks wet. No loose cloth physics |
| Anything is a weapon | Not started | |
| Roman gear: mail, banded, oval and curved shields, short and long swords | Partial | Modelled and in play |
| Roman gear: scale, javelins, daggers, axes, tools, composite bows, slings, whistling shot, engines, Dacian blades, horses, face masks | Partial | Scale, javelins, daggers, composite bow, sling. No whistling shot in anybody's bag, engines, horses or face masks |
| Briton gear: long iron sword, northern shield, rattle spear | Partial | All three carried at night |
| Briton gear: javelins, slings, knives, axes, clubs, carnyx, drums, bullroarers, chariots, furs, torcs, tattoos, masks, antlers, limed hair, stolen kit | Partial | Javelins, slings, knives, axes, clubs, torcs, paint, masks, antlers. No drums, bullroarers or chariots; the carnyx is only a thing to look at |
| Every warrior has a unique outline, markings, sound | Partial | Twenty-two people, eleven a side, drawn from the seed each night. No sound of their own yet |
| Out-of-history weapons in creative mode | Not started | |

## Who you fight [11]

| Feature | Status | Notes |
|---|---|---|
| They read tells, fall for feints, make mistakes, have styles | Partial | They see late and only what is visible, and differ by skill. Styles are thin |
| Groups flank, bait, protect, argue, lose nerve | Not started | Up to three can come at once |
| They know only what they saw or were told, and learn | Partial | In a fight only |
| Your old self fights with your habits | Partial | Distance, thrust or cut, high or low, feints and what follows, kicks, the way round after a bind, a friend down. Kept by weapon, wounds and company. Not yet met in a played continuation |
| 8 kinds of Britons: spearmen, stalkers, shield-breakers, howlers, climbers, dog-handlers, giants, oath-men | Partial | All eight turn up at night with their own body, weapon and way of fighting. The dog-handler has no dogs yet |
| 8 kinds of Romans: shield men, archers, veterans, banded legionaries, cavalry, hunters, engineers, centurions | Partial | At night: legionary, auxiliary, archer (shoots, and draws a sword when somebody is close), veteran, watchman, trooper on foot, Dacian, officer. No hunter or engineer |
| Named champions with reasons, no hidden strength | Not started | |
| Take a champion's weapon, move, mask, head | Not started | |
| Become a champion; people copy you | Not started | |
| Call out their best: the ring | Not started | |
| Charge first and be followed | Not started | |
| The spared repay, betray, or speak for you | Not started | |

## The dark [12]

| Feature | Status | Notes |
|---|---|---|
| Fear in the body, its causes and cures | Not started | |
| Light pushes fear back; torches matter | Not started | Night is truly dark and lit by real fires |
| Stealth: light, sound, scent, wind, breath, footprints, birds; surfaces sound different | Partial | Stone and mud footsteps differ |
| Hide bodies, steal uniforms, passwords, mimicry, snuff torches, cut bells, lie under water | Not started | |
| Learn and misuse enemy signals | Not started | |
| Dogs track, warn, refuse | Not started | |
| Terror: rattles in fog, horn from the wrong side, men as trees, masks, heads, stolen voices, empty barracks, still water | Not started | |
| Britons make the terror on purpose | Not started | |
| Being a Briton inside is just as frightening | Not started | |
| Pacing: dread, relief, discovery, violence, silence | Not started | |

## The eight days [3, 4]

| Feature | Status | Notes |
|---|---|---|
| Either side is a complete game | Partial | Either side of a duel |
| Eight days to hold or destroy the fort, sunrise relief | Partial | Both sides, hour by hour, on the slate and on foot. On the ninth morning the column comes up the south road, seen from the yard or from the trees |
| Seeded reason the fort is weak | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: four reasons; each shows in the stores, wounds, walls and grief |
| Survivor or new arrival, for each side | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: the player's start, ties and kit differ |
| Starting rank: fighter, leader of eight, in command | Partial | Rules only, not in the game yet: all three, and second in command |
| Nothing scheduled but the end; signs that can be misread | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: signs give weak odds only: see `PROGRESS.md`. The signs are words, not smoke or tracks you can see |
| Sizes: Handful, Standard, Full garrison | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: all three run to an end. Only Standard is balanced |
| Win and lose rules, holding one building counts, early fall plays on | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: as Section 3.4 has them. A fallen fort can still be retaken |
| Epilogue: what became of everyone | Partial | On the slate: how each one ended and one thing they did. The time-lapse can be watched from there. Walking the ground afterwards is missing |
| After day eight: leave, stay, or start again as a new arrival | Partial | All three work, with what is mended, who trains, and how long goes by. No free building in between, and no say in who is buried where |
| The place goes on: four outcome paths | Partial | All four, tested over four eight days in a row. The burned fort can be walked to by day with one of your own, and its markers read. Dead from fights that were only reckoned do not lie there |
| Fight your own legacy from the other side, as a separate save | Partial | Works from any finished week in the Chronicle, new or as somebody who was there. The old self fights by your habits (11.1) |
| Meet your old self, never staged | Partial | They are there, with their body, gear, scars and memories. They fight by your habits |
| Difficulty: Recruit, Soldier, Veteran, Last Man; separate combat, survival, horror; harder rules | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: the four levels change people, stores, walls and luck in the week as well as duels. No separate combat, survival and horror |
| Something new every hour | Not started | |
| The first hour | Not started | |
| Day of about 45 minutes: morning, day, dusk, night | Partial | Every hour of the day and night can be lived on foot, Romans in the fort and Britons at home, about 105 seconds each, and slept through |
| Two clocks, the world slowing during a fight | Not started | |
| Sleep through quiet hours, and be woken | Not started | |
| Watch duty: post, partner, real sounds, decisions, costs, drowsiness, settling in, no relief, friend asleep | Partial | You can stand a watch, let the time drift, and be woken. No real sounds to judge, no partner's talk of its own, no drowsiness, no false alarms by day |
| The rounds as your rank rises | Not started | |
| Britons learn a fort by watching | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: scouts bring back beliefs that can be old or wrong |

## The two sides [5]

| Feature | Status | Notes |
|---|---|---|
| Roman home and its buildings | Partial | One yard with gate, tower and wall walk to look at |
| Briton home that can grow into a war town | Partial | One kind, from the seed: a hillfort with the clans' camp under it. Lived in by day, raided by Rome at night. It does not grow yet |
| Romans follow orders; Britons follow people | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: clans have pledges, wants and rivals, and go home when their dead mount |
| People, food, materials, morale, visible in the world | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: counted from real people and real stores |
| Ranks, rising, refusing, falling, inheriting | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: empty places are filled by whom people follow. Refusing an order is missing |
| Enemy speaks a foreign language you can learn; period languages option | Not started | |
| The same care for home life on both sides | Not started | |

## The siege [6]

| Feature | Status | Notes |
|---|---|---|
| Six ways in and their answers: over, through, under, inside, hunger, nerve | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: all six, settled by the quick fight model |
| Five or more workable approaches to every goal | Not started | |
| Attack play: gather, scout, plan, prepare, surround, soften, assault, adapt | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: as a commander's choices, not as things done by hand |
| The war table by the fire, showing only what is known | Partial | It stands by the fire. It cannot be used, and shows the whole fort whether it was scouted or not |
| Seven kinds of clans, with wants and rivalries | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: made from the seed |
| Defence play: read signs, plan, build, strike out, hold, fall back and retake | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: as a commander's choices |
| The headquarters table | Not started | |
| Orders: shout and point, hold for more, signals, standing orders, trusted leaders, see why it failed | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: standing orders and trusted leaders only |
| Signals the enemy can learn, copy, silence | Not started | |
| Design your own engines from ordinary parts | Not started | |
| Bolt-throwers and stone-throwers, crews, capture | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: built, repaired and counted in the quick fight |
| Digging, tunnels, counter-mining, water bowl, cave-ins, smoke, flood | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: a tunnel and listening bowls exist as work and in the quick fight. Nothing is dug |
| Land as a weapon: eight kinds of ground | Not started | |
| Commanders who know, plan, learn, and can be fooled, taken, killed | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: one system for both sides. They are blind to what nobody told them, and answer a repeated trick |
| The eleven nights people talk about, only when true | Not started | |
| Ambush to major assault sizes | Partial | 22 to 60 on their feet by the machine, 90 if asked for; the rest come as those fall. 120 runs here at 8.8 ms a step |
| Great battles: hundreds, growing to thousands | Not started | |
| Chariots, physical and in every world | Not started | |
| Mounted combat | Not started | |
| Crowds that push with weight; collapsing lines | Partial | Bodies push each other |

## Building, running, surviving [7]

| Feature | Status | Notes |
|---|---|---|
| Free building from real parts: 13 materials, any length, any angle, real joints | Partial | Post, beam, pole, plank and stake; pegs, nails, rope, notches, dug in or laid. Tested by itself and drawn from the player's eyes. Missing: stone, turf, clay, hides, woven branches, thatch, mortar, doors, wheels |
| Snapping that can be switched off | Working | Ends, thirds, middles, level, upright, on real timber or on chalk |
| Real loads, creaking, chalk marks, optional clear view | Partial | Loads, breaking and strain strokes work. No creaking sound yet |
| Moving parts: hinges, axles, pulleys, levers, counterweights, ropes, latches, trip lines | Not started | |
| Traps, drop gates, drawbridges, cranes, lifts, channels, alarm lines | Partial | A log on a trip line and a turning pot hang on the wall as real hinged things. The rest not started, and the player cannot yet build moving parts by hand |
| Stones and boiling water on the wall [6.1] | Works | Used by the garrison and by the player. Tested whole nights; pictures |
| Test ideas on a straw man | Partial | A straw man stands in the yard and takes real cuts |
| Fast enough for eight days; crews build with you | Partial | Four people raise a five-piece barricade in 50 to 75 seconds in most forts tested. One seed (62) leaves a piece unfinished. Roman side only so far |
| Saved designs | Not started | |
| Salvage the fort to save it | Partial | In the night: timber somebody raised can be taken down again. In the week's rules: buildings are stripped for timber and stay stripped. The two are not joined yet |
| Go big between runs | Not started | |
| The enemy studies your work | Not started | |
| Jobs, priorities, shifts, areas, standing orders, house rules | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: all of them can be given there and take effect |
| Authority by rank | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: every order is allowed or refused by rank, with the reason |
| The command view, slowing or pausing alone | Partial | A slate over the living fort. The Britons' home is seen from above too |
| Hand off what bores you | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: jobs, building, food, the night, justice |
| Making things: eight chains, workshops, visible quality | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: goods are made from goods by people with skill. Quality is not kept for each object |
| Hunger, thirst, cold, wet, sleep | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: for everyone. Real starvation is rare in eight days |
| Food: hunt, fish, forage, trade, steal, stretch, poison | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: hunt, forage, trade, steal, stretch. No poison |
| Room warmth, damp, smoke, draft | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: each room has its own heat, damp, smoke and filth |
| Filth, sickness, isolation | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: four illnesses that spread by contact |
| Wounds treated part by part | Not started | Wounds are already tracked by body part |
| Survive alone outside | Not started | |
| Six strategies for each side, none always best | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: twelve. The best single one won 55% over 40 worlds |
| The place remembers burns, patches, stains | Partial | From one fight to the next and through a saved week. The week's own building does not show yet |
| Name places; trophies, graves, banners, heads | Partial | Graves only |
| A place you'd miss; people move with the place | Not started | |
| Time-lapse of the eight days, with causes | Partial | Every sunrise and the end, from 5 fixed spots (Romans) or 3 at home and 2 outside the fort (Britons), with what changed and why. Works from the slate and the Chronicle. The pictures are still, and stones lost in counted fights are named but not shown |
| Havoc: everything can be wrecked, partial damage, chain reactions | Partial | Barrels, crates, stools, pots, the post. Not walls, gates or towers |
| Fire, oil, flood, avalanche, stampede, smoke | Not started | Fire gives light only |

## Your people [13]

| Feature | Status | Notes |
|---|---|---|
| Everyone a named person with ties, debts, fears, memories | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: in the week everyone has a name, past, ties, debts, fears and memories. In the duel, names only |
| Your own small group, met gradually | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: squads and bands exist. Meeting them gradually does not |
| Leaders on both sides; killing one changes the battle | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: the plan changes with the new leader |
| Body, skill, mind, bond and belief traits | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: from data |
| Twelve skills that improve and show | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: used in all work and fighting |
| Learning to fight together: cues, trust, loss | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: practised pairs, kept per pair, and used by the quick fight |
| Moods, breaking in character, marks scratched on walls | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: moods and breakdowns. No marks on walls |
| Create yourself, man or woman, either side | Not started | One woman and three men modelled, all adults |
| Create and name your people; recorded names and nicknames | Not started | |
| Paint, engrave, sew, dye, mix gear, carve masks | Not started | |
| Design banners, shields, colours, paint, horn calls, passwords | Not started | |
| Lay out and name every building, wall, grave | Not started | |
| Edit the world: seed, land, season, fort, clans, supplies, people, storyteller, difficulty | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: seed, size, level, season, fort kind, storyteller and reason can be set. Not people or clans by hand |
| A dog to raise and train, with a death switch; horses with tempers | Not started | |
| Love with any adult who could love you back, both sides, marriage, closed door | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: it happens between people, both sides, never while held captive. The player cannot court anyone yet |
| Losing them: habits, slow dying, absence, grief, burial, letters | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: grief, burial and unburied dead. No letters, no scenes |
| Down, not dead; carry on as one of your own | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: carry on as one of your own, with rank |
| Protected hero and One Life options | Not started | |
| Captives: rope, carry, march, question, trade, recruit, free; be taken and escape | Partial | Holding others is on the slate only: taken, questioned, put to work, exchanged, recruited, freed, killed, escape. Taken yourself, you walk their camp or fort on foot: watched, put to work, listening, stealing a knife, slipping away or being dragged back. No use as bait, no friend among the guards, and taking others is not by hand |
| Executions from every side of them | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: ordered, refused or commuted, by a named hand. Kneeling yourself is missing |
| Civilians: villages, the crowd at the gate, refugees, what they remember | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: a village that remembers, refugees, raids |

## The world [14]

| Feature | Status | Notes |
|---|---|---|
| Seeds that make a whole shareable world | Partial | Fort, land, home, people and clans come from one seed. The country and the village come from it too |
| Eight forts, eight Briton homes, eight lands | Partial | Three forts and one Briton home |
| Places that look composed by hand | Partial | One hand-made yard |
| Hundreds of seeds tested automatically | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: several hundred whole weeks: see `PROGRESS.md` |
| Seamless region of 3 to 4 km | Partial | One country of 3.6 km from the seed: hills, river, woods, fields, roads, sites for the village, the home, the war camp and a dead fort. It can be walked on. No way out of the gate in a week yet; the home, camp and dead fort are not standing on their sites yet |
| Weather that matters: rain, mist, wind, frost, snow | Partial | Rain, mist, frost and wind are seen and heard. They do not change the rules yet, except that wet countries have standing water |
| Any season; storms, aurora, eclipses | Partial | Four skies |
| Animals living by their own needs | Not started | |
| No magic inventory | Not started | |
| Physical work: felling, forging | Not started | |
| Honest matter: freeze, rot, rust, char | Not started | |
| The reality test on any object | Partial | Things can be hit, cut, pushed and broken |
| Thirteen simulations touching each other | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: in the week: bodies, minds, ties, skills, pairs, goods, rooms, fire, weather, trade, information, command. Structures and animals are thin |
| Explain any outcome step by step | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: every line of the week's log leads back to its causes |
| Reasons to leave the walls: ten for each side | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: found goods, dead forts, tombs, patrols and raids, as text and stores |
| Dead forts, tombs, circles, caves, wrecks, mines, wolf country, old battlefields | Not started | |
| The wider empire, tribes, travellers, religion, teases | Not started | |
| The Chronicle | Partial | Every finished eight days is kept, can be read again and gone on from. Nothing carries to another world yet |

## The storyteller [15]

| Feature | Status | Notes |
|---|---|---|
| Luck, weather, trouble, good news; never plans, never spawns from nowhere | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: people do make the plans; strangers arrive only by story |
| Four tempers: Rising, Cruel, Wild, Gentle | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: all four run |
| 200 small, 80 medium, 25 large events, rarely repeating | Partial | In the game through the slate: 299 small, 100 medium, 27 large, and 47 that follow from another. One side alone can meet 166 small, 79 medium and 19 large as Romans, and 199, 77 and 18 as Britons |
| Events collide and depend on people | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: casts are chosen from real people by who they are |
| Longer mysteries with human answers | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: a few chains, such as the body under the floor and the masked rider |
| Everything remembered | Partial | The village itself stands, from the seed, but has no people in it yet and cannot be reached in a week. On the slate, not yet acted out in the yard: memories, gossip and causes are kept |

## Ways to play [16]

| Feature | Status | Notes |
|---|---|---|
| Eight Days, with all its settings and oaths | Partial | One page before the first morning: who you are, rank, trade, size, difficulty, storyteller, death, season, reason, fort and seed. No oaths. After day eight you can stay, leave, or come back new, in the same place |
| Open Valley | Not started | |
| Co-op for up to four, join any time, one clock | Not started | Simulation is separate from pictures and repeats exactly, which co-op needs |
| The hand-made first world, with its written cast [old 16.2] | **Removed by the owner, 2026-12-25** | Every world comes from a seed |
| Quick Siege in under a minute | Not started | |
| Battlefield | Not started | |
| Break My Fort, replays, weekly lists | Not started | |
| Duels against AI | Working | One to three opponents, three skill levels |
| Duels online, unranked | Not started | |
| Endless horde last stands | Not started | |
| Training yard: lessons, slow practice, replay study | Partial | Slow practice and a straw man |
| Shared week | Not started | |
| Creative mode | Not started | |
| Scenario builder, shared scenarios | Not started | |
| Photo mode and replays | Not started | |
| Mod tools and Steam Workshop | Not started | Everything is already data files |
| No chores, paid advantages, grind, or fear of missing out | Working | A rule, and kept |

## Sound, voice, music [17]

| Feature | Status | Notes |
|---|---|---|
| Every place and weather has its own voice | Partial | Wind, rain, fire, birds, running water |
| Occlusion, distance, delay, rooms, helmets | Partial | Distance only |
| Ringing ears after a heavy blow | Not started | |
| Every pair of materials has its own sound | Partial | Steel, shield, armour, flesh, wood, stone, mud. All made by our own code |
| Bodies and voices in a fight | Not started | Breath and heartbeat only |
| Battle wall of noise | Not started | |
| The carnyx as one of the great sounds in games | Partial | A first horn. **Placeholder** |
| Drums, Roman orders, whistling shot, digging, known voices | Not started | A Roman horn, **placeholder** |
| Everyone speaks: fully voiced, accents, states, one voice for life | Not started | |
| Foreign speech and honest subtitles | Not started | |
| Original soundtrack grown from the world, personal themes, silence | Partial | One title drone, **placeholder** |
| The sound test | Not started | |

## Art [18]

| Feature | Status | Notes |
|---|---|---|
| Very fine voxels, never big blocks | Working | |
| Bold stepped outlines that thin and fade with distance | Working | |
| Clear bands of light over rich texture | Working | Strength is a setting |
| Soft air, sharp things | Working | |
| Realistic proportions and movement | Partial | Built from CC0 human shapes. Walking needs work |
| One rendering style, always | Working | |
| Owner's request: sky-image lighting, physical materials with normal and roughness maps, contact shadows, atmospheric depth, screen reflections, film tone mapping, bloom, temporal anti-aliasing, motion blur, on every object | Partial | All in on desktop. The mirror-ball reflection probe is off because of an open bug. Browser has a smaller set |
| Twelve scene moods | Partial | Eleven skies: rainy night, moonlit night, frost at dawn, mist at morning, summer noon, white sky, rain by day, hard winter noon, snow, gold evening, ember dusk. The week chooses by hour, season and weather |
| Night dark but readable | Working | |
| One wind moves everything | Partial | Grass, trees, banners, smoke, rain. Cloaks and hair missing |
| Snow deforms, mud builds up, cloth soaks, frost grows, breath hangs | Partial | Wet and frosted surfaces only |
| Composition rules for made and generated places | Partial | |
| Beauty test: twenty views, ten seeds | Partial | Four moods, fixed views, by script |
| No shimmer, crawl or pop | Partial | Temporal smoothing in; not judged on a real screen |

## Interface [19]

| Feature | Status | Notes |
|---|---|---|
| Clean screen in your own body | Working | |
| Body tells you: breath, posture, shaking, limping, dulled hearing | Partial | Breath, heartbeat, blood at the edge of sight |
| Take stock with one button | Not started | |
| Command view | Partial | See section 7 |
| Plans made on tables in the world | Not started | |
| Building marks in the world | Partial | Chalk outlines, joint crosses and strain strokes, seen in pictures. Your crew does not speak about weak spots yet |
| Find your way by the world itself | Not started | |
| Goals on a tablet or in talk | Not started | |
| Optional help: health, compass, objective, tells, subtitles, contrast, colour, remapping, one-handed, camera | Partial | Hints, text size, camera and shake settings |
| Gore controls: separate settings, streamer mode | Partial | One setting with three levels |

## Technology and release [21 to 23]

| Feature | Status | Notes |
|---|---|---|
| Simulation separate from graphics | Working | Runs in tests with no picture |
| Four levels of detail for people | Not started | Visual detail levels only |
| Terrain and structures as voxels | Partial | The yard is voxels, but cannot be broken yet |
| Blender scripts for every model, kept in the repo | Working | |
| Fixed 120 Hz Jolt physics | Working | |
| Saves with lasting identities and histories | Not started | Settings are saved |
| Multiplayer | Not started | |
| 60 frames a second on a mid-range PC; 90 in VR | Not started | Cannot be measured here. Four quality levels, and an automatic one |
| Title screen, win, loss, restart | Working | |
| Feedback key | Working | F8 saves a picture, the last seconds, and a note |
| Automatic tests | Partial | Combat, falls, skill, repeatability. No saves, network, or run tests |
| Fast fight model for long simulations | Not started | |
| Balance, torture, fairness, exploit, place, side, squad and old-self tests | Not started | |
| Languages, accessibility pass | Not started | |
| Free demo, Early Access, updates, 1.0, consoles after | Not started | |
| Steam survey, AI disclosure, licence log | Partial | `LICENCES.md` is kept |
| Expert reviews and legal checks | Not started | Listed in `OWNER.md` |
