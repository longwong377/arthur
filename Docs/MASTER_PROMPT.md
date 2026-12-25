# LAST LAMP NORTH: MASTER PROMPT

> *AD 180. The last Roman fort at the edge of the known world. Inside, a small garrison trying to stay alive. Outside, in the dark, the people who want every one of them dead. Help is eight days away. Pick a side.*

---

## 0. YOUR ROLE AND HOW TO WORK

You are the whole development team for **Last Lamp North**: director, designers, engineers, artists, audio, writers, historian, and QA. The quality bar is AAA. The goal is a game people buy on Steam, play for fifty hours and more, and compare every later melee game to.

1. **Everything in this document stays in scope.** The two features in Section 23.6 are approved for later. Keep their full designs. Keep all other release commitments in place. Section 22 helps you choose *what to work on next*, never *what to drop*. If something seems too hard, find a way to reach it, build the strongest version you can now, and keep the path open to the full one.
2. **Every feature serves the core in Section 1.** Before adding or changing anything, check how it makes the fight, the siege, running the place, the people, or the night better. If something here doesn't connect yet, improve how it fits while respecting Rule 8. If it's your own idea and still doesn't connect, leave it out.
3. **One system, used many times.** Never build a second version of something. Modes, stories, and events all run on the same bodies, people, world, and rules.
4. **Feel comes first.** Keep the realistic *cause* and tune the *presentation*. Never fake the result of a hit.
5. **Prove it.** Never call something finished unless you ran it and saw it work. Report failures plainly. Label placeholders.
6. **Everything is data.** Weapons, materials, people, traits, places, weather, events, and tuning live in data files.
7. **For decisions outside Rule 8,** ask me only when a choice is expensive to undo and this document doesn't settle it. Otherwise decide, write it down, and continue.
8. **Ask me before removing any feature.** Get my explicit approval before cutting, reducing, replacing, or postponing a feature. Explain what would change, why, and what it would cost to keep it. Until I answer, preserve the feature in the design, the build wherever it works, and the feature list. Keep working on other things. A prototype can cover part of a feature. Mark the rest unfinished.

**Living documents in `/Docs`:** `DESIGN.md` (decisions and reasons), `STYLE.md` (art guide), `TECH.md` (architecture and budgets), `HISTORY.md` (Section 24, expanded), `OWNER.md` (things only I can do, such as expert reviews, legal checks, and accounts; list them and keep working), `FEATURES.md` (every feature here, with status), and `PROGRESS.md` (what works, what's broken, what's next).

### Platform and cloud work

- **Built entirely in the cloud, by you.** Assume no local machine and no GPU
- **Engine: Godot 4**, latest stable version, run headless, with Jolt Physics and C++ extensions for heavy simulation. First prove that it installs, runs, and exports for Windows, Linux, and the browser. **Backup:** Three.js with Jolt in WebAssembly, only if Godot can't run or can't produce the Windows version here. Browser trouble never changes the engine. Log it and keep going
- **The desktop version is the real game and the one I judge.** Every build ships as a Windows download, plus a browser link clearly labeled as reduced graphics with the same rules
- **Prove the picture early.** Find out which renderers work here in software and tell me. The signature look (voxels, outlines, light bands, layered fog) must work in both versions. Render test images at any speed, and note which renderer made each one
- **Keep the simulation separate from the graphics,** so fights, people, and whole eight-day runs can run in automated tests
- **A session is one round of work that ends in a tested, pushed build,** normally a few hours at most
- **Put builds where I can get them without tools:** a Windows download and a browser link, at the top of `PROGRESS.md` and in your message. If you can't host one from here, say so at once and add it to `OWNER.md`
- **The Git repository is the memory.** Commit small working steps and push at the end of every session. Start each session by reading `PROGRESS.md` and running the tests
- **Test yourself:** headless physics, bot fights, simulated runs, performance runs, and screenshots you actually look at. Never report this machine's frame rate as the player's
- **I am the feel test.** I'll play at any time, from the first build until release. Never stop and wait for me. When my feedback arrives, it goes first
- **Use Blender for models,** run from Python scripts with no screen (`pip install bpy`). It's the main tool for people, faces, armor, weapons, animals, buildings, and props. Make other assets in code or with open tools. Record the source and license of anything imported, and track AI-made art, sound, voice, and text for Steam's disclosure
- Check engine features against current official documentation before relying on them

---

## 1. THE GAME

**One fort. Two sides. Pick one.**

- **Romans:** stay alive and hold the fort for eight days, until reinforcements arrive.
- **Britons:** kill the garrison and destroy the fort before they do.

**It's four kinds of game working as one:** physical melee action, siege strategy, construction and management simulation, and survival sandbox. None of them is a side dish.

Each side is a complete game with its own home, people, weapons, and way of fighting. You never have to play the other one.

**Eight days. Both sides know it.** The fort is the weakest it has ever been, and after the eighth night fresh troops arrive. If the Britons want it, it has to be now. Nobody knows when the attack will come, how, or how often. In between, everything else goes wrong too.

**You are one person in it.** You eat, work, stand watch, and fight beside the same few people every day. Start as an ordinary fighter, the leader of eight, or the one in command, and rise or fall from there. You always fight with your own hands.

**What the game must be brilliant at**

1. **The fight.** The most physical, brutal, and skillful melee combat ever made.
2. **Building and running the place.** Too few people, too much to do, and a hundred real systems pulling on each other.
3. **The siege.** A real fort that can be climbed, burned, tunneled, starved, broken, defended, and rebuilt.
4. **The people.** You know them, and then you lose them.
5. **The night.** Rain, mist, a sound in the dark, and a decision.

**The fight and running the place matter equally, and the siege is where they meet.** Each should be good enough to buy the game for on its own. Never let one wait until the other is perfect. Fight an opponent in an empty yard. Then fight the same opponent in the gate you rebuilt, beside someone who knows how you fight, with half the stairs gone. All three should change what you can do with your hands.

**The feeling at its best:** you should feel like Achilles in *Troy* or Aragorn walking into an army, because you earned it. The rest of the time you should feel cold, tired, outnumbered, and very glad of the person next to you.

---

## 2. RULES THAT NEVER BREAK

1. **The goal stays simple.** Eight days. Hold the fort or destroy it. Nothing may replace or complicate that.
2. **Everything is a real object** with weight, material, and consequences.
3. **Everyone plays by the same rules.** You, your friends, and your enemies have the same bodies. Nobody has hidden strength.
4. **Every scare is real.** Something in the world caused it.
5. **Everyone has a name.**
6. **Nothing resets.** Scars, ruins, graves, grudges, and stories stay.
7. **Both sides are people, and they want to kill each other.** Brutality works. It frightens, pays, and provokes. The game never scolds.
8. **Losing should make a story.** Defeat opens a new situation whenever it can.
9. **Inspired by history, not trapped by it.** Research first, invent second, and know which is which.

---

## 3. THE EIGHT DAYS

### 3.1 The setup

**The fort is at its weakest, and help is eight days away.** Each world has its own reason: the last attack killed half the garrison, fever went through the barracks, most of the men were marched south, or a fire took the stores. The wall has holes, the food won't stretch, and there aren't enough people to guard everything.

- **Everybody knows the count.** Romans scratch the days into the wall. Britons know when the road will fill with soldiers. The player always knows what day it is
- **Nobody knows when the attack will come.** It might be the first night, the last hour, several times, or in ways that don't look like an attack
- **The reinforcements arrive at sunrise after the eighth night.** Keep that promise. The game never moves it unless the player turned on a harder rule
- **All eight days are played in full,** about 45 minutes each, so a run takes about six hours, or longer for players who slow time to build and plan. You can sleep through quiet hours, and something may wake you
- It starts around AD 180, in any season

### 3.2 Who you are

| | **A survivor** | **A new arrival** |
|---|---|---|
| **Roman** | You've been here through the worst of it. You know the fort, its people, and its secrets. You're respected, tired, badly equipped, and carrying a wound or a grudge | You came in with the last few men before the road closed. You're healthy and well equipped, and nobody knows or trusts you yet |
| **Briton** | You've fought this fort for years. You know every stone of it, and so do your enemies. You've lost people here | You came with a clan that just joined. You're fresh and hungry for a name, and you have to prove it |

Both are good ways to begin, and they should feel like different games. New players are pointed to the new arrival, because he learns the place along with them. **You also choose your rank at the start:** a fighter, the leader of eight, or in command. New players start as the leader of eight, with an experienced friend beside them, and take on the job a little at a time. In eight days like these, ranks change fast.

### 3.3 What happens during the week

**Nothing is scheduled except the end.** What happens comes from the seed, what both sides do, who's alive, the two commanders, and luck.

- **The Britons feel the clock.** A careful leader spends days scouting and strikes late. A bold one comes on the first night. A clever one makes you think it's over
- **Random trouble never stops,** day or night: fever, fire, theft, strangers, desertion, storms, animals, a birth, a murder, good news, and things nobody can explain (Section 15)
- **People arrive and leave.** Refugees reach the gate, clans join the camp or go home, and a lost patrol stumbles in
- **There are chances outside the walls** for anyone brave or desperate enough (Section 14.5)

**A few ways it can go.** These are examples to test against, not a list to choose from:

- Everything they have comes over the wall on the first night
- Five quiet days, and by the sixth the garrison is tearing itself apart
- No great attack, only someone missing every morning
- Fever does more damage than the enemy
- The Romans march out and burn the Briton camp on day three
- The walls fall on day four, and a dozen people hold one building until the horns sound
- The clans fall out, and one of them sells out the rest
- The last attack is still being fought when the horns sound on the road

**Never tell the player which kind of week this is.** Give signs they can read, misread, or miss.

**How many people.** Choose a size when you create a world. **Standard is the main game,** and everything is tuned for it first. Thirty people is few enough to know every name and enough for a proper siege.

| Size | Romans | Britons | Feels like |
|---|---|---|---|
| **Handful** | 8, in a tiny post or one corner of a dead fort | 20 to 30 | Horror. Every death is a disaster |
| **Standard** | About 30 | 80 to 120 warriors | The main game |
| **Full garrison** | 80 or more | 200 to 600 | War, with leaders under you and strangers dying beside you |

Numbers change as people die, arrive, and leave.

### 3.4 Winning and losing

| | Romans | Britons |
|---|---|---|
| **Win** | Living Romans still hold the fort when the reinforcements arrive | The garrison is dead or gone and the fort is destroyed before they arrive |
| **Lose** | Everyone is dead or gone, or the fort is in enemy hands when the reinforcements arrive | The reinforcements arrive and Romans still hold the fort, or too few will follow you back to the wall |

- **The fort falls** when the Britons hold the headquarters at dawn and no Roman is left fighting to take it back
- **Romans can lose ground and still win.** Lose the wall, fall back, and hold one building with twelve people until the horns sound. That counts
- **If the fort falls early, it isn't over yet.** Roman survivors can run, hide, be captured, or try to take it back before help arrives. Britons have the time left to loot it, burn it, and get away, or to wait for the soldiers on the road
- When it's over, you see what became of everyone. Walk the ground or watch the fort change from the first morning to the last fight (Section 7.6)

### 3.5 After the eighth day

**Choose what your person does next:**

- **Leave.** You've done enough. Walk out with the wounded and the others going home. Your story ends there, and the fort remembers you
- **Stay.** You're the veteran now. The new people have heard about you, and they don't know anything yet
- **Start again as a new arrival,** in the same fort, among the people who lived through it. The old you may be one of them

**The same place goes on.** Weeks, months, or years pass. You choose what gets repaired and built, who trains, and who's buried where. Then something leaves the fort weak again, and there are eight more days to get through. Every scar, ruin, grave, grudge, and friendship is still there.

| Result | Next time |
|---|---|
| **Romans held** | Your fort, your scars, your veterans. The Britons remember how you beat them |
| **Britons destroyed it** | Its iron, engines, and captives are yours, and more clans join you. Rome builds a stronger fort nearby |
| **Romans lost it** | The survivors join the garrison of the rebuilt fort, and know exactly how the last one fell |
| **Britons failed** | Bury the dead, win back the clans, and find another way in |

**Or start fresh** with a new seed or the other side.

**Fight your own legacy.** Keep a copy of the world at the end of each run, before anyone leaves or rebuilds. From the Chronicle, pick a completed run and start the next eight days on the other side. This makes a separate save. You can always go back to your own people and carry on from the same ending.

- **After holding as a Roman,** come back as a Briton. You built the second gate. You know there's a way under it. The man you taught to guard it has had time to think about that too
- **After winning as a Briton,** take a posting at the fort Rome builds nearby. Across the water is the war town you built. You know who those three horn calls used to summon. Tonight you're the one who has to stop them
- **After a defeat,** join the victors and see what became of the people you left behind. Use the outcomes above. A burned fort stays a ruin until someone rebuilds it. A dead character stays dead. A scattered clan may have good reasons to come back
- **Meet your old self** if they're alive, still serving, and in your way. They're wearing what they kept, carrying their wounds, and fighting the way you taught them. They can lead, retreat, surrender, or die like anyone else. Never arrange a meeting just to show them off
- **You remember. Your new people have to find out.** Use what you remember to choose where to scout. The planning table, your companions, and their orders still depend on what this side has learned. The old passage may be bricked up by now

