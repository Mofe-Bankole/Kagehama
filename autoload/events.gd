extends Node
## Cross-scene signal bus. Only signals that cross scene boundaries live here.

signal player_died
## Enemies reset to their spawn when this fires (placeholder for checkpoints).
signal player_respawned
## Akitsune drank from the gourd (the Warden may answer it).
signal player_healed
## A heal was refused: reason is "empty", "whole" or "busy".
signal heal_refused(reason: String)
## The gourd was refilled at a rest point.
signal gourd_refilled
## Show a subtitle line (speaker may be empty) for `seconds`.
signal subtitle(speaker: String, text: String, seconds: float)
## A boss changed phase; the HUD shows the title.
signal boss_phase_changed(phase: int, title: String, subtitle_text: String)
## A centred title card (e.g. a named blade's name), shown like the phase card.
signal title_card(title: String, subtitle_text: String)
## Scripted sequence: the player is locked and protected until it ends.
signal cinematic_started
signal cinematic_ended
## A small hint shown during a cinematic (e.g. how to skip); "" hides it.
signal cinematic_hint(text: String)
## Full-screen colour flash: hold, then fade out.
signal screen_flash(color: Color, hold: float, fade: float)
