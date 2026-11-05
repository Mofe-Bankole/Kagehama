# The Bell That Remembers: project guide for Claude Code

A precision sword-action game about grief, built in Godot 4.7.2 (GDScript) as a competition vertical slice. Solo developer, Linux dev machine, Windows executable deliverable.

**Deadline: Fri 6 Nov 2026, 15:00 UTC (16:00 WAT). Submit by 14:00 WAT.** Feature freeze Fri 11:00 WAT. Release candidate Fri 12:30 WAT.

## How to work here

1. **One milestone at a time** (see `docs/IMPLEMENTATION_CHECKLIST.md`, M0 to M9). Build the milestone, run it, check every acceptance criterion, commit, then start the next. Never generate the whole game in one pass.
2. **Explain before building.** For anything bigger than a small script, state the design and trade-offs first, then implement.
3. **Smallest reliable solution.** No abstraction that two kinds of fighter don't use by M5. No add-ons, no backend, no networking, no save system beyond `user://settings.cfg`.
4. **Never claim something was run or verified when it wasn't.** You can parse-check GDScript headlessly. You cannot judge game feel or Windows behaviour. Say which checks you did and which the developer must do.
5. **Distinguish** verified facts, assumptions, suggestions and goals in your reports.
6. **Combat before content.** Greybox capsules until the core loop works. Do not import character models, decorate environments or write story content before the M5 gate (Boss fight playable on Windows).
7. If a milestone runs more than 1 hour late, cut from the stretch list. Never cut anything under "Identity (do not cut)" without asking.

## Tech decisions (settled)