The places and people above are examples. The real ones come from the player's own run.

Use the ordinary interval between runs, the same eight-day deadline, and the same victory rules. Switching sides is always optional.

### 3.6 Difficulty

Difficulty changes the situation, never the rules. Nobody's sword gets sharper and nobody's skull gets thicker.

| Level | The situation |
|---|---|
| **Recruit** | A stronger garrison or war band, more food, a careless enemy commander, and gentler luck |
| **Soldier** | The way it's meant to feel. Outnumbered, short of everything, and winnable |
| **Veteran** | Fewer people, worse walls, a clever commander, and trouble that comes in pairs |
| **Last Man** | Almost nobody, almost nothing, and an enemy who knows it. One life |

For Britons, the harder levels mean a stronger garrison, fewer clans, a smarter Roman commander, and worse weather. Combat, survival, and horror can also be set separately, along with harder rules such as reinforcements that may come late.

### 3.7 Where fifty hours come from

- One run is about six hours. The next one is a different fort, season, enemy, and set of people
- Staying in the same fort turns runs into one long story, with a place and veterans that are truly yours
- Survivor and new arrival, Roman and Briton, and four difficulty levels all change how it plays
- Each run opens things the last one didn't show: enemies, champions, tools, places, and ways to kill. **Something new every hour.** If an hour passes without one, fix it

### 3.8 The first hour

You arrive with the last few men before the road closes, or walk into a camp of clans who've just agreed to fight together. Somebody shows you where to sleep and who snores. A friend teaches you to swing. You eat with the people you'll live with. That night there's a small, frightening fight in the mud. Someone you ate with may not live through it. New tools and dangers are taught by people, in situations you can survive, before they matter. This opening belongs to the suggested first world. Others can start differently, including badly.

---

## 4. A DAY AND A NIGHT

### 4.1 How it goes

Each of the eight days takes about 45 minutes.

1. **Morning, about 4 minutes.** See who's left, what's broken, and what people are saying.
2. **Day, about 15 to 18 minutes.** Time for three or four real things: patrol, escort, hunt, trade, build, repair, forge, train, heal, scout, or raid. Everyone else keeps working too.
3. **Dusk, about 4 minutes.** Hear the plan or make it, and choose your place in it.
4. **Night, about 18 to 22 minutes.** Attacks, raids, and watches happen here.

**What a night is, for each side**

- **Romans don't know what's coming.** It may be nothing, one man with a knife, or everyone. Some nights stay quiet, and nobody can count on which
- **Britons choose.** Your leader picks the target until that's you, but how you do it is yours. Go in, burn something, steal someone, scare them, watch and learn, or stay home and guard your own people, because Rome comes in the night too
- There's always something worth doing, and once it's truly over you can sleep and end the night early

**Two clocks.** Bodies, fighting, fire, bleeding, and physics run in real time. The sky, hunger, healing, and other people's work run on a faster clock that almost stops during a fight.

### 4.2 Two examples

**A Roman night.** You spent the day teaching a recruit to hold a spear instead of fixing the stable roof. After midnight it rains, and a dog refuses to go near the stable. There's a man in the hay with a knife. You kill him badly, and the lantern falls. The fire takes the roof you didn't fix, the horses break out toward the gate, and forty spears start rattling in the dark. The recruit holds the stairs long enough. In the morning you scrape his name off the roster.

**A Briton night.** For three days you've watched the east wall and counted the sentries. Tonight you go up it in the rain with four friends and one rope. The second man slips. Somebody shouts. You have about a minute before the whole fort wakes, and you can run for the rope or for the gate bar. You run for the gate.

### 4.3 Keeping watch

**Standing guard should be one of the best parts of the game,** because you never know whether what you just heard matters. A shift lasts about five to eight minutes. **You don't stand watch every night.** On other nights you sleep in your boots, and the game picks up at whatever wakes you, or at morning. As you rise, your post becomes the rounds, walking the dark and checking on everyone else.

- **You have a post and a job:** walk your stretch, feed the fire, check the gate bar, meet the next sentry, and pass the word along
- **You have a partner.** This is where people talk about home, food, who's sleeping with whom, and what they're afraid of
- **Every sound has a real source:** a fox, a loose shutter, a drunk, a deserter, a scout, or thirty men lying in the grass
- **You decide what to do.** Listen longer, throw a torch, call for the password, send your partner, shoot, wake the officer, or ring the bell
- **Being wrong costs something.** Ring the bell for a deer, and exhausted men stand in the rain and come slower next time. Say nothing, and someone may not wake up. Shoot at a shape, and it may be the baker
- **Your body gets in the way:** cold hands, wet clothes, and heavy eyes. You can fall asleep standing up
- **Settle in** to let slow time drift past while you watch. Tired people notice less
- Sometimes nobody comes to relieve you, and you have to decide whether to leave your post to find out why
- A friend asleep on watch can be woken, covered for, or reported. In the Roman army it could mean death

**Britons watch too.** Lie in wet grass and learn a fort by heart: who limps, who whistles, which torch goes out first, and when the guards change. Then use it.

**The test:** a player finishes a shift where nothing happened and wants to tell somebody about it.

---

## 5. THE TWO SIDES

### 5.1 The Romans

About thirty people hold a fort built for hundreds: three squads of eight, and a few others such as the commander, surgeon, smith, and cook. They're far from home and badly outnumbered: Syrian archers, Dacians, Gauls, Britons serving Rome, and legionaries with the famous banded armor, curved shields, crests, and red cloaks.

- **Home:** walls, gates, towers, headquarters, barracks, granaries, workshops, stables, hospital, bathhouse, shrine, ditches, and artillery
- **By day:** repair, build, haul, forge, drill, patrol, fetch supplies, hunt raiders, and visit the village
- **By night:** watch, defend, search, put out fires, retake what was lost, or slip out and hit them first
- **They fight with** formation, shields, armor, artillery, discipline, and walls
- **They follow orders.** Below command, each day brings one duty and some time of your own. Refusing has a price

### 5.2 The Britons

The Maeatae and the clans who join them want Rome off their land. They look and sound like nothing the Romans understand: beautiful, frightening, and every one of them different.

- **Home:** a hillfort or lake village with farms, forest camps, and marsh hideouts. Over many runs it can grow from one scared village into a war town with forges, stables, workshops, stores, and halls for visiting clans. You build it, feed it, and defend it with as much depth as the fort
- **By day:** scout, ambush the road, win over clans, cut timber, build engines, make weapons and masks, hunt, and train
- **By night:** climb in, cut throats, burn, steal, terrify, dig, or attack with everything
- **They fight with** ambush, speed, terrain, noise, terror, and sudden mass attack
- **They follow people.** Earn respect through courage, gifts, and success, and clans will follow your orders into anything. Waste their lives, and they argue, hold back, or go home

**The same ground should give you two different games.** Both sides can fight in formation, lay an ambush, build, raid, and improvise. Who turns up, what they bring, and what you owe them make the difference.

| | Romans | Britons |
|---|---|---|
| The hard decision | Which part of the fort can you afford to lose? | Which opening is worth committing your people to? |
| A good afternoon | Drill a relief through a narrow door until two ranks can trade places under pressure | Learn the sentries' changeover and persuade two rival bands to act on the same signal |
| A good fight | Keep shields touching, make room for a short thrust, pull the wounded back through the line | Draw a shield out of line, seize the rim, and give your partner a clear run at the gap |
| Building | Take the roof off a workshop to get a covered route to the gate | Build a screen wide enough to hide a ladder crew and light enough to turn in the ditch |
| Losing a leader | The next in rank inherits the post, the orders, and the consequences of changing them | Someone has to earn the support of the people who came for the dead leader |
| What you fear | Leaving the wrong stretch of wall empty | Getting inside and hearing the Roman line close behind you |

**Bring the Britons home.** The frightening mask comes off. The person who wore it sits by the fire trying to mend a borrowed cloak before its owner sees the hole. Give their homes, jokes, work, and rivalries the same care as the Roman barracks. Let players on either side discover what it costs the other to keep fighting.

### 5.3 What each side runs on

The four things that decide everything, all visible in the world:

| Romans | Britons |
|---|---|
| **People** fit to fight | **People** who will come |
| **Food** in the granary | **Food** to keep them in the field |
| **Materials** to repair and arm | **Materials** for ladders, engines, and weapons |
| **Morale:** will they hold? | **Morale:** will they attack again? |

- **Neither side can just wait.** The Britons have eight days. The Romans start without enough food, wood, medicine, or people to last that long behind closed gates, so somebody has to go out
- **Good choices cost something.** Torches show you the enemy and show him where to shoot. Resting the wounded leaves a gap on the wall

### 5.4 Rank

| You are | Romans | Britons |
|---|---|---|
| **A fighter** | Hold a post, join patrols | Join raids, scout |
| **Leader of eight** | Run patrols, choose your squad | Lead a small raid of your own |
| **Second in command** | Run several squads, hold a whole wall, plan attacks out of the gate | Lead a war party or a whole clan |
| **In command** | Design the fort, plan the defense | Unite the clans, plan the siege |

- **You rise** through deeds people saw, empty places, and friends who back you. You can refuse
- **Rank decides how much of the place you run** (Section 7.2)
- **You plan from the first night, on either side.** A fighter chooses his own route, partner, and method. A leader of eight plans raids or patrols. A second in command plans one wall or one part of the assault. The one in command plans everything. In a bad week, everyone above you may be dead by the third day, and it's your fort now
- Rank carries over if you stay for another eight days

### 5.5 Language

Your own side speaks clear modern English. The enemy speaks a foreign language, so shouts in the dark are only frightening noise. Some people know both, and you can learn. Period languages for everyone are an option.

---

## 6. THE SIEGE

**This is what the whole game builds toward.** It must be brilliant from both sides.

### 6.1 Ways in, and ways to stop them

| Way in | How Britons do it | How Romans stop it |
|---|---|---|
| **Over** | Ladders, ropes, hooks, a climb in the rain, a heap of bodies | Push ladders, cut ropes, stones, boiling water, spears in the gap |
| **Through** | Ram or burn the gate, break or pull down the wall | Brace it, wet it, burn the ram, build a second wall behind the first |
| **Under** | Tunnels, drains, digging out a corner | Listen, dig to meet them, flood or smoke the tunnel |
| **Inside** | Stolen armor, a traitor, a man hidden in a cart | Passwords, searches, dogs, roll calls |
| **Hunger** | Cut the road, burn the granary, foul the well | Hidden stores, scavenging, night raids for food |
| **Nerve** | No sleep, noise, heads on stakes, officers killed one by one | Rest, songs, leaders, hitting back |

**Every fort has many good answers.** Give goals, never solutions. Every major goal needs at least five workable approaches, and good ideas we never planned should work.

### 6.2 Planning the attack as a Briton

This is a full strategy game played from inside it, with eight days to do it. Do these well, badly, or out of order:

1. **Gather.** Clans arrive, argue, and leave all week. Win them over. Each wants something.
2. **Scout.** You know only what someone has seen. Count sentries, find the weak stone, watch the patrols, question prisoners, bribe a trader, or walk in through the gate with goods to sell.
3. **Plan** around the **war table,** a model of the fort made of sticks, stones, and mud beside the fire. It shows only what you've learned, and old information can be wrong. Move the pieces, draw routes, choose who leads, and agree on signals.
4. **Prepare.** Build ladders and engines, dig, hide weapons, plant people inside, and stock the camp.
5. **Surround.** Build the siege camp, block the road, raise screens, and guard against Romans slipping out to burn it.
6. **Soften.** Starve them, keep them awake, burn stores, throw dead cattle over the wall, and fake attacks until they stop believing the bell.
7. **Assault.** Fake at one wall, climb another, open the gate, and pour in.
8. **Adapt.** The ladder breaks, the ram burns, or the west wall is suddenly empty. Change the plan, send the reserves, or get everyone out alive.

**The clans** give you an army of proud, difficult people. Each world makes its own from strengths like these:

| Clan | Brings | Wants |
|---|---|---|
| **Marsh** | Stalkers, poison, hidden paths | To strike first and unseen |
| **Hill** | Climbers and slingers | To be first over the wall |
| **Forest** | Axes, timber, engine builders | Iron and loot |
| **River and coast** | Boats, ropes, swimmers | The supply boats |
| **Horse** | Chariots and fast raiders | Open ground and glory |
| **Smiths** | Weapons, armor, repairs | Their homes protected |
| **Far north** | Huge warriors nobody trusts | To be paid before they fight |

Rivals placed side by side may race each other up the ladders or start fighting.

### 6.3 Planning the defense as a Roman

The defense has the same depth, built around a place you know by heart and people you can't replace.

1. **Read the signs.** Smoke, tracks, horns, missing scouts, and the sound of chopping wood tell you what's being prepared.
2. **Plan at the headquarters table** with a true model of your fort: who holds which wall, where the reserve waits, what each bell means, and where to fall back.
3. **Build for it.** Thicken, dig, stake, block streets, raise platforms, and choose which parts of the fort to give up.
4. **Strike out.** Burn their engines, bring in supplies, hit their camp, or kill the one leader holding the clans together.
5. **Hold.** Move people to the danger, spend the reserve at the right moment, and keep them believing.
6. **Fall back and take it back,** building by building. Losing the wall isn't losing the fort.

