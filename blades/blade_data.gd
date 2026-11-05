class_name BladeData
extends Resource
## A named blade (katami-gatana): identity plus the ability script.

@export var display_name: String = ""
## Japanese name and gloss, e.g. 余韻, "the after-tone of a bell".
@export var reading: String = ""
@export var meaning: String = ""
## Name that surfaces on the tang over the smith's signature.
@export var tang_name: String = ""
## Edge glow while the ability is live.
@export var glow_color: Color = Color(0.75, 0.88, 1.0)
## Script extending BladeAbility.
@export var ability: Script
