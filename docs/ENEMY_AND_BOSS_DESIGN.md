# ENEMY_AND_BOSS_DESIGN.md — The Bell That Remembers

> Canon root: Creative Foundation. Build spec: Implementation Checklist (M3, M5). Combat numbers live in the Technical Architecture's "Combat rules".
> Labels: **[Canon]** approved · **[Proposed]** awaiting sign-off · **[Future]** outside the slice.

## 1. Enemy principles [Canon]

- Every enemy comes from Kagehama's history: people who stayed, people who were never rung, or the pact's own servants.
- All fighters share the player's combat components. An enemy's story is told by *how* it fights.
- Telegraphs are readable within the first 0.3 s of every attack. Undeflectable attacks flash red.

## 2. Roster

| Enemy | Origin in the world | Combat identity | Slice? |
| --- | --- | --- | --- |
| **Corrupted retainer** | Nagihara retainers who held the estate after the collapse. Unrung dead keep crowding them, and their own memories are fraying. | Drilled 3-hit combo with a **delayed final hit**: they hesitate mid-form, as if forgetting the next movement. Punishes guard-mashing. `deflect_chance` 0.3. | **Yes (M3)** |
| **Bell Warden** | See §3. | Final boss. | **Yes (M5)** |
| **Nameless villager spirit** | Unrung dead of Nanashi Village. They have their memories back but no one remembers *them*. | Slow, heavy swipes; a grab that clings ("don't forget me"). Teaches deflect and dodge. `deflect_chance` 0. | Stretch |
| **Tetsuo** (elite) | Akitsune's fellow retainer who stayed and held the Weeping Grove. | Uses Sekimori's line against the player; high `deflect_chance` 0.6. Drops Sekimori. | Stretch |
| **Broken-blade spirit** | A named blade shattered during the collapse; its memory stood up. | Fights in the manner of the person it was. | [Future] |

## 3. The Bell Warden [Canon]

**Identity:** the hereditary keeper who rang Kagehama's dead and hunted named blades. He was standing beneath the bell when Akitsune cracked it. The interrupted toll entered him, and he is now half man, half bell.

**Motivation:** restore the pact by ringing everything that remembers: spirits, named blades and, if necessary, the living. He is loyalty without mercy, Akitsune's mirror.

**Weapon:** Wasurene (see NAMED_BLADES.md).

**Visual:** a tall, rigid figure in faded keeper's robes. Where his chest should be, the bronze of the bell shows through cracked lacquer armour. He moves like a temple ritual: deliberate, symmetric, never wasted.

**Arena:** the bell courtyard of the Fallen Estate, where the catastrophe happened. The cracked bell hangs in its frame at the centre.

### Fight structure — slice: two phases [Canon, revised 4 Nov]

**Phase 1 — Duty.** Disciplined swordsmanship.

| Attack | Tell | Answer |
| --- | --- | --- |
| Fast slash | Short shoulder dip | Deflect |
| Delayed overhead | Raised blade held a beat too long | Deflect on the drop, not the raise |
| Four-hit string ("the four strikes of the hour") | Steps back and bows | Deflect all four; the last carries a ringing strike |
| Grab ("taking the dead") | Red flash, open hand | Dodge |

Ringing strikes apply **Silenced** to Yoin for 4 s: the blade's glow mutes and its sound dulls. The lesson: Yoin's power is borrowed; deflection is Akitsune's own.

Breaking his first posture pip triggers the transition: he walks to the bell.

**Phase 2 — The Final Toll (the Answer).** He strikes the cracked bell. Ambient sound drains away. A slow wave of sound travels toward Akitsune with one clear audio and visual tell.

- Only a **perfect deflect** counters it. Yoin rings in answer, because Sayo refuses to be rung.
- Success: the Warden is stunned and the deathblow lands, followed by his Memory Echo.
- Failure: heavy damage; he repeats the toll after 6 s. No instant loss, so the player learns it.

**Story told through combat:** Phase 1 shows his discipline and his duty. Silenced shows what the pact did to everyone's memory. Phase 2 makes the player answer the bell with a dead woman's refusal.

### Future extension [Future]

The original middle phase, **The Toll**: he strikes the bell repeatedly, the whole mix fades to near silence, and only Yoin's after-tone stays audible. Restored after the competition.

## 4. Archetype data (for EnemyData resources)

| Field | Retainer | Bell Warden |
| --- | --- | --- |
| HP | 120 | 400 |
| Posture | 100 | 160 per pip, 2 pips |
| Attacks | Single slash; 3-hit delayed combo | See Phase 1 table, plus the toll |
| Aggression | Medium | Low-medium (measured) |
| `deflect_chance` | 0.3 | 0.4 |

These are starting numbers to tune in play.