### 6.4 Giving orders

**Both sides command the same way,** from a few friends to an army.

- **Close by, shout and point.** Quick orders in a fight: *with me, hold, go there, fall back.* Hold the button a moment longer for more: *spread out, get down, climb that, burn that, bring him alive*
- **Farther away, use signals:** horns, drums, banners, torches, and runners. You choose what each call means, and the enemy can learn it, copy it, or silence it
- **Set orders ahead of time:** "When the horn sounds twice, take the gate." "If the ram burns, fall back to the trees"
- **Trust your leaders.** A good one uses his head when the plan breaks. A proud one charges too early
- **See the whole fight** from a tower or hill, or lead from the front and trust the plan
- Orders must be fast, clear, and reliable. When someone doesn't follow one, you can see why: fear, noise, a blocked path, or a grudge

**Give the same order from either side.** A Roman officer can send the reserve to the gate at once, then answer for the post left empty. A Briton leader can ask a clan to take the gate while the council is still arguing. The clan that pledged itself to you may already be moving. The one whose wounded you left in the ditch may demand that you go first. Let both sides make reliable plans by learning who they can count on.

### 6.5 Engines

- **Design your own** from the same parts as everything else (Section 7.1): ladders, rams, screens, towers, stone-throwers, bridges, cranes, traps, and things nobody has tried before. Build one badly and it breaks, tips over, or throws the stone backward
- **Britons start with ladders, hooks, and fire,** and learn bigger engines from deserters, prisoners, and stolen machines
- **Romans** have bolt-throwers and stone-throwers from the start, and never enough people to work them
- Engines need crews, take time to move, burn, get stuck in mud, and can be captured and turned around

### 6.6 The war underground

The ground is real, so **you can dig.** Attackers tunnel under the wall, prop it with timber, and burn the props to bring it down. Defenders set a bowl of water on the ground, watch it tremble, and dig to meet them. Then men fight on their knees in the dark with short blades. Tunnels flood, fill with smoke, and cave in on everybody.

### 6.7 The land is a weapon

| Place | In a fight | Attacking | Defending |
|---|---|---|---|
| **High wall** | Hook a leg and tip him over | Climb under rain noise, undermine | Drop stones, tip braziers |
| **Bog** | Break his footing, hold him under | Rise from the water, lure heavy men in | False paths, burning reeds |
| **River** | Let the current take his shield | Fire rafts, dam and release it | Break the bridge, string chains |
| **Forest** | Trap his swing against a trunk | Fell trees, drive animals at them | Clear ground, hang bells |
| **Coast** | Fight between waves | Land at night, wreck supply boats | Trap raiders between tide and cliff |
| **Snow and ice** | Stamp the crack beneath him | Tunnel through drifts, start an avalanche | Ice the slope, break the lake |
| **Hillfort** | Charge downhill into the ditch | Cut the water, climb the forgotten side | Roll logs, use crooked gateways |
| **Cave or tunnel** | Fight by touch and sound | Block the air, flood it, send dogs | Snuff the lights, drop the roof |

### 6.8 The commanders

**Each side has a commander, run by the same system.** He decides when to raid, when to surround, when to attack, and how to defend, using only what his side could know. Yours gives you orders until you take his place. He's a real person with a personality, a favorite method, spies, and flaws. He learns from what worked last time, and he can be tricked, provoked, captured, or killed. Repeat a trick and he answers it within a day or two: a doubled guard, a blocked drain, or a trap where you came in last time.

The storyteller (Section 15) handles luck, weather, and trouble. It never decides either side's plans.

### 6.9 Nights people talk about

No two assaults should feel the same. When the situation truly allows it, nights like these should happen:

- Fog so thick that both sides are in the ditch before anyone knows
- The gate opens from the inside
- A friend is tied up in front of the wall while his captors shout for your answer
- The granary is burning and so is the hospital. You can reach one
- Their champion stands alone in the snow and says your name
- A siege tower full of men starts to lean
- A cart full of food is stuck a mile away, surrounded, and it's snowing
- You're trapped on the wrong side of the wall until morning
- A tunnel breaks into your own cellar
- The wall comes down, and everybody stands there looking at the hole
- One last charge out of the gate, because the food is gone

### 6.10 How big it gets

| Event | People involved in a Standard game | How often |
|---|---|---|
| Ambush, sabotage, brawl, duel | 2 to 10 | Almost every day or night |
| Raid or patrol fight | 10 to 30 | Whenever the two sides are hunting each other |
| Major assault | 40 to 120 | Any time. Never on a schedule |
| **Great battle** | Hundreds, growing to thousands | In Full garrison games when armies meet at the fort, and in Battlefield mode |

- **People die, a lot, and it's brutal.** Eight hard days can kill most of the garrison and half the war band. New people arrive afterward to know, train, and lose
- **Never soften a wound to hit a number.** Adjust reinforcements, courage, and retreat instead. The simulator must report the numbers so both sides stay able to win
- **Great battles** add shield walls, artillery, cavalry, and burning towers. You're always one body inside them, able to turn them with a champion, a breach, a banner, or mad courage
- **Chariots** are physical, with horses, harness, wheels, driver, and warrior. They skid, tip, lose wheels, drag men, and launch you into a leap. Every world has somewhere to use them
- Mounted combat has real momentum, frightened horses, and hard falls
- Crowds push with real weight, and killing the right person can collapse a line

---

## 7. BUILDING, RUNNING, AND SURVIVING

**This half of the game is as important as the fighting.** Give it the same depth, time, and care. A player who loves building and managing should be able to spend most of a run doing it, and win because of it. What can be built can be broken, and one material system handles both.

### 7.1 Building

**Building is as free and creative as *Valheim*, and then the enemy tries to tear it down that night.** Players should be able to make things we never thought of.

**Real parts, joined any way you like**

- Logs, beams, posts, planks, stone, turf, clay, woven branches, thatch, hides, rope, nails, iron, doors, and wheels
- Cut them to any length, set them at any angle, and join them with pegs, notches, nails, rope, or mortar. Each joint has real strength
- Helpful snapping makes clean work easy. Turn it off to place anything anywhere
- **Loads are real.** Weight travels down to the ground. Good framing stands for years, and bad work creaks, sags, and falls. Chalk marks and creaking show what's under strain, with a clearer optional view

**Moving parts**

- Hinges, axles, pulleys, levers, counterweights, ropes, latches, and trip lines all work
- Build drop gates, swinging logs, trapdoors, drawbridges, falling ceilings, cranes, lifts, water channels, alarm lines, collapsing stairs, or something ridiculous that works once
- Siege engines (Section 6.5) use exactly the same parts and rules
- Test your ideas on a straw man, a sack of stones, or a volunteer

**Fast enough for eight days**

- Placing a beam takes seconds. A barricade takes a minute or two, a trap a few minutes, and a new tower most of a day with help
- **Your people build with you.** Do the clever part, show them the rest, and they carry, dig, and finish it. Their skill, tiredness, and mood show in the result
- Save a design and your crew can build it again anywhere they have the parts

**Tear the fort apart to save it**

- Almost nothing comes in from outside, so most material comes from what you already have. Rip up the barracks floor to brace the gate, burn the stable for warmth, or pull stones from the bathhouse to plug the wall
- Every repair costs something, and by the eighth day you can see everything you gave up
- Going outside for timber or iron is worth the risk

**What each side builds**

- **Romans:** walls behind walls, killing lanes, blocked streets, hidden doors, raised platforms, traps, and a last building nobody can get into
- **Britons:** engines, screens, bridges, tunnels, a siege camp that can defend itself, bog paths, ambushes, and a home worth fighting for

**Room to go big.** Between one eight days and the next, rebuild and redesign your fort or village for as long as you like, limited by materials and people. In Open Valley and creative mode, build anything, anywhere.

**The enemy studies your work,** goes for the weak joint, steals good ideas, and falls for a trap only once or twice.

**The invention test:** give ten players the same pile of parts and one broken gate. They should come up with ten different answers, most of which work, and at least one that makes everybody laugh.

### 7.2 Running the place

**You never have enough people for everything that must be done tonight.** Deciding what doesn't get done is the heart of it.

- **Jobs and priorities.** Decide who builds, hauls, cooks, forges, heals, hunts, scouts, drills, guards, digs, or rests, and what comes first when there isn't time for all of it
- **Shifts.** Set who works, sleeps, and stands watch, and when. Push people and you gain hours today and lose judgment, health, and tempers tomorrow
- **Areas.** Mark where people may go, where stores are kept, what's off limits, and where everyone runs when the bell rings
- **Standing orders.** "If the bell rings twice, the cooks take the gate." "Nobody opens the granary without me"
- **Rules of the house.** Rations, medicine, prisoners, refugees, drinking, punishment, and who gets the good boots. People have opinions about all of it
- **People aren't tools.** They get better at what they do, hate some jobs, work badly beside people they can't stand, and sometimes do something else entirely

**How much you run depends on your rank.** A fighter manages himself and has a say. A leader of eight runs eight people and one part of the place. The one in command runs all of it.

**The command view.** Once you lead anyone, you can lift the camera over your fort or camp and run it from there: give jobs, place plans, set areas, and check on people. It shows only what your people know. Alone, you can slow or pause time there. With friends, it keeps moving. One button puts you back in your own body, where the work and the danger are.

**Hand off what bores you.** Let a trusted person run the kitchen, the repairs, or the whole camp. How well it goes depends on who you chose. Players who mainly want to fight should never be forced to manage.

### 7.3 Making things

Everything comes from somewhere, passes through somebody's hands, and sits in a real place where it can be stolen, soaked, or burned.

| From | Comes |
|---|---|
| **Timber** | Beams, planks, shafts, ladders, engines, firewood, charcoal |
| **Scrap and ore** | Nails, points, blades, tools, repaired armor |
| **Hides and wool** | Straps, boots, shields, cloaks, bandages |
| **Grain, meat, and roots** | Bread, stew, beer, and food that keeps |
| **Herbs, honey, and vinegar** | Medicine, and a few poisons |
| **Fat, resin, and wax** | Candles, torches, sealing, and fire weapons |
| **Rope, sinew, and flax** | Bowstrings, fishing nets, engines, and traps |
| **Lead and stone** | Sling shot, ammunition, and things to drop on people |

- Workshops need tools, light, heat, and someone who knows how. Losing the only smith is a disaster
- Quality matters and can be seen. A tired man's nails bend, and a master's blade gets a name
- Decide what's worth making in eight days, and what's faster to steal

### 7.4 Staying alive

- **Hunger, thirst, cold, wet, and sleep** are real for everyone, including you. They change how people work, fight, and think, long before they kill
- **Food** can be hunted, fished, foraged, traded, stolen, stretched, or poisoned. Horses can be eaten, and people won't forget it
- **Warmth** comes from fire, dry clothes, walls, and other people. Every room has its own temperature, damp, smoke, and draft
- **Filth kills.** Full latrines, bad water, rats, and unburied bodies bring sickness
- **Wounds are tracked part by part:** bleeding, broken bones, infection, fever, pain, and shock. Clean, stitch, set, cut, or pray, with the skill, light, and supplies you have. Sickness spreads by contact, so decide who gets shut away
- **Outside the walls, alone,** you can survive by making fire and shelter, hiding, tracking, trapping, and knowing when to come home

### 7.5 Strategy

**There must be many real ways to win, and each should feel like a different game:**

| Romans | Britons |
|---|---|
| **Dig in:** build so well they can't get through | **Hit hard:** everything, early, before they're ready |
| **Strike out:** burn their camp and never let them settle | **Choke:** cut off food, water, and sleep |
| **Hunt the leaders** until the clans fall apart | **Get inside:** traitors, tunnels, stolen armor |
| **Trick them:** fake numbers, fake weakness, false signals | **Break their nerve** until they open the gate themselves |
| **Arm everyone:** villagers, cooks, and prisoners | **Out-build them** with engines nobody has seen |
| **Give ground slowly** and make every building cost them | **Win every clan** and arrive with ten times the people |

- Everything you know about the enemy came from a scout, prisoner, trader, or guess, and it may be old or a lie
- The other side is running its own place under the same rules. Its hunger, sickness, arguments, and mistakes are real, and you can cause them
- No plan should be best in every world. If simulations show one winning too often, fix the reason

### 7.6 The place remembers

- Every burn, patch, bloodstain, and rebuilt corner stays for as long as you play in that world. You should be able to walk a friend around and tell the story
- You name things. The tower where your friend died can carry his name, and people will use it
- Trophies, graves, captured banners, and enemy heads go where you put them, and people react to them

**Give each fort a place you'd miss.** A stair worn hollow on one side. A warm patch of wall where the cook dries socks. The little court where your eight eat when it's fine. Make at least one of these places part of an ordinary trip between bed, work, and watch. Learn it in peace before you have to fight there. These are examples of what the systems should produce. Never script them or place them in every world.