- Godot **4.7.2 stable**, **GDScript only** (no C#). Do not use 4.8 beta features.
- **Compatibility renderer** (OpenGL), **1280x720**, target **30 fps** on Intel UHD 620 with 8 GB RAM.
- Jolt physics. No volumetric fog, SSR, SDFGI, TAA or CompositorEffects (not in Compatibility). Mood comes from height fog, glow, tonemap, particles and emissive materials.
- Graphics presets: Low, Medium, High. Low must hold 30 fps in the boss fight.
- Budgets (Low, 720p): draw calls <= 300, process memory <= 1.2 GB, <= 4 active fighters, no frame over 50 ms in combat.
- Input: keyboard, mouse and gamepad from day one, all through the Input Map.
- Export target: Windows Desktop x86_64, PCK embedded, exported from Linux. Test on the Windows partition at M0, M2, M5, M6 and M9.

## Commands (CachyOS / Arch)

Use the official Godot 4.7.2 binary from godotengine.org (templates must match the editor version exactly), not the pacman package.

```bash
# Parse-check the whole project (catches script and scene load errors, not behaviour)
godot --headless --path . --quit

# Run a test scene
godot --path . res://tests/m1_dummies.tscn

# The game boots to the main menu (ui/main_menu.tscn). To skip it in development,
# pass a scene path: the village, or straight into the Bell Warden arena
godot --path . res://world/nanashi/nanashi_gameplay.tscn
godot --path . res://world/estate/warden_arena.tscn

# Windows export (preset name must match export_presets.cfg)
godot --headless --path . --export-release "Windows Desktop" build/windows/BellThatRemembers.exe

# Monitoring while playtesting
sudo intel_gpu_top
free -h
```

Close the browser while playtesting: swap is heavily used and causes hitches that look like code bugs.

## Project layout

```
res://
  autoload/    events.gd (cross-scene signals only), game.gd (checkpoint, settings, pause)
  combat/      components (hitbox, hurtbox, posture, health, guard), data (AttackData .tres)
  actors/      player/, enemies/ (enemy_base, retainer), boss/ (bell_warden)
  blades/      blade_data.gd, abilities/ (yoin.gd, wasurene.gd; sekimori.gd is stretch)
  world/       courtyard.tscn, main.tscn
  narrative/   echo_point.tscn, cards and dialogue data
  ui/          hud, menus, settings
  tests/       one scene per milestone
  assets/      only after M5; record every source in CREDITS.md
docs/          design docs (read-only canon, see below)
```

## Code conventions

- Typed GDScript (`var hp: int = 100`, `func foo(x: float) -> void`).
- **Signals up, calls down.** Components emit signals (`posture_broken`, `deflected`); parents and the HUD listen. Components never reach up the tree.
- **Data in Resources.** Every attack, blade and enemy archetype is a `.tres`. Tune numbers in the Inspector, not in code.
- **One hit resolver:** `Guard.resolve(hit)` returns DEFLECT, BLOCK or HIT. All combat outcomes flow through it. Do not add parallel hit paths.
- **No root motion.** Locomotion and attacks play in place; the motor applies lunges from `AttackData`. Combat timing (startup, active, recovery seconds) lives in `AttackData`, never in animations, so swapping capsules for real models cannot break the feel.
- The player, enemies and the Bell Warden share the same components. The Warden inherits `enemy_base`.
- Only two autoloads: `Events` and `Game`.
- F3 debug overlay (fps, frame time, draw calls, memory, player state, posture values) exists from M0 and stays.
- Use lowercase `res://` paths (Windows is case-insensitive, Linux is not).
- Commit after each milestone: `M<n>: <name>`. Commit before every export. `.gitignore` excludes `.godot/` and `build/`.

## Combat rules (starting values, tune in play)

| Rule | Value |
| --- | --- |
| Perfect-deflect window | 0.15 s after guard pressed; 0.08 s if guard pressed more than twice in 1 s |
| Block | 100% posture damage to the defender, no HP damage |
| Deflect | Defender takes 25% posture damage; attacker takes 50% of the attack's posture value |
| Posture regen | After 1.5 s without being hit |
| Posture break | 1.2 s stagger, finisher within 0.8 m |
| Hit stop | 0.06 s on hits, 0.1 s on a perfect deflect |
| Dodge | 0.2 s i-frames; beats grabs |
| Input buffer | 0.15 s |
| Lock-on | 30 degree cone, 15 m acquire, release at 20 m |
| Grabs | Undeflectable; red flash tell; dodge only |
| Player HP | 100; one heal item with 3 charges |

## Slice scope

**In:** one arena (Fallen Estate bell courtyard), one enemy (corrupted retainer), Yoin with resonance, the Bell Warden in two phases, the Warden's Memory Echo, opening and ending cards, presets and settings menu, Windows build.

**Stretch, in order:** Sekimori, Nanashi Village approach path, the Call, the Warden's middle phase, the Weeping Grove with Tetsuo and Sayo's Echo.

**Identity (do not cut without discussing):** precision deflection, Yoin's resonance and identity, the Warden's final deflection, the memory-driven mythology (tang moment and the Warden's Echo).

## Canon (single source of truth)

Design docs live in `docs/`. When documents disagree: **Creative Foundation > WORLD_BIBLE.md > the rest.** Read the relevant doc before writing any content or lines. Do not invent names, characters or lore. If something is missing, propose it and mark it **[Proposed]**.

| File | Owns |
| --- | --- |
| `WORLD_BIBLE.md` | Canon index, history, glossary |
| `SUPERNATURAL_MYTHOLOGY.md` | Rules of the pact, bell, memory, spirits |
| `NAMED_BLADES.md` | Blade rules; Yoin, Wasurene, Sekimori sheets |
| `CHARACTER_BIBLE.md` | Akitsune, Sayo, Gensai, Tetsuo, the Bell Warden |
| `WORLD_AND_LEVEL_DESIGN.md` | Locations; the slice level |
| `ENEMY_AND_BOSS_DESIGN.md` | Retainer; the Bell Warden fight |
| `MEMORY_ECHO_SYSTEM.md` | Echo rules; the slice Echo |
| `NARRATIVE_SCRIPT.md` | Every line in the slice |
| `GAME_VISION_AND_ROADMAP.md` | Vision, scope, future |

Labels: **[Canon]** approved, **[Proposed]** awaiting sign-off, **[Future]** outside the slice.

**Core canon in one paragraph:** Kagehama (fictional Sengoku-inspired province) was kept safe by a 300-year pact with Shiomimi, paid in the memories of the dead, rung away by a great bell. Seven years ago Akitsune, ordered by his lord to stop Sayo's toll, cracked the bell. Sayo's memory fell into his sword, Yoin. The dead stopped leaving. Named blades (katami-gatana) hold one unrung memory each. They never speak, never transform, and complement deflection rather than replace it. The Bell Warden is loyalty without mercy, wielding Wasurene, forged from the bell's cracked lip.

**Originality rules:** do not use names, abilities, terminology or designs from Bleach, Sekiro or other franchises. Do not call the slice "Hollow Village" (it is **Nanashi Village**). Terms to avoid: release commands, "inner world" scenes, multi-stage sword forms.

## Open decisions (ask before building on them)

- Slice Echo is the Warden's "Night the Bell Cracked"; Sayo's Echo and the Call moved to stretch. Pending developer approval.
- Sayo died of a fever. Pending.
- Gensai doesn't know Sayo's memory is in Yoin. Pending.
- Whether OpenGL on Intel Windows drivers renders correctly: unknown until the M0 Windows export.

## Assets

CC0 or clearly game-licensed only. Planned animation base: Quaternius Universal Animation Library (CC0), retargeted to Godot's humanoid skeleton profile. Time-box retargeting to 2 hours; fall back to capsules plus trails, sparks and sound. Log every source in `CREDITS.md` as you import it. No assets before the M5 gate.

## Secrets and safety

No API keys, tokens or credentials belong in this repo. Don't commit `build/` or `.godot/`.
