# WORLD_AND_LEVEL_DESIGN.md — The Bell That Remembers

> Canon root: Creative Foundation. Build spec: Implementation Checklist (M0, M7).
> Labels: **[Canon]** approved · **[Proposed]** awaiting sign-off · **[Future]** outside the slice.

## 1. The three locations [Canon]

Kagehama's starting world is one connected route down from the hills to the shore, ending at the estate where the bell hangs.

| Location | What it is | Role in the progression | Slice? |
| --- | --- | --- | --- |
| **Nanashi Village** (名無し, "nameless"; formerly "the Hollow Village") | A fishing village whose memorial tablets are all blank. Its dead are back, and nobody remembers who they were. | Arrival, exploration, Gensai's hut, first spirits, the blank-tablet shrine. | Stretch: a short approach path |
| **The Weeping Grove** | Bamboo forest where families hid named blades for three centuries. The stalks "weep" sap where blades were buried. | Tetsuo's hold, Sekimori, Sayo's Echo. | [Future] |
| **The Fallen Estate** | The Nagihara clan seat on the headland. The cracked great bell hangs in its courtyard. | Boss arena and the site of the catastrophe. | **Yes: the bell courtyard** |

**Connection (full slice / future):** Nanashi Village → a hillside path → the Weeping Grove → a back gate into the Fallen Estate. The estate's front gate opens back onto the village as a shortcut, so the player sees the bell's tower from the village from the start.

## 2. Slice level: the Fallen Estate bell courtyard [Canon]

**Size:** about 30 × 30 m, matching the M0 greybox so combat tuning carries over.

**Layout:**

- **Entrance gate (south):** checkpoint. A short corridor of collapsed wall where one or two retainers fight first.
- **Courtyard floor:** cracked stone with fallen roof tiles, kept flat in the centre for readable combat. Debris only at the edges.
- **The bell (north, centre):** hanging in a wooden frame on a low stone platform, visible from the gate. It is the focal point of every screenshot.
- **Two lanterns** flanking the bell; the only warm lights in the scene.
- **Raised veranda (east):** the lord's viewing platform on the Night the Bell Cracked. Used in the Echo.

**Mood:** dark sky, height fog, falling ash, the sea audible beyond the wall. Palette: cold blue-grey, bronze, a single warm lantern orange.

**Environmental storytelling (cheap, high value):**

- A row of **blank memorial tablets** on the veranda.
- **Sword-shaped gaps** in the courtyard's weapon rack: the blades the Warden confiscated.
- The bell's crack faces the gate, so the player sees the wound before the fight.

## 3. Slice flow [Canon]

1. Opening card over the dark courtyard.
2. Akitsune walks through the gate; Yoin's tang moment on first draw.
3. Retainer fight in the gate corridor (teaches deflect and resonance).
4. Courtyard: the Bell Warden waits beneath the bell.
5. Phase 1 (Duty) → Phase 2 (Final Toll).
6. Deathblow → the Warden's Memory Echo on the veranda.
7. Ending card.

Target length: 10–20 minutes for a first-time player.

## 4. Performance constraints on level design [Canon]

- Compatibility renderer, 1280×720, 30 fps on Intel UHD 620.
- Lighting: one directional sun, two lantern omni lights at most, emissive materials plus glow for everything else.
- No volumetric fog, SSR or real-time GI. Height fog and particles carry the mood.
- At most 4 active fighters.

## 5. Full-game geography [Future]

The wider province, for future development only: the shore and drowned shrine where the founding lord met Shiomimi, a mountain temple where Gensai once studied, and the checkpoint pass above the grove.