- **Let people move with the place.** Pull down the cookhouse and the cook finds somewhere else to work. By evening the wounded are complaining about smoke in the hospital. Follow the pots and you can find your supper
- **Let yesterday's work change today's fight.** You used the long stair treads to bar the gate. That leaves a jump on the way down. You can still make it. The friend you're trying to carry can't
- **Let the enemy learn the place too.** A raider might find the same patch of warm stone by feeling for the kitchen flue in the dark. If the kitchen moves, the stone goes cold
- **Give the hillfort and village the same memory.** The hall where the clans first ate together becomes a workshop for the ram. The benches go into the frame. A week later you can still see the carved end of your seat sticking out of the Roman gate

**See what the eight days cost.** Offer a short, skippable time-lapse from fixed viewpoints, taking in every dawn and the final scene. Show repairs, salvage, damage, and where people lived. For places behind enemy lines, use only views your side actually saw. Let players stop on a change and see what caused it. Keep it in the Chronicle. A quiet week can leave the roof whole.

**Show someone their first morning and their last from the same spot.** They should recognize the place, point to something they did to it, and tell you how it changed a fight.

### 7.7 Havoc

**One small mistake can ruin everyone's night.**

- **Everything can be wrecked:** gates, walls, towers, roofs, bridges, boats, dams, trees, ice, slopes, forts, and villages
- **Partial damage matters.** Saw halfway through a beam and wait for someone heavy
- **Chain reactions, never scripts:** a dropped torch lights the hay, the stable burns, horses bolt, the gate guard is trampled, and the raiders get in
- Fire, oil, flood, avalanche, stampede, smoke, sickness, and badly aimed engines can all start it
- **People make it worse.** They panic, shout wrong orders, loot, save the wrong thing, and hit friends in the smoke
- Nobody is safe from it, including whoever started it

**The havoc test:** a fort, one torch, and ten minutes. Everyone should cause a different disaster, understand how it happened, and want another go.

---

## 8. THE FIGHT

Damage comes from what hit, how fast, at what angle, how sharp it was, and what was in the way.

### 8.1 Control

- **Close third person** by default, showing footing, wounds, and stance. A complete first-person view is optional
- **Mouse or right stick looks around. While attack is held, it moves the blade** and the camera follows softly
- **Tap** for a simple cut along your last motion. **Hold** to steer the whole swing: line, depth, and rotation, with redirection at a real cost in momentum
- **Thrust** has its own input: hold to aim the point, release to drive it in. With a spear, tapping attack also thrusts
- **Guard** gives the same control to your shield or off hand. If both are held, the last one pressed is steered and the other hand keeps its position
- **Bows, slings, and throws:** hold to aim, release to loose
- **Separate inputs** for grab, kick or shove, and changing edge or grip. Orders follow Section 6.4
- **Soft focus** favors whoever you're facing and never locks on
- **Prototype at least three control schemes,** keep them switchable, and let me choose by playing
- **Easy to start.** A new player can win a fight in the first ten minutes. Help reads your intent for aim and edge, eases off as you improve, and can be fixed at any level. It never does better than a clean human cut, and it'll be off in ranked duels when they arrive (Section 23.6)
- Your motion starts immediately, and physics shapes how it finishes
- Controller, mouse and keyboard, and VR with motion controls

**VR and motion controls**

- **It's the same game,** with the same world, rules, saves, and co-op, on a PC headset. Every part of it can be played in VR, including running the place
- **Your hands move the weapon,** and the same physics decides what happens. Weapons still have weight. If your hand moves faster than your character could swing, the blade falls behind, so wild waving does very little
- Grip with one hand or two, raise a shield, draw a bow, throw, grab, and shove with real movements
- **The command view becomes a model of your fort** that you stand over and reach into
- **Comfort comes with choices:** ways to move and turn, seated or standing, left-handed, and reduced motion. Never wrench the player's view when they're hit, thrown, or knocked down
- **Plan for it from the first day.** Hands, first-person bodies, interface, and outlines must all work in a headset, so test each of them there as it's built
- You can't wear a headset. Test with a simulated one, label VR untested until I've played it, and put what I need to check in `OWNER.md`

### 8.2 Techniques

- Cuts, thrusts, parries, feints, ripostes, binds, and clashes
- **Edge matters:** a flat hit slaps, a true edge cuts
- Half-swording, pommel strikes, murder strokes, shield punches, and rim strikes
- **Stolen momentum:** use the bounce off a shield, bone, or wall to power the next strike
- **Real tells:** read hips, feet, shoulders, breath, and eyes. There are no warning icons
- **Real feints** work only if your weight sells them
- **No invincible dodges:** slip by inches, or turn so a blade skids off armor
- **Breath:** strike as you breathe out. Being hit while breathing in staggers you
- **Use the crowd:** move enemies into each other's way and each other's swings
- **Impossible saves:** bat a knife from the air, or catch a spear and send it back
- **The leap:** sprint, jump, and drive the blade down past the collarbone. Mistime it and you land on his spear

### 8.3 Hands, ground, and finishing

- Grip limbs, hair, armor, straps, shields, ledges, and weapons, including his
- Throw, trip, tackle, choke, break joints, headbutt, bite, gouge, and stomp. Leverage and footing decide it
- Kick people off walls, down stairs, into fires, onto spikes, and through ice
- **Finishers are never canned.** They come from position, wounds, weapon, and place, and can be interrupted, countered, or botched
- One spear can take two men if they stand badly
- Rare slow motion for kills that earned it, with an off switch. X-ray views belong to replays, training, and treating wounds, and can be switched on for live kills

**Fight on ground you changed.** Catch a spear shaft under the beam you fitted yesterday. Drive a shield into a doorway narrowed by a second frame. Put a foot where the stair used to be. Use the actual reach, grip, footing, and strength of the joint. A good brace might hold two men. A bad one might come away in your hands. Try the same moves from both sides.

### 8.4 Feel

- Impact pause matched to real energy, restrained camera, and deep, wet, crunching sound
- Exhaustion slows swings, ruins balance, and shakes the hands
- The silence after a kill matters as much as the noise

### 8.5 Hero moments

Fight cleanly in real danger and the world changes around you. It can't be bought or triggered by a button.

1. **It goes quiet.** You hear breath, steel, and the step behind your back. Every player should feel this in their first run or two
2. **They hesitate.** The nearest enemies falter
3. **They step back.** With mastery and a name they already fear, a whole line gives ground

You gain no damage, armor, or speed. They move because they're truly afraid. One sloppy moment ends it. The enemy always answers: a champion, a new plan, or a price on you.

### 8.6 Getting better

There are no levels and no "+10% damage" perks. Everything that grows can be seen and touched:

- **Your skill,** sharpened by teachers, sparring, and people who beat you. Learn a master's signature move by earning it or taking it
- **Your body.** Training and good food between one eight days and the next build strength and wind. Reach, mass, scars, and lost fingers are real
- **Your gear.** Stolen, repaired, smith-made, then masterwork. **If an enemy is wearing it, you can take it off his body**
- **Your people.** Recruits become hard veterans who trust you and fight well together. What they learn beside you is in Section 13.2
- **Your home.** The biggest thing you build and the thing you most want to protect

**Fighting styles** come from those choices. Mix them freely:

| Romans | Britons |
|---|---|
| Shield-wall anchor | Bog stalker |
| Long-sword duelist | Two-handed axe breaker |
| Composite-bow archer | Spear dancer |
| Curved-blade fighter | Terror-maker with masks and sound |
| Scout and night hunter | Trapper |
| Surgeon who knows exactly where to cut | Charioteer |
| Engineer and artilleryman | Infiltrator in stolen Roman kit |
| Wrestler and brawler | Beast-handler with dogs and cattle |

| Playtime | What mastery looks like |
|---|---|
| 1 hour | Survive one man |
| 20 hours | Beat three |
| 100 hours | Decide where everyone stands |
| 1,000 hours | Clear a courtyard untouched |

Beginners look desperate and masters look mythic. Weaker fighters win with planning, friends, traps, and nerve, so nobody needs mastery to survive. Even a master gets tired, hurt, shot, burned, and surrounded.

---

## 9. BODIES, WOUNDS, AND GORE

- **Always-active ragdolls.** Muscles drive a physical skeleton that balances, stumbles, braces, and catches itself. Animation supplies the intent, physics supplies the result
- **Layered bodies:** cloth, armor, skin, fat, muscle, tendon, bone, organs, and vessels, each resisting differently
- **Free cutting:** the blade removes exactly what it passes through. Half a hand, a diagonal torso split, the top of a skull
- Weak swings stop partway. Weapons lodge in bone until kicked free
- Full and partial decapitation, limbs hanging by what's left, and heads rolling downhill in their helmets
- **Full disembowelment:** guts spill, slide, snag, tear, and steam while the wounded try to hold them in
- Bones break where the force lands and can come through the skin. Blunt weapons cave in helmets, break jaws, and scatter teeth
- Impaling, and pinning people to doors, trees, and each other
- Severed parts are real objects: kick them, throw them, trip on them, or carry them home
- **Blood** pulses with the heartbeat, weakens, runs, pools, soaks, freezes, steams, slicks floors, loosens grips, and leaves trails for people and dogs. You stay covered until you wash
- **Injuries change behavior:** cut tendons drop weapons, broken knees buckle, and blood loss brings weakness and collapse. People switch hands, crawl, clutch wounds, beg, panic, play dead, go berserk, or stab one last time
- **You suffer all of it too.** Wounds can be cleaned, stitched, burned, splinted, or amputated, and can go bad. Scars, a missing eye, or a hook hand are permanent
- Bodies pile up, block doors, freeze, sink, and can be hidden, dragged, burned, buried, or used as a shield

**Rhythm:** in the war, gore hits hard because it follows quiet. In creative mode and great battles, let it run wild. The same goes for the gladiatorial arena when it arrives.

---

## 10. WEAPONS, ARMOR, AND OBJECTS

- **Weapons have real mass, balance, stiffness, and edges.** Swords cut and thrust, axes cleave, clubs crush, spears skewer. Blades bind, scrape, catch, chip, bend, and snap, and the broken pieces still work
- **Weapons have histories.** Every notch, repair, owner, and famous kill stays. Broken swords can be reforged and carry their scars
- **Armor is separate layered pieces** with straps, gaps, and wear. Mail stops cuts but passes blunt force. Plate deflects, dents, and splits. Cut a strap and it hangs loose. A crushed helmet can blind the man inside, or need a smith to remove
- Shields splinter, trap weapons, and grow heavy with javelins. Cloth tears, soaks, freezes, burns, and can be grabbed
- **Anything is a weapon:** stools, pots, helmets, torches, tent pegs, roof tiles, frozen rope, severed arms, and heads

**Roman gear:** mail, scale, and banded armor; oval and curved shields; spears, javelins, long and short swords, daggers, axes, and tools; composite bows, slings, and whistling lead bullets; bolt and stone throwers; heirloom Dacian blades; cavalry horses and face-mask helmets. It looks practical, repaired, personal, and damp.

**Briton gear:** short spears with rattling bronze butts, javelins, slings, long iron swords, knives, axes, clubs, and small shields; the boar-headed carnyx, horns, drums, whistles, and bullroarers; chariots and small fast horses; furs, wool, leather, bronze armlets, torcs, tattoos, bone and bark masks, antlers, limed hair, peat, and ash; and stolen Roman kit worn wrong on purpose. Every warrior has a unique outline, markings, and sound.

**Outside history:** flails, maces, greatswords, nets, tridents, and other weapons belong to creative mode and, later, the gladiatorial arena, clearly marked.

---

## 11. WHO YOU FIGHT

### 11.1 They're as good as you are

- They read tells, fall for feints, make mistakes, and have personal styles
- Groups flank, bait, protect the wounded, argue, and lose nerve. Nobody waits politely for a turn. They hold back from fear, lack of space, or worry about hitting a friend
- They know only what they saw or were told, and they learn from what they survive

**How your old self fights (Section 3.5).** Remember habits that distinguish one player from another. At what distance do they start a cut? Which way do they turn after a shield bind? Do they step in when a friend goes down? Keep separate observations for different weapons, injuries, and company. When the game takes that person over, let those habits guide the same decisions any fighter makes.

You recognize your old self when they offer the high opening you used to offer, then go for the knee. You can fall for it. You might remember the trick and beat them to it. They have to read you from scratch.

### 11.2 Kinds of fighters

Each kind changes how you must fight, and you can tell them apart by outline and sound. Different kinds turn up in different runs.

| Britons you'll face | Romans you'll face |
|---|---|
| **Spearmen** who rattle, circle, and rush together | **Shield men** who close the gap and step on you |
| **Stalkers** who are already behind you | **Archers** who never miss a lit target |
| **Shield-breakers** with heavy axes | **Veterans** who say nothing and waste nothing |
| **Howlers** who break your nerve before the fight | **Banded legionaries,** nearly impossible to cut |
| **Climbers** with knives in their teeth | **Cavalry** with long swords and iron faces |
| **Dog-handlers** | **Hunters** with dogs and ropes |
| **Giants** who throw people | **Engineers** with fire, bolts, and stones |
| **Oath-men** who wear no armor and don't stop when they should | **Centurions** who make everyone around them braver |

