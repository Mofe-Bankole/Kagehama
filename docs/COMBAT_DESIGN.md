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
| Three Strokes | Attack | Pressure; ends in a heavy |
| **Kanetsuki — Bell Strike** | Heavy (R / mouse 4 / R2) | Committed overhead; landing it restores 25 of your own posture |
| **Kagefumi — Shadow Step** | Attack during or just after a dodge | 3.6 m lunging thrust; answers archers and retreat |
| **Fumikomi — Step-In** | Dodge toward a thrust | `COUNTER`: the thrust's posture value + 20 to the attacker, a long recoil, and Yoin rings |
| **Kotae-giri — Answering Cut** | Heavy while Yoin rings | Iai: 1.8× reach, can't be deflected, releases the ring at **1.5×** |

**Yoin** is unchanged: a 1.2 s ring, ×1 bonus on the next strike, and the same cancel and Silenced rules. The Answering Cut's 1.5× is the only exception. It was 2× at first, but in testing that deleted boss bars in seconds.

## The Bell Warden [Built]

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
- **Transition:** he's invulnerable and says *"Then let the bell answer for me."* He strikes the bell in his chest, draws the tantō, the drone gains a taiko pulse, the bell glows, and the title **破約 · The Broken Pact** appears.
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

## Missing animation (needs Mixamo clips) [Proposed]

The sword attacks, guard, hit reaction, death, strafes, kneel and bow draw are procedural poses (`combat_pose_modifier.gd`). Supplied sword clips would replace them without touching combat code.
