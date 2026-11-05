# The Bell That Remembers — Technical Architecture

Nov 4, 2026 · @Mofe

**Updated 4 Nov:** approved with changes. The renderer is now **Compatibility** at 1280×720 / 30 fps, the Bell Warden has 2 phases, and the deadline is Fri 6 Nov, 15:00 UTC. The build plan and graphics presets here are superseded by the [Implementation Checklist](https://claude.ai/artifact/GeKNLqRaScc8mvwnrpxx8B).

## Decisions at a glance

**Build on Godot 4.7.x stable in GDScript, with no add-ons, no backend and no networking. Every combat system is a small node component shared by the player, enemies and the boss.**

Labels: **Verified** means checked against a current source today. **Recommendation** is my design call. **Assumption** needs your confirmation.

| Decision | Choice | Why | Label |
| --- | --- | --- | --- |
| Engine version | Latest **4.7.x stable** (4.7.2 as of Aug 2026). Do not use the 4.8 beta. | 4.8 is still in beta, with breaking changes in core, GDScript and input. 4.7.x patches are drop-in fixes. | Verified |
| Language | **GDScript** only | No compelling C# case: the game logic is light, nothing is CPU-bound, and C# adds the .NET SDK and a separate export template to your toolchain. | Recommendation |
| Physics | **Jolt** (the default for projects created in 4.6 and later) | Faster and more stable than GodotPhysics. You mainly use character bodies, areas and shape queries. | Verified |
| Renderer | **Forward+**, with a hard performance check on day 1 (Graphics section) | It keeps volumetric fog and SSAO on higher presets and scales down on Low. Fall back to the Mobile renderer only if the check fails. | Recommendation |
| Add-ons | **None** | Behaviour-tree and state-chart add-ons save less time than they cost to learn under a deadline. Plain state machines are enough. | Recommendation |
| Persistence | **Settings only**, in a ConfigFile under `user://` | A vertical slice needs no save system. Checkpoints live in memory. | Recommendation |
| Starting point | **From scratch**, no existing combat build | You haven't said otherwise. | Assumption |
| Deadline | About **Fri 6 Nov, 16:45 WAT** (54 h from this morning) | Please confirm the exact submission time and timezone. | Assumption |

## Toolchain and Windows export pipeline

**Develop on CachyOS, export the Windows build from Linux, and run it on your Windows partition by hour 6. After that, test on Windows once per day.**

1. **Editor:** use the official Linux x86\_64 binary from godotengine.org, not the pacman package. The export templates must match the editor's exact version string, and the official binary guarantees that. \[Recommendation\]
2. **Export templates:** Editor › Manage Export Templates › Download and Install. One download covers both Windows and Linux. \[Verified\]
3. **Windows preset:** Windows Desktop, x86\_64. Pack the game data inside the executable (embed PCK) so judges get a single file, or ship the `.exe` and `.pck` together in a zip. \[Recommendation\]
4. **Icon and metadata:** optional. On Linux, rcedit requires Wine. If it causes any friction, skip it: the default icon doesn't affect judging. \[Verified that rcedit edits the icon; Recommendation to skip\]
5. **Windows test loop:** copy the export to a shared NTFS partition or a USB stick, reboot, play for 10 minutes, and note the FPS and any errors. Do this at milestones M1, M3 and M5 (build plan).
6. **Version control:** git with a Godot `.gitignore` that excludes `.godot/` and the export folder. Commit before every export. Skip Git LFS unless your assets exceed about 1 GB. \[Recommendation\]
7. **Debug overlay:** an F3 toggle showing FPS, the player state, posture values and the AI state of the locked-on enemy. Build it on day 1, because it pays back immediately. \[Recommendation\]

## Project structure

**Organise folders by feature, keep tuning in Resource files, and use only two autoloads.** \[Recommendation\]

```
res://
  autoload/        events.gd (signal bus), game.gd (checkpoint, settings, pause)
  combat/          components (hitbox, hurtbox, posture, health, deflect), data (AttackData .tres)
  actors/
    player/        player.tscn, states/, camera_rig.tscn
    enemies/       enemy_base.tscn, villager_spirit/, retainer/, tetsuo/
    boss/          bell_warden.tscn, phases/
  blades/          blade_data.gd, abilities/ (yoin.gd, sekimori.gd, wasurene.gd)
  world/           nanashi_village.tscn, weeping_grove.tscn, fallen_estate.tscn, main.tscn
  narrative/       echo_point.tscn, call_emitter.tscn, dialogue/ (plain .json or .tres)
  ui/              hud, posture bars, menu, settings, subtitles
  assets/          characters/, animations/, environment/, audio/, vfx/
```

Rules:

- **Data in Resources:** every attack, blade and enemy archetype is a `.tres` file. You tune numbers in the Inspector without touching code.
- **Signals up, calls down:** components emit signals such as `posture_broken` and `deflected`. Parents and the HUD listen to them. Components never reach up the tree.
- **The Events autoload** carries only cross-scene signals: `call_triggered`, `echo_started`, `boss_phase_changed`, `player_died`.
- **One main scene** holds all three areas, connected by streamed or always-loaded sub-scenes. Keep them always loaded unless memory forces otherwise, which is unlikely for three small areas.

## Combat architecture

**Each fighter is a CharacterBody3D with the same set of components plus a different "brain": player input, an enemy AI or a boss phase controller.** Enemies and the boss reuse all the player's combat code. \[Recommendation\]

| Component | Responsibility | Used by |
| --- | --- | --- |
| `StateMachine` | Plain node-based states (`enter`, `exit`, `physics_update`). One active state at a time. | All |
| `Motor` | Movement, gravity, facing and turn-rate limits, scripted lunges during attacks | All |
| `AttackRunner` | Plays an `AttackData`: animation, lunge, hitbox timing, posture and health damage, and whether the attack can be deflected or is a grab or sweep | All |
| `Hitbox` (Area3D on the weapon) | Enabled only during active frames. Hits each target once per swing. | All |
| `Hurtbox` (Area3D on the body) | Receives hits and routes them to `Guard` first | All |
| `Guard` | Block, perfect-deflect window, anti-spam rule. Decides the outcome: deflected, blocked, or hit. | All (the AI uses it with a chance-based decision) |
| `Posture` | Posture value, delayed regeneration, break event | All |
| `Health` | HP, death event, invulnerability frames | All |
| `BladeSlot` | The equipped named blade and its ability hooks | Player, Tetsuo, Bell Warden |
| `LockOnTarget` | Marks a node as targetable and holds its aim point | Enemies, boss |

**One hit, resolved in one place:** the hitbox overlaps a hurtbox, then `Guard.resolve(hit)` returns DEFLECT, BLOCK or HIT. Both sides receive the result as signals. The attacker reacts to DEFLECT with a recoil and posture damage, and blade abilities subscribe to these signals. Because everything flows through one resolver, the combat feel can be debugged in one function.

## Player controller, camera and lock-on

**Responsiveness comes from three cheap things: an input buffer, animation cancel windows and in-place animations with scripted movement.** \[Recommendation\]

- **Player states:** Idle/Move, Sprint, Dodge (a short step with invulnerability frames), Attack (light chain, heavy), Guard, Deflect-recoil, Hitstun, Posture-broken, Heal (optional), Death, Echo (input locked).
- **Input buffer:** remember the last action pressed within the past 0.15 s and fire it at the next cancel window. This one feature does the most for responsiveness.
- **Cancel windows:** each attack declares where it can be cancelled into guard or dodge, and where the next combo hit can be queued. These are `AttackData` fields, read from AnimationPlayer method tracks.
- **No root motion:** locomotion and attacks play in place. `Motor` applies the attack lunge from an `AttackData` curve. This is predictable, easy to tune and safe with mixed animation sources.
- **Camera rig:** a yaw node and a pitch node, then a SpringArm3D with a camera. The spring arm collides with walls. Camera motion is smoothed by frame-rate-independent lerping.
- **Lock-on:** pick the nearest `LockOnTarget` inside a 30° screen-space cone within 15 m. Switch targets with a flick of the right stick or mouse. Release the lock beyond 20 m or when line of sight is lost for 1 s. While locked, the camera frames the midpoint between player and target, and movement becomes strafing.
- **Controls:** keyboard and mouse plus a gamepad from day 1, through the Input Map. Judges will use both.

## Combat rules

**Deflection is the centre of combat: a perfect deflect costs the attacker posture, and a broken posture opens a finishing blow.** All numbers below are starting values to tune in play. \[Recommendation\]

| Rule | Starting value | Notes |
| --- | --- | --- |
| Perfect-deflect window | 0.15 s after guard is pressed | If guard was pressed more than twice in the last second, the window shrinks to 0.08 s. This stops button spamming. |
| Block (guard held past the window) | Takes 100% posture damage, no HP damage | Holding guard is safe but drains posture. |
| Deflect | Defender takes 25% posture damage. Attacker takes 50% of the attack's posture value. | A clear reward for timing. |
| Posture regeneration | Starts after 1.5 s without being hit. Regenerates faster at high HP. | Encourages pressure. |
| Posture break | 1.2 s stagger. A finisher is available within 0.8 m. | Regular enemies die. The boss takes one HP "pip" (Sekiro-style multi-bar). |
| Hit stop | 0.06 s at `Engine.time_scale = 0.05` | Applied on any hit. 0.1 s on a perfect deflect for weight. |
| Undeflectable attacks | A red flash with a distinct sound. Grabs must be dodged, sweeps must be jumped or stepped. | Prototype: grabs only, with no jump. |
| Player HP | 100. Regular hits do 15 to 25. | One heal item with 3 charges, refilled at checkpoints. |

**Feedback for every outcome:** each of the three outcomes has a distinct sound, spark VFX, camera shake and controller rumble. Deflect has the brightest spark and a bell-like ping, which ties into Yoin. Most of the game feel lives in this table plus feedback, so tune it early and often.

## Enemy AI and the Bell Warden

**One enemy base scene with a simple state machine. Archetypes differ only in data, and the boss adds a phase controller on top.** \[Recommendation\]

- **States:** Idle, Alert, Approach, Circle (strafe at mid range), Attack, Recover, Guard, Staggered, Dead.
- **Attack tokens:** an `EnemyDirector` autoload or node lends out at most 2 attack tokens. Only enemies holding a token can attack, and the others circle. This makes groups readable and is cheap to build.
- **Navigation:** a NavigationRegion3D baked per area, with a NavigationAgent3D on each enemy. Replan the path at most 4 times a second.
- **AI deflection:** each archetype has a `deflect_chance` (spirits 0, retainers 0.3, Tetsuo 0.6). The roll happens inside the same `Guard.resolve`.
- **Archetypes:** each is an `EnemyData` resource holding HP, posture, an attack list with weights and ranges, aggression and deflect chance.

| Archetype | Role | Unique behaviour |
| --- | --- | --- |
| Nameless villager spirit | Fodder, teaches deflection | Slow, telegraphed swipes. A grab attack teaches dodging. |
| Corrupted retainer | Standard fighter | 3-hit combos with a delayed final hit, so mashing the guard button is punished. |
| Tetsuo (elite) | Mid-boss, drops Sekimori | Uses Sekimori's line against you. High deflect chance. |
| Bell Warden | Final boss | Phase controller, below. |

**Bell Warden phase controller:** a separate node that swaps the attack table and sets flags at HP and posture-pip thresholds. Phase 1 *Duty*: a disciplined attack set, and his ringing strikes apply a `Silenced` status that disables blade abilities for 4 s. Phase 2 *The Toll* (cut first if time runs short): he strikes the bell, the ambient sound bus fades to near silence, and only Yoin's audio cue stays audible. Phase 3 *Answer*: a scripted toll attack that must be perfectly deflected to land the final blow. Retry immediately on failure.

## Named blades, the Call and Memory Echoes in code terms

**Blades are data plus a small ability script that hooks into combat signals. The Call and Echoes are placed trigger nodes, not a system with its own logic loop.** \[Recommendation\]

- **`BladeData` (Resource):** name, tang inscription, mesh, trail colour, Call sound, and an `ability` script reference.
- **`BladeAbility` (base script):** `on_equip`, `on_unequip`, `on_deflect(hit)`, `on_hit_landed(hit)`, `on_ability_pressed()`, and a `silenced` flag. Each blade overrides only what it needs:
  - **Yoin:** `on_deflect` with a perfect result starts a 1.2 s resonance with a soft ringing loop and a glow. The next landed hit deals extra posture damage equal to the deflected attack's value. Taking a hit or whiffing ends it.
  - **Sekimori:** `on_ability_pressed` spawns a 4 m line (an Area3D with a decal) for 6 s. Enemies crossing it stagger once. Cooldown 12 s.
  - **Wasurene (boss only):** `on_hit_landed` sets `silenced` on the target's `BladeSlot` for 4 s.
- **Switching:** one key cycles the two blades, outside attacks only, with a 0.4 s sheathe-and-draw animation. There is no menu.
- **`CallEmitter` (Area3D):** a placed trigger with a `blade_id`, a sound, an optional screen effect and `once = true`. It fires only if the player owns that blade, and briefly lowers the ambient audio bus. The prototype has one.
- **`EchoPoint`:** appears where a marked enemy dies, or is placed. The player presses interact and the sheathe animation plays. Then an AnimationPlayer sequence runs translucent "memory" figures (the same character models with a ghost shader) with subtitles and VO or text. Input is locked, and the sequence can be skipped with a held button. The prototype has one: Sayo's Echo in the Weeping Grove.
- **Audio buses:** Master, Music, Ambient, SFX, Call, Voice. The Call and Echo effects only move bus volumes with tweens. Bus volumes are the cheapest atmospheric tool you have, so use them.

## Assets and animation pipeline

**Retarget every character and animation to Godot's built-in humanoid skeleton profile on import. One animation library then drives the player, the enemies and the boss.** \[Recommendation\]

- **Animation base:** Quaternius [Universal Animation Library](https://quaternius.itch.io/universal-animation-library) (120+ clips, 8-direction locomotion, deaths; free Standard version has 45 clips) and [Universal Animation Library 2](https://opengameart.org/content/universal-animation-library-2) (130+ clips including melee and armed combos). Both are CC0 and built on a humanoid rig meant for retargeting in Godot. \[Verified\]
- **Katana-specific clips:** Mixamo is the usual free source for sword attacks, guards and parries. Check that it is still available and read its licence terms before you rely on it. \[Assumption, unverified\]
- **Import:** glTF (`.glb`) preferred over FBX. In the import dialog, use the Retarget section with a BoneMap to the SkeletonProfileHumanoid. Save the clips as shared `AnimationLibrary` resources.
- **AnimationTree:** a state machine with a locomotion BlendSpace2D (strafe while locked on) and a one-shot node for attacks and reactions. The code drives it through a few parameters only.
- **Weapon:** a BoneAttachment3D on the right hand holds the katana mesh and its hitbox. Blades differ by mesh and material only.
- **Environment:** use modular kit pieces (walls, roofs, torii, bamboo, rocks) with CC0 or clearly game-licensed terms, and log every source and licence in `CREDITS.md` as you import it. I haven't verified specific Japanese-themed packs yet. Tell me if you want me to search and check licences. \[Assumption\]
- **Visual coherence over fidelity:** mixed sources look unified when they share a palette, fog, one material approach and a colour-grading LUT. This matters more than polygon count.

## Graphics scalability

**Your i5-10310U laptop is the performance floor: if the game holds 30 fps there on Low, it will run on most judges' machines.** I'm assuming it has only its integrated Intel UHD 620 graphics. Tell me if there's a discrete GPU. \[Assumption\]

**Day-1 gate (by hour 4):** place a greybox area, 5 animated characters and fog, and set the Low preset at 1080p. If it can't hold 30 fps, switch to the Mobile renderer before any content is built. \[Recommendation\]

| Setting | Low | Medium | High |
| --- | --- | --- | --- |
| 3D render scale (FSR 1) | 0.6 | 0.8 | 1.0 |
| Directional shadow size / distance | 1024 / 25 m | 2048 / 40 m | 4096 / 60 m |
| Volumetric fog | Off (height fog only) | On, low density | On |
| SSAO | Off | On, low | On |
| Glow | On | On | On |
| Anti-aliasing | FXAA | FXAA | TAA |
| Max enemies active | 4 | 6 | 6 |

- **Settings menu:** a preset picker, a render-scale slider, VSync, a frame cap (30, 60 or uncapped), fullscreen or windowed. Saved to `user://settings.cfg`.
- **First launch defaults to Medium,** with a visible note that you can change it in Settings.
- **Cheap atmosphere:** height fog, a dark sky, glow on the lanterns and blade trails, and particles for falling leaves and ash. These give the dark-folklore mood without expensive GI. No SDFGI and no real-time GI.
- **Content budgets:** characters under about 15k triangles, texture sets of 1k on Low and 2k otherwise, baked or unshadowed lights except for the sun and key torches.

## 54-hour build plan

**Build combat first and story last. The boss is playable by Thursday night, content locks at Friday 13:00, and the Windows build is tested at every milestone.** This assumes about 32 working hours with two nights of sleep, ending Fri 6 Nov, 16:45 WAT. \[Recommendation\]

| Milestone | Window (WAT) | Done when | Windows test |
| --- | --- | --- | --- |
| **M0 Skeleton** | Wed 11:30–15:00 | Project, autoloads, greybox, player moves, camera, gamepad works, debug overlay. Performance gate passed. | **Yes, the first export** |
| **M1 Core combat** | Wed 15:00–22:00 | Attacks with combos, hitbox and hurtbox, guard and deflect, posture break with finisher, lock-on, one villager spirit fighting with shared components | Yes |
| **M2 Fight feel** | Thu 08:00–14:00 | Hit stop, sparks, sounds, posture HUD, retainer enemy, attack tokens, navigation, Yoin resonance | No |
| **M3 Boss** | Thu 14:00–21:00 | Bell Warden phases 1 and 3 in the greybox arena, Silenced status, death and checkpoint loop. **The full core loop is playable.** | **Yes** |
| **M4 Slice content** | Fri 07:00–12:00 | Three areas dressed, Tetsuo and Sekimori, Sayo's Echo, one Call, Gensai's lines, opening and ending cards | No |
| **M5 Ship** | Fri 12:00–15:00 | **Content lock at 13:00.** Settings menu, bug fixes, final export, a full playthrough on Windows, zip, submission page | **Yes, the final build** |
| Buffer | Fri 15:00–16:45 | Upload problems, a last critical fix, nothing new | — |

Rule: if a milestone runs more than 2 hours late, apply the next cut from the list in the following section, rather than borrowing from the buffer.

## Risks, cut lines and sources

**The biggest risk is animation retargeting eating day 1. Time-box it to 2 hours and fall back to a single-source animation set if it overruns.**

| Risk | Mitigation |
| --- | --- |
| Retargeting mixed animation sources breaks | Time-box to 2 h. Fall back to Quaternius clips only, and fake the katana style with timing and VFX. |
| Combat feels floaty | Hit stop, input buffer and feedback come in M2, not at polish time. |
| Windows-only bugs (paths, drivers, shader stutter) | Export at M0, M1, M3 and M5. Use lowercase `res://` paths only. |
| Performance on low-end machines | The day-1 performance gate, the Low preset, and enemy caps |
| Asset licences | Record every source in `CREDITS.md` as you import it. Use only CC0 or clearly game-licensed assets. |

**Cut order, applied first to last:**

1. Boss phase 2, *The Toll*
2. The Call (replace it with one subtitle line)
3. Sekimori. Tetsuo still fights but drops nothing.
4. Dressing of the Weeping Grove (greybox with fog is acceptable)
5. Sayo's Echo shrinks to a still image with VO or text

**Never cut:** deflection feel, lock-on, the Bell Warden's final deflect, and the Windows build.

### Sources

- [Godot 4.7.1 maintenance release](https://godotengine.org/article/maintenance-release-godot-4-7-1/) and [4.7.2 release note](https://gamedev.net/news/5172-godot-engine-472-stable-released/): current stable line
- [Godot 4.8 beta 1 coverage](https://www.linuxcompatible.org/story/godot-48-beta-1-released-feature-freeze-and-final-testing-begin/): 4.8 not yet stable, with breaking changes
- [Using Jolt Physics, Godot docs](https://docs.godotengine.org/en/stable/tutorials/physics/using_jolt_physics.html) and [Jolt as default for new projects](https://remotebranch.eu/Stowage/godot/commit/c4bbf27cb535a5394e301d31bf61a9b8ca2e8558)
- [Exporting Godot projects to Windows and Linux (Kodeco)](https://www.kodeco.com/46029041-exporting-your-godot-project-to-windows-and-linux?page=3): templates and rcedit
- [Quaternius Universal Animation Library](https://quaternius.itch.io/universal-animation-library) and [Library 2](https://opengameart.org/content/universal-animation-library-2): CC0