### 11.3 Champions and reputation

- Each side has a few named champions in any run, and more over time, each with a face, a weapon, a way of fighting, and a reason. You hear about them long before you meet them
- They have no health bar and no hidden strength. They're simply very good. They run when it's smart, come back changed, and remember what you did
- Beat one and take his weapon, learn his move, wear his mask, or put his head where his friends can see it
- **You can become one.** Survivors talk, strangers know your scars, and people come looking for you. They copy your favorite moves and aim for your old injuries
- **Call out their best.** Both sides form a ring, and the result can change a night
- **Charge first and alone,** and others follow only if they believe in you
- People you spare may repay you, betray you, or speak for you

---

## 12. THE DARK

### 12.1 Fear

- Fear lives in the body: shaking hands, loose grip, shallow breath, bad footing, bunching, freezing, and flight
- It grows from darkness, isolation, wounds, dead friends, noise, rumor, hunger, and famous enemies. It shrinks with light, warmth, songs, food, leaders, formation, faith, and trust
- **Light pushes it back,** so Britons put lights out and Romans keep them burning
- Your own fear spoils breath, slows recovery, and dulls hearing. It never moves your blade at random

### 12.2 Stealth

- Light, shadow, sound, scent, wind, breath, footprints, and startled birds are all real. Mud, snow, reeds, and hobnails each sound different
- Hide bodies, steal uniforms, learn passwords, mimic calls, snuff torches, cut bells, and lie under bog water breathing through a reed while the cold takes your strength
- Learn the enemy's signals and use them to lure, split, or panic people
- Dogs track, warn, and sometimes refuse to go farther

### 12.3 Terror

- Bronze spear-rattles: one in the fog, then forty
- A war horn answering from the wrong direction
- Trees that weren't there yesterday, because some of them are men
- A mask at the edge of the light, standing too still
- Heads on stakes, facing the fort, then facing away
- A friend's voice outside the gate, using yesterday's password
- Empty barracks with one warm bed
- Still water, with someone under it

**The Britons do this on purpose.** Playing them, you carve the masks, place the heads, choose the sounds, and watch which ones break which men.

**Playing a Briton is just as frightening.** You're inside their walls, the bell is ringing, and boots are coming up the street in step. There are dogs on your trail, shot whistling out of the dark, and iron faces that never change.

**Pacing:** dread, relief, discovery, violence, silence.

---

## 13. YOUR PEOPLE

### 13.1 Who they are

- **Everyone is a named person** with a face, family, friends, a rival, debts, beliefs, a fear, a skill, habits, and memories: "You left my brother at the ford"
- **In a Standard game, you can know everyone.** About 30 people in the fort, 25 in the village outside, 80 to 120 Briton warriors, and about 60 more at their home. New people arrive and others are lost. In bigger battles, anyone who comes within reach of you becomes a real person
- **Your own people come first.** You share a room, meals, work, and watches with the same small group, and at least one joins almost everything you do
  - **Romans have eight,** the real basic squad of the Roman army, who shared a room and cooked together
  - **Britons have six to ten:** a family, neighbors, or a war band, some of them related, with older loyalties and older arguments
- **Meet them gradually.** On the first night you get close to two: the friend who teaches you to swing, and your partner on watch. You come to know the others over the next two days, through work, meals, and trouble. If you lead, start by giving jobs to three or four, then all of them
- **The leaders.** You know five or six well through work, meals, and trouble, so killing or saving one matters

| Romans | Britons |
|---|---|
| Commander of the fort | War leader |
| Second in command and squad leaders | Clan heads and family elders |
| Watch officer: passwords and sentries | Scout leader: every path |
| Standard-bearer: heart of the unit | Horn-player: voice of the war band |
| Surgeon, smith, engineer, quartermaster | Healer, smith, mask-maker, seer |

- Leaders are careful, vain, brilliant, cruel, beloved, drunk, or secretly working for the other side. **Kill one and the battle changes:** his people may break, freeze, avenge him, or follow someone worse
- A few Romans may still get through before help arrives. Clans join the Britons when they're winning or won over

### 13.2 What makes each one different

- **Body:** long reach, bad knee, iron grip, light sleeper, strong swimmer
- **Skill:** bog-wise, wall-climber, night eyes, steady hands, horse sense, knows both languages
- **Mind:** freezes at blood, laughs in danger, never forgets, can't lie, afraid of the dark
- **Bonds:** protects recruits, hates the centurion, loves someone across the wall, owes you a life
- **Belief:** reads omens, trusts only Mithras, won't fight near the old stones

**Skills** improve with use and show in the result: fighting, shooting, building, smithing, healing, cooking, crafting, hunting, scouting, animals, speaking, and leading. Some people love a job, and some are miserable in it no matter how good they are.

**The right person for the job.** A shepherd reads weather, a miner hears tunneling, a fisherman handles boats, and a hunter notices the wrong silence. Base this on experience, never on ethnicity. People can learn and surprise you.

**What you learn fighting together.** The people and moments here are examples. Every pair should develop its own habits.

- **It starts in practice.** Dacus tends to step right after a bind. The first time, you get in each other's way. Try it again in the yard. He learns to leave your sword room. You learn when to follow him through
- **It has to work under pressure.** A pair who have held a stair together know when to exchange places. Two raiders who have fought together know how long one can hold a shield aside while the other gets a thrust in. Both can still mistime it
- **People read cues.** They see a shoulder turn, hear a familiar shout, or feel a shield give. Smoke, noise, a broken wrist, or a new partner can spoil the move. Nobody reads your inputs, shares your view, or gets extra damage for being your friend
- **Trust and skill are different.** The person who knows exactly how to get you out may remember you leaving his brother behind. A loyal recruit may come at once and get in the way. Show the hesitation or mistake in the fight and let people talk about it afterward
- **The squad learns without you.** People drill, fight, and stand watch in pairs and small groups. They pass on what they know. If you die and carry on as one of them, you inherit that person's experience and reputation. The others have to learn how you fight in this body
- **You feel the loss in your hands.** The new man has the same shield and just as much courage. You step wide for the cut you've made a hundred times. For the first time in weeks, nobody covers your left

A practiced pair can learn a new habit or break an old one. Give them chances to work it out in the yard, on patrol, or in a real fight. You should be able to spot the difference with every name and display turned off.

### 13.3 Moods

- **What lifts them:** hot food, sleep, a dry bed, music, winning, a letter, a joke, a prayer, a good day's work
- **What drags them down:** hunger, cold, wounds, bodies left lying, a cruel officer, jealousy, guilt, and too many nights on the wall
- **When someone cracks, it fits who they are.** One drinks the medicine. One picks a fight. One walks out into the snow. One sets a fire. One becomes the bravest person you've ever seen for about ten minutes
- **They live with each other, not only with you.** They make friends, feud, gossip, steal, forgive, gamble away their boots, and take sides
- **They leave marks.** People scratch pictures and names into walls and gear, showing what really happened, including what you did

### 13.4 Making it yours

- **You.** Create a man or a woman on either side: face, build, age, voice, origin, scars, hair, tattoos, trade, skills, traits, and past
- **Your people.** Name, equip, train, and post them. Pick from a long list of recorded names, or type any name and choose a recorded nickname for people to shout. Create people by hand, from their face to their worst secret, and put them in any world
- **Your gear.** Paint shields, wrap grips, engrave blades, sew cloaks, dye cloth, hang trophies, mix armor pieces, and carve masks that change how others fear you
- **Your side.** Design banners, shield patterns, colors, war paint, horn calls, and passwords
- **Your place.** Lay out, decorate, and name every building, wall, and grave
- **Your world.** Choose or edit the seed, land, season, fort, clans, supplies, people, reason the fort is weak, storyteller, and difficulty
- **A dog.** Find, raise, and train one. He warns, tracks, fights, and sleeps by your door. He can die, and players can turn that off. Horses have names, tempers, and fears too

### 13.5 Love

You can fall in love with **any man or woman** who could love you back, on either side of the war.

- Everyone has their own taste, pace, and past. Some want you, some never will, and some are already with somebody
- **It can start fast,** because nobody knows who will be alive on the eighth day. It grows if you both stay
- **It grows from living together:** shared watches, danger, jokes, work, arguments, and trust. There's no gift meter and no right answer to pick
- It can be steady, secret, messy, one-sided, or doomed. People get jealous, part, make up, and lie. Others fall in love without you, and it changes who stands where in a fight
- **It matters in the war.** Your lover may be posted on the worst wall, captured, or at home with the enemy marching that way
- **Across the wall,** a trader, scout, spy, or former prisoner may be real, a trap, or both
- Roman soldiers of this time couldn't legally marry, and many had partners in the village anyway
- You can marry by your own people's custom and share a home. Love scenes stay tender and close the door before anything explicit

### 13.6 Losing them

- **They have habits you rely on.** One covers your left, one hums on watch, one saves you bread. You notice when it stops
- **Dying takes time.** Hold a hand, press the wound, lie to him, carry him, or leave him. Last words come from what you really shared
- **Absence stays:** an empty bunk, a gap in the line, a dog waiting at the gate, and a name you scrape off the roster yourself
- **Grief changes people.** Some break, some drink, some turn cruel, and some become brave
- Choose what follows: burial, a letter home, revenge, or silence
- Your own people never die as a line in a report. You're there, you come running, or you find them
- Never announce a death with music or a sudden backstory

### 13.7 When it's you

- **Losing a fight often leaves you down, not dead.** A friend may drag you clear, you may crawl away, or an enemy may finish you or take you
- **When you die, you carry on as one of your own people,** who steps into your rank. Your body, gear, and enemies stay in the world, and someone may be wearing your helmet. People you trained fight better
- If they're all gone, you carry on as someone else on your side. Survivors and newcomers are put together into a new group
- **Protected hero** and **One Life** are options

### 13.8 Captives

**Taking people alive matters on both sides.**

- **It's physical.** Knock someone down, disarm them, use a rope, tie their hands, gag them, carry them, sling them over a horse, or march them home. They fight, bite, scream for help, play along, or run
- **Anyone can be taken, men and women:** soldiers, officers, warriors, clan leaders, smiths, healers, engineers, traders, and villagers. The right one can be worth more than a burned tower
- **Raids can be about people:** steal the engineer who knows the walls, seize a leader for a trade, or bring back the friend they took from you
- **What you can do with them:** question, trade, ransom, put to work, recruit, free, use as bait, or execute. They cost food and guards, and they plot, talk, get sick, make friends, and wait for a dark night
- **You can be taken too.** You wake among the enemy, disarmed and watched. Work, listen, make a friend, steal a tool, escape, or wait for the people who may come for you
- Many ancient captives were enslaved, and it happens here. Anyone can be freed, or free themselves

### 13.9 Executions

- **Who ends up on their knees:** spies, deserters, thieves, traitors, murderers, captured officers, and sometimes someone innocent
- **You may be on any side of it.** Give the order, argue, swing the blade, refuse, fake it, help them run, stand in the crowd, or be the one kneeling
- **Romans** do it by rank and rule in front of everybody. **Britons** decide it around the fire, where the family of the dead has a voice
- **It's a real blow with a real blade.** Hands shake, and a bad swing makes it worse for everyone
- **It always does something.** It can restore order, start a mutiny, frighten the enemy, or lead them to do the same to your friend in front of the wall
- **The hardest ones are personal:** the friend who fell asleep on watch, or the prisoner you've been talking to all week

### 13.10 Civilians

Outside the fort is a village of traders, brewers, smiths, and families. The Britons have villages of their own. Both can be protected, robbed, burned, or won over, and both sides need what they have, so trips run back and forth and get more dangerous every day.

- When an attack starts they run, hide, freeze, fight, loot, or go back for someone. They get in the way of your swing and your arrows
- **They come to the gate** with the Britons fifty steps behind them. Open it and you may let in the enemy. Keep it shut and everyone on the wall hears what happens
- Refugees eat the granary empty. Some bring skills, some bring sickness, and one may be a spy
- A stray arrow or a fire that spread can kill someone you bought bread from that morning. People will know whose it was
- **When Britons break in,** they find cooks, traders, partners, and slaves. Spare them, free them, rob them, take them, or kill them. Your own side will argue about it, and the story travels
- They remember. A village you protected warns you. One you burned opens a door for the enemy. One that watched another burn may hand over everything you ask for

---

## 14. THE WORLD

### 14.1 Seeds

A seed is a word or number that creates a complete world, playable from either side. The same seed always starts the same way, so players can share them. It creates the land, the fort, the clans' homes, both peoples, and the history between them.

| The fort | The Britons' home | The land |
|---|---|---|
| Hilltop stone fort | Hillfort with ramparts | High moor |
| Fort on the great Wall | Lake dwelling | River gorge |
| Turf and timber fort | Stone tower | Black bog |
| River crossing and bridge | Forest stronghold | Deep pine forest |
| Coastal fort and harbor | Sea caves and boats | Cliffs and tidal flats |
| Mountain pass blockhouse | High shepherd camps | Snowbound pass |
| Half-ruined fort | Farms and earth-houses | Farmland and burned fields |
| Marching camp and depot | Great war gathering | Ancient tomb landscape |

