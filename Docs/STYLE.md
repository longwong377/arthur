# Style guide

Written from the reference pictures in `/Reference` and Section 18. Work from this guide, not from the pictures, so the game never drifts toward one scene. The pictures are the **minimum**, and their interface is ignored.

## What we never take from the pictures (master prompt 18.1)

"The reference is a style sample, not a scene to rebuild." Take the voxels, the texture, the outlines, the depth, the weight and the quality. **Never as a rule:** a stone wall, a tower, a brazier, a red banner with a wreath, night, rain, blue-grey mist, orange against blue, a Roman in a red cloak, that camera, that layout.

The first yard and the first fort broke this (the owner saw it at once). They are being replaced by forts made from seeds (14.1). Test for any new place: put it beside the pictures. If someone could mistake one for the other, redo it.

## The one look

1. **Very fine voxels.** People about 5 to 6 mm on the surface, things 4 to 12 mm, buildings 2 to 5 cm. They show as stepped edges, chipped corners and faceted limbs. If anyone says Minecraft or Roblox, it has failed.
2. **Black outlines, slightly stepped.** Thick on near silhouettes, thin and broken on folds, seams and stone joints. They thin and fade with distance until far things are soft shapes.
3. **Bands of light over rich texture.** Light is physically worked out, then gently gathered into bands. The strength is 0.35 by default. 0 is purely physical.
4. **Soft air, sharp things.** Fog, smoke, glow and rain are always smooth.
5. **Real proportions.** The style is in the surface, never in cartoon bodies.
6. **The style never changes.** No filters, not even for fear or memory. Mood comes from light, weather, colour and staging.

## Light and material

| Part | Rule |
|---|---|
| Sky | Every mood has its own rendered sky image. It lights the scene and shows in reflections |
| Materials | Every surface has colour, roughness, metal and bumps, from one shared set in `assets/surfaces` |
| Wet and frost | Settings of the whole scene. Water darkens, smooths and pools. Frost pales what faces the sky |
| Contact | Things must sit on the ground: contact shadows and corner shading always, on desktop |
| Film | Filmic tone curve, restrained bloom, slight grain. Motion blur is short and can be switched off |
| Exposure | Fixed for each mood. Never automatic |

## Moods

One main colour, one support, one accent.

| Mood | Main | Support | Accent |
|---|---|---|---|
| Rain on the eighth night | Blue-grey mist | Wet stone | Orange fire |
| Frost at dawn | Silver | Long blue shadow | Pale pink |
| High summer noon | Warm stone | Deep blue sky | Roman red |
| Ember dusk | Copper haze | Brown shadow | Fire |

Still to make: winter noon, blizzard, autumn bog, pine forest, cattle camp, feast, bathhouse, sea storm, fort on fire, morning after.

**Night is truly dark and always readable,** through rim light, silhouettes and outlines.

## Shapes

- **Roman:** straight, repeated, patched. Marked by red.
- **Briton:** curved, carved, woven, one of a kind. Marked by woad blue, bone and bronze.
- Each fighter must be recognisable by outline alone.
- When the view gets busy, the hands, the edge and the opening stay readable.

## Interface

Clean when you are in your own body. Type is Marcellus for titles and Alegreya Sans for text. Bone white on the dark side of the picture, never a box. The cursor is a small lamp flame. Menus sit in the world, with a real fight behind them.

## Never

Large cubes, smooth plastic surfaces, flat fog, muddy darkness, repeated tiles, empty ground, default lighting, one default mood, generic barbarians.

## Checking a picture

Look at several seeds and moods side by side (18.6: twenty fixed views and ten seeds as the world grows). Every one must clearly be this game, none should be mistaken for another, and none for the reference pictures. Write down which renderer made the picture.
