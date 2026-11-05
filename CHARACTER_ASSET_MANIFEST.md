# Character Asset Manifest

Third-party character models and animations used in The Bell That Remembers. None of these are original to this project.

## Akitsune (player) — LOWPO Male Samurai

| Field | Value |
| --- | --- |
| Asset | LOWPO: Samurai Pack, free tier: `Samurai.fbx`, `Katana.fbx`, `Texture/Texture.png` |
| Original creator | Standout 7 |
| Source URL | https://standout7.itch.io/lowpo-samurai |
| Downloaded filename | `Samurai_Free.zip` (original kept at `assets/characters/lowpo_samurai/source/`) |
| License | Creative Commons Zero v1.0 Universal (CC0), as stated on the itch.io page (checked 2026-11-05) |
| Commercial use | Permitted |
| Attribution | Not required; credited as a courtesy |
| Project paths | `assets/characters/lowpo_samurai/samurai.fbx`, `katana.fbx`, `texture/texture.png` |
| Modifications | Files renamed to lowercase. On import, the skeleton was retargeted to Godot's humanoid profile (`retarget/samurai_bone_map.tres`) with the rest fixer on. Scaled ×0.84 to 1.8 m and turned 180° in `akitsune/akitsune.tscn`. A primitive scabbard was added. The palette is applied by `character_skin.gd`, because the FBX's texture reference doesn't survive import |

**Findings on import:**
- **Rig:** Blender Rigify metarig, 27 bones, no finger bones. 22 bones map to the humanoid profile.
- **Mesh:** 2,232 triangles in two meshes (Body, Head). One 512 px palette texture.
- **Pose and height:** T-pose, 2.14 m tall in the source.
- **Katana:** a separate mesh (272 triangles), attached to the RightHand bone with a BoneAttachment3D.

## Animations — Mixamo "Action Adventure Pack"

| Field | Value |
| --- | --- |
| Source | Mixamo (Adobe), supplied by the developer as `Action Adventure Pack.zip` |
| Licence | Mixamo terms: free use in commercial projects; no redistribution of the raw files |
| Used | `idle.fbx`, `walk.fbx` (walking), `run.fbx` (running), `roll.fbx` (falling to roll; the 0.25–1.1 s section is used for the dodge). Also imported but unused: `idle_2`, `run_to_stop`, `turn_left`, `turn_right` |
| Not used | The Paladin character mesh, plus the cover, crouch and jump clips (removed from the project) |
| Modifications | Retargeted to the humanoid profile on import (`retarget/mixamo_bone_map.tres`). Hip travel was stripped so clips play in place, and loop modes were set (`tools/build_akitsune_anims.gd` writes `akitsune/akitsune_anims.tres`) |

**Still needed from Mixamo:** sword attacks, guard/block, hit reaction, death and strafes. Until then, `combat_pose_modifier.gd` poses these procedurally.

## Corrupted Retainer

Uses the same LOWPO male model with a recoloured palette and added equipment. See `assets/characters/retainer/`.

## Candidates evaluated and not used

- **Low-Poly Samurai – Trial Pack** by Oedo TIME! (https://oedo-time.itch.io/free-3d-model-low-poly-samurai-trial-pack-with-run-animation). Free and commercial use is allowed, but it has chibi proportions (about 3 heads tall) that don't suit the tone, and its terms prohibit redistributing the model files.