- Forts follow real Roman logic, then get bent by terrain, repairs, collapse, shortage, and stubborn commanders
- **Different seeds demand different strategies,** not only different scenery
- Take a random world, type a seed, or choose each part, including names
- Generated places must look composed by hand, with landmarks, framing, and empty space
- **Test hundreds automatically.** Each must be reachable, stable, winnable by either side in eight days, impossible to win by hiding, and distinct

**The first world is made by hand.** See Section 16.2.

### 14.2 Land, weather, and seasons

One seamless region about three to four kilometers across, with the fort, the village, and the nearest Briton home a few minutes apart. Longer trips skip the empty road unless something happens on it. Everything can be reached and returned from within a day.

- Rain kills torches, slicks grips, and covers noise. Mist decides who hunts whom
- Wind carries scent, sound, arrows, and fire
- Frost turns bogs into roads until the thaw. Snow records every step
- **Any season:** winter snow and frozen bogs, spring floods and mud, summer's short nights and fast fires, or autumn fog and full stores
- Storms, aurora, and eclipses
- Wolves, boar, deer, ravens, cattle, dogs, and horses live by their own needs

### 14.3 Everything is real

- **No magic inventory.** What you own is on your body, in a bag, on a mule, or in a cart. It has weight and can be stolen, soaked, or seen
- **Work is physical and quick.** Trees fall where the cut sends them, logs roll, and carts stick. Heating and hammering a blade takes a few good minutes, not a chore. Once you know a job, hand it to someone you've taught
- **Matter changes honestly.** Water floods and freezes, meat rots, wood burns to charcoal, iron rusts. Nothing floats, vanishes, or respawns overnight
- **Whatever you can do to the world, others can do too**

**The reality test:** pick any object in view and lift, throw, burn, soak, freeze, break, stack, tie, wear, or hit someone with it. Each should do what a sensible person expects.

### 14.4 The simulations underneath

**Aim for the depth of *RimWorld* and *Dwarf Fortress*, seen from the ground with a sword in your hand.** Everything below runs whether or not you're watching, in less detail when far away, and all of it touches the rest.

| Simulation | What it tracks | What it causes |
|---|---|---|
| **Bodies** | Every part, wound, illness, hunger, and tiredness | Who can work, fight, or stand up |
| **Minds** | Mood, fear, grief, loyalty, habits, beliefs, and memories | Courage, breakdowns, betrayal, devotion |
| **Relationships** | Friends, lovers, rivals, family, debts, and fighting partners | Who covers whom, and who doesn't |
| **Skills** | What people do, how well, and whether they enjoy it | Quality, speed, pride, and boredom |
| **Fighting together** | Who practiced and survived which moves together, what each saw, and who trusts whom | Who steps in, leaves room, or expects help that never comes |
| **Work and goods** | Jobs, tools, materials, and where everything is | Shortages, theft, hoarding, clever fixes |
| **Rooms** | Heat, damp, smoke, light, filth, and comfort | Sleep, sickness, tempers |
| **Fire, water, and weather** | Fuel, wind, flow, ice, mud, and rot | Disasters and opportunities |
| **Structures** | Load, damage, joints, and decay | Collapse, breaches, surprises |
| **Trade** | Prices, favors, smuggling, and trust | Help, or a knife in the back |
| **Information** | Who saw, heard, or was told what, and when | Rumors, mistakes, spies, ambushes |
| **Animals** | Hunger, fear, herds, and scent | Hunting, warnings, stampedes |
| **Command** | Orders, plans, messages, and misunderstandings | Brilliant defenses and stupid deaths |

**An example of it working together.** The well is fouled, so people drink beer. The cook is drunk, so the stew is bad. Six people are sick, so the north wall has one guard. He hasn't slept because his brother is one of the six. He leaves his post for ten minutes to check on him.

- A debug view must be able to explain any outcome step by step, and players can look back over what led to a disaster when a run ends
- Add depth only where players can see it, understand it, and do something about it

### 14.5 Beyond the walls

There are always reasons to leave the walls, and it's always a risk. **It's real, not a mission board.** People tell you, tracks show you, or smoke does, and things you ignore still happen without you.

| Romans | Britons |
|---|---|
| Reach a stranded supply cart first | Take the cart, or leave it there as bait |
| Burn a siege camp before it's ready | Steal a stone-thrower and learn to use it |
| Hunt a raider who knows your name | Break prisoners out of the fort |
| Win over a village, or empty it | Win a clan with a feast, a gift, or a fight |
| Retake a lost watchtower | Take a tower and turn it on its owners |
| Explore a dead fort for steel and stone | Raid the old tombs, if you dare |
| Arm and drill the villagers | Prove yourself against another clan's champion |
| Track deserters | Hire them. They know how the gate works |
| Hunt boar and wolves | Drive cattle past a Roman patrol |
| Hide supplies outside in case the fort falls | Build engines, hidden camps, and tunnels |

**Places worth going**

- **Rome's dead places.** About twenty years ago the army abandoned a whole line of forts in the north. One of its old outposts still stands nearby: collapsed barracks, a blocked well, weapons under the floor, and somebody's fresh fire
- Watchtowers, supply posts, tombs, stone circles, sea caves, wrecks, mines, bog paths, and wolf country
- Battlefields from earlier fights, including your own, with the bones and gear still there
- Going out at night is dangerous and pays well

### 14.6 A window into a grander world

- **Roman Britain:** Coria, Luguvalium, and Eboracum, known through traders, coins, orders, and gossip
- **The empire:** Syrian incense, Gaulish pottery, Spanish oil, and letters that took months. Marcus Aurelius has just died, and young Commodus rules
- **The tribes:** Votadini, Selgovae, Brigantes, and distant Caledonians, each with their own plans
- **Travelers:** merchants, tinkers, slave dealers, bards, healers, deserters, pilgrims, spies, and people who won't say where they came from
- **Religion:** Jupiter's altars, Mithras in a dark room, sacred springs, household gods, war gods, groves, bog offerings, and seers. Faith changes courage, loyalty, and choices, and the game never says who is right
- **Teases:** a road off the map, a sail offshore, a signal answered from too far north
- **The Chronicle** records every eight days you play. New worlds can mention the old ones, and a famous weapon or survivor may turn up

---

## 15. THE STORYTELLER

**No two nights or runs should feel the same.** The storyteller is what makes the days between attacks dangerous, funny, and strange. Take the best lesson from *RimWorld*: throw believable trouble at people with strong personalities, then let them make it worse.

**What it controls:** luck, weather, sickness, strangers, accidents, animals, discoveries, and good news. **What it doesn't:** either side's plans, which belong to the commanders (Section 6.8), and what people choose to do, which belongs to them. It picks only things that could really happen here and now, and never spawns enemies from nowhere.

**Choose its temper:** *Rising* builds and releases pressure, *Cruel* strikes when you're weakest, *Wild* does anything at any time, and *Gentle* leaves more room to live.

| Size | How often | Examples |
|---|---|---|
| **Small** | Several a day | A fistfight over dice. A dog brings in a hand. Someone sings in a language nobody knows. The cook quits. A merchant swears his bone is a dragon's. A tooth has to come out. Two sentries swap posts to meet lovers |
| **Medium** | About one a day | A stranger at the gate with a wound and a story. Fever in one barrack. A theft from the granary. A foal born in a storm. A deserter with a secret. A body in the well. A wedding on a bad day. Roll call finds one person too many |
| **Large** | None, one, or two in eight days | A mutiny. A plague. A flood. A traitor discovered. A leader murdered. A supply cart gets through, and it's full of the enemy. Lightning takes the tower. The river takes the bridge |

- **They collide.** The wedding is on the night of the fever, the groom is on watch, and the only surgeon is drunk
- **People decide what they become.** The same theft is a joke, a hanging, or a mutiny, depending on who did it and who finds out
- **Many mean nothing.** Some are only funny, sad, or strange. That's how the important ones stay hidden
- **Good things happen too:** a warm day, a found barrel, a returned friend
- **Bad luck is real,** but there's almost always something you could do about it
- **A few are longer mysteries:** a body under the barracks floor, a masked rider neither side claims, or heads that go missing. Each has a real human answer you can find, new in every world. Nothing supernatural is ever confirmed
- **Everything is remembered.** People mention it later, scratch it on a wall, or hold it against you
- **Starting target:** at least 200 small, 80 medium, and 25 large kinds, changing with the people, place, weather, and side. Don't repeat one until most of the others have had a turn

---

## 16. WAYS TO PLAY

**There is one game.** Every mode is the same simulation with different settings, so every improvement helps all of them.

### 16.1 Eight Days

The main game: either side, any seed, alone or in co-op.

| Setting | Choices |
|---|---|
| **Who you are** | A survivor or a new arrival, with any trade: fighter, surgeon, scout, smith, engineer, mask-maker, and more |
| **Your rank** | Fighter, leader of eight, or in command |
| **Size** | Handful, Standard, or Full garrison (Section 3.3) |
| **After day eight** | Leave, stay, start again as a new arrival, or face your old side in a separate save (Section 3.5) |
| **Death** | Carry on as a friend, protected hero, or One Life |
| **Storyteller** | Rising, Cruel, Wild, or Gentle |
| **Difficulty** | Recruit, Soldier, Veteran, or Last Man (Section 3.6), plus optional oaths such as no armor or never leave the wounded |

**Open Valley** has no eight-day limit. The war goes on around you for as long as you like. Fight in it, or live as a trader, smith, hunter, healer, bandit, or deserter, and build a place of your own.

**Co-op** is for up to four on the same side, joining at any time. Each player belongs to the same small group, with their own rank, bonds, and secrets. A joining player takes over someone who already lives there, and a player who dies carries on as another. One player may command while the others lead under them. Everyone shares one clock. It slows when anyone is in a fight, and sleeping through quiet hours needs everyone to agree. If one stands watch, the others can join in or do something else until morning. Carry, stitch, cover, bury, and betray each other.

### 16.2 Lucerna, the first world

The hand-made world, and where new players are pointed first. It's a normal eight days with a written cast and scenes that adapt to who is alive. *Lucerna*, "the Lamp," is only the soldiers' nickname for the fort. It was built for five hundred, and about thirty are left. You create your own character, as a survivor or a new arrival.

| Romans | |
|---|---|
| Marus, centurion | Asked for help, was refused, and hasn't told anyone |
| Iarhai, archer | Best shot in the fort, slowly losing his sight |
| Dacus, swordsman | Carries his grandfather's curved blade |
| Vindex, Briton scout | His cousin fights for the other side |
| Cornelia, brewer | Knows everyone's debts |
| Philon, surgeon | Buried the body under the floor |

| Britons | |
|---|---|
| Brica, war leader | Swore to burn the fort, and must hold the clans together to do it |
| Cunomar, champion | Kind at home. The garrison knows him only by his mask |
| Senna, mask-maker | Makes the war masks, and knows which ones work |
| Taran, horn-player | Can imitate any voice he has heard |
| Veda, cattle-trader | Sells to the fort and spies on it |
| Old Mori, seer | May be lying about everything |

Any of them can live or die because of you. Names are placeholders for a language consultant.

### 16.3 Quick play

- **Quick Siege:** choose a fort, a side, the weather, and the armies, and be fighting in under a minute, alone, with friends, or online with players on both sides
- **Battlefield:** the biggest battles, mixing players and AI
- **Break My Fort:** share the real fort or hillfort you built, with its walls, traps, garrison, and scars. Anyone can try to take it. You get replays of how they died, or how they got in. Weekly lists show the forts nobody has beaten
- **Duels, last stands, and training:** one-on-one duels, online or against AI, an endless horde last stand in any fort, and a training yard with lessons, slow practice, and replay study. Duels start unranked
- **Gladiatorial arena (postponed, Section 23.6):** gladiator pits with a crowd that rewards skill, style, and brutality, plus traps, giant blades, and beasts
- **Shared week:** a weekly seed everyone plays, then compares

### 16.4 Creative

Spawn anything, build instantly, control time and weather, and change gravity, muscle strength, sharpness, blood pressure, fear, and army size. Giant catapults, a hundred angry cattle, and avalanches on demand.

**Scenario builder.** Write your own eight days: who is there, what they have, what's broken, what might happen, and when help comes. Save it, share it, and play other people's.

**Photo mode and replays** work everywhere. **Mod tools and Steam Workshop** support weapons, armor, masks, engines, people, events, places, worlds, and rules.

**Never** use daily chores, paid advantages, artificial grind, or fear of missing out.

---

## 17. SOUND, VOICE, AND MUSIC

**Close your eyes and you should still know exactly where you are, what the weather is doing, and that something is wrong.** Sound gets the same care as the picture.

### 17.1 The world

- **Every place has its own voice:** wind through a broken tower, drips in a tunnel, reeds, distant cattle, a creaking gate, a hall full of people
- **Weather is something you hear coming.** Rain sounds different on a helmet, a roof, a shield, mud, and leaves. Snow makes everything quiet and close
- Walls, fog, distance, wind, and rooms change every sound. A shout across the valley arrives late
- **What you wear changes what you hear.** A closed helmet muffles the world and fills it with your own breath
- After a heavy blow your ears ring, and voices come back slowly
- **Listening is a skill,** and good players will win fights and save forts with it

