# MEMORY_ECHO_SYSTEM.md — The Bell That Remembers

> Canon root: Creative Foundation. Build spec: Implementation Checklist (M8). Lines: NARRATIVE_SCRIPT.md.
> Labels: **[Canon]** approved · **[Proposed]** awaiting sign-off · **[Future]** outside the slice.

## 1. Why memories stay attached [Canon]

In Kagehama a memory must go somewhere: to the bell, to a blade, or into the world. Since the bell cracked, nothing is rung. The dead keep their memories, and the strongest of them stand up as spirits. A spirit's memory is what holds it together.

## 2. How Akitsune accesses them [Canon]

A defeated spirit releases what it remembers. Akitsune **sheathes a named blade** at the spot. The blade listens, and the memory plays.

The sheathing gesture matters: it is the opposite of the toll. The bell takes a memory away; the blade takes it in and gives it back to the living.

## 3. What Echoes reveal, and how they can lie [Canon]

- An Echo is that spirit's **own version** of events. It can be incomplete (the spirit didn't see everything) or self-serving (the spirit remembers itself as better than it was).
- Echoes reveal **meaning and consequences**, not missing facts. Akitsune remembers what he did; the Echoes show him what it meant.
- Contradictions between two Echoes of the same moment are deliberate and are how the full game delivers its truths [Future].

## 4. Connection to the named blades [Canon]

- A blade can only "hear" an Echo; ordinary steel can't.
- In the full game, hearing a blade's own memory deepens its ability [Future].

## 5. The slice Echo: "The Night the Bell Cracked" (the Bell Warden's Echo) [Proposed]

This replaces Sayo's Echo in the slice, pending your sign-off. Sayo's Echo moves to stretch.

**Trigger:** after the deathblow, the Warden kneels and stills. A prompt appears: *Sheathe Yoin*.

**Staging (about 60–90 s, skippable by holding a button):**

1. The courtyard desaturates. Fog thickens. The present-day ruin fades to the intact estate at night.
2. **Translucent figures** (existing models with a ghost shader) take positions: the Warden at the bell rope, Akitsune by the bell, a shrouded body on the veranda.
3. The lord is **never seen**. In the Warden's memory he is only a voice from the veranda, because the Warden was facing the bell. This is the Echo's built-in incompleteness, and it protects the future reveal that Gensai is the lord.
4. The Warden begins the toll. The voice orders it stopped. Akitsune hesitates, then strikes the bell. The toll cuts off mid-ring; light pours from the crack into Akitsune's blade and into the Warden.
5. Cut to black on the half-toll. Return to the present: the Warden is gone; his blade, Wasurene, lies cracked.

**What it reveals:** Akitsune's blow cracked the bell; it was ordered; it put something into his sword. **What it hides:** who gave the order (heard, not seen), and that Sayo asked to be rung.

**Implementation (from M8):**

- `EchoPoint` node spawned at the Warden's death position.
- An AnimationPlayer sequence: ghost figures, camera moves, subtitles, audio-bus tweens.
- Input locked during playback; hold interact for 1 s to skip.
- No new animations beyond the M6 set: figures are posed or play existing clips.

## 6. Future Echoes [Future]

- **Sayo's Echo** (Weeping Grove): she asks her father to let her be rung. The key revelation.
- **Tetsuo's Echo**: the night his sworn brother held the pass.
- A villager spirit's Echo that only shows a face no one can name.
