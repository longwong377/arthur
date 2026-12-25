# Last Lamp North: how to work here

The owner's master prompt is the only source of truth for this game. It is loaded below, whole. If the line below shows no text, stop designing and ask the owner for the file: do not work from memory, notes or a summary of it.

@Docs/MASTER_PROMPT.md

## Before any work

1. **Read the sections that govern it, in full.** Section 20 of the master prompt says which section owns which question. A summary, `FEATURES.md` or a keyword search does not count as reading.
2. **Say which section it comes from** in `Docs/DESIGN.md`, quoting the line, before building it.
3. **An idea that is not in the master prompt is marked "own idea"** and must pass Section 0, rule 2: it improves the fight, the siege, running the place, the people or the night. Otherwise leave it out.
4. **History: look it up first** (Section 2, rule 9). Put the source in `Docs/HISTORY.md` as Documented, Debated or Invented. Never present something from memory as fact.
5. **The pictures in `/Reference` are a style sample** (Section 18.1). Take the voxels, outlines, light and quality. Never take the wall, tower, brazier, banner, camera, weather or colours as a rule. Compare new places with the pictures: if someone could mistake one for the other, redo it.
6. **Every world comes from a seed** (Section 14.1). None is made by hand.

## The owner's later decisions (these win over the master prompt)

- **2026-12-25: no Windows or browser builds until the game is finished.** The owner will not play before then. Spend no time on exports, hosting or packaging; make the game. This replaces "every build ships as a Windows download, plus a browser link" (Section 0) and "I'll play at any time". Test it here instead: run it, look at it, measure it.

- **2026-12-25: the hand-made first world (old Section 16.2) is dropped completely,** with its written cast and story. Already taken out of the master prompt here. Do not bring it back, or reuse its characters. New players get the first hour of Section 3.8 in a seeded world.

## While working

- The owner's feedback goes first. Never stop and wait for the owner (Section 0). Questions go in `Docs/OWNER.md`.
- Nothing is cut, reduced, replaced or postponed without the owner's yes (Section 0, rule 8).
- Every commit message has a line `Sections: 14.1, 18.1`, naming what it serves, or `Sections: none (reason)`. `tools/hooks/commit-msg` checks it.
- Never call something finished without running it and looking at it.