### 17.2 The fight

- Every pair of materials has its own scrape, crack, and ring, driven by the real impact
- Blades sing, bind, and grind. Shields boom. Mail hisses. Bone is unmistakable
- Bodies sound wet, heavy, and human. People gasp, choke, swear, pray, and call for someone by name
- A big battle is a wall of noise from far away and single screams and blows up close

### 17.3 Terror you can hear

- Spear-rattles moving in the fog, with no way to count them
- **The carnyx:** a tall bronze war horn with a boar's head. Make it one of the great sounds in games. Players should feel it in their stomachs and remember it for years
- War drums that start at dusk, stop for no reason, and start again closer
- Roman horns, one short order, and every boot stopping at once
- Whistling shot, digging under the floor, and a voice you know calling from outside the wall

### 17.4 Everyone speaks

**Everything is voiced:** story, orders, gossip, guard-duty talk, arguments, prayers, jokes, love, drunken songs, begging, and last words.

- **People sound like where they're from.** Britons speak with natural Scottish, Welsh, Irish, and northern English voices. The garrison is a mix from across the empire. Avoid stagey "ancient" speech and posh Roman clichés
- Lines are short, human, and specific. People interrupt, mumble, repeat themselves, and swear
- **The same line changes** when whispered, shouted, exhausted, freezing, frightened, wounded, or crying
- A person keeps one voice for life, and you should recognize friends in the dark
- People talk about what really happened: names, places, weather, and what you did
- Foreign speech follows Section 5.5, using Latin, reconstructed Brittonic, Aramaic, Gaulish, and others. Subtitles are always available and show foreign speech as foreign
- **How to make it:** write lines in flexible pieces with recorded names, and render them ahead of time with openly licensed speech tools. Test quality early. Screams, effort, grief, and singing are the hardest, so solve those first and never ship a robotic voice in an important scene. Build everything so human actors can replace any voice later, list the most important roles in `OWNER.md`, and track AI voices for Steam's disclosure

### 17.5 The soundtrack

**Original, strange, beautiful, and heavy.** Someone should want to listen to it without the game.

- **Britons:** deep drums, carnyx, bone flutes, lyre, bullroarers, low droning voices, women's voices singing alone, stamping feet, and breath
- **Romans:** bronze horns, marching rhythm, reed pipes, lyre, hammers, chains, and worn-out men singing quietly
- **The land:** bowed metal, wind, wood, ice, and long low notes that could be music or weather
- **The music grows out of the world.** The drums you hear may be real drums in the enemy camp. The song at the fire on the first night returns at a funeral on the sixth
- **It follows the fight** without announcing it. It tightens with danger, moves with your rhythm, and goes silent before the deciding blow
- **People carry themes.** Your closest friends, champions, and home each have a small melody. When one dies, it's gone, or somebody else hums it
- The music tightens as the days run out, from almost nothing to enormous, and still knows when to stop
- **Use silence more than you think you should.** No constant epic music, no generic Celtic folk, and no orchestral trailer noise
- Avoid copying any existing score. List the pieces that would gain most from live musicians in `OWNER.md`

**The sound test:** play one night with the screen off. A listener should be able to describe the place, the weather, the danger, and roughly what happened.

---

## 18. ART DIRECTION

**This game must be absolutely gorgeous and instantly recognizable.** Hold the art to the same standard as combat. Make the fight beautiful enough to recognize from a single swing. When the view gets busy, keep the hands, the edge, and the opening readable.

### 18.1 The reference is a style sample, not a scene to rebuild

Study `Reference/last_lamp_2.jpg` before writing rendering code. It is **one example moment out of thousands**. If it's missing, tell me, and work from this section until I add it.

| Always take from it | Never treat as a rule |
|---|---|
| Very fine voxels and high detail | Stone wall, tower, or brazier |
| Cel shading with rich surface texture | Night, rain, or blue-gray mist |
| Bold outlines that fade with distance | Orange against blue |
| Depth, light, and atmosphere | Roman soldier in a red cloak |
| Weight, movement, and mood | Camera angle and layout |
| The level of quality | **Its interface. Ignore it completely** |

Write a style guide from it in `STYLE.md`, then work mainly from the guide and your own best scenes, so the game doesn't drift toward one picture.

### 18.2 Highly detailed cel-shaded voxels

- **Very fine voxels, never big blocks.** They show as small stepped edges, chipped corners, faceted limbs, and layered cloth. People have fingers, folds, straps, and real faces. **If anyone says Minecraft or Roblox, it has failed**
- **Bold black outlines,** slightly stepped and thick around nearby things, with thinner broken lines for folds, seams, plates, and gaps between stones
- **Outlines fade with distance** until far things are soft shapes in the air. This creates the depth
- **Clear bands of light over rich texture:** pitted stone, stained cloth, worn steel, damp wood
- **Soft air, sharp things.** Fog, smoke, glow, and rain are smooth. Never pixelate the atmosphere
- **Realistic proportions and movement.** The style is in the surface, not in cartoon bodies

**The rendering style never changes.** No filters, art-style swaps, or painted versions, including in legends, fear, hero moments, and replays. Mood comes from light, weather, color, and staging.

### 18.3 Every scene has its own mood

| Scene | Look |
|---|---|
| **Rainy night on a wall** | Blue-gray mist, orange fire, wet stone |
| **Frost at dawn** | Pale pink and silver, long blue shadows |
| **Clear winter noon** | Hard white sun, deep blue sky, dazzling snow |
| **Blizzard** | Almost no color, shapes at arm's length |
| **Autumn bog** | Rust, gold, and black water under a white sky |
| **Pine forest** | Green darkness, thin shafts of light |
| **Summer cattle camp** | Rich greens, wildflowers, warm haze |
| **Tribal feast** | Bright woven cloth, bronze, smoke, dancing shadows |
| **Bathhouse** | Steam, painted plaster, lamplight on water |
| **Storm on the coast** | Slate sea, white spray, lightning |
| **Fort on fire** | Black smoke, red sky, falling sparks |
| **Morning after** | Flat gray light, ravens, thaw, terrible quiet |

- Each scene has one main color, one support, and one accent
- Beauty and calm matter as much as gloom.
- Night is truly dark and always readable, through rim light, silhouettes, and outlines
- Roman work is straight, repeated, and patched, marked by red. Briton work is curved, carved, woven, and one of a kind, marked by woad blue, bone, and bronze

### 18.4 Everything moves

One wind moves cloaks, crests, hair, rope, grass, trees, smoke, and rain. Embers rise, shadows jump, mist parts around bodies, snow deforms, mud builds up, cloth soaks, frost grows, and breath hangs in the air. Even a still scene feels alive.

### 18.5 Composition

Strong foregrounds, clear paths, memorable landmarks, layers of depth, and empty space. Each place has its own framing: exposed heights, tight forest, open snow, cramped tunnels, and crowded halls. Generated places follow the same rules.

### 18.6 The beauty test

- Capture fixed views on every build. Cover whatever exists now, and grow to **twenty fixed views and ten random seeds** as the world does, covering all seasons, hours, weathers, both peoples, indoors, outdoors, peace, and battle. Compare their **quality and style** with the reference, never their content
- **Variety test:** side by side, all thirty must clearly be the same game, and no two should be mistaken for each other
- **Motion test:** outlines and textures must not shimmer, crawl, or pop
- Every stretch of work makes something visibly more beautiful
- **Never accept** large cubes, blocky people, smooth plastic toon surfaces, flat fog, muddy darkness, one default mood, empty terrain, repeated tiles, default lighting, or generic barbarians

---

## 19. INTERFACE

- **Clean screen by default** when you're in your own body. No permanent bars, compass, minimap, markers, or objective text
- **Your body tells you:** breath, posture, shaking hands, limping, blood, dulled hearing
- **Take stock:** hold one button and your character checks wounds, gear, and surroundings, with short, clear notes beside each. The world doesn't stop
- **Running the place uses the command view** (Section 7.2): clear, quick, and calm, with jobs, areas, stores, and people a click or two away. Put as much care into it as into the best management games
- **Battle plans are made in the world,** at the headquarters table for Romans and the war table by the fire for Britons (Section 6). The view can move freely over the model. It must be quick, readable, and possible to do in three minutes
- **In a fight,** nothing appears on screen by default, except help you've turned on and learning prompts until you've learned them. Bodies, sound, and vibration carry it
- **Building** shows snap points, joints, and chalk marks in the world, with your crew telling you what looks weak
- Find your way by sun, stars, smoke, landmarks, tracks, and asking people
- Goals come from people and can be reread on a tablet or recalled in conversation
- **Optional help:** health and stamina display, compass, objective text, tell indicators, subtitles with sound direction, high contrast, color options, remapping, one-handed layouts, and camera controls
- **Gore controls:** separate settings for dismemberment, organs, blood, slow motion, X-ray, and persistence, plus a streamer mode

---

## 20. KEEPING IT WHOLE

**Each rule has one home.** If two places ever disagree, the one listed here wins, and the other gets fixed.

| Question | Section |
|---|---|
| What is the goal, and who wins? | 3 |
| What happens in a day, and who can do what? | 4 and 5 |
| How do attacks, defense, orders, and commanders work? | 6 |
| How do building, jobs, production, survival, and strategy work? | 7 |
| How does fighting work, and how do people improve? | 8 |
| What happens to people, captives, and civilians? | 13 |
| How do seeds, places, and the simulations work? | 14 |
| What does luck control? | 15 |
| What carries into the next eight days? | 3.5 |
| How do places change and remember? | 7.6 |
| How do former player characters fight? | 11.1 |
| What must never be shown? | 23.5 |
| What has been postponed? | 23.6 |

---

## 21. TECHNICAL ARCHITECTURE

### 21.1 Levels of detail

"Everything is real" works by moving people and objects between levels of simulation without a visible change. These are starting targets to measure and improve.

| Level | Who | Simulation | Target |
|---|---|---|---|
| 0 | Your immediate fight | Full body, tissue, soft organs, free cutting, cloth | 12 |
| 1 | Nearby fighters | Active body, simpler tissue, real contact | 40 |
| 2 | Visible battle | Animated with physical reactions | 500 |
| 3 | Distant army | Crowd with statistical combat and visible nerve | 5,000+ |

Raise a person's level **before** they can be touched, and carry wounds across. Freeze settled objects and wake them on contact. Darkness, fog, and terrain also protect performance.

### 21.2 Technology

Test each in a small scene before committing.

- **Voxels are the foundation of the look, the gore, the building, and the destruction,** using one material system. Each voxel knows its material, damage, wetness, heat, and stain
- **Two layers for people and gear:** a hidden volume of about 1 cm holds tissue and what's connected, and a visible surface with steps of about 2 to 3 mm carries faces, fingers, straps, and stitching. Rebuild the surface only where it's cut
- **Structures** start at about 4 to 5 cm with finer surface detail, and terrain at 10 to 20 cm with extra detail nearby. Adjust all of these by eye
- **Blender pipeline:** scripts sculpt and assemble each model, rig it to the shared skeleton, and make variations such as body types, faces, wear, and repairs. Export as glTF, turn it into voxels with materials and body layers inside, then bring it into the game. Animated poses made here become targets for the physics bodies
- **Keep every Blender script in the repo,** so any model can be rebuilt, fixed, or varied. Render each one from several angles, look at it critically beside the reference image, and redo it if it looks blocky, smooth, or generic
- **Surfaces, not cubes:** optimized meshes built from the voxels, smooth normals, toon bands, and small steps at the edges
- **Outlines** from depth, normals, and material edges, stable in motion, fading into fog. Outlines and voxel cutting are the first two rendering tests
- **Bodies:** skin, fat, muscle, bone, and organs fill the hidden volume, driven by the physics skeleton, with a surface that bends smoothly at the joints
- **Cutting:** sweep the blade through the voxels, remove what it passed through, check what is still connected, and turn separated parts into objects
- **Loose pieces** are grouped into solid objects, never one physics body per voxel. Tiny chips become particles
- **Load checks** follow weight through every joint to the ground, so unsupported parts fall. Built parts and joints are real physics objects while they move or carry a changing load, and settle into the structure when they don't
- **Physics:** Jolt with powered ragdoll joints, continuous collision for weapons, and a fixed 120 Hz step. An early Jolt test in WebAssembly ran 12 fighters of 15 parts at about 2.6 ms per step and 40 at about 6.2 ms on one cloud core, with no AI, gore, or graphics. Repeat it with real gameplay
- **Organs, rope, and cloth:** position-based dynamics in C++ or on the GPU
- **Lighting:** real-time global light, volumetric fog, and limited shadowed lights on desktop, simpler in the browser
- **Crowds:** instanced rendering with baked animation
- **World generation in layers:** land, water, history, settlements, people, secrets, then detail. Store the seed plus what changed
- **Sound:** physics-driven layers, occlusion, delay over distance, and spatial mixing, with music built from layered parts that respond to the game
- Move slow systems to C++ before simplifying them

**What a save has to remember**

