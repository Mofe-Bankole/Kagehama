# COMBAT_DESIGN.md — The Bell That Remembers

> Labels: **[Built]** in the game and tested · **[Proposed]** design only. Canon root: Creative Foundation. Numbers live in `.tres` files; this page explains intent.

## Principles [Built]

- **Posture over HP.** Deflection is offence: a perfect deflect costs the attacker half the attack's posture value. Bosses fall to deathblows.
- **Every attack asks one question, signalled by colour, sound and pose:**

| Tell | Answer |
| --- | --- |
| Orange wind-up, white glint at impact | Deflect on the glint |
| Cold blue-white glow, thin rising whistle | Thrust: **Step-In** (dodge toward it) |
| Red pulse, low warning | Undeflectable: dodge |
| Bronze pulse (the Final Toll) | Perfect deflect only |
| Dagger draw click, left-hand glint | A second, faster rhythm inside a string |

- **Punish windows follow commitment.** Deflecting the last strike of a string makes the enemy recoil. Enemies are armoured while attacking, so trading blows loses.
- **Animation is presentation.** Hit windows come from `AttackData`, and procedural poses follow the runner's phase.

## Akitsune [Built]

| Technique | Input | Role |
| --- | --- | --- |
| Three Strokes | Attack | Pressure; ends in a heavy. Shapes: a high diagonal, a low sweep, a spinning slash (the body turns a full circle) |
| **Running Slash** | Attack while running | A low lunging sweep (2.4 m) to close distance |
| **Falling Crescent** | Heavy while running | A leap into a vertical crescent slam; Bell Strike damage, no posture restore |
| **Kanetsuki — Bell Strike** | Heavy (R / mouse 4 / R2) | Committed leaping overhead slam; landing it restores 25 of your own posture |
| **Kagefumi — Shadow Step** | Attack during or just after a dodge | 3.6 m lunging thrust; answers archers and retreat |
| **Fumikomi — Step-In** | Dodge toward a thrust | `COUNTER`: the thrust's posture value + 20 to the attacker, a long recoil, and Yoin rings |
| **Kotae-giri — Answering Cut** | Heavy while Yoin rings | Iai: 1.8× reach, can't be deflected, releases the ring at **1.5×** |

Every one of Akitsune's cuts leaves a white crescent in the shape of its swing (after the developer's attack-sheet reference); the finisher is a rising crescent. Enemies leave none, so their tells stay clearest. Body turns and leaps move the model only: hit timing stays in `AttackData`.

**Yoin** is unchanged: a 1.2 s ring, ×1 bonus on the next strike, and the same cancel and Silenced rules. The Answering Cut's 1.5× is the only exception. It was 2× at first, but in testing that deleted boss bars in seconds.

## Movement [Built]

| Mode | Input | Speed (m/s) |
| --- | --- | --- |
| Slow walk | Hold Ctrl, or a light stick tilt | 1.05 |
| Walk (default) | Move | 1.6 |
| Run | Hold Shift, or click L3 (latches) | 5.0 |

Walk and run clips play at ground speed ÷ the clip's measured stride, so feet stay planted. Slow walk adds a cautious, hand-near-the-hilt pose. The Retainer walks, circles and runs when far away; the Warden walks in phase 1 and runs in phase 2.

## Healing: the omiki gourd [Built]

- 3 charges, +40 HP each, at **F / gamepad X**. The drink takes 1.1 s; health returns at 65% of it.
- A hit before that point interrupts it and spends nothing. Movement slows to 0.8 m/s while drinking.
- Refused with a HUD hint when empty, at full health, mid-action or in a cinematic.
- Refilled at the two village rest shrines and on respawn. The Warden notices: *"Mending what should end."*

## The Bell Warden [Built]

**Introduction:** plays on arrival and after every player death, from The Guardian. Akitsune slow-walks in, and Yoin stirs before the Warden is seen. The Warden waits beneath the bell with his back turned: *"The hour is late. Everything is owed."* He turns and draws Wasurene: *"You carry an unrung soul, oath-breaker. I will collect it."* Akitsune: *"You'll have to take it."* He draws, the bell tolls, and the fight begins. **Holding E / gamepad A** for 0.8 s skips it; a skip puts both fighters at their marks with blades drawn. During the intro the Warden is invulnerable and untargetable (`Mode.INTRO`). The director is `world/estate/warden_intro.gd`.


Two health bars. A bar falls when its HP runs out, or to a deathblow on a broken posture.

- **Phase 1 — The Guardian:**
  - Measured Cut and Cut-and-Return.
  - Descending Duty (a delayed overhead).
  - *The Four Strikes of the Hour*: he steps back and bows, then cuts four times; the 4th is a ringing strike that Silences Yoin.
  - Pillar Thrust.
  - Taking the Dead (a grab).
  - Hidden Needle: a cut, then a tantō stab.
  - Feigned Duty: an overhead raise that becomes a stab.
  - The Bow, used at range or against retreat: he visibly sheathes Wasurene and unslings the yumi.
- **Transition (a cinematic: input locked, both protected, letterbox):** he's invulnerable and says *"Then let the bell answer for me."* He strikes the bell in his chest, draws the tantō, the drone gains a taiko pulse, the bell glows, and the title **破約 · The Broken Pact** appears.
- **Phase 2 — The Broken Pact:**
  - The tantō stays drawn.
  - Broken Oath: five strikes mixing katana and dagger, with a held stab and a ringing finish.
  - Needle Behind the Pillar, and Duty-then-Needle.
  - The hurried Hours.
  - Volley, and the charged Toll Arrow (undeflectable).
  - **The Final Toll**, on a rhythm: he steps back to the bell and sends a slow wave that only a perfect deflect answers. Yoin rings with 90 stored.
- **The rite:**
  - Triggers once. Both fighters are protected, input is locked, and a cinematic camera takes over.
  - Wasurene falls and he kneels.
  - He takes up the tantō and speaks the canon deathblow line, cut off: *"It was never—"*.
  - A cut to black with one toll. Nothing is shown.
  - He remains, bowed. Defeat is permanent.

## Story flow [Built]

Main menu → **opening card** (NARRATIVE_SCRIPT §1, a distant bell cut short) → Nanashi Village → **tang moment** at first sight of the Retainer (§2: Yoin drawn in close-up, "The smith's name is gone. …Sayo.", the 余韻 title; the Retainer holds still) → **the Fallen Estate gate** (`world/estate/estate_gate.tscn`: the south gate with a checkpoint lantern, a corridor of collapsed wall held by two Corrupted Retainers, the bell visible through the inner gate) → **the bell courtyard**, dressed to canon (east veranda with blank memorial tablets, the rack with sword-shaped gaps, falling ash, the sea) → Warden intro → fight → phase 2 cinematic → the rite → prompt **Sheathe Yoin** beside the Warden → **Memory Echo: "The Night the Bell Cracked"** (§5: the courtyard loses its colour and the fog thickens; translucent figures of the Warden at the rope, Akitsune by the bell and a shrouded body on the veranda; the lord is only a voice; the toll is cut off halfway; then the present, with the Warden gone and Wasurene where it fell) → **ending card** (§6) → main menu. Cards and the Echo skip on a held E / A. The Echo's script is still **[Proposed]** in canon; it is built as written, pending sign-off.

## Missing animation (needs Mixamo clips) [Proposed]

The sword attacks, guard, hit reaction, death, strafes, kneel and bow draw are procedural poses (`combat_pose_modifier.gd`). Supplied sword clips would replace them without touching combat code.