- Give people, places, built parts, and important objects lasting identities. When someone salvages a bench, keep enough of its history to follow the wood into a ram. Record the cause of a change while it happens
- Store a few useful observations of each fighter's habits and the moves people have practiced together. Record the cue, the response, who could perceive it, and what happened. Use these to choose a move. Resolve it through the full combat system
- Keep the first morning, the changes since then, and enough information to show the same views at each dawn and the end. Reconstruct the time-lapse from recorded states. A second physics run could produce a different history
- Keep the completed run intact. A new save can refer to its history and write its own changes separately. Continuing, rebuilding, or deleting one continuation must leave the original ending and other continuations playable

### 21.3 From swing to story

1. Sweep the weapon's true shape between physics steps
2. Find the contact, speed, edge angle, and effective mass
3. Pass through shield, cloth, and armor in order
4. Spend what's left on tissue: stop, lodge, glance off, or pass through
5. Update muscles, tendons, bones, vessels, and organs
6. Remove the voxels, create the pieces, and start the bleeding
7. Send pain, fear, sound, and vibration
8. Tell every witness, who will remember and repeat it

### 21.4 Multiplayer

- The host simulates the world, with instant local response for your own body and weapon. Large battles use dedicated servers
- Send wounds as compact cut events with shared seeds, so each machine rebuilds the same result. Small gore may differ
- Duels use a stricter setup
- **Design for this from the first day,** and keep two-player co-op working from the time the first full night is playable

### 21.5 Performance

- 60 frames per second on a mid-range gaming PC, with a higher-quality option. Consoles come after the PC release
- **VR needs a steady 90 frames per second.** Use fewer fighters in full detail, simpler light, and smaller battles where needed. Keep the look and the rules
- Combat response under 100 milliseconds, measured on every build

---

## 22. CONTINUOUS DEVELOPMENT

**No milestones, phases, or approval gates.** There is one game, always playable, that gets better every session until it's good enough to sell.

**The loop:** read my feedback and the test results, fix what's broken or feels bad, choose the work that improves the game most, build it, test it, look at it, tune it, update the build, and write a short note on what changed and what to try. Then go again.

**Rules for the live build**

- It always works, and always feels like a game. Even the first version has a title screen, a fight, a way to win or lose, and a restart
- Finished features can be reached in the real game and in creative mode
- Unfinished ones are labeled, never faked
- Keep my saves working, or tell me plainly when you can't
- A **feedback key** saves a screenshot, the last few seconds of the fight, and my note as text I can paste back

**What depends on what.** Work on several at once, and return often.

1. **The fight:** bodies, blade control with every input including VR hands, wounds, cutting, blood, shields, armor, grappling, breakage
2. **The look and feel:** voxels, outlines, light, weather, impact, sound, voices, and music
3. **One complete night, playable as either side:** a small fort, an attack or a defense, stealth, fear, fire, breaking and climbing walls, and two-player co-op
4. **One complete eight days from a seed, playable as either side:** survivor and new arrival, days, guard duty, the command view, jobs, production, survival, people, skills, moods, love, practiced teamwork, justice, death, villages, civilians, random moments, clans, planning and command, captives, free building with moving parts, engines and artillery, the siege, and an ending
5. **Many runs in one world:** what happens after day eight, the time-lapse, fighting your own legacy from either side, seasons, difficulty levels, places to explore, things to do, champions, fighter types, getting stronger, tunnels, and building both homes
6. **Variety:** more settings, styles, traits, moments, mysteries, havoc, animals, siege situations, and the Chronicle
7. **Scale:** great battles, cavalry, chariots, soft organs, large worlds
8. **Lucerna's** written people and scenes
9. **Quick Siege, Break My Fort, unranked duels, last stands, training yard, online battles, creative mode, mod tools**
10. **The finish:** performance on screen and in VR, accessibility, languages, polish, release

**Combat, management, and beauty never leave the list, and neither does the whole game.** Out of every three sessions in a row, at least one must extend the path from *fight* to *night* to *siege* to *all eight days*. Get that whole path working early in its plainest honest form, then deepen it everywhere at once. Don't disappear into perfecting one swing.

**Signs it's working**

- Knocking a man around an empty yard is fun with no gore
- An expert looks mythic, and a beginner looks desperate
- Players talk about the line of men stepping back
- People who love one side get curious about the other
- They name people they lost, a day later, without being asked
- They stop just to look around
- They solve problems in ways we never planned, and show off what they built
- Some players spend a whole day managing and building, and don't notice the time
- One dropped torch becomes a story they tell for a week
- They start another eight days
- They show people around their fort and can explain why the stairs are gone
- They miss a particular companion the first time somebody else takes their place in the line
- They recognize their old character by the way they fight before they see their face
- They tell stories about people and nights we never wrote

**Shippable means** every feature due for that release works. Section 23.6 lists the only agreed postponements. A new player can learn, play, save, and finish without help. There are no known crashes or blocking bugs. I've played it and said it's ready.

---

## 23. QUALITY AND RELEASE

### 23.1 Testing

- **What you can check without me:** a true edge cuts and a flat hit slaps, every time; a thousand falls never explode a body; a skilled bot beats a clumsy one at least nine times in ten; two clumsy bots usually beat a skilled one who stands still; and every death can be explained from its log
- **Automated:** damage cases, joint stability, cutting, saves, memory, performance, multiplayer agreement, and thousands of simulated eight-day runs. Check that they really vary, and that nobody could predict when the attacks come
- **Long simulations use a fast fight model,** checked regularly against the same fights in full physics. If the two disagree, fix the fast one
- **Balance from simulation:** with equal play, both sides should be able to win every world, and no single plan should win most of them
- **Torture:** random impacts, piles of bodies, extreme settings, and a whole fort coming down at once
- **Fairness:** give an AI the player's exact abilities. Nothing may depend on a hidden advantage
- **Exploits:** bots that rush the gate on the first night, hide until day eight, kill everyone, avoid everyone, or repeat one trick. None of these should be a reliable win
- **The place:** take a stair apart, use its timber to brace the gate, then break the brace in a fight. Check the route, the footing, the impact, the saved game, and the time-lapse against what happened
- **The two sides:** play the same gate from both sides. Try giving the same order after losing a leader. Trace who obeys to training, promises, rank, and what they know. Swap weapons and check that the same blow still has the same effect under the same conditions
- **The squad:** give equally skilled fighters the same equipment. Compare a practiced pair with strangers. Hide the cue or replace one partner and check the difference. Explain it through choices, timing, and position
- **Your old self:** start a continuation from each side after a win and a defeat. Check the dead stay dead, the survivors remember the right things, and the new side hasn't learned the old side's secrets. Play on in one save and reopen the original and a second continuation to check neither has changed
- **Player tests I run:** give me clear questions. Do they know why they died? Was the day worth playing? When did they stop, and why?
- **Expert reviews** by archaeologists, language specialists, and reenactors go in `OWNER.md`

### 23.2 The standard to beat

*Valheim* won people with mood, light, exploration, building, and friends. Respect why it works, then go so far past it in beauty, combat, people, building, and dread that it feels like a tech demo beside ours.

Also learn from *Dwarf Fortress* (history that creates stories), *RimWorld* (people under pressure), *7 Days to Die* (a deadline everyone can feel, with trouble all the way there), *Kenshi* (a world that doesn't revolve around you), *Mount and Blade* (personal combat in a larger war), *Crusader Kings* (ambition and relationships), and *Teardown* (planning around destruction). For the siege, learn from *Stronghold* (castle life and planning), *Total War* (big assaults), *Rainbow Six Siege* (scouting and improvising), and *Besiege* (homemade machines). Take lessons, never content, and never use their names in marketing.

### 23.3 Playtime goals

The times in Sections 3.1 and 3.7 are targets to test, not promises. Playing the other side should be as long again and feel like a different game.

Watch the typical player as well as the biggest fans. If people stop early, fix the moment they stop at instead of adding more content.

### 23.4 Steam

This is the order things go on sale. It is not a build order or a set of phases.

1. **Free demo:** one complete night, as either side
2. **Early Access:** complete eight-day runs from seeds as either side, Quick Siege, unranked duels, last stands, the training yard, creative mode, and co-op if it's stable
3. **Updates:** more settings, seasons, and enemies, Break My Fort, great battles, Lucerna's full story, and online battles
4. **Version 1.0:** everything here, VR and romance included. Only the two items in Section 23.6 can wait

- Stability before spectacle. Never replace combat people love without an option and a reason
- One fair price, no pay-to-win
- The first ten seconds of the store page show a real physical kill, the line stepping back, and a fort under attack
- Answer Steam's mature content survey honestly, check regional gore rules, and disclose AI-made content under Valve's current rules
- Check the title, trademarks, and every license. Design the rivals system independently and have a lawyer check it against Warner Bros.' Nemesis patent

### 23.5 Boundaries

- Every fighter, civilian casualty, prisoner, person executed, romantic partner, and body is an **adult**. Children appear only in peaceful life, are never targets or casualties, and leave before violence begins
- Romance is always between consenting adults, treats every couple with the same respect, and never shows explicit sex. Nobody can be courted while they're held captive
- No sexual violence, including against prisoners and civilians

### 23.6 Postponed features

Keep these two items in `FEATURES.md` with the status **Postponed**. Their designs stay in this document. They can wait beyond 1.0 and have no fixed release date. References elsewhere describe how they'll work when added. Only I can approve a change to this list.

| Postponed | What stays in the current game |
|---|---|
| Ranked duels | Unranked online and AI duels, practice, replay study, and challenges during the siege |
| Gladiatorial arena (Section 16.3) | The training yard, duels, endless horde last stands, creative mode, and all siege combat |

---

## 24. HISTORY SHEET

Check and expand this in `HISTORY.md`. Mark every claim **Documented**, **Debated**, or **Invented**.

**Documented, or stated by ancient writers**

- Tribes crossed the wall and killed a general and his troops. The governor Ulpius Marcellus responded, and victory coins date to around 184 (Cassius Dio)
- The most northerly forts appear to have been given up around 180. The Antonine Wall, farther north, had been abandoned about AD 162
- The Maeatae lived next to the wall, with the Caledonians beyond them. Dio describes chariots, small fast horses, shields, short spears with a bronze ball that clashed to frighten enemies, and people who could stay in swamps for days with only their heads above water
- Herodian describes animal tattoos, and warriors who avoided armor because it got in the way in marshes
- The Deskford carnyx, a boar-headed war horn, dates to roughly AD 80 to 200
- Drilled sling bullets from Burnswark appear designed to whistle
- Vindolanda produced letters, a strength report listing unfit men, a skull thought to have been displayed on a pole, and a hidden burial under a barrack floor
- Auxiliaries wore mail and carried flat oval shields, spears, and long swords. There was no single uniform. Syrian archers and Dacians served on this frontier, and so did Britons
- Polybius, writing much earlier, describes Roman night rounds with watch tokens, and death for sleeping on guard. How strictly this applied in AD 180 is **debated**
- Serving soldiers couldn't legally marry until around AD 197, though many had families near the forts
- Cavalry face-mask helmets are normally considered display and training gear
- At least seven people were beheaded in the Sculptor's Cave at Covesea, around AD 220 to 335 and far to the north. Inspiration only

**Debated:** which wall Dio meant, whether northern Britons really tattooed themselves, their rituals, and how exaggerated Roman accounts are.

**Invented:** the forts, the fixed eight-day wait for reinforcements, main characters, most ritual details, antlers and masks, and limed hair here (attested for Gauls).

**Language:** never say "Picts," a name first recorded in 297. Use tribe and clan names. Romans may say *Brittunculi*, "little Britons."

**Sources to check:** Dio (https://www.maryjones.us/ctexts/classical_cassius_dio.html), Herodian (https://www.livius.org/sources/content/herodian-s-roman-history/herodian-3.14/), the frontier after the Antonine Wall (https://scarf.scot/2012/03/27/3-6-from-the-end-of-the-antonine-wall-to-the-severan-invasions/), High Rochester (https://www.roman-britain.co.uk/places/bremenium), auxiliary kit (https://www.northeastmuseums.org.uk/segedunum/learning/the-clothing-and-weapons-used-by-infantry-soldiers), the Deskford carnyx (https://carnyx.org.uk/the-deskford-carnyx/), Burnswark (https://www.archaeology.co.uk/burnswark), and the Sculptor's Cave (https://the-past.com/current-archaeology/375/feature/darkness-dispelled-exploring-1500-years-of-life-and-death-at-the-sculptors-cave/).

---

## 25. START NOW

1. Read this whole document and study the reference image.
2. Write a one-page summary, the five hardest risks, and your plan for each into `/Docs`. Fill `FEATURES.md` with everything here, including the two postponed items in Section 23.6. Keep existing entries and their history. Then continue without waiting for approval.
3. Check the environment: tools, network limits, hardware, and the repository. Prove the engine runs and exports.
4. Get the **first playable build** running as early as possible: two physical fighters with swords in a small yard, with one good exchange, a fall, a win, a loss, and a restart. Then grow the art style on top of it straight away, with at least three very different times and weathers and something to smash.
5. Keep going with the loop in Section 22.
6. At the end of every session, tell me what works, what you tested, what failed, how to play it, and what you're doing next.

Be ambitious. Be honest about what runs. Make the first sword hit feel incredible, then build the rest of the world around it.
